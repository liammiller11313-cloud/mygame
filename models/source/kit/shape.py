"""shape.py: shells made of rings, and everything a gun is put together from. The outside of video game props, nothing else.

    import shape as sh
    G = sh.begin(folder, 'Name', 'Pistol')          one gun. Its caches go to folder/work, never into the kit
    b = sh.Obj('Body'); s = sh.Obj('Slide', at=(0, .1, .4), slides=(0, -1, 0), far=.31)

Studs. Muzzle +Y, top +Z, right side +X, (0, 0, 0) = the middle of the closed hand. A part is named by a word ('slide', 'screw'); the word is what surface.py
paints by. Every face knows its part and its island in the unwrap. `dens` = how sharp an island is beside the rest (1 = like the rest).
Whatever takes a `frame` or `place` wants a function (a, b, h) -> point: a and b lie in the surface, h stands on it."""
import sys, os, math, time, json, hashlib
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__))
for _p in (os.path.join(HERE, '..'), HERE):
    if _p not in sys.path: sys.path.insert(0, _p)
import studio_bl as st, bpy

# ── one gun ──────────────────────────────────────────────────────────────────
CLASSES = dict(Pistol=.95, SMG=1.55, Rifle=1.9, Marksman=2.15, Shotgun=2.0, LMG=2.3, Launcher=2.6, Special=1.35)      # how long the game makes them in first person
class Kit:
    def __init__(s, folder, name, klass):
        s.folder = os.path.abspath(folder); s.work = os.path.join(s.folder, 'work'); s.name, s.klass = name, klass; s.objs = {}; s.isl = []; s.parts = {}; s.lights = []; s.formula = {}; s.twin = None; s.density = 0; os.makedirs(s.work, exist_ok=True)
NOW = None
def begin(folder, name='Gun', klass='Rifle'):
    global NOW; assert klass in CLASSES, klass; NOW = Kit(folder, name, klass); return NOW
def part(name):
    """The number of a part. A new name gets the next one."""
    return name if isinstance(name, (int, np.integer)) else NOW.parts.setdefault(name, len(NOW.parts) + 1)
def part_name(n): return next((k for k, v in NOW.parts.items() if v == n), str(n))

# ── small tools ──────────────────────────────────────────────────────────────
def smooth(x, a, b):
    t = np.clip((np.asarray(x, float) - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)

def pchip(xs, ys, x):
    """A curve through points that never overshoots."""
    xs = np.asarray(xs, float); ys = np.asarray(ys, float); x = np.asarray(x, float); h = np.diff(xs); d = np.diff(ys) / h; n = len(xs); m = np.zeros(n)
    m[0], m[-1] = d[0], d[-1]
    for i in range(1, n - 1):
        if d[i - 1] * d[i] > 0:
            a, b = 2 * h[i] + h[i - 1], h[i] + 2 * h[i - 1]; m[i] = (a + b) / (a / d[i - 1] + b / d[i])
    i = np.clip(np.searchsorted(xs, x) - 1, 0, n - 2); t = (x - xs[i]) / h[i]; t = np.clip(t, 0, 1)
    return (2*t**3 - 3*t**2 + 1) * ys[i] + (t**3 - 2*t**2 + t) * h[i] * m[i] + (-2*t**3 + 3*t**2) * ys[i + 1] + (t**3 - t**2) * h[i] * m[i + 1]

def spline(pts, n=None, t=None):
    """A smooth line through points: n even steps, or at the given parts of the way (0..1). The points' own parts of the way come back with t='knots'."""
    pts = np.asarray(pts, float); c = np.r_[0, np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1))]; c /= c[-1]
    if isinstance(t, str): return c
    k = len(pts); h = np.diff(c); A = np.eye(k); B = np.zeros_like(pts)
    for i in range(1, k - 1):
        A[i, i - 1:i + 2] = h[i - 1], 2 * (h[i - 1] + h[i]), h[i]; B[i] = 6 * ((pts[i + 1] - pts[i]) / h[i] - (pts[i] - pts[i - 1]) / h[i - 1])
    M = np.linalg.solve(A, B); x = np.linspace(0, 1, n) if t is None else np.asarray(t, float)
    i = np.clip(np.searchsorted(c, x) - 1, 0, k - 2); a = ((c[i + 1] - x) / h[i])[:, None]; b = 1 - a; hh = (h[i] ** 2 / 6)[:, None]
    return a * pts[i] + b * pts[i + 1] + ((a**3 - a) * M[i] + (b**3 - b) * M[i + 1]) * hh

def by_turn(pts, n, k=1.0, upto=1.0):
    """n places along a spline (parts of the way), closer together where it bends."""
    u = np.linspace(0, upto, 801); d = np.diff(spline(pts, t=u), axis=0); L = np.linalg.norm(d, axis=1); turn = np.abs(np.gradient(np.unwrap(np.arctan2(d[:, 1], d[:, 0])))); c = np.r_[0, np.cumsum(L / L.sum() + k * turn / turn.sum())]; return np.interp(np.linspace(0, c[-1], n), c, u)

def smin(a, b, k):
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1); return b * (1 - h) + a * h - k * h * (1 - h)

def resample(line, n, closed=False, weight=None):
    """n points at even steps along a polyline."""
    line = np.asarray(line, float)
    if closed: line = np.r_[line, line[:1]]
    d = np.linalg.norm(np.diff(line, axis=0), axis=1)
    if weight is not None: d = d * weight
    c = np.r_[0, np.cumsum(d)]; x = np.linspace(0, c[-1], n + 1 if closed else n)
    out = np.stack([np.interp(x, c, line[:, i]) for i in range(line.shape[1])], 1); return out[:-1] if closed else out

# ── the builder: shells made of rings, each face with its part number and its island in the unwrap ───────────────
class Obj:
    """One piece. at: where it turns or starts from. slides + far, or turns + degrees: how it moves. loose=True: a tool for carve(), not a piece."""
    def __init__(s, name, at=(0, 0, 0), slides=None, far=None, turns=None, degrees=None, rest=None, loose=False):
        s.name = name; s.v = []; s.f = []; s.uv = []; s.pid = []; s.isl = []; s.at = tuple(map(float, at)); s.moves = {k: v for k, v in dict(slides=slides, far=far, turns=turns, degrees=degrees, rest=rest).items() if v is not None}
        if not loose: NOW.objs[name] = s
    def add(s, pts):
        i = len(s.v); s.v.extend(tuple(map(float, p)) for p in pts); return np.arange(i, i + len(pts))
    def face(s, idx, uv, isl, pid): s.f.append([int(i) for i in idx]); s.uv.append([(float(a), float(b)) for a, b in uv]); s.isl.append(isl); s.pid.append(part(pid))
    def mark(s):
        """Here: what comes after can be mirrored, moved or carved by itself."""
        return len(s.v), len(s.f)

def island(d=1.0):
    t = NOW.twin
    if t is not None:
        if t.i < len(t.keys): t.i += 1; return t.keys[t.i - 1]
        NOW.isl.append(d); t.keys.append(len(NOW.isl) - 1); t.i += 1; return t.keys[-1]
    NOW.isl.append(d); return len(NOW.isl) - 1
class Twins:
    """T = Twins(); for ...: with T: build one tooth. All of them share one place in the picture: right for things that are the same shape AND the same way round."""
    def __init__(s): s.keys = []; s.i = 0
    def __enter__(s): s.i = 0; s.old = NOW.twin; NOW.twin = s; return s
    def __exit__(s, *a): NOW.twin = s.old

def normal_of(p): p = np.asarray(p); q = np.roll(p, -1, 0); return np.cross(p, q).sum(0) / 2

