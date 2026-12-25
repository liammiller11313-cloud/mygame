"""Shapes, in the helicopter's own axes (x right, y up, nose -z). Turned to Blender's (x, -z, y) when the mesh is made."""
import math, numpy as np, bpy, bmesh
from mathutils import Vector
from mathutils.bvhtree import BVHTree
V = lambda *a: np.array(a, float)
unit = lambda a: np.asarray(a, float) / max(np.linalg.norm(a), 1e-12)
B = lambda p: (p[0], -p[2], p[1])
def rgb(r, g, b):
    c = np.array([r, g, b]) / 255.; return tuple(np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4))

class Mesh:
    """Corners, faces, and for every face its material's name and how sharp it is painted."""
    def __init__(s, mat='steel', dens=1.): s.v, s.f, s.m, s.d, s.u, s.k = [], [], [], [], [], 0; s.mat, s.dens = mat, dens
    def add(s, V_, F, mat=None, dens=None, way='out', uv=None):
        """uv: for each face its corners in a flat picture of the thing (studs); without it the faces are laid flat along their common normal."""
        F = [tuple(f) for f in F]; P = np.array([tuple(map(float, p)) for p in V_])
        if way != 'keep' and F:                                                 # which side is the outside: away from the middle ('in': toward it)
            use = sorted({i for f in F for i in f}); c = P[use].mean(0); t = 0.
            for f in F:
                for i in range(1, len(f) - 1): n = np.cross(P[f[i]] - P[f[0]], P[f[i + 1]] - P[f[0]]); t += np.dot(n, (P[f[0]] + P[f[i]] + P[f[i + 1]]) / 3 - c)
            if (t < 0) != (way == 'in'): F = [f[::-1] for f in F]; uv = [q[::-1] for q in uv] if uv is not None else None
        if uv is None and F:
            n = sum(np.cross(P[f[i]] - P[f[0]], P[f[i + 1]] - P[f[0]]) for f in F for i in range(1, len(f) - 1)); n = unit(n); a = unit(np.cross(n, V(0, 1, 0) if abs(n[1]) < .9 else V(0, 0, 1))); b = np.cross(n, a); uv = [[(np.dot(P[i], a), np.dot(P[i], b)) for i in f] for f in F]
        if F:                                                                   # never a picture the wrong way round
            uv = [np.array([(q[0], q[1]) for q in t], float) for t in uv]; s_ = sum(.5 * sum(q[i - 1][0] * q[i][1] - q[i][0] * q[i - 1][1] for i in range(len(q))) for q in uv); s.u += [(q * (1 if s_ > 0 else -1, 1)) + (s.k * 37.0, 0) for q in uv]; s.k += 1
        o = len(s.v); s.v += [tuple(map(float, p)) for p in V_]; s.f += [tuple(i + o for i in f) for f in F]; s.m += [mat or s.mat] * len(F); s.d += [dens or s.dens] * len(F); return s
    def join(s, o): n = len(s.v); s.u += [q + (s.k * 37.0, 0) for q in o.u]; s.k += o.k; s.v += o.v; s.f += [tuple(i + n for i in f) for f in o.f]; s.m += o.m; s.d += o.d; return s
    def moved(s, M): s.v = [tuple(M[:3, :3] @ np.array(p) + M[:3, 3]) for p in s.v]; return s
    def mirror(s):
        """The same once more on the other side (x -> -x), added."""
        n = len(s.v); s.f += [tuple(i + n for i in f[::-1]) for f in s.f]; s.v += [(-p[0], p[1], p[2]) for p in s.v]; s.m += s.m; s.d += s.d; return s
    # ── shapes ──
    def loft(s, rings, caps=(False, False), mat=None, dens=None, closed=True, way='out', parts=None, cuts=()):
        """Rings of the same number of points, one after another. Its picture is one strip (or, with parts = [j0, j1, ...] and cuts = [i, ...], several), its lids are pictures of their own."""
        R = np.array([[tuple(p) for p in r] for r in rings], float); m, n = R.shape[:2]; nn = n if closed else n - 1; P = R.reshape(-1, 3); mid = P.mean(0); t = 0.
        for i in range(m - 1):                                                  # which way is out, once for the whole thing
            k = (np.arange(nn) + 1) % n; A, B_, C, D_ = R[i][:nn], R[i][k], R[i + 1][k], R[i + 1][:nn]; q = np.cross(C - A, D_ - B_); t += (q * ((A + B_ + C + D_) / 4 - mid)).sum()
        for r, sg, k in ((R[0], -1, 0), (R[-1], 1, 1)):
            if caps[k]: e = sum(np.cross(r[j] - r[0], r[j + 1] - r[0]) for j in range(1, n - 1)) * sg; t += np.dot(e, r.mean(0) - mid)
        flip = False if way == 'keep' else (t < 0) != (way == 'in'); parts = parts or [0, nn]; cuts = [0] + list(cuts) + [m - 1]; h = np.cumsum([0.] + [float(np.linalg.norm(R[i + 1] - R[i], axis=1).mean()) for i in range(m - 1)])
        for a_, b_ in zip(parts[:-1], parts[1:]):
            J = [j % n for j in range(a_, b_ + 1)]; seg = np.linalg.norm(R[:, J[1:]] - R[:, J[:-1]], axis=2); x = np.concatenate([np.zeros((m, 1)), np.cumsum(seg, 1)], 1); x = x - x[:, -1:] / 2
            for lo, hi in zip(cuts[:-1], cuts[1:]):
                f, u = [], []
                for i in range(lo, hi):
                    for q in range(len(J) - 1):
                        z = (i * n + J[q], i * n + J[q + 1], (i + 1) * n + J[q + 1], (i + 1) * n + J[q]); w = ((x[i, q], h[i]), (x[i, q + 1], h[i]), (x[i + 1, q + 1], h[i + 1]), (x[i + 1, q], h[i + 1])); f.append(z[::-1] if flip else z); u.append(w[::-1] if flip else w)
                s.add(P, f, mat, dens, 'keep', u)
        for k, r in ((0, 0), (1, m - 1)):
            if caps[k]: f = tuple(range(r * n, r * n + n)); f = f[::-1] if (k == 0) != flip else f; s.add(P, [f], mat, dens, 'keep')
        return s
    def tube(s, pts, r, n=8, caps=(True, True), mat=None, dens=None, flat=1., up=None, round_=0, way='out'):
        """A pipe along points; r one number or one for each. flat < 1 squeezes it across `up`."""
        pts = [np.asarray(p, float) for p in pts]; r = list(r) if hasattr(r, '__len__') else [r] * len(pts); T = [unit(pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]) for i in range(len(pts))]
        u = np.asarray(up, float) if up is not None else (V(0, 1, 0) if abs(T[0][1]) < .9 else V(1, 0, 0)); R = []
        if round_:                                                              # round ends
            e0, e1, r0, r1 = pts[0], pts[-1], r[0], r[-1]; k = [(.60, .80), (.92, .38)] if round_ > 1 else [(.55, .72)]                                              # (how far out, how wide there)
            pts = [e0 - T[0] * r0 * a for a, b in k[::-1]] + pts + [e1 + T[-1] * r1 * a for a, b in k]; r = [r0 * b for a, b in k[::-1]] + r + [r1 * b for a, b in k]; T = [T[0]] * len(k) + T + [T[-1]] * len(k)
        for p, q, t in zip(pts, r, T):
            u = unit(u - t * np.dot(u, t)); w = np.cross(t, u); R.append([p + q * (math.cos(a) * w + math.sin(a) * u * flat) for a in (np.arange(n) + .5) * 2 * math.pi / n])
        return s.loft(R, caps, mat, dens, True, way)
    def lathe(s, prof, at, axis, n=16, caps=(True, True), mat=None, dens=None, turn=0., way='out'):
        """prof: (how far along the axis, radius)."""
        a = unit(axis); u = unit(np.cross(a, V(0, 0, 1) if abs(a[2]) < .9 else V(1, 0, 0))); w = np.cross(a, u); at = np.asarray(at, float)
        return s.loft([[at + a * h + r * (math.cos(t) * u + math.sin(t) * w) for t in (np.arange(n) + turn) * 2 * math.pi / n] for h, r in prof], caps, mat, dens, True, way)
    def box(s, c, size, bev=.02, R=None, mat=None, dens=None, taper=(1, 1)):
        """A box with its edges broken. taper: how wide the +y end is against the -y end (x, z)."""
        h = np.asarray(size, float) / 2; b = min(bev, .45 * 2 * h.min()); P, idx = [], {}
        for sx in (-1, 1):
            for sy in (-1, 1):
                for sz in (-1, 1):
                    for ax in range(3):
                        q = h - b; q[ax] = h[ax]; p = q * (sx, sy, sz)
                        if sy > 0: p[0] *= taper[0]; p[2] *= taper[1]
                        idx[sx, sy, sz, ax] = len(P); P.append(p)
        F = []
        def quad(ids):
            q = np.array([P[i] for i in ids]); c_ = q.mean(0); nn = np.cross(q[1] - q[0], q[2] - q[0]); F.append(tuple(ids) if np.dot(nn, c_) > 0 else tuple(ids)[::-1])
        for ax in range(3):
            a, e = [i for i in range(3) if i != ax]
            for sg in (-1, 1):
                k = []
                for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1)): t = [0, 0, 0]; t[ax] = sg; t[a] = i; t[e] = j; k.append(idx[(*t, ax)])
                quad(k)
            for i in (-1, 1):
                for j in (-1, 1):
                    k = []
                    for sg, who in ((-1, a), (1, a), (1, e), (-1, e)): t = [0, 0, 0]; t[ax] = sg; t[a] = i; t[e] = j; k.append(idx[(*t, who)])
                    quad(k)
        for sx in (-1, 1):
            for sy in (-1, 1):
                for sz in (-1, 1): quad([idx[sx, sy, sz, i] for i in range(3)])
        R = np.eye(3) if R is None else np.asarray(R)[:3, :3]
        return s.add([R @ p + np.asarray(c, float) for p in P], F, mat, dens, 'keep', unfold(P, [list(f) for f in F]))
    def plate(s, outline, place, lo, hi, bev=.02, mat=None, dens=None, back=True):
        """A flat thing: outline [(a, b)] counter-clockwise, place(a, b, h) -> point; from height lo to hi, its upper edge broken."""
        L = np.asarray(outline, float); n = len(L); D = inward(L); top = L + D * bev; rings = [[place(a, b, lo) for a, b in L], [place(a, b, hi - bev) for a, b in L], [place(a, b, hi) for a, b in top]]
        return s.loft(rings, (back, True), mat, dens)
    def frame(s, line, normal, prof, mat=None, dens=None):
        """A rim along a closed line on a skin: line points, the skin's normal at each, prof [(outward from the opening, height over the skin)]."""
        P = np.asarray(line, float); n = len(P); R = []
        for i in range(n):
            N_ = unit(normal[i]); t = unit(P[(i + 1) % n] - P[i - 1]); o = np.cross(t, N_); a, b = unit(P[i] - P[i - 1]), unit(P[(i + 1) % n] - P[i]); k = 1 / max(math.sqrt((1 + np.dot(a, b)) / 2), .6)
            R.append([P[i] + o * x * k + N_ * h for x, h in prof])
        return s.loft([[R[i][j] for i in range(n)] for j in range(len(prof))][::-1], (False, False), mat, dens, True, 'keep')
    # ── into Blender ──
    def mesh(s, name, mats):
        used = sorted({i for f in s.f for i in f}); at = {j: i for i, j in enumerate(used)}; me = bpy.data.meshes.new(name); me.from_pydata([B(s.v[i]) for i in used], [], [tuple(at[i] for i in f) for f in s.f]); names = sorted(set(s.m))
        for m in names: me.materials.append(mats(m))
        me.polygons.foreach_set('material_index', [names.index(m) for m in s.m]); a = me.attributes.new('dens', 'FLOAT', 'FACE'); a.data.foreach_set('value', s.d); me.uv_layers.new(name='UV').data.foreach_set('uv', np.concatenate(s.u).astype(np.float32).ravel()); return me
    def object(s, name, mats, sharp=32, weld=1e-5, **k):
        me = s.mesh(name, mats); o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
        bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=weld); bmesh.ops.dissolve_degenerate(bm, dist=1e-5, edges=bm.edges[:]); bm.to_mesh(me); bm.free(); smooth(o, sharp); o['unwrap'] = 'keep'
        for a, b in k.items(): o[a] = b
        return o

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

