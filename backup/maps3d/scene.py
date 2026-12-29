"""scene.py: the picture of the FLY ON sketch with the real maps on it. A map whose list is not in out/ yet keeps its made-up model.

  python -I scene.py w=2232 h=840 s=64 o=map.png     (w=1100 h=414 s=14 for a look; cfg=.. in=.. for other files)

It is $N/beta/s/rules/map.py word for word but for the four pieces of land; table, paper, helicopter, string, cards and light are the sketch's.
"""
import sys, os, json; sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))+'/'; RULES = os.path.abspath(HERE+'../beta/s/rules')+'/'; sys.path[:0] = [HERE, RULES]
from base import *
import mapmodel
A=args(); s=reset(); R=random.Random(3); world((.05,.06,.1),.35)
# ---- the table
def wood(c1,c2,sc=(.35,6,6)):
    m=bpy.data.materials.new('wood'); m.use_nodes=True; nt=m.node_tree; b=nt.nodes['Principled BSDF']; tc=nt.nodes.new('ShaderNodeTexCoord'); mp=nt.nodes.new('ShaderNodeMapping'); mp.inputs['Scale'].default_value=sc
    oi=nt.nodes.new('ShaderNodeObjectInfo'); add=nt.nodes.new('ShaderNodeVectorMath'); nt.links.new(tc.outputs['Object'],add.inputs[0]); mul=nt.nodes.new('ShaderNodeVectorMath'); mul.operation='SCALE'; mul.inputs[0].default_value=(90,40,7); nt.links.new(oi.outputs['Random'],mul.inputs['Scale']); nt.links.new(mul.outputs[0],add.inputs[1]); nt.links.new(add.outputs[0],mp.inputs['Vector'])
    t=nt.nodes.new('ShaderNodeTexNoise'); t.inputs['Scale'].default_value=1.3; t.inputs['Detail'].default_value=10; t.inputs['Distortion'].default_value=1.2; nt.links.new(mp.outputs[0],t.inputs['Vector'])
    r=nt.nodes.new('ShaderNodeValToRGB'); r.color_ramp.elements[0].position=.32; r.color_ramp.elements[1].position=.68; r.color_ramp.elements[0].color=(*srgb(*c1),1); r.color_ramp.elements[1].color=(*srgb(*c2),1); nt.links.new(t.outputs['Fac'],r.inputs[0]); nt.links.new(r.outputs[0],b.inputs['Base Color'])
    u=nt.nodes.new('ShaderNodeBump'); u.inputs['Strength'].default_value=.35; u.inputs['Distance'].default_value=.03; nt.links.new(t.outputs['Fac'],u.inputs['Height']); nt.links.new(u.outputs[0],b.inputs['Normal']); b.inputs['Roughness'].default_value=.48; return m
wd=wood((58,33,18),(116,70,38))
for i in range(9): box(R.uniform(-3,3),-15+i*3.6,-.5,60,3.52,.5,wd,bev=.05)
# ---- the paper map
PW,PH=30,13
im=bpy.data.images.load(W+'r/paper.png'); pm=bpy.data.materials.new('paper'); pm.use_nodes=True; nt=pm.node_tree; tx=nt.nodes.new('ShaderNodeTexImage'); tx.image=im; nt.links.new(tx.outputs[0],nt.nodes['Principled BSDF'].inputs['Base Color']); nt.nodes['Principled BSDF'].inputs['Roughness'].default_value=.85
nx,ny=120,40; v=[];uv=[]
def pz(x,y):
    u=(x/PW+.5)*6; t=abs((u%2)-1); z=.05+.13*(1-t)
    e=max(0,abs(x)-PW/2+1.3)+max(0,abs(y)-PH/2+1); return z+.10*e*e*(1 if x*y>0 else .3)
for j in range(ny+1):
    for i in range(nx+1): x=(i/nx-.5)*PW; y=(j/ny-.5)*PH; v.append((x,y,pz(x,y))); uv.append((i/nx,j/ny))
