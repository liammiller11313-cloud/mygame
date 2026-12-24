"""paint.py: what every part of the M1014 is made of. Shared: belt.steel, shot_paint.coated, plastic ... Colours linear, heights in studs.

The colours are the owner's own (ref/M1014_color_side.png): a receiver and its rail in warm bronze gray, a light ring sight, a black-green handguard, a black stock with a blacker grip, a barrel that goes from warm gray at the receiver to a dull wine red at the muzzle, a gray tube with a perforated black clamp, a bright bolt."""
import math, numpy as np, surface as su, marks as mk, belt, far, shot, shot_paint as sp, gun
from belt import dark, L, A, S, V, nz, mix, edgy, sooty, dusty, rubbed, grooves, seams, run_marks, calm, rgb, UP, DOWN, FRONT, BACK, RIGHT, LEFT
from shot_paint import coated, plastic, rubber, lettered, hull, lathe, tint
from gun import Y, Z, P, W, BORE, TUBE, AIM
f32 = np.float32
at = lambda x, u, v: (x, Y(u), Z(v))
BRONZE, GREEN, STOCK, GRIP, WINE, WARM, GUN, BLACK = rgb(108, 99, 90), rgb(38, 41, 35), rgb(50, 48, 46), rgb(28, 27, 26), rgb(90, 62, 60), rgb(102, 86, 76), rgb(86, 81, 78), rgb(44, 43, 42)
HANDS = [((0, 0, 0), .22), (at(0, 930, 168), .30), (at(.20, 720, 104), .08), (at(0, 200, 140), .20), (at(.11, 699, 130), .07), (at(0, 548, 195), .10)]
# ── the receiver ─────────────────────────────────────────────────────────────
number = lettered([('M 1014', (0, .026), .040), ('A 21 0647', (0, -.026), .036)], mk.flat(at(-W, 672, 122), LEFT, depth=.02), (.50, .13), (.30, .28, .255), worn=.45)
gauge = lettered([('12 GA', (0, 0), .038)], mk.flat(at(W, 578, 139), RIGHT, depth=.02), (.30, .09), None, .0024)
def flank(m, g, k):
    """The long line where the flat sides end and the round back begins, cut along both."""
    p, n = g.P[k], g.N[k]; w = (1 - S(np.abs(p[:, 2] - Z(101.2)), .0016, .0042)) * (np.abs(n[:, 0]) > .7) * S(p[:, 1], Y(505), Y(512)) * (1 - S(p[:, 1], Y(752), Y(756))); m.h -= (.0030 * w).astype(f32); m.c = m.c * (1 - .55 * w)[:, None]; e = np.clip(1 - np.abs(p[:, 2] - Z(101.2) - .0062) / .0030, 0, 1) * (w >= 0) * (np.abs(n[:, 0]) > .7) * S(p[:, 1], Y(505), Y(512)) * (1 - S(p[:, 1], Y(752), Y(756))); m.c = mix(m.c, (.30, .28, .25), .35 * e)
receiver = coated(11, BRONZE, 1.0, .50, 1.0, [number, gauge, flank, rubbed(at(W, 712, 124), (.05, .09, .05), (.26, .245, .225), .55, .34, 12), rubbed(at(0, 640, 157), (.12, .16, .03), (.24, .23, .21), .5, .36, 13)])
railp = calm(coated(21, rgb(118, 110, 101), 1.0, .50, 1.1), .75); railp.colour = BRONZE
# ── black and gray metal ─────────────────────────────────────────────────────
E = lambda seed, much=.8, to=(.30, .295, .285): edgy(.18, .55, to, .32, much, seed)
def black(seed, light=1.0, rough=.50, wear=1.0, then=(), **kw): return coated(seed, tuple(q * light for q in BLACK), 1.0, rough, wear, then, **{**dict(under=(.24, .235, .23), pale=(.085, .083, .080), metal=.35, scratches=14, dirt=.6), **kw})
def gray(seed, light=1.0, rough=.44, wear=1.0, then=(), **kw): return coated(seed, tuple(q * light for q in GUN), 1.0, rough, wear, then, **{**dict(under=(.38, .37, .36), pale=(.17, .165, .16), metal=.65, scratches=40), **kw})
def bright(seed, light=1.0, then=(), **kw): return dark(seed, tuple(q * light for q in rgb(178, 174, 166)), .30, 1.0, then=then, **{**dict(matte=.0, plum=.03, rusty=.05, to=(.55, .54, .52), scratches=40, dirt=.55), **kw})
wine = lambda p, n: S(p[:, 1] + .10 * nz(p, 3, 3, 33), Y(960), Y(1130))
def darkend(m, g, k):
    """The barrel's very end is black on the owner's gun."""
    w = S(g.P[k][:, 1], Y(1400.6), Y(1401.4)); m.c = mix(m.c, m.c * .42, w); m.r = mix(m.r, .5, w)
