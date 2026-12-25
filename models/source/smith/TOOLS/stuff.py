"""Shapes and materials of the TABLE set. Shapes are given in the room's axes (x, y up, z away from the TV); they are turned to Blender's when a mesh is made."""
import math, os, sys
import numpy as np
import bpy
H = os.path.dirname(os.path.abspath(__file__)); PAINT = os.path.join(H, 'paint')
S = lambda x, a, b: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
def lin(*c): c = c[0] if len(c) == 1 else c; return tuple((q / 255 / 12.92) if q / 255 <= .04045 else ((q / 255 + .055) / 1.055) ** 2.4 for q in c)

# ── places: 4 x 4, as a CFrame ───────────────────────────────────────────────
def C(x=0, y=0, z=0): m = np.eye(4); m[:3, 3] = (x, y, z); return m
def R(a=0, b=0, c=0):
    """CFrame.Angles(a, b, c)."""
    ca, sa, cb, sb, cc, sc = math.cos(a), math.sin(a), math.cos(b), math.sin(b), math.cos(c), math.sin(c); m = np.eye(4)
    m[:3, :3] = np.array([[1, 0, 0], [0, ca, -sa], [0, sa, ca]]) @ np.array([[cb, 0, sb], [0, 1, 0], [-sb, 0, cb]]) @ np.array([[cc, -sc, 0], [sc, cc, 0], [0, 0, 1]]); return m
def go(m, p): p = np.asarray(p, float); return p @ m[:3, :3].T + m[:3, 3]

# ── meshes ───────────────────────────────────────────────────────────────────
def mesh(name, V, F, mat, at=None, angle=50, uv=None, weighted=True, normals=None, matids=None, **keys):
    """uv: a list of corner uvs by face (kept as 'paint'). angle: edges sharper than this stay edges."""
    V = np.asarray(V, float); V = go(at, V) if at is not None else V; me = bpy.data.meshes.new(name); me.from_pydata(np.stack([V[:, 0], -V[:, 2], V[:, 1]], 1).tolist(), [], [tuple(map(int, f)) for f in F]); mats = mat if isinstance(mat, (list, tuple)) else [mat]
    for m in mats: me.materials.append(m)
    if matids is not None: me.polygons.foreach_set('material_index', np.asarray(matids, np.int32))
    if uv is not None: me.uv_layers.new(name='paint').data.foreach_set('uv', np.concatenate([np.asarray(q, np.float32).reshape(-1) for q in uv]))
    me.validate(clean_customdata=False) if False else None; me.polygons.foreach_set('use_smooth', np.ones(len(F), bool))
    if normals is not None: N = np.asarray(normals, float); N = N @ at[:3, :3].T if at is not None else N; N = np.stack([N[:, 0], -N[:, 2], N[:, 1]], 1); me.normals_split_custom_set_from_vertices(N.tolist())
    elif angle < 180: me.set_sharp_from_angle(angle=math.radians(angle))
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
    if normals is None and weighted: w = o.modifiers.new('w', 'WEIGHTED_NORMAL'); w.keep_sharp = True; w.weight = 50
    for k, v in keys.items(): o[k] = v
    return o

def rbox(name, size, at, mat, bevel=.03, seg=2, off='', bend=None, uv=None, **keys):
    """A box with round edges. off: sides left away, of 'x X y Y z Z' (small = toward minus). bend(V) -> V moves its points before it is placed. uv(P, n) -> paint coordinates."""
    sx, sy, sz = (q / 2 for q in size); b = min(bevel, sx * .98, sy * .98, sz * .98); t = [math.sin(math.pi / 2 * i / seg) for i in range(seg + 1)] if seg else [0]
    def line(s): return sorted({round(q, 9) for i in range(max(seg, 1) + 1) for q in ((s - b) + b * math.sin(math.pi / 2 * i / max(seg, 1)), -((s - b) + b * math.sin(math.pi / 2 * i / max(seg, 1))))})
    cut = keys.pop('cuts', (0, 0, 0)); L = []
    for s, n in zip((sx, sy, sz), cut):
        l = line(s); 
        if n: l = sorted(set(l) | {round(-(s - b) + 2 * (s - b) * (i + 1) / (n + 1), 9) for i in range(n)})
        L.append(l)
    V, F, idx = [], [], {}
    def pt(p):
        k = tuple(round(q, 7) for q in p)
        if k not in idx:
            c = [max(-(s - b), min(s - b, q)) for q, s in zip(p, (sx, sy, sz))]; d = [q - w for q, w in zip(p, c)]; n = math.sqrt(sum(q * q for q in d)); idx[k] = len(V); V.append([w + q * (b / n if n > 1e-9 else 0) for w, q in zip(c, d)])
        return idx[k]
    for ax, sgn, nm in ((0, -1, 'x'), (0, 1, 'X'), (1, -1, 'y'), (1, 1, 'Y'), (2, -1, 'z'), (2, 1, 'Z')):
        if nm in off: continue
        u, v = [(1, 2), (2, 0), (0, 1)][ax]; s = (sx, sy, sz)[ax]
        for i in range(len(L[u]) - 1):
            for j in range(len(L[v]) - 1):
                q = []
                for a, c in ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)): p = [0, 0, 0]; p[ax] = sgn * s; p[u] = L[u][a]; p[v] = L[v][c]; q.append(pt(p))
                q = list(dict.fromkeys(q))
                if len(q) > 2: F.append(q if sgn > 0 else q[::-1])
    V = np.array(V); used = np.unique(np.concatenate([np.array(f) for f in F])); re = -np.ones(len(V), int); re[used] = np.arange(len(used)); V = V[used]; F = [[int(re[i]) for i in f] for f in F]; U = None
    if uv:
        U = []
        for f in F: P = V[f]; n = np.cross(P[1] - P[0], P[2] - P[0]); U.append([uv(p, n / max(np.linalg.norm(n), 1e-12)) for p in P])
    if bend: V = bend(V)
    return mesh(name, V, F, mat, at, uv=U, **keys)

