"""gun.py: the shape of the Lamplighter: an old lamplighter's brass pole cut down to a gun, with a street lantern hanging on its end. A prop for a video game: the outside only.

Studs, 5.9 to a meter. Muzzle +Y, top +Z, right side +X, (0, 0, 0) = the middle of the closed hand.
Body (stock, block, gauge, plate, forearm with its cord, tag) · Barrel (pole, goose neck, hook, jet) · Lantern (roof, frame, burner, mouth; hangs on its ring and swings there) · Glass (four panes)
· Flame (the drop of fire, round its own foot: a drop and a brighter heart in it) · Mag (the copper bottle) · Valve (the wheel on top) · Trigger.
The picture the owner chose was measured in a frame of its own: Q() and Y(), Z() bring its numbers to the hand's."""
import sys, os, math
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, os.path.join(HERE, '..', '..', 'kit'))
import numpy as np, shape as sh
NAME, CLASS = 'Lamplighter', 'Launcher'
UP, DOWN, BACK, FRONT, RIGHT, LEFT = (0, 0, 1), (0, 0, -1), (0, -1, 0), (0, 1, 0), (1, 0, 0), (-1, 0, 0)
A3 = lambda *q: np.array(q, float)

# ── the numbers everything hangs on ──────────────────────────────────────────
K = 1.1
Y, Z = lambda y: (y + .19) * K, lambda z: (z + .16) * K
def Q(*P): return [(Y(a), Z(b)) for a, b in P]
AXIS = Z(.22)                                        # the middle of the pole
W = .104                                             # the block, half as wide
GAUGE = (Y(.400), Z(.225))                           # the middle of its gauge
VALVE = (0, Y(.400), Z(.442))
MOUTHZ = AXIS
# the lantern: its middle, the floor and the top of its glass, half as wide there
CY, ZB, ZT, WB, WT = Y(2.37), Z(-.05), Z(.52), .170 * K, .245 * K
SLOPE = (WT - WB) / (ZT - ZB); TILT = math.atan(SLOPE); LONG = (ZT - ZB) / math.cos(TILT)
half = lambda z: WB + SLOPE * (z - ZB)               # half as wide as it is at a height
HOOK = Z(.22 + .590); ROD = .0185; EYE = (.050, .0115)      # where the neck's end lies in the ring; how thick it is there; the ring
PIVOT = (0, CY, HOOK + ROD)
FOOT = (0, CY, ZB + .118)                            # the flame's foot
BOTTLE = A3(0, Y(.36), Z(.09)); LEAN = A3(0, .16, -1) / math.hypot(.16, 1)

# ── small tools ──────────────────────────────────────────────────────────────
HEADS = []
def plug(o, c, n, r, h=.006, pid='screw', seg=8, root=.003, dens=1.4):
    """A screw's head; its slot is painted."""
    HEADS.append((tuple(np.array(c, float) + np.array(n, float) / np.linalg.norm(n) * h), tuple(n), r)); sh.turned(o, [(-root, r), (h, r * .90)], pid, c, n, seg, caps=(False, True), dens=dens)
def hoop(o, prof, pid, at, axis, seg, dens=1.0, turn=0.0, split=1, up=UP):
    """A ring of any section: prof is a closed line of (along the axis, radius)."""
    f = sh.look_frame(at, axis, up); a = np.arange(seg) * 2 * np.pi / seg - np.pi / 2 + math.radians(turn); G = [[f(-r * u, r * v, h) for u, v in zip(np.cos(a), np.sin(a))] for h, r in prof]; I = o.add(np.array(G).reshape(-1, 3)).reshape(len(prof), seg); q = np.linspace(0, seg, split + 1).round().astype(int)
    pid = pid if isinstance(pid, str) else list(pid); return sh.grid(o, G + G[:1], pid, idx=np.r_[I, I[:1]], parts=[(i, j, dens) for i, j in zip(q, q[1:])])
def smooth_line(pts, n): return sh.resample(sh.spline(pts, 40 * len(pts)), n)
def flat_inside(poly, step, keep=.55):
    P = np.asarray(poly, float); lo, hi = P.min(0), P.max(0); gy, gz = np.meshgrid(np.arange(lo[0] + step / 2, hi[0], step), np.arange(lo[1] + step / 2, hi[1], step)); gy[1::2] += step / 2; q = np.stack([gy.ravel(), gz.ravel()], 1); a, b = P, np.roll(P, -1, 0); inside = np.zeros(len(q), bool)
    for (y0, z0), (y1, z1) in zip(a, b):
        if y0 == y1 and z0 == z1: continue
        c = (z0 > q[:, 1]) != (z1 > q[:, 1]); t = np.divide(q[:, 1] - z0, z1 - z0, out=np.zeros(len(q)), where=c); inside ^= c & (q[:, 0] < y0 + t * (y1 - y0))
    d = b - a; L2 = np.maximum((d ** 2).sum(1), 1e-12); t = np.clip(((q[:, None] - a[None]) * d[None]).sum(2) / L2, 0, 1); near = np.min(np.linalg.norm(q[:, None] - a[None] - t[..., None] * d[None], axis=2), 1); return q[inside & (near > keep * step)]
