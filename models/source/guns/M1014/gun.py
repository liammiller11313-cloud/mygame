"""gun.py: the shape of the M1014, the owner's self-loading shotgun with its real parts on it. A prop for a video game: the outside, and what a port or a moved bolt lets one see.

Studs, 6.02 for the whole length. Muzzle +Y, top +Z, right side +X, (0, 0, 0) = the middle of the closed hand on the grip.
All places are written as they were measured in the owner's picture (ref/M1014_color_side.png, mirrored so that the muzzle is on the right): Y(u) along, Z(v) up.
Body (receiver, rail, trigger guard, magazine tube, clamps) · Barrel (gas block) · Stock (with its grip, one part, and its rubber pad) · Guard · SightRear · SightFront · Bolt with its handle · Trigger · Shell."""
import sys, os, math
HERE = os.path.dirname(os.path.abspath(__file__))
import numpy as np, shape as sh, belt, far, shot
from belt import UP, DOWN, BACK, FRONT, RIGHT, LEFT, side, above, below, tool, cut, loft, slab, rail
from far import pillow
A = lambda *q: np.asarray(q, float)
NAME, CLASS = 'M1014', 'Shotgun'
K, U0, V0 = .004375, 458., 236.
Y = lambda u: (np.asarray(u, float) - U0) * K if np.ndim(u) else (u - U0) * K
Z = lambda v: (V0 - np.asarray(v, float)) * K if np.ndim(v) else (V0 - v) * K
P = lambda *q: [(Y(u), Z(v)) for u, v in q]
# ── the numbers everything hangs on ──────────────────────────────────────────
W, LOW, TOP = .105, Z(157), Z(78)                   # the receiver
FACE = Y(766)                                       # its front end
BORE, TUBE, RT = Z(99.5), Z(140.3), .0680           # barrel and magazine tube
MUZ, END = Y(1408), Y(1412)
AIM = Z(57.5)
PORT = (621, 744, 85.5, 119.5)                      # the ejection port on the right (measured like all)
LOAD = (Y(640), Y(757), .0615)                      # the loading port below
RUN = .352                                          # how far the bolt goes
HANDLE = (Y(720), Z(103.5))

# ── the receiver ─────────────────────────────────────────────────────────────
def half(t, grow=0.0):
    """Half of the receiver's outline from below up: flat flanks, a round back. t: where its top is (v)."""
    q = [(.088, 157), (.0995, 155), (.105, 150), (.105, t + 21), (.1015, t + 13.5), (.0890, t + 7), (.0670, t + 2.6), (.0380, t + .5)]
    return [(x + grow, Z(v) + (grow if v < 100 else -grow if v > 156 else 0)) for x, v in q]