def dens(o, f):
    """How sharp single faces are to be: f(middle, normal) in the room's axes -> 0..1, for what is hardly seen."""
    me = o.data; v = []
    for p in me.polygons: c, n = p.center, p.normal; v.append(f((c[0], c[2], -c[1]), (n[0], n[2], -n[1])))
    me.attributes.new('dens', 'FLOAT', 'FACE').data.foreach_set('value', v); return o

def leaf(name, w, h, at, mat, **keys):
    """A flat piece, seen from its own +z: a slot, a hole."""
    return mesh(name, [(-w / 2, -h / 2, 0), (w / 2, -h / 2, 0), (w / 2, h / 2, 0), (-w / 2, h / 2, 0)], [(0, 1, 2, 3)], mat, at, weighted=False, **keys)

def grid(P, closed_u=False, closed_v=False, flip=False):
    """Quads over a net of points (m, n, 3)."""
    m, n = P.shape[:2]; F = []
    for i in range(m if closed_u else m - 1):
        for j in range(n if closed_v else n - 1):
            q = [i * n + j, ((i + 1) % m) * n + j, ((i + 1) % m) * n + (j + 1) % n, i * n + (j + 1) % n]; F.append(q[::-1] if flip else q)
    return P.reshape(-1, 3), F

def lathe(name, prof, at, mat, seg=24, angle=50, wob=None, uv=False, squash=(1, 1), **keys):
    """prof: (radius, height) from below outside to the top; r = 0 closes it. wob(angle, r, y) -> r, y."""
    V, F, U, rows = [], [], [], []
    ln = np.cumsum([0] + [math.dist(prof[i], prof[i + 1]) for i in range(len(prof) - 1)]); ln = ln / ln[-1]
    for r, y in prof:
        if r < 1e-6: rows.append([len(V)]); V.append((0, y, 0)); continue
        row = []
        for s in range(seg):
            a = 2 * math.pi * s / seg; q, h = (r, y) if wob is None else wob(a, r, y); row.append(len(V)); V.append((q * math.sin(a) * squash[0], h, q * math.cos(a) * squash[1]))
        rows.append(row)
    for i in range(len(rows) - 1):
        a, b = rows[i], rows[i + 1]
        for s in range(seg):
            t = (s + 1) % seg; u0, u1, v0, v1 = s / seg, (s + 1) / seg, ln[i], ln[i + 1]
            if len(a) == 1 and len(b) == 1: continue
            if len(a) == 1: F.append([a[0], b[t], b[s]]); U.append([(u0, v0), (u1, v1), (u0, v1)])
            elif len(b) == 1: F.append([a[s], a[t], b[0]]); U.append([(u0, v0), (u1, v0), (u0, v1)])
            else: F.append([a[s], a[t], b[t], b[s]]); U.append([(u0, v0), (u1, v0), (u1, v1), (u0, v1)])
    o = mesh(name, V, F, mat, at, angle=angle, uv=U if uv else None, **keys)
    if keys.get('unwrap'): return o
    # its own unwrap: each stretch of wall one strip, each flat part a disc, so that one lathe is a few islands and not twenty
    runs, cls = [], None
    for i in range(len(prof) - 1):
        (r0, y0), (r1, y1) = prof[i][:2], prof[i + 1][:2]; k = 'disc' if abs(r1 - r0) > 1.15 * abs(y1 - y0) else 'wall'
        if min(r0, r1) < 1e-6: k = 'disc'
        d = math.copysign(1, r1 - r0) if k == 'disc' else 0
        if cls != (k, d): runs.append([k, []]); cls = (k, d)
        runs[-1][1].append(i)
    place = {}; off = 0.
    for k, L in runs:
        rm = max(sum(prof[i][0] + prof[i + 1][0] for i in L) / 2 / len(L), 1e-4); y = 0.
        for i in L: l = math.dist(prof[i][:2], prof[i + 1][:2]); place[i] = (k, off, rm, y, y + l); y += l
        off += 40.
    N_ = []
    for i in range(len(rows) - 1):
        k, x0, rm, ya, yb = place[i]; a, b = rows[i], rows[i + 1]; ra, rb = prof[i][0], prof[i + 1][0]
        for s in range(seg):
            if len(a) == 1 and len(b) == 1: continue
            q = [(0, 0, s + .5), (1, 1, s + 1), (1, 1, s)] if len(a) == 1 else ([(0, 0, s), (0, 0, s + 1), (1, 1, s + .5)] if len(b) == 1 else [(0, 0, s), (0, 0, s + 1), (1, 1, s + 1), (1, 1, s)]); c = []
            for w, _, t in q:
                an = 2 * math.pi * t / seg; r = rb if w else ra
                c.append((x0 + r * math.sin(an), r * math.cos(an)) if k == 'disc' else (x0 + rm * an, yb if w else ya))
            N_.append(c)
    return keepuv(o, N_)

