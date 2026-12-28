"""key.py: the shape of the key: an old brass one with a round bow and a hole of three leaves, two collars, a hollow tip and
a notched bit, on a steel ring with a tag. It lies flat along x, its bow on -x, its bit toward y (the game's -Z). In studs;
0, 0, 0 is where the game's key has its middle, 0.09 over the floor it lies on: nothing reaches lower than that."""
import math
import numpy as np, shape as sh, letters
from shape import grid, cap, circle, rounded, soft_edge, through, prism, turned, tube, Hole, look_frame, rect
A = lambda *q: np.asarray(q, float)
BOW, ROUND, THICK, LEAF = A(-.42, 0, 0), .260, .034, (.084, .069)   # the bow's middle, how large, half its thickness; the leaves: how far out, how large
way = lambda deg: A(math.cos(math.radians(deg)), math.sin(math.radians(deg)), 0)
# The ring goes through the leaf that looks away from the bit, and through the tag's hole on its far side.
TO, TILT, RING, WIRE = way(197), math.radians(25), .132, .0165
NEAR = BOW + A(-.133, -.012, 0); MIDDLE = NEAR + TO * RING; FAR = NEAR + TO * RING * 2
# The tag: its long side as the game's, its far end hanging down a little.
ALONG, LONG, WIDE, HALF, HOLE, DROP = way(212), .440, .280, .018, .034, math.radians(8)
T_A = ALONG * math.cos(DROP) - A(0, 0, math.sin(DROP)); T_B = np.cross(A(0, 0, 1), ALONG); T_N = np.cross(T_A, T_B)
START = -.058                                                       # the tag's near end, seen from the middle of its hole
tag = lambda a, b, h: FAR + T_A * a + T_B * b + T_N * h             # a: from the hole along it, b: across, h: off its middle
under = lambda a, b, h: tag(a, -b, -h)                              # the same, standing on its other face
TAG = rounded([(START, -.075), (START + .062, -WIDE / 2), (START + LONG, -WIDE / 2), (START + LONG, WIDE / 2), (START + .062, WIDE / 2), (START, .075)], (.020, .020, .026, .026, .020, .020), 3)
WORD, HIGH, WORD_AT, STRIPE_AT = 'J-BOX', .078, (.210, .022), (.206, -.074)


def leaves():
    def f(x, y):
        d = np.hypot(x, y) - .030
        for a in (180, 60, -60): c = way(a) * LEAF[0]; d = sh.smin(d, np.hypot(x - c[0], y - c[1]) - LEAF[1], .012)
        return d
    a = np.radians(np.arange(30) * 360 / 30); r = sh.trace(f, a, .30, 2400); return np.stack([r * np.cos(a), r * np.sin(a)], 1)


TREFOIL = leaves()
BIT = [(.352, .020), (.352, .098), (.394, .098), (.394, .126), (.352, .126), (.352, .262), (.424, .262), (.424, .186), (.450, .186), (.450, .262), (.512, .262), (.512, .205), (.538, .205), (.538, .232), (.628, .232), (.628, .150), (.586, .150), (.586, .120), (.628, .120), (.628, .020)]


def key(o):
    prism(o, circle(ROUND, 34), lambda a, b, h: BOW + A(a, b, h), soft_edge(-THICK, THICK, .017), 'bow', [Hole(TREFOIL, .007, pid='leaf', dens=.7)], side='rim', side_dens=.8, dens=1.0)
    turned(o, [(-.212, .030), (-.168, .050), (-.162, .076), (-.152, .085), (-.112, .085), (-.102, .076), (-.096, .055), (-.062, .052), (-.056, .066), (-.047, .071), (-.028, .071), (-.019, .062), (-.013, .049), (.010, .0465), (.622, .0465), (.640, .038)], 'shaft', (0, 0, 0), (1, 0, 0), 16, bore=[(.640, .026), (.560, .024)], caps=(False, True), dens=.95, mouth_pid='tip')
    prism(o, np.array(BIT), through('z'), soft_edge(-.036, .036, .007, seg=1), 'bit', dens=1.0, side='bitside', side_dens=.8)


def ring(o):
    v = np.cross(A(0, 0, 1), TO) * math.cos(TILT) + A(0, 0, math.sin(TILT)); a = np.arange(24) * 2 * math.pi / 24
    tube(o, [MIDDLE + RING * (TO * math.cos(t) + v * math.sin(t)) for t in a], WIRE, 'ring', 6, closed=True, dens=.75, up=np.cross(TO, v))


def plate(o):
    """What glows: a plain plate with a hole. What is printed on it is a piece of its own (print_), which does not."""
    prism(o, TAG, tag, [(0, -HALF), (0, HALF)], 'glow', [Hole(circle(HOLE - .004, 10), 0, dens=.2)], dens=.12)


def print_(o):
    # the bound edge
    m = sh.inward_normals(TAG); K = len(TAG); e = HALF
    G = [[tag(a, b, h) for a, b in TAG + m * q] for q, h in ((.020, e - .003), (.016, e + .0065), (-.004, e + .004), (-.004, -e - .004), (.016, -e - .0065), (.020, -e + .003))]; grid(o, G, 'edge', parts=[(0, K // 2, .8), (K // 2, K, .8)])
    for f in (tag, under):
        look = f(0, 0, 1) - f(0, 0, 0); k = lambda a: 1
        grid(o, [[f(a, b, h) for a, b in circle(r, 10)] for r, h in ((.052, e - .003), (.048, e + .007), (.034, e + .007), (.030, -.002))], 'eyelet', out=look, dens=.8, plane=(f(1, 0, 0) - f(0, 0, 0), f(0, 1, 0) - f(0, 0, 0)))
        # both faces are read from the hole outward, the upper one from the bit's side of the key
        put = lambda P: np.asarray(P, float) + WORD_AT
        for c, L, H in letters.line(WORD, HIGH, 1.9):
            prism(o, put(L), f, [(0, e - .004), (0, e + .0062)], 'letter', [Hole(put(h), 0, dens=.4) for h in H], dens=.8, caps=(False, True), side_dens=.4)
        prism(o, rect(.300, .034, 0, 1, STRIPE_AT), f, [(0, e - .004), (.002, e + .0045)], 'stripe', dens=.8, caps=(False, True))
