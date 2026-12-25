"""STREET2: the houses across, the lamp, the pole, the tree, the hydrant."""
import os, sys, math; HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, HERE + '/tool']
import bpy, numpy as np, bake, fine, paints; from street import *
arg = dict(a.split('=') for a in sys.argv[1:] if '=' in a); bake.begin(2); M = paints.street(); B = bake.Set('STREET2', HERE + '/final', size=2048); own = dict(alone=True, frame='own', open='below'); G = -.5
panes = lambda W_: [[PANE, y, z, h, w] for y, z, h, w in W_]
for f, w, k in ((home_a, .42, dict(front='+x', rest=[-66, G, -36, 0, 0], also=[[-66, G, 13, 0, 0]], panes=panes(A_WIN), tints=[[.909, .881, .958], [1, 1, 1]])), (home_b, .42, dict(front='+x', rest=[-66, G, -12, 0, 0], also=[[-66, G, 38, 0, 0]], panes=panes(B_WIN), tints=[[.926, 1, 1], [1, .821, .738]])),
                (lamp, .62, dict(rest=[-33.9, G, 1.5, 0, 0], glass=[-36.2, 13.18, -2.5])), (pole, .52, dict(rest=[-51.6, G, -16.5, 0, 0], rest_block=[-51.6, G, -21, 0, 0], also=[[-51.6, G, 27, 0, 0]], wires=[[x, 18.2, .33] for x in (-1.9, -.95, .95, 1.9)])), (tree, .5, dict(rest=[-24.5, G, 9.5, 0, 0])), (hydrant, .95, dict(rest=[-50.3, -.47, -1.6, 0, 0]))):
    p = f(); print(p.name, p.triangles(), flush=True); o = p.build(M, 62 if p.name in ('Hydrant', 'Tree', 'Lamp') else 40); B.piece('ST_' + p.name, [o], weight=w, **k, **own)
if 'count' in sys.argv: raise SystemExit
B.run(samples=int(arg.get('s', 4)), ao=.55, ao_far=1.6, floor=False, cache=HERE + '/work/cache2')