def receiver(b):
    m = b.mark(); G = []
    def ring(ut, ub, t, grow=0.0, dy=0.0):
        h = half(t, grow); L = [(-x, z) for x, z in h[::-1]] + h; z0, z1 = Z(157), Z(t); return [(x, Y(ub) + (Y(ut) - Y(ub)) * np.clip((z - z0) / (z1 - z0), 0, 1) + dy, z) for x, z in L]
    G = [ring(462.5, 484, 97.3, -.004), ring(465, 486.5, 96.6), ring(480, 499, 90.8), ring(498, 514, 85.4), ring(516, 529, 81.6), ring(534, 543, 79.2), ring(556, 558, 78), ring(757, 757, 78), ring(757.6, 757.6, 78, .0042), ring(765, 765, 78, .0042), ring(766, 766, 78, .0010)]
    n = len(G[0]); I = sh.grid(b, G, 'receiver', parts=[(0, n, 1.2)]); sh.cap(b, I[0], 'receiver', BACK, .4); sh.cap(b, I[-1], 'receiver', FRONT, .8)
    cu = lambda *q: cut(b, m, *q); u0, u1, v0, v1 = PORT
    cu(lambda t: sh.prism(t, sh.rounded([(-.088, Z(152.5)), (.088, Z(152.5)), (.088, Z(97)), (.062, Z(84.5)), (-.062, Z(84.5)), (-.088, Z(97))], (.02, .02, .02, .02, .02, .02), 2), sh.through('y'), [(0, Y(532)), (0, Y(759))], 'inside', dens=.3))
    cu(lambda t: sh.prism(t, sh.rounded(P((u0, v1), (u1, v1), (u1, v0), (u0, v0)), (.030, .012, .012, .030), 4), sh.through('x'), [(0, .040), (0, W - .005), (-.0055, W + .0015), (-.0055, W + .02)], 'cutedge', dens=.8))
    cu(lambda t: sh.prism(t, sh.rounded([(-LOAD[2], LOAD[0]), (LOAD[2], LOAD[0]), (LOAD[2], LOAD[1]), (-LOAD[2], LOAD[1])], .022, 4), sh.through('z'), [(-.006, LOW - .012), (-.006, LOW - .0015), (0, LOW + .005), (0, LOW + .11)], 'cutedge', dens=.6))
    cu(lambda t: sh.turned(t, [(Y(750), .0890), (Y(775), .0890)], 'inside', (0, 0, BORE), FRONT, 14, dens=.3))
    for s in (1, -1): cu(lambda t: sh.turned(t, [(0, .0215), (W - .004 - .0900, .0215), (W + .002 - .0900, .0250)], 'pinhole', (s * .0900, Y(730), Z(137)), (s, 0, 0), 10, dens=1.0))
    # the pin that holds the trigger's housing: a flat head in its sunk place
    for s in (1, -1): sh.turned(b, [(-.0006, .0175), (.0070, .0175), (.0092, .0135)], 'pin', (s * .0900, Y(730), Z(137)), (s, 0, 0), 10, caps=(False, True), dens=1.3)
    # right: the button that lets the bolt go, in a low boss below the port
    c = (W - .001, Y(699), Z(130.5)); sh.turned(b, [(-.002, .0285), (.0030, .0285), (.0050, .0260)], 'receiver', c, RIGHT, 12, bore=[(.0050, .0205), (.0030, .0200)], bore_pid='pinhole', caps=(False, True), dens=1.1, bore_dens=.8); sh.turned(b, [(-.001, .0178), (.0100, .0178), (.0125, .0145)], 'button', c, RIGHT, 12, caps=(False, True), dens=1.3)

def top_rail(b):
    """The rail on the receiver, one with it: every tooth; a stop at its front end."""
    y0, y1 = Y(551), Y(767.4); foot = [(-.040, Z(82)), (.040, Z(82)), (.040, Z(75.5)), (-.040, Z(75.5))]; sh.prism(b, sh.rounded(foot, .002, 2), sh.through('y'), [(.004, y0 - .012), (0, y0), (0, y1 - .004), (.003, y1)], 'rail', dens=.8)
    rail(b, lambda a, x, h: A(x, Y(624) + a, Z(76.8) + h), Y(765) - Y(624), w=.112, h=.0470, pitch=.0590, slot=.0285, deep=.0235, foot=.041, pid='rail', dens=1.05)
    sh.prism(b, sh.rounded([(-.030, Z(79)), (.030, Z(79)), (.030, Z(63.5)), (-.030, Z(63.5))], .010, 2), sh.through('y'), sh.soft_edge(Y(768.5), Y(775), .004, seg=1), 'stop', dens=1.0)

def guard_and_plate(b):
    L = P((492, 155.5), (640, 155.5), (640, 158.4), (622, 161.0), (609, 169.0), (598, 181.0), (588.5, 191.8), (575, 197.6), (528, 198.6), (508, 199.0), (497, 190), (492, 170)); H = P((526.5, 160.2), (566, 160.2), (575, 165), (578.5, 175), (574.5, 186), (563, 192.8), (533, 194.2), (523.5, 189.5), (520.5, 176), (521.5, 165.5))
    sh.prism(b, sh.rounded(L, (0, 0, .004, .03, .03, .03, .03, .03, .01, .01, .01, .01), 2), sh.through('x'), sh.soft_edge(-.0370, .0370, .0085, seg=1), 'tguard', [sh.Hole(sh.rounded(H, .030, 2)[::-1], .0065, None, 'tguard', dens=.7)], 1.0)
    sh.prism(b, sh.rounded(P((496, 156), (632, 156), (632, 160.0), (496, 160.6)), (0, 0, .008, .008), 2), sh.through('x'), sh.soft_edge(-.0720, .0720, .005, seg=1), 'tguard', dens=.8)
    # the safety: a button through the rear of the guard, a red ring where it stands out on the left
    c = (0, Y(510), Z(170.5)); r = .0200; sh.turned(b, [(-.0520, r - .004), (-.0495, r - .0005), (-.0460, r)], 'button', c, RIGHT, 10, caps=(True, False), dens=1.4); sh.turned(b, [(-.0460, r), (-.0350, r)], 'redring', c, RIGHT, 10, caps=(False, False), dens=1.4); sh.turned(b, [(.034, r), (.0415, r), (.0440, r - .004)], 'button', c, RIGHT, 10, caps=(False, True), dens=1.4)
    # right, before the guard: the little lever that lets a shell out of the tube
    m = b.mark(); sh.prism(b, sh.rounded(P((628, 165.5), (650, 164.5), (651, 158), (628, 158.5)), .010, 3), sh.through('x'), sh.soft_edge(.0560, .0880, .005, seg=1), 'lever', dens=1.0)

