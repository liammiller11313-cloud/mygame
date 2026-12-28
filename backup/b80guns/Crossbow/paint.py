"""paint.py: what every part of the Crossbow is made of, and what some winters in the woods have done to it. Colors linear, heights in studs."""
import math, numpy as np, surface as su, marks as mk, gun
from surface import S, V, nz, mix, f32
L = su.look; A = lambda q: np.asarray(q, f32); UP, DOWN, BACK, FRONT, RIGHT, LEFT = gun.UP, gun.DOWN, gun.BACK, gun.FRONT, gun.RIGHT, gun.LEFT
def kind(f, name, colour=None): f.kind, f.colour = name, colour; return f
def over(f0, *then):
    def f(g, k): m = f0(g, k); [q(m, g, k) for q in then]; return m
    return kind(f, getattr(f0, 'kind', None), getattr(f0, 'colour', None))

# ── laid over things ─────────────────────────────────────────────────────────
def edgy(lo=.14, hi=.46, to=(.36, .355, .345), rough=.30, much=1.0, seed=61):
    """Edges that hands, straps and door frames have rubbed bright."""
    def f(m, g, k): p = g.P[k]; v = nz(p, 17, 4, seed); e = S(g.edge[k] * (1 + .55 * v), lo, hi) * S(g.ao2[k], .38, .72) * (.50 + .50 * S(nz(p, 5, 3, seed + 1), -.5, .4)) * much; m.c = mix(m.c, to, e); m.r = mix(m.r, rough, .8 * e); m.m = mix(m.m, 1, e * (1.0 if min(to) > .2 else 0))
    return f
def rubbed(at, r, to, much=.6, rough=.34, seed=7):
    def f(m, g, k): p = g.P[k]; d = np.linalg.norm((p - A(at)) / A(r), axis=1); w = np.clip(1.25 - d + .55 * nz(p, 24, 4, seed), 0, 1) * much; m.c = mix(m.c, to, w * .8); m.r = mix(m.r, rough, w); m.m = np.maximum(m.m, w * (min(to) > .1))
    return f
def dusty(much=.5, tint=(.125, .105, .075), seed=31):
    """Dry mud and dust on what looks up and in corners."""
    def f(m, g, k): p, n = g.P[k], g.N[k]; w = np.clip((.80 - g.ao2[k]) * 1.1 + .20 * np.clip(n[:, 2], 0, 1) + .30 * nz(p, 11, 4, seed) - .08, 0, 1) * much; m.c = mix(m.c, tint, .5 * w); m.r = mix(m.r, .85, .7 * w); m.m *= 1 - .5 * w
    return f
def slots(items, face, deep=.0060, dark=.55):
    """Long pockets milled into a flank: ((a, b), (a, b), half as wide) in the two axes left over."""
    n0 = A(face); i0 = int(np.argmax(np.abs(n0))); ax = [i for i in range(3) if i != i0]
    def f(m, g, k):
        p = g.P[k][:, ax]; on = np.abs(g.N[k][:, i0]) > .7; w = np.zeros(len(p), f32); e = w.copy()
        for a, b, r in items: a, b = A(a), A(b); d = b - a; t = np.clip(((p - a) @ d) / (d @ d), 0, 1); q = np.linalg.norm(p - a - t[:, None] * d, axis=1); w = np.maximum(w, on * (1 - S(q, r - .006, r))); e = np.maximum(e, on * np.clip(1 - np.abs(q - r - .003) / .005, 0, 1))
        m.h -= deep * w; m.c *= (1 - dark * w)[:, None]; m.r = mix(m.r, .62, .6 * w); m.c = mix(m.c, (.13, .13, .135), .55 * e * (.6 + .5 * nz(p @ A(((1, 0, 0), (0, 1, 0))), 14, 3, 9)))
    return f
def lines(axis, at, half=.0030, deep=.0025, dark=.7):
    def f(m, g, k): p = g.P[k]; w = 1 - S(np.min([np.abs(p[:, axis] - q) for q in at], 0), half * .6, half * 1.4); m.h -= deep * w; m.c *= (1 - dark * w)[:, None]; m.r = mix(m.r, .7, .5 * w)
    return f
