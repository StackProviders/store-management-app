// wordmark outlines -> compact paths, cap/letter height and baseline normalised: baseline y=0, 1 unit = 1 unit of cap height*100
const fs=require('fs');const O=JSON.parse(fs.readFileSync(__dirname+'/outlines.json','utf8'));
const parse=d=>{const out=[];const re=/([MLCQHVSTAz])([^MLCQHVSTAz]*)/gi;let m;d=d.replace(/^F\d/,'');while(m=re.exec(d)){out.push([m[1],(m[2].match(/-?\d+(?:\.\d+)?(?:[eE]-?\d+)?/g)||[]).map(Number)])}return out};
const subs=c=>{const r=[];for(const k of c){if(k[0]==='M')r.push([]);r[r.length-1].push(k)}return r};
const f=v=>(+v.toFixed(2)).toString();
const ser=(ss,sx,ox,oy)=>ss.map(s=>s.map(([c,a])=>{if(/[HVSTA]/.test(c))throw Error('cmd '+c);return (c==='z'?'Z':c)+a.map((v,i)=>f(i%2?(v-oy)*sx:(v-ox)*sx)).join(' ')}).join('')).join('');
const box=ss=>{const xs=[],ys=[];ss.flat().forEach(([c,a])=>a.forEach((v,i)=>(i%2?ys:xs).push(v)));return [Math.min(...xs),Math.min(...ys),Math.max(...xs),Math.max(...ys)]};
// English: capitals are 149 units at size 200; tracking tightened 1.5%, word space closed a little
const en=O[0];let E=subs(parse(en.d));
const order=E.map(s=>box([s]));const glyph=i=>[0,1,2,3,4,4,5,6,6][i];const shift=g=>-3*g-(g>=2?1:0);
E=E.map((s,i)=>s.map(([c,a])=>[c,a.map((v,j)=>j%2?v:v+shift(glyph(i)))]));
const bn=O[2];const B=subs(parse(bn.d));
const pack=(ss,base,ref)=>{const b=box(ss),k=100/ref;return {d:ser(ss,k,b[0],base),w:(b[2]-b[0])*k,top:(b[1]-base)*k,bottom:(b[3]-base)*k}};
module.exports={en:pack(E,en.baseline,149),bn:pack(B,bn.baseline,124.4)};
if(require.main===module)for(const k in module.exports){const v=module.exports[k];console.log(k,v.d.length,v.w,v.top,v.bottom)}
