"""gun.py: the shape of the MP7A1, the owner's small machine pistol with its stock drawn out. A prop for a video game: the outside, and what a moved piece lets one see.

Studs, 5.9 to a meter, muzzle +Y, top +Z, right side +X, (0, 0, 0) = the middle of the closed hand. Every place was read off the owner's picture (work/meas.py).
Body (the housing with its rail, the handle, the guard, the levers) · Barrel · Muzzle · Stock (slides in on two rods) · Guard (the folded front grip) · SightRear · SightFront · Mag · Bolt · Charge · Trigger."""
import sys, os, math
HERE = os.path.dirname(os.path.abspath(__file__))
import numpy as np, shape as sh, ar15 as ar
from poly import nub, flat_pin, plate, pocket, bars, NUBS
UP, DOWN, BACK, FRONT, RIGHT, LEFT = (0, 0, 1), (0, 0, -1), (0, -1, 0), (0, 1, 0), (1, 0, 0), (-1, 0, 0)
NAME, CLASS = 'MP7A1', 'SMG'; A = lambda *q: np.asarray(q, float); side = ar.side; cut = ar.cut; R = sh.rounded; edge = sh.soft_edge

# ── the numbers everything hangs on ──────────────────────────────────────────
B, MUZ = .465, 1.798                                 # the bore, the muzzle
W, WT = .142, .098                                   # half as wide: the flanks; the top where the rail stands
Y0, ZT, RAIL = -.792, .7560, .7980                   # its back, its flat top, the top of the rail's teeth
PORT = (.170, .470, .535, .650)                      # the ejection port
AIM = .893
ROD = (.0970, .546)                                  # the stock's rods: how far out, how high
FAR, BOLT, CHG = .890, .290, .300                    # how far the stock, the bolt and the handle run
SELC, CATCH, REL = (.150, .378), (.300, .450), (.212, .262)          # selector, bolt catch, magazine catch
MW = .0700
GC = .0460                                           # the middle of the magazine, from front to back
def section(z):
    """How wide the housing is at a height: upright flanks, a break, and a roof that leans in."""
    return np.interp(z, [.26, .30, .40, .520, .526, .640, .757], [W - .012, W - .002, W - .002, W, W - .006, W - .010, WT])
