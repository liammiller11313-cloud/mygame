"""pair.py: the shape of the two Dual Pistols (DualBerettasL, DualBerettasR), the owner's compact all-steel ones: the slide runs INSIDE the frame's high rails and is stepped in thinner at its front end, a round open hammer, a safety and a slide stop on both sides, a big guard, flat dark grips.
A prop for a video game: the outside, and what a moved piece lets one see. Both guns call shape() from here; what differs between them is their paint.

Written in millimeters of the real gun: u from the slide's back end toward the muzzle, v from the slide's top downward; at(u, v, x) gives studs (6.5 to a meter) with (0, 0, 0) in the middle of the closed hand. x is in studs at once."""
import math
import numpy as np, shape as sh, pistols
from pistols import hull, tool
UP, DOWN, BACK, FRONT, RIGHT, LEFT = (0, 0, 1), (0, 0, -1), (0, -1, 0), (0, 1, 0), (1, 0, 0), (-1, 0, 0)

K = .93                                                # it is the compact model: everything is written at full service size and made that much smaller at the end
MM, U0, V0 = .0065, 11., 70.
TALL = 1.13                                            # the owner's slide and frame are that much taller than the real gun's; what hangs under them starts lower and ends where it did
warp = lambda v: np.where(np.asarray(v, float) < 35, np.asarray(v, float) * TALL, 35 * TALL + (np.asarray(v, float) - 35) * (121.5 - 35 * TALL) / 86.5)
unwarp = lambda w: np.where(w < 35 * TALL, w / TALL, 35 + (w - 35 * TALL) * 86.5 / (121.5 - 35 * TALL))
Y, Z = (lambda u: (u - U0) * MM), (lambda v: float((V0 - warp(v)) * MM))
def P(*q): return [(Y(a), Z(b)) for a, b in q]
def at(u, v, x=0.0): return np.array([x, Y(u), Z(v)])
FW, SW, NW, GW = .0860, .0752, .0655, .0480            # half as wide: the frame, the slide, the slide's thinner front end, the guard
BORE, ROD, BREECH, MUZZLE, FAR = 9.6, 22.6, 62., 175., .262
LEAN = math.radians(17.0); D, F = np.array([-math.sin(LEAN), -math.cos(LEAN)]), np.array([math.cos(LEAN), -math.sin(LEAN)]); M0 = np.array([Y(33.4), Z(20)])
def mag_at(x, f, a): q = M0 + D * a + F * f; return np.array([x, q[0], q[1]])
side = lambda s: (lambda a, b, h: np.array([s * h, a, b]))
def bx(t, x0, x1, u0, u1, v0, v1, pid, bev=.002, axis='x', dens=.5, seg=1, r=None): sh.box(t, (x0, Y(u0), Z(v1)), (x1, Y(u1), Z(v0)), pid, bev, axis, seg=seg, dens=dens, r=r)

# ── the frame ────────────────────────────────────────────────────────────────
OUT = [(133.5, 17.6, .003), (133.5, 30.6, .008), (131.2, 33.2, .012), (109, 33.5, .013), (106, 34.7, .013), (90, 35.2, .013), (72, 35.2, .013), (60, 35.4, .014), (53, 37, .018), (48.8, 41, .024), (46.4, 47, .028), (44.2, 54, .032), (41.6, 60, .036), (39.2, 66, .038), (36.7, 74, .038), (34.0, 83, .038), (31.3, 92, .038), (28.7, 101.5, .038), (26.6, 111, .036), (24.8, 117, .030), (24.0, 120.3, .018), (22.4, 121.3, .010), (0, 121.5, .008), (-23, 121.5, .010), (-25, 120.3, .018),
       (-25.2, 116, .030), (-23.3, 106, .036), (-20.7, 95, .038), (-17.7, 84, .038), (-15, 74, .038), (-12.8, 64, .038), (-11.6, 55, .036), (-11.8, 47, .034), (-13.4, 41, .032), (-16.4, 36.6, .028), (-19.6, 33.9, .024), (-22.2, 31.9, .026), (-23.4, 29.4, .036), (-22.6, 26.9, .030), (-19.5, 25.4, .014), (-13, 24, .010), (-9.5, 21.8, .008), (-8, 17.9, .006), (0, 17.6, .005), (45, 17.6, .005), (90, 17.6, .005)]
