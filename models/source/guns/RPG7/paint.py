"""paint.py: what every part of the RPG7 is made of, after the owner's picture of it: dark steel blue tube and bell, light yellow wood for the heat shield, darker wood on both grips,
a pale steel saddle, a gray-green grenade with a bright nose. Colours linear, heights in studs."""
import math, numpy as np, surface as su, marks as mk, shape as sh, ak, gun
from onehand import coat, over
from gun import AX, RT, RF, MUZ, PEG, FLANGE, BANDS, TAIL, UP, DOWN, FRONT, BACK, LEFT, RIGHT, polar, out
nz, S, mix, V, f32 = su.nz, su.S, su.mix, su.V, np.float32; A = lambda q: np.asarray(q, f32)
def rgb(r, g, b): return tuple(float(((q / 255 + .055) / 1.055) ** 2.4) for q in (r, g, b))
ang = lambda p: np.degrees(np.arctan2(p[:, 2] - AX, p[:, 0])); rad = lambda p: np.hypot(p[:, 0], p[:, 2] - AX)

# ── blue steel ───────────────────────────────────────────────────────────────
BLUE, BARE = rgb(30, 54, 71), (.33, .325, .31)
def chips(seed, much=1.0, size=1.0, to=BARE, where=None, rim_=None):
    """The blue knocked off: few and larger places at edges and corners, ragged, with a dull rim; the steel in them is gray, not white."""
    def f(m, g, k):
        p = g.P[k]; e = g.edge[k] * S(g.ao2[k], .35, .75); q = .52 * nz(p, 26 / size, 4, seed, gain=.62) + .42 * nz(p, 6.5 / size, 3, seed + 1) + 1.55 * e + .85 * g.halo[k] * S(g.ao2[k], .4, .8) - 1.16 + .40 * (much - 1)
        if where is not None: q = q + where(p)
        rim, bare = S(q, -.10, .01), S(q, .015, .07); m.c = mix(m.c, A(BLUE) * 1.9 + .035 if rim_ is None else A(rim_), .62 * rim); m.c = mix(m.c, A(to) * (1 + .22 * nz(p, 30, 3, seed + 2))[:, None], .92 * bare); m.m = np.maximum(m.m, .80 * bare); m.r = mix(m.r, .40, .8 * bare); m.h -= (.0006 * bare).astype(f32)
    return f
def soots(much, lo, hi, seed=5, axis=1):
    def f(m, g, k): p = g.P[k]; su.soot(m, p, S(p[:, axis], lo, hi) * much * (.72 + .5 * nz(p, 9, 4, seed)), (.017, .0155, .0145))
    return f
def runs(seed, much=.35, tone=(.070, .130, .170)):
    """Along the tube: long soft streaks where sleeves, slings and rags went, and blotches the blue has thinned to."""
    def f(m, g, k): p = g.P[k]; a = ang(p) / 57.3; w = S(nz(V(p[:, 1] * 1.6, np.cos(a) * 9, np.sin(a) * 9), 1, 4, seed, gain=.6), .05, .85); b = S(nz(p, (4.5, 3, 4.5), 4, seed + 1, gain=.6), .10, .75); m.c = mix(m.c, tone, much * w); m.c = mix(m.c, A(BLUE) * A((1.62, 1.50, 1.42)), .60 * b); d_ = S(-nz(p, (5, 3.4, 5), 4, seed + 2, gain=.6), .12, .80); m.c = mix(m.c, m.c * A((.62, .60, .62)), .55 * d_); m.r = (m.r - .05 * w + .05 * b).astype(f32)
    return f
def bead(y, half=.012, up=.0045, seed=3, r=(0, 9)):
    """A welded seam round the tube: a low bead with its ripples, a burnt edge on both sides."""
    def f(m, g, k): p = g.P[k]; d = np.abs(p[:, 1] - y - .0018 * nz(p, 12, 2, seed)); q = np.clip(1 - (d / half) ** 2, 0, 1) * (rad(p) > r[0]) * (rad(p) < r[1]); w = .5 + .5 * np.cos(ang(p) * 1.15 + 9 * d / half); m.h += (up * np.sqrt(q) + .0008 * w * (q > 0)).astype(f32); ring = np.clip(1 - np.abs(d - half) / (half * .5), 0, 1); m.c *= (1 - .45 * ring - .16 * (1 - w) * (q > 0))[:, None]; m.c = mix(m.c, (.10, .12, .13), .35 * S(q, .5, 1))
    return f
