from common import *
def band(P,w,mat,x=0,n=8,flip=False,rep=6.0,smooth=True,tw=None):
    """a strip of film along points (y,z), w wide across x."""
    L=smooth_line([(p[2] if len(p)>2 else x,p[0],p[1]) for p in P],n) if smooth else [V((x,*p)) for p in P]
    me=bpy.data.meshes.new('film'); vs=[]; s=[0]
    for i,p in enumerate(L):
        if i: s.append(s[-1]+(p-L[i-1]).length)
        vs+=[p-X*w/2,p+X*w/2]
    fs=[(2*i,2*i+1,2*i+3,2*i+2) for i in range(len(L)-1)]; me.from_pydata(vs,[],fs); u=me.uv_layers.new(name='UVMap')
    for k in range(len(fs)): 
        for j,(a,b) in enumerate(((s[k],0),(s[k],1),(s[k+1],1),(s[k+1],0))): u.data[4*k+j].uv=(a/(w*W_H),b)
    me.materials.append(mat); me.shade_smooth(); o=bpy.data.objects.new('film',me); sc.collection.objects.link(o); ALL.append(o); return o
W_H=8*112/200
def filmmat(name,emit):
    n=N(name); im=n.n('TexImage',{'Vector':n.n('UVMap').outputs[0]}); im.image=bpy.data.images.load(ROOT+'/pics/tex_strip.png',check_existing=True); im.extension='REPEAT'
    p=n.n('BsdfPrincipled',{'Base Color':im.outputs[0],'Roughness':.18,'Emission Color':im.outputs[0],'Emission Strength':emit}); return n.done(p.outputs[0])
def reel(c,R,roll,m,turn=0,w=.105):
    c=V(c); st=metal('reelsteel',(.235,.225,.21),.36,(.10,.065,.04),.50,(.62,.59,.54),seed=21,rust=.28,bump=.10)
    for q in (-1,1):
        x=c+X*q*w/2; lathe([(-.005,R-.045),(-.005,R-.004),(0,R+.004),(.005,R-.004),(.005,R-.045)],x,X,st,44,.002,closed=True); lathe([(-.005,.03),(-.005,R*.36),(.005,R*.36),(.005,.03)],x,X,st,28,.002,closed=True)
        for i in range(5):
            t=math.radians(72*i+turn); a=V((0,math.cos(t),math.sin(t))); b=V((0,-math.sin(t),math.cos(t))); r0,r1=R*.30,R-.02
            prism([(-.038,r0),(.038,r0),(.026,(r0+r1)/2),(.062,r1),(-.062,r1),(-.026,(r0+r1)/2)],st,-.0045,.0045,'x',.02,.0015,place=lambda p,h_,k,x=x,a=a,b=b:x+b*p+a*h_+X*k)
        lathe([(0,.0),(0,.040),(.012*q,.036),(.016*q,.0)],x+X*.004*q,X,m['black'],20,.003); 
        for i in range(3): t=math.radians(120*i+turn+20); cyl(x+V((0,math.cos(t),math.sin(t)))*.066,x+V((q*.009,math.cos(t)*.066,math.sin(t)*.066)),.010,m['brass'],10,.002)
    film=metal('rolled',(.075,.036,.016),.22,None,.5,(.25,.14,.07),seed=9,met=.2,along=(1,0,0)); lathe([(-w/2+.008,.03),(-w/2+.008,roll),(w/2-.008,roll),(w/2-.008,.03)],c,X,film,44,.004,closed=True)
    for r in np.arange(R*.42,roll-.01,.022): ring(c+X*(w/2-.008),X,r,.0016,m['brassd'],36,4)
