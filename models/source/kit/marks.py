"""marks.py: every line that is cut into metal or wood, every letter that is stamped or painted, drawn into pictures of 0..1 in the gun's own studs and looked up at the place of each texel. No blender in here.

    cv = mk.Canvas(-.2, .2, 0, .1); mk.text(cv, 'LOT 40', (-.15, .03), .045); mk.scroll(cv, ...)
    looks['slide'] = su.look('blued', then=mk.cut(cv, mk.flat((.09, .3, .5), look=(1, 0, 0))))         cut in
    looks['plate'] = su.look('sheet', then=mk.painted(cv, mk.flat(...)))                               white paint by hand
    looks['tube']  = su.look('phosphate', then=mk.cut(cv, mk.rolled((0, 0, .4), (0, 1, 0), .1)))        round a tube

Nothing finer than the texture holds: a line's half width is at least one texel (at 330 texels a stud .003), a letter at least 9 texels high (.028; .040 reads well)."""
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

# ── the graver ───────────────────────────────────────────────────────────────
class Canvas:
    def __init__(s, u0, u1, v0, v1, ppu=1500): s.u0, s.v0, s.su, s.sv, s.ppu = u0, v0, u1 - u0, v1 - v0, ppu; s.w, s.h = int(round(s.su * ppu)), int(round(s.sv * ppu)); s.a = np.zeros((s.h, s.w), np.float32)
    def grid(s, div=1): return np.meshgrid(s.u0 + (np.arange(0, s.w, div) + 0.5) / s.ppu, s.v0 + (np.arange(0, s.h, div) + 0.5) / s.ppu)
    def stroke(s, P, w0, w1=None, deep=1.0, flat=False):
        """One pass: a V that narrows from w0 to w1 (half widths) along the line. flat=True: a brush, as thick in the middle as at its edge."""
        P = np.asarray(P, float); L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]); n = max(2, int(L[-1] * s.ppu / 0.7)); q = np.linspace(0, L[-1], n); w1 = w0 if w1 is None else w1
        X, Y = (np.interp(q, L, P[:, 0]) - s.u0) * s.ppu - 0.5, (np.interp(q, L, P[:, 1]) - s.v0) * s.ppu - 0.5; W = np.linspace(w0, w1, n) * s.ppu; D = np.linspace(deep, deep * (0.60 if w1 < w0 else 1), n)
        for x, y, w, d in zip(X, Y, W, D):
            r = int(w + 1.5); i0, i1, j0, j1 = max(0, int(x) - r), min(s.w, int(x) + r + 2), max(0, int(y) - r), min(s.h, int(y) + r + 2)
            if i0 >= i1 or j0 >= j1: continue
            k = np.hypot(np.arange(i0, i1)[None] - x, np.arange(j0, j1)[:, None] - y); k = np.clip(w - k + .5, 0, 1) if flat else np.clip(1 - k / max(w, 0.6), 0, 1); b = s.a[j0:j1, i0:i1]; np.maximum(b, k * d, out=b)
    def dot(s, p, r, deep=1.0, flat=False): s.stroke([p, (p[0] + 1e-5, p[1])], r, r, deep, flat)
    def fill(s, P, deep=1.0):
        """A filled outline."""
        np.maximum(s.a, deep * np.clip(.5 + field(P, *s.grid()) * s.ppu, 0, 1), out=s.a)
    def keep_inside(s, P, edge=.003):
        """Nothing outside this outline, nor within `edge` of it."""
        s.a *= finer(sstep(edge, edge + .003, field(P, *s.grid(2))), s, 2)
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
ridge = lambda d, at, w: np.clip(1 - np.abs(d - at) / w, 0, 1)
def bordered(cv, P, d0, w, div=2): d = finer(field(P, *cv.grid(div)), cv, div); np.maximum(cv.a, ridge(d, d0, w), out=cv.a); return d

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

