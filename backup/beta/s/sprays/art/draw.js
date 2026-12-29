// draw.js: the twelve sprays as layers of flat color. Every layer is written as a white-on-black mask; spray.py sprays them.
const {chromium}=require('playwright');const fs=require('fs'),path=require('path');
const DARK=[24,21,18],CREAM=[242,232,208],AMBER=[245,166,52],BROWN=[186,104,56],OLIVE=[126,148,74],TEAL=[84,178,168],RED=[222,74,46],YEL=[255,206,84],BLUE=[120,160,210];
// T: words cut like a stencil. c = middle, top, w, h of the letters
const T=(s,c,top,w,h,o={})=>`<g class="t" data-s="${s}" data-c="${c}" data-top="${top}" data-w="${w}" data-h="${h}" ${o.rot?`transform="rotate(${o.rot} ${c} ${top+h/2})"`:''} ${o.fill?`data-fill="${o.fill}"`:''}></g>`;
const drip=(x,y,l,w=13)=>`<path d="M${x-w} ${y-6} Q${x-w/2} ${y+18} ${x-w/2} ${y+l} A${w*.62} ${w*.8} 0 1 0 ${x+w/2} ${y+l} Q${x+w/2} ${y+18} ${x+w} ${y-6}Z"/>`;
const S=(d,w,x='')=>`<path d="${d}" fill="none" stroke="#fff" stroke-width="${w}" stroke-linecap="round" stroke-linejoin="round" ${x}/>`;
const K='fill="#000" stroke="none"';
const E=(x,y,a,b,x2='')=>`<ellipse cx="${x}" cy="${y}" rx="${a}" ry="${b}" ${x2}/>`;
const bulb=(x,y,r)=>`<path d="M${x-r*.42} ${y+r*1.28} C${x-r*.42} ${y+r*.9} ${x-r} ${y+r*.62} ${x-r} ${y} A${r} ${r} 0 1 1 ${x+r} ${y} C${x+r} ${y+r*.62} ${x+r*.42} ${y+r*.9} ${x+r*.42} ${y+r*1.28}Z"/>`;
const screw=(x,y,r)=>[0,1,2].map(i=>`<rect x="${x-r*(.42-.05*i)}" y="${y+r*(1.38+.2*i)}" width="${r*(.84-.1*i)}" height="${r*.13}" rx="${r*.06}"/>`).join('')+`<path d="M${x-r*.2} ${y+r*1.98} h${r*.4} l${-r*.1} ${r*.12} h${-r*.2}Z"/>`;
const rays=(x,y,a,b,w,list)=>list.map(d=>{const t=d*Math.PI/180;return S(`M${x+Math.cos(t)*a} ${y-Math.sin(t)*a} L${x+Math.cos(t)*b} ${y-Math.sin(t)*b}`,w)}).join('');
const star=(x,y,r)=>`<path d="M${x} ${y-r} Q${x+r*.14} ${y-r*.14} ${x+r} ${y} Q${x+r*.14} ${y+r*.14} ${x} ${y+r} Q${x-r*.14} ${y+r*.14} ${x-r} ${y} Q${x-r*.14} ${y-r*.14} ${x} ${y-r}Z"/>`;
// Wally's head at x, y (between the eyes and the nose), r = half its width
const head=(x,y,r)=>({brown:E(x,y-r*.42,r*.80,r*.74)+E(x,y,r,r*.63),
 rim:[-1,1].map(s=>S(`M${x+s*r*.32} ${y+r*.34} Q${x+s*r*.45} ${y+r*.75} ${x+s*r*.40} ${y+r*1.16}`,r*.44)).join(''),
 cream:[-1,1].map(s=>`<path d="M${x+s*r*.17} ${y+r*.3} L${x+s*r*.51} ${y+r*.3} Q${x+s*r*.58} ${y+r*.8} ${x+s*r*.40} ${y+r*1.25} Q${x+s*r*.22} ${y+r*.8} ${x+s*r*.17} ${y+r*.3}Z"/>`).join('')+[-1,1].map(s=>E(x+s*r*.36,y+r*.18,r*.41,r*.34)).join(''),
 dark:E(x,y-r*.14,r*.2,r*.135)+[-1,1].map(s=>E(x+s*r*.4,y-r*.5,r*.13,r*.15)+[[.24,.14],[.46,.10],[.36,.30]].map(q=>E(x+s*r*q[0],y+r*q[1],r*.045,r*.045)).join('')+S(`M${x+s*r*.24} ${y-r*.83} Q${x+s*r*.4} ${y-r*.93} ${x+s*r*.56} ${y-r*.80}`,r*.07)).join('')+S(`M${x} ${y+r*.0} V${y+r*.36}`,r*.045),
 spark:[-1,1].map(s=>E(x+s*r*.4+r*.045,y-r*.55,r*.045,r*.045)).join('')});
