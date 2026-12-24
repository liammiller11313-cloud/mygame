"""paint.py: what every part of the MK11 is made of: after the owner's picture of the original: put together from pale and dark: stock and grip nearly white-gray, the receiver blue-black with violet, blue and rust stains, the guard dark green-black with one long pale ribbed cover, a copper brown ring behind it, the magazine gray above and sand below, a green-gray barrel that turns brown toward its muzzle. Colours of toned() and rgb() 0..255 as on the picture, the others linear; heights in studs."""
import math, numpy as np, surface as su, marks as mk, shape as sh, ar15 as ar, ar15_long as al, gun
from gun import m as M, AIM, G0, GC, G1, MUZ, YR, YF, LEFT, RIGHT, UP, DOWN, BACK, FRONT
L, A = su.look, ar.A
HANDS = [((0, -.05, -.05), .19), ((0, 2.05, .33), .20)]
W, WW, UW, B = M.LW, M.WW, M.UW, M.B
PALE, UPPER, LOWER, GREEN, COVER, COPPER = (160, 157, 142), (60, 55, 58), (51, 53, 62), (51, 54, 49), (168, 165, 154), (148, 118, 96)
sy, sz = M.SEL[0], B + M.SEL[1]
DARK, SHINE = (26, 25, 25), (140, 138, 134)

def made(kind, seed, colour, wear, then, metal, rough, edge, k, line=SHINE, ink=.0, blot=.07, spread=.8):
    return L(kind, seed=seed, wear=wear * .8, then=[ar.toned(colour, metal, rough, blot, (1.03, 1.0, .96), seed=seed + 200, spread=spread), *([then] if callable(then) else then), *([ar.outlines(line, lo=.16, hi=.50, much=edge, wide=.16 * edge, spots=.18 * edge, seed=seed + 300)] if edge else []), *([ar.outlines(DARK, lo=.12, hi=.40, much=ink, wide=0, spots=0, metal=0, rough=.7, seed=seed + 400)] if ink else []), ar.joints(.70)], **k)
def ano(seed, colour, wear=1.0, then=(), edge=.45, rough=.52, ink=0, line=SHINE, **k): return made('anodized', seed, colour, wear, then, .40, rough, edge, k, line, ink)
def pho(seed, colour, wear=1.0, then=(), edge=.45, rough=.52, ink=0, line=SHINE, **k): return made('phosphate', seed, colour, wear, then, .50, rough, edge, k, line, ink)
def pol(seed, colour, wear=1.0, then=(), edge=.0, rough=.64, ink=.0, line=SHINE, blot=.07, **k): return made('polymer', seed, colour, wear, then, 0.0, rough, edge, k, line, ink, blot, .35)
IN_WELL = lambda p, n: su.S(p[:, 2], M.WZ + .02, M.WZ + .08) * 1.0                                      # a thin wall is all edge to the renderer: what goes into the well is scratched, not silvered
def scuffs(seed, n=26, dark=(92, 86, 76), much=.55):
    """What pale polymer shows of its years: dark rubs and thin scratches, a gray cast where hands and straps lie."""
    def f(m, g, k):
        p, nn = g.P[k], g.N[k]; rng = np.random.default_rng(seed); c = int(min(su.area(g, k), 4) * n); su.scratch_steel(m, p, nn, su.scatter(rng, p, nn, c, (.03, .20), (.0008, .0017), (.0001, .0004), (0, 1, -.2), .5, .01), ar.rgb(*dark), .45) if len(p) and c else None
        v = .8 * su.nz(su.V(p[:, 0] * 9, p[:, 1] * 1.3, p[:, 2] * 9), 1, 4, seed + 1) + .4 * su.nz(p, 19, 4, seed + 2); w = su.S(v, -.9, 1.9) * much * .16 + su.S(su.nz(p, 38, 4, seed + 5) + .9 * g.halo[k], .85, 1.25) * much * .7; m.c = su.mix(m.c, ar.rgb(*dark), w); m.r += .05 * w
        e = su.S(1 - g.ao2[k], .30, .75) * .55; m.c = su.mix(m.c, ar.rgb(74, 68, 58), e)
    return f