# ── letters: two hands of our own ────────────────────────────────────────────
# each stroke a row of points, two signs a point: across 0..8, up 0..C (12)
STAMP = {'A': '00093C5C8980 0585', 'B': '000C6C8A886606 6684826000', 'C': '8A6C2C0A02206082', 'D': '000C5C89835000', 'E': '8C0C0080 0666', 'F': '8C0C00 0666', 'G': '8A6C2C0A022060828646', 'H': '000C 808C 0686', 'I': '404C', 'J': '8C8260200204', 'K': '000C 8C05 2780', 'L': '0C0080', 'M': '000C468C80', 'N': '000C808C',
         'O': '2C6C8A826020020A2C', 'P': '000C6C8A876505', 'Q': '2C6C8A826020020A2C 5380', 'R': '000C6C8A876505 4580', 'S': '8A6C2C0A0826668482602002', 'T': '404C 0C8C', 'U': '0C022060828C', 'V': '0C408C', 'W': '0C2047608C', 'X': '008C 0C80', 'Y': '0C468C 4640', 'Z': '0C8C0080', '0': '2C6C8A826020020A2C', '1': '1A4C40', '2': '0A2C6C8A880080',
         '3': '0A2C6C8A886626 668482602002', '4': '606C0484', '5': '8C0C07678582602002', '6': '8A6C2C0A02206082856727' + '05', '7': '0C8C30', '8': '26080A2C6C8A8866260402206082846 6'.replace(' ', ''), '9': '022060828A6C2C0A07256587', '-': '1676', '.': '4041', '/': '008C', ':': '4344 4849', '+': '1676 4349', '!': '4C44 4041', "'": '4C49', '#': '202C 606C 0484 0888'}
HAND = {'A': '00255C 5C6780 1575', 'B': '000C 0C5C795606 0666835000', 'C': '8A5C1803206082', 'D': '000C 0C6A863100', 'E': '8A4C0A2757 2705013081', 'F': '000C 0C8B 0677', 'G': '8A5C180320628546', 'H': '000C 818C 0586', 'I': '404C', 'J': '7C72512003', 'K': '000C 8C05 2680', 'L': '0C00 0081', 'M': '000C 0C45 458C 8C80', 'N': '000C 0C80 808C',
        'O': '4C080320508489' + '4C', 'P': '000C 0B5C8A7605', 'Q': '4C0803205084894C 4481', 'R': '000C 0B5C8A7605 3580', 'S': '8A5C193775835002', 'T': '404C 0B8C', 'U': '0C032060838C', 'V': '0C40 408C', 'W': '0C20 2047 4760 608C', 'X': '008C 0C80', 'Y': '0C46 8C40', 'Z': '0B8C 8C00 0081', '0': '4C0803205084894C', '1': '1A4C 4C40', '2': '0A2C6C8900 0081',
        '3': '0B5C7A4737 4775835002', '4': '5C04 0484 6860', '5': '8C1C 1C07 0757835002', '6': '7C28032060836604', '7': '0C8C 8C20', '8': '47192C6C794714022060827447', '9': '8846172B5C8A8850', '-': '1676', '.': '4041', '/': '008C', ':': '4344 4849', '+': '1676 4349', '!': '4C44 4041', "'": '4C49', '#': '202C 606C 0484 0888'}
def _strokes(code): return [np.array([(int(a, 16), int(b, 16)) for a, b in zip(w[::2], w[1::2])], float) for w in code.split()]
NARROW = {'I': 3.0, '1': 5.0, '.': 2.4, ':': 2.4, '!': 2.4, "'": 2.4, ' ': 5.5}
def width(s, size, space=1.0): return sum((NARROW.get(c, 8.0) + 2.9 * space) for c in s.upper()) * size / 12 - 2.9 * space * size / 12
def text(cv, s, at, size, hand='stamp', w=None, turn=0.0, middle=False, space=1.0, seed=1, unsteady=1.0, deep=1.0):
    """Letters on a canvas; at: the lower left corner (middle=True: the middle of the line), size: how tall a letter is. hand: 'stamp', struck one by one and never quite in line, or 'brush', painted by hand."""
    rng = np.random.default_rng(seed); brush = hand == 'brush'; T = HAND if brush else STAMP; w = w or size * (.082 if brush else .072); k = size / 12; x = -width(s, size, space) / 2 if middle else 0.0; y0 = -size / 2 if middle else 0.0; c, d = math.cos(math.radians(turn)), math.sin(math.radians(turn)); put = lambda P: np.asarray(at, float) + np.stack([P[:, 0] * c - P[:, 1] * d, P[:, 0] * d + P[:, 1] * c], 1)
    for ch in s.upper():
        n = NARROW.get(ch, 8.0); a = rng.normal() * (.035 if brush else .016) * unsteady; dy = rng.normal() * (.045 if brush else .018) * size * unsteady; big = 1 + rng.normal() * (.05 if brush else 0) * unsteady; force = deep * (1 if brush else 1 - .22 * abs(rng.normal()) * unsteady)
        for P in _strokes(T.get(ch, '')):
            P = P - [4 - n / 2 if n < 8 else 0, 0]
            if brush: P = P * big + rng.normal(size=P.shape) * .24 * unsteady; P[:, 0] += P[:, 1] * .13; P = cr(P, False, 8) if len(P) > 2 else P
            P = P * k; P = np.stack([P[:, 0] * math.cos(a) - P[:, 1] * math.sin(a) + x, P[:, 0] * math.sin(a) + P[:, 1] * math.cos(a) + y0 + dy], 1)
            if brush: cv.stroke(put(P), w * rng.uniform(1.0, 1.2), w * rng.uniform(.62, .9), 1.0, True)
            else: cv.stroke(put(P), w, w, force); cv.stroke(put(P), w * .55, w * .55, force, True)
        x += (n + 2.9 * space) * k
    return cv

