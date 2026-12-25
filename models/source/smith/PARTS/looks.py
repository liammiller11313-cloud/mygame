"""looks.py: what every part is made of. A name is '<piece>.<part>' or, for all pieces, '<part>'. Colours of ano(), pho(), pol(), sat() are 0..255 as one sees them, the others linear; heights in studs.
Every place is told in the piece's own frame (kit axes) and carried to where the piece stands while it is painted: at()."""
import math, numpy as np, surface as su, marks as mk, ar15 as ar, smith, parts
Lk = su.look; SP = smith.spots(list(parts.ALL)); U, D, B, F, R, L = parts.U, parts.D, parts.B, parts.F, parts.R, parts.L
at = lambda p, q: SP['GP_' + p] + np.asarray(q, float)
S, mix, nz = su.S, su.mix, su.nz
DARK, SHINE = (24, 23, 22), (148, 145, 138)

def made(kind, seed, colour, wear, then, metal, rough, edge, k, line=SHINE, ink=.0, blot=.05):
    then = [then] if callable(then) else list(then)
    return Lk(kind, seed=seed, wear=wear * .8, then=[ar.toned(colour, metal, rough, blot, (1.03, 1.0, .96), seed=seed + 200, spread=.8), *then, *([ar.outlines(line, lo=.16, hi=.50, much=edge, wide=.12 * edge, spots=.10 * edge, seed=seed + 300)] if edge else []), *([ar.outlines(DARK, lo=.12, hi=.40, much=ink, wide=0, spots=0, metal=0, rough=.7, seed=seed + 400)] if ink else []), ar.joints(.70)], **k)
def ano(seed, colour, wear=1.0, then=(), edge=.60, rough=.46, ink=0, line=SHINE, metal=.45, **k): return made('anodized', seed, colour, wear, then, metal, rough, edge, k, line, ink)
def pho(seed, colour, wear=1.0, then=(), edge=.60, rough=.48, ink=0, line=SHINE, metal=.60, **k): return made('phosphate', seed, colour, wear, then, metal, rough, edge, k, line, ink)
def pol(seed, colour, wear=1.0, then=(), edge=.0, rough=.60, ink=.45, line=SHINE, **k): return made('polymer', seed, colour, wear, then, 0.0, rough, edge, k, line, ink)
def sat(seed, colour, wear=1.0, then=(), edge=.55, rough=.30, line=(214, 210, 200), metal=.95, kind='stainless', **k): return made(kind, seed, colour, wear, then, metal, rough, edge, k, line, 0)      # polished steel

# ── what is laid on ──────────────────────────────────────────────────────────
def words(p, items, where, look, up=U, size=(1.2, .4), deep=.0030, filled=None, worn=.25, depth=.006, w=None):
    """Letters cut into a face. items: (text, (right, up), height)."""
    cv = mk.Canvas(-size[0] / 2, size[0] / 2, -size[1] / 2, size[1] / 2); [mk.text(cv, t, a, h, middle=True, w=w or h * .118, unsteady=.25) for t, a, h in items]; return mk.cut(cv, mk.flat(at(p, where), look, up, depth=depth), deep, .10, filled, worn)
def round_words(p, items, centre, axis, r, zero, turn=0, size=(.62, 1.2), filled=None, deep=.0026, worn=.2, w=None):
    """Round a tube. items: (text, (round it, along it), height); turn = 90 or -90 lays the letters along the tube."""
    cv = mk.Canvas(-size[0] / 2, size[0] / 2, -size[1] / 2, size[1] / 2); [mk.text(cv, t, a, h, middle=True, w=w or h * .118, unsteady=.2, turn=turn) if not turn else _along(cv, t, a, h, turn, w or h * .118) for t, a, h in items]; return mk.cut(cv, mk.rolled(at(p, centre), axis, r, zero), deep, .10, filled, worn)
def _along(cv, t, a, h, turn, w):
    c, s = math.cos(math.radians(turn)), math.sin(math.radians(turn)); x, y = -mk.width(t, h) / 2, -h / 2; mk.text(cv, t, (a[0] + x * c - y * s, a[1] + x * s + y * c), h, w=w, unsteady=.2, turn=turn)
def marks(p, draw, where, look, up=U, size=(.3, .3), colour=(.70, .69, .64), worn=.15, depth=.006, cut=False, deep=.002):
    cv = mk.Canvas(-size[0] / 2, size[0] / 2, -size[1] / 2, size[1] / 2); draw(cv); w = mk.flat(at(p, where), look, up, depth=depth); return mk.cut(cv, w, deep, .08, colour, worn) if cut else mk.painted(cv, w, colour, worn)
def mill(p, centre, axis, n, lo, hi, r0=0, deep=.0045, diamond=False, wide=.42, dark=.62, light=.30, helix=0):
    """The milled rim of a knob: n grooves round an axis, between two places along it, on what looks outward. diamond: two sets crossing."""
    c = at(p, centre); ax = np.asarray(axis, float); ax = ax / np.linalg.norm(ax); z = np.array([0, 0, 1.]) if abs(ax[2]) < .9 else np.array([0, 1., 0]); x = np.cross(ax, z)
    def f(m, g, k):
        d = g.P[k] - c; h = d @ ax; q = d - h[:, None] * ax; r = np.linalg.norm(q, axis=1); out = (g.N[k] * q).sum(1) / np.maximum(r, 1e-6); a = np.arctan2(q @ x, q @ z) / (2 * math.pi) * n; on = S(h, lo, lo + .002) * (1 - S(h, hi - .002, hi)) * S(out, .45, .7) * (r > r0) * (r < .4); pitch = 2 * math.pi * np.maximum(r, 1e-4) / n
        tri = lambda t: np.abs(t - np.round(t)) * 2                                  # 0 in the groove, 1 on the crest
        if diamond: v = np.minimum(tri(a + h / pitch), tri(a - h / pitch)); w = 1 - S(v, .10, .62)
        else: v = tri(a + helix * h); w = 1 - S(v, wide * .45, wide * 1.35)
        m.h -= (deep * w * on).astype(np.float32); m.c = m.c * (1 - dark * w * on)[:, None]; m.c = mix(m.c, m.c * 1.8 + .02, light * S(v, .72, .98) * on); m.r = mix(m.r, .62, .5 * w * on)
    return f
