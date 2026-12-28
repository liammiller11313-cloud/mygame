"""paint.py: what every part of the FourthOfJuly is made of, and what a few summers have done to it."""
import math, numpy as np, surface as su, marks as mk
import gun as g_
from surface import S, V, nz, mix, f32
L = su.look; LEFT, RIGHT, BACK, FRONT, UP, DOWN = (-1, 0, 0), (1, 0, 0), (0, -1, 0), (0, 1, 0), (0, 0, 1), (0, 0, -1); U = g_.U
RED, WHITE, BLUE, KRAFT, LEATHER = (.520, .030, .018), (.700, .675, .590), (.050, .130, .440), (.420, .270, .140), (.170, .075, .030)
def kind(f, name, colour=None): f.kind, f.colour = name, colour; return f
def over(f0, *then):
    def f(g, k): m = f0(g, k); [q(m, g, k) for q in then]; return m
    return kind(f, getattr(f0, 'kind', None), getattr(f0, 'colour', None))
def around(p): return np.arctan2(p[:, 2] - g_.Z, p[:, 0])                              # 0 = right, a quarter turn = up
def line(cv, where): return lambda g, k: mk.on(cv, where)(g, k)

# ── the steel ────────────────────────────────────────────────────────────────
def pipe(seed=3, light=1.0, dirt=.8, dents=26, stain=.6):
    """Bare sheet that was rolled by hand: gray with a little blue in it, turning lines round it, cloudy, knocked, brown where rain stood."""
    def f(g, k):
        p, n = g.P[k], g.N[k]; m = su.Mat(len(p), np.asarray((.510, .518, .525)) * light, .94, .37); a = around(p); cl, big = nz(p, 6.5, 4, seed), nz(p, 2.1, 3, seed + 1); turn = nz(V(p[:, 1] * 120, a * .8, 0), 1, 2, seed + 2) * .6 + nz(V(p[:, 1] * 34, a * .5, 3), 1, 2, seed + 3) * .5
        m.c *= (1 + .10 * cl + .10 * big + .07 * turn)[:, None]; m.r += (.05 * cl + .045 * turn).astype(f32); m.h += .00016 * turn
        flow = nz(V(p[:, 0] * 9, p[:, 1] * 9, p[:, 2] * 1.6), 1, 4, seed + 4)                                # rain runs down its sides
        m.c = mix(m.c, (.300, .255, .200), stain * .45 * S(flow, .05, .95)); m.c = mix(m.c, (.640, .655, .675), .40 * S(-cl + .4 * big, .10, .90)); m.c = mix(m.c, (.310, .330, .365), .32 * S(nz(p, 3.6, 3, seed + 5), .15, .85))
        rng = np.random.default_rng(seed + 6); D = su.knock(rng, p, n, dents, (.016, .062), (1.0, 2.2), (.0016, .0062)); d, rim = su.dents(p, n, D); m.h -= d; m.c *= (1 - .22 * S(d, .0010, .0060) + .14 * S(rim, .2, 1) * (d < .0010))[:, None]
        su.line_wear(m, g, k, seed + 7, 26, (.66, .65, .63), .55, (.03, .22)); su.line_wear(m, g, k, seed + 8, 16, (.10, .095, .09), .40, (.02, .12)); su.worn_edges(m, g, k, p, 'bright', 1.0); su.rust(m, p, .30 * stain, seed + 9); su.grime(m, g, k, p, dirt); return m
    return kind(f, 'bright')
def seam(m, g, k):
    """The long seam of the sheet, a little to the left of the top: folded over and hammered down, a brighter line beside a dark one, blue from the torch here and there."""
    p = g.P[k]; s = (around(p) - math.radians(139)) * g_.R + .0025 * nz(V(p[:, 1] * 7, 0, 0), 1, 2, 41); w = np.abs(s); m.h += .0022 * S(-np.abs(s - .013) + .015, 0, .004); m.h -= .0024 * (1 - S(w, .0012, .0040)); m.c *= (1 - .62 * (1 - S(w, .0014, .0045)))[:, None]; m.c = mix(m.c, (.60, .59, .57), .50 * np.exp(-((s - .024) / .0035) ** 2)); ham = nz(V(p[:, 1] * 26, s * 30, 0), 1, 2, 42); m.h += .0011 * ham * np.exp(-((s - .012) / .016) ** 2)
    m.c = mix(m.c, (.24, .19, .17), .30 * np.exp(-(s / .040) ** 2) * S(nz(V(p[:, 1] * 5, 0, 1), 1, 2, 43), -.3, .7))
