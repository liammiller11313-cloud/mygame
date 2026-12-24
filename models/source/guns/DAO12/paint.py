"""paint.py: what every part of the drum shotgun is made of: painted by hand with whatever was in the truck, sand and olive and brown over blue-gray steel, and twenty years of use on top."""
import math, numpy as np, surface as su, marks as mk
import gun as g_
from surface import S, V, nz, mix, f32
L = su.look; LEFT, RIGHT, BACK, FRONT, UP = (-1, 0, 0), (1, 0, 0), (0, -1, 0), (0, 1, 0), (0, 0, 1)
STEEL, PRIMER = np.array((.30, .29, .27), f32), np.array((.042, .026, .019), f32)
lin = lambda *c: tuple(((q / 255. + .055) / 1.055) ** 2.4 if q > 10 else q / 255. / 12.92 for q in c)
SAND, BROWN, PINK, OLIVE, SAGE, BLUE, RUST, TAN, KHAKI, DARKOL = lin(154, 135, 98), lin(82, 72, 62), lin(94, 74, 67), lin(128, 126, 99), lin(124, 127, 105), lin(68, 80, 85), lin(86, 64, 54), lin(128, 104, 82), lin(142, 124, 90), lin(72, 74, 58)
GRIP, GRIP2, FGRIP = lin(86, 71, 61), lin(70, 70, 66), lin(92, 87, 72)
def kind(f, name, colour=None): f.kind, f.colour = name, colour; return f
def over(f0, *then):
    def f(g, k): m = f0(g, k); [q(m, g, k) for q in then]; return m
    return kind(f, getattr(f0, 'kind', 'phosphate'), getattr(f0, 'colour', None))
def blob(p, c, r): return np.exp(-(((p - np.asarray(c, f32)) / np.asarray(r, f32)) ** 2).sum(1))

