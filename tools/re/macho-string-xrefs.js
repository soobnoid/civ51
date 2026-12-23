const L=require('./macho.js');(async()=>{const M=L.load(process.argv[2]);const d=await L.cap(64);
const targets=new Map();
for(const s of process.argv.slice(3)){for(const v of M.findStr(s+'\0')){targets.set(v,s);
  // pointers to the string in data sections (CFString structs etc.)
  const needle=Buffer.alloc(8);needle.writeBigUInt64LE(BigInt(v));let i=-1;while((i=M.b.indexOf(needle,i+1))>=0){const pv=M.va(i);if(pv>0){targets.set(pv-16,'CFSTR('+s+')');targets.set(pv,'ptr('+s+')');}}}}
console.log([...targets].map(([v,s])=>v.toString(16)+'='+s).join(' | '));
L.sweep(M,d,'__text',x=>{for(const t of L.refs(x))if(targets.has(t)){const f=M.fn(Number(x.address));console.log('XREF',Number(x.address).toString(16),targets.get(t));}});
})();
