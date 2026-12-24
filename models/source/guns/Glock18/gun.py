"""gun.py: the shape of the Glock18, the owner's own select-fire pistol: a sand colored polymer frame with finger grooves under a slim gray slide. A prop for a video game: the outside, and what a moved piece lets one see.

Studs, 6.5 to a meter. Muzzle +Y, top +Z, right side +X. Everything below is written in the pixels of the owner's picture (ref/Glock18_color_side.png, muzzle to the left): px to the right, py down.
at(px, py) puts it where (0, 0, 0) is the middle of the closed hand; across the gun (x) is in studs at once.
Body (frame, guard, catches, locking block) · Barrel (chamber, recoil rod and spring) · Muzzle (the smooth cap on its end) · Slide (selector, extractor, back plate) · SightRear · SightFront · Trigger (with its safety blade) · Mag."""
import sys, os, math
HERE = os.path.dirname(os.path.abspath(__file__))
import numpy as np, shape as sh
import pistols
from pistols import hull, tool
UP, DOWN, BACK, FRONT, RIGHT, LEFT = (0, 0, 1), (0, 0, -1), (0, -1, 0), (0, 1, 0), (1, 0, 0), (-1, 0, 0)
NAME, CLASS = 'Glock18', 'Pistol'

# ── the numbers everything hangs on ──────────────────────────────────────────
S, HX, HY = 1.235 / 1178, 935., 478.                 # studs in a pixel; the pixel where the hand's middle lies
Y, Z = (lambda px: (HX - px) * S), (lambda py: (HY - py) * S)
def P(*q): return [(Y(a), Z(b)) for a, b in q]       # an outline from the picture into (y, z)
def at(px, py, x=0.0): return np.array([x, Y(px), Z(py)])
FW, RW, SW, GW = .0880, .0710, .0745, .0530          # half as wide: frame and grip, the rail in front, the slide, the trigger guard
BORE, ROD, BREECH, FAR = 131., 193., 700., .275      # rows of the barrel's and the rod's middle; the breech; how far the slide runs
LEAN = math.radians(22.0); D, F = np.array([-math.sin(LEAN), -math.cos(LEAN)]), np.array([math.cos(LEAN), -math.sin(LEAN)]); M0 = np.array([Y(806), Z(196)])
def mag_at(x, f, a): q = M0 + D * a + F * f; return np.array([x, q[0], q[1]])            # across, toward the front, down the magazine
side = lambda s: (lambda a, b, h: np.array([s * h, a, b]))
def bx(t, x0, x1, px0, px1, py0, py1, pid, bev=.002, axis='x', dens=.5, seg=1): sh.box(t, (x0, Y(px1), Z(py1)), (x1, Y(px0), Z(py0)), pid, bev, axis, seg=seg, dens=dens)

# ── the frame ────────────────────────────────────────────────────────────────
STRAP = lambda py: 752 + (py - 425) * .4566          # the front of the grip without its two finger ridges
FRONTS = [(425, 0), (452, 0), (478, 0), (494, 3), (506, 15), (515, 24), (523, 20), (533, 9), (546, 1), (566, 0), (583, 2), (594, 12), (603, 21), (611, 22), (619, 16), (628, 4), (642, 0), (664, 0), (686, 0), (700, 5)]
BACKS = [(1194, 703), (1184, 668), (1166, 627), (1144, 584), (1121, 545), (1098, 505), (1074, 456), (1052, 409), (1035, 372), (1022, 342), (1018, 318), (1021, 297), (1031, 275), (1048, 256), (1070, 247), (1094, 243), (1111, 240)]
def outline():
    """(outline, the same without ridges, how round) for every point, from the front of the rail along the underside, down the grip and up its back."""
    a = [(80, 180, .004), (81.5, 207, .008), (88, 233, .012), (101, 251, .014), (122, 262, .016), (152, 268, .018), (250, 273, .020), (400, 279, .020), (560, 287, .020), (655, 290, .022), (690, 298, .030), (709, 318, .034), (716, 348, .036), (718, 378, .038), (727, 402, .044), (741, 416, .050)]
    a = [(x, y, x, y, r) for x, y, r in a] + [(STRAP(y) - d, y, STRAP(y), y, .056) for y, d in FRONTS]
    a += [(x, y, x, y, r) for x, y, r in [(870, 716, .046), (870, 729, .034), (875, 737, .024), (892, 737.5, .012), (1000, 737.5, .008), (1130, 737.5, .008), (1181, 737.5, .014), (1192, 731, .026), (1198, 720, .040)]]
    a += [(x, y, x, y, r) for (x, y), r in zip(BACKS, [.052] * 9 + [.050, .048, .046, .044, .036, .026, .022, .026])]
    a += [(x, y, x, y, r) for x, y, r in [(1118, 234, .044), (1117, 222, .044), (1111, 200, .030), (1104, 197.5, .012), (1072, 197.5, .010), (1068, 194, .008), (1066, 178.5, .008), (900, 178.5, .010), (620, 178.5, .010), (300, 178.5, .010)]]
    a = np.array(a); return np.array(P(*a[:, :2])), np.array(P(*a[:, 2:4])), a[:, 4]
