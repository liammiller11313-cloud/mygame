"""paint.py: what every part of the HK416D is made of: after the owner's picture of the original: it lives from three grays. Stock, grip and front grip medium warm gray, upper half, rail and holo sight near black, the magazine light aluminum with two dark lines; the lower half between them, red marks at the selector, a pale label on the well, a fine dark line in every joint. Colours of toned() and rgb() 0..255 as on the picture, the others linear; heights in studs."""
import math, numpy as np, surface as su, marks as mk, shape as sh, ar15 as ar, gun
from gun import m as M, AIM, G0, G1, MUZ, SEAT, S0, S1, LEFT, RIGHT, UP, DOWN, BACK, FRONT
L, A = su.look, ar.A
HANDS = [((0, -.03, -.05), .19), ((0, 1.965, .06), .19)]
W, WW, UW, B = M.LW, M.WW, M.UW, M.B
BLACK, LOWER, WARM, LIGHT = (49, 48, 46), (83, 81, 76), (102, 98, 94), (134, 131, 123)
sy, sz = M.SEL[0], B + M.SEL[1]

# ── the marks of the selector: white is safe, red fires ──────────────────────
def picto(s):
    """Signs round the axle, where the original has them: a white bullet in front of the lever (safe: there it points), three red ones above it, behind it a red bow that runs down to a single red one."""
    white, red = (mk.Canvas(-.20, .20, -.12, .12) for _ in range(2)); f = -1 if s < 0 else 1; mk.bullet(white, (f * .118, -.004), .056)                 # seen from its own side the muzzle lies to the right on the right, to the left on the left
    [mk.bullet(red, (f * (-.002 + i * .034), .0585), .046) for i in range(3)]; mk.bullet(red, (f * .052, -.056), .048); q = np.linspace(math.radians(172), math.radians(262), 12); red.stroke([(f * .052 * math.cos(a), .052 * math.sin(a)) for a in q] + [(f * .026, -.053)], .0085)
    at = mk.flat((s * W, sy, sz), (s, 0, 0), depth=.004); return [mk.painted(white, at, (.66, .65, .60), .12), mk.painted(red, at, (.60, .035, .026), .10)]
number, _ = ar.words([('5.56 MM', (0, .030), .036), ('D 41603', (0, -.028), .036)], mk.flat((-WW, .900, .300), LEFT, depth=.004), (.6, .4), deep=.0030)

# the small pale label on the well's right side: bars and numbers, nothing to read
LABEL = mk.Canvas(-.17, .17, -.07, .07); rng = np.random.default_rng(7); u = -.140
while u < .135: w = float(rng.choice([.0060, .0060, .0120])); LABEL.fill([(u, .004), (u + w, .004), (u + w, .046), (u, .046)]); u += w + float(rng.choice([.0140, .0190]))
mk.text(LABEL, '0416 556', (0, -.026), .034, middle=True, w=.0052, unsteady=.1)
label = mk.painted(LABEL, mk.flat((WW, .860, .330), RIGHT, depth=.004), (.42, .405, .375), .25)

DARK, SHINE = (24, 23, 22), (142, 139, 133)
def made(kind, seed, colour, wear, then, metal, rough, edge, k, line=SHINE, ink=.0, blot=.05):
    """A material by name, brought to a colour of the picture; edge: how much its edges are rubbed; ink: a fine dark line along them, as the picture has it; every joint dark."""
    return L(kind, seed=seed, wear=wear * .8, then=[ar.toned(colour, metal, rough, blot, (1.03, 1.0, .96), seed=seed + 200, spread=.8), *([then] if callable(then) else then), *([ar.outlines(line, lo=.16, hi=.50, much=edge, wide=.14 * edge, spots=.18 * edge, seed=seed + 300)] if edge else []), *([ar.outlines(DARK, lo=.12, hi=.40, much=ink, wide=0, spots=0, metal=0, rough=.7, seed=seed + 400)] if ink else []), ar.joints(.70)], **k)
def ano(seed, colour, wear=1.0, then=(), edge=.45, rough=.52, ink=0, line=SHINE, **k): return made('anodized', seed, colour, wear, then, .45, rough, edge, k, line, ink)
def pho(seed, colour, wear=1.0, then=(), edge=.45, rough=.52, ink=0, line=SHINE, **k): return made('phosphate', seed, colour, wear, then, .55, rough, edge, k, line, ink)
def pol(seed, colour, wear=1.0, then=(), edge=.0, rough=.62, ink=.55, line=SHINE, **k): return made('polymer', seed, colour, wear, then, 0.0, rough, edge, k, line, ink)
pins = [ar.dimple([(s * (W + (.0085 if s > 0 else .007)), M.PINS[0], B + M.PINZ) for s in (1, -1)] + [(s * (W - .012 + (.0085 if s > 0 else .007)), M.PINS[1], B + M.PINZ) for s in (1, -1)], .0105)]

