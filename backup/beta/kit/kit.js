// kit.js: hand-drawn lines for the sketches. In the page: <svg class="draw" id="d"></svg>, then K.arrow([x1,y1],[x2,y2],{bend:40}) and so on.
const K=(()=>{const NS='http://www.w3.org/2000/svg';let svg,rc,seed=7;
 const init=()=>{svg=document.getElementById('d');rc=rough.svg(svg)};const o=(e)=>Object.assign({stroke:'#eeaa4a',strokeWidth:3.4,roughness:1.5,bowing:1.2,seed:seed++},e||{});
 const add=n=>{svg.appendChild(n);return n};
 return{init,
  line:(a,b,e)=>add(rc.line(a[0],a[1],b[0],b[1],o(e))),
  box:(x,y,w,h,e)=>add(rc.rectangle(x,y,w,h,o(e))),
  ring:(x,y,w,h,e)=>add(rc.ellipse(x,y,w,h,o(e))),
  path:(d,e)=>add(rc.path(d,o(e))),
  // an arrow from a to b, bent to one side by `bend`
  arrow:(a,b,e)=>{e=e||{};const k=e.bend||0,mx=(a[0]+b[0])/2,my=(a[1]+b[1])/2,dx=b[0]-a[0],dy=b[1]-a[1],l=Math.hypot(dx,dy)||1,cx=mx-dy/l*k,cy=my+dx/l*k;
   add(rc.path(`M${a[0]} ${a[1]} Q${cx} ${cy} ${b[0]} ${b[1]}`,o(e)));const t=Math.atan2(b[1]-cy,b[0]-cx),s=e.head||20;
   for(const q of[2.6,-2.6])add(rc.line(b[0],b[1],b[0]+Math.cos(t+q)*s,b[1]+Math.sin(t+q)*s,o(e)))},
  under:(x,y,w,e)=>add(rc.line(x,y,x+w,y+2,o(Object.assign({roughness:2.2},e))))}})();