def body():
    b = sh.Obj('Body'); k = b.mark()
    lean = lambda a, z, h: A(h * section(z) / W, a, z)
    # the housing in two shells: the lower one upright, the upper one leaning in; between them the step that runs along the whole gun
    low = [(Y0, .284), (Y0, .5230), (1.386, .5230), (1.420, .4180), (1.426, .3050), (1.404, .2540), (1.376, .2860), (1.336, .4120), (1.262, .4120), (1.215, .3850), (.560, .3560), (.236, .3480), (.236, .3000), (-.200, .2720)]
    sh.prism(b, R(low, (.012, 0, 0, .04, .02, .016, .03, .02, .01, 0, 0, 0, 0, .02), 2), sh.through('x'), edge(-W, W, .012, seg=1), 'lower', longest=.8, dens=1.1, side_dens=.8)
    T = [lambda t: well(t, .013)]
    T += [lambda t: sh.turned(t, [(1.20, .0525), (1.382, .0525), (1.52, .0525)], 'nose', (0, 0, B), FRONT, 16, dens=.6), lambda t: sh.box(t, (-.0760, -.470, .30), (.0760, .640, .60), 'inside', 0, 'y', seg=1, dens=.35)]
    cut(b, k, *T); k = b.mark()
    top = [(Y0, .5215), (Y0, .7300), (-.765, ZT), (1.176, ZT), (1.262, .7180), (1.309, .7100), (1.356, .5900), (1.386, .5215)]
    sh.prism(b, R(top, (0, .02, .012, .03, .02, .02, .04, 0), 3), lean, edge(-W, W, .012, seg=1), 'upper', longest=.8, dens=1.2, side_dens=1.0)
    y0, y1, z0, z1 = PORT; port = sh.rect(y1 - y0, z1 - z0, .018, 3, ((y0 + y1) / 2, (z0 + z1) / 2))
    T = [lambda t: sh.box(t, (-.0760, -.470, .40), (.0760, .640, .672), 'inside', 0, 'y', seg=1, dens=.35), lambda t: sh.prism(t, port, side(1), [(0, .070), (0, W - .016), (-.004, W + .004)], 'portedge', dens=.9)]
    T += [lambda t: sh.box(t, (-.0300, -.90, .6940), (.0300, -.40, .7300), 'inside', 0, 'y', seg=1, dens=.4)]
    for s in (1, -1):
        T += [lambda t, s=s, y=y: sh.prism(t, sh.stadium((y + .016, .690), (y + .092, .690), .0150, 3), lambda a, c, h: A(s * (section(c) + h), a, c), [(0, -.034), (0, -.002), (-.004, .004)], 'vent', dens=.8) for y in (.832, 1.022)]          # two long holes under the rail
        T += [lambda t, s=s: sh.prism(t, R([(.940, .5620), (1.105, .5620), (1.105, .5980), (.940, .5980)], .008, 2), lambda a, c, h: A(s * (section(c) + h), a, c), [(0, -.030), (0, -.002), (-.003, .004)], 'vent', dens=.8)]          # and a slot under them
    T += [lambda t: sh.prism(t, R([(.225, .5620), (.560, .5620), (.602, .6340), (.267, .6340)], .014, 2), lambda a, c, h: A(-(section(c) + h), a, c), [(.0015, -.0085), (0, -.002), (-.004, .004)], 'recess', dens=1.0)]
    cut(b, k, *T)
    ar.rail(b, lambda a, c, u: A(c, -.735 + a, ZT - .002 + u), 1.920, .124, RAIL - ZT + .002, .0590, .0265, .0225, .054, 'rail', .95)
    # over the rods the wall stands out: a long raised field that ends in a slant, as in the original
    for s in (1, -1): sh.prism(b, R([(-.770, .4760), (-.770, .6360), (.086, .6360), (.140, .4760)], (.014, .014, .012, .012), 2), side(s, W), [(0, -.022), (0, .0065), (.005, .0105)], 'rodhouse', [sh.Hole(sh.stadium((y, .5000), (y + .040, .5000), .0110, 3), 0, .0070, 'slot', 'slot', .6) for y in (-.420, -.100)], caps=(False, True), dens=1.15)
    # the front: a ring round the barrel, two screws
    n = A(0, 1, 0); sh.turned(b, [(1.392, .0720), (1.420, .0720), (1.426, .0670)], 'nose', (0, 0, B), FRONT, 16, bore=[(1.426, .0560), (1.36, .0560)], bore_pid='nose', dens=1.0)
    grip(b); fittings(b); return b

