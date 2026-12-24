"""paint.py: what every part of the MP7A1 is made of: black plastic gone a little brown, steel blued nearly black, a gray rail. Colours linear, heights in studs."""
import math, numpy as np, surface as su, marks as mk, gun
from gun import A, W, B, MUZ, SELC, PORT, section, MW, ROD
from poly import coat, molded, over, heads, around, pips, grooves, dusty, sooty, calm, words, blob, tell, S, nz, mix, f32
L = su.look; LEFT, RIGHT, UP, BACK, FRONT = (-1, 0, 0), (1, 0, 0), (0, 0, 1), (0, -1, 0), (0, 1, 0)
OLIVE, COAL, SOOT, BLUE, GRAY = (.0890, .0805, .0580), (.0262, .0240, .0245), (.0240, .0222, .0215), (.066, .080, .112), (.150, .140, .112)          # after the owner's colour picture: a used gray with an olive cast, a black stock, a green magazine
FRONT_, VIOLET, MOSS = (.0930, .0930, .0720), (.126, .117, .138), (.0330, .0385, .0265); PALE = (.270, .250, .195); DIM = (.150, .142, .134); BLACK_ = (.010, .0095, .009)
DULL = (.44, .43, .37)
WHITE, RED = (.62, .61, .56), (.50, .024, .016)
HANDS = [((0, 0, -.02), .20), ((0, .90, .22), .24), ((0, -.83, .722), .12)]
ALONE = ('Bolt', 'Mag', 'Charge', 'Trigger', 'Stock', 'Guard')
face = lambda s, y, z, w=W, d=.005: mk.flat((s * w, y, z), (s, 0, 0), depth=d)
def fire(s):
    """The selector's three marks round the lever's tip: a white S below, a red E above, a red F where it points."""
    w, r = mk.Canvas(-.20, .20, -.13, .13, 1800), mk.Canvas(-.20, .20, -.13, .13, 1800); mk.text(w, 'S', (-s * .1300, -.0590), .0340, middle=True, w=.0048, unsteady=0); mk.text(r, 'E', (-s * .1300, .0520), .0340, middle=True, w=.0048, unsteady=0); mk.text(r, 'F', (-s * .1500, -.0030), .0340, middle=True, w=.0048, unsteady=0)
    return [mk.painted(w, face(s, *SELC), WHITE, .10), mk.painted(r, face(s, *SELC), RED, .10)]
def stains(m, g, k):
    """Years of use: brown-green stains low down, long pale rubs along the flanks."""
    p = g.P[k]; a = S(nz(p, 3.6, 4, 301), .15, .95); m.c = mix(m.c, m.c * np.array([.70, .72, .62], f32), .38 * a); b = S(nz(p * np.array([1, .35, 1.6], f32), 7, 4, 302), .35, 1.1) * S(np.abs(g.N[k][:, 0]), .5, .9); m.c = mix(m.c, m.c * 1.35 + .012, .5 * b); m.r = (m.r + .06 * a - .05 * b).astype(f32)
def front_piece(m, g, k):
    """The nose is a piece of its own: a slanted joint, a touch greener in front of it."""
    p = g.P[k]; d = (p[:, 1] - 1.262 - (.750 - p[:, 2]) * .20) * .98; w = S(d, -.001, .001).astype(f32); m.c = mix(m.c, m.c * (np.asarray(FRONT_) / np.asarray(OLIVE)).astype(f32), w); t = (1 - S(np.abs(d), .0012, .0036)).astype(f32); m.c = mix(m.c, BLACK_, .72 * t); m.h -= .004 * t; e = (1 - S(np.abs(np.abs(d) - .0075), .001, .004)).astype(f32); m.c = mix(m.c, PALE, .3 * e)
calib = words([('4.6 X 30', (0, 0), .0340)], face(-1, -.560, .5650, W + .0105), DULL, .4); serial = words([('81-004612', (0, 0), .0340)], face(1, -.560, .5650, W + .0105), DULL, .5); lot = words([('40', (0, 0), .0420)], mk.flat((-MW, .120, -.520), LEFT, depth=.0035), DULL, .5)

field = lambda v, u: S(u, -.215, -.203) * (1 - S(u, .108, .120)) * S(v, -.118, -.108) * (1 - S(v, .112, .122))
cheeks = lambda p, n: (p[:, 1] - .034, p[:, 2] + .012 * np.sin(p[:, 1] * 14), S(np.abs(n[:, 0]), .72, .88))
def straps(m, g, k):
    """Bars across the grip's back and front."""
    p, n = g.P[k], g.N[k]; w = S(np.abs(n[:, 1]), .62, .82) * (np.abs(p[:, 0]) < .075) * S(p[:, 2], -.215, -.205) * (1 - S(p[:, 2], .120, .130)); t = 1 - S(su.near(p[:, 2], .0230), .0022, .0052); w = (w * t).astype(f32); m.h -= .0038 * w; m.c *= (1 - .55 * w)[:, None]
