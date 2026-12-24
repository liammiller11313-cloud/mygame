"""gun.py: the shape of the M24, the owner's old bolt rifle with its real parts on it. A prop for a video game: the outside, and what an opened bolt lets one see.

Studs, 5.9 to a meter. Muzzle +Y, top +Z, right side +X, (0, 0, 0) = the middle of the closed hand. The numbers were read off the owner's picture (ref/M24_color_side.png): P(px, py) is a point of it.
Body (receiver, tang, magazine, floor plate, trigger guard, scope base) · Barrel · Stock (with its butt on rods) · Guard (the fore-end) · SightRear (the scope in its rings) · SightFront · Bolt · Shell · Trigger."""
import sys, os, math
HERE = os.path.dirname(os.path.abspath(__file__))
for up in (('..', '..'), ('..', '..', '..')):
    for q in ('kit', 'families'):
        if os.path.exists(os.path.join(HERE, *up, 'kit', 'shape.py')): sys.path.insert(0, os.path.join(HERE, *up, q))
import numpy as np, shape as sh, far
from far import UP, DOWN, BACK, FRONT, RIGHT, LEFT, side, above, below, tool, cut, loft, slab, pillow, plug
NAME, CLASS = 'M24', 'Marksman'

# ── the numbers everything hangs on ──────────────────────────────────────────
P = lambda x, y: ((x - 343) / 206.2, (215 - y) / 206.2)
BORE = .337                                          # height of the barrel's middle
SCOPE = .600                                         # and of the scope's
RR, RB, RT = .0940, .0520, .0915                     # receiver, bolt, scope tube: half as thick
SEAM, NOSE, MUZ = 1.470, 3.180, 4.918                # where the fore-end begins and ends; the muzzle
PORT = (.727, 1.222)                                 # the open part of the receiver
REAR, RING = .505, 1.505                             # the receiver from back to front
BUTT = -1.066                                        # where the stock's wood ends and its black end plate begins
TOPZ = .332
FAR = .62
SHELL = (.745, .2475)                                # where the round's base lies, and how high
O = np.array([0, .05, .36])                          # so far the finished gun is moved up and forward: the hand holds it by its half grip and not round its bolt

# ── the stock ────────────────────────────────────────────────────────────────
def _outline():
    """All of it in one line, from the comb's back end over the wrist to the nose, back along the belly, round the grip."""
    top = [(-1.26, .279), (-.60, .271), (-.170, .264)]
    dip = far.smooth_line([(-.170, .264), (-.118, .247), (-.066, .200), (.000, .168), (.085, .169), (.190, .206), (.300, .252), (.420, .302), (.510, TOPZ)], 12)
    nose = [(.80, TOPZ), (1.20, TOPZ), (SEAM - .02, TOPZ), (SEAM + .02, TOPZ), (2.0, TOPZ), (2.6, TOPZ), (3.08, TOPZ - .001)] + [tuple(q) for q in sh.rounded([(3.0, .331), (NOSE, .326), (NOSE - .012, .124), (3.0, .121)], (0, .05, .075, 0), 4)[1:-1]]
    belly = [(2.90, .107), (2.60, .0935), (2.265, .0790), (1.88, .0660), (SEAM + .02, .0535), (SEAM - .02, .0520), (1.198, .036), (1.0, .0160), (.81, -.0080), (.60, -.0240), (.42, -.030)]
    grip = far.smooth_line([(.42, -.030), (.310, -.0270), (.235, -.0350), (.170, -.0620), (.120, -.1080), (.088, -.170), (.071, -.240), (.060, -.310), (.054, -.352)], 9)[1:]
    foot = sh.rounded([(.054, -.352), (.048, -.386), (-.100, -.380), (-.212, -.322), (-.218, -.262), (-.268, -.219)], (0, .030, .10, .055, .05, 0), 3)[1:]
    toe = [(-.345, -.266), (-.548, -.329), (-.742, -.383), (-.936, -.441), (-1.26, -.538)]
    return np.array(top + [tuple(q) for q in dip[1:]] + nose + belly + [tuple(q) for q in grip] + [tuple(q) for q in foot] + toe)