TANG = {(-16.4, 36.6): (-12.6, 34.6), (-19.6, 33.9): (-15.2, 32.3), (-22.2, 31.9): (-17.0, 30.8), (-23.4, 29.4): (-17.7, 29.4), (-22.6, 26.9): (-17.4, 28.1), (-19.5, 25.4): (-16.4, 27.1)}          # round behind, seen from above too
def well(t, more=0.0): sh.prism(t, sh.rect(.120 + 2 * more, .206 + 2 * more, .028, 3), mag_at, [(0, -.09), (0, .80)], 'well', dens=.35)
def body():
    b = sh.Obj('Body'); m = b.mark(); a = np.array(OUT); L0 = np.array(P(*a[:, :2])); r = a[:, 2]; L1 = L0 + sh.inward_normals(L0) * r[:, None]
    for (u, v), q in TANG.items(): L1[[k for k, p in enumerate(OUT) if p[:2] == (u, v)][0]] = P(q)[0]
    hull(b, L0, L1, FW, r, 'frame', 3, [(0, 9), (9, 22), (22, 25), (25, 39), (39, len(L0))])
    cut = lambda *q: sh.carve(b, tool(*q), m)
    cut(lambda t: bx(t, -.0770, .0770, -40, 150, 5, 23.2, 'inside', .001, 'z', .6)); cut(lambda t: sh.prism(t, sh.rounded([(-.0515, Z(29.1)), (.0515, Z(29.1)), (.0515, Z(14)), (-.0515, Z(14))], (.024, .024, 0, 0), 3), sh.through('y'), [(0, Y(60)), (0, Y(150))], 'inside', dens=.5))
    cut(lambda t: well(t, .0070)); cut(lambda t: bx(t, -.0300, .0300, 45, 73, 27, 47, 'inside', .003, 'x', .5))
    cut(lambda t: sh.prism(t, sh.rounded(P((4, 5), (4, 31), (-9, 31), (-14.5, 28.4), (-18.5, 27), (-40, 26), (-40, 5)), .008, 2), sh.through('x'), [(0, -.0290), (0, .0290)], 'inside', dens=.7))                               # where the hammer swings
    guard(b); fittings(b); return b
def guard(b):
    arc = lambda q, n: [tuple(p) for p in sh.spline(np.array(P(*q)), n)]; O = P((91.2, 30), (91.7, 48)) + arc([(91.6, 55), (89.0, 62.2), (80, 65.9), (67, 67.1), (54, 65.4), (45.5, 61.4), (39.5, 55)], 16) + P((43, 38), (50, 30))
    H = P((86.4, 33), (86.5, 48)) + arc([(86.3, 54), (83.6, 59.8), (76, 62.2), (66, 62.8), (56.5, 61.3), (50.5, 57.4), (47.4, 51)], 16) + P((49, 42), (55, 35), (59, 33))
    sh.prism(b, np.array(O), sh.through('x'), [(.0120, -GW), (.0035, -GW + .0040), (0, -GW + .0120), (0, GW - .0120), (.0035, GW - .0040), (.0120, GW)], 'guard', [sh.Hole(np.array(H), .0080, dens=1.0)], 1.1)