def pillow(o, L, wide, soft, pid, step=.07, n=4, dens=1.0, longest=.9):
    """A solid blown up from its outline L [(y, z)] as one sees it from the side: wide(y, z) half its width there, soft: how round its rim is. (The Crossbow's.)"""
    from mathutils import Vector, geometry
    L = np.asarray(L, float); K_ = len(L); m = sh.inward_normals(L); soft = np.broadcast_to(np.asarray(soft, float), (K_,)); W_ = lambda P: np.asarray(wide(P[:, 0], P[:, 1]), float); fi = np.linspace(0, np.pi / 2, n + 1); hf = []
    for f in fi: P = L + m * (soft * (1 - math.cos(f)))[:, None]; w = W_(P); r = np.minimum(soft, w - .003); hf.append((np.maximum(w - r * (1 - math.sin(f)), .0015), P))
    G = np.array([np.c_[-w, P] for w, P in hf[::-1]] + [np.c_[w, P] for w, P in hf]); R = len(G); I = o.add(G.reshape(-1, 3)).reshape(R, K_); ln = np.linalg.norm(np.roll(L, -1, 0) - L, axis=1); cuts = [0]; run = 0.0
    for i in range(1, K_):
        run += ln[i - 1]
        if run + ln[i] > longest: cuts.append(i); run = 0.0
    cuts.append(K_); k = max(1, n // 2); sh.grid(o, G[n - k:n + 2 + k], pid, idx=I[n - k:n + 2 + k], parts=[(a, b, dens) for a, b in zip(cuts, cuts[1:])]); q = flat_inside(hf[-1][1], step); P = np.r_[hf[-1][1], q]; res = geometry.delaunay_2d_cdt([Vector(p) for p in P], [], [list(range(K_))], 1, 1e-6); V, F = np.array([tuple(v) for v in res[0]]), res[2]; orig = res[3]
    for s, ring, order in ((1, I[-1], range(R - 1 - (n - k), R - 1)), (-1, I[0], range(0, n - k))):
        isl = sh.island(dens); w = W_(V); ids = []
        for i, (v, og) in enumerate(zip(V, orig)): j = [c for c in og if c < K_]; ids.append(int(ring[j[0]]) if j else int(o.add([(s * w[i], v[0], v[1])])[0]))
        def put(ix):
            if len(set(ix)) < 3: return
            p = np.array([o.v[i] for i in ix]); ix = ix[::-1] if sh.normal_of(p)[0] * s < 0 else ix; o.face(ix, [(s * o.v[i][1], o.v[i][2]) for i in ix], isl, pid)
        for t in F: put([ids[i] for i in t])
        for r in order:
            for j in range(K_): j2 = (j + 1) % K_; put([int(I[r, j]), int(I[r, j2]), int(I[r + 1, j2]), int(I[r + 1, j])])
    return I
def pillow_skin(L, wide, soft):
    """The same solid as a formula, for sh.shading()."""
    L = np.asarray(L, float); A_, B_ = L, np.roll(L, -1, 0); D = B_ - A_; L2 = np.maximum((D ** 2).sum(1), 1e-12); soft = np.broadcast_to(np.asarray(soft, float), (len(L),)); S2 = np.roll(soft, -1)
    def f(X, Y_, Z_):
        X, Y_, Z_ = (np.asarray(q, float) for q in (X, Y_, Z_)); out = np.empty(len(X))
        for i in range(0, len(X), 4000):
            p = np.stack([Y_[i:i + 4000], Z_[i:i + 4000]], 1); t = np.clip(((p[:, None] - A_) * D).sum(2) / L2, 0, 1); d = np.linalg.norm(p[:, None] - A_ - t[..., None] * D, axis=2); j = d.argmin(1); k = np.arange(len(p)); u = t[k, j]; r = soft[j] * (1 - u) + S2[j] * u; w = np.asarray(wide(p[:, 0], p[:, 1]), float); r = np.minimum(r, w - .003); q = np.clip(1 - d[k, j] / r, 0, .985); out[i:i + 4000] = np.abs(X[i:i + 4000]) - (w - r * (1 - np.sqrt(1 - q * q)))
        return out
    return f

def rod_skin(*rods):
    """Round irons as a formula, for sh.shading(): (points of the line, how thick at each)."""
    A_, B_, ra, rb = [], [], [], []
    for P, r in rods: P = np.asarray(P, float); r = np.broadcast_to(np.asarray(r, float), (len(P),)); A_.append(P[:-1]); B_.append(P[1:]); ra.append(r[:-1]); rb.append(r[1:])
    A_, B_, ra, rb = np.concatenate(A_), np.concatenate(B_), np.concatenate(ra), np.concatenate(rb); D = B_ - A_; L2 = np.maximum((D ** 2).sum(1), 1e-14)
    def f(*X):
        p = np.stack([np.asarray(q, float) for q in X], 1); out = np.empty(len(p))
        for i in range(0, len(p), 2000): q = p[i:i + 2000]; t = np.clip(((q[:, None] - A_) * D).sum(2) / L2, 0, 1); d = np.linalg.norm(q[:, None] - A_ - t[..., None] * D, axis=2) - (ra + (rb - ra) * t); out[i:i + 2000] = d.min(1)
        return out
    return f
def rod(o, P, rad, t, pid, sides, **kw):
    """A round iron along a spline in the middle plane, with points at the parts t of its way. Gives back its fine line for rod_skin()."""
    P = np.asarray(P, float); rr = lambda u: np.interp(u, *rad); q = sh.spline(P, t=t); sh.tube(o, [A3(0, a, b) for a, b in q], rr(t), pid, sides, up=RIGHT, **kw); u = np.linspace(0, 1, 160); f = sh.spline(P, t=u); return np.c_[np.zeros(160), f], rr(u)

# ── the stock ────────────────────────────────────────────────────────────────
def _outline():
    top = smooth_line(Q((-1.165, .238), (-.86, .272), (-.60, .296), (-.44, .292), (-.30, .276), (-.12, .300)), 11); front = Q((.10, .300), (.10, .105))
    under = Q((-.015, .100)); grip = smooth_line(Q((-.035, .055), (-.050, -.060), (-.075, -.190), (-.105, -.320)), 5); foot = [tuple(q) for q in sh.rounded(Q((-.105, -.320), (-.120, -.392), (-.225, -.425), (-.345, -.375), (-.300, -.230)), (0, .042, .05, .055, 0), 3)[1:-1]]
    back = smooth_line(Q((-.300, -.240), (-.278, -.130), (-.300, -.045), (-.370, .008), (-.460, .004)), 7); belly = smooth_line(Q((-.460, .004), (-.62, -.040), (-.84, -.120), (-1.04, -.186), (-1.165, -.200)), 7)[1:]
    return np.array([tuple(q) for q in top] + front + under + [tuple(q) for q in grip] + foot + [tuple(q) for q in back] + [tuple(q) for q in belly])
OUT = _outline()
g_ = lambda y, z, c, r: np.exp(-(((y - c[0]) / r[0]) ** 2 + ((z - c[1]) / r[1]) ** 2))
def wide(y, z):
    """Half as wide as the wood is at this place of its side."""
    w = sh.pchip([-1.2, -.80, -.50, -.25, -.06, .10, .30], [.0905, .0890, .0830, .0760, .0790, .0860, .0880], y); return w + .0090 * g_(y, z, (0, -.02), (.16, .14)) - .0110 * sh.smooth(-z, .13, .28) * (1 - sh.smooth(-y, .22, .4))
def softness():
    s = []
    for y, z in OUT: hi = z > np.interp(y, [-1.2, -.3, .3], [.15, .32, .36]); s.append(np.interp(y, [-1.1, -.95, -.2, 0], [.030, .050, .045, .020]) if hi else np.interp(y, [-1.1, -.95, -.35, -.2, .10, .20], [.030, .060, .055, .052, .050, .018]))
    return np.array(s)
def stock(b):
    soft = softness(); pillow(b, OUT, wide, soft, 'stock', step=.150, n=3, dens=1.12, longest=1.3); sh.shading('stock', pillow_skin(OUT, wide, soft))
    P = sh.rounded(Q((-1.146, .240), (-1.206, .246), (-1.232, .215), (-1.236, .020), (-1.222, -.150), (-1.192, -.206), (-1.130, -.214), (-1.126, -.190), (-1.146, -.185), (-1.150, -.02)), (.004, .012, .02, .3, .06, .02, .006, .003, .03, .2), 1)
    sh.prism(b, P, sh.through('x'), sh.soft_edge(-.0935, .0935, .012, seg=2), 'butt', dens=.9)
    for z in (.150, -.105): plug(b, (0, Y(-1.2355 + abs(z - .02) * .02), Z(z)), BACK, .0225, .004, seg=8)

# ── the block ────────────────────────────────────────────────────────────────
def block(b):
    P = sh.rounded(Q((-.165, .098), (-.165, .322), (.015, .358), (.500, .358), (.560, .318), (.560, .130), (.500, .090)), (.022, .03, .06, .03, .03, .03, .03), 3); sh.prism(b, P, sh.through('x'), sh.soft_edge(-W, W, .014, seg=2), 'block', dens=1.25, side_dens=1.1)
    # the plate, on the right
    pl = PLATE; sh.prism(b, sh.rounded(pl, .016, 3), sh.through('x'), [(0, W - .003), (0, W + .0065), (.0035, W + .0100)], 'plate', caps=(False, True), dens=1.9, side_dens=.8)
    for y, z in PLATESCREWS: plug(b, (W + .0098, y, z), RIGHT, .0125, .0045, seg=8, dens=1.6)
    # the gauge: a case, a rim, a white face behind it, a hand of its own
    y, z = GAUGE; c = (0, y, z); cap = sh.cap; sh.cap = lambda o, J, pid, n, d, *q, **kw: cap(o, J, pid, n, 2.7 if pid == 'dial' else d, *q, **kw)          # its face is read: finer than anything else
    sh.turned(b, [(W - .003, .0860), (W + .010, .0860), (W + .014, .0800), (W + .030, .0800), (W + .0335, .0865), (W + .0440, .0865), (W + .0480, .0820)], ['gaugecase'] * 3 + ['rim'] * 3, c, RIGHT, 22, bore=[(W + .0480, .0745), (W + .0380, .0700)], bore_pid='dial', mouth_pid='rim', caps=(False, True), dens=1.25, bore_dens=.4); sh.cap = cap
    a = math.radians(NEEDLE); d, e = A3(0, math.cos(a), math.sin(a)), A3(0, -math.sin(a), math.cos(a)); h = W + .0405; at = lambda u, v, k: A3(k, y, z) + d * u + e * v
    sh.prism(b, [(-.022, -.0062), (.050, -.0016), (.050, .0016), (-.022, .0062)], at, [(0, h - .0012), (0, h + .0012)], 'needle', dens=1.0); sh.turned(b, [(h - .002, .0095), (h + .004, .0080)], 'needlepin', c, RIGHT, 8, caps=(False, True), dens=1.0)
    # the regulator, on the left: a knurled cap over a collar, and a lid with four screws
    sh.turned(b, [(W - .003, .0800), (W + .008, .0800), (W + .012, .0660), (W + .016, .0660), (W + .019, .0720), (W + .042, .0720), (W + .047, .0660)], ['gaugecase'] * 3 + ['knurled'] * 3, c, LEFT, 16, caps=(False, True), dens=1.25)
    sh.prism(b, sh.rounded(LID, .02, 3), lambda a_, b_, h_: A3(-h_, a_, b_), [(0, W - .003), (0, W + .005), (.0035, W + .0085)], 'lid', caps=(False, True), dens=1.6, side_dens=.8)
    for y, z in LIDSCREWS: plug(b, (-W - .0083, y, z), LEFT, .0140, .0050, seg=8, dens=1.6)
    # what the wheel's stem comes out of, on a round of its own
    c = (0, VALVE[1], Z(.358)); sh.turned(b, [(-.003, .0580), (.007, .0580), (.0095, .0550)], 'collar', c, UP, 16, caps=(False, True), dens=1.3); sh.turned(b, [(.008, .0360), (.034, .0360), (.0385, .0310)], 'nut', c, UP, 6, caps=(False, True), dens=1.1, turn=30)
    # the thread the bottle goes up into: a neck under the block, hollow
    T = lambda line, pid, seg=16, **kw: sh.turned(b, line, pid, BOTTLE, LEAN, seg, up=RIGHT, **kw); T([(-.03, .0820), (.030, .0820), (.036, .0770), (.050, .0770), (.054, .0730)], 'neck', bore=[(.054, .0640), (.046, .0600), (-.012, .0600)], caps=(False, True), dens=.9, bore_dens=.5)
    # the pole's nut at the block's front
    sh.turned(b, [(Y(.548), .0830), (Y(.572), .0830), (Y(.580), .0760)], 'nut', (0, 0, AXIS), FRONT, 8, caps=(False, False), dens=1.0, turn=22.5); sh.turned(b, [(Y(.574), .0760), (Y(.638), .0760), (Y(.648), .0825), (Y(.670), .0815)], 'collar', (0, 0, AXIS), FRONT, 18, caps=(False, False), dens=1.0)
PLATE = Q((-.135, .138), (-.135, .292), (.030, .326), (.285, .326), (.285, .138)); PLATESCREWS = Q((-.108, .163), (-.108, .270), (.260, .163), (.260, .302))
LID = Q((-.120, .130), (-.120, .285), (.030, .318), (.290, .318), (.290, .130)); LIDSCREWS = Q((-.090, .160), (-.090, .262), (.260, .160), (.260, .290))
NEEDLE = 82

def guard(b):
    p = Q((.185, .115), (.192, .040), (.180, -.040), (.135, -.098), (.060, -.122), (-.020, -.120), (-.085, -.094)); q = sh.spline(p, t=sh.by_turn(p, 13, .8)); sh.sweep(b, q, .0300, np.interp(np.linspace(0, 1, 13), [0, .2, .8, 1], [.0150, .0110, .0110, .0150]), .004, 'guard', dens=1.0, caps=(False, False))
def trigger():
    t = sh.Obj('Trigger', at=(0, Y(.062), Z(.130)), turns=(-1, 0, 0), degrees=14); q = smooth_line(Q((.060, .125), (.074, .060), (.066, .000), (.042, -.048), (.018, -.072)), 7); sh.sweep(t, q, .0190, np.linspace(.0165, .0085, 7), .004, 'trigger', dens=1.2, caps=(True, True)); return t
def valve():
    """The wheel: an iron rim, three spokes across it, a brass nut in the middle, on a brass stem."""
    v = sh.Obj('Valve', at=VALVE, turns=(0, 0, 1), degrees=270); c = A3(*VALVE); sh.turned(v, [(-.066, .0205), (-.012, .0205), (-.010, .0290), (.010, .0290), (.013, .0220), (.019, .0220), (.024, .0150)], ['stem'] + ['hub'] * 5, c, UP, 9, caps=(False, True), dens=1.2)
    n = 20; a = np.arange(n) * 2 * np.pi / n; r = .0785 + .0022 * np.cos(6 * a - .3); sh.tube(v, [c + A3(r_ * math.cos(t), r_ * math.sin(t), 0) for r_, t in zip(r, a)], .0132, 'wheel', 5, closed=True, dens=1.3); u = np.linspace(0, 2 * np.pi, 121); sh.shading('wheel', rod_skin(([c + A3((.0785 + .0022 * math.cos(6 * t - .3)) * math.cos(t), (.0785 + .0022 * math.cos(6 * t - .3)) * math.sin(t), 0) for t in u], .0132)))
    T = sh.Twins()
    for d in (0, 60, 120, 180, 240, 300):
        d = math.radians(d + 12); u = A3(math.cos(d), math.sin(d), 0)
        with T: sh.tube(v, [c + u * .022, c + u * .072], [.0088, .0068], 'spoke', 4, caps=(False, False), dens=1.0)
    return v

# ── the copper bottle ────────────────────────────────────────────────────────
OUTWARD = .78
def bottle():
    m = sh.Obj('Mag', at=BOTTLE + LEAN * .040, slides=tuple(LEAN), far=OUTWARD); R = .1485; T = lambda line, pid, seg=20, **kw: sh.turned(m, line, pid, BOTTLE, LEAN, seg, up=(1, .3, 0), **kw)
    T([(-.004, .0420), (.000, .0560), (.056, .0560)], ['thread', 'thread'], 16, caps=(True, False), dens=.8); T([(.0565, .0560), (.0570, .0700), (.0600, .0730), (.0760, .0730), (.0790, .0690)], 'steelnut', 6, caps=(False, False), dens=1.0)
    L = [(.0775, .0560), (.1000, .0600), (.1300, .0880), (.1620, .1190), (.1930, .1385), (.2250, R)]; T(L, 'bottle', caps=(False, False), dens=1.05, split=1); T([(.2250, R), (.5500, R)], 'bottle', caps=(False, False), dens=1.45); T([(.5500, R), (.5920, R - .002), (.6140, .1330), (.6190, .1130), (.6080, .0900)], 'bottle', caps=(False, True), dens=.75)
    for h in (.2350, .5480): T([(h - .0100, R - .002), (h - .0060, R + .0075), (h + .0060, R + .0075), (h + .0100, R - .002)], 'hoop', caps=(False, False), dens=1.0)
    return m

# ── the forearm: turned walnut, wound with cord; the tag ─────────────────────
FORE = [(0, .0620), (.004, .0800), (.030, .0960), (.066, .0930), (.110, .0872), (.300, .0872), (.330, .0925), (.372, .0975), (.415, .0940), (.450, .0790), (.462, .0690)]
FY = Y(.662); CORDY = (FY + .092, FY + .318); TURNS, CORD, WOOD = 7, .0158, .0872
def forearm(b):
    f = np.array(FORE); y = np.r_[f[:4, 0], .110, .300, f[6:, 0]]; r = np.interp(y, f[:, 0], f[:, 1]); sh.turned(b, [(a, c) for a, c in zip(y, r)], 'forearm', (0, FY, AXIS), FRONT, 18, caps=(True, True), dens=1.05)
    # the cord: only what one sees of it, half buried in its neighbors
    n = TURNS * 12; G = []; c0, c1 = CORDY[0] + CORD, CORDY[1] - CORD
    for i in range(n + 1):
        t = i / n * TURNS * 2 * np.pi + 2.2; y0 = c0 + (c1 - c0) * i / n; d = A3(math.cos(t), 0, math.sin(t)); e = -.010 if i in (0, n) else 0; G.append([(d * (WOOD + CORD * .55 + e + CORD * math.cos(q)) + A3(0, y0 + CORD * math.sin(q), AXIS)) for q in np.radians((-100, -36, 36, 100))])
    G = np.array(G); I = b.add(G.reshape(-1, 3)).reshape(n + 1, 4); cut = [0, n // 4, n // 2, 3 * n // 4, n]
    for a, z in zip(cut, cut[1:]):
        k = sh.island(1.15); s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(G[a:z + 1].mean(1), axis=0), axis=1))]
        for i in range(a, z):
            for j in range(3):
                q = [(i, j), (i, j + 1), (i + 1, j + 1), (i + 1, j)]; p = np.array([G[u] for u in q]); w = p.mean(0) - A3(0, p.mean(0)[1], AXIS); q = q if sh.normal_of(p) @ w > 0 else q[::-1]; b.face([I[u] for u in q], [((u[1] - 1.5) * .0175, s[u[0] - a]) for u in q], k, 'cord')
    def skin(x, y_, z):
        r_ = np.hypot(x, z - AXIS); a = np.arctan2(z - AXIS, x); p = (c1 - c0) / TURNS; u = (y_ - c0) / p - (a - 2.2) / (2 * np.pi); d = (u - np.round(u)) * p; return np.hypot(r_ - WOOD - CORD * .55, d) - CORD
    sh.shading('cord', skin)
    # an eye under the front, three links and the tag
    y, z = TAG[0], AXIS - .0940; hoop(b, [(-.006, .0100), (0, .0050), (.006, .0100), (0, .0150)], 'link', (0, y, z - .008), RIGHT, 7, .8); T = [sh.Twins(), sh.Twins()]; z -= .024
    for i in range(3):
        r = .0125; long = .0165; P = [(math.cos(t) * r * .8, math.sin(t) * r + (long - r) * np.sign(round(math.sin(t), 3))) for t in np.arange(6) * np.pi / 3]; f = (lambda a, c, i=i, z=z: A3(a, y, z - .010 + c)) if i % 2 == 0 else (lambda a, c, i=i, z=z: A3(0, y + a, z - .010 + c))
        with T[i % 2]: sh.tube(b, [f(a, c) for a, c in P], .0042, 'link', 3, closed=True, dens=.7)
        z -= .0235
    L = [(-.0600, .010), (-.0400, .034), (.0400, .034), (.0600, .010), (.0600, -.128), (0, -.150), (-.0600, -.128)]; sh.prism(b, sh.rounded(L, .008, 2), lambda a, c, h: A3(h, TAG[0] + a, TAG[1] + c), sh.soft_edge(-.0045, .0045, .0018, seg=1), 'tag', [sh.Hole(sh.circle(.0100, 8) + (0, .015), 0, dens=.3)], dens=1.7, side_dens=.6)
