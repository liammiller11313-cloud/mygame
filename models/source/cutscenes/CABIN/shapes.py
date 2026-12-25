"""Shapes the cabin needs and stuff.py has not: ribbons, sheets of cloth, quilts."""
from mats import *
X_, Y_, Z_ = (1, 0, 0), (0, 1, 0), (0, 0, 1)
def unit(v): return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)
def curve(pts, k=6):
    P = np.array(pts, float); Q = np.vstack([2 * P[0] - P[1], P, 2 * P[-1] - P[-2]]); out = []
    for i in range(len(P) - 1):
        for s in range(k): u = s / k; a, b, c, d = Q[i:i + 4]; out.append(.5 * ((2 * b) + (c - a) * u + (2 * a - 5 * b + 4 * c - d) * u * u + (3 * b - a - 3 * c + d) * u ** 3))
    return np.array(out + [P[-1]])
def strip(o, UV):
    """One long island instead of many: corner places in studs."""
    o.data.uv_layers.new(name='UV').data.foreach_set('uv', np.concatenate([np.asarray(q, np.float32).reshape(-1) for q in UV])); o['unwrap'] = 'keep'; return o
def ribbon(name, pts, side, w, mat, th=.022, k=0, at=None, back=True, u0=0., **keys):
    """A strap w wide along points; side: the way across (one, or one for each point). Rounded a little by its edges' normals."""
    P = curve(pts, k) if k else np.array(pts, float); n = len(P); sd = np.broadcast_to(np.asarray(side, float), (n, 3)) if np.ndim(side) == 1 or len(side) == n else np.array([np.interp(np.linspace(0, 1, n), np.linspace(0, 1, len(side)), np.array(side, float)[:, i]) for i in range(3)]).T
    T = unit(np.gradient(P, axis=0)); sd = unit(sd - T * (sd * T).sum(1, keepdims=True)); nn = np.cross(sd, T); w = np.broadcast_to(w, (n,))[:, None]; V = np.concatenate([P + sd * w / 2 + nn * th / 2, P - sd * w / 2 + nn * th / 2, P - sd * w / 2 - nn * th / 2, P + sd * w / 2 - nn * th / 2]); L = u0 + np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]; F, U, K = [], [], []; ww = float(np.mean(w)); wv = np.r_[0, ww, ww + th, 2 * ww + th, 2 * ww + 2 * th]
    vv = [(1, 0), (0, 0), (0, 1), (1, 1)]
    for i in range(n - 1):
        for q in range(4 if back else 4):
            if not back and q == 2: continue
            r = (q + 1) % 4; K.append([(L[i], wv[q]), (L[i], wv[q + 1]), (L[i + 1], wv[q + 1]), (L[i + 1], wv[q])][::-1]); F.append([q * n + i, r * n + i, r * n + i + 1, q * n + i + 1][::-1]); U.append([(L[i], vv[q][0] if q != 1 else 0), (L[i], vv[q][1] if q != 1 else 0), (L[i + 1], vv[q][1] if q != 1 else 0), (L[i + 1], vv[q][0] if q != 1 else 0)][::-1])
    for i, s in ((0, 1), (n - 1, -1)): f = [q * n + i for q in range(4)]; F.append(f if s > 0 else f[::-1]); U.append([(L[i], .5)] * 4); e = -.08 if i == 0 else L[-1] + .08; K.append([(e, 0), (e, ww), (e + th, ww), (e + th, 0)] if s > 0 else [(e, 0), (e + th, 0), (e + th, ww), (e, ww)])
    # which way is out
    a = V[F[0]]; c = np.cross(a[1] - a[0], a[2] - a[0]); 
    if c @ nn[0] < 0: F = [f[::-1] for f in F]; U = [u[::-1] for u in U]; K = [u[::-1] for u in K]
    return strip(mesh(name, V, F, mat, at, uv=U, angle=60, weighted=False, **keys), K)
