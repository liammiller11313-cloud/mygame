"""gun.py: the shape of the M1A EBR, the owner's old rifle in its aluminum chassis with its real parts on it. A prop for a video game: the outside, and what a moved piece lets one see.

Studs, 5.9 to a meter. Muzzle +Y, top +Z, right side +X, (0, 0, 0) = the middle of the closed hand. The numbers were read off the owner's picture (ref/M1AEBR_color_side.png): Y(px), Z(py), P(px, py) are places in it.
Body (chassis, the old receiver in it, trigger guard) · Barrel (with its gas cylinder) · Muzzle · SightFront · SightRear · Guard (the rails and their covers) · Stock · Grip · Mag · Bolt (with the operating rod and its handle) · Trigger."""
import sys, os, math
HERE = os.path.dirname(os.path.abspath(__file__))
for up in (('..', '..'), ('..', '..', '..')):
    for q in ('kit', 'families'):
        if os.path.exists(os.path.join(HERE, *up, 'kit', 'shape.py')): sys.path.insert(0, os.path.join(HERE, *up, q))
import numpy as np, shape as sh, far
from far import UP, DOWN, BACK, FRONT, RIGHT, LEFT, side, above, below, tool, cut, loft, slab, pillow, plug
NAME, CLASS = 'M1AEBR', 'Marksman'

# ── the numbers everything hangs on ──────────────────────────────────────────
Y = lambda x: (x - 415) / 227.1
Z = lambda y: (262 - y) / 227.1
P = lambda *q: [(Y(x), Z(y)) for x, y in q]
B = Z(87.5)                                          # height of the barrel's middle
AIM = Z(47.5)
CW, RW = .112, .086                                  # chassis and receiver: half as wide
MUZ, G0, G1 = Y(1368), Y(739), Y(1137)               # the muzzle; the handguard from back to front
BZ, BR = Z(94), .043                                 # the bolt: how high it runs, how thick it is
FAR = .40
MAG = (Y(618), Y(733))
F1 = lambda lo, hi, bev=.006: sh.soft_edge(lo, hi, bev, seg=1)
box = lambda w, z0, z1, r=.0, n=2: sh.rounded([(-w, z0), (w, z0), (w, z1), (-w, z1)], r, n)       # an outline seen from the back: (x, z)

