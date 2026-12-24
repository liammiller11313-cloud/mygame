"""gun.py: the shape of the Flamethrower after the owner's own model: a machine somebody welded together in a shed out of water pipe, two gas bottles and valves.
A prop for a video game: the outside only.

Studs. Muzzle +Y, top +Z, right +X, (0, 0, 0) = the middle of the closed hand on the grip."""
import sys, os, math
HERE = os.path.dirname(os.path.abspath(__file__)); OUT = HERE if os.path.basename(HERE) == 'final' else os.path.join(HERE, 'final')
for up in (('..', '..'), ('..', '..', '..')):
    for q in ('kit', 'families'):
        if os.path.exists(os.path.join(HERE, *up, 'kit', 'shape.py')) and os.path.join(HERE, *up, q) not in sys.path: sys.path.insert(0, os.path.join(HERE, *up, q))
import numpy as np, shape as sh
UP, DOWN, BACK, FRONT, RIGHT, LEFT = (0, 0, 1), (0, 0, -1), (0, -1, 0), (0, 1, 0), (1, 0, 0), (-1, 0, 0)
NAME, CLASS = 'Flamethrower', 'Special'
MZ, MR, BR = .701, .0940, .0940                        # the main pipe: its middle, how thick it is at the back and as a barrel
PZ, PR = .486, .0615                                   # the thin pipe under it
YU, LZ = -1.380, .098                                  # the frame at the back: its upright, its lower arm
TANK = (.4075, .2015, -1.240, -.515)                   # the bottle at the back: height, radius, from, to its shoulder
BY, BYR = .960, .2130                                  # the bottle that hangs
STRAPS = (-1.030, -.866, -.700)
AX = np.array([0, -.236, -.9717])                      # which way the grip runs
BALL = np.array([0, .374, .452])                       # the valve the trigger turns
SLEEVE, SR = (-.140, .632), .1225
MUZ = 3.775

# ── things a shed has ────────────────────────────────────────────────────────
def arc(c, r, a0, a1, n): t = np.radians(np.linspace(a0, a1, n)); return [(0, c[0] + r * math.cos(q), c[1] + r * math.sin(q)) for q in t]
def bead(o, at, axis, r, w=.019, h=.0090, seg=24, pid='weld', dens=1.5):
    """A weld run round a pipe."""
    sh.turned(o, [(-w, r - .003), (0, r + h), (w, r - .003)], pid, at, axis, min(seg, 16), caps=(False, False), dens=dens)
def nut(o, at, axis, r, h, pid='nut', turn=0.0, bev=.004, n=6, dens=1.1, caps=(False, True), washer=0.0):
    """A nut or the head of a bolt; r to its corners."""
    if washer: sh.turned(o, [(-.002, washer), (.006, washer - .002)], pid, at, axis, 10, caps=(False, True), dens=dens * .8)
    b = .005 if washer else 0; sh.turned(o, [(b - .002, r), (b + h, r * .95)] if r < .03 else [(b - .002, r), (b + h - bev, r), (b + h, r * .90)], pid, at, axis, n, caps=caps, dens=dens, turn=turn)
def hexbolt(o, at, axis, r, h, turn=0.0, pid='bolt', washer=False): nut(o, at, axis, r, h, pid, turn, washer=washer and r * 1.28)
def hoseclamp(o, y, z, r, side=RIGHT, w=.036, pid='band', turn=None):
    """A worm clamp: a thin steel band and the little house of its screw."""
    sh.turned(o, [(-w / 2, r - .002), (-w / 2 + .001, r + .0065), (w / 2 - .001, r + .0065), (w / 2, r - .002)], pid, (0, y, z), FRONT, 14, caps=(False, False), dens=1.2)
    s = np.asarray(side, float); s /= np.linalg.norm(s); t = np.cross(s, FRONT); c = np.array([0, y, z]) + s * (r + .004); f = lambda a, b, h: c + np.array(FRONT) * a + t * b + s * h
    sh.plate(o, sh.rect(w * .82, .062), f, [(0, -.004), (0, .011), (.005, .0165)], pid, 1.2); e = c + s * .008 + t * .031; sh.turned(o, [(-.004, .0115), (.012, .0115), (.0145, .009)], 'bolt', e, t, 6, caps=(False, True), dens=1.1)
