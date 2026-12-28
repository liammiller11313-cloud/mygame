"""paint.py: what every part of the MAC-10 is made of and what its years did to it: gray phosphate rubbed down to steel at every corner, welds nobody ground flat, a mended stock, a mended strap.
Colors linear, heights in studs. Whose it was: a strip of paper tape with a reminder in felt pen (LET GO AT 3: it empties itself in two seconds), and nail polish on the front post, to find it in the dark."""
import math, numpy as np, surface as su, marks as mk, gun
from surface import S, V, nz, mix
from gun import A, WU, WL, ZB, ZT, SEAM, B, MUZ, BREECH, Y0, Y1, SY, PY, AIM, KY, KR, WX, WY, WD, WZ, PORT, MAGLOW, SEL, HING, TAPE, ID, TH
L = su.look; f32 = np.float32; LEFT, RIGHT, UP, DOWN, BACK, FRONT = (-1, 0, 0), (1, 0, 0), (0, 0, 1), (0, 0, -1), (0, -1, 0), (0, 1, 0)
STEEL, BLACK, OLIVE, POLISH = (.430, .420, .395), (.011, .010, .0095), (.150, .135, .072), (.560, .050, .045)
HANDS = [((0, -.02, -.02), .185), ((0, .80, -.08), .15), ((0, KY, .64), .07)]; ALONE = ('Bolt', 'Mag', 'Trigger', 'Strap', 'Barrel')

def tell(f, kind, colour=None): f.kind, f.colour = kind, colour; return f
def blob(p, c, r): return np.exp(-(((p - np.asarray(c, f32)) / np.asarray(r, f32)) ** 2).sum(1))
def to_line(p, a, b): a, b = A(*a).astype(f32), A(*b).astype(f32); d = b - a; t = np.clip((p - a) @ d / (d @ d), 0, 1); return np.linalg.norm(p - a - t[:, None] * d, axis=1)

# ── the sheet steel ──────────────────────────────────────────────────────────
# where it was welded: beside each seam the steel has run through its colors, and there the gray never took well
X, ZW = WU - .020, ZT - .020
SEAMS = [((-X, Y1, SEAM + .02), (-X, Y1, ZW)), ((X, Y1, SEAM + .02), (X, Y1, ZW)), ((-X, Y1, ZW), (X, Y1, ZW)), ((-X, Y0, SEAM + .02), (-X, Y0, ZW)), ((X, Y0, SEAM + .02), (X, Y0, ZW)), ((-.085, SY, ZT), (.085, SY, ZT)), ((-.088, SY, ZT), (-.088, SY + .115, ZT)), ((.088, SY, ZT), (.088, SY + .115, ZT)),
         ((-.062, .672, ZT), (-.062, .798, ZT)), ((.062, .672, ZT), (.062, .798, ZT)), ((-.07, WY + WD, ZB), (.07, WY + WD, ZB)), ((-WX, .12, ZB), (-WX, -.05, ZB)), ((WX, .12, ZB), (WX, -.05, ZB)), ((-.076, .79, ZB), (-.075, .79, ZB)), ((.075, .79, ZB), (.076, .79, ZB))]
def heat(m, p, seed=7):
    d = np.min([to_line(p, *q) for q in SEAMS], 0) + .013 * nz(p, 13, 3, seed) + .004 * nz(p, 50, 2, seed + 1); a = 1 - S(d, .012, .050); u = np.clip(.45 + .8 * nz(p, 6, 2, seed + 2), 0, 1); m.c = mix(m.c, (.150, .092, .048), .55 * u * a * S(d, .016, .024)); m.c = mix(m.c, (.060, .070, .110), .50 * u * (1 - S(np.abs(d - .034), .004, .014))); m.c = mix(m.c, (.215, .205, .190), .60 * (1 - S(d, .008, .018))); m.r = mix(m.r, .42, .5 * a)
