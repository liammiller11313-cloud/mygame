"""gun.py: the shape of the Magnum357, the owner's big revolver with its real parts on it. A prop for a video game: the outside, and what an open cylinder lets one see.

Studs, 6.5 to a meter. Muzzle +Y, top +Z, right side +X, (0, 0, 0) = the middle of the closed hand. Everything seen from the side is written in the points of the owner's
own picture (1600 x 880, muzzle to the left): p(x, y) -> (y, z) in studs. So a number here can be looked up there.
Body (frame, guard, recoil shield, latch) · Barrel (rib, lug, crown) · SightFront · SightRear · Cylinder (with its crane) · Cartridges · Rod (with the star) · Loader · Hammer · Trigger · Grip."""
import os, math
HERE = os.path.dirname(os.path.abspath(__file__))
import numpy as np, shape as sh
from onehand import casting
UP, DOWN, BACK, FRONT, RIGHT, LEFT = (0, 0, 1), (0, 0, -1), (0, -1, 0), (0, 1, 0), (1, 0, 0), (-1, 0, 0)
NAME, CLASS = 'Magnum357', 'Pistol'
Q, OX, OY = 1.885 / 1510, 1362.0, 580.0                       # a point of the picture in studs; the middle of the hand in it
Y = lambda x: (OX - x) * Q
Z = lambda y: (OY - y) * Q
p = lambda *a: np.array([(Y(x), Z(y)) for x, y in a])
side = lambda s: (lambda a, b, h: np.array([s * h, a, b]))
def tool(*build):
    t = sh.Obj('tool', loose=True)
    for q in build: q(t)
    return t

# ── the numbers everything hangs on ──────────────────────────────────────────
FW = .0620                                                    # the frame, half as wide
BORE, AXIS = Z(172), Z(254); OFF = BORE - AXIS                # the barrel's middle, the cylinder's middle, how far a chamber lies from it
RC, RCH = .1520, .0345                                        # the cylinder; a chamber
C0, C1, FACE = Y(1060), Y(812), Y(1079)                       # the cylinder's back and front; the standing breech
PIN = (-.0450, Z(408))                                        # the crane's pin
RB = .0605                                                    # the barrel
SWING = 86
CH = [math.radians(90 + 60 * i) for i in range(6)]

