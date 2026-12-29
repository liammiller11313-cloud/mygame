import bpy,math,json,random
from mathutils import Vector,Matrix
R=math.radians
def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
M=[Matrix.Identity(4)]
class at:
    def __init__(s,x=0,y=0,z=0,rz=0,rx=0,ry=0,k=1): s.m=Matrix.Translation((x,y,z))@Matrix.Rotation(R(rz),4,'Z')@Matrix.Rotation(R(rx),4,'X')@Matrix.Rotation(R(ry),4,'Y')@Matrix.Scale(k,4)
    def __enter__(s): M.append(M[-1]@s.m)
    def __exit__(s,*a): M.pop()
_m={}
def mat(name,col=(.5,.5,.5),rough=.7,metal=0,kind=None,col2=None,emit=0,scale=1,bump=.3,alpha=1,img=None):
    if name in _m: return _m[name]
    m=bpy.data.materials.new(name);m.use_nodes=True;n=m.node_tree.nodes;l=m.node_tree.links;b=n['Principled BSDF']
    b.inputs['Base Color'].default_value=(*col,1);b.inputs['Roughness'].default_value=rough;b.inputs['Metallic'].default_value=metal
    if emit: b.inputs['Emission Color'].default_value=(*col,1);b.inputs['Emission Strength'].default_value=emit
    if alpha<1: b.inputs['Alpha'].default_value=alpha
    uv=n.new('ShaderNodeTexCoord').outputs['UV'];mp=n.new('ShaderNodeMapping');l.new(uv,mp.inputs[0])
    def noise(s,det=6,stretch=None,seed=0):
        q=n.new('ShaderNodeTexNoise');q.inputs['Scale'].default_value=s;q.inputs['Detail'].default_value=det
        p=n.new('ShaderNodeMapping');l.new(uv,p.inputs[0]);p.inputs['Location'].default_value=(seed,seed*2,0)
        if stretch:p.inputs['Scale'].default_value=stretch
        l.new(p.outputs[0],q.inputs['Vector']);return q.outputs['Fac']
    def ramp(f,a,c,p0=.35,p1=.65):
        r=n.new('ShaderNodeValToRGB');l.new(f,r.inputs[0]);e=r.color_ramp.elements;e[0].position=p0;e[1].position=p1;e[0].color=(*a,1);e[1].color=(*c,1);return r.outputs[0]
    def mul(a,c,f=1):
        x=n.new('ShaderNodeMix');x.data_type='RGBA';x.blend_type='MULTIPLY';x.inputs[0].default_value=f;l.new(a,x.inputs[6]);l.new(c,x.inputs[7]);return x.outputs[2]
    def bmp(h,s,d=.05):
        q=n.new('ShaderNodeBump');q.inputs['Strength'].default_value=s;q.inputs['Distance'].default_value=d;l.new(h,q.inputs['Height']);l.new(q.outputs[0],b.inputs['Normal'])
    base=b.inputs['Base Color']
    if kind in('brick','tile'):
        t=n.new('ShaderNodeTexBrick');l.new(uv,t.inputs['Vector']);t.inputs['Scale'].default_value=1
        t.inputs['Color1'].default_value=(*col,1);t.inputs['Color2'].default_value=(*(col2 or col),1)
        if kind=='brick': t.inputs['Mortar'].default_value=(.33,.30,.19,1);t.inputs['Brick Width'].default_value=1.7*scale;t.inputs['Row Height'].default_value=.62*scale;t.inputs['Mortar Size'].default_value=.05
        else: t.offset=0;t.inputs['Mortar'].default_value=(.30,.28,.22,1);t.inputs['Brick Width'].default_value=scale;t.inputs['Row Height'].default_value=scale;t.inputs['Mortar Size'].default_value=.035
        t.inputs['Mortar Smooth'].default_value=.3
        g=ramp(noise(1.6),(.55,.55,.55),(1,1,1),.3,.6);l.new(mul(t.outputs['Color'],g),base)
        iv=n.new('ShaderNodeMath');iv.operation='SUBTRACT';iv.inputs[0].default_value=1;l.new(t.outputs['Fac'],iv.inputs[1]);bmp(iv.outputs[0],.7 if kind=='brick' else .3,.06)
    elif kind=='noise':
        f=noise(scale,8);l.new(ramp(f,col,col2 or [c*.7 for c in col]),base);bmp(noise(scale*6),bump*.4,.03)
    elif kind=='wood':
        f=noise(1.0*scale,6,(.5,7,1));l.new(ramp(f,col,col2 or [c*.5 for c in col]),base);bmp(f,bump,.03)
    elif kind=='planks':
        t=n.new('ShaderNodeTexBrick');l.new(uv,t.inputs['Vector']);t.inputs['Scale'].default_value=1;t.offset=.37;t.inputs['Color1'].default_value=(*col,1);t.inputs['Color2'].default_value=(*(col2),1);t.inputs['Mortar'].default_value=(.02,.012,.008,1)
        t.inputs['Brick Width'].default_value=7;t.inputs['Row Height'].default_value=1.0;t.inputs['Mortar Size'].default_value=.03
        l.new(mul(t.outputs['Color'],ramp(noise(1,6,(.5,7,1)),(.5,.5,.5),(1,1,1))),base);bmp(noise(1,6,(.5,7,1)),.2,.03)
    elif kind=='img':
        t=n.new('ShaderNodeTexImage');t.image=bpy.data.images.load(img);l.new(uv,t.inputs[0]);l.new(t.outputs[0],base)
        if emit: l.new(t.outputs[0],b.inputs['Emission Color'])
    _m[name]=m;return m
