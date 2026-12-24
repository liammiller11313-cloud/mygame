"""gun.py: the shape of the RPG7, the owner's old launcher with its real parts on it. A prop for a video game: the outside, and what an empty tube lets one see.

Studs, 5.9 to a meter: 1.36 m with its grenade = 8.02. Muzzle +Y, top +Z, right side +X, (0, 0, 0) = the middle of the closed right hand. The tube's middle line is x = 0, z = AX.
Every place along it and every radius was read out of the owner's sheet with the sheet's own camera (work/unproject.py).
Body (thick tube, flange, trigger housing, guard) · Barrel (thin tube, saddle, front grip) · Guard (the wooden heat shield, its bands) · Stock (cone and bell) · Grip · SightRear · SightFront · Rocket · Hammer · Trigger"""
import os, math
HERE = os.path.dirname(os.path.abspath(__file__))
import numpy as np, shape as sh
UP, DOWN, BACK, FRONT, RIGHT, LEFT = (0, 0, 1), (0, 0, -1), (0, -1, 0), (0, 1, 0), (1, 0, 0), (-1, 0, 0)
NAME, CLASS = 'RPG7', 'Launcher'

# ── the numbers everything hangs on ──────────────────────────────────────────
AX = .66                                                      # how high the tube's middle lies over the hand
RT, RF = .221, .1635                                           # the thick tube, the thin one before it
FLANGE, STEP, MUZ, NOSE, TAIL = -.365, 1.170, 2.250, 3.912, -4.108
PEG = 1.540                                                   # the front grip
REAR, FRONTS, AIM = .600, 1.980, 1.130                        # the two sights, the line of aim
C = (0, 0, AX)
def tool(*build):
    t = sh.Obj('tool', loose=True)
    for q in build: q(t)
    return t
def lathe(o, line, pid, seg=32, dens=1.0, low=None, r=None, idx=None, inward=False, notch=None):
    """Rings round the tube's middle line, y and radius; seams below. low: the density of the third that looks at the ground. notch: (half as wide, how deep) a groove along both sides."""
    a = -np.pi / 2 + np.arange(seg) * 2 * np.pi / seg; f = np.ones(seg); d = np.zeros(seg)
    if notch: a = a + np.pi / seg; e = notch[0] / .2; a = np.sort(np.r_[a, [-e, 0, e, np.pi - e, np.pi, np.pi + e]]); a = a[np.r_[True, np.diff(a) > .02]]; d = np.where(np.minimum(np.abs(a), np.abs(a - np.pi)) < 1e-6, notch[1], 0)
    n = len(a); G = np.array([[((q - (d[i] if q > .15 else 0)) * math.cos(t), y, AX + (q - (d[i] if q > .15 else 0)) * math.sin(t)) for i, t in enumerate(a)] for y, q in line])
    k = n // 6; parts = [(0, n // 2, dens), (n // 2, n, dens)] if low is None else [(0, k, low), (k, n // 2, dens), (n // 2, n - k, dens), (n - k, n, low)]
    return sh.grid(o, G, pid, parts=parts, idx=idx, inward=inward)
def shell(o, outer, inner, pid, pid_in, seg, dens, dens_in, low=None, end=None):
    """A thing with a wall: its outside, over the lip, its inside, and a floor far in."""
    n = len(outer); I = lathe(o, outer, pid, seg, dens, low); J = lathe(o, [outer[-1]] + inner, pid_in, seg, dens_in, idx=np.concatenate([I[-1:], o.add([(q * math.cos(t), y, AX + q * math.sin(t)) for y, q in inner for t in -np.pi / 2 + np.arange(seg) * 2 * np.pi / seg]).reshape(len(inner), seg)]), inward=True)
    return I, J
