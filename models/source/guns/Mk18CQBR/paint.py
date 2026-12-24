"""paint.py: what every part of the Mk18CQBR is made of, after the owner's picture of the original: three colors: stock, grip and magazine in sand polymer with a black butt and a black window, the rail guard brown like old copper with pale worn teeth, both receivers dark gray-green with pale edges, a bright steel flash hider, the sights black. Colours of toned() and rgb() 0..255 as on the picture, the others linear; heights in studs."""
import numpy as np, surface as su, marks as mk, shape as sh, ar15 as ar, gun
from gun import m as M, AIM, G0, G1, MUZ, SEAT, YR, YF, TOP, S0, S1, WINDOW, LEFT, RIGHT, UP, DOWN, BACK, FRONT
L, A = su.look, ar.A
HANDS = [((0, -.01, -.05), .19), ((0, 1.78, .38), .30), ((0, -.08, .72), .10)]
W, WW, UW, B = M.LW, M.WW, M.UW, M.B
GREEN, LOW, SAND, BROWN, BLACK, STEEL = (69, 71, 62), (71, 71, 65), (160, 142, 112), (80, 63, 40), (46, 46, 44), (122, 120, 113)
PALE, DUSTY = (150, 160, 138), (.15, .13, .095)
sy, sz = M.SEL[0], B + M.SEL[1]

# ── what is struck into it ───────────────────────────────────────────────────
marks, _ = ar.words([('SAFE', (.079, -.050), .028), ('SEMI', (0, .0550), .025), ('AUTO', (-.092, -.050), .028)], mk.flat((-W, sy, sz), LEFT, depth=.004), (.6, .3), filled=(.55, .56, .47), worn=.30)
POINTER = mk.Canvas(-.04, .04, -.04, .04); POINTER.stroke([(.006, 0), (-.0225, 0)], .0042); POINTER.fill([(-.0125, -.0100), (-.0125, .0100), (-.0255, 0)]); pointer = mk.painted(POINTER, mk.flat((-W - .0245, sy, sz), LEFT, depth=.016), (.60, .58, .50), .10)          # the lever lies back, its short end with the arrow stands at AUTO, in front
number, _ = ar.words([('5.56 MM', (0, .032), .031), ('W 180 552', (0, -.022), .031)], mk.flat((-WW, .905, .285), LEFT, depth=.004), (.6, .4), deep=.0030)

def made(kind, seed, colour, wear, then, metal, rough, edge, k, blot=.10, line=PALE, lo=.08, hi=.30, tint=(1.03, 1.0, .95), wide=.35, spread=1.0):
    """A material by name, brought to a colour of the picture; edge: how much its edges are rubbed; over that what is asked for; every joint dark."""
    k.pop('light', 0); return L(kind, seed=seed, wear=wear, then=[ar.toned(colour, metal, rough, blot, tint, seed=seed + 200, spread=spread), *([then] if callable(then) else then), *([ar.outlines(line, lo=lo, hi=hi, much=edge, wide=wide * edge, spots=.10 * edge, seed=seed + 300)] if edge else []), ar.joints(.6, seed=seed + 400)], **k)
def ano(seed, colour, wear=1.0, then=(), edge=.7, rough=.52, line=PALE, **k): return made('anodized', seed, colour, wear, then, .40, rough, edge, k, .12, line=line)
def pho(seed, colour, wear=1.0, then=(), edge=.6, rough=.50, line=PALE, **k): return made('phosphate', seed, colour, wear, then, .55, rough, edge, k, line=line)
def pol(seed, colour, wear=1.0, then=(), edge=.4, rough=.64, line=(206, 190, 156), **k): return made('polymer', seed, colour, wear, then, 0.0, rough, edge, k, line=line, wide=.2, spread=.55, blot=.05)
pins = [ar.dimple([(s * (W + (.0085 if s > 0 else .007)), M.PINS[0], B + M.PINZ) for s in (1, -1)] + [(s * (W - .012 + (.0085 if s > 0 else .007)), M.PINS[1], B + M.PINZ) for s in (1, -1)], .0105)]
THIN = lambda p, n: (np.abs(p[:, 0]) < .070) * (p[:, 2] > B + M.HUMP - .030) * 1.0                      # the back's flat top is a thin wall over the charging handle
WELL = lambda p, n: (np.abs(n[:, 1]) > .55) * ((np.abs(p[:, 1] - M.W1) < .035) | (np.abs(p[:, 1] - M.W0) < .035)) * 1.0      # so are the well's front and back walls

