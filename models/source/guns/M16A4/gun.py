"""gun.py: the shape of the M16A4, the long one with the full stock. A prop for a video game: the outside only, and what a moved piece lets one see.

Studs, 5.9 to a meter. Muzzle +Y, top +Z, right side +X, (0, 0, 0) = the middle of the closed hand. What it shares with its sisters is in families/ar15.py; here are its measures, all of them read off the owner's picture (families/over.py).
Body · Barrel (with the front sight on it) · Muzzle · Stock · Grip · Guard · Sight (the carry handle) · Mag (with its pull loop) · Bolt · Charge · Trigger."""
import sys, os, math
HERE = os.path.dirname(os.path.abspath(__file__)); OUT = HERE if os.path.basename(HERE) == 'final' else os.path.join(HERE, 'final')
for _n in ('kit', 'families'):
    _p = next(p for p in (os.path.join(HERE, *['..'] * n, _n) for n in (2, 3)) if os.path.isdir(p)); _p in sys.path or sys.path.insert(0, _p)
import numpy as np, shape as sh, ar15 as ar
from ar15 import UP, DOWN, BACK, FRONT, RIGHT, LEFT
NAME, KLASS = 'M16A4', 'Rifle'
m = ar.measures(R=.012, F=1.205, HUMP=.142, RAIL=.176, RING=.118, SPLIT=-.095, W0=.660, W1=1.122, WZ=.140, GT=.262, GB=.094, G0=.345, PINS=(.140, 1.168), PINZ=-.140, SEL=(.272, -.205), CATCH=(.775, -.215), TAKE=(.620, -.235),
                PORT=(.690, 1.035, -.050, .044), LIPS=.000, MAG=(.880, .382, .166, 1.023, .5, 17.2), TAIL=.205, TUBE=.076)
AIM, MUZ, G0, G1 = .950, 4.190, 1.325, 2.895             # the line of aim, the muzzle, the guard's ends
TOP = .984                                               # the tips of the front sight's ears
SEAT, RB = 3.895, .0515                                   # where the flash hider begins; the barrel's radius
SA, SB = 2.905, 3.180                                    # the front sight's back and front
S1 = -1.695                                              # the butt

def slant(o, since):
    """The well's mouth runs up toward the front, as on the original."""
    def f(p): w = float(np.clip((m.WZ + .075 - p[2]) / .040, 0, 1)) * (p[1] > m.W0 - .020); return p + (0, 0, w * .135 * (p[1] - (m.W0 + m.W1) / 2))
    sh.moved(o, since, f)
def waves():
    """The grip with the waves; its back runs down in one straight line, as on the original, and does not flare at the foot."""
    line = lambda z: .092 + (z - .277) * .628; R = []
    for i, ((yb, zb), f, w, rb, rf) in enumerate(ar.grip_waves()): R.append(((yb if zb > .30 else min(yb, line(zb) + (.004 if i < 11 else .014 if i == 12 else .003)), zb), f, w, rb, rf))
    return R
def body():
    b = sh.Obj('Body'); ar.upper(b, m, pitch=.1000); ar.smooth_upper(m); ar.boss(b, .955, m.B + .046, (.052, .026)); k = b.mark(); ar.lower(b, m, bar=False); slant(b, k); ar.selector(b, m, -90)
    at = (0, 0, m.B); sh.turned(b, [(-1.42, m.TUBE - .008), (-1.41, m.TUBE), (m.R - .04, m.TUBE)], 'tube', at, FRONT, 16, dens=.5, caps=(True, False))
    # the nut that holds barrel and guard: a notched ring, before it the guard's clamp
    sh.turned(b, [(m.F - .006, .152), (m.F + .046, .152), (m.F + .048, .160), (G0 + .004, .160)], 'delta', at, FRONT, 18, dens=1.0, caps=(True, False))
    for s in (1, -1): ar.dome(b, (s * .118, m.F + .085, m.B - .108), (s * .74, 0, -.67), .0170, .006, 6, 'screw')
    # the guard round the trigger: a black frame with a flat foot and round corners inside, as on the original
    ar.guard_frame(b, sh.rounded([(.352, .098), (.627, .098), (.627, m.GT - .003), (.352, m.GT - .003)], (.040, .046, .040, .034), 3), sh.rounded([(.300, .066), (.632, .060), (m.W0 + .006, .092), (m.W0 + .006, m.GT + .022), (.300, m.GT + .022)], (0, .030, 0, 0, 0), 2)); return b
