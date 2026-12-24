"""paint.py: what every part of the M4A1 is made of, after the owner's picture of the original: gray-green and pale at every edge, a warm gray ribbed handguard, a gray-olive grip, a dark green stock under a gray sleeve, a dark gray ribbed magazine, a blue-gray barrel. Colours of toned() and rgb() 0..255 as on the picture, the others linear; heights in studs."""
import numpy as np, surface as su, marks as mk, shape as sh, ar15 as ar, gun
from gun import m as M, AIM, G0, G1, MUZ, SEAT, LEFT, RIGHT, UP, DOWN, BACK, FRONT
L, A = su.look, ar.A
HANDS = [((0, -.01, -.05), .19), ((0, 1.78, .36), .30), ((0, -.10, .72), .10)]
W, WW, UW, B = M.LW, M.WW, M.UW, M.B
UPPER, LOWER, HANDLE, CLAY, OLIVE, GREEN, IRON, STEEL = (76, 76, 67), (73, 72, 63), (82, 81, 72), (97, 92, 79), (88, 85, 71), (23, 28, 23), (68, 65, 63), (62, 71, 78)
sy, sz = M.SEL[0], B + M.SEL[1]

# ── what is struck into it ───────────────────────────────────────────────────
marks, _ = ar.words([('AUTO', (.092, -.046), .029), ('SEMI', (0, .0560), .025), ('SAFE', (-.092, -.046), .029)], mk.flat((-W, sy, sz), LEFT, depth=.004), (.6, .3), filled=(.56, .54, .47), worn=.30)
POINTER = mk.Canvas(-.04, .04, -.04, .04); POINTER.stroke([(0, -.006), (0, .0225)], .0042); POINTER.fill([(-.0100, .0125), (.0100, .0125), (0, .0255)]); pointer = mk.painted(POINTER, mk.flat((-W - .0245, sy, sz), LEFT, depth=.016), (.012, .012, .011), .05)          # the lever hangs down, its short end with the arrow stands at SEMI
number, _ = ar.words([('CAL 5.56', (0, .032), .036), ('218 407', (0, -.026), .036)], mk.flat((-WW, .930, .315), LEFT, depth=.004), (.6, .4), deep=.0030)
WHEEL = mk.Canvas(-.32, .32, -.03, .03); [mk.text(WHEEL, t, (u, 0), .031, middle=True, w=.0042, unsteady=.2) for t, u in zip('3456783', np.linspace(-.27, .27, 7))]
def wheel(m, g, k):
    """The numbers stand upright on the rim and read from behind; ticks between them."""
    p = g.P[k]; a = np.arctan2(p[:, 0], -(p[:, 1] - .262)); q = WHEEL.at(a * .098, p[:, 2] - (AIM - .098)).astype(np.float32) * (np.hypot(p[:, 0], p[:, 1] - .262) > .090); su.fill(m, g, k, q, (.66, .65, .60), .15); t = su.near(a * .098 + .045, .090); w = (1 - su.S(t, .0022, .0040)) * (np.abs(p[:, 2] - (AIM - .098)) > .012); m.c *= (1 - .7 * w)[:, None]; m.h -= .002 * w
thirty, _ = ar.words([('30', (0, 0), .048)], mk.flat((-M.MAG[2] / 2, 1.030, -.560), LEFT, up=(0, -.26, .97), depth=.006), (.3, .2), deep=.0035)

PALE, DUST = (172, 168, 146), (.19, .175, .13)
def made(kind, seed, colour, wear, then, metal, rough, edge, k, blot=.10, line=PALE):
    """A material by name, brought to a colour of the picture, with its pale outlines (edge: how strong), and over that what is asked for."""
    k.pop('light', 0); return L(kind, seed=seed, wear=wear, then=[ar.toned(colour, metal, rough, blot, seed=seed + 200), *([then] if callable(then) else then), *([ar.outlines(line, lo=.06, hi=.22, much=edge, wide=.55 * edge, spots=.12, seed=seed + 300)] if edge else [])], **k)
