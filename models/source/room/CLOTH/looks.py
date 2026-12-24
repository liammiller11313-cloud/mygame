"""looks.py: what each grid is made of. A look takes q (P place, N normal, s t studs along and down, u v 0..1, ao, cav how far it stands out of its surroundings) and gives colour (linear), rough, metal, height (studs)."""
import numpy as np, soft as so
from soft import S, bump, PI, noise, noise2, mix
def rgb(r, g, b): c = np.array([r, g, b], float) / 255; return np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)
def tint(c, k): return np.asarray(c) * (1 + np.asarray(k)[..., None])
LOOKS = {}
def look(*names):
    def f(fn):
        for n in names: LOOKS[n] = fn
        return fn
    return f

# ── the couch's cloth: petrol green, thick weave, twenty years on it ─────────
DEEP, BODY, WORN = rgb(38, 57, 60), rgb(64, 90, 90), rgb(120, 140, 131)
def weave(q, a=.078, h=.0034, seed=0):
    """thread over thread, some thicker than others"""
    s, t = q.s + .012 * noise2(q.s, q.t, 2.2, seed), q.t + .012 * noise2(q.s, q.t, 2.2, seed + 1); x, y = s / a, t / a; i, j = np.floor(x), np.floor(y); over = (i + j) % 2; w = np.sin(PI * (x - i)) * np.sin(PI * (y - j)); fine = noise2(s, t, (16, 16), seed + 3)
    thick = so._h(i.astype(int), 0 * i.astype(int), 0 * i.astype(int), 5 + seed) * over + so._h(j.astype(int), 0 * i.astype(int), 0 * i.astype(int), 9 + seed) * (1 - over); return w * h * (.6 + .8 * thick) + fine * h * .5, thick, over, w
def couch_cloth(q, wear=0., crease=1., seed=0, dirt=0., deep=0.):
    h, thick, over, w = weave(q, seed=seed); big = noise(q.P, .9, 11, 3); mid = noise(q.P, 4., 12, 3); c = mix(BODY, DEEP, np.clip(.22 + .25 * big + deep, 0, 1)); c = tint(c, .10 * mid + .07 * (thick - .5) + .03 * (over - .5) + .10 * noise2(q.s, q.t, (26, 9), seed + 6) + .08 * noise2(q.s, q.t, (9, 26), seed + 7))
    cr = S(-q.cav, .002, .02); hi = S(q.cav, .002, .022); wear = np.clip(wear * (.75 + .5 * mid) + hi * .12, 0, 1); c = mix(c, WORN * (1 + .25 * (thick - .5))[..., None], wear * .62); c = mix(c, DEEP * .8, cr * .32 * crease); c = mix(c, rgb(92, 84, 66) * .8, np.clip(dirt, 0, 1))
    return dict(color=c, rough=np.clip(.93 - .14 * wear + .04 * mid, .6, 1), height=h * (1 - .55 * wear) + .003 * mid)
def seam(d, w=.016): return bump(d, 0, w)
def stitches(q, d, at, long=.11, w=.012, h=.004, col=None):
    """a row of stitches where d (studs across) = at; q.s runs along unless given"""
    a = (q / long) % 1; return bump(d, at, w) * S(a, .08, .22) * S(a, .92, .78)
@look('couch_seat')
def _(q):
    x, z, (hx, hz) = q.at(q.lx), q.at(q.lz), q.half; k = q.g.name; c = dict(zip(('Seat-1', 'Seat0', 'Seat1'), (.12, 0, .22)))[k[:-4]]; sat = np.maximum(bump(x, c - .4, .55), bump(x, c + .4, .55)) * S(z, .9, .3) * S(z, -1.15, -.7); front = S(z, -.65, -.98) * bump(x, c, 1.2); e = np.minimum(hx - np.abs(x), hz - np.abs(z)); d = couch_cloth(q, wear=.55 * sat + .85 * front, seed=1, deep=.25 * S(z, .3, .95))
    st = stitches(np.where(hx - np.abs(x) < hz - np.abs(z), z, x), e, .10); d['color'] = mix(d['color'], BODY * 1.5, st * .6); d['height'] = d['height'] + st * .004 - seam(e - .10, .03) * .006
    if k.startswith('Seat1'):   # something was spilt here once
        r = np.hypot(x + .95, (z + .15) * 1.2) + .05 * noise(q.P, 3., 77, 2); d['color'] = mix(d['color'], rgb(48, 58, 50), .30 * S(r, .36, .30) + .25 * bump(r, .33, .025))
    return d
@look('couch_back')
def _(q):
    x, z, (hx, hz) = q.at(q.lx), q.at(q.lz), q.half; e = np.minimum(hx - np.abs(x), hz - np.abs(z)); r = np.hypot(x, z); d = couch_cloth(q, wear=.5 * bump(x, 0, .9) * bump(z, -.25, .55) + .55 * S(z, -.55, -.86), seed=2, deep=.3 * S(z, .3, .85) + .5 * bump(r, 0, .12)); st = stitches(np.where(hx - np.abs(x) < hz - np.abs(z), z, x), e, .10); d['color'] = mix(d['color'], BODY * 1.5, st * .6); d['height'] = d['height'] + st * .004 - seam(e - .10, .03) * .006
    if q.g.name.startswith('Back1'):     # this one has lost its button: the thread is still there
        d['color'] = mix(d['color'], DEEP * .35, S(r, .05, .03)); d['color'] = mix(d['color'], WORN, bump(np.abs(x - .4 * z - .03 * np.sin(z * 40)), 0, .012) * S(z, .0, .02) * S(z, .16, .12))
    return d
@look('couch_side')
def _(q): return couch_cloth(q, wear=.35 * bump(q.v, .5, .3) * S(q.N[..., 2], -.6, -.95), seed=3, deep=.1, dirt=.14 * S(q.P[..., 1], .55, .25))
@look('couch_arm')
def _(q):
    y, z = q.P[..., 1], q.P[..., 2] - 3; top = S(q.N[..., 1], .35, .95); d = couch_cloth(q, wear=top * (.25 + .75 * S(z, .9, -.1)) + .3 * S(z, -.35, -.56) * S(y, 1., 1.6), seed=4, deep=.12 * S(y, 1.4, .6), dirt=.16 * S(y, .8, .25))
    if q.side < 0:  # a cat was here
        for i, (a, b) in enumerate([(.30, 1.25), (.42, 1.32), (.53, 1.28), (.66, 1.18)]): m = bump(z + .02 * np.sin(y * 22 + i), a + .05 * (y - 1), .012) * S(y, b, b - .12) * S(y, .62 + .05 * i, .75) * S(-q.N[..., 0], .5, .8); d['color'] = mix(d['color'], WORN * 1.1, .75 * m); d['height'] = d['height'] - .006 * m
    return d
