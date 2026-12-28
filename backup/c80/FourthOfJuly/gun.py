"""gun.py: the shape of the FourthOfJuly, a firework tube somebody built on a porch: a rolled steel pipe with one big red rocket in it. A prop for a video game: the outside only.

Studs. Muzzle +Y, top +Z, right side +X, (0, 0, 0) = the middle of the closed hand. Its proportions are read off the icon of its pass, in tube radii (R) from the black ring:
the mouth 5.95 before it, the point of the cone 8.1, the star at 5.0 and 1.4 high, the band 2.7 to 4.4, the front grip at 1.8, the crackers' knot at 1.05, the balls at -1.65, the back end at -3.2.
Body (tube, band, collar, grips, straps, balls, sparklers, ribbons) · Mag (the red rocket in the tube) · Crackers (they swing from their knot) · Trigger · Spare1, Spare2, Spare3 (the small rockets on the back)."""
import sys, os, math
HERE = os.path.dirname(os.path.abspath(__file__))
for up in (('..', '..'), ('..', '..', '..')):
    if os.path.exists(os.path.join(HERE, *up, 'kit', 'shape.py')): sys.path.insert(0, os.path.join(HERE, *up, 'kit'))
import numpy as np, shape as sh
NAME, CLASS = 'FourthOfJuly', 'Launcher'
UP, DOWN, BACK, FRONT, RIGHT, LEFT = (0, 0, 1), (0, 0, -1), (0, -1, 0), (0, 1, 0), (1, 0, 0), (-1, 0, 0)
A3 = lambda *q: np.array(q, float)

# ── the numbers everything hangs on ──────────────────────────────────────────
R = .300                                             # the tube
Z = .640                                             # its middle, over the hand
RING = .870                                          # the black ring between tube and collar
U = lambda q: RING + R * q                           # a place read off the icon, in radii from that ring
MOUTH = U(5.95)                                      # 2.655
TIP = U(8.09)                                        # 3.297, the point of the cone
C, TAIL = .326, -.095                                # the collar and its back end
BORE = .272                                          # the tube inside
STAR = U(5.0)                                        # the front sight
AIM = Z + R + .235                                   # the line of sight: the star's upper point
STRAPS = (.625, .155)                                # two leather straps round the collar
BALLS = .385                                         # the three painted balls between them
CLIPS = (-60, 4, 124, 188)                           # where the four clips in the mouth begin, in degrees
KNOT = (.318, U(1.05), Z - .075)                     # where the crackers hang
AXIS = (0, 0, Z)
on = lambda y, deg, r: A3(r * math.cos(math.radians(deg)), y, Z + r * math.sin(math.radians(deg)))        # a place round the tube: 0 = right, 90 = up, 180 = left

# ── small tools ──────────────────────────────────────────────────────────────
def hull(P):
    """The line a strap takes round points in a plane."""
    P = sorted(map(tuple, np.round(P, 6))); cr = lambda o, a, b: (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0]); out = []
    for S in (P, P[::-1]):
        h = []
        for p in S:
            while len(h) > 1 and cr(h[-2], h[-1], p) <= 0: h.pop()
            h.append(p)
        out += h[:-1]
    return np.array(out)
def round_(circles, grow, n):
    """The same round circles (x, z, r), grown by the strap's half thickness; n points, close together where it bends."""
    t = np.arange(72) * np.pi / 36; H = hull(np.concatenate([np.stack([x + (r + grow) * np.cos(t), z + (r + grow) * np.sin(t)], 1) for x, z, r in circles])); return sh.resample(H, n, closed=True)
def band(o, P, wide, thick, pid, normal, closed=False, dens=1.0, caps=(True, True), longest=2.6):
    """A flat strap along a line in space. normal: which way its face looks at the start."""
    r = wide / 2 / math.cos(math.pi / 4); return sh.tube(o, P, r, pid, 4, closed, caps, dens, thick / wide, normal, longest)