OUT = _outline()
g_ = lambda y, z, c, r: np.exp(-(((y - c[0]) / r[0]) ** 2 + ((z - c[1]) / r[1]) ** 2))
def line_near(y, z, a, b): a, b = np.array(a), np.array(b); d = b - a; t = np.clip(((y - a[0]) * d[0] + (z - a[1]) * d[1]) / (d @ d), 0, 1); return np.hypot(y - a[0] - t * d[0], z - a[1] - t * d[1])
CREASE = ((-.115, .205), (-.345, .085))
def wide(y, z):
    """Half as wide as the stock is at this place of its side."""
    w = sh.pchip([-1.3, -1.0, -.55, -.25, -.05, .12, .30, .48, .70, 1.25, 1.6, 2.4, 3.0, 3.3], [.136, .134, .127, .120, .112, .110, .118, .136, .158, .164, .165, .162, .150, .134], y)
    w = w + .030 * g_(y, z, (-.055, -.150), (.15, .16))                 # the palm swell
    w = w - .014 * sh.smooth(-z, -.02, .42) * (1 - sh.smooth(y, -.45, -.30))         # the butt gets slimmer toward its toe
    w = w - .036 * np.exp(-(line_near(y, z, *CREASE) / .058) ** 2)      # the hollow under the comb where the thumb goes round
    return w
def softness():
    s = []
    for y, z in OUT:
        hi = z > np.interp(y, [-1.3, 0, 3.2], [-.1, .02, .22])
        s.append((np.interp(y, [-1.3, -.2, -.08, .05, .28, .48, .56, 3.05, 3.12, 3.2], [.100, .100, .085, .080, .070, .040, .022, .022, .040, .045]) if hi else np.interp(y, [-1.3, -.32, -.24, -.15, .02, .10, .20, .45, .7, 1.3, 3.0, 3.1, 3.2], [.090, .080, .050, .055, .055, .070, .075, .070, .060, .075, .085, .070, .045])))
    return np.array(s)
SKIN = None
def body_of_wood(o, pid, y0, y1):
    """The stock from y0 to y1, with everything let into it."""
    global SKIN; SKIN = SKIN or far.pillow_skin(OUT, wide, softness()); sh.shading(pid, lambda x, y, z: SKIN(x, y - O[1], z - O[2])); m = o.mark(); crease = [np.array(CREASE[0]) * (1 - t) + np.array(CREASE[1]) * t + np.array((.46, .89)) * q for t in np.linspace(-.12, 1.15, 6) for q in (0, .045, -.045)]
    pillow(o, OUT, wide, softness(), pid, .105, 3, extra=[q for q in crease if q[1] < .175], split=(-.42, .52, 2.3), dens=1.0); big = 1.0
    cut(o, m, *([lambda t: sh.prism(t, [(-9, -1), (cutline(-1) if y0 < 0 else y0, -1), (cutline(1) if y0 < 0 else y0, 1), (-9, 1)], sh.through('x'), [(0, -big), (0, big)], 'woodend')]), *([lambda t: sh.box(t, (-big, y1, -big), (big, 9, big), 'woodend', 0, 'y')] if y1 < 9 else []))
    return m