def smooth(o, sharp=32, weighted=True):
    me = o.data; me.polygons.foreach_set('use_smooth', [True] * len(me.polygons)); me.set_sharp_from_angle(angle=math.radians(sharp))
    if weighted: m = o.modifiers.new('wn', 'WEIGHTED_NORMAL'); m.keep_sharp = True; m.weight = 60; m.mode = 'FACE_AREA_WITH_ANGLE'

def inward(L):
    """For every corner of a counter-clockwise outline: the way in, so long that both edges move in by one."""
    L = np.asarray(L, float); a = L - np.roll(L, 1, 0); b = np.roll(L, -1, 0) - L; a /= np.maximum(np.linalg.norm(a, axis=1, keepdims=True), 1e-9); b /= np.maximum(np.linalg.norm(b, axis=1, keepdims=True), 1e-9)
    na, nb = np.c_[-a[:, 1], a[:, 0]], np.c_[-b[:, 1], b[:, 0]]; m = na + nb; return m / np.maximum((m * na).sum(1, keepdims=True), .35)

def rounded(P, r, n=4):
    """A polygon with round corners; r one number or one a corner. Counter-clockwise."""
    P = [np.asarray(p, float) for p in P]; k = len(P); r = r if hasattr(r, '__len__') else [r] * k; out = []
    area = sum(P[i - 1][0] * P[i][1] - P[i][0] * P[i - 1][1] for i in range(k)); 
    if area < 0: P = P[::-1]; r = list(r)[::-1]
    for i in range(k):
        p, a, b = P[i], unit(P[i - 1] - P[i]), unit(P[(i + 1) % k] - P[i]); w = math.acos(max(-1, min(1, float(np.dot(a, b))))); q = r[i]
        if q < 1e-6: out.append(p); continue
        d = q / math.tan(w / 2); c = p + unit(a + b) * (q / math.sin(w / 2)); s0 = p + a * d - c; s1 = p + b * d - c; t0 = math.atan2(s0[1], s0[0]); t1 = math.atan2(s1[1], s1[0]); d_ = (t1 - t0 + math.pi) % (2 * math.pi) - math.pi
        for j in range(n + 1): t = t0 + d_ * j / n; out.append(c + q * V(math.cos(t), math.sin(t)))
    return np.array(out)