def grid(o, G, pid, closed=True, dens=1.0, parts=None, idx=None, out=None, inward=False, plane=None, mids=None):
    """Rings G (rings x around x 3). pid: a number, or one for every step between rings. parts: [(from column, to column, density)].
    out: a direction the faces look; without it they look away from the rings' middle. plane: (u axis, v axis) for a flat unwrap."""
    G = np.asarray(G, float); R, M, _ = G.shape; I = o.add(G.reshape(-1, 3)).reshape(R, M) if idx is None else idx
    Gc = np.concatenate([G, G[:, :1]], 1) if closed else G; G0 = G.mean((0, 1)); cols = Gc.shape[1] - 1
    U = np.concatenate([np.zeros((R, 1)), np.cumsum(np.linalg.norm(np.diff(Gc, axis=1), axis=2), 1)], 1)
    V = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(G, axis=0), axis=2).mean(1))]); mid = G.mean(1); s = 0.0
    for r in range(R - 1):
        for m in range(cols):
            n = normal_of([Gc[r, m], Gc[r + 1, m], Gc[r + 1, m + 1], Gc[r, m + 1]]); c = (Gc[r, m] + Gc[r + 1, m + 1]) / 2
            s += np.dot(n, out if out is not None else c - (mid[r] + mid[r + 1]) / 2)
    flip = (s < 0) != inward
    for a, b, d, *row in parts or [(0, cols, dens)]:
        k = island(d); mu = (U[:, a] + U[:, b]) / 2 if mids is None else (U[:, mids] if cols % 2 == 0 else (U[:, mids] + U[:, mids + 1]) / 2)
        for r in range(*(row or (0, R - 1))):
            p = pid if np.isscalar(pid) else pid[r]
            for m in range(a, b):
                q = [(r, m), (r + 1, m), (r + 1, m + 1), (r, m + 1)]
                uv = [(U[i, j] - mu[i], V[i]) for i, j in q] if plane is None else [(np.dot(Gc[i, j] - G0, plane[0]), np.dot(Gc[i, j] - G0, plane[1])) for i, j in q]
                ix = [I[i, j % M] for i, j in q]
                if flip: ix.reverse(); uv.reverse()
                if len(set(ix)) > 2: o.face(ix, uv, k, p)
    return I

def cap(o, idx, pid, look, dens=1.0, axes=None):
    """One flat face over a ring, looking the way of `look`."""
    p = np.array([o.v[i] for i in idx]); n = normal_of(p); idx = list(idx)
    if np.dot(n, look) < 0: idx.reverse(); p = p[::-1]; n = -n
    if axes is None:
        n = n / np.linalg.norm(n); a = np.array([0, 1, 0]) if abs(n[1]) < 0.9 else np.array([1, 0, 0]); u = a - n * np.dot(a, n); u /= np.linalg.norm(u); axes = (u, np.cross(n, u))
    o.face(idx, [(np.dot(q - p.mean(0), axes[0]), np.dot(q - p.mean(0), axes[1])) for q in p], island(dens), pid)

def inward_normals(L):
    L = np.asarray(L, float); area = 0.5 * np.sum(L[:, 0] * np.roll(L[:, 1], -1) - np.roll(L[:, 0], -1) * L[:, 1]); e = np.roll(L, -1, 0) - L; e /= np.maximum(np.linalg.norm(e, axis=1), 1e-12)[:, None]
    n = np.stack([-e[:, 1], e[:, 0]], 1) * np.sign(area); m = n + np.roll(n, 1, 0); m /= np.maximum(np.linalg.norm(m, axis=1), 1e-9)[:, None]
    return m / np.maximum((m * n).sum(1), 0.5)[:, None]

def relief(o, L, rings, insets, pid, look, dens=1.0, foot=None, cap_pid=None):
    """A flat thing with an outline L (points in its own a, b) whose rings, from the foot up to the top, are given as places on the gun. insets: how far
    inside the outline each ring lies. foot: a ring of points that are there already. Unwrapped in one piece: the top, with its sides folded out."""
    L = np.asarray(L, float); K = len(L); m = inward_normals(L); rings = np.asarray(rings, float); n = len(rings)
    d = np.r_[np.cumsum(np.linalg.norm(np.diff(rings, axis=0), axis=2).mean(1)[::-1])[::-1], 0]; uvs = [L + m * insets[-1] - m * q for q in d]; k = island(dens)
    if foot is None: I = o.add(rings.reshape(-1, 3)).reshape(n, K)
    else: I = np.concatenate([np.asarray(foot)[None], o.add(rings[1:].reshape(-1, 3)).reshape(n - 1, K)])
    flip = np.dot(normal_of(rings[-1]), look) < 0
    for r in range(n - 1):
        for j in range(K):
            j2 = (j + 1) % K; q = [(r, j), (r, j2), (r + 1, j2), (r + 1, j)]
            if flip: q.reverse()
            o.face([I[i, c] for i, c in q], [uvs[i][c] for i, c in q], k, pid)
    ix = list(range(K)); ix = ix[::-1] if flip else ix; o.face([I[-1, c] for c in ix], [uvs[-1][c] for c in ix], k, cap_pid or pid); return I

def plate(o, L, frame, levels, pid, dens=1.0, cap_pid=None):
    """The same, standing on frame(a, b, h). levels: (inset, height) from the foot up; the last is the top."""
    L = np.asarray(L, float); m = inward_normals(L); rings = [[frame(a, b, h) for a, b in L + m * ins] for ins, h in levels]
    return relief(o, L, rings, [q[0] for q in levels], pid, np.array(frame(*L.mean(0), 1.0)) - np.array(frame(*L.mean(0), 0.0)), dens, None, cap_pid)

def circle(r, n, turn=0.0): a = np.arange(n) * 2 * np.pi / n + turn; return np.stack([r * np.cos(a), r * np.sin(a)], 1)

def frame_at(c, n, turn=0.0):
    c = np.asarray(c, float); n = np.asarray(n, float); n = n / np.linalg.norm(n); a = np.array([0, 1., 0]) if abs(n[1]) < 0.9 else np.array([1., 0, 0])
    u = a - n * np.dot(a, n); u /= np.linalg.norm(u); v = np.cross(n, u); t = math.radians(turn); u, v = u * math.cos(t) + v * math.sin(t), v * math.cos(t) - u * math.sin(t)
    return lambda a, b, h: c + u * a + v * b + n * h

def sweep(o, path, a, b, bev, pid, cx=0.0, dens=1.0, caps=(True, True), crown=0.0, after=None, start=6, parts=None):
    """A bar along a line in the gun's middle plane (y, z): half width a across the gun, half thickness b in the plane, edges cut by bev."""
    path = np.asarray(path, float); R = len(path); a, b, bev, cx, crown = [np.broadcast_to(np.asarray(q, float), (R,)) for q in (a, b, bev, cx, crown)]
    t = np.gradient(path, axis=0); t /= np.linalg.norm(t, axis=1)[:, None]; q = np.stack([-t[:, 1], t[:, 0]], 1); G = []
    for i in range(R):
        A, B, e = a[i], b[i], min(bev[i], a[i] * 0.9, b[i] * 0.9)
        sec = [(A, -B + e), (A, B - e), (A - e, B)] + ([(0, B + crown[i])] if crown.any() else []) + [(-A + e, B), (-A, B - e), (-A, -B + e), (-A + e, -B), (A - e, -B)]
        sec = sec[start:] + sec[:start]; G.append([(cx[i] + x, path[i, 0] + q[i, 0] * w, path[i, 1] + q[i, 1] * w) for x, w in sec])
    G = np.array(G)
    if after is not None: G = np.array([[after(p) for p in ring] for ring in G])
    I = grid(o, G, pid, dens=dens, parts=parts)
    if caps[0]: cap(o, I[0], pid if np.isscalar(pid) else pid[0], G[0].mean(0) - G[1].mean(0), dens)
    if caps[1]: cap(o, I[-1], pid if np.isscalar(pid) else pid[-1], G[-1].mean(0) - G[-2].mean(0), dens)
    return I

# ── outlines that melt into each other: found by looking outward from the middle ─────────────────────────────────
def trace(f, angles, far=0.42, steps=420):
    """How far out the shape f(a, b) < 0 reaches from (0, 0) in each direction."""
    t = np.linspace(far, 0.004, steps)[:, None]; v = f(t * np.cos(angles), t * np.sin(angles)); i = np.argmax(v < 0, axis=0); i = np.clip(i, 1, steps - 1); j = np.arange(len(angles))
    a, b = v[i - 1, j], v[i, j]; w = a / np.maximum(a - b, 1e-9); return t[i - 1, 0] + (t[i, 0] - t[i - 1, 0]) * w

def rbox(x, z, a, lo, hi, rlo, rhi):
    """Signed distance to a box |x| < a, lo < z < hi, whose lower and upper corners have their own rounding."""
    zc, hh = (lo + hi) / 2, (hi - lo) / 2; r = np.where(z < zc, rlo, rhi); qx = np.abs(x) - a + r; qz = np.abs(z - zc) - hh + r
    return np.minimum(np.maximum(qx, qz), 0) + np.hypot(np.maximum(qx, 0), np.maximum(qz, 0)) - r

def oval(x, z, a, b):
    k0 = np.hypot(x / a, z / b); k1 = np.hypot(x / a**2, z / b**2); return k0 * (k0 - 1) / np.maximum(k1, 1e-6)

