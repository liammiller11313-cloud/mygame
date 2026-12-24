"""coats.py: what hangs by the door, a child's raincoat, a winter coat, a work jacket with a scarf, and the boots on their tray under them."""
import numpy as np, soft as so
from soft import S, bump, PI, Frame, noise
from make import Grid
from stuff import *
WALL = Frame((13, 0, -7)) * Frame((0, 0, 0), (0, -PI / 2, 0))     # x along the wall, y up, z out of it
OUT = WALL.R @ np.array([0, 0, 1.])
HOOKS = (-1.3, .05, 1.3)

def interp(y, pts): p = np.asarray(sorted(pts), float); return np.interp(y, p[:, 0], p[:, 1])
def hanging(piece, name, x0, top, hem, wide, deep, look, seed, heavy=1., split=.10, lean=0., low=(12, 21), dens=1.):
    """The front and the two sides of a coat on a hook. wide, deep: [(height, half width / depth)]. It falls in folds that start at the hook. split: where the front closes, 0 is its middle."""
    H, W = 110, 150; y, q = np.meshgrid(np.linspace(top, hem, H), np.linspace(-1, 1, W), indexing='ij'); down = (top - y) / (top - hem); rng = np.random.default_rng(seed); w, d = so.blur(interp(y, wide), 3, 0), so.blur(interp(y, deep), 3, 0); a = q * 1.72     # 0 looks into the room, past +-90 degrees it goes back to the wall
    X, Z = np.sin(a) * np.abs(np.sin(a)) ** -.25 * w, np.cos(a) * np.abs(np.cos(a) + 1e-9) ** -.35 * d + .10
    # folds: each hangs from the hook, gets wider and deeper on its way down, and never quite reaches the next
    f = np.zeros_like(y)
    for i, c in enumerate(np.linspace(-.92, .92, 7) + rng.normal(0, .05, 7)): c_ = c * (.35 + .65 * S(down, 0, .35)) + .05 * np.sin(down * 4 + i); f += rng.uniform(.6, 1.2) * bump(q, c_, (.055 + .05 * down) * rng.uniform(.8, 1.25)) * S(down, rng.uniform(.05, .3), rng.uniform(.4, .8))
    amp = .165 * heavy; N2 = np.stack([np.sin(a) * d, np.cos(a) * w], -1); N2 /= np.maximum(np.linalg.norm(N2, axis=-1, keepdims=True), 1e-6); f = (f - .35 * S(down, .1, .6)) * amp; X = X + N2[..., 0] * f + lean * down; Z = Z + N2[..., 1] * f
    s = q - split - .06 * down + .012 * np.sin(down * 9); Z = Z + .035 * S(s, -.004, .004) * S(down, .03, .1); hem_y = .04 * so.line(q[0], 2.2, seed) + .05 * S(q[0], split - .01, split + .01) - .03 * np.abs(q[0]); Y = y + hem_y[None] * S(down, .75, 1.) + .02 * noise(np.stack([q * 2, down * 0, q * 0], -1), 1., seed) * down
    P = np.stack([X + x0, Y, np.maximum(Z, .035)], -1); P = facing(P, (0, 0, 1)); flip = P[0, 0, 0] > P[0, -1, 0]; P = so.folds(P, .04, .05, .035, .015, seed=seed, step=.12, spare=1.1); lu, lv = so.lengths(P); L, T = lu[-1], lv[-1]; o = [([(L * u, T * v), (L * (u + du * .5), T * (v + .05)), (L * (u + du), T * (v + .03))], .022 * heavy, .06) for u, v, du in ((.25, .30, .14), (.62, .27, .13), (.30, .45, .1), (.66, .52, .12), (.45, .2, .1))]; P = so.creases(P, o, most=.04)
    r, c = low; rows = np.unique(np.round(np.linspace(0, 1, r) ** .9 * (H - 1)).astype(int)); G = Grid(piece, name, WALL(P), rows, c, look, dens=dens, soft=(2, 1.5), info=dict(q=q if not flip else q[:, ::-1], down=down, split=split)); g = [G]
    # shut behind, above and below, in the dark: its lining
    line = lambda E: np.stack([E, np.stack([np.linspace(E[0, 0], E[-1, 0], W), E[:, 1], np.full(W, .035)], 1)]); side = np.stack([P[:, 0] * (1, 1, 0) + (0, 0, .035), P[:, -1] * (1, 1, 0) + (0, 0, .035)], 1)
    for k, (T, w, rr, cc) in enumerate(((side, (0, 0, -1), rows, 2), (line(P[-1]), (0, -1, 0), 2, G.c), (line(P[0]), (0, 1, 0), 2, G.c))):
        T2 = facing(T, w); cc = cc if np.isscalar(cc) or np.abs(T2[0, 0] - T[0, 0]).sum() < 1e-9 else sorted(W - 1 - np.asarray(cc)); g.append(Grid(piece, name + 'Lining%d' % k, WALL(T2), rr, cc, 'coat_lining', dens=.1, soft=0, N=np.broadcast_to(OUT * 0 + WALL.R @ np.array(w, float), T2.shape), size=(1.2, .8)))
    return g, P

