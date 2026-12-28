"""gun.py: the shape of the MAC-10, a small square submachine gun folded out of sheet steel. A prop for a video game: the outside, and what a moved piece lets one see.

Studs, .158 to an inch (6.2 to a meter, between the finished submachine guns at 5.9 and the pistols at 6.5). Muzzle +Y, top +Z, right side +X, (0, 0, 0) = the middle of the closed hand.
The real one, in inches: receiver 8.9 long, 1.95 wide, 2.5 high; barrel 5.75, of which the last 1.6 stand out in front with a coarse thread; the grip IS the magazine's well, 3.2 long under the
receiver and a little behind its middle; the magazine hangs 4.1 out of it; 10.6 from the back plate to the muzzle. The bore lies 2.6 over the middle of the hand.

Body (upper and lower half, well, backstrap, guard, sights, levers) · Barrel · Bolt (with the knob) · Mag · Trigger · Stock (the wire stock, pushed in and folded up) · Strap."""
import sys, os, math
HERE = os.path.dirname(os.path.abspath(__file__))
import numpy as np, shape as sh
UP, DOWN, BACK, FRONT, RIGHT, LEFT = (0, 0, 1), (0, 0, -1), (0, -1, 0), (0, 1, 0), (1, 0, 0), (-1, 0, 0)
NAME, CLASS = 'MAC10', 'SMG'; A = lambda *q: np.asarray(q, float); R = sh.rounded; edge = sh.soft_edge
side = lambda s, at=0.0: (lambda a, b, h: np.array([s * (at + h), a, b]))         # a flank: along the gun, up, out
behind = lambda y: (lambda a, b, h: np.array([a, y - h, b]))                      # something seen from behind: across, up, toward the shooter
ahead = lambda y: (lambda a, b, h: np.array([a, y + h, b]))
floor = lambda z: (lambda a, b, h: np.array([a, b, z + h]))

# ── the numbers everything hangs on ──────────────────────────────────────────
Y0, Y1 = -.570, .837                                 # back and front of the receiver
WU, WL = .155, .1485                                 # half widths: upper half, lower half
ZB, SEAM, ZT = .165, .312, .560                      # its underside, where the halves meet, its roof
B, MUZ, BREECH = .405, 1.106, .215                   # the bore, the muzzle, the barrel's back end
WY, WX, WD, WZ = .012, .1000, .1310, -.345           # the well: its middle, half across, half front to back, its lower end
PORT = (.045, .300, .372, .480)                      # the ejection port
KY, KR, FAR = .440, .0660, .400                      # the knob: where it rests, how thick, how far it runs
AIM, SY, PY = .664, -.566, .735                      # the line of aim; where the rear plate and the front post stand
MAGLOW = -1.000
HING = A(-.655, .2270)                               # the cross bar the stock folds on (y, z)
BAR = A(.7900, .1240)                                # the bar the strap hangs on (y, z)

def cut(o, since, *build):
    """One tool after the other: tools that lie in one another leave walls behind."""
    for q in build: t = sh.Obj('tool', loose=True); q(t); sh.carve(o, t, since)
def knob(o, c, n, r, h=.006, seg=8, pid='pin', dens=1.2, bev=.18): sh.plate(o, sh.circle(r, seg, math.pi / seg), sh.look_frame(c, n), [(0, -.002), (0, h * .7), (r * bev, h)], pid, dens)
def bead(o, path, r, pid='weld', step=.017, sides=5, seed=1, dens=.9, flat=.75):
    """A weld: a low rope of drops along a line, never two of the same size."""
    P = np.asarray(path, float); L = np.linalg.norm(np.diff(P, axis=0), axis=1).sum(); n = max(3, int(L / step) + 1); Q = sh.resample(P, n); rng = np.random.default_rng(seed)
    w = r * (1 + rng.normal(size=n) * .10) * np.where(np.arange(n) % 2 == 0, 1.12, .84); w[0], w[-1] = r * .6, r * .6; Q = Q + rng.normal(size=Q.shape) * r * .06; sh.tube(o, Q, w, pid, sides, dens=dens, flat=flat)