THIN = lambda p, n: (np.abs(p[:, 0]) < .070) * (p[:, 2] > B + M.HUMP - .030) * 1.0                      # the back's flat top is a thin wall over the charging handle
WELL = lambda p, n: (np.abs(n[:, 1]) > .55) * ((np.abs(p[:, 1] - M.W1) < .035) | (np.abs(p[:, 1] - M.W0) < .035)) * 1.0      # so are the well's front and back walls

Z0, Y0, Y1 = -.200, -.200, -1.450
BY = Y1 + .165                                                  # where the pad begins
def slot(y0, y1, z0, z1):
    """A long black recess in the stock's flank."""
    def f(m, g, k): p = g.P[k]; w = su.S(np.minimum(np.minimum(p[:, 1] - y0, y1 - p[:, 1]), np.minimum(p[:, 2] - z0, z1 - p[:, 2])), 0, .004) * (np.abs(g.N[k][:, 0]) > .5); m.c = su.mix(m.c, (.008, .008, .008), .95 * w); m.h -= .008 * w; m.r = su.mix(m.r, .85, w)
    return f
web = [((BY + .03, .452), (Y0 - .02, .452)), ((-1.16, .300), (-.930, .300)), ((-.930, .300), (-.895, .335)), ((-1.16, .215), (-1.010, .215)), ((-1.010, .215), (-.960, .262)), ((-1.16, .130), (-1.085, .130)), ((-1.085, .130), (-1.035, .180)), ((-1.18, .480), (-1.18, .690)), ((-1.225, .480), (-1.225, .690)), ((-.30, .480), (-.30, .690))]
def maglines(m, g, k):
    """The two thin dark lines beside the pressed panel, and the brushed skin of the aluminum."""
    p, n = g.P[k], g.N[k]; r = np.abs(p[:, 0]) - M.MAG[2] / 2; on = np.abs(n[:, 0]) > .5; w = su.S(r, .0012, .0021) * (1 - su.S(r, .0036, .0046)) * on; m.c = su.mix(m.c, (.020, .019, .018), .85 * w); m.h -= .002 * w
    v = su.nz(su.V(p[:, 0] * 60, p[:, 1] * 70, p[:, 2] * 3), 1, 3, 77); m.c *= (1 + .07 * v)[:, None]; m.r += .03 * v
def ring(points, r0, r1, colour=(.007, .007, .007)):
    """A black ring round a screw's head."""
    def f(m, g, k):
        p = g.P[k]
        for q in points: d = np.hypot(p[:, 1] - q[0], p[:, 2] - q[1]); w = su.S(d, r0 - .002, r0) * (1 - su.S(d, r1, r1 + .003)) * (p[:, 0] > .10); m.c = su.mix(m.c, colour, .93 * w); m.r = su.mix(m.r, .8, w)
    return f
def teeth(axis):
    """A rail's crests are rubbed gray, its gaps stay black: so its teeth read from afar."""
    def f(m, g, k):
        p, n = g.P[k], g.N[k]; q = np.abs(p[:, 0]) - .148 - .034 if axis == 0 else np.where(p[:, 2] > B, p[:, 2] - (B + M.RAIL) + .012, (B - .225) - p[:, 2] + .012); w = su.S(q, 0, .008) * (.75 + .25 * su.nz(p, 20, 3, 501)); m.c = su.mix(m.c, ar.rgb(77, 75, 71) if axis == 0 else ar.rgb(62, 60, 57), w); d = su.S(-q, .006, .020); m.c *= (1 - .45 * d)[:, None]
    return f
def lowvents(m, g, k):
    """On the slope under the side rail a row of long black openings between the two screws, a pale lip under each, as on the original."""
    p, n = g.P[k], g.N[k]; a, b = G0 + .130, G1 - .140; q = (b - a) / 4; u = np.abs(su.near(p[:, 1] - a - q / 2, q)); z = p[:, 2] - (B - .103); on = (n[:, 2] < -.2) * (np.abs(n[:, 0]) > .3) * (p[:, 1] > a) * (p[:, 1] < b)
    d = np.hypot(np.maximum(u - q * .36, 0), z); w = (1 - su.S(d, .0135, .0160)) * on; lip = su.S(d, .0150, .0170) * (1 - su.S(d, .0190, .0215)) * on * (z < 0); m.c = su.mix(m.c, (.0045, .0045, .0045), .96 * w); m.h -= .010 * w; m.r = su.mix(m.r, .9, w); m.c = su.mix(m.c, ar.rgb(98, 95, 90), .55 * lip)
DIALS = ((.655, 1.000), (.785, .966))
def cross(m, g, k):
    """The dials' heads: a gray face, a slot for a coin across it, the rim black."""
    p = g.P[k]
    for y, z in DIALS: a, b = p[:, 1] - y, p[:, 2] - z; d = np.hypot(a, b); on = d < .05; w = su.S(d, .0290, .0325) * on; m.c = su.mix(m.c, (.008, .008, .008), .93 * w); c = (1 - su.S(np.abs(a * .8 - b * .6), .0032, .0050)) * (d < .0245); m.c = su.mix(m.c, (.012, .012, .012), .9 * c); m.h -= .003 * c