def keepuv(o, C_):
    """Corner coordinates by face as the piece's unwrap, none of them mirrored."""
    out = []
    for c in C_:
        a = sum(c[i][0] * c[(i + 1) % len(c)][1] - c[(i + 1) % len(c)][0] * c[i][1] for i in range(len(c))); out.append(c if a >= 0 else [(-x, y) for x, y in c])
    l = o.data.uv_layers.new(name='UV'); l.data.foreach_set('uv', np.array([v for c in out for p in c for v in p], np.float32)); o['unwrap'] = 'keep'; return o

def tube(name, pts, r, mat, sides=6, at=None, ends=True, smooth=None, squash=None, **keys):
    """A round thing along points; r one number or one for each."""
    P = np.array(pts, float)
    if smooth:
        t = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]); rr = np.broadcast_to(r, len(P)).astype(float); Q = np.vstack([2 * P[0] - P[1], P, 2 * P[-1] - P[-2]]); out, ro = [], []
        for i in range(len(P) - 1):
            for k in range(smooth):
                u = k / smooth; a, b, c, d = Q[i:i + 4]; out.append(.5 * ((2 * b) + (c - a) * u + (2 * a - 5 * b + 4 * c - d) * u * u + (3 * b - a - 3 * c + d) * u ** 3)); ro.append(rr[i] * (1 - u) + rr[i + 1] * u)
        out.append(P[-1]); ro.append(rr[-1]); P = np.array(out); r = np.array(ro)
    n = len(P); r = np.broadcast_to(r, n).astype(float); T = np.gradient(P, axis=0); T /= np.linalg.norm(T, axis=1, keepdims=True); u = np.cross(T[0], (0, 1, 0)); u = u if np.linalg.norm(u) > .1 else np.cross(T[0], (1, 0, 0)); u /= np.linalg.norm(u); V = []
    for i in range(n):
        u = u - T[i] * (u @ T[i]); u /= np.linalg.norm(u); w = np.cross(T[i], u)
        for s in range(sides): a = 2 * math.pi * s / sides; V.append(P[i] + r[i] * (math.cos(a) * u * (squash[0] if squash else 1) + math.sin(a) * w * (squash[1] if squash else 1)))
    F = [[i * sides + s, i * sides + (s + 1) % sides, (i + 1) * sides + (s + 1) % sides, (i + 1) * sides + s] for i in range(n - 1) for s in range(sides)]
    if ends in (True, 1): V.append(P[0] - T[0] * r[0] * .35); F += [[len(V) - 1, (s + 1) % sides, s] for s in range(sides)]
    if ends in (True, 2): V.append(P[-1] + T[-1] * r[-1] * .35); F += [[len(V) - 1, (n - 1) * sides + s, (n - 1) * sides + (s + 1) % sides] for s in range(sides)]
    o = mesh(name, V, F, mat, at, angle=80, weighted=False, **keys)
    ln = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]); rm = max(float(r.mean()), 1e-4); st = 2 * math.pi / sides; C_ = [[(rm * st * s, ln[i]), (rm * st * (s + 1), ln[i]), (rm * st * (s + 1), ln[i + 1]), (rm * st * s, ln[i + 1])] for i in range(n - 1) for s in range(sides)]
    for w, R_ in ((1, r[0]), (2, r[-1])):
        if ends is True or ends == w:
            for s in range(sides): a, b = (R_ * math.cos(st * s), R_ * math.sin(st * s)), (R_ * math.cos(st * (s + 1)), R_ * math.sin(st * (s + 1))); C_.append([(40. * w, 0.)] + [(40. * w + q[0], q[1]) for q in ((b, a) if w == 1 else (a, b))])
    return keepuv(o, C_)

def egg(name, size, at, mat, seg=12, rings=8, half=0., **keys):
    """A ball of three sizes. half: leave away what is below this height (-1..1)."""
    prof = [(math.cos(t), math.sin(t)) for t in np.linspace(max(-math.pi / 2, math.asin(half) if half > -1 else -math.pi / 2), math.pi / 2, rings + 1)] if half != 0. else [(math.cos(t), math.sin(t)) for t in np.linspace(-math.pi / 2, math.pi / 2, rings + 1)]
    prof = [(0 if abs(r) < 1e-6 else r, y) for r, y in prof]; m = np.eye(4); m[:3, :3] = np.diag(np.array(size) / 2); o = lathe(name, prof, at @ m, mat, seg, 180, weighted=False, **keys); return o

