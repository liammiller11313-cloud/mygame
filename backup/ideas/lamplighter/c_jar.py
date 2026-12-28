from common import *
GL=(1,.80,.16)
def fly(p,r=.012,k=1.0,trail=None,body=True):
    p=V(p); ball(p,r,glow(f'fly{k:.1f}',(1,.66,.09),15*k),8,(1,1.5,1)); h=ball(p,r*4.2,softglow(f'halo{k:.1f}',GL,.8*k,4.5,add=True),16); h.visible_shadow=False
    if body: ball(p+V((0,-r*1.7,r*.5)),r*.8,plain('bug',(.02,.012,.008),.4),8,(1,1.6,.8))
    if trail: q=[p+V(t) for t in trail]; tube([p]+q,r*.42,softglow('trail',GL,.9,1.4,add=True),6,6,rs=lambda t:max(.05,1-t)).visible_shadow=False
def horn(P,mo,mi,y0,z0,n=9):
    """a phonograph's flower horn: P (y, r), petals grow toward the mouth."""
    bm=bmesh.new(); S=72; L=smooth_line([(0,a,b) for a,b in P],7); lay=[]
    y1=P[-1][0]
    for q in L:
        t=max(0,(q.y-P[1][0])/(y1-P[1][0])); row=[]
        for i in range(S):
            a=2*math.pi*i/S; c=abs(math.sin(a*n/2)); r=q.z*(1-.12*t**2*(1-c**.55)); y=q.y+.05*t**3*c**.6; row.append(bm.verts.new((r*math.sin(a),y0+y,z0+r*math.cos(a))))
        lay.append(row)
    for A,B in zip(lay,lay[1:]):
        for i in range(S): bm.faces.new([A[i],A[(i+1)%S],B[(i+1)%S],B[i]])
    o=obj(bm,None,'horn',180); o.data.materials.append(mo); o.data.materials.append(mi); s=o.modifiers.new('s','SOLIDIFY'); s.thickness=.007; s.offset=1; s.material_offset=1; s.material_offset_rim=1
    # what the solidify makes on the other side is brass; which side is which: look at the picture
    rim=[lay[-1]] and [V((v[0],v[1],v[2])) for v in [(L[-1].z*(1-.12*(1-abs(math.sin(a*n/2))**.55))*math.sin(a),y0+y1+.05*abs(math.sin(a*n/2))**.6,z0+L[-1].z*(1-.12*(1-abs(math.sin(a*n/2))**.55))*math.cos(a)) for a in [2*math.pi*i/S for i in range(S+1)]]]
    tube(rim,.0085,mi,6,smooth=False,cap=False); return o
