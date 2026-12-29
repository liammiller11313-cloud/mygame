# parcel.py closed|open out.png width samples : a small parcel in brown paper with string; and the same one, opened
import bpy,sys,math,random,bmesh
from mathutils import Vector,noise,Matrix
what,out,W,S=sys.argv[1],sys.argv[2],int(sys.argv[3]),int(sys.argv[4]); T='/tmp/claude-0/s/685061719814/scratchpad/beta/s/pages/tex/'
bpy.ops.wm.read_factory_settings(use_empty=True); sc=bpy.context.scene; random.seed(5)
def mat(name,col,rough=.8,bump=0,scale=6,img=None):
    m=bpy.data.materials.new(name); m.use_nodes=True; n=m.node_tree; b=n.nodes['Principled BSDF']; b.inputs['Roughness'].default_value=rough; b.inputs['Base Color'].default_value=(*col,1)
    if img:
        t=n.nodes.new('ShaderNodeTexImage'); t.image=bpy.data.images.load(img); n.links.new(t.outputs[0],b.inputs['Base Color'])
    if bump:
        tc=n.nodes.new('ShaderNodeTexCoord'); v=n.nodes.new('ShaderNodeTexVoronoi'); v.feature='SMOOTH_F1'; v.inputs['Scale'].default_value=scale; q=n.nodes.new('ShaderNodeTexNoise'); q.inputs['Scale'].default_value=scale*1.7; q.inputs['Detail'].default_value=6
        ad=n.nodes.new('ShaderNodeMath'); n.links.new(tc.outputs['Object'],v.inputs['Vector']); n.links.new(tc.outputs['Object'],q.inputs['Vector']); n.links.new(v.outputs[0],ad.inputs[0]); n.links.new(q.outputs[0],ad.inputs[1])
        bp=n.nodes.new('ShaderNodeBump'); bp.inputs['Strength'].default_value=bump; bp.inputs['Distance'].default_value=.06; n.links.new(ad.outputs[0],bp.inputs['Height']); n.links.new(bp.outputs[0],b.inputs['Normal'])
    return m
kraft=mat('kraft',(.36,.205,.095),.75,.55,3.2); inside=mat('inside',(.46,.29,.15),.8,.4,3.2); board=mat('board',(.30,.17,.08),.85,.2,9); twine=mat('twine',(.72,.58,.36),.9,.5,60); 
def box(lo,hi,m,bev=.02,M=None,seg=3):
    bpy.ops.mesh.primitive_cube_add(size=1); o=bpy.context.object; lo,hi=Vector(lo),Vector(hi); o.dimensions=hi-lo; bpy.ops.object.transform_apply(location=False,rotation=False,scale=True); o.location=(lo+hi)/2; bpy.context.view_layer.update()
    if M: o.matrix_world=M@o.matrix_world
    b=o.modifiers.new('b','BEVEL'); b.width=bev; b.segments=seg; o.data.materials.append(m); 
    for p in o.data.polygons: p.use_smooth=True
    return o
def tube(pts,r,m,cyc=False):
    c=bpy.data.curves.new('s','CURVE'); c.dimensions='3D'; c.bevel_depth=r; c.bevel_resolution=3; s=c.splines.new('NURBS'); s.points.add(len(pts)-1); s.use_endpoint_u=True; s.order_u=4; s.use_cyclic_u=cyc
    for p,q in zip(s.points,pts): p.co=(*q,1)
    o=bpy.data.objects.new('s',c); sc.collection.objects.link(o); c.materials.append(m); return o
def plate(w,h,img,M,name):
    me=bpy.data.meshes.new(name); me.from_pydata([(-w/2,0,0),(w/2,0,0),(w/2,0,h),(-w/2,0,h)],[],[(0,1,2,3)]); uv=me.uv_layers.new()
    for i,c in enumerate(((0,0),(1,0),(1,1),(0,1))): uv.data[i].uv=c
    o=bpy.data.objects.new(name,me); sc.collection.objects.link(o); o.matrix_world=M; me.materials.append(mat(name,(1,1,1),.65,0,1,T+img)); s=o.modifiers.new('s','SOLIDIFY'); s.thickness=.012; return o
