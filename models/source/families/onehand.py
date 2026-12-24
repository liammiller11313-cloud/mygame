"""onehand.py: skins for the guns that are held in one hand and open up in the other (Magnum357, FlareGun). Nothing in here knows a gun's measures: places are given in the gun's own studs."""
import math, numpy as np, surface as su, shape as sh
from surface import S, V, nz, mix, f32
STEEL = np.array((.40, .40, .39), f32)
def kind(f, name, colour=None): f.kind, f.colour = name, colour; return f
def over(f0, *then):
    def f(g, k): m = f0(g, k); [q(m, g, k) for q in then]; return m
    return kind(f, getattr(f0, 'kind', 'phosphate'), getattr(f0, 'colour', None))
def blob(p, c, r): return np.exp(-(((p - np.asarray(c, f32)) / np.asarray(r, f32)) ** 2).sum(1))

def coat(colour, metal, rough, seed, under=STEEL, wear=1.0, grain=1.0, scratches=26, dirt=.45, handled=(), along=(0, 1, 0), brushed=0.0, shine=.42, blotch=0.0, edge=1.0, pale=1.55):
    """A skin on metal: its own shade, its own grain; pale where it wears thin, bright only at the edges a holster rubs. handled: (place, reach, how much)."""
    def f(g, k):
        p = g.P[k]; m = su.Mat(len(p), colour, metal, rough); f1, _, id_ = su.cells(p, 330, seed + 3); fine, cloud, big = nz(p, 160, 2, seed + 1), nz(p, 11, 4, seed), nz(p, 3.2, 3, seed + 2)
        m.c *= (1 + .07 * cloud + .06 * big + grain * (.07 * fine + .14 * (id_ - .5)))[:, None]; m.r += (.04 * cloud + .04 * fine * grain).astype(f32); m.h += (grain * (.00006 * (id_ - .5) + .00003 * fine)).astype(f32)
        if blotch:                                                       # what years of oil, sweat and wiping leave: broad darker clouds, paler rubbed ones with a breath of straw in them
            w = V(p[:, 0] * 11, p[:, 1] * 8, p[:, 2] * 17); b = nz(w, 1, 4, seed + 41, gain=.58); y = nz(w * .8, 1, 3, seed + 42); d_ = S(b, .10, .62) * blotch; l_ = S(-b, .06, .60) * blotch
            m.c *= (1 - .22 * d_)[:, None]; m.c = mix(m.c, m.c * [1.40, 1.36, 1.28], .70 * l_); m.c = mix(m.c, m.c * [1.08, 1.0, .90], .6 * S(y, .15, .7) * blotch); m.r += (.07 * d_ - .05 * l_).astype(f32)
        if brushed: a, x, h = su.frame_of(p, along); line = nz(V(a * 4, x * 150, h * 150), 1, 2, seed + 9); m.c *= (1 + .12 * brushed * line)[:, None]; m.r += (.05 * brushed * line).astype(f32); m.h += (.00005 * brushed * line).astype(f32)
        thin = S(nz(p, 15, 4, seed + 6) + 1.15 * g.halo[k], .36, 1.25) * wear; m.c = mix(m.c, np.asarray(colour) * pale + .030, .45 * thin); m.r = mix(m.r, shine + .10, .4 * thin); m.m = np.maximum(m.m, .75 * thin)
        for c, r, much in handled:
            d = blob(p, c, r); a = np.clip(d * (.60 + .50 * nz(p, 48, 4, seed + 11, gain=.6) + .25 * nz(V(p[:, 0] * 90, p[:, 1] * 12, p[:, 2] * 90), 1, 2, seed + 12)) + .6 * g.halo[k] * d, 0, 1) * much; m.c = mix(m.c, np.asarray(under) * .50, a); m.m = np.maximum(m.m, .9 * a); m.r = mix(m.r, shine, .8 * a)
        su.line_wear(m, g, k, seed + 7, scratches, (.21, .21, .21), .42, (.012, .06)); e = S(1.10 * g.edge[k] * (.72 + .50 * nz(p, 46, 3, seed + 9) + .40 * nz(p, 7, 2, seed + 10)), .34, .70) * wear
        for c, r, much in handled: e = np.maximum(e, S(g.edge[k] * 1.4, .25, .7) * blob(p, c, r) * much)
        e = e * edge; m.c = mix(m.c, under, .90 * e); m.m = np.maximum(m.m, .97 * e); m.r = mix(m.r, .36, e); su.grime(m, g, k, p, dirt, (.022, .021, .0185)); return m
    return kind(f, 'blued', None)
def lines(on, across, pitch, deep=.0012, dark=.45, wide=(.0016, .0040)):
    """Fine cuts laid over a skin. on(p, n) -> where (0..1); across(p) -> the coordinate that runs over the cuts."""
    def f(m, g, k): p, n = g.P[k], g.N[k]; c = (1 - S(su.near(across(p), pitch), *wide)) * on(p, n); m.h -= deep * c; m.c *= (1 - dark * c)[:, None]
    return f
