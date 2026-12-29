# charm.py <out.png> <width> <samples>: two little flashlights tied together, hanging from one ring
import bpy,sys,math
from mathutils import Vector,Matrix
out,W,S=sys.argv[-3],int(sys.argv[-2]),int(sys.argv[-1])
bpy.ops.wm.read_factory_settings(use_empty=True)
sc=bpy.context.scene
def lin(c): return tuple(((v/255)/12.92 if v/255<=.04045 else ((v/255+.055)/1.055)**2.4) for v in c)+(1,)
def mat(n,c,r=.45,m=0,e=0,bump=0,coat=0):
    k=bpy.data.materials.new(n);k.use_nodes=True;b=k.node_tree.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value=lin(c);b.inputs['Roughness'].default_value=r;b.inputs['Metallic'].default_value=m;b.inputs['Coat Weight'].default_value=coat
    if e: b.inputs['Emission Color'].default_value=lin(c);b.inputs['Emission Strength'].default_value=e
    if bump:
        t=k.node_tree;n1=t.nodes.new('ShaderNodeTexNoise');n1.inputs['Scale'].default_value=bump;n2=t.nodes.new('ShaderNodeBump');n2.inputs['Strength'].default_value=.25;n2.inputs['Distance'].default_value=.02
        t.links.new(n1.outputs['Fac'],n2.inputs['Height']);t.links.new(n2.outputs['Normal'],b.inputs['Normal'])
    return k
YEL=mat('y',(246,190,40),.33,coat=.5);BLU=mat('b',(58,112,168),.33,coat=.5);RUB=mat('r',(26,26,28),.6);STL=mat('s',(168,168,172),.25,1);RED=mat('red',(196,52,38),.4);CRD=mat('c',(214,186,136),.85,bump=60);LMP=mat('l',(255,214,138),.3,e=9);WALL=mat('w',(58,49,40),.85,bump=7);BRS=mat('br',(206,160,76),.28,1)
def put(o,m,par=None,smooth=True,bev=0):
    o.data.materials.append(m)
    if bev:
        b=o.modifiers.new('b','BEVEL');b.width=bev;b.segments=3;b.limit_method='ANGLE'
    if smooth:
        for p in o.data.polygons:p.use_smooth=len(p.vertices)<8
    if par:o.parent=par
    return o
def rod(m,r,z0,z1,par,r2=None,bev=.03):
    bpy.ops.mesh.primitive_cone_add(vertices=64,radius1=r if r2 is None else r2,radius2=r,depth=z0-z1,location=(0,0,(z0+z1)/2));return put(bpy.context.object,m,par,bev=bev)
def ring(m,R,r,loc,rot,par=None):
    bpy.ops.mesh.primitive_torus_add(major_radius=R,minor_radius=r,major_segments=72,minor_segments=20,location=loc,rotation=rot);o=bpy.context.object;o.data.materials.append(m)
    for p in o.data.polygons:p.use_smooth=True
    if par:o.parent=par
    return o
def cord(pts,r,m=CRD,closed=False):
    c=bpy.data.curves.new('c','CURVE');c.dimensions='3D';c.bevel_depth=r;c.bevel_resolution=6;c.resolution_u=16;c.use_fill_caps=True
    s=c.splines.new('BEZIER');s.bezier_points.add(len(pts)-1);s.use_cyclic_u=closed
    for p,q in zip(s.bezier_points,pts):p.co=q;p.handle_left_type=p.handle_right_type='AUTO'
    o=bpy.data.objects.new('c',c);sc.collection.objects.link(o);c.materials.append(m);return o