def sockets(m, g, k):
    """The hex or the slot in every head gun.py has set."""
    p, n = g.P[k], g.N[k]
    for i, (c, l, r) in enumerate(gun.HEADS):
        l = A(l); l = l / np.linalg.norm(l); d = p - A(c); h = d @ l; on = (n @ l > .5) & (np.abs(h) < .03); q = d - h[:, None] * l; on = on & (np.linalg.norm(q, axis=1) < r * 1.1)
        if not on.any(): continue
        a = A((0, 1, 0)) if abs(l[1]) < .9 else A((1, 0, 0)); u = a - l * (a @ l); u /= np.linalg.norm(u); v = np.cross(l, u); t = i * 1.9; x, y = q @ u * math.cos(t) + q @ v * math.sin(t), q @ v * math.cos(t) - q @ u * math.sin(t); e = np.hypot(x, y)
        w = (1 - S(np.abs(y), r * .14, r * .26)) * (e < r * .84) if r in (.024,) else 1 - S(e * np.cos((np.arctan2(y, x) + np.pi / 6) % (np.pi / 3) - np.pi / 6), r * .42, r * .54); w = np.where(on, w, 0).astype(f32); m.h -= .005 * w; m.c = mix(m.c, (.006, .006, .006), .94 * w); m.r = mix(m.r, .8, w); m.m = m.m * (1 - .7 * w)
def words(t, at, look, size, up=UP, filled=(.42, .41, .37), deep=.0020, worn=.45, long=.6, hand='stamp'): c = mk.Canvas(-long, long, -.12, .12); mk.text(c, t, (0, 0), size, hand, middle=True, w=size * .125, unsteady=.3); return mk.cut(c, mk.flat(at, look, up), deep, .12, filled, worn)

# ── the wood ─────────────────────────────────────────────────────────────────
WOOD = [(0.0, (.052, .0200, .0085)), (.25, (.112, .0450, .0180)), (.50, (.190, .0820, .0330)), (.76, (.285, .1370, .0580)), (1.05, (.390, .2080, .0960))]
ALONG = (0, .985, .17)
def wood(seed, tint=(1, 1, 1), story=(), dents=46):
    """Plain walnut, oiled by hand: pale and dark years in long waves, dark where hands lie, dull and pale where rain has been."""
    d = A(ALONG); d = d / np.linalg.norm(d)
    def f(g, k):
        m, a, x, h = su._wood(g, k, seed, tuple(d), WOOD, 1.0, 1.0, dents, list(story) or None, .5, (.470, .290, .150), .75, .8, .42); p = g.P[k]; hh = h + .026 * np.sin(a * 3.1 + 1.6 * nz(p, 1.5, 2, seed + 30)) + .014 * np.sin(a * 9.5 + 2.2 * nz(p, 2.4, 2, seed + 35)); w = V(a * .55, x * 13 + .25 * nz(V(a * 2.2, x * 3, h * 3), 1, 2, seed + 31), hh * 25)
        s = nz(w, 1, 3, seed + 32); fine = nz(V(a * 2.4, x * 70, hh * 95), 1, 2, seed + 33); dark = S(s + .34 * fine, .0, .75); m.c = mix(m.c * A(tint), m.c * [.40, .34, .30], .62 * dark); m.c *= (1 + .11 * fine)[:, None]; pale = S(-s + .2 * fine, .10, .60); m.c = mix(m.c, m.c * [1.26, 1.34, 1.40], .45 * pale); m.h -= (.00040 * dark + .00016 * fine).astype(f32)
        dry = S(nz(p, (3.2, 1.8, 3.2), 4, seed + 40) + .35 * g.N[k][:, 2], .28, .95); m.c = mix(m.c, m.c * .72 + A((.085, .072, .055)), .42 * dry); m.r = np.clip(m.r + .10 + .16 * dry + .05 * dark, .40, 1).astype(f32); q = S(g.edge[k] * (1 + .7 * nz(p, 21, 4, seed + 41)) + .2 * g.halo[k], .30, .75); m.c = mix(m.c, (.330, .205, .110), .55 * q); su.grime(m, g, k, p, .55, (.022, .013, .008)); return m
    return kind(f, 'walnut', (.15, .065, .027))
