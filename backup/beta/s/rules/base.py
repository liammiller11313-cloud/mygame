import bpy,math,random,sys,os
from mathutils import Vector
W='/tmp/claude-0/s/685061719814/scratchpad/beta/s/rules/'
M='/home/user/mygame/models/'
F=W+'fonts/'
def args():
    a=sys.argv[1:]; return {k:v for k,v in (x.split('=') for x in a if '=' in x)}
def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s=bpy.context.scene; s.render.engine='CYCLES'; s.cycles.device='CPU'; s.cycles.use_denoising=True
    s.cycles.max_bounces=6; s.render.threads_mode='FIXED'; s.render.threads=2
    s.view_settings.view_transform='AgX'; s.view_settings.look='AgX - Medium High Contrast'
    w=bpy.data.worlds.new('w'); s.world=w; w.use_nodes=True
    return s
def world(c,st):
    n=bpy.context.scene.world.node_tree.nodes['Background']; n.inputs[0].default_value=(*c,1); n.inputs[1].default_value=st
def srgb(r,g,b):
    f=lambda v:((v/255)/12.92 if v/255<=.04045 else ((v/255+.055)/1.055)**2.4); return (f(r),f(g),f(b))
_m={}
def mat(c,rough=.6,metal=0,emit=0,ec=None,noise=0,scale=8,bump=0,alpha=1,trans=0,coat=0):
    k=(c,rough,metal,emit,ec,noise,scale,bump,alpha,trans,coat)
    if k in _m: return _m[k]
    m=bpy.data.materials.new('m'); m.use_nodes=True; nt=m.node_tree; b=nt.nodes['Principled BSDF']; col=srgb(*c)
    b.inputs['Base Color'].default_value=(*col,1); b.inputs['Roughness'].default_value=rough; b.inputs['Metallic'].default_value=metal
    b.inputs['Alpha'].default_value=alpha; b.inputs['Transmission Weight'].default_value=trans; b.inputs['Coat Weight'].default_value=coat
    if emit: b.inputs['Emission Color'].default_value=(*srgb(*(ec or c)),1); b.inputs['Emission Strength'].default_value=emit
    if noise or bump:
        t=nt.nodes.new('ShaderNodeTexNoise'); t.inputs['Scale'].default_value=scale; t.inputs['Detail'].default_value=8
        tc=nt.nodes.new('ShaderNodeTexCoord'); nt.links.new(tc.outputs['Object'],t.inputs['Vector'])
        if noise:
            r=nt.nodes.new('ShaderNodeValToRGB'); r.color_ramp.elements[0].position=.3; r.color_ramp.elements[1].position=.7
            r.color_ramp.elements[0].color=(*[v*(1-noise) for v in col],1); r.color_ramp.elements[1].color=(*[min(1,v*(1+noise)) for v in col],1)
            nt.links.new(t.outputs['Fac'],r.inputs['Fac']); nt.links.new(r.outputs['Color'],b.inputs['Base Color'])
        if bump:
            u=nt.nodes.new('ShaderNodeBump'); u.inputs['Strength'].default_value=bump; u.inputs['Distance'].default_value=.05
            nt.links.new(t.outputs['Fac'],u.inputs['Height']); nt.links.new(u.outputs['Normal'],b.inputs['Normal'])
    _m[k]=m; return m
def fin(o,m,bev=0,par=None):
    if m: o.data.materials.clear(); o.data.materials.append(m)
    if bev:
        b=o.modifiers.new('b','BEVEL'); b.width=bev; b.segments=2; b.limit_method='ANGLE'
    if par: o.parent=par
    return o
def box(x,y,z,sx,sy,sz,m,rot=0,bev=.01,par=None,r3=None):
    "center x,y ; z is the FOOT"
    bpy.ops.mesh.primitive_cube_add(size=1,location=(x,y,z+sz/2)); o=bpy.context.object; o.scale=(sx,sy,sz)
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True); o.rotation_euler=r3 or (0,0,rot); return fin(o,m,bev,par)
def cyl(x,y,z,r,h,m,v=32,r2=None,rot=(0,0,0),bev=0,par=None,smooth=True):
    if r2 is None: bpy.ops.mesh.primitive_cylinder_add(vertices=v,radius=r,depth=h,location=(x,y,z+h/2))
    else: bpy.ops.mesh.primitive_cone_add(vertices=v,radius1=r,radius2=r2,depth=h,location=(x,y,z+h/2))
    o=bpy.context.object; o.rotation_euler=rot
    if smooth: bpy.ops.object.shade_auto_smooth(angle=.6)
    return fin(o,m,bev,par)
def ball(x,y,z,r,m,sc=(1,1,1),par=None):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=32,ring_count=16,radius=r,location=(x,y,z)); o=bpy.context.object; o.scale=sc; bpy.ops.object.shade_smooth(); return fin(o,m,0,par)
def poly(pts,z,m,h=0):
    "flat polygon, with height h below z"
    me=bpy.data.meshes.new('p'); n=len(pts); v=[(x,y,z) for x,y in pts]; f=[tuple(range(n))]
    if h: v+= [(x,y,z-h) for x,y in pts]; f+=[tuple(range(2*n-1,n-1,-1))]+[(i,i+n,(i+1)%n+n,(i+1)%n) for i in range(n)]
    me.from_pydata(v,[],f); me.update(); o=bpy.data.objects.new('p',me); bpy.context.collection.objects.link(o); return fin(o,m)
