"""graver.py: the locks. The outlines of the lock plate and the hammers, and every line that is cut into the steel, drawn into pictures of height
in the gun's own studs (y along the gun, z up). paint.py looks up what is cut at the place of each texel. No blender in here:

    python graver.py            draws all pictures with a lamp from the upper left into work/engraving.png, as fine as the game's texture holds them"""
import math, numpy as np

# ── curves ───────────────────────────────────────────────────────────────────
def tab(*pairs):
    """A smooth curve through a table (monotone cubic): no overshoot between the numbers."""
    P = np.array(sorted(pairs), float); x, y = P[:, 0], P[:, 1]; h = np.diff(x); d = np.diff(y) / h; m = np.zeros(len(x)); m[0], m[-1] = d[0], d[-1]
    for i in range(1, len(x) - 1): m[i] = 0 if d[i-1] * d[i] <= 0 else (h[i-1] + h[i]) * 3 / ((2*h[i] + h[i-1]) / d[i-1] + (h[i] + 2*h[i-1]) / d[i])
    def f(q):
        q = np.clip(np.asarray(q, float), x[0], x[-1]); i = np.clip(np.searchsorted(x, q) - 1, 0, len(x) - 2); t = (q - x[i]) / h[i]
        return (1 + 2*t) * (1-t)**2 * y[i] + t * (1-t)**2 * h[i] * m[i] + t*t * (3 - 2*t) * y[i+1] + t*t * (t-1) * h[i] * m[i+1]
    return f
def sstep(a, b, x): t = np.clip((np.asarray(x, float) - a) / (b - a), 0, 1); return t*t*(3 - 2*t)
def cr(ctrl, closed, k=14):
    """Centripetal Catmull-Rom through the points."""
    P = np.array(ctrl, float); n = len(P); out = []
    for i in range(n if closed else n - 1):
        p1, p2 = P[i], P[(i+1) % n]; p0 = P[i-1] if closed or i > 0 else 2*p1 - p2; p3 = P[(i+2) % n] if closed or i < n - 2 else 2*p2 - p1
        t = np.cumsum([0] + [max(np.linalg.norm(b - a), 1e-9) ** 0.5 for a, b in ((p0, p1), (p1, p2), (p2, p3))]); x = np.linspace(t[1], t[2], k, endpoint=False)[:, None]
        a1 = (t[1]-x)/(t[1]-t[0])*p0 + (x-t[0])/(t[1]-t[0])*p1; a2 = (t[2]-x)/(t[2]-t[1])*p1 + (x-t[1])/(t[2]-t[1])*p2; a3 = (t[3]-x)/(t[3]-t[2])*p2 + (x-t[2])/(t[3]-t[2])*p3
        b1 = (t[2]-x)/(t[2]-t[0])*a1 + (x-t[0])/(t[2]-t[0])*a2; b2 = (t[3]-x)/(t[3]-t[1])*a2 + (x-t[1])/(t[3]-t[1])*a3; out.append((t[2]-x)/(t[2]-t[1])*b1 + (x-t[1])/(t[2]-t[1])*b2)
    if not closed: out.append(P[-1:])
    return np.concatenate(out)
def measure(P, beta):
    d = np.diff(P, axis=0); s = np.linalg.norm(d, axis=1); a = np.unwrap(np.arctan2(d[:, 1], d[:, 0])); q = np.abs(np.diff(a)); q = np.concatenate([[0], q]) / 2 + np.concatenate([q, [0]]) / 2
    return s * (1 - beta) + beta * q / (2 * np.pi)
def pick(P, n, beta=0.5, scale=None):
    """n points of an open line, both ends kept: closer together where it bends."""
    m = measure(P / (scale or np.linalg.norm(np.diff(P, axis=0), axis=1).sum()), beta); c = np.concatenate([[0], np.cumsum(m)]); q = np.linspace(0, c[-1], n); return np.stack([np.interp(q, c, P[:, k]) for k in range(P.shape[1])], 1)
