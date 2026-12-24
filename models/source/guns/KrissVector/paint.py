"""paint.py: what every part of the KrissVector is made of: black plastic in two shades, gray aluminum, and blue-gray steel, so that its shape reads. Colours linear, heights in studs."""
import math, numpy as np, surface as su, marks as mk, gun
from gun import A, WU, WL, B, MUZ, SAFE, SEL, MD, MW, D, F, mag_at, PORT
from poly import coat, molded, over, heads, around, pips, grooves, dusty, sooty, calm, words, blob, tell, S, nz, mix, f32
L = su.look; LEFT, RIGHT, UP, BACK, FRONT = (-1, 0, 0), (1, 0, 0), (0, 0, 1), (0, -1, 0), (0, 1, 0)
BROWN, GREEN, COAL, STEEL, ALU = (.0700, .0590, .0525), (.0385, .0475, .0415), (.0350, .0338, .0302), (.235, .232, .222), (.105, .096, .088)          # after the owner's colour picture: brown-gray above, blue-green gray below
PALE = (.205, .195, .178); POLE = (.175, .190, .176)          # how plastic scuffs: brown and green
BLACK_ = (.010, .0095, .009)
DULL = (.36, .35, .32)
WHITE, RED = (.62, .61, .56), (.64, .035, .022)
HANDS = [((0, 0, -.02), .20), ((0, 1.60, .10), .24), ((-.14, .640, .06), .09)]
ALONE = ('Bolt', 'Mag', 'Charge', 'Trigger', 'Stock')

# ── what is written on it ────────────────────────────────────────────────────
face = lambda s, y, z, w=WU, d=.005: mk.flat((s * w, y, z), (s, 0, 0), depth=d)
def dots(s, items, colour):
    """Small painted marks round an axle, as they lie along the gun: (y, z, radius)."""
    cv = mk.Canvas(-.14, .14, -.12, .12, 1800); [cv.dot((q[0] * s, q[1]), q[2]) for q in items]; return cv
def at_axle(s, c, items, colour): return mk.painted(dots(s, items, colour), face(s, *c), colour, .10)
safe = [f for s in (1, -1) for f in (at_axle(s, SAFE, [(0, .0520, .0140)], WHITE), at_axle(s, SAFE, [(.1230, 0, .0140)], RED))]
sel = mk.Canvas(-.14, .14, -.12, .12, 1800); mk.text(sel, '1', (0, .0560), .0310, middle=True, w=.0042, unsteady=0); mk.text(sel, '2', (.0540, .0470), .0310, middle=True, w=.0042, unsteady=0)
auto = mk.Canvas(-.14, .14, -.12, .12, 1800); mk.text(auto, 'A', (.1000, 0), .0330, middle=True, w=.0044, unsteady=0)
marks = [*safe, mk.painted(sel, face(-1, *SEL), WHITE, .10), mk.painted(auto, face(-1, *SEL), RED, .10)]
calib = words([('45 AUTO', (0, 0), .0400)], face(-1, .760, .4115, WU - .0065), DULL, .4); serial = words([('SN 003107', (0, 0), .0400)], face(1, .560, .4115, WU - .0065), DULL, .5)

# ── skins ────────────────────────────────────────────────────────────────────
def tone(a, b, where, line=None):
    """One shell in two colours: what is `where` turns from a to b, with a dark joint along `line`."""
    k_ = (np.asarray(b) / np.asarray(a)).astype(f32)
    def f(m, g, k):
        p = g.P[k]; w = S(where(p), -.0012, .0012).astype(f32); m.c = mix(m.c, m.c * k_, w)
        if line is not None: t = ((1 - S(np.abs(where(p)), .0022, .0050)) * line(p)).astype(f32); e = ((1 - S(np.abs(np.abs(where(p)) - .0075), .0012, .0040)) * line(p)).astype(f32); m.c = mix(m.c, BLACK_, .9 * t); m.h -= .005 * t; m.r = mix(m.r, .85, t); m.c = mix(m.c, PALE, .30 * e)
    return f
frame_line = lambda p: ((.387 + (p[:, 2] + .45) * .294) - p[:, 1]) * .96          # behind it the frame runs down to the chin
def cheeks(p, n):
    """Along the grip, across it, on its two sides."""
    a = A(-.33, -.944); u = p[:, 1] * a[0] + p[:, 2] * a[1]; v = p[:, 1] * -a[1] + p[:, 2] * a[0]; return v, u, S(np.abs(n[:, 0]), .55, .75)