# the folds: round, so the renderer sees no edge there, and hands, holsters and shelves have found them all the same
FOLDS = [((s * (WU - .010), Y0, ZT - .010), (s * (WU - .010), Y1, ZT - .010)) for s in (1, -1)] + [((s * (WL - .008), Y0, ZB + .008), (s * (WL - .008), Y1, ZB + .008)) for s in (1, -1)] + [((s * (WX - .007), WY + t * (WD - .007), WZ), (s * (WX - .007), WY + t * (WD - .007), ZB)) for s in (1, -1) for t in (1, -1)]
def folds(p, seed):
    d = np.min([to_line(p, *q) for q in FOLDS], 0); w = .55 + .75 * nz(p, (9, 5, 9), 4, seed, gain=.6) + .30 * nz(p, 45, 3, seed + 1); return S(.0215 + .010 * w - d, .0, .0085) * S(w, .12, .62)
RUBBED = [((0, Y1, ZT), (.26, .05, .05), .95), ((0, Y0, ZT), (.26, .05, .05), .75), ((WU, .17, .43), (.05, .20, .085), .55), ((0, KY - .2, ZT), (.05, .30, .03), .60), ((0, .02, -.02), (.20, .24, .16), .70), ((0, .03, WZ), (.20, .24, .035), .80), ((0, .60, ZB), (.22, .32, .035), .70), ((-WU, .55, .52), (.03, .30, .04), .5), ((WU, .62, ZB + .05), (.03, .22, .05), .45)]
def sheet(colour, seed, wear=1.0, dirt=.6, scratches=34, rub=1.0, along=(0, 1, 0), welded=True, corner=1.0, patch=1.0):
    """Gray phosphate on folded sheet: a crystal grain, faintly wavy where the press let it go; thin and silky where hands and slings pass; steel at the corners, in patches and not as a drawn line; a breath of rust where it was left wet."""
    def f(g, k):
        p, n = g.P[k], g.N[k]; m = su.Mat(len(p), colour, .90, .56); _, _, id_ = su.cells(p, 250, seed + 3); fine, cloud, big = nz(p, 130, 2, seed + 1), nz(p, 12, 4, seed), nz(p, 3.4, 3, seed + 2); c0 = np.asarray(colour, f32)
        m.c *= (1 + .10 * cloud + .11 * big + .08 * fine + .17 * (id_ - .5))[:, None]; m.c *= mix(np.array([1, 1, 1], f32), np.array([1.10, 1.02, .88], f32), S(nz(p, 5, 3, seed + 12), .05, .9)); m.r += (.05 * cloud + .04 * fine).astype(f32); m.h += (.00008 * (id_ - .5) + .00010 * nz(p, (9, 5, 9), 2, seed + 13)).astype(f32)
        if welded: heat(m, p)
        thin = S(nz(p, (15, 9, 15), 4, seed + 6) + 1.0 * g.halo[k], .30, 1.25) * wear; m.c = mix(m.c, c0 * 1.75 + .028, .55 * thin); m.r = mix(m.r, .42, .5 * thin)
        for c, r, q in RUBBED if rub else []: d = blob(p, c, r); a = np.clip(d * (.55 + .60 * nz(p, 34, 4, seed + 11, gain=.6)) + .75 * g.halo[k] * d, 0, 1) * q * rub; m.c = mix(m.c, np.asarray(STEEL) * .62, a); m.r = mix(m.r, .31, .8 * a)
        su.line_wear(m, g, k, seed + 7, scratches, (.30, .295, .28), .55, (.015, .10)); su.line_wear(m, g, k, seed + 8, int(scratches * .5), (.25, .245, .235), .45, (.05, .22), along)
        e = S(1.25 * g.edge[k] * (.70 + .62 * nz(p, 38, 3, seed + 9) + .55 * nz(p, 7, 2, seed + 10)) + .30 * g.halo[k] * S(nz(p, 9, 3, seed + 14), 0, .8), .26, .66) * wear * corner; m.c = mix(m.c, STEEL, .94 * np.clip(e, 0, 1)); m.r = mix(m.r, .28, e); m.m = np.maximum(m.m, e)
        if rub: a = folds(p, seed + 20) * .86 * rub; m.c = mix(m.c, A(*STEEL) * .90, a); m.r = mix(m.r, .27, a); m.m = np.maximum(m.m, a)
        # flakes: where it was knocked, the gray is through in one spot, mostly beside an edge
        q = nz(p, 48, 4, seed + 15, gain=.66) + 1.3 * g.halo[k] + .35 * nz(p, 5, 2, seed + 16); a = S(q, 1.16, 1.24) * patch; m.c = mix(m.c, np.asarray(STEEL) * .85, .85 * a); m.r = mix(m.r, .34, a); m.h -= (.0004 * a).astype(f32)
        su.rust(m, p, .30, seed + 4, 19); su.grime(m, g, k, p, dirt, (.026, .021, .016)); return m
    return tell(f, 'phosphate')
