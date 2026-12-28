"""coat.py: what is laid over a painted thing that has stood outside for years: `then=` of a look (surface.py), each a
function (m, g, k). Colors are linear, places and heights in studs."""
import numpy as np, surface as su, marks as mk, letters
S, mix, nz, f32 = su.S, su.mix, su.nz, np.float32
RUST, RUST_LIGHT, BARE, MUD = (.115, .034, .010), (.300, .098, .024), (.300, .285, .262), (.150, .108, .068)


def faded(to, much=.5, seed=11, up=.25):
    """The sun has taken some of it, most from above; and no two places have quite the same tone."""
    def f(m, g, k):
        p, n = g.P[k], g.N[k]; a = S(nz(p, (2.2, 2.2, 1.3), 4, seed) + up * n[:, 2] + .25 * nz(p, 11, 3, seed + 1), -.30, .85); m.c = mix(m.c, to, much * a * (1 - S(m.m, .1, .5))); m.c *= (1 + .10 * nz(p, 3.1, 3, seed + 2))[:, None]; m.r = np.clip(m.r + .10 * a - .05 * S(nz(p, 6, 3, seed + 3), .1, .8), .2, .9).astype(f32)
    return f


def knocked(seed, n, radius=(.012, .05), depth=(.0008, .0045)):
    """Small dents, laid on at random."""
    def f(m, g, k):
        p, nn = g.P[k], g.N[k]; r = np.random.default_rng(seed); d, rim = su.dents(p, nn, su.knock(r, p, nn, n, radius, (1.0, 2.2), depth)); m.h -= d; m.c *= (1 - .16 * S(d, .0004, .004))[:, None]
    return f


def scraped(places, seed=31, color=BARE, thick=1.0):
    """Long scratches in one direction, down to the metal (`color`). places: (middle, how far round it, direction, how many)."""
    def f(m, g, k):
        p, n = g.P[k], g.N[k]
        for i, (c, r, d, count) in enumerate(places):
            on = np.flatnonzero(((p - np.asarray(c, f32)) ** 2).sum(1) < r * r)
            if not len(on): continue
            rng = np.random.default_rng(seed + i); L = su.scatter(rng, p[on], n[on], count, (.03, .20), (.0014 * thick, .0032 * thick), (.0004 * thick, .0016 * thick), d, .16, .03); s, w = su.strokes(p, n, L); q = S(s, .0001 * thick, .0010 * thick); m.h -= s; m.c = mix(m.c, np.asarray(color) * (.7 + .1 * i), .85 * q); m.m = np.maximum(m.m, .85 * q); m.r = mix(m.r, .36, q)
    return f


def rubbed(where, seed=41, width=1.0):
    """Paint gone where the canvas-like function `where` (g, k) -> 0..1 says it is rubbed: first dull, then primer, steel in the middle, rust round it."""
    def f(m, g, k):
        p = g.P[k]; w = where(g, k); q = w * .95 + .55 * nz(p, 30, 4, seed, gain=.6) + .30 * nz(p, 8, 3, seed + 1); a, b, c = S(q, .62, .80), S(q, .86, .94), S(q, .99, 1.10); free = 1 - S(m.m, .3, .8)
        m.c = mix(m.c, m.c * 1.35 + (.02, .006, .004), .5 * a * free); m.c = mix(m.c, RUST, .85 * b * free); m.r = mix(m.r, .74, b * free); m.c = mix(m.c, np.asarray(BARE) * .85, c); m.m = np.maximum(m.m, .9 * c); m.r = mix(m.r, .38, c); m.h -= .0007 * b + .0003 * c
    return f


def rusting(seed=51, edge=1.0, spots=1.0, low=None):
    """Rust: at the edges, round every place where steel shows, in spots, and more of it below `low`."""
    def f(m, g, k):
        p = g.P[k]; v = nz(p, 26, 5, seed, gain=.58); big = nz(p, 4.5, 3, seed + 1); metal = su.soft(g, S(m.m, .3, .8), 5.0 * g.res / 2048, k); q = v + .5 * big + edge * (1.0 * g.halo[k] + 1.5 * S(g.edge[k], .15, .6)) + 1.0 * S(metal, .03, .4) + (0 if low is None else .55 * S(-p[:, 2], -low, -low + .16)) + .55 * S(.62 - g.ao2[k], 0, .4)
        a, b = S(q, 1.30 - .15 * spots, 1.62 - .15 * spots), S(q, 1.62 - .15 * spots, 2.00 - .15 * spots); keep = 1 - .72 * S(m.m, .5, .95); a, b = a * keep, b * keep; c = mix(np.asarray(RUST, f32) * (1 + .4 * nz(p, 60, 3, seed + 2))[:, None], RUST_LIGHT, .65 * S(nz(p, 45, 3, seed + 3), -.1, .7))
        m.c = mix(m.c, m.c * (.55, .60, .65), .8 * a * (1 - b)); m.c = mix(m.c, c, .92 * b); m.m *= 1 - .8 * b; m.r = mix(m.r, .82, b); m.h += .0009 * b * (.6 + .8 * v)
    return f