def lines(m, g, k):
    """The handle's cheeks: fine upright lines, in a field with a groove round it."""
    p, n = g.P[k], g.N[k]; v, u, w = cheeks(p, n); w = (w * field(v, u)).astype(f32); t = S(np.abs(su.frac(p[:, 1] / .0200) - .5), .16, .38); rim = (1 - S(np.abs(field(v, u) - .5), .20, .45)) * S(np.abs(n[:, 0]), .72, .88); d = np.maximum(t * w, rim).astype(f32); m.h -= .0022 * d; m.c *= (1 - .34 * d)[:, None]; m.c = mix(m.c, m.c * 1.25 + .006, .35 * w * (1 - d)); m.r = mix(m.r, .78, .5 * d)
grip = over(molded(OLIVE, 21, 1.0, scratches=14, polish=.7, edge=PALE), stains, lines, straps, dusty(.25))
upper = over(molded(OLIVE, 11, 1.1, scratches=44, edge=PALE), stains, front_piece, around, heads, dusty(.3)); lower = over(molded((.0850, .0770, .0560), 13, 1.15, scratches=44, edge=PALE), stains, front_piece, around, heads, *fire(1), *fire(-1), dusty(.3))
small = lambda seed, c=(.200, .190, .172), **kw: coat(c, .90, .40, seed, scratches=8, wear=kw.pop('wear', 1.2), **kw)
steel = lambda seed, c=BLUE, **kw: coat(c, .92, .34, seed, brushed=1, **kw)
hider = over(steel(41, (.250, .240, .222), wear=1.1), sooty(1, 1.68, 1.84, .60))
rod = over(calm(coat((.0420, .0400, .0450), .90, .42, 61, brushed=.15, wear=.8, scratches=10), .55), grooves(1, [-1.60, -1.42, -1.24, -1.06], .0050, .0050, lambda p, n: S(np.abs(n[:, 0]), .8, .95) * (np.abs(p[:, 2] - ROD[1]) < .030)))
pad = over(L('rubber', seed=66, colour=(.0240, .0225, .0225)), grooves(2, [.62 - .040 * i for i in range(17)], .0048, .0065, lambda p, n: S(-n[:, 1], .25, .55) * 1.0, lambda p: 1.2 * p[:, 0] ** 2))
bolt = L('bright', seed=71, light=.80, dirt=.5)
drum = over(small(94, wear=1.1), lambda m, g, k: knurl(m, g, k))
def knurl(m, g, k):
    p, n = g.P[k], g.N[k]; a = np.arctan2(p[:, 2] - .8300, p[:, 1] + .6250); r = np.hypot(p[:, 1] + .6250, p[:, 2] - .8300); w = (1 - S(np.abs(su.frac(a / (2 * np.pi) * 14 + .5) - .5), .12, .26)) * S(r, .0205, .0222); m.h -= (.003 * w).astype(f32); m.c *= (1 - .55 * w)[:, None]
def tip(m, g, k):
    """The front blade's upper end is painted pale, so that the eye finds it."""
    w = S(g.P[k][:, 2], gun.AIM - .024, gun.AIM - .021) * S(-g.N[k][:, 1], -.1, .3); m.c = mix(m.c, WHITE, .85 * w); m.m *= 1 - w; m.r = mix(m.r, .6, w)
