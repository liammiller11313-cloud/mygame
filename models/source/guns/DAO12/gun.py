"""gun.py: the shape of the drum shotgun, after the owner's own model. A prop for a video game: the outside, and what a moved piece lets one see.

Studs, 5.9 to a meter. Muzzle +Y, top +Z, right +X, (0, 0, 0) = the middle of the closed hand. Q(px, py) is a place in the owner's color picture (ref/DAO12_color_side.png, muzzle to the left).
Body (receiver, bridge over the drum, front plate with its arm and the winding key, trigger guard) · Barrel (with its slotted jacket) · Muzzle · Guard (the front grip on its clamp) · Grip · Stock · Sight · Mag (the drum) · Trigger."""
import sys, os, math
HERE = os.path.dirname(os.path.abspath(__file__))
import numpy as np, shape as sh
UP, DOWN, BACK, FRONT, RIGHT, LEFT = (0, 0, 1), (0, 0, -1), (0, -1, 0), (0, 1, 0), (1, 0, 0), (-1, 0, 0)
NAME, CLASS = 'DAO12', 'Shotgun'
def Q(px, py): return ((865 - px) / 290., (290 - py) / 296.)
def QS(*p): return [Q(*q) for q in p]
BORE = .429; AX, RD = .0900, .4430                     # the barrel's height; the drum's axle and its radius
D0, D1 = .512, 1.108                                   # the drum's back and front
CH = AX + RD - .1050                                   # (the topmost chamber stands behind the barrel)
MUZ, AIM = 2.845, .7450
RW = .132                                              # the receiver, half as wide
side = lambda s: (lambda a, b, h: np.array([s * h, a, b]))
def tool(*build):
    t = sh.Obj('tool', loose=True)
    for q in build: q(t)
    return t
def dot(o, c, n, r, h=.006, pid='pin', seg=8, dens=1.1):
    """A pin's end, a rivet: a low dome."""
    sh.turned(o, [(-.003, r * 1.1), (h, r * .72)], pid, c, n, seg, caps=(False, True), dens=dens)
def arc(c, r, a0, a1, n): t = np.radians(np.linspace(a0, a1, n)); return np.stack([c[0] + r * np.cos(t), c[1] + r * np.sin(t)], 1)

# ── the frame that holds the drum ────────────────────────────────────────────
def bridge_section(w, top, gap):
    """A block that lies on the drum: its lower side is hollow like the drum is round."""
    a = math.degrees(math.asin(w / (RD + gap))); L = arc((0, AX), RD + gap, 90 - a, 90 + a, 5)[::-1]; c = .030
    return np.r_[L, [(w, top - c), (w - c, top), (-w + c, top), (-w, top - c)]]
