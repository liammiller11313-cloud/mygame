"""box.py: the shape of the junction box: a folded steel cabinet 2 x 2.4 x 0.9 with its middle at 0, 0, 0; a frame round
what the game puts in its front (the plate with the screen and the face), a rain hood, the cage of the lamp, louvers in both
sides; a door folded back; a conduit into the wall, or a stand on the ground. x as in the game, y toward the reader (the
game's -Z), z up; in studs. Nothing reaches farther than the rows of TowerPuzzleModels (CABINET, DOOR, FITTINGS, stand)."""
import math
import numpy as np, shape as sh
from shape import grid, cap, circle, rect, rounded, soft_edge, turned, tube, Hole, look_frame, prism, plate, Twins, through, screw
A = lambda *q: np.asarray(q, float)
LAMP = A(.6, 0, 0); FLOOR = -3.55                                    # where the lamp stands; the ground under a box on its stand
OUTLINE = [(-.38, 1.176), (-.38, 1.352), (-.368, 1.362), (.775, 1.252), (.800, 1.244), (.812, 1.230), (.812, 1.168), (.800, 1.160), (.785, 1.166), (.778, 1.184), (.640, 1.184)]


def slab(o, c, look, w, h, high, pid, up=(0, 0, 1), b=.007, r=.016, dens=1.0, n=2):
    """A plate on a face, its edge broken."""
    plate(o, rect(w, h, r, n), look_frame(c, look, up), [(0, -.004), (0, high - b), (b, high)], pid, dens)
def nut(o, c, look, r, high, pid='bolt', dens=.8):
    """A hexagon nut with the end of its bolt in it."""
    f = look_frame(c, look); prism(o, circle(r, 6, .3), f, [(0, -.003), (0, high - .004), (.007, high)], pid, caps=(False, True), dens=dens); plate(o, circle(r * .48, 6), f, [(0, high - .003), (.004, high + r * .30)], pid, dens)