def ferrule(o, at, axis, r, back=False, pid='brassfit'):
    """The end of a hose: a hexagon that is screwed in, a crimped sleeve."""
    nut(o, at, axis, r * 1.75, r * 1.2, pid, caps=(False, True)); sh.turned(o, [(r * 1.0, r * 1.42), (r * 3.0, r * 1.35)], 'crimp', at, axis, 7, caps=(False, True), dens=1.0)

# ── the middle: sleeve, valve, trigger house ─────────────────────────────────
def body():
    b = sh.Obj('Body'); y0, y1 = SLEEVE; at = (0, 0, MZ)
    sh.turned(b, [(y0, MR + .010), (y0 + .036, SR), (y1 - .088, SR), (y1 - .010, BR + .012), (y1, BR + .006)], 'sleeve', at, FRONT, 24, caps=(False, False), split=2, dens=1.25)
    for y, r, n in ((y0, MR + .010, BACK), (y1, BR + .006, FRONT)):                                                               # both mouths: a pipe goes into them
        s = 1 if n == FRONT else -1; G = [[(q * math.sin(t), v, MZ - q * math.cos(t)) for t in np.arange(24) * math.pi / 12] for q, v in ((r, y), (r - .006, y - s * .004), (r - .0055, y - s * .14))]; sh.grid(b, G[:2], 'weld', out=n, dens=1.2); I = [b.add(G[1])]; sh.cap(b, I[-1], 'dark', n, .2)
    bead(b, at + np.array([0, y0 + .043, 0]), FRONT, SR - .001, .017, .0070, 32); bead(b, at + np.array([0, y1 - .093, 0]), FRONT, SR - .001, .017, .0070, 32)
    # the house of the trigger: a welded box that hangs under the sleeve, plates bolted to its sides
    H = sh.rounded([(.015, .612), (.262, .612), (.262, .405), (.199, .279), (-.028, .350)], (0, 0, .03, .022, .022), 3)
    sh.prism(b, H, sh.through('x'), sh.soft_edge(-.078, .078, .010, seg=1), 'house', dens=1.15, longest=.6)
    P = sh.rounded([(.034, .562), (.226, .562), (.226, .425), (.176, .318), (.006, .372)], (.016, .016, .02, .014, .014), 2); m = b.mark()
    sh.prism(b, P, sh.through('x'), [(0, .0765), (.0020, .0890)], 'sideplate', [sh.Hole(sh.stadium((.085, .455), (.150, .455), .017, 4), 0, .007, 'edgecut', 'dark')], caps=(False, True), dens=1.4)
    for y, z, t in ((.060, .536, 12), (.200, .536, 40), (.036, .388, 25), (.172, .345, 55)): hexbolt(b, (.0888, y, z), RIGHT, .0150, .0085, t)
    sh.mirror(b, m)
    # welds where the box meets the sleeve
    for s in (1, -1): x = s * .0795; z = MZ - math.sqrt(SR ** 2 - .0795 ** 2) ; sh.tube(b, [(x + s * .004, y, z - .004) for y in np.linspace(.016, .260, 4)], [.004, .0095, .0095, .004], 'weld', 4, dens=1.5)
    # the ball valve in front of it, hexagon and ball on one axle along the gun
    c = BALL; sh.turned(b, [(-.095, .050), (-.090, .074), (-.050, .076), (-.022, .1045), (.022, .1045), (.058, .074)], 'valve', c, FRONT, 16, dens=1.15, caps=(True, False)); nut(b, c + np.array([0, .056, 0]), FRONT, .076, .030, 'valve', 30)
    sh.turned(b, [(.082, .040), (.102, .038)], 'valve', c, FRONT, 12, caps=(False, True))
    for s, n in ((1, RIGHT), (-1, LEFT)): sh.turned(b, [(.080, .050), (.110, .048)], 'valve', c, n, 12, caps=(False, True), dens=1.2); hexbolt(b, c + np.array([s * .1115, 0, 0]), n, .024, .013, 18)
    # neck, collar and what the grip is pushed on
    g = lambda s: AX * s; k = -.330; sh.turned(b, [(-.02, .058), (.105, .058)], 'neck', g(k), AX, 16, caps=(False, False)); sh.turned(b, [(-.032, .078), (-.013, .129), (.021, .129), (.048, .072)], 'collar', g(-.236), AX, 20, dens=1.2)
    sh.turned(b, [(-.21, .052), (.170, .052)], 'dark', (0, 0, 0), AX, 8, caps=(False, True), dens=.35)
    # the gas hose from the bottle at the back, the one to the thin pipe in front
    a, e = np.array([0, -.329, .4075]), np.array([-.0, .010, .522]); ferrule(b, e + np.array([0, .004, 0]), (0, -1, -.25), .0195)
    n = e + np.array([0, -.052, -.013]); path = sh.spline([a + np.array([0, .050, 0]), a + np.array([0, .115, -.006]), (n + a) / 2 + np.array([-.012, .050, -.012]), n + np.array([0, -.035, -.013]), n], 10); sh.tube(b, path, .0185, 'hose', 6, dens=1.1)
    ferrule(b, a + np.array([0, -.003, 0]), FRONT, .0195)
    a, e = c + np.array([0, .100, 0]), np.array([0, .672, PZ]); ferrule(b, a, FRONT, .0165); path = sh.spline([a + np.array([0, .046, 0]), a + np.array([0, .080, .006]), e + np.array([0, -.085, .002]), e + np.array([0, -.03, 0])], 7); sh.tube(b, path, .0155, 'hose', 6, dens=1.1)
    # the wire: out of the house, up over the sleeve's right side, in a loop to the brass valve
    W = [(.080, .245, .500), (.112, .262, .600), (.136, .290, .702), (.122, .312, .790), (.090, .330, .860), (.060, .365, .960), (.030, .432, 1.022), (.008, .492, 1.026), (-.006, .560, .988), (-.012, .640, .905), (-.006, .705, .850), (.004, .765, .8385), (.020, .838, .852), (.034, .892, .886), (.030, .930, .899)]
    sh.tube(b, sh.spline(W, 22), .0125, 'wire', 6, dens=1.0, longest=.7)
    for y0_, W_ in ((.305, .001),):                                                                                              # a clip that holds it to the sleeve
        k = np.array([.837, 0, .547]); c_ = np.array([0, y0_, MZ]) + k * SR; sh.plate(b, sh.rect(.060, .034), sh.look_frame(c_, k), [(0, -.004), (.003, .020)], 'band'); hexbolt(b, c_ + k * .0195 + np.array([0, -.016, 0]), k, .009, .005)
    gauge(b); return b

