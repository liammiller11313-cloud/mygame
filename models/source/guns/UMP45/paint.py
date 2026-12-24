"""paint.py: what every part of the UMP45 is made of, and what somebody wrote, scratched and drew on it."""
import math, numpy as np, surface as su, marks as mk
import gun as g_
from surface import S, V, nz, mix, frac, f32
L = su.look; BACK, LEFT, RIGHT = (0, -1, 0), (-1, 0, 0), (1, 0, 0)
SAND, GREY, STEEL = (.268, .214, .134), (.074, .075, .077), np.array((.34, .33, .31), f32)
CREAM, RED = (.62, .59, .51), (.400, .046, .022)

# ── laid over a material ─────────────────────────────────────────────────────
def bare(cv, where, deep=.0010, to=STEEL):
    """Scratched through the paint; years of dirt have filled the lines, and only their middle still shines."""
    def f(m, g, k):
        q = mk.on(cv, where)(g, k) * (.88 + .12 * nz(g.P[k], 60, 2, 71)); a, glint = S(q, .20, .46), .30 * S(q, .86, 1.0); m.c = mix(m.c, (.024, .022, .020), .95 * a); m.c = mix(m.c, to, glint); m.m *= 1 - a; m.r = mix(m.r, .55, a); m.h -= deep * q
    return f
def welds(points, r=.0095, deep=.0013):
    """Where the sheet was spot welded: a row of small round dents, a little darker inside."""
    D = [[*q, 0, 1, 0, r, 1.0, deep] for q in points]
    def f(m, g, k): d, rim = su.dents(g.P[k], g.N[k], D); m.h -= d; m.c = m.c * (1 - .42 * S(d, .0002, .0011))[:, None]; m.r = mix(m.r, .62, S(d, .0002, .001))
    return f
def handled(at, r, to=STEEL, much=.8, seed=61):
    """Rubbed through to the steel by fingers, in patches."""
    def f(m, g, k):
        p = g.P[k]; d = np.exp(-(((p - np.asarray(at, f32)) / np.asarray(r, f32)) ** 2).sum(1)); q = d * 1.05 + .24 * nz(p, 38, 4, seed, gain=.58) + .10 * nz(p, 8, 2, seed + 1) + .5 * g.halo[k] * d; a, b = S(q, .47, .56) * much, S(q, .64, .84) * much; m.c = mix(m.c, GREY, a); m.c = mix(m.c, to, b); m.m = np.maximum(m.m, np.maximum(.8 * a, .95 * b)); m.r = mix(m.r, .52, a); m.r = mix(m.r, .36, b); m.h -= .0005 * a
    return f
def runs(points, long=.085, wide=.007, colour=(.055, .036, .020), seed=81):
    """Rust and dirt that rain has drawn down from a screw or a slot."""
    def f(m, g, k):
        p = g.P[k]
        for i, q in enumerate(points): d = p - np.asarray(q, f32); w = wide * (1 + .5 * nz(V(d[:, 2] * 20, 0, i), 1, 2, seed + i)); a = np.exp(-(d[:, 1] / w) ** 2) * S(-d[:, 2], -.004, .010) * (1 - S(-d[:, 2], long * .25, long)) * (np.abs(d[:, 0]) < .03); m.c = mix(m.c, colour, .50 * a * (.7 + .5 * nz(p, (30, 30, 8), 3, seed + 9)))
    return f