def body():
    b = sh.Obj('Body')
    # the receiver: folded steel, blue-gray, open below behind the drum
    P = [(D0 - .050, .256), (D0 - .050, .630), (.080, .630), (.080, .256)]
    m = b.mark(); sh.prism(b, sh.rounded(P, (.012, .010, 0, 0), 2), sh.through('x'), sh.soft_edge(-RW, RW, .012, seg=1), 'receiver', dens=1.1, longest=.6)
    # a pressed rib along each side and its rolled lower edge
    for s in (1, -1): sh.prism(b, sh.stadium((.120, .2790), (.440, .2790), .0125, 3), side(s), [(0, RW - .004), (0, RW + .004), (.005, RW + .009)], 'receiver', caps=(False, True), dens=.9)
    # its back: the brown block the stock is hinged on, cut off slanting at the top
    P = [(.0830, .262), (.0830, .634), Q(893, 104), Q(921, 137), Q(921, 178), Q(908, 214)]
    sh.prism(b, sh.rounded(P, (.015, .015, .030, .030, .040, .020), 3), sh.through('x'), sh.soft_edge(-RW - .006, RW + .006, .013, seg=1), 'rear', dens=1.25, longest=.6)
    # what one sees from behind: a plate let into the slanting back, held by two screws, one over the other (side by side they look like eyes)
    f = sh.look_frame((0, Q(921, 158)[0], .455), BACK); sh.plate(b, sh.rect(.165, .150, .022, 2), f, [(0, -.004), (0, .006), (.004, .010)], 'plate', 1.2)
    for x in (-.047, .047): sh.screw(b, f(0, x, .010), BACK, .0165, 25 if x < 0 else 70, 'slot', .0045, seg=12)
    # the bridge: the block over the drum that carries barrel and sight
    L = bridge_section(.172, .664, .013); sh.prism(b, sh.rounded(L, (0,) * 5 + (.010, .012, .012, .010), 2), sh.through('y'), sh.soft_edge(D0 - .060, D1 + .030, .010), 'bridge', dens=1.15, longest=.5)
    T = sh.Twins()
    for s in (1, -1):
        for i, px in enumerate((587, 683)):
            c = (s * .172, *Q(px, 117)); sh.turned(b, [(-.003, .0500), (.010, .0460)], 'washer', c, (s, 0, 0), 12, caps=(False, True), dens=1.1); sh.screw(b, (s * .1815, *Q(px, 117)), (s, 0, 0), .0390, 20 + 50 * i + 15 * s, 'slot', .018, seg=10, dens=1.2)
    # the front plate: a round boss about the barrel's root, and an arm down to the axle
    sh.turned(b, [(D1 + .015, .1950), (D1 + .036, .1950), (D1 + .052, .1860), (D1 + .076, .1480), (D1 + .104, .1240), (D1 + .150, .1100), (D1 + .154, .1040)], 'boss', (0, 0, BORE), FRONT, 24, dens=1.1, split=2, caps=(True, True))
    P = [(-.112, BORE - .085), (-.098, AX + .05), (-.0860, AX), (-.052, AX - .073), (.052, AX - .073), (.0860, AX), (.098, AX + .05), (.112, BORE - .085)]; sh.prism(b, sh.rounded(P, (0, .03, .05, .05, .05, .05, .03, 0), 3), sh.through('y'), sh.soft_edge(D1 + .012, D1 + .058, .009), 'arm', dens=1.1)
    for x in (-.078, .078): dot(b, (x, D1 + .056, AX + .220), FRONT, .0170, .010)
    key(b)
    # behind the drum: the thin arm that holds the axle's other end
    P = [(-.085, .285), (-.075, AX), (-.048, AX - .066), (.048, AX - .066), (.075, AX), (.085, .285)]; sh.prism(b, sh.rounded(P, (0, .05, .04, .04, .05, 0), 3), sh.through('y'), sh.soft_edge(D0 - .047, D0 - .012, .006, seg=1), 'hanger', dens=.9)
    dot(b, (0, D0 - .046, AX), BACK, .038, .012, dens=.9)
    # the trigger's housing and the guard
    P = [Q(816, 206), Q(816, 264), Q(806, 272), Q(797, 263), Q(791, 238), Q(774, 220.5), Q(745, 217.5), Q(745, 206)]; sh.prism(b, sh.rounded(P, (0, .010, .010, .02, .03, .02, .004, 0), 2), sh.through('x'), sh.soft_edge(-.058, .058, .008, seg=1), 'housing', dens=1.0)
    p = QS((806, 256), (795, 264), (780, 279), (766, 286.5), (750, 287.5), (727, 287)); k = 8; t = np.linspace(0, 1, k); sh.sweep(b, sh.spline(p, k), np.interp(t, [0, .3, 1], [.050, .044, .044]), .0180, .006, 'guard', dens=1.1, crown=.002)
    for s in (1, -1):
        dot(b, (s * .058, *Q(800, 228)), (s, 0, 0), .0165)
    # the hinge's middle: the pin the stock turns on, right through the block
    return b

