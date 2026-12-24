"""gun.py: the shape of the HK416D, the short one with the holo sight and the vertical grip. A prop for a video game: the outside only, and what a moved piece lets one see.

Studs, 5.9 to a meter. Muzzle +Y, top +Z, right side +X, (0, 0, 0) = the middle of the closed hand. What it shares with its sisters is in families/ar15.py; here are its measures.
Body (with the trigger) · Barrel (with its gas block) · Muzzle · Stock · Grip · Guard · Foregrip · Sight · Mag · Bolt · Charge."""
import sys, os, math
HERE = os.path.dirname(os.path.abspath(__file__)); OUT = HERE if os.path.basename(HERE) == 'final' else os.path.join(HERE, 'final')
for _n in ('kit', 'families'):
    _p = next(p for p in (os.path.join(HERE, *['..'] * n, _n) for n in (2, 3)) if os.path.isdir(p)); _p in sys.path or sys.path.insert(0, _p)
import numpy as np, shape as sh, ar15 as ar
from ar15 import UP, DOWN, BACK, FRONT, RIGHT, LEFT
NAME, KLASS = 'HK416D', 'Rifle'
m = ar.measures(B=.590, R=-.080, F=1.200, HUMP=.208, RAIL=.250, W0=.602, W1=1.090, WZ=.055, GT=.246, GB=.090, G0=.360, PINZ=-.150, MAG=(.834, .395, .166, 1.130, 0.0, 19.0), TUBE=.102, TAIL=.190, GE=.085, PINS=(.040, 1.130),
                PORT=(.640, 1.005, -.052, .046), TAKE=(.555, -.262), CATCH=(.700, -.250))
G0, G1 = 1.196, 2.600                                    # the guard's ends
AIM, MUZ, SEAT = 1.120, 3.050, 2.735                     # the middle of the holo sight's window; the muzzle; where the flash hider begins
S0, S1 = .455, .835                                      # the holo sight's body

def body():
    b = sh.Obj('Body'); ar.upper(b, m, pitch=.0625, start=.200); ar.lower(b, m); ar.selector(b, m, 0, both=True); ar.tube(b, m, -.90, 2); ar.trigger(b, m); return b
def barrel():
    r = sh.Obj('Barrel', at=(0, m.F, m.B)); at = (0, 0, m.B)
    sh.turned(r, [(1.150, .064), (SEAT - .004, .064), (SEAT + .002, .056), (SEAT + .05, .050)], 'barrel', at, FRONT, 18, dens=.7); ar.gas_block(r, m, 2.520, 3.000); return r
def shape(out=OUT):
    G = sh.begin(out, NAME, KLASS); body(); barrel()
    ar.birdcage(sh.Obj('Muzzle', at=(0, SEAT, m.B)), m, SEAT, MUZ, .0830, rings=True)
    ar.padded_stock(sh.Obj('Stock', at=(0, -.200, m.B)), m, -.200, -1.450)
    ar.grip(sh.Obj('Grip'), ar.grip_s())
    ar.rail_guard(sh.Obj('Guard', at=(0, G0, m.B)), m, G0, G1, low=.225, vents=4, side_z=.036, side_w=.172, side=(.075, .135), shoulder=.124, hip=.062, screws=True)
    ar.foregrip(sh.Obj('Foregrip', at=(0, 1.945, .365)), m, 1.945, .362, -.297, n=13)
    ar.holo(sh.Obj('Sight', at=(0, S0, m.B + m.RAIL)), m, S0, S1, AIM, dials=((.655, 1.000, .043), (.785, .966, .043)), caps=(1, -1), peep=(.664, .752, 1.080, 1.148))
    ar.magazine(sh.Obj('Mag', at=(0, m.MAG[0], m.B + m.SPLIT), slides=DOWN, far=.62), m, ribs=1, rib_wide=.150, start=.33, end=.985)
    ar.bolt(sh.Obj('Bolt', at=(0, m.PORT[1], m.B), slides=BACK, far=.415), m)
    ar.charge(sh.Obj('Charge', at=(0, m.R - .04, m.B + m.HUMP - .02), slides=BACK, far=.400), m); return G
POINTS = dict(Grip=(0, 0, 0), Muzzle=(0, MUZ + .01, m.B), Sight=(0, S0 + .075, AIM), Support=(0, 1.945, .060))
ALWAYS = [{"at": [0.0, S0 + .150, AIM], "faces": [0, -1, 0], "along": [1, 0, 0], "size": [.012, .012], "shape": "bead", "color": "red"}]
CAMS = {'hero': ((4.75, 6.55, 2.55), (0, .82, .20), 62), 'heroleft': ((-4.75, 6.55, 2.55), (0, .82, .20), 62), 'right': ((13.2, .80, .55), (0, .80, .24), 98), 'left': ((-13.2, .80, .55), (0, .80, .24), 98), 'back34': ((-4.3, -4.7, 3.0), (0, .66, .24), 60),
        'sight': ((-1.55, -1.45, 1.95), (0, .60, .98), 84), 'nose': ((2.2, 4.9, 1.5), (0, 2.35, .52), 62), 'stock': ((-2.6, -2.4, 1.15), (0, -.80, .36), 66), 'mag': ((-2.6, 2.3, .2), (0, .80, -.05), 60)}
PICS = dict(close='recl')