def barrel():
    r = sh.Obj('Barrel', at=(0, m.F, m.B)); at = (0, 0, m.B)
    sh.turned(r, [(1.150, .060), (2.80, .060), (2.806, RB)], 'barrel', at, FRONT, 9, caps=(True, False), dens=.25)
    sh.turned(r, [(2.800, RB), (SEAT - .034, RB), (SEAT - .030, .046), (SEAT + .02, .046)], 'barrel', at, FRONT, 20, dens=1.0, caps=(False, False))
    sh.tube(r, [(0, 1.30, m.B + .078), (0, SA + .035, m.B + .078)], .0155, 'gastube', 7, dens=.6)
    ar.frame_sight(r, m, SA, SB, TOP, RB, AIM, lift=.014); return r
def shape(out=OUT):
    G = sh.begin(out, NAME, KLASS); body(); barrel()
    ar.birdcage(sh.Obj('Muzzle', at=(0, SEAT, m.B)), m, SEAT, MUZ, .0635, wide=.0110, seg=20)
    ar.fixed_stock(sh.Obj('Stock', at=(0, m.R - .052, m.B)), m, m.R - .052, S1)
    ar.grip(sh.Obj('Grip'), waves(), n=3)
    ar.slotted_guard(sh.Obj('Guard', at=(0, G0, m.B)), m, G0, G1, slot=(.0290, .0240), under=2.5)
    ar.carry_handle(sh.Obj('Sight', at=(0, .262, m.B + m.RAIL)), m, AIM, y0=.030, y1=1.180, top=(1.004, .945), window=(.420, 1.096, .796, .892), nuts=(.372, 1.112), hub=.0350)
    g = sh.Obj('Mag', at=(0, m.MAG[0], m.B + m.SPLIT), slides=DOWN, far=.62); M = ar.magazine(g, m, ribs=2, rib_wide=.040, start=.30, end=.80, spine=False); ar.pull_loop(g, m, M, .796, long=.250, loop=.178, th=.0480, legs=(.076, -.056), wide=.056, bow=11)
    ar.bolt(sh.Obj('Bolt', at=(0, m.PORT[1], m.B), slides=BACK, far=.415), m)
    ar.charge(sh.Obj('Charge', at=(0, m.R - .04, m.B + .118), slides=BACK, far=.400), m)
    ar.trigger_c(sh.Obj('Trigger', at=(0, .380, m.B - .205), turns=RIGHT, degrees=-7), m, n=7); return G
POINTS = dict(Grip=(0, 0, 0), Muzzle=(0, MUZ + .01, m.B), Sight=(0, .262, AIM), Support=(0, 1.980, m.B - .186 - .200))
CAMS = {'guardl': ((-1.7, .10, -.25), (0, .52, .18), 70), 'guardr': ((1.7, .10, -.25), (0, .52, .18), 70), 'hero': ((5.0, 7.9, 2.7), (0, 1.55, .10), 47), 'heroleft': ((-5.0, 7.9, 2.7), (0, 1.55, .10), 47), 'right': ((13.5, 1.24, .5), (0, 1.24, .14), 76), 'left': ((-13.5, 1.24, .5), (0, 1.24, .14), 76), 'back34': ((-4.8, -5.2, 3.0), (0, 1.05, .16), 50)}
PICS = dict(close='recl')