barrel = coated(31, WARM, 1.0, .46, .9, [tint(WINE, wine), lathe(.6, .05, 34, (.20, .16, .15)), sooty(1, Y(1385), Y(1410), .75, 35), tint(rgb(70, 66, 64), lambda p, n: S(p[:, 1], Y(1400.6), Y(1401.4)), 1.0), darkend, lettered([('12 GA 3 IN', (0, 0), .036)], (lambda f: (lambda p, n: (lambda u, h, w: (-h, u, w))(*f(p, n))))(mk.rolled((0, Y(850), BORE), FRONT, .083, (-1, 0, .25))), (.40, .09), (.24, .21, .19), worn=.5)], under=(.36, .33, .31), pale=(.200, .165, .150), metal=.62, scratches=46)
tube = gray(41, 1.0, .44, 1.0, [lathe(.55, .05, 42), run_marks(1, Y(1184), Y(1254), UP, .25, 43)])
def cap(g, k):
    m = _cap(g, k); p, n = g.P[k], g.N[k]; t = np.arctan2(p[:, 0], p[:, 2] - TUBE); w = (1 - S(np.abs(su.frac(t / (2 * np.pi) * 30) - .5) * 2, .15, .5)) * (np.abs(n[:, 1]) < .4) * S(p[:, 1], Y(1397.5), Y(1398.5)) * (1 - S(p[:, 1], Y(1405.5), Y(1406.5))); m.h -= (.0040 * w).astype(f32); m.c = m.c * (1 - .6 * w)[:, None]; return m
_cap = black(44, 1.1, then=[E(45, .6)]); cap.colour = BLACK
clamp = black(51, 1.0, .52, 1.1, [E(52, .55)]); 
def peek(g, k):
    """The bare tube as it shines through the clamp's holes: pale, a little shade round each."""
    p = g.P[k]; m = su.Mat(len(k), rgb(176, 171, 162), .35, .45); m.c = m.c * (1 + .10 * nz(p, 60, 3, 53))[:, None]; m.c = mix(m.c, m.c * .55, S(.62 - g.ao2[k], .0, .45)); return m
peek.colour = rgb(176, 171, 162)
tguard = plastic(61, rgb(34, 33, 32), 1.0, .56, [rubbed(at(0, 552, 198.5), (.05, .11, .015), (.10, .098, .094), .6, .42, 62)])
screw = dark(71, rgb(72, 70, 68), .36, 1.0, scratches=0, plum=.1, rusty=.25, metal=.9, then=[E(72, .6)])
def red(g, k): m = su.sheet(g, k, 73, (.420, .024, .016), .5, .3, .4, 4); return m
red.colour = (.42, .024, .016)
# ── plastic ──────────────────────────────────────────────────────────────────
def grip_where(p, n):
    """Where the blacker, rougher skin of the grip lies: from its foot up into the fold behind the hand, a clean line round it."""
    u, v = p[:, 1] / gun.K + gun.U0, gun.V0 - p[:, 2] / gun.K; line = np.interp(u, [355, 368, 381, 400, 418, 436, 452, 462, 480, 506], [420, 235, 181, 160, 156, 157, 165, 188, 196, 196]); return (v - line) * gun.K
def grip(m, g, k):
    p, n = g.P[k], g.N[k]; d = grip_where(p, n); w = S(d, -.002, .002); m.c = mix(m.c, m.c * .50, w); lip = 1 - S(np.abs(d), .0020, .0048); m.h -= (.0040 * lip).astype(f32); m.c = m.c * (1 - .72 * lip)[:, None]
    # fields of small points on both sides and down the back, for a wet hand
    u, v = p[:, 1] / gun.K + gun.U0, gun.V0 - p[:, 2] / gun.K; ax = (v - 200) * .36 + (u - 465); inside = S(v, 203, 206) * (1 - S(v, 279, 282)) * (1 - S(np.abs(ax), 25, 28)) * S(np.abs(n[:, 0]), .45, .62); pt = .0185; a, b = p[:, 1] + .36 * p[:, 2], p[:, 2]; row = np.floor(b / (pt * .866)); aa = a + (row % 2) * pt / 2; e = np.hypot(aa - (np.floor(aa / pt) + .5) * pt, b - (row + .5) * pt * .866); dot = (1 - S(e, .0036, .0074)) * inside; rim = (1 - S(np.abs(inside - .5), .25, .5))
    m.h += (.0036 * (dot - .4 * inside)).astype(f32); m.c = m.c * (1 - .30 * inside * (1 - dot))[:, None]; m.c = mix(m.c, m.c * 1.8 + .010, .60 * dot); m.c = m.c * (1 - .45 * rim)[:, None]
    # the shoulder of the grip below the receiver has been rubbed to a warm brown
    b_ = np.exp(-(((u - 477) / 15) ** 2 + ((v - 177) / 15) ** 2)) * (np.abs(n[:, 0]) > .5); m.c = mix(m.c, rgb(92, 74, 64), np.clip(b_ * (.62 + .55 * nz(p, 22, 4, 88)), 0, .8)); m.r = mix(m.r, .42, .5 * b_)
