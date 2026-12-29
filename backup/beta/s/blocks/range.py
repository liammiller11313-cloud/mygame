import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from lib import *
import random
HERE=os.path.dirname(os.path.abspath(__file__)); M='/home/user/mygame/models/'
what,out,w,h,spp=sys.argv[-5],sys.argv[-4],int(sys.argv[-3]),int(sys.argv[-2]),int(sys.argv[-1])
s=reset(); random.seed(5); world((40,30,24),(40,30,24),.9)
def tex(name,emit):
    m=bpy.data.materials.new(name); m.use_nodes=True; n=m.node_tree.nodes; b=n['Principled BSDF']; t=n.new('ShaderNodeTexImage'); t.image=bpy.data.images.load(HERE+'/tx_%s.png'%name)
    m.node_tree.links.new(t.outputs[0],b.inputs['Base Color']); m.node_tree.links.new(t.outputs[0],b.inputs['Emission Color']); b.inputs['Emission Strength'].default_value=emit; b.inputs['Roughness'].default_value=.6; return m
def plate(p,wd,hh,m):  # a picture facing -y
    x,y,z=p; me=bpy.data.meshes.new('q'); me.from_pydata([(x-wd/2,y,z-hh/2),(x+wd/2,y,z-hh/2),(x+wd/2,y,z+hh/2),(x-wd/2,y,z+hh/2)],[],[(0,1,2,3)])
    u=me.uv_layers.new(); 
    for i,c in enumerate([(0,0),(1,0),(1,1),(0,1)]): u.data[i].uv=c
    o=bpy.data.objects.new('q',me); bpy.context.collection.objects.link(o); me.materials.append(m); return o
def rough(c,c2,scale=(1,1,1),k=3,bump=.25,r=.85,name='r'):
    """two colors mixed by noise, a little bump"""
    m=bpy.data.materials.new(name); m.use_nodes=True; n=m.node_tree.nodes; L=m.node_tree.links.new; b=n['Principled BSDF']; b.inputs['Roughness'].default_value=r
    tc=n.new('ShaderNodeTexCoord'); mp=n.new('ShaderNodeMapping'); mp.inputs['Scale'].default_value=scale; no=n.new('ShaderNodeTexNoise'); no.inputs['Scale'].default_value=k; no.inputs['Detail'].default_value=6
    oi=n.new('ShaderNodeObjectInfo'); ad=n.new('ShaderNodeVectorMath'); L(tc.outputs['Object'],ad.inputs[0]); L(oi.outputs['Random'],ad.inputs[1])
    L(ad.outputs[0],mp.inputs[0]); L(mp.outputs[0],no.inputs[0]); mx=n.new('ShaderNodeValToRGB'); mx.color_ramp.elements[0].position=.35; mx.color_ramp.elements[1].position=.68
    mx.color_ramp.elements[0].color=(*lin(c),1); mx.color_ramp.elements[1].color=(*lin(c2),1); L(no.outputs[0],mx.inputs[0]); L(mx.outputs[0],b.inputs['Base Color'])
    bu=n.new('ShaderNodeBump'); bu.inputs['Strength'].default_value=bump; bu.inputs['Distance'].default_value=.08; L(no.outputs[0],bu.inputs['Height']); L(bu.outputs[0],b.inputs['Normal']); return m
