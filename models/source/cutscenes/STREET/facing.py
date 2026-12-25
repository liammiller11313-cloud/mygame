"""Faces of the finished files that look inward: what an eye all round a piece sees from behind, by place. facing.py FILE.glb [piece]"""
import sys, os, math; HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, HERE + '/tool']
import bpy, bake, numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
bake.begin(); objs = bake.read(sys.argv[1]); rng = np.random.default_rng(1); skip = ('Glass',)
for o in objs:
    nm = o.name.split('.')[0]
    if len(sys.argv) > 2 and sys.argv[2] not in nm: continue
    if any(q in nm for q in skip) and len(sys.argv) < 3: continue
    v, f, u = bake._arrays(o); t = BVHTree.FromPolygons([Vector(q) for q in v], f.tolist(), all_triangles=True); n = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]]); lo, hi = v.min(0), v.max(0); c = (lo + hi) / 2; r = np.linalg.norm(hi - lo); bad = {}; hits = 0
    for i in range(20000):
        a = rng.uniform(0, 2 * math.pi); z = rng.uniform(.02, .9); q = math.sqrt(1 - z * z); e = c + r * np.array([q * math.cos(a), q * math.sin(a), z])
        if 'Home' in nm and e[0] < -8 and abs(e[1]) < 30: continue
        d = Vector(c + rng.uniform(-1, 1, 3) * (hi - lo) / 2 - e).normalized(); p, _, j, _ = t.ray_cast(Vector(e), d)
        if j is None: continue
        hits += 1
        if np.dot(n[j], d) > .03 * np.linalg.norm(n[j]): bad[j] = bad.get(j, 0) + 1
    print(nm, len(f), 'hits', hits, 'behind', sum(bad.values()), 'faces', len(bad))
    for j, k in sorted(bad.items(), key=lambda x: -x[1])[:14]: m = v[f[j]].mean(0); print('   %3d at (%.2f, %.2f, %.2f) normal (%.1f %.1f %.1f)' % (k, m[0], m[2], -m[1], *(np.array([n[j][0], n[j][2], -n[j][1]]) / np.linalg.norm(n[j]))))
