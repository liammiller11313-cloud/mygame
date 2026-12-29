import bpy,bmesh,math,re,sys,json,random
import numpy as np
from mathutils import Vector,Matrix
A=dict(a.split('=') for a in sys.argv[sys.argv.index('--')+1:])
MODE=A['mode'];W=int(A.get('w',400));SPP=int(A.get('spp',8));OUT=A['out']
LINES='/tmp/claude-0/s/685061719814/scratchpad/beta/shots/59b7f114/4-volt-lines.txt'
bpy.ops.wm.read_factory_settings(use_empty=True)
sc=bpy.context.scene
C2=lambda v:Vector((v[0],-v[2],v[1]))
lin=lambda c:tuple(((x/255)/12.92 if x/255<=.04045 else ((x/255+.055)/1.055)**2.4) for x in c)
mats={}
def mat(c,emit=0,rough=.55,alpha=1):
    k=(tuple(c),emit,rough,alpha)
    if k in mats:return mats[k]
    m=bpy.data.materials.new(str(k));m.use_nodes=True;b=m.node_tree.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value=(*lin(c),1);b.inputs['Roughness'].default_value=rough
    if emit:b.inputs['Emission Color'].default_value=(*lin(c),1);b.inputs['Emission Strength'].default_value=emit
    if alpha<1:b.inputs['Alpha'].default_value=alpha
    mats[k]=m;return m
def outline():
    if 'o' in mats:return mats['o']
    m=bpy.data.materials.new('o');m.use_nodes=True;t=m.node_tree;t.nodes.clear();n=t.nodes.new
    e=n('ShaderNodeEmission');e.inputs[0].default_value=(*lin((255,176,60)),1);e.inputs[1].default_value=3.2
    tr=n('ShaderNodeBsdfTransparent');g=n('ShaderNodeNewGeometry');lp=n('ShaderNodeLightPath');mx=n('ShaderNodeMixShader');o=n('ShaderNodeOutputMaterial')
    # the hull is only seen by the camera, and only its far side
    ma=n('ShaderNodeMath');ma.operation='MULTIPLY';t.links.new(g.outputs['Backfacing'],ma.inputs[0]);t.links.new(lp.outputs['Is Camera Ray'],ma.inputs[1])
    t.links.new(ma.outputs[0],mx.inputs[0]);t.links.new(tr.outputs[0],mx.inputs[1]);t.links.new(e.outputs[0],mx.inputs[2]);t.links.new(mx.outputs[0],o.inputs[0]);mats['o']=m;return m
def mesh(vs,fs,m,bev=0,smooth=False):
    me=bpy.data.meshes.new('m');me.from_pydata([C2(v) for v in vs],[],fs);me.materials.append(m)
    bm=bmesh.new();bm.from_mesh(me);bmesh.ops.recalc_face_normals(bm,faces=bm.faces);bm.to_mesh(me);bm.free()
    o=bpy.data.objects.new('m',me);sc.collection.objects.link(o)
    if bev:
        b=o.modifiers.new('b','BEVEL');b.width=bev;b.segments=2;b.limit_method='ANGLE'
    if smooth:
        for p in me.polygons:p.use_smooth=len(p.vertices)==4
    return o
BF=[(0,1,3,2),(4,6,7,5),(0,4,5,1),(2,3,7,6),(0,2,6,4),(1,5,7,3)]
def aabox(lo,hi,m,bev=.02):
    return mesh([(x,y,z) for x in(lo[0],hi[0]) for y in(lo[1],hi[1]) for z in(lo[2],hi[2])],BF,m,bev)
def Rm(rx,ry,rz):
    rx,ry,rz=map(math.radians,(rx,ry,rz))
    X=np.array([[1,0,0],[0,math.cos(rx),-math.sin(rx)],[0,math.sin(rx),math.cos(rx)]])
    Y=np.array([[math.cos(ry),0,math.sin(ry)],[0,1,0],[-math.sin(ry),0,math.cos(ry)]])
    Z=np.array([[math.cos(rz),-math.sin(rz),0],[math.sin(rz),math.cos(rz),0],[0,0,1]])
    return Y@X@Z
# ── the building, as measured
BEIGE,GRAY,BROWN,GLASS=(234,212,164),(150,142,137),(136,82,54),(150,180,196)
CUT=(255,214,140)
SLABS={'P2','P3','P10','P234','P248','P1','P6','P263','P280'}
parts=[]
for l in open(LINES):
    m=re.match(r'VOLT\d+ (P\d+)\|(.)\|([\d. ]+)\|([-\d. ]+)\|([-\d. ]+)\|([\d.]+)\|(\w+)\|(.?)\|(.*)',l.strip())
    if not m:continue
    n,sh,s,p,r,tr,sol,let,name=m.groups();s,p,r=[np.array(list(map(float,q.split()))) for q in(s,p,r)]
    parts.append((n,sh,s,p,r,float(tr),let,name))