TAG = (Y(1.050), AXIS - .0940 - .024 - 3 * .0235 - .0135)

def body(): b = sh.Obj('Body'); stock(b); block(b); guard(b); forearm(b); return b

# ── the pole, the goose neck, the hook ───────────────────────────────────────
POLE = .0560
NECK = [(1.560, .185), (1.625, .290), (1.690, .420), (1.728, .560), (1.768, .710), (1.850, .845), (1.985, .922), (2.120, .932), (2.235, .895), (2.312, .842), (2.349, .818), (2.375, .810), (2.402, .820), (2.418, .848)]     # the picture's frame
def barrel():
    r = sh.Obj('Barrel', at=(0, Y(.60), AXIS)); c = (0, 0, AXIS); T = lambda line, pid, seg=22, **kw: sh.turned(r, line, pid, c, FRONT, seg, **kw)
    T([(Y(.60), POLE), (Y(1.40), POLE)], 'pole', caps=(False, False), dens=1.0); T([(Y(1.40), POLE), (Y(1.985), POLE)], 'pole', caps=(False, True), dens=1.0)
    y = Y(1.093); T([(y, .0730), (y + .003, .0800), (y + .014, .0800), (y + .022, .0710), (y + .044, .0710), (y + .054, .0580)], 'collar', 16, caps=(False, False), dens=1.1)                              # where the forearm ends
    y = Y(1.905); T([(y - .002, .0560), (y + .002, .0730), (y + .046, .0730), (y + .054, .0670), (y + .064, .0740), (y + .092, .0740), (y + .104, .0600), (y + .150, .0300)], 'collar', 16, caps=(False, False), dens=1.1)
    T([(y + .148, .0300), (y + .205, .0250), (y + .208, .0310), (y + .232, .0310), (y + .236, .0240), (y + .306, .0150)], ['jet', 'collar', 'collar', 'collar', 'jet'], 9, caps=(False, True), dens=1.0)      # the jet that reaches through the lantern's back
    # the neck: forged round iron, thick where it stands on the pole, thin where it holds the ring; its end is a hook
    P = np.array(Q(*NECK)); t = np.r_[sh.by_turn(P, 18, .7, .86), np.linspace(.885, 1, 6)]; iron = [rod(r, P, ([0, .10, .5, .84, .90, 1], [.0410, .0375, .0330, .0275, ROD, ROD * .92]), t, 'iron', 7, dens=1.05, longest=.95)]; q = sh.spline(P, t=t); e = q[-1]; d = q[-1] - q[-2]; sh.turned(r, [(-.012, .012), (-.003, .0240), (.012, .0255), (.024, .0100)], 'knob', (0, *e), (0, *d), 7, caps=(False, True), dens=.8, up=RIGHT)
    # what holds it on the pole: a strap with ears and a bolt through them, and a second one farther out that carries the scroll
    for y in (Y(1.585), Y(1.937)): T([(y - .024, POLE - .001), (y - .023, .0745), (y + .023, .0745), (y + .024, POLE - .001)], 'strap', 18, caps=(False, False), dens=.9)
    for y in (Y(1.585),):
        sh.prism(r, sh.rounded([(y - .026, AXIS - .120), (y + .026, AXIS - .120), (y + .026, AXIS - .050), (y - .026, AXIS - .050)], (.018, .018, 0, 0), 3), sh.through('x'), sh.soft_edge(-.024, .024, .004, seg=1), 'strap', dens=.8)
        for s in (1, -1): sh.turned(r, [(.020, .0195), (.033, .0195), (.036, .0160)], 'bolt', (0, y, AXIS - .094), (s, 0, 0), 6, caps=(False, True), dens=1.2)
        for s in (1, -1): plug(r, (s * .0750, y, AXIS), (s, 0, 0), .0165, .005, 'bolt', 8)
    # the scroll: a lighter iron from the front strap, laid against the neck, curled up at its end
    P = np.array(Q((1.940, .278), (1.925, .350), (1.868, .425), (1.797, .490), (1.777, .575), (1.815, .650), (1.890, .680), (1.955, .650), (1.975, .590), (1.945, .545), (1.905, .553), (1.898, .585))); iron.append(rod(r, P, ([0, .1, .6, 1], [.0290, .0205, .0185, .0130]), sh.by_turn(P, 18, .8), 'iron', 5, dens=.95, caps=(False, True))); sh.shading('iron', rod_skin(*iron))
    for z, y0, y1 in ((.545, 1.722, 1.786),):
        a, b = A3(0, *Q((y0, z))[0]), A3(0, *Q((y1, z + .004))[0]); m = (a + b) / 2; w = (b - a)[1] / 2; L = sh.stadium((0, -w), (0, w), .0385, 6); hoopy(r, L, m, 'strap')
    # the hook that opens the taps, under the end of the pole
    P = np.array(Q((1.790, .195), (1.800, .120), (1.850, .070), (1.930, .048), (2.005, .062), (2.040, .105), (2.032, .150))); sh.shading('hook', rod_skin(rod(r, P, ([0, .85, .93, 1], [.0150, .0150, .0125, .0085]), sh.by_turn(P, 12, .6), 'hook', 5, dens=.9, caps=(False, True)))); y = Y(1.790); T([(y - .0125, POLE - .001), (y - .012, .0665), (y + .012, .0665), (y + .0125, POLE - .001)], 'collar', 18, caps=(False, False), dens=.8)
    # a bead on the neck's crest: what one aims with
    i = int(np.argmax([p[1] for p in sh.spline(np.array(Q(*NECK)), 400)])); y, z = sh.spline(np.array(Q(*NECK)), 400)[i]; sh.turned(r, [(-.012, .0140), (.005, .0120), (.010, .0175), (.026, .0180), (.037, .0060)], 'collar', (0, y, z + .030), UP, 8, caps=(False, True), dens=1.0); global CREST; CREST = (0, float(y), float(z) + .067); return r
