"""fuse.py: the shape of the main fuse: a glass tube between two pressed caps, a blade with a bolt hole at either end, a paper
label round it, and in it a wound element between two brass posts. It lies along x. In studs; 0, 0, 0 is its middle, 0.24
over the floor it lies on: nothing is farther from its axis than that. The clips of the box hold it by its caps, 0.47 from
the middle, and the slot of its case is cut for this outline."""
import math
import numpy as np, shape as sh
from shape import grid, cap, circle, rounded, soft_edge, turned, tube, Hole, look_frame, prism, Twins
A = lambda *q: np.asarray(q, float)
SEG, GLASS, LABEL = 22, .200, (-.300, -.060)
CAP = [(.346, .204), (.350, .233), (.357, .240), (.390, .240), (.401, .223), (.530, .223), (.546, .206), (.546, .152), (.537, .143)]
BLADE = rounded([(.50, -.100), (.640, -.100), (.640, .100), (.50, .100)], (0, .030, .030, 0), 3)


def ends(o, s):
    X = A(s, 0, 0); turned(o, CAP, 'cap', (0, 0, 0), X, SEG, caps=(False, True), dens=1.0, split=1)
    # what one sees of a cap through the glass, and the post the element hangs on
    f = look_frame(X * .352, -X); cap(o, o.add([f(a, b, 0) for a, b in circle(.206, SEG)]), 'washer', -X, .5)
    turned(o, [(.0, .062), (.022, .062), (.030, .040), (.070, .034), (.086, .020)], 'post', X * .354, -X, 8, caps=(False, True), dens=.6)
    # the foot of the blade, and the blade
    prism(o, sh.rect(.250, .092, .020, 3), look_frame(X * .537, X), [(0, -.004), (0, .013), (.005, .019)], 'foot', caps=(False, True), dens=.9)
    prism(o, BLADE, lambda a, b, h: A(s * a, b, h), soft_edge(-.025, .025, .006, seg=1), 'blade', [Hole(circle(.030, 10) + (.597, 0), .004, dens=.5)], dens=1.0)


def metal(o):
    ends(o, 1); ends(o, -1); ring = lambda x, r: [(x, r * math.cos(a), r * math.sin(a)) for a in np.arange(SEG) * 2 * math.pi / SEG]; a, b = LABEL
    grid(o, [ring(a - .002, GLASS - .002), ring(a, GLASS + .0045), ring(b, GLASS + .0045), ring(b + .002, GLASS - .002)], 'label', dens=1.25)
    grid(o, [ring(a, GLASS - .0035), ring(b, GLASS - .0035)], 'inside', inward=True, dens=.25)


def glass(o): grid(o, [[(x, GLASS * math.cos(a), GLASS * math.sin(a)) for a in np.arange(SEG) * 2 * math.pi / SEG] for x in (-.352, .352)], 'glass', dens=.2)


def wire(o):
    """The element: wound, a little uneven, its ends straight into the posts."""
    n, turns = 73, 9; t = np.linspace(0, 1, n); a = t * turns * 2 * math.pi; r = .056 * np.minimum(1, np.minimum(t, 1 - t) * 14 + .1); x = -.262 + .524 * (t + .006 * np.sin(t * 19))
    tube(o, np.stack([x, r * np.cos(a), r * np.sin(a) - .006 * np.sin(math.pi * t)], 1), .0150, 'glow', 3, dens=.15, longest=9)
    tube(o, [(-.275, 0, 0), (.275, 0, -.0)], .0125, 'glow', 4, dens=.15, longest=9)