def clip(lo,hi,box):
    lo=np.maximum(lo,box[0]);hi=np.minimum(hi,box[1]);return (lo,hi) if (hi-lo>.02).all() else None
def building(region,cutter=None,skip=()):
    for n,sh,s,p,r,tr,let,name in parts:
        if let=='M':
            R=Rm(*r);
            if MODE=='office':continue
            c=(236,236,214) if s[0]<1 else (150,186,132)
            v=[p+R@(np.array([x,y,z])*s/2) for x in(-1,1) for y in(-1,1) for z in(-1,1)];mesh(v,BF,mat(c));continue
        if let!='L' or n in skip or sh=='U' or sh=='T':continue
        if sh=='W':
            if MODE=='office':continue
            x0,x1=p[0]-5,p[0]+5;y0,y1=p[1]-5,p[1]+5;z0,z1=p[2]-5.5,p[2]+5.5
            mesh([(x0,y0,z0),(x1,y0,z0),(x0,y0,z1),(x1,y0,z1),(x0,y1,z1),(x1,y1,z1)],[(0,1,3,2),(2,3,5,4),(0,2,4),(1,5,3),(0,4,5,1)],mat(GRAY));continue
        frame=list(s)==[4,.4,8]
        if frame:e=np.array([.4,8,4]) if p[2]<3 or p[2]>107 else np.array([4,8,.4])
        else:e=np.abs(np.round(Rm(*r)))@s
        c=BROWN if frame else GLASS if name=='Window' else GRAY if n in SLABS else BEIGE
        lo,hi=p-e/2,p+e/2
        q=clip(lo,hi,region)
        if q is None:continue
        lo,hi=q;cut=False
        if cutter:
            t=cutter(n,lo,hi,p)
            if t is None:continue
            if t<hi[1]-.01:hi=hi.copy();hi[1]=t;cut=True
            if hi[1]-lo[1]<.05:continue
        if name=='Window':
            i=int(np.argmin(hi-lo));lo=lo.copy();hi=hi.copy();mid=(lo[i]+hi[i])/2;lo[i],hi[i]=mid-.12,mid+.12
            aabox(lo,hi,mat(GLASS,0,.15,.55 if MODE=='beta' else .8),0)
        else:
            aabox(lo,hi,mat(c),0)
            if cut or (cutter and not n in SLABS and hi[1]<9.7 and hi[1]>9.5):
                aabox((lo[0],hi[1],lo[2]),(hi[0],hi[1]+.07,hi[2]),mat(CUT,.35),0)
# ── furniture, in the way of VoltShop.lua
BLACK,WHITE,GREY,DARK=(27,42,53),(242,243,243),(163,162,165),(99,95,98)
YELLOW,RED,BLUE,GREEN,ORANGE=(245,205,48),(196,40,28),(13,105,172),(40,127,71),(218,133,65)
BRN,WOOD,CARD=(105,64,40),(160,95,53),(215,197,154)
class F:
    def __init__(s,x,z,turn,y=.6):s.p=np.array([x,y,z]);s.R=Rm(0,turn,0)
    def w(s,v):return s.p+s.R@np.array(v,float)
    def box(s,size,at,c,emit=0,yaw=0,find=False,tilt=0):
        q=Rm(tilt,yaw,0);h=np.array(size)/2;mk=lambda g:[s.w(np.array(at)+q@(np.array([x,y,z])*(h+g))) for x in(-1,1) for y in(-1,1) for z in(-1,1)]
        o=mesh(mk(0),BF,mat(c,emit),min(.05,min(size)/5))
        if find:mesh(mk(FIND),BF,outline())
        return o
    def cyl(s,long,wide,at,c,ax='y',emit=0,n=28,find=False):
        def mk(l,r):
            vs=[];
            for e in(-l/2,l/2):
                for i in range(n):
                    a=2*math.pi*i/n;u,v=r*math.cos(a),r*math.sin(a)
                    d={'y':(u,e,v),'x':(e,u,v),'z':(u,v,e)}[ax];vs.append(s.w(np.array(at)+d))
            return vs
        fs=[tuple(range(n)),tuple(range(n,2*n))]+[(i,(i+1)%n,n+(i+1)%n,n+i) for i in range(n)]
        o=mesh(mk(long,wide/2),fs,mat(c,emit),0,True)
        if find:mesh(mk(long+2*FIND,wide/2+FIND),fs,outline())
        return o
SZ=.92
FONT='/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf'
FIND=.1 if MODE=='beta' else .26
BOXES=[CARD,BLUE,CARD,RED,CARD,GREEN,YELLOW,CARD,GREY]
def shelf(f,turn,wide=5.6,deep=1.65,high=7.4):
    d=random.Random(turn)
    for k in(-1,1):f.box((.2,high,deep),(k*(wide/2-.1),high/2,deep/2),DARK)
    ins=wide-.4;c=turn*4
    for y in(.4,2.3,4.1,5.85):
        f.box((ins,.2,deep),(0,y,deep/2),DARK);x=.2-ins/2
        for _ in range(4):
            lg=.9+.3*d.randint(0,3)
            if x+lg>ins/2-.1:break
            t=min(.7+.2*d.randint(0,3),high-y-.3);c+=1
            f.box((lg,t,deep-.4),(x+lg/2,y+.1+t/2,deep/2),BOXES[c%9]);x+=lg+.2
