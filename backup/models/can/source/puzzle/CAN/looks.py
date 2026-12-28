"""looks.py: what the gas can is painted with."""
import math, numpy as np, surface as su, marks as mk, coat, can
S, mix, nz, f32 = su.S, su.mix, su.nz, np.float32
RED, PALE = (.350, .022, .0125), (.455, .062, .038)
FRONT, REAR = (0, 1, 0), (0, -1, 0)


def _ridge():
    """How near a place of the face is to the shoulder of the X, on the X's own side."""
    cv = mk.Canvas(-.56, .56, -.78, .60, 260); X, Y = cv.grid(); d = np.max([mk.field(F, X, Y) for F in can.FIELDS], 0); cv.a = (np.exp(-((d + .012) / .017) ** 2)).astype(f32); low = mk.Canvas(-.56, .56, -.78, .60, 260); low.a = (np.exp(-((d - .034) / .020) ** 2)).astype(f32); return cv, low
RIDGE, HOLLOW = _ridge()
def ridge(g, k):
    """Worn where something has rubbed it, not all along: some corners are bare, some hardly touched."""
    p = g.P[k]; return RIDGE.at(p[:, 0], p[:, 2]) * (np.abs(g.N[k, 1]) > .6) * (.60 + .50 * S(nz(p, 3.6, 3, 171) + .25 * nz(p, 11, 2, 172), -.10, .45))
def hollow(m, g, k):
    """Dirt lies where the pressed fields begin."""
    p = g.P[k]; q = HOLLOW.at(p[:, 0], p[:, 2]) * (np.abs(g.N[k, 1]) > .5) * S(nz(p, 12, 4, 7) + .55, 0, 1.1); m.c = mix(m.c, (.045, .018, .010), .50 * q); m.r = mix(m.r, .74, q)


# What has run down from the spout, over the shoulder and the face: (x, how wide, how far down).
DRIPS = ((.402, .030, -.36), (.352, .021, .06), (.447, .015, -.13), (.322, .008, .30), (.380, .012, -.52))
def spilled(m, g, k):
    p, n = g.P[k], g.N[k]; x, z = p[:, 0], p[:, 2]; a = np.full(len(p), -1.0, f32); on = S(p[:, 1], .035, .11)
    for i, (x0, w, end) in enumerate(DRIPS):
        way = x0 + .011 * nz(su.V(z * 5, i * 3.7, 0), 1, 2, 5) + .004 * nz(su.V(z * 21, i * 1.3, 2), 1, 2, 6); t = np.clip((z - end) / .75, 0, 1); wide = w * (.62 + .62 * t + .20 * nz(su.V(z * 9, i * 2.1, 5), 1, 2, 8)); foot = w * 1.15; d = np.where(z > end + foot, 1 - np.abs(x - way) / wide, 1 - np.hypot(x - way, (z - end - foot) * .8) / foot); a = np.maximum(a, d)
    pool = 1 - np.hypot((x - .385) / .125, (p[:, 1] - .16) / .15); a = np.maximum(a, np.where(z > .47, pool, -1)); a = a + .10 * nz(p, 40, 3, 9); q = S(a, .0, .16) * on; rim = q * (1 - S(a, .16, .42)); thick = S(a, .2, .7) * on
    m.c = mix(m.c, m.c * (.40, .42, .40) + np.asarray((.012, .005, .001), f32), .86 * q); m.c = mix(m.c, (.050, .020, .006), .62 * rim); m.r = mix(m.r, .19 + .10 * S(nz(p, 18, 3, 12), -.2, .7), .92 * q * (1 - .55 * rim)); m.m *= 1 - .5 * q; m.h += .0009 * thick
    dust = S(nz(p, 50, 3, 13) + .5 * rim, .55, 1.1) * q; m.c = mix(m.c, coat.MUD, .35 * dust); m.r = mix(m.r, .7, .5 * dust)