WARMTH = coat((.086, .081, .088), .78, .48, 91, wear=1.15)
LOOKS = dict(upper=upper, lower=lower, grip=grip, guard=molded(OLIVE, 22, 1.4, edge=PALE), bar=over(molded((.1050, .0960, .0720), 14, 1.4, edge=PALE), dusty(.3)), siderail=calm(over(coat((.046, .042, .050), .70, .50, 19, wear=1.0), around), .7), teeth=calm(coat(VIOLET, .70, .47, 20, wear=1.1), .8), recess=over(molded((.0520, .0475, .0350), 15, .8, grain=1.6, rough=.70, edge=PALE), dusty(.35)), vent=L('dark', light=1.5),
    rodhouse=over(molded(OLIVE, 18, 1.15, scratches=44, edge=PALE), stains, calib, serial, dusty(.25)),
    rail=calm(coat(GRAY, .74, .47, 31, wear=1.0, handled=[((0, .30, .80), (.08, .5, .02), .25)]), .55), nose=coat((.030, .031, .034), .7, .55, 34, wear=.5), inside=L('dark', light=1.7), portedge=coat((.050, .051, .056), .8, .5, 36), well=L('dark', light=2.0), portframe=steel(37, (.058, .062, .072), wear=1.2, handled=[((.14, .170, .59), (.03, .05, .08), .5)]),
    screw=over(small(81), heads), pushpin=over(small(82, wear=1.0), heads), lever=over(small(84, (.330, .320, .290), wear=1.35), heads), catch=small(85, wear=1.35), release=over(molded((.0420, .0390, .0320), 16, 1.5, rough=.5, edge=PALE), grooves(2, [.208 + .014 * i for i in range(4)], .0026, .0030, lambda p, n: S(np.abs(n[:, 0]), .8, .95))), loop=small(68, (.060, .057, .058), wear=1.0), back=over(molded((.0380, .0345, .0350), 17, 1.3, edge=DIM), around, dusty(.3)), latch=small(87, (.090, .084, .088), wear=1.35), slot=L('dark', light=1.6),
    barrel=steel(43), crown=over(L('cutout', seed=44), sooty(1, 1.55, 1.84, .5)), hider=hider, hiderin=over(coat((.030, .031, .034), .8, .55, 45, wear=.8), sooty(1, 1.6, 1.8, .4)),
    rod=rod, butt=over(molded(COAL, 63, 1.1, scratches=30, edge=DIM), around, heads, dusty(.35)), buttin=over(molded(SOOT, 64, .8, grain=1.6, rough=.7), dusty(.45)), pad=pad,
    foregrip=over(molded((.0820, .0745, .0540), 51, 1.15, scratches=40, edge=PALE), stains, around, dusty(.35)), latch2=over(molded((.0980, .0900, .0680), 57, 1.4, edge=PALE), dusty(.35)), button=over(molded((.0400, .0370, .0290), 58, 1.3, edge=PALE), dusty(.2)), hinge=over(small(52, (.150, .145, .125), wear=1.2), heads),
    sight=over(WARMTH, around), leaf=coat((.112, .106, .113), .85, .46, 92, wear=1.2), drum=drum, pin=small(95), post=over(coat((.055, .056, .060), .8, .55, 96, wear=.7), lambda m, g, k: tip(m, g, k)),
    mag=over(coat(MOSS, .30, .46, 53, wear=1.0, under=(.36, .35, .31), scratches=60), lot, dusty(.2)), magslot=over(L('brass', seed=54, polish=.7, dirt=.9), around), maginside=L('dark', light=2.2), magfoot=over(molded((.0720, .0650, .0480), 55, 1.5, rough=.5, edge=PALE), dusty(.25)), case=L('brass', seed=56, polish=.9, dirt=.3), bullet=L('copper', seed=57, polish=.9, dirt=.3),
    bolt=bolt, boltcut=L('bright', seed=72, light=.35, dirt=1), extractor=small(73, (.16, .16, .165)), charge=coat((.088, .083, .088), .90, .38, 74, wear=1.35, brushed=.5, handled=[((.11, -.85, .735), (.04, .03, .04), .6), ((-.11, -.85, .735), (.04, .03, .04), .7)]), trigger=coat((.082, .080, .076), .88, .38, 76, wear=1.2, handled=[((0, .345, .25), (.05, .05, .05), .5)]))
CAMS = {'close': 0, 'right': ((9, -.05, .16), (0, -.05, .14), 78), 'left': ((-9, -.05, .16), (0, -.05, .14), 78), 'hero': ((5.4, 6.2, 2.3), (0, -.12, .12), 80), 'back34': ((-3.9, -5.6, 2.9), (0, -.15, .20), 72), 'port': ((2.4, 1.5, 1.4), (.05, .38, .50), 70), 'control': ((-2.4, -1.1, 1.0), (0, .10, .36), 68), 'nose': ((1.8, 3.6, 1.0), (0, 1.10, .45), 72), 'closeup': ((-1.75, -2.45, 1.75), (0, -.42, .66), 74), 'sight': ((-1.2, -2.1, 1.75), (0, -.45, .74), 70), 'tail': ((-1.7, -4.0, 1.3), (0, -1.45, .32), 66), 'magb': ((-1.9, 1.2, -.5), (0, .10, -.36), 62),
        'above': ((0, -.1, 9), (0, -.101, 0), 78), 'below': ((3.0, 1.6, -3.0), (0, .2, .0), 60), 'mside': ((9, .0, -.35), (0, .0, -.35), 66)}
CAMS['close'] = CAMS['closeup']
