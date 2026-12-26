"""What is pressed, riveted and painted on the skin, drawn flat: from each side, from above, from below, from the front. 80 dots to the stud."""
import numpy as np, math
from body import *
D = 80
rng = np.random.default_rng(76)
S1 = lambda x, a, b: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
def noise(shape, cell, seed, octaves=3):
    r = np.random.default_rng(seed); out = np.zeros(shape, np.float32); amp = 1.; tot = 0.
    for o in range(octaves):
        c = np.maximum(np.array(cell if hasattr(cell, '__len__') else (cell, cell), float) / 2 ** o, 1.); g = r.random((int(shape[0] / c[0]) + 3, int(shape[1] / c[1]) + 3)).astype(np.float32)
        y, x = np.arange(shape[0]) / c[0], np.arange(shape[1]) / c[1]; iy, ix = y.astype(int), x.astype(int); fy, fx = y - iy, x - ix; fy = (fy * fy * (3 - 2 * fy))[:, None]; fx = (fx * fx * (3 - 2 * fx))[None]
        a = g[np.ix_(iy, ix)] * (1 - fx) + g[np.ix_(iy, ix + 1)] * fx; b = g[np.ix_(iy + 1, ix)] * (1 - fx) + g[np.ix_(iy + 1, ix + 1)] * fx; out += (a * (1 - fy) + b * fy).astype(np.float32) * amp; tot += amp; amp *= .5
    return out / tot