cutline = lambda z: BUTT - .070 * (z + .10)                          # the stock's end leans
def stock():
    s = sh.Obj('Stock'); m = body_of_wood(s, 'stock', BUTT, SEAM - .004); cy = lambda r, a, b, sg=16: (lambda t: sh.turned(t, [(a, r), (b, r)], 'inlet', (0, 0, BORE), FRONT, sg, dens=.5))
    cut(s, m, cy(RR + .004, .475, 2.0), cy(RB + .0185, .10, .60, 14), lambda t: sh.box(t, (-.060, .700, .047), (.060, 1.250, .36), 'inlet', 0, 'z', dens=.5),
        lambda t: sh.prism(t, sh.rounded([(.690, .290), (.735, .270), (1.200, .270), (1.240, .290), (1.240, .45), (.690, .45)], 0), side(1, .02), [(0, 0), (0, .30)], 'inlet', dens=.6),                                       # the wood steps down under the port
        lambda t: sh.prism(t, sh.rounded([(.402, .45), (.402, .255), (.428, .222), (.540, .222), (.566, .255), (.566, .45)], (0, .02, .02, .02, .02, 0), 2), side(1, .018), [(0, 0), (0, .30)], 'inlet', dens=.6))       # room for the bolt handle's root
    # the end plate, the two rods, the wheel between them
    E = lambda y, i: sh.rounded([(-.118 + i, -.452 + i), (.118 - i, -.452 + i), (.130 - i, .268 - i), (-.130 + i, .268 - i)], (.075, .075, .095, .095), 4); lean = lambda p: p + np.array([0, -.070 * (p[2] + .10), 0])
    k = s.mark(); sh.prism(s, E(0, .004), sh.through('y', BUTT), [(.010, -.050), (0, -.040), (0, .004)], 'endplate', caps=(True, True), dens=1.0); sh.moved(s, k, lean)
    for z, r in ((.114, .0385), (-.292, .0345)):
        e = cutline(z); sh.turned(s, [(-1.420, r), (e - .03, r)], 'rod', (0, 0, z), FRONT, 12, caps=(False, False), dens=1.1); sh.turned(s, [(e - .078, r + .008), (e - .070, r + .016), (e - .036, r + .016)], 'collar', (0, 0, z), FRONT, 12, caps=(True, False), dens=1.1)
    sh.turned(s, [(-1.400, .0165), (BUTT - .04, .0165)], 'thread', (0, 0, -.0825), FRONT, 7, caps=(False, False), dens=1.0)
    sh.turned(s, [(BUTT - .138, .100), (BUTT - .128, .117), (BUTT - .064, .117), (BUTT - .056, .108), (BUTT - .036, .108)], ['wheelface', 'wheel', 'wheel', 'wheel'], (0, 0, -.0825), FRONT, 18, dens=1.2, caps=(True, False))
    # the butt: a black plate the rods go into, the olive pad on it
    A = lambda y, w, lo, hi, r: sh.rounded([(-w, lo), (w, lo), (w, hi), (-w, hi)], (r, r, r, r), 5)
    loft(s, [(-1.286, .084, -.440, .150, .08), (-1.336, .110, -.478, .236, .10), (-1.378, .114, -.488, .243, .102)], A, 'plate', 1.0, ends=(True, False))
    A = lambda y, w, lo, hi, r: sh.rounded([(-w, lo), (w, lo), (w, hi), (-w, hi)], (r, r, r, r), 7)
    loft(s, [(-1.360, .111, -.483, .239, .10), (-1.372, .126, -.524, .256, .115), (-1.440, .128, -.546, .258, .116), (-1.478, .124, -.549, .253, .112), (-1.500, .090, -.515, .217, .082)], A, 'pad', 1.3, ends=(False, True))
    return s

def guard():
    """The fore-end: the barrel lies free in it; under it a rail for a bipod, let in flush, with its stud."""
    g = sh.Obj('Guard'); m = body_of_wood(g, 'guard', SEAM + .004, 99); dz = lambda y: np.interp(y, [SEAM, 2.265, 2.9], [.053, .079, .107])
    cut(g, m, lambda t: sh.turned(t, [(1.0, .092), (NOSE + .1, .090)], 'channel', (0, 0, BORE + .002), FRONT, 18, dens=.8), lambda t: sh.prism(t, sh.stadium((0, 2.16), (0, 3.02), .034, 4), lambda a, b, h: np.array([a, b, dz(b) + .026 - h]), [(0, 0), (0, .10)], 'railslot', dens=.9))
    for x in (1, -1): sh.box(g, (x * .034, 2.17, .100), (x * .019, 3.01, .1080), 'accrail', 0, 'y', dens=.7)
    sh.turned(g, [(-.022, .022), (.000, .022), (.004, .013), (.018, .013)], 'stud', (0, 2.62, dz(2.62) - .002), DOWN, 8, caps=(False, True)); return g