fc=[(a,a+1,a+nx+2,a+nx+1) for j in range(ny) for i in range(nx) for a in [j*(nx+1)+i]]
me=bpy.data.meshes.new('pp'); me.from_pydata(v,[],fc); l=me.uv_layers.new(); 
for lp in me.loops: l.data[lp.index].uv=uv[lp.vertex_index]
me.materials.append(pm); po=bpy.data.objects.new('pp',me); bpy.context.collection.objects.link(po); po.modifiers.new('s','SOLIDIFY').thickness=.02
# ---- stuff
road=mat((150,142,146),.9); grass=mat((78,92,44),.95,noise=.18,scale=3); trunk=mat((112,62,38),.8); G=[mat((38,120,46),.6),mat((52,140,58),.6),mat((26,84,38),.6)]
win=mat((205,225,240),.3); winl=mat((255,214,130),.4,emit=2.5); dark=mat((70,60,64),.8)
Z0=.16
def pine(x,y,z,h,par=None,k=None): cyl(x,y,z,h*.09,h*.3,trunk,10); cyl(x,y,z+h*.25,h*.33,h*.75,k or R.choice(G),20,r2=h*.03)
def house(x,y,sx,sy,h,c,rot=0,gable=False,roof=dark,z=Z0+.2,lit=.35,wins=True):
    e=bpy.data.objects.new('h',None); bpy.context.collection.objects.link(e); m=mat(c,.75); box(0,0,0,sx,sy,h,m,bev=.012,par=e)
    if gable:
        g=h*.45; ov=.06; me=bpy.data.meshes.new('g'); X,Y=sx/2,sy/2; me.from_pydata([(-X,-Y,h),(X,-Y,h),(0,-Y,h+g),(-X,Y,h),(X,Y,h),(0,Y,h+g)],[],[(0,1,2),(4,3,5),(1,4,5,2),(3,0,2,5)]); o=bpy.data.objects.new('g',me); bpy.context.collection.objects.link(o); fin(o,m,0,e)
        L=math.hypot(X,g); a=math.atan2(g,X)
        for q in (1,-1): box(q*(X/2+.03),0,h+g/2+.0,L+.12,sy+.16,.05,roof,bev=0,par=e,r3=(0,q*a,0))
    else: box(0,0,h,sx+.06,sy+.06,.07,roof,bev=0,par=e)
    if wins:
        for side in range(4):
            wd_=sx if side%2==0 else sy; dp=(sy if side%2==0 else sx)/2; n=max(1,int(wd_/.42)); rows=max(1,int(h/.5))
            for i in range(n):
                for r in range(rows):
                    u=(i-(n-1)/2)*wd_/n; zz=.18+r*h/rows; t=side*math.pi/2; px=u*math.cos(t)+dp*math.sin(t); py=u*math.sin(t)-dp*math.cos(t)
                    box(px,py,zz,.17,.02,.2,winl if R.random()<lit else win,rot=t,bev=0,par=e)
    e.location=(x,y,z); e.rotation_euler=(0,0,rot); return e
def slab(x,y,r,seed,m,sq=.8,h=.36): return poly(blob(x,y,r,seed,48,sq,.12),Z0+.2,m,h)
def strip(pts,w,z,m):
    P=[Vector((*p,0)) for p in pts]; l=[];r=[]
    for i,p in enumerate(P):
        d=(P[min(i+1,len(P)-1)]-P[max(i-1,0)]).normalized(); n=Vector((-d.y,d.x,0))*w/2; l.append((p+n)[:2]); r.append((p-n)[:2])
    for i in range(len(P)-1): poly([r[i],r[i+1],l[i+1],l[i]],z,m)
T=Z0+.2
CFG=json.load(open(A.get('cfg',HERE+'maps.json'))); LISTS=A.get('in',HERE+'out/'); ONLY=A.get('only','').split(',') if A.get('only') else None
def real(name,x,y,z):
    "the owner's own map on its piece of ground, or False when its file is not here yet"
    f=LISTS+name+'.json'
    if not os.path.exists(f): print('MADE UP',name); return False
    c={k:v for k,v in CFG.get(name,{}).items() if not k.startswith('_')}; m=mapmodel.Map(f,c); m.build(x+c.get('dx',0),y+c.get('dy',0),z,fit=tuple(m.c['fit'])); print('REAL',name,int(m.used.sum()),'parts, width',round(m.width),'center',[round(v) for v in m.center],m.say)
    for q in m.lamps(): light('POINT',q[0],q[0],q[1],q[2],.05)
    return True
