"""can.py: the shape of the gas can. Pressed steel, two halves welded together round the middle, a foot, a strap, three
bars to carry it by, a spout with a ribbed cap that hangs on a cord. In studs; x as in the game, y toward the reader (the
game's -Z), z up; 0, 0, 0 is its middle, 0.8 over the floor it stands on."""
import math
import numpy as np, shape as sh
from shape import grid, cap, circle, rect, rounded, soft_edge, through, prism, turned, tube, box, look_frame, Twins, screw
A = lambda *q: np.asarray(q, float)
W, D, LOW, TOP, R = .545, .25, -.765, .655, .08                      # half width, half depth, bottom, top, how round the long edges are
SLANT = (A(.545, .47), A(.20, .655))                                # the shoulder the spout stands on
AXIS = A(.4695, 0, .8829); BASE = A(.336, 0, .582)                  # which way the spout looks, and where it leaves the shoulder
spout = lambda s, a=0, b=0: BASE + AXIS * s + A(-AXIS[2], 0, AXIS[0]) * a + A(0, b, 0)
OUT = rounded([(-W, LOW), (W, LOW), SLANT[0], SLANT[1], (-W, TOP)], (.12, .12, .10, .10, .11), 6)
# The pressed fields between the arms of the X: a frame round them, HW x HH from MID.
MID, HW, HH, ARM, DEEP = A(0, -.185), .415, .445, .060, .026


def fields():
    a = math.atan2(HH, HW); e, f, u, v = ARM / math.sin(a), ARM / math.cos(a), HW, HH      # along the top, along the sides
    T = [[(-u + e, v), (0, f), (u - e, v)], [(-u + e, -v), (u - e, -v), (0, -f)], [(-u, -v + f), (-e, 0), (-u, v - f)], [(u, -v + f), (u, v - f), (e, 0)]]
    return [rounded(np.asarray(t, float) + MID, .040, 5) for t in T]


FIELDS = fields()
DENTS = [((-.50, .24, -.70), (.55, -.62, .55), .050, .15), ((.20, .25, -.47), (0, -1, 0), .026, .17), ((-.36, .25, .05), (0, -1, 0), .016, .12), ((-.18, -.25, -.02), (0, 1, 0), .034, .20), ((.56, .03, -.28), (-1, 0, 0), .034, .15), ((-.54, .08, .56), (.7, 0, -.7), .030, .13),
         ((-.56, -.05, -.10), (1, 0, 0), .018, .18), ((.48, -.24, -.66), (-.6, .5, .4), .030, .13)]


def dented(p):
    for c, d, deep, r in DENTS: p = p + A(*d) / np.linalg.norm(d) * deep * math.exp(-((p - A(*c)) ** 2).sum() / r ** 2)
    return p


def filled(L, most=.17):
    """An outline with more points on its long sides, so that a dent finds something to bend."""
    out = []
    for p, q in zip(L, np.roll(L, -1, 0)): n = max(1, int(math.ceil(np.linalg.norm(q - p) / most))); out += [p + (q - p) * i / n for i in range(n)]
    return np.array(out)


def half(o, s):
    """One half of the shell, from the weld outward: s = 1 the front, -1 the back."""
    from mathutils import Vector, geometry
    L = filled(OUT); K = len(L); m = sh.inward_normals(L); put = lambda P, y: [(p[0], s * y, p[1]) for p in P]
    grid(o, [put(L, 0), put(L, D - R)], 'side', parts=[(i, j, .80 if s > 0 else .74) for i, j in zip(np.linspace(0, K, 5).round().astype(int), np.linspace(0, K, 5).round().astype(int)[1:])], out=None)
    first = len(o.v) - K; levels = [(R * (1 - math.cos(t)), D - R + R * math.sin(t)) for t in np.linspace(0, math.pi / 2, 5)]; rings = [np.arange(first, first + K)] + [o.add(put(L + m * i, y)) for i, y in levels[1:]]
    # round the edge and over the face in one piece of the picture
    k = sh.island(1.10 if s > 0 else 1.0); IN = L + m * R; arc = R * math.pi / 2; far = lambda r: arc * (1 - r / 4); uv = lambda P: [(-s * p[0], p[1]) for p in P]; pid = 'panel' if s > 0 else 'panelback'
    def add(ix, u):
        n = sh.normal_of([o.v[i] for i in ix]); c = np.mean([o.v[i] for i in ix], 0); look = A(0, s, 0) + .8 * A(c[0] * .4, 0, c[2] * .4) * (abs(c[1]) < D - .003)
        if n @ look < 0: ix, u = ix[::-1], u[::-1]
        o.face(ix, u, k, pid)
    for r in range(4):
        a, b = uv(IN - m * far(r)), uv(IN - m * far(r + 1))
        for i in range(K): j = (i + 1) % K; add([rings[r][i], rings[r][j], rings[r + 1][j], rings[r + 1][i]], [a[i], a[j], b[j], b[i]])
    # the face: everything on it in one net of triangles
    P, E, H, I = [tuple(p) for p in IN], [(i, (i + 1) % K) for i in range(K)], [D] * K, list(rings[4])
    for F in FIELDS:
        n = sh.inward_normals(F)
        for ins, h in ((0, 0), (.009, .30), (.024, .86), (.034, 1.0)): i0, N = len(P), len(F); P += [tuple(p) for p in F + n * ins]; H += [D - DEEP * h] * N; E += [(i0 + i, i0 + (i + 1) % N) for i in range(N)]
    from marks import field
    for x in np.arange(-.42, .44, .105):
        for z in np.arange(-.63, .56, .105):
            q = A(x, z); d = [float(field(F, np.array([[x]]), np.array([[z]]))[0, 0]) for F in FIELDS]; e = float(field(IN, np.array([[x]]), np.array([[z]]))[0, 0])
            if e < .035 or any(-.018 < c < .055 for c in d): continue
            P.append((x, z)); H.append(D - DEEP * (max(d) > 0))
    v, _, f, src, _, _ = geometry.delaunay_2d_cdt([Vector(p) for p in P], E, [], 0, 1e-6, True); at = []
    for i, q in enumerate(v): j = src[i][0]; at.append(I[j] if j < K else o.add([(P[j][0], s * H[j], P[j][1])])[0])
    for t in f: u = uv([v[i] for i in t]); add([at[i] for i in t], u)