def slab(name, outline, at, mat, high, bevel=.02, seg=2, bottom=False, uv=None, crown=0., **keys):
    """An outline (x, z), counter-clockwise from above, stood up `high` from y = 0, its upper edge round."""
    L = np.array(outline, float); n = len(L)
    if ((L[:, 0] * np.roll(L[:, 1], -1) - np.roll(L[:, 0], -1) * L[:, 1]).sum()) > 0: L = L[::-1]
    a, b = L - np.roll(L, 1, 0), np.roll(L, -1, 0) - L; na, nb = (np.stack([q[:, 1], -q[:, 0]], 1) / np.maximum(np.linalg.norm(q, axis=1, keepdims=True), 1e-9) for q in (a, b)); nn = na + nb; nn /= np.maximum((nn * na).sum(1, keepdims=True), .4); rings = [(0, 0)] if not bottom else [(bevel, 0)] + [(bevel * (1 - math.sin(math.pi / 2 * i / seg)), bevel * (1 - math.cos(math.pi / 2 * i / seg))) for i in range(1, seg + 1)]
    rings += [(bevel * (1 - math.cos(math.pi / 2 * i / seg)), high - bevel + bevel * math.sin(math.pi / 2 * i / seg)) for i in range(seg + 1)]; V, F = [], []
    for d, y in rings: q = L + nn * d; V += [(p[0], y, p[1]) for p in q]
    for k in range(len(rings) - 1):
        for i in range(n): j = (i + 1) % n; F.append([k * n + i, k * n + j, (k + 1) * n + j, (k + 1) * n + i])
    t = (len(rings) - 1) * n; F.append([t + i for i in range(n)]); V = np.array(V)
    if bottom: F.append([i for i in range(n)][::-1])
    # which way round: the top must look up
    P = V[F[-1 - bool(bottom)]]; nrm = sum(np.cross(P[i] - P[0], P[(i + 1) % n] - P[0]) for i in range(1, n - 1))
    if nrm[1] < 0: F = [f[::-1] for f in F]
    if crown: c = L.mean(0); r = np.linalg.norm(L - c, axis=1).max(); 
    return mesh(name, V, F, mat, at, uv=[[uv(V[i]) for i in f] for f in F] if uv else None, **keys)

def pbox(name, size, at, mat, off='', **k):
    """A small box with plain edges: ten triangles."""
    return rbox(name, size, at, mat, 0., 0, off=off, weighted=False, **k)
def rrect(w, h, r, n=4):
    r = [r] * 4 if not hasattr(r, '__len__') else r; out = []
    for (cx, cy, a0), q in zip(((w / 2, h / 2, 0), (-w / 2, h / 2, 90), (-w / 2, -h / 2, 180), (w / 2, -h / 2, 270)), r):
        x, y = cx - math.copysign(q, cx), cy - math.copysign(q, cy)
        for i in range(n + 1): a = math.radians(a0 + 90 * i / n); out.append((x + q * math.cos(a), y + q * math.sin(a)))
    return out

# ── things that melt together: a distance to a shape, and its skin ───────────
def melt(a, b, k): h = np.clip(.5 + .5 * (b - a) / k, 0, 1); return b * (1 - h) + a * h - k * h * (1 - h)
def d_egg(P, c, half, m=None):
    q = P - np.asarray(c, float); q = q @ m[:3, :3] if m is not None else q; h = np.asarray(half, float); k0 = np.linalg.norm(q / h, axis=-1); k1 = np.linalg.norm(q / (h * h), axis=-1); return np.where(k1 > 1e-9, k0 * (k0 - 1) / np.maximum(k1, 1e-9), -h.min())
def d_line(P, a, b, ra, rb):
    a, b = np.asarray(a, float), np.asarray(b, float); t = np.clip(((P - a) @ (b - a)) / ((b - a) @ (b - a)), 0, 1); return np.linalg.norm(P - (a + t[..., None] * (b - a)), axis=-1) - (ra + (rb - ra) * t)
def d_box(P, c, half, r, m=None):
    q = P - np.asarray(c, float); q = q @ m[:3, :3] if m is not None else q; q = np.abs(q) - (np.asarray(half, float) - r); return np.linalg.norm(np.maximum(q, 0), axis=-1) + np.minimum(q.max(-1), 0) - r

def skin(name, f, lo, hi, step, mat, at=None, keep=None, stretch=None, coarse=False, **keys):
    """The surface f = 0 as an even net of quads, its corners on it and its normals from f. keep(P) -> which faces stay."""
    lo, hi = np.asarray(lo, float), np.asarray(hi, float); st = np.broadcast_to(step, 3).astype(float); n = np.ceil((hi - lo) / st).astype(int) + 1; ax = [lo[i] + st[i] * np.arange(n[i]) for i in range(3)]; G = np.stack(np.meshgrid(*ax, indexing='ij'), -1); D = f(G); s = D < 0
    c = [s[(slice(i, n[0] - 1 + i), slice(j, n[1] - 1 + j), slice(k, n[2] - 1 + k))] for i in (0, 1) for j in (0, 1) for k in (0, 1)]; cnt = sum(q.astype(int) for q in c); act = (cnt > 0) & (cnt < 8); idx = -np.ones(act.shape, int); idx[act] = np.arange(act.sum()); I = np.argwhere(act); acc = np.zeros((len(I), 3)); num = np.zeros(len(I))
    for a in range(3):
        for d1 in (0, 1):
            for d2 in (0, 1):
                o0 = np.zeros(3, int); b, e = [q for q in range(3) if q != a]; o0[b], o0[e] = d1, d2; o1 = o0.copy(); o1[a] = 1; A, B = I + o0, I + o1; da, db = D[tuple(A.T)], D[tuple(B.T)]; x = (da < 0) != (db < 0); t = da / np.where(da == db, 1, da - db); acc += np.where(x[:, None], lo + st * (A + (B - A) * t[:, None]), 0); num += x
    V = acc / num[:, None]; e = float(st.min()) * .02
    def grad(P): return np.stack([(f(P + np.eye(3)[i] * e) - f(P - np.eye(3)[i] * e)) / (2 * e) for i in range(3)], -1)
    for _ in range(4): g = grad(V); V = V - np.clip(f(V)[:, None] / np.maximum((g * g).sum(1, keepdims=True), .05), -st.max() * .5, st.max() * .5) * g
    N = grad(V); N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9); F = []
    for a in range(3):
        b, c_ = (a + 1) % 3, (a + 2) % 3; sl0 = [slice(1, n[q] - 1) for q in range(3)]; sl0[a] = slice(0, n[a] - 1); sl1 = list(sl0); sl1[a] = slice(1, n[a]); x = s[tuple(sl0)] != s[tuple(sl1)]; E = np.argwhere(x); off = np.array([q.start for q in sl0]); E = E + off
        for d in E:
            inside = s[tuple(d)]; q = []
            for u, v in ((-1, -1), (0, -1), (0, 0), (-1, 0)): k = d.copy(); k[b] += u; k[c_] += v; q.append(int(idx[tuple(k)]))
            F.append(q if inside else q[::-1])
    if keep is not None:
        M = np.array([V[q].mean(0) for q in F]); ok = keep(M); F = [q for q, k in zip(F, ok) if k]; used = np.unique(np.array(F)); re = -np.ones(len(V), int); re[used] = np.arange(len(used)); V, N, F = V[used], N[used], [[int(re[i]) for i in q] for q in F]
    if coarse: return mesh(name, V, F, mat, at, angle=180, weighted=False, **keys)      # a rough one that takes its look from a fine one
    return mesh(name, V, F, mat, at, normals=N, **keys)

