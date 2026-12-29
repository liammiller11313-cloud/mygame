import sys; sys.path.insert(0,'/tmp/claude-0/s/685061719814/scratchpad/beta/s/rules/')
from base import *
import base
A=args(); K=float(A.get('k',1)); SP=int(A.get('s',12)); only=A.get('only','').split(',') if A.get('only') else None
def go(n,w=900,h=624): shoot(W+'r/c_%s%s.png'%(n,A.get('x','')),w*K,h*K,SP)
def start():
    s=reset(); base._m.clear(); return s
def fade(c,st,axis='z',lo=0,hi=1,p=1.5,face=True):
    "glow that thins out along an object axis and at its rim"
    m=bpy.data.materials.new('f'); m.use_nodes=True; nt=m.node_tree; nt.nodes.clear(); o=nt.nodes.new('ShaderNodeOutputMaterial'); mx=nt.nodes.new('ShaderNodeMixShader'); tr=nt.nodes.new('ShaderNodeBsdfTransparent'); em=nt.nodes.new('ShaderNodeEmission'); em.inputs[0].default_value=(*srgb(*c),1); em.inputs[1].default_value=st
    tc=nt.nodes.new('ShaderNodeTexCoord'); sx=nt.nodes.new('ShaderNodeSeparateXYZ'); nt.links.new(tc.outputs['Object'],sx.inputs[0]); mr=nt.nodes.new('ShaderNodeMapRange'); mr.inputs[1].default_value=lo; mr.inputs[2].default_value=hi; mr.inputs[3].default_value=1; mr.inputs[4].default_value=0; nt.links.new(sx.outputs['xyz'.index(axis)],mr.inputs[0])
    pw=nt.nodes.new('ShaderNodeMath'); pw.operation='POWER'; pw.inputs[1].default_value=p; nt.links.new(mr.outputs[0],pw.inputs[0]); f=pw
    if face:
        lw=nt.nodes.new('ShaderNodeLayerWeight'); lw.inputs[0].default_value=.35; iv=nt.nodes.new('ShaderNodeMath'); iv.operation='SUBTRACT'; iv.inputs[0].default_value=1; nt.links.new(lw.outputs['Facing'],iv.inputs[1]); mu=nt.nodes.new('ShaderNodeMath'); mu.operation='MULTIPLY'; nt.links.new(pw.outputs[0],mu.inputs[0]); nt.links.new(iv.outputs[0],mu.inputs[1]); f=mu
    nt.links.new(f.outputs[0],mx.inputs[0]); nt.links.new(tr.outputs[0],mx.inputs[1]); nt.links.new(em.outputs[0],mx.inputs[2]); nt.links.new(mx.outputs[0],o.inputs[0]); return m
def lathe(pts,m,n=48):
    v=[];f=[]
    for r,z in pts: v+=[(r*math.cos(2*math.pi*i/n),r*math.sin(2*math.pi*i/n),z) for i in range(n)]
    for k in range(len(pts)-1): f+=[(k*n+i,k*n+(i+1)%n,(k+1)*n+(i+1)%n,(k+1)*n+i) for i in range(n)]
    me=bpy.data.meshes.new('l'); me.from_pydata(v,[],f); me.materials.append(m); o=bpy.data.objects.new('l',me); bpy.context.collection.objects.link(o)
    for p in me.polygons: p.use_smooth=True
    return o
def figure(x,y,m,sway=0,rot=0):
    e=bpy.data.objects.new('e',None); bpy.context.collection.objects.link(e)
    box(0,0,2,2,1,2,m,par=e); [box(q*.5,0,0,.94,1,2,m,par=e,r3=(q*sway,0,0)) for q in(-1,1)]; [box(q*1.52,q*sway*1.2,2,.94,1,2,m,par=e,r3=(-q*sway*1.3,0,0)) for q in(-1,1)]; cyl(0,0,4.05,.62,1.15,m,par=e,bev=.15); e.location=(x,y,0); e.rotation_euler=(0,0,rot); return e
