"""Shapes for what stands on the walls. Everything is written in the room's own frame (Y up, the TV toward -Z), with the
same C(x, y, z) and A(rx, ry, rz) the game's code uses, and only turned to Blender's Z up when the mesh is made.
Every vertex carries what the paints go by: G (its place on its own board in studs, x along the grain), T (its color)
and K (three free numbers: book bands, how much wear...)."""
import math, zlib
import numpy as np

def C(x=0, y=0, z=0):
    m = np.eye(4); m[:3, 3] = (x, y, z); return m
def A(rx=0, ry=0, rz=0):
    cx, sx, cy, sy, cz, sz = math.cos(rx), math.sin(rx), math.cos(ry), math.sin(ry), math.cos(rz), math.sin(rz)
    m = np.eye(4)
    m[:3, :3] = np.array([[1, 0, 0], [0, cx, -sx], [0, sx, cx]]) @ np.array([[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]]) @ np.array([[cz, -sz, 0], [sz, cz, 0], [0, 0, 1]])
    return m
def at_point(m, p):
    return (m[:3, :3] @ np.asarray(p, float)) + m[:3, 3]
def look(p, to, up=(0, 1, 0)):
    """+Y of it runs from p to `to`."""
    p, to = np.array(p, float), np.array(to, float)
    y = to - p; y /= np.linalg.norm(y)
    if abs(np.dot(y, up)) > .97: up = (1, 0, 0)
    x = np.cross(y, np.array(up, float)); x /= np.linalg.norm(x)
    z = np.cross(x, y)
    m = np.eye(4); m[:3, 0], m[:3, 1], m[:3, 2], m[:3, 3] = x, y, z, p
    return m

def rgb(r, g, b):
    c = np.array([r, g, b]) / 255.
    return tuple(np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4))

def unfold(V, F):
    """The faces of a closed block laid flat like paper: the biggest in the middle, the others folded out round it. -> uv of every corner of every face."""
    V = np.asarray(V, float); n = len(F); area, frames = [], []
    for f in F:
        P = V[f]; N = sum(np.cross(P[i] - P[0], P[i + 1] - P[0]) for i in range(1, len(f) - 1)); a = np.linalg.norm(N); area.append(a / 2)
        x = P[1] - P[0]; x /= max(np.linalg.norm(x), 1e-12); y = np.cross(N / max(a, 1e-12), x); frames.append(np.c_[(P - P[0]) @ x, (P - P[0]) @ y])
    edges = {}
    for i, f in enumerate(F):
        for j in range(len(f)): edges.setdefault((f[j], f[(j + 1) % len(f)]), []).append((i, j))
    out = [None] * n
    while any(o is None for o in out):
        first = max((i for i in range(n) if out[i] is None), key=lambda i: area[i]); out[first] = frames[first] + 0
        while True:
            best = None
            for i in range(n):
                if out[i] is None: continue
                f = F[i]
                for j in range(len(f)):
                    a, b = f[j], f[(j + 1) % len(f)]
                    for (o, k) in edges.get((b, a), []):
                        if out[o] is None:
                            l = np.linalg.norm(V[a] - V[b]) + .3 * min(area[o], 4) ** .5
                            if best is None or l > best[0]: best = (l, i, j, o, k)
            if best is None: break
            _, i, j, o, k = best; p, q = out[i][j], out[i][(j + 1) % len(F[i])]; r = frames[o]; a, b = r[k], r[(k + 1) % len(F[o])]      # a lies on q, b on p
            d0, d1 = b - a, p - q; t = math.atan2(d1[1], d1[0]) - math.atan2(d0[1], d0[0]); c, s = math.cos(t), math.sin(t)
            out[o] = (r - a) @ np.array([[c, s], [-s, c]]) + q
            # the corners they share are the same to the last digit, so that the two stay one island
            out[o][k] = q; out[o][(k + 1) % len(F[o])] = p
    return out

