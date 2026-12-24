"""gun.py: the shape of the PPSh-41 after the owner's own model. A prop for a video game: the outside only, and what a moved piece lets one see.

Studs, 5.9 to a meter. Muzzle +Y, top +Z, right +X. Everything here is written with (0, 0, 0) in the middle of the stock's wrist; shape() lifts it by SHIFT at the end, so that (0, 0, 0) is the middle of the hand that holds the wrist from below: the game's hands are thick, and one has to see over them when one aims. How it is built and drawn, bare steel and varnished wood: families/ak.py."""
import sys, os, math
HERE = os.path.dirname(os.path.abspath(__file__)); UP_ = os.path.join(HERE, *(['..'] * (3 if os.path.basename(HERE) == 'final' else 2))); [sys.path.insert(0, q) for q in (os.path.join(UP_, 'kit'), os.path.join(UP_, 'families')) if q not in sys.path]
import numpy as np, shape as sh, ak
from ak import UP, DOWN, BACK, FRONT, RIGHT, LEFT, tool, side, loft
NAME, CLASS = 'PPSh41', 'SMG'
SHIFT = np.array([0, 0, .400])
at = lambda *p: tuple(float(a) for a in np.array(p, float) + SHIFT)
BUTT, MUZ, AIM = -1.578, 3.392, .436                    # the butt's end, the nose, the line of aim
W, TOP, LOW, BORE = .1030, .352, .124, .238             # the pressed cover's half width, its top, the jacket's underside, the barrel's middle
WOOD, WW = .276, .1200                                  # the wood's upper edge beside the cover, its half width there
BREECH, JOINT = 1.552, 1.630                            # the barrel's back; where the cover becomes the jacket
FS, NOTCH = 2.920, .700                                 # the front sight's post, the rear sight's notch
DRUM = (1.448, -.272, .425)                             # the drum: its middle plane along the gun, its middle, its radius
SLOTS = ((1.900, 2.140), (2.215, 2.455), (2.535, 2.775), (2.850, 3.085))          # measured in the owner's color picture
BOXES = dict(jacket=(230, 165, 500, 178), cover=(620, 125, 790, 138), housing=(690, 170, 712, 220), drumrim=(603, 260, 622, 380), drum=(640, 300, 650, 370), wood=(780, 160, 980, 215), butt=(1330, 260, 1500, 370), wrist=(1080, 210, 1140, 270), plate=(1548, 260, 1560, 420), guard=(870, 300, 980, 308))          # places in the owner's picture to compare color at

# ── the pressed steel ────────────────────────────────────────────────────────
def arch(w, top, low, rt=.080, rb=.030, n=5):
    """The jacket's section: a flat-sided tunnel, round above, its lower corners rounded."""
    return sh.rounded([(-w, low), (w, low), (w, top), (-w, top)], (rb, rb, rt, rt), n)
def cover_section(top, low=.250, inset=0.0):
    """The cover over the wood: the same round back; at its end it falls away."""
    H = [(W, low), (W, TOP - .080), (W - .0065, TOP - .049), (W - .0245, TOP - .0215), (W - .052, TOP - .0050), (0, TOP)]; k = (top - low) / (TOP - low); H = [(max(x - inset, 0), low + (z - low) * k) for x, z in H]; return H + [(-x, z) for x, z in H[-2::-1]]