def gauge(b):
    """The pressure gauge, on a bent stem out of the sleeve's left side, turned to the eye."""
    c = np.array([-.188, .085, .742]); n = np.array([-.42, -.72, .55]); n /= np.linalg.norm(n); r = .083
    sh.tube(b, [(-.100, .150, .700), (-.140, .150, .700), (-.158, .145, .702), (-.166, .128, .712), c - n * .030], .0175, 'brassfit', 7, dens=1.0); nut(b, (-.119, .150, .700), LEFT, .031, .018, 'brassfit', 10)
    f = sh.look_frame(c, n); sh.turned(b, [(-.044, r * .55), (-.036, r * .98), (.005, r), (.006, r + .0055), (.022, r + .0040)], 'gaugecase', c, n, 18, bore=[(.022, r * .90), (.013, r * .87)], bore_pid='gaugein', mouth_pid='gaugecase', dens=1.2, bore_dens=.8)
    # the face lies on the floor of that bore; the needle stands on it
    sh.cap(b, b.add([f(u, v, .0142) for u, v in sh.circle(r * .865, 18)]), 'face', n, 3.4, (f(1, 0, 0) - f(0, 0, 0), f(0, 1, 0) - f(0, 0, 0))); a = math.radians(84); R = lambda u, v, h: f(u * math.cos(a) - v * math.sin(a), u * math.sin(a) + v * math.cos(a), h)
    sh.plate(b, np.array([(-.018, -.0045), (-.018, .0045), (.054, .0012), (.054, -.0012)]), R, [(0, .0160), (.0003, .0185)], 'needle', 1.2); sh.turned(b, [(.013, .0095), (.0200, .0095), (.0215, .007)], 'brassfit', c, n, 10, caps=(False, True), dens=1.0)