TANG = {(1094, 243): (1068, 230), (1111, 240): (1074, 226), (1118, 234): (1077, 222), (1117, 222): (1078, 217), (1111, 200): (1078, 212), (1104, 197.5): (1076, 208)}          # round behind, seen from above too: a hand's web lies there
def body():
    b = sh.Obj('Body'); m = b.mark(); L0, Ls, r = outline(); L1 = Ls + sh.inward_normals(Ls) * r[:, None]; K = len(L0)
    for (a, c), q in TANG.items(): k = int(np.argmin(np.hypot(L0[:, 0] - Y(a), L0[:, 1] - Z(c)))); L1[k] = P(q)[0]
    k1, k2 = 16, 16 + len(FRONTS) + 5
    hull(b, L0, L1, FW, r, 'frame', 3, [(0, k1), (k1, k2), (k2, k2 + 8), (k2 + 8, k2 + 22), (k2 + 22, K)], 1.0, 1.0)
    cut = lambda *q: sh.carve(b, tool(*q), m)
    for s in (1, -1): cut(lambda t: sh.prism(t, sh.rounded(P((40, 150), (352, 150), (352, 300), (40, 300)), 0), side(s), [(0, RW), (0, .2)], 'rail', dens=1.0))                       # the rail in front is narrower than the frame behind it: a step
    for s in (1, -1): cut(lambda t: sh.prism(t, np.array(P((40, 212.), (330, 212.), (330, 225.5), (40, 225.5))), side(s), [(0, RW - .0125), (0, .2)], 'rail', dens=.8))
    cut(lambda t: sh.prism(t, np.array(P((206, 257), (228, 257), (232, 320), (201, 320))), sh.through('x'), [(0, -.2), (0, .2)], 'rail', dens=.8))                                      # its one cross slot
    cut(lambda t: bx(t, -.0625, .0625, 40, 1200, 120, 195, 'inside', .001, 'z', .5)); cut(lambda t: bx(t, -.0420, .0420, 95, 548, 160, 212, 'inside', .010, 'y', .4)); cut(lambda t: sh.turned(t, [(Y(450), .0292), (Y(40), .0292)], 'inside', (0, 0, Z(ROD)), FRONT, 18, dens=.5))
    cut(lambda t: well(t, .0070)); cut(lambda t: bx(t, -.0300, .0300, 636, 752, 236, 404, 'inside', .004, 'x', .5)); cut(lambda t: bx(t, -.0200, .0200, 930, 1052, 150, 236, 'inside', .003, 'z', .4))
    cut(lambda t: sh.prism(t, sh.rounded(np.array([(-.032, Y(1148)), (.032, Y(1148)), (.032, Y(1178)), (-.032, Y(1178))])[::-1], .012, 3), lambda x, y, h: np.array([x, y + h * .42, Z(737.5) + h]), [(0, -.05), (0, .10)], 'inside', dens=.5))        # the hollow behind the magazine, seen from below
    for s in (1, -1):                                                                                                                                                                    # where a thumb lies, pressed in; and the bed of the slide lock
        cut(lambda t: sh.prism(t, sh.rounded(P((768, 300), (782, 288), (884, 288), (905, 304), (897, 338), (868, 349), (790, 349), (770, 338)), (.012, .014, .02, .014, .02, .02, .014, .012), 3), side(s), [(.0115, FW - .0062), (.0060, FW - .0052), (.0010, FW - .0010), (-.0040, FW + .003)], 'frame', dens=1.0))
        cut(lambda t: sh.prism(t, sh.rounded(P((506, 160), (556, 160), (556, 208), (547, 217), (515, 217), (506, 208)), (0, 0, .006, .006, .006, .006), 2), side(s), [(.0020, FW - .0190), (0, FW - .0170), (-.0025, FW + .003)], 'frame', dens=1.0))
    guard(b); fittings(b); return b