def fittings(b):
    T = sh.Twins()
    # on both sides, in front: the slide stop, a plate on its pin with a wedge for the thumb; behind it, over the trigger, the safety with a shelf that stands far out
    for s in (-1, 1):
        sh.prism(b, sh.rounded(P((71.5, 19.2), (71.5, 27.6), (75, 29.4), (90, 28.8), (96, 30.4), (102, 28.6), (103, 24), (100.5, 20), (95, 19.2)), (.010, .010, .012, .02, .02, .02, .018, .016, .012), 2), side(s), [(0, FW - .0010), (.0022, FW + .0072)], 'lever', caps=(False, True), dens=1.3)
        g = lambda a, h, c, s=s: np.array([s * (FW + h), Y(a), Z(c)]); lo = [g(73, .005, 20.6), g(91, .005, 20.6), g(91, .005, 28.4), g(73, .005, 28.4)]; mi = [g(74, .0300, 21.8), g(77.4, .0310, 21.8), g(77.0, .0300, 26.8), g(74, .0290, 26.8)]
        ring = lambda q, t: np.array([a + (c - a) * e for a, c in zip(q, np.roll(np.array(q), -1, 0)) for e in (t, 1 - t)]); I = sh.grid(b, [ring(lo, .02), ring([l + (m - l) * .88 for l, m in zip(np.array(lo), np.array(mi))], .06), ring([m + (np.mean(mi, 0) - m) * .10 for m in np.array(mi)], .16)], 'lever', dens=1.4); sh.cap(b, I[-1], 'lever', (s, 0, 0), 1.4)
        sh.turned(b, [(.002, .0175), (.0100, .0175), (.0122, .0152)], 'stoppin', at(97.6, 24.6, s * FW), (s, 0, 0), 16, caps=(False, True), dens=1.2)
        sh.prism(b, sh.rounded(P((41.5, 20.0), (41.5, 27), (46, 31.4), (58, 31.8), (65.4, 28), (66.4, 22.6), (63, 19.4), (56, 18.8), (44, 18.8)), (.012, .016, .02, .02, .016, .014, .012, .02, .008), 2), side(s), [(0, FW - .0010), (.0022, FW + .0072)], 'safety', caps=(False, True), dens=1.3)
        sh.prism(b, sh.rounded(np.array([(FW + .003, Y(59.5)), (FW + .003, Y(42.2)), (FW + .0300, Y(42.2)), (FW + .0470, Y(45.6)), (FW + .0440, Y(50.5)), (FW + .0220, Y(56.5))]) * (s, 1), (0, 0, .020, .016, .02, .03), 2), lambda x, y, h: np.array([x, y, Z(25.0) + h]), sh.soft_edge(-.0135, .0135, .0050, seg=2), 'safety', dens=1.4)
        sh.turned(b, [(.002, .0125), (.0100, .0125), (.0120, .0105)], 'stoppin', at(60.4, 24.6, s * FW), (s, 0, 0), 14, caps=(False, True), dens=1.2)
        for u, v, r in ((68, 32.6, .0105), (-4.5, 26, .0135)):
            with T: sh.plate(b, sh.circle(r, 14), sh.look_frame(at(u, v, s * FW), (s, 0, 0)), [(0, -.002), (0, .0012), (.0025, .0030)], 'pin', 1.2)
    # the magazine's catch
    sh.turned(b, [(-.004, .0290), (.0030, .0290), (.0050, .0270)], 'boss', at(36.2, 50.5, -FW), LEFT, 18, caps=(False, True), dens=1.2)
    for s, r in ((-1, .0225), (1, .0170)): sh.turned(b, [(-.006, r), (.0135 if s < 0 else .0040, r), (.0165 if s < 0 else .0060, r - .0035)], 'button', at(36.2, 50.5, s * FW), (s, 0, 0), 16, caps=(False, True), dens=1.3)
    # inside: what an open slide shows
    sh.prism(b, sh.rounded(P((63, 23.5), (90, 23.5), (86, 32), (66, 32)), .004, 2), sh.through('x'), sh.soft_edge(-.0550, .0550, .003, seg=1), 'block', dens=.6)
    for s in (1, -1): sh.prism(b, np.array([(min(s * .0600, s * .0800), Z(24)), (max(s * .0600, s * .0800), Z(24)), (max(s * .0600, s * .0800), Z(22.4)), (min(s * .0600, s * .0800), Z(22.4))]), sh.through('y'), [(0, Y(-7)), (0, Y(16))], 'block', dens=.5)
    sh.prism(b, sh.rounded(P((14.0, 26), (14.0, 17), (12.4, 15.6), (9, 17), (6.5, 26)), .003, 2), side(-1), sh.soft_edge(.0300, .0400, .002, seg=1), 'block', dens=.8); bx(b, -.0560, .0560, -1, 10.5, 24.6, 32, 'block', .003, 'x', .5)

