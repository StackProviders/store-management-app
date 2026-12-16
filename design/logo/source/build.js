// Builds the My Store logo files from logo.js (the mark) and word.js (the name).
// The app's and the website's own icons are drawn by tool/make_icons.py.
// Usage: node build.js <path to the sharp module>
const fs=require('fs'),path=require('path');const sharp=require(process.argv[2]||'sharp');
const {geo,colour,mono,C}=require('./logo.js');const WORD=require('./word.js');
const OUT=path.join(__dirname,'..');const put=(f,d)=>{const p=path.join(OUT,f);fs.mkdirSync(path.dirname(p),{recursive:true});fs.writeFileSync(p,d)};
const n=v=>+v.toFixed(2),NS='http://www.w3.org/2000/svg';
const doc=(w,h,vb,body,title)=>`<svg xmlns="${NS}" width="${n(w)}" height="${n(h)}" viewBox="${vb}"${title?` role="img" aria-label="${title}"`:''}>${body}</svg>`;
const raster=(body,vb,w,h)=>sharp(Buffer.from(doc(w,h,vb,body))).png({compressionLevel:9}).toBuffer();
const [x0,y0,x1,y1]=geo().view,MW=x1-x0,MH=y1-y0;
// [mark, colour of the name]
const LOOKS={colour:[colour(C.deep,C.bright,C.white),C.deep],'on-dark':[colour(C.white,C.mint,C.hero),C.white],'mono-dark':[mono(C.deep),C.deep],'mono-white':[mono(C.white),C.white]};
function lockup(lang,stacked,mark,ink){const w=WORD[lang],k=MH*(stacked?(lang==='bn'?.36:.4):(lang==='bn'?.5:.54))/100,ww=w.w*k;
 if(stacked){const W=Math.max(MW,ww),base=MH+56-w.top*k;return [W,base+w.bottom*k,`<g transform="translate(${n((W-MW)/2-x0)} ${-y0})">${mark}</g><path fill="${ink}" transform="translate(${n((W-ww)/2)} ${n(base)}) scale(${k.toFixed(4)})" d="${w.d}"/>`]}
 return [MW+62+ww,MH+w.bottom*k,`<g transform="translate(${-x0} ${-y0})">${mark}</g><path fill="${ink}" transform="translate(${MW+62} ${MH}) scale(${k.toFixed(4)})" d="${w.d}"/>`]}
(async()=>{
 for(const [look,[mark,ink]] of Object.entries(LOOKS)){const vb=`${x0} ${y0} ${MW} ${MH}`;
  put(`svg/mark-${look}.svg`,doc(MW,MH,vb,mark,'My Store'));put(`png/mark-${look}.png`,await raster(mark,vb,Math.round(1024*MW/MH),1024));
  for(const lang of ['en','bn'])for(const st of [false,true]){const [w,h,b]=lockup(lang,st,mark,ink),name=`logo-${lang==='en'?'english':'bangla'}-${st?'stacked':'horizontal'}-${look}`,v=`0 0 ${n(w)} ${n(h)}`,W=st?1200:2000;
   put(`svg/${name}.svg`,doc(w,h,v,b,lang==='en'?'My Store':'মাই স্টোর'));put(`png/${name}.png`,await raster(b,v,W,Math.round(W*h/w)))}}
 const icon=rx=>`<defs><linearGradient id="bg" x1="0" y1="0" x2="0.35" y2="1"><stop offset="0" stop-color="${C.brand}"/><stop offset="1" stop-color="${C.hero}"/></linearGradient></defs><rect width="512" height="512" rx="${rx}" fill="url(#bg)"/><g transform="translate(0 -1)">${LOOKS['on-dark'][0]}</g>`;
 put('svg/app-icon.svg',doc(512,512,'0 0 512 512',icon(114),'My Store'));put('svg/app-icon-square.svg',doc(512,512,'0 0 512 512',icon(0),'My Store'));
 put('png/app-icon-1024.png',await raster(icon(114),'0 0 512 512',1024,1024));
 console.log('logo files written');
})().catch(e=>{console.error(e);process.exit(1)});
