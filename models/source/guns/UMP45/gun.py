"""gun.py: the shape of the UMP45. A prop for a video game: the outside only, and what a moved piece lets one see.

Studs, 5.9 to a meter. Muzzle +Y, top +Z, right side +X, (0, 0, 0) = the middle of the closed hand.
Body (polymer lower half with grip and trigger guard, steel cover, the plate with the mast) · Barrel · Stock (folded to the right) · Sight · Mag · Bolt · Charge · Trigger · Charm (the crystal)."""
import sys, os, math
HERE = os.path.dirname(os.path.abspath(__file__))
import numpy as np, shape as sh
UP, DOWN, BACK, FRONT, RIGHT, LEFT = (0, 0, 1), (0, 0, -1), (0, -1, 0), (0, 1, 0), (1, 0, 0), (-1, 0, 0)

# ── the numbers everything hangs on ──────────────────────────────────────────
W, WT = .138, .110                                   # half widths of the steel cover: its flat sides, its raised back
SEAM, STEP, TOP, BORE = .335, .548, .640, .475       # heights: where the halves meet, the cover's shoulder, its top, the barrel
REAR, NOSE, CROWN = -.365, 1.900, 2.265              # along: the cover's back end, its front, the muzzle
WL = .130                                            # half width of the polymer
AIM = .792                                           # height of the line of aim
MAG_TOP, LEAN = (.741, .368), math.radians(5)        # the magazine's upper end, and how far its foot stands forward
MAG_LONG, MAG_DEEP, MAG_WIDE = 1.330, .245, .165
BREECH = .930
PLATE = REAR - .020                                  # the face of the back plate
STX = .209                                           # the middle plane of the folded stock
HINGE = (.184, -.325, .430)

def mag_at(s, x, f):
    """Down the magazine, across, toward its front."""
    a, b = math.sin(LEAN), math.cos(LEAN); return np.array([x, MAG_TOP[0] + a * s + b * f, MAG_TOP[1] - b * s + a * f])
def mast(z): return .024 + (.545 - z) / .319 * .066  # half the mast's width at a height
GIRTS = (.243, .312, .381, .450, .519)
def crossing(a, b): p, q = mast(a), mast(b); return a + (b - a) * p / (p + q)
LAMPS = [crossing(a, b) for a, b in zip(GIRTS, GIRTS[1:])] + [.566]
back = lambda a, b, h: np.array([a, REAR - h, b])                 # standing behind the gun: right, up, toward the player
side = lambda s: (lambda a, b, h: np.array([s * h, a, b]))        # a flank: along the gun, up, out

def tool(*build):
    t = sh.Obj('tool', loose=True)
    for q in build: q(t)
    return t
def tilted(P, r, n=3): return sh.rounded(P, r, n)

