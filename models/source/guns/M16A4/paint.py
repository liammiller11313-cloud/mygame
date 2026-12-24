"""paint.py: what every part of the M16A4 is made of, after the owner's picture of the original: a rifle put together from three: a guard in pale sand, receivers in blue-gray steel with brown and copper stains, stock, grip, barrel and carry handle black, a silver magazine in a sand colored rubber boot. Colours of toned() and rgb() 0..255 as on the picture, the others linear; heights in studs."""
import numpy as np, surface as su, marks as mk, shape as sh, ar15 as ar, gun
from gun import m as M, AIM, G0, G1, MUZ, SEAT, S1, SA, SB, LEFT, RIGHT, UP, DOWN, BACK, FRONT
L, A = su.look, ar.A
HANDS = [((0, -.01, -.05), .19), ((0, 1.98, .36), .30), ((0, -.05, .72), .10)]
W, WW, UW, B = M.LW, M.WW, M.UW, M.B
BLUE, LOW, SAND, BLACK, COAL, SILVER, RUBBER = (95, 99, 106), (108, 109, 111), (160, 147, 135), (47, 47, 45), (55, 51, 49), (168, 165, 158), (161, 149, 127)
BROWN, COPPER, PALE, DUSTY = (104, 88, 78), (120, 94, 80), (150, 154, 162), (.17, .145, .11)
sy, sz = M.SEL[0], B + M.SEL[1]

# ── what is struck into it ───────────────────────────────────────────────────
marks, _ = ar.words([('BURST', (-.106, -.049), .028), ('SEMI', (0, .0560), .025), ('SAFE', (.094, -.049), .028)], mk.flat((-W, sy, sz), LEFT, depth=.004), (.6, .3), filled=(.60, .58, .53), worn=.25)
POINTER = mk.Canvas(-.04, .04, -.04, .04); POINTER.stroke([(0, -.006), (0, .0225)], .0042); POINTER.fill([(-.0100, .0125), (.0100, .0125), (0, .0255)]); pointer = mk.painted(POINTER, mk.flat((-W - .0245, sy, sz), LEFT, depth=.016), (.62, .60, .55), .10)          # the lever hangs down, its short end with the arrow stands at SEMI
number, _ = ar.words([('CAL 5.56', (0, .034), .032), ('641 2957', (0, -.022), .032)], mk.flat((-WW, .965, .285), LEFT, depth=.004), (.6, .4), deep=.0030)
WHEEL = mk.Canvas(-.32, .32, -.03, .03); [mk.text(WHEEL, t, (u, 0), .031, middle=True, w=.0042, unsteady=.2) for t, u in zip('4567834', np.linspace(-.27, .27, 7))]
def wheel(m, g, k):
    """The numbers stand upright on the rim and read from behind; ticks between them."""
    p = g.P[k]; a = np.arctan2(p[:, 0], -(p[:, 1] - .262)); q = WHEEL.at(a * .098, p[:, 2] - (AIM - .098)).astype(np.float32) * (np.hypot(p[:, 0], p[:, 1] - .262) > .090); su.fill(m, g, k, q, (.66, .65, .60), .15); t = su.near(a * .098 + .045, .090); w = (1 - su.S(t, .0022, .0040)) * (np.abs(p[:, 2] - (AIM - .098)) > .012); m.c *= (1 - .7 * w)[:, None]; m.h -= .002 * w

SHINE = (150, 148, 142)
def made(kind, seed, colour, wear, then, metal, rough, edge, k, blot=.10, line=SHINE, lo=.10, hi=.34, tint=(1.03, 1.0, .95), spread=1.0):
    """A material by name, brought to a colour of the picture; edge: how much its edges are rubbed; over that what is asked for; every joint dark."""
    k.pop('light', 0); return L(kind, seed=seed, wear=wear, then=[ar.toned(colour, metal, rough, blot, tint, seed=seed + 200, spread=spread), *([then] if callable(then) else then), *([ar.outlines(line, lo=lo, hi=hi, much=edge, wide=.35 * edge, spots=.10 * edge, seed=seed + 300)] if edge else []), ar.joints(.55, seed=seed + 400)], **k)