def shuffle():
    start(); R=random.Random(2); world((.05,.08,.16),.35)
    box(0,10,-.2,60,80,.2,mat((92,88,84),.75,noise=.22,scale=.8,bump=.25),bev=0)
    for i in range(12): box(1.5,-8+i*5.4,.0,.45,2.9,.012,mat((226,206,150),.8,noise=.2,scale=2),bev=0)
    pr=mat((40,34,30),.35)
    body=mat((20,20,20),.9)
    for i,(x,y) in enumerate([(-11.6,15.6),(-6.0,15.4),(-.3,15.9),(5.4,15.4),(11.2,15.8),(-8.8,20.6),(-3.1,20.2),(2.6,20.8),(8.3,20.3),(-12,25),(-5.9,25.4),(-.2,25),(5.5,25.5),(11,25)]): figure(x+R.uniform(-.4,.4),y,body,R.choice((-1,1))*R.uniform(.15,.35),R.uniform(-.2,.2))
    light('SPOT',(1.0,42,19.5),(0,4,0),700000,(255,206,130),.10,70,.4)
    pole=mat((140,140,138),.4,.8); X,Y=-3.5,1.5; cyl(X,Y,0,.11,4.6,pole)
    e=bpy.data.objects.new('e',None); bpy.context.collection.objects.link(e); e.location=(X,Y-.2,4.3); e.rotation_euler=(-.42,0,.10)
    box(0,.02,-1.72,3.44,.08,3.44,mat((20,18,14),.5),par=e,bev=.12,r3=(0,math.pi/4,0)).location=(0,.03,0); box(0,0,0,3.2,.08,3.2,mat((246,190,38),.45,emit=.10),par=e,bev=.12,r3=(0,math.pi/4,0)).location=(0,-.02,0)
    t=text('SLOW',0,-.075,-.02,1.42,mat((22,18,12),.6),'Oswald.ttf',(math.pi/2,0,0),.004,par=e)
    light('AREA',(-5,-11,9),(X,Y,5),1100,(255,232,190),3)
    cam((0,-8.5,14),(0,3.0,.4),36); go('shuffle')