def bench(f,wide=6.4,deep=2.2):
    f.box((wide,.3,deep),(0,2.9,deep/2),WOOD)
    for k in(-1,1):f.box((.3,2.75,deep-.3),(k*(wide/2-.4),1.375,deep/2),BRN)
    f.box((wide-1.1,.2,deep-.4),(0,.7,deep/2),BRN)
    f.box((1.6,.8,.9),(wide*.26,3.45,deep/2),RED);f.box((.8,.2,.2),(wide*.26,3.95,deep/2),BLACK)
    f.box((1.2,.9,1),(-wide*.3,3.5,deep/2),CARD);f.box((1.7,1.2,deep-.8),(-wide*.16,1.4,deep/2),BLUE)
def drum(f,across=3.8,deep=2.1):
    for z in(.15,deep-.15):f.cyl(.3,across,(0,across/2,z),WOOD,'z')
    f.cyl(deep-.6,across*.72,(0,across/2,deep/2),BLACK,'z');f.cyl(.1,across*.26,(0,across/2,deep+.03),BRN,'z')
def crates(f,wide=4.2,deep=2.4):
    b=2.3;x=b/2-wide/2
    f.box((b,2,deep-.1),(x,1,deep/2),WOOD);f.box((b-.4,1.6,deep-.5),(x,2.8,deep/2),BRN);f.box((wide-b-.2,1.3,deep-.5),(b/2+.1,.65,deep/2),CARD)
def counter(f,wide=7.4,deep=2):
    f.box((wide-.4,2.8,deep-.4),(0,1.4,deep/2),BLACK);f.box((wide-.4,.5,.1),(0,1.7,deep-.16),YELLOW);f.box((wide,.3,deep),(0,2.95,deep/2),WOOD)
    x=wide*.24;f.box((1.5,.6,1.1),(x,3.4,deep/2),DARK);f.box((1.3,.7,.3),(x,4.05,deep/2-.3),GREY)
def cabinet(f,wide=3.1,deep=1.3,high=7):
    f.box((wide,high,deep-.15),(0,high/2,(deep-.15)/2),GREY);f.box((wide-.6,high-.8,.15),(0,high/2,deep-.075),DARK)
    for i,c in enumerate([(96,255,120),(255,184,60),(96,255,120)]):f.cyl(.12,.44,((i-1)*wide*.24,high*.74,deep+.03),c,'z',2.5)
    f.box((.3,1.3,.2),(wide*.22,high*.48,deep+.03),RED)
def coil(f,wide=2.5,high=7):
    z=wide/2;x=-.25;f.box((wide,1.3,wide),(0,.65,z),DARK);f.box((wide+.06,.4,wide+.06),(0,.65,z),YELLOW);top=high-.5
    f.cyl(.6,1.8,(x,1.6,z),ORANGE);f.cyl(top-1.3,.72,(x,(top+1.3)/2,z),ORANGE);f.cyl(.35,1.9,(x,top+.15,z),GREY);f.cyl(.6,1.4,(x,top+.15,z),GREY)
def chair(f,c=BLUE):
    f.box((1.6,.25,1.6),(0,1.6,0),c);f.box((1.6,1.9,.25),(0,2.7,-.7),c)
    for a in(-.65,.65):
        for b in(-.65,.65):f.box((.2,1.5,.2),(a,.75,b),DARK)
def lockers(f,n=4,c=BLUE):
    for i in range(n):
        x=(i-(n-1)/2)*1.6;f.box((1.54,6.6,1.5),(x,3.3,.75),c)
        f.box((1.25,6.1,.08),(x,3.3,1.52),(38,128,196));f.box((.12,.6,.12),(x+.42,3.2,1.6),YELLOW)
        for k in range(3):f.box((.8,.1,.04),(x,5.4+.28*k,1.57),BLACK)
def walllamp(f,y):
    f.box((.9,.9,.3),(0,y,.15),DARK);f.box((.6,.6,.5),(0,y,.55),(255,226,160),6)
def light(x,y,z,power,size=(4,8),c=(255,222,172),down=True):
    d=bpy.data.lights.new('l','AREA');d.shape='RECTANGLE';d.size,d.size_y=size;d.energy=power;d.color=lin(c);o=bpy.data.objects.new('l',d);o.location=C2((x,y,z));o.visible_camera=False;sc.collection.objects.link(o);return o
