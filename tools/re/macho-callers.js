const L=require('./macho.js');(async()=>{const M=L.load(process.argv[2]);const d=await L.cap(64);
const tg=new Set(process.argv.slice(3).map(a=>parseInt(a,16)));
L.sweep(M,d,'__text',x=>{if((x.mnemonic==='call'||x.mnemonic==='jmp')&&tg.has(parseInt(x.opStr,16)))console.log('caller',L.fmt(M,x));});
})();
