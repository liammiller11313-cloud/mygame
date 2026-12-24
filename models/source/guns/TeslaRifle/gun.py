"""gun.py: the shape of the Tesla Rifle after the owner's own model: a machine built in a shed: a red box, a pale box, a glowing bar between them, two rails the arc jumps along, a battery with four strips of light.
A prop for a video game: the outside only.

Written in the sheet's own measures (a along the gun, u up, from the middle of its box); shape() moves it all so that (0, 0, 0) is the middle of the closed hand. Studs. Muzzle +Y, top +Z, right +X."""
import sys, os, math
HERE = os.path.dirname(os.path.abspath(__file__)); OUT = HERE if os.path.basename(HERE) == 'final' else os.path.join(HERE, 'final')
for up in (('..', '..'), ('..', '..', '..')):
    for q in ('kit', 'families'):
        if os.path.exists(os.path.join(HERE, *up, 'kit', 'shape.py')) and os.path.join(HERE, *up, q) not in sys.path: sys.path.insert(0, os.path.join(HERE, *up, q))
import numpy as np, shape as sh
UP, DOWN, BACK, FRONT, RIGHT, LEFT = (0, 0, 1), (0, 0, -1), (0, -1, 0), (0, 1, 0), (1, 0, 0), (-1, 0, 0)
NAME, CLASS = 'TeslaRifle', 'Special'
SHIFT = np.array([0, 1.75, -.06])                      # from the sheet's measures to the hand's
W, TOP, LOW = .182, .713, .000                         # the two boxes: half their width, their top and bottom
D, N = np.array([.646, -.763]), np.array([.763, .646]) # the glowing bar: the way it runs, the way across it
BAR = (np.array([-.170, .422]), 1.104, .416, .118)     # its middle, how long, how wide (across the gun), how thick
RAIL, RT, RB = .051, .632, .231                        # the two rails: how thick, how high
ZIG = [(.929, .262), (1.181, .603), (1.496, .260), (1.789, .603), (2.077, .262)]
STRIPS = [((-.468, -.092), 3.0, .433, .160), ((-.434, -.316), 5.5, .434, .190), ((-.347, -.612), 13.5, .440, .190), ((-.251, -.872), 25.6, .427, .190)]
MW = .194                                              # the magazine: half its width
line = lambda u, t: BAR[0][0] + N[0] * t + ((BAR[0][1] + N[1] * t) - u) * (-D[0] / D[1])          # where the plane t across the bar's middle is at height u

SAME = {}                                              # bolts of one size share one place in the picture: what that saves makes everything else sharper
def bolt(o, c, n, r=.017, h=.010, turn=0.0, washer=True, pid='bolt'):
    """A hexagon on its washer."""
    with SAME.setdefault((r, h, washer, pid), sh.Twins()): bolt_(o, c, n, r, h, turn, washer, pid)
def bolt_(o, c, n, r, h, turn, washer, pid):
    if washer: sh.turned(o, [(-.002, r * 1.48), (.0035, r * 1.42)], 'washer', c, n, 8, caps=(False, True), dens=.9)
    b = .003 if washer else -.002; sh.turned(o, [(b, r), (b + h - .003, r), (b + h, r * .86)], pid, c, n, 6, caps=(False, True), turn=turn, dens=1.2)
def half(o, L, w, pid, holes=(), bev=.012, seg=2, foot=0.0, **kw):
    """One half of a box, from the middle out; the other half is its mirror picture."""
    sh.prism(o, L, sh.through('x'), [(0, foot)] + sh.soft_edge(foot, w, bev, 0, seg)[1:], pid, holes, caps=(False, True), **kw)
def rounded_line(P, r, n=3):
    """A bent wire: straight runs, small round corners."""
    P = np.asarray(P, float); out = [P[0]]
    for i in range(1, len(P) - 1):
        a, b, c = P[i - 1], P[i], P[i + 1]; u, v = (a - b) / np.linalg.norm(a - b), (c - b) / np.linalg.norm(c - b); d = min(r, .45 * np.linalg.norm(a - b), .45 * np.linalg.norm(c - b)); out += [b + u * d * (1 - t) ** 2 + v * d * t ** 2 for t in np.linspace(0, 1, n)]
    return np.array(out + [P[-1]])