def Map4():
    m=mapmodel.Map(LISTS+'Backrooms.json',{k:v for k,v in CFG.get('Backrooms',{}).items() if not k.startswith('_')}); w,h=m.fitted(m.c['fit']); return w,h,(m.cut or 12)*m.k*m.c['tall']
def bricks(c1,c2,sc=3):
    m=bpy.data.materials.new('br'); m.use_nodes=True; nt=m.node_tree; t=nt.nodes.new('ShaderNodeTexBrick'); t.inputs['Scale'].default_value=sc; t.inputs['Color1'].default_value=(*srgb(*c1),1); t.inputs['Color2'].default_value=(*srgb(*c2),1); t.inputs['Mortar'].default_value=(*srgb(168,140,112),1); t.inputs['Mortar Size'].default_value=.03
    tc=nt.nodes.new('ShaderNodeTexCoord'); sx=nt.nodes.new('ShaderNodeSeparateXYZ'); ad=nt.nodes.new('ShaderNodeMath'); cb=nt.nodes.new('ShaderNodeCombineXYZ'); nt.links.new(tc.outputs['Object'],sx.inputs[0]); nt.links.new(sx.outputs[0],ad.inputs[0]); nt.links.new(sx.outputs[1],ad.inputs[1]); nt.links.new(ad.outputs[0],cb.inputs[0]); nt.links.new(sx.outputs[2],cb.inputs[1]); nt.links.new(cb.outputs[0],t.inputs['Vector']); nt.links.new(t.outputs[0],nt.nodes['Principled BSDF'].inputs['Base Color']); nt.nodes['Principled BSDF'].inputs['Roughness'].default_value=.8; return m
# 1 ZOMBIEVILLE
X,Y=-11.1,1.55
if not real('Zombieville',X,Y,T):
    slab(X,Y,2.95,5,grass)
    ring=[(X+.3+1.15*math.cos(t*math.pi/8),Y-.05+.72*math.sin(t*math.pi/8)) for t in range(17)]; strip(ring,.34,T+.012,road)
    strip([(X-2.75,Y-1.1),(X-1.6,Y-.7),(X-.8,Y-.3)],.34,T+.01,road); strip([(X+1.4,Y),(X+2.2,Y+.35),(X+2.85,Y+.3)],.34,T+.01,road); strip([(X+.2,Y-.75),(X+.3,Y-1.4),(X+.1,Y-2.15)],.34,T+.01,road)
    house(X-1.5,Y+.35,.95,.75,.9,(160,96,190),.25,True); house(X-.85,Y-1.35,.9,.75,.85,(238,220,176),-.2); house(X-.35,Y+1.45,.7,.7,1.75,(214,212,220),.1,lit=.25)
    house(X+.75,Y+1.45,1.1,.65,.85,(142,196,226),-.1); house(X+1.95,Y+1.1,.7,.7,1.05,(166,196,178),.2); house(X+1.05,Y-1.4,.85,.8,.95,(240,240,238),.15); house(X+2.1,Y-.75,.85,.75,.9,(150,88,60),-.25,roof=mat((120,70,48),.8)); house(X-1.95,Y-.95+1.95,.6,.5,.6,(200,60,48),.4,True)
    tw=(X+.35,Y+.05); red=mat((205,40,34),.5); whi=mat((232,226,220),.6)
    for i in range(7):
        m=red if i%2 else whi; w=.15
        for a in (-1,1):
            for b in (-1,1): box(tw[0]+a*w,tw[1]+b*w,T+i*.42,.045,.045,.42,m,bev=0)
        for a in (-1,1): box(tw[0],tw[1]+a*w,T+i*.42+.38,.34,.035,.035,m,bev=0); box(tw[0]+a*w,tw[1],T+i*.42+.38,.035,.34,.035,m,bev=0); box(tw[0],tw[1]-w,T+i*.42+.19,.44,.025,.025,m,bev=0,r3=(0,a*.85,0))
    ball(tw[0],tw[1],T+3.05,.1,mat((255,60,40),.4,emit=9))
    for x,y,h in [(-2.4,.2,1),(-2.35,-.45,.8),(-1.9,-1.55,.95),(-1.5,1.55,.9),(-.95,.8,.75),(1.45,2.0,.9),(2.6,.55,.85),(1.6,-2.0,.9),(-.2,-1.9,.8),(.75,.15,.55),(2.5,-1.4,.8),(-.05,-.2,.5)]: pine(X+x,Y+y,T,h)
    for x,y in ((-2.0,-.3),):
        cyl(X+x,Y+y,T+.45,.27,.32,mat((150,92,64),.7),20); ball(X+x,Y+y,T+.77,.27,mat((150,92,64),.7),(1,1,.45)); [box(X+x+a,Y+y+b,T,.03,.03,.5,dark,bev=0) for a in(-.17,.17) for b in(-.17,.17)]