def medbox(f,y,x=0,z=0):
    if MODE=='cut':f.cyl(.05,3.4,(x,y+.02,z),(255,190,80),emit=1.6)
    f.box((1.5,1,1),(x,y+.5,z),GREEN,find=True);f.box((.7,.22,.04),(x,y+.5,z+.52),WHITE);f.box((.22,.7,.04),(x,y+.5,z+.52),WHITE)
    f.box((.22,.04,.7),(x,y+1.02,z),WHITE);f.box((.7,.04,.22),(x,y+1.02,z),WHITE)
def ammo(f,y,x=0,z=0):
    if MODE=='cut':f.cyl(.05,3.0,(x,y+.02,z),(255,190,80),emit=1.6)
    f.box((1.7,1,1),(x,y+.5,z),(86,96,52),find=True);f.box((1.76,.2,1.06),(x,y+.8,z),(60,68,38));f.box((.9,.3,.05),(x,y+.42,z+.52),YELLOW)
def shopboard(f,text,w):
    f.box((w,1.25,.16),(0,0,0),BLACK);f.box((w-.2,1.05,.18),(0,0,0),WHITE)
    c=bpy.data.curves.new('t','FONT');c.body=text;c.size=SZ;c.align_x='CENTER';c.align_y='CENTER';c.extrude=.01;c.font=bpy.data.fonts.load(FONT);c.materials.append(mat(BLACK))
    o=bpy.data.objects.new('t',c);sc.collection.objects.link(o)
    X,Y,Z=[C2(f.R@np.array(v,float)) for v in((1,0,0),(0,1,0),(0,0,1))]
    M=Matrix((X,Y,Z)).transposed().to_4x4();M.translation=C2(f.w((0,-.03,.11)));o.matrix_world=M
