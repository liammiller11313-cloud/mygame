"""paint.py: what every part of the HK416A5 is made of, after the owner's picture of the original: a dark green-gray rifle that has seen years: the stock the greenest, the rail green-black with pale worn teeth, lower half, grip and ribbed magazine gray-black, barrel, gas block and the lone front sight bare light steel, fine pale scratches everywhere. Colours of toned() and rgb() 0..255 as on the picture, the others linear; heights in studs."""
import math, numpy as np, surface as su, marks as mk, shape as sh, ar15 as ar, gun
from gun import m as M, AIM, G0, G1, MUZ, SEAT, RB, YR, YF, TOP, S0, S1, LEFT, RIGHT, UP, DOWN, BACK, FRONT
L, A = su.look, ar.A
HANDS = [((0, -.01, -.05), .19), ((0, 1.78, .33), .30), ((0, -.08, .76), .10)]
W, WW, UW, B = M.LW, M.WW, M.UW, M.B
UPPER, GUARD, STOCK, LOW, GRIP, MAG, STEEL = (66, 65, 56), (77, 76, 66), (50, 53, 38), (68, 65, 62), (78, 76, 69), (83, 80, 76), (152, 149, 139)
PALE, STRAW, DUSTY = (158, 160, 140), (150, 146, 118), (.14, .125, .085)
sy, sz = M.SEL[0], B + M.SEL[1]

# ── the marks round the selector: white is safe, one red one, three red ones; the lever points at the three ──────────────
def picto(s):
    white, red = (mk.Canvas(-.20, .20, -.12, .12) for _ in range(2)); f = -1 if s < 0 else 1; at = lambda a, r: (f * r * math.cos(math.radians(a)), r * math.sin(math.radians(a)))
    mk.bullet(white, at(40, .100), .044); mk.bullet(red, at(0, .112), .040); x, z = at(-35, .150); [mk.bullet(red, (x + f * .025 * (i - 1), z + .004), .036) for i in range(3)]
    q = mk.flat((s * W, sy, sz), (s, 0, 0), depth=.004); return [mk.painted(white, q, (.66, .65, .60), .15), mk.painted(red, q, (.52, .035, .026), .15)]
number, _ = ar.words([('5.56 X 45', (0, .024), .031), ('88 1416', (0, -.026), .031)], mk.flat((-WW, .865, .305), LEFT, depth=.004), (.6, .3), deep=.0030)
label, _ = ar.words([('CAL 5.56', (0, .021), .031), ('88 1416 05', (0, -.021), .029)], mk.flat((WW, .815, .330), RIGHT, depth=.004), (.6, .3), deep=.0015, filled=(.42, .41, .38), worn=.45)

def made(kind, seed, colour, wear, then, metal, rough, edge, k, blot=.12, line=PALE, lo=.08, hi=.30, tint=(1.03, 1.0, .94), wide=.40, spots=.25):
    """A material by name, brought to a colour of the picture; edge: how much its edges are rubbed; spots: small pale nicks; over that what is asked for; every joint dark."""
    k.pop('light', 0); return L(kind, seed=seed, wear=wear, then=[ar.toned(colour, metal, rough, blot, tint, seed=seed + 200), *([then] if callable(then) else then), *([ar.outlines(line, lo=lo, hi=hi, much=edge, wide=wide * edge, spots=spots * edge, seed=seed + 300)] if edge else []), ar.joints(.6, seed=seed + 400)], **k)
def ano(seed, colour, wear=1.0, then=(), edge=.75, rough=.52, line=PALE, scratches=34, **k): return made('anodized', seed, colour, wear, then, .40, rough, edge, dict(k, scratches=scratches), line=line)
def pho(seed, colour, wear=1.0, then=(), edge=.6, rough=.50, line=PALE, **k): return made('phosphate', seed, colour, wear, then, .55, rough, edge, k, line=line)
def pol(seed, colour, wear=1.0, then=(), edge=.45, rough=.62, line=(126, 128, 104), **k): return made('polymer', seed, colour, wear, then, 0.0, rough, edge, k, line=line, spots=.12)
def bare(seed, colour=STEEL, wear=1.0, then=(), edge=.5, rough=.40, line=(206, 204, 194), **k): return made('phosphate', seed, colour, wear, then, .70, rough, edge, k, line=line, tint=(1.03, 1.0, .93))
pins = [ar.dimple([(s * (W + (.0085 if s > 0 else .007)), M.PINS[0], B + M.PINZ) for s in (1, -1)] + [(s * (W - .012 + (.0085 if s > 0 else .007)), M.PINS[1], B + M.PINZ) for s in (1, -1)], .0105)]
THIN = lambda p, n: (np.abs(p[:, 0]) < .070) * (p[:, 2] > B + M.HUMP - .030) * 1.0                      # the back's flat top is a thin wall over the charging handle
WELL = lambda p, n: (np.abs(n[:, 1]) > .55) * ((np.abs(p[:, 1] - M.W1) < .035) | (np.abs(p[:, 1] - M.W0) < .035)) * 1.0      # so are the well's front and back walls