# ── the body: the chassis and the old receiver in it ─────────────────────────
def body():
    b = sh.Obj('Body'); m = b.mark(); X = sh.through('x')
    C = P((376, 127), (463, 127), (503, 127), (508, 134), (520, 134), (526, 111), (736, 111), (738, 116), (738, 160), (733, 165), (612, 165), (604, 172), (470, 173), (462, 176), (384, 176), (372, 168), (372, 134)); sh.prism(b, sh.rounded(C, (.03, 0, 0, .02, .02, .02, 0, 0, .02, .02, .01, .02, .02, .02, .04, .03, .03), 2), X, F1(-CW, CW, .010), 'chassis', dens=1.15, longest=.7)
    cut(b, m, lambda t: sh.box(t, (-.076, MAG[0] - .012, Z(170)), (.076, MAG[1] + .012, Z(104)), 'well', 0, 'z', dens=.5),
        lambda t: [sh.prism(t, sh.stadium((Y(545), Z(137)), (Y(662), Z(137)), .0170, 4), side(s, CW - .012), [(0, 0), (0, .03)], 'groove', dens=.8) for s in (1, -1)],
        lambda t: [sh.prism(t, sh.stadium((Y(410), Z(150)), (Y(426), Z(150)), .027, 5), side(s, CW - .014), [(0, 0), (0, .03)], 'groove', dens=.9) for s in (1, -1)])
    # the block where the stock comes in, with a short rail on it
    sh.prism(b, box(.090, Z(131), Z(117), .012, 2), sh.through('y'), F1(Y(379), Y(455), .008), 'chassis'); far.belt.rail(b, lambda a, c, h: np.array([c, Y(381) + a, Z(117.5) + h]), .312, .124, .046, .0625, .028, .022, .046, 'toprail', 1.0)
    for s in (1, -1):                                                       # its big screws, the pin of the lock, a sling's loop socket
        for x, y, r in ((391, 150, .030), (445, 150, .030), (531, 149, .036)): plug(b, (s * CW, Y(x), Z(y)), (s, 0, 0), r, .010, 'bigscrew', 10, low=True)
        plug(b, (s * CW, Y(484), Z(160)), (s, 0, 0), .017, .005, 'pin', 6, low=True)
    # the lower part before the grip: a bridge of aluminum down its front
    sh.prism(b, sh.rounded(P((455, 170), (479, 170), (479, 190), (474, 204), (462, 206), (455, 196)), (0, 0, .02, .02, .02, .02), 2), X, F1(-.052, .052), 'chassis')
    # ── the receiver: heel, side walls, the ring the barrel goes into
    m = b.mark(); R = P((466, 138), (466, 106), (472, 91), (484, 82), (500, 79.5), (592, 79.5), (594, 78), (640, 78), (640, 78), (704, 78), (708, 63), (738, 63), (741, 66), (741, 118), (700, 118), (690, 138)); sh.prism(b, sh.rounded(R[:8] + R[9:], (0, .03, .04, .04, .02, 0, 0, 0, 0, .02, .02, 0, 0, 0, 0), 2), X, sh.soft_edge(-RW, RW, .024, seg=1), 'receiver', dens=1.25, longest=.7)
    cut(b, m, lambda t: sh.turned(t, [(Y(509), BR + .010), (Y(706), BR + .010)], 'raceway', (0, 0, BZ), FRONT, 12, dens=.8),
        lambda t: sh.box(t, (-(BR + .008), Y(597), Z(108)), (.20, Y(701), Z(60)), 'raceway', 0, 'z', dens=.9),
        lambda t: sh.box(t, (.010, Y(573), BZ - .018), (.2, Y(600), BZ + .040), 'raceway', 0, 'z', dens=.7),
        lambda t: sh.box(t, (-.0775, MAG[0] - .008, Z(145)), (.0775, MAG[1] + .006, Z(99.5)), 'raceway', 0, 'z', dens=.6),
        lambda t: sh.box(t, (RW - .012, Y(530), Z(108.5)), (.2, Y(700), Z(95)), 'raceway', 0, 'x', dens=.8))                              # the rail the operating rod runs in
    sh.prism(b, sh.rounded(P((597, 82), (597, 72), (604, 69), (700, 68), (706, 82)), (0, .01, .01, .01, 0), 2), X, F1(-RW + .001, -BR - .013), 'wall', dens=1.0)          # the left wall stands higher
    clip_ = b.mark(); sh.prism(b, sh.rounded(P((596, 81), (596, 58), (602, 53), (607, 57), (611, 66), (636, 73), (640, 81)), (0, .012, .006, .01, .02, .01, 0), 2), X, F1(-.054, .054), 'clip', dens=1.1); cut(b, clip_, lambda t: sh.box(t, (-.032, Y(585), Z(63.5)), (.032, Y(650), Z(40)), 'clip', 0, 'y', dens=.8))                   # the guide for loading strips
    cut_ = b.mark(); sh.turned(b, [(Y(728), .103), (Y(740), .103)], 'receiver', (0, 0, B), FRONT, 18, caps=(True, True))
    plug(b, (RW, Y(478), Z(113)), RIGHT, .020, .008, 'pin', 8, low=True); plug(b, (-RW, Y(478), Z(113)), LEFT, .020, .008, 'pin', 8, low=True)
    # the bolt catch on the left wall
    sh.prism(b, sh.rounded(P((640, 104), (676, 104), (676, 90), (668, 78), (650, 78), (640, 92)), .012, 2), side(-1, RW - .002), F1(0, .020, .005)[1:], 'lever'); plug(b, (-RW - .018, Y(658), Z(97)), LEFT, .014, .006, 'pin', 6, low=True)
    # the hook of the heel over the chassis
    q = far.smooth_line(P((448, 117), (449, 103), (455, 90.5), (465, 81.5), (477, 79.5), (489, 82.5)), 8); sh.sweep(b, q, .038, np.linspace(.0165, .0120, 8), .004, 'hook', dens=1.1)
    # ── trigger guard, its round latch, the paddle of the magazine's catch
    q = far.smooth_line(P((491, 170), (493, 185), (499, 199), (510, 210), (524, 213.5), (538, 210), (549, 201), (556, 192)), 14); sh.sweep(b, q, .034, .0160, .004, 'tguard', caps=(False, True), dens=1.1)
    sh.prism(b, sh.circle(.058, 12) + P((566, 187))[0], X, F1(-.024, .024, .007), 'tguard', [sh.Hole(sh.circle(.026, 8) + P((566, 187))[0], 0)], dens=1.1); slab(b, Y(486), Y(600), Z(176), Z(170), .044, 'tguard', .008, .004)
    sh.prism(b, sh.rounded(P((590, 171), (616.5, 171), (616.5, 200), (613, 205), (609, 203), (607, 184), (602, 178), (590, 178)), (0, 0, .01, .008, .008, .02, .02, 0), 2), X, F1(-.030, .030), 'lever', dens=1.1)
    return b