def seen(a, u, x): return (x, a - (.21 - x) * .2126, u - (.21 - x) * .1725)                                 # a place read off the sheet on the plane x = .21, brought to its own x

# ── the red box, the bar in its two flanges ──────────────────────────────────
def body():
    b = sh.Obj('Body'); t0 = -BAR[3] / 2 - .016
    R = sh.rounded([(-1.446, TOP), (-1.474, .345), (-1.052, LOW), (line(LOW, t0), LOW), (line(TOP, t0), TOP)], (.035, .03, .03, 0, 0), 3)
    vent = lambda i: sh.Hole(sh.stadium((-.775 + i * .092, .340), (-.750 + i * .092, .392), .0185, 4), 0, .040, 'edgecut', 'winding', dens=1.1)
    m = b.mark(); half(b, R, W, 'red', [vent(i) for i in range(4)], .013, dens=1.2, longest=.8); sh.mirror(b, m)
    # the two flanges the bar is held by
    for s in (-1, 1):
        t = s * (BAR[3] / 2 + .008); f = lambda x, v, h, t=t: np.array([x, BAR[0][0] + N[0] * (t + h) + D[0] * v, BAR[0][1] + N[1] * (t + h) + D[1] * v])
        v = lambda u, t=t: (u - BAR[0][1] - N[1] * t) / D[1]; a, c = v(TOP + .014), v(LOW - .012); sh.prism(b, sh.rounded([(-W - .014, a), (W + .014, a), (W + .014, c), (-W - .014, c)], .016, 2), f, [(.002, -.008), (0, -.006), (0, .006), (.002, .008)], 'flange', dens=.40, side_dens=1.15, longest=.6)
    # the dead bar: what is left when the light is off
    c, l, w, t = BAR; e = .010; f = lambda x, v, h: np.array([x, c[0] + N[0] * h + D[0] * v, c[1] + N[1] * h + D[1] * v]); sh.prism(b, sh.rounded([(-w / 2 + e, -l / 2 + e), (w / 2 - e, -l / 2 + e), (w / 2 - e, l / 2 - e), (-w / 2 + e, l / 2 - e)], .010, 2), f, [(.005, -t / 2 + e), (0, -t / 2 + e + .005), (0, t / 2 - e - .005), (.005, t / 2 - e)], 'deadbar', dens=.35, side_dens=.7, longest=.6)
    # left: a cover cut by hand and bolted on
    L = sh.rounded([(-1.388, .628), (-1.402, .384), (-1.034, .068), (-.900, .068), (-.900, .628)], (.02, .03, .03, .02, .02), 2); sh.prism(b, L, lambda a, u, h: np.array([-h, a, u]), [(0, W - .002), (0, W + .006), (.003, W + .009)], 'redplate', caps=(False, True), dens=1.2, longest=.6)
    for i, (a, u) in enumerate([(-1.352, .592), (-1.368, .400), (-1.022, .104), (-.934, .104), (-.934, .592)]): bolt(b, (-W - .0085, a, u), LEFT, .0155, .009, 17 + i * 23)
    # on top: a lid with slots to let the heat out, four screws, two terminals
    sh.prism(b, sh.rounded([(-.130, -1.385), (.130, -1.385), (.130, -.640), (-.130, -.640)], .018, 2), sh.through('z'), [(0, TOP - .002), (0, TOP + .0075), (.003, TOP + .0105)], 'redplate', [sh.Hole(sh.stadium((-.055, y), (.055, y), .0125, 3), 0, .009, 'edgecut', 'dark') for y in (-1.10, -1.045, -.99, -.935)], caps=(False, True), dens=1.4, longest=.8)
    for x, y, t in ((-.105, -1.355, 20), (.105, -1.355, 70), (-.105, -.670, 45), (.105, -.670, 5)): sh.screw(b, (x, y, TOP + .010), UP, .0165, t, 'slot', .0050, .0030, seg=10)
    for y in (-.835, -.755): sh.turned(b, [(-.004, .0290), (.006, .0290), (.012, .0235), (.018, .0235)], 'ceramic', (-.065, y, TOP + .010), UP, 14, caps=(False, True), dens=1.2); bolt(b, (-.065, y, TOP + .028), UP, .0115, .010, 10 + y * 100, False, 'brass')
    # right: the plate of gray plastic that goes up into the mast, its bolts, the black switch
    P = sh.rounded([(-1.478, .362), (-1.440, .325), (-1.340, .385), (-1.082, .385), (-1.080, .914), (-1.284, .914), (-1.322, .800), (-1.478, .660)], (0, .01, .02, .02, .014, .014, .05, .01), 2); sh.prism(b, P, sh.through('x'), [(0, W - .002), (0, W + .021), (.004, W + .025)], 'plate', [sh.Hole(sh.stadium((-1.185, .555), (-1.185, .700), .026, 7), .002, .012, 'plate', 'dark')], caps=(True, True), dens=1.2, longest=.6)
    for i, (a, u) in enumerate([(-1.405, .420), (-1.405, .610), (-1.120, .425), (-1.262, .425)]): bolt(b, (W + .0245, a, u), RIGHT, .0185, .011, 11 + i * 27)
    M = sh.rounded([(-1.332, TOP - .01), (-1.082, TOP - .01), (-1.082, .910), (-1.280, .910)], (0, 0, .012, .012), 2); sh.prism(b, M, sh.through('x'), [(.004, .070), (0, .074), (0, W)], 'plate', caps=(True, False), dens=1.1, longest=.6)
    bolt(b, (W + .0245, -1.250, .855), RIGHT, .0165, .010, 40); bolt(b, (.0705, -1.250, .855), LEFT, .0165, .010, 10); 
    sh.turned(b, [(-.006, .026), (.010, .026), (.016, .018), (.030, .018)], 'ceramic', (.178, -1.082, .800), (0, .85, -.52), 12, caps=(True, True), dens=1.1)
    sh.prism(b, sh.rect(.106, .078, .010, 2, (-1.000, .492)), sh.through('x'), [(0, W - .002), (0, W + .012), (.003, W + .015)], 'black', caps=(False, True), dens=1.3); f = lambda a, u, h: np.array([W + .015 + h + (a + 1.0) * .22, a, u]); sh.prism(b, sh.rect(.056, .040, .004, 2, (-1.000, .492)), f, [(0, -.010), (0, .009), (.002, .011)], 'switch', caps=(False, True), dens=1.4)
    # the trigger hangs between two ears cut out of plate and welded under the box, on a bolt
    m = b.mark(); E = sh.rounded([(-1.388, .292), (-1.354, .170), (-1.330, .155), (-1.306, .168), (-1.258, .186)], (0, .012, .018, .012, 0), 2); sh.prism(b, E, sh.through('x'), [(0, .0260), (0, .0350), (.002, .0370)], 'plate', caps=(True, True), dens=1.0); bolt(b, (.0365, -1.330, .185), RIGHT, .0135, .008, 12, False); sh.mirror(b, m)
    wires(b); return b