def tube(b):
    """The magazine tube as long as the barrel, its cap, the perforated clamp with a rail below, the clamp that holds barrel and tube."""
    c = (0, 0, TUBE); sh.turned(b, [(-Y(790), RT), (-Y(753.5), RT), (-Y(753), RT - .001)], 'tube', c, BACK, 24, bore=[(-Y(753), .0615), (-Y(754.5), .0605), (-Y(890), .0605)], mouth_pid='inside', caps=(False, True), dens=.7, cap_dens=.3)
    sh.turned(b, [(Y(790), RT), (Y(1050), RT)], 'tube', c, FRONT, 12, caps=(False, False), dens=.2); sh.turned(b, [(Y(1050), RT), (Y(1396), RT)], 'tube', c, FRONT, 22, caps=(False, False), dens=.95)
    a = [(Y(1395.5), .0670), (Y(1396.4), .0735), (Y(1407), .0735), (Y(1411), .0675), (Y(1412), .0590)]; sh.turned(b, a, 'cap', c, FRONT, 22, bore=[(Y(1410), .0330)], bore_pid='slot', caps=(False, True), dens=1.1, bore_dens=.8)
    # the perforated clamp
    zc = (Z(118.5) + Z(160)) / 2; hz = (Z(118.5) - Z(160)) / 2; sec = lambda w, e: sh.rounded([(-w + e, zc - hz + e), (w - e, zc - hz + e), (w - e, zc + hz - e), (-w + e, zc + hz - e)], .030, 4)
    q = sh.grid(b, [[(x, y, z) for x, z in sec(.0815, e)] for y, e in ((Y(1099), .006), (Y(1100.5), 0), (Y(1180.5), 0), (Y(1182), .006))], 'clamp', dens=.9); sh.cap(b, q[0], 'clamp', BACK, .6); sh.cap(b, q[-1], 'clamp', FRONT, .8)
    m = b.mark(); holes = [sh.Hole(sh.circle(.0155, 8, .39) + A(Y(u), Z(v)), 0, .0110, 'pinhole', 'peek', .8) for u in (1126, 1139, 1152, 1165) for v in (131.2, 150.6)]
    sh.prism(b, sh.rounded(P((1109, 157), (1174, 157), (1178, 153), (1178, 126), (1173, 121.5), (1110, 121.5), (1105.5, 126), (1105.5, 153)), 0, 2), side(1), [(0, .0790), (0, .0905), (.0035, .0940)], 'clamp', holes, 1.2, caps=(False, True)); sh.mirror(b, m)
    rail(b, lambda a, x, h: A(-x, Y(1134) + a, Z(158.5) - h), Y(1180.5) - Y(1134), w=.104, h=.0370, pitch=.0590, slot=.0290, deep=.0200, foot=.040, pid='clamp', dens=.9)
    # the clamp round barrel and tube, drawn together by a screw through its waist
    L = shot.two_rings(.0760, BORE, .0800, TUBE, .0480, 12, 12); sh.prism(b, L, sh.through('y'), sh.soft_edge(Y(1257), Y(1283), .006, seg=1), 'clamp', dens=.9)
    for s in (1, -1): sh.screw(b, (s * .0485, Y(1270), Z(119.8)), (s, 0, 0), .0225, 20, 'hex' if s > 0 else 'slot', .0100, deep=.006, seg=12)

def body():
    b = sh.Obj('Body'); receiver(b); top_rail(b); guard_and_plate(b); shot.lifter(b, LOAD[0] + .006, LOAD[1] - .012, .0510, LOW + .014); tube(b); return b

