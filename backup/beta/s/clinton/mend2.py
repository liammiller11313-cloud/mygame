s=open('rooms.py').read();l=open('lib.py').read();t=open('tex.py').read();m=open('mk.py').read()
def r(t,a,b):
    assert a in t,a
    return t.replace(a,b)
l=r(l,"fill,(.86,.86,1),26,16)","fill,(.96,.90,.92),26,16)");l=r(l,"fill=6500","fill=5200")
# lintels stand out a little, so that no two faces lie in one plane
l=r(l,"(-T-.02,y-.25,z+h-.05,T+.14,w+.5,.3)","(-T-.05,y-.29,z+h-.05,T+.2,w+.58,.34)")
s=r(s,"(0,-.1,8.2,6.0,.95,.7)","(-.05,-.15,8.2,6.1,1.05,.75)")
s=r(s,"(-T-.1,.8,7.95,1.1,5.2,.45)","(-T-.15,.75,7.95,1.2,5.3,.5)")
s=r(s,"(-T-.1,.4,7.75,1.1,4.8,.45)","(-T-.15,.35,7.75,1.2,4.9,.5)")
s=r(s,"(d0-.1,BY-.1,7.4,d1-d0+.2,.7,.4)","(d0-.15,BY-.15,7.4,d1-d0+.3,.8,.45)")
s=r(s,"box(X-.5,Y-.0,0,dx-X+.5,.6,Ch,co,.03)","box(X-.55,Y-.04,0,dx-X+.55,.64,Ch+.03,co,.03)")
s=r(s,"box(X-.5,Y-.02,Ch,Cw+.5,.64,.12,cap,0)","box(X-.57,Y-.06,Ch+.02,Cw+.57,.7,.14,cap,0)")
s=r(s,"table=(24,3.4,3)","table=(26,4.2,3.2)")
s=r(s,"t_crayon.png',emit=.28","t_crayon.png',emit=.1")
t=r(t,"def cr(pts,c,w=9,n=3):\n","def cr(pts,c,w=9,n=3):\n    w=int(w*1.75)\n")
m=r(m,"{d('table',dx=92,dy=22)}","{d('table',dx=30,dy=6)}")
m=r(m,'K.arrow([92,872]','''const c={h('closet')};for(const q of[[-46,-18,-60,-30],[-50,0,-68,-2],[-46,18,-60,28]])K.line([c[0]+q[0],c[1]+q[1]],[c[0]+q[2],c[1]+q[3]],{{roughness:.8}});
K.arrow([92,872]''')
for n,x in(('rooms.py',s),('lib.py',l),('tex.py',t),('mk.py',m)):open(n,'w').write(x)
