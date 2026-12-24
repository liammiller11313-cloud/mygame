"""gun.py: the shape of the TacticalShotty, the owner's black pump gun with its real parts on it. A prop for a video game: the outside, and what a port or a moved piece lets one see.

Studs, 5.8 for the whole length. Muzzle +Y, top +Z, right side +X, (0, 0, 0) = the middle of the closed hand on the half grip.
All places are written as they were measured in the owner's picture (ref/TacticalShotty_color_side.png, stock to the left): Y(u) along, Z(v) up.
Body (receiver, its rail, trigger plate and guard, magazine tube, clamps) · Barrel (with its rib) · Stock · Pump · Bolt with the orange shell that is seen in the port · Trigger · Shell · SightRear · SightFront."""
import sys, os, math
HERE = os.path.dirname(os.path.abspath(__file__))
import numpy as np, shape as sh, belt, far, shot
from belt import UP, DOWN, BACK, FRONT, RIGHT, LEFT, side, above, below, tool, cut, loft, slab, rail
from far import pillow
A = lambda *q: np.asarray(q, float)
NAME, CLASS = 'TacticalShotty', 'Shotgun'
K, U0, V0 = .004048, 412., 256.
Y = lambda u: (np.asarray(u, float) - U0) * K if np.ndim(u) else (u - U0) * K
Z = lambda v: (V0 - np.asarray(v, float)) * K if np.ndim(v) else (V0 - v) * K
P = lambda *q: [(Y(u), Z(v)) for u, v in q]
# ── the numbers everything hangs on ──────────────────────────────────────────
W, LOW, TOP = .0915, Z(161.5), Z(76)                # the receiver
FACE = Y(775)                                       # its front end
BORE, TUBE, RT = Z(99.2), Z(147), .0635             # barrel and magazine tube
MUZ, END = Y(1449), Y(1466)
AIM = Z(64.0)
PORT = (654, 753, 83.0, 116.0)                      # the ejection port on the right (measured like all)
LOAD = (Y(664), Y(764), .0560)                      # the loading port below
GAP, RUN = .360, .376                               # how far the pump goes, how far the bolt
PIN = ((517.5, 145), (602.5, 145.5))

# ── the receiver ─────────────────────────────────────────────────────────────
def half(t, grow=0.0):
    q = [(.074, 161.5), (.0860, 159.8), (.0915, 155.5), (.0915, t + 17), (.0880, t + 9.0), (.0760, t + 3.4), (.0560, t + .7), (.0300, t)]
    return [(x + grow, Z(v) + (grow if v < 100 else -grow if v > 160 else 0)) for x, v in q]
