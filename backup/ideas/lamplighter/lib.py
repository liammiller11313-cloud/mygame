import bpy, bmesh, math, os, sys, random
import numpy as np
from mathutils import Vector, Matrix, Quaternion
ROOT='/tmp/claude-0/s/685061719814/scratchpad/ideas/lamplighter'
V=Vector; X,Y,Z=V((1,0,0)),V((0,1,0)),V((0,0,1))
class _S:
    def __getattr__(s,k): return getattr(bpy.context.scene,k)
    def __setattr__(s,k,v): setattr(bpy.context.scene,k,v)
sc=_S(); MATS={}
def begin():
    bpy.ops.wm.read_factory_settings(use_empty=True); MATS.clear()
    sc.render.engine='CYCLES'; sc.cycles.device='CPU'; sc.cycles.use_denoising=True; sc.view_settings.view_transform='AgX'
    try: sc.view_settings.look='AgX - Medium High Contrast'
    except Exception as e: print(e)
    sc.cycles.max_bounces=7; sc.cycles.transparent_max_bounces=24; sc.cycles.caustics_reflective=False; sc.cycles.caustics_refractive=False; sc.cycles.sample_clamp_indirect=6
    sc.render.use_persistent_data=False
# ------------------------------------------------------------------ materials
class N:
    """tiny node writer"""
    def __init__(s,name):
        s.m=bpy.data.materials.new(name); s.m.use_nodes=True; s.t=s.m.node_tree; s.t.nodes.clear(); s.out=s.t.nodes.new('ShaderNodeOutputMaterial')
    def n(s,kind,ins=None,**props):
        q=s.t.nodes.new('ShaderNode'+kind)
        for k,v in props.items(): setattr(q,k,v)
        for k,v in (ins or {}).items():
            i=q.inputs[k]
            if isinstance(v,bpy.types.NodeSocket): s.t.links.new(v,i)
            elif isinstance(v,(tuple,list)) and len(v)==3 and i.type=='RGBA': i.default_value=(*v,1)
            else: i.default_value=v
        return q
    def math(s,op,a,b=0,clamp=False): return s.n('Math',{0:a,1:b},operation=op,use_clamp=clamp).outputs[0]
    def mix(s,f,a,b): q=s.n('Mix',{0:f,6:a,7:b},data_type='RGBA'); return q.outputs[2]
    def ramp(s,v,a,b): q=s.n('MapRange',{0:v,1:a,2:b,3:0.0,4:1.0},interpolation_type='SMOOTHSTEP'); return q.outputs[0]
    def noise(s,scale,detail=4,vec=None,rough=.6,dist=0):
        return s.n('TexNoise',{'Vector':vec or s.co(),'Scale':scale,'Detail':detail,'Roughness':rough,'Distortion':dist}).outputs[0]
    def co(s):
        if not hasattr(s,'_c'): s._c=s.n('TexCoord').outputs['Object']
        return s._c
    def stretch(s,v): return s.n('Mapping',{'Vector':s.co(),'Scale':v}).outputs[0]
    def edge(s,r=.012):
        b=s.n('Bevel',{'Radius':r},samples=4).outputs[0]; g=s.n('NewGeometry').outputs['Normal']
        d=s.n('VectorMath',{0:b,1:g},operation='DOT_PRODUCT').outputs['Value']; return s.math('SUBTRACT',1.0,d)
    def ao(s,d=.1): return s.n('AmbientOcclusion',{'Distance':d},samples=4).outputs['AO']
    def done(s,sh): s.t.links.new(sh,s.out.inputs[0]); return s.m