# ── receiver ─────────────────────────────────────────────────────────────────
def body():
    b = sh.Obj('Body'); c = (0, 0, BORE); m = b.mark()
    sh.turned(b, [(REAR, RR - .008), (REAR + .010, RR), (RING - .030, RR), (RING, RR - .004)], 'receiver', c, FRONT, 28, bore=[(RING - .0005, .080), (1.40, .080)], dens=1.2, caps=(True, True))
    cut(b, m, lambda t: sh.turned(t, [(.3, RB + .0095), (1.392, RB + .0095)], 'raceway', c, FRONT, 14, dens=.7),
        lambda t: sh.prism(t, sh.rounded([(-.036, .60), (.30, .60), (.30, .296), (.055, .296), (.0, .337), (-.036, .40)], 0), sh.through('y'), [(0, PORT[0]), (0, PORT[1])], 'portedge', dens=.8),                                       # open above and to the right
        lambda t: sh.box(t, (-.043, .735, .10), (.043, 1.215, .33), 'raceway', 0, 'z', dens=.6),                                       # the way down into the magazine
        lambda t: sh.prism(t, [(REAR - .1, .270), (.558, .270), (.558, .60), (REAR - .1, .60)], side(1, .0), [(0, 0), (0, .2)], 'portedge', dens=.6),
        lambda t: sh.prism(t, [(REAR - .1, .373), (PORT[0] + .05, .373), (PORT[0] + .05, .60), (REAR - .1, .60)], lambda a, y, h: np.array([.030 + h, a, y]), [(0, 0), (0, .2)], 'portedge', dens=.6))                                 # the handle's way back
    sh.turned(b, [(RING - .002, .1035), (RING + .032, .1035)], 'lug', c, FRONT, 28, caps=(True, True), dens=1.0)                                                                # the recoil lug's ring between receiver and barrel
    # the tang behind it: a trough the bolt runs back over
    t = np.linspace(math.radians(186), math.radians(302), 9); sec = lambda y, r0, r1: [(r1 * math.cos(a), y, BORE + r1 * math.sin(a)) for a in t] + [(r0 * math.cos(a), y, BORE + r0 * math.sin(a)) for a in t[::-1]]
    G = np.array([sec(.330, RB + .0085, RB + .0185), sec(.345, RB + .0075, RB + .0210), sec(REAR + .012, RB + .0075, RB + .023)]); I = sh.grid(b, G, 'tang', dens=.9); sh.cap(b, I[0], 'tang', BACK)
    # the safety: a bent lever at the right of the tang, on its pin
    sh.prism(b, sh.rounded([(.392, .262), (.440, .262), (.440, .300), (.398, .318), (.352, .322), (.346, .308), (.384, .298)], 0), side(1, .068), [(0, 0), (0, .010), (.003, .013)], 'safety'); sh.turned(b, [(-.004, .0125), (.022, .0125), (.028, .008)], 'safety', (.076, .357, .315), RIGHT, 8, caps=(False, True)); 
    # the magazine: its walls, the follower with its ridge
    for x in (1, -1): sh.box(b, (x * .0435, .728, .036), (x * .052, 1.222, .285), 'magbox', 0, 'x', dens=.7)
    for y0, y1 in ((.722, .734), (1.216, 1.228)): sh.box(b, (-.0500, y0, .037), (.0500, y1, .262), 'magbox', 0, 'y', dens=.7)
    sh.prism(b, [(-.0425, .020), (.0425, .020), (.0425, .044), (.012, .044), (.004, .048), (-.012, .048), (-.018, .040), (-.0425, .040)], sh.through('y'), sh.soft_edge(.738, 1.212, .006, seg=1), 'follower', dens=1.0)
    # the floor plate under the stock, with its hinge and the trigger guard behind it
    low = lambda y: np.interp(y, [.30, .42, .60, .81, 1.0, 1.198, 1.45], [-.0270, -.030, -.0240, -.0080, .0160, .0360, .0505]); ys = [.735, .81, .90, 1.0, 1.10, 1.198, 1.30, 1.400]
    def strip(y, w, pid, up=.011, bev=.004): sh.prism(b, sh.rounded([(-w, 0), (w, 0), (w, 1), (-w, 1)], 0), lambda a, q, h: np.array([a, y[0] + (y[-1] - y[0]) * q, low(y[0] + (y[-1] - y[0]) * q) + .012 - h]), [(0, 0), (0, .012 + up - bev), (bev, .012 + up)], pid)
    def plate(y, w, pid, up=.011):
        G = [[(-w, q, low(q) + .012), (-w, q, low(q) - up + .004), (-w + .006, q, low(q) - up), (w - .006, q, low(q) - up), (w, q, low(q) - up + .004), (w, q, low(q) + .012)] for q in y]; I = sh.grid(b, G, pid, closed=False, out=DOWN); sh.cap(b, I[0], pid, BACK); sh.cap(b, I[-1], pid, FRONT)
    plate(ys, .060, 'floor'); plate([1.408, 1.43, 1.452], .052, 'floor', .013); plate([.262, .30, .36, .42, .50, .60, .728], .050, 'guardplate', .009); sh.turned(b, [(-.054, .013), (.054, .013)], 'hinge', (0, 1.404, low(1.404) - .010), RIGHT, 8)
    q = far.smooth_line([P(479, 220), P(477.5, 233), P(470.5, 248), P(458, 258.5), P(443, 262.2), P(427, 258.5), P(414, 248), P(407, 234), P(405, 219)], 15); u = np.linspace(-1, 1, 15); sh.sweep(b, q, .042, .0150 + .017 * np.abs(u) ** 2.4, .005, 'tguard', caps=(False, False), dens=1.1)
    sh.turned(b, [(-.004, .015), (.012, .015), (.015, .011)], 'catch', (0, .642, low(.642) - .008), DOWN, 10, caps=(False, True)); plug(b, (0, 1.431, low(1.431) - .013), DOWN, .019); plug(b, (0, .292, low(.292) - .009), DOWN, .017)
    base(b); return b