def rocket(o, base, way, side, r, long, cone, stick, names, seg=12, fuse=True):
    """A small rocket. base: the middle of its lower end, way: where it points, side: where its stick is tied on. names: of paper, cone, end, stick, tape."""
    f = sh.look_frame(base, way, side); paper, tip, end, wood, tape = names; w = A3(*way) / np.linalg.norm(way)
    sh.turned(o, [(0, r * .985), (.006, r), (long * .30, r), (long * .32, r * 1.035), (long * .40, r * 1.035), (long * .42, r), (long, r)], (paper, paper, tape, tape, tape, paper), base, way, seg, caps=(False, False), up=side)
    G = [[f(q * math.cos(a), q * math.sin(a), h) for a in np.arange(seg) * 2 * np.pi / seg + np.pi / 2] for q, h in ((r * .985, 0), (r * .80, .004), (r * .74, .026), (r * .34, .026), (r * .30, -.014), (r * .17, -.014))]; I = sh.grid(o, G, end, out=-w, plane=(f(1, 0, 0) - f(0, 0, 0), f(0, 1, 0) - f(0, 0, 0)), dens=1.2); sh.cap(o, I[-1], 'slot', -w, .5)
    sh.turned(o, [(long - .004, r * .9), (long - .004, r * 1.10), (long + .006, r * 1.13), (long + cone * .55, r * .60), (long + cone * .95, r * .13), (long + cone, r * .05)], tip, base, way, seg, caps=(False, True), up=side)
    s = r + .0085; band(o, [f(0, s, long * .55), f(0, s, -stick)], .017, .015, wood, f(0, 1, 0) - f(0, 0, 0))
    if fuse: sh.tube(o, sh.spline([f(0, 0, -.006), f(.004, -.012, -.040), f(-.006, -.034, -.062), f(.006, -.052, -.052)], 6), .0062, 'fuse', 4, caps=(False, True))

# ── the steel ────────────────────────────────────────────────────────────────
def tube(b):
    """Rolled out of sheet: a bead behind, two rolled rings before the band, a lip that was hammered round a mandrel."""
    bead = lambda y, w, h: [(y - w, R), (y - w * .55, R + h * .75), (y, R + h), (y + w * .55, R + h * .75), (y + w, R)]
    L = [(RING - .030, R - .004), (RING + .030, R - .004), (RING + .034, R)] + bead(U(1.58), .026, .0125); n0 = len(L)
    L += [(U(2.65), R), (U(4.45), R)]; n1 = len(L); L += bead(U(4.68), .026, .0140) + bead(U(4.93), .034, .0180) + [(U(5.12), R + .001)]; n2 = len(L); L += [(U(5.45), R + .001), (U(5.72), R + .002), (U(5.82), R + .008), (U(5.90), R + .0165), (U(5.945), R + .0205), (U(5.975), R + .0180), (U(5.985), R + .0095)]
    pid = ['tube'] * (n0 - 1) + ['tube'] + ['band'] + ['rolled'] * (n2 - n1) + ['hot'] * (len(L) - n2)
    sh.turned(b, L, pid[:len(L) - 1], AXIS, FRONT, 32, bore=[(U(5.980), R - .006), (U(5.93), BORE + .003), (U(5.80), BORE), (U(3.4), BORE), (RING + .06, BORE)], mouth_pid='lip', caps=(False, True), dens=1.0, bore_dens=.42, cap_dens=1.0)
    # the clips in the mouth the cone sits on: four pieces of a ring; above and below it is open
    T = sh.Twins()
    for lo in CLIPS:
        a = np.radians(np.linspace(lo, lo + 52, 6)); arc = np.r_[np.stack([np.cos(a), np.sin(a)], 1) * (BORE + .002), np.stack([np.cos(a), np.sin(a)], 1)[::-1] * .2390]
        with T: sh.prism(b, arc, lambda x, z, y: A3(x, y, Z + z), [(0, U(5.62)), (0, U(5.905)), (.004, U(5.930))], 'clip', dens=.9)
