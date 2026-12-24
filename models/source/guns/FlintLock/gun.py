"""gun.py: the shape of the old flintlock pistol, after the owner's own model. A prop for a video game: the outside, and what a moved piece lets one see.

Studs, 5.9 to a meter. Muzzle +Y, top +Z, right +X, (0, 0, 0) = the middle of the closed hand. Q(px, py) is a place in the owner's color picture (ref/FlintLock_color_side.png, muzzle to the left; it hangs a little there, so Q sets the barrel level).
Body (the walnut stock with nose cap, side plate, lock plate, pan, trigger guard, butt cap) · Barrel · Ramrod · Hammer (the cock with its flint) · Frizzen · Trigger."""
import sys, os, math
HERE = os.path.dirname(os.path.abspath(__file__))
import numpy as np, shape as sh
UP, DOWN, BACK, FRONT, RIGHT, LEFT = (0, 0, 1), (0, 0, -1), (0, -1, 0), (0, 1, 0), (1, 0, 0), (-1, 0, 0)
NAME, CLASS = 'FlintLock', 'Special'
K = 526.; U, V = np.array([.9969, -.0792]), np.array([-.0792, -.9969]); O = np.array([1006., 304.])
def Q(px, py): d = np.array([px, py], float) - O; return np.array([-(d @ U), d @ V]) / K
def QS(*p): return [tuple(Q(*q)) for q in p]
AXIS = float((Q(30, 229.5) + Q(735, 173.5))[1] / 2) + .0060; BREECH, MUZ = Q(737, 173)[0], Q(18, 229)[0]                      # the barrel's middle, its back end, its muzzle
RB, RM = .0760, .0670                                   # the barrel at the back and in front
AIM = AXIS + .1020
side = lambda s: (lambda a, b, h: np.array([s * h, a, b]))
def tool(*build):
    t = sh.Obj('tool', loose=True)
    for q in build: q(t)
    return t
def dot(o, c, n, r, h=.006, pid='pin', seg=10, dens=1.1): sh.turned(o, [(-.003, r), (h * .55, r), (h, r * .62)], pid, c, n, seg, caps=(False, True), dens=dens)

# ── the wood: a loft of sections, each across the line of the pistol ─────────
#        upper edge    lower edge    half wide  how square above, below
WOOD = [((143, 258.5), (143, 306.5), .0660, 6, 2.4), ((172, 256.0), (173, 306), .0690, 6, 2.4), ((177, 233.5), (177, 306), .0860, 8, 2.3), ((250, 227), (250, 304), .0880, 8, 2.3), ((376, 217), (377, 300.5), .0900, 8, 2.3), ((390, 215.5), (391, 317), .0910, 8, 2.4), ((470, 209.5), (470, 313), .0930, 8, 2.5),
        ((560, 202), (560, 306), .0980, 9, 3.0), ((650, 194), (650, 296.5), .1020, 9, 3.4), ((733, 187), (734, 289), .1040, 9, 3.6), ((737, 138), (737, 289), .1040, 3.0, 3.6), ((765, 131.0), (765, 286.5), .1040, 2.7, 3.6), ((800, 127.5), (798, 283), .1030, 2.5, 3.4), ((835, 134), (825, 282), .1000, 2.3, 3.0), ((870, 143), (850, 283), .0960, 2.2, 2.6),
        ((905, 152.5), (873, 288.5), .0925, 2.15, 2.4), ((940, 162), (896, 297), .0900, 2.1, 2.3), ((975, 171), (921, 307), .0890, 2.1, 2.25), ((1010, 182), (946, 319), .0890, 2.1, 2.2), ((1045, 201), (970, 334), .0900, 2.1, 2.2), ((1080, 227), (993, 353), .0920, 2.1, 2.2), ((1115, 259), (1017, 378), .0950, 2.1, 2.2), ((1148, 295), (1042, 409), .0990, 2.1, 2.2), ((1180, 339), (1066, 442), .1040, 2.15, 2.25), ((1201, 370), (1083, 466), .1080, 2.2, 2.3)]