# the receivers: pale lines where the original has them, a dark run of oil under the forward assist, the well a shade grayer
hem = ar.framed([((M.R + .012, B + M.SPLIT + .012), (M.F - .01, B + M.SPLIT + .012)), ((M.R + .010, B + M.SPLIT + .02), (M.R + .010, B + .10))], to=(138, 150, 126), half=.0036, much=.70)
rims = ar.framed([((M.R - .042, B - M.TAIL + .02), (M.R - .042, B + M.SPLIT - .01)), ((M.R + .09, M.GT + .020), (M.W0 - .02, M.GT + .012)), ((M.W0 + .013, .16), (M.W0 + .013, B + M.SPLIT - .16)), ((M.W1 - .026, .20), (M.W1 - .026, B + M.SPLIT - .02)), ((M.R - .02, B + M.SPLIT - .014), (M.F - .03, B + M.SPLIT - .014))], to=(142, 152, 130), half=.0038, much=.70)
oil = ar.patina([((None, .33, B - .055), (9, .24, .020), (34, 36, 31), .80), ((None, .30, B + .030), (9, .16, .022), (120, 124, 112), .55), ((None, .86, B - .085), (9, .22, .030), (92, 84, 58), .50)], 811)
lowtone = ar.patina([((None, .86, .33), (9, .22, .20), (80, 80, 77), .75), ((None, .20, .40), (9, .22, .10), (74, 74, 69), .5), ((None, .05, .32), (9, .10, .06), (112, 116, 98), .4)], 841)

# the guard: brown metal, the slopes nearly black, the teeth of the side rails rubbed pale, holes for a sling's swivel
def slopes(m, g, k):
    p, n = g.P[k], g.N[k]; z = p[:, 2] - B; v = su.nz(p, 14, 4, 851); down = su.S(-z, .056, .076) * (.84 + .08 * v); up = su.S(z, .070, .086) * (.60 + .15 * v); m.c *= (1 - np.clip(np.maximum(down, up), 0, .92))[:, None]; st = (G1 - .058 - G0 - .030) / 12; u = np.abs(su.near(p[:, 1] - G0 - .030, st)); arc = (1 - su.S(u, .006, .014)) * su.S(z, .060, .072) * (1 - su.S(z, .118, .130)) * (np.abs(n[:, 0]) > .2); m.c = su.mix(m.c, ar.rgb(112, 88, 54), .75 * arc * (.8 + .4 * v))
def teeth(m, g, k):
    """The crests are rubbed pale, in the gaps the brown is dark with dirt."""
    p, n = g.P[k], g.N[k]; q = np.abs(p[:, 0]) - .142 - .046; v = su.nz(p, 18, 4, 861); w = su.S(q, -.006, .003); m.c = su.mix(m.c, ar.rgb(122, 98, 66), w * (.50 + .35 * v)); d = su.S(-q, .008, .024); m.c *= (1 - .74 * d)[:, None]; m.r = su.mix(m.r, .45, .4 * w)
def dull(m, g, k):
    """Baked paint more than bare metal: it must not take the gray of the sky."""
    m.m *= .45; m.r = np.maximum(m.r, .50)