def gasket(b): sh.turned(b, [(RING - .034, .302), (RING - .030, .3185), (RING - .014, .3225), (RING + .006, .3185), (RING + .013, .3020)], 'gasket', AXIS, FRONT, 32, caps=(False, False), dens=.8)
def collar(b):
    f = RING - .034; sh.turned(b, [(f + .004, .310), (f, .3290), (f - .012, C + .009), (f - .040, C + .009), (f - .052, C), (f - .30, C), (.30, C), (.02, C), (-.040, C), (-.050, C + .0085), (-.080, C + .0085), (TAIL, C)][::-1], 'collar', AXIS, FRONT, 32, caps=(False, False), dens=1.0)
    # the lid that closes it behind: a rolled rim, a step, and what is painted on it
    sh.turned(b, [(-TAIL, C), (-TAIL + .004, C - .010), (-TAIL - .002, C - .022), (-TAIL - .020, C - .028), (-TAIL - .022, C - .060), (-TAIL - .016, C - .072), (-TAIL - .016, .02)], ['rim', 'rim', 'rim', 'lid', 'lid', 'lid'], AXIS, BACK, 32, caps=(False, True), dens=1.0, up=UP)
def star(b):
    """The front sight: a brass star out of sheet on a thin stem."""
    c = A3(0, STAR, AIM - .0610); L = np.array([((.0660 if i % 2 == 0 else .0280) * math.sin(i * math.pi / 5), (.0660 if i % 2 == 0 else .0280) * math.cos(i * math.pi / 5)) for i in range(10)])
    f = sh.look_frame(c, BACK); I = {}
    for s in (1, -1):                                                                                           # five ridges that run to its points, on both sides
        g = lambda a, z, h, s=s: c + A3(a * s, -s * h, z); m = b.add([g(a, z, .0050) for a, z in L]); top = b.add([g(0, 0, .0165)])[0]; k = sh.island(1.5); I[s] = m
        for i in range(10): j = (i + 1) % 10; ix = [m[i], m[j], top]; uv = [L[i], L[j], (0, 0)]; n = sh.normal_of([b.v[q] for q in ix]); ix, uv = (ix, uv) if n[1] * -s > 0 else (ix[::-1], uv[::-1]); b.face(ix, uv, k, 'star')
    a, z = np.array([b.v[i] for i in I[1]]), np.array([b.v[i] for i in I[-1]]); order = [int(np.argmin(np.linalg.norm((z - p)[:, ::2], axis=1))) for p in a]; sh.grid(b, [a, z[order]], 'star', idx=np.stack([I[1], I[-1][order]]), dens=1.2)
    sh.turned(b, [(0, .0230), (.010, .0230), (.0150, .0150), (.0200, .0105), (.1050, .0085), (.1600, .0070)], 'stem', (0, STAR, Z + R + .012), UP, 8, caps=(False, False), dens=1.1)

# ── what one holds it by ─────────────────────────────────────────────────────
G0, G1 = A3(0, 1.405, Z - R - .012), A3(0, 1.472, -.375)
def front_grip(b):
    """An orange handle, turned on a lathe for a broom or a kite, wound with red cord."""
    w = G1 - G0; L = np.linalg.norm(w); w /= L; sh.turned(b, [(U(1.72), .3030), (U(1.72) + .002, .3075), (U(1.98), .3075), (U(1.98) + .002, .3030)], 'clamp', AXIS, FRONT, 32, caps=(False, False), dens=.9)
    sh.box(b, (-.052, 1.366, Z - R - .036), (.052, 1.484, Z - R + .012), 'clamp', .006, 'z', seg=1); [sh.screw(b, (s * .052, 1.425, Z - R - .016), (s, 0, 0), .0165, 20, 'hex', .010, deep=.007) for s in (1, -1)]
    sh.turned(b, [(.0, .066), (.060, .066), (.066, .070), (.078, .070)], 'ferrule', G0, w, 18, caps=(False, False), up=BACK)
    P = [(.072, .070), (.080, .082), (.100, .091), (.158, .094), (.172, .084), (.535, .084), (.550, .096), (L - .100, .098), (L - .040, .099), (L - .012, .090), (L, .068)]
    sh.turned(b, P, 'orange', G0, w, 18, caps=(False, True), dens=1.0, up=BACK); f = sh.look_frame(G0, w, BACK)
    sh.coil(b, lambda s, t: f(.0855 * math.cos(t), .0855 * math.sin(t), s), .186, .524, 9.0, .0205, 'redcord', per=12, sides=4, dens=.95, start=2.4)
    sh.screw(b, G1 + w * -.0005, w, .022, 35, 'slot', .0060)
