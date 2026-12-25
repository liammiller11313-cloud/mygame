"""parts.py: the shapes of the 22 gun parts, each in its own frame. Kit axes: muzzle +Y, top +Z, right +X, one unit = one stud (the exporter turns them to the game's: barrel -Z, top +Y).
Every function builds one piece round its own origin. What the game stretches is built at its true size (0.2 wide, 0.5 deep) and scaled to 1 x 1 when it is written: see STRETCH."""
import math
import numpy as np, shape as sh, ar15 as ar
from shape import Hole, rect, rounded, circle, stadium, soft_edge, through, prism, turned, grid, cap, box, plate, look_frame, Twins, screw
U, D, B, F, R, L = (0, 0, 1), (0, 0, -1), (0, -1, 0), (0, 1, 0), (1, 0, 0), (-1, 0, 0)
A = lambda *q: np.asarray(q, float)
fx, fy, fz = through('x'), through('y'), through('z')
STRETCH = dict(GP_LongMag=(1 / .2, 1 / .5, 1 / .34), GP_QuickMag=(1 / .2, 1 / .5, 1 / .24), GP_ButtPad=(1 / .2, 1, 1 / .5), GP_CheekRest=(1 / .2, 1, 1))      # x, y (along), z (up): true size -> as it is written
MORE = dict(GP_RedDot=dict(line=[0, .28, 0]), GP_Holo=dict(line=[0, .28, 0]), GP_Prism=dict(line=[0, .28, 0]), GP_Scope=dict(line=[0, .30, 0]), GP_Laser=dict(lens=[-.043, -.108, -.205]), GP_Light=dict(lens=[0, -.15, -.25]), GP_Clamp=dict(foot=[0, -.265, 0], inside=.21), GP_RailBase=dict(top=.07),
            GP_LongMag=dict(made_at=[.2, .34, .5]), GP_QuickMag=dict(made_at=[.2, .24, .5]), GP_ButtPad=dict(made_at=[.2, .5, .15]), GP_CheekRest=dict(made_at=[.2, .16, .7]))
LESS = {'': ((0, 1, .52), (2, -1, .70), (1, 1, .85)), 'GP_Trigger': ((2, -1, .4), (0, 1, .8)), 'GP_Spring': ((2, -1, .4),), 'GP_Bolt': ((2, -1, .4),), 'GP_ButtPad': ((0, 1, .6),), 'GP_FlashHider': ((0, 1, .75),), 'GP_Comp': ((0, 1, .7),), 'GP_Choke': ((0, 1, .7),)}      # (axis, way, how much is left)
DENS = {}                                                       # how sharp a whole piece is beside the others
ALL = {}; PRE = 'GP_'
def piece(dens=1.0):
    def d(f): ALL['GP_' + f.__name__] = f; DENS['GP_' + f.__name__] = dens; return f
    return d

SMOOTH = ('glass', 'glassrear', 'lens', 'lens2', 'mirror')
LENSES = {'Scope.glass': ((0, .892, .30), .128, 1), 'Scope.glassrear': ((0, -.918, .30), .084, -1), 'Laser.lens': ((-.043, .196, -.108), .022, 1), 'Laser.lens2': ((.045, .196, -.108), .015, 1), 'Light.mirror': ((0, .238, -.150), .088, 1)}      # where a glass's rim lies, its radius, which way it looks
def after(G, at):
    """Glass is a piece of a ball: its shading comes from that ball and not from its few faces."""
    for n, (c, r, s) in LENSES.items():
        m = at['GP_' + n.split('.')[0]] + c - np.array([0, s, 0]) * r * 2.4; sh.shading(n, lambda x, y, z, m=m: np.sqrt((x - m[0]) ** 2 + (y - m[1]) ** 2 + (z - m[2]) ** 2))
def HANDS():
    import looks; return looks.HANDS

# ── small things more than one of them has ───────────────────────────────────
def shell(o, line, pid, at=(0, 0, 0), axis=F, seg=24, close=True, dens=1.0, flute=None, cuts=1, parts=None):
    """A thing off the lathe whose outline (along, radius) runs all round, outside from back to front and inside back again: a tube with a wall. pid: one name for each step."""
    f = look_frame(at, axis, U if abs(axis[2]) < .9 else B); a = np.arange(seg) * 2 * np.pi / seg - np.pi / 2; line = list(line) + ([line[0]] if close else []); k = lambda y, r: np.array([1 if flute is None else flute(math.degrees(t) % 360, y, r) for t in a])
    G = np.array([[f(-u, v, y) for u, v in zip(np.cos(a) * r * k(y, r), np.sin(a) * r * k(y, r))] for y, r in line]); n = len(line); pid = [pid] * (n - 1) if isinstance(pid, str) else pid; I = o.add(G[:-1].reshape(-1, 3)).reshape(n - 1, seg) if close else o.add(G.reshape(-1, 3)).reshape(n, seg); I = np.r_[I, I[:1]] if close else I
    # islands: the outside, the ends and the inside each by themselves, where the outline turns back
    for i0, i1, inward, d in parts or [(0, n - 1, False, dens)]:
        q = np.linspace(0, seg, cuts + 1).round().astype(int) if not inward else [0, seg]; flat = max(abs(line[i][0] - line[i0][0]) for i in range(i0, i1 + 1)) < 1e-3
        u, w = f(1, 0, 0) - f(0, 0, 0), f(0, 1, 0) - f(0, 0, 0)
        if flat: s = 1 if (line[i1][1] < line[i0][1]) == (inward is not None and i0 > 0) else 1; grid(o, G[i0:i1 + 1], pid[i0:i1], idx=I[i0:i1 + 1], out=(f(0, 0, 1) - f(0, 0, 0)) * (1 if inward is False else -1), plane=(u, w), dens=d)
        else: grid(o, G[i0:i1 + 1], pid[i0:i1], idx=I[i0:i1 + 1], inward=inward, parts=[(a_, b_, d) for a_, b_ in zip(q, q[1:])])
    return G, I
def nut(o, at, n, r, h, pid='nut', dens=1.2, turn=0, root=.002):
    """A six-sided head with broken corners, a small hole in its middle left to the paint."""
    plate(o, circle(r, 6, math.radians(turn)), look_frame(at, n), [(0, -root), (0, h * .7), (r * .16, h)], pid, dens)
def knob(o, at, n, r, h, pid='knob', seg=20, dens=1.2, teeth=True, deep=.07, bev=None):
    """A flat round knob with a milled rim."""
    b = bev or min(.006, h * .3); fl = (lambda a, y: 1 - deep * (int(round(a / (360 / seg))) % 2) if .001 < y < h - b * .5 else 1.0) if teeth else None
    turned(o, [(-.002, r), (h - b, r), (h, r - b)], pid, at, n, seg, caps=(False, True), dens=dens, flute=fl, up=(.3, .2, 1))
def allen(o, at, n, r, h, pid='bolt', seg=12, dens=1.2):
    """A cap screw with a real six-sided hole."""
    prism(o, circle(r, seg), look_frame(at, n), [(0, -.002), (0, h - r * .16), (r * .16, h)], pid, [Hole(circle(r * .52, 6, .3), 0, min(h * .75, .012), 'slot', 'slot', .8)], dens, caps=(False, True))