# ── the barrel ───────────────────────────────────────────────────────────────
def barrel():
    r = sh.Obj('Barrel', at=at(BREECH, BORE)); c = (0, 0, Z(BORE))
    sh.turned(r, [(Y(62), .0385), (Y(62.4), .0405), (Y(93), .0405), (Y(95.5), .0360), (Y(MUZZLE - .9), .0360), (Y(MUZZLE), .0325)], 'barrel', c, FRONT, 28, bore=[(Y(MUZZLE), .0262), (Y(MUZZLE - .8), .0222), (Y(MUZZLE - 28), .0218)], mouth_pid='crown', caps=(False, True), dens=1.1)
    sh.turned(r, [(.0, .0385), (.0030, .0370)], 'breech', at(BREECH, BORE), BACK, 22, bore=[(.0030, .0310), (.0005, .0295)], caps=(False, True), mouth_pid='breech', bore_pid='chamberbore'); sh.cap(r, r.add([at(BREECH, BORE) + np.array([x, -.0016, z]) for x, z in sh.circle(.0310, 22)]), 'chamberbore', BACK, .8)
    sh.prism(r, sh.rounded(P((63.5, 13), (90, 13), (88, 21), (81, 22.6), (74, 27.5), (69, 27.5), (66, 21)), .006, 2), sh.through('x'), sh.soft_edge(-.0340, .0340, .003, seg=1), 'block', dens=.7)
    c = (0, 0, Z(ROD)); sh.turned(r, [(Y(88), .0190), (Y(166), .0190)], 'spring', c, FRONT, 16, dens=.8); sh.turned(r, [(Y(165.5), .0208), (Y(170.6), .0208), (Y(171.4), .0190)], 'rod', c, FRONT, 18, bore=[(Y(171.4), .0095), (Y(170.6), .0085)], bore_pid='slot', dens=.9, mouth_pid='rod'); return r

# ── the slide ────────────────────────────────────────────────────────────────
def profile(low, w, v0, flat, top, n=7):
    """A slide's section: the points of its lower half, then an even curve over its shoulder to the flat band on top. (x, z), both sides."""
    t = np.radians(np.linspace(0, 90, n)); half = list(low) + [(flat + (w - flat) * math.cos(a) ** .8, top + (v0 - top) * (1 - math.sin(a) ** .8)) for a in t]; K = [(x, Z(v)) for x, v in half]; return np.array(K + [(-x, z) for x, z in K[::-1]])
def slide():
    s = sh.Obj('Slide', at=at(BREECH, BORE), slides=BACK, far=FAR); m = s.mark(); K = profile([(SW - .003, 22.6), (SW, 22.0)], SW, 9.0, .0230, 0)
    sh.prism(s, K, sh.through('y'), [(.0030, Y(-2.4)), (0, Y(-1.8)), (0, Y(136.4)), (.0022, Y(137.2))], 'slide', longest=.30, side_dens=1.15, dens=1.1)
    def cutter(m): return lambda *q: sh.carve(s, tool(*q), m)
    cut = cutter(m)
    back = lambda t: sh.prism(t, sh.rounded(P((14, -6), (8.4, -1.2), (3.4, .5), (-.4, 3.0), (-2.2, 7.4), (-3.0, 13.4), (-12, 14), (-12, -6)), (0, .03, .05, .04, .04, .01, 0, 0), 3), sh.through('x'), [(0, -.2), (0, .2)], 'slide', dens=1.2); cut(back)
    cut(lambda t: bx(t, -.0270, .0270, -12, 6.6, 3.2, 40, 'hammerway', .004, 'y', .9)); cut(lambda t: bx(t, -.0270, .0270, -12, 60.5, 10.2, 40, 'channel', .004, 'y', .5)); cut(lambda t: bx(t, -.0345, .0345, 14, 63, 14.4, 40, 'channel', .003, 'y', .4)); cut(lambda t: bx(t, -.0430, .0430, 13, 63, 17.6, 40, 'channel', .001, 'y', .4)); cut(lambda t: bx(t, -.0430, -.0240, 5.0, 63, 14.0, 40, 'channel', .001, 'y', .4))
    cut(lambda t: bx(t, -.0525, .0525, BREECH, 145, 3.0, 40, 'channel', .001, 'y', .5, r=.022))
    W = P((BREECH + .3, -8), (BREECH + .3, 9.4), (64.6, 11.8), (85, 11.8), (90.5, 9.6), (94, 4.4), (95.6, -8)); cut(lambda t: sh.prism(t, sh.rounded(W, (0, .006, .010, .02, .03, .03, 0), 3), sh.through('x'), [(0, -.0300), (0, .2)], 'portcut', dens=1.0))
    for q in (1, -1): cut(lambda t: sh.prism(t, sh.rounded(P((6.6, 6.4), (31.6, 6.4), (31.6, 20.4), (6.6, 20.4)), .004, 2), side(q), [(0, SW - .0050), (0, .2)], 'serrbed', dens=1.0))
    sh.turned(s, [(-.002, .0110), (.0040, .0110), (.0056, .0090)], 'firingpin', at(6.6, 7.6), BACK, 12, caps=(False, True), dens=1.4)
    # the front end: thinner all round, with the round tunnel of the recoil spring hanging under it
    K = profile([(.0300, 28.4), (.0415, 27.4), (.0480, 25.2), (.0495, 18.4), (.0515, 17.5), (NW - .002, 17.2), (NW, 16.8)], NW, 9.8, .0190, .8)
    sh.prism(s, K, sh.through('y'), [(0, Y(136.0)), (0, Y(168.6)), (.0028, Y(169.7)), (.0060, Y(170.2))], 'nose', [sh.Hole(sh.circle(.0402, 26) + (0, Z(BORE)), .0020, dens=.6), sh.Hole(sh.circle(.0228, 18) + (0, Z(ROD)), .0016, dens=.6)], dens=1.1, longest=.30)
    for q in (1, -1): lo, hi = Z(20.2), Z(6.6); sh.serrations(s, lambda a, z, h: np.array([q * (SW - .0050 + h), Y(6.8) + a, lo + z]), 24.6 * MM, hi - lo, 13, 'serr', .0050, dens=1.0, flat=.40, soft=.003)
    sh.prism(s, sh.rounded(P((46, 9.6), (67, 9.6), (68, 10.6), (68, 13.4), (46, 13.4)), (.004, .003, .003, .003, .004), 2), side(1), [(0, SW - .006), (0, SW + .0045), (.0024, SW + .0068)], 'extractor', caps=(False, True), dens=1.3); sh.pin(s, at(49.5, 11.5, SW + .0065), RIGHT, .0060, .0014, seg=8); return s