bow = lambda u: .045 * np.sin(np.clip((u + .30) / .55, 0, 1) * np.pi)
field = lambda v, u: S(u, -.150, -.138) * (1 - S(u, .212, .224)) * S(v, -.072 + .02 * S(u, -.10, .1), -.062 + .02 * S(u, -.10, .1)) * (1 - S(v, .112, .122))
def straps(m, g, k):
    """Bars across the grip's back and front."""
    p, n = g.P[k], g.N[k]; v, u, _ = cheeks(p, n); w = S(np.abs(n[:, 1]), .62, .82) * (np.abs(p[:, 0]) < .070) * S(u, -.13, -.12) * (1 - S(u, .205, .215)); t = 1 - S(su.near(u, .0230), .0022, .0052); w = (w * t).astype(f32); m.h -= .0038 * w; m.c *= (1 - .55 * w)[:, None]
grip = over(molded(BROWN, 21, 1.0, scratches=10, polish=.7, edge=PALE), pips(cheeks, field, .0175, .0050, .0020, 1.25), straps, dusty(.25))
upper = over(molded(BROWN, 11, 1.0, scratches=34, edge=PALE), tone(BROWN, GREEN, lambda p: np.minimum(.3030 - p[:, 2], (p[:, 1] - .99) * 1.0), lambda p: 1.0 * (np.abs(p[:, 0]) > .12)), around, heads, *marks, grooves(2, [.4985], .0022, .0022, lambda p, n: S(np.abs(n[:, 0]), .8, .95)), dusty(.25))
thin = lambda p, n: ((p[:, 1:] - np.asarray(mag_at(0, 0, 0)[1:], f32)) @ np.asarray(D, f32) > -.30) * ((p[:, 1:] - np.asarray(mag_at(0, 0, 0)[1:], f32)) @ np.asarray(F, f32) > MD - .03) * 1.0                 # the wall in front of the magazine is thin: it must not look scraped all over
def inner(m, g, k):
    """The lower shell's top lies inside, under the open port: dark there, not green."""
    p = g.P[k]; w = (S(p[:, 2], .280, .288) * (1 - S(np.abs(p[:, 0]), .102, .108)) * S(p[:, 1], .62, .64) * S(g.N[k][:, 2], .5, .8)).astype(f32); m.c = mix(m.c, (.020, .0195, .019), w); m.r = mix(m.r, .7, w)
lower = over(calm(molded(GREEN, 13, 1.1, scratches=34, edge=POLE), .15, thin), tone(GREEN, BROWN, frame_line, lambda p: 1.0 * (p[:, 2] < .29)), around, dusty(.35), inner)
rail = calm(coat(ALU, .72, .48, 31, wear=1.0, handled=[((0, 1.25, .553), (.08, .5, .02), .25)]), .55)
def rings(m, g, k):
    """Two cut grooves round the thick ring, a knurl between them."""
    p = g.P[k]; r = np.hypot(p[:, 0], p[:, 2] - B); a = np.arctan2(p[:, 2] - B, p[:, 0]); on = (r > .074); w = np.max([1 - S(np.abs(p[:, 1] - y), .0032, .0058) for y in (2.060, 2.116)], 0) * on; m.h -= (.006 * w).astype(f32); m.c *= (1 - .75 * w)[:, None]; m.r = mix(m.r, .7, w)
    q = on * S(p[:, 1], 2.066, 2.069) * (1 - S(p[:, 1], 2.107, 2.110)); t = 1 - S(np.abs(su.frac(a / (2 * np.pi) * 36 + .5) - .5), .10, .24); m.h -= (.0022 * q * t).astype(f32); m.c *= (1 - .5 * q * t)[:, None]
hider = over(coat(STEEL, .90, .40, 41, brushed=1, wear=1.1), rings, sooty(1, 2.20, 2.33, .65))
barrel = over(coat(STEEL, .92, .36, 43, brushed=1, along=(1, 0, 0)), sooty(1, 1.95, 1.80, .30))
def holes(m, g, k):
    """Behind on the magazine: windows with the brass of the next round in them, a number beside each."""
    p, n = g.P[k], g.N[k]; q = p[:, 1:] - np.asarray(mag_at(0, -MD, 0)[1:], f32); a = q @ np.asarray(D, f32); w = S(n[:, 1:] @ -np.asarray(F, f32), .8, .95)
    for i in range(6):
        c = .130 + .100 * i; d = np.hypot(p[:, 0] - .034, a - c); hole = (1 - S(d, .0135, .0155)) * w; brass = (1 - S(d, .0085, .0110)) * w; ring = S(d, .0145, .0165) * (1 - S(d, .0185, .0215)) * w; m.c = mix(m.c, BLACK_, hole); m.c = mix(m.c, (.50, .32, .11), .85 * brass * S(-(p[:, 0] - .034) * 40 + (a - c) * 25, -1.1, .6)); m.m = np.maximum(m.m, .9 * brass); m.r = mix(m.r, .35, brass); m.h -= (.004 * hole).astype(f32); m.c = mix(m.c, m.c * 1.8 + .02, .5 * ring)