def blob(cx,cy,r,seed,n=40,sq=1,amp=.28):
    R=random.Random(seed); ph=[(k,R.random()*6.3,R.uniform(.3,1)/k**.6) for k in (2,3,4,5,7)]; s=sum(a for _,_,a in ph)
    return [(cx+math.cos(t)*rr,cy+math.sin(t)*rr*sq) for t in [i/n*2*math.pi for i in range(n)] for rr in [r*(1+amp*sum(a*math.sin(k*t+p) for k,p,a in ph)/s*2)]]
def text(s,x,y,z,size,m,font='Oswald.ttf',rot=(0,0,0),ext=.002,align='CENTER',par=None):
    c=bpy.data.curves.new('t','FONT'); c.body=s; c.size=size; c.extrude=ext; c.align_x=align; c.align_y='CENTER'; c.font=bpy.data.fonts.load(F+font,check_existing=True)
    o=bpy.data.objects.new('t',c); bpy.context.collection.objects.link(o); o.location=(x,y,z); o.rotation_euler=rot; c.materials.append(m); 
    if par: o.parent=par
    return o
def tube(pts,r,m,cyc=False,bez=False):
    c=bpy.data.curves.new('c','CURVE'); c.dimensions='3D'; c.bevel_depth=r; c.bevel_resolution=4; s=c.splines.new('POLY' if not bez else 'NURBS'); s.points.add(len(pts)-1)
    for p,q in zip(s.points,pts): p.co=(*q,1)
    if bez: s.use_endpoint_u=True; s.order_u=3
    s.use_cyclic_u=cyc; o=bpy.data.objects.new('c',c); bpy.context.collection.objects.link(o); c.materials.append(m); return o
def look(o,t): o.rotation_euler=(Vector(t)-o.location).to_track_quat('-Z','Y').to_euler()
def cam(loc,to,lens=50,fstop=0,focus=None):
    c=bpy.data.cameras.new('c'); o=bpy.data.objects.new('c',c); bpy.context.collection.objects.link(o); o.location=loc; look(o,to); c.lens=lens
    if fstop: c.dof.use_dof=True; c.dof.aperture_fstop=fstop; c.dof.focus_distance=(Vector(focus or to)-Vector(loc)).length
    bpy.context.scene.camera=o; return o
def light(kind,loc,to,e,c=(255,214,160),size=1,spot=40,blend=.5):
    l=bpy.data.lights.new('l',kind); o=bpy.data.objects.new('l',l); bpy.context.collection.objects.link(o); o.location=loc; look(o,to); l.energy=e; l.color=srgb(*c)
    if kind=='AREA': l.size=size
    elif kind=='SPOT': l.spot_size=math.radians(spot); l.spot_blend=blend; l.shadow_soft_size=size
    elif kind=='POINT': l.shadow_soft_size=size
    return o
def bring(f,names):
    before=set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=M+f); new=[o for o in bpy.data.objects if o not in before]; keep=[]
    bpy.context.view_layer.update()
    for o in new:
        if o.type=='MESH' and any(o.name==n or o.name.startswith(n+'.') for n in names): 
            mw=o.matrix_world.copy(); o.parent=None; o.matrix_world=mw; keep.append(o)
    for o in new:
        if o not in keep: bpy.data.objects.remove(o)
    return keep
def bounds(obs):
    bpy.context.view_layer.update(); P=[o.matrix_world@Vector(c) for o in obs for c in o.bound_box]
    return Vector([min(p[i] for p in P) for i in range(3)]),Vector([max(p[i] for p in P) for i in range(3)])
def group(obs,loc,size,rot=(0,0,0),foot=False):
    "join under an empty, centered, the longest side = size"
    a,b=bounds(obs); c=(a+b)/2; 
    if foot: c.z=a.z
    e=bpy.data.objects.new('e',None); bpy.context.collection.objects.link(e)
    for o in obs: 
        mw=o.matrix_world.copy(); mw.translation-=c; o.matrix_world=mw
    bpy.context.view_layer.update()
    for o in obs: o.parent=e
    e.scale=[size/max(b-a)]*3; e.location=loc; e.rotation_euler=rot; return e
def haze(d,c=(255,255,255),size=60,an=.4):
    bpy.ops.mesh.primitive_cube_add(size=size); o=bpy.context.object; m=bpy.data.materials.new('v'); m.use_nodes=True; nt=m.node_tree; nt.nodes.clear()
    v=nt.nodes.new('ShaderNodeVolumePrincipled'); v.inputs['Density'].default_value=d; v.inputs['Color'].default_value=(*srgb(*c),1); v.inputs['Anisotropy'].default_value=an; u=nt.nodes.new('ShaderNodeOutputMaterial'); nt.links.new(v.outputs[0],u.inputs['Volume']); o.data.materials.append(m)
def shoot(out,w,h,spp):
    if 'dry' in args(): print('DRY',len(bpy.data.objects)); return
    s=bpy.context.scene; s.render.resolution_x=int(w); s.render.resolution_y=int(h); s.cycles.samples=int(spp); s.render.filepath=out; bpy.ops.render.render(write_still=True); print('DONE',out)
