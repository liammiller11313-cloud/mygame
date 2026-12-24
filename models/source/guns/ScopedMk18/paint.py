"""paint.py: what every part of the ScopedMk18 is made of: after the owner's picture of the original: two metals and black: both receivers in warm bronze, the long guard in a paler, grayer sand of the same, everything else black in four darks: matt polymer for the stock, rubber for its pad, smooth polymer for grip and magazine, phosphate for barrel and brake, anodized sights; a gray cheek piece, bright steel at the trigger and the release. Colours of toned() and rgb() 0..255 as on the picture, the others linear; heights in studs."""
import math, numpy as np, surface as su, marks as mk, shape as sh, ar15 as ar, ar15_long as al, gun
from gun import m as M, AIM, G0, G1, MUZ, SEAT, YR, YF, LEFT, RIGHT, UP, DOWN, BACK, FRONT
L, A = su.look, ar.A
HANDS = [((0, -.03, -.05), .19), ((0, 2.05, .35), .20)]
W, WW, UW, B = M.LW, M.WW, M.UW, M.B
BRONZE, LOWER, SAND, BLACK = (158, 122, 86), (156, 115, 77), (122, 103, 84), (41, 40, 38)
sy, sz = M.SEL[0], B + M.SEL[1]
DARK, PALE, GRAY = (46, 32, 20), (226, 198, 162), (128, 126, 120)

def made(kind, seed, colour, wear, then, metal, rough, edge, k, line=GRAY, ink=.0, blot=.06, ink_colour=DARK):
    return L(kind, seed=seed, wear=wear * .8, then=[ar.toned(colour, metal, rough, blot, (1.03, 1.0, .96), seed=seed + 200, spread=.8), *([then] if callable(then) else then), *([ar.outlines(line, lo=.16, hi=.50, much=edge, wide=.16 * edge, spots=.16 * edge, seed=seed + 300)] if edge else []), *([ar.outlines(ink_colour, lo=.12, hi=.40, much=ink, wide=0, spots=0, metal=0, rough=.7, seed=seed + 400)] if ink else []), ar.joints(.72, tint=(.016, .012, .009))], **k)
def bro(seed, colour, wear=1.0, then=(), edge=.60, rough=.50, **k): return made('anodized', seed, colour, wear, then, .42, rough, edge, k, PALE)
def ano(seed, colour, wear=1.0, then=(), edge=.40, rough=.54, **k): return made('anodized', seed, colour, wear, then, .40, rough, edge, k)
def pho(seed, colour, wear=1.0, then=(), edge=.40, rough=.54, line=GRAY, **k): return made('phosphate', seed, colour, wear, then, .50, rough, edge, k, line)
def pol(seed, colour, wear=1.0, then=(), edge=.18, rough=.62, line=(108, 106, 101), **k): return made('polymer', seed, colour, wear, then, 0.0, rough, edge, k, line)
def used(seed, much=.5):
    """What years do to bronze: brown shade in slow clouds, dark smears where oil has held dust, thin pale and dark scratches."""
    def f(m, g, k):
        p, n = g.P[k], g.N[k]; v = su.nz(p, 5, 5, seed) + .6 * su.nz(p, 22, 4, seed + 1); w = su.S(v, .25, 1.1) * much; m.c = su.mix(m.c, m.c * np.asarray((.62, .56, .50), np.float32), w); low = su.S(.62 - g.ao2[k] + .12 * su.nz(p, 14, 3, seed + 2), 0, .40) * .6; m.c = su.mix(m.c, ar.rgb(66, 48, 32), low)
        rng = np.random.default_rng(seed); c = int(min(su.area(g, k), 5) * 20)
        if c and len(p): su.scratch_steel(m, p, n, su.scatter(rng, p, n, c, (.03, .22), (.0008, .0016), (.0001, .0004), (0, 1, -.15), .5, .01), ar.rgb(222, 196, 164), .5)
    return f
def words(s, a, at, h, colour, worn=.3):
    cv = mk.Canvas(-.30, .30, -.05, .05); mk.text(cv, a, (0, 0), h, middle=True, w=h * .135, unsteady=.10); return mk.painted(cv, mk.flat((s * at[2], at[0], at[1]), (s, 0, 0), depth=.004), colour, worn)
