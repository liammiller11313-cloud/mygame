"""paint.py: what every part of the TacticalShotty is made of. Shared: belt.steel, shot_paint.coated, plastic ... Colours linear, heights in studs.

The colours are the owner's own (ref/TacticalShotty_color_side.png): receiver, barrel and tube in warm gray steel, olive at the receiver's back and brown at the muzzle, a black stock and a black ribbed fore-end with a small blue mark, an ORANGE shell in the port, black sights, a paler nut and clamp on the tube."""
import math, numpy as np, surface as su, marks as mk, belt, far, shot, shot_paint as sp, gun
from belt import dark, L, A, S, V, nz, mix, edgy, sooty, dusty, rubbed, grooves, seams, run_marks, calm, rgb, UP, DOWN, FRONT, BACK, RIGHT, LEFT
from far import sockets
from shot_paint import coated, plastic, rubber, lettered, hull, lathe, tint
from gun import Y, Z, P, W, BORE, TUBE, AIM
f32 = np.float32
at = lambda x, u, v: (x, Y(u), Z(v))
STEEL, OLIVE, BROWN, PALE, BLACK, PLASTIC = rgb(116, 111, 104), rgb(114, 107, 86), rgb(94, 83, 69), rgb(138, 134, 125), rgb(40, 39, 38), rgb(36, 36, 34)
ORANGE, BLUE = (.700, .175, .012), rgb(34, 82, 120)
HANDS = [(at(0, 412, 190), .22), (at(0, 965, 168), .28), (at(0, 560, 198), .10), (at(0, 300, 130), .20), (at(0, 640, 160), .10)]
E = lambda seed, much=.8, to=(.36, .355, .34): edgy(.18, .55, to, .32, much, seed)
def steel(seed, light=1.0, rough=.42, wear=1.0, then=(), c=STEEL, **kw): return coated(seed, tuple(q * light for q in c), 1.0, rough, wear, then, **{**dict(under=(.46, .45, .43), pale=(.265, .255, .238), metal=.68, scratches=44, stain=(.62, .60, .555)), **kw})
def black(seed, light=1.0, rough=.52, wear=1.0, then=(), **kw): return coated(seed, tuple(q * light for q in BLACK), 1.0, rough, wear, then, **{**dict(under=(.24, .235, .23), pale=(.080, .078, .075), metal=.35, scratches=12, dirt=.6), **kw})
def bright(seed, light=1.0, then=(), **kw): return dark(seed, tuple(q * light for q in rgb(178, 174, 166)), .30, 1.0, then=then, **{**dict(matte=.0, plum=.03, rusty=.05, to=(.55, .54, .52), scratches=40, dirt=.55), **kw})
# ── steel ────────────────────────────────────────────────────────────────────
number = lettered([('T 6 11482', (0, 0), .040)], mk.flat(at(-W, 700, 128), LEFT, depth=.02), (.50, .10), None, .0024)
gauge = lettered([('12 GA', (0, 0), .038)], mk.flat(at(W, 700, 137), RIGHT, depth=.02), (.30, .09), None, .0024)
back = lambda p, n: 1 - S(p[:, 1] + .12 * nz(p, 3, 3, 9), Y(560), Y(655))
def smoky(m, g, k):
    """Dark clouds of old oil and heat along the flanks, as they lie on the owner's gun: round the port, behind the front end."""
    p, n = g.P[k], g.N[k]; w = np.exp(-(((p[:, 1] - Y(702)) / .30) ** 2 + ((p[:, 2] - Z(100)) / .115) ** 2)) * S(nz(p, (6, 3, 6), 4, 15), -.45, .55) + .8 * S(p[:, 1], Y(748), Y(770)) * S(nz(p, 7, 4, 16), -.3, .6); m.c = m.c * (1 - .38 * np.clip(w, 0, 1))[:, None]