# ── the receiver: two troughs of folded sheet, one over the other ────────────
def receiver(b):
    k = b.mark(); L = R([(-WU, SEAM), (WU, SEAM), (WU, ZT), (-WU, ZT)], (0, 0, .034, .034), 5); sh.prism(b, L, sh.through('y'), edge(Y0, Y1, .0045, seg=1), 'upper', dens=1.2, longest=2.0)
    y0, y1, z0, z1 = PORT
    cut(b, k, lambda t: sh.box(t, (-.135, Y0 + .022, .20), (.135, Y1 - .020, ZT - .020), 'inside', 0, 'y', seg=1, dens=.35),
        lambda t: sh.prism(t, R([(-WU + .019, SEAM + .018), (WU - .019, SEAM + .018), (WU - .019, ZT - .019), (-WU + .019, ZT - .019)], (.006, .006, .020, .020), 3), ahead(Y1), [(0, -.0085), (0, .02)], 'plate', dens=1.05),           # the front plate lies a little deep in the fold
        lambda t: sh.prism(t, R([(-WU + .019, SEAM + .018), (WU - .019, SEAM + .018), (WU - .019, ZT - .019), (-WU + .019, ZT - .019)], (.006, .006, .020, .020), 3), behind(Y0), [(0, -.0075), (0, .02)], 'plate', dens=1.05),
        lambda t: sh.prism(t, sh.rect(y1 - y0, z1 - z0, .013, 3, ((y0 + y1) / 2, (z0 + z1) / 2)), side(1), [(0, .10), (0, WU - .0035), (-.0045, WU + .002)], 'port', dens=1.1),
        lambda t: sh.prism(t, sh.stadium((0, KY - FAR), (0, KY), .0265, 5), floor(0), [(0, .50), (0, ZT - .003), (-.004, ZT + .002)], 'slotedge', dens=1.0))
    k = b.mark(); L = R([(-WL, ZB), (WL, ZB), (WL, SEAM + .004), (-WL, SEAM + .004)], (.026, .026, 0, 0), 4); sh.prism(b, L, sh.through('y'), edge(Y0 + .010, Y1 - .012, .0045, seg=1), 'lower', dens=1.05, longest=2.0)
    cut(b, k, lambda t: sh.box(t, (-.1290, Y0 + .030, ZB + .019), (.1290, Y1 - .030, .40), 'inside', 0, 'y', seg=1, dens=.3),
        lambda t: sh.prism(t, sh.rect(2 * WX - .026, 2 * WD - .024, .012, 2, (0, WY)), floor(0), [(0, .10), (0, .25)], 'inside', dens=.4),
        lambda t: sh.prism(t, sh.stadium((0, .218), (0, .300), .0185, 4), floor(0), [(0, .10), (0, .25)], 'inside', dens=.5),                               # the trigger's own slot
        lambda t: sh.prism(t, R([(-WL + .018, ZB + .019), (WL - .018, ZB + .019), (WL - .018, SEAM - .012), (-WL + .018, SEAM - .012)], (.014, .014, .004, .004), 3), ahead(Y1 - .012), [(0, -.0065), (0, .02)], 'plate', dens=1.0),
        lambda t: sh.prism(t, R([(-WL + .018, ZB + .019), (WL - .018, ZB + .019), (WL - .018, SEAM - .012), (-WL + .018, SEAM - .012)], (.014, .014, .004, .004), 3), behind(Y0 + .010), [(0, -.0060), (0, .02)], 'plate', dens=1.0))
    # welds in the corners of the plates: rough runs, not all the way round
    f, r = Y1 - .0070, Y0 + .0060; x, z = WU - .0205, ZT - .0205
    bead(b, [(-x, f, SEAM + .03), (-x, f, z - .02), (-x + .016, f, z), (-.045, f, z)], .0072, seed=2); bead(b, [(x, f, SEAM + .05), (x, f, z - .02), (x - .016, f, z), (.030, f, z)], .0070, seed=3)
    bead(b, [(-x, r, SEAM + .024), (-x, r, .455)], .0070, seed=4); bead(b, [(x, r, SEAM + .024), (x, r, .470)], .0072, seed=5)