def selmarks(s):
    """White is safe, before the lever; red fires, below it, where it points."""
    f = -1 if s < 0 else 1; white, red = (mk.Canvas(-.2, .2, -.15, .15) for _ in range(2)); mk.bullet(white, (f * .074, -.002), .044); mk.bullet(red, (0, -.1160), .030); at = mk.flat((s * W, sy, sz), (s, 0, 0), depth=.004); return [mk.painted(white, at, (.70, .68, .62), .15), mk.painted(red, at, (.52, .030, .022), .15)]
pins = [ar.dimple([(W + .0085, .010, .470), (-W - .007, .010, .470), (WW + .0085, 1.052, .470), (-WW - .007, 1.052, .470)], .0105)]
HINGE = lambda p, n: ((p[:, 0] > UW + .0015) & (np.abs(p[:, 2] - (B + M.PORT[2] - .012)) < .018) & (p[:, 1] > M.PORT[0] - .030) & (p[:, 1] < M.PORT[1] + .030)) * 1.0      # the two small ears that hold the cover's rod
WELL = lambda p, n: np.maximum((np.abs(n[:, 1]) > .55) * ((np.abs(p[:, 1] - M.W1) < .05) | (np.abs(p[:, 1] - M.W0) < .035)) * .6, ((p[:, 1] > .405) & (p[:, 1] < .507) & (p[:, 2] > .14) & (np.abs(p[:, 0]) > .095) & (np.abs(p[:, 0]) < .123)) * 1.0)
def pockets(m, g, k):
    """The row of shallow pockets along the guard's flank, between its two rows of slots: dark floors, a pale lower lip."""
    p, n = g.P[k], g.N[k]; a = 1.62; q = .2090; t = (p[:, 1] - a) / q; u = np.abs(t - np.floor(t) - .5) * q; z = p[:, 2] - (B + .024); on = (np.abs(n[:, 0]) > .8) * (t > 0) * (t < 8); d = np.maximum(u - .056, 0); d = np.hypot(d, z); w = (1 - su.S(d, .0130, .0170)) * on; lip = su.S(d, .0150, .0175) * (1 - su.S(d, .0195, .0225)) * on * (z < 0)
    m.c = su.mix(m.c, m.c * .30, .85 * w); m.h -= .008 * w; m.r = su.mix(m.r, .72, .7 * w); m.c = su.mix(m.c, ar.rgb(*PALE), .50 * lip)
def crest(m, g, k):
    """The rail's low teeth: rubbed above, brown shade between them."""
    p = g.P[k]; q = p[:, 2] - (B + M.RAIL) + .010; w = su.S(q, 0, .006); m.c *= (1 - .52 * (1 - w))[:, None]
def molded(m, g, k):
    """Lines of the mold and the panels of the stock's slab, rubbed pale at a few places."""
    ar.seams([((-.34, .520), (-1.38, .520)), ((-.62, .265), (-.70, .400)), ((-.70, .400), (-.70, .520)), ((-.74, .170), (-1.33, .160)), ((-1.255, .175), (-1.255, .505)), ((-1.33, .160), (-1.352, .505))], .0030, .0035)(m, g, k)
def tread(m, g, k):
    """Grooves across the pad."""
    p, n = g.P[k], g.N[k]; d = np.abs(su.near(p[:, 2] - .05, .034)); w = (1 - su.S(d, .0036, .0072)) * su.S(-n[:, 1], .5, .8) * su.S(.082 - np.abs(p[:, 0]), 0, .004); m.h -= .007 * w; m.c *= (1 - .7 * w)[:, None]
def gripskin(m, g, k):
    """Fine pebbles on the cheeks, bars down the back."""
    p, n = g.P[k], g.N[k]; side_ = su.S(np.abs(n[:, 0]), .75, .95) * su.S(.27 - p[:, 2], 0, .02); c = su.nz(p, 150, 2, 611); m.h += .0007 * c * side_; m.c *= (1 + .10 * c * side_)[:, None]; u = p[:, 2]; b = su.S(-n[:, 1], .5, .75) * (u < .26); w = (1 - su.S(np.abs(su.near(u, .024)), .0030, .0065)) * b; m.h -= .004 * w; m.c *= (1 - .5 * w)[:, None]
