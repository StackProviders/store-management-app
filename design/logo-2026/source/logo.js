// The My Store mark: two shop doorways that stand together as an "m".
// The small one opens into the taller one; where they meet (gold) is the sale.
// Every number below is on a 512 canvas. No boolean operations, no strokes: plain filled paths.
const n=v=>(+v.toFixed(2)).toString(),P=(x,y)=>n(x)+' '+n(y),A=(r,s,x,y)=>`A${n(r)} ${n(r)} 0 0 ${s} ${P(x,y)}`;
const BASE={x0:104,x1:408,s:70,ta:156,tb:100,b:412,c:14,g:15};
const SMALL={x0:72,x1:440,s:80,ta:146,tb:80,b:432,c:8,g:22};
function geo(o){
 const {x0,x1,s,ta,tb,b,c,g}=Object.assign({},BASE,o),W=(x1-x0+s)/2,R=W/2,r=R-s;
 const a={x:x0,cx:x0+R,cy:ta+R},B={x:x0+W-s,cx:x0+W-s+R,cy:tb+R},xm=x0+W; // xm: right side of the shared leg
 const foot=(l,r0)=>`V${n(b-c)}${A(c,1,r0-c,b)}H${n(l+c)}${A(c,1,l,b-c)}`; // down at r0, across, up to l
 // where the small arch's outer curve (radius q) crosses the tall arch's outer curve
 const cross=q=>{const dx=B.cx-a.cx,dy=B.cy-a.cy,d=Math.hypot(dx,dy),m=(q*q-R*R+d*d)/(2*d),h=Math.sqrt(q*q-m*m);
  const c1=[a.cx+m*dx/d+h*dy/d,a.cy+m*dy/d-h*dx/d],c2=[a.cx+m*dx/d-h*dy/d,a.cy+m*dy/d+h*dx/d];return c1[1]<c2[1]&&c1[0]<c2[0]+999?(c1[0]<B.cx&&c1[1]<c2[1]?c1:c2):c2};
 const I=cross(R);
 // the gold leg = the exact overlap
 const gold=`M${P(...I)}${A(R,1,xm,a.cy)}${foot(B.x,xm)}V${n(B.cy)}${A(R,1,...I)}Z`;
 // small doorway and tall doorway without the shared leg; e tucks them under the gold so no hairline shows
 const e=1.5,inA=[a.cx+(I[0]-a.cx)*(R-e)/R,a.cy+(I[1]-a.cy)*(R-e)/R],inB=[B.cx+(I[0]-B.cx)*(R-e)/R,B.cy+(I[1]-B.cy)*(R-e)/R];
 const small=`M${P(x0,a.cy)}${A(R,1,...I)}L${P(...inB)}${A(R-e,0,B.x+e,B.cy)}V${n(a.cy)}H${n(B.x)}${A(r,0,x0+s,a.cy)}${foot(x0,x0+s)}Z`;
 const tall=`M${P(...I)}${A(R,1,x1,B.cy)}${foot(x1-s,x1)}V${n(B.cy)}${A(r,0,xm,B.cy)}V${n(a.cy)}H${n(xm-e)}${A(R-e,0,...inA)}Z`;
 // one colour: the small doorway whole, the tall one cut back by an even gap
 const arch=`M${P(x0,a.cy)}${A(R,1,xm,a.cy)}${foot(B.x,xm)}V${n(a.cy)}${A(r,0,x0+s,a.cy)}${foot(x0,x0+s)}Z`;
 const tallWhole=`M${P(B.x,B.cy)}${A(R,1,x1,B.cy)}${foot(x1-s,x1)}V${n(B.cy)}${A(r,0,xm,B.cy)}${foot(B.x,xm)}Z`;
 const J=cross(R+g),yk=a.cy-Math.sqrt((R+g)**2-(xm-a.cx)**2);
 const cut=yk>B.cy?`V${n(yk)}`:'';
 const tallCut=`M${P(...J)}${A(R,1,x1,B.cy)}${foot(x1-s,x1)}V${n(B.cy)}${A(r,0,xm,B.cy)}${cut}${A(R+g,0,...J)}Z`;
 return {gold,small,tall,mono:arch+tallCut,arch,tallWhole,box:[x0,tb,x1,b]};
}
const colour=(c1,c2,c3,o)=>{const g=geo(o);return `<path fill="${c1}" d="${g.small}"/><path fill="${c2}" d="${g.tall}"/><path fill="${c3}" d="${g.gold}"/>`};
const mono=(c,o)=>`<path fill="${c}" d="${geo(o).mono}"/>`;
const C={ink:'#053B2D',green:'#059669',mint:'#34D399',gold:'#FFB627',white:'#FFFFFF'};
module.exports={geo,colour,mono,C,BASE,SMALL};
