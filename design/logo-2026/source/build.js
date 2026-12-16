// Builds the My Store logo files from logo.js (the mark) and word.js (the name).
// The app's own icons are drawn by tool/make_icons.py.
// Usage: node build.js <path to the sharp module>
const fs=require('fs'),path=require('path');const sharp=require(process.argv[2]||'sharp');
const {geo,colour,mono,C,SMALL}=require('./logo.js');const {lockup,MW,MH}=require('./lockup.js');
const OUT=path.join(__dirname,'..');const put=(f,d)=>{const p=path.join(OUT,f);fs.mkdirSync(path.dirname(p),{recursive:true});fs.writeFileSync(p,d)};
const n=v=>+v.toFixed(2);const XML='http://www.w3.org/2000/svg';
const doc=(w,h,vb,body,title)=>`<svg xmlns="${XML}" width="${n(w)}" height="${n(h)}" viewBox="${vb}"${title?` role="img" aria-label="${title}"`:''}>${body}</svg>`;
const raster=async(svgBody,vb,w,h)=>sharp(Buffer.from(doc(w,h,vb,svgBody))).png({compressionLevel:9}).toBuffer();
const ink={colour:[colour(C.ink,C.green,C.gold),C.ink],'on-dark':[colour(C.white,C.mint,C.gold),C.white],'mono-dark':[mono(C.ink),C.ink],'mono-white':[mono(C.white),C.white]};
const grad=`<defs><linearGradient id="bg" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#084A39"/><stop offset="1" stop-color="#042F24"/></linearGradient></defs>`;
const onDark=o=>colour(C.white,C.mint,C.gold,o);
// the mark is heavier on its right; nudge it left a little so it looks centred
const NX=-5,NY=-2;const [x0,y0]=geo({}).box;
const iconBody=(size,{rx=0,small=size<=32}={})=>`${grad}<rect width="512" height="512" rx="${rx}" fill="url(#bg)"/><g transform="translate(${small?0:NX} ${small?0:NY})">${onDark(small?SMALL:{})}</g>`;
(async()=>{
 // ---- logo files
 for(const [v,[m,c]] of Object.entries(ink)){
  const svg=doc(MW,MH,`${x0} ${y0} ${MW} ${MH}`,m,'My Store');put(`svg/mark-${v}.svg`,svg);
  put(`png/mark-${v}.png`,await raster(m,`${x0} ${y0} ${MW} ${MH}`,1024*MW/MH,1024));
  for(const lang of ['en','bn'])for(const stack of [false,true]){const l=lockup({lang,stack,mark:m,ink:c,cap:stack?.42:lang==='bn'?.54:.58});
   const name=`logo-${lang==='en'?'english':'bangla'}-${stack?'stacked':'horizontal'}-${v}`,vb=`0 0 ${n(l.w)} ${n(l.h)}`,W=stack?1600:2400;
   put(`svg/${name}.svg`,doc(l.w,l.h,vb,l.body,lang==='en'?'My Store':'মাই স্টোর'));put(`png/${name}.png`,await raster(l.body,vb,W,Math.round(W*l.h/l.w)))}}
 put('svg/app-icon.svg',doc(512,512,'0 0 512 512',iconBody(512,{rx:114}),'My Store'));
 put('svg/app-icon-square.svg',doc(512,512,'0 0 512 512',iconBody(512),'My Store'));
 put('png/app-icon-rounded-1024.png',await raster(iconBody(1024,{rx:114}),'0 0 512 512',1024,1024));
 console.log('kit written');
})().catch(e=>{console.error(e);process.exit(1)});