def receiver(b):
    m = b.mark(); G = []
    def ring(ut, ub, t, grow=0.0):
        h = half(t, grow); L = [(-x, z) for x, z in h[::-1]] + h; z0, z1 = Z(161.5), Z(t); return [(x, Y(ub) + (Y(ut) - Y(ub)) * np.clip((z - z0) / (z1 - z0), 0, 1), z) for x, z in L]
    G = [ring(487.5, 512, 95.8, -.004), ring(490, 514, 94.8), ring(506, 525, 88.4), ring(524, 537, 82.6), ring(544, 551, 78.7), ring(566, 568, 76.6), ring(592, 592, 76), ring(767, 767, 76), ring(768, 768, 76, -.0035), ring(770, 770, 76, -.0035), ring(771, 771, 76), ring(774, 774, 76), ring(775, 775, 76, -.004)]
    n = len(G[0]); I = sh.grid(b, G, 'receiver', parts=[(0, n, 1.2)]); sh.cap(b, I[0], 'receiver', BACK, .4); sh.cap(b, I[-1], 'receiver', FRONT, .9)
    cu = lambda *q: cut(b, m, *q); u0, u1, v0, v1 = PORT
    cu(lambda t: sh.prism(t, sh.rounded([(-.079, Z(156.5)), (.079, Z(156.5)), (.079, Z(93)), (.055, Z(80.5)), (-.055, Z(80.5)), (-.079, Z(93))], .02, 2), sh.through('y'), [(0, Y(566)), (0, Y(769.5))], 'inside', dens=.3))
    cu(lambda t: sh.prism(t, sh.rounded([(-.076, Z(122.5)), (.076, Z(122.5)), (.076, Z(95)), (.055, Z(86.6)), (-.055, Z(86.2)), (-.076, Z(95))], .01, 2), sh.through('y'), [(0, Y(521)), (0, Y(570))], 'inside', dens=.3))
    cu(lambda t: sh.prism(t, sh.rounded(P((u0, v1), (u1, v1), (u1, v0), (u0, v0)), (.052, .016, .016, .052), 4), sh.through('x'), [(0, .036), (0, W - .005), (-.0055, W + .0015), (-.0055, W + .02)], 'cutedge', dens=.8))
    cu(lambda t: sh.prism(t, sh.rounded([(-LOAD[2], LOAD[0]), (LOAD[2], LOAD[0]), (LOAD[2], LOAD[1]), (-LOAD[2], LOAD[1])], .022, 4), sh.through('z'), [(-.006, LOW - .012), (-.006, LOW - .0015), (0, LOW + .005), (0, LOW + .10)], 'cutedge', dens=.6))
    cu(lambda t: sh.turned(t, [(Y(760), .0720), (Y(782), .0720)], 'inside', (0, 0, BORE), FRONT, 16, dens=.3))
    def bars(t):
        for s in (1, -1): sh.box(t, (s * .0690, Y(760), Z(142.5)), (s * .0800, Y(782), Z(127.5)), 'inside', .001, 'y', seg=1, dens=.3)
    cu(bars)
    for s in (1, -1):                                                                        # the two big dark pins that hold the trigger's plate
        for u, v in PIN: sh.turned(b, [(-.002, .0325), (.0035, .0325), (.0065, .0290)], 'pin', (s * W, Y(u), Z(v)), (s, 0, 0), 14, caps=(False, True), dens=1.2)

def top_rail(b):
    """A low rail screwed to the receiver's back, for the ring sight."""
    y0, y1 = Y(527), Y(640); rail(b, lambda a, x, h: A(x, y0 + a, Z(77.6) + h), y1 - y0, w=.100, h=.0300, pitch=.0580, slot=.0270, deep=.0140, foot=.043, pid='rail', dens=1.05)
def guard_and_plate(b):
    L = P((506, 159.5), (651, 159.5), (653, 162.5), (643, 165.5), (626, 168.5), (611, 178.0), (600, 188.0), (589, 195.5), (571, 199.6), (551, 199.0), (538, 194.5), (528, 183.5), (518, 171.5), (506, 163.5)); H = P((538, 167.4), (582, 167.4), (591.5, 171), (594.5, 179), (590.5, 188), (578, 194.2), (556, 195.0), (542, 190.6), (535, 181), (533.8, 172))
    sh.prism(b, sh.rounded(L, (0, 0, .004, .02, .03, .03, .03, .04, .04, .03, .03, .03, .03, .01), 2), sh.through('x'), sh.soft_edge(-.0300, .0300, .0060, seg=1), 'tguard', [sh.Hole(sh.rounded(H, .030, 2)[::-1], .0045, None, 'tguard', dens=.7)], 1.0)
    sh.prism(b, sh.rounded(P((509, 160), (650, 160), (650, 163.8), (509, 164.2)), (0, 0, .008, .008), 2), sh.through('x'), sh.soft_edge(-.0640, .0640, .005, seg=1), 'tguard', dens=.8)
    # the safety behind the trigger: a button across, a red ring on the left
    c = (0, Y(526.5), Z(171.8)); r = .0165; sh.turned(b, [(-.0450, r - .003), (-.0425, r)], 'button', c, RIGHT, 10, caps=(True, False), dens=1.4); sh.turned(b, [(-.0425, r), (-.0280, r)], 'redring', c, RIGHT, 10, caps=(False, False), dens=1.4); sh.turned(b, [(.027, r), (.0345, r), (.0370, r - .003)], 'button', c, RIGHT, 10, caps=(False, True), dens=1.4)
    # the lever before the guard that unlocks the pump
    sh.prism(b, sh.rounded(P((645, 172.5), (656, 169.5), (657.5, 160), (646, 160)), .008, 2), sh.through('x'), sh.soft_edge(.0300, .0560, .004, seg=1), 'lever', dens=1.0)

