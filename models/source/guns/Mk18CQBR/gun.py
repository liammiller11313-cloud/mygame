"""gun.py: the shape of the Mk18CQBR, the short one with folding sights and the long rail guard. A prop for a video game: the outside only, and what a moved piece lets one see.

Studs, 5.9 to a meter. Muzzle +Y, top +Z, right side +X, (0, 0, 0) = the middle of the closed hand. What it shares with its sisters is in families/ar15.py; here are its measures, all of them read off the owner's picture (families/over.py).
Body (with the trigger) · Barrel · Muzzle · Stock · Grip · Guard · SightRear · SightFront · Mag · Bolt · Charge."""
import sys, os, math
HERE = os.path.dirname(os.path.abspath(__file__)); OUT = HERE if os.path.basename(HERE) == 'final' else os.path.join(HERE, 'final')
for _n in ('kit', 'families'):
    _p = next(p for p in (os.path.join(HERE, *['..'] * n, _n) for n in (2, 3)) if os.path.isdir(p)); _p in sys.path or sys.path.insert(0, _p)
import numpy as np, shape as sh, ar15 as ar
from ar15 import UP, DOWN, BACK, FRONT, RIGHT, LEFT
NAME, KLASS = 'Mk18CQBR', 'Rifle'
m = ar.measures(R=-.030, F=1.146, HUMP=.140, RAIL=.172, RING=.117, SPLIT=-.100, W0=.634, W1=1.086, WZ=.130, GT=.272, GB=.102, G0=.345, PINS=(.145, 1.108), PINZ=-.140, SEL=(.255, -.200), CATCH=(.735, -.225), TAKE=(.590, -.230),
                PORT=(.640, 1.010, -.050, .044), LIPS=.004, MAG=(.856, .365, .158, 1.024, -1.0, 16.7), TAIL=.185, TUBE=.084)
G0, G1 = 1.150, 2.605                                    # the guard's ends
AIM, MUZ, SEAT = .955, 2.945, 2.645                      # the line of aim, the muzzle, where the flash hider begins
YR, YF, TOP = .335, 2.393, .974                          # the ring, the post, the tips of the ears
S0, S1 = -.290, -1.540                                   # the stock's ends
WINDOW = (.455, .880, -.058)                             # the magazine's window: from, to, how far behind the middle

def slant(o, since):
    """The well's mouth runs up toward the front, as on the original."""
    def f(p): w = float(np.clip((m.WZ + .075 - p[2]) / .040, 0, 1)) * (p[1] > m.W0 - .020); return p + (0, 0, w * .135 * (p[1] - (m.W0 + m.W1) / 2))
    sh.moved(o, since, f)
def body():
    b = sh.Obj('Body'); ar.upper(b, m, pitch=.0625); ar.smooth_upper(m); k = b.mark(); ar.lower(b, m, bar=False); slant(b, k); ar.selector(b, m, 180); ar.tube(b, m, -1.20, 1, lug=.022); ar.trigger_c(b, m)
    ar.guard_frame(b, sh.rounded([(.371, .104), (.604, .104), (.604, m.GT - .003), (.371, m.GT - .003)], (.046, .058, .046, .040), 3), sh.rounded([(.272, .072), (.610, .072), (m.W0 + .006, .100), (m.W0 + .006, m.GT + .022), (.300, m.GT + .022)], (0, .034, 0, 0, 0), 2)); return b
def slit(y, p):
    """One of the guard's openings: a slanted slit between two ribs that lean, as on the original."""
    a, w = .285 * p, .0245; return np.array([(-w, y - a - .016), (w, y - a + .016), (w, y + a + .016), (-w, y + a - .016)])
def grip(o):
    """The straight grip and its tang in one skin: behind, it swells and lies round the receiver's lower corner, as on the original."""
    W = m.LW + .0075; T = [((-.018, .394), (.050, .390), W - .012, .024, .020), ((-.050, .374), (.092, .356), W, .050, .030), ((-.040, .330), (.142, .302), W, .070, .040), ((-.017, .296), (.146, .273), W - .001, .072, .040), ((-.001, .246), (.330, .278), .0765, .066, .052)]
    R = [((a[0] - .008, a[1] - .004), (b[0] - .008, b[1] - .004), *q) for i, (a, b, *q) in enumerate(ar.grip_slim()) if i > 2 and i != 7]
    I = ar.grip(o, T + R, n=3); return I