def outline(ctrl, n, beta=0.55):
    """A closed outline through control points; a third item marks a corner. About n points."""
    co = [i for i, p in enumerate(ctrl) if len(p) > 2]; P = [p[:2] for p in ctrl]
    if not co: D = cr(P, True); return pick(np.concatenate([D, D[:1]]), n + 1, beta)[:-1]
    P = P[co[0]:] + P[:co[0]]; co = [c - co[0] for c in co] + [len(P)]; P.append(P[0]); spans = [cr(P[a:b+1], False) for a, b in zip(co, co[1:])]
    L = sum(np.linalg.norm(np.diff(s, axis=0), axis=1).sum() for s in spans); M = [measure(s / L, beta).sum() for s in spans]
    return np.concatenate([pick(s, max(2, 1 + int(round(n * m / sum(M)))), beta, L)[:-1] for s, m in zip(spans, M)])
dense = lambda ctrl, n=260: outline(ctrl, n, 0.3)

# ── the lock's outlines, side view (y, z) ────────────────────────────────────
PIVOT = (0.582, 0.318)                       # the hammer's axle
PLATE = [(.2748, .1755), (.3025, .1715), (.350, .1690), (.416, .1660), (.532, .1610), (.682, .1590), (.832, .1610), (.912, .1690), (.954, .1940), (.967, .2380), (.954, .2810), (.917, .3020), (.842, .3080), (.772, .3110), (.727, .3210), (.697, .3460),
         (.677, .3766), (.650, .3940), (.607, .4048), (.557, .4054), (.504, .3976), (.4635, .3784), (.4358, .3360), (.4061, .2910), (.3711, .2560), (.3335, .2330), (.2985, .2165), (.2745, .2065), (.2640, .1910)]
_a = np.radians(np.linspace(165, 395, 12))
HAMMER = [(PIVOT[0] + 0.056 * math.cos(a), PIVOT[1] + 0.056 * math.sin(a)) for a in _a] + [(y - .018, z + .003, *c) for y, z, *c in (
         (0.632, 0.376), (0.618, 0.405), (0.610, 0.440), (0.611, 0.470), (0.625, 0.494), (0.650, 0.505), (0.672, 0.503), (0.685, 0.499, 'c'), (0.711, 0.530, 'c'),
         (0.695, 0.551), (0.668, 0.569), (0.638, 0.584), (0.612, 0.602), (0.580, 0.628), (0.540, 0.653), (0.495, 0.673), (0.450, 0.688), (0.414, 0.6985), (0.3985, 0.7000), (0.3895, 0.6915), (0.3965, 0.6800),
         (0.440, 0.664), (0.485, 0.645), (0.525, 0.618), (0.555, 0.583), (0.571, 0.545), (0.574, 0.508), (0.565, 0.470), (0.553, 0.432), (0.545, 0.392), (0.542, 0.358))]
HX = tab((.263, .2045), (.363, .2045), (.443, .1860), (.523, .1610), (.603, .1540), (.723, .1540))              # how far out a hammer stands: it leans in from its screw to the nipple
_HN = tab((.363, .0190), (.463, .0185), (.533, .0240)); _HS = tab((.372, .016), (.384, .0255), (.412, .0325), (.447, .0315), (.502, .0255), (.552, .0215), (.602, .0215))
def hammer_t(P): k = sstep(0.558, 0.613, P[:, 1]); return _HN(P[:, 1]) * (1 - k) + _HS(P[:, 0]) * k                # half its thickness
def crown(P): return 0.0036 * sstep(0.353, 0.403, P[:, 1]) * (1 - sstep(0.637, 0.662, P[:, 0])) * (1 - 0.35 * sstep(0.603, 0.663, P[:, 1]))        # how far its edges stand out in the middle
PLATE_SCREWS = [((.9275, .2350), .0230), ((.3720, .2120), .0210)]
PIN = (1.032, 0.197)