def bricks(axis):
    m=bpy.data.materials.new('b'); m.use_nodes=True; n=m.node_tree.nodes; L=m.node_tree.links.new; b=n['Principled BSDF']; b.inputs['Roughness'].default_value=.9
    g=n.new('ShaderNodeNewGeometry'); sx=n.new('ShaderNodeSeparateXYZ'); cx=n.new('ShaderNodeCombineXYZ'); L(g.outputs['Position'],sx.inputs[0]); L(sx.outputs[axis],cx.inputs[0]); L(sx.outputs[2],cx.inputs[1])
    t=n.new('ShaderNodeTexBrick'); t.inputs['Scale'].default_value=1; t.inputs['Brick Width'].default_value=2; t.inputs['Row Height'].default_value=.8; t.inputs['Mortar Size'].default_value=.05
    t.inputs['Color1'].default_value=(*lin((126,74,52)),1); t.inputs['Color2'].default_value=(*lin((100,58,42)),1); t.inputs['Mortar'].default_value=(*lin((70,58,48)),1)
    L(cx.outputs[0],t.inputs[0]); L(t.outputs[0],b.inputs['Base Color']); bu=n.new('ShaderNodeBump'); bu.invert=True; bu.inputs['Strength'].default_value=.6; bu.inputs['Distance'].default_value=.1; L(t.outputs[1],bu.inputs['Height']); L(bu.outputs[0],b.inputs['Normal']); return m
WOOD=rough((104,66,38),(150,100,58),(1.2,9,9),1.2,.15,.6,'wood'); WOODV=rough((104,66,38),(150,100,58),(9,9,1.2),1.2,.15,.6,'woodv'); DARK=rough((56,36,24),(84,54,34),(9,9,1),1.2,.2,.65,'dark')
DARKH=rough((56,36,24),(84,54,34),(1,9,9),1.2,.2,.65,'darkh'); PLY=rough((196,152,96),(222,182,124),(7,7,1),1.3,.1,.7,'ply'); FLOOR=rough((82,76,70),(112,104,94),(1,1,1),.35,.15,.8,'floor')
SAND=rough((150,126,86),(186,160,112),(1,1,1),5,.5,.95,'sand'); STEEL=mat((120,122,126),rough=.35,metal=.9); IRON=mat((38,36,36),rough=.45,metal=.6); AMB=(255,184,96)
def bag(x,y,z,yaw=0,l=2.6):
    o=box((x,y,z),(l,1.35,.8),SAND,bev=0,rot=(random.uniform(-3,3),random.uniform(-3,3),yaw+random.uniform(-5,5))); m=o.modifiers.new('b','BEVEL'); m.width=.36; m.segments=5
    bpy.context.view_layer.objects.active=o; o.data.shade_smooth()
def lamp(x,y,z,top,power,r=1.0):
    cyl((x,y,(z+top)/2),.05,top-z,IRON,bev=0); cyl((x,y,z),r,.8,(36,58,48),r2=.28,bev=0,rough=.35); cyl((x,y,z-.42),r*.9,.05,(255,214,150),emit=5,bev=0,v=24)
    if power: spot((x,y,z-.5),(x,y,0),power,AMB,140,.35,.8)
def guns(files,want):
    d={}
    for f in files:
        old=set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=M+'Guns-%d.glb'%f)
        for o in [o for o in bpy.data.objects if o not in old]:
            r=o if o.type=='EMPTY' else o.parent
            nm=r.name if r else ''
            if nm not in want or any(q in o.name for q in('_Shell','_Loader','LimbsShot','StringShot')): 
                if o.type=='MESH': o.hide_render=True
            elif o.type=='EMPTY': d[nm]=o
    return d