def barrel():
    r = sh.Obj('Barrel'); G = Z(116.5); sh.turned(r, [(Y(735), .066), (Y(1010), .0620), (Y(1292), .0590)], 'barrel', (0, 0, B), FRONT, 18, caps=(False, True), dens=1.0)
    sh.turned(r, [(Y(1000), .0410), (Y(1263), .0410)], 'gastube', (0, 0, G), FRONT, 14, caps=(False, False), dens=1.0)
    # the band round both, the gas cylinder's clamp and its plug
    sh.prism(r, sh.rounded([(-.050, G - .052), (.050, G - .052), (.062, G + .02), (.077, B - .02), (.077, B + .035), (.045, B + .072), (-.045, B + .072), (-.077, B + .035), (-.077, B - .02), (-.062, G + .02)], 0), sh.through('y'), F1(Y(1210), Y(1229), .005), 'band')
    sh.prism(r, sh.rounded([(-.058, G - .058), (.058, G - .058), (.066, G - .02), (.050, G + .055), (.066, B - .035), (.066, B + .032), (.035, B + .066), (-.035, B + .066), (-.066, B + .032), (-.066, B - .035), (-.050, G + .055), (-.066, G - .02)], 0), sh.through('y'), F1(Y(1262), Y(1289), .007), 'gasblock', dens=1.1)
    sh.turned(r, [(Y(1288), .0440), (Y(1297), .0440), (Y(1299), .0350), (Y(1311), .0350)], 'gasblock', (0, 0, G), FRONT, 14, caps=(False, True)); sh.turned(r, [(Y(1310), .0400), (Y(1323), .0400), (Y(1327), .0330)], 'plugnut', (0, 0, G), FRONT, 6, caps=(True, True), dens=1.1); plug(r, (.066, Y(1275), G + .004), RIGHT, .016, .006, 'pin', 6, low=True); plug(r, (-.066, Y(1275), G + .004), LEFT, .016, .006, 'pin', 6, low=True); return r

def muzzle():
    o = sh.Obj('Muzzle', at=(0, Y(1289), B)); m = o.mark(); a = Y(1289); sh.turned(o, [(a, .061), (a + .008, .067), (a + .088, .063), (MUZ - .050, .063), (MUZ - .044, .067), (MUZ - .008, .067), (MUZ, .061)], 'hider', (0, 0, B), FRONT, 18, bore=[(MUZ, .046), (MUZ - .20, .042), (MUZ - .202, .0225)], mouth_pid='crown', bore_pid='hiderin', bore_dens=.8, dens=1.3)
    def cuts(t):
        for i in range(5): w = math.radians(72 * i + 54); n = np.array([math.cos(w), 0, math.sin(w)]); u = np.array([-n[2], 0, n[0]]); sh.prism(t, sh.stadium((a + .128, 0), (MUZ - .075, 0), .0125, 2), lambda p, q, h, n=n, u=u: n * h + u * q + np.array([0, p, B]), [(0, .035), (0, .10)], 'slotcut', dens=.7)
    sh.carve(o, tool(cuts), m); return o