# ── marks and small drawings ─────────────────────────────────────────────────
def tally(cv, at, n, size, hand='brush', seed=1, w=None):
    """Somebody has kept count: strokes in fives."""
    rng = np.random.default_rng(seed); x, y = at; w = w or size * .075; flat = hand == 'brush'; g = size * .36
    for i in range(n):
        q = i % 5
        if q == 4: cv.stroke([(x - g * 4.5, y + size * .18), (x - g * .1, y + size * .84)], w, w * .8, 1, flat); x += g * .9
        else: cv.stroke([(x + rng.normal() * .04 * size, y + rng.normal() * .05 * size), (x + rng.normal() * .05 * size + .05 * size, y + size + rng.normal() * .05 * size)], w, w * .75, 1, flat); x += g
def cuts(place, at, n, size, w=.0040, deep=.0038, seed=1):
    """The same cut into wood with a knife, for story= of walnut, birch, laminated: place(a, b, 0) is the surface."""
    rng = np.random.default_rng(seed); out = []; x, y = at; g = size * .34; put = lambda a, b, c, d, k=1: out.append([*np.asarray(place(a, b, 0), float), *np.asarray(place(c, d, 0), float), w * k, deep, size * .03])
    for i in range(n):
        if i % 5 == 4: put(x - g * 4.4, y + size * .22, x - g * .2, y + size * .80, 1.08); x += g * .9
        else: e = rng.normal(size=3) * .05 * size; put(x + e[0], y + e[1], x + e[2] + size * .05, y + size); x += g
    return out
def bullet(cv, c, h, deep=1.0): x, y = c; r = h * .22; t = np.linspace(0, np.pi, 9); cv.fill(np.r_[[(x - r, y - h / 2), (x + r, y - h / 2)], np.stack([x + r * np.cos(t), y + h * .12 + h * .38 * np.sin(t)], 1)], deep)
def selector(cv, c, r, marks=(('safe', 180), ('one', 90), ('many', 0)), size=.030, arc=True, w=.0034):
    """Marks round a selector's axle, at angles (0 = toward the muzzle on the right side, 90 = up): 'safe' (a barred ring), 'one', 'three', 'many' (bullets), 'dot'. An arc joins them."""
    c = np.asarray(c, float)
    if arc and len(marks) > 1: a = np.radians(np.linspace(min(q for _, q in marks), max(q for _, q in marks), 40)); cv.stroke(c + np.stack([np.cos(a), np.sin(a)], 1) * (r - size * .85), w, w)
    for kind, q in marks:
        p = c + r * e_(math.radians(q))
        if kind == 'safe': t = np.linspace(0, 2 * np.pi, 25); cv.stroke(p + np.stack([np.cos(t), np.sin(t)], 1) * size * .42, w * 1.1, None, 1, True); cv.stroke([p + e_(2.356) * size * .42, p + e_(-.785) * size * .42], w * 1.1, None, 1, True)
        elif kind == 'dot': cv.dot(p, size * .30, 1, True)
        else: n = {'one': 1, 'three': 3, 'many': 4}[kind]; [bullet(cv, p + [(i - (n - 1) / 2) * size * .56, 0], size) for i in range(n)]
