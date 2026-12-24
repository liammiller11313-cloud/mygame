"""Which parts of a piece are seen from behind by the film's cameras and from round about, before anything is baked."""
import sys, importlib, math, collections, os
sys.path[:0] = [os.path.dirname(os.path.abspath(__file__)), os.path.join(os.path.dirname(os.path.abspath(__file__)), 'tool')]
import numpy as np, bake
from mathutils import Vector
from mathutils.bvhtree import BVHTree
r = np.random.default_rng(1)
for w in sys.argv[1]:
    for f in importlib.import_module('pieces' + w).ALL:
        p = f(); V = np.concatenate(p.V); T, own = [], []
        for i, q in enumerate(p.F):
            for j in range(1, len(q) - 1): T.append((q[0], q[j], q[j + 1])); own.append(p.part[i])
        lo, hi = V.min(0), V.max(0)
        # the walls, so that nothing is looked at through them
        def rect(ax, v, a0, a1, y0, y1):
            global V
            m = len(V); q = [(a0, y0), (a1, y0), (a1, y1), (a0, y1)]; V = np.r_[V, [(a, y, v) if ax == 'z' else (v, y, a) for a, y in q]]; T.extend([(m, m + 1, m + 2), (m, m + 2, m + 3)]); own.extend([None, None])
        if not p.more.get('frame'):
            for ax, v, h0, h1, lo_, hi_, e in (('z', -11.004, 6.6, 10.4, 0, 8, 13), ('x', -13.004, -6.1, 1.1, 2.2, 7.4, 11), ('x', 13.004, 2.9, 9.3, 0, 8, 11)): rect(ax, v, -e, h0, 0, 10); rect(ax, v, h1, e, 0, 10); rect(ax, v, h0, h1, hi_, 10); rect(ax, v, h0, h1, -.1, lo_)
        W = len(T)
        t = BVHTree.FromPolygons([Vector(v) for v in V], T); c, R = (lo + hi) / 2, np.linalg.norm(hi - lo) / 2; n = np.array(T); N = np.cross(V[n[:, 1]] - V[n[:, 0]], V[n[:, 2]] - V[n[:, 0]]); bad = collections.Counter(); all_ = 0; where = {}
        for k in range(9000):
            if k % 2 and not p.more.get('frame'): e = bake.EYES[k // 2 % len(bake.EYES)]; e = np.array([e[0], e[2], -e[1]], float)
            else:
                d = r.normal(size=3); d /= np.linalg.norm(d); e = c + d * R * 2
                if not p.more.get('frame') and (e[2] < -10.9 or e[0] < -12.9 or e[1] < 0 or e[1] > 9.9 or e[2] > 10.9 or e[0] > 21): continue
            d = c + r.uniform(-.5, .5, 3) * (hi - lo) - e; h, _, j, _ = t.ray_cast(Vector(e), Vector(d).normalized())
            if j is None or own[j] is None: continue
            all_ += 1
            if np.dot(N[j], d) > .02 * np.linalg.norm(N[j]) * np.linalg.norm(d): bad[own[j]] += 1; where[own[j]] = tuple(round(x, 2) for x in h)
        print('%-14s %4.1f%%' % (p.name, 100 * sum(bad.values()) / max(all_, 1)), [(a, b, where[a]) for a, b in bad.most_common(6)], flush=True)