def wires(b):
    # red, stiff, bent by hand; from a terminal on the red box over the bar and down into the pale box
    P = [seen(-.452, .548, .205), seen(-.430, .640, .230), seen(-.381, .802, .234), seen(-.213, .814, .205), seen(.015, .986, .180), seen(.171, 1.232, .160), seen(.333, 1.262, .150), seen(.503, 1.142, .155), seen(.721, 1.160, .170), seen(.600, .862, .200), seen(.508, .648, .222), seen(.494, .612, .206)]
    sh.tube(b, rounded_line(P, .030, 3), .0170, 'redwire', 8, dens=1.1, longest=.8)
    for a, u in ((-.452, .548), (.494, .612)): c = seen(a, u, .180); sh.turned(b, [(-.004, .036), (.010, .036), (.014, .028), (.026, .028)], 'ceramic', c, RIGHT, 14, caps=(True, True), dens=1.1); bolt(b, (c[0] + .025, c[1], c[2] - .004), RIGHT, .0135, .009, 20, False, 'brass')
    # the thin gray one from the mast
    P = [(.182, -1.052, .782), seen(-.940, .706, .200), seen(-.760, .592, .196), seen(-.600, .570, .198), seen(-.490, .556, .206)]; sh.tube(b, rounded_line(P, .05, 3), .0100, 'graywire', 5, dens=1.0)

