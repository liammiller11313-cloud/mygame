"""Sheet metal: panels cut out of smooth surfaces, with grooves between them and their true normals. On top of geo.Piece."""
import math
import numpy as np
from mathutils import Vector
from mathutils.geometry import delaunay_2d_cdt
import geo
from geo import *

def line(p, q, n=1):
    """n points from p on, without q."""
    return [tuple(np.array(p, float) * (1 - i / n) + np.array(q, float) * i / n) for i in range(n)]

def inside(P, poly):
    x, y = P[:, 0], P[:, 1]; c = np.zeros(len(P), bool); q = np.asarray(poly)
    for a, b in zip(q, np.roll(q, -1, 0)):
        i = (a[1] > y) != (b[1] > y); d = b[1] - a[1]; c ^= i & (x < (b[0] - a[0]) * (y - a[1]) / (d if abs(d) > 1e-12 else 1e-12) + a[0])
    return c

def gap(P, poly):
    """How far each point is from an outline."""
    q = np.asarray(poly, float); r = np.full(len(P), 1e9)
    for a, b in zip(q, np.roll(q, -1, 0)):
        d = b - a; t = np.clip(((P - a) @ d) / max(d @ d, 1e-12), 0, 1); r = np.minimum(r, np.linalg.norm(P - a - t[:, None] * d, axis=1))
    return r

INSET = dict(gap=.045, seal=.05, round=.065, none=0., lip=.05)
DEPTH = dict(gap=.075, seal=0., round=0., none=0., lip=0.)

