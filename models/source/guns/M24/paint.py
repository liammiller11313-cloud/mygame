"""paint.py: what every part of the M24 is made of. Shared: belt.steel, far.sockets ... Colours linear, heights in studs.

The colours are the owner's own (ref/M24_color_side.png): an olive stock with soft darker, greener and tan patches, a black scope, barrel and receiver in plain gray steel, two bright rods with a wheel before the olive butt."""
import math, numpy as np, surface as su, marks as mk, belt, far, gun
from belt import dark, L, A, S, V, nz, mix, edgy, sooty, dusty, rubbed, grooves, seams, run_marks, calm, rgb, UP, DOWN, FRONT, BACK, RIGHT, LEFT
from far import sockets
f32 = np.float32
at = lambda x, y, z: tuple(np.array([x, y, z]) + gun.O)               # gun.py's own numbers -> where they are on the finished gun
OLIVE, MOSS, TAN, SHADE, BROWN = rgb(86, 89, 50), rgb(62, 73, 42), rgb(120, 113, 74), rgb(50, 55, 31), rgb(84, 75, 47)
STEEL, BLACK, SCOPE = rgb(86, 88, 90), rgb(34, 34, 35), rgb(27, 27, 30)
WHITE = (.62, .61, .57)
HANDS = [(at(0, -.02, -.12), .20), (at(0, .12, .10), .16), (at(0, 2.35, .10), .30), (at(0, -.60, .27), .20), (at(.262, .404, .112), .07), (at(0, .99, .85), .06), (at(.20, .99, .60), .05)]

# ── the stock: a hard rough skin over fiber, sprayed olive, soft patches of other greens over it ─────────────────────────
def camo(seed=1, light=1.0, patches=1.0, chips=1.0, shade=1.0):
    def f(g, k):
        p, n = g.P[k], g.N[k]; m = su.Mat(len(p), OLIVE, 0.0, .66); w = p + .05 * np.stack([nz(p, 5, 2, seed + i) for i in range(3)], 1)
        for i, (c, lo, much, fr) in enumerate(((MOSS, -.10, .72, (2.7, 1.5, 2.7)), (TAN, .02, .60, (2.9, 1.7, 2.9)), (SHADE, .10, .55, (3.3, 1.9, 3.3)), (BROWN, .16, .50, (4.2, 2.4, 4.2)))):
            a = S(nz(w, fr, 3, seed + 11 * i + 5, gain=.46), lo, lo + .72) * much * patches; m.c = mix(m.c, c, a)
        m.c = m.c * light * 1.15; f1, _, id_ = su.cells(p, 118, seed + 3); sp = S(f1, .12, .62); fine = nz(p, 85, 3, seed + 4); m.h += (.00085 * (1 - sp) + .00035 * fine).astype(f32); m.c *= (1 + .11 * (id_ - .5) + .05 * fine + .10 * nz(p, 9, 4, seed + 6))[:, None]; m.r += (.05 * fine).astype(f32)
        speck = S(nz(p, 120, 2, seed + 8), .62, .80); m.c = mix(m.c, SHADE, .45 * speck)                                                     # the grit that is in it
        h = np.clip(su.hand(g, k) * (.8 + .5 * nz(p, 8, 4, seed + 9)), 0, 1); m.c = mix(m.c, m.c * .62 + .004, .55 * h); m.r = mix(m.r, .42, .60 * h); m.h *= 1 - .6 * h          # where hands lie it is dark and smooth
        # dark where it lies in its own shade: under the belly, along the seam and the ends, in the fold behind the comb, as on the owner's picture
        q0 = p - A(gun.O); lo = np.interp(q0[:, 1], [-1.26, -.55, -.27, -.2, .05, .30, .60, 1.0, 1.47, 2.27, 2.9, 3.2], [-.54, -.33, -.21, -.33, -.35, -.03, -.024, .016, .052, .079, .107, .12]); cl = .035 * nz(p, 4.2, 3, seed + 21); belly = 1 - S(q0[:, 2] - lo + cl, .01, .150); far_end = S(q0[:, 1] + cl, 3.02, 3.17) + (1 - S(np.abs(q0[:, 1] - gun.SEAM) + .4 * cl, .0, .050)) * .7 + (1 - S(q0[:, 1] - gun.cutline(q0[:, 2]) + .6 * cl, .0, .085)); fold = np.exp(-(gun.line_near(q0[:, 1], q0[:, 2], *gun.CREASE) / .060) ** 2)
        dim = np.clip(.80 * belly + .80 * np.clip(far_end, 0, 1) + .75 * fold, 0, 1) * shade; m.c = mix(m.c, m.c * A((.34, .37, .33)), .90 * dim)
        # rubbed lighter along its ridges, through to the gray fiber at a few hard edges
        v = nz(p, 22, 4, seed + 10); e = S(g.edge[k] * (1 + .6 * v) + .15 * g.halo[k], .22, .62); m.c = mix(m.c, A(TAN) * 1.25, .55 * e); q = S(nz(p, 38, 4, seed + 12, gain=.6) + .9 * nz(p, 7, 3, seed + 13) + 1.7 * g.edge[k] + .7 * g.halo[k], 1.62, 1.72) * chips; m.c = mix(m.c, (.055, .054, .050), .9 * q); m.h -= (.0011 * q).astype(f32); m.r = mix(m.r, .55, q)
        su.line_wear(m, g, k, seed + 7, 16, A(TAN) * 1.35, .45, (.03, .16), FRONT); d = np.clip((.82 - g.ao[k]) * 1.2 + (.84 - g.ao2[k]) * .9 + .14 * nz(p, 24, 4, seed + 14), 0, 1); m.c = mix(m.c, (.020, .019, .011), .72 * d)
        m.c = mix(m.c, m.c * .66, .55 * S(-n[:, 2], .25, .95)); return m                                                                     # dirt from below
    f.colour = OLIVE; return f