def tip(m, g, k):
    """The front post's end is painted pale, so that the eye finds it."""
    w = S(g.P[k][:, 2], gun.AIM - .026, gun.AIM - .023); m.c = mix(m.c, WHITE, .85 * w); m.m *= 1 - w; m.r = mix(m.r, .6, w)
count = words([(str(5 + 5 * i), (-.024, -(.130 + .100 * i)), .0310) for i in range(6)], mk.flat(mag_at(0, -MD, 0), tuple(A(0, *(-F))), tuple(A(0, *(-D))), depth=.004), DULL, .35, size=(.2, 1.6))
def stamp_(m, g, k):
    """A pressed square near the magazine's foot, with the number of rounds in it."""
    p, n = g.P[k], g.N[k]; q = p[:, 1:] - np.asarray(mag_at(0, 0, .560)[1:], f32); a, f = q @ np.asarray(D, f32), q @ np.asarray(F, f32); e = np.maximum(np.maximum(np.abs(a), np.abs(f)) - .062, (np.abs(a) + np.abs(f)) * .7071 - .072); w = (S(np.abs(n[:, 0]), .8, .95) * (1 - S(np.abs(e), .0018, .0050))).astype(f32); m.h -= .003 * w; m.c *= (1 - .55 * w)[:, None]; m.r = mix(m.r, .8, .5 * w); x = (S(np.abs(n[:, 0]), .8, .95) * (1 - S(np.abs(e + .0075), .001, .004))).astype(f32); m.c = mix(m.c, m.c * 1.9 + .02, .5 * x)