@look('couch_end')
def _(q):
    y = q.P[..., 1]; fold = np.sin(q.u * PI * 46 + .8 * noise2(q.u * 9, q.v, 1., 4)) * S(q.v, .75, .1) * S(y, 1.35, 1.7); d = couch_cloth(q, wear=.45 * S(q.v, .3, 0) * S(y, 1., 2.), seed=5, dirt=.18 * S(y, .8, .25)); d['height'] = d['height'] + fold * .010; d['color'] = mix(d['color'], DEEP * .6, .38 * S(-fold, .2, 1.)); return d
@look('couch_rear')
def _(q): y = q.P[..., 1]; y = np.where(q.N[..., 2] < -.4, 9., y); d = couch_cloth(q, wear=.6 * S(q.N[..., 1], .5, .97) * (.6 + .4 * noise(q.P, .7, 3)), seed=6, deep=.15, dirt=.12 * S(y, .8, .25)); s1 = np.minimum(np.abs(q.P[..., 0] - 1.72), np.abs(q.P[..., 0] + 1.72)); m = seam(s1, .014) * S(y, 2.45, 2.40); d['color'] = mix(d['color'], DEEP * .5, .7 * m); d['height'] = d['height'] - .012 * m + .004 * bump(s1, .045, .02) * S(y, 2.45, 2.4); return d
@look('couch_plain')
def _(q): return couch_cloth(q, seed=7, deep=.15, dirt=.15 * S(q.P[..., 1], .8, .25))
@look('couch_cord')
def _(q): tw = np.sin((q.s * 1. + q.t * 1.6) * 2 * PI / .055); m = noise(q.P, 3., 21, 3); c = mix(BODY * 1.12, WORN, np.clip(.34 + .30 * m, 0, .8) * S(np.abs(q.v - .5), .42, .1)); return dict(color=tint(c, .10 * tw), rough=.86, height=tw * .002, ao=.4)
@look('wood')
def _(q): gr = noise(q.P * (9, 1.2, 9), 1., 31, 4); c = mix(rgb(70, 41, 24), rgb(112, 70, 42), .5 + .5 * gr); return dict(color=mix(c, rgb(150, 104, 66), .4 * S(q.cav, .0, .02)), rough=.5 + .12 * gr, height=.002 * gr)

# ── knitted, sewn, printed ───────────────────────────────────────────────────
MUSTARD, MUSTARD_D, CREAM, RED = rgb(204, 148, 58), rgb(150, 98, 34), rgb(228, 214, 184), rgb(150, 48, 40)
def knit(s, t, a, b):
    """plain knitting: columns of Vs, a wide and b high. Gives how high the wool stands, 0..1, and which stitch it is."""
    i = np.floor(s / a); x = (s / a - i) * 2 - 1; ax = np.abs(x); y = t / b - .9 * ax + .13 * np.sin(i * 2.4); j = np.floor(y); f = y - j; leg = np.clip(1 - ((ax - .5) / .52) ** 2, 0, 1) ** .5; loop = np.clip(1 - ((f - .5) / .54) ** 2, 0, 1) ** .5; return leg * loop, i, j
@look('knit')
def _(q):
    a, b = .118, .088; s, t = q.t + .010 * noise(q.P, 3, 1), q.s; h, i, j = knit(s, t, a, b); T = q.T; z = q.t / T; c = np.broadcast_to(MUSTARD, q.P.shape).copy(); band = lambda at, w: S(np.abs((i + .5) * a - at), w + 1e-6, w - 1e-6)
    for at, w, col in ((T * .20, .12, MUSTARD_D), (T * .5, .24, CREAM), (T * .5, .06, rgb(140, 60, 40)), (T * .80, .12, MUSTARD_D)): c = mix(c, col, band(at, w))
    m = noise(q.P, 5, 3, 3); fuzz = noise2(q.s, q.t, (90, 90), 7); rib = S(np.minimum(np.minimum(q.s, q.L - q.s), np.minimum(q.t, T - q.t)), .16, .13); c = tint(c, .10 * m + .10 * (so._h(i.astype(int), j.astype(int), 0 * i.astype(int), 3) - .5) + .06 * fuzz); c = c * (.52 + .55 * h)[..., None]; c = mix(c, c * 1.25, S(q.cav, .0, .03) * .5)
    return dict(color=c, rough=.97, height=.024 * h + .003 * fuzz + .008 * rib * np.sin(q.s * 2 * PI / .12) * 0)
@look('fringe')
def _(q): st = np.sin(q.u * 2 * PI * 5 + 2 * q.v + .5 * noise2(q.u * 6, q.v * 4, 1, 3)); knot = bump(q.v, .10, .07); c = tint(CREAM * .86, .16 * st * (1 - knot) + .1 * noise2(q.u * 4, q.v * 3, 1, 5)); return dict(color=c * (.72 + .28 * S(np.abs(q.v - .23), .0, .10))[..., None], rough=.95, height=.007 * st * (1 - knot), ao=.6)
@look('pillow_a')
def _(q):   # corduroy
    x = q.at(q.lx) + .008 * noise(q.P, 4, 1); w = np.abs(np.sin(PI * x / .062)) ** .7; m = noise(q.P, 2.4, 5, 3); wear = S(q.cav, .0, .03); c = mix(MUSTARD_D * .9, MUSTARD * 1.02, w); c = mix(tint(c, .12 * m), rgb(226, 182, 104), .35 * wear * w); return dict(color=c, rough=.9, height=.010 * w)