# ── the barrel ───────────────────────────────────────────────────────────────
def barrel():
    r = sh.Obj('Barrel', at=(0, FACE, BORE)); rows = [(Y(746), .0800), (Y(766), .0880), (Y(780), .0880), (Y(880), .0820), (Y(960), .0738), (Y(1050), .0658), (Y(1401), .0632), (Y(1401.4), .0655), (Y(1407), .0655), (MUZ, .0630)]
    shot.barrel(r, rows, BORE, .0480, .0530, 24, 'barrel', ((0, 2, .7), (2, 4, 1.0), (4, 6, 1.0), (6, 9, 1.0)))
    # the gas block that joins it to the tube, seen before the handguard's front
    sh.prism(r, sh.rounded([(-.046, TUBE + .050), (.046, TUBE + .050), (.050, BORE - .020), (-.050, BORE - .020)], .006, 2), sh.through('y'), sh.soft_edge(Y(1052), Y(1097), .005, seg=1), 'gasblock', dens=.7)
    for s in (1, -1): sh.turned(r, [(Y(1092), .0165), (Y(1101), .0165), (Y(1103), .0135)], 'plug', (s * .0270, 0, Z(119.5)), FRONT, 8, caps=(False, True), dens=.9)
    return r

# ── stock and grip ───────────────────────────────────────────────────────────
STOCK = P((471, 95.6), (450, 104.6), (430, 110.2), (400, 115.2), (350, 120.8), (300, 126), (250, 131), (200, 136), (150, 141), (100, 146.2), (60, 150.6), (58.5, 152), (62, 200), (70, 250), (84, 303), (90, 311.5), (120, 299), (160, 281), (200, 263), (250, 241.5), (300, 219.5), (350, 197.5), (378, 185.2), (396, 178.6), (411, 177.4), (423, 182), (429.5, 192), (430, 205), (425, 221), (415, 244), (405, 267), (396.5, 285), (396.5, 291.5), (402, 295.5), (430, 302.0), (458, 308.6), (474, 310), (481.5, 306.5), (480, 300), (476, 291.5), (475.5, 283), (480.5, 268), (488, 246), (496.5, 224), (502, 204), (503.5, 188), (502, 170), (501, 159.5), (499, 157.4), (492, 156.8))
SOFT = [.068] * 1 + [.066, .055, .050, .045, .042, .040, .038, .035, .032, .020, .010, .010, .010, .010, .020, .032, .036, .040, .042, .045, .048, .055, .060, .062, .066, .070, .074, .078, .078, .070, .045, .028, .020, .018, .016, .016, .014, .020, .040, .064, .078, .080, .078, .070, .050, .030, .014, .008, .008]
def wide(y, z):
    """Half the stock's width: narrow behind the receiver, wider toward the shoulder; the grip a full round one that flares at its foot."""
    u, v = np.asarray(y) / K + U0, V0 - np.asarray(z) / K; s = np.interp(u, [36, 60, 150, 260, 360, 420, 452, 470, 500], [.1080, .1080, .1010, .0900, .0830, .0850, .0960, .1020, .1020]); g = np.interp(v, [160, 185, 215, 245, 275, 292, 304, 312], [.0960, .0920, .0935, .0945, .0915, .0920, .0980, .0980]); t = sh.smooth(v, 172, 200) * sh.smooth(u, 372, 408); return s * (1 - t) + g * t