polar = lambda y, r, deg: np.array([r * math.cos(math.radians(deg)), y, AX + r * math.sin(math.radians(deg))])          # a point round the tube: 0 right, 90 up, 180 left
out = lambda deg: np.array([math.cos(math.radians(deg)), 0, math.sin(math.radians(deg))])
def bolt(o, c, n, r=.020, h=.012, pid='bolt', turn=0.0, dens=1.2): sh.plate(o, sh.circle(r, 6, turn), sh.look_frame(c, n), [(0, -.002), (r * .16, h)], pid, dens)
def rivet(o, c, n, r=.014, h=.006, pid='rivet', seg=6, dens=1.2): sh.plate(o, sh.circle(r, seg), sh.look_frame(c, n), [(0, -.002), (r * .36, h)], pid, dens)
def slotted(o, c, n, r, turn, dens=1.2, seg=8, **kw): sh.screw(o, c, n, r, turn, 'slot', .0048, .0034, seg=seg, dens=dens, **kw)
def loop(o, y, deg, r, size=(.075, .120), pid='loop'):
    """A sling ring in its lug: it hangs down from it."""
    c = polar(y, r, deg); n = out(deg); f = sh.look_frame(c, n); sh.prism(o, sh.rect(.050, .062, .012, 2), f, [(0, -.010), (0, .026), (.006, .032)], 'lug', caps=(False, True), dens=1.1)
    w, h = size; m = c + n * .020; P = sh.rounded([(-w, .0), (w, .0), (w * .72, -h), (-w * .72, -h)], (.016, .016, .030, .030), 2); sh.tube(o, [m + np.array([-.014 - .10 * abs(b), a, b]) for a, b in P],  .0092, pid, 4, closed=True, dens=.9)

# ── the thick tube with everything that is welded to it ──────────────────────
def body():
    b = sh.Obj('Body')
    lathe(b, [(-2.900, .128), (FLANGE + .004, .128)], 'under', 12, .14)
    line = [(FLANGE, .125), (FLANGE, .304), (FLANGE + .009, .315), (FLANGE + .026, .318), (FLANGE + .050, .310), (FLANGE + .082, .252), (FLANGE + .120, RT), (STEP, RT), (STEP + .018, RT - .003), (1.318, RF + .005), (1.346, RF), (1.346, .125)]
    lathe(b, line, ['flange'] * 6 + ['tube'] * 5, 32, 1.0, .7)
    for i in range(6): bolt(b, polar(FLANGE + .001, .256, 30 + 60 * i), BACK, .0195, .013, turn=.3 * i)
    # the housing of the trigger: a steel box under the tube, its two cheeks at the back, its pins
    P = [(-.112, .475), (-.112, .326), (.120, .318), (.520, .318), (.600, .350), (.668, .430), (.668, .475)]
    sh.prism(b, sh.rounded(P, (0, .008, 0, .05, .05, .02, 0), 2), sh.through('x'), sh.soft_edge(-.080, .080, .009, seg=1), 'housing', dens=1.1, longest=.7)
    for s in (1, -1):
        sh.prism(b, sh.rounded([(-.100, .478), (-.205, .478), (-.205, .388), (-.175, .345), (-.100, .345)], (0, 0, .03, .03, 0), 2), sh.through('x'), sh.soft_edge(*sorted((s * .029, s * .063)), .004, seg=1), 'housing', dens=1.0); rivet(b, (s * .063, -.158, .394), (s, 0, 0), .017, .007, 'pin')
        for y, z, r in ((.020, .385, .0135), (.335, .352, .0135), (.560, .395, .0135)): rivet(b, (s * .080, y, z), (s, 0, 0), r, .006, 'pin')
        sh.turned(b, [(-.004, .023), (.010, .021)] if s > 0 else [(-.004, .023), (.021, .021)], 'safety', (s * .080, .185, .380), (s, 0, 0), 8, caps=(False, True), dens=1.2)
    Q = sh.spline(np.array([(.594, .372), (.590, .300), (.560, .205), (.470, .140), (.330, .122), (.190, .124), (.120, .142)]), 9); sh.sweep(b, Q, .034, .0085, .004, 'bow', dens=.9)
    sh.prism(b, sh.rounded([(.545, .325), (.632, .325), (.632, .412), (.545, .412)], 0, 1), sh.through('x'), sh.soft_edge(-.046, .046, .006, seg=1), 'bow', dens=.8)
    # on the left, where the player looks: the foot for a sight, a dovetail held by two screws
    f = lambda a, c, h: np.array([-h, a, AX + .030 + c]); sh.prism(b, sh.rect(.330, .098, .008, 2, (.865, 0)), f, [(.012, .196), (.012, .222), (0, .238), (.003, .244)], 'dove', dens=1.4, caps=(False, True))
    for y in (.760, .970): slotted(b, f(y, 0, .244), LEFT, .021, 25 + 300 * y, 1.4)
    rivet(b, f(.865, .0, .244), LEFT, .013, .010, 'pin')
    return b

