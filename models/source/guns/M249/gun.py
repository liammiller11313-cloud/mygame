"""gun.py: the shape of the M249 after the owner's own model. A prop for a video game: the outside only, and what the open cover lets one see.

Studs, 5.9 to a meter. Muzzle +Y, top +Z, right +X, (0, 0, 0) = the middle of the closed hand. What it shares with its family is in families/belt.py."""
import sys, os, math
HERE = os.path.dirname(os.path.abspath(__file__)); [sys.path.insert(0, q) for q in (os.path.join(HERE, '..', '..', 'kit'), os.path.join(HERE, '..', '..', 'families')) if q not in sys.path]
import numpy as np, shape as sh, belt
from belt import UP, DOWN, BACK, FRONT, RIGHT, LEFT, side, above, below, tool, cut, loft, slab
NAME, CLASS = 'M249', 'LMG'
HW, LOW, EDGE, BORE = .148, .330, .800, .728            # half the receiver's width, its underside, where the cover lies on it, the barrel's middle
REAR, NOSE, HINGE = -.660, 1.470, (1.262, .905)         # the receiver's back and front, the pin the cover turns on (y, z)
CY, CTOP = (-.450, 1.194), 1.020                        # the cover along the gun, its top without the rail
MUZ, AIM, FSY = 4.200, 1.150, 3.430                     # the muzzle, the line of aim, the front sight's post
TRAY, RL, RR = .838, .336, .0285                        # the tray's face; how long and how thick (half) a round is
RY, RZ = .775, .869                                     # where the rounds' bases lie, their middle in the tray
WAY = [(-.335, .392), (-.340, .480), (-.338, .600), (-.322, .705), (-.272, .800), (-.195, .857), (-.120, RZ), (.030, RZ)]
GAS, PITCH = .528, .0780
FOOT, LEGY = (1.05, 3.420, -.560), 3.122                              # where the bipod's right leg ends
P = lambda *q: [(a, b) for a, b in q]