# ── the graver ───────────────────────────────────────────────────────────────
class Canvas:
    def __init__(s, u0, u1, v0, v1, ppu=1900): s.u0, s.v0, s.su, s.sv, s.ppu = u0, v0, u1 - u0, v1 - v0, ppu; s.w, s.h = int(round(s.su * ppu)), int(round(s.sv * ppu)); s.a = np.zeros((s.h, s.w), np.float32)
    def grid(s, div=1): return np.meshgrid(s.u0 + (np.arange(0, s.w, div) + 0.5) / s.ppu, s.v0 + (np.arange(0, s.h, div) + 0.5) / s.ppu)
    def stroke(s, P, w0, w1=None, deep=1.0):
        """One pass: a V that narrows from w0 to w1 (half widths) along the line."""
        P = np.asarray(P, float); L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]); n = max(2, int(L[-1] * s.ppu / 0.7)); q = np.linspace(0, L[-1], n); w1 = w0 if w1 is None else w1
        X, Y = (np.interp(q, L, P[:, 0]) - s.u0) * s.ppu - 0.5, (np.interp(q, L, P[:, 1]) - s.v0) * s.ppu - 0.5; W = np.linspace(w0, w1, n) * s.ppu; D = np.linspace(deep, deep * (0.60 if w1 < w0 else 1), n)
        for x, y, w, d in zip(X, Y, W, D):
            r = int(w + 1.5); i0, i1, j0, j1 = max(0, int(x) - r), min(s.w, int(x) + r + 2), max(0, int(y) - r), min(s.h, int(y) + r + 2)
            if i0 >= i1 or j0 >= j1: continue
            k = np.clip(1 - np.hypot(np.arange(i0, i1)[None] - x, np.arange(j0, j1)[:, None] - y) / max(w, 0.6), 0, 1); b = s.a[j0:j1, i0:i1]; np.maximum(b, k * d, out=b)
    def dot(s, p, r, deep=1.0): s.stroke([p, (p[0] + 1e-5, p[1])], r, r, deep)
    def at(s, u, v):
        """What is cut at these places (0 outside the picture)."""
        x = np.clip((u - s.u0) * s.ppu - .5, 0, s.w - 1.001); y = np.clip((v - s.v0) * s.ppu - .5, 0, s.h - 1.001); i, j = y.astype(int), x.astype(int); fy, fx = y - i, x - j; a = s.a
        q = (a[i, j] * (1 - fx) + a[i, j + 1] * fx) * (1 - fy) + (a[i + 1, j] * (1 - fx) + a[i + 1, j + 1] * fx) * fy; return (q * ((u > s.u0) & (u < s.u0 + s.su) & (v > s.v0) & (v < s.v0 + s.sv))).astype(np.float32)

def field(P, U, V):
    """How far from a closed line, plus inside."""
    P = np.asarray(P, float); Q = np.roll(P, -1, 0); best = np.full(U.shape, 1e9); ins = np.zeros(U.shape, bool)
    for p, q in zip(P, Q):
        l = max(np.linalg.norm(q - p), 1e-9); d = (q - p) / l; t = np.clip((U - p[0]) * d[0] + (V - p[1]) * d[1], 0, l); best = np.minimum(best, np.hypot(U - p[0] - d[0]*t, V - p[1] - d[1]*t))
        if p[1] != q[1]: ins ^= ((p[1] > V) != (q[1] > V)) & (U < (q[0] - p[0]) * (V - p[1]) / (q[1] - p[1]) + p[0])
    return np.where(ins, best, -best)
def finer(a, cv, div):
    y = np.clip((np.arange(cv.h) + 0.5) / div - 0.5, 0, a.shape[0] - 1.001); x = np.clip((np.arange(cv.w) + 0.5) / div - 0.5, 0, a.shape[1] - 1.001); i, j = y.astype(int), x.astype(int); fy, fx = (y - i)[:, None], (x - j)[None]
    return (a[i][:, j]*(1-fx) + a[i][:, j+1]*fx)*(1-fy) + (a[i+1][:, j]*(1-fx) + a[i+1][:, j+1]*fx)*fy