# 2 CLINTON
X,Y=-3.2,1.75
if not real('Clinton',X,Y,T):
    slab(X,Y,2.9,11,mat((96,98,48),.95,noise=.2,scale=3))
    strip([(X-2.8,Y-.55),(X-.6,Y-.75),(X+1.2,Y-.45),(X+2.8,Y-.6)],.62,T+.012,mat((150,66,36),.9)); strip([(X+.5,Y-.6),(X+.35,Y-2.1)],.5,T+.01,mat((150,66,36),.9))
    br=bricks((186,76,38),(150,56,30)); yel=mat((226,184,74),.8); maroon=mat((150,40,34),.7); cap=mat((120,64,40),.8)
    box(X-1.2,Y+.95,T,2.0,1.15,.95,br); box(X-1.2,Y+.95,T+.95,2.1,1.25,.08,cap)
    for q in (-.55,.45): cyl(X-1.2+q,Y+1.0,T+1.03,.4,.42,cap,28)
    box(X+.85,Y+.95,T,1.35,1.1,1.0,yel); box(X+.85,Y+.95,T,1.4,1.15,.2,maroon); box(X+.85,Y+.95,T+1.0,1.45,1.2,.09,mat((214,206,190),.7)); box(X+.75,Y+.38,T,.34,.05,.62,mat((96,66,44),.6)); box(X+1.15,Y+.39,T+.3,.18,.04,.24,mat((170,110,80),.6)); box(X+.5,Y+.25,T+.72,.9,.35,.05,maroon)
    box(X+2.0,Y+.75,T,.7,.8,1.5,br); box(X+2.0,Y+.75,T+1.5,.78,.88,.08,cap)
    for i in range(3):
        box(X-1.85+i*.55,Y+.37,T+.42,.26,.03,.28,winl if i!=1 else win,bev=0)
    for i in range(3): box(X+1.85+.28*(i%2),Y+.34,T+.35+i*.4,.16,.03,.2,winl,bev=0)
    house(X-1.3,Y-1.6,.95,.65,.62,(222,176,66),.12,roof=cap,lit=.6); box(X+1.7,Y-1.45,T,1.1,.65,.7,br,rot=-.15); box(X+1.7,Y-1.45,T+.7,1.18,.73,.07,cap,rot=-.15); box(X+1.65,Y-1.79,T,.24,.03,.42,winl,rot=-.15,bev=0)
    for x,y,h in [(-2.6,.25,.8),(-2.35,-1.25,.9),(.1,1.75,.95),(1.75,1.7,.85),(-.35,-1.75,.7),(2.6,-.05,.75),(.95,-1.95,.7)]: pine(X+x,Y+y,T,h)