def well(b):
    """The grip is the magazine's well: a square tube of sheet, a band round its mouth, and a molded backstrap behind it."""
    sh.prism(b, sh.rect(2 * WX, 2 * WD, .024, 4, (0, WY)), floor(0), edge(WZ + .0256, ZB + .004, .003, seg=1), 'well', [sh.Hole(sh.rect(2 * WX - .024, 2 * WD - .022, .014, 2, (0, WY)), .002, pid='wellin', dens=.45)], 1.15, longest=1.2)
    sh.prism(b, sh.rect(2 * WX + .017, 2 * WD + .017, .030, 4, (0, WY)), floor(0), edge(WZ, WZ + .034, .0045, seg=1), 'band', [sh.Hole(sh.rect(2 * WX - .022, 2 * WD - .020, .014, 2, (0, WY)), .003, pid='wellin', dens=.5)], 1.05, longest=1.2)
    y = WY + WD; bead(b, [(-.070, y - .001, ZB - .001), (.070, y - .001, ZB - .001)], .0085, seed=7)
    for s in (1, -1): bead(b, [(s * (WX - .002), y - .022, ZB - .001), (s * (WX - .001), -.040, ZB - .001)], .0085, seed=8 + s)
    # the backstrap
    P = sh.spline([(-.2380, .1625), (-.2410, .1430), (-.2290, .1160), (-.2060, .0850), (-.1900, .0400), (-.1845, -.0300), (-.1880, -.1100), (-.1980, -.1900), (-.2100, -.2600), (-.2130, -.2950), (-.2070, -.3130)], 13)
    k = b.mark(); sh.prism(b, np.r_[P, [(-.1000, -.3130), (-.1000, .1625)]], sh.through('x'), [(.025, -.0965), (.0135, -.0915), (.0025, -.0730), (0, -.0520), (0, .0520), (.0025, .0730), (.0135, .0915), (.025, .0965)], 'backstrap', dens=1.15, longest=.8)
    sh.box(b, (-.0905, -.150, -.3134), (.0905, -.090, .1665), 'backstrap', .004, 'z', seg=1, dens=.7)
    # the back wall of the well lies wholly inside the backstrap: left out
    out = [all(b.v[i][1] < WY - WD + 1e-4 for i in f) and sh.part_name(p) == 'well' for f, p in zip(b.f, b.pid)]; assert sum(out) == 1, sum(out)
    for q in (b.f, b.uv, b.isl, b.pid): q[:] = [x for x, gone in zip(q, out) if not gone]
    for s in (1, -1):
        for z in (.1050, -.2700): sh.screw(b, (s * .0900, -.1250, z), (s, 0, 0), .0150, 30 if z > 0 else 100, h=.0062, seg=12)
    # the magazine's catch at the heel
    sh.prism(b, R([(-.100, -.316), (-.158, -.316), (-.188, -.336), (-.196, -.368), (-.176, -.380), (-.150, -.362), (-.100, -.356)], (0, .01, .012, .008, .008, .012, 0), 2), sh.through('x'), edge(-.036, .036, .005, seg=1), 'catch', dens=1.2)
    for s in (1, -1): sh.box(b, (s * .0365, -.156, -.352), (s * .0480, -.100, -.312), 'band', .003, 'x', seg=1, dens=.9)

def guard(b):
    q = sh.spline([(.1360, -.0300), (.1900, -.0370), (.2700, -.0400), (.3500, -.0350), (.4150, -.0140), (.4520, .0250), (.4690, .0750), (.4760, .1200), (.4800, .1660)], 15); sh.sweep(b, q, .0360, .0085, .0040, 'guard', dens=1.1)
    sh.box(b, (-.0380, .4740, .1520), (.0380, .5480, .1665), 'guard', .0040, 'z', seg=1, dens=1.0); knob(b, (0, .5180, .1525), DOWN, .0150, .0060)
    sh.box(b, (-.0380, .1420, -.0540), (.0380, .1515, .0180), 'guard', .0030, 'y', seg=1, dens=1.0); knob(b, (0, .1510, .0040), FRONT, .0095, .0045)