# ── the thin tube, the saddle with the front grip ────────────────────────────
def barrel():
    r = sh.Obj('Barrel', at=(0, 1.352, AX)); m = r.mark()
    sh.turned(r, [(1.344, RF - .012), (1.349, RF + .0002), (2.190, RF), (2.196, RF + .0065), (2.243, RF + .0065), (MUZ, RF)], ['front', 'front', 'crown', 'crown', 'crown'], C, FRONT, 26, bore=[(MUZ, .131), (1.60, .1275), (.75, .1275)], mouth_pid='crown', bore_dens=.35, split=2)
    sh.carve(r, tool(lambda t: sh.box(t, (-.0235, 2.196, .765), (.0235, 2.30, .90), 'crown', 0, 'y', seg=1, r=0, dens=1.0)), m)
    for i in [i for i in range(len(r.f) - 1, m[1] - 1, -1) if all(abs(r.v[q][1] - 1.344) < 1e-4 for q in r.f[i])]: [q.pop(i) for q in (r.f, r.uv, r.isl, r.pid)]          # its back end is open: the grenade's stem goes through
    P = [(PEG - .226, .545), (PEG - .226, .462), (PEG - .165, .384), (PEG - .120, .352), (PEG + .120, .352), (PEG + .165, .384), (PEG + .226, .462), (PEG + .226, .545)]
    sh.prism(r, sh.rounded(P, (0, .012, .03, .02, .02, .03, .012, 0), 2), sh.through('x'), sh.soft_edge(-.088, .088, .010, seg=1), 'saddle', dens=1.2)
    for y in (PEG - .130, PEG + .145): lathe(r, [(y - .036, RF - .002), (y - .034, RF + .0095), (y + .034, RF + .0095), (y + .036, RF - .002)], 'saddle', 32, 1.1, .7)
    for s in (1, -1):
        for y in (PEG - .150, PEG + .150): slotted(r, (s * .088, y, .455), (s, 0, 0), .019, 40 * s + 200 * y)
    d = lambda z: .36 - z
    sh.turned(r, [(d(.362), .121), (d(.319), .119)], 'ferrule', (0, PEG, .36), DOWN, 16, caps=(True, True), dens=1.0)
    sh.turned(r, [(d(.318), .105), (d(.200), .1120), (d(.060), .1100), (d(-.090), .1140), (d(-.160), .1155), (d(-.188), .1100), (d(-.202), .0940)], 'peg', (0, PEG, .36), DOWN, 18, caps=(False, True), dens=1.0)
    sh.turned(r, [(.0, .046), (.009, .043)], 'saddle', (0, PEG, -.2015), DOWN, 12, caps=(False, True), dens=.8); slotted(r, (0, PEG, -.2105), DOWN, .024, 30, .8)
    loop(r, 1.830, 200, RF); return r

