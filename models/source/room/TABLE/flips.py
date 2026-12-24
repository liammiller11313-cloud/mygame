"""Faces whose shading looks the other way than they do."""
import sys, os; H = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [H, os.path.join(H, '..', 'tool')]
import bake, build, things, wally; from stuff import *; bake.begin()
for n in (sys.argv[1:] or build.SETS['1'] + build.SETS['2']):
    ob = sum(wally.build(build.WALLY_AT, build.CORD), []) if n == 'Wally' else things.ALL[n]()['objects']
    for o in ob:
        nm = o.name; o = bake._plain(o); me = o.data; k = len(me.polygons); a = np.empty(k * 3, np.float32); me.polygons.foreach_get('normal', a); a = a.reshape(-1, 3); c = np.empty(len(me.loops) * 3, np.float32); me.corner_normals.foreach_get('vector', c); c = c.reshape(-1, 3, 3); d = (c * a[:, None]).sum(-1).min(1); ar = np.empty(k, np.float32); me.polygons.foreach_get('area', ar); b = (d < .1) & (ar > 1e-6)
        if b.any(): print(n, nm, b.sum(), 'of', k, 'area %.3f' % ar[b].sum(), 'worst %.2f' % d[b].min(), 'at', np.round(np.array(me.polygons[int(np.argmax(b * ar))].center), 2))
