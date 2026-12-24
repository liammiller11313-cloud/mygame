"""paint.py: what every part of the M1911A1 is made of, and what its people did to it. Colours linear, heights in studs."""
import math
import numpy as np, surface as su, marks as mk, shape as sh, gun
from gun import A, UP, DOWN, BACK, FRONT, RIGHT, LEFT, ZB, MUZ, SR, SF, SW, ST, SL, SUN, RS, RM, PB, LEAN, HW, RW, CUT_S
L, nz, S, mix, V = su.look, su.nz, su.S, su.mix, su.V; f32 = np.float32
HANDS = [((0, 0, -.03), .165), ((0, -.02, .40), .075), ((0, -.29, .24), .06)]          # the grip, where fingers draw the slide, the web of the hand
BRASS, STRAW, STEEL = A((.660, .430, .160)), A((.520, .330, .130)), A((.300, .300, .300))

# ── steel ────────────────────────────────────────────────────────────────────
def bluegray(g, k, seed=1, light=1.0, wear=1.0, dirt=.7, rough=.33, along=(0, 1, 0), scratches=26, muzzle=0.0, matte=0.0, edge=None):
    """Worn blue-gray steel: once deep blue, gone to gray with the years, bright where it is rubbed. matte: how much of a grain it has. muzzle: how much the holster has rubbed its front."""
    p, n = g.P[k], g.N[k]; a, x, h = su.frame_of(p, along); line = nz(V(a * 3, x * 90, h * 90), 1, 2, seed + 9); cl, f = nz(p, 5, 4, seed), nz(p, 34, 3, seed + 2); m = su.Mat(len(p), m=1.0)
    m.c = mix(A((.070, .080, .099)), A((.122, .131, .146)), .5 + .62 * cl); m.c = mix(m.c, (.100, .088, .090), .26 * S(nz(p, (6, 2.6, 6), 3, seed + 1), .25, 1.15)); m.c = m.c * (light * (1 + .07 * line * (1 - matte) + .05 * f))[:, None]; m.r = (rough + .035 * cl + .035 * line * (1 - matte) + .03 * f).astype(f32); m.h += (.00006 * line * (1 - matte)).astype(f32)
    if matte: f1, _, id_ = su.cells(p, 210, seed + 3); m.c *= (1 + matte * .16 * (id_ - .5))[:, None]; m.h += (.00011 * matte * (id_ - .5)).astype(f32); m.r += .10 * matte
    su.rub(m, g, k, np.maximum(su.hand(g, k), .75 * S(nz(p, (9, 4, 9), 3, seed + 6), .35, 1.1)), (.205, .207, .212), rough - .05, .46 * wear)
    if muzzle: q = S(p[:, 1], .80, 1.04) * (.35 + .65 * S(nz(p, (16, 5, 16), 4, seed + 11) + 1.2 * g.halo[k], -.35, .75)); m.c = mix(m.c, (.345, .342, .335), .72 * muzzle * q); m.r = mix(m.r, .27, .6 * q)
    su.line_wear(m, g, k, seed + 7, scratches, su.SILVER, .34, (.02, .10), along); su.worn_edges(m, g, k, p, 'blued', wear if edge is None else edge); su.rust(m, p, .12, seed + 4); su.grime(m, g, k, p, dirt); return m
def grooves(m, g, k, s, pitch, where, deep=.0030, bright=.55):
    """Saw-tooth cuts across a surface: s runs over them, where 0..1. Dark at the bottom, their crests rubbed."""
    t = su.frac(s / pitch); d = np.where(t < .62, 1 - t / .62, (t - .62) / .38); w = S(where, .35, .65); low = S(d, .45, .95) * w; top = S(1 - d, .72, .95) * w; m.h -= (deep * d * w).astype(f32); m.c = m.c * (1 - .72 * low)[:, None]; m.c = mix(m.c, su.BRIGHT * .82, bright * top * (.75 + .4 * nz(g.P[k], 16, 3, 402))); m.r = mix(m.r, .30, .5 * top); m.r = mix(m.r, .6, .6 * low)
