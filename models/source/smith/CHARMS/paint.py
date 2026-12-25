"""paint.py: the words the charms are painted with (the same as the parts' looks.py). A name is '<piece>.<part>' or, for all pieces, '<part>'. Colours of ano(), pho(), pol(), sat() are 0..255 as one sees them, the others linear; heights in studs.
Every place is told in the piece's own frame (kit axes) and carried to where the piece stands while it is painted: at()."""
import math, numpy as np, surface as su, marks as mk, ar15 as ar, smith, charms as parts
Lk = su.look; SP = smith.spots(list(parts.ALL)); U, D, B, F, R, L = parts.U, parts.D, parts.B, parts.F, parts.R, parts.L
at = lambda p, q: SP['GC_' + p] + np.asarray(q, float)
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
    o = SP['GC_' + p]
    def f(m, g, k):
        q = g.P[k] - o; t = (q[:, axis] - a) / (b - a) + .16 * nz(q, 9, 3, seed); c = su.ramp(np.clip(t, 0, 1), [(0, (.20, .17, .14)), (.25, (.16, .15, .21)), (.45, (.12, .16, .26)), (.62, (.24, .13, .16)), (.80, (.34, .22, .10)), (1.0, (.30, .27, .22))]); w = S(t, 0, .1) * (1 - S(t, .85, 1.0)) * much; lum = m.c.mean(1, keepdims=True) / np.maximum(np.median(m.c.mean(1)), 1e-4); m.c = mix(m.c, c * lum * .62, w)
    return f
def soot(p, axis, a, b, much=.7, seed=5): o = SP['GC_' + p][axis]; return ar.sooty(axis, a + o, b + o, much, seed)
def grooves(p, axis, places, half=.0030, deep=.003, dark=.7, where=None): o = SP['GC_' + p]; return ar.lines(axis, [q + o[axis] for q in places], half, deep, dark, (lambda P, N: where(P - o, N)) if where else None)
def seam(p, pairs, half=.0030, deep=.003, face=0): o = SP['GC_' + p]; return ar.seams([((a[0] + o[1], a[1] + o[2]), (b[0] + o[1], b[1] + o[2])) for a, b in pairs], half, deep, face)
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
    def f(m, g, k): P = g.P[k]; f1, _, _ = su.cells(P, size, 7); w = 1.0 if where is None else where(P - SP['GC_' + p], g.N[k]); q = S(f1, .15, .70) * w; m.h -= (deep * q).astype(np.float32); m.c *= (1 - dark * q)[:, None]
    return f
def dots(p, axis_u, axis_v, pitch, r, box_, face, deep=.0032):
    """A field of raised pips, in rows set against each other: (u0, u1, v0, v1) in the piece's own frame, on what looks along `face`."""
    o = SP['GC_' + p]; n = np.asarray(face, float)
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
            q = p - SP['GC_' + pc]; d = np.abs(q[:, b] - at_); on = (q[:, a] > lo) * (q[:, a] < hi) * (n @ np.asarray(face, float) > .3); t = np.abs(q[:, a] / .020 - np.round(q[:, a] / .020)) * .020; dip = (1 - S(d, .003, .010)) * on; m.h -= .0030 * dip; m.c *= (1 - .45 * dip)[:, None]; w = (1 - S(np.hypot(d, np.maximum(t - .0055, 0)), .0022, .0036)) * on; m.c = mix(m.c, (.46, .38, .24), .9 * w); m.h += .0032 * w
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