# ── in front: two pipes, their clamp, the brass valve ────────────────────────
def barrel():
    r = sh.Obj('Barrel', at=(0, SLEEVE[1], MZ)); at = (0, 0, MZ); lo = (0, 0, PZ)
    sh.turned(r, [(.560, BR), (3.262, BR)], 'pipe', at, FRONT, 24, split=2, dens=1.0, caps=(True, False))
    # the clamp: two half shells with ears, four bolts through them
    a, b = .776, 1.168; sh.turned(r, [(a, BR - .002), (a + .018, .1265), (a + .110, .1265), (a + .124, .1165), (b - .124, .1165), (b - .110, .1265), (b - .004, .1255), (b, BR - .002)], 'clamp', at, FRONT, 20, caps=(False, False), split=2, dens=1.2)
    m = r.mark()
    for y0, y1 in ((a + .020, a + .108), (b - .108, b - .012)):
        for z0, z1 in ((MZ - .0300, MZ + .0300),): sh.prism(r, sh.rounded([(.112, y0), (.178, y0), (.178, y1), (.112, y1)], (0, .012, .012, 0), 2), sh.through('z'), [(.004, z0), (0, z0 + .004), (0, z1 - .004), (.004, z1)], 'ear', dens=1.2)
        y = (y0 + y1) / 2; hexbolt(r, (.152, y, MZ + .0295), UP, .0185, .011, 20 + y0 * 90)
    sh.mirror(r, m)
    # the stub from the main pipe down into the thin one
    sh.turned(r, [(.095, .050), (.175, .050)], 'stub', (0, BY, MZ), DOWN, 18, caps=(False, False)); nut(r, (0, BY, MZ - .118), DOWN, .066, .026, 'stub', 15, caps=(True, True))
    # the thin pipe's own sleeve, and the pipe to its red tip
    sh.turned(r, [(.655, .034), (.700, .070), (.712, .0785), (1.130, .0785), (1.146, PR - .001)], 'clamp', lo, FRONT, 18, caps=(True, False), split=2, dens=1.1); nut(r, (0, .728, PZ), FRONT, .088, .048, 'clamp', 10, caps=(True, True))
    sh.turned(r, [(1.13, PR), (3.752, PR)], 'pipe2', lo, FRONT, 18, caps=(False, False), split=2, dens=.9)
    sh.turned(r, [(3.735, PR + .001), (3.739, .0665), (3.868, .0665), (3.902, .046)], 'tip', lo, FRONT, 16, bore=[(3.902, .032), (3.80, .024)], mouth_pid='tip', caps=(True, True), dens=1.1)
    brassvalve(r); return r

def brassvalve(r):
    """On top of the clamp: it lets the gas from one pipe into the other. A wheel to turn it by."""
    c = (0, BY + .008, MZ); sh.turned(r, [(.105, .044), (.128, .044)], 'brass', c, UP, 10, caps=(False, True)); nut(r, (0, BY + .008, MZ + .122), UP, .044, .022, 'brass', 0)
    sh.turned(r, [(.140, .017), (.172, .017)], 'brass', c, UP, 7, caps=(False, False))
    k = lambda a, y: 1 - .10 * max(0, math.cos(math.radians(a * 8))) if .165 < y < .206 else 1.0
    sh.turned(r, [(.164, .030), (.168, .062), (.180, .069), (.200, .069), (.207, .058), (.206, .022)], 'brass', c, UP, 24, flute=k, dens=1.5); nut(r, (0, BY + .008, MZ + .206), UP, .0165, .011, 'bolt', 25)