# ── what the hands of its keeper left ────────────────────────────────────────
W = g_.W
name = mk.Canvas(-.27, .27, -.06, .06); mk.text(name, 'TOWER 4', (-.004, -.001), .0720, 'brush', w=.0060, middle=True, seed=11, unsteady=.75)
t_ = math.radians(g_.TAPE[2]); on_tape = mk.flat((-W, g_.TAPE[0], g_.TAPE[1]), LEFT, (0, math.sin(t_) * -1 * -1, math.cos(t_)))
count = mk.Canvas(-.12, .12, -.06, .06); mk.tally(count, (-.094, -.038), 7, .074, 'brush', seed=5, w=.0058); at_count = mk.flat((-W, .010, .441), LEFT)
def little_mast(cv, x, y, h, alive):
    """A mast as one draws it with a brush: two legs, two braces; the ones that burn again have their signal."""
    w = .0043; q = lambda *P: cv.stroke(np.array(P) * h + (x, y), w, w * .85, 1, True); q((-.30, 0), (-.035, .80)); q((.30, 0), (.035, .80)); q((-.20, .30), (.20, .30)); q((-.20, .30), (.12, .55)); q((.20, .30), (-.12, .55)); cv.dot((x, y + .88 * h), w * 1.7, 1, True)
    if alive: [cv.stroke([(x + s * r * h * math.cos(a), y + .88 * h + r * h * math.sin(a)) for a in np.radians(np.linspace(-38, 38, 9))], w * .9, w * .8, 1, True) for s in (1, -1) for r in (.26, .46)]
way = mk.Canvas(-.36, .36, -.08, .08); [little_mast(way, -.228 + i * .106, -.052, .088, i < 3) for i in range(4)]; [way.dot((-.228 + i * .106 + .053 + d, -.048), .0034, 1, True) for i in range(3) for d in (-.012, .0, .012)]          # three that burn again, and the one that does not yet
on_right = mk.flat((W, .210, .441), RIGHT)
signal = mk.Canvas(-.12, .12, .50, .64); [signal.stroke([(s * r * math.cos(a), g_.LAMPS[4] + r * math.sin(a)) for a in np.radians(np.linspace(-34, 34, 15))], .0056, .0056, 1, True) for s in (1, -1) for r in (.0720, .0900)]
dial = mk.Canvas(-.15, .10, -.10, .10); mk.selector(dial, (0, 0), .118, (('many', 180),), .026, arc=False, w=.0034); mk.selector(dial, (0, 0), .054, (('safe', 90),), .026, arc=False, w=.0034)
tick = mk.Canvas(-.05, .05, -.05, .08); tick.stroke([(0, -.014), (0, .030)], .0066, .0058, 1, True)          # a stroke of white under the rear ring, a white post in the front one: for the dark
numbers = mk.Canvas(-.08, .12, -1.20, -.60); [mk.text(numbers, n, (.032, -a - .0155), .031, 'stamp', w=.0034) for n, a in (('15', .685), ('20', .910), ('25', 1.135))]
b_, a_ = math.cos(g_.LEAN), math.sin(g_.LEAN)
def on_mag(s): return mk.flat((s * g_.MAG_WIDE / 2, *g_.MAG_TOP), (s, 0, 0), (0, -a_, b_))
label = mk.Canvas(-.05, .05, -.06, .06); mk.text(label, '4', (0, .017), .040, 'stamp', middle=True, w=.0042); label.stroke([(x, -.027 + .0125 * math.sin(x * 175)) for x in np.linspace(-.027, .027, 40)], .0040, .0040, 1, True)