def ano(seed, colour, wear=1.0, then=(), edge=.6, rough=.50, line=SHINE, **k): return made('anodized', seed, colour, wear, then, .42, rough, edge, k, .12, line=line)
def pho(seed, colour, wear=1.0, then=(), edge=.5, rough=.50, line=SHINE, **k): return made('phosphate', seed, colour, wear, then, .55, rough, edge, k, line=line)
def pol(seed, colour, wear=1.0, then=(), edge=.3, rough=.62, line=(104, 102, 96), spread=1.0, **k): return made('polymer', seed, colour, wear, then, 0.0, rough, edge, k, line=line, spread=spread, blot=.10 * spread)
pins = [ar.dimple([(s * (W + (.0085 if s > 0 else .007)), M.PINS[0], B + M.PINZ) for s in (1, -1)] + [(s * (W - .012 + (.0085 if s > 0 else .007)), M.PINS[1], B + M.PINZ) for s in (1, -1)], .0105)]
THIN = lambda p, n: (np.abs(p[:, 0]) < .070) * (p[:, 2] > B + M.HUMP - .030) * 1.0                      # the back's flat top is a thin wall over the charging handle
WELL = lambda p, n: (np.abs(n[:, 1]) > .55) * ((np.abs(p[:, 1] - M.W1) < .035) | (np.abs(p[:, 1] - M.W0) < .035)) * 1.0      # so are the well's front and back walls

# the receivers' weather, where the picture has it: brown in front and along the seam, clean blue steel behind, a copper cast at the back corner, a pale well
upstain = ar.patina([((None, 1.03, B + .02), (9, .34, .15), BROWN, .85), ((None, .66, B - .03), (9, .26, .06), (128, 112, 100), .70), ((None, .27, B + .05), (9, .28, .05), (102, 111, 125), .60), ((None, .30, B - .035), (9, .22, .035), (74, 80, 92), .65), ((None, .0, B + .05), (9, .07, .20), (138, 122, 114), .60)], 501)
lowstain = ar.patina([((None, .985, .32), (9, .16, .24), (134, 139, 148), .85), ((None, .78, .33), (9, .075, .26), (146, 147, 149), .75), ((None, .47, .42), (9, .20, .10), (130, 122, 112), .70), ((None, .05, .42), (9, .20, .15), COPPER, .80), ((None, .29, .34), (9, .07, .08), (104, 82, 70), .70)], 541)
seamline = ar.seams([((M.R - .03, B + M.SPLIT - .006), (M.F - .01, B + M.SPLIT - .006))], .0030, .003)
step = ar.framed([((M.W0 + .125, .20), (M.W0 + .125, B + M.SPLIT - .03)), ((M.W0 + .125, B + M.SPLIT - .03), (M.W0 + .02, B + M.SPLIT - .03))], to=(178, 180, 184), half=.0030, much=.6)
def scallops(m, g, k):
    """Between the big ovals the metal is hollowed: a soft shade under each, a pale rim over it; stains in the sand where hands and oil have been."""
    p, n = g.P[k], g.N[k]; s0, s1 = G0 + .068, G1 - .080; q = (s1 - s0) / 11; u = su.near(p[:, 1] - s0 - q / 2, q); z = p[:, 2] - B; low = su.S(-z, .030, .045) * (np.abs(n[:, 0]) > .3)
    d = np.hypot(u / 1.05, (z + .088) * 1.25); rim = su.S(d, .046, .054) * (1 - su.S(d, .060, .072)); m.c = su.mix(m.c, m.c * .62, .75 * rim * low * su.S(-(z + .088), -.02, .03)); m.c = su.mix(m.c, np.minimum(m.c * 1.35 + .02, .8), .6 * rim * low * su.S(z + .088, .0, .03))
    v = su.nz(p, 4.5, 5, 611); w = su.S(v + .35 * su.nz(p, 19, 4, 612), .15, .9); m.c = su.mix(m.c, m.c * np.asarray((.76, .70, .66), np.float32), .55 * w); b = su.S(-z, .06, .19) * .28; m.c *= (1 - b)[:, None]
def crowns(m, g, k):
    """The rail's teeth: rubbed pale on top, dirt between them."""
    p = g.P[k]; q = np.abs(p[:, 2] - B); up = np.where(p[:, 2] > B, (p[:, 2] - B - (.177 if p[0, 1] > G0 else M.RAIL)), 0); w = su.S(up, -.012, -.003) * (p[:, 2] > B); d = su.S(-up, .016, .026) * (p[:, 2] > B); m.c = su.mix(m.c, np.minimum(m.c * 1.28 + .02, .7), .6 * w * (.6 + .5 * su.nz(p, 20, 3, 621))); m.c *= (1 - .5 * d)[:, None]
def guardrail(m, g, k):
    front = g.P[k][:, 1] > G0; q = np.asarray(ar.rgb(*SAND)) / np.asarray(ar.rgb(*BLUE)); m.c = su.mix(m.c, m.c * q, front.astype(np.float32)); m.m = np.where(front, m.m * .45, m.m); crowns(m, g, k); p = g.P[k]; v = su.nz(p, 5, 4, 631); m.c = su.mix(m.c, m.c * np.asarray((.80, .70, .62), np.float32), .5 * su.S(v, .0, .8) * ~front)