# ── materials ────────────────────────────────────────────────────────────────
class Mix:
    """Short words for a node tree. Colours are linear triples, or (r, g, b) of 0..255 through lin()."""
    def __init__(s, name):
        s.m = bpy.data.materials.new(name); s.m.use_nodes = True; s.nt = s.m.node_tree; s.b = next(n for n in s.nt.nodes if n.type == 'BSDF_PRINCIPLED'); s.geo = s.new('ShaderNodeNewGeometry'); s.P = s.geo.outputs['Position']
    def new(s, t, **k):
        n = s.nt.nodes.new(t)
        for a, v in k.items(): setattr(n, a, v)
        return n
    def to(s, v, sock):
        if hasattr(v, 'is_output'): s.nt.links.new(v, sock)
        elif hasattr(v, '__len__'): sock.default_value = (*v, 1) if sock.type == 'RGBA' and len(v) == 3 else v
        else: sock.default_value = (v, v, v, 1) if sock.type == 'RGBA' else ((v,) * 3 if sock.type == 'VECTOR' else v)
    def room(s, scale=(1, 1, 1), at=None):
        """Where we are, in the room's axes, stretched. at: a CFrame whose own axes are wanted instead."""
        q = s.new('ShaderNodeMapping'); Rb = np.array([[1, 0, 0], [0, 0, -1], [0, 1, 0]], float); m = np.eye(4) if at is None else at          # room -> Blender
        # Blender point -> room -> own frame -> scaled, done by three dot products
        out = s.new('ShaderNodeCombineXYZ'); A = np.linalg.inv(m)[:3, :3] @ Rb.T; t = np.linalg.inv(m)[:3, 3]
        for i in range(3):
            d = s.new('ShaderNodeVectorMath', operation='DOT_PRODUCT'); s.to(s.P, d.inputs[0]); d.inputs[1].default_value = tuple(A[i] * scale[i]); s.to(s.math('ADD', d.outputs['Value'], t[i] * scale[i]), out.inputs[i])
        s.nt.nodes.remove(q); return out.outputs[0]
    def math(s, op, a, b=0., c=0., clamp=False):
        n = s.new('ShaderNodeMath', operation=op, use_clamp=clamp); s.to(a, n.inputs[0]); s.to(b, n.inputs[1]); s.to(c, n.inputs[2]); return n.outputs[0]
    def add(s, a, b): return s.math('ADD', a, b)
    def mul(s, a, b): return s.math('MULTIPLY', a, b)
    def sub(s, a, b): return s.math('SUBTRACT', a, b)
    def step(s, x, a, b, lo=0., hi=1.):
        n = s.new('ShaderNodeMapRange', interpolation_type='SMOOTHSTEP'); s.to(x, n.inputs[0])
        if a > b: a, b, lo, hi = b, a, hi, lo
        for i, v in enumerate((a, b, lo, hi)): n.inputs[1 + i].default_value = v
        return n.outputs[0]
    def xyz(s, v): n = s.new('ShaderNodeSeparateXYZ'); s.to(v, n.inputs[0]); return n.outputs
    def noise(s, scale, v=None, detail=4., rough=.55, warp=0., seed=0., out='Fac'):
        n = s.new('ShaderNodeTexNoise', noise_dimensions='4D'); s.to(v if v is not None else s.P, n.inputs['Vector']); n.inputs['W'].default_value = seed * 7.3 + .1; n.inputs['Scale'].default_value = scale; n.inputs['Detail'].default_value = detail; n.inputs['Roughness'].default_value = rough; n.inputs['Distortion'].default_value = warp; return n.outputs[out]
    def cells(s, scale, v=None, feature='F1', seed=0.): n = s.new('ShaderNodeTexVoronoi', voronoi_dimensions='4D', feature=feature); s.to(v if v is not None else s.P, n.inputs['Vector']); n.inputs['W'].default_value = seed; n.inputs['Scale'].default_value = scale; return n.outputs['Distance']
    def mix(s, a, b, t):
        n = s.new('ShaderNodeMix', data_type='RGBA', clamp_factor=True); s.to(t, n.inputs[0]); s.to(a, n.inputs[6]); s.to(b, n.inputs[7]); return n.outputs[2]
    def dim(s, c, t): return s.new_mix(c, t)
    def new_mix(s, c, t): n = s.new('ShaderNodeMix', data_type='RGBA', blend_type='MULTIPLY'); n.inputs[0].default_value = 1; s.to(c, n.inputs[6]); s.to(s.grey(t), n.inputs[7]); return n.outputs[2]
    def grey(s, t): n = s.new('ShaderNodeCombineColor'); [s.to(t, n.inputs[i]) for i in range(3)]; return n.outputs[0]
    def edge(s, r=.03, lo=.02, hi=.25):
        """1 on edges that stand out or go in, 0 on the flat."""
        b = s.new('ShaderNodeBevel', samples=6); b.inputs['Radius'].default_value = r; d = s.new('ShaderNodeVectorMath', operation='DOT_PRODUCT'); s.to(b.outputs[0], d.inputs[0]); s.to(s.geo.outputs['Normal'], d.inputs[1]); return s.step(s.sub(1, d.outputs['Value']), lo, hi)
    def pic(s, name, uv='paint', data=False, extend='EXTEND', v=None):
        t = s.new('ShaderNodeTexImage', extension=extend); t.image = bpy.data.images.load(os.path.join(PAINT, name + '.png'), check_existing=True); t.image.colorspace_settings.name = 'Non-Color' if data else 'sRGB'
        if v is None: u = s.new('ShaderNodeUVMap', uv_map=uv); v = u.outputs[0]
        s.to(v, t.inputs[0]); return t.outputs['Color']
    def done(s, color, rough=.5, metal=0., height=None, deep=.02):
        s.to(color, s.b.inputs['Base Color']); s.to(rough, s.b.inputs['Roughness']); s.to(metal, s.b.inputs['Metallic'])
        if height is not None: k = s.new('ShaderNodeBump'); k.inputs['Strength'].default_value = 1; k.inputs['Distance'].default_value = deep; s.to(height, k.inputs['Height']); s.to(k.outputs[0], s.b.inputs['Normal'])
        return s.m

