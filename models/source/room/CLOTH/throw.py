"""throw.py: what lies on the couch. The knitted throw slips off the right arm to the front; two pillows lean in the corners."""
import numpy as np, soft as so
from soft import S, bump, PI, Frame, noise
from make import Grid
from stuff import *
from couch import ARM, Z0, INNER, TOP
THICK = .085

def tassel(piece, name, at, down, out, long, r, twin, rng, look='fringe', dens=1.4):
    """a knot and what hangs from it"""
    at, down, out = (np.asarray(x, float) for x in (at, down, out)); down = down / np.linalg.norm(down); side = np.cross(down, out); side /= np.linalg.norm(side); out = np.cross(side, down); a = np.linspace(0, 2 * PI, 13); q = np.linspace(0, 1, 9); rr = r * np.interp(q, [0, .10, .20, .28, .6, 1], [.45, 1.0, .85, .62, 1.0, .75]); sway = side * rng.normal(0, .05) + out * rng.uniform(0, .05)
    P = np.stack([at + down * long * t + sway * t * t + (side * np.cos(a)[:, None] + out * np.sin(a)[:, None]) * k for t, k in zip(q, rr)]); P = outward(P, at + down * long * .5); P[:, -1] = P[:, 0]; return Grid(piece, name, P, [0, 1, 3, 8], 5, look, dens=dens, twin=twin, soft=0, wrap=True, size=(r * 2 * PI, long))

def throw():
    p = 'LR_Throw'; O = Frame((ARM, 0, Z0 + .6)); rng = np.random.default_rng(5); wide = 1.62
    L = so.path([(-.485, 1.40), (-.50, 1.60), (-.525, 1.86), (-.475, 2.10), (-.33, 2.32), (-.13, 2.415), (.08, 2.42), (.30, 2.34), (.47, 2.14), (.53, 1.88), (.52, 1.62), (.52, 1.3), (.545, 1.0), (.58, .74)], 150); n = np.gradient(L, axis=0); n = np.stack([-n[:, 1], n[:, 0]], 1); n /= np.linalg.norm(n, axis=1, keepdims=True); s = np.linspace(0, 1, 150); z = np.linspace(wide / 2, -wide / 2, 90)
    Q = np.zeros((90, 150, 3)); hang = S(s, .52, 1.); inner = S(s, .3, 0)
    for i, a in enumerate(z):
        # it has slid: the far end hangs lower at the front, and drifts that way
        low = 1 + hang * .10 * (-a / wide * 2) ; x = L[:, 0] + n[:, 0] * 0; y = np.where(s > .5, 2.0 - (2.0 - L[:, 1]) * low, L[:, 1]); zz = a * (1 - .07 * hang) - .13 * hang + .05 * inner + .02 * so.line(s, 5, 3)
        wave = hang * (.075 * np.sin(zz * 9.5 + .6 + 1.2 * s) + .035 * np.sin(zz * 17 + 2.)) + .02 * inner * np.sin(zz * 12); lift = .012 + .05 * hang + np.maximum(wave, -.055 - .0 * hang) + THICK
        Q[i] = np.stack([x + n[:, 0] * lift, y + n[:, 1] * lift, zz], 1)
    Q = facing(Q, (0, 1, 0)); Q = so.folds(Q, .05, .04, .05, .02, seed=8, step=.12, fine=.25, hold=(0, 0, 0, 0)); ls, lt = so.lengths(Q); rng2 = np.random.default_rng(3); c = lt[-1] / 2; m = ls[-1] * .47; Q = so.creases(Q, [([(m - .35, c + .3), (m, c + .22), (m + .4, c + .36)], .035, .09), ([(m - .1, c - .5), (m + .3, c - .35), (m + .7, c - .38)], .03, .09), ([(m - .5, c - .2), (m - .2, c - .12), (m + .15, c - .2)], .025, .08)], most=.05)
    # the edge goes round: it is as thick as a finger
    e = np.minimum.reduce([ls[None] * np.ones((90, 1)), (ls[-1] - ls)[None] * np.ones((90, 1)), lt[:, None] * np.ones(150), (lt[-1] - lt)[:, None] * np.ones(150)]); N = so.normals(so.blur(Q, 2)); Q0 = Q - N * THICK; Q = Q - N * (THICK * (1 - np.sqrt(1 - np.clip(1 - e / .07, 0, 1) ** 2)))[..., None]
    cols = [0, 3, 8, 16, 26, 36, 46, 55, 64, 73, 82, 91, 100, 110, 120, 130, 139, 145, 149]; g = [Grid(p, 'Knit', O(Q), [0, 4, 13, 22, 31, 40, 49, 58, 67, 76, 85, 89], cols, 'knit', dens=1.6, soft=(1.5, 2), hold=True, info=dict(ls=ls, lt=lt))]
    # its other side, for whoever looks under it
    K = g[0]; I = Grid(p, 'KnitIn', O(Q0), K.r, cols, 'knit', twin='Knit', mirror=True, soft=(1.5, 2)); g.append(I); R = O(Q); k = 0
    for col, way, fall in ((149, 1, .30), (0, -1, .24)):
        for i in np.linspace(5, 84, 12):
            i = int(i); at = R[i, col] - N[i, col] * THICK * .35; d = R[i, 148] - R[i, 135] if col else R[i, 1] - R[i, 14]; d = d / np.linalg.norm(d) + np.array([0, -1.2, 0]) + np.array([0, 0, rng.normal(0, .10)]); g.append(tassel(p, 'Tassel%d' % k, at - d / np.linalg.norm(d) * .03, d, N[i, col], fall * rng.uniform(.88, 1.1), .048, 'Tassel0' if k else None, rng)); k += 1
    return g