class Sheet:
    """u to the right (z, or x for the front), v upward."""
    def __init__(s, u0, u1, v0, v1, seed=0):
        s.u0, s.v0 = u0, v0; s.w, s.h = int((u1 - u0) * D), int((v1 - v0) * D); s.high = np.zeros((s.h, s.w), np.float32); s.dirt = np.zeros_like(s.high); s.wear = np.zeros_like(s.high); s.tone = np.ones_like(s.high); s.col = np.zeros((s.h, s.w, 3), np.float32); s.seed = seed
    def win(s, u0, u1, v0, v1, pad=.12):
        a, b = max(int((u0 - pad - s.u0) * D), 0), min(int((u1 + pad - s.u0) * D) + 1, s.w); c, d = max(int((v0 - pad - s.v0) * D), 0), min(int((v1 + pad - s.v0) * D) + 1, s.h)
        if b <= a or d <= c: return None
        U, V_ = np.meshgrid(s.u0 + (np.arange(a, b) + .5) / D, s.v0 + (np.arange(c, d) + .5) / D); return (slice(c, d), slice(a, b)), U, V_
    def grid(s): return np.meshgrid(s.u0 + (np.arange(s.w) + .5) / D, s.v0 + (np.arange(s.h) + .5) / D)
    def seam(s, P, w=.028, deep=.014, dirt=.8, closed=False):
        """A joint between two sheets along a line of points."""
        P = [np.asarray(p, float) for p in P]; P = P + [P[0]] if closed else P
        for p, q in zip(P[:-1], P[1:]):
            r = s.win(min(p[0], q[0]), max(p[0], q[0]), min(p[1], q[1]), max(p[1], q[1]))
            if r is None: continue
            k, U, V_ = r; d = q - p; L = max(np.dot(d, d), 1e-9); t = np.clip(((U - p[0]) * d[0] + (V_ - p[1]) * d[1]) / L, 0, 1); x = np.hypot(U - p[0] - t * d[0], V_ - p[1] - t * d[1])
            s.high[k] = np.minimum(s.high[k], -deep * (1 - S1(x, w * .45, w))); s.dirt[k] = np.maximum(s.dirt[k], dirt * (1 - S1(x, w * .5, w * 1.9)))
        return s
    def rivets(s, P, step=.26, r=.036, up=.012, off=0., closed=False, dirt=.45):
        P = [np.asarray(p, float) for p in P]; P = P + [P[0]] if closed else P
        for p, q in zip(P[:-1], P[1:]):
            d = q - p; l = np.linalg.norm(d); n = max(1, int(round(l / step))); d /= max(l, 1e-9); m = np.array([-d[1], d[0]]) * off
            for i in range(n): s.dot(p + d * (i + .5) * l / n + m, r, up, dirt)
        return s
    def dot(s, c, r=.036, up=.012, dirt=.45):
        k = s.win(c[0] - r, c[0] + r, c[1] - r, c[1] + r, r * 1.2)
        if k is None: return s
        k, U, V_ = k; x = np.hypot(U - c[0], V_ - c[1]) / r; s.high[k] = np.where(x < 1.35, np.where(x < 1, up * np.sqrt(np.maximum(1 - x * x, 0)) + 0 * x, np.minimum(s.high[k], -.003)), s.high[k]); s.dirt[k] = np.maximum(s.dirt[k], dirt * np.clip(1 - abs(x - 1.15) / .5, 0, 1)); s.wear[k] = np.maximum(s.wear[k], .22 * (x < .9)); return s
    def panel(s, u0, u1, v0, v1, r=.12, screws=.32, inset=.075, w=.026, deep=.013, tone=None, rr=.03, up=.007):
        L = rounded([(u0, v0), (u1, v0), (u1, v1), (u0, v1)], r, 5); s.seam(L, w, deep, closed=True)
        if tone is not None: s.tint(L, tone)
        if screws: s.rivets(rounded([(u0 + inset, v0 + inset), (u1 - inset, v0 + inset), (u1 - inset, v1 - inset), (u0 + inset, v1 - inset)], 0), screws, rr, up, closed=True)
        return s
    def inside(s, L):
        L = np.asarray(L); r = s.win(L[:, 0].min(), L[:, 0].max(), L[:, 1].min(), L[:, 1].max())
        if r is None: return None, None
        k, U, V_ = r; m = np.zeros(U.shape, bool); n = len(L)
        for i in range(n):
            (x1, y1), (x0, y0) = L[i], L[i - 1]
            if y0 == y1: continue
            m ^= ((y1 > V_) != (y0 > V_)) & (U < (x0 - x1) * (V_ - y1) / (y0 - y1) + x1)
        return k, m
    def tint(s, L, f): k, m = s.inside(L); (s.tone.__setitem__(k, np.where(m, s.tone[k] * f, s.tone[k])) if k else 0); return s
    def fill(s, L, c, a=1., worn=0.):
        k, m = s.inside(L)
        if k and worn:                                                          # letters and stripes go before the paint under them does
            y, x = k; f, g = s.flake(); q = f[k] * .62 + g[k] * .38; a_ = np.where(m, S1(q, 1.02 - worn, 1.0 - worn), 0)[..., None]; s.col[k] = s.col[k] * (1 - a_) + np.array(c, np.float32) * a_ * (.90 + .16 * g[k][..., None])
        elif k: s.col[k] = np.where(m[..., None], s.col[k] * (1 - a) + np.array(c, np.float32) * a, s.col[k])
        return s
    def flake(s):
        if not hasattr(s, '_f'): s._f = (noise((s.h, s.w), 14, s.seed + 90, 4), noise((s.h, s.w), 110, s.seed + 91, 3))
        return s._f
    def box(s, u0, u1, v0, v1, c, a=1., worn=0.): return s.fill([(u0, v0), (u1, v0), (u1, v1), (u0, v1)], c, a, worn)
    def scratch(s, u0, u1, v0, v1, n, seed, l=(.15, .7), lean=0.):
        """Thin bright lines where things have been dragged past."""
        r = np.random.default_rng(seed)
        for _ in range(n):
            p = np.array([r.uniform(u0, u1), r.uniform(v0, v1)]); t = lean + r.normal(0, .35); q = p + np.array([math.cos(t), math.sin(t)]) * r.uniform(*l); k = s.win(min(p[0], q[0]), max(p[0], q[0]), min(p[1], q[1]), max(p[1], q[1]), .03)
            if k is None: continue
            k, U, V_ = k; e = q - p; t = np.clip(((U - p[0]) * e[0] + (V_ - p[1]) * e[1]) / np.dot(e, e), 0, 1); x = np.hypot(U - p[0] - t * e[0], V_ - p[1] - t * e[1]); m = (1 - S1(x, .006, .016)) * np.sin(np.pi * np.clip(t, .05, .95)) * r.uniform(.4, 1); s.wear[k] = np.maximum(s.wear[k], m * .8); s.high[k] -= m * .003
        return s
    def patch(s, u0, u1, v0, v1, c):
        """A mended place: a sheet laid over, its paint newer than the rest."""
        L = rounded([(u0, v0), (u1, v0), (u1, v1), (u0, v1)], .1); k, m = s.inside(L); s.high[k] += m * .012; s.col[k] = np.where(m[..., None], np.array(c, np.float32), s.col[k]); s.seam(L, .02, .006, .7, True); return s.rivets(rounded([(u0 + .08, v0 + .08), (u1 - .08, v0 + .08), (u1 - .08, v1 - .08), (u0 + .08, v1 - .08)], 0), .2, .032, .011, closed=True)
    def ring(s, c, r0, r1, col=None, deep=0.):
        k, U, V_ = s.win(c[0] - r1, c[0] + r1, c[1] - r1, c[1] + r1); x = np.hypot(U - c[0], V_ - c[1]); m = (x > r0) & (x < r1)
        if col is not None: s.col[k] = np.where(m[..., None], np.array(col, np.float32), s.col[k])
        if deep: s.high[k] = np.where(m, np.minimum(s.high[k], -deep), s.high[k]); s.dirt[k] = np.where(m, .8, s.dirt[k])
        return s
    def run(s, axis='down', length=1.2, seed=1):
        """What the rain (down) or the wind (aft) has drawn out of the seams."""
        src = s.dirt.copy(); n = noise((s.h, s.w), (4000, 5) if axis == 'down' else (5, 4000), seed, 2); n2 = noise((s.h, s.w), (60, 9) if axis == 'down' else (9, 60), seed + 1, 2); src = src * S1(n * .6 + n2 * .4, .50, .72); k = math.exp(-1 / (length * D)); out = np.zeros_like(src)
        if axis == 'down':
            a = np.zeros(s.w, np.float32)
            for i in range(s.h - 1, -1, -1): a = np.maximum(a * k, src[i]); out[i] = a
        else:
            a = np.zeros(s.h, np.float32)
            for i in range(s.w): a = np.maximum(a * k, src[:, i]); out[:, i] = a
        s.streak = out; return s