def body():
    b = sh.Obj('Body')
    # the jacket: a tunnel with a wall one can see the thickness of, long rounded slots down both sides and along the bottom, the nose cut off at a slant
    m = b.mark(); sh.prism(b, arch(W, TOP, LOW), sh.through('y'), [(0, JOINT), (0, 2.45), (0, MUZ)], 'jacket', [sh.Hole(arch(W - .011, TOP - .011, LOW + .011, .070, .022, 3), 0, pid='jacketin', dens=.45)], 1.05, longest=.30)
    for y0, y1 in SLOTS: sh.carve(b, tool(lambda t: sh.prism(t, sh.stadium((y0 + .050, .252), (y1 - .050, .252), .050, 7), sh.through('x'), [(0, -.2), (0, .2)], 'slotedge', dens=.7)), m)
    sh.carve(b, tool(lambda t: sh.prism(t, sh.stadium((3.208, .247), (3.268, .254), .046, 8), sh.through('x'), [(0, -.2), (0, .2)], 'slotedge', dens=.7)), m)
    for y0, y1 in SLOTS: sh.carve(b, tool(lambda t: sh.prism(t, sh.stadium((0, y0 + .036), (0, y1 - .036), .036, 3), sh.through('z'), [(0, -.1), (0, .16)], 'slotedge', dens=.6)), m)
    nose = lambda z: 3.288 + (z - LOW) * .455           # how the nose is cut: the top reaches farthest
    sh.carve(b, tool(lambda t: sh.prism(t, np.array([(nose(.0), .0), (4.2, .0), (4.2, .5), (nose(.5), .5)]), sh.through('x'), [(0, -.3), (0, .3)], 'slotedge', dens=.7)), m)
    # the plate bent down in front, with the hole for the bullet
    f = lambda a, c, h: np.array([a, nose(c) - .012 + h * .91, c - h * .41]); sh.prism(b, arch(W - .0105, TOP - .0105, LOW + .0105, .070, .022, 3), f, [(0, -.010), (0, .004)], 'jacket', [sh.Hole(sh.circle(.0400, 18) + (0, BORE), .003, dens=.7)], 1.1)
    # the band for the sling, its loop on the left
    A, B = arch(W + .0010, TOP + .0010, LOW - .0010), arch(W + .0070, TOP + .0070, LOW - .0070, .084, .034); sh.grid(b, [[(x, y, z) for x, z in L] for L, y in ((A, 2.477), (B, 2.480), (B, 2.510), (A, 2.513))], 'band', dens=1.2)
    x = -W - .010; sh.tube(b, [(x, 2.495, .200), (x - .034, 2.495, .196), (x - .046, 2.495, .182), (x - .046, 2.495, .102), (x - .034, 2.495, .088), (x + .006, 2.495, .084), (x + .034, 2.495, .098), (x + .042, 2.495, .130)], .0085, 'band', 6, caps=(True, True), dens=1.0)
    # the cover: the back half of the same sheet
    m = b.mark(); loft(b, [(.172, .2800), (.186, .3010), (.225, .3230), (.280, .3410), (.340, TOP), (.90, TOP), (JOINT + .002, TOP)], lambda y, t: cover_section(t), 'cover', 1.2)
    for q in (lambda t: loft(t, [(.354, .332), (.60, .340), (JOINT - .040, .340)], lambda y, z: [(-.090, .20), (.090, .20), (.090, TOP - .085), (.0850, TOP - .055), (.0700, TOP - .033), (.045, TOP - .0155), (-.045, TOP - .0155), (-.0700, TOP - .033), (-.0850, TOP - .055), (-.090, TOP - .085)], 'inside', .4, split=1),
              lambda t: sh.prism(t, sh.rounded([(-.050, 1.292), (.062, 1.292), (.062, 1.522), (-.050, 1.522)], .016, 3), sh.through('z'), [(0, .300), (0, .40)], 'cutedge', dens=.7),
              lambda t: sh.prism(t, sh.rounded([(.690, .200), (1.330, .200), (1.330, .3240), (.690, .3240)], (0, 0, .012, .012), 3), sh.through('x'), [(0, .060), (0, .14)], 'cutedge', dens=.6)): sh.carve(b, tool(q), m)
    sh.cap(b, b.add([(-.0920, .345, .2775), (.0920, .345, .2775), (.0920, 1.226, .2775), (-.0920, 1.226, .2775)]), 'inside', UP, .5)          # the floor the bolt runs on
    # the thick hood riveted over its back end, and the catch that holds it down
    H = lambda t, g: [(W * .80 + g, .3000), (W * .80 + g, min(.3300, t - .022)), (.060 + g, t - .004), (.050 + g, t), (0, t)]; H2 = lambda t, g: [(x, z) for x, z in H(t, g)] + [(-x, z) for x, z in H(t, g)[-2::-1]]
    loft(b, [(.250, .3190, -.010), (.330, .3880, 0), (.360, .4020, 0), (.530, .4040, 0), (.562, .4000, -.004)], lambda y, t, g: H2(t, g), 'hood', 1.4)
    for s in (1, -1):
        sh.turned(b, [(-.002, .0170), (.0055, .0150)], 'rivet', (s * W, .450, .2920), (s, 0, 0), 10, caps=(False, True), dens=1.3)
        sh.stamp(b, sh.stadium((.65, .3010), (1.21, .3010), .0100, 3), side(s, W - .0085), 'cover', .004, .006, 1.1) if s < 0 else None
    sh.prism(b, sh.rounded([(.178, .306), (.196, .296), (.282, .3440), (.290, .3620), (.268, .3680), (.184, .3240)], (.006, .004, 0, .008, .008, .004), 2), sh.through('x'), sh.soft_edge(-.030, .030, .004, seg=1), 'latch', dens=1.4)
    sh.turned(b, [(-.0640, .0080), (.0640, .0080)], 'pin', (0, .264, .3385), RIGHT, 8, dens=1.2)
    for s in (1, -1): sh.turned(b, [(.0325, .0165), (.0555, .0165), (.0580, .0140)], 'hood', (0, .264, .3365), (s, 0, 0), 8, dens=1.3)
    # the housing under it: the block the drum hangs in, the lobe with the two pins it all swings on
    P = [(1.226, -.048), (1.268, -.048), (1.286, -.018), (1.288, .160), (1.622, .160), (1.632, .096), (1.662, .076), (1.735, .080), (1.820, .108), (1.888, .165), (1.888, .264), (1.226, .264)]
    m = b.mark(); sh.prism(b, sh.rounded(P, (.01, .012, .008, .010, .010, .02, .03, .04, .04, .05, 0, 0), 3), sh.through('x'), sh.soft_edge(-W - .0055, W + .0055, .006, seg=1), 'housing', dens=1.15, longest=.6)
    sh.carve(b, tool(lambda t: sh.box(t, (-.062, 1.352, .10), (.062, 1.544, .235), 'inside', 0, 'z', r=.012, seg=1, dens=.4)), m)
    for s in (1, -1):
        g = side(s, W + .0055); sh.turned(b, [(-.002, .050), (.0060, .050), (.0090, .046), (.0090, .036), (.0055, .033), (.0055, .012), (.0095, .008)], 'pivot', g(1.738, .176, 0), (s, 0, 0), 15, caps=(False, True), dens=1.4)
        sh.turned(b, [(-.002, .0205), (.0060, .0190)], 'pin', g(1.838, .176, 0), (s, 0, 0), 12, caps=(False, True), dens=1.3); sh.turned(b, [(-.002, .0130), (.0050, .0110)], 'rivet', g(1.372, .222, 0), (s, 0, 0), 9, caps=(False, True), dens=1.2)
        sh.prism(b, sh.rounded([(1.214, -.030), (1.266, -.030), (1.266, .268), (1.214, .268)], .006, 2), side(s, 0), [(0, W - .01), (0, WW + .0055), (.0030, WW + .0085)], 'band', caps=(False, True), dens=1.3)          # the bright strap round the wood's front end
        for z in (.018, .225): sh.turned(b, [(-.002, .0125), (.0045, .0105)], 'rivet', (s * (WW + .0085), 1.240, z), (s, 0, 0), 8, caps=(False, True), dens=1.2)
    # the plate under the wood, the oval guard, the selector's slot, the drum's latch
    sh.box(b, (-.062, .235, -.0600), (.062, 1.245, -.030), 'trigplate', .004, 'z', seg=1, r=.010, dens=.9)
    p = np.array([(.2800, -.052), (.2800, -.150), (.2840, -.186), (.2980, -.216), (.3220, -.238), (.3580, -.2490), (.5300, -.2510), (.6960, -.2490), (.7330, -.238), (.7590, -.216), (.7750, -.184), (.7830, -.140), (.7830, -.052)]); sh.sweep(b, p, .040, .0085, .0030, 'strap', dens=1.0)
    for y in (.252, .830): sh.screw(b, (0, y, -.0600), DOWN, .0170, 30 if y > .5 else 75, 'slot', .0045, .0034, seg=10, dens=1.1)
    sh.prism(b, np.array([(.4700, -.058), (.6700, -.058), (.6550, -.078), (.4850, -.078)]), sh.through('x'), [(0, -.020), (0, .020)], 'selplate', dens=1.0)
    sh.prism(b, sh.rounded([(.5500, -.070), (.5820, -.070), (.5780, -.112), (.5920, -.150), (.5800, -.162), (.5580, -.146)], (0, 0, .01, .008, .008, .012), 2), sh.through('x'), sh.soft_edge(-.0125, .0125, .003, seg=1), 'selector', dens=1.2)
    sh.prism(b, sh.rounded([(1.282, -0.044), (1.282, -0.086), (1.214, -0.114), (1.144, -0.118), (1.109, -0.104), (1.054, -0.120), (0.999, -0.114), (0.992, -0.094), (1.034, -0.086), (1.084, -0.074), (1.114, -0.044)], (0, .01, .012, .012, .02, .015, .010, .008, .012, .02, 0), 2), sh.through('x'), sh.soft_edge(-.034, .034, .005, seg=1), 'catch', dens=1.1)
    sh.turned(b, [(-.042, .0120), (.042, .0120)], 'pin', (0, 1.225, -.086), RIGHT, 9, dens=1.0)
    return b