def grip(b):
    """The saddle under the collar, a frame of flat steel with two walnut cheeks, the guard."""
    S = sh.rounded([(-.150, Z - .29), (-.150, .262), (.120, .262), (.345, .262), (.470, .325), (.470, Z - .29)], (0, .012, .02, .03, .02, 0), 3); sh.prism(b, S, sh.through('x'), sh.soft_edge(-.0780, .0780, .009, seg=1), 'saddle', dens=.8)
    [sh.screw(b, (s * .0780, y, .300), (s, 0, 0), .0150, 30 + 70 * i, 'slot') for s in (1, -1) for i, y in enumerate((-.105, .385))]
    F = [(.150, .270), (.118, .150), (.104, .020), (.110, -.120), (.135, -.235), (.120, -.262), (-.130, -.262), (-.150, -.235), (-.128, -.100), (-.122, .040), (-.140, .160), (-.150, .270)]; sh.prism(b, sh.rounded(F, (0, .05, .1, .1, .02, .012, .012, .02, .1, .1, .05, 0), 2), sh.through('x'), sh.soft_edge(-.0440, .0440, .007, seg=1), 'frame', dens=.8)
    W = [(.128, .240), (.100, .140), (.086, .020), (.092, -.115), (.114, -.228), (-.128, -.228), (-.106, -.100), (-.100, .040), (-.118, .160), (-.124, .240)]; m = b.mark(); sh.prism(b, sh.rounded(W, (.02, .05, .1, .1, .02, .02, .1, .1, .05, .02), 3), sh.through('x'), [(0, .0430), (0, .0680), (.0050, .0800), (.0160, .0890), (.0340, .0940)], 'cheek', dens=1.25, caps=(False, True)); sh.screw(b, (.0925, -.006, .175), RIGHT, .0150, 15, 'slot'); sh.screw(b, (.0925, .002, -.170), RIGHT, .0150, 70, 'slot'); sh.mirror(b, m)
    p = [(.395, .285), (.390, .200), (.372, .120), (.330, .064), (.262, .040), (.180, .036), (.095, .040)]; q = sh.spline(p, t=sh.by_turn(p, 14, .8)); sh.sweep(b, q, .036, .0085, .0040, 'guard', dens=1.0, caps=(False, False))
def trigger():
    o = sh.Obj('Trigger', at=(0, .235, .275), turns=RIGHT, degrees=-12); p = [(.236, .285), (.246, .220), (.238, .165), (.226, .115), (.236, .078)]; q = sh.spline(p, 8); s = np.linspace(0, 1, 8); sh.sweep(o, q, .0260, np.interp(s, [0, .5, 1], [.0165, .0110, .0065]), .0050, 'trigger', dens=1.3, crown=.002); return o
def wire(b):
    """A cloth-covered wire from the trigger to a brass post on the lid, on the left where one sees it."""
    P = [(-.070, .300, .318), (-.105, .270, .318), (-.200, .225, .358), (-.292, .175, .478), (-.334, .060, .600), (-.341, -.050, .650), (-.322, -.120, .655), (-.262, -.128, .630), (-.215, -.112, .560), (-.205, -.108, .505)]
    sh.tube(b, sh.spline(P, 22), .0090, 'wire', 5, dens=.9); c = (-.205, TAIL + .020, .500); sh.turned(b, [(0, .020), (.020, .020), (.022, .013), (.030, .013), (.0315, .019), (.044, .019), (.046, .015)], 'post', c, BACK, 10, caps=(False, True), dens=1.2)