@look('pillow_b')
def _(q):   # red wool with cream bands
    x, y = q.at(q.lx), q.at(q.ly); h, th, over, w = weave(q, .055, .003, 4); m = noise(q.P, 3, 6, 3); d = np.abs(x + .006 * noise(q.P, 12, 2)); band = S(d, .27, .255) * S(d, .15, .165) + S(d, .085, .07); thin = S(np.abs(d - .345), .022, .012); c = mix(np.broadcast_to(RED, q.P.shape), CREAM * .92, np.clip(band + thin, 0, 1)); return dict(color=tint(c, .11 * m + .16 * (th - .5)), rough=.94, height=h + .002 * band)
def cordlook(col):
    def f(q): tw = np.sin((q.s + q.t * 1.6) * 2 * PI / .06); return dict(color=tint(col, .14 * tw + .1 * noise(q.P, 4, 3, 2)), rough=.92, height=.003 * tw, ao=.4)
    return f
LOOKS['mustard_cord'] = cordlook(rgb(228, 206, 160)); LOOKS['cream_cord'] = cordlook(CREAM * .9)

# ── leather that was good once ───────────────────────────────────────────────
HIDE, HIDE_D, HIDE_W = rgb(124, 68, 40), rgb(66, 34, 21), rgb(186, 128, 80)
def cells(s, t, f, seed=0):
    """how near the border between two pebbles: 0 on it, 1 in the middle"""
    x, y = s * f, t * f; i, j = np.floor(x), np.floor(y); d1 = np.full(x.shape, 9.); d2 = d1.copy()
    for a in (-1, 0, 1):
        for b in (-1, 0, 1):
            I, J = (i + a).astype(int), (j + b).astype(int); d = (I + so._h(I, J, 0 * I, seed) - x) ** 2 + (J + so._h(I, J, 0 * I + 7, seed) - y) ** 2; m = d < d1; d2 = np.where(m, d1, np.minimum(d2, d)); d1 = np.where(m, d, d1)
    return np.clip(np.sqrt(d2) - np.sqrt(d1), 0, 1)
def leather(q, wear=0., seed=0, dark=0., dirt=0.):
    big = noise(q.P, .8, 41 + seed, 3); mid = noise(q.P, 3.5, 42 + seed, 3); g1 = cells(q.s, q.t, 15, seed); wear = np.clip(wear * (.75 + .6 * mid) + S(q.cav, .004, .028) * .25, 0, 1); c = mix(HIDE, HIDE_D, np.clip(.25 + .3 * big + dark, 0, 1)); c = tint(c, .13 * mid); c = mix(c, HIDE_W, wear * .55); cr = S(-q.cav, .002, .018); c = mix(c, HIDE_D * .7, .5 * cr)
    # dried out: fine cracks where it was bent most often, paler than the rest
    v = np.abs(noise(q.P, 5.5, 47 + seed, 3)); w = np.abs(noise(q.P * (1, 1.6, 1), 9., 48 + seed, 2)); crack = np.maximum(S(v, .035, .0), .6 * S(w, .03, .0)) * S(wear + .5 * cr, .30, .75); c = mix(c, rgb(206, 160, 112), .55 * crack); c = c * (.90 + .13 * S(g1, 0, .3))[..., None]; c = mix(c, rgb(84, 70, 56), dirt)
    return dict(color=c, rough=np.clip(.44 - .10 * wear + .12 * mid + .25 * crack + .1 * cr, .28, .9), height=.0035 * S(g1, 0, .35) * (1 - .6 * wear) - .006 * crack)
def sewn(d, q, e, along, c=rgb(196, 150, 96)): st = stitches(along, e, .085, .095, .009); d['color'] = mix(d['color'], c, st * .55); d['height'] = d['height'] + st * .005 - seam(e - .085, .028) * .008; return d
@look('leather_seat')
def _(q): x, z, (hx, hz) = q.at(q.lx), q.at(q.lz), q.half; e = np.minimum(hx - np.abs(x), hz - np.abs(z)); return sewn(leather(q, wear=.7 * np.maximum(bump(x, -.36, .55), bump(x, .3, .55)) * S(z, .9, .2) + .8 * S(z, -.6, -.95) * bump(x, 0, 1.1), seed=1), q, e, np.where(hx - np.abs(x) < hz - np.abs(z), z, x))
@look('leather_back')
def _(q): x, z, (hx, hz) = q.at(q.lx), q.at(q.lz), q.half; e = np.minimum(hx - np.abs(x), hz - np.abs(z)); return sewn(leather(q, wear=.75 * bump(x, .22, .75) * bump(z, -.2, .6) + .55 * S(z, -.6, -.92), seed=2), q, e, np.where(hx - np.abs(x) < hz - np.abs(z), z, x))
@look('leather_arm')
def _(q): y = q.P[..., 1]; top = S(q.N[..., 1], .3, .95); return leather(q, wear=top * (.45 + .55 * S(q.v, .3, .8)), seed=3 + q.side, dirt=.12 * S(y, .8, .25))
@look('leather_end')
def _(q):
    y = q.P[..., 1]; d = leather(q, wear=.3 * S(y, 1.2, 2), seed=6, dirt=.14 * S(y, .8, .25)); fold = np.sin(q.u * PI * 40 + .8 * noise2(q.u * 9, q.v, 1., 4)) * S(q.v, .75, .12) * S(y, 1.35, 1.7); d['height'] = d['height'] + .010 * fold; d['color'] = mix(d['color'], HIDE_D * .6, .4 * S(-fold, .2, 1)); rad = q.v / .9
    # brass nails all round it
    l = q.u * q.L; n = (l / .125) % 1 - .5; edge = (q.v * q.T); r = np.hypot(n * .125, edge - .085); nail = S(r, .040, .030); d['color'] = mix(d['color'], rgb(196, 152, 78) * (.75 + .4 * noise(q.P, 9, 3))[..., None], nail); d['color'] = d['color'] * (1 - .5 * bump(r, .048, .012))[..., None]; d['metal'] = .85 * nail; d['rough'] = d['rough'] * (1 - nail) + .36 * nail; d['height'] = d['height'] * (1 - nail) + .018 * np.sqrt(np.clip(1 - (r / .038) ** 2, 0, 1)); return d