def band(b, u0, u1, r, pid, seg=20, dens=.95, e=1.1): sh.turned(b, [(Y(u0), RT), (Y(u0), r - .003), (Y(u0 + e), r), (Y(u1 - e), r), (Y(u1), r - .003), (Y(u1), RT)], pid, (0, 0, TUBE), FRONT, seg, caps=(False, False), dens=dens)
def tube(b):
    """The magazine tube, a little longer than the barrel; the big nut that joins its two halves; a black band and the steel clamp round both tubes."""
    c = (0, 0, TUBE); sh.turned(b, [(-Y(872), RT), (-Y(766.5), RT), (-Y(766), RT - .001)], 'tube', c, BACK, 24, bore=[(-Y(766), .0610), (-Y(890), .0605)], mouth_pid='inside', caps=(False, True), dens=.8, cap_dens=.3)
    sh.turned(b, [(Y(872), RT), (Y(1050), RT)], 'tube', c, FRONT, 14, caps=(False, False), dens=.2); sh.turned(b, [(Y(1050), RT), (Y(1454), RT)], 'tube', c, FRONT, 24, caps=(False, False), dens=.95)
    sh.turned(b, [(Y(1453.5), .0600), (Y(1453.8), .0640), (Y(1461.5), .0640), (Y(1465), .0600), (Y(1466), .0530)], 'cap', c, FRONT, 24, bore=[(Y(1464), .0300)], bore_pid='slot', caps=(False, True), dens=1.1, bore_dens=.8)
    sh.turned(b, [(Y(1136.5), .0600), (Y(1136.5), .0850), (Y(1138), .0890), (Y(1149), .0890), (Y(1150), .0850), (Y(1177), .0850), (Y(1181), .0780), (Y(1181.2), .0600)], 'nut', c, FRONT, 22, caps=(False, False), dens=1.0)
    band(b, 1322, 1357, .0815, 'clamp'); sh.prism(b, sh.rounded(P((1326, 140), (1353, 140), (1353, 154), (1326, 154)), .010, 2), side(1), [(0, .055), (0, .0870), (.003, .0900)], 'clamp', dens=.9, caps=(False, True)); sh.screw(b, (.0900, Y(1339.5), Z(147)), RIGHT, .0190, 20, 'hex', .0060, deep=.0050, seg=10, pid='padscrew')
    # the steel clamp: two halves drawn together by two screws on each side
    L = shot.two_rings(.0735, BORE, .0800, TUBE, .0500, 12, 16); L[:, 1] -= np.where(L[:, 1] < TUBE, .020 * np.clip(1.25 * (1 - (L[:, 0] / .068) ** 2), 0, 1), 0); sh.prism(b, L, sh.through('y'), sh.soft_edge(Y(1370), Y(1400), .006, seg=1), 'steelclamp', dens=1.0)
    for z in (Z(98.5), Z(144.5)):
        for s in (1, -1): sh.turned(b, [(.048, .0200), (.0850, .0200), (.0880, .0170)], 'screw', (0, Y(1385), z), (s, 0, 0), 9, caps=(False, True), dens=1.1)
def body():
    b = sh.Obj('Body'); receiver(b); top_rail(b); guard_and_plate(b); shot.lifter(b, LOAD[0] + .006, LOAD[1] - .012, .0460, LOW + .013); tube(b); return b

