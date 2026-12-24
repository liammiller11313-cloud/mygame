"""shot_paint.py: what the 12 gauge guns share of their surface: anodized or sprayed metal, bare gray steel, hard black plastic, a shell's hull. Colours linear, heights in studs."""
import math, numpy as np, surface as su, marks as mk, belt, far, shot
from belt import dark, L, A, S, V, nz, mix, edgy, sooty, dusty, rubbed, grooves, seams, run_marks, calm, rgb, scuffed, UP, DOWN, FRONT, BACK, RIGHT, LEFT
f32 = np.float32
def many(then): return [then] if callable(then) else list(then)
def coated(seed, c, light=1.0, rough=.50, wear=1.0, then=(), under=(.40, .385, .36), pale=None, metal=.45, along=FRONT, scratches=34, grain=1.0, dirt=.75, stain=(.62, .58, .54), blotch=1.0):
    """A thin matt skin on aluminum or steel in its own colour: blasted grain, soft clouds, thin pale places where it is handled, fine long scratches, few larger chips at corners, dirt along every seam and under the belly."""
    then = many(then); c = A(c); pale = A(pale) if pale is not None else c * 1.55 + .02
    def f(g, k):
        p, n = g.P[k], g.N[k]; m = su.Mat(len(p), c * light, metal, rough); a, x, h = su.frame_of(p, along); _, _, id_ = su.cells(p, 230, seed + 3); fine = nz(p, 110, 2, seed + 1); cl, big = nz(p, (7, 4, 7), 4, seed), nz(p, 2.1, 3, seed + 2); st = nz(V(a * 3.2, x * 26, h * 26), 1, 4, seed + 4)
        m.c *= (1 + blotch * (.09 * cl + .09 * big) + grain * (.05 * fine + .15 * (id_ - .5)))[:, None]; m.r += (.05 * cl + .04 * fine * grain).astype(f32); m.h += (grain * (.00013 * (id_ - .5) + .00005 * fine)).astype(f32)
        m.c = mix(m.c, m.c * A(stain), blotch * .60 * S(nz(p, (5, 3, 5), 4, seed + 5) + .35 * st, .10, .95)); thin = S(st * .8 + .8 * cl + .8 * g.halo[k], .42, 1.35) * wear; m.c = mix(m.c, pale, .42 * thin); m.m = np.maximum(m.m, .65 * thin); m.r = mix(m.r, rough - .08, .6 * thin)
        hd = np.clip(su.hand(g, k) * (.65 + .7 * nz(p, 13, 4, seed + 6)), 0, 1) * wear; m.c = mix(m.c, pale * .95, .42 * hd); m.r = mix(m.r, max(rough - .14, .26), .7 * hd)
        s = S(nz(V(a * 2.4, x * 60, h * 60), 1, 3, seed + 14), .44, .88) * S(nz(p, 3.1, 3, seed + 15), -.10, .55) * wear; m.c = mix(m.c, pale * 1.1, .34 * s); su.line_wear(m, g, k, seed + 7, scratches, pale * 1.25, .50, (.015, .11), along); su.line_wear(m, g, k, seed + 8, scratches // 3, c * .35, .5, (.02, .09), along)
        v = nz(p, 21, 4, seed + 9); w5 = S(nz(p, 5.5, 3, seed + 10), -.5, .4); e = S(g.edge[k] * (1 + .55 * v), .17, .50) * S(g.ao2[k], .36, .66) * (.35 + .65 * w5) * wear; q = S(nz(p, 30, 4, seed + 11, gain=.6) + .8 * nz(p, 6, 3, seed + 12) + 2.0 * g.edge[k] + 1.1 * g.halo[k], 1.72, 1.84) * wear; e = np.maximum(e, .9 * q)
        m.c = mix(m.c, under, .88 * e); m.m = np.maximum(m.m, .95 * e); m.r = mix(m.r, .32, .8 * e); m.h -= (.0005 * q).astype(f32)
        d = np.clip((.86 - g.ao[k]) * 1.1 + (.86 - g.ao2[k]) * 1.1 + .14 * nz(p, 24, 4, seed + 13), 0, 1) * dirt; m.c = mix(m.c, (.016, .0145, .012), .85 * d); m.r = mix(m.r, .76, .7 * d); m.m *= 1 - .6 * d; m.c = mix(m.c, m.c * .70, .45 * S(-n[:, 2], .3, .95))
        [q_(m, g, k) for q_ in then]; return m
    f.colour = tuple(float(q) * light for q in c); return f
def plastic(seed, c, light=1.0, rough=.60, then=(), grain=1.0, wear=1.0, to=(.105, .100, .094), much=.62, pebble=130, dirt=.75, along=FRONT):
    """Hard black plastic from a mold: an even spark-eroded grain, a gray bloom in clouds, long scuffs, edges rubbed pale and dull, polished dark where a palm or a cheek lies."""
    then = many(then); c = A(c) * light
    def f(g, k):
        p, n = g.P[k], g.N[k]; m = su.Mat(len(p), c, 0.0, rough); f1, _, id_ = su.cells(p, pebble, seed + 1); peb = S(f1, .12, .70); fine, cl, big = nz(p, 120, 2, seed + 2), nz(p, (8, 4.5, 8), 4, seed), nz(p, 2.4, 3, seed + 3); hd = np.clip(su.hand(g, k) * (.75 + .5 * nz(p, 9, 4, seed + 4)), 0, 1) * wear
        m.c *= (1 + .10 * cl + .10 * big + grain * (.12 * (.5 - peb) + .06 * fine + .10 * (id_ - .5)))[:, None]; m.h -= (.00050 * peb * grain * (1 - .75 * hd)).astype(f32); m.r = (rough + .05 * cl + .05 * peb * grain).astype(f32)
        bloom = S(nz(p, (6, 3, 6), 4, seed + 5) + .5 * g.halo[k] + .25 * n[:, 2], .02, 1.2) * wear; m.c = mix(m.c, c * 1.7 + .010, .45 * bloom); m.r = mix(m.r, .40, .70 * hd); m.c = mix(m.c, c * .85, .35 * hd); scuffed(seed + 6, to, .30 * wear, rough)(m, g, k); su.line_wear(m, g, k, seed + 7, int(22 * wear), A(to) * 1.25, .5, (.015, .10), along)
        v = nz(p, 26, 4, seed + 9); e = S(g.edge[k] * (1 + .5 * v) + .12 * g.halo[k], .16, .60) * (.40 + .60 * S(nz(p, 5, 3, seed + 10), -.45, .4)) * S(g.ao2[k], .30, .62) * wear; m.c = mix(m.c, to, much * e); m.r = mix(m.r, .50, .6 * e)
        d = np.clip((.84 - g.ao[k]) * 1.0 + (.84 - g.ao2[k]) * 1.0 + .16 * nz(p, 22, 4, seed + 11), 0, 1) * dirt; m.c = mix(m.c, (.034, .030, .024), .55 * d * S(cl + .3, 0, .7)); m.c = mix(m.c, (.0065, .006, .0055), .70 * d); m.r = mix(m.r, .80, .6 * d); [q_(m, g, k) for q_ in then]; return m
    f.colour = tuple(c); return f
def rubber(seed, c=(.020, .0195, .019), then=()):
    then = many(then)
    def f(g, k):
        p = g.P[k]; m = su.rubber(g, k, seed, c, 1.0, .7); e = S(g.edge[k] + .4 * g.halo[k] + .2 * nz(p, 18, 4, seed + 1), .15, .8); m.c = mix(m.c, A(c) * 2.4 + .02, .5 * e); [q(m, g, k) for q in then]; return m
    f.colour = c; return f
def lettered(items, where, size, filled=None, deep=.0022, worn=.35, heavy=.125):
    cv = mk.Canvas(-size[0] / 2, size[0] / 2, -size[1] / 2, size[1] / 2)
    for t, at, h in items: mk.text(cv, t, at, h, middle=True, w=h * heavy, unsteady=.25)
    return mk.cut(cv, where, deep, .10, filled, worn)
def hull(seed, c, ribs=40, z=0.0, print_=None):
    """A shell's plastic: fine ribs lengthwise, a soft shine, scuffed by belts and pockets; the head's folded star."""
    def f(g, k):
        p, n = g.P[k], g.N[k]; m = su.polymer(g, k, seed, c, wear=.8, dirt=.3, grain_=.15, scratches=8); t = np.arctan2(p[:, 0], p[:, 2] - z) / (2 * np.pi) * ribs; r = np.abs(su.frac(t) - .5) * 2; w = np.abs(n[:, 1]) < .5; m.h += (.0010 * r * w).astype(f32); m.c *= (1 - .16 * w * (1 - r))[:, None]
        s = su.near(np.arctan2(p[:, 0], p[:, 2] - z), np.pi / 3) * np.hypot(p[:, 0], p[:, 2] - z); fold = (1 - S(s, .0012, .0036)) * (n[:, 1] > .6); m.c *= (1 - .55 * fold)[:, None]; m.h -= (.002 * fold).astype(f32); m.r = np.full(len(k), .40, f32) + .06 * nz(p, 30, 3, seed + 1); print_ and print_(m, g, k); return m
    f.colour = c; return f
def bored(seed, light=1.0):
    def f(g, k): m = su.bore(g, k, light=light) if False else su.dark(g, k, light=1.2 * light); return m
    f.colour = (.02, .02, .02); return f
def lathe(spread=.55, much=.08, seed=347, pale=(.215, .205, .200)):
    """Fine rings from the lathe, long pale streaks where it lay in cars and on sills."""
    def f(m, g, k):
        p = g.P[k]; t = nz(V(p[:, 0] * 2, p[:, 1] * 130, p[:, 2] * 2), 1, 2, seed); m.c *= (1 + much * t)[:, None]; m.r += (.05 * t).astype(f32); m.h += (.00020 * t).astype(f32); s_ = S(nz(V(p[:, 0] * 60, p[:, 1] * 2.2, p[:, 2] * 60), 1, 3, seed + 1), .38, .85) * S(nz(p, 2.6, 3, seed + 2), -.15, .5); m.c = mix(m.c, pale, .40 * s_ * spread / .55); m.r = mix(m.r, .36, .4 * s_)
    return f
def tint(c, where, much=1.0):
    """Another colour laid over a part of it: where(p, n) -> 0..1. The light and dark in it stay."""
    c = A(c)
    def f(m, g, k): w = np.clip(where(g.P[k], g.N[k]), 0, 1) * much; q = m.c.mean(1, keepdims=True); m.c = mix(m.c, c * q / max(float(np.median(q)), 1e-4), w)
    return f
