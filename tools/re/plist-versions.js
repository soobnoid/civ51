const fs=require('fs');const b=fs.readFileSync(process.argv[2]);
if(b.toString('latin1',0,6)!=='bplist'){const t=b.toString('utf8');const re=/<key>([^<]+)<\/key>\s*<(string|integer)>([^<]*)</g;let m;while((m=re.exec(t)))if(/version|build|identifier/i.test(m[1]))console.log(m[1],'=',m[3]);process.exit(0);}
const tr=b.length-32,offSize=b[tr+6],refSize=b[tr+7],num=Number(b.readBigUInt64BE(tr+8)),top=Number(b.readBigUInt64BE(tr+16)),tab=Number(b.readBigUInt64BE(tr+24));
const rd=(o,n)=>{let v=0;for(let i=0;i<n;i++)v=v*256+b[o+i];return v;};const off=i=>rd(tab+i*offSize,offSize);
function obj(i){let o=off(i);const t=b[o]>>4;let n=b[o]&15;o++;const len=()=>{if(n===15){const s=1<<(b[o]&15);o++;n=rd(o,s);o+=s;}};
 if(t===0)return n===8?false:n===9?true:null;if(t===1)return rd(o,1<<n);if(t===2)return (1<<n)===8?b.readDoubleBE(o):b.readFloatBE(o);
 if(t===5){len();return b.toString('latin1',o,o+n);}if(t===6){len();let s='';for(let k=0;k<n;k++)s+=String.fromCharCode(b.readUInt16BE(o+k*2));return s;}
 if(t===10){len();const a=[];for(let k=0;k<n;k++)a.push(obj(rd(o+k*refSize,refSize)));return a;}
 if(t===13){len();const d={};for(let k=0;k<n;k++)d[obj(rd(o+k*refSize,refSize))]=obj(rd(o+(n+k)*refSize,refSize));return d;}return '<type '+t+'>';}
const d=obj(top);for(const [k,v] of Object.entries(d))if(/version|build|identifier/i.test(k))console.log(k,'=',JSON.stringify(v));