cut = lambda d, at, w: np.clip(1 - np.abs(d - at) / w, 0, 1)
def bordered(cv, P, d0, w, div=2): d = finer(field(P, *cv.grid(div)), cv, div); np.maximum(cv.a, cut(d, d0, w), out=cv.a); return d

e_ = lambda q: np.array((math.cos(q), math.sin(q)))
def comma(cv, p, a, L, curl=0.6, w=0.0042):
    """One push of the graver that swells at once and runs out: at this size it reads as a small leaf."""
    t = np.linspace(0, 1, 10)[:, None]; p = np.asarray(p, float); m = p + L * 0.55 * e_(a); q = p + L * e_(a + curl); cv.stroke((1-t)**2 * p + 2*t*(1-t) * m + t*t * q, w, w * 0.22)
def leaf(cv, p, a, L, curl=0.5, w=0.0040, fat=0.32, vein=True):
    """An acanthus leaf: two cuts that part at the root and meet at the point, and a vein."""
    t = np.linspace(0, 1, 16)[:, None]; p = np.asarray(p, float); tip = p + L * e_(a + curl * 0.5)
    for k, wd in ((fat, 1.0), (-fat * 0.80, 0.85)): m = p + L * 0.52 * e_(a) + L * k * e_(a + 1.5708); cv.stroke((1-t)**2 * p + 2*t*(1-t) * m + t*t * tip, w * wd, w * 0.30)
    if vein and L > 0.036: m = p + L * 0.5 * e_(a); cv.stroke(((1-t)**2 * p + 2*t*(1-t) * m + t*t * tip)[2:12], w * 0.55, w * 0.15, 0.7)
def scroll(cv, c, R, a0, dr, turns=1.32, w=0.0050, n=6, size=1.0, span=0.66):
    """A spiral that comes off the running stem and curls up on itself, small leaves on its back."""
    c = np.asarray(c, float); r_ = lambda u: R * (1 - 0.78 * np.maximum(u, 0)**0.92); a_ = lambda u: a0 + dr * 2*np.pi*turns*u; pt = lambda u: c + np.stack([np.cos(a_(u)), np.sin(a_(u))], -1) * r_(u)[..., None]
    cv.stroke(pt(np.linspace(0, 1, 240)), w, w * 0.62); cv.dot(pt(np.array(1.0)), w * 1.55)
    for q in np.linspace(0.04, span, n):
        q = np.array(q); p = pt(q); t = pt(q + 0.004) - p; h = math.atan2(t[1], t[0]); comma(cv, p, h - dr * 1.10, R * 0.60 * (1 - 0.45 * q) * size, dr * 0.95, w * 0.84)
def running(cv, S, w=0.0050, head=None, tail=None, **kw):
    """Scrolls on one stem: it passes under one and over the next, and each curls off it. S: (centre, radius, +1 over / -1 under)."""
    P = list(head or []); way = 1 if S[-1][0][0] > S[0][0][0] else -1
    for c, R, o in S: a0 = o * math.pi / 2; dr = -o * way; P += [(c[0] + R * math.cos(a0 + dr * k), c[1] + R * math.sin(a0 + dr * k)) for k in (-0.75, -0.35, 0.0, 0.35, 0.62)]; scroll(cv, c, R, a0, dr, w=w, **kw)
    P += list(tail or []); cv.stroke(cr(P, False, 24), w * 0.95, w * 0.70)
def rays(cv, c, r0, r1, step, w=0.0036, turn=0.0):
    for a in np.arange(turn, turn + 2*np.pi - step * 0.5, step): cv.stroke([np.asarray(c) + e_(a) * r0, np.asarray(c) + e_(a) * r1], w, w * 0.25, 0.9)

