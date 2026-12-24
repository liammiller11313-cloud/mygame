"""paint.py: what every part of the M60E4 is made of. Shared with its family: belt.steel, belt.cloth, belt.common ... Colours linear, heights in studs.

The colours are the owner's own (ref/M60E4_color_side.png): an olive receiver and bag, cover, stock and handguard in black with a violet cast, barrel, front sight and flash hider in light gray steel, a red-brown tube over the barrel."""
import math, numpy as np, surface as su, marks as mk, belt, gun
from belt import dark, L, A, S, nz, mix, edgy, sooty, dusty, rubbed, words, stencil, grooves, seams, welds, run_marks, calm, stitches, heads, rgb, UP, DOWN, FRONT, BACK, RIGHT, LEFT
HW = gun.HW; CW = HW + .010
HANDS = [((0, 0, -.03), .20), ((0, 2.05, .40), .28), ((.28, .62, .90), .10), ((0, -.52, 1.20), .12), ((0, -1.60, 1.00), .24), ((0, 1.48, 1.10), .22)]
OLIVE, PLUM, STEEL, BROWN, BLACK = rgb(90, 90, 64), rgb(46, 40, 44), rgb(120, 116, 112), rgb(104, 84, 74), rgb(38, 37, 35)
def plastic(seed, c=PLUM, wear=1.0, then=(), **kw): return L('polymer', seed=seed, colour=c, wear=wear, then=then, **kw)
both = lambda x, items: [((s * x, y, z), (s, 0, 0), r, t) for s in (1, -1) for y, z, r, t in items]
WHITE, RED = (.60, .59, .55), (.42, .030, .020)
PARK = OLIVE
def park(seed, c=PARK, rough=.52, wear=1.0, then=(), light=1.0, **kw):
    """Parkerized: gray with green in it, dull, a fine crystal grain, rubbed gray at its edges."""
    kw = {**dict(matte=.9, plum=.06, rusty=.12, to=(.215, .215, .172), metal=.45), **kw}; return dark(seed, tuple(q * light for q in c), rough, wear, then=then, **kw)

def pale(seed, light=1.0, rough=.40, wear=1.0, then=(), **kw):
    """Light worn steel, hardly any black left on it."""
    return dark(seed, tuple(q * light for q in STEEL), rough, wear, then=then, **{**dict(matte=.35, plum=.06, rusty=.10, to=(.30, .295, .285), metal=.8), **kw})
def black(seed, light=1.0, then=(), **kw): return dark(seed, tuple(q * light for q in PLUM), .47, 1.0, then=then, **{**dict(matte=.5, plum=.0, rusty=.06, to=(.115, .105, .115), metal=.5), **kw})
def zones(*parts):
    """One tube, several makings along the gun: (up to which y, look)."""
    def f(g, k):
        y = g.P[k][:, 1]; out = None; lo = -99.
        for hi, look in parts:
            m = look(g, k); a = ((y > lo) & (y <= hi)).astype(np.float32); lo = hi
            if out is None: out = m; continue
            out.c = mix(out.c, m.c, a); out.r = mix(out.r, m.r, a); out.m = mix(out.m, m.m, a); out.h = out.h * (1 - a) + m.h * a
        return out
    f.colour = parts[-1][1].colour; return f

SCREWS = both(HW, ((-.50, .950, .015, None), (.10, .950, .015, None), (.82, .560, .016, 35), (1.09, .500, .015, None), (.95, .950, .014, None))) + both(HW + .010, ((-.52, .560, .013, None), (-.52, .700, .013, None), (-.20, .560, .013, None), (-.20, .700, .013, None), (.10, .560, .013, None)))
receiver = park(221, then=[welds([(y, .512) for y in np.arange(-.50, 1.1, .118)] + [(y, .975) for y in np.arange(-.45, .20, .125)]), heads(SCREWS), edgy(.16, .5, much=.95, seed=321), rubbed((HW, .40, .905), (.05, .38, .036), (.34, .335, .325), .55, .30, 209),
    words([('7.62', (0, 0), .062)], mk.flat((-HW - .010, .010, .630), LEFT), (.3, .12), .0022), words([('60 1184', (0, 0), .056)], mk.flat((-HW - .010, -.340, .630), LEFT), (.5, .12), .0022), dusty(.40, seed=322)])