# ── outlines ─────────────────────────────────────────────────────────────────
def rect(w, h, r=0.0, n=3, at=(0, 0)):
    """A box w x h round `at`, corners rounded by r with n points each (n = 2: cut off straight)."""
    x, y = w / 2, h / 2; return rounded([(-x, -y), (x, -y), (x, y), (-x, y)], r, n) + np.asarray(at, float)
def rounded(P, r, n=3):
    """A cornered outline with its corners rounded: r one number, or one for each corner (0 stays sharp)."""
    P = np.asarray(P, float); K = len(P); r = np.broadcast_to(np.asarray(r, float), (K,)); out = []
    for i in range(K):
        a, b, c = P[i - 1], P[i], P[(i + 1) % K]; u, v = a - b, c - b; lu, lv = np.linalg.norm(u), np.linalg.norm(v); u, v = u / lu, v / lv; w = math.acos(np.clip(u @ v, -1, 1))
        if r[i] <= 0 or n < 2 or w > math.pi - 1e-3: out.append(b[None]); continue
        d = min(r[i] / math.tan(w / 2), lu * .499, lv * .499); q = d * math.tan(w / 2); m = (u + v) / np.linalg.norm(u + v); c0 = b + m * q / math.sin(w / 2); a0 = math.atan2(*(b + u * d - c0)[::-1]); a1 = math.atan2(*(b + v * d - c0)[::-1]); da = (a1 - a0 + math.pi) % (2 * math.pi) - math.pi
        t = a0 + da * np.linspace(0, 1, n); out.append(c0 + q * np.stack([np.cos(t), np.sin(t)], 1))
    return np.concatenate(out)
def stadium(p, q, r, n=6):
    """A long hole or a rod's outline: from p to q, half as wide as r, n points round each end."""
    p, q = np.asarray(p, float), np.asarray(q, float); a = math.atan2(*(q - p)[::-1]); t = np.linspace(-np.pi / 2, np.pi / 2, n); e = lambda c, b: c + r * np.stack([np.cos(t + b), np.sin(t + b)], 1); return np.r_[e(q, a), e(p, a + np.pi)]
def star(r, n=6, deep=.24, turn=0.0, per=1):
    """A star's outline as in a star screw: n rounded points."""
    k = n * per * 2; a = np.arange(k) * 2 * np.pi / k; q = r * (1 - deep * (.5 - .5 * np.cos(a * n))); return np.stack([q * np.cos(a + turn), q * np.sin(a + turn)], 1)

# ── places ───────────────────────────────────────────────────────────────────
def look_frame(c, n, up=(0, 0, 1)):
    """Standing in front of a face that looks along n: a runs to the right, b up, h toward you."""
    c = np.asarray(c, float); n = np.asarray(n, float); n = n / np.linalg.norm(n); up = np.asarray(up, float); up = up if np.linalg.norm(np.cross(up, n)) > 1e-3 * np.linalg.norm(up) else np.array([0, 1., 0]) if abs(n[1]) < .9 else np.array([1., 0, 0])
    b = up - n * (up @ n); b /= np.linalg.norm(b); a = np.cross(b, n); return lambda x, y, h: c + a * x + b * y + n * h
def through(axis, at=0.0):
    """For an outline seen from the side, pushed along an axis: 'x' outline (y, z), 'y' outline (x, z), 'z' outline (x, y). h is the place on the axis."""
    return {'x': lambda a, b, h: np.array([at + h, a, b]), 'y': lambda a, b, h: np.array([a, at + h, b]), 'z': lambda a, b, h: np.array([a, b, at + h])}[axis]
def bent(place, dh):
    """The same place, its surface lifted by dh(a, b)."""
    return lambda a, b, h: place(a, b, h + dh(a, b))

def moved(o, since, f):
    """What was added since a mark goes through f(point) -> point; or f is a 4 x 4 or 3 x 3 matrix."""
    if not callable(f): M = np.asarray(f, float); f = (lambda p: M[:3, :3] @ p + M[:3, 3]) if M.shape == (4, 4) else (lambda p: M @ p)
    for i in range(since[0], len(o.v)): o.v[i] = tuple(map(float, f(np.array(o.v[i]))))
def turn_about(c, axis, deg):
    """A matrix for moved(): deg degrees round an axis through c."""
    from mathutils import Matrix, Vector
    T = Matrix.Translation(Vector(c)); return np.array(T @ Matrix.Rotation(math.radians(deg), 4, Vector(axis)) @ T.inverted())
def mirror(o, since, axis=0, at=0.0, share=False):
    """What was added since a mark once more on the other side. share=True: both sides use the same place in the picture (no writing on it then)."""
    v0, f0 = since; n = len(o.v); m = np.array(o.v[v0:n]); m[:, axis] = 2 * at - m[:, axis]; o.add(m); new = {}
    for i in range(f0, len(o.f)):
        k = o.isl[i]; k2 = k if share else new.setdefault(k, None)
        if k2 is None: k2 = new[k] = island(NOW.isl[k])
        o.f.append([j - v0 + n for j in o.f[i]][::-1]); o.uv.append((o.uv[i] if share else [(-a, b) for a, b in o.uv[i]])[::-1]); o.isl.append(k2); o.pid.append(o.pid[i])

# ── turned parts ─────────────────────────────────────────────────────────────
def turned(o, line, pid, at=(0, 0, 0), axis=(0, 1, 0), seg=24, bore=None, bore_pid='bore', caps=(True, True), dens=1.0, bore_dens=.45, up=(0, 0, 1), split=1, flute=None, turn=0.0, mouth_pid=None, cap_dens=None):
    """A thing off the lathe. line: (how far along the axis, radius) from the back to the front; pid one name, or one for every step. bore: (how far, radius) from the front inward:
    the first is the mouth, and a last radius of 0 or a floor closes it. flute(angle, along) -> factor on the radius (0 = right, 90 = up): flats, flutes, knurls. split: islands round it. The seam lies below."""
    f = look_frame(at, axis, up); a = np.arange(seg) * 2 * np.pi / seg - np.pi / 2 + math.radians(turn); k = lambda y: 1.0 if flute is None else np.array([flute(math.degrees(t) % 360, y) for t in a])
    ring = lambda y, r: [f(-u, v, y) for u, v in zip(np.cos(a) * r * k(y), np.sin(a) * r * k(y))]; plain = lambda y, r: [f(-u, v, y) for u, v in zip(np.cos(a) * r, np.sin(a) * r)]; n = f(0, 0, 1) - f(0, 0, 0); q = np.linspace(0, seg, split + 1).round().astype(int); u, w = f(1, 0, 0) - f(0, 0, 0), f(0, 1, 0) - f(0, 0, 0)
    G = [ring(y, r) for y, r in line]; one = isinstance(pid, (str, int)); first, last = (pid, pid) if one else (pid[0], pid[-1]); I = grid(o, G, pid, parts=[(i, j, dens) for i, j in zip(q, q[1:])]); cd = dens if cap_dens is None else cap_dens
    if caps[0]: cap(o, I[0], first, -n, cd)
    if bore is None:
        if caps[1]: cap(o, I[-1], mouth_pid or last, n, cd)
        return I
    B = [plain(y, r) for y, r in bore if r > 0]; J = o.add(np.array(B).reshape(-1, 3)).reshape(len(B), seg); grid(o, [G[-1], B[0]], mouth_pid or last, idx=np.stack([I[-1], J[0]]), out=n, plane=(u, w), dens=cd)
    if len(B) > 1: grid(o, B, bore_pid, idx=J, inward=True, dens=bore_dens)
    cap(o, J[-1], bore_pid, n, .2); return I
def cartridge(o, at, axis, long, r, case='case', bullet='bullet', seg=12, neck=.80, tip=.62, dens=.8):
    """A round as it is seen in a magazine: rim, case, neck, bullet. at: the middle of its base."""
    L = long; turned(o, [(0, r * .96), (L * .035, r), (L * .05, r * .86), (L * .075, r * .97), (L * tip * .86, r * .93), (L * tip * .92, r * neck), (L * tip, r * neck)], case, at, axis, seg, caps=(True, False), dens=dens)
    turned(o, [(L * (tip - .01), r * neck * .93), (L * (tip + (1 - tip) * .45), r * neck * .80), (L * (tip + (1 - tip) * .82), r * neck * .45), (L, r * neck * .14)], bullet, at, axis, seg, caps=(False, True), dens=dens)

# ── outlines pushed through, with holes ──────────────────────────────────────
class Hole:
    """What is cut into a prism: an outline in the same a, b. bev: how wide its edge is broken. deep: None goes through, a number is a pocket from the top. pid, floor: names of wall and floor."""
    def __init__(s, L, bev=.003, deep=None, pid=None, floor=None, dens=.6): s.L, s.bev, s.deep, s.pid, s.floor, s.dens = np.asarray(L, float), bev, deep, pid, floor, dens
