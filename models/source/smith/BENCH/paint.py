"""The painted pictures of the BENCH set, into paint/. Run with a Python that has PIL and numpy: python3 paint.py [name ...]
Every picture comes as <name>_c (colour), <name>_h (height, 16 bit, .5 = the flat), <name>_r (roughness). Studs are the unit; row 0 is the far edge (small z) or the top."""
import math, os, subprocess, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter
H = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, H); from paint_places import DRILLS, SCREWS, CUTS
OUT = os.path.join(H, 'paint'); os.makedirs(OUT, exist_ok=True)
_f = subprocess.run(['fc-list', ':', 'file'], capture_output=True, text=True).stdout.replace(':', '').split('\n'); _f = {os.path.basename(x.strip()): x.strip() for x in _f if x.strip()}
def font(n, s): return ImageFont.truetype(_f[n], s)
S = lambda x, a, b: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
def lin(c): c = np.asarray(c, np.float32) / 255; return np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4).astype(np.float32)
def srgb(x): x = np.clip(x, 0, 1); return np.where(x <= .0031308, x * 12.92, 1.055 * np.power(np.maximum(x, 1e-9), 1 / 2.4) - .055)
def mix(a, b, t): t = np.asarray(t, np.float32)[..., None]; return np.asarray(a, np.float32) * (1 - t) + np.asarray(b, np.float32) * t

def noise(w, h, cx, cy=None, octaves=4, seed=0, fall=.5, tile=False):
    """0..1; cx, cy: how large a grain is, in texels, along and across. tile: it goes on at the right where it began at the left."""
    cy = cx if cy is None else cy; r = np.random.default_rng(seed); out = np.zeros((h, w), np.float32); amp, tot = 1., 0.
    for _ in range(octaves):
        nx, ny = max(2, int(math.ceil(w / cx)) + 3), max(2, int(math.ceil(h / cy)) + 3)
        if tile: nx = max(2, int(round(w / cx))); step = w / nx; a = r.random((ny, nx)).astype(np.float32); a = np.concatenate([a[:, -2:], a, a[:, :4]], 1); off = 2 * step
        else: step = cx; a = r.random((ny, nx)).astype(np.float32); off = cx
        x = (np.arange(w) + off) / step; y = (np.arange(h) + cy) / cy
        def ax(q, n): i = np.clip(np.floor(q).astype(int), 0, n - 2); t = (q - np.floor(q)).astype(np.float32); return i, t * t * (3 - 2 * t)
        i, t = ax(x, a.shape[1]); j, s = ax(y, a.shape[0]); b = a[:, i] * (1 - t) + a[:, i + 1] * t; b = b[j] * (1 - s)[:, None] + b[j + 1] * s[:, None]
        out += amp * b; tot += amp; amp *= fall; cx = max(cx / 2, 1.); cy = max(cy / 2, 1.)
    return out / tot

class Pic:
    """Colour (linear), height (studs over the flat), roughness, over a rectangle x0..x1, y0..y1 of studs."""
    def __init__(s, x0, x1, y0, y1, dpi):
        s.x0, s.x1, s.y0, s.y1, s.d = x0, x1, y0, y1, dpi; s.w, s.h = int(round((x1 - x0) * dpi)), int(round((y1 - y0) * dpi)); s.c = np.zeros((s.h, s.w, 3), np.float32); s.hh = np.zeros((s.h, s.w), np.float32); s.r = np.full((s.h, s.w), .6, np.float32)
        s.X = (x0 + (np.arange(s.w) + .5) / dpi)[None].repeat(s.h, 0).astype(np.float32); s.Y = (y0 + (np.arange(s.h) + .5) / dpi)[:, None].repeat(s.w, 1).astype(np.float32)
    def n(s, cx, cy=None, o=4, seed=0, fall=.5): return noise(s.w, s.h, cx * s.d, None if cy is None else cy * s.d, o, seed, fall)
    def box(s, x, y, r):
        a, b, c, e = (int(q) for q in ((x - r - s.x0) * s.d, (x + r - s.x0) * s.d + 1, (y - r - s.y0) * s.d, (y + r - s.y0) * s.d + 1)); return slice(max(c, 0), max(min(e, s.h), 0)), slice(max(a, 0), max(min(b, s.w), 0))
    def tint(s, col, t, where=None):
        k = where if where is not None else (slice(None), slice(None)); s.c[k] = mix(s.c[k], lin(col), t)
    def times(s, f, t, where=None): k = where if where is not None else (slice(None), slice(None)); s.c[k] *= (1 - t + t * np.asarray(f, np.float32))[..., None] if np.ndim(f) == 0 else 1 + np.asarray(t, np.float32)[..., None] * (np.asarray(f, np.float32) - 1)
    def line(s, a, b, wide, taper=.25):
        """How much of each texel a cut covers, from a to b, thinning out at its ends."""
        a, b = np.array(a, float), np.array(b, float); m = (a + b) / 2; k = s.box(m[0], m[1], np.linalg.norm(b - a) / 2 + wide + .03); X, Y = s.X[k], s.Y[k]
        if X.size == 0: return k, np.zeros(X.shape, np.float32)
        u = b - a; L = np.linalg.norm(u); u /= L; t = (X - a[0]) * u[0] + (Y - a[1]) * u[1]; d = np.abs((X - a[0]) * -u[1] + (Y - a[1]) * u[0]); w = wide * np.clip(np.minimum(t, L - t) / (taper * L + 1e-6), 0, 1) ** .6; w = np.where((t > 0) & (t < L), w, 0)
        return k, (np.clip((w - d) * s.d + .5, 0, 1) * (w > 0)).astype(np.float32)
    def out(s, name):
        im = Image.fromarray((srgb(s.c) * 255 + .5).astype(np.uint8)); im.save(os.path.join(OUT, name + '_c.png')); q = np.clip(.5 + s.hh / .2, 0, 1); Image.fromarray((q * 65535).astype(np.uint16)).save(os.path.join(OUT, name + '_h.png')); Image.fromarray((np.clip(s.r, 0, 1) * 255).astype(np.uint8)).save(os.path.join(OUT, name + '_r.png')); print(name, s.w, 'x', s.h, flush=True)