# ── the barrel ───────────────────────────────────────────────────────────────
POSTS = (831, 952, 1073, 1194, 1315)
def barrel():
    r = sh.Obj('Barrel', at=(0, FACE, BORE)); rad = lambda u: float(np.interp(u, [754, 780, 900, 1200, 1445], [.0700, .0700, .0655, .0615, .0605])); rows = [(Y(u), rad(u)) for u in (754, 776, 900, 1060, 1230, 1400, 1446)] + [(Y(1448), .0590), (MUZ, .0565)]
    shot.barrel(r, rows, BORE, .0480, .0530, 26, 'barrel', ((0, 2, .8), (2, 4, 1.0), (4, 5, 1.0), (5, 8, 1.0)))
    # the ventilated rib: a strip on five posts
    e, z0, z1 = .0290, Z(79.0), Z(76.0); S_ = [(-e, z0), (e, z0), (e, z1 - .0025), (e - .0025, z1), (-e + .0025, z1), (-e, z1 - .0025)]; ys = [FACE + .001, Y(990), Y(1372), Y(1373)]
    I = sh.grid(r, [[(x, y, z) for x, z in S_] for y in ys], 'rib', parts=[(0, 6, 1.0, 0, 1), (0, 6, 1.0, 1, 3)]); sh.cap(r, I[0], 'rib', BACK, .5); sh.cap(r, I[-1], 'rib', FRONT, .8); T = sh.Twins()
    for u in POSTS:
        with T:
            y, zt = Y(u), BORE + .0585; L = [(y - .072, zt), (y + .072, zt), (y + .058, zt + .013), (y + .055, z0 + .002), (y - .055, z0 + .002), (y - .058, zt + .013)]; h = .0165; J = sh.grid(r, [[(x, a, z) for a, z in L] for x in (-h, h)], 'post', parts=[(1, 3, .6), (4, 6, .6)]); [sh.cap(r, J[k], 'post', d, .6) for k, d in ((0, LEFT), (1, RIGHT))]
    return r

# ── the stock ────────────────────────────────────────────────────────────────
STOCK = P((490.5, 96.6), (472, 101.6), (450, 113.8), (428, 128.0), (414, 136.4), (402, 139.0), (388, 137.8), (374, 133.0), (362, 126.4), (350, 123.2), (335, 123.4), (300, 126.4), (250, 131.0), (200, 135.8), (150, 140.4), (100, 145.0), (60, 148.9), (54, 150.6), (54.5, 175), (63, 230), (72, 285), (79.5, 309.0), (84, 309.6), (110, 300.2), (160, 280.4), (200, 263.6), (250, 243.0), (300, 222.4), (335, 208.0), (349, 205.6), (359, 212.5), (369, 220.4), (384, 224.6), (405, 226.6), (420, 227.4), (427, 225.0), (429, 216), (433.5, 200), (443, 185.5), (456, 174.6), (471, 167.8), (490, 164.0), (506, 163.0), (516, 161.8))
SOFT = [.046, .055, .055, .055, .055, .054, .052, .050, .048, .046, .044, .042, .040, .038, .036, .032, .020, .010, .010, .010, .010, .010, .018, .030, .034, .038, .040, .042, .046, .050, .054, .056, .056, .052, .040, .030, .036, .050, .058, .060, .060, .056, .030, .010]
def wide(y, z):
    """Half the stock's width: thin behind the comb, wider toward the shoulder, full where the hand holds it."""
    u, v = np.asarray(y) / K + U0, V0 - np.asarray(z) / K; s = np.interp(u, [36, 60, 150, 260, 340, 385, 425, 465, 492, 520], [.0970, .0970, .0910, .0850, .0800, .0740, .0750, .0830, .0890, .0890]); return s - .010 * sh.smooth(-v, -165, -125) * sh.smooth(u, 60, 200) * (1 - sh.smooth(u, 360, 400))
def stock():
    s = sh.Obj('Stock', at=(0, Y(500), Z(128))); L = np.array(STOCK); sh.shading('stock', far.pillow_skin(L, wide, SOFT)); pillow(s, L, wide, SOFT, 'stock', .170, 2, extra=[tuple(q) for q in P((425, 160), (405, 180), (440, 150), (380, 175))], split=(Y(215), Y(372)), dens=1.12, longest=1.05)
    # the rubber pad on its end, a dark line between them
    Q = P((52.2, 150.8), (46, 152.2), (39.2, 157.5), (36.2, 166), (36.0, 178), (39.0, 200), (45.5, 238), (53.5, 281), (59.0, 303), (64.5, 311), (72, 312.8), (78, 309.8), (70.0, 285), (61, 230), (52.4, 175)); soft = [.008, .026, .032, .032, .030, .030, .030, .030, .030, .030, .024, .008, .006, .006, .006]
    pillow(s, np.array(Q), lambda y, z: wide(y, z) + .0025, soft, 'pad', .120, 2, dens=1.0, longest=1.1)
    sh.prism(s, np.array(P((56, 153), (50.5, 153.4), (51.5, 175), (59.5, 230), (68, 285), (75.5, 308), (81, 307), (73, 285), (64.5, 230), (56, 175))), sh.through('x'), [(0, -.0850), (0, .0850)], 'spacer', dens=.5)
    # the pale screw high up at the butt's end, on both sides; two in the pad's back
    for q in (1, -1): c = (q * (float(wide(Y(66), Z(166))) - .0010), Y(66), Z(166)); sh.turned(s, [(-.004, .0230), (.0050, .0230), (.0075, .0190)], 'palescrew', c, (q, 0, 0), 12, caps=(False, True), dens=1.3)
    for u, v in ((38.6, 195), (52.0, 272)): sh.screw(s, (0, Y(u) + (.0012 if v < 250 else .003), Z(v)), (0, -.985, -.17), .0170, 25, 'star', .0045, deep=.004, seg=9, pid='padscrew')
    return s

