import json,sys
tag=sys.argv[1] if len(sys.argv)>1 else ''
P=dict(diner=(24,226,900),police=(985,94,570),home=(966,548,570))
A={}
imgs=''
for k,(x,y,w) in P.items():
    j=json.load(open(k+tag+'.json'));W,H=j['_size'];h=w*H/W
    A[k]=lambda n,j=j,x=x,y=y,w=w,h=h,dx=0,dy=0:[round(x+j[n][0]*w+dx),round(y+j[n][1]*h+dy)]
    imgs+=f'<img class="room" src="{k}{tag}.png" style="left:{x}px;top:{y}px;width:{w}px;height:{h:.0f}px">\n'
    print(k,x,y,w,round(h),{n:A[k](n) for n in j if n!='_size'})
d,p,h=A['diner'],A['police'],A['home']
ks=h('closet')
js=f"""K.init();
K.arrow([214,306],{d('loot',dx=-4,dy=-24)},{{bend:-26}});
K.arrow([792,292],{d('coolertop',dx=14,dy=-8)},{{bend:-24}});
K.arrow([716,872],{d('table',dx=30,dy=6)},{{bend:-24}});
K.arrow([1330,108],{p('locker',dx=4,dy=-15)},{{bend:-16}});
K.arrow([1500,626],{h('closettop',dx=0,dy=-4)},{{bend:-14}});
const c={h('closet')};for(const q of[[57,-16,68,-27],[59,2,73,1],[57,20,68,30]])K.line([c[0]+q[0],c[1]+q[1]],[c[0]+q[2],c[1]+q[3]],{{roughness:.8}});
K.arrow([92,872],{d('doorin',dx=0,dy=40)},{{bend:-30}});
"""
html=f"""<!doctype html><meta charset="utf-8"><link rel="stylesheet" href="../../kit/sheet.css"><script src="../../kit/node_modules/roughjs/bundled/rough.js"></script><script src="../../kit/kit.js"></script>
<style>.room{{position:absolute;filter:drop-shadow(0 22px 26px rgba(0,0,0,.65))}}.note{{white-space:nowrap;font-size:42px}}</style>
<div class="sheet"><div class="title">THREE ROOMS IN CLINTON</div><div class="sub">every room has one reason to go in</div><div class="num">SKETCH 4</div>
{imgs}
<div class="tag" style="left:60px;top:176px">THE DINER</div>
<div class="tag" style="left:985px;top:484px">POLICE OFFICE</div>
<div class="tag" style="left:975px;top:922px">A FAMILY'S HOME</div>
<div class="note" style="left:60px;top:244px">loot room,<br>as today</div>
<div class="note" style="left:560px;top:204px">new: kitchen, till<br>and cold room</div>
<div class="note" style="left:716px;top:872px">your tables stay</div>
<div class="note" style="left:950px;top:56px">search the locker for ammo</div>
<div class="note" style="left:1420px;top:490px">somebody<br>is knocking<br>in there</div>
<div class="note amber" style="left:56px;top:884px">zombies come in through the doors,<br>never out of nowhere</div>
<svg class="draw" id="d"></svg></div><script>{js}</script>"""
open('page.html','w').write(html)
