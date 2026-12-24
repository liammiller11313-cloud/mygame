"""build.py: the soft things of the living room, out of nothing.
    python build.py            both files, their pictures, pieces.json, the check
    python build.py 1 [quick]  the first file only; quick: fewer samples for the soft shadow
    python build.py 1 paint    the shapes as they are, painted again"""
import sys, os
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import numpy as np, make, importlib
from make import Book, say
[os.makedirs(os.path.join(HERE, d), exist_ok=True) for d in ('work', 'final', 'pics')]
def kept(name, files, make_):
    """shapes made before by the same lines are not made again"""
    import hashlib, pickle
    try: import numpy._core
    except ImportError:
        import numpy.core.multiarray, numpy.core.numeric; sys.modules.update({'numpy._core': np.core, 'numpy._core.multiarray': np.core.multiarray, 'numpy._core.numeric': np.core.numeric})
    h = hashlib.md5(b''.join(open(os.path.join(HERE, f), 'rb').read() for f in ('soft.py', 'stuff.py') + files)).hexdigest(); fn = os.path.join(HERE, 'work', name + '.pkl')
    if os.path.exists(fn):
        k, g, f = pickle.load(open(fn, 'rb'))
        if k == h: return g, f
    f = {}; g = make_(f); pickle.dump((h, g, f), open(fn, 'wb')); return g, f
def first():
    import couch, throw, chair
    b = Book('CLOTH1', os.path.join(HERE, 'final')); b.more = {'LR_Throw': dict(both=True)}; a, fa = kept('couch', ('couch.py',), couch.couch); c, _ = kept('throw', ('couch.py', 'throw.py'), lambda f: throw.throw() + throw.pillows(f)); d, _ = kept('chair', ('couch.py', 'chair.py'), lambda f: chair.armchair(f) + chair.floor_cushions(f)); return b.add(a, c, d)
def second():
    import floorwall as f, coats
    b = Book('CLOTH2', os.path.join(HERE, 'final')); b.more = {'LR_Curtain' + k: dict(hinge=[-12.38, 8.02, -2.5], axis=[0, 0, 1]) for k in ('L', 'R', 'LBlown', 'RBlown')}; return b.add(kept('floorwall', ('floorwall.py',), lambda _: f.rug() + f.mat() + f.curtains())[0], kept('coats', ('coats.py', 'throw.py'), lambda _: coats.coat_a() + coats.coat_b() + coats.coat_c())[0], kept('boots', ('coats.py',), lambda _: coats.boots())[0])
def main():
    a = sys.argv[1:]; which = [x for x in a if x in '12'] or ['1', '2']; quick = 'quick' in a
    from looks import LOOKS
    if 'try' in a:      # no Blender: into work/, for quick.py
        for w in which:
            b = {'1': first, '2': second}[w](); say('shapes'); b.place(); b.plain(); fn = os.path.join(HERE, 'work', b.name + '_ao.npy'); b.ao = np.load(fn) if 'ao' in a else np.ones((b.N, b.N)); b.paint(LOOKS, ss=1); b.save(os.path.join(HERE, 'work'))
        return
    import bake
    for w in which:
        bake.begin(2); b = {'1': first, '2': second}[w](); say('shapes'); b.place(); b.objects(); fn = os.path.join(HERE, 'work', b.name + '_ao.npy')
        if 'paint' in a and os.path.exists(fn): b.ao = np.load(fn)
        else: np.save(fn, b.shade(samples=8 if quick else 32, walls=WALLS[w], hide=('LR_CurtainLBlown', 'LR_CurtainRBlown')))
        b.paint(LOOKS); b.save(); b.write(); say('done')
FLOOR = ([(-30, 0, -30), (30, 0, -30), (30, 0, 30), (-30, 0, 30)], [(0, 1, 2, 3)])
WALLS = {'1': [FLOOR], '2': [FLOOR, ([(-13, 0, -40), (-13, 0, 40), (-13, 12, 40), (-13, 12, -40)], [(0, 1, 2, 3)]), ([(13, 0, -40), (13, 0, 3), (13, 12, 3), (13, 12, -40)], [(0, 1, 2, 3)])]}
if __name__ == '__main__': main()
