"""paint.py: what every part of the LeverAction is made of, and what sixty years over a door and the years before them have done to it. Colors are linear, heights in studs; q is a place in gun.py's own numbers (the bore at height 0).

Whose it was: a calf's ear tag on the saddle ring (DAISY, 14), a ranch's brand burnt into the stock (a pine on a line), and a tally cut into the fore-end."""
import math, numpy as np, surface as su, marks as mk
import gun as g_
from surface import S, V, nz, mix, f32
L = su.look; O = np.asarray(g_.LIFT, f32); at = g_.at; A = lambda *q: np.array(q, f32)
LEFT, RIGHT, BACK, FRONT, UP, DOWN = (-1, 0, 0), (1, 0, 0), (0, -1, 0), (0, 1, 0), (0, 0, 1), (0, 0, -1)
def kind(f, name, colour=None): f.kind, f.colour = name, colour; return f
def over(f0, *then):
    def f(g, k): m = f0(g, k); [q(m, g, k) for q in then]; return m
    return kind(f, f0.kind, getattr(f0, 'colour', None))
def blob(q, c, r): return np.exp(-(((q - np.asarray(c, f32)) / np.asarray(r, f32)) ** 2).sum(1))
def dirt(m, g, k, much=.7, tint=(.022, .016, .010)):
    p = g.P[k]; a = np.clip((.82 - g.ao2[k]) * 1.5 + (.80 - g.ao[k]) * .9 + .14 * nz(p, 26, 4, 91), 0, 1) * much; m.c = mix(m.c, tint, .86 * a); m.m *= 1 - .7 * a; m.r = mix(m.r, .75, .85 * a)