def sheet(name, P, mat, th=.05, both=True, at=None, angle=60, flip=False, **keys):
    """A net of points (m, n, 3) as cloth th thick, its upper side where the points are; upper = du x dv unless flip."""
    m, n = P.shape[:2]; du, dv = np.gradient(P, axis=0), np.gradient(P, axis=1); nn = unit(np.cross(du, dv)); nn = -nn if flip else nn; top, F = grid(P); F = [f[::-1] for f in F] if flip else F; V = top; a = V[F[0]]; 
    if np.cross(a[1] - a[0], a[2] - a[0]) @ nn[0, 0] < 0: F = [f[::-1] for f in F]
    low = (P - nn * th).reshape(-1, 3); k = len(V); G = [[i + k for i in f[::-1]] for f in F] if both else []; rim = [i * n for i in range(m)] + [(m - 1) * n + j for j in range(1, n)] + [i * n + n - 1 for i in range(m - 2, -1, -1)] + [j for j in range(n - 2, 0, -1)]; E = {(f[i], f[(i + 1) % 4]) for f in F for i in range(4)}; H = []
    for i in range(len(rim)): p, q = rim[i], rim[(i + 1) % len(rim)]; H.append([q, p, p + k, q + k] if (p, q) in E else [p, q, q + k, p + k])
    o = mesh(name, np.concatenate([V, low]), F + H + G, mat, at, angle=angle, weighted=False, **keys); o.data.attributes.new('dens', 'FLOAT', 'FACE').data.foreach_set('value', [1.] * len(F) + [.6] * len(H) + [.3] * len(G)); return o