def grooves(ys, half=.0032, deep=.0040, dark=.72):
    def f(m, g, k): y = g.P[k][:, 1]; q = np.max([np.clip(1.5 - np.abs(y - a) / half, 0, 1) for a in ys], 0); m.h -= (deep * q).astype(f32); m.c *= (1 - dark * q)[:, None]
    return f
def cut(cv, where, deep=.0022, pale=(.40, .42, .42), much=.55):
    q = mk.on(cv, where)
    def f(m, g, k): a = q(g, k); su.engrave(m, g, k, a, deep, .10); su.fill(m, g, k, a, A(pale) * much, .45)
    return f
def blue(seed, *then, c=BLUE, rough=.50, metal=.20, wear=1.0, much=1.0, streak=.20, where=None, **kw):
    f0 = coat(c, metal, rough, seed, (.30, .30, .29), wear, 1.0, 16, .95, pale=1.45, blotch=.25, **kw); return over(f0, runs(seed + 60, streak), chips(seed + 70, much, where=where), *then)
WORDS = mk.Canvas(-.34, .34, -.09, .09); mk.text(WORDS, 'No 4117', (0, .020), .060, middle=True, w=.0055, unsteady=.6); mk.text(WORDS, '40 - 82', (0, -.058), .044, middle=True, w=.0044, unsteady=.6, seed=4)
SMALL = mk.Canvas(-.12, .12, -.04, .04); mk.text(SMALL, '4117', (0, 0), .044, middle=True, w=.0044, unsteady=.6)
def scrapes(seed, n, colour, much, long=(.05, .30), wide=None, along=(0, 1, 0)):
    """Real scratches: thin, of all lengths, most of them along the thing."""
    def f(m, g, k):
        p, nn = g.P[k], g.N[k]; rng = np.random.default_rng(seed); q = su.scatter(rng, p, nn, int(round(n * min(su.area(g, k), 6))), long, wide or (.0030, .0062), (.0002, .0007), along, .22, .02); su.scratch_steel(m, p, nn, q, colour, much)
    return f
ridge = lambda y, w, a: (lambda p: a * np.exp(-((p[:, 1] - y) / w) ** 2))
at_rim = lambda r0, r1, a: (lambda p: a * S(rad(p), r0, r1))
both = lambda *q: (lambda p: sum(f(p) for f in q))
worn_top = lambda p: .13 * np.exp(-((p[:, 1] - .10) / .35) ** 2) * S(p[:, 2], AX + .10, AX + .20)
tube = blue(3, rough=.58, metal=.06, wear=.9, much=1.24, where=both(ridge(1.174, .020, .52), ridge(1.10, .012, .30), ridge(1.33, .03, .30), worn_top), *(bead(1.100), cut(WORDS, mk.flat((-RT, .330, AX + .020), LEFT, depth=.05)), scrapes(121, 26, (.105, .135, .155), .75), scrapes(123, 9, (.30, .30, .29), .85, (.03, .12))), handled=[((0, .10, AX + RT), (.16, .24, .06), .34), ((-RT, 1.16, AX - .05), (.06, .07, .12), .7)])
flange = blue(5, where=both(at_rim(.303, .317, .62), at_rim(.27, .30, .10)), wear=1.15, much=1.10, streak=.1)
def trigger_slot(m, g, k):
    """The cut the trigger comes out of: dark, with a thin rubbed edge."""
    p, n = g.P[k], g.N[k]; d = np.hypot(p[:, 0], np.clip(np.abs(p[:, 1] - .330) - .034, 0, None)); q = (n[:, 2] < -.7) * (p[:, 2] < .325); m.c = mix(m.c, (.006, .006, .006), q * (1 - S(d, .0300, .0335))); m.c = mix(m.c, (.15, .16, .165), .6 * q * S(d, .0325, .0355) * (1 - S(d, .037, .042))); m.h -= (.004 * q * (1 - S(d, .029, .034))).astype(f32); m.r = mix(m.r, .85, q * (1 - S(d, .0300, .0335)))