# ── the pump ─────────────────────────────────────────────────────────────────
P0, P1 = 817., 1102.
RIB0, RIBP, RIBN, RIBW, RIBH = 838., 18.8, 14, .0205, .0112             # the ribs of the fore-end: the first, how far apart, how many, half as wide, how high
OUT = [(0, 168.0), (.0560, 168.0), (.0850, 165.6), (.1030, 159.5), (.1115, 150.5), (.1135, 132), (.1125, 117), (.1080, 108.0), (.1010, 104.3)]
INN = [(.0955, 105.0), (.0950, 156.0), (.0860, 163.2), (.0300, 163.6)]
def pump():
    """The fore-end: hard black plastic, hollow behind, so that it can slide over the receiver's front; ribs across it for the hand; a steel plate at its front that holds it on its sleeve; two bars that work the bolt."""
    o = sh.Obj('Pump', at=(0, Y(P0), TUBE), slides=BACK, far=GAP); L = np.array([(x, Z(v)) for x, v in OUT]); n = np.gradient(L, axis=0); n = np.stack([n[:, 1], -n[:, 0]], 1); n /= np.linalg.norm(n, axis=1)[:, None]; n[0] = (0, -1); IN = np.array([(x, Z(v)) for x, v in INN])
    def ring(u, inset): O = L - n * inset; O[0, 0] = 0; h = np.r_[O, IN, [[0, Z(163.6)]]]; return [(x, Y(u), z) for x, z in h] + [(-x, Y(u), z) for x, z in h[-2:0:-1]]
    G = [ring(P0, .0100), ring(P0 + 2, .0030), ring(P0 + 6, 0), ring(P1 - 6, 0), ring(P1 - 1.5, .0030), ring(P1, .0085)]; N = len(G[0]); a = len(OUT)
    I = sh.grid(o, G, 'pump', parts=[(0, a - 1, 1.2), (a - 1, N - a + 1, .4), (N - a + 1, N, 1.2)])
    for i, w in ((0, BACK), (-1, FRONT)): sh.face_with_holes(o, [int(k) for k in I[i]], [], 'pumpend', A(*w), (A(1, 0, 0), A(0, 0, 1)), .8)
    # ribs across both flanks and round below
    f0 = np.array([(.1130, Z(122.5)), (.1128, Z(141)), (.1040, Z(158.8)), (.0850, Z(165.6))]); fn = np.gradient(f0, axis=0); fn = np.stack([-fn[:, 1], fn[:, 0]], 1); fn /= np.linalg.norm(fn, axis=1)[:, None]; fn *= np.sign((fn * (f0 - A(0, Z(136)))).sum(1))[:, None]
    def place(y, t, h): i = min(int(t * 3), 2); w = t * 3 - i; q = f0[i] * (1 - w) + f0[i + 1] * w; v = fn[i] * (1 - w) + fn[i + 1] * w; q = q + v / np.linalg.norm(v) * (h if h > 0 else -.0040); return A(q[0], y, q[1])
    def rib(a):
        ts = (0, .07, 1 / 3, 2 / 3, 1); up = (0, 1, 1, 1, 0); G = [[place(a + d * RIBW, t, RIBH * u if k else -.001) for t, u in zip(ts, up)] for d, k in ((-1, 0), (-.70, 1), (.70, 1), (1, 0))]; sh.grid(o, G, 'pumprib', closed=False, out=place(a, .5, 1) - place(a, .5, 0), dens=1.0)
    m = o.mark(); T = sh.Twins()
    for i in range(RIBN):
        with T: rib(Y(RIB0 + RIBP * i))
    sh.mirror(o, m, share=True)
    # the blue mark and the small black block over it, high on both sides
    for s in (1, -1):
        sh.prism(o, sh.rounded(P((867.5, 118.5), (918, 118.5), (918, 106.2), (867.5, 106.2)), .008, 2), lambda a_, b_, h, s=s: A(s * (float(np.interp(b_, [Z(117), Z(108)], [.1125, .1080])) + h), a_, b_), [(0, -.002), (0, .0025), (.0015, .0036)], 'blue', dens=1.4, caps=(False, True))
        sh.prism(o, sh.rounded(P((848, 107), (897, 107), (895, 98.2), (889, 96.6), (862, 97.2), (853, 100.5)), (0, 0, .006, .01, .02, .02), 2), side(s), sh.soft_edge(.0950, .1075, .0035, seg=1), 'block', dens=1.0)
    # inside: the plate that closes the hollow, the sleeve on the tube
    sh.prism(o, [(-.0945, Z(162.8)), (.0945, Z(162.8)), (.0945, Z(119)), (-.0945, Z(119))], sh.through('y'), [(0, Y(872)), (0, Y(880))], 'pumpend', dens=.5); sh.turned(o, [(Y(864), .0655), (Y(864), .0745), (Y(866), .0760), (Y(874), .0760)], 'sleeve', (0, 0, TUBE), FRONT, 14, caps=(False, False), dens=.8)
    # the steel plate in front, cut out for the barrel, with its screws
    t = np.linspace(-20, -160, 9); arc = [(.0715 * math.cos(math.radians(q)), BORE + .0715 * math.sin(math.radians(q))) for q in t]; F = sh.rounded([(-.050, Z(166.4)), (.050, Z(166.4)), (.0930, Z(155)), (.0960, Z(135)), (.0940, Z(107))], (.02, .02, .03, .03, .006), 3); F = np.r_[F, arc, sh.rounded([(-.0940, Z(107)), (-.0960, Z(135)), (-.0930, Z(155)), (-.050, Z(166.4)), (.05, Z(166.4))], (.006, .03, .03, .02, .02), 3)[:-6]]
    sh.prism(o, F, sh.through('y'), [(0, Y(1101)), (0, Y(1131)), (.005, Y(1133))], 'steelplate', dens=1.0)
    for s in (1, -1): sh.turned(o, [(-.004, .0200), (.0045, .0200), (.0070, .0165)], 'screw', (s * .0955, Y(1116), Z(143)), (s, 0, 0), 10, caps=(False, True), dens=1.1)
    m = o.mark(); sh.prism(o, sh.rounded(P((692, 141), (875, 141), (875, 129), (712, 129), (704, 133), (692, 133)), 0, 2), sh.through('x'), [(0, .0685), (0, .0755), (.0015, .0770)], 'bar', dens=.7); sh.mirror(o, m); return o