# ── the pale box ─────────────────────────────────────────────────────────────
WIN = (.150, .611, .357, .540)
def guard():
    g = sh.Obj('Guard', at=(0, .30, .35)); t1 = BAR[3] / 2 + .016; F = sh.rounded([(line(TOP, t1), TOP), (.900, TOP), (.900, LOW), (line(LOW, t1), LOW)], (0, .028, .032, 0), 3); a0, a1, u0, u1 = WIN
    H = sh.rounded([(a0, u0), (a1, u0), (a1, u1), (a0, u1)], (.080, 0, 0, .080), 7); m = g.mark(); half(g, F, W, 'pale', [sh.Hole(H, 0, .100, 'edgecut', 'blue', dens=1.0)], .013, dens=1.25, longest=.8)
    # the window's frame, four screws; a coil of blue wire lies in it
    J = sh.rounded([(a0 - .026, u0 - .026), (a1 + .026, u0 - .026), (a1 + .026, u1 + .026), (a0 - .026, u1 + .026)], (.105, 0, 0, .105), 7); sh.prism(g, J, sh.through('x'), [(0, W - .002), (0, W + .007), (.003, W + .010)], 'frame', [sh.Hole(H, .002, None, 'frame')], caps=(False, True), dens=1.2)
    for a, u, t in ((a1 + .012, u1 + .012, 30), (a1 + .012, u0 - .012, 75)): sh.turned(g, [(-.002, .0105), (.004, .0095)], 'bolt', (W + .0095, a, u), RIGHT, 8, caps=(False, True))
    sh.turned(g, [(.165, .040), (.173, .062), (.190, .062), (.193, .052), (.560, .052), (.563, .062), (.585, .062), (.593, .040)], ['ceramic'] * 3 + ['coil'] + ['ceramic'] * 3, (.128, 0, (u0 + u1) / 2), FRONT, 14, caps=(False, False), dens=1.2)
    # a seam plate along the lower edge, its bolts
    S_ = sh.rounded([(.330, .052), (.845, .052), (.845, .172), (.250, .172)], .016, 2); sh.prism(g, S_, sh.through('x'), [(0, W - .002), (0, W + .005), (.003, W + .008)], 'palplate', [sh.Hole(sh.stadium((.46 + i * .10, .112), (.50 + i * .10, .112), .0125, 4), 0, .0065, 'edgecut', 'dark') for i in range(3)], caps=(False, True), dens=1.2, longest=.7)
    for i, a in enumerate((.360, .800)): bolt(g, (W + .0075, a, .112), RIGHT, .0155, .009, 13 + i * 31)
    for i, (a, u) in enumerate([(.840, .640), (-.190, .640), (.840, .245)]): bolt(g, (W - .001, a, u), RIGHT, .0165, .009, 40 + 23 * i)
    sh.mirror(g, m)
    # on top: a lid with a hinge, three screws
    sh.prism(g, sh.rounded([(-.125, -.215), (.125, -.215), (.125, .800), (-.125, .800)], .016, 2), sh.through('z'), [(0, TOP - .002), (0, TOP + .0065), (.003, TOP + .0095)], 'palplate', [sh.Hole(sh.stadium((-.05, y), (.05, y), .0115, 3), 0, .008, 'edgecut', 'dark') for y in (.52, .57, .62, .67)], caps=(False, True), dens=1.3, longest=.7)
    for x, y, t in ((-.102, -.188, 15), (.102, -.188, 60), (-.102, .772, 35), (.102, .772, 80)): sh.screw(g, (x, y, TOP + .009), UP, .0155, t, 'slot', .0050, .0030, seg=10)
    return g

# ── the rails, the plate between them, what holds them ───────────────────────
def zigzag(w, k0=0, k1=0):
    """The outline of a line as wide as 2 w through ZIG."""
    P = np.array(ZIG, float); d = np.diff(P, axis=0); d /= np.linalg.norm(d, axis=1)[:, None]; n = np.stack([-d[:, 1], d[:, 0]], 1); up, lo = [], []
    for i in range(len(P)):
        q = n[0] if i == 0 else n[-1] if i == len(P) - 1 else (n[i - 1] + n[i]) / (1 + n[i - 1] @ n[i]); up.append(P[i] + q * w); lo.append(P[i] - q * w)
    return np.array(lo + up[::-1])