def over(f0, *then):
    def f(g, k):
        m = f0(g, k); [q(m, g, k) for q in then]; return m
    return tell(f, getattr(f0, 'kind', 'phosphate'), getattr(f0, 'colour', None))
def dull(f0, much=.35):
    """A small thing is all edge to the renderer; its edges count only so much."""
    def f(g, k): e, h = g.edge[k].copy(), g.halo[k].copy(); g.edge[k], g.halo[k] = e * much, h * much; m = f0(g, k); g.edge[k], g.halo[k] = e, h; return m
    return tell(f, getattr(f0, 'kind', 'phosphate'), getattr(f0, 'colour', None))
def sooty(where, much=.8, seed=5): return lambda m, g, k: su.soot(m, g.P[k], where(g.P[k]) * much * (.55 + .6 * nz(g.P[k], 15, 4, seed)))
def scratched(cv, where, to=(.50, .49, .46), deep=.0016):
    """Cut through the gray with the point of a knife: bare steel, not black."""
    def f(m, g, k): q = mk.on(cv, where)(g, k); a = S(q, .15, .55); m.c = mix(m.c, to, .92 * a); m.r = mix(m.r, .30, a); m.h -= (deep * q).astype(f32); m.m = np.maximum(m.m, a)
    return f

# ── what is written on it ────────────────────────────────────────────────────
def words(items, where, filled=(.42, .41, .37), worn=.55, deep=.0024, size=(1.2, .3), seed=1):
    cv = mk.Canvas(-size[0] / 2, size[0] / 2, -size[1] / 2, size[1] / 2)
    for i, (t, at, h) in enumerate(items): mk.text(cv, t, at, h, middle=True, w=h * .088, seed=seed + i, unsteady=.9)
    return mk.cut(cv, where, deep, .14, filled, worn)
left = lambda y, z, w=WU: mk.flat((-w, y, z), LEFT); right = lambda y, z, w=WU: mk.flat((w, y, z), RIGHT)
MAKER = words([('NORTH 4 WORKS', (0, .0520), .0370), ('SMG CAL .45', (0, 0), .0320), ('LOT 0610', (0, -.0500), .0320)], left(.340, .4360), seed=3)
PROOF = mk.Canvas(-.06, .06, -.05, .05); mk.drawing(PROOF, 'anchor', (0, 0), .052, .0036)
SERIAL = words([('417', (0, 0), .0360)], right(.560, .4350), seed=9)
LEVER = words([('ONE', (-.0980, .0000), .0290), ('ALL', (.1900, .0030), .0290)], left(SEL[0], SEL[1], WL), filled=(.62, .60, .54), worn=.25, size=(.6, .2), seed=14)
TALLY = mk.Canvas(-.09, .09, -.14, .14); [TALLY.stroke([(-.052 + i * .0165 + e, .036), (-.055 + i * .0165 - e, -.008 + e)], .0030, .0016, 1, True) for i, e in enumerate((.001, -.001, .002, 0))]; TALLY.stroke([(-.066, .002), (.012, .030)], .0030, .0014, 1, True); [TALLY.stroke([(.026 + i * .017, .034), (.024 + i * .017, -.006 - e)], .0030, .0016, 1, True) for i, e in enumerate((.002, -.003))]