def sleeve(piece, name, pts, r, look, twin=None, seed=0, dens=.9, cuff='coat_dark', low=(9, 9)):
    """an empty arm: a line and how thick it is along it, flat where nothing fills it, with creases at the elbow, and its open end"""
    pts = np.asarray(pts, float); n = 60; L = so.path(pts, n); t = np.linspace(0, 1, n); R = np.interp(t, np.linspace(0, 1, len(r)), r); T = so.tube(L, R, 30, up=(0, 0, 1), squash=.82); T = np.swapaxes(T, 0, 1); T = outward_c(T, L); T = so.folds(T, .03, .10, .035 * S(t, 0, .1)[:, None] * S(t, 1, .92)[:, None], .02, seed=seed, wrap=True, step=.10, spare=2., hold=(1, 1, 0, 0)); lu, lv = so.lengths(T); rng = np.random.default_rng(seed); o = [([(lu[-1] * u, lv[-1] * v), (lu[-1] * (u + .16), lv[-1] * (v + .025)), (lu[-1] * (u + .32), lv[-1] * v)], .02, .045) for u, v in zip(rng.uniform(.05, .6, 6), (.30, .40, .47, .54, .62, .2))]; T = so.creases(T, o, most=.03); T[:, -1] = T[:, 0]
    g = [Grid(piece, name, WALL(T), low[0], low[1], look, dens=dens, twin=twin, soft=(1.2, 1), wrap=True)]; E = T[-1]; core = np.broadcast_to(E[:-1].mean(0), E.shape); inn = np.stack([E, E * .82 + core * .18, core + (L[-2] - L[-1]) / np.linalg.norm(L[-2] - L[-1]) * .06]); inn = facing(inn, L[-1] - L[-3]); g.append(Grid(piece, name + 'In', WALL(inn), 3, low[1], cuff, dens=.5, twin=twin and twin + 'In', soft=0)); return g
def outward_c(T, L): n = so.normals(T); return T if (n * (T - L[:, None])).sum() > 0 else T[:, ::-1]
def studs(piece, name, P, q0, downs, r, look, first=None, thick=.03):
    """buttons, on the cloth as it hangs"""
    H, W = P.shape[:2]; N = so.normals(so.blur(P, 2)); g = []; a = np.linspace(0, 2 * PI, 25)
    for i, (q, d) in enumerate(zip(q0, downs)):
        u = (q + 1) / 2 * (W - 1); u = u if P[0, 0, 0] < P[0, -1, 0] else W - 1 - u; v = d * (H - 1); p, n = P[int(v), int(u)], N[int(v), int(u)]; s = np.cross((0, 1, 0), n); s /= np.linalg.norm(s); t = np.cross(n, s); T = np.stack([p + n * h + (s * np.cos(a)[:, None] + t * np.sin(a)[:, None]) * k for k, h in ((.006, thick), (r * .72, thick), (r, thick * .55), (r * .95, -.02))]); T = facing(T, n); T[:, -1] = T[:, 0]; nm = '%s%d' % (name, i); g.append(Grid(piece, nm, WALL(T), 4, 9, look, dens=1.2, twin=first or (name + '0' if i else None), soft=0, wrap=True, size=(r * 6, r * 1.5)))
    return g