def muzzle():
    """The shield round the nozzle: a piece of perforated pipe. The burner sits in it, burnt black."""
    o = sh.Obj('Muzzle', at=(0, 3.25, MZ)); at = (0, 0, MZ + .004); a, b, R = 3.245, MUZ, .1500; m = o.mark()
    sh.turned(o, [(a, BR + .004), (a + .004, .128), (a + .020, R), (b - .040, R), (b, .1370)], 'shroud', at, FRONT, 24, bore=[(b, .1240), (a + .030, .1300)], mouth_pid='shroud', bore_pid='shroudin', bore_dens=.7, dens=1.1, caps=(False, True), split=2)
    v0, f0 = m; sh.cap(o, list(range(v0, v0 + 24)), 'shroud', BACK, .4)
    t = sh.Obj('tool', loose=True); T = sh.Twins()
    for i in range(5):
        for j in range(5):                                                                                                  # the three rows below are painted: nobody gets to see them
            w = math.radians(45 * j); n = np.array([math.cos(w), 0, math.sin(w)])
            with T: sh.turned(t, [(.118, .0215), (.17, .0215)], 'holeedge', (0, a + .086 + i * .090, MZ + .004), n, 8, dens=.5)
    sh.carve(o, t, m)
    # the burner: the pipe narrows, a cone, a cup with a ring of small holes painted in it
    sh.turned(o, [(a + .010, BR - .004), (a + .110, BR - .004), (a + .150, .068), (a + .330, .064), (a + .334, .082), (a + .442, .084)], 'burner', (0, 0, MZ), FRONT, 14, bore=[(a + .442, .070), (a + .36, .026), (a + .30, .022)], bore_pid='burnerin', mouth_pid='burner', dens=.8, bore_dens=.8, caps=(False, True))
    bead(o, (0, a - .002, MZ), FRONT, BR, .013, .010, 24)
    return o

def bottle():
    """The red one that hangs under the clamp: a small gas bottle on its valve, its foot ring down."""
    o = sh.Obj('Guard', at=(0, BY, .400)); c = (0, BY, 0); R = BYR
    L = [(-.309, .1560), (-.256, .1640), (-.222, .2020), (-.180, R), (.035, R), (.225, R), (.268, .2080), (.305, .1930), (.340, .1640), (.366, .1220), (.384, .062)]
    sh.turned(o, L, ['foot'] * 1 + ['red'] * 3 + ['yellow'] * 1 + ['red'] * 5, c, UP, 24, caps=(False, False), split=2, dens=1.15)
    G = [[(q * math.cos(t), BY + q * math.sin(t), z) for t in np.arange(24) * math.pi / 12 - math.pi / 2] for q, z in ((0, 0), (.1560, -.309), (.1380, -.292))]; K = sh.grid(o, G[1:], 'foot', out=DOWN, dens=.8); sh.cap(o, K[-1], 'foot', DOWN, .5)
    sh.turned(o, [(.378, .060), (.394, .060)], 'nut', c, UP, 14, caps=(False, True), dens=1.0); nut(o, (0, BY, .388), UP, .070, .026, 'nut', 15, caps=(False, True)); return o