def stock():
    s = sh.Obj('Stock', at=(0, Y(470), Z(120))); L = np.array(STOCK); far_ = far.pillow_skin(L, wide, SOFT); sh.shading('stock', far_)
    fold = [tuple(q) for q in P((440, 150), (455, 172), (468, 200), (452, 215), (440, 260), (462, 262), (420, 160))]
    pillow(s, L, wide, SOFT, 'stock', .190, 2, extra=fold, split=(Y(230), Y(392)), dens=1.12, longest=1.05)
    # the rubber pad on its end, a dark line between them
    Q = P((58.2, 151.3), (50, 153.0), (41.5, 159.5), (37.2, 170), (36.3, 186), (37.5, 205), (41, 233), (46.5, 260), (53.5, 286), (60.5, 306), (66.5, 317.5), (74, 320.4), (83.5, 316.5), (89.5, 312.0), (83.5, 303), (69.5, 250), (61.5, 200)); soft = [.008, .030, .036, .036, .034, .034, .034, .034, .034, .034, .030, .026, .02, .008, .006, .006, .006]
    pillow(s, np.array(Q), lambda y, z: wide(y, z) + .0025, soft, 'pad', .120, 2, dens=1.0, longest=1.1); m = s.mark()
    sh.prism(s, np.array(P((62, 154), (57, 155), (60.0, 200), (68, 250), (82, 303), (88, 307), (90, 302), (74, 250), (66, 200))), sh.through('x'), [(0, -.0960), (0, .0960)], 'spacer', dens=.5)
    # both flanks: the sunk cup a sling's stud snaps into
    for q in (1, -1):
        c = (q * (wide(Y(160), Z(205)) - .0005), Y(160), Z(205)); f = sh.look_frame(c, (q, -.012 * 0, 0)); sh.prism(s, sh.rect(.105, .125, .016, 2), f, [(0, -.004), (0, .0022), (.0030, .0045)], 'cupplate', [sh.Hole(sh.circle(.0300, 10), 0, .0200, 'cup', 'cup', .8)], 1.0, caps=(False, True), side_dens=.8)
    # a screw head in the pad's two holes
    n = A(0, -.985, .17)
    for u, v in ((38.6, 206), (55.8, 290)): sh.screw(s, (0, Y(u) + .004, Z(v)), (0, -.985, -.17 if v < 250 else -.27), .0180, 25, 'star', .0045, deep=.004, seg=10, pid='padscrew')
    # the plate that closes the grip's foot
    sh.prism(s, sh.rounded([(-.058, Y(408)), (.058, Y(408)), (.066, Y(470)), (-.066, Y(470))], .022, 3), lambda a, b, h: A(a, b, Z(296.6) - (b - Y(404)) * .195 - h - .0020), [(0, -.012), (0, .0045), (.003, .0070)], 'foot', dens=.9, caps=(False, True)); return s

# ── the handguard ────────────────────────────────────────────────────────────
G0, G1 = 767.2, 1081.
def low(u): return float(sh.pchip([760, 778, 800, 822, 850, 1020, 1045, 1066, 1100], [158.2, 159.2, 162.4, 165.4, 167.0, 167.0, 165.4, 161.6, 160.4], [u])[0])
CUT = [.095, .190, .286, .381, .476, .571]                  # where the grooves between the ribs lie, round the half outline
T_ = [0.0] + [c + d for c in CUT for d in (-.021, 0, .021)] + [.655, .715, .775, .835, .890, .945, 1.0]
RIBS, GROOVE = [2 + 3 * i for i in range(6)], []          # which points of the outline lie in the grooves; where they are (for the paint)
def guard():
    """Two halves of hard plastic round barrel, gas block and tube: a groove for the fingers under the barrel, below it long ribs."""
    g = sh.Obj('Guard', at=(0, Y(G0), TUBE)); N_ = len(T_); t = np.array(T_)
    def outer(u, inset, rib, k):
        b = low(u); top = 104.2; w = .1200 * k; Q = [(0, b), (.034, b - .1), (.068, b - 2.6), (.094, b - 8.5), (.111, b - 18.5), (w, 137), (w + .002, 128), (w - .001, 119), (w - .005, 111.5), (.1070, 106.0), (.0980, top)]
        L = sh.spline([(x, Z(v)) for x, v in Q], t=t); d = np.gradient(L, axis=0); n = np.stack([d[:, 1], -d[:, 0]], 1); n /= np.linalg.norm(n, axis=1)[:, None]; s = np.zeros(N_)
        s[RIBS] = .0105                                             # the grooves between the ribs
        if u == 1040 and rib and inset == 0: GROOVE[:] = [tuple(q) for q in (L - n * (rib * s)[:, None])[RIBS]]
        fg = np.exp(-((t - .775) / .080) ** 4) * .0100; return L - n * (inset + rib * s + rib * fg)[:, None]
    inner = [(.0905, 104.2), (.0900, 112), (.0880, 124), (.0790, 142), (.0560, 154), (.0250, 157.4)]
    def ring(u, inset, rib, k=1.0):
        O = outer(u, inset, rib, k); I_ = A(*[(x, Z(min(v, low(u) - 2.2))) for x, v in inner]); h = np.r_[O, I_]; h[len(O) - 1, 0] = max(h[len(O) - 1, 0], .0935); h[0, 0] = 0; h[-1, 0] = 0; return [(x, Y(u), z) for x, z in h] + [(-x, Y(u), z) for x, z in h[-2:0:-1]]
    S_ = [(G0, .008, 0), (G0 + 2.5, 0, 0), (820, 0, 0), (827, 0, 1), (1040, 0, 1), (1047, .0003, 0), (1077, .005, 0), (G1, .013, 0)]
    G = [ring(*q) for q in S_]; n = len(G[0]); a = N_; b = N_ + len(inner); I = sh.grid(g, G, 'guard', out=None, parts=[(0, a - 1, 1.15), (a - 1, b, .3), (b, n - a + 1, .3), (n - a + 1, n, 1.15)])
    for i, w in ((0, BACK), (-1, FRONT)): sh.face_with_holes(g, [int(k) for k in I[i]], [], 'guardend', A(*w), (A(1, 0, 0), A(0, 0, 1)), .8)
    # the steel cap that holds it in front: a cup round the tube with two ears beside the barrel
    zc = (Z(110) + Z(160.3)) / 2; hz = (Z(110) - Z(160.3)) / 2; sec = lambda e: sh.rounded([(-.0900 + e, zc - hz + e), (.0900 - e, zc - hz + e), (.0900 - e, zc + hz - e), (-.0900 + e, zc + hz - e)], (.055, .055, .02, .02), 3)
    q = sh.grid(g, [[(x, Y(u), z) for x, z in sec(e)] for u, e in ((1079, .0), (1092.5, 0), (1094.5, .006))], 'forecap', dens=.9); sh.cap(g, q[-1], 'forecap', FRONT, .8); return g