def barrel():
    r = sh.Obj('Barrel', at=(0, BREECH, BORE)); at = (0, 0, BORE)
    sh.turned(r, [(BREECH, .074), (1.680, .074), (1.684, .062), (1.940, .060), (3.055, .0530), (3.057, .0600), (3.126, .0600), (3.132, .056)], 'barrel', at, FRONT, 18, bore=[(3.132, .0230), (3.060, .0200), (2.92, .0195)], mouth_pid='crown', dens=1.0, split=1, caps=(False, True))
    f = lambda a, c, h: np.array([a, BREECH - h, BORE + c]); sh.prism(r, sh.circle(.074, 18), f, [(0, 0), (0, .001)], 'breech', [sh.Hole(sh.circle(.030, 12), .008, .0009, 'bore', 'bore', .5)], .7, caps=(False, True)); return r

# ── the wood ─────────────────────────────────────────────────────────────────
ROWS = [(1.230, 0.1200, -0.034, WOOD, 0.020, 0), (1.220, 0.1230, -0.038, WOOD, 0.024, 0), (0.700, 0.1230, -0.046, WOOD, 0.030, 0), (0.330, 0.1220, -0.052, WOOD, 0.034, 0), (0.225, 0.1190, -0.062, 0.2740, 0.040, 0), (0.165, 0.1140, -0.074, 0.2600, 0.050, 0), (0.105, 0.1070, -0.096, 0.2260, 0.060, 0), (0.035, 0.0990, -0.142, 0.1780, 0.070, 0), (-0.040, 0.0940, -0.204, 0.1360, 0.076, 0), (-0.110, 0.0930, -0.276, 0.1040, 0.078, 0), (-0.170, 0.0940, -0.346, 0.0860, 0.078, 0), (-0.215, 0.0950, -0.394, 0.0790, 0.080, 0), (-0.255, 0.0960, -0.414, 0.0780, 0.080, 0), (-0.300, 0.0970, -0.402, 0.0830, 0.080, 0), (-0.365, 0.0980, -0.384, 0.0950, 0.088, 0), (-0.480, 0.0990, -0.400, 0.1090, 0.088, 0), (-0.760, 0.1020, -0.486, 0.0880, 0.088, 0), (-1.070, 0.1070, -0.582, 0.0620, 0.088, 0.3), (-1.370, 0.1130, -0.660, 0.0320, 0.088, 0.8), (-1.558, 0.1150, -0.688, 0.0160, 0.088, 1)]
SLANT = .112                                            # how far the butt's foot stands before its top
def stock():
    s = sh.Obj('Stock'); G = []
    def ring(y, w, lo, hi, r, k, x=0.0): return [(a, y + k * SLANT * (hi - c), c) for a, c in sh.rounded([(-w - x, lo - x), (w + x, lo - x), (w + x, hi + x), (-w - x, hi + x)], (min(r * 1.5, w * .9), min(r * 1.5, w * .9), min(r, w * .92), min(r, w * .92)), 4)]
    top = lambda q: (q[0], q[1], q[2], q[3], q[4] if q[0] < .25 else .012 + max(0, .25 - q[0]), q[5]); R = [ring(*(q if q[0] < .15 else (q[0], q[1], q[2], q[3], q[4], q[5]))) for q in ROWS]
    K = len(R[0]); c = [0, K // 2, K]; I = sh.grid(s, R, 'stock', parts=[(a, b, 1.05) for a, b in zip(c, c[1:])]); sh.cap(s, I[0], 'stockend', FRONT, .6); sh.cap(s, I[-1], 'stockend', BACK, .1)
    y0, z0 = -.610, -.170                                   # the slot for the sling, cut into the wood from both sides
    for k in (1, -1): sh.carve(s, tool(lambda t: sh.prism(t, sh.stadium((y0 - .068, z0), (y0 + .068, z0), .042, 5), side(k, 0), [(0, .062), (0, .16)], 'swivelin', dens=.6)))
    q = ROWS[-1]; w, lo, hi = q[1], q[2], q[3]
    # the steel plate that shuts it, folded over the wood's top, its little door and two screws
    P = [ring(q[0] + .030, w, lo, hi, q[4], 1, -.002), ring(q[0] + .026, w, lo, hi, q[4], 1, .0030), ring(q[0] - .010, w, lo, hi, q[4], 1, .0030), ring(q[0] - .020, w, lo, hi, q[4], 1, -.0050)]; J = sh.grid(s, P, 'plate', dens=1.1, parts=[(0, K, 1.1)]); sh.cap(s, J[-1], 'plate', BACK, 1.1)
    f = lambda a, z, h: np.array([a, q[0] - .020 + SLANT * (hi - z) - h, z]); T = np.array([.0, -.994, -.111])
    sh.plate(s, sh.stadium((0, -.400), (0, -.270), .050, 6), f, [(0, -.002), (0, .0050), (.0022, .0072)], 'door', 1.2); sh.plate(s, sh.rect(.054, .020, .006, 2, (0, -.198)), f, [(0, -.002), (.002, .0090)], 'door', 1.1)
    for z in (-.085, -.600): sh.screw(s, f(0, z, 0), T, .0215, 20 if z > -.2 else -40, 'slot', .0050, .0036, seg=14, dens=1.2)
    # the tang behind the cover, with its screw
    sh.sweep(s, [(.180, .2690), (.155, .2550), (.105, .2260), (.050, .1880)], .0300, .0050, .0018, 'tang', dens=1.3); sh.screw(s, (0, .100, .2305), (0, -.527, .85), .0165, 35, 'slot', .0045, .0032, seg=12, dens=1.4)
    # the slot for the sling right through it: on both flanks an oval steel plate, a bar across it
    for k in (1, -1):
        y0, z0, x = -.610, -.170, .0990; g = side(k, x); O = sh.stadium((y0 - .075, z0), (y0 + .075, z0), .058, 5)
        sh.prism(s, O, g, [(0, -.004), (0, .0050), (.0030, .0075)], 'swivel', [sh.Hole(sh.stadium((y0 - .068, z0), (y0 + .068, z0), .040, 5), .0)], 1.2, caps=(False, True))
        sh.prism(s, sh.rect(.034, .086, 0, 2, (y0, z0)), g, [(0, -.016), (.003, .0066)], 'swivel', caps=(False, True), dens=1.2)
        for q_ in (1, -1): sh.turned(s, [(-.002, .0095), (.0030, .0070)], 'rivet', g(y0 + q_ * .120, z0, .0070), (k, 0, 0), 7, caps=(False, True), dens=1.1)
    return s

# ── the drum ─────────────────────────────────────────────────────────────────
def drum():
    y, z, R = DRUM; g = sh.Obj('Mag', at=(0, y, z), slides=DOWN, far=1.05); t = .142
    L = [(-t - .013, .030), (-t - .013, .052), (-t - .002, .066), (-t - .002, .176), (-t + .006, .184), (-t + .006, .206), (-t - .002, .214), (-t - .002, .318), (-t + .008, .328), (-t + .008, .350), (-t - .002, .360), (-t + .002, R - .030), (-t + .022, R), (-.020, R), (-.012, R - .012), (.004, R - .012), (.010, R + .006), (.030, R + .006), (.036, R - .001), (t - .022, R - .001), (t - .004, R - .024), (t, R - .055), (t + .001, .120), (t + .012, .105), (t + .012, .040)]
    sh.turned(g, L, ['hub', 'hub'] + ['face'] * 9 + ['drum'] * 9 + ['face'] * 4, (0, y, z), FRONT, 36, dens=1.0, split=2)
    # the mouth on top, with its lips and the first round in it
    m = g.mark(); sh.prism(g, sh.rounded([(-.054, y - .088), (.054, y - .088), (.054, y + .088), (-.054, y + .088)], .010, 2), sh.through('z'), [(0, z + R - .030), (0, .196), (.004, .204)], 'lips', [sh.Hole(sh.rounded([(-.040, y - .078), (.040, y - .078), (.040, y + .078), (-.040, y + .078)], .006, 2), 0, .055, 'maginside', 'maginside', .5)], 1.0, caps=(False, True))
    for s in (1, -1): sh.prism(g, np.array([(s * .046, .196), (s * .054, .200), (s * .030, .222), (s * .024, .216)]), sh.through('y'), [(0, y - .068), (0, y + .030)], 'lips', dens=.9)
    q = .0275; sh.turned(g, [(0, q * .97), (.006, q), (.116, q * .95), (.124, q * .72), (.142, q * .72), (.160, q * .5), (.168, q * .15)], ['case', 'case', 'case', 'case', 'bullet', 'bullet'], (.004, y - .080, .180), (0, 1, .03), 10, dens=1.1)
    # the cover's spring catch on the face, and the key in the middle of the front
    sh.prism(g, sh.rounded([(-.018, z + .235), (.018, z + .235), (.018, z + .345), (-.018, z + .345)], .006, 2), lambda a, c, h: np.array([a, y - t - h, c]), [(0, -.006), (0, .0050), (.003, .0080)], 'clip', caps=(False, True), dens=1.2)
    return g

# ── bolt, trigger ────────────────────────────────────────────────────────────
def bolt():
    """What runs under the cover: seen through the port above and the slot on the right, and its hooked handle."""
    y1 = BREECH - .006; o = sh.Obj('Bolt', at=(0, y1, BORE), slides=BACK, far=.540); o.moves['handle'] = [.225, 1.254, .288]
    sh.prism(o, sh.rounded([(-.080, .2800), (.080, .2800), (.066, .306), (.040, .326), (-.040, .326), (-.066, .306)], (0, 0, .014, .01, .01, .014), 2), sh.through('y'), sh.soft_edge(1.010, y1, .006, seg=1), 'carrier', longest=.35, dens=1.2)
    sh.prism(o, sh.rect(.030, .110, .004, 2, (.034, 1.460)), sh.through('z'), [(0, .315), (0, .3295)], 'extractor', caps=(False, True), dens=1.1)
    c = 1.266; sh.tube(o, [(.066, c, .3020), (.112, c, .3020), (.150, c, .3010), (.186, c - .004, .2960), (.212, c - .012, .2860), (.232, c - .024, .2730), (.240, c - .030, .2650)], [.0190, .0190, .0180, .0185, .0205, .0215, .0130], 'handle', 10, dens=1.4, caps=(False, True))
    return o
def trigger():
    o = sh.Obj('Trigger', at=(0, .428, -.040), turns=RIGHT, degrees=-12); p = sh.spline([(.432, -.050), (.434, -.095), (.426, -.140), (.406, -.176), (.382, -.194)], t=np.linspace(0, 1, 7)); sh.sweep(o, p, [.020, .020, .020, .019, .018, .017, .015], [.0180, .0160, .0135, .0120, .0105, .0095, .0080], .004, 'trigger', dens=1.2); return o

# ── sights ───────────────────────────────────────────────────────────────────
def sight_rear():
    """Two leaves at a right angle that tip over, between two cheeks that guard them."""
    s = sh.Obj('SightRear', at=(0, NOTCH + .045, .372)); y0, y1 = .606, .906
    sh.prism(s, sh.rounded([(y0, .340), (y1, .340), (y1, .372), (y1 - .012, .380), (y0 + .012, .380), (y0, .372)], (0, 0, .004, .004, .004, .004), 2), sh.through('x'), sh.soft_edge(-.0580, .0580, .005, seg=1), 'sightbase', dens=1.5)
    E = [(y0 + .010, .372), (y1 - .010, .372), (y1 - .012, .386), (.850, .392), (.824, .418), (.795, .440), (.778, .468), (.756, .474), (.726, .462), (.700, .428), (.666, .400), (y0 + .012, .390)]
    for q in (1, -1): sh.prism(s, sh.rounded(E, (0, 0, .004, .02, .01, .01, .012, .010, .012, .02, .02, .006), 2), side(q), sh.soft_edge(.0440, .0580, .0035, seg=1), 'ear', dens=1.8)
    N = sh.rounded([(-.040, .384), (.040, .384), (.040, .442), (.032, .4520), (.0125, .4520), (.0070, .4270), (-.0070, .4270), (-.0125, .4520), (-.032, .4520), (-.040, .442)], (0, 0, .005, 0, 0, .003, .003, 0, 0, .005), 2); sh.prism(s, N, lambda a, c, h: np.array([a, NOTCH + .028 - h, c]), sh.soft_edge(-.005, .006, .0020, seg=1), 'notch', dens=2.6)
    sh.plate(s, np.array([(-.040, .728), (.040, .728), (.040, .828), (-.040, .828)]), sh.through('z'), [(0, .384), (0, .394), (.002, .396)], 'leaf', 2.4); sh.turned(s, [(-.0640, .0120), (.0640, .0120)], 'pin', (0, NOTCH + .040, .394), RIGHT, 10, dens=1.3)
    return s
def sight_front():
    """The post in its round hood, on a foot that is welded to the jacket."""
    o = sh.Obj('SightFront', at=(0, FS, .350)); c = .4320
    sh.prism(o, sh.rounded([(FS - .128, .3435), (FS + .100, .3435), (FS + .066, .3660), (FS - .084, .3660)], (0, 0, .01, .01), 2), sh.through('x'), sh.soft_edge(-.038, .038, .006, seg=1), 'fsight', dens=1.4)
    sh.prism(o, np.array([(-.036, .356), (.036, .356), (.026, .386), (-.026, .386)]), sh.through('y'), [(0, FS - .064), (0, FS + .058)], 'fsight', dens=1.2)
    m = o.mark()                                            # two ears that nearly close over it: light falls on the post from above, and through a window in each
    for k in (1, -1):
        a = np.radians(np.linspace(-64, 60, 7)); L = np.array([(k * .0620 * math.cos(q), c + .0620 * math.sin(q)) for q in a] + [(k * .0525 * math.cos(q), c + .0525 * math.sin(q)) for q in a[::-1]]); sh.prism(o, L, sh.through('y'), [(.0015, FS - .058), (0, FS - .055), (0, FS + .055), (.0015, FS + .058)], 'hoodring', dens=1.5, longest=.12)
    sh.moved(o, m, lambda P: np.array([P[0], FS + (P[1] - FS) * (1 - .30 * max(0, (P[2] - c) / .06) + .24 * max(0, (c - P[2]) / .06)), P[2]]))
    sh.carve(o, tool(lambda t: sh.prism(t, sh.rounded([(FS - .030, c - .020), (FS + .030, c - .020), (FS + .012, c + .026), (FS - .012, c + .026)], .009, 2), sh.through('x'), [(0, -.2), (0, .2)], 'hoodring', dens=.9)), m)
    sh.turned(o, [(.380, .0140), (.398, .0140), (.402, .0125), (AIM + .021, .0120)], 'post', (0, FS, 0), UP, 10, caps=(False, True), dens=1.7); return o

def shape(folder=None):
    G = sh.begin(folder or os.path.join(HERE, 'final'), NAME, CLASS)
    body(); barrel(); stock(); drum(); bolt(); trigger(); sight_rear(); sight_front()
    for o in G.objs.values():
        o.v = [at(*p) for p in o.v]; o.at = at(*o.at)
        if 'handle' in o.moves: o.moves['handle'] = list(at(*o.moves['handle']))
    return G

POINTS = dict(Grip=(0, 0, 0), Muzzle=at(0, MUZ + .01, BORE), Sight=at(0, NOTCH, AIM), Support=at(0, 1.020, -.300))          # the hand's back stays under the line of aim
ALONE = ('Bolt', 'Mag')
PICS = ('hero', 'right', 'left', 'back34', 'close', 'fp_hip', 'fp_aim')
CAMS = {   # name: (eye, looks at, focal length), in the gun's own studs
    'hero': ((4.6, 7.0, 2.2), (0, 1.10, -.10), 68), 'right': ((13.8, .98, .4), (0, .98, -.10), 96), 'left': ((-13.8, .98, .4), (0, .98, -.10), 96), 'back34': ((-4.6, -5.4, 2.6), (0, .80, -.08), 56), 'close': ((-2.3, -.9, 1.15), (0, 1.25, -.05), 52),
    'port': ((1.6, .30, 1.75), (.04, 1.24, .28), 72), 'rear': ((-1.15, -1.5, 1.25), (0, .40, .26), 62), 'nose': ((2.1, 4.9, .95), (0, 2.95, .26), 72), 'butt': ((-1.9, -3.4, .85), (0, -1.0, -.18), 60), 'jacket': ((-2.8, 1.6, .85), (0, 2.45, .20), 62), 'flank': ((-3.0, .30, .70), (0, .85, .02), 56),
    'under': ((2.2, -.4, -1.7), (0, .75, -.10), 58), 'drum': ((-2.2, -1.2, .30), (0, 1.40, -.24), 62), 'magtop': ((1.2, .1, 1.9), (0, 1.44, -.10), 80), 'wayside': ((9.5, 1.0, -.25), (0, 1.0, -.35), 84), 'waybelow': ((3.2, -1.2, -3.0), (0, .95, -.35), 56), 'above': ((-1.5, .5, 8), (0, 1.0, .2), 62), 'notch': ((-.45, -.25, .95), (0, .68, .40), 86)}
CAMS = {n: (at(*e), at(*t), l) for n, (e, t, l) in CAMS.items()}