def sight_front():
    f = sh.Obj('SightFront'); m = f.mark(); y0, y1 = Y(1286), Y(1316); X = sh.through('x')
    sh.prism(f, box(.040, B + .035, Z(66), .008, 2), sh.through('y'), F1(y0, y1, .006), 'fsight', dens=1.1); cut(f, m, lambda t: sh.turned(t, [(y0 - .1, .0615), (y1 + .1, .0615)], 'fsight', (0, 0, B), FRONT, 20, dens=.4))
    for s in (1, -1):                                                       # two ears that lean outward, the post between them
        sh.prism(f, sh.rounded(P((1288, 68), (1313, 68), (1311, 57), (1308, 47), (1301, 42.5), (1294, 47), (1290, 57)), 0), lambda a, b, h, s=s: np.array([s * (h + .013 + .24 * max(0, b - Z(67))), a, b]), [(0, 0), (0, .009), (.003, .012)], 'ear', dens=1.2)
    sh.prism(f, P((1295, 68), (1307, 68), (1304, 60), (1303, 47.5), (1299, 47.5), (1298, 60)), X, F1(-.0115, .0115, .002), 'post', dens=1.3); plug(f, (0, Y(1287.8), Z(69.5)), BACK, .013, .005, 'screw', 6, low=True); return f

def sight_rear():
    s = sh.Obj('SightRear'); X = sh.through('x'); m = s.mark()
    # the two ears of the base, the aperture's slide between them
    for q in (1, -1): sh.prism(s, sh.rounded(P((528, 82), (528, 68), (534, 58), (546, 53), (557, 58), (564, 68), (590, 73), (592, 82)), 0), side(q, .046), F1(-.006, .036, .008), 'base', dens=1.2)
    slab(s, Y(531), Y(591), Z(82), Z(70), .046, 'base', .006, .004); k = s.mark()
    sh.prism(s, sh.rounded(P((547, 72), (547, 57), (550, 45), (556, 39.5), (566, 39), (576, 42), (583, 49.5), (588, 61), (590, 74), (581, 74), (579, 63), (575, 54), (569, 50.5), (565, 53), (563, 72)), 0), X, F1(-.0385, .0385, .0105), 'aperture', dens=1.3); cut(s, k, lambda t: sh.turned(t, [(Y(540), .0290), (Y(596), .0290)], 'peep', (0, 0, AIM), FRONT, 12, dens=.6))          # a ring one can really aim through, under its hood
    sh.prism(s, sh.rounded(box(.0415, Z(62), AIM + .0415), (0, 0, .0400, .0400), 5), sh.through('y'), F1(Y(549), Y(556), .003), 'aperture', [sh.Hole(sh.circle(.0275, 14) + (0, AIM), .002, pid='peep')], dens=1.7)
    for q in (1, -1): sh.turned(s, [(.078, .040), (.090, .040), (.091, .0690), (.128, .0690), (.134, .0630)], ['knobneck', 'knob', 'knob', 'knob'], (0, Y(544), Z(69)), (q, 0, 0), 18, caps=(False, True), dens=1.3); plug(s, (q * .133, Y(544), Z(69)), (q, 0, 0), .024, .006, 'screw', 8, low=True)
    return s