# ── what is strapped on ──────────────────────────────────────────────────────
S1 = dict(deg=116, r=.056, y=.560, long=.315, cone=.140, stick=.590)
s1 = on(0, S1['deg'], C + S1['r'] + .003)[[0, 2]]
def ball_at(i): return (38, 6, -26)[i], .0960, C + .0880
def strap(b, y, more, wide=.072, buckle=172, n=40):
    P = round_([(0, Z, C)] + more, .0045, n); k = int(np.argmin(np.hypot(P[:, 0] - 0, P[:, 1] - 0))); P = np.roll(P, -k, 0); band(b, [(x, y, z) for x, z in P], wide, .013, 'strap', DOWN, True, 1.0)
    f0 = on(y, buckle, C + .011); n_ = A3(math.cos(math.radians(buckle)), 0, math.sin(math.radians(buckle))); t = np.cross(n_, FRONT); f = lambda a, q, h: f0 + t * a + A3(0, q, 0) + n_ * h          # a round the collar, q forward, h out
    e, g = .031, wide / 2 + .014; sh.tube(b, [f(a, q, .0085) for a, q in [(-e, -g + .008), (-e + .008, -g), (e - .008, -g), (e, -g + .008), (e, g - .008), (e - .008, g), (-e + .008, g), (-e, g - .008)]], .0068, 'buckle', 5, True, dens=1.0); sh.tube(b, [f(-e - .004, 0, .0125), f(0, 0, .0155), f(e + .009, 0, .0140)], .0048, 'buckle', 4, dens=1.0)
    band(b, [f(e - .004, 0, .008), f(e + .055, 0, .0085), f(e + .120, 0, .0065), f(e + .165, 0, .0120)], wide * .92, .011, 'strap', n_)
def balls(b):
    for i in range(3):
        d, r, q = ball_at(i); c = on(BALLS, d, q); n = A3(math.cos(math.radians(d)), 0, math.sin(math.radians(d))); n = n + A3(0, .30, 0); t = np.linspace(-78, 90, 9)
        sh.turned(b, [(r * math.sin(math.radians(a)), max(r * math.cos(math.radians(a)), .004)) for a in t], ('ballwhite', 'ballred', 'ballblue')[i], c, n, 16, caps=(False, True), dens=1.0); n = n / np.linalg.norm(n)
        sh.turned(b, [(r - .003, .0165), (r + .006, .0150), (r + .008, .0085)], 'kraft', c, n, 8, caps=(False, False), dens=1.0); p = c + n * (r + .004); sh.tube(b, sh.spline([p, p + n * .028 + A3(0, .006, .004), p + n * .044 + A3(0, .024, .016), p + n * .040 + A3(0, .046, .024)], 5), .0058, 'fuse', 4, caps=(False, True))
    for y in (BALLS - .020, BALLS + .020):                                                                      # twine, twice round everything, sinks in between the balls
        P = round_([(0, Z, C)] + [(*on(0, ball_at(i)[0], ball_at(i)[2])[[0, 2]], .0940) for i in range(3)], .003, 34); sh.tube(b, [(x, y + .012 * math.sin(7 * x + 60 * y), z) for x, z in P], .0062, 'twine', 4, True, dens=.7)
def bundle(b):
    """Sparklers behind the lid, white tips up, wires down; the strap that holds them and the two spare rockets."""
    for i, (x0, z0, x1, z1) in enumerate([(.375, .350, .185, -.470), (.490, .170, .300, -.440), (.285, .425, .225, -.390), (.440, .265, .265, -.500), (.100, .440, .290, -.350), (.335, .400, .150, -.420)]):
        y = -.1130 - .0030 * (i % 3); a, e = A3(x0, y, Z + z0), A3(x1, y, Z + z1); k = a + (e - a) * (.50 + .05 * (i % 3)); w = (a - k) / np.linalg.norm(a - k); L = np.linalg.norm(a - k)
        sh.tube(b, [k, e], .0046, 'sparkwire', 4, caps=(False, True), dens=.8); sh.turned(b, [(0, .005), (.012, .0100), (L * .80, .0112), (L, .0095)], ('sparkler', 'sparkler', 'sparktip'), k, w, 6, caps=(False, True), dens=.8)
    z = Z - .050; P = [(-C - .0060, .085), (-C - .0100, -.010), (-C - .0150, -.075), (-C + .008, -.112), (-.10, -.117), (.105, -.121), (.150, -.160), (.175, -.217), (.215, -.229), (.335, -.229), (.395, -.215), (.415, -.160), (.385, -.105), (.3445, -.060), (.3340, .010), (.3320, .085)]
    band(b, [(x, y, z - .06 * x) for x, y in P], .064, .012, 'strap', LEFT, dens=1.0); [sh.pin(b, (s * (C + .0115), .055, z - s * .06 * C), (s, 0, 0), .0150, .007, pid='rivet') for s in (1, -1)]
