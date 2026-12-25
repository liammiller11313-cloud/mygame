"""The whole TOOLS set from nothing: S/venv/bin/python -I paint.py ; S/blender/venv/bin/python build.py    (build.sh does both; about ten minutes on two threads)."""
import sys, os; H = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [H]
import numpy as np, bake
def main(samples=6):
    bake.begin(); import pieces; B = bake.Set('TOOLS1', os.path.join(H, 'final'))
    for n in pieces.ALL: d = pieces.make(n); B.piece(n, d['objects'], weight=d['weight'], high=d['high'], alone=d['alone'], **d['more'])
    def touch(col, nor, met, rou, where):
        """The jar: what lies behind its glass is only a picture, the glass itself is smooth and a little green, with two bright stripes."""
        q = next(q for q in B.parts if q['name'] == 'jarwall'); me = q['o'].data; a = np.empty(len(me.polygons) * 6, np.float32); me.uv_layers['UV'].data.foreach_get('uv', a); m = bake._grow(bake._cover(a.reshape(-1, 3, 2), B.size, np.zeros(len(me.polygons), int))[0], 3) > 0
        N = nor[m] * 2 - 1; N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-6); lit = np.clip(N @ np.array((-.30, .55, .78)), 0, 1)[:, None] ** 2.2; c = col[m]; col[m] = np.clip(c * (.92, 1.02, .97) * (.16 + 1.25 * lit) + (.012, .020, .017), 0, 1); met[m] = 0; rou[m] = .07; flat = np.array((.5, .5, 1.)); nor[m] = nor[m] * .22 + flat * .78; return col, nor, met, rou
    B.run(samples=samples, ao=.55, ao_far=.40, touch=touch, cache=os.path.join(H, 'work', 'cache'))
if __name__ == '__main__': main()
