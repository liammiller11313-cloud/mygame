"""gun.py: the shape of the ScopedMk18, long and slim, bronze and black: no scope in spite of its name but folding sights at both ends of a very long flat rail, a handle on its left flank, a chunky adjustable stock, a brake with three windows. A prop for a video game: the outside only, and what a moved piece lets one see.

Studs, 6 to a meter. Muzzle +Y, top +Z, right side +X, (0, 0, 0) = the middle of the closed hand. The shapes are in families/ar15.py and families/ar15_long.py; here are its measures.
Body (with the trigger) · Barrel · Muzzle · Stock · Grip · Guard · SightRear · SightFront · Mag · Bolt · Charge."""
import sys, os, math
HERE = os.path.dirname(os.path.abspath(__file__)); OUT = HERE if os.path.basename(HERE) == 'final' else os.path.join(HERE, 'final')
for _n in ('kit', 'families'):
    _p = next(p for p in (os.path.join(HERE, *['..'] * n, _n) for n in (2, 3)) if os.path.isdir(p)); _p in sys.path or sys.path.insert(0, _p)
import numpy as np, shape as sh, ar15 as ar, ar15_long as al
from ar15 import UP, DOWN, BACK, FRONT, RIGHT, LEFT
NAME, KLASS = 'ScopedMk18', 'Marksman'
LEAN = 10.0
m = al.measures(B=.585, R=-.255, F=1.100, SPLIT=-.080, HUMP=.182, RAIL=.216, UW=.114, LW=.108, WW=.126, PORT=(.475, .985, -.040, .062), W0=.488, W1=1.050, WZ=.200, GT=.312, G0=.240,
                MAG=(.708, .515, .182, .542, LEAN, 0.0), TUBE=.084, FAR=.44, SEL=(.125, -.138), LIPS=-.026)
G0, G1 = 1.096, 3.600                                    # the guard's ends
MUZ, SEAT = 4.530, 4.130                                 # the crown, the brake's back end
AIM, TOP, YR, YF = .980, 1.012, -.006, 3.372              # the line of aim, the sights' tips, where they stand
SLOT = (.200, 1.005, .670)                                # the way of the handle: from, to, height

def body():
    b = sh.Obj('Body'); al.billet_upper(b, m, SLOT); B = m.B; s = B + m.SPLIT
    al.billet_lower(b, m, [(-.160, .420), (.002, .400), (.010, m.GT - .004)], [(m.W0, s + .002), (m.W0, .168), (1.040, .262), (1.120, .232), (1.046, .352), (1.118, s + .002)], back=[(-.250, .648), (-.250, .430), (-.215, .396), (-.090, .396)])
    al.guard(b, [(.172, .325), (.172, .150), (.360, .118), (.484, .150), (.462, .325)], [[(.236, .168), (.352, .147), (.428, .160), (.428, .300), (.236, .300)]], .042, (0, .02, .05, .02, 0), [.030])
    for q in (1, -1):                                                                                                  # the milled field on the well, the pocket before the guard
        f = ar.side(q); sh.prism(b, sh.rounded([(.616, .238), (.985, .284), (.985, .468), (.616, .468)], .018, 3), f, [(0, m.WW - .003), (0, m.WW + .009), (.006, m.WW + .015)], 'lower', caps=(False, True), dens=1.2)
        sh.prism(b, [(.452, .1555), (.505, .1660), (.505, .335), (.452, .335)], f, [(0, .1062), (.004, .1190)], 'lower', caps=(True, True), dens=.9)              # the cheek that closes the gap behind the magazine
        sh.prism(b, sh.stadium((.330, .425), (.350, .425), .030, 4), f, [(0, m.LW - .003), (0, m.LW + .012), (.003, m.LW + .015)], 'release', caps=(False, True), dens=1.1); sh.prism(b, sh.rect(.200, .017, .005, 2, (.460, .425)), f, [(0, m.LW - .003), (0, m.WW + .008)], 'release', caps=(False, True))
    al.pins(b, m, [(.010, .470, m.LW), (1.052, .470, m.WW)])
    ar.selector(b, m, -90, both=True); ar.tube(b, m, -.90, 2, nut=False, lug=.030); sh.turned(b, [(m.R - .060, .090), (m.R - .052, .098), (m.R + .004, .098)], 'nut', (0, 0, B), FRONT, 22, caps=(True, False)); al.trigger_bow(b, .322, m.GT + .006, 1.0); return b
def barrel():
    r = sh.Obj('Barrel', at=(0, m.F, m.B)); at = (0, 0, m.B)
    sh.turned(r, [(1.05, .055), (SEAT - .004, .055), (SEAT + .002, .042), (SEAT + .05, .038)], 'barrel', at, FRONT, 18, dens=.9, split=2)
    sh.prism(r, sh.rounded([(-.050, m.B - .070), (.050, m.B - .070), (.066, m.B), (.050, m.B + .125), (-.050, m.B + .125), (-.066, m.B)], .012, 2), sh.through('y'), sh.soft_edge(3.020, 3.290, .008, seg=1), 'gasblock', dens=.6); return r
