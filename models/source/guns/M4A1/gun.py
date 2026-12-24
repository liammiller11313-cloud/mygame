"""gun.py: the shape of the M4A1. A prop for a video game: the outside only, and what a moved piece lets one see.

Studs, 5.9 to a meter. Muzzle +Y, top +Z, right side +X, (0, 0, 0) = the middle of the closed hand. What it shares with its sisters is in families/ar15.py; here are its measures and what only it has.
Body · Barrel (with the front sight on it) · Muzzle · Stock · Grip · Guard · Sight (the carry handle) · Mag · Bolt · Charge · Trigger."""
import sys, os, math
HERE = os.path.dirname(os.path.abspath(__file__)); OUT = HERE if os.path.basename(HERE) == 'final' else os.path.join(HERE, 'final')
for _n in ('kit', 'families'):
    _p = next(p for p in (os.path.join(HERE, *['..'] * n, _n) for n in (2, 3)) if os.path.isdir(p)); _p in sys.path or sys.path.insert(0, _p)
import numpy as np, shape as sh, ar15 as ar
from ar15 import UP, DOWN, BACK, FRONT, RIGHT, LEFT
NAME, KLASS = 'M4A1', 'Rifle'
m = ar.measures()
AIM, MUZ, G0, G1 = 1.000, 3.725, 1.312, 2.330            # the line of aim, the muzzle, the guard's ends
TOP = 1.034                                              # the tips of the front sight's ears
SEAT = 3.425                                             # where the flash hider begins

def body():
    b = sh.Obj('Body'); ar.upper(b, m); ar.lower(b, m); ar.selector(b, m, -90); ar.tube(b, m, -1.02, 3); ar.delta_ring(b, m, G0 + .002, tail=.093); return b
def barrel():
    r = sh.Obj('Barrel', at=(0, m.F, m.B)); at = (0, 0, m.B)
    sh.turned(r, [(1.150, .060), (G1 + .004, .060)], 'barrel', at, FRONT, 7, caps=(True, False), dens=.25)
    sh.turned(r, [(G1 + .0, .0715), (2.955, .0715), (2.963, .0570), (3.150, .0570), (3.158, .0715), (SEAT - .003, .0715), (SEAT + .002, .058), (SEAT + .06, .050)], 'barrel', at, FRONT, 18, dens=1.0, caps=(False, True))
    sh.turned(r, [(G1 - .002, .198), (G1 + .018, .198), (G1 + .034, .088)], 'cap', at, FRONT, 18, caps=(False, True), dens=.8)
    sh.tube(r, [(0, G1 - .02, m.B + .108), (0, G1 + .115, m.B + .108)], .0170, 'gastube', 5, dens=.8)
    ar.front_sight(r, m, 2.360, 2.704, TOP, .0725, AIM); return r
def shape(out=OUT):
    G = sh.begin(out, NAME, KLASS); body(); barrel()
    ar.birdcage(sh.Obj('Muzzle', at=(0, SEAT, m.B)), m, SEAT, MUZ, .0830)
    k = sh.Obj('Stock', at=(0, -.310, m.B)); ar.sliding_stock(k, m, -.310, -1.250)
    sh.tube(k, [(0, y, z) for y, z in ((-1.030, -.030), (-.955, -.062), (-.940, -.092), (-.965, -.118), (-1.040, -.122))], .0105, 'stockloop', 4, dens=.8)      # the wire loop at its toe
    ar.grip(sh.Obj('Grip'), ar.grip_a2())
    ar.round_guard(sh.Obj('Guard', at=(0, G0, m.B)), m, G0, G1, .205, .2190)
    ar.carry_handle(sh.Obj('Sight', at=(0, .262, m.B + m.RAIL)), m, AIM, window=(.425, 1.132, .815, .930))
    ar.magazine(sh.Obj('Mag', at=(0, m.MAG[0], m.B + m.SPLIT), slides=DOWN, far=.62), m, rib_wide=.044)
    ar.bolt(sh.Obj('Bolt', at=(0, m.PORT[1], m.B), slides=BACK, far=.415), m)
    ar.charge(sh.Obj('Charge', at=(0, m.R - .04, m.B + .13), slides=BACK, far=.400), m)
    ar.trigger(sh.Obj('Trigger', at=(0, .360, m.B - .205), turns=RIGHT, degrees=-7), m); return G
POINTS = dict(Grip=(0, 0, 0), Muzzle=(0, MUZ + .01, m.B), Sight=(0, .262, AIM), Support=(0, 1.780, m.B - .419))
PICS = dict(close='recl')
