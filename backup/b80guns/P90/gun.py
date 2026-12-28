"""gun.py: the shape of the P90, the short submachine gun with the clear magazine lying on top of it. A prop for a video game: the outside, and what a moved piece lets one see.

Studs, 5.9 to a meter, muzzle +Y, top +Z, right side +X, (0, 0, 0) = the middle of the closed hand. Every place is written in millimeters from the butt (forward) and from the lowest
point of the grip (up), as one reads them off a side view: X() and Z() make studs of them.
Body (the molded shell with both holes, the metal upper with the slots, butt pad, catches, selector, chute) · Barrel (with its flash hider) · Mag (clear, on top) · Bolt (a handle on each side) · Trigger · Sight (arch and ring)."""
import math
import numpy as np, shape as sh, ar15 as ar
from poly import nub, flat_pin, plate, pocket, bars, NUBS
UP, DOWN, BACK, FRONT, RIGHT, LEFT = (0, 0, 1), (0, 0, -1), (0, -1, 0), (0, 1, 0), (1, 0, 0), (-1, 0, 0)
NAME, CLASS = 'P90', 'SMG'; A = lambda *q: np.asarray(q, float); side = ar.side; cut = ar.cut; R = sh.rounded; edge = sh.soft_edge; K = .0059
X = lambda x: (np.asarray(x, float) - 271) * K       # along the gun
Z = lambda z: (np.asarray(z, float) - 64) * K        # up
def mm(P): P = A(*P); return np.stack([X(P[:, 0]), Z(P[:, 1])], 1)
def rmm(P, r, n=3): return mm(R(P, r, n))

# ── the numbers everything hangs on ──────────────────────────────────────────
WU, WL = .156, .108                                  # half widths: the stock and the beam, the two grips
WR = .149                                            # the metal upper
BORE, BZ = float(Z(127)), 127
MUZ = float(X(505))
AIMZ = 200; AIM = float(Z(AIMZ))
MAGZ = (145.5, 170.5); MAGX = (176, 453); MW = .1400          # the magazine: low and high, back and front, half as wide
SLOT = (296, 383, 133)                               # the handles' slots: back, front, how high
RUN = .345                                           # how far the bolt runs
RING = (303, 380)                                    # the ring sight, back and front

# ── the molded shell: one skin over a side view with two holes ───────────────
OUT = ([(11, 27), (110, 15), (208, 7), (238, 0), (290, -1), (303, 9), (366, 10), (384, -2), (442, 0), (431, 26), (417, 58), (429, 92), (456, 110),
        (262, 110), (262, 150), (212, 150), (187, 167), (70, 165), (11, 151)],
       (9, 60, 40, 14, 11, 10, 14, 13, 7, 22, 50, 26, 5, 0, 0, 14, 14, 60, 12), 4)
THUMB = ([(191, 49), (241, 45), (262, 95), (255, 102.5), (196, 102.5)], (19, 13, 9, 7, 20), 4)                       # the hole for the thumb
GUARD = ([(285, 21), (369, 21), (389, 58), (377, 97), (306, 97)], (11, 15, 26, 13, 10), 4)                      # the hole for the trigger, and for the thumb of the other hand
smooth = sh.smooth
def near(p, places, reach):
    """Numbers told at a few places, melted into each other in between."""
    p = np.atleast_2d(p); q = A(*[w[:2] for w in places]); v = A(*[w[2] for w in places]); d = np.linalg.norm(p[:, None] - q[None], axis=2); w = 1 / (d / reach + .10) ** 6; return (w * v).sum(1) / w.sum(1)
STEP = A((452, 107), (400, 107), (300, 106), (262, 103), (240, 80), (222, 46), (214, 28), (213, -10))            # where the wide half ends and the narrow one begins
def past(p):
    """How far (mm) a place lies on the wide side of STEP."""
    p = np.atleast_2d(p); a, b = STEP[:-1], STEP[1:]; d = b - a; t = np.clip(((p[:, None] - a) * d).sum(2) / (d * d).sum(1), 0, 1); q = a + d * t[..., None]; v = p[:, None] - q; e = np.linalg.norm(v, axis=2); i = e.argmin(1); j = np.arange(len(p)); c = d[i, 0] * v[j, i, 1] - d[i, 1] * v[j, i, 0]; return -np.sign(c) * e[j, i]