def well(t, more=0.0): sh.prism(t, sh.rect(.120 + 2 * more, .208 + 2 * more, .028, 3), mag_at, [(0, -.09), (0, .80)], 'well', dens=.35)
def guard(b):
    m = b.mark()
    O = P((438, 262), (443, 288), (451, 312), (452.5, 384), (448, 397), (436, 420), (468, 437.5), (540, 441.5), (700, 446.5), (714, 443), (757, 420), (752, 380), (742, 330), (742, 262)); H = P((508, 312), (511, 299), (524, 287), (560, 283), (690, 283), (712, 292), (724, 330), (726, 372), (712, 398), (684, 406), (640, 408.5), (538, 408.5), (524, 403), (511, 386), (508, 370))
    sh.prism(b, sh.rounded(O, (0, .020, .02, .016, .020, .0135, .03, .05, .02, .012, .0, 0, 0, 0), 3), sh.through('x'), [(.0140, -GW), (.0040, -GW + .0045), (0, -GW + .0140), (0, GW - .0140), (.0040, GW - .0045), (.0140, GW)], 'guard', [sh.Hole(sh.rounded(H, .010, 2), .0100, dens=1.0)], 1.1)
    sh.carve(b, tool(lambda t: bx(t, -.0325, .0325, 688, 748, 201, 366, 'inside', .003, 'x', .5)), m)

def fittings(b):
    T = sh.Twins(); f = side(-1)
    # left: the slide stop: a stamped arm let into the frame's top edge, its thumb piece turned out
    sh.prism(b, sh.rounded(P((652, 181), (734, 181), (734, 198), (740, 208), (782, 208), (788, 201), (788, 181), (806, 179), (806, 176), (652, 176)), (.002, 0, .004, .006, .006, .006, .002, 0, 0, 0), 2), f, [(0, FW - .010), (0, FW + .0030), (.0025, FW + .0052)], 'lever', caps=(False, True), dens=1.3)
    sh.serrations(b, lambda a, z, h: np.array([-(FW + .0050 + h), Y(784) + a, Z(206) + z]), .0460, .0200, 5, 'lever', .0085, dens=1.3)
    # both: the slide lock's little ribbed bar in its bed
    for s in (1, -1): sh.prism(b, sh.rounded(P((519, 188), (545, 188), (545, 205), (519, 205)), .002, 2), side(s), [(0, FW - .024), (0, FW - .0085), (.0022, FW - .0060)], 'lever', caps=(False, True), dens=1.2); sh.serrations(b, lambda a, z, h, s=s: np.array([s * (FW - .0062 + h), Y(543.5) + a, Z(203) + z]), .0240, .0136, 4, 'lever', .0028, dens=1.2)
    # the magazine's catch: a leaning button on the left, its flat end on the right
    q = P((731, 369), (752, 360), (768, 397), (747, 409)); sh.prism(b, sh.rounded(q, .0035, 2), f, [(0, FW - .024), (0, FW + .0070), (.0035, FW + .0105)], 'button', caps=(False, True), dens=1.4); sh.prism(b, sh.rounded(P((751, 370), (770, 361), (783, 390), (764, 399)), .0035, 2), side(1), [(0, FW - .024), (0, FW - .0010), (.0030, FW + .0020)], 'button', caps=(False, True), dens=1.0)
    for s in (1, -1):
        for px, py, r in ((661, 232, .0122), (697, 262, .0140), (985, 322, .0105)):
            with T: sh.plate(b, sh.circle(r, 14), sh.look_frame((s * FW, Y(px), Z(py)), (s, 0, 0)), [(0, -.0120), (0, .0006), (.0022, .0022)], 'pin', 1.2)
    # what the open slide shows: the steel locking block, the rails, the ejector, the trigger's bar
    sh.prism(b, sh.rounded(P((566, 195.8), (700, 195.8), (690, 226), (566, 226)), .004, 2), sh.through('x'), sh.soft_edge(-.0610, .0610, .003, seg=1), 'block', dens=.6)
    for s in (1, -1):
        for a, c in ((925, 1050), (362, 420)): sh.prism(b, np.array([(min(s * .0600, s * .070), Z(188)), (max(s * .0600, s * .070), Z(188)), (max(s * .0600, s * .070), Z(181)), (min(s * .0600, s * .070), Z(181))]), sh.through('y'), [(0, Y(c)), (0, Y(a))], 'block', dens=.6)
    sh.prism(b, sh.rounded(P((912, 200), (912, 166), (926, 158), (944, 166), (956, 200)), .003, 2), side(-1), sh.soft_edge(.0280, .0380, .002, seg=1), 'block', dens=.8)
    sh.prism(b, sh.rounded(P((740, 192), (920, 192), (990, 186), (990, 200), (740, 206)), .003, 2), side(1), sh.soft_edge(.0660, .0720, .001, seg=1), 'block', dens=.6)
    # the plate with the number, under the rail
    sh.prism(b, sh.rounded(np.array([(-.030, Y(330)), (.030, Y(330)), (.030, Y(262)), (-.030, Y(262))]), .006, 2), lambda x, y, h: np.array([x, y, Z(273 + (HX - y / S - 250) * .04) - h]), [(0, -.004), (0, .0010), (.0014, .0022)], 'plate', dens=1.2)