def lug(o, y0, y1, zt=.062, half=.086, pid='mount', jaw=True, dens=1.0):
    """The foot of an optic: a block that sits on the rail with a loose jaw on its left side. The jaw's face stays inside x = -.100."""
    P = rounded([(-half, 0), (-.052, 0), (-.045, .013), (.045, .013), (.052, 0), (half + .004, 0), (half + .010, .010), (half + .010, .036), (half - .006, zt), (-half + .006, zt), (-half, zt - .010)], (0, 0, 0, 0, 0, .002, .004, .004, .003, .003, .003), 2); prism(o, P, fy, soft_edge(y0, y1, .005, seg=1), pid, dens=dens, longest=.4)
    m = (y0 + y1) / 2; [box(o, (-.046, m + q - .013, .001), (.046, m + q + .013, .016), pid, .002, 'x', seg=1, dens=.8, caps=(False, False)) for q in ((0,) if y1 - y0 < .4 else (-.13, .13))]
    if jaw: prism(o, rounded([(y0 + .012, .002), (y1 - .012, .002), (y1 - .012, .038), (y1 - .024, .048), (y0 + .024, .048), (y0 + .012, .038)], .003, 2), lambda a, b, h: A(-half + .002 - h, a, b), [(0, 0), (0, .009), (.003, .012)], pid, caps=(False, True), dens=dens * 1.1)

# ── sights ───────────────────────────────────────────────────────────────────
@piece(1.12)
def RedDot(o):
    lug(o, -.150, .150)
    for y in (-.095, .095): nut(o, (-.0955, y, .024), L, .0165, .0045, 'bolt', turn=20); turned(o, [(-.002, .0145), (.004, .0145)], 'bolt', (.0955, y, .022), R, 10, caps=(False, True))
    box(o, (-.066, -.150, .058), (.066, .150, .088), 'mount', .003, 'z', seg=1, dens=.8, caps=(False, False))
    # the body, with a tray sunk into its top: there the little lamp sits
    P = rounded([(-.094, -.180), (.094, -.180), (.094, .176), (-.094, .176)], (.030, .030, .014, .014), 3)
    prism(o, P, fz, [(.006, .083), (0, .090), (0, .160), (.004, .170), (.014, .178)], 'body', [Hole(rounded([(-.056, -.138), (.056, -.138), (.056, .070), (-.056, .070)], .018, 3), .003, .040, 'tray', 'tray', 1.0)], 1.2, longest=.5)
    prism(o, rounded([(-.024, -.120), (.024, -.120), (.024, -.078), (.012, -.062), (-.012, -.062), (-.024, -.078)], .005, 2), fz, [(0, .136), (0, .156), (.004, .160)], 'lampbox', caps=(False, True), dens=1.0); turned(o, [(-.002, .0070), (.004, .0060), (.006, .0030)], 'emitter', (0, -.062, .148), F, 8, caps=(False, True), dens=1.6)
    # the window's frame, open right through, and the wings that guard it
    O = rounded([(-.099, .150), (.099, .150), (.099, .400), (-.099, .400)], (0, 0, .052, .052), 7); W = rounded([(-.080, .193), (.080, .193), (.080, .378), (-.080, .378)], (.012, .012, .036, .036), 5)
    prism(o, O, fy, soft_edge(.074, .172, .007, seg=1), 'frame', [Hole(W, .004, pid='rim', dens=1.0)], 1.25, longest=.5)
    grid(o, [[(x * q[0], q[1], .2855 + (z - .2855) * q[0]) for x, z in W] for q in ((1.0, .128), (.955, .130), (.955, .1355), (1.0, .1375))], 'lensrim', dens=1.0, inward=True)
    for s in (1, -1): prism(o, rounded([(-.105, .166), (.080, .166), (.080, .350), (.066, .350), (-.010, .232), (-.105, .186)], (0, 0, 0, .012, .05, .010), 3), lambda a, b, h, s=s: A(s * (.083 + h), a, b), [(0, 0), (0, .011), (.004, .0145)], 'body', caps=(True, True), dens=1.1, longest=.4)
    # two rubber keys and the lid of its battery on the left, the two adjusters on the right and on the roof
    for y, k in ((.080, 'plus'), (.020, 'minus')): plate(o, stadium((y - .008, .124), (y + .008, .124), .0165, 5), lambda a, b, h: A(-.094 - h, a, b), [(-.002, -.002), (0, .0025), (.004, .0055)], 'key', 1.5)
    screw(o, (.094, -.095, .124), R, .021, 25, 'slot', .0045, .0030, .003, 14, 1.2); screw(o, (.094, .060, .124), R, .015, 70, 'hex', .0045, seg=12); screw(o, (.0, .124, .398), U, .013, 10, 'slot', .0035, .0025, .003, 10)
@piece(1.0)
def Holo(o):
    lug(o, -.235, .235, .066, .090)
    for y in (-.150, .150): knob(o, (-.099, y, .030), L, .030, .020, 'knob', 14, 1.2, False); allen(o, (.098, y, .026), R, .017, .009)
    # the body: its back leans, its nose slopes down to the battery box
    P = rounded([(-.300, .062), (.275, .062), (.275, .150), (.255, .172), (-.262, .172), (-.292, .150)], (.008, 0, .012, .012, .024, .02), 3); prism(o, P, fx, soft_edge(-.110, .110, .012, seg=2), 'body', dens=1.15, longest=.5)
    # the battery box lies across the front
    prism(o, circle(.056, 14) + (.250, .121), fx, soft_edge(-.106, .106, .008, seg=1), 'body', dens=1.05, longest=.5)
    knob(o, (-.104, .250, .121), L, .050, .0155, 'cap', 20, 1.3, False); turned(o, [(-.002, .046), (.008, .046), (.012, .040)], 'cap', (.104, .250, .121), R, 16, caps=(False, True))
    # the hood: a steel shell with an open window; it slopes forward on top
    k = o.mark(); O = rounded([(-.1165, .160), (.1165, .160), (.1165, .460), (-.1165, .460)], (0, 0, .040, .040), 4); W = rounded([(-.1035, .178), (.1035, .178), (.1035, .440), (-.1035, .440)], (.010, .010, .028, .028), 3)
    prism(o, O, fy, soft_edge(-.040, .200, .005, seg=1), 'hood', [Hole(W, .003, pid='window', dens=.9)], 1.15, longest=.5)
    ar.cut(o, k, *[(lambda t, s=s: prism(t, rounded([(.028, .262), (.112, .262), (.132, .300), (.132, .372), (.028, .372)], (.014, .012, .012, .014, .014), 3), fx, [(0, min(s * .09, s * .14)), (0, max(s * .09, s * .14))], 'window', dens=.8)) for s in (1, -1)])
    for s in (1, -1):                                      # the cheeks that carry it
        prism(o, rounded([(-.110, .150), (.232, .150), (.205, .238), (-.030, .238), (-.060, .222)], (.004, .004, .012, .012, .02), 3), lambda a, b, h, s=s: A(s * (.108 + h), a, b), [(0, 0), (0, .0085), (.0035, .012)], 'hood', caps=(False, True), dens=1.1)
        for y in (-.052, .172): ar.dome(o, (s * .1195, y, .190), (s, 0, 0), .0135, .0040, 10, 'screw')
    # two panes' frames: thin rims, nothing in them
    for y in (-.012, .176): grid(o, [[(x * q, y + d, .309 + (z - .309) * q) for x, z in W] for q, d in ((1.0, -.002), (.972, .0), (.972, .008), (1.0, .010))], 'lensrim', dens=.8, inward=True)
    # behind: two keys with arrows, on the left a row of three small ones, right the adjusters
    for s in (1, -1): plate(o, stadium((s * .052 - .017, .112), (s * .052 + .017, .112), .0195, 5), lambda a, b, h: A(a, -.297 - h, b), [(-.002, -.004), (0, .0045), (.004, .0075)], 'key', 1.6)
    for y in (-.215, -.120): screw(o, (.110, y, .128), R, .021, 30 - y * 400, 'slot', .0045, .0030, .003, 14, 1.1)
