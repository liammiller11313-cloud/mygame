"""transit.py: the shape of the case: a pressed steel box with a rolled bead round it, an aluminum rim, steel on its corners,
foam with three beds cut for the fuse, two draw latches undone and hanging, a handle on either side, and a lid that stands
open on two hinges and two stays. x as in the game, y toward whoever stands before it (the game's -Z), z up; in studs;
0, 0, 0 is the point of the floor it stands on. The fuse lies in the middle bed with its middle 0.713 high."""
import math
import numpy as np, shape as sh
from shape import grid, cap, circle, rect, rounded, soft_edge, turned, tube, box, Hole, look_frame, prism, plate, Twins, through, screw
A = lambda *q: np.asarray(q, float)
W, BED, PITCH = .83, .610, .490                                      # half its width, how high the foam stands, from bed to bed
HINGE, OPEN = A(0, -.85, .59), 102                                   # what the lid turns on, and how far it is open
BEDS = rounded([(-.665, -.120), (-.560, -.120), (-.560, -.222), (-.338, -.222), (-.338, -.192), (.338, -.192), (.338, -.222), (.560, -.222), (.560, -.120), (.665, -.120),
                (.665, .120), (.560, .120), (.560, .222), (.338, .222), (.338, .192), (-.338, .192), (-.338, .222), (-.560, .222), (-.560, .120), (-.665, .120)], .022, 2)


def ring_of(size, r, n, levels):
    """Rings round a square with round corners: (how far outside it, how high)."""
    L = rect(size * 2, size * 2, r, n); m = sh.inward_normals(L); return [[(*(p - q * d), z) for p, q in zip(L, m)] for d, z in levels], len(L)
def opened(p):
    """From where a place of the shut lid is to where it stands when the lid is open."""
    d = np.asarray(p, float) - HINGE; c, s = math.cos(math.radians(OPEN)), math.sin(math.radians(OPEN)); return HINGE + A(d[0], d[1] * c - d[2] * s, d[2] * c + d[1] * s)
def turned_round(o, since, deg): sh.moved(o, since, sh.turn_about((0, 0, 0), (0, 0, 1), deg))


def slab(o, c, look, w, h, high, pid, up=(0, 0, 1), b=.007, r=.016, dens=1.0):
    """A small plate on a face, its edge broken."""
    plate(o, rect(w, h, r, 2), look_frame(c, look, up), [(0, -.004), (0, high - b), (b, high)], pid, dens)