def base(b):
    """The long base the scope stands on: it goes over the open port like a bridge, screwed down in front and behind."""
    z0, z1 = .4375, .4800; w = .058; m = b.mark(); L = sh.rounded([(.545, .395), (.735, .395), (.760, z0), (1.195, z0), (1.220, .395), (1.545, .395), (1.560, .425), (1.560, .468), (1.545, z1), (.560, z1), (.545, .468)], (0, .006, .012, .012, .006, 0, .01, .006, .01, .01, .006), 2)
    sh.prism(b, L, sh.through('x'), sh.soft_edge(-w, w, .008, seg=1), 'base', dens=1.2, longest=.7)
    cut(b, m, lambda t: sh.turned(t, [(.40, RR - .003), (RING + .2, RR - .003)], 'raceway', (0, 0, BORE), FRONT, 24, dens=.4))
    for y in (.590, 1.505): sh.box(b, (-.047, y - .024, z1 - .004), (.047, y + .024, z1 + .013), 'base', 0, 'z'); plug(b, (0, y, z1 + .013), UP, .0185)

def barrel():
    r = sh.Obj('Barrel'); sh.turned(r, [(RING + .030, .0870), (1.75, .0868), (2.05, .0800), (3.2, .0770), (MUZ - .012, .0750), (MUZ, .0665)], 'barrel', (0, 0, BORE), FRONT, 24, bore=[(MUZ - .001, .0480), (MUZ - .020, .0240), (MUZ - .28, .0225)], mouth_pid='crown', dens=1.15, split=2); return r

def sight_front():
    f = sh.Obj('SightFront'); m = f.mark(); y0, y1 = 4.632, 4.768
    sh.prism(f, sh.rounded([(-.030, .385), (.030, .385), (.030, .424), (.036, .432), (.036, .452), (.026, .458), (-.026, .458), (-.036, .452), (-.036, .432), (-.030, .424)], 0), sh.through('y'), sh.soft_edge(y0, y1, .010, seg=1), 'fsight', dens=1.2)
    cut(f, m, lambda t: sh.turned(t, [(4.5, .0752), (4.9, .0746)], 'fsight', (0, 0, BORE), FRONT, 24, dens=.5))
    sh.prism(f, sh.rounded([(4.655, .452), (4.752, .452), (4.744, .470), (4.700, .476), (4.668, .470)], 0), sh.through('x'), sh.soft_edge(-.0095, .0095, .002, seg=1), 'blade', dens=1.4); [plug(f, (q * .0355, 4.700, .442), (q, 0, 0), .0095, .003, seg=6, low=True) for q in (1, -1)]; return f