def cabinet(o):
    # the sheet: two sides and a back, folded from one piece, open where the frame sits
    P = np.r_[[(.925, .43)], [(.94, .41)], [(.94 - .05 + .05 * math.cos(t), -.44 + .05 - .05 * math.sin(t)) for t in np.linspace(0, math.pi / 2, 4)]]; P = np.r_[P, P[::-1] * (-1, 1)]; K = len(P)
    G = [[(x - math.copysign(q, x) * (abs(x) > .5), y + q * (y < -.3), z) for x, y in P] for q, z in ((.020, -1.185), (0, -1.165), (0, 1.165), (.020, 1.185))]; I = grid(o, G, 'sheet_', closed=False, parts=[(0, K // 2 - 2, 1.0), (K // 2 - 2, K // 2 + 1, .55), (K // 2 + 1, K - 1, 1.0)]); cap(o, I[0], 'sheet_', (0, 0, -1), .45); cap(o, I[-1], 'sheet_', (0, 0, 1), .25)
    # the frame, with the opening for the plate and the shallow field of the lower cover
    prism(o, rect(2.0, 2.4, .030, 3), through('y'), [(0, .40), (0, .616), (.012, .630)], 'frame', [Hole(rounded([(-.893, -.452), (.893, -.452), (.893, 1.146), (-.893, 1.146)], .022, 2), .008, dens=.5), Hole(rect(1.80, .40, .022, 2, (0, -.880)), .008, .052, dens=.5)], dens=1.05, side='frameside', side_dens=.7, caps=(False, True))
    grid(o, [[(a, .400, b) for a, b in rect(2.0 - q, 2.4 - q, .030, 3)] for q in (0, .170)], 'frameside', out=(0, -1, 0), dens=.4)      # its back, seen from behind the box
    plate(o, rect(1.768, .372, .020, 2, (0, -.880)), lambda a, b, h: A(a, h, b), [(0, .575), (0, .584), (.007, .590)], 'cover', 1.05)
    # the bezel of the screen
    prism(o, rect(1.776, .632, .035, 3, (0, .829)), through('y'), [(0, .540), (0, .584), (.010, .595)], 'bezel', [Hole(rect(1.632, .556, .022, 2, (0, .814)), .012, dens=.8)], dens=.9, caps=(False, True))
    T = Twins()
    for x in (-.947, .947):
        for z in (1.02, -.36, -1.135):
            with T: screw(o, (x, .630, z), (0, 1, 0), .036, 25, h=.014, slot=.0065, deep=.011, seg=10, pid='screw')
    # the hood: a folded roof with a lip that drips, and two cheeks
    prism(o, np.array(OUTLINE), through('x'), [(.006, -1.060), (0, -1.052), (0, 1.052), (.006, 1.060)], 'hood', dens=.9, longest=.6, cap_pid='hoodend')
    k = o.mark(); prism(o, rounded([(.44, 1.180), (.792, 1.180), (.792, 1.110), (.700, 1.010), (.640, .880), (.612, .720), (.44, .720)], (0, 0, .02, .12, .16, .02, 0), 3), through('x'), [(0, 1.002), (0, 1.034), (.006, 1.040)], 'cheek', dens=.8, caps=(True, True)); sh.mirror(o, k, share=True)
    # the lamp's foot and its cage
    turned(o, [(1.225, .318), (1.375, .318), (1.392, .304), (1.392, .262), (1.440, .252), (1.440, .150)], 'foot', LAMP, (0, 0, 1), 20, caps=(False, False), dens=.8)
    side = [(.276, 1.385), (.276, 1.600), (.258, 1.690), (.205, 1.765), (.120, 1.812), (0, 1.828)]; arch = side + [(-r, z) for r, z in side[-2::-1]]
    for i, a in enumerate((45, 135)): c, s = math.cos(math.radians(a)), math.sin(math.radians(a)); tube(o, [LAMP + (r * c, r * s, z + .012 * i * (abs(r) < .2)) for r, z in arch], .0185, 'cage', 5, dens=.7, caps=(False, False))
    tube(o, [LAMP + (.286 * math.cos(t), .286 * math.sin(t), 1.590) for t in np.arange(14) * 2 * math.pi / 14], .0165, 'cage', 4, closed=True, dens=.7)
    T = Twins()
    for a in (45, 135, 225, 315):
        with T: c, s = math.cos(math.radians(a)), math.sin(math.radians(a)); plate(o, circle(.040, 6), look_frame(LAMP + (.284 * c, .284 * s, 1.392), (0, 0, 1)), [(0, -.003), (.004, .016)], 'bolt', .7)
    # louvers down both sides: each a slit with its lip pressed out
    T = Twins(); k = o.mark(); f = look_frame((.94, -.06, .30), (1, 0, 0)); plate(o, rect(.600, .800, .025, 2), f, [(0, -.003), (0, .008), (.004, .011)], 'vent', 1.0)
    for i in range(5):
        z = .285 - i * .1425; q = [f(a, b, h) for a, b, h in ((-.235, z + .050, .010), (.235, z + .050, .010), (.225, z - .040, .052), (-.225, z - .040, .052), (.225, z - .052, .050), (-.225, z - .052, .050), (.235, z - .046, .010), (-.235, z - .046, .010))]
        with T:
            v = o.add(q)
            for ix, look in (((0, 1, 2, 3), (1, 0, .4)), ((3, 2, 4, 5), (1, 0, 0)), ((0, 3, 5, 7), f(-1, 0, 0) - f(0, 0, 0)), ((1, 2, 4, 6), f(1, 0, 0) - f(0, 0, 0))): cap(o, [v[j] for j in ix], 'louver', look, .9)
            cap(o, [v[j] for j in (5, 4, 6, 7)], 'slit', (0, 0, -1), .3)
    sh.mirror(o, k, share=True)


def signs(o):
    for x, pid in ((.45, 'number'), (-.45, 'danger')): slab(o, (x, .590, -.870), (0, 1, 0), .840, .320, .017, pid, b=.004, r=.030, dens=1.5, n=3)


TURN = math.radians(12)
def hung(s):
    """From the door's own place (x out along it from the pin, y toward its inside) to where it stands, folded back; s = 1 on +x, -1 on the other side."""
    c, n = math.cos(TURN), math.sin(TURN); return lambda p: A(s * (1.05 + p[0] * c - p[1] * n), .60 + p[0] * n + p[1] * c, p[2])


def doors(right, left):
    o = right; k = o.mark(); at = lambda a, b, h: A(1.01 + a, h, b)
    prism(o, rect(1.94, 2.34, .035, 3), at, [(.014, -.060), (0, -.046), (0, .064), (.010, .076)], 'door', [Hole(rect(1.700, 2.090, .040, 2), .006, .031, 'doorwall', 'lining', dens=.78)], dens=.62, side_dens=.6)
    # what shuts it: a rod with a guide at either end, moved by the cam in the middle
    tube(o, [(1.775, .070, -1.02), (1.775, .070, 1.02)], .017, 'rod', 6, dens=.6, longest=1.2); T = Twins()
    for z in (-.86, .86):
        with T: slab(o, (1.775, .045, z), (0, 1, 0), .120, .085, .052, 'latch', dens=.8)
    slab(o, (1.745, .045, -.10), (0, 1, 0), .170, .230, .030, 'latch', dens=.8); nut(o, (1.735, .075, -.10), (0, 1, 0), .036, .016)
    # the handle outside
    turned(o, [(0, .072), (.022, .072), (.030, .060), (.040, .044), (.062, .040)], 'latch', (1.745, -.058, -.10), (0, -1, 0), 10, caps=(False, False), dens=.6); prism(o, rounded([(-.036, .040), (-.030, -.290), (.030, -.290), (.036, .040)], .025, 3), look_frame((1.745, -.100, -.10), (0, -1, 0)), [(0, 0), (0, .022), (.009, .034)], 'latch', dens=.7)
    # the hinges
    T, U = Twins(), Twins()
    for z in (.5, -.85):
        with T: turned(o, [(-.180, .044), (-.176, .054), (.176, .054), (.180, .044)], 'knuckle', (0, 0, z), (0, 0, 1), 10, dens=.7)
        with U: slab(o, (.115, .074, z), (0, 1, 0), .170, .280, .012, 'latch', b=.004, r=.020, dens=.7)
    n = (0, 0); left.v, left.f, left.uv, left.isl, left.pid = [list(q) for q in (o.v, o.f, o.uv, o.isl, o.pid)]; sh.moved(o, k, hung(1)); sh.moved(left, n, hung(1)); mirrored(left)


def mirrored(o):
    """All of a piece as a mirror shows it, with the same places in the picture."""
    o.v = [(-x, y, z) for x, y, z in o.v]; o.f = [f[::-1] for f in o.f]; o.uv = [u[::-1] for u in o.uv]


def papers(right, left):
    """What can be read on the door is not mirrored with it: the same piece, moved to the other side."""
    T = [Twins() for _ in range(6)]
    for o, s in ((right, 1), (left, -1)):
        k = o.mark()
        with T[0]: slab(o, (-.02, .045, .500), (0, 1, 0), 1.200, .860, .018, 'diagram', b=.005, r=.030, dens=1.25)
        with T[1]: prism(o, rect(1.160, .620, .030, 2, (0, -.52)), lambda a, b, h: A(a, h, b), [(0, .040), (0, .148), (.012, .160)], 'pocket', dens=1.0, side_dens=.5, caps=(False, True))
        for t, (turn, y, x, up, pid) in zip(T[2:4], ((-5, .118, .03, -.105, 'sheets'), (3.5, .082, -.07, -.060, 'sheets2'))):
            m = o.mark()
            with t: grid(o, [[(x + a, y - .012 * (a / .47) ** 2, up + b) for a in (-.47, 0, .47)] for b in (-.16, .15)], pid, closed=False, out=(0, 1, 0), dens=.9)
            sh.moved(o, m, sh.turn_about((x, y, up), (0, 1, 0), turn))
        with T[4]: slab(o, (-.03, -.058, .350), (0, -1, 0), 1.100, .700, .017, 'sign', b=.004, r=.035, dens=.8)
        c, n = math.cos(TURN), math.sin(TURN) * s; mid = A(s * (1.05 + 1.01 * c), .60 + 1.01 * math.sin(TURN), 0); sh.moved(o, k, lambda p: mid + A(p[0] * c - p[1] * n, p[0] * n + p[1] * c, p[2]))


def pipes(left, right):
    """Out of the cabinet's side, round an elbow and into the wall behind it, and the two lugs the cabinet hangs by."""
    o = left; z = -.63
    prism(o, circle(.158, 6, .26), look_frame((-.935, -.02, z), (-1, 0, 0)), [(0, -.01), (0, .062), (.012, .070)], 'nut', caps=(False, True), dens=.8); turned(o, [(.066, .134), (.108, .134), (.122, .118), (.122, .092)], 'nut', (-.935, -.02, z), (-1, 0, 0), 12, caps=(False, False), dens=.7)
    bend = [(-1.300 + .125 - .125 * math.sin(t), -.02 - .125 + .125 * math.cos(t), z) for t in np.linspace(0, math.pi / 2, 5)]; tube(o, [(-.99, -.02, z), *bend, (-1.300, -.460, z)], .098, 'pipe', 12, dens=.8, longest=2, caps=(False, False))
    for c, d in (((-1.128, -.02, z), (-1, 0, 0)), ((-1.300, -.205, z), (0, -1, 0))): turned(o, [(-.004, .092), (.002, .112), (.040, .112), (.046, .092)], 'nut', c, d, 12, caps=(False, False), dens=.6)
    turned(o, [(0, .176), (.030, .176), (.040, .166), (.040, .120), (.062, .112), (.062, .092)], 'flange', (-1.300, -.475, z), (0, 1, 0), 14, caps=(False, False), dens=.7); T, U = Twins(), Twins()
    for zz in (.90, -.95):
        with T: slab(o, (-1.020, -.475, zz), (0, 1, 0), .180, .260, .046, 'lug', r=.035, dens=.8)
        with U: nut(o, (-1.045, -.429, zz), (0, 1, 0), .050, .026)
    right.v, right.f, right.uv, right.isl, right.pid = [list(q) for q in (o.v, o.f, o.uv, o.isl, o.pid)]; mirrored(right)


def stand(o):
    """Two posts of slotted channel up its back on bolted feet, two straps and a brace, and its two cables down into the ground: all of it 0.3 deeper than the floor, so that nothing hangs over a slope."""
    low = FLOOR - .30; T, U, V, W, X = [Twins() for _ in range(5)]; run = lambda a, b, n: [tuple(A(*a) + (A(*b) - A(*a)) * i / n) for i in range(n + 1)]
    for x in (-.64, .64):
        with T: tube(o, run((x, -.520, .700), (x, -.520, low), 4), .080 * math.sqrt(2), 'post', 4, dens=.62, flat=.88, longest=1.2, caps=(True, False), up=(0, 1, 0))
        with U: slab(o, (x, -.42, FLOOR), (0, 0, 1), .560, .620, .080, 'footplate', (0, 1, 0), b=.010, r=.040, dens=.6)
        with V: nut(o, (x, -.200, FLOOR + .078), (0, 0, 1), .062, .042)
        with W: nut(o, (x, -.665, FLOOR + .078), (0, 0, 1), .050, .034)
        for s in (-1, 1):
            with X: prism(o, np.array([(s * .070, .30), (s * .235, .085), (s * .235, .07), (s * .070, .07)][::s]), lambda a, b, h, x=x: A(x + a, -.52 + h, FLOOR + b), [(0, -.012), (0, .012)], 'footplate', dens=.5)
    for z, y, h in ((.45, -.452, .060), (FLOOR + .75, -.448, .060)): slab(o, (0, y - .02, z), (0, 1, 0), 1.452 if z < 0 else 1.180, .120, h, 'strap', r=.020, dens=.6); slab(o, (0, y - .02, z), (0, -1, 0), 1.452 if z < 0 else 1.180, .120, .010, 'strap', r=.020, dens=.4)
    a, b = A(-.560, -.520, FLOOR + .86), A(.560, -.520, FLOOR + 2.24); tube(o, run(a, b, 2), .050, 'strap', 4, dens=.5, flat=.6, longest=1.2, caps=(False, False), up=(0, 1, 0))
    prism(o, circle(.190, 6, .3), look_frame((.24, -.02, -1.180), (0, 0, -1)), [(0, -.01), (0, .112), (.014, .124)], 'nut', caps=(False, True), dens=.7); prism(o, circle(.105, 6, .1), look_frame((-.20, -.02, -1.180), (0, 0, -1)), [(0, -.01), (0, .080), (.010, .090)], 'nut', caps=(False, True), dens=.7)
    tube(o, run((.24, -.02, -1.25), (.24, -.02, low), 3), .115, 'pipe', 12, dens=.6, longest=1.0, caps=(False, False)); tube(o, run((-.20, -.02, -1.22), (-.20, -.02, low), 3), .062, 'cable', 8, dens=.5, longest=1.0, caps=(False, False))
    turned(o, [(-.004, .108), (.004, .130), (.060, .130), (.068, .108)], 'nut', (.24, -.02, -2.40), (0, 0, 1), 12, caps=(False, False), dens=.5)