const A={};
{const h=head(450,400,250);A['01-wally-waves']=[
 [BROWN,E(450,700,262,238)+E(450,560,215,120)+E(270,925,120,52)+E(630,925,120,52)+`<path d="M640 560 C760 560 800 440 800 330 C790 250 830 170 890 180 C960 200 950 330 925 430 C900 560 820 720 690 740Z"/>`+`<path d="M235 590 C120 640 80 740 110 800 C140 850 200 820 235 760Z"/>`],
 [DARK,S('M668 610 Q705 690 672 760',16)+S('M238 610 Q200 690 240 770',16)],
 [CREAM,E(450,800,150,105)],[BROWN,h.brown],[DARK,h.rim],[CREAM,h.cream],[DARK,h.dark],[CREAM,h.spark],
 [AMBER,S('M745 170 Q770 95 840 70',26)+S('M690 120 Q720 45 790 18',22)+S('M985 470 Q1010 400 1000 330',24)],
 [BROWN,drip(330,930,40)+drip(560,960,26)]];}
A['02-this-way']=[[CREAM,T('THIS WAY',512,120,880,300)+drip(196,414,46)],
 [AMBER,`<path d="M70 590 H560 V470 L960 690 L560 910 V790 H70 L150 690Z"/>`+drip(300,785,90,16)+drip(420,785,44)],
 [DARK,`<path d="M225 575 h26 v230 h-26Z M250 0Z"/>`+S('M600 545 L850 690 L600 835',0)]];
A['03-stay-in-the-light']=[[AMBER,rays(512,300,300,390,34,[-12,14,42,138,166,192])],[YEL,bulb(512,290,215)],
 [CREAM,screw(512,290,215)],[DARK,S('M470 545 V400 L420 300 L466 340 L512 285 L558 340 L604 300 L554 400 V545',20)],
 [CREAM,T('STAY IN',512,770-12,640,0)+''],[CREAM,'']];
A['03-stay-in-the-light']=[[AMBER,rays(512,250,262,352,36,[-14,14,42,90,138,166,194].filter(d=>d!=90))],[YEL,bulb(512,245,195)],[CREAM,screw(512,245,195)],
 [DARK,S('M474 480 V350 L428 252 L470 292 L512 236 L554 292 L596 252 L550 350 V480',19)],
 [CREAM,T('STAY IN',512,676,560,140)],[AMBER,T('THE LIGHT',512,836,820,150)+drip(330,980,14,11)]];
A['04-moon']=[[YEL,`<path d="M640 90 A420 420 0 1 0 930 690 A350 350 0 1 1 640 90Z"/>`+drip(420,905,70,15)+drip(545,925,34,12)],
 [CREAM,star(760,380,118)+star(905,190,62)+star(600,560,54)],[DARK,E(290,430,40,46)+E(235,590,26,28)+E(385,680,50,44)+E(330,250,24,26)]];
A['05-gg']=[[AMBER,T('GG',540,214,840,610)],[CREAM,T('GG',500,174,840,610)+drip(170,780,80,17)+drip(655,780,120,19)+drip(840,780,46,14)]];
A['06-hold-here']=[[CREAM,`<path d="M190 60 H834 V970 H730 V160 H294 V970 H190Z"/>`],[TEAL,`<rect x="318" y="184" width="388" height="786"/>`],[DARK,`<path d="M360 226h130v150h-130Z M534 226h130v150h-130Z"/>`+E(650,846,24,24)],
 [DARK,`<path d="M50 372 L962 318 L976 552 L62 612Z M54 636 L970 690 L958 922 L42 866Z"/>`],
 [AMBER,`<path d="M66 390 L946 338 L958 536 L78 594Z M70 654 L954 706 L942 904 L58 848Z"/>`+drip(250,850,70,13)+drip(760,890,50,12)],
 [DARK,T('HOLD',512,398,600,134,{rot:-3.4})+T('HERE',508,714,600,134,{rot:3.4})+[[118,440],[122,545],[905,392],[912,488],[112,705],[108,800],[905,756],[898,852]].map(p=>E(p[0],p[1],15,15)).join('')]];
