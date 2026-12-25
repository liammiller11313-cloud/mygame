"""The house and its yard from nothing:  <S>/blender/venv/bin/python build.py [clay] [only=House,Roof] [s=samples]
hbake.py is the living room's tool/bake.py with the names (ST_), the ground (-.5) and the check's eyes of this picture."""
import os, sys
H = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, H)
import bpy, hbake as bake, mats, house, yard
import numpy as np
ALL = dict(House=(house.house, 1.08), Roof=(house.roof, .72), Porch=(house.porch, .85), PorchLantern=(house.lantern, 1.3), Bench=(house.bench, 1.), Bushes=(None, 1.), Mailbox=(yard.mailbox, 2.6), Bicycle=(yard.bicycle, 1.3), Path=(yard.path, .75), Bin=(yard.bins, 1.05))
def bushes(M):
    """The simple bushes, each kind's picture taken from one with thousands of leaves; and the sprigs, whose leaves share three pictures."""
    V, F = yard.ico(2); out = yard.bed().all(M) + [q.build(M) for q in yard.berries().subs]; high = {}; first = {}; n = 0
    for i, row in enumerate(yard.ROWS):
        o = yard.core(row, i, V, F).build(M); s = row[2:]; o['unwrap'] = 'smart'; o['cage'] = .16; o['weight'] = 1.25; a, b = yard.thick(row, i, int(700 * row[1] ** 2)); high[o.name] = [a.build(M), b.build(M)]
        for h in high[o.name]: h['high'] = 1
        out.append(o)
        for j in range(max(2, round(row[1] * 3.75))):
            k = row[3]; name = 'Sprigs%d_%d' % (i, j); l = yard.leaves(row, i, j, 9, np.random.default_rng(100 * i + j), name).build(M); l['weight'] = 1.5
            if k in first: l['twin'] = first[k]
            else: first[k] = name
            out.append(l); n += len(l.data.polygons)
    return out, high
def make(only=()):
    bake.begin(2); M = mats.make(); out = []; total = 0
    for n, (f, w) in ALL.items():
        if only and n not in only: continue
        if n == 'Bushes': obs, high = bushes(M)
        else: obs, high = f().all(M), None
        t = sum(sum(len(q.vertices) - 2 for q in o.data.polygons) for o in obs); total += t; print('%-14s %5d triangles' % (n, t), flush=True); out.append((n, obs, high, w))
    print('%-14s %5d' % ('all', total)); return out
if __name__ == '__main__':
    o = dict(a.split('=', 1) for a in sys.argv[1:] if '=' in a); made = make(o['only'].split(',') if 'only' in o else ()); name = o.get('name', 'HOUSE1')
    B = bake.Set(name, os.path.join(H, o.get('to', 'final')))
    for n, obs, high, w in made: B.piece('ST_' + n, obs, weight=w, high=high)
    B.run(samples=int(o.get('s', 6)), ao=.55, ao_far=1.1, cache=os.path.join(H, 'work', 'cache') if 'cache' in sys.argv else None)
