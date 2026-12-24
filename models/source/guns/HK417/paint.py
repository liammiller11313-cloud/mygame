"""paint.py: what every part of the HK417 is made of: after the owner's picture of the original: three grays. Stock and grip medium warm gray, upper half, guard and rail near black, the sight dark gray, the long straight magazine light aluminum with a seam down its middle; red marks at the selector, two lines of pale print on the well, a black zigzag of pits in the pad. Colours of toned() and rgb() 0..255 as on the picture, the others linear; heights in studs."""
import math, numpy as np, surface as su, marks as mk, shape as sh, ar15 as ar, ar15_long as al, gun
from gun import m as M, AIM, G0, G1, MUZ, SEAT, S0, S1, LEFT, RIGHT, UP, DOWN, BACK, FRONT
L, A = su.look, ar.A
HANDS = [((0, -.03, -.05), .19), ((0, 1.90, .33), .19)]
W, WW, UW, B = M.LW, M.WW, M.UW, M.B
BLACK, LOWER, WARM, LIGHT, SCOPE = (76, 74, 69), (86, 83, 78), (106, 102, 97), (139, 136, 127), (86, 83, 77)
sy, sz = M.SEL[0], B + M.SEL[1]
DARK, SHINE = (24, 23, 22), (146, 143, 136)

def picto(s):
    """White is safe: a bullet in front of the lever, where it points; red fires: a row of them above, one below at the end of a bow."""
    white, red = (mk.Canvas(-.20, .20, -.12, .12) for _ in range(2)); f = -1 if s < 0 else 1; mk.bullet(white, (f * .120, -.004), .058)
    [mk.bullet(red, (f * (-.020 + i * .034), .0600), .048) for i in range(3)]; mk.bullet(red, (f * .050, -.058), .048); q = np.linspace(math.radians(170), math.radians(262), 12); red.stroke([(f * .053 * math.cos(a), .053 * math.sin(a)) for a in q] + [(f * .024, -.055)], .0085)
    at = mk.flat((s * W, sy, sz), (s, 0, 0), depth=.004); return [mk.painted(white, at, (.66, .65, .60), .12), mk.painted(red, at, (.60, .035, .026), .10)]
def print_(s, a, b, seed, at=(.905, .315)):
    """Two lines of small pale print on the well: plain numbers."""
    cv = mk.Canvas(-.20, .20, -.07, .07); mk.text(cv, a, (0, .024), .032, middle=True, w=.0046, unsteady=.12); mk.text(cv, b, (0, -.024), .032, middle=True, w=.0046, unsteady=.12)
    return mk.painted(cv, mk.flat((s * WW, *at), (s, 0, 0), depth=.004), (.36, .35, .325), .30)

IN_WELL = lambda p, n: su.S(p[:, 2], M.WZ + .02, M.WZ + .08) * 1.0                                      # a thin wall is all edge to the renderer: what goes into the well is scratched, not silvered
def made(kind, seed, colour, wear, then, metal, rough, edge, k, line=SHINE, ink=.0, blot=.05):
    """A material by name, brought to a colour of the picture; edge: how much its edges are rubbed; ink: a fine dark line along them; every joint dark."""
    return L(kind, seed=seed, wear=wear * .8, then=[ar.toned(colour, metal, rough, blot, (1.03, 1.0, .96), seed=seed + 200, spread=.8), *([then] if callable(then) else then), *([ar.outlines(line, lo=.16, hi=.50, much=edge, wide=.14 * edge, spots=.18 * edge, seed=seed + 300)] if edge else []), *([ar.outlines(DARK, lo=.12, hi=.40, much=ink, wide=0, spots=0, metal=0, rough=.7, seed=seed + 400)] if ink else []), ar.joints(.70)], **k)