def sights(b):
    """The rear plate with its round hole, and the post between two ears in front."""
    L = R([(-.0900, ZT - .012), (.0900, ZT - .012), (.0900, .5850), (.0570, .6170), (.0570, .6920), (.0340, .7230), (-.0340, .7230), (-.0570, .6920), (-.0570, .6170), (-.0900, .5850)], (0, 0, .010, .012, .022, .020, .020, .022, .012, .010), 3)
    sh.prism(b, L, behind(SY + .008), edge(-.0085, .0085, .0025, seg=1), 'sight', [sh.Hole(sh.circle(.0405, 24) + (0, AIM), .003, dens=1.2)], 1.5)
    for s in (1, -1): sh.prism(b, R([(SY + .014, ZT - .004), (SY + .014, .6000), (SY + .040, .5960), (SY + .118, .5720), (SY + .118, ZT - .004)], (0, .003, .010, .006, 0), 2), side(s), edge(.0730, .0850, .0025, seg=1), 'sight', dens=1.2); bead(b, [(s * .0870, SY + .012, ZT + .001), (s * .0870, SY + .114, ZT + .001)], .0062, seed=20 + s)
    bead(b, [(-.080, SY - .0015, ZT - .002), (.080, SY - .0015, ZT - .002)], .0066, seed=23)
    sh.box(b, (-.0600, .6620, ZT - .003), (.0600, .8080, ZT + .0100), 'sight', .0030, 'z', seg=1, r=.010, dens=1.2)
    for s in (1, -1): sh.prism(b, R([(.6720, ZT + .006), (.7980, ZT + .006), (.7860, .6350), (.7640, .6960), (.7060, .6960), (.6840, .6350)], (0, 0, .02, .016, .016, .02), 3), side(s), edge(.0440, .0555, .0028, seg=1), 'sight', dens=1.35)
    sh.turned(b, [(ZT + .006, .0180), (ZT + .024, .0180), (ZT + .028, .0130)], 'sight', (0, PY, 0), UP, 10, caps=(False, True), dens=1.2); sh.turned(b, [(ZT + .026, .0112), (.6300, .0108), (AIM - .0015, .0104), (AIM, .0088)], 'post', (0, PY, 0), UP, 10, caps=(False, True), dens=1.6)
    for s in (1, -1): bead(b, [(s * .0610, .676, ZT + .0015), (s * .0610, .794, ZT + .0015)], .0062, seed=26 + s)

def lever(b, s, c, w, turn, long, r, pid='lever'):
    """A disc on an axle with an arm that points toward `turn` (0 the muzzle, 90 up)."""
    y, z = c; t = math.radians(turn); d, n = A(math.cos(t), math.sin(t)), A(-math.sin(t), math.cos(t)); pt = lambda u, v: tuple(A(y, z) + d * u + n * v)
    sh.turned(b, [(-.003, r), (.0120, r), (.0150, r - .0035)], pid, (s * w, y, z), (s, 0, 0), 14, caps=(False, True), dens=1.4); h = .0125; q = r * .60
    sh.prism(b, R([pt(0, -q), pt(long - .012, -q * .72), pt(long, -q * .50), pt(long, q * .50), pt(long - .012, q * .72), pt(0, q)], 0), side(s, w), [(0, .0030), (0, .0165), (.0025, .0190)], pid, caps=(False, True), dens=1.5)
    for i in range(4): u = long - .006 - i * .0085; e = [side(s, w)(*pt(u + a, v), g) for a, g in ((-.0032, .0180), (0, .0232), (.0032, .0180)) for v in (-q * .62, q * .62)]; sh.grid(b, [e[0:2], e[2:4], e[4:6]], pid, closed=False, out=(s, 0, 0), dens=1.2)
    knob(b, (s * (w + .0145), y, z), (s, 0, 0), r * .42, .0035, 8)