# ── the barrel ───────────────────────────────────────────────────────────────
def barrel():
    r = sh.Obj('Barrel', at=at(BREECH, BORE)); c = (0, 0, Z(BORE))
    # the chamber: a square block that fills the port, a round hole in its back
    sh.prism(r, sh.rounded([(-.0480, Z(172)), (.0480, Z(172)), (.0480, Z(97)), (.0400, Z(88)), (-.0400, Z(88)), (-.0480, Z(97))], (.004, .004, .005, .006, .006, .005), 2), sh.through('y'), [(.0020, Y(BREECH)), (0, Y(BREECH) + .0020), (0, Y(556)), (.0090, Y(545))], 'chamber', [], 1.2)
    sh.turned(r, [(0, .0355), (.0030, .0350)], 'chamber', at(BREECH, BORE), BACK, 20, bore=[(.0030, .0300), (.0005, .0290)], caps=(False, True), mouth_pid='breech', bore_pid='chamberbore'); sh.cap(r, r.add([at(BREECH, BORE) + np.array([x, -.0016, z]) for x, z in sh.circle(.0300, 20)]), 'chamberbore', BACK, .8)
    sh.turned(r, [(Y(552), .0365), (Y(530), .0350), (Y(82), .0350), (Y(48), .0350)], 'barrel', c, FRONT, 24, caps=(False, True), dens=1.0)
    sh.prism(r, sh.rounded(P((575, 165), (690, 165), (676, 214), (640, 214), (622, 196), (575, 196)), .004, 2), sh.through('x'), sh.soft_edge(-.0380, .0380, .003, seg=1), 'block', dens=.7)
    c = (0, 0, Z(ROD)); sh.turned(r, [(Y(545), .0188), (Y(110), .0188)], 'spring', c, FRONT, 16, dens=.8); sh.turned(r, [(Y(113.5), .0200), (Y(80), .0200), (Y(77), .0180)], 'rod', c, FRONT, 18, bore=[(Y(77), .0100), (Y(82), .0090)], bore_pid='slot', dens=.9, mouth_pid='rod'); return r
def muzzle():
    """The smooth steel cap that covers the barrel's thread: the pale round end that stands out."""
    o = sh.Obj('Muzzle', at=at(80, BORE)); c = (0, 0, Z(BORE)); a = [(Y(86), .0350), (Y(84), .0374), (Y(47), .0374)] + [(Y(47) + .0215 * math.sin(t), .0374 - .0105 * (1 - math.cos(t))) for t in np.radians((22, 45, 67, 90))]
    k = [(Y(47) + .0215, .0250), (Y(47) + .0190, .0222), (Y(47) - .085, .0218)]
    sh.turned(o, a, 'cap', c, FRONT, 24, bore=k, mouth_pid='crown', dens=1.3); return o