def body():
    b = sh.Obj('Body'); m = b.mark()
    # the receiver: a pressed box, open above, with the bolt's channel in it
    sh.prism(b, sh.rounded([(-HW, LOW), (HW, LOW), (HW, EDGE), (-HW, EDGE)], (.030, .030, .004, .004), 3), sh.through('y'), sh.soft_edge(REAR + .10, NOSE, .008, seg=1), 'receiver', longest=.4, dens=1.15)
    cut(b, m, lambda t: sh.box(t, (-.092, -.430, .610), (.092, 1.205, .90), 'channel', 0, 'y', r=.012, seg=1, dens=.7),
              lambda t: sh.prism(t, sh.stadium((.560, .640), (1.170, .640), .0235, 5), sh.through('x'), [(0, .060), (0, HW + .02)], 'slotedge', dens=.6),                   # where the charging handle runs
              lambda t: sh.prism(t, sh.rounded([(.360, .425), (.650, .425), (.650, .560), (.360, .560)], .016, 3), sh.through('x'), [(0, .070), (0, HW + .02)], 'portedge', dens=.9))
    # pressed ribs and the rail the bolt runs on, seen from outside as a long step
    for s in (1, -1): sh.stamp(b, sh.stadium((-.36, .722), (.40 if s > 0 else 1.10, .722), .026, 3), side(s, HW), 'receiver', .011, .012, 1.1)
    sh.stamp(b, sh.rounded(P((-.50, .400), (.30, .400), (.30, .500), (.10, .540), (-.50, .540)), .030, 2), side(1, HW), 'receiver', .008, .012, 1.1); sh.stamp(b, sh.rounded(P((-.50, .400), (.42, .400), (.42, .610), (-.50, .610)), .030, 2), side(-1, HW), 'receiver', .008, .012, 1.1)
    sh.turned(b, [(.362, .043), (.548, .043), (.556, .030), (.648, .030)], 'carrier', (.088, 0, .492), FRONT, 10, caps=(False, False), dens=1.0)                                  # the bolt behind it
    # the port's little door hangs open under it
    sh.prism(b, sh.rounded(P((.372, .352), (.638, .352), (.638, .428), (.372, .428)), .010, 2), side(1, HW), [(0, .001), (0, .009), (.003, .013)], 'door', caps=(False, True), dens=1.1); sh.turned(b, [(.366, .009), (.644, .009)], 'door', (HW + .006, 0, .428), FRONT, 5, dens=.9)
    # the back block with its two pins; the ring the stock's tube is screwed into
    sh.prism(b, sh.rounded(P((REAR, .372), (-.602, .285), (-.545, .262), (-.470, .300), (-.420, .345), (-.420, .790), (-.462, .790), (-.462, .955), (REAR + .012, .962), (REAR, .930)), (0, .02, .02, 0, 0, 0, 0, .012, .02, 0), 2), sh.through('x'), sh.soft_edge(-HW - .006, HW + .006, .012, seg=1), 'endblock', dens=1.25)
    sh.turned(b, [(-.004, .150), (.032, .148)], 'endblock', (0, REAR, .520), BACK, 16, caps=(False, True), dens=1.0)
    belt.studs(b, [((s * (HW + .006), -.545, z), (s, 0, 0)) for s in (1, -1) for z in (.600, .872)], .0250, .009, 'pin', 6)
    # the block in front: the barrel's bed, the ears the cover hangs in
    slab(b, 1.225, NOSE + .004, .700, .846, HW + .004, 'trunnion', (.0, .0, .03, .0), .010, 1.1)
    slab(b, 1.392, NOSE + .004, .84, 1.012, .106, 'bed', (0, 0, .02, .05), .010, 1.2)
    for s in (1, -1): slab(b, 1.205, 1.330, .80, .958, .014, 'trunnion', (0, 0, .045, .045), .004, 1.1, x=s * (HW - .008))
    sh.turned(b, [(-HW - .018, .027), (HW + .018, .027)], 'pin', (0, *HINGE), RIGHT, 10, dens=.8)
    belt.studs(b, [((s * HW, y, z), (s, 0, 0)) for s, y, z in ((1, 1.34, .620), (-1, 1.34, .620), (-1, .20, .665))])
    # the second way to feed it: the magazine's well low on the left, with its flap shut
    sh.prism(b, sh.rounded(P((.760, .390), (1.150, .390), (1.150, .640), (.760, .640)), (.02, .02, .012, .012), 2), side(-1, HW), sh.soft_edge(-.004, .030, .008, 0, 1), 'well', caps=(False, True), dens=.9); sh.prism(b, sh.rounded(P((.795, .425), (1.115, .425), (1.115, .605), (.795, .605)), 0, 2), side(-1, HW + .029), [(0, 0), (0, .006), (.003, .009)], 'door', caps=(False, True), dens=1.0)
    sh.turned(b, [(.780, .012), (1.130, .012)], 'door', (-HW - .033, 0, .614), FRONT, 5, dens=.8)
    # the bed of the box: two rails under the receiver and the latch in front of them
    for s in (1, -1): sh.box(b, (s * .075, .640, LOW - .030), (s * .118, 1.300, LOW + .006), 'bracket', 0, 'y', seg=1, dens=.7)
    sh.box(b, (-.075, .660, LOW - .012), (.075, 1.290, LOW + .004), 'bracket', 0, 'y', seg=1, dens=.6); slab(b, 1.318, 1.392, .262, LOW + .006, .048, 'latch', (.02, .02, 0, 0), .006, .8)
    # what lies in the channel: the bolt's carrier with its roller, the spring behind it on its rod
    sh.prism(b, sh.rounded(P((-.078, .640), (.078, .640), (.078, .745), (.045, .775), (-.045, .775), (-.078, .745)), (0, 0, .01, .012, .012, .01), 2), sh.through('y'), sh.soft_edge(.030, .640, .008, seg=1), 'carrier', dens=.9); sh.turned(b, [(.768, .030), (.816, .028)], 'carrier', (0, .180, 0), UP, 10, caps=(False, True), dens=1.0)
    sh.box(b, (-.020, .300, .770), (.020, .600, .789), 'carrier', .004, 'y', seg=1, dens=.8); belt.coils(b, (0, -.428, .700), (0, .032, .700), .046, seg=10, dens=1.1)
    belt.tray(b, .655, 1.200, TRAY, HW, .052, (.046, .335), guides=(.74,))
    # the gas tube under the barrel, its regulator, the ring at its end; the block it shares with the bipod's head
    sh.turned(b, [(2.90, .076), (3.592, .076)], 'gastube', (0, 0, GAS), FRONT, 16, caps=(False, False), dens=.9, split=1)
    sh.turned(b, [(3.586, .080), (3.596, .097), (3.671, .095)], 'gascap', (0, 0, GAS - .008), FRONT, 12, caps=(True, False), bore=[(3.671, .050), (3.640, .044)], bore_pid='void', dens=1.0); sh.box(b, (-.020, 3.602, GAS - .148), (.020, 3.655, GAS - .080), 'gascap', 0, 'y', seg=1, r=0)
    return b