housing = blue(7, trigger_slot, c=rgb(31, 51, 65), rough=.50, much=1.05, streak=.08, handled=[((0, .08, .33), (.12, .16, .05), .6), ((0, .60, .36), (.1, .08, .06), .8)])
front = blue(9, rough=.56, metal=.08, much=1.10, where=both(ridge(2.19, .03, .42), ridge(1.40, .02, .25)), *(cut(SMALL, mk.flat((-RF, 2.075, AX + .020), LEFT, depth=.04)), scrapes(125, 22, (.105, .135, .155), .75, (.04, .20)), scrapes(127, 10, (.30, .30, .29), .85, (.02, .09))), handled=[((0, 2.24, AX), (.3, .035, .3), .75), ((0, 1.36, AX), (.3, .05, .3), .5)], streak=.16)
crown = over(coat(rgb(54, 70, 82), .45, .44, 11, wear=1.2, dirt=.7, blotch=.3), soots(.45, MUZ - .010, MUZ + .004, 12))
band = blue(13, where=at_rim(.2035, .2080, .50), wear=1.2, much=1.12, streak=.06)
def temper(m, g, k):
    """Heat: the steel nearest the blast has gone straw and brown before it went black."""
    p = g.P[k]; w = S(-p[:, 1], 3.80, 4.08); q = w * (.55 + .5 * nz(p, (3, 5, 3), 3, 21)); m.c = mix(m.c, (.085, .066, .046), .62 * np.clip(q, 0, 1)); m.r += (.08 * w).astype(f32)
def licked(m, g, k):
    """Tongues of soot that came round the rim and lie along the bell."""
    p = g.P[k]; a = ang(p) / 57.3; t = nz(V(np.cos(a) * 5.5, np.sin(a) * 5.5, p[:, 1] * .5), 1, 4, 23, gain=.6); q = S(-p[:, 1] - 4.00 - .17 * t, 0, .13); su.soot(m, p, .55 * q, (.020, .0175, .0155))
bell = blue(15, temper, licked, grooves((-3.1, -3.18, -3.26, -3.46, -3.54, -3.62), .0022, .0010, .16), bead(-3.023, .011, .0030, 17), much=1.08, streak=.12, blotch=.5) if 0 else over(coat(BLUE, .20, .50, 15, (.30, .30, .29), 1.0, 1.0, 16, .55, pale=1.45, blotch=.40), runs(75, .12), temper, licked, chips(85, 1.05, where=both(lambda p: S(-p[:, 1], 3.86, 3.915) * (1 - S(-p[:, 1], 4.00, 4.05)) * (-.95 + .95 * nz(p, 2.4, 3, 87)) + S(-p[:, 1], 4.065, 4.09) * (.18 + .55 * nz(p, 3.2, 3, 88)), ridge(-3.368, .016, .42), ridge(-3.718, .016, .36), ridge(-3.025, .012, .3))), grooves((-3.10, -3.18, -3.26, -3.47, -3.55, -3.63), .0022, .0010, .16), bead(-3.367, .010, .0020, 18))
_bell = bell
def bell(g, k):
    """The flare is one long bend and no edge: nothing rubs a bright ring there. What is left of the wear sits in patches on the rim."""
    p = g.P[k]; e, h = g.edge[k].copy(), g.halo[k].copy(); y = -p[:, 1]; q = 1 - S(y, 3.745, 3.775) * (1 - .62 * S(y, 4.02, 4.07)) * (1 - .30 * S(y, 3.93, 3.95) * S(nz(p, 2.6, 3, 89), .0, .5)); g.edge[k], g.halo[k] = e * q, h * q; m = _bell(g, k); g.edge[k], g.halo[k] = e, h; return m