receiver = steel(11, 1.0, .44, 1.0, [tint(OLIVE, back, .8), smoky, number, gauge, rubbed(at(0, 700, 161), (.12, .16, .03), (.32, .31, .29), .5, .34, 13), rubbed(at(0, 520, 88), (.08, .10, .05), (.30, .285, .25), .45, .36, 14)])
barrel = steel(31, 1.0, .40, 1.0, [tint(BROWN, lambda p, n: S(p[:, 1] + .05 * nz(p, 5, 3, 33), Y(1385), Y(1425))), lathe(.6, .06, 34, (.30, .29, .27)), sooty(1, Y(1428), Y(1451), .6, 35), lettered([('12 GA 3 IN', (0, 0), .036)], (lambda f: (lambda p, n: (lambda u, h, w: (-h, u, w))(*f(p, n))))(mk.rolled((0, Y(830), BORE), FRONT, .067, (-1, 0, .65))), (.40, .09), None, .0024)])
def crossed(m, g, k):
    """The rib's top, cut across so that it does not shine into the eye."""
    p = g.P[k]; c = (1 - S(su.near(p[:, 1], .0240), .0030, .0064)) * S(g.N[k][:, 2], .85, .97); m.h -= (.0016 * c).astype(f32); m.c *= (1 - .45 * c)[:, None]; m.r = mix(m.r, .74, c)
tube = steel(41, .98, .40, 1.0, [lathe(.6, .05, 42, (.30, .29, .27)), run_marks(1, Y(776), Y(870), UP, .30, 43), run_marks(1, Y(776), Y(870), LEFT, .30, 44)])
def knurl(u0, u1, r, n, look):
    """Cuts along a round part, for the fingers."""
    def f(g, k):
        m = look(g, k); p, nn = g.P[k], g.N[k]; t = np.arctan2(p[:, 0], p[:, 2] - TUBE); w = (1 - S(np.abs(su.frac(t / (2 * np.pi) * n) - .5) * 2, .15, .5)) * (np.abs(nn[:, 1]) < .4) * S(p[:, 1], Y(u0), Y(u0 + 1)) * (1 - S(p[:, 1], Y(u1 - 1), Y(u1))) * (np.hypot(p[:, 0], p[:, 2] - TUBE) > r); m.h -= (.0036 * w).astype(f32); m.c = m.c * (1 - .55 * w)[:, None]; return m
    f.colour = look.colour; return f
nut = knurl(1152, 1175, .07, 34, steel(45, 1.0, .38, 1.1, [E(46)], c=PALE)); cap = knurl(1454.5, 1461, .05, 30, black(47, 1.1, then=[E(48, .6)]))
SOCK = [(at(q * (W + .0065), u, v), (q, 0, 0), .0290, 'hex', 15 * q) for q in (1, -1) for u, v in gun.PIN] + [(at(q * (float(gun.wide(Y(66), Z(166))) + .0065), 66, 166), (q, 0, 0), .0195, 'slot', 35 * q) for q in (1, -1)] + [(at(q * .1025, 1116, 143), (q, 0, 0), .0170, 'slot', 60) for q in (1, -1)] + [(at(q * .0880, 1385, v), (q, 0, 0), .0175, 'slot', 25 + v) for q in (1, -1) for v in (98.5, 144.5)]
pin = black(51, .95, .46, 1.1, [E(52, .8), sockets(SOCK)]); screw = bright(53, .95, [E(54, .6), sockets(SOCK)], scratches=0)
def red(g, k): m = su.sheet(g, k, 73, (.420, .024, .016), .5, .3, .4, 4); return m
red.colour = (.42, .024, .016)
# ── plastic ──────────────────────────────────────────────────────────────────
stock = plastic(81, PLASTIC, 1.0, .52, grain=.7, pebble=170)
def pad(m, g, k):
    p, n = g.P[k], g.N[k]; w = S(-n[:, 1], .70, .88) * (np.abs(p[:, 0]) < .080) * S(p[:, 2], Z(302), Z(299)) * (1 - S(p[:, 2], Z(165), Z(162))); s = su.near(p[:, 2], .0300) / .0150; c = (1 - S(s, .22, .42)) * w; m.h -= (.0055 * c).astype(f32); m.c = m.c * (1 - .60 * c)[:, None]
tops = lambda much=.55: (lambda m, g, k: (lambda e: setattr(m, 'c', mix(m.c, m.c * 1.7 + .008, much * e)))(S(g.halo[k] + .15 * nz(g.P[k], 24, 3, 96), .10, .5)))
def between(m, g, k):
    """Dirt in the valleys between the ribs."""
    p, n = g.P[k], g.N[k]; t = np.abs(su.frac((p[:, 1] - Y(gun.RIB0)) / (gun.RIBP * gun.K) + .5) - .5) * gun.RIBP * gun.K; w = S(t, .0195, .0225) * S(p[:, 1], Y(826), Y(832)) * (1 - S(p[:, 1], Y(1088), Y(1094))) * S(p[:, 2], Z(119), Z(127)) * (np.abs(p[:, 0]) > .06); m.c = m.c * (1 - .50 * w)[:, None]; m.r = mix(m.r, .75, .5 * w)
