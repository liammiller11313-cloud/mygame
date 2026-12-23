"""gun.py: the shape of the Sawn-Off, from nothing. A video game prop, the outside only. build.py makes the finished files out of it.

    python gun.py clay hero,fp 960x540 24 name        the shape in plain colours, to look at

Muzzle +Y, top +Z, right side +X, studs, (0, 0, 0) = the middle of the closed hand.
Every part is a shell made of rings. Each face knows its part number (pid) and paint.py paints by it. What nobody can ever see is left out (cull),
seen for each of the five meshes alone, so that hammers, triggers and barrels can still move."""
import sys, os, math, time, json, hashlib
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, '..', '..')); sys.path.insert(0, HERE)
import studio_bl as st, bpy
import graver as gr

# ── the numbers ──────────────────────────────────────────────────────────────
ZB = 0.41                                   # height of the barrels' middle line
XB0, XB1 = 0.1225, 0.1155                   # its distance from the middle, breech and muzzle
Y_BREECH = 0.780                            # where the gun breaks open
Y_MUZ = {1: 2.640, -1: 2.604}               # the left one came off a little shorter
CUT = {1: (0.060, -0.030), -1: (-0.075, 0.045)}   # how far from square each cut is: per stud of height, per stud across
R_BORE = 0.0795
R_CHAMBER, DEEP = 0.0900, 0.17                # what a shell slides into, and how far one can look down it. The game draws the shells
R_OUT = [(0.78, .1240), (0.92, .1240), (1.06, .1222), (1.22, .1182), (1.45, .1130), (1.80, .1080), (2.25, .1050), (2.64, .1035)]
N_BARREL = 36

Y_REAR = 0.475                              # the action ends, the wood begins
BOW, BOW_X = 0.019, 0.170                   # and this joint bows forward in the middle
RF, LF = 0.1235, 0.158                      # the fences: radius, and how far they reach back
Z_TABLE = 0.335                             # top of the bar the barrels lie on
Z_BODY = 0.462                              # top of the action's body
PIN = gr.PIN                                # hinge pin (y, z)
HUB = gr.PIVOT                              # hammer axle (y, z)

# the grip's middle line: distance along it, slope below the horizon, tilt of the cross section, half height, half width, 0 box .. 1 oval
GRIP = np.array([
    (0.00, 10.0,  0.0, .1725, .1660, 0.00), (0.10, 17.0, 10.0, .1650, .1600, 0.18), (0.20, 26.5, 24.0, .1540, .1535, 0.55), (0.30, 34.5, 33.5, .1455, .1465, 0.92),
    (0.40, 40.5, 40.5, .1425, .1415, 1.00), (0.50, 44.5, 44.5, .1465, .1410, 1.00), (0.60, 47.0, 47.0, .1535, .1435, 1.00), (0.70, 48.5, 48.5, .1585, .1460, 1.00),
    (0.80, 49.5, 49.5, .1615, .1480, 1.00), (0.90, 50.5, 50.5, .1640, .1500, 1.00), (1.00, 51.0, 51.0, .1680, .1530, 1.00), (1.10, 51.5, 51.5, .1735, .1565, 1.00),
    (1.20, 51.5, 51.5, .1790, .1600, 1.00), (1.26, 51.5, 51.5, .1810, .1610, 1.00), (1.32, 51.5, 51.5, .1820, .1615, 1.00)])
GRIP_START, GRIP_LEN = (Y_REAR - 0.004, 0.290), 1.258
TAPE_S, TAPE_W, TAPE_TURNS, TAPE_STEP = 0.690, 0.080, 2.25, 0.080     # first turn's middle along the grip, half width, turns, advance a turn
TAPE_LO, TAPE_HI = 0.700, 0.858              # the wood between these is under the tape
# part numbers: what paint.py goes by
P = dict(barrel=1, rib=2, cut=3, bore=4, bead=5, grip=6, fore=7, end=8, action=9, plate=10, hammer=11, screw=12, lever=13, trigger=14, tape=15, iron=16, pin=17, guard=18, tang=19, face=20, striker=21, breech=22, slot=23, chamber=24)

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
ISL = []                                    # one density per island: 1 = as sharp as the rest
class Obj:
    all = {}
    def __init__(s, name): s.name = name; s.v = []; s.f = []; s.uv = []; s.pid = []; s.isl = []; s.flat = []; Obj.all[name] = s
    def add(s, pts):
        i = len(s.v); s.v.extend(tuple(map(float, p)) for p in pts); return np.arange(i, i + len(pts))
    def face(s, idx, uv, isl, pid): s.f.append([int(i) for i in idx]); s.uv.append([(float(a), float(b)) for a, b in uv]); s.isl.append(isl); s.pid.append(pid)

def island(d=1.0): ISL.append(d); return len(ISL) - 1

def normal_of(p): p = np.asarray(p); q = np.roll(p, -1, 0); return np.cross(p, q).sum(0) / 2

def grid(o, G, pid, closed=True, dens=1.0, parts=None, idx=None, out=None, inward=False, plane=None, mids=None):
    """Rings G (rings x around x 3). pid: a number, or one for every step between rings. parts: [(from column, to column, density)].
    out: a direction the faces look; without it they look away from the rings' middle. plane: (u axis, v axis) for a flat unwrap."""
    G = np.asarray(G, float); R, M, _ = G.shape; I = o.add(G.reshape(-1, 3)).reshape(R, M) if idx is None else idx
    Gc = np.concatenate([G, G[:, :1]], 1) if closed else G; cols = Gc.shape[1] - 1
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
                uv = [(U[i, j] - mu[i], V[i]) for i, j in q] if plane is None else [(np.dot(Gc[i, j], plane[0]), np.dot(Gc[i, j], plane[1])) for i, j in q]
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
    o.face(idx, [(np.dot(q, axes[0]), np.dot(q, axes[1])) for q in p], island(dens), pid)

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