def diamonds(m, g, k, a, b, pitch, where, deep=.0024, deg=30, bright=.5, dark=.6):
    q = su.checker(a, b, pitch, deg, .72); w = S(where, .35, .65); m.h -= (deep * (1 - q) * w).astype(f32); m.c = m.c * (1 - dark * (1 - S(q, .05, .6)) * w)[:, None]; m.c = mix(m.c, su.BRIGHT * .8, bright * S(q, .75, 1) * w)
def inlay(m, g, k, q, colour=BRASS, rough=.27, seed=501):
    """Brass wire hammered into a cut and filed flush: q from a canvas. A thread of dark along its edge."""
    p = g.P[k]; e = S(q, .04, .16); b = S(q, .26, .44); t = nz(p, 22, 3, seed); m.c = mix(m.c, su.DIRT, .85 * e); m.c = mix(m.c, A(colour) * (1 + .16 * t)[:, None], b); m.m = mix(m.m, 1, b); m.r = mix(m.r, rough + .05 * t, b); m.h -= (.0009 * e - .0011 * b).astype(f32)
on = lambda cv, where: mk.on(cv, where)

# ── what is written and laid into the slide ──────────────────────────────────
WORDS = mk.Canvas(-.26, .26, -.03, .03); mk.text(WORDS, 'EIGHT TILL DARK', (0, 0), .0360, middle=True, w=.0034, unsteady=.7)
LINE = mk.Canvas(-.50, .50, -.012, .012); LINE.stroke([(-.455, 0), (.455, 0)], .0028)
ROAD = mk.Canvas(-.05, .05, -.60, .60)                  # the sun's road on the water: from the bead down to the notch, wider the nearer it comes
def _road():
    rng = np.random.default_rng(12); y = .906; i = 0
    while y > -.100:
        t = (.93 - y) / 1.03; step = .0205 + .0080 * t; i += 1
        if not .195 < y < .592:
            w = (.0075 + .0200 * t) * (rng.uniform(.95, 1.25) if i % 3 == 0 else rng.uniform(.42, .85)); x = rng.normal() * (.0025 + .0050 * t); q = np.linspace(-1, 1, 7); ROAD.stroke(np.c_[x + w * q, (y - .40) + .0009 * np.sin(q * 2.2 + rng.random() * 6)], .0046 + .0018 * t)
            if i % 3 == 1 and t > .3: e = -np.sign(x) or 1; c = x + e * (w + .0085); q = np.linspace(-1, 1, 4); ROAD.stroke(np.c_[c + .0040 * q, np.full(4, y - .40 + .001)], .0044 + .0014 * t)
        y -= step
_road()
def slide(g, k):
    p, n = g.P[k], g.N[k]; m = bluegray(g, k, 3, 1.0, 1.05, .75, .32, muzzle=1.0); x, y, z = p.T
    s = y - (z - .36) * CUT_S; flank = S(np.abs(n[:, 0]), .55, .80); grooves(m, g, k, s, .0148, flank * S(s, -.112, -.110) * (1 - S(s, .0655, .0675)) * S(z, .3390, .3410) * (1 - S(z, .4330, .4360)))
    top = S(n[:, 2], .80, .95); m.r = mix(m.r, .46, .6 * top); inlay(m, g, k, on(ROAD, mk.flat((0, .40, ST), UP, (0, 1, 0), depth=.02))(g, k))
    for q in (1, -1): su.engrave(m, g, k, on(LINE, mk.flat((q * SW, .575, .3375), (q, 0, 0)))(g, k), .0016, .10)
    su.engrave(m, g, k, on(WORDS, mk.flat((-SW, .352, .3790), LEFT))(g, k), .0026, .24); q = (np.abs(y - .828) < .003) & (n[:, 1] < -.5); m.c[q] = .022; m.m[q] = .2; m.r[q] = .75; return m