# ── the handle with the magazine's well in it ────────────────────────────────
def well(t, more): sh.prism(t, sh.rect(2 * MW + more * 1.4, .268 + more * 1.4, .020, 2), lambda x, f, h: A(x, GC + f, h), [(-.008, -.340), (-.008, -.270), (0, -.255), (0, .420)], 'well', dens=.45)
def grip(b):
    """Upright, deep from front to back, because the magazine goes through it; a swell for the palm; a collar at its foot."""
    k = b.mark(); rows = [(0.33, -0.2, 0.246, 0.118), (0.262, -0.165, 0.228, 0.112), (0.215, -0.135, 0.219, 0.106), (0.168, -0.126, 0.209, 0.104), (0.085, -0.142, 0.204, 0.106), (-0.015, -0.154, 0.204, 0.108), (-0.12, -0.162, 0.208, 0.108), (-0.205, -0.156, 0.226, 0.107), (-0.25, -0.148, 0.242, 0.107), (-0.296, -0.144, 0.245, 0.107)]
    n = 20; a = (np.arange(n) + .5) * 2 * np.pi / n; p = .52; e = np.sign(np.cos(a)) * np.abs(np.cos(a)) ** p; x = np.sign(np.sin(a)) * np.abs(np.sin(a)) ** p; G = [[A(w * u * (1 - .04 * v), (r + f) / 2 + (f - r) / 2 * v, z + (.010 * v if z < -.2 else 0)) for u, v in zip(x, e)] for z, r, f, w in rows]
    I = sh.grid(b, G, 'grip', dens=1.2, parts=[(0, n // 2, 1.2), (n // 2, n, 1.2)]); sh.cap(b, I[-1], 'grip', DOWN, .7); sh.cap(b, I[0], 'grip', UP, .1); cut(b, k, lambda t: well(t, .009))

def lever(b, s, c, turn, long, w, pid='lever', wide=.0150, r=.0260):
    y, z = c; t = math.radians(turn); d = A(math.cos(t), math.sin(t)); n = A(-d[1], d[0]); pt = lambda u, v: A(y, z) + d * u + n * v; sh.turned(b, [(-.003, r), (.0110, r), (.0145, r - .0035)], pid, (s * w, y, z), (s, 0, 0), 12, caps=(False, True), dens=1.4)
    sh.prism(b, R([pt(-.010, -wide * .85), pt(long - .02, -wide * .70), pt(long, -wide), pt(long, wide), pt(long - .02, wide * .70), pt(-.010, wide * .85)], (0, 0, .006, .006, 0, 0), 2), side(s, w), [(0, .004), (0, .0190), (.004, .0225)], pid, caps=(False, True), dens=1.5)
    for u in (long - .011, long - .022, long - .033): q = [side(s, w)(*pt(u + e, v), h) for e, h in ((-.0036, .0215), (0, .0260), (.0036, .0215)) for v in (-wide * .62, wide * .62)]; sh.grid(b, [q[0:2], q[2:4], q[4:6]], pid, closed=False, out=(s, 0, 0), dens=1.2)
    nub(b, (s * (w + .0140), y, z), (s, 0, 0), .0105, .003, 8, kind='slot', turn=turn + 90)
def fittings(b):
    for s in (1, -1):
        lever(b, s, SELC, 180, .104, W)
        # the long bar over the handle, square at its end; low in front the rail piece for a lamp, with a screw at each end
        plate(b, s, [(-.330, .4240), (-.040, .4240), (-.040, .4600), (-.330, .4600)], W, .0100, 'bar', .003, dens=1.1); plate(b, s, R([(-.350, .4060), (-.302, .4060), (-.302, .4680), (-.350, .4680)], .006, 2), W, .0190, 'bar', .004, dens=1.2)
        sh.prism(b, R([(.672, .3620), (1.292, .3620), (1.292, .4900), (.672, .4900)], (.012, .012, .012, .012), 2), side(s), [(0, W - .008), (0, W + .0080), (.004, W + .0120)], 'siderail', caps=(True, True), dens=1.1); bars(b, lambda a, c, h: A(s * (W + .0115 + h), a, c), [.800 + .0730 * i for i in range(6)], .0205, .3720, .4800, .0165, 'teeth', 1.1, .78)
        for y in (.722, 1.242): nub(b, (s * (W + .0115), y, .426), (s, 0, 0), .0240, .0065, 10, kind='hex')
        # the bolt's catch: round, with a thumb rest; the magazine's catch behind the guard, one paddle on each side
        y, z = CATCH; sh.turned(b, [(-.004, .0300), (.0100, .0300), (.0130, .0270)], 'catch', (s * W, y, z), (s, 0, 0), 14, caps=(False, True), dens=1.3); plate(b, s, R([(y - .016, z - .012), (y + .078, z - .014), (y + .090, z + .016), (y + .010, z + .024)], (.006, .008, .008, .006), 2), W, .0190, 'catch', .005, dens=1.3)
        y, z = REL; sh.prism(b, R([(y - .010, z - .066), (y + .026, z - .056), (y + .034, z + .018), (y - .016, z + .012)], (.010, .012, .010, .008), 2), side(s), [(0, .0680), (0, .1162), (.006, .1210)], 'release', caps=(True, True), dens=1.3)
        for y, z in ((-.690, .318), (.420, .400), (1.345, .446)): nub(b, (s * W, y, z), (s, 0, 0), .0195, .0060, 10, 'pushpin', kind='dimple')
        for y, z in ((1.196, .640), (-.610, .690)): nub(b, (s * section(z), y, z), (s, 0, 0), .0200, .0080, 10, kind='hex', turn=20 * s)
        for y, z in ((-.180, .300), (.090, .314), (.520, .384)): flat_pin((s * W, y, z), (s, 0, 0), .0125)
    # the trigger's guard
    p = sh.spline([(.195, .220), (.225, .194), (.275, .1700), (.343, .1580), (.459, .1590), (.556, .1740)], 8); sh.sweep(b, p, [.050, .046, .042, .040, .040, .042, .046, .050], .0145, .005, 'guard', dens=1.0, crown=.002)
    sh.prism(b, R([(.546, .164), (.574, .164), (.574, .372), (.560, .372)], .004, 2), sh.through('x'), edge(-.066, .066, .006, seg=1), 'lower', dens=.8)
    # right: the frame of the port and the flap that hangs open under it
    y0, y1, z0, z1 = PORT; f = lambda a, c, h: A(section(c) + h, a, c); L = sh.rect(y1 - y0 + .030, z1 - z0 + .030, .022, 2, ((y0 + y1) / 2, (z0 + z1) / 2)); sh.prism(b, L, f, [(0, -.003), (0, .0040), (.003, .0065)], 'portframe', [sh.Hole(sh.rect(y1 - y0 + .006, z1 - z0 + .006, .018, 3, ((y0 + y1) / 2, (z0 + z1) / 2)), 0, dens=.9)], 1.1, caps=(False, True))
    # behind: the plate that closes the housing and guides the rods, its latch below, screws
    g = lambda a, c, h: A(a, Y0 - h, c); P = [(-.128, .392), (.128, .392), (.140, .420), (.140, .604), (.114, .624), (-.114, .624), (-.140, .604), (-.140, .420)]
    sh.prism(b, R(P, (.012, .012, .01, .01, .01, .01, .01, .01), 2), g, [(0, -.016), (0, .0320), (.008, .0400)], 'back', [sh.Hole(R([(s * ROD[0] - .0230, ROD[1] - .058), (s * ROD[0] + .0230, ROD[1] - .058), (s * ROD[0] + .0230, ROD[1] + .058), (s * ROD[0] - .0230, ROD[1] + .058)], .010, 2), 0, .022, 'slot', 'slot', .6) for s in (1, -1)], 1.2, caps=(False, True))
    sh.prism(b, R([(-.060, .400), (.060, .400), (.060, .452), (-.060, .452)], .010, 2), g, [(0, .032), (0, .0540), (.005, .0600)], 'latch', caps=(False, True), dens=1.4); bars(b, lambda a, c, h: g(c, .4260 + a, .0600 + h), (-.014, .0, .014), .0050, -.044, .044, .0035, 'latch', 1.2)
    for x, z in ((-.030, .560), (.030, .560)): nub(b, (x, Y0 - .0395, z), BACK, .0150, .0045, 8, kind='hex')
    sh.prism(b, R([(-.108, .632), (.108, .632), (.104, .688), (-.104, .688)], .014, 2), g, [(0, -.003), (0, .0060), (.004, .0100)], 'back', caps=(False, True), dens=1.0)

# ── barrel and muzzle ────────────────────────────────────────────────────────
def barrel():
    o = sh.Obj('Barrel', at=(0, 1.20, B)); c = (0, 0, B)
    sh.turned(o, [(.560, .0500), (.640, .0500), (.646, .0430), (1.500, .0430), (1.504, .0350), (1.560, .0350)], 'barrel', c, FRONT, 18, bore=[(1.560, .0180), (1.45, .0180)], mouth_pid='crown', dens=1.0); return o
def muzzle():
    """A thin flash hider: a ring at its foot, a neck, four long slots and a crown."""
    o = sh.Obj('Muzzle', at=(0, 1.505, B)); c = (0, 0, B); k = o.mark()
    sh.turned(o, [(1.500, .0420), (1.506, .0520), (1.548, .0520), (1.556, .0450), (MUZ - .020, .0450), (MUZ - .012, .0490), (MUZ - .004, .0490), (MUZ, .0450)], 'hider', c, FRONT, 20, bore=[(MUZ, .0320), (MUZ - .010, .0285), (1.590, .0285), (1.585, .0185), (1.560, .0185)], bore_pid='hiderin', mouth_pid='crown', dens=1.2, bore_dens=.7)
    for i in range(2): a = math.radians(45 + 90 * i); u = A(math.cos(a), 0, math.sin(a)); v = A(-math.sin(a), 0, math.cos(a)); cut(o, k, lambda t: sh.prism(t, sh.stadium((1.625, 0), (1.742, 0), .0098, 3), lambda p, q, h: A(0, p, B) + v * q + u * h, [(0, -.09), (0, .09)], 'hiderin', dens=.6))

# ── the stock ────────────────────────────────────────────────────────────────
def stock():
    o = sh.Obj('Stock', at=(0, -1.860, ROD[1]), slides=FRONT, far=FAR); x, z = ROD
    for s in (1, -1):
        sh.prism(o, R([(s * x - .0195, z - .0540), (s * x + .0195, z - .0540), (s * x + .0195, z + .0540), (s * x - .0195, z + .0540)], .009, 3), sh.through('y'), [(0, -1.800), (0, -.7600)], 'rod', longest=.3, dens=1.0, side_dens=1.15)
        sh.prism(o, R([(s * x - .026, z - .064), (s * x + .026, z - .064), (s * x + .026, z + .066), (s * x - .026, z + .066)], .010, 2), sh.through('y'), [(0, -1.800), (0, -1.752), (.005, -1.745)], 'butt', dens=.9)
    # the butt: tall, lean, thinner below, a rubber skin behind
    P = [(-1.8900, -.080), (-1.8380, -.080), (-1.8120, -.0580), (-1.7800, .060), (-1.7560, .290), (-1.7480, .470), (-1.7560, .612), (-1.7780, .6500), (-1.8900, .6500)]; w = lambda z_: np.interp(z_, [-.07, .10, .40, .66], [.088, .104, .122, .130]); f = lambda a, c, h: A(h * w(c) / .13, a, c); k = o.mark()
    sh.prism(o, R(P, (0, .02, .02, .06, .1, .06, .03, .02, 0), 2), f, edge(-.130, .130, .016, seg=2), 'butt', longest=.8, dens=1.15)
    cut(o, k, lambda t: sh.prism(t, R([(-.048, .150), (.048, .150), (.054, .420), (-.054, .420)], .018, 2), lambda a, c, h: A(a, -1.805 + h, c), [(.004, -.030), (0, 0), (0, .09)], 'buttin', dens=.8), lambda t: sh.prism(t, R([(-.044, .000), (.044, .000), (.046, .105), (-.046, .105)], .016, 2), lambda a, c, h: A(a, -1.822 + h, c), [(.004, -.020), (0, 0), (0, .09)], 'buttin', dens=.8))
    E_ = [(-1.8900, -.0840), (-1.9260, -.0840), (-1.9440, -.0600), (-1.9500, .300), (-1.9440, .6340), (-1.9240, .6540), (-1.8900, .6540)][::-1]; w2 = lambda a, c, h: f(a, c, h * 1.03); sh.prism(o, R(E_, (0, .016, .016, .2, .016, .016, 0), 3), w2, edge(-.130, .130, .014, seg=1), 'pad', longest=.8, dens=1.0)
    for s in (1, -1):
        for y, z_, r in ((-1.846, .054, .0140), (-1.848, .004, .0185)): nub(o, (s * w(z_), y, z_), (s, 0, 0), r, .0035, 8, kind='dimple')
        plate(o, s, sh.stadium((-1.838, .525), (-1.838, .580), .0165, 3), w(.55), .0060, 'loop', .003, holes=[sh.Hole(sh.stadium((-1.838, .525), (-1.838, .580), .0085, 3), 0, .0050, 'slot', 'slot', .6)])

# ── the folded front grip ────────────────────────────────────────────────────
def guard():
    o = sh.Obj('Guard', at=(0, 1.150, .258)); P = [(.580, .3580), (.574, .1800), (.592, .1640), (1.105, .1500), (1.155, .1560), (1.204, .1950), (1.246, .2680), (1.240, .3420), (1.210, .3720)]; w = lambda a, z_: np.interp(z_, [.15, .19, .29, .36], [.066, .084, .096, .100]) * np.interp(a, [.56, .70, 1.0, 1.22], [.97, 1.0, .97, .86]); k = o.mark()
    sh.prism(o, R(P, (0, .02, .02, .1, .05, .05, .03, .02, 0), 3), lambda a, c, h: A(h * w(a, c) / .10, a, c), edge(-.100, .100, .018, seg=2), 'foregrip', longest=.8, dens=1.05)
    for s in (1, -1):                                                              # its latch behind, ribbed, with a button; the wide round hinge in front
        f = lambda a, c, h, s=s: A(s * (w(a, c) + h), a, c); sh.prism(o, R([(.612, .2640), (.758, .2640), (.758, .3420), (.632, .3420)], .010, 2), f, [(0, -.003), (0, .0050), (.004, .0090)], 'latch2', caps=(False, True), dens=1.2); bars(o, f, [.646 + .0225 * i for i in range(5)], .0070, .276, .330, .0135, 'latch2', 1.1)
        sh.prism(o, R([(.776, .2720), (.830, .2720), (.830, .3360), (.776, .3360)], .008, 2), f, [(0, -.003), (0, .0030), (.003, .0060)], 'button', caps=(False, True), dens=1.2)
        c = (s * .0800, 1.150, .258); sh.turned(o, [(-.02, .0520), (.0080, .0520), (.0120, .0480), (.0120, .0400), (.0085, .0370)], 'hinge', c, (s, 0, 0), 16, caps=(False, True), dens=1.1); nub(o, (s * .0880, 1.150, .258), (s, 0, 0), .0230, .0050, 10, kind='slot', turn=30)
    f = lambda a, c, h: A(c, a, .1640 - .0273 * (a - .592) - h); bars(o, f, [.640 + .046 * i for i in range(9)], .0095, -.040, .040, .0050, 'foregrip', .8)

# ── sights: folded down, the low humps of the original ───────────────────────
def foot(o, y0, y1):
    sh.prism(o, [(y0, .7640), (y0, .8080), (y1, .8080), (y1, .7640)], sh.through('x'), edge(-.0730, .0730, .006, seg=1), 'sight', dens=1.1)
    for s in (1, -1): sh.prism(o, [(y0 + .004, .7480), (y1 - .004, .7480), (y1 - .004, .7750), (y0 + .004, .7750)], side(s), [(0, .0560), (0, .0750), (.003, .0785)], 'sight', caps=(True, True), dens=.8)
def sight_rear():
    """A drum between two cheeks, a leaf that lies forward, and a notch over it: that is what one aims through while it is folded."""
    o = sh.Obj('SightRear', at=(0, -.530, .840)); foot(o, -.6750, -.3680)
    for s in (1, -1): sh.prism(o, R([(-.6840, .800), (-.6860, .824), (-.6660, .846), (-.5900, .850), (-.5560, .900), (-.5100, .893), (-.4860, .918), (-.4380, .920), (-.4000, .874), (-.3600, .856), (-.3580, .800)], (0, .012, .012, .02, .02, .01, .014, .02, .02, .012, 0), 2), side(s), [(0, .0300), (0, .0560), (.004, .0600)], 'sight', caps=(True, True), dens=1.15)
    sh.box(o, (-.034, -.655, .800), (.034, -.380, .8420), 'sight', .003, 'y', seg=1, dens=1.0)
    sh.turned(o, [(-.0740, .0210), (-.0710, .0240), (.0710, .0240), (.0740, .0210)], 'drum', (0, -.6250, .8300), RIGHT, 14, dens=1.2)
    sh.turned(o, [(-.0660, .0140), (.0660, .0140)], 'pin', (0, -.4600, .8720), RIGHT, 8, dens=1.0)
    # the notch: a plate across, cut in a U
    L = [(-.0330, .835), (.0330, .835), (.0330, .9060), (.0170, .9060), (.0170, .8720), (-.0170, .8720), (-.0170, .9060), (-.0330, .9060)]; sh.prism(o, L, lambda a, c, h: A(a, -.4600 + h, c), edge(-.0200, .0200, .0025, seg=1), 'leaf', dens=1.5)
    sh.prism(o, R([(-.0260, -.5900), (.0260, -.5900), (.0260, -.4840), (-.0260, -.4840)], .006, 2), lambda a, y, h: A(a, y, .8400 + h), edge(0, .0140, .003, 0, seg=1), 'leaf', [sh.Hole(sh.circle(.0110, 10) + (0, -.565), 0, .010, 'slot', 'slot', .8)], 1.3, caps=(False, True))
def sight_front():
    o = sh.Obj('SightFront', at=(0, 1.000, .830)); foot(o, .8245, 1.1810)
    for s in (1, -1): sh.prism(o, R([(.8160, .800), (.8220, .852), (.8860, .880), (1.0060, .872), (1.0560, .888), (1.1300, .888), (1.1740, .850), (1.1820, .800)], (0, .02, .02, .02, .014, .02, .02, 0), 2), side(s), [(0, .0300), (0, .0540), (.004, .0580)], 'sight', caps=(True, True), dens=1.0)
    sh.box(o, (-.034, .8400, .800), (.034, 1.1600, .8360), 'sight', .003, 'y', seg=1, dens=.9); sh.turned(o, [(-.0640, .0150), (.0640, .0150)], 'pin', (0, 1.1150, .8560), RIGHT, 8, dens=.9)
    sh.prism(o, R([(.8650, .830), (.8850, .8880), (.9050, .8930), (.9300, .8930), (.9600, .830)], (0, .004, .003, .003, 0), 2), sh.through('x'), edge(-.0085, .0085, .0015, seg=1), 'post', dens=1.4)          # the blade
    sh.prism(o, R([(-.0260, .985), (.0260, .985), (.0260, 1.095), (-.0260, 1.095)], .006, 2), lambda a, y, h: A(a, y, .8340 + h), edge(0, .0140, .003, 0, seg=1), 'leaf', caps=(False, True), dens=1.0)

# ── the magazine ─────────────────────────────────────────────────────────────
def magazine():
    """Forty small rounds: straight inside the grip, a collar where it comes out, then it leans forward."""
    g = sh.Obj('Mag', at=(0, GC, -.250), slides=DOWN, far=1.0); k = g.mark(); hd = .134; c = GC
    P = [(c - hd, .3700), (c + hd, .3700), (c + hd, -.250), (.2160, -.320), (.2740, -.6000), (-.0400, -.6320), (-.0820, -.370), (c - hd, -.250)]; sh.prism(g, R(P, (.015, .015, 0, .02, .016, .016, .05, .02), 2), sh.through('x'), edge(-MW, MW, .014, seg=1), 'mag', longest=.8, dens=1.1)
    T = [lambda t: sh.prism(t, R([(-.0420, c - .118), (.0420, c - .118), (.0420, c + .20), (-.0420, c + .20)], .006, 2), sh.through('z'), [(0, .290), (0, .45)], 'maginside', dens=.5)]
    for s in (1, -1): T += [lambda t, s=s: sh.prism(t, sh.stadium((.018, -.408), (.030, -.462), .0110, 3), side(s, MW), [(.002, -.0100), (0, -.002), (-.003, .004)], 'magslot', dens=1.4)]
    cut(g, k, *T)
    # the collar, and the foot plate
    L = [(-.0930, -.3080), (-.0860, -.3540), (.2320, -.3320), (.2240, -.2880)]; sh.prism(g, R(L, .006, 2), sh.through('x'), edge(-.0800, .0800, .005, seg=1), 'magfoot', dens=1.1)
    q = A(.313, .032); q /= np.linalg.norm(q); n = A(-q[1], q[0]) * -1; m = A(.1185, -.6170); pt = lambda u, v: m + q * u + n * v; sh.prism(g, R([pt(-.1660, -.006), pt(.1680, -.006), pt(.1680, .0190), pt(-.1660, .0190)], .0070, 2), sh.through('x'), edge(-.0780, .0780, .0050, seg=1), 'magfoot', dens=1.0)
    y = c - .105; sh.turned(g, [(0, .0300), (.004, .0300), (.128, .0290), (.140, .0200), (.158, .0200)], 'case', (0, y, .3560), FRONT, 10, caps=(True, False)); sh.turned(g, [(.157, .0185), (.182, .0140), (.206, .0030)], 'bullet', (0, y, .3560), FRONT, 8, caps=(False, True))

# ── what moves ───────────────────────────────────────────────────────────────
def bolt():
    y0, y1, z0, z1 = PORT; o = sh.Obj('Bolt', at=(0, y0, .590), slides=BACK, far=BOLT); k = o.mark(); sh.prism(o, R([(y0 - .020, .520), (y1 + .020, .520), (y1 + .020, .660), (y0 - .020, .660)], .010, 2), sh.through('x'), edge(-.066, .066, .007, seg=1), 'bolt', dens=1.2)
    cut(o, k, lambda t: sh.prism(t, R([(y1 - .030, .555), (y1 + .060, .555), (y1 + .060, .625), (y1 - .030, .625)], .008, 2), side(1), [(0, .030), (0, .12)], 'boltcut', dens=.8), lambda t: sh.box(t, (.056, y0 - .1, .604), (.12, y0 + .200, .614), 'boltcut', 0, 'y', seg=1, dens=.8), lambda t: sh.box(t, (.056, y0 - .1, .566), (.12, y0 + .200, .576), 'boltcut', 0, 'y', seg=1, dens=.8))
    sh.prism(o, R([(y0 + .090, .628), (y1 - .010, .628), (y1 - .010, .648), (y0 + .090, .648)], .005, 2), side(1), [(0, .062), (0, .0700), (.003, .0730)], 'extractor', caps=(False, True), dens=1.3)
def charge():
    """The T behind: two ribbed wings on a flat bar that runs into the housing under the rail."""
    o = sh.Obj('Charge', at=(0, -.800, .7180), slides=BACK, far=CHG); sh.box(o, (-.0260, -.806, .6980), (.0260, -.440, .7260), 'charge', .003, 'y', seg=1, dens=1.0)
    L = [(-.1240, -.7980), (-.1240, -.8270), (-.0700, -.8430), (.0700, -.8430), (.1240, -.8270), (.1240, -.7980), (.0500, -.7950), (-.0500, -.7950)]; sh.prism(o, R(L, (.008, .012, .03, .03, .012, .008, .02, .02), 2), sh.through('z'), edge(.6950, .7490, .0060), 'charge', dens=1.5)
    for s in (1, -1): f = lambda a, c, h, s=s: A(s * a, -.8435 + max(0, a - .070) * .296 - h, c); bars(o, f, (.080, .094, .108), .0052, .7020, .7420, .0045, 'charge', 1.3)
    nub(o, (0, -.8425, .7220), BACK, .0120, .0025, 8, kind='dimple')
def trigger():
    o = sh.Obj('Trigger', at=(0, .272, .378), turns=RIGHT, degrees=-13); q = sh.spline([(.262, .388), (.2720, .345), (.2890, .306), (.3150, .268), (.3430, .232), (.3750, .2020)], 7); s = np.linspace(0, 1, 7); sh.sweep(o, q, np.interp(s, [0, .4, .85, 1], [.026, .030, .029, .022]), np.interp(s, [0, .3, .6, 1], [.0210, .0180, .0140, .0090]), .0050, 'trigger', dens=1.3, crown=.0025)

def shape(folder=HERE):
    NUBS.clear(); G = sh.begin(folder, NAME, CLASS); body(); barrel(); muzzle(); stock(); guard(); sight_rear(); sight_front(); magazine(); bolt(); charge(); trigger(); return G
POINTS = dict(Grip=(0, 0, 0), Muzzle=(0, MUZ + .012, B), Sight=(0, -.460, AIM), Support=(0, .930, -.030))
MORE = {}; EXTRA = {}