def grip():
    """The trigger's housing with the guard, the grip and the button of the safety: one part on the real one too."""
    g = sh.Obj('Grip'); sh.prism(g, sh.rounded(P((-.255, .322), (-.200, .275), (.300, .262), (.575, .262), (.602, .286), (.608, .334), (-.255, .334)), (.01, .03, .02, .02, .015, 0, 0), 2), sh.through('x'), sh.soft_edge(-.094, .094, .012, seg=1), 'housing', dens=1.0)
    rows = [(.300, .138, .198, .078, 24), (.200, .100, .188, .078, 29), (.100, .050, .180, .080, 32), (-.110, -.086, .198, .087, 31), (-.290, -.190, .218, .087, 23), (-.306, -.198, .206, .076, 22)]; G = []
    for z, y, d, w, t in rows:
        t = math.radians(t); G.append([(x * (1 - .16 * max(f, 0) / d), y + f * math.cos(t), z - f * math.sin(t)) for x, f in sh.rounded([(-w, -d), (w, -d), (w, d), (-w, d)], (w * .92, w * .92, w * .62, w * .62), 4)])
    K = len(G[0]); I = sh.grid(g, G, 'grip', parts=[(0, K // 2, 1.15), (K // 2, K, 1.15)]); sh.cap(g, I[-1], 'grip', DOWN, .8)
    p = sh.spline(P((.292, .245), (.278, .168), (.290, .086), (.336, .056), (.415, .050), (.548, .050), (.592, .066), (.603, .130), (.598, .275)), t=np.array([0, .27, .37, .72, .80, 1])); sh.sweep(g, p, .038, .0125, .004, 'housing', dens=.9)
    for s in (1, -1): sh.turned(g, [(-.003, .0265), (.016, .0235)], 'button', (s * .094, .185, .306), (s, 0, 0), 10, caps=(False, True), dens=1.3)
    return g
def trigger():
    o = sh.Obj('Trigger', at=(0, .366, .300), turns=RIGHT, degrees=-13); p = sh.spline(P((.366, .300), (.370, .235), (.358, .180), (.344, .130), (.350, .092)), t=np.linspace(0, 1, 5)); sh.sweep(o, p, [.022, .021, .020, .019, .016], [.028, .022, .018, .015, .010], .005, 'trigger', dens=1.1); return o

def cover():
    """The feed cover: pressed, hollow, hung at its front end. The belt goes in under its left edge, the links come out under its right one."""
    c = sh.Obj('Cover', at=(0, *HINGE), turns=RIGHT, degrees=-74); c.moves['handle'] = [-.14, CY[0] - .02, 1.150]; w = HW + .010; m = c.mark()
    U = P((-w, EDGE + .003), (-w, .958), (-.128, CTOP), (.128, CTOP), (w, .958), (w, EDGE + .003), (w - .014, EDGE + .003), (w - .014, .952), (.121, CTOP - .016), (-.121, CTOP - .016), (-w + .014, .952), (-w + .014, EDGE + .003)); sh.prism(c, sh.rounded(U, (0, .02, .02, .02, .02, 0, 0, 0, 0, 0, 0, 0), 2), sh.through('y'), [(0, CY[0]), (0, CY[1])], 'cover', dens=1.2, longest=.30)
    door = lambda s, a, b, z: lambda t: sh.prism(t, sh.rounded(P((a, .70), (b, .70), (b, z), (a, z)), (0, 0, .018, .018), 3), sh.through('x'), [(0, s * .05), (0, s * .30)], 'coveredge', dens=.6)
    cut(c, m, door(-1, .640, 1.260, .926), door(1, .800, 1.120, .905))
    # its ends: the latch's block at the back, the knuckles in front
    slab(c, CY[0], CY[0] + .070, EDGE + .010, .990, w - .010, 'latchblock', .012, .008, 1.1); [sh.box(c, (s * (w - .004), CY[0] + .010, .842), (s * (w + .022), CY[0] + .085, .905), 'latch', .006, 'y', seg=1, r=0, dens=1.2) for s in (1, -1)]
    slab(c, 1.150, 1.292, .862, 1.012, .116, 'cover', (.02, .045, .06, .01), .006, .9)
    # the bosses, the rail
    for s in (1, -1): x = sorted((s * .112, s * .234)); sh.box(c, (x[0], .772, .944), (x[1], 1.018, 1.009), 'cover', .008, 'y', seg=1, r=0, dens=1.1)          # where the belt goes in and the links come out it stands out on both sides
    belt.rail(c, lambda a, q, h: np.array([q, .118 + a, CTOP - .001 + h]), 1.066, .124, .060, .0625, .029, .024, dens=1.25)
    # inside: the lever the bolt's roller drives, its pivot, the slide with the pawls and their springs, the leaves that hold the rounds down, pressed ribs
    z0 = CTOP - .016; dn = below(z0); belt.feed_works(c, z0, (-.330, .760), .420, (.800, .985), (1.000, 1.140), seg=10)
    for x in (-.098, .092): sh.stamp(c, sh.stadium((x, -.280), (x, .600), .0125, 3), dn, 'coverin', .008, .006, 1.0)
    belt.studs(c, [((x, y, z0), DOWN) for x, y in ((.085, .02), (-.085, 1.135), (.085, 1.135))], .0125, .007, 'pinhead', 8)
    rear_sight(c); return c
def rear_sight(c):
    """On the lid's back end: a base, two round cheeks, the ring between them, the drum for the height on the right, the knob for the side on the left."""
    slab(c, -.440, .118, CTOP - .004, CTOP + .042, .098, 'sight', (0, 0, .012, .02), .006, 1.3)
    E = sh.rounded(P((-.462, 1.035), (-.436, 1.124), (-.350, 1.182), (-.250, 1.200), (-.170, 1.186), (-.120, 1.130), (-.100, 1.035)), (0, .06, .06, .06, .05, .03, 0), 2)
    for s in (1, -1): sh.prism(c, E, side(s, .080), sh.soft_edge(0, .024, .006, seg=1), 'sight', [sh.Hole(sh.circle(.020, 8) + (-.250, 1.120), .002, dens=.6)] if s < 0 else (), 1.3)
    f = lambda a, q, h: np.array([a, -.262 - h, AIM + q]); m = sh.circle(.030, 14, math.pi / 14); L = np.array([(.052 * math.cos(t), .052 * math.sin(t)) for t in np.radians(np.linspace(-52, 232, 13))]); L = np.r_[L, [(-.032, -.096), (.032, -.096)]]; sh.prism(c, L, f, sh.soft_edge(-.012, .012, .004, seg=1), 'peep', [sh.Hole(m, 0, pid='peepin', dens=1.0)], 1.6)
    sh.turned(c, [(-.080, .012), (.080, .012)], 'pin', (0, -.262, 1.066), RIGHT, 8, caps=(False, False), dens=.7)
    sh.turned(c, [(-.006, .053), (.004, .057), (.045, .055)], 'drum', (.100, .046, 1.096), RIGHT, 14, caps=(True, True), dens=1.4)
    slab(c, -.020, .112, 1.050, 1.118, .034, 'sight', (0, 0, .03, .03), .005, 1.1, x=.068); sh.turned(c, [(-.004, .030), (.006, .036), (.042, .034)], 'drum', (-.098, -.185, 1.066), LEFT, 12, caps=(False, True), dens=1.4)

def mag():
    """A hundred rounds in a soft pouch: a hard plastic frame above with the belt's mouth on the left, green cloth under it, bound at its seams, a strap in front."""
    d = np.array((-.35, 0, -.94)); d /= np.linalg.norm(d); g = sh.Obj('Mag', at=(-.10, .960, -.05), slides=tuple(d), far=.86); g.moves['handle'] = [-.46, .960, -.54]; X0, X1, Y0, Y1 = -.500, .580, .682, 1.310
    def ring(z, i, bulge, front=0.0): return [(x, y) for x, y in sh.rounded([(X0 + i - bulge, Y0 + i - bulge * .4), (X1 - i + bulge, Y0 + i - bulge * .4), (X1 - i + bulge, Y1 - i + bulge * .4 - front), (X0 + i - bulge, Y1 - i + bulge * .4 - front)], (.06, .06, .06, .06), 3)]
    rows = [(-.284, .030, 0, .085), (-.270, .008, .000, .070), (-.205, .006, .012, .030), (-.140, .006, .020, .0), (-.080, .006, .022, 0), (.090, .006, .012, 0), (.205, .008, 0, 0)]; loft(g, rows, ring, 'cloth', 1.0, (True, False), 4, axis=2)
    # bindings round the bag's edges, webbing down its left side and over its front
    for z, i, bu, h in ((.190, .002, .002, .026),): G = [[(a, b, q) for a, b in ring(q, i - e, bu)] for q, e in ((z - .014, -.004), (z - .010, .006), (z + h - .010, .006), (z + h, -.004))]; sh.grid(g, G, 'webbing', dens=.9)
    for y in (.800, 1.110): sh.prism(g, sh.rect(.056, .480, 0, 1, (y, -.040)), side(-1, .508), [(0, -.012), (.003, .0165)], 'webbing', caps=(False, True), dens=.9)
    for y in (.800, 1.110): sh.prism(g, sh.rect(.080, .056, .010, 1, (y, .070)), side(-1, .5215), [(0, -.002), (.004, .015)], 'buckle', caps=(False, True), dens=1.0)
    # the hard frame: a tray upside down, the hooks that slide on the receiver's rails, the mouth
    sh.prism(g, sh.rounded([(X0 - .004, Y0 - .004), (X1 + .004, Y0 - .004), (X1 + .004, Y1 + .004), (X0 - .004, Y1 + .004)], .045, 3), sh.through('z'), sh.soft_edge(.200, .286, .014, 0, 1), 'frame', dens=1.0)
    for s in (1, -1): sh.box(g, (s * .128, .660, .280), (s * .160, 1.250, .318), 'frame', 0, 'y', seg=1, dens=.8)
    x0, x1, y0, y1 = -.418, -.262, .742, 1.152; sh.prism(g, sh.rounded([(x0, y0), (x1, y0), (x1, y1), (x0, y1)], .020, 2), sh.through('z'), sh.soft_edge(.280, .372, .008, 0, 1), 'frame', [sh.Hole(sh.rounded([(x0 + .022, y0 + .018), (x1 - .022, y0 + .018), (x1 - .022, y1 - .018), (x0 + .022, y1 - .018)], .010, 2), .003, .085, 'mouthin', 'void', .7)], 1.1)
    return g
def rounds():
    o = sh.Obj('Belt', at=(-.340, .940, .392), turns=(0, -1, 0), degrees=38); o.moves['handle'] = [-.40, .94, .92]; o.moves['on'] = 'Mag'; belt.belt(o, WAY, PITCH, RL, RR, RY, first=3, deep=2); return o
def charge():
    """The charging handle: a flat arm in its slot, a plastic grip that points out and a little back."""
    o = sh.Obj('Charge', at=(HW, 1.120, .640), slides=BACK, far=.520); o.moves['handle'] = [.50, 1.080, .640]; sh.box(o, (HW - .055, 1.075, .620), (HW + .020, 1.165, .660), 'chargearm', 0, 'x', seg=1, dens=.9); sh.prism(o, sh.rounded(P((1.060, .598), (1.180, .598), (1.180, .682), (1.060, .682)), .02, 2), sh.through('x'), sh.soft_edge(HW + .012, HW + .034, .005, seg=1), 'chargearm', dens=1.1)
    m = o.mark(); sh.prism(o, sh.rounded(P((1.076, .606), (1.164, .606), (1.164, .674), (1.076, .674)), .026, 3), sh.through('x'), sh.soft_edge(HW + .034, HW + .170, .014, 0, 1), 'chargegrip', dens=1.2); sh.moved(o, m, lambda p: p + np.array([0, -.40 * max(p[0] - HW - .03, 0), 0])); return o

def barrel():
    r = sh.Obj('Barrel', at=(0, 1.40, BORE)); at = (0, 0, BORE)
    sh.turned(r, [(1.500, .082), (2.900, .090)], 'barrel', at, FRONT, 14, caps=(False, False), split=1, dens=.9); sh.turned(r, [(3.180, .079), (3.740, .077)], 'barrel', at, FRONT, 16, caps=(False, False), split=1, dens=1.0)
    # what brings the gas down into its tube
    slab(r, 2.940, 3.300, .586, BORE + .04, .056, 'gasblock', (.02, .02, 0, 0), .010, 1.0); sh.turned(r, [(2.888, .088), (2.898, .097), (3.180, .097), (3.186, .077)], 'gasblock', at, FRONT, 14, caps=(False, False), dens=1.0)
    # the front sight on its own post: a ring round the barrel, a tall leg that leans back, two ears round the post
    sh.turned(r, [(3.254, .078), (3.262, .086), (3.504, .086)], 'fsight', at, FRONT, 12, caps=(False, True), dens=1.0)
    L = sh.rounded(P((3.262, .790), (3.500, .790), (3.482, 1.010), (3.474, 1.128), (3.392, 1.128), (3.372, 1.030), (3.314, .940), (3.284, .860)), (0, 0, 0, 0, 0, .04, .04, .02), 2); sh.prism(r, L, sh.through('x'), sh.soft_edge(-.026, .026, .006, seg=1), 'fsight', [sh.Hole(sh.circle(.0225, 8) + (3.398, .945), 0, dens=.7)], 1.2)
    for s in (1, -1): slab(r, 3.394, 3.474, 1.098, 1.232, .0055, 'ear', (0, 0, .024, .024), 0, 1.1, x=s * .0345)
    sh.box(r, (-.043, 3.390, 1.090), (.043, 3.478, 1.112), 'fsight', .003, 'y', seg=1, dens=1.0); sh.turned(r, [(1.108, .017), (1.122, .017), (1.124, .0095), (AIM, .0080)], 'post', (0, FSY + .004, 0), UP, 8, caps=(False, True), dens=1.4)
    heat_shield(r); handle(r); return r
def heat_shield(r):
    """Pressed sheet over the barrel, two rows of holes one looks through, a rail on its back."""
    y0, y1, w = 1.672, 2.778, .128; H = [sh.circle(.0300, 8, math.pi / 8) + (y0 + .115 + .146 * i, .965) for i in range(7)] + [sh.circle(.0300, 8, math.pi / 8) + (y0 + .188 + .146 * i, .875) for i in range(6)]
    for s in (1, -1): sh.prism(r, sh.rounded(P((y0, .800), (y1, .800), (y1, 1.010), (y0, 1.010)), (.0, .0, .012, .012), 2), side(s), [(0, w - .040), (0, w)], 'shield', [sh.Hole(h, 0, .034, 'shieldhole', 'shieldin', .7) for h in H], 1.15, caps=(False, True), side_dens=.6)
    sh.box(r, (-w + .010, y0 + .002, .985), (w - .010, y1 - .002, 1.022), 'shield', .010, 'y', seg=1, dens=1.0); [sh.cap(r, r.add([(-w + .03, y, .80), (w - .03, y, .80), (w - .03, y, 1.0), (-w + .03, y, 1.0)]), 'shield', n, .7) for y, n in ((y0 + .006, BACK), (y1 - .006, FRONT))]
    belt.rail(r, lambda a, q, h: np.array([q, y0 + .010 + a, 1.018 + h]), y1 - y0 - .020, .124, .046, .0625, .029, .022, pid='railteal', dens=1.1)
    slab(r, 1.486, 1.640, BORE + .05, 1.040, .046, 'fsight', (0, 0, .03, .02), .008, 1.0)
def handle(r):
    """The carrying handle: it hangs on a collar of the barrel and stands up and to the right, clear of the line of aim, slanting forward."""
    a, b = np.array((.245, 1.440, 1.338)), np.array((.245, 2.045, 1.184)); d = (b - a) / np.linalg.norm(b - a); L = float(np.linalg.norm(b - a)); wave = [(0, .058), (.014, .074), (L - .010, .074), (L, .058)]
    sh.turned(r, wave, 'handle', a, d, 12, dens=1.1); p = [b - d * .02, b + d * .025 + (0, 0, -.010), b + (-.004, .040, -.060), np.array((.215, 2.090, 1.050)), np.array((.075, 2.090, .800))]; sh.tube(r, p, [.026] * 5, 'handlerod', 5, dens=.8, caps=(True, False)); sh.turned(r, [(2.050, .100), (2.130, .100)], 'handlerod', (0, 0, BORE), FRONT, 12, dens=.5)

def muzzle():
    o = sh.Obj('Muzzle', at=(0, 3.70, BORE)); m = o.mark(); a = 3.700; sh.turned(o, [(a, .078), (a + .010, .085), (a + .075, .085), (a + .084, .079), (a + .106, .086), (MUZ - .016, .087), (MUZ, .078)], 'hider', (0, 0, BORE), FRONT, 16, bore=[(MUZ, .058), (MUZ - .30, .024)], mouth_pid='crown', bore_pid='hiderin', bore_dens=.9, dens=1.2)
    def cuts(t):
        for i in range(5): w = math.radians(90 + 60 * (i - 2)); n = np.array([math.cos(w), 0, math.sin(w)]); u = np.array([-n[2], 0, n[0]]); sh.prism(t, sh.stadium((3.915, 0), (4.130, 0), .0135, 2), lambda p, q, h, n=n, u=u: n * h + u * q + np.array([0, p, BORE]), [(0, .044), (0, .12)], 'slotcut', dens=.7)
    sh.carve(o, tool(cuts), m); return o

def guard():
    """The smooth plastic handguard: flat sides, a round belly, open above under the heat shield."""
    g = sh.Obj('Guard'); m = g.mark()
    def sec(y, w, lo, hi, r): return sh.rounded([(-w, lo), (w, lo), (w, hi), (-w, hi)], (r, r, .022, .022), 3)
    loft(g, [(1.480, .156, .358, .806, .08), (1.560, .176, .350, .832, .085), (1.70, .182, .350, .838, .09), (2.540, .182, .350, .838, .09), (2.566, .176, .358, .836, .09), (2.572, .172, .396, .826, .08), (2.934, .150, .400, .820, .075)], sec, 'guard', 1.0, split=2)
    belt.rail(g, lambda a, q, h: np.array([-(.180 + h), 1.665 + a, .640 + q]), .930, .124, .058, .0775, .036, .024, pid='railblack', dens=1.0)
    sh.prism(g, sh.rounded(P((1.660, .572), (2.600, .572), (2.600, .708), (1.660, .708)), .030, 3), side(1, .180), sh.soft_edge(-.004, .056, .014, 0, 1), 'railcover', caps=(False, True), dens=1.0)
    return g

def stock():
    """A stock that slides on a round tube: a long rounded back, a web below it with a wavy edge, a ribbed rubber pad."""
    s = sh.Obj('Stock'); sh.turned(s, [(REAR + .02, .118), (-.86, .118)], 'tube', (0, 0, .520), FRONT, 16, caps=(False, False), dens=.9)
    # the back of it: round over the tube
    top = lambda y: .760 + (-.800 - y) * (.108 / .82)
    def sec(y, w, lo, hi): return sh.rounded([(-w, lo), (w, lo), (w, hi), (-w, hi)], (.05, .05, w * .86, w * .86), 3)
    loft(s, [(-.828, .118, .392, top(-.79) - .010), (-.838, .128, .382, top(-.80)), (-1.40, .130, .376, top(-1.40)), (-1.690, .122, .370, top(-1.69) + .002), (-1.800, .118, .366, .868)], sec, 'stock', 1.15)
    W = sh.rounded(P((-.836, .440), (-.836, .126), (-.875, .086), (-.930, .088), (-1.075, .174), (-1.150, .168), (-1.340, .016), (-1.432, .006), (-1.462, .104), (-1.530, .104), (-1.615, -.018), (-1.665, -.056), (-1.770, -.020), (-1.808, .100), (-1.806, .440)), (0, .03, .03, .04, .06, .05, .03, .03, .03, .03, .05, .04, .05, .04, 0), 2); sh.prism(s, W, sh.through('x'), sh.soft_edge(-.074, .074, .014, seg=1), 'stock', dens=1.0)
    # a raised frame on both flanks, a slot for the sling
    for q in (1, -1):
        sh.prism(s, sh.rounded(P((-.875, .170), (-1.065, .245), (-1.180, .222), (-1.330, .110), (-1.425, .100), (-1.462, .168), (-1.535, .168), (-1.660, .055), (-1.720, .120), (-1.735, .330), (-.875, .330)), .022, 1), side(q, .074), [(0, -.004), (.008, .012)], 'stockpanel', dens=1.0, caps=(False, True))
    # the pad
    PAD = sh.rounded(P((-1.780, .075), (-1.782, -.030), (-1.842, .080), (-1.858, .500), (-1.908, .860), (-1.850, .935), (-1.752, .972), (-1.708, .954), (-1.692, .872), (-1.790, .858)), (.0, .03, .08, .2, .06, .06, .03, .02, .0, .0), 3); sh.prism(s, PAD, sh.through('x'), sh.soft_edge(-.116, .116, .018, seg=1), 'pad', dens=1.15)
    return s

def bipod():
    """It hangs down from its head round the gas tube and stands wide open, as the owner's does from above: channel, tube with its catch, a rubber boot."""
    o = sh.Obj('Bipod', at=(0, 3.115, GAS)); sh.turned(o, [(2.965, .092), (2.973, .098), (3.196, .096)], 'bipodhead', (0, 0, GAS), FRONT, 10, dens=.9); slab(o, 2.955, 3.245, .368, .478, .078, 'bipodhead', (.035, .03, 0, 0), .010, 1.0); slab(o, 2.935, 3.010, .292, .430, .036, 'bipodhead', (.02, .02, 0, 0), .006, .8)
    for s in (1, -1):
        a, b = np.array((s * .062, LEGY, .415)), np.array((s * FOOT[0], FOOT[1], FOOT[2])); d = (b - a) / np.linalg.norm(b - a); L = float(np.linalg.norm(b - a)); f = sh.look_frame(a, d, (0, 1, 0))
        sh.prism(o, sh.rounded([(-.046, -.080), (.046, -.080), (.046, .080), (-.046, .080)], .014, 1), f, sh.soft_edge(-.030, .720, .010, seg=1), 'leg', dens=.9)
        for u in (1, -1): sh.prism(o, sh.stadium((0, .14), (0, .62), .020, 3), lambda p, q, h, f=f, u=u: f(u * (.046 + h), u * p, q), [(0, -.004), (.004, .008)], 'leg', caps=(False, True), dens=.8)
        sh.turned(o, [(.700, .055), (L - .16, .052)], 'legtube', a, d, 10, caps=(False, False), dens=.9); sh.turned(o, [(.690, .062), (.702, .076), (.778, .074)], 'legcatch', a, d, 10, caps=(False, True), dens=1.0); c = a + d * .740; sh.box(o, tuple(c + (-.022, .056, -.028)), tuple(c + (.022, .108, .032)), 'legcatch', 0, 'x', seg=1, r=0, dens=.9)
        sh.turned(o, [(L - .264, .088), (L - .040, .108), (L - .034, .136), (L + .034, .132), (L + .066, .092)], 'foot', a, d, 12, caps=(True, True), dens=.9)
        sh.turned(o, [(-.002, .034), (.016, .030)], 'pin', (s * .078, LEGY, .418), (s, 0, 0), 8, caps=(False, True))
    return o

def shape(folder=None):
    G = sh.begin(folder or os.path.join(HERE, 'final'), NAME, CLASS)
    body(); barrel(); muzzle(); stock(); grip(); guard(); cover(); mag(); rounds(); charge(); trigger(); bipod(); return G

POINTS = dict(Grip=(0, 0, 0), Muzzle=(0, MUZ + .01, BORE), Sight=(0, -.262, AIM), Support=(0, 2.05, .152), Eject=(HW + .03, .50, .50))
ALONE = ('Cover', 'Mag', 'Belt')
PICS = ('hero', 'right', 'left', 'back34', 'close', 'fp_hip', 'fp_aim'); FINAL_MOVES = {'close': {'Cover': 1}}
CAMS = {   # name: (eye, looks at, focal length), in the gun's own studs
    'hero': ((6.3, 9.4, 3.3), (0, 1.55, .20), 52), 'right': ((19.5, 1.16, .9), (0, 1.16, .12), 96), 'left': ((-19.5, 1.16, .9), (0, 1.16, .12), 96), 'back34': ((-5.4, -5.6, 3.3), (0, .95, .24), 56), 'close': ((-2.10, -1.35, 2.75), (-.02, .74, .98), 60),
    'inside': ((-.55, -1.9, 1.75), (0, 1.1, 1.45), 62), 'tray': ((-1.0, -.5, 2.2), (-.03, .80, .82), 74), 'over': ((0, 1.10, 14), (0, 1.12, .3), 92), 'rear': ((-1.35, -2.1, 1.80), (0, -.05, .85), 62), 'top': ((-.35, -.35, 3.1), (0, .90, .60), 60), 'nose': ((2.6, 5.4, 1.45), (0, 3.25, .50), 62), 'butt': ((-2.0, -3.7, 1.35), (0, -1.30, .45), 66),
    'flank': ((3.1, .10, 1.30), (0, .60, .50), 62), 'lflank': ((-3.1, .10, 1.30), (0, .70, .45), 58), 'under': ((2.4, -.3, -1.2), (0, .72, .22), 60), 'shield': ((2.4, 1.0, 1.9), (0, 2.1, .85), 62), 'wayside': ((13, .75, .45), (0, .75, .15), 80), 'waybelow': ((4.0, -1.4, -3.2), (0, .72, .15), 56)}