MARK = mk.Canvas(-.24, .24, -.03, .03); mk.text(MARK, 'LIGHT SERVICE 218', (0, 0), .0300, middle=True, w=.0030, seed=5)
def frame(g, k):
    p, n = g.P[k], g.N[k]; strap = 1 - S(p[:, 2], .080, .100) * 1.0; strap = strap * S(n[:, 1], .10, .30) * S(p[:, 2], -.368, -.360); e, h = g.edge[k].copy(), g.halo[k].copy(); g.edge[k] = e * (1 - strap); g.halo[k] = h * (1 - strap)           # the front strap is round: no edge there, only a hand
    m = bluegray(g, k, 23, .90, .95, .8, .40, muzzle=.35, matte=.8, edge=.55); su.engrave(m, g, k, on(MARK, mk.flat((RW, .2050, .2720), RIGHT))(g, k), .0020, .18); m.c = mix(m.c, (.235, .236, .238), .42 * strap * np.clip(su.hand(g, k) * (.8 + .5 * nz(p, 11, 4, 95)), 0, 1)); m.r = mix(m.r, .27, .5 * strap * su.hand(g, k)); g.edge[k], g.halo[k] = e, h; return m
def guard(g, k): return bluegray(g, k, 29, .90, 1.05, .7, .37, along=(0, .7, .7), matte=.5, edge=.80)
def tail(g, k):
    e = g.edge[k].copy(); g.edge[k] = e * (1 - .85 * S(g.P[k][:, 2], .266, .276)); m = bluegray(g, k, 31, 1.3, 1.1, .65, .44, along=(0, -.8, .3), edge=.9); m.m = m.m * .8; g.edge[k] = e; return m          # its short ends beside the hammer lie deep: nothing rubs them
def housing(g, k):
    p, n = g.P[k], g.N[k]; m = bluegray(g, k, 37, .84, .9, .8, .40, matte=.6, edge=.7); w = S(-n[:, 1], .55, .75) * S(p[:, 2], -.372, -.366) * (1 - S(p[:, 2], -.022, -.016)) * (1 - S(np.abs(p[:, 0]), .0330, .0350)); diamonds(m, g, k, p[:, 0], p[:, 2], .0130, w, .0022, 32); return m
def control(g, k):
    p, n = g.P[k], g.N[k]; m = bluegray(g, k, 41, .60, 1.15, .6, .30); q = S(np.abs(p[:, 0]), RW + .0125, RW + .0145) * S(np.abs(n[:, 2]) + np.abs(n[:, 0]), .6, .8); q = q * ((np.abs(p[:, 1] - .2855) < .031) | (np.abs(p[:, 1] - .0545) < .030)) * S(p[:, 2], .300, .302); grooves(m, g, k, p[:, 1] + .2, .0088, q, .0020, .7); return m
def button(g, k):
    p, n = g.P[k], g.N[k]; m = bluegray(g, k, 43, .50, 1.1, .6, .32); diamonds(m, g, k, p[:, 1], p[:, 2], .0100, S(np.abs(n[:, 0]), .85, .95) * (1 - S(np.hypot(p[:, 1] - .2120, p[:, 2] - .1430), .0155, .0170)), .0018, 45); return m
def hammer(g, k):
    p, n = g.P[k], g.N[k]; m = bluegray(g, k, 47, 1.4, 1.1, .6, .44, along=(0, -.8, .6)); m.m = m.m * .8; w = S(n[:, 2] - .35 * n[:, 1], .50, .70) * (1 - S(p[:, 1], -.2020, -.1990)) * (1 - S(np.abs(p[:, 0]), .0150, .0165)); diamonds(m, g, k, p[:, 0], p[:, 1], .0098, w, .0020, 40, .65); f = S(n[:, 1], .8, .95) * S(p[:, 2], .33, .34); m.c = mix(m.c, STEEL, .75 * f); return m
