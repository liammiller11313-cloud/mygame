"""looks.py: what the key is painted with."""
import math, numpy as np, surface as su, marks as mk, coat, key
S, mix, nz, f32 = su.S, su.mix, su.nz, np.float32
BROWN, BLACKISH, GREEN, GOLD = (.105, .055, .019), (.026, .016, .008), (.060, .120, .078), (.780, .560, .235)
UP, DOWN, READ = (0, 0, 1), (0, 0, -1), (0, -1, 0)                  # it is read from the side the bit is on, and turned over like a page


def cut_lines(look):
    """The bow's faces: a ring cut near the rim, a thinner one inside it, and N4."""
    cv = mk.Canvas(-.27, .27, -.27, .27, 1000); t = np.linspace(0, 2 * math.pi, 120)
    cv.stroke(np.stack([.230 * np.cos(t), .230 * np.sin(t)], 1), .0070); cv.stroke(np.stack([.219 * np.cos(t), .219 * np.sin(t)], 1), .0035, None, .7)
    mk.text(cv, 'N4', (-.150, 0), .061, 'stamp', .0105, 0, True, .8, 4, .5)
    return mk.cut(cv, mk.flat(key.BOW, look, READ if look is UP else (0, 1, 0), .05, .8), .0060, .24)


def handled(m, g, k):
    """Bright where fingers and locks have touched it: the rim of the bow, the edges of the bit, the tip. Everywhere else brown, and nearly black where nobody gets to."""
    p, n = g.P[k], g.N[k]; r = np.hypot(p[:, 0] - key.BOW[0], p[:, 1]); v = nz(p, 8, 4, 21); fine = nz(p, 34, 4, 22, gain=.6)
    touch = np.maximum.reduce([S(r, .205, .262) * (p[:, 0] < -.17) * .95, .62 * np.exp(-((p[:, 0] + .50) / .17) ** 2) * (r < .27), S(p[:, 1], .10, .235) * .95, S(p[:, 0], .50, .62) * .9, .75 * np.exp(-((p[:, 0] + .13) / .035) ** 2) * S(np.hypot(p[:, 1], p[:, 2]), .066, .084)]).astype(f32)
    old = S(.62 - touch + .42 * v + .20 * fine, .10, .80); m.c = mix(m.c, BROWN, .52 * old); m.r = mix(m.r, .50, .75 * old); lit = S(touch + .3 * v + .15 * fine, .55, 1.05) * (1 - old); m.c = mix(m.c, GOLD, .75 * lit); m.r = mix(m.r, .20, .7 * lit)
    e = S(g.edge[k] + .25 * v, .32, .75) * (.45 + .55 * touch); m.c = mix(m.c, (.86, .66, .33), .75 * e); m.r = mix(m.r, .20, .7 * e)
    deep = S((.80 - g.ao2[k]) * 1.4 + (.72 - g.ao[k]) * .9 + .18 * fine, .02, .55); m.c = mix(m.c, BLACKISH, .80 * deep); m.r = mix(m.r, .74, deep); m.m *= 1 - .45 * deep
    gr = S(deep * .7 + .75 * nz(p, 19, 4, 23), .70, 1.25) * (1 - touch); m.c = mix(m.c, GREEN, .38 * gr); m.m *= 1 - .7 * gr; m.r = mix(m.r, .85, gr)
    f1, _, i = su.cells(p, 30, 24); spot = S(.24 + .12 * v - f1, 0, .10) * (i > .72); m.c = mix(m.c, BROWN, .55 * spot); m.r = mix(m.r, .55, .6 * spot)


def scored(m, g, k):
    """Around the shaft: the lock's guards have worn thin bright rings into it. Along it: scratches from the keyhole."""
    p = g.P[k]; on = S(p[:, 0], .16, .24) * (1 - S(p[:, 0], .345, .36)); w = nz(su.V(p[:, 0] * 120, 0, 0), 1, 2, 31); q = S(w, .15, .6) * on; m.h -= .0007 * q; m.c = mix(m.c, GOLD, .35 * q)
def filed(m, g, k):
    """The cuts of the bit were made with a file."""
    p = g.P[k]; w = nz(su.V(p[:, 2] * 260, p[:, 0] * 9, p[:, 1] * 9), 1, 2, 33); m.h += .0006 * w; m.c *= (1 + .10 * w)[:, None]
def brass(seed, *then): return su.look('brass', seed=seed, polish=.75, dirt=.6, then=[*then, coat.knocked(seed + 60, 14, (.008, .022), (.0004, .0016)), handled])
LINES = (coat.scraped([((.52, .20, .03), .12, (0, 1, .1), 34), ((.45, .10, -.03), .16, (.2, 1, 0), 26), ((-.42, .2, .03), .16, (1, .3, 0), 12)], 41, GOLD, .45),)


def worn_print(color, seed, rough=.6, thin=.5):
    def f(g, k):
        p = g.P[k]; v, w = nz(p, 45, 4, seed), nz(p, 9, 3, seed + 1); m = su.Mat(len(p), color, 0, rough); m.c *= (1 + .18 * v)[:, None]; e = S(g.edge[k] + .3 * v, .35, .85); m.c = mix(m.c, np.asarray(color) * 1.9 + .03, thin * e); d = S(.78 - g.ao2[k] + .25 * w, 0, .5); m.c = mix(m.c, (.050, .024, .012), .55 * d); m.c = mix(m.c, (.090, .055, .030), .30 * S(w, .1, .8)); m.h += .0003 * v; return m
    return f
LOOKS = dict(bow=brass(1, cut_lines(UP), cut_lines(DOWN), *LINES), rim=brass(2), leaf=brass(3), shaft=brass(4, scored), tip=su.look('dark'), bore=su.look('dark'), bit=brass(5, *LINES), bitside=brass(6, filed),
             ring=su.look('bright', seed=11, light=.95, stain=.8, dirt=.9, then=[coat.rusting(15, .45, .75)]), eyelet=su.look('bright', seed=12, light=1.05, stain=.5, then=[coat.rusting(17, .3, .5)]),
             glow=lambda g, k: su.Mat(len(k), (.80, .20, .02), 0, .5), edge=worn_print((.210, .030, .010), 51), letter=worn_print((.016, .010, .008), 53, .55, .25), stripe=worn_print((.700, .640, .500), 55, .65, .2))