def bellin(g, k):
    """Burnt: ash gray and rust brown at its mouth, streaks drawn inward by every shot, black in the throat."""
    p = g.P[k]; a = ang(p) / 57.3; m = su.Mat(len(p), (.030, .026, .022), .15, .74); st = nz(V(np.cos(a) * 10, np.sin(a) * 10, p[:, 1] * 1.2), 1, 4, 31, gain=.6); cl = nz(p, 7, 4, 32); mouth = S(-p[:, 1], 3.72, 4.09)
    m.c *= (1 + .30 * cl + .34 * st)[:, None]; m.c = mix(m.c, (.105, .092, .078), mouth * S(st + .5 * cl, -.25, .75) * .62); m.c = mix(m.c, (.090, .046, .024), .50 * mouth * S(nz(p, 12, 4, 33), .05, .8)); m.c *= (1 - .80 * S(p[:, 1], -3.78, -3.35))[:, None]; m.h += (.0006 * cl).astype(f32)
    lip = S(-p[:, 1], 4.086, 4.100); m.c = mix(m.c, (.20, .185, .165), .75 * lip * S(nz(p, 9, 4, 34), -.7, .7)); m.m = np.maximum(m.m, .4 * lip); return m

# ── wood ─────────────────────────────────────────────────────────────────────
PALE = [(0.0, (.150, .060, .018)), (.24, (.330, .165, .062)), (.50, (.540, .312, .140)), (.76, (.660, .405, .200)), (1.05, (.760, .500, .280))]
BROWN = [(0.0, (.040, .015, .006)), (.24, (.110, .048, .021)), (.50, (.215, .104, .050)), (.76, (.300, .155, .078)), (1.05, (.400, .220, .115))]
SCREWS = [polar(y, .2215, d) for y in (-.560, -1.500) for d in (28, 152)]
def board(seed, along, tones, pith, pitch=.021, light=1.0, bold=1.0, gloss=.44, burnt=None, burn=(.40, .30, .24), raw=(.66, .44, .24), dents=10, wear=1.0, knot=None, sway=.030):
    """A turned piece out of one board: the year's rings lie round a pith that is outside it, so they run along it as fine lines and open into long flames where they are cut flat. Oiled, handled, knocked, never varnished."""
    def f(g, k):
        p, n = g.P[k], g.N[k]; m = su.Mat(len(p)); a, x, h = su.frame_of(p, along); w = nz(V(a * .75, x * 2.0, h * 2.0), 1, 3, seed); w2 = nz(V(a * 2.6, x * 7, h * 7), 1, 3, seed + 1); X, H = x - pith[0] + sway * w, h - pith[1] + sway * .8 * nz(V(a * .9, x * 2, h * 2), 1, 3, seed + 2); q = np.hypot(X, H) + .0035 * w2
        if knot is not None: d = np.linalg.norm((p - A(knot[0])) / A((1, 2.2, 1)), axis=1) / knot[1]; q = q + .55 * knot[1] * np.exp(-d * 1.1)
        q = q / pitch + .10 * nz(V(a * 12, x * 60, h * 60), 1, 2, seed + 3); fr, id_ = su.frac(q), np.floor(q); each = .5 + .5 * np.sin(id_ * 12.99 + seed) * np.cos(id_ * 2.3 + seed); late = S(fr, .30, .88) ** 1.6 * (1 - S(fr, .90, 1.0))
        fibre = nz(V(a * 6, x * 190, h * 190), 1, 2, seed + 6); band_ = nz(V(a * .5, q * .23, 0 * q), 1, 3, seed + 4); cloud = nz(V(a * 2.0, x * 5, h * 5), 1, 4, seed + 5); pore = S(nz(V(a * 13, x * 200, h * 200), 1, 2, seed + 7), .36, .64)
        t = .60 - bold * late * (.17 + .22 * each) + .13 * band_ + .09 * cloud + .055 * fibre; m.c = su.ramp(t, [(u, tuple(A(c) * light)) for u, c in tones]); m.c *= (1 - .26 * pore)[:, None]; m.h -= (.00022 * pore + .00030 * late).astype(f32); m.r = (gloss + .05 * cloud + .09 * pore).astype(f32)
        if knot is not None: e = 1 - S(d, .55, 1.0); m.c = mix(m.c, m.c * A((.42, .30, .22)), .85 * e); m.h -= (.0009 * np.clip(1 - np.abs(d - .85) / .15, 0, 1)).astype(f32)
        oil = S(nz(V(a * 1.4, x * 6, h * 6), 1, 5, seed + 9, gain=.62) + .8 * np.clip(.86 - g.ao[k], 0, 1), .22, .95); m.c = mix(m.c, m.c * A((.58, .47, .38)), .50 * oil); m.r = mix(m.r, gloss - .08, .5 * oil); hd = su.hand(g, k); m.c = mix(m.c, m.c * A((.70, .60, .52)), .55 * hd); m.r = mix(m.r, gloss - .10, .6 * hd)
        su.wood_wear(m, g, p, n, seed + 5, [], int(round(dents * min(su.area(g, k), 3))), raw); e = S(g.edge[k] + .30 * nz(p, 30, 3, seed + 46), .36, .85) * wear; m.c = mix(m.c, A(raw) * 1.05, .55 * e); m.r = mix(m.r, .62, e)
        su.line_wear(m, g, k, seed + 60, 9, (.20, .125, .070), .45, (.03, .16), along)
        if burnt is not None: b = burnt(p); b = np.clip(b * (1 + .55 * cloud) + .15 * b * fibre, 0, 1); m.c = mix(m.c, m.c * A(burn), b)
        m.c *= (1 - .62 * np.clip((1 - S(g.ao[k], .35, .84)) * (.8 + .4 * nz(p, 26, 3, seed + 44)), 0, 1))[:, None]; m.r = np.clip(m.r, .26, 1); return m
    return f