_stock = camo(1)
def stock(g, k):
    m = _stock(g, k); mk.painted(NAMES[0], NAMES[1], (.30, .29, .17), .55)(m, g, k); return m
_cv = mk.Canvas(-.30, .30, -.06, .06); mk.text(_cv, 'E 4417', (0, 0), .058, middle=True, w=.0050); NAMES = _cv, mk.flat(at(-.13, -.72, .115), LEFT, depth=.05)
def pad(g, k):
    """Rubber, dyed like the stock and worn pale; across its back run flat bars."""
    p, n = g.P[k], g.N[k]; m = su.Mat(len(p), rgb(94, 95, 60), 0.0, .80); q = p - A(gun.O); m.c = mix(m.c, TAN, .55 * S(nz(p, 5, 4, 501), -.3, .7)); m.c = mix(m.c, SHADE, .5 * S(nz(p, 6, 3, 502), .1, .8)); m.c *= (1 + .10 * nz(p, 60, 3, 503))[:, None]; m.h += (.0004 * nz(p, 90, 2, 504)).astype(f32)
    b = S(-n[:, 1], .80, .92) * S(q[:, 2], -.44, -.42) * (1 - S(q[:, 2], .135, .155)) * (1 - S(np.abs(q[:, 0]), .074, .080)); t = su.near(q[:, 2] + .0, .0380) / .0190; w = (1 - S(t, .22, .42)) * b; m.h -= (.0060 * w).astype(f32); m.c = m.c * (1 - .72 * w)[:, None]; rim = np.clip(1 - np.abs(np.maximum(np.abs(q[:, 0]) - .080, np.abs(q[:, 2] + .143) - .300)) / .005, 0, 1) * S(-n[:, 1], .7, .9); m.h -= (.0040 * rim).astype(f32); m.c = m.c * (1 - .6 * rim)[:, None]
    e = S(g.edge[k] + .5 * g.halo[k] + .2 * nz(p, 18, 4, 505), .15, .8); m.c = mix(m.c, A(TAN) * 1.2, .45 * e); d = np.clip((.85 - g.ao2[k]) * 1.2 + (.8 - g.ao[k]) * .6 + .2 * nz(p, 12, 4, 506), 0, 1); m.c = mix(m.c, (.022, .020, .012), .75 * d); return m
pad.colour = OLIVE

# ── steel and black ──────────────────────────────────────────────────────────
def gray(seed, light=1.0, rough=.44, wear=1.0, then=(), **kw):
    """Plain gray steel, matt, with clouds in it; brown specks in its corners."""
    return dark(seed, tuple(q * light for q in STEEL), rough, wear, then=then, **{**dict(matte=.45, plum=.08, rusty=.22, to=(.26, .262, .262), metal=.82, scratches=26), **kw})