def wood(name, base, along='x', dark=.5, light=1.45, plank=0., gloss=.42, wear=.6, seed=0., at=None, dents=.5, across='z', rings=()):
    """Grain along one of the room's axes. plank: how wide a board is, 0 for one piece. rings: (x, z, r) where a wet glass stood."""
    n = Mix(name); b = np.array(lin(base)); long = {'x': (.09, 1, 1), 'y': (1, .09, 1), 'z': (1, 1, .09)}[along]; v = n.room(long, at); w = n.room((1, 1, 1), at); X = dict(zip('xyz', n.xyz(w)))
    k = 0.
    if plank:
        i = n.math('FLOOR', n.math('DIVIDE', X[across], plank)); r = n.new('ShaderNodeTexWhiteNoise', noise_dimensions='1D'); s_ = n.add(i, seed); n.to(s_, r.inputs['W']); k = r.outputs['Value']; sh = n.new('ShaderNodeVectorMath', operation='ADD'); n.to(v, sh.inputs[0]); c = n.new('ShaderNodeCombineXYZ'); n.to(n.mul(k, 9.), c.inputs[0]); n.to(n.mul(k, 5.), c.inputs[1]); n.to(c.outputs[0], sh.inputs[1]); v = sh.outputs[0]
        f = n.math('FRACT', n.math('DIVIDE', X[across], plank)); gap = n.step(n.math('MINIMUM', f, n.sub(1, f)), .010 / plank, .022 / plank)
    big = n.noise(1.7, v, 3, .5, .6, seed); fig = n.math('FRACT', n.mul(n.noise(1.1, v, 2, .5, .3, seed + 2), 9.)); fig = n.math('PINGPONG', n.mul(n.noise(1.05, v, 2.5, .55, .25, seed + 2), 11.), 1.); fine = n.noise(26, v, 3, .6, 0, seed + 4); pore = n.step(n.noise(58, v, 2, .5, 0, seed + 5), .60, .74)
    c = n.mix(b * dark, b * 1.05, n.step(big, .32, .66)); c = n.mix(c, b * light, n.mul(n.step(fig, .45, .95), .55)); c = n.mix(c, b * dark * .75, n.mul(n.step(fig, .22, .0), .5)); c = n.new_mix(c, n.add(.78, n.mul(fine, .44))); c = n.mix(c, b * dark * .5, n.mul(pore, .42))
    if plank: c = n.new_mix(c, n.add(.82, n.mul(k, .34))); c = n.mix(b * .12, c, gap)
    blot = n.noise(1.3, w, 4, .6, 0, seed + 8); ro = n.add(gloss - .12, n.mul(blot, .26)); e = n.mul(n.edge(.035, .015, .2), n.step(n.noise(5, w, 4, .65, 0, seed + 9), .30, .62)); c = n.mix(c, b * 1.9 + .012, n.mul(e, wear)); ro = n.add(ro, n.mul(e, .16)); h = n.add(n.mul(fine, .12), n.mul(pore, -.35))
    if plank: h = n.add(h, n.mul(gap, 2.2))
    if dents:
        s1 = n.step(n.cells(2.6, n.room((1, 1, 1), at), seed=seed), .02, .06); h = n.add(h, n.mul(s1, .5 * dents)); scr = n.step(n.math('ABSOLUTE', n.sub(n.noise(2.2, n.room({'x': (.35, 1, 2.2), 'y': (2.2, .35, 1), 'z': (2.2, 1, .35)}[along], at), 2, .5, 1.2, seed + 12), .5)), .0, .004); scr = n.mul(n.sub(1, scr), n.step(n.noise(1.6, w, 2, .5, 0, seed + 13), .5, .62)); c = n.mix(c, b * 1.7, n.mul(scr, .35 * dents)); h = n.add(h, n.mul(scr, -.4 * dents))
    for x, z, r, power in rings:
        d = n.math('SQRT', n.add(n.math('POWER', n.sub(X['x'], x), 2.), n.math('POWER', n.sub(X['z'], z), 2.))); d = n.add(d, n.mul(n.sub(n.noise(6, w, 2, .5, 0, x), .5), .012)); q = n.mul(n.step(n.math('ABSOLUTE', n.sub(d, r)), .022, .006), n.mul(n.step(n.noise(3.2, w, 3, .5, 0, z + 3), .30, .55), power)); c = n.mix(c, b * .28, q); ro = n.add(ro, n.mul(q, .2))
    return n.done(c, ro, 0., h, .012)