def trigger(g, k):
    p, n = g.P[k], g.N[k]; m = bluegray(g, k, 53, .60, 1.1, .6, .30, along=(0, 0, 1)); w = S(n[:, 1], .55, .75) * (1 - S(np.abs(p[:, 0]), .0185, .0200)) * (1 - S(p[:, 2], .200, .206)) * S(p[:, 2], .108, .112); grooves(m, g, k, p[:, 0] + .1, .0074, w, .0014, .6); return m

# ── the sun ──────────────────────────────────────────────────────────────────
def sun(g, k):
    p, n = g.P[k], g.N[k]; m = bluegray(g, k, 61, .60, 1.15, .5, .31); d = p[:, [0, 2]] - SUN.astype(f32); r, a = np.hypot(*d.T), np.degrees(np.arctan2(d[:, 1], d[:, 0])); back, front, rim = S(-n[:, 1], .8, .95) * (p[:, 1] < PB + .003), S(n[:, 1], .7, .9) * (p[:, 1] > SR - .004) * S(r, .0905, .0925), S((n[:, 0] * d[:, 0] + n[:, 2] * d[:, 1]) / np.maximum(r, 1e-6), .75, .9) * S(r, RS - .004, RS - .002)
    inlay(m, g, k, np.clip(1 - np.abs(r - .0755) / .0052, 0, 1) * back)                                   # the edge of the sun's disc, laid in brass
    t = np.abs(su.frac(a / 11.25 + .5) - .5) * 11.25 * math.pi / 180 * r; inlay(m, g, k, (np.clip(1 - t / (.0062 - .018 * (r - .09)), 0, 1) * front * S(RS - r, .0050, .0080)).astype(f32))      # brass rays in the side the others see
    return m
def ash(g, k, seed=1):
    """A vial whose light has gone out: smoked amber glass, a pale thread of what once burned still in its middle."""
    p = g.P[k]; m = su.Mat(len(p), (.128, .073, .031), 0.0, .15); cl = nz(p, 60, 3, seed); d = np.full(len(p), 9., f32); u = np.zeros(len(p), f32)
    for i in range(4):
        for q in (-1, 1): t = math.radians(22.5 * i); a = A((q * math.cos(t), math.sin(t))); v = p[:, [0, 2]] - SUN.astype(f32); s_ = np.abs(v @ A((-a[1], a[0]))); e = np.where(v @ a > 0, s_, 9); u = np.where(e < d, v @ a - RM, u); d = np.minimum(d, e)
    core = (1 - S(d + .0012 * cl, .0005, .0062)) * (1 - S(np.abs(u), .0110, .0200)); m.c = mix(m.c, (.430, .320, .180), .74 * core); m.c = mix(m.c, (.040, .020, .008), .70 * S(d, .0080, .0132)); m.c *= (1 + .10 * cl)[:, None]; m.r += (.04 * S(nz(p, 70, 2, seed + 1), 0, 1)).astype(f32); q = np.clip((.70 - g.ao2[k]) * 1.4, 0, 1); m.c = mix(m.c, (.040, .030, .018), .5 * q); return m
def fin(g, k): m = bluegray(g, k, 67, .52, 1.1, .7, .33); return m

# ── the barrel ───────────────────────────────────────────────────────────────
STAR = mk.Canvas(-.05, .05, -.05, .05); mk.drawing(STAR, 'sun', (-.004, 0), .066, .0029, turn=90)          # upright for somebody who looks at the gun from its right
def heat(y):
    """The colours steel takes in a fire, from the muzzle back: blue, violet, bronze, straw, and then the brass."""
    return su.ramp(MUZ - y, [(0, (.050, .092, .235)), (.030, (.060, .098, .260)), (.052, (.120, .062, .200)), (.076, (.265, .090, .100)), (.100, (.450, .215, .085)), (.135, (.620, .385, .130)), (.19, tuple(BRASS))])