def dense(L, step):
    """More points along a closed line."""
    L = np.asarray(L, float); out = []
    for i in range(len(L)):
        a, b = L[i], L[(i + 1) % len(L)]; k = max(1, int(math.ceil(np.linalg.norm(b - a) / step))); out += [a + (b - a) * j / k for j in range(k)]
    return np.array(out)

def rot(axis, deg):
    a = unit(axis); t = math.radians(deg); K = np.array([[0, -a[2], a[1]], [a[2], 0, -a[0]], [-a[1], a[0], 0]]); M = np.eye(4); M[:3, :3] = np.eye(3) + math.sin(t) * K + (1 - math.cos(t)) * K @ K; return M
def move(*p): M = np.eye(4); M[:3, 3] = p; return M

class Skin:
    """Finds the place and the normal on a finished smooth shape."""
    def __init__(s, me):
        me.calc_loop_triangles(); s.v = np.array([v.co for v in me.vertices]); s.n = np.array([v.normal for v in me.vertices]); s.t = [tuple(t.vertices) for t in me.loop_triangles]; s.tree = BVHTree.FromPolygons([Vector(p) for p in s.v], s.t, all_triangles=True)
    def hit(s, p, d):
        """From p along d (the helicopter's axes): place and smooth normal of the first skin met."""
        q, n, i, _ = s.tree.ray_cast(Vector(B(p)), Vector(B(d)))
        if q is None: return None, None
        a, b, c = (s.v[k] for k in s.t[i]); w = np.linalg.lstsq(np.array([a - c, b - c]).T, np.array(q) - c, rcond=None)[0]; m = unit(w[0] * s.n[s.t[i][0]] + w[1] * s.n[s.t[i][1]] + (1 - w[0] - w[1]) * s.n[s.t[i][2]])
        return V(q[0], q[2], -q[1]), V(m[0], m[2], -m[1])