def scorch(p): return .50 * (1 - S(-p[:, 1], -FLANGE + .015, -FLANGE + .10)) + .62 * S(-p[:, 1], 2.62, 2.90) + .40 * np.exp(-((p[:, 1] - BANDS[0]) / .075) ** 2) + .16 * (1 - S(p[:, 2], AX - .22, AX - .10))
_up = board(41, (0, 1, .012), PALE, (.12, AX * 0 - .62), .0215, burnt=scorch, knot=((-.150, -1.120, AX + .160), .030)); _low = board(47, (0, 1, -.010), PALE, (-.30, 1.80), .0190, light=.96, burnt=scorch)
def wood(g, k):
    """Two halves out of two boards: the figure does not run on across the seam."""
    p = g.P[k]; a, b = _up(g, k), _low(g, k); u = p[:, 2] > AX; m = a
    for q in ('c', 'm', 'r', 'h'): x, y = getattr(a, q), getattr(b, q); setattr(m, q, np.where(u[:, None] if x.ndim > 1 else u, x, y).astype(f32))
    d = np.abs(p[:, 2] - AX); m.c *= (1 - .68 * (1 - S(d, .003, .013)))[:, None]
    for c in SCREWS: d = np.linalg.norm(p - A(c), axis=1); ring = S(d, .018, .021) * (1 - S(d, .026, .030)); m.c *= (1 - .55 * ring)[:, None]; m.h -= (.0022 * (1 - S(d, .025, .029))).astype(f32); m.c = mix(m.c, m.c * A((.62, .52, .44)), .5 * (1 - S(d, .028, .060)))
    t = np.exp(-((p[:, 1] + .95) / .42) ** 2) * S(p[:, 2], AX + .06, AX + .20) * (.6 + .5 * nz(p, 9, 4, 48)); m.c = mix(m.c, m.c * A((.74, .64, .55)), .50 * np.clip(t, 0, 1)); m.r = mix(m.r, .32, .5 * np.clip(t, 0, 1))          # where it lies on a shoulder and a cheek
    return m
def low(z0, z1): return lambda p: .55 * (1 - S(p[:, 2], z0, z0 + .05)) + .60 * S(p[:, 2], z1 - .05, z1)
peg = board(51, (.03, .02, 1), BROWN, (.34, .20), .0165, light=1.10, sway=.016, burnt=low(-.202, .318), gloss=.38, raw=(.42, .25, .135), burn=(.38, .30, .25)); plate = board(57, (0, .12, 1), BROWN, (.25, .42), .0165, light=1.06, sway=.016, burnt=low(-.03, .335), gloss=.38, raw=(.42, .25, .135), burn=(.38, .30, .25))
def woodend(g, k): m = su.end_grain(g, k, 24); m.c = m.c * A((.85, .72, .55)); return m

