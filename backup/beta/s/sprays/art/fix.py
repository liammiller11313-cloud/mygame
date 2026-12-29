p='/tmp/claude-0/s/685061719814/scratchpad/beta/s/sprays/scene/wall.py';s=open(p).read()
def r(a,b):
    global s
    assert s.count(a)==1,(s.count(a),a[:70]); s=s.replace(a,b)
i=s.index("bpy.ops.mesh.primitive_uv_sphere_add(radius=.3");j=s.index("light('SPOT',LH+")
s=s[:i]+s[j:]
r("float(a.get('lamp',7500)),(1,.68,.36)","float(a.get('lamp',7500)),(1,.80,.56)"); r("float(a.get('lamp2',3200)),(1,.68,.38)","float(a.get('lamp2',3600)),(1,.80,.56)")
r("a.get('fill',900)","a.get('fill',1500)"); r("light('AREA',(6,-15,15),(4,0,5)","light('AREA',(9,-15,13),(8,0,5)")
r("36*27/30.5","36*27/29.2"); r("(.35,0,7.35)","(.2,0,7.2)"); r("q.inputs[1].default_value=.42","q.inputs[1].default_value=.3")
r("; cyl(-.25,.2,.347,white,.01)",""); r("'Bias'","'Bias'") if 0 else None
r("(.40,.105,.035,1)","(.33,.085,.034,1)"); r("(.24,.055,.022,1)","(.20,.048,.022,1)")
open(p,'w').write(s)
