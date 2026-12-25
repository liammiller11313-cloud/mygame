"""Before anything is baked: python view.py cabin,seats,... out=x.png eye= look= fov= [hull people studio]"""
import sys, os; H = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [H, os.path.join(H, 'tool')]
import bake, look, math, importlib; from stuff import *; import scene
o = dict(a.split('=', 1) for a in sys.argv[2:] if '=' in a); w = {a for a in sys.argv[2:] if '=' not in a}; bake.begin(); objs = []
for n in sys.argv[1].split(','):
    r = importlib.import_module(n).build(); r = r if isinstance(r, dict) else {n: r}
    for k, q in r.items():
        bpy.context.view_layer.update(); dg = bpy.context.evaluated_depsgraph_get(); print(k, sum(sum(len(p.vertices) - 2 for p in e.evaluated_get(dg).data.polygons) for e in q), 'triangles', len(q), 'parts', flush=True); objs += q
        if k == 'panel': [scene.glow(e) for e in q]
if 'only' in o: [setattr(e, 'hide_render', not any(e.name.startswith(q) for q in o['only'].split(','))) for e in objs]; objs = [e for e in objs if not e.hide_render]
scene.shoot(objs, o, w)