def nicks(seed, n=70, to=(.50, .49, .42), long=(.04, .20), much=.7):
    """Fine pale scratches in every direction, most of them along the gun: a rifle that has lain in many trucks."""
    def f(m, g, k):
        p, nn = g.P[k], g.N[k]; rng = np.random.default_rng(seed); c = int(min(su.area(g, k), 5) * n)
        if c and len(p): su.scratch_steel(m, p, nn, su.scatter(rng, p, nn, c, long, (.0008, .0016), (.0001, .0004), (0, 1, .25), .5, .01), to, much)
    return f
upstain = ar.patina([((None, .20, B + .10), (9, .25, .05), (92, 90, 76), .7), ((None, .25, B - .055), (9, .30, .03), (44, 46, 34), .7), ((None, .80, B + .10), (9, .25, .06), (92, 90, 80), .6), ((None, .42, B + .02), (9, .22, .030), (96, 94, 78), .4), ((None, .70, B - .03), (9, .25, .05), (62, 56, 48), .5)], 1011)
lowstain = ar.patina([((None, .10, .40), (9, .13, .07), (68, 54, 52), .7), ((None, .80, .28), (9, .22, .14), (84, 82, 79), .6), ((None, .45, .42), (9, .15, .05), (74, 72, 70), .5), ((None, -.05, .46), (9, .06, .08), (46, 45, 42), .7)], 1041)
hem = ar.framed([((M.R + .012, B + M.SPLIT + .012), (M.F - .01, B + M.SPLIT + .012)), ((M.R + .010, B + M.SPLIT + .02), (M.R + .010, B + .13))], to=(140, 142, 120), half=.0036, much=.65)
rims = ar.framed([((M.R + .09, M.GT + .020), (M.W0 - .02, M.GT + .012)), ((M.W0 + .013, .17), (M.W0 + .013, B + M.SPLIT - .16)), ((M.W1 - .026, .22), (M.W1 - .026, B + M.SPLIT - .02)), ((M.R - .02, B + M.SPLIT - .014), (M.F - .05, B + M.SPLIT - .014)), ((M.W0 + .02, .395), (M.W1 - .03, .395))], to=(132, 130, 122), half=.0036, much=.6)

# the guard: long pale-lipped slots, teeth rubbed to the metal, green-black between them
def teeth(m, g, k):
    p, n = g.P[k], g.N[k]; q = np.abs(p[:, 0]) - .134 - .047; v = su.nz(p, 18, 4, 1061); w = su.S(q, -.007, .003); m.c = su.mix(m.c, ar.rgb(150, 147, 131), w * (.65 + .35 * v)); d = su.S(-q, .008, .024); m.c *= (1 - .55 * d)[:, None]; m.r = su.mix(m.r, .42, .5 * w)
def toprail(m, g, k):
    p = g.P[k]; up = np.where(p[:, 2] > B, p[:, 2] - B - M.RAIL, B - .190 - p[:, 2]); v = su.nz(p, 20, 3, 1071); w = su.S(up, -.012, -.003); d = su.S(-up, .014, .026); m.c = su.mix(m.c, ar.rgb(136, 137, 117), w * (.45 + .35 * v)); m.c *= (1 - .55 * d)[:, None]
def guardlines(m, g, k):
    """Two pale lines along the slope, where the original has them, darker under the side rail."""
    p, n = g.P[k], g.N[k]; z = p[:, 2] - B; v = su.nz(p, 12, 4, 1081); on = np.abs(n[:, 0]) > .25
    for h, a in ((.092, .55), (.150, .45)): m.c = su.mix(m.c, ar.rgb(150, 151, 130), (1 - su.S(np.abs(z - h), .0025, .0055)) * on * a * (.5 + .7 * su.S(v, -.4, .5)))
    m.c *= (1 - .38 * su.S(-z, .070, .110))[:, None]; m.c = su.mix(m.c, ar.rgb(98, 97, 84), .55 * su.S(z, .07, .10))