def fuller(w):
    """The grip is a little fuller on its inner side and a little slimmer on its back than the color picture says: the sheet decides."""
    (u, l), t = w[:2], float(sh.smooth(w[0][0], 800, 1000)); d = np.subtract(l, u); d = d / np.linalg.norm(d); return (tuple(np.add(u, d * 3.0 * t)), tuple(np.add(l, d * 8.5 * t)), *w[2:])
WOOD = [fuller(w) for w in WOOD]
NR = 24
def split(px):
    """How high the widest line of a section lies: under the barrel the same as behind it, so that the belly runs on without a step."""
    return float(np.interp(px, [0, 390, 734, 735.5, 800, 900, 2000], [.56, .58, .60, .405, .43, .5, .5]))
def section(u, l, w, nu, nl, grow=0.0, n=NR):
    """Points round one section: right, up, left, down; a rounded square whose two halves have their own squareness."""
    (yu, zu), (yl, zl) = Q(*u), Q(*l); up = np.array([yu - yl, zu - zl]); H2 = np.linalg.norm(up); up /= H2; f = split((u[0] + l[0]) / 2 if u[0] != 737 else 737); c = np.array([yl, zl]) + up * H2 * f; t = np.arange(n) * 2 * np.pi / n + np.pi / n; out = []
    for a in t:
        x, y = math.cos(a), math.sin(a); e = nu if y > 0 else nl; W, G = w + grow, H2 * ((1 - f) if y > 0 else f) + grow
        if e > 4: a2 = math.atan2(math.sin(a) ** 1 if y <= 0 else abs(y) ** .8, x)  ; x, y = math.cos(a2), math.sin(a2)
        r = (abs(x / W) ** e + abs(y / G) ** e) ** (-1 / e); q = c + up * (r * y); out.append((r * x, q[0], q[1]))
    return out
def wood_width(px):
    return float(np.interp(px, [(a[0][0] + a[1][0]) / 2 for a in WOOD], [a[2] for a in WOOD]))