def metal(name,base,rough=.35,patina=None,pat=.5,wear=(.9,.8,.6),dirt=(.03,.022,.015),paint=False,chips=.62,seed=0,along=None,bump=.25,met=1.0,dirtk=1.0,rust=0,edge=.012,coat=0):
    """base metal or, with paint=True, an enamel over steel: base = the paint."""
    if name in MATS: return MATS[name]
    n=N(name); of=n.n('Mapping',{'Vector':n.co(),'Location':(seed*3.1,seed*1.7,seed*.9)}).outputs[0]
    big=n.noise(4,5,of); fine=n.noise(38,4,of); mid=n.noise(13,5,of)
    scr=n.noise(1,3,n.stretch(tuple(5 if along and abs(a)>.5 else 95 for a in (along or (0,1,0)))),.7)
    e=n.edge(edge); ao=n.ao(.09)
    col=n.mix(n.ramp(big,.3,.7),tuple(c*.72 for c in base),tuple(min(1,c*1.12) for c in base))
    if patina: col=n.mix(n.math('MULTIPLY',n.ramp(mid,pat,pat+.16),.85),col,patina)
    ew=n.ramp(n.math('MULTIPLY',e,n.math('ADD',.4,n.math('MULTIPLY',fine,1.2))),.03,.16)
    m=met; r=n.math('ADD',rough-.12,n.math('MULTIPLY',n.math('ADD',scr,fine),.12))
    if paint:
        chip=n.math('MAXIMUM',n.ramp(n.math('ADD',n.math('MULTIPLY',e,1.3),n.math('ADD',n.math('MULTIPLY',mid,.6),n.math('MULTIPLY',fine,.4))),chips,chips+.03),0)
        steel=n.mix(n.ramp(fine,.42,.6),(.33,.31,.29),(.16,.07,.03))
        col=n.mix(chip,col,steel); m=n.math('MULTIPLY',chip,.8); r=n.math('ADD',r,n.math('MULTIPLY',chip,.1))
    else: col=n.mix(ew,col,wear)
    if rust: col=n.mix(n.ramp(n.math('ADD',mid,n.math('MULTIPLY',fine,.25)),.78-rust*.25,.86-rust*.2),col,(.20,.065,.02)); 
    d=n.math('MULTIPLY',n.math('SUBTRACT',1,n.ramp(ao,.25,.85)),dirtk); col=n.mix(d,col,dirt); r=n.math('ADD',r,n.math('MULTIPLY',d,.35))
    h=n.math('ADD',n.math('MULTIPLY',scr,.35),n.math('MULTIPLY',mid,.65))
    b=n.n('Bump',{'Strength':bump,'Distance':.008,'Height':h}).outputs[0]
    ins={'Base Color':col,'Metallic':m,'Roughness':r,'Normal':b}
    if coat: ins['Coat Weight']=coat; ins['Coat Roughness']=.18
    p=n.n('BsdfPrincipled',ins); MATS[name]=n.done(p.outputs[0]); return MATS[name]
def wood(name='walnut',a=(.16,.062,.022),b=(.045,.016,.007),along=(0,1,0),rough=.42,seed=0,edgecol=(.42,.22,.10),light=1):
    if name in MATS: return MATS[name]
    n=N(name); al=V(along).normalized(); q=al.rotation_difference(Y)
    c=n.n('Mapping',{'Vector':n.co(),'Rotation':q.to_euler(),'Location':(seed,seed*2.,seed*.7)}).outputs[0]
    c2=n.n('Mapping',{'Vector':c,'Scale':(9,1.1,9)}).outputs[0]; c3=n.n('Mapping',{'Vector':c,'Scale':(85,5,85)}).outputs[0]
    ring=n.noise(1.6,3,c2,.55,1.6); ringw=n.math('FRACT',n.math('MULTIPLY',ring,7)); pores=n.noise(1,3,c3,.6)
    col=n.mix(n.ramp(ringw,.1,.95),a,b); col=n.mix(n.math('MULTIPLY',n.ramp(pores,.56,.7),.6),col,tuple(x*.35 for x in b))
    e=n.edge(.02); fine=n.noise(20,3); ew=n.ramp(n.math('MULTIPLY',e,n.math('ADD',.35,fine)),.03,.2); col=n.mix(n.math('MULTIPLY',ew,.75),col,edgecol)
    ao=n.ao(.09); col=n.mix(n.math('SUBTRACT',1,n.ramp(ao,.2,.8)),col,(.012,.007,.004))
    r=n.math('ADD',rough-.1,n.math('MULTIPLY',n.math('ADD',pores,fine),.16)); bp=n.n('Bump',{'Strength':.35,'Distance':.006,'Height':n.math('SUBTRACT',1,pores)}).outputs[0]
    p=n.n('BsdfPrincipled',{'Base Color':col,'Roughness':r,'Normal':bp,'Coat Weight':.25,'Coat Roughness':.3}); MATS[name]=n.done(p.outputs[0]); return MATS[name]