# ── materials of its own ─────────────────────────────────────────────────────
def cover(g, k, seed=3, panel=False):
    """Sand paint over phosphate steel, years old: paler on top, dirty low down, and knocked off in small chips along the pressed edges, down to the grey and in the middle of it to the steel."""
    p, n = g.P[k], g.N[k]; x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]; m = su.sheet(g, k, seed=seed, colour=SAND, primer=GREY, wear=1.0, chips=1.05, scratches=26, dirt=.75)
    cloud, blot = nz(p, 2.3, 4, 301), nz(p, 11, 4, 306); m.c *= (1 + .13 * cloud + .07 * blot + .05 * nz(p, 75, 2, 305))[:, None]; m.r += .05 * blot; m.h += .00022 * nz(p, 48, 3, 310)
    m.c = mix(m.c, m.c * [1.14, 1.14, 1.13] + .008, .7 * S(n[:, 2], .3, .9)); low = 1 - S(z, g_.SEAM + .004, g_.SEAM + .100); m.c = mix(m.c, m.c * [.50, .47, .44], np.clip(.60 * low * (.65 + .6 * nz(p, 15, 4, 302)), 0, 1)); m.c = mix(m.c, m.c * [.66, .62, .57], .55 * S(blot + .6 * cloud, .25, 1.1))
    hold = np.exp(-((y + .24) / .20) ** 2) + .55 * np.exp(-((y - 1.40) / .30) ** 2) * (p[:, 0] < 0) + .45 * np.exp(-((y - 1.86) / .09) ** 2)          # where hands and corners of tables take it: the back, round the handle's slot, the front
    d = np.minimum.reduce([np.hypot(x - (g_.W - .0025), z - (g_.STEP + .001)), np.hypot(x - (g_.WT - .003), z - .611) * 1.25, np.hypot(x - .088, z - (g_.TOP - .003))]); e = 0 if panel else np.exp(-(d / .0072) ** 2) * (.67 + .34 * hold)
    ends = 0 if panel else .80 * np.exp(-((y - g_.NOSE + .008) / .010) ** 2) + .74 * np.exp(-((y - g_.REAR) / .008) ** 2)
    chip = .46 * nz(p, 40, 4, 303, gain=.58) + .42 * nz(p, 5.2, 3, 304); q = np.maximum(e, ends) + chip; loose = .95 * nz(p, 46, 3, 311) + .55 * nz(p, 6.5, 3, 312) - .30; q = np.maximum(q, loose); a, b = S(q, .80, .835), S(np.maximum(e, ends) + chip, .89, .98)
    m.c = mix(m.c, np.asarray(GREY, f32) * (1 + .2 * nz(p, 60, 2, 313))[:, None], a); m.r = mix(m.r, .54, a); m.m = np.maximum(m.m, .6 * a); m.c = mix(m.c, STEEL * (1 + .12 * nz(p, 40, 3, 308))[:, None], b); m.m = np.maximum(m.m, .95 * b); m.r = mix(m.r, .36, b); m.h -= .0007 * a
    rng = np.random.default_rng(309); A = su.scatter(rng, p, n, int(12 * min(su.area(g, k), 4)), (.04, .22), (.0014, .0026), (.00008, .0003), (0, 1, .1), .35, .03); s_, w = su.strokes(p, n, A); t = S(s_, .00003, .00022); m.c = np.where((w % 3 != 0)[:, None], mix(m.c, np.asarray(SAND) * 1.4 + .02, .40 * t), mix(m.c, GREY, .5 * t)); m.r = mix(m.r, .62, .4 * t)          # sling, holster, truck bed
    return m
def magazine(g, k, seed=33):
    """Pressed steel, blackened once, drawn bright up and down where it goes into the well and out of it."""
    p, n = g.P[k], g.N[k]; b, a = math.cos(g_.LEAN), math.sin(g_.LEAN); down = (0, a, -b); s, x, f = su.frame_of(p - np.array([0, *g_.MAG_TOP], f32), down); line = nz(V(s * 2.0, x * 85, f * 85), 1, 2, seed); m = su.Mat(len(p), (.066, .068, .072), .92, .47); m.c *= (1 + .16 * line + .08 * nz(p, 5, 3, seed + 1))[:, None]; m.r += (.05 * line).astype(f32); m.h += .00008 * line
    su.rub(m, g, k, .75 * S(s, .46, .62) * (1 - .5 * S(s, .75, 1.1)) + .55 * S(s, 1.10, 1.28), (.150, .148, .142), .36, .55, seed + 2); su.line_wear(m, g, k, seed + 3, 46, (.36, .35, .33), .55, (.05, .34), down); su.line_wear(m, g, k, seed + 4, 20, (.26, .25, .24), .45); e = su.edges(m, g, k, p, .26, .66, np.array((.40, .39, .37), f32), .28, .45, seed + 5); su.rust(m, p, .22, seed + 6); su.grime(m, g, k, p, .7); return m