@piece(.95)
def Prism(o):
    ln = [(-.490, .112), (-.482, .118), (-.370, .118), (-.360, .111), (-.225, .100), (.195, .100), (.300, .130), (.482, .130), (.490, .121), (.455, .112), (.190, .086), (-.445, .084), (-.460, .096)]
    shell(o, ln, ['eyecup'] * 3 + ['tube'] * 4 + ['lip'] * 2 + ['inside'] * 3 + ['lip'], (0, 0, .28), F, 22, parts=[(0, 4, False, 1.0), (4, 8, False, 1.0), (8, 9, True, .8), (9, 11, True, .42), (11, 13, True, .8)], cuts=2)
    # a pane's ring at both ends, so that one sees where the glass would sit
    for y, r in ((-.452, .0850), (.440, .1115)): shell(o, [(y, r + .001), (y - .003, r - .007), (y + .006, r - .007)][::1 if y < 0 else 1], 'lensrim', (0, 0, .28), F, 16, close=False, parts=[(0, 2, True, .7)])
    # the housing round its middle
    O = rounded([(-.074, .158), (.074, .158), (.118, .204), (.118, .338), (.070, .392), (-.070, .392), (-.118, .338), (-.118, .204)], .012, 2); prism(o, O, fy, soft_edge(-.200, .190, .010, seg=1), 'body', [Hole(circle(.097, 12) + (0, .28), 0, dens=.1)], 1.15, longest=.4)
    for s in (1, -1): plate(o, rounded([(-.165, .222), (.150, .222), (.150, .322), (-.165, .322)], .014, 3), lambda a, b, h, s=s: A(s * (.1165 + h), a, b), [(0, 0), (.003, .0045)], 'panel', 1.2)
    # the caps over its two adjusters, a dial for the light, a strand of glowing glass on the roof
    turned(o, [(-.004, .052), (.006, .052), (.010, .047), (.014, .052), (.040, .052), (.048, .044)], ['tube'] * 1 + ['knurl'] * 4, (0, .085, .392), U, 18, caps=(False, True), dens=1.2)
    turned(o, [(-.002, .040), (.003, .040), (.004, .036), (.0095, .036)], ['tube'] * 2 + ['knurl'], (.1205, .085, .272), R, 14, caps=(False, True), dens=1.0)
    knob(o, (-.1205, .078, .272), L, .040, .0095, 'dial', 18, 1.3, False)
    prism(o, rounded([(-.180, .388), (-.010, .388), (-.024, .408), (-.166, .408)], .004, 2), fx, soft_edge(-.026, .026, .004, seg=1), 'body', dens=1.0, caps=(True, True)); turned(o, [(-.062, .0085), (.062, .0085)], 'fibre', (0, -.095, .4085), F, 8, dens=1.4)
    # the foot: a bridge with an opening, two throw levers
    lug(o, -.215, .215, .068, .086, jaw=False)
    prism(o, rounded([(-.190, .060), (.190, .060), (.150, .105), (.150, .170), (-.160, .170), (-.160, .105)], (0, 0, .02, 0, 0, .02), 3), fx, soft_edge(-.056, .056, .006, seg=1), 'mount', [Hole(stadium((-.075, .112), (.075, .112), .020, 5), .003, dens=.5)], .9, longest=.4)
    for y, s in ((-.120, 1), (.120, 1)):
        turned(o, [(-.002, .024), (.012, .024), (.015, .020)], 'lever', (-.086, y, .034), L, 14, caps=(False, True)); prism(o, rounded([(y - .012, .046), (y - .016, .020), (y - .080, .016), (y - .098, .024), (y - .098, .034), (y - .080, .040)], (.004, .008, .006, .006, .004, .01), 2), lambda a, b, h: A(-.088 - h, a, b), [(0, 0), (0, .009), (.003, .012)], 'lever', caps=(False, True), dens=1.1); ar.dome(o, (-.101, y, .034), L, .010, .003, 8, 'screw')
@piece(.80)
def Scope(o):
    c = (0, 0, .30); T = .070
    ln = [(-.918, .084), (-.950, .092), (-.950, .103), (-.942, .109), (-.700, .104), (-.690, .098), (-.606, T), (-.160, T), (-.125, .086), (.025, .086), (.060, T), (.400, T), (.450, .078), (.640, .138), (.690, .144), (.850, .144), (.856, .150), (.944, .150), (.950, .146), (.950, .137), (.892, .128)]
    pid = ['lip', 'eyecup', 'eyecup', 'eyebell'] + ['tube'] * 10 + ['bell'] * 5 + ['lip'] * 1
    G, I = shell(o, ln, pid, c, F, 22, close=False, cuts=2, parts=[(0, 1, True, .7), (1, 6, False, 1.0), (6, 11, False, 1.0), (11, 19, False, 1.0), (19, 20, True, .8)])
    # both ends are closed with glass, a little out from the middle as glass is
    for y, r, s, p in ((-.918, .084, -1, 'glassrear'), (.892, .128, 1, 'glass')):
        n = 22; a = np.arange(n) * 2 * np.pi / n - np.pi / 2; rr = [(r, 0), (r * .55, r * .13)]; G = [[(math.cos(t) * q, y + s * h, .30 + math.sin(t) * q) for t in a] for q, h in rr]; J = grid(o, G, p, out=A(0, s, 0), plane=(A(1, 0, 0), A(0, 0, 1)), dens=1.1); cap(o, J[-1], p, A(0, s, 0), 1.1, (A(1, 0, 0), A(0, 0, 1)))
    # the ring that turns its power, with a thumb stud; the two turrets
    turned(o, [(-.690, .0995), (-.686, .1030), (-.632, .1030), (-.628, .0990)], 'knurl', c, F, 22, caps=(False, False), dens=1.0); prism(o, rounded([(-.674, .390), (-.642, .390), (-.646, .416), (-.670, .416)], .004, 2), fx, soft_edge(-.014, .014, .003, seg=1), 'knurl')
    y = -.050; tr = lambda q: ['tube'] * 2 + ['drum'] + ['knurl'] * 4
    turned(o, [(.070, .054), (.100, .050), (.104, .0590), (.139, .0590), (.144, .0540), (.149, .0620), (.192, .0620), (.200, .0550)], tr(0), (0, y, .30), U, 16, caps=(False, True), dens=1.15)
    turned(o, [(.070, .048), (.090, .044), (.093, .0510), (.112, .0510), (.1165, .0470), (.120, .0530), (.145, .0530), (.150, .0480)], tr(0), (0, y, .30), R, 14, caps=(False, True), dens=1.0)
    knob(o, (-.082, y, .30), L, .048, .040, 'cap', 16, 1.2, False)
    # two rings with their feet
    T1 = Twins()
    for i, y in enumerate((-.360, .235)):
        with T1:
            a = np.radians(np.linspace(-52, 232, 13)); O = np.r_[[(-.088, 0), (-.052, 0), (-.045, .013), (.045, .013), (.052, 0), (.092, 0), (.098, .010), (.098, .034), (.080, .058), (.052, .072), (.048, .190)], np.stack([.0915 * np.cos(a), .30 + .0915 * np.sin(a)], 1), [(-.048, .190), (-.052, .072), (-.088, .058)]]; prism(o, O, fy, soft_edge(y - .046, y + .046, 0), 'ring', dens=1.0, longest=.5)
            for s in (1, -1):
                box(o, (min(s * .080, s * .1105), y - .042, .272), (max(s * .080, s * .1105), y + .042, .328), 'ring', 0, 'y')
                for d in (-.021, .021): ar.dome(o, (s * .0990, y + d, .328), U, .0105, .0080, 6, 'capscrew')
            nut(o, (-.0875, y, .032), L, .024, .013, 'bolt'); ar.dome(o, (.098, y, .022), R, .012, .003, 8, 'bolt')