def ano(seed, colour, wear=1.0, then=(), edge=.45, rough=.52, ink=0, line=SHINE, **k): return made('anodized', seed, colour, wear, then, .45, rough, edge, k, line, ink)
def pho(seed, colour, wear=1.0, then=(), edge=.45, rough=.52, ink=0, line=SHINE, **k): return made('phosphate', seed, colour, wear, then, .55, rough, edge, k, line, ink)
def pol(seed, colour, wear=1.0, then=(), edge=.0, rough=.62, ink=.55, line=SHINE, **k): return made('polymer', seed, colour, wear, then, 0.0, rough, edge, k, line, ink)
pins = [ar.dimple([(W + .0085, .040, .442), (-W - .007, .040, .442), (WW + .0085, 1.160, .438), (-WW - .007, 1.160, .438)], .0105)]
THIN = lambda p, n: (np.abs(p[:, 0]) < .070) * (p[:, 2] > B + M.HUMP - .030) * 1.0
HINGE = lambda p, n: ((p[:, 0] > UW + .0015) & (np.abs(p[:, 2] - (B + M.PORT[2] - .012)) < .018) & (p[:, 1] > M.PORT[0] - .030) & (p[:, 1] < M.PORT[1] + .030)) * 1.0      # the two small ears that hold the cover's rod
WELL = lambda p, n: (np.abs(n[:, 1]) > .55) * ((np.abs(p[:, 1] - M.W1) < .035) | (np.abs(p[:, 1] - M.W0) < .035)) * 1.0

Y0, Y1 = -.310, -1.440; BY = Y1 + .175
web = [((-1.24, .450), (Y0 - .05, .450)), ((-1.02, .125), (-.880, .278)), ((-.880, .278), (-.700, .345)), ((-.700, .345), (-.450, .345)), ((-1.22, .425), (-.460, .425))]
def pits(m, g, k):
    """The black three-cornered pits down each flank of the pad, a zigzag of ribs between them, along its bowed back."""
    p, n = g.P[k], g.N[k]; b = np.where(p[:, 2] > .36, .62, .55) * (p[:, 2] - .36) ** 2 + Y1; u = (p[:, 1] - b - .022) / .058; pitch = .112; t = np.abs(((p[:, 2] + .02) / pitch) % 1 * 2 - 1); s = 2 * .058 / pitch
    d = np.abs(u - t) * .058 / (1 + s * s) ** .5; e = np.minimum(np.minimum(u, 1 - u) * .058, np.minimum(p[:, 2] - .0, .655 - p[:, 2])); w = su.S(np.minimum(d - .0035, e), 0, .0030) * (np.abs(n[:, 0]) > .55); m.c = su.mix(m.c, (.007, .007, .007), .97 * w); m.h -= .011 * w; m.r = su.mix(m.r, .85, w); m.m *= 1 - w
def magskin(m, g, k):
    """The brushed skin of the aluminum and a thin dark seam beside each pressed field."""
    p, n = g.P[k], g.N[k]; t = math.radians(gun.LEAN); f = (p[:, 1] - M.MAG[0]) * math.cos(t) + (p[:, 2] - B - M.SPLIT) * math.sin(t); s = -(p[:, 2] - B - M.SPLIT) * math.cos(t) + (p[:, 1] - M.MAG[0]) * math.sin(t); on = (np.abs(n[:, 0]) > .5) * (s > .38); w = (1 - su.S(np.abs(f + .007), .0050, .0085)) * on
    m.c = su.mix(m.c, (.030, .029, .026), .80 * w); m.h -= .003 * w; v = su.nz(su.V(p[:, 0] * 60, f * 80, s * 3), 1, 3, 77); m.c *= (1 + .07 * v)[:, None]; m.r += .03 * v
