"""gun.py: the shape of the MK11, the marksman's rifle put together from pale and dark parts: a full fixed stock, a straight box of twenty, a free guard with long ribbed covers, folding sights up at both ends, a heavy bare barrel. A prop for a video game: the outside only, and what a moved piece lets one see.

Studs, 5.9 to a meter, as long as the original. Muzzle +Y, top +Z, right side +X, (0, 0, 0) = the middle of the closed hand. The shapes are in families/ar15.py and families/ar15_long.py; here are its measures.
Body (with the trigger) · Barrel (with the guard's collar) · Stock · Grip · Guard (with its ring and covers) · SightRear · SightFront · Mag · Bolt · Charge."""
import sys, os, math
HERE = os.path.dirname(os.path.abspath(__file__)); OUT = HERE if os.path.basename(HERE) == 'final' else os.path.join(HERE, 'final')
for _n in ('kit', 'families'):
    _p = next(p for p in (os.path.join(HERE, *['..'] * n, _n) for n in (2, 3)) if os.path.isdir(p)); _p in sys.path or sys.path.insert(0, _p)
import numpy as np, shape as sh, ar15 as ar, ar15_long as al
from ar15 import UP, DOWN, BACK, FRONT, RIGHT, LEFT
NAME, KLASS = 'MK11', 'Marksman'
m = al.measures(B=.585, R=-.250, F=1.255, LIPS=-.008, SPLIT=-.105, HUMP=.158, RAIL=.200, PORT=(.545, 1.095, -.045, .066), W0=.606, W1=1.162, WZ=.100, SLOPE=.150, GT=.238, G0=.290,
                MAG=(.884, .506, .186, .850, 0.0, 0.0), TUBE=.084, RING=.124, FAR=.46, SEL=(.100, -.235), TAIL=.205)
G0, GC, G1 = 1.258, 2.450, 3.235                         # the guard: its ring, the front end of its covers, its front
MUZ, AIM, TOP = 4.280, 1.000, 1.038                      # the crown, the line of aim, the tips of the front sight
YR, YF = -.105, 2.830                                    # where the two sights stand

def body():
    b = sh.Obj('Body'); al.upper(b, m, al.parts_mk11, pitch=.0700, start=.050); B = m.B
    al.lower(b, m, [(m.R - .050, .372), (-.110, .372), (-.045, .318), (-.028, .252)], soft=(.03, .06, .04, 0))
    al.guard(b, [(.205, .250), (.205, .012), (.628, .012), (.628, .250)], [[(.246, .046), (.588, .046), (.588, .229), (.246, .229)]], .040, (0, .02, .012, 0), .074)
    al.pins(b, m, [(-.130, .425, m.LW), (1.178, .420, m.LW - .012)], [(.215, .300, m.LW), (.420, .335, m.LW)]); al.release(b, m, .530, .355); al.catch(b, m, .770, .352); al.boltcatch(b, m, .588, .500, 1.45)
    sh.prism(b, sh.rounded([(.632, .180), (.742, .165), (.742, .420), (.632, .420)], .012, 2), ar.side(-1), [(0, m.WW - .003), (0, m.WW + .010), (.004, m.WW + .014)], 'lower', caps=(False, True)); ar.dome(b, (-m.WW - .013, .655, .235), LEFT, .0170, .006, 8, 'pin')
    ar.selector(b, m, 0); ar.tube(b, m, -1.10, 2, nut=False, lug=.030); al.trigger_bow(b, .330, m.GT + .006, 1.22); return b
def barrel():
    r = sh.Obj('Barrel', at=(0, m.F, m.B)); at = (0, 0, m.B)
    sh.turned(r, [(1.20, .060), (MUZ - .016, .060), (MUZ - .004, .054), (MUZ, .044)], 'barrel', at, FRONT, 22, bore=[(MUZ, .034), (MUZ - .014, .022), (MUZ - .10, .021)], mouth_pid='crown', dens=.9, split=2); al.end_collar(r, m, G1 - .004, 3.368, 3.488); return r