@look('leather')
def _(q): return leather(q, wear=.35 * bump(q.v, .5, .3), seed=4, dirt=.1 * S(q.P[..., 1], .6, .25))
@look('leather_rear')
def _(q): return leather(q, wear=.6 * S(q.N[..., 1], .4, .97), seed=5, dark=.1, dirt=.12 * S(q.P[..., 1], .8, .25))
@look('leather_dark')
def _(q): return leather(q, seed=7, dark=.25)
LOOKS['leather_cord'] = lambda q: dict(color=mix(HIDE_D * 1.4, HIDE_W, np.clip(.30 + .35 * noise(q.P, 3, 3, 3), 0, .8)), rough=.48, height=.002 * noise(q.P, 20, 3), ao=.4)
@look('tape')
def _(q): e = np.minimum(np.minimum(q.s, q.L - q.s), np.minimum(q.t, q.T - q.t)); th = np.sin(q.s * 2 * PI / .035) * np.sin(q.t * 2 * PI / .035); m = noise(q.P, 6, 3, 3); return dict(color=mix(tint(rgb(150, 152, 154), .12 * m + .05 * th), rgb(88, 82, 76), .55 * S(e + .012 * m, .028, .0)), rough=.42 + .12 * m, metal=.35, height=.0015 * th + .004 * noise(q.P * (3, 1, 3), 6, 9, 2))

# ── on the floor ─────────────────────────────────────────────────────────────
def canvas(q, base, dark, light, seed, wear): h, th, over, w = weave(q, .06, .003, seed); m = noise(q.P, 2.4, seed, 3); c = tint(mix(base, dark, np.clip(.3 + .35 * m, 0, 1)), .18 * (th - .5)); c = mix(c, light, np.clip(wear * (.7 + .5 * m) + .15 * S(q.cav, 0, .03), 0, 1) * .5); return mix(c, dark * .6, .35 * S(-q.cav, .002, .02)), h
BLUE, RUST = rgb(74, 92, 126), rgb(156, 90, 50)
@look('floor_a')
def _(q):
    r, w = q.at(q.rad), q.at(np.unwrap(q.way, axis=1)); c, h = canvas(q, BLUE, rgb(44, 54, 82), rgb(136, 152, 176), 5, bump(r, .55, .5)); k = 20
    # two rings sewn on by hand, and a row of small suns between them
    a = (w / (2 * PI) * k) % 1 - .5; d = np.hypot(a * 2 * PI / k * r, r - .98); ray = np.abs(np.sin(np.arctan2(r - .98, a * 2 * PI / k * r) * 4)); sun = np.maximum(S(d, .05, .04), S(d, .115 - .03 * ray, .10 - .03 * ray) * S(ray, .55, .35)); ring = np.maximum(bump(r, .80, .013), bump(r, 1.16, .013)) * S(((w * r) / .13) % 1, .78, .68); m = np.clip(sun + ring, 0, 1); return dict(color=mix(c, CREAM * .85, .85 * m), rough=.93, height=h + .005 * m)
@look('floor_b')
def _(q):
    r, w = q.at(q.rad), q.at(np.unwrap(q.way, axis=1)); c, h = canvas(q, RUST, rgb(98, 50, 28), rgb(204, 146, 98), 6, bump(r, .55, .5)); z = .05 * np.abs(((w / (2 * PI) * 26) % 1) - .5) * 2; band = S(np.abs(r + z - 1.0), .115, .10); inn = S(np.abs(r + z - 1.0), .055, .042); line = S(np.abs(r - .74), .028, .018) + S(np.abs(r - 1.24), .028, .018); c = mix(c, rgb(62, 42, 38), .85 * band); c = mix(c, MUSTARD, .9 * inn); c = mix(c, CREAM * .85, .8 * np.clip(line, 0, 1)); return dict(color=c, rough=.93, height=h + .003 * band)
LOOKS['floor_a_low'] = lambda q: (lambda c: dict(color=mix(c[0], rgb(70, 62, 54), .25 * S(q.v, .5, 1)), rough=.94, height=c[1]))(canvas(q, BLUE * .8, rgb(40, 50, 76), rgb(120, 136, 160), 5, .1)); LOOKS['floor_b_low'] = lambda q: (lambda c: dict(color=mix(c[0], rgb(70, 62, 54), .25 * S(q.v, .5, 1)), rough=.94, height=c[1]))(canvas(q, RUST * .8, rgb(90, 46, 26), rgb(190, 134, 90), 6, .1))
LOOKS['floor_a_cord'] = cordlook(rgb(208, 196, 170) * .8); LOOKS['floor_b_cord'] = cordlook(rgb(74, 48, 40))