# 3 CROSSROADS: the green plate with studs
X,Y=4.2,1.5
if not real('Crossroads',X,Y,T):
    gr=mat((40,148,66),.45,coat=.2); S=4.9; SY=4.1; box(X,Y,.12,S,SY,.24,gr,bev=.02)
    bpy.ops.mesh.primitive_cylinder_add(vertices=12,radius=.075,depth=.05); st=bpy.context.object; fin(st,gr); 
    nx,ny=22,18
    for i in range(nx):
        for j in range(ny):
            o=st.copy(); o.location=(X+(i-(nx-1)/2)*S/nx,Y+(j-(ny-1)/2)*SY/ny,.385); bpy.context.collection.objects.link(o)
    bpy.data.objects.remove(st); T3=.36
    br2=bricks((196,72,52),(168,54,42),2.6); tx_,ty_=X-1.3,Y+.75
    box(tx_,ty_,T3,1.25,1.25,2.1,br2,bev=.02); box(tx_,ty_,T3+2.1,1.45,1.45,.12,mat((190,186,176),.7))
    for a in range(-2,3):
        for q in (-1,1): 
            if a%2==0: box(tx_+a*.31,ty_+q*.64,T3+2.22,.24,.15,.26,br2,bev=.01); box(tx_+q*.64,ty_+a*.31,T3+2.22,.15,.24,.26,br2,bev=.01)
    box(tx_,ty_-.63,T3,.4,.04,.62,mat((30,24,22),.8)); box(tx_,ty_-.64,T3+1.2,.2,.04,.4,winl,bev=0)
    bk=mat((26,26,30),.5); gl=mat((90,150,200),.15,alpha=.55); bx,by=X+1.35,Y+.75
    for a in (-1,0,1):
        for b in (-1,0,1):
            if a or b: box(bx+a*.5,by+b*.5,T3,.1,.1,1.75,bk,bev=.01)
    for z in (.55,1.15): box(bx,by,T3+z,1.15,1.15,.06,gl)
    box(bx,by,T3+1.75,1.15,1.15,.07,bk); 
    pl=mat((214,120,56),.6); box(X-.02,Y+.78,T3+1.2,1.65,.5,.08,pl,bev=.01)
    for q in (-1,1): box(X-.02,Y+.78+q*.25,T3+1.28,1.65,.05,.14,mat((160,84,40),.6),bev=0)
    box(X+1.25,Y-.95,T3,1.15,.8,.6,mat((224,214,186),.7)); rr=mat((190,46,40),.6)
    for q in (1,-1): box(X+1.25,Y-.95+q*.24,T3+.68,1.3,.62,.06,rr,r3=(-q*.62,0,0),bev=0)
    box(X+1.2,Y-1.36,T3,.22,.03,.4,trunk,bev=0)
    box(X-1.0,Y-.85,T3+.18,1.7,.42,.07,pl,r3=(0,-.24,.35),bev=.01)
    for x,y,h in [(-2.05,-.3,1),(-1.9,-1.55,.8),(.15,-1.6,.9),(2.1,-.15,.8),(.25,1.7,.9)]: cyl(X+x,Y+y,T3,.07,h*.6,trunk,10); ball(X+x,Y+y,T3+h*.75,h*.3,mat((58,166,70),.6),(1,1,.85))
# 4 THE BACKROOMS: a yellow door in the ground
X,Y=11.0,1.6; soil=mat((92,64,42),.95,noise=.2,scale=4,bump=.6); H=1.05; hw,hh=1.05,.95; B=2.5; BY=2.05
REAL4=os.path.exists(LISTS+'Backrooms.json')
if REAL4:
    # the maze lies open in the earth, its walls ending just under the grass; the yellow door out of it stands behind it, a small one
    c4=CFG.get('Backrooms',{}); fw,fh=c4.get('fit',[4.4,3.3]); TB=.22+H; DY=float(c4.get('door_room',.3)); y0=Y-DY; pw,ph,deep=Map4(); pw,ph,deep=pw/2+.05,ph/2+.05,deep+.05
    for x,y,sx,sy in [(X-(B+pw)/2,Y,B-pw,2*BY),(X+(B+pw)/2,Y,B-pw,2*BY),(X,(Y-BY+y0-ph)/2,2*pw,y0-ph-Y+BY),(X,(Y+BY+y0+ph)/2,2*pw,Y+BY-y0-ph)]: box(x,y,.12,sx,sy,H,soil,bev=.0); box(x,y,.12+H,sx,sy,.1,grass,bev=.0)
    box(X,y0,.12,2*pw,2*ph,TB-.12-deep-.05,soil,bev=0); real('Backrooms',X,y0,TB-deep)
    fr=mat((96,72,40),.6)
    for x,y,sx,sy in [(X,y0+ph+.03,2*pw+.12,.06),(X,y0-ph-.03,2*pw+.12,.06),(X-pw-.03,y0,.06,2*ph),(X+pw+.03,y0,.06,2*ph)]: box(x,y,TB,sx,sy,.05,fr)
    if c4.get('door',True):
        yd=mat((240,196,52),.5); d=bpy.data.objects.new('d',None); bpy.context.collection.objects.link(d); d.location=(X+float(c4.get('door_x',0)),y0+ph+.24,TB+.02); d.scale=[float(c4.get('door_size',.62))]*3; d.rotation_euler=(0,0,0)
        box(0,0,0,2*hw,.13,1.95,yd,par=d,bev=.02)
        for q in (-1,1): box(q*(hw+.1),0,0,.2,.2,1.95,fr,par=d,bev=.01)
        box(0,0,1.95,2*hw+.4,.2,.2,fr,par=d,bev=.01)
        for zz in (.18,1.06):
            for q in (-1,1): box(q*.48,-.075,zz,.72,.03,.72,mat((214,166,36),.55),par=d,bev=.02)
        ball(.85,-.13,1.0,.09,mat((200,200,200),.25,1),par=d)
    light('AREA',(X-1.6,y0+.6,TB+1.5),(X,y0,TB),float(c4.get('light',9)),(255,226,110),.8)
    for x,y,h in [(-2.2,1.65,.8),(-1.5,1.78,.6),(2.15,1.6,.85),(1.45,1.75,.55)]: pine(X+x,Y+y,TB,h,k=G[2])