# ── what is cut ──────────────────────────────────────────────────────────────
BALL_R = 0.1240                              # the fences are unrolled with this
def engravings():
    out = {}
    for name in ('plateR', 'plateL'):
        # the lock plate: a border, a row of scrolls on the nose, a large one on the tail, a palmette under the hammer. The two sides are not copies
        r = name == 'plateR'; c = Canvas(0.250, 0.985, 0.145, 0.420); d = bordered(c, dense(PLATE), 0.0125, 0.0042); keep = c.a.copy(); c.a[:] = 0
        if r:
            running(c, [((0.6800, 0.2320), 0.0375, -1), ((0.7640, 0.2355), 0.0385, 1), ((0.8470, 0.2340), 0.0370, -1)], head=[(0.628, 0.262), (0.638, 0.228)], tail=[(0.892, 0.262), (0.905, 0.276)])
            scroll(c, (0.4690, 0.2660), 0.0500, 2.2, -1, 1.45, 0.0050, 8); c.stroke(cr([(0.4400, 0.3060), (0.4230, 0.2760), (0.4090, 0.2500)], False), 0.0046, 0.0012); scroll(c, (0.4950, 0.3540), 0.0205, -0.6, 1, 1.15, 0.0042, 4)
            for p, a, L, k in (((0.722, 0.283), 0.10, 0.036, -0.5), ((0.806, 0.187), 0.10, 0.036, 0.5), ((0.718, 0.186), 2.9, 0.030, -0.5), ((0.660, 0.300), 1.15, 0.046, 0.5), ((0.652, 0.348), 1.95, 0.034, 0.5), ((0.420, 0.186), 0.05, 0.044, 0.4), ((0.338, 0.200), 3.18, 0.048, 0.10), ((0.528, 0.234), 2.55, 0.040, -0.5), ((0.522, 0.196), 3.05, 0.040, 0.4), ((0.890, 0.188), 0.15, 0.030, 0.7), ((0.448, 0.196), 0.55, 0.030, 0.6)): leaf(c, p, a, L, k)
            fan = ((1.571, 0.052, 0.0), (0.80, 0.044, 0.45), (2.34, 0.044, -0.45), (0.18, 0.040, 0.45), (2.96, 0.040, -0.45))
        else:
            running(c, [((0.8470, 0.2350), 0.0370, 1), ((0.7630, 0.2330), 0.0390, -1), ((0.6790, 0.2350), 0.0365, 1)], head=[(0.905, 0.200), (0.884, 0.214)], tail=[(0.630, 0.226), (0.626, 0.206)])
            scroll(c, (0.4670, 0.2520), 0.0470, 4.0, 1, 1.40, 0.0050, 8); c.stroke(cr([(0.4360, 0.2160), (0.4180, 0.2200), (0.4060, 0.2360)], False), 0.0044, 0.0012); leaf(c, (0.4500, 0.312), 1.02, 0.062, -0.5, 0.0044)
            for p, a, L, k in (((0.806, 0.283), 3.05, 0.036, 0.5), ((0.722, 0.187), 3.05, 0.036, -0.5), ((0.812, 0.186), 0.25, 0.028, 0.5), ((0.664, 0.296), 1.25, 0.050, 0.6), ((0.505, 0.356), 0.55, 0.034, 0.6), ((0.424, 0.184), 0.0, 0.040, 0.5), ((0.338, 0.200), 3.18, 0.048, 0.10), ((0.527, 0.222), 2.35, 0.044, -0.5), ((0.524, 0.190), 3.00, 0.040, 0.4), ((0.893, 0.276), 0.05, 0.030, -0.7), ((0.660, 0.352), 1.90, 0.032, 0.5), ((0.392, 0.262), 0.55, 0.030, 0.7)): leaf(c, p, a, L, k)
            fan = ((1.571, 0.052, 0.0), (0.95, 0.046, 0.55), (2.19, 0.046, -0.55), (0.35, 0.040, 0.30), (2.79, 0.040, -0.30))
        for a, L, k in fan: leaf(c, (0.5830, 0.1880), a, L, k, 0.0042, 0.30)
        for (p, rr) in PLATE_SCREWS: rays(c, p, rr + 0.0030, rr + 0.0125, 0.392 if rr > .022 else 0.449)
        rays(c, PIVOT, 0.0640, 0.0750, 0.196, 0.0038)
        c.a *= sstep(0.0185, 0.0215, d); np.maximum(c.a, keep, out=c.a); out[name] = c
    # the hammer's cheek: one line along its edge, a leaf on the breast and one behind the nose
    c = Canvas(0.367, 0.707, 0.253, 0.715); d = bordered(c, dense(HAMMER), 0.0120, 0.0036); U, V = c.grid(); c.a *= np.maximum(sstep(0.628, 0.588, V), sstep(0.582, 0.622, U)); leaf(c, (0.570, 0.392), 1.75, 0.082, -0.35, 0.0044, 0.19); comma(c, (0.569, 0.394), 2.45, 0.028, -0.8); comma(c, (0.575, 0.394), 0.75, 0.026, 0.8); leaf(c, (0.584, 0.548), 0.35, 0.058, -0.5, 0.0040, 0.22, False); out['hammer'] = c
    # from above, the shoulders of the action between hammer and lever: three leaves out of one root on each, as under the hammers
    c = Canvas(-0.200, 0.200, 0.440, 0.780)
    for k in (1, -1):
        for a, L, q in ((1.571 - k*0.12, 0.084, 0.20*k), (1.571 + k*0.62, 0.060, -0.45*k), (1.571 - k*0.86, 0.060, 0.45*k)): leaf(c, (k*0.0900, 0.5380), a, L, q, 0.0046, 0.32)
    out['top'] = c
    # the fences: a wreath of broad leaves behind each barrel, unrolled: round the ball, and along the gun
    c = Canvas(0.0, 2*np.pi*BALL_R, 0.640, 0.780, 1700); n = 11; q = c.su / n
    for i in range(n): leaf(c, ((i + 0.5) * q, 0.7560), -np.pi/2, 0.064, 0.0, 0.0048, 0.40); comma(c, ((i + 1) * q - 1e-4, 0.7560), -np.pi/2, 0.030, 0.0, 0.0050)
    out['fence'] = c
    # the bar round the hinge pin
    c = Canvas(0.950, 1.140, 0.090, 0.345); rays(c, PIN, 0.0425, 0.0560, 0.349, 0.0038, 0.17); c.stroke([(1.020, 0.3205), (0.978, 0.3205)], 0.0036, 0.0020); out['bar'] = c
    return out