OLIVE, DARK, LIGHT, SHADE = (np.array(rgb(*c), np.float32) for c in ((78, 85, 54), (52, 57, 38), (90, 97, 64), (70, 76, 48)))
AMBER, YELLOW, BLACK, WHITE, RED, FRAME = (np.array(rgb(*c), np.float32) for c in ((222, 144, 46), (222, 178, 44), (24, 24, 25), (222, 221, 212), (178, 34, 30), (33, 36, 27)))
PRIMED = np.array(rgb(128, 126, 92), np.float32)
line_dark = lambda z: min(bot(z) + .56 * (1 - max(z - 9.5, 0) / 2.6) ** .7, 3.97 if z < -9 else 99) if z < 12.05 else 0.
def side(sx):
    s = Sheet(-13, 27, 2, 15, 3 + sx); U, V_ = s.grid(); z = U[0]; s.col[:] = OLIVE
    # each piece of sheet took the paint a little differently
    ld = np.array([line_dark(q) for q in z]); w = noise((s.h, s.w), 30, 5) * .05 - .025; m = V_ < ld[None] + w; s.col[m] = DARK
    # ── nose and cockpit ──
    s.seam([(-7.60, 2.6), (-7.60, 6.05)]).rivets([(-7.60, 2.7), (-7.60, 6.05)], off=.10).rivets([(-7.60, 2.7), (-7.60, 6.05)], off=-.10)
    s.seam([(-11.9, 6.08), (-7.6, 6.08)], dirt=.6).rivets([(-11.7, 5.99), (-7.7, 5.99)], .24, .03, .008); s.seam([(-11.25, 4.05), (-7.6, 3.78)]).rivets([(-11.15, 4.15), (-7.7, 3.88)], .26)
    s.panel(-10.75, -8.25, 4.95, 5.85, .14, .42, .10, tone=1.04, rr=.045, up=.006); s.panel(-10.45, -9.5, 3.99 + .22, 4.28, .03, 0) if False else None
    s.panel(-6.98, -3.92, 3.42, 9.02, [.22, .22, .32, .32], 0, w=.045, deep=.022).rivets(rounded([(-6.86, 3.54), (-4.04, 3.54), (-4.04, 6.05), (-6.86, 6.05)], 0), .27, .032, .009, closed=True)
    s.seam([(-7.4, 3.08), (5.2, 3.08)], dirt=.7).rivets([(-7.35, 3.17), (5.2, 3.17)], .27).rivets([(-7.35, 2.98), (5.2, 2.98)], .27); s.seam([(-7.5, 9.04), (5.2, 9.04)]).rivets([(-7.4, 9.13), (5.2, 9.13)], .27).rivets([(-6.9, 8.84 + .13), (5.2, 8.97)], .27) if True else None
    s.rivets([(-3.72, 3.2), (-3.72, 8.9)], .26); s.rivets([(-7.18, 3.2), (-7.18, 8.95)], .26)
    # ── cabin ──
    if sx > 0:
        s.panel(DZ[0], DZ[1], 3.5, 8.4, .20, 0, w=.05, deep=.024, tone=1.03).rivets(rounded([(-3.36, 3.64), (1.66, 3.64), (1.66, 8.26), (-3.36, 8.26)], 0), .30, .034, .010, closed=True)
        s.seam([(-3.3, 6.72), (1.6, 6.72)], .06, .010, .3).seam([(-3.3, 4.98 - .06), (1.6, 4.92)], .05, .008, .3)
        s.rivets([(1.98, 3.2), (1.98, 8.9)], .26); s.panel(2.35, 4.45, 4.95, 6.35, .14, .42, .10, tone=.96, rr=.045, up=.006); s.rivets([(4.72, 3.2), (4.72, 8.95)], .26); s.seam([(2.1, 6.75), (4.7, 6.75)]).rivets([(2.1, 6.85), (4.7, 6.85)], .26)
    else:
        s.rivets(rounded([(-3.62, 3.52), (-3.62, 8.44)], 0) if False else [(-3.62, 8.35), (-3.62, 3.55)], .22, .032, .010)
        s.rivets([(4.9, 3.2), (4.9, 8.9)], .26)
    # ── what the years have done: sheets that were changed, a mended place, scratches at the doors ──
    r = np.random.default_rng(40 + sx)
    for q in ((-11.9, -7.6, 3.9, 6.08), (-7.6, -6.98, 2.5, 9.0), (-3.9, -3.5, 2.5, 9.0), (1.98, 4.72, 3.08, 6.75), (1.98, 4.72, 6.75, 9.04), (5.3, 8.95, 2.5, 6.1), (8.95, 10.75, 4, 9.6), (5.3, 8.95, 8.3, 9.6), (14.6, 16.6, 6.8, 9.8), (18.6, 20.6, 6.8, 9.8), (22.8, 25, 6.8, 9.6), (-3.35, -.62, 9.8, 11.12), (2.05, 4.8, 9.8, 11.12), (-7.4, 5.3, 9.04, 9.6)): s.tint([(q[0], q[2]), (q[1], q[2]), (q[1], q[3]), (q[0], q[3])], r.uniform(.86, 1.10))
    s.patch(*((7.35, 8.35, 4.85, 5.65) if sx < 0 else (-6.3, -5.3, 4.86, 5.5)), (OLIVE * .5 + PRIMED * .5)); s.patch(11.3, 12.2, 7.75, 8.35, DARK * 1.25)
    s.scratch(-6.9, -4.0, 3.5, 6.0, 26, 60 + sx, lean=.2); s.scratch(-4.4, -3.5, 3.2, 8.2, 30, 62 + sx, (.1, .45), 1.2); s.scratch(-8.5, 5, 2.9, 3.6, 60, 64 + sx, (.2, 1.0), 0.); s.scratch(-11, -7.6, 3.8, 6.0, 22, 66 + sx); s.scratch(-3.4, 1.7, 3.6, 8.3, 40, 68 + sx, (.1, .6)); s.scratch(5.4, 12, 4.5, 9, 30, 70 + sx)
    # ── tail cone: the place for the letters (z 5.3 to 8.7, y 6.6 to 7.7) stays plain ──
    s.seam([(5.4, 8.25), (12.8, 8.75)]).rivets([(5.5, 8.35), (12.8, 8.85)], .27).rivets([(5.5, 8.15), (12.8, 8.65)], .27); s.seam([(5.4, 6.05), (10.5, 6.95)]).rivets([(5.5, 6.15), (10.4, 7.03)], .27)
    for q in (8.95, 10.75): s.seam([(q, 3.5), (q, 9.6)]).rivets([(q + .1, 3.5), (q + .1, 9.6)], .26).rivets([(q - .1, 3.5), (q - .1, 9.6)], .26)
    s.rivets([(6.9, 3.2), (6.9, 6.25)], .26); s.seam([(5.9, bot(5.9) + .62), (12.4, bot(12.4) + .5)]).rivets([(5.9, bot(5.9) + .73), (12.3, bot(12.3) + .61)], .27)
    if sx > 0:                                                                  # the filler with its cap
        s.panel(5.75, 6.65, 4.75, 5.65, .2, 0, tone=1.05); s.ring((6.2, 5.2), .25, .29, YELLOW); s.ring((6.2, 5.2), .19, .215, None, .012); s.seam([(6.08, 5.2), (6.32, 5.2)], .035, .02)
    else:                                                                       # vents
        for k in range(5): s.seam([(5.75, 4.85 + .13 * k), (6.6, 4.85 + .13 * k)], .05, .03, 1.)
        s.panel(5.6, 6.75, 4.7, 5.55, .1, .3)
    s.panel(9.25, 10.45, 7.45, 8.25, .12, .36, tone=.95)
    # ── boom ──
    for q in (12.9, 14.6, 16.6, 18.6, 20.6, 22.8): s.rivets([(q - .20, 6.8), (q - .20, 9.8)], .21, .032).rivets([(q + .20, 6.8), (q + .20, 9.8)], .21, .032).rivets([(q, 6.8), (q, 9.8)], .21, .032)
    for q0, q1 in ((13.1, 14.4), (16.8, 18.4), (20.8, 22.6), (23.0, 24.8)): s.rivets([(q0, boom_y(q0) + .42), (q1, boom_y(q1) + .42)], .24, .03).rivets([(q0, boom_y(q0) - .42), (q1, boom_y(q1) - .42)], .24, .03)
    s.panel(21.0, 22.3, 8.1, 8.75, .12, .36, tone=1.05); s.panel(13.2, 14.3, 7.7, 8.4, .1, .33, tone=.96) if sx < 0 else None
    q = (V_ > 6.8) & (V_ < 9.75)
    for k, c in enumerate((YELLOW, BLACK, YELLOW)): s.col[q & (U >= 18.95 + .45 * k) & (U < 19.40 + .45 * k)] = c
    # ── fin: ribs, the skin behind the hinge a shade darker ──
    t = (V_ - 9.27) / 4.28; le, te = 21.02 + 2.48 * t, 25.10 + .65 * t; hinge = le + (te - le) * .60; s.col[(V_ > 9.75) & (U > hinge) & (U < 26)] = SHADE
    for y in (9.72, 10.62, 11.55, 12.45, 13.3):
        k = (y - 9.27) / 4.28; a, b, h = 21.02 + 2.48 * k, 25.10 + .65 * k, 0; h = a + (b - a) * .58; s.rivets([(a + .3, y), (h, y)], .24, .03); s.rivets([(h + .35, y), (b - .1, y)], .24, .028)
    s.rivets([(21.02 + .34 + .15, 9.6), (23.5 + .32, 13.4)], .24, .03); s.panel(23.55, 24.75, 11.95, 12.55, .2, .3) if sx > 0 else None
    # ── cowling: doors of sheet with quick locks ──
    s.seam([(-4.9, 9.80), (4.8, 9.80)]).rivets([(-4.7, 9.71), (4.6, 9.71)], .26); s.seam([(-4.5, 11.12), (4.4, 11.12)]).rivets([(-4.4, 11.22), (4.3, 11.22)], .27)
    for q in (-3.35, -.62, 2.05): s.seam([(q, 9.8), (q, 11.12)], .034, .018).rivets([(q + .1, 9.85), (q + .1, 11.1)], .25)
    s.panel(-.25, 1.75, 10.0, 10.95, .14, .36, .09, tone=1.05); s.panel(2.35, 3.6, 10.1, 10.9, .12, .36, .09, tone=.95)
    # ── paint: stripe, arrow at the handle, small signs, dark beds under the lamps ──
    if sx > 0: s.box(-11.2, 5.0, 4.35, 4.75, AMBER, worn=.31)
    else: s.box(-11.2, -3.51, 4.35, 4.75, AMBER, worn=.31)
    if sx > 0: life_ring(s, -.85, 5.8)
    s.fill([(-4.62 - .32, 5.30), (-4.62 + .10, 5.30), (-4.62 + .10, 5.24), (-4.62 + .28, 5.35), (-4.62 + .10, 5.46), (-4.62 + .10, 5.40), (-4.62 - .32, 5.40)], YELLOW)
    if sx > 0: s.fill([(.78, 5.56), (1.35, 5.56), (1.35, 5.50), (1.55, 5.61), (1.35, 5.72), (1.35, 5.66), (.78, 5.66)], YELLOW)
    s.fill([(-8.95, 3.98), (-8.55, 3.98), (-8.75, 4.30)], RED) if False else None
    s.fill(rounded([(-3.36, 8.60), (1.66, 8.60), (1.66, 8.82), (-3.36, 8.82)], .04), FRAME * .8); s.fill(rounded([(14.64, 8.23), (16.56, 8.23), (16.56, 8.445), (14.64, 8.445)], .04), FRAME * .8)
    if sx < 0: s.fill(rounded([(-3.41, 3.045), (1.71, 3.045), (1.71, 3.215), (-3.41, 3.215)], .04), FRAME * .8)
    s.fill(rounded([(24.40, 10.32), (24.65, 10.32), (24.65, 11.68), (24.40, 11.68)], .03), FRAME * .8)
    # warning bands before the tail rotor's sweep, a red ring on the boom's end
    s.wear += .0; bumps(s, 11 + sx); return s.run('down', 1.0, 7 + sx)