# ── the slide ────────────────────────────────────────────────────────────────
TOPZ = 72.5
def slide():
    s = sh.Obj('Slide', at=at(BREECH, BORE), slides=BACK, far=FAR); m = s.mark(); K = [(-SW, Z(194)), (SW, Z(194)), (SW, Z(98)), (.0510, Z(TOPZ)), (-.0510, Z(TOPZ)), (-SW, Z(98))]
    sh.prism(s, sh.rounded(K, (.005, .005, .012, .010, .010, .012), 3), sh.through('y'), [(.0035, Y(1110)), (0, Y(1106.5)), (0, Y(82)), (.0035, Y(78.5))], 'slide', longest=.30, side_dens=1.15, dens=1.2)
    cut = lambda *q: sh.carve(s, tool(*q), m)
    for q in (1, -1): cut(lambda t: bx(t, min(q * .0580, q * .2), max(q * .0580, q * .2), 40, 1071, 177.3, 240, 'channel', .0008, 'x', .5)); cut(lambda t: sh.prism(t, np.array([(q * .0746, Y(112)), (q * .2, Y(112)), (q * .2, Y(60)), (q * .0580, Y(60))])[::q], sh.through('z'), [(0, Z(230)), (0, Z(40))], 'slide', dens=1.0))
    cut(lambda t: sh.prism(t, sh.rounded(P((1050, 20), (1050, 77), (1076, 91), (1096, 103), (1107, 119), (1112, 145), (1150, 145), (1150, 20)), (0, .01, .03, .02, .02, .02, 0, 0), 3), sh.through('x'), [(0, -.2), (0, .2)], 'slide', dens=1.2))      # its back end falls away
    cut(lambda t: sh.prism(t, sh.rounded(P((60, 20), (60, 100), (79, 92), (84, 80), (98, 68), (110, 20)), (0, 0, .006, .012, 0, 0), 3), sh.through('x'), [(0, -.2), (0, .2)], 'slide', dens=1.0))
    cut(lambda t: bx(t, -.0530, .0530, 112, BREECH, 84.5, 240, 'channel', .004, 'y', .5)); cut(lambda t: sh.turned(t, [(Y(200), .0410), (Y(86), .0410), (Y(74), .0440)], 'channel', (0, 0, Z(BORE)), FRONT, 26, dens=.6))
    cut(lambda t: bx(t, -.0200, .0200, 690, 1040, 150, 240, 'channel', .003, 'y', .4)); cut(lambda t: bx(t, -.0345, .0345, 690, 916, 146, 240, 'channel', .003, 'y', .4)); cut(lambda t: bx(t, -.0530, .0530, 690, 1090, 183, 240, 'channel', .001, 'y', .4)); cut(lambda t: bx(t, -.0430, .0430, 690, 925, 168, 240, 'channel', .001, 'y', .4)); cut(lambda t: bx(t, -.0420, -.0250, 690, 1100, 153, 240, 'channel', .001, 'y', .4))
    cut(lambda t: sh.prism(t, sh.rounded(P((549, 20), (549, 124), (556, 131), (694, 131), (BREECH + .6, 124), (BREECH + .6, 20)), (0, .004, .004, .004, .002, 0), 3), sh.through('x'), [(0, -.0440), (0, .2)], 'portcut', dens=1.0))
    for q in (1, -1): f0 = 903 if q > 0 else LEFT0; cut(lambda t: sh.prism(t, sh.rounded(P((f0, 98), (1052, 98), (1052, 170), (f0, 170)), .004, 2), side(q), [(0, SW - .0058), (0, .2)], 'serrbed', dens=1.0))       # the serrations lie IN the slide, their tops level with it
    cut(lambda t: bx(t, -.030, .030, 40, 100, 170, 240, 'channel', .001, 'y', .4))
    cut(lambda t: sh.prism(t, sh.rounded(P((826, 100), (826, 172), (900, 173), (968, 162), (984, 151), (988, 131), (984, 111), (968, 101), (900, 97.5)), (.008, .008, .02, .02, .02, .02, .02, .02, .02), 2), side(-1), [(.0014, SW - .0030), (0, SW - .0018), (-.0030, SW + .003)], 'selbed', dens=1.3))      # the shallow bed the selector swings in
    # under the muzzle: the round housing that closes the recoil spring in, deep between the frame's walls
    sh.turned(s, [(Y(148), .0275), (Y(83), .0275), (Y(80.5), .0258)], 'housing', (0, 0, Z(ROD)), FRONT, 20, bore=[(Y(80.5), .0244), (Y(86), .0236), (Y(140), .0236)], dens=.9)
    for q in (1, -1):
        lo, hi = Z(168.5), Z(99.5); n, long = (10, 145) if q > 0 else (4, 1048 - LEFT0); sh.serrations(s, lambda a, z, h: np.array([q * (SW - .0058 + h), Y(1050) + a, lo + z]), long * S, hi - lo, n, 'serr', .0058, dens=1.0, flat=.42, soft=.003)
    selector(s)
    sh.prism(s, sh.rounded(P((703, 116), (758, 116), (764, 121), (764, 129), (703, 129)), .002, 2), side(1), [(0, SW - .004), (0, SW + .0014), (.0016, SW + .0028)], 'extractor', caps=(False, True), dens=1.3)
    # the plate that closes the back
    f = sh.look_frame((0, Y(1110), Z(150)), BACK); sh.prism(s, sh.rounded([(-.0480, Z(189) - Z(150)), (.0480, Z(189) - Z(150)), (.0480, Z(135) - Z(150)), (.0360, Z(123) - Z(150)), (-.0360, Z(123) - Z(150)), (-.0480, Z(135) - Z(150))], (.004, .004, .010, .010, .010, .010), 3), f, [(0, -.0060), (0, .0012), (.0020, .0028)], 'backplate', caps=(False, True), dens=1.4)
    sh.prism(s, sh.rounded([(-.0150, -.0300), (.0150, -.0300), (.0150, .0060), (-.0150, .0060)], .004, 2), f, [(0, .0008), (0, .0042), (.0016, .0054)], 'backplate', caps=(False, True), dens=1.4); return s