fore = plastic(91, PLASTIC, .98, .55, grain=.40, then=[between, rubbed(at(0, 960, 168), (.10, .30, .04), (.080, .078, .074), .5, .42, 92)], much=.7)
ribp = plastic(94, PLASTIC, 1.22, .50, [tops(.8)], grain=.40, much=.75)
blue = coated(97, BLUE, .82, .46, .6, under=(.105, .125, .14), pale=(.030, .105, .195), metal=.05, scratches=8, dirt=.25)
def orange(seed, z):
    f0 = hull(seed, ORANGE, 40, z)
    def f(g, k): m = f0(g, k); p = g.P[k]; m.c = mix(m.c, A(ORANGE) * .55, .30 * S(nz(p, 14, 4, seed + 5), .1, .8)); return m
    f.colour = ORANGE; return f
def tip(look):
    """The front post's top: pale paint, so that the eye finds it before a dark wall."""
    def f(g, k): m = look(g, k); p, n = g.P[k], g.N[k]; w = S(p[:, 2], Z(70.2), Z(69.4)) * (.80 + .3 * nz(p, 60, 2, 141)); m.c = mix(m.c, (.82, .80, .70), np.clip(w, 0, 1)); m.r = mix(m.r, .6, w); m.m *= 1 - w; return m
    f.colour = look.colour; return f
railp = calm(black(21, 1.25, .48, 1.1, [E(22, .8)]), .8); railp.colour = BLACK
LOOKS = dict(receiver=receiver, rail=railp, cutedge=steel(24, 1.15, .36, 1.2, [E(25, .7, (.50, .49, .46))]), inside=dark(26, rgb(112, 107, 100), .50, .4, dirt=.15, metal=.4, matte=.4), pin=pin, slot=L('dark'), tguard=black(61, 1.0, .50, 1.1, [E(62, .6), rubbed(at(0, 562, 199.5), (.05, .10, .015), (.13, .128, .124), .7, .38, 63)]), button=steel(29, .6, then=E(30)), redring=red, lever=black(64, 1.3, then=[E(65, .9)]), lifter=bright(66, .85),
    tube=tube, cap=cap, nut=nut, clamp=black(49, .62, then=[E(50, .7)]), screw=screw, steelclamp=steel(55, 1.05, .40, 1.2, [E(56)]), barrel=barrel, crown=bright(36, .55, then=[sooty(1, Y(1440), Y(1450), .6, 37)]), breech=bright(38, .8), rib=steel(39, 1.02, .46, .9, [crossed]), post=steel(40, .72, c=BROWN),
    stock=stock, pad=rubber(82, then=[pad]), spacer=rubber(83, (.008, .008, .008)), palescrew=screw, padscrew=dark(71, rgb(72, 70, 68), .36, 1.0, scratches=0, metal=.9, then=[E(72, .6)]), pump=fore, pumpend=plastic(93, PLASTIC, .6), pumprib=ribp, blue=blue, block=black(98, .9, then=[E(99, .5)]), sleeve=steel(100, .9), steelplate=steel(57, 1.0, .40, 1.1, [E(58)], c=PALE), bar=steel(59, .85, then=[run_marks(1, Y(690), Y(815), RIGHT, .5, 60), run_marks(1, Y(690), Y(815), LEFT, .5, 60)]),
    sightbase=black(101, 1.1, then=E(102, .8)), ear=black(103, 1.05, .50, 1.1, [E(104, .8)]), ring=black(105, .80, .60, .8), ringin=L('dark', light=.7), knob=black(106, 1.3, then=[E(107, .8)]), fbase=black(111, 1.1, then=[E(112, .7)]), fear=black(113, .95, then=[E(114, .45)]), post_=tip(black(115, .8, .62, .5)),
    bolt=bright(121, .92, then=[run_marks(1, Y(616), Y(755), RIGHT, .45, 122)]), extractor=steel(125, .8, .34, then=E(126)), orange=orange(131, float(Z(99.6))), hull=orange(133, TUBE), brass=L('brass', seed=134, polish=.95), primer=L('copper', seed=135, polish=.8), trigger=steel(129, .9, .34, then=E(130)))