rounds = words([('30', (0, 0), .0520)], mk.flat(mag_at(-MW, 0, .560), LEFT, tuple(A(0, *(-D))), depth=.004), DULL, .5); rounds2 = words([('30', (0, 0), .0520)], mk.flat(mag_at(MW, 0, .560), RIGHT, tuple(A(0, *(-D))), depth=.004), DULL, .5)
mag = over(molded(COAL, 51, 1.1, rough=.50, scratches=60, edge=PALE), holes, count, stamp_, rounds, rounds2, dusty(.25))
small = lambda seed, c=(.215, .212, .200), **kw: coat(c, .88, .42, seed, scratches=8, wear=kw.pop('wear', 1.2), **kw)
arm = over(molded((.0590, .0500, .0448), 61, 1.1, scratches=34, edge=PALE), grooves(1, [-1.470], .0001, 0), dusty(.35)); pads = [(-.36 + .040 * i) for i in range(16)]
pad = over(L('rubber', seed=66, colour=(.0185, .0180, .0172)), grooves(2, pads, .0048, .0065, lambda p, n: S(-n[:, 1], .25, .55) * 1.0, lambda p: 1.6 * p[:, 0] ** 2))
hinge = over(coat((.082, .073, .067), .80, .47, 63, wear=1.1, handled=[((0, -.20, .556), (.10, .16, .02), .55)]), heads, dusty(.2))
bolt = over(L('bright', seed=71, light=.55, dirt=.5), grooves(1, [1.02, 1.04, 1.06], .0030, .003, lambda p, n: S(n[:, 0], .8, .95) * S(p[:, 2], .432, .436)))
LOOKS = dict(upper=upper, lower=lower, collar=over(molded(GREEN, 17, 1.4, edge=POLE), dusty(.3)), grip=grip, guard=molded(BROWN, 22, 1.4, edge=PALE), plug=over(molded(BROWN, 23), around, heads), panel=over(molded((.0245, .0300, .0265), 14, 1.5, grain=1.6, rough=.70, edge=POLE), around, dusty(.4)), siderail=calm(molded((.0300, .0360, .0320), 18, 1.0, edge=POLE), .6), blocks=calm(molded((.1050, .1130, .1040), 18, 1.0, edge=(.30, .31, .29), scratches=40), .8), finbase=calm(molded((.0480, .0560, .0500), 19, 1.0, edge=POLE), .6), recess=over(molded((.0420, .0355, .0318), 15, .8, grain=1.6, rough=.70, edge=PALE), calib, serial, dusty(.4)),
    shoulder=coat(ALU, .72, .50, 32), rail=rail, nosering=over(coat(ALU, .75, .46, 33, wear=1.1), around, sooty(1, 1.80, 1.90, .25)), nose=coat((.030, .032, .036), .7, .55, 34, wear=.5), tunnel=coat((.024, .025, .028), .5, .60, 35, wear=.4), inside=L('dark', light=1.7), portedge=coat((.050, .052, .058), .7, .5, 36), slot=L('dark', light=1.6), well=L('dark', light=2.0),
    portframe=coat(ALU, .75, .45, 37, wear=1.2, handled=[((.14, .990, .40), (.03, .05, .09), .5)]), hinge=hinge, hinge2=hinge, hingein=over(coat((.034, .030, .028), .8, .55, 64, wear=.5), around, dusty(.3)), screw=over(small(81), heads), pushpin=over(small(82, wear=1.0), heads), pin=small(83), lever=over(small(84, (.200, .196, .186), wear=1.35), heads), fence=molded(GREEN, 16, 1.2, edge=POLE), catch=over(small(85, (.165, .176, .166), wear=1.3), grooves(2, [.180, .197, .214, .231, .248], .0028, .003, lambda p, n: S(-n[:, 0], .8, .95) * (p[:, 1] > 1.052) * (p[:, 1] < 1.154))), button=over(small(86, (.165, .176, .166), wear=1.3), heads),
    barrel=barrel, crown=over(L('cutout', seed=44), sooty(1, 2.0, 2.33, .5)), hider=hider, hiderin=over(coat((.030, .031, .034), .8, .55, 45, wear=.8), sooty(1, 2.10, 2.30, .4)), nut=small(46, STEEL),
    arm=arm, armin=over(molded((.0270, .0232, .0210), 62, .8, grain=1.5, rough=.7), dusty(.4)), bar=molded((.0520, .0445, .0400), 65, 1.3, edge=PALE), butt=over(molded((.0370, .0345, .0325), 67, 1.2, edge=PALE), around, dusty(.3)), pad=pad, loop=small(68, wear=1.3),
    sight=over(coat((.098, .096, .092), .78, .48, 91, wear=1.1), around), leaf=coat((.112, .110, .105), .85, .46, 92, wear=1.2), peep=coat((.030, .031, .034), .8, .6, 93, wear=.7), knob=small(94), post=over(coat((.055, .056, .060), .8, .55, 95, wear=.7), lambda m, g, k: tip(m, g, k)),
    mag=mag, maginside=L('dark', light=2.2), magfoot=over(molded(COAL, 53, 1.4, edge=PALE), dusty(.3)), case=L('brass', seed=54, polish=.9, dirt=.3), bullet=L('copper', seed=55, polish=.9, dirt=.3),
    bolt=bolt, boltcut=L('bright', seed=72, light=.35, dirt=1), extractor=small(73, (.16, .16, .165)), charge=small(74, STEEL, wear=1.3), handle=over(coat(STEEL, .88, .40, 75, wear=1.4, handled=[((-.17, 1.27, .418), (.05, .05, .05), .6)]), grooves(1, [1.262 + .017 * i for i in range(4)], .0028, .0035, lambda p, n: 1.0 * (np.abs(n[:, 1]) < .7))), trigger=coat((.105, .102, .098), .88, .38, 76, wear=1.2, handled=[((0, .330, .225), (.05, .05, .05), .5)]))
CAMS = {'close': 0, 'right': ((9, .4, -.10), (0, .4, -.18), 78), 'left': ((-9, .4, -.10), (0, .4, -.18), 78), 'hero': ((5.4, 6.4, 2.0), (0, .26, -.22), 75), 'back34': ((-3.9, -5.4, 2.8), (0, .2, -.12), 72), 'port': ((2.6, 2.2, 1.0), (.05, 1.15, .28), 70), 'control': ((-2.4, -.35, 1.0), (0, .42, .18), 68), 'nose': ((1.7, 3.9, .75), (0, 1.75, .26), 72), 'closeup': ((-2.45, -1.65, 1.55), (0, .20, .40), 72), 'sight': ((-1.1, -1.5, 1.35), (0, .15, .56), 70), 'tail': ((-1.7, -3.6, 1.2), (0, -1.15, .10), 66), 'magb': ((-1.6, -1.6, -.3), (0, .72, -.62), 70),
        'above': ((0, .15, 9), (0, .149, 0), 78), 'below': ((3.0, 1.6, -3.2), (0, .8, -.4), 60), 'mside': ((9, .6, -.5), (0, .6, -.5), 66)}
CAMS['close'] = CAMS['closeup']