HEAT = [(0.0, (.440, .435, .420)), (.16, (.520, .420, .235)), (.30, (.480, .290, .120)), (.40, (.300, .125, .130)), (.50, (.190, .110, .260)), (.62, (.130, .182, .385)), (.78, (.250, .340, .490)), (.92, (.330, .390, .450)), (1.05, (.300, .250, .190))]
def heat(m, g, k):
    """What the fire left at the mouth: straw, brown, plum, deep blue, pale blue, and gray with soot at the very lip."""
    p = g.P[k]; a = around(p); w = .16 * nz(V(np.cos(a) * 1.3, np.sin(a) * 1.3, p[:, 1] * 1.1), 1, 3, 51) + .045 * nz(p, 13, 3, 52); t = (p[:, 1] - U(4.35)) / (U(5.97) - U(4.35)) + w * .60; q = S(t, .02, .22) * (.92 - .20 * S(nz(p, 8, 4, 53), .2, 1.0)); m.c = mix(m.c, su.ramp(np.clip(t, 0, 1.05), HEAT) * (1 + .10 * nz(p, 22, 3, 54))[:, None], q); m.r = mix(m.r, .26, .5 * q)
    e = S(g.edge[k] * (1 + .5 * nz(p, 19, 3, 55)), .30, .75); m.c = mix(m.c, (.52, .50, .46), .60 * e); lick = S(p[:, 1] + .055 * nz(V(np.cos(a) * 5, np.sin(a) * 5, p[:, 1] * 1.4), 1, 3, 56), U(5.74), U(6.06)); su.soot(m, p, .62 * lick, (.030, .024, .020))
def sooty(m, g, k):
    """Inside: black with old smoke, brown and flaky toward the mouth, where the rockets have scoured it."""
    p = g.P[k]; d = g_.MOUTH - p[:, 1]; su.soot(m, p, .93 - .38 * np.exp(-d / .10) + .12 * nz(p, (12, 4, 12), 3, 61), (.017, .0135, .011)); f = S(nz(p, 24, 4, 62), .25, .9) * np.exp(-d / .5); m.c = mix(m.c, (.105, .075, .052), .55 * f); m.h += .0009 * f

# ── the painted band, and what is written on the steel ───────────────────────
STRIPES = [(U(4.43), U(4.17), RED), (U(4.17), U(3.77), BLUE), (U(3.77), U(3.37), WHITE), (U(3.37), U(3.03), RED), (U(3.03), U(2.74), BLUE), (U(2.74), U(2.66), WHITE)]
def stripes(m, g, k):
    """Six stripes by hand and with tape: thick, a brush went round them, chipped to the steel, thin where the tube was laid down and where a sleeve rubs."""
    p, n = g.P[k], g.N[k]; a = around(p); base, metal, rough = m.c.copy(), m.m.copy(), m.r.copy(); y = p[:, 1] + .0045 * nz(V(np.cos(a) * 2, np.sin(a) * 2, 0), 1, 3, 71) + .0014 * nz(p, 45, 2, 72); c = np.zeros((len(p), 3), f32); on = np.zeros(len(p), f32)
    for y1, y0, col in STRIPES: q = S(y, y0 - .0022, y0 + .0022) * (1 - S(y, y1 - .0022, y1 + .0022)); c += q[:, None] * np.asarray(col, f32); on = np.maximum(on, S(y, y0 - .003, y0) * (1 - S(y, y1, y1 + .003)))
    c /= np.maximum(sum(S(y, y0 - .0022, y0 + .0022) * (1 - S(y, y1 - .0022, y1 + .0022)) for y1, y0, _ in STRIPES), .05)[:, None]; brush = nz(V(a * 3, y * 130, 0), 1, 2, 73); fade = S(np.sin(a) + .3 * nz(p, 4, 3, 74), .1, 1.1)
    c *= (1 + .10 * brush + .06 * nz(p, 7, 3, 75))[:, None]; c = mix(c, c * .72 + .11, .30 * fade)                                       # the sun has been at its top
    low = np.exp(-((np.degrees(a) + 90) / 26) ** 2); q = nz(p, 30, 4, 76, gain=.62) * .62 + nz(p, 7.5, 3, 77) * .42 + .95 * g.halo[k] + 1.2 * g.edge[k] + .52 * low; bare = S(q, .66, .74); thin = S(q, .36, .74) * (1 - bare); chips = S(nz(p, 62, 3, 78) + .55 * nz(p, 9, 2, 79), .86, .92); bare = np.maximum(bare, chips)
    rng = np.random.default_rng(80); s, _ = su.strokes(p, n, su.scatter(rng, p, n, 46, (.03, .20), (.0013, .0028), (.0003, .0010))); bare = np.maximum(bare, S(s, .0002, .0006)); a_ = on * (1 - bare); m.c = mix(base, mix(c, c * [.80, .78, .76], .5 * thin), a_); m.m = metal * (1 - a_); m.r = mix(rough, .46 + .05 * brush, a_); m.h += .0016 * a_ + .00022 * brush * a_
    rim = on * bare; m.c = mix(m.c, (.27, .24, .20), .35 * rim); su.grime(m, g, k, p, .55)