def heat(p, axis, a, b, much=.6, seed=9):
    """Steel that has been hot: straw, plum and blue, one after the other, away from the fire."""
    o = SP['GP_' + p]
    def f(m, g, k):
        q = g.P[k] - o; t = (q[:, axis] - a) / (b - a) + .16 * nz(q, 9, 3, seed); c = su.ramp(np.clip(t, 0, 1), [(0, (.20, .17, .14)), (.25, (.16, .15, .21)), (.45, (.12, .16, .26)), (.62, (.24, .13, .16)), (.80, (.34, .22, .10)), (1.0, (.30, .27, .22))]); w = S(t, 0, .1) * (1 - S(t, .85, 1.0)) * much; lum = m.c.mean(1, keepdims=True) / np.maximum(np.median(m.c.mean(1)), 1e-4); m.c = mix(m.c, c * lum * .62, w)
    return f
def soot(p, axis, a, b, much=.7, seed=5): o = SP['GP_' + p][axis]; return ar.sooty(axis, a + o, b + o, much, seed)
def grooves(p, axis, places, half=.0030, deep=.003, dark=.7, where=None): o = SP['GP_' + p]; return ar.lines(axis, [q + o[axis] for q in places], half, deep, dark, (lambda P, N: where(P - o, N)) if where else None)
def seam(p, pairs, half=.0030, deep=.003, face=0): o = SP['GP_' + p]; return ar.seams([((a[0] + o[1], a[1] + o[2]), (b[0] + o[1], b[1] + o[2])) for a, b in pairs], half, deep, face)
def pits(p, points, r, floor=.010): return ar.dimple([at(p, q) for q in points], r, floor)
def cap_slot(p, c, look, along, half, wide=.0042):
    """A slot for a coin across a round face."""
    c = at(p, c); n = np.asarray(look, float); a = np.asarray(along, float); a = a / np.linalg.norm(a); b = np.cross(n, a)
    def f(m, g, k):
        d = g.P[k] - c; u, v = d @ a, d @ b; w = (1 - S(np.abs(v), wide * .75, wide * 1.15)) * (1 - S(np.abs(u), half * .95, half)) * (g.N[k] @ n > .7) * (np.abs(d @ n) < .02); m.c = mix(m.c, (.010, .010, .010), .93 * w); m.h -= .004 * w; m.r = mix(m.r, .8, w); m.m *= 1 - .6 * w
    return f
def hexes(p, points, look, r):
    """Six-sided holes in the heads of cap screws."""
    n = np.asarray(look, float); z = np.array([0, 1., 0]) if abs(n[1]) < .9 else np.array([1., 0, 0]); b = np.cross(n, z); P = [at(p, q) for q in points]
    def f(m, g, k):
        for q in P:
            d = g.P[k] - q; u, v = np.abs(d @ z), np.abs(d @ b); h = np.maximum(u * .5 + v * .866, u); w = (1 - S(h, r * .86, r * 1.05)) * (g.N[k] @ n > .6) * (np.abs(d @ n) < .03); rim = S(h, r * .95, r * 1.12) * (1 - S(h, r * 1.2, r * 1.5)) * (g.N[k] @ n > .6) * (np.abs(d @ n) < .03); m.c = mix(m.c, (.008, .008, .008), .95 * w); m.r = mix(m.r, .8, w); m.h -= .005 * w; m.m *= 1 - .6 * w; m.c = mix(m.c, m.c * 1.7 + .03, .5 * rim)
    return f
def dust(much=.25): return ar.dusty(much)
def oily(much=.5, seed=81):
    """A film of oil: darker, wetter, run together in the corners."""
    def f(m, g, k): p = g.P[k]; w = np.clip((.95 - g.ao2[k]) * 1.4 + .55 * S(nz(p, 8, 4, seed), -.1, .8), 0, 1) * much; m.c = mix(m.c, m.c * np.asarray((.60, .52, .38), np.float32), w); m.r = mix(m.r, .19, .8 * w)
    return f
def pebble(size=95, deep=.0011, dark=.25, where=None, p=None):
    """The grain of molded plastic, coarse enough to be seen."""
    def f(m, g, k): P = g.P[k]; f1, _, _ = su.cells(P, size, 7); w = 1.0 if where is None else where(P - SP['GP_' + p], g.N[k]); q = S(f1, .15, .70) * w; m.h -= (deep * q).astype(np.float32); m.c *= (1 - dark * q)[:, None]
    return f
def dots(p, axis_u, axis_v, pitch, r, box_, face, deep=.0032):
    """A field of raised pips, in rows set against each other: (u0, u1, v0, v1) in the piece's own frame, on what looks along `face`."""
    o = SP['GP_' + p]; n = np.asarray(face, float)
    def f(m, g, k):
        q = g.P[k] - o; u, v = q[:, axis_u], q[:, axis_v]; row = np.round(v / (pitch * .866)); uu = u / pitch - .5 * (row % 2); d = np.hypot((uu - np.round(uu)) * pitch, v - row * pitch * .866); e = np.minimum(np.minimum(u - box_[0], box_[1] - u), np.minimum(v - box_[2], box_[3] - v)); on = S(e, 0, .004) * S(g.N[k] @ n, .45, .7); w = (1 - S(d, r * .75, r * 1.2)) * on
        m.h += (deep * w - deep * .4 * on).astype(np.float32); m.c = m.c * (1 - .38 * on * (1 - w))[:, None]; m.c = mix(m.c, m.c * 1.5 + .012, .5 * w)
    return f