def black(seed, light=1.0, rough=.48, wear=1.0, then=(), **kw): return dark(seed, tuple(q * light for q in BLACK), rough, wear, then=then, **{**dict(matte=.5, plum=.06, rusty=.10, to=(.105, .106, .108), metal=.72, scratches=18), **kw})
E = lambda seed, much=.8, to=(.30, .30, .295): edgy(.18, .55, to, .32, much, seed)
def anod(seed, c=SCOPE, rough=.46, wear=1.0, then=()):
    """The scope's skin: black, satin, a little blue in it, nicked to bare aluminum at its edges."""
    then = [then] if callable(then) else list(then)
    def f(g, k):
        p = g.P[k]; m = su.anodized(g, k, seed, c, wear=.55 * wear, dirt=.45, scratches=12); m.m = np.full(len(k), .35, f32) + .5 * (m.m > .9); m.r = m.r - np.median(m.r) + rough + .03 * nz(p, 40, 3, seed + 1); s = S(nz(V(p[:, 0] * 40, p[:, 1] * 6, p[:, 2] * 40), 1, 3, seed + 2), .45, .85) * S(nz(p, 4, 3, seed + 3), -.2, .5); m.c = mix(m.c, (.050, .050, .054), .6 * s); edgy(.22, .60, (.16, .162, .168), .36, .75 * wear, seed + 4)(m, g, k); m.c = mix(m.c, (.060, .055, .045), .22 * S(p[:, 2] * 0 + g.N[k][:, 2], .5, 1) * S(nz(p, 7, 4, seed + 5), -.2, .7)); [q(m, g, k) for q in then]; return m
    f.colour = c; return f
def knurl(axis, centre, lo, hi, n, deep=.0032, off=None):
    """Grip ribs along a knob's side: n round it, between lo and hi along its axis."""
    ax = [i for i in range(3) if i != axis]; c = A(at(*centre))
    def f(m, g, k):
        p, nn = g.P[k], g.N[k]; h = p[:, axis] - c[axis]; a = np.arctan2(p[:, ax[1]] - c[ax[1]], p[:, ax[0]] - c[ax[0]]); on = S(h, lo, lo + .004) * (1 - S(h, hi - .004, hi)) * (np.abs(nn[:, axis]) < .5); on = on * (np.hypot(p[:, ax[0]] - c[ax[0]], p[:, ax[1]] - c[ax[1]]) < .13); t = np.abs(su.frac(a / (2 * np.pi) * n) - .5) * 2; w = (1 - S(t, .20, .55)) * on; m.h -= (deep * w).astype(f32); m.c = m.c * (1 - .62 * w)[:, None]; m.c = mix(m.c, (.085, .086, .090), .50 * S(t, .75, .95) * on); m.r = mix(m.r, .7, .5 * w)
    return f
def dial(axis, centre, r, n=10, step=1, lo=.150, seed=1):
    """A drum's scale: numbers all round, long and short lines under them, white."""
    c = mk.Canvas(-math.pi * r, math.pi * r, 0, .10); w = 2 * math.pi * r / n
    for i in range(n):
        u = -math.pi * r + (i + .5) * w; mk.text(c, str(i * step), (u, .0400), .0290, middle=True, w=.0034, unsteady=0)
        for j in range(4): c.stroke([(u + j * w / 4, .002), (u + j * w / 4, .0165 if j == 0 else .0095)], .0016, None, 1, True)
    ctr = np.array(centre, float); ctr[axis] += .134; return mk.painted(c, mk.rolled(at(*ctr), np.eye(3)[axis], r, BACK), WHITE, .12)
