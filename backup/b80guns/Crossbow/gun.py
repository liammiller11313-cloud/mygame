"""gun.py: the shape of the Crossbow, a hunter's own: a walnut stock with a hole for the thumb, a rail of black aluminum, laminated limbs with a wheel at each tip. A prop for a video game: the outside only.

Studs, 5.9 to a meter. Muzzle +Y, top +Z, right side +X, (0, 0, 0) = the middle of the closed hand.
Body (stock, rail, lock box, riser, stirrup, front sight) · Limbs and String as they are when it is drawn · LimbsShot and StringShot as they are after the shot · Arrow (the bolt on the rail) · Trigger · Sight (the ring at the back) · Quiver (four spare bolts across, under the limbs).
The game shows Limbs + String + Arrow, or LimbsShot + StringShot, never all of them."""
import sys, os, math
HERE = os.path.dirname(os.path.abspath(__file__))
for up in (('..', '..'), ('..', '..', '..')):
    if os.path.exists(os.path.join(HERE, *up, 'kit', 'shape.py')): sys.path.insert(0, os.path.join(HERE, *up, 'kit'))
import numpy as np, shape as sh
NAME, CLASS = 'Crossbow', 'Marksman'
UP, DOWN, BACK, FRONT, RIGHT, LEFT = (0, 0, 1), (0, 0, -1), (0, -1, 0), (0, 1, 0), (1, 0, 0), (-1, 0, 0)
A3 = lambda *q: np.array(q, float)

# ── the numbers everything hangs on ──────────────────────────────────────────
RAIL, RAILW = .700, .080                             # the rail's top, and half as wide as it is
STRING = .724                                        # how high string and bolt lie
LATCH = .985                                         # where the string is held when it is drawn
RIDGE = 1.045                                        # the line of sight
REAR = .600                                          # the ring one looks through
SPINE = 3.500                                        # the rail's front end
SHAFT = .0310                                        # a bolt's shaft, half as thick (a little thicker than a real one, or nobody sees it)
TIP = 3.985
# the limbs, straight, before they are bent: along (s), front to back (t), height (z)
ROOT, ANGLE, LIMB, AXLE = A3(.215, 3.335), math.radians(19), 1.500, 1.450
LZ = .690                                            # the middle of their height
BEND = dict(drawn=math.radians(47), shot=math.radians(9))
CAM = .200                                           # a wheel's radius; its axle is not in its middle
OFF = dict(drawn=(math.radians(118), .055), shot=(math.radians(-62), .055))

# ── small tools (the same as in families/far.py and belt.py, so that this folder needs the kit alone) ─────────────
def tool(*build):
    t = sh.Obj('tool', loose=True)
    for q in build: q(t)
    return t
def cut(o, since, *build):
    for q in build: sh.carve(o, tool(q), since)
def smooth_line(pts, n): return sh.resample(sh.spline(pts, 40 * len(pts)), n)
def loft(o, rows, section, pid, dens=1.0, ends=(True, True), split=2):
    """Rings along the gun: rows [(y, ...)], section(*row) -> outline (x, z)."""
    G = [[(a, r[0], b) for a, b in section(*r)] for r in rows]; K = len(G[0]); q = np.linspace(0, K, split + 1).round().astype(int); I = sh.grid(o, G, pid, parts=[(a, b, dens) for a, b in zip(q, q[1:])]); d = np.eye(3)[1] * np.sign(rows[-1][0] - rows[0][0])
    if ends[0]: sh.cap(o, I[0], pid, -d, dens)
    if ends[1]: sh.cap(o, I[-1], pid, d, dens)
    return I
def plug(o, c, n, r, h=.006, pid='screw', seg=8, root=.003, dens=1.3, low=False):
    """A screw's or a pin's head; its slot or its hex is painted."""
    HEADS.append((tuple(np.array(c, float) + np.array(n, float) / np.linalg.norm(n) * h), tuple(n), r)); sh.turned(o, [(-root, r), (h, r * .94)] if low else [(-root, r), (h - r * .16, r), (h, r * .84)], pid, c, n, seg, caps=(False, True), dens=dens)
HEADS = []
def flat_inside(poly, step, keep=.55, extra=()):
    P = np.asarray(poly, float); lo, hi = P.min(0), P.max(0); gy, gz = np.meshgrid(np.arange(lo[0] + step / 2, hi[0], step), np.arange(lo[1] + step / 2, hi[1], step)); gy[1::2] += step / 2; q = np.stack([gy.ravel(), gz.ravel()], 1)
    if len(extra): e = np.asarray(extra, float); q = q[np.min(np.linalg.norm(q[:, None] - e[None], axis=2), 1) > step * .62]; q = np.r_[q, e]
    a, b = P, np.roll(P, -1, 0); inside = np.zeros(len(q), bool)
    for (y0, z0), (y1, z1) in zip(a, b):
        if y0 == y1 and z0 == z1: continue
        c = (z0 > q[:, 1]) != (z1 > q[:, 1]); t = np.divide(q[:, 1] - z0, z1 - z0, out=np.zeros(len(q)), where=c); inside ^= c & (q[:, 0] < y0 + t * (y1 - y0))
    d = b - a; L2 = np.maximum((d ** 2).sum(1), 1e-12); t = np.clip(((q[:, None] - a[None]) * d[None]).sum(2) / L2, 0, 1); near = np.min(np.linalg.norm(q[:, None] - a[None] - t[..., None] * d[None], axis=2), 1); return q[inside & (near > keep * step)]