def rooms():
    # SHOP: x 6.3..19.3, z 1..41, door z 12..16. Shelves on the hall's wall only.
    for i in range(3):shelf(F(6.4,24.2+5.75*i,90),i+1)
    f=F(16.9,26.6,270);counter(f,8.6,2)
    MODE=='cut' and f.cyl(.05,2.4,(-1.0,3.13,1),(255,190,80),emit=1.6);f.box((1,.9,.9),(-1.0,3.55,1),YELLOW,find=True);f.box((.3,.2,.3),(-1.0,4.1,1),BLACK);f.box((.9,.6,.8),(-3.2,3.4,1),RED);f.box((.7,.9,.7),(-2.2,3.55,1.1),BLUE)
    coil(F(18.9,35.6,270))
    f=F(14.0,6.0,0);f.box((6.4,1.5,3.4),(0,.75,0),WOOD);f.box((6.6,.2,3.6),(0,1.6,0),BRN)          # a low table with goods
    for i,c in enumerate([BLUE,CARD,GREEN,RED]):f.box((1.1,.9+.2*(i%2),1.2),(-2.3+1.5*i,2.2+.1*(i%2),-.8),c);f.box((1.0,.7,1.0),(-2.2+1.45*i,2.05,.8),(CARD,YELLOW,CARD,BLUE)[i])
    drum(F(8.6,1.2,0));f=F(8.9,14,0);f.box((4.2,.05,3.6),(0,.03,0),(60,92,70))
    # WORKSHOP: x -18.7..-5.7, z 1..41
    for i in range(2):shelf(F(-18.6,4.0+5.75*i,90),i+5)
    cabinet(F(-18.6,22.6,90))
    f=F(-18.6,33.0,90);bench(f,7.4,2.4);f.box((.25,1.6,.25),(.2,3.85,.6),DARK);f.box((1.1,.35,.8),(.2,4.75,.95),YELLOW);f.box((.7,.08,.5),(.2,4.56,.95),(255,230,170),emit=8)
    f.cyl(1.2,.5,(-.6,3.3,1.65),(235,235,225),'x',find=True)                                     # the fuse
    for e in(-1,1):f.cyl(.3,.58,(-.6+e*.55,3.3,1.65),ORANGE,'x')
    f=F(-11.6,24.2,14)                                                                           # a generator, open, being repaired
    for q in(-1,1):f.box((8,.04,.35),(0,.02,q*3),YELLOW);f.box((.35,.04,6.3),(q*4,.02,0),YELLOW)
    f.box((4.8,.3,3),(0,.35,0),BLACK);f.box((2.4,2.2,2.3),(-.9,1.6,0),ORANGE);f.box((1.7,1.7,1.9),(1.2,1.35,0),GREY);f.cyl(.4,1.3,(1.2,1.35,1.05),DARK,'z');f.box((1.9,.4,1.6),(-.9,2.9,0),BLACK)
    for a in(-2.2,2.2):f.box((.2,3.2,.2),(a,1.6,1.4),DARK);f.box((.2,3.2,.2),(a,1.6,-1.4),DARK);f.box((.2,.2,3),(a,3.2,0),DARK)
    f.box((1.4,.8,.9),(3.1,.4,2.1),RED);f.box((.8,.15,.15),(3.1,.9,2.1),BLACK)
    f=F(-8.4,2.4,0)
    for k in range(2):f.cyl(3.0,2.0,(-1.1+2.2*k,1.5,0),(BLUE,RED)[k]);f.cyl(.12,2.06,(-1.1+2.2*k,2.2,0),DARK)
    # STORE ROOM: x -18.7..-5.7, z 69..109, door z 94..98
    for i in range(3):shelf(F(-18.6,72.2+5.75*i,90),i+7)
    f=F(-18.6,92.4,90)                                                                          # the boards: planks in a stack
    for k in(-2.4,2.4):f.box((.4,.4,3.2),(k,.2,1.8),DARK)
    for y in range(6):
        for z in range(3):f.box((7.2,.3,.98),((.25 if (y+z)%2 else -.15),.55+.33*y,.75+1.08*z),(214,160,100) if (y+z)%2 else (188,132,78))
    drum(F(-18.6,100.4,90));drum(F(-18.6,105.0,90))
    crates(F(-9.6,69.2,0))
    f=F(-10.6,80.5,0);f.box((4.4,.3,4.4),(0,.3,0),BRN);f.box((2,1.8,2),(-1,1.35,-1),CARD);f.box((1.9,1.6,2),(1.05,1.25,-1),BLUE);f.box((2,1.5,1.9),(-1,1.2,1),CARD);f.box((1.7,1.3,1.7),(-1,2.9,-1),CARD);ammo(f,.45,1.05,1)
    # BREAK ROOM: x 6.3..19.3, z 69..109
    f=F(6.4,73.6,90);f.box((8,2.9,1.9),(0,1.45,.95),(196,170,120));f.box((8.1,.25,2.05),(0,3,1),DARK)       # kitchen counter
    for i in range(4):f.box((1.8,2.2,.08),(-3+2*i,1.5,1.94),(226,205,160))
    f.box((1.7,.12,1.1),(-1.6,3.15,1),GREY);f.cyl(.9,.14,(-1.6,3.5,.35),GREY);f.box((1,1.4,.9),(1.4,3.8,.8),BLACK);f.cyl(.5,.45,(1.4,3.4,1.35),(120,70,40));f.box((1.5,.9,1.1),(3,3.55,.8),RED)
    f=F(6.4,79.2,90);f.box((2.6,6.4,2),(0,3.2,1),WHITE);f.box((2.62,.08,2.04),(0,4.3,1),GREY);f.box((.14,1.2,.14),(-.9,5.2,2.05),DARK);f.box((.14,1.8,.14),(-.9,2.8,2.05),DARK)
    lockers(F(6.4,86.8,90),6)
    f=F(14.9,82.2,0);f.box((3.6,.3,7),(0,2.8,0),WOOD)
    for a in(-1.4,1.4):
        for b in(-3,3):f.box((.3,2.7,.3),(a,1.35,b),BRN)
    for b in(-1.8,1.8):chair(F(11.9,82.2+b,90),RED if b>0 else BLUE);chair(F(17.9,82.2+b,270),RED if b<0 else BLUE)
    f.cyl(.5,.4,(.8,3.2,1.9),WHITE);f.cyl(.5,.4,(-.9,3.2,-1.6),RED);f.box((1.3,.06,.9),(.3,2.98,.3),CARD,yaw=20);medbox(F(14.9,82.2,90),2.95,1.6,.3)
    f=F(13.6,106.6,180);f.box((6.6,1.3,2.6),(0,.9,0),(150,52,42));f.box((6.6,2.0,.7),(0,2.1,-1.1),(150,52,42))
    for a in(-3.1,3.1):f.box((.6,1.9,2.6),(a,1.2,0),(130,42,34))
    f=F(13.6,102,0);f.box((8,.05,5.6),(0,.03,0),(70,110,120));f.box((3.4,.25,1.7),(0,1.4,-.2),WOOD);f.box((2.8,1.3,.3),(0,.7,-.2),BRN);f.box((1.3,.8,.6),(-.4,1.9,-.2),ORANGE)