# ── wood ─────────────────────────────────────────────────────────────────────
OLD = ((172, 132, 90), (132, 94, 60), (78, 50, 30))            # light, middle, dark: oak that has been oiled for thirty years
def wood(L, W, d, seed=0, tone=OLD, rings=15., knots=0, flat=.5, tint=1., calm=0.):
    """One board, L studs along the rows and W across: (colour, height, roughness). The rings of a log cut by a flat saw: arches in the middle, straight lines beside them."""
    w, h = int(round(L * d)), int(round(W * d)); r = np.random.default_rng(1000 + seed); U = ((np.arange(w) + .5) / d)[None].repeat(h, 0).astype(np.float32); V = ((np.arange(h) + .5) / d)[:, None].repeat(w, 1).astype(np.float32)
    n = lambda cx, cy, o, k, f=.5: noise(w, h, cx * d, cy * d, o, seed * 31 + k, f)
    vc = W * r.uniform(.2, .8) + (n(4., 9., 2, 1) - .5) * .7 * W; v = V - vc + (n(1.1, .30, 3, 2) - .5) * .10
    kn = np.zeros((h, w), np.float32); swirl = np.zeros((h, w), np.float32)
    for _ in range(knots):
        ku, kv, kr = r.uniform(.05, .95) * L, r.uniform(.15, .85) * W, r.uniform(.03, .065); du, dv = (U - ku), (V - kv); q = np.hypot(du * .62, dv) + (n(.12, .05, 2, 40) - .5) * .02
        push = np.exp(-(du / (kr * 6.5)) ** 2) * np.exp(-(dv / (kr * 3.4)) ** 2); v = v - np.sign(dv + 1e-6) * push * kr * 1.5; e = S(q, kr * 1.25, kr * .75); kn = np.maximum(kn, e); swirl += S(q, kr * 2.6, kr) * (.5 + .5 * np.cos(q * 210)) * .55
    deep = (.05 + flat * .5) * (.35 + 1.3 * n(3.2, 9., 2, 3)); R = np.sqrt(v * v + deep * deep) * rings + (n(2.6, .16, 3, 4) - .5) * 1.1; p = R - np.floor(R); late = S(p, .35, .93) * S(p, 1., .955); wide = .55 + .45 * n(1.6, .5, 2, 5)
    fib = n(.55, .010, 2, 6, .6); hair = n(.17, .006, 1, 7); pore = S(hair, .70, .84) * (.35 + .65 * (1 - late)) * S(n(.9, .2, 2, 8), .25, .6); big = n(1.7, .34, 4, 9); slow = n(3.5, 1.5, 2, 10)
    a, b, c = (lin(q) * tint for q in tone); t = np.clip(.10 + .60 * late * wide + .34 * (big - .35) + .50 * (fib - .5), 0, 1); col = np.where((t < .5)[..., None], mix(a, b, t * 2), mix(b, c, t * 2 - 1)); col *= (.80 + .40 * slow)[..., None]
    col = mix(col, c * .55, np.clip(pore * .55, 0, 1)); col = mix(col, c * .75, np.clip(swirl, 0, 1)); col = mix(col, c * .38, kn * .9)
    ht = -.0035 * pore + .0030 * (late * wide - .3) + .002 * (fib - .5) - .004 * kn; ro = .56 + .10 * (fib - .5) + .10 * pore + .12 * (big - .5) - .08 * late * wide
    return col.astype(np.float32), ht.astype(np.float32), ro.astype(np.float32)

def endgrain(W, Hh, d, seed=0, tone=OLD):
    """The sawn end: rings as arcs, rays, small cracks from the heart, dark because it drinks."""
    w, h = int(round(W * d)), int(round(Hh * d)); r = np.random.default_rng(seed); x = ((np.arange(w) + .5) / d)[None].repeat(h, 0); y = ((np.arange(h) + .5) / d)[:, None].repeat(w, 1); cx, cy = r.uniform(.2, .8) * W, Hh + r.uniform(.15, .8); dx, dy = x - cx, y - cy; q = np.hypot(dx, dy) + (noise(w, h, .3 * d, None, 3, seed) - .5) * .05; an = np.arctan2(dy, dx)
    p = q * 15; p -= np.floor(p); late = S(p, .3, .9) * S(p, 1, .93); fine = noise(w, h, .02 * d, None, 2, seed + 1); ray = S(np.sin(an * 190 + noise(w, h, .2 * d, None, 2, seed + 2) * 5), .86, 1.); a, b, c = (lin(q_) for q_ in tone); t = np.clip(.42 + .4 * late + .4 * (fine - .5), 0, 1); col = np.where((t < .5)[..., None], mix(a, b, t * 2), mix(b, c, t * 2 - 1)) * .62; col = mix(col, a * .8, ray * .3); ht = .004 * (late - .5) + .003 * (fine - .5); saw = noise(w, h, .012 * d, 1.2 * d, 1, seed + 5); ht += (saw - .5) * .004
    for _ in range(3):
        an0 = r.uniform(-2.4, -.7); e = np.abs(np.sin(an - an0)) * q; s = S(e, .012, .003) * S(q, .15, .3) * S(q, r.uniform(.6, 1.1), .5) * (np.cos(an - an0) > 0); col = mix(col, c * .2, s * .9); ht -= .02 * s
    return col.astype(np.float32), ht.astype(np.float32), np.full((h, w), .78, np.float32)