def screw(o, c, n, r, turn, h=0.0056, slot=0.0036, deep=0.0036, seg=14, dens=1.3, pid=None, root=0.003):
    """A screw head with a real slot: two half discs and the floor between them. c lies on what it is screwed into."""
    f = frame_at(c, n, turn); a0 = math.asin(slot / r); pid = pid or P['screw']
    for s in (1, -1):
        a = np.linspace(a0, math.pi - a0, seg // 2 + 1); L = np.stack([r * np.cos(a), r * np.sin(a) * s], 1); plate(o, L, f, [(0, -root), (0.0026, h)], pid, dens)
    e = r * math.cos(a0); q = [f(-e, -slot * 1.6, h - deep), f(e, -slot * 1.6, h - deep), f(e, slot * 1.6, h - deep), f(-e, slot * 1.6, h - deep)]; cap(o, o.add(q), P['slot'], n, dens * 0.8)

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

# ── the barrels ──────────────────────────────────────────────────────────────
def barrel_x(y): return XB0 + (XB1 - XB0) * (np.asarray(y, float) - 0.78) / 1.86
def barrel_r(y): return pchip(*np.array(R_OUT).T, y)

def barrels():
    o = Obj('Barrels')
    for side in (1, -1):
        N = N_BARREL; th = np.arange(N) * 2 * np.pi / N; ym = Y_MUZ[side]; cz, cx = CUT[side]; rough = 0.0008 * np.sin(2 * th + side) + 0.0005 * np.sin(5 * th + 2.1 * side) + 0.0003 * np.sin(9 * th)
        def ring(y, r, near=0.0):
            xc = barrel_x(y) * side; x = xc - side * np.cos(th) * r; z = ZB + np.sin(th) * r; return np.stack([x, np.full(N, y) + near * (cz * (z - ZB) + cx * (x - xc) + rough), z], 1)
        G = [ring(0.7773, barrel_r(0.783) - 0.0045), ring(0.7845, barrel_r(0.79))] + [ring(y, barrel_r(y)) for y in (1.06, 1.45, 1.80)] + [ring(ym - 0.030, barrel_r(ym), 1.0), ring(ym - 0.0040, barrel_r(ym), 1.0), ring(ym - 0.0010, barrel_r(ym) - 0.0014, 1.0)]
        c = [round(q * N / 360) for q in (0, 40, 220, 320, 360)]; nr = len(G) - 1
        I = grid(o, G, P['barrel'], parts=[(c[1], c[2], 1.0), (c[2], c[3], 0.70, 0, 2), (c[2], c[3], 0.12, 2, 4), (c[2], c[3], 0.80, 4, nr), (c[0], c[1], 0.12), (c[3], c[4], 0.12)]); 
        # the breech, open: a shell goes in here
        F = [G[0], ring(0.7773, R_CHAMBER)]; J = np.concatenate([I[:1], o.add(np.array(F[1:]).reshape(-1, 3)).reshape(1, N)]); grid(o, F, P['breech'], idx=J, out=np.array([0, -1., 0]), plane=((1, 0, 0), (0, 0, 1)), dens=1.0)
        B = [F[-1], ring(0.7773 + DEEP, R_CHAMBER - 0.0015)]; K = np.concatenate([J[-1:], o.add(np.array(B[1:]).reshape(-1, 3)).reshape(1, N)]); grid(o, B, P['chamber'], idx=K, inward=True, dens=0.40); cap(o, K[-1], P['chamber'], (0, -1, 0), 0.2)
        # the cut, and the bore behind it
        F = [G[-1], ring(ym, barrel_r(ym) - 0.0044, 1.0), ring(ym, R_BORE, 1.0)]; J = o.add(np.array(F[1:]).reshape(-1, 3)).reshape(2, N); J = np.concatenate([I[-1:], J]); grid(o, F, P['cut'], idx=J, out=np.array([0, 1., 0]), plane=((1, 0, 0), (0, 0, 1)), dens=1.6)
        B = [F[-1], ring(ym - 0.50, R_BORE)]; K = o.add(np.array(B[1:]).reshape(-1, 3)).reshape(1, N); K = np.concatenate([J[-1:], K]); grid(o, B, P['bore'], idx=K, inward=True, dens=0.45); cap(o, K[-1], P['bore'], (0, 1, 0), 0.2)
    # the sunken rib, its end cut off with the barrels. At the breech it stops at the same groove as they do
    ye = 2.5980; G = []
    for y, t in ((0.7787, .5195), (0.7845, .5250), (0.95, .5200), (1.30, .5118), (1.80, .5055), (2.30, .4990), (ye, .4945)):
        w = np.interp(y, [0.78, 2.62], [0.043, 0.031]); lo = t - 0.040; sec = [(-w, lo), (-w, t - 0.004), (-w + 0.004, t), (0, t - 0.0045), (w - 0.004, t), (w, t - 0.004), (w, lo)]; G.append([(x, y + (0.05 * (z - ZB) + 0.03 * x if y == ye else 0), z) for x, z in sec])
    I = grid(o, G, P['rib'], closed=False, out=np.array([0, 0, 1.]), dens=0.92); cap(o, I[-1], P['cut'], (0, 1, 0), 1.5); cap(o, I[0], P['rib'], (0, -1, 0), 0.3)
    sweep(o, [(1.86, 0.3465), (2.25, 0.3450), (2.594, 0.3440)], [0.046, 0.045, 0.044], 0.011, 0.003, P['rib'], dens=0.55, caps=(False, False))
    cap(o, o.add([(-0.05, 2.5945, 0.3332), (0.05, 2.5945, 0.3332), (0.05, 2.5945, 0.356), (-0.05, 2.5945, 0.356)]), P['cut'], (0, 1, 0), 1.2)
    y = 2.5970; cap(o, o.add([(-0.048, y, 0.340), (0.048, y, 0.340), (0.0235, y, 0.385), (0.0235, y, 0.435), (0.048, y, 0.482), (-0.048, y, 0.482), (-0.0235, y, 0.435), (-0.0235, y, 0.385)]), P['cut'], (0, 1, 0), 1.0)      # solder between the tubes
    y = 0.7785; cap(o, o.add([(.036, y, .488), (-.036, y, .488), (-.004, y, .41), (-.036, y, .332), (.036, y, .332), (.004, y, .41)]), P['breech'], (0, -1, 0), 0.8)      # and at the breech, seen when it is broken open
    # the bead
    yb, zb = 2.535, 0.4905; plate(o, circle(0.0135, 10), frame_at((0, yb, zb), (0, 0, 1)), [(0, -0.004), (0, 0.010)], P['bead'], 1.2)
    lat = np.radians([-62, -30, 0, 28, 56]); r = 0.0205; G = [[(r * math.cos(a) * math.cos(b), yb + r * math.cos(a) * math.sin(b), zb + 0.023 + r * math.sin(a)) for b in np.arange(12) * np.pi / 6] for a in lat]
    I = grid(o, G, P['bead'], dens=1.4); cap(o, I[-1], P['bead'], (0, 0, 1), 1.4)
    return o

# ── the fore-end: iron, wood, tip ────────────────────────────────────────────
def knuckle(z): return 0.950 + np.sqrt(np.maximum(0.155**2 - (np.asarray(z, float) - 0.235)**2, 0.02**2))
F_LIP = [(1.04, 49), (1.155, 47), (1.22, 40), (1.32, 32), (1.50, 28.5), (1.70, 28.5), (1.82, 31), (1.89, 38), (1.94, 53), (1.965, 70), (1.975, 82)]     # how far below the barrel's middle the wood ends, degrees
F_LOW = [(1.04, .126), (1.155, .117), (1.32, .109), (1.45, .113), (1.62, .129), (1.76, .149), (1.86, .172), (1.92, .197), (1.955, .226), (1.970, .252), (1.975, .272)]

def fore_ring(y, grow=0.0, half=8):
    ph = math.radians(float(pchip(*np.array(F_LIP).T, y))); low = float(pchip(*np.array(F_LOW).T, y)) - grow; xb, rb = float(barrel_x(y)), float(barrel_r(y))
    lip = rb + 0.0065 + grow; xl = xb + lip * math.cos(ph); zl = ZB - lip * math.sin(ph); t = np.linspace(0, np.pi / 2, 60); n = 2.35
    L = np.stack([xl * np.cos(t) ** (2 / n), zl - (zl - low) * np.sin(t) ** (2 / n)], 1); L = resample(L, half + 1)
    ins = [(xb + (rb - 0.03) * math.cos(ph), ZB - (rb - 0.03) * math.sin(ph)), (xl - 0.0050 * math.cos(ph) - 0.001, zl + 0.0022), (xl - 0.0012, zl - 0.0004)]
    R = np.r_[np.array(ins), L[1:]]; Lf = R[:-1][::-1] * [-1, 1]; return np.r_[R, Lf]

def fore_end(o):
    ys = [1.151, 1.1562, 1.1615, 1.215, 1.29, 1.38, 1.50, 1.63, 1.74, 1.858, 1.8632, 1.8685, 1.905, 1.938, 1.960, 1.9735]; grow = {1.1562: -0.0038, 1.8632: -0.0034}; w = P['fore']; k = P['iron']; pid = []; G = []
    r0 = fore_ring(1.05); yk = knuckle(r0[:, 1]) + 0.0045; G.append([(x * 0.985, y - 0.0042, z + (0.004 if z < 0.2 else 0)) for (x, z), y in zip(r0, yk)]); G.append([(x, y + 0.004, z) for (x, z), y in zip(r0, yk)])
    for y in ys: G.append([(x, y, z) for x, z in fore_ring(y, grow.get(y, 0.0))])
    allys = [1.0, 1.05] + ys
    for a, b in zip(allys, allys[1:]): m = (a + b) / 2; pid.append(k if m < 1.1562 or m > 1.8632 else w)
    n = len(G[0]); I = grid(o, G, pid, parts=[(1, n - 2, 1.0), (0, 1, 0.5), (n - 2, n - 1, 0.5), (n - 1, n, 0.1)]); cap(o, I[0], k, (0, -1, 0), 0.1); cap(o, I[-1], k, (0, 1, 0), 1.0)
    # the push rod in the tip, and the screw below
    plate(o, circle(0.0185, 12), frame_at((0, 1.955, 0.318), (0, 1, 0)), [(0, 0), (0, 0.046), (0.0045, 0.052)], P['guard'], 1.1)
    z = float(pchip(*np.array(F_LOW).T, 1.50)); screw(o, (0, 1.50, z + 0.0024), (0, -0.06, -1), 0.026, 64, seg=12, dens=0.9, h=0.0050, deep=0.0018)

# ── the action ───────────────────────────────────────────────────────────────
def bow(x): return BOW * np.cos(np.pi * np.minimum(np.abs(np.asarray(x, float)), BOW_X) / BOW_X)
def act_a(y): return 0.200 + np.minimum(np.asarray(y, float) - 0.97, 0) * 0.065
def act_low(y): return pchip([0.44, 0.60, 0.82, 0.95, 1.04, 1.12], [0.1150, 0.1045, 0.1035, 0.1100, 0.1230, 0.1400], y)
def act_web(y): return float(np.interp(y, [0.45, 0.56, 0.66, 0.78], [0.44, 0.470, 0.505, 0.5245]))
def act_shape(y):
    a, lo = float(act_a(y)), float(act_low(y)); XF = float(barrel_x(0.78)); oy = Z_TABLE; back = (Y_BREECH - 0.003 - y) / LF; web = act_web(y)
    def f(x, h):
        z = h + oy; d = rbox(x, z, a, lo, Z_BODY, 0.082, 0.075); k = np.sqrt(((np.abs(x) - XF) / RF)**2 + ((z - ZB) / RF)**2 + back**2); d = smin(d, (k - 1) * RF, 0.026)
        return smin(d, rbox(x, z, 0.074, 0.2, web, 0.02, 0.022), 0.024)
    return f

def action(o):
    up, dn = 15, 9                          # columns from the table's level up to the middle, and down to it
    ys = [Y_REAR - 0.0015, Y_REAR + 0.003, 0.525, 0.575, 0.612, 0.640, 0.668, 0.700, 0.735, 0.7705, 0.777]; A, B = [], []; ang = np.radians(np.linspace(0, 90, 361)); plain = lambda y: (lambda x, h: rbox(x, h + Z_TABLE, float(act_a(y)), float(act_low(y)), Z_BODY, 0.082, 0.075))
    down = lambda t: np.stack([t * np.cos(ang), -t * np.sin(ang)], 1); both = lambda L: np.r_[L, L[:-1][::-1] * [-1, 1]]
    for i, y in enumerate(ys):
        f = act_shape(y); t = trace(f, ang); L = resample(np.stack([t * np.cos(ang), t * np.sin(ang)], 1), up); D = down(trace(f, -ang)); last = i == len(ys) - 1
        if last:
            q = resample(down(trace(plain(0.7776), -ang)), dn); m = D[:, 0] > float(act_a(y)) * 0.9; D = np.stack([np.where(q[:, 1] > -0.045, np.maximum(q[:, 0], np.interp(-q[:, 1], -D[m, 1], D[m, 0])), q[:, 0]), q[:, 1]], 1); L = L - np.stack([L[:, 0] / 0.25, np.maximum(L[:, 1], 0) / 0.19], 1) * 0.005 * smooth(L[:, 1], 0.0, 0.03)[:, None]
        else: D = resample(D, dn)
        if i == 0: L = L * 0.982; D = D * 0.982
        A.append(both(L + [0, Z_TABLE])); B.append(both(D + [0, Z_TABLE]))
    at = lambda i, y, r: [(x, y + (float(bow(x)) if i < 2 else 0.0), z) for x, z in r]
    top = [at(i, y, r) for i, (r, y) in enumerate(zip(A, ys))]; I = grid(o, top, P['action'], closed=False, out=None, dens=1.30); low = [at(i, y, r) for i, (r, y) in enumerate(zip(B, ys))]
    # the bar in front, one skin with the belly, its end round about the hinge
    for y in (0.7768, 0.95): low.append([(x, y, z) for x, z in both(resample(down(trace(plain(y), -ang)), dn) + [0, Z_TABLE])])
    D = both(resample(down(trace(plain(1.05), -ang)), dn) + [0, Z_TABLE]); low.append([(x, float(knuckle(z)) - 0.0045, z) for x, z in D]); low.append([(x * 0.978, float(knuckle(z)), z + (0.0035 if z < 0.2 else 0)) for x, z in D])
    low = np.array(low); R, M, _ = low.shape; n = len(ys); J = np.zeros((R, M), int); J[:n, 0] = I[:, 0]; J[:n, -1] = I[:, -1]; J[:n, 1:-1] = o.add(low[:n, 1:-1].reshape(-1, 3)).reshape(n, M - 2); J[n:] = o.add(low[n:].reshape(-1, 3)).reshape(R - n, M)
    grid(o, low, P['action'], closed=False, idx=J, out=None, dens=1.10)
    cap(o, I[-1], P['face'], (0, 1, 0), 0.5); cap(o, list(I[0]) + list(J[0][1:-1][::-1]), P['face'], (0, -1, 0), 0.15); cap(o, J[-1], P['action'], (0, 1, 0), 0.2)
    grid(o, [[low[n, 0], low[n, -1]], [low[n + 1, 0], low[n + 1, -1]], [low[-2, 0], low[-2, -1]], [low[-1, 0], low[-1, -1]]], P['face'], closed=False, out=np.array([0, 0, 1.]), dens=0.35)
    for s in (1, -1):
        screw(o, (s * float(act_a(PIN[0])), *PIN), (s, 0, 0), 0.0375, 52 if s > 0 else -24, h=0.0062, slot=0.0042, deep=0.0046, seg=20, dens=1.45, pid=P['pin'], root=0.008)
        # the little strikers the hammers fall on
        n_ = np.array([s * 0.30, -0.56, 0.77]); c = np.array([s * 0.163, 0.6875, 0.4985]); plate(o, circle(0.0225, 12), frame_at(c, n_), [(0, -0.014), (0, 0.007), (0.004, 0.0115)], P['striker'], 1.2)
        plate(o, circle(0.0095, 8), frame_at(c + n_ / np.linalg.norm(n_) * 0.0115, n_), [(0, -0.002), (0.0018, 0.0085)], P['striker'], 1.2)

def lock_x(y): return float(0.200 + (min(y, 0.97) - 0.97) * 0.065)          # the action's side, and what the plates lie on

def locks(o):
    L = gr.outline(gr.PLATE, 48)
    for s, turn in ((1, 28), (-1, -52)):
        f = lambda y, z, h: (s * (lock_x(y) + (h if h > -.01 or y < .50 else -.012)), y, z)
        plate(o, L, f, [(0, -0.022), (0, 0.0040), (0.0012, 0.0070), (0.0050, 0.0084)], P['plate'], 1.60)
        for ((y, z), r), t in zip(gr.PLATE_SCREWS, (40, -65)): screw(o, (s * (lock_x(y) + 0.0084), y, z), (s, 0.065 * (y < .5), 0), r, t + turn, seg=14, dens=1.5)

# ── strap, top lever, guard, triggers ────────────────────────────────────────
def wood_line(s, side=1, lift=0.0):
    """The wood's top (1) or belly (-1) in the gun's middle plane, lifted off it: (y, z)."""
    return grip_place(s, 0.0, side * (grip_col(3, s) + lift))[1:]
STRAP_S = (0.178, 0.0055)                    # where the strap's screw sits along the grip; how far the strap stands over the wood
LEVER_AT = (0.615, 0.5110)                   # the top lever's pin: y, top of its head
LEVER_TURN = -4.0                            # it has worn past the middle, so it sits a little to one side

def strap(o):
    top = np.array([(.568, .4600), (.532, .4642), (.497, .4668), (.470, .4655)] + [wood_line(s, 1, STRAP_S[1]) for s in (.035, .080, .125, .170, .205, .2215, .2285)])
    t = np.gradient(top, axis=0); t /= np.linalg.norm(t, axis=1)[:, None]; mid = top + np.stack([-t[:, 1], t[:, 0]], 1) * 0.0095
    sweep(o, mid, [.0465, .0465, .0465, .0465, .0460, .0445, .0425, .0400, .0360, .0250, .0115], 0.0095, 0.0032, P['tang'], caps=(False, True), dens=1.35)
    s, lift = STRAP_S; a = math.radians(grip_col(2, s) + 1.0); screw(o, (0, *wood_line(s, 1, lift)), (0, -math.sin(a), math.cos(a)), 0.0205, 37, seg=14, dens=1.5)
    # the top lever: a round head on its pin, a slim neck, a dished leaf for the thumb. It lies close over the strap
    y0, z0 = LEVER_AT; q = [(y0, z0 - .0165), (.586, .4900), (.555, .4842), (.520, .4812), (.490, .4803), (.462, .4778)] + [wood_line(s, 1, .0193) for s in (.045, .068, .090, .112, .131, .1455, .1525)]
    k = spline(q, t='knots'); w = [.036, .029, .0215, .0180, .0172, .0180, .0205, .0262, .0318, .0345, .0325, .0225, .0105]; b = [.0100, .0105, .0105, .0102, .0100, .0100, .0102, .0106, .0110, .0112, .0106, .0088, .0062]; cr_ = [0, .001, .0025, .0030, .0030, .0028, .0015, -.0010, -.0026, -.0030, -.0022, -.0008, 0]; cx = [0, 0, -.001, -.002, -.002, -.001, .001, .003, .005, .006, .006, .0055, .005]
    c, s = math.cos(math.radians(LEVER_TURN)), math.sin(math.radians(LEVER_TURN)); turn = lambda p: (p[0] * c - (p[1] - y0) * s, y0 + p[0] * s + (p[1] - y0) * c, p[2])
    sweep(o, spline(q, t=k), w, b, 0.0038, P['lever'], crown=cr_, after=turn, dens=1.60, cx=cx)
    n = np.array((0, -0.208, 0.978)); at = np.array((0, y0, z0)); plate(o, circle(0.0440, 22), frame_at(at, n), [(0, -0.036), (0, -0.0042), (0.0044, 0)], P['lever'], 1.45); screw(o, at, n, 0.0245, -63, seg=16, dens=1.5, h=0.0062, slot=0.0040, deep=0.0048)

def guard(o):
    g = [(1.040, .1300), (1.018, .1246), (.992, .1186), (.968, .1062), (.946, .0850), (.927, .0480), (.911, .0020), (.878, -.0560), (.818, -.1080), (.735, -.1325), (.640, -.1365), (.550, -.1225), (.477, -.0860), (.429, -.0310), (.401, .0230), (.379, .0590), (.350, .0855)] + [wood_line(s, -1, -.0035) for s in (.262, .325, .385, .435, .475, .4915)]
    k = spline(g, t='knots'); b = by_turn(g, 200, 0.40); b = b[(b >= k[2]) & (b <= k[16])]; t = np.r_[k[:2], b[np.linspace(0, len(b) - 1, 20).round().astype(int)], k[17:]]
    w = np.interp(t, k, [.006, .020, .028, .030, .031, .032, .034, .040, .046, .048, .048, .046, .042, .037, .034, .032, .031, .030, .029, .028, .026, .023, .017, .009][:len(g)]); sweep(o, spline(g, t=t), w, 0.0095, 0.0036, P['guard'], start=2, dens=0.9)
    s = 0.440; a = math.radians(grip_col(2, s) + 2.0); screw(o, (0, *wood_line(s, -1, 0.0060)), (0, math.sin(a), -math.cos(a)), 0.0175, 20, seg=12, dens=0.9, h=0.0045, deep=0.0026, slot=.0034)

def triggers():
    o = Obj('TriggerParts')
    q = np.array([(0.712, 0.128), (0.713, 0.075), (0.721, 0.026), (0.739, -0.018), (0.766, -0.052), (0.792, -0.071), (0.805, -0.0765)]); k = spline(q, t='knots'); t = np.r_[np.linspace(0, k[-2], 8), 1]
    w = np.interp(t, k, [.0150, .0155, .0175, .0210, .0235, .0205, .012]); b = np.interp(t, k, [.0175, .0165, .0145, .0125, .0108, .0085, .005])
    for dx, dy, dz in ((0.0205, 0.0, 0.0), (-0.0205, -0.157, 0.004)): sweep(o, spline(q, t=t) + [dy, dz], w, b, 0.0042, P['trigger'], cx=dx, dens=1.1, caps=(False, True), start=2)
    return o

# ── the hammers ──────────────────────────────────────────────────────────────
def hammer(side):
    """A flat, filed thing with an S in it: two cheeks, and a rim round them that stands out a little in the middle. It leans in from its screw to the nipple."""
    o = Obj('HammerR' if side > 0 else 'HammerL'); H = gr.outline(gr.HAMMER, 44); K = len(H); m = inward_normals(H)
    place = lambda Q, k, c: np.stack([side * (gr.HX(Q[:, 1]) + k * (gr.hammer_t(Q) - c)), Q[:, 0], Q[:, 1]], 1); mid = H - m * gr.crown(H)[:, None]; mid = np.stack([side * gr.HX(H[:, 1]), mid[:, 0], mid[:, 1]], 1)
    I = grid(o, [place(H, -1, .0060), mid, place(H, 1, .0085)], P['hammer'], parts=[(a, b, 1.45) for a, b in ((0, 12), (12, 23), (23, 34), (34, K))])
    w = (1 - .5 * (1 - gr.sstep(.405, .440, H[:, 0])))[:, None]                 # toward the tip of the spur the bevel gets narrower: there it would fold over itself
    relief(o, H, [place(H, 1, .0085), place(H + m * .0026, 1, .0026), place(H + m * .0085 * w, 1, 0)], (0, .0026, .0085 * w), P['hammer'], (side, 0, 0), 1.45, I[2]); relief(o, H, [place(H, -1, .0060), place(H + m * .0060 * w, -1, 0)], (0, .0060 * w), P['hammer'], (-side, 0, 0), 0.85, I[0])
    x = float(gr.HX(HUB[1])) + .0180; plate(o, circle(.0425, 20), frame_at((side * x, *HUB), (side, 0, 0)), [(0, -.003), (0, .0035), (.0030, .0062)], P['hammer'], 1.4); screw(o, (side * (x + .0062), *HUB), (side, 0, 0), .0285, 17 if side > 0 else -33, seg=16, dens=1.5, slot=.0040)
    return o

# ── the wood ─────────────────────────────────────────────────────────────────
_S = np.linspace(0, 1.32, 265)
def _spine():
    a = np.radians(pchip(GRIP[:, 0], GRIP[:, 1], _S)); d = np.stack([-np.cos(a), -np.sin(a)], 1); return np.r_[[GRIP_START], np.asarray(GRIP_START) + np.cumsum((d[1:] + d[:-1]) / 2 * (_S[1] - _S[0]), 0)]
SPINE = _spine()
def grip_col(c, s): return float(pchip(GRIP[:, 0], GRIP[:, c], s))
def grip_place(s, x, h):
    """From along, across, up (the wood laid out straight) to where it is."""
    a = math.radians(grip_col(2, s)); c = np.array([np.interp(s, _S, SPINE[:, i]) for i in (0, 1)]); x = np.asarray(x, float); h = np.asarray(h, float); return np.stack([x, c[0] - h * math.sin(a), c[1] + h * math.cos(a)], -1)
def grip_line(s, grow=0.0, n=30, dense=False):
    """The outline of the wood at s, from below (h < 0) round by the right side: n points (x, h)."""
    hh, w, m = (grip_col(c, s) for c in (3, 4, 5))
    def f(x, h):
        e = 1 + 0.055 * np.clip(h / hh, -1, 1); return (1 - m) * rbox(x, h, w, -hh, hh, 0.080, 0.075) + m * oval(x / e, h, w, hh) - grow
    a = np.radians(np.linspace(-90, 90, 361)); t = trace(f, a); L = np.stack([t * np.cos(a), t * np.sin(a)], 1)
    if dense: return L
    L = resample(L, n // 2 + 1); L[0, 0] = L[-1, 0] = 0; return np.r_[L, L[1:-1][::-1] * [-1, 1]]
def cut_shift(x, h): return 0.075 * h - 0.05 * x + 0.0016 * np.sin(31 * x + 40 * h)

def grip(o):
    ss = [0.0, 0.0045, 0.05, 0.10, 0.155, 0.21, 0.265, 0.32, 0.375, 0.43, 0.485, 0.54, 0.60, TAPE_LO, TAPE_HI, 0.95, 1.05, 1.18]; G = []; i0, i1 = ss.index(TAPE_LO), ss.index(TAPE_HI)
    for s in ss: L = grip_line(s, -0.0040 if s == 0 else 0.0); q = grip_place(s, L[:, 0], L[:, 1]); q[:, 1] += bow(L[:, 0]) * (1 - float(smooth(s, 0, 0.115))) + (0.0023 if s == 0 else 0); G.append(q)
    s = GRIP_LEN; a = math.radians(grip_col(1, s)); d = np.array([0, -math.cos(a), -math.sin(a)])
    for back, ins in ((0.0125, 0.0), (0.0045, 0.0028), (0.0, 0.0100)): L = grip_line(s, -ins); G.append(grip_place(s, L[:, 0], L[:, 1]) + d * (cut_shift(L[:, 0], L[:, 1]) - back)[:, None])
    n = len(G[0]); nr = len(G) - 1; I = grid(o, G, P['grip'], parts=[(0, n, 1.0, 0, i0), (0, n, 0.12, i0, i1), (0, n, 1.0, i1, nr)]); cap(o, I[0], P['face'], (0, 1, 0), 0.1); cap(o, I[-1], P['end'], d, 0.95)

def tape(o):
    """One strip of cloth tape wound two and a bit times round, over its own edge, its end torn off at a slant and coming loose on the right."""
    per = 20; n = int(TAPE_TURNS * per); end = 2.0; rings = []; at = lambda i, a, b, c, d: a * math.sin(i * 7.2 / per * b + c) + a * 0.45 * math.sin(i * 7.2 / per * b * 3.1 + d)
    def spot(s, th, lift):
        L = grip_line(s, lift, dense=True); a = np.arctan2(L[:, 1], L[:, 0]); t = (th + math.pi) % (2 * math.pi) - math.pi; m = 1
        if abs(t) > math.pi / 2: t = math.copysign(math.pi, t) - t; m = -1
        return grip_place(s, np.interp(t, a, L[:, 0]) * m, np.interp(t, a, L[:, 1]))
    for i in range(n + 1):
        th = math.radians(end + (n - i) * 360 / per); turn = i / per; mid = TAPE_S + TAPE_STEP * turn; left = n - i; lift = {0: 0.0350, 1: 0.0220, 2: 0.0110, 3: 0.0040}.get(left, 0.0); slant = {0: -0.15, 1: -0.08, 2: -0.03}.get(left, 0.0); ring = []
        for c, h in ((-1, 0.000), (-1, 1), (-0.12, 1), (0.12, 0.5), (1, 0.5), (1, -0.6)):
            g = 0.0050 + 0.0066 * ((1.0 if (turn >= 1 and c < 0) else 0.5) - 0.5) * 2 * (1 if c < 0 else 0) if h > 0 else (0.0046 if (turn >= 1 and c < 0) else -0.002); wave = at(i, .0046, 2.3, .6, 1.) if c == -1 else at(i, .0042, 2.0, 3.4, 5.) if c == 1 else 0
            s = min(max(mid + c * TAPE_W + 0.004 * math.sin(th * 2 + turn) + wave + 0.10 * lift * c, 0.02), 1.2); ring.append(spot(s, th + slant * c, g + lift * (1.0 if h > 0 else 0.92) * (1 + 0.35 * c)))
        rings.append(ring)
    rings = np.array(rings); I = grid(o, rings, P['tape'], closed=False, dens=0.90, out=None); o.tape0 = (I[0], rings[0].mean(0) - rings[1].mean(0))
    k = 5; B = rings[-k:][:, [0, 5]]; c = grip_place(TAPE_S + TAPE_STEP * TAPE_TURNS, 0, 0); grid(o, B, P['tape'], closed=False, idx=I[-k:][:, [0, 5]], out=c - B.mean((0, 1)), dens=0.7); cap(o, I[-1], P['tape'], rings[-1].mean(0) - rings[-2].mean(0), 0.8)
    # a few threads where it was torn
    e0, e1 = rings[-1][1], rings[-1][4]; f = rings[-1][1:5].mean(0) - rings[-2][1:5].mean(0); f /= np.linalg.norm(f); across = (e1 - e0) / np.linalg.norm(e1 - e0); up = np.cross(across, f)
    for u, L, bend, w in ((0.12, .016, .30, .0014), (0.33, .009, -.3, .0013), (0.58, .021, .25, .0014), (0.90, .012, -.2, .0013)):
        a = e0 + (e1 - e0) * u - f * .004 - up * .001; p1 = a + f * L * .55 + across * L * bend * .5; p2 = a + f * L - across * L * bend - np.array([0, 0, .25 * L]); q = np.array([[a - across * w, a + across * w, a + up * w], [p1 - across * w, p1 + across * w, p1 + up * w], [p2 - across * w * .4, p2 + across * w * .4, p2 + up * w * .4]]); grid(o, q, P['tape'], dens=0.5)

# ── all of it ────────────────────────────────────────────────────────────────
def like(o, idx, src, look):
    """A face that closes a hole, painted like another one."""
    p = np.array([o.v[i] for i in idx]); idx = list(idx) if np.dot(normal_of(p), look) > 0 else list(idx)[::-1]; n = len(o.uv[src]); o.face(idx, [o.uv[src][k * n // len(idx)] for k in range(len(idx))], o.isl[src], o.pid[src])

def build():
    Obj.all.clear(); ISL.clear(); b = barrels(); fore_end(b); g = Obj('Gun'); action(g); locks(g); strap(g); guard(g); grip(g); tape(g); triggers(); hammer(1); hammer(-1)
    like(g, g.tape0[0], [k for k, p in enumerate(g.pid) if p == P['tape'] and len(g.f[k]) == 6][-1], g.tape0[1]); return Obj.all

def triangles(v, f):
    from mathutils import Vector, geometry
    if len(f) == 3: return [tuple(f)]
    if len(f) == 4: return [(f[0], f[1], f[2]), (f[0], f[2], f[3])]
    p = np.array([v[i] for i in f]); n = normal_of(p); a = np.argmax(np.abs(n)); q = np.delete(p, a, 1); return [tuple(f[i] for i in t) for t in geometry.tessellate_polygon([[Vector((*r, 0)) for r in q]])]

def cull(seed=3):
    """Leaves out every face that no ray from outside can reach, seen for each mesh alone. In the gun's own space; islands shrink with it."""
    from mathutils import Vector
    from mathutils.bvhtree import BVHTree
    i = np.arange(170) + .5; ph = np.arccos(1 - 2 * i / 170); a = i * 2.399963; D = np.stack([np.sin(ph) * np.cos(a), np.sin(ph) * np.sin(a), np.cos(ph)], 1); said = []
    for o in Obj.all.values():
        V = np.array(o.v); T = [t for f in o.f for t in triangles(o.v, f)]; tree = BVHTree.FromPolygons([Vector(q) for q in V], T, all_triangles=True); keep = []
        for f in o.f:
            seen = False
            for t in triangles(o.v, f):                                     # places on the triangles themselves: a bent four-cornered face lies between two ways of folding it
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
        for i in [i for i, k in enumerate(keep) if not k]:
            tt = triangles(o.v, o.f[i]); nn = normal_of(V[o.f[i]])
            for _ in range(70):
                p = V[list(tt[rng.integers(len(tt))])]; n = np.cross(p[1] - p[0], p[2] - p[0]); L = np.linalg.norm(n)
                if L < 1e-10: continue
                n = n / L; n = n if n @ nn > 0 else -n; w = rng.dirichlet((.6, .6, .6)); at = Vector(w @ p + n * 2e-4); d = rng.normal(size=(26, 3)); d /= np.linalg.norm(d, axis=1)[:, None]; d *= np.sign(d @ n)[:, None]
                if any(tree.ray_cast(at, Vector(r))[0] is None for r in d): keep[i] = True; break
        gone = sum(len(f) - 2 for f, k in zip(o.f, keep) if not k); said.append(f'{o.name} {gone}')
        for k in ('f', 'uv', 'pid', 'isl'): setattr(o, k, [q for q, s in zip(getattr(o, k), keep) if s])
        used = sorted({i for f in o.f for i in f}); at = {j: i for i, j in enumerate(used)}; o.v = [o.v[j] for j in used]; o.f = [[at[i] for i in f] for f in o.f]
    print('never seen, left out (triangles):', ', '.join(said), flush=True)

def pack(size=1024, apart=8, tries=240, cell=2):
    """All islands into one square by their true shapes, small ones into the hollows of large ones: the largest scale at which every one finds a place. Texels a stud comes back.
    apart: texels between two islands."""
    import ctypes
    from fast import C
    ptr = lambda a: a.ctypes.data_as(ctypes.c_void_p); tris = {}; at_ = {}
    for o in Obj.all.values():
        o.met = [list(q) for q in o.uv]
        for f, uv, k in zip(o.f, o.uv, o.isl):
            u = np.array(uv) * ISL[k]; at_.setdefault(k, []).append(u); idx = {j: i for i, j in enumerate(f)}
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
    key = hashlib.md5(repr([(k, dim[k].round(5).tolist(), round(area[k], 6)) for k in keys]).encode() + b'shape %d %d %d' % (size, apart, cell)).hexdigest()[:10]; path = os.path.join(HERE, 'work', f'pack_{key}.json')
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
    for o in Obj.all.values():
        for i, (uv, k) in enumerate(zip(o.uv, o.isl)): x, y, r = at[k]; u = turned(np.array(uv) * ISL[k] - low[k], dim[k], r) * S; o.uv[i] = [((a + x + off) / size, (b + y + off) / size) for a, b in u]
    print(f'unwrap: {len(keys)} islands, {S:.0f} texels a stud, {sum(area.values()) * S * S / size**2:.0%} of the square is gun', flush=True); return S

def count():
    names = {v: k for k, v in P.items()}; all_ = {}; per = {}
    for o in Obj.all.values():
        for f, p in zip(o.f, o.pid): all_[names[p]] = all_.get(names[p], 0) + len(f) - 2; per[o.name] = per.get(o.name, 0) + len(f) - 2
    print('triangles', sum(per.values()), per, dict(sorted(all_.items(), key=lambda q: -q[1])), flush=True); return sum(per.values())

def true_normals(me):
    """The action's skin is a formula, so its shading is taken from that and not from the flat faces: no dents where the fences run into the body."""
    n = len(me.loops); N = np.empty(n * 3, np.float32); me.corner_normals.foreach_get('vector', N); N = N.reshape(-1, 3); vi = np.empty(n, np.int32); me.loops.foreach_get('vertex_index', vi); co = np.empty(len(me.vertices) * 3, np.float32); me.vertices.foreach_get('co', co); co = co.reshape(-1, 3).astype(float)
    pid = np.empty(len(me.polygons), np.int32); me.attributes['pid'].data.foreach_get('value', pid); tot = np.empty(len(me.polygons), np.int32); me.polygons.foreach_get('loop_total', tot); lp = np.repeat(pid, tot); y = co[vi, 1]; ok = np.flatnonzero((lp == P['action']) & (y > .5249) & (y < .7706)); F = lambda x, y_, z: float(act_shape(y_)(np.array(x), np.array(z - Z_TABLE))); memo = {}; e = 4e-4
    for i in ok:
        v = vi[i]
        if v not in memo: x, yy, z = co[v]; g = np.array([F(x + e, yy, z) - F(x - e, yy, z), F(x, yy + e, z) - F(x, yy - e, z), F(x, yy, z + e) - F(x, yy, z - e)]); memo[v] = g / max(np.linalg.norm(g), 1e-12)
        if memo[v] @ N[i] > .75: N[i] = memo[v]
    me.normals_split_custom_set(N.tolist()); me.update()

def to_blender(smooth_deg=50):
    objs = []
    for o in Obj.all.values():
        me = bpy.data.meshes.new(o.name); me.from_pydata(o.v, [], o.f); uv = me.uv_layers.new(name='UVMap'); uv.data.foreach_set('uv', np.array([c for f in o.uv for c in f], np.float32).ravel())
        a = me.attributes.new('met', 'FLOAT2', 'CORNER'); a.data.foreach_set('vector', np.array([c for f in o.met for c in f], np.float32).ravel())
        a = me.attributes.new('pid', 'INT', 'FACE'); a.data.foreach_set('value', np.array(o.pid, np.int32)); ob = bpy.data.objects.new(o.name, me); bpy.context.scene.collection.objects.link(ob); objs.append(ob)
        import bmesh
        bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.triangulate(bm, faces=bm.faces, quad_method='BEAUTY', ngon_method='BEAUTY'); bm.to_mesh(me); bm.free()
        me.shade_smooth(); me.set_sharp_from_angle(angle=math.radians(smooth_deg)); m = ob.modifiers.new('wn', 'WEIGHTED_NORMAL'); m.keep_sharp = True; m.weight = 60
        for q in bpy.context.view_layer.objects: q.select_set(False)
        bpy.context.view_layer.objects.active = ob; ob.select_set(True); bpy.ops.object.modifier_apply(modifier='wn')
        if o.name == 'Gun': true_normals(me)
    return objs

CLAY = {1: ((.10, .11, .14), 1, .33), 2: ((.08, .085, .10), 1, .5), 3: ((.55, .54, .52), 1, .4), 4: ((.02, .02, .02), 1, .5), 5: ((.80, .52, .20), 1, .25), 6: ((.19, .085, .035), 0, .42), 7: ((.19, .085, .035), 0, .42), 8: ((.40, .26, .14), 0, .8), 9: ((.34, .32, .30), 1, .36),
        10: ((.42, .39, .34), 1, .33), 11: ((.13, .135, .15), 1, .34), 12: ((.30, .30, .31), 1, .3), 13: ((.12, .125, .15), 1, .33), 14: ((.45, .44, .42), 1, .3), 15: ((.085, .08, .07), 0, .9), 16: ((.16, .165, .18), 1, .38), 17: ((.4, .38, .35), 1, .3), 18: ((.11, .115, .14), 1, .35), 19: ((.33, .32, .30), 1, .35), 20: ((.05, .05, .05), 1, .6), 21: ((.42, .41, .4), 1, .3), 22: ((.3, .3, .3), 1, .4), 23: ((.02, .02, .02), 1, .6)}
def clay(objs):
    m = bpy.data.materials.new('Clay'); m.use_nodes = True; n, l = m.node_tree.nodes, m.node_tree.links; b = n['Principled BSDF']
    a = n.new('ShaderNodeAttribute'); a.attribute_name = 'col'; l.new(a.outputs['Color'], b.inputs['Base Color']); a = n.new('ShaderNodeAttribute'); a.attribute_name = 'mr'; s = n.new('ShaderNodeSeparateXYZ'); l.new(a.outputs['Vector'], s.inputs[0]); l.new(s.outputs[0], b.inputs['Metallic']); l.new(s.outputs[1], b.inputs['Roughness'])
    e = n.new('ShaderNodeBevel'); e.samples = 4; e.inputs['Radius'].default_value = 0.004; l.new(e.outputs[0], b.inputs['Normal'])
    for o in objs:
        me = o.data; pid = np.zeros(len(me.polygons), np.int32); me.attributes['pid'].data.foreach_get('value', pid); c = me.attributes.new('col', 'FLOAT_COLOR', 'FACE'); c.data.foreach_set('color', np.array([CLAY[p][0] + (1,) for p in pid], np.float32).ravel())
        c = me.attributes.new('mr', 'FLOAT_VECTOR', 'FACE'); c.data.foreach_set('vector', np.array([(CLAY[p][1], CLAY[p][2], 0) for p in pid], np.float32).ravel()); me.materials.clear(); me.materials.append(m)

# my own cameras, beside the studio's
st.CAMS.update({'under': ((2.7, 0.15, -1.02), (0.0, 0.80, 0.16), 58), 'under2': ((1.5, 1.75, -1.02), (0.0, 0.72, 0.10), 62), 'lockR': ((3.4, .62, .45), (0, .62, .27), 105), 'lockL': ((-3.4, .62, .45), (0, .62, .27), 105), 'hamfp': ((-.42, -.62, 1.02), (.0, .72, .44), 60), 'topc': ((0, .10, 2.6), (0, .60, .45), 80),
                'butt': ((1.05, -1.75, -0.95), (0, -.32, -.38), 70), 'front': ((.45, 4.6, .95), (0, 2.45, .40), 95), 'open': ((-1.6, -.4, 1.9), (0, .9, .4), 70)})

def shots(out, cams, size, samples):
    """A camera's name, or name@x0,y0,x1,y1 for a piece of its picture (parts of the whole, from the lower left)."""
    r = bpy.context.scene.render
    for c in cams:
        n, _, b = c.partition('@'); r.use_border = r.use_crop_to_border = bool(b)
        if b: r.border_min_x, r.border_min_y, r.border_max_x, r.border_max_y = (float(q) for q in b.split(':'))
        st.shoot(out, [n], size, samples)
    r.use_border = r.use_crop_to_border = False

if __name__ == '__main__':
    cams, size, smp, name = (sys.argv[2:] + ['hero', '960x540', '24', 'clay'][len(sys.argv) - 2:])[:4]; t = time.time(); st.reset(2); build(); count(); cull(); count(); print('shape %.1f s' % (time.time() - t), flush=True); pack(tries=20); objs = to_blender(); st.report(); clay(objs)
    shots(os.path.join(HERE, 'work', name), cams.split(','), tuple(int(q) for q in size.split('x')), int(smp))