DZ = (-3.5, 1.8)
RESCUE = np.array(rgb(226, 92, 30), np.float32)
def life_ring(s, u, v):
    """A life ring on a white plate: the sign of rescue that belongs to nobody. (The red cross is a protected emblem, and not a game's to paint.) Its bands stand
    on the slant and its hole has a dark edge as the outside has: with the bands upright, or without that edge, there is a cross in it from far away."""
    L = rounded([(u - .8, v - .8), (u + .8, v - .8), (u + .8, v + .8), (u - .8, v + .8)], .05); k, U, V_ = s.win(u - .8, u + .8, v - .8, v + .8); x, y = U - u, V_ - v; r = np.hypot(x, y); on = lambda q, e: S1(q, e + .007, e - .007)[..., None]
    c = np.broadcast_to(WHITE, U.shape + (3,)); lay = lambda c, d, m: c * (1 - m) + d * m
    c = lay(c, FRAME, on(r, .665)); c = lay(c, RESCUE, on(r, .62)); c = lay(c, WHITE, on(np.minimum(abs(x - y), abs(x + y)) * .7071, .12) * on(r, .62)); c = lay(c, FRAME, on(r, .415)); c = lay(c, WHITE, on(r, .37))
    f, g = s.flake(); _, m = s.inside(L); m = np.where(m, S1(f[k] * .62 + g[k] * .38, .69, .67), 0)[..., None]; s.col[k] = s.col[k] * (1 - m) + c * m * (.90 + .16 * g[k][..., None])
