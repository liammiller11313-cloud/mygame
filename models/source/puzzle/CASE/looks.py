"""looks.py: what the case is painted with."""
import math, numpy as np, surface as su, marks as mk, coat, letters, transit
S, mix, nz, f32 = su.S, su.mix, su.nz, np.float32
OLIVE, PALE, YELLOW, INK = (.092, .118, .040), (.205, .225, .120), (.800, .560, .110), (.020, .017, .014)
FRONT, REAR, RIGHT, LEFT = (0, 1, 0), (0, -1, 0), (1, 0, 0), (-1, 0, 0)
# The lid's own directions, once it stands open: out of its top, and toward its free edge.
TOP = lambda *q: transit.opened(q); OUT = TOP(0, 0, 1) - TOP(0, 0, 0); UP = TOP(0, 1, 0) - TOP(0, 0, 0)


def rivets(places, look, r=.017, high=.0055):
    """Heads pressed flat: round, a dark line where each meets the sheet."""
    def f(m, g, k):
        p, n = g.P[k], g.N[k]; face = S(n @ np.asarray(look, f32), .7, .9)
        for c in places: d = np.sqrt(((p - np.asarray(c, f32)) ** 2).sum(1)); q = S(r - d, 0, r * .45) * face; m.h += high * q; rim = np.exp(-((d - r) / .0035) ** 2) * face; m.c *= (1 - .55 * rim)[:, None]; m.c = mix(m.c, m.c * 1.35 + .02, .5 * S(r * .6 - d, 0, r * .4) * face)
    return f


def beads(m, g, k):
    """The lid's field: an X pressed into it, as on the can, so that it does not drum."""
    q = (g.P[k] - TOP(0, 0, .778)); x = q @ np.asarray((1, 0, 0), f32); y = q @ UP.astype(f32); d = np.minimum(np.abs(np.abs(x) - np.abs(y)) / 1.414, 9); r = np.maximum(np.abs(x), np.abs(y)); word = S(np.maximum(np.abs(x) / .62, np.abs(y) / .30), .98, 1.04); on = S(.028 - d, 0, .022) * (1 - S(r, .60, .64)) * word; e = 4 * on * (1 - on); m.h += .011 * on; m.c *= (1 - .30 * e)[:, None]; m.c = mix(m.c, m.c * 1.5 + .012, .5 * S(on, .8, 1))


def olive(seed, *then, chips=1.0, wear=.9, fade=.5, low=.10, mud=.85, top=.36, runs=.30):
    return su.look('sheet', colour=OLIVE, seed=seed, chips=chips, wear=wear, dirt=.75, primer=(.150, .055, .034), scratches=30, then=[coat.faded(PALE, fade, seed + 10), coat.knocked(seed + 20, 30, (.014, .055), (.0010, .0050)), *then, coat.rusting(seed + 40, .85, .8, low), coat.runs(seed + 50, runs), coat.dusty(0, top, mud, seed + 60)])
def side(words, at, look, size, seed): return coat.stenciled(words, at, look, color=YELLOW, worn=.42, seed=seed, size=size)
SPARES = side([('SPARES', (0, 0), .150)], (0, .83, .272), FRONT, (1.2, .3), 85)
NORTH = side([('NORTH 4', (0, .0), .100)], (.83, 0, .245), RIGHT, (1.0, .3), 87)
NORTH_L = side([('NORTH 4', (0, .0), .100)], (-.83, 0, .245), LEFT, (1.0, .3), 88)
LID = coat.stenciled([('SPARES', (0, .085), .215), ('FUSE 70A', (0, -.135), .115)], TOP(0, 0, .778), OUT, UP, YELLOW, .42, 89, (1.5, 1.0))
CARRIED = coat.scraped([((.60, .85, .25), .30, (0, .1, 1), 24), ((-.60, .85, .25), .30, (0, .1, 1), 24), ((.85, 0, .2), .34, (.1, 1, .5), 26), ((-.85, 0, .2), .34, (.1, 1, .5), 26), ((0, .84, .08), .8, (1, 0, .05), 40)], 33)