def hunt():
    start(); world((.05,.07,.14),.3); m=bpy.data.materials.new('br'); m.use_nodes=True; nt=m.node_tree; b=nt.nodes['Principled BSDF']; t=nt.nodes.new('ShaderNodeTexBrick'); t.inputs['Scale'].default_value=1.15; t.inputs['Color1'].default_value=(*srgb(168,74,44),1); t.inputs['Color2'].default_value=(*srgb(118,46,30),1); t.inputs['Mortar'].default_value=(*srgb(104,92,82),1); t.inputs['Mortar Size'].default_value=.018; tc=nt.nodes.new('ShaderNodeTexCoord'); mp=nt.nodes.new('ShaderNodeMapping'); mp.inputs['Rotation'].default_value=(math.pi/2,0,0); nt.links.new(tc.outputs['Object'],mp.inputs[0]); nt.links.new(mp.outputs[0],t.inputs['Vector']); nz=nt.nodes.new('ShaderNodeTexNoise'); nz.inputs['Scale'].default_value=6; mm=nt.nodes.new('ShaderNodeMix'); mm.data_type='RGBA'; mm.blend_type='MULTIPLY'; mm.inputs[0].default_value=.6; nt.links.new(t.outputs[0],mm.inputs[6]); nt.links.new(nz.outputs['Color'],mm.inputs[7]); nt.links.new(mm.outputs[2],b.inputs['Base Color']); u=nt.nodes.new('ShaderNodeBump'); u.invert=True; u.inputs['Strength'].default_value=.8; u.inputs['Distance'].default_value=.05; nt.links.new(t.outputs['Fac'],u.inputs['Height']); nt.links.new(u.outputs[0],b.inputs['Normal']); b.inputs['Roughness'].default_value=.85
    bpy.ops.mesh.primitive_plane_add(size=30,rotation=(math.pi/2,0,0)); bpy.context.object.rotation_euler=(0,0,0); bpy.data.objects.remove(bpy.context.object); box(0,.5,-15,30,1,30,m,bev=0)
    R=random.Random(6); hole=mat((14,7,5),.9); hot=mat((60,10,0),.6,emit=.85,ec=(255,44,0)); lip=mat((226,176,140),.8)
    def claw(cx,cz,L,w,lean,y,mm_,o=0):
        n=16; l=[];r=[]
        for i in range(n+1):
            t=i/n; ww=w*(math.sin(math.pi*min(1,t*1.02+.02))**.6)*(1-.55*t)+.004; x=cx+lean*L*(t-.5)+.10*L*math.sin(t*2.2)+R.uniform(-.02,.02); z=cz+L*(.5-t); l.append((x-ww/2+o,z)); r.append((x+ww/2+o,z))
        P=l+r[::-1]; me=bpy.data.meshes.new('c'); me.from_pydata([(x,y,z) for x,z in P],[],[tuple(range(len(P)))]); me.materials.append(mm_); ob=bpy.data.objects.new('c',me); bpy.context.collection.objects.link(ob)
    for g,(gx,gz) in enumerate([(-3.75,1.45),(-1.25,1.05),(1.25,1.5),(3.75,1.1)]):
        for k in range(3):
            x=gx+(k-1)*.62; z=gz+(.12 if k==1 else -.08); L=3.0 if k==1 else 2.45; st=R.getstate(); claw(x,z,L,.54,-.34,-.006,lip,.035); R.setstate(st); claw(x,z,L,.45,-.34,-.012,hole); R.setstate(st); claw(x,z,L*.86,.17,-.34,-.018,hot)
    light('SPOT',(-2,-9,4),(0,0,.9),5200,(255,226,170),.1,52,.35); light('AREA',(8,-6,9),(0,0,0),350,(110,140,220),4)
    cam((0,-9,.3),(0,0,.0),29.5); go('hunt')
def acid():
    start(); R=random.Random(9); world((.04,.06,.06),.4); a=mat((196,196,186),.35,noise=.12,scale=2); c=mat((66,70,70),.35,noise=.15,scale=2)
    for i in range(-9,10):
        for j in range(-4,14): box(i*1.5,j*1.5,-.2,1.46,1.46,.2,a if (i+j)%2 else c,bev=.02)
    box(0,0,-.3,40,60,.08,mat((30,30,28),.9),bev=0); box(0,21,-1,40,.4,14,mat((120,126,120),.7),bev=0)
    ac=mat((70,230,60),.06,emit=.75,ec=(50,230,30),coat=1); ac2=mat((150,255,96),.08,emit=1.3,ec=(110,255,50),coat=1)
    for k,(x,y,r) in enumerate([(-3.9,.9,1.75),(2.6,-1.2,1.55),(4.9,3.6,2.0),(-.6,4.8,1.5),(-6.6,5.8,2.0),(1.7,9.5,2.1),(-3.4,10.4,1.6),(7.6,8.6,1.8),(-1.8,-2.9,1.2),(7,-.4,1.1)]):
        o=poly(blob(x,y,r,k+3,90,.8,.42),.07,ac,.09); bv=o.modifiers.new('b','BEVEL'); bv.width=.045; bv.segments=3; o.data.shade_smooth()
        for _ in range(9): t=R.random()*6.3; q=r*.62*R.random()**.5; s=R.uniform(.05,.2); ball(x+q*math.cos(t),y+q*.75*math.sin(t),.07,s,ac2,(1,1,.75))
        light('POINT',(x,y,1.1),(x,y,0),65,(110,255,84),.6)
    y1=mat((250,196,34),.35,coat=.4); bk=mat((24,20,14),.5); X,Y=.35,1.3
    for q in (-1,1):
        e=bpy.data.objects.new('e',None); bpy.context.collection.objects.link(e); e.location=(X,Y+q*.62,-.05); e.rotation_euler=(q*.2,0,.14)
        box(0,0,0,1.9,.08,3.2,y1,par=e,bev=.05)
        if q==-1:
            me=bpy.data.meshes.new('t'); me.from_pydata([(-.68,-.055,1.25),(.68,-.055,1.25),(0,-.055,2.45)],[],[(0,1,2)]); me.materials.append(bk); o=bpy.data.objects.new('t',me); bpy.context.collection.objects.link(o); o.parent=e
            text('!',0,-.065,1.72,1.0,y1,'Oswald.ttf',(math.pi/2,0,0),.004,par=e); text('ACID',0,-.06,.78,.72,bk,'Oswald.ttf',(math.pi/2,0,0),.004,par=e); text('CAUTION',0,-.06,2.75,.38,bk,'Oswald.ttf',(math.pi/2,0,0),.004,par=e)
    light('SPOT',(-3,-9,9),(X,Y,1.4),2600,(255,240,206),.2,26,.8)
    cam((0,-9.6,5.3),(0,2.6,.35),34); go('acid')