def night(g, k):
    """The floor of the plate's window: dark enamel, a sky with a last light on the ground, hills, a few stars."""
    p = g.P[k]; x, z = p[:, 0], p[:, 2]; m = su.Mat(len(p), r=.34); t = (z - .226) / .378; m.c = su.ramp(t, [(0, (.066, .036, .026)), (.16, (.034, .026, .034)), (.36, (.011, .018, .038)), (1, (.0045, .0075, .019))]); hill = .262 + .012 * np.sin(x * 34 + 1.0) + .008 * np.sin(x * 71) - .05 * np.abs(x)
    rng = np.random.default_rng(12); q = np.zeros(len(p), f32)
    for _ in range(26): a, b, r = rng.uniform(-.10, .10), rng.uniform(.31, .60), rng.uniform(.0018, .0034); q = np.maximum(q, 1 - S(np.hypot(x - a, z - b), r * .6, r * 1.3))
    m.c = mix(m.c, (.42, .42, .36), .75 * q); m.c = mix(m.c, (.0055, .0060, .0050), 1 - S(z, hill - .002, hill + .002)); m.c *= (1 + .10 * nz(p, 40, 3, 7))[:, None]; m.h += .0002 * nz(p, 30, 2, 8); return m
def mast(g, k, seed=11):
    """Painted the way high masts are, a band of red, a band of white; the paint gone at the edges."""
    p = g.P[k]; z = p[:, 2]; m = su.Mat(len(p), r=.52); red = np.zeros(len(p), bool)
    for a, b in ((g_.GIRTS[1], g_.GIRTS[2]), (g_.GIRTS[3], .60)): red |= (z > a) & (z <= b)
    m.c = np.where(red[:, None], np.asarray(RED, f32), np.asarray((.66, .64, .58), f32)) * (1 + .10 * nz(p, 24, 3, seed))[:, None]; q = nz(p, 85, 3, seed + 2) * .50 + .85 * g.edge[k] + .10 * g.halo[k]; e = S(q, .98, 1.12); m.c = mix(m.c, STEEL, e); m.m = .9 * e; m.r = mix(m.r, .36, e); m.h -= .0004 * e; su.grime(m, g, k, p, .28, (.050, .042, .032)); return m
def plate(g, k, seed=10):
    """Steel gone grey, wiped with an oily rag: lighter than the rest, for it always faces away from the lamp."""
    m = su.phosphate(g, k, seed=seed, light=2.5, wear=1.1, dirt=.55, scratches=46); m.m *= .66; mk.cut(signal, mk.flat((0, g_.PLATE, 0), BACK, depth=.006), .0022, filled=CREAM, worn=.2)(m, g, k); return m
def lattice(a, b, pitch=.0300, half=.0016, soft=.0042):
    """The mast's own pattern as something to hold on to: three sets of cuts that leave small triangles. 1 in a cut."""
    return 1 - S(np.minimum.reduce([su.near(a * math.cos(t) + b * math.sin(t), pitch) for t in (0, math.pi / 3, 2 * math.pi / 3)]), half, soft)