def pad(name, u, v, nrm, org, su, sv, mat, puff=.05, nu=4, nv=5, thick=.05, **keys):
    """A quilted panel on a wall: lower corner, the two ways along it and the way out of the wall. It swells in the middle of its fields."""
    u, v, nrm, org = (np.array(q, float) for q in (u, v, nrm, org)); a = np.r_[0, np.linspace(.07, su - .07, nu), su]; b = np.r_[0, np.linspace(.07, sv - .07, nv), sv]; A_, B_ = np.meshgrid(a, b, indexing='ij'); d = np.minimum(np.minimum(A_, su - A_), np.minimum(B_, sv - B_)); h = thick * S(d, -.02, .07) + puff * S(d, .0, .5); h[0] = h[-1] = 0; h[:, 0] = h[:, -1] = 0
    P = org + A_[..., None] * u + B_[..., None] * v + h[..., None] * nrm; V, F = grid(P); q = V[F[0]]; q = V[F[len(F) // 2]]
    if np.cross(q[1] - q[0], q[2] - q[0]) @ nrm < 0: F = [f[::-1] for f in F]
    return mesh(name, V, F, mat, angle=180, weighted=False, **keys)
def quad(name, u, v, org, su, sv, nrm, mat, nu=1, nv=1, **keys):
    u, v, org = (np.array(q, float) for q in (u, v, org)); P = org + (np.linspace(0, su, nu + 1)[:, None, None] * u) + (np.linspace(0, sv, nv + 1)[None, :, None] * v); V, F = grid(P); q = V[F[0]]
    if np.cross(q[1] - q[0], q[2] - q[0]) @ np.array(nrm, float) < 0: F = [f[::-1] for f in F]
    return mesh(name, V, F, mat, weighted=False, **keys)
def cord(name, pts, r, mat, sides=6, k=0, closed=False, **keys):
    """A tube with a paint layer: u along in studs, v round."""
    P = curve(pts, k) if k else np.array(pts, float); n = len(P); T = unit(np.gradient(P, axis=0)); 
    if closed: T[0] = T[-1] = unit(P[1] - P[-2])
    u = np.cross(T[0], (0, 1, 0)); u = u if np.linalg.norm(u) > .1 else np.cross(T[0], (1, 0, 0)); V = []; r = np.interp(np.linspace(0, 1, n), np.linspace(0, 1, len(r)), r) if np.ndim(r) else np.full(n, float(r))
    for i in range(n):
        u = unit(u - T[i] * (u @ T[i])); w = np.cross(T[i], u)
        for s in range(sides): a = 2 * math.pi * s / sides; V.append(P[i] + r[i] * (math.cos(a) * u + math.sin(a) * w))
    L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]; F, U = [], []
    for i in range(n - 1):
        for s in range(sides): t = (s + 1) % sides; F.append([i * sides + s, i * sides + t, (i + 1) * sides + t, (i + 1) * sides + s]); U.append([(L[i], s / sides), (L[i], (s + 1) / sides), (L[i + 1], (s + 1) / sides), (L[i + 1], s / sides)])
    c = 2 * math.pi * float(np.mean(r)); return strip(mesh(name, V, F, mat, uv=U, angle=180, weighted=False, **keys), [[(a, b * c) for a, b in q] for q in U])
def ring(name, c, r, t, nrm, mat, seg=12, sides=5, open_=0., squash=1., **keys):
    nrm = unit(np.array(nrm, float)); u = np.cross(nrm, (0, 1, 0)); u = unit(u if np.linalg.norm(u) > .1 else np.cross(nrm, (1, 0, 0))); v = np.cross(nrm, u); a = np.linspace(open_, 2 * math.pi - open_, seg + 1); return cord(name, [np.array(c) + r * (math.cos(q) * u + math.sin(q) * squash * v) for q in a], t, mat, sides, closed=open_ == 0, **keys)
_rbox = rbox
def rbox(name, size, at, mat, bevel=.03, seg=2, off='', bend=None, uv=None, **keys):
    """stuff.rbox where it is bent or very round; else a box with cut edges (44 triangles) or, seg 0, a plain one."""
    if bend is not None or seg > 2: return _rbox(name, size, at, mat, bevel, seg, off, bend, uv, **keys)
    keys.pop('cuts', None); h = np.array(size, float) / 2; sides = [(a, s, 'xyz'[a] if s < 0 else 'XYZ'[a]) for a in range(3) for s in (-1, 1)]
    if seg == 0:
        V = np.array([[x, y, z] for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)]) * h; F = []; 
        for a, s, n in sides:
            if n in off: continue
            f = [i for i in range(8) if (V[i][a] > 0) == (s > 0)]; c = V[f].mean(0); u = np.eye(3)[(a + 1) % 3]; v = np.eye(3)[(a + 2) % 3]; f.sort(key=lambda i: math.atan2((V[i] - c) @ v, (V[i] - c) @ u)); F.append(f if s > 0 else f[::-1])
        return mesh(name, V, F, mat, at, weighted=False, angle=30, **keys)
    b = min(bevel, *(h * .9)); V, idx, F = [], {}, []
    for sx in (-1, 1):
        for sy in (-1, 1):
            for sz in (-1, 1):
                for a in range(3): p = np.array((sx, sy, sz)) * (h - b); p[a] = (sx, sy, sz)[a] * h[a]; idx[(sx, sy, sz, a)] = len(V); V.append(p)
    V = np.array(V)
    def add(f):
        f = list(f); c = V[f].mean(0); n = np.cross(V[f[1]] - V[f[0]], V[f[2]] - V[f[0]]); F.append(f if n @ c > 0 else f[::-1])
    for a, s, n in sides:
        if n in off: continue
        u, v = (a + 1) % 3, (a + 2) % 3; q = []
        for su, sv in ((-1, -1), (1, -1), (1, 1), (-1, 1)): k = [0, 0, 0]; k[a], k[u], k[v] = s, su, sv; q.append(idx[(*k, a)])
        add(q)
    nm = lambda a, s: 'xyz'[a] if s < 0 else 'XYZ'[a]
    for a in range(3):
        u, v = (a + 1) % 3, (a + 2) % 3
        for su in (-1, 1):
            for sv in (-1, 1):
                if nm(u, su) in off or nm(v, sv) in off: continue
                q = []
                for s, w in ((-1, u), (1, u), (1, v), (-1, v)): k = [0, 0, 0]; k[a], k[u], k[v] = s, su, sv; q.append(idx[(*k, w)])
                add(q)
    for sx in (-1, 1):
        for sy in (-1, 1):
            for sz in (-1, 1):
                if any(nm(a, s) in off for a, s in enumerate((sx, sy, sz))): continue
                add([idx[(sx, sy, sz, a)] for a in range(3)])
    used = np.unique([i for f in F for i in f]); re = {int(k): i for i, k in enumerate(used)}; return mesh(name, V[used], [[re[i] for i in f] for f in F], mat, at, angle=80, **keys)