# the stock: gray-green above, dark green below, streaked along its length; the pad's black pattern in a green frame
BY = S1 + .165
def streaks(m, g, k):
    p, n = g.P[k], g.N[k]; up = su.S(p[:, 2] + .010 * su.nz(p, 12, 3, 1091), .470, .500); m.c = su.mix(m.c, m.c * np.asarray((3.35, 2.85, 4.20), np.float32), .85 * up); v = su.nz(su.V(p[:, 0] * 14, p[:, 1] * 2.2, p[:, 2] * 26), 1, 4, 1092); m.c *= (1 + .16 * v)[:, None]; w = su.S(v, .25, .9) * (1 - up); m.c = su.mix(m.c, ar.rgb(84, 84, 56), .28 * w); d = 1 - su.S(np.abs(p[:, 2] - .462), .010, .026); m.c *= (1 - .45 * d * (np.abs(n[:, 0]) > .2))[:, None]
web = ar.seams([((BY + .06, .30), (-.86, .30)), ((-.86, .30), (-.735, .345)), ((BY + .06, .10), (-1.02, .10)), ((-1.02, .10), (-.86, .30)), ((S0 - .03, .52), (S0 - .03, .68)), ((-.66, .355), (-.42, .355))], .0032, .004)
zig = ar.zone(lambda p, n: 1 - su.S(-n[:, 1], .35, .60), ar.toned((46, 49, 36), 0, .74, .08, seed=1101)); dark = ar.zone(lambda p, n: su.S(-n[:, 1], .35, .60), ar.toned((40, 42, 34), 0, .84, .08, seed=1102))
def magribs(m, g, k):
    """The pressed ribs: rubbed along their crests, dark lines beside them, stains between."""
    p, n = g.P[k], g.N[k]; r = np.abs(p[:, 0]) - M.MAG[2] / 2; v = su.nz(p, 15, 4, 1111); on = np.abs(n[:, 0]) > .4; w = su.S(r, .0026, .0052) * on * (.08 + .34 * su.S(v, -.2, .6)); m.c = su.mix(m.c, ar.rgb(134, 131, 125), w); e = su.S(r, .0002, .0012) * (1 - su.S(r, .0016, .0034)) * on; m.c *= (1 - .60 * e)[:, None]; b = su.S(su.nz(p, 8, 5, 1112), .0, .8) * .35; m.c = su.mix(m.c, ar.rgb(92, 89, 80), b); m.r = su.mix(m.r, .40, .5 * w)
def tip(m, g, k):
    p = g.P[k]; w = su.S(p[:, 2], AIM - .016, AIM - .012); m.c = su.mix(m.c, (.78, .76, .66), .95 * w); m.m *= 1 - w; m.r = su.mix(m.r, .6, w)
