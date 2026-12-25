import sys, os, re, collections; H = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [H, os.path.join(H, 'tool')]
import bake, importlib; from stuff import *; bake.begin(); tot = 0
for n in ('cabin', 'seats', 'cockpit', 'kit'):
    r = importlib.import_module(n).build(); r = r if isinstance(r, dict) else {n: r}
    for k, q in r.items():
        dg = bpy.context.evaluated_depsgraph_get(); c = collections.Counter()
        for e in q: c[re.sub(r'[-\d]+$', '', e.name)] += sum(len(p.vertices) - 2 for p in e.evaluated_get(dg).data.polygons)
        print(k, sum(c.values()), dict(c.most_common(30))); tot += sum(c.values())
print('all', tot)