CREST = (0, 0, 0)
def hoopy(o, L, m, pid, wide_=.0145):
    """A flat band laid round two irons: L in (x, y)."""
    n = sh.inward_normals(L); G = [[A3(m[0] + a, m[1] + b, m[2] + h) for a, b in L + n * i] for i, h in ((.0060, -wide_), (0, -wide_), (0, wide_), (.0060, wide_))]; sh.grid(o, G, pid, dens=.8)

# ── the lantern ──────────────────────────────────────────────────────────────
WAY = ((1, 0), (0, 1), (-1, 0), (0, -1))             # right, front, left, back
def pane(i):
    """Standing in front of one of the four sides: a to the right, b up along the glass (0 at the floor), h out. b * cos(TILT) is the height."""
    x, y = WAY[i]; n = A3(x, y, -SLOPE); return sh.look_frame((x * WB, CY + y * WB, ZB), n, UP)
up_ = lambda z: (z - ZB) / math.cos(TILT)            # from a height to a b
def square(z, w, cut=.010): return [(x * a, CY + y * b, z) for x, y, a, b in ((1, 1, w - cut, w), (-1, 1, w - cut, w), (-1, 1, w, w - cut), (-1, -1, w, w - cut), (-1, -1, w - cut, w), (1, -1, w - cut, w), (1, -1, w, w - cut), (1, 1, w, w - cut))]
def steps(o, R, pid, dens=1.0, caps=(None, None), **kw):
    """Squares one over the other, [(height, half as wide, corner)]: four islands, one a side. caps: (name, 1 looks up or -1 down) for the first and the last."""
    G = [square(*q) for q in R]; I = sh.grid(o, G, pid, parts=[(a, a + 2, dens) for a in (0, 2, 4, 6)], **kw)
    for c, r in zip(caps, (0, -1)):
        if c: sh.cap(o, I[r], c[0], (0, 0, c[1]), dens * .8)
    return I