def ano(seed, colour, wear=1.0, then=(), edge=.8, rough=.50, line=PALE, **k): return made('anodized', seed, colour, wear, then, .42, rough, edge, k, .15, line=line)
def pho(seed, colour, wear=1.0, then=(), edge=.6, rough=.50, line=PALE, **k): return made('phosphate', seed, colour, wear, then, .55, rough, edge, k, line=line)
def pol(seed, colour, wear=1.0, then=(), edge=.5, rough=.60, line=PALE, **k): return made('polymer', seed, colour, wear, then, 0.0, rough, edge, k, line=line)
pins = [ar.dimple([(s * (W + (.0085 if s > 0 else .007)), y, B + M.PINZ) for s in (1, -1) for y in M.PINS] + [(s * (W - .012 + (.0085 if s > 0 else .007)), M.PINS[1], B + M.PINZ) for s in (1, -1)], .0105)]
pitch = (G1 - G0 - .070) / 10

THIN = lambda p, n: (np.abs(p[:, 0]) < .070) * (p[:, 2] > B + M.HUMP - .030) * 1.0                      # the back's flat top is a thin wall over the charging handle
WELL = lambda p, n: (np.abs(n[:, 1]) > .55) * ((np.abs(p[:, 1] - M.W1) < .035) | (np.abs(p[:, 1] - M.W0) < .035)) * 1.0      # so are the well's front and back walls

# the well: a darker, rougher field with a thin frame, as on the original; the seam of the two halves
FIELD = lambda p, n: (np.abs(n[:, 0]) > .7) * su.S(p[:, 1], M.W0 + .105, M.W0 + .110) * (1 - su.S(p[:, 1], M.W1 - .040, M.W1 - .035)) * su.S(p[:, 2], M.WZ + .055, M.WZ + .060) * (1 - su.S(p[:, 2], B + M.SPLIT - .035, B + M.SPLIT - .030))
def darker(by, grain=.12, seed=5):
    def f(m, g, k): m.c *= (by * (1 + grain * su.nz(g.P[k], 60, 3, seed)))[:, None]; m.r = np.clip(m.r + .06, 0, 1)
    return f
fy0, fy1, fz0, fz1 = M.W0 + .108, M.W1 - .038, M.WZ + .058, B + M.SPLIT - .032
frame = ar.framed([((fy0, fz0), (fy1, fz0)), ((fy1, fz0), (fy1, fz1)), ((fy1, fz1), (fy0, fz1)), ((fy0, fz1), (fy0, fz0)), ((M.W0 + .080, M.WZ + .045), (M.W0 + .080, B + M.SPLIT - .15))], much=.75)
rims = ar.framed([((M.R - .045, B + M.SPLIT - .014), (M.W0 - .03, B + M.SPLIT - .014)), ((M.R + .10, M.GT + .020), (M.W0 - .01, M.GT + .008)), ((M.R - .042, B - M.TAIL - .01), (M.R + .06, M.GT + .035)), ((M.W0 + .012, M.WZ + .012), (M.W1 - .025, M.WZ + .012)), ((M.W0 + .012, B + M.SPLIT - .15), (M.W0 + .012, M.WZ + .02)), ((M.W1 - .030, M.WZ + .02), (M.W1 - .030, B + M.SPLIT - .02))], much=.85, half=.0044)
hem = ar.framed([((M.R + .012, B + .036), (M.F - .012, B + .036)), ((M.R + .010, B + M.SPLIT + .02), (M.R + .010, B + .036)), ((M.F - .012, B + M.SPLIT + .02), (M.F - .012, B + .036)), ((M.R + .01, B + M.SPLIT + .010), (M.F - .01, B + M.SPLIT + .010))], much=.8, half=.0042)
# the stock: the sleeve gray like the rifle, below it a band of black pockets between pale ribs, the strut dark green
SLEEVE, y0, y1 = (75, 72, 63), -.310, -1.250
def sleeve(m, g, k):
    p, n = g.P[k], g.N[k]; behind = 1 - su.S(p[:, 1], y1 + .075, y1 + .085); up = su.S(p[:, 2] + .006 * su.nz(p, 20, 3, 88), B - .042, B - .030); w = np.maximum(up, behind * .75 * su.S(p[:, 2], -.02, .3)); m.c = su.mix(m.c, m.c * (np.asarray(ar.rgb(*SLEEVE)) / np.asarray(ar.rgb(*GREEN))), w)
    z0, z1 = B - .118, B - .046; on = (p[:, 2] > z0) * (p[:, 2] < z1) * (np.abs(p[:, 0]) > .06) * (p[:, 1] > y1 + .10) * (p[:, 1] < y0 - .02) * (np.abs(n[:, 0]) > .5); u = su.near(p[:, 1] - (y0 - .02), .128); v = np.minimum(np.abs(p[:, 2] - z0), np.minimum(np.abs(p[:, 2] - z1), np.abs(p[:, 2] - (z0 + z1) / 2))); rib = np.maximum(1 - su.S(u, .0045, .0075), 1 - su.S(v, .0030, .0055)); pocket = on * (1 - rib)
    m.c = su.mix(m.c, (.0055, .0065, .0050), .97 * pocket); m.h -= .006 * pocket; m.c = su.mix(m.c, ar.rgb(82, 84, 70), .75 * on * rib); m.r = su.mix(m.r, .8, .6 * pocket)