def key(b):
    """The round winding key at the drum's front: a stem with flats, a thick ring, and in the ring a small bar."""
    y = Q(511, 262)[0]; z = AX + .010
    sh.turned(b, [(D1 + .050, .062), (D1 + .066, .062), (D1 + .072, .056), (D1 + .074, .036), (D1 + .150, .034)], 'keyhub', (0, 0, z), FRONT, 10, dens=1.1, caps=(False, True))
    y += .012; n = 14; r = .0750; a = np.arange(n) * 2 * np.pi / n; path = [(0, y + r * math.cos(t), z + r * math.sin(t)) for t in a]; sh.tube(b, path, .0310, 'key', 7, closed=True, dens=1.2, up=(1, 0, 0))
    sh.prism(b, sh.rounded([(y - .075, z - .032), (y + .040, z - .020), (y + .052, z), (y + .040, z + .020), (y - .075, z + .032)], .006, 2), sh.through('x'), sh.soft_edge(-.022, .022, .006, seg=1), 'keybar', dens=1.1)

# ── barrel, jacket, muzzle ───────────────────────────────────────────────────
SLOTS = ((107, 172), (203, 268), (322, 388), (417, 483))
def barrel():
    r = sh.Obj('Barrel', at=(0, D1 + .06, BORE)); at = (0, 0, BORE)
    sh.turned(r, [(D1 + .165, .0640), (2.7115, .0640)], 'barrel', at, FRONT, 16, bore=[(2.7115, .0560), (2.500, .0560)], dens=.75, caps=(False, False))
    m = r.mark(); sh.turned(r, [(D1 + .165, .1000), (2.700, .1000), (2.706, .0930)], 'jacket', at, FRONT, 24, bore=[(2.706, .0870), (D1 + .20, .0865)], bore_pid='inside', dens=1.05, split=2, bore_dens=.35)
    def slots(t):
        for s in (1, -1):
            for a, c in SLOTS: ya, yb = Q(a, 0)[0], Q(c, 0)[0]; w = .0215; sh.prism(t, sh.stadium((yb + w, BORE + .030), (ya - w, BORE + .030), w, 4), side(s), [(0, .045), (0, .16)], 'slotwall', dens=.6)
    sh.carve(r, tool(slots), m)
    return r
def muzzle():
    """A cap screwed on in front of the jacket, with grooves to turn it by."""
    o = sh.Obj('Muzzle', at=(0, 2.70, BORE)); fl = lambda a, y: 1 - .055 * (int(round(a / 15.)) % 2) * (2.735 < y < 2.788)
    sh.turned(o, [(2.708, .0520), (2.708, .0960), (2.716, .1040), (2.738, .1040), (2.782, .1040), (2.788, .1040), (2.824, .1010), (MUZ, .0860)], 'cap', (0, 0, BORE), FRONT, 24, bore=[(MUZ, .0690), (MUZ - .014, .0560), (MUZ - .30, .0500)], mouth_pid='crown', dens=1.2, caps=(False, True), flute=fl); return o