def magribs(m, g, k):
    """Shallow grooves along the magazine's field, slanting as its foot does."""
    p, n = g.P[k], g.N[k]; t = math.radians(gun.LEAN); s = -(p[:, 2] - B - M.SPLIT) * math.cos(t) + (p[:, 1] - M.MAG[0]) * math.sin(t); d = np.abs(su.near(s - .245, .0350)); on = (np.abs(n[:, 0]) > .7) * (s < .505); w = (1 - su.S(d, .0045, .0090)) * on; m.h -= .005 * w; m.c *= (1 - .50 * w)[:, None]; lip = su.S(d, .0085, .0110) * (1 - su.S(d, .0125, .0150)) * on; m.c = su.mix(m.c, ar.rgb(96, 94, 89), .30 * lip)
def shade(boxes, colour=(74, 52, 34), much=.8):
    """A milled pocket, too small for a shape: its floor in shade, its lower edge pale. boxes: (y0, y1, z0, z1) on a flank."""
    def f(m, g, k):
        p, n = g.P[k], g.N[k]
        for y0, y1, z0, z1 in boxes: e = np.minimum(np.minimum(p[:, 1] - y0, y1 - p[:, 1]), np.minimum(p[:, 2] - z0, z1 - p[:, 2])); w = su.S(e, 0, .005) * (np.abs(n[:, 0]) > .6); m.c = su.mix(m.c, ar.rgb(*colour), much * w); m.h -= .010 * w; r_ = su.S(e, -.007, -.004) * (1 - su.S(e, -.003, 0)) * (np.abs(n[:, 0]) > .6); m.c = su.mix(m.c, ar.rgb(*PALE), .45 * r_)
    return f