def put(o,p,rot,k=1): o.rotation_mode='XYZ'; o.location=p; o.rotation_euler=[math.radians(a) for a in rot]; o.scale=(k,k,k)
H=16
if what=='lanes':
    W=15
    box((0,40,-.5),(2*W,140,1),FLOOR,bev=0); box((0,40,H+.5),(2*W,140,1),(74,62,52),bev=0,rough=.95)
    for q in(-1,1): box((q*(W+.5),40,H/2),(1,140,H),bricks(1),bev=0)
    box((0,107,H/2),(2*W,1,H),bricks(0),bev=0)
    for y in range(12,104,18): box((0,y,H-.5),(2*W,1.1,1),DARKH,bev=.05)
    X=(-10,0,10.6)
    for x in(-5,5.3): box((x,52,.03),(.35,100,.06),(214,190,140),bev=0,rough=.9)       # lines between the lanes
    # counter
    box((0,0,3.15),(2*W,2.6,.35),WOOD,bev=.06); box((0,.3,1.5),(2*W,1.6,3),DARKH,bev=0)
    for i in range(12): box((-13.8+i*2.5,-.58,1.5),(2.36,.16,2.9),DARK,bev=.04)
    # carpet
    old=set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=M+'LivingRoom-1.glb'); new=[o for o in bpy.data.objects if o not in old]
    bpy.context.view_layer.update(); keep={}
    for o in new:
        if o.name in('LR_Rug','LR_Wally','LR_WallyBelly','LR_WallyShine'): keep[o.name]=o
        elif o.type=='MESH': o.hide_render=True
    def move(names,at,size,yaw=0):
        P=[keep[n].matrix_world@Vector(v) for n in names for v in keep[n].bound_box]; lo=Vector([min(p[i] for p in P) for i in range(3)]); hi=Vector([max(p[i] for p in P) for i in range(3)]); print('DIM',names[0],hi-lo)
        k=size/max(hi-lo); mid=Vector(((lo.x+hi.x)/2,(lo.y+hi.y)/2,lo.z)); T=Matrix.Translation(at)@Matrix.Rotation(math.radians(yaw),4,'Z')@Matrix.Scale(k,4)@Matrix.Translation(-mid)
        for n in names: mw=keep[n].matrix_world.copy(); keep[n].parent=None; keep[n].matrix_world=T@mw
    from mathutils import Matrix
    move(['LR_Rug'],(-3,-6.6,.02),20,0); move(['LR_Wally','LR_WallyBelly','LR_WallyShine'],(1.9,-.2,3.33),2.0,-10)
    # lane signs over the counter
    for x,n in zip(X,(25,50,100)):
        box((x,1.4,12.3),(5.6,.3,2.9),IRON,bev=.05); plate((x,1.22,12.3),5.3,2.65,tex(str(n),.9))
        for q in(-2,2): cyl((x+q,1.4,14.9),.05,2.4,IRON,bev=0)
    # steel plates
    for x,y,d,z in((X[0],25,4.2,5.4),(X[1],50,5.4,5.6),(X[2],100,7.5,8.2)):
        box((x,y+.35,z/2),(.5,.4,z),IRON,bev=.03); box((x,y+.35,.12),(3,1.8,.24),IRON,bev=.03)
        cyl((x,y,z),d/2,.3,STEEL,rot=(90,0,0),bev=.05); cyl((x,y-.17,z),d/2*.86,.06,(236,226,204),rot=(90,0,0),bev=0,rough=.5); cyl((x,y-.21,z),d/2*.36,.06,(228,150,54),rot=(90,0,0),bev=0,rough=.5)
        spot((x,y-9,H-1.5),(x,y,z),5200+y*60,(255,226,180),42,.3)
    # wooden figures
    def fig(x,y,yaw=0,z0=.35):
        e=bpy.data.objects.new('e',None); bpy.context.collection.objects.link(e)
        pts=[(-.95,0),(.95,0),(.95,2.4),(1.5,2.6),(1.5,4.2),(1.05,4.75),(.42,4.95),(.42,5.1),(-.42,5.1),(-.42,4.95),(-1.05,4.75),(-1.5,4.2),(-1.5,2.6),(-.95,2.4)]
        a=prism(pts,-.13,.13,PLY); a.parent=e; cyl((0,0,5.8),.85,.26,PLY,rot=(90,0,0),bev=0,parent=e)
        bpy.ops.mesh.primitive_torus_add(major_radius=.82,minor_radius=.12,location=(0,-.13,3.6),rotation=(math.pi/2,0,0)); t=bpy.context.object; t.scale=(1,1,.3); t.data.materials.append(mat((60,38,26))); t.parent=e
        cyl((0,-.15,3.6),.26,.05,(60,38,26),rot=(90,0,0),bev=0,parent=e); box((0,.1,-.1),(2.6,1.2,.3),DARKH,parent=e)
        e.location=(x,y,z0); e.rotation_euler=(0,0,math.radians(yaw)); return e
    fig(-2.5,16,4); fig(4.6,24,-5); fig(-6.2,48,3); fig(8.4,30,0,2.0)
    for q in(-.5,.5): box((6.9,30+q,1.5),(7.8,.22,.35),mat((190,190,194),rough=.4,metal=.3),bev=.03)
    for x in(2.8,11.0): box((x,30,1.05),(.6,1.8,2.1),(228,150,54),bev=.05)
    for x in(9.8,): lamp(x,25,11.5,H,7000)
    # sandbags
    for i in range(3):
        for z in range(2-(i>1)): bag(-13.4+i*2.5+z*.8,6.5,.4+z*.72)
    for i in range(2):
        for z in range(2): bag(12.9-i*2.4-z*.6,14,.4+z*.72)
    for z in range(6):
        for i in range(12): bag(-13.8+i*2.5+(z%2)*1.2,103.5+z*.25,.4+z*.75)
    # lamps
    for x in(-10,0,10): lamp(x,-3.5,13.4,H,0)
    for x in(-7.5,0,7.5): spot((x,-7,14.5),(x,0,2.5),3600,AMB,100,.5)
    for y in(14,56,78): lamp(-5,y,12.2,H,9000); lamp(5.3,y,12.2,H,9000)
    # the board on the counter's end
    box((9.1,.7,6.0),(7.1,.7,4.6),DARKH,bev=.08); plate((9.1,.33,6.0),6.6,4.18,tex('board',1.0)); 
    for q in(-2.4,2.4): box((9.1+q,.7,3.5),(.4,.9,.5),IRON)
    # two at the counter
    g=guns([1,2],['UMP45','M1911A1','Shotgun'])
    a=person((-4.7,-3.2,0),0,(196,66,48),(44,56,96)); b=person((-9.1,-4.0,0),-22,(66,120,84),(70,62,56),hair=(170,120,60))
    arms=[o for o in a.children if abs(o.location.x-1.5)<.01 or abs(o.location.x+1.5)<.01]
    for o in arms:
        if o.location.x>0: o.location=(1.6,1.0,3.75); o.rotation_euler=(math.radians(90),0,math.radians(-8))
        else: o.location=(-1.1,1.0,3.6); o.rotation_euler=(math.radians(90),0,math.radians(-28))
    put(g['UMP45'],(-4.7+1.75,-3.2+2.3,4.2),(0,0,-14),1.15)
    put(g['Shotgun'],(-7.6,.1,3.5),(0,90,-80),1); put(g['M1911A1'],(4.9,-.3,3.5),(0,90,-60),1.15)
    for i,(x,y) in enumerate(((-1.0,.4),(-.1,.5))): box((x,y,3.6),(.7,1,.5),(92,98,62),bev=.03)
    area((0,-24,14),(0,0,4),14,3200,(255,214,170))
    cam((.2,-30,9.2),(.2,40,9.2),42,shift=(0,-.13)); s.view_settings.exposure=.5
