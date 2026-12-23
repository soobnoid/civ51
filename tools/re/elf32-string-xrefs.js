const fs=require('fs');const cs=require('capstone-wasm');(async()=>{const b=fs.readFileSync(process.argv[2]);
const shoff=b.readUInt32LE(0x20),shentsize=b.readUInt16LE(0x2e),shnum=b.readUInt16LE(0x30),shstr=b.readUInt16LE(0x32);
const secs=[];for(let i=0;i<shnum;i++){const o=shoff+i*shentsize;secs.push({nameoff:b.readUInt32LE(o),type:b.readUInt32LE(o+4),flags:b.readUInt32LE(o+8),addr:b.readUInt32LE(o+12),off:b.readUInt32LE(o+16),size:b.readUInt32LE(o+20),link:b.readUInt32LE(o+24),entsize:b.readUInt32LE(o+36)});}
const str=(sec,o)=>{let p=sec.off+o,e=p;while(b[e])e++;return b.toString('latin1',p,e);};for(const s of secs)s.name=str(secs[shstr],s.nameoff);
const off2va=o=>{for(const s of secs)if(s.addr&&s.type!==8&&o>=s.off&&o<s.off+s.size)return o-s.off+s.addr;return -1;};
const va2off=v=>{for(const s of secs)if(s.addr&&s.type!==8&&v>=s.addr&&v<s.addr+s.size)return v-s.addr+s.off;return -1;};
const syms=new Map();for(const s of secs)if(s.type===2||s.type===11){const st=secs[s.link];for(let i=0;i<s.size/16;i++){const p=s.off+i*16;const v=b.readUInt32LE(p+4);if(v&&(b[p+12]&15)===2)syms.set(v,str(st,b.readUInt32LE(p)));}}
console.log('function symbols:',syms.size,'PIE/type:',b.readUInt16LE(16));
const cstr=v=>{const o=va2off(v);if(o<0)return null;let e=o;while(b[e]&&e-o<120)e++;const t=b.toString('latin1',o,e);return /^[\x20-\x7e]{4,}$/.test(t)?t:null;};
await cs.loadCapstone();const d=new cs.Capstone(cs.Const.CS_ARCH_X86,cs.Const.CS_MODE_32);
const want=process.argv[3].split('|');const tg=new Map();for(const w of want){let i=-1;const n=Buffer.from(w+'\0','latin1');while((i=b.indexOf(n,i+1))>=0){const v=off2va(i);if(v>0)tg.set(v,w);}}
console.log([...tg].map(([v,s])=>v.toString(16)+'='+s).join(' | '));
const text=secs.find(s=>s.name==='.text');const got=secs.find(s=>s.name==='.got.plt')||secs.find(s=>s.name==='.got');
const sortedSyms=[...syms.keys()].sort((a,c)=>a-c);const fn=v=>{let lo=0,hi=sortedSyms.length-1,r=0;while(lo<=hi){const m=(lo+hi)>>1;if(sortedSyms[m]<=v){r=sortedSyms[m];lo=m+1;}else hi=m-1;}return r;};
const hits=[];let off=text.off;const end=text.off+text.size;
while(off<end){let ins=[];try{ins=d.disasm(b.subarray(off,Math.min(off+16384,end)),{address:text.addr+off-text.off});}catch(e){}let used=0;for(const x of ins){used+=x.size;const m=x.opStr.match(/0x[0-9a-f]{5,}/g);if(m)for(const h of m){const v=parseInt(h,16);if(tg.has(v)||(got&&tg.has((got.addr+v)>>>0))||tg.has((got.addr-(0x100000000-v))>>>0)||tg.has(got.addr-v))hits.push(Number(x.address));}}if(ins.length>4&&off+used<end)used-=ins[ins.length-1].size;off+=used||1;}
console.log('xrefs:',hits.map(h=>h.toString(16)+' in '+(syms.get(fn(h))||'?')).join('\n       '));
if(process.argv[4]){const at=parseInt(process.argv[4],16),st=fn(at)||at-200;const ins=d.disasm(b.subarray(va2off(st),va2off(st)+(+process.argv[5]||900)),{address:st});
 for(const x of ins){let note='';const m=x.opStr.match(/0x[0-9a-f]{5,}/g);if(m)for(const h of m){const v=parseInt(h,16);for(const c of [v,got.addr-v,(got.addr+v)>>>0,(got.addr-(0x100000000-v))>>>0]){const n=syms.get(c)||cstr(c);if(n){note+='  ; '+(syms.get(c)?n:'"'+n+'"');break;}}}console.log(Number(x.address).toString(16),x.mnemonic,x.opStr,note);}}
})();