def office():
    y=10.6;W0=lambda x,z,t:F(x,z,t,y)
    f=W0(.4,14.2,90);f.p=f.p+np.array([-2.6,0,0]);f=W0(-3.2,14.2,90)                                   # desk faces +x
    f.box((6.4,.35,2.8),(0,3,0),WOOD);f.box((1.7,2.8,2.5),(-2.2,1.4,0),BRN);f.box((1.7,2.8,2.5),(2.2,1.4,0),BRN);f.box((2.8,2.0,.2),(0,1.9,1.05),BRN)
    f.box((1.6,.1,1.1),(.2,3.23,.2),WHITE,yaw=8);f.box((1,.7,.8),(-2.4,3.5,0),RED);f.box((1.2,.2,.3),(-2.4,3.95,0),BLACK)
    f.cyl(.15,.9,(2.3,3.25,-.2),DARK);f.cyl(1.5,.14,(2.3,4,-.2),DARK);f.cyl(.5,1.1,(2.3,4.8,-.2),GREEN);f.cyl(.1,.9,(2.3,4.52,-.2),(255,225,150),emit=8)
    # the key on the desk
    f.cyl(.14,.75,(1.0,3.28,.75),YELLOW,find=True);f.box((.95,.14,.2),(.35,3.28,.75),YELLOW,find=True)
    chair(W0(-5.6,14.2,90),BLACK);chair(W0(.9,12.2,270));chair(W0(.9,16.2,270))
    # the plan of the town
    f=W0(-7.66,14.2,90);f.box((9.6,6,.2),(0,6.2,.1),BRN);f.box((9,5.4,.08),(0,6.2,.24),(232,222,190))
    rd=(150,142,130)
    def pl(w,h,x,yy,c,e=0,z=.3):f.box((w,h,.06),(x,6.2+yy,z),c,e)
    pl(9,.42,0,-.35,rd);pl(.42,5.4,-1.2,0,rd,z=.302);pl(.34,2.9,2.4,1.2,rd,z=.304);pl(3.6,.34,2.7,1.45,rd,z=.306)
    for x,yy,w,h,c in[(-3.1,1.4,1.8,1.3,(196,120,84)),(-3.4,-1.6,1.4,1.2,(110,150,180)),(-2.0,-2.0,.7,.8,(196,120,84)),(.6,1.7,1.3,1.2,(110,150,180)),(.7,.5,1.4,.7,(196,120,84)),(3.6,2.2,1,.7,(196,120,84)),(3.5,.6,1.1,.8,(150,170,110)),(.6,-1.7,1.6,1.3,(150,170,110)),(3.2,-1.6,1.9,1.2,YELLOW)]:pl(w,h,x,yy,c)
    for x,yy in[(-3.1,1.4),(.6,1.8),(3.6,.6),(-2.6,-1.5),(3.2,-1.6)]:f.cyl(.18,.42,(x,6.2+yy,.42),RED,'z')
    for zz in(8.1,20.6):
        f=W0(-7.6,zz,90);f.box((1.7,4.6,1.7),(0,2.3,.85),GREY)
        for j in range(3):f.box((1.4,1.25,.06),(0,.9+1.4*j,1.73),(196,196,200));f.box((.5,.14,.14),(0,1.1+1.4*j,1.8),DARK)
    f=W0(6.4,8.4,0);f.box((1.3,1.2,1.3),(0,.6,0),(176,96,60));f.cyl(1.4,.2,(0,1.8,0),BRN);f.box((1.7,1.7,1.7),(0,3,0),GREEN,yaw=20);f.box((1.1,1.1,1.1),(.2,4.1,.1),(60,150,84),yaw=50)
    f=W0(.6,14.2,0);f.box((9.6,.06,8.4),(-.9,.03,0),(150,58,48));f.box((8.8,.07,7.6),(-.9,.035,0),(176,84,62))
def sign():
    def poly(pts,cx,cy,w,h,z,c,d=.4):
        # letters are read from the street, where +x is on the left
        n=len(pts);v=[(cx-(x-.5)*w,cy+(.5-y)*h,z+s*d/2) for s in(-1,1) for x,y in pts]
        mesh(v,[tuple(range(n)),tuple(range(n,2*n))]+[(i,(i+1)%n,n+(i+1)%n,n+i) for i in range(n)],mat(c),0)
    z=5.74
    poly([(0,0),(.27,0),(.5,.68),(.73,0),(1,0),(.62,1),(.38,1)],6.65,17.28,3.36,3.96,z,BLACK)
    n=32;o=[(.5+.5*math.cos(2*math.pi*i/n),.5+.5*math.sin(2*math.pi*i/n)) for i in range(n)];q=[(.5+.28*math.cos(2*math.pi*i/n),.5+.3*math.sin(2*math.pi*i/n)) for i in range(n)]
    for i in range(n):j=(i+1)%n;poly([o[i],o[j],q[j],q[i]],2.52,17.28,3.76,3.96,z,BLACK)
    poly([(0,0),(.26,0),(.26,.79),(1,.79),(1,1),(0,1)],-3.2,17.28,2.8,3.96,z,BLACK)
    poly([(0,0),(1,0),(1,.21),(.63,.21),(.63,1),(.37,1),(.37,.21),(0,.21)],-6.35,17.28,3.0,3.96,z,BLACK)
    poly([(.42,0),(.86,0),(.62,.38),(.9,.38),(.26,1),(.44,.55),(.14,.55)],-.64,18.4,3.16,5.6,z-.1,YELLOW,.5)