BRIGHT = ar.framed([((.607, .255), (.607, .485))], (232, 208, 176), .0075, .75, 0, 731)
LOOKS = dict(
    upper=ar.calm(bro(503, BRONZE, 1.0, [used(701, .45), ar.rubbed((UW + .03, M.PORT[0] - .06, B), (.05, .07, .05), (.52, .40, .24), .30), words(1, 'MK 18', (.170, .640, .114), .034, (.030, .024, .018)), words(-1, 'MK 18', (.020, .560, .114), .030, (.030, .024, .018)), ar.seams([((M.R + .02, B + M.SPLIT + .010), (M.F - .01, B + M.SPLIT + .010))]), ar.dusty(.2)]), .45, lambda p, n: np.maximum((np.abs(p[:, 0]) < .066) * (p[:, 2] > B + .15) * 1.0, 1.7 * HINGE(p, n))), rail=ar.calm(bro(505, (150, 120, 90), 1.0, crest, .5), .5), portedge=ar.calm(bro(506, (150, 118, 84), 1.0), .25), inside=L('dark', light=2.6), slotbar=pho(508, (60, 59, 55), .8, ar.dusty(.2)), slotwall=pho(507, (24, 23, 22), .6, edge=0),
    lower=ar.calm(bro(511, LOWER, 1.0, [used(703, .55), *selmarks(-1), *selmarks(1), words(-1, 'MOD 0', (.800, .400, WW + .015), .034, (.034, .026, .018)), words(-1, 'NO 18 0417', (.800, .345, WW + .015), .032, (.034, .026, .018)), words(1, 'NO 18 0417', (.800, .370, WW + .015), .034, (.034, .026, .018)), BRIGHT, ar.dusty(.2)]), .10, WELL), well=L('dark', light=1.8), guardbar=bro(513, (146, 106, 70), 1.2, [used(705, .5), shade([(.446, .474, .205, .296)])]), nut=pho(519, (42, 41, 39), 1.2, ar.notches(-.35, M.R - .02, (0, 0, B), 8, .024, .092)), tube=ano(517, (38, 38, 37), 1.0),
    flap=ar.calm(bro(523, (140, 108, 74), .6, used(707, .4), .2), .08), flapcatch=pho(524, (60, 58, 54)), rod=pho(525, (40, 40, 39)), pin=pho(527, (58, 54, 48), 1.2), takepin=pho(528, (52, 49, 45), 1.3, pins), release=pho(529, (56, 55, 51), 1.2, line=(170, 166, 156)), selector=pho(532, (54, 53, 50), 1.4), trigger=pho(543, (150, 148, 140), .9), screw=pho(564, (60, 57, 52), 1.2),
    handle=ano(541, (66, 64, 59), 1.2, edge=.55), carrier=L('stainless', seed=544, light=.50, then=ar.toned((132, 129, 123), .75, .42)), bolt=L('bright', seed=545, light=.8, then=ar.toned((118, 115, 110), .60, .52)),
    barrel=pho(551, (50, 48, 45), .9), gasblock=pho(554, (46, 45, 43), 1.0), muzzle=pho(557, (54, 52, 49), 1.1, ar.sooty(1, MUZ - .20, MUZ + .02, .35)), locknut=pho(556, (50, 48, 45), 1.2, line=(148, 145, 138)), crown=pho(558, (50, 48, 46), 1.2, ar.sooty(1, MUZ - .2, MUZ, .5)), cutedge=pho(559, (34, 33, 31), 1.0, edge=.3),
    rguard=bro(561, SAND, 1.0, [used(709, .40), pockets, ar.zone(lambda p, n: su.S(.02 - (p[:, 2] - B + .10), 0, .05) * .7, ar.toned((92, 76, 60), .4, .55, .05)), ar.dusty(.2)], .55), vent=pho(563, (22, 20, 18), 1.0, edge=0), clampblock=bro(565, (126, 104, 82), 1.2, [used(711, .4), ar.zone(lambda p, n: su.S(p[:, 1], 1.405, 1.425) * (.55 + .45 * su.S(n[:, 1], .3, .6)), ar.toned((204, 184, 158), .30, .50, .06))], .7),
    grip=pol(571, (30, 29, 28), 1.0, gripskin, rough=.60), stock=pol(572, (45, 44, 41), 1.0, [molded, ar.framed([((-.800, .310), (-.800, .397)), ((-.462, .295), (-.462, .386)), ((-.305, .46), (-.330, .37)), ((-1.112, .33), (-1.112, .47)), ((-.80, .425), (-.80, .505)), ((-1.03, .425), (-1.03, .505)), ((-.80, .425), (-1.03, .425))], (136, 134, 128), .0026, .65, 0, 733), ar.dusty(.18)], .30), stockdark=pol(573, (22, 22, 21), .6, edge=.1), wheel=pol(574, (44, 43, 41), 1.0, ar.lines(1, [-.915 + i * .0145 for i in range(-3, 4)], .0026, .004, .6)), stockknob=pol(575, (50, 49, 46), 1.0, ar.dimple([(s * .100, -1.145, .205) for s in (1, -1)], .0165), edge=.4), cheek=pol(576, (106, 103, 97), 1.0, [ar.seams([((-.70, .640), (-1.30, .640))], .0026)], .30, .58, line=(168, 165, 158)), pad=L('rubber', seed=577, colour=(.030, .030, .029), dust=.4, then=[ar.toned((40, 39, 38), 0, .84, .05), tread]),
    foldbase=ano(581, (46, 45, 43), 1.2), foldleaf=pho(582, (44, 43, 41), 1.2), foldknob=pho(583, (62, 60, 57), 1.2), foldpin=pho(584, (84, 82, 78), 1.2), ring=pho(585, (36, 35, 34), .8), post=pho(586, (84, 82, 78), .8, ar.zone(lambda p, n: su.S(p[:, 2], AIM - .056, AIM - .052), ar.toned((242, 240, 226), 0, .6, .02))),
    magfield=pol(594, (44, 43, 40), 1.0, [magribs, ar.dusty(.2)], .35), mag=ar.calm(pol(591, (50, 49, 46), 1.0, [ar.dusty(.2)], .35), .12, lambda p, n: su.S(p[:, 2], .30, .36) * 1.0), magstrip=pol(592, (66, 64, 60), 1.0, edge=.4), magfoot=pol(593, (40, 39, 37), 1.2, edge=.35), case=L('brass', seed=596), bullet=L('copper', seed=597))