def grain(m, g, k):
    """Hard polymer out of an old mold: fine pebbles all over, long faint rubs along the gun where it was carried and laid down, brown dirt that has settled in its pores toward the toe and under the edges."""
    p, n = g.P[k], g.N[k]; c = su.nz(p, 130, 2, 641); m.h += .0009 * c; m.c *= (1 + .035 * c)[:, None]; r_ = su.nz(su.V(p[:, 0] * 30, p[:, 1] * 2.2, p[:, 2] * 26), 1, 4, 643); w = su.S(r_, .35, 1.0); m.c = su.mix(m.c, m.c * .82, .26 * w); m.r -= .05 * w
    d = su.S(-n[:, 2], .2, .9) * .5 + su.S(-p[:, 1], 1.45, 1.90) * .30 * (.8 + .2 * su.nz(p, 24, 3, 647)); m.c = su.mix(m.c, ar.rgb(112, 98, 78), .55 * d); e = su.S(g.edge[k] * (1 + .5 * su.nz(p, 20, 3, 645)), .16, .46); m.c = su.mix(m.c, ar.rgb(96, 88, 74), .60 * e); m.r = su.mix(m.r, .48, .5 * e)
def gripskin(m, g, k):
    """Checkered cheeks and bars down the back, along the lean of the grip."""
    p, n = g.P[k], g.N[k]; a = np.asarray((-.53, -.85), np.float32); u = p[:, 1] * a[0] + p[:, 2] * a[1]; v = p[:, 1] * -a[1] + p[:, 2] * a[0] - .018; s_ = su.S(np.abs(n[:, 0]), .82, .95) * su.S(u, -.06, -.04) * (1 - su.S(u, .30, .32)) * (1 - su.S(np.abs(v), .084, .092))
    q = su.checker(u, v, .0190, 45, .70); m.h -= (.0036 * (1 - q) * s_).astype(np.float32); m.c = m.c * (1 - .34 * (1 - su.S(q, .1, .7)) * s_)[:, None]; back = su.S(-n[:, 1], .50, .75) * su.S(u, -.10, -.07) * (1 - su.S(u, .30, .33)); w = (1 - su.S(np.abs(su.near(u, .0230)) / .0115, .25, .60)) * back; m.h -= (.0034 * w).astype(np.float32); m.c = m.c * (1 - .45 * w)[:, None]
STAINS = [((None, 1.02, .63), (.32, .20, .13), (88, 62, 54), .75), ((None, .62, .66), (.30, .3, .10), (76, 60, 57), .55), ((None, .30, .56), (.3, .16, .10), (54, 62, 70), .50), ((None, .02, .64), (.3, .26, .10), (68, 63, 78), .55), ((None, .84, .74), (.3, .25, .06), (82, 68, 68), .40)]
LOWS = [((None, .95, .30), (.3, .20, .16), (60, 66, 80), .60), ((None, .42, .42), (.3, .24, .10), (74, 64, 82), .60), ((None, .36, .29), (.3, .12, .06), (84, 62, 72), .50), ((None, -.16, .44), (.3, .16, .12), (66, 61, 56), .75), ((None, .70, .22), (.3, .12, .12), (54, 66, 66), .50)]
def text(s, a, at, h=.034, colour=(.62, .61, .58), worn=.35, depth=.004):
    cv = mk.Canvas(-.30, .30, -.05, .05); mk.text(cv, a, (0, 0), h, middle=True, w=h * .14, unsteady=.12); return mk.painted(cv, mk.flat((s * at[2], at[0], at[1]), (s, 0, 0), depth=depth), colour, worn)
def selmarks(s):
    cv, red = mk.Canvas(-.28, .28, -.1, .1), mk.Canvas(-.28, .28, -.1, .1); f = -1 if s < 0 else 1; mk.text(cv, 'SAFE', (f * .164, .000), .030, middle=True, w=.0045); mk.text(red, 'SEMI', (0, .056), .030, middle=True, w=.0045); at = mk.flat((s * W, sy, sz), (s, 0, 0), depth=.004); return [mk.painted(cv, at, (.62, .61, .57), .2), mk.painted(red, at, (.55, .040, .030), .2)]