upper = over(sheet((.082, .086, .084), 3), MAKER, SERIAL, mk.cut(PROOF, left(.7450, .4400), .0022, .14), sooty(lambda p: S(p[:, 1], .74, Y1) * S(np.abs(p[:, 2] - B), .20, .05), .42, 5), sooty(lambda p: (p[:, 0] > .10) * blob(p, (WU, PORT[0] - .02, .44), (.1, .075, .055)), .55, 8))
lower = over(sheet((.066, .070, .072), 23, 1.05, .7), LEVER, words([('N4-12', (0, 0), .0290)], right(.0950, .2460, WL), seed=26, worn=.4))
well = over(sheet((.070, .074, .074), 43, 1.1, .6, 40, along=(0, 0, 1)), scratched(TALLY, mk.flat((WX, .0350, -.2250), RIGHT)))
plate = over(sheet((.074, .077, .076), 63, .9, .9, 20), sooty(lambda p: S(p[:, 1], .7, .8) * (1 - S(np.hypot(p[:, 0], p[:, 2] - B), .07, .20)), .85, 9))
def weld(g, k):
    """Gray and brown drops, never ground: each ends in a small ridge."""
    p = g.P[k]; m = su.Mat(len(p), (.200, .188, .170), .95, .42); c = nz(p, 24, 3, 71); m.c = mix(m.c, (.110, .076, .050), .6 * S(c, -.1, .8)); m.c = mix(m.c, (.080, .090, .130), .45 * S(nz(p, 17, 3, 72), .1, .9)); m.h += .0006 * nz(p, 90, 2, 73); m.r += .07 * c; m.c = mix(m.c, STEEL, .55 * S(g.edge[k], .45, .9)); su.rust(m, p, .5, 74, 30); su.grime(m, g, k, p, .9); return m
tell(weld, 'bright')

# ── the rest of the body ─────────────────────────────────────────────────────
def backstrap(g, k):
    p, n = g.P[k], g.N[k]; m = su.polymer(g, k, 81, (.030, .029, .028), 1.0, .55, 1.0, 26); w = S(-n[:, 1], .10, .40) * S(p[:, 2], -.2900, -.2820) * (1 - S(p[:, 2], .0980, .1060)) * (1 - S(np.abs(p[:, 0]), .0780, .0830)); t = np.abs(su.frac(p[:, 2] / .0230) - .5) * 2; low = S(t, .52, .84) * w
    m.h -= (.0062 * low).astype(f32); m.c *= (1 - .72 * low)[:, None]; m.r = mix(m.r, .75, .7 * low); top = (1 - S(t, .12, .5)) * w; m.c = mix(m.c, (.070, .067, .063), .55 * top * (.6 + .5 * nz(p, 14, 3, 82))); return m
tell(backstrap, 'polymer', (.030, .029, .028))
def label(g, k):
    """Paper tape, yellowed: fine wrinkles across it, gray where a sleeve has gone over it, lifted and dirty at the torn ends."""
    p = g.P[k]; y, z = p[:, 1], p[:, 2]; m = su.Mat(len(p), (.560, .490, .325), 0, .74); wr = nz(V(y * 175, z * 9, 0), 1, 3, 91); big = nz(p, 8, 4, 92); m.c *= (1 + .07 * wr + .13 * big)[:, None]; m.h += (.00055 * wr).astype(f32); y0, y1, z0, z1 = TAPE; d = np.minimum(np.minimum(y - y0, y1 - y), np.minimum(z - z0, z1 - z) * 1.6) + .008 * nz(p, 30, 3, 93); m.c = mix(m.c, (.155, .115, .068), .72 * (1 - S(d, .000, .020))); a = S(nz(p, (10, 5, 10), 4, 94), .10, .95); m.c = mix(m.c, (.250, .205, .135), .55 * a)
    su.ink(m, g, k, mk.on(PEN, mk.flat((-WU - .002, (y0 + y1) / 2, (z0 + z1) / 2), LEFT))(g, k), (.012, .013, .024)); s = S(nz(p, 21, 4, 95, gain=.6), .75, 1.05); m.c = mix(m.c, (.60, .54, .40), .55 * s); return m
PEN = mk.Canvas(-.24, .24, -.06, .06); mk.text(PEN, 'LET GO AT 3', (0, .0010), .0400, hand='brush', middle=True, w=.0040, turn=-1.6, seed=8, unsteady=1.1); PEN.stroke([(.150, -.0290), (.188, -.0265)], .0032, .0026, 1, True)
tell(label, 'polymer', (.56, .49, .325))
def idplate(g, k):
    """Etched aluminum: the ground black, the writing and a rim bright."""
    p, n = g.P[k], g.N[k]; m = su.stainless(g, k, 101, .72, 1.0, .5, 30); q = S(n[:, 0], .7, .9); u, v = p[:, 1] - ID[0], p[:, 2] - ID[1]; inner = (1 - S(np.maximum(np.abs(u) - .1230, np.abs(v) - .0410), -.0018, .0010)) * q; w = mk.on(IDTEXT, mk.flat((WU + .004, *ID), RIGHT))(g, k); hole = [np.hypot(u - a * .1230, v - c * .0410) for a in (-1, 1) for c in (-1, 1)]; inner = inner * S(np.min(hole, 0), .0085, .0110)
    worn = S(nz(p, (16, 9, 16), 4, 102) + .8 * g.halo[k], .45, 1.0); a = inner * (1 - S(w, .30, .65)) * (1 - .55 * worn); m.c = mix(m.c, (.016, .016, .018), .95 * a); m.m *= 1 - .7 * a; m.r = mix(m.r, .55, a); m.h -= (.0012 * a).astype(f32); d = 1 - S(np.hypot(u - .1230, v + .0410), .0048, .0062); m.c = mix(m.c, BLACK, d * q); m.r = mix(m.r, .8, d * q); return m          # the pin that is gone leaves a hole
