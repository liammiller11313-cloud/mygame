"""gun.py: the shape of the M60E4 after the owner's own model. A prop for a video game: the outside only, and what the open cover lets one see.

Studs, 5.9 to a meter. Muzzle +Y, top +Z, right +X, (0, 0, 0) = the middle of the closed hand. What it shares with its family is in families/belt.py.
As in the owner's sheet the barrel with the flash hider is the lower tube, the slim one above it carries the front sight."""
import sys, os, math
HERE = os.path.dirname(os.path.abspath(__file__)); [sys.path.insert(0, q) for q in (os.path.join(HERE, '..', '..', 'kit'), os.path.join(HERE, '..', '..', 'families')) if q not in sys.path]
import numpy as np, shape as sh, belt
from belt import UP, DOWN, BACK, FRONT, RIGHT, LEFT, side, above, below, tool, cut, loft, slab
NAME, CLASS = 'M60E4', 'LMG'
HW, LOW, EDGE = .150, .490, 1.000                       # half the receiver's width, its underside, where the cover lies on it
BORE, GAS = .632, .850                                  # the middle of the barrel and of the tube above it
REAR, NOSE, HINGE = -.810, 1.140, (.856, 1.085)         # the receiver's back and front, the pin the cover turns on (y, z)
CY, CTOP = (-.590, .796), 1.196                         # the cover along the gun, its top without the rail
MUZ, AIM, FSY = 4.700, 1.420, 4.000                     # the muzzle, the line of aim, the front sight's post
TRAY, RL, RR, RY, RZ = 1.032, .420, .0345, .350, 1.068  # the tray's face; a round's length and half its width; where the bases lie, their middle in the tray
WAY, PITCH = [(-.600, .790), (-.602, .870), (-.590, .960), (-.540, 1.036), (-.455, 1.078), (-.350, 1.082), (-.250, 1.070), (-.115, RZ), (.032, RZ)], .0985
WINDOWS = (1.425, 1.595, 1.765, 2.005, 2.175, 2.345, 2.515)
STRAPS = (.325, .672)
P = lambda *q: [(a, b) for a, b in q]