sky = mk.Canvas(-.26, .26, -.10, .10); mk.text(sky, 'SKY', (-.032, -.044), .088, 'brush', w=.0115, seed=4); sky.stroke([(-.050, .000), (-.195, .004)], .0115, .0100, 1, True); sky.stroke([(-.195, .004), (-.138, .048)], .0110, .0075, 1, True); sky.stroke([(-.195, .004), (-.142, -.044)], .0110, .0075, 1, True)
lot = mk.Canvas(-.22, .22, -.09, .09); mk.text(lot, 'NORTH 4', (0, .034), .046, 'stamp', middle=True, w=.0058); mk.text(lot, 'LOT 1776', (0, -.034), .046, 'stamp', middle=True, w=.0058); mk.bordered(lot, [(-.185, -.075), (.185, -.075), (.185, .075), (-.185, .075)], .004, .0045)
end = mk.Canvas(-.27, .20, -.20, .22); mk.text(end, 'THIS END', (-.176, .128), .046, 'brush', w=.0058, seed=3); mk.text(end, 'TOWARD', (-.186, .055), .050, 'brush', w=.0062, seed=5); mk.text(end, 'YOU', (-.122, -.026), .056, 'brush', w=.0068, seed=6)
below = mk.Canvas(-.12, .12, -.08, .08); mk.drawing(below, 'star', (0, 0), .115, turn=-9, seed=7)
tally = mk.Canvas(-.20, .20, -.05, .05); mk.tally(tally, (-.13, -.028), 13, .056, 'brush', seed=8, w=.0046)
lay = lambda y, deg, r, turn=1: mk.flat(g_.on(y, deg, r), (math.cos(math.radians(deg)), 0, math.sin(math.radians(deg))), UP, depth=.05, facing=.35)
def paper(colour, seed, worn=.5, rough=.55, seams=None, wrap=(0, 1, 0), at=(0, 0, 0), pitch=.0, gloss=.0):
    """Cardboard with paint on it: soft fibers, scuffed to the brown at its edges, creased. pitch: the paper was wound on slantwise, its seam comes round again after so many studs."""
    def f(g, k):
        p, n = g.P[k], g.N[k]; c = np.asarray(colour, f32); m = su.Mat(len(p), c, 0.0, rough); fi, cl = nz(p, 70, 3, seed), nz(p, 7, 4, seed + 1); m.c *= (1 + .07 * fi + .11 * cl)[:, None]; m.r += (.05 * cl - gloss).astype(f32); m.h += .00020 * fi
        if pitch: q = p - np.asarray(at, f32); s, x, h = su.frame_of(q, wrap); u = np.arctan2(h, x) / (2 * np.pi); w = su.near(s + u * pitch, pitch); m.h -= .0016 * (1 - S(w, .0008, .0034)); m.c *= (1 - .38 * (1 - S(w, .0010, .0040)))[:, None]; e = np.exp(-((w - .006) / .003) ** 2) * S(nz(p, 26, 3, seed + 4), .0, .7); m.c = mix(m.c, np.asarray(KRAFT) * 1.25, .55 * worn * e)
        r = nz(p, 24, 4, seed + 2, gain=.6) * .6 + .9 * g.halo[k] + 1.3 * g.edge[k] * S(g.ao2[k], .4, .8); q = S(r, 1.05 - .55 * worn, 1.22 - .55 * worn); m.c = mix(m.c, np.asarray(KRAFT) * 1.15, .85 * q); m.r = mix(m.r, .85, q); m.c = mix(m.c, c * .6 + .20, .30 * worn * S(nz(p, 11, 4, seed + 3), .25, 1.0)); su.line_wear(m, g, k, seed + 5, 14, c * .4 + .30, .45); su.grime(m, g, k, p, .55); return m
    return kind(f, 'polymer', colour)

