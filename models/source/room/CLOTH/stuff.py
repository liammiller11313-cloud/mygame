"""stuff.py: the shapes that are upholstered: a cushion with its boxing and its piping, a shell over a profile, a flat end, a turned foot, a cord."""
import numpy as np, soft as so
from soft import S, bump, PI, Frame
from make import Grid

class Bent:
    """a place that also pushes things out of shape on the way: bend(P) in the thing's own axes"""
    def __init__(s, F, bend): s.F, s.R, s.bend = F, F.R, bend
    def __call__(s, P): P = np.asarray(P, float); return s.F(P + s.bend(P[..., 0], P[..., 1], P[..., 2]))
def push(x, y, z): return np.stack(np.broadcast_arrays(x, y, z), -1)

def chord(A, idx):
    """the line through only these of its points, as the coarse mesh has it, so that a piping lies on it and not beside it"""
    A = np.asarray(A, float); idx = np.sort(np.asarray(idx)); i = np.arange(len(A)); return np.stack([np.interp(i, idx, A[idx, k]) for k in range(A.shape[1])], 1)
def facing(P, want):
    """the grid with its columns turned round if it looks the wrong way"""
    n = so.normals(P); return P if (n * np.asarray(want, float)).sum(-1).mean() > 0 else P[:, ::-1]
def outward(P, mid): return P if (so.normals(P) * (P - np.asarray(mid, float))).sum(-1).mean() > 0 else P[:, ::-1]

def cord(piece, name, L, r, look, first, step=.24, strip=3., n=3, up=(0, 1, 0), away=None, closed=False, dens=.8, arc=None):
    """A piping along a line. Only its outer side is there. `first`: dict of the strips that are in the picture already, so that every length of cord shares one strip. away: at each point, where the cord's open side looks away from."""
    L = np.asarray(L, float); total = np.linalg.norm(np.diff(L, axis=0), axis=1).sum(); k = max(int(round(total / strip)), 1); t, sd, u = so.frames(L, up, closed); out = []
    if away is None: away = u
    away = np.asarray(away, float); away = away - t * (away * t).sum(-1, keepdims=True); away /= np.maximum(np.linalg.norm(away, axis=1, keepdims=True), 1e-9); side = np.cross(t, away); a = np.linspace(*(arc or (-2.36, 2.36)), 13); T = np.stack([L + (away * np.cos(w) + side * np.sin(w)) * r for w in a]); T = T if (so.normals(T)[6] * away).sum() > 0 else T[::-1]
    N = so.normals(T); m = len(L) - 1
    for i in range(k):
        i0, i1 = int(round(i * m / k)), int(round((i + 1) * m / k)); P = T[:, i0:i1 + 1]; real = max(int(round(total / k / step)), 1); nm = '%s%d' % (name, i); key = (look, 'cord'); tw = first.get(key)
        out.append(Grid(piece, nm, P, n + 1, real + 1, look, dens=dens, twin=tw, soft=0, N=N[:, i0:i1 + 1], size=(strip, r * 3.5)))
        if tw is None: first[key] = nm
    return out