def swivelholes(m, g, k):
    p = g.P[k]
    for y in (1.545, 2.325): d = np.hypot(p[:, 1] - y, p[:, 2] - B - .004); w = (1 - su.S(d, .024, .027)) * (np.abs(p[:, 0]) > .150); r = su.S(d, .027, .030) * (1 - su.S(d, .034, .038)) * (np.abs(p[:, 0]) > .150); m.c = su.mix(m.c, (.006, .005, .005), .95 * w); m.h -= .010 * w; m.c = su.mix(m.c, ar.rgb(160, 134, 108), .6 * r)
def toprail(m, g, k):
    """On the receiver it is green, on the guard dark brown; its crests rubbed, its gaps dark."""
    p = g.P[k]; front = p[:, 1] > G0; q = np.asarray(ar.rgb(72, 56, 35)) / np.asarray(ar.rgb(*GREEN)); m.c = su.mix(m.c, m.c * q, front.astype(np.float32)); up = np.where(p[:, 2] > B, p[:, 2] - B - M.RAIL, B - .156 - p[:, 2]); v = su.nz(p, 20, 3, 871); w = su.S(up, -.012, -.003); d = su.S(-up, .014, .024); m.c = su.mix(m.c, np.where(front[:, None], ar.rgb(96, 76, 50), ar.rgb(112, 120, 104)), w * (.42 + .3 * v)); m.c *= (1 - .55 * d)[:, None]

# sand polymer: a fine grain, brown handling dirt along the seams, dark rubber dust beside the pad
def handled(seed, spots=(), black=()):
    return [*([ar.patina([((None, *q[:2]), (9, *q[2:4]), (46, 38, 28), q[4]) for q in black], seed + 40, .8)] if black else []), ar.patina([((None, *q[:2]), (9, *q[2:4]), (118, 96, 66), q[4]) for q in spots], seed), ar.dusty(.22, (.10, .070, .035))]
stockdirt = handled(881, ((-1.34, .33, .10, .30, .45), (-.80, .36, .45, .035, .85), (-1.05, .20, .20, .10, .45), (-.36, .45, .07, .10, .4)), ((-.80, .372, .55, .022, .95), (-1.30, .345, .16, .030, .8), (-1.36, .02, .05, .10, .5), (-1.06, .20, .07, .07, .7), (-1.385, .40, .016, .35, .55)))
def stockmarks(m, g, k):
    """The three slanted ribs before the pad and the long seam of the two halves."""
    p, n = g.P[k], g.N[k]; on = (np.abs(n[:, 0]) > .35) * (p[:, 1] < -1.27) * (p[:, 1] > -1.385) * (p[:, 2] > .40)
    for z in (.44, .50, .56): d = np.abs(p[:, 2] - z - (p[:, 1] + 1.33) * -.8); w = (1 - su.S(d, .0030, .0060)) * on; m.h -= .004 * w; m.c *= (1 - .55 * w)[:, None]
    d = np.abs(p[:, 2] - (B + .012)); w = (1 - su.S(d, .0020, .0042)) * (np.abs(n[:, 0]) > .4) * (p[:, 1] > -1.38); m.h -= .002 * w; m.c *= (1 - .35 * w)[:, None]
def window(m, g, k):
    """Smoked black, a hint of brass behind it."""
    p = g.P[k]; u = p[:, 2] - .28 * p[:, 1]; t = su.near(u, .047); w = (1 - su.S(np.abs(t), .008, .017)) * .30; m.c = su.mix(m.c, (.055, .034, .012), w); m.r[:] = .22; m.m[:] = 0