# ── at the back: the frame of bent pipe, the bottle in it, the straps ────────
def stock():
    s = sh.Obj('Stock', at=(0, SLEEVE[0], MZ)); r = .150; zt, zl = MZ, LZ
    path = [(0, -.690, zl), (0, -1.0, zl)] + arc((YU + r, zl + r), r, -90, -180, 4) + arc((YU + r, zt - r), r, 180, 90, 5) + [(0, -.03, zt)]
    sh.tube(s, path, MR, 'frame', 18, caps=(True, False), dens=1.1, longest=1.1)
    for z in (zl, zt): bead(s, (0, YU + r, z), FRONT, MR, .016, .0065)
    # the unions: two rings one could put a wrench on, light steel, a dark gap between them
    for z in (.5385, .2680):
        m = s.mark(); sh.turned(s, [(-.060, MR - .002), (-.049, .1290), (.049, .1290), (.060, MR - .002)], 'union', (0, YU, z), UP, 16, caps=(False, False), dens=1.25, split=2, flute=lambda a, y: 1 - .038 * (1 + math.cos(math.radians(a * 8))) if abs(y) < .055 else 1.0)
        nut(s, (-.112, YU - .040, z), (-.94, -.34, 0), .017, .010, 'bolt', 10)
    # the lower arm's plug, three worm clamps
    sh.turned(s, [(-.012, MR + .001), (-.010, .0985), (.024, .0985), (.032, .088)], 'frame', (0, -.690, zl), FRONT, 20, caps=(False, True), dens=1.1)
    for y, d in ((-.978, (.55, 0, -.83)), (-.888, (.80, 0, -.6)), (-.798, (.42, 0, -.9))): hoseclamp(s, y, zl, MR, d)
    # the bottle
    z, R, y0, y1 = TANK; at = (0, 0, z)
    L = [(y0 - .002, .140), (y0 + .016, .180), (y0 + .050, R), (y0 + .112, R), (y0 + .127, R + .0070), (y0 + .142, R), (y1 - .012, R), (y1 + .040, .1880), (y1 + .092, .1560), (y1 + .152, .096)]
    sh.turned(s, L, 'tank', at, FRONT, 24, caps=(True, False), split=2, dens=1.2); sh.turned(s, [(-.374, .0955), (-.336, .0955), (-.330, .089)], 'nut', at, FRONT, 12, caps=(False, True), dens=1.0)
    # a bracket at the bottle's back, so that it cannot slip into the upright
    sh.box(s, (-.045, YU + .080, z - .055), (.045, y0 + .006, z + .055), 'frame', .006, 'y', seg=1, dens=.8)
    for i, y in enumerate(STRAPS): strap(s, y, i)
    return s

def hull(z0, r0, z1, r1, n0=7, n1=10):
    """A belt round two pipes that lie over each other, seen from behind: (x, z), from the right side of the upper one round over the top."""
    q = math.asin((r1 - r0) / (z0 - z1)); up = np.linspace(q, math.pi - q, n0); lo = np.linspace(math.pi - q, 2 * math.pi + q, n1); return np.array([(r0 * math.cos(t), z0 + r0 * math.sin(t)) for t in up] + [(r1 * math.cos(t), z1 + r1 * math.sin(t)) for t in lo])