def plastic(name, base, rough=.4, grain=.5, hands=.4, seed=0., wear=.0, scale=70., light=1.6, metal=0., dust=0.):
    """Moulded plastic: a fine skin, dull where hands and dust have been."""
    n = Mix(name); b = np.array(lin(base)); big = n.noise(2.2, None, 4, .6, .3, seed); c = n.new_mix(b, n.add(.90, n.mul(big, .2))); h = n.mul(n.noise(scale, None, 2, .6, 0, seed + 1), grain); sm = n.step(n.noise(3.1, None, 5, .62, 1.1, seed + 2), .46, .66); ro = n.add(rough, n.mul(n.sub(sm, .4), hands * .4)); ro = n.add(ro, n.mul(n.noise(scale, None, 1, .5, 0, seed + 3), .05))
    if wear: e = n.mul(n.edge(.02, .03, .3), n.step(n.noise(7, None, 4, .6, 0, seed + 4), .35, .6)); c = n.mix(c, np.minimum(b * light + .02, 1), n.mul(e, wear)); ro = n.add(ro, n.mul(e, .1))
    if dust: up = n.xyz(n.geo.outputs['Normal'])[2]; d = n.mul(n.step(up, .55, .95), n.step(n.noise(5, None, 5, .65, 0, seed + 6), .35, .7)); c = n.mix(c, lin(150, 140, 124), n.mul(d, dust)); ro = n.add(ro, n.mul(d, .4 * dust))
    return n.done(c, ro, metal, h, .004)

def metal(name, base, rough=.3, seed=0., prints=.5, tarnish=.4, along=None, at=None):
    n = Mix(name); b = np.array(lin(base)); v = n.room({'x': (.06, 1, 1), 'y': (1, .06, 1), 'z': (1, 1, .06)}[along], at) if along else n.P; f = n.noise(60 if along else 18, v, 3, .6, 0, seed); g = n.noise(3.2, None, 5, .62, .8, seed + 1); s = n.step(g, .44, .66); c = n.new_mix(b, n.add(.86, n.mul(f, .28))); c = n.mix(c, b * np.array((.42, .36, .30)), n.mul(n.step(n.noise(2.6, None, 5, .65, 0, seed + 2), .5, .75), tarnish)); return n.done(c, n.add(rough, n.add(n.mul(s, .22 * prints), n.mul(f, .08))), 1., n.mul(f, .12), .003)

def card(name, base, seed=0., grease=None, print_=None, rib=None, at=None, rough=.82):
    """Cardboard: fibres, the ribs inside showing faintly, pale where it was bent; grease as (x, z, r) in the frame `at`; a print over it."""
    n = Mix(name); b = np.array(lin(base)); v = n.room((1, 1, 1), at); X = n.xyz(v); fib = n.noise(34, n.room((1, .4, .22), at), 4, .65, .4, seed); big = n.noise(1.8, v, 4, .6, 0, seed + 1); c = n.new_mix(b, n.add(.74, n.add(n.mul(fib, .32), n.mul(big, .2)))); ro = rough; h = n.mul(fib, .3)
    if rib: w = n.math('SINE', n.mul(X['xyz'.index(rib)], 78.)); h = n.add(h, n.mul(w, .10)); c = n.new_mix(c, n.add(1., n.mul(w, .025)))
    if print_: c = n.mix(c, n.new_mix(n.pic(print_), n.add(.84, n.mul(fib, .3))), 1.)
    e = n.edge(.03, .03, .3); c = n.mix(c, np.minimum(b * 1.35, .9), n.mul(e, .5))
    for x, z, r in grease or ():
        d = n.math('SQRT', n.add(n.math('POWER', n.sub(X[0], x), 2.), n.math('POWER', n.sub(X[2], z), 2.))); d = n.add(d, n.mul(n.sub(n.noise(4.5, v, 4, .6, .5, x + 5), .5), r * .9)); q = n.step(d, r, r * .72); c = n.mix(c, b * np.array((.44, .34, .20)), n.mul(q, .9)); ro = n.sub(ro, n.mul(q, .4))
    return n.done(c, ro, 0., h, .006)

