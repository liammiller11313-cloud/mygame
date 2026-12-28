from common import *
FAR=.38
def flame(at,h,w,k=1,mat=None):
    ko=f'{k:.2f}'
    p=[(0,0),(.06,.55),(.2,.95),(.36,1.0),(.55,.74),(.75,.38),(.9,.14),(1,0)]
    lathe([(a*h,b*w) for a,b in p],at,Z,softglow('fl_o'+ko,(1,.20,.02),3.2*k,1.0,(1,.42,.08),add=True),20,.004,80); lathe([(a*h*.62,b*w*.55) for a,b in p],V(at)+Z*h*.05,Z,softglow('fl_i'+ko,(1,.42,.09),16*k,1.1,(1,.72,.34),add=True),16,.004,80)
def shot(at=None):
    """one little flame on its way."""
    k=len(ALL); flame((0,0,0),.30,.062,.75); M=Matrix.Translation(at or (0,1.99+FAR+.92,.34))@Matrix.Rotation(math.radians(62),4,'X')
    for o in ALL[k:]:
        for v in o.data.vertices: z=v.co.z/.3; v.co=V((v.co.x+.012*math.sin(z*8),v.co.y+.05*z*z,v.co.z))
        o.data.transform(M)
def build(swing=0,fire=0):
    m=mats(); green=metal('green',(.022,.060,.045),.42,None,.5,paint=True,chips=.68,seed=7,coat=.2)
    B,D,W,I,C=m['brass'],m['brassd'],m['walnut'],m['iron'],m['copper']; az=.22
    # stock: an old gun's, straight and worn
    S=[(.16,.13),(.16,.305),(-.10,.315),(-.30,.275),(-.52,.30),(-1.16,.235),(-1.19,-.16),(-1.10,-.20),(-.62,-.03),(-.36,.02),(-.27,-.18),(-.34,-.36),(-.24,-.42),(-.12,-.38),(-.06,-.10),(-.02,.08)]
    prism(S,W,-.075,.075,'x',[.01,.02,.10,.12,.12,.03,.05,.04,.2,.12,.10,.05,.05,.06,.08,.05],.035,n=4,seg=3)
    prism([(-1.155,.245),(-1.21,.24),(-1.235,-.165),(-1.17,-.215),(-1.13,-.20)],D,-.082,.082,'x',.02,.012)                # butt plate
    for z in (.14,-.10): screw((0,-1.222,z),(0,-1,.05),.022,m['steel'],40)
    # block with the valve and the gauge
    prism([(-.16,.10),(-.16,.325),(.02,.36),(.50,.36),(.56,.32),(.56,.13),(.50,.09)],D,-.094,.094,'x',.025,.014)
    prism([(-.115,.145),(-.115,.29),(.03,.32),(.26,.32),(.26,.145)],metal('plate',(.70,.47,.17),.30,None,.5,(.95,.74,.36),seed=14,dirtk=.6),.090,.103,'x',.02,.005)
    for y,z in ((-.085,.17),(-.085,.265),(.235,.17),(.235,.295)): screw((.102,y,z),X,.013,m['steel'],y*300)
    text('NORTH 4',(.1035,.072,.250),.100,m['cream'],font='oswald',ex=.0006); text('GAS & LAMP CO.',(.1035,.072,.178),.050,m['cream'],font='oswald4',ex=.0006)
    for q in (-1,1): cyl((.09*q,.40,.225),(.125*q,.40,.225),.075,B,28); 
    ring((.127,.40,.225),X,.070,.012,B); lathe([(0,0),(0,.064),(.003,.064),(.003,0)],(.125,.40,.225),X,m['cream'],28,0)
    for i in range(9): t=math.radians(-130+i*32.5); d=V((0,math.sin(t),math.cos(t))); tube([V((.130,.40,.225))+d*.044,V((.130,.40,.225))+d*.057],.0028,m['ink'],4,smooth=False)
    t=math.radians(55); d=V((0,math.sin(t),math.cos(t))); red=plain('red',(.45,.03,.015),.5); tube([V((.1315,.40,.225))-d*.018,V((.1315,.40,.225))+d*.05],.0042,red,4,smooth=False); cyl((.128,.40,.225),(.136,.40,.225),.009,m['ink'],10,.002)
    # a wheel valve on top
    cyl((0,.40,.35),(0,.40,.43),.022,B); ring((0,.40,.435),Z,.072,.013,m['iron'],28); 
    for a in (0,60,120): d=V((math.cos(math.radians(a)),math.sin(math.radians(a)),0))*.07; tube([V((0,.40,.435))-d,V((0,.40,.435))+d],.008,m['iron'],6,smooth=False)
    ball((0,.40,.445),.018,B,12)
    # trigger and guard
    tube([(0,.17,.11),(0,.19,.0),(0,.13,-.10),(0,.0,-.125),(0,-.09,-.09)],.012,B,8,6,flat=(.028,.010)); tube([(0,.055,.11),(0,.075,.03),(0,.05,-.035),(0,.02,-.06)],.012,m['steel'],8,5,flat=(.018,.012))
    # copper bottle, what you change when it is empty
    M=V((0,.36,.09)); lean=V((0,.16,-1)).normalized()
    cyl(M+lean*-.03,M+lean*.05,.075,B,24); lathe([(0,.055),(.04,.055)],M+lean*.04,lean,m['steel'],20,.003)
    lathe([(.07,0),(.07,.05),(.10,.062),(.15,.115),(.20,.135),(.52,.135),(.56,.122),(.565,.10),(.55,.09),(.55,0)],M,lean,C,36,.012)
    for h in (.215,.50): ring(M+lean*h,lean,.136,.0075,D,36,8)
    nn=V((1,.42,.42*.16)).normalized(); text('FULL',M+lean*.33+nn*.139,.10,m['cream'],u=nn.cross(lean),n=nn,font='elite',ex=.0006,wrap=(M,lean,.1355))
    # pole
    cyl((0,.5,az),(0,1.60+FAR,az),.050,B,28,.004)
    for y,l,r in ((.55,.10,.072),(1.13,.045,.062),(1.52+FAR,.09,.066)): lathe([(0,0),(0,r*.92),(.012,r),(l-.012,r),(l,r*.92),(l,0)],(0,y,az),Y,D if r<.07 else B,28,.005)
    lathe([(0,.05),(0,.074),(.03,.088),(.10,.078),(.20,.086),(.32,.080),(.40,.086),(.43,.066),(.43,.05)],(0,.665,az),Y,W,28,.03)      # turned grip
    coil((0,.735,az),Y,.0855,.012,.030,7,m['tape'],8,18)
    k0=len(ALL)
    # wrought iron crook and what holds it
    tube([(0,1.18,az-.03),(0,1.30,az+.16),(0,1.36,az+.42),(0,1.50,az+.64),(0,1.74,az+.71),(0,1.93,az+.62),(0,1.97,az+.52)],.030,I,10,8,rs=lambda t:1.12-.35*t)
    tube([(0,1.55,az+.06),(0,1.50,az+.20),(0,1.41,az+.30),(0,1.44,az+.42),(0,1.55,az+.44),(0,1.60,az+.36),(0,1.555,az+.31)],.017,I,8,7,rs=lambda t:1.1-.4*t)
    for y in (1.20,1.555): ring((0,y,az),Y,.062,.016,I,24,8); screw((.075,y,az),X,.017,m['steel'],y*77)
    ball((0,1.555,az+.075),.024,I,10)
    # the hook that opens the gas taps, under the end of the pole
    tube([(0,1.40,az-.04),(0,1.46,az-.13),(0,1.58,az-.17),(0,1.66,az-.13),(0,1.655,az-.07)],.012,m['steel'],8,6)
    lathe([(0,0),(0,.05),(.05,.045),(.10,.026),(.13,.022),(.13,.012),(.09,.012)],(0,1.605,az),Y,B,20,.004)                                # the nozzle
    # ---- the lantern, hanging
    k=len(ALL); cy=1.99; zt=az+.30; zb=az-.27; wt,wb=.245,.170
    def corner_(x,y,t): w=wb+(wt-wb)*t; return V((x*w,cy+y*w,zb+(zt-zb)*t))
    pane=glass('pane',(1,.93,.80),.16,(.42,.24,.10),.8)
    for x,y in ((1,1),(1,-1),(-1,1),(-1,-1)): tube([corner_(x,y,0),corner_(x,y,1)],.017,green,4,smooth=False)
    for t,r in ((0,.020),(1,.024),(.70,.011)):
        L=[corner_(x,y,t) for x,y in ((1,1),(1,-1),(-1,-1),(-1,1))]
        for i in range(4): tube([L[i],L[(i+1)%4]],r,green,4,smooth=False)
    for (a,b) in (((1,-1),(1,1)),((-1,-1),(-1,1)),((1,1),(-1,1)),((1,-1),(-1,-1))): quad([corner_(*a,0),corner_(*b,0),corner_(*b,1),corner_(*a,1)],pane)
    ring((0,cy+.207,az+.0),(0,1,-.13),.088,.020,B,30,10); lathe([(-.02,.07),(-.02,.088),(.05,.10),(.05,.076)],(0,cy+.205,az),(0,1,-.13),B,30,.004,closed=True)      # the muzzle: a brass ring in the front pane
    for i in range(6): t=math.radians(60*i+30); screw((.088*math.cos(t),cy+.226-.13*.088*math.sin(t)*-1,az+.088*math.sin(t)),(0,1,-.13),.011,m['steel'],i*50)
    # roof
    def pyr(z0,w0,z1,w1,mat,bev=.008):
        bm=bmesh.new(); A=[bm.verts.new((x*w0,cy+y*w0,z0)) for x,y in ((1,1),(1,-1),(-1,-1),(-1,1))]; B_=[bm.verts.new((x*w1,cy+y*w1,z1)) for x,y in ((1,1),(1,-1),(-1,-1),(-1,1))]
        bm.faces.new(A); bm.faces.new(B_[::-1]); [bm.faces.new([A[i],B_[i],B_[(i+1)%4],A[(i+1)%4]]) for i in range(4)]; bevel(bm,bev,2); return obj(bm,mat,'pyr',30)
    pyr(zt+.005,.285,zt+.035,.285,green); pyr(zt+.03,.27,zt+.145,.105,green); pyr(zt+.14,.085,zt+.185,.085,m['black'],.004); pyr(zt+.18,.120,zt+.20,.120,green); pyr(zt+.197,.105,zt+.235,.03,green)
    for x,y in ((1,1),(1,-1),(-1,1),(-1,-1)): tube([V((x*.27,cy+y*.27,zt+.035)),V((x*.105,cy+y*.105,zt+.148))],.009,B,6,smooth=False); ball((x*.282,cy+y*.282,zt+.045),.022,B,10)
    ring((0,cy-.012,zt+.272),X,.036,.010,B,20,8)
    pyr(zb-.055,.115,zb-.005,.195,green); lathe([(0,0),(0,.05),(.02,.07),(.05,.045),(.075,.06),(.095,.05),(.10,0)],(0,cy,zb-.055),(0,0,-1),B,24,.006); ball((0,cy,zb-.165),.024,B,12)
    cyl((0,cy,zb),(0,cy,zb+.06),.052,B); cyl((0,cy,zb+.06),(0,cy,zb+.10),.036,D)
    flame((0,cy,zb+.095),.36,.085)
    F0=len(ALL); flame((0,0,0),.25,.046,.5); M=Matrix.Translation((0,cy+.235,az-.02))@Matrix.Rotation(math.radians(-78),4,'X')
    for o in ALL[F0:]:
        for v in o.data.vertices: z=v.co.z/.34; v.co=V((v.co.x*(1-.25*z)+.016*math.sin(z*7),v.co.y-.17*z*z+.014*math.sin(z*9),v.co.z*.86))
        o.data.transform(M)
    text('4',(corner_(1,0,.84).x+.012,cy,zb+(zt-zb)*.85),.13,m['cream'],n=(1,0,-.13),ex=.001)
    L=lamp('POINT',(0,cy,az+.0),26,(1,.50,.17),.07); L2=lamp('POINT',(0,cy+.34,az-.02),5,(1,.5,.17),.05)
    if swing:
        P=V((0,1.97,az+.52)); M=Matrix.Translation(P)@Matrix.Rotation(math.radians(swing),4,'X')@Matrix.Translation(-P)
        for o in ALL[k:]: o.data.transform(M)
        for q in (L,L2): q.location=M@q.location
    for o in ALL[k0:]: o.data.transform(Matrix.Translation((0,FAR,0)))
    for q in (L,L2): q.location.y+=FAR
    shot(); lampx=lamp('POINT',(0,cy+FAR+.86,az+.16),3,(1,.48,.15),.05)
    # small stories: marks for every lamp, a paper tag, a chain with the key
    for i in range(14):
        g=i//5; y=-.98+i*.030+g*.035; a=V((.0765,y,.10)); 
        if i%5==4: tube([V((.0765,y-.135,.075)),V((.0765,y-.01,.165))],.0036,m['cream'],4,smooth=False)
        else: tube([a+V((0,.004,-.03)),a+V((0,-.004,.075))],.0036,m['cream'],4,smooth=False)
    tube([(0,-.50,.06),(.079,-.50,.05),(.081,-.50,.16),(.079,-.50,.28),(0,-.50,.30)],.01,m['tape'],8,4,flat=(.0,.0)) if 0 else None
    for i in range(7): tube([(.0,1.05,az-.05-i*.026),(.0,1.05,az-.075-i*.026)],.0085,D,6,smooth=False,flat=((.010,.003) if i%2 else (.003,.010)))
    tag=[(-.055,0),(.055,0),(.055,-.15),(0,-.17),(-.055,-.15)]; prism([(1.05+a,az-.235+b) for a,b in tag],B,-.004,.004,'x',.012,.002); text('LAMP\n112',(.0052,1.05,az-.315),.046,m['ink'],ex=.0004)