def sight_rear():
    s = sh.Obj('SightRear', at=at(BREECH, BORE), slides=BACK, far=FAR); L = [(-.0530, Z(2.0)), (.0530, Z(2.0)), (.0500, Z(-1.2)), (.0455, Z(-5.6)), (.0135, Z(-5.6)), (.0135, Z(-2.2)), (-.0135, Z(-2.2)), (-.0135, Z(-5.6)), (-.0455, Z(-5.6)), (-.0500, Z(-1.2))]
    sh.prism(s, sh.rounded(L, (0, 0, .010, .005, .002, .001, .001, .002, .005, .010), 2), lambda a, b, h: np.array([a, h + max(b - Z(-1.2), 0) * .22 * (1 if h > Y(8) else 0) * -1, b]), sh.soft_edge(Y(5.4), Y(14.2), .0030, seg=1), 'sight', dens=1.5)
    for x in (-.0300, .0300): sh.plate(s, sh.circle(.0078, 10), sh.look_frame((x, Y(5.4), Z(-3.0)), BACK), [(0, -.001), (.0006, .0010)], 'dot', 2.0)
    return s
def sight_front():
    s = sh.Obj('SightFront', at=at(BREECH, BORE), slides=BACK, far=FAR)
    sh.prism(s, sh.rounded(P((153.5, 1.6), (154.6, -4.6), (158.4, -5.2), (164.8, -3.0), (166.6, 1.6)), (0, .004, .010, .014, 0), 3), sh.through('x'), sh.soft_edge(-.0120, .0120, .0028, seg=1), 'sight', dens=1.2)
    a, b = np.array(P((153.5, 1.6), (154.6, -4.6))); d = b - a; n = np.array([0, -d[1], d[0]]); n = n if n[1] < 0 else -n; sh.plate(s, sh.circle(.0082, 12), sh.look_frame((0, *(a * .32 + b * .68)), n), [(0, -.001), (.0006, .0012)], 'dot', 2.0); return s