def cover(g, k):
    """Outside like the receiver, inside a lighter gray, oiled, with the marks of what runs in it."""
    p, n = g.P[k], g.N[k]; m = belt.steel(g, k, 241, tuple(q * 1.15 for q in PLUM), .46, 1.1, matte=.6, plum=.0, rusty=.06, to=(.125, .114, .125)); m.m = m.m * .5; a = ((np.abs(p[:, 0]) < CW - .010) & (p[:, 2] < gun.CTOP - .010) & (p[:, 1] < .755)).astype(np.float32); cl = nz(p, 7, 4, 511)
    m.c = mix(m.c, A((.305, .305, .292)) * (1 + .16 * cl)[:, None], .92 * a); m.r = mix(m.r, .47, a); m.m = mix(m.m, .22, a); line = S(nz(belt.V(p[:, 0] * 90, p[:, 1] * 2.5, p[:, 2] * 90), 1, 3, 512), -.2, .8); m.c = mix(m.c, (.46, .455, .435), .45 * a * line * S(-n[:, 2], .5, .9)); su.soot(m, p, .30 * a * S(cl, .0, 1.0) * S(p[:, 1], .1, .5))
    heads(both(CW, ((-.46, 1.072, .0145, None), (.15, 1.140, .013, None), (.74, 1.145, .013, None))) + [((s * .078, .802, 1.188), UP, .015, 25 * s) for s in (1, -1)])(m, g, k); grooves(1, (.826,), .0034, .003, .6, lambda q, w: w[:, 2] > .8)(m, g, k); edgy(.15, .48, much=1.0, seed=323)(m, g, k); rubbed((0, -.56, 1.18), (.20, .05, .05), much=.5, seed=213)(m, g, k); dusty(.32, seed=324)(m, g, k); return m
cover.colour = PLUM
def grip(g, k):
    """Bars down its front and back, a checkered field on both cheeks."""
    m = su.polymer(g, k, 236, PLUM, 1.0); p, n = g.P[k], g.N[k]; a = A((-.42, -.9075)); u = p[:, 1] * a[0] + p[:, 2] * a[1]; v = p[:, 1] * -a[1] + p[:, 2] * a[0]; on = S(u, -.16, -.13) * (1 - S(u, .29, .32)); back = S(np.abs(n[:, 1]), .55, .8) * on; t = su.near(u, .0300) / .0150; w = (1 - S(t, .25, .6)) * back; m.h -= (.0040 * w).astype(np.float32); m.c = m.c * (1 - .55 * w)[:, None]
    cheek = S(np.abs(n[:, 0]), .86, .96) * on * (1 - S(np.abs(v - .005), .100, .112)); q = su.checker(u, v, .0215, 32, .70); m.h -= (.0042 * (1 - q) * cheek).astype(np.float32); m.c = m.c * (1 - .45 * (1 - S(q, .1, .7)) * cheek)[:, None]; m.c = mix(m.c, m.c * 1.9 + .012, .35 * S(q, .8, 1) * cheek); edgy(.2, .6, (.068, .068, .064), .42, .8, 325)(m, g, k); return m