# ── the red rocket ───────────────────────────────────────────────────────────
stars = mk.Canvas(-.76, .76, -.10, .10); [mk.drawing(stars, 'star', (-.72 + .24 * i + .008 * math.sin(5 * i), .006 * math.cos(3 * i)), .125, turn=8 * math.sin(4 * i), seed=i) for i in range(7)]
BANDS = [(2.360, 2.475, WHITE), (2.120, 2.300, BLUE), (1.740, 1.790, WHITE)]
def printed(m, g, k):
    """A white band, a blue one with white stars, a thin white one, painted round the red cardboard."""
    p = g.P[k]; a = np.arctan2(p[:, 2] - g_.Z, p[:, 0]); y = p[:, 1] + .003 * nz(V(np.cos(a) * 2, np.sin(a) * 2, 0), 1, 3, 101)
    for y0, y1, c in BANDS: su.paint_on(m, g, k, S(y, y0 - .002, y0 + .002) * (1 - S(y, y1 - .002, y1 + .002)), c, .30, seed=int(y0 * 100), rough=.55)
    u = (a / (2 * np.pi) * 6 + .25) ; su.paint_on(m, g, k, stars_at(((u - np.floor(u)) - .5) * .2430, y - 2.210), WHITE, .28, seed=119, rough=.55)
one = mk.Canvas(-.12, .12, -.09, .09); mk.drawing(one, 'star', (0, 0), .125, seed=2)
def stars_at(u, v): return one.at(u, v)
def split(m, g, k):
    """The cardboard's long seam, glued over itself, on the rocket's upper left."""
    p = g.P[k]; s = (np.arctan2(p[:, 2] - g_.Z, p[:, 0]) - math.radians(118)) * .232 + .002 * nz(V(p[:, 1] * 6, 0, 0), 1, 2, 104); m.h += .0016 * S(-np.abs(s - .022) + .022, 0, .003); d = 1 - S(np.abs(s), .0010, .0036); m.c *= (1 - .55 * d)[:, None]; m.c = mix(m.c, np.asarray(KRAFT) * 1.2, .55 * np.exp(-((s - .005) / .0028) ** 2) * S(nz(p, 22, 3, 105), -.1, .6))
def coned(m, g, k):
    """The cone is rolled out of one piece: its edge runs up it in a line, brush marks go round, its point is dented and rubbed pale."""
    p = g.P[k]; a = np.arctan2(p[:, 2] - g_.Z, p[:, 0]); t = (p[:, 1] - g_.SEAT) / (g_.TIP - g_.SEAT); r = np.hypot(p[:, 0], p[:, 2] - g_.Z); s = (np.angle(np.exp(1j * (a - math.radians(150) - .5 * t)))) * r; d = 1 - S(np.abs(s), .0010, .0036); m.h -= .0014 * d; m.h += .0014 * S(-np.abs(s - .016) + .016, 0, .003); m.c *= (1 - .45 * d)[:, None]
    b = nz(V(a * 2.2, p[:, 1] * 85, 0), 1, 2, 107); m.c *= (1 + .09 * b)[:, None]; m.h += .00025 * b; m.c = mix(m.c, (.720, .115, .070), .40 * S(nz(p, 6, 4, 108) + .25 * b, .05, .95)); w = S(t + .04 * nz(p, 26, 3, 109), .90, 1.0); m.c = mix(m.c, (.600, .330, .215), .60 * w); m.r = mix(m.r, .7, w)