# ── the rug ──────────────────────────────────────────────────────────────────
KNOT = .08
def rug_drawing():
    """knot by knot, as somebody tied it: 0 night blue, 1 cream, 2 red, 3 rust, 4 mustard, 5 green"""
    X, Z = np.meshgrid((np.arange(195) + .5) * KNOT - 7.8, (np.arange(120) + .5) * KNOT - 4.8); ax, az = np.abs(X), np.abs(Z); e = np.minimum(7.8 - ax, 4.8 - az); D = np.zeros(X.shape, int); D[e > .30] = 1; D[e > .40] = 2; along = np.where(7.8 - ax < 4.8 - az, Z, X)
    # the border: stars and moons, turn about, between two rows of teeth
    tooth = np.abs(((along / .4) % 1) - .5) * 2; D[(e > .4) & (e < .4 + .22 * tooth)] = 1; D[(e > 1.68 - .22 * tooth) & (e < 1.72)] = 1
    def star(D, cx, cz, r, col, eye):
        dx, dz = np.abs(X - cx), np.abs(Z - cz); m = np.maximum(dx, dz); D[(np.minimum(dx, dz) < .34 * r) & (m < r) & (np.minimum(dx, dz) + (m - r) < .02)] = col; D[(dx + dz < r * .95)] = col; D[(dx + dz) < r * .36] = eye
    def moon(D, cx, cz, r, col, ground, w): D[np.hypot(X - cx, Z - cz) < r] = col; D[np.hypot(X - cx - .20 * w, Z - cz - .08) < r * .78] = ground
    pts = [(x, s * 3.74) for s in (-1, 1) for x in np.linspace(-6.0, 6.0, 9)] + [(s * 6.74, z) for s in (-1, 1) for z in np.linspace(-2.25, 2.25, 4)]
    for i, (x, z) in enumerate(pts): (star(D, x, z, .40, 4, 0) if i % 2 == 0 else moon(D, x, z, .36, 1, 2, 1 if x < 0 else -1))
    for sx in (-1, 1):
        for sz in (-1, 1): D[(np.abs(X - sx * 6.74) < .62) & (np.abs(Z - sz * 3.74) < .62)] = 0; star(D, sx * 6.74, sz * 3.74, .5, 1, 2)
    f = e - 1.72; D[(f > 0) & (f < .2)] = 0; D[(f >= .2) & (f < .3)] = 4; D[f >= .3] = 3
    # the field: three stepped diamonds, each a lit window in the night, and half ones between them at the sides
    st = .16; q = lambda v: np.floor(np.abs(v) / st) * st
    for cx in (-3.75, 0, 3.75):
        r = q(X - cx) + q(Z); r = np.where(f >= .3, r, 9)
        for lim, col in ((2.35, 0), (2.15, 1), (1.95, 0), (1.35, 5), (1.15, 0)): D[r < lim] = col
        star(D, cx, 0, .72, 4, 2)
        for a, b in ((0, 1.5), (0, -1.5), (1.5, 0), (-1.5, 0)): D[(np.abs(X - cx - a) < .11) & (np.abs(Z - b) < .11)] = 4
    for cx in (-5.6, -1.875, 1.875, 5.6):
        for sz in (-1, 1):
            r = q(X - cx) + q(Z - sz * 2.78); r = np.where(f >= .3, r, 9)
            for lim, col in ((1.35, 0), (1.15, 4), (.95, 2), (.55, 1)): D[r < lim] = col
    for cx in (-1.875, 1.875): D[(q(X - cx) + q(Z) < .5)] = 1; D[(q(X - cx) + q(Z) < .3)] = 0
    return D
RUG = np.stack([rgb(38, 45, 64), rgb(182, 163, 132), rgb(118, 42, 37), rgb(134, 60, 46), rgb(184, 136, 62), rgb(64, 88, 80)]) * .80 + rgb(112, 92, 74) * .20
def way(x, z, pts, w):
    d = np.full(np.shape(x), 99.); p = so.path(pts, 60)
    for a, b in zip(p[:-1], p[1:]): ab = b - a; t = np.clip(((x - a[0]) * ab[0] + (z - a[1]) * ab[1]) / (ab @ ab), 0, 1); d = np.minimum(d, np.hypot(x - a[0] - t * ab[0], z - a[1] - t * ab[1]))
    return d / w
@look('rug')
def _(q):
    x, z = q.at(q.rx), q.at(q.rz); D = rug_drawing(); wob = .018 * noise2(x, z, (5, 5), 3); i, j = np.clip(((x + wob + 7.8) / KNOT).astype(int), 0, 194), np.clip(((z + wob + 4.8) / KNOT).astype(int), 0, 119); c = RUG[D[j, i]]; kn = so._h(i, j, 0 * i, 5); m = noise(q.P, .7, 7, 3); f = noise2(x, z, (34, 34), 9, 2); stripe = so._h((z / .1).astype(int) + 200, 0 * i, 0 * i, 8) - .5; c = tint(c, .16 * (kn - .5) + .10 * m + .10 * f + .10 * stripe)
    # where they walk: along the couch and off to the kitchen, some to the front door; and where three pairs of feet have always been
    X, Z = q.P[..., 0], q.P[..., 2]; walk = S(way(X, Z, [(-5.5, .9), (-2, .75), (2, .8), (5, 1.1), (7.0, 2.1), (9, 3.4)], 1.) + .25 * noise(q.P, 1.3, 13, 2), 1.05, .25); door = .55 * S(way(X, Z, [(5.8, 1.4), (6.7, -1.5), (7.2, -4.5), (8.2, -8)], .8) + .25 * noise(q.P, 1.3, 14, 2), 1.0, .25); feet = np.maximum.reduce([np.exp(-(((X - a) / .34) ** 2 + ((Z - 1.55) / .55) ** 2) ** 1.5) for a in (-3.7, -2.7, -.5, .5, 2.7, 3.7)]); w = np.clip(np.maximum(np.maximum(walk, door), .85 * feet) + .12 * m, 0, 1)
    thread = np.sin(z * 2 * PI / .05); bare = S(w + .20 * noise(q.P, 3.2, 15, 3) + .45 * (kn - .5) + .25 * stripe, .72, 1.02); c = mix(c, rgb(160, 138, 108) * (1 + .16 * thread)[..., None], .16 * w + .42 * bare); c = mix(c, rgb(92, 72, 56), .16 * S(w, .3, .9))
    r = np.hypot(X + 1.2, (Z + 4.9) * 1.25) + .12 * noise(q.P, 2.5, 16, 2); c = mix(c, rgb(70, 44, 34), .28 * S(r, .62, .5) + .2 * bump(r, .57, .05)); return dict(color=c, rough=.97 - .05 * w, height=(.010 * f + .006 * (kn - .5)) * (1 - .6 * w) + .003 * thread * w + .004 * noise2(x, z, (12, 12), 4))
LOOKS['rug_fringe'] = lambda q: dict(color=tint(rgb(206, 190, 158), .20 * np.sin(q.u * PI * 7 + 3 * q.v) + .1 * noise2(q.u * 5, q.v * 4, 1, 3)) * (.62 + .38 * S(np.abs(q.v - .30), .0, .10))[..., None], rough=.96, height=.008 * np.sin(q.u * PI * 7 + 3 * q.v))