# ── glass ────────────────────────────────────────────────────────────────────
def glass(p, c, r, n, tint=((.004, .006, .011), (.030, .022, .060), (.050, .034, .012)), shine=(-.32, .42)):
    """A coated lens one seems to look down into: nearly black in the middle, rings of the glasses behind it, a violet and amber sheen toward the rim, one soft window of light."""
    c = at(p, c); n = np.asarray(n, float); up = np.array([0, 0, 1.]); a = np.cross(up, n)
    def f(g, k):
        d = g.P[k] - c; u, v = d @ a / r, d @ up / r; q = np.hypot(u, v); m = su.Mat(len(q), tint[0], 0.0, .16); m.c = mix(m.c, tint[1], .75 * S(q + .25 * u, .30, .85)); m.c = mix(m.c, tint[2], .8 * S(q - .35 * v, .72, 1.05)); 
        for x, w_, t in ((.52, .030, .35), (.74, .022, .30)): m.c = mix(m.c, np.asarray(tint[1]) * 2.4 + .01, t * np.exp(-((np.hypot(u + .10 * (1 - x), v - .10 * (1 - x)) - x) / w_) ** 2))
        m.c = mix(m.c, (.30, .34, .42), .55 * np.exp(-(((u - shine[0]) * .9 + (v - shine[1]) * .5) / .16) ** 2 - ((-(u - shine[0]) * .5 + (v - shine[1]) * .9) / .30) ** 2)); m.c = mix(m.c, (.004, .004, .005), .9 * S(q, .93, 1.0)); return m
    return f
def mirror(p, c, r):
    """A lamp's reflector behind its glass: rings of small facets, the yellow chip in the middle."""
    c = at(p, c)
    def f(g, k):
        d = g.P[k] - c; u, v = d[:, 0] / r, d[:, 2] / r; q = np.hypot(u, v); a = np.arctan2(v, u); ring = np.floor(q * 7); t = np.floor(a / (2 * math.pi) * 20 + ring * .5); rnd = su.nz(su.V(t * .73, ring * 1.31, 0), 1, 1, 3); m = su.Mat(len(q), (.34, .345, .35), .9, .20); m.c *= (.82 + .50 * rnd + .35 * np.clip(-v, -1, 1) * S(q, .2, .9))[:, None]; fr_ = np.abs(q * 7 - np.round(q * 7)); m.c *= (1 - .45 * (1 - S(fr_, .02, .10)) * S(q, .28, .32))[:, None]
        m.c = mix(m.c, (.05, .05, .055), .85 * (1 - S(q, .27, .31))); chip = 1 - S(np.maximum(np.abs(u), np.abs(v)), .135, .155); m.c = mix(m.c, (.72, .56, .12), chip); m.m *= 1 - chip; m.r = mix(m.r, .5, chip); m.c = mix(m.c, (.02, .02, .022), .85 * S(q, .94, 1.0)); return m
    return f
def plain(c, metal=0., rough=.5, jit=.12):
    def f(g, k): m = su.Mat(len(k), c, metal, rough); m.c *= (1 + jit * nz(g.P[k], 30, 3, 9))[:, None]; m.c *= (.45 + .55 * S(g.ao2[k], .2, .8))[:, None]; return m
    return f

# ── cloth ────────────────────────────────────────────────────────────────────
def canvas(seed, colour, thread=.0092, stitch=()):
    """Waxed canvas with rows of stitches: ((piece, axis the row runs along, axis across, place, from, to, face), ...)."""
    def f(g, k):
        m = su.tape(g, k, seed=seed, colour=ar.rgb(*colour), rub_=.40, thread=thread); p, n = g.P[k], g.N[k]; m.c *= (1 + .16 * nz(p, 5, 4, seed + 3))[:, None]
        for pc, a, b, at_, lo, hi, face in stitch:
            q = p - SP['GP_' + pc]; d = np.abs(q[:, b] - at_); on = (q[:, a] > lo) * (q[:, a] < hi) * (n @ np.asarray(face, float) > .3); t = np.abs(q[:, a] / .020 - np.round(q[:, a] / .020)) * .020; dip = (1 - S(d, .003, .010)) * on; m.h -= .0030 * dip; m.c *= (1 - .45 * dip)[:, None]; w = (1 - S(np.hypot(d, np.maximum(t - .0055, 0)), .0022, .0036)) * on; m.c = mix(m.c, (.46, .38, .24), .9 * w); m.h += .0032 * w
        return m
    return f
def leather(seed, colour, stitch=()):
    def f(g, k):
        p = g.P[k]; m = su.Mat(len(p), ar.rgb(*colour), 0, .52); f1, f2, _ = su.cells(p + .004 * nz(p, 30, 2, seed)[:, None], 70, seed); crack = 1 - S(f2 - f1, .02, .16); m.h -= .0007 * crack; m.c *= (1 - .28 * crack + .20 * nz(p, 9, 4, seed + 1))[:, None]; e = S(g.halo[k], .10, .5); m.c = mix(m.c, m.c * 1.7 + .02, .5 * e); m.c = mix(m.c, m.c * .35, .7 * (1 - S(g.ao2[k], .35, .8))); m.r += .08 * nz(p, 12, 3, seed + 2)
        return m
    return f