# ── sights ───────────────────────────────────────────────────────────────────
def sight_rear():
    """The ghost ring: a block clamped to the rail, two ears with a hole in each, between them the ring one looks through."""
    s = sh.Obj('SightRear', at=(0, Y(560), Z(72))); f = P((534, 77.8), (596, 77.8), (595.5, 71.4), (537, 71.4)); sh.prism(s, sh.rounded(f, (0, 0, .006, .006), 2), sh.through('x'), sh.soft_edge(-.0560, .0560, .004, seg=1), 'sightbase', dens=1.2)
    L = sh.rounded(P((532.5, 79.0), (597, 79.0), (596.5, 70.5), (592, 61.5), (579, 56.0), (560, 52.4), (548, 53.6), (538.5, 58.5), (534, 67.5)), (.004, .004, .02, .03, .04, .04, .03, .02, .02), 2); H = sh.stadium((Y(542.5), Z(67.2)), (Y(543.5), Z(62.8)), .0165, 4)
    m = s.mark(); sh.prism(s, L, side(1), [(0, .0500), (0, .0620), (.0020, .0655), (.0055, .0675)], 'ear', [sh.Hole(H, 0, None, 'ear', dens=.7)], 1.3); sh.mirror(s, m)
    n = 21; a = np.arange(n) * 2 * np.pi / n - np.pi / 2; ring = lambda r, u: [(r * math.cos(t), Y(u), AIM + r * math.sin(t)) for t in a]; q = [ring(.0375, 566), ring(.0375, 556), ring(.0460, 556), ring(.0480, 557.2), ring(.0480, 564.8), ring(.0460, 566), ring(.0375, 566)]
    G = np.array(q); I = s.add(G[:-1].reshape(-1, 3)).reshape(6, n); I = np.r_[I, I[:1]]
    for i, j, p in ((0, 1, 'ringin'), (1, 6, 'ring')):
        k = sh.island(1.4); Lr = np.r_[0, np.cumsum(np.linalg.norm(np.diff(G[i:j + 1], axis=0), axis=2).mean(1))]
        for r in range(i, j):
            for c in range(n):
                d = (c + 1) % n; ix = [I[r, c], I[r, d], I[r + 1, d], I[r + 1, c]]; uv = [(c * .0125, Lr[r - i]), ((c + 1) * .0125, Lr[r - i]), ((c + 1) * .0125, Lr[r + 1 - i]), (c * .0125, Lr[r + 1 - i])]; pts = np.array([s.v[int(w)] for w in ix]); mid = pts.mean(0); t = math.atan2(mid[2] - AIM, mid[0]); core = A(.0428 * math.cos(t), Y(561), AIM + .0428 * math.sin(t))
                if sh.normal_of(pts) @ (mid - core) < 0: ix.reverse(); uv.reverse()
                s.face(ix, uv, k, p)
    sh.turned(s, [(0, .0190), (.0110, .0190), (.0135, .0160)], 'knob', (.0665, Y(570), Z(70.5)), RIGHT, 12, caps=(False, True), dens=1.2); sh.screw(s, (-.0670, Y(570), Z(70.5)), LEFT, .0155, 30, 'slot', .0045, .0024, .0026, 10)
    sh.screw(s, (0, Y(546), Z(71.4) - .0005), UP, .0150, 40, 'hex', .0045, deep=.0050, seg=10); return s