# ── the handguard: rails on four sides, round holes, two covers ──────────────
RY = [Y(772) + i * Y(415 + 45) for i in range(8)]
def guard():
    g = sh.Obj('Guard'); m = g.mark(); zb, zt = Z(150.5), Z(63); S = [(-.056, zb), (.056, zb), (.148, zb + .095), (.148, B + .020), (.080, zt - .006), (.056, zt), (-.056, zt), (-.080, zt - .006), (-.148, B + .020), (-.148, zb + .095)]
    sh.prism(g, S, sh.through('y'), F1(G0, G1 - .044, .008), 'guard', [sh.Hole(sh.circle(.114, 12) + (0, B - .035), 0, pid='inside', dens=.24)], 1.1, longest=.4, caps=(True, False))
    a, c = np.array([.080, zt - .006]), np.array([.148, B + .020]); n = np.array([(a - c)[1], 0, (c - a)[0]]); n /= np.linalg.norm(n); mid = (a + c) / 2
    for s in (1, -1): f = sh.look_frame((s * mid[0], 0, mid[1]), n * (s, 1, 1), FRONT); cut(g, m, lambda t: [sh.prism(t, sh.circle(.0275, 8) + (0, y), f, [(0, -.07), (0, .010)], 'vent', dens=.8) for y in RY])
    k = g.mark(); S2 = [(x * 1.035, B - .06 + (z - B + .06) * 1.03) for x, z in S]; sh.prism(g, S2, sh.through('y'), F1(G1 - .048, G1, .008), 'guard', [sh.Hole(sh.circle(.114, 12) + (0, B - .035), 0, pid='inside', dens=.24)], 1.1, longest=.6, caps=(True, True))                    # its front plate
    R = far.belt.rail; R(g, lambda q, x, h: np.array([x, G0 + .010 + q, zt - .003 + h]), G1 - G0 - .062, .126, Z(52) - zt + .003, .0625, .029, .022, .047, 'rail', 1.0)
    R(g, lambda q, x, h: np.array([x, Y(985) + q, zb + .003 - h]), G1 - .050 - Y(985), .126, zb + .003 - Z(156), .0625, .029, .022, .047, 'rail', .8)
    for s in (1, -1): R(g, lambda q, z, h, s=s: np.array([s * (.145 + h), Y(950) + q, Z(112.5) + z]), Y(1110) - Y(950), .126, .052, .0625, .029, .022, .047, 'siderail', .95); plug(g, (s * .080, Y(1125), zt - .030), n * (s, 1, 1), .017, .010, 'screw', 7, low=True)
    # the bracket under the barrel in front
    sh.prism(g, sh.rounded(P((1134, 104), (1147, 104), (1149, 112), (1147, 130), (1134, 136)), (0, .01, .02, .02, 0), 2), sh.through('x'), F1(-.055, .055), 'guard', dens=.9)
    # black covers: one over each side rail, one round the belly
    for s in (1, -1): sh.prism(g, sh.rounded(P((740, 126), (740, 98), (749, 85), (766, 80), (932, 80), (948, 88), (960, 104), (966, 126)), (0, .04, .04, .05, .06, .06, .04, 0), 2), side(s, 0), [(0, .140), (0, .186), (.007, .199), (.022, .205)], 'cover', dens=1.0, longest=.7)
    L = sh.rounded(P((738, 124.5), (985, 124.5), (996, 134), (1004, 152), (1001, 163), (747, 163), (738, 154)), (0, .03, .06, .05, .03, .04, .04), 2); m = g.mark(); pillow(g, L, lambda y, z: .196 - .075 * sh.smooth(-z, -Z(141), -Z(164)), [min(.045, .012 + 1.2 * abs(q[1] - Z(124.5))) for q in L], 'cover', .5, 2, dens=.95, split=(Y(872),))
    return g