def cushion(piece, name, F, sx, sy, sz, look, crown=.15, corner=.14, bulge=.05, step=.032, low=(9, 12, 4), sag=None, gu=.03, gv=.03, out=.045, inn=.02, seed=0, strip_look=None, sides=1., firsts=None, pipe=.045, pipe_look=None, back_pipe=0., dens=1., sdens=.8, power=3.2, puck=.010, tension=None, full=False, cut=None, step_pipe=.21, edge_low=None):
    """Lying down: x wide, y thick (the face looks up), z deep, front at -z. F puts it into the room. sag(x, z) -> how far the face is down there. full: the boxing runs all the way round. Gives the grids."""
    nx, nz = int(sx / step) + 1, int(sz / step) + 1; U, Vv = np.linspace(-1, 1, nx), np.linspace(1, -1, nz); u, v = np.meshgrid(U, Vv); x, z = u * sx / 2, v * sz / 2; ax, az = sx / 2 - corner, sz / 2 - corner; dx, dz = np.maximum(np.abs(x) - ax, 0), np.maximum(np.abs(z) - az, 0); m = np.maximum(dx, dz); l = np.hypot(dx, dz); k = np.where((dx > 0) & (dz > 0), m / np.maximum(l, 1e-9), 1); X = np.sign(x) * (np.minimum(np.abs(x), ax) + dx * k); Z = np.sign(z) * (np.minimum(np.abs(z), az) + dz * k)
    rise = (1 - np.abs(u) ** power) * (1 - np.abs(v) ** (power * .8)); Y = sy / 2 + crown * rise ** .8
    if sag is not None: Y = Y - sag(X, Z) * np.minimum(rise * 4, 1)
    P = np.stack([X, Y, Z], -1); near = np.minimum(rise * 5, 1); W = so.folds(P, gu(X, Z) if callable(gu) else gu, gv, out * near, inn * near, seed=seed, spare=.7); rng = np.random.default_rng(seed); lu, lv = so.lengths(W); a_, b_ = lu[-1], lv[-1]; ls = []
    for (p0, p1, w_) in (((0, b_), (a_, b_), (0, -1)), ((0, 0), (a_, 0), (0, 1)), ((0, 0), (0, b_), (1, 0)), ((a_, 0), (a_, b_), (-1, 0))): ls += so.pucker(p0, p1, w_, .17, .20, puck, .035, rng)
    if tension: ls += tension(a_, b_, rng)
    ls = [([np.clip(q, (.03, .03), (a_ - .03, b_ - .03)) for q in l_], h_, w_) for l_, h_, w_ in ls]; W = so.creases(W, ls, most=.045)
    rim = np.concatenate([P[:, 0], P[-1, 1:], P[::-1, -1][1:]]); keep = [0, nz - 1, nz + nx - 2, 2 * nz + nx - 3]
    if full: rim = np.concatenate([rim, P[0, ::-1][1:]])
    n = len(rim); t = np.gradient(rim[:, (0, 2)], axis=0)
    if full: t[0] = t[-1] = rim[1, (0, 2)] - rim[-2, (0, 2)]
    t /= np.linalg.norm(t, axis=1, keepdims=True); o = np.stack([-t[:, 1], t[:, 0]], 1); o = o * np.sign((o * rim[:, (0, 2)]).sum(1).mean()); o = so.blur(o[:, None], 2, 0)[:, 0]; ny = max(int(sy / step) + 1, 9); q = np.linspace(0, 1, ny); B = np.stack([np.stack([rim[:, 0] + o[:, 0] * bulge * np.sin(PI * a), rim[:, 1] - sy * a, rim[:, 2] + o[:, 1] * bulge * np.sin(PI * a)], 1) for a in q]); B = outward(B, (0, 0, 0)); flip = np.abs(B[0, 0] - rim[0]).sum() > 1e-6 and not full
    B = so.folds(B, .05, .02, bulge * .7 + .01, .012, seed=seed + 7, hold=(1, 1, 0, 0), wrap=full, step=.08); l_ = so.lengths(B)[0][-1]; B = so.creases(B, so.pucker((0, 0), (l_, 0), (0, 1), .24, .22, puck, .035, rng) + so.pucker((0, sy), (l_, sy), (0, -1), .24, .22, puck, .035, rng))
    r_, c_, h_ = low; ends = lambda n, k: np.unique(np.r_[0, 2, 6, np.round(np.linspace(15, n - 16, max(k - 6, 2))).astype(int), n - 7, n - 3, n - 1]); cx, cz = ends(nx, c_), ends(nz, r_)
    sc = np.concatenate([cz, nz - 1 + cx, nz + nx - 2 + cz] + ([2 * nz + nx - 3 + cx] if full else []))
    if edge_low: a = nz - 1; e = np.arange(0, nz, edge_low); sc = np.concatenate([[0], a - cz[cz < a * .3], a + cx, nz + nx - 2 + cz[cz < a * .3], [n - 1]])
    sc = np.unique(np.clip(sc, 0, n - 1)); sc = n - 1 - sc if flip else sc
    g = [Grid(piece, name + 'Face', F(W), cz, cx, look, dens=dens, soft=(1.6, 2.2), info=dict(lx=X, lz=Z, half=(sx / 2, sz / 2)))]
    g.append(Grid(piece, name + 'Side', F(B), h_, np.sort(sc), strip_look or look, dens=sdens, soft=(1., 2.), wrap=full))
    if firsts is not None:
        O = np.stack([o[:, 0], np.full(n, .9), o[:, 1]], 1); rim = chord(rim, n - 1 - sc if flip else sc); a = 0 if full else int(nz * (1 - sides)); L = rim[a:n - a] + np.stack([o[a:n - a, 0], np.zeros(n - 2 * a), o[a:n - a, 1]], 1) * pipe * .35; L = so.blur(L[:, None], 1.5, 0)[:, 0]; g += cord(piece, name + 'Cord', F(L), pipe, pipe_look or look, firsts, away=O[a:n - a] @ F.R.T, closed=full, step=step_pipe)
        if back_pipe: a = int(nz * (1 - back_pipe)); L = rim[a:n - a] + np.stack([o[a:n - a, 0], np.zeros(n - 2 * a), o[a:n - a, 1]], 1) * pipe * .35 - np.array([0, sy, 0]); L = so.blur(L[:, None], 1.5, 0)[:, 0]; O2 = O * (1, -1, 1); g += cord(piece, name + 'Under', F(L), pipe, pipe_look or look, firsts, away=O2[a:n - a] @ F.R.T, step=step_pipe)
    return g

