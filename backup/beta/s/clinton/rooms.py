import sys,os;sys.path.insert(0,'/tmp/claude-0/s/685061719814/scratchpad/beta/s/clinton')
from lib import *
which,res,smp=sys.argv[1],int(sys.argv[2]),int(sys.argv[3]);tag=sys.argv[4] if len(sys.argv)>4 else ''
HERE='/tmp/claude-0/s/685061719814/scratchpad/beta/s/clinton/'
reset();T=.8
# the town's materials
yel=mat('plaster',(.62,.45,.10),.9,kind='noise',col2=(.50,.35,.08),scale=.5)
red=mat('plinth',(.33,.025,.02),.75,kind='noise',col2=(.25,.02,.018),scale=.6)
brick=mat('brick',(.62,.13,.03),.9,kind='brick',col2=(.42,.075,.022))
sill=mat('W_sill',(.62,.55,.47),.7,kind='wood',col2=(.36,.29,.24))
plank=mat('W_plank',(.17,.075,.04),.8,kind='wood',col2=(.07,.028,.016))
rust=mat('rust',(.36,.11,.03),.8,.2,kind='noise',col2=(.20,.18,.19),scale=.9)
tile=mat('tile',(.21,.19,.15),.55,kind='tile',scale=1.25)
olive=mat('olive',(.11,.105,.065),.85,kind='noise',col2=(.07,.068,.045),scale=.35)
cap=mat('cap',(.40,.33,.24),.9);slab=mat('slab',(.20,.16,.12),.9,kind='noise',col2=(.13,.105,.08))
white=mat('white',(.80,.76,.66),.35);steel=mat('steel',(.42,.44,.46),.32,.85,kind='noise',col2=(.33,.35,.37),scale=.8);dsteel=mat('dsteel',(.10,.105,.11),.4,.7)
dark=mat('dark',(.03,.028,.026),.6);wood=mat('W_wood',(.33,.17,.07),.6,kind='wood',col2=(.17,.08,.03))
cloth=mat('coat',(.10,.13,.18),.95);skin=mat('skin',(.55,.36,.22),.8);hair=mat('hair',(.05,.03,.02),.9);jean=mat('jean',(.035,.05,.09),.95)
paper=mat('paper',(.75,.69,.54),.9);amber=mat('amberglow',(1,.55,.14),.4,emit=9);bulb=mat('bulb',(1,.62,.22),.4,emit=14)
green=mat('ammo',(.10,.13,.05),.6,.2);brass=mat('brass',(.75,.47,.12),.3,.9);cream=mat('cream',(.60,.54,.40),.5)
WARM=(1,.60,.27);BLUE=(.16,.36,1)
def floor(W,D,m):
    box(-T,-0,-.8,W+T,D+T,.8,slab,.03);box(0,0,0,W,D,.06,m,0)
def ammobox(x,y,z,rz=0,k=1):
    with at(x,y,z,rz=rz,k=k):
        box(-.7,-.35,0,1.4,.7,.85,green,.05);box(-.74,-.39,.72,1.48,.78,.2,green,.04);box(-.25,-.06,.92,.5,.12,.12,dsteel);box(-.45,-.37,.2,.9,.03,.35,mat('band',(.75,.42,.08),.6),0)
def crate(x,y,z,sx,sy,sz,rz=0):
    c=mat('W_crate',(.50,.29,.09),.7,kind='wood',col2=(.30,.15,.04))
    with at(x,y,z,rz=rz):
        box(-sx/2,-sy/2,0,sx,sy,sz,c,.04)
        for a in(-1,1):
            for b in(-1,1):
                for zz in(0,sz-.5):box(a*sx/2-.28 if a>0 else -sx/2-.05,b*sy/2-.28 if b>0 else -sy/2-.05,zz-.02,.33,.33,.54,dsteel,.03)
        for zz in(.12,sz-.42):
            box(-sx/2-.04,-sy/2-.04,zz,sx+.08,sy+.08,.3,c,.03)