def barrel():
    r = sh.Obj('Barrel', at=(0, m.F, m.B)); at = (0, 0, m.B)
    sh.turned(r, [(1.120, .056), (SEAT - .040, .056), (SEAT - .036, .050), (SEAT + .02, .050)], 'barrel', at, FRONT, 12, dens=.6)
    sh.box(r, (-.050, 2.250, m.B - .060), (.050, 2.420, m.B + .098), 'gasblock', 0, 'y', dens=.35); sh.tube(r, [(0, 1.16, m.B + .078), (0, 2.27, m.B + .078)], .0155, 'gastube', 5, dens=.3); return r
def shape(out=OUT):
    G = sh.begin(out, NAME, KLASS); body(); barrel()
    ar.birdcage(sh.Obj('Muzzle', at=(0, SEAT, m.B)), m, SEAT, MUZ, .0655, rings=True, wide=.0115, seg=18)
    ar.tube_stock(sh.Obj('Stock', at=(0, S0, m.B)), m, S0, S1, low=-.108)
    grip(sh.Obj('Grip'))
    g = sh.Obj('Guard', at=(0, G0, m.B)); k = g.mark()
    ar.rail_guard(g, m, G0, G1, half=.142, low=.156, vents=12, vent=slit, side_z=.004, side_w=.126, side=(.030, .058), bottom=(.04, .09), shoulder=.070, hip=.062, block=-1, pitch_low=.0980, hollow=.106)
    sh.moved(g, k, lambda p: p - (0, .105 * max(0, (m.B - .048 - p[2]) / .10) * (p[1] > G1 - .02), 0))                      # its lower front edge is cut back
    ar.folding_rear(sh.Obj('SightRear', at=(0, YR, m.B + m.RAIL)), m, YR, AIM)
    ar.folding_front(sh.Obj('SightFront', at=(0, YF, m.B + m.RAIL)), m, YF, AIM, TOP, 2.200, 2.565)
    ar.ribbed_magazine(sh.Obj('Mag', at=(0, m.MAG[0], m.B + m.SPLIT), slides=DOWN, far=.62), m, window=WINDOW, rows=(.425, .597, .769, .944), gap=.0125, edge=(.0105, .0115))
    ar.bolt(sh.Obj('Bolt', at=(0, m.PORT[1], m.B), slides=BACK, far=.400), m)
    ar.charge(sh.Obj('Charge', at=(0, m.R - .04, m.B + .112), slides=BACK, far=.400), m); return G
POINTS = dict(Grip=(0, 0, 0), Muzzle=(0, MUZ + .01, m.B), Sight=(0, YR, AIM), Support=(0, 1.780, m.B - .152 - .200))
CAMS = {'guardl': ((-1.7, .10, -.25), (0, .52, .18), 70), 'guardr': ((1.7, .10, -.25), (0, .52, .18), 70), 'hero': ((4.45, 6.35, 2.45), (0, .72, .18), 57), 'heroleft': ((-4.45, 6.35, 2.45), (0, .72, .18), 57), 'right': ((13.2, .72, .50), (0, .70, .20), 92), 'left': ((-13.2, .72, .50), (0, .70, .20), 92), 'back34': ((-4.1, -4.8, 2.8), (0, .55, .22), 60), 'back34r': ((4.1, -4.8, 2.8), (0, .55, .22), 60),
        'sight': ((-1.35, -1.25, 1.75), (0, .45, .85), 80), 'nose': ((2.0, 4.9, 1.5), (0, 2.25, .62), 62), 'nosel': ((-2.0, 4.9, 1.5), (0, 2.25, .62), 62), 'guard': ((-2.7, 2.7, 1.55), (0, 1.75, .55), 60), 'stock': ((-2.6, -2.4, 1.15), (0, -.85, .30), 66), 'stockr': ((2.6, -.2, .2), (0, -.85, .30), 66), 'mag': ((2.6, 2.1, .2), (0, .88, -.05), 60)}
PICS = dict(close='mag')