def barrel(g, k):
    p, n = g.P[k], g.N[k]; w = .010 * nz(p, (18, 9, 18), 3, 71); m = su.Mat(len(p), m=1.0, r=.22); turn = nz(V(p[:, 1] * 210, 0, 0), 1, 2, 72); run = nz(V(p[:, 1] * 2.2, *(p[:, [0, 2]].T * 120)), 1, 2, 73); c = nz(p, 7, 4, 74); m.c = heat(p[:, 1] + w) * (1 + .05 * turn + .07 * run + .06 * c)[:, None]; m.r = (.215 + .03 * turn + .03 * run + .03 * c).astype(f32); m.h += (.00007 * turn).astype(f32)
    m.c = mix(m.c, STRAW * .62, .40 * S(nz(p, 9, 4, 75), .15, 1.0)); su.line_wear(m, g, k, 76, 26, (.78, .60, .34), .45, (.05, .25), (0, 1, 0)); su.worn_edges(m, g, k, p, 'brass', .9)
    su.engrave(m, g, k, on(STAR, mk.rolled((0, .405, ZB), FRONT, .0565, (.62, 0, .78)))(g, k), .0016, .22); su.grime(m, g, k, p, .55, (.030, .021, .010)); return m
def crown(g, k): m = su.cutout(g, k, 77); m.c = mix(m.c, heat(g.P[k][:, 1]) * 1.5, .55); su.soot(m, g.P[k], .35 * S(nz(g.P[k], 30, 3, 78), -.2, .8)); return m
def bore(g, k):
    """Polished at the mouth, black further in, and the six grooves that turn as they go."""
    p = g.P[k]; m = su.bore(g, k, (0, MUZ, ZB), FRONT, .13, 1.25); a = np.arctan2(p[:, 2] - ZB, p[:, 0]) + (MUZ - p[:, 1]) * 7.5; land = S(np.cos(6 * a), -.25, .25); m.c = m.c * (.50 + .95 * land)[:, None]; m.h += (.0011 * land).astype(f32); return m
def inside(g, k): m = su.dark(g, k, 2.4); m.m[:] = .9; m.r[:] = .45; m.c = mix(m.c, (.085, .086, .088), .5 * S(nz(g.P[k], (14, 4, 14), 3, 81), 0, 1)); return m

# ── the wood: checkered once, and then somebody with patience and a knife ────
LEANV = (0, math.sin(LEAN), math.cos(LEAN)); MID = (-.0350, -.0960)                     # the middle of the carved field
NOON, DUSK = mk.Canvas(-.08, .08, -.08, .08), mk.Canvas(-.08, .08, -.08, .08)
def _carve():
    rng = np.random.default_rng(3); j = lambda P: A(P, float) + rng.normal(size=(len(P), 2)) * .0004; t = np.linspace(0, 2 * np.pi, 30); c = A((0, .0190))               # noon: small and high over the sea (as a ring in the middle of the field it looked like an eye)
    NOON.stroke(j(c + np.c_[.0150 * np.cos(t), .0150 * np.sin(t)]), .0038); NOON.stroke(j([(-.0640, -.0265), (-.02, -.0260), (.02, -.0268), (.0640, -.0265)]), .0040)
    for i in range(12): a = i * np.pi / 6 + rng.normal() * .03; e = A((math.cos(a), math.sin(a))); NOON.stroke([c + e * .0225, c + e * (.0430 if i % 2 == 0 else .0345)], .0046 if i % 2 == 0 else .0038, .0014)
    for i, w in enumerate((.050, .034)): x = np.linspace(-w, w, 21); NOON.stroke(np.c_[x, -.0265 - .0145 * (i + 1) + .0024 * np.sin(x * 190 + i + 1)], .0036, .0030)
    z0 = -.012; t = np.linspace(0, np.pi, 24); DUSK.stroke(j(np.c_[.0255 * np.cos(t), z0 + .0255 * np.sin(t)]), .0040); DUSK.stroke(j([(-.063, z0), (-.02, z0 + .0006), (.02, z0 - .0004), (.063, z0)]), .0040)
    for i in range(8): a = np.pi * (i + .5) / 8 + rng.normal() * .02; e = A((math.cos(a), math.sin(a))); DUSK.stroke([e * .0345 + (0, z0), e * (.0640 if i % 2 else .0530) + (0, z0)], .0048, .0014)
    for i, w in enumerate((.046, .034, .020)): x = np.linspace(-w, w, 21); DUSK.stroke(np.c_[x, z0 - .0145 * (i + 1) + .0024 * np.sin(x * 190 + i)], .0036, .0030)