def shape(out=OUT):
    G = sh.begin(out, NAME, KLASS); body(); barrel()
    al.club_stock(sh.Obj('Stock', at=(0, -.302, m.B)), m, -.302, [(-.302, .366), (-.42, .354), (-.62, .308), (-.90, .216), (-1.45, .002), (-1.845, -.142)])
    ar.grip(sh.Obj('Grip'), al.grip_mk11())
    al.float_guard(sh.Obj('Guard', at=(0, G0, m.B)), m, G0, G1, GC, low=.160)
    al.flip_rear(sh.Obj('SightRear', at=(0, YR, m.B + m.RAIL)), YR, m.B + m.RAIL, AIM, ring=.0375, wall=.0155, tube=.046)
    al.flip_front(sh.Obj('SightFront', at=(0, YF, m.B + m.RAIL)), YF, m.B + m.RAIL, AIM, TOP, tip=.0122)
    o = sh.Obj('Mag', at=(0, m.MAG[0], m.B + m.SPLIT), slides=DOWN, far=.62); mag(o)
    al.bolt(sh.Obj('Bolt', at=(0, m.PORT[1], m.B), slides=BACK, far=.46), m)
    ar.charge(sh.Obj('Charge', at=(0, m.R - .04, m.B + m.HUMP - .02), slides=BACK, far=.440), type(m)(**dict(vars(m), HUMP=m.HUMP + .004))); return G
SAND = .545                                              # how far down the magazine its sand coloured lower half begins
def mag(o):
    """Bare gray sheet with ribs above, a sand coloured sleeve below."""
    M = al.box_mag(o, m, panels=(), foot_h=.024, floor=(.0145, .0145)); hw, hd = M.half
    for s in (1, -1):
        for f0 in (-.196, -.118, -.040, .038, .116): f = M.side(s); sh.grid(o, [[f(a, f0 + k * .5 * .060, h if q else -.0015) for k, h in ((-1, -.0015), (-.7, .006), (.7, .006), (1, -.0015))] for a, q in ((.150, 0), (.166, 1), (SAND + .045, 1))], 'mag', closed=False, out=(s, 0, 0), dens=1.0)
    L = sh.rect(2 * hw + .016, 2 * hd + .016, .026, 3); q = lambda x, f, h: M.put(h - .105 * f * float(np.clip((m.MAG[3] - h) / .2, 0, 1)), x, f); sh.prism(o, L, q, [(.006, SAND), (0, SAND + .006), (0, m.MAG[3] - .004)], 'magsand', [], 1.1, caps=(True, False), longest=.6)
    for s in (1, -1):                                                                                                  # two flat bars across the sleeve to pull it by, a lip below
        for a in (.655, .725): sh.prism(o, sh.rounded([(a - .016, -.172), (a + .016, -.172), (a + .016, .172), (a - .016, .172)], .012, 2), lambda a_, b_, h, s=s: q(s * (hw + .008 + h), b_, a_), [(0, -.003), (.004, .0055)], 'magsand', caps=(False, True), dens=.9)
POINTS = dict(Grip=(0, 0, 0), Muzzle=(0, MUZ + .01, m.B), Sight=(0, YR, AIM), Support=(0, 2.050, m.B - .170 - .200))
CAMS = {'grip': ((-3.6, .30, .45), (0, .25, .22), 60), 'hero': ((5.8, 8.2, 2.7), (0, 1.12, .20), 62), 'heroleft': ((-5.8, 8.2, 2.7), (0, 1.12, .20), 62), 'right': ((15.6, 1.15, .5), (0, 1.15, .22), 84), 'left': ((-15.6, 1.15, .5), (0, 1.15, .22), 84), 'back34': ((-4.6, -5.2, 3.0), (0, .80, .20), 56), 'sight': ((-1.5, -1.7, 1.75), (0, .15, .80), 76), 'nose': ((2.4, 5.6, 1.5), (0, 3.25, .62), 60), 'nosel': ((-2.6, 4.9, 1.4), (0, 2.90, .66), 60), 'guard': ((-3.0, 2.9, 1.5), (0, 1.90, .58), 58), 'stock': ((-2.8, -3.6, 1.5), (0, -1.15, .32), 58), 'recl': ((-3.6, .30, 1.15), (0, .42, .46), 60), 'recr': ((3.6, .75, 1.15), (0, .45, .46), 60)}
PICS = dict(close='recl')