def gripfield(m, g, k):
    """Smooth, as on the owner's picture: a long field with round corners pressed into each cheek, a shade darker and finely stippled, and the same stipple down the back."""
    p, n = g.P[k], g.N[k]; u = p[:, 1] * -.40 + p[:, 2] * -.916; v = p[:, 1] * .916 + p[:, 2] * -.40; r = .035
    q = np.maximum(np.abs(u - .062) - .168 + r, 0), np.maximum(np.abs(v - .090) - .074 + r, 0); d = np.hypot(*q) - r + np.minimum(np.maximum(np.abs(u - .062) - .168 + r, np.abs(v - .090) - .074 + r), 0); side_ = su.S(np.abs(n[:, 0]), .55, .80); w = (1 - su.S(d, -.004, .004)) * side_; lip = (1 - su.S(np.abs(d + .001), .002, .006)) * side_
    back = su.S(-n[:, 1], .45, .75) * su.S(u, -.10, -.06) * (1 - su.S(u, .22, .25)); s = su.S(su.nz(p, 150, 2, 887), -.05, .35); t = np.maximum(w, back); m.h -= (.0034 * w + .0011 * s * t).astype(np.float32); m.c = m.c * (1 - .13 * w - .09 * s * t - .20 * lip)[:, None]; m.r = np.minimum(m.r + .10 * t, .85)
def footgrain(m, g, k):
    p = g.P[k]; q = su.checker(p[:, 1] - .27 * p[:, 2], p[:, 2] + .27 * p[:, 1], .020, 45, .7); w = (np.abs(g.N[k][:, 0]) > .6); m.h -= .0025 * (1 - q) * w; m.c *= (1 - .22 * (1 - q) * w)[:, None]
def tip(m, g, k):
    p = g.P[k]; w = su.S(p[:, 2], AIM - .016, AIM - .012) * (p[:, 2] < AIM + .01); m.c = su.mix(m.c, (.72, .70, .60), .95 * w); m.m *= 1 - w; m.r = su.mix(m.r, .6, w)