def scratches(p, rng, many, x, y, long, wide, lean=None, light=(196, 158, 112), deep=.006, dark=.0, power=(.3, .9)):
    for _ in range(many):
        a = np.array((rng.uniform(*x), rng.uniform(*y))); t = rng.uniform(0, math.pi) if lean is None else rng.normal(*lean); l = rng.uniform(*long); k, m = p.line(a, a + l * np.array((math.cos(t), math.sin(t))), rng.uniform(*wide), .4); m = m * rng.uniform(*power); p.tint(light if rng.random() >= dark else (38, 24, 15), m, k); p.hh[k] -= deep * m; p.r[k] += .12 * m

def dents(p, rng, many, x, y, r):
    for _ in range(many):
        a, b, q = rng.uniform(*x), rng.uniform(*y), rng.uniform(*r); k = p.box(a, b, q * 1.6); d = np.hypot((p.X[k] - a) * rng.uniform(.6, 1.), p.Y[k] - b) / q; m = S(d, 1., .2); p.hh[k] += -.006 * m; p.times(.62, m * .8, k); p.r[k] -= .08 * m

def drill(p, x, y, r, rng):
    k = p.box(x, y, r * 3.2); d = np.hypot(p.X[k] - x, p.Y[k] - y); an = np.arctan2(p.Y[k] - y, p.X[k] - x); spl = r * (1.12 + .3 * np.abs(np.sin(an * 2.5 + rng.random() * 6)) * np.exp(-((np.sin(an)) / .5) ** 2)); p.tint((190, 150, 104), S(d, spl * 1.25, spl) * .55, k); p.tint((14, 9, 6), S(d, r * 1.08, r * .92), k); p.hh[k] -= .05 * S(d, r * 1.05, r * .8); p.r[k] = np.maximum(p.r[k], .85 * S(d, r * 1.1, r))

