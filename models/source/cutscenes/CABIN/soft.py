"""soft.py: grids of points that behave like cloth and stuffing. No Blender in here, numpy only.

A surface is a grid (rows, columns, 3) in studs. `wrinkle` gives it more cloth than it needs and lets the cloth find room for itself:
that is where every crease on the couch comes from."""
import numpy as np
PI = np.pi
A = lambda *x: np.array(x, float)
def S(x, a, b): t = np.clip((np.asarray(x, float) - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def mix(a, b, t): t = np.asarray(t, float); return a + (b - a) * (t[..., None] if np.ndim(a) and np.shape(a)[-1:] == (3,) and t.ndim and (np.ndim(b) == 1 or np.shape(t) != np.shape(b)) else t)
def bump(x, c, w): return np.exp(-((np.asarray(x, float) - c) / w) ** 2)

# ── noise ────────────────────────────────────────────────────────────────────
_T = np.random.default_rng(71).random(1 << 16).astype(np.float32)
def _h(i, j, k, s): return _T[(i * 73856093 ^ j * 19349663 ^ k * 83492791 ^ s * 2654435) & 0xffff]
def noise(P, f=1.0, seed=0, octaves=1, gain=.5):
    """smooth noise, about -1..1, at points (..., 3); f: how many bumps to a stud (a number or three)"""
    P = np.asarray(P, float) * f + seed * 17.13; out = 0.; a = 1.; tot = 0.
    for o in range(octaves):
        Q = P * 2 ** o + o * 5.7; I = np.floor(Q).astype(np.int64); F = Q - I; F = F * F * F * (F * (F * 6 - 15) + 10); x, y, z = I[..., 0], I[..., 1], I[..., 2]; fx, fy, fz = F[..., 0], F[..., 1], F[..., 2]; s = seed + 31 * o
        c = [[_h(x, y + b, z + d, s) * (1 - fx) + _h(x + 1, y + b, z + d, s) * fx for b in (0, 1)] for d in (0, 1)]
        v = (c[0][0] * (1 - fy) + c[0][1] * fy) * (1 - fz) + (c[1][0] * (1 - fy) + c[1][1] * fy) * fz
        out = out + a * (v * 2 - 1); tot += a; a *= gain
    return out / tot * 1.35
def noise2(s, t, f=1.0, seed=0, octaves=1, gain=.5): f = np.broadcast_to(np.asarray(f, float), (2,)); s, t = np.broadcast_arrays(s, t); return noise(np.stack([s * f[0], t * f[1], np.zeros(s.shape) + seed * .37], -1), 1.0, seed, octaves, gain)
def line(x, f=1.0, seed=0, octaves=1): x = np.asarray(x, float); return noise(np.stack([x * f, np.zeros_like(x), np.zeros_like(x)], -1), 1., seed, octaves)

# ── grids ────────────────────────────────────────────────────────────────────
def normals(P, wrap=False):
    if wrap: Q = np.concatenate([P[:, -2:-1], P, P[:, 1:2]], 1); du = (Q[:, 2:] - Q[:, :-2])
    else: du = np.gradient(P, axis=1) if P.shape[1] > 1 else P * 0
    dv = np.gradient(P, axis=0); n = np.cross(du, dv); l = np.linalg.norm(n, axis=-1, keepdims=True)
    return n / np.maximum(l, 1e-12)
def blur(P, r, c=None, wrap=False, hold=False):
    """soft: r, c how many rows and columns wide (sigma). hold: the rim stays where it is"""
    c = r if c is None else c; Q = np.asarray(P, float).copy()
    for ax, sg in ((0, r), (1, c)):
        if sg <= .01: continue
        n = max(int(np.ceil(sg * 2.6)), 1); k = np.exp(-.5 * (np.arange(-n, n + 1) / sg) ** 2); k /= k.sum(); pad = [(0, 0)] * Q.ndim; pad[ax] = (n, n)
        if wrap and ax == 1: body = Q[:, :-1]; R = np.concatenate([body[:, -n:], body, body[:, :n + 1]], 1)
        else:
            R = np.pad(Q, pad, mode='edge'); lo = np.take(Q, [0], ax); hi = np.take(Q, [-1], ax); m = Q.shape[ax]
            # mirrored through the end point, so that an edge neither shrinks nor curls
            idx = np.clip(np.arange(n, 0, -1), 0, m - 1); a = 2 * lo - np.take(Q, idx, ax); idx = np.clip(m - 1 - np.arange(1, n + 1), 0, m - 1); b = 2 * hi - np.take(Q, idx, ax); R = np.concatenate([a, Q, b], ax)
        Q = sum(w * np.take(R, np.arange(i, i + Q.shape[ax]), ax) for i, w in enumerate(k))
    if hold: P = np.asarray(P, float); Q[0], Q[-1] = P[0], P[-1]; Q[:, 0], Q[:, -1] = P[:, 0], P[:, -1]
    return Q
def lengths(P):
    """how far along the columns and down the rows each point lies, in studs, measured on the middle line"""
    d = np.linalg.norm(np.diff(P, axis=1), axis=-1).mean(0); e = np.linalg.norm(np.diff(P, axis=0), axis=-1).mean(1); return np.r_[0, np.cumsum(d)], np.r_[0, np.cumsum(e)]
def path(points, n, closed=False, smooth=True):
    """n points evenly along a line through some (Catmull-Rom)"""
    p = np.asarray(points, float)
    if smooth:
        q = np.concatenate([p[-1:], p, p[:2]]) if closed else np.concatenate([2 * p[:1] - p[1:2], p, 2 * p[-1:] - p[-2:-1]]); out = []
        for i in range(1, len(q) - 2):
            t = np.linspace(0, 1, 24, endpoint=False)[:, None]; a, b, c, d = q[i - 1], q[i], q[i + 1], q[i + 2]; out.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t ** 2 + (3 * b - a - 3 * c + d) * t ** 3))
        p = np.concatenate(out + [q[-2][None]])
    elif closed: p = np.concatenate([p, p[:1]])
    l = np.r_[0, np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]; s = np.linspace(0, l[-1], n); return np.stack([np.interp(s, l, p[:, k]) for k in range(p.shape[1])], 1)