def plain(name,c,rough=.6,met=0,bump=0,scale=60,var=.3):
    if name in MATS: return MATS[name]
    n=N(name); f=n.noise(scale,4); col=n.mix(f,tuple(x*(1-var) for x in c),tuple(min(1,x*(1+var)) for x in c)); ao=n.ao(.07); col=n.mix(n.math('SUBTRACT',1,n.ramp(ao,.2,.8)),col,tuple(x*.25 for x in c))
    ins={'Base Color':col,'Roughness':rough,'Metallic':met}
    if bump: ins['Normal']=n.n('Bump',{'Strength':bump,'Distance':.01,'Height':f}).outputs[0]
    MATS[name]=n.done(n.n('BsdfPrincipled',ins).outputs[0]); return MATS[name]
def glow(name,c,s):
    if name in MATS: return MATS[name]
    n=N(name); MATS[name]=n.done(n.n('Emission',{'Color':c,'Strength':s}).outputs[0]); return MATS[name]
def softglow(name,c,s,power=1.5,core=None,add=False):
    """bright where it faces the eye, nothing at its rim: flames, halos."""
    if name in MATS: return MATS[name]
    n=N(name); f=n.n('LayerWeight',{'Blend':.5}).outputs['Facing']; k=n.math('POWER',n.math('SUBTRACT',1,f),power)
    col=n.mix(k,c,core or c); em=n.n('Emission',{'Color':col,'Strength':s}).outputs[0]; tr=n.n('BsdfTransparent').outputs[0]
    if add: MATS[name]=n.done(n.n('AddShader',{0:tr,1:n.n('Emission',{'Color':col,'Strength':n.math('MULTIPLY',k,s)}).outputs[0]}).outputs[0]); return MATS[name]
    MATS[name]=n.done(n.n('MixShader',{0:k,1:tr,2:em}).outputs[0]); return MATS[name]
def glass(name='glass',tint=(.95,.97,.95),dirt=.12,dirtcol=(.35,.27,.16),refl=1.0,wavy=.05,glowc=None,glows=0):
    if name in MATS: return MATS[name]
    n=N(name); f=n.n('Fresnel',{'IOR':1.5}).outputs[0]; nz=n.noise(9,5); w=n.noise(5,2)
    bp=n.n('Bump',{'Strength':wavy,'Distance':.05,'Height':w}).outputs[0]
    gl=n.n('BsdfGlossy',{'Color':(1,1,1),'Roughness':.06,'Normal':bp}).outputs[0]; tr=n.n('BsdfTransparent',{'Color':tint}).outputs[0]
    a=n.n('MixShader',{0:n.math('MULTIPLY',f,refl,True),1:tr,2:gl}).outputs[0]
    ao=n.ao(.1); dk=n.math('ADD',n.math('MULTIPLY',n.ramp(nz,.45,.8),dirt),n.math('MULTIPLY',n.math('SUBTRACT',1,n.ramp(ao,.3,1)),dirt*1.5),True)
    di=n.n('BsdfTranslucent',{'Color':dirtcol}).outputs[0]; d2=n.n('BsdfDiffuse',{'Color':dirtcol}).outputs[0]; dd=n.n('MixShader',{0:.4,1:di,2:d2}).outputs[0]
    o=n.n('MixShader',{0:dk,1:a,2:dd}).outputs[0]
    if glows: o=n.n('AddShader',{0:o,1:n.n('Emission',{'Color':glowc,'Strength':glows}).outputs[0]}).outputs[0]
    MATS[name]=n.done(o); return MATS[name]