# ── the top: seen from above, its front edge folded up into the same plane (z 2.42 .. 2.80 is the edge from its upper corner down) ──
Z = [-2.6, -1.596, -.592, .412, 1.416, 2.42]; TOPD = 190
def top():
    p = Pic(-7.2, 7.2, -2.6, 2.8, TOPD); rng = np.random.default_rng(75); tones = [((160, 122, 84), (120, 85, 54), (70, 45, 28)), ((176, 136, 94), (136, 98, 62), (82, 54, 32)), ((164, 122, 80), (124, 86, 54), (72, 46, 28)), ((178, 140, 98), (138, 101, 66), (84, 56, 34)), ((176, 134, 90), (134, 94, 58), (78, 50, 30))]
    for i in range(5):
        z0, z1 = Z[i], Z[i + 1] if i < 4 else 2.8; a, b = int(round((z0 + 2.6) * TOPD)), int(round((z1 + 2.6) * TOPD)); c, h, r = wood(14.4, (b - a) / TOPD, TOPD, 11 + i * 7, tones[i], [14, 12, 16, 13, 12][i], [3, 2, 3, 2, 3][i], [.4, .7, .3, .6, .55][i], [.94, 1.02, .92, 1.03, 1.][i]); c = c[:b - a, :p.w]; p.c[a:b] = c; p.hh[a:b] = h[:b - a, :p.w]; p.r[a:b] = r[:b - a, :p.w]
    X, Y = p.X, p.Y; cloud = p.n(1.6, 1.1, 5, 2, .55); mid = p.n(.5, .35, 5, 3, .55); fine = p.n(.07, .05, 3, 4)
    # thirty years of hands, oil and dust: dark and greasy in the low places, rubbed where the arms lie
    p.times(.50, S(cloud * .7 + mid * .4, .52, .80) * .9); p.times(.66, S(np.abs(X), 5.2, 7.4) * .8); p.times(.55, S(Y, -1.5, -2.35) * .85)
    arm = np.exp(-((X + 2.15) / 1.15) ** 2) + np.exp(-((X - 1.55) / 1.2) ** 2) + .25; rub = np.clip(arm, 0, 1) * S(Y, 1.55, 2.35) * S(Y, 2.70, 2.52) * (.55 + .6 * mid); lip = S(np.abs(Y - 2.42), .115, .02) * (.45 + .65 * np.clip(arm, 0, 1)) * (.5 + .7 * mid)
    p.c = mix(p.c, p.c * 1.22 + lin((58, 44, 30)), np.clip(rub, 0, 1) * .75); p.c = mix(p.c, p.c * 1.5 + lin((92, 74, 52)), np.clip(lip * 1.2, 0, 1) * .95); p.r -= .22 * np.clip(rub + lip * .6, 0, 1); p.hh *= (1 - .6 * np.clip(rub + lip, 0, 1)); p.times(.55, S(Y, 2.56, 2.78) * (.5 + .6 * mid))
    # dirt beside every gap
    for z in Z[1:5]: d = np.abs(Y - z); p.tint((26, 17, 11), S(d + (mid - .5) * .05, .055, .012) * .85); p.times(.7, S(d + (mid - .5) * .16, .16, .02) * .7)
    # oil that went under the mat's edge, and round the oil can's foot
    for x, z, rx, rz, q, s in ((3.72, .25, .52, .75, .85, 1), (3.45, -.75, .30, .34, .6, 2), (1.35, 1.52, .62, .17, .75, 3), (-5.55, .72, .42, .36, .8, 4), (4.6, 1.95, .26, .2, .5, 5), (-4.25, -.35, .22, .5, .55, 6)):
        k = p.box(x, z, max(rx, rz) * 1.8); d = np.hypot((X[k] - x) / rx, (Y[k] - z) / rz) + (noise(X[k].shape[1], X[k].shape[0], .35 * TOPD, .12 * TOPD, 5, s) - .5) * 1.1; m = S(d, 1.05, .55); p.times(.40, m * q, k); p.r[k] -= .20 * m * q; p.times(.7, S(np.abs(d - .95), .14, 0) * q * .7, k)
    # the mug's ring, faint, twice; the ring a hot pot has burnt
    for x, z, r, q, wd in ((-5.12, -.55, .30, .35, .018), (-4.72, -1.0, .30, .25, .016), (2.52, 1.90, .27, 1., .030)):
        k = p.box(x, z, r * 1.7); d = np.hypot(X[k] - x, Y[k] - z); an = np.arctan2(Y[k] - z, X[k] - x); nn = noise(X[k].shape[1], X[k].shape[0], .12 * TOPD, None, 4, int(x * 9) + 90); d = d + (nn - .5) * .02; part = np.clip((.80 if q == 1. else .55) + .45 * np.cos(an - x) + 1.2 * (nn - .5), .15, 1); m = S(np.abs(d - r), wd * 1.6, wd * .4) * part
        if q == 1.: p.tint((104, 62, 32), S(np.abs(d - r), .13, .01) * .55 * part + S(d, r, r * .6) * .22, k); p.tint((20, 13, 9), m * .93, k); p.hh[k] -= .006 * m; p.r[k] += .25 * m
        else: p.times(.42, m * q * 1.6, k)
    # where a hot iron was put down
    for x, z, t in ((1.62, 2.16, .3), (3.18, 1.62, -.5), (-5.0, 1.98, .9)): k = p.box(x, z, .2); u = (X[k] - x) * math.cos(t) + (Y[k] - z) * math.sin(t); v = -(X[k] - x) * math.sin(t) + (Y[k] - z) * math.cos(t); d = np.hypot(u / .11, v / .022); p.tint((112, 70, 38), S(d, 2.4, .8) * .5, k); p.tint((22, 14, 10), S(d, 1.15, .7) * .9, k); p.hh[k] -= .008 * S(d, 1.1, .5)
    # paint, where the cans stand: a haze that ends at the edge of something that lay there, drips, runs
    def haze(x, z, r, col, q, edge=None):
        k = p.box(x, z, r * 1.5); d = np.hypot(X[k] - x, Y[k] - z) / r; g = noise(X[k].shape[1], X[k].shape[0], 2.2, None, 1, int(abs(x * 77))); m = np.clip(S(d, 1.3, .1) * q * 1.5 + (g - .72) * S(d, 1.45, .5), 0, 1) * (d < 1.45)
        if edge: a, b, w, h = edge; m = m * (1 - (np.abs(X[k] - a) < w) * (np.abs(Y[k] - b) < h))
        p.tint(col, m, k); p.r[k] += .1 * m
    haze(-5.95, -1.72, .62, (186, 110, 44), .50, (-6.02, -1.62, .30, .20)); haze(-4.35, -1.80, .5, (196, 188, 166), .42, (-4.35, -1.72, .16, .4)); haze(-6.75, -1.35, .4, (92, 108, 74), .42)
    cols = [(214, 122, 44), (206, 200, 180), (92, 112, 70), (66, 82, 104), (150, 74, 44)]
    for i in range(64):
        x = rng.normal(-5.55, .85); z = rng.uniform(-2.2, -1.25) if i < 34 else rng.uniform(-1.3, .1); x = x if x > -7.1 else -6.4; r = rng.choice([.008, .014, .022, .034, .05], p=[.38, .3, .2, .08, .04]); c = cols[rng.integers(5)]; k = p.box(x, z, r * 1.6 + .01); an = np.arctan2(Y[k] - z, X[k] - x); d = np.hypot(X[k] - x, Y[k] - z) / (r * (1 + .10 * np.sin(an * 3 + i) + .06 * np.sin(an * 7 + 2 * i))); m = S(d, 1.06, .94); p.times(.6, S(d, 1.35, 1.) * .6, k); p.tint(c, m * .95, k); p.hh[k] += .008 * S(d, 1.05, .5) - .003 * S(d, .75, .2); p.r[k] = p.r[k] * (1 - m) + .34 * m
    for x, z, l, w, c in ((-6.35, -1.72, .34, .020, 0), (-5.30, -1.92, .5, .024, 1), (-4.92, -1.55, .26, .016, 3)):      # a run
        k, m = p.line((x, z), (x + .06, z + l), w, .06); p.tint(cols[c], m * .95, k); p.hh[k] += .007 * m; p.r[k] = p.r[k] * (1 - m) + .34 * m
    # tools: a saw gone too deep by the front edge, knives, a drill through the work, a hammer beside the nail
    for a, b, w in CUTS: k, m = p.line(a, b, w * 1.3, .15); p.tint((74, 49, 30), m * .55, k)
    scratches(p, rng, 200, (-7.1, 7.1), (-2.2, 2.4), (.08, .9), (.002, .0045), (0., .7), power=(.08, .42)); scratches(p, rng, 70, (-1.0, 4.4), (1.5, 2.35), (.08, .45), (.0025, .005), None, power=(.15, .55)); scratches(p, rng, 60, (-7, 7), (-2.2, 2.4), (.05, .3), (.003, .006), None, dark=1., power=(.3, .7))
    dents(p, rng, 90, (-7, 7), (-2.2, 2.35), (.012, .035)); dents(p, rng, 9, (3.4, 4.5), (1.45, 2.2), (.02, .035))
    for x, z, r in DRILLS: drill(p, x, z, r, rng)
    # screws: a sunk ring round each, the head itself is a small mesh
    for x, z in SCREWS: k = p.box(x, z, .16); d = np.hypot(X[k] - x, Y[k] - z); p.tint((20, 13, 9), S(d, .066, .052) * .95, k); p.times(.6, S(d, .12, .05) * .7, k); p.hh[k] -= .02 * S(d, .064, .05)
    # a pencil line somebody measured with
    for a, b in (((-.45, 1.56), (.98, 1.555)), ((-.45, 1.52), (-.45, 1.60)), ((.02, 1.53), (.02, 1.585)), ((.50, 1.53), (.50, 1.585)), ((.98, 1.52), (.98, 1.60))): k, m = p.line(a, b, .005, .02); p.tint((54, 48, 44), m * .55, k); p.r[k] -= .1 * m
    # dust in the back
    p.tint((122, 108, 90), S(Y + (mid - .5) * .4, -1.9, -2.3) * .35 * (.4 + fine)); p.times(.90, 1 - fine * .9); p.r = np.clip(p.r, .33, .95); p.out('top')