def soft_edge(low, high, bev=.006, foot=None, seg=2):
    """Levels for prism() and plate(): (inset, height) with a rounded edge of seg steps at both ends; foot=0 leaves the lower one sharp."""
    fb = bev if foot is None else foot; q = lambda b: [(b * (1 - math.sin(t)), b * (1 - math.cos(t))) for t in np.linspace(0, np.pi / 2, seg + 1)] if b > 0 else [(0.0, 0.0)]
    return [(i, low + h) for i, h in q(fb)] + [(i, high - h) for i, h in q(bev)[::-1]]
def face_with_holes(o, outer, holes, pid, look, axes, dens):
    from mathutils import Vector, geometry
    idx = [int(i) for r in [outer, *holes] for i in r]; loops = [np.array([o.v[i] for i in r]) for r in [outer, *holes]]; mid = loops[0].mean(0); uv = lambda p: (np.dot(p - mid, axes[0]), np.dot(p - mid, axes[1])); k = island(dens)
    for t in geometry.tessellate_polygon([[Vector((*uv(p), 0)) for p in L] for L in loops]):
        ix = [idx[i] for i in t]; p = np.array([o.v[i] for i in ix]); n = normal_of(p)
        if np.linalg.norm(np.cross(p[1] - p[0], p[2] - p[0])) < 1e-12: continue
        if n @ look < 0: ix.reverse(); p = p[::-1]
        o.face(ix, [uv(q) for q in p], k, pid)
    return k
def prism(o, L, frame, levels, pid, holes=(), dens=1.0, side=None, caps=(True, True), cap_pid=None, corner=35, longest=.9, side_dens=None):
    """An outline L pushed along h from the first level to the last, both ends finished, with holes and slots through it. levels: soft_edge(...) or (inset, height) by hand.
    caps: which ends are closed. side: the sides' own part name. Its walls are unwrapped as strips that part at corners sharper than `corner` once a strip is `longest` studs."""
    L = np.asarray(L, float); K = len(L); m = inward_normals(L); holes = [h if isinstance(h, Hole) else Hole(h) for h in holes]; rings = np.array([[frame(a, b, h) for a, b in L + m * ins] for ins, h in levels]); n = len(levels); I = o.add(rings.reshape(-1, 3)).reshape(n, K); c = L.mean(0); O = np.array(frame(*c, levels[0][1]))
    ax = np.array(frame(c[0] + 1e-3, c[1], levels[0][1])) - O, np.array(frame(c[0], c[1] + 1e-3, levels[0][1])) - O; ax = [q / np.linalg.norm(q) for q in ax]; look = np.array(frame(*c, levels[-1][1])) - O; look /= np.linalg.norm(look); sd = side or pid
    # the walls: strips that part at corners
    d = np.roll(L, -1, 0) - L; ln = np.linalg.norm(d, axis=1); ang = np.arctan2(d[:, 1], d[:, 0]); t = np.degrees(np.abs((ang - np.roll(ang, 1) + np.pi) % (2 * np.pi) - np.pi)); s0 = int(np.argmax(t)); J = np.roll(I, -s0, 1); R = np.roll(rings, -s0, 1); t = np.roll(t, -s0); ln = np.roll(ln, -s0); cuts = [0]; run = 0.0
    for i in range(1, K):
        run += ln[i - 1]
        if run + ln[i] > longest and (t[i] > corner or run > longest): cuts.append(i); run = 0.0
    cuts.append(K); grid(o, R, sd, idx=J, parts=[(a, b, side_dens or dens) for a, b in zip(cuts, cuts[1:])])
    # the holes
    tops, lows = [], []; lo, hi = levels[0][1], levels[-1][1]
    for h in holes:
        hm = inward_normals(h.L); deep = hi - h.deep if h.deep else lo; bv = [(-h.bev, hi), (0.0, hi - h.bev)] if h.bev else [(0.0, hi)]; q = bv + ([(0.0, deep)] if h.deep else [(0.0, lo + h.bev), (-h.bev, lo)] if h.bev else [(0.0, lo)])
        H = np.array([[frame(a, b, z) for a, b in h.L + hm * ins] for ins, z in q]); Q = o.add(H.reshape(-1, 3)).reshape(len(q), len(h.L)); grid(o, H, h.pid or pid, idx=Q, inward=True, dens=h.dens); tops.append(Q[0])
        if h.deep: cap(o, Q[-1], h.floor or h.pid or pid, look, h.dens, ax)
        else: lows.append(Q[-1])
    for on, ring, hs, lk in ((caps[1], I[-1], tops, look), (caps[0], I[0], lows, -look)):
        if on: face_with_holes(o, ring, hs, cap_pid or pid, lk, ax, dens)
    return I
def box(o, lo, hi, pid, bev=.006, axis='x', holes=(), r=None, seg=2, dens=1.0, **kw):
    """A block with broken edges from corner lo to corner hi. Holes go through along `axis`; their outlines are in the other two of x, y, z, in that order. r: rounding of the four long edges."""
    lo, hi = np.minimum(lo, hi).astype(float), np.maximum(lo, hi).astype(float); k = 'xyz'.index(axis); a, b = [i for i in range(3) if i != k]; L = rect(hi[a] - lo[a], hi[b] - lo[b], bev if r is None else r, seg + 1, ((lo[a] + hi[a]) / 2, (lo[b] + hi[b]) / 2)); return prism(o, L, through(axis), soft_edge(lo[k], hi[k], bev, seg=seg), pid, holes, dens, **kw)

def carve(o, tool, since=(0, 0)):
    """Cuts the shape in `tool` (Obj('x', loose=True), built with the same functions, closed all round) out of what o has had added since a mark, which has to be closed too. For windows in round things:
    the ejection port of a slide, the window of a magazine. The cut faces keep the tool's part names and islands. Do it before mirror(); then look at check()."""
    v0, f0 = since; bpy.context.view_layer.update()
    def mesh(q, v0=0, f0=0):
        me = bpy.data.meshes.new('carve'); me.from_pydata(q.v[v0:], [], [[i - v0 for i in f] for f in q.f[f0:]]); u = me.uv_layers.new(name='UVMap'); u.data.foreach_set('uv', np.array([c for f in q.uv[f0:] for c in f], np.float32).ravel())
        for k in ('pid', 'isl'): a = me.attributes.new(k, 'INT', 'FACE'); a.data.foreach_set('value', np.array(getattr(q, k)[f0:], np.int32))
        ob = bpy.data.objects.new('carve', me); bpy.context.scene.collection.objects.link(ob); return ob
    A, B = mesh(o, v0, f0), mesh(tool); m = A.modifiers.new('b', 'BOOLEAN'); m.operation = 'DIFFERENCE'; m.solver = 'EXACT'; m.object = B; e = A.evaluated_get(bpy.context.evaluated_depsgraph_get()); me = e.to_mesh(); uv = me.uv_layers['UVMap'].data; pid, isl = me.attributes['pid'].data, me.attributes['isl'].data; new = []; pts = [tuple(v.co) for v in me.vertices]
    for p in me.polygons: new.append(([*p.vertices], [tuple(uv[i].uv) for i in p.loop_indices], isl[p.index].value, pid[p.index].value))
    assert new, 'carve: nothing left'; e.to_mesh_clear(); [bpy.data.objects.remove(q) for q in (A, B)]
    del o.v[v0:]; [s.__delitem__(slice(f0, None)) for s in (o.f, o.uv, o.isl, o.pid)]; I = o.add(pts)
    for ix, u, k, p in new:
        if len(set(ix)) > 2: o.f.append([int(I[i]) for i in ix]); o.uv.append(u); o.isl.append(k); o.pid.append(p)

