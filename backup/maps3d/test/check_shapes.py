"""every shape stands where Roblox has it, and a gate in a union can be looked through (test/big/Shapes.rbxm)"""
import sys, os, json; H = os.path.dirname(os.path.abspath(__file__))+'/'; sys.path.insert(0, H+'..'); import bpy, numpy as np, mapmodel; from mathutils import Vector; from mathutils.bvhtree import BVHTree
bpy.ops.wm.read_factory_settings(use_empty=True); fails = 0
def say(ok, *t): global fails; fails += not ok; print('ok  ' if ok else 'FAIL', *t)
for yaw in (0, 30, 90):
    bpy.ops.wm.read_factory_settings(use_empty=True); mapmodel._M.clear(); m = mapmodel.Map(H+'tmp/Shapes.json', dict(yaw=yaw, outline='square', fit=(200, 200), studs=False, lit=0, base='none')); m.c['fit'] = (2000, 2000); ob = m.build(0, 0, 0, fit=(2000, 2000)); k = m.k; T = BVHTree.FromPolygons(*mapmodel.polys(ob)); by = {p['name']: i for i, p in enumerate(m.P)}
    def hit(world, d, far=1e9):
        "a look from a place of the map in Roblox's own axes"
        import math; a = math.radians(yaw); Y = np.array([[math.cos(a), 0, math.sin(a)], [0, 1, 0], [-math.sin(a), 0, math.cos(a)]]); B = np.array([[1, 0, 0], [0, 0, -1], [0, 1, 0]], float)@Y; o = B@(np.array(world, float)-[m.center[0], m.y, m.center[1]])*k; r = T.ray_cast(Vector(o), Vector(B@np.array(d, float))); return r[3]/k if r[0] is not None else None
    P = lambda n: m.P[by[n]]['pos']
    # wedges: high at the back (+Z), nothing in front. The part is 14 high, its middle at y 9
    for n in ('Wedge3', 'WedgePart'):
        x, y, z = P(n); say(abs(hit((x, 40, z+4), (0, -1, 0))-(40-(9+7*.8))) < .1 and abs(hit((x, 40, z-4), (0, -1, 0))-(40-(9-7*.8))) < .1, yaw, n, 'high at its back, low in front')
    x, y, z = P('CornerWedge'); say(abs(hit((x+6.9, 40, z-4.9), (0, -1, 0))-24) < .5 and hit((x-6.5, 40, z+4.6), (0, -1, 0)) > 37, yaw, 'CornerWedge: its point is right and in front')
    x, y, z = P('Cylinder'); say(abs(hit((x+6.5, 40, z), (0, -1, 0))-(40-14)) < .1 and abs(hit((x+.3, 9, z+12), (0, 0, -1))-7) < .1, yaw, 'Cylinder lies along X, 10 across')
    x, y, z = P('Up'); say(abs(hit((x, 40, z), (0, -1, 0))-(40-16)) < .1, yaw, 'a cylinder on its end is 14 high')
    x, y, z = P('Ball'); say(abs(hit((x, 40, z), (0, -1, 0))-(40-14)) < .1, yaw, 'Ball is 10 across')
    for n in ('Union picture', 'Union hulls3', 'Union hulls7', 'Union pieces', 'Union picture5', 'Union hulls8'): x, y, z = P(n); say(hit((x, 3, z+4), (0, 0, -1)) is None or hit((x, 3, z+4), (0, 0, -1)) > 6, yaw, n, 'can be looked through at the gate'); say(abs(hit((x+4.3, 3.4, z+4), (0, 0, -1))-3.5) < .1, yaw, n, 'is a wall beside it')
    x, y, z = P('Statue'); say(abs(hit((x, 40, z), (0, -1, 0))-20) < .2 and abs(hit((x+4.5, 40, z), (0, -1, 0))-36) < .3, yaw, 'Statue: its hulls, fitted into the part')
print('all right' if not fails else f'{fails} WRONG'); sys.exit(fails > 0)