def barrel():
    r = sh.Obj('Barrel', at=(0, .90, (RT + RB) / 2))
    for u in (RT, RB):
        c = (0, 0, u); sh.turned(r, [(.870, RAIL), (2.202, RAIL)], 'rail', c, FRONT, 20, caps=(True, True), dens=1.0, split=2)
        sh.turned(r, [(.896, .070), (.906, .072), (.918, .058), (.930, .070), (.942, .058), (.954, .068), (.964, .052)], 'ceramic', c, FRONT, 16, caps=(True, False), dens=1.0)
        sh.turned(r, [(.962, RAIL), (.966, .0565), (1.116, .0565), (1.120, RAIL)], 'winding', c, FRONT, 18, caps=(False, False), dens=1.3); bolt(r, (.050, 1.150, u), RIGHT, .012, .008, 20, False, 'brass')
    L = np.array([(.880, RB), (2.198, RB), (2.198, RT), (.880, RT)]); m = r.mark(); sh.prism(r, L, sh.through('x'), [(0, 0), (0, .0225), (.0025, .025)], 'sheet', [sh.Hole(zigzag(.0165), 0, .0135, 'slotwall', 'deadzig', dens=.35)], caps=(False, True), dens=.85, longest=2.0); sh.mirror(r, m); return r
def muzzle():
    """The two plates the arc ends at."""
    o = sh.Obj('Muzzle', at=(0, 2.20, (RT + RB) / 2))
    for u, a, b in ((RT, .519, .728), (RB, .134, .339)):
        sh.prism(o, sh.rounded([(-.150, a), (.150, a), (.150, b), (-.150, b)], .022, 3), sh.through('y'), sh.soft_edge(2.196, 2.226, .005, seg=1), 'endplate', dens=1.2); sh.turned(o, [(-.002, .046), (.006, .045)], 'copper', (0, 2.226, u), FRONT, 16, caps=(False, True)); sh.turned(o, [(.004, .032), (.016, .032), (.020, .026)], 'bolt', (0, 2.226, u), FRONT, 6, caps=(False, True), turn=10)
        for x in (-.115, .115): bolt(o, (x, 2.2255, u), FRONT, .013, .008, 25 + 90 * x, False)
    return o