def body():
    b = sh.Obj('Body'); m = b.mark()
    # the receiver: a long flat box, open above, with the bolt's channel in it
    sh.prism(b, sh.rounded([(-HW, LOW), (HW, LOW), (HW, EDGE), (-HW, EDGE)], (.024, .024, .004, .004), 3), sh.through('y'), sh.soft_edge(-.60, NOSE, .008, seg=1), 'receiver', longest=.4, dens=1.15)
    cut(b, m, lambda t: sh.box(t, (-.096, -.560, .800), (.096, .800, 1.10), 'channel', 0, 'y', r=.012, seg=1, dens=.7),
              lambda t: sh.prism(t, sh.stadium((.060, .905), (.700, .905), .0230, 5), sh.through('x'), [(0, .060), (0, HW + .02)], 'slotedge', dens=.6),
              lambda t: sh.prism(t, sh.rounded([(.300, .640), (.720, .640), (.720, .800), (.300, .800)], .020, 3), sh.through('x'), [(0, .070), (0, HW + .02)], 'portedge', dens=.9))
    sh.turned(b, [(.302, .056), (.560, .056), (.570, .040), (.718, .040)], 'carrier', (.090, 0, .718), FRONT, 12, caps=(False, False), dens=1.0)                                  # the bolt behind the port
    # flat steps along its flanks: a plate riveted on at the back, a long rail above
    for s in (1, -1):
        sh.stamp(b, sh.rounded(P((-.560, .530), (.180, .530), (.180, .660), (.110, .730), (-.560, .730)), .020, 2), side(s, HW), 'receiver', .010, .012, 1.1); sh.stamp(b, sh.stadium((-.500, .845), (-.020 if s > 0 else .960, .845), .030, 3), side(s, HW), 'receiver', .010, .012, 1.1)
    # the back block: it goes over into the stock
    sh.prism(b, sh.rounded(P((REAR, .487), (-.575, .487), (-.575, .985), (-.604, .985), (-.604, 1.178), (-.780, 1.182), (REAR, 1.150)), (0, 0, 0, 0, .008, .03, .02), 2), sh.through('x'), sh.soft_edge(-HW - .006, HW + .006, .014, seg=1), 'endblock', dens=1.25)
    belt.studs(b, [((s * (HW + .006), -.700, z), (s, 0, 0)) for s in (1, -1) for z in (.600, 1.060)], .0250, .009, 'pin', 8); sh.turned(b, [(-.004, .046), (.018, .046), (.026, .036)], 'button', (0, -.700, 1.178), UP, 12, caps=(False, True), dens=1.3)
    # in front: the barrel's bed, the ears the cover hangs in, the foot of the rear sight
    slab(b, .826, NOSE + .004, .86, 1.034, HW + .004, 'trunnion', (0, 0, .02, 0), .010, 1.1); slab(b, 1.046, NOSE + .004, 1.02, 1.216, .095, 'trunnion', (0, 0, .03, .03), .010, 1.1)
    slab(b, NOSE - .010, 1.332, .492, .830, .122, 'trunnion', (.03, 0, 0, 0), .012, 1.0)
    for s in (1, -1): slab(b, .803, .916, EDGE, 1.135, .013, 'trunnion', (0, 0, .045, .045), .004, 1.1, x=s * (HW - .008))
    sh.turned(b, [(-HW - .018, .027), (HW + .018, .027)], 'pin', (0, *HINGE), RIGHT, 10, dens=.8); belt.studs(b, [((s * HW, y, z), (s, 0, 0)) for s in (1, -1) for y, z in ((1.060, .930), (1.060, .580))], .016, .006)
    # the barrel's lock on the right, the hanger of the bag on the left, the leaf spring that holds the grip
    sh.prism(b, sh.stadium((1.075, .700), (1.075, .820), .026, 4), side(1, HW + .001), [(0, 0), (.004, .024)], 'latch', caps=(False, True), dens=1.1); sh.box(b, (-HW - .070, .330, .505), (-HW + .004, .860, .523), 'bracket', 0, 'y', seg=1, dens=.8); sh.box(b, (-HW - .073, .328, .502), (-HW - .054, .862, .580), 'bracket', 0, 'y', seg=1, dens=.8); slab(b, .560, .640, .515, .600, .012, 'latch', (0, 0, .02, .02), .003, 1.0, x=-HW - .080)
    sh.box(b, (-.030, .420, LOW - .012), (.030, .860, LOW + .004), 'bracket', 0, 'y', seg=1, dens=.7)
    # what lies in the channel: the bolt's carrier with its roller, the spring behind it
    sh.prism(b, sh.rounded(P((-.080, .830), (.080, .830), (.080, .930), (.046, .962), (-.046, .962), (-.080, .930)), (0, 0, .01, .012, .012, .01), 2), sh.through('y'), sh.soft_edge(-.330, .300, .008, seg=1), 'carrier', dens=.9); sh.turned(b, [(.955, .031), (1.004, .029)], 'carrier', (0, -.180, 0), UP, 10, caps=(False, True), dens=1.0)
    sh.box(b, (-.022, -.060, .957), (.022, .250, .977), 'carrier', .004, 'y', seg=1, dens=.8); belt.coils(b, (0, -.558, .885), (0, -.328, .885), .050, seg=10, dens=1.1)
    belt.tray(b, .215, .822, TRAY, HW, .074, (.052, .390), guides=(.78,)); return b