# ── grips: a loft of rounded sections ────────────────────────────────────────
def lofted(o, front, back, half, top, low, pid, n=22, rnd=.62, cols=3, round_low=.012, dens=1.0, capped=.7):
    """front, back: lines (y, z) down the grip; half: (z, half width). Sections lie level."""
    F, B = [np.array(sorted(q, key=lambda p: p[1])) for q in (front, back)]; H = np.array(sorted(half)); z = np.r_[top, F[(F[:, 1] < top - .01) & (F[:, 1] > low + round_low + .004), 1][::-1], low + round_low]; G = []
    Fs, Bs = [lambda q, L=L: sh.pchip(L[:, 1], L[:, 0], q) for L in (F, B)]
    for i, q in enumerate(z): y1, y0, w = float(Fs(q)), float(Bs(q)), float(sh.pchip(H[:, 0], H[:, 1], q)); L = sh.rect(2 * w, y1 - y0, min(w, (y1 - y0) / 2) * rnd, cols, (0, (y0 + y1) / 2)); G.append([(a, b, q) for a, b in L])
    y1, y0, w = float(Fs(low)), float(Bs(low)), H[0][1]; e = round_low; L = sh.rect(2 * w - .7 * e, y1 - y0 - .7 * e, min(w, (y1 - y0) / 2) * rnd, cols, (0, (y0 + y1) / 2)); G.append([(a, b, low + .28 * e) for a, b in L]); L = sh.rect(2 * w - 2 * e, y1 - y0 - 2 * e, min(w, (y1 - y0) / 2) * rnd * .9, cols, (0, (y0 + y1) / 2)); G.append([(a, b, low) for a, b in L])
    k = len(G[0]); I = sh.grid(o, G, pid, parts=[(0, k // 2, dens), (k // 2, k, dens)]); sh.cap(o, I[-1], pid, DOWN, capped); sh.cap(o, I[0], pid, UP, .2)
FRONTG = QS((262, 192), (262, 206), (258, 222), (261, 233), (255, 246), (260, 260), (253.5, 274), (259.5, 288), (252.5, 303), (258.5, 317), (252.5, 331), (255, 343), (257, 348))
BACKG = QS((333, 192), (331, 206), (333, 222), (337, 246), (341, 274), (344.5, 303), (346.5, 331), (347, 343), (345, 348))
def guard():
    o = sh.Obj('Guard', at=(0, 1.96, BORE)); y0, y1 = Q(355, 0)[0], Q(238, 0)[0]
    a = arc((0, BORE), .0975, 200, 340, 7); c = arc((0, BORE), .1230, 340, 200, 7); L = np.r_[a, c]; L[:, 1] = np.where(np.arange(14) > 6, np.minimum(L[:, 1], BORE - .0415), L[:, 1])
    sh.prism(o, L, sh.through('y'), sh.soft_edge(y0, y1, .008), 'clamp', dens=1.0, longest=.5)
    P = [(y0 + .014, BORE - .0875), (y1 - .014, BORE - .0875), (y1 - .017, .312), Q(268, 199), Q(320, 199), (y0 + .017, .312)][::-1]; sh.prism(o, sh.rounded(P, (.02, .03, .03, .02, .004, .004), 2), sh.through('x'), sh.soft_edge(-.062, .062, .012, seg=1), 'clamp', dens=.9)
    for s in (1, -1):
        for y in (y0 + .050, y1 - .050): n = np.array([s * math.cos(.35), 0, -math.sin(.35)]); dot(o, np.array([0, y, BORE]) + n * .1190, n, .0190, .013)
    lofted(o, FRONTG, BACKG, [(.36, .070), (.28, .074), (.18, .079), (.02, .083), (-.12, .085), (-.20, .084)], .326, Q(0, 348)[1], 'frontgrip', 30)
    return o

FRONTP = QS((808, 205), (806, 232), (809, 250), (815, 266), (817, 276), (824, 290), (820, 303), (818, 314), (829, 330), (827, 343), (824, 356), (832.5, 371), (831, 382), (829, 391), (832, 399))
BACKP = QS((915, 205), (907, 222), (899, 240), (897, 258), (900, 275), (907, 293), (914, 310), (920, 335), (924, 360), (927, 385), (927, 399))
def grip():
    o = sh.Obj('Grip', at=(0, 0, 0)); lofted(o, FRONTP, BACKP, [(.30, .098), (.20, .094), (.10, .088), (0, .087), (-.15, .093), (-.37, .098)], .280, Q(0, 399)[1], 'grip', 32)
    for s in (1, -1): sh.turned(o, [(-.004, .0240), (.010, .0195)], 'button', (s * .0935, *Q(823, 243)), (s, 0, 0), 8, caps=(False, True), dens=1.2)
    return o

# ── the stock ────────────────────────────────────────────────────────────────
XA, XB = RW + .014, .0900                                 # the arms: outside beside the block, inside where they lie on the bar
def armx(y): return XB + (XA - XB) * float(sh.smooth(y, -.330, -.060))
def stock():
    s = sh.Obj('Stock', at=(0, *Q(842, 145)))
    ST = [((753, 118), (753, 158)), ((757, 106), (757, 176)), ((766, 99.5), (766, 190)), ((792, 99), (792, 205.5)), ((838, 99), (838, 210)), ((868, 137), (868, 213)), ((893, 163), (890, 220)), ((920, 179), (908, 227)), ((944, 187), (926, 234)), ((967, 191), (942, 240))]
    for q in (1, -1):
        G = []
        for u, l in ST:
            (yu, zu), (yl, zl) = Q(*u), Q(*l); e, t = .009, .030; at = lambda k, h: (q * (armx(yl + (yu - yl) * k) + h), yl + (yu - yl) * k, zl + (zu - zl) * k); w = e / (zu - zl); G.append([at(w, 0 - .004), at(0, e), at(0, t - e), at(w, t), at(1 - w, t), at(1, t - e), at(1, e), at(1 - w, 0 - .004)])
        I = sh.grid(s, G, 'sidearm', dens=1.15); [sh.cap(s, I[n], 'sidearm', d, .8) for n, d in ((0, FRONT), (-1, BACK))]
        # what sits on it: the loop of bent wire in its two clips, the big hinge screw
        X = XA + .030; y, z0, z1 = Q(796, 0)[0], Q(0, 164)[1], Q(0, 109)[1]; R = sh.stadium((y, z0), (y, z1), .030, 5); sh.tube(s, [(q * (X + .010), a, b) for a, b in R], .0100, 'loop', 5, closed=True, dens=1.1, up=(1, 0, 0))
        sh.prism(s, sh.rounded([(y - .062, .432), (y + .014, .444), (y + .014, .516), (y - .062, .528)], .010, 3), side(q), [(0, X - .003), (0, X + .017), (.005, X + .022)], 'clip', caps=(False, True), dens=1.1)
        sh.turned(s, [(-.003, .0415), (.013, .0365)], 'washer', (q * X, *Q(842, 145)), (q, 0, 0), 14, caps=(False, True)); sh.screw(s, (q * (X + .0125), *Q(842, 145)), (q, 0, 0), .0265, 35, 'slot', .010, seg=10, dens=1.2)
        sh.screw(s, (q * (RW + .004), *Q(879, 148)), (q, 0, 0), .0290, 80, 'hex', .013, seg=10, dens=1.2)
        dot(s, (q * (armx(Q(938, 212)[0]) + .029), *Q(938, 211)), (q, 0, 0), .0150)
    # the bar: an upper square tube, a narrower one under it
    A, B = Q(915, 0)[0], Q(1312, 0)[0]
    P = [Q(1312, 200), Q(1312, 238), Q(1075, 236), Q(935, 236), Q(915, 226), Q(915, 200), Q(965, 189.5), Q(1075, 192)]; sh.prism(s, sh.rounded(P, (0, 0, .02, .02, .02, .02, .02, .02), 2), sh.through('x'), sh.soft_edge(-XB + .003, XB - .003, .012, seg=1), 'bar', dens=1.1, longest=.7)
    P = [Q(1312, 231), Q(1312, 273), Q(1190, 269), Q(965, 261), Q(938, 248), Q(925, 229)]; sh.prism(s, sh.rounded(P, (0, 0, .01, .02, .03, 0), 2), sh.through('x'), sh.soft_edge(-.062, .062, .010, seg=1), 'lowbar', dens=.9, longest=.7)
    # sheet panels lying on the flanks, cut off slanting at their ends; below, the slide with its slanting end
    for q in (1, -1):
        P = QS((1010, 197), (1255, 203), (1272, 234), (1010, 233)); sh.prism(s, sh.rounded(P, .008, 2), side(q), [(0, XB - .006), (0, XB + .003), (.004, XB + .007)], 'panel', caps=(False, True), dens=1.1)
        P = QS((1170, 266.5), (1192, 245), (1305, 247), (1305, 268)); sh.prism(s, sh.rounded(P, .006, 2), side(q), [(0, .050), (0, .071), (.004, .075)], 'bar', caps=(False, True), dens=.9)
    wraps(s); butt(s); return s
def subdivide(L, far):
    """More points on long straight stretches, so that a plate can be bent."""
    out = []; K = len(L)
    for i in range(K): a, b = L[i], L[(i + 1) % K]; n = max(1, int(np.linalg.norm(b - a) / far)); out += [a + (b - a) * j / n for j in range(n)]
    return np.array(out)
def wraps(s):
    """Two windings of cloth tape about both bars, not quite straight, their last turn lifting."""
    for i, (pa, pb, tilt, seed) in enumerate(((985, 1030, .012, 1), (1034, 1081, -.010, 5))):
        G = []; e = [(0, -.013), (.02, .006), (.34, .0070), (.38, .0120), (.97, .0105), (1, -.013)]
        for t, h in e:
            y = Q(pb + (pa - pb) * t, 0)[0]; zt, zl = Q(0, 190)[1], Q(0, 266 + (1 if i else -2))[1]; L = sh.rounded([(-.066, zl), (.066, zl), (.075, zl + .055), (XB + .004, zl + .110), (XB + .004, zt), (-XB - .004, zt), (-XB - .004, zl + .110), (-.075, zl + .055)], (.018, .018, .0, .0, .016, .016, .0, .0), 3); n = sh.inward_normals(L)
            G.append([(x, y + tilt * (z - .25) * 4 + .003 * math.sin(9 * z + 14 * x + seed), z) for x, z in L - n * h])
        I = sh.grid(s, G, 'tape', dens=1.15)
    # the end of the first strip hangs off
    y = Q(1028, 0)[0]
    for q in (1,): f = lambda a, b, h: np.array([-(XB + .012 + h + .010 * sh.smooth(-b, .0, .08)), a, b + .23]); sh.prism(s, sh.rounded([(y - .008, -.060), (y + .050, -.052), (y + .056, .010), (y - .006, .010)], .004, 2), f, [(0, 0), (.001, .004)], 'tape', dens=1.0)
def butt(s):
    P = QS((1347, 162), (1337, 160), (1327, 164), (1308, 175), (1296, 187), (1288, 197), (1288, 262), (1279, 273), (1315, 370), (1324, 377), (1343, 372), (1349, 340), (1351, 230), (1351, 180)); m = s.mark(); W = .0980
    H = sh.Hole(sh.circle(.0255, 10) + Q(1322, 228), .004, dens=.5); sh.prism(s, sh.rounded(P, (.02, .02, .03, .03, .02, .02, .01, .02, .03, .03, 0, 0, 0, 0), 2), sh.through('x'), sh.soft_edge(-W, W, .012, seg=1), 'butt', [H], dens=1.0, longest=.6)
    # its lower front is cut away on both sides down to a dark rib in the middle, as one sees it in the owner's picture
    f = QS((1270, 283), (1318, 285), (1330, 300), (1332, 352), (1324, 366), (1300, 366)); sh.carve(s, tool(*[(lambda t, x0=x0, x1=x1: sh.prism(t, sh.rounded(f, (0, .02, .02, .02, .02, 0), 2), sh.through('x'), [(0, x0), (0, x1)], 'hollow', dens=.7)) for x0, x1 in ((-W - .030, -.020), (.020, W + .030))]), m)
    # the rubber pad over the whole back, curved like a shoulder, ribbed
    R = QS((1347, 159.5), (1337, 158.5), (1341, 170), (1343.5, 230), (1341, 330), (1335, 376), (1345, 374), (1352, 366), (1356, 300), (1358.5, 230), (1359.5, 185), (1356, 166)); sh.prism(s, sh.rounded(R, (0, 0, 0, 0, 0, 0, .02, .03, 0, 0, .06, .03), 2), sh.through('x'), sh.soft_edge(-W - .004, W + .004, .012, seg=1), 'pad', dens=1.15, longest=.8)

# ── sight, drum, trigger ─────────────────────────────────────────────────────
def sight():
    o = sh.Obj('Sight', at=(0, .80, .664)); z0 = .664
    sh.prism(o, sh.rect(Q(520, 0)[0] - Q(735, 0)[0], .044, .006, 2, ((Q(520, 0)[0] + Q(735, 0)[0]) / 2, z0 + .024)), sh.through('x'), sh.soft_edge(-.048, .048, .006, seg=1), 'rail', dens=1.1, longest=.5)
    F = QS((582, 97), (512, 97), (512, 60), (519, 48), (569, 48), (582, 72)); m = o.mark(); sh.prism(o, sh.rounded(F, (0, 0, .012, .02, .03, .02), 2), sh.through('x'), sh.soft_edge(-.074, .074, .009, seg=1), 'sight', dens=1.25)
    sh.carve(o, tool(lambda t: sh.prism(t, sh.rounded([(-.047, .95), (-.047, .702), (.047, .702), (.047, .95)], (0, .014, .014, 0), 2), sh.through('y'), [(0, .8), (0, 1.4)], 'sightin', dens=.9)), m)
    y = Q(533, 0)[0]; sh.prism(o, sh.rounded([(y - .030, .698), (y - .013, AIM), (y + .013, AIM), (y + .050, .698)], (0, .004, .004, 0), 2), sh.through('x'), sh.soft_edge(-.0085, .0085, .0025, seg=1), 'post', dens=1.3)
    B = QS((742, 94), (650, 94), (651, 71), (660, 66), (688, 64), (702, 50), (716, 45), (728, 49), (739, 64), (742, 78)); m = o.mark(); sh.prism(o, sh.rounded(B, (0, 0, .012, 0, .03, 0, .02, .02, 0, 0), 2), sh.through('x'), sh.soft_edge(-.088, .088, .012, seg=1), 'sight', dens=1.25)
    sh.carve(o, tool(lambda t: sh.turned(t, [(.30, .0560), (.90, .0560)], 'sightin', (0, 0, AIM), FRONT, 22, dens=.8)), m)
    # the knob that sets it on the right, its axle on the left
    c = Q(697, 77); sh.turned(o, [(-.004, .0300), (.018, .0300), (.022, .0265)], 'knob', (.088, *c), RIGHT, 12, dens=1.1, caps=(False, True)); sh.screw(o, (-.088, *c), LEFT, .0200, 45, 'slot', .005, seg=8)
    for s in (1, -1): dot(o, (s * .074, *Q(552, 86)), (s, 0, 0), .0155, .004)
    for y in (Q(618, 0)[0],): dot(o, (0, y, z0 + .0460), UP, .0190, .004)
    return o

N = 36
RC, CR = RD - .1130, .0645                              # the ring of chambers
def drum():
    """Pressed steel, sand colored, the same twelve times over. Behind it one looks at the feet of the twelve shells."""
    g = sh.Obj('Mag', at=(0, (D0 + D1) / 2, AX), slides=DOWN, far=.72); at = (0, 0, AX); c = .022
    sh.turned(g, [(D0, RD - .042), (D0 + .001, RD - c), (D0 + .008, RD - .007), (D0 + c, RD), (D1 - c, RD), (D1 - .008, RD - .007), (D1 - .001, RD - c), (D1, RD - .042)], 'drum', at, FRONT, N, turn=5, split=6, caps=(False, False), dens=1.0)
    back(g); front(g); return g
def ring(y): return lambda r, h=0.0, n=N: [(r * math.cos(2 * math.pi * j / n - math.pi / 2 + (n == N) * math.radians(5)), y + h, AX + r * math.sin(2 * math.pi * j / n - math.pi / 2 + (n == N) * math.radians(5))) for j in range(n)]
def back(g):
    y, s = D0, -1; f = lambda r, a, h=0.0: (r * math.cos(a), y + s * h, AX + r * math.sin(a)); T, U, W = sh.Twins(), sh.Twins(), sh.Twins(); R0, R1 = RD - .042, .200; K = N // 12; m = 10; d = math.radians(15)
    for i in range(12):
        c = math.radians(90 + 30 * i); C = np.array(f(RC, c)); u, v = np.array([-math.sin(c), 0, math.cos(c)]), np.array([math.cos(c), 0, math.sin(c)]); P = lambda a, b, h=0.0: C + u * a + v * b + np.array([0, s * h, 0]); L = sh.circle(CR, m)
        out = [f(R0, c - d + 2 * d * j / K) for j in range(K + 1)] + [f(R1, c + d - 2 * d * j / 2) for j in range(3)]
        with T: I = g.add(out); J = g.add([P(*q) for q in L]); sh.face_with_holes(g, list(I), [list(J)], 'drumface', np.array([0, s, 0]), (u, v), 1.05)
        q = [[P(*p) for p in L], [P(p[0] * .925, p[1] * .925, -.0155) for p in L]]
        with U: sh.grid(g, q, 'chamber', idx=np.stack([J, g.add(q[1])]), inward=True, dens=.5)
        with W: sh.turned(g, [(-.0160, .0645), (-.0070, .0565)], 'brass', C, (0, s, 0), m, caps=(False, True), dens=1.3, up=v)
    q = ring(y); a = lambda r, h: q(r, s * h, 24); sh.grid(g, [a(R1, 0), a(R1 - .012, .005), a(R1 - .036, -.012)], 'drumhub', out=(0, s, 0), plane=((1, 0, 0), (0, 0, 1))); sh.cap(g, g.add(a(R1 - .036, -.012)), 'drumhub', (0, s, 0))
def front(g):
    """The lid in front: one pressed sheet, a raised ring, twelve long windows between it and the rim, a dished middle for the axle."""
    y = D1; q = ring(y); a = lambda r, h: q(r, h); G = [a(RD - .042, 0), a(.300, -.005), a(.286, .001), a(.215, .001), a(.200, -.010), a(.095, -.010)]; sh.grid(g, G, 'lid', out=FRONT, plane=((-1, 0, 0), (0, 0, 1)), dens=1.0); sh.cap(g, g.add(G[-1]), 'lid', FRONT, .5)

def trigger():
    o = sh.Obj('Trigger', at=(0, *Q(786, 214)), turns=RIGHT, degrees=-8); p = QS((784, 208), (786, 226), (784, 244), (777, 259), (767, 270)); k = 6; s = np.linspace(0, 1, k)
    sh.sweep(o, sh.spline(p, k), np.interp(s, [0, .5, 1], [.026, .028, .024]), np.interp(s, [0, .3, .8, 1], [.026, .022, .013, .009]), .006, 'trigger', dens=1.2, crown=.003); return o

def shape(folder=HERE):
    G = sh.begin(folder, NAME, CLASS); body(); barrel(); muzzle(); guard(); grip(); stock(); sight(); drum(); trigger(); return G
POINTS = dict(Grip=(0, 0, 0), Muzzle=(0, MUZ + .01, BORE), Sight=(0, Q(742, 0)[0], AIM), Support=(0, 1.96, .07))
MORE = {}
EXTRA = {'Mag': {'spins': {'at': [0, (D0 + D1) / 2, AX], 'about': [0, 1, 0], 'degrees': 30}, 'handle': [-.16, (D0 + D1) / 2, AX - RD - .16]}}