SEL, SAF, TAKE = (.3650, .2360), (.5900, .0), (.7650, .2280)
def controls(b):
    lever(b, -1, SEL, WL, 180, .0820, .0270)                                                                          # left: one or all
    # the safety: a tab that slides in a slot under the receiver, right of the guard
    k = b.mark(); sh.prism(b, sh.stadium((.0820, .5450), (.0820, .6450), .0160, 4), lambda a, c, h: A(a, c, ZB - h), [(0, -.002), (.0015, .0030)], 'band', caps=(False, True), dens=.9)
    sh.box(b, (.0690, .5500, ZB - .0230), (.0950, .5900, ZB + .002), 'lever', .0040, 'z', seg=1, dens=1.4)
    for i in range(3): y = .5600 + i * .0100; sh.box(b, (.0705, y - .0024, ZB - .0265), (.0935, y + .0024, ZB - .0215), 'lever', .0010, 'x', seg=1, dens=.9)
    # pins through the lower half: the one in front holds both halves together
    y, z = TAKE; sh.turned(b, [(-.003, .0270), (.0070, .0270), (.0100, .0235)], 'pin', (WL, y, z), RIGHT, 16, caps=(False, True), dens=1.4); sh.turned(b, [(-.003, .0180), (.0120, .0180), (.0140, .0155)], 'pin', (-WL, y, z), LEFT, 12, caps=(False, True), dens=1.3)
    q = [(-(WL + .0060), y + .0205 * math.cos(t), z + .0205 * math.sin(t)) for t in np.radians(np.linspace(40, 320, 11))]; sh.tube(b, q, .0036, 'pin', 4, dens=.8)          # the spring ring on its left end
    for s in (1, -1):
        knob(b, (s * WL, .2560, .2060), (s, 0, 0), .0135, .0050); knob(b, (s * WL, -.0600, .2280), (s, 0, 0), .0135, .0050); knob(b, (s * WL, -.4300, .2100), (s, 0, 0), .0110, .0045)
    # the stock's catch at the back, and the eyes its rods run through
    sh.prism(b, sh.rect(.0520, .0400, .010, 2, (0, .2300)), behind(Y0 + .010), [(0, -.008), (0, .0120), (.004, .0170)], 'lever', caps=(False, True), dens=1.2)
    for s in (1, -1): sh.turned(b, [(-.008, .0300), (.0100, .0300), (.0135, .0265)], 'band', (s * .1050, Y0 + .010, HING[1]), BACK, 14, caps=(False, True), dens=1.0)
    # the loop for the strap, bent out of rod and welded under the front plate
    x = .0760; sh.tube(b, [(-x, BAR[0], ZB + .012), (-x, BAR[0], BAR[1] + .016), (-x + .013, BAR[0], BAR[1] + .001), (x - .013, BAR[0], BAR[1] + .001), (x, BAR[0], BAR[1] + .016), (x, BAR[0], ZB + .012)], .0115, 'rod', 7, dens=.9, caps=(False, False))
    for s in (1, -1): sh.turned(b, [(-.004, .0190), (.004, .0175), (.0100, .0125)], 'weld', (s * x, BAR[0], ZB), DOWN, 9, caps=(False, False), dens=.9)

TAPE = (-.480, -.060, .3930, .4780)
def label(b):
    """A strip of paper tape on the left flank, torn off at both ends."""
    y0, y1, z0, z1 = TAPE; rng = np.random.default_rng(6); n = 7; j = lambda y, z: [(y + e, c) for e, c in zip(rng.uniform(-.007, .007, n), z)]; L = np.r_[j(y0, np.linspace(z1, z0, n)), j(y1, np.linspace(z0, z1, n))]; c = A((y0 + y1) / 2, (z0 + z1) / 2); t = math.radians(-1.6); L = c + (L - c) @ A((math.cos(t), math.sin(t)), (-math.sin(t), math.cos(t)))
    sh.prism(b, L, side(-1, WU), [(0, -.0010), (0, .0022)], 'label', caps=(False, True), dens=1.5, side='labeledge')

ID = (-.315, .4400)
def number_plate(b):
    """A small etched plate on the right flank, held by four drive pins, one of them gone."""
    y, z = ID; sh.prism(b, sh.rect(.2700, .1060, .010, 3, ID), side(1, WU), [(0, -.0010), (0, .0030), (.0014, .0044)], 'idplate', caps=(False, True), dens=1.5)
    for i, (a, c) in enumerate(((-1, -1), (1, -1), (1, 1), (-1, 1))): i != 1 and knob(b, (WU + .0040, y + a * .1230, z + c * .0410), RIGHT, .0060, .0025, 7)