def burnt(g, k): m = su.rubber(g, k, seed=111, colour=(.050, .038, .030), dust=.5); return m
def clay(g, k):
    p = g.P[k]; m = su.Mat(len(p), (.400, .340, .270), 0.0, .88); m.c *= (1 + .16 * nz(p, 22, 4, 112))[:, None]; m.h += .0014 * nz(p, 30, 3, 113); r = np.hypot(p[:, 0], p[:, 2] - g_.Z); m.c = mix(m.c, (.16, .125, .095), .55 * np.exp(-((r - .10) / .035) ** 2)); su.grime(m, g, k, p, .5); return m
def layers(m, g, k):
    """Cut cardboard shows its layers."""
    p = g.P[k]; r = np.hypot(p[:, 0], p[:, 2] - g_.Z); on = S(-g.N[k][:, 1], .5, .8); m.c *= (1 - .25 * on * (1 - S(su.near(r, .0062), .0006, .0020)))[:, None]

# ── wood, leather, cord and the small things ─────────────────────────────────
PINE = [(0.0, (.250, .120, .045)), (.26, (.400, .220, .090)), (.52, (.540, .340, .155)), (.78, (.640, .440, .225)), (1.05, (.720, .540, .310))]
def pine(seed, along): return kind(lambda g, k: su._wood(g, k, seed, along, PINE, .3, 1.0, 20, None, .2, (.66, .48, .28), 1.4, .5, .5)[0], 'birch', (.52, .36, .18))
AX = tuple((g_.G1 - g_.G0) / np.linalg.norm(g_.G1 - g_.G0))
def orange(g, k):
    """A pine handle painted orange years ago: the grain shows through, the paint is gone where a palm was and at the end that was set down."""
    m = su._wood(g, k, 121, AX, PINE, .8, 1.0, 26, None, .3, (.60, .40, .22), 1.2, .8, .5)[0]; p = g.P[k]; a, x, h = su.frame_of(p, AX); fib = nz(V(a * 3, x * 60, h * 60), 1, 3, 122); q = nz(p, 15, 4, 123, gain=.6) * .62 + .30 * fib + 1.0 * g.halo[k] + .9 * g.edge[k] + .6 * S(a, a.max() - .05, a.max()); t = 1 - S(q, .42, .62); c = np.asarray((.640, .205, .022), f32) * (1 + .10 * fib + .08 * nz(p, 6, 3, 124))[:, None]; m.c = mix(m.c, c, .93 * t); m.r = mix(m.r, .42, t); m.h += .0007 * t; su.grime(m, g, k, p, .6); return m
def cheek(m, g, k):
    """Cut in diamonds between two smooth ends, with a border; the points worn flat and dark in the middle of the hand."""
    p = g.P[k]; y, z = p[:, 1], p[:, 2]; on = su.outline(y.astype(f32), z.astype(f32), [(.078, .128), (.064, .010), (.070, -.128), (-.080, -.128), (-.080, .010), (-.092, .128)]); on = on if on[np.argmin(np.hypot(y, z))] > 0 else -on; w = S(on, .004, .006) * S(np.abs(g.N[k][:, 0]), .75, .9); c = 1 - su.checker(y, z, .0215, 33, .82); m.h -= .0036 * c * w; m.c *= (1 - .62 * S(c, .15, .8) * w)[:, None]; m.r = mix(m.r, .62, .5 * w); b = np.exp(-(on / .0026) ** 2) * S(np.abs(g.N[k][:, 0]), .75, .9); m.h -= .0024 * b; m.c *= (1 - .60 * b)[:, None]
