// The brand sheet (one 1440 px artboard). Usage: node sheet.js <out.html> [dc]   dc = wrapped for the Design canvas
const fs=require('fs');const {geo,colour,mono,C,SMALL}=require('./logo.js');const {lockup}=require('./lockup.js');
const W=1440,H=3558,dc=process.argv[3]==='dc';const g=geo({}),VB=g.box[0]+' '+g.box[1]+' 304 312';
const light=colour(C.ink,C.green,C.gold),dark=colour(C.white,C.mint,C.gold),small=colour(C.white,C.mint,C.gold,SMALL);
const svg=(vb,w,h,b,l,st='')=>`<svg viewBox="${vb}" width="${w}" height="${h}" ${l?`role="img" aria-label="${l}"`:'aria-hidden="true"'} style="display: block; flex: none;${st}">${b}</svg>`;
const lock=(o,h)=>{const l=lockup(o);return svg(`0 0 ${l.w.toFixed(1)} ${l.h.toFixed(1)}`,Math.round(h*l.w/l.h),h,l.body,o.lang==='bn'?'মাই স্টোর':'My Store')};
let gi=0;const icon=(s,r=.223)=>{const id='ig'+gi++,sm=s<=32;return svg('0 0 512 512',s,s,`<defs><linearGradient id="${id}" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#084A39"></stop><stop offset="1" stop-color="#042F24"></stop></linearGradient></defs><rect width="512" height="512" rx="${512*r}" fill="url(#${id})"></rect><g transform="translate(${sm?0:-5} ${sm?0:-2})">${sm?small:dark}</g>`,'My Store অ্যাপ আইকন')};
const h2=t=>`<h2 style="margin: 0; font-size: 34px; line-height: 1.3; font-weight: 700; color: #053B2D">${t}</h2>`;
const p=(t,st='')=>`<p style="margin: 0; font-size: 19px; line-height: 1.65; color: #3C4F48;${st}">${t}</p>`;
const sec=(b,bg='#FFFFFF')=>`<section style="box-sizing: border-box; width: 1440px; padding: 80px 96px; background: ${bg}">${b}</section>`;
const tile=(bg,b,h=250,bd='')=>`<div style="flex: 1 1 0; height: ${h}px; border-radius: 20px; background: ${bg};${bd} display: flex; align-items: center; justify-content: center">${b}</div>`;
const line=' box-shadow: inset 0 0 0 1px #DCE5E1;';
const step=(b,t,d)=>`<div style="flex: 1 1 0; display: flex; flex-direction: column; gap: 28px"><div style="height: 220px; display: flex; align-items: flex-end">${svg(VB,215,220,b)}</div><div style="display: flex; flex-direction: column; gap: 6px"><h3 style="margin: 0; font-size: 23px; line-height: 1.4; font-weight: 700; color: #053B2D">${t}</h3>${p(d)}</div></div>`;
const ghost=d=>`<path d="${d}" fill="#E3EAE7"></path>`;
const sw=(c,nm,hex,use,ink)=>`<div style="flex: 1 1 0; height: 190px; box-sizing: border-box; padding: 22px; border-radius: 20px; background: ${c};${c==='#FFFFFF'?line:''} color: ${ink}; display: flex; flex-direction: column; justify-content: space-between"><span style="font-size: 19px; font-weight: 700">${nm}</span><span style="display: flex; flex-direction: column; gap: 2px; font-size: 16px; line-height: 1.5"><span style="font-weight: 600">${hex}</span><span>${use}</span></span></div>`;
const sizes=[160,96,64,48,32,24,16].map(s=>`<div style="display: flex; flex-direction: column; align-items: center; gap: 14px">${icon(s)}<span style="font-size: 16px; color: #3C4F48">${s}px</span></div>`).join('');
const body=`<div style="width: ${W}px; height: ${H}px; background: #FFFFFF; font-family: 'Plus Jakarta Sans', 'Noto Sans Bengali', sans-serif; color: #053B2D; overflow: hidden">
<header style="box-sizing: border-box; width: 1440px; height: 620px; padding: 64px 96px; background: #053B2D; color: #FFFFFF; display: flex; flex-direction: column; justify-content: space-between">
<h1 style="margin: 0; font-size: 22px; line-height: 1.4; font-weight: 600">My Store-এর নতুন লোগো</h1>
<div style="display: flex; align-items: center; justify-content: space-between">${lock({lang:'en',mark:dark,ink:C.white},210)}<div style="padding: 1px; border-radius: 70px; background: #1C5A48">${icon(300)}</div></div>
<p style="margin: 0; font-size: 19px; line-height: 1.6; color: #CFE3DB">ছোট দোকান থেকে বড় দোকান, মাঝখানে লেনদেন।</p>
</header>
${sec(`<div style="display: flex; flex-direction: column; gap: 48px">${h2('লোগোটার মানে')}<div style="display: flex; gap: 48px">
${step(ghost(g.tallWhole)+`<path d="${g.arch}" fill="${C.ink}"></path>`,'ছোট দোকান','খোলা একটা দরজা। ব্যবসার শুরু এখান থেকে।')}
${step(ghost(g.arch)+`<path d="${g.tallWhole}" fill="${C.green}"></path>`,'বড় দোকান','পাশের দরজাটা উঁচু। হিসাব ঠিক থাকলে দোকান বাড়ে।')}
${step(light,'মাঝখানে লেনদেন','দুটো দরজা যেখানে মেলে সেটা সোনালি। দুটো মিলে “m”, মানে My Store।')}
</div></div>`)}
${sec(`<div style="display: flex; flex-direction: column; gap: 24px"><div style="margin-bottom: 16px">${h2('কোথায় কোনটা')}</div>
<div style="display: flex; gap: 24px">${tile('#FFFFFF',lock({lang:'en',mark:light,ink:C.ink},112))}${tile(C.ink,lock({lang:'en',mark:dark,ink:C.white},112))}</div>
<div style="display: flex; gap: 24px">${tile('#FFFFFF',lock({lang:'bn',cap:.54,mark:light,ink:C.ink},112))}${tile(C.ink,lock({lang:'bn',cap:.54,mark:dark,ink:C.white},112))}</div>
<div style="display: flex; gap: 24px">${tile('#FFFFFF',lock({lang:'en',stack:true,cap:.42,mark:light,ink:C.ink},168))}${tile(C.green,lock({lang:'bn',stack:true,cap:.42,mark:mono(C.white),ink:C.white},168))}${tile(C.gold,lock({lang:'en',stack:true,cap:.42,mark:mono(C.ink),ink:C.ink},168))}</div>
${p('সাদা বা হালকা জায়গায় রঙিনটা, গাঢ় জায়গায় সাদা লেখারটা। মেমো, সিল বা এক রঙের ছাপায় এক রঙেরটা।','; margin-top: 8px')}</div>`,'#EEF3F1')}
${sec(`<div style="display: flex; flex-direction: column; gap: 44px">${h2('ফোনের আইকন, বড় থেকে ছোট')}<div style="display: flex; align-items: flex-end; gap: 52px">${sizes}</div></div>`)}
${sec(`<div style="display: flex; flex-direction: column; gap: 40px">${h2('রঙ')}<div style="display: flex; gap: 20px">
${sw(C.ink,'গাঢ় সবুজ','#053B2D','পটভূমি, লেখা','#FFFFFF')}${sw(C.green,'সবুজ','#059669','হালকা জায়গায়','#04291F')}${sw(C.mint,'মিন্ট','#34D399','গাঢ় জায়গায়','#053B2D')}${sw(C.gold,'সোনালি','#FFB627','শুধু মাঝের অংশ','#053B2D')}${sw(C.white,'সাদা','#FFFFFF','গাঢ় জায়গায় লেখা','#053B2D')}</div></div>`,'#FFFFFF').replace('padding: 80px 96px','padding: 16px 96px 80px')}
${sec(`<div style="display: flex; gap: 64px; align-items: center"><div style="flex: none; padding: 40px; background: #FFFFFF; box-shadow: inset 0 0 0 2px #9DB5AB">${lock({lang:'en',mark:light,ink:C.ink},178)}</div><div style="display: flex; flex-direction: column; gap: 14px">${h2('ব্যবহারের নিয়ম')}${p('চারপাশে অন্তত “m”-এর একটা পায়ের সমান চওড়া জায়গা খালি রাখুন। নামসহ লোগো পর্দায় ১০০px আর ছাপায় ২৫mm চওড়ার চেয়ে ছোট করবেন না। রঙ বদলানো, টেনে লম্বা করা বা ছায়া দেওয়া যাবে না।')}</div></div>`,'#EEF3F1')}
</div>`;
const font='<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Noto+Sans+Bengali:wght@400;600;700&amp;family=Plus+Jakarta+Sans:wght@400;600;700&amp;display=swap">';
const close=s=>s.replace(/<(path|rect)([^>]*?)\/>/g,'<$1$2></$1>');
fs.writeFileSync(process.argv[2],dc?`<!doctype html>
<html lang="bn">
<head>
<meta charset="utf-8">
<title>My Store-এর নতুন লোগো</title>
<script src="./support.js"></script>
</head>
<body>
<x-dc>
<helmet>
${font}
<style>
body{margin:0}
a{color:#059669}a:hover{color:#053B2D}
</style>
</helmet>
${close(body)}
</x-dc>
<script type="text/x-dc" data-dc-script data-props='{"$preview":{"width":${W},"height":${H}}}'>
class Component extends DCLogic {
renderVals() { return {}; }
}
</script>
</body>
</html>
`:`<!doctype html><html lang="bn"><head><meta charset="utf-8"><title>My Store-এর নতুন লোগো</title>${font}<style>body{margin:0}</style></head><body>${close(body)}</body></html>`);