# ── the grenade ──────────────────────────────────────────────────────────────
GREEN = rgb(148, 182, 134)
MARK = mk.Canvas(-.34, .34, -.10, .10); mk.text(MARK, '7 - 82', (0, .024), .070, hand='stamp', middle=True, w=.0100, unsteady=.3); mk.text(MARK, '4 - 117', (0, -.066), .046, hand='stamp', middle=True, w=.0066, unsteady=.3, seed=6)
def green(seed, wear=.85, dirt=.75, *then):
    f0 = lambda g, k: su.sheet(g, k, seed, GREEN, wear + .55, dirt, 1.35, 18, primer=(.105, .125, .085))
    def dull(m, g, k):
        """Old field paint: dry, clouded, handled grayer in the middle, dust in the seams."""
        p = g.P[k]; a = ang(p) / 57.3; c = nz(p, 4.5, 4, seed + 31, gain=.58); dr = S(nz(p, (7.5, 5.5, 7.5), 5, seed + 32, gain=.64), .16, .70); m.c = mix(m.c, m.c * A((.80, .80, .74)), .80 * S(c, -.10, .75)); m.c = mix(m.c, m.c * A((.60, .57, .46)), .55 * dr); m.r = np.maximum(m.r, .54); y = p[:, 1]
        seams = np.max([np.exp(-np.abs(y - q) / w) for q, w in ((2.324, .030), (2.785, .022), (2.975, .016), (3.004, .022), (3.462, .030), (3.500, .012), (3.520, .012))], 0) * (.50 + .75 * S(nz(p, 9, 4, seed + 35), -.5, .8)); m.c = mix(m.c, (.050, .050, .030), .62 * np.clip(seams, 0, 1)); m.r += (.10 * seams).astype(f32)
        for q in range(6): c = polar(2.866, .1925, 30 + 60 * q); d = np.linalg.norm(p - A(c), axis=1); m.c = mix(m.c, (.040, .040, .026), .70 * (1 - S(d, .029, .050))); m.c = mix(m.c, m.c * A((.70, .66, .54)), .45 * (1 - S(p[:, 2], AX - .20, AX - .02)))
    def knocks(p): y = p[:, 1]; w = 0 * y; w += .55 * np.exp(-((y - 2.262) / .010) ** 2) + .50 * np.exp(-((y - 2.308) / .010) ** 2) + .52 * np.exp(-((y - 2.978) / .012) ** 2) + .48 * np.exp(-((y - 3.002) / .010) ** 2) + .26 * np.exp(-((y - 2.92) / .05) ** 2) + .16 * np.exp(-((y - 3.30) / .16) ** 2) + .30 * np.exp(-((y - 3.478) / .012) ** 2) + .42 * np.exp(-((y - 3.570) / .020) ** 2); return w
    return over(f0, dull, scrapes(seed + 90, 24, (.115, .135, .085), .70, (.03, .20)), scrapes(seed + 91, 12, (.42, .50, .36), .5, (.04, .16), None, (1, .3, 0)), scrapes(seed + 92, 12, (.26, .255, .235), .85, (.02, .10), None, (.3, 1, .2)), chips(seed + 80, 1.16, .85, (.25, .24, .215), knocks, (.085, .100, .062)), *then)
def stencil(m, g, k):
    for x, d in ((-.173, LEFT), (.173, RIGHT)): su.paint_on(m, g, k, mk.on(MARK, mk.flat((x, 2.560, AX + .005), d, depth=.06))(g, k), (.022, .026, .020), .30, 61, .0003, .60)
def mouths(m, g, k):
    """The six mouths are open: what lies in them is the dark."""
    p = g.P[k]
    for q in range(6): c = polar(2.866, .1925, 30 + 60 * q); w = 1 - S(np.linalg.norm(p - A(c), axis=1), .0235, .0260); m.c = mix(m.c, (.006, .006, .005), w); m.r = mix(m.r, .9, w); m.m *= 1 - w
motor = green(33, .80, .75, stencil, grooves((2.785,), .0045, .0040, .55)); shellring = green(35, 1.05, .8); skirt = green(37, .85, .85, mouths); cone = green(39, .80, .7, grooves((3.462,), .0026, .0020, .45)); cap = green(43, 1.0, .7, grooves((3.500, 3.520), .0024, .0016, .35))
seam = over(green(41, .6, 1.0), lambda m, g, k: m.c.__imul__(np.where((rad(g.P[k]) < .2115)[:, None], .30, 1).astype(f32)))
def nose(g, k): m = su.bright(g, k, 45, 1.12, .8, .75, 26, stain=.35); m.r = np.maximum(m.r, .33); m.m *= .86; return m