WORDS = [('NORTH 4', (-.140, .497), .104), ('FUEL', (0, .176), .125)]
GALLONS = [('5 GAL', (0, -.550), .096)]
def red(seed, *then, chips=1.0, wear=.9, fade=.55, low=-.50, dirt=.75, mud=.72):
    return su.look('sheet', colour=RED, seed=seed, chips=chips, wear=wear, dirt=dirt, primer=(.120, .050, .036), scratches=30, then=[coat.faded(PALE, fade, seed + 10), coat.knocked(seed + 20, 26), *then, coat.rusting(seed + 40, .95, .8, low), coat.runs(seed + 50, .42), coat.dusty(-.80, -.42, mud, seed + 60)])
FACE = lambda look, seed, *more: [hollow, coat.raised(GALLONS, (0, .25 * look[1], 0), look, size=(1.0, 1.3)), coat.rubbed(ridge, seed), coat.stenciled(WORDS, (0, .25 * look[1], 0), look, worn=.40, seed=seed + 5, size=(1.1, 1.3)), *more]


def ripples(m, g, k):
    """The bead a welder leaves: one small scale after the other, all round the can."""
    p = g.P[k]; a = np.arctan2(p[:, 2] + .06, p[:, 0]); r = np.hypot(p[:, 0], p[:, 2] + .06); s = np.abs(su.frac(a * r / .021) - .5) * 2; m.h += .0020 * s; m.c *= (1 - .20 * (1 - s))[:, None]


def sleeve(g, k):
    """Gray rubber with turned grooves, polished by hands in the middle and split a little at the ends."""
    p = g.P[k]; m = su.rubber(g, k, seed=31, colour=(.098, .098, .094), wear=.8, dust=.5); x = p[:, 0] + .150; v = nz(p, 14, 4, 33); hand = S(1 - np.abs(x) / .15 + .35 * v, .15, .9) * S(g.N[k, 2] + .7, 0, 1); w = np.abs(su.frac(x / .0245) - .5) * 2; cut = S(.34 - w, 0, .22) * (np.abs(x) < .168); m.h -= .0042 * cut; m.c *= (1 - .62 * cut)[:, None]
    m.c = mix(m.c, (.200, .196, .184), .55 * hand * (1 - cut)); m.r = mix(m.r, .46, .8 * hand * (1 - cut)); m.c = mix(m.c, (.045, .034, .024), .55 * S(nz(p, 9, 4, 35) + .3 * cut, .15, .9)); m.c = mix(m.c, (.27, .265, .25), .5 * S(g.edge[k], .35, .8)); return m


def sealing(g, k):
    """The black rubber under the glowing band."""
    m = su.rubber(g, k, seed=36, colour=(.022, .021, .020), wear=1.0, dust=.9); return m


def steel(seed, stain=.7, *then): return su.look('bright', seed=seed, light=.80, stain=stain, dirt=.9, then=[*then, coat.rusting(seed + 3, .5, .75)])
def wet(m, g, k):
    """The spout is dark on its lower side, where fuel has run for years."""
    p = g.P[k]; d = p - can.BASE; side = d @ np.asarray((can.AXIS[2], 0, -can.AXIS[0]), f32); q = S(side + .05 * nz(p, 13, 4, 21) + .5 * p[:, 1], .02, .12); m.c = mix(m.c, (.060, .034, .016), .68 * q); m.r = mix(m.r, .24, .6 * q)
def threads(m, g, k):
    s = (g.P[k] - can.BASE) @ can.AXIS.astype(f32); on = S(s, .192, .200); w = np.abs(su.frac(s / .017) - .5) * 2; m.h += .0040 * w * on; m.c *= (1 - .35 * on * (1 - w))[:, None]