# ── the scope ────────────────────────────────────────────────────────────────
def scope():
    s = sh.Obj('SightRear'); c = (0, 0, SCOPE); e0, e1 = .0290, 2.1850
    # eyepiece: a rubber ring, the ocular bell, its lock ring; tube; the front bell with its hood
    line = [(e0, .1170), (e0 + .008, .1255), (e0 + .058, .1235), (.330, .1262), (.410, .1190), (.476, .1010), (.479, .1055), (.512, .1055), (.515, RT), (1.520, RT), (1.700, .1080), (1.850, .1300), (1.925, .1410), (e1 - .008, .1430), (e1, .1380)]
    pid = ['eyerubber'] * 2 + ['tube'] * 4 + ['lockring'] * 2 + ['tube'] * 7; sh.turned(s, line, pid, c, FRONT, 26, bore=[(e1 - .001, .1290), (e1 - .076, .1190)], bore_pid='belly', mouth_pid='tube', caps=(False, False), dens=1.1, split=2, bore_dens=.8)
    def ball(pid, r, y, out, h):                                            # a lens shines like a piece of a ball, whatever its triangles are
        q = (r * r + h * h) / (2 * h); m_ = y - out * (q - h); sh.shading(pid, lambda X, Y, Z: np.sqrt(X ** 2 + (Y - O[1] - m_) ** 2 + (Z - O[2] - SCOPE) ** 2) - q)
    ball('glassfront', .1205, e1 - .074, 1, .020); ball('glassback', .0920, e0 + .034, -1, .014)
    def lens(r, y, out, bow, pid, n=24): f = lambda r, y: [(r * math.cos(a), y, SCOPE + r * math.sin(a)) for a in np.arange(n) * 2 * np.pi / n]; ax = ((1, 0, 0), (0, 0, 1)); I = sh.grid(s, [f(r, y), f(r * .60, y + out * bow * .7)], pid, out=(0, out, 0), plane=ax, dens=1.0); sh.cap(s, I[-1], pid, (0, out, 0), 1.0, ax)
    lens(.1205, e1 - .074, 1, .020, 'glassfront', 16)
    R_ = lambda r, y: [(r * math.cos(a), y, SCOPE + r * math.sin(a)) for a in np.arange(26) * 2 * np.pi / 26 - np.pi / 2]
    sh.grid(s, [R_(r, y) for r, y in ((.1170, e0), (.1000, e0 + .000), (.0900, e0 + .036))], ['eyerubber', 'belly'], out=BACK, dens=1.1, plane=((1, 0, 0), (0, 0, 1))); lens(.0920, e0 + .034, -1, .014, 'glassback')
    # the saddle in its middle and the two knobs on it
    y = .990; sh.turned(s, [(y - .150, RT - .003), (y - .115, RT + .0165), (y + .115, RT + .0165), (y + .150, RT - .003)], 'tube', c, FRONT, 24, caps=(False, False), dens=.9)
    sh.turned(s, [(.092, .072), (.130, .070), (.134, .0810), (.198, .0810), (.202, .0750), (.210, .0750), (.214, .0860), (.284, .0850), (.292, .0770)], ['turret'] * 1 + ['drum'] * 3 + ['turret'] * 4, (0, y, SCOPE), UP, 26, caps=(False, True), dens=1.2); plug(s, (0, y, SCOPE + .291), UP, .026, .006)
    sh.turned(s, [(.092, .064), (.120, .062), (.124, .0705), (.168, .0705), (.171, .0655), (.178, .0655), (.181, .0750), (.232, .0750), (.240, .0680)], ['turret'] * 1 + ['drum'] * 3 + ['turret'] * 4, (0, y, SCOPE), RIGHT, 20, caps=(False, True), dens=1.0); plug(s, (.239, y, SCOPE), RIGHT, .022, .006)
    # the third knob, for the lit cross, on the eyepiece
    y = .330; sh.turned(s, [(.104, .080), (.144, .0760), (.148, .0960), (.204, .0960), (.228, .0800)], 'turret', (0, y, SCOPE), UP, 26, caps=(False, True), dens=1.05)
    # the rings on their feet
    for y in (.730, 1.330): scope_ring(s, y)
    return s