def painted(c, seed, second=None, along=(0, 1, 0), chips=1.0, wear=1.0, dirt=.7, share=.55, brush=1.0, rubbed=(), scratches=34, bare=1.0, quiet=None):
    """Thick flat paint put on with a brush: its strokes, a second color sprayed thinly over parts of it, places rubbed thin, chips through a brown primer to steel. rubbed: (place, reach, how much)."""
    c = np.asarray(c, f32); second = c * .75 if second is None else np.asarray(second, f32)
    def f(g, k):
        p, n = g.P[k], g.N[k]; m = su.Mat(len(p), c, 0.0, .60); a, x, h = su.frame_of(p, along); line = nz(V(a * 3.2, x * 62, h * 62), 1, 2, seed + 1); wide = nz(V(a * 1.3, x * 17, h * 17), 1, 2, seed + 2); cloud, big, fine = nz(p, 9, 4, seed + 3), nz(p, 2.6, 3, seed + 4), nz(p, 90, 2, seed + 5)
        s = S(big + .45 * cloud, -.10, .75) * share; m.c = mix(m.c, second, s)
        m.c *= (1 + brush * (.075 * line + .055 * wide) + .085 * cloud + .03 * fine)[:, None]; m.h += (.00016 * brush * line + .00020 * wide * brush + .00006 * fine).astype(f32); m.r += (.05 * cloud + .03 * line).astype(f32)
        m.c = mix(m.c, m.c * 1.22 + .012, .55 * S(n[:, 2], .35, .95) * (.6 + .5 * nz(p, 5, 3, seed + 6)))                                 # bleached where the sun stood on it
        m.c = mix(m.c, m.c * [.62, .57, .50], .55 * S(nz(p, 8, 5, seed + 7, gain=.62), .10, .75))                                            # old oil in it, stains
        r = np.zeros(len(p), f32)
        for q, reach, much in rubbed: d = blob(p, q, reach); r = np.maximum(r, d * much)
        r = np.clip(r * (.70 + .55 * nz(p, 34, 4, seed + 8, gain=.6) + .30 * line), 0, 1); m.c = mix(m.c, m.c * 1.30 + .014, .55 * r); m.r = mix(m.r, .42, .7 * r)
        rough_ = nz(p, 34, 4, seed + 9, gain=.62) * .62 + nz(p, 8, 3, seed + 10) * .42; q = rough_ + 4.6 * g.edge[k] * S(g.ao2[k], .35, .75) + 1.3 * g.halo[k] + .55 * r - (1.42 - .30 * wear) + .20 * (chips - 1)
        if quiet: q = q - (1.05 + .9 * nz(p, 13, 3, seed + 15)) * np.exp(-((p[:, 1] - quiet) / .020) ** 2)                                   # a joint between two parts: paint stays in it, only here and there it has gone
        a_, b_ = S(q, -.060, .02), S(q, .26, .52) * bare
        lip = S(q, -.16, -.05) * (1 - a_); m.c = mix(m.c, m.c * 1.25 + .015, .45 * lip)                                                      # the paint's own thick edge round a chip
        m.c = mix(m.c, PRIMER * (1 + .3 * fine)[:, None], .94 * a_); m.r = mix(m.r, .66, a_); m.m = np.maximum(m.m, .45 * a_); m.c = mix(m.c, STEEL * (.85 + .25 * nz(p, 24, 3, seed + 11))[:, None], b_); m.m = np.maximum(m.m, .95 * b_); m.r = mix(m.r, .34, b_); m.h -= (.0010 * a_ + .0003 * b_).astype(f32)
        su.line_wear(m, g, k, seed + 12, scratches, np.minimum(c * 1.6 + .05, .5), .5, (.02, .10)); su.line_wear(m, g, k, seed + 13, scratches // 2, (.05, .04, .032), .60, (.03, .13)); su.rust(m, p, .30 * b_ + .05, seed + 14, 34); su.grime(m, g, k, p, dirt, (.034, .027, .019)); return m
    return kind(f, 'sheet', tuple(float(q) for q in c))

def coat(colour, metal, rough, seed, under=(.40, .40, .39), wear=1.0, grain=1.0, scratches=18, dirt=.55):
    """Dark steel and what holsters do to it."""
    under = np.asarray(under, f32)
    def f(g, k):
        p = g.P[k]; m = su.Mat(len(p), colour, metal, rough); _, _, id_ = su.cells(p, 260, seed + 3); fine, cloud = nz(p, 130, 2, seed + 1), nz(p, 9, 4, seed); m.c *= (1 + .10 * cloud + grain * (.07 * fine + .14 * (id_ - .5)))[:, None]; m.r += (.05 * cloud + .04 * fine).astype(f32); m.h += (grain * (.00007 * (id_ - .5) + .00003 * fine)).astype(f32)
        thin = S(nz(p, 14, 4, seed + 6) + .9 * g.halo[k], .30, 1.30) * wear; m.c = mix(m.c, np.asarray(colour) * 1.8 + .035, .5 * thin); su.line_wear(m, g, k, seed + 7, scratches, (.21, .21, .21), .45, (.012, .06)); e = S(1.10 * g.edge[k] * (.72 + .50 * nz(p, 40, 3, seed + 9) + .40 * nz(p, 7, 2, seed + 10)), .34, .72) * wear
        m.c = mix(m.c, under, .88 * e); m.m = np.maximum(m.m, .97 * e); m.r = mix(m.r, .30, e); su.rust(m, p, .12, seed + 4); su.grime(m, g, k, p, dirt, (.030, .025, .019)); return m
    return kind(f, 'phosphate')

# ── what is pressed, cut and drawn into single parts ─────────────────────────
def lines(d, half, soft=.0022): return 1 - S(np.abs(d), half, half + soft)
def drum_marks(m, g, k):
    """The drum: a pressed bead before each rim, twelve rivets behind it, rub marks where it has been carried and laid down."""
    p, n = g.P[k], g.N[k]; r = np.hypot(p[:, 0], p[:, 2] - g_.AX); out = S(r, g_.RD - .012, g_.RD - .004)
    for y in (g_.D0 + .064, g_.D1 - .064): d = p[:, 1] - y; m.h += (.0045 * np.exp(-(d / .0085) ** 2) * out).astype(f32); q = np.exp(-(d / .0065) ** 2) * out; m.c = mix(m.c, m.c * 1.28 + .010, .6 * q * S(nz(p, 16, 3, 411), -.5, .5)); e = lines(np.abs(d) - .0155, .0012) * out; m.c *= (1 - .45 * e)[:, None]
    a = np.degrees(np.arctan2(p[:, 2] - g_.AX, p[:, 0])); t = (su.frac(a / 30.) - .5) * 30 * math.pi / 180 * g_.RD
    for y in (g_.D0 + .038, g_.D1 - .038): d = np.hypot(t, p[:, 1] - y); q = (1 - S(d, .0085, .0125)) * out; m.h += (.0040 * np.sqrt(np.clip(1 - (d / .0125) ** 2, 0, 1)) * out).astype(f32); w = lines(d - .0145, .0014) * out; m.c *= (1 - .60 * w)[:, None]; b = q * S(nz(p, 28, 3, 412), -.25, .25); m.c = mix(m.c, STEEL * .8, .75 * b); m.m = np.maximum(m.m, .85 * b); m.r = mix(m.r, .36, b)
    # long scuffs round the drum, from the bed of the truck
    s = nz(V(p[:, 1] * 95, a * .030, 0), 1, 2, 413) * .8 + nz(p, 3.5, 3, 414); s = S(s, .62, 1.05) * out; m.c = mix(m.c, m.c * .70, .55 * s); s = S(nz(V(p[:, 1] * 120, a * .045, 5), 1, 2, 415) + .7 * nz(p, 4.2, 3, 416), .72, 1.1) * out; m.c = mix(m.c, m.c * 1.35 + .02, .60 * s); m.r = mix(m.r, .45, .5 * s)
WIN = (.3380, .0300, .0245)
def lid_marks(m, g, k):
    """The lid: twelve wide windows, a shell's red ribbed hull behind each; between them and the axle two pressed rings and twelve spot welds. (Thin windows and a star of ribs looked like the face of a clock.)"""
    p = g.P[k]; r = np.hypot(p[:, 0], p[:, 2] - g_.AX); a = np.degrees(np.arctan2(p[:, 2] - g_.AX, p[:, 0])); t = (su.frac(a / 30. + .5) - .5) * 30 * math.pi / 180 * r; d = np.hypot(t, np.maximum(np.abs(r - WIN[0]) - WIN[1], 0)); w = 1 - S(d, WIN[2] - .001, WIN[2] + .0016); deep = WIN[2] - d
    lip = np.exp(-((d - WIN[2] - .0060) / .0042) ** 2); m.h += (.0032 * lip - .0060 * w).astype(f32); m.c = mix(m.c, m.c * 1.25 + .012, .5 * lip); m.c *= (1 - .45 * lines(d - WIN[2] - .0135, .0010))[:, None]; b = lip * S(nz(p, 26, 3, 417), -.05, .4); m.c = mix(m.c, STEEL * .75, .6 * b); m.m = np.maximum(m.m, .6 * b)
    hull = np.array((.150, .016, .011), f32) * (.42 + .62 * np.sqrt(np.clip(1 - (t / .030) ** 2, 0, 1)) + .16 * np.cos(2 * np.pi * t / .0105))[:, None]; shade = S(deep, .0030, .0115) * (1 - .45 * S(p[:, 2] - g_.AX - r * np.sin(np.radians(np.round(a / 30.) * 30)), -.004, .018)); inner = mix(np.broadcast_to(np.array((.010, .008, .007), f32), hull.shape), hull, .95 * shade)
    m.c = mix(m.c, inner, w); m.r = mix(m.r, .42, w); m.m *= 1 - w
    for R_, hi in ((.262, .0040), (.150, .0036)): q = np.exp(-((r - R_) / .0085) ** 2); m.h += (hi * q).astype(f32); m.c = mix(m.c, m.c * 1.25, .4 * q); m.c *= (1 - .32 * lines(np.abs(r - R_) - .0155, .0010))[:, None]
    t = (su.frac(a / 30.) - .5) * 30 * math.pi / 180 * r; d = np.hypot(t, r - .206); q = 1 - S(d, .0075, .0125); m.h -= (.0030 * q).astype(f32); m.c = mix(m.c, m.c * .62, .7 * q)
def face_marks(m, g, k):
    """The drum's back: worn rings round the twelve chambers."""
    p = g.P[k]; a = math.radians(30) * np.round((np.arctan2(p[:, 2] - g_.AX, p[:, 0])) / math.radians(30)); d = np.hypot(p[:, 0] - g_.RC * np.cos(a), p[:, 2] - g_.AX - g_.RC * np.sin(a)); w = np.exp(-((d - g_.CR - .006) / .006) ** 2); m.c = mix(m.c, STEEL * .75, .70 * w * S(nz(p, 26, 3, 421), -.45, .25)); m.m = np.maximum(m.m, .75 * w * S(nz(p, 26, 3, 421), -.45, .25)); m.r = mix(m.r, .40, .6 * w)
def primer(m, g, k):
    """A shell's foot: the rolled rim, the letters nobody can read, the primer in the middle."""
    p = g.P[k]; a = math.radians(30) * np.round((np.arctan2(p[:, 2] - g_.AX, p[:, 0])) / math.radians(30)); d = np.hypot(p[:, 0] - g_.RC * np.cos(a), p[:, 2] - g_.AX - g_.RC * np.sin(a)); e = lines(d - .0205, .0014); m.c *= (1 - .75 * e)[:, None]; m.h -= (.0018 * e).astype(f32); q = 1 - S(d, .0180, .0195); m.c = mix(m.c, (.50, .42, .28), .8 * q); e = lines(d - .0480, .0014); m.c *= (1 - .45 * e)[:, None]; m.h -= (.0010 * e).astype(f32)
def slots(m, g, k):
    """The jacket: a pressed lip round each cooling slot, soot that came out of them, brown heat at the root, a rolled band behind the cap."""
    p, n = g.P[k], g.N[k]; d = np.full(len(p), 9., f32)
    for a, c in g_.SLOTS: ya, yb = g_.Q(a, 0)[0], g_.Q(c, 0)[0]; w = .0215; d = np.minimum(d, np.hypot(np.maximum(np.maximum(yb + w - p[:, 1], p[:, 1] - (ya - w)), 0), p[:, 2] - (g_.BORE + .030)) - w)
    d = np.where(np.abs(p[:, 0]) > .05, d, 9.); lip = np.exp(-((d - .0065) / .0040) ** 2); m.h += (.0035 * lip).astype(f32); m.c = mix(m.c, STEEL * .8, .60 * lip * S(nz(p, 30, 3, 431), -.5, .3)); m.m = np.maximum(m.m, .6 * lip * S(nz(p, 30, 3, 431), -.5, .3)); m.c *= (1 - .45 * lines(d - .0145, .0018))[:, None]; su.soot(m, p, .42 * np.exp(-np.maximum(d, 0) / .035) * S(nz(p, 12, 4, 432) + .6 * n[:, 2], -.6, .6))
    for y in (2.660, 2.6785): m.h += (.0035 * np.exp(-((p[:, 1] - y) / .0050) ** 2)).astype(f32); m.c *= (1 - .35 * lines(np.abs(p[:, 1] - y) - .0085, .001))[:, None]
def muzzle_soot(m, g, k): p = g.P[k]; su.soot(m, p, .70 * S(p[:, 1], 2.790, 2.845) * (.75 + .5 * nz(p, 14, 4, 441)))
def ridges(z0, z1, step, w, rear, x0=0.0):
    """Grooves across a grip, from its back round both flanks: three texels wide, dirt in them."""
    def f(m, g, k):
        p, n = g.P[k], g.N[k]; u = (p[:, 2] - z0) / step + (p[:, 1] - rear) * .8; d = np.abs(su.frac(u) - .5) * step; e = (p[:, 2] > z0) * (p[:, 2] < z1) * (1 - S(p[:, 1], rear + .10, rear + .135)); c = (1 - S(d, w, w + .004)) * e; m.h -= (.0042 * c).astype(f32); m.c = mix(m.c, m.c * .42, .85 * c); r = np.exp(-((d - w - .006) / .003) ** 2) * e; m.c = mix(m.c, m.c * 1.25, .45 * r)
    return f
def rubbery(c, seed, second, grip_at):
    """Hard molded rubber, brown-gray, gone gray-blue where the sun got at it, greasy where the hand lies."""
    c, second = np.asarray(c, f32), np.asarray(second, f32)
    def f(g, k):
        p, n = g.P[k], g.N[k]; m = su.Mat(len(p), c, 0.0, .72); cl, big, fine = nz(p, 11, 4, seed), nz(p, 3.2, 3, seed + 1), nz(p, 80, 3, seed + 2); f1, _, _ = su.cells(p, 105, seed + 3); peb = S(f1, .15, .75); m.c = mix(m.c, second, .75 * S(big + .4 * cl, -.2, .7)); m.c *= (1 + .11 * cl + .05 * fine + .10 * (.5 - peb))[:, None]; m.h -= (.0007 * peb).astype(f32); m.r += (.06 * cl).astype(f32)
        h = np.clip(blob(p, *grip_at) * (.8 + .5 * nz(p, 9, 3, seed + 4)), 0, 1); m.c = mix(m.c, m.c * .70, .55 * h); m.r = mix(m.r, .46, .7 * h); e = S(g.edge[k] + .6 * g.halo[k] + .3 * nz(p, 30, 3, seed + 5), .42, 1.0); m.c = mix(m.c, m.c * 1.5 + .020, .65 * e); su.line_wear(m, g, k, seed + 6, 22, c * 1.9 + .03, .5); su.grime(m, g, k, p, .8, (.036, .029, .021)); return m
    return kind(f, 'rubber', tuple(float(q) for q in c))
def post_tip(m, g, k):
    """The front post's tip, touched up with pale paint on the side one aims from: dark on dark it was lost on a phone."""
    p, n = g.P[k], g.N[k]; w = S(p[:, 2], g_.AIM - .0290, g_.AIM - .0250) * S(-n[:, 1], .05, .35); m.c = mix(m.c, np.array((.60, .55, .42), f32), .92 * w); m.m *= 1 - w; m.r = mix(m.r, .6, w)
def barrel_mouth(m, g, k):
    """With the drum taken out one looks at the back of the front plate: there the barrel begins, a bright rim and a dark bore."""
    p, n = g.P[k], g.N[k]; e = S(-n[:, 1], .6, .9) * (p[:, 1] < g_.D1 + .025); x, z = p[:, 0], p[:, 2] - g_.BORE; r = np.hypot(x, z); rim = e * S(r, .054, .056) * (1 - S(r, .078, .080)); m.c = mix(m.c, STEEL * (.85 + .3 * nz(V(r * 160, 0 * r, 0 * r), 1, 2, 451))[:, None], rim); m.m = np.maximum(m.m, .95 * rim); m.r = mix(m.r, .34, rim); m.c *= (1 - .55 * e * lines(r - .0815, .0014))[:, None]
    hole = e * (1 - S(r, .054, .056)); m.c = mix(m.c, np.array((.012, .011, .010), f32) + np.array((.060, .056, .050), f32) * (S(-z / .055, .3, 1.) * S(r, .032, .054))[:, None], hole); m.m *= 1 - hole; m.r = mix(m.r, .5, hole); m.h -= (.0060 * hole).astype(f32); su.soot(m, p, .5 * e * np.exp(-np.maximum(r - .08, 0) / .03))
def breech_face(m, g, k):
    """And at the receiver's front: the round steel plate that stands behind the shell, the firing pin's hole in its middle."""
    p, n = g.P[k], g.N[k]; e = S(n[:, 1], .6, .9) * (p[:, 1] > g_.D0 - .075); r = np.hypot(p[:, 0], p[:, 2] - g_.BORE); d = e * (1 - S(r, .083, .085)); m.c = mix(m.c, STEEL * (.62 + .25 * nz(V(r * 150, 0 * r, 0 * r), 1, 2, 455) + .10 * nz(p, 20, 3, 456))[:, None], d); m.m = np.maximum(m.m, .95 * d); m.r = mix(m.r, .36, d); q = e * np.maximum(lines(r - .086, .0018), 1 - S(r, .0085, .0105)); m.c *= (1 - .88 * q)[:, None]; m.h -= (.0030 * q).astype(f32); su.soot(m, p, .40 * d * S(.05 - r, -.02, .05))
def pad_lines(m, g, k):
    p, n = g.P[k], g.N[k]; b = S(-n[:, 1], .5, .85); c = (1 - S(su.near(p[:, 2], .034), .0045, .0080)) * b * (np.abs(p[:, 0]) < .078) * (np.abs(p[:, 2] - .08) < .29); m.h -= (.0050 * c).astype(f32); m.c = mix(m.c, (.055, .048, .038), .55 * c)
cv = mk.Canvas(-.12, .12, -.04, .04); mk.text(cv, '12 GA', (0, 0), .0400, 'stamp', middle=True, w=.0050)
onb = [mk.flat((s * .172, (g_.Q(587, 0)[0] + g_.Q(683, 0)[0]) / 2, g_.Q(0, 117)[1]), (s, 0, 0)) for s in (-1, 1)]
def stamp(m, g, k):
    for w in onb: mk.cut(cv, w, .0016)(m, g, k)
def loopsteel(g, k): return su.brass(g, k, 471, polish=.35, dirt=.9)

hands = [((0, .30, .63), (.10, .30, .03), .5), ((0, -.75, .33), (.10, .5, .02), .5)]
P = painted
LOOKS = dict(
    receiver=over(P(BLUE, 11, lin(84, 92, 92), wear=1.15, quiet=.0815, rubbed=hands), breech_face), rear=P(RUST, 21, lin(70, 62, 56), wear=1.25, quiet=.0815, rubbed=[((0, -.12, .55), (.14, .08, .05), .8)]), plate=P(BLUE, 31, chips=1.6, wear=1.3), bridge=over(P(TAN, 41, lin(112, 100, 80), wear=1.15, along=(0, 1, 0)), stamp), washer=coat((.060, .068, .062), .75, .48, 51, wear=1.3), screw=coat((.046, .054, .050), .80, .44, 61, wear=1.5),
    boss=over(P(BROWN, 71, lin(88, 82, 66), wear=1.1), barrel_mouth), arm=P(BROWN, 81, lin(96, 88, 68), wear=1.2), keyhub=P(KHAKI, 91, wear=1.2), key=P(lin(82, 70, 56), 101, wear=1.6, chips=1.5), keybar=P(SAND, 111, wear=1.4), hanger=P(BLUE, 121, wear=1.0), pin=coat((.055, .058, .056), .85, .42, 131, wear=1.4), housing=P(BLUE, 141, wear=1.1), guard=coat((.075, .088, .098), .80, .40, 151, wear=1.5),
    barrel=coat((.056, .054, .052), .90, .45, 161, wear=.12), jacket=over(P(BROWN, 171, lin(84, 86, 76), wear=1.05, share=.75, rubbed=[((0, 2.45, .52), (.08, .25, .03), .7)]), slots), slotwall=coat((.060, .055, .050), .5, .6, 181, wear=.25), inside=L('dark', light=1.6), cap=over(P(PINK, 191, lin(80, 68, 62), wear=1.4, chips=1.2), muzzle_soot), crown=over(L('cutout', seed=201), muzzle_soot),
    clamp=P(OLIVE, 211, lin(90, 84, 68), wear=1.25), frontgrip=over(rubbery(FGRIP, 221, lin(104, 98, 80), ((0, 1.95, .05), (.2, .2, .2))), ridges(-.150, .205, .0335, .0050, 1.800)), grip=over(rubbery(GRIP, 231, GRIP2, ((0, 0, .02), (.2, .2, .2))), ridges(-.330, -.010, .0385, .0055, -.180)), button=P(TAN, 241, wear=1.2),
    sidearm=P(SAGE, 251, lin(140, 130, 96), wear=1.2, share=.45, rubbed=[((0, .30, .60), (.3, .15, .06), .6)]), loop=kind(loopsteel, 'brass'), clip=coat((.040, .040, .036), .75, .48, 261, wear=1.2), bar=P(lin(160, 156, 122), 271, lin(130, 136, 114), wear=1.05, rubbed=hands), lowbar=P(lin(148, 143, 110), 281, lin(112, 108, 84), wear=1.1), panel=P(KHAKI, 291, lin(128, 124, 92), wear=1.1, along=(0, 1, 0)),
    tape=L('tape', colour=lin(224, 198, 154), seed=301, rub_=.35, thread=.0135), butt=P(DARKOL, 311, lin(92, 88, 66), wear=1.2, along=(0, 0, 1)), hollow=L('dark', light=1.3), pad=over(L('rubber', seed=321, colour=(.0200, .0195, .0185), wear=1.2), pad_lines),
    rail=P(lin(128, 122, 104), 331, wear=1.3), sight=coat((.0270, .0250, .0235), .55, .56, 341, wear=1.0, grain=1.5), sightin=coat((.020, .019, .018), .5, .68, 351, wear=.5), post=over(coat((.030, .029, .028), .5, .6, 361, wear=.6), post_tip), knob=coat((.050, .048, .046), .8, .45, 371, wear=1.4),
    drum=over(P(SAND, 381, lin(166, 142, 96), wear=1.15, share=.6, along=(1, 0, 0), rubbed=[((-.30, .80, .42), (.20, .30, .12), .7), ((.30, .80, .42), (.20, .30, .12), .5)], scratches=30), drum_marks), lid=over(P(SAND, 391, lin(132, 122, 92), wear=1.1, share=.7, along=(0, 0, 1)), lid_marks), drumface=over(P(lin(140, 122, 88), 401, wear=1.0, dirt=1.0, along=(0, 0, 1)), face_marks), drumhub=P(lin(134, 118, 86), 405, wear=1.1),
    chamber=L('dark', light=1.6), brass=over(L('brass', seed=421, polish=.85, dirt=.5), primer), trigger=coat((.022, .021, .020), .6, .42, 431, wear=1.3))
HANDS = [((0, 0, -.03), .19), ((0, 1.96, .05), .22)]
ALONE = ('Mag', 'Trigger')
CAMS = {'close': ((-1.9, -2.2, 1.55), (0, .40, .32), 62), 'hero': ((4.6, 6.9, 2.5), (0, .62, .16), 72), 'right': ((9.4, .56, .30), (0, .56, .20), 70), 'left': ((-9.4, .56, .30), (0, .56, .20), 70), 'back34': ((-3.4, -4.3, 2.6), (0, .35, .2), 60), 'drumfront': ((2.2, 3.6, .8), (0, .95, .22), 80), 'drumback': ((-1.9, -2.2, 1.55), (0, .40, .32), 62), 'mside': ((9.4, .7, 0), (0, .7, -.1), 60), 'mbelow': ((3.4, 2.6, -3.0), (0, .5, 0), 62), 'stockl': ((-2.6, -2.5, 1.3), (0, -.75, .15), 62), 'top': ((-.6, -2.2, 2.6), (0, .5, .5), 60)}