# ── the mat ──────────────────────────────────────────────────────────────────
GLYPH = dict(W=[[(0, 1), (.2, 0), (.42, .72), (.64, 0), (.84, 1)]], I=[[(.08, 0), (.08, 1)]], P=[[(0, 0), (0, 1), (.38, 1), (.56, .9), (.6, .74), (.54, .56), (.38, .47), (0, .47)]], E=[[(.55, 0), (0, 0), (0, 1), (.55, 1)], [(0, .52), (.45, .52)]], Y=[[(0, 1), (.31, .5), (.62, 1)], [(.31, .5), (.31, 0)]], O=[[(.32, 1), (.1, .9), (0, .65), (0, .35), (.1, .1), (.32, 0), (.54, .1), (.64, .35), (.64, .65), (.54, .9), (.32, 1)]], U=[[(0, 1), (0, .3), (.1, .08), (.3, 0), (.5, .08), (.6, .3), (.6, 1)]], R=[[(0, 0), (0, 1), (.38, 1), (.56, .9), (.6, .74), (.54, .56), (.38, .47), (0, .47)], [(.3, .47), (.6, 0)]], A=[[(0, 0), (.32, 1), (.64, 0)], [(.13, .36), (.51, .36)]], S=[[(.56, .84), (.42, .98), (.16, .96), (.04, .76), (.16, .58), (.42, .44), (.56, .26), (.44, .04), (.16, 0), (.02, .16)]])
def words(x, y, text, h, gap=.24):
    """how far each point is from the strokes of a line of writing, middle at 0; x to the right, y up"""
    wide = lambda ch: max(p[0] for st in GLYPH[ch] for p in st); at, o = 0., []
    for ch in text:
        if ch == ' ': at += .42; continue
        o.append((ch, at)); at += wide(ch) + gap
    at -= gap; d = np.full(np.shape(x), 9.); X, Y = x / h + at / 2, y / h + .5
    for ch, a0 in o:
        for st in GLYPH[ch]:
            for a, b in zip(st[:-1], st[1:]): a, b = np.array(a) + (a0, 0), np.array(b) + (a0, 0); ab = b - a; t = np.clip(((X - a[0]) * ab[0] + (Y - a[1]) * ab[1]) / (ab @ ab), 0, 1); d = np.minimum(d, np.hypot(X - a[0] - t * ab[0], Y - a[1] - t * ab[1]))
    return d * h
def paw(x, y, r): return np.maximum.reduce([S(np.hypot(x / 1.15, y + .15 * r), r * .55, r * .48)] + [S(np.hypot(x - a * r, (y - b * r) * .8), r * .25, r * .20) for a, b in ((-.62, .42), (-.22, .72), (.22, .72), (.62, .42))])
@look('mat')
def _(q):
    x, z = q.at(q.rx), q.at(q.rz); y = -z; m = noise(q.P, 2.2, 3, 3); f = noise2(x, z, (30, 30), 5, 2); g_ = noise2(x, z, (60, 18), 6); c = tint(mix(np.broadcast_to(rgb(142, 108, 68), q.P.shape), rgb(104, 76, 48), np.clip(.4 + .5 * m, 0, 1)), .30 * f + .15 * g_); e = np.minimum(1.7 - np.abs(x), .95 - np.abs(z)); wob = .012 * f; ink = np.maximum(S(np.minimum(words(x, y - .31, 'WIPE YOUR', .38, .34), words(x, y + .27, 'PAWS', .46, .32)) + wob, .062, .044), np.maximum(paw(x - 1.18, y + .30, .26), paw(x + 1.18, y + .30, .26))); ink = np.maximum(ink, S(np.abs(e - .13) + wob, .035, .02)); worn = bump(x, 0, .8) * bump(z, .1, .55); c = mix(c, rgb(44, 34, 27), ink * (.92 - .45 * worn * (.7 + .5 * m))); c = mix(c, rgb(92, 78, 62), .35 * worn); return dict(color=c, rough=.98, height=.016 * f + .008 * g_)

# ── the curtains: heavy, red, bleached where the sun has been ────────────────
@look('curtain')
def _(q):
    CUR, CUR_D, CUR_W = rgb(148, 58, 46), rgb(86, 30, 27), rgb(188, 108, 84); h, th, over, w = weave(q, .06, .0022, 8); m = noise(q.P, 1.6, 9, 3); c = tint(mix(CUR, CUR_D, np.clip(.22 + .25 * m, 0, 1)), .10 * (th - .5)); fold = S(q.cav, .02, .12); val = S(-q.cav, .0, .12); c = mix(c, CUR_W, .34 * fold); c = mix(c, CUR_D * .55, .60 * val); low = 1 - q.v; b = q.v * 7.1; left = 7.1 - b   # b: from the head down, left: from the hem up
    # a band sewn on above the hem, and the seams
    u = q.u * 5.6; tri = np.abs(((u / .23) % 1) - .5) * 2; band = S(np.abs(left - .80), .23, .215); inn = S(left, .60 + .32 * tri, .585 + .32 * tri) * band; c0 = mix(np.broadcast_to(MUSTARD * .85, c.shape), CREAM * .8, inn); lit = (1 + .25 * fold - .55 * val)[..., None]; c = mix(c, c0 * lit, band * .92); st = np.maximum(np.maximum(stitches(u, left, .30, .10, .013), stitches(u, b, .34, .10, .013)), np.maximum(stitches(u, left, .565, .09, .012), stitches(u, left, 1.035, .09, .012))); c = mix(c, rgb(206, 150, 120), .45 * st); return dict(color=c, rough=.92, height=h + .003 * st - .006 * seam(left - .27, .025) - .006 * seam(b - .31, .025) + .008 * band, ao=.8)
LOOKS['curtain_edge'] = lambda q: dict(color=tint(rgb(126, 48, 39), .12 * noise(q.P, 3, 2, 2)), rough=.92)
LOOKS['brass'] = lambda q: (lambda m: dict(color=mix(rgb(196, 150, 72), rgb(112, 78, 38), np.clip(.35 + .5 * m - 2 * q.cav, 0, .85)), rough=.36 + .16 * m, metal=.85, height=.001 * m))(noise(q.P, 5, 4, 3))

# ── by the door ──────────────────────────────────────────────────────────────
def rubber(q, base, dark, light, seed, wet=1.):
    m = noise(q.P, 2.2, seed, 3); f = S(q.cav, .0, .05); v = S(-q.cav, .0, .05); c = mix(tint(np.broadcast_to(base, q.P.shape), .08 * m), light, .35 * f); c = mix(c, dark, .55 * v); d = cells(q.s, q.t * .8, 7, seed); drops = S(d, .55, .75) * S(noise(q.P, 3, seed + 2, 2), -.1, .3) * wet; return c, m, drops