def ring_round(o, L, hold, levels, pid, dens=1.0, cuts=4):
    """A band round the can, open toward it: levels (how far outside its outline, height), hold: how far it reaches into the can."""
    m = sh.inward_normals(L); G = [[(*(p - n * q), z) for p, n in zip(L, m)] for q, z in [(-hold, levels[0][1]), *levels, (-hold, levels[-1][1])]]; K = len(L); c = np.linspace(0, K, cuts + 1).round().astype(int); grid(o, G, pid, parts=[(a, b, dens) for a, b in zip(c, c[1:])])


def body(o):
    k = o.mark(); half(o, 1); half(o, -1)
    L = filled(OUT); m = sh.inward_normals(L); K = len(L); c = np.linspace(0, K, 5).round().astype(int)
    grid(o, [[(p[0], y, p[1]) for p in L - m * q] for q, y in ((-.006, .018), (.019, .011), (.019, -.011), (-.006, -.018))], 'weld', parts=[(a, b, .8) for a, b in zip(c, c[1:])])
    sh.moved(o, k, dented)
    # what it stands on: a shallow tray
    k = o.mark(); prism(o, filled(rect(1.142, .534, .100, 5), .2), through('z'), soft_edge(-.800, -.700, .016), 'foot', dens=.8, longest=1.0); sh.moved(o, k, lambda p: p + (dented(p) - p) * .75 if p[2] > -.79 else p)
    # the rubber the glowing band lies on, and the clamp that holds both
    ring_round(o, rect(1.128, .509, .092, 5), .04, [(0, .288), (.006, .294), (.006, .426), (0, .432)], 'strap', .8)
    box(o, (-.606, -.052, .292), (-.560, .052, .428), 'clamp', .008, 'x', dens=1.0); screw(o, (-.606, 0, .360), (-1, 0, 0), .026, 25, h=.010, slot=.0055, deep=.008, seg=10, pid='screw')
    # three bars to carry it by, each with a sleeve
    side = [(-.462, .62), (-.460, .735), (-.440, .806), (-.396, .848), (-.330, .860), (.030, .860), (.082, .848), (.122, .806), (.140, .735), (.142, .62)]
    for y in (.15, 0, -.15):
        tube(o, [(x, y, z) for x, z in side], .034, 'bar', 8, dens=.8, longest=2, caps=(False, False))
        turned(o, [(-.150 - .038, .034), (-.180, .045), (.180, .045), (.188, .034)], 'grip', (-.150, y, .860), (1, 0, 0), 12, caps=(False, False), dens=1.15)
    for x in (-.462, .142): box(o, (x - .058, -.205, .640), (x + .058, .205, .676), 'saddle', .010, 'z', r=.030, dens=.8)
    # the spout
    turned(o, [(-.04, .152), (.008, .152), (.020, .140), (.030, .118), (.150, .113), (.158, .128), (.182, .128), (.190, .113), (.30, .113)], 'neck', BASE, AXIS, 18, caps=(False, False), split=1, dens=.9)


def lid(o):
    rib = lambda a, s: 1.0 if s < .264 or s > .392 else (1.0 if int(round(a / 9)) % 2 else .925)
    turned(o, [(.245, .150), (.262, .162), (.272, .170), (.374, .170), (.386, .166), (.400, .148), (.400, .122), (.386, .112), (.386, .055), (.398, .046)], 'cap', BASE, AXIS, 40, caps=(True, True), flute=rib, turn=0, dens=1.1, cap_dens=1.0)
    # the cord: from an eye on the cap over the shoulder to the foot of the first bar
    c = spout(.320, .03, .168); tube(o, [c + A(-.022, -.012, 0), c + A(-.022, .026, 0), c + A(0, .040, 0), c + A(.022, .026, 0), c + A(.022, -.012, 0)], .010, 'eye', 6, dens=.8, caps=(False, False))
    P = sh.spline([c + A(0, .024, .012), c + A(.020, .055, -.030), (.460, .262, .770), (.420, .305, .655), (.340, .302, .580), (.250, .292, .572), (.185, .262, .630), (.168, .215, .705), (.150, .188, .752), (.128, .172, .762)], 17); tube(o, P, .0145, 'cord', 6, dens=1.0, longest=3)
    for z, w in ((.748, .2), (.774, -.35)): a = np.arange(9) * 2 * math.pi / 9; tube(o, np.stack([.141 + .046 * np.cos(a), .15 + .046 * np.sin(a), z + .010 * np.sin(a + w)], 1), .0145, 'cord', 5, closed=True, dens=.8)
    tube(o, [(.150, .190, .752), (.178, .216, .735), (.188, .226, .700), (.186, .224, .668)], (.0145, .0145, .0145, .018), 'cord', 5, dens=.9)


def band(o): ring_round(o, rect(1.150, .530, .099, 5), .055, [(-.007, .310), (0, .317), (0, .403), (-.007, .410)], 'glow', .15)