A=math.radians(7.5)
def light(side,paint):
    e=bpy.data.objects.new('L',None);sc.collection.objects.link(e)
    rod(RUB,.41,0,-.34,e,bev=.09);rod(paint,.43,-.30,-2.12,e,bev=.03)
    for z in(-.50,-.62,-1.50,-1.62):rod(RUB,.455,z,z-.07,e,bev=.02)
    rod(paint,.44,-2.08,-2.52,e,r2=.68,bev=.02);rod(RUB,.74,-2.50,-2.84,e,bev=.05)
    for i in range(12):
        a=i*math.pi/6;bpy.ops.mesh.primitive_cube_add(size=1,location=(.745*math.cos(a),.745*math.sin(a),-2.67),rotation=(0,0,a));o=bpy.context.object;o.scale=(.05,.13,.22);put(o,RUB,e,False,.02)
    rod(STL,.66,-2.82,-2.88,e,bev=.015);rod(LMP,.58,-2.80,-2.90,e,bev=.02)
    # the switch, in front
    bpy.ops.mesh.primitive_cube_add(size=1,location=(0,-.44,-1.86));o=bpy.context.object;o.scale=(.24,.10,.34);put(o,RUB,e,False,.03)
    bpy.ops.mesh.primitive_cube_add(size=1,location=(0,-.50,-1.82));o=bpy.context.object;o.scale=(.15,.08,.17);put(o,RED,e,False,.03)
    ring(STL,.13,.035,(0,0,.09),(math.pi/2,0,0),e)
    s=bpy.data.lights.new('sp','SPOT');s.energy=900;s.color=(1,.76,.42);s.spot_size=math.radians(74);s.spot_blend=.7;s.shadow_soft_size=.3
    so=bpy.data.objects.new('sp',s);sc.collection.objects.link(so);so.parent=e;so.location=(0,0,-2.98);so.rotation_euler=(math.radians(24),0,0)
    e.location=(side*.47,0,0);e.rotation_euler=(0,-side*A,math.radians(side*6));return e
light(-1,YEL);light(1,BLU)
# the cord round both, three turns, and a bow
def loop(z,g=0):
    x=.47+abs(z)*math.tan(A);r=.485+g;p=[]
    for k in range(7):
        a=-math.pi/2+math.pi*k/6;p.append((x+r*math.cos(a),r*math.sin(a),z))
    for k in range(7):
        a=math.pi/2+math.pi*k/6;p.append((-x+r*math.cos(a),r*math.sin(a),z))
    return p
for z in(-.93,-1.04,-1.15):cord(loop(z),.055,closed=True)
y=-.60
for s in(-1,1):
    cord([(0,y,-1.04),(s*.30,y-.16,-.80),(s*.66,y-.18,-.76),(s*.72,y-.16,-.98),(s*.36,y-.10,-1.08),(0,y,-1.05)],.05)
    cord([(0,y-.03,-1.06),(s*.16,y-.12,-1.26),(s*.26,y-.12,-1.50),(s*.40,y-.10,-1.68)],.05)
bpy.ops.mesh.primitive_uv_sphere_add(radius=.125,location=(0,y-.06,-1.04),segments=32,ring_count=16);o=bpy.context.object;o.scale=(1.05,.9,1.15);put(o,CRD)
for p in o.data.polygons:p.use_smooth=True
# one ring for both
ring(BRS,.30,.05,(0,0,1.02),(math.pi/2,0,0))
for s in(-1,1):cord([(s*.47,0,.16),(s*.40,-.02,.42),(s*.10,-.02,.74),(0,-.06,.73)],.04)
cord([(0,0,1.32),(0,.01,1.8),(.02,0,2.6)],.045);cord([(0,-.08,1.30),(.03,0,1.38),(0,.08,1.30),(0,0,1.24)],.045,closed=True)
bpy.ops.mesh.primitive_plane_add(size=30,location=(0,1.25,0),rotation=(math.pi/2,0,0));put(bpy.context.object,WALL)
def area(loc,to,e,size,c):
    l=bpy.data.lights.new('a','AREA');l.energy=e;l.size=size;l.color=c;o=bpy.data.objects.new('a',l);sc.collection.objects.link(o);o.location=loc;o.rotation_euler=(Vector(to)-Vector(loc)).to_track_quat('-Z','Y').to_euler()
area((-4,-5,3.5),(0,0,-1),330,2.2,(1,.90,.76));area((4.5,-2.5,1),(0,0,-1.2),150,1.5,(.72,.84,1));area((0,-5,-5),(0,0,-2),40,3,(1,.8,.5))
w=bpy.data.worlds.new('w');sc.world=w;w.use_nodes=True;w.node_tree.nodes['Background'].inputs[0].default_value=(.02,.018,.016,1)
c=bpy.data.cameras.new('c');c.lens=70;co=bpy.data.objects.new('c',c);sc.collection.objects.link(co);co.location=(.8,-11.6,-5.0);co.rotation_euler=(Vector((0,0,-1.12))-co.location).to_track_quat('-Z','Y').to_euler();sc.camera=co
sc.render.engine='CYCLES';sc.cycles.samples=S;sc.cycles.use_denoising=True;sc.view_settings.view_transform='AgX';sc.view_settings.look='AgX - Medium High Contrast'
sc.render.resolution_x=W;sc.render.resolution_y=int(W*1.1);sc.render.filepath=out;bpy.ops.render.render(write_still=True)