def valleys(m, g, k):
    """Between the guard's ribs the dirt lies, on their crests the skin is rubbed pale: thin lines on both shoulders."""
    p = g.P[k]; t = (p[:, 1] - G0 - .035) / pitch; q = t - np.floor(t); on = (t > 0) & (t < 10) & (np.abs(p[:, 0]) > .062); v = su.nz(p, 19, 4, 311); d = np.abs(q - .50) * pitch; line = (1 - su.S(d, .0025, .0070)) * on * (.35 + .65 * su.S(p[:, 2], B - .16, B + .02)); low = su.S(q, .54, .62) * (1 - su.S(q, .92, .99)) * on
    m.c = m.c * (1 - .42 * low * (.8 + .4 * v))[:, None]; m.c *= (1 - .30 * (1 - su.S(p[:, 2], B - .13, B + .06)))[:, None]; m.c = su.mix(m.c, ar.rgb(168, 161, 140), line * (.40 + .40 * su.S(v, -.5, .5))); m.r = su.mix(m.r, .5, .5 * line)
def seamline(m, g, k): m.c = su.mix(m.c, ar.rgb(134, 127, 108), .75 * (.7 + .3 * su.nz(g.P[k], 25, 3, 9))); m.r[:] = .7; m.m[:] = 0
def ribline(m, g, k):
    """The magazine's pressed ribs, rubbed light along their crests; between them scuffed and stained."""
    p, n = g.P[k], g.N[k]; r = np.abs(p[:, 0]) - M.MAG[2] / 2; v = su.nz(p, 15, 4, 411); w = su.S(r, .0022, .0052) * (np.abs(n[:, 0]) > .5) * (.26 + .26 * su.S(v, -.4, .5)); rim = su.S(r, .0004, .0022) * (1 - su.S(r, .0040, .0056)) * (np.abs(n[:, 0]) > .3) * (.35 + .55 * su.S(su.nz(p, 22, 4, 415), -.5, .3)); w = np.maximum(w, rim); m.c = su.mix(m.c, ar.rgb(150, 144, 137), w); m.r = su.mix(m.r, .40, .6 * w); b = su.S(su.nz(p, 9, 5, 412), .05, .75) * .34; m.c = su.mix(m.c, ar.rgb(98, 94, 90), b); d = su.S(su.nz(p, 12, 4, 413), .25, .9) * .45; m.c *= (1 - d)[:, None]