def half(p):
    """Half the shell's thickness at a place of the side view (mm in, studs out)."""
    p = np.atleast_2d(p); w = smooth(past(p), -7, 9); base = near(p, [(268, 62, .113), (262, 84, .106), (258, 40, .108), (262, 8, .104), (335, 14, .076), (300, 14, .088), (360, 14, .084), (402, 60, .106), (415, 90, .118), (412, 10, .098), (436, 4, .080), (340, 104, .118), (228, 26, .112)], 20)
    wide = near(p, [(20, 90, .146), (20, 150, .142), (20, 32, .134), (90, 90, .156), (160, 90, .158), (230, 130, .157), (150, 14, .146), (100, 162, .150), (170, 164, .153)], 30); return base + (wide - base) * w
def radius(p):
    """How wide its edges are rounded."""
    return near(p, [(11, 90, .020), (11, 27, .022), (11, 151, .022), (90, 165, .050), (160, 166, .036), (187, 167, .024), (200, 158, .012), (225, 150, .007), (262, 150, .005), (262, 130, .004), (262, 110, .005), (300, 110, .006), (400, 110, .006), (430, 110, .006), (447, 110, .006), (456, 110, .007), (451, 106, .008), (440, 100, .024), (420, 80, .050), (416, 55, .056), (428, 28, .046), (439, 0, .030), (410, -1, .040), (384, 0, .034), (366, 10, .030), (335, 10, .029), (303, 9, .030), (288, 0, .038), (250, 0, .040), (208, 7, .036), (110, 15, .042), (60, 20, .038),
                    (192, 60, .036), (205, 50, .036), (240, 48, .046), (252, 76, .058), (262, 98, .024), (256, 102, .018), (230, 103, .020), (197, 102, .026), (285, 24, .034), (292, 50, .056), (302, 86, .046), (310, 97, .022), (345, 97, .018), (375, 96, .024), (387, 60, .050), (380, 36, .046), (369, 22, .030), (330, 21, .027)], 9)