@piece(.62)
def RailBase(o):
    P = rounded([(-.075, 0), (.075, 0), (.075, .012), (.064, .024), (-.064, .024), (-.075, .012)], .002, 2); prism(o, P, fy, soft_edge(-.400, .400, .004, seg=1), 'rail', dens=.9, longest=.9)
    box(o, (-.050, -.396, .020), (.050, .396, .050), 'rail', .002, 'z', seg=1, dens=.9, caps=(False, True))
    T = [Twins(), Twins()]; p = .0610; n = 13; sec = [(-.066, .040), (-.070, .050), (-.058, .070), (.058, .070), (.070, .050), (.066, .040)]
    for i in range(n):
        y = (i - 6) * p
        if i in (1, 4, 8, 11): screw(o, (0, y, .050), U, .0240, 20 + i * 47, 'slot', .0055, .0034, .0036, 14, 1.4); continue
        with T[i % 2]: G = [[(x, y + d, z) for x, z in sec] for d in (-.0175, .0175)]; J = grid(o, G, 'rail', dens=.95, parts=[(0, 5, .95), (5, 6, .3)]); cap(o, J[0], 'rail', A(*B), .8); cap(o, J[-1], 'rail', A(*F), .8)

# ── muzzles: the middle of the rear face is the origin ───────────────────────
def flats(n, r, y0, y1):
    """Turns a round thing into one with n flats between two places."""
    return lambda a, y: 1.0 if not (y0 < y < y1) else min(1.0, math.cos(math.pi / n) * 1.035 / math.cos(((a + 180 / n) % (360 / n) - 180 / n) * math.pi / 180))
@piece(1.2)
def FlashHider(o):
    k = o.mark(); r = .066
    turned(o, [(0, .056), (.004, .060), (.030, .060), (.034, r), (.090, r), (.094, .058), (.108, .058), (.112, r), (.320, r), (.334, r * .97), (.340, r * .88)], ['steel'] * 10, (0, 0, 0), F, 22, bore=[(.340, .046), (.120, .040), (.115, .024), (.080, .024)], bore_dens=.7, mouth_pid='crown', dens=1.2, flute=flats(6, r, .033, .091))
    def t(q):
        for a in (90, 18, -54, 162, 234): n = A(math.cos(math.radians(a)), 0, math.sin(math.radians(a))); prism(q, stadium((0, .158), (0, .300), .0150, 4), look_frame((0, 0, 0), n, F), [(0, .026), (0, r + .004)], 'cutedge', dens=.8)
    sh.carve(o, ar.tool(t), k)
@piece(1.15)
def Comp(o):
    k = o.mark(); r = .078
    turned(o, [(0, .062), (.005, .068), (.026, .068), (.030, r), (.086, r), (.091, .070), (.104, .070), (.109, r), (.400, r), (.412, r * .96), (.420, r * .87)], 'steel', (0, 0, 0), F, 24, bore=[(.420, .040), (.405, .034), (.300, .034), (.290, .034)], bore_dens=.7, mouth_pid='crown', dens=1.2, flute=flats(6, r, .029, .087))
    def side(s): return lambda t: [prism(t, stadium((y - .012, -.034), (y + .012, .034), .0190, 4), fx, [(0, min(s * .022, s * .1)), (0, max(s * .022, s * .1))], 'cutedge', dens=.9) for y in (.158, .238, .318)]
    top = lambda t: [prism(t, stadium((x * .020, y), (x * .034, y), .0085, 3), fz, [(0, .026), (0, .1)], 'cutedge', dens=.8) for x in (1, -1) for y in (.198, .278, .358)]
    ar.cut(o, k, side(1), side(-1), top)
@piece(.92)
def Suppressor(o):
    r = .098; k = o.mark(); fl = lambda a, y: 1.0 if not (.034 < y < .108) else (.965 if round(a / 11.25) % 2 else 1.0)
    turned(o, [(0, .062), (.006, .073), (.030, .073), (.036, .086), (.106, .086), (.112, .076), (.128, .076), (.132, .092), (.142, r)], ['steel'] * 2 + ['knurl'] * 3 + ['steel'] * 3, (0, 0, 0), F, 24, caps=(True, False), dens=1.1)
    turned(o, [(.142, r), (.150, r), (.156, .0955), (.164, .0955), (.170, r), (.930, r), (.936, .0950), (.944, .0950), (.950, r), (1.034, r), (1.046, .0935), (1.050, .0860)], ['can'] * 5 + ['frontcap'] * 6, (0, 0, 0), F, 24, caps=(False, False), dens=1.0, split=2)
    # the front cap: a dished face with the bore, six holes for a wrench
    shell(o, [(1.050, .0860), (1.050, .0700), (1.036, .0600), (1.036, .0400), (1.044, .0360), (1.044, .0300), (.900, .0270)], ['frontcap'] * 5 + ['bore'], (0, 0, 0), F, 24, close=False, parts=[(0, 1, False, 1.0), (1, 2, True, 1.0), (2, 3, False, 1.0), (3, 4, False, 1.0), (4, 5, False, 1.0), (5, 6, True, .5)])
    I = o.add([(math.cos(a) * .0270, .900, math.sin(a) * .0270) for a in np.arange(8) * math.pi / 4]); cap(o, I, 'bore', A(*F), .3)
    # the lever of its quick lock
    prism(o, rounded([(.040, -.016), (.108, -.020), (.158, -.010), (.158, .010), (.108, .020), (.040, .016)], .007, 3), lambda a, b, h: A(-.083 - h, a, b), [(0, 0), (0, .009), (.003, .013)], 'lever', caps=(False, True), dens=1.2)
@piece(1.2)
def Choke(o):
    k = o.mark(); r = .100; n = 28
    turned(o, [(0, .084), (.006, .090), (.040, .090), (.044, r), (.110, r), (.114, .092), (.128, .092), (.132, .097), (.286, .097), (.296, .094), (.300, .088)], ['steel'] * 3 + ['knurl'] * 1 + ['steel'] * 6, (0, 0, 0), F, n, bore=[(.300, .074), (.250, .072), (.030, .068), (.020, .068)], bore_dens=.8, mouth_pid='crown', dens=1.2)
    slot = lambda q: [prism(q, stadium((0, .192), (0, .232), .0120, 4), look_frame((0, 0, 0), A(math.cos(a), 0, math.sin(a)), F), [(0, .060), (0, .112)], 'cutedge', dens=.8) for a in np.radians(np.arange(8) * 45 + 22.5)]
    teeth = lambda q: [prism(q, rounded([(-.016, .262), (.016, .262), (.016, .320), (-.016, .320)], (.012, .012, 0, 0), 3), look_frame((0, 0, 0), A(math.cos(a), 0, math.sin(a)), F), [(0, .055), (0, .112)], 'cutedge', dens=.8) for a in np.radians(np.arange(8) * 45)]
    ar.cut(o, k, slot, teeth)