def bumps(s, seed):
    """Thin sheet is never flat: it sinks a hair between the ribs."""
    s.high += (noise((s.h, s.w), (75, 90), seed, 2) - .5) * .030; s.tone *= 1 + (noise((s.h, s.w), 160, seed + 9, 2) - .5) * .16
def slid():
    """The slid door, seen from the left: its own sheet (z, y)."""
    s = Sheet(1.5, 5.3, 3.1, 8.8, 9); s.col[:] = OLIVE; s.box(1.5, 5.3, 4.35, 4.75, AMBER, worn=.31); life_ring(s, 3.41, 5.8)
    s.rivets(rounded([(1.95, 3.60), (4.86, 3.60), (4.86, 8.36), (1.95, 8.36)], .1), .255, .036, .012, closed=True); s.seam(rounded([(2.08, 3.74), (4.73, 3.74), (4.73, 4.98 - .72), (2.08, 4.26)], .12), .06, .016, .5, True) 
    s.seam([(2.08, 6.74), (4.73, 6.74)], .05, .012, .4); s.fill([(2.0, 5.50), (2.0 + .06, 5.50)], YELLOW) if False else None; bumps(s, 31); s.scratch(1.9, 2.9, 3.6, 8.2, 34, 80, (.1, .5), .4); s.scratch(2.0, 4.9, 3.5, 4.4, 20, 81); s.scratch(2, 4.9, 4.4, 8.3, 22, 82); s.wear[:, : int(.45 * D)] += .25; return s.run('down', .8, 41)