IDTEXT = mk.Canvas(-.14, .14, -.05, .05); mk.text(IDTEXT, 'NORTH 4', (-.0330, .0200), .0265, middle=True, w=.0027, unsteady=.1); mk.text(IDTEXT, 'NO 0417', (0, -.0200), .0265, middle=True, w=.0027, unsteady=.4, seed=4); mk.drawing(IDTEXT, 'house', (.0700, .0200), .0290, .0024)
tell(idplate, 'stainless')
def post(g, k):
    """Nail polish, put on thick and chipped at its top."""
    p = g.P[k]; m = su.phosphate(g, k, 111, 1.0, .6); z = p[:, 2]; a = S(z + .004 * nz(p, 60, 2, 112), .6240, .6280) * (1 - S(nz(p, 60, 3, 113), .80, .95)); m.c = mix(m.c, POLISH, a); m.m *= 1 - a; m.r = mix(m.r, .22, a); m.h += (.0009 * a).astype(f32); return m
tell(post, 'polymer', POLISH)

# ── barrel, bolt, magazine ───────────────────────────────────────────────────
def scorched(m, p, q=.6): a = S(p[:, 1] + .03 * nz(p, 9, 3, 121), .93, MUZ) * q; m.c = mix(m.c, su.ramp(p[:, 1], [(.93, (.20, .19, .17)), (1.00, (.22, .16, .095)), (1.05, (.135, .085, .100)), (1.09, (.075, .085, .130))]), a)
def thread(g, k):
    p, n = g.P[k], g.N[k]; r = np.hypot(p[:, 0], p[:, 2] - B); m = su.bright(g, k, 123, .50, .6, .5, 20, stain=.8); c = S(r, .0635, .0690); wear_ = .5 + .55 * nz(p, 13, 3, 124); m.c = mix(m.c, BLACK, .86 * (1 - S(r, .0625, .0665))); m.c = mix(m.c, (.46, .445, .41), .60 * c * np.clip(wear_, 0, 1)); m.r = mix(m.r, .30, c); scorched(m, p, .45); return m
tell(thread, 'bright')
def gray(m, much=.62):
    """Blue that the years have taken the blue out of."""
    m.c = mix(m.c, np.repeat(m.c.mean(1, keepdims=True), 3, 1) * A(1.03, 1.0, .97), much)
def barrel(g, k):
    p = g.P[k]; m = su.blued(g, k, 127, 1.6, 1.1, .6, 30); gray(m); scorched(m, p, .8)
    a = 1 - S(p[:, 1], .50, .60); m.c = mix(m.c, A(*STEEL) * (.92 + .10 * nz(p, (30, 4, 30), 3, 128))[:, None], a * .85); m.r = mix(m.r, .30, a); m.m = np.maximum(m.m, a)          # inside the receiver nobody ever blued it: the open port shows bright steel
    su.soot(m, p, S(p[:, 1], MUZ - .03, MUZ + .004) * .7); return m