sock = plastic(81, STOCK, 1.05, .58, [grip], pebble=150)
def pad(m, g, k):
    """Fine grooves across the rubber's back, so that it stays on a shoulder."""
    p, n = g.P[k], g.N[k]; w = S(-n[:, 1], .70, .88) * (np.abs(p[:, 0]) < .088) * S(p[:, 2], Z(309), Z(306)) * (1 - S(p[:, 2], Z(168), Z(165))); s = su.near(p[:, 2], .0300) / .0150; c = (1 - S(s, .22, .42)) * w; m.h -= (.0055 * c).astype(f32); m.c = m.c * (1 - .60 * c)[:, None]
def ribs(m, g, k):
    """Dirt in the grooves between the long ribs, their backs rubbed by a palm."""
    p = g.P[k]; d = np.min([np.hypot(np.abs(p[:, 0]) - x, p[:, 2] - z) for x, z in gun.GROOVE], 0); on = S(p[:, 1], Y(820), Y(827)) * (1 - S(p[:, 1], Y(1040), Y(1047))); w = (1 - S(d, .0030, .0085)) * on; m.c = m.c * (1 - .72 * w)[:, None]; m.r = mix(m.r, .8, .6 * w); m.h -= (.0030 * w).astype(f32); m.c = mix(m.c, m.c * 1.45 + .006, .55 * S(d, .0085, .0125) * (1 - S(d, .0125, .0200)) * on)
handguard = plastic(91, GREEN, 1.05, .56, grain=.45, then= [rubbed(at(0, 930, 167), (.10, .30, .05), (.075, .080, .068), .5, .42, 92), ribs], to=(.125, .130, .112), much=.7)
LOOKS = dict(receiver=receiver, rail=railp, stop=black(22, .95, then=E(23, .8)), cutedge=coated(24, rgb(128, 120, 110), 1.0, .42, 1.2, E(25, .6)), inside=dark(26, rgb(112, 107, 100), .50, .4, dirt=.15, metal=.4, matte=.4), pinhole=L('dark', light=1.4), pin=gray(27, .85, then=E(28)), button=gray(29, .70, .38, then=E(30)), tguard=tguard, redring=red, lever=black(63, 1.2, then=[E(64, .9), grooves(1, [Y(q) for q in (632.5, 636, 639.5, 643, 646.5)], .0026, .0030, .7)]), lifter=bright(65, .85, along=FRONT),
    tube=tube, cap=cap, clamp=clamp, peek=peek, screw=screw, wire=gray(74, 1.0, .36, then=E(75)), barrel=barrel, crown=bright(36, .55, then=[sooty(1, Y(1400), Y(1409), .6, 37)]), breech=bright(38, .8), gasblock=black(39, 1.0), plug=gray(40, 1.1),
    stock=sock, pad=rubber(82, then=[pad]), spacer=rubber(83, (.008, .008, .008)), cupplate=plastic(84, STOCK, 1.15, .52), cup=gray(85, .8, .40), padscrew=screw, foot=plastic(86, GRIP, .9, .60, [grooves(1, [Y(q) for q in (420, 430, 440, 450, 460)], .0030, .0035, .6)]), guard=handguard, guardend=plastic(93, GREEN, .6), forecap=black(94, .85, then=E(95, .6)),
    sightbase=coated(101, rgb(122, 116, 108), 1.0, .46, 1.0), ear=coated(102, rgb(174, 167, 157), 1.0, .42, 1.1, E(103, .8, (.52, .50, .47)), under=(.56, .54, .51), pale=(.44, .42, .39), metal=.70), ring=black(104, .80, .60, .8), ringin=L('dark', light=.7), knob=black(105, 1.1, then=[E(106, .8), lambda m, g, k: None]),
    fbase=black(111, 1.1, then=[E(112, .7)]), fear=black(113, .95, then=[E(114, .40)]), post=black(115, .8, .62, .5, then=[]), bolt=bright(121, .92, then=[run_marks(1, Y(622), Y(745), RIGHT, .45, 122), sooty(1, Y(730), Y(746), .30, 123)], along=FRONT), boltface=gray(124, 1.3), boltcut=L('dark'), extractor=gray(125, 1.1, .34, then=E(126)), handle=bright(127, 1.05, along=RIGHT, then=[rubbed(at(.20, 720, 104), (.08, .06, .06), (.62, .61, .58), .6, .24, 128)]), trigger=gray(129, 1.0, .34, then=E(130)), brass=L('brass', seed=131, polish=.9), primer=L('copper', seed=132, polish=.8), hull=hull(133, (.330, .017, .013), z=TUBE))
def tip(look):
    """The front post's top: pale paint, so that the eye finds it before a dark wall."""
    def f(g, k): m = look(g, k); p, n = g.P[k], g.N[k]; w = S(p[:, 2], Z(65.5), Z(64.8)) * (.80 + .3 * nz(p, 60, 2, 141)); m.c = mix(m.c, (.82, .80, .70), np.clip(w, 0, 1)); m.r = mix(m.r, .6, w); m.m *= 1 - w; return m
    f.colour = look.colour; return f
LOOKS['post'] = tip(LOOKS['post'])