class Piece:
    def __init__(self, name, **more):
        self.name, self.more = name, more
        self.V, self.G, self.T, self.K = [], [], [], []
        self.F, self.M, self.UV, self.flat, self.U, self.D = [], [], [], [], [], []; self.part = []; self.dens = 1.; self.unseen = set()
        self.n = 0; self.parts = 0
        self.rng = np.random.default_rng(zlib.crc32(name.encode())); self.subs, self.kinds, self.twin, self.tri = [], {}, None, False

    def sub(self, key, originals=1):
        """A thing that is there many times: the first ones have a place of their own in the picture, all others share it (bake.py's twins)."""
        k = self.kinds.setdefault(key, []); q = Piece('%s.%s%d' % (self.name, key, len(k))); q.tri = True; q.dens = self.dens
        q.twin = k[len(k) % originals].name if len(k) >= originals else None; k.append(q); self.subs.append(q); return q

    def add(self, verts, faces, mat, tint=(.5, .5, .5), g=None, k=(0, 0, 0), at=None, uv=None, flat=False, jitter=.05, u=None):
        verts = np.asarray(verts, float).reshape(-1, 3)
        self.parts += 1
        g = verts.copy() if g is None else np.asarray(g, float).reshape(-1, 3)
        g = g + self.rng.uniform(-40, 40, 3)
        t = np.array(tint, float) * (1 + self.rng.uniform(-jitter, jitter))
        if at is not None: verts = verts @ at[:3, :3].T + at[:3, 3]
        k = np.asarray(k, float)
        self.V.append(verts); self.G.append(g); self.T.append(np.tile(t, (len(verts), 1)) if t.ndim == 1 else t)
        self.K.append(np.tile(k, (len(verts), 1)) if k.ndim == 1 else k)
        if u is None: u = unfold(verts, faces)
        for i, f in enumerate(faces):
            self.U.append(np.asarray(u[i], float) + (self.parts * 100, 0)); self.D.append(self.dens)
            self.F.append([v + self.n for v in f]); self.M.append(mat)
            self.UV.append(uv[i] if uv is not None else None); self.flat.append(flat); self.part.append((self.parts, mat))
        self.n += len(verts)

    # ── a block with its edges taken off ───────────────────────────────────
    def box(self, size, at, mat, tint=(.5, .5, .5), bev=.02, grain='x', skip='', k=(0, 0, 0), jitter=.05):
        """skip: faces nobody sees, as in '-z -y'."""
        h = np.array(size, float) / 2; bev = min(bev, h.min() * .7)
        off = skip.split(); gone = {('xyz'.index(s[1]), 1 if s[0] == '+' else -1) for s in off}
        V, idx, F = [], {}, []
        for sx in (-1, 1):
            for sy in (-1, 1):
                for sz in (-1, 1):
                    s = (sx, sy, sz)
                    for a in range(3):
                        if (a, s[a]) in gone: continue
                        p = h * s
                        for b in range(3):
                            if b != a and (b, s[b]) not in gone: p[b] -= bev * s[b]
                        idx[s, a] = len(V); V.append(p)
        def face(ids, n):
            P = np.array([V[i] for i in ids]); c = np.cross(P[1] - P[0], P[2] - P[0])
            F.append(ids if np.dot(c, n) > 0 else ids[::-1])
        for a in range(3):
            b, c = (a + 1) % 3, (a + 2) % 3
            for sa in (-1, 1):
                if (a, sa) in gone: continue
                ids = []
                for sb, sc in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                    s = [0, 0, 0]; s[a], s[b], s[c] = sa, sb, sc; ids.append(idx[tuple(s), a])
                n = np.zeros(3); n[a] = sa; face(ids, n)
            for sb in (-1, 1):
                for sc in (-1, 1):
                    if (b, sb) in gone or (c, sc) in gone: continue
                    s0, s1 = [0, 0, 0], [0, 0, 0]
                    s0[a], s0[b], s0[c] = -1, sb, sc; s1[a], s1[b], s1[c] = 1, sb, sc
                    n = np.zeros(3); n[b], n[c] = sb, sc
                    face([idx[tuple(s0), b], idx[tuple(s1), b], idx[tuple(s1), c], idx[tuple(s0), c]], n)
        for sx in (-1, 1):
            for sy in (-1, 1):
                for sz in (-1, 1):
                    s = (sx, sy, sz)
                    if all((s, a) in idx for a in range(3)): face([idx[s, 0], idx[s, 1], idx[s, 2]], np.array(s, float))
        V = np.array(V); o = {'x': [0, 1, 2], 'y': [1, 0, 2], 'z': [2, 0, 1]}[grain]
        self.add(V, F, mat, tint, V[:, o], k, at, jitter=jitter)

    # ── a lathe: [(radius, height)], along +Y ──────────────────────────────
    def lathe(self, prof, at, mat, tint=(.5, .5, .5), seg=20, k=(0, 0, 0), start=0, close=(False, False), squash=(1, 1), wob=None, arc=1., flat=False, jitter=.05, round_=False):
        prof = np.array(prof, float); n = len(prof)
        full = arc >= 1.; cols = seg + 1        # one more than needed: the last column has its own G, so no smear at the seam
        V, G = [], []
        s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(prof, axis=0), axis=1))]
        rm = max(prof[:, 0].mean(), 1e-3)
        for i, (r, y) in enumerate(prof):
            for j in range(cols):
                a = start + math.tau * arc * j / seg
                rr = r * (1 + (wob(a if j < seg or not full else start, y) if wob else 0))
                V.append((rr * math.cos(a) * squash[0], y, rr * math.sin(a) * squash[1]))
                G.append((a * rm, s[i], 0) if round_ else (s[i], a * rm, 0))
        F = []
        for i in range(n - 1):
            for j in range(seg):
                a, b = i * cols + j, i * cols + j + 1
                c, d = b + cols, a + cols
                if prof[i, 0] < 1e-6: F.append([a, d, c])
                elif prof[i + 1, 0] < 1e-6: F.append([a, d, b])
                else: F.append([a, d, c, b])
        for which, i in ((0, 0), (1, n - 1)):
            if close[which]:
                V.append((0, prof[i, 1], 0)); G.append((s[i] + prof[i, 0], 0, 0)); m = len(V) - 1
                for j in range(seg):
                    a, b = i * cols + j, i * cols + j + 1
                    F.append([m, a, b] if which == 0 else [m, b, a])
        # steep stretches are unrolled, flat ones stay discs
        steep = [abs(prof[i + 1, 1] - prof[i, 1]) > .62 * abs(prof[i + 1, 0] - prof[i, 0]) for i in range(n - 1)]; runs, i = [], 0
        while i < n - 1:
            j = i
            while j + 1 < n - 1 and steep[j + 1] == steep[i]: j += 1
            runs.append((i, j)); i = j + 1
        U = []; rr_ = prof[:, 0]
        for f in F:
            top = [v // cols for v in f if v < n * cols]; i = min(min(top), n - 2) if len(set(top)) > 1 else -1
            if i < 0:                                                   # a cap
                U.append([(V[v][0] + (500 if f[0] == n * cols else 900), V[v][2] * (1 if prof[-1, 1] else 1)) for v in f]); continue
            a, b = next(r for r in runs if r[0] <= i <= r[1])
            if steep[i]:
                m = max(np.sum(s[a + 1:b + 2] - s[a:b + 1]) and float(np.sum((rr_[a:b + 1] + rr_[a + 1:b + 2]) / 2 * (s[a + 1:b + 2] - s[a:b + 1])) / (s[b + 1] - s[a])), 1e-3)
                U.append([((v % cols) * math.tau * arc / seg * m, s[v // cols] + 50 * a) for v in f])
            else: U.append([(V[v][0] + 50 * a, V[v][2] + 300) for v in f])
        self.add(V, F, mat, tint, G, k, at, flat=flat, jitter=jitter, u=U)

    # ── a round line through points ────────────────────────────────────────
    def tube(self, P, r, mat, tint=(.5, .5, .5), seg=8, at=None, ends=True, k=(0, 0, 0), flat=(1, 1), up=None, jitter=.05):
        P = np.array(P, float); n = len(P); r = np.broadcast_to(np.asarray(r, float), (n,))
        T = np.gradient(P, axis=0); ring = np.allclose(P[0], P[-1]); T = np.r_[[P[1] - P[-2]], T[1:-1], [P[1] - P[-2]]] if ring else T; T /= np.linalg.norm(T, axis=1)[:, None]
        u = np.array(up if up is not None else (0, 1, 0), float)
        if abs(np.dot(u, T[0])) > .95: u = np.array([1., 0, 0])
        V, G = [], []; s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]
        for i in range(n):
            u = u - T[i] * np.dot(u, T[i]); u /= np.linalg.norm(u); w = np.cross(T[i], u)
            for j in range(seg + 1):
                a = math.tau * j / seg
                V.append(P[i] + r[i] * (math.cos(a) * u * flat[0] + math.sin(a) * w * flat[1])); G.append((s[i], a * r.mean(), 0))
        F = []; c = seg + 1
        for i in range(n - 1):
            for j in range(seg): F.append([i * c + j, i * c + j + 1, (i + 1) * c + j + 1, (i + 1) * c + j])
        if ends:
            for i, sgn in ((0, -1), (n - 1, 1)):
                V.append(P[i] + T[i] * r[i] * .45 * sgn); G.append((s[i] + r[i] * sgn, 0, 0)); m = len(V) - 1
                for j in range(seg):
                    a, b = i * c + j, i * c + j + 1
                    F.append([m, b, a] if sgn < 0 else [m, a, b])
        rm = float(r.mean()); U = []
        for f in F:
            if f[0] >= n * c: a, b = f[1], f[2]; e = s[f[1] // c] + (.7 * rm if f[1] // c else -.7 * rm); U.append([((a % c + b % c) / 2 * math.tau / seg * rm, e)] + [((v % c) * math.tau / seg * rm, s[v // c]) for v in f[1:]])
            else: U.append([((v % c) * math.tau / seg * rm, s[v // c]) for v in f])
        self.add(V, F, mat, tint, G, k, at, jitter=jitter, u=U)

    # ── an outline (a, b) seen from +Z, pushed from z0 to z1, its front edge softened ─────
    def slab(self, L, z0, z1, at, mat, tint=(.5, .5, .5), bev=.015, back=False, grain='x', k=(0, 0, 0), front=True, uv=False, jitter=.05):
        L = np.array(L, float)
        if np.sum(L[:, 0] * np.roll(L[:, 1], -1) - np.roll(L[:, 0], -1) * L[:, 1]) < 0: L = L[::-1]
        n = len(L); d0 = L - np.roll(L, 1, 0); d1 = np.roll(L, -1, 0) - L
        nn = lambda d: np.c_[-d[:, 1], d[:, 0]] / np.maximum(np.linalg.norm(d, axis=1), 1e-9)[:, None]
        a, b = nn(d0), nn(d1); m = (a + b) / np.maximum(1 + (a * b).sum(1), .35)[:, None]
        rings = ([(0, z0)] if not back else [(bev, z0), (0, z0 + bev)]) + ([(0, z1 - bev), (bev, z1)] if front and bev > 0 else [(0, z1)])
        V, F = [], []
        for ins, z in rings:
            Q = L + m * ins; V += [(p[0], p[1], z) for p in Q]
        for i in range(len(rings) - 1):
            for j in range(n):
                q = (j + 1) % n; F.append([i * n + j, i * n + q, (i + 1) * n + q, (i + 1) * n + j])
        V = np.array(V)
        def fan(i, turn):
            ids = [i * n + j for j in range(n)]; F.append(ids[::-1] if turn else ids)
        if front: fan(len(rings) - 1, False)
        if back: fan(0, True)
        o = {'x': [0, 1, 2], 'y': [1, 0, 2]}[grain]
        ln = np.r_[0, np.cumsum(np.linalg.norm(np.roll(L, -1, 0) - L, axis=1))]; U = []; nr = len(rings); wall = 1 if back else 0
        for q, f in enumerate(F):
            i = q // n if q < (nr - 1) * n else -1
            if i == wall:
                j = q % n; U.append([(ln[j], 700 + rings[i][1]), (ln[j + 1], 700 + rings[i][1]), (ln[j + 1], 700 + rings[i + 1][1]), (ln[j], 700 + rings[i + 1][1])])
            else: U.append([(V[v][0] + (300 if (i >= 0 and i < wall) or (i < 0 and back and q == len(F) - 1) else 0), V[v][1]) for v in f])
        self.add(V, F, mat, tint, V[:, o], k, at, jitter=jitter, u=U)

    # ── a molding: a cross section (a, b) run along +X from x0 to x1; a is up (+Y), b is out (+Z) ────
    def run(self, prof, x0, x1, at, mat, tint=(.5, .5, .5), ends=(False, False), miter=(0, 0), k=(0, 0, 0), jitter=.05, cuts=1):
        """The profile goes from its foot over the front to its top. miter: how far x moves for each stud of a, at both ends."""
        P = np.array(prof, float); n = len(P); V, F, G = [], [], []
        s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]
        for i in range(cuts + 1):
            f = i / cuts
            for j, (a, b) in enumerate(P):
                x = (x0 + miter[0] * a) * (1 - f) + (x1 + miter[1] * a) * f
                V.append((x, a, b)); G.append((x, s[j], 0))
        for i in range(cuts):
            for j in range(n - 1): F.append([i * n + j, (i + 1) * n + j, (i + 1) * n + j + 1, i * n + j + 1])
        self.add(V, F, mat, tint, G, k, at, jitter=jitter, u=[[(G[v][0], G[v][1]) for v in f] for f in F])
        for which, i, x in ((0, 0, x0), (1, cuts, x1)):
            if ends[which]:
                Q = [(x + miter[which] * a, a, b) for a, b in P]
                ids = list(range(n)); f = ids[::-1] if which == 0 else ids      # the back edge closes it
                self.add(Q, [f[::-1]], mat, tint, [(b, a, x) for a, b in P], k, at, jitter=jitter)

    # ── rectangles in one another: a frame, a door panel ───────────────────
    def rects(self, rings, at, mat, tint=(.5, .5, .5), fill=None, k=(0, 0, 0), jitter=.05):
        """rings: [(half wide, half high, z)], from outside in. Each side is a board of its own, mitred. fill: material, tint, uv? of the middle."""
        corner = lambda r: [(-r[0], -r[1], r[2]), (r[0], -r[1], r[2]), (r[0], r[1], r[2]), (-r[0], r[1], r[2])]
        s = [0.]
        for p, q in zip(rings, rings[1:]): s.append(s[-1] + math.hypot(min(p[0] - q[0], 9), p[2] - q[2]))
        for e in range(4):
            V, G, F = [], [], []
            for i, r in enumerate(rings):
                c = corner(r); a, b = np.array(c[e]), np.array(c[(e + 1) % 4])
                V += [a, b]; ax = 0 if e % 2 == 0 else 1
                G += [(a[ax], s[i], e), (b[ax], s[i], e)]
            for i in range(len(rings) - 1): F.append([2 * i, 2 * i + 1, 2 * i + 3, 2 * i + 2])
            self.add(V, F, mat, tint, G, k, at, jitter=jitter, u=[[(G[v][0], G[v][1]) for v in f] for f in F])
        if fill:
            c = np.array(corner(rings[-1]))
            fm, ft, fg = fill
            G = c[:, [1, 0, 2]] if fg == 'y' else c
            self.add(c, [[0, 1, 2, 3]], fm, ft, G, k, at, uv=[[(0, 0), (1, 0), (1, 1), (0, 1)]], jitter=jitter)

    # ── any bent sheet ─────────────────────────────────────────────────────
    def sheet(self, f, nu, nv, at, mat, tint=(.5, .5, .5), both=False, k=(0, 0, 0), wrap=False, jitter=.05, size=(1, 1)):
        """f(u, v) -> (x, y, z); front: u to the right, v up."""
        V, G, UV = [], [], []
        for j in range(nv + 1):
            for i in range(nu + 1):
                V.append(f(i / nu, j / nv)); G.append((j / nv * size[1], i / nu * size[0], 0)); UV.append((i / nu, j / nv))
        F = []; c = nu + 1
        for j in range(nv):
            for i in range(nu): F.append([j * c + i, j * c + i + 1, (j + 1) * c + i + 1, (j + 1) * c + i])
        self.add(V, F, mat, tint, G, k, at, uv=[[UV[v] for v in f_] for f_ in F], jitter=jitter, u=[[(G[v][1], G[v][0]) for v in f_] for f_ in F])
        if both:
            self.add(V, [f_[::-1] for f_ in F], mat, tint, G, k, at, uv=[[UV[v] for v in f_[::-1]] for f_ in F], jitter=jitter, u=[[(G[v][1], G[v][0]) for v in f_[::-1]] for f_ in F])

    def picture(self, w, h, at, mat, z=0.):
        self.add([(-w / 2, -h / 2, z), (w / 2, -h / 2, z), (w / 2, h / 2, z), (-w / 2, h / 2, z)], [[0, 1, 2, 3]], mat, (1, 1, 1), None, (0, 0, 0), at,
                 uv=[[(0, 0), (1, 0), (1, 1), (0, 1)]], jitter=0)

    def triangles(self):
        return sum(len(f) - 2 for f in self.F) + sum(q.triangles() for q in self.subs)

    # ── into Blender ───────────────────────────────────────────────────────
    def all(self, mats): return [self.build(mats)] + [q.build(mats) for q in self.subs]
    def cut(self):
        """Every face as a fan of triangles, the same way for the same thing, whatever its corners are."""
        N = [[] for _ in range(6)]
        for row in zip(self.F, self.M, self.UV, self.flat, self.U, self.D):
            f, m, uv, fl, u, d = row
            for i in range(1, len(f) - 1): t = (0, i, i + 1); [a.append(b) for a, b in zip(N, ([f[j] for j in t], m, [uv[j] for j in t] if uv is not None else None, fl, np.asarray(u)[list(t)], d))]
        self.F, self.M, self.UV, self.flat, self.U, self.D = N; self.tri = False
    def build(self, mats, sharp=50):
        if self.tri: self.cut()
        import bpy
        V, G, T, K = (np.concatenate(a) for a in (self.V, self.G, self.T, self.K))
        W = np.c_[V[:, 0], -V[:, 2], V[:, 1]]
        me = bpy.data.meshes.new(self.name); me.from_pydata(W.tolist(), [], self.F)
        used = []
        for m in self.M:
            if m not in used: used.append(m)
        for m in used: me.materials.append(mats[m])
        me.polygons.foreach_set('material_index', [used.index(m) for m in self.M])
        g = me.attributes.new('G', 'FLOAT_VECTOR', 'POINT'); g.data.foreach_set('vector', G.astype(np.float32).ravel())
        t = me.attributes.new('T', 'FLOAT_VECTOR', 'POINT'); t.data.foreach_set('vector', T.astype(np.float32).ravel())
        k = me.attributes.new('K', 'FLOAT_VECTOR', 'POINT'); k.data.foreach_set('vector', K.astype(np.float32).ravel())
        p = me.attributes.new('P', 'FLOAT_VECTOR', 'CORNER'); q = []
        for f, u in zip(self.F, self.UV): q += [(a, b, 0) for a, b in u] if u is not None else [(0, 0, 0)] * len(f)
        p.data.foreach_set('vector', np.array(q, np.float32).ravel())
        uv = me.uv_layers.new(name='UV'); U = np.concatenate(self.U); uv.data.foreach_set('uv', U.astype(np.float32).ravel())
        d = me.attributes.new('dens', 'FLOAT', 'FACE'); d.data.foreach_set('value', np.array(self.D, np.float32))
        me.update()
        ob = bpy.data.objects.new(self.name, me); bpy.context.scene.collection.objects.link(ob)
        bpy.ops.object.select_all(action='DESELECT'); ob.select_set(True); bpy.context.view_layer.objects.active = ob
        me.polygons.foreach_set('use_smooth', [not f for f in self.flat])
        me.set_sharp_from_angle(angle=math.radians(sharp))
        md = ob.modifiers.new('n', 'WEIGHTED_NORMAL'); md.keep_sharp = True; md.weight = 80
        bpy.ops.object.modifier_apply(modifier='n')
        ob['unwrap'] = 'keep'
        if self.twin: ob['twin'] = self.twin
        return ob
