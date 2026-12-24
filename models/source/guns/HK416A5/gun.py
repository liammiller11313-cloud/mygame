"""gun.py: the shape of the HK416A5, the long slim one with the tall lone front sight. A prop for a video game: the outside only, and what a moved piece lets one see.

Studs, 5.9 to a meter. Muzzle +Y, top +Z, right side +X, (0, 0, 0) = the middle of the closed hand. What it shares with its sisters is in families/ar15.py; here are its measures, all of them read off the owner's picture (families/over.py).
Body (with the trigger) · Barrel (with its gas block) · Muzzle · Stock · Grip · Guard · SightRear · SightFront · Mag · Bolt · Charge."""
import sys, os, math
HERE = os.path.dirname(os.path.abspath(__file__)); OUT = HERE if os.path.basename(HERE) == 'final' else os.path.join(HERE, 'final')
for _n in ('kit', 'families'):
    _p = next(p for p in (os.path.join(HERE, *['..'] * n, _n) for n in (2, 3)) if os.path.isdir(p)); _p in sys.path or sys.path.insert(0, _p)
import numpy as np, shape as sh, ar15 as ar
from ar15 import UP, DOWN, BACK, FRONT, RIGHT, LEFT
NAME, KLASS = 'HK416A5', 'Rifle'
m = ar.measures(B=.590, R=-.035, F=1.066, HUMP=.172, RAIL=.214, SPLIT=-.092, W0=.575, W1=1.034, WZ=.150, GT=.292, GB=.092, G0=.306, PINS=(.088, 1.036), PINZ=-.132, SEL=(.202, -.188), CATCH=(.672, -.225), TAKE=(.520, -.238),
                PORT=(.545, .930, -.050, .044), LIPS=-.002, MAG=(.800, .380, .162, 1.012, 0.0, 16.2), TAIL=.180, TUBE=.098, BOW=.016)
G0, G1 = 1.064, 2.455                                    # the guard's ends
AIM, MUZ, SEAT, RB = 1.000, 3.570, 3.322, .0500          # the line of aim, the muzzle, where the flash hider begins, the barrel's radius
YR, YF, TOP = .362, 2.875, 1.020                         # the ring, the post, the tips of the ears
S0, S1 = -.230, -1.385                                   # the stock's ends

def slant(o, since):
    """The well's mouth runs up toward the front, as on the original."""
    def f(p): w = float(np.clip((m.WZ + .075 - p[2]) / .040, 0, 1)) * (p[1] > m.W0 - .020); return p + (0, 0, w * .150 * (p[1] - (m.W0 + m.W1) / 2))
    sh.moved(o, since, f)
def body():
    b = sh.Obj('Body'); ar.upper(b, m, pitch=.0625, start=.150); ar.smooth_upper(m, .070); k = b.mark(); ar.lower(b, m, bar=False); slant(b, k); ar.selector(b, m, -35, both=True); ar.tube(b, m, -.95, 2, lug=.022); ar.trigger_c(b, m, .418, .150)
    ring = lambda a0, a1, ry, rz, n: [(.436 + ry * math.cos(math.radians(a)), .194 + rz * math.sin(math.radians(a))) for a in np.linspace(a0, a1, n)]                                # the guard is a round ring here
    ar.guard_frame(b, np.array(ring(0, 342, .134, .107, 19)), np.array([(.285, m.GT + .022), *[(max(min(y, m.W0 + .008), .285), z) for y, z in ring(182, 352, .166, .133, 13)], (m.W0 + .008, m.GT + .022)])); return b
def barrel():
    r = sh.Obj('Barrel', at=(0, m.F, m.B)); at = (0, 0, m.B)
    sh.turned(r, [(1.030, .056), (2.480, .056), (2.486, RB), (SEAT - .036, RB), (SEAT - .032, .045), (SEAT + .02, .045)], 'barrel', at, FRONT, 18, dens=.8, split=1); ar.slim_gas(r, m, 2.440, 2.712, RB); return r
def shape(out=OUT):
    G = sh.begin(out, NAME, KLASS); body(); barrel()
    ar.birdcage(sh.Obj('Muzzle', at=(0, SEAT, m.B)), m, SEAT, MUZ, .0630, rings=True, wide=.0115)
    ar.padded_stock(sh.Obj('Stock', at=(0, S0, m.B)), m, S0, S1, top=.120, low=-.006, step=.450, foot=.320, tail=.034, curve=.130)
    ar.grip(sh.Obj('Grip'), ar.grip_s2(), n=3)
    ar.rail_guard(sh.Obj('Guard', at=(0, G0, m.B)), m, G0, G1, half=.134, low=.190, vents=5, side_z=-.030, side_w=.118, side=(.030, .045), bottom=(.05, .03), shoulder=.080, hip=.092, block=-1, screws=True, through=((2.190, 2.330, .486, .0250),), hollow=.110, round=6)
    ar.folding_rear(sh.Obj('SightRear', at=(0, YR, m.B + m.RAIL)), m, YR, AIM, flat=True, ring=.0275)
    ar.lone_post(sh.Obj('SightFront', at=(0, YF, m.B)), m, YF, AIM, TOP, RB, splay=.13)
    ar.magazine(sh.Obj('Mag', at=(0, m.MAG[0], m.B + m.SPLIT), slides=DOWN, far=.62), m, ribs=3, rib_wide=.034, start=.36, end=.955, foot_h=.022)
    ar.bolt(sh.Obj('Bolt', at=(0, m.PORT[1], m.B), slides=BACK, far=.400), m)
    c = sh.Obj('Charge', at=(0, m.R - .04, m.B + m.HUMP - .02), slides=BACK, far=.400); ar.charge(c, m); q = m.B + m.HUMP - .150; sh.box(c, (-.0285, m.R - .003, q + .1145), (.0285, m.R + .050, q + .1335), 'charge', 0, 'y', dens=.8); return G          # the last: a foot that fills the slot under its wings
POINTS = dict(Grip=(0, 0, 0), Muzzle=(0, MUZ + .01, m.B), Sight=(0, YR, AIM), Support=(0, 1.780, m.B - .190 - .200))
CAMS = {'guardl': ((-1.7, .10, -.25), (0, .52, .18), 70), 'guardr': ((1.7, .10, -.25), (0, .52, .18), 70), 'hero': ((4.75, 6.95, 2.55), (0, 1.02, .20), 53), 'heroleft': ((-4.75, 6.95, 2.55), (0, 1.02, .20), 53), 'right': ((13.2, 1.10, .50), (0, 1.08, .22), 84), 'left': ((-13.2, 1.10, .50), (0, 1.08, .22), 84), 'back34': ((-4.3, -4.6, 2.9), (0, .85, .24), 54), 'back34r': ((4.3, -4.6, 2.9), (0, .85, .24), 54),
        'sight': ((-1.35, -1.25, 1.75), (0, .45, .85), 80), 'nose': ((2.1, 5.2, 1.5), (0, 2.80, .66), 62), 'nosel': ((-2.1, 5.2, 1.5), (0, 2.80, .66), 62), 'guard': ((-2.7, 2.7, 1.55), (0, 1.75, .55), 60), 'stock': ((-2.6, -2.4, 1.15), (0, -.75, .36), 66), 'stockr': ((2.6, -.2, .2), (0, -.75, .36), 66), 'mag': ((2.6, 2.1, .2), (0, .80, -.05), 60)}
PICS = dict(close='nose')