def gold():
    start(); R=random.Random(5); world((.02,.025,.05),.25); fl=mat((70,60,50),.7,noise=.25,scale=1.5,bump=.3); box(0,0,-.3,40,40,.3,fl,bev=0); box(0,7,0,40,.5,20,mat((66,58,52),.85,noise=.3,scale=.7,bump=.4),bev=0)
    wd=mat((122,78,42),.7,noise=.3,scale=3,bump=.3); w2=mat((92,56,30),.7,noise=.3,scale=3,bump=.3)
    def crate(x,y,z,s,rot):
        e=bpy.data.objects.new('e',None); bpy.context.collection.objects.link(e); h=s*.72
        box(0,0,.02,s*.96,s*.96,h-.04,w2,par=e)
        for q in (-1,1):
            for z_ in (0,h-.3): box(0,q*s*.48,z_,s,.12,.3,wd,par=e,bev=.02); box(q*s*.48,0,z_,.12,s,.3,wd,par=e,bev=.02)
            for p in (-1,1): box(q*s*.45,p*s*.485,0,.28,.13,h,wd,par=e,bev=.02)
        for i in range(5): box(0,(i-2)*s*.196,h-.02,s,s*.185,.09,wd,par=e,bev=.015)
        e.location=(x,y,z); e.rotation_euler=(0,0,rot)
    crate(0,0,0,3.4,.32); crate(-4.0,2.6,0,2.4,-.2); crate(4.2,2.8,0,2.7,.5); crate(4.1,3.0,2.02,1.9,.1)
    gun=bring('Guns-1.glb',['UMP45_'+p for p in 'Body Barrel Stock Sight Mag Bolt Charge Trigger'.split()])
    im=bpy.data.images.load(W+'r/tex_Gold-1_PT_UMP45_Gilt.png'); m=bpy.data.materials.new('g'); m.use_nodes=True; nt=m.node_tree; b=nt.nodes['Principled BSDF']; tx=nt.nodes.new('ShaderNodeTexImage'); tx.image=im; hs=nt.nodes.new('ShaderNodeHueSaturation'); hs.inputs['Saturation'].default_value=1.25; hs.inputs['Value'].default_value=1.7; nt.links.new(tx.outputs[0],hs.inputs['Color']); nt.links.new(hs.outputs[0],b.inputs['Base Color']); b.inputs['Metallic'].default_value=.9; b.inputs['Roughness'].default_value=.27
    for o in gun: o.data.materials.clear(); o.data.materials.append(m)
    a_,b_=bounds(gun); print('GUN',a_,b_)
    dx=b_-a_; long=max(range(3),key=lambda i:dx[i]); print('long axis',long)
    rz=math.pi/2 if long==1 else 0
    g=group(gun,(0,0,0),4.7,(0,0,rz+float(A.get('gr',0)))); h=bpy.data.objects.new('h',None); bpy.context.collection.objects.link(h); g.parent=h; h.location=(0,-.3,4.35); h.rotation_euler=(.1,-math.radians(24),.12)
    light('SPOT',(0,.2,15),(0,-.2,2),9000,(255,204,110),.35,24,.5); light('AREA',(-5,-7,7),(0,0,4.3),620,(255,226,170),2.5); light('AREA',(5,-6,2.5),(0,0,4.3),260,(255,170,80),2); light('AREA',(-9,-2,9),(0,3,2),240,(90,120,210),4)
    for i in range(46): x,y,z=R.uniform(-1.9,1.9),R.uniform(-2.2,1),R.uniform(2.9,9.5); ball(x,y,z,R.uniform(.012,.034),mat((255,214,120),.4,emit=4,ec=(255,180,60)))
    cone=lathe([(1.0,12.5),(2.9,0.1)],fade((255,196,96),.2,'z',.1,12.5,.01),64); cone.data.materials[0]=fade((255,196,96),.17,'z',12.5,-2.5,1.1)
    cam((0,-15.5,5.6),(0,0,3.35),50); go('gold',840,1280)
