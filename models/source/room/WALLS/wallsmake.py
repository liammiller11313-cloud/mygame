"""Everything WALLS makes, from nothing:  <S>/blender/venv/bin/python build.py [1|2] [clay]
(the painted pictures first: <S>/venv/bin/python -I paint.py)"""
import sys, os, importlib
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, os.path.join(HERE, "tool")]
import bpy, bake, mats
def make(which, only=()):
    mod = importlib.import_module('pieces%s' % which); bake.begin(2); M = mats.make(os.path.join(HERE, 'paint')); out = []
    for f in mod.ALL:
        p = f()
        if only and p.name not in only: continue
        out.append((p, p.build(M))); print('%-14s %5d triangles' % (p.name, p.triangles()), flush=True)
    print('%-14s %5d' % ('all', sum(p.triangles() for p, _ in out))); return mod, out
if __name__ == '__main__':
    for w in [a for a in sys.argv[1:] if a in '12'] or ['1', '2']:
        mod, out = make(w); B = bake.Set('WALLS' + w, os.path.join(HERE, 'final'))
        for p, o in out: B.piece('LR_' + p.name, [o], weight=mod.WEIGHT.get(p.name, 1), alone=p.name in ('WindowSash', 'FrontDoor', 'ChainLink'), **p.more)
        B.run(samples=int(next((a[2:] for a in sys.argv if a.startswith('s=')), 8)))