if what=='closed':
    o=box((-.95,-.7,0),(.95,.7,.86),kraft,.07,seg=5); s=o.modifiers.new('sub','SUBSURF'); s.subdivision_type='SIMPLE'; s.levels=s.render_levels=5
    t=bpy.data.textures.new('n','CLOUDS'); t.noise_scale=.35; d=o.modifiers.new('d','DISPLACE'); d.texture=t; d.strength=.05; d.mid_level=.5
    # the flap of the paper's fold on the side that is seen, and on the top
    r=.026
    for z in(.0,): 
        tube([(-1.0,0,0),(-.995,0,.45),(-.97,0,.87),(-.85,0,.905),(0,.0,.91),(.85,0,.905),(.97,0,.87),(.995,0,.45),(1.0,0,0)],r,twine)
        tube([(.12,-.75,0),(.12,-.745,.45),(.12,-.72,.87),(.12,-.6,.905),(.12,0,.92),(.12,.6,.905),(.12,.72,.87),(.12,.75,0)],r,twine)
    k=Vector((.12,0,.95)); bpy.ops.mesh.primitive_uv_sphere_add(radius=.065,location=k); bpy.context.object.data.materials.append(twine)
    for s in(-1,1): tube([k,k+Vector((s*.18,-.16,.16)),k+Vector((s*.46,-.24,.20)),k+Vector((s*.52,-.02,.10)),k+Vector((s*.26,.06,.05)),k],r,twine)
    tube([k,k+Vector((-.1,-.22,.05)),k+Vector((-.26,-.42,-.02)),k+Vector((-.34,-.6,-.03))],r,twine); tube([k,k+Vector((.14,-.22,.05)),k+Vector((.2,-.45,-.02)),k+Vector((.36,-.58,-.03))],r,twine)
    mid,cd,far=Vector((0,0,.48)),Vector((-.30,-1,.72)),6.3; asp=.76