def bar(o, i, z0, z1, h0, h1, pid, dens=1.0):
    """A bar along one side, between two heights and two depths."""
    F = pane(i); b0, b1 = up_(z0), up_(z1); w = half((z0 + z1) / 2) + .004; c = .0035; S_ = [(b0, h0), (b0, h1 - c), (b0 + c, h1), (b1 - c, h1), (b1, h1 - c), (b1, h0)]; sh.grid(o, [[F(a, b, h) for b, h in S_] for a in (-w, w)], pid, dens=dens, parts=[(0, 5, dens), (5, 6, dens * .8)])
OUTER, LEG, THICK = .0170, .0500, .0160
FOUR = [(.60, 0), (.80, 0), (.80, .23), (1.0, .23), (1.0, .39), (.80, .39), (.80, 1.0), (.56, 1.0), (0, .41), (0, .23), (.60, .23)]; FOURHOLE = [(.60, .39), (.60, .76), (.235, .39)]
def lantern():
    o = sh.Obj('Lantern', at=PIVOT, turns=(1, 0, 0), degrees=5)
    # corner posts: angle iron, its outer corner blunt
    for x, y in ((1, 1), (-1, 1), (-1, -1), (1, -1)):
        G = []
        for z in (ZB - .012, ZT + .012): w = half(z) + OUTER; L = [(w, w - LEG), (w, w - .006), (w - .006, w), (w - LEG, w), (w - LEG, w - THICK), (w - THICK, w - THICK), (w - THICK, w - LEG)]; G.append([(x * a, CY + y * b, z) for a, b in L])
        sh.grid(o, G, 'frame', dens=1.15, parts=[(0, 7, 1.15)])
    for i in range(4):
        bar(o, i, ZB - .004, ZB + .040, -.006, .0150, 'frame', 1.05); bar(o, i, ZT - .036, ZT + .006, -.006, .0150, 'frame', 1.05); z = ZB + .70 * (ZT - ZB); bar(o, i, z - .0105, z + .0105, -.012, .0120, 'frame', 1.05)
    # the roof: a ceiling, the eave with its drip edge, four slopes, the vent, the little roof over it
    e = .285 * K; steps(o, [(ZT + .070, .105, .008), (ZT + .004, .236, .008), (ZT + .004, e - .012, .012), (ZT - .006, e - .006, .012), (ZT - .006, e, .014)], 'ceiling', .7, caps=(('ceiling', -1), None), inward=True)
    steps(o, [(ZT - .006, e, .014), (ZT + .028, e, .014), (ZT + .036, e - .010, .013), (ZT + .100, .200, .010), (ZT + .162, .112, .008)], 'roof', 1.25)
    v = .0920; steps(o, [(ZT + .152, v, .006), (ZT + .206, v, .006)], 'vent', 1.0); steps(o, [(ZT + .206, v, .006), (ZT + .198, .128, .010), (ZT + .200, .137, .010)], 'ceiling', .6, out=A3(0, 0, -1)); steps(o, [(ZT + .200, .137, .010), (ZT + .218, .137, .010), (ZT + .224, .130, .010), (ZT + .262, .040, .006)], 'roof', 1.25, caps=(None, ('roof', 1)))
    sh.turned(o, [(ZT + .255, .0420), (ZT + .264, .0400), (ZT + .270, .0270), (HOOK - .083, .0260), (HOOK - .072, .0200)], 'brass', (0, CY, 0), UP, 10, caps=(False, True), dens=1.0)
    n = 14; R, r = EYE; zr = HOOK + ROD - (R - r); sh.tube(o, [A3(R * math.cos(t), CY, zr + R * math.sin(t)) for t in np.arange(n) * 2 * np.pi / n], r, 'ring', 5, closed=True, dens=1.0, up=FRONT); u = np.linspace(0, 2 * np.pi, 97); sh.shading('ring', rod_skin(([A3(R * math.cos(t), CY, zr + R * math.sin(t)) for t in u], r)))
    T = [sh.Twins() for _ in range(3)]
    for x, y in ((1, 1), (-1, 1), (-1, -1), (1, -1)):                                      # the seams of the roof under half-round brass, a ball on each corner
        P = [A3(x * w, CY + y * w, z) for w, z in ((e - .012, ZT + .034), (.197, ZT + .101), (.086, ZT + .1755))]
        with T[0]: sh.tube(o, P, [.0115, .0105, .0095], 'brass', 5, caps=(True, False), dens=.9, up=(x, y, .5))
        q = A3(x, y, 0) / math.sqrt(2); c = A3(x * (e - .010), CY + y * (e - .010), ZT + .036)
        with T[1]: sh.turned(o, [(-.004, .0130), (.009, .0240), (.026, .0245), (.040, .0115)], 'brass', c, q * .8 + A3(0, 0, .6), 8, caps=(False, True), dens=1.0)
    # the floor, and what hangs under it
    steps(o, [(ZB - .008, WB + .026, .010), (ZB - .020, WB + .024, .010), (ZB - .060, .128, .010)][::-1], 'roof', .9, caps=(('floorlow', -1), None)); steps(o, [(ZB + .006, WB - .002, .004), (ZB - .008, WB + .026, .010)][::-1], 'frame', .7, caps=(None, ('floor', 1)))
    sh.turned(o, [(.058, .0520), (.068, .0580), (.081, .0750), (.092, .0750), (.110, .0450), (.128, .0600), (.143, .0570), (.164, .0230), (.178, .0290), (.198, .0100)], 'brass', (0, CY, ZB), DOWN, 11, caps=(False, True), dens=.95)
    # the burner: a foot, a cup with holes round it, the tip; the pipe that feeds it, with a tap
    z = lambda h: h - ZB; c = (0, CY, ZB); f = FOOT[2] - ZB; sh.turned(o, [(.003, .0640), (.012, .0640), (.018, .0420), (.036, .0360), (.044, .0540), (.076, .0580), (.082, .0530), (.086, .0300), (f - .010, .0250), (f, .0190)], ['burner'] * 7 + ['tip'] * 2, c, UP, 11, caps=(False, True), dens=1.15)
    P = [(.090, CY - WB + .012, ZB + .010), (.090, CY - WB + .012, ZB + .070), (.082, CY - .115, ZB + .092), (.052, CY - .062, ZB + .070), (.030, CY - .030, ZB + .058)]; sh.tube(o, sh.spline(P, 8), .0095, 'pipe', 5, caps=(False, False), dens=.8); sh.turned(o, [(-.016, .0165), (.016, .0165), (.018, .0120)], 'burner', (.088, CY - .160, ZB + .066), RIGHT, 8, caps=(True, True), dens=.8)
    # the round mouth in the front, and the round one in the back that the jet looks into
    b = up_(MOUTHZ); F = pane(1); c, n_ = F(0, b, 0), F(0, b, 1) - F(0, b, 0); hoop(o, [(-.024, .0800), (-.024, .0900), (.003, .0920), (.003, .1130), (.0145, .1130), (.0185, .1070), (.0200, .0950), (.050, .0950), (.058, .1050), (.071, .1050), (.075, .0960), (.066, .0820)], ['mouthin'] + ['mouth'] * 10 + ['mouthin'], c, n_, 19, 1.2)
    for a in range(6): a = math.radians(60 * a + 30); plug(o, F(.1035 * math.cos(a), b + .1035 * math.sin(a), .0165), n_, .0085, .0050, seg=7, dens=1.5)
    F = pane(3); c, n_ = F(0, b, 0), F(0, b, 1) - F(0, b, 0); hoop(o, [(-.012, .0640), (-.012, .0760), (.003, .0780), (.003, .0940), (.015, .0920), (.019, .0640)], ['mouthin'] + ['mouth'] * 4 + ['mouthin'], c, n_, 12, .8)
    # the right side is a door: two hinges behind, a catch in front
    F = pane(0)
    for t in (.17, .84):
        z = ZB + t * (ZT - ZB); w = half(z)
        with T[2]: m = o.mark(); sh.turned(o, [(-.034, .0085), (-.031, .0115), (.031, .0115), (.034, .0085)], 'brass', (w + OUTER + .004, CY - w - OUTER - .004, z), (SLOPE, -SLOPE, 1), 6, dens=1.0); sh.prism(o, sh.rect(.046, .040, .006, 2, (-w + .012, up_(z))), F, [(0, .0150), (0, .0195)], 'brass', caps=(False, True), dens=1.0)
    b = up_(ZB + .40 * (ZT - ZB)); w = half(ZB + .40 * (ZT - ZB)); sh.turned(o, [(.012, .0150), (.020, .0150), (.022, .0090), (.032, .0090)], 'brass', F(w - .006, b, 0), F(0, 0, 1) - F(0, 0, 0), 9, caps=(False, False), dens=1.0); sh.prism(o, sh.stadium((-.040, 0), (.008, 0), .0115, 3), lambda x, y, h: F(w - .006 + x * .94 + y * .34, b + y * .94 - x * .34, h), [(0, .0300), (0, .0360), (.003, .0390)], 'brass', dens=1.0)
    # the lamp's number, right and left: cut from white enameled tin, stuck on the upper light
    s = .132; b = up_(ZB + .845 * (ZT - ZB)) - s / 2
    for i in (0, 2): F = pane(i); sh.prism(o, [(p[0] * s * .74 - s * .37, b + p[1] * s) for p in FOUR], F, [(0, .0030), (0, .0075)], 'four', [sh.Hole([(p[0] * s * .74 - s * .37, b + p[1] * s) for p in FOURHOLE], 0, dens=.4)], dens=1.0, side_dens=.6)
    return o