grip.colour = PLUM
BAG = rgb(126, 122, 72); X = -1.178; THREAD = (.36, .34, .20)
_marks = [stitches([((.21, .150), (.835, .150)), ((.21, -.100), (.76, -.100)), ((.183, -.09), (.183, .72)), ((.838, .02), (.838, .72))], LEFT, colour=THREAD), stitches([((-1.11, -.100), (-.30, -.100)), ((-1.11, .690), (-.30, .690)), ((-1.115, -.07), (-1.115, .69)), ((-.295, -.07), (-.295, .69)), ((-1.018, .072), (-.532, .072)), ((-1.018, .408), (-.532, .408)), ((-1.018, .072), (-1.018, .408)), ((-.532, .072), (-.532, .408))], BACK, colour=THREAD), stitches([((-.812, .19), (-.812, .82)), ((-1.09, .20), (-.31, .20)), ((-1.09, .20), (-1.09, .80))], UP, colour=THREAD), stitches([((-1.11, .690), (-.30, .690)), ((-1.02, .555), (-.59, .555)), ((-1.02, .255), (-.59, .255)), ((-1.025, .255), (-1.025, .555)), ((-.585, .255), (-.585, .555))], FRONT, colour=THREAD)]
def bound(m, g, k):
    """The bag's edges are bound with tape; a darker patch is sewn on its back and one on its lid."""
    p, n = g.P[k], g.N[k]; a = np.sort(np.abs(n), axis=1)[:, 1]; w = S(a, .20, .34) * (p[:, 2] < .795); m.c = mix(m.c, m.c * .50, w); m.h += (.0030 * w).astype(np.float32)
    for q, x0, x1, z0, z1 in ((n[:, 1] < -.8, -1.03, -.52, .06, .42),):
        i = q * S(p[:, 0], x0, x0 + .006) * (1 - S(p[:, 0], x1 - .006, x1)) * S(p[:, 2], z0, z0 + .006) * (1 - S(p[:, 2], z1 - .006, z1)); m.c = mix(m.c, m.c * .58, i); m.h += (.0035 * i).astype(np.float32)
    top = (n[:, 2] > .8) * (p[:, 2] > .76); i = top * (1 - S(p[:, 0], -.80, -.793)); m.c = mix(m.c, m.c * .66, i); m.h += (.0035 * i).astype(np.float32)
def _cloth(g, k): m = belt.cloth(g, k, 270, BAG, .0145, 1.1, folds=1.4, patches=.8); bound(m, g, k); [q(m, g, k) for q in _marks]; return m
_flap = [stencil([('7.62', (0, .036), .070), ('100', (0, -.052), .062)], mk.flat((X, .4985, .610), LEFT, depth=.05), (.4, .3), (.026, .026, .017), .35), stitches([((.202, .510), (.202, .76)), ((.800, .510), (.800, .76)), ((.29, .448), (.71, .448))], LEFT, colour=THREAD)] + _marks[2:]
def flap(g, k): m = belt.cloth(g, k, 271, tuple(q * .80 for q in BAG), .0145, 1.2, folds=1.0, patches=.6); [q(m, g, k) for q in _flap]; return m
def webbing(g, k): m = belt.cloth(g, k, 291, tuple(q * .34 for q in BAG), .0110, 1.0, folds=.2); [stitches([((y + s * .018, .11), (y + s * .018, .69))], LEFT, colour=(.24, .23, .14))(m, g, k) for y in gun.STRAPS for s in (1, -1)]; [stitches([((-1.11, .585 + s * .019), (-.30, .585 + s * .019))], BACK, colour=(.24, .23, .14))(m, g, k) for s in (1, -1)]; return m
def numbers():
    """What the leaf is set by: 3, 5, 7, 9 beside its window, and lines."""
    cv = mk.Canvas(-.07, .07, -.15, .15)
    for i, t in enumerate('3579'): q = -1 if i % 2 == 0 else 1; z = -.110 + i * .050; cv.stroke([(q * .036, z), (q * .050, z)], .0032, None, 1, True)
    return cv, mk.flat((0, .989, 1.385), BACK, depth=.006)
def leaf(g, k): m = belt.steel(g, k, 252, (.075, .076, .070), .52, 1.0, matte=.6); q = mk.on(*numbers())(g, k); su.engrave(m, g, k, q, .0012, .1); su.fill(m, g, k, q, WHITE, .1); edgy(.16, .5, much=1.0, seed=336)(m, g, k); return m
leaf.colour = (.040, .042, .040)
ribbed = grooves(2, np.arange(.16, 1.13, .056), .0080, .0080, .7, lambda p, n: S(-n[:, 1], .45, .8))
polyedge = lambda seed, much=.8: edgy(.18, .55, (.088, .080, .088), .42, much, seed)
knurl = lambda axis, pitch: None
def drum(g, k): m = belt.steel(g, k, 255, (.072, .076, .070), .40, 1.1); p, n = g.P[k], g.N[k]; t = np.arctan2(p[:, 2] - 1.386, p[:, 1] - 1.0); w = np.abs(su.frac(t / (2 * np.pi) * 14) - .5) * 2 * (np.abs(n[:, 0]) < .5); m.h -= (.003 * S(w, .5, .9)).astype(np.float32); m.c = m.c * (1 - .6 * S(w, .5, .9))[:, None]; return m
drum.colour = (.072, .076, .070)