def body():
    b = sh.Obj('Body'); receiver(b); well(b); guard(b); sights(b); controls(b); label(b); number_plate(b); return b

# ── barrel ───────────────────────────────────────────────────────────────────
TH = (.8760, 1.0800, 12)                              # the thread: from, to, how many turns
def barrel():
    o = sh.Obj('Barrel', at=(0, BREECH, B)); c = (0, 0, B); y0, y1, n = TH; p = (y1 - y0) / n; crest, root = .0700, .0625
    L = [(.420, .0600), (.8050, .0600), (.8180, .0600), (.8180, .0960), (.8520, .0960), (.8570, .0910), (.8570, .0625)]; N = ['barrel', 'barrel', 'collar', 'collar', 'collar', 'collar']
    for i in range(n): a = y0 + i * p; L += [(a + .16 * p, root), (a + .62 * p, crest)]; N += ['thread'] * 2
    L += [(y1, root), (y1 + .003, .0580), (MUZ - .005, .0580), (MUZ, .0530)]; N += ['thread', 'barrel', 'barrel', 'barrel']
    k = o.mark(); sh.turned(o, L, N, c, FRONT, 18, split=2, bore=[(MUZ, .0405), (MUZ - .006, .0365), (MUZ - .20, .0365)], mouth_pid='crown', caps=(False, True), dens=1.0, bore_dens=.7)
    # behind: the chamber the open port shows
    sh.turned(o, [(-.440, .0600), (-BREECH - .005, .0600), (-BREECH, .0560)], 'barrel', c, BACK, 14, bore=[(-BREECH, .0410), (-BREECH - .012, .0385), (-BREECH - .12, .0385)], bore_pid='chamber', mouth_pid='crown', caps=(False, True), dens=.4, bore_dens=.5)
    # four notches in the collar for the armorer's spanner
    for i in range(4): a = math.radians(45 + 90 * i); u = A(math.cos(a), 0, math.sin(a)); v = A(-math.sin(a), 0, math.cos(a)); f = lambda p_, q, h, u=u, v=v: A(0, .8375 + p_, B) + v * q + u * h; sh.prism(o, sh.rect(.0420, .0260, 0, 2), f, [(0, .0930), (.0020, .0985)], 'collar', caps=(False, True), dens=.9)

# ── the bolt and its knob ────────────────────────────────────────────────────
def bolt():
    o = sh.Obj('Bolt', at=(0, KY, .575), slides=BACK, far=FAR); o.moves['handle'] = [0.0, KY, .64]; x = .1200; zt = ZT - .0270
    k = o.mark(); sh.box(o, (-x, -.135, .3380), (x, BREECH - .002, zt), 'bolt', .0060, 'y', r=.012, seg=1, dens=.9)
    cut(o, k, lambda t: sh.turned(t, [(0, .0400), (.0080, .0400), (.05, .0400)], 'boltcut', (0, BREECH - .0100, B), FRONT, 14, dens=.8),                                       # the breech face
        *[lambda t, z=z: sh.box(t, (.1160, -.20, z), (.14, BREECH - .055, z + .010), 'boltcut', 0, 'y', seg=1, dens=.8) for z in (.4060, .4300)])
    sh.box(o, (-.1180, BREECH - .012, zt - .0480), (.1180, .6000, zt - .0015), 'bolt', .0050, 'y', r=.010, seg=1, dens=.6); sh.box(o, (-.1160, BREECH - .012, .3400), (-.0820, .5985, zt - .020), 'bolt', .0050, 'y', seg=1, dens=.35)          # it reaches round the barrel, open toward the port
    sh.box(o, (.1100, .0600, .4480), (.1245, BREECH + .0060, .4680), 'extractor', .0030, 'x', seg=1, dens=1.3); knob(o, (.1240, .0780, .4580), RIGHT, .0065, .0025, 7)
    # the knob: a post through the slot, a round head, and through that a groove to aim along
    sh.turned(o, [(zt - .004, .0215), (ZT + .0180, .0215)], 'neck', (0, KY, 0), UP, 12, caps=(False, False), dens=1.0)
    k = o.mark(); sh.turned(o, [(ZT + .0070, KR - .010), (ZT + .0120, KR - .004), (ZT + .0180, KR), (.6700, KR), (.6780, KR - .0045), (.6820, KR - .013)], 'knob', (0, KY, 0), UP, 24, dens=1.45, cap_dens=1.4)
    cut(o, k, lambda t: sh.prism(t, np.r_[[(-.0320, .74), (-.0320, .6520)], [(.0320 * math.cos(a), .6480 + .0190 * math.sin(a)) for a in np.radians(np.linspace(190, 350, 8))], [(.0320, .6520), (.0320, .74)]], sh.through('y'), [(0, KY - .12), (0, KY + .12)], 'groove', dens=1.3))