A['07-helicopter']=[[YEL,`<path d="M300 660 L40 985 H470Z"/>`],
 [OLIVE,`<path d="M150 520 C150 430 270 350 400 340 L620 340 C680 340 700 400 740 420 L960 440 L965 480 L720 540 C690 640 600 660 520 660 H270 C190 660 150 610 150 520Z"/>`+`<path d="M905 445 L925 300 L985 300 L975 480Z M470 270 H590 L640 345 H430Z"/>`+`<path d="M508 200h36v80h-36Z"/>`],
 [CREAM,`<path d="M60 176 H990 V204 H60Z"/>`+E(526,190,44,26)+`<path d="M186 500 C200 440 270 390 340 384 V500Z M372 384 H470 V500 H372Z"/>`+S('M130 780 Q150 810 200 810 H680',22)+S('M330 660 L300 806 M560 660 L590 806',18)+E(950,390,20,20)],
 [DARK,`<path d="M508 384 H640 V610 H508Z"/>`+S('M910 330 L990 450 M990 330 L910 450',12)],
 [AMBER,`<path d="M156 548 H486 V584 H168Z M662 548 L712 536 L700 575 L662 584Z"/>`+E(300,668,38,26)+drip(420,582,60,11)],[OLIVE,drip(610,655,50,12)]];
A['08-no-signal']=[[CREAM,S('M512 250 L330 60 M512 250 L720 40',22)+E(330,60,24,24)+E(720,40,24,24)],
 [TEAL,`<path d="M130 240 H894 Q950 240 950 300 V810 Q950 870 894 870 H130 Q74 870 74 810 V300 Q74 240 130 240Z"/>`+`<path d="M210 865 L170 975 H230 L280 865Z M814 865 L854 975 H794 L744 865Z"/>`+drip(480,865,62,14)],
 [DARK,`<path d="M170 310 Q440 285 700 310 Q722 560 700 800 Q440 825 170 800 Q148 560 170 310Z"/>`+E(830,390,56,56)+E(830,540,56,56)+[640,686,732,778].map(y=>S(`M780 ${y} H880`,16)).join('')],
 [CREAM,T('NO',436,346,250,190)+T('SIGNAL',436,574,460,190)+S('M830 390 L860 355 M830 540 L812 500',16)]];
A['09-midnight-diner']=[[TEAL,S('M390 250 Q340 190 390 130 Q440 70 400 20',30)+S('M520 250 Q470 190 520 130 Q570 70 530 20',30)+S('M650 250 Q600 190 650 130 Q700 70 660 20',30)],
 [CREAM,`<path d="M210 290 H790 C790 480 730 640 600 640 H400 C270 640 210 480 210 290Z"/>`+S('M775 350 C930 330 930 540 720 560',46)+`<path d="M170 662 H830 Q790 712 700 712 H300 Q210 712 170 662Z"/>`],
 [DARK,`<path d="M250 312 H750 Q745 345 700 345 H300 Q255 345 250 312Z"/>`],[AMBER,`<path d="M530 385 A110 110 0 1 0 610 545 A90 90 0 1 1 530 385Z"/>`+star(590,440,40)],
 [AMBER,T('MIDNIGHT',512,744,800,112)],[CREAM,T('DINER',512,876,500,112)+drip(330,985,14,9)]];
A['10-out-alive']=[[YEL,`<path d="M400 190 L20 40 V330Z M624 190 L1004 40 V330Z M424 262 L150 650 H408Z M600 262 L874 650 H616Z"/>`],
 [CREAM,`<path d="M466 250 H558 L592 670 H432Z"/>`+`<path d="M380 670 H644 V712 H380Z"/>`+S('M512 20 V110',22)],
 [DARK,S('M478 330 L560 420 L464 510 L574 600 M546 330 L464 420 L560 510 L450 600',13)],
 [AMBER,`<path d="M400 120 H624 L660 250 H364Z"/>`],[DARK,E(440,185,30,38)+E(512,185,30,38)+E(584,185,30,38)],[YEL,E(440,185,17,24)+E(512,185,17,24)+E(584,185,17,24)],
 [CREAM,T('OUT',250,756,300,196)+drip(372,950,28,12)],[AMBER,T('ALIVE',690,756,500,196)+drip(560,950,34,12)]];