def build(swarm=True,seed=4):
    m=mats(); m['leather']=plain('leatherd',(.075,.028,.014),.5,0,.6,40); B,D,S,I,C=m['brass'],m['brassd'],m['steel'],m['iron'],m['copper']; W=wood('maple',(.20,.088,.032),(.085,.034,.013),(0,1,0),.44,2,(.50,.31,.16))
    tin=metal('tin',(.40,.40,.39),.38,(.20,.10,.05),.55,(.75,.74,.7),seed=12,rust=.55); red=metal('oxblood',(.17,.020,.014),.34,(.09,.012,.01),.55,paint=True,chips=.665,seed=6,coat=.4,bump=.35)
    jy,jr=.12,.205
    # stock
    P=[(-.13,.02),(-.13,.20),(-.24,.235),(-.42,.20),(-.60,.235),(-1.16,.175),(-1.20,-.20),(-1.10,-.235),(-.70,-.09),(-.45,-.05),(-.40,-.17),(-.47,-.36),(-.375,-.41),(-.255,-.36),(-.20,-.12),(-.17,-.02)]
    prism(P,W,-.070,.070,'x',[.01,.02,.08,.10,.12,.03,.05,.05,.2,.10,.06,.05,.05,.06,.08,.04],.034,n=4,seg=3)
    prism([(-1.03,.205),(-1.17,.185),(-1.215,-.205),(-1.11,-.245),(-.99,-.20)],m['leather'],-.079,.079,'x',.03,.030,n=3,seg=3)
    for z in (-.12,-.02,.08): tube([(.080,-1.035+.0*z,z),(.083,-.985,z+.03),(.080,-.94,z+.0)],.006,m['tape'],6,4)
    tube([(.074,-.94,-.15),(.076,-.945,0),(.074,-.955,.13)],.004,m['ink'],5,4)
    # a tray of iron the jar stands on, straps that hold it
    lathe([(0,0),(0,.235),(.022,.235),(.030,.225),(.030,.212),(.012,.208),(.012,0)],(0,jy,-.155),Z,I,40,.004); 
    prism([(-.16,-.02),(-.16,.17),(-.10,.17),(-.082,.02),(-.07,-.13),(.32,-.13),(.36,-.05),(.36,.10),(.42,.12),(.42,-.17),(-.09,-.175)],I,-.045,.045,'x',.02,.008)
    for z in (.02,.27): ring((0,jy,z),Z,jr+.006,.006,S,48,8); lathe([(-.016,jr+.003),(-.016,jr+.009),(.016,jr+.009),(.016,jr+.003)],(0,jy,z),Z,S,48,.001,closed=True); box((jr-.008,jy-.028,z-.024),(jr+.030,jy+.028,z+.024),S,.006); screw((jr+.030,jy,z),X,.015,B,z*300)
    for z in (.02,.27): cyl((0,jy-jr-.09,z*.5+.06),(0,jy-jr+.004,z),.014,S,10)
    # trigger
    tube([(0,-.12,-.0),(0,-.10,-.13),(0,-.17,-.20),(0,-.25,-.19)],.012,D,8,6,flat=(.028,.010)); tube([(0,-.17,.0),(0,-.155,-.07),(0,-.185,-.135)],.012,S,8,5,flat=(.018,.012))
    # the jar
    g=glass('jarglass',(.93,.99,.93),.10,(.42,.45,.22),1.0,.25)
    lathe([(0,0),(0,.165),(.02,.192),(.05,jr),(.40,jr),(.47,.196),(.52,.160),(.545,.150),(.60,.150)],(0,jy,-.135),Z,g,56,.03,75)
    lathe([(0,0),(0,.150),(.018,.180),(.018,0)],(0,jy,-.118),Z,g,40,.01,75)
    for z in (.425,.445): ring((0,jy,z-.0),Z,.153,.006,g,40,6)
    k0=glass('emb',(.85,.95,.85),.35,(.55,.62,.35),1.6,.2); text('SUMMER',(jr+.0005,jy,.150),.125,k0,font='oswald',ex=.005,wrap=((0,jy,0),(0,0,1),jr+.001))
    # paper label round the jar's front half
    a0=[math.radians(q) for q in range(18,96,6)]
    # lid with holes
    lathe([(0,.150),(0,.170),(.07,.170),(.082,.160),(.086,.120),(.080,.112),(.080,0)],(0,jy,.440),Z,tin,48,.006)
    for i in range(44): t=2*math.pi*i/44; box((-.003,-.004,-.026),(.003,.004,.026),tin,.001,Matrix.Translation((.1715*math.cos(t),jy+.1715*math.sin(t),.475))@Matrix.Rotation(t+math.pi/2,4,'Z'))
    hole=glow('holes',GL,5); random.seed(3)
    for i in range(16): t=2*math.pi*i/16+random.uniform(-.08,.08); r=.098 if i%2 else .080; ball((r*math.cos(t),jy+r*math.sin(t),.5205),.0062,hole,8,(1,1,.2))
    # wire bail with a wooden roll
    tube([(.172,jy,.46),(.200,jy,.49),(.215,jy-.10,.60),(.150,jy-.20,.70),(.05,jy-.235,.725),(-.05,jy-.235,.725),(-.150,jy-.20,.70),(-.215,jy-.10,.60),(-.200,jy,.49),(-.172,jy,.46)],.0065,S,8,7); cyl((-.065,jy-.235,.726),(.065,jy-.235,.726),.021,W,14,.006)
    for q in (-1,1): ball((q*.176,jy,.462),.014,S,10)
    # copper neck
    lathe([(0,.062),(0,.075),(.03,.070),(.04,.052)],(0,jy,.518),Z,B,28,.004); 
    hy,hz=.60,.235
    tube([(0,jy,.53),(0,jy,.64),(0,jy+.055,.735),(0,jy+.17,.765),(0,jy+.285,.715),(0,jy+.335,.60),(0,jy+.335,.42),(0,jy+.365,.30),(0,jy+.45,hz),(0,hy+.02,hz)],.043,C,18,8)
    for p,a in (((0,jy,.60),Z),((0,jy+.335,.50),Z),((0,hy-.045,hz),Y)): lathe([(-.018,.043),(-.018,.055),(-.010,.058),(.010,.058),(.018,.055),(.018,.043)],p,a,B,24,.003,closed=True)
    # the horn
    horn([(0,.046),(.14,.056),(.34,.085),(.54,.145),(.70,.235),(.80,.335),(.835,.385)],red,B,hy,hz)
    lathe([(0,.046),(0,.066),(.03,.070),(.06,.056),(.06,.046)],(0,hy-.01,hz),Y,B,28,.004)
    tube([(0,hy+.06,hz-.035),(0,hy+.03,.05),(0,.40,-.03)],.013,I,8,6)
    # the bellows, for the left hand
    by0,by1=.42,1.0
    def lerp(t,f): return V((0,by0+(by1-by0)*t,0)),f
    top=[(-.055,by0),(.055,by0),(.105,by0+.20),(.120,by0+.42),(.080,by1),(-.080,by1),(-.120,by0+.42),(-.105,by0+.20)]
    def plate(z0,z1,h): 
        f=lambda a,b,q:V((a,b,z0+(z1-z0)*(b-by0)/(by1-by0)+q)); return prism(top,W,-h/2,h/2,'z',.03,.007,place=f)
    plate(-.055,.035,.026); plate(-.115,-.235,.030)
    for i in range(5):
        t=(i+.5)/5; a0,a1=-.068+t*(-.034),.022+t*(-.242); 
        L=corner(top,.03,3,True); rows=[]
        bm=bmesh.new()
        for dz,sc_ in ((-.5,.90),(0,1.06),(.5,.90)):
            row=[]
            for (x,y) in L: 
                u=(y-by0)/(by1-by0); th=((a0+(a1-a0)*u)); h=(.034+.21*u)/5*1.0
                row.append(bm.verts.new((x*sc_,by0+(y-by0)*(.97+.03*sc_)+ (0.012 if sc_>1 and u>.9 else 0),th+dz*h)))
            rows.append(row)
        for A,Bq in zip(rows,rows[1:]):
            for j in range(len(L)): bm.faces.new([A[j],A[(j+1)%len(L)],Bq[(j+1)%len(L)],Bq[j]])
        obj(bm,m['leather'],'fold',20)
    for x,y in ((-.05,by0+.08),(.05,by0+.08),(-.07,by0+.40),(.07,by0+.40)): lathe([(0,0),(0,.010),(.005,.007),(.006,0)],(x,y,-.115+(-.12)*(y-by0)/(by1-by0)-.014),(0,0,-1),B,10,.001)
    lathe([(0,0),(0,.035),(.03,.030),(.05,.040),(.07,.034),(.075,0)],(0,by1-.005,-.225),Y,W,18,.01)
    # inside: a twig, grass, and them
    bark=plain('bark',(.13,.075,.04),.9,0,.6,40); tube([(-.07,jy+.08,-.11),(-.03,jy+.03,.05),(.02,jy-.02,.17),(.06,jy-.05,.33)],.012,bark,8,6,rs=lambda t:1.1-.5*t); tube([(-.005,jy+.0,.11),(-.06,jy-.05,.20),(-.10,jy-.06,.27)],.007,bark,6,5,rs=lambda t:1.1-.6*t); tube([(.03,jy-.03,.21),(.07,jy+.04,.27),(.09,jy+.09,.34)],.006,bark,6,5,rs=lambda t:1.1-.6*t)
    random.seed(9); gr=plain('grass',(.13,.26,.04),.6); leaf=plain('leaf',(.18,.33,.05),.5)
    for i in range(34):
        t=random.uniform(0,6.28); r=random.uniform(.02,.15); b=V((r*math.cos(t),jy+r*math.sin(t),-.115)); h=random.uniform(.06,.17); d=V((math.cos(t+random.uniform(-1,1)),math.sin(t),0))*random.uniform(.0,.035); tube([b,b+Z*h*.6+d*.4,b+Z*h+d],.0042,gr,4,3,rs=lambda t:1.05-t,flat=(.006,.002))
    for p,a in (((.06,jy-.05,.335),.3),((-.10,jy-.06,.275),2.2),((.09,jy+.09,.34),1.2),((-.02,jy+.02,.08),4)): ball(V(p)+V((math.cos(a),math.sin(a),.2))*.03,.032,leaf,10,(1,.6,.18))
    random.seed(seed)
    for i in range(30):
        t=random.uniform(0,6.28); r=.155*math.sqrt(random.random()); fly((r*math.cos(t),jy+r*math.sin(t),random.uniform(-.04,.37)),random.uniform(.007,.012),random.choice((.4,1.0,1.0,1.4)))
    lamp('POINT',(0,jy,.17),7.5,(1,.80,.26),.10); lamp('POINT',(0,hy+.62,hz),3.5,(1,.80,.28),.05)
    for i in range(5): t=random.uniform(0,6.28); r=random.uniform(.02,.10); fly((r*math.cos(t),hy+.50+i*.07,hz+r*math.sin(t)),.010,1.0)
    k=len(ALL)
    if swarm:
        for i in range(20):
            d=.12+i*.055; t=random.uniform(0,6.28); r=(.10+.18*d)*random.uniform(.4,1); s=random.uniform(-1,1); fly((r*math.cos(t),hy+.82+d,hz+r*math.sin(t)+.02),random.uniform(.007,.012),random.choice((1,1.4)),[(.010*s,-.035,-.006*s),(.020*s,-.065,.003*s),(.024*s,-.10,.012*s)])
        lamp('POINT',(0,hy+1.4,hz+.05),5,(1,.80,.26),.1)
    # small stories: hang tag on a string, a strip of cloth
    tube([(.20,jy-.07,.27),(.235,jy-.085,.20),(.232,jy-.09,.14)],.0035,m['tape'],5,5); pt=[(-.062,0),(.062,0),(.062,-.135),(-.062,-.135)]; pr=plain('paper',(.66,.55,.36),.85,0,.2,30,.12); Mt=Matrix.Translation((.236,jy-.09,.15))@Matrix.Rotation(math.radians(-7),4,'X')
    prism(pt,pr,-.0025,.0025,'x',.012,0,Mt); tx=text('DO NOT\nOPEN',(.0033,0,-.075),.036,m['ink'],font='elite',ex=.0003); tx.data.transform(Mt)
    return k