# ── rails, serrations, ribs ──────────────────────────────────────────────────
def rail(o, place, long, pid, w=.125, h=.055, pitch=.059, slot=.031, deep=.018, base=None, dens=.8, ends=True):
    """A rail with its teeth. place(a along it, b across, h up); it starts at a = 0. w, h: over the teeth. base: half the foot's width (its neck is narrower than the teeth)."""
    n = max(1, int((long + slot) / pitch)); a0 = (long - (n * pitch - slot)) / 2; hw = w / 2; nk = base or hw * .76; f = h - deep; pt = lambda a, sec: [place(a, b, z) for b, z in sec]; low = [(-nk, -.002), (-nk, f - .010), (-hw * .90, f), (hw * .90, f), (nk, f - .010), (nk, -.002)]
    I = grid(o, [pt(0, low), pt(long, low)], pid, closed=False, out=np.array(place(0, 0, 1)) - np.array(place(0, 0, 0)), dens=dens, parts=[(0, 5, dens)])
    if ends: d = np.array(place(1, 0, 0)) - np.array(place(0, 0, 0)); cap(o, I[0], pid, -d, dens); cap(o, I[-1], pid, d, dens)
    sec = [(-hw * .90, f), (-hw, f + deep * .32), (-hw + deep * .55, h - .0015), (-hw + deep * .55 + .003, h), (hw - deep * .55 - .003, h), (hw - deep * .55, h - .0015), (hw, f + deep * .32), (hw * .90, f)]; T = Twins(); t = pitch - slot
    for i in range(n):
        a = a0 + i * pitch; e = .0022
        with (T if 0 < i < n - 1 and i % 2 else _NoTwin()):
            G = [[place(a + (e if z > f + 1e-6 else 0), b, z - (e * .7 if z > h - .003 else 0)) for b, z in sec], pt(a + e * 2, sec), pt(a + t - e * 2, sec), [place(a + t - (e if z > f + 1e-6 else 0), b, z - (e * .7 if z > h - .003 else 0)) for b, z in sec]]
            J = grid(o, G, pid, closed=False, out=np.array(place(0, 0, 1)) - np.array(place(0, 0, 0)), dens=dens); d = np.array(place(1, 0, 0)) - np.array(place(0, 0, 0)); cap(o, J[0], pid, -d, dens * .8); cap(o, J[-1], pid, d, dens * .8)
class _NoTwin:
    def __enter__(s): return s
    def __exit__(s, *a): pass
def serrations(o, place, long, high, n, pid, up=.006, lean=0.0, flat=.35, dens=1.0, soft=None, slant=.12):
    """n grip ribs on a slide or a safety: saw teeth across a surface that run out at both ends. place(a, b, h): a runs over the ribs, b along them. lean: how far their top is pushed along. slant: how much of a rib its near side takes."""
    p = long / n; e = soft or min(high * .12, up * 1.6); B = [(0, 0), (e, 1), (high - e, 1), (high, 0)]; G = []
    for i in range(n):
        for a, z in ((0, 0), (slant, 1), (slant + flat, 1), (.94, 0)): G.append([place((i + a) * p + lean * b / high, b, -.0015 + z * k * (up + .0015)) for b, k in B])
    G.append([place(long + lean * b / high, b, -.0015) for b, k in B]); grid(o, G, pid, closed=False, out=np.array(place(0, 0, 1)) - np.array(place(0, 0, 0)), dens=dens)
def stamp(o, L, place, pid, up=.007, soft=.009, dens=1.0, down=False):
    """A shape pressed out of sheet metal: rounded shoulders, a flat top. L: its outline at the foot, e.g. stadium(p, q, r). For one pressed INTO the sheet cut a pocket (Hole(..., deep=)) instead."""
    return plate(o, L, place, [(-.001, -.002), (soft * .22, up * .42), (soft * .62, up * .88), (soft, up)], pid, dens)
def ribs(o, place, at, high, wide, pid, up=.007, bev=.002, dens=1.0, start=0.0):
    """Bars that stand on a surface: one at every a in `at`, along b from start to start + high. They share one place in the picture."""
    T = Twins()
    for a in at:
        with T: plate(o, rect(wide, high, min(wide, high) * .3, 2), lambda x, y, h, a=a: place(a + x, start + high / 2 + y, h), [(0, -.002), (0, up - bev), (bev, up)], pid, dens)