def leather(g, k):
    """An old belt cut in strips: red-brown, cracked across, pale and hairy at its cut edges, a row of stitches along each side."""
    p = g.P[k]; u, v = g.M[k, 0], g.M[k, 1]; m = su.Mat(len(p), (.205, .088, .034), 0.0, .52); cl, fine = nz(p, 9, 4, 131), nz(p, 90, 3, 132); m.c *= (1 + .20 * cl + .10 * fine)[:, None]; cr = S(-np.abs(nz(p, 34, 3, 133)) + .055, 0, .05); m.h -= .0008 * cr; m.c *= (1 - .42 * cr)[:, None]; m.h += .00035 * fine; m.r += (.08 * cl).astype(f32); hi = S(nz(p, 14, 3, 134) + g.halo[k], .30, 1.2); m.c = mix(m.c, (.330, .165, .070), .50 * hi); e = S(g.edge[k], .3, .8); m.c = mix(m.c, (.420, .260, .130), .55 * e); m.r = mix(m.r, .75, e); a = around(p); r = np.hypot(p[:, 0], p[:, 2] - g_.Z)
    for y0 in g_.STRAPS:                                                                                 # waxed thread along both edges, holes for the buckle on the left
        d = np.abs(p[:, 1] - y0); s = a * g_.C; t = np.exp(-((d - .0265) / .0021) ** 2) * S(np.abs(su.frac(s / .0230) - .5), .12, .20); m.c = mix(m.c, (.600, .500, .320), .85 * t); m.h += .0011 * t; hole = S(.0052 - np.hypot(d, su.near(s, .0400)), -.0010, .0010) * (np.abs(np.abs(np.degrees(a)) - 172) < 34) * (r < .40); m.c = mix(m.c, (.02, .012, .008), .9 * hole); m.h -= .002 * hole
    d = np.abs(p[:, 2] - g_.LOW + g_.LEAN * p[:, 0]); t = np.exp(-((d - .0225) / .0021) ** 2) * S(np.abs(su.frac((p[:, 0] - p[:, 1]) / .0230) - .5), .12, .20) * (p[:, 1] < .10) * (np.abs(g.N[k][:, 2]) < .5); m.c = mix(m.c, (.600, .500, .320), .85 * t); m.h += .0011 * t; su.grime(m, g, k, p, .7); return m
def cordlike(colour, seed, strand=.0115, twist=1.0, dark=.62):
    """Twisted yarn for thin things: slanting strands."""
    def f(g, k): p = g.P[k]; q = (g.M[k, 1] + g.M[k, 0] * twist) / strand; s = np.abs(su.frac(q) - .5) * 2; m = su.Mat(len(p), colour, 0.0, .86); m.c *= (dark + (1.18 - dark) * S(s, .05, .8) + .10 * nz(p, 50, 2, seed))[:, None]; m.h += .0013 * s; m.c = mix(m.c, np.asarray(colour) * 1.25 + .04, .25 * S(nz(p, 9, 3, seed + 1), .1, 1)); su.grime(m, g, k, p, .55); return m
    return kind(f, 'cord', colour)
def ball(colour, seed, star=None):
    """A painted paper ball, two halves glued together: glossy, a seam round it, scuffed."""
    base = paper(colour, seed, worn=.30, rough=.30)
    def f(g, k):
        m = base(g, k); u, v = g.M[k, 0], g.M[k, 1]; w = np.abs(v - (v.min() + v.max()) * .46); m.h -= .0014 * (1 - S(w, .0010, .0034)); m.c *= (1 - .32 * (1 - S(w, .0010, .0040)))[:, None]; return m
    return kind(f, 'polymer', colour)
def sparkly(g, k): p = g.P[k]; m = su.Mat(len(p), (.330, .325, .315), .25, .70); f = nz(p, 85, 3, 141); m.c *= (1 + .35 * f)[:, None]; m.h += .0014 * f; s = S(nz(p, 160, 2, 142), .55, .8); m.c = mix(m.c, (.72, .70, .66), .7 * s); return m
def cloth(colour, seed):
    def f(g, k): p = g.P[k]; u, v = g.M[k, 0], g.M[k, 1]; m = su.Mat(len(p), colour, 0.0, .55); t = nz(V(u * 210, v * 14, 0), 1, 2, seed); m.c *= (1 + .16 * t + .14 * nz(p, 13, 3, seed + 1))[:, None]; m.h += .0004 * t; e = S(g.edge[k], .4, .9); m.c = mix(m.c, np.asarray(colour) * 1.2 + .05, .5 * e); su.grime(m, g, k, p, .45); return m
    return kind(f, 'polymer', colour)
