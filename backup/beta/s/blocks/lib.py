import bpy, math, sys
from mathutils import Vector
def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s=bpy.context.scene; s.render.engine='CYCLES'; s.cycles.device='CPU'
    s.view_settings.view_transform='Standard'; s.view_settings.look='None'
    s.world=bpy.data.worlds.new('w'); s.world.use_nodes=True
    return s
def lin(c): return tuple(((x/255)/12.92 if x/255<=.04045 else ((x/255+.055)/1.055)**2.4) for x in c)
_m={}
def mat(c,rough=.55,emit=0,metal=0,name=None):
    k=(tuple(c),rough,emit,metal)
    if k in _m: return _m[k]
    m=bpy.data.materials.new(str(k)); m.use_nodes=True; b=m.node_tree.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value=(*lin(c),1); b.inputs['Roughness'].default_value=rough; b.inputs['Metallic'].default_value=metal
    if emit: b.inputs['Emission Color'].default_value=(*lin(c),1); b.inputs['Emission Strength'].default_value=emit
    _m[k]=m; return m
def _fin(o,c,bev,rot,parent,kw):
    o.data.materials.append(c if isinstance(c,bpy.types.Material) else mat(c,**kw))
    if bev:
        b=o.modifiers.new('b','BEVEL'); b.width=bev; b.segments=2; b.limit_method='ANGLE'
    if rot: o.rotation_euler=[math.radians(r) for r in rot]
    if parent: o.parent=parent
    return o
def box(p,s,c,bev=.06,rot=None,parent=None,**kw):
    bpy.ops.mesh.primitive_cube_add(size=1,location=p); o=bpy.context.object; o.scale=s
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    return _fin(o,c,bev,rot,parent,kw)
def cyl(p,r,h,c,rot=None,bev=.05,r2=None,parent=None,v=48,smooth=True,**kw):
    if r2 is None: bpy.ops.mesh.primitive_cylinder_add(radius=r,depth=h,location=p,vertices=v)
    else: bpy.ops.mesh.primitive_cone_add(radius1=r,radius2=r2,depth=h,location=p,vertices=v)
    o=bpy.context.object
    if smooth: bpy.ops.object.shade_auto_smooth(angle=.6)
    return _fin(o,c,bev,rot,parent,kw)
def prism(pts,y0,y1,c,**kw):
    n=len(pts); v=[(x,y0,z) for x,z in pts]+[(x,y1,z) for x,z in pts]
    f=[tuple(range(n)),tuple(range(2*n-1,n-1,-1))]+[(i,(i+n),((i+1)%n)+n,(i+1)%n) for i in range(n)]
    m=bpy.data.meshes.new('p'); m.from_pydata(v,[],f); m.update(); o=bpy.data.objects.new('p',m); bpy.context.collection.objects.link(o)
    import bmesh; bm=bmesh.new(); bm.from_mesh(m); bmesh.ops.recalc_face_normals(bm,faces=bm.faces); bm.to_mesh(m); bm.free()
    return _fin(o,c,0,None,None,kw)
def area(p,to,size,power,c=(255,255,255),size_y=None):
    l=bpy.data.lights.new('a','AREA'); l.energy=power; l.size=size; l.color=lin(c)
    if size_y: l.shape='RECTANGLE'; l.size_y=size_y
    o=bpy.data.objects.new('a',l); bpy.context.collection.objects.link(o); o.location=p
    o.rotation_euler=(Vector(to)-Vector(p)).to_track_quat('-Z','Y').to_euler(); o.visible_camera=False; return o
def point(p,power,c=(255,200,130),r=.4):
    l=bpy.data.lights.new('p','POINT'); l.energy=power; l.shadow_soft_size=r; l.color=lin(c)
    o=bpy.data.objects.new('p',l); bpy.context.collection.objects.link(o); o.location=p; o.visible_camera=False; return o
def spot(p,to,power,c=(255,200,130),deg=60,r=.3,blend=.6):
    l=bpy.data.lights.new('s','SPOT'); l.energy=power; l.shadow_soft_size=r; l.color=lin(c); l.spot_size=math.radians(deg); l.spot_blend=blend
    o=bpy.data.objects.new('s',l); bpy.context.collection.objects.link(o); o.location=p
    o.rotation_euler=(Vector(to)-Vector(p)).to_track_quat('-Z','Y').to_euler(); return o
def sun(rot,power,c=(255,255,255),ang=3):
    l=bpy.data.lights.new('s','SUN'); l.energy=power; l.color=lin(c); l.angle=math.radians(ang)
    o=bpy.data.objects.new('s',l); bpy.context.collection.objects.link(o); o.rotation_euler=[math.radians(r) for r in rot]; return o
def world(top,bottom,power=1,at=.45):
    w=bpy.context.scene.world.node_tree; n=w.nodes; bg=n['Background']; bg.inputs[1].default_value=power
    tc=n.new('ShaderNodeTexCoord'); sx=n.new('ShaderNodeSeparateXYZ'); r=n.new('ShaderNodeValToRGB')
    r.color_ramp.elements[0].color=(*lin(bottom),1); r.color_ramp.elements[1].color=(*lin(top),1)
    r.color_ramp.elements[0].position=0.0; r.color_ramp.elements[1].position=at
    w.links.new(tc.outputs['Generated'],sx.inputs[0]); w.links.new(sx.outputs[2],r.inputs[0]); w.links.new(r.outputs[0],bg.inputs[0])
def cam(p,to,lens=35,ortho=None,shift=(0,0)):
    c=bpy.data.cameras.new('c'); c.lens=lens; c.clip_end=2000; c.clip_start=.05
    if ortho: c.type='ORTHO'; c.ortho_scale=ortho
    c.shift_x,c.shift_y=shift
    o=bpy.data.objects.new('c',c); bpy.context.collection.objects.link(o); o.location=p
    o.rotation_euler=(Vector(to)-Vector(p)).to_track_quat('-Z','Y').to_euler(); bpy.context.scene.camera=o; return o
def person(p,yaw,shirt,pants,skin=(214,170,120),hair=(60,42,30)):
    """a plain blocky figure, feet at p"""
    e=bpy.data.objects.new('e',None); bpy.context.collection.objects.link(e); e.location=p; e.rotation_euler=(0,0,math.radians(yaw))
    for x in(-.5,.5): box((x,0,1),(.96,.95,2),pants,parent=e,bev=.08)
    box((0,0,3),(2,1,2),shirt,parent=e,bev=.08)
    box((-1.5,0,3),(.96,.95,2),skin,parent=e,bev=.08); box((1.5,0,3),(.96,.95,2),skin,parent=e,bev=.08)
    cyl((0,0,4.6),.6,1.15,skin,parent=e,bev=.18)
    cyl((0,.08,4.85),.68,.9,hair,parent=e,bev=.2)
    return e
def shoot(out,w,h,spp,transparent=False):
    s=bpy.context.scene; s.render.resolution_x=w; s.render.resolution_y=h; s.render.film_transparent=transparent
    s.cycles.samples=spp; s.cycles.use_denoising=True; s.cycles.denoiser='OPENIMAGEDENOISE'; s.cycles.max_bounces=6; s.cycles.sample_clamp_indirect=6
    s.render.image_settings.file_format='PNG'; s.render.image_settings.color_mode='RGBA' if transparent else 'RGB'
    s.render.filepath=out; bpy.ops.render.render(write_still=True)