def lead():
    start(); R=random.Random(8); world((.03,.03,.05),.3); cu=mat((206,122,66),.22,1); 
    prof=[(0,2.6),(.10,2.55),(.24,2.3),(.42,1.9),(.58,1.35),(.68,.7),(.7,.2),(.7,-1.0),(.64,-1.06),(.64,-1.16),(.7,-1.22),(.7,-1.6),(.62,-1.72),(0,-1.72)]
    b=lathe(prof[::-1],cu,64); nt=b.data.materials[0].node_tree; bs=nt.nodes['Principled BSDF']; tc=nt.nodes.new('ShaderNodeTexCoord'); sx=nt.nodes.new('ShaderNodeSeparateXYZ'); nt.links.new(tc.outputs['Object'],sx.inputs[0]); r=nt.nodes.new('ShaderNodeValToRGB'); mr=nt.nodes.new('ShaderNodeMapRange'); mr.inputs[1].default_value=-1.7; mr.inputs[2].default_value=2.6; nt.links.new(sx.outputs[2],mr.inputs[0]); nt.links.new(mr.outputs[0],r.inputs[0]); e=r.color_ramp.elements; e[0].position=.38; e[0].color=(0,0,0,1); e[1].position=1; e[1].color=(1,.62,.2,1); q=e.new(.68); q.color=(1,.12,.01,1); nt.links.new(r.outputs[0],bs.inputs['Emission Color']); bs.inputs['Emission Strength'].default_value=1.6
    T=(0,math.radians(82),0); C=Vector((1.55,0,.75)); b.location=C; b.rotation_euler=T; ax=Vector((math.sin(T[1]),0,math.cos(T[1])))
    def flame(L,w,c,st,off,seed,lift=0,p=1.4):
        RR=random.Random(seed); pts=[]
        for i in range(26):
            t=i/25; rr=w*(1-t)**.75*(.35+.65*min(1,t*5))*(1+.16*math.sin(t*15+seed)); pts.append((max(rr,.004),t*L))
        o=lathe(pts,fade(c,st,'z',0,L,p),40); d=-ax+Vector((0,0,lift)); o.location=C+ax*off; o.rotation_euler=d.to_track_quat('Z','Y').to_euler()
        for v in o.data.vertices: t=v.co.z/L; v.co.x+=.22*math.sin(t*7+seed)*t; v.co.y+=.12*math.cos(t*6+seed)*t
    flame(6.6,1.25,(255,50,4),.8,.35,1,.02); flame(5.4,1.0,(255,86,8),1.2,.2,4,.10); flame(4.6,.9,(255,96,10),1.2,.1,7,-.04); flame(3.4,.78,(255,170,50),2.4,-.9,2,.03); flame(1.9,.6,(255,220,130),4,-1.4,3,0)
    for s,l,o in ((11,.35,-1.5),(12,.55,-2.6),(13,.28,-3.4),(14,.62,-.4),(15,-.3,-2.4)): flame(R.uniform(1.3,2.2),.34,(255,80,8),1.3,o,s,l,1.1)
    for i in range(130):
        t=R.random()**.7; p=C-ax*(t*8.6)+Vector((0,R.uniform(-.8,.8),(R.gauss(.15,.75))*(.45+t))); s=R.uniform(.008,.026); k=ball(p.x,p.y,p.z,s,mat((255,170,60),.4,emit=7,ec=(255,110,14)),(R.uniform(1.5,4),1,1))
    light('POINT',(-1.6,-1.6,1.2),(0,0,0),160,(255,130,40),.8); light('AREA',(3,-6,7),(1.5,0,.6),500,(190,210,255),3); light('AREA',(6,-3,-2),(1.5,0,.6),120,(255,150,70),2)
    box(0,8,-20,60,.4,40,mat((40,34,32),.9,noise=.4,scale=.3),bev=0); light('SPOT',(-3,2,.8),(-3,8,1.4),500,(255,96,24),.5,130,1)
    cam((-.35,-12.4,.1),(-.35,0,-.05),46); go('lead')