tell(barrel, 'blued')
collar = over(sheet((.055, .057, .060), 131, 1.0, .9, 10, 0, welded=False), sooty(lambda p: np.ones(len(p)), .25, 13))
crown = over(L('cutout', seed=133), lambda m, g, k: scorched(m, g.P[k], .7), sooty(lambda p: S(.050 - np.hypot(p[:, 0], p[:, 2] - B), -.004, .010), .8, 14))
def knob(g, k):
    """Fluted for wet fingers, all its crests bright; its top polished by thumbs."""
    p, n = g.P[k], g.N[k]; d = p[:, :2] - np.array([0, KY], f32); r = np.hypot(*d.T); m = su.blued(g, k, 141, 1.4, 1.25, .5, 30); gray(m, .7); a = np.arctan2(d[:, 1], d[:, 0]) * KR; w = S(1 - np.abs(n[:, 2]), .55, .8) * S(p[:, 2], .5830, .5860) * (1 - S(p[:, 2], .6620, .6650)) * S(r, KR - .006, KR - .003); t = np.abs(su.frac(a / (2 * math.pi * KR / 30)) - .5) * 2; low = S(t, .55, .9) * w; m.h -= (.0044 * low).astype(f32)
    m.c = mix(m.c, BLACK, .75 * low); m.c = mix(m.c, STEEL, .62 * (1 - S(t, .25, .55)) * w * np.clip(.65 + .6 * nz(p, 20, 3, 142), 0, 1)); q = S(n[:, 2], .7, .9) * S(p[:, 2], .66, .67); m.c = mix(m.c, STEEL, .55 * q * np.clip(.6 + .7 * nz(p, 18, 3, 143), 0, 1)); m.r = mix(m.r, .26, .5 * q); return m
tell(knob, 'blued')
bolt = over(L('bright', seed=151, light=.92, stain=.55, dirt=.7, scratches=60, wear=1.1), sooty(lambda p: S(p[:, 1], .10, BREECH), .45, 15))
def mag(g, k):
    """Once blue, now gray along both sides where the well has drawn it a hundred times; brass behind seven round windows, every ten counted."""
    p, n = g.P[k], g.N[k]; m = su.blued(g, k, 161, 1.9, 1.15, .7, 44, (0, 0, 1), .45); gray(m, .60); w = S(np.abs(n[:, 0]), .7, .9); z = p[:, 2]; run = nz(V(p[:, 1] * 95, z * 3.0, p[:, 0] * 95), 1, 3, 162); a = S(run + .45 * nz(p, 7, 3, 163), .10, .85) * (1 - S(z, WZ - .02, WZ + .05) * .3) * S(z, MAGLOW + .02, -.55); m.c = mix(m.c, (.205, .200, .190), .62 * a); m.r = mix(m.r, .33, .6 * a)
    for i in range(6): c = -.455 - i * .092; d = np.hypot(p[:, 1] - WY + .0250, z - c); hole = S(.0140 - d, 0, .0022) * w; b = S(.0115 - d, 0, .0030) * w; m.c = mix(m.c, BLACK, hole); m.c = mix(m.c, A(.62, .40, .14) * (.40 + .60 * S(d, .0005, .0100))[:, None], b); m.h -= (.0030 * hole).astype(f32); m.r = mix(m.r, .28, hole)
    q = np.maximum(mk.on(COUNT, mk.flat((.077, WY + .0200, -.685), RIGHT))(g, k), mk.on(COUNT, mk.flat((-.077, WY + .0200, -.685), LEFT))(g, k)); su.engrave(m, g, k, q, .0020, .1); su.fill(m, g, k, q, (.50, .48, .42), .45); return m
COUNT = mk.Canvas(-.10, .10, -.30, .30); [mk.text(COUNT, t, (0, .230 - i * .092), .0300, middle=True, w=.0030, unsteady=.5, seed=i) for i, t in ((1, '10'), (3, '20'), (5, '30'))]
tell(mag, 'blued')