PANEL = [(-.080, .140), (.120, .195), (.205, .090), (.165, -.060), (.140, -.200), (-.060, -.215), (-.085, -.060)]; FORE = [(1.440, .345), (1.980, .345), (2.060, .300), (1.960, .245), (1.560, .222), (1.420, .262)]
grid_ = mk.Canvas(-.30, 2.20, -.30, .42)
for P_, c_ in ((PANEL, (.04, .0)), (FORE, (1.72, .285))):
    one = mk.Canvas(-.30, 2.20, -.30, .42)
    for s_ in (1, -1): d_ = np.array([math.cos(math.radians(8 + s_ * 30)), math.sin(math.radians(8 + s_ * 30))]); n_ = np.array([-d_[1], d_[0]]); [one.stroke([np.array(c_) + n_ * i * .0230 - d_ * .6, np.array(c_) + n_ * i * .0230 + d_ * .6], .0056, .0056) for i in range(-19, 20)]
    one.keep_inside(P_, .006); mk.bordered(one, P_, .0050, .0040); grid_.a = np.maximum(grid_.a, one.a) if hasattr(grid_, 'a') else None
def checkered(m, g, k):
    """Cut into the grip and the fore-end; its points worn flat and dark by years of gloves."""
    q = g.P[k]; c = grid_.at(q[:, 1], q[:, 2]) * S(np.abs(g.N[k][:, 0]), .40, .65); m.h -= .0026 * c; m.c *= (1 - .58 * c)[:, None]; m.r = mix(m.r, .72, c)
def crack(m, g, k):
    """The fore-end split along its grain once: glued, screwed, and wrapped with tape."""
    p = g.P[k]; y = p[:, 1]; z = .345 + .018 * nz(V(y * 6, 0, 0), 1, 3, 77) + .05 * (y - 1.25); w = (1 - S(np.abs(p[:, 2] - z), .0014, .0046)) * S(y, .93, 1.02) * (1 - S(y, 1.46, 1.60)) * (np.abs(g.N[k][:, 0]) > .5); m.h -= .0040 * w; m.c = mix(m.c, (.010, .006, .004), .92 * w); near = (1 - S(np.abs(p[:, 2] - z), .006, .030)) * S(y, .98, 1.1) * (1 - S(y, 1.40, 1.54)) * (np.abs(g.N[k][:, 0]) > .5); m.c = mix(m.c, m.c * .62, .6 * near)
LEFTBUTT = lambda a, b, h: gun.A3(-float(gun.wide(np.array([a]), np.array([b]))[0]) - h, a, b)
STORY = mk.cuts(LEFTBUTT, (-1.200, .215), 14, .085, .0052, .0046, seed=5)
pine = mk.Canvas(-.2, .2, -.2, .2); mk.drawing(pine, 'pine', (0, 0), .200, w=.0085); on_right = mk.flat((.118, -.960, .270), RIGHT, depth=.06)
def under(m, g, k):
    """Dirt from below, and dark in the shade under the rail."""
    n = g.N[k]; m.c = mix(m.c, m.c * .62, .5 * S(-n[:, 2], .3, .95))
stock = over(wood(11, (.70, .64, .60), STORY), checkered, crack, mk.cut(pine, on_right, .0034, .10, (.020, .010, .006), .1), under)

# ── metal ────────────────────────────────────────────────────────────────────
def steel(seed, c, rough=.42, wear=1.0, metal=.85, scratches=24, to=(.33, .33, .325), rusty=.18, then=(), dirt=.7, along=FRONT):
    """Dark steel, each part in its own shade: clouds in it, thin where hands go, bright at the edges."""
    then = [then] if callable(then) else list(then)
    def f(g, k):
        p = g.P[k]; a, x, h = su.frame_of(p, along); cl, fi_ = nz(p, 5, 4, seed), nz(p, 34, 3, seed + 2); line = nz(V(a * 3, x * 90, h * 90), 1, 2, seed + 9); m = su.Mat(len(p), c, metal, rough); m.c *= (1 + .24 * cl + .07 * fi_ + .04 * line)[:, None]; m.c = mix(m.c, m.c * [1.22, .97, .86], .35 * S(nz(p, (6, 2.6, 6), 3, seed + 1), .1, 1.0)); f1, _, id_ = su.cells(p, 210, seed + 3); m.c *= (1 + .10 * (id_ - .5))[:, None]; m.h += .00009 * (id_ - .5); m.r += (.03 * cl + .04 * fi_).astype(f32)
        t = S(nz(p, 9, 4, seed + 6) + .9 * g.halo[k] + .8 * su.hand(g, k), .45, 1.4) * wear; m.c = mix(m.c, A(to) * .55, .45 * t); su.line_wear(m, g, k, seed + 7, scratches, A(to) * .9, .42, (.02, .11), along); edgy(.18, .56, to, .30, .92 * wear, seed + 8)(m, g, k); su.rust(m, p, rusty, seed + 4); su.grime(m, g, k, p, dirt); [q(m, g, k) for q in then]; return m
    return kind(f, 'phosphate', tuple(c))