# ── the battery ──────────────────────────────────────────────────────────────
def mag():
    g = sh.Obj('Mag', at=(0, -.479, .0)); back = [(-.940, .060), (-.940, -.060), (-.928, -.250), (-.888, -.482), (-.822, -.735), (-.734, -.988), (-.640, -1.208)]; front = [(.190, -.812), (.118, -.592), (.052, -.360), (.006, -.120), (-.012, .060)]
    L = sh.rounded(back + front, (0, .0, .0, 0, 0, 0, .022, .022, 0, 0, 0, 0), 3); holes = []
    for (a, u), t, l, w in STRIPS: c, s = math.cos(math.radians(t)), math.sin(math.radians(t)); q = sh.rect(l, w, .006, 2); holes.append(sh.Hole(np.stack([a + q[:, 0] * c - q[:, 1] * s, u + q[:, 0] * s + q[:, 1] * c], 1), .002, .013, 'edgecut', 'deadyellow', dens=.6))
    m = g.mark(); half(g, L, MW, 'mag', holes, .018, dens=.9, longest=.8)
    # pressed ribs beside the strips, along the curve
    B, F = np.array(back[1:]), np.array(front[::-1][1:])
    for Q, k in ((B, .115), (F, -.125)):
        d = np.gradient(Q, axis=0); d /= np.linalg.norm(d, axis=1)[:, None]; n = np.stack([-d[:, 1], d[:, 0]], 1); C = Q + n * k; C[0] += d[0] * .05; C[-1] -= d[-1] * .05
        for w0 in (0,): sh.grid(g, [[(MW + (h if 0 < i < len(C) - 1 else -.002 + .1 * (h + .002)), *(C[i] + n[i] * s * .5)) for s, h in ((-.034, -.002), (-.020, .008), (.020, .008), (.034, -.002))] for i in range(len(C))], 'mag', closed=False, out=RIGHT, dens=1.0)
    sh.mirror(g, m)
    # two rounded ribs down its front, as the sides have them
    C = np.array([(.008, -.055), (.054, -.360), (.112, -.572), (.172, -.755)])
    d = np.gradient(C, axis=0); d /= np.linalg.norm(d, axis=1)[:, None]; n = np.stack([-d[:, 1], d[:, 0]], 1)
    for x0 in (-.085, .085): sh.grid(g, [[(x0 + s, *(C[i] + n[i] * h)) for s, h in ((-.030, -.004), (-.018, (.0085 if 0 < i < 3 else -.003)), (.018, (.0085 if 0 < i < 3 else -.003)), (.030, -.004))] for i in range(4)], 'mag', closed=False, out=FRONT, dens=1.0)
    # the foot: a plate screwed on
    p, q = np.array(back[-1]), np.array(front[0]); d = (q - p) / np.linalg.norm(q - p); n = np.array([d[1], -d[0]]); l = np.linalg.norm(q - p); f = lambda x, v, h: np.array([x, *(p + d * v + n * h)]); sh.prism(g, sh.rounded([(-MW + .02, .05), (MW - .02, .05), (MW - .02, l - .05), (-MW + .02, l - .05)], .02, 2), f, [(0, -.002), (0, .010), (.003, .013)], 'foot', caps=(False, True), dens=.8)
    for x in (-.12, .12):
        for v in (.10, l - .10): bolt(g, f(x, v, .0125), (0, *n), .015, .008, 20, False)
    return g

# ── what the shoulder and the hand get ───────────────────────────────────────
def stock():
    s = sh.Obj('Stock', at=(0, -1.46, .47)); A_ = sh.rounded([(-1.440, .660), (-1.590, .586), (-1.800, .765), (-2.004, .684), (-1.779, .462), (-1.573, .262), (-1.440, .268)], (0, .03, 0, 0, .02, .03, 0), 3); m = s.mark()
    half(s, A_, .078, 'plate', [sh.Hole(sh.stadium((-1.645, .452), (-1.840, .640), .038, 6), .003, .022, 'plate', 'plate', dens=.8)], .010, dens=1.1, longest=.7)
    Hd = sh.rounded([(-1.796, .752), (-1.757, .912), (-2.104, .909), (-1.980, .690), (-1.950, .646)], (.02, .015, 0, 0, .02), 3); half(s, Hd, .112, 'plate', [sh.Hole(sh.rounded([(-1.836, .800), (-1.816, .870), (-2.030, .870), (-1.962, .752)], .012, 2), .003, .026, 'plate', 'plate', dens=.8)], .010, dens=1.1, longest=.6)
    for i, (a, u) in enumerate([(-1.520, .350), (-1.520, .520)]): bolt(s, (.0775, a, u), RIGHT, .0185, .011, 15 + i * 30)
    sh.mirror(s, m); Pd = sh.rounded([(-2.156, .907), (-2.026, .710), (-1.978, .660), (-2.100, .909)], (.012, .02, 0, 0), 3); sh.prism(s, Pd, sh.through('x'), sh.soft_edge(-.118, .118, .010), 'pad', dens=.9)
    # the shoe it is welded to the box with
    sh.box(s, (-.110, -1.478, .235), (.110, -1.452, .672), 'plate', .006, 'y', seg=1, dens=.8); return s
LOOP = [(-1.745, .505), (-1.778, .450), (-1.796, .320), (-1.612, .156), (-1.440, .032), (-1.292, .118), (-1.235, .172)]
def grip():
    g = sh.Obj('Grip', at=(0, -1.58, .15)); P = rounded_line([(0, a, u) for a, u in LOOP], .055, 4); sh.tube(g, P, .0230, 'pipe', 12, dens=1.1)
    a, b = np.array([0, -1.762, .2895]), np.array([0, -1.486, .0660]); n = 13; d = (b - a) / np.linalg.norm(b - a); l = np.linalg.norm(b - a); sh.turned(g, [(0, .0210), (.004, .0330), (l - .004, .0330), (l, .0210)], 'wrap', a, d, 14, caps=(False, False), dens=1.5)
    c = np.array([0, -1.262, .152]); e = np.array([0, -.640, -.768]); sh.turned(g, [(-.010, .038), (.008, .038), (.011, .033)], 'washer', c, e, 12, caps=(False, True)); return g
