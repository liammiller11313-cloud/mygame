"""gun.py: the shape of the HK417, the big brother of the HK416D: a longer round, a straight box of twenty, a boxy prism sight one looks through. A prop for a video game: the outside only, and what a moved piece lets one see.

Studs, 5.9 to a meter. Muzzle +Y, top +Z, right side +X, (0, 0, 0) = the middle of the closed hand. The shapes are in families/ar15.py and families/ar15_long.py; here are its measures.
Body (with the trigger) · Barrel (with its gas block) · Muzzle · Stock · Grip · Guard · Sight · Mag · Bolt · Charge."""
import sys, os, math
HERE = os.path.dirname(os.path.abspath(__file__)); OUT = HERE if os.path.basename(HERE) == 'final' else os.path.join(HERE, 'final')
for _n in ('kit', 'families'):
    _p = next(p for p in (os.path.join(HERE, *['..'] * n, _n) for n in (2, 3)) if os.path.isdir(p)); _p in sys.path or sys.path.insert(0, _p)
import numpy as np, shape as sh, ar15 as ar, ar15_long as al
from ar15 import UP, DOWN, BACK, FRONT, RIGHT, LEFT
NAME, KLASS = 'HK417', 'Rifle'
LEAN = 7.5
m = al.measures(B=.590, R=-.130, F=1.202, LIPS=-.012, SPLIT=-.098, HUMP=.168, RAIL=.216, PORT=(.555, 1.085, -.040, .078), W0=.626, W1=1.200, WZ=.138, SLOPE=.125, GT=.300, G0=.350,
                MAG=(.890, .500, .186, .861, LEAN, 0.0), TUBE=.100, RING=.116, FAR=.46, SEL=(.200, -.190))
G0, G1 = 1.198, 2.700                                    # the guard's ends
AIM, MUZ, SEAT = 1.028, 3.890, 3.590                     # the middle of the sight's tube; the muzzle; where the flash hider begins
S0, S1 = .088, .985                                     # the sight's ends

def body():
    b = sh.Obj('Body'); al.upper(b, m, al.parts_417, pitch=.0700, start=.150)
    al.lower(b, m, [(m.R - .050, .372), (.012, .372), (.072, .325), (.094, m.GT - .004)], lug=False, soft=(.03, .05, .03, 0))
    al.guard(b, [(.262, .310), (.262, .088), (.645, .088), (.645, .310)], [[(.366, .116), (.634, .116), (.634, .290), (.366, .290)]], .042, (0, .02, .01, 0), .066)
    al.pins(b, m, [(.040, .442, m.LW), (1.160, .438, m.WW)], [(.330, .345, m.LW)]); al.release(b, m, .535, .368); al.catch(b, m, .760, .352); al.boltcatch(b, m, m.W0 + .010, .475)
    ar.selector(b, m, 0, both=True); ar.tube(b, m, -1.00, 2); al.trigger_bow(b, .452, m.GT + .006, 1.08); return b
def barrel():
    r = sh.Obj('Barrel', at=(0, m.F, m.B)); at = (0, 0, m.B)
    sh.turned(r, [(1.150, .049), (SEAT - .004, .049), (SEAT + .002, .042), (SEAT + .05, .038)], 'barrel', at, FRONT, 16, dens=.8); al.gas_417(r, m, 2.690, 3.085, .049); return r
def shape(out=OUT):
    G = sh.begin(out, NAME, KLASS); body(); barrel()
    ar.birdcage(sh.Obj('Muzzle', at=(0, SEAT, m.B)), m, SEAT, MUZ, .0640, bore=.023, wide=.0115, rings=True, seg=20)
    al.stock_417(sh.Obj('Stock', at=(0, -.310, m.B)), m, -.310, -1.440, low=-.072, foot=.288)
    ar.grip(sh.Obj('Grip'), al.grip_417())
    al.rail_guard(sh.Obj('Guard', at=(0, G0, m.B)), m, G0, G1, low=.200, high=((1.50, 1.87), (1.95, 2.28), (2.36, 2.60)), below=((2.05, 2.36), (2.44, 2.59)), bolts=(1.470, 1.720), pitch=.0700)
    al.prism_sight(sh.Obj('Sight', at=(0, .455, m.B + m.RAIL)), m, AIM, S0, S1, caps_at=(.216, .806), block=-.028)
    t = math.radians(LEAN); al.box_mag(sh.Obj('Mag', at=(0, m.MAG[0], m.B + m.SPLIT), slides=(0, math.sin(t), -math.cos(t)), far=.62), m, panels=((.39, .812, -.222, -.020), (.39, .812, .006, .222)), foot_h=.034, floor=(.012, .022))
    al.bolt(sh.Obj('Bolt', at=(0, m.PORT[1], m.B), slides=BACK, far=.46), m)
    ar.charge(sh.Obj('Charge', at=(0, m.R - .04, m.B + m.HUMP - .02), slides=BACK, far=.440), m); return G
POINTS = dict(Grip=(0, 0, 0), Muzzle=(0, MUZ + .01, m.B), Sight=(0, S0 + .02, AIM), Support=(0, 1.900, m.B - .200 - .200))
ALWAYS = [{"at": [0.0, .760, AIM], "faces": [0, -1, 0], "along": [1, 0, 0], "size": [.012, .012], "shape": "bead", "color": "red"}]
CAMS = {'grip': ((-3.6, .30, .45), (0, .25, .22), 60), 'right': ((13.5, 1.225, .5), (0, 1.225, .28), 84), 'left': ((-13.5, 1.225, .5), (0, 1.225, .28), 84), 'sight': ((-1.9, -1.6, 2.1), (0, .50, .98), 74), 'sightr': ((2.0, 2.5, 1.7), (0, .60, .96), 74), 'nose': ((2.2, 5.2, 1.4), (0, 2.95, .60), 62), 'nosel': ((-2.4, 4.6, .1), (0, 2.65, .60), 62)}
PICS = dict(close='recr')