# ── brass ────────────────────────────────────────────────────────────────────
GOLD, HONEY, TEA, GREEN = A(.740, .465, .165), A(.450, .252, .080), A(.135, .070, .027), A(.085, .150, .098)
def brass(seed=1, polish=.5, scratches=34, dirty=.8, handled=()):
    """Old yellow metal: warm where it is handled, tea-brown where nobody rubs it, a breath of green in its corners, gold along its edges."""
    def f(g, k):
        p, n = g.P[k], g.N[k]; q = p - O; cl, big, fine = nz(p, 7, 4, seed), nz(p, 2.1, 3, seed + 1), nz(p, 60, 3, seed + 2); m = su.Mat(len(p), HONEY, 1.0, .36); hand = np.zeros(len(p), f32)
        for c, r, much in handled: hand = np.maximum(hand, much * blob(q, c, r))
        t = np.clip(.55 + .55 * big + .36 * cl + .10 * fine - 1.05 * hand - .60 * (polish - .5) + .75 * (1 - g.ao[k]), 0, 1); m.c = mix(mix(GOLD, HONEY, S(t, .0, .42)), TEA, .86 * S(t, .38, 1.05)); m.r = (.27 + .23 * t + .03 * fine).astype(f32)
        spot = S(nz(p, 34, 4, seed + 3, gain=.6) + .30 * cl, .55, .95); m.c = mix(m.c, TEA * .72, .62 * spot * (1 - .6 * hand)); m.r = mix(m.r, .56, .5 * spot); m.h -= (.00022 * spot).astype(f32)                       # where drops have stood
        line = nz(V(q[:, 1] * 3, q[:, 0] * 80, q[:, 2] * 95), 1, 2, seed + 4); m.c *= (1 + .07 * line)[:, None]; m.h += (.00006 * line).astype(f32)
        v = S(np.clip(.80 - g.ao2[k], 0, 1) * 1.5 + .30 * nz(p, 17, 4, seed + 5), .30, .80); m.c = mix(m.c, GREEN, .46 * v); m.m *= 1 - .45 * v; m.r = mix(m.r, .72, .7 * v)
        su.line_wear(m, g, k, seed + 7, scratches, (.83, .60, .27), .46, (.02, .13)); su.line_wear(m, g, k, seed + 8, scratches // 2, (.085, .050, .022), .5, (.02, .10))
        rng = np.random.default_rng(seed + 9); d, rim = su.dents(p, n, su.knock(rng, p, n, int(9 * min(su.area(g, k), 3)) + 1, (.006, .015), (1.2, 2.6), (.0005, .0014))); m.h -= d; m.c = mix(m.c, GOLD, .30 * np.clip(rim, 0, 1)); m.c *= (1 - .22 * S(d, .0002, .0014))[:, None]
        e = S(g.edge[k] * (1 + .5 * nz(p, 21, 4, seed + 10)) + .18 * g.halo[k], .24, .66) * S(g.ao2[k], .40, .78); m.c = mix(m.c, (.86, .62, .28), .88 * e); m.r = mix(m.r, .22, .85 * e); dirt(m, g, k, dirty); return m
    return kind(f, 'brass')

# ── steel ────────────────────────────────────────────────────────────────────
def blue(seed=1, light=1.0, brown=.55, wear=1.0, scratches=34, muzzle=0.0, handled=(), dirty=.8):
    """What sixty dry years leave of a deep blue: blue-black in the lee, plum-brown over the rest, gray steel where it was carried."""
    def f(g, k):
        p, n = g.P[k], g.N[k]; q = p - O; m = su.Mat(len(p), m=1.0); cl, fine = nz(p, (6, 2.6, 6), 4, seed), nz(p, 46, 3, seed + 1); line = nz(V(q[:, 1] * 3, q[:, 0] * 95, q[:, 2] * 95), 1, 2, seed + 2)
        m.c = mix(A(.040, .050, .074), A(.075, .083, .104), .5 + .6 * cl) * light; b = S(nz(p, (5, 1.8, 5), 4, seed + 3) + .22 * fine, -.35, .85) * brown; m.c = mix(m.c, A(.098, .064, .048) * light, b); m.c *= (1 + .08 * line + .05 * fine)[:, None]; m.r = (.33 + .05 * cl + .12 * b + .03 * line).astype(f32); m.h += (.00006 * line).astype(f32)
        pit = S(nz(p, 70, 3, seed + 4, gain=.6) + .5 * nz(p, 6, 3, seed + 5), .62, .95) * brown; m.c = mix(m.c, (.050, .024, .013), .75 * pit); m.r = mix(m.r, .72, pit); m.m *= 1 - .5 * pit; m.h -= (.00040 * pit).astype(f32)
        gray = np.zeros(len(p), f32)
        for c, r, much in handled: gray = np.maximum(gray, much * blob(q, c, r))
        if muzzle: gray = np.maximum(gray, muzzle * S(q[:, 1] + .05 * nz(p, 7, 3, seed + 6), 3.55, 4.42))
        gray = np.clip(gray * (.55 + .7 * S(nz(p, (18, 6, 18), 4, seed + 11) + .9 * g.halo[k], -.4, .7)), 0, 1); m.c = mix(m.c, (.250, .246, .240), .72 * gray * wear); m.r = mix(m.r, .28, .7 * gray)
        su.line_wear(m, g, k, seed + 7, scratches, (.33, .32, .305), .46, (.02, .14)); e = S(g.edge[k] * (1 + .5 * nz(p, 20, 4, seed + 9)) + .16 * g.halo[k], .26, .70) * S(g.ao2[k], .40, .78) * wear; m.c = mix(m.c, (.40, .39, .37), .88 * e); m.r = mix(m.r, .25, .8 * e); dirt(m, g, k, dirty); return m
    return kind(f, 'blued')
def polished(name, much=.5, to=(.30, .295, .285), **kw):
    f0 = su.LOOKS[name]
    def f(g, k): m = f0(g, k, **kw); p = g.P[k]; a = np.clip(S(g.ao[k], .45, .95) * (.62 + .55 * nz(p, 16, 3, 201)) + .5 * g.halo[k], 0, 1) * much; m.c = mix(m.c, to, a); m.r = mix(m.r, .30, .8 * a); m.m = np.maximum(m.m, a); return m
    return kind(f, name)
def case(seed=1, left=.45, light=1.0, scratches=36, thumb=None):
    """Case colors: blue, straw and brown clouds where a hand never got to, gray everywhere else."""
    f0 = L('case', seed=seed, left=left, scratches=scratches, dirt=.8)
    def f(g, k):
        m = f0(g, k); m.c *= light
        if thumb: c, r, much = thumb; a = much * blob(g.P[k] - O, c, r) * (.7 + .4 * nz(g.P[k], 20, 3, seed + 3)); m.c = mix(m.c, (.50, .485, .46), np.clip(a, 0, 1)); m.r = mix(m.r, .22, np.clip(a, 0, 1))
        return m
    return kind(f, 'case')
def crossed(where, pitch=.0125, deep=.0024, a=lambda q: q[:, 0], b=lambda q: q[:, 1]):
    """Cut crosswise, so that a thumb does not slip."""
    def f(m, g, k): q = g.P[k] - O; w = where(q, g.N[k]); c = su.checker(a(q), b(q), pitch, 45, .75); m.h -= (deep * (1 - c) * w).astype(f32); m.c *= (1 - .60 * (1 - S(c, .05, .6)) * w)[:, None]; m.c = mix(m.c, (.52, .50, .47), .5 * S(c, .8, 1) * w)
    return f

# ── what is cut into the metal ───────────────────────────────────────────────
W = g_.W
left = mk.Canvas(-.36, .36, -.19, .19)                          # (0, 0) at y 1.17: to the right is toward the butt
def _left():
    c = left; t = np.linspace(0, 2 * np.pi, 60); c.stroke(np.c_[.128 * np.cos(t), -.004 + .112 * np.sin(t)], .0038); c.stroke(np.c_[.117 * np.cos(t), -.004 + .101 * np.sin(t)], .0026, None, .8)
    mk.drawing(c, 'house', (.024, -.020), .092, w=.0042); mk.drawing(c, 'pine', (-.062, -.012), .112, w=.0040); mk.drawing(c, 'pine', (-.030, -.024), .070, w=.0036, seed=3)                                       # the ranch, as somebody with a steady hand saw it
    c.stroke([(-.104, -.066), (-.05, -.069), (.02, -.066), (.102, -.068)], .0032); [c.stroke([(x, y), (x + .030, y - .001)], .0024, None, .8) for x, y in ((-.070, -.080), (-.010, -.083), (.044, -.079))]; c.dot((.072, .056), .0095, 1, True); mk.rays(c, (.072, .056), .0140, .0230, np.pi / 4, .0026)
    for s in (1, -1): mk.scroll(c, (s * .222, .040), .058, math.pi * (.9 if s > 0 else .1), -s, 1.30, .0044, 6); mk.scroll(c, (s * .212, -.068), .048, math.pi * (1.1 if s > 0 else -.1), s, 1.25, .0042, 5); [mk.leaf(c, (s * x, y), a if s > 0 else math.pi - a, l, .45 * s, .0036) for x, y, a, l in ((.262, -.004, .5, .055), (.262, -.022, -.5, .050), (.150, .072, 1.0, .042), (.146, -.086, -1.0, .040))]
_left(); on_left = mk.flat(at(-W, 1.170, -.0880), LEFT)
right = mk.Canvas(-.42, .42, -.060, .060); mk.running(right, [((-.255, 0), .040, 1), ((-.150, 0), .040, -1), ((-.045, 0), .040, 1), ((.060, 0), .040, -1), ((.165, 0), .040, 1), ((.270, 0), .038, -1)], w=.0040, head=[(-.345, .020)], tail=[(.345, -.020)], n=5); on_right = mk.flat(at(W, 1.130, -.0020), RIGHT)
right2 = mk.Canvas(-.12, .12, -.10, .10); mk.scroll(right2, (0, 0), .062, 2.4, -1, 1.35, .0046, 7); [mk.leaf(right2, p, a, l, c, .0036) for p, a, l, c in (((.045, .052), .9, .046, .5), ((-.055, .046), 2.3, .046, -.5), ((.050, -.050), -.7, .046, -.4), ((-.052, -.052), 3.8, .044, .5))]; on_right2 = mk.flat(at(W, .900, -.1180), RIGHT)
rim = mk.Canvas(.50, 1.56, -.33, .12)                           # a line all round each flank, a little way in
RIM = [(.560, -.274), (1.505, -.248), (1.505, .058), (.735, .058), (.690, .045), (.640, -.002), (.585, -.090)]
for p_, q_ in zip(RIM, RIM[1:] + RIM[:1]): rim.stroke([p_, q_], .0034)
def rims(m, g, k):
    q = g.P[k] - O; su.engrave(m, g, k, rim.at(q[:, 1], q[:, 2]) * S(np.abs(g.N[k][:, 0]), .80, .92), .0018, .10)
lot = mk.Canvas(-.20, .20, -.03, .03); mk.text(lot, 'LOT 317', (0, 0), .0350, 'stamp', middle=True, w=.0034); on_lot = mk.flat(at(W, 1.3150, -.2180), RIGHT)
number = mk.Canvas(-.05, .05, -.16, .16); mk.text(number, 'N4 2206', (0, 0), .0320, 'stamp', turn=90, middle=True, w=.0030); on_tang = mk.flat(at(0, .218, -.170), UP, FRONT, depth=.05, facing=.6)
maker = mk.Canvas(-.40, .40, -.04, .04); mk.text(maker, 'NORTH 4', (-.38, -.018), .0380, 'stamp', w=.0033); mk.text(maker, '45 CAL', (.16, -.018), .0380, 'stamp', w=.0033)
c45 = math.sqrt(.5); on_barrel = mk.flat(at(-.0686 * c45, 1.920, .0686 * c45), (-c45, 0, c45), depth=.02, facing=.85)

# ── wood ─────────────────────────────────────────────────────────────────────
TONES = [(0.0, (.030, .0125, .0062)), (.26, (.092, .0370, .0155)), (.52, (.178, .0760, .0310)), (.78, (.285, .1320, .0560)), (1.05, (.390, .2050, .0960))]
def grown(p):
    """The grain runs through the wrist and then down toward the toe, as in every good stock."""
    q = p - O; y = q[:, 1]; z0 = np.interp(y, [-1.6, -.9, -.4, 0, .5], [-.62, -.47, -.345, -.29, -.20]); return y.astype(f32), q[:, 0].astype(f32), (q[:, 2] - .75 * z0).astype(f32)
def crack():
    """It broke at the wrist once, and the split ran back into the butt: one line on each side, never quite straight."""
    rng = np.random.default_rng(7); out = []
    for s in (1, -1):
        y = np.linspace(-.235, -.930, 17); z = -.318 - .165 * ((-.235 - y) / .695) ** 1.15 + rng.normal(size=17) * .0062; P = [g_.flank(a, b, s) + g_.LIFT for a, b in zip(y, z)]; w = np.interp(y, [-.93, -.80, -.235], [.0016, .0034, .0050])
        out += [[*a, *b, c, .0042, 0] for a, b, c in zip(P, P[1:], w)]; i = 9; a = P[i]; b = g_.flank(y[i] - .13, z[i] + .012, s) + g_.LIFT; out.append([*a, *b, .0024, .0028, .012])               # a splinter's line beside it
    return out
CRACK = crack()
def wood(seed, along, dents=46, story=(), light=1.0, hold=.55):
    def f(g, k):
        m, a, x, h = su._wood(g, k, seed, along, TONES, 1.0, 1.0, dents, None, 1.0, (.420, .240, .115), 1.0, 1.0, hold); p, n = g.P[k], g.N[k]; q = p - O; m.c *= light
        fl = nz(V(a * 8.5 + 1.8 * nz(p, 3, 2, seed + 61), x * 2.2, h * 2.2), 1, 3, seed + 62); m.c *= np.exp(np.clip(fl, -.8, .8)[:, None] * A(.26, .34, .40))                                   # bands across the grain that come and go in the light
        worn = S(nz(p, 5, 4, seed + 63) + .5 * g.halo[k], .25, 1.05); m.c = mix(m.c, m.c * A(1.30, 1.34, 1.42) + .008, .55 * worn); m.r = mix(m.r + .05, .60, .5 * worn)                       # the oil has gone there
        if len(story):
            C_ = np.array(story, f32); wide = C_.copy(); wide[:, 6] *= 3.6; s, w = su.strokes(p, n, wide); m.c = mix(m.c, m.c * A(.42, .36, .30), .75 * S(s, .0002, .0030)); s, w = su.strokes(p, n, C_); c = S(s, .0002, .0022); m.h -= s; m.c = mix(m.c, (.012, .007, .004), .92 * c); m.r = mix(m.r, .8, c)          # old glue beside the split, black in it
        su.grime(m, g, k, p, .7, (.024, .013, .007)); return m
    return kind(f, 'walnut', (.150, .062, .026))
brand = mk.Canvas(-.12, .12, -.13, .13); mk.drawing(brand, 'pine', (0, .014), .150, w=.0076, seed=5); brand.stroke([(-.066, -.078), (.066, -.078)], .0085, None, 1, True); on_brand = mk.flat(at(.095, -.790, -.292), RIGHT, up=(0, -.18, .98), depth=.06, facing=.5)
def burnt(m, g, k):
    """The brand: pressed in hot, black at the bottom, a brown breath round it."""
    b = mk.on(brand, on_brand)(g, k); glow = su.soft(g, b, 9 * g.res / 2048, k); v = .85 + .3 * nz(g.P[k], 40, 3, 71); m.c = mix(m.c, m.c * A(.36, .27, .22), .85 * S(glow, .03, .45)); m.c = mix(m.c, (.0085, .0060, .0048), .93 * S(b * v, .22, .55)); m.r = mix(m.r, .82, S(b, .2, .5)); m.h -= (.0034 * S(b * v, .15, .60)).astype(f32)
def pegs(m, g, k):
    """Two pegs over a door: where the fore-end lay on one of them there is a hollow, polished and pale."""
    q = g.P[k] - O; d = np.exp(-((q[:, 1] - 2.420 + .02 * nz(g.P[k], 6, 2, 81)) / .034) ** 2) * S(-g.N[k][:, 2], .35, .90); m.h -= (.0030 * d).astype(f32); m.c = mix(m.c, m.c * 1.55 + .02, .60 * d); m.r = mix(m.r, .34, .6 * d)
def tally():
    P = lambda a, b, h: np.array([-(.1010 + h), 1.930 - a, b]) + g_.LIFT; return [[c[0], c[1], c[2], c[3], c[4], c[5], c[6], c[7], c[8]] for c in mk.cuts(P, (-.13, -.108), 14, .058, .0034, .0036, seed=4)]

# ── leather, wire, cord, plastic ─────────────────────────────────────────────
HIDE = A(.108, .042, .017)
def leather(seed=1, colour=HIDE, dents=0, then=()):
    """Saddle leather: fine pores, creases, dark where it is greasy, pale where it is dry and rubbed."""
    def f(g, k):
        p, n = g.P[k], g.N[k]; m = su.Mat(len(p), colour, 0.0, .56); cl, fine = nz(p, 7, 4, seed), nz(p, 70, 3, seed + 1); f1, _, id_ = su.cells(p, 105, seed + 2); pore = S(.34 - f1, 0, .2); m.c *= (1 + .24 * cl + .09 * fine - .26 * pore)[:, None]; m.h += (.00025 * fine - .0005 * pore).astype(f32)
        fold = 1 - np.abs(nz(p, (9, 5, 9), 3, seed + 3)) * 7; fold = S(fold, .1, 1) * S(nz(p, 4, 2, seed + 4), -.2, .5); m.h -= (.0009 * fold).astype(f32); m.c *= (1 - .38 * fold)[:, None]; w = S(nz(p, 12, 4, seed + 5) + 1.0 * g.halo[k], .30, 1.2); m.c = mix(m.c, np.asarray(colour) * 2.0 + .03, .50 * w); m.r = mix(m.r, .70, .6 * w)
        su.line_wear(m, g, k, seed + 7, 26, np.asarray(colour) * 2.3 + .04, .45); e = S(g.edge[k], .3, .8); m.c = mix(m.c, np.asarray(colour) * 1.9 + .03, .45 * e); dirt(m, g, k, .75, (.014, .008, .005)); [q(m, g, k) for q in then]; return m
    return kind(f, 'polymer', tuple(float(q) for q in colour))
tool_ = mk.Canvas(-.20, .20, -.26, .26)                          # carved flowers, as a saddler does them: on the cuff's left
def _tool():
    """A horseshoe, its open end up so that the luck stays in, a flower in it and leaves round it."""
    c = tool_; t = np.radians(np.linspace(-232, 52, 60)); e = lambda a, r, k: np.c_[r * np.cos(a), k * r * np.sin(a)]; c.stroke(np.r_[e(t, .122, 1.18), e(t[::-1], .078, 1.24), e(t[:1], .122, 1.18)], .0058); [c.dot((.100 * math.cos(a), 1.21 * .100 * math.sin(a)), .0062, 1, True) for a in np.radians((-205, -176, -147, 25, -4, -33))]
    mk.drawing(c, 'flower', (0, .010), .118, w=.0056); [mk.leaf(c, (s * x, y), a if s > 0 else math.pi - a, l, b * s, .0050) for s in (1, -1) for x, y, a, l, b in ((.030, -.176, .15, .086, .5), (.034, -.190, -.45, .066, -.4), (.118, .120, 1.05, .066, .45), (.128, .110, .10, .044, -.4))]; c.dot((0, -.180), .0100, 1, True)
_tool(); on_cuff = mk.flat(at(-.112, -1.130, -.500), LEFT, up=(0, -.22, .97), depth=.06, facing=.35)
def cuffed(m, g, k):
    q = g.P[k] - O; y1, y0 = g_.CUFF; d = np.minimum(y1 - q[:, 1], q[:, 1] - y0); flat_ = np.exp(-((d - .0230) / .0024) ** 2); m.h -= (.0016 * flat_).astype(f32); m.c *= (1 - .5 * flat_)[:, None]
    s = su.frac(q[:, 2] / .0230) - .5; st_ = S(.33 - np.abs(s), 0, .08) * np.exp(-((d - .0135) / .0028) ** 2); m.c = mix(m.c, (.42, .34, .20), .85 * S(st_, .35, .7)); m.h += (.0014 * st_).astype(f32)                       # its stitches, waxed thread
    t = mk.on(tool_, on_cuff)(g, k) * S(d, .030, .036); low = S(su.soft(g, t, 5 * g.res / 2048, k), .06, .40); m.h -= (.0030 * t + .0007 * low).astype(f32); m.c = mix(m.c, m.c * A(.40, .34, .30), .72 * np.maximum(.45 * low, S(t, .15, .6)))
    below = S(-g.N[k][:, 2], .45, .75); la = np.abs(su.frac(q[:, 1] / .0520 + np.abs(q[:, 0]) * 7.0) - .5) * 2; m.c = mix(m.c, (.215, .110, .050), .8 * below * S(la, .62, .74)); m.h += (.0025 * below * S(la, .62, .80)).astype(f32); m.c *= (1 - .6 * below * S(la, .46, .60) * (1 - S(la, .62, .70)))[:, None]           # laced shut under the belly
def wrapped(g, k):
    """Baling wire, thirteen turns, drawn tight and gone dull; rust where the sweat of a hand sat."""
    p, n = g.P[k], g.N[k]; q = p - O; y1, y0 = g_.WIRE; pitch = .0148; a = np.arctan2(q[:, 0], q[:, 2] + .32) / (2 * np.pi); t = (su.frac((q[:, 1] - y0) / pitch + a) - .5) * 2; r = np.sqrt(np.clip(1 - t * t, 0, 1)); m = su.Mat(len(p), (.205, .198, .186), .95, .40); m.h += (.0058 * r).astype(f32); m.c *= (.30 + .85 * r * (1 + .22 * nz(V(a * 30, np.floor((q[:, 1] - y0) / pitch + a) * 3.1, 0), 1, 3, 5)))[:, None]
    u = S(nz(p, 13, 4, 6) + .5 * (1 - r), .30, 1.0); m.c = mix(m.c, (.115, .046, .020), .72 * u); m.m *= 1 - .6 * u; m.r = mix(m.r, .74, u); top_ = S(r, .90, 1.0) * S(nz(p, 9, 3, 7), -.2, .6); m.c = mix(m.c, (.40, .39, .37), .55 * top_); m.r = mix(m.r, .28, .5 * top_); dirt(m, g, k, .5); return m
def tagged(g, k):
    """Yellow plastic that has seen many summers: chalky, scratched, brown in its hole; the marker is still black."""
    p, n = g.P[k], g.N[k]; m = su.Mat(len(p), (.640, .395, .045), 0.0, .48); cl = nz(p, 14, 4, 21); m.c = mix(m.c, (.72, .52, .16), .5 * S(cl, -.2, .8)); m.c = mix(m.c, (.30, .165, .030), .55 * S(nz(p, 22, 4, 22) + .6 * (1 - g.ao2[k]), .30, 1.0)); su.line_wear(m, g, k, 23, 60, (.80, .66, .32), .5, (.01, .05)); su.line_wear(m, g, k, 24, 30, (.12, .08, .03), .5, (.01, .05))
    hole, w, n_ = (np.asarray(v, float) for v in g_.TAG)
    for s in (1, -1): where = mk.flat(hole + g_.LIFT + w * .1020, s * n_, up=-w, depth=.03, facing=.6); su.ink(m, g, k, mk.on(tag, where)(g, k), (.010, .009, .009))
    e = S(g.edge[k], .3, .8); m.c = mix(m.c, (.78, .60, .22), .5 * e); dirt(m, g, k, .6, (.060, .035, .012)); return m
tag = mk.Canvas(-.070, .070, -.070, .070); mk.text(tag, '14', (0, -.0190), .0600, 'brush', middle=True, w=.0072, seed=3); mk.text(tag, 'DAISY', (.001, .0360), .0270, 'brush', middle=True, w=.0032, seed=2, unsteady=.7)
def lead(g, k):
    p = g.P[k]; m = su.Mat(len(p), (.150, .152, .160), .6, .52); m.c *= (1 + .16 * nz(p, 16, 4, 31))[:, None]; m.c = mix(m.c, (.30, .30, .30), .4 * S(g.edge[k], .2, .8)); dirt(m, g, k, .5); return m
def bone(g, k): p = g.P[k]; m = su.Mat(len(p), (.760, .690, .520), 0.0, .34); m.c *= (1 + .08 * nz(p, 50, 3, 41))[:, None]; dirt(m, g, k, .35); return m
def diamond(m, g, k):
    """A small white diamond under the notch, to find it by in bad light."""
    q = g.P[k] - O; d = (np.abs(q[:, 0]) / .0125 + np.abs(q[:, 2] - .1210) / .0190); on = (1 - S(d, .82, 1.02)) * S(-g.N[k][:, 1], .8, .95); m.c = mix(m.c, (.70, .67, .58), .92 * on); m.m *= 1 - on; m.r = mix(m.r, .55, on)
def smoke(m, g, k): q = g.P[k] - O; su.soot(m, g.P[k], .5 * S(q[:, 1] + .02 * nz(g.P[k], 9, 3, 91), g_.MUZZLE - .05, g_.MUZZLE))
def slid(m, g, k):
    """The bolt's flanks, where it has run back and forth in the rails: fine bright lines along it."""
    q = g.P[k] - O; a = S(nz(V(q[:, 1] * 2, q[:, 0] * 160, q[:, 2] * 160), 1, 3, 61), -.1, .7); m.c = mix(m.c, (.62, .605, .575), .45 * a); m.r = mix(m.r, .22, .4 * a)

yellow = lambda seed, **kw: brass(seed, **kw)
screws = polished('blued', .40, seed=9, wear=1.1)
_LT = np.linspace(.345, .735, 400); _LP = __import__('shape').spline(g_.LOOP, t=_LT)
def turns(m, g, k):
    q = g.P[k] - O; from_ = np.empty(len(q), np.int32)
    for i in range(0, len(q), 20000): d = (q[i:i + 20000, 1, None] - _LP[None, :, 0]) ** 2 + (q[i:i + 20000, 2, None] - _LP[None, :, 1]) ** 2; from_[i:i + 20000] = d.argmin(1); 
    c = _LP[from_]; near = S(.052 - np.hypot(q[:, 1] - c[:, 0], q[:, 2] - c[:, 1]), 0, .012) * (np.abs(q[:, 0]) < .062); t = su.frac((_LT[from_] - .345) / .390 * 28 + q[:, 0] * 5.5); w = np.abs(t - .5) * 2; seam = S(w, .74, .97) * near; m.h -= (.0034 * seam).astype(f32); m.c = mix(m.c, m.c * A(.24, .20, .17), .88 * seam); top = (1 - S(w, .05, .55)) * near; m.c = mix(m.c, m.c * 1.35 + .012, .5 * top); m.r = mix(m.r, .44, .5 * top)
LOOKS = dict(receiver=over(yellow(3, handled=[((0, 1.30, -.25), (.16, .30, .07), .9), ((0, .62, -.05), (.12, .10, .10), .7), ((0, 1.45, .08), (.12, .16, .04), .6), ((-.1, 1.05, -.2), (.03, .25, .06), .5)]), rims, mk.cut(left, on_left, .0024), mk.cut(right, on_right, .0022), mk.cut(right2, on_right2, .0022), mk.cut(lot, on_lot, .0020)),
             inside=L('dark', light=3.2), gateedge=brass(5, dirty=.9), breech=L('bright', seed=6, stain=.7), gate=over(blue(7, 1.25, .30, 1.1, 40, handled=[((.1, 1.33, -.118), (.05, .06, .05), .9)])), screw=screws, slot=L('dark'), tang=over(yellow(13, polish=.65, handled=[((0, .10, -.18), (.08, .16, .08), .8)]), mk.cut(number, on_tang, .0020)),
             ringstud=polished('blued', .7, seed=14), saddlering=polished('blued', .8, to=(.34, .33, .315), seed=15), eartag=kind(tagged, 'polymer', (.62, .39, .05)), wire=L('bright', seed=16, light=.55, stain=1.0), carrier=L('bright', seed=17, light=.8, stain=.8), lug=L('bright', seed=18, light=.9), pin=L('blued', seed=19),
             barrel=over(blue(23, muzzle=.75, handled=[((0, 3.35, .0), (.12, .30, .10), .45)]), smoke, mk.cut(maker, on_barrel, .0020)), crown=L('cutout', seed=5), sight=over(blue(27, .85, .25, .8, 14), diamond), elevator=blue(29, .9, .3), blade=blue(31, .8, .3, .7, 8), bead=kind(bone, 'polymer', (.76, .69, .52)),
             tube=blue(33, 1.0, .70, muzzle=.45), plug=blue(35, 1.0, .5, 1.1), band=blue(37, 1.0, .5, 1.1),
             stock=over(wood(11, grown, 50, CRACK), burnt), inlet=L('dark', light=2.0), washer=yellow(41, polish=.8, scratches=10), brassscrew=yellow(43, polish=.8, scratches=10), buttrim=yellow(45, polish=.6), buttplate=yellow(47, polish=.45, scratches=70, handled=[((0, -1.45, -.60), (.10, .10, .22), .7)]), wrap=kind(wrapped, 'bright'),
             cuff=leather(51, then=(cuffed,)), loops=leather(53, HIDE * .92), case=L('brass', seed=55, polish=.75), lead=kind(lead, 'polymer', (.15, .152, .16)), primer=L('copper', seed=57, polish=.8),
             fore=over(wood(29, (0, 1, .02), 44, tally(), 1.08), pegs), cap=yellow(61, polish=.6, handled=[((0, 2.99, -.18), (.12, .08, .05), .7)]), lever=case(63, .50, .92, thumb=((0, .45, -.60), (.08, .16, .08), .6)), lace=leather(65, A(.122, .051, .020), then=(turns,)),
             bolt=over(L('bright', seed=67, light=.95, stain=.35, scratches=50), slid), boltface=L('bright', seed=69, stain=.8), boltcut=L('dark', light=1.6), extractor=polished('blued', .6, seed=71), hammer=case(73, .62), spur=over(case(75, .30, thumb=((0, .46, .11), (.06, .06, .04), .8)), crossed(lambda q, n: S(n[:, 2], .35, .60) * (1 - S(q[:, 1], .500, .512)), .0125)), trigger=polished('blued', .7, seed=77))
f = g_.at
CAMS = {'hero': (f(8.6, 6.4, 3.0), f(0, 1.95, -.24), 62), 'hero_left': (f(-8.6, 6.2, 2.7), f(0, 1.92, -.24), 62), 'right': (f(25, 1.44, .5), f(0, 1.44, -.24), 130), 'left': (f(-25, 1.44, .5), f(0, 1.44, -.24), 130), 'back34': (f(-5.0, -5.2, 2.8), f(0, 1.0, -.20), 50),
  'recr': (f(4.0, .55, .6), f(0, .75, -.25), 70), 'recl': (f(-4.0, .55, .6), f(0, .75, -.25), 70), 'top': (f(-.9, -1.3, 1.7), f(0, .85, -.05), 60), 'topr': (f(1.6, -.6, 1.3), f(0, .85, -.05), 60), 'butt': (f(-2.6, -4.0, .7), f(0, -.95, -.45), 62), 'buttr': (f(3.2, -2.6, .7), f(0, -.85, -.50), 62), 'loop': (f(-2.6, -1.0, -.5), f(0, .15, -.5), 62),
  'nose': (f(1.5, 6.3, .8), f(0, 4.05, 0), 66), 'sight': (f(-.7, .9, .8), f(0, 2.15, .08), 62), 'fore': (f(-3.0, 3.6, .5), f(0, 2.35, -.08), 60), 'under_': (f(1.7, -.9, -2.4), f(0, .8, -.25), 58), 'openr_': (f(6, .6, .5), f(0, .85, -.50), 66), 'openl_': (f(-6, .6, .5), f(0, .85, -.50), 66), 'opent_': (f(-1.6, -1.6, 1.7), f(0, .7, -.10), 60), 'open_': (f(4.9, -2.4, 1.7), f(0, .95, -.50), 56), 'openall_': (f(9.0, 2.2, 2.0), f(0, 1.45, -.42), 60),
  'sidel': (f(-5.0, .8, .2), f(0, 1.05, -.10), 62), 'stockl': (f(-4.2, -.8, .1), f(0, -.75, -.42), 62), 'stockr': (f(4.2, -.8, .1), f(0, -.75, -.42), 62)}
HANDS, ALONE = [(at(0, .05, -.30), .24), (at(0, 2.10, -.12), .34), (at(0, -.55, -.16), .16)], ('Bolt', 'Hammer', 'Lever', 'Trigger', 'Shell')