def foam(seed, light=1.0, cut=0.0):
    """Gray foam: open pores, crumbled where things have been pulled out of it, dusty."""
    def f(g, k):
        p, n = g.P[k], g.N[k]; m = su.Mat(len(p), np.asarray((.092, .095, .100)) * light, 0, .92); c, _, i = su.cells(p, 95, seed); d, _, j = su.cells(p, 42, seed + 1); v = nz(p, 6, 4, seed + 2); m.h -= .0016 * S(.40 - c, 0, .2) * (i > .35) + .0030 * S(.26 - d, 0, .12) * (j > .70); m.c *= (1 - .45 * S(.38 - c, 0, .2) * (i > .35) - .5 * S(.26 - d, 0, .12) * (j > .70) + .10 * v)[:, None]
        e = S(g.edge[k] + .5 * nz(p, 30, 3, seed + 3) * g.halo[k], .25, .75); m.c = mix(m.c, (.200, .192, .178), .60 * e); m.h -= .004 * e * S(nz(p, 40, 3, seed + 4), -.1, .6); q = S(n[:, 2] * .5 + v, .35, 1.2); m.c = mix(m.c, (.130, .108, .078), .34 * q); m.c *= (1 - cut * S(.75 - g.ao[k], 0, .5))[:, None]; return m
    return f
def eggs(g, k):
    """The lid's foam: rows of soft bumps."""
    m = foam(71, 1.05)(g, k); q = g.P[k] - TOP(0, 0, .640); x, y = q @ np.asarray((1, 0, 0), f32), q @ UP.astype(f32); w = 2 * math.pi / .172; b = (np.cos(x * w) * np.cos(y * w)); m.h += .030 * b; m.c *= (.66 + .44 * S(b, -.8, .9))[:, None]; m.c = mix(m.c, (.140, .118, .088), .20 * S(b + .4 * nz(q, 7, 3, 72), .3, 1.2)); return m


def _card():
    cv = mk.Canvas(-.46, .46, -.29, .29, 900)
    for c, L, H in letters.line('FUSE 70A', .100, 2.4):
        X, Y = cv.grid(); d = mk.field(L + (0, .125), X, Y)
        for h in H: d = np.minimum(d, -mk.field(h + (0, .125), X, Y))
        np.maximum(cv.a, np.clip(.5 + d * cv.ppu, 0, 1), out=cv.a)
    letters.draw(cv, 'QTY 3', (-.215, -.020), .068, False, 2.6); letters.draw(cv, 'NORTH 4 LIGHT TOWER', (0, .222), .026, False, 3.0)
    for y in (.045, -.085, -.150, -.215): cv.fill([(-.400, y), (.400, y), (.400, y - .0035), (-.400, y - .0035)])
    pen = mk.Canvas(-.46, .46, -.29, .29, 900); mk.text(pen, 'TOOK ONE', (-.385, -.140), .042, 'brush', .0048, 0, False, 1, 3, .8); mk.text(pen, 'TOOK ONE. SORRY', (-.385, -.205), .042, 'brush', .0048, 0, False, 1, 5, .9); return cv, pen
PRINT, PEN = _card()
def card(g, k):
    """A packing card, damp once: what is printed on it, what two people wrote on it, a strip of tape on either upper corner."""
    q = g.P[k] - TOP(0, -.02, .628); u, v = -(q @ np.asarray((1, 0, 0), f32)), q @ UP.astype(f32); p = g.P[k]; m = su.Mat(len(p), (.640, .560, .410), 0, .72); a, b = nz(p, 5, 4, 81), nz(p, 45, 3, 82); m.c *= (1 + .07 * b)[:, None]; m.h += .0004 * b; m.c = mix(m.c, (.350, .235, .115), .60 * S(a - .8 * v, .05, 1.1)); rim = np.exp(-((a - .8 * v - .12) / .05) ** 2); m.c = mix(m.c, (.300, .190, .090), .35 * rim)
    d = np.minimum(.45 - np.abs(u), .28 - np.abs(v)); m.c = mix(m.c, (.260, .170, .085), .5 * S(.03 - d + .02 * b, 0, .03)); m.c = mix(m.c, INK, .90 * PRINT.at(u, v) * np.clip(1 + .5 * nz(p, 26, 3, 83), .3, 1)); m.c = mix(m.c, (.020, .030, .130), 1.0 * PEN.at(u, v))
    for s in (-1, 1): x, y = (u - s * .40), v - .245; w = (x * .6 * s + y * .8); on = S(.052 - np.abs(w), 0, .003); m.c = mix(m.c, (.480, .430, .310), .8 * on); m.r = mix(m.r, .35, on); m.h += .0012 * on
    return m