YEL, YEL_D, YEL_L = rgb(220, 164, 38), rgb(140, 88, 20), rgb(246, 206, 96)
def rain(q, lines=None):
    c, m, dr = rubber(q, YEL, YEL_D, YEL_L, 61); return dict(color=mix(c, YEL_L, .25 * dr), rough=np.clip(.40 + .10 * m - .22 * dr, .12, .8), height=.006 * dr)
@look('rain')
def _(q):
    d = rain(q); u, dn = q.at(q.q), q.at(q.down); s = u - q.split - .06 * dn + .012 * np.sin(dn * 9); d['color'] = d['color'] * (1 - .55 * bump(s, -.012, .012))[..., None]; band = S(np.abs(dn - .72), .052, .046); d['color'] = mix(d['color'], rgb(196, 200, 200), .9 * band); d['rough'] = d['rough'] * (1 - band) + .38 * band; st = stitches(dn * 2.2, s, .035, .07, .010); st = np.maximum(st, stitches(q.s, dn, .965, .07, .006)); d['color'] = mix(d['color'], YEL_D, .6 * st)
    for c0 in (-.50, .52):       # two big pockets
        x, y = (u - c0) / .22, (dn - .56) / .13; e = np.maximum(np.abs(x), np.abs(y) - (.0 if True else 0)); fl = S(np.abs(e - 1), .10, .03); flap = S(np.abs(x), 1.05, .98) * S(y, -1.15, -1.05) * S(y, -.35, -.45); d['height'] = d['height'] + .012 * S(e, 1.03, .97) + .014 * flap; d['color'] = d['color'] * (1 - .28 * fl - .35 * bump(y, -.38, .06) * S(np.abs(x), 1.05, .98))[..., None]
    return d
@look('rain_arm')
def _(q): d = rain(q); band = S(np.abs(q.v - .80), .045, .04); d['color'] = mix(d['color'], rgb(196, 200, 200), .9 * band); return d
LOOKS['rain_hood'] = lambda q: rain(q)
LOOKS['rain_in'] = lambda q: dict(color=mix(np.broadcast_to(rgb(70, 96, 128), q.P.shape), rgb(214, 210, 196), S(np.sin(q.u * PI * 2 * 9), -.1, .1)) * (.25 + .75 * S(q.v, .6, .1))[..., None], rough=.8)
LOOKS['coat_dark'] = lambda q: dict(color=np.broadcast_to(rgb(46, 40, 38), q.P.shape) * (.25 + .75 * S(q.v, .6, .1))[..., None], rough=.95)
def dome(col, rough=.35, metal=0.): return lambda q: dict(color=tint(np.broadcast_to(col, q.P.shape), .12 * noise(q.P, 9, 3, 2) - .3 * bump(q.v, .62, .06)), rough=rough, metal=metal, ao=.6)
LOOKS['rain_stud'] = dome(rgb(52, 74, 104)); LOOKS['wool_stud'] = dome(rgb(60, 42, 32), .3); LOOKS['brass_stud'] = dome(rgb(178, 134, 66), .35, .8)
def wool(q, base, dark, light, seed, fuzzy=.006):
    m = noise(q.P, 1.7, seed, 3); f = noise2(q.s, q.t, (38, 38), seed + 1, 2); fleck = S(noise2(q.s, q.t, (30, 30), seed + 2), .45, .75); c = tint(mix(np.broadcast_to(base, q.P.shape), dark, np.clip(.25 + .3 * m, 0, 1)), .16 * f); c = mix(c, light, .07 * fleck + .34 * S(q.cav, .0, .05)); c = mix(c, dark * .5, .65 * S(-q.cav, .0, .05)); return dict(color=c, rough=.96, height=fuzzy * f)
NAVYW = (rgb(46, 57, 80), rgb(26, 33, 48), rgb(92, 104, 128))
def front(d, q, col, lapel=0.):
    u, dn = q.at(q.q), q.at(q.down); s = u - q.split - .06 * dn + .012 * np.sin(dn * 9); d['color'] = d['color'] * (1 - .6 * bump(s, -.012, .013))[..., None]; st = np.maximum(stitches(dn * 3, s, .03, .09, .008), stitches(q.s, dn, .965, .09, .005)); d['color'] = mix(d['color'], col, .55 * st); d['height'] = d['height'] - .005 * st; return u, dn, s
@look('wool')
def _(q):
    d = wool(q, *NAVYW, 71); u, dn, s = front(d, q, rgb(24, 30, 44))
    for c0 in (-.48, .52): x, y = (u - c0 - .1 * (dn - .55)) / .17, (dn - .55) / .020; flap = S(np.abs(x), 1.04, .97) * S(np.abs(y), 1.1, .9); d['height'] = d['height'] + .018 * flap; d['color'] = d['color'] * (1 - .5 * bump(y, 1.25, .4) * S(np.abs(x), 1.04, .97))[..., None]
    # the lapels, laid back
    lp = S(dn, .27, .26) * S(np.abs(u - .02) - (.30 - .95 * dn), .012, -.012) * S(dn, .0, .02); d['height'] = d['height'] + .02 * lp; d['color'] = mix(d['color'], NAVYW[0] * 1.15, .35 * lp); d['color'] = d['color'] * (1 - .5 * bump(np.abs(u - .02) - (.30 - .95 * dn), .02, .015) * S(dn, .28, .26))[..., None]; return d
LOOKS['wool_arm'] = lambda q: wool(q, *NAVYW, 72); LOOKS['wool_collar'] = lambda q: wool(q, NAVYW[0] * .9, NAVYW[1], NAVYW[2], 73)
DUCK = (rgb(132, 96, 58), rgb(80, 56, 34), rgb(190, 152, 104))
def duck(q, seed): d = wool(q, *DUCK, seed, .003); h, th, o, w = weave(q, .05, .002, seed); d['height'] = d['height'] + h; d['color'] = tint(d['color'], .10 * (th - .5)); d['rough'] = .9; return d
@look('duck')
def _(q):
    d = duck(q, 81); u, dn, s = front(d, q, rgb(206, 170, 118))
    for c0, y0, hh in ((-.46, .74, .13), (.52, .74, .13), (-.42, .36, .085)): x, y = (u - c0) / .20, (dn - y0) / hh; e = np.maximum(np.abs(x), np.abs(y)); inside = S(e, 1.03, .98); d['height'] = d['height'] + .014 * inside; st = bump(e, .90, .03) * S((np.where(np.abs(x) > np.abs(y), dn * 2.3, q.s) / .08) % 1, .8, .7) * inside; d['color'] = mix(d['color'], rgb(210, 176, 126), .5 * st); d['color'] = d['color'] * (1 - .35 * S(np.abs(e - 1.02), .07, .02))[..., None]; d['color'] = mix(d['color'], DUCK[2], .2 * bump(y, -.95, .15) * inside)
    return d