def printed(name, pic, rough=.42, metal=0., height=None, deep=.01, fold=.4, rough_pic=None, seed=0., tint=None):
    n = Mix(name); c = n.pic(pic); g = n.noise(3, None, 4, .6, .4, seed); c = n.new_mix(c, n.add(.88, n.mul(g, .24))); h = n.pic(height, data=True) if height else n.mul(n.noise(5, None, 3, .5, 0, seed), fold); h = n.xyz(h)[0] if height else h; ro = n.xyz(n.pic(rough_pic, data=True))[0] if rough_pic else n.add(rough, n.mul(n.sub(g, .5), .3))
    if tint: c = n.mix(c, lin(tint), .3)
    return n.done(c, ro, metal, h, deep)

# ── added for the workbench's tools ──────────────────────────────────────────
def around(n, a, b, k): return [a + (b - a) * i / k for i in range(k + 1)]
def look(p, to, up=(0, 0, 1)):
    """A place at p whose +y runs to `to`."""
    p, to = np.array(p, float), np.array(to, float); y = to - p; y /= np.linalg.norm(y); up = np.array(up, float); up = np.array((1., 0, 0)) if abs(y @ up) > .97 else up; x = np.cross(y, up); x /= np.linalg.norm(x); m = np.eye(4); m[:3, 0], m[:3, 1], m[:3, 2], m[:3, 3] = x, y, np.cross(x, y), p; return m
def extrude(name, outline, wide, at, mat, bevel=.02, seg=1, **k):
    """A side view (z, y) as thick as `wide`, its middle at x = 0, both long edges round."""
    A = np.zeros((4, 4)); A[3, 3] = 1; A[2, 0] = 1; A[0, 1] = 1; A[1, 2] = 1; A[0, 3] = -wide / 2
    return slab(name, outline, at @ A, mat, wide, bevel, seg, bottom=True, **k)
def smoothline(P, n=6, closed=True):
    P = np.array(P, float); out = []; m = len(P)
    for i in range(m if closed else m - 1):
        a, b, c, d = (P[(i + q) % m] if closed else P[min(max(i + q, 0), m - 1)] for q in (-1, 0, 1, 2))
        for k in range(n): u = k / n; out.append(.5 * (2 * b + (c - a) * u + (2 * a - 5 * b + 4 * c - d) * u * u + (3 * b - a - 3 * c + d) * u ** 3))
    if not closed: out.append(P[-1])
    return np.array(out)
def join(name, objs, **k):
    """Several objects as one (they bake and pack like one). Same materials kept."""
    return objs

def enamel(name, base, under=(48, 40, 36), rough=.28, chips=.5, seed=0., at=None, dirt=.4, rust=.5, scale=5., flake=(.62, .66), orange=.0, r=.03, rubs=.6):
    """Paint on iron: chipped at the edges down to dark iron with a rim of rust, dull where it was rubbed."""
    n = Mix(name); b = np.array(lin(base)); big = n.noise(2.6, None, 5, .6, .4, seed); c = n.new_mix(b, n.add(.86, n.mul(big, .28))); e = n.edge(r, .02, .22)
    k = n.add(n.noise(scale, None, 6, .66, .3, seed + 3), n.mul(e, .24 * chips * 2)); ch = n.step(k, flake[0], flake[1]); ri = n.mul(n.step(k, flake[0] - .035, flake[0] + .01), n.sub(1, ch))
    c = n.mix(c, lin(*np.minimum(np.array(base) * 1.22 + 12, 255)), n.mul(n.step(e, .1, .8), .35 * rubs)); c = n.mix(c, lin(128, 70, 36), n.mul(ri, rust)); iron = n.mix(lin(*under), lin(118, 72, 44), n.mul(n.step(n.noise(16, None, 4, .7, 0, seed + 5), .48, .66), rust)); c = n.mix(c, iron, ch)
    dr = n.mul(n.step(n.noise(2.2, None, 5, .65, .5, seed + 7), .48, .72), dirt); c = n.mix(c, np.array(lin(62, 50, 38)), n.mul(dr, .7)); ro = n.add(rough, n.add(n.mul(big, .14), n.add(n.mul(ch, .34), n.mul(dr, .25))))
    h = n.sub(n.mul(n.noise(60 if orange else 20, None, 2, .5, 0, seed + 8), .10 + orange), n.mul(ch, 1.)); return n.done(c, ro, n.mul(ch, .55), h, .006)
def leatherish(name, base, seed=0.):
    n = Mix(name); b = np.array(lin(base)); v = n.cells(34, None, 'F1', seed); c = n.new_mix(b, n.add(.7, n.mul(n.noise(5, None, 5, .6, .3, seed), .6))); e = n.edge(.02, .03, .3); c = n.mix(c, b * 2., n.mul(e, .5)); return n.done(c, n.add(.5, n.mul(n.noise(7, None, 3), .2)), 0., n.mul(v, .5), .004)