def pillow(o, L, wide, soft, pid, step=.07, n=4, dens=1.0, extra=(), longest=.9, split=()):
    """A solid blown up from its outline L [(y, z)] as one sees it from the side: wide(y, z) half its width there, soft: how round its rim is."""
    from mathutils import Vector, geometry
    L = np.asarray(L, float); K = len(L); m = sh.inward_normals(L); soft = np.broadcast_to(np.asarray(soft, float), (K,)); W = lambda P: np.asarray(wide(P[:, 0], P[:, 1]), float); fi = np.linspace(0, np.pi / 2, n + 1); half = []
    for f in fi: P = L + m * (soft * (1 - math.cos(f)))[:, None]; w = W(P); r = np.minimum(soft, w - .003); half.append((np.maximum(w - r * (1 - math.sin(f)), .0015), P))
    G = np.array([np.c_[-w, P] for w, P in half[::-1]] + [np.c_[w, P] for w, P in half]); R = len(G); I = o.add(G.reshape(-1, 3)).reshape(R, K); d = np.roll(L, -1, 0) - L; ln = np.linalg.norm(d, axis=1); cuts = [0]; run = 0.0
    for i in range(1, K):
        run += ln[i - 1]
        if run + ln[i] > longest: cuts.append(i); run = 0.0
    cuts.append(K); k = max(1, n // 2); sh.grid(o, G[n - k:n + 2 + k], pid, idx=I[n - k:n + 2 + k], parts=[(a, b, dens) for a, b in zip(cuts, cuts[1:])]); q = flat_inside(half[-1][1], step, extra=extra); P = np.r_[half[-1][1], q]; res = geometry.delaunay_2d_cdt([Vector(p) for p in P], [], [list(range(K))], 1, 1e-6); V, F = np.array([tuple(v) for v in res[0]]), res[2]; orig = res[3]; bins = lambda y: sum(y > c for c in split)
    for s, ring, order in ((1, I[-1], range(R - 1 - (n - k), R - 1)), (-1, I[0], range(0, n - k))):
        isl = {}
        def island(y):
            b = bins(y)
            if isl.get(b) is None: isl[b] = sh.island(dens)
            return isl[b]
        w = W(V); ids = []
        for i, (v, og) in enumerate(zip(V, orig)): j = [c for c in og if c < K]; ids.append(int(ring[j[0]]) if j else int(o.add([(s * w[i], v[0], v[1])])[0]))
        uv = lambda i: (s * o.v[i][1], o.v[i][2])
        def put(ix):
            if len(set(ix)) < 3: return
            p = np.array([o.v[i] for i in ix]); ix = ix[::-1] if sh.normal_of(p)[0] * s < 0 else ix; o.face(ix, [uv(i) for i in ix], island(p[:, 1].mean()), pid)
        for t in F: put([ids[i] for i in t])
        for r in order:
            for j in range(K): j2 = (j + 1) % K; put([int(I[r, j]), int(I[r, j2]), int(I[r + 1, j2]), int(I[r + 1, j])])
    return I
def pillow_skin(L, wide, soft):
    """The same solid as a formula, for sh.shading()."""
    L = np.asarray(L, float); A_, B_ = L, np.roll(L, -1, 0); D = B_ - A_; L2 = np.maximum((D ** 2).sum(1), 1e-12); soft = np.broadcast_to(np.asarray(soft, float), (len(L),)); S2 = np.roll(soft, -1)
    def f(X, Y, Z):
        X, Y, Z = (np.asarray(q, float) for q in (X, Y, Z)); out = np.empty(len(X))
        for i in range(0, len(X), 4000):
            p = np.stack([Y[i:i + 4000], Z[i:i + 4000]], 1); t = np.clip(((p[:, None] - A_) * D).sum(2) / L2, 0, 1); d = np.linalg.norm(p[:, None] - A_ - t[..., None] * D, axis=2); j = d.argmin(1); k = np.arange(len(p)); u = t[k, j]; r = soft[j] * (1 - u) + S2[j] * u; w = np.asarray(wide(p[:, 0], p[:, 1]), float); r = np.minimum(r, w - .003); q = np.clip(1 - d[k, j] / r, 0, .985); out[i:i + 4000] = np.abs(X[i:i + 4000]) - (w - r * (1 - np.sqrt(1 - q * q)))
        return out
    return f

# ── the stock ────────────────────────────────────────────────────────────────
def _outline():
    top = smooth_line([(-1.400, .598), (-1.10, .622), (-.80, .634), (-.52, .626), (-.34, .588), (-.17, .528), (.0, .508), (.16, .520), (.30, .548), (.42, .560)], 13)
    nose = [(.8, .560), (1.3, .560), (1.8, .560), (2.10, .560)] + [tuple(q) for q in sh.rounded([(2.0, .560), (2.205, .560), (2.235, .450), (2.150, .262), (1.98, .222)], (0, .02, .06, .07, 0), 3)[1:-1]]
    belly = smooth_line([(2.02, .228), (1.80, .196), (1.52, .184), (1.24, .196), (1.02, .214), (.80, .206)], 6); lip = [(.62, .196), (.46, .186)]
    grip = smooth_line([(.38, .168), (.292, .122), (.236, .040), (.196, -.070), (.168, -.190), (.160, -.290)], 8)
    foot = [tuple(q) for q in sh.rounded([(.160, -.290), (.156, -.372), (.02, -.402), (-.150, -.392), (-.30, -.300)], (0, .045, .05, .09, 0), 3)[1:-1]]
    under = smooth_line([(-.300, -.300), (-.46, -.212), (-.70, -.128), (-1.0, -.096), (-1.400, -.128)], 7); return np.array([tuple(q) for q in top] + nose + [tuple(q) for q in belly] + lip + [tuple(q) for q in grip] + foot + [tuple(q) for q in under])
OUT = _outline()
g_ = lambda y, z, c, r: np.exp(-(((y - c[0]) / r[0]) ** 2 + ((z - c[1]) / r[1]) ** 2))
def wide(y, z):
    """Half as wide as the stock is at this place of its side."""
    w = sh.pchip([-1.5, -1.0, -.60, -.30, -.05, .18, .40, .70, 1.00, 1.50, 1.90, 2.15, 2.3], [.118, .116, .110, .100, .098, .104, .120, .128, .140, .152, .148, .132, .115], y); w = w + .026 * g_(y, z, (.03, -.10), (.16, .19)); w = w + .024 * g_(y, z, (-.80, .52), (.42, .13)) - .016 * sh.smooth(-z, .0, .30) * (1 - sh.smooth(y, -.5, -.2))
    fore = sh.smooth(y, .92, 1.12) * (1 - sh.smooth(y, 2.04, 2.16)); return w + fore * (.030 * sh.smooth(z, .43, .50) - .024 * g_(y, z, (1.55, .375), (9, .055)))          # a ledge along its top that keeps the thumb under the string, a groove for the fingertips below it
def softness():
    s = []
    for y, z in OUT:
        hi = z > np.interp(y, [-1.4, 0, .4, 2.2], [.2, .3, .4, .42]); s.append(np.interp(y, [-1.4, -.5, -.1, .20, .38, .46, 2.1, 2.2], [.085, .080, .072, .060, .034, .018, .018, .030]) if hi else np.interp(y, [-1.4, -.4, -.15, .15, .30, .50, .75, 1.0, 1.9, 2.2], [.075, .070, .060, .060, .062, .050, .050, .090, .095, .070]))
    return np.array(s)
HOLE = sh.rounded([(-.150, -.225), (-.130, .020), (-.120, .250), (-.215, .385), (-.420, .410), (-.570, .335), (-.500, .110), (-.330, -.085)], (.06, .20, .10, .10, .10, .09, .30, .16), 3)
def stock(b):
    SKIN = pillow_skin(OUT, wide, softness()); sh.shading('stock', SKIN); m = b.mark(); ledge = [(y, z) for y in np.linspace(1.06, 2.06, 6) for z in (.32, .375, .425, .480)]
    pillow(b, OUT, wide, softness(), 'stock', .135, 3, extra=ledge, split=(-.62, .30, 1.25), dens=1.0)
    cut(b, m, lambda t: sh.prism(t, HOLE, sh.through('x'), [(-.052, -.30), (-.036, -.114), (-.004, -.074), (-.004, .074), (-.036, .114), (-.052, .30)], 'thumbhole', dens=.9), lambda t: sh.box(t, (-1, -9, -1), (1, -1.330, 1), 'padseat', 0, 'y', dens=.3))
    # the rubber at its end, with a white line before it
    A = lambda y, w, lo, hi, r: sh.rounded([(-w, lo), (w, lo), (w, hi), (-w, hi)], (r * .8, r * .8, r, r), 4)
    loft(b, [(-1.324, .1090, -.1190, .6080, .088), (-1.350, .1090, -.1200, .6070, .088)], A, 'spacer', 1.0, ends=(True, False)); loft(b, [(-1.348, .1130, -.1240, .6110, .09), (-1.440, .1150, -.1290, .6070, .09), (-1.470, .1090, -.1220, .5990, .086), (-1.482, .0880, -.1020, .5780, .07)], A, 'pad', 1.1, ends=(True, True))
    # cloth tape round the fore-end where it once split, and the cap on the grip
    T = lambda y, r: [(x * q, y + d, .372 + (z - .372) * q) for x, z, q, d in _round_fore(y, r)]
    k = b.mark(); G = np.array([T(y, r) for y, r in ((1.182, -.030), (1.183, .010), (1.262, .0115), (1.345, .010), (1.346, -.030))]); sh.grid(b, G.transpose(1, 0, 2), 'tape', closed=False, dens=1.1); f = b.f[k[1]]; sh.normal_of([b.v[i] for i in f])[0] < 0 and flip(b, k)
    sh.prism(b, sh.rounded([(-.098, -.115), (.098, -.115), (.098, .150), (-.098, .150)], (.06, .06, .07, .07), 3), lambda a, y, h: A3(a, y + .008 - .0, -.374 - .03 * (y - .0) * 0 - h), [(0, -.020), (.002, .020), (.012, .030)], 'gripcap', dens=.9, caps=(False, True)); plug(b, (0, .02, -.404), DOWN, .024, .004)
    for y, z in ((-1.02, -.098), (1.93, .218)): sh.turned(b, [(-.02, .021), (.012, .021), (.018, .013), (.040, .013)], 'stud', (0, y, z), DOWN, 8, caps=(False, True))
    for y, z in ((.30, .33), (1.05, .30)): [plug(b, (s * float(wide(np.array([y]), np.array([z]))[0]), y, z), (s, 0, 0), .024, .004, low=True) for s in (1, -1)]
def _round_fore(y, up):
    """Round the fore-end at y, from the rail's right side under it to its left: (x, z, how much further out, 0)."""
    out = []; lo = float(np.interp(y, [1.02, 1.24, 1.52], [.214, .196, .184])); W = lambda z: float(wide(np.array([y]), np.array([z]))[0])
    side = [(W(z), z) for z in (.5505, .538, .490, .440, .375, .310)] + [(W(.27) * .88, .248), (W(.24) * .56, lo + .006)]
    for x, z in side + [(0, lo - .001)] + [(-x, z) for x, z in side[::-1]]: d = np.array([x, (z - .372) * (1.0 if z < .372 else .35)]); l = np.linalg.norm(d); e = abs(x) > .02 and z > .55; up = up if up > -.004 or not e else 0; out.append((x, z, .970 if e else 1 + (up + .0025 * (up > 0)) / max(l, .05), 0))
    return out

# ── the rail and what stands on it ───────────────────────────────────────────
def rail(b):
    """Black aluminum. A groove along its top for the bolt, a slit in that for the vane that looks down, a window under it that the cables run through."""
    w, z = RAILW, RAIL; m = b.mark(); half = [(w - .012, .548), (w, .560), (w, z - .030), (w - .012, z), (.030, z), (.0125, z - .0130), (.0125, z - .092)]; L = np.array(half + [(-x, q) for x, q in half[::-1]]); sh.prism(b, L, sh.through('y'), [(.004, .800), (0, .806), (0, SPINE - .006), (.004, SPINE)], 'rail', dens=1.15, longest=.5)
    side = sh.rounded([(2.02, .552), (2.02, .345), (2.30, .345), (2.95, .372), (3.24, .372), (3.24, .552), (2.985, .552), (2.950, .470), (2.300, .455), (2.262, .552)], (0, 0, .03, .03, 0, 0, .012, .03, .03, .012), 3); sh.prism(b, side, sh.through('x'), sh.soft_edge(-.066, .066, .008, seg=1), 'spine', dens=.9)
    for y in (2.62, 3.10): [plug(b, (s * .066, y, .412), (s, 0, 0), .020, .005, low=True, seg=7) for s in (1, -1)]
def lock(b):
    """The lock box: two steel walls with the claw between them, a bridge over it for the sight, the leaf that holds the bolt down."""
    z0, z1 = .552, .812; w = .108; f, r = .945, .300
    L = sh.rounded([(r, z0), (f, z0), (f, .690), (f - .020, .742), (f - .090, z1), (r + .115, z1), (r + .020, .710)], (0, 0, .02, .02, .03, .05, .05), 3); m = b.mark(); sh.prism(b, L, sh.through('x'), sh.soft_edge(-w, w, .010, seg=1), 'lock', dens=1.25)
    cut(b, m, lambda t: sh.box(t, (-.052, .800, .693), (.052, 1.10, .762), 'lockin', 0, 'x', dens=.6), lambda t: sh.box(t, (-.0355, .905, .75), (.0355, 1.10, .90), 'lockin', 0, 'x', dens=.6))
    for s in (1, -1):                                                   # the claw: two hooks that hold the string on both sides of the bolt's end
        sh.prism(b, sh.rounded([(.850, .698), (.965, .698), (1.004, .712), (1.012, .748), (.998, .760), (.985, .744), (.962, .745), (.930, .758), (.850, .756)], 0), sh.through('x', s * .042), [(0, -.0075), (0, .0075)], 'claw', dens=1.2)
    way = [(.800, z1 - .001), (.905, z1 + .004), (1.00, .800), (1.20, .768), (1.34, .7585), (1.420, .766)]; sh.sweep(b, way, [.022, .022, .018, .014, .013, .013], .0045, .0012, 'leaf', caps=(True, True), dens=1.2); plug(b, (0, .850, z1 + .006), UP, .018, .006)
    for y, z, q in ((.400, .650, .019), (.855, .650, .019)): [plug(b, (s * w, y, z), (s, 0, 0), q, .006, low=True) for s in (1, -1)]
    # the safety: a lever on each side
    m = b.mark(); sh.turned(b, [(-.003, .030), (.010, .030), (.014, .026)], 'safety', (w, .690, .688), RIGHT, 9, caps=(False, True), dens=1.2); sh.prism(b, sh.rounded([(.700, .702), (.690, .668), (.610, .700), (.585, .728), (.600, .745), (.640, .735)], 0), sh.through('x'), [(0, w + .004), (0, w + .018), (.004, w + .022)], 'safety', dens=1.2, caps=(False, True)); sh.mirror(b, m)
    sh.prism(b, sh.rounded([(-.030, z1 - .002), (.030, z1 - .002), (.044, z1 + .026), (-.044, z1 + .026)], 0), sh.through('y'), sh.soft_edge(.440, .760, .004, seg=1), 'dovetail', dens=1.1)          # what the sight is clamped to
    # the guard under it
    q = smooth_line([(.300, .150), (.330, .040), (.420, -.040), (.560, -.058), (.690, -.010), (.755, .085), (.790, .200)], 12); u = np.linspace(-1, 1, 12); sh.sweep(b, q, .044 - .010 * (1 - np.abs(u)), .0135 + .012 * np.abs(u) ** 3, .005, 'guard', caps=(False, False), dens=1.0)
    sh.box(b, (-.046, .330, .170), (.046, .860, .2010), 'guard', .005, 'z', r=.03, seg=1, dens=.6)

# ── the riser: what carries the limbs ────────────────────────────────────────
D2, N2 = A3(math.cos(ANGLE), -math.sin(ANGLE)), A3(math.sin(ANGLE), math.cos(ANGLE))
at_limb = lambda s, t: ROOT + D2 * s + N2 * t
def riser(b):
    q = lambda s, t: tuple(at_limb(s, t)); R = [(.0, 3.485), (.110, 3.485), (.175, 3.440), q(.05, .070), q(.250, .070), q(.262, -.070), q(.10, -.078), (.150, 3.170), (.105, 3.060)]; L = np.array(R + [(-x, y) for x, y in R[::-1][:-1]]); m = b.mark()
    pocket = sh.rounded([(.120, 3.395), (.120, 3.235), (.185, 3.255), (.205, 3.345)], .018, 2); sh.prism(b, sh.rounded(L, .012, 2), sh.through('z'), sh.soft_edge(.400, .5850, .014, seg=1), 'riser', dens=.95, longest=.8)
    for s in (1, -1):
        k = b.mark(); T = lambda a, c, h, s=s: A3(s * at_limb(a, h)[0], at_limb(a, h)[1], c)
        E = sh.rounded([(-.090, .500), (.150, .500), (.278, .560), (.278, .806), (.235, .836), (.010, .836), (-.090, .770)], (0, .03, .03, .02, .03, .04, .03), 2); sh.prism(b, E, T, sh.soft_edge(-.076, .080, .014, seg=1), 'pocket', dens=1.1)
        for a, z in ((.105, .625), (.105, .755)): plug(b, T(a, z, .080), (s * N2[0], N2[1], 0), .030, .014, 'bolthead', 9); plug(b, T(a, z, -.076), (-s * N2[0], -N2[1], 0), .022, .008, 'bolthead', 7, low=True)
    # the stirrup, with a sleeve of rubber where the boot presses
    way = sh.spline([(.268, 3.300), (.272, 3.420), (.300, 3.620), (.372, 3.860), (.372, 4.040), (.290, 4.165), (.150, 4.205), (0, 4.212)], 13); P = np.r_[way, (way[:-1] * [-1, 1])[::-1]]; sh.tube(b, [(x, y, .500 - .03 * (y - 3.3)) for x, y in P], .0300, 'stirrup', 6, caps=(False, False), dens=.9, up=(0, 0, 1))
    k = np.abs(P[:, 0]) < .335; k &= P[:, 1] > 4.08; Q = P[k]; Q = np.r_[[Q[0] + (Q[0] - Q[1]) * .001], Q]; sh.tube(b, [(x, y, .500 - .03 * (y - 3.3)) for x, y in P[k]], .0410, 'sleeve', 8, dens=.9, up=(0, 0, 1))
def ribbon(b):
    """A strip of the tape hunters tie to trees to find their way back, knotted to the stirrup."""
    c = A3(-.374, 3.950, .482); sh.turned(b, [(-.040, .036), (-.022, .044), (.022, .044), (.040, .036)], 'ribbon', c, FRONT, 7, caps=(True, True), dens=.9)
    for k, (d, l) in enumerate(((A3(-.30, .24, -.93), .30), (A3(-.12, -.42, -.90), .23))):
        d /= np.linalg.norm(d); w = np.cross(d, A3(1, .3 - .6 * k, 0)); w /= np.linalg.norm(w); n = np.cross(d, w); R = [c + A3(-.02, 0, -.02) + d * q * l + n * .022 * math.sin(q * 5.5 + k) for q in np.linspace(0, 1, 5)]; W = [.018, .030, .034, .033, .034]
        sh.grid(b, [[p - w * q - n * .0035, p + w * q - n * .0035, p + w * q + n * .0035, p - w * q + n * .0035] for p, q in zip(R, W)], 'ribbon', dens=.9); sh.cap(b, range(len(b.v) - 4, len(b.v)), 'ribbon', d, .5)
def front_sight(b):
    """A hood on two legs over the bolt's way, three pins in it with a bead of colored fiber at each end."""
    y = 3.300; c = (0, y, RIDGE); a = np.arange(20) * 2 * np.pi / 20 - np.pi / 2; R = lambda r, q: [(r * math.cos(t), q, RIDGE + r * math.sin(t)) for t in a]; ro, ri, d = .120, .103, .064
    sh.grid(b, [R(ri, y - d), R(ro - .004, y - d), R(ro, y - d + .004), R(ro, y + d - .004), R(ro - .004, y + d), R(ri, y + d), R(ri, y - d)], ['hood'] * 5 + ['hoodin'], dens=1.0, parts=[(0, 10, 1.0), (10, 20, 1.0)])
    for s in (1, -1): sh.prism(b, np.array([(.128, .815), (.176, .815), (.158, .880), (.104, .985), (.078, .966), (.112, .880)]) * [s, 1], sh.through('y', y), sh.soft_edge(-.034, .034, .004, seg=1), 'leg', dens=1.0)
    for i, (z, pid) in enumerate(PINS): sh.tube(b, [(.112, y, z - .002), (.004, y, z)], .0052, 'pinrod', 4, caps=(False, False), dens=.8); sh.turned(b, [(-.036, .0095), (-.030, .0130), (.014, .0130)], pid, (0, y, z), FRONT, 6, dens=1.2)
PINS = ((RIDGE, 'fibergreen'), (RIDGE - .036, 'fiberyellow'), (RIDGE - .072, 'fiberred'))

# ── limbs, wheels and string ─────────────────────────────────────────────────
def way(state, s):
    """Where the middle of a limb is at s, and which way it looks there (its angle)."""
    s = np.asarray(s, float); q = np.linspace(-.1, LIMB + .2, 1301); a = ANGLE + BEND[state] * np.clip((q - .24) / (LIMB - .24), 0, 1.1); st = q[1] - q[0]; x = np.cumsum(np.cos(a)) * st; y = -np.cumsum(np.sin(a)) * st; x -= np.interp(0, q, x); y -= np.interp(0, q, y); return ROOT[0] + np.interp(s, q, x), ROOT[1] + np.interp(s, q, y), np.interp(s, q, a)
def bent(state, side=1):
    def f(p): x, y, a = way(state, p[0]); return A3(side * (x + math.sin(a) * p[1]), y + math.cos(a) * p[1], p[2])
    return f
def axle(state): x, y, _ = way(state, AXLE); return A3(x, y)
def wheel(state): a, r = OFF[state]; return axle(state) + r * A3(math.cos(a), math.sin(a))
TW = {}
def limbs(name, state):
    o = sh.Obj(name)
    for side in (1, -1):
        m = o.mark()
        with TW.setdefault(('limb', side), sh.Twins()):
            sec = lambda s, h, t, e=.007: [(s, -t + e, LZ - h), (s, t - e, LZ - h), (s, t, LZ - h + e), (s, t, LZ + h - e), (s, t - e, LZ + h), (s, -t + e, LZ + h), (s, -t, LZ + h - e), (s, -t, LZ - h + e)]
            ss = np.r_[.20, .26, np.linspace(.38, 1.16, 7)]; h = lambda s: np.interp(s, [.2, .5, .95, 1.16], [.108, .098, .090, .096]); t = lambda s: np.interp(s, [.2, 1.16], [.0430, .0300]); I = sh.grid(o, [sec(s, h(s), t(s)) for s in ss], 'limb', dens=1.25, parts=[(0, 2, 1.25), (2, 4, 1.25), (4, 6, 1.25), (6, 8, 1.25)]); sh.cap(o, I[-1], 'limbend', (1, 0, 0), .8)
            for z0, z1 in ((LZ - .096, LZ - .064), (LZ + .064, LZ + .096)):          # the fork the wheel turns in
                c = [(1.16, .030), (1.33, .0285), (1.415, .036), (1.450, .040), (1.488, .032), (1.503, .0)]; P = np.array(c[:-1] + [c[-1]] + [(s, -t_) for s, t_ in c[:-1][::-1]]); sh.prism(o, P, lambda a, b_, z: A3(a, b_, z), [(0, z0), (0, z1)], 'fork', dens=1.0)
        sh.moved(o, m, bent(state, side))
        if side < 0: flip(o, m)
        A_ = axle(state) * [side, 1]; C = wheel(state) * [side, 1]; m = o.mark()
        with TW.setdefault('axle', sh.Twins()): sh.turned(o, [(.094, .0165), (.112, .0165), (.118, .011)], 'axle', (*A_, LZ), UP, 7, caps=(False, True), dens=1.0); sh.turned(o, [(.094, .0165), (.112, .0165), (.118, .011)], 'axle', (*A_, LZ), DOWN, 7, caps=(False, True), dens=1.0)
        with TW.setdefault('wheel', sh.Twins()):
            base = np.array(OFF[state][0]); F = lambda a, b_, z: A3(side * (a * math.cos(base) - b_ * math.sin(base)) + C[0], a * math.sin(base) + b_ * math.cos(base) + C[1], z)
            holes = [sh.Hole(sh.circle(.044, 7, q) + (.122 * math.cos(q) - .012, .122 * math.sin(q)), 0, None, 'wheelhole', dens=.4) for q in np.radians([-20, 90, 200, 270])[[0, 1, 2]]]
            z = STRING; sh.prism(o, sh.circle(CAM, 18), F, [(0, z - .025), (.026, z - .005), (.026, z + .005), (0, z + .025)], 'wheel', holes, dens=1.0, longest=2)
            sh.prism(o, sh.circle(.112, 12) + (-.030, 0), F, [(0, z - .086), (.016, z - .066), (.016, z - .056), (0, z - .036), (0, z - .023)], 'wheel2', dens=.8, caps=(True, False), longest=2)
    return o
def flip(o, since):
    """Mirrored through a place function, the faces look inward: turn them round."""
    for i in range(since[1], len(o.f)): o.f[i].reverse(); o.uv[i].reverse()
def string(name, state):
    """The twisted cord with its winding of thread in the middle and at the ends; under it two steel cables that cross in the window under the rail."""
    o = sh.Obj(name); C = wheel(state); r = CAM - .020; p = A3(0, LATCH) if state == 'drawn' else A3(0, C[1] - r)
    d = C - p; L = np.linalg.norm(d); th = math.atan2(d[1], d[0]) - (math.asin(r / L) if state == 'drawn' else math.atan2(d[1], d[0])); e = p + A3(math.cos(th), math.sin(th)) * (math.sqrt(L * L - r * r) if state == 'drawn' else C[0]); a0 = math.atan2(*(e - C)[::-1]); u = A3(math.cos(th), math.sin(th)); z = STRING
    arc = [C + r * A3(math.cos(a0 + q), math.sin(a0 + q)) for q in np.radians([28, 62, 100, 140])]
    if state == 'drawn': start = [A3(0, LATCH - .003), A3(.030, LATCH - .001), A3(.062, LATCH + .024)]; k = np.dot(start[-1] - p, u)
    else: start = [A3(0, p[1]), A3(.03, p[1]), A3(.062, p[1])]; k = .062
    long = np.dot(e - p, u); on = lambda s: p + u * s
    main = start + [on(.36), on((.36 + long - .34) / 2), on(long - .34), on(long - .10), e] + arc; P3 = lambda q, s: [(s * x, y, z) for x, y in q]; end = [on(long - .34), on(long - .10), e, arc[0]]; mid = start + [on(.20), on(.36)]
    TT = [sh.Twins() for _ in range(3)]
    for s in (1, -1):
        with TT[0]: sh.tube(o, P3(main[3:], s), .0170, 'cord', 6, caps=(False, True), dens=.9, up=(0, 0, 1), longest=1.0)
        with TT[1]: sh.tube(o, P3(mid, s), .0235, 'serving', 6, caps=(False, True), dens=1.0, up=(0, 0, 1)); sh.tube(o, P3(end, s), .0215, 'serving', 6, caps=(True, True), dens=.9, up=(0, 0, 1))
        A_ = axle(state); y = C[1] - .10; c2 = [(s * C[0], C[1] - .128, z - .056), (s * (C[0] - .18), C[1] - .124 , z - .066), (s * .16, y + .012 * s, .520), (-s * .16, y + .02 * s, .512), (-s * (A_[0] - .02), A_[1] + .012, .640)]
        with TT[2]: sh.tube(o, c2, .0095, 'cable', 5, caps=(False, False), dens=.7, up=(0, 0, 1), longest=1.2)
    sh.box(o, (-.090, C[1] - .160, .4900), (.090, C[1] - .030, .5440), 'slide', 0, 'x', r=.014, seg=1, dens=.9); return o

# ── bolts ────────────────────────────────────────────────────────────────────
def one_bolt(o, F, long, seg, head=True, light=False):
    """A bolt along F's first axis: F(along, side, up) -> point. Its end (the nock), three vanes, the shaft, the head."""
    ax = F(1, 0, 0) - F(0, 0, 0); up = F(0, 0, 1) - F(0, 0, 0); T = lambda line, pid, sg, **kw: sh.turned(o, line, pid, F(0, 0, 0), ax, sg, up=up, **kw); r = SHAFT; body = long - (.330 if head else .30)
    T([(.0, r * .74), (.014, r * .94), (.064, r * .98)] if light else [(.0, r * .62), (.012, r * .92), (.052, r * .98), (.058, r * .80), (.066, r * .80)], 'nock', seg, caps=(True, False), dens=1.0); T([(.064, r), (.440, r)], 'shaftwrap', seg, caps=(True, False), dens=1.0); T([(.440, r), (body, r)], 'shaft', seg, caps=(False, False), dens=.9)
    for i, deg in enumerate((-90, 30, 150)):
        c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg)); V = lambda a, b, h, c=c, s=s: F(a, c * b - s * h, s * b + c * h)
        root = r * .72; pts = [(.085, root), (.085, r + .058), (.115, r + .078), (.170, r + .076), (.300, r + .034), (.390, root)]; pts = pts if not light else [pts[0], pts[1], pts[2], pts[4], pts[5]]; sh.prism(o, pts, V, [(0, -.0040), (0, .0040)], 'vanedark' if i == 0 else 'vane', dens=1.0)
    if head:
        T([(body - .004, r), (body + .030, r * 1.06), (body + .036, r * .92), (body + .200, r * .74), (long, .0015)], ['insert', 'insert', 'ferrule', 'point'], seg, caps=(False, False), dens=1.1)
        for deg in (90, 210, 330):
            c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg)); V = lambda a, b, h, c=c, s=s: F(a, c * b - s * h, s * b + c * h); sh.prism(o, [(body + .045, r * .6), (body + .050, .102), (body + .235, r * .55)], V, [(0, -.0032), (0, .0032)], 'blade', [sh.Hole([(body + .072, r + .012), (body + .076, .074), (body + .150, r + .012)], 0, None, 'blade')], dens=1.2)
