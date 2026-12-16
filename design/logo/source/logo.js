// The My Store mark: an open goods box with an M on it. Plain filled paths on a
// 512 canvas, no strokes and no masks. tool/make_icons.py draws the same
// measures: change both or neither.
const n=v=>(+v.toFixed(2)).toString(),P=p=>n(p[0])+' '+n(p[1]);
// One gap everywhere: between the flaps, and between the flaps and the box.
const BASE={gap:20,flapTop:96,flapBottom:188,boxBottom:418,left:112,foot:54,corner:10,ink:42};
// Up to 32 px: a wider gap and a heavier M.
const SMALL={...BASE,gap:30,flapBottom:184,ink:50};
// polygon with rounded corners [x,y,r]
const poly=pts=>{const N=pts.length;let d='';pts.forEach(([x,y,r],i)=>{const a=pts[(i+N-1)%N],b=pts[(i+1)%N];let u=[a[0]-x,a[1]-y],v=[b[0]-x,b[1]-y];const lu=Math.hypot(...u),lv=Math.hypot(...v);u=u.map(k=>k/lu);v=v.map(k=>k/lv);
 const t=r/Math.tan(Math.acos(u[0]*v[0]+u[1]*v[1])/2),s=u[0]*v[1]-u[1]*v[0]<0?1:0;d+=`${i?'L':'M'}${P([x+u[0]*t,y+u[1]*t])}A${n(r)} ${n(r)} 0 0 ${s} ${P([x+v[0]*t,y+v[1]*t])}`});return d+'Z'};
// outline of a line of width w with round ends and round outer corners
const outline=(pts,w)=>{const h=w/2,dir=(a,b)=>{const l=Math.hypot(b[0]-a[0],b[1]-a[1]);return [(b[0]-a[0])/l,(b[1]-a[1])/l]};
 const side=q=>{let d='';for(let i=0;i<q.length-1;i++){const u=dir(q[i],q[i+1]),o=[u[1]*h,-u[0]*h],s=[q[i][0]+o[0],q[i][1]+o[1]],e=[q[i+1][0]+o[0],q[i+1][1]+o[1]];
   if(i===0)d+=side.first?`M${P(s)}`:`A${n(h)} ${n(h)} 0 0 1 ${P(s)}`;
   if(i<q.length-2){const v=dir(q[i+1],q[i+2]),c=u[0]*v[1]-u[1]*v[0],o2=[v[1]*h,-v[0]*h],s2=[q[i+1][0]+o2[0],q[i+1][1]+o2[1]];
    if(c>0)d+=`L${P(e)}A${n(h)} ${n(h)} 0 0 1 ${P(s2)}`; // outer corner: round
    else{const t=h*(1-(u[0]*v[0]+u[1]*v[1]))/Math.abs(c);d+=`L${P([e[0]-u[0]*t,e[1]-u[1]*t])}`} // inner corner: sharp
   }else d+=`L${P(e)}`;side.first=false}return d};
 side.first=true;const a=side(pts),b=side([...pts].reverse());const u=dir(pts[0],pts[1]);return `${a}${b}A${n(h)} ${n(h)} 0 0 1 ${P([pts[0][0]+u[1]*h,pts[0][1]-u[0]*h])}Z`};
function geo(o){const {gap,flapTop:t,flapBottom:m,boxBottom:b,left:l,foot,corner:c,ink}={...BASE,...o},r=512-l,g=gap/2;
 const flapL=poly([[152,t,22],[256-g,t,c],[256-g,m,8],[96,m,22]]),flapR=poly([[360,t,22],[256+g,t,c],[256+g,m,8],[416,m,22]].reverse());
 const top=m+gap;const box=`M${P([l+c,top])}H${n(r-c)}A${c} ${c} 0 0 1 ${P([r,top+c])}V${n(b-foot)}A${foot} ${foot} 0 0 1 ${P([r-foot,b])}H${n(l+foot)}A${foot} ${foot} 0 0 1 ${P([l,b-foot])}V${n(top+c)}A${c} ${c} 0 0 1 ${P([l+c,top])}Z`;
 return {flaps:flapL+flapR,box,m:outline([[188,364],[188,272],[256,338],[324,272],[324,364]],ink),view:[l,t,r,b]}}
// box = main colour, flaps = second green, ink = the M
const colour=(box,flaps,ink,o)=>{const g=geo(o);return `<path fill="${flaps}" d="${g.flaps}"/><path fill="${box}" d="${g.box}"/><path fill="${ink}" d="${g.m}"/>`};
// one colour: the M is a hole
const mono=(c,o)=>{const g=geo(o);return `<path fill="${c}" fill-rule="evenodd" d="${g.flaps}${g.box}${g.m}"/>`};
// the app's own greens (lib/app/theme.dart)
const C={brand:'#059669',hero:'#065F46',deep:'#064E3B',bright:'#10B981',mint:'#6EE7B7',white:'#FFFFFF'};
module.exports={geo,colour,mono,C,BASE,SMALL};