def man(x,z,shirt,pants,turn=0,torch=True):
    f=F(x,z,turn);f.box((2,2,1),(0,3,0),shirt);f.box((1.15,1.15,1.15),(0,4.6,0),(224,176,130));f.box((1.3,.5,1.3),(0,5.15,0),(70,44,30));f.box((1.3,.9,.4),(0,4.8,-.5),(70,44,30))
    f.box((1,2,1),(-.5,1,.45),pants,tilt=-24);f.box((1,2,1),(.5,1,-.45),pants,tilt=24)
    f.box((1,2,1),(1.5,3.1,-.2),shirt,tilt=20);f.box((1,2,1),(-1.5,3.3,.8),shirt,tilt=-75);f.box((.4,.4,1.1),(-1.5,3.4,2.1),BLACK)
    f.box((1.4,1.6,.7),(0,3.1,-.85),(86,96,52))
    d=bpy.data.lights.new('t','SPOT');d.energy=9000;d.spot_size=math.radians(44);d.spot_blend=.6;d.color=lin((255,240,205));d.shadow_soft_size=.1
    o=bpy.data.objects.new('t',d);p=C2(f.w((-1.5,3.4,2.8)));o.location=p;o.rotation_euler=(C2(f.w((-.6,.4,16)))-p).to_track_quat('-Z','Y').to_euler();sc.collection.objects.link(o)
def board2():
    shopboard_text(F(-2.8,16.5,180,8.35),'WORKSHOP',3.6)
def shopboard_text(f,t,w):
    global SZ
    SZ=.64;shopboard(f,t,w);SZ=.92
def key():
    d=bpy.data.lights.new('k','SUN');d.energy=.55 if MODE=='cut' else .8;d.angle=.2;d.color=lin((255,226,186));o=bpy.data.objects.new('k',d);o.rotation_euler=(-C2((5,8,-5))).to_track_quat('-Z','Y').to_euler();sc.collection.objects.link(o)
# ── camera
cam=bpy.data.cameras.new('c');co=bpy.data.objects.new('c',cam);sc.collection.objects.link(co);sc.camera=co;cam.clip_end=2000
wd=bpy.data.worlds.new('w');sc.world=wd;wd.use_nodes=True;bg=wd.node_tree.nodes['Background']
def aim(target,az,el,dist,w,h,span):
    a,e=math.radians(az),math.radians(el);d=np.array([math.cos(e)*math.cos(a),math.sin(e),-math.cos(e)*math.sin(a)]);p=np.array(target)+d*dist
    co.location=C2(p);co.rotation_euler=(C2(target)-C2(p)).to_track_quat('-Z','Y').to_euler();cam.sensor_fit='HORIZONTAL';cam.sensor_width=36;cam.lens=36*dist/span
    sc.render.resolution_x=w;sc.render.resolution_y=h
AZ,EL=float(A.get('az',8)),float(A.get('el',47))
if MODE=='cut':
    def cutter(n,lo,hi,p):
        if lo[1]>9.55:return None
        if n in('P3','P10','P234','P248'):return None
        if p[0]>17.5 and not n=='P2':
            return None if hi[1]<=9.7 and lo[1]>2.5 and hi[1]-lo[1]<7 else 2.6
        if n in('P299',):return 9.6
        if n in('P226','P228','P242','P244','P278','P283','P300','P304'):return 3.2
        if n in('P257','P259','P276','P277'):return None
        if n in('P295','P310'):return 9.6
        return 9.6
    building((np.array([-30,0,-5]),np.array([30,99,120])),cutter);rooms();man(1.6,44.5,(190,60,44),(48,58,84))
    for x,z,p in[(12.8,12,1.0),(12.8,30,1.0),(-12.2,12,1.0),(-12.2,30,1.0),(12.8,78,1),(12.8,99,1),(-12.2,78,1),(-12.2,99,1)]:light(x,9.3,z,2700*p,(4,7))
    for z in(8,30,46,64,80,100):light(.3,9.3,z,900,(5,8),(255,222,176))
    for z in(27,95,83,14.8):walllamp(F(-18.66,z,90),6.9)
    for q in(-13,13):
        if MODE=='cut':light(q,9.3,55,1500,(8,20))
    key()
    bg.inputs[0].default_value=(*lin((120,142,196)),1);bg.inputs[1].default_value=.42
    aim((.3,3.4,55),AZ,EL,330,W,int(W*float(A.get('ar',.52))),float(A.get('span',122)))
    pts={'shop':(12.5,.6,16.5),'work':(-10.5,.6,16),'store':(-11,.6,100),'brk':(13,.6,94),'battery':(15.9,4.9,25.6),'fuse':(-16.9,3.9,33.6),'boards':(-15.6,2.5,92.4),'ammo':(-9.5,2.2,81.5),'med':(15.1,4.8,80.3),
     'gate':(.3,.6,0),'nearout':(19.8,.6,55),'farout':(-19,4,55),'ramp':(.3,10.6,60),'o1':(9.3,10.6,6),'o2':(9.3,10.6,23.5),'o3':(-8.7,10.6,23.5),'o4':(-8.7,10.6,6),'hall':(10,.6,55),'counter':(16,3.6,30),'gen':(-11.6,3,24),
     'corner0':(20.3,.4,0),'corner1':(20.3,.4,110),'corner2':(-19.7,9.6,110),'corner3':(-19.7,9.6,0),'lock':(8,7,87),'couch':(13.6,3,107)}