# ── the frame ────────────────────────────────────────────────────────────────
OUT = [(716, 85), (1116, 87), (1134, 106), (1150, 144), (1172, 182), (1206, 211), (1250, 231), (1310, 250), (1352, 266), (1372, 286), (1386, 320), (1410, 400), (1440, 480), (1450, 640), (1350, 640), (1300, 545), (1210, 512), (1142, 520), (1128, 486), (1104, 460), (936, 460), (905, 466), (880, 461), (850, 455), (750, 455), (749, 402), (737, 366), (716, 286)]
OUTR = [0, .03, .03, .05, .05, .05, .05, .05, .03, .03, .03, .05, .05, 0, 0, .03, .03, 0, .02, .03, .03, .01, .03, .03, 0, .03, .05, 0]
def frame():
    b = sh.Obj('Body'); narrow = lambda q: np.array([q[0] * (1 - .16 * sh.smooth(-q[1], -Y(1170), -Y(1330))), q[1], q[2]])                      # it narrows toward the hand, softly: that is what the points inside its sides are for
    m = casting(b, sh.rounded(p(*OUT), OUTR, 2), [sh.rounded(p((805, 117), (1082, 117), (1082, 381), (805, 381)), .008, 3)], narrow, 'frame', FW, lambda P: P[:, 0] < Y(1135), [(.0180, -FW), (.0065, -FW + .0042), (0, -FW + .0150), (0, FW - .0150), (.0065, FW - .0042), (.0180, FW)], .0025, .058, .020, 'window', 1.1, .6, .8)
    cut = lambda *q: sh.carve(b, tool(*q), m)
    zt = Z(212); a = np.radians(np.linspace(20, -90, 7)); arc = [(PIN[0] + .0390 * math.cos(q), PIN[1] + .0390 * math.sin(q)) for q in a]
    cut(lambda t: sh.prism(t, np.array([(-.3, zt), (.0400, zt), (.0400, AXIS - .045)] + arc + [(-.3, PIN[1] - .0390)]), sh.through('y'), [(0, Y(806.5)), (0, Y(700))], 'window', dens=.6))                 # where the crane lies
    cut(lambda t: sh.prism(t, sh.rounded(p((1116, 172), (1160, 171), (1176, 150), (1190, 90), (1284, 90), (1284, 249), (1308, 262), (1308, 420), (1120, 420)), (.004, 0, 0, 0, 0, 0, 0, .02, .006), 3), sh.through('x'), [(0, -.0245), (0, .0245)], 'slotin', dens=.5))
    cut(lambda t: sh.box(t, (-.0190, Y(1106), Z(530)), (.0190, Y(996), Z(428)), 'slotin', .002, 'x', seg=1, dens=.5))                      # what the trigger hangs in
    # the recoil shield: as round as the cylinder, running out into the frame
    n = 24; G = []
    for x, r in ((1079, .1255), (1081, .1290), (1093, .1290), (1101, .1235), (1112, .1060), (1127, .0850), (1146, .0700), (1172, .0600)): G.append([(r * math.sin(q), Y(x), AXIS + r * math.cos(q) * (1 if math.cos(q) > 0 else .96)) for q in np.arange(n) * 2 * np.pi / n + np.pi])
    m2 = b.mark(); I = sh.grid(b, G, 'shield', dens=1.15, parts=[(0, n // 2, 1.15), (n // 2, n, 1.15)]); sh.cap(b, I[0], 'breech', FRONT, 1.0); sh.cap(b, I[-1], 'shield', BACK, .2)
    sh.carve(b, tool(lambda t: sh.prism(t, p((1115, 172), (1159, 170.5), (1175, 150), (1190, 100), (1420, 100), (1420, 381), (1119, 381)), sh.through('x'), [(0, -.0239), (0, .0239)], 'slotin', dens=.5)), m2)
    fz = lambda x, z, r, pid: sh.plate(b, sh.circle(r, 12), sh.look_frame((x, FACE, z), FRONT), [(0, -.001), (.0008, .0024)], pid, 1.3)
    fz(0, BORE, .0135, 'pinring'); fz(0, AXIS, .0150, 'pinring'); fz(0, BORE, .0060, 'slot') if False else None
    guard(b); fittings(b); return b
def guard(b):
    L = p((893, 446), (900, 492), (912, 538), (941, 577), (984, 598), (1031, 603), (1076, 594), (1109, 569), (1127, 534), (1133, 500), (1129, 470)); k = 16; t = sh.by_turn(L, k, .4); q = sh.spline(L, t=t)
    sh.sweep(b, q, np.interp(t, [0, .10, .3, .7, .92, 1], [.056, .044, .034, .032, .040, .050]), np.interp(t, [0, .10, .25, .5, .8, .92, 1], [.016, .0120, .0098, .0092, .0096, .0120, .016]), .0062, 'guard', dens=1.05, crown=.0012)
def fittings(b):
    # the latch, that is pushed to open the cylinder
    far = lambda y, z: math.sqrt(max(float(np.interp(-y, [-Y(1093), -Y(1150)], [.1335, .0940])) ** 2 - (z - AXIS) ** 2, 0))                      # it lies on the shield's rim, wide, and runs back to its button as a slim arm
    sh.prism(b, sh.rounded(p((1084.5, 198), (1093, 201), (1098, 219), (1112, 231), (1150, 233), (1150, 249), (1112, 251), (1098, 263), (1093, 281), (1084.5, 284)), (.004, .008, .012, .012, 0, 0, .012, .012, .008, .004), 2), lambda a, b, h: np.array([-(far(a, b) + h), a, b]), [(0, -.034), (0, .0005), (.0030, .0035)], 'latch', caps=(False, True), dens=1.3)
    sh.turned(b, [(.050, .0205), (.0935, .0222), (.0990, .0200), (.1015, .0140)], 'button', (0, Y(1152), Z(241)), LEFT, 18, caps=(False, True), dens=1.5)
    for s, x, y, r, a in ((-1, 1118, 372, .0165, 62), (1, 1118, 372, .0165, 20), (1, 888, 424, .0140, 118), (-1, 832, 418, .0135, 48)): sh.screw(b, (s * FW, Y(x), Z(y)), (s, 0, 0), r, a, 'slot', .0038, .0026, .0028, seg=12, dens=1.4)
    T = sh.Twins()
    for s, x, y, r in ((-1, 1074, 432, .0095), (1, 1074, 432, .0095), (1, 1150, 335, .0105), (-1, 1150, 338, .0105)):
        with T: sh.plate(b, sh.circle(r, 10), sh.look_frame((s * FW, Y(x), Z(y)), (s, 0, 0)), [(0, -.003), (r * .22, .0026)], 'pin', 1.2)

# ── the barrel: rib, tube and lug in one ─────────────────────────────────────
def section():
    """Half of it from the top down, then the other half: rib .024, tube, a waist, the lug."""
    a = np.radians(np.linspace(64, -52, 11)); h = [(.0185, Z(82)), (.0225, Z(85)), (.0225, Z(120))] + [(RB * math.cos(q), BORE + RB * math.sin(q)) for q in a] + [(.0410, Z(224)), (.0455, Z(233)), (.0480, Z(246)), (.0480, Z(262)), (.0440, Z(278)), (.0330, Z(289)), (.0180, Z(292.5))]
    return np.array(h + [(-x, z) for x, z in h[::-1]])
def barrel():
    r = sh.Obj('Barrel', at=(0, Y(716), BORE)); m = r.mark(); sh.prism(r, section(), sh.through('y'), [(0, Y(731)), (0, Y(62)), (.0055, Y(57))], 'barrel', [sh.Hole(sh.circle(.0400, 16) + (0, BORE), 0, .020, 'crown')], dens=1.0, longest=.30)
    cut = lambda *q: sh.carve(r, tool(*q), m)
    def slots(t):
        for a, c in ((138, 226), (364, 452), (590, 678)): sh.prism(t, sh.rounded(p((a, 95), (c, 95), (c, 111), (a, 111)), .0045, 3), sh.through('x'), [(0, -.2), (0, .2)], 'vent', dens=.9)
    cut(lambda t: sh.prism(t, p((717.5, 214), (790, 214), (790, 330), (717.5, 330)), sh.through('x'), [(0, -.2), (0, .2)], 'barrel', dens=.8)); cut(slots); cut(lambda t: sh.prism(t, p((88, 70), (88, 79), (50, 132), (20, 132), (20, 70)), sh.through('x'), [(0, -.2), (0, .2)], 'barrel', dens=1.0))
    cut(lambda t: sh.prism(t, np.r_[p((760, 225), (760, 271)), sh.rounded(p((640, 271), (503, 271), (503, 225), (640, 225)), (0, .025, .025, 0), 6)], sh.through('x'), [(0, -.2), (0, .0290)], 'rodway', dens=.9))
    c = (0, 0, BORE); sh.turned(r, [(Y(68), .0400), (Y(50), .0400), (Y(44), .0365)], 'crown', c, FRONT, 20, bore=[(Y(44), .0300), (Y(47), .0262), (Y(48) - .30, .0262)], mouth_pid='crown', caps=(False, True), dens=1.4, bore_dens=.5)
    sh.turned(r, [(Y(716), .0500), (Y(808.5), .0500), (Y(810), .0480)], 'cone', c, BACK, 20, dens=.7, caps=(False, True)) if False else sh.turned(r, [(-Y(790), .0480), (-Y(807.5), .0480), (-Y(809.5), .0455)], 'cone', c, BACK, 16, bore=[(-Y(809.5), .0330), (-Y(760), .0262)], dens=.8, caps=(False, True), mouth_pid='cone')
    return r
def sight_front():
    s = sh.Obj('SightFront', at=(0, Y(120), Z(82))); sh.prism(s, sh.rounded(p((86, 90), (86, 72), (94, 55), (108, 55), (158, 81), (162, 90)), (0, .006, .005, .003, .01, 0), 3), sh.through('x'), sh.soft_edge(-.0135, .0135, .0026, seg=1), 'sight', dens=1.3)
    a, b = np.array([0, *p((111, 56.4))[0]]), np.array([0, *p((155, 79.4))[0]]); d = b - a; n = np.array([0, d[2], -d[1]]) ; n = n if n[2] > 0 else -n; f = sh.look_frame((a + b) / 2, n, d); L = np.linalg.norm(d); sh.plate(s, sh.rect(.0190, L, .003, 2), f, [(0, -.004), (0, .0010), (.0016, .0026)], 'red', 1.8); return s
def sight_rear():
    s = sh.Obj('SightRear', at=(0, Y(1116), Z(80))); m = s.mark()
    sh.prism(s, sh.rounded(np.array([(-.0235, Y(945)), (.0235, Y(945)), (.0300, Y(1030)), (.0300, Y(1130)), (-.0300, Y(1130)), (-.0300, Y(1030))]), (.018, .018, .02, .003, .003, .02), 3), lambda a, b, h: np.array([a, b, Z(87) + h]), [(0, -.006), (0, .0070), (.0030, .0098)], 'sight', dens=1.3)          # the leaf let into the top strap
    sh.prism(s, sh.rounded(p((1062, 84), (1070, 72), (1128, 71), (1128, 86)), (0, .006, .002, 0), 3), sh.through('x'), sh.soft_edge(-.0265, .0265, .0030, seg=1), 'sight', dens=1.2)
    y0, y1 = Y(1133), Y(1108); zt, zn = Z(50), Z(67); L = np.array([(-.0530, Z(102)), (.0530, Z(102)), (.0530, zt), (.0125, zt), (.0125, zn), (-.0125, zn), (-.0125, zt), (-.0530, zt)])
    sh.prism(s, sh.rounded(L, (.004, .004, .009, 0, 0, 0, 0, .009), 3), lambda a, b, h: np.array([a, h - .10 * (b - zn), b]), sh.soft_edge(y0, y1, .0026, seg=1), 'sight', dens=1.5)
    for x in (.0125, -.0125): k = np.array([(x * 1.0 + np.sign(x) * .0014, zn + .001), (x + np.sign(x) * .0050, zn + .001), (x + np.sign(x) * .0050, zt - .003), (x + np.sign(x) * .0014, zt - .003)]); sh.plate(s, k, lambda a, b, h: np.array([a, y0 - h - .10 * (b - zn), b]), [(0, -.001), (.0004, .0007)], 'white', 1.6)
    sh.plate(s, sh.rect(.021, .0036, .0008, 2, (0, zn - .0048)), lambda a, b, h: np.array([a, y0 - h - .10 * (b - zn), b]), [(0, -.001), (.0004, .0007)], 'white', 1.6)
    sh.screw(s, (0, Y(1088), Z(72)), UP, .0145, 30, 'slot', .0030, .0026, .0020, seg=14, dens=1.4); sh.screw(s, (0, Y(978), Z(87) + .0090), UP, .0125, 75, 'slot', .0026, .0024, .0016, seg=14, dens=1.4); sh.screw(s, (.0530, Y(1120), Z(80)), RIGHT, .0130, 10, 'slot', .0080, .0024, .0030, seg=14, dens=1.4); return s

# ── the cylinder and what goes with it ───────────────────────────────────────
def cylinder():
    o = sh.Obj('Cylinder', at=(PIN[0], (C0 + C1) / 2, PIN[1]), turns=BACK, degrees=SWING); m = o.mark(); c = np.array([0, AXIS])
    sh.prism(o, sh.circle(RC, 42, math.pi / 42) + c, sh.through('y'), [(.0035, C0), (0, C0 + .0035), (0, C1 - .0130), (.0085, C1)], 'cylinder', [sh.Hole(sh.circle(RCH, 18) + c + OFF * np.array([math.cos(a), math.sin(a)]), 0, None, 'chamber', dens=.45) for a in CH], dens=1.1, longest=.34, side_dens=1.35)
    def flutes(t):
        for a in CH:
            a += math.pi / 6; q = np.array([math.cos(a), math.sin(a)]) * (RC + .0120) + c; sh.turned(t, [(Y(990), .0030), (Y(986), .0130), (Y(975), .0230), (Y(955), .0310), (Y(930), .0345), (Y(700), .0345)], 'flute', (q[0], 0, q[1]), FRONT, 12, dens=1.2)
    def notches(t, lead):
        for a in CH:
            a += math.radians(21); u, v = np.array([math.cos(a), math.sin(a)]), np.array([-math.sin(a), math.cos(a)])
            f = lambda x, y, h, u=u, v=v: np.array([*(c + u * (RC + h) + v * x), y])[[0, 2, 1]]
            if not lead: sh.prism(t, sh.rounded(np.array([(-.0075, Y(1040)), (.0075, Y(1040)), (.0075, Y(1012)), (-.0075, Y(1012))]), 0, 2), f, [(0, -.0085), (0, .02)], 'notch', dens=1.0)
            else: sh.prism(t, sh.rounded(np.array([(.0070, Y(1037)), (.0250, Y(1034)), (.0250, Y(1018)), (.0070, Y(1015))]), 0, 2), lambda x, y, h, f=f: f(x, y, h + .32 * (x - .0070)), [(0, -.0062), (0, .02)], 'notch', dens=1.0)
    sh.carve(o, tool(flutes), m); sh.carve(o, tool(lambda t: notches(t, False)), m); sh.carve(o, tool(lambda t: notches(t, True)), m)
    # the crane: an arm before the cylinder, its left side flush with the frame, round about its pin
    m3 = o.mark(); a = np.radians(np.linspace(-20, 92, 8)); top = [(.0355 * math.cos(q), AXIS + .0355 * math.sin(q)) for q in a]; b = np.radians(np.linspace(180 + 60, 360 + 12, 8)); low = [(PIN[0] + .0338 * math.cos(q), PIN[1] + .0338 * math.sin(q)) for q in b]
    L = np.array(top + [(-.0380, AXIS + .0360), (-.0560, AXIS + .0320), (-FW + .0004, AXIS + .0200), (-FW + .0004, PIN[1] - .0240)] + low); sh.prism(o, L, sh.through('y'), sh.soft_edge(Y(806), Y(720), .0035, seg=1), 'crane', dens=1.1); sh.moved(o, m3, lambda q: np.array([q[0], q[1] - max(0, np.interp(-q[2], [-Z(290), -Z(366), -Z(402), -Z(440)], [0, Y(720) - Y(736), Y(720) - Y(748), Y(720) - Y(749)])) * (q[1] > Y(760)), q[2]]))
    sh.turned(o, [(Y(815), .0520), (Y(808.5), .0520), (Y(807.5), .0385), (Y(805.5), .0385)], 'collar', (0, 0, AXIS), FRONT, 15, dens=.8, caps=(False, False)); return o
def cartridges():
    o = sh.Obj('Cartridges', at=(0, C0, AXIS)); T = sh.Twins()
    for a in CH:
        c = (OFF * math.cos(a), C0, AXIS + OFF * math.sin(a))
        with T:
            sh.turned(o, [(-.0115, .0362), (-.0100, .0388), (-.0010, .0388), (-.0004, .0318)], 'case', c, FRONT, 16, caps=(False, False), dens=1.2); w = -np.arange(16) * 2 * np.pi / 16 - np.pi / 2
            sh.cap(o, o.add([(c[0] + .0362 * math.cos(q), C0 - .0115, c[2] + .0362 * math.sin(q)) for q in w]), 'head', BACK, 1.6, (np.array(RIGHT), np.array(UP))); sh.plate(o, sh.circle(.0158, 12), sh.look_frame((c[0], C0 - .0115, c[2]), BACK), [(0, -.001), (.0016, .0011)], 'primer', 1.6)
            sh.turned(o, [(-.0004, .0312), (.196, .0310), (.252, .0286), (.291, .0190)], ('case', 'bullet', 'bullet'), c, FRONT, 10, caps=(False, True), dens=1.0)          # the bullets end just inside the cylinder's front, where one sees their noses
    return o
def rod():
    o = sh.Obj('Rod', at=(0, C0, AXIS), slides=BACK, far=.200); w = np.arange(36) * 2 * np.pi / 36 + math.pi / 36; r = np.full(36, .0900)
    for i, q in enumerate(w):
        d = np.linspace(.03, .09, 241); P = np.stack([d * math.cos(q), d * math.sin(q)], 1); hit = np.min([np.hypot(P[:, 0] - OFF * math.cos(a), P[:, 1] - OFF * math.sin(a)) for a in CH], 0) < .0402; r[i] = d[np.argmax(hit)] if hit.any() else .0900
    L = np.stack([r * np.cos(w), r * np.sin(w) + AXIS], 1); sh.prism(o, L, lambda a, b, h: np.array([a, C0 - h, b]), [(0, -.004), (.0010, .0062)], 'star', dens=1.4, caps=(True, True))
    k = 18; sh.turned(o, [(.004, .0270), (.0110, .0270), (.0122, .0255)], 'star', (0, C0, AXIS), BACK, k, flute=lambda q, y: 1.0 if (q + 10) % 60 < 30 else .74, dens=1.4, caps=(False, True)); sh.turned(o, [(.010, .0095), (.0150, .0095), (.0165, .0075)], 'smallpin', (0, C0, AXIS), BACK, 8, caps=(False, True), dens=1.2)
    sh.turned(o, [(C0, .0135), (Y(566), .0135)], 'rod', (0, 0, AXIS), FRONT, 14, dens=.8, caps=(False, False), split=1)
    sh.turned(o, [(Y(568), .0150), (Y(566), .0180), (Y(562), .0194), (Y(519), .0194), (Y(515), .0178), (Y(513.5), .0145)], 'rodhead', (0, 0, AXIS), FRONT, 14, dens=1.3); return o
def loader():
    """What six rounds are brought in: a black ring with six round bays, a knob behind it."""
    o = sh.Obj('Loader', at=(0, C0, AXIS), slides=BACK, far=.45); w = np.arange(30) * 2 * np.pi / 30; L = np.stack([(.1330 + .0075 * np.cos(6 * (w - CH[0]))) * np.cos(w), (.1330 + .0075 * np.cos(6 * (w - CH[0]))) * np.sin(w) + AXIS], 1); f = lambda a, b, h: np.array([a, C0 - h, b])
    sh.prism(o, L, f, [(0, .0150), (0, .0650), (.0060, .0740)], 'loader', dens=.8)
    sh.turned(o, [(.0700, .0420), (.0900, .0340), (.1080, .0340), (.1140, .0510), (.1600, .0510), (.1680, .0440)], 'knob', (0, C0, AXIS), BACK, 18, flute=lambda q, y: 1 - (.045 if (q % 40) < 19 and y > .11 else 0), caps=(False, True), dens=.9); return o

# ── the small moving ones ────────────────────────────────────────────────────
HP = (1150, 335)
def hammer():
    o = sh.Obj('Hammer', at=(0, Y(HP[0]), Z(HP[1])), turns=RIGHT, degrees=35, rest='down')
    L = [(1128, 330), (1121, 270), (1123, 198), (1137, 179), (1160, 173), (1184, 166), (1200, 158), (1207, 170), (1204, 184), (1214, 196), (1234, 203), (1251, 218), (1268, 246), (1289, 279), (1298, 308), (1262, 354), (1206, 372), (1150, 372)]          # its foot is a round drum about the pin and fills the slot behind it
    sh.prism(o, sh.rounded(p(*L), (.01, .02, .008, .02, .02, .02, .008, .004, .012, .02, .02, .012, .014, .02, .02, .02, .02, .01), 2), sh.through('x'), sh.soft_edge(-.0205, .0205, .0045, seg=1), 'hammer', dens=1.3)
    k = 9; q = sh.spline(p((1190, 184), (1196, 166), (1212, 152.5), (1236, 148), (1266, 157)), k); s = np.linspace(0, 1, k); sh.sweep(o, q, np.interp(s, [0, .3, .7, 1], [.0180, .0260, .0360, .0330]), np.interp(s, [0, .4, .8, 1], [.0130, .0085, .0055, .0040]), .0036, 'spur', dens=1.5, crown=.0015); return o
def trigger():
    o = sh.Obj('Trigger', at=(0, Y(1076), Z(438)), turns=RIGHT, degrees=-13)
    sh.prism(o, sh.rounded(p((1006, 440), (1006, 478), (1024, 494), (1060, 496), (1092, 482), (1100, 440)), (.004, .016, .01, .01, .015, .004), 3), sh.through('x'), sh.soft_edge(-.0165, .0165, .003, seg=1), 'trigger', dens=1.1)
    q = sh.spline(p((1022, 470), (1031, 500), (1035, 527), (1027, 553), (1011, 570), (994, 577)), 9); s = np.linspace(0, 1, 9); sh.sweep(o, q, np.interp(s, [0, .3, .8, 1], [.0200, .0255, .0255, .0190]), np.interp(s, [0, .25, .7, 1], [.0170, .0125, .0085, .0050]), .0048, 'trigger', dens=1.4, crown=.0022); return o

# ── the grip: rubber, three grooves for the fingers, wider at its foot ───────
#       front of it    back of it    half width, how square
RINGS = [((1302, 281), (1379, 285), .0600, 3.6), ((1299, 288), (1384, 293), .0680, 3.6), ((1307, 330), (1395, 336), .0715, 3.6), ((1302, 380), (1415, 384), .0745, 3.6), ((1272, 420), (1442, 428), .0765, 3.6), ((1212, 450), (1458, 462), .0785, 3.7), ((1160, 474), (1472, 484), .0800, 3.7), ((1138, 505), (1484, 510), .0810, 3.6), ((1142, 538), (1492, 530), .0815, 3.3),
         ((1189, 551), (1502, 554), .0820, 3.0), ((1221, 573), (1511, 580), .0825, 2.8), ((1235, 602), (1521, 607), .0830, 2.8), ((1239, 624), (1528, 628), .0835, 2.8), ((1239, 642), (1533, 646), .0842, 2.8), ((1254, 660), (1539, 667), .0850, 2.8), ((1280, 692), (1548, 700), .0865, 2.8), ((1285, 722), (1553, 730), .0885, 2.9), ((1280, 744), (1556, 752), .0903, 3.0), ((1279, 763), (1556, 771), .0917, 3.05), ((1289, 784), (1554, 788), .0925, 3.1), ((1307, 806), (1544, 812), .0925, 3.1), ((1321, 828), (1528, 832), .0890, 3.0), ((1337, 840), (1500, 843), .0780, 2.8)]
def grip():
    o = sh.Obj('Grip', at=(0, Y(1400), Z(540))); n = 18; a = np.arange(n) * 2 * np.pi / n + np.pi; G = []
    for F, B, w, e in RINGS:
        f, b = p(F, B); c, d = (f + b) / 2, (f - b) / 2; ca, sa = np.cos(a), np.sin(a); u = np.sign(ca) * np.abs(ca) ** (2 / e); v = np.sign(sa) * np.abs(sa) ** (2 / e); w_ = w * (1 - .10 * np.clip(u, 0, 1) ** 2)
        G.append([(w_[i] * v[i], *(c + d * u[i])) for i in range(n)])
    I = sh.grid(o, G, 'grip', dens=1.0, parts=[(0, n // 2, 1.0), (n // 2, n, 1.0)]); sh.cap(o, I[-1], 'gripfoot', DOWN, .7); sh.cap(o, I[0], 'grip', UP, 1.0); return o

def shape(folder=HERE):
    G = sh.begin(folder, NAME, CLASS); frame(); barrel(); sight_front(); sight_rear(); cylinder(); cartridges(); rod(); loader(); hammer(); trigger(); grip(); return G
f3 = lambda *a: [round(float(c), 4) for c in a]
POINTS = dict(Grip=(0, 0, 0), Muzzle=(0, Y(38), BORE), Sight=(0, Y(1120), Z(54)), Support=(0, Y(1010), Z(610) - .14), Breech=(0, C0, AXIS))
MORE = {}
EXTRA = {'Cylinder': {'spins': {'at': f3(0, C0, AXIS), 'about': [0, -1, 0], 'degrees': 60}, 'handle': f3(-RC - .075, (C0 + C1) / 2, AXIS - .02)}, 'Cartridges': {'on': 'Cylinder'}, 'Rod': {'on': 'Cylinder', 'handle': f3(-.34, 1.0, AXIS - .02)}, 'Loader': {'on': 'Cylinder', 'handle': f3(-.3, .06, AXIS - .077)}}
HIDDEN = ('Loader',)