# ── sights ───────────────────────────────────────────────────────────────────
def sight_rear():
    """The ghost ring: a foot on the rail between two thick ears, in it a ring one looks through."""
    s = sh.Obj('SightRear', at=(0, Y(586), Z(70))); f = P((546, 79.5), (625, 79.5), (623.5, 70), (612, 68.0), (556, 68.0), (548, 71)); sh.prism(s, sh.rounded(f, (0, 0, .008, .01, .01, .01), 2), sh.through('x'), sh.soft_edge(-.0560, .0560, .004, seg=1), 'sightbase', dens=1.2)
    L = P((544.5, 79.5), (626, 79.5), (623.5, 71.5), (617, 60.5), (609.5, 49.5), (603, 45.0), (592, 43.6), (572, 46.6), (557, 52.5), (550.5, 61.0)); L = sh.rounded(L, (.004, .004, .02, .05, .04, .03, .05, .05, .04, .03), 3)
    m = s.mark(); sh.prism(s, L, side(1), [(0, .0540), (0, .0690), (.0022, .0725), (.0060, .0745)], 'ear', dens=1.35); sh.mirror(s, m)
    n = 21; a = np.arange(n) * 2 * np.pi / n - np.pi / 2; ring = lambda r, u: [(r * math.cos(t), Y(u), AIM + r * math.sin(t)) for t in a]; q = [ring(.0440, 593), ring(.0440, 584), ring(.0505, 584), ring(.0525, 585.2), ring(.0525, 591.8), ring(.0505, 593), ring(.0440, 593)]
    G = np.array(q); I = s.add(G[:-1].reshape(-1, 3)).reshape(6, n); I = np.r_[I, I[:1]]                                 # the ring, a closed hoop
    for i, j, p in ((0, 1, 'ringin'), (1, 6, 'ring')): 
        k = sh.island(1.4); Lr = np.r_[0, np.cumsum(np.linalg.norm(np.diff(G[i:j + 1], axis=0), axis=2).mean(1))]
        for r in range(i, j):
            for c in range(n):
                d = (c + 1) % n; ix = [I[r, c], I[r, d], I[r + 1, d], I[r + 1, c]]; uv = [(c * .0115, Lr[r - i]), ((c + 1) * .0115, Lr[r - i]), ((c + 1) * .0115, Lr[r + 1 - i]), (c * .0115, Lr[r + 1 - i])]; pts = np.array([s.v[int(w)] for w in ix]); mid = pts.mean(0); t = math.atan2(mid[2] - AIM, mid[0]); core = A(0.0483 * math.cos(t), Y(588.5), AIM + 0.0483 * math.sin(t))
                if sh.normal_of(pts) @ (mid - core) < 0: ix.reverse(); uv.reverse()
                s.face(ix, uv, k, p)
    sh.prism(s, sh.rounded([(-.0300, Z(69.5)), (.0300, Z(69.5)), (.0300, Z(67.0)), (.0200, Z(66.0)), (-.0200, Z(66.0)), (-.0300, Z(67.0))], .003, 2), sh.through('y'), sh.soft_edge(Y(582), Y(595), .003, seg=1), 'ring', dens=1.1)
    # the screw that moves it sideways, with its click wheel, and the one that clamps the foot
    sh.turned(s, [(0, .0200), (.0110, .0200), (.0135, .0170)], 'knob', (.0735, Y(588.5), Z(70.5)), RIGHT, 14, caps=(False, True), dens=1.2); sh.screw(s, (-.0740, Y(588.5), Z(70.5)), LEFT, .0155, 30, 'slot', .0045, .0024, .0026, 12)
    for u in (565,): sh.screw(s, (0, Y(u), Z(68.0) - .0005), UP, .0165, 40, 'hex', .0045, deep=.0050, seg=10)
    return s
