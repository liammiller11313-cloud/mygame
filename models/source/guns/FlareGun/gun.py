"""gun.py: the shape of the FlareGun, the owner's orange signal pistol with its real parts on it. A prop for a video game: the outside, and what the tipped barrel lets one see.

Studs, 6.5 to a meter. Muzzle +Y, top +Z, right side +X, (0, 0, 0) = the middle of the closed hand. Everything seen from the side is written in the points of the owner's
own picture (1384 x 976, muzzle to the left): p(x, y) -> (y, z) in studs. So a number here can be looked up there.
Body (frame with guard, standing breech, pins) · Barrels (tube, rim, hinge lug, latch lug) · Flare (red case, brass head) · Hammer · Trigger · Grip (both plates, their screw)."""
import os, math
HERE = os.path.dirname(os.path.abspath(__file__))
import numpy as np, shape as sh
from onehand import casting
UP, DOWN, BACK, FRONT, RIGHT, LEFT = (0, 0, 1), (0, 0, -1), (0, -1, 0), (0, 1, 0), (1, 0, 0), (-1, 0, 0)
NAME, CLASS = 'FlareGun', 'Pistol'
Q, OX, OY = 1.5 / 1310, 1118.0, 590.0                         # a point of the picture in studs; the middle of the hand in it
Y = lambda x: (OX - x) * Q
Z = lambda y: (OY - y) * Q
p = lambda *a: np.array([(Y(x), Z(y)) for x, y in a])
side = lambda s: (lambda a, b, h: np.array([s * h, a, b]))
def tool(*build):
    t = sh.Obj('tool', loose=True)
    for q in build: q(t)
    return t
def arc(c, r, a0, a1, n): t = np.radians(np.linspace(a0, a1, n)); return [(c[0] + r * math.cos(q), c[1] - r * math.sin(q)) for q in t]          # in the picture: 0 is to the right, 90 up

# ── the numbers everything hangs on ──────────────────────────────────────────
BORE, RB, RI = Z(199), .1122, .0790                           # the barrel's middle, its radius, the way through it
REAR, FACE, MUZ = Y(672), Y(675), Y(36)                       # the barrel's end, the standing breech, the muzzle
HINGE = (297, 337)                                            # in the picture
FW, SW = .0680, .0400                                         # the frame, half as wide; the slot the lugs lie in
TIP = -40