pins = [ar.dimple([(W + .0085, -.130, .425), (-W - .007, -.130, .425), (W - .012 + .0085, 1.178, .420), (-W + .012 - .007, 1.178, .420)], .0105)]
THIN = lambda p, n: (np.abs(p[:, 0]) < .070) * (p[:, 2] > B + M.HUMP - .030) * 1.0
HINGE = lambda p, n: ((p[:, 0] > UW + .0015) & (np.abs(p[:, 2] - (B + M.PORT[2] - .012)) < .018) & (p[:, 1] > M.PORT[0] - .030) & (p[:, 1] < M.PORT[1] + .030)) * 1.0      # the two small ears that hold the cover's rod
WELL = lambda p, n: (np.abs(n[:, 1]) > .55) * ((np.abs(p[:, 1] - M.W1) < .035) | (np.abs(p[:, 1] - M.W0) < .035)) * 1.0
def teeth(axis):
    def f(m, g, k):
        p = g.P[k]; q = np.abs(p[:, 0]) - .136 - .028 if axis == 0 else np.where(p[:, 2] > B, p[:, 2] - (B + M.RAIL) + .012, (B - .150) - p[:, 2] + .012); w = su.S(q, 0, .008) * (.75 + .25 * su.nz(p, 20, 3, 501)); m.c = su.mix(m.c, ar.rgb(66, 70, 62) if axis == 0 else ar.rgb(70, 70, 64), w); d = su.S(-q, .004, .018); m.c *= (1 - .55 * d)[:, None]
    return f
def grooves(m, g, k):
    """Dirt in the cover's grooves, a rubbed crest beside each."""
    p, n = g.P[k], g.N[k]; a0, a1 = G0 + .162, GC; q = (a1 - a0 - .13) / 11; t = (p[:, 1] - a0 - .100) / q - .5; d = np.abs(t - np.round(t)) * q; on = (t > -.4) & (t < 10.4) & (np.abs(n[:, 0]) > .3); w = (1 - su.S(d, .007, .015)) * on; m.c = su.mix(m.c, ar.rgb(116, 112, 100), .45 * w); m.r = su.mix(m.r, .8, .4 * w)
def plate(m, g, k):
    """The butt's fine checkering between its screws."""
    p, n = g.P[k], g.N[k]; on = su.S(-n[:, 1], .55, .8) * su.S(.098 - np.abs(p[:, 0]), 0, .004) * (np.maximum(su.S(.10 - p[:, 2], 0, .006) * su.S(p[:, 2] + .085, 0, .006) * su.S(np.abs(p[:, 2] + .030), .030, .036), su.S(p[:, 2] - .49, 0, .006) * su.S(.695 - p[:, 2], 0, .006) * su.S(np.abs(p[:, 2] - .62), .030, .036))); q = su.checker(p[:, 0], p[:, 2], .0205, 45, .70); m.h -= (.004 * (1 - q) * on).astype(np.float32); m.c = m.c * (1 - .5 * (1 - su.S(q, .1, .7)) * on)[:, None]
def turnedbrown(m, g, k):
    """Green-gray where it leaves the guard, warm brown-gray toward the crown."""
    p = g.P[k]; w = su.S(p[:, 1] + .10 * su.nz(p, 9, 4, 17), 3.62, 3.95); m.c = su.mix(m.c * np.asarray((.86, 1.03, .92), np.float32), m.c * np.asarray((1.20, 1.05, 1.0), np.float32), w)
def handled(m, g, k):
    """The ring's fine rings and the row of small cuts in its middle."""
    ar.lines(1, [G0 + .030, G0 + .060, G0 + .090, G0 + .120], .0024, .0025, .40)(m, g, k); ar.notches(G0 + .062, G0 + .088, (0, 0, B), 40, .012, .176, 4, .003)(m, g, k)