# ── screws and pins ──────────────────────────────────────────────────────────
def screw(o, c, n, r, turn=0.0, kind='slot', h=0.0056, slot=0.0036, deep=0.0036, seg=14, dens=1.3, pid='screw', slot_pid='slot', root=0.003):
    """A screw head. kind: 'slot' (a real slot: two half discs and the floor between them), 'hex', 'star'. c lies on what it is screwed into, n looks out of it."""
    if kind != 'slot':
        f = look_frame(c, n); a = math.radians(turn); L = star(r * .56, turn=a) if kind == 'star' else circle(r * .56, 6, a); return prism(o, circle(r, seg), f, [(0, -root), (0, h - .0022), (.0022, h)], pid, [Hole(L, 0, min(deep * 1.6, h - .0008), slot_pid, slot_pid, dens * .7)], dens, caps=(False, True))
    f = frame_at(c, n, turn); a0 = math.asin(slot / r)
    for s in (1, -1):
        a = np.linspace(a0, math.pi - a0, seg // 2 + 1); L = np.stack([r * np.cos(a), r * np.sin(a) * s], 1); plate(o, L, f, [(0, -root), (0.0026, h)], pid, dens)
    e = .77 * r; q = [f(-e, -slot * 1.6, h - deep), f(e, -slot * 1.6, h - deep), f(e, slot * 1.6, h - deep), f(-e, slot * 1.6, h - deep)]; cap(o, o.add(q), slot_pid, n, dens * 0.8)
def pin(o, c, n, r, h=.004, kind='solid', seg=12, dens=1.2, pid='pin', root=.003):
    """The end of a pin. 'solid': a low dome. 'roll': rolled sheet, a hole in it and a gap."""
    if kind == 'roll': a = np.linspace(.30, 2 * np.pi - .30, seg); L = np.r_[np.stack([np.cos(a), np.sin(a)], 1) * r, np.stack([np.cos(a), np.sin(a)], 1)[::-1] * r * .55]; plate(o, L, look_frame(c, n), [(0, -root), (.0012, h)], pid, dens); return cap(o, o.add([look_frame(c, n)(x, y, .0004) for x, y in circle(r * .8, 8)]), 'slot', n, .5)
    plate(o, circle(r, seg), look_frame(c, n), [(0, -root), (0, h * .45), (r * .28, h * .86), (r * .62, h)], pid, dens)

# ── things that follow a line ────────────────────────────────────────────────
def tube(o, path, r, pid, sides=6, closed=False, caps=(True, True), dens=1.0, flat=1.0, up=None, longest=1.4):
    """A round rod along a line in space: wire, cord, a sling loop, a bent trigger guard. r: one number or one for each point. flat: its thickness beside its width."""
    P = np.asarray(path, float); n = len(P); t = np.roll(P, -1, 0) - np.roll(P, 1, 0) if closed else np.gradient(P, axis=0); t /= np.maximum(np.linalg.norm(t, axis=1), 1e-12)[:, None]; r = np.broadcast_to(np.asarray(r, float), (n,)); u = np.asarray(up, float) if up is not None else np.array([0, 0, 1.]) if abs(t[0][2]) < .9 else np.array([1., 0, 0]); G = []; a = np.arange(sides) * 2 * np.pi / sides + np.pi / sides
    for i in range(n): u = u - t[i] * (u @ t[i]); u /= np.linalg.norm(u); v = np.cross(t[i], u); G.append([P[i] + (u * math.sin(q) * flat + v * math.cos(q)) * r[i] for q in a])
    if closed: G.append(G[0])
    G = np.array(G); I = o.add(G[:n].reshape(-1, 3)).reshape(n, sides); I = np.r_[I, I[:1]] if closed else I; c = np.r_[0, np.cumsum(np.linalg.norm(np.diff(G.mean(1), axis=0), axis=1))]; k = max(1, int(math.ceil(c[-1] / longest))); cuts = sorted({int(np.argmin(abs(c - q))) for q in np.linspace(0, c[-1], k + 1)})
    grid(o, G, pid, idx=I, parts=[(0, sides, dens, a_, b_) for a_, b_ in zip(cuts, cuts[1:])])
    if not closed:
        if caps[0]: cap(o, I[0], pid, -t[0], dens)
        if caps[1]: cap(o, I[-1], pid, t[-1], dens)
    return I
def coil(o, at, s0, s1, turns, r, pid, per=10, sides=4, dens=.8, start=0.0, **kw):
    """Something wound round something: at(s, angle in radians) -> point. Cord round a grip, a wire handle. Bury the points by a third of r and the cord lies ON it."""
    n = int(turns * per) + 1; q = np.linspace(0, 1, n); return tube(o, [at(s0 + (s1 - s0) * t, start + t * turns * 2 * np.pi) for t in q], r, pid, sides, dens=dens, **kw)
def spring(o, a, b, r, wire, turns, pid='spring', per=10, sides=4, dens=.6):
    """A coil spring from a to b, r to the middle of its wire."""
    a, b = np.asarray(a, float), np.asarray(b, float); f = look_frame(a, b - a, (0.1, 0.2, 1)); return coil(o, lambda s, t: f(math.cos(t) * r, math.sin(t) * r, s), 0, np.linalg.norm(b - a), turns, wire, pid, per, sides, dens)
def hang(a, b, sag, n=24):
    """How a chain hangs between two points: a line of n points."""
    a, b = np.asarray(a, float), np.asarray(b, float); t = np.linspace(0, 1, n)[:, None]; return a + (b - a) * t - np.array([0, 0, 4 * sag]) * t * (1 - t)
def chain(o, path, r=.0075, pitch=.0195, pid='chain', dens=.8, sides=6):
    """A ball chain along a line."""
    P = np.asarray(path, float); L = np.linalg.norm(np.diff(P, axis=0), axis=1).sum(); n = max(2, int(round(L / pitch)) + 1); Q = resample(P, n); T, U = Twins(), Twins()
    for i, c in enumerate(Q):
        d = Q[min(i + 1, n - 1)] - Q[max(i - 1, 0)]; f = look_frame(c, d, (.3, .1, 1))
        with T: turned(o, [(-r * .88, r * .42), (-r * .32, r * .96), (r * .32, r * .96), (r * .88, r * .42)], pid, c, d, sides, dens=dens, up=(.3, .1, 1))
        if i < n - 1:
            with U: tube(o, [c + (Q[i + 1] - c) * .30, c + (Q[i + 1] - c) * .70], r * .30, pid, 3, caps=(False, False), dens=dens * .5)
def tag(o, place, pid='tag', w=.085, l=.150, t=.006, hole=.011, dens=1.2):
    """A flat tag with a rolled rim and a hole at its top (b = 0 is the hole; the tag hangs toward -b). Letters go on it with marks.py."""
    r = w / 2; c = -(l / 2 - hole * 1.9); L = stadium((0, c - l / 2 + r), (0, c + l / 2 - r), r, 8); m = inward_normals(L); H = circle(hole, 8); lv = soft_edge(-t / 2, t / 2, t * .35, seg=1); prism(o, L, place, lv, pid, [Hole(H, 0, dens=.3)], dens)
    for s in (1, -1): R = [[place(a, b, s * h) for a, b in L + m * q] for q, h in ((.0032, t * .49), (.0048, t * .49 + .0022), (.0075, t * .49 + .0022), (.0092, t * .49))]; grid(o, R, pid, out=(np.array(place(0, 0, s)) - np.array(place(0, 0, 0))), dens=dens * .8, plane=(np.array(place(1, 0, 0)) - np.array(place(0, 0, 0)), np.array(place(0, 1, 0)) - np.array(place(0, 0, 0))))

# ── magazines ────────────────────────────────────────────────────────────────
class Mag: pass
def magazine(o, top, long, deep, wide, pid='mag', lean=0.0, bend=0.0, r=.016, wall=.006, open=.10, hollow=False, seg=None, ribs=0, rib_wide=.012, rib_up=.005, rib_pid=None, foot='magfoot', foot_h=.030, foot_out=.012, dens=1.0, in_pid='maginside'):
    """A magazine, straight or curved. top: the middle of its upper end (y, z) in the gun's middle plane; long: along its middle line; deep: front to back; wide: across. lean: degrees its upper end runs forward
    as it goes down; bend: degrees it turns forward on the way down. open: how far one can look in from above; hollow=True: all the way (before carve() cuts a window). ribs: pressed ribs down each side.
    Gives back .side(s): place(a down the magazine, b toward the front, h out) for s = 1 right, -1 left; .front, .back: place(a down, b to the right, h out); .at(s) -> middle, down, forward."""
    seg = seg or (2 if not bend else 7); S = np.linspace(0, long, 200); a = np.radians(lean + bend * S / long); d = np.stack([np.sin(a), -np.cos(a)], 1); C_ = np.r_[[top], np.asarray(top, float) + np.cumsum((d[1:] + d[:-1]) / 2 * (S[1] - S[0]), 0)]; m = Mag()
    def at(s): t = math.radians(lean + bend * s / long); c = np.array([np.interp(s, S, C_[:, i]) for i in (0, 1)]) if 0 <= s <= long else (C_[0] + d[0] * s if s < 0 else C_[-1] + d[-1] * (s - long)); return c, np.array([math.sin(t), -math.cos(t)]), np.array([math.cos(t), math.sin(t)])
    def put(s, x, f): c, _, fw = at(s); q = c + fw * f; return np.array([x, q[0], q[1]])
    ss = np.linspace(0, long, seg); sec = rect(wide, deep, r, 3); ins = lambda q: rect(wide - 2 * q, deep - 2 * q, max(r - q, .003), 3); ring = lambda s, L: [put(s, x, f) for x, f in L]; K = len(sec); down = lambda s: np.array([0, *at(s)[1]])
    G = [ring(0, ins(.0025)), ring(.0025, sec)] + [ring(s, sec) for s in ss[1:]]; I = grid(o, G, pid, parts=[(0, K // 2, dens), (K // 2, K, dens)]); B = [ring(0, ins(wall))]; e = long - .004 if hollow else open
    for s in (ss[1:-1] if hollow else []): B.append(ring(s, ins(wall)))
    B.append(ring(e, ins(wall))); J = o.add(np.array(B).reshape(-1, 3)).reshape(len(B), K); grid(o, [G[0], B[0]], pid, idx=np.stack([I[0], J[0]]), out=-down(0), dens=dens * .7); grid(o, B, in_pid, idx=J, inward=True, dens=.45); cap(o, J[-1], in_pid, -down(e), .3); cap(o, I[-1], pid, down(long), .15)
    m.at, m.put, m.long = at, put, long; m.side = lambda s: lambda a_, b, h: put(a_, s * (wide / 2 + h), b); m.front = lambda a_, b, h: put(a_, b, deep / 2 + h); m.back = lambda a_, b, h: put(a_, b, -deep / 2 - h); m.half = (wide / 2, deep / 2)
    if foot: L = rect(wide + 2 * foot_out, deep + 2 * foot_out, r + foot_out, 3); prism(o, L, lambda x, f, h: put(long - .006 + h, x, f), soft_edge(0, foot_h, min(.006, foot_h * .3)), foot, dens=dens * .9)
    for i in range(ribs):
        b = (i + 1) / (ribs + 1) * deep - deep / 2; q = np.linspace(.10 * long, .90 * long, 3 if not bend else 8)
        for s in (1, -1): f = m.side(s); w = rib_wide / 2; grid(o, [[f(a_, b + k * w * (0.6 if j in (0, len(q) + 1) else 1), h if 0 < j < len(q) + 1 else -.0012) for k, h in ((-1, -.0012), (-.55, rib_up), (.55, rib_up), (1, -.0012))] for j, a_ in enumerate(np.r_[q[0], q[0] + .012, q[1:-1], q[-1] - .012, q[-1]])], rib_pid or pid, closed=False, out=np.array(f(0, 0, 1)) - np.array(f(0, 0, 0)), dens=dens * .8)
    return m

# ── the glow vials ───────────────────────────────────────────────────────────
def vial(o, at, look, size=.022, long=None, along=(1, 0, 0), socket='socket', glass='vial', rim=.0055, up=.0045, seg=10, dens=1.6, light=True):
    """One small dead glow vial in its socket. size: its width. long: for a rod its length along `along`; without it a bead. A rim stands on the metal, a groove lies inside it, in that the vial.
    It notes itself in the gun's lights, in the order they are built: the first one goes dark first. G.lights can be sorted afterwards."""
    r = size / 2; look = np.asarray(look, float) / np.linalg.norm(look); al = np.asarray(along, float); al = al - look * (al @ look); al /= np.linalg.norm(al); b = np.cross(look, al); c = np.asarray(at, float); f = lambda x, y, h: c + al * x + b * y + look * h; half = 0 if long is None else max(0, long / 2 - r); n = seg // 2 + (seg // 2) % 2
    line = lambda q: circle(q, seg) if not half else stadium((-half, 0), (half, 0), q, n + 1); ring = lambda q, h: [f(x, y, h) for x, y in line(q)]
    grid(o, [ring(r + rim + .0012, -.0030), ring(r + rim - .0010, up), ring(r + .0026, up), ring(r + .0010, .0003)], socket, out=look, plane=(al, b), dens=dens)
    G = [ring(r * 1.08, .0002), ring(r * .96, up * .60 + r * .12), ring(r * .62, up * .55 + r * .54)]; I = grid(o, G, glass, out=None, dens=dens, plane=(al, b)); cap(o, I[-1], glass, look, dens, (al, b))
    if light: top = up * .55 + r * .30; NOW.lights.append(dict(at=[round(float(q), 4) for q in f(0, 0, top)], faces=[round(float(q), 4) for q in look], along=[round(float(q), 4) for q in al], size=[round(long or size, 4), round(size, 4)], shape='rod' if half else 'bead', piece=o.name))


# ── the end of the building: what is never seen, the unwrap, blender ─────────
def triangles(v, f):
    from mathutils import Vector, geometry
    if len(f) == 3: return [tuple(f)]
    if len(f) == 4: return [(f[0], f[1], f[2]), (f[0], f[2], f[3])]
    p = np.array([v[i] for i in f]); n = normal_of(p); a = np.argmax(np.abs(n)); q = np.delete(p, a, 1); return [tuple(f[i] for i in t) for t in geometry.tessellate_polygon([[Vector((*r, 0)) for r in q]])]

def cull(seed=3, keep_parts=()):
    """Leaves out every face that no ray from outside can reach, seen for each mesh alone. In the gun's own space; islands shrink with it."""
    from mathutils import Vector
    from mathutils.bvhtree import BVHTree
    i = np.arange(170) + .5; ph = np.arccos(1 - 2 * i / 170); a = i * 2.399963; D = np.stack([np.sin(ph) * np.cos(a), np.sin(ph) * np.sin(a), np.cos(ph)], 1); said = []
    for o in NOW.objs.values():
        path = os.path.join(NOW.work, f"cull_{o.name}_{hashlib.md5(repr((np.round(o.v, 6).tolist(), o.f, sorted(keep_parts), [part_name(q) in keep_parts for q in o.pid])).encode()).hexdigest()[:10]}.json"); known = json.load(open(path)) if os.path.exists(path) else None          # the same shape again: no need to look twice
        V = np.array(o.v); T = [t for f in o.f for t in triangles(o.v, f)]; tree = BVHTree.FromPolygons([Vector(q) for q in V], T, all_triangles=True); keep = []
        for f, p_ in zip(o.f, o.pid) if known is None else ():
            seen = part_name(p_) in keep_parts
            for t in ([] if seen else triangles(o.v, f)):                   # places on the triangles themselves: a bent four-cornered face lies between two ways of folding it
                p = V[list(t)]; n = np.cross(p[1] - p[0], p[2] - p[0]); L = np.linalg.norm(n)
                if L < 1e-10: continue
                n = n / L; n = n if n @ normal_of(V[f]) > 0 else -n; c = p.mean(0); d = D[D @ n > 0.03]; d = d[np.argsort(-(d @ n))]
                for q in [c] + [c + (r - c) * .88 for r in p] + [c + ((p[k] + p[k - 1]) / 2 - c) * .88 for k in range(3)]:
                    at = Vector(q + n * 2e-4)
                    for r in d:
                        if tree.ray_cast(at, Vector(r))[0] is None: seen = True; break
                    if seen: break
                if seen: break
            keep.append(seen)
        rng = np.random.default_rng(seed)
        for i in [i for i, k in enumerate(keep) if not k] if known is None else ():
            tt = triangles(o.v, o.f[i]); nn = normal_of(V[o.f[i]])
            for _ in range(70):
                p = V[list(tt[rng.integers(len(tt))])]; n = np.cross(p[1] - p[0], p[2] - p[0]); L = np.linalg.norm(n)
                if L < 1e-10: continue
                n = n / L; n = n if n @ nn > 0 else -n; w = rng.dirichlet((.6, .6, .6)); at = Vector(w @ p + n * 2e-4); d = rng.normal(size=(26, 3)); d /= np.linalg.norm(d, axis=1)[:, None]; d *= np.sign(d @ n)[:, None]
                if any(tree.ray_cast(at, Vector(r))[0] is None for r in d): keep[i] = True; break
        keep = keep if known is None else known; known is None and json.dump([bool(k) for k in keep], open(path, 'w')); gone = sum(len(f) - 2 for f, k in zip(o.f, keep) if not k); said.append(f'{o.name} {gone}')
        for k in ('f', 'uv', 'pid', 'isl'): setattr(o, k, [q for q, s in zip(getattr(o, k), keep) if s])
        used = sorted({i for f in o.f for i in f}); at = {j: i for i, j in enumerate(used)}; o.v = [o.v[j] for j in used]; o.f = [[at[i] for i in f] for f in o.f]
    print('never seen, left out (triangles):', ', '.join(said), flush=True)

def pack(size=1024, apart=11, tries=240, cell=2):
    """All islands into one square by their true shapes, small ones into the hollows of large ones: the largest scale at which every one finds a place. Texels a stud comes back.
    apart: texels between two islands; the coarse cells and the rounding take up to five of them, so 11 leaves at least 6."""
    import ctypes
    from fast import C
    ptr = lambda a: a.ctypes.data_as(ctypes.c_void_p); tris = {}; at_ = {}
    for o in NOW.objs.values():
        o.met = [list(q) for q in o.uv]
        for f, uv, k in zip(o.f, o.uv, o.isl):
            u = np.array(uv) * NOW.isl[k]; at_.setdefault(k, []).append(u); idx = {j: i for i, j in enumerate(f)}
            tris.setdefault(k, []).extend(u[[idx[j] for j in t]] for t in triangles(o.v, f))
    keys = list(tris); low = {k: np.concatenate(at_[k]).min(0) for k in keys}; dim = {k: np.concatenate(at_[k]).max(0) - low[k] for k in keys}; T = {k: np.array(tris[k], np.float32) - low[k].astype(np.float32) for k in keys}; area = {k: float(np.abs(np.cross(np.c_[q[:, 1] - q[:, 0], np.zeros(len(q))], np.c_[q[:, 2] - q[:, 0], np.zeros(len(q))])[:, 2]).sum() / 2) for k, q in T.items()}
    turned = lambda q, d, r: q if r == 0 else np.stack([d[1] - q[..., 1], q[..., 0]], -1) if r == 1 else np.stack([d[0] - q[..., 0], d[1] - q[..., 1]], -1) if r == 2 else np.stack([q[..., 1], d[0] - q[..., 0]], -1)
    N = size // cell; ow = N // 64 + 2; R = apart / 2 / cell; edge = R + .5                       # in cells
    def masks(S):
        out = {}
        for k in keys:
            for r in range(4):
                d = dim[k][::-1] if r % 2 else dim[k]; w, h = (int(math.ceil(v * S / cell + 2 * edge)) for v in d); mo = (w + 63) // 64; m = np.zeros((h, mo), np.uint64); q = np.ascontiguousarray((turned(T[k], dim[k], r) * S / cell + edge).reshape(-1, 6), np.float32); C.mask(ptr(q), len(q), ctypes.c_float(R), w, h, mo, ptr(m)); out[k, r] = (m, w, h, mo)
        return out
    def attempt(M, order):
        occ = np.zeros((N + 1, ow), np.uint64); at = {}; x, y = ctypes.c_int(), ctypes.c_int()
        for k in order:
            best = None
            for r in range(4):
                m, w, h, mo = M[k, r]
                if w > N or h > N: continue
                if C.place(ptr(m), w, h, mo, ptr(occ), N, N, ow, N if best is None else min(N, best[0] + (h if best[4] == h else h)), ctypes.byref(x), ctypes.byref(y)):
                    v = y.value + h
                    if best is None or (v, x.value) < (best[0], best[2]): best = (v, y.value, x.value, r, h)
            if best is None: return None
            _, by, bx, r, _ = best; m, w, h, mo = M[k, r]; C.take(ptr(m), h, mo, ptr(occ), ow, bx, by); at[k] = (bx * cell, by * cell, r)
        return at
    key = hashlib.md5(repr([(k, dim[k].round(5).tolist(), round(area[k], 6)) for k in keys]).encode() + b'shape %d %d %d' % (size, apart, cell)).hexdigest()[:10]; path = os.path.join(NOW.work, f'pack_{key}.json')
    if os.path.exists(path): S, at = json.load(open(path)); at = {int(k): tuple(v) for k, v in at.items()}
    else:
        ways = [lambda k: -max(dim[k]), lambda k: -area[k], lambda k: -(dim[k][0] + dim[k][1]), lambda k: -dim[k][0] * dim[k][1]]; full = size * math.sqrt(1 / sum(area.values())); S = full * .74; best = None; rng = np.random.default_rng(1); n = done = 0
        while best is None:
            M = masks(S)
            for way in ways:
                at = attempt(M, sorted(keys, key=way))
                if at: best = (S, at); break
            else: S *= .985
        step = 1.02; M = masks(S * step)
        while done < tries:                                             # a fixed number, so that the same gun always gets the same layout
            way = ways[n % 4]; j = {k: 1.0 if n < 4 else math.exp(rng.normal() * .20) for k in keys}; at = attempt(M, sorted(keys, key=lambda k: way(k) * j[k])); n += 1; done += 1
            if at: best = (best[0] * step, at); M = masks(best[0] * step); n = 0
            elif n % 14 == 13: step = 1 + (step - 1) * .6; M = masks(best[0] * step)
        S, at = best; json.dump([S, at], open(path, 'w'))
    off = edge * cell
    for o in NOW.objs.values():
        for i, (uv, k) in enumerate(zip(o.uv, o.isl)): x, y, r = at[k]; u = turned(np.array(uv) * NOW.isl[k] - low[k], dim[k], r) * S; o.uv[i] = [((a + x + off) / size, (b + y + off) / size) for a, b in u]
    NOW.density = S; print(f'unwrap: {len(keys)} islands, {S:.0f} texels a stud, {sum(area.values()) * S * S / size**2:.0%} of the square is gun; the longest island is {max(max(d) for d in dim.values()):.2f} studs' + (' and holds the rest back' if max(max(d) for d in dim.values()) * S > size * .93 else ''), flush=True); return S

def count():
    names = {v: k for k, v in NOW.parts.items()}; all_ = {}; per = {}
    for o in NOW.objs.values():
        for f, p in zip(o.f, o.pid): all_[names[p]] = all_.get(names[p], 0) + len(f) - 2; per[o.name] = per.get(o.name, 0) + len(f) - 2
    print('triangles', sum(per.values()), per, dict(sorted(all_.items(), key=lambda q: -q[1])), flush=True); return sum(per.values())

def shading(name, f):
    """For a skin that is a formula: f(x, y, z) -> signed distance (arrays). Its shading is then taken from that and not from the flat faces: no dents where one round thing runs into another."""
    NOW.formula[part(name)] = f
def true_normals(me):
    if not NOW.formula: return
    n = len(me.loops); N = np.empty(n * 3, np.float32); me.corner_normals.foreach_get('vector', N); N = N.reshape(-1, 3); vi = np.empty(n, np.int32); me.loops.foreach_get('vertex_index', vi); co = np.empty(len(me.vertices) * 3, np.float32); me.vertices.foreach_get('co', co); co = co.reshape(-1, 3).astype(float)
    pid = np.empty(len(me.polygons), np.int32); me.attributes['pid'].data.foreach_get('value', pid); tot = np.empty(len(me.polygons), np.int32); me.polygons.foreach_get('loop_total', tot); lp = np.repeat(pid, tot); e = 4e-4
    for k, F in NOW.formula.items():
        ok = np.flatnonzero(lp == k)
        if not len(ok): continue
        p = co[vi[ok]]; d = lambda i: np.eye(3)[i] * e; g = np.stack([np.asarray(F(*(p + d(i)).T)) - np.asarray(F(*(p - d(i)).T)) for i in range(3)], 1); g /= np.maximum(np.linalg.norm(g, axis=1), 1e-12)[:, None]; good = (g * N[ok]).sum(1) > .75; N[ok[good]] = g[good]
    me.normals_split_custom_set(N.tolist()); me.update()

def to_blender(smooth_deg=50):
    objs = []
    for o in NOW.objs.values():
        me = bpy.data.meshes.new(o.name); me.from_pydata(o.v, [], o.f); uv = me.uv_layers.new(name='UVMap'); uv.data.foreach_set('uv', np.array([c for f in o.uv for c in f], np.float32).ravel())
        a = me.attributes.new('met', 'FLOAT2', 'CORNER'); a.data.foreach_set('vector', np.array([c for f in o.met for c in f], np.float32).ravel())
        a = me.attributes.new('pid', 'INT', 'FACE'); a.data.foreach_set('value', np.array(o.pid, np.int32)); ob = bpy.data.objects.new(o.name, me); bpy.context.scene.collection.objects.link(ob); objs.append(ob)
        import bmesh
        bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.triangulate(bm, faces=bm.faces, quad_method='BEAUTY', ngon_method='BEAUTY'); bm.to_mesh(me); bm.free()
        me.shade_smooth(); me.set_sharp_from_angle(angle=math.radians(smooth_deg)); m = ob.modifiers.new('wn', 'WEIGHTED_NORMAL'); m.keep_sharp = True; m.weight = 60
        for q in bpy.context.scene.objects: q.select_set(False)
        bpy.context.view_layer.objects.active = ob; ob.select_set(True); bpy.ops.object.modifier_apply(modifier='wn')
        true_normals(me)
    return objs

CLAY = [(.12, .125, .14, 1, .36), (.40, .385, .36, 1, .34), (.17, .075, .032, 0, .42), (.030, .031, .034, 0, .55), (.34, .28, .19, 0, .45), (.20, .21, .22, 1, .45), (.55, .36, .13, 1, .3), (.07, .08, .10, 1, .3)]
def clay(objs, colours=None):
    """Plain colours, for looking at the shape. colours: {part name: (r, g, b, metal, rough)}; what is not in it gets one of eight. surface.flat_colours(looks) makes them from the materials."""
    C = {}; [C.__setitem__(v, (colours or {}).get(k, CLAY[v % len(CLAY)])) for k, v in NOW.parts.items()]
    m = bpy.data.materials.new('Clay'); m.use_nodes = True; n, l = m.node_tree.nodes, m.node_tree.links; b = n['Principled BSDF']
    a = n.new('ShaderNodeAttribute'); a.attribute_name = 'col'; l.new(a.outputs['Color'], b.inputs['Base Color']); a = n.new('ShaderNodeAttribute'); a.attribute_name = 'mr'; s = n.new('ShaderNodeSeparateXYZ'); l.new(a.outputs['Vector'], s.inputs[0]); l.new(s.outputs[0], b.inputs['Metallic']); l.new(s.outputs[1], b.inputs['Roughness'])
    e = n.new('ShaderNodeBevel'); e.samples = 4; e.inputs['Radius'].default_value = 0.004; l.new(e.outputs[0], b.inputs['Normal'])
    for o in objs:
        me = o.data; pid = np.zeros(len(me.polygons), np.int32); me.attributes['pid'].data.foreach_get('value', pid); c = me.attributes.new('col', 'FLOAT_COLOR', 'FACE'); c.data.foreach_set('color', np.array([C[p][:3] + (1,) for p in pid], np.float32).ravel())
        c = me.attributes.new('mr', 'FLOAT_VECTOR', 'FACE'); c.data.foreach_set('vector', np.array([(C[p][3], C[p][4], 0) for p in pid], np.float32).ravel()); me.materials.clear(); me.materials.append(m)

def stage(objs, long=3.0):
    """Any gun into the studio's middle, about as large as the Sawn-Off (a tall pistol a little smaller), so that every camera and lamp of studio_bl fits it. Gives back a function: a point of the gun -> its place on the stage."""
    from mathutils import Matrix, Vector
    p = np.array([o.matrix_world @ Vector(c) for o in objs for c in o.bound_box]); lo, hi = p.min(0), p.max(0); k = min(long / (hi - lo).max(), 1.45 / (hi - lo)[2]); M = Matrix.Translation((0, 1.06, .10)) @ Matrix.Scale(k, 4) @ Matrix.Translation(-Vector((lo + hi) / 2))
    for o in objs: o.matrix_world = M @ o.matrix_world
    bpy.context.view_layer.update(); f = lambda q: tuple(M @ Vector(q)); f.floor = .10 - (hi - lo)[2] / 2 * k - .12; f.k = k; return f

def shots(out, cams, size, samples, own=None, put=None, floor=None):
    """Names of studio_bl's cameras, or of `own` ones {name: (eye, looks at, focal length)} in the gun's own studs; name@x0:y0:x1:y1 for a piece of the picture (parts of the whole, from the lower left)."""
    for k, (eye, to, lens) in (own or {}).items(): st.CAMS[k] = ((put(eye), put(to)) if put else (eye, to)) + (lens,)
    if floor is not None and not bpy.data.objects.get('ST_Key'): st.lights(True, floor)
    r = bpy.context.scene.render
    for c in cams:
        n, _, b = c.partition('@'); r.use_border = r.use_crop_to_border = bool(b)
        if b: r.border_min_x, r.border_min_y, r.border_max_x, r.border_max_y = (float(q) for q in b.split(':'))
        st.shoot(out, [n], size, samples)
    r.use_border = r.use_crop_to_border = False