def hero(build,w,s,t,out):
    k=build(); c=stage((4.0,3.6,1.15),(0,.1,.1),-.70); sc.render.resolution_x,sc.render.resolution_y=w,w*2//3; fit(ALL[:k],c,.06,shift=(.045,0)); studio(c,(0,.2,.15),key=170,rim=170,fill=120); bokeh(c,12)
    render(out or f'{ROOT}/pics/c_hero_{w}.png',(w,w*2//3),s,t); q=ALL[k:]; del ALL[k:]
    for o in q: o.hide_render=True
    silhouette(f'{ROOT}/pics/c_black.png')
def fp(build,w,s,t,out):
    build(); arms((.0,-.31,-.17),(-.05,.74,-.22),lback=(-1.0,-.55,-.62)); e=V((-.64,-1.38,.86)); c=camera(e,e+V((.03,1,-.10)),fov=66); g,y=fpworld(e,9)
    zx=e.x-1.1; zed((zx,y-3.2),g,1,5); random.seed(5)
    for i in range(26):
        u=(i/26)**.8; a=V((0,1.9,.27)); b=V((zx,y-3.8,g+1.5)); p=a.lerp(b,u)+V((random.uniform(-1,1),0,random.uniform(-.7,.9)))*(.12+.55*math.sin(u*3)); d=(b-a).normalized(); fly(p,.017+.015*u,1.4,[-d*.25+V((.05,0,.03)),-d*.55,-d*.9+V((-.04,0,.02))],False)
    for i in range(30):                                   # round him: they turn, sit down, glow hot
        ta=i*2.4; r=random.uniform(.55,1.15); p=V((zx+r*math.cos(ta),y-3.5+.55*math.sin(ta)-.35,g+random.uniform(.5,3.0))); q=[V((r*(math.cos(ta+w_)-math.cos(ta)),.4*(math.sin(ta+w_)-math.sin(ta)),-.05*j)) for j,w_ in enumerate((.25,.5,.75))]; fly(p,random.uniform(.018,.034),1.4,q,False)
    lamp('POINT',(zx,y-4.1,g+1.7),70,(1,.80,.26),.3); lamp('POINT',(0,3.5,.4),20,(1,.80,.26),.3)
    render(out or f'{ROOT}/pics/c_fp_{w}.png',(w,w*2//3),s,t)
go(build,dict(hero=hero,fp=fp))
