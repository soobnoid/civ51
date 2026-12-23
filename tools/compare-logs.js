// Compares the probe lines of two Lua.log files.
//
//   node compare-logs.js <Lua.log from machine A> <Lua.log from machine B>
//
// Prints every FPPROBE and SYNCPROBE line that differs, in log order, and a
// summary. Lines are matched by position within their kind.

const fs = require('fs');

function probeLines(file) {
  const out = { FPPROBE: [], SYNCPROBE: [] };
  for (const raw of fs.readFileSync(file, 'utf8').split(/\r?\n/)) {
    const m = raw.match(/(FPPROBE|SYNCPROBE) .*/);
    if (m) out[m[1]].push(m[0].trim());
  }
  return out;
}

const [fileA, fileB] = process.argv.slice(2);
if (!fileA || !fileB) { console.error('usage: node compare-logs.js <Lua.log A> <Lua.log B>'); process.exit(2); }
const a = probeLines(fileA), b = probeLines(fileB);

let differing = 0;
for (const kind of ['FPPROBE', 'SYNCPROBE']) {
  const n = Math.min(a[kind].length, b[kind].length);
  let diffs = 0;
  for (let i = 0; i < n; i++) {
    if (a[kind][i] !== b[kind][i]) {
      if (diffs < 25) console.log(`A: ${a[kind][i]}\nB: ${b[kind][i]}\n`);
      diffs++;
    }
  }
  console.log(`${kind}: ${a[kind].length} lines in A, ${b[kind].length} in B, ${n} compared, ${diffs} differ`
    + (diffs > 25 ? ' (first 25 shown)' : ''));
  if (a[kind].length !== b[kind].length) console.log(`  line counts differ; only the first ${n} were compared`);
  if (n === 0) console.log('  nothing to compare: is logging enabled and the Sync Probe mod active?');
  differing += diffs;
}
process.exit(differing ? 1 : 0);