@look('duck_arm')
def _(q): d = duck(q, 82); el = S(np.hypot((q.u - .5) * 2.6, (q.v - .50) * 3.2), .42, .36); d['color'] = mix(d['color'], rgb(96, 62, 40), .7 * el); d['height'] = d['height'] + .012 * el; return d
@look('cord_collar')
def _(q): w = np.abs(np.sin(PI * q.s / .06)) ** .7; return dict(color=mix(rgb(52, 36, 26), rgb(96, 68, 46), w) * (1 + .15 * noise(q.P, 4, 3, 2))[..., None], rough=.92, height=.009 * w)
@look('scarf')
def _(q):
    s, t = q.u * .36, q.v * 2.; h, i, j = knit(s, t, .052, .048); c = np.broadcast_to(rgb(166, 46, 40), q.P.shape); band = S(np.abs(((t + .1) % .52) - .26), .075, .065); c = mix(c, CREAM * .92, band); return dict(color=tint(c, .12 * noise(q.P, 5, 3, 2)) * (.62 + .45 * h)[..., None], rough=.97, height=.010 * h)
LOOKS['scarf_tie'] = lambda q: dict(color=tint(rgb(160, 44, 38), .25 * np.sin(q.u * 2 * PI * 5 + 2 * q.v)) * (.65 + .35 * S(np.abs(q.v - .23), .0, .10))[..., None], rough=.96, height=.006 * np.sin(q.u * 2 * PI * 5 + 2 * q.v))
@look('boot_y')
def _(q):
    h, z = q.at(q.h), q.at(q.zz); c, m, dr = rubber(q, rgb(214, 158, 40), YEL_D, YEL_L, 91, .7); sole = S(h, .105, .095); rim = S(h, .90, .915); inside = S(q.v, .862, .872); c = mix(c, rgb(62, 50, 42), sole); c = mix(c, rgb(66, 92, 126), rim * (1 - inside)); c = mix(c, np.broadcast_to(rgb(60, 52, 46), c.shape) * (1 - .8 * S(q.v, .87, 1))[..., None], inside); mud = S(h + .10 * noise(q.P, 5, 92, 3), .30, .10); c = mix(c, rgb(84, 64, 46), .62 * mud); tread = S(np.sin(q.s * 2 * PI / .11), .2, .5) * S(h, .085, .07); toe = bump(h, .30 - .1 * (z - .3), .012) * S(z, .30, .34); return dict(color=mix(c, YEL_D, .5 * toe), rough=np.clip(.34 + .1 * m - .15 * dr + .4 * mud + .3 * inside, .12, .95), height=.005 * dr + .012 * tread + .008 * S(h, .11, .10) + .012 * rim * (1 - inside))
@look('boot_b')
def _(q):
    h, z, x = q.at(q.h), q.at(q.zz), q.at(q.xx); m = noise(q.P, 2.4, 95, 3); L0, L1, L2 = rgb(96, 62, 40), rgb(52, 33, 23), rgb(150, 108, 74); c = mix(tint(np.broadcast_to(L0, q.P.shape), .14 * m), L1, .3 + .3 * S(-q.cav, 0, .02)); c = mix(c, L2, .45 * S(z, .42, .58) * S(h, .12, .3) + .15 * S(m, .2, .7)); sole = S(h, .128, .118); inside = S(q.v, .862, .872); welt = bump(h, .135, .012); fr = S(z, .02, .10) * S(h, .40, .44) * (1 - inside); tongue = S(np.abs(x), .095, .085) * fr; c = mix(c, L1 * .8, .8 * tongue)
    # laces: over and across, eyelets at the ends of them
    k = (h - .44) / .115; j = np.floor(k); f = k - j; up = np.minimum(np.abs(f - .5 - .28 * x / .1), np.abs(f - .5 + .28 * x / .1)); lace = S(up, .15, .10) * S(np.abs(x), .125, .115) * fr * S(h, 1.08, 1.06); eye = S(np.hypot((np.abs(x) - .125) / .02, (f - .5) * .115 / .02), 1.2, .8) * fr; c = mix(c, rgb(206, 178, 128), .95 * lace); c = mix(c, rgb(190, 150, 80), eye); c = mix(c, rgb(44, 36, 31), sole); c = mix(c, rgb(196, 160, 110), .5 * welt * S(np.sin(q.s * 2 * PI / .06), 0, .3)); c = mix(c, np.broadcast_to(rgb(70, 54, 40), c.shape) * (1 - .8 * S(q.v, .87, 1))[..., None], inside); mud = S(h + .10 * noise(q.P, 5, 96, 3), .26, .10); c = mix(c, rgb(88, 70, 52), .55 * mud); return dict(color=c, rough=np.clip(.55 + .12 * m + .3 * mud + .3 * inside, .3, .97), metal=.8 * eye, height=.014 * lace + .008 * S(h, .14, .125) + .010 * S(np.sin(q.s * 2 * PI / .13), .2, .5) * S(h, .10, .08) - .006 * bump(np.abs(x), .10, .012) * fr + .003 * noise(q.P, 14, 97, 2))
@look('tray')
def _(q): m = noise(q.P, 1.5, 98, 3); wet = S(m, .05, .25) * S(q.P[..., 1], .06, .045); return dict(color=mix(tint(np.broadcast_to(rgb(52, 50, 50), q.P.shape), .1 * m), rgb(96, 82, 66), .30 * S(-m, .0, .5)), rough=np.clip(.75 - .6 * wet, .08, 1), height=.004 * np.sin(q.s * 2 * PI / .14) * (1 - wet) * S(q.P[..., 1], .06, .045))
LOOKS['coat_lining'] = lambda q: dict(color=np.broadcast_to(rgb(34, 30, 30), q.P.shape), rough=.95)