butt = [ar.lines(2, np.arange(.0, .66, .0185), .0030, .0045, .55, where=lambda p, n: (n[:, 1] < -.5) * 1.0)]
def ridges(m, g, k):
    """The magazine's pressed ribs: rubbed bright on their crests, gray dirt beside them; long scuffs from the well."""
    p, n = g.P[k], g.N[k]; r = np.abs(p[:, 0]) - M.MAG[2] / 2; v = su.nz(p, 15, 4, 711); on = np.abs(n[:, 0]) > .4; w = su.S(r, .0025, .0050) * on * (.35 + .3 * su.S(v, -.4, .5)); m.c = su.mix(m.c, ar.rgb(214, 211, 204), w); m.r = su.mix(m.r, .32, .6 * w); c = np.abs(p[:, 1] - 0); e = su.S(r, .0002, .0012) * (1 - su.S(r, .0016, .0032)) * on; m.c *= (1 - .45 * e)[:, None]; b = su.S(su.nz(p, 7, 5, 712), .0, .8) * .40; m.c = su.mix(m.c, ar.rgb(126, 121, 112), b)
def pullmarks(m, g, k):
    p = g.P[k]; t = su.near(p[:, 2] + .30 * p[:, 1], .0155); w = (1 - su.S(t, .0020, .0040)) * (np.abs(p[:, 0]) < .040) * (g.N[k][:, 1] > .5) * (p[:, 2] < -.52); m.h -= .003 * w; m.c *= (1 - .45 * w)[:, None]
def tip(m, g, k):
    p = g.P[k]; w = su.S(p[:, 2], AIM - .014, AIM - .010); m.c = su.mix(m.c, (.74, .72, .62), .95 * w); m.m *= 1 - w; m.r = su.mix(m.r, .6, w)
nuts = [(-.093, y, B + M.RAIL - .002) for y in (.372, 1.112)] + [(.093, y, B + M.RAIL - .002) for y in (.372, 1.112)]