METAL = (128, 128, 118)
LOOKS = dict(
    upper=ar.calm(ano(903, GREEN, 1.2, [oil, hem, ar.rubbed((UW + .03, M.PORT[0] - .06, B), (.05, .07, .05), (.36, .31, .17), .7), ar.dusty(.3, DUSTY)], .85), .30, THIN), rail=ar.calm(ano(905, GREEN, 1.0, toprail, .5), .5), portedge=ano(906, (124, 132, 116), 1.0), inside=L('dark', light=3.6),
    lower=ar.calm(ano(911, LOW, 1.2, [lowtone, rims, marks, number, ar.dusty(.3, DUSTY)], .85), .30, WELL), well=L('dark', light=1.8), guardbar=ano(913, (74, 78, 66), 1.3), plate=pho(915, (60, 62, 56), 1.1), tube=ano(917, (52, 53, 51), 1.0, (), .5, line=(120, 122, 114)), nut=pho(919, (62, 64, 58), 1.3, ar.notches(-.25, M.R - .026, (0, 0, B), 8, .030, .1080)),
    flap=ar.calm(pho(923, (92, 92, 74), .5, ar.patina([((None, .82, B - .10), (9, .16, .03), (120, 112, 80), .5)], 821), .45), .14), flapcatch=pho(924, (104, 104, 88)), rod=pho(925, (84, 84, 72)), assist=pho(926, (120, 124, 108), 1.3), pin=pho(927, (150, 152, 136), 1.2), takepin=pho(928, (150, 152, 134), 1.3, pins), button=pho(929, (120, 122, 104), 1.3, ar.lines(1, [M.TAKE[0] - .004, M.TAKE[0] + .010, M.TAKE[0] + .024], .0026, .003)), catch=pho(930, (108, 112, 96), 1.2), boltcatch=pho(931, (102, 106, 90), 1.3), selector=pho(932, (60, 62, 56), 1.4, pointer),
    charge=ano(941, (72, 74, 68), 1.3, ar.rubbed((0, -.07, B + .15), (.13, .05, .03), (.24, .24, .20), .5)), latch=pho(942, (92, 94, 82), 1.4, ar.lines(1, [M.R - .010 + i * .0095 for i in range(4)], .0022, .003, where=lambda p, n: (p[:, 0] < -.125) * 1.0)), trigger=pho(943, (48, 48, 46)), carrier=L('stainless', seed=944, light=.75, then=ar.toned((150, 150, 142), .8, .38)), bolt=L('bright', seed=945, light=1.0),
    barrel=pho(951, (58, 57, 55), .9), gasblock=pho(952, BLACK), gastube=L('stainless', seed=953, light=.5), muzzle=pho(957, STEEL, 1.0, ar.sooty(1, MUZ - .11, MUZ + .02, .45), .7, .36, line=(208, 206, 198)), crown=pho(958, (100, 98, 92), 1.2, ar.sooty(1, MUZ - .3, MUZ, .5)), cutedge=pho(959, (56, 55, 52), 1.0, ar.sooty(1, MUZ - .4, MUZ - .1, .8)), washer=L('bright', seed=960, light=.5),
    rguard=ano(961, BROWN, 1.1, [slopes, swivelholes, dull, ar.dusty(.25, (.11, .072, .032))], .7, line=(168, 140, 98)), siderail=ar.calm(ano(962, BROWN, 1.0, [teeth, swivelholes, dull], .7, line=(170, 142, 100)), .5), vent=ano(963, (28, 22, 17), 1.0, (), .3, line=(120, 92, 66)), screw=pho(964, (90, 78, 64), 1.2),
    grip=pol(971, (160, 145, 119), 1.0, [*handled(885, ((-.12, -.18, .12, .10, .35), (.12, .10, .10, .16, .35))), gripfield, ar.seams([((-.200, -.196), (.125, -.318))], .0034, .004)]), stock=pol(972, SAND, 1.0, [*stockdirt, stockmarks]), webhole=pol(976, (92, 76, 52), .8, (), .3), tubecap=pol(973, (150, 132, 102), 1.0, ar.lines(0, [-.108, .108], .0040, .005, where=lambda p, n: (n[:, 1] > .8) * 1.0)), lever=pol(974, (158, 139, 108), 1.0, handled(889, ((-.75, .28, .35, .05, .5),), ((-.62, .345, .30, .022, .85), (-.90, .25, .14, .05, .45), (-1.04, .11, .03, .05, .7)))),
    pad=L('rubber', seed=975, wear=1.0, colour=(.028, .027, .025), dust=.35, then=[ar.toned((36, 34, 31), 0, .82, .10, seed=976), ar.lines(2, np.arange(-.06, .62, .034), .0050, .008, .62, where=lambda p, n: (n[:, 1] < -.45) * 1.0), ar.outlines((104, 98, 86), lo=.12, hi=.4, much=.5, wide=.2, spots=.05, metal=0, rough=.8, seed=977)]),
    foldbase=ano(981, (56, 56, 52), 1.2, [ar.patina([((None, YR + .02, .80), (9, .12, .05), (74, 73, 66), .5), ((None, YF, .80), (9, .12, .05), (74, 73, 66), .5)], 1001), ar.dusty(.45, DUSTY)], .85, .60, line=METAL), foldleaf=pho(982, (58, 58, 55), 1.1, (), 1.0, line=(168, 168, 156)), foldknob=pho(983, (62, 62, 58), 1.3, (), .8, line=METAL), foldpin=pho(984, (84, 84, 78), 1.2), ring=pho(985, (40, 40, 39), .4, (), .3), post=pho(986, (66, 66, 62), .6, tip, .2),
    mag=pol(991, (164, 145, 114), 1.0, handled(893, ((.74, -.30, .05, .30, .35), (1.05, -.47, .15, .04, .25)))), magfield=pol(992, (165, 146, 115), 1.0, handled(897, ((.72, -.15, .05, .30, .7),)), .5), magrim=pol(993, (166, 147, 116), 1.0), magwindow=L('dark', then=window), magfoot=pol(994, (164, 145, 114), 1.1, footgrain, .5), case=L('brass', seed=995), bullet=L('copper', seed=996))
