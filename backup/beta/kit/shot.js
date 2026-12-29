// node shot.js <page.html> <out.png> [scale=2] [w=1600] [h=1000]
const {chromium}=require('playwright');const path=require('path');(async()=>{const[,,i,out,...r]=process.argv;const o=Object.fromEntries(r.map(a=>a.split('=')));
const b=await chromium.launch();const p=await b.newPage({viewport:{width:+(o.w||1600),height:+(o.h||1000)},deviceScaleFactor:+(o.scale||2)});p.on('console',m=>console.log('page:',m.text()));p.on('pageerror',e=>console.log('ERROR',e.message));
await p.goto('file://'+path.resolve(i));await p.evaluate(()=>document.fonts.ready);await p.waitForTimeout(250);await p.screenshot({path:out});await b.close();console.log(out)})();