fuse = cordlike((.115, .300, .085), 151, .0085, 1.4, .5); green = cordlike((.085, .330, .075), 152, .0100, 1.4, .5)
steel, twine = pipe(5), cordlike((.500, .375, .200), 153, .0100, 1.3, .5)
kraft = paper(KRAFT, 161, .2, .85); axis = lambda i: (0, 1, 0) if i == 1 else (0, 0, 1)
def label(i):
    """On each spare a small picture somebody painted: a star on two of them, a bolt on the third."""
    c = mk.Canvas(-.05, .05, -.05, .05); mk.drawing(c, ('star', 'star', 'bolt')[i - 1], (0, 0), (.062, .070, .078)[i - 1], w=.004, seed=i)
    if i == 1: d = math.radians(g_.S1['deg']); n = (math.cos(d + .9), 0, math.sin(d + .9)); return mk.painted(c, mk.flat((g_.s1[0] + n[0] * .056, g_.S1['y'] + .235, g_.s1[1] + n[2] * .056), n, (0, 1, 0), depth=.03), BLUE, .2, seed=221)
    x, z = ((.196, .215), (.350, .070))[i - 2]; return mk.painted(c, mk.flat((x - (.012, .018)[i - 2], -.220, g_.Z + z - (.190, .185)[i - 2]), (-.35, -1, 0), UP, depth=.03), ((.05, .12, .42), (.74, .71, .62))[i - 2], .2, seed=220 + i)
def small(i, colour, seed): return over(paper(colour, seed, .42, .62, wrap=axis(i), at=(g_.s1[0], 0, g_.s1[1]) if i == 1 else ((.17, -.168, 0) if i == 2 else (.33, -.168, 0)), pitch=.118), label(i))
LOOKS = dict(tube=over(pipe(3), seam, mk.painted(sky, lay(1.095, 172, g_.R), RED, .34, seed=171), mk.painted(lot, lay(1.095, 16, g_.R), (.060, .105, .260), .55, seed=172, thick=.0002)), band=over(pipe(3), seam, stripes), rolled=over(pipe(9, 1.02), heat), hot=over(pipe(3, dents=14), seam, heat), lip=over(L('cutout', seed=12), heat), bore=over(L('bore', light=2.2), sooty), clip=over(L('bright', seed=14, light=1.05, stain=.4), lambda m, g, k: su.soot(m, g.P[k], .20 + .25 * S(nz(g.P[k], 12, 3, 63), 0, .9), (.10, .08, .06))),
             gasket=L('rubber', seed=15), collar=over(pipe(23, 1.10, dents=34, stain=.75), seam, mk.painted(tally, lay(.390, 160, g_.C), (.70, .68, .60), .30, seed=173)), rim=over(pipe(33, 1.05), lambda m, g, k: None), lid=over(pipe(43, .95, dents=16, stain=.9), mk.painted(end, mk.flat((0, g_.TAIL + .02, g_.Z), BACK, UP, depth=.06), (.74, .71, .62), .22, seed=174), mk.painted(below, mk.flat((-.040, g_.TAIL + .02, g_.Z - .186), BACK, UP, depth=.06), BLUE, .30, seed=175)),
             clamp=over(pipe(53, .86, dents=4, stain=.8)), ferrule=L('bright', seed=17, along=AX, stain=.7), saddle=L('bright', seed=18, light=.82, stain=.8), frame=L('bright', seed=19, light=.80, stain=.7), guard=L('bright', seed=20, light=.88), trigger=L('blued', seed=21, wear=1.4), buckle=L('bright', seed=22, stain=.7), screw=L('blued', seed=23, wear=1.3),
             star=L('brass', seed=24, polish=1.0, dirt=.5), stem=L('brass', seed=25, polish=.6), brass=L('brass', seed=26, polish=.7), post=L('brass', seed=27, polish=.8), rivet=L('brass', seed=28, polish=.8), orange=kind(orange, 'polymer', (.62, .21, .025)), redcord=cordlike((.560, .032, .018), 154, .0200, 1.1, .5), cheek=over(L('walnut', seed=29, along=(0, .08, 1), dents=14), cheek), wire=cordlike((.430, .030, .020), 155, .0100, 1.2, .55),
             strap=kind(leather, 'polymer', LEATHER), ballwhite=ball(WHITE, 181), ballred=ball((.560, .030, .018), 182), ballblue=ball((.040, .130, .480), 183), twine=twine, kraft=kraft, fuse=fuse, greenfuse=green, sparkler=kind(sparkly, 'phosphate'), sparktip=paper((.76, .74, .68), 184, .1, .6), sparkwire=L('copper', seed=30, polish=.6), ribbonred=cloth((.560, .030, .020), 185), ribbonblue=cloth((.050, .140, .500), 186), ribbonwhite=cloth((.720, .700, .640), 187),
             stick=pine(191, (0, .5, .8)), bigstick=pine(192, (0, 1, 0)), spare1=small(1, (.700, .580, .370), 201), spare2=small(2, WHITE, 202), spare3=small(3, (.060, .150, .500), 203), cone1=paper((.560, .032, .020), 204, .4, .5), cone2=paper((.560, .032, .020), 205, .4, .5), cone3=paper((.560, .032, .020), 206, .4, .5), sparetape1=paper(BLUE, 207, .4, .5), sparetape2=paper((.540, .030, .018), 208, .4, .5), sparetape3=paper(WHITE, 209, .4, .5),
             hem=over(paper(KRAFT, 211, .2, .85), layers), body=over(paper((.500, .026, .016), 212, .46, .50, pitch=.34, at=(0, 0, g_.Z)), split, printed), conehem=paper((.330, .018, .012), 213, .4, .6), redcone=over(paper((.680, .046, .026), 214, .22, .46), coned), clay=kind(clay, 'polymer', (.4, .34, .27)), nozzle=paper((.360, .220, .110), 215, .3, .85), burnt=kind(burnt, 'rubber'), cracker=paper((.620, .042, .024), 216, .32, .55))