def disc(piece, name, L, core, look, want, puff=.05, rings=4, cols=20, low=None, dens=1., fine=24, wr=0., seed=0):
    """A flat end with an outline L (n, 3): it closes in on `core` (a point for each point of the outline) and stands out a little in the middle."""
    L, core = np.asarray(L, float), np.broadcast_to(np.asarray(core, float), np.shape(L)); w = np.asarray(want, float); t = np.linspace(0, 1, fine) ** .9; P = np.stack([L + (core - L) * a + w * puff * (1 - (1 - a) ** 2.2) for a in t]); R = facing(P, w); back = np.abs(R[0, 0] - P[0, 0]).sum() > 1e-9; P = R; n = P.shape[1]
    if not np.isscalar(cols): cols = sorted(n - 1 - np.array(cols)) if back else cols      # the same corners as the shell it closes
    if wr: Q = so.folds(P, wr, .01, .03, .01, seed=seed, hold=(1, 1, 0, 0)); k = S(np.linspace(0, 1, fine), 1., .6)[:, None, None]; P = P + (Q - P) * k; P[:, 0], P[:, -1] = Q[:, 0] * 0 + R[:, 0], R[:, -1]
    # where it closes there is no direction left to measure
    N = so.normals(P); k = S(np.linspace(0, 1, fine), .97, .7)[:, None, None]; N = N * k + w * (1 - k); N /= np.maximum(np.linalg.norm(N, axis=-1, keepdims=True), 1e-9); return Grid(piece, name, P, low or [0, int(fine * .22), int(fine * .55), fine - 1][:rings], cols, look, dens=dens, soft=(0, .8), N=N)

def turned(piece, name, F, prof, look, n=9, dens=.8, twin=None, fine=40, rows=None):
    """Out of the lathe: prof [(radius, y)] from the top down, round y."""
    p = np.asarray(prof, float); a = np.linspace(0, 2 * PI, fine + 1); q = so.path(p, 24) if rows is None else p; P = np.stack([np.stack([r * np.cos(a), np.full(fine + 1, y), r * np.sin(a)], 1) for r, y in q]); P = outward(P, (0, p[:, 1].mean(), 0)); P[:, -1] = P[:, 0]
    return Grid(piece, name, F(P), rows or 4, n + 1, look, dens=dens, twin=twin, soft=0, wrap=True)

def button(piece, name, F, r, look, twin=None, high=.05):
    """a covered button, its middle at F, looking up"""
    a = np.linspace(0, 2 * PI, 25); P = np.stack([np.stack([x * np.cos(a), np.full(25, h), x * np.sin(a)], 1) for x, h in ((r * .1, high), (r * .5, high * .88), (r * .85, high * .5), (r, 0), (r * .92, -.03))]); P = outward(P, (0, -.2, 0)); P[:, -1] = P[:, 0]; return Grid(piece, name, F(P), [0, 2, 3, 4], 9, look, dens=.8, twin=twin, soft=0, wrap=True)