def glass():
    """Four panes, front and back of each; round holes where the mouths sit."""
    o = sh.Obj('Glass', at=PIVOT); b = up_(MOUTHZ)
    for i in range(4):
        F = pane(i); w0, w1 = half(ZB + .006) - .004, half(ZT - .004) - .004; L = [(-w0, up_(ZB + .006)), (w0, up_(ZB + .006)), (w1, up_(ZT - .004)), (-w1, up_(ZT - .004))]; h = [] if i in (0, 2) else [sh.Hole(sh.circle(.0850 if i == 1 else .0700, 16) + (0, b), 0, dens=.2)]; sh.prism(o, L, F, [(0, -.0055), (0, .0010)], 'glass', h, dens=.85, side_dens=.15, side='glassedge')
    return o

# ── the flame ────────────────────────────────────────────────────────────────
TALL, FAT = .400, .0960
SHELL = [(0, .20), (.035, .47), (.10, .74), (.19, .94), (.30, 1.0), (.42, .90), (.54, .70), (.66, .485), (.78, .29), (.89, .135), (1.0, .0)]
def drop(o, pid, tall, fat, lift, seg, prof, lobes=.055, dens=1.0):
    """A drop: round and full below, drawn up into a point that leans; three soft tongues wind up it."""
    x0 = lambda t: .030 * tall * math.sin(2.6 * t) * t; y0 = lambda t: -.055 * tall * t * t * math.sin(3.4 * t); G = []
    for t, r in prof[:-1]:
        a = np.arange(seg) * 2 * np.pi / seg - np.pi / 2; q = r * fat * (1 + lobes * np.cos(3 * (a - 1.9 * t)) * sh.smooth(t, .05, .5)); G.append([(FOOT[0] + x0(t) + c * math.cos(b), FOOT[1] + y0(t) + c * math.sin(b), FOOT[2] + lift + t * tall) for b, c in zip(a, q)])
    I = sh.grid(o, G, pid, dens=dens, parts=[(0, seg // 2, dens), (seg // 2, seg, dens)]); sh.cap(o, I[0], pid, DOWN, dens); tip = int(o.add([(FOOT[0] + x0(1), FOOT[1] + y0(1), FOOT[2] + lift + tall)])[0]); k = sh.island(dens); s = (1 - prof[-2][0]) * tall
    for j in range(seg):
        j2 = (j + 1) % seg; ix = [int(I[-1, j]), int(I[-1, j2]), tip]; p = np.array([o.v[i] for i in ix]); c = p.mean(0) - A3(FOOT[0] + x0(.95), FOOT[1] + y0(.95), p[:, 2].mean()); th = [2 * np.pi * j / seg * .55, 2 * np.pi * (j + 1) / seg * .55]; uv = [(s * math.cos(th[0]), s * math.sin(th[0])), (s * math.cos(th[1]), s * math.sin(th[1])), (0, 0)]
        if sh.normal_of(p) @ c < 0: ix, uv = ix[::-1], uv[::-1]
        o.face(ix, uv, k, pid)
def flame():
    o = sh.Obj('Flame', at=FOOT); drop(o, 'flame', TALL, FAT, 0, 14, SHELL); drop(o, 'heart', TALL * .60, FAT * .56, .020, 8, [SHELL[i] for i in (0, 1, 2, 4, 6, 8, 9, 10)], .03, .6); return o

def shape(folder=None):
    HEADS.clear(); G = sh.begin(folder or HERE, NAME, CLASS); body(); barrel(); lantern(); glass(); flame(); bottle(); valve(); trigger(); return G

R4 = lambda *p: [round(float(q), 4) for q in p]
_c = sh.spline(np.array(Q(*NECK)), 400); _i = int(np.argmax(_c[:, 1])); SIGHT = R4(0, .55, _c[_i][1] + .030 + .037 + .040)
POINTS = dict(Grip=(0, 0, 0), Muzzle=R4(0, *(pane(1)(0, up_(MOUTHZ), .080)[1:])), Sight=SIGHT, Support=R4(0, Y(.905), .080))
ALONE = ('Mag', 'Valve', 'Trigger')
PARENT = {'Glass': 'Lantern', 'Flame': 'Lantern'}
MORE = dict(lamp=R4(0, CY, FOOT[2] + .16), jet=R4(0, Y(1.905) + .306, AXIS), sees_through=['Glass'], burns=['Flame'])
EXTRA = {'Glass': {'on': 'Lantern'}, 'Flame': {'on': 'Lantern'}, 'Mag': {'handle': R4(*(BOTTLE + LEAN * .36)), 'spins': {'at': R4(*(BOTTLE + LEAN * .04)), 'about': R4(*LEAN), 'degrees': 720}}, 'Valve': {'handle': R4(VALVE[0], VALVE[1], VALVE[2] + .02)}}
CAMS = {   # name: (eye, looks at, focal length), in the gun's own studs
    'hero': ((5.25, 6.9, 1.62), (.0, 1.42, .40), 72), 'right': ((25, .99, .5), (0, .99, .45), 185), 'left': ((-25, .99, .5), (0, .99, .45), 185), 'top': ((0, .99, 24), (0, 1.0, 0), 150), 'front': ((3.0, 7.0, 1.7), (0, 2.3, .5), 70), 'back34': ((-4.6, -4.4, 2.6), (0, .9, .4), 50),
    'lamp': ((2.1, 5.0, .9), (0, 2.75, .52), 72), 'lampback': ((-2.2, .7, 1.2), (0, 2.65, .55), 62), 'lampleft': ((-2.6, 4.2, .9), (0, 2.75, .5), 66), 'block': ((2.4, .75, .75), (0, .38, .22), 74), 'blockleft': ((-2.2, -.2, 1.0), (0, .45, .28), 70), 'fore': ((2.3, 2.2, .8), (0, 1.2, .30), 72), 'butt': ((2.4, -1.0, .75), (0, -.6, .15), 66), 'neck': ((2.6, 1.4, 1.25), (0, 2.15, .82), 66), 'under': ((1.3, 4.0, -.28), (0, 2.8, .24), 50), 'roof': ((1.7, 4.0, 2.0), (0, 2.8, .85), 74)}