def ribbons(b):
    def one(P, wide, pid, n): band(b, sh.spline(P, 9), wide, .0060, pid, n, dens=.9)
    x = C + .018; z = Z - .072; one([(x, .050, z), (x + .040, .040, z - .070), (x + .055, -.010, z - .165), (x + .110, -.060, z - .225), (x + .115, -.050, z - .320)], .052, 'ribbonred', RIGHT); one([(x, .070, z), (x + .030, .085, z - .080), (x + .020, .115, z - .170), (x + .065, .120, z - .240)], .046, 'ribbonblue', RIGHT)
    x = -C - .018; z = Z - .030; one([(x, .050, z), (x - .035, .040, z - .070), (x - .040, -.005, z - .150), (x - .085, -.030, z - .215)], .046, 'ribbonwhite', LEFT); one([(x, .065, z), (x - .022, .080, z - .085), (x - .012, .100, z - .180), (x - .050, .110, z - .270)], .048, 'ribbonred', LEFT)
def loop(b):
    """Under the tube, before the black ring: a brass eye with a ring in it, for hanging it over a door."""
    y = U(.62); c = A3(0, y, Z - R); sh.box(b, c + A3(-.030, -.050, -.008), c + A3(.030, .050, .010), 'brass', .004, 'z', seg=1); a = np.radians(np.linspace(-20, 200, 9)); sh.tube(b, [c + A3(0, .026 * math.cos(q), -.006 - .040 * math.sin(q)) for q in a], .0075, 'brass', 5, caps=(False, False)); a = np.arange(14) * np.pi / 7; sh.tube(b, [c + A3(.050 * math.cos(q), .006 * math.sin(q), -.084 + .050 * math.sin(q)) for q in a], .0072, 'brass', 5, True)

def body():
    b = sh.Obj('Body'); tube(b); gasket(b); collar(b); star(b); front_grip(b); grip(b); wire(b); balls(b); bundle(b); ribbons(b); loop(b); r = S1['r']
    strap(b, STRAPS[0], [(*s1, r)]); q = on(0, S1['deg'], C + S1['r'] * 2 + .003 + .008)[[0, 2]]; strap(b, STRAPS[1], [(*q, .010)], buckle=190); return b
def spares():
    paper = ('spare%d', 'cone%d', 'kraft', 'stick', 'sparetape%d'); names = lambda i: tuple(q % i if '%' in q else q for q in paper)
    o = sh.Obj('Spare1', at=(s1[0], S1['y'], s1[1])); d = math.radians(S1['deg']); rocket(o, (s1[0], S1['y'], s1[1]), FRONT, (math.cos(d), 0, math.sin(d)), S1['r'], S1['long'], S1['cone'], S1['stick'], names(1))
    for i, (x, z, k, st) in enumerate([(.196, .215, .060, .240), (.350, .070, .080, .200)], 2):
        w = A3(-k, 0, 1); w /= np.linalg.norm(w); nose = A3(x, -.1680, Z + z); base = nose - w * .425; o = sh.Obj(f'Spare{i}', at=base); rocket(o, base, w, (.25, -1, 0) if i == 2 else (.8, -.6, 0), .0520, .295, .130, st, names(i))