def _line(cv, P, w, soft=True): cv.stroke(cr(P, False, 10) if soft and len(P) > 2 else P, w, w * .85, 1, True)
def drawing(cv, what, at, size, w=None, turn=0.0, seed=1):
    """A small thing painted by hand, `size` tall round `at`: sun (going down behind a line), moon0 .. moon4 (new to full), star, candle, lighthouse, pine, house, bird, heart, arrow, wave, fish, flower, bolt, anchor, compass."""
    w = w or size * .045; c = np.asarray(at, float); rng = np.random.default_rng(seed); co, si = math.cos(math.radians(turn)), math.sin(math.radians(turn)); R = lambda P: c + (np.asarray(P, float) + rng.normal(size=np.shape(P)) * .008) @ np.array([[co, si], [-si, co]]) * size; ln = lambda *P, soft=True, k=1.0: _line(cv, R(P), w * k, soft); fl = lambda *P: cv.fill(R(P)); ring = lambda x, y, r, a=0, b=360, n=20: ln(*[(x + r * math.cos(math.radians(t)), y + r * math.sin(math.radians(t))) for t in np.linspace(a, b, n)])
    disc = lambda x, y, r: fl(*[(x + r * math.cos(t), y + r * math.sin(t)) for t in np.arange(20) * math.pi / 10])
    if what == 'sun': fl(*[(.22 * math.cos(t), -.18 + .22 * math.sin(t)) for t in np.linspace(0, math.pi, 14)]); [ln((.30 * math.cos(t), -.18 + .30 * math.sin(t)), (.50 * math.cos(t), -.18 + .50 * math.sin(t)), soft=False) for t in np.radians((14, 45, 76, 104, 135, 166))]; ln((-.55, -.20), (0, -.19), (.55, -.21)); ln((-.30, -.32), (.30, -.33)); ln((-.13, -.43), (.14, -.44))
    elif what[:4] == 'moon':
        q = int(what[4:] or 2) / 4; ring(0, 0, .42)
        if q: t = np.linspace(-math.pi / 2, math.pi / 2, 14); fl(*[(.42 * math.cos(a), .42 * math.sin(a)) for a in t], *[(.42 * math.cos(a) * (1 - 2 * q), .42 * math.sin(a)) for a in t[::-1]])
    elif what == 'star': fl(*[((.50 if i % 2 == 0 else .20) * math.sin(i * math.pi / 5), (.50 if i % 2 == 0 else .20) * math.cos(i * math.pi / 5)) for i in range(10)])
    elif what == 'candle': fl((-.10, -.50), (.10, -.50), (.10, .08), (-.10, .10)); ln((0, .10), (0, .19), k=.8); fl((0, .52), (.09, .33), (.055, .22), (-.055, .22), (-.09, .33)); ln((-.22, -.50), (.22, -.50))
    elif what == 'lighthouse': fl((-.15, -.50), (.15, -.50), (.085, .16), (-.085, .16)); fl((-.13, .19), (.13, .19), (.13, .23), (-.13, .23)); ln((-.07, .24), (-.07, .36), soft=False); ln((.07, .24), (.07, .36), soft=False); fl((-.11, .37), (.11, .37), (0, .50)); fl((.12, .33), (.62, .44), (.62, .20), (.12, .29)); ln((-.36, -.50), (.36, -.50))
    elif what == 'pine': [fl((-r, y), (r, y), (0, y + .36)) for r, y in ((.30, -.34), (.23, -.10), (.16, .14))]; fl((-.05, -.50), (.05, -.50), (.05, -.33), (-.05, -.33))
    elif what == 'house': ln((-.32, .02), (-.32, -.45), (.32, -.45), (.32, .02), soft=False); ln((-.46, -.04), (0, .40), (.46, -.04), soft=False); fl((-.09, -.45), (.09, -.45), (.09, -.14), (-.09, -.14)); fl((.17, .24), (.27, .15), (.27, .42), (.17, .42))
    elif what == 'bird': ln((-.50, .10), (-.28, .28), (-.05, .02)); ln((-.05, .02), (.20, .30), (.50, .16)); fl((-.09, .06), (.05, .10), (.13, -.02), (.02, -.17), (-.07, -.08))
    elif what == 'heart': t = np.linspace(0, 2 * math.pi, 26)[:-1]; fl(*[(.030 * 16 * math.sin(a) ** 3, .030 * (13 * math.cos(a) - 5 * math.cos(2 * a) - 2 * math.cos(3 * a) - math.cos(4 * a)) + .06) for a in t])
    elif what == 'arrow': ln((-.5, 0), (.36, 0), soft=False); fl((.52, 0), (.22, .17), (.29, 0), (.22, -.17))
    elif what == 'wave': [ln(*[(x, y + .055 * math.sin(x * 13)) for x in np.linspace(-.5, .5, 22)]) for y in (.16, 0, -.16)]
    elif what == 'fish': ln((.44, 0), (.12, .20), (-.22, .10), (-.48, -.17)); ln((.44, 0), (.12, -.20), (-.22, -.10), (-.48, .17)); ln((-.48, .17), (-.42, 0), (-.48, -.17)); ln((.17, .13), (.11, 0), (.17, -.13), k=.8)
    elif what == 'flower': [disc(.17 * math.cos(t), .20 + .17 * math.sin(t), .105) for t in np.radians((90, 162, 234, 306, 18))]; ln((0, .06), (.02, -.24), (-.02, -.50)); fl((.01, -.36), (.16, -.20), (.24, -.21), (.17, -.33))
    elif what == 'bolt': fl((.10, .50), (-.22, -.06), (-.02, -.06), (-.12, -.50), (.24, .10), (.03, .10))
    elif what == 'anchor': ln((0, .30), (0, -.42), soft=False); ring(0, .39, .09, n=12); ln((-.18, .18), (.18, .18), soft=False); ring(0, -.08, .36, 200, 340, 12); fl((-.42, -.16), (-.24, -.16), (-.36, -.02)); fl((.42, -.16), (.24, -.16), (.36, -.02))
    elif what == 'compass': ring(0, 0, .46, n=30); fl((0, .38), (.09, 0), (-.09, 0)); ln((0, -.38), (.08, -.02), soft=False); ln((0, -.38), (-.08, -.02), soft=False); [ln((.40 * math.cos(t), .40 * math.sin(t)), (.46 * math.cos(t), .46 * math.sin(t)), soft=False) for t in (0, math.pi)]
    else: raise ValueError(what)