LOOKS = belt.common(200, gun.RL, gun.RY, gun.RR, belt.round_places(gun.WAY, gun.PITCH)); LOOKS.update(
    receiver=receiver, channel=dark(222, (.24, .242, .232), .38, .6, then=run_marks(1, -.5, .8, UP, .6)), slotedge=dark(223, (.17, .17, .165), .36), portedge=dark(224, (.13, .13, .125), .42, then=sooty(0, .16, .08, .5)), endblock=park(226, light=.92, then=[grooves(1, (-.640, -.775), .0034, .0035, .6, lambda p, n: np.abs(n[:, 1]) < .4), heads([((s * .100, -.612, 1.178), UP, .015, 30 * s) for s in (1, -1)]), edgy(.14, .46, seed=327), dusty(.35, seed=328)]),
    trunnion=park(227, light=1.05, then=edgy(seed=329)), pin=dark(228, (.13, .132, .125), .33, 1.1, scratches=6), bracket=park(230, light=.85), latch=dark(231, (.095, .098, .090), .37, 1.2, then=edgy(seed=331)), latch2=pale(232, .72, wear=1.2, then=edgy(seed=332)), carrier=dark(233, (.24, .24, .245), .30, 1.0, matte=0, then=run_marks(1, -.35, .32, UP, .6, tone=(.46, .455, .44))), button=dark(234, (.10, .105, .096), .36, 1.2, then=edgy(seed=333)),
    housing=dark(235, rgb(84, 82, 78), .46, 1.0, matte=.5, plum=.05, to=(.21, .205, .195), then=[heads(both(.098, ((-.200, .425, .018, None), (.530, .435, .016, None)))), edgy(seed=334), words([('S', (0, 0), .054)], mk.flat((-.098, .250, .440), LEFT), (.1, .1), .002, WHITE), words([('F', (0, 0), .054)], mk.flat((-.098, .250, .366), LEFT), (.1, .1), .002, RED)]), grip=grip, lever2=dark(237, (.12, .122, .116), .34, 1.2, then=edgy(seed=335)), trigger=dark(238, (.11, .112, .108), .32, 1.1, along=UP),
    cover=cover, coveredge=dark(242, (.17, .172, .165), .38), latchblock=black(243, 1.1, then=edgy(seed=337)), rail=calm(black(244, 1.0, then=edgy(.2, .6, seed=338)), .8), lever=dark(245, (.40, .398, .388), .40, 1.0, matte=.1, metal=.45, then=run_marks(1, -.6, 1.0, DOWN, .35, 18+200)), leverin=dark(246, (.075, .075, .075), .45, .8, matte=0), pinhead=dark(247, (.42, .415, .40), .32, 1.1), slide=dark(248, (.150, .150, .152), .42, 1.1, metal=.45, then=run_marks(0, -.10, .10, DOWN, .6)), pawl=dark(249, (.245, .247, .250), .48, 1.1, matte=.3, metal=.30, then=edgy(.2, .6, seed=370)), leaf=leaf, holdown=dark(250, (.46, .455, .44), .36, 1.0, matte=0, metal=.55), coverin=dark(251, (.34, .34, .328), .50, 1.0, matte=.4, metal=.25, then=edgy(.2, .6, much=.7, seed=375)),
    sight=pale(253, .50, .44, then=edgy(.15, .48, seed=339)), leafin=dark(254, (.03, .03, .03), .6, .4), slider=pale(256, .42, .46, matte=.5, then=edgy(.2, .6, much=.8, seed=340)), drum=drum,
    cloth=_cloth, flap=flap, webbing=webbing, buckle=dark(257, (.050, .052, .045), .42, 1.3, then=edgy(seed=341)), hanger=pale(258, .55, .42, 1.3, then=edgy(seed=342)), mouth=lambda g, k: belt.cloth(g, k, 272, tuple(q * .85 for q in BAG), .0095, 1.2), mouthin=lambda g, k: belt.cloth(g, k, 273, tuple(q * .5 for q in BAG), .0095, .6),
    chargearm=dark(259, (.12, .122, .116), .34, 1.1), chargegrip=plastic(260, then=[polyedge(343, .6)]), barrel=zones((1.40, park(261, light=.95)), (3.838, dark(289, BLACK, .47, 1.0, matte=.6, plum=.0, to=(.10, .10, .095))), (9, pale(290, then=sooty(1, 4.15, 4.35, .3)))), gastube=zones((3.335, dark(264, BROWN, .46, 1.0, matte=.4, plum=.35, to=(.24, .20, .175))), (3.462, dark(287, rgb(62, 52, 46), .46, then=edgy(seed=352))), (9, dark(288, BROWN, .44, 1.0, matte=.4, plum=.35, to=(.24, .20, .175)))), gasblock=pale(262, .82, then=[edgy(seed=344), heads(both(.050, ((2.960, .740, .016, None),)) + both(.040, ((3.420, .740, .014, None),)) + both(.052, ((3.907, .745, .016, 25),)))]), fsight=pale(263, .92, then=edgy(seed=345)), ear=calm(pale(265, .92), .5), post=dark(266, (.08, .08, .08), .5, .8),
    loop=dark(284, (.10, .102, .095), .36, 1.2), handle=plastic(269, then=[grooves(1, np.arange(1.24, 1.74, .056), .0060, .0045, .6), polyedge(346, .5)]), leg=dark(280, rgb(70, 67, 66), .44, 1.1, matte=.4, to=(.20, .195, .19), then=edgy(seed=347)), foot=L('rubber', seed=283),
    hider=pale(271, .96, .37, then=sooty(1, 4.50, 4.70, .45)), hiderin=dark(272, (.034, .032, .030), .6, .3), slotcut=dark(273, (.07, .068, .065), .5), crown=su.look('cutout'),
    guardtop=plastic(274, tuple(q * .92 for q in PLUM), then=[grooves(2, (.965, .998), .0060, .0060, .62, lambda p, n: (np.abs(n[:, 0]) > .5) * (p[:, 1] > 1.93) * (p[:, 1] < 2.595)), grooves(1, np.arange(1.96, 2.59, .058), .0060, .0055, .6, lambda p, n: (n[:, 2] > .7) * (np.abs(p[:, 0]) < .095)), belt.scuffed(371), polyedge(348)]), guardhole=L('dark', light=1.4),
    guard=plastic(275, then=[grooves(1, np.arange(1.42, 2.60, .058), .0085, .0080, .66, lambda p, n: (p[:, 2] < .455)), belt.scuffed(372), polyedge(349)]), stock=plastic(276, then=[seams([((-.86, .800), (-1.70, .800))], .0036, .004), heads(both(.130, ((-.900, .610, .021, 40),))), belt.scuffed(373, much=.9), polyedge(350)]), stockpanel=plastic(277, tuple(q * .85 for q in PLUM), then=[heads(both(.118, ((-1.030, .720, .020, -25), (-1.580, .720, .020, 60)))), belt.scuffed(374, much=.9), polyedge(351)]), pad=L('rubber', seed=278, colour=(.021, .018, .021), then=ribbed))
FLAT = dict(cloth=(*BAG, 0, .9), flap=(*BAG, 0, .9), mouth=(*BAG, 0, .9), mouthin=(.05, .05, .03, 0, .9), webbing=(.07, .065, .025, 0, .9), case=(.64, .415, .15, 1, .3), tip=(.64, .30, .16, 1, .3))
FLAT.update({k: (*(max(c * 1.6, .05) for c in (f.colour or (.03,) * 3)), 1, .42) for k, f in LOOKS.items() if k not in FLAT and getattr(f, 'colour', None) and max(f.colour) < .3 and k != 'tracer'})
