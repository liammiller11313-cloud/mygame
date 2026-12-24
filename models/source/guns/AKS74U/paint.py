"""paint.py: what every part of the AKS-74U is made of. Shared with its family: ak.steel, ak.wood, ak.receiver_paint ... Colours linear, heights in studs."""
import math, numpy as np, surface as su, marks as mk, ak, gun
from ak import figured, steel, wood, L, A, S, nz, mix, UP, FRONT, BACK, RIGHT, LEFT, BARE, BORE
FLAT = dict(ak.FLAT, hinge=ak._st(.09), stock=ak._st(.06), butt=ak._st(.05), sightbase=ak._st(.06), mag=(.10, .022, .010, 0, .35), magfoot=(.10, .022, .010, 0, .35), vent=(.01, .01, .01, .5, .6), rail=ak._st(.05))
HANDS = [((0, 0, -.03), .19), ((0, 1.70, .39), .24), ((.22, .95, .57), .07), ((.105, .70, .42), .06), ((0, -.42, .50), .10)]
dark = lambda seed, c, rough=.40, wear=1.0, **kw: (lambda g, k: steel(g, k, seed, c, rough, wear, **kw))
WORDS = mk.Canvas(-.035, .035, -.03, .03); mk.text(WORDS, '4-5', (0, 0), .0300, middle=True, w=.0032, unsteady=.2)
def leaf(g, k): m = steel(g, k, 171, (.062, .064, .070), .42, .9, matte=.4, scratches=6); q = mk.on(WORDS, mk.flat((0, gun.NOTCH + .048, .769), UP, (0, 1, 0), depth=.004))(g, k); su.engrave(m, g, k, q, .0014, .1); su.fill(m, g, k, q, (.66, .64, .57), .15); return m
def notch(g, k):
    m = steel(g, k, 172, (.056, .058, .062), .48, .95, matte=.5, scratches=4); p, n = g.P[k], g.N[k]; b = S(-n[:, 1], .8, .95); d = np.hypot(np.abs(p[:, 0]) - .021, p[:, 2] - .826); q = b * (1 - S(d, .0042, .0058)); m.c = mix(m.c, (.62, .60, .53), .85 * q); m.m *= 1 - q; m.r = mix(m.r, .6, q); return m          # a white dot on either side of the notch
def brake(g, k):
    m = steel(g, k, 178, (.040, .039, .036), .42, .9, matte=.25, plum=.15, clouds=0, metal=.80, to=(.12, .115, .10)); p = g.P[k]; y = p[:, 1] - 2.228; ring = S(y, .078, .082) * (1 - S(y, .098, .102)) + S(y, .222, .226) * (1 - S(y, .244, .248)); a = np.arctan2(p[:, 2] - BORE, p[:, 0]); t = np.abs(su.frac(a / math.radians(7.5)) - .5) * 2; m.h -= (.0016 * ring * S(t, .5, .95)).astype(np.float32); m.c = m.c * (1 - .45 * ring * S(t, .55, .9))[:, None]; m.c = mix(m.c, BARE * .8, .30 * ring * (1 - S(t, .1, .4)))
    su.soot(m, p, .70 * S(p[:, 1], gun.MUZ - .16, gun.MUZ - .01) * (.75 + .5 * nz(p, 14, 4, 179))); return m
def post(g, k):
    """Its tip is rubbed: it has to stand out in the notch, aimed."""
    m = steel(g, k, 170, (.034, .035, .037), .5, .8, matte=.4, clouds=0, metal=.8); t = S(g.P[k][:, 2], .765, .795); m.c = mix(m.c, (.215, .210, .195), .85 * t); m.m = mix(m.m, .55, t); m.r = mix(m.r, .48, t); return m
def crown(g, k): m = su.cutout(g, k, 180); su.soot(m, g.P[k], .55 + .3 * nz(g.P[k], 22, 3, 181)); return m
def brakein(g, k): m = su.Mat(len(k), (.052, .047, .042), .7, .60); p = g.P[k]; m.c *= (1 + .3 * nz(p, 24, 4, 182))[:, None]; m.c *= (1 - .78 * S(gun.MUZ - .02 - p[:, 1], .0, .13))[:, None]; return m
BLACK, CLEAN = (.0215, .0220, .0230), dict(clouds=0, metal=.80, rusty=.04, plum=.12, to=(.085, .084, .080), hand=.35, dirt=.6)          # black and hardly worn, every part in its own dark
black = lambda seed, k=1.0, rough=.42, wear=.62, **kw: (lambda g, i: steel(g, i, seed, tuple(k * q for q in BLACK), rough, wear, **{**CLEAN, 'scratches': 8, **kw}))
def stock(g, k):
    """The upper strut is what one looks along all day, aimed: black, matt, quiet, only its ends a little rubbed."""
    p, n = g.P[k], g.N[k]; up = S(n[:, 2], .55, .85) * S(p[:, 2], .40, .44); e = g.edge[k].copy(), g.halo[k].copy(); q = 1 - .80 * S(p[:, 2], .478 + .0 * p[:, 1], .500) * (np.abs(p[:, 0]) > .0); g.edge[k] = e[0] * q; g.halo[k] = e[1] * q
    m = steel(g, k, 183, tuple(.92 * q for q in BLACK), .50, .62, scratches=8, along=(0, 1, .1), matte=.6, edge=.55, **{**CLEAN, 'hand': 0}); g.edge[k], g.halo[k] = e; m.r = np.maximum(m.r, .50 + .40 * up); m.m = mix(m.m, .10, up); m.c = m.c * (1 - .50 * up)[:, None]; return m          # looked along flat it would mirror the wall like a pale strip: there it is as dull as soot