# ── stock and grip ───────────────────────────────────────────────────────────
def stock():
    s = sh.Obj('Stock'); X = sh.through('x'); c = Z(134)
    sh.turned(s, [(Y(120), .0440), (Y(388), .0440)], 'tube', (0, 0, c), FRONT, 18, caps=(False, False), dens=1.1)
    # the long shell under the round tube, scalloped below: the notches the length is set by
    lo = [(150, 162)]
    for x in (232, 279, 328): lo += [(x - 11, 162), (x - 6, 157.5), (x + 6, 157.5), (x + 11, 162)]
    L = P((150, 131), (385, 131), (385, 158), (374, 162), *[(x, y) for x, y in lo[:0:-1]], (150, 162)); sh.prism(s, L, X, sh.soft_edge(-.068, .068, .022, seg=1), 'shell', dens=1.1, longest=.7)
    for x, w in ((192, 8), (247, 6), (366, 9)): sh.prism(s, sh.rounded(box(.074, Z(163.5), Z(121.5)), (.022, .022, .05, .05), 1), sh.through('y'), F1(Y(x - w), Y(x + w), .005), 'clamp', dens=1.0)
    # the skeleton of the butt: round holes through it, a pocket in its side
    B_ = sh.rounded(P((64, 121), (152, 121), (158, 128), (158, 160), (150, 166), (121, 229), (97, 279), (64, 287)), (0, .02, .02, .02, .02, .05, .03, 0), 3); hole = lambda x, y, r: sh.Hole(sh.circle(r, 8) + P((x, y))[0], 0, pid='holes')
    sh.prism(s, B_, X, F1(-.054, .054, .009), 'butt', [hole(138, 173, .0250), hole(128, 195, .0250), hole(117, 219, .0250)], dens=1.2, longest=.8)
    for q in (1, -1):
        sh.prism(s, sh.rounded(P((74, 118), (152, 118), (152, 131), (74, 131)), .012, 2), side(q, .040), F1(0, .034, .007)[1:], 'shell', dens=1.0); [plug(s, (q * .054, *P(k)[0]), (q, 0, 0), r, .010, 'bigscrew', 10, low=True) for k, r in (((90, 142), .040), ((123, 146), .032))]
        sh.prism(s, sh.rounded(P((76, 160), (116, 160), (84, 268), (76, 270)), .02, 2), side(q, .0535), [(0, -.003), (0, .006), (.004, .0095)], 'butt', [sh.Hole(sh.rounded(P((81, 168), (107, 168), (85, 246), (81, 248)), .012, 2), .002, .0068, pid='pocket', floor='pocket')], dens=1.1, caps=(False, True))
    # the rubber round its back
    L = sh.rounded(P((86, 106.5), (62, 107.5), (44, 115), (34, 131), (28.5, 160), (28.5, 258), (34, 284), (47, 294.5), (80, 294.5), (95, 280), (94, 268), (72, 285), (70, 123), (86, 123)), (.02, .05, .06, .06, 0, 0, .06, .05, .05, .04, 0, 0, 0, 0), 2); w = lambda y, z: .092 - .012 * sh.smooth(z, .55, .70) - .012 * sh.smooth(-z, .02, .16); L2 = np.asarray(L); pillow(s, L, w, np.where(L2[:, 0] > Y(66), .018, .054), 'rubber', .17, 2, dens=1.08)
    # the cheek piece: a shell that floats over the tube on two posts, open in front
    A = lambda y, w, lo, hi, r: sh.rounded([(-w, lo), (-w * .72, lo - .0), (w * .72, lo), (w, lo), (w, hi), (-w, hi)], (0, .012, .012, 0, r, r), 4)
    rows = [(86, .066, 98, 79, .03), (92, .088, 103, 71.5, .055), (252, .094, 104, 70.5, .062), (270, .092, 102, 70.5, .062), (304, .084, 89, 72, .050), (316, .066, 83, 74, .025)]; loft(s, [(Y(x), w, Z(a), Z(b), r) for x, w, a, b, r in rows], A, 'cheek', 1.25, end_pid='cheek')
    for x in (104, 139): sh.turned(s, [(Z(124), .0240), (Z(103), .0240)], 'cheekpost', (0, Y(x), 0), UP, 10, caps=(False, False), dens=1.1)
    for q in (1, -1): sh.prism(s, sh.rounded(P((98, 124), (98, 112), (146, 112), (146, 124)), .02, 2), side(q, .0255), [(0, -.004), (0, .006), (.003, .009)], 'shell', dens=.9)
    return s