def frames(L, up=(0, 1, 0), closed=False):
    """at each point of a line: along, side, up (up as near to `up` as may be)"""
    L = np.asarray(L, float); t = np.gradient(L, axis=0)
    if closed: t[0] = t[-1] = L[1] - L[-2]
    t /= np.maximum(np.linalg.norm(t, axis=1, keepdims=True), 1e-12); u = np.broadcast_to(np.asarray(up, float), t.shape); s = np.cross(t, u); s /= np.maximum(np.linalg.norm(s, axis=1, keepdims=True), 1e-9); return t, s, np.cross(s, t)
def tube(L, r, n=8, up=(0, 1, 0), closed=False, squash=1., arc=(0, 2 * PI)):
    """a round cord along a line: grid (n+1, len(L), 3), looking outward"""
    t, s, u = frames(L, up, closed); r = np.broadcast_to(np.asarray(r, float), (len(L),)); a = np.linspace(arc[0], arc[1], n + 1); return np.stack([L + (s * np.cos(w) + u * np.sin(w) * squash) * r[:, None] for w in a[::-1]])
def turn(P, axis, a, at=(0, 0, 0)):
    c, s = np.cos(a), np.sin(a); x, y, z = axis; l = np.sqrt(x * x + y * y + z * z); x, y, z = x / l, y / l, z / l; C = 1 - c
    R = np.array([[c + x * x * C, x * y * C - z * s, x * z * C + y * s], [y * x * C + z * s, c + y * y * C, y * z * C - x * s], [z * x * C - y * s, z * y * C + x * s, c + z * z * C]]); at = np.asarray(at, float); return (np.asarray(P, float) - at) @ R.T + at
class Frame:
    """CFrame.new(at) * CFrame.Angles(x, y, z), as the game writes it"""
    def __init__(self, at=(0, 0, 0), ang=(0, 0, 0), R=None):
        self.at = np.array(at, float)
        if R is None: R = turn(np.eye(3), (0, 0, 1), ang[2]).T; R = turn(np.eye(3), (0, 1, 0), ang[1]).T @ R; R = turn(np.eye(3), (1, 0, 0), ang[0]).T @ R
        self.R = R
    def __mul__(self, o): return Frame(self.at + self.R @ o.at, R=self.R @ o.R)
    def __call__(self, P): return np.asarray(P, float) @ self.R.T + self.at