else:
    for x,y,sx,sy in [(X-(B+hw)/2,Y,B-hw,2*BY),(X+(B+hw)/2,Y,B-hw,2*BY),(X,Y-(BY+hh)/2,2*hw,BY-hh),(X,Y+(BY+hh)/2,2*hw,BY-hh)]: box(x,y,.12,sx,sy,H,soil,bev=.0); box(x,y,.12+H,sx,sy,.1,grass,bev=.0)
    TB=.22+H; wp=mat((226,200,88),.8,emit=.9,ec=(236,206,90)); 
    box(X,Y+hh+.0,.13,2*hw,.04,H+.05,wp,bev=0); box(X-hw,Y,.13,.04,2*hh,H+.05,wp,bev=0); box(X+hw,Y,.13,.04,2*hh,H+.05,wp,bev=0); box(X,Y-hh,.13,2*hw,.04,H+.05,wp,bev=0); box(X,Y,.12,2*hw,2*hh,.04,mat((190,160,92),.95,emit=.35),bev=0)
    for i in range(6): box(X-.05,Y+hh-.2-i*.24,.13,1.1,.24,.95-i*.155,mat((206,178,84),.8),bev=0)
    fr=mat((96,72,40),.6)
    for x,y,sx,sy in [(X,Y+hh+.08,2*hw+.4,.16),(X,Y-hh-.08,2*hw+.4,.16),(X-hw-.08,Y,.16,2*hh),(X+hw+.08,Y,.16,2*hh)]: box(x,y,TB,sx,sy,.09,fr)
    yd=mat((240,196,52),.5); d=bpy.data.objects.new('d',None); bpy.context.collection.objects.link(d); d.location=(X,Y+hh+.1,TB+.08); d.rotation_euler=(math.radians(-14),0,0)
    box(0,0,0,2*hw,.13,1.95,yd,par=d,bev=.02)
    for zz in (.18,1.06): 
        for q in (-1,1): box(q*.48,-.075,zz,.72,.03,.72,mat((214,166,36),.55),par=d,bev=.02)
    ball(.85,-.13,1.0,.09,mat((200,200,200),.25,1),par=d)
    light('POINT',(X,Y+.1,.95),(X,Y,0),60,(255,226,110),.3); light('POINT',(X,Y-.2,1.9),(X,Y,0),25,(255,226,110),.5)
    for x,y,h in [(-2.0,1.4,1.0),(-1.9,-1.35,.85),(2.0,1.3,1.1),(1.85,-1.4,.8),(1.65,.1,.7)]: pine(X+x,Y+y,TB,h,k=G[2])
# pins, string
P=[(-8.35,-1.5),(-1.15,-1.15),(6.65,-1.5),(8.6,-1.55)]
P=[(-9.6,-2.05),(-2.9,-2.2),(4.6,-2.1),(10.6,-2.05)]
on=mat((255,150,20),.3,emit=1.6,ec=(255,130,10)); off=mat((196,40,32),.25,coat=.6); ndl=mat((200,200,205),.25,1); PH_=1.15; hs=[]
for i,(x,y) in enumerate(P): cyl(x,y,.1,.035,PH_,ndl,12); ball(x,y,PH_+.28,.27,on if i==0 else off); hs.append(Vector((x,y,PH_-.06)))
light('POINT',(P[0][0],P[0][1]-.3,1.9),(0,0,0),22,(255,170,60),.2)
yarn=mat((214,30,26),.7)
for a,b in zip(hs,hs[1:]):
    L=(b-a).length; tube([a.lerp(b,t/20)-Vector((0,0,.35*L/7*4*(t/20)*(1-t/20))) for t in range(21)],.055,yarn)