def heads():
    start(); world((.05,.05,.06),.4); w1=mat((176,132,84),.75,noise=.16,scale=2.4,bump=.2); gry=mat((92,90,88),.7,noise=.12,scale=3); pw=mat((238,230,210),.7); am=mat((240,150,30),.5,emit=.15); re=mat((196,50,34),.55)
    box(0,5,-6,40,.4,24,mat((74,52,38),.8,noise=.35,scale=.8),bev=0); 
    for i in range(16): box(-15+i*2,4.76,-6,.06,.05,24,mat((24,17,13),.9),bev=0)
    def body(x,y,s,main):
        e=bpy.data.objects.new('e',None); bpy.context.collection.objects.link(e); g=gry if main else w1
        for bx,bz,bw,bh in [(0,2,2,2),(-1.53,2,.98,2),(1.53,2,.98,2),(-.5,0,.96,2),(.5,0,.96,2)]: box(bx,0,bz,bw,.22,bh,g,par=e,bev=.04)
        o=cyl(0,0,0,.74,.24,pw if main else w1,64,rot=(math.pi/2,0,0),par=e); o.location=(0,0,4.72)
        if main:
            for r,m,k in ((.62,am,1),(.43,pw,2),(.25,am,3),(.09,re,4)): o=cyl(0,0,0,r,.02,m,64,rot=(math.pi/2,0,0),par=e,smooth=False); o.location=(0,-.12-.012*k,4.72)
            text('½',0,-.125,2.98,1.75,pw,'Oswald.ttf',(math.pi/2,0,0),.004,par=e)
            for hx,hz in ((-.7,3.6),(.72,2.3),(-1.5,3.1),(.5,1.3),(1.6,3.4)): o=cyl(0,0,0,.075,.02,mat((14,12,10),.9),20,rot=(math.pi/2,0,0),par=e); o.location=(hx,-.12,hz)
        box(0,.3,-4,.4,.3,6,w1,par=e); e.location=(x,y,0); e.scale=[s]*3; return e
    body(0,0,1,True); body(-5.2,2.6,.92,False); body(5.2,2.6,.92,False)
    light('SPOT',(-1.2,-7,8.5),(0,0,4.75),1500,(255,214,140),.12,17,.45); light('AREA',(5,-8,7),(0,0,2),620,(255,214,170),4); light('AREA',(-8,-3,6),(0,0,2),200,(120,150,220),4)
    cam((0,-13,3.4),(0,0,2.55),52); go('heads')
for f in (shuffle,hunt,acid,gold,lead,heads):
    if not only or f.__name__ in only: f()