def hero(build,w,s,t,out):
    build(); c=stage((3.4,4.6,1.05),(0,.5,.15),-.78); sc.render.resolution_x,sc.render.resolution_y=w,w*2//3; fit(ALL,c,.025); studio(c,(0,.6,.1)); bokeh(c,3)
    render(out or f'{ROOT}/pics/a_hero_{w}.png',(w,w*2//3),s,t); silhouette(f'{ROOT}/pics/a_black.png')
def fp(build,w,s,t,out):
    build(swing=-6); arms((.02,-.17,-.13),(-.02,.84,.13),lback=(-1.0,-.5,-.45)); e=V((-.60,-1.18,.84)); c=camera(e,e+V((.03,1,-.09)),fov=66); g,y=fpworld(e,9)
    for x,z,h in ((-1.5,.95,.8),(-2.6,.1,.6),(.3,1.35,.65),(1.5,.35,.5)): flame((e.x+x,y-.14,e.z+z-.4),h,h*.27,1.2); lamp('POINT',(e.x+x,y-.5,e.z+z-.1),75,(1,.45,.13),.15)
    zed((e.x-.9,y-2.6),g,1.0,4); flame((e.x-.95,y-2.95,g+1.35),.8,.21,1.2); lamp('POINT',(e.x-.9,y-3.4,g+1.7),60,(1,.45,.13),.15)
    render(out or f'{ROOT}/pics/a_fp_{w}.png',(w,w*2//3),s,t)
go(build,dict(hero=hero,fp=fp))