# ── the wooden heat shield: two halves, two steel bands ──────────────────────
BANDS = (-2.225, -2.920)
def guard():
    g = sh.Obj('Guard', at=(0, FLANGE, AX)); y0 = FLANGE - .016
    fat = [(y0, .130), (y0, .211), (y0 - .016, .2215), (-1.05, .2235), (-1.560, .2235), (-1.640, .2190), (-1.725, .1990), (-1.800, .1780), (-1.860, .1695), (-2.900, .1680)]
    lathe(g, fat, ['woodend'] + ['wood'] * 8, 24, 1.25, .75, notch=(.0065, .0085))
    for y in BANDS:
        w = .046; lathe(g, [(y - w, .115 if y < -2.5 else .150), (y - w, .202), (y - w + .007, .2085), (y + w - .007, .2085), (y + w, .202), (y + w, .150)], 'band', 36 if y > -2.5 else 22, 1.0, .7); n = np.cross(out(232), (0, 1, 0)); c = polar(y, .222, 232)
        bolt(g, c - n * .0215, -n, .0145, .010, dens=.9)
        for s in (1, -1): sh.prism(g, sh.rounded([(-.028, -.016), (.028, -.016), (.022, .034), (-.022, .034)], 0, 1), lambda a, b, h, s=s: polar(y + a, .204 + b, 232 + s * 2.4) + n * h * s, [(0, 0), (.0015, .013)], 'band', dens=.8)
    for y in (-.560, -1.500):
        for deg in (28, 152): slotted(g, polar(y, .2215, deg), out(deg), .0190, deg + 170 * y, root=.001)
    loop(g, BANDS[1], 196, .207); return g

# ── the cone and the bell ────────────────────────────────────────────────────
def bell():
    s = sh.Obj('Stock', at=(0, -2.930, AX))
    line = [(-3.715, .333), (-3.760, .346), (-3.806, .382), (-3.850, .466), (-3.890, .556), (-3.924, .610), (-3.964, .6385), (-4.080, .6425), (TAIL, .6260)]
    inner = [(-4.100, .6110), (-3.880, .500), (-3.815, .358), (-3.765, .312)]
    lathe(s, [(-2.930, .122), (-3.006, .122), (-3.016, .134), (-3.034, .134), (-3.350, .225), (-3.358, .237), (-3.378, .238), (-3.700, .3325), (-3.708, .345), (-3.728, .346), (-3.736, .335)], 'bell', 24, 1.0, .75)          # the cone, with its two welds
    lathe(s, [(-3.780, .3340), (-3.04, .1080), (-1.90, .1080)], 'bellin', 20, .7, inward=True); sh.cap(s, s.add([(.110 * math.cos(q), -1.90, AX + .110 * math.sin(q)) for q in np.arange(20) * math.pi / 10]), 'bellin', BACK, .1)
    shell(s, line, inner, 'bell', 'bellin', 36, 1.0, .75, .75); return s

# ── what is loaded: the grenade with its stem ────────────────────────────────
def rocket():
    r = sh.Obj('Rocket', at=(0, MUZ, AX), slides=FRONT, far=.97); y = MUZ + .003
    lathe(r, [(y, .100), (y, .200), (y + .008, .2075), (y + .057, .2075), (y + .068, .174), (2.815, .1745), (2.905, .2055), (2.934, .2130), (2.977, .2155), (2.982, .2085), (2.994, .2085), (2.999, .2155), (3.045, .2120), (3.090, .2020), (3.474, .1070), (3.480, .1105), (3.580, .0790), (3.584, .050)], ['shellring'] * 4 + ['motor'] * 1 + ['skirt'] * 3 + ['seam'] * 3 + ['cone'] * 3 + ['cap'] * 3, 28, 1.15, .8)
    sh.turned(r, [(3.579, .070), (3.612, .070), (3.620, .0590), (3.780, .0555), (3.786, .0600), (3.808, .0590), (3.814, .0515), (3.888, .0470), (NOSE, .0260)], 'nose', C, FRONT, 13, caps=(False, True), dens=1.3)
    for i in range(8): a = 22.5 + 45 * i; rivet(r, polar(2.953, .2135, a), out(a), .0125, .0065, 'screw', 6)
    for i in range(6):                                                                                # the six mouths of its motor, in the shoulder that looks back at the player
        a = 30 + 60 * i; n = out(a) * .93 + np.array([0, -.36, 0]); n /= np.linalg.norm(n); sh.turned(r, [(-.008, .0315), (.010, .0285)], 'jet', polar(2.866, .1925, a), n, 8, bore=[(.010, .0225), (-.006, .0205)], bore_pid='jetin', bore_dens=.6, dens=1.0, caps=(False, True))
    # what lies in the tube: the motor's tube, the four blades folded along the stem, the ring that holds them, the wheel at its end
    sh.turned(r, [(1.327, .1040), (1.372, .1080), (1.378, .066), (1.880, .064), (1.925, .1080), (y, .1080)], ['wheel'] * 3 + ['stem'] * 2, C, FRONT, 14, caps=(True, False), dens=.7)
    for i in range(4):
        a = 45 + 90 * i; m = r.mark(); sh.prism(r, sh.rounded([(1.400, -.040), (1.440, -.054), (1.850, -.054), (1.892, -.024), (1.892, .024), (1.850, .054), (1.400, .054)], 0, 1), lambda u, v, h: np.array([v, u, h]), [(0, .058), (.001, .081)], 'fin', caps=(False, True), dens=.7)
        t = math.radians(a - 90); sh.moved(r, m, lambda p, t=t: np.array([p[0] * math.cos(t) - p[2] * math.sin(t), p[1], AX + p[0] * math.sin(t) + p[2] * math.cos(t)])) 
    lathe(r, [(1.430, .070), (1.432, .0935), (1.462, .0935), (1.464, .070)], 'wheel', 14, .6)
    sh.box(r, (-.0165, 2.204, AX + .100), (.0165, y + .004, AX + .148), 'nose', .003, 'y', seg=1, r=0, dens=.8); return r