# ── what hangs under the guard: the middle of the clamp's top face is the origin ─────────────────────────────────────────────
def hanger(o, y0, y1, low, half=.078, pid='mount', bolts=()):
    """The clamp: a block with a hollow in its top for the rail, a loose jaw on the left with its bolts."""
    O = rounded([(-half, low), (half, low), (half, -.008), (half - .008, 0), (.052, 0), (.046, -.018), (-.046, -.018), (-.052, 0), (-half + .008, 0), (-half, -.008)], (.012, .012, .003, .003, .003, .003, .003, .003, .003, .003), 2); prism(o, O, fy, soft_edge(y0, y1, .006, seg=1), pid, dens=1.0, longest=.4)
@piece(.92)
def Vertical(o):
    hanger(o, -.118, .118, -.085, .076)
    prism(o, rounded([(-.100, -.066), (.100, -.066), (.100, -.004), (-.100, -.004)], .010, 3), lambda a, b, h: A(-.074 - h, a, b), [(0, 0), (0, .007), (.003, .010)], 'mount', caps=(False, True))
    for y in (-.058, .058): ar.dome(o, (-.0830, y, -.034), L, .0170, .0020, 12, 'bolt', dens=1.6)
    for y in (-.058, .058): nut(o, (.0760, y, -.034), R, .0175, .0090, 'bolt')
    # the grip: an oval with four hollows for the fingers in front, swelling to its foot
    zs = [-.070, -.092, -.115, -.150, -.185, -.220, -.255, -.290, -.325, -.360, -.395, -.430, -.465, -.500, -.545, -.600, -.668]; n = 16; a = np.arange(n) * 2 * np.pi / n - np.pi / 2; G = []
    for z in zs:
        t = (-z - .07) / .6; w = .0745 - .010 * sh.smooth(-z, .09, .16) + .006 * sh.smooth(-z, .40, .66); d = .104 - .020 * sh.smooth(-z, .09, .16) + .006 * sh.smooth(-z, .42, .66); f_ = .011 * math.cos((-z - .150) / .105 * 2 * math.pi) * sh.smooth(-z, .12, .16) * (1 - sh.smooth(-z, .575, .61))
        G.append([(math.copysign(abs(math.cos(q)) ** .86, math.cos(q)) * w, math.copysign(abs(math.sin(q)) ** .86, math.sin(q)) * d + (f_ * max(0, math.sin(q)) ** 1.5) - .004, z) for q in a])
    grid(o, G, 'grip', parts=[(0, n // 2, 1.1), (n // 2, n, 1.1)])
    # its foot: a lid that turns, with a slot for a coin
    q = lambda s, w, d: [(math.copysign(abs(math.cos(t)) ** .86, math.cos(t)) * w * s, math.copysign(abs(math.sin(t)) ** .86, math.sin(t)) * d * s - .004) for t in a]; prism(o, q(1, .0775, .098), lambda x, y, h: A(x, y, -.664 - h), [(.008, 0), (0, .006), (0, .058), (.004, .070), (.014, .076)], 'gripfoot', dens=1.0, caps=(True, True), longest=.4)

@piece(.9)
def Angled(o):
    hanger(o, -.316, .316, -.050, .074)
    # seen from the left: a wedge the palm pushes against, open in the middle; its front edge has steps for the thumb
    O = rounded([(-.300, -.040), (.300, -.040), (.318, -.062), (.314, -.108), (.196, -.262), (.176, -.330), (.146, -.358), (.098, -.352), (.040, -.262), (-.110, -.142), (-.300, -.082)], (.0, .010, .02, .03, .10, .03, .03, .03, .14, .20, .015), 3)
    prism(o, O, fx, [(.016, -.0880), (.005, -.0820), (0, -.0700), (0, .0700), (.005, .0820), (.016, .0880)], 'grip', [Hole(rounded([(.010, -.084), (.226, -.084), (.150, -.214), (.108, -.226)], (.022, .024, .03, .03), 4), .006, pid='grip', dens=.7)], 1.05, longest=.5)
    for y in (-.250, .250): ar.dome(o, (-.0730, y, -.026), L, .0155, .0040, 12, 'bolt', dens=1.6); nut(o, (.0735, y, -.026), R, .0165, .0085, 'bolt')
@piece(1.1)
def Laser(o):
    hanger(o, -.150, .150, -.050, .080)
    for y in (-.095, .095): knob(o, (-.079, y, -.026), L, .0205, .0165, 'knob', 12, 1.2, False); nut(o, (.079, y, -.026), R, .0165, .0085, 'bolt')
    # the box: chamfered below, its front with two sunk eyes
    O = rounded([(-.092, -.046), (-.098, -.056), (-.098, -.158), (-.066, -.200), (.066, -.200), (.098, -.158), (.098, -.056), (.092, -.046)], (.004, .008, .014, .014, .014, .014, .008, .004), 3); prism(o, O, fy, [(.012, -.196), (.003, -.190), (0, -.182), (0, .168), (.004, .176), (.012, .180)], 'body', dens=1.15, longest=.4)
    for x, r, p in ((-.043, .034, 'lens'), (.045, .027, 'lens2')):
        z = -.108; shell(o, [(.176, r), (.206, r), (.210, r - .004), (.210, r - .010), (.196, r - .012)], ['bezel'] * 3 + ['inside'], (x, 0, z), F, 16, close=False, parts=[(0, 3, False, 1.2), (3, 4, True, .9)]); n = 16; a = np.arange(n) * 2 * np.pi / n; q = r - .012; J = grid(o, [[(x + math.cos(t) * q * k, .196 + h, z + math.sin(t) * q * k) for t in a] for k, h in ((1, 0), (.55, .004))], p, out=A(*F), plane=(A(*R), A(*U)), dens=1.6); cap(o, J[-1], p, A(*F), 1.6, (A(*R), A(*U)))
    # a rubber key and the turning switch on its left, two adjusters below, the battery's lid behind
    plate(o, stadium((.050, -.112), (.100, -.112), .0220, 5), lambda a_, b, h: A(-.0975 - h, a_, b), [(-.002, -.001), (0, .0010), (.0045, .0024)], 'key', 1.4)
    screw(o, (.098, .110, -.110), R, .0150, 25, 'slot', .0020, .0026, .002, 12); screw(o, (.098, -.020, -.110), R, .0150, 75, 'slot', .0020, .0026, .002, 12) 
    turned(o, [(-.002, .038), (.012, .038), (.0160, .033)], 'cap', (0, -.194, -.112), B, 18, caps=(False, True), dens=1.2, flute=lambda a_, y: .94 if .001 < y < .013 and round(a_ / 20) % 2 else 1.0)
@piece(1.05)
def Light(o):
    hanger(o, -.120, .120, -.070, .074)
    knob(o, (-.073, 0, -.034), L, .028, .024, 'knob', 16, 1.2); nut(o, (.073, 0, -.034), R, .020, .010, 'bolt')
    c = (0, 0, -.150); box(o, (-.050, -.090, -.110), (.050, .090, -.060), 'mount', .004, 'z', seg=1, dens=.7, caps=(False, False))
    # tail switch, body with cooling rings, head, a bezel with six dents
    fl = lambda a, y, r: .90 if y > .243 and r > .095 and (a + 15) % 60 < 30 else 1.0
    n = 22; ln = [(-.246, .046), (-.240, .062), (-.232, .070), (-.150, .070), (-.142, .063), (-.134, .069), (.050, .069), (.056, .079), (.066, .079), (.072, .070), (.080, .086), (.092, .086), (.100, .074), (.112, .100), (.130, .109), (.172, .109), (.180, .102), (.190, .110), (.252, .110), (.260, .104), (.260, .092), (.238, .088)]
    shell(o, ln, ['tail'] * 3 + ['body'] * 9 + ['head'] * 4 + ['bezel'] * 5, c, F, n, close=False, cuts=2, parts=[(0, 6, False, 1.0), (6, 13, False, 1.0), (13, 19, False, 1.05), (19, 20, False, 1.0), (20, 21, True, 1.0)])
    J = o.add([(math.cos(t) * .046, -.246, -.15 + math.sin(t) * .046) for t in np.arange(12) * math.pi / 6]); cap(o, J, 'tail', A(*B), .9); knob(o, (0, -.245, -.150), B, .034, .015, 'key', 12, 1.2, False)
    # the mirror goes down behind the glass: painted; the glass itself is a little round
    a = np.arange(n) * 2 * np.pi / n; q = .088; J = grid(o, [[(math.cos(t) * q * k, .238 + h, -.15 + math.sin(t) * q * k) for t in a] for k, h in ((1, 0), (.72, .005), (.36, .009))], 'mirror', out=A(*F), plane=(A(*R), A(*U)), dens=1.25); cap(o, J[-1], 'mirror', A(*F), 1.25, (A(*R), A(*U)))
@piece(.58)
def Clamp(o):
    r0, r1 = .210, .232; h = .080; n = 32
    shell(o, [(-h, r0 + .002), (-h + .002, r0 + .012), (-h + .008, r1), (h - .008, r1), (h - .002, r0 + .012), (h, r0 + .002), (h - .006, r0), (-h + .006, r0)], ['band'] * 8, (0, 0, 0), F, n, dens=.9, cuts=3, parts=[(0, 5, False, 1.0), (5, 8, True, .6)])
    for s in (1, -1):                                      # where its halves meet: two ears each side, a gap, two screws from above
        for z0, z1 in ((.006, .036), (-.036, -.006)): box(o, (min(s * .218, s * .262), -h + .006, z0), (max(s * .218, s * .262), h - .006, z1), 'band', 0, 'y')
        for y in (-.042, .042): ar.dome(o, (s * .2465, y, .036), U, .0115, .0090, 8, 'capscrew'); nut(o, (s * .2465, y, -.035), D, .0120, .007, 'bolt', 1.0)
    # the foot: a short rail with three teeth
    prism(o, rounded([(-.050, -.200), (-.050, -.248), (.050, -.248), (.050, -.200)], 0, 2), fy, soft_edge(-h + .002, h - .002, .003, seg=1), 'band', dens=.8); T = Twins()
    for y in (-.054, 0, .054):
        with T: sec = [(-.054, -.232), (-.0665, -.242), (-.055, -.265), (.055, -.265), (.0665, -.242), (.054, -.232)]; G = [[(x, y + d, z) for x, z in sec] for d in (-.016, .016)]; J = grid(o, G, 'band', dens=.9, parts=[(0, 5, .9), (5, 6, .3)]); cap(o, J[0], 'band', A(*B), .7); cap(o, J[-1], 'band', A(*F), .7)

# ── magazines and shells ─────────────────────────────────────────────────────
@piece(.85)
def LongMag(o):
    """True size .2 x .34 x .5; ribs go round it, a plate closes it below, a dark mouth above where the magazine goes in."""
    O = rect(.190, .490, .034, 3); lv = [(.004, 0), (0, -.006), (0, -.046)]
    z = -.046
    for i in range(5): lv += [(.007, z - .006), (.007, z - .016), (0, z - .022), (0, z - .044)]; z -= .044
    lv += [(0, -.302)]; prism(o, O, lambda a, b, h: A(a, b, -h), [(i, -q) for i, q in lv], 'sleeve', [], 1.0, caps=(False, False), longest=.4)
    I = rect(.166, .466, .026, 4); grid(o, [[(x, y, 0) for x, y in rect(.182, .482, .030, 4)], [(x, y, -.001) for x, y in I]], 'sleeve', out=A(*U), plane=(A(*R), A(*F)), dens=.6); J = grid(o, [[(x, y, -.001) for x, y in I], [(x, y, -.030) for x, y in I]], 'inside', inward=True, dens=.4); cap(o, J[-1], 'inside', A(*U), .35)
    prism(o, rect(.200, .500, .038, 4), lambda a, b, h: A(a, b, -.294 - h), [(.008, 0), (0, .005), (0, .034), (.004, .042), (.012, .046)], 'foot', dens=1.0, longest=.4)
    for s in (1, -1):                                      # a smooth field in its ribs for the mark, and two pins
        plate(o, rounded([(-.085, -.236), (.085, -.236), (.085, -.082), (-.085, -.082)], .014, 3), lambda a, b, h, s=s: A(s * (.0935 + h), a, b), [(-.002, -.004), (0, .0025), (.003, .0050)], 'field', 1.25)


@piece(1.0)
def QuickMag(o):
    """True size .2 x .24 x .5: a rubber boot with a loop to pull by."""
    O = rect(.196, .496, .040, 3); prism(o, O, lambda a, b, h: A(a, b, -h), [(.010, 0), (0, .008), (0, .026), (.008, .032), (.008, .040), (0, .046), (0, .062), (.008, .068), (.008, .076), (0, .082), (0, .098), (.006, .110), (.020, .116)], 'rubber', caps=(False, True), dens=1.0, longest=.4)
    I = rect(.156, .456, .026, 4); grid(o, [[(x, y, 0) for x, y in rect(.176, .476, .030, 4)], [(x, y, -.001) for x, y in I]], 'rubber', out=A(*U), plane=(A(*R), A(*F)), dens=.6); J = grid(o, [[(x, y, -.001) for x, y in I], [(x, y, -.026) for x, y in I]], 'inside', inward=True, dens=.4); cap(o, J[-1], 'inside', A(*U), .35)
    # the loop: a thick band bent into a D, wide enough for two fingers
    pts = [(-.186, -.110), (-.180, -.146), (-.156, -.188), (-.106, -.215), (-.040, -.2235), (.040, -.2235), (.106, -.215), (.156, -.188), (.180, -.146), (.186, -.110)]; pts = np.array(pts); t = np.gradient(pts, axis=0); t /= np.linalg.norm(t, axis=1)[:, None]; nn = np.stack([-t[:, 1], t[:, 0]], 1); w = np.array([.074, .072, .068, .064, .062, .062, .064, .068, .072, .074]); th = .0165
    sec = [(-1, -.55), (-.86, -1), (.86, -1), (1, -.55), (1, .55), (.86, 1), (-.86, 1), (-1, .55)]; grid(o, [[(x * w[i], *(pts[i] + nn[i] * z * th)) for x, z in sec] for i in range(len(pts))], 'strap', dens=1.0, parts=[(0, 8, 1.0)])

@piece(1.0)
def ShellHolder(o):
    """Lies on the gun with its +X side. A plate, screwed on, and a strip of six cups with a shell in each, brass up."""
    prism(o, rounded([(-.368, -.150), (.368, -.150), (.368, .120), (.340, .150), (-.340, .150), (-.368, .120)], .014, 3), lambda a, b, h: A(-h, a, b), [(0, 0), (0, .012), (.004, .016)], 'plate', caps=(True, True), dens=.9, longest=.8)
    xs, p = -.082, .1215; ys = [(i - 2.5) * p for i in range(6)]; O = [(-.012, ys[0] - .058), ]
    for y in ys: O += [(xs - .056 * math.cos(q), y + .056 * math.sin(q)) for q in np.radians((-70, -25, 25, 70))]
    O += [(-.012, ys[-1] + .058)]; O = np.array(O)[::-1]
    for z0, z1 in ((-.118, -.024), (.012, .072)): prism(o, O, fz, soft_edge(z0, z1, .004, seg=1), 'cups', dens=.95, longest=.5)
    T = Twins()
    for y in ys:
        with T:
            turned(o, [(-.212, .034), (-.202, .0455), (.110, .0455)], ['crimp', 'hull'], (xs, y, 0), U, 11, caps=(True, False), dens=1.15); turned(o, [(.108, .0470), (.203, .0470), (.206, .0535), (.217, .0535), (.220, .0505)], 'brass', (xs, y, 0), U, 11, caps=(False, True), dens=1.2)
    for y in (-.2435, .2435, 0): screw(o, (-.0155, y, -.134), L, .0135, 30 + y * 300, 'slot', .0045, .0028, .003, 10); screw(o, (-.0155, y, .106 + .0), L, .0170, 70 + y * 300, 'slot', .0050, .0032, .003, 12)

# ── the stock ────────────────────────────────────────────────────────────────
@piece(.85)
def ButtPad(o):
    """True size .2 x .5, .15 thick, from the stock (y = 0) backward."""
    O = rect(.200, .500, .078, 5); prism(o, O, lambda a, b, h: A(a, -h, b), [(.004, 0), (0, .003), (0, .016), (.004, .019), (.007, .022)], ['padplate'][0], caps=(True, False), dens=.8, longest=.5)
    lv = [(.007, .022), (.001, .028), (.001, .046), (.010, .052), (.010, .058), (.001, .064), (.001, .082), (.010, .088), (.010, .094), (.001, .100), (.001, .124), (.008, .138), (.022, .147), (.040, .150)]; prism(o, O, lambda a, b, h: A(a, -h, b), lv, 'rubber', caps=(False, True), dens=1.0, longest=.5, cap_pid='padback')
@piece(.9)
def CheekRest(o):
    """True size .2 wide, .7 long, .16 high: a cushion laced to the comb; on its left three cartridges in loops."""
    us = np.array([-1, -.97, -.86, -.62, -.25, .25, .62, .86, .97, 1]); vs = np.array([-1, -.985, -.93, -.80, -.56, -.30, 0, .30, .56, .80, .93, .985, 1]); G = []
    def top(u, v): e = (1 - abs(u) ** 3.2) ** .46 * (1 - abs(v) ** 14) ** .5; puff = .008 * abs(math.cos(v * math.pi * 1.5)) ** .6; return .030 + (.112 + puff + .010 * (1 - v * v)) * e
    for v in vs: k = 1 - .10 * abs(v) ** 12; G.append([(.018 + .073 * u * k, .344 * v, top(u, v)) for u in us])
    G = np.array(G); low = lambda P, z, d: np.stack([.018 + (P[..., 0] - .018) * (1 + d), P[..., 1] * (1 + d * .25), np.full(P.shape[:-1], z)], -1)
    G = np.concatenate([low(G[:1], .002, -.06), low(G[:1], .012, .03), G, low(G[-1:], .012, .03), low(G[-1:], .002, -.06)]); G = np.concatenate([low(G[:, :1], .002, -.06), low(G[:, :1], .012, .03), G, low(G[:, -1:], .012, .03), low(G[:, -1:], .002, -.06)], 1)
    grid(o, G, 'cushion', closed=False, out=A(*U), dens=1.05); cap(o, o.add([(x, y, 0) for x, y, z in ((-.052, -.340, 0), (.088, -.340, 0), (.088, .340, 0), (-.052, .340, 0))]), 'under', A(*D), .55)
    # two straps over it with their buckles, an elastic band with three loops
    for y in (-.215, .215):
        P = [(-.0610, .004), (-.0605, .050), (-.0560, .090), (-.0440, .122), (-.018, .148), (.018, .158), (.054, .148), (.080, .122), (.0920, .090), (.0965, .050), (.0970, .004)]; P = [(x, min(z, .1580)) for x, z in P]; grid(o, [[(x, y + s, z - (0 if abs(s) < .021 else .004)) for x, z in P] for s in (-.0225, -.020, .020, .0225)], 'strap', closed=False, out=A(*U), dens=1.0)
        prism(o, rect(.044, .058, .006, 2, (y, .066)), lambda a, b, h: A(.0945 + h, a, b), [(0, 0), (0, .007), (.002, .0095)], 'buckle', [Hole(rect(.024, .034, .004, 2, (y, .066)), .001, .007, 'buckle', 'strap', .8)], 1.1, caps=(False, True))
    prism(o, rounded([(-.140, .014), (.140, .014), (.140, .118), (-.140, .118)], .012, 3), lambda a, b, h: A(-.050 - h, a, b), [(0, 0), (0, .010), (.003, .013)], 'elastic', caps=(False, True), dens=1.0); T, T2 = Twins(), Twins()
    for i in range(3):
        y = (i - 1) * .078
        with T: turned(o, [(.004, .0200), (.013, .0205), (.016, .0175), (.020, .0195), (.092, .0190), (.102, .0152), (.112, .0150)], 'brass', (-.0795, y, 0), U, 8, caps=(True, False), dens=1.2); turned(o, [(.110, .0140), (.130, .0122), (.152, .0030)], 'bullet', (-.0795, y, 0), U, 8, caps=(False, True), dens=1.1)
        with T2: r = .0235; Q = [(-.060, -.034), (-.066, -.027)] + [(-.0795 + r * math.cos(q) * -1, r * math.sin(q)) for q in np.radians((-62, -30, 0, 30, 62))] + [(-.066, .027), (-.060, .034)]; grid(o, [[(x, y + yy, z) for x, yy in Q] for z in (.036, .040, .080, .084)], 'elastic', closed=False, out=A(*L), dens=1.0)

# ── the inside of a gun, as it lies in a drawer ──────────────────────────────
@piece(1.0)
def Trigger(o):
    """A trigger that drops in as one piece, lying on its side: the housing's plate with its pins, the hammer with its spring, a skeleton trigger."""
    H = rounded([(-.235, -.110), (-.100, -.150), (.050, -.150), (.090, -.090), (.225, -.070), (.235, .040), (.140, .110), (-.170, .110), (-.235, .060)], (.02, .03, .03, .04, .02, .02, .04, .03, .02), 2)
    pl = lambda a, b, h: A(b * 0 + a * 0 + b, a, h)      # outline (along y, x)
    HO = [(a * 1.0, b * 1.0) for a, b in H]
    holes = [Hole(rounded([(-.120, -.075), (-.010, -.075), (.010, .030), (-.110, .050)], .02, 3), .004, None, 'housing', dens=.6)]
    for z0, z1, hs in ((.018, .052, [Hole(rounded([(-.060, -.090), (.030, -.090), (.040, .010), (-.040, .030)], .02, 3), .003, None, 'housing', dens=.6)]), (-.052, -.018, ())): prism(o, HO, lambda a, b, h: A(a, b, h), soft_edge(z0, z1, .005, seg=1), 'housing', hs, 1.1, longest=.5)
    prism(o, rounded([(-.225, .040), (.215, .000), (.215, .040), (.130, .100), (-.170, .100), (-.225, .055)], .008, 2), fz, [(0, -.022), (0, .022)], 'housing', caps=(False, False), dens=.6)
    # the trigger: a bow with a flat face
    c = [(-.040, -.080), (-.052, -.150), (-.058, -.205), (-.053, -.248), (-.038, -.288), (-.012, -.320), (.022, -.342)]; ring_ = [(x, y) for x, y in c]; tw = [.030, .026, .022, .0205, .0195, .0175, .012]; t = np.gradient(np.array(c), axis=0); t /= np.linalg.norm(t, axis=1)[:, None]; n = np.stack([-t[:, 1], t[:, 0]], 1); O = np.r_[np.array(c) + n * np.array(tw)[:, None], (np.array(c) - n * np.array(tw)[:, None])[::-1]]
    prism(o, O[::-1], fz, soft_edge(-.026, .026, .006, seg=1), 'shoe', [Hole(circle(.0095, 6) + q, .001, dens=.3) for q in ((-.054, -.196), (-.052, -.240))], 1.3, longest=.4)
    # the hammer stands out in front, its hook polished
    O = rounded([(.075, -.040), (.120, -.055), (.150, .010), (.150, .200), (.185, .262), (.165, .330), (.095, .345), (.080, .300), (.110, .270), (.096, .200), (.070, .050)], (.02, .02, .03, .04, .02, .015, .015, .01, .02, .03, .02), 2); prism(o, O, fz, soft_edge(-.017, .017, .005, seg=1), 'hammer', dens=1.2, longest=.4)
    f = lambda t_, a: A(.100 + .030 * math.cos(a), -.010 + .030 * math.sin(a), -.050 + t_)
    # pins and the two springs
    for x, y, r in ((.105, .000, .022), (-.050, -.050 + .030 - .1 + .02, .0) , (-.150, .040, .018), (-.030, -.105, .018)):
        if r: turned(o, [(-.0595, r - .003), (-.0565, r), (.0565, r), (.0595, r - .003)], 'pin', (x, y, 0), U, 10, dens=1.2)
    sh.coil(o, lambda s, a: A(-.075 + .0200 * math.cos(a), .125 + s, .0200 * math.sin(a)), -.020, .165, 5, .0058, 'spring', per=8, sides=4, dens=.7); turned(o, [(.090, .0125), (.292, .0125), (.296, .017), (.306, .017), (.309, .014)], 'pin', (-.075, 0, 0), F, 10, caps=(False, True))
@piece(1.0)
def Spring(o):
    """A stiff coil spring on its rod, and beside it the weight that goes in front of it."""
    x = -.105; turned(o, [(-.350, .044), (-.346, .050), (-.322, .050), (-.318, .044), (-.314, .024), (.318, .024), (.326, .020), (.350, .010)], ['rod'] * 7, (x, 0, 0), F, 16, dens=1.0)
    def at(s, a): return A(x + .0475 * math.cos(a), s, .0475 * math.sin(a))
    n = 13; per = 8; k = n * per + 1; q = np.linspace(0, 1, k); s = -.306 + .560 * np.interp(q, [0, .055, .945, 1], [0, .022, .978, 1]); sh.tube(o, [at(s[i], q[i] * n * 2 * math.pi) for i in range(k)], np.r_[[.0085] * 6, [.0108] * (k - 12), [.0085] * 6], 'spring', 4, dens=.8, longest=.8, up=(0, 1, 0))
    turned(o, [(-.215, .034), (-.210, .040), (-.120, .040), (-.112, .057), (-.106, .060), (.030, .060), (.036, .054), (.050, .054), (.056, .060), (.196, .060), (.206, .054), (.215, .046)], ['weight'] * 11, (.130, 0, 0), F, 16, dens=1.0)
    turned(o, [(-.290, .038), (-.286, .043), (-.224, .043), (-.216, .040)], 'bumper', (.130, 0, 0), F, 14, caps=(True, False), dens=.9)
@piece(1.0)
def Bolt(o):
    """A light bolt: its carrier cut hollow at the sides, the head with its seven lugs in front, beside it the firing pin, the cam pin and the extractor's little spring."""
    x = -.085; c = (x, 0, 0); k = o.mark(); turned(o, [(-.350, .050), (-.345, .0545), (-.215, .0545), (-.205, .060), (.180, .060), (.186, .056)], 'carrier', c, F, 22, bore=[(.186, .040), (.150, .040)], dens=1.1)
    # cut open at both flanks and above, as a light one is
    ar.cut(o, k, lambda t: box(t, (x - .090, -.180, -.022), (x - .036, -.020, .024), 'cutedge', .004, 'x', r=.018, dens=.8), lambda t: box(t, (x - .090, .020, -.022), (x - .036, .130, .024), 'cutedge', .004, 'x', r=.018, dens=.8), lambda t: box(t, (x - .015, .020, .030), (x + .017, .150, .09), 'cutedge', .003, 'z', r=.014, dens=.8))
    turned(o, [(.150, .034), (.268, .034), (.272, .030), (.284, .030), (.288, .036)], 'head', c, F, 16, caps=(False, False), dens=1.1)
    shell(o, [(.286, .036), (.350, .036), (.350, .028), (.338, .026)], ['head', 'head', 'head'], c, F, 16, close=False, parts=[(0, 1, False, .8), (1, 2, False, 1.0), (2, 3, True, .8)]); J = o.add([(x + .026 * math.cos(t), .338, .026 * math.sin(t)) for t in np.arange(16) * math.pi / 8]); cap(o, J, 'boltface', A(*F), 1.0)
    T = Twins()
    for i in range(8):
        a = math.radians(22.5 + 45 * i)
        if i == 7: continue
        with T: u = A(math.cos(a), 0, math.sin(a)); prism(o, rounded([(.302, -.0105), (.349, -.0085), (.349, .0085), (.302, .0105)], .002, 2), lambda p, q, h, u=u: A(x, 0, 0) + u * h + A(0, p, 0) + np.cross(u, A(0, 1, 0)) * q, [(0, .030), (0, .0540)], 'lug', caps=(False, True), dens=1.0)
    # beside it: firing pin, cam pin
    turned(o, [(-.300, .020), (-.296, .025), (-.276, .025), (-.272, .012), (-.090, .012), (-.084, .021), (-.066, .021), (-.060, .012), (.150, .0110), (.160, .0062), (.226, .0055), (.232, .0025)], 'pin', (.068, 0, -.035), F, 10, dens=1.1)
    turned(o, [(-.050, .0225), (-.046, .025), (.030, .025), (.034, .022)], 'campin', (.158, .070, -.035), F, 14, dens=1.0); box(o, (.128, .100, -.060), (.188, .150, -.010), 'campin', .005, 'y', seg=1)
    sh.coil(o, lambda s, a: A(.158 + .0185 * math.cos(a), s, -.038 + .0185 * math.sin(a)), -.215, -.075, 5, .0050, 'spring', per=8, sides=4, dens=.7)