def web(seed, colour):
    """A woven band: fine ribs along it."""
    def f(g, k): p = g.P[k]; u, v = g.M[k, 0], g.M[k, 1]; m = su.Mat(len(p), ar.rgb(*colour), 0, .85); a = np.abs(su.frac(u / .0085) - .5) * 2; b = np.abs(su.frac(v / .0060 + .5 * (np.floor(u / .0085) % 2)) - .5) * 2; m.h += .0010 * a + .0004 * b; m.c *= (.62 + .42 * a + .14 * b + .12 * nz(p, 20, 3, seed))[:, None]; m.c = mix(m.c, m.c * 1.6 + .02, .4 * S(g.halo[k], .1, .5)); m.c *= (.45 + .55 * S(g.ao2[k], .2, .75))[:, None]; return m
    return f

WHITE, AMBER, RED, OLD = (.62, .60, .54), (.72, .33, .04), (.45, .035, .02), (.40, .385, .34)
def sun_warning(cv):
    """A yellow three-cornered sign with a little burst in it."""
    cv.fill([(-.034, -.026), (.034, -.026), (0, .034)])
def sun_black(cv):
    [cv.stroke([(.0045 * math.cos(q), -.008 + .0045 * math.sin(q)), (.0145 * math.cos(q), -.008 + .0145 * math.sin(q))], .0016, None, 1, True) for q in np.radians(np.arange(8) * 45)]; cv.dot((0, -.008), .0048, 1, True); [cv.stroke([a, b], .0017, None, 1, True) for a, b in (((-.0300, -.0235), (.0300, -.0235)), ((.0300, -.0235), (0, .0295)), ((0, .0295), (-.0300, -.0235)))]