def _add(me,m,bev=0,smooth=False):
    o=bpy.data.objects.new('o',me);bpy.context.collection.objects.link(o);o.matrix_world=M[-1].copy();me.materials.append(m)
    if bev:
        q=o.modifiers.new('b','BEVEL');q.width=bev;q.segments=2;q.limit_method='ANGLE'
    if smooth:
        for p in me.polygons:p.use_smooth=True
    return o
def box(x,y,z,sx,sy,sz,m,bev=.05,fit=False):
    """corner + size, in studs; uv in studs (or 0..1 on every face with fit)"""
    v=[(x+sx*i,y+sy*j,z+sz*k) for k in(0,1) for j in(0,1) for i in(0,1)]
    f=[(0,2,3,1),(4,5,7,6),(0,1,5,4),(1,3,7,5),(3,2,6,7),(2,0,4,6)]
    me=bpy.data.meshes.new('b');me.from_pydata(v,[],f);u=me.uv_layers.new()
    for p in me.polygons:
        for li in p.loop_indices:
            c=Vector(me.vertices[me.loops[li].vertex_index].co);n=p.normal
            if fit:
                a=((c.x-x)/sx,(c.y-y)/sy,(c.z-z)/sz)
                w=(a[0],a[2]) if abs(n.y)>.5 else (a[1],a[2]) if abs(n.x)>.5 else (a[0],a[1])
            else:
                g=c
                w=(g.x,g.z) if abs(n.y)>.5 else (g.y,g.z) if abs(n.x)>.5 else ((g.x,g.y) if sx>=sy else (g.y,g.x))
                if sz>max(sx,sy) and m.name.startswith('W_'): w=(w[1],w[0])
            u.data[li].uv=w
    return _add(me,m,min(bev,.3*min(sx,sy,sz)))
def cyl(x,y,z,r,h,m,r2=None,seg=32,bev=.03):
    import bmesh
    bm=bmesh.new();bmesh.ops.create_cone(bm,cap_ends=True,segments=seg,radius1=r,radius2=r if r2 is None else r2,depth=h,calc_uvs=True)
    bmesh.ops.translate(bm,verts=bm.verts,vec=(x,y,z+h/2));me=bpy.data.meshes.new('c');bm.to_mesh(me);me.uv_layers or me.uv_layers.new()
    o=_add(me,m,min(bev,.3*min(r,h)))
    for p in me.polygons:p.use_smooth=len(p.vertices)==4
    return o
def sph(x,y,z,r,m,sz=1):
    import bmesh
    bm=bmesh.new();bmesh.ops.create_uvsphere(bm,u_segments=28,v_segments=16,radius=r,calc_uvs=True)
    bmesh.ops.scale(bm,verts=bm.verts,vec=(1,1,sz));bmesh.ops.translate(bm,verts=bm.verts,vec=(x,y,z));me=bpy.data.meshes.new('s');bm.to_mesh(me);return _add(me,m,0,True)
def rod(a,b,r,m):
    a,b=Vector(a),Vector(b);d=b-a
    M.append(M[-1]@Matrix.Translation(a)@d.to_track_quat('Z','Y').to_matrix().to_4x4());o=cyl(0,0,0,r,d.length,m,bev=0,seg=10);M.pop();return o
def point(x,y,z,w,col,r=.35):
    d=bpy.data.lights.new('p','POINT');d.energy=w;d.color=col;d.shadow_soft_size=r;o=bpy.data.objects.new('p',d);bpy.context.collection.objects.link(o);o.location=M[-1]@Vector((x,y,z));return o