def picture(name,path,strength=1.0,alpha=False,uvname=None,emis=True):
    if name in MATS: return MATS[name]
    n=N(name); im=n.n('TexImage',{'Vector':n.n('UVMap').outputs[0]}); im.image=bpy.data.images.load(path); im.extension='CLIP' if alpha else 'EXTEND'
    if emis: e=n.n('Emission',{'Color':im.outputs[0],'Strength':strength}).outputs[0]
    else: e=n.n('BsdfPrincipled',{'Base Color':im.outputs[0],'Roughness':.6}).outputs[0]
    if alpha: e=n.n('MixShader',{0:im.outputs[1],1:n.n('BsdfTransparent').outputs[0],2:e}).outputs[0]
    MATS[name]=n.done(e); return MATS[name]
# ------------------------------------------------------------------ shapes
ALL=[]
def obj(bm,mat,name='o',sharp=38,smooth=True):
    me=bpy.data.meshes.new(name); bmesh.ops.recalc_face_normals(bm,faces=bm.faces); bm.to_mesh(me); bm.free()
    if smooth: me.shade_smooth(); me.set_sharp_from_angle(angle=math.radians(sharp))
    o=bpy.data.objects.new(name,me); sc.collection.objects.link(o)
    if mat: me.materials.append(mat)
    ALL.append(o); return o
def frame(axis,up=None):
    a=V(axis).normalized(); u=V(up) if up else (Z if abs(a.z)<.9 else Y); u=(u-a*u.dot(a)).normalized(); return a,u.cross(a).normalized(),u   # along, side, up
def corner(P,r,n=3,closed=False):
    """round the corners of a line of (a,b)."""
    P=[V(p) for p in P]; O=[]; N_=len(P)
    for i,p in enumerate(P):
        if not closed and i in (0,N_-1): O.append(p); continue
        a,b=P[i-1]-p,P[(i+1)%N_]-p; rr=r[i] if isinstance(r,(list,tuple)) else r; d=min(rr,a.length*.45,b.length*.45)
        if d<1e-5: O.append(p); continue
        s,e=p+a.normalized()*d,p+b.normalized()*d
        for k in range(n+1): t=k/n; O.append(s*(1-t)**2+p*2*t*(1-t)+e*t*t)
    return O
def lathe(prof,at,axis,mat,seg=32,r=.006,sharp=38,up=None,closed=False,name='lathe',squash=None):
    P=corner(prof,r,2,closed) if r else [V(p) for p in prof]; a,s,u=frame(axis,up); at=V(at); bm=bmesh.new(); R=[]
    sx,sy=squash or (1,1)
    for h,q in P:
        if q<1e-5: R.append([bm.verts.new(at+a*h)]); continue
        R.append([bm.verts.new(at+a*h+(s*math.cos(t)*sx+u*math.sin(t)*sy)*q) for t in [2*math.pi*k/seg for k in range(seg)]])
    pairs=list(zip(R,R[1:]))+([(R[-1],R[0])] if closed else [])
    for A,B in pairs:
        for k in range(seg):
            j=(k+1)%seg
            if len(A)==1 and len(B)==1: break
            f=[A[0],B[j],B[k]] if len(A)==1 else [A[k],A[j],B[0]] if len(B)==1 else [A[k],A[j],B[j],B[k]]
            try: bm.faces.new(f)
            except ValueError: pass
    if not closed:
        for q in (R[0],R[-1]):
            if len(q)>2: bm.faces.new(q)
    return obj(bm,mat,name,sharp)
def ring(at,axis,R,r,mat,seg=36,n=10,**k):
    return lathe([(r*math.cos(t),R+r*math.sin(t)) for t in [2*math.pi*i/n for i in range(n)]],at,axis,mat,seg,0,60,closed=True,**k)