def grip():
    g = sh.Obj('Grip'); fr = far.smooth_line(P((478, 174), (477.5, 192), (470, 206), (463, 214), (460, 224), (458, 234), (450, 243), (449, 253), (448.5, 262), (441, 270), (441, 281), (440.5, 290), (434, 299), (434.5, 307)), 21); bk = far.smooth_line(P((362, 303), (361, 288), (368, 268), (380, 243), (394, 220), (397.5, 206), (394, 192), (386, 174)), 10)
    L = np.r_[fr, P((432, 316), (415, 321), (392, 322), (372, 319), (363, 311)), bk]; A = Z(250); soft = np.where(L[:, 1] < Z(312), .030, np.where(L[:, 1] > Z(182), .030, .062))
    def w(y, z): t = Z(174) - z; return .074 + .016 * np.exp(-((t - .30) / .13) ** 2) + .006 * sh.smooth(t, .45, .62) - .006 * np.exp(-((t - .12) / .06) ** 2)
    pillow(g, L, w, soft, 'grip', .13, 2, dens=1.03); return g

def mag():
    """A straight box of pressed steel: its walls are stepped, between the steps lie long dark fields. The first round lies between its lips."""
    zt, zb = Z(134), Z(308); o = sh.Obj('Mag', at=(0, sum(MAG) / 2, zt), slides=(0, 0, -1), far=.80); y = lambda x: Y(x)
    half = [(.052, 618), (.071, 621), (.071, 629), (.064, 632), (.064, 679), (.073, 682.5), (.073, 687.5), (.064, 691), (.064, 712), (.073, 715.5), (.073, 720), (.060, 723), (.060, 730), (.050, 733)]; L = np.array([(w, y(x)) for w, x in half] + [(-w, y(x)) for w, x in half[::-1]]); m = o.mark(); lean = lambda a, b, h: np.array([a, b, h + .035 * (b - y(618)) / (y(733) - y(618)) * (h < zb + .1)])
    sh.prism(o, L, lean, [(0, zb), (0, zt)], 'mag', [sh.Hole(sh.rounded([(-.050, y(623)), (.050, y(623)), (.050, y(728)), (-.050, y(728))], .008, 2), 0, .06, pid='maginside', floor='follower')], dens=1.0, longest=.6, corner=30)
    sh.prism(o, sh.rounded([(-.066, y(619)), (.066, y(619)), (.066, y(732)), (-.066, y(732))], .012, 2), lambda a, b, h: np.array([a, b, zb + .035 * (b - y(618)) / (y(733) - y(618)) - h]), [(0, -.002), (0, .012), (.004, .016)], 'magfoot', dens=.8)
    for s in (1, -1): sh.prism(o, [(s * .052, zt - .002), (s * .061, zt - .002), (s * .058, zt + .022), (s * .036, zt + .036), (s * .033, zt + .029), (s * .050, zt + .017)], sh.through('y'), [(0, y(640)), (0, y(706))], 'lips', dens=1.0)
    r = .0350; c = (.006, y(628), zt + .008); sh.turned(o, [(0, r * .94), (.012, r), (.013, r * .85), (.022, r * .85), (.026, r * .985), (.300, r * .95), (.332, r * .72), (.366, r * .72)], 'case', c, FRONT, 9, caps=(True, False)); sh.turned(o, [(.362, r * .66), (.390, r * .52), (.418, r * .10)], 'tip', c, FRONT, 8, caps=(False, True))
    return o