def collar(piece, name, x0, y0, rx, rz, tall, look, z0=.30, open_=.36, dens=1., drop=.17, low=(4, 13), seed=0):
    """a collar turned down round nothing: it stands behind the hook, comes round to the front and falls open there in two tips"""
    a = np.linspace(open_, 2 * PI - open_, 100); fr = (np.cos(a) * .5 + .5) ** 1.5; L = so.path([(-.02, -.30), (.0, .0), (.03, .06), (.09, .04), (.17, -.40), (.21, -.85), (.20, -1.)], 30); P = np.stack([np.stack([x0 + np.sin(a) * (rx + o * tall * 1.15) * (1 + .25 * fr), y0 + h * tall * (1 + .15 * fr) - drop * fr, z0 + np.cos(a) * (rz + o * tall * .8)], 1) for o, h in L]); P[..., 2] = np.maximum(P[..., 2], .05); P = so.folds(outward(P, (x0, y0 - .2, z0)), .04, .03, .02, .01, seed=seed); return Grid(piece, name, WALL(P), [0, 5, 9, 16, 24, 29], low[1], look, dens=dens, soft=(1, 1.5))

def coat_a():
    """a child's raincoat, yellow, still wet"""
    p = 'LR_CoatA'; x = HOOKS[0]; b, P = hanging(p, 'ABody', x, 5.62, 3.42, [(5.62, .16), (5.45, .26), (5.2, .37), (4.9, .43), (4.2, .47), (3.42, .56)], [(5.62, .20), (5.3, .27), (4.8, .27), (3.42, .33)], 'rain', 101, .95, .06, .02); g = list(b)
    g += sleeve(p, 'ASleeveR', [(x + .16, 5.46, .20), (x + .31, 5.27, .23), (x + .45, 4.93, .27), (x + .55, 4.45, .27), (x + .56, 3.98, .31)], [.03, .135, .17, .17, .165, .175], 'rain_arm', seed=11, cuff='rain_in') + sleeve(p, 'ASleeveL', [(x - .16, 5.46, .20), (x - .31, 5.27, .23), (x - .44, 4.93, .26), (x - .50, 4.45, .30), (x - .43, 3.96, .38)], [.03, .135, .17, .17, .165, .175], 'rain_arm', twin='ASleeveR', seed=11, cuff='rain_in')
    # its hood, fallen forward off the hook
    n, m = 40, 60; a = np.linspace(0, 2 * PI, m + 1); t = np.linspace(0, 1, n); L = so.path([(x, 5.98, .40), (x + .01, 5.86, .43), (x + .02, 5.62, .47), (x + .03, 5.36, .50), (x + .03, 5.17, .47)], n); rx = np.interp(t, [0, .12, .35, .65, .88, 1], [.03, .17, .31, .37, .28, .02]); rz = np.interp(t, [0, .12, .35, .65, .88, 1], [.03, .12, .17, .185, .16, .02]); T = np.stack([np.stack([c[0] + np.sin(a) * u, np.full(m + 1, c[1]) + .05 * np.cos(2 * a) * s * (1 - s) * 4, c[2] + np.cos(a) * v], 1) for c, u, v, s in zip(L, rx, rz, t)]); T = outward_c(T, L); T = so.folds(T, .08, .08, .05 * np.sin(PI * t)[:, None], .03, wrap=True, seed=12, step=.10, spare=1.6); lu, lv = so.lengths(T); T = so.creases(T, [([(lu[-1] * u, .08), (lu[-1] * (u + .02), .35), (lu[-1] * (u - .02), .62)], .03, .05) for u in (.1, .28, .45, .62, .8, .93)], most=.04); T[:, -1] = T[:, 0]; g.append(Grid(p, 'AHood', WALL(T), 8, 11, 'rain_hood', dens=.95, soft=(1.2, 1.5), wrap=True))
    return g + studs(p, 'AStud', P, [.16, .175, .19, .20], [.18, .38, .58, .78], .06, 'rain_stud')
def coat_b():
    """a grown-up's winter coat, dark blue wool"""
    p = 'LR_CoatB'; x = HOOKS[1]; b, P = hanging(p, 'BBody', x, 5.80, 2.86, [(5.80, .17), (5.6, .25), (5.3, .37), (4.9, .43), (3.9, .47), (2.86, .55)], [(5.80, .20), (5.4, .29), (4.8, .30), (2.86, .36)], 'wool', 111, 1.1, .08, -.03, low=(13, 21)); g = list(b)
    g += sleeve(p, 'BSleeveR', [(x + .15, 5.62, .21), (x + .31, 5.42, .25), (x + .45, 5.0, .30), (x + .55, 4.2, .30), (x + .54, 3.42, .34)], [.03, .15, .19, .19, .18, .185], 'wool_arm', seed=21) + sleeve(p, 'BSleeveL', [(x - .15, 5.62, .21), (x - .31, 5.42, .25), (x - .46, 5.0, .28), (x - .55, 4.2, .33), (x - .50, 3.40, .40)], [.03, .15, .19, .19, .18, .185], 'wool_arm', twin='BSleeveR', seed=21)
    g.append(collar(p, 'BCollar', x, 5.80, .15, .13, .30, 'wool_collar', seed=3)); return g + studs(p, 'BStud', P, [.19, .20, .215, .225], [.24, .40, .56, .72], .068, 'wool_stud')