# ── the body ─────────────────────────────────────────────────────────────────
def cover(b):
    """The steel cover: one long pressed box with a raised back; the bolt's room, the slot, the port and the handle's slot are cut out of it."""
    P = [(-W, SEAM), (W, SEAM), (W, STEP), (WT, STEP + .024), (WT, .608), (.084, TOP), (-.084, TOP), (-WT, .608), (-WT, STEP + .024), (-W, STEP)]
    L = sh.rounded(P, (.013, .013, .016, .012, .014, .020, .020, .014, .012, .016), 3); m = b.mark()
    sh.prism(b, L, sh.through('y'), [(.005, REAR), (0, REAR + .005), (0, NOSE - .030), (.004, NOSE - .010), (.011, NOSE)], 'cover', longest=.28)
    room = sh.rounded([(-.117, .300), (.117, .300), (.117, .534), (.092, .560), (.092, .622), (-.092, .622), (-.092, .560), (-.117, .534)], .006, 2)
    sh.carve(b, tool(lambda t: sh.prism(t, room, sh.through('y'), [(0, REAR + .030), (0, .990)], 'inside', dens=.22)), m)
    port = sh.rect(.310, .108, .024, 4, (.770, .479)); slot = sh.stadium((0, .105), (0, .770), .048, 9); hand = sh.rounded([(1.150, .474), (1.655, .474), (1.655, .514), (1.196, .514), (1.196, .538), (1.150, .538)], (.018, .019, .019, .006, .020, .020), 3)
    left, right = sh.rect(1.150, .150, .034, 4, (.500, .441)), sh.rect(.640, .150, .034, 4, (.245, .441))
    def cuts(t):
        sh.prism(t, port, sh.through('x'), [(0, .090), (0, W - .006), (-.006, W + .0012)], 'cutedge', dens=.7)
        sh.prism(t, slot, sh.through('z'), [(0, .602), (0, TOP - .009), (-.0035, TOP - .003), (-.010, TOP + .0012)], 'cutedge', dens=.9)
        sh.prism(t, hand, sh.through('x'), [(-.006, -W - .0012), (0, -W + .006), (0, -.074)], 'cutedge', cap_pid='slot', dens=.6)
        sh.turned(t, [(0, .0590), (1.0, .0590)], 'inside', (0, .960, BORE), FRONT, 14, dens=.22)
        for y in (.990, 1.075, 1.160): sh.prism(t, sh.stadium((-.046, y), (.046, y), .0135, 4), sh.through('z'), [(0, .588), (0, TOP - .005), (-.005, TOP + .0012)], 'cutedge', cap_pid='slot', dens=.6)
        sh.prism(t, left, side(-1), [(.004, W - .0065), (-.004, W + .0012)], 'cover', cap_pid='panel', dens=1.25); sh.prism(t, right, side(1), [(.004, W - .0065), (-.004, W + .0012)], 'cover', cap_pid='panel', dens=1.6)
    sh.carve(b, tool(cuts), m)
    for y0, y1, z in ((1.180, 1.800, .400),): [sh.stamp(b, sh.stadium((y0, z), (y1, z), .0165, 4), side(q), 'cover', .0070, .0105) for q in (1, -1)]
    # behind the bolt: its spring on a rod, in the dark
    sh.turned(b, [(REAR + .036, .0290), (.440, .0290)], 'spring', (0, 0, .572), FRONT, 10, caps=(False, False), dens=.8)
    # the loop the crystal hangs from
    sh.tube(b, [(-W + .004, -.226, .530), (-W - .018, -.223, .529), (-W - .026, -.205, .528), (-W - .018, -.187, .529), (-W + .004, -.184, .530)], .0055, 'loop', 4, caps=(False, False))