# ── the grip, the trigger, the hammer ────────────────────────────────────────
def grip():
    g = sh.Obj('Grip'); O = np.array([(.152, .325), (.142, .240), (.134, .110), (.126, -.022), (-.110, -.036), (-.098, .095), (-.084, .180), (-.084, .260), (-.098, .325)])
    sh.prism(g, sh.rounded(O, (0, 0, 0, .018, .018, 0, 0, 0, 0), 2), sh.through('x'), sh.soft_edge(-.043, .043, .006, seg=1), 'spine', dens=.8, longest=.6)
    L = sh.rounded([(.146, .350), (.137, .240), (.129, .110), (.122, -.006), (-.104, -.018), (-.093, .095), (-.079, .180), (-.079, .260), (-.092, .350)], (0, 0, 0, .042, .042, 0, 0, 0, 0), 3)
    for s in (1, -1):
        sh.prism(g, L, lambda a, b, h, s=s: np.array([s * h, a, b]), [(0, .040), (0, .056), (.0075, .073), (.028, .0855)], 'plate', caps=(False, True), dens=1.0, longest=.6)
        slotted(g, (s * .0850, .026, .150), (s, 0, 0), .021, 35 * s)
    return g
def trigger():
    t = sh.Obj('Trigger', at=(0, .335, .352), turns=RIGHT, degrees=-13); Q = sh.spline(np.array([(.335, .372), (.335, .325), (.325, .270), (.330, .215), (.352, .172)]), 6)
    sh.sweep(t, Q, [.026, .026, .026, .025, .023, .019], [.020, .0175, .014, .0115, .0095, .008], .0045, 'trigger', dens=1.0); return t
def hammer():
    h = sh.Obj('Hammer', at=(0, -.158, .394), turns=RIGHT, degrees=38)
    P = [(-.158 + .036 * math.cos(q), .394 + .036 * math.sin(q)) for q in np.radians([-70, -25, 20, 60, 100])] + [(-.205, .4240), (-.246, .4180), (-.262, .4090), (-.262, .3970), (-.240, .3880), (-.207, .3730), (-.192, .3600), (-.172, .3520)]
    sh.prism(h, np.array(P), sh.through('x'), sh.soft_edge(-.0265, .0265, .005, seg=1), 'hammer', dens=1.2)
    return h