YK = .990; Z0 = gun.SCOPE
def words(t, where, size, filled=(.30, .295, .27), long=.5, deep=.0020, worn=.5): c = mk.Canvas(-long, long, -.05, .05); mk.text(c, t, (0, 0), size, middle=True, w=size * .125, unsteady=.3); return mk.cut(c, where, deep, .12, filled, worn)
on_tube = lambda y, r, z, zero, turn=1: (lambda f: (lambda p, n: (lambda u, h, w: (turn * h, -turn * u, w))(*f(p, n))))(mk.rolled(at(0, y, z), FRONT, r, zero))            # letters that run along the barrel
def lines_round(axis, places, half=.0022, deep=.0022, much=.6): return grooves(axis, [q + gun.O[axis] for q in places], half, deep, much)
tube = anod(301, then=[lines_round(1, (.300, 1.955, 2.090, 2.150), .0028, .0032), words('3.5-10 X 40', on_tube(.250, .1255, Z0, LEFT, -1), .034, long=.3), words('10X  M3A', on_tube(1.32 + .22, .0915, Z0, LEFT, -1), .001, long=.1)][:2])
def glass(tint, rim, seed):
    """Coated glass over a dark tube: nearly black, a ring of violet or green toward its rim, a soft shine."""
    def f(g, k):
        p = g.P[k] - A(at(0, 0, Z0)); e = np.hypot(p[:, 0], p[:, 2]) / .118; m = su.Mat(len(p), (.0045, .0050, .0065), .25, .10); a = S(e, .30, 1.0); m.c = mix(m.c, tint, .85 * a * (.75 + .5 * S(p[:, 2] / .118 + .5 * p[:, 0] / .118, -.6, .9))); m.c = mix(m.c, rim, .75 * np.exp(-((e - .80) / .10) ** 2) * S(p[:, 2] - p[:, 0], -.05, .12)); m.r = (.09 + .05 * S(nz(p, 26, 3, seed), .2, .9)).astype(f32); return m
    f.colour = tint; return f
def rubberring(g, k): m = su.rubber(g, k, 311, (.0125, .0122, .0125), 1.0, .5); p = g.P[k]; lines_round(1, (.046, .058, .070), .0024, .0035, .55)(m, g, k); return m
rubberring.colour = (.012, .012, .012)
lockring = anod(312, tuple(q * 1.25 for q in SCOPE), .42, then=knurl(1, (0, 0, Z0), .478, .514, 44, .0030))
turret = anod(313, tuple(q * 1.05 for q in SCOPE), .48, then=[knurl(2, (0, YK, Z0), .216, .284, 40), knurl(0, (0, YK, Z0), .183, .232, 36), knurl(2, (0, .330, Z0), .150, .200, 44)])
drum = anod(314, tuple(q * .95 for q in SCOPE), .50, .8, then=[dial(2, (0, YK, Z0), .0810), dial(0, (0, YK, Z0), .0705, 10, 1)])
PLUGS = [(at(0, YK, Z0 + .297), UP, .026, 'slot', 30), (at(.245, YK, Z0), RIGHT, .022, 'slot', 70)] + [(at(x * .124, y + q, Z0 + .041), UP, .0135, 'hex', 40 * q) for x in (1, -1) for y in (.730, 1.330) for q in (-.027, .027)] + [(at(.079, y, .468), RIGHT, .0225, 'slot', 20) for y in (.730, 1.330)] + [(at(0, y, .4980), UP, .0185, 'slot', 50 * y) for y in (.590, 1.505)] \
    + [(at(q * .038, 4.700, .442), (q, 0, 0), .0095, 'slot', 35) for q in (1, -1)] + [(at(0, 1.431, .030), DOWN, .019, 'hex', 0), (at(0, .292, -.040), DOWN, .017, 'hex', 0)]
screw = dark(320, rgb(62, 63, 64), .38, 1.0, then=[sockets(PLUGS)], scratches=0, plum=.1, rusty=.3, metal=.9)

RR = gun.RR
def lathe(spread=.55, much=.10, seed=347):
    """The clouds calmed; the fine rings the lathe has left, and long pale streaks where it lay in cars and on sills."""
    def f(m, g, k):
        p = g.P[k]; mid = np.maximum(np.median(m.c, 0), 1e-4); m.c = (mid * (1 + (m.c / mid - 1) * spread)).astype(f32); t = nz(V(p[:, 0] * 2, p[:, 1] * 130, p[:, 2] * 2), 1, 2, seed); m.c *= (1 + much * t)[:, None]; m.r += (.05 * t).astype(f32); m.h += (.00022 * t).astype(f32)
        s_ = S(nz(V(p[:, 0] * 60, p[:, 1] * 2.2, p[:, 2] * 60), 1, 3, seed + 1), .38, .85) * S(nz(p, 2.6, 3, seed + 2), -.15, .5); m.c = mix(m.c, (.215, .217, .215), .45 * s_); m.r = mix(m.r, .33, .4 * s_)
    return f