LOOKS = dict(
    upper=ar.calm(ano(3, UPPER, 1.2, [ar.rubbed((UW + .03, M.PORT[0] - .06, B), (.05, .07, .05), (.40, .33, .19), .75), hem, ar.dusty(.45, DUST)], .95), .30, THIN), rail=ar.calm(ano(5, (74, 77, 68), 1.2, (), .8), .6), portedge=ano(6, (118, 118, 108), 1.0), inside=L('dark', light=2.0),
    lower=ar.calm(ano(11, LOWER, 1.3, [ar.zone(FIELD, darker(.74)), frame, rims, marks, number, ar.dusty(.45, DUST)], .95), .30, WELL), well=L('dark', light=1.8), guardbar=ano(13, (92, 93, 80), 1.3), plate=pho(15, (84, 83, 74), 1.1), tube=ano(17, (74, 74, 62), 1.1), nut=pho(19, (90, 88, 74), 1.3, ar.notches(-.2, M.R - .026, (0, 0, B), 8, .030, .1185)), delta=ano(21, (112, 108, 92), 1.3, [ar.notches(G0 - .034, G0 + .001, (0, 0, B), 12, .013, .178), ar.dusty(.4, (.30, .24, .13))]),
    flap=ar.calm(pho(23, (100, 98, 84), .5, (), .45), .14), flapcatch=pho(24, (108, 106, 92)), rod=L('blued', seed=25), assist=pho(26, (112, 110, 96), 1.3), pin=pho(27, (118, 116, 102), 1.2), takepin=pho(28, (124, 122, 106), 1.3, pins), button=pho(29, (122, 119, 104), 1.3, ar.lines(1, [M.TAKE[0] - .004, M.TAKE[0] + .010, M.TAKE[0] + .024], .0026, .003)), catch=pho(30, (128, 124, 106), 1.2), boltcatch=pho(31, (132, 127, 106), 1.3), selector=pho(32, (142, 139, 122), 1.4, pointer),
    charge=ano(41, (70, 72, 66), 1.3, ar.rubbed((0, -.08, B + .16), (.13, .05, .03), (.22, .215, .18), .5)), latch=pho(42, (104, 102, 90), 1.4, ar.lines(1, [M.R - .010 + i * .0095 for i in range(4)], .0022, .003, where=lambda p, n: (p[:, 0] < -.125) * 1.0)), trigger=pho(43, (92, 90, 78)), carrier=L('bright', seed=44, light=.80, dirt=.6), bolt=L('bright', seed=45, light=1.0),
    barrel=pho(51, STEEL, .9, ar.sooty(1, SEAT - .16, SEAT + .02, .35), .30, line=(150, 160, 166)), cap=pho(52, (92, 89, 76), 1.1), gastube=L('stainless', seed=53, light=.6), sightbase=pho(54, (57, 55, 52), 1.1, (), .45, line=(140, 138, 130)), post=pho(55, (60, 58, 58)), loop=pho(56, (106, 103, 90), 1.2), muzzle=pho(57, (50, 51, 46), 1.1, ar.sooty(1, MUZ - .16, MUZ + .02, .5), .7), crown=pho(58, (58, 58, 52), 1.2, ar.sooty(1, MUZ - .3, MUZ, .5)), cutedge=pho(59, (34, 34, 31), 1.0, ar.sooty(1, MUZ - .4, MUZ - .1, .9)), washer=L('bright', seed=60, light=.45),
    guard=pol(61, CLAY, 1.0, [ar.waves(G0 + .035, pitch, 10, dark=.30, light=.0), valleys, ar.dusty(.25, DUST)], .5), guardband=pol(62, (92, 88, 74), 1.0, ar.dusty(.5, DUST), .7), seam=L('dark', then=seamline), shield=L('stainless', seed=63, light=.45, dirt=.9),
    grip=pol(71, OLIVE, 1.0, ar.grip_grain(M), .55, .58), stock=pol(72, GREEN, .75, [sleeve, ar.dusty(.07, DUST)], .55, line=(132, 136, 116)), lever=pol(73, (31, 36, 31), 1.0, (), .5, line=(132, 136, 116)), butt=L('rubber', seed=74, wear=1.1, colour=(.040, .044, .036)), stockloop=pho(75, (104, 101, 88), 1.2),
    handle=ano(81, HANDLE, 1.4, ar.dusty(.3, DUST), 1.0, scratches=34), groove=ano(82, (56, 58, 52), .7, (), .4), clamp=ano(83, (88, 89, 78), 1.4), wheel=pho(84, (58, 58, 55), 1.2, wheel, .3), knob=pho(85, (126, 124, 108), 1.3, (), .8), knobend=pho(86, (120, 118, 104), 1.2), leaf=pho(87, (52, 52, 48), 1.0, (), .5), ring=pho(88, (38, 38, 36), .4, (), .3),
    mag=ano(91, IRON, 1.2, [ribline, ar.mag_skin(M, 95, to=(.30, .285, .27)), thirty], .75, line=(150, 145, 138), scratches=40), magfoot=ano(92, (74, 71, 68), 1.2, (), .9, line=(150, 145, 138)), case=L('brass', seed=93), bullet=L('copper', seed=94))