def arrow():
    o = sh.Obj('Arrow', at=(0, LATCH, STRING), slides=(0, 1, 0), far=1.6); F = lambda a, x, z: A3(x, LATCH + .005 + a, STRING + z); one_bolt(o, F, TIP - LATCH - .005, 9); o.moves['handle'] = [.0, 2.3, STRING + .02]; return o
QZ, QY, QYAW = .175, 2.925, 0.0
def quiver():
    """Four spare bolts across the gun under its limbs: their heads in a hood at the right, their shafts pressed into rubber at the left."""
    o = sh.Obj('Quiver'); T = [sh.Twins(), sh.Twins()]; m = o.mark(); ys = (-.225, -.075, .075, .225); zs = (.012, 0, 0, .012); x0 = -1.390
    for y, z in zip(ys, zs):
        with T[0]: one_bolt(o, lambda a, s, u, y=y, z=z: A3(x0 + a, y - s, z + u), 2.55, 6, head=False, light=True)
    hood = sh.rounded([(-.315, -.075), (.315, -.075), (.330, .030), (.270, .098), (-.270, .098), (-.330, .030)], (.05, .05, .04, .05, .05, .04), 3); sh.prism(o, hood, lambda a, b_, h: A3(h, a, b_), [(.014, .640), (.0, .650), (0, .690), (.012, .698), (.012, 1.085), (.034, 1.150), (.060, 1.166)], 'hood2', dens=.95, longest=.8)
    comb = []
    for y, z in zip(ys, zs): comb += [(y - .046, .046 + z), (y - .034, .010 + z), (y - .018, -.022 + z), (y + .018, -.022 + z), (y + .034, .010 + z), (y + .046, .046 + z)]
    sh.prism(o, np.array([(-.315, -.050), (-.315, .046)] + comb + [(.315, .046), (.315, -.050)])[::-1], lambda a, b_, h: A3(h, a, b_), [(0, -.560), (0, -.440)], 'gripper', dens=.9)
    sh.box(o, (-.600, -.062, -.078), (.700, .062, -.046), 'qbar', .006, 'z', r=.02, seg=1, dens=.8); sh.prism(o, sh.rounded([(-.060, -.050), (.060, -.050), (.052, .175), (-.052, .175)], .008, 2), sh.through('y'), sh.soft_edge(-.052, .052, .006, seg=1), 'qarm', dens=.9)
    sh.moved(o, m, lambda p: sh.turn_about((0, 0, 0), (0, 0, 1), QYAW)[:3, :3] @ p + A3(0, QY, QZ)); sh.turned(o, [(.050, .028), (.070, .028), (.071, .040), (.110, .040)], 'knob', (0, QY, QZ + .118), BACK, 10, caps=(False, True), dens=1.0); return o