_carve()
def wood(g, k):
    p, n = g.P[k], g.N[k]; m = su.walnut(g, k, 14, LEANV, 1.15, 1.0, 26); hd = np.clip(su.hand(g, k) * (.8 + .4 * nz(p, 8, 3, 91)), 0, 1)
    for q in (1, -1):
        i = np.flatnonzero(p[:, 0] * q > 0)
        if not len(i): continue
        P = p[i].astype(float); W = mk.flat((q * .09, *MID), (q, 0, 0), LEANV, depth=.09, facing=.30); u, v, w = W(P, n[i].astype(float)); c, s_ = math.cos(LEAN), math.sin(LEAN); put = lambda y, z: (q * ((y - MID[0]) * c - (z - MID[1]) * s_), (y - MID[0]) * s_ + (z - MID[1]) * c)
        zs = np.linspace(gun.GT - .014, gun.GB + .013, 60); E = A([gun.panel_edges(z) for z in zs]); O = np.r_[[put(y - .0165, z) for (y, _), z in zip(E, zs)], [put(y + .0150, z) for (_, y), z in zip(E[::-1], zs[::-1])]]; f = mk.field(O, u, v)
        for y, z in gun.SCREWS: a, b = put(y, z); f = np.minimum(f, ((np.abs(u - a) / .043 + np.abs(v - b) / .060) - 1) * .034)
        ring = np.hypot(u, v) - .0770; f = np.minimum(f, ring); area = S(f, .0030, .0046) * w; q_ = su.checker(u, v, .0128, 31, .74); keep = 1 - .55 * S(hd[i], .55, 1.0) * (.7 + .5 * nz(p[i], 12, 3, 92))         # the hand has worn the diamonds down where it lies
        m.h[i] -= (.0030 * (1 - q_) * area * np.clip(keep, .3, 1)).astype(f32); m.c[i] *= (1 - .58 * (1 - S(q_, .05, .62)) * area)[:, None]; m.c[i] = mix(m.c[i], (.205, .105, .048), .22 * S(q_, .82, 1) * area * keep)
        b = np.clip(1 - np.abs(f) / .0036, 0, 1) * w; cut = np.maximum(b * .85, mk.on(NOON if q > 0 else DUSK, W)(g, k[i])); d = S(cut, .10, .60); m.h[i] -= (.0034 * cut).astype(f32); m.c[i] = mix(m.c[i], (.0105, .0058, .0030), .93 * d); m.c[i] = mix(m.c[i], (.250, .135, .066), .30 * S(cut, .01, .06) * (1 - d) * (b < .05)); m.r[i] = mix(m.r[i], .72, d)
    return m

# ── the small things ─────────────────────────────────────────────────────────
TOWER = mk.Canvas(-.05, .05, -.09, .09)
def _tower():
    c = TOWER; c.fill([(-.0150, -.0420), (.0150, -.0420), (.0088, .0120), (-.0088, .0120)]); c.fill([(-.0140, .0130), (.0140, .0130), (.0140, .0172), (-.0140, .0172)]); c.fill([(-.0125, .0318), (.0125, .0318), (0, .0455)]); c.stroke([(-.0285, -.0432), (.0285, -.0432)], .0030, None, 1, True)
    for q in (-1, 1): c.stroke([(q * .0078, .0178), (q * .0078, .0315)], .0019, None, 1, True); [c.stroke([(q * .0165, .0245 + a), (q * .0335, .0245 + b)], .0026, .0016, 1, True) for a, b in ((0, 0), (.0062, .0150), (-.0062, -.0150))]
    U, W = c.grid(); c.a[(np.abs(U) < .0024) & (np.abs(W + .008) < .0052)] = 0