receiver = gray(331, 1.35, then=[lathe(.6, .05), words('M24  7.62 MM', on_tube(1.02, RR, gun.BORE, (-.95, 0, .30), -1), .036, (.150, .150, .145), long=.4), words('E 4417', on_tube(.62, RR, gun.BORE, (-.95, 0, .30), -1), .030, (.150, .150, .145), long=.2), E(332), dusty(.30, seed=334)])
barrel = gray(341, 1.18, .42, then=[lathe(), words('7.62 NATO', on_tube(1.92, .083, gun.BORE, (-.75, 0, .66), -1), .034, (.150, .150, .145), long=.3), sooty(1, gun.MUZ - .10 + gun.O[1], gun.MUZ + .02 + gun.O[1], .75), E(342, .7), lambda m, g, k: su.rust(m, g.P[k], .22, 344)], scratches=40)
def crown(g, k): m = su.cutout(g, k, 345); su.soot(m, g.P[k], .45 + .3 * nz(g.P[k], 22, 3, 346)); return m
bright = lambda seed, light=1.0, then=(), **kw: dark(seed, tuple(q * light for q in rgb(168, 168, 166)), .30, 1.0, then=then, **{**dict(matte=.0, plum=.03, rusty=.06, to=(.55, .55, .54), scratches=40, dirt=.5), **kw})
boltbody = bright(351, .85, then=[run_marks(1, gun.O[1] + .5, gun.O[1] + 1.3, UP, .5, 352)])
hand_iron = black(353, 1.15, .40, 1.2, then=[E(354, .9), rubbed(at(.262, .404, .112), (.05, .05, .05), (.26, .26, .258), .75, .28, 355)])
def follower(g, k): m = gray(361, 1.5, .38)(g, k); return m
follower.colour = STEEL
rod = bright(371, 1.05, along=FRONT, then=[run_marks(1, -1.40, -1.15, UP, .4, 372)])
collar = gray(373, 1.2, .36, then=[E(374, .9)])
wheelface = camo(41, .95, .7, .4, 0)
def wheel(g, k): m = wheelface(g, k); knurl(1, (0, 0, -.0825), -1.20, -1.12, 40, .0040)(m, g, k); m.c = mix(m.c, m.c * .55, .35); E(376, .55)(m, g, k); return m
wheel.colour = OLIVE
endplate = anod(377, rgb(33, 33, 34), .55, 1.1); plate = anod(378, rgb(30, 30, 30), .58, 1.0)
def inlet(g, k): m = su.Mat(len(k), (.021, .020, .017), .0, .80); p = g.P[k]; m.c *= (1 + .3 * nz(p, 30, 3, 381))[:, None]; return m
inlet.colour = (.02, .02, .017)
brass = belt.case_paint(391, .418, gun.SHELL[0] + gun.O[1])
LOOKS = dict(stock=stock, guard=camo(1), woodend=camo(3, .55, .5, 1.0, 0), pad=pad, inlet=inlet, channel=inlet, railslot=inlet, accrail=black(382), stud=gray(383, .8), endplate=endplate, plate=plate, rod=rod, thread=rod, collar=collar, wheel=wheel, wheelface=wheelface,
    receiver=receiver, raceway=gray(335, .45, .5), portedge=gray(336, 1.5, .34, then=E(337, .6)), lug=gray(338, 1.05, then=E(339)), tang=gray(362, .70, .52, .35), safety=black(363, 1.3, then=E(364)), magbox=gray(365, .8), follower=follower, floor=gray(366, .95, then=[E(367), dusty(.4, seed=368)]), guardplate=gray(369, .80, then=E(370)), hinge=gray(384, .9), catch=gray(385, 1.1), tguard=gray(386, .82, .40, then=[E(387, .95), rubbed(at(0, .485, -.23), (.06, .08, .03), much=.5, seed=388)]), base=black(389, 1.1, .50, then=[E(390, .85)]),
    barrel=barrel, crown=crown, fsight=black(401, 1.1, then=E(402, .9)), blade=black(403, .8), tube=tube, turret=turret, drum=drum, lockring=lockring, belly=L('dark', light=.5), eyerubber=rubberring, glassfront=glass((.030, .012, .085), (.120, .050, .240), 411), glassback=glass((.008, .040, .032), (.030, .120, .090), 412), ring=black(413, .95, .46, then=[E(414, .85)]), ringfoot=gray(415, 1.32, .42, then=[E(416, .95)]), nut=gray(417, 1.35, .36, then=E(418)), screw=screw,
    boltbody=boltbody, bolthead=bright(356, .8), boltface=gray(357, 1.2), shroud=hand_iron, striker=bright(358, .8), handle=hand_iron, knob=hand_iron, case=brass, tip=L('copper', seed=392, polish=.85, dirt=.4), trigger=bright(393, .95, along=UP, then=E(394)))