def shape(out=OUT):
    G = sh.begin(out, NAME, KLASS); body(); barrel()
    al.brake(sh.Obj('Muzzle', at=(0, SEAT, m.B)), m, SEAT, MUZ, 4.300, (4.350, 4.422, 4.492))
    al.heavy_stock(sh.Obj('Stock', at=(0, -.300, m.B)), m, -.300, sh.rounded([(-.306, .575), (-.303, .450), (-.362, .300), (-.415, .262), (-.592, .262), (-.712, .124), (-1.310, .110), (-1.372, .165), (-1.420, .575)][::-1], (0, .05, .05, .04, .04, .04, .04, .03, 0), 2))
    ar.grip(sh.Obj('Grip'), al.grip_waves(), n=3)
    g = sh.Obj('Guard', at=(0, G0, m.B)); al.slim_guard(g, m, G0, G1, pitch=.0790, high=((1.560, 1.720), (1.830, 2.160), (2.250, 2.580), (2.660, 3.000), (3.070, 3.270, .046), (3.330, 3.440)), below=((1.530, 1.650), (1.710, 2.060), (2.130, 2.480), (2.550, 2.890), (2.960, 3.190), (3.250, 3.400)),
                                                              nose=[(3.420, .30), (3.420, .455), (3.475, .560), (3.520, .650), (3.612, .690), (3.64, .690), (3.64, .30)]); al.clamp_block(g, m, 1.210, 1.470)
    al.strut_rear(sh.Obj('SightRear', at=(0, YR, m.B + m.RAIL)), YR, m.B + m.RAIL, AIM, TOP)
    al.strut_front(sh.Obj('SightFront', at=(0, YF, m.B + m.RAIL)), YF, m.B + m.RAIL, AIM, TOP, tip=.0118)
    t = math.radians(LEAN); mag(sh.Obj('Mag', at=(0, m.MAG[0], m.B + m.SPLIT), slides=(0, math.sin(t), -math.cos(t)), far=.62))
    al.bolt(sh.Obj('Bolt', at=(0, m.PORT[1], m.B), slides=BACK, far=.44), m)
    al.side_handle(sh.Obj('Charge', at=(0, .950, m.B + .085), slides=BACK, far=.430), m, .850); return G
def mag(o):
    """The polymer one: a bare strip along its front, a broad field with grooves lengthwise of the gun, a bar below it, a foot that slants."""
    M = al.box_mag(o, m, foot_h=.036, floor=(.013, .018)); hd = M.half[1]
    for s in (1, -1):
        f = M.side(s); sh.prism(o, sh.rounded([(.210, hd - .085), (.533, hd - .085), (.533, hd + .004), (.210, hd + .004)], .008, 2), f, [(0, -.004), (0, .0080), (.004, .0105)], 'magstrip', caps=(True, True), dens=1.0)
        sh.prism(o, sh.rounded([(.165, -hd + .026), (.482, -hd + .026), (.482, hd - .102), (.165, hd - .102)], .014, 2), f, [(0, -.004), (.006, .0085)], 'magfield', caps=(False, True), dens=1.15)
        sh.prism(o, sh.rounded([(.492, -hd + .026), (.528, -hd + .026), (.528, hd - .102), (.492, hd - .102)], .008, 2), f, [(0, -.004), (.005, .0085)], 'magfield', caps=(False, True), dens=1.0)
POINTS = dict(Grip=(0, 0, 0), Muzzle=(0, MUZ + .01, m.B), Sight=(0, YR, AIM), Support=(0, 2.050, m.B - .130 - .200))
CAMS = {'grip': ((-3.6, .30, .45), (0, .25, .22), 60), 'hero': ((5.7, 8.3, 2.7), (0, 1.50, .28), 62), 'heroleft': ((-5.7, 8.3, 2.7), (0, 1.50, .28), 62), 'right': ((15.2, 1.54, .5), (0, 1.54, .40), 84), 'left': ((-15.2, 1.54, .5), (0, 1.54, .40), 84), 'back34': ((-4.6, -4.7, 3.0), (0, 1.10, .30), 56), 'sight': ((-1.5, -1.6, 1.75), (0, .25, .78), 76), 'nose': ((2.4, 5.9, 1.5), (0, 3.55, .66), 58), 'nosel': ((-2.6, 5.3, 1.4), (0, 3.35, .70), 58), 'guard': ((-3.0, 3.0, 1.5), (0, 2.10, .60), 58), 'stock': ((-2.8, -2.6, 1.3), (0, -.78, .38), 60), 'recl': ((-3.6, .35, 1.15), (0, .45, .44), 60), 'recr': ((3.6, .75, 1.15), (0, .45, .44), 60)}
PICS = dict(close='recl')