butt = black(184, 1.15, .52, .85, scratches=26, along=(1, 0, .3), matte=.5)
tube = black(185, 1.0, .42)
def rail(g, k):
    """Black like the rest; the rims of its two openings and a thin line round it are rubbed pale, the way a sight wears them that is pushed on and off."""
    m = steel(g, k, 186, tuple(1.05 * q for q in BLACK), .42, .5, **{**CLEAN, 'scratches': 10}); p, n = g.P[k], g.N[k]; y, z = p[:, 1], p[:, 2]; r = S(nz(p, (16, 16, 16), 4, 187), -.65, .15); t = np.zeros(len(p), np.float32)
    for a, c in ((.118, .392), (.438, .690)): dy, dz = np.maximum(a - y, y - c), np.maximum(.357 - z, z - .424); d = np.where((dy > 0) & (dz > 0), np.hypot(dy, dz), np.maximum(dy, dz)); t = np.maximum(t, (1 - S(d, .0085, .0115)) * (1 - .55 * (1 - S(z, .357, .372))))
    O = sh_field(y, z); t = np.maximum(t, .55 * np.clip(1 - np.abs(O + .0035) / .0035, 0, 1)); t = t * r; m.c = mix(m.c, (.360, .325, .245), .92 * t); m.r = mix(m.r, .42, t); m.m = mix(m.m, .5, t); return m
def sh_field(y, z): import shape as sh; return mk.field(sh.rounded([(.050, .392), (.082, .347), (.705, .347), (.750, .392), (.705, .440), (.082, .440)], (.012, .02, .02, .012, .02, .02), 2), y, z)
def under_rail(m, g, k):
    """What one sees through the openings: greener, dirtier, nobody wipes there."""
    p, n = g.P[k], g.N[k]; q = S(-n[:, 0], .8, .95) * np.max([S(p[:, 1], a, a + .008) * (1 - S(p[:, 1], c - .008, c)) for a, c in ((.118, .392), (.438, .690))], 0) * S(p[:, 2], .357, .365) * (1 - S(p[:, 2], .416, .424)); m.c = mix(m.c, A((.040, .040, .026)) * (1 + .5 * nz(p, 24, 4, 188))[:, None], .85 * q); m.r = mix(m.r, .62, .8 * q)
AMBER = [(0.0, (.120, .0240, .0025)), (.24, (.230, .0620, .0070)), (.50, (.365, .1330, .0190)), (.76, (.500, .2250, .0400)), (1.05, (.640, .3500, .0900))]
def low_ends(p): lens = np.abs(np.hypot((p[:, 1] - 1.690) / .215, (p[:, 2] - .505) / .034) - 1); return np.maximum.reduce([1.0 * (1 - S(p[:, 1], 1.350, 1.440)), 1.0 * S(p[:, 1], 1.900, 2.000), .70 * (1 - S(p[:, 2], .340, .385)), .80 * S(p[:, 2], .555, .590), .55 * np.clip(1 - lens / .16, 0, 1) * (np.abs(p[:, 0]) > .05)])
def top_ends(p): return np.maximum.reduce([.95 * (1 - S(p[:, 1], 1.480, 1.555)), 1.0 * S(p[:, 1], 1.900, 1.970), .95 * (1 - S(p[:, 2], .612, .665))])
GRIPRED = (.118, .0066, .0084)
LOOKS = ak.looks(100, receiver=ak.receiver_paint(103, '77314', (.0300, .0296, .0288), .62, at=(.900, .4530), light=.16, metal=.80, marks=(.62, .60, .54), extra=under_rail), cover=ak.cover_paint(105, (.0215, .0218, .0225), .62, (), metal=.80, lines=.30), rail=rail,
    wood=figured(122, FRONT, AMBER, light=1.06, bold=.95, size=1.25, burnt=low_ends, stains=.45, burn=(.27, .085, .035), gloss=.30, dents=8, raw=(.560, .320, .110)), woodtop=figured(126, FRONT, AMBER, light=1.18, bold=.85, size=1.3, burnt=top_ends, stains=.35, burn=(.30, .095, .035), gloss=.30, dents=8, raw=(.600, .380, .140)), woodend=figured(122, FRONT, light=.35, pale=0), woodslot=figured(123, FRONT, light=.22, pale=0, dents=3),
    mag=ak.smooth_mag(141, **{q: v for q, v in gun.MAG.items() if q != 'wide'}), magfoot=ak.bakelite_mag(143, (.270, .0280, .0030), ' '), grip=ak.grip_paint(131, GRIPRED, False, .25), gripfoot=ak.grip_paint(131, GRIPRED, False, .25),
    block=black(161, 1.15, .46, matte=.5), barrel=black(162, 1.2, .40), lever=black(163, 1.9, .38, .8), gastube=tube, vent=L('dark'), cap=black(164, 1.25, .40, .8), loop=black(165, 2.6, .38, 1.0), brake=brake, brakein=brakein, crown=crown, selector=black(114, 1.8, .36, 1.05, scratches=30, to=(.20, .195, .18), hand=.8), rivet=black(111, 2.3, .40, .9, scratches=0), pin=black(112, 3.4, .36, 1.0, scratches=4), guardstrap=black(115, .95, .42), catch=black(116, 1.4, .42, .8), trigger=black(118, 2.2, .34, .8, along=UP), button=black(113, 2.2, .40, .9),
    stock=stock, butt=butt, hinge=black(166, 1.6, .42, .8), trunnion=black(160, 1.15, .44), sightbase=black(168, 1.05, .50, matte=.5), ear=black(167, 1.15, .48, .9, matte=.6), leaf=leaf, notch=notch, fsight=black(169, 1.2, .48, .8, matte=.6), post=post, screw=black(145, 3.0, .38, .9, scratches=3))
