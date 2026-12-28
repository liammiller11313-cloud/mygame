from lib import *
def mats():
    d=dict(
    brass=metal('brass',(.62,.40,.13),.32,(.16,.12,.05),.52,(.95,.74,.36),seed=1),
    brassd=metal('brassd',(.36,.22,.07),.42,(.10,.10,.055),.46,(.85,.62,.28),seed=2),
    copper=metal('copper',(.60,.22,.10),.30,(.13,.055,.03),.50,(.95,.52,.32),seed=3),
    iron=metal('iron',(.045,.045,.05),.5,(.10,.05,.03),.56,(.32,.30,.28),seed=4,bump=.6,rust=.25),
    blued=metal('blued',(.055,.062,.085),.3,None,.5,(.45,.44,.43),seed=5),
    steel=metal('steel',(.42,.41,.40),.33,(.18,.13,.09),.56,(.8,.78,.74),seed=6),
    walnut=wood('walnut',seed=1), leather=plain('leather',(.13,.055,.025),.55,0,.5,40), tape=plain('tape',(.38,.31,.20),.85,0,.5,90),
    black=plain('blackp',(.018,.017,.016),.45), ink=plain('inkm',(.02,.014,.008),.8), cream=plain('cream',(.72,.62,.42),.7), rubber=plain('rubber',(.03,.028,.026),.7))
    return d
def stage(cam_at,to,floor,warm=1,key=170,rim=150,lens=62,bk=1,tilt=0,fill=22,keycol=(1,.86,.70)):
    world((.055,.032,.020),.55); ground(floor,.5,(5.5,12)); c=camera(cam_at,to,lens,1.5,to,roll=tilt); return c
def studio(cam,to,key=230,rim=170,fill=130,keycol=(1,.86,.70),rimcol=(.55,.70,1)):
    """a big soft lamp over the right shoulder of the camera, a cold edge from behind, a warm glow on the wall."""
    R=cam.matrix_world.to_3x3(); r=R@X; f=R@V((0,0,-1)); to=V(to); fl=V((f.x,f.y,0)).normalized(); cam.data.dof.focus_distance=(to-cam.location).length
    lamp('AREA',to+r*.9-fl*2.4+Z*2.9,key,keycol,1.7,to); lamp('AREA',to-r*2.6+fl*2.4+Z*1.8,rim,rimcol,1.0,to); lamp('AREA',to+r*2.8+fl*2.0+Z*.9,rim*.55,(1,.62,.30),.8,to); lamp('AREA',to-r*2.8-fl*2.2+Z*1.3,fill,(1,.80,.6),1.6,to-r*1.2)
    # the wall of evening behind: a warm haze low, dark above
    n=N('sky'); uv=n.n('UVMap').outputs[0]; s=n.n('SeparateXYZ',{0:uv}); u,v=s.outputs[0],s.outputs[1]
    d=n.math('SQRT',n.math('ADD',n.math('POWER',n.math('MULTIPLY',n.math('SUBTRACT',u,.5),1.5),2),n.math('POWER',n.math('MULTIPLY',n.math('SUBTRACT',v,.42),2.3),2)))
    k=n.math('SUBTRACT',1,n.ramp(d,0,.8)); col=n.mix(k,(.012,.008,.008),(.30,.115,.040)); m=n.done(n.n('Emission',{'Color':col,'Strength':.8}).outputs[0])
    bpy.context.view_layer.update(); c=cam.matrix_world.translation+f*30; q=quad([c-r*19-Z*16,c+r*19-Z*16,c+r*19+Z*12,c-r*19+Z*12],m,keep=False); q.visible_diffuse=False; return q