def anod(seed, c=(.022, .023, .026), rough=.44, wear=1.0, then=(), dirt=.55, scratches=20, bare=(.42, .42, .43)): return steel(seed, c, rough, wear, .45, scratches, bare, .0, then, dirt)
def strung(m, g, k):
    """The rail's two lands, where the string has slid ten thousand times: wax, and the black gone from them."""
    p, n = g.P[k], g.N[k]; on = S(n[:, 2], .6, .9) * S(p[:, 2], gun.RAIL - .012, gun.RAIL - .006); a = on * (1 - S(p[:, 1], 2.42, 2.62)) * S(p[:, 1], .9, 1.0); li = nz(V(p[:, 1] * 2.2, p[:, 0] * 160, 0), 1, 3, 21); w = np.clip(a * (.58 + .55 * li), 0, .9); m.c = mix(m.c, (.40, .40, .405), w); m.m = np.maximum(m.m, w); m.r = mix(m.r, .27, w); q = on * S(p[:, 1], 2.5, 2.9); m.c = mix(m.c, (.12, .12, .125), .35 * q * (.5 + li))
M_ = .0802
rail = anod(101, rough=.40, scratches=44, then=[strung, slots([((1.20, .625), (1.62, .625), .024), ((1.80, .625), (2.22, .625), .024), ((2.40, .625), (2.82, .625), .024)], RIGHT), words('NORTH 4', (-M_, 1.066, .628), LEFT, .034), words('NO. 0417', (M_, 1.070, .628), RIGHT, .032)])
spine = anod(105, (.030, .031, .033), .48, then=dusty(.35))
W_ = .1085
lock = steel(111, (.060, .064, .074), .36, 1.45, .95, 60, then=[edgy(.08, .34, (.40, .40, .395), .28, .9, 113), rubbed((0, .69, .69), (.2, .11, .055), (.30, .30, .295), .55, seed=114), words('S', (W_, .612, .782), RIGHT, .040, filled=(.62, .61, .57), worn=.25), words('F', (W_, .770, .748), RIGHT, .040, filled=(.62, .040, .020), worn=.25), words('S', (-W_, .612, .782), LEFT, .040, filled=(.62, .61, .57), worn=.25), words('F', (-W_, .770, .748), LEFT, .040, filled=(.62, .040, .020), worn=.25), words('DRAW 175 LB', (W_, .628, .640), RIGHT, .030), words('LOT 27-118', (-W_, .628, .640), LEFT, .030), words('FINGERS', (0, .300, .668), BACK, .029, filled=(.60, .47, .12), worn=.35), words('DOWN', (0, .300, .614), BACK, .029, filled=(.60, .47, .12), worn=.35)])
bright = lambda seed, c=(.36, .355, .34), **kw: steel(seed, c, **{**dict(rough=.30, metal=1.0, to=(.58, .575, .56), rusty=.25, dirt=.7), **kw})
RISER = (.050, .054, .044)
riser = steel(121, RISER, .52, 1.0, .40, 34, (.40, .40, .39), .0, dusty(.4, seed=122)); pocket = steel(123, tuple(q * 1.12 for q in RISER), .50, 1.1, .40, 34, (.42, .42, .41), .0, [dusty(.25, seed=124)])
stirrup = steel(131, (.030, .031, .032), .50, 1.25, .35, 40, (.30, .295, .285), .45, dusty(.6, seed=132))
screw = bright(141, (.16, .16, .16), rusty=.5, then=sockets, scratches=0); bolthead = bright(143, (.20, .20, .20), rusty=.3, then=sockets, scratches=0)
def wheelpaint(m, g, k):
    """Turned: fine rings round the middle, a dark line inside the rim."""
    p = g.P[k]; C = [np.r_[gun.wheel(s) * [q, 1]] for s in ('drawn', 'shot') for q in (1, -1)]; r = np.min([np.hypot(p[:, 0] - c[0], p[:, 1] - c[1]) for c in C], 0); flat = np.abs(g.N[k][:, 2]) > .8; w = nz(V(r * 210, 0, 0), 1, 2, 33) * flat; m.c *= (1 + .10 * w)[:, None]; q = flat * (1 - S(np.abs(r - .166), .002, .005)); m.h -= .0016 * q; m.c *= (1 - .6 * q)[:, None]