def build(spin=0,beam=True):
    m=mats(); en=metal('enamel',(.105,.165,.185),.38,(.07,.11,.12),.52,paint=True,chips=.615,seed=3,coat=.3,bump=.22,edge=.034); B,D,S,W=m['brass'],m['brassd'],m['steel'],m['walnut']; K=metal('blackm',(.018,.018,.02),.42,None,.5,(.35,.33,.3),seed=8)
    az=.25; x0,x1=-.155,.155
    # the body: lamp house behind, the gate in front
    prism([(-.50,.02),(-.50,.47),(-.44,.55),(.02,.55),(.06,.49),(.44,.49),(.47,.45),(.47,.04),(.42,0),(-.46,0)],en,x0,x1,'x',[.04,.05,.05,.03,.02,.03,.03,.04,.03,.04],.022,n=4,seg=3)
    prism([(-.455,.075),(-.455,.445),(-.03,.445),(-.03,.075)],en,x1-.004,x1+.012,'x',.04,.007)            # the door of the lamp house
    hot=glow('hot',(1,.30,.045),3.2)
    for i in range(6):                                                                                         # its louvres, warm inside
        z=.135+i*.046; box((x1+.0115,-.40,z),(x1+.0135,-.13,z+.020),hot,0); box((x1+.008,-.41,z+.012),(x1+.030,-.12,z+.024),en,.004,Matrix.Translation((x1+.01,0,z+.02))@Matrix.Rotation(math.radians(24),4,'Y')@Matrix.Translation((-x1-.01,0,-z-.02)))
    cyl((x1+.012,-.075,.26),(x1+.036,-.075,.26),.018,B); tube([(x1+.036,-.075,.22),(x1+.050,-.075,.26),(x1+.036,-.075,.30)],.008,B,8,5)
    for y,z in ((-.435,.095),(-.435,.425),(-.05,.095),(-.05,.425)): screw((x1+.012,y,z),X,.012,S,y*200+z*90)
    # chimney
    lathe([(0,0),(0,.078),(.05,.078),(.05,.064),(.10,.064),(.10,.098),(.125,.098),(.155,.045),(.155,0)],(0,-.235,.545),Z,K,28,.005)
    for i in range(10): t=math.radians(36*i); p=V((math.cos(t),math.sin(t),0)); box((-.006,-.004,-.016),(.006,.004,.016),hot,0,Matrix.Translation(V((0,-.235,.623))+p*.0635)@Matrix.Rotation(t+math.pi/2,4,'Z'))
    # letters
    text('NORTH 4',(-x1-.0015,-.24,.31),.16,m['cream'],u=(0,-1,0),n=(-1,0,0),ex=.0008); text('DRIVE-IN',(-x1-.0015,-.24,.19),.10,m['cream'],u=(0,-1,0),n=(-1,0,0),ex=.0008)
    text('NORTH 4 DRIVE-IN',(0,.255,.4915),.052,m['cream'],u=(0,1,0),n=Z,ex=.0008)
    # reels on their arms
    cf,cb=V((.06,.44,.85)),V((.06,-.35,.90)); R=.315
    for c,y in ((cf,.33),(cb,-.33 if 0 else -.05)):
        tube([(-.10,y,.42),(-.10,(y*.5+c.y*.5),.64),(-.10,c.y,c.z)],.02,K,8,8,flat=(.013,.036)); cyl((-.115,c.y,c.z),(.135,c.y,c.z),.020,B); lathe([(0,0),(0,.045),(.02,.045),(.02,0)],(-.118,c.y,c.z),X,K,20,.004)
        lathe([(0,.0),(0,.026),(.012,.030),(.034,.024),(.040,0)],(.125,c.y,c.z),X,B,18,.004)
    reel(cf,R,.262,m,spin); reel(cb,R,.150,m,spin*1.7+20)
    # the film: from the front reel through the gate on the right side, back up to the other reel
    fx=x1+.058; fm=filmmat('film',.22); fl=filmmat('filmlit',3.2)
    band([(cf.y+.262,cf.z-.02,.06),(cf.y+.27,.66,.075),(.60,.56,fx),(.50,.515,fx),(.38,.52,fx),(.315,.475,fx),(.27,.41,fx),(.265,.36,fx)],.085,fm,n=9)
    band([(.265,.36),(.265,.15)],.085,fl,fx,2,smooth=False)
    band([(.265,.15,fx),(.26,.09,fx),(.20,.025,fx),(.10,.03,fx),(.055,.10,fx),(.04,.24,fx),(-.005,.42,fx),(-.025,.565,fx-.02),(-.07,.665,.078),(-.13,.77,.06),(cb.y+.148,cb.z-.03,.06)],.085,fm,n=9)
    for y,z,r in ((.315,.445,.036),(.105,.075,.040),(.52,.475,.030)):
        lathe([(0,.0),(0,r+.012),(.008,r+.012),(.012,r-.004),(.092,r-.004),(.096,r+.012),(.104,r+.012),(.108,0)],(x1-.002,y,z),X,B,22,.002); screw((x1+.105,y,z),X,r*.45,S,y*300)
        for i in range(12): t=math.radians(30*i); p=V((x1+.017,y+math.cos(t)*r,z+math.sin(t)*r)); ball(p,.005,S,6); ball(p+X*.072,.005,S,6)
    # the gate: a hinged brass frame, light in its window
    box((x1-.002,.195,.135),(x1+.050,.245,.385),K,.008); box((x1+.004,.285,.135),(x1+.050,.335,.385),D,.008); 
    for z in (.155,.365): box((x1+.0,.19,z-.018),(x1+.108,.34,z+.018),B,.007); screw((x1+.108,.30,z),X,.012,S,z*400)
    lamp('POINT',(fx+.10,.30,.26),1.0,(1,.72,.42),.03)
    # lens
    lathe([(0,0),(0,.135),(.035,.135),(.035,.108),(.12,.108),(.12,.125),(.20,.125),(.20,.108),(.30,.102),(.44,.098),(.44,.118),(.53,.128),(.53,.108),(.47,.095),(.47,0)],(0,.455,az),Y,K,40,.005)
    lathe([(0,.10),(0,.129),(.012,.133),(.055,.133),(.067,.129),(.067,.10)],(0,.560,az),Y,B,40,.003)
    for i in range(30): t=math.radians(12*i); p=V((math.cos(t),0,math.sin(t)))*.133; box((-.004,.574,-.004),(.004,.614,.005),B,.0015,Matrix.Translation(V((0,0,az))+p)@Matrix.Rotation(-t+math.pi/2,4,'Y'))
    ring((0,.985,az),Y,.119,.0075,B,40,8); ring((0,.80,az),Y,.103,.004,B,40,6)
    lathe([(0,.095),(.02,.075),(.030,.04),(.034,0)],(0,.935,az),Y,glow('lens',(1,.80,.50),16),32,0); 
    # grip, guard, front grip, stock
    prism([(-.27,.03),(-.05,.03),(-.07,-.06),(-.155,-.30),(-.285,-.27),(-.235,-.10)],W,-.058,.058,'x',[.01,.01,.05,.05,.05,.05],.03,n=4,seg=3)
    for q in (-1,1): lathe([(0,0),(0,.028),(.004,.028),(.006,0)],(q*.056,-.185,-.14),(q,0,0),B,18,.002)
    tube([(0,.12,.01),(0,.13,-.09),(0,.05,-.135),(0,-.06,-.125),(0,-.10,-.09)],.012,S,8,6,flat=(.026,.009)); tube([(0,.0,.01),(0,.02,-.04),(0,-.005,-.095)],.012,B,8,5,flat=(.016,.011))
    lathe([(0,.05),(.02,.062),(.05,.046),(.12,.060),(.22,.054),(.27,.064),(.30,.05),(.31,0)],(0,.70,.125),(0,.14,-1),W,24,.02); lathe([(-.03,.108),(-.03,.120),(.03,.120),(.03,.108)],(0,.70,az),Y,B,40,.004,closed=True); cyl((0,.70,az-.11),(0,.70,az-.145),.045,B,20)
    for q in (-1,1): tube([(q*.085,-.49,.42),(q*.085,-.70,.41),(q*.075,-.98,.37),(q*.06,-1.05,.30),(q*.06,-1.06,.05),(q*.06,-1.0,-.08),(q*.085,-.72,.05),(q*.085,-.49,.10)],.019,S,10,7)
    prism([(-1.09,.345),(-1.02,.36),(-1.03,-.06),(-1.09,-.09),(-1.125,.12)],m['leather'],-.10,.10,'x',.04,.028,n=4,seg=3)
    # crank on the right, behind; the cut cable; tape with the name of the reel
    cyl((x1+.01,-.24,.045),(x1+.055,-.24,.045),.020,B); tube([(x1+.05,-.24,.045),(x1+.06,-.31,-.02),(x1+.06,-.37,-.075)],.012,S,8,4,flat=(.018,.008)); lathe([(0,.012),(.01,.022),(.05,.027),(.09,.020),(.10,0)],(x1+.06,-.37,-.075),X,W,16,.005)
    tube([(-.05,-.50,.20),(-.05,-.60,.17),(-.06,-.66,.02),(-.05,-.62,-.18),(-.045,-.66,-.36)],.0135,plain('cord',(.16,.10,.05),.9,0,.5,150),8,8); box((-.085,-.70,-.45),(-.005,-.63,-.355),K,.012); 
    for q in (-.065,-.025): box((q-.004,-.678,-.50),(q+.004,-.652,-.44),B,.001)
    box((-.13,-.095+.17,.4885),(.13,-.085+.255,.4915),m['tape'],.001) if 0 else None
    t0=(x1+.0135,-.245,.475); 
    box((x1-.002,-.455,.458),(x1+.0035,-.05,.518),m['tape'],.001); text('REEL 3   WALLY',(x1+.0042,-.25,.488),.047,m['ink'],font='elite',ex=.0005)
    if beam:
        n=N('beam'); d=n.n('SeparateXYZ',{0:n.co()}).outputs[1]; fade=n.math('POWER',n.math('SUBTRACT',1,n.ramp(d,.8,beam if beam is not True else 3.6)),1.6); f=n.math('POWER',n.math('SUBTRACT',1,n.n('LayerWeight',{'Blend':.5}).outputs['Facing']),1.6); q=n.noise(3,3,n.stretch((5,.5,5)))
        k=n.math('MULTIPLY',n.math('MULTIPLY',f,fade),n.math('ADD',.35,q)); e=n.n('Emission',{'Color':(1,.80,.52),'Strength':n.math('MULTIPLY',k,.55)}).outputs[0]; mt=n.done(n.n('AddShader',{0:e,1:n.n('BsdfTransparent').outputs[0]}).outputs[0])
        L=6 if beam is True else beam; lathe([(0,.09),(L,.09+L*.20)],(0,.97,az),Y,mt,48,0).visible_shadow=False; ALL.pop()