arrow = lambda s: (lambda cv: cv.fill([(s * .013, 0), (-s * .008, .011), (-s * .008, -.011)]))
plus = lambda s: (lambda cv: [cv.stroke([(-.008, 0), (.008, 0)], .0022, None, 1, True)] + ([cv.stroke([(0, -.008), (0, .008)], .0022, None, 1, True)] if s else []))
def ticks(n, r, w=.0018):
    """A drum's scale, for a canvas rolled round it: long and short lines and the numbers."""
    def d(cv):
        c = 2 * math.pi * r
        for i in range(n): x = (i / n - .5) * c + c / n / 2; long = i % 5 == 0; cv.stroke([(x, -.013), (x, -.013 + (.011 if long else .006))], w, None, 1, True); long and mk.text(cv, str(i // 5 + 1), (x, .0085), .0145, middle=True, w=.0019, unsteady=.05)
    return d
def scale(p, c, axis, r, h, n=40, zero=B): cv = mk.Canvas(-.2, .2, -.02, .02); ticks(n, r)(cv); w = mk.rolled(at(p, np.asarray(c, float) + np.asarray(axis, float) * h), axis, r, zero); return mk.painted(cv, w, (.66, .65, .60), .08)

HANDS = [(at('Vertical', (0, 0, -.36)), .16), (at('Angled', (0, .05, -.2)), .13)]
GRAY, BLACK, MOUNT, STEEL = (62, 61, 59), (47, 47, 48), (58, 57, 55), (104, 101, 96)
LOOKS = dict(
    # for all
    slot=Lk('dark'), bore=Lk('bore'), cutedge=pho(1, (52, 50, 48), 1.0), crown=pho(2, (96, 93, 88), 1.2, edge=.8), inside=Lk('dark', light=1.3), screw=pho(3, (112, 109, 103), 1.2, edge=.7), bolt=pho(4, (106, 103, 97), 1.2, edge=.75), capscrew=pho(5, (74, 72, 69), 1.1, [hexes('Clamp', [(s * .2465, y, .045) for s in (1, -1) for y in (-.042, .042)], U, .0055)], edge=.7), nut=pho(6, (100, 97, 92), 1.2), knob=ano(7, (70, 68, 65), 1.2, edge=.7), mount=ano(8, MOUNT, 1.0), body=ano(9, BLACK, 1.0), key=Lk('rubber', seed=10, colour=(.030, .029, .028), dust=.3), cap=ano(11, (74, 72, 69), 1.1, edge=.7), pin=sat(12, (150, 147, 140), 1.0), lever=pho(13, (96, 93, 88), 1.2, edge=.8), lip=ano(14, (40, 40, 41), 1.2, edge=.8), lensrim=plain((.030, .020, .036), .6, .3), tube=ano(15, BLACK, .9), knurl=ano(16, (56, 55, 54), 1.1, edge=.7), spring=sat(17, (128, 126, 121), .8, rough=.28, edge=.3), brass=Lk('brass', seed=18, polish=.8), bullet=Lk('copper', seed=19, polish=.8),
    grip=pol(20, (66, 65, 62), 1.0), steel=pho(21, (88, 85, 80), 1.1, edge=.75), hull=plain((.2, .02, .01)))
def P(p, **k): LOOKS.update({f'{p}.{a}': f for a, f in k.items()})

lx = lambda q: (q[0], q[1])
P('RedDot', body=ano(31, (50, 50, 50), 1.1, [words('RedDot', [('RX-2', (0, .010), .026)], (0, -.180, .125), B, depth=.012), hexes('RedDot', [(x, -.180, .124) for x in (-.066, .066)], B, .0072), words('RedDot', [('RX-2', (.080, .014), .031), ('NO. 417', (.080, -.021), .0225)], (-.094, 0, .121), L, filled=OLD), dust(.2)], .7), frame=ano(32, (56, 55, 54), 1.3, [], .85), tray=ano(33, (30, 30, 30), .5, edge=.2), rim=ano(34, (26, 26, 27), .4, edge=.25), lampbox=ano(35, (64, 63, 60), 1.0), emitter=plain((.75, .06, .02), 0, .25),
  mount=ano(36, (72, 70, 66), 1.1, [dust(.2), hexes('RedDot', [(.0995, y, .022) for y in (-.095, .095)], R, .0075)], .7), bolt=pho(37, (112, 108, 102), 1.2, [hexes('RedDot', [(-.100, y, .024) for y in (-.095, .095)], L, .0078)], .75), key=Lk('rubber', seed=38, colour=(.036, .035, .034), dust=.3, then=[marks('RedDot', plus(True), (-.0995, .080, .124), L, colour=WHITE, worn=.05), marks('RedDot', plus(False), (-.0995, .020, .124), L, colour=WHITE, worn=.05)]))
P('Holo', screw=pho(40, (112, 109, 103), 1.2, [hexes('Holo', [(s * .1235, y, .190) for y in (-.052, .172)], (s, 0, 0), .0066) for s in (1, -1)], .75), body=ano(41, (54, 54, 53), 1.0, [words('Holo', [('HX-5', (.080, .014), .036), ('NO. 2207', (.080, -.026), .0235)], (-.110, -.050, .118), L, filled=OLD, depth=.008), words('Holo', [('0', (-.0, 0), .001)], (.110, 0, .118), R), dust(.2)], .65), hood=ano(42, (76, 74, 70), 1.3, [words('Holo', [('NO. 0563', (0, 0), .030)], (0, .080, .460), U, F, filled=None, deep=.0024), dust(.15)], .85), window=ano(43, (30, 30, 31), .5, edge=.3), mount=ano(44, (60, 59, 57), 1.1, dust(.2), .7), knob=ano(45, (82, 80, 76), 1.2, [*[mill('Holo', (-.099, y, .030), L, 20, .002, .016) for y in (-.15, .15)], *[cap_slot('Holo', (-.119, y, .030), L, (0, 1, .4), .021) for y in (-.15, .15)]], .75), cap=ano(46, (84, 82, 77), 1.2, [mill('Holo', (-.104, .250, .121), L, 30, .002, .0125), cap_slot('Holo', (-.1195, .250, .121), L, (0, .5, 1), .034, .0048), marks('Holo', plus(True), (.116, .250, .121), R, colour=OLD)], .75),
  key=Lk('rubber', seed=47, colour=(.040, .038, .036), dust=.3, then=[marks("Holo", arrow(s), (s * .052, -.3045, .112), B, colour=WHITE, worn=.05) for s in (1, -1)]))
P('Prism', body=ano(51, (124, 108, 84), 1.1, [dust(.2)], .6, line=(178, 170, 152), rough=.52, metal=.25), tube=ano(52, (120, 104, 81), 1.0, [dust(.2), round_words('Prism', [('3 X 30', (.018, 0), .033)], (0, .380, .28), F, .130, L, turn=-90, filled=(.02, .018, .015), deep=.0034), grooves('Prism', 1, (.466,), .0032, .0035), mill('Prism', (0, 0, .28), F, 30, -.345, -.300, 0, .004)], .55, line=(178, 170, 152), rough=.52, metal=.25), panel=ano(53, (112, 97, 76), 1.1, [words('Prism', [('PR-30', (.072, .016), .036), ('NO. 1188', (.072, -.024), .0220)], (-.1210, -.010, .272), L, filled=(.02, .018, .015), deep=.0034), words('Prism', [('0', (0, 0), .001)], (.121, 0, .27), R)], .6, line=(178, 170, 152), rough=.50, metal=.25),
  eyecup=Lk('rubber', seed=54, colour=(.026, .025, .024), dust=.35, then=grooves('Prism', 1, (-.462, -.445, -.428, -.411, -.394), .0035, .004)), lip=ano(55, (58, 52, 44), 1.2, edge=.7), inside=Lk('dark', light=1.1, then=grooves('Prism', 1, np.arange(-.43, .45, .022), .004, .002, .5)), knurl=ano(56, (58, 56, 53), 1.1, [mill('Prism', (0, .085, .392), U, 26, .013, .041), cap_slot('Prism', (0, .085, .440), U, (1, .3, 0), .030), cap_slot('Prism', (.130, .085, .272), R, (0, 1, .3), .024)], .7), dial=ano(57, (60, 58, 55), 1.1, [mill('Prism', (-.1205, .078, .272), L, 26, .001, .008), marks('Prism', lambda cv: [cv.dot((.026 * math.cos(q), .026 * math.sin(q)), .0026, 1, True) for q in np.radians(np.arange(8) * 45 + 90)] + [cv.stroke([(0, .0), (0, .016)], .0026, None, 1, True)], (-.130, .078, .272), L, colour=WHITE, worn=.05)], .7), fibre=Lk('vial', seed=58, colour=(.95, .26, .02)), mount=ano(59, (56, 55, 53), 1.1, dust(.2), .7))
SCOPE_WORDS = round_words('Scope', [('LR 26', (.018, 0), .043), ('NO. 98', (-.034, 0), .031)], (0, .772, .30), F, .144, L, turn=-90, filled=OLD)
P('Scope', eyebell=ano(60, (50, 50, 52), 1.0, [grooves('Scope', 1, (-.828, -.816), .0034, .004), dust(.12)], .6, rough=.40), tube=ano(61, (50, 50, 52), 1.0, [dust(.12), SCOPE_WORDS], .55, rough=.40), bell=ano(62, (50, 50, 52), 1.0, [grooves('Scope', 1, (.700, .842), .0030), SCOPE_WORDS], .65, rough=.40), eyecup=Lk('rubber', seed=63, colour=(.026, .025, .025), dust=.3, then=grooves('Scope', 1, (-.925, -.908, -.891, -.874, -.857), .0036, .004)), ring=ano(64, (84, 82, 78), 1.2, [grooves('Scope', 2, (.300,), .0032, .006, .85, lambda q, n: (np.abs(q[:, 0]) > .078) * 1.0), dust(.15)], .8), knurl=ano(65, (58, 57, 57), 1.1, [mill('Scope', (0, 0, .30), F, 60, -.686, -.632), mill('Scope', (0, -.05, .30), U, 40, .150, .192, 0, .005), mill('Scope', (0, -.05, .30), R, 34, .121, .145, 0, .005), cap_slot('Scope', (0, -.05, .50), U, (1, .5, 0), .034, .0046), cap_slot('Scope', (.150, -.05, .30), R, (0, 1, .3), .030, .0044)], .75),
  drum=ano(66, (44, 44, 45), .9, [scale('Scope', (0, -.05, .30), U, .059, .121), scale('Scope', (0, -.05, .30), R, .051, .103, 30)], .5), cap=ano(67, (58, 57, 57), 1.1, [mill('Scope', (-.082, -.05, .30), L, 36, .003, .032, 0, .005), cap_slot('Scope', (-.122, -.05, .30), L, (0, .8, .5), .030, .0046)], .75), capscrew=pho(68, (70, 68, 66), 1.1, [hexes('Scope', [(s * .099, y + d, .336) for s in (1, -1) for y in (-.360, .235) for d in (-.021, .021)], U, .0052)], .7), glass=glass('Scope', (0, .905, .30), .128, F), glassrear=glass('Scope', (0, -.925, .30), .084, B, ((.004, .005, .008), (.016, .022, .040), (.030, .022, .014)), (.30, .42)), bolt=pho(69, (112, 109, 103), 1.2, edge=.8))
P('RailBase', rail=ano(71, (66, 65, 62), 1.1, [words('RailBase', [('B-7', (0, 0), .020)], (0, 0, .070), U, L), pits('RailBase', [(0, (i - 6) * .061, 0) for i in (1, 4, 8, 11)], .018), dust(.25)], .75), screw=pho(72, (118, 115, 108), 1.2, edge=.8))
P('FlashHider', steel=pho(81, (82, 79, 75), 1.1, [soot('FlashHider', 1, .13, .36, .55), words('FlashHider', [('A2', (0, 0), .022)], (-.0575, .062, 0), L, depth=.012)], .8), crown=pho(82, (62, 60, 57), 1.2, [soot('FlashHider', 1, .2, .34, .5)], .8), cutedge=pho(83, (38, 36, 34), 1.0, [soot('FlashHider', 1, .1, .3, .8)], .45))
P('Comp', steel=sat(84, (126, 123, 116), 1.2, [soot('Comp', 1, .20, .46, .50), heat('Comp', 1, .02, .30, .35), words('Comp', [('C3', (0, 0), .026)], (-.0680, .058, 0), L, depth=.012)], .7, rough=.36, metal=.85), crown=pho(85, (84, 81, 76), 1.2, [soot('Comp', 1, .2, .42, .5)], .8), cutedge=pho(86, (48, 45, 42), 1.1, [soot('Comp', 1, .05, .3, .8)], .5))
P('Suppressor', can=ano(87, (74, 70, 63), 1.1, [heat('Suppressor', 1, .10, .50, .26), round_words('Suppressor', [('HUSH 40', (.017, .10), .052), ('NO. 0731   LOT 6', (-.034, .10), .025)], (0, .520, 0), F, .098, L, turn=-90, filled=OLD, deep=.003), dust(.12)], .7, rough=.44, metal=.55), steel=sat(88, (112, 108, 101), 1.2, [heat('Suppressor', 1, -.05, .16, .5)], .7, rough=.36, metal=.85), knurl=pho(89, (84, 81, 77), 1.2, [mill('Suppressor', (0, 0, 0), F, 44, .037, .105, 0, .005, True)], .8), frontcap=pho(90, (72, 69, 65), 1.2, [mill('Suppressor', (0, 0, 0), F, 12, .990, 1.034, .05, .007, False, .22), soot('Suppressor', 1, 1.0, 1.06, .45)], .8), lever=pho(91, (112, 108, 101), 1.3, [grooves('Suppressor', 1, (.062, .076, .090), .0032, .004)], .8))
P('Choke', steel=sat(92, (104, 102, 98), 1.1, [soot('Choke', 1, .20, .33, .45), words('Choke', [('0', (0, 0), .001)], (.2, .3, 0), L), round_words('Choke', [('FULL', (-.105, .154), .026), ('NO. 018', (.045, .154), .026), ('FULL', (.215, .154), .026)], (0, 0, 0), F, .097, L, deep=.003), mill('Choke', (0, 0, 0), F, 36, .046, .108, .094, .006, True)], .7, rough=.36, metal=.85), knurl=sat(93, (96, 94, 90), 1.2, [mill('Choke', (0, 0, 0), F, 38, .046, .108, 0, .0055, True)], .8, rough=.38, metal=.85), crown=pho(94, (92, 89, 84), 1.2, [soot('Choke', 1, .2, .3, .35)], .85), cutedge=pho(95, (54, 52, 49), 1.0, [soot('Choke', 1, .05, .3, .6)], .55))
P('Vertical', grip=pol(101, (70, 69, 66), 1.0, [dots('Vertical', 1, 2, .0215, .0072, (-.060, .060, -.600, -.175), L), dots('Vertical', 1, 2, .0215, .0072, (-.060, .060, -.600, -.175), R), grooves('Vertical', 2, np.arange(-.58, -.18, .021), .0036, .0035, .5, lambda q, n: (n[:, 1] < -.62) * 1.0), dust(.2)]), gripfoot=pol(102, (60, 59, 57), 1.0, [cap_slot('Vertical', (0, -.004, -.740), D, (1, 0, 0), .040, .0055), grooves('Vertical', 2, (-.690, -.702, -.714), .0030, .0035), dust(.2)]), mount=ano(103, (64, 63, 60), 1.1, [words('Vertical', [('V-4', (0, 0), .030)], (-.0845, 0, -.034), L), dust(.2)], .7), bolt=pho(104, (112, 109, 103), 1.2, [hexes('Vertical', [(-.085, y, -.034) for y in (-.058, .058)], L, .0088)], .8))
P('Angled', grip=pol(111, (92, 92, 74), 1.0, [pebble(80, .0012, .22), grooves('Angled', 1, np.arange(-.26, -.02, .024), .0045, .0045, .5, lambda q, n: (n[:, 2] < -.35) * (np.abs(n[:, 0]) < .75) * 1.0), words('Angled', [('AG-1', (0, 0), .030)], (-.088, -.110, -.082), L, depth=.010), dust(.2)], ink=.3), mount=ano(112, (58, 57, 55), 1.1, dust(.2), .7), bolt=pho(113, (112, 109, 103), 1.2, [hexes('Angled', [(-.077, y, -.026) for y in (-.25, .25)], L, .0082)], .8))
P('Laser', body=ano(121, (62, 62, 61), 1.0, [pits('Laser', [(-.098, y, z) for y in (-.176, .150) for z in (-.072, -.146)], .0065), grooves('Laser', 1, (.166,), .0028, .003, .8), grooves('Laser', 1, (-.12, -.10, -.08, .04, .06, .08), .0036, .004, .6, lambda q, n: ((n[:, 2] < -.35) * (n[:, 2] > -.93)) * 1.0), words('Laser', [('LS-9', (.092, .012), .028), ('0226', (.092, -.019), .0180)], (-.098, 0, -.106), L, filled=OLD), marks('Laser', sun_warning, (-.098, -.010, -.107), L, colour=(.72, .47, .04), worn=.12), marks('Laser', sun_black, (-.098, -.010, -.107), L, colour=(.012, .012, .012), worn=.05), dust(.2)], .7), lens=glass('Laser', (-.043, .20, -.108), .022, F, ((.010, .004, .004), (.10, .010, .008), (.20, .02, .01))), lens2=glass('Laser', (.045, .20, -.108), .015, F), bezel=ano(122, (96, 93, 88), 1.2, edge=.85), cap=ano(123, (78, 76, 72), 1.2, [cap_slot('Laser', (0, -.210, -.112), B, (1, 0, .4), .026)], .75), knob=ano(124, (88, 85, 80), 1.2, [*[mill('Laser', (-.079, y, -.026), L, 16, .002, .013) for y in (-.095, .095)], *[cap_slot('Laser', (-.0955, y, -.026), L, (0, 1, .5), .0135, .0032) for y in (-.095, .095)]], .8), key=Lk('rubber', seed=125, colour=(.034, .033, .032), dust=.3, then=[marks('Laser', lambda cv: cv.dot((0, 0), .0085, 1, True), (-.100, .075, -.112), L, colour=(.55, .05, .03), worn=.1)]))
P('Light', body=ano(131, (58, 58, 58), 1.0, [mill('Light', (0, 0, -.150), F, 26, -.110, .030, .066, .0035, True, .3, .5), dust(.15)], .7), head=ano(132, (62, 62, 61), 1.1, [mill('Light', (0, 0, -.150), F, 14, .128, .172, .09, .006, False, .30), dust(.15)], .75), bezel=sat(133, (118, 115, 108), 1.3, [], .7, rough=.36, metal=.8), tail=ano(134, (54, 54, 54), 1.1, [mill('Light', (0, 0, -.150), F, 30, -.232, -.152, .06, .004)], .7), key=Lk('rubber', seed=135, colour=(.50, .16, .02), dust=.35), mirror=mirror('Light', (0, .24, -.150), .088), knob=ano(136, (84, 82, 77), 1.2, [cap_slot('Light', (-.097, 0, -.034), L, (0, 1, .5), .020, .0040)], .8), mount=ano(137, (56, 55, 53), 1.1, dust(.2), .7))
P('Clamp', band=ano(141, (74, 72, 69), 1.1, [words('Clamp', [('42', (0, 0), .030)], (0, 0, .232), U, F), dust(.25)], .75))
P('LongMag', sleeve=ano(151, (116, 113, 107), 1.1, [dust(.25)], .6, line=(182, 178, 170)), foot=ano(152, (92, 90, 85), 1.2, [pits('LongMag', [(0, .14, -.340), (0, -.14, -.340)], .016), dust(.25)], .75, line=(182, 178, 170)), field=ano(153, (104, 101, 96), 1.0, [words('LongMag', [('LM-25', (0, .024), .031), ('0834', (0, -.026), .026)], (s * .0985, 0, -.159), (s, 0, 0), filled=(.022, .020, .018)) for s in (1, -1)], .6, line=(182, 178, 170)))
P('QuickMag', rubber=Lk('rubber', seed=161, colour=(.040, .038, .036), dust=.5, then=[pebble(90, .0010, .25)]), strap=pol(162, (142, 108, 66), 1.0, [pebble(75, .0014, .22), dust(.25)], ink=.35))
P('ShellHolder', plate=ano(171, (72, 70, 67), 1.1, [dust(.2)], .75), cups=pol(172, (84, 86, 68), 1.0, [pebble(90, .0010, .18), dust(.25)], ink=.3), brass=Lk('brass', seed=175, polish=.85, then=[lambda m, g, k: None]))
P('ButtPad', padplate=pol(181, (44, 43, 42), .8), rubber=Lk('rubber', seed=182, colour=(.110, .036, .020), dust=.30), padback=Lk('rubber', seed=183, colour=(.110, .036, .020), dust=.30))
P('CheekRest', under=Lk('rubber', seed=190, colour=(.034, .032, .029), dust=.35, then=[dots('CheekRest', 0, 1, .0260, .0090, (-.044, .080, -.330, .330), D)]), cushion=canvas(191, (134, 122, 92), .0092, [('CheekRest', 1, 2, .030, -.33, .33, L), ('CheekRest', 1, 2, .030, -.33, .33, R), *[('CheekRest', 0, 1, y, -.05, .09, U) for y in (-.1147, .1147)]]), strap=leather(192, (112, 68, 40)), buckle=Lk('brass', seed=193, polish=.6), elastic=web(194, (62, 58, 50)))
P('Trigger', housing=sat(201, (158, 156, 150), 1.0, [oily(.45), words('Trigger', [('TR-1', (0, 0), .032)], (-.160, -.046, .052), U, R, depth=.01)], .5, rough=.24), shoe=sat(202, (186, 138, 62), 1.0, [dust(0)], .5, rough=.28, line=(232, 205, 150)), hammer=sat(203, (120, 118, 114), 1.2, [oily(.5), heat('Trigger', 1, .40, .10, .5)], .7), pin=sat(204, (176, 173, 165), 1.0, [], .5, rough=.20), spring=sat(205, (132, 130, 126), .8, [oily(.4)], .3, rough=.24))
P('Spring', rod=sat(211, (172, 169, 162), 1.0, [oily(.45)], .5, rough=.20), spring=sat(212, (112, 114, 120), .8, [oily(.5)], .35, rough=.24), weight=pho(213, (92, 89, 84), 1.2, [oily(.4), round_words('Spring', [('H-3', (0, 0), .050)], (.130, .125, 0), F, .060, U, turn=-90, filled=OLD)], .85, rough=.38), bumper=plain((.52, .20, .035), 0, .30))
P('Bolt', carrier=sat(221, (150, 148, 143), 1.0, [oily(.5), heat('Bolt', 1, .12, .34, .35)], .6, rough=.23), head=sat(222, (104, 102, 99), 1.1, [oily(.5)], .7, rough=.28), lug=sat(223, (132, 129, 123), 1.2, [oily(.3)], .8, rough=.26), boltface=sat(224, (118, 114, 106), 1.0, [soot('Bolt', 1, .2, .4, .4), pits('Bolt', [(-.085, .338, 0)], .0065)], .5), cutedge=sat(225, (96, 94, 90), 1.0, [oily(.6)], .6), pin=sat(226, (182, 179, 171), .9, [oily(.35)], .5, rough=.20), campin=sat(227, (140, 137, 131), 1.0, [oily(.4), pits('Bolt', [(.158, .126, -.010)], .012)], .6), spring=sat(228, (128, 126, 122), .8, [oily(.4)], .3))

def crimp(p):
    """The folded end of a shell and its ribbed plastic: six folds that meet in the middle."""
    o = SP['GP_' + p]
    def hull(g, k):
        q = g.P[k] - o; i = np.round(q[:, 1] / .1215 + 2.5); y = q[:, 1] - (i - 2.5) * .1215; x = q[:, 0] + .082; a = np.arctan2(y, x); m = su.Mat(len(q), (.235, .026, .016), 0, .38); rib = np.abs(np.sin(a * 16)); m.h += .0011 * rib; m.c *= (.74 + .30 * rib + .12 * nz(q, 14, 4, 5))[:, None]; m.c = mix(m.c, (.36, .10, .07), .35 * S(nz(q, 24, 4, 8), .4, 1.2)); m.c = mix(m.c, m.c * .3, .75 * (1 - S(g.ao[k], .30, .75))); return m
    def end(g, k):
        q = g.P[k] - o; i = np.round(q[:, 1] / .1215 + 2.5); y = q[:, 1] - (i - 2.5) * .1215; x = q[:, 0] + .082; a = np.arctan2(y, x); r = np.hypot(x, y); m = su.Mat(len(q), (.215, .024, .015), 0, .42); f = np.abs(np.sin(a * 3 + r * 18)); v = 1 - S(f * r, .0025, .0075); m.h -= .004 * v; m.c *= (1 - .65 * v)[:, None]; m.c = mix(m.c, (.02, .01, .01), .9 * (1 - S(r, .004, .008))); return m
    def primer(m, g, k):
        q = g.P[k] - o; i = np.round(q[:, 1] / .1215 + 2.5); y = q[:, 1] - (i - 2.5) * .1215; x = q[:, 0] + .082; r = np.hypot(x, y); on = g.N[k][:, 2] > .8; ring = np.exp(-((r - .0185) / .0022) ** 2) * on; m.c = mix(m.c, (.05, .035, .015), .85 * ring); m.h -= .003 * ring; m.c = mix(m.c, (.50, .42, .32), .7 * (1 - S(r, .0145, .0165)) * on); dot_ = (1 - S(r, .0050, .0070)) * on; m.c = mix(m.c, m.c * .3, dot_ * 0)
    return hull, end, primer
_h, _c, _p = crimp('ShellHolder'); P('ShellHolder', hull=_h, crimp=_c, brass=Lk('brass', seed=175, polish=.85, then=[_p]))
def padback(m, g, k):
    """The back of the pad: a field of crossed cuts inside a smooth border."""
    q = g.P[k] - SP['GP_ButtPad']; u, v = q[:, 0], q[:, 2]; c = su.checker(u, v, .030, 45, .74); e = np.minimum(.068 - np.abs(u), .200 - np.abs(v)); w = S(e, 0, .005) * (g.N[k][:, 1] < -.6); m.h -= (.0060 * (1 - c) * w).astype(np.float32); m.c = m.c * (1 - .55 * (1 - S(c, .1, .7)) * w)[:, None]; fr = np.exp(-(e / .003) ** 2) * (g.N[k][:, 1] < -.6); m.h -= .004 * fr; m.c *= (1 - .5 * fr)[:, None]
P('ButtPad', padback=Lk('rubber', seed=183, colour=(.110, .036, .020), dust=.30, then=padback))