LOOKS = dict(
    upper=ar.calm(ano(303, UPPER, 1.1, [ar.patina(STAINS, 905, .30), ar.rubbed((UW + .03, M.PORT[0] - .06, B), (.05, .07, .05), (.34, .28, .16), .20), text(-1, '7.62 x 51', (.930, .608, UW), .032, (.50, .40, .38), .5), text(-1, 'MK 11', (.045, .608, UW), .036, worn=.10), ar.dusty(.2)], .55), .30, lambda p, n: np.maximum(THIN(p, n), 1.3 * HINGE(p, n))), rail=ar.calm(ano(305, (40, 40, 38), 1.0, teeth(2), .5), .5), portedge=ar.calm(ano(306, (92, 88, 84), 1.0), .25), inside=L('dark', light=2.6),
    lower=ar.calm(ano(311, LOWER, 1.1, [ar.patina(LOWS, 907, .35), *selmarks(-1), *selmarks(1), text(1, 'NO 1100 417', (.880, .330, WW), .034), text(1, 'CAL 7.62 MM', (.880, .280, WW), .034), text(-1, 'CAL 7.62', (.945, .275, WW), .034), ar.dusty(.2)], .55), .30, WELL), well=L('dark', light=1.8), guardbar=ano(313, (46, 47, 52), 1.3), plate=pho(315, (40, 40, 39), 1.1), tube=ano(317, (38, 38, 37), 1.0), nut=pho(319, (46, 46, 44), 1.3),
    flap=ar.calm(pho(323, (70, 66, 66), .5, (), .4), .15), flapcatch=pho(324, (60, 60, 60)), rod=pho(325, (40, 40, 40)), assist=pho(326, (74, 72, 72), 1.2), pin=pho(327, (92, 92, 88), 1.2), takepin=pho(328, (78, 77, 78), 1.3, pins), button=pho(329, (66, 65, 64), 1.2), catch=pho(330, (52, 44, 44), 1.2), boltcatch=pho(331, (112, 104, 102), 1.3), selector=pho(332, (96, 95, 95), 1.4), trigger=pho(343, (120, 118, 110), .9),
    charge=ano(341, (62, 60, 62), 1.3), latch=pho(342, (72, 70, 70), 1.3), carrier=L('stainless', seed=344, light=.50, then=ar.toned((136, 133, 128), .75, .42)), bolt=L('bright', seed=345, light=.8, then=ar.toned((120, 117, 112), .60, .52)),
    barrel=pho(351, (68, 70, 65), .9, turnedbrown, edge=.35), crown=L('bright', seed=358, light=.55), endblock=ano(354, (52, 50, 48), 1.2, ar.patina([((None, None, B + .17), (1, 1, .07), (40, 56, 48), .8), ((None, None, B), (1, 1, .08), (62, 54, 56), .6)], 911)), sleeve=pho(355, (40, 54, 47), 1.2), screw=pho(364, (92, 90, 88), 1.2),
    rguard=ano(361, GREEN, 1.1, [ar.dusty(.2)], .50), siderail=ar.calm(ano(362, (44, 47, 42), 1.0, teeth(0), .45), .5), cover=pol(365, COVER, .9, [grooves, scuffs(21, 30, (110, 104, 92), .6), ar.outlines((112, 103, 88), lo=.14, hi=.46, much=.70, wide=.16, spots=.22, metal=0, rough=.5, seed=651)]), coverlatch=pho(366, (74, 92, 84), 1.1), nutring=ano(367, COPPER, 1.2, [ar.dusty(.1), handled], .50, .50, line=(206, 172, 146)),
    grip=pol(371, (164, 160, 145), 1.0, [gripskin, grain, scuffs(23)]), stock=pol(372, PALE, .8, blot=.025, then=[ar.seams([((-.34, .700), (-1.86, .700))], .0022, .002), ar.zone(lambda p, n: su.S(p[:, 1], -1.05, -.30) * .45, ar.toned((118, 116, 102), 0, .62, .03)), grain, scuffs(25, 34)]), buttplate=pol(374, (52, 49, 46), 1.0, plate, rough=.74), trapdoor=pol(375, (58, 55, 52), 1.2, rough=.6), latchpin=pho(376, (104, 102, 98), 1.1), swivel=pho(377, (84, 82, 78), 1.2),
    foldbase=ano(381, (64, 58, 54), 1.2, line=(150, 142, 132)), foldleaf=pho(382, (62, 58, 54), 1.2, line=(150, 142, 132)), foldknob=pho(383, (74, 70, 66), 1.2), foldpin=pho(384, (96, 92, 88), 1.2), ring=pho(385, (40, 39, 38), .8), post=pho(386, (84, 82, 78), .8, ar.zone(lambda p, n: su.S(p[:, 2], AIM - .056, AIM - .052), ar.toned((242, 240, 226), 0, .6, .02))),
    mag=ar.calm(ano(391, (156, 154, 144), 1.0, [ar.mag_skin(M, 395, to=(.30, .295, .28))], .5, line=(196, 192, 182), scratches=30), .12, IN_WELL), magsand=pol(392, (196, 172, 142), 1.0, [ar.seams([((M.MAG[0] + .232, -.30), (M.MAG[0] + .232, .02)), ((M.MAG[0] - .232, -.33), (M.MAG[0] - .232, -.02))], .0028), scuffs(27, 40, (120, 100, 74), .7), ar.outlines((118, 96, 70), lo=.14, hi=.46, much=.7, wide=.12, spots=.12, metal=0, rough=.55, seed=641)]), magfoot=pol(393, (178, 156, 128), 1.0, [scuffs(28, 24, (110, 92, 70), .6)]), case=L('brass', seed=396), bullet=L('copper', seed=397))
