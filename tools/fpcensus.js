// Counts the kinds of floating-point instructions in a game binary.
//
//   npm install            (once, in this folder)
//   node fpcensus.js <binary> [--limit-mb N]
//
// Reads Windows (PE), Linux (ELF) and Mac (Mach-O, including universal)
// x86 binaries. It only reads the file; nothing is executed or changed.
//
// What the result means: x87 arithmetic keeps extra precision between steps;
// SSE arithmetic rounds every step. Two builds that use different kinds can
// produce different results from the same single-precision formula.

const fs = require('fs');
const cs = require('capstone-wasm');

function peSections(b) {
  const pe = b.readUInt32LE(0x3c);
  const n = b.readUInt16LE(pe + 6), optSize = b.readUInt16LE(pe + 20);
  const is64 = b.readUInt16LE(pe + 24) === 0x20b;
  const out = [];
  for (let i = 0; i < n; i++) {
    const o = pe + 24 + optSize + i * 40;
    const flags = b.readUInt32LE(o + 36);
    if (flags & 0x20000000) {                       // executable
      out.push({ name: b.toString('latin1', o, o + 8).replace(/\0/g, ''),
                 off: b.readUInt32LE(o + 20), size: b.readUInt32LE(o + 16) });
    }
  }
  return [{ arch: is64 ? 'x86_64' : 'x86', bits: is64 ? 64 : 32, sections: out }];
}

function elfSections(b) {
  const is64 = b[4] === 2;
  const machine = b.readUInt16LE(18);
  if (machine !== 3 && machine !== 62) return [{ arch: 'machine ' + machine, bits: 0, sections: [] }];
  const shoff = is64 ? Number(b.readBigUInt64LE(0x28)) : b.readUInt32LE(0x20);
  const shentsize = b.readUInt16LE(is64 ? 0x3a : 0x2e), shnum = b.readUInt16LE(is64 ? 0x3c : 0x30);
  const out = [];
  for (let i = 0; i < shnum; i++) {
    const o = shoff + i * shentsize;
    const flags = is64 ? Number(b.readBigUInt64LE(o + 8)) : b.readUInt32LE(o + 8);
    const type = b.readUInt32LE(o + 4);
    if (type === 1 && (flags & 4)) {                // PROGBITS, executable
      out.push({ name: 'section ' + i,
                 off: is64 ? Number(b.readBigUInt64LE(o + 0x18)) : b.readUInt32LE(o + 0x10),
                 size: is64 ? Number(b.readBigUInt64LE(o + 0x20)) : b.readUInt32LE(o + 0x14) });
    }
  }
  return [{ arch: is64 ? 'x86_64' : 'x86', bits: is64 ? 64 : 32, sections: out }];
}

function machoSlice(b, base) {
  const magic = b.readUInt32LE(base);
  const is64 = magic === 0xfeedfacf;
  const cpu = b.readUInt32LE(base + 4);
  const arch = cpu === 0x01000007 ? 'x86_64' : cpu === 7 ? 'x86' : 'cpu 0x' + cpu.toString(16);
  if (cpu !== 0x01000007 && cpu !== 7) return { arch, bits: 0, sections: [] };
  const ncmds = b.readUInt32LE(base + 16);
  let o = base + (is64 ? 32 : 28);
  const out = [];
  for (let i = 0; i < ncmds; i++) {
    const cmd = b.readUInt32LE(o), cmdsize = b.readUInt32LE(o + 4);
    if (cmd === 0x19 || cmd === 0x1) {              // LC_SEGMENT_64 / LC_SEGMENT
      const seg64 = cmd === 0x19;
      const nsects = b.readUInt32LE(o + (seg64 ? 64 : 48));
      let s = o + (seg64 ? 72 : 56);
      for (let j = 0; j < nsects; j++) {
        const name = b.toString('latin1', s, s + 16).replace(/\0/g, '');
        const size = seg64 ? Number(b.readBigUInt64LE(s + 40)) : b.readUInt32LE(s + 36);
        const off = b.readUInt32LE(s + (seg64 ? 48 : 40));
        if (name === '__text') out.push({ name, off: base + off, size });
        s += seg64 ? 80 : 68;
      }
    }
    o += cmdsize;
  }
  return { arch, bits: is64 ? 64 : 32, sections: out };
}