if __name__ == '__main__':
    import os, sys
    from PIL import Image
    T = 500; ims = []; E = engravings()
    for k, c in E.items():
        f = c.ppu / T; h, w = int(c.h / f), int(c.w / f); y = np.clip(((np.arange(h * 2) + .5) * f / 2).astype(int), 0, c.h - 1); x = np.clip(((np.arange(w * 2) + .5) * f / 2).astype(int), 0, c.w - 1); a = c.a[y][:, x].reshape(h, 2, w, 2).mean((1, 3)); z = -a * .0026 * T
        gy, gx = np.gradient(z); n = np.stack([-gx, -gy, np.ones_like(z)], 2); n /= np.linalg.norm(n, axis=2)[:, :, None]; l = np.array([-.45, .62, .64]); v = np.clip((n @ l) / .64, 0, 2.2) ** 1.6 * .42; v = v * (1 - .80 * np.clip((a - .1) / .5, 0, 1)); im = Image.fromarray((np.clip(v, 0, 1)[::-1] ** (1 / 2.2) * 255).astype(np.uint8)); ims.append((k, im.resize((w * 2, h * 2), Image.BICUBIC)))
    W = 1560; x = y = m = 0; o = Image.new('L', (W, 1500), 20)
    for k, im in ims:
        if x + im.size[0] > W: x, y, m = 0, y + m + 10, 0
        o.paste(im, (x, y)); x += im.size[0] + 10; m = max(m, im.size[1])
    o.crop((0, 0, W, y + m)).save(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'work', 'engraving.png')); print([(k, i.size) for k, i in ims])