def coat_c():
    """a work jacket, brown canvas with a cord collar, and somebody's scarf round it"""
    p = 'LR_CoatC'; x = HOOKS[2]; b, P = hanging(p, 'CBody', x, 5.78, 3.46, [(5.78, .17), (5.6, .26), (5.3, .40), (4.9, .47), (4.0, .49), (3.46, .50)], [(5.78, .20), (5.4, .29), (4.8, .30), (3.46, .31)], 'duck', 121, .85, .03, .03); g = list(b)
    g += sleeve(p, 'CSleeveR', [(x + .16, 5.62, .21), (x + .33, 5.41, .25), (x + .48, 5.0, .29), (x + .57, 4.3, .29), (x + .55, 3.66, .34)], [.03, .16, .20, .20, .19, .185], 'duck_arm', seed=31) + sleeve(p, 'CSleeveL', [(x - .16, 5.62, .21), (x - .33, 5.41, .25), (x - .47, 5.0, .28), (x - .55, 4.3, .32), (x - .49, 3.62, .40)], [.03, .16, .20, .20, .19, .185], 'duck_arm', twin='CSleeveR', seed=31)
    # the scarf: over the hook and down both sides, one end longer
    N = so.normals(so.blur(P, 4)); H, W = P.shape[:2]; rng = np.random.default_rng(6); k = 0
    for i, (q0, q1, long, w) in enumerate(((-.16, -.27, .60, .15), (.20, .32, .83, .15))):
        n = 70; t = np.linspace(0, 1, n); path_ = []
        for s in t:
            q = q0 + (q1 - q0) * S(s, .1, .7) + .02 * np.sin(s * 7 + i); u = (q + 1) / 2 * (W - 1); u = u if P[0, 0, 0] < P[0, -1, 0] else W - 1 - u; v = s * long * (H - 1); path_.append(P[int(v), int(u)] + N[int(v), int(u)] * (.05 + .09 * (1 - S(s, .12, .4))))
        L = so.blur(np.array(path_)[:, None], 3, 0)[:, 0]; L = np.concatenate([[(x + (.03 if i else -.03), 6.05, .36), (x + (.10 if i else -.08), 6.00, .56)], L[3:]]); L = so.path(L, n); a = np.linspace(-1, 1, 25); wd = w * np.interp(t, [0, .12, .3, 1], [.55, .7, .9, 1.05]); T = np.stack([np.stack([c[0] + a * ww, np.full(25, c[1]) + .02 * a * (1 if i else -1), c[2] + .052 * np.sqrt(np.clip(1 - np.abs(a) ** 5, 0, 1)) + .022 * np.sin(a * 5 + s * 4) * (1 - a * a) - .045], 1) for c, ww, s in zip(L, wd, t)]); T = so.folds(facing(T, (0, 0, 1)), .06, .03, .02, .01, seed=40 + i, step=.08, hold=(1, 1, 1, 1)); g.append(Grid(p, 'Scarf%d' % i, WALL(T), 9, 6, 'scarf', dens=1.0, twin='Scarf0' if i else None, soft=(1.2, .8), size=(.36, 2.)))
        for j in range(4): q = T[-1, int(3 + j * 6)]; g.append(tassel_(p, 'Tie%d' % k, q + np.array([0, .02, 0]), (rng.normal(0, .06), -1, .02), (0, 0, 1), .22 * rng.uniform(.9, 1.1), .036, 'Tie0' if k else None, rng)); k += 1
    g.append(collar(p, 'CCollar', x, 5.78, .15, .13, .27, 'cord_collar', seed=5)); return g + studs(p, 'CStud', P, [.12, .13, .14], [.30, .52, .74], .055, 'brass_stud')
def tassel_(p, n, at, down, out, long, r, twin, rng):
    from throw import tassel
    g = tassel(p, n, at, down, out, long, r, twin, rng, 'scarf_tie'); q = WALL(g.P); return Grid(p, n, q, [0, 3, 8], 5, 'scarf_tie', dens=1., twin=twin, soft=0, wrap=True, size=(r * 6.3, long))