def top_():
    s = Sheet(-13, 27, -4, 4, 21); U, X = s.grid(); s.col[:] = OLIVE; s.tone *= 1.05
    for q in (-7.05, -5.5, -3.65, 1.98, 5.0, 6.9, 8.95, 10.75): s.seam([(q, -3.5), (q, 3.5)]).rivets([(q - .1, -3.5), (q - .1, 3.5)], .27).rivets([(q + .1, -3.5), (q + .1, 3.5)], .27)
    for x in (-2.86, 2.86): s.rivets([(-7.3, x), (5.2, x)], .27).seam([(-7.3, x * 1.03), (5.2, x * 1.03)])
    for q in (12.9, 14.6, 16.6, 18.6, 20.6, 22.8): [s.rivets([(q + d, -1.4), (q + d, 1.4)], .21, .032) for d in (-.2, 0, .2)]
    q = abs(X) < 1.6
    for k, c in enumerate((YELLOW, BLACK, YELLOW)): s.col[q & (U >= 18.95 + .45 * k) & (U < 19.40 + .45 * k)] = c
    n = noise((s.h, s.w), 3, 4, 1)                                             # rough black where a mechanic stands
    for a in (-1, 1):
        L = rounded([(-7.0, a * .55), (-5.2, a * .55), (-5.2, a * 2.55), (-7.0, a * 2.55)], .2); k, m = s.inside(L); s.col[k] = np.where(m[..., None], FRAME * .9, s.col[k]); s.high[k] += m * n[k] * .010
        L = rounded([(-4.7, a * 2.68), (4.6, a * 2.68), (4.6, a * 3.05), (-4.7, a * 3.05)], .08); k, m = s.inside(L); s.col[k] = np.where(m[..., None], FRAME * .9, s.col[k]); s.high[k] += m * n[k] * .010
    s.panel(-3.0, -.9, -.9, .9, .15, .4); s.panel(-2.6 + 3.9, 3.0, -1.2, 1.2, .15, .4); bumps(s, 51); return s.run('aft', 1.2, 53)