# ── the sight and the trigger ────────────────────────────────────────────────
def sight():
    """A ring to look through on a foot that is clamped to the lock box."""
    o = sh.Obj('Sight'); y = REAR; a = np.arange(20) * 2 * np.pi / 20 - np.pi / 2; R = lambda r, q: [(r * math.cos(t), q, RIDGE + r * math.sin(t)) for t in a]; ro, ri = .094, .071
    sh.grid(o, [R(ri, y - .012), R(ri + .008, y - .022), R(ro - .004, y - .022), R(ro, y - .017), R(ro, y + .022), R(ri, y + .022), R(ri, y - .012)], ['ring'] * 5 + ['ringin'], dens=1.2, parts=[(0, 10, 1.2), (10, 20, 1.2)])
    sh.prism(o, [(-.066, .8145), (.066, .8145), (.070, .824), (.070, .872), (.056, .884), (-.056, .884), (-.070, .872), (-.070, .824)], sh.through('y'), sh.soft_edge(y - .110, y + .100, .007, seg=1), 'foot', dens=1.2)
    sh.prism(o, sh.rounded([(y - .060, .880), (y + .052, .880), (y + .024, .962), (y - .018, .962)], (0, 0, .01, .01), 2), sh.through('x'), sh.soft_edge(-.034, .034, .005, seg=1), 'post', dens=1.2)
    sh.turned(o, [(.066, .021), (.080, .021), (.081, .030), (.112, .030), (.117, .024)], 'drum', (0, y - .005, .846), RIGHT, 12, caps=(False, True), dens=1.3); plug(o, (-.070, y + .055, .846), LEFT, .015, .012, 'drum', 7, low=True); plug(o, (-.070, y - .065, .846), LEFT, .015, .012, 'drum', 7, low=True); return o