# ── the folding sights, both raised ──────────────────────────────────────────
def sight_rear():
    s = sh.Obj('SightRear', at=(0, REAR, .905)); y = REAR
    sh.prism(s, np.array([(-.300, .858), (.075, .858), (.075, .894), (.066, .900), (-.262, .900), (-.300, .884)]) + [y, 0], sh.through('x'), sh.soft_edge(-.088, .088, .006, seg=1), 'sbase', dens=1.2)
    for q in (1, -1): sh.prism(s, sh.rounded([(-.040, .890), (.040, .890), (.034, .930), (.015, .944), (-.015, .944), (-.034, .930)], 0, 1) + [y, 0], sh.through('x'), sh.soft_edge(*sorted((q * .088, q * .108)), .003, seg=1), 'sbase', dens=1.1); rivet(s, (q * .108, y, .920), (q, 0, 0), .0145, .008, 'pin')
    f = lambda a, c, h: np.array([a, y - h, c]); w = .0860
    sh.prism(s, sh.rounded([(-w, .902), (w, .902), (w, 1.276), (.070, 1.296), (-.070, 1.296), (-w, 1.276)], 0, 1), f, sh.soft_edge(-.0110, .0110, .0025, seg=1), 'leaf', [sh.Hole(sh.rect(.092, .316, 0, 1, (0, 1.108)), .0015, dens=.8)], 1.8)
    N = sh.rounded([(-.100, 1.066), (.100, 1.066), (.100, AIM), (.0340, AIM), (.0340, AIM - .026), (.0190, AIM - .044), (-.0190, AIM - .044), (-.0340, AIM - .026), (-.0340, AIM), (-.100, AIM)], 0, 1)
    sh.prism(s, N, f, sh.soft_edge(-.0200, .0200, .0025, seg=1), 'slider', dens=1.6)
    for q in (1, -1): sh.turned(s, [(-.002, .0170), (.015, .0155)], 'knob', (q * .100, y, 1.098), (q, 0, 0), 9, caps=(False, True), dens=1.2)
    sh.sweep(s, [(y - .250, .9035), (y - .16, .9080), (y - .030, .9050)], .022, .004, .001, 'spring', dens=1.0); slotted(s, (0, y - .262, .9005), UP, .016, 70); return s
def sight_front():
    s = sh.Obj('SightFront', at=(0, FRONTS, .858)); y = FRONTS
    sh.prism(s, sh.rounded([(-.085, .800), (.075, .800), (.075, .836), (.060, .846), (-.070, .846), (-.085, .832)], 0, 1) + [y, 0], sh.through('x'), sh.soft_edge(-.046, .046, .006, seg=1), 'sbase', dens=1.1)
    for q in (1, -1): sh.prism(s, sh.rounded([(-.032, .836), (.032, .836), (.028, .874), (.012, .888), (-.012, .888), (-.028, .874)], 0, 1) + [y, 0], sh.through('x'), sh.soft_edge(*sorted((q * .029, q * .046)), .003, seg=1), 'sbase', dens=1.0); rivet(s, (q * .046, y, .865), (q, 0, 0), .0125, .007, 'pin')
    f = lambda a, c, h: np.array([a, y - h, c]); sh.prism(s, sh.rounded([(-.0275, .848), (.0275, .848), (.0275, .960), (.0190, 1.040), (-.0190, 1.040), (-.0275, .960)], 0, 1), f, sh.soft_edge(-.0125, .0125, .003, seg=1), 'arm', [sh.Hole(sh.stadium((0, .915), (0, .985), .0095, 3), .001, dens=.6)], 1.2)
    sh.turned(s, [(1.036, .0190), (1.056, .0205), (1.060, .0205), (AIM, .0195)], 'post', (0, y, 0), UP, 8, caps=(False, True), dens=1.4); return s

def shape(folder=None):
    G = sh.begin(folder or os.path.join(HERE, 'final'), NAME, CLASS)
    body(); barrel(); guard(); bell(); grip(); sight_rear(); sight_front(); rocket(); hammer(); trigger(); return G
POINTS = dict(Grip=(0, 0, 0), Muzzle=(0, 3.930, AX), Sight=(0, REAR, AIM), Support=(0, PEG, -.050))
EXTRA = dict(Rocket=dict(handle=[-.10, 2.68, .30]))
MORE = {}