def body():
    b = sh.Obj('Body'); R = [section(*a) for a in WOOD]
    h = NR // 2; P = [(0, h, 1.0), (h, NR, 1.0)]; cut = 10                              # the right half, the left half; fore-end and grip lie apart
    parts = [(a, c, d, f, t) for a, c, d in ((NR - NR // 4, NR, 1.0), (0, NR // 4, 1.0), (NR // 4, h, 1.0), (h, NR - NR // 4, 1.0)) for f, t in ((1, cut), (cut, len(R) - 1))]
    I = b.add(np.array(R).reshape(-1, 3)).reshape(len(R), NR); half = lambda k: [(NR // 2 + NR // 4, NR + NR // 4), (NR // 4, NR // 2 + NR // 4)][k]
    # each side in one piece from the belly to the top, so that no seam runs through its middle
    G = np.roll(np.array(R), NR // 4, 1); J = np.roll(I, NR // 4, 1); sh.grid(b, G[1:], 'wood', idx=J[1:], parts=[(0, h, 1.0, 0, cut - 2), (0, h, 1.05, cut - 1, len(R) - 2), (h, NR, 1.0, 0, cut - 2), (h, NR, 1.05, cut - 1, len(R) - 2), (0, NR, .5, cut - 2, cut - 1)])
    # the nose cap: a steel thimble over the end of the wood: a rolled rim behind, a rounded edge, a slightly domed front
    u0, l0, w0, nu0, nl0 = WOOD[1]; at = lambda px: ((px, u0[1] + (172 - px) * .079), (px, l0[1] + (172 - px) * .079)); C = [section(*at(px), w0 - .0030 * (172 - px) / 29, nu0 if g > -.006 else 4.0, nl0, g) for px, g in ((175.0, -.002), (174.4, .0060), (168, .0066), (165.2, .0014), (144, -.0005), (140.0, -.0065), (137.9, -.0220))]
    I0 = sh.grid(b, C, 'nosecap', dens=1.1); sh.cap(b, I0[-1], 'nosecap', FRONT, 1.1)
    # the butt cap: steel, a rolled rim, a rounded foot, a boss in its middle
    u, l, w, nu, nl = WOOD[-1]; s = lambda k: ((u[0] + (1231 - u[0]) * k, u[1] + (414.5 - u[1]) * k), (l[0] + (1113 - l[0]) * k, l[1] + (504.5 - l[1]) * k)); C = [section(*s(k), w, nu, nl, g) for k, g in ((-.10, -.003), (-.08, .0050), (.10, .0065), (.20, .0025), (.62, .0040), (.86, -.006), (1.0, -.026), (1.06, -.052))]
    I2 = sh.grid(b, C, 'buttcap', dens=1.0); n = np.cross(np.array(C[-1][0]) - C[-1][NR // 2], np.array(C[-1][NR // 4]) - C[-1][3 * NR // 4]); n = n / np.linalg.norm(n); n = n if n[2] < 0 else -n; sh.cap(b, I2[-1], 'buttcap', n, 1.0); c = np.mean(C[-1], 0); b.butt = (c, n)
    sh.turned(b, [(-.004, .0300), (.006, .0300), (.010, .0260), (.0115, .0170), (.0190, .0130), (.0230, .0060)], 'boss', c, n, 14, caps=(False, True), dens=1.2)
    lock(b); sideplate(b); guard(b)
    # the two thimbles the ramrod runs through
    for px in (212, 318): c = np.array([0, *Q(px, ROD(px))]); sh.turned(b, [(-.024, .0225), (-.022, .0285), (-.014, .0285), (-.012, .0258), (.012, .0258), (.014, .0285), (.022, .0285), (.024, .0225)], 'thimble', c, rodaxis(), 14, dens=1.0)
    return b

PLATE = [(588, 229), (690, 221), (748, 214.5), (752, 195), (768, 180), (787, 180), (802, 195), (806, 215), (872, 219), (881, 227), (878, 241), (864, 251), (806, 246), (752, 249), (690, 256), (604, 259), (588, 254), (580, 243)]
PR = (.02, .06, .008, .02, .02, .02, .02, .008, .02, .02, .02, .03, .06, .06, .06, .03, .02, .02)
COCK, PIV = (777, 207), (651, 183)
def lock(b):
    """On the right: the lock plate let into the wood, the pan with its bridle, the spring that holds the frizzen."""
    X = .1010; f = side(1); L = sh.rounded(QS(*PLATE), PR, 3); sh.prism(b, L, f, [(0, X - .012), (0, X + .0080), (.0045, X + .0125)], 'lockplate', caps=(False, True), dens=1.35, longest=.6); XP = X + .0125
    for q, r in (((606, 244), .0145), ((861, 235), .0150)): sh.screw(b, (XP, *Q(*q)), RIGHT, r, 25 if q[0] < 700 else 70, 'slot', .0045, seg=12, dens=1.4)
    # the pan: a little trough of gilded steel that stands out of the plate, a fence behind it
    y0, y1 = Q(730, 0)[0], Q(686, 0)[0]; z = AXIS + .0100; yc = (y0 + y1) / 2; P = sh.rounded([(.052, y0), (.150, y0), (.162, yc - .018), (.162, yc + .018), (.150, y1), (.052, y1)], (0, .02, .02, .02, .02, 0), 3)
    sh.prism(b, P, sh.through('z'), [(.022, z - .058), (.010, z - .046), (.0, z - .024), (0, z - .002), (.002, z)], 'pan', [sh.Hole(sh.rounded([(.074, yc - .029), (.140, yc - .025), (.148, yc), (.140, yc + .025), (.074, yc + .029)], .012, 3), .002, .026, 'panin', 'panin', 1.0)], 1.2)
    sh.prism(b, sh.rounded([(y0 - .022, z - .030), (y0 + .003, z - .030), (y0 + .003, z + .034), (y0 - .010, z + .042), (y0 - .022, z + .020)], (0, 0, .006, .010, .01), 2), sh.through('x'), sh.soft_edge(.070, .150, .005, seg=1), 'pan', dens=1.1)
    # the arm the frizzen turns on, and its spring: a long leaf bent back on itself
    y, zz = Q(*PIV); sh.prism(b, sh.rounded([(y - .040, zz - .052), (y + .020, zz - .052), (y + .021, zz + .010), (y, zz + .020), (y - .021, zz + .010)], (.006, .006, .02, .02, .02), 3), sh.through('x'), sh.soft_edge(XP - .020, XP + .0080, .0035, seg=1), 'pan', dens=1.1)
    p = QS((716, 236), (690, 235), (650, 236), (615, 238), (598, 235.5), (594, 228), (601, 221), (622, 217), (650, 211), (662, 207)); k = 14; s = np.linspace(0, 1, k); sh.sweep(b, sh.spline(p, k), .0125, np.interp(s, [0, .45, .6, 1], [.0052, .0050, .0058, .0040]), .002, 'spring', cx=XP + .0110, dens=1.3)
    sh.screw(b, (XP + .0200, *Q(700, 236)), RIGHT, .0110, 40, 'slot', .0045, seg=10, dens=1.3)
def sideplate(b):
    """On the left: the long pale plate, the same shape, with the two black screws that hold the lock from the other side."""
    X = .1010; L = sh.rounded(QS(*PLATE), PR, 3)[::-1]; sh.prism(b, L, side(-1), [(0, X - .012), (0, X + .0060), (.0045, X + .0105)], 'sideplate', caps=(False, True), dens=1.35, longest=.6)
    for q, r in (((640, 239), .0165), ((777, 206), .0190), ((850, 233), .0165)): sh.screw(b, (-X - .0100, *Q(*q)), LEFT, r, {640: 30, 777: 75, 850: -20}[q[0]], 'slot', .0055, seg=12, dens=1.4)
def guard(b):
    """The round guard: one strap of steel from a leaf under the lock, round the finger, and down the whole front of the grip to the butt cap."""
    p = QS((640, 298), (676, 294.5), (705, 293), (717, 300), (728, 319), (746, 338.5), (769, 350), (796, 351.5), (822, 343.5), (842, 328.5), (854, 311), (861, 296), (874, 291.5)); t = sh.by_turn(p, 20, .8); q = sh.spline(p, t=t); m = b.mark()
    sh.sweep(b, q, np.interp(t, [0, .06, .14, .22, .35, .6, .8, .90, .955, 1], [.010, .034, .030, .022, .034, .036, .026, .022, .031, .012]), np.interp(t, [0, .15, .3, .6, .9, 1], [.0060, .0070, .0130, .0130, .0100, .0065]), .0035, 'guard', dens=1.2, crown=.0015)
    p = [tuple(np.array(Q(*w[1])) + [0, .0005]) for w in WOOD[14:]]; q = sh.spline(p, 12); s = np.linspace(0, 1, 12); sh.sweep(b, q, np.interp(s, [0, .1, .5, 1], [.026, .024, .026, .036]), .0065, .003, 'strap', dens=1.0, crown=.0015)
    for px, py in ((681, 295.5), (912, 305)): a = Q(px, py); n = np.array([0, -.12 if px < 700 else .37, -1.]); n /= np.linalg.norm(n); sh.screw(b, np.array([0, *a]) + n * .0062, n, .0130, 35, 'slot', .0035, seg=10, dens=1.2)

# ── barrel, ramrod ───────────────────────────────────────────────────────────
def barrel():
    r = sh.Obj('Barrel', at=(0, BREECH, AXIS)); at = (0, 0, AXIS); L = MUZ - BREECH; y = lambda k: BREECH + L * k; R = lambda k: RB + (RM - RB) * k
    ring = lambda k, h, w=.009: [(y(k) - w, R(k)), (y(k) - w * .55, R(k) + h * .8), (y(k), R(k) + h), (y(k) + w * .55, R(k) + h * .8), (y(k) + w, R(k))]
    line = [(BREECH, .050), (BREECH + .006, .0655), (BREECH + .020, RB), (y(.045), RB)] + ring(.108, .0055) + [(y(.13), R(.13))] + ring(.345, .0040, .008) + [(y(.375), R(.375) + .0005)] + ring(.40, .0050, .009) + [(y(.70), R(.70))] + [(y(.925), R(.925)), (y(.935), R(.93) + .0040), (y(.950), R(.95) + .0045), (y(.960), R(.95) + .0015), (y(.975), R(1) + .0030), (y(.990), R(1) + .0055), (y(.997), R(1) + .0035), (MUZ, R(1) - .001)]
    sh.turned(r, line, 'barrel', at, FRONT, 32, bore=[(MUZ, .0420), (MUZ - .006, .0385), (MUZ - .20, .0375)], mouth_pid='crown', dens=1.15, split=3, caps=(True, True))
    # the tang: a tongue of steel let into the wood behind it, with the notch one aims through
    p = QS((728, 139), (745, 134.5), (765, 130.5), (800, 127.6), (835, 134), (868, 143)); q = sh.spline(p, 8); s = np.linspace(0, 1, 8); sh.sweep(r, q, np.interp(s, [0, .2, .75, .9, 1], [.040, .036, .028, .020, .008]), .0065, .0030, 'tang', dens=1.3, crown=.0010)
    a, c = Q(832, 132.3); sh.screw(r, (0, a, c + .0056), (0, -.267, 1), .0145, 20, 'slot', .0040, seg=12, dens=1.5)
    a = Q(751, 0)[0]; z = AXIS + RB - .001; sh.prism(r, sh.rounded([(-.031, z - .004), (.031, z - .004), (.027, z + .024), (.0085, z + .0305), (.0055, z + .0165), (-.0055, z + .0165), (-.0085, z + .0305), (-.027, z + .024)], (0, 0, .008, .003, .002, .002, .003, .008), 2), sh.through('y'), sh.soft_edge(a - .010, a + .012, .003, seg=1), 'sight', dens=1.4)
    # the front sight: a silver blade; the touch hole over the pan
    z = AXIS + R(.93); a = y(.905); sh.prism(r, sh.rounded([(a - .030, z - .008), (a - .024, AIM - .003), (a - .014, AIM), (a + .020, z + .008), (a + .032, z - .008)], (0, .004, .004, .01, 0), 2), sh.through('x'), sh.soft_edge(-.0070, .0070, .0025, seg=1), 'blade', dens=1.3)
    yc = (Q(730, 0)[0] + Q(686, 0)[0]) / 2; c = np.array([0, yc, AXIS]); n = np.array([math.cos(.42), 0, math.sin(.42)]); sh.turned(r, [(-.004, .0125), (.0025, .0125), (.0035, .0105)], 'touch', c + n * (RB - .001), n, 12, bore=[(.0035, .0055), (-.003, .0050)], bore_pid='slot', caps=(False, True), dens=1.4); return r
def ROD(px): return 326.5 - (px - 60) * .0755
def rodaxis(): a, b = Q(60, ROD(60)), Q(400, ROD(400)); d = a - b; return (0, *(d / np.linalg.norm(d)))
def ramrod():
    a, b = np.array([0, *Q(51, ROD(51))]), np.array([0, *Q(470, ROD(470))]); L = float(np.linalg.norm(a - b)); o = sh.Obj('Ramrod', at=tuple((a + b) / 2))
    sh.turned(o, [(0, .0165), (L - .120, .0232), (L - .062, .0236), (L - .058, .0278), (L - .050, .0278), (L - .046, .0240), (L - .038, .0270), (L - .024, .0420), (L - .012, .0510), (L - .002, .0515), (L, .0480)], 'rod', b, rodaxis(), 20, bore=[(L, .0260), (L - .014, .0150)], bore_pid='rodcup', mouth_pid='rod', dens=1.0, caps=(True, True), split=1); return o

# ── cock, frizzen, trigger ───────────────────────────────────────────────────
XC = .1155                                              # where the cock lies along the plate
def cock():
    c = Q(*COCK); o = sh.Obj('Hammer', at=(XC, *c), turns=RIGHT, degrees=50, rest='down')
    # the swan's neck, up from the round foot, back, and forward again under the lower jaw
    p = QS((777, 207), (784, 186), (792, 167), (794, 150), (787, 135), (773, 124), (752, 118.5), (722, 117.5)); k = 14; t = sh.by_turn(p, k, .8); q = sh.spline(p, t=t); th = np.interp(t, [0, .10, .35, .60, .80, 1], [.0300, .0260, .0195, .0190, .0150, .0085])
    x0 = np.interp(t, [0, .09, .22, .45, .75, 1], [XC + .0020, XC + .0032, XC + .0170, XC + .018, XC + .008, XC + .002]); w = np.interp(t, [0, .4, .65, .85, 1], [.0165, .0170, .0260, .0400, .0400]); sh.sweep(o, q, w, th, .006, 'cock', cx=x0, dens=1.4, crown=.0015)
    sh.turned(o, [(-.004, .0480), (.008, .0480), (.016, .0450), (.021, .0390)], 'cock', (XC, *c), RIGHT, 20, caps=(False, True), dens=1.4); sh.screw(o, (XC + .0205, *c), RIGHT, .0215, 60, 'slot', .0080, seg=14, dens=1.5)
    # the comb that keeps the upper jaw straight, curling back at its tip
    p = QS((776, 126), (780, 105), (778, 80), (773, 56), (778, 36)); k = 8; s = np.linspace(0, 1, k); sh.sweep(o, sh.spline(p, k), .0140, np.interp(s, [0, .3, .8, 1], [.0150, .0120, .0090, .0050]), .0035, 'cock', cx=XC + .003, dens=1.3)
    # the upper jaw, the leather, the flint, the screw with its ball
    J = sh.rounded([(-.0400, Q(771, 0)[0]), (.0400, Q(771, 0)[0]), (.0400, Q(727, 0)[0]), (.0240, Q(717, 0)[0]), (-.0240, Q(717, 0)[0]), (-.0400, Q(727, 0)[0])], (.012, .012, .02, .02, .02, .02), 3) + np.array([XC + .002, 0])
    zl, zh = Q(745, 109.5)[1], Q(745, 92.5)[1]; m = o.mark(); sh.prism(o, J, sh.through('z'), sh.soft_edge(zh, zh + .0200, .005, seg=1), 'jaw', dens=1.3)
    # a strip of leather folded round the back of the stone; the stone looks out of it at both sides and reaches nearly to the steel
    ya, yb, zf = Q(771, 0)[0], Q(723, 0)[0], (zl + zh) / 2 - .001; T_ = .0100
    sh.prism(o, sh.rounded([(ya, zl - .002), (yb - .003, zl - .002), (yb + .002, zf - T_ - .003), (yb - .002, zf - T_), (ya + .012, zf - T_), (ya + .012, zf + T_), (yb - .005, zf + T_), (yb, zf + T_ + .003), (yb - .004, zh + .002), (ya, zh + .002)], (.008, .002, .001, .001, .002, .002, .001, .001, .002, .008), 2), sh.through('x'), sh.soft_edge(XC + .002 - .0350, XC + .002 + .0350, .0015, seg=1), 'leather', dens=1.0)
    X = [-1, -.30, .45, 1]; F = []                                  # knapped: no two corners alike; thick in the jaws, two long flakes down to the edge
    for px, top, low, wide in ((764, (.0092, .0096, .0094, .0090), (-.0092, -.0094, -.0094, -.0090), .0315), (724, (.0092, .0118, .0106, .0088), (-.0096, -.0112, -.0104, -.0094), .0325), (715.5, (.0070, .0100, .0060, .0074), (-.0100, -.0120, -.0112, -.0092), .0315), (708, (.0014, .0040, .0022, .0010), (-.0088, -.0100, -.0096, -.0080), .0295), (702.5, (-.0050, -.0036, -.0046, -.0044), (-.0072, -.0070, -.0074, -.0066), .0270)):
        j = {724: (0, 0, 0, 0), 715.5: (.002, -.003, .004, -.002), 708: (-.003, .002, -.002, .003), 702.5: (-.004, .0015, -.0015, -.005)}.get(px, (0,) * 4); y = Q(px, 0)[0]
        F.append([(XC + .002 + X[i] * wide, y + j[i], zf + low[i]) for i in range(4)] + [(XC + .002 + X[i] * wide, y + j[i], zf + top[i]) for i in (3, 2, 1, 0)])
    I = sh.grid(o, F, 'flint', dens=1.5); sh.cap(o, I[-1], 'flint', FRONT, 1.0); sh.cap(o, I[0], 'flint', BACK, .3)
    yj = Q(748, 0)[0]; z = zh + .0185; sh.turned(o, [(-.004, .0200), (.004, .0200), (.007, .0150), (.018, .0135), (.022, .0210), (.038, .0255), (.052, .0215), (.059, .0110), (.065, .0070)], 'jawscrew', (XC + .002, yj, z), UP, 14, caps=(False, True), dens=1.4)
    sh.moved(o, m, sh.turn_about((XC, yj, zl), RIGHT, 4)); return o
def frizzen():
    c = Q(*PIV); o = sh.Obj('Frizzen', at=(XC, *c), turns=RIGHT, degrees=-55); z = AXIS + .0102; y0, y1 = Q(727, 0)[0], Q(683, 0)[0]
    # the lid over the pan
    sh.prism(o, sh.rounded([(.0785, y0), (.152, y0), (.164, (y0 + y1) / 2), (.156, y1), (.0785, y1)], (.004, .02, .02, .01, 0), 3), sh.through('z'), sh.soft_edge(z + .0008, z + .0200, .004, seg=1), 'frizzen', dens=1.3)
    # the plate the flint strikes: leaning a little forward, hollow toward the cock, rounded at the top
    p = np.array(QS((689, 168), (690.5, 145), (689.5, 118), (687, 92), (684, 66), (683, 39), (683.2, 34))); n = len(p); w = [.0400, .0410, .0430, .0420, .0370, .0240, .0150]; t = [.0190, .0165, .0150, .0140, .0120, .0080, .0050]; G = []
    for i in range(n):
        y, zz = p[i]; a, b, e = w[i], t[i], .0035; G.append([(XC + q, y + h + (.0035 * (1 - (q / .04) ** 2) if h < 0 else 0), zz) for q, h in ((-a, -b + e), (-a, b - e), (-a + e, b), (0, b + .003), (a - e, b), (a, b - e), (a, -b + e), (a - e, -b), (0, -b), (-a + e, -b))])
    I = sh.grid(o, G, 'steel', dens=1.35, parts=[(0, 6, 1.3), (6, 10, 1.5)]); sh.cap(o, I[-1], 'steel', UP, 1.0); sh.cap(o, I[0], 'steel', DOWN, .3)
    # its foot: from the lid forward to the pivot, with the toe that rides on the spring
    X = .1010 + .0125 + .0082; P = [Q(700, 158), Q(700, 171), Q(680, 178), Q(669, 188), Q(664, 201), Q(655, 202.5), Q(651, 195), Q(641, 190), Q(639, 178), Q(648, 170), Q(666, 163)]; sh.prism(o, sh.rounded(P, (.004, .01, .02, .01, .005, .005, .01, .02, .02, .02, .02), 2), sh.through('x'), sh.soft_edge(X, X + .0300, .004, seg=1), 'frizzen', dens=1.2)
    sh.screw(o, (X + .0295, *c), RIGHT, .0130, 15, 'slot', .0045, seg=10, dens=1.3); return o
def trigger():
    o = sh.Obj('Trigger', at=(0, *Q(800, 279)), turns=RIGHT, degrees=-14); p = QS((800, 274), (800.5, 292), (799, 308), (796, 319), (795, 329), (798.5, 336)); k = 10; s = np.linspace(0, 1, k); sh.sweep(o, sh.spline(p, k), np.interp(s, [0, .5, 1], [.0170, .0165, .0120]), np.interp(s, [0, .3, .8, 1], [.0170, .0125, .0090, .0065]), .0030, 'trigger', dens=1.3, crown=.0015); return o

def shape(folder=HERE):
    G = sh.begin(folder, NAME, CLASS); body(); barrel(); ramrod(); cock(); frizzen(); trigger(); return G
POINTS = dict(Grip=(0, 0, 0), Muzzle=(0, MUZ + .01, AXIS), Sight=(0, Q(751, 0)[0], AIM), Support=(0, float(Q(480, 300)[0]), float(Q(480, 311)[1]) - .20))
MORE, EXTRA = {}, {}