# ── the magazine ─────────────────────────────────────────────────────────────
def magazine():
    g = sh.Obj('Mag', at=(0, WY, WZ), slides=DOWN, far=.86); top = .3260; long = top - MAGLOW; w, d = .1540, .2160
    m = sh.magazine(g, (WY, top), long, d, w, 'mag', r=.020, wall=.0085, open=.060, foot=None, dens=.85)
    # pressed ribs: two long ones a side, and one across at the height where it stops against the well
    for s in (1, -1):
        f = m.side(s)
        for c in (-.0680, .0680): sh.stamp(g, sh.stadium((.715, c), (long - .075, c), .0125, 4), f, 'mag', .0055, .0070, 1.0)
        sh.prism(g, sh.rect(.012, d * .72, .004, 2, (.6830, 0)), f, [(0, -.002), (.002, .0050)], 'mag', caps=(False, True), dens=.9)
    # its foot
    sh.prism(g, sh.rect(w + .026, d + .034, .024, 3, (0, WY + .004)), floor(0), edge(MAGLOW - .0170, MAGLOW + .0080, .0045, seg=1), 'magfoot', dens=1.0); sh.prism(g, sh.rect(.0560, .0700, .010, 2, (0, WY)), lambda a, c, h: A(a, c, MAGLOW - .0170 - h), [(0, -.002), (.002, .0040)], 'magfoot', caps=(False, True), dens=.8)
    # what lies on top: the last round, half held by the lips, and the one under it
    y = WY - .0980; sh.cartridge(g, (.0100, y, top - .0050), FRONT, .1960, .0375, seg=12, neck=.92, tip=.70, dens=.7); sh.cartridge(g, (-.0230, y, top - .0610), FRONT, .1960, .0375, seg=8, neck=.92, tip=.70, dens=.4)
    for s in (1, -1): sh.prism(g, R([(-.090, 0), (.020, 0), (.052, -.014), (-.090, -.014)], 0), lambda a, c, h, s=s: A(s * (w / 2 - .003 - h), WY + a, top + .014 + c), [(0, 0), (.002, .0260)], 'mag', dens=.8)

# ── trigger, stock, strap ────────────────────────────────────────────────────
def trigger():
    o = sh.Obj('Trigger', at=(0, .2560, .2060), turns=RIGHT, degrees=-14); q = sh.spline([(.2560, .2060), (.2570, .1600), (.2620, .1150), (.2740, .0750), (.2930, .0400), (.3120, .0130)], 9); s = np.linspace(0, 1, 9)
    sh.sweep(o, q, np.interp(s, [0, .3, .8, 1], [.0150, .0260, .0280, .0220]), np.interp(s, [0, .3, .7, 1], [.0170, .0150, .0110, .0080]), .0045, 'trigger', dens=1.4, crown=.0020)
