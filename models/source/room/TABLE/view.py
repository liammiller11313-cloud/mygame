"""One thing by itself, before anything is baked: python view.py wally|<name in things.py> [turn=20 up=15 ...] out=x.png"""
import sys, os; H = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [H, os.path.join(H, '..', 'tool')]
import bake, look, math; from stuff import *
o = dict(a.split('=', 1) for a in sys.argv[2:] if '=' in a); w = {a for a in sys.argv[2:] if '=' not in a}; s = bake.begin(); T0 = bake.time.time(); names = sys.argv[1].split(',')
if names == ['wally']: import wally; a, b, g_ = wally.build(C(0, 0, 0) @ R(0, math.pi, 0)); objs = a + b + g_
else:
    import things; objs = []
    for n in names:
        d = things.ALL[n](); h = d.get('high') or {}; h = {d['objects'][0].name: h} if isinstance(h, list) else h
        for q in d['objects']: fine = h.get(q.name) or (h.get(q.get('twin')) if False else None); q.hide_render = bool(fine); objs.append(q)
bpy.context.view_layer.update(); dg = bpy.context.evaluated_depsgraph_get(); print(sum(sum(len(p.vertices) - 2 for p in q.evaluated_get(dg).data.polygons) for q in objs), 'triangles', {q.name: sum(len(p.vertices) - 2 for p in q.data.polygons) for q in objs} if len(objs) < 60 else '')
dark = 'dark' in w; c, r = look.studio(objs, dark)
if 'belly' in [q.name for q in objs]:
    q = next(q for q in objs if q.name == 'belly'); m = q.data.materials[0]; b = next(n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED'); l = b.inputs['Base Color'].links[0].from_socket; m.node_tree.links.new(l, b.inputs['Emission Color']); b.inputs['Emission Strength'].default_value = 1.5 if dark else .5
    if dark: look.lamp((0, .8, 1.35), 20, (1, .72, .36), .25); look.box((8, 6, .1), (0, 3, -1.15), look.mat('wl', look.rgb(118, 128, 104), .9))
a, up = math.radians(float(o.get('turn', 25))), math.radians(float(o.get('up', 15))); fov = float(o.get('fov', 28)); d = r / math.sin(math.radians(fov / 2)) * .82 * float(o.get('far', 1)); vec = lambda k, d: tuple(float(x) for x in o[k].split(',')) if k in o else d; e = (c[0] + d * math.sin(a) * math.cos(up), c[1] + d * math.sin(up), c[2] + d * math.cos(a) * math.cos(up))
look.shoot(o.get('out', os.path.join(H, 'work', 'v.png')), vec('eye', e), vec('look', c), fov=fov, size=tuple(int(x) for x in o.get('size', '720x540').split('x')), samples=int(o.get('samples', 12)), exposure=float(o.get('exposure', 0)))