LOOKS = dict(
    upper=ar.calm(ano(1103, UPPER, 1.3, [upstain, hem, nicks(1, 90), ar.rubbed((UW + .03, M.PORT[0] - .06, B), (.05, .07, .05), (.42, .38, .24), .75), ar.dusty(.35, DUSTY)], .9), .30, THIN), rail=ar.calm(ano(1105, (70, 69, 59), 1.0, toprail, .6), .5), portedge=ano(1106, (128, 128, 112), 1.0), inside=L('dark', light=3.6),
    lower=ar.calm(ano(1111, LOW, 1.2, [lowstain, rims, *picto(-1), *picto(1), number, label, nicks(2, 80, (.42, .41, .38)), ar.dusty(.3, DUSTY)], .8, line=(150, 147, 138)), .30, WELL), well=L('dark', light=1.8), guardbar=ano(1113, (72, 70, 66), 1.3), plate=pho(1115, (112, 111, 97), 1.2), tube=bare(1117, (122, 121, 109), 1.0, nicks(3, 60, (.5, .5, .46)), .5, .46), nut=pho(1119, (106, 105, 92), 1.3, ar.notches(-.25, M.R - .026, (0, 0, B), 8, .030, .1185)),
    flap=ar.calm(pho(1123, (82, 77, 68), .5, (), .45), .14), flapcatch=pho(1124, (96, 92, 80)), rod=pho(1125, (92, 90, 78)), assist=pho(1126, (112, 113, 95), 1.3), pin=pho(1127, (140, 138, 128), 1.2), takepin=pho(1128, (134, 132, 122), 1.3, pins), button=pho(1129, (136, 132, 122), 1.3, ar.lines(1, [M.TAKE[0] - .004, M.TAKE[0] + .010, M.TAKE[0] + .024], .0026, .003)), catch=pho(1130, (106, 104, 96), 1.2), boltcatch=pho(1131, (84, 82, 77), 1.3), selector=pho(1132, (118, 116, 108), 1.4),
    charge=ano(1141, (104, 105, 88), 1.3, ar.rubbed((0, -.07, B + .19), (.13, .05, .03), (.34, .34, .28), .5)), latch=pho(1142, (112, 112, 98), 1.4), trigger=pho(1143, (48, 47, 45)), carrier=L('stainless', seed=1144, light=.50, then=ar.toned((116, 114, 104), .75, .42)), bolt=L('bright', seed=1145, light=.95),
    barrel=bare(1151, (142, 139, 128), 1.0, [ar.sooty(1, SEAT - .10, SEAT + .02, .25), nicks(4, 40, (.7, .69, .64))]), gasblock=bare(1152, (134, 132, 121), 1.1, ar.dusty(.3, DUSTY)), regulator=bare(1153, (138, 136, 126), 1.1, ar.sooty(1, 2.62, 2.70, .35)), postclamp=bare(1154, (140, 138, 128), 1.2), postbody=bare(1155, (142, 140, 131), 1.2), post=pho(1156, (74, 73, 68), .6, tip, .2), muzzle=bare(1157, (136, 133, 124), 1.0, ar.sooty(1, MUZ - .10, MUZ + .02, .4)), crown=pho(1158, (104, 102, 94), 1.2, ar.sooty(1, MUZ - .3, MUZ, .5)), cutedge=pho(1159, (56, 54, 50), 1.0, ar.sooty(1, MUZ - .4, MUZ - .1, .8)), washer=L('bright', seed=1160, light=.5),
    rguard=ano(1161, GUARD, 1.2, [guardlines, nicks(5, 90), ar.dusty(.3, DUSTY)], .9), siderail=ar.calm(ano(1162, GUARD, 1.0, teeth, .75), .5), vent=ano(1163, (26, 27, 22), 1.0, (), .3), screw=pho(1164, (122, 120, 106), 1.2),
    grip=pol(1171, (82, 80, 73), 1.0, [ar.patina([((None, .02, -.06), (9, .12, .12), (92, 93, 80), .5), ((None, .15, .22), (9, .10, .08), (58, 56, 53), .5)], 1121), ar.zone(lambda p, n: np.full(len(p), .8), ar.grip_grain(M)), ar.grain_frame(), ar.seams([((-.145, -.276), (.142, -.282))], .0030, .004)], .4), stock=pol(1172, STOCK, 1.0, [streaks, web, nicks(6, 40, (.26, .26, .17), much=.5), ar.dusty(.10, DUSTY)], .6), lever=pol(1173, (48, 51, 38), 1.0),
    pad=L('rubber', seed=1174, colour=(.036, .038, .028), dust=.4, then=[zig, dark, ar.honeycomb(S1), ar.zigzag(BY - .070, BY - .004, .075, .640, .1130)]), collar=pol(1175, (98, 100, 78), 1.2, (), .7, line=(164, 164, 138)),
    foldbase=ano(1181, (82, 81, 69), 1.3, [nicks(7, 90), ar.dusty(.3, DUSTY)], .9), foldleaf=pho(1182, (70, 70, 62), 1.1, (), .7), foldknob=pho(1183, (96, 96, 82), 1.3, (), .8), foldpin=pho(1184, (100, 99, 88), 1.2), ring=pho(1185, (40, 40, 38), .4, (), .3),
    mag=ano(1191, MAG, 1.1, [magribs, ar.mag_skin(M, 1195, to=(.34, .33, .30))], .6, line=(158, 155, 146), scratches=36), magfoot=ano(1192, (80, 77, 73), 1.2, (), .8, line=(158, 155, 146)), case=L('brass', seed=1193), bullet=L('copper', seed=1194))