def fpworld(eye,wall=9,warm=1,windows=True):
    """a street at night in front of the eye: a brick house across, a house on each side, a lamp."""
    world((.10,.12,.17),.6); e=V(eye); g=e.z-2.6; ground(g,.45); y=e.y+wall; x=e.x
    br=N('bricks'); t=br.n('TexBrick',{'Vector':br.n('Mapping',{'Vector':br.n('UVMap').outputs[0],'Scale':(9,4.4,1)}).outputs[0],'Color1':(.30,.12,.07),'Color2':(.19,.075,.05),'Mortar':(.13,.115,.10),'Scale':3.0,'Mortar Size':.012}); nn=br.noise(1.2,6); col=br.mix(br.ramp(nn,.35,.75),t.outputs[0],(.09,.06,.05)); m=br.done(br.n('BsdfPrincipled',{'Base Color':col,'Roughness':.85}).outputs[0])
    quad([(x-8.5,y,g),(x+8.5,y,g),(x+8.5,y,g+7.2),(x-8.5,y,g+7.2)],m,keep=False); k=len(ALL)
    tr=plain('trim',(.30,.27,.22),.8,0,.3,30); dk=plain('dark',(.02,.022,.03),.15); bd=wood('board',(.22,.15,.09),(.10,.065,.04),(1,0,0),.8,3)
    box((x-8.6,y-.25,g+7.0),(x+8.6,y+.1,g+7.35),tr,.05); box((x-8.6,y-.12,g),(x+8.6,y+.1,g+.5),tr,.04); box((x-20,y-1.5,g-.1),(x+20,y+.1,g+.13),plain('walk',(.16,.15,.14),.85,0,.4,20),.04)
    if windows:
        for wx in (-5.6,5.0): 
            box((x+wx-.95,y-.10,g+1.9),(x+wx+.95,y+.05,g+4.6),tr,.04); box((x+wx-.78,y-.13,g+2.08),(x+wx+.78,y,g+4.42),dk,.01)
            for i in range(3): box((x+wx-1.0,y-.22,g+2.35+i*.68),(x+wx+1.0,y-.14,g+2.72+i*.68),bd,.02,Matrix.Translation((x+wx,y,g+2.5+i*.68))@Matrix.Rotation(math.radians((-6,4,-3)[i]),4,'Y')@Matrix.Translation((-x-wx,-y,-g-2.5-i*.68)))
    sd=plain('siding',(.17,.16,.14),.85)
    for s in (-1,1):
        X0=x+s*(7.2 if s<0 else 8.2)
        for i in range(16): box((X0-.05,e.y+1,g+i*.44),(X0+.05,y-2,g+i*.44+.42),sd,.02,Matrix.Translation((X0,0,g+i*.44))@Matrix.Rotation(math.radians(6*s),4,'Y')@Matrix.Translation((-X0,0,-g-i*.44)))
    del ALL[k:]
    lamp('POINT',(x-4.6,e.y+5.5,g+5.2),420,(1,.62,.3),.3); lamp('POINT',(x+5.2,e.y+5,g+6),190,(.5,.65,1),.4); lamp('AREA',(x-1.5,e.y-.8,e.z+2.2),95,(1,.90,.78),1.4,(x+.7,e.y+1.6,e.z-.7)); lamp('AREA',(x+3,e.y+.5,e.z+1.8),60,(.6,.75,1),1.2,(x+.7,e.y+1.6,e.z-.7))
    return g,y
def zed(at,g,s=1,lean=0):
    """one of them, blocky, seen across the street."""
    k=len(ALL); sk=plain('zskin',(.115,.135,.085),.8,0,.3,8); sh=plain('zshirt',(.11,.085,.07),.9,0,.3,10,.6); pt=plain('zpants',(.03,.035,.05),.9); x,y=at; z=g
    M=Matrix.Translation((x,y,z))@Matrix.Rotation(math.radians(lean),4,'Y')@Matrix.Diagonal((s,s,s,1))
    for lo,hi,m in (((-.48,-.24,0),(-.02,.24,1),pt),((.02,-.2,0),(.48,.28,1),pt),((-.5,-.25,1),(.5,.25,2),sh),((-.98,-1.05,1.45),(-.52,.2,1.9),sk),((.52,-.85,1.25),(.98,.2,1.7),sk),((-.3,-.36,2.02),(.3,.24,2.62),sk)): box(lo,hi,m,.04,M)
    del ALL[k:]
def arms(right,left,rback=None,lback=None,w=.29):
    sk=plain('skin',(.50,.30,.19),.6,0,.1,30,.08); sl=plain('sleeve',(.055,.075,.11),.9,0,.5,120,.35)
    r,l=V(right),V(left); limb(r,rback or r+V((.42,-1,-.34)),sk,sl,w); limb(l,lback or l+V((-.62,-1,-.42)),sk,sl,w)
def go(build,scenes):
    a=args(); what=a.get('what','hero').split(','); w=int(a.get('w',480)); s=int(a.get('s',14)); th=int(a.get('t',1)); out=a.get('out',''); 
    for k in what:
        begin(); ALL.clear(); scenes[k](build,w,s,th,out)