def pillow(p, F, size, thick, chop, seed, look, firsts, cordlook, dens=1.):
    """Two squares sewn together and filled: its sides go in, its corners stand out, and somebody has hit it in the middle of the top."""
    n = 56; u, v = np.meshgrid(np.linspace(-1, 1, n), np.linspace(-1, 1, n)); w = size / 2; pin = .05; X = u * w * (1 - pin * (1 - v ** 2) + .02 * v ** 2); Y = v * w * (1 - pin * (1 - u ** 2) + .02 * u ** 2); Y = Y - chop * S(v, .1, 1) * bump(u, 0, .42); r = np.clip((1 - u ** 2) * (1 - v ** 2), 0, 1); T = thick / 2 * r ** .42 * (.9 + .12 * bump(np.hypot(u, v + .2), 0, .6)); T = T * (1 - .30 * S(v, .2, .9) * bump(u, 0, .32)); rng = np.random.default_rng(seed); g = []; back = .02 * noise(np.stack([X, Y, 0 * X], -1), 1., seed)
    for k, side in ((0, -1), (1, 1)):
        P = np.stack([X, Y, side * T + back], -1); P = facing(P, (0, 0, side)); P = so.folds(P, .05, .05, .04 * np.minimum(r * 4, 1), .02, seed=seed + k, step=.13); a, b = (l[-1] for l in so.lengths(P)); ls = []
        for q in ((.02, .02), (a - .02, .02), (.02, b - .02), (a - .02, b - .02)): ls += so.fan(q, (a / 2, b / 2), 4, .30, .55, .022, .05, rng)
        for q0, q1, d in (((0, 0), (a, 0), (0, 1)), ((0, b), (a, b), (0, -1)), ((0, 0), (0, b), (1, 0)), ((a, 0), (a, b), (-1, 0))): ls += so.pucker(q0, q1, d, .13, .17, .012, .03, rng)
        ls += so.fan((a / 2, b * .97), (a / 2, b / 2), 5, .35, .6, .028, .07, rng); P = so.creases(P, ls, most=.045); g.append(Grid(p, p[3:] + 'F%d' % k, F(P), 9, 9, look, dens=dens * (1 if k == 0 else .6), soft=1.8, info=dict(lx=X if (P[0, 0, 0] < P[0, -1, 0]) else -X, ly=Y)))
    rim = np.concatenate([np.stack([X[0], Y[0]], 1), np.stack([X[1:, -1], Y[1:, -1]], 1), np.stack([X[-1, ::-1], Y[-1, ::-1]], 1)[1:], np.stack([X[::-1, 0], Y[::-1, 0]], 1)[1:]]); L = np.concatenate([rim, np.zeros((len(rim), 1))], 1); L[:, 2] = np.concatenate([back[0], back[1:, -1], back[-1, ::-1][1:], back[::-1, 0][1:]]); aw = L.copy(); aw[:, 2] = 0; m = (len(L) - 1) // 4; L = L * (1.012, 1.012, 1)
    for i in range(4): e = np.s_[i * m:(i + 1) * m + 1]; g += cord(p, p[3:] + 'Cord%d' % i, F(L[e]), .05, cordlook, firsts, away=aw[e] @ F.R.T, step=.24, strip=1.5, up=F.R @ np.array([0, 0, 1.]))
    return g

def pillows(firsts):
    a = Frame((-INNER / 2 + .74, TOP + .70, Z0 + .43), (.30, -.36, .09)); b = Frame((INNER / 2 - .72, TOP + .70, Z0 + .45), (.30, .34, -.12))
    return pillow('LR_PillowA', a, 1.5, .66, .10, 31, 'pillow_a', firsts, 'mustard_cord', .85) + pillow('LR_PillowB', b, 1.5, .62, .13, 37, 'pillow_b', firsts, 'cream_cord', .85)
