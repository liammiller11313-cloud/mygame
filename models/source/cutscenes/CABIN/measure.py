"""Numbers that must stay: nothing left of x -3.40, the floor's top, the benches' tops at the six seats."""
import sys, os; H = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [H, os.path.join(H, 'tool')]
import bake, numpy as np; from mathutils import Vector; from mathutils.bvhtree import BVHTree; bake.begin(); T = {}
for o in bake.read(H + '/final/CABIN1.glb'):
    v, f, _ = bake._arrays(o); g = v[:, (0, 2, 1)] * (1, 1, -1); print(o.name, g.min(0).round(3), g.max(0).round(3)); T[o.name.split('.')[0]] = BVHTree.FromPolygons([Vector(q) for q in v], f.tolist(), all_triangles=True)
def top(n, x, y, z): h = T[n].ray_cast(Vector((x, -z, y)), Vector((0, 0, -1)))[0]; return None if h is None else round(h[2], 3)
print('floor', [top('HC_Cabin', x, 5, z) for x, z in ((-3.35, -.85), (-2, -2), (0, 0), (2, 1))])
for n, x, z in ((3, 2.5, -1.975), (4, 2.5, 1.025), (5, -1.5, 4.1), (6, 1.5, 4.1)):
    print('seat', n, [top('HC_Seats', x + a, 4.75, z + b) for a, b in ((0, 0), (-.38, 0) if n < 5 else (0, -.5), (.4, 0) if n < 5 else (0, .3), (0, .9) if n < 5 else (.9, 0))])
print('lamps clear', [top('HC_Cabin', x, 9.139, z) for x, z in ((0, .2), (0, -1.6))], [T['HC_Cabin'].ray_cast(Vector((x, -z, 9.0)), Vector((0, 0, 1)))[0] for x, z in ((0, .2), (.3, .2), (0, -1.6), (0, 2.2))])