def cyl(p,q,r,mat,seg=20,bev=.006,r2=None):
    p,q=V(p),V(q); return lathe([(0,0),(0,r),((q-p).length,r if r2 is None else r2),((q-p).length,0)],p,q-p,mat,seg,bev)
def ball(at,r,mat,seg=16,scale=(1,1,1)):
    bm=bmesh.new(); bmesh.ops.create_uvsphere(bm,u_segments=seg,v_segments=max(8,seg//2),radius=r); bmesh.ops.transform(bm,matrix=Matrix.Translation(at)@Matrix.Diagonal((*scale,1)),verts=bm.verts); return obj(bm,mat,'ball',60)
def bevel(bm,w,seg=2,ang=30):
    if w<=0: return
    es=[e for e in bm.edges if len(e.link_faces)==2 and e.calc_face_angle(0)>math.radians(ang)]
    bmesh.ops.bevel(bm,geom=es,offset=w,segments=seg,profile=.5,affect='EDGES',clamp_overlap=True)
def box(lo,hi,mat,bev=.012,M=None,seg=2):
    lo,hi=V(lo),V(hi); bm=bmesh.new(); bmesh.ops.create_cube(bm,size=1); d=hi-lo; bmesh.ops.transform(bm,matrix=Matrix.Translation((lo+hi)/2)@Matrix.Diagonal((abs(d.x),abs(d.y),abs(d.z),1)),verts=bm.verts); bevel(bm,bev,seg)
    if M: bmesh.ops.transform(bm,matrix=M,verts=bm.verts)
    return obj(bm,mat,'box',30)
def prism(P,mat,lo,hi,plane='x',r=.02,bev=.012,M=None,n=3,seg=2,place=None):
    """outline P in (y,z) for plane x, (x,z) for y, (x,y) for z, pushed from lo to hi."""
    L=corner(P,r,n,True) if r else [V(p) for p in P]
    f=place or {'x':lambda a,b,h:V((h,a,b)),'y':lambda a,b,h:V((a,h,b)),'z':lambda a,b,h:V((a,b,h))}[plane]; bm=bmesh.new()
    A=[bm.verts.new(f(*p,lo)) for p in L]; B=[bm.verts.new(f(*p,hi)) for p in L]; bm.faces.new(A); bm.faces.new(B[::-1])
    for i in range(len(L)): j=(i+1)%len(L); bm.faces.new([A[i],B[i],B[j],A[j]])
    bmesh.ops.recalc_face_normals(bm,faces=bm.faces); bevel(bm,bev,seg,40)
    if M: bmesh.ops.transform(bm,matrix=M,verts=bm.verts)
    return obj(bm,mat,'prism',32)
def smooth_line(P,n=8):
    P=[V(p) for p in P]; O=[]
    for i in range(len(P)-1):
        a=P[i-1] if i else P[0]*2-P[1]; b,c=P[i],P[i+1]; d=P[i+2] if i+2<len(P) else P[-1]*2-P[-2]
        for k in range(n): t=k/n; O.append(.5*((2*b)+(c-a)*t+(2*a-5*b+4*c-d)*t*t+(3*b-a-3*c+d)*t**3))
    return O+[P[-1]]
def tube(P,r,mat,seg=10,n=8,smooth=True,flat=None,cap=True,rs=None,up=None):
    """round bar along points; flat=(w,h) an oval or band; rs: radius factor along it."""
    L=smooth_line(P,n) if smooth else [V(p) for p in P]; bm=bmesh.new(); T=[(L[min(i+1,len(L)-1)]-L[max(i-1,0)]).normalized() for i in range(len(L))]
    u=V(up) if up else (Z if abs(T[0].z)<.9 else X); u=(u-T[0]*u.dot(T[0])).normalized(); R=[]
    for i,p in enumerate(L):
        if i: u=(T[i-1].rotation_difference(T[i])@u); u=(u-T[i]*u.dot(T[i])).normalized()
        s=T[i].cross(u); k=rs(i/(len(L)-1)) if rs else 1; w,h=(flat or (r,r))
        R.append([bm.verts.new(p+(s*math.cos(t)*w+u*math.sin(t)*h)*k) for t in [2*math.pi*(j+.5)/seg for j in range(seg)]])
    for A,B in zip(R,R[1:]):
        for j in range(seg): q=(j+1)%seg; bm.faces.new([A[j],A[q],B[q],B[j]])
    if cap: bm.faces.new(R[0]); bm.faces.new(R[-1])
    return obj(bm,mat,'tube',50)
def coil(at,axis,R,r,pitch,turns,mat,seg=8,per=18,R2=None):
    a,s,u=frame(axis); at=V(at); n=int(turns*per); return tube([at+a*(pitch*i/per)+(s*math.cos(2*math.pi*i/per)+u*math.sin(2*math.pi*i/per))*(R+((R2 or R)-R)*i/n) for i in range(n+1)],r,mat,seg,smooth=False)
def screw(at,look,r,mat,ang=30,h=None,slot=True):
    a,s,u=frame(look); h=h or r*.45; at=V(at); lathe([(-r*.2,0),(-r*.2,r),(h*.6,r),(h,r*.72),(h,0)],at,a,mat,16,r*.12)
    if slot: t=math.radians(ang); d=s*math.cos(t)+u*math.sin(t); e=a.cross(d); M=Matrix.Translation(at+a*h)@Matrix((d,e,a)).transposed().to_4x4(); box((-r*.8,-r*.12,-r*.12),(r*.8,r*.12,r*.03),plain('slot',(.012,.01,.008),.8),0,M)
def text(s,at,size,mat,u=(0,1,0),n=(1,0,0),font='oswald',ex=.0015,wrap=None,align='CENTER',space=1.0):
    """letters running along u, standing out of n; wrap=(axis point, axis, radius): bent round a tube that lies along u or across it."""
    c=bpy.data.curves.new('t','FONT'); c.body=s; c.size=size; c.extrude=ex; c.align_x=align; c.align_y='CENTER'; c.space_character=space; c.resolution_u=3
    c.font=bpy.data.fonts.load(ROOT+f'/fonts/{font}.ttf',check_existing=True); o=bpy.data.objects.new('t',c); sc.collection.objects.link(o)
    me=bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get())); bpy.data.objects.remove(o)
    U,W=V(u).normalized(),V(n).normalized(); T=W.cross(U); M=Matrix((U,T,W)).transposed()
    for v in me.vertices: v.co=V(at)+M@v.co
    if wrap:
        c0,ax,R=V(wrap[0]),V(wrap[1]).normalized(),wrap[2]
        for v in me.vertices:
            d=v.co-c0; al=d.dot(ax); rest=d-ax*al; h=rest.dot(W); t=rest-W*h; tl=t.dot(ax.cross(W)); an=tl/R; q=ax.cross(W); v.co=c0+ax*al+(W*math.cos(an)+q*math.sin(an))*h
    me.materials.clear(); me.materials.append(mat); o=bpy.data.objects.new('text',me); sc.collection.objects.link(o); ALL.append(o); return o