def sight_front():
    """A long foot on the rib's end, the post, an ear on each side."""
    s = sh.Obj('SightFront', at=(0, Y(1420), Z(80))); L = P((1370.5, 80.6), (1400, 81.5), (1409, 85.5), (1448, 85.8), (1449.2, 80.8), (1444, 77.2), (1412, 73.8), (1398, 75.4), (1373, 76.4)); sh.prism(s, sh.rounded(L, (.003, 0, 0, .003, .008, .01, .02, .02, .004), 2), sh.through('x'), sh.soft_edge(-.0350, .0350, .0050, seg=1), 'fbase', dens=1.0)
    L = sh.rounded(P((1406, 78), (1446.5, 80), (1442.5, 71.5), (1434, 61.8), (1428, 60.2), (1419, 60.4), (1414, 64.5)), (0, 0, .02, .02, .02, .02, .02), 2); m = s.mark(); sh.prism(s, L, side(1), [(0, .0215), (0, .0325), (.0035, .0360)], 'fear', [], 1.2); sh.mirror(s, m)
    p = P((1418.5, 77), (1430, 77), (1427.2, 67), (1426, 63.6), (1422.4, 63.6), (1421.4, 67)); sh.prism(s, sh.rounded(p, (0, 0, .003, .002, .002, .003), 2), sh.through('x'), [(.0015, -.0155), (0, -.0130), (0, .0130), (.0015, .0155)], 'post_', dens=1.5); return s

# ── what moves ───────────────────────────────────────────────────────────────
SHELL_R = .0560
def bolt():
    """The bolt, and before it the orange shell that is seen in the port: it is drawn back with it."""
    y0, y1 = Y(616), Y(662.5); zs = Z(99.6); o = sh.Obj('Bolt', at=(0, y1, BORE), slides=BACK, far=RUN); m = o.mark(); L = sh.rounded([(-.066, Z(114.5)), (.066, Z(114.5)), (.0710, Z(108)), (.0710, Z(97)), (.0480, Z(87.0)), (-.0480, Z(87.0)), (-.0710, Z(97)), (-.0710, Z(108))], (.006, .006, .012, .025, .02, .02, .025, .012), 2)
    sh.prism(o, L, sh.through('y'), [(0, y0), (0, y1 - .004), (.004, y1)], 'bolt', dens=1.2)
    sh.prism(o, sh.rounded([(-.050, Z(120.0)), (.066, Z(120.0)), (.0690, Z(115.8)), (-.050, Z(115.8))], .003, 2), sh.through('y'), [(0, y0), (0, Y(748)), (.004, Y(750))], 'bolt', dens=1.2)                                       # the slide it rides on, a bright strip below the shell
    sh.prism(o, A(*P((646, 103.4), (667.5, 102.6), (670, 101.0), (670, 98.2), (667.5, 96.6), (646, 95.8))), side(1), [(0, .0560), (0, .0730), (.002, .0748)], 'extractor', dens=1.4, caps=(False, True))
    shot.shell(o, Y(663.5), zs, (744.5 - 663.5) * K, SHELL_R, 'orange', 15, x=.006, head=.050); return o