def teeth(axis):
    """A rail's crests are rubbed gray, its gaps stay black: so its teeth read from afar."""
    def f(m, g, k):
        p, n = g.P[k], g.N[k]; q = np.abs(p[:, 0]) - .144 - .030 if axis == 0 else np.where(p[:, 2] > B, p[:, 2] - (B + M.RAIL) + .012, (B - .200) - p[:, 2] + .012); w = su.S(q, 0, .008) * (.75 + .25 * su.nz(p, 20, 3, 501)); m.c = su.mix(m.c, ar.rgb(72, 70, 66) if axis == 0 else ar.rgb(74, 72, 68), w); d = su.S(-q, .004, .018); m.c *= (1 - .55 * d)[:, None]
    return f
def coin(points, axis, turn=.6, half=.013, wide=.0032):
    """A dark slot across a screw's head: points on flanks (axis 0)."""
    def f(m, g, k):
        p = g.P[k]
        for i, q in enumerate(points): v = p - np.asarray(q, np.float32); u = [v[:, j] for j in range(3) if j != axis]; a = turn + i * .7; w = (1 - su.S(np.abs(u[0] * math.cos(a) + u[1] * math.sin(a)), wide * .6, wide)) * (np.hypot(*u) < half) * (np.abs(v[:, axis]) < .02); m.c = su.mix(m.c, (.012, .012, .012), .92 * w); m.h -= .003 * w
    return f
gb = [A(s * .110, y, .452) for s in (1, -1) for y in (1.470, 1.720)]
STEP = [((.514, AIM - .10), (.514, AIM + .10))]
def ribbed(m, g, k):
    """The rubber round the eyepiece: fine rings."""
    p = g.P[k]; d = np.abs(su.near(p[:, 1] - .055, .0125)); w = (1 - su.S(d, .0016, .0034)) * (np.abs(p[:, 1] - .072) < .031) * (np.abs(g.N[k][:, 1]) < .5); m.h -= .003 * w; m.c *= (1 - .5 * w)[:, None]