# ── the mat ──────────────────────────────────────────────────────────────────
def mat():
    d = 190; p = Pic(-4.05, 3.35, -1.38, 1.38, d); X, Y = p.X, p.Y; rng = np.random.default_rng(4); cloud, mid, fine = p.n(1.3, None, 5, 1, .55), p.n(.35, None, 4, 2), noise(p.w, p.h, 2.4, None, 2, 3, .6)
    p.c = mix(lin((50, 62, 54)), lin((66, 80, 68)), S(cloud, .3, .7)); p.c *= (.82 + .36 * fine)[..., None]; p.r[:] = .80 + .1 * (fine - .5) - .10 * S(cloud, .5, .75); p.hh = .003 * (fine - .5)
    # rubbed pale where the work lies, dark where the oil went
    gun = np.exp(-(Y / .55) ** 2 - ((X + .35) / 2.6) ** 2); p.c = mix(p.c, lin((92, 104, 90)), np.clip(gun * (mid - .25), 0, 1) * .55)
    for x, z, rx, rz, q, s in ((1.85, .72, .55, .36, .75, 1), (2.9, -.2, .3, .5, .45, 2), (-2.6, .85, .32, .2, .45, 3), (.3, -.95, .5, .18, .35, 4)): dd = np.hypot((X - x) / rx, (Y - z) / rz) + (p.n(.28, None, 5, 20 + s, .55) - .5) * 1.2; m = S(dd, 1.05, .6); p.times(.55, m * q); p.r -= .32 * m * q; p.times(.75, S(np.abs(dd - 1.), .10, 0) * q * .6)
    # half studs, thin and nearly gone
    for x in np.arange(-3.55, 3.2, 1.): p.tint((132, 142, 108), S(np.abs(X - x), .010, .004) * S(mid + .1 * fine, .38, .58) * .38 * (np.abs(Y) < 1.22))
    for z in (-1., 0., 1.): p.tint((132, 142, 108), S(np.abs(Y - z), .010, .004) * S(mid + .1 * fine, .38, .58) * .38 * (X > -3.88) * (X < 3.18))
    # cuts that closed again
    scratches(p, rng, 80, (-3.9, 3.2), (-1.2, 1.25), (.10, 1.1), (.0022, .005), (.05, .6), light=(104, 118, 100), deep=.004, power=(.12, .55)); scratches(p, rng, 22, (.6, 2.4), (.2, .9), (.15, .55), (.003, .005), (1.45, .12), light=(112, 124, 104), deep=.006, power=(.25, .7)); scratches(p, rng, 40, (-3.9, 3.2), (-1.2, 1.25), (.05, .3), (.003, .006), None, light=(30, 38, 33), power=(.3, .8))
    e = np.minimum.reduce([X + 4.05, 3.35 - X, Y + 1.38, 1.38 - Y]); p.c = mix(p.c, lin((104, 112, 98)), S(e + (mid - .5) * .06, .05, .012) * .5); p.tint((126, 116, 98), S(p.n(.9, .5, 4, 9), .55, .8) * .16)
    for i in range(14): x, z, r = rng.uniform(-3.9, 3.2), rng.uniform(-1.25, 1.25), rng.uniform(.005, .013); k = p.box(x, z, .05); q = np.hypot(X[k] - x, Y[k] - z); p.tint([(168, 164, 146), (168, 108, 56), (30, 32, 30), (30, 32, 30)][i % 4], S(q, r * 1.1, r * .8) * .7, k)
    p.out('mat')

# ── boards for everything else: eight planks of 8 x 1, then eight ends of 1 x 1 ──
def planks():
    d = 150; p = Pic(0, 8, 0, 9, d); rng = np.random.default_rng(12)
    for i in range(8): c, h, r = wood(8, 1, d, 60 + i, OLD, [13, 17, 11, 14, 16, 12, 15, 13][i], [2, 1, 3, 2, 0, 2, 1, 3][i], [.5, .2, .7, .5, .3, .6, .4, .5][i]); p.c[i * d:(i + 1) * d] = c; p.hh[i * d:(i + 1) * d] = h; p.r[i * d:(i + 1) * d] = r
    for i in range(8): c, h, r = endgrain(1, 1, d, 5 + i); p.c[8 * d:, i * d:(i + 1) * d] = c; p.hh[8 * d:, i * d:(i + 1) * d] = h; p.r[8 * d:, i * d:(i + 1) * d] = r
    k = slice(0, 8 * d); cl = p.n(1.2, .8, 5, 3, .55); p.c[k] *= (1 - .45 * S(cl[k], .5, .8))[..., None]; scratches(p, rng, 300, (0, 8), (0, 8), (.06, .6), (.0025, .005), (0, .6), power=(.08, .4)); scratches(p, rng, 60, (0, 8), (0, 8), (.06, .5), (.003, .007), None, dark=1., power=(.3, .8)); dents(p, rng, 130, (0, 8), (0, 8), (.012, .03)); p.out('planks')