# ── stock and strap ──────────────────────────────────────────────────────────
rod = tell(lambda g, k: su.sheet(g, k, 171, (.030, .031, .033), 1.0, .6, .75, 30, (.060, .050, .042)), 'sheet', (.030, .031, .033))
def braze(g, k): m = su.brass(g, k, 175, .35, .8); p = g.P[k]; m.h += .0022 * nz(p, 45, 3, 176); m.c = mix(m.c, (.12, .075, .05), .5 * S(nz(p, 20, 3, 177), .0, .8)); return m
tell(braze, 'brass')
def canvas(second=False):
    """Olive webbing: a fine weave, faded where it is bent, dark where a hand holds it, two rows of stitches along its edges."""
    def f(g, k):
        p = g.P[k]; m = su.tape(g, k, 183 if second else 181, OLIVE, .42, .0098); hd = np.clip(blob(p, (0, .80, -.10), (.2, .2, .10)) * (.7 + .6 * nz(p, 12, 4, 182)), 0, 1); m.c = mix(m.c, A(*OLIVE) * .42, .45 * hd); x = np.abs(p[:, 0]); v = g.M[k, 1]
        s = (1 - S(np.abs(x - .0470), .0018, .0034)) * S(np.abs(su.frac(v / .0150) - .5) * 2, .30, .42) if not second else 0 * x; m.c = mix(m.c, (.225, .205, .125), .8 * s); m.h += (.0010 * s - .0006 * (1 - S(np.abs(x - .0470), .003, .006))).astype(f32)
        if second: q = mk.on(SEWN, mk.flat((0, .880, -.105), FRONT, depth=.06, facing=.3))(g, k); a = S(q, .2, .6); m.c = mix(m.c, (.62, .200, .030), .95 * a); m.r = mix(m.r, .6, a); m.h += (.0016 * a).astype(f32)
        e = S(x, .0545, .0590) * S(nz(p, 60, 3, 184), -.1, .6); m.c = mix(m.c, (.34, .32, .22), .6 * e); su.grime(m, g, k, p, .55, (.030, .025, .016)); return m
    return tell(f, 'tape', OLIVE)
SEWN = mk.Canvas(-.07, .07, -.14, .14)
def _sew():
    """Sewn on again by hand, in the only thread there was: orange. A square and a cross in it, no two stitches alike."""
    rng = np.random.default_rng(5); c = [(-.040, -.072), (.040, -.074), (.041, .070), (-.041, .072)]
    for a, b in [(c[0], c[1]), (c[1], c[2]), (c[2], c[3]), (c[3], c[0]), (c[0], c[2]), (c[1], c[3])]:
        a, b = A(*a), A(*b); n = int(np.linalg.norm(b - a) / .0165)
        for i in range(n): j = rng.normal(size=2) * .0012; SEWN.stroke([a + (b - a) * (i + .16) / n + j, a + (b - a) * (i + .80) / n + j * .5], .0026, .0026, 1, True)
_sew()

LOOKS = dict(upper=upper, lower=lower, well=well, plate=plate, guard=sheet((.062, .065, .066), 203, 1.1, .6, 20, .8), band=sheet((.060, .063, .065), 207, 1.0, .8, 12, .7), sight=sheet((.058, .061, .063), 211, .85, .7, 14, .5), inside=L('dark', light=4.6), wellin=L('dark', light=2.0), port=L('bright', seed=5, light=.80, dirt=.6), slotedge=L('bright', seed=6, light=.72, dirt=.6), weld=weld,
             backstrap=backstrap, screw=L('bright', seed=12, light=.62), catch=dull(sheet((.050, .052, .056), 215, 1.0, .7, 10, 0, welded=False), .8), pin=dull(L('bright', seed=13, light=.58, stain=.8), .7), lever=dull(sheet((.042, .044, .048), 219, 1.1, .6, 10, 0, welded=False), .75), post=post, label=label, labeledge=tell(lambda g, k: label(g, k), 'polymer', (.56, .49, .325)), idplate=idplate,
             barrel=barrel, collar=collar, thread=thread, crown=crown, bore=L('bore', mouth=(0, MUZ, B), deep=.16, light=1.2), chamber=L('dark', light=3.5), bolt=bolt, boltcut=L('bright', seed=153, light=.45, dirt=.9), extractor=L('bright', seed=154, light=.75), neck=L('bright', seed=155, light=.70), knob=knob, groove=L('bright', seed=157, light=.62, scratches=30, dirt=.6),
             mag=mag, maginside=L('dark', light=1.8), magfoot=sheet((.050, .052, .056), 165, 1.2, .8, 24, 0, welded=False), case=L('brass', seed=166, polish=.7), bullet=L('copper', seed=167, polish=.75), trigger=L('bright', seed=168, light=.66, along=(0, 0, 1), wear=1.1), rod=rod, hinge=dull(tell(lambda g, k: su.sheet(g, k, 173, (.030, .031, .033), 1.0, .7, .7, 20, (.060, .050, .042)), 'sheet', (.030, .031, .033)), .7), braze=braze, wire=L('copper', seed=178, polish=.45),
             strap=canvas(), strapend=canvas(True), buckle=L('bright', seed=191, light=.62, stain=1.0))