BEHIND = lambda p, n: (n[:, 1] < -.60) * (p[:, 1] < .16) * 1.0                                          # the slanted back of the sight's block: what its player looks at all day
back = [ar.zone(BEHIND, ar.dimple([(0, .0540, .8470)], .0135)), ar.lines(2, [.8130], .0030, .0035, .6, where=BEHIND), ar.zone(BEHIND, ar.outlines((128, 122, 112), lo=.06, hi=.30, much=.6, wide=.5, spots=.35, seed=683))]
LOOKS = dict(
    upper=ar.calm(ano(603, BLUE, 1.1, [upstain, ar.rubbed((UW + .03, M.PORT[0] - .06, B), (.05, .07, .05), (.40, .33, .19), .75), seamline, ar.dusty(.3, DUSTY)], .7, line=(168, 172, 180)), .30, THIN), rail=ar.calm(ano(605, BLUE, 1.0, guardrail, .5, line=(196, 184, 164)), .5), portedge=ano(606, (150, 152, 156), 1.0), inside=L('dark', light=4.0),
    lower=ar.calm(ano(611, LOW, 1.2, [lowstain, step, marks, number, ar.dusty(.3, DUSTY)], .7, line=(176, 177, 180)), .30, WELL), well=L('dark', light=1.8), guardbar=ano(613, BLACK, 1.2, (), .5), tube=ano(617, (84, 86, 90), 1.1), delta=ano(621, (136, 132, 124), 1.2, [ar.notches(M.F - .01, M.F + .047, (0, 0, B), 14, .012, .145), ar.patina([((None, 1.22, B), (9, .035, .2), (126, 118, 94), .8)], 561), ar.dusty(.4, DUSTY)]),
    flap=ar.calm(pho(623, (104, 100, 98), .5, (), .45), .14), flapcatch=pho(624, (92, 92, 94)), rod=L('blued', seed=625), assist=pho(626, (84, 84, 86), 1.3), pin=pho(627, (120, 116, 110), 1.2), takepin=pho(628, (116, 104, 94), 1.3, pins), button=pho(629, (110, 110, 112), 1.3, ar.lines(1, [M.TAKE[0] - .004, M.TAKE[0] + .010, M.TAKE[0] + .024], .0026, .003)), catch=pho(630, (122, 120, 118), 1.2), boltcatch=pho(631, (66, 60, 58), 1.3), selector=pho(632, (64, 60, 58), 1.4, pointer),
    charge=ano(641, (78, 80, 86), 1.3, ar.rubbed((0, -.03, B + .15), (.13, .05, .03), (.26, .25, .23), .5)), latch=pho(642, (64, 62, 62), 1.4, ar.lines(1, [M.R - .010 + i * .0095 for i in range(4)], .0022, .003, where=lambda p, n: (p[:, 0] < -.125) * 1.0)), trigger=pho(643, (54, 52, 50)), carrier=L('bright', seed=644, light=.75, dirt=.6), bolt=L('bright', seed=645, light=1.0),
    barrel=pho(651, (51, 50, 48), .9, ar.sooty(1, SEAT - .16, SEAT + .02, .35), .35), gastube=L('stainless', seed=653, light=.6), sightbase=pho(654, (56, 53, 50), 1.1, ar.rusty([(s * .04, y, B - .05) for s in (1, -1) for y in (SA + .02, SB - .036)], .022, .5), .55), post=pho(655, (70, 68, 66), .6, tip, .2), muzzle=pho(657, (44, 44, 42), 1.1, ar.sooty(1, MUZ - .16, MUZ + .02, .5), .6), crown=pho(658, (58, 57, 54), 1.2, ar.sooty(1, MUZ - .3, MUZ, .5)), cutedge=pho(659, (30, 30, 29), 1.0, ar.sooty(1, MUZ - .4, MUZ - .1, .9)), washer=L('bright', seed=660, light=.35),
    rguard=ano(661, SAND, .9, [scallops, ar.dusty(.2, (.20, .15, .10))], .55, .58, line=(214, 202, 182)), cover=pol(662, (164, 151, 137), 1.0, [ar.patina([((None, 1.62, B + .01), (9, .20, .05), (150, 128, 106), .6), ((None, 2.45, B + .01), (9, .25, .05), (150, 132, 116), .5)], 571)], .45, .55, line=(216, 204, 184)), slotedge=ano(663, (92, 80, 66), .8, (), .3), ovaledge=ano(664, (62, 54, 46), .8, (), .3), shield=L('stainless', seed=665, light=.20, dirt=.9), screw=pho(666, (112, 104, 94), 1.2),
    grip=pol(671, COAL, 1.0, [ar.zone(lambda p, n: np.full(len(p), .7), ar.grip_grain(M)), ar.grain_frame(), ar.patina([((None, -.10, -.18), (9, .14, .12), (70, 62, 54), .5)], 583)], .35, .62), stock=pol(672, BLACK, 1.0, [ar.patina([((None, -1.55, .3), (9, .12, .4), (60, 57, 52), .45)], 581), ar.dusty(.05, DUSTY)], .85, .60, line=(122, 120, 112), spread=.5), buttplate=pol(673, (47, 47, 45), 1.1, butt, .7, .70, line=(116, 114, 106)), trapdoor=pho(674, (84, 82, 78), 1.3, (), .9), latchpin=pho(675, (128, 124, 118), 1.2), swivelbed=pho(676, (60, 58, 55), 1.0), swivel=pho(677, (80, 77, 73), 1.3),
    handle=ano(681, (55, 53, 51), 1.3, [*back, ar.rusty(nuts, .046, .65), ar.rusty([(-.09, .262, AIM - .048)], .030, .35), ar.dusty(.3, DUSTY)], .75, line=(134, 130, 124), scratches=26), groove=ano(682, (42, 41, 40), .7, (), .35), clamp=ano(683, (57, 55, 53), 1.3, [ar.rusty(nuts, .062, .8)], .7, line=(134, 130, 124)), wheel=pho(684, (50, 50, 49), 1.2, wheel, .3), knob=pho(685, (104, 97, 90), 1.3, [ar.rusty(nuts, .034, .6)], .7), knobend=pho(686, (44, 43, 42), 1.2, ar.slits((-.107, .262, AIM - .012), LEFT, (.8, .6), .022, .0034), .8), leaf=pho(687, (50, 49, 47), 1.0, (), .5), ring=pho(688, (36, 36, 35), .4, (), .3),
    mag=ano(691, SILVER, 1.0, [ridges, ar.mag_skin(M, 695, to=(.52, .51, .49))], .5, .42, line=(208, 206, 200), scratches=30), magfoot=ano(692, SILVER, 1.2), boot=pol(696, RUBBER, 1.0, [ar.patina([((None, .95, -.55), (9, .25, .12), (138, 118, 90), .6)], 591), ar.dusty(.35, (.14, .10, .06))], .4, .76, line=(196, 180, 148)), bootfield=pol(697, (155, 138, 112), 1.0, (), .4, .78, line=(196, 180, 148)), strap=pol(698, RUBBER, 1.0, [pullmarks, ar.dusty(.35, (.14, .10, .06))], .4, .76, line=(196, 180, 148)), case=L('brass', seed=693), bullet=L('copper', seed=694))