def lower(b):
    """The polymer half: fore-end, the magazine's well, the tail; grip and trigger guard in one piece with it."""
    P = [(REAR + .004, .352), (REAR + .004, .208), (-.200, .172), (.560, .172), (.592, .140), (.602, -.090), (.962, -.090), (.945, .105), (1.010, .160), (1.790, .160), (1.862, .222), (1.882, .352)][::-1]
    L = sh.rounded(P, (.016, .02, .05, .04, .05, .04, .016, .016, .03, .05, .035, .016)[::-1], 3); m = b.mark()
    sh.prism(b, L, sh.through('x'), sh.soft_edge(-WL, WL, .014), 'lower', longest=.5, dens=.85, side_dens=.6)
    def cuts(t):
        sh.prism(t, sh.rect(MAG_WIDE + .014, MAG_DEEP + .014, .034, 3), lambda x, f, h: mag_at(h, x, f), [(0, -.070), (0, .560)], 'well', dens=.3)
        for s in (1, -1):
            for y in (1.200, 1.345, 1.490): sh.prism(t, sh.stadium((y - .020, .208), (y + .020, .286), .0190, 4), side(s), [(0, WL - .022), (0, WL + .0012)], 'lower', cap_pid='slot', dens=.5)
    sh.carve(b, tool(cuts), m)
    # the mouth of the well: a steel collar
    sh.prism(b, sh.rect(.300, .392, .042, 3), lambda x, f, h: mag_at(.420 + h, x, f), [(.010, 0), (0, .010), (0, .068), (.009, .078)], 'lip', [sh.Hole(sh.rect(MAG_WIDE + .009, MAG_DEEP + .009, .032, 3), .006)], .8)
    # the grip: rings from inside the lower half down to its foot
    rows = [(.190, -.018, .196, .110, 0), (.146, -.010, .166, .096, 1), (.092, -.004, .142, .090, 3), (.010, -.004, .131, .090, 7), (-.090, -.022, .131, .095, 12), (-.200, -.058, .135, .097, 16), (-.330, -.104, .140, .094, 18), (-.386, -.120, .150, .097, 18), (-.402, -.125, .148, .095, 18), (-.410, -.127, .138, .086, 18)]
    G = []
    for z, y, d, w, t in rows: t = math.radians(t); G.append([(x, y + f * math.cos(t), z - f * math.sin(t)) for x, f in sh.rect(2 * w, 2 * d, min(.066, w * .74), 4)])
    K = len(G[0]); I = sh.grid(b, G, 'grip', parts=[(0, K // 2, 1), (K // 2, K, 1)]); sh.cap(b, I[-1], 'grip', DOWN, .5)
    # the guard: from the well's foot back into the grip
    p = sh.spline([(.620, -.062), (.520, -.090), (.380, -.099), (.260, -.092), (.178, -.064), (.120, -.024), (.075, .004)], t=np.array([0, .10, .24, .40, .54, .65, .75, .86, 1])); sh.sweep(b, p, [.060, .056, .052, .050, .050, .051, .054, .058, .060], [.028, .025, .0230, .0225, .0225, .0232, .0255, .030, .034], .010, 'grip', dens=.7)

def plate(b):
    """The steel plate that closes the receiver at the back, and in it the mast with its five lamps."""
    P = [(-.127, .205), (.127, .205), (.127, .540), (.101, .566), (.101, .630), (-.101, .630), (-.101, .566), (-.127, .540)]; L = sh.rounded(P, (.022, .022, .012, .010, .018, .018, .010, .012), 3)
    w = lambda z: mast(z) + .022; sky = sh.rounded([(-w(.226), .226), (w(.226), .226), (w(.545) + .006, .560), (.036, .604), (-.036, .604), (-w(.545) - .006, .560)], (.012, .012, .02, .03, .03, .02), 3)
    sh.prism(b, L, back, sh.soft_edge(-.018, .020, .006, 0), 'plate', [sh.Hole(sky, .003, .0155, 'plate', 'night', 1.3)], 2.0, caps=(False, True), side_dens=.8)
    def bar(p, q, w, top=.0195, pid='mast'): p, q = np.array(p, float), np.array(q, float); d = (q - p) / np.linalg.norm(q - p); n = np.array([-d[1], d[0]]) * w; sh.plate(b, [p - n, q - n, q + n, p + n], back, [(0, .0035), (.0016, top)], pid, 2.0)
    for s in (1, -1): bar((s * mast(.227), .227), (s * mast(.548), .548), .0070, .0200)
    for z in GIRTS: e = mast(z) - .004; bar((-e, z), (e, z), .0042, .0180)
    for i, (a, c) in enumerate(zip(GIRTS, GIRTS[1:])):
        o = np.array([0, LAMPS[i]])
        for s in (1, -1):
            for z in (a, c): e = np.array([s * (mast(z) - .003), z]); d = (o - e) / np.linalg.norm(o - e); bar(e, o - d * .024, .0040, .0165)
    for i, z in enumerate(LAMPS):
        sh.plate(b, sh.circle(.0300, 12) + (0, z), back, [(0, .0035), (0, .0205)], 'boss', 1.1); sh.vial(b, back(0, z, .0203), BACK, .042, glass='vialred' if i == 4 else 'vial', rim=.0055, seg=12)
    T = sh.Twins()
    for x, z in ((-.108, .224), (.108, .224), (-.1085, .515), (.1085, .515)):
        with T: sh.screw(b, back(x, z, .020), BACK, .0115, 35, 'slot', .0050, .0030, seg=12, dens=1.3)

def fittings(b):
    """Pins, the selector, the catch, the hinge's lugs, the loop the crystal hangs from."""
    T, U = sh.Twins(), sh.Twins()
    for s in (1, -1):
        for y, z in ((-.262, .262), (.470, .236)):
            with T if s > 0 else U: sh.turned(b, [(-.003, .0195), (.0045, .0195), (.0065, .016)], 'pin', (s * WL, y, z), (s, 0, 0), 9, caps=(False, True), dens=1.2)
    c = (-WL, .092, .262); sh.turned(b, [(-.003, .027), (.010, .027), (.013, .024)], 'selector', c, LEFT, 12, caps=(False, True)); f = sh.look_frame(c, LEFT)          # seen from the left its a runs to the back
    sh.plate(b, sh.rounded([(-.088, -.0085), (0, -.012), (0, .012), (-.094, .0085)], .006, 2), f, [(0, .004), (.0005, .015), (.0035, .018)], 'selector'); sh.turned(b, [(-.003, .016), (.005, .016), (.007, .012)], 'selector', (WL, .092, .262), RIGHT, 9, caps=(False, True))
    sh.box(b, (-WL - .014, .560, .196), (-WL + .004, .640, .262), 'catch', .005, 'x', r=.012, seg=1)
    sh.box(b, (-.034, .556, -.066), (.034, .592, .040), 'catch', .007, 'x', r=.012, seg=1)
    for z in (.300, .508): sh.box(b, (.100, -.362, z), (.212, -.288, z + .052), 'hinge', .007, 'z', r=.018, seg=1)
    sh.turned(b, [(-.142, .011), (-.138, .0155), (.138, .0155), (.143, .010)], 'pin', HINGE, UP, 10)
    sh.turned(b, [(-.004, .014), (.046, .014), (.049, .010)], 'pin', (W, .985, .395), RIGHT, 9, caps=(False, True))

TAPE = (.395, .4425, 1.6)                              # its middle (along, up) and how crooked it was stuck on, in degrees
def tape(b):
    c, n = np.array([-(W - .0065), TAPE[0], TAPE[1]]), 9; t = math.radians(TAPE[2]); f = lambda a, z, h: c + np.array([-h, -(a * math.cos(t) - z * math.sin(t)), a * math.sin(t) + z * math.cos(t)]); rng = np.random.default_rng(4); G = []       # a runs to the back, as one reads
    for i, a in enumerate(np.linspace(-.262, .262, n)):
        end = i in (0, n - 1); lift = .0035 * (abs(a) / .262) ** 8; G.append([f(a + (rng.normal() * .004 + .010 * math.sin(j * 2.1 + i) if end else 0), z * (1 + rng.normal() * .012), (h if not end else h * .6) + lift + (rng.normal() * .0006 if 0 < j < 4 else 0)) for j, (z, h) in enumerate(((-.055, -.001), (-.053, .0042), (0, .0050), (.053, .0042), (.055, -.001)))])
    sh.grid(b, G, 'tape', closed=False, out=LEFT, dens=1.5)

def body():
    b = sh.Obj('Body'); cover(b); lower(b); plate(b); fittings(b); tape(b); return b

# ── the other pieces ─────────────────────────────────────────────────────────
def barrel():
    r = sh.Obj('Barrel', at=(0, BREECH, BORE)); at = (0, 0, BORE); lug = lambda a, y: 1.24 if 2.181 < y < 2.219 and min(abs((a - q + 180) % 360 - 180) for q in (90, 210, 330)) < 23 else 1.0
    sh.turned(r, [(-.986, .082), (-BREECH - .008, .082), (-BREECH, .074)], 'breech', at, BACK, 14, bore=[(-BREECH, .042), (-BREECH - .006, .037), (-BREECH - .07, .036)], dens=.7)
    sh.turned(r, [(.984, .0560), (NOSE - .008, .0560)], 'barrel', at, FRONT, 12, caps=(False, False), dens=.25)
    notch = lambda a, y: .92 if (a % 45) < 16 and y > NOSE + .012 else 1.0
    sh.turned(r, [(NOSE - .010, .0815), (NOSE + .0125, .0815), (NOSE + .044, .0815), (NOSE + .053, .0730)], 'collar', at, FRONT, 24, flute=notch, cap_dens=.6)
    sh.turned(r, [(NOSE + .040, .0560), (2.180, .0560), (2.182, .0560), (2.218, .0560), (2.220, .0560), (CROWN - .007, .0560), (CROWN, .0500)], 'barrel', at, FRONT, 28, bore=[(CROWN, .0385), (CROWN - .006, .0335), (CROWN - .30, .0335)], mouth_pid='crown', caps=(False, True), flute=lug)
    return r

def bolt():
    o = sh.Obj('Bolt', at=(0, BREECH - .008, BORE), slides=BACK, far=.340); m = o.mark()
    P = [(-.106, .424), (-.050, .424), (-.044, .440), (.044, .440), (.050, .424), (.106, .424), (.106, .526), (.082, .552), (.082, .604), (.066, .619), (-.066, .619), (-.082, .604), (-.082, .552), (-.106, .526)]
    sh.prism(o, sh.rounded(P, (.006, 0, 0, 0, 0, .006, .008, .006, .010, .010, .010, .010, .006, .008), 2), sh.through('y'), sh.soft_edge(.420, BREECH - .008, .006, seg=1), 'bolt', [sh.Hole(sh.circle(.036, 14) + (0, BORE), .003, .020, floor='slot')], longest=.3)
    sh.carve(o, tool(lambda t: sh.turned(t, [(0, .024), (.030, .024), (.0345, .0285)], 'boltcut', (0, .640, .586), UP, 16), lambda t: sh.box(t, (.098, .800, .458), (.112, .960, .490), 'boltcut', .003, 'x')), m)
    sh.plate(o, sh.rect(.108, .024, .006, 2, (.858, .474)), side(1), [(0, .098), (0, .1065), (.0015, .108)], 'extractor')
    return o

def charge():
    o = sh.Obj('Charge', at=(-W, 1.605, .494), slides=BACK, far=.415); sh.box(o, (-W - .006, 1.562, .4765), (-.080, 1.646, .5115), 'carrier', .004, 'x', r=.012, seg=1)
    out = np.array([-.80, .20, .56]); out /= np.linalg.norm(out); f = sh.look_frame((-W + .004, 1.604, .494), out, (0, .42, .90)); L = sh.rounded([(-.027, -.017), (.027, -.017), (.027, .017), (-.027, .017)], .011, 3)
    sh.prism(o, L, f, [(.004, -.004), (.004, .040), (-.005, .108), (-.006, .140), (.004, .152)], 'handle', caps=(False, True)); return o

def trigger():
    o = sh.Obj('Trigger', at=(0, .352, .196), turns=RIGHT, degrees=-13); p = sh.spline([(.350, .205), (.342, .150), (.336, .095), (.350, .045), (.378, .012)], t=np.linspace(0, 1, 6)); sh.sweep(o, p, .021, [.020, .017, .0135, .012, .010, .007], .005, 'trigger'); return o

def stock():
    s = sh.Obj('Stock', at=HINGE, turns=UP, degrees=-180, rest='folded'); fr = sh.through('x', STX)
    O = [(-.300, .310), (-.170, .262), (.965, -.040), (1.022, -.040), (1.022, .614), (-.255, .592), (-.300, .550)]; H = [(-.185, .345), (.962, .040), (.962, .545), (-.185, .527)]
    sh.prism(s, sh.rounded(O, (.02, .10, .03, .012, .014, .04, .03), 3), fr, sh.soft_edge(-.030, .030, .010), 'stock', [sh.Hole(sh.rounded(H, (.03, .03, .04, .03), 3), .008, dens=.5)], .85, longest=.5, side_dens=.7)
    sh.box(s, (.142, -.362, .3585), (.232, -.240, .5015), 'hinge', .007, 'z', r=.018, seg=1)
    sh.prism(s, sh.rounded([(1.018, -.052), (1.074, -.040), (1.088, .16), (1.090, .42), (1.080, .628), (1.018, .628)], (.014, .024, 0, 0, .022, .014), 3), fr, sh.soft_edge(-.046, .046, .013), 'butt', longest=.5)
    zt = lambda y: .5695 + .0168 * (y - .2)                                                                    # the middle of the upper bar
    def sleeve(y0, y1, up, pid, dens=1.3): sh.grid(s, [[(STX + x, y, zt(y) + z) for x, z in sh.rect(.060 + 2 * u, .064 + 2 * u, .012 + u, 3)] for y, u in ((y0, .001), (y0 + .003, up), (y1 - .003, up), (y1, .001))], pid, dens=dens)
    sleeve(-.130, .075, .0075, 'coil'); sleeve(.170, .520, .0110, 'cord')
    x = STX + .030                                                                                                 # the coil's two ends: one to a screw at the hinge, one hooked under the cord
    sh.tube(s, [(x, -.122, .560), (x + .012, -.150, .540), (x + .010, -.190, .470), (x + .006, -.215, .440)], .0045, 'coil', 3, caps=(False, False)); sh.screw(s, (.232, -.222, .435), RIGHT, .013, 60, 'slot', .005, .003, seg=10)
    sh.tube(s, [(x, .068, .575), (x + .014, .100, .565), (x + .012, .140, .572), (x + .004, .178, .580)], .0045, 'coil', 3, caps=(False, False))
    for d, e in ((.0, .055), (.022, .035)): sh.tube(s, [(STX + .034, .490 + d, .570), (STX + .048, .505 + d, .545), (STX + .046, .512 + d * 1.6, .500), (STX + .043, .505 + d * 2.2, .500 - e)], .0105, 'cord', 5, caps=(False, True), dens=1.0)
    return s

def sight():
    s = sh.Obj('Sight', at=(0, -.150, TOP)); t = np.radians(np.linspace(-52, 232, 19)); R, r = .072, .0555
    sh.box(s, (-.060, -.275, TOP - .003), (.060, -.040, TOP + .026), 'sight', .006, 'x', r=.010, seg=1)
    L = np.r_[[(-.046, TOP + .020), (.046, TOP + .020)], np.stack([R * np.cos(t), AIM + R * np.sin(t)], 1)]; sh.prism(s, L, sh.through('y'), sh.soft_edge(-.170, -.132, .005, seg=1), 'sight', [sh.Hole(sh.circle(r, 22) + (0, AIM), .003, pid='ring')], 1.2)
    sh.prism(s, sh.rounded([(-.262, TOP + .02), (-.052, TOP + .02), (-.110, .735), (-.200, .735)], .008, 2), sh.through('x'), sh.soft_edge(-.034, .034, .005, seg=1), 'sight')
    sh.turned(s, [(0, .021), (.020, .021), (.024, .017)], 'knob', (.032, -.105, .690), RIGHT, 12, caps=(False, True))
    y = 1.755; sh.prism(s, sh.circle(.0745, 18, math.pi / 18) + (0, AIM), sh.through('y'), sh.soft_edge(y - .062, y + .062, .0035, seg=1), 'sight', [sh.Hole(sh.circle(.0590, 16) + (0, AIM), .0025, pid='ring', dens=.5)])
    sh.prism(s, sh.rounded([(y - .135, TOP - .002), (y + .105, TOP - .002), (y + .056, .738), (y - .056, .738)], .008, 2), sh.through('x'), sh.soft_edge(-.032, .032, .006, seg=1), 'sight', [sh.Hole(sh.rounded([(y - .070, .658), (y + .048, .658), (y + .020, .708), (y - .022, .708)], .006, 2), .003)])
    sh.box(s, (-.0110, y - .012, .728), (.0110, y + .012, AIM), 'post', .0015, 'y', seg=1); return s

def magazine():
    g = sh.Obj('Mag', at=mag_at(0, 0, 0), slides=(0, math.sin(LEAN), -math.cos(LEAN)), far=.620); m = g.mark()
    M = sh.magazine(g, MAG_TOP, MAG_LONG, MAG_DEEP, MAG_WIDE, 'mag', math.degrees(LEAN), hollow=True, foot=None, r=.030, wall=.0140, dens=.82)
    def windows(t):
        for c in (.685, .910, 1.135): sh.prism(t, sh.stadium((c - .038, 0), (c + .038, 0), .021, 4), lambda a, f, h: M.put(a, h, f), [(0, -.2), (0, .2)], 'magcut')
    sh.carve(g, tool(windows), m)
    T = sh.Twins()
    for q in (1, -1):                                                                                             # what lies behind the windows: the side of a column of rounds
        S_ = [(.685 + k * .075 + d, u) for k in range(-1, 8) for d, u in ((-.0375, 0), (-.019, .85), (.019, .85))] + [(1.2475, 0)]
        sh.grid(g, [[M.put(a, q * (.043 + .0235 * u), f) for f in (-.056, .056)] for a, u in S_], 'rounds', closed=False, out=(q, 0, 0), dens=.7)
    for i, x in enumerate((.020, -.030)):                                                                         # the two rounds that wait on top
        q, ax = M.put(.010 + i * .044, x, -.100), (0, math.cos(LEAN), math.sin(LEAN)); sh.turned(g, ([(0, .0345), (.007, .0355), (.010, .0300), (.016, .0355)] if not i else [(0, .0355)]) + [(.130, .0350)], 'case', q, ax, 8, caps=(True, False)); sh.turned(g, [(.128, .0335), (.160, .0300), (.184, .0190), (.194, .0070)], 'bullet', q, ax, 8, caps=(False, True))
    L = sh.rect(MAG_WIDE + .024, MAG_DEEP + .028, .034, 3); sh.prism(g, L, lambda x, f, h: M.put(MAG_LONG - .010 + h, x, f), [(.004, 0), (0, .004), (0, .026), (.004, .034), (.014, .038)], 'magfoot')
    return g

def charm():
    c = sh.Obj('Charm', at=(-W - .012, -.205, .525), turns=RIGHT, degrees=24); x = -W - .024
    sh.chain(c, [(x, -.205, .514), (x, -.205, .432)], .0090, .0265, 'chain', sides=5)
    sh.box(c, (x - .018, -.252, .300), (x + .018, -.158, .418), 'crystal', .005, 'x', r=.010, seg=1); sh.prism(c, sh.rect(.076, .100, .010, 3, (-.205, .359)), sh.through('x'), [(.0025, x - .0230), (0, x - .0205), (0, x - .015)], 'crystalface', dens=1.7, caps=(True, False))
    for y in (-.228, -.182): sh.turned(c, [(0, .0075), (.034, .0075), (.038, .004)], 'prong', (x, y, .302), DOWN, 6, caps=(False, True))
    return c

def shape(name='UMP45'):
    G = sh.begin(HERE, name, 'SMG')
    def dome(x, y, z): return np.minimum.reduce([np.sqrt(((x / .0230) ** 2 + ((z - q) / .0230) ** 2 + ((y - PLATE - .0005) / .0148) ** 2)) for q in LAMPS]) * .02 - .02
    sh.shading('vial', dome); sh.shading('vialred', dome); body(); barrel(); stock(); sight(); magazine(); bolt(); charge(); trigger(); charm()
    for i, q in enumerate(G.lights): q['color'] = [1.0, .13, .04] if i == 4 else [1.0, .56, .16]          # four warm lamps, and the red one that high masts carry on top
    return G

POINTS = dict(Grip=(0, 0, 0), Muzzle=(0, CROWN + .01, BORE), Sight=(0, -.150, AIM), Support=(0, 1.400, .140))