def quad(P,mat,uv=((0,0),(1,0),(1,1),(0,1)),name='quad',keep=True):
    me=bpy.data.meshes.new(name); me.from_pydata([V(p) for p in P],[],[tuple(range(len(P)))]); l=me.uv_layers.new(name='UVMap')
    for i,q in enumerate(uv): l.data[i].uv=q
    me.materials.append(mat); o=bpy.data.objects.new(name,me); sc.collection.objects.link(o)
    if keep: ALL.append(o)
    return o
def tris(): return sum(sum(len(p.vertices)-2 for p in o.data.polygons) for o in ALL if o.type=='MESH')
# ------------------------------------------------------------------ light, set, picture
def lamp(kind,at,e,col,size=.5,to=None,spot=60,blend=.5):
    l=bpy.data.lights.new('L',kind); l.energy=e; l.color=col
    if kind=='AREA': l.size=size
    elif kind=='SPOT': l.shadow_soft_size=size; l.spot_size=math.radians(spot); l.spot_blend=blend
    elif kind=='POINT': l.shadow_soft_size=size
    o=bpy.data.objects.new('L',l); o.location=at; sc.collection.objects.link(o)
    if to is not None: o.rotation_euler=(V(to)-V(at)).to_track_quat('-Z','Y').to_euler()
    return o