if which=='diner':
    W,D,H=34,27,10.5;floor(W,D,tile);K=16.5   # K: the counter line
    # left wall: yellow over a red plinth, with a boarded window
    wall('y',0,0,D+T,H,T,yel,[(4.5,11,3.8,8.4)],cap);wall('x',D,0,W,H,T,yel,(),cap)
    # tiles in the kitchen
    box(0,D-.06,0,W,.08,5,mat('ktile',(.55,.52,.44),.3,kind='tile',scale=.8),0)
    box(0,0,.0,.14,K,2.5,red,.02);box(0,0,2.5,.5,K,.35,sill)
    window_left(4.5,3.8,6.5,4.6,sill,plank)
    # the hatch: a red wall with a white wooden top, a wooden frame, a beam above that holds the board
    box(0,K,0,1.2,.8,H,yel,0);box(0,K-.02,H,1.2,.84,.12,cap,0)
    box(5.2,K,0,16.3,.8,2.9,red,.02);box(4.9,K-.55,2.9,16.9,1.9,.35,sill)
    box(21.5,K,0,1.0,.8,H,yel,0);box(21.5,K-.02,H,1.0,.84,.12,cap,0)
    box(1.2,K-.0,8.9,20.3,.6,.45,sill)
    box(20.9,K-.12,3.2,.6,1.0,5.5,sill)
    # menu board, no name
    with at(17.6,K-.2,5.7):
        box(-3.1,-.05,0,6.2,.14,3.5,dark);box(-2.95,-.09,.12,5.9,.05,3.26,mat('menu',kind='img',img=HERE+'t_menu.png',emit=.35),0,fit=True)
    # the owner's round tables and stools
    def table(x,y,r=2.0):
        cyl(x,y,.05,1.0,.2,white);cyl(x,y,.2,.28,2.75,white);cyl(x,y,2.9,r,.28,white,seg=48,bev=.08)
        for i in range(4):
            a=R(45+90*i);X,Y=x+math.cos(a)*(r+1.05),y+math.sin(a)*(r+1.05);cyl(X,Y,.05,.6,.14,white);cyl(X,Y,.15,.2,1.6,white);cyl(X,Y,1.7,.85,.34,white,seg=40,bev=.1)
    table(10.5,7.9);table(19.2,9.8);table(26.0,4.2);table(17.6,3.3)
    for x in(8.2,11.6,15.0,18.4):cyl(x,K-2.2,.05,.65,.14,white);cyl(x,K-2.2,.15,.2,2.0,white);cyl(x,K-2.2,2.1,.85,.34,white,seg=40,bev=.1)
    # till on the counter
    with at(7.4,K+.2,3.25,rz=-8,k=1.25):
        box(-.9,-.7,0,1.8,1.5,.55,cream,.08);box(-.8,-.76,.08,1.6,.08,.36,dsteel);
        with at(0,.1,.55,rx=22):
            box(-.8,-.6,-.1,1.6,1.1,.55,cream,.08)
            for i in range(4):
                for j in range(3):box(-.62+i*.33,-.48+j*.3,.44,.24,.2,.1,[white,white,red][j],.03)
        box(-.6,.35,.8,1.2,.3,.85,cream,.06);box(-.5,.32,1.15,1.0,.05,.36,mat('tilldisp',(.2,.9,.45),.4,emit=2.2),0)
    # things on the counter
    for x,c in((11.6,red),(12.2,mat('must',(.75,.45,.04),.4)),(17.8,red)):cyl(x,K+.1,3.25,.2,.7,c);cyl(x,K+.1,3.95,.16,.3,c,r2=.04)
    cyl(16,K+.1,3.25,.55,.06,white);cyl(16,K+.1,3.3,.3,.5,white)
    # kitchen: stove with hood, sink, fridge, shelf
    with at(2.0,D):
        box(0,-2.6,0,4.6,2.5,3.1,steel,.06);box(.3,-2.68,.5,4,.1,1.8,dark)
        for i in(0,1):
            for j in(0,1):cyl(1.2+i*2.2,-1.9+j*1.2,3.1,.45,.1,dark)
        cyl(1.2,-1.9,3.2,.62,.85,steel);cyl(3.4,-.8,3.2,.7,.4,dark);rod((3.4,-1.4,3.45),(3.4,-2.9,3.5),.08,dark)
        box(-.2,-2.7,7.0,5,2.6,.9,steel,.1);box(1.3,-1.6,7.9,2,1.5,2.4,steel,.05)
        for i in range(4):cyl_x(.6+i*1.1,-2.72,2.75,.13,.12,dark)
    with at(7.4,D):
        box(0,-2.5,0,7.4,2.4,2.9,steel,.05);box(-.1,-2.6,2.9,7.6,2.5,.2,steel);box(.7,-2.1,2.95,2.4,1.6,.18,dark);rod((1.9,-.4,3),(1.9,-.4,4.4),.09,steel);rod((1.9,-.4,4.4),(1.9,-1.3,4.3),.09,steel)
        for i in range(5):cyl(5.6,-1.4,3.1+i*.09,.55,.07,white)
        cyl(4.2,-1.2,3.1,.4,.9,steel)
        for z in(5.4,7.2):
            box(0,-1.2,z,7.4,1.1,.14,sill)
        for i in range(6):cyl(.8+i*1.15,-.65,5.54,.36,[.5,.9,.7][i%3],[steel,red,white,cream][i%4])
        for i in range(5):cyl(1.0+i*1.3,-.65,7.34,.3,[.8,.6][i%2],[cream,steel,red][i%3])
    with at(16.0,D):   # a tall kitchen fridge of steel
        box(0,-2.6,.2,5.2,2.5,7.4,steel,.06)
        for i in(0,1):box(.1+i*2.55,-2.75,.4,2.45,.2,7.0,steel,.05);box(2.1+i*.75,-2.95,3.2,.14,.2,1.8,dsteel,.04)
    # hanging pan lamp of the kitchen (off) and the owner's lamps
    def lamp(x,y,z,on=True):
        rod((x,y,z+.8),(x,y,H+.4),.05,white);sph(x,y,z+.3,.72,white,.75);sph(x,y,z,.55,mat('owner',(1,.72,.10),.4,emit=10) if on else cream,.85)
    # beam for the lamps
    for x,y in((10.5,7.9),(19.2,9.8)):lamp(x,y,8.0)
    point(10.5,7.9,6.9,1700,WARM,.6);point(19.2,9.8,6.9,1700,WARM,.6);point(3.8,10.6,6.5,260,WARM,.4);point(8,D-4.2,8.4,1700,WARM,.5);box(2.4,D-1.9,6.95,3.6,.5,.06,bulb,0)
    # the walk-in cooler
    X,Y=24.2,18.6;Cw,Cd,Ch=W-X,D-Y,8.6
    co=mat('coolw',(.46,.50,.53),.35,.6,kind='noise',col2=(.38,.42,.46),scale=.7);ins=mat('inside',(.60,.74,.82),.4)
    box(X-.5,Y,0,.5,Cd,Ch,co,.03);box(X-.5,Y,Ch,.5,Cd,.12,cap,0)
    dw=5.2;dx=X+.9
    box(X-.55,Y-.04,0,dx-X+.55,.64,Ch+.03,co,.03);box(dx+dw,Y,0,W-dx-dw,.6,Ch,co,.03);box(dx,Y,7.4,dw,.6,Ch-7.4,co,.03);box(X-.57,Y-.06,Ch+.02,Cw+.57,.7,.14,cap,0)
    for a in((dx-.25,Y-.12,0,.3,.2,7.6),(dx+dw-.05,Y-.12,0,.3,.2,7.6),(dx-.25,Y-.12,7.35,dw+.5,.2,.3)):box(*a,dsteel)
    box(X,Y+.6,.06,Cw,Cd-.6,.05,ins,0);box(X,D-.12,0,Cw,.1,Ch,ins,0);box(X,Y+.6,0,.06,Cd-.6,Ch,ins,0)
    with at(dx,Y-.12,0,rz=-30):   # the heavy door, hinged left, a little open
        box(0,-.62,.12,dw-.1,.62,7.15,co,.12);box(.25,-.02,.4,dw-.6,.12,6.6,ins,.03);box(dw-1.0,-1.05,3.2,.35,.35,1.6,dsteel,.06);box(dw-1.1,-.75,3.35,.55,.2,.35,dsteel);box(dw-1.1,-.75,4.3,.55,.2,.35,dsteel)
        for z in(1.2,5.6):box(-.2,-.75,z,1.3,.2,.5,dsteel,.05)
    for z in(1.4,3.4,5.4):
        box(X+.5,D-2.3,z,Cw-.8,2.0,.12,steel)
        for i in range(5):
            c=[white,red,cream,mat('milk',(.35,.5,.65),.5),green][(i*2+int(z))%5]
            box(X+.9+i*1.65,D-2.0,z+.12,1.15,1.3,[1.0,.7,1.2][(i+int(z))%3],c,.05)
    for x in(X+.55,W-.4):box(x,D-2.3,0,.12,.12,6.6,steel);
    box(X+1.6,D-.6,7.6,5,.3,.3,mat('tube',(.55,.85,1),.4,emit=16))
    area((X+4.6,D-3,8.3),(X+4,Y+1,0),950,(.45,.78,1),5,3);point(X+3.4,Y+2.2,4.4,420,(.45,.78,1),.6)
    # the code door in the front, its rusty frame, open
    with at(3.0,0,0):
        for a in((0,-.1,0,.7,.95,8.9),(5.3,-.1,0,.7,.95,8.9),(-.05,-.15,8.2,6.1,1.05,.75)):box(*a,rust,.03)
        with at(.75,.5,0,rz=74):box(0,-.12,.1,4.5,.24,8.0,mat('codedoor',(.075,.062,.055),.7,.2),.05)
        box(-2.6,0,3.4,2.2,.28,2.9,rust,.03);box(-3.0,0,0,3.0,.6,2.4,red,.02);box(-3.0,-.2,2.4,3.0,1.0,.3,sill)
        for i in range(4):
            for j in range(3):
                c={(0,0):mat('kg',(.03,.55,.05),.5,emit=.4),(0,2):mat('kr',(.6,.02,.02),.5,emit=.4)}.get((i,j),dsteel)
                box(-2.35+j*.62,-.06,3.6+i*.64,.5,.08,.5,c,.02)
    # loot
    crate(2.4,13.8,.06,3.0,2.2,2.2,4);crate(2.3,13.9,2.26,2.4,1.9,1.5,-6);crate(5.5,14.2,.06,2.2,1.9,1.7,-10)
    ammobox(5.4,14.2,1.76,14,1.15);piece(['UMP45_Barrel','UMP45_Body','UMP45_Bolt','UMP45_Charge','UMP45_Mag','UMP45_Sight','UMP45_Stock','UMP45_Trigger'],rz=-62,x=2.5,y=13.6,z=3.80,k=1.6,file='Guns-1.glb',ry=90)
    
    with at(4.6,11.6,.06,rz=14,k=1.15):   # a green kit with a white cross
        gk=mat('kit',(.02,.26,.09),.5);box(-.85,-.42,0,1.7,.84,1.25,gk,.09);box(-.13,-.46,.25,.26,.06,.76,white,0);box(-.38,-.46,.5,.76,.06,.26,white,0);box(-.35,-.1,1.25,.7,.2,.18,dsteel,.04)
    area((-9,7.7,11.4),(7,7.7,0),5200,BLUE,1.6,1.6,80)
    finish(HERE+'diner'+tag,W,D,H,33,36,.02,dict(loot=(3.6,13.0,3.6),cooler=(X+3.5,Y,5),coolertop=(X+4,Y,Ch),door=(8.7,0,6.8),doorin=(6,0,3),stove=(4,D-2,5),till=(7.4,K,5),menu=(17.6,K,8.5),table=(26,4.2,3.2),window=(0,7.7,6)),res,smp)