# ── small steel ──────────────────────────────────────────────────────────────
def pale(seed, c=(.44, .425, .395), rough=.44, metal=.55, dirt=.85, **kw): return coat(c, metal, rough, seed, (.62, .60, .57), 1.0, .6, 20, dirt, pale=1.12, blotch=.45, brushed=.5, **kw)
steel = lambda seed, c=(.27, .265, .25), rough=.42, metal=.7, dirt=.8: coat(c, metal, rough, seed, (.52, .505, .48), 1.0, .5, 14, dirt, pale=1.2, blotch=.3)
saddle = over(pale(71, (.41, .395, .365), dirt=1.45, rough=.52, metal=.45), scrapes(171, 12, (.20, .195, .18), .55, (.03, .12))); ferrule = pale(73, (.30, .29, .27))
LEG = mk.Canvas(-.10, .10, -.20, .20)
for t, z in (('2', .972), ('3', 1.030), ('4', 1.168), ('5', 1.226)): mk.text(LEG, t, (.0660, z - 1.10), .036, middle=True, w=.0040, unsteady=.3); LEG.stroke([(-.078, z - 1.10), (-.054, z - 1.10)], .0036, None, 1, True)
leaf = over(coat(rgb(44, 52, 58), .45, .55, 81, wear=1.1, scratches=8, dirt=.4, blotch=.2), lambda m, g, k: (lambda q: su.fill(m, g, k, q, (.50, .485, .43), .08))(mk.on(LEG, mk.flat((0, gun.REAR - .011, 1.10), BACK, depth=.012))(g, k)))
def slider(g, k):
    """Dark round its notch, so that the painted tip of the front post stands out in it; a pale tick on both sides leads the eye there."""
    m = steel(83, (.060, .062, .062), .58, .4, .4)(g, k); p, n = g.P[k], g.N[k]; b = S(-n[:, 1], .6, .9) * S(p[:, 2], gun.AIM - .022, gun.AIM - .019) * S(np.abs(p[:, 0]), .046, .050) * (1 - S(np.abs(p[:, 0]), .084, .088)); m.c = mix(m.c, (.60, .58, .50), .85 * b); m.m *= 1 - b; m.r = mix(m.r, .6, b); return m
def knob(g, k): m = steel(85, (.22, .22, .21))(g, k); p = g.P[k]; a = np.degrees(np.arctan2(p[:, 2] - 1.098, p[:, 1] - gun.REAR)); m.h -= (.0010 * (np.cos(np.radians(a) * 14) > 0)).astype(f32); return m
# The tip is orange: pale paint is lost before a bright wall, dark paint before a dark one.
def post(g, k): m = steel(87, (.10, .11, .12), .5, .6)(g, k); t = S(g.P[k][:, 2], 1.080, 1.086); m.c = mix(m.c, (.88, .25, .035), .94 * t); m.m *= 1 - t; m.r = mix(m.r, .6, t); return m
sbase = blue(89, c=rgb(36, 50, 60), much=1.05, streak=.05); stem = over(coat(rgb(92, 98, 86), .35, .50, 91, wear=.8, dirt=.8, blotch=.4), soots(.25, 2.0, 1.4, 92))
dark = lambda c, r_=.7, m_=.2: (lambda g, k: su.Mat(len(k), c, m_, r_))
def bore(g, k):
    p = g.P[k]; d = np.clip((MUZ - p[:, 1]) / 1.0, 0, 1); m = su.Mat(len(p), (.105, .100, .092), .45, .50); a = ang(p) / 57.3; m.c *= (1 + .25 * nz(V(np.cos(a) * 12, np.sin(a) * 12, p[:, 1] * 1.5), 1, 3, 95))[:, None]; m.c *= ((1 - d) ** 2.4 * .9 + .035)[:, None]; m.r = mix(m.r, .85, d); return m
