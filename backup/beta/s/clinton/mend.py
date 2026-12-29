import re
s=open('rooms.py').read();l=open('lib.py').read()
def r(t,a,b,n=1):
    assert t.count(a)>=1,a
    return t.replace(a,b)
l=r(l,"box(-T+.1,y,z,.08,w,h,g,0)","box(-T+.1,y,z,.08,w,h,g,0).visible_shadow=False")
l=r(l,".inputs[1].default_value=.55",".inputs[1].default_value=.8;area((W*.9,-34,30),(W*.45,D*.4,2),fill,(.86,.86,1),26,16)")
l=r(l,"ex=0,extra=()","ex=.35,extra=(),fill=11000")
s=r(s,"cap=mat('cap',(.018,.015,.013),.9);slab=mat('slab',(.07,.06,.05),.9,kind='noise',col2=(.045,.04,.034))","cap=mat('cap',(.40,.33,.24),.9);slab=mat('slab',(.20,.16,.12),.9,kind='noise',col2=(.13,.105,.08))")
# crisper window light
for a in("area((-6,7.7,8.4),(7,7.7,0),2600,BLUE,5,4,70)","area((-6,11.6,8.6),(7,11.6,0),2300,BLUE,5,4,70)","area((-6,8.7,8.6),(7,8.7,0),2300,BLUE,5,4,70)"):
    s=r(s,a,a.replace('2600','5200').replace('2300','5200').replace('5,4,70','1.6,1.6,80').replace('(-6,','(-9,').replace(',8.4)',',11.4)').replace(',8.6)',',11.4)'))
s=r(s,"700,BLUE,4,6,70)","1500,BLUE,3,4,80)")
# diner
s=r(s,"a=R(45+90*i+x*7)","a=R(45+90*i)")
s=r(s,"table(8.6,10.2);table(17.5,10.2);table(26.2,10.8);table(14.0,3.9);table(24.0,3.4)","table(10.5,7.9);table(19.2,9.8);table(26.0,4.2);table(17.6,3.3)")
s=r(s,"((8.6,9.0),(17.5,9.0))","((10.5,7.9),(19.2,9.8))")
s=r(s,"point(13.2,9.0,6.9,2600,WARM,.8)","point(10.5,7.9,6.9,1700,WARM,.6);point(19.2,9.8,6.9,1700,WARM,.6);point(3.8,10.6,6.5,260,WARM,.4)")
s=r(s,"point(7.5,D-4,7.4,900,WARM,.5)","point(8,D-4.2,8.4,1700,WARM,.5);box(.4,D-1.9,6.95,3.8,.5,.06,bulb,0)")
s=r(s,"box(1.2,K,8.9,20.3,.8,1.6,yel,0);box(1.2,K-.02,H,20.3,.84,.12,cap,0);box(1.2,K-.12,8.6,20.3,1.0,.32,sill)","box(1.2,K-.0,8.9,20.3,.6,.45,sill)")
s=r(s,"at(13.6,K-.32,6.9)","at(17.6,K-.2,5.7)");s=r(s,"menu=(13.6,K,8.5)","menu=(17.6,K,8.5)")
s=r(s,"at(dx,Y-.12,0,rz=-58)","at(dx,Y-.12,0,rz=-30)")
s=r(s,"    # hanging pan lamp","""    with at(16.0,D):   # a tall kitchen fridge of steel
        box(0,-2.6,.2,5.2,2.5,7.4,steel,.06)
        for i in(0,1):box(.1+i*2.55,-2.75,.4,2.45,.2,7.0,steel,.05);box(2.1+i*.75,-2.95,3.2,.14,.2,1.8,dsteel,.04)
    # hanging pan lamp""")
s=r(s,"ammobox(3.0,11.3,.06,-20,1.15)","""
    with at(4.6,11.6,.06,rz=14,k=1.15):   # a green kit with a white cross
        gk=mat('kit',(.02,.26,.09),.5);box(-.85,-.42,0,1.7,.84,1.25,gk,.09);box(-.13,-.46,.25,.26,.06,.76,white,0);box(-.38,-.46,.5,.76,.06,.26,white,0);box(-.35,-.1,1.25,.7,.2,.18,dsteel,.04)""")
s=r(s,"rz=-80,x=2.4,y=13.7,z=3.80,k=1.35","rz=-62,x=2.5,y=13.6,z=3.80,k=1.7")
# police
s=r(s,"scale=.8);x=3.2;lw=1.95","scale=.8);x=1.6;lw=1.95");s=r(s,"(.10,.17,.17),.5,.45","(.17,.27,.28),.5,.2");s=r(s,"col2=(.07,.125,.13)","col2=(.12,.20,.21)")
s=r(s,"at(a+lw,D-1.92,0,rz=-62)","at(a+lw,D-2.02,0,rz=-14)")
s=r(s,"at(8.0,D-6.0,.06,rz=8)","at(5.4,D-5.2,.06,rz=-12)")
s=r(s,"bx,bz,bw,bh=12.0,3.6,6.6,4.6","bx,bz,bw,bh=10.6,3.7,6.6,4.6")
s=r(s,"cx,cy=19.4,11.6;bar=mat('bar',(.20,.21,.22),.35,.8)","cx,cy=19.2,13.2;bar=mat('bar',(.40,.41,.42),.4,.3)")
s=r(s,"ang=R(-68)","ang=R(-108)")
s=s.replace("    rod((12.8,9.5,8.6),(12.8,9.5,11.2),.05,dark);cyl(12.8,9.5,8.0,1.0,.6,mat('shade',(.10,.09,.07),.5),r2=.3);sph(12.8,9.5,8.0,.4,bulb);point(12.8,9.5,7.4,2300,WARM,.5)","    point(11,12.5,9.5,2600,WARM,1.2)")
s=r(s,"point(5.7,8.0,4.2,420,WARM,.3);point(19.3,5.8,4.2,420,WARM,.3)","point(5.7,7.9,4.2,650,WARM,.3);point(19.3,5.7,4.2,650,WARM,.3)")
# home
s=r(s,"at(cx+2.4,D-5.75,.12,rx=-19)","at(cx+2.4,D-4.95,.25,rx=-19)")
s=r(s,"(.75,.32,.09),.6,emit=1.1","(.70,.25,.06),.6,emit=.35")
s=r(s,"point(tx,ty,6.7,2300,WARM,.5)","point(tx,ty,6.7,3000,WARM,.5);point(20,17,9.5,900,WARM,1)")
open('rooms.py','w').write(s);open('lib.py','w').write(l)