wheel = bright(151, (.30, .30, .305), rusty=.0, to=(.62, .62, .62), rough=.32, scratches=36, then=wheelpaint); wheel2 = anod(153, (.026, .027, .030), .42)

# ── limbs: thin boards of maple and walnut between two skins of black glass ──────────────────────────────────────────
WAYS = {s: np.stack(gun.way(s, np.linspace(.1, 1.56, 500)), 1).astype(f32) for s in ('drawn', 'shot')}
def along_limb(p):
    """How far out on its limb a point lies, how far to the front of its middle, and which way is front: worked out from both states, as they share their place in the picture."""
    x = np.abs(p[:, 0]); y = p[:, 1]; best = np.full(len(p), 9., f32); s_, t_, nx, ny = (np.zeros(len(p), f32) for _ in range(4)); ss = np.linspace(.1, 1.56, 500).astype(f32)
    for W in WAYS.values():
        for i in range(0, len(p), 20000):
            q = slice(i, i + 20000); d = (x[q, None] - W[None, :, 0]) ** 2 + (y[q, None] - W[None, :, 1]) ** 2; j = d.argmin(1); a = W[j, 2]; t = (x[q] - W[j, 0]) * np.sin(a) + (y[q] - W[j, 1]) * np.cos(a); e = np.sqrt(d[np.arange(len(j)), j]); b = e < best[q]; idx = np.arange(len(p))[q][b]; best[idx] = e[b]; s_[idx] = ss[j[b]]; t_[idx] = t[b]; nx[idx] = np.sin(a[b]); ny[idx] = np.cos(a[b])
    return s_, t_, nx, ny
GLASS, MAPLE, HEART = (.020, .021, .019), (.420, .250, .115), (.090, .036, .015)
LEAF = ((.062, .066, .034), (.115, .095, .055), (.030, .036, .020), (.150, .135, .095))
def limb(g, k):
    p, n = g.P[k], g.N[k]; s, t, nx, ny = along_limb(p); face = np.sign(p[:, 0]) * n[:, 0] * nx + n[:, 1] * ny; th = np.interp(s, [.2, 1.16, 1.33, 1.45], [.0430, .0300, .0285, .040]); u = t / th; z = p[:, 2] - gun.LZ; m = su.Mat(len(p), GLASS, 0.0, .34); skin = S(np.abs(face), .55, .75)
    # its edges: every board to be seen, with a dark line of glue between them
    q = np.abs(u); fib = nz(V(s * 5, t * 420, z * 60), 1, 2, 201); w = np.where(q < .30, 1.0, np.where(q < .72, 0.0, 2.0)); c = np.where((q < .22)[:, None], A(HEART), np.where((q < .70)[:, None], A(MAPLE), A(GLASS))); c = c * (1 + .16 * fib + .10 * nz(p, 7, 3, 202))[:, None]; gl = np.maximum(1 - S(np.abs(q - .22), .02, .07), 1 - S(np.abs(q - .70), .02, .07)); c = c * (1 - .55 * gl)[:, None]; c = mix(c, (.060, .042, .024), .40 * S(nz(p, 9, 4, 203), .0, .8)); m.c = c.astype(f32); m.r = (.46 + .06 * fib).astype(f32); m.h -= (.0005 * gl * (1 - skin)).astype(f32)
    # its faces: a printed skin of leaves and twigs, gone at the edges
    f = np.tile(A(GLASS), (len(p), 1)); w_ = V(s, z * 1.0, np.sign(face) * 3 + np.sign(p[:, 0]))
    for i, (col, lo) in enumerate(zip(LEAF, (-.05, .16, .10, .34))): a = S(nz(V(w_[:, 0] * (5 + i) + z * 6 * (-1) ** i, w_[:, 1] * (9 + 2 * i), w_[:, 2] + i), 1, 4, 211 + 7 * i, gain=.55), lo, lo + .10); f = mix(f, col, .92 * a)
    tw = 1 - S(np.abs(nz(V(s * 4.2 + z * 9, z * 5 - s * 2, w_[:, 2]), 1, 2, 231)), .012, .045); f = mix(f, (.018, .016, .010), .8 * tw); f = f * (1 + .10 * nz(p, 60, 2, 232))[:, None]; m.c = mix(m.c, f, skin); m.r = mix(m.r, .40, skin)
    su.line_wear(m, g, k, 233, 34, (.150, .140, .115), .45, (.02, .12)); e = S(g.edge[k] * (1 + .7 * nz(p, 24, 4, 234)) + .15 * g.halo[k], .28, .62) * skin; m.c = mix(m.c, (.016, .016, .015), .85 * e); b = S(nz(p, 34, 4, 235) + 1.2 * g.edge[k], 1.30, 1.45); m.c = mix(m.c, (.40, .27, .14), .7 * b)
    su.grime(m, g, k, p, .55); return m