else:
    PL=rough((104,80,60),(146,116,88),(.3,14,14),1.3,.2,.75,'pl')
    for i in range(12): box((0,0,1.0+i*1.7),(17,.4,1.66),PL,bev=.05)
    for x in(-6.75,6.75): box((x,-.35,9),(.6,.5,20),WOODV,bev=.05)
    want=['AKM','M4A1','Shotgun','HK416D','UMP45','KrissVector','M24','LeverAction','P90','PPSh41','M1911A1','DesertEagle','Magnum357','Glock18','Lamplighter','FourthOfJuly']
    g=guns([1,2,3,4,6,7],want); bpy.context.view_layer.update()
    def hang(n,x,z,k=1,y=-.75):
        o=g[n]; o.rotation_mode='XYZ'; P=[o.matrix_world.inverted()@c.matrix_world@Vector(v) for c in o.children if not c.hide_render for v in c.bound_box]
        lo=[min(p[i] for p in P) for i in range(3)]; hi=[max(p[i] for p in P) for i in range(3)]
        o.rotation_euler=(0,0,math.radians(-90)); o.scale=(k,)*3; o.location=(x-k*(lo[1]+hi[1])/2, y+k*(lo[0]+hi[0])/2, z-k*(lo[2]+hi[2])/2)
        L=(hi[1]-lo[1])*k
        bpy.context.view_layer.update(); dg=bpy.context.evaluated_depsgraph_get(); mine={c.name for c in o.children}
        for q in((-.27,.2) if L>2.5 else (.16,)):
            best=None
            for dy in(-.12,-.05,0,.05,.12):
                hit,loc,_,_,ob,_=bpy.context.scene.ray_cast(dg,Vector((x+q*L,y+dy*k,z-2.2)),Vector((0,0,1)),distance=3.5)
                if hit and ob.name in mine and (best is None or loc.z<best): best=loc.z
            if best: cyl((x+q*L,y+.25,best-.09),.09,1.0,(214,160,80),rot=(90,0,0),bev=0,metal=.8,rough=.3)
        return o
    for (n,m),z in zip((('M24','LeverAction'),('AKM','M4A1'),('Shotgun','HK416D')),(17.3,15.5,13.5)): hang(n,-3.25,z); hang(m,3.25,z)
    for (n,m),z in zip((('UMP45','PPSh41'),('KrissVector','P90')),(6.0,4.05)): hang(n,-3.0,z,1.1); hang(m,3.0,z,1.05)
    # the two special ones: a light board, a small lamp over them
    box((0,-.32,9.75),(8.0,.25,4.9),rough((92,58,36),(128,84,50),(.3,14,14),1.3,.15,.6,'pn'),bev=.06)
    for z in(7.2,12.3): box((0,-.4,z),(8.4,.4,.25),(190,140,70),metal=.8,rough=.35,bev=.05)
    for x in(-4.1,4.1): box((x,-.38,9.75),(.25,.4,4.84),(190,140,70),metal=.8,rough=.35,bev=.05)
    hang('Lamplighter',0,10.95,1.45,-1.0); fl=[c for c in g['Lamplighter'].children if 'Flame' in c.name][0]; bpy.context.view_layer.update(); fp=sum((fl.matrix_world@Vector(v) for v in fl.bound_box),Vector())/8; point((fp.x,fp.y-.7,fp.z),45,(255,180,80),.25); hang('FourthOfJuly',0,8.55,1.45,-1.0)
    hang('M1911A1',-5.4,11.1,1.2); hang('Magnum357',-5.4,8.7,1.05); hang('DesertEagle',5.4,11.1,1.1); hang('Glock18',5.4,8.7,1.25)
    cyl((0,-1.4,12.75),.06,2.2,(190,140,70),rot=(90,0,0),bev=0,metal=.8); cyl((0,-2.5,12.75),.38,3.4,(36,58,48),rot=(0,90,0),bev=.08,rough=.35); box((0,-2.55,12.42),(3.0,.4,.1),(255,214,150),emit=5,bev=0)
    a=area((0,-2.7,12.3),(0,-.6,9),3,230,(255,206,130),.4)
    # counter below with rounds in boxes
    box((0,-3.6,2.2),(18,2.6,.35),WOOD,bev=.06); box((0,-3.4,.8),(18,1.8,2.8),DARKH,bev=0)
    for x,c in((-4.6,(92,98,62)),(-3.5,(92,98,62)),(-4.05,(150,70,46)),(4.4,(92,98,62))): box((x,-3.6,2.72+(.62 if x==-4.05 else 0)),(1,.8,.62),c,bev=.04)
    for x in(-4.2,4.2): spot((x,-7,19.5),(x*.75,0,12),2300,AMB,80,.5); 
    area((-7,-16,14),(0,0,9),8,2600,(255,226,192)); area((8,-14,6),(0,0,7),6,900,(255,200,150))
    cam((0,-30,10.6),(0,0,10.0),58,shift=(0,0))
shoot(out,w,h,spp)