def wrinkle(P, gu=.04, gv=.04, out=.06, inn=.02, bend=.5, it=160, seed=0, amp=.4, hold=(1, 1, 1, 1), wrap=False, pull=0., f=3., N=None):
    """More cloth than it needs over a shape: gu, gv how much more along the columns and down the rows (numbers or maps), out / inn how far it may stand off the shape or sink into it (numbers or maps).
    hold: top row, bottom row, first column, last column are sewn down. Folds stand along the way that has no more cloth."""
    P = np.asarray(P, float); H, W = P.shape[:2]; N = normals(P, wrap) if N is None else N; one = np.ones((H, W)); gu, gv, out, inn = (one * g for g in (gu, gv, out, inn))
    e = noise(P, f, seed + 5, 2); Q = P + N * (e * amp * np.minimum(out, .3))[..., None]
    lu = np.linalg.norm(P[:, 1:] - P[:, :-1], axis=-1) * (1 + (gu[:, 1:] + gu[:, :-1]) / 2); lv = np.linalg.norm(P[1:] - P[:-1], axis=-1) * (1 + (gv[1:] + gv[:-1]) / 2)
    ld = np.linalg.norm(P[1:, 1:] - P[:-1, :-1], axis=-1) * (1 + (gu + gv)[1:, 1:] / 2); lx = np.linalg.norm(P[1:, :-1] - P[:-1, 1:], axis=-1) * (1 + (gu + gv)[1:, 1:] / 2)
    b2u = np.linalg.norm(P[:, 3:] - P[:, :-3], axis=-1); b2v = np.linalg.norm(P[3:] - P[:-3], axis=-1); free = one.copy()
    if hold[0]: free[0] = 0
    if hold[1]: free[-1] = 0
    if hold[2]: free[:, 0] = 0
    if hold[3]: free[:, -1] = 0
    def link(a, b, l, k, least=False):
        d = b - a; n = np.linalg.norm(d, axis=-1); c = (n - l) / np.maximum(n, 1e-9) * k
        if least: c = np.minimum(c, 0)
        return d * c[..., None]
    for i in range(it):
        for D, sl_a, sl_b, L, k in ((1, np.s_[:, :-1], np.s_[:, 1:], lu, .5), (0, np.s_[:-1], np.s_[1:], lv, .5)):
            for o in (0, 1):
                ia = np.s_[:, o:W - 1:2] if D else np.s_[o:H - 1:2]; ib = np.s_[:, o + 1:W:2] if D else np.s_[o + 1:H:2]; m = np.s_[:, o::2] if D else np.s_[o::2]; d = link(Q[ia], Q[ib], L[m], .5); Q[ia] += d * free[ia][..., None]; Q[ib] -= d * free[ib][..., None]
        d = link(Q[:-1, :-1], Q[1:, 1:], ld, .16); Q[:-1, :-1] += d * free[:-1, :-1, None]; Q[1:, 1:] -= d * free[1:, 1:, None]; d = link(Q[:-1, 1:], Q[1:, :-1], lx, .16); Q[:-1, 1:] += d * free[:-1, 1:, None]; Q[1:, :-1] -= d * free[1:, :-1, None]
        # stiffness: a point wants to lie between its neighbours
        lap = np.zeros_like(Q); lap[:, 1:-1] += (Q[:, 2:] + Q[:, :-2]) / 2 - Q[:, 1:-1]; lap[1:-1] += (Q[2:] + Q[:-2]) / 2 - Q[1:-1]; l2 = lap.copy(); l2[:, 1:-1] -= (lap[:, 2:] + lap[:, :-2]) / 2; l2[1:-1] -= (lap[2:] + lap[:-2]) / 2; Q += (lap * bend * .08 + l2 * bend * .25) * free[..., None]
        if wrap: m = (Q[:, 0] + Q[:, -1]) / 2; Q[:, 0] = Q[:, -1] = m
        o = Q - P; h = (o * N).sum(-1); t = o - N * h[..., None]; h = np.clip(h - pull * h, -inn, out); tl = np.linalg.norm(t, axis=-1); lim = np.maximum(out, inn) * .8 + 1e-6; t *= np.minimum(1, lim / np.maximum(tl, 1e-9))[..., None]; Q = np.where(free[..., None] > 0, P + N * h[..., None] + t, Q)
    return Q

def patchy(P, f=.8, seed=0, lo=-.1, hi=.6): return S(noise(P, f, seed, 2), lo, hi)
def creases(P, lines, N=None, most=None):
    """Folds put in by hand: lines of (points in the grid's own lengths (s, t), how high, how wide). One side of a crease is steep, the other runs out. most: nothing stands higher than that."""
    ls, lt = lengths(P); s, t = np.meshgrid(ls, lt); h = np.zeros(s.shape); N = normals(P) if N is None else N
    for pts, high, wide in lines:
        L = path(pts, 24); pad = wide * 3; i0, i1 = np.searchsorted(lt, (L[:, 1].min() - pad, L[:, 1].max() + pad)); j0, j1 = np.searchsorted(ls, (L[:, 0].min() - pad, L[:, 0].max() + pad)); w = np.s_[i0:i1, j0:j1]; x, y = s[w], t[w]
        if x.size == 0: continue
        a, ab = L[:-1], np.diff(L, axis=0); px, py = x[..., None] - a[:, 0], y[..., None] - a[:, 1]; q = np.clip((px * ab[:, 0] + py * ab[:, 1]) / ((ab ** 2).sum(1) + 1e-12), 0, 1); dx, dy = px - q * ab[:, 0], py - q * ab[:, 1]; e = np.hypot(dx, dy); k = e.argmin(-1)[..., None]; g = lambda A: np.take_along_axis(A, k, -1)[..., 0]; d = g(e); sg = np.sign(ab[:, 0][k[..., 0]] * g(dy) - ab[:, 1][k[..., 0]] * g(dx)); al = (k[..., 0] + g(q)) / 23
        x = d * sg / (wide * (.45 + .85 * al)); env = S(al, 0, .14) * np.clip(1 - al, 0, 1) ** .9 * 1.35; h[w] += high * env * (np.exp(-np.clip(x, 0, None) ** 2 * 1.2) * (x > 0) + np.exp(-(x * 2.2) ** 2) * (x <= 0) - .5 * np.exp(-((x + .85) * 1.9) ** 2))
    if most: h = most * np.tanh(h / most)
    return P + N * h[..., None]