# ── the shelf's lip with its word ────────────────────────────────────────────
def lip():
    d = 300; p = Pic(-7.2, 7.2, 0, .5, d); c, h, r = wood(14.4, .5, d, 91, ((184, 144, 100), (146, 105, 68), (88, 58, 36)), 13, 1, .3); p.c, p.hh, p.r = c, h, r; X, Y = p.X, p.Y; rng = np.random.default_rng(6); mid = p.n(.5, .2, 5, 2)
    p.times(.5, S(mid + p.n(1.7, .8, 3, 3) * .5, .72, 1.02) * .8); p.times(.55, S(Y, .33, .46) * (.4 + .8 * mid)); e = S(np.abs(Y - .10), .045, .01) * S(mid, .3, .6); p.c = mix(p.c, p.c * 1.25 + lin((64, 50, 34)), e * .7); p.r -= .12 * e
    # burnt in with a hot iron: one letter at a time, not all as deep
    f = font('Caladea-Bold.ttf', int(.150 * d)); word = 'GUNSMITH'; gap = .034 * d; L = [f.getlength(q) for q in word]; x = p.w / 2 - (sum(L) + gap * 7) / 2; im = Image.new('L', (p.w, p.h), 0); q = Image.new('L', (p.w, p.h), 0)
    for i, (ch, l) in enumerate(zip(word, L)):
        t = Image.new('L', (int(l) + 60, 120), 0); ImageDraw.Draw(t).text((30, 60), ch, font=f, fill=[255, 235, 250, 225, 250, 240, 250, 230][i], anchor='lm'); t = t.rotate([1.2, -1, .5, -1.4, .8, 0, 1.3, -.7][i], resample=Image.BICUBIC); im.paste(255, (int(x) - 30, int(.217 * d) - 60 + [0, 1, -1, 0, 1, 0, -1, 1][i]), t); x += l + gap
    a = np.asarray(im.filter(ImageFilter.GaussianBlur(.8))).astype(np.float32) / 255; g = np.asarray(im.filter(ImageFilter.GaussianBlur(9))).astype(np.float32) / 255; p.tint((92, 54, 28), np.clip(g * 1.1, 0, .7)); p.tint((20, 12, 8), np.clip(a * 1.05, 0, .97)); p.hh -= .012 * a; p.r += .2 * a
    for i in range(10): x, y = -1.6 + i * .36, .35; k = p.box(x, y, .08); q = np.hypot(X[k] - x, (Y[k] - y - .02) * .7); p.tint((24, 18, 16), S(q, .045, .01) * .7, k)          # rust under every nail
    scratches(p, rng, 90, (-7.2, 7.2), (0, .5), (.05, .5), (.002, .005), (0, .4), power=(.2, .6)); p.out('lip')

# ── one sheet of the pegboard: 5.333 x 6.5, holes are meshes ─────────────────
def peg():
    d = 110; p = Pic(0, 5.3333, 0, 6.5, d); X, Y = p.X, p.Y; cloud, mid, fine = p.n(1.5, None, 5, 3, .55), p.n(.3, None, 4, 4), noise(p.w, p.h, 2.2, None, 2, 5)
    p.c = mix(lin((92, 104, 94)), lin((112, 122, 108)), S(cloud, .3, .7)); p.c *= (.88 + .24 * fine)[..., None]; p.r = .62 + .16 * (mid - .5); p.hh = .003 * (fine - .5) + .002 * (mid - .5)
    roll = noise(p.w, p.h, 1.1 * d, .03 * d, 2, 8); p.c *= (.95 + .1 * roll)[..., None]; e = np.minimum.reduce([X, 5.3333 - X, Y, 6.5 - Y]); worn = S(e + (mid - .5) * .16, .05, .0); p.tint((96, 66, 42), worn * .85); p.hh -= .003 * worn
    chips = S(p.n(.16, None, 4, 9, .6), .73, .78) * S(cloud, .35, .6); p.tint((104, 74, 48), chips * .8); p.times(.62, S(p.n(.9, 1.6, 4, 11), .52, .8) * .7); run = noise(p.w, p.h, .05 * d, 2.4 * d, 3, 12); p.times(.72, S(run, .60, .8) * .5); rng = np.random.default_rng(2); scratches(p, rng, 60, (0, 5.3), (0, 6.5), (.1, .7), (.004, .009), None, light=(134, 140, 126), power=(.2, .6)); p.out('peg')

# ── the drawer's felt: goes on at its right side where its left begins ───────
def felt():
    d = 190; p = Pic(0, 3.89, 0, 1.96, d); rng = np.random.default_rng(3); X, Y = p.X, p.Y; w, h = p.w, p.h; big, mid = noise(w, h, 1.0 * d, .6 * d, 4, 1, .55, True), noise(w, h, .22 * d, None, 4, 2, .55, True); f1, f2 = noise(w, h, 1.6, None, 1, 3, .5, True), noise(w, h, 3.2, None, 2, 4, .5, True); f = .55 * f1 + .45 * f2 + .12 * S(noise(w, h, 7, 1.6, 1, 6, .5, True), .7, .9) + .12 * S(noise(w, h, 1.6, 7, 1, 7, .5, True), .7, .9)
    p.c = mix(lin((66, 76, 82)), lin((82, 93, 99)), S(big, .1, .9)); p.c *= (.62 + .74 * f)[..., None]; p.r[:] = .95; p.hh = .006 * (f - .5)
    p.c = mix(p.c, lin((104, 112, 114)), S(mid, .52, .74) * .16); p.times(.7, S(noise(w, h, .5 * d, None, 4, 8, .55, True), .50, .80) * .4)
    dust = S(noise(w, h, .12 * d, None, 5, 5, .62, True), .40, .82) * (.25 + .75 * np.maximum(S(Y, 1.55, 1.9), S(Y, .35, .05))); p.tint((158, 148, 130), dust * .62)
    def wrap(a, b, wide, light, q):
        for o in (-3.89, 0, 3.89): k, m = p.line((a[0] + o, a[1]), (b[0] + o, b[1]), wide, .35); p.tint(light, m * q, k); p.hh[k] -= .004 * m * q
    for i in range(38): a = np.array((rng.uniform(0, 3.89), rng.uniform(.08, 1.9))); t = rng.normal(0, .7) if i % 3 else rng.uniform(0, 3.1); wrap(a, a + rng.uniform(.08, .6) * np.array((math.cos(t), math.sin(t))), rng.uniform(.004, .008), (118, 126, 128) if i % 4 else (30, 34, 38), rng.uniform(.3, .75))
    for i in range(64): x, y, r = rng.uniform(0, 3.89), rng.uniform(.03, 1.93), rng.uniform(.003, .010); k = p.box(x, y, .04); q = np.hypot(X[k] - x, Y[k] - y); p.tint([(196, 186, 164), (190, 158, 92), (120, 96, 70)][i % 3], S(q, r * 1.2, r * .7) * .62, k)       # lint, filings, a splinter
    p.times(.45, np.maximum(S(Y, .16, .0), S(Y, 1.86, 1.96)) * .8); p.out('felt')            # the shadow of the back and of the front, painted: the sides have none, the picture is used twice