if which=='police':
    W,D,H=27,21,10;floor(W,D,olive)
    wall('y',0,0,D+T,H,T,brick,[(1.2,5.6,0,8),(8.6,14.6,3.9,8.2)],cap);wall('x',D,0,W,H,T,brick,(),cap)
    window_left(8.6,3.9,6.0,4.3,sill,plank)
    # the way in, left
    for a in((-T-.1,.8,0,1.1,.45,8.3),(-T-.1,5.55,0,1.1,.45,8.3),(-T-.15,.75,7.95,1.2,5.3,.5)):box(*a,sill)
    with at(.2,5.5,0,rz=-28):box(0,-.0,.08,4.2,.24,7.8,plank,.04);sph(3.8,-.12,3.9,.16,brass)
    # lockers on the back wall, one open
    lk=mat('locker',(.17,.27,.28),.5,.2,kind='noise',col2=(.12,.20,.21),scale=.8);x=1.6;lw=1.95
    for i in range(4):
        a=x+i*(lw+.03);op=i==2
        if not op:
            box(a,D-1.9,.1,lw,1.85,7.2,lk,.05);box(a+.1,D-1.98,.3,lw-.2,.1,6.8,lk,.03)
            for z in(5.7,6.0,6.3):box(a+.5,D-2.0,z,lw-1.0,.05,.1,dark,0)
            box(a+lw-.42,D-2.1,3.6,.16,.16,.6,steel,.03)
        else:
            for b in((a,D-1.9,.1,.1,1.85,7.2),(a+lw-.1,D-1.9,.1,.1,1.85,7.2),(a,D-.1,.1,lw,.05,7.2),(a,D-1.9,.1,lw,1.85,.12),(a,D-1.9,7.2,lw,1.85,.12),(a,D-1.8,4.9,lw,1.7,.1),(a,D-1.8,2.5,lw,1.7,.1)):box(*b,lk,.02)
            ammobox(a+lw/2,D-1.0,2.6,0,1.05);ammobox(a+lw/2,D-1.0,.22,4,1.1);ammobox(a+lw/2,D-1.0,5.0,-3,1.0);ammobox(a+lw/2,D-1.0,1.2,-4,1.0)
            with at(a+lw,D-2.02,0,rz=-14):box(0,-.1,.2,lw-.05,.1,7.0,lk,.03)
            point(a+lw/2,D-1.6,4.3,60,(1,.68,.3),.15);LX=a+lw/2
    with at(5.4,D-5.2,.06,rz=-12):survivor(cloth,jean,skin,hair)
    # notice board: six gray cards and string
    bx,bz,bw,bh=10.6,3.7,6.6,4.6
    box(bx,D-.22,bz,bw,.2,bh,wood,.05);box(bx+.2,D-.27,bz+.2,bw-.4,.1,bh-.4,mat('cork',(.42,.23,.10),.95,kind='noise',col2=(.30,.15,.06),scale=3),0)
    g=mat('card',(.62,.61,.58),.8);g2=mat('card2',(.27,.27,.26),.9);C=[]
    for j in range(2):
        for i in range(3):
            cx,cz=bx+1.2+i*2.05+(j*.2-.1),bz+3.15-j*2.0+[.12,-.1,.06][i]
            with at(cx,D-.33,cz,ry=[4,-3,5,-5,2,-4][j*3+i]):
                box(-.58,-.02,-.72,1.16,.05,1.44,g,0);sph(0,-.03,.18,.26,g2,1.1);box(-.38,-.05,-.55,.76,.04,.5,g2,.02)
            C.append((cx,D-.44,cz+.62))
    st=mat('string',(.85,.55,.2),.8,emit=.25)
    for a,b in((0,4),(4,2),(1,3),(1,5),(0,1)):rod(C[a],C[b],.035,st)
    for c in C:sph(*c,.11,mat('pin',(.9,.55,.15),.4))
    # the cell, right at the back: bars in front and on its left, the door stands open
    cx,cy=19.2,13.2;bar=mat('bar',(.40,.41,.42),.4,.3);bh=8.6
    def bars(p,q,n):
        for i in range(n+1):
            t=i/n;rod((p[0]+(q[0]-p[0])*t,p[1]+(q[1]-p[1])*t,0),(p[0]+(q[0]-p[0])*t,p[1]+(q[1]-p[1])*t,bh),.095,bar)
        for z in(.25,4.3,bh):rod((*p,z),(*q,z),.13,bar)
    bars((cx,cy),(cx,D),9);bars((W-2.4,cy),(W,cy),3);rod((cx,cy,bh),(W,cy,bh),.15,bar);bars((cx,cy),(cx+.8,cy),1)
    ang=R(-108);dl=3.7;bars((cx+.85,cy),(cx+.85+dl*math.cos(ang),cy+dl*math.sin(ang)),4)
    box(cx+1.6,D-3.0,1.5,5.6,2.6,.35,mat('mattress',(.42,.40,.33),.95),.12);box(cx+1.5,D-3.1,1.2,5.8,2.8,.3,dsteel);box(cx+1.7,D-2.8,1.85,1.5,2.2,.35,white,.14)
    box(cx+4.0,D-3.05,1.6,3.0,2.7,.34,mat('blanket',(.16,.20,.13),.95),.1)
    for a in(1.6,7.0):box(cx+a,D-3.0,0,.15,.15,1.4,dsteel);box(cx+a,D-.5,0,.15,.15,1.4,dsteel)
    # two desks with lamps, a typewriter, an old computer
    def desk(x,y,rz,f):
        with at(x,y,.06,rz=rz):
            box(-3,-1.5,2.7,6,3,.22,wood,.05);box(-2.9,-1.4,0,1.7,2.8,2.7,wood,.04);box(1.2,-1.4,0,1.7,2.8,2.7,wood,.04);box(-1.2,1.2,.8,2.4,.12,1.9,wood)
            for sx in(-2.75,1.35):
                for z in(.25,1.1,1.95):box(sx,-1.47,z,1.4,.1,.7,wood,.03);box(sx+.45,-1.55,z+.32,.5,.1,.1,brass)
            f()
            with at(.2,-3.0,0,rz=165):chair(plank,mat('seat',(.14,.05,.03),.6))
    def dlamp(x,y,on=True):
        cyl(x,y,2.92,.48,.12,dark);rod((x,y,3),(x,y,4.4),.07,brass)
        with at(x,y-.1,4.45):box(-.95,-.4,0,1.9,.8,.42,mat('lampg',(.02,.20,.09),.25,emit=.5),.16);box(-.8,-.3,-.05,1.6,.6,.08,bulb,0)
    def d1():
        dlamp(-1.9,.6)
        with at(.6,-.1,2.92):   # typewriter
            box(-.95,-.8,0,1.9,1.7,.4,dark,.1);box(-.85,.1,.35,1.7,.7,.5,dark,.12);cyl_x(-1.1,.35,.95,.18,2.2,dsteel);box(-.7,.32,.9,1.4,.05,1.1,paper,0)
            for j in range(3):
                for i in range(8):cyl(-.72+i*.2,-.65+j*.22,.4+j*.05,.075,.08,cream,seg=8,bev=0)
        with at(2.2,-.4,2.92,rz=12):box(-.45,-.6,0,.9,1.2,.05,paper,0);
    def d2():
        dlamp(2.1,.6)
        with at(-.5,.25,2.92):
            box(-1.0,-.7,0,2.0,1.6,.4,cream,.06);box(-.85,-.6,.45,1.7,1.4,1.45,cream,.12);box(-.66,-.64,.68,1.32,.06,1.0,mat('crt',(.05,.35,.16),.3,emit=1.3),.02);box(-.9,-1.5,0,1.8,.6,.16,cream,.04)
        cyl(-2.3,-.5,2.92,.25,.55,red)
    desk(7.6,7.6,0,d1);desk(17.2,5.4,0,d2)
    # a file cabinet by the cell, papers on the floor
    box(W-10.3,D-2.2,0,2.0,2.1,4.4,mat('file',(.28,.27,.20),.5,.4),.05) if 0 else None
    for a,b,r in((12.6,9.6,20),(13.6,10.6,-30),(3.4,8.6,50),(22.4,8.2,15)):
        with at(a,b,.07,rz=r):box(-.5,-.65,0,1,1.3,.02,paper,0)
    point(5.7,7.9,4.2,650,WARM,.3);point(19.3,5.7,4.2,650,WARM,.3)
    point(11,12.5,9.5,2600,WARM,1.2)
    area((-9,11.6,11.4),(7,11.6,0),5200,BLUE,1.6,1.6,80);area((-6,3.4,6),(6,3.4,0),1500,BLUE,3,4,80)
    finish(HERE+'police'+tag,W,D,H,33,36,.02,dict(locker=(LX,D-2,4.6),lockertop=(LX,D-1,7.3),board=(bx+3,D-.3,6),cell=(cx+3,cy,5),door=(0,3.4,5),desk=(17,5,3)),res,smp)