# ── where a canvas lies on the gun ───────────────────────────────────────────
def flat(at, look=(1, 0, 0), up=(0, 0, 1), depth=.02, facing=.55):
    """The canvas's (0, 0) at a point, u to the right and v up for somebody who looks at the face. depth: how far off that plane it still counts; facing: how squarely a face has to look that way."""
    at, n, up = (np.asarray(q, float) for q in (at, look, up)); n = n / np.linalg.norm(n); up = up if np.linalg.norm(np.cross(up, n)) > 1e-3 else np.array([0, 1., 0]); b = up - n * (up @ n); b /= np.linalg.norm(b); a = np.cross(b, n)
    def f(p, nn): d = p - at; return d @ a, d @ b, sstep(facing - .1, facing + .1, nn @ n) * (np.abs(d @ n) < depth)
    return f
def rolled(at, axis, r, zero=(0, 0, 1), out=.4):
    """Round a tube: v runs along the axis, u round it (in studs at radius r), 0 where `zero` points; u grows to the right for somebody who looks at it with the axis pointing up."""
    at, ax, z = (np.asarray(q, float) for q in (at, axis, zero)); ax = ax / np.linalg.norm(ax); z = z - ax * (z @ ax); z /= np.linalg.norm(z); x = np.cross(ax, z)
    def f(p, nn): d = p - at; h = d @ ax; q = d - h[:, None] * ax; l = np.maximum(np.linalg.norm(q, axis=1), 1e-9); return np.arctan2(q @ x, q @ z) * r, h, ((nn * q).sum(1) / l > out).astype(float)
    return f
def on(cv, where):
    """A function (g, k) -> what the canvas holds at the texels k."""
    def f(g, k): u, v, w = where(g.P[k].astype(float), g.N[k].astype(float)); return (cv.at(u, v) * w).astype(np.float32)
    return f
def cut(cv, where, deep=.0026, ground=.16, filled=None, worn=.3):
    """then= of a look: cut or struck into it, dark at the bottom; filled: a paint colour rubbed into the lines."""
    import surface as su
    def f(m, g, k):
        q = on(cv, where)(g, k); su.engrave(m, g, k, q, deep, ground)
        if filled is not None: su.fill(m, g, k, q, filled, worn)
    return f
def painted(cv, where, colour=(.70, .69, .64), worn=.35, **kw):
    """then= of a look: paint put on by hand."""
    import surface as su
    return lambda m, g, k: su.paint_on(m, g, k, on(cv, where)(g, k), colour, worn, **kw)
def penned(cv, where, colour=(.012, .012, .016)):
    """then= of a look: a felt pen."""
    import surface as su
    return lambda m, g, k: su.ink(m, g, k, on(cv, where)(g, k), colour)