LOOKS = dict(
    upper=ar.calm(ano(103, BLACK, 1.1, [ar.rubbed((UW + .03, M.PORT[0] - .06, B), (.05, .07, .05), (.30, .27, .19), .16), ar.seams([((M.R + .02, B + M.SPLIT + .010), (M.F - .01, B + M.SPLIT + .010))]), ar.dusty(.25)], .55), .30, THIN), rail=ar.calm(ano(105, (41, 40, 39), 1.0, teeth(2), .5), .5), portedge=ano(106, (92, 90, 86), 1.0), inside=L('dark', light=1.6),
    lower=ar.calm(ano(111, LOWER, 1.1, [*picto(-1), *picto(1), number, label, ar.seams([((M.W0 + .085, M.WZ + .05), (M.W0 + .085, B + M.SPLIT - .15))]), ar.dusty(.25)], .60), .30, WELL), well=L('dark', light=1.8), guardbar=ano(113, (54, 53, 50), 1.3), plate=pho(115, (40, 40, 39), 1.1), tube=ano(117, (38, 38, 37), 1.0), nut=pho(119, (46, 46, 44), 1.3, ar.notches(-.25, M.R - .026, (0, 0, B), 8, .030, .1185)),
    flap=ar.calm(pho(123, (100, 97, 92), .4, (), .3), .12), flapcatch=pho(124, (70, 69, 66)), rod=pho(125, (40, 40, 39)), assist=pho(126, (126, 123, 116), 1.2), pin=pho(127, (74, 73, 70), 1.2), takepin=pho(128, (84, 82, 78), 1.3, pins), button=pho(129, (66, 65, 62), 1.2), catch=pho(130, (82, 80, 76), 1.2), boltcatch=pho(131, (78, 76, 72), 1.2), selector=pho(132, (118, 116, 110), 1.4),
    charge=ano(141, (124, 121, 114), 1.3), latch=pho(142, (128, 125, 118), 1.3), trigger=pho(143, (36, 36, 35), .9), carrier=L('stainless', seed=144, light=.50, then=ar.toned((138, 134, 128), .75, .42)), bolt=L('bright', seed=145, light=.95),
    barrel=pho(151, (52, 51, 49), .9), gasblock=pho(154, (74, 72, 68), 1.2), regulator=pho(155, (78, 76, 72), 1.3, ar.sooty(1, 2.95, 3.02, .4)), muzzle=pho(157, (90, 87, 82), 1.1, ar.sooty(1, MUZ - .10, MUZ + .02, .4)), crown=pho(158, (60, 58, 56), 1.2, ar.sooty(1, MUZ - .3, MUZ, .5)), cutedge=pho(159, (32, 31, 30), 1.0, ar.sooty(1, MUZ - .4, MUZ - .1, .9)), washer=L('bright', seed=160, light=.35),
    rguard=ano(161, (40, 40, 38), 1.1, [ar.dusty(.25), lowvents], .55), siderail=ar.calm(ano(162, (40, 39, 38), 1.0, teeth(0), .5), .5), vent=ano(163, (17, 17, 16), 1.0), screw=pho(164, (88, 86, 82), 1.2),
    foregrip=pol(165, WARM, .9, ar.dusty(.15)), footcap=pol(166, (46, 45, 43), .9),
    grip=pol(171, WARM, 1.0, [ar.zone(lambda p, n: np.full(len(p), .55), ar.grip_grain(M)), ar.seams([((-.20, -.372), (.13, -.394))])]), stock=pol(172, WARM, .8, [ar.seams(web), slot(-1.130, -.885, .392, .428), ar.dusty(.12)]), lever=pol(173, (50, 49, 47), 1.0),
    pad=L('rubber', seed=174, colour=(.036, .035, .034), dust=.4, then=[ar.zone(lambda p, n: 1 - su.S(-n[:, 1], .35, .60), ar.toned((93, 89, 85), 0, .78, .05)), ar.zone(lambda p, n: su.S(-n[:, 1], .35, .60), ar.toned((36, 35, 34), 0, .86, .05)), ar.honeycomb(Y1), ar.zigzag(BY - .070, BY - .004, -.015, .635, .1083)]), collar=pol(175, (90, 87, 83), 1.0),
    mount=ano(181, (52, 51, 49), 1.3), holo=ano(182, (65, 62, 59), 1.0, ring(DIALS, .040, .050), .55), hood=ano(183, (61, 59, 56), 1.2, ring(DIALS, .040, .050), .6), window=ano(184, (30, 30, 29), .5), cap=pol(185, (96, 94, 90), 1.0), knob=pho(186, (92, 90, 86), 1.2), dial=pho(187, (116, 113, 108), 1.0, cross),
    mag=ano(191, LIGHT, 1.0, [maglines, ar.mag_skin(M, 195, to=(.33, .32, .30))], .5, line=(176, 173, 166), scratches=26), magfoot=ano(192, (118, 115, 109), 1.2), case=L('brass', seed=193), bullet=L('copper', seed=194))
