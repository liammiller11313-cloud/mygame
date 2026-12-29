# Wally out of UI/TourFace.lua (its pieces, its colors), pleased, with a flashlight and ALPHA: the picture of the spray
H,HD,C,I,K,L='#8a6854','#64493a','#ba967b','#f2ecdc','#161414','#ffd68c'
def e(x,y,w,h,c,r=0,o=1): return f'<ellipse cx="{x}" cy="{y}" rx="{w/2}" ry="{h/2}" fill="{c}" opacity="{o}" transform="rotate({r} {x} {y})"/>'
def b(x,y,w,h,c,r=0): return f'<rect x="{x-w/2}" y="{y-h/2}" width="{w}" height="{h}" rx="{min(w,h)/2}" fill="{c}" transform="rotate({r} {x} {y})"/>'
def wally(rim='#f6efdd'):
    p=[]
    p.append(e(50,84,76,46,HD)); p.append(e(50,92,48,26,L)); p.append(e(50,93,31,15,'#fff0cd'))
    p.append(b(16,82,14,30,HD,28))
    p.append(e(50,40,68,60,H))
    for s in(-1,1): p.append(b(50+s*11,69,10,30,I,-s*4))
    p+= [b(50,62,25,19,K),e(50,67,14,8,'#c45c4e')]
    for s in(-1,1):
        p.append(e(50+s*12.5,53,30,24,C))
        for u in(-1,1): p.append(b(50+s*32,54+u*4,19,2.4,I,s*u*9))
    p.append(b(50,53.5,29,8,C)); p.append(e(50,42,15,10,K))
    for s in(-1,1):
        for q in(-1,1): p.append(b(50+s*18+q*3.6,31,10.5,4.4,K,q*42))
    # the flashlight and the flipper that holds it
    p.append('<g transform="rotate(-24 86 66)"><rect x="70" y="60.5" width="24" height="11" rx="2.4" fill="#c8702a"/><rect x="75" y="60.5" width="3" height="11" fill="#7d4418"/><path d="M93 60 L102 56 L102 76 L93 72 Z" fill="#2a2622"/><rect x="101" y="55.5" width="4" height="21" rx="1.6" fill="#ffe9b4"/></g>')
    p.append(b(78,76,26,13,HD,-34))
    return ''.join(p)
def body():
    return f'''<defs><linearGradient id="beam" x1="0" y1="1" x2="1" y2="0"><stop offset="0" stop-color="#ffd66e" stop-opacity=".95"/><stop offset="1" stop-color="#ffd66e" stop-opacity="0"/></linearGradient>
<filter id="paint" x="-20%" y="-20%" width="140%" height="140%"><feTurbulence type="fractalNoise" baseFrequency=".55" numOctaves="2" seed="4"/><feDisplacementMap in="SourceGraphic" scale="1.1"/></filter>
<filter id="fuzz" x="-40%" y="-40%" width="180%" height="180%"><feMorphology in="SourceAlpha" operator="dilate" radius="2.6"/><feGaussianBlur stdDeviation="1"/><feComponentTransfer result="a"><feFuncA type="linear" slope="3" intercept="-.6"/></feComponentTransfer><feFlood flood-color="#f6efdd"/><feComposite in2="a" operator="in" result="r"/><feTurbulence type="fractalNoise" baseFrequency="1.1" numOctaves="1" seed="9"/><feDisplacementMap in="r" scale="5" result="s"/><feMerge><feMergeNode in="r"/><feMergeNode in="s"/><feMergeNode in="SourceGraphic"/></feMerge></filter></defs>'''
word='<text x="66" y="134" text-anchor="middle" font-family="Oswald" font-weight="700" font-size="33" letter-spacing="3" fill="#ee9a33">ALPHA</text>'
import random; random.seed(3)
dots=''.join(f'<circle cx="{random.gauss(66,48):.1f}" cy="{random.gauss(72,44):.1f}" r="{random.uniform(.2,.8):.2f}" fill="#f6efdd" opacity=".55"/>' for _ in range(260))
spray=f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="-14 -8 172 158">{body()}{dots}<path d="M95 60 L150 12 L160 74 L101 72 Z" fill="url(#beam)"/><g filter="url(#fuzz)"><g>{wally()}{word}</g></g></svg>'
open('tex/spray.svg','w').write(spray)
css='<!doctype html><meta charset="utf-8"><link rel="stylesheet" href="../../../kit/sheet.css">'
bricks='''background:#6b3527;background-image:linear-gradient(#2a1a14 5px,transparent 5px),linear-gradient(90deg,#2a1a14 5px,transparent 5px),linear-gradient(#2a1a14 5px,transparent 5px),linear-gradient(90deg,#2a1a14 5px,transparent 5px);background-size:200px 160px,200px 160px,200px 160px,200px 160px;background-position:0 0,0 0,100px 80px,100px 80px'''
rows=''.join(f'<div style="position:absolute;left:{-100*(r%2)+c*200+3}px;top:{r*80+3}px;width:194px;height:74px;background:hsl({12+random.uniform(-4,4)} {44+random.uniform(-8,8)}% {24+random.uniform(-5,5)}%)"></div>' for r in range(13) for c in range(7))
open('tex/spraycard.html','w').write(css+f'<style>html,body{{width:1024px;height:1024px}}</style><div style="position:relative;width:1024px;height:1024px;background:#efe6cf"><div style="position:absolute;inset:44px;overflow:hidden;background:#241612">{rows}<div style="position:absolute;inset:0;background:radial-gradient(circle at 50% 45%,rgba(255,190,110,.22),rgba(0,0,0,.45))"></div><div style="position:absolute;left:20px;top:56px;width:900px">{spray}</div></div></div>')
open('tex/scrip.html','w').write(css+'''<style>html,body{width:1000px;height:460px;background:#d9c793}</style><div style="position:relative;width:1000px;height:460px;background:linear-gradient(#dccb99,#c9b682);color:#3a2a14"><div style="position:absolute;inset:22px;border:8px solid #6b4a1e"></div><div style="position:absolute;inset:40px;border:3px solid #6b4a1e"></div>
<svg style="position:absolute;left:70px;top:120px" width="220" height="220" viewBox="0 0 100 100"><path d="M50 4L96 50L50 96L4 50Z" fill="none" stroke="#a85f14" stroke-width="8"/><path d="M50 26L74 50L50 74L26 50Z" fill="#a85f14"/></svg>
<div style="position:absolute;left:310px;top:66px;width:640px;text-align:center;font:700 230px/1 Oswald;color:#a85f14">100</div><div style="position:absolute;left:310px;top:316px;width:640px;text-align:center;font:86px/1 Elite;letter-spacing:22px">SCRIP</div></div>''')