function machoSections(b) {
  const be = b.readUInt32BE(0);
  if (be === 0xcafebabe) {                          // universal binary
    const n = b.readUInt32BE(4), out = [];
    for (let i = 0; i < n; i++) out.push(machoSlice(b, b.readUInt32BE(8 + i * 20 + 8)));
    return out;
  }
  return [machoSlice(b, 0)];
}

function slicesOf(b) {
  if (b.toString('latin1', 0, 2) === 'MZ') return peSections(b);
  if (b.toString('latin1', 0, 4) === '\x7fELF') return elfSections(b);
  const le = b.readUInt32LE(0), be = b.readUInt32BE(0);
  if (le === 0xfeedface || le === 0xfeedfacf || be === 0xcafebabe) return machoSections(b);
  throw new Error('Not a PE, ELF or Mach-O file');
}

const CATEGORIES = [
  ['x87 arithmetic',            /^fi?(add|sub|mul|div)r?p?$/],
  ['x87 square root',           /^fsqrt$/],
  ['x87 to integer',            /^fist(t?p)?$/],
  ['x87 control word changes',  /^fldcw$/],
  ['SSE double arithmetic',     /^v?(add|sub|mul|div|sqrt)sd$/],
  ['SSE single arithmetic',     /^v?(add|sub|mul|div|sqrt)ss$/],
  ['SSE to integer',            /^v?cvtt?s[sd]2si$/],
  ['SSE single<->double',       /^v?cvts[sd]2s[sd]$/],
  ['fused multiply-add',        /^vfn?m(add|sub)/],
];

async function main() {
  const args = process.argv.slice(2);
  const file = args.find(a => !a.startsWith('--'));
  if (!file) { console.error('usage: node fpcensus.js <binary> [--limit-mb N]'); process.exit(2); }
  const li = args.indexOf('--limit-mb');
  const limit = li >= 0 ? Number(args[li + 1]) * 1048576 : Infinity;

  const b = fs.readFileSync(file);
  await cs.loadCapstone();
  console.log(file);

  for (const slice of slicesOf(b)) {
    if (!slice.bits) { console.log(`  ${slice.arch}: not x86, skipped`); continue; }
    const d = new cs.Capstone(cs.Const.CS_ARCH_X86, slice.bits === 64 ? cs.Const.CS_MODE_64 : cs.Const.CS_MODE_32);
    const counts = Object.fromEntries(CATEGORIES.map(c => [c[0], 0]));
    let total = 0, swept = 0, bytes = 0;
    for (const sec of slice.sections) bytes += sec.size;
    for (const sec of slice.sections) {
      let off = sec.off;
      const end = sec.off + sec.size;
      while (off < end && swept < limit) {
        let ins = [];
        try { ins = d.disasm(b.subarray(off, Math.min(off + 8192, end)), { address: off }); } catch (e) { /* undecodable byte */ }
        let used = 0;
        for (const x of ins) {
          used += x.size; total++;
          for (const [name, re] of CATEGORIES) if (re.test(x.mnemonic)) { counts[name]++; break; }
        }
        off += used || 1; swept += used || 1;
      }
    }
    console.log(`  ${slice.arch}: ${(bytes / 1048576).toFixed(1)} MB of code, swept ${(Math.min(swept, bytes) / 1048576).toFixed(1)} MB, ${total} instructions`);
    for (const [name] of CATEGORIES) console.log(`    ${name.padEnd(28)} ${counts[name]}`);
    const x87 = counts['x87 arithmetic'], sse = counts['SSE double arithmetic'] + counts['SSE single arithmetic'];
    console.log(`    => ${x87 + sse === 0 ? 'no floating-point arithmetic found' : x87 > 10 * sse ? 'x87 build' : sse > 10 * x87 ? 'SSE build' : 'mixed x87 and SSE'}`);
  }
}

main().catch(e => { console.error(String(e.message || e)); process.exit(1); });