def trigger():
    c = (-1.330, .185); t = sh.Obj('Trigger', at=(0, *c), turns=(1, 0, 0), degrees=-12); P = [(-1.311, .200), (-1.340, .220), (-1.372, .200), (-1.402, .150), (-1.424, .116), (-1.413, .107), (-1.372, .134), (-1.318, .163)]
    sh.prism(t, sh.rounded(P, (.01, .012, .02, .03, .004, .004, .03, .01), 3), sh.through('x'), sh.soft_edge(-.022, .022, .005, seg=1), 'trigger', dens=1.4); return t

def shape(folder=None):
    SAME.clear(); G = sh.begin(folder or OUT, NAME, CLASS); body(); guard(); barrel(); muzzle(); mag(); stock(); grip(); trigger()
    for o in G.objs.values(): o.v = [tuple(np.array(p) + SHIFT) for p in o.v]; o.at = tuple(np.array(o.at) + SHIFT)
    return G

at = lambda x, a, u: tuple(float(round(q, 4)) for q in np.array([x, a, u]) + SHIFT)
r4 = lambda q: [float(round(c, 4)) for c in q]
# four strips that go dark from the top down; what never goes dark: the bar, the arc between the rails
LIGHTS = [dict(at=r4(at(0, *c)), faces=[1, 0, 0], along=r4((0, math.cos(math.radians(t)), math.sin(math.radians(t)))), size=r4((l - .008, w - .008, 2 * (MW - .002))), shape='plate', color='yellow', piece='Mag') for c, t, l, w in STRIPS]
ALWAYS = [dict(at=r4(at(0, *BAR[0])), faces=r4((0, *N)), along=r4((0, *D)), size=r4((BAR[1], BAR[2], BAR[3])), shape='plate', color='white')]
for p, q in zip(ZIG, ZIG[1:]): p, q = np.array(p), np.array(q); l = np.linalg.norm(q - p); d = (q - p) / l; ALWAYS.append(dict(at=r4(at(0, *(p + q) / 2)), faces=[1, 0, 0], along=r4((0, *d)), size=r4((l + .012, .030, .0465)), shape='plate', color='white'))
POINTS = dict(Grip=(0, 0, 0), Muzzle=at(0, 2.27, (RT + RB) / 2), Sight=at(0, -1.0, .980), Support=at(0, 1.05, -.380))
ALONE = ('Trigger', 'Mag')
PICS = ('hero', 'right', 'close', 'fp_hip')
s_ = lambda e, t, l: (at(*e), at(*t), l)
CAMS = {'hero': s_((4.9, 4.7, 2.4), (0, .10, .10), 56), 'right': s_((14.5, .05, .4), (0, .05, .02), 108), 'left': s_((-14.5, .05, .4), (0, .05, .02), 108), 'back34': s_((-3.6, -4.6, 2.3), (0, -.25, .12), 62), 'close': s_((2.3, .1, 1.5), (.05, .10, .52), 58), 'rear': s_((-1.7, -3.0, 1.6), (0, -1.0, .42), 66), 'front': s_((2.2, 4.0, 1.1), (0, 1.45, .43), 70), 'flank': s_((2.6, -2.3, 1.1), (.05, -.95, .48), 66),
    'top': s_((-.5, -1.7, 2.7), (0, -.15, .60), 54), 'battery': s_((2.7, -.6, -.6), (0, -.42, -.45), 60), 'lefthalf': s_((-2.9, -.2, 1.1), (0, -.25, .35), 52), 'wayside': s_((4, -1.35, .2), (0, -1.35, .2), 110), 'waybelow': s_((1.6, -2.2, -1.4), (0, -1.38, .15), 80)}
