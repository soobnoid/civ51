// Mach-O x86_64 loader: sections, symbols, stubs, strings, sweep-based xrefs
const fs=require('fs');const cs=require('capstone-wasm');
exports.load=function(file){const b=fs.readFileSync(file);const M={b,secs:[],syms:[],byAddr:new Map(),stubs:new Map()};
 const ncmds=b.readUInt32LE(16);let o=32;let symtab,dysym;
 for(let i=0;i<ncmds;i++){const cmd=b.readUInt32LE(o),sz=b.readUInt32LE(o+4);
  if(cmd===0x19){const n=b.readUInt32LE(o+64);let s=o+72;for(let j=0;j<n;j++){M.secs.push({name:b.toString('latin1',s,s+16).replace(/\0.*/,''),seg:b.toString('latin1',s+16,s+32).replace(/\0.*/,''),addr:Number(b.readBigUInt64LE(s+32)),size:Number(b.readBigUInt64LE(s+40)),off:b.readUInt32LE(s+48),flags:b.readUInt32LE(s+64),r1:b.readUInt32LE(s+68),r2:b.readUInt32LE(s+72)});s+=80;}}
  if(cmd===0x2)symtab={symoff:b.readUInt32LE(o+8),nsyms:b.readUInt32LE(o+12),stroff:b.readUInt32LE(o+16)};
  if(cmd===0xb)dysym={indoff:b.readUInt32LE(o+56),nind:b.readUInt32LE(o+60)};
  o+=sz;}
 const name=i=>{const so=symtab.stroff+b.readUInt32LE(symtab.symoff+i*16);let e=so;while(b[e])e++;return b.toString('latin1',so,e);};
 for(let i=0;i<symtab.nsyms;i++){const p=symtab.symoff+i*16;const type=b[p+4],sect=b[p+5],val=Number(b.readBigUInt64LE(p+8));if((type&0xe0)===0&&(type&0x0e)===0x0e&&val){const nm=name(i);M.syms.push({addr:val,name:nm,sect});if(!M.byAddr.has(val))M.byAddr.set(val,nm);}}
 M.syms.sort((a,c)=>a.addr-c.addr);
 for(const s of M.secs){const t=s.flags&0xff;if(t===8&&dysym){const stubSize=s.r2||6;for(let k=0;k<s.size/stubSize;k++){const idx=b.readUInt32LE(dysym.indoff+(s.r1+k)*4);if(idx<symtab.nsyms)M.stubs.set(s.addr+k*stubSize,name(idx));}}}
 M.sec=n=>M.secs.find(s=>s.name===n);
 M.off=va=>{for(const s of M.secs)if(va>=s.addr&&va<s.addr+s.size&&s.off)return va-s.addr+s.off;return -1;};
 M.va=off=>{for(const s of M.secs)if(s.off&&off>=s.off&&off<s.off+s.size)return off-s.off+s.addr;return -1;};
 M.cstr=va=>{const f=M.off(va);if(f<0)return null;let e=f;while(b[e]&&e-f<200)e++;const t=b.toString('latin1',f,e);return /^[\x20-\x7e\n\t]{3,}$/.test(t)?t:null;};
 M.fn=va=>{let lo=0,hi=M.syms.length-1,r=null;while(lo<=hi){const m=(lo+hi)>>1;if(M.syms[m].addr<=va){r=M.syms[m];lo=m+1;}else hi=m-1;}return r;};
 M.nameOf=va=>M.byAddr.get(va)||M.stubs.get(va)||null;
 M.findStr=str=>{const out=[];let i=-1;const n=Buffer.from(str,'latin1');while((i=b.indexOf(n,i+1))>=0){const v=M.va(i);if(v>=0)out.push(v);}return out;};
 return M;};
exports.cap=async(bits)=>{await cs.loadCapstone();return new cs.Capstone(cs.Const.CS_ARCH_X86,bits===64?cs.Const.CS_MODE_64:cs.Const.CS_MODE_32);};
// target of rip-relative or absolute operand
exports.refs=function(x){const out=[];const a=Number(x.address);let m;const re=/rip ([+-]) (0x[0-9a-f]+)/g;while((m=re.exec(x.opStr)))out.push(a+x.size+(m[1]==='+'?1:-1)*parseInt(m[2],16));const re2=/(?<![\w\[+\- ] )\b0x([0-9a-f]{5,})\b/g;while((m=re2.exec(x.opStr)))out.push(parseInt(m[1],16));return out;};
exports.sweep=function(M,d,secName,cb){const s=M.sec(secName);let off=s.off;const end=s.off+s.size;while(off<end){let ins=[];try{ins=d.disasm(M.b.subarray(off,Math.min(off+16384,end)),{address:s.addr+(off-s.off)});}catch(e){}let used=0;for(const x of ins){used+=x.size;cb(x);}
  // avoid cutting an instruction at chunk end: back off a little
  if(ins.length>4&&off+used<end){const last=ins[ins.length-1];used-=last.size;}
  off+=used||1;}};
exports.disfn=function(M,d,start,maxBytes){const f=M.off(start);const ins=d.disasm(M.b.subarray(f,f+maxBytes),{address:start});const out=[];for(const x of ins){out.push(x);}return out;};
exports.fmt=function(M,x){let note='';for(const t of exports.refs(x)){const n=M.nameOf(t);const s=n?null:M.cstr(t);if(n)note+='  ; '+n;else if(s)note+='  ; "'+s.slice(0,70).replace(/\n/g,'\\n')+'"';}return Number(x.address).toString(16)+'  '+x.mnemonic+' '+x.opStr+note;};