def trigger():
    t = sh.Obj('Trigger', at=(0, .500, .200), turns=(1, 0, 0), degrees=-12); q = smooth_line([(.500, .215), (.500, .150), (.488, .085), (.500, .030), (.532, -.004)], 9); sh.sweep(t, q, .0270, np.linspace(.0200, .0100, 9), .004, 'trigger', dens=1.4, caps=(False, True)); return t

def body():
    b = sh.Obj('Body'); stock(b); rail(b); lock(b); riser(b); ribbon(b); front_sight(b); return b
def shape(folder=None):
    HEADS.clear(); TW.clear(); G = sh.begin(folder or os.path.join(HERE, 'final'), NAME, CLASS); body(); limbs('Limbs', 'drawn'); limbs('LimbsShot', 'shot'); string('String', 'drawn'); string('StringShot', 'shot'); arrow(); trigger(); sight(); quiver(); return G

R4 = lambda *p: [round(float(q), 4) for q in p]
SHOT = ('LimbsShot', 'StringShot'); DRAWN = ('Limbs', 'String', 'Arrow')
POINTS = dict(Grip=(0, 0, 0), Muzzle=R4(0, TIP + .01, STRING), Sight=R4(0, REAR, RIDGE), Support=R4(0, 1.62, -.02))
ALONE = ('Limbs', 'LimbsShot', 'String', 'StringShot', 'Arrow', 'Trigger', 'Sight', 'Quiver')
MORE = {'always': [dict(at=R4(0, 3.262, z), along=[0, 1, 0], size=[.050, .0245], color=c, shape='rod', piece='Body') for (z, _), c in zip(PINS, ('green', 'yellow', 'red'))], 'states': {'drawn': list(DRAWN), 'shot': list(SHOT)}, 'latch': R4(0, LATCH, STRING), 'rest': R4(0, wheel('shot')[1] - CAM + .02, STRING), 'nock': R4(0, 2.3, STRING + .10)}
CAMS = {   # name: (eye, looks at, focal length), in the gun's own studs
    'hero': ((7.4, 8.6, 4.6), (0, 1.65, .22), 58), 'right': ((25, 1.30, 1.3), (0, 1.30, .26), 128), 'left': ((-25, 1.30, 1.3), (0, 1.30, .26), 128), 'back34': ((-5.4, -5.2, 4.3), (0, 1.55, .25), 48), 'top': ((0, 1.29, 24), (0, 1.30, 0), 110), 'close': ((2.4, -.75, 2.3), (0, .95, .50), 50), 'closeleft': ((-2.6, -.4, 2.1), (0, 1.0, .5), 50),
    'front': ((2.7, 6.9, 2.3), (0, 3.0, .50), 52), 'tip': ((3.7, .9, 2.4), (1.2, 2.7, .62), 62), 'butt': ((-3.0, -3.6, 1.3), (0, -.5, .15), 52), 'under': ((3.0, 4.6, -2.6), (0, 1.9, .3), 48), 'flank': ((5.0, .5, .9), (0, .45, .25), 62), 'lflank': ((-5.0, .5, .9), (0, .45, .25), 62), 'quiver': ((-3.4, .3, 1.7), (-.5, 2.9, .25), 56), 'eye': ((-.6, -1.2, 1.7), (0, 1.1, .75), 50), 'fore': ((-3.6, 2.6, 1.0), (0, 1.5, .40), 56)}