def runs(seed=61, much=.5, tint=(.075, .022, .010), fine=26):
    """What the rain has washed down: thin upright streaks, strongest under what sticks out."""
    def f(m, g, k):
        p, n = g.P[k], g.N[k]; a = nz(su.V(p[:, 0] * fine, p[:, 1] * fine, p[:, 2] * 1.7), 1, 4, seed); b = nz(p, (3, 3, 1.4), 3, seed + 1); q = S(a + .6 * b, .28, 1.1) * (1 - .7 * np.abs(n[:, 2])) * much; m.c = mix(m.c, tint, q); m.r = mix(m.r, .66, q)
    return f


def dusty(low, high, much=.7, seed=71, tint=MUD):
    """Mud thrown up from the ground, from `high` down to `low`, and dust on what looks up."""
    def f(m, g, k):
        p, n = g.P[k], g.N[k]; v = nz(p, 15, 5, seed, gain=.6); z = 1 - S(p[:, 2], low, high); q = S(z * 1.25 + .60 * v - .42, .0, .75) * much; spot, _, i = su.cells(p, 34, seed + 1); q = np.maximum(q, S(.30 - spot, 0, .10) * (i > .80) * S(z + .35, .3, .9) * much); q = np.maximum(q, .38 * much * S(n[:, 2], .55, .95) * S(v + .45, 0, 1)); q = np.maximum(q, .5 * much * S(.72 - g.ao[k], 0, .5) * S(v + .5, 0, 1))
        m.c = mix(m.c, np.asarray(tint, f32) * (1 + .25 * v)[:, None], q); m.r = mix(m.r, .88, q); m.m *= 1 - .9 * q; m.h += .0005 * q * (1 + v)
    return f


def stenciled(lines, at, look, up=(0, 0, 1), color=(.66, .65, .60), worn=.45, seed=81, size=(1.1, 1.2), depth=.05):
    """White paint through a stencil: soft edges, thin in places, a breath of it beside the letters. lines: (words, (right, up), height)."""
    cv, halo = mk.Canvas(-size[0] / 2, size[0] / 2, -size[1] / 2, size[1] / 2, 700), mk.Canvas(-size[0] / 2, size[0] / 2, -size[1] / 2, size[1] / 2, 220)
    for s, a, h in lines: letters.draw(cv, s, a, h); letters.draw(halo, s, a, h, False)
    for ax in (0, 1):
        for _ in range(4): halo.a = (np.roll(halo.a, 2, ax) + halo.a + np.roll(halo.a, -2, ax)) / 3
    where = mk.flat(at, look, up, depth, .45)
    def f(m, g, k):
        p = g.P[k]; q = mk.on(cv, where)(g, k); steel = S(m.m, .15, .5); over = np.clip(mk.on(halo, where)(g, k) - q, 0, 1); v = nz(p, 90, 2, seed + 3); m.c = mix(m.c, color, .16 * over * S(over + .3 * v, .15, .8) * (1 - steel)); thin = .55 + .45 * S(nz(p, 7, 4, seed + 4) + .35 * v, -.65, .15); su.paint_on(m, g, k, q * (1 - steel) * thin, color, worn, seed, .0004, .66)
    return f


def raised(lines, at, look, up=(0, 0, 1), high=.0100, slope=.007, size=(1.0, .4), depth=.05, bright=.65):
    """Letters pressed out of the sheet: they stand on it, and their faces are rubbed a little lighter. A stroke is a line of marks.py's stamp."""
    cv = mk.Canvas(-size[0] / 2, size[0] / 2, -size[1] / 2, size[1] / 2, 700)
    for s, a, h in lines: letters.draw(cv, s, a, h, False)
    n = max(1, int(slope * cv.ppu / 2))
    for ax in (0, 1):
        for _ in range(2): cv.a = sum(np.roll(cv.a, i, ax) for i in range(-n, n + 1)) / (2 * n + 1)
    where = mk.flat(at, look, up, depth, .45)
    def f(m, g, k):
        q = mk.on(cv, where)(g, k); t = S(q, .12, .80); m.h += high * t; e = 4 * t * (1 - t); m.c *= (1 - .45 * np.clip(e, 0, 1))[:, None]; m.c = mix(m.c, m.c * 1.9 + .040, bright * S(t, .75, 1) * S(nz(g.P[k], 25, 3, 5) + .6, 0, .7)); m.r = mix(m.r, .42, .5 * S(q, .8, 1))
    return f