class Sheet(geo.Piece):
    def __init__(self, name, bend=None, **more):
        super().__init__(name, **more); self.N = []; self.rounds = []; self.bend = bend; self.unseen_ = []
    def add(self, verts, faces, mat, tint=(.5, .5, .5), g=None, k=(0, 0, 0), at=None, uv=None, flat=False, jitter=.03, u=None, n=None, bend=True):
        super().add(verts, faces, mat, tint, g, k, at, uv, flat, jitter, u)
        if self.bend and bend: self.V[-1] = self.bend(self.V[-1])
        self.N.append(np.full((len(self.V[-1]), 3), np.nan) if n is None else np.asarray(n, float))

    def panel(self, f, outline, kinds, mat, tint, holes=(), lines=(None, None), k=(0, 0, 0), mirror=False, flip=False, normals='true', off=0., soot=None, grid=None, uvs=1., groove=1., back=0., ref=None):
        """f(domain (n,2)) -> (n,3). outline: points; kinds: one word, or one for each edge. holes: [(points, kind)].
        lines: (a values, b values) whose crossings become corners inside; grid: a spacing for corners everywhere instead."""
        s = -1. if (np.sum(np.array(outline)[:, 0] * np.roll(np.array(outline)[:, 1], -1) - np.roll(np.array(outline)[:, 0], -1) * np.array(outline)[:, 1]) < 0) else 1.
        loops = [(outline if s > 0 else outline[::-1], kinds if isinstance(kinds, str) else (list(kinds) if s > 0 else list(kinds)[:-1][::-1] + [kinds[-1]]), 1)]
        for h, kd in holes:
            a = np.sum(np.array(h)[:, 0] * np.roll(np.array(h)[:, 1], -1) - np.roll(np.array(h)[:, 0], -1) * np.array(h)[:, 1]); loops.append((h if a > 0 else h[::-1], kd, -1))
        D, dep, blk, strips, cons, inner, edge_id = [], [], [], [], [], [], []
        for L, kd, sg in loops:
            L = np.array(L, float); n = len(L); kd = [kd] * n if isinstance(kd, str) else kd
            # the line moved inward by each edge's own inset
            d = np.roll(L, -1, 0) - L; nn = np.c_[-d[:, 1], d[:, 0]] / np.maximum(np.linalg.norm(d, axis=1), 1e-9)[:, None] * sg; ins = np.array([INSET[q] for q in kd])
            I = np.empty_like(L)
            for i in range(n):
                n0, n1, w0, w1 = nn[i - 1], nn[i], ins[i - 1], ins[i]; m = np.array([n0, n1]); dt = np.linalg.det(m)
                I[i] = L[i] + (np.linalg.solve(m, [w0, w1]) if abs(dt) > .15 else (n0 + n1) / 2 * max(w0, w1) if w0 == w1 or abs(dt) < 1e-6 else (n0 + n1) / 2 * (w0 + w1) / 2)
            b0 = len(D); ids = []
            for i in range(n): D.append(I[i]); dep.append(0.); blk.append(0.); ids.append(len(D) - 1)
            outer = []
            for i in range(n):
                q = {kd[i - 1], kd[i]}
                if np.allclose(I[i], L[i]): outer.append(ids[i]); 
                else:
                    D.append(L[i]); w = 'gap' if 'gap' in q else kd[i]; dep.append(max(DEPTH[a] for a in q) * groove); blk.append(1. if q & {'gap', 'seal'} else 0.); outer.append(len(D) - 1)
                if q & {'round', 'none'}: edge_id.append(outer[-1])
            for i in range(n):
                j = (i + 1) % n; a, b, c, e = ids[i], ids[j], outer[j], outer[i]; quad = [e, c, b, a] if sg > 0 else [a, b, c, e]; quad = [q for z, q in enumerate(quad) if q != quad[z - 1]]
                if len(set(quad)) > 2: strips.append(quad)
                cons.append((ids[i], ids[j]))
            inner.append(I)
            if sg < 0 and kd[0] in ('seal', 'lip'):      # the hole's own thickness
                # back edge
                e2 = []
                for i in range(n):
                    m = -(nn[i - 1] + nn[i]); m /= max(np.linalg.norm(m), 1e-6); D.append(L[i] + m * .09); dep.append(('at', outer[i], .1)); blk.append(1. if kd[0] == 'seal' else 0.); e2.append(len(D) - 1)
                for i in range(n): j = (i + 1) % n; strips.append([outer[i], outer[j], e2[j], e2[i]])
        P = np.zeros((0, 2))
        if grid:
            lo, hi = np.min(inner[0], 0), np.max(inner[0], 0); nx, ny = (max(int(round((hi[i] - lo[i]) / grid)), 1) for i in (0, 1)); P = np.array([(lo[0] + (hi[0] - lo[0]) * (i + (.5 if j % 2 else 0)) / nx, lo[1] + (hi[1] - lo[1]) * j / ny) for i in range(nx + 1) for j in range(ny + 1)], float)
        elif lines[0] is not None: P = np.array([(a, b) for a in lines[0] for b in lines[1]], float)
        core = sorted({v for c in cons for v in c})
        if len(P):
            lim = (grid or .3) * .42; i = inside(P, inner[0]) & (gap(P, inner[0]) > lim)
            for h in inner[1:]: i &= ~inside(P, h) & (gap(P, h) > lim)
            for p in P[i]: core.append(len(D)); D.append(p); dep.append(0.); blk.append(0.)
        at = {v: j for j, v in enumerate(core)}
        vv, _, ff, ov, _, _ = delaunay_2d_cdt([Vector(D[v]) for v in core], [(at[a], at[b]) for a, b in cons if a != b], [], 0, 1e-6)
        back_ = [core[o[0]] if o else None for o in ov]; F = []
        for t in ff:
            c = np.mean([vv[i][:] for i in t], 0)[None]
            if not inside(c, inner[0])[0] or any(inside(c, h)[0] for h in inner[1:]): continue
            for q in t:
                if back_[q] is None: D.append(np.array(vv[q][:])); dep.append(0.); blk.append(0.); back_[q] = len(D) - 1
            a = [back_[q] for q in t]; e1, e2 = np.array(D[a[1]]) - D[a[0]], np.array(D[a[2]]) - D[a[0]]
            F.append(a if e1[0] * e2[1] - e1[1] * e2[0] > 0 else a[::-1])
        F += strips; D = np.array([np.asarray(d, float) for d in D]); h = 1e-3
        X = f(D); da = f(D + (h, 0)) - f(D - (h, 0)); db = f(D + (0, h)) - f(D - (0, h)); N = np.cross(da, db); N /= np.maximum(np.linalg.norm(N, axis=1), 1e-12)[:, None]
        c = X - np.c_[X[:, 0] * 0, X[:, 1] * 0 + 1.6, np.clip(X[:, 2], -5, 5)] if ref is None else X - np.asarray(ref, float)
        flip = flip != (float((N * c).sum(1).mean()) < 0)
        if flip: N = -N
        dd = np.array([0. if isinstance(q, tuple) else q for q in dep]); X = X + N * (off - dd[:, None])
        for i, q in enumerate(dep):
            if isinstance(q, tuple): X[i] = f(D[q[1]][None])[0] + N[q[1]] * (off - q[2]); t = f(D[i][None])[0] - f(D[q[1]][None])[0]; N[i] = N[q[1]] * .35 + t / max(np.linalg.norm(t), 1e-9) * .9
        # the groove's bottom looks half outward
        low = np.array([not isinstance(q, tuple) and q > 0 for q in dep])
        if low.any():
            c = np.zeros_like(X); m = np.zeros(len(X))
            for quad in strips:
                hi_ = [v for v in quad if not low[v]]
                for v in quad:
                    if low[v] and hi_: c[v] += X[hi_].mean(0); m[v] += 1
            i = low & (m > 0); o = X[i] - c[i] / m[i][:, None]; o -= N[i] * (o * N[i]).sum(1)[:, None]; o /= np.maximum(np.linalg.norm(o, axis=1), 1e-9)[:, None]; N[i] = N[i] * .55 + o * .83
        K = np.tile(np.asarray(k, float), (len(D), 1)); K[:, 1] = np.maximum(K[:, 1], np.array(blk))
        if soot is not None: K[:, 0] = soot(X)
        if mat == 'crazed': K = np.c_[D, np.zeros(len(D))]
        U = D * uvs; faces = [list(q) for q in F]
        if flip: faces = [q[::-1] for q in faces]; U = U * (-1, 1)
        G = np.c_[D, np.zeros(len(D))]
        sides = [1] + ([-1] if mirror else [])
        for m in sides:
            Q = X * (m, 1, 1); W = N * (m, 1, 1); fc = faces if m > 0 else [q[::-1] for q in faces]; uu = U if m > 0 else U * (-1, 1)
            self.add(Q, fc, mat, tint, G, K, None, u=[[tuple(uu[v]) for v in q] for q in fc], n=W if normals == 'true' else None)
            for e in set(edge_id): self.rounds.append((len(self.V) - 1, e))
            if back:                                                        # its inside, dark
                self.add(Q - W * back, [q[::-1] for q in fc[:len(fc) - len(strips)]], 'dark', (.02, .02, .022), G, (0, 0, 0), None, u=[[tuple(uu[v] * (-1, 1)) for v in q[::-1]] for q in fc[:len(fc) - len(strips)]])

    def stitch(self, A_, B_, mat, tint, k=(0, 0, 0), closed=False, flip=False, n=None):
        """A band between two lines of points."""
        A_, B_ = np.asarray(A_, float), np.asarray(B_, float); n_ = len(A_); V = np.r_[A_, B_]; s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(A_, axis=0), axis=1))]; w = float(np.linalg.norm(B_ - A_, axis=1).mean()); F, U = [], []
        for i in range(n_ - 1):
            q = [i, i + 1, n_ + i + 1, n_ + i]; u = [(s[i], 0), (s[i + 1], 0), (s[i + 1], w), (s[i], w)]
            if flip: q = q[::-1]; u = [(-a, b) for a, b in u[::-1]]
            F.append(q); U.append(u)
        g = np.r_[np.c_[s, s * 0, s * 0], np.c_[s, s * 0 + w, s * 0]]; self.add(V, F, mat, tint, g, k, u=U, n=n)

    def build(self, mats, sharp=40):
        """As geo's, and then the true normals over it."""
        V = np.concatenate(self.V); N = np.concatenate(self.N); st = np.r_[0, np.cumsum([len(v) for v in self.V])]
        by = {}
        for a, e in self.rounds:
            i = st[a] + e
            if not np.isnan(N[i, 0]): by.setdefault(tuple(np.round(V[i], 2)), []).append(i)
        for ids in by.values():
            if len(ids) > 1:
                m = N[ids].sum(0); l = np.linalg.norm(m)
                if l > .7 * len(ids): N[ids] = m / l
        o = super().build(mats, sharp); me = o.data; import bpy
        c = np.empty(len(me.loops) * 3, np.float32); me.corner_normals.foreach_get('vector', c); c = c.reshape(-1, 3); v = np.empty(len(me.loops), np.int32); me.loops.foreach_get('vertex_index', v)
        W = np.c_[N[:, 0], -N[:, 2], N[:, 1]][v]; i = ~np.isnan(W[:, 0]); c[i] = W[i]
        me.normals_split_custom_set(c.tolist()); return o