if which=='home':
    W,D,H=30,22,10
    mint=mat('mint',(.40,.50,.36),.9,kind='noise',col2=(.33,.42,.31),scale=.5);boards=mat('boards',(.36,.17,.065),.55,kind='planks',col2=(.24,.105,.04))
    kid=mat('kidwall',(.30,.40,.50),.9,kind='noise',col2=(.25,.34,.44),scale=.5);floor(W,D,boards)
    BX,BY=12.6,13.0   # the children's room, back left
    wall('y',0,0,BY,H,T,mint,[(.8,4.8,0,7.8),(6.2,11.2,4.1,8.2)],cap);wall('y',0,BY,D+T,H,T,kid,(),cap)
    wall('x',D,0,BX,H,T,kid,(),cap);wall('x',D,BX,W,H,T,mint,(),cap)
    pl=mat('pinkred',(.33,.03,.025),.7);box(BX,D-.1,0,W-BX,.12,1.0,pl,.02);box(0,4.9,0,.12,BY-4.9,1.0,pl,.02)
    window_left(6.2,4.1,5.0,4.1,sill,plank)
    for a in((-T-.1,.4,0,1.1,.45,8.1),(-T-.1,4.75,0,1.1,.45,8.1),(-T-.15,.35,7.75,1.2,4.9,.5)):box(*a,sill)
    with at(.15,.9,0,rz=20):box(0,0,.08,3.8,.24,7.6,red,.04);sph(3.4,.3,3.8,.16,brass)
    # inner walls, cut low, with a door you look through
    d0,d1,h=3.6,8.8,5.0
    wall('x',BY,0,d0,h,.5,mint,(),cap);wall('x',BY,d1,BX+.5,h,.5,mint,(),cap);wall('y',BX+.5,BY+.5,D,h,.5,mint,(),cap)
    for a in((d0-.1,BY-.1,0,.4,.7,7.7),(d1-.3,BY-.1,0,.4,.7,7.7),(d0-.15,BY-.15,7.4,d1-d0+.3,.8,.45)):box(*a,sill)
    # beds
    def bed(x,c):
        with at(x,D,0):
            box(-1.8,-.35,0,3.6,.3,3.6,sill,.06);box(-1.7,-7.0,.6,3.4,6.8,.5,sill,.05);box(-1.6,-6.9,1.1,3.2,6.6,.6,white,.15);box(-1.68,-7.0,1.2,3.36,4.6,.62,c,.16);box(-1.2,-1.9,1.65,2.4,1.3,.45,white,.18);box(-1.8,-7.15,0,3.6,.25,2.0,sill,.05)
    bed(3.2,mat('bedA',(.55,.10,.07),.95));bed(9.0,mat('bedB',(.10,.22,.48),.95))
    box(5.3,D-1.6,0,1.5,1.4,2.2,wood,.05);cyl(6.05,D-.9,2.2,.3,.7,white);cyl(6.05,D-.9,2.9,.62,.8,mat('shadek',(1,.62,.25),.6,emit=4),r2=.4);point(6.05,D-1.6,4.4,520,WARM,.4)
    with at(7.6,BY+3.2,.06,rz=30):   # blocks and a ball on the floor
        for i,c in enumerate((red,mat('blk',(.7,.45,.05),.6),mat('blb',(.08,.2,.5),.6))):box(-.4+i*.75-.75*(i==2)*1.5,0,.62*(i==2),.6,.6,.6,c,.05)
    # the crayon drawing on the wall beside the door
    with at(10.9,BY-.04,1.5,ry=-3):box(-1.5,-.03,0,3.0,.04,2.3,mat('crayon',kind='img',img=HERE+'t_crayon.png',emit=.1),0,fit=True)
    # couch under the window, rug, lamp
    piece(['LR_Couch','LR_PillowA','LR_PillowB','LR_Throw'],rz=-90,x=1.9,y=8.6,k=.74)
    piece(['LR_Rug'],rz=90,x=7.6,y=7.4,z=.06,k=.72);piece(['LR_CoffeeTable','LR_Magazine','LR_Cans'],rz=90,x=7.0,y=8.2,z=.1,k=.72)
    # kitchen line on the back wall
    piece(['LR_Fridge'],rz=180,x=15.0,y=D-1.35);piece(['LR_Counter'],rz=180,x=18.8,y=D-1.15);piece(['LR_WallCabinets'],rz=180,x=18.8,y=D-.7,keepz=True)
    piece(['LR_Calendar'],x=22.2,y=D-.15,z=5.4)
    # the closet, a chair pushed under its handle
    cw=mat('W_closet',(.42,.24,.11),.6,kind='wood',col2=(.25,.13,.055));cx=24.0
    box(cx,D-2.6,0,4.8,2.6,8.0,cw,.06);box(cx-.2,D-2.8,8.0,5.2,2.8,.3,cw,.06)
    for i in(0,1):
        box(cx+.15+i*2.28,D-2.76,.35,2.2,.2,7.4,cw,.04)
        for z in(.8,4.3):box(cx+.5+i*2.28,D-2.84,z,1.5,.1,2.9,cw,.05)
    for i in(0,1):sph(cx+2.15+i*.5,D-2.98,4.0,.17,brass)
    with at(cx+2.4,D-4.95,.25,rx=-19):   # leaning, its back up under the handles
        chair(sill,red)
    # table, still set
    tx,ty=20.4,7.4
    box(tx-3.3,ty-2,2.75,6.6,4,.25,wood,.06)
    for a in(-3,2.7):
        for b in(-1.75,1.45):box(tx+a,ty+b,0,.3,.3,2.75,wood)
    for x,y,r in((-1.7,-1.2,0),(1.7,-1.2,0),(-1.7,1.2,0),(1.7,1.2,0)):
        cyl(tx+x,ty+y,3.0,.62,.07,white);cyl(tx+x,ty+y,3.05,.42,.05,cream);cyl(tx+x+.95,ty+y,3.0,.2,.5,[red,mat('cupb',(.08,.2,.45),.4)][x>0]);box(tx+x-.9,ty+y-.4,3.0,.08,.8,.03,steel,0)
    cyl(tx,ty,3.0,.75,.45,steel);cyl(tx,ty,3.4,.6,.1,mat('soup',(.55,.18,.04),.4))
    with at(tx-1.7,ty-3.0,.06,rz=180):chair(sill)
    with at(tx-1.7,ty+2.9,.06,rz=8):chair(sill)
    with at(tx+1.7,ty+2.9,.06,rz=-6):chair(sill)
    with at(tx+3.6,ty-3.9,.95,rz=40,rx=90):chair(sill)   # one lies on the floor
    # the lamp over the table
    rod((tx,ty,8.2),(tx,ty,10.6),.05,dark);cyl(tx,ty,7.3,1.15,.9,mat('shadeh',(.70,.25,.06),.6,emit=.35),r2=.45);sph(tx,ty,7.35,.42,bulb);point(tx,ty,6.7,3000,WARM,.5);point(20,17,9.5,900,WARM,1)
    piece(['LR_Plant'],x=29.0,y=1.5,k=1.0) if 0 else None
    area((-9,8.7,11.4),(7,8.7,0),5200,BLUE,1.6,1.6,80);area((-6,2.8,6),(6,2.8,0),1500,BLUE,3,4,80)
    finish(HERE+'home'+tag,W,D,H,33,36,.02,dict(closet=(cx+2.4,D-3,6.2),closettop=(cx+2.4,D-1,8.3),chair=(cx+2.4,D-5,3),beds=(9,D-3,2),drawing=(10.9,BY,3.4),door=(0,2.8,5),table=(tx,ty,3)),res,smp)