def lower(g, k, seed=6, colour=(.034, .035, .037)):
    """Dark polymer with a fine grain. Triangles on both sides of the magazine's well, where the other hand may hold; and a breath of the cover's sand paint along the seam, for whoever painted it did not take it apart."""
    m = su.polymer(g, k, seed=seed, colour=colour, scratches=26); p, n = g.P[k], g.N[k]; y, z = p[:, 1], p[:, 2]; a, b = (y - .775) * math.cos(g_.LEAN) + z * math.sin(g_.LEAN), z * math.cos(g_.LEAN) - (y - .775) * math.sin(g_.LEAN); q = np.hypot(np.maximum(np.abs(a) - .118, 0), np.maximum(np.abs(b - .018) - .062, 0))
    cut = lattice(a, b) * S(np.abs(n[:, 0]), .85, .97) * (1 - S(q, .012, .016)); m.h -= .0020 * cut; m.c *= (1 - .50 * cut)[:, None]; m.r = mix(m.r, .72, cut)
    mist = S(z, g_.SEAM - .045, g_.SEAM + .004) ** 2 * S(nz(p, 95, 3, 63) + .5 * nz(p, 9, 3, 64), .10, .62); m.c = mix(m.c, np.asarray(SAND) * .9, .62 * mist); m.r = mix(m.r, .62, mist); return m
def grip(g, k, seed=9, colour=(.034, .035, .037)):
    """The polymer of the lower half; on the flanks of the grip a lattice of small triangles, on its front and back ribs."""
    m = su.polymer(g, k, seed=seed, colour=colour, scratches=16); p, n = g.P[k], g.N[k]; x, y, z = p.T; a, b = y * math.cos(.31) - z * math.sin(.31), y * math.sin(.31) + z * math.cos(.31)       # across the grip, up it
    inside = S(np.abs(n[:, 0]), .80, .93) * S(b, -.335, -.320) * (1 - S(b, .075, .090)) * S(a + .10, -.004, .008) * (1 - S(a - .092, -.008, .004)) * (z < .12); cut = lattice(a, b) * inside
    m.h -= .0022 * cut; m.c *= (1 - .50 * cut)[:, None]; m.r = mix(m.r, .72, cut); lines = (1 - S(su.near(b, .034), .0030, .0068)) * S(np.abs(n[:, 1]), .72, .90) * S(b, -.33, -.31) * (1 - S(b, .02, .05)) * (np.abs(x) < .075); m.h -= .0024 * lines; m.c *= (1 - .45 * lines)[:, None]; return m
def spring(g, k):
    """A coil round its rod: bright wire, black between."""
    p = g.P[k]; w = np.arctan2(p[:, 0], p[:, 2] - .572) / (2 * np.pi); q = frac(p[:, 1] / .0215 + w) - .5; h = np.sqrt(np.clip(1 - (q / .34) ** 2, 0, 1)); m = su.Mat(len(p), (.46, .45, .42), 1.0, .28); m.c = mix(np.array((.010, .009, .008), f32), m.c * (.35 + .65 * h)[:, None], S(h, .05, .45)); m.r = mix(np.full(len(p), .7, f32), m.r, S(h, .05, .4)); m.h += .0035 * h; return m
def coil(g, k, seed=28):
    """Copper wire wound tight, one turn beside the next, under a brown lacquer that has worn off on top."""
    p = g.P[k]; q = frac(g.P[k, 1] / .0128 + .10 * nz(p, 9, 2, seed)) - .5; h = np.sqrt(np.clip(1 - (q / .5) ** 2, 0, 1)); m = su.copper(g, k, seed=seed, polish=.7, dirt=.5); lac = S(nz(p, 11, 3, seed + 3) - .9 * g.halo[k], -.35, .5); m.c = mix(m.c, m.c * [.46, .30, .24], .75 * lac); m.c = m.c * (.22 + .88 * S(h, .12, .85))[:, None]; m.r = mix(m.r, .22, .5 * lac); m.h += .0030 * h; return m