def scope_ring(s, y):
    w = .054; c = (0, 0, SCOPE); a = np.arange(24) * 2 * np.pi / 24; R = lambda r, q: [(r * math.cos(t), q, SCOPE + r * math.sin(t)) for t in a]
    sh.grid(s, [R(RT - .002, y - w), R(RT + .0205, y - w + .003), R(RT + .0205, y + w - .003), R(RT - .002, y + w)], 'ring', dens=1.0)
    for x in (1, -1):                                                       # the ears where its two halves are screwed together
        for z0, z1 in ((SCOPE + .003, SCOPE + .034), (SCOPE - .036, SCOPE - .003)): sh.prism(s, [(.092, z0), (.142, z0), (.142, z1), (.092, z1)], lambda a, z, h, x=x: np.array([x * a, h, z]), [(0, y - w + .003), (0, y + w - .003)], 'ring', dens=1.0)
        for q in (-.027, .027): plug(s, (x * .124, y + q, SCOPE + .034), UP, .0135, .007, seg=6, low=True)
    m = s.mark(); sh.prism(s, [(-.066, .474), (.066, .474), (.066, .503), (.052, .518), (.058, SCOPE - .02), (-.058, SCOPE - .02), (-.052, .518), (-.066, .503)], sh.through('y'), sh.soft_edge(y - .082, y + .082, .010, seg=1), 'ringfoot', dens=1.2); cut(s, m, lambda t: sh.turned(t, [(y - .2, RT + .004), (y + .2, RT + .004)], 'ringfoot', c, FRONT, 20, dens=.5))
    sh.prism(s, [(y - .040, .450), (y + .040, .450), (y + .040, .486), (y - .040, .486)], sh.through('x'), sh.soft_edge(-.074, .074, .005, seg=1), 'ringfoot'); sh.turned(s, [(.070, .0290), (.092, .0290), (.097, .0250)], 'nut', (0, y, .4680), LEFT, 6, caps=(False, True), dens=1.2); sh.turned(s, [(.095, .0120), (.108, .0110)], 'nut', (0, y, .4680), LEFT, 8, caps=(False, True)); plug(s, (.074, y, .4680), RIGHT, .0225)

# ── what moves ───────────────────────────────────────────────────────────────
def bolt():
    b = sh.Obj('Bolt', at=(0, .80, BORE), slides=(0, -1, 0), far=FAR); c = (0, 0, BORE)
    sh.turned(b, [(.440, RB), (1.300, RB), (1.304, .0440), (1.356, .0430)], ['boltbody', 'boltbody', 'bolthead'], c, FRONT, 20, bore=[(1.3555, .0335), (1.338, .0330)], bore_pid='boltface', mouth_pid='bolthead', caps=(False, True), dens=1.1, split=2, bore_dens=.9)
    for s in (1, -1): sh.box(b, (-.022, 1.318, BORE + s * .030), (.022, 1.350, BORE + s * RB), 'bolthead', 0, 'y')
    # the shroud with the striker's end in it
    sh.turned(b, [(.276, .0200), (.282, .0250), (.298, .0250), (.299, .0370), (.308, .0440), (.390, .0535), (.436, .0535), (.442, .0500)], ['striker', 'striker', 'shroud', 'shroud', 'shroud', 'shroud', 'shroud'], c, FRONT, 16, caps=(True, True), dens=1.25)
    # the handle: its root round the bolt, the arm out and down, the knob
    sh.turned(b, [(.452, .0570), (.530, .0570)], 'handle', c, FRONT, 20, caps=(True, True))
    K = np.array((.262, .404, .112)); way = sh.spline([(.036, .492, .322), (.095, .490, .292), (.150, .482, .246), (.200, .461, .196), (.234, .435, .152), tuple(K + (-.010, .014, .018))], 8); sh.tube(b, way, np.interp(np.linspace(0, 1, 8), [0, .25, .7, 1], [.0330, .0290, .0215, .0185]), 'handle', 7, flat=1.0, up=(0, 1, 0), caps=(False, False), dens=1.2)
    d = K - way[-3]; d /= np.linalg.norm(d); a = np.linspace(-1.2, 1.3, 7); sh.turned(b, [(.043 * math.sin(q) * 1.06, .043 * math.cos(q)) for q in a], 'knob', K, d, 12, dens=1.3)
    b.moves.update(handle=[round(float(q), 3) for q in K + (.12, -.02, -.02)], spins={'at': [0, .80, BORE], 'about': [0, -1, 0], 'degrees': 62}); return b