# ── the drawer's front: its upper edge (0 .. .14), its face (.14 .. .74), below (.74 .. .9); the sides' tails come through at both ends ──
def dove(p, x0, sgn, y0, y1, n, deep, seed, pins=False):
    """End grain in wedges at a board's end: x0 the end, sgn which way the board goes on."""
    X, Y = p.X, p.Y; k = (slice(None), slice(None)); hgt = (y1 - y0) / n; c, h, r = endgrain(1, .8, int(p.d), seed); m = np.zeros((p.h, p.w), np.float32); ln = np.zeros((p.h, p.w), np.float32); t = np.clip((X - x0) * sgn / deep, 0, 1); inn = ((X - x0) * sgn < deep) & ((X - x0) * sgn > -.01) & (Y > y0) & (Y < y1)
    for i in range(n):
        cy = y0 + (i + .5) * hgt; half = hgt * (.34 - .10 * (t if not pins else 1 - t)); d = np.abs(Y - cy) - half; m = np.maximum(m, S(d, .004, -.004) * inn); ln = np.maximum(ln, S(np.abs(d), .010, .003) * inn)
    ln = np.maximum(ln, S(np.abs((X - x0) * sgn - deep), .010, .003) * (Y > y0) * (Y < y1)); hh, ww = c.shape[:2]; iy = (np.arange(p.h) % hh); ix = (np.arange(p.w) % ww); e = c[iy][:, ix] * 1.25; p.c = p.c * (1 - m[..., None]) + e * m[..., None]; p.tint((20, 13, 8), ln * .9); p.hh -= .008 * ln
def front():
    d = 220; p = Pic(0, 8, 0, .9, d); c, h, r = wood(8, .9, d, 140, ((180, 138, 94), (140, 100, 63), (82, 53, 32)), 15, 1, .5, 1.); p.c, p.hh, p.r = c, h, r; X, Y = p.X, p.Y; rng = np.random.default_rng(9); mid, cloud = p.n(.4, .2, 5, 1), p.n(1.6, .8, 5, 2, .55)
    dove(p, 0, 1, .14, .74, 3, .11, 40); dove(p, 8, -1, .14, .74, 3, .11, 41); p.times(.5, S(cloud * .7 + mid * .4, .52, .8) * .8); p.times(.6, S(Y, .60, .80) * (.4 + .8 * mid)); e = S(np.abs(Y - .14), .05, .008) * S(mid, .3, .6); p.c = mix(p.c, p.c * 1.3 + lin((74, 58, 40)), e * .8); p.r -= .14 * e
    for x in (2.1, 5.9): q = np.hypot((X - x) / .75, (Y - .40) / .30) + (mid - .5) * .7; p.times(.5, S(q, 1.1, .5) * .8); p.r -= .18 * S(q, 1.1, .5); q = np.hypot((X - x) / .5, (Y - .10) / .10) + (mid - .5) * .6; p.c = mix(p.c, p.c * 1.3 + lin((66, 52, 36)), S(q, 1.1, .4) * .7); p.r -= .15 * S(q, 1.1, .4)      # greasy round the pulls, rubbed above them
    p.times(.6, S(np.hypot((X - 4) / .62, (Y - .42) / .24) + (mid - .5) * .4, 1.1, .8) * .6); scratches(p, rng, 130, (0, 8), (0, .8), (.05, .6), (.002, .005), (0, .6), power=(.12, .5)); dents(p, rng, 34, (0, 8), (.05, .75), (.012, .03)); p.out('front')
def side():
    d = 200; p = Pic(0, 2, 0, .6, d); c, h, r = wood(2, .6, d, 150, ((166, 126, 84), (128, 90, 56), (76, 48, 29)), 13, 0, .3); p.c, p.hh, p.r = c, h, r; dove(p, 0, 1, .1, .54, 3, .13, 44, True); dove(p, 2, -1, .1, .54, 3, .13, 45, True); mid = p.n(.3, .2, 5, 1); p.times(.55, S(mid, .5, .75) * .7); e = S(p.Y, .11, .05) * S(mid, .3, .55); p.c = mix(p.c, p.c * 1.3 + lin((60, 48, 32)), e * .6); p.out('side')
# ── the loading block: its back (0 .. .22), its top (.22 .. .72), its front (.72 .. .94) ──
def block():
    d = 260; p = Pic(0, 3.1, 0, .94, d); c, h, r = wood(3.1, .94, d, 170, ((190, 146, 98), (150, 106, 66), (92, 58, 34)), 20, 0, .4); p.c, p.hh, p.r = c, h, r; X, Y = p.X, p.Y; mid = p.n(.3, .12, 5, 1); rng = np.random.default_rng(3); p.r -= .14
    for i in range(20): x, y = .2 + (i % 10) * .3, .22 + (.14 if i < 10 else .36); q = np.hypot(X - x, Y - y); p.times(.42, S(q + (mid - .5) * .03, .105, .062) * .8); p.tint((206, 168, 116), S(np.abs(q - .074), .009, .002) * .35)
    p.times(.55, S(mid, .52, .8) * .7); e = np.maximum(S(np.abs(Y - .72), .035, .006), S(np.abs(Y - .22), .035, .006)) * S(mid, .3, .55); p.c = mix(p.c, p.c * 1.3 + lin((74, 58, 40)), e * .75); scratches(p, rng, 40, (0, 3.1), (.2, .9), (.04, .3), (.002, .004), (0, .7), power=(.15, .5)); dents(p, rng, 14, (0, 3.1), (.25, .9), (.01, .02)); p.out('block')