def wound(g, k, seed=29, colour=(.150, .142, .088), second=(.070, .072, .052), pitch=.0242):
    """The same braided cord as its loose ends, laid turn beside turn round the bar."""
    p = g.P[k]; u, v = g.M[k, 0], g.M[k, 1] + .0016 * nz(p, 8, 2, seed); s = v / pitch + .10 * np.sin(u * 40) * .3; q = frac(s) - .5; round_ = np.sqrt(np.clip(1 - (q / .5) ** 2, 0, 1)); w = q * pitch; st = .0125; a, b = (u + w * 1.2) / st, (u - w * 1.2) / st; over = (np.floor(a) + np.floor(b)) % 2 == 0; fa, fb = frac(a) - .5, frac(b) - .5
    hh = np.where(over, np.cos(np.pi * fa) * (.6 + .4 * np.cos(np.pi * fb)), np.cos(np.pi * fb) * (.6 + .4 * np.cos(np.pi * fa))); dark = np.where(over, np.floor(a) % 4 == 0, np.floor(b) % 4 == 1); m = su.Mat(len(p), r=.88); m.c = np.where(dark[:, None], np.asarray(second, f32), np.asarray(colour, f32)) * ((.62 + .48 * hh + .08 * nz(p, 60, 2, seed)) * (.30 + .75 * S(round_, .15, .80)))[:, None]; m.h += .0042 * round_ + .0012 * hh
    m.c = mix(m.c, np.asarray(colour) * 1.6 + .05, .30 * S(nz(p, 12, 3, seed + 1) + g.halo[k], .1, 1.2)); m.c = mix(m.c, (.022, .018, .013), .5 * np.clip((.85 - g.ao[k]) + .25 * nz(p, 8, 3, seed + 2), 0, 1)); return m
def butt(g, k):
    m = su.rubber(g, k, seed=27, colour=(.021, .0205, .020)); p, n = g.P[k], g.N[k]; q = (1 - S(su.near(p[:, 2], .040), .0045, .0085)) * S(n[:, 1], .55, .85); m.h -= .0045 * q; m.c *= (1 - .60 * q)[:, None]; return m
def barrel(g, k):
    """Blued; toward the muzzle the heat has drawn straw, purple and blue rings, and the crown is sooty."""
    m = su.blued(g, k, seed=19, scratches=22); p = g.P[k]; y = p[:, 1] + .010 * nz(p, 9, 3, 191); r = np.hypot(p[:, 0], p[:, 2] - g_.BORE); t = S(y, 2.02, 2.20); hot = su.ramp(y, [(2.02, (.050, .060, .095)), (2.09, (.064, .054, .094)), (2.14, (.112, .076, .072)), (2.19, (.172, .136, .094)), (2.26, (.170, .158, .138))]); m.c = mix(m.c, hot, .55 * t * S(nz(p, 14, 3, 192), -.9, .4)); su.soot(m, p, .75 * S(y, g_.CROWN - .022, g_.CROWN) * S(r, .02, .045)); return m
def bolt(g, k):
    """Bare steel, drawn bright along its way; on top, in the slot, a row of cuts for the thumb."""
    m = su.bright(g, k, seed=21, light=1.12, stain=.35, scratches=60); p, n = g.P[k], g.N[k]; q = (1 - S(su.near(p[:, 1], .0300), .0035, .0068)) * (p[:, 1] > .452) * (p[:, 1] < .588) * S(n[:, 2], .7, .9) * (np.abs(p[:, 0]) < .058); m.h -= .0040 * q; m.c = mix(m.c, (.016, .014, .012), .92 * q); m.m *= 1 - .5 * q; m.r = mix(m.r, .6, q); return m
def polished(kind, much=.6, to=(.30, .295, .28), **kw):
    """Steel that thumbs and pockets keep bright: over all of a small part, more where it stands out."""
    f0 = su.LOOKS[kind]
    def f(g, k): m = f0(g, k, **kw); p = g.P[k]; a = np.clip(S(g.ao[k], .45, .95) * (.62 + .55 * nz(p, 16, 3, 201)) + .5 * g.halo[k], 0, 1) * much; m.c = mix(m.c, to, a); m.r = mix(m.r, .30, .8 * a); return m
    f.kind, f.colour = kind, None; return f