SEL, LEFT0 = (966., 131.), 994.                      # the selector's pin; behind it, on the left, stand the last four serrations, whole and to themselves
def selector(s):
    """The third thing on this pistol that no other of its kind has: a ribbed lever on a round disc, left at the back. It points down and forward, at the two dots: automatic."""
    f = side(-1)
    c = (-SW, Y(SEL[0]), Z(SEL[1])); sh.turned(s, [(-.004, .0212), (.0070, .0212), (.0092, .0188)], 'selector', c, LEFT, 22, caps=(False, True), dens=1.5)
    d = np.array([Y(SEL[0] - 98) - Y(SEL[0]), Z(155) - Z(SEL[1])]); L = np.linalg.norm(d); d /= L; n = np.array([-d[1], d[0]]); g = lambda a, b, h: np.array([-(SW + h), *(np.array([Y(SEL[0]), Z(SEL[1])]) + d * a + n * b)])
    sh.prism(s, sh.rounded([(.005, -.0125), (L - .006, -.0088), (L, -.004), (L, .006), (L - .006, .0092), (.005, .0135)], (0, .004, .003, .003, .004, 0), 2), g, [(0, -.004), (0, .0078), (.0022, .0104)], 'selector', caps=(False, True), dens=1.5)
    sh.serrations(s, lambda a, b, h: g(L - .036 + a, -.0075 + b, .0100 + h), .032, .0150, 5, 'selector', .0042, dens=1.4)
    sh.plate(s, sh.circle(.0068, 10), sh.look_frame((-(SW + .0092), *c[1:]), LEFT), [(0, -.001), (.0006, .0010)], 'pin', 1.2)

# ── the sights ───────────────────────────────────────────────────────────────
def sight_rear():
    s = sh.Obj('SightRear', at=at(BREECH, BORE), slides=BACK, far=FAR); m = s.mark(); w = lambda b: .0520 - .35 * max(b - Z(62), 0)
    sh.prism(s, sh.rounded(P((979, 75.5), (980, 50), (985, 38), (1036, 36.5), (1042, 46), (1050, 47.5), (1056, 56), (1066, 87)), (0, .012, .008, .008, .003, .006, .01, 0), 3), lambda a, b, h: np.array([h * w(b) / .0520, a, b]), sh.soft_edge(-.0520, .0520, .0040), 'sight', dens=1.5)
    sh.carve(s, tool(lambda t: bx(t, -.0130, .0130, 940, 1100, 0, 57, 'sight', .001, 'y', 1.2)), m); return s