# ── cloth, a twill with a stripe, oil in it ──
def rag():
    d = 120; p = Pic(0, 2.4, 0, 2.4, d); X, Y = p.X, p.Y; tw = noise(p.w, p.h, 2, None, 1, 1); p.c[:] = lin((158, 148, 128)); st = S(np.abs(((X + .02) % .4) - .2), .035, .03) + S(np.abs(((Y + .1) % .4) - .2), .035, .03); p.tint((64, 78, 104), np.clip(st, 0, 1) * .6); p.c *= (.72 + .5 * tw)[..., None]; p.times(.4, S(p.n(.6, None, 5, 2, .55), .5, .74) * .9); p.r[:] = .95; p.hh = .006 * (tw - .5); p.out('rag')

# ── small swatches many small meshes share ───────────────────────────────────
def trims():
    def pic(w, h, d): return Pic(0, w, 0, h, d)
    p = pic(1.6, .05, 200); n = p.n(.10, .04, 4, 1); p.c[:] = lin((206, 202, 186)); p.c *= (.82 + .36 * p.n(.03, None, 2, 2))[..., None]; p.tint((112, 120, 106), S(n + .25 * np.abs(p.Y / .05 - .5), .56, .70) * .8); p.r[:] = .7; p.out('stroke')                      # white paint on the board, dry brush
    p = pic(2.8, .03, 200); n = p.n(.35, .1, 5, 5); p.c[:] = lin((136, 145, 114)); p.c *= (.84 + .32 * p.n(.03, None, 2, 2))[..., None]; p.tint((66, 78, 67), S(n, .40, .64) * .88); p.r[:] = .74; p.out('print')                                                    # a printed line on rubber
    p = pic(.3, .3, 160); p.c[:] = lin((142, 151, 120)); p.c *= (.70 + .44 * p.n(.03, None, 3, 2))[..., None]; p.r[:] = .74; p.out('ink')
    p = pic(.16, .16, 260); d = np.hypot(p.X - .08, p.Y - .08); p.c[:] = lin((16, 13, 11)); p.tint((92, 76, 58), S(p.Y, .10, .15) * S(d, .05, .066)); p.tint((58, 62, 54), S(d, .068, .078)); p.r[:] = .9; p.out('hole')                                               # a hole in the board: dark, light on its lower wall
    p = pic(.2, .2, 260); X, Y = p.X - .1, p.Y - .1; d = np.hypot(X, Y); n = p.n(.05, None, 4, 3); p.c = mix(lin((150, 141, 126)), lin((98, 78, 58)), S(n, .40, .66)); p.hh = .012 * S(d, .1, .04); slot = S(np.abs(Y + .1 * X), .0125, .0085) * S(d, .096, .088); p.tint((14, 11, 9), slot); p.hh -= .02 * slot; p.times(.35, S(d, .082, .1)); p.r = .42 + .4 * S(n, .40, .66); p.out('screw')
    p = pic(.6, .03, 120); p.c[:] = lin((30, 20, 13)); p.c *= (.6 + .8 * p.n(.05, .01, 2, 1))[..., None]; p.r[:] = .92; p.out('cut')

def words():
    # LOT 40, stenciled: white is letter; bridges as in a cut sheet
    im = Image.new('L', (1024, 420), 0); d = ImageDraw.Draw(im); f = font('InterDisplay-Black.otf', 230); d.text((512, 210), 'LOT 40', font=f, fill=255, anchor='mm'); bb = d.textbbox((512, 210), 'LOT 40', font=f, anchor='mm'); a = np.asarray(im).astype(np.float32); x = 512 - d.textlength('LOT 40', font=f) / 2
    for i, c in enumerate('LOT 40'):
        l = d.textlength(c, font=f)
        if c in 'O04': m = int(x + l / 2); a[:, m - 9:m + 9] = 0
        x += l
    n = noise(1024, 420, 26, None, 4, 3, .6); a *= S(n, .30, .42) * (.8 + .2 * noise(1024, 420, 3, None, 1, 4)); Image.fromarray(np.clip(a, 0, 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.5)).save(os.path.join(OUT, 'lot.png'))
    im = Image.new('L', (256, 256), 0); d = ImageDraw.Draw(im); f = font('InterDisplay-Black.otf', 64); d.text((128, 58), '7', font=f, fill=255, anchor='mm'); d.text((128, 200), '62', font=f, fill=255, anchor='mm'); im.save(os.path.join(OUT, 'stamp.png'))
    # the label in its holder: old paper with ruled lines, nothing on it
    p = Pic(0, 1., 0, .3, 200); p.c[:] = lin((206, 188, 148)); p.c *= (.86 + .26 * p.n(.2, None, 5, 2))[..., None]
    for y in (.12, .2): p.tint((120, 128, 136), S(np.abs(p.Y - y), .006, .003) * .6)
    e = np.minimum.reduce([p.X, 1 - p.X, p.Y, .3 - p.Y]); p.tint((132, 100, 62), S(e + (p.n(.1, None, 4, 5) - .5) * .06, .05, 0) * .7); k = np.hypot(p.X - .78, p.Y - .13); p.tint((110, 78, 44), S(np.abs(k - .09), .012, .003) * .5); p.r[:] = .85; p.out('label')

ALL = dict(top=top, mat=mat, planks=planks, lip=lip, peg=peg, felt=felt, front=front, side=side, block=block, rag=rag, trims=trims, words=words)
if __name__ == '__main__':
    for n in sys.argv[1:] or ALL: ALL[n]()