kind(limb, 'laminated', (.30, .17, .075))
def limbend(g, k): m = limb(g, k); m.c *= .5; return m
kind(limbend, 'laminated', (.15, .08, .04))

# ── string, bolts ────────────────────────────────────────────────────────────
def twisted(g, k):
    """Two strands of waxed yarn twisted round each other, one pale, one nearly black; loose hairs, wax with dirt in it."""
    p = g.P[k]; u, v = g.M[k, 0], g.M[k, 1]; t = v / .052 + u / .107; f = su.frac(t); two = f < .5; r = np.abs(su.frac(t * 2) - .5) * 2; fine = nz(V((v + u * .8) * 170, (u - v * .3) * 40, 0), 1, 2, 301); m = su.Mat(len(p), (.215, .165, .085), 0., .66); m.c = np.where(two[:, None], A((.260, .205, .115)), A((.030, .026, .022))); m.c *= (1 - .62 * S(r, .55, .98) + .16 * fine)[:, None]; m.h += (.0046 * (1 - r ** 2)).astype(f32); m.c = mix(m.c, (.035, .028, .019), .35 * S(nz(p, 8, 3, 302), .0, .8)); return m
kind(twisted, 'cord', (.16, .125, .07))
def wound(g, k):
    """Thread wound tight round the string, turn beside turn, shiny where it runs over the rail and in the claw."""
    p = g.P[k]; v = g.M[k, 1]; r = np.abs(su.frac(v / .0135) - .5) * 2; m = su.Mat(len(p), (.150, .016, .012), 0., .50); m.c *= (1.15 - .62 * S(r, .45, 1.0) + .14 * nz(p, 60, 2, 303))[:, None]; m.h += (.0022 * (1 - r ** 2)).astype(f32); a = S(nz(p, 14, 3, 304), .1, .7); m.c = mix(m.c, (.045, .010, .009), .55 * a); m.r = mix(m.r, .36, .5 * a); return m
kind(wound, 'cord', (.15, .016, .012))
def cable(g, k): m = su.Mat(len(k), (.040, .040, .042), .5, .42); v = g.M[k, 1] + g.M[k, 0]; r = np.abs(su.frac(v / .013) - .5) * 2; m.c *= (1.3 - .6 * r)[:, None]; m.h += (.0016 * (1 - r)).astype(f32); return m
kind(cable, 'bright', (.05, .05, .052))
ORANGE = (.760, .115, .006)
def vane(g, k):
    """Soft plastic, orange, one sees from afar where it has gone: scuffed, paler at its thin edge, a dark root of glue."""
    p, n = g.P[k], g.N[k]; m = su.Mat(len(p), ORANGE, 0., .46); m.c *= (1 + .10 * nz(p, 9, 3, 311) + .07 * nz(V(p[:, 0] * 90, p[:, 1] * 9, p[:, 2] * 90), 1, 2, 312))[:, None]; e = S(g.edge[k] + .4 * g.halo[k], .15, .7); m.c = mix(m.c, (.88, .22, .035), .45 * e); su.line_wear(m, g, k, 313, 30, (.30, .050, .010), .5, (.02, .09)); d = np.clip((.80 - g.ao2[k]) * 1.5 + .2 * nz(p, 18, 3, 314), 0, 1); m.c = mix(m.c, (.120, .030, .010), .65 * d); return m