def sight_front():
    """A saddle on the barrel's end, the post, and an ear on each side of it with a window in it."""
    s = sh.Obj('SightFront', at=(0, Y(1370), Z(88))); n = 13
    a = np.radians(np.linspace(-22, 202, n)); R = lambda u, r: [(r * math.cos(t), Y(u), BORE + r * math.sin(t)) for t in a]; I = sh.grid(s, [R(1336.5, .0620), R(1337.5, .0720), R(1399.5, .0720), R(1400.5, .0620)], 'fbase', closed=False, out=A(0, 0, 1), dens=.9)
    slab(s, Y(1341), Y(1396.5), Z(91), Z(83.0), .0400, 'fbase', .010, .005)
    L = sh.rounded(P((1340.5, 88), (1401, 88), (1395, 82.5), (1385, 73.5), (1374.5, 60.5), (1367, 55.6), (1356, 55.0), (1351, 58.5), (1347.5, 70), (1342.5, 81)), (0, 0, .01, .03, .03, .03, .02, .02, .03, .03), 2); H = sh.rounded(P((1353.5, 84.2), (1381.5, 84.2), (1377, 76.8), (1369, 71.5), (1357, 71.5)), (.014, .008, .016, .02, .02), 2)
    m = s.mark(); sh.prism(s, L, side(1), [(0, .0270), (0, .0370), (.0040, .0410)], 'fear', [sh.Hole(H, 0, None, 'fear', dens=.7)], 1.2); sh.mirror(s, m)
    p = P((1355, 84), (1366, 84), (1363.2, 62), (1362, 58.4), (1358.6, 58.4), (1357.6, 62)); sh.prism(s, sh.rounded(p, (0, 0, .003, .002, .002, .003), 2), sh.through('x'), [(.0015, -.0165), (0, -.0140), (0, .0140), (.0015, .0165)], 'post', dens=1.5)
    return s

# ── what moves ───────────────────────────────────────────────────────────────
def bolt():
    """The bolt in its port, bright, with the claw that pulls the shells; the big handle stands out of it to the right."""
    y0, y1 = Y(623), Y(743.5); o = sh.Obj('Bolt', at=(0, y1, BORE), slides=BACK, far=RUN); m = o.mark(); L = sh.rounded([(-.078, Z(116.5)), (.080, Z(116.5)), (.0845, Z(110)), (.0845, Z(98)), (.0560, Z(86.5)), (-.0560, Z(86.5)), (-.0845, Z(98)), (-.0845, Z(110))], (.006, .008, .012, .025, .02, .02, .025, .012), 2)
    sh.prism(o, L, sh.through('y'), [(0, y0), (0, y1 - .005), (.005, y1)], 'bolt', [sh.Hole(sh.circle(.046, 12) + (0, BORE), .002, .008, floor='boltface')], 1.3)
    hy, hz = HANDLE
    def cuts(t):
        sh.prism(t, sh.stadium((y1 - .075, Z(94.5)), (y1 + .05, Z(94.5)), .0150, 4), side(1), [(0, .0700), (0, .110)], 'boltcut', dens=1.0); sh.prism(t, sh.rounded(P((628, 112.8), (700, 112.8), (700, 110.2), (628, 110.2)), .004, 2), side(1), [(0, .0800), (0, .110)], 'boltcut', dens=.9)
    for one in [lambda t: cuts(t)]: sh.carve(o, tool(one), m)
    sh.plate(o, sh.rounded(P((727, 96.8), (743, 96.4), (743, 92.4), (727, 92.2)), .005, 2), side(1), [(0, .0690), (0, .0760), (.0020, .0780)], 'extractor', 1.4)
    sh.prism(o, sh.rounded(P((709, 112.0), (731, 112.0), (731, 97.5), (709, 97.5)), .012, 3), side(1), [(0, .0820), (0, .0890), (.0035, .0925)], 'bolt', [], 1.2, caps=(False, True))          # the seat the handle grows out of
    f = lambda deg, x: 1.0 - .17 * abs(math.sin(math.radians(deg))) ** 3 * sh.smooth(x, .11, .15)                                                                               # flattened above and below, as a thumb wants it
    sh.turned(o, [(.0880, .0215), (.0960, .0185), (.1180, .0180), (.1320, .0245), (.1500, .0345), (.2280, .0375), (.2385, .0310), (.2420, .0190)], 'handle', (0, hy, hz), RIGHT, 13, caps=(False, True), dens=1.25, flute=f); return o