def kind(f, name, colour=None): f.kind, f.colour = name, colour; return f
def over(f0, *then):
    """A material of its own with things laid over it."""
    def f(g, k): m = f0(g, k); [q(m, g, k) for q in then]; return m
    return f

seam = [(s * W, y, .3585) for s in (1, -1) for y in np.arange(-.30, 1.86, .120)]
rain = [(s * W, y, z) for s in (1, -1) for y, z in ((1.24, .474), (1.52, .474), (.70, .425), (.86, .425), (-.10, .365), (1.02, .365), (.32, .365))]
LOOKS = dict(
    cover=kind(over(cover, welds(seam), runs(rain), handled((-W, 1.30, .545), (.05, .24, .030)), handled((-W, 1.40, .455), (.05, .20, .022), much=.6, seed=62), handled((0, .43, .645), (.066, .40, .02), much=.75, seed=64)), 'sheet', SAND),
    panel=kind(over(lambda g, k: cover(g, k, panel=True), runs([(-W, y, .505) for y in (.92, .78, -.02)], .09), bare(count, at_count), mk.painted(way, on_right, CREAM, .25)), 'sheet', SAND),
    inside=L('dark', light=2.6), cutedge=L('bright', seed=5, light=.92), spring=kind(spring, 'bright'), loop=L('bright', seed=44), tape=L('tape', colour=(.420, .385, .300), seed=70, rub_=.30, then=mk.penned(name, on_tape, (.010, .010, .013))),
    lower=kind(over(lower, mk.cut(dial, mk.flat((-g_.WL, .092, .262), LEFT), .0018, filled=CREAM)), 'polymer'), well=L('polymer', seed=7), grip=kind(grip, 'polymer'), lip=polished('phosphate', .40, seed=8), plate=kind(plate, 'phosphate'), night=kind(night, 'dark'), mast=kind(mast, 'white'), boss=L('dark', light=1.4),
    vial=L('vial', seed=2), vialred=L('vial', colour=(.560, .150, .045), seed=3), screw=polished('blued', .45, seed=13), pin=L('bright', seed=14), selector=polished('phosphate', .65, seed=15), catch=polished('phosphate', .45, seed=16), hinge=polished('phosphate', .40, seed=17),
    breech=L('bright', seed=18), barrel=kind(barrel, 'blued'), collar=polished('phosphate', .40, seed=20), crown=L('cutout'), bolt=kind(bolt, 'bright'), boltcut=L('dark'), extractor=L('blued', seed=22), carrier=L('bright', seed=23), handle=polished('phosphate', .80, seed=24), trigger=polished('phosphate', .7, seed=25),
    stock=L('polymer', colour=(.030, .031, .034), seed=26), butt=kind(butt, 'rubber'), coil=kind(coil, 'copper'), cord=kind(wound, 'cord'), sight=L('phosphate', seed=30, light=1.35, wear=1.2, then=mk.painted(tick, mk.flat((0, -.232, .694), BACK, depth=.07, facing=.45), CREAM, .15)), ring=L('dark', light=1.5), knob=L('bright', seed=31), post=L('white', over='phosphate', colour=CREAM, worn=.15, seed=32),
    mag=kind(over(magazine, mk.cut(numbers, on_mag(1), .0016, filled=CREAM), mk.cut(numbers, on_mag(-1), .0016, filled=CREAM)), 'phosphate'), magcut=L('bright', seed=34), rounds=L('brass', seed=35, polish=.8), case=L('brass', seed=36, polish=.8), bullet=L('copper', seed=37), magfoot=L('polymer', seed=38),
    chain=L('stainless', seed=39), crystal=L('bakelite', seed=40), crystalface=L('stainless', seed=41, along=(0, 0, 1), then=mk.cut(label, mk.flat((-W - .024 - .0225, -.205, .359), LEFT), .0018)), prong=L('brass', seed=42))