def shell(b, pid='body', dens=1.0):
    """Both flanks, each one island; the rounded rim between them in strips. Every ring is shared, so that the whole is closed."""
    from mathutils import Vector, geometry
    turn = (0, 48, 90); loops = []
    for k, (P, r, n) in enumerate((OUT, THUMB, GUARD)):
        L = R(P, r, n); long = np.linalg.norm(np.roll(L, -1, 0) - L, axis=1); far = 46 if k == 0 else 30; M = []
        for i, p in enumerate(L):
            M.append(p); c = int(long[i] // far)
            for j in range(c): M.append(p + (L[(i + 1) % len(L)] - p) * (j + 1) / (c + 1))
        L = A(*M); area = .5 * np.sum(L[:, 0] * np.roll(L[:, 1], -1) - np.roll(L[:, 0], -1) * L[:, 1]); L = L if area > 0 else L[::-1]; m = sh.inward_normals(L) * (1 if k == 0 else -1); rr = radius(L); mean = lambda q: (np.roll(q, 1) + 2 * q + np.roll(q, -1)) / 4; rr = mean(mean(rr)) if k else rr; rings = {}
        for s in (1, -1):
            for j, t in enumerate(np.radians(turn)):
                p = L + m * (rr * (1 - math.sin(t)) / K)[:, None]; x = half(L + m * (rr / K)[:, None]) - rr * (1 - math.cos(t)); rings[s, j] = (p, b.add(np.c_[s * x, X(p[:, 0]), Z(p[:, 1])]))
        loops.append((L, rings)); keys = [(1, 1), (1, 2), (-1, 2), (-1, 1)]; I = np.stack([rings[q][1] for q in keys]); G = A(*[[b.v[i] for i in row] for row in I]); d = np.roll(L, -1, 0) - L; ln = np.linalg.norm(d, axis=1) * K; ang = np.arctan2(d[:, 1], d[:, 0]); t = np.degrees(np.abs((ang - np.roll(ang, 1) + np.pi) % (2 * np.pi) - np.pi)); s0 = int(np.argmax(t)); I, G, t, ln = np.roll(I, -s0, 1), np.roll(G, -s0, 1), np.roll(t, -s0), np.roll(ln, -s0); crown = np.roll(((L + np.roll(L, -1, 0)) / 2) @ A(-.045, 1) > 146, -s0) & (k == 0) & np.roll((L + np.roll(L, -1, 0))[:, 0] / 2 < 192, -s0); cuts = [0]; run = 0
        for i in range(1, len(L)):
            run += ln[i - 1]
            if run + ln[i] > .95 or crown[i] != crown[i - 1]: cuts.append(i); run = 0
        cuts.append(len(L)); sh.grid(b, G, pid, idx=I, parts=[(u, v, dens * (1.5 if crown[u] else .9)) for u, v in zip(cuts, cuts[1:])], inward=k > 0)          # the stock's back lies right under the eye when one aims: sharper
    # the flanks: the outlines' inmost rings, points where the thickness changes, and triangles between them
    d = np.gradient(sh.resample(STEP[1:-1], 16), axis=0); line = sh.resample(STEP[1:-1], 16); n = np.stack([-d[:, 1], d[:, 0]], 1); n /= np.linalg.norm(n, axis=1)[:, None]; inner = [line + n * q for q in (-7, 0, 8)] + [A((60, 60), (60, 120), (110, 60), (110, 130), (155, 40), (155, 90), (155, 135), (270, 62), (266, 84), (264, 36), (402, 62), (404, 34), (300, 130), (230, 132), (276, 80), (262, 50), (256, 30), (272, 18), (289, 12), (248, 15), (266, 92), (285, 97), (404, 82), (401, 50), (412, 20), (396, 14), (427, 10), (408, 95), (428, 100))]; inner = np.concatenate(inner)
    top = [rings[1, 0][0] for _, rings in loops]; inside = lambda P, q: (lambda a, c: (((a[:, 1] > q[1]) != (c[:, 1] > q[1])) & (q[0] < (c[:, 0] - a[:, 0]) * (q[1] - a[:, 1]) / (c[:, 1] - a[:, 1] + 1e-12) + a[:, 0])).sum() % 2 == 1)(P, np.roll(P, -1, 0)); allin = lambda q: inside(top[0], q) and not inside(top[1], q) and not inside(top[2], q); far = lambda q: min(np.linalg.norm(t - q, axis=1).min() for t in top); inner = A(*[q for q in inner if allin(q) and far(q) > 5])
    V = [Vector(q) for t in top for q in t] + [Vector(q) for q in inner]; E = []; o = 0
    for t in top: E += [(o + i, o + (i + 1) % len(t)) for i in range(len(t))]; o += len(t)
    pv, _, F, ov, _, _ = geometry.delaunay_2d_cdt(V, E, [], 0, 1e-6); assert len(pv) == len(V), 'the outlines cross'; back = [q[0] for q in ov]; F = [[back[i] for i in f] for f in F]; P2 = A(*[tuple(q) for q in V]); F = [f for f in F if allin(P2[f].mean(0))]
    for s in (1, -1):
        idx = np.concatenate([rings[s, 0][1] for _, rings in loops] + [b.add(np.c_[s * half(inner), X(inner[:, 0]), Z(inner[:, 1])])]); k = sh.island(dens); uv = lambda q: (s * X(q[0]), Z(q[1]))
        for f in F: f = f if s > 0 else f[::-1]; b.face(idx[f], [uv(P2[i]) for i in f], k, pid)
        for t, (L, rings) in enumerate(loops):              # the first step of the rounding lies on the flank's island
            I0, I1 = rings[s, 0][1], rings[s, 1][1]; p0, p1 = rings[s, 0][0], rings[s, 1][0]; n = len(L)
            for i in range(n):
                j = (i + 1) % n; q = [(I1[i], p1[i]), (I1[j], p1[j]), (I0[j], p0[j]), (I0[i], p0[i])]; q = q if (s > 0) != (t > 0) else q[::-1]; b.face([w[0] for w in q], [uv(w[1]) for w in q], k, pid)

def mag_plan(grow=0.0, back=0.0):
    """The magazine from above, (x, y) in studs: square in front, round behind, where the rounds turn."""
    w, y0, y1 = MW + grow, float(X(MAGX[0])) - grow - back, float(X(MAGX[1])) + grow; a = np.linspace(np.pi, 2 * np.pi, 13); P = [(w * math.cos(t), y0 + w * .92 * (1 + math.sin(t))) for t in a]; return A(*P, (w, y1 - .022), (w - .007, y1 - .007), (w - .022, y1), (-w + .022, y1), (-w + .007, y1 - .007), (-w, y1 - .022))

def body():
    b = sh.Obj('Body'); k = b.mark(); shell(b); z = lambda v: float(Z(v)); x = lambda v: float(X(v))
    T = [lambda t: sh.prism(t, mag_plan(.004, .004), sh.through('z'), [(0, z(146.5)), (0, z(180))], 'bed', dens=.4)]                                                                  # the magazine's bed
    T += [lambda t: sh.prism(t, sh.rect(.150, X(236) - X(186), .030, 3, (0, x(211))), sh.through('z'), [(0, z(120)), (0, z(147.5))], 'inside', dens=.3)]                             # where the rounds go down
    T += [lambda t: sh.box(t, (-.122, x(118), z(116)), (.122, x(270), z(143)), 'inside', 0, 'y', dens=.2)]                                                                         # where the bolt runs
    T += [lambda t: sh.prism(t, sh.rounded([(-.074, x(139)), (.074, x(139)), (.074, x(188)), (-.074, x(188))], .016, 3), sh.through('z'), [(-.008, z(-4)), (-.008, z(13)), (0, z(17)), (.018, z(62))], 'chute', dens=.5)]          # the casings' way out, below
    T += [lambda t: sh.prism(t, sh.stadium((x(27), z(112)), (x(27), z(136)), .0215, 4), sh.through('x'), [(-.012, -.17), (0, -.128), (0, .128), (-.012, .17)], 'slot', dens=.45)]     # the sling's slot
    for s in (1, -1):
        T += [pocket(s, mm([(94, 122), (133, 122), (139, 116), (139, 101), (133, 95), (94, 95), (88, 101), (88, 116)]), .1535, .011, 'recess', .010, .005)]
        T += [pocket(s, mm([(150, 147), (180, 147), (180, 162.5), (150, 162.5)]), .1490, .016, 'recess', .012, .003)]
    cut(b, k, *T)
    upper(b); fittings(b); return b

def upper(b):
    """The metal upper between the shell and the magazine: a trough for the magazine, a slot on each side, the barrel's seat in front."""
    z = lambda v: float(Z(v)); x = lambda v: float(X(v)); k = b.mark(); W = WR
    sh.prism(b, R([(-W, z(109)), (W, z(109)), (W, z(151)), (-W, z(151))], (.004, .004, .006, .006), 2), sh.through('y'), edge(x(261.5), x(459), .007, seg=1), 'upper', dens=1.1, longest=.5)
    T = [lambda t: sh.prism(t, mag_plan(.004), sh.through('z'), [(0, z(146.5)), (0, z(180))], 'bed', dens=.4), lambda t: sh.box(t, (-.122, x(255), z(116)), (.122, x(392), z(143)), 'inside', 0, 'y', dens=.2)]
    for s in (1, -1): T += [lambda t, s=s: sh.prism(t, sh.stadium((x(SLOT[0]), z(SLOT[2])), (x(SLOT[1]), z(SLOT[2])), .0245, 4), side(s, W), [(0, -.05), (0, -.004), (-.004, .004)], 'portedge', dens=.8)]
    T += [lambda t: sh.turned(t, [(x(440), .074), (x(458), .074), (x(459.6), .082), (x(462), .082)], 'nose', (0, 0, BORE), FRONT, 18, dens=.7)]
    cut(b, k, *T)
    # a ledge along each flank with its screws; the plate in front that holds the barrel
    for s in (1, -1):
        plate(b, s, mm([(268, 113.5), (452, 113.5), (452, 121.5), (268, 121.5)]), W, .0075, 'ledge', .003, dens=1.0)
        for y in (278, 330, 404, 444): nub(b, (s * (W + .0065), x(y), z(117.5)), (s, 0, 0), .0165, .0045, 8, 'screw')
        for y, r in ((279, .020), (404, .020)): nub(b, (s * W, x(y), z(137)), (s, 0, 0), r, .0065, 10, 'pushpin', kind='slot', turn=35 + y)
        # behind the slot, five shallow bars to take hold of it; in front a lug for the sling
        s > 0 and bars(b, lambda a, c, h, s=s: A(s * (W + h), a, c), [x(420 + 6.2 * i) for i in range(5)], .0085, z(126), z(145), .0075, 'ledge', .9, .6)
    # the sling's swivel on the left in front: a lug and a wire loop that hangs in it
    sh.box(b, (-W - .030, x(447.5), z(113.8)), (-W - .004, x(454.5), z(121.2)), 'ledge', .004, 'x', seg=1, dens=1.1); q = [(-W - .019, x(451), z(116.5)), (-W - .024, x(444.5), z(114)), (-W - .034, x(441), z(104)), (-W - .040, x(443), z(94)), (-W - .042, x(451), z(91.5)), (-W - .040, x(459), z(94)), (-W - .034, x(461), z(104)), (-W - .024, x(457.5), z(114))]; sh.tube(b, q, .0088, 'loop', 5, closed=True, dens=1.0)
    f = lambda a, c, h: A(a, x(459) + h, c); sh.prism(b, R([(-.128, z(111)), (.128, z(111)), (.128, z(145)), (-.128, z(145))], .020, 2), f, [(0, -.003), (0, .0065), (.004, .0100)], 'nosering', [sh.Hole(sh.circle(.0790, 18) + (0, BORE), 0, dens=.5)], 1.0, caps=(False, True))
    for s in (1, -1):
        for q in (115.5, 140.5): nub(b, (s * .106, x(459) + .0095, z(q)), FRONT, .0125, .0040, 8)

def fittings(b):
    z = lambda v: float(Z(v)); x = lambda v: float(X(v))
    # the butt: a rubber pad with ribs behind a thin plate
    P = [(12.5, 24.5), (12.5, 153.5), (6, 153.5), (1.5, 130), (0, 90), (1.5, 50), (5, 24.5)]; sh.prism(b, rmm(P[::-1], (6, 40, 60, 40, 8, 0, 0), 3), sh.through('x'), [(.022, -.146), (.007, -.139), (0, -.124), (0, .124), (.007, .139), (.022, .146)], 'pad', dens=.7, side_dens=1.0)
    # the catch of the magazine on both sides: a ribbed tab in its field
    for s in (1, -1):
        plate(b, s, rmm([(153, 149.5), (177, 149.5), (177, 160.5), (153, 160.5)], 2.6, 2), .1330, .0235, 'catch', .005, dens=1.5); bars(b, lambda a, c, h, s=s: A(s * (.1560 + h), a, c), [x(157.5 + 5 * i) for i in range(4)], .0085, z(151), z(159), .0065, 'catch', 1.3, .5)
    # screws that hold both halves of the shell together, and pins
    for s in (1, -1):
        for y, q, w, r in ((30, 42, .1395, .0235), (30, 148, .1395, .0210), (118, 30, .1520, .0235), (166, 112, .1575, .0235), (222, 128, .1575, .0225), (252, 116, .1555, .0200), (272, 104, .1140, .0195), (268, 12, .1040, .0195), (398, 96, .1130, .0210), (410, 9, .0960, .0195)): w = float(half((y, q))[0]); nub(b, (s * (w - .0008), x(y), z(q)), (s, 0, 0), r, .0060, 10, 'screw', 1.3)
    # the selector: a toothed disc lying in the guard under the trigger
    c = (0, x(322), z(15)); sh.turned(b, [(-.0195, .092), (-.0155, .0990), (.0155, .0990), (.0195, .092)], 'dial', c, UP, 24, dens=1.4, flute=lambda a, y: 1 - .040 * (round(a / 15) % 2))
    sh.turned(b, [(.018, .042), (.0360, .040), (.0390, .035)], 'dial', c, UP, 12, caps=(False, True), dens=1.2)
    # the frame round the chute, bolted on below
    f = lambda a, c, h: A(a, c, z(15.4 - (c / K + 271 - 110) * .0815) - h); sh.prism(b, sh.rounded([(-.098, x(132)), (.098, x(132)), (.098, x(195)), (-.098, x(195))], .020, 2), f, [(0, -.010), (0, .008), (.004, .012)], 'chuteframe', [sh.Hole(sh.rounded([(-.070, x(140.5)), (.070, x(140.5)), (.070, x(186.5)), (-.070, x(186.5))], .014, 2), .003, dens=.8)], 1.0, caps=(False, True))
    for s in (1, -1):
        for y in (136.3, 190.7): nub(b, f(s * .078, x(y), .0115), DOWN, .0125, .0040, 8)
    # six slanted bars molded into the stock, to hold it by when it is carried
    for s in (1, -1): bars(b, lambda a, c, h, s=s: A(s * (.1545 + h), a + (c - z(66)) * .30, c), [x(98 + 6.4 * i) for i in range(6)], .0095, z(52), z(80), .0075, 'body', .9, .55)
    # a crack behind the thumb's hole on the left, held by a plate that was cut out of sheet and screwed on
    t = math.radians(18); turn = lambda a, c: (176.5 + a * math.cos(t) - c * math.sin(t), 77 + a * math.sin(t) + c * math.cos(t)); plate(b, -1, rmm([turn(-6, -10.5), turn(6, -10.5), turn(6, 10.5), turn(-6, 10.5)], 2.0, 2), .1570, .0085, 'patch', .0025, dens=1.2)
    for a, c in ((-3, -7.3), (3, -7.6), (3.2, 7.4), (-2.8, 7.2)): y, q = turn(a, c); nub(b, (-.1650, x(y), z(q)), LEFT, .0135, .0045, 8, kind='slot', turn=40 * a + 9 * c)
    # a loop of cord tied through the sling's slot, with a wooden bead: whoever carried it wanted to find it in the dark
    y, q = x(27), z(118); a = sh.spline([(-.02, y + .006, q + .012), (.115, y + .004, q + .006), (.158, y + .002, q - .012), (.170, y - .006, q - .070), (.166, y - .004, q - .130)], 7); c = sh.spline([(-.02, y - .008, q - .004), (.115, y - .010, q - .010), (.150, y - .014, q - .030), (.156, y - .020, q - .078), (.162, y - .010, q - .130)], 7)
    [sh.tube(b, p, .0095, 'cord', 5, caps=(False, False), dens=1.0) for p in (a, c)]; m = A(.166, y - .007, q - .136); d = A(.03, .02, -1)
    sh.turned(b, [(-.014, .013), (-.004, .024), (.012, .024), (.022, .013)], 'cord', m, d, 8, dens=1.0); sh.turned(b, [(.020, .015), (.030, .028), (.046, .0325), (.062, .028), (.072, .015)], 'bead', m, d, 10, dens=1.3); sh.turned(b, [(.070, .012), (.078, .017), (.088, .015), (.118, .017), (.124, .012)], 'cord', m, d, 7, dens=1.0)
    return b

# ── the barrel ───────────────────────────────────────────────────────────────
def barrel():
    x = lambda v: float(X(v)); o = sh.Obj('Barrel', at=(0, x(452), BORE)); c = (0, 0, BORE); k = o.mark()
    sh.turned(o, [(x(446), .0660), (x(464), .0660), (x(466), .0600), (x(467), .0520), (x(474), .0520), (x(475.5), .0640), (x(502.5), .0610), (MUZ, .0540)], 'hider', c, FRONT, 24, bore=[(MUZ, .0430), (x(500), .0375), (x(480), .0375), (x(479), .0200), (x(466), .0200)], bore_pid='hiderin', mouth_pid='crown', dens=1.25, bore_dens=.7)
    for i in range(4): a = math.radians(45 + 90 * i); u = A(math.cos(a), 0, math.sin(a)); v = A(-math.sin(a), 0, math.cos(a)); cut(o, k, lambda t: sh.prism(t, sh.stadium((x(484), 0), (x(498), 0), .0115, 3), lambda p, q, h: A(0, p, BORE) + v * q + u * h, [(0, .024), (0, .09)], 'hiderin', dens=.7))

# ── the magazine ─────────────────────────────────────────────────────────────
def magazine():
    z = lambda v: float(Z(v)); x = lambda v: float(X(v)); o = sh.Obj('Mag', at=(0, x(MAGX[0]) + MW, z(MAGZ[0])), slides=(0, -.90, .436), far=1.15); z0, z1 = z(MAGZ[0]), z(MAGZ[1])
    sh.prism(o, mag_plan(), sh.through('z'), [(.006, z0), (0, z0 + .006), (0, z1 - .013), (.0045, z1 - .0040), (.013, z1)], 'clear', dens=1.35, side_dens=1.30, longest=1.7)
    # what goes down into the gun: the round tower the rounds turn in
    sh.turned(o, [(-.075, .058), (-.066, .066), (.004, .066)], 'tower', (0, x(MAGX[0]) + MW * .96, z0), UP, 14, caps=(True, False), dens=.4)
    # the turning ring on top, the bars along both edges, the cap in front
    c = (0, x(MAGX[0]) + MW * .96, z1); f = lambda a, b, h: A(c[0] + a, c[1] + b, c[2] + h); n = 24; ring = lambda r, h: [f(a, b, h) for a, b in sh.circle(r, n)]; sh.grid(o, [ring(.1130, -.002), ring(.1110, .0055), ring(.1010, .0055), ring(.0990, -.002)], 'magring', out=UP, plane=(A(1, 0, 0), A(0, 1, 0)), dens=1.2)
    # the plastic itself: a bead along both upper edges, a hoop every ten rounds. They stand over the rounds, so that one sees there is a wall
    y9, y8 = x(434.5), x(226)
    for s in (1, -1): sh.prism(o, [(s * (MW - .021), z1 - .002), (s * (MW + .0035), z1 - .022), (s * (MW + .0055), z1 - .0085), (s * (MW - .0065), z1 + .0050), (s * (MW - .0175), z1 + .0050)][::s], sh.through('y'), [(0, y8 - .02), (0, x(MAGX[1] - 8.5))], 'magrib', dens=1.0, longest=2.4, corner=179, caps=(True, False))
    for q in (5, 10, 15, 20):
        y = y9 - (q - .5) * .0531; bars(o, lambda a, c, h: A(c, a, z1 - .0005 + h), [y], .0095, -(MW - .016), MW - .016, .0050, 'magrib', 1.2, .6)
        for s in (1, -1): bars(o, lambda a, c, h, s=s: A(s * (MW - .0005 + h), a, c), [y], .0095, z(151.6), z1 - .018, .0045, 'magrib', 1.0, .6)
    sh.prism(o, R([(-MW - .004, z0 - .002), (MW + .004, z0 - .002), (MW + .004, z1 + .004), (-MW - .004, z1 + .004)], .016, 3), sh.through('y'), edge(x(MAGX[1] - 9), x(MAGX[1] + 5), .006, seg=1), 'magcap', dens=1.0)
    for s in (1, -1): sh.box(o, (s * .030, x(MAGX[1]) + .024, z0 + .030), (s * .095, x(MAGX[1]) + .042, z1 - .030), 'magcap', .005, 'y', seg=1, dens=.9)

# ── the bolt with a handle on each side ──────────────────────────────────────
def bolt():
    z = lambda v: float(Z(v)); x = lambda v: float(X(v)); y1 = x(SLOT[1]); o = sh.Obj('Bolt', at=(0, y1, z(SLOT[2])), slides=BACK, far=RUN); o.moves['handle'] = [round(.215, 4), round(y1 - .01, 4), round(z(SLOT[2]), 4)]
    sh.box(o, (-.066, x(192), z(118)), (.066, x(300), z(139)), 'bolt', .008, 'y', seg=1, dens=.8); sh.box(o, (-.1170, x(297), z(118.5)), (.1170, x(390), z(141)), 'bolt', .008, 'y', seg=1, dens=.7)
    for s in (1, -1):
        # the stem in the slot, and the tab a finger pulls: hooked, with ribs in front
        sh.box(o, (s * .110, y1 - .030, z(SLOT[2]) - .0185), (s * .164, y1 + .016, z(SLOT[2]) + .0185), 'handle', .003, 'x', seg=1, dens=.8)
        L = R([(y1 - .052, z(SLOT[2]) - .034), (y1 + .020, z(SLOT[2]) - .034), (y1 + .030, z(SLOT[2]) - .020), (y1 + .030, z(SLOT[2]) + .020), (y1 + .020, z(SLOT[2]) + .034), (y1 - .052, z(SLOT[2]) + .034)], .008, 2)
        m = o.mark(); sh.prism(o, L, side(s), [(.004, .1560), (0, .1600), (0, .2160), (.007, .2230)], 'handle', dens=1.4); w = o.mark(); [o.v.__setitem__(i, (o.v[i][0], o.v[i][1] - .16 * max(0, abs(o.v[i][0]) - .160), o.v[i][2])) for i in range(m[0], w[0])]
        bars(o, lambda a, c, h, s=s: A(s * (.2225 + h), a - .008, c), [y1 - .040 + .0165 * i for i in range(4)], .0060, z(SLOT[2]) - .027, z(SLOT[2]) + .027, .0055, 'handle', 1.2, .5)

def trigger():
    z = lambda v: float(Z(v)); x = lambda v: float(X(v)); o = sh.Obj('Trigger', at=(0, x(309), z(101)), turns=RIGHT, degrees=-9)
    P = sh.spline(mm([(312, 106), (314, 92), (313.5, 78), (314.5, 64), (319, 51), (325, 43)]), 9); sh.sweep(o, P, [.046, .046, .046, .046, .046, .046, .045, .043, .036], [.040, .038, .033, .030, .027, .024, .021, .018, .013], .010, 'trigger', dens=1.3, crown=.004)

# ── the ring sight on its arch ───────────────────────────────────────────────
def sight():
    z = lambda v: float(Z(v)); x = lambda v: float(X(v)); r0, r1 = x(RING[0]), x(RING[1]); o = sh.Obj('Sight', at=(0, x(341), z(150))); k = o.mark(); mid = x(341)
    # the arch over the magazine: legs on the upper's flanks, a roof, a saddle for the ring
    W, w = .1690, .1500; L = [(W, z(139)), (W, z(168)), (.150, z(177)), (.086, z(182)), (.070, z(187)), (-.070, z(187)), (-.086, z(182)), (-.150, z(177)), (-W, z(168)), (-W, z(139)), (-w, z(139)), (-w, z(171)), (-w + .012, z(172.6)), (w - .012, z(172.6)), (w, z(171)), (w, z(139))]
    sh.prism(o, A(*L), sh.through('y'), edge(x(292), x(396), .006, seg=1), 'mount', dens=1.15, longest=.35, corner=20)
    lean = lambda p: A(p[0], mid + (p[1] - mid) * (1 - .32 * smooth(p[2], z(141), z(182))) + .035 * smooth(p[2], z(141), z(182)) * 0, p[2]); sh.moved(o, k, lean)
    for s in (1, -1):
        for y in (301, 382): nub(o, (s * (W - .0005), x(y), z(144.5)), (s, 0, 0), .0165, .0055, 8)
        nub(o, (s * (W - .0005), mid, z(153)), (s, 0, 0), .0290, .0090, 12, 'pushpin', kind='slot', turn=20)
        # the small notch and post beside the ring, for the day the ring is broken
        sh.box(o, (s * .118, x(313), z(177)), (s * .152, x(318), z(187)), 'iron', .003, 'y', seg=1, dens=1.0); sh.box(o, (s * .130, x(362), z(177)), (s * .140, x(367), z(187)), 'iron', .002, 'y', seg=1, dens=1.0)
    # the ring: a tube with a rolled eyepiece, a knurled band, a hood in front
    c = (0, 0, AIM); I = .0980
    G = [(r0, .1090), (r0 + .008, .1190), (r0 + .040, .1190), (r0 + .047, .1110), (r0 + .170, .1110), (r0 + .176, .1170), (r0 + .270, .1170), (r0 + .276, .1110), (r1 - .070, .1110), (r1 - .060, .1180), (r1 - .006, .1180), (r1, .1120)]
    sh.turned(o, G, 'tube', c, FRONT, 24, caps=(False, False), dens=1.1, split=2); f = lambda r, y: [A(r * math.cos(a), y, AIM + r * math.sin(a)) for a in np.arange(24) * np.pi / 12 - np.pi / 2]
    sh.grid(o, [f(.1090, r0), f(I + .002, r0), f(I, r0 + .004), f(I, r1 - .004), f(I + .004, r1), f(.1120, r1)], ['tube', 'tubein', 'tubein', 'tubein', 'tube'], inward=True, dens=.8)
    # inside, far in front: a fine ring held by three wires; the red dot of the game burns in its middle
    y = r1 - .105; q = lambda r, h: [A(r * math.cos(a), y + h, AIM + r * math.sin(a)) for a in np.arange(20) * np.pi / 10]; sh.grid(o, [q(.0345, 0), q(.0345, -.004), q(.0305, -.004), q(.0305, 0), q(.0345, 0)], 'reticle', dens=1.0)
    for a in (-90, 0, 180): a = math.radians(a); u, v = A(math.cos(a), 0, math.sin(a)), A(-math.sin(a), 0, math.cos(a)); g = lambda r, w, h: A(0, y + h, AIM) + u * r + v * w; I0 = sh.grid(o, [[g(r, w_, h) for w_, h in ((-t, 0), (-t, -.004), (t, -.004), (t, 0))] for r, t in ((.033, .0019), (.0620, .0019), (.0640, .0044), (I + .002, .0044))], 'reticle', dens=.9)
    # the turret that sets it, on top a small cap, a lamp of daylight in front
    sh.turned(o, [(.105, .034), (.134, .034), (.140, .029)], 'knob', (0, r0 + .223, AIM), UP, 14, caps=(False, True), dens=1.2, flute=lambda a, y: 1 - .05 * (round(a * 14 / 360) % 2)); sh.turned(o, [(.105, .030), (.130, .030), (.135, .026)], 'knob', (0, r0 + .223, AIM), RIGHT, 14, caps=(False, True), dens=1.2)

def shape(folder):
    NUBS.clear(); G = sh.begin(folder, NAME, CLASS); body(); barrel(); magazine(); bolt(); trigger(); sight(); return G
POINTS = dict(Grip=(0, 0, 0), Muzzle=(0, MUZ + .010, BORE), Sight=(0, float(X(RING[0])), AIM), Support=(0, float(X(402)), float(Z(58))), Eject=(0, float(X(163)), float(Z(8))))
ALWAYS = [{"at": [0.0, round(float(X(RING[1])) - .107, 4), round(AIM, 4)], "faces": [0, -1, 0], "along": [1, 0, 0], "size": [.012, .012], "shape": "bead", "color": "red"}]
MORE = dict(always=ALWAYS)