def trigger():
    o = sh.Obj('Trigger', at=(0, Y(543), Z(156)), turns=RIGHT, degrees=-7); p = P((537.5, 158), (535.0, 167), (534.2, 175), (536.0, 183), (540.5, 189.4)); n = 7; q = sh.spline(p, n); s = np.linspace(0, 1, n); sh.sweep(o, q, np.interp(s, [0, .5, .9, 1], [.0250, .0265, .0255, .0190]), np.interp(s, [0, .3, .8, 1], [.0160, .0135, .0095, .0060]), .0058, 'trigger', dens=1.3, crown=.0025); return o
def shell_():
    y = Y(753) + .183; o = sh.Obj('Shell', at=(0, y + .2065, TUBE), slides=FRONT, far=.380); shot.shell(o, y, TUBE, .413, .0560, 'hull', 11); return o

def shape(folder=HERE):
    G = sh.begin(folder, NAME, CLASS); body(); barrel(); stock(); guard(); sight_rear(); sight_front(); bolt(); trigger(); shell_(); return G
POINTS = dict(Grip=(0, 0, 0), Muzzle=(0, MUZ + .01, BORE), Sight=(0, Y(588.5), AIM), Support=(0, Y(935), Z(167) - .36))
MORE = dict(port=[0.0, round((LOAD[0] + LOAD[1]) / 2, 4), round(LOW, 4)])
EXTRA = {'Bolt': dict(handle=[.46, round(HANDLE[0], 4), round(HANDLE[1] - .06, 4)])}
PICS, FINAL_MOVES = ('hero', 'right', 'close', 'fp_hip', 'fp_aim', 'back34'), {}
ALONE = ('Bolt', 'Shell', 'Trigger', 'Barrel', 'Stock', 'SightRear', 'SightFront')
at = lambda x, u, v: (x, float(Y(u)), float(Z(v)))
CAMS = {'close': (at(2.1, 540, -70), at(.05, 665, 105), 62), 'hero': (at(5.4, 1960, -290), at(0, 905, 165), 49), 'right': (at(12, 724, 60), at(0, 724, 182), 70), 'left': (at(-12, 724, 60), at(0, 724, 182), 70), 'back34': (at(-5.2, -760, -330), at(0, 560, 170), 50), 'port': (at(2.3, 520, -110), at(.05, 675, 115), 60), 'action': (at(1.9, 560, 30), at(.05, 690, 110), 70), 'rear': (at(-1.6, 100, -150), at(0, 560, 95), 62), 'under': (at(1.3, 500, 400), at(0, 670, 150), 62),
        'grip': (at(-2.7, 330, 60), at(0, 450, 190), 58), 'fore': (at(2.3, 1240, -40), at(0, 985, 135), 60), 'nose': (at(1.5, 1600, -40), at(0, 1290, 110), 62), 'butt': (at(-1.9, -400, 60), at(0, 90, 200), 60), 'top': (at(-.6, 250, -260), at(0, 600, 80), 60), 'sight': (at(-.7, 430, -40), at(0, 590, 62), 70), 'front': (at(.9, 1500, -10), at(0, 1370, 75), 80), 'wayside': (at(4.5, 640, 60), at(0, 640, 120), 75), 'waybelow': (at(1.6, 560, 560), at(0, 660, 140), 75), 'inside': (at(1.0, 600, 20), at(0, 690, 115), 60), 'clamp': (at(1.7, 1010, 40), at(0, 1190, 130), 62), 'flank': (at(3.4, 640, 60), at(0, 640, 120), 60)}