def belly():
    s = Sheet(-13, 27, -4, 4, 22); U, X = s.grid(); s.col[:] = DARK; s.col[U > 12.3 - .9 * (X / 1.4) ** 2] = OLIVE; w = noise((s.h, s.w), 40, 6)
    for q in (-10.4, -8.9, -7.5, -5.9, -3.4, -1.2, 1.5, 3.4, 5.3, 6.9, 8.95, 10.75): s.seam([(q, -3.6), (q, 3.6)]).rivets([(q - .1, -3.6), (q - .1, 3.6)], .27).rivets([(q + .1, -3.6), (q + .1, 3.6)], .27)
    for x in (-1.75, 1.75): s.seam([(-10.4, x), (10.7, x * .8)]).rivets([(-10.4, x + .1), (10.7, x * .8 + .1)], .27)
    s.panel(-7.0, -6.1, .5, 1.5, .1, .3); s.panel(-3.0, -1.6, .3, 1.5, .15, .33); s.panel(1.9, 3.1, -1.4, .2, .15, .33); s.panel(-5.6, -4.8, -1.4, -.2, .1, .3); s.panel(7.2, 8.6, -.6, .6, .15, .33)
    for q in (12.9, 14.6, 16.6, 18.6, 20.6, 22.8): [s.rivets([(q + d, -1.4), (q + d, 1.4)], .21, .032) for d in (-.2, 0, .2)]
    for a, b in ((-1.45, -.7), (2.4, -.6), (.2, 1.2), (4.4, .3)): s.ring((a, b), 0, .05, None, .03)
    q = abs(X) < 1.6
    for k, c in enumerate((YELLOW, BLACK, YELLOW)): s.col[q & (U >= 18.95 + .45 * k) & (U < 19.40 + .45 * k)] = c
    bumps(s, 61); return s.run('aft', 2.2, 63)
def front():
    s = Sheet(-4, 4, 2, 15, 23); X, Y = s.grid(); s.col[:] = OLIVE; w = noise((s.h, s.w), 30, 8) * .05; s.col[Y < 3.95 + w] = DARK
    s.seam([(-2.4, 6.12), (2.4, 6.12)]).rivets([(-2.4, 6.02), (2.4, 6.02)], .25); s.seam([(-2.8, 3.95), (2.8, 3.95)]).rivets([(-2.8, 4.05), (2.8, 4.05)], .25); s.seam([(0, 4.0), (0, 6.1)]).rivets([(.09, 4.1), (.09, 6.0)], .25).rivets([(-.09, 4.1), (-.09, 6.0)], .25)
    s.seam([(-2.4, 9.80), (2.4, 9.80)]); s.rivets([(-2.4, 9.71), (2.4, 9.71)], .26); s.rivets([(-1.9, 11.2), (1.9, 11.2)], .26); bumps(s, 71); return s.run('down', .8, 73)