# ── the boots ────────────────────────────────────────────────────────────────
def boot(piece, name, F, look, tall, shaft, k=1., twin=None, mirror=False, sole=.10, toe=.62):
    """In slices from the sole up: the heel at the back, the toe that way (-z of F), the leg of it standing on the heel."""
    n = 40; a = np.linspace(0, 2 * PI, n + 1); H = [(0, .20, toe - .03, -.25), (sole * .5, .215, toe, -.265), (sole, .215, toe, -.265), (sole + .015, .195, toe - .035, -.245), (.17, .205, toe - .02, -.25), (.26, .205, toe - .06, -.25), (.33, .195, toe - .16, -.245), (.39, .185, .32, -.235), (.45, .178, .235, -.225), (.53, .172, .205, -.215), (.70, shaft, shaft + .01, -.22), (tall * .88, shaft + .01, shaft + .02, -.235), (tall, shaft + .025, shaft + .03, -.25)]; rows = []
    for y, w, zf, zb in H:
        c, h = (zf + zb) / 2, (zf - zb) / 2; ex = 2.3; u, v = np.cos(a), np.sin(a); narrow = 1 - .13 * bump(u, -.1, .4) * (y < .3); rows.append(np.stack([np.sign(v) * np.abs(v) ** (2 / ex) * w * narrow * k + (.03 * k * S(u, 0, 1) if y < .35 else 0), np.full(n + 1, y * k), -(c + np.sign(u) * np.abs(u) ** (2 / ex) * h) * k], 1))
    c = np.array([0, 0, 0.02 * k]); top = rows[-1]; rows += [np.stack([top[:, 0] * .84, top[:, 1] - .01 * k, (top[:, 2] - c[2]) * .84 + c[2]], 1), np.stack([top[:, 0] * .7, top[:, 1] - .28 * k, (top[:, 2] - c[2]) * .7 + c[2]], 1)]; m = len(rows); K = np.array(rows); fine = np.concatenate([np.stack([K[i] * (1 - t) + K[i + 1] * t for t in np.linspace(0, 1, 6, endpoint=False)]) for i in range(m - 1)] + [K[-1:]]); f2 = so.blur(fine, 1.1, .4, wrap=True); f2[:20] = fine[:20]; f2[-14:] = fine[-14:]; f2[:, -1] = f2[:, 0]; P = f2; P = P if (so.normals(P)[30:70] * (P[30:70] - np.array([0, .4 * k, -.1 * k]))).sum() > 0 else P[:, ::-1]
    if mirror: P = P * (-1, 1, 1)
    P[:, -1] = P[:, 0]; g = Grid(piece, name, F(P), [i * 6 for i in range(m)], 15, look, dens=1.35, twin=twin, mirror=mirror, soft=0, wrap=True, info=dict(h=np.repeat(P[..., :1] * 0, 1, -1)[..., 0] + (P[..., 1] / k), zz=-P[..., 2] / k, xx=P[..., 0] / k)); return g
def boots():
    p = 'LR_Boots'; g = []
    x, z = np.meshgrid(np.linspace(-1.8, 1.8, 80), np.linspace(.65, -.65, 40)); e = np.minimum(1.8 - np.abs(x), .65 - np.abs(z)); y = .035 + .10 * S(e, .13, .05) * S(e, -.01, .015) ; T = np.stack([x - .1, y, z + .85], -1); T = facing(T, (0, 1, 0)); g.append(Grid(p, 'Tray', WALL(T), [0, 1, 3, 5, 14, 25, 34, 36, 38, 39], [0, 1, 3, 5, 20, 40, 59, 74, 76, 78, 79], 'tray', dens=.55, soft=0))
    yel = lambda x, z, t, **k: boot(p, k.pop('n'), WALL * Frame((x, .04, z), (0, PI + t, 0)) * k.pop('lay', Frame()), 'boot_y', 1.0, .175, .86, sole=.09, toe=.56, **k)
    g.append(yel(-1.38, .72, .14, n='BootY1')); g.append(yel(-.80, .80, -.10, n='BootY2', twin='BootY1', mirror=True, lay=Frame((0, .165, .1), (0, 0, 1.48))))
    big = lambda x, z, t, **k: boot(p, k.pop('n'), WALL * Frame((x, .04, z), (0, PI + t, 0)), 'boot_b', 1.14, .19, 1., sole=.12, **k); g.append(big(.32, .74, .20, n='BootB1')); g.append(big(.92, .80, -.06, n='BootB2', twin='BootB1', mirror=True)); return g