def deep(colour, at, axis, long, mouth=.5, rough=.62, metal=.4):
    """Looked into: bright at its mouth, black at its end. at: the middle of the mouth, axis: inward."""
    ax, c0 = np.asarray(axis, f32), np.asarray(at, f32)
    def f(g, k): p = g.P[k]; d = np.clip(((p - c0) @ ax) / long, 0, 1); m = su.Mat(len(p), colour, metal, rough); m.c *= ((1 - d) ** 2.2 * mouth + .05)[:, None]; m.c *= (1 + .2 * nz(V(p[:, 0] * 60, p[:, 1] * 9, p[:, 2] * 60), 1, 3, 77))[:, None]; m.r = mix(m.r, .85, S(d, .1, .6)); return m
    return kind(f, 'bore')

# ── a flat casting whose sides may bend ──────────────────────────────────────
def inside(P, L):
    x, y = P[:, 0], P[:, 1]; a, b = L, np.roll(L, -1, 0); c = np.zeros(len(P), bool)
    for (x0, y0), (x1, y1) in zip(a, b): c ^= ((y0 > y) != (y1 > y)) & (x < (x1 - x0) * (y - y0) / (y1 - y0 + 1e-30) + x0)
    return c
def casting(b, L, holes, bend, pid, half, where, levels, e=.0040, step=.060, off=.022, hole_pid=None, dens=1.05, longest=.6, hole_dens=.9):
    """An outline L (y, z) pushed through x, its broad faces with points inside them, so that `bend` (point -> point) goes through them softly. holes: outlines, cut right through.
    where(P) -> which places of a net of `step` studs get a point; levels: (inset, x) from the left face to the right one."""
    from mathutils import Vector, geometry
    m = b.mark(); I = sh.prism(b, L, sh.through('x'), levels, pid, dens=dens, longest=longest, caps=(False, False)); tops, lows = [], []
    for H in holes:
        hm = sh.inward_normals(H); G = np.array([[(x, *q) for q in H + hm * i] for i, x in ((-e, half), (0, half - e), (0, -half + e), (-e, -half))]); J = b.add(G.reshape(-1, 3)).reshape(4, len(H)); sh.grid(b, G, hole_pid or pid, idx=J, inward=True, dens=hole_dens); tops.append(J[0]); lows.append(J[-1])
    lo, hi = L.min(0), L.max(0); gy, gz = np.meshgrid(np.arange(lo[0], hi[0], step), np.arange(lo[1], hi[1], step)); gy = gy + (np.arange(gy.shape[0]) % 2)[:, None] * step / 2; F = np.stack([gy.ravel(), gz.ravel()], 1); F = F[where(F)]
    for s, rings in ((1, [I[-1], *tops]), (-1, [I[0], *lows])):
        Ls = [np.array([b.v[i][1:] for i in q]) for q in rings]; ok = inside(F, Ls[0]) & ~np.any([inside(F, q) for q in Ls[1:]], 0); E = np.concatenate([np.concatenate([q, np.roll(q, -1, 0)], 1) for q in Ls]); near = np.min([np.linalg.norm(F - (a_ + np.clip(((F - a_) @ (b_ - a_)) / max((b_ - a_) @ (b_ - a_), 1e-12), 0, 1)[:, None] * (b_ - a_)), axis=1) for a_, b_ in zip(E[:, :2], E[:, 2:])], 0); K = F[ok & (near > off)]
        P = np.concatenate(Ls + [K]); idx = np.concatenate([np.concatenate(rings), b.add([(s * half, *q) for q in K])]); ed, o = [], 0
        for q in Ls: ed += [(o + i, o + (i + 1) % len(q)) for i in range(len(q))]; o += len(q)
        V, _, T, back, _, _ = geometry.delaunay_2d_cdt([Vector(q) for q in P], ed, [], 0, 1e-7); k = sh.island(dens); mid = P.mean(0); bad = [tuple(round(c, 4) for c in V[i]) for i in range(len(V)) if not back[i]]; assert not bad, bad
        for t in T:
            c = np.mean([V[i] for i in t], 0)[None]
            if not inside(c, Ls[0])[0] or any(inside(c, q)[0] for q in Ls[1:]): continue
            ix = [int(idx[back[i][0]]) for i in t]; q = [np.array(V[i]) for i in t]; a = (q[1][0] - q[0][0]) * (q[2][1] - q[0][1]) - (q[1][1] - q[0][1]) * (q[2][0] - q[0][0])
            if a * s < 0: ix.reverse(); q.reverse()
            b.face(ix, [(s * (w[0] - mid[0]), w[1] - mid[1]) for w in q], k, pid)
    sh.moved(b, m, bend); return m
