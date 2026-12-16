const {geo,colour,mono,C}=require('./logo.js');const W=require('./word.js');
const [x0,y0,x1,y1]=geo({}).box,MW=x1-x0,MH=y1-y0;
// returns {w,h,body}; origin at the lockup's own top-left
function lockup({lang='en',cap=.58,align="base",gap=66,mark,ink,stack=false}){const w=W[lang],k=MH*cap/100,ww=w.w*k;
 if(stack){const g=64,top=MH+g,tw=Math.max(MW,ww),base=top-w.top*k;return {w:tw,h:base+w.bottom*k,body:`<g transform="translate(${(tw-MW)/2-x0} ${-y0})">${mark}</g><path fill="${ink}" transform="translate(${(tw-ww)/2} ${base}) scale(${k})" d="${w.d}"/>`}}
 const base=align==='base'?MH:MH/2+50*k;return {w:MW+gap+ww,h:Math.max(MH,base+w.bottom*k),body:`<g transform="translate(${-x0} ${-y0})">${mark}</g><path fill="${ink}" transform="translate(${MW+gap} ${base}) scale(${k})" d="${w.d}"/>`}}
module.exports={lockup,MW,MH};