def trigger():
    o = sh.Obj('Trigger', at=(0, Y(550), Z(162)), turns=RIGHT, degrees=-7); p = P((543.5, 164), (541.7, 171.5), (542.2, 178.5), (544.6, 184.2), (548.2, 187.6)); n = 7; q = sh.spline(p, n); s = np.linspace(0, 1, n); sh.sweep(o, q, np.interp(s, [0, .5, .9, 1], [.0210, .0225, .0215, .0160]), np.interp(s, [0, .3, .8, 1], [.0155, .0125, .0090, .0055]), .0052, 'trigger', dens=1.3, crown=.0025); return o
def shell_():
    y = Y(766) + .183; o = sh.Obj('Shell', at=(0, y + .195, TUBE), slides=FRONT, far=.380); shot.shell(o, y, TUBE, .390, .0560, 'hull', 11, head=.050); return o

def shape(folder=HERE):
    G = sh.begin(folder, NAME, CLASS); body(); barrel(); stock(); pump(); sight_rear(); sight_front(); bolt(); trigger(); shell_(); return G
POINTS = dict(Grip=(0, 0, 0), Muzzle=(0, MUZ + .01, BORE), Sight=(0, Y(561), AIM), Support=(0, Y(985), Z(168) - .38))
MORE = dict(port=[0.0, round((LOAD[0] + LOAD[1]) / 2, 4), round(LOW, 4)])
PICS, FINAL_MOVES = ('hero', 'right', 'close', 'fp_hip', 'fp_aim', 'back34'), {}
ALONE = ('Bolt', 'Shell', 'Trigger', 'Barrel', 'Stock', 'Pump', 'SightRear', 'SightFront')
at = lambda x, u, v: (x, float(Y(u)), float(Z(v)))
CAMS = {'ribs': (at(.9, 880, 420), at(.07, 960, 155), 90), 'close': (at(2.1, 560, -80), at(.05, 690, 108), 62), 'hero': (at(5.6, 2130, -330), at(0, 850, 150), 60), 'right': (at(12, 750, 60), at(0, 750, 182), 72), 'left': (at(-12, 750, 60), at(0, 750, 182), 72), 'back34': (at(-5.2, -810, -330), at(0, 570, 170), 50), 'port': (at(2.3, 540, -110), at(.05, 690, 115), 60), 'action': (at(1.9, 590, 30), at(.05, 700, 105), 70), 'rear': (at(-1.6, 90, -170), at(0, 560, 100), 62), 'under': (at(1.3, 500, 440), at(0, 690, 150), 62),
        'grip': (at(-2.7, 270, 40), at(0, 430, 160), 58), 'fore': (at(2.3, 1260, -40), at(0, 960, 130), 60), 'nose': (at(1.5, 1680, -40), at(0, 1370, 110), 62), 'butt': (at(-1.9, -470, 60), at(0, 90, 200), 60), 'top': (at(-.6, 250, -300), at(0, 600, 80), 60), 'sight': (at(-.7, 380, -60), at(0, 565, 66), 70), 'front': (at(.9, 1560, -20), at(0, 1425, 75), 80), 'wayside': (at(4.5, 720, 60), at(0, 720, 120), 65), 'waybelow': (at(1.6, 620, 600), at(0, 720, 140), 65), 'inside': (at(1.0, 610, 10), at(0, 700, 110), 60), 'gap': (at(1.5, 640, 60), at(0, 800, 130), 70)}