def hero(build,w,s,t,out):
    build(); c=stage((4.3,2.9,1.15),(0,0,.3),-.62); sc.render.resolution_x,sc.render.resolution_y=w,w*2//3; fit(ALL,c,.05,shift=(.02,0)); studio(c,(0,.1,.3)); bokeh(c,8)
    lamp('SPOT',(0,1.0,.25),130,(1,.78,.48),.06,(0,3.4,-.75),42,.4)
    render(out or f'{ROOT}/pics/b_hero_{w}.png',(w,w*2//3),s,t); silhouette(f'{ROOT}/pics/b_black.png')
def fp(build,w,s,t,out):
    build(spin=17,beam=9); arms((.0,-.18,-.14),(-.02,.72,-.02),lback=(-.95,-.5,-.55)); e=V((-.74,-1.42,.86)); c=camera(e,e+V((.03,1,-.09)),fov=66); g,y=fpworld(e,9)
    cx,cz,h=e.x-.15,e.z+.72,4.3; quad([(cx-h*.667,y-.24,cz-h/2),(cx+h*.667,y-.24,cz-h/2),(cx+h*.667,y-.24,cz+h/2),(cx-h*.667,y-.24,cz+h/2)],picture('wally',ROOT+'/pics/tex_wally_burn.png',2.0,True),keep=False)
    lamp('AREA',(cx,y-1.2,cz),60,(1,.85,.6),2.5,(cx,y-6,cz-3)); zed((e.x-1.45,y-1.5),g,1,5); lamp('SPOT',(0,1.0,.25),420,(1,.80,.5),.1,(e.x-1.3,y-1.5,g+1.7),24,.6)
    render(out or f'{ROOT}/pics/b_fp_{w}.png',(w,w*2//3),s,t)
go(build,dict(hero=hero,fp=fp))