def area(p,to,w,col,sx,sy,spread=180):
    d=bpy.data.lights.new('a','AREA');d.shape='RECTANGLE';d.size=sx;d.size_y=sy;d.energy=w;d.color=col;d.spread=R(spread);o=bpy.data.objects.new('a',d);bpy.context.collection.objects.link(o)
    p=Vector(p);o.location=p;o.rotation_euler=(Vector(to)-p).to_track_quat('-Z','Z').to_euler();o.visible_camera=False;return o
_src={}
def glb(file):
    if file in _src: return _src[file]
    old=set(bpy.data.objects);bpy.ops.import_scene.gltf(filepath='/home/user/mygame/models/'+file);new=[o for o in bpy.data.objects if o not in old]
    c=bpy.data.collections.new('src_'+file);d={}
    for o in new:
        mw=o.matrix_world.copy();o.parent=None;o.matrix_world=mw
    for o in new:
        for k in list(o.users_collection):k.objects.unlink(o)
        if o.type=='MESH': d[o.name]=o
    _src[file]=d;return d
def piece(names,rz=0,x=0,y=0,z=0,k=1,file='LivingRoom-1.glb',rx=0,ry=0,keepz=False):
    """copies of pieces, turned about their common middle at the floor, set down with the middle at x,y"""
    d=glb(file);src=[d[n] for n in names]
    pts=[o.matrix_world@Vector(b) for o in src for b in o.bound_box];mn=[min(p[i] for p in pts) for i in range(3)];mx=[max(p[i] for p in pts) for i in range(3)]
    c=Matrix.Translation((-(mn[0]+mx[0])/2,-(mn[1]+mx[1])/2,0 if keepz else -mn[2]))
    t=M[-1]@Matrix.Translation((x,y,z))@Matrix.Rotation(R(rz),4,'Z')@Matrix.Rotation(R(rx),4,'X')@Matrix.Rotation(R(ry),4,'Y')@Matrix.Scale(k,4)@c
    for o in src:
        q=o.copy();bpy.context.collection.objects.link(q);q.matrix_world=t@o.matrix_world
def window_left(y,z,w,h,frame,plank,T=.8,n=3,sill=True):
    """a hole in the left wall gets a frame, blue glass, planks on the room side. the wall itself leaves the hole"""
    g=mat('glass',(.05,.13,.36),.5,emit=1.5)
    box(-T+.1,y,z,.08,w,h,g,0).visible_shadow=False
    for a in((-T-.02,y-.25,z-.25,T+.14,.3,h+.5),(-T-.02,y+w-.05,z-.25,T+.14,.3,h+.5),(-T-.05,y-.29,z+h-.05,T+.2,w+.58,.34),(-T-.02,y-.4,z-.3,T+.3,w+.8,.3)):box(*a,frame)
    box(-T+.15,y+w/2-.09,z,.15,.18,h,frame)
    rnd=random.Random(int(y*10+w));
    for i in range(n):
        zz=z+h*(i+.5)/n-.42
        with at(.12+.05*(i%2),y+w/2,zz,rx=rnd.uniform(-9,9)):
            box(0,-w/2-.75,0,.16,w+1.5,.8,plank,.03)
            for s in(-1,1):cyl_x(.16,s*(w/2+.4),.4,.07,.06,mat('nail',(.25,.24,.22),.4,.9))
def cyl_x(x,y,z,r,h,m):
    with at(x,y,z,ry=90):return cyl(0,0,0,r,h,m,seg=12,bev=0)
def wall(axis,pos,a,b,h,T,m,holes=(),cap=None,z0=0):
    """a wall with holes (from,to,z0,z1); axis x: along x behind y=pos; axis y: along y left of x=pos. cap = dark cut edge on top"""
    def put(p,q,z,zz):
        if q-p<.01 or zz-z<.01:return
        if axis=='x':box(p,pos,z,q-p,T,zz-z,m,0)
        else:box(pos-T,p,z,T,q-p,zz-z,m,0)
    x=a
    for p,q,z,zz in sorted(holes):put(x,p,z0,h);put(p,q,z0,z);put(p,q,zz,h);x=q
    put(x,b,z0,h)
    if cap:
        if axis=='x':box(a,pos-.02,h,b-a,T+.04,.12,cap,0)
        else:box(pos-T-.02,a,h,T+.04,b-a,.12,cap,0)