# ── the red rocket ───────────────────────────────────────────────────────────
MR, MB, SEAT = .2320, 1.640, U(5.945)                 # half as thick as it is, its lower end, where the cone begins
SIDE = 270                                           # where its stick is: below, where the clips leave a gap
def mag():
    o = sh.Obj('Mag', at=(0, MOUTH, Z), slides=FRONT, far=1.85); seg = 24
    sh.turned(o, [(MB, MR), (MB + .005, MR + .003), (MB + .050, MR + .003), (MB + .053, MR), (1.98, MR), (2.30, MR), (SEAT, MR)], ('hem', 'hem', 'hem', 'body', 'body', 'body'), AXIS, FRONT, seg, caps=(False, False), dens=1.0)
    k = TIP - SEAT; t = np.array([0, .10, .28, .48, .68, .84, .94, .980, 1.0]); q = .2500 * (1 - t ** 1.24) + np.array([0, 0, 0, 0, 0, .001, .005, .010, .006])
    sh.turned(o, [(SEAT + .002, MR - .010), (SEAT, .2440), (SEAT + .010, .2515)] + [(SEAT + .010 + (k - .010) * a, r) for a, r in zip(t[1:], q[1:])], ('conehem', 'conehem') + ('redcone',) * 8, AXIS, FRONT, seg, caps=(False, True), dens=1.15)
    # its lower end, which is what one sees of it in the air: a kraft rim, a clay floor, the pipe the fire comes out of
    rings = [(MR, 0), (MR - .018, .002), (MR - .022, .045), (.100, .050), (.098, -.110), (.092, -.118), (.070, -.118), (.058, -.090), (.050, .010)]; a = np.arange(seg) * 2 * np.pi / seg - np.pi / 2; G = [[(q * math.cos(u), MB + h, Z + q * math.sin(u)) for u in a] for q, h in rings]
    ax = (A3(1, 0, 0), A3(0, 0, 1)); I = sh.grid(o, G[:4], ('hem', 'hem', 'clay'), out=A3(0, -1, 0), plane=ax, dens=1.1); J = sh.grid(o, G[3:6], ('nozzle', 'nozzle'), dens=1.0); K = sh.grid(o, G[5:], ('nozzle', 'burnt', 'burnt'), out=A3(0, -1, 0), plane=ax, dens=1.1); sh.cap(o, K[-1], 'slot', BACK, .5)
    s = MR + .0155; d = math.radians(SIDE); n = A3(math.cos(d), 0, math.sin(d)); band(o, [on(2.26, SIDE, s), on(1.60, SIDE, s), on(.955, SIDE, s)], .034, .029, 'bigstick', n, dens=1.0, longest=1.6)
    for y in (1.80, 1.825, 2.140, 2.165): P = round_([(0, Z, MR), (*on(0, SIDE, s + .0050)[[0, 2]], .0130)], .001, 30); sh.tube(o, [(x, y + .004 * math.sin(9 * x), z) for x, z in P], .0050, 'twine', 4, True, dens=.6)
    P = [(.012, MB - .060, Z + .010), (.030, MB - .150, Z + .026), (.078, MB - .195, Z + .030), (.128, MB - .165, Z - .004), (.150, MB - .100, Z - .046), (.158, MB - .020, Z - .066)]; sh.tube(o, sh.spline(P, 12), .0095, 'fuse', 5, caps=(False, False)); return o
def crackers():
    """A string of firecrackers: a green fuse with a knot, the red paper tubes tied to it in pairs."""
    k = A3(*KNOT); o = sh.Obj('Crackers', at=k, turns=FRONT, degrees=-24); T = sh.Twins(); line = sh.spline([k + A3(-.004, 0, .004), k + A3(.016, .004, -.060), k + A3(.012, -.010, -.300), k + A3(.026, -.040, -.560), k + A3(.022, -.085, -.720)], t=np.linspace(0, 1, 30)); sh.tube(o, line[::3], .0070, 'greenfuse', 5, dens=1.0)
    sh.turned(o, [(-.014, .010), (-.004, .019), (.008, .017), (.014, .009)], 'greenfuse', k, (1, 0, -.2), 7, dens=.9); rng = np.random.default_rng(4)
    for i, j in enumerate(np.linspace(5, 28, 6).round().astype(int)):
        for s in (1, -1):
            c = line[j] + A3(0, 0, .010 * s); turn = rng.uniform(-.35, .35); w = A3(.42 * s * (1 if i % 2 else -1) + turn * .6, .86 * s, -.55 + rng.uniform(-.18, .12)); w /= np.linalg.norm(w); a = c + w * .018
            with T: sh.turned(o, [(0, .0205), (.005, .0260), (.122, .0260), (.127, .0205)], ('kraft', 'cracker', 'kraft'), a, w, 7, dens=1.0, up=(.2, .1, 1))
            sh.tube(o, [c, a + w * .004], .0040, 'greenfuse', 3, caps=(False, False), dens=.5)
    return o

def shape(folder=HERE): G = sh.begin(folder, NAME, CLASS); body(); mag(); crackers(); trigger(); spares(); return G
POINTS = dict(Grip=(0, 0, 0), Muzzle=(0, MOUTH + .005, Z), Sight=(0, .350, AIM), Support=(0, 1.435, .000))