HANDS, ALONE = [((0, 0, 0), .20), ((0, 1.435, 0), .20)], ('Mag', 'Crackers', 'Trigger', 'Spare1', 'Spare2', 'Spare3')
FLAT = {**{k: (.47, .47, .46, 1, .32) for k in ('tube', 'rolled', 'collar', 'rim', 'lid', 'clip', 'clamp', 'ferrule', 'saddle', 'frame', 'guard', 'buckle')}, 'hot': (.20, .24, .42, 1, .28), 'lip': (.35, .27, .18, 1, .3), 'band': (*BLUE, 0, .5), 'gasket': (.02, .02, .02, 0, .8), 'star': (.64, .42, .15, 1, .3), 'stem': (.64, .42, .15, 1, .3), 'brass': (.64, .42, .15, 1, .3), 'post': (.64, .42, .15, 1, .3), 'rivet': (.64, .42, .15, 1, .3),
        'orange': (.62, .21, .025, 0, .4), 'redcord': (*RED, 0, .8), 'cheek': (.16, .075, .03, 0, .45), 'trigger': (.2, .2, .2, 1, .3), 'wire': (*RED, 0, .8), 'strap': (*LEATHER, 0, .6), 'ballwhite': (*WHITE, 0, .35), 'ballred': (*RED, 0, .35), 'ballblue': (*BLUE, 0, .35), 'twine': (.48, .36, .19, 0, .9), 'kraft': (*KRAFT, 0, .8), 'fuse': (.10, .24, .07, 0, .8), 'greenfuse': (.08, .30, .07, 0, .8), 'sparkler': (.34, .33, .31, .2, .7), 'sparktip': (.75, .74, .7, 0, .6), 'sparkwire': (.5, .4, .3, 1, .4),
        'ribbonred': (*RED, 0, .5), 'ribbonblue': (*BLUE, 0, .5), 'ribbonwhite': (*WHITE, 0, .5), 'stick': (.52, .36, .18, 0, .7), 'bigstick': (.52, .36, .18, 0, .7), 'spare1': (.70, .60, .40, 0, .6), 'spare2': (*WHITE, 0, .6), 'spare3': (*BLUE, 0, .6), 'cone1': (*RED, 0, .5), 'cone2': (*RED, 0, .5), 'cone3': (*RED, 0, .5), 'sparetape1': (*BLUE, 0, .5), 'sparetape2': (*RED, 0, .5), 'sparetape3': (*WHITE, 0, .5),
        'hem': (*KRAFT, 0, .8), 'body': (*RED, 0, .5), 'conehem': (.60, .04, .02, 0, .5), 'redcone': (.66, .045, .025, 0, .45), 'clay': (.45, .40, .33, 0, .9), 'nozzle': (*KRAFT, 0, .8), 'burnt': (.05, .04, .035, 0, .9), 'cracker': (.60, .04, .025, 0, .6)}