def base(o):
    n = 4; G, K = ring_of(W, .11, n, [(-.030, .030), (0, .055), (0, .100), (.014, .112), (.014, .148), (0, .160), (0, .462)])
    # the sides: one strip for each, parted at the middle of the corners
    r = n // 2; G = [np.roll(np.array(g), -r, 0) for g in G]; grid(o, G, 'shell', parts=[(i * n, i * n + n, 1.15 if i in (1,) else .95) for i in range(4)])
    cap(o, o.add(ring_of(W, .11, n, [(-.030, .030)])[0][0]), 'shell', (0, 0, -1), .15)      # its underside, nearly on the floor
    # the rim: a drawn aluminum channel over the edge
    G, K = ring_of(W, .11, n, [(.001, .447), (.020, .452), (.020, .497), (.014, .502), (.014, .508), (.020, .513), (.020, .570), (.010, .580), (-.052, .580), (-.060, .572), (-.060, .470)]); G = [np.roll(np.array(g), -r, 0) for g in G]; grid(o, [G[i] for i in (0, 1, 6, 7, 8, 9, 10)], 'rim', parts=[(i * n, i * n + n, .95) for i in range(4)])
    # the foam and its three beds
    prism(o, rect(1.536, 1.536, .05, 3), through('z'), [(0, .50), (0, BED - .014), (.014, BED)], 'foam', [Hole(BEDS + (0, y), .008, .142, 'pocket', 'floor', dens=.55) for y in (-PITCH, 0, PITCH)], dens=1.0, caps=(False, True), side_dens=.4)
    # steel on the corners: a cup round each, a little proud of the box
    T = Twins(); L = np.r_[[(.560, W + .017)], [(W + .017 - .118 + .118 * math.sin(t), W + .017 - .118 + .118 * math.cos(t)) for t in np.linspace(0, math.pi / 2, 5)], [(W + .017, .560)]]; m = np.array([(0, -1)] + [(-math.sin(t), -math.cos(t)) for t in np.linspace(0, math.pi / 2, 5)] + [(-1, 0)], float)
    for i in range(4):
        k = o.mark()
        with T:
            up = lambda j: .255 - .070 * (j in (0, 6)); put = lambda q, z: [(*(p + w * q), z(j)) for j, (p, w) in enumerate(zip(L, m))]
            grid(o, [put(.045, lambda j: 0), put(.006, lambda j: 0), put(0, lambda j: .010), put(0, lambda j: up(j) - .007), put(.004, up), put(.024, up)], 'guard', closed=False, out=None, dens=.85); a, b = [np.array([np.asarray(put(q, z)[e]) for q, z in ((.022, lambda j: 0), (0, lambda j: .004), (0, lambda j: up(j) - .004), (.022, up))]) for e in (0, 6)]
            cap(o, o.add(a), 'guard', (-1, 0, 0), .3); cap(o, o.add(b), 'guard', (0, -1, 0), .3)
        turned_round(o, k, 90 * i)
    # two draw latches: undone, the lever hangs out and its wire loop with it
    T, U, V = Twins(), Twins(), Twins()
    for x in (-.60, .60):
        with T: slab(o, (x, W, .362), (0, 1, 0), .170, .145, .022, 'latch'); turned(o, [(-.088, .017), (.088, .017)], 'pinned', (x, W + .034, .400), (1, 0, 0), 8, dens=.6)
        k = o.mark()
        with U: prism(o, rounded([(-.066, .012), (-.066, -.150), (-.034, -.205), (.034, -.205), (.066, -.150), (.066, .012)], (0, .03, .03, .03, .03, 0), 2), look_frame((x, W + .046, .400), (0, 1, 0)), [(0, -.004), (0, .010), (.006, .016)], 'lever', [Hole(sh.stadium((0, -.075), (0, -.130), .018, 4), 0, dens=.4)], dens=1.0)
        sh.moved(o, k, sh.turn_about((x, W + .036, .400), (1, 0, 0), -24 if x > 0 else -15))
        with V: q = .30 if x > 0 else .22; tube(o, [(x - .050, W + .050, .405), (x - .050, W + .050 + q * .10, .470 - .02), (x - .050, W + .050 + q * .42, .470), (x - .030, W + .050 + q * .56, .472), (x + .030, W + .050 + q * .56, .472), (x + .050, W + .050 + q * .42, .470), (x + .050, W + .050 + q * .10, .470 - .02), (x + .050, W + .050, .405)], .0095, 'wire', 5, dens=.8, caps=(False, False))
        slab(o, (x, W + .018, .540), (0, 1, 0), .120, .046, .024, 'latch')
    # a handle on either side: two eyes, a bail, a sleeve
    T, U, V, X = Twins(), Twins(), Twins(), Twins()
    for s in (1, -1):
        k = o.mark(); hang = lambda r, y, c=math.cos(math.radians(38)), t=math.sin(math.radians(38)): (W + .036 + r * c, y, .400 - r * t)
        with T:
            for y in (-.255, .255): slab(o, (W, y, .400), (1, 0, 0), .110, .110, .024, 'latch', dens=.8); turned(o, [(-.036, .026), (.036, .026)], 'pinned', (W + .034, y, .400), (0, 1, 0), 8, dens=.6)
        with U: tube(o, [hang(0, -.200), hang(0, -.255), hang(.030, -.285), hang(.150, -.285), hang(.186, -.262), hang(.190, -.225), hang(.190, .225), hang(.186, .262), hang(.150, .285), hang(.030, .285), hang(0, .255), hang(0, .200)], .0175, 'wire', 6, dens=.7, longest=2)
        with V: turned(o, [(-.195, .030), (-.187, .046), (.187, .046), (.195, .030)], 'grip', hang(.190, 0), (0, 1, 0), 10, dens=1.0)
        if s < 0: turned_round(o, k, 180)
    # the hinges behind: a leaf on the case, a leaf on the lid, the pin between
    T, U = Twins(), Twins()
    for x in (-.5, .5):
        with T: turned(o, [(-.150, .029), (.150, .029)], 'knuckle', (x, -.876, .585), (1, 0, 0), 8, dens=.8)
        with U: slab(o, (x, -W - .016, .515), (0, -1, 0), .300, .110, .014, 'latch', b=.004, r=.012, dens=.7)
    # the stays: a flat bar on either side, from the rim to the lid
    T = Twins()
    for s in (1, -1):
        a, b = A(s * .795, -.300, .555), opened((s * .795, -.420, .635)); d = b - a; f = look_frame((a + b) / 2, (s, 0, 0), d); l = np.linalg.norm(d) / 2
        with T: prism(o, sh.stadium((0, -l), (0, l), .024, 4), f, [(0, -.006), (0, .006)], 'stay', dens=.7)
        for q in (a, b): sh.pin(o, q + A(s * .006, 0, 0), (s, 0, 0), .017, .008, seg=7, dens=.6, pid='pinned')