def cap_marks():
    """On the cap's top: an arrow round the middle, pressed out of it."""
    cv = mk.Canvas(-.17, .17, -.17, .17, 900); t = np.radians(np.linspace(200, 340, 40)); cv.stroke(np.stack([.083 * np.cos(t), .083 * np.sin(t)], 1), .0060, None, 1, True); e = np.array((.083 * math.cos(t[-1]), .083 * math.sin(t[-1]))); cv.fill([e + (.004, .030), e + (-.022, -.012), e + (.026, -.008)]); t = t + math.pi; cv.stroke(np.stack([.083 * np.cos(t), .083 * np.sin(t)], 1), .0060, None, 1, True); cv.fill([-e - (.004, .030), -e - (-.022, -.012), -e - (.026, -.008)])
    where = mk.flat(can.spout(.386), can.AXIS, (0, 1, 0), .02, .6)
    def f(m, g, k): q = mk.on(cv, where)(g, k); m.h += .0040 * q; m.c = mix(m.c, m.c * 1.25 + .02, .5 * q)
    return f
def lid(g, k):
    p = g.P[k]; m = su.polymer(g, k, seed=41, colour=(.610, .355, .022), wear=1.0, dirt=.9, grain_=.5, scratches=60); m.c = mix(m.c, (.720, .500, .110), .45 * S(nz(p, 5, 4, 42) + .3 * g.N[k, 2], -.1, .9)); e = S(g.edge[k] + .4 * nz(p, 24, 3, 43) * g.halo[k], .40, .85); m.c = mix(m.c, (.800, .640, .300), .55 * e); m.r = mix(m.r, .50, e)
    d = np.clip(S(.80 - g.ao2[k], 0, .5) + S(.70 - g.ao[k], 0, .5), 0, 1) * S(nz(p, 16, 4, 44) + .75, 0, 1); m.c = mix(m.c, (.060, .034, .012), .78 * d); m.r = mix(m.r, .75, d); o = S(nz(p, 7, 4, 45), .25, .85); m.c = mix(m.c, m.c * (.50, .42, .30), .60 * o); return m
def ruled(fn, *then):
    def f(g, k): m = fn(g, k); [q(m, g, k) for q in then]; return m
    return f


SCRAPES = coat.scraped([((-.45, .26, -.72), .26, (1, 0, .1), 46), ((.35, .26, -.74), .24, (1, 0, -.05), 34), ((0, .27, -.75), .4, (1, 0, 0), 40), ((0, -.27, -.75), .5, (1, 0, 0), 50), ((-.57, 0, -.74), .25, (0, 1, .1), 30), ((.57, 0, -.74), .25, (0, 1, 0), 30)])
CAP_SCRAPES = coat.scraped([(can.spout(.38), .13, (0, 1, .1), 22), (can.spout(.30), .24, (.3, 1, 0), 26)], 37, (.80, .66, .34))
def foot_edge(g, k): p, n = g.P[k], g.N[k]; return S(-p[:, 2], .735, .800) * .85 + .5 * S(g.edge[k], .1, .5)
LOOKS = dict(
    panel=red(1, *FACE(FRONT, 101, spilled, coat.scraped([((-.28, .25, -.20), .30, (.6, 0, 1), 16), ((.2, .25, -.55), .2, (1, 0, .3), 10)], 7))),
    panelback=red(2, *FACE(REAR, 131, coat.scraped([((.25, -.25, .02), .34, (.8, 0, -.5), 18)], 9)), fade=.7),
    side=red(3, spilled, chips=1.1), weld=red(4, ripples, coat.rubbed(lambda g, k: .72 + 0 * g.ao[k], 151), chips=1.3), foot=red(5, coat.rubbed(foot_edge, 161), SCRAPES, chips=1.5, low=-.60, mud=.36),
    bar=red(6, chips=1.3, wear=1.0, low=None), saddle=red(7, spilled, chips=1.2, low=None),
    strap=sealing, clamp=steel(51, .8), screw=steel(52, .5), grip=sleeve, neck=steel(53, .7, threads, wet), eye=steel(54, .5), cap=ruled(lid, cap_marks(), CAP_SCRAPES),
    cord=su.look('cord', seed=61, colour=(.150, .135, .085), second=(.075, .070, .048), strand=.0105), glow=lambda g, k: su.Mat(len(k), (.80, .30, .03), 0, .5))