# ── the frame: one casting with its guard and the bones of the grip ──────────
SLOPE = [(716, 112), (738, 150), (768, 193), (808, 233), (858, 262), (915, 281), (986, 294)]
def curve(n, *a): return [tuple(q) for q in sh.spline(np.array(a, float), n)]                                     # a soft line through points of the picture, in even steps, so that it catches the light evenly
STRAP = curve(24, (986, 294), (1062, 335), (1108, 374), (1162, 423), (1242, 513), (1300, 601), (1335, 680), (1345, 732), (1337, 790), (1301, 851), (1242, 906), (1180, 939), (1110, 952), (1064, 940), (1038, 908))
FRONTSTRAP = curve(17, (1033, 868), (1037, 760), (1029, 690), (1004, 626), (962, 591), (900, 576), (850, 586), (815, 612), (788, 645), (767, 667))
BOW = curve(15, (747, 679), (712, 685), (650, 685), (558, 683), (510, 657), (479, 604), (462, 524), (450, 486))
OUT = arc(HINGE, 45, 180, 90, 6) + [(330, 287), (690, 287), (690, 112)] + SLOPE[:-1] + STRAP + FRONTSTRAP + BOW + [(438, 472), (248, 472)]
OUTR = [0] * 6 + [.01, 0, .0135] + [.0130, .04, .04, .05, .05, .05] + [0] * (len(STRAP) + len(FRONTSTRAP) + len(BOW)) + [.012, .0140]
GUARD = [(490, 488), (774, 488), (776, 667), (556, 667), (492, 600)]
def body():
    b = sh.Obj('Body')
    def thin(q):
        x, y, z = q; g = sh.smooth(-z, -Z(486), -Z(540)) * sh.smooth(y, Y(850), Y(790)); t = sh.smooth(-y, -Y(800), -Y(940)); return np.array([x * (1 - .34 * g) * (1 - .30 * t), y, z])
    m = casting(b, sh.rounded(p(*OUT), OUTR, 3), [sh.rounded(p(*GUARD), (.050, .062, .072, .072, .060), 6), sh.circle(.0310, 16) + p((1108, 889))[0]], thin, 'frame', FW, lambda P: (P[:, 0] < Y(700)) & (P[:, 0] > Y(1000)) | (P[:, 1] < Z(470)) & (P[:, 0] > Y(1000)), [(.0100, -FW), (.0030, -FW + .0028), (0, -FW + .0100), (0, FW - .0100), (.0030, FW - .0028), (.0100, FW)]); cut = lambda *q: sh.carve(b, tool(*q), m)
    cut(lambda t: sh.turned(t, [(Y(673.5), .1206), (Y(621.5), .1206), (Y(620), .1140), (Y(100), .1140)], 'cradle', (0, 0, BORE), FRONT, 56, dens=.9))
    cut(lambda t: sh.prism(t, sh.rounded(p((200, 200), (640, 200), (640, 388), (330, 395), (297, 395), (280, 392), (262, 383), (248, 368), (200, 367)), (0, 0, .02, 0, 0, 0, 0, 0, 0), 3), sh.through('x'), [(0, -SW), (0, SW)], 'slotin', dens=.6))
    cut(lambda t: sh.prism(t, sh.rounded(p((700, 120), (700, 60), (918, 60), (918, 292), (948, 314), (948, 440), (735, 440), (735, 150)), (0, 0, 0, 0, .004, .02, 0, .01), 3), sh.through('x'), [(0, -.0235), (0, .0235)], 'slotin', dens=.5))
    cut(lambda t: sh.box(t, (-.0275, Y(766), Z(520)), (.0275, Y(648), Z(418)), 'slotin', .002, 'x', seg=1, dens=.5))
    # the standing breech: as round as the barrel, running out into the frame
    n = 40; G = []; a = np.arange(n) * 2 * np.pi / n + np.pi; zb = Z(294)
    for x, rx, top in ((675, .1095, 102.5), (677, .1120, 100.5), (700, .1120, 100.5), (706, .1090, 103), (718, .0985, 116), (736, .0850, 142), (756, .0715, 172), (780, .0600, 206)): zt = Z(top); zc = BORE if x < 710 else (zt + zb) / 2; G.append([(rx * math.sin(q), Y(x), zc + ((zt - zc) if math.cos(q) > 0 else (zc - zb)) * math.cos(q)) for q in a])
    m2 = b.mark(); I = sh.grid(b, G, 'breechring', dens=1.2, parts=[(0, n // 2, 1.2), (n // 2, n, 1.2)]); sh.cap(b, I[0], 'breech', FRONT, 1.1); sh.cap(b, I[-1], 'breechring', BACK, .2)
    sh.carve(b, tool(lambda t: sh.prism(t, p((712, 104), (712, 60), (999, 60), (999, 400), (734, 400), (734, 142)), sh.through('x'), [(0, -.0230), (0, .0230)], 'slotin', dens=.5)), m2)
    f = sh.look_frame((0, FACE, BORE), FRONT); sh.plate(b, sh.circle(.0230, 16), f, [(0, -.001), (.0010, .0014)], 'pinring', 1.4)
    for s in (1, -1):
        for (x, y), r_ in ((HINGE, .0200), ((642, 386), .0190), ((790, 386), .0190)): sh.plate(b, sh.circle(r_, 14), sh.look_frame((s * FW, *p((x, y))[0]), (s, 0, 0)), [(0, -.004), (0, .0016), (.0030, .0040), (.0085, .0050)], 'pin', 1.4)
    return b

# ── the barrel, with everything that tips with it ────────────────────────────
def barrel():
    r = sh.Obj('Barrels', at=(0, *p(HINGE)[0]), turns=RIGHT, degrees=TIP); c = (0, 0, BORE); L = -REAR
    line = [(Y(673) + .0, .0)] and [(REAR, .1150), (Y(669), .1190), (Y(630), .1190), (Y(625), .1155), (Y(622), RB), (Y(43), RB), (Y(37.5), .1092), (MUZ, .1030)]
    ring = [(REAR, .0935), (REAR + .0155, .0935), (REAR + .0155, .0815), (REAR + .470, .0815), (REAR + .490, RI), (Y(42), RI), (MUZ, .0850)]
    # one closed shell of revolution: outside, muzzle, the way through, chamber, and round to the back again
    n = 56; f = sh.look_frame(c, FRONT); a = np.arange(n) * 2 * np.pi / n - np.pi / 2; R = lambda q: [[f(-math.cos(w) * rr, math.sin(w) * rr, y) for w in a] for y, rr in q]
    sh.grid(r, R(line), ['rim'] * 4 + ['barrel'] * 3, dens=1.05, parts=[(0, n // 2, 1.05), (n // 2, n, 1.05)]); K = np.concatenate([R([(REAR, .1150)]), R(ring[:1])]); sh.grid(r, K, 'rimface', out=np.array(BACK), plane=(np.array(RIGHT), np.array(UP)), dens=1.3)
    sh.grid(r, R([(MUZ, .1030), (MUZ, .0850)]), 'crown', out=np.array(FRONT), plane=(np.array(RIGHT), np.array(UP)), dens=1.3); sh.grid(r, R(ring[:3]), 'recess', inward=True, dens=.9, plane=None); sh.grid(r, R(ring[2:5]), 'chamber', inward=True, dens=.5); sh.grid(r, R(ring[4:]), 'bore', inward=True, dens=.6)
    # the hinge lug in front, the latch lug behind
    w = SW - .0016; lug = p((242, 280), (242, 330)).tolist() + p(*arc(HINGE, 50, 200, 300, 7)).tolist() + p((345, 352), (372, 280)).tolist(); sh.prism(r, np.array(lug), sh.through('x'), sh.soft_edge(-w, w, .003, seg=1), 'lug', dens=.8)
    sh.prism(r, sh.rounded(p((556, 280), (560, 352), (580, 352), (584, 326), (598, 326), (602, 352), (626, 352), (628, 280)), (0, .004, .004, .006, .006, .004, .004, 0), 2), sh.through('x'), sh.soft_edge(-w * .72, w * .72, .003, seg=1), 'lug', dens=.8)
    # the steel key on its left, whose tongue lies over the breech's flank when it is shut
    T = p((652, 146), (667, 146), (667, 172), (695, 172), (695, 185), (695, 199), (667, 199), (667, 227), (652, 227), (652, 199), (652, 185), (652, 172))
    sh.prism(r, sh.rounded(T, (.004, .003, .003, .005, 0, .005, .003, .003, .004, 0, 0, 0), 2), lambda a, b, h: np.array([-math.sqrt((.1180 + h) ** 2 - (b - BORE) ** 2), a, b]), [(0, -.0045), (0, .0036), (.0022, .0058)], 'key', caps=(True, True), dens=1.5)
    return r
def flare():
    o = sh.Obj('Flare', at=(0, REAR, BORE), slides=BACK, far=.60); c = (0, 0, BORE); f = sh.look_frame((0, REAR, BORE), BACK); n = 32
    sh.turned(o, [(REAR + .0010, .0890), (REAR + .0030, .0915), (REAR + .0120, .0915), (REAR + .0138, .0785), (REAR + .1050, .0785), (REAR + .1062, .0762)], 'brass', c, FRONT, n, caps=(False, False), dens=1.1)
    sh.turned(o, [(REAR + .1062, .0770), (REAR + .4300, .0770), (REAR + .4400, .0735)], 'case', c, FRONT, n, bore=[(REAR + .4400, .0600), (REAR + .4320, .0560), (REAR + .4260, .0200)], bore_pid='wad', mouth_pid='case', caps=(False, True), dens=.9, bore_dens=1.0)
    a = np.arange(n) * 2 * np.pi / n + np.pi; R = lambda y, q: [f(q * math.cos(w), q * math.sin(w), y) for w in a]
    I = sh.grid(o, [R(-.0010, .0890), R(-.0010, .0340), R(-.0036, .0325), R(-.0036, .0270), R(-.0014, .0245)], ('head', 'head', 'primer', 'primer'), out=np.array(BACK), plane=(np.array(LEFT), np.array(UP)), dens=1.7); sh.cap(o, I[-1], 'primer', BACK, 1.7, (np.array(LEFT), np.array(UP))); return o

# ── the small moving ones ────────────────────────────────────────────────────
HP = (790, 386)
def hammer():
    o = sh.Obj('Hammer', at=(0, *p(HP)[0]), turns=RIGHT, degrees=34, rest='down')
    L = [(749, 300), (748, 163), (727, 122), (742, 112), (772, 104), (800, 96), (818, 118), (803, 142), (798, 168), (804, 198), (824, 224), (838, 239), (857, 261), (884, 281), (907, 307), (921, 336), (888, 366), (832, 408), (790, 414), (760, 398)]          # its foot is a round drum about the pin: it fills the slot behind it, down and cocked
    sh.prism(o, sh.rounded(p(*L), (.02, .03, .004, .01, .02, 0, 0, .02, .03, .03, .03, .010, .016, .05, .05, .01, .01, .01, .02, .02), 2), sh.through('x'), sh.soft_edge(-.0195, .0195, .0050), 'hammer', dens=1.2)
    k = 11; t = np.array([0, .14, .30, .46, .60, .70, .78, .86, .93, .975, 1]); a, b = p((790, 124))[0], p((875, 39))[0]; q = a + (b - a) * t[:, None]; ra = np.array([.0165, .0182, .0178, .0172, .0176, .0198, .0220, .0222, .0200, .0150, .0070]); rb = np.array([.0200, .0225, .0208, .0196, .0200, .0218, .0234, .0234, .0208, .0150, .0070])
    sh.tube(o, np.c_[np.zeros(k), q], rb, 'spur', sides=16, dens=1.6, flat=1.0, up=(1, 0, 0)); return o
def trigger():
    o = sh.Obj('Trigger', at=(0, *p((660, 400))[0]), turns=RIGHT, degrees=-7); q = sh.spline(p((676, 440), (693, 486), (719, 528), (733, 572), (725, 612), (702, 640), (672, 656)), 11); s = np.linspace(0, 1, 11)
    sh.sweep(o, q, np.interp(s, [0, .3, .8, 1], [.0210, .0240, .0245, .0190]), np.interp(s, [0, .25, .6, .9, 1], [.0260, .0205, .0142, .0088, .0050]), .0060, 'trigger', dens=1.4, crown=.0025); return o

PLATE = curve(20, (985, 309), (1056, 348), (1100, 386), (1152, 433), (1229, 521), (1287, 609), (1319, 685), (1328, 733), (1321, 785), (1288, 840), (1238, 888), (1204, 908)) + [(1178, 905), (1168, 880), (1150, 854), (1122, 843), (1098, 838), (1082, 818)] + curve(18, (1079, 780), (1077, 740), (1056, 662), (1016, 602), (962, 571), (916, 566), (874, 567), (851, 546), (843, 500), (846, 466), (870, 400), (918, 338), (958, 310))
PR = [0] * 20 + [.014, .012, .02, .03, .03, .02] + [0] * 18
SCREW = (1190, 613)
def grip():
    o = sh.Obj('Grip', at=(0, *p((1100, 640))[0])); L = sh.rounded(p(*PLATE), PR, 2); L = L[np.r_[True, np.linalg.norm(np.diff(L, axis=0), axis=1) > 4e-3]]
    for s in (1, -1): sh.prism(o, L, side(s), [(0, .0420), (0, .0640), (.0020, .0730), (.0060, .0810), (.0120, .0865), (.0185, .0890)], 'plate', dens=1.15, side_dens=.9); sh.screw(o, (s * .0885, *p(SCREW)[0]), (s, 0, 0), .0290, 35 if s > 0 else 110, 'slot', .0050, .0034, .0036, seg=20, dens=1.6)
    return o

def shape(folder=HERE):
    G = sh.begin(folder, NAME, CLASS); body(); barrel(); flare(); hammer(); trigger(); grip(); return G
f3 = lambda *a: [round(float(c), 4) for c in a]
POINTS = dict(Grip=(0, 0, 0), Muzzle=(0, Y(28), BORE), Sight=(0, Y(700), Z(0)), Support=(0, Y(620), Z(682) - .14), Breech=(0, REAR, BORE))
MORE = {}
EXTRA = {'Barrels': {'handle': f3(-.04, Y(170), Z(296) - .15)}, 'Flare': {'on': 'Barrels', 'handle': f3(-.3, REAR - .05, BORE - .228)}}
HIDDEN = ()