# ── what moves ───────────────────────────────────────────────────────────────
def bolt():
    b = sh.Obj('Bolt', at=(0, Y(650), BZ), slides=(0, -1, 0), far=FAR); y0, y1 = Y(607), Y(703)
    sh.turned(b, [(y0, .036), (y0 + .006, BR), (Y(690), BR), (Y(691), .040), (y1, .040)], 'bolt', (0, 0, BZ), FRONT, 12, dens=1.3); sh.box(b, (.024, Y(668), BZ - .012), (.094, Y(698), BZ + .032), 'bolt', .008, 'x', seg=1); sh.box(b, (-.012, Y(612), BZ + .030), (.012, Y(684), BZ + .047), 'bolt', .005, 'z', seg=1)                                     # its lug with the roller, the extractor's back
    # the operating rod: a flat bar along the receiver, the hump over the bolt's lug, the hooked handle outside, the rod that goes forward into the handguard
    O = sh.rounded(P((652, 109), (652, 97), (660, 88), (668, 82), (697, 82), (702, 90), (735, 95), (735, 107), (700, 109)), (.01, .01, .02, .02, .02, .03, .01, .01, .02), 2); sh.prism(b, O, sh.through('x'), F1(RW + .002, RW + .036, .008), 'oprod', dens=1.3)
    sh.turned(b, [(Y(726.5), .0230), (Y(852), .0230), (Y(856), .018)], 'oprod', (.0685, 0, Z(103)), FRONT, 6, dens=.6)
    q = np.array([(RW + .020, Y(684), Z(98)), (RW + .058, Y(684), Z(99)), (RW + .096, Y(684), Z(103)), (RW + .122, Y(682), Z(113)), (RW + .126, Y(675), Z(127)), (RW + .122, Y(667), Z(139))]); C_ = sh.spline(q, 9); sh.tube(b, C_, [.042, .040, .035, .030, .029, .034, .041, .042, .030], 'handle', 8, flat=.62, up=(0, 1, 0), caps=(False, True), dens=1.4)
    b.moves['handle'] = [round(RW + .24, 3), round(Y(672), 3), round(Z(125), 3)]; return b
def trigger():
    t = sh.Obj('Trigger', at=(0, Y(531), Z(166)), turns=(1, 0, 0), degrees=-13); q = far.smooth_line(P((531, 166), (528, 175), (521, 182), (515, 190), (515.5, 198)), 7); sh.sweep(t, q, .0240, np.linspace(.0175, .0085, 7), .004, 'trigger', dens=1.4, caps=(False, True)); return t

def shape(folder=None):
    G = sh.begin(folder or os.path.join(HERE, 'final'), NAME, CLASS); body(); barrel(); muzzle(); sight_front(); sight_rear(); guard(); stock(); grip(); mag(); bolt(); trigger(); return G

POINTS = dict(Grip=(0, 0, 0), Muzzle=(0, MUZ + .01, B), Sight=(0, Y(553), AIM), Support=(0, Y(870), Z(163) - .26), Eject=(.12, Y(650), B))
MORE = {}
ALONE = ('Bolt', 'Mag', 'Trigger')
PICS = ('hero', 'right', 'close', 'fp_hip', 'fp_aim', 'left', 'back34'); FINAL_MOVES = {}
CAMS = {   # name: (eye, looks at, focal length), in the gun's own studs
    'hero': ((6.4, 8.4, 2.5), (.05, 1.30, .38), 62), 'right': ((25, 1.25, 1.2), (0, 1.25, .36), 134), 'left': ((-25, 1.25, 1.2), (0, 1.25, .36), 134), 'back34': ((-5.2, -5.4, 3.5), (0, 1.05, .40), 54), 'close': ((2.7, -.85, 1.75), (.02, .95, .62), 58),
    'rear': ((-1.9, -3.4, 1.9), (0, -.55, .45), 58), 'flank': ((3.8, .55, 1.05), (0, .60, .50), 52), 'lflank': ((-3.8, .55, 1.15), (0, .65, .50), 52), 'under': ((2.6, .2, -2.3), (0, .8, .3), 50), 'over': ((-.35, .80, 5.2), (0, .95, .6), 52), 'nose': ((1.7, 6.3, 1.45), (0, 3.55, .72), 60), 'butt': ((2.9, -3.1, 1.3), (0, -.95, .40), 54),
    'eye': ((-.62, -.90, 1.42), (0, .70, .86), 74), 'port': ((.95, .10, 1.65), (.03, 1.0, .74), 60), 'sight': ((-.95, -.75, 1.65), (0, .75, .86), 66), 'fore': ((3.2, 4.1, 1.9), (0, 2.30, .65), 52), 'wayside': ((13, .95, .45), (0, .95, .25), 78), 'waybelow': ((4.4, -1.2, -3.0), (0, .85, .25), 56)}