def fan(at, to, n, spread, long, high, wide, rng, bend=.12):
    """creases that run out from one place toward another"""
    at, to = np.asarray(at, float), np.asarray(to, float); w = np.arctan2(*(to - at)[::-1]); o = []
    for i in range(n):
        a = w + (i - (n - 1) / 2) * spread + rng.normal(0, spread * .25); d = np.array([np.cos(a), np.sin(a)]); l = long * rng.uniform(.55, 1.15); p = at + d * rng.uniform(.03, .12) * long; c = np.array([-d[1], d[0]]) * bend * l * rng.normal(0, 1); o.append(([p, p + d * l * .5 + c, p + d * l], high * rng.uniform(.6, 1.2), wide * rng.uniform(.7, 1.2)))
    return o
def pucker(a, b, way, gap, long, high, wide, rng):
    """short ones along a seam from a to b, each going off along `way`"""
    a, b, way = (np.asarray(x, float) for x in (a, b, way)); l = np.linalg.norm(b - a); o = []; x = gap * rng.uniform(.3, 1)
    while x < l - gap * .3:
        p = a + (b - a) * x / l; k = long * rng.uniform(.4, 1.3); w = way + (b - a) / l * rng.normal(0, .22); o.append(([p, p + w * k * .5 + rng.normal(0, .02, 2), p + w * k], high * rng.uniform(.35, 1.2), wide * rng.uniform(.7, 1.3))); x += gap * rng.uniform(.5, 1.6)
    return o
def sample(P, r, c):
    """a grid read between its points (rows r, columns c), straight lines"""
    H, W = P.shape[:2]; r0, c0 = np.clip(np.floor(r).astype(int), 0, H - 2), np.clip(np.floor(c).astype(int), 0, W - 2); sh = (1,) * (P.ndim - 2); fr, fc = (r - r0).reshape(-1, 1, *sh), (c - c0).reshape(1, -1, *sh); a, b = P[r0], P[r0 + 1]; return (a[:, c0] * (1 - fc) + a[:, c0 + 1] * fc) * (1 - fr) + (b[:, c0] * (1 - fc) + b[:, c0 + 1] * fc) * fr
def folds(P, gu=.04, gv=.02, out=.06, inn=.03, step=.10, fine=.35, spare=.8, seed=0, it=140, hold=(1, 1, 1, 1), wrap=False, f=1.6, bend=.8, even=0., amp=.4):
    """Cloth to spare, here and there: long soft folds first (on a grid of `step` studs), small ones on them after. spare: how many patches of it to a stud; even: how much of it is everywhere."""
    P = np.asarray(P, float); H, W = P.shape[:2]; one = np.ones((H, W)); N = normals(P, wrap); gu, gv, out, inn = (one * g for g in (gu, gv, out, inn)); pu, pv = even + (1 - even) * patchy(P, spare, seed), even + (1 - even) * patchy(P, spare, seed + 50); lu, lv = lengths(P)
    h, w = max(int(lv[-1] / step), 5) + 1, max(int(lu[-1] / step), 5) + 1; h, w = min(h, H), min(w, W); r, c = np.linspace(0, H - 1, h), np.linspace(0, W - 1, w); D = lambda G: sample(G, r, c); q = D(P); d = wrinkle(q, D(gu * pu), D(gv * pv), D(out), D(inn), bend, it, seed, amp, hold, wrap, f=f) - q
    U = sample(d, np.linspace(0, h - 1, H), np.linspace(0, w - 1, W)); U = blur(U, H / h * .55, W / w * .55, wrap); Q = P + U
    if fine: Q2 = wrinkle(Q, gu * pu * fine, gv * pv * fine, out * .3, inn * .3, .8, it // 2, seed + 3, .25, hold, wrap, f=f * 3); Q = blur(Q2, .7, .7, wrap)
    e = [np.ones(H), np.ones(W)]
    return Q