def lid(o):
    k = o.mark(); n = 4; r = 2
    # the lid shut, on its hinge: a shallow pressed pan with a flat field in its top
    levels = [(.004, .592), (.018, .592), (.020, .598), (.020, .634), (.008, .642), (0, .650), (0, .770), (-.008, .784), (-.024, .790), (-.110, .790), (-.124, .778)]
    G, K = ring_of(W, .11, n, levels); G = [np.roll(np.array(g), -r, 0) for g in G]; side = [G[i] for i in (0, 1, 3, 4, 6, 7, 8)]; I = grid(o, side[:4], 'lidrim', parts=[(i * n, i * n + n, .85) for i in range(4)]); grid(o, side[3:], 'lidside', parts=[(i * n, i * n + n, .85) for i in range(4)])
    # its top in one piece of the picture: it is written on
    L = rect(W * 2, W * 2, .11, n); m = sh.inward_normals(L); plate(o, L + m * .024, lambda a, b, h: A(a, b, h), [(0, .790), (.086, .790), (.100, .778)], 'top', 1.05)
    # its inside: the lip, a wall, foam that is pressed like a tray of eggs
    lip = [(.004, .592), (-.050, .592), (-.056, .598), (-.056, .660)]; G, K = ring_of(W, .11, n, lip); G = [np.roll(np.array(g), -r, 0) for g in G]; grid(o, G, 'lidlip', parts=[(i * n, i * n + n, .7) for i in range(4)], out=(0, 0, -1), plane=None)
    F = rect(1.560, 1.560, .06, 3); cap(o, o.add([(a, b, .640) for a, b in F]), 'eggs', (0, 0, -1), 1.0)
    # the card: what is in it, held by two strips of tape; bent a little with the damp
    bend = lambda a, b: .628 - .022 * abs(a / .45) ** 3 * (b < 0) - .010 * (b / .28) ** 2; xs, ys = np.linspace(-.45, .45, 7), np.linspace(-.28, .28, 3)
    G = [[(x, y - .02, bend(x, y)) for x in xs] for y in ys]; grid(o, G, 'card', closed=False, out=(0, 0, -1), dens=1.5, plane=(A(1, 0, 0), A(0, 1, 0)))
    sh.moved(o, k, opened)
