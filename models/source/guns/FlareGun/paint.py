"""paint.py: what every part of the FlareGun is made of, and what a boat's locker and wet hands have done to it."""
import math, numpy as np, surface as su, marks as mk
import gun as G_
from onehand import coat, over, kind, blob, lines, deep, STEEL
from surface import S, V, nz, mix, f32
L, Y, Z, p2, Q = su.look, G_.Y, G_.Z, G_.p, G_.Q
RIGHT, LEFT, BACK = (1, 0, 0), (-1, 0, 0), (0, -1, 0)
B_ = G_.BORE
ORANGE, METAL = np.array((.640, .0700, .0165), f32), np.array((.50, .50, .485), f32)
def enamel(seed, handled=(), chips=1.0, dirt=.6, count=30, fade=1.0):
    """Orange paint, baked on light metal: a skin like very fine orange peel, sun-faded on top, scuffed pale, chipped to the metal where it was knocked, dirt where nobody wipes."""
    def f(g, k):
        p, n = g.P[k], g.N[k]; m = su.Mat(len(p), ORANGE, 0.0, .43); peel, cloud, big = nz(p, 95, 2, seed), nz(p, 13, 4, seed + 1), nz(p, 4, 3, seed + 2); m.h += (.00016 * peel).astype(f32); m.c *= (1 + .035 * peel + .07 * cloud + .05 * big)[:, None]; m.r += (.05 * cloud + .03 * peel).astype(f32)
        w = .62 * fade * S(n[:, 2], .1, 1.0) * (.45 + .4 * nz(p, 6, 3, seed + 3)); m.c = mix(m.c, (.690, .125, .045), .55 * np.clip(w, 0, 1)); m.r = mix(m.r, .56, .5 * np.clip(w, 0, 1))                                    # the sun
        thin = S(nz(p, 17, 4, seed + 6) + 1.1 * g.halo[k], .42, 1.3); m.c = mix(m.c, (.735, .150, .060), .40 * thin); m.r = mix(m.r, .34, .4 * thin)                                                               # where hands and cloth have rubbed it
        for c, r, much in handled: d = np.clip(blob(p, c, r) * (.62 + .55 * nz(p, 40, 4, seed + 7, gain=.62)), 0, 1) * much; m.c = mix(m.c, (.740, .165, .070), .55 * d); m.r = mix(m.r, .30, .6 * d)
        su.line_wear(m, g, k, seed + 8, count, (.80, .30, .17), .45, (.012, .07)); su.line_wear(m, g, k, seed + 9, count // 3, (.20, .035, .016), .55, (.010, .045))
        e = 1.27 * g.edge[k] * (.55 + .62 * nz(p, 38, 4, seed + 10, gain=.62) + .45 * nz(p, 8, 3, seed + 11)); knocks = .90 * nz(p, 21, 5, seed + 12, gain=.60) + 1.25 * g.halo[k] + .24 * nz(p, 4, 2, seed + 15) - .05                  # few on the open faces, bigger ones where it was knocked: at the edges
        for c, r, much in handled: e = e + g.edge[k] * blob(p, c, r) * much * .35; knocks = knocks + .22 * blob(p, c, r) * much
        a = np.maximum(S(e, .325, .42), S(knocks, 1.08, 1.13)) * min(chips, 1); b = np.maximum(S(e, .24, .34), S(knocks, 1.01, 1.08)) * (1 - a) * min(chips, 1)                                          # a chip: bare metal, round it a dark rim where the paint has lifted
        m.c = mix(m.c, (.300, .040, .013), .75 * b); m.c = mix(m.c, METAL * (.80 + .22 * nz(p, 60, 2, seed + 13))[:, None], .96 * a); m.m = np.maximum(m.m, .95 * a); m.r = mix(m.r, .38, a); m.h -= .0007 * a
        su.grime(m, g, k, p, dirt, (.060, .018, .009)); d = S(nz(p, 9, 5, seed + 14, gain=.66), .38, .75) * dirt; m.c = mix(m.c, (.30, .040, .014), .35 * d); return m                                        # a few old stains
    return kind(f, 'sheet', tuple(map(float, ORANGE)))
# ── the rest of a printed warning: rubbed away, nobody can read it ───────────
def print_rest(rows, seed):
    """rows: (from x, to x, y, high) in the picture's points. Upright shapes in rows as wide and as close as letters, that are none: bars, bowls and crosspieces at random, their ink run and rubbed."""
    rng = np.random.default_rng(seed); cv = mk.Canvas(Y(620), Y(140), Z(460), Z(170), 1500); bars = [((0, 0), (0, 1)), ((1, 0), (1, 1)), ((0, 1), (1, 1)), ((0, .5), (1, .5)), ((0, 0), (1, 0)), ((0, 1), (1, 0)), ((.5, 0), (.5, 1))]
    for x0, x1, y, h in rows:
        x = x0; word = rng.integers(4, 8)
        while x < x1:
            pick = [bars[rng.integers(0, 2)]] + [bars[i] for i in rng.choice(7, rng.integers(1, 4), replace=False)]
            for (a, b), (c, d) in pick: cv.stroke([np.array([Y(x + a * h * .52), Z(y + h / 2 - b * h)]), np.array([Y(x + c * h * .52), Z(y + h / 2 - d * h)])], .0036, .0036)
            word -= 1; x += h * .82
            if word == 0: x += h * .7; word = rng.integers(4, 8)
    def f(m, g, k): p, n = g.P[k], g.N[k]; a = cv.at(p[:, 1], p[:, 2]) * S(np.abs(n[:, 0]), .55, .8); near = sum(cv.at(p[:, 1] + u, p[:, 2] + v) for u, v in ((.0035, 0), (-.0035, 0), (0, .0035), (0, -.0035), (.0025, .0025), (-.0025, -.0025))) / 6 * S(np.abs(n[:, 0]), .55, .8); a = .45 * a + .55 * near; w = S(nz(p, 12, 4, seed + 1, gain=.6) + .25 * nz(p, 90, 2, seed + 2), -.40, .38); m.c = mix(m.c, (.235, .012, .010), .80 * a * w); q = cv.at(p[:, 1] + .008, p[:, 2] - .003) * S(np.abs(n[:, 0]), .55, .8); m.c = mix(m.c, (.40, .030, .012), .45 * q * w); m.r = mix(m.r, .55, a * w)
    return f
tube_print, frame_print = print_rest([(196, 528, 205, 21)], 5), print_rest([(428, 590, 354, 28), (452, 556, 431, 18)], 9)
def soot(m, g, k):
    p = g.P[k]; d = p[:, 1] - G_.MUZ; r = np.hypot(p[:, 0], p[:, 2] - B_); a = np.exp(-np.abs(d) / .020) * (.55 + .7 * nz(p, 24, 4, 61)) * (1 - S(r, .098, .112) * .45); a = np.clip(a, 0, 1); m.c = mix(m.c, (.022, .016, .013), .80 * a); m.r = mix(m.r, .80, .7 * a); m.m *= 1 - .7 * a
def knocked_rim(m, g, k):
    """The muzzle's outer corner has met every step of the boat: bare metal there, in a few longer places."""
    p = g.P[k]; r = np.hypot(p[:, 0], p[:, 2] - B_); d = np.hypot(np.maximum(p[:, 1] - (G_.MUZ - .004), 0) * 0 + np.abs(p[:, 1] - (G_.MUZ - .0012)), r - .1065); w = nz(p, 13, 3, 81) + .55 * nz(p, 45, 3, 82); a = (1 - S(d, .0035, .0075)) * S(w, .10, .22); b = (1 - S(d, .0055, .0105)) * S(w, .02, .14) * (1 - a); m.c = mix(m.c, (.300, .040, .013), .7 * b); m.c = mix(m.c, METAL * .85, .95 * a); m.m = np.maximum(m.m, .95 * a); m.r = mix(m.r, .38, a)
def gap(m, g, k):
    """Powder and oil that has crept out between barrel and breech."""
    p = g.P[k]; a = np.exp(-np.abs(p[:, 1] - G_.REAR) / .012) * S(p[:, 2], Z(312), Z(296)) * (.45 + .8 * nz(p, 20, 4, 63)); a = np.clip(a, 0, 1) * .7; m.c = mix(m.c, (.045, .016, .010), a)
def spur(m, g, k):
    """Checkered where the thumb lies: a net round the knob."""
    p, n = g.P[k], g.N[k]; u = (p[:, 1:] - np.asarray(p2((790, 124))[0], f32)) @ np.asarray((lambda d: d / np.linalg.norm(d))(p2((875, 39))[0] - p2((790, 124))[0]), f32); on = S(u, .078, .084) * (1 - S(u, .122, .127)); w = np.arctan2(p[:, 0], n[:, 1] * 0 + .02) * .02; c = np.maximum(1 - S(su.near(u + p[:, 0], .0098), .0011, .0030), 1 - S(su.near(u - p[:, 0], .0098), .0011, .0030)) * on; m.h -= .0013 * c; m.c *= (1 - .6 * c)[:, None]; t = (1 - c) * on; m.c = mix(m.c, STEEL * .80, .72 * t); m.m = np.maximum(m.m, .75 * t); m.r = mix(m.r, .40, .5 * t)
trig = lines(lambda p, n: S(n[:, 1], .35, .7) * (np.abs(p[:, 0]) < .017), lambda p: p[:, 0], .0095, .0011, .45, (.0011, .0030))
def plates(g, k):
    m = su.polymer(g, k, seed=41, colour=(.0145, .0142, .0138), grain_=.20, scratches=26, dirt=.7); p, n = g.P[k], g.N[k]; m.r = mix(m.r, .47, .8); d = np.clip((blob(p, (0, Y(1240), Z(600)), (.12, .07, .13)) + .8 * blob(p, (0, Y(1010), Z(420)), (.12, .08, .08))) * (.6 + .5 * nz(p, 26, 4, 45)), 0, 1); m.r = mix(m.r, .30, .65 * d); m.c = mix(m.c, (.028, .027, .026), .4 * d)
    e = S(g.halo[k] + .3 * nz(p, 22, 4, 46), .18, .60); m.c = mix(m.c, (.070, .067, .062), .55 * e); m.r = mix(m.r, .38, .5 * e); return m
def head(m, g, k):
    """The brass head: a ring turned into it, and dents where letters would be."""
    p = g.P[k]; r = np.hypot(p[:, 0], p[:, 2] - B_); w = np.degrees(np.arctan2(p[:, 2] - B_, p[:, 0])) % 360; c = 1 - S(np.abs(r - .0790), .0006, .0022); m.h -= .0010 * c; m.c *= (1 - .6 * c)[:, None]; t = (1 - S(np.abs(r - .0580), .0050, .0070)) * (((w % 14) < 7) & ((w % 180) > 25) & ((w % 180) < 155)); m.h -= .0010 * t; m.c *= (1 - .55 * t)[:, None]
def primer(g, k): m = su.brass(g, k, seed=52, polish=.95, dirt=.4); m.c = mix(m.c, m.c + [.05, .06, .09], .6); return m
def paper(m, g, k):
    """The red case: fine ribs along it, a black band and a burn mark's gray at its mouth."""
    p = g.P[k]; w = np.arctan2(p[:, 0], p[:, 2] - B_); r = np.hypot(p[:, 0], p[:, 2] - B_); c = (1 - S(su.near(w, 2 * math.pi / 44), .012, .040)) * S(r, .0755, .0765) * S(p[:, 1], G_.REAR + .125, G_.REAR + .130) * (1 - S(p[:, 1], G_.REAR + .410, G_.REAR + .416)); m.h -= .0012 * c; m.c *= (1 - .38 * c)[:, None]
    y = p[:, 1] - G_.REAR; b = S(y, .205, .207) * (1 - S(y, .245, .247)) * S(r, .074, .076); m.c = mix(m.c, (.70, .66, .55), .85 * b * (.75 + .3 * nz(p, 30, 3, 66)))
def hole(m, g, k): p = g.P[k]; d = np.hypot(p[:, 0], p[:, 2] - B_); m.c = mix(m.c, (.004, .004, .004), 1 - S(d, .0070, .0090)); m.m *= S(d, .0070, .0090)
steel = lambda seed, c=(.36, .352, .325), **kw: coat(c, .92, .40, seed, scratches=10, under=(.56, .55, .52), dirt=kw.pop('dirt', .8), **kw)
black = lambda seed, **kw: coat((.0175, .0170, .0165), .45, .47, seed, scratches=12, grain=.7, wear=kw.pop('wear', 1.0), pale=1.7, **kw)
knocked = [((0, Y(250), Z(465)), (.09, .05, .04), .9), ((0, Y(620), Z(680)), (.07, .16, .03), .55), ((0, Y(1070), Z(935)), (.07, .08, .05), .7), ((0, Y(1335), Z(730)), (.05, .05, .14), .55), ((0, Y(940), Z(286)), (.07, .06, .03), .4)]
barrel = enamel(3, [((0, Y(45), B_), (.14, .035, .14), .9), ((0, Y(300), B_ + .11), (.06, .30, .03), .45), ((.11, Y(330), B_), (.03, .25, .04), .4), ((-.11, Y(330), B_), (.03, .25, .04), .4)])
LOOKS = dict(frame=over(enamel(13, knocked), frame_print, gap), cradle=enamel(14, dirt=1.0), breechring=over(enamel(15, [((0, Y(690), Z(100)), (.07, .03, .03), .7)]), gap), barrel=over(barrel, tube_print, soot, knocked_rim), rim=over(enamel(16, [((0, Y(650), Z(97)), (.12, .03, .05), .8)]), gap), key=coat((.42, .41, .375), .92, .38, 49, scratches=8, under=(.62, .61, .57), dirt=.35, brushed=.5, along=(0, 0, 1)), lug=over(enamel(17, dirt=.9, chips=1.3)), crown=over(enamel(18, [((0, Y(36), B_), (.2, .1, .2), .8)]), soot, knocked_rim),
             rimface=steel(19, (.33, .325, .30)), recess=steel(20, (.30, .295, .27)), chamber=deep((.26, .255, .24), (0, G_.REAR + .015, B_), (0, 1, 0), .44, 1.0, .38, .95), bore=deep((.24, .235, .22), (0, G_.MUZ, B_), (0, -1, 0), .42, .9, .40, .95), breech=steel(21, (.25, .245, .225), blotch=.8), pinring=over(steel(22, (.40, .39, .36)), hole), slotin=L('dark', light=1.8),
             pin=black(23, wear=1.2), hammer=black(24, handled=[((0, Y(835), Z(228)), (.03, .04, .03), .35)]), spur=over(black(25, wear=1.2), spur), trigger=over(black(26, handled=[((0, Y(728), Z(570)), (.04, .03, .09), .40)]), trig), plate=kind(plates, 'polymer'), screw=steel(27, (.42, .415, .39), wear=1.3),
             brass=L('brass', seed=39, polish=.95, dirt=.3), head=over(L('brass', seed=38, polish=1.0, dirt=.25), head), primer=kind(primer, 'brass'), case=over(L('polymer', seed=40, colour=(.420, .014, .010), grain_=.3, scratches=10, dirt=.3), paper), wad=L('white', over='phosphate', colour=(.42, .37, .27), worn=.1, seed=44))
O, K = (.63, .07, .016, 0, .5), (.012, .012, .012, .2, .55)
FLAT = dict(key=(.45, .45, .42, 1, .35), frame=O, cradle=O, breechring=O, barrel=O, rim=O, lug=O, rimface=(.3, .3, .28, 1, .4), crown=O, recess=(.3, .28, .25, 1, .4), chamber=(.1, .1, .09, 1, .4), bore=(.05, .05, .05, 1, .4), breech=(.3, .3, .28, 1, .4), pinring=(.4, .4, .38, 1, .3), pin=K, slotin=(.03, .012, .008, .2, .7), hammer=K, spur=K, trigger=K, plate=K, screw=(.45, .45, .42, 1, .35), brass=(.6, .4, .13, 1, .3), head=(.6, .4, .13, 1, .3), primer=(.5, .4, .3, 1, .3), case=(.5, .02, .015, 0, .5), wad=(.4, .35, .25, 0, .8))
CAMS = {'hero': ((2.9, 3.6, 1.6), (0, .38, .18), 74), 'right': ((6.2, .4, .2), (0, .4, .12), 88), 'left': ((-6.2, .4, .2), (0, .4, .12), 88), 'back34': ((-2.2, -2.3, 1.8), (0, .32, .18), 66), 'close': ((-1.35, -1.05, 1.25), (0, .33, .36), 70), 'nose': ((1.2, 2.7, .95), (0, .9, .38), 75), 'top': ((-.35, -1.6, 1.6), (0, .3, .40), 58), 'open': ((-1.75, -2.2, 1.75), (0, .42, .36), 56), 'openf': ((-1.9, 1.9, .9), (-.1, .5, .25), 62), 'under': ((-1.4, 1.4, -1.0), (0, .35, .1), 62), 'closer': ((1.5, -1.0, .95), (0, .33, .34), 70), 'grip': ((-2.2, -.6, .2), (0, -.03, -.05), 75)}
HANDS, ALONE = [((0, 0, -.05), .17)], ('Barrels', 'Flare', 'Hammer', 'Trigger')