def grip():
    """The trigger's housing with its guard, the grip far back and slanting, the lever of the safety: one part."""
    g = sh.Obj('Grip'); sh.prism(g, sh.rounded(P((-.300, .494), (-.300, .372), (-.215, .345), (.060, .330), (.300, .330), (.600, .398), (.612, .494)), (0, .02, .03, .05, .04, .02, 0), 2), sh.through('x'), sh.soft_edge(-.098, .098, .012, seg=1), 'housing', dens=1.0)
    rows = [(.350, .070, .190, .080, 14), (.250, .044, .176, .080, 20), (.130, .010, .164, .082, 24), (-.080, -.082, .170, .088, 26), (-.240, -.156, .184, .088, 23), (-.290, -.178, .188, .087, 21), (-.306, -.184, .178, .076, 21)]; G = []
    for z, y, d, w, t in rows:
        t = math.radians(t); G.append([(x * (1 - .16 * max(f, 0) / d), y + f * math.cos(t), z - f * math.sin(t)) for x, f in sh.rounded([(-w, -d), (w, -d), (w, d), (-w, d)], (w * .92, w * .92, w * .62, w * .62), 4)])
    K = len(G[0]); I = sh.grid(g, G, 'grip', parts=[(0, K // 2, 1.15), (K // 2, K, 1.15)]); sh.cap(g, I[-1], 'grip', DOWN, .8)
    p = sh.spline(P((.236, .300), (.232, .180), (.262, .112), (.330, .098), (.450, .098), (.520, .118), (.552, .200), (.560, .400)), t=np.array([0, .20, .32, .42, .62, .72, .82, 1])); sh.sweep(g, p, .036, .0105, .004, 'housing', dens=.9)
    sh.turned(g, [(-.003, .030), (.016, .027)], 'lever2', (-.098, .100, .410), LEFT, 12, caps=(False, True), dens=1.3); sh.prism(g, sh.rounded(P((.085, .394), (.215, .372), (.222, .398), (.100, .428)), .010, 2), side(-1, .098), [(0, .004), (.003, .020)], 'lever2', caps=(False, True), dens=1.3); return g
def trigger():
    o = sh.Obj('Trigger', at=(0, .372, .370), turns=RIGHT, degrees=-13); p = sh.spline(P((.372, .370), (.378, .290), (.366, .230), (.350, .180), (.356, .138)), t=np.linspace(0, 1, 5)); sh.sweep(o, p, [.023, .022, .021, .020, .016], [.026, .021, .017, .014, .010], .005, 'trigger', dens=1.1); return o

def cover():
    """The feed cover: pressed, hollow, hung at its front end, a rail on its back half."""
    c = sh.Obj('Cover', at=(0, *HINGE), turns=RIGHT, degrees=-74); c.moves['handle'] = [-.14, CY[0] - .02, 1.330]; w = HW + .010; m = c.mark()
    U = P((-w, EDGE + .003), (-w, 1.128), (-.112, CTOP), (.112, CTOP), (w, 1.128), (w, EDGE + .003), (w - .014, EDGE + .003), (w - .014, 1.122), (.105, CTOP - .016), (-.105, CTOP - .016), (-w + .014, 1.122), (-w + .014, EDGE + .003)); sh.prism(c, sh.rounded(U, (0, .02, .02, .02, .02, 0, 0, 0, 0, 0, 0, 0), 2), sh.through('y'), [(0, CY[0]), (0, CY[1])], 'cover', dens=1.2, longest=.30)
    door = lambda s, a, b, z: lambda t: sh.prism(t, sh.rounded(P((a, .90), (b, .90), (b, z), (a, z)), (0, 0, .018, .018), 3), sh.through('x'), [(0, s * .05), (0, s * .30)], 'coveredge', dens=.6)
    cut(c, m, door(-1, .290, .920, 1.128), door(1, .330, .740, 1.108))
    slab(c, CY[0] - .004, CY[0] + .070, EDGE + .010, 1.170, w - .010, 'latchblock', .012, .008, 1.1); sh.prism(c, sh.rounded(P((-.560, 1.030), (-.400, 1.050), (-.385, 1.082), (-.500, 1.092), (-.570, 1.080)), .012, 2), side(1, w - .003), [(0, 0), (.005, .026)], 'latch', caps=(False, True), dens=1.2)
    slab(c, .778, .884, 1.045, 1.188, .114, 'cover', (.02, .045, .055, .01), .006, .9)
    for s in (1, -1): sh.stamp(c, sh.stadium((-.330, 1.072), (.080, 1.072), .022, 4), side(s, w), 'cover', .008, .010, 1.0)
    belt.rail(c, lambda a, q, h: np.array([q, -.580 + a, CTOP - .001 + h]), 1.095, .124, .062, .0625, .029, .024, dens=1.25)
    z0 = CTOP - .016; belt.feed_works(c, z0, (-.470, .360), .090, (.385, .600), (.620, .755), .100, deep=.76); [sh.stamp(c, sh.stadium((x, -.420), (x, .200), .0125, 3), below(z0), 'coverin', .008, .006, 1.0) for x in (-.086, .084)]; return c

def sight_rear():
    """A thin leaf that stands up before the cover: a frame with its slide, the notch, the numbers, a screw for the side."""
    s = sh.Obj('SightRear', at=(0, .988, 1.215)); y = .988; slab(s, .944, 1.052, 1.190, 1.262, .080, 'sight', (.0, .0, .02, .03), .006, 1.3); [slab(s, .938, 1.036, 1.24, 1.335, .0095, 'sight', (0, 0, .03, .03), .003, 1.2, x=q * .066) for q in (1, -1)]
    f = lambda a, c, h: np.array([a, y - h, c]); sh.prism(s, sh.rounded(P((-.054, 1.250), (.054, 1.250), (.054, 1.520), (-.054, 1.520)), (0, 0, .022, .022), 4), f, sh.soft_edge(-.013, .013, .003, seg=1), 'leaf', [sh.Hole(sh.rounded(P((-.033, 1.300), (.033, 1.300), (.033, 1.494), (-.033, 1.494)), .008, 3), 0, pid='leafin', dens=.8)], 1.7)
    sh.prism(s, sh.rounded(P((-.066, 1.352), (.066, 1.352), (.066, AIM + .004), (.014, AIM + .004), (.014, AIM - .030), (-.014, AIM - .030), (-.014, AIM + .004), (-.066, AIM + .004)), (.008, .008, .008, .002, .006, .006, .002, .008), 2), f, sh.soft_edge(-.026, .020, .003, seg=1), 'slider', dens=1.6)
    for q in (1, -1): sh.turned(s, [(-.002, .015), (.020, .018), (.024, .014)], 'drum', (q * .066, y, 1.386), (q, 0, 0), 10, caps=(False, True), dens=1.3)
    sh.turned(s, [(-.086, .012), (.086, .012)], 'pin', (0, y, 1.284), RIGHT, 8, dens=.8); return s

def mag():
    """A hundred rounds in a big canvas bag that hangs on the left of the receiver and reaches up to the tray, as on the owner's: a flap with its straps, a pocket on the slanting front, bound seams, a stiff mouth the belt climbs out of."""
    d = np.array((-.60, 0, -.80)); g = sh.Obj('Mag', at=(-.70, .580, .36), slides=tuple(d), far=1.10); g.moves['handle'] = [-1.32, .600, .04]; X0, X1, Y0, Y1 = -1.150, -.256, .150, .872; slant = .03
    def ring(z, i, bulge, front=0.0): return sh.rounded([(X0 + i - bulge, Y0 + i - bulge * .4), (X1 - i, Y0 + i - bulge * .4), (X1 - i, Y1 - i + bulge * .4 - front - slant), (X0 + i - bulge, Y1 - i + bulge * .4 - front)], (.07, .05, .05, .07), 3)
    m = g.mark(); loft(g, [(-.152, .040, 0, .110), (-.134, .010, .0, .090), (.000, .006, .016, .025), (.180, .004, .028, .0), (.420, .004, .028, 0), (.660, .004, .014, 0), (.780, .008, .004, 0), (.804, .034, 0, 0)], ring, 'cloth', 1.0, (True, True), 4, axis=2); cut(g, m, lambda t: sh.box(t, (-.675, .314, .640), (-.525, .792, .95), 'mouthin', 0, 'z', seg=1, dens=.5))
    G = [[(x, y, z) for x, y in ring(z, i - e, bu)] for z, i, bu, e in ((.738, .005, .008, -.004), (.742, .005, .008, .008), (.776, .008, .004, .008), (.780, .008, .004, -.004))]; sh.grid(g, G, 'webbing', dens=.9)
    # the flap down its left side with two straps and their buckles, the pocket on its front
    sh.prism(g, sh.rounded(P((Y0 + .03, .786), (Y1 - .05, .786), (Y1 - .05, .500), (Y1 - .14, .425), (Y0 + .12, .425), (Y0 + .03, .500)), (0, 0, .03, .04, .04, .03), 3), side(-1, 1.160), [(0, -.02), (.003, .020)], 'flap', caps=(False, True), dens=1.0)
    for y in STRAPS:
        sh.prism(g, sh.rect(.060, .600, 0, 1, (y, .400)), side(-1, 1.176), [(0, -.020), (.003, .017)], 'webbing', caps=(False, True), dens=.9); sh.prism(g, sh.rect(.086, .062, .010, 1, (y, .400)), side(-1, 1.191), [(0, -.002), (.003, .013)], 'buckle', caps=(False, True), dens=1.0)
    sh.prism(g, sh.rounded(P((-1.050, .230), (-.560, .230), (-.560, .580), (-1.050, .580)), .035, 3), lambda a, c, h: np.array([a, Y1 + .010 - slant * (a - X0) / (X1 - X0) + h, c]), [(0, -.03), (.004, .016)], 'flap', caps=(False, True), dens=.9)
    # what the player sees of it from behind: a strap across its back with its slide
    back = lambda a, c, h: np.array([a, Y0 - .003 - h, c]); sh.prism(g, sh.rect(.830, .062, 0, 1, (-.705, .585)), back, [(0, -.02), (.003, .014)], 'webbing', caps=(False, True), dens=.9); sh.prism(g, sh.rect(.058, .086, 0, 1, (-.560, .585)), back, [(0, 0), (.003, .024)], 'buckle', caps=(False, True), dens=1.0)
    # the steel plate it hangs by, the mouth
    sh.box(g, (-.270, .340, .420), (-.2435, .800, .640), 'hanger', .004, 'y', seg=1, r=0, dens=.8)
    x0, x1, y0, y1 = -.700, -.500, .292, .812; sh.prism(g, sh.rounded([(x0, y0), (x1, y0), (x1, y1), (x0, y1)], .026, 2), sh.through('z'), sh.soft_edge(.792, .872, .010, 0, 1), 'mouth', [sh.Hole(sh.rounded([(x0 + .026, y0 + .022), (x1 - .026, y0 + .022), (x1 - .026, y1 - .022), (x0 + .026, y1 - .022)], .014, 2), .004, None, 'mouthin', dens=.7)], 1.1); return g
def rounds():
    o = sh.Obj('Belt', at=(-.600, .560, .860), turns=(0, -1, 0), degrees=38); o.moves['handle'] = [-.46, .52, 1.20]; o.moves['on'] = 'Mag'; belt.belt(o, WAY, PITCH, RL, RR, RY, first=2, seg=8, deep=2); return o
def charge():
    """The charging handle on the right: a flat arm in its slot, a round grip that points out."""
    o = sh.Obj('Charge', at=(HW, .640, .905), slides=BACK, far=.530); o.moves['handle'] = [.50, .620, .905]; sh.box(o, (HW - .055, .595, .886), (HW + .020, .685, .924), 'chargearm', 0, 'x', seg=1, dens=.9); sh.prism(o, sh.rounded(P((.578, .862), (.702, .862), (.702, .948), (.578, .948)), .02, 2), sh.through('x'), sh.soft_edge(HW + .012, HW + .034, .005, seg=1), 'chargearm', dens=1.1)
    a = np.array((HW + .030, .640, .905)); d = np.array((1, -.28, .10)); d /= np.linalg.norm(d); sh.turned(o, [(-.01, .024), (.030, .026), (.050, .036), (.120, .038), (.140, .026)], 'chargegrip', a, d, 12, caps=(False, True), dens=1.2); return o

def barrel():
    r = sh.Obj('Barrel', at=(0, 1.10, BORE)); lo, hi = (0, 0, BORE), (0, 0, GAS)
    sh.turned(r, [(3.020, .103), (3.840, .102)], 'barrel', lo, FRONT, 18, caps=(False, False), split=1, dens=1.0); sh.turned(r, [(3.960, .093), (4.340, .091)], 'barrel', lo, FRONT, 18, caps=(False, False), split=1, dens=1.0)
    sh.turned(r, [(2.560, .077), (3.332, .077), (3.340, .091), (3.448, .091), (3.456, .077), (4.112, .076), (4.130, .062)], 'gastube', hi, FRONT, 14, caps=(False, False), split=1, dens=1.0, bore=[(4.130, .038), (4.090, .032)], bore_pid='void')
    # the three places where the two tubes hold each other; the ring the folded bipod hangs in
    for a, b, w in ((2.900, 3.020, .050), (3.370, 3.470, .040), (3.850, 3.965, .052)): slab(r, a, b, BORE + .03, GAS - .02, w, 'gasblock', 0, .008, 1.0)
    sh.turned(r, [(3.836, .102), (3.844, .114), (3.960, .114), (3.968, .100)], 'gasblock', lo, FRONT, 16, dens=1.0); slab(r, 3.862, 3.945, .485, .560, .050, 'gasblock', (.02, .02, 0, 0), .006, .8); sh.turned(r, [(3.815, .084), (4.100, .084)], 'fsight', hi, FRONT, 14, dens=.9)
    # the tall front sight: two legs, a block with ears, the post
    for s in (1, -1): sh.prism(r, sh.rounded(P((3.812, .880), (3.880, .880), (3.944, 1.200), (4.006, 1.200), (4.026, .880), (4.092, .880), (4.092, 1.250), (3.892, 1.250)), 0, 2), sh.through('x', s * .036), sh.soft_edge(-.010, .010, .003, seg=1), 'fsight', dens=1.1)
    slab(r, 3.890, 4.104, 1.222, 1.352, .050, 'fsight', (.02, .02, .03, .03), .007, 1.2); [sh.prism(r, sh.rounded(P((3.898, 1.330), (4.096, 1.330), (4.100, 1.400), (4.036, 1.456), (3.970, 1.456), (3.900, 1.400)), .012, 2), side(s), [(0, .035), (0, .0475)], 'ear', dens=1.1) for s in (1, -1)]; sh.turned(r, [(1.350, .017), (1.366, .017), (1.369, .0100), (AIM, .0085)], 'post', (0, FSY, 0), UP, 8, caps=(False, True), dens=1.4)
    # the barrel's lever, upright before the handguard; the carrying handle folded down on the barrel behind the rear sight
    sh.turned(r, [(2.810, .078), (2.900, .078)], 'gasblock', hi, FRONT, 14, dens=.7); slab(r, 2.822, 2.872, .900, 1.165, .018, 'latch2', (0, 0, .016, .016), .004, 1.0)
    H = [(1.165, 1.060), (1.175, 1.108), (1.300, 1.116), (1.640, 1.112), (1.775, 1.106), (1.800, 1.080)]; sh.sweep(r, H, [.036, .056, .060, .060, .056, .040], [.030, .050, .054, .054, .050, .030], .024, 'handle', dens=1.1); slab(r, 1.690, 1.790, .960, 1.080, .030, 'latch2', 0, .006, .9); sh.turned(r, [(-.050, .040), (.050, .040)], 'latch2', (0, 1.850, 1.075), RIGHT, 12, dens=.9); slab(r, 1.780, 1.900, 1.000, 1.062, .040, 'latch2', 0, .006, .9)
    sh.turned(r, [(1.120, .104), (1.340, .104)], 'barrel', (0, 0, .905), FRONT, 18, caps=(True, True), dens=.9); bipod(r); return r
def bipod(r):
    """Folded back along the barrel, as the sheet has it: two slim legs, their feet before the handguard."""
    for s in (1, -1):
        a, b = np.array((s * .112, 3.905, .580)), np.array((s * .122, 3.135, .566)); d = (b - a) / np.linalg.norm(b - a); L = float(np.linalg.norm(b - a)); sh.turned(r, [(-.050, .030), (.010, .037), (.360, .037), (.370, .028), (L - .070, .028), (L - .062, .042), (L - .010, .046), (L + .016, .030)], ['leg', 'leg', 'leg', 'leg', 'leg', 'foot', 'foot'], a, d, 10, dens=.9)
def muzzle():
    o = sh.Obj('Muzzle', at=(0, 4.30, BORE)); m = o.mark(); a = 4.300; sh.turned(o, [(a, .088), (a + .008, .094), (a + .055, .094), (a + .064, .088), (a + .080, .102), (MUZ - .018, .105), (MUZ, .094)], 'hider', (0, 0, BORE), FRONT, 18, bore=[(MUZ, .064), (MUZ - .27, .028)], mouth_pid='crown', bore_pid='hiderin', bore_dens=.9, dens=1.2)
    def cuts(t):
        for i in range(6): w = math.radians(60 * i + 30); n = np.array([math.cos(w), 0, math.sin(w)]); u = np.array([-n[2], 0, n[0]]); sh.prism(t, sh.stadium((4.455, 0), (4.640, 0), .0150, 3), lambda p, q, h, n=n, u=u: n * h + u * q + np.array([0, p, BORE]), [(0, .050), (0, .13)], 'slotcut', dens=.7)
    sh.carve(o, tool(cuts), m); return o

def guard():
    """The long handguard: a ribbed cover over the tubes, and under them a deeper half that is held like a grip."""
    g = sh.Obj('Guard'); m = g.mark(); U = lambda y, w, lo, hi: sh.rounded([(-w, lo), (w, lo), (w, hi), (-w, hi)], (.01, .01, .055, .055), 3); D = lambda y, w, lo, hi: np.r_[sh.rounded([(-w, lo), (w, lo), (w, hi), (-w, hi)], (.075, .075, 0, 0), 3)[:-2], [(w, hi - .018), (w - .018, hi), (-w + .018, hi), (-w, hi - .018)]]
    # the row of deep windows along its top edge, the tubes' heat goes out there
    for rows, some in (([(1.905, .140, .772, 1.030), (1.918, .152, .766, 1.046), (2.606, .152, .766, 1.046), (2.620, .140, .772, 1.030)], WINDOWS[3:]), ([(1.318, .140, .500, .950), (1.330, .150, .490, .960), (1.900, .150, .490, .960), (1.910, .146, .494, .950)], WINDOWS[:3])):
        m = g.mark(); loft(g, rows, U, 'guardtop', 1.05); cut(g, m, lambda t: [sh.prism(t, sh.rounded(P((y - .056, .800), (y + .056, .800), (y + .056, .930), (y - .056, .930)), (.034, .034, .014, .014), 2), sh.through('x'), [(0, s * .100), (0, s * .20)], 'guardhole', dens=.7) for y in some for s in (1, -1)])
    rows = [(1.322, .150, .394, .770), (1.336, .164, .378, .780), (2.640, .166, .354, .780), (2.652, .154, .364, .730), (2.700, .150, .366, .722), (2.712, .164, .354, .720)] + [q for y in np.arange(2.752, 3.0, .064) for q in ((y, .166, .350, .718), (y + .018, .152, .365, .716), (y + .036, .166, .350, .718))] + [(3.056, .166, .350, .716), (3.070, .154, .360, .704)]; loft(g, rows, D, 'guard', 1.05)
    for s in (1, -1): [sh.stamp(g, sh.stadium((1.430, z), (2.545, z), .0175, 2), side(s, .1655), 'guard', .009, .010, 1.0) for z in (.500, .585, .670)]
    return g

def stock():
    """It runs straight out of the receiver and hangs down at its end like a boot; a rubber sole."""
    s = sh.Obj('Stock'); sec = lambda y, w, lo, hi: sh.rounded([(-w, lo), (w, lo), (w, hi), (-w, hi)], (.045, .045, w * .72, w * .72), 4); top = lambda y: 1.142 + (y + .81) * -.004
    loft(s, [(-.806, .134, .500, 1.130), (-.820, .144, .490, 1.142), (-1.000, .134, .490, 1.142), (-1.290, .118, .488, 1.140), (-1.345, .115, .455, 1.140), (-1.440, .112, .290, 1.140), (-1.520, .110, .165, 1.141), (-1.610, .110, .098, 1.142), (-1.730, .110, .076, 1.144)], sec, 'stock', 1.1)
    PAD = sh.rounded(P((-1.722, .072), (-1.800, .076), (-1.896, .160), (-1.945, .310), (-1.996, .700), (-2.030, 1.050), (-1.985, 1.150), (-1.722, 1.156)), (0, .04, .06, .1, .2, .05, .03, 0), 3); sh.prism(s, PAD, sh.through('x'), sh.soft_edge(-.116, .116, .018, seg=1), 'pad', dens=1.15)
    for q in (1, -1): sh.stamp(s, sh.rounded(P((-1.660, .300), (-1.560, .220), (-1.480, .400), (-1.400, .580), (-.960, .580), (-.960, .860), (-1.660, .860)), .03, 2), side(q, .106), 'stockpanel', .012, .010, 1.0)
    slab(s, -1.140, -1.000, .462, .500, .020, 'lever', (.02, .02, 0, 0), .005, .8); sh.tube(s, [(-.030, -1.070, .474), (-.034, -1.070, .452), (-.030, -1.076, .428), (.030, -1.076, .428), (.034, -1.070, .452), (.030, -1.070, .474)], .0085, 'loop', 5, caps=(False, False), dens=.8); return s

def shape(folder=None):
    G = sh.begin(folder or os.path.join(HERE, 'final'), NAME, CLASS)
    body(); barrel(); muzzle(); stock(); grip(); guard(); cover(); sight_rear(); mag(); rounds(); charge(); trigger(); return G

POINTS = dict(Grip=(0, 0, 0), Muzzle=(0, MUZ + .01, BORE), Sight=(0, .988, AIM), Support=(0, 2.05, .152), Eject=(HW + .03, .51, .72))
ALONE = ('Cover', 'Mag', 'Belt')
PICS = ('hero', 'right', 'left', 'back34', 'close', 'fp_hip', 'fp_aim'); FINAL_MOVES = {'close': {'Cover': 1}}
CAMS = {   # name: (eye, looks at, focal length), in the gun's own studs
    'hero': ((-6.4, 9.2, 3.0), (-.10, 1.45, .52), 54), 'right': ((21.5, 1.34, 1.1), (0, 1.34, .42), 96), 'left': ((-21.5, 1.34, 1.1), (0, 1.34, .42), 96), 'back34': ((-5.6, -5.6, 3.5), (0, 1.05, .50), 56), 'close': ((-2.10, -1.70, 2.95), (-.02, .42, 1.20), 60),
    'inside': ((-.55, -2.2, 1.95), (0, .8, 1.65), 62), 'tray': ((-1.0, -.9, 2.4), (-.03, .44, 1.02), 74), 'rear': ((-1.35, -2.3, 2.0), (0, -.25, 1.05), 62), 'sight': ((-.70, -.40, 1.95), (0, .95, 1.33), 90), 'over': ((0, 1.34, 15), (0, 1.34, .4), 92), 'nose': ((2.6, 5.9, 1.65), (0, 3.70, .80), 62), 'butt': ((-2.2, -4.0, 1.55), (0, -1.40, .60), 66),
    'flank': ((3.1, -.20, 1.50), (0, .40, .70), 62), 'lflank': ((-3.3, -.30, 1.45), (0, .55, .60), 58), 'under': ((2.4, -.6, -1.2), (0, .42, .35), 60), 'guard': ((2.4, .9, 1.9), (0, 2.1, .85), 62), 'wayside': ((13, .75, .65), (0, .75, .35), 80), 'waybelow': ((4.0, -1.4, -3.2), (0, .62, .35), 56)}