LOOKS = dict(
    upper=ar.calm(ano(103, BLACK, 1.1, [ar.rubbed((UW + .04, M.PORT[0] - .040, B + .04), (.02, .030, .05), (.30, .27, .19), .22), ar.seams([((M.R + .02, B + M.SPLIT + .010), (M.F - .01, B + M.SPLIT + .010))]), ar.dusty(.25)], .55), .30, lambda p, n: np.maximum(THIN(p, n), 1.3 * HINGE(p, n))), rail=ar.calm(ano(105, (46, 45, 43), 1.0, teeth(2), .5), .5), portedge=ar.calm(ano(106, (92, 90, 86), 1.0), .25), inside=L('dark', light=2.6),
    lower=ar.calm(ano(111, LOWER, 1.1, [*picto(-1), *picto(1), print_(1, '7.62 x 51 MM', 'D 41720', 1), print_(-1, 'NO 417 0052', 'CAL 7.62', 2, (.985, .258)), ar.dusty(.25)], .60), .30, WELL), well=L('dark', light=1.8), guardbar=ano(113, (62, 60, 57), 1.3), plate=pho(115, (40, 40, 39), 1.1), tube=ano(117, (38, 38, 37), 1.0), nut=pho(119, (58, 57, 53), 1.3, ar.notches(-.35, M.R - .026, (0, 0, B), 8, .028, .1085)),
    flap=ar.calm(pho(123, (84, 81, 76), .5, (), .3), .15), flapcatch=pho(124, (70, 69, 66)), rod=pho(125, (40, 40, 39)), assist=pho(126, (96, 94, 88), 1.2), pin=pho(127, (74, 73, 70), 1.2), takepin=pho(128, (84, 82, 78), 1.3, pins), button=pho(129, (66, 65, 62), 1.2), catch=pho(130, (82, 80, 76), 1.2), boltcatch=pho(131, (78, 76, 72), 1.2), selector=pho(132, (118, 116, 110), 1.4), trigger=pho(143, (44, 44, 42), .9),
    charge=ano(141, (124, 121, 114), 1.3), latch=pho(142, (128, 125, 118), 1.3), carrier=L('stainless', seed=144, light=.50, then=ar.toned((146, 142, 134), .75, .42)), bolt=L('bright', seed=145, light=.8, then=ar.toned((128, 125, 118), .60, .52)),
    barrel=pho(151, (116, 113, 106), .9), gasblock=pho(154, (86, 84, 78), 1.2), regulator=pho(155, (96, 93, 87), 1.3, ar.sooty(1, 3.03, 3.10, .4)), muzzle=pho(157, (66, 64, 60), 1.1, ar.sooty(1, MUZ - .10, MUZ + .02, .4)), crown=pho(158, (60, 58, 56), 1.2, ar.sooty(1, MUZ - .2, MUZ, .5)), cutedge=pho(159, (30, 29, 28), 1.0, ar.sooty(1, MUZ - .3, MUZ - .1, .9)), washer=L('bright', seed=160, light=.35),
    rguard=ano(161, (62, 60, 57), 1.1, [ar.dusty(.25), ar.lines(2, [B + .118], .0040, .003, .6, lambda p, n: (np.abs(n[:, 0]) > .3))], .55), siderail=ar.calm(ano(162, (46, 45, 43), 1.0, teeth(0), .5), .5), vent=ano(163, (15, 15, 14), 1.0, edge=0), screw=pho(164, (88, 86, 82), 1.2), boltw=pho(167, (150, 147, 139), 1.0, coin(gb, 0, .4, .016), rough=.42),
    grip=pol(171, WARM, 1.0, [ar.zone(lambda p, n: np.full(len(p), .30), ar.grip_grain(M)), ar.seams([((-.125, -.326), (.19, -.334)), ((.262, .16), (.155, -.03)), ((.155, -.03), (.115, -.22))])]), stock=pol(172, WARM, .8, [ar.seams(web), ar.dusty(.12)]), stockslot=pol(176, (30, 30, 29), .5), lever=pol(173, (56, 54, 52), 1.0),
    pad=L('rubber', seed=174, colour=(.036, .035, .034), dust=.4, then=[ar.zone(lambda p, n: 1 - su.S(-n[:, 1], .55, .75), ar.toned((80, 78, 73), 0, .78, .05)), ar.zone(lambda p, n: su.S(-n[:, 1], .55, .75), ar.toned((36, 35, 34), 0, .86, .05)), ar.honeycomb(Y1), pits]), collar=pol(175, (44, 43, 41), 1.0),
    scope=ano(182, SCOPE, 1.0, [ar.dusty(.15), ar.seams([((.150, AIM + .058), (.495, AIM + .058)), ((.545, AIM + .058), (.765, AIM + .058))], half=.0026)], .50), eyepiece=L('rubber', seed=183, colour=(.040, .039, .037), dust=.35, then=[ar.toned((74, 72, 68), 0, .80, .05), ribbed]), objective=ar.calm(ano(184, (74, 72, 67), .6, ar.lines(1, [S1 - .072, S1 - .084], .0028, .003, .6)), .25), scopebore=ano(185, (30, 29, 28), .3, ar.lines(1, [S0 + .06 + i * .05 for i in range(17)], .0045, .003, .55), edge=0, rough=.85), mount=ano(181, (70, 68, 64), 1.3), knob=pho(186, (92, 90, 86), 1.2, coin([(.122, .330, .818), (.122, .700, .818)], 0)), swing=pho(187, (150, 146, 138), 1.1), cap=ar.calm(ano(188, (76, 74, 69), 1.0), .35), post=pho(189, (112, 110, 104), .8, edge=.2),
    mag=ar.calm(ano(191, LIGHT, 1.0, [magskin, ar.mag_skin(M, 195, to=(.33, .32, .30))], .5, line=(178, 175, 168), scratches=26), .12, IN_WELL), magfoot=ano(192, (122, 119, 112), 1.2), case=L('brass', seed=193), bullet=L('copper', seed=194))