# ── the small moving ones ────────────────────────────────────────────────────
PIV, HC, HR = (-4.5, 25.0), (-12.6, 12.4), 4.7
def hammer():
    o = sh.Obj('Hammer', at=at(*PIV), turns=RIGHT, degrees=45, rest='down'); c = np.array(P(HC)[0]); t = np.radians(np.linspace(52, 292, 17)); ring = np.stack([c[0] + HR * MM * np.cos(t), c[1] + HR * MM * np.sin(t)], 1); fr = sh.rounded(P((-4.5, 29.2), (-1.0, 26.6), (.4, 20.5), (3.4, 17), (3.4, 11.2), (-.5, 9.6), (-6.0, 11.2)), (.012, .012, .02, .010, .006, .010, .02), 2); bk = np.array(P((-9.6, 18.8), (-9.4, 23), (-8.6, 26.8), (-6.8, 29)))
    L = np.r_[fr, ring, bk]; sh.prism(o, L, sh.through('x'), sh.soft_edge(-.0215, .0215, .0040), 'hammer', [sh.Hole(sh.circle(2.35 * MM, 16) + c, .0025, dens=.8)], 1.4); return o
TP = (62., 30.5)
def trigger():
    o = sh.Obj('Trigger', at=at(*TP), turns=RIGHT, degrees=-12); p = P((60.5, 29.5), (61.6, 36), (60.8, 43), (59.4, 49), (59.8, 54.4), (62.4, 58.4), (64.6, 60.2)); k = 12; q = sh.spline(p, k); s = np.linspace(0, 1, k)
    sh.sweep(o, q, np.interp(s, [0, .4, .85, 1], [.0245, .0265, .0260, .0190]), np.interp(s, [0, .2, .55, .85, 1], [.0270, .0215, .0140, .0085, .0055]), .0050, 'trigger', dens=1.3, crown=.0022); return o

PANEL = [(39.5, 25.6), (35.8, 38), (32.0, 47.5), (31.4, 55), (31.2, 66), (29.6, 76), (27.4, 86), (24.8, 96), (21.2, 108), (19.0, 116.4), (-21.6, 116.4), (-21.2, 106), (-17.6, 93), (-14.2, 80), (-10.6, 67), (-8.6, 55), (-8.6, 46), (-6.2, 38), (0, 30.4), (8, 25.2), (36.5, 23.8)]
ROUND = (.014, .05, .03, .03, .1, .1, .1, .1, .04, .010, .012, .04, .1, .1, .1, .06, .04, .05, .05, .04, .012)
SCREW = (7.5, 72.)
def grip():
    o = sh.Obj('Grip', at=at(9, 68)); L = sh.rounded(P(*PANEL), ROUND, 2); L = L[np.r_[True, np.linalg.norm(np.diff(L, axis=0), axis=1) > 1e-4]]
    for s, turn in ((1, 35), (-1, 118)): sh.prism(o, L, side(s), [(0, FW - .0120), (0, .0940), (.0050, .1005), (.0170, .1035)], 'panel', [], 1.25, side_dens=.8); sh.screw(o, at(*SCREW, s * .1033), (s, 0, 0), .0255, turn, 'slot', .0040, .0032, .0034, seg=18)
    return o
def magazine():
    g = sh.Obj('Mag', at=tuple(mag_at(0, 0, 0)), slides=(0, *D), far=.80); pistols.magazine(g, mag_at, LEAN, .0600, .1030, (Z(20) - Z(122)) / math.cos(LEAN), (Y(19.6), Z(21.0)))
    F_ = [(-.1040, -25.6), (.1040, -25.6), (.1040, 13), (.0640, 27.0), (-.0640, 27.0), (-.1040, 13)]; sh.prism(g, sh.rounded([(x, Y(u)) for x, u in F_], (.030, .030, .03, .02, .02, .03), 3), lambda x, y, h: np.array([x, y, Z(122.0) - h]), [(.0040, 0), (0, .0040), (0, .0270), (.0060, .0390), (.0140, .0440)], 'magfoot', dens=1.0)
    return g

def shape(folder, name):
    G = sh.begin(folder, name, 'Pistol'); body(); barrel(); slide(); sight_rear(); sight_front(); hammer(); trigger(); grip(); magazine()
    for o in G.objs.values():
        o.v = [tuple(K * np.array(p)) for p in o.v]; o.at = tuple(K * np.array(o.at))
        if 'far' in o.moves: o.moves['far'] = round(o.moves['far'] * K, 4)
    return G
t3 = lambda p: tuple(round(float(q) * K, 5) for q in p)
POINTS = dict(Grip=(0, 0, 0), Muzzle=t3(at(MUZZLE + 1, BORE)), Sight=t3(at(9.5, -6.4)), Support=t3(at(31, 78)))
EXTRA = {'SightRear': {'on': 'Slide'}, 'SightFront': {'on': 'Slide'}}