def chair(m,seat=None,k=1):
    seat=seat or m
    for x in(-.75,.75):
        box(x-.11,-.8,0,.22,.22,1.75,m);box(x-.11,.6,0,.22,.22,4.1,m)
    box(-.95,-.9,1.75,1.9,1.8,.22,seat,.06)
    box(-.8,.64,2.55,1.6,.12,.4,m);box(-.8,.64,3.35,1.6,.12,.55,m)
def survivor(cloth,pants,skin,hair,pose=0):
    """the blocky kind, seen from behind, facing +y. 5.2 studs"""
    box(-.98,-.48,0,.94,.95,2,pants,.05);box(.04,-.48,0,.94,.95,2,pants,.05);box(-1,-.5,2,2,1,2,cloth,.05)
    with at(-1.5,0,3.7,rx=62):box(-.48,-.48,-1.7,.96,.96,2,cloth,.05);box(-.47,-.47,-2.0,.94,.94,.35,skin,.05)
    with at(1.5,0,3.7,rx=12):box(-.48,-.48,-1.7,.96,.96,2,cloth,.05);box(-.47,-.47,-2.0,.94,.94,.35,skin,.05)
    cyl(0,0,4.0,.62,1.15,skin,bev=.18);cyl(0,-.03,4.5,.7,.75,hair,bev=.2);box(-.66,-.98,2.3,1.32,.5,1.5,mat('pack',(.13,.11,.07),.9),.12)
def finish(name,W,D,H,az,el,pad,anchors,res,samples,ex=.25,extra=(),fill=4300):
    sc=bpy.context.scene;sc.render.engine='CYCLES';sc.cycles.device='CPU';sc.cycles.samples=samples;sc.cycles.use_denoising=True;sc.cycles.max_bounces=5;sc.cycles.sample_clamp_indirect=6
    try: sc.cycles.denoiser='OPENIMAGEDENOISE'
    except Exception as e: print(e)
    sc.render.film_transparent=True;sc.render.image_settings.file_format='PNG';sc.render.image_settings.color_mode='RGBA';sc.render.threads_mode='FIXED';sc.render.threads=3
    sc.view_settings.view_transform='AgX';sc.view_settings.look='AgX - Medium High Contrast';sc.view_settings.exposure=ex
    w=bpy.data.worlds.new('w');sc.world=w;w.use_nodes=True;w.node_tree.nodes['Background'].inputs[0].default_value=(.10,.15,.30,1);w.node_tree.nodes['Background'].inputs[1].default_value=.8;area((W*.9,-34,30),(W*.45,D*.4,2),fill,(.96,.90,.92),26,16)
    cam=bpy.data.cameras.new('c');co=bpy.data.objects.new('c',cam);bpy.context.collection.objects.link(co);sc.camera=co;cam.lens=95;cam.sensor_width=36;cam.clip_end=2000
    c=Vector((W/2,D/2,H*.35));dirv=Vector((math.sin(R(az))*math.cos(R(el)),-math.cos(R(az))*math.cos(R(el)),math.sin(R(el))));co.location=c+dirv*130;co.rotation_euler=(-dirv).to_track_quat('-Z','Y').to_euler()
    T=.9;pts=[Vector((x,y,z)) for x in(-T,W) for y in(0,D+T) for z in(-.8,)]+[Vector((-T,0,H)),Vector((-T,D+T,H)),Vector((W,D+T,H))]+[Vector(e) for e in extra]
    bpy.context.view_layer.update();inv=co.matrix_world.inverted()
    def pr(p): q=inv@Vector(p);return q.x/-q.z,q.y/-q.z
    P=[pr(p) for p in pts];x0,x1=min(p[0] for p in P),max(p[0] for p in P);y0,y1=min(p[1] for p in P),max(p[1] for p in P)
    f=1/((x1-x0)*(1+pad));cam.lens=f*36;asp=(y1-y0)/(x1-x0);cam.shift_x=(x0+x1)/2*f;cam.shift_y=(y0+y1)/2*f
    sc.render.resolution_x=res;sc.render.resolution_y=int(round(res*asp*(1+pad)/(1+pad)));
    ry=sc.render.resolution_y/res
    A={k:[round(.5+pr(v)[0]*f-cam.shift_x,4),round(.5-(pr(v)[1]*f-cam.shift_y)/ry,4)] for k,v in anchors.items()}
    A['_size']=[res,sc.render.resolution_y];json.dump(A,open(name+'.json','w'),indent=1)
    sc.render.filepath=bpy.path.abspath('//') if 0 else __import__('os').path.abspath(name+'.png');bpy.ops.render.render(write_still=True);print('done',name,A)
