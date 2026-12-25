"""The whole BENCH set from nothing: sh build.sh (paint.py with a Python that has PIL, then this in Blender)."""
import os, sys; H = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [H, os.path.join(H, 'tool')]
import bake, bench
def crisp(col, nor, met, rou, where):
    """The last word on the pictures: a little more edge in the grain, as a photograph of wood has."""
    import numpy as np
    soft = col.copy()
    for ax in (0, 1): soft = (soft * 2 + np.roll(soft, 1, ax) + np.roll(soft, -1, ax)) / 4
    return np.clip(col + .55 * np.clip(col - soft, -.05, .05), 0, 1), nor, met, rou
def main(samples=6):
    bake.begin(); B = bake.Set('BENCH1', os.path.join(H, 'final'))
    for n, f in bench.ALL.items():
        d = f(); o = d.pop('objects'); w = d.pop('weight', 1.); a = d.pop('alone', False); d.setdefault('frame', 'bench'); B.piece(n, o, weight=w, alone=a, **d); print(n, sum(len(p.vertices) - 2 for x in o for p in x.data.polygons), flush=True)
    if 'count' in sys.argv: return
    if 'shape' in sys.argv: B._unwrap(); B._write(); return bake.check(B.folder, B.name)        # only the shapes, with the pictures that are there: right as long as nothing changed but what lies on a swatch
    B.run(samples=samples, ao=.55, ao_far=.9, floor=False, touch=crisp, cache=os.path.join(H, 'work', 'cache') if 'keep' in sys.argv else None)
if __name__ == '__main__': main()