def shell():
    y, z = SHELL; o = sh.Obj('Shell', at=(0, y + .21, z), slides=(0, 0, -1), far=.156); L, r = .418, .0352; sh.turned(o, [(0, r * .94), (.012, r), (.013, r * .85), (.022, r * .85), (.026, r * .985), (.300, r * .95), (.332, r * .72), (.366, r * .72)], 'case', (0, y, z), FRONT, 11, caps=(True, True), dens=1.0); sh.turned(o, [(.362, r * .66), (.390, r * .52), (L, r * .10)], 'tip', (0, y, z), FRONT, 10, caps=(False, True)); o.moves['handle'] = [-.13, round(y + .20, 3), .440]; return o
def trigger():
    t = sh.Obj('Trigger', at=(0, .428, -.020), turns=(1, 0, 0), degrees=-10); q = far.smooth_line([P(430, 214), P(429.5, 226), P(425.5, 236), P(425.5, 242.5), P(431, 248)], 8); sh.sweep(t, q, .0265, np.linspace(.0195, .0100, 8), .004, 'trigger', dens=1.4, caps=(False, True)); return t

def shape(folder=None):
    G = sh.begin(folder or os.path.join(HERE, 'final'), NAME, CLASS); body(); barrel(); stock(); guard(); scope(); sight_front(); bolt(); shell(); trigger()
    for o in G.objs.values():
        o.v = [tuple(np.array(v) + O) for v in o.v]; o.at = tuple(np.array(o.at) + O if o.moves else o.at)
        if 'handle' in o.moves: o.moves['handle'] = up(o.moves['handle'])
        if 'spins' in o.moves: o.moves['spins'] = {**o.moves['spins'], 'at': up(o.moves['spins']['at'])}
    return G
up = lambda p: [round(float(q), 4) for q in np.array(p) + O]

POINTS = dict(Grip=(0, 0, 0), Muzzle=up((0, MUZ + .01, BORE)), Sight=up((0, .029, SCOPE)), Support=up((0, 2.30, .080 - .34)), Eject=up((.10, .97, BORE + .06)))
MORE = {'port': up((-.20, SHELL[0] + .22, .520))}
ALONE = ('Bolt', 'Shell', 'Trigger')
PICS = ('hero', 'right', 'close', 'fp_hip', 'fp_aim', 'left', 'back34'); FINAL_MOVES = {}
CAMS = {   # name: (eye, looks at, focal length), in the gun's own studs
    'hero': ((6.6, 9.2, 2.6), (.05, 1.95, .16), 59), 'right': ((25, 1.70, 1.1), (0, 1.70, .16), 124), 'left': ((-25, 1.70, 1.1), (0, 1.70, .16), 124), 'back34': ((-5.6, -5.6, 3.6), (0, 1.35, .26), 50), 'close': ((2.55, -1.15, 1.95), (.02, .78, .38), 58),
    'rear': ((-1.9, -3.4, 1.9), (0, -.55, .15), 58), 'flank': ((3.6, .60, 1.05), (0, .60, .30), 52), 'lflank': ((-3.6, .55, 1.15), (0, .65, .30), 52), 'under': ((2.4, .2, -2.3), (0, .8, .1), 50), 'over': ((-.35, .60, 5.2), (0, .75, .4), 52), 'nose': ((1.7, 6.5, 1.15), (0, 4.30, .34), 66), 'butt': ((2.9, -2.9, .9), (0, -1.0, -.05), 60),
    'eye': ((-.75, -1.75, 1.15), (0, .20, .62), 70), 'port': ((.85, -.05, 1.35), (.0, .93, .32), 60), 'scope': ((-2.2, -1.5, 1.7), (0, .95, .60), 56), 'fore': ((2.8, 4.9, -1.0), (0, 2.45, .22), 52), 'wayside': ((13, .75, .35), (0, .75, .25), 78), 'waybelow': ((2.2, -1.6, 4.2), (0, .60, .30), 62)}
CAMS = {k: (tuple(up(e)), tuple(up(t)), l) for k, (e, t, l) in CAMS.items()}