RIM = [coat.knocked(61, 40, (.010, .035), (.0008, .0036)), coat.scraped([((0, .85, .55), .9, (1, 0, .1), 40), ((.85, 0, .55), .9, (0, 1, .1), 30), ((-.85, 0, .55), .9, (0, 1, .1), 30)], 62, (.62, .61, .59), .7)]
def dull(m, g, k):
    p = g.P[k]; v = nz(p, 8, 4, 63); m.c = mix(m.c, (.330, .325, .305), .55 * S(v + .6, 0, 1.2)); m.r = mix(m.r, .50, .6 * S(v + .5, 0, 1.1)); d = S(.82 - g.ao2[k], 0, .45); m.c = mix(m.c, (.050, .040, .028), .7 * d); m.r = mix(m.r, .8, d); m.m *= .62 * (1 - .5 * d)
def alu(seed): return su.look('stainless', seed=seed, light=.95, scratches=40, along=(1, 0, 0), then=[*RIM, dull])
def steel(seed, light=.80, *then): return su.look('bright', seed=seed, light=light, stain=.8, dirt=.9, then=[*then, coat.rusting(seed + 3, .55, .8)])
CORNERS = [((x * (.83 + .017) if a else x * q), (y * q if a else y * (.83 + .017)), z) for x in (-1, 1) for y in (-1, 1) for a in (0, 1) for q, z in ((.610, .050), (.610, .130), (.690, .160))]
def guard(g, k):
    m = su.phosphate(g, k, 91, 1.35, 1.0, .9, 60); p, n = g.P[k], g.N[k]
    for look in (FRONT, REAR, RIGHT, LEFT): rivets([c for c in CORNERS if abs(np.dot(c, look) - .847) < .01], look, .0165, .006)(m, g, k)
    coat.knocked(92, 20, (.012, .04), (.001, .004))(m, g, k); coat.rusting(94, .85, 1.0, .1)(m, g, k); coat.dusty(0, .24, .8, 95)(m, g, k); return m
PINS = [(x + a, .852, z) for x in (-.60, .60) for a in (-.062, .062) for z in (.312, .356)]
def sleeve(g, k):
    p = g.P[k]; m = su.rubber(g, k, seed=31, colour=(.040, .039, .037), wear=.9, dust=.7); w = np.abs(su.frac(p[:, 1] / .0245) - .5) * 2; cut = S(.34 - w, 0, .22) * (np.abs(p[:, 1]) < .176); m.h -= .0042 * cut; m.c *= (1 - .55 * cut)[:, None]; m.c = mix(m.c, (.135, .130, .120), .45 * S(nz(p, 14, 4, 33) + .3 * g.halo[k], .1, .9) * (1 - cut)); return m


def split(m, g, k):
    """Where one knuckle of a hinge ends and the next begins."""
    x = np.abs(g.P[k][:, 0]) - .5; q = np.maximum(np.exp(-((x - .050) / .0045) ** 2), np.exp(-((x + .050) / .0045) ** 2)); m.h -= .006 * q; m.c *= (1 - .85 * q)[:, None]
LOOKS = dict(knuckle=steel(56, .75, split), shell=olive(1, SPARES, NORTH, NORTH_L, CARRIED), rim=alu(11), lidrim=alu(12), lidlip=alu(13), lidside=olive(3, low=None, mud=.35, chips=1.1), top=olive(4, beads, LID, low=None, mud=.45, fade=.7, runs=.35),
             foam=foam(41, 1.0, .3), pocket=foam(44, .80, .6), floor=foam(47, .75, .6), eggs=eggs, card=card, guard=guard, latch=steel(51, .85, rivets(PINS, FRONT, .013, .004)), pinned=steel(52, .75), lever=steel(53, .95), wire=steel(54, .85), stay=steel(55, .80), grip=sleeve)