def stock():
    y, z = HING; o = sh.Obj('Stock', at=(0, y, z), slides=BACK, far=.90); r = .0175; x = .1050
    for s in (1, -1): sh.turned(o, [(y, r), (.345, r), (.352, r - .005)], 'rod', (s * x, 0, z), FRONT, 8, dens=.35, caps=(False, True))
    # the hinge: a cross tube with two knuckles, and the rivet's ends
    sh.turned(o, [(-.128, .0190), (-.124, .0235), (-.070, .0235), (-.066, .0180), (.066, .0180), (.070, .0235), (.124, .0235), (.128, .0190)], 'hinge', (0, y, z), RIGHT, 12, dens=1.0); [knob(o, (s * .1270, y, z), (s, 0, 0), .0125, .0060, 8) for s in (1, -1)]
    # the shoulder piece, folded up against the back plate: one bent rod, its feet pressed flat round the hinge
    Y = y - .0060; w = .0970; P = [(w, Y, z + .010), (w, Y - .004, z + .075), (w, Y - .004, z + .150), (w - .006, Y - .004, z + .190), (w - .024, Y - .004, z + .218), (w - .052, Y - .004, z + .2280)]; P = P + [(0, Y - .004, z + .2290)] + [(-a, b, c) for a, b, c in P[::-1]]; sh.tube(o, P, r, 'rod', 8, dens=1.0, caps=(False, False), up=(0, 1, 0))
    for s in (1, -1): sh.box(o, (s * (w - .020), y - .0260, z - .006), (s * (w + .020), y - .002, z + .042), 'hinge', .0060, 'x', seg=1, dens=1.0)
    # broken once and mended: brass run into the break, copper wire round it
    sh.turned(o, [(.0840, .0180), (.0880, .0225), (.1230, .0235), (.1290, .0180)], 'braze', (-w, Y - .004, z), UP, 9, caps=(False, False), dens=1.1)
    sh.coil(o, lambda s, t: A(-w + .0235 * math.cos(t), Y - .004 + .0235 * math.sin(t), z + s), .0930, .1200, 4, .0048, 'wire', 9, 4, 1.0)
LOOP = [(.7900, .1410), (.7700, .1280), (.7560, .0850), (.7420, .0150), (.7360, -.0700), (.7440, -.1550), (.7680, -.2260), (.8080, -.2640), (.8480, -.2520), (.8740, -.2000), (.8830, -.1150), (.8730, -.0250), (.8480, .0550), (.8190, .1100), (.8060, .1310), (.7900, .1410)]
def strap():
    """A loop of canvas webbing for the other hand, sewn shut, with a steel buckle."""
    o = sh.Obj('Strap', at=(0, *BAR), turns=RIGHT, degrees=20); u = np.linspace(0, 1, 27); q = sh.spline(LOOP, t=u); q[-1] = q[0]; rng = np.random.default_rng(4); w = .0600 + rng.normal(size=27) * .0007
    sh.sweep(o, q, w, .0075, .0030, 'strap', dens=1.05, caps=(False, False), cx=np.sin(u * 9) * .0022)
    # where its end is sewn on: a second layer on the front run
    v = np.linspace(.60, .80, 7); p = sh.spline(LOOP, t=v); t = np.gradient(p, axis=0); t /= np.linalg.norm(t, axis=1)[:, None]; n = np.stack([t[:, 1], -t[:, 0]], 1); sh.sweep(o, p + n * .0125, .0580, .0070, .0030, 'strapend', dens=1.15)
    # the buckle: a frame of flat steel with a bar in it, on the front run above the seam
    c, d = sh.spline(LOOP, t=[.855])[0], None; e = sh.spline(LOOP, t=[.835, .875]); d = e[1] - e[0]; d /= np.linalg.norm(d); n = A(d[1], -d[0]); f = lambda a, b_, h: A(a, *(c + d * b_ + n * h))
    sh.prism(o, sh.rect(.1620, .0760, .012, 3), f, edge(-.0110, .0165, .0035, seg=1), 'buckle', [sh.Hole(sh.rect(.1240, .0180, .005, 2, (0, z)), .002, dens=.7) for z in (-.0185, .0185)], 1.2)

def shape(folder=HERE):
    G = sh.begin(folder, NAME, CLASS); body(); barrel(); bolt(); magazine(); trigger(); stock(); strap(); return G
POINTS = dict(Grip=(0, 0, 0), Muzzle=(0, MUZ, B), Sight=(0, SY, AIM), Support=(0, .8050, -.0750), Eject=(WU, (PORT[0] + PORT[1]) / 2, (PORT[2] + PORT[3]) / 2))