A['11-devil-bulb']=[[CREAM,`<path d="M300 330 C190 280 150 170 190 50 C230 140 300 180 400 200Z M724 330 C834 280 874 170 834 50 C794 140 724 180 624 200Z"/>`],
 [RED,bulb(512,450,300)],[CREAM,screw(512,440,300).replace(/$/,'')+''],
 [DARK,`<path d="M340 380 L470 440 Q440 500 390 490 Q340 470 340 380Z M684 380 L554 440 Q584 500 634 490 Q684 470 684 380Z"/>`+S('M350 570 L400 640 L440 585 L490 660 L534 585 L584 660 L624 585 L674 570',24)],
 [RED,drip(300,640,120,16)+drip(735,620,60,13)],[AMBER,rays(512,450,370,450,30,[-20,0,180,200])]];
{const h=head(330,300,220);A['12-alpha']=[
 [YEL,`<path d="M668 462 L1000 330 V700 L668 566Z"/>`],
 [BROWN,`<path d="M150 440 C90 520 70 640 80 730 H580 C590 640 570 520 510 440Z"/>`],[CREAM,`<path d="M210 730 C200 640 270 600 330 600 C390 600 460 640 450 730Z"/>`],
 [BROWN,h.brown],[DARK,h.rim],[CREAM,h.cream],[DARK,h.dark],[CREAM,h.spark],
 [DARK,`<path d="M440 464 H586 L636 432 H676 V596 H636 L586 564 H440Z"/>`],
 [AMBER,`<path d="M440 482 H580 V546 H440Z M596 484 L638 452 V576 L596 544Z M650 448 H664 V580 H650Z"/>`],
 [BROWN,`<path d="M440 700 C410 620 440 520 510 500 C556 494 566 560 540 600 C530 660 500 710 440 700Z"/>`],[DARK,S('M512 524 V572 M484 532 V580',10)],
 [CREAM,T('ALPHA',512,765,860,210)+drip(210,970,22,13)]];}
const page=`<!doctype html><style>@font-face{font-family:O;font-weight:700;src:url(${'file://'+path.resolve(__dirname,'../../../kit/node_modules/@fontsource/oswald/files/oswald-latin-700-normal.woff2')})}*{margin:0}body{background:#000}</style><body style="font:700 100px O">x<svg id="s" xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024" fill="#fff" style="position:absolute;left:0;top:0;background:#000"></svg>`;
(async()=>{const only=process.argv.slice(2);const b=await chromium.launch(),p=await b.newPage({viewport:{width:1024,height:1024}});fs.writeFileSync(__dirname+'/p.html',page);await p.goto('file://'+__dirname+'/p.html');await p.evaluate(()=>document.fonts.ready);
 const plan={};for(const[n,layers]of Object.entries(A)){if(only.length&&!only.some(o=>n.includes(o)))continue;plan[n]=[];let i=0;for(const[col,svg]of layers){if(!svg)continue;
  await p.evaluate(v=>{window.dev=v},n.startsWith('11'));await p.evaluate(svg=>{const s=document.getElementById('s');s.innerHTML='<g transform="'+(window.dev?'translate(77 14) scale(.85)':'translate(41 38) scale(.92)')+'">'+svg+'</g>';const c=document.createElement('canvas').getContext('2d');c.font='700 1000px O';
   for(const g of s.querySelectorAll('.t')){const t=g.dataset.s,W=+g.dataset.w,H=+g.dataset.h,gap=70;let x=0;const at=[];for(const ch of t){const m=c.measureText(ch);if(ch===' '){x+=230;continue}const l=-m.actualBoundingBoxLeft,r=m.actualBoundingBoxRight;at.push([ch,x-l,x,r-l]);x+=r-l+gap}x-=gap;
    const cap=c.measureText('H').actualBoundingBoxAscent,sx=W/x,sy=H/cap;let o='';const cut=Math.min(46,15/sx);
    for(const[ch,ox,l,w]of at){o+=`<text x="${ox}" y="0" font-family="O" font-weight="700" font-size="1000">${ch}</text>`;if('OADGPRB'.includes(ch)){const low='PR'.includes(ch)?-cap*.42:20;o+=`<rect x="${l+w*(ch==='A'?.5:.52)-cut/2}" y="${-cap-20}" width="${cut}" height="${low+cap+20}" fill="#000"/>`}}
    g.innerHTML=`<g transform="translate(${+g.dataset.c-W/2} ${+g.dataset.top+H}) scale(${sx} ${sy})">${o}</g>`}},svg);
  const f=`${n}_${i++}.png`;await p.screenshot({path:path.join(__dirname,'../mask',f)});plan[n].push([col,f])}}
 fs.writeFileSync(path.join(__dirname,'../mask/plan.json'),JSON.stringify(plan));await b.close()})();
