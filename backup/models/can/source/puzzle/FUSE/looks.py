"""looks.py: what the main fuse is painted with."""
import math, numpy as np, surface as su, marks as mk, coat, letters, fuse
S, mix, nz, f32 = su.S, su.mix, su.nz, np.float32
INK, RED, PAPER = (.022, .018, .015), (.400, .022, .014), (.690, .585, .400)


def ribbed(m, g, k):
    """The caps: a grip rolled into them, two grooves beside it, and the small dents that hold them on the glass."""
    p, n = g.P[k], g.N[k]; x = np.abs(p[:, 0]); a = np.arctan2(p[:, 2], p[:, 1]); out = S(np.abs(n[:, 0]), .9, .6); on = S(x, .420, .424) * (1 - S(x, .506, .510)) * out; w = np.abs(su.frac(a * 44 / (2 * math.pi)) - .5) * 2; r = S(w, .15, .75); m.h -= .0052 * on * (1 - r); m.c *= (1 - .55 * on * (1 - r))[:, None]
    for q in (.413, .516): c = np.exp(-((x - q) / .0032) ** 2) * out; m.h -= .0040 * c; m.c *= (1 - .6 * c)[:, None]
    e = np.abs(su.frac(a * 6 / (2 * math.pi)) - .5) / 6 * 2 * math.pi * .24; d = np.exp(-((e / .017) ** 2 + ((x - .374) / .009) ** 2)); m.h -= .0060 * d; m.c *= (1 - .45 * d)[:, None]
    end = S(np.abs(n[:, 0]), .8, .95) * (x > .52); rad = np.hypot(p[:, 1], p[:, 2]); m.c = mix(m.c, m.c * .72, .5 * end); m.h += .0005 * np.sin(rad * 520) * end


def tarnished(m, g, k):
    """Bright where it has been held, brown and a little blue where the current has warmed it."""
    p = g.P[k]; x = np.abs(p[:, 0]); v = nz(p, 9, 4, 11); q = S(v + .45 * S(x, .47, .55), .05, .95); m.c = mix(m.c, (.250, .205, .150), .42 * q); b = S(nz(p, 7, 3, 12) + .3 * S(x, .5, .56), .30, 1.0); m.c = mix(m.c, (.130, .150, .215), .35 * b); m.r = mix(m.r, .46, .6 * q); d = S(.80 - g.ao2[k], 0, .45); m.c = mix(m.c, (.028, .021, .015), .75 * d); m.r = mix(m.r, .75, d); m.m *= 1 - .4 * d




def label(g, k):
    """Printed paper, varnished once: a red rule at either end, and three times round it what it is."""
    p, n = g.P[k], g.N[k]; m = su.Mat(len(p), PAPER, 0, .52); v, w = nz(p, 8, 4, 21), nz(p, 60, 3, 22); m.c *= (1 + .07 * w)[:, None]; m.c = mix(m.c, (.420, .270, .110), .55 * S(v + .8 * S(.8 - g.ao2[k], 0, .5), .1, 1.1)); m.h += .0003 * w
    a = np.arctan2(p[:, 2], p[:, 1]); u = -(p[:, 0] - sum(fuse.LABEL) / 2); arc = 2 * math.pi / 4; t = (su.frac(a / arc + .5) - .5) * arc * (fuse.GLASS + .0045); ink = np.clip(.62 + .5 * nz(p, 30, 3, 23) + .5, 0, 1)
    q = PRINT.at(u, t); m.c = mix(m.c, INK, .93 * q * ink); half = (fuse.LABEL[1] - fuse.LABEL[0]) / 2; r = S(np.abs(u), half - .031, half - .0295) * (1 - S(np.abs(u), half - .0085, half - .007)); m.c = mix(m.c, RED, .92 * r * ink); r = S(np.abs(u), half - .0385, half - .0375) * (1 - S(np.abs(u), half - .0350, half - .0340)); m.c = mix(m.c, RED, .85 * r * ink)
    e = S(nz(p, 34, 4, 24, gain=.6) + 1.2 * g.halo[k], .75, 1.15); m.c = mix(m.c, (.830, .760, .620), .75 * e); m.r = mix(m.r, .8, e); st = S(nz(p, 5, 4, 25), .28, .5) * (1 - S(nz(p, 5, 4, 25), .54, .75)); m.c = mix(m.c, m.c * (.62, .50, .36), .6 * st); return m


def _words():
    cv = mk.Canvas(-.10, .10, -.17, .17, 1500); letters.draw(cv, '70A', (0, .020), .062, False, 2.0); letters.draw(cv, '250 V', (0, -.043), .027, False, 2.6); letters.draw(cv, 'MAIN FUSE', (0, .073), .0165, False, 2.6); cv.fill([(-.074, -.0200), (.074, -.0200), (.074, -.0235), (-.074, -.0235)]); return cv
PRINT = _words()


def blade(g, k):
    m = su.copper(g, k, seed=31, polish=.8, dirt=.7); p = g.P[k]; q = S(np.abs(p[:, 0]) + .02 * nz(p, 16, 4, 32), .575, .635); m.c = mix(m.c, (.72, .36, .21), .45 * q); m.r = mix(m.r, .24, .6 * q); b = S(nz(p, 14, 4, 33), .25, .9); m.c = mix(m.c, (.050, .110, .080), .25 * b * (1 - q)); return m
def washer(g, k):
    p = g.P[k]; r = np.hypot(p[:, 1], p[:, 2]); m = su.Mat(len(p), (.230, .150, .085), 0, .6); m.c *= (1 + .2 * nz(p, 30, 3, 41) - .3 * S(r, .15, .2))[:, None]; m.h += .001 * np.sin(r * 230); return m
CAP = [ribbed, coat.knocked(5, 10, (.012, .030), (.0006, .0022)), tarnished, coat.scraped([((.47, .15, .15), .2, (1, .3, 0), 14), ((-.47, .15, .15), .2, (1, .2, .2), 14)], 6, (.62, .60, .56), .5)]
LOOKS = dict(cap=su.look('stainless', seed=3, along=(0, 1, 1), light=.92, scratches=26, then=CAP), foot=su.look('bright', seed=8, light=.8, stain=.7), blade=blade, washer=washer, post=su.look('brass', seed=9, polish=.7), label=label, inside=lambda g, k: su.Mat(len(k), (.16, .11, .06), 0, .8),
             glow=lambda g, k: su.Mat(len(k), (.80, .30, .03), 0, .5), glass=lambda g, k: su.Mat(len(k), (.65, .33, .07), 0, .2))