kind(vane, 'sheet', ORANGE)
def carbon(g, k):
    """A shaft of black carbon: a fine slanting weave, dull, a long pale scratch here and there."""
    p = g.P[k]; u, v = g.M[k, 0], g.M[k, 1]; w = np.sin((v + u) * 230) * np.sin((v - u) * 230); m = su.Mat(len(p), (.021, .021, .022), .1, .40); m.c *= (1 + .30 * w + .12 * nz(p, 12, 3, 321))[:, None]; m.r += (.05 * w).astype(f32); su.line_wear(m, g, k, 322, 16, (.10, .10, .10), .5, (.03, .25)); su.grime(m, g, k, p, .3); return m
kind(carbon, 'polymer', (.022, .022, .023))
def wrap(g, k):
    """The white sleeve the vanes are glued on, with rings of its owner's color: one thick, two thin."""
    p = g.P[k]; v = g.M[k, 1]; v = v - v.min(); m = su.Mat(len(p), (.50, .49, .44), 0., .48); m.c *= (1 + .07 * nz(p, 30, 3, 331))[:, None]; h = float(v.max())
    for a, b in ((.900, .945), (.960, .972), (.982, .992)): m.c = mix(m.c, (.60, .080, .010), S(v / h, a, a + .008) * (1 - S(v / h, b - .008, b)))
    m.c = mix(m.c, (.10, .085, .060), .45 * S(nz(p, 16, 4, 332) + .7 * (.8 - g.ao2[k]), .1, .8)); return m
kind(wrap, 'sheet', (.50, .49, .44))
def broadhead(g, k):
    """Ground steel: dull and gray, a bright line where it has been honed by hand."""
    p = g.P[k]; m = steel(341, (.27, .27, .275), .34, .8, 1.0, 14, (.70, .70, .69), .15)(g, k); e = S(g.edge[k], .25, .55); m.c = mix(m.c, (.72, .72, .71), .8 * e); m.r = mix(m.r, .20, .7 * e); return m
kind(broadhead, 'stainless', (.38, .38, .385))
def faded(g, k):
    """The orange tape hunters tie to trees: thin plastic, bleached by the sun, creased."""
    p = g.P[k]; f = nz(V(p[:, 0] * 30, p[:, 1] * 30, p[:, 2] * 9), 1, 3, 351, gain=.45); m = su.Mat(len(p), (.80, .185, .035), 0., .42); m.c = mix(m.c, (.86, .36, .150), .6 * S(f, -.1, .7)); m.h += (.0030 * f).astype(f32); m.c *= (1 - .45 * S(-f, .15, .7))[:, None]; m.c = mix(m.c, (.14, .070, .030), .45 * S(nz(p, 13, 4, 352), .1, .7)); return m
kind(faded, 'sheet', (.80, .19, .035))

# ── plastic and rubber ───────────────────────────────────────────────────────
note = mk.Canvas(-.34, .34, -.30, .30); [mk.text(note, t, at, h, 'brush', middle=True, w=h * .13, seed=q) for t, at, h, q in (('BRING', (0, .110), .098, 3), ('THEM', (-.01, -.020), .098, 4), ('BACK', (.01, -.142), .098, 5))]
QZ = gun.QZ
hood2 = over(L('polymer', seed=401, colour=(.036, .040, .030), wear=1.1, scratches=40, dirt=.8), mk.painted(note, mk.flat((.890, gun.QY, QZ + .098), UP, FRONT, depth=.03), (.62, .60, .53), .42), dusty(.35, seed=402))
rubber = lambda seed, **kw: L('rubber', seed=seed, **kw)
def ribbed(m, g, k):
    q = g.P[k]; c = (1 - S(su.near(q[:, 2] - .24, .0360), .0045, .0090)) * S(-g.N[k][:, 1], .45, .75) * (1 - S(np.abs(q[:, 2] - .245), .27, .29)); m.h -= .0045 * c; m.c *= (1 - .55 * c)[:, None]