if MODE=='office':
    def cutter(n,lo,hi,p):
        if n in('P263','P6','P262','P267','P5','P16','P13','P114'):return None
        if n in('P249','P273','P246','P282'):return 13.8
        if n=='P264':return None
        return 20.6
    building((np.array([-8.66,9.6,5.9]),np.array([9.34,30,23.5])),cutter,skip=('P226','P228','P278','P283'));office()
    # the floor under the front room: the two long slabs and the middle one, drawn as one
    light(-1,19.5,14,1500,(8,8));light(-3,19,9,500,(8,3))
    l=light(-1,17,-9,2600,(14,4),(255,214,150));l.rotation_euler=(C2((0,17,6))-C2((-1,17,-9))).to_track_quat('-Z','Y').to_euler()
    walllamp(F(-7.66,20.6,90,10.6),6.6)
    for q in(-13,13):
        if MODE=='cut':light(q,9.3,55,1500,(8,20))
    key()
    bg.inputs[0].default_value=(*lin((120,142,196)),1);bg.inputs[1].default_value=.42
    aim((.3,14,14),AZ,EL,330,W,int(W*float(A.get('ar',.8))),float(A.get('span',34)))
    pts={'map':(-7.4,17.5,14.2),'mapedge':(-7.4,14.6,18.6),'mapedge2':(-7.4,17.5,10),'key':(-2.4,13.9,13.2),'door':(8.84,10.6,14),'c0':(9.3,9.6,6),'c1':(9.3,9.6,23.5),'c2':(-8.7,9.6,23.5),'c3':(-8.7,9.6,6),'top':(-8.6,22.6,6),'top2':(9.3,22.6,6)}
if MODE=='beta':
    building((np.array([-60,-5,-5]),np.array([60,99,140])));rooms()
    shopboard(F(3.5,16.5,180,8.35),'SHOP',3.6)
    board2()
    aabox((-300,-.5,-300),(300,.15,400),mat((92,110,64)),0)
    f=lambda x,z,p:light(x,9.0,z,p,(1.2,5),(255,238,206))
    for x,z in[(12.8,14),(12.8,30),(-12.2,14),(-12.2,30)]:
        f(x,z,1300);g=F(x,z,0);g.box((.86,.2,4.6),(0,8.7,0),GREY);g.box((.5,.2,4.2),(0,8.52,0),(255,226,165),7)
    for z in(9,28):
        light(.3,8.9,z,620,(1.2,5),(255,238,206));g=F(.3,z,0);g.box((.86,.2,4.6),(0,8.88,0),GREY);g.box((.5,.2,4.2),(0,8.7,0),(255,226,165),5)
    light(.3,8.9,46,1500,(8,3),(255,238,206));light(12,9,55,600,(4,8));light(-12,9,55,600,(4,8));light(.3,9,85,300,(4,10))
    l=light(.35,6.8,2.6,420,(1,1),(255,244,218));l.rotation_euler=(C2((0,4,30))-C2((.35,6.8,2.6))).to_track_quat('-Z','Y').to_euler()
    bg.inputs[0].default_value=(*lin((92,112,168)),1);bg.inputs[1].default_value=.8
    # the tester's eye, worked out from twelve corners in his picture
    p=np.array([.355,6.613,4.914]);yaw,pit=-.01004,-.06486
    co.location=C2(p);co.rotation_euler=(C2((math.sin(yaw)*math.cos(pit),math.sin(pit),math.cos(yaw)*math.cos(pit)))).to_track_quat('-Z','Y').to_euler()
    cam.sensor_fit='HORIZONTAL';cam.sensor_width=36;cam.lens=36*738.16/1920;cam.clip_start=.05
    sc.render.resolution_x=W;sc.render.resolution_y=round(W*1043/1920);pts={'L':(13,3,28),'R':(-17,3.5,33)}
r=sc.render;r.engine='CYCLES';sc.cycles.samples=SPP;sc.cycles.use_denoising=True;sc.cycles.max_bounces=6;sc.cycles.transparent_max_bounces=24;sc.cycles.sample_clamp_indirect=4
r.film_transparent=MODE!='beta';r.image_settings.file_format='PNG';r.image_settings.color_mode='RGBA' if MODE!='beta' else 'RGB'
sc.view_settings.view_transform=A.get('vt','Khronos PBR Neutral');sc.view_settings.exposure=float(A.get('ev',0));r.filepath=OUT;r.threads_mode='FIXED';r.threads=3
from bpy_extras.object_utils import world_to_camera_view as wcv
bpy.context.view_layer.update()
json.dump({k:(lambda u:(round(u.x,4),round(1-u.y,4)))(wcv(sc,co,C2(v))) for k,v in pts.items()},open(OUT+'.json','w'))
if 'dry' not in A:bpy.ops.render.render(write_still=True)