def strap(s, y, i):
    """Webbing pulled tight round the pipe and the bottle, a steel buckle on the left where a hand gets at it, the loose end hanging."""
    w = .044; L = hull(MZ, MR + .0015, TANK[0], TANK[1] + .0010); n = -sh.inward_normals(L); t = .0115; lean = -.10
    f = lambda p, a, h, k: (p[0] + n[k][0] * h, y + a + lean * (p[1] - .55), p[1] + n[k][1] * h)
    G = np.array([[f(p, -w, 0, k), f(p, -w * .96, t, k), f(p, w * .96, t, k), f(p, w, 0, k)] for k, p in enumerate(L)]); G = np.r_[G, G[:1]]
    I = s.add(G[:-1].reshape(-1, 3)).reshape(len(L), 4); I = np.r_[I, I[:1]]; c = len(L); sh.grid(s, G, 'strap', idx=I, parts=[(0, 4, 1.0, 0, c // 2), (0, 4, 1.0, c // 2, c)])
    # the buckle stands on the straight run between pipe and bottle on the left
    k0 = 6; a, b = L[k0], L[k0 + 1]; d = (b - a) / np.linalg.norm(b - a); nn = np.array([d[1], -d[0]]); nn = nn if nn[0] < 0 else -nn; mid = a * .42 + b * .58; e = lambda u, v, h: np.array([mid[0] + d[0] * v + nn[0] * (h + t), y + u + lean * (mid[1] + d[1] * v - .55), mid[1] + d[1] * v + nn[1] * (h + t)])
    hole = lambda v: sh.Hole(sh.rect(.076, .018, 0, 1, (0, v)), 0, None, 'edgecut', dens=.6)
    sh.prism(s, sh.rect(.112, .086, .012, 2), e, [(0, .0004), (0, .0080), (.0028, .0108)], 'buckle', [hole(.021), hole(-.021)], 1.4); m = s.mark()
    sh.tube(s, [e(-.046, 0, .0125), e(.046, 0, .0125)], .0075, 'buckle', 5, dens=1.2)
    q = [(.024, .010), (.046, .019), (.095, .026 + .006 * i), (.120, .034 + .008 * i)]; R = [[e(-.034, v, h), e(-.034, v, h + .008), e(.034, v, h + .008), e(.034, v, h)] for v, h in q]; J = sh.grid(s, R, 'strap', dens=1.0); sh.cap(s, J[0], 'strap', e(0, -1, 0) - e(0, 0, 0), .6); sh.cap(s, J[-1], 'strap', e(0, 1, 0) - e(0, 0, 0), 1.0)

# ── what the hand holds ──────────────────────────────────────────────────────
def grip():
    g = sh.Obj('Grip', at=tuple(AX * -.19)); a, b = -.190, .216; L = [(a, .072), (a + .006, .0840), (a + .030, .0815), (b - .046, .0800), (b - .040, .0870), (b, .0850)]
    sh.turned(g, L, 'gripr', (0, 0, 0), AX, 18, dens=1.25, split=2, caps=(True, True), cap_dens=.8)
    nut(g, tuple(AX * (b - .001)), AX, .026, .008, 'bolt', 20); return g

def trigger():
    """A lever cut out of plate; it turns the ball."""
    c = BALL; t = sh.Obj('Trigger', at=tuple(c), turns=(1, 0, 0), degrees=-8); P = [(-.104, -.052), (-.062, -.088), (.004, -.098), (.000, -.150), (-.036, -.262), (-.104, -.352), (-.142, -.398), (-.155, -.392), (-.152, -.330), (-.126, -.205)]
    P = [(a + c[1], b + c[2]) for a, b in P]; sh.prism(t, sh.rounded(P, (.012, .02, .012, 0, 0, 0, 0, 0, 0, 0), 2), sh.through('x'), sh.soft_edge(-.026, .026, .007, seg=1), 'trigger', dens=1.3)
    return t

def shape(folder=None):
    G = sh.begin(folder or OUT, NAME, CLASS); body(); barrel(); muzzle(); bottle(); stock(); grip(); trigger(); return G

POINTS = dict(Grip=(0, 0, 0), Muzzle=(0, MUZ + .02, MZ), Sight=(0, -.10, 1.110), Support=(0, 1.85, .02), Pilot=(0, 3.905, PZ))
ALONE = ('Trigger',)
PICS = ('hero', 'right', 'close', 'fp_hip')
CAMS = {   # name: (eye, looks at, focal length), in the gun's own studs
    'hero': ((6.4, 6.6, 2.7), (0, 1.45, .32), 60), 'right': ((14.5, 1.2, .8), (0, 1.2, .36), 94), 'left': ((-14.5, 1.2, .8), (0, 1.2, .36), 94), 'back34': ((-4.6, -5.4, 2.9), (0, .30, .36), 60), 'close': ((-2.0, -1.35, 1.75), (-.02, .14, .55), 62),
    'rear': ((-2.2, -3.0, 1.7), (0, -.75, .42), 66), 'middle': ((2.5, .9, 1.0), (0, .45, .55), 62), 'clamp': ((-1.7, .0, 1.7), (0, .95, .55), 66), 'nose': ((1.9, 5.3, 1.15), (0, 3.35, .60), 70), 'under': ((2.4, .2, -1.6), (0, .45, .35), 60), 'top': ((-.3, -.5, 3.0), (0, .35, .60), 50), 'gauge': ((-1.0, -1.05, 1.45), (-.16, .10, .72), 90), 'tank': ((2.4, -1.9, 1.0), (0, -.85, .42), 66),
    'wayside': ((6, .25, .45), (0, .25, .40), 100), 'waybelow': ((2.6, -1.0, -2.2), (0, .28, .40), 62)}