def sight_front():
    s = sh.Obj('SightFront', at=at(BREECH, BORE), slides=BACK, far=FAR)
    sh.prism(s, sh.rounded(P((119, 75), (120, 40), (166, 38.5), (178, 46), (191, 75)), (0, .003, .010, .012, 0), 3), lambda a, b, h: np.array([h * (1 + 1.6 * max(Z(52) - b, 0) / .03 * .25), a, b]), sh.soft_edge(-.0125, .0125, .0026, seg=1), 'sight', dens=1.3)
    a, b = np.array([Y(191), Z(75)]), np.array([Y(178), Z(46)]); d = b - a; n = np.array([0, -d[1], d[0]]); n = n if n[1] < 0 else -n; c = b * .80 + a * .20; sh.plate(s, sh.circle(.0088, 12), sh.look_frame((0, *c), n), [(0, -.001), (.0006, .0012)], 'dot', 2.0); return s

# ── the small moving ones ────────────────────────────────────────────────────
TP = (697., 262.)
def trigger():
    o = sh.Obj('Trigger', at=at(*TP), turns=RIGHT, degrees=-7); m = o.mark()
    fr = P((652, 252), (640, 290), (645.5, 312), (648.5, 335), (648, 355), (643, 372), (635, 386), (629, 394)); bk = P((634, 398.5), (651, 401), (672, 398), (692, 389), (704, 368), (707, 345), (701, 322), (690, 300), (686, 252))
    sh.prism(o, sh.rounded(fr + bk, (0, .01, .02, .02, .02, .02, .02, .003, .004, .012, .02, .02, .02, .02, .02, .02, 0), 2), sh.through('x'), [(.0075, -.0250), (0, -.0185), (0, .0185), (.0075, .0250)], 'trigger', dens=1.4)
    sh.carve(o, tool(lambda t: sh.prism(t, sh.rounded(P((600, 296), (657, 296), (662, 330), (658, 366), (648, 384), (600, 384)), 0), sh.through('x'), sh.soft_edge(-.0082, .0082, .001, seg=1), 'trigger', dens=.8)), m)
    sh.prism(o, sh.rounded(P((652, 293), (638.5, 300), (638.5, 314), (641, 334), (640.5, 352), (636, 370), (631, 381), (646, 386), (660, 366), (664, 330)), (.004, .006, .02, .02, .02, .02, .004, .004, .02, .02), 2), sh.through('x'), sh.soft_edge(-.0058, .0058, .0022, seg=1), 'blade', dens=1.5); return o

def magazine():
    g = sh.Obj('Mag', at=tuple(mag_at(0, 0, 0)), slides=(0, *D), far=.80); pistols.magazine(g, mag_at, LEAN, .0600, .1040, (Z(196) - Z(738.5)) / math.cos(LEAN), (Y(890), Z(189)))
    # the foot: level with the grip, sloping up at its front so that a thumb can pull it
    L = P((906, 738.5), (916, 744), (942, 757), (1170, 757), (1188, 749), (1199, 738.5)); sh.prism(g, sh.rounded(L, (.003, .012, .012, .012, .012, .006), 3), sh.through('x'), [(.0055, -.0800), (.0017, -.0780), (0, -.0735), (0, .0735), (.0017, .0780), (.0055, .0800)], 'magfoot', dens=1.0)
    return g

def shape(folder=HERE):
    G = sh.begin(folder, NAME, CLASS); body(); barrel(); muzzle(); slide(); sight_rear(); sight_front(); trigger(); magazine(); return G
t3 = lambda p: tuple(round(float(q), 5) for q in p)
POINTS = dict(Grip=(0, 0, 0), Muzzle=t3(at(18, BORE)), Sight=t3(at(1010, 32)), Support=t3(at(770, 520)))
MORE = {}
EXTRA = {'SightRear': {'on': 'Slide'}, 'SightFront': {'on': 'Slide'}}
