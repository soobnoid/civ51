// like mm2 but annotates CFString constants and UTF-16 literals
const L=require('./macho.js');(async()=>{const M=L.load(process.argv[2]);const d=await L.cap(64);
const at=parseInt(process.argv[3],16);const before=+process.argv[4],after=+process.argv[5];
let f=M.off(at),start=f;for(let i=f;i>f-30000;i--){if(M.b[i]===0x55&&M.b[i+1]===0x48&&M.b[i+2]===0x89&&M.b[i+3]===0xe5){start=i;break;}}
console.log('function start',M.va(start).toString(16));
const cf=M.sec('__cfstring');
const ins=d.disasm(M.b.subarray(start,f+after),{address:M.va(start)});
for(const x of ins){const a=Number(x.address);if(a<at-before)continue;let note='';for(const t of L.refs(x)){if(cf&&t>=cf.addr&&t<cf.addr+cf.size){const o=M.off(t);const p=Number(M.b.readBigUInt64LE(o+16)),len=Number(M.b.readBigUInt64LE(o+24));const po=M.off(p);const flags=M.b.readUInt32LE(o+8);note+='  ; CFSTR("'+((flags&0x10)?M.b.toString('utf16le',po,po+len*2):M.b.toString('latin1',po,po+len))+'")';}}
 console.log(L.fmt(M,x)+note);}
})();