hammer = steel(97, (.115, .118, .120), .44); trigger = steel(99, (.30, .295, .28), .36); bow = blue(17, c=rgb(32, 48, 60), much=1.15, handled=[((0, .33, .12), (.08, .2, .03), .8)])
LOOKS = dict(tube=tube, flange=flange, housing=housing, bow=bow, dove=blue(19, much=1.1, c=rgb(34, 50, 62), streak=.05), under=dark(rgb(40, 46, 50)), front=front, crown=crown, band=band, bell=bell, bellin=bellin, wood=wood, woodend=woodend, peg=peg, plate=plate, spine=blue(21, c=rgb(30, 46, 57), much=1.0, streak=.05),
    shellring=shellring, motor=motor, skirt=skirt, seam=seam, cone=cone, cap=cap, nose=nose, jet=over(coat(tuple(q * .62 for q in GREEN), .1, .58, 47, wear=.35, dirt=.9)), jetin=dark((.010, .009, .008), .85, 0), screw=steel(101, (.34, .33, .31), .38), slot=dark((.012, .011, .010)), bolt=steel(103, (.22, .22, .215), .42), pin=steel(105, (.25, .245, .235), .38), rivet=steel(105, (.25, .245, .235), .38),
    safety=steel(107, (.30, .295, .28), .36), saddle=saddle, ferrule=ferrule, lug=steel(109, (.20, .20, .195)), loop=steel(111, (.36, .35, .33), .36), leaf=leaf, slider=slider, knob=knob, sbase=sbase, spring=steel(113, (.16, .165, .17), .40), arm=blue(23, c=rgb(40, 50, 58), much=.95, streak=.05), post=post, stem=stem, wheel=steel(115, (.20, .20, .185), .45), fin=steel(117, (.24, .24, .225), .42), hammer=hammer, trigger=trigger, bore=bore)

FLAT = {}
_b, _w, _d, _s, _g = (.013, .034, .055, .3, .45), (.52, .30, .15, 0, .5), (.21, .105, .052, 0, .5), (.45, .44, .42, .6, .4), (.30, .47, .23, 0, .55)
for n in 'flange tube housing bow dove front crown band bell sbase leaf spine arm under spring'.split(): FLAT[n] = _b
for n in 'wood woodend'.split(): FLAT[n] = _w
for n in 'peg plate'.split(): FLAT[n] = _d
for n in 'saddle ferrule nose screw bolt slider knob post trigger hammer safety pin rivet loop lug'.split(): FLAT[n] = _s
for n in 'shellring motor skirt cone cap seam jet'.split(): FLAT[n] = _g
FLAT['stem'] = FLAT['wheel'] = FLAT['fin'] = (.10, .11, .10, .5, .5); FLAT['bellin'] = (.012, .011, .010, .2, .7); FLAT['jetin'] = FLAT['bore'] = FLAT['slot'] = (.01, .01, .01, 0, .8)
CAMS = {'hero': ((5.6, 8.6, 3.0), (0, .35, .42), 58), 'right': ((17, -.1, .8), (0, -.1, .50), 70), 'left': ((-17, -.1, .8), (0, -.1, .50), 68), 'back34': ((-5.0, -8.8, 3.2), (0, -1.0, .50), 54), 'bell': ((-2.1, -7.1, 1.9), (0, -3.6, .62), 56),
        'close': ((-2.35, -1.75, 2.10), (0, .30, .74), 54), 'mid': ((-2.6, -1.4, 2.2), (0, .35, .60), 54), 'rock': ((-2.3, 1.1, 1.75), (0, 2.85, .64), 62), 'nose': ((2.4, 5.2, 1.6), (0, 2.75, .62), 62), 'grips': ((2.4, .9, -.35), (0, .55, .30), 50), 'rear': ((-1.2, -2.0, 1.7), (0, .2, .70), 60), 'open': ((1.4, 4.0, 1.25), (0, 2.15, .66), 78), 'stem': ((-2.6, 1.5, 1.6), (0, 2.5, .62), 58), 'wood': ((-3.0, -3.4, 1.9), (0, -1.7, .62), 56), 'under': ((-3, -1.2, -2.2), (0, .3, .4), 50)}
HANDS, ALONE = [((0, 0, .1), .2), ((0, PEG, .08), .20)], ('Rocket', 'Hammer', 'Trigger')