else:
    n=90; me=bpy.data.meshes.new('p'); bm=bmesh.new(); g=[]
    for j in range(n+1):
        for i in range(n+1):
            x,y=(i/n-.5)*4.3,(j/n-.5)*3.5; e=max(abs(x)-1.25,0)**1.7*.38+max(abs(y)-1.0,0)**1.7*.42; w=noise.noise(Vector((x*1.6,y*1.6,2)))*.09+abs(noise.noise(Vector((x*3.2,y*3.2,7))))*.09
            c=-.05*math.exp(-((abs(x)-.95)/.05)**2)-.05*math.exp(-((abs(y)-.75)/.05)**2)
            jx,jy=noise.noise(Vector((y*2.4,x,1)))*.10,noise.noise(Vector((x*2.4,y,4)))*.10
            g.append(bm.verts.new((x+jx-(.12*max(abs(x)-1.4,0)*math.copysign(1,x)),y+jy,e+w*(1 if e else .5)+c+.02)))
    for j in range(n):
        for i in range(n): a=j*(n+1)+i; bm.faces.new((g[a],g[a+1],g[a+n+2],g[a+n+1])).smooth=True
    bm.to_mesh(me); o=bpy.data.objects.new('p',me); sc.collection.objects.link(o); me.materials.append(inside); s=o.modifiers.new('s','SOLIDIFY'); s.thickness=.02
    # the box, open, its four flaps turned out
    h=.62; a,b=.98,.62; t=.03; y0=.30
    for lo,hi in(((-a,y0-b,.05),(a,y0-b+t,h)),((-a,y0+b-t,.05),(a,y0+b,h)),((-a,y0-b,.05),(-a+t,y0+b,h)),((a-t,y0-b,.05),(a,y0+b,h)),((-a,y0-b,.05),(a,y0+b,.08))): box(lo,hi,board,.008)
    for p,ax,ang,lo,hi in(((0,y0-b,h),'X',62,(-a+.02,-.50,-t),(a-.02,0,0)),((0,y0+b,h),'X',-35,(-a+.02,0,-t),(a-.02,.5,0)),((-a,y0,h),'Y',-38,(-.5,-b+.02,-t),(0,b-.02,0)),((a,y0,h),'Y',38,(0,-b+.02,-t),(.5,b-.02,0))):
        box(lo,hi,board,.008,Matrix.Translation(p)@Matrix.Rotation(math.radians(ang),4,ax))
    # crumpled paper in it, and the spray standing in it
    for i in range(26):
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=3,radius=random.uniform(.10,.16),location=(random.uniform(-a+.2,a-.2),y0+random.uniform(-b+.17,b-.17),h-.20+random.uniform(-.08,.05))); q=bpy.context.object
        for v in q.data.vertices: v.co*=1+noise.noise(v.co*13+Vector((i,0,0)))*.55
        q.data.materials.append(mat(f'c{i}',(.62,.50,.33),.9))
    plate(1.78,1.78,'spraycard.png',Matrix.Translation((-.04,y0-.10,.42))@Matrix.Rotation(math.radians(-14),4,'X')@Matrix.Rotation(math.radians(-4),4,'Y'),'card')
    for i,(x,y,z,r) in enumerate(((.36,-1.18,.15,-9),(.50,-1.34,.17,-2),(.64,-1.52,.19,6))):
        plate(1.18,.543,'scrip.png',Matrix.Translation((x,y,z))@Matrix.Rotation(math.radians(r),4,'Z')@Matrix.Rotation(math.radians(-62),4,'X'),f'n{i}')
    tube([(-1.75,-.75,.24),(-1.35,-1.0,.17),(-.95,-.72,.15),(-.72,-1.05,.15),(-1.05,-1.32,.17),(-1.4,-1.12,.18),(-1.05,-.86,.17),(-.55,-1.22,.16),(-.25,-1.45,.17),(-.05,-1.18,.17)],.026,twine)
    mid,cd,far=Vector((0,-.08,.80)),Vector((.10,-1,.62)),10.8; asp=.90
cam=bpy.data.objects.new('c',bpy.data.cameras.new('c')); sc.collection.objects.link(cam); sc.camera=cam; cam.data.lens=85; cd.normalize(); cam.location=mid+cd*far; cam.rotation_euler=(-cd).to_track_quat('-Z','Y').to_euler()
for p,e,c,s in(((-3,-3,5),340,(1,.80,.55),1.6),((4,-1,3),130,(1,.70,.42),1.5),((1,5,3.5),200,(.72,.82,1),1.6)):
    l=bpy.data.objects.new('l',bpy.data.lights.new('l','AREA')); sc.collection.objects.link(l); l.location=p; l.data.energy=e; l.data.color=c; l.data.size=s; l.rotation_euler=(mid-l.location).to_track_quat('-Z','Y').to_euler()
w=bpy.data.worlds.new('w'); sc.world=w; w.use_nodes=True; w.node_tree.nodes['Background'].inputs[0].default_value=(.30,.27,.25,1); w.node_tree.nodes['Background'].inputs[1].default_value=.7
sc.render.engine='CYCLES'; sc.cycles.samples=S; sc.cycles.use_denoising=True; sc.cycles.max_bounces=5; sc.render.threads_mode='FIXED'; sc.render.threads=2; sc.render.film_transparent=True; sc.render.image_settings.color_mode='RGBA'
sc.view_settings.view_transform='Standard'; sc.render.resolution_x=W; sc.render.resolution_y=int(W*asp); sc.render.filepath=out; bpy.ops.render.render(write_still=True); print('done',what)