def sleeved(m, g, k): lines(0, [q * .044 for q in range(-6, 7)], .0040, .0040, .5)(m, g, k); dusty(.8, (.150, .120, .080), 412)(m, g, k)
def knurl(axis, c, n, deep=.0035):
    ax = [i for i in range(3) if i != axis]
    def f(m, g, k): p = g.P[k]; a = np.arctan2(p[:, ax[1]] - c[ax[1]], p[:, ax[0]] - c[ax[0]]); on = (np.abs(g.N[k][:, axis]) < .5) & (np.hypot(p[:, ax[0]] - c[ax[0]], p[:, ax[1]] - c[ax[1]]) > .026); w = (1 - S(np.abs(su.frac(a / (2 * np.pi) * n) - .5) * 2, .20, .55)) * on; m.h -= deep * w; m.c *= (1 - .6 * w)[:, None]
    return f
def glow(c):
    def f(g, k): p = g.P[k]; m = su.Mat(len(p), c, 0., .22); m.c = mix(m.c, A(c) * .5 + .45, .45 * S(-g.N[k][:, 1], .5, .95)); return m
    return kind(f, 'sheet', c)
black = L('polymer', seed=421, colour=(.024, .025, .025), scratches=30)
LOOKS = dict(stock=stock, thumbhole=over(wood(11, (.70, .64, .60)), under), padseat=L('dark'), spacer=L('white', over='polymer', worn=.25), pad=over(rubber(431, colour=(.024, .022, .021)), ribbed), tape=L('tape', seed=441, colour=(.026, .026, .025), rub_=.75), gripcap=rubber(451), stud=steel(453, (.05, .052, .056)), screw=screw, rail=rail, spine=spine, lock=lock, lockin=L('dark', light=1.6), claw=bright(461, rusty=.1), leaf=bright(463, (.20, .20, .205), rough=.28, rusty=.35), safety=bright(465, (.13, .13, .13), to=(.45, .445, .43)), dovetail=steel(467, (.040, .042, .046)), guard=steel(469, (.042, .045, .050), .38, 1.1),
    riser=riser, pocket=pocket, ribbon=faded, bolthead=bolthead, stirrup=stirrup, sleeve=over(rubber(411), sleeved), hood=anod(471), hoodin=L('dark'), leg=anod(473), pinrod=anod(475), fibergreen=glow((.050, .780, .090)), fiberyellow=glow((.900, .620, .030)), fiberred=glow((.850, .045, .022)),
    limb=limb, limbend=limbend, fork=limb, axle=bright(481, rusty=.2), wheel=wheel, wheel2=wheel2, wheelhole=bright(483, (.16, .16, .165)), cord=twisted, serving=wound, cable=cable, slide=black,
    nock=over(vane, lambda m, g, k: m.c.__imul__(.92)), shaftwrap=wrap, shaft=carbon, vane=vane, vanedark=over(vane, lambda m, g, k: m.c.__setitem__(slice(None), mix(A((.62, .60, .54)) * m.c[:, :1] / .78, (.1, .08, .06), .12))), insert=bright(491, (.30, .30, .31), rusty=.0), ferrule=steel(493, (.050, .052, .058), .34), point=broadhead, blade=broadhead, hood2=hood2, gripper=rubber(495), qbar=black, qarm=over(black, dusty(.3, seed=497)), knob=over(black, knurl(1, (0, gun.QY, QZ + .118), 22)),
    ring=anod(501, wear=1.2), ringin=L('dark'), foot=anod(503, wear=1.15, then=words('N4', (-.0702, gun.REAR - .005, .845), LEFT, .034)), post=anod(505), drum=over(steel(507, (.050, .052, .058)), knurl(0, (0, gun.REAR - .005, .846), 24, .0030)), trigger=bright(509, (.30, .295, .285), then=rubbed((0, .497, .07), (.05, .05, .07), (.50, .495, .48), .6)))
LOOKS['vanedark'].colour = (.6, .58, .52)
HANDS = [((0, .02, .0), .24), ((0, 1.62, .28), .34), ((0, -.75, .62), .22)]