_tower()
def tag(g, k):
    m = su.stainless(g, k, 21, .92, 1.0, .6, along=(0, 0, 1)); f = gun.Charm.frame; c = f(0, -.0790, 0); n_ = f(0, 0, 1) - f(0, 0, 0)
    for q in (1, -1): su.engrave(m, g, k, on(TOWER, mk.flat(c + q * n_ * .0035, q * n_, depth=.004))(g, k), .0018, .12)
    return m
MOON = mk.Canvas(-.04, .04, -.04, .04); _t = np.linspace(-1.35, 1.35, 20); MOON.fill(np.r_[np.c_[-.020 * np.cos(_t), .020 * np.sin(_t)], np.c_[-.0100 * np.cos(_t) + .0018, .0195 * np.sin(_t)][::-1]])
def follower(g, k): m = su.stainless(g, k, 27, .85, 1.0, .5); su.engrave(m, g, k, on(MOON, mk.flat((0, -.0941 + (.308 + .374) * gun.TL - .015, .308), UP, (0, 1, 0), depth=.02))(g, k), .0016, .15); return m
def mag(g, k):
    p, n = g.P[k], g.N[k]; m = bluegray(g, k, 83, .92, 1.0, .7, .36, along=LEANV); c = -.0941 + (p[:, 2] + .374) * gun.TL; w = S(np.abs(n[:, 0]), .7, .9)
    for i in range(7): z = .205 - i * .072; d = np.hypot((p[:, 1] - (-.0941 + (z + .374) * gun.TL) + .045), p[:, 2] - z); hole = S(.0128 - d, 0, .0022) * w; b = S(.0105 - d, 0, .0030) * w; m.c = mix(m.c, (.010, .009, .008), hole); m.c = mix(m.c, BRASS * .55 * (.35 + .65 * S(d, .0005, .0095))[:, None], b); m.h -= (.0030 * hole).astype(f32); m.r = mix(m.r, .30, hole)          # small round windows, brass behind them
    return m
def plug(g, k): p, n = g.P[k], g.N[k]; m = bluegray(g, k, 87, .75, 1.2, .7, .30, muzzle=.6); return m

su.BASE['blued'] = (.075, .088, .112, 1, .34)
LOOKS = dict(slide=slide, slidein=inside, port=L('bright', seed=5, light=.92, stain=.2, dirt=.5), cut=L('bright', seed=6, light=.98, stain=.05, dirt=.35, scratches=8, wear=.6), stop=lambda g, k: bluegray(g, k, 9, 1.35, 1.0, .5, .30, along=(0, 0, 1)), pin=L('bright', seed=8, light=.80), bushing=L('bright', seed=4, light=.92, along=(1, 0, 0)), plug=plug, sun=sun, fin=fin, screw=L('bright', seed=12, light=.75), bead=L('vial', colour=(.72, .36, .07)), vial=ash,
             barrel=barrel, crown=crown, chamber=L('dark', light=2.2), ramp=L('bright', seed=13), bore=bore, frame=frame, trough=inside, well=L('dark'), slotin=inside, guard=guard, tail=tail, housing=housing, loop=L('bright', seed=15, light=.7), control=control, button=button,
             wood=wood, woodback=L('walnut', along=LEANV, seed=19), washer=L('brass', seed=16, polish=.55), gripscrew=L('brass', seed=17, polish=.75), hammer=hammer, trigger=trigger, mag=mag, follower=follower, magfoot=lambda g, k: bluegray(g, k, 85, .62, 1.0, .75, .33), chain=L('stainless', seed=20, light=.85), tag=tag)