for h in hs: tube([(h.x+.07*math.cos(t*.5),h.y+.07*math.sin(t*.5),h.z-.07+.006*t) for t in range(26)],.05,yarn)
# name cards
R=random.Random(4); cp=mat((236,224,196),.85); ink=mat((44,32,24),.8); ama=mat((196,104,16),.7)
for (x,y,w),n,i in zip([(-10.9,-4.35,5.6),(-3.1,-4.35,4.1),(4.4,-4.35,5.1),(11.2,-4.35,5.1)],['ZOMBIEVILLE','CLINTON','CROSSROADS','BACKROOMS'],range(4)):
    e=bpy.data.objects.new('c',None); bpy.context.collection.objects.link(e); e.location=(x,y,.14); e.rotation_euler=(0,0,R.uniform(-.05,.05)); t=math.radians(48)
    box(0,0,0,w,.04,1.35,cp,par=e,bev=0,r3=(-t+.0,0,0)).location=(0,.45,.5); 
    text(n,0,.425,.51,.86,ink,'Elite.ttf',(math.pi/2-t,0,0),.004,par=e).location=(0,.428,.524)
sti=mat((150,40,26),.9); q=bpy.data.objects.new('q',None); bpy.context.collection.objects.link(q); q.location=(-6.3,-5.45,pz(-6.3,-5.45)+.11); q.rotation_euler=(0,0,.05); text('1 OF 4 DONE',0,0,0,.86,sti,'Oswald.ttf',(0,0,0),.003,par=q)
for a,b,w,h in [(0,.6,4.7,.08),(0,-.6,4.7,.08),(-2.35,0,.08,1.28),(2.35,0,.08,1.28)]: box(0,0,0,w,h,.012,sti,bev=0,par=q).location=(a,b,0)
# helicopter
hc=bring('Cutscenes-2.glb',['HC_HullRing','HC_DoorSlidRing','HC_Cowling','HC_Glass','HC_Boom','HC_Skids','HC_MainRotor','HC_TailRotor','HC_Searchlight','HC_MainBlades','HC_TailBlades','HC_Cabin','HC_Seats','HC_Cockpit','HC_Panel','HC_KitGreen'])
hx,hy,hz=float(A.get('hx',-6.85)),-2.2,float(A.get('hz',2.7))    # a little to the left of the sketch's, so that it hides less of the second map
g=group(hc,(hx,hy,hz),float(A.get('hs',4.9)),(math.radians(-9),0,math.radians(-90-16)))
light('SPOT',(hx+1.45,hy-.3,hz-.35),(-3.2,-1.2,0),700,(255,236,190),.05,30,.6)
ball(hx+1.47,hy-.3,hz-.37,.09,mat((255,244,214),.3,emit=30))
# flashlight on the table
to=bring('LivingRoom-1.glb',['LR_Torch']); tg=group(to,(-13.0,-6.9,.62),3.4,(0,0,math.radians(float(A.get('tr','-60')))))
light('SPOT',(-11.6,-6.0,.95),(-3,1.4,1.2),float(A.get('t',1100)),(255,220,160),.12,58,.7)
mg=bring('Gunsmith-1.glb',['GS_Mug']); group(mg,(14.3,-7.0,0),1.7,(0,0,.6),foot=True)
# light: a held flashlight above + a cool window
light('SPOT',(-9,-12,16),(-3.5,.2,0),float(A.get('k',26000)),(255,214,150),.5,56,.75)
light('AREA',(-8,-9,5),(-6.5,-2.2,2.4),500,(200,215,255),2.5); light('AREA',(12,12,16),(2,0,0),1500,(140,165,215),9); light('AREA',(9,-8,13),(7.5,0,0),2600,(255,206,150),5)
c=cam((0,-30,23),(0,-.62,.55),float(A.get('lens',43)))
if 'heli' in A: pass
os.makedirs(HERE+'out',exist_ok=True); shoot(A['o'] if A.get('o','').startswith('/') else HERE+'out/'+A.get('o','map_try.png'),A.get('w',800),A.get('h',300),A.get('s',12))