def world(c,s=1):
    w=bpy.data.worlds.new('W'); sc.world=w; w.use_nodes=True; b=w.node_tree.nodes['Background']; b.inputs[0].default_value=(*c,1); b.inputs[1].default_value=s
def ground(z,wet=.5,fade=None):
    n=N('ground'); c=n.co(); a=n.noise(1.1,7,c,.65,.4); f=n.noise(70,4,c); col=n.mix(f,(.013,.010,.008),(.050,.037,.028)); w=n.ramp(a,.35,.75)
    r=n.math('SUBTRACT',.72,n.math('MULTIPLY',w,wet)); b=n.n('Bump',{'Strength':.35,'Distance':.02,'Height':f}).outputs[0]
    sh=n.n('BsdfPrincipled',{'Base Color':col,'Roughness':r,'Normal':b}).outputs[0]
    if fade: d=n.n('CameraData').outputs['View Distance']; sh=n.n('MixShader',{0:n.ramp(d,*fade),1:sh,2:n.n('BsdfTransparent').outputs[0]}).outputs[0]
    return quad([(-60,-60,z),(60,-60,z),(60,60,z),(-60,60,z)],n.done(sh),keep=False)
def camera(at,to,lens=60,fstop=None,focus=None,fov=None,roll=0):
    c=bpy.data.cameras.new('C'); c.clip_start=.01; o=bpy.data.objects.new('C',c); o.location=at; q=(V(to)-V(at)).to_track_quat('-Z','Y'); o.rotation_mode='QUATERNION'; o.rotation_quaternion=q@Quaternion((0,0,1),math.radians(roll))
    if fov: c.sensor_fit='VERTICAL'; c.angle_y=math.radians(fov)
    else: c.lens=lens
    if fstop: c.dof.use_dof=True; c.dof.aperture_fstop=fstop; c.dof.focus_distance=(V(focus if focus is not None else to)-V(at)).length
    sc.collection.objects.link(o); sc.camera=o; return o
def fit(objs,cam,margin=.06,iters=6,shift=(0,0)):
    """move the camera sideways and back until the thing fills the picture."""
    from bpy_extras.object_utils import world_to_camera_view as w2c
    P=[o.matrix_world@V(c) for o in objs for c in ([v.co for v in o.data.vertices][::7] or [])]
    for _ in range(iters):
        bpy.context.view_layer.update(); q=np.array([w2c(bpy.context.scene,cam,p) for p in P]); lo,hi=q.min(0),q.max(0); d=q[:,2].mean(); w=max((hi[0]-lo[0]),(hi[1]-lo[1])); k=w/(1-2*margin)
        R=cam.matrix_world.to_3x3(); asp=sc.render.resolution_x/sc.render.resolution_y; W=2*d*math.tan(cam.data.angle_x/2)
        cam.location+=R@V((((lo[0]+hi[0])/2-.5+shift[0])*W,((lo[1]+hi[1])/2-.5+shift[1])*W/asp,(k-1)*d))
    return cam
def bokeh(cam,seed=1,n=22,dist=26,cols=((1,.50,.16),(1,.66,.34),(1,.30,.09),(.45,.58,1)),s=2.2,v0=.55,v1=.9,size=.045):
    """far lamps of the town, out of focus: places in the picture, v from below to above."""
    random.seed(seed); bpy.context.view_layer.update(); R=cam.matrix_world.to_3x3(); tx=math.tan(cam.data.angle_x/2); ty=tx*sc.render.resolution_y/sc.render.resolution_x
    for i in range(n):
        u=random.random(); v=v0+(v1-v0)*random.random()**2.2; d=dist*random.uniform(.7,1.1); q=cam.matrix_world.translation+R@V(((u*2-1)*tx,(v*2-1)*ty,-1))*d
        ball(q,size*random.uniform(.6,1.2),glow(f'bk{seed}{i}',random.choice(cols),s*random.uniform(3,14)),10); ALL.pop()
def render(path,size,samples=16,threads=1,bloom=.10,fast=False,gain=1.0,vign=.35,alpha=False):
    sc.render.resolution_x,sc.render.resolution_y=size; sc.render.resolution_percentage=100; sc.cycles.samples=samples; sc.render.threads_mode='FIXED'; sc.render.threads=threads; sc.render.film_transparent=alpha
    tmp=path+'.exr'; sc.render.image_settings.file_format='OPEN_EXR'; sc.render.filepath=tmp; bpy.ops.render.render(write_still=True)
    im=bpy.data.images.load(tmp); w,h=im.size; a=np.empty(w*h*4,np.float32); im.pixels.foreach_get(a); a=a.reshape(h,w,4); bpy.data.images.remove(im); os.remove(tmp)
    rgb=np.nan_to_num(a[...,:3])*gain
    if bloom:
        b=np.clip(rgb-.9,0,14); fy=np.fft.fftfreq(h)[:,None]; fx=np.fft.rfftfreq(w)[None]; acc=0
        for s,k in ((w/240,.35),(w/70,.35),(w/18,.30)): g=np.exp(-2*(math.pi*s)**2*(fx**2+fy**2)); acc=acc+k*np.stack([np.fft.irfft2(np.fft.rfft2(b[...,c])*g,(h,w)) for c in range(3)],-1)
        rgb=rgb+np.clip(acc,0,None)*bloom*6
    if vign: yy,xx=np.mgrid[0:h,0:w]; d=((xx/w-.5)**2+(yy/h-.5)**2)*2; rgb=rgb*(1-vign*d)[...,None]
    a[...,:3]=rgb; im=bpy.data.images.new('r',w,h,alpha=True,float_buffer=True); im.pixels.foreach_set(a.ravel().astype(np.float32)); sc.render.image_settings.file_format='PNG'; sc.render.image_settings.color_mode='RGBA' if alpha else 'RGB'; im.save_render(path,scene=bpy.context.scene); bpy.data.images.remove(im); print('drawn',path,tris(),'triangles',flush=True)
def silhouette(path,size=(360,240)):
    """the thing in black."""
    m=glow('black',(0,0,0),0); keep=[]; w=sc.world; hid=[o for o in sc.objects if o.type in('LIGHT',) or (o.type=='MESH' and o not in ALL)]
    for o in hid: o.hide_render=True
    vl=bpy.context.view_layer; vl.material_override=m; world((.9,.85,.75),1); render(path,size,2,1,0,vign=0); vl.material_override=None; sc.world=w
    for o in hid: o.hide_render=False
def limb(hand,back,mat,sleeve,w=.36,L=2.4,up=None,roll=0):
    """a blocky arm: a fist where the hand is, a sleeve running back."""
    h=V(hand); d=(V(back)-h).normalized(); x=d.cross(Z if up is None else V(up)).normalized(); z=x.cross(d); M=Matrix.Translation(h)@Matrix((x,d,z)).transposed().to_4x4()
    box((-w/2,-w*.55,-w/2),(w/2,w*.5,w/2),mat,.05,M,3); box((-w*.56,w*.42,-w*.56),(w*.56,w*.42+.16,w*.56),plain('cuff',(.05,.045,.04),.9,0,.3),.03,M); box((-w*.53,w*.5,-w*.53),(w*.53,L,w*.53),sleeve,.05,M,3)
def args():
    a=dict(q.split('=',1) for q in sys.argv[1:] if '=' in q); return a
