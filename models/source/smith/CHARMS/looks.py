"""looks.py: what the charms are made of. A name is '<charm>.<part>' or '<part>' for all. Places in the charm's own frame (kit axes: the face toward -Y, up +Z)."""
import math, numpy as np
from paint import *
from paint import _along
import charms
rgb = ar.rgb
def P(p, **k): LOOKS.update({f'{p}.{a}': f for a, f in k.items()})
def local(p, g, k): M = charms.PLACE[p]; return ((g.P[k] - SP['GC_' + p]) @ M[:3, :3].T + M[:3, 3]).astype(np.float32)

# ── vinyl ────────────────────────────────────────────────────────────────────
def vinyl(colour, seed=1, rough=.34, then=(), dark=.62, light=1.25, tint=(.34, .16, .09)):
    """A soft toy's plastic: clean, a little see-through, warm in the folds, rubbed paler where it has been touched."""
    c = np.asarray(rgb(*colour), np.float32); then = [then] if callable(then) else then
    def f(g, k):
        p = g.P[k]; m = su.Mat(len(p), c, 0., rough); m.c *= (1 + .06 * nz(p, 9, 4, seed) + .03 * nz(p, 60, 2, seed + 1))[:, None]; [t(m, g, k) for t in then]; w = 1 - S(g.ao[k], .35, .85); m.c = m.c * (1 - w[:, None] * (1 - np.asarray(tint) - .28) * dark); w = 1 - S(g.ao2[k], .30, .75); m.c *= (1 - .55 * w)[:, None]; e = S(g.halo[k], .06, .35); m.c = mix(m.c, np.minimum(m.c * light + .01, .95), .5 * e); m.r = (m.r + .07 * S(nz(p, 14, 4, seed + 2), 0, 1)).astype(np.float32); m.h += .00006 * nz(p, 160, 2, seed + 3); return m
    return f
def line(m, w, dark=.30, deep=.0012): m.c = m.c * (1 - (1 - dark) * w)[:, None]; m.h -= (deep * w).astype(np.float32)
HIDE, DARKER, PALE, IVORY = (158, 106, 74), (128, 82, 58), (232, 196, 164), (244, 236, 216)
def hide(p, gold=False):
    def f(m, g, k):
        q = local(p, g, k); x, y, z = q.T; ax = np.abs(x)
        belly = 1 - S(np.sqrt((x / .27) ** 2 + ((z - .40) / .30) ** 2) + .02 * nz(q, 6, 2, 5), .92, 1.0); belly *= (y < -.05); edge = np.exp(-((np.sqrt((x / .27) ** 2 + ((z - .40) / .30) ** 2) - .97) / .035) ** 2) * (y < -.05)
        if not gold: m.c = mix(m.c, rgb(236, 204, 168), .92 * belly); m.c = mix(m.c, rgb(222, 122, 96), .45 * np.exp(-((ax - .275) ** 2 + (z - 1.0) ** 2) / .0065) * (y < -.1))
        line(m, edge * .8, .55, .0010)
        # brows, one short stroke over each eye; a mouth's corner; the line where the mould's halves met
        u = (ax - .195); v = z - 1.272 + 2.0 * u * u; w = (1 - S(np.abs(v), .010, .017)) * (1 - S(np.abs(u), .070, .088)) * (y < -.05); m.c = mix(m.c, rgb(70, 42, 30) if not gold else m.c * .25, .9 * w); m.h -= .0008 * w
        seam_ = (1 - S(np.abs(y - .035), .004, .009)) * (np.abs(g.N[k][:, 1]) < .8); line(m, seam_, .72, .0008)
        # soft folds behind the neck
        for z0 in (.70, .78): line(m, np.exp(-((z - z0 - .10 * y) / .012) ** 2) * (y > .02) * .7, .62, .0016)
        # a tummy button, and his mark on his back: W
    return f
def muzzle(p, gold=False):
    def f(m, g, k):
        q = local(p, g, k); x, y, z = q.T; ax = np.abs(x); d = np.zeros(len(x), np.float32)
        for u, w in ((.085, .960), (.135, .968), (.185, .955), (.075, .905), (.125, .905), (.175, .905), (.10, .855), (.150, .860)): d = np.maximum(d, 1 - S(np.hypot(ax - u, z - w), .0095, .0165))
        m.c = mix(m.c, m.c * (.16 if not gold else .22), .85 * d * (y < -.42)); m.h -= .0011 * d * (y < -.42); line(m, (1 - S(ax, .004, .015)) * (y < -.40), .35, .0014)
    return f
def eye(p, own=None):
    """A black bead with two lights in it."""
    def f(g, k):
        q = local(p, g, k); x, y, z = q.T; ax = np.abs(x) - .185; m = su.Mat(len(x), rgb(26, 20, 20), 0., .14); m.c = mix(m.c, rgb(92, 54, 34), .75 * S(-(z - 1.125), .0, .06)); s = np.sign(x); a = 1 - S(np.hypot(x - s * .185 + .022, z - 1.170), .0195, .0245); b = 1 - S(np.hypot(x - s * .185 - .024, z - 1.108), .0085, .0125); m.c = mix(m.c, (.93, .93, .91), np.maximum(a, b)); return m
    return f
def ivory(colour=IVORY):
    def f(m, g, k): p = g.P[k]; m.c = mix(m.c, m.c * np.asarray((.74, .54, .32)), .75 * (1 - S(g.ao[k], .45, .95))); m.c *= (1 + .08 * nz(p, (60, 60, 14), 3, 7))[:, None]
    return f
def gold(seed, then=(), rough=.25): return Lk('brass', seed=seed, polish=1.15, dirt=.25, wear=.6, then=[ar.toned((246, 190, 76), .90, rough, .03, (1.04, 1.0, .92), seed=seed), *([then] if callable(then) else then), ar.joints(.55, .30, .66, (.10, .045, .010))])

# ── the cord and what is on it ───────────────────────────────────────────────
STEEL_ = sat(301, (176, 173, 166), 1.0, [], .5, rough=.22)
LOOKS = dict(cord=Lk('cord', seed=302, colour=(.115, .100, .068), second=(.045, .042, .036), strand=.0052, dirt=.4), thread=web(303, (140, 46, 34)), ring=STEEL_, eyelet=STEEL_, chain=sat(304, (170, 168, 162), 1.0, [], .4, rough=.24), string=Lk('cord', seed=305, colour=(.36, .30, .20), second=(.24, .19, .12), strand=.0046, dirt=.4), brass=Lk('brass', seed=306, polish=1.0, dirt=.5), copper=Lk('copper', seed=307, polish=.95, dirt=.5), sole=Lk('dark'))
for n_, q_ in (('Wally', 311), ('RocketWally', 331)):
    P(n_, hide=vinyl(HIDE, q_, then=hide(n_)), flip=vinyl(DARKER, q_ + 1), flip2=vinyl(DARKER, q_ + 2), muzzle=vinyl(PALE, q_ + 3, then=muzzle(n_)), chin=vinyl((196, 128, 100), q_ + 4), nose=vinyl((44, 32, 32), q_ + 5, rough=.18, light=1.1), eye=eye(n_), tusk=vinyl(IVORY, q_ + 6, rough=.24, then=ivory()), whisker=vinyl((240, 228, 204), q_ + 7))
P('GoldWally', hide=gold(321, hide('GoldWally', True)), flip=gold(322), flip2=gold(323), muzzle=gold(324, muzzle('GoldWally', True)), chin=gold(325), nose=gold(326), eye=eye('GoldWally'), tusk=gold(327, ar.toned((255, 226, 150), 1.0, .15, .02)), whisker=gold(328), ring=gold(329), eyelet=gold(330))

# ── the rocket: enamelled tin ────────────────────────────────────────────────
def enamel(seed, colour, then=(), chips=1.0): return Lk('sheet', seed=seed, colour=rgb(*colour), wear=.8, dirt=.45, chips=chips, scratches=14, primer=(.20, .15, .11), then=[(lambda m, g, k: setattr(m, 'r', np.clip(m.r - .20, .18, 1).astype(np.float32))), *([then] if callable(then) else then)])
def rocket_marks(m, g, k):
    """Two red rings, a row of rivets, his number."""
    c, d, u = charms.ROCKET; q = g.P[k] - SP['GC_RocketWally'] - c; a = q @ d; v = q @ u; w = np.cross(u, d); s = q @ w; ang = np.arctan2(v, s)
    for a0, h in ((.030, .0045), (-.066, .0035)): t = 1 - S(np.abs(a - a0), h, h + .0014); m.c = mix(m.c, rgb(182, 48, 36), t); m.m *= 1 - t
    n = ang / (2 * math.pi) * 16; r = np.hypot((n - np.round(n)) * 2 * math.pi * .046 / 16, a + .052); t = 1 - S(r, .0021, .0032); m.h += .0012 * t; ring = np.exp(-((r - .0040) / .0009) ** 2); m.c *= (1 - .45 * ring)[:, None]
P('RocketWally', tin=enamel(341, (232, 218, 188), [rocket_marks, lambda m, g, k: words('RocketWally', [('W-7', (0, 0), .030)], charms.ROCKET[0] + charms.ROCKET[0] * 0 + np.array([.010, -.046, -.004]), B, charms.ROCKET[2], filled=rgb(44, 52, 74), deep=.0006, depth=.012, worn=.1)(m, g, k)]), nozzle=sat(342, (120, 116, 108), 1.0), band=sat(343, (196, 158, 84), 1.0, [], .4), nosecone=enamel(344, (184, 48, 36), chips=.4), fin=ar.calm(enamel(345, (184, 48, 36), chips=.4), .10))
def flame(g, k): c, d, u = charms.ROCKET; q = g.P[k] - SP['GC_RocketWally'] - c; a = -(q @ d); m = su.Mat(len(a), (.9, .5, .1), 0, .30); m.c = su.ramp(np.clip((a - .090) / .052 + .12 * nz(q, 60, 2, 3), 0, 1), [(0, (.96, .80, .34)), (.45, (.94, .44, .05)), (1, (.70, .12, .02))]); return m
P('RocketWally', flame=flame)

# ── the tags ─────────────────────────────────────────────────────────────────
def struck(i, lines):
    """Letters struck through from behind: cut in and blacked, so that one reads them in any light."""
    cv = mk.Canvas(-.062, .062, -.232, .02, 3000); [mk.text(cv, t, (.012 * i, y), h, middle=True, w=h * .105, unsteady=.35, seed=i * 10 + j) for j, (t, y, h) in enumerate(lines)]
    def f(m, g, k):
        o, a, b, n = charms.TAGS[i]; d = g.P[k] - SP['GC_DogTags'] - o; u, v = d @ a, d @ b; q = cv.at(u, v) * (g.N[k] @ n > .5); near_ = su.soft(g, q, 3.0 * g.res / 2048, k); m.h -= .0022 * q; m.c *= (1 - .30 * np.clip(near_ * 1.6 - q, 0, 1))[:, None]; m.c = mix(m.c, (.030, .028, .026), .92 * S(q, .25, .7)); m.m *= 1 - .7 * S(q, .25, .7); m.r = mix(m.r, .6, S(q, .25, .7)); c2 = np.abs(np.hypot(u * 1.0, np.maximum(np.abs(v + .096) - .054, 0)) - .0535); m.h -= .0014 * np.exp(-(c2 / .0016) ** 2)
    return f
P('DogTags', tag1=sat(351, (182, 181, 176), 1.0, [struck(0, [('WALLY', -.050, .0225), ('NO. 001', -.084, .0125), ('BIG TOOTH', -.108, .0115), ('LIKES FISH', -.131, .0115), ('GOOD BOY', -.154, .0115)])], .5, rough=.42, metal=.72), tag2=sat(352, (166, 165, 161), 1.0, [struck(1, [('IF', -.056, .0150), ('FOUND', -.083, .0168), ('FEED', -.114, .0215)])], .5, rough=.42, metal=.72), rim=Lk('rubber', seed=353, colour=(.022, .021, .021), dust=.3))

# ── the round ────────────────────────────────────────────────────────────────
def clover(cv, s=1.0):
    """Four leaves, each a heart, and a stalk."""
    for a in (45, 135, 225, 315):
        c, n = math.cos(math.radians(a)), math.sin(math.radians(a)); t = np.linspace(0, 2 * math.pi, 24)[:-1]; hx = .0011 * 16 * np.sin(t) ** 3; hy = .0011 * (13 * np.cos(t) - 5 * np.cos(2 * t) - 2 * np.cos(3 * t) - np.cos(4 * t)) + .0195; cv.fill([((x * n + y * c) * s, (-x * c + y * n) * s) for x, y in zip(hx, hy)])
    cv.stroke([(0, -.002), (.004 * s, -.030 * s), (.013 * s, -.047 * s)], .0024, .0018, 1, True)
def clover_vein(cv): [cv.stroke([(.004 * math.cos(math.radians(a)), .004 * math.sin(math.radians(a))), (.024 * math.cos(math.radians(a)), .024 * math.sin(math.radians(a)))], .0014, .0010, 1, True) for a in (45, 135, 225, 315)]
def rolled_cut(p, draw, at_, r, size=(.16, .16), deep=.0018, filled=None, ppu=3000):
    cv = mk.Canvas(-size[0] / 2, size[0] / 2, -size[1] / 2, size[1] / 2, ppu); draw(cv); return mk.cut(cv, mk.rolled(at(p, at_), U, r, B), deep, .10, filled, .1)
P('LuckyRound', brass=Lk('brass', seed=361, polish=1.05, dirt=.4, then=[ar.toned((222, 176, 92), .78, .32, .05, seed=361), rolled_cut('LuckyRound', clover, (0, 0, -.196), .051, filled=(.035, .155, .040)), rolled_cut('LuckyRound', clover_vein, (0, 0, -.196), .051, filled=(.10, .30, .09)), rolled_cut('LuckyRound', lambda cv: mk.text(cv, 'LUCKY', (0, 0), .0165, middle=True, w=.0018, unsteady=.2), (0, 0, -.253), .050), rolled_cut('LuckyRound', lambda cv: [cv.stroke([(-.078, h), (.078, h)], .0010, None, 1, True) for h in (-.004, .004)], (0, 0, -.1478), .051)]), copper=Lk('copper', seed=362, polish=1.05, dirt=.4, then=ar.toned((206, 120, 80), .78, .34, .05, seed=362)), primer=Lk('copper', seed=363, polish=.9))

# ── the dice ─────────────────────────────────────────────────────────────────
SPOTS = {1: [(0, 0)], 2: [(-1, -1), (1, 1)], 3: [(-1, -1), (0, 0), (1, 1)], 4: [(-1, -1), (1, 1), (-1, 1), (1, -1)], 5: [(-1, -1), (1, 1), (-1, 1), (1, -1), (0, 0)], 6: [(-1, -1), (-1, 0), (-1, 1), (1, -1), (1, 0), (1, 1)]}
def bone(i, seed, faces):
    """Old bone: yellow at the corners, fine dark pores in one direction; pips drilled and blacked. faces: the number on -y, +y, -x, +x, -z, +z."""
    def f(g, k):
        M = charms.DIE[i]; q = (g.P[k] - SP['GC_Dice']) @ M[:3, :3].T + M[:3, 3]; n = g.N[k] @ M[:3, :3].T; m = su.Mat(len(q), rgb(232, 220, 190), 0., .30); m.c *= (1 + .05 * nz(q, 12, 4, seed))[:, None]; f1, _, id_ = su.cells(su.V(q[:, 0] * 260, q[:, 1] * 260, q[:, 2] * 40), 1, seed); pore = S(.42 - f1, 0, .2) * (id_ > .72); m.c = m.c * (1 - .35 * pore)[:, None]; m.h -= .0002 * pore; w = S(g.halo[k], .05, .45); m.c = mix(m.c, m.c * np.asarray((.80, .62, .40)), .55 * w); m.r = m.r - .06 * w; ax = np.argmax(np.abs(n), 1); sg = np.take_along_axis(n, ax[:, None], 1)[:, 0] > 0
        for a in range(3):
            for s in (0, 1):
                on_ = (ax == a) & (sg == bool(s)); num = faces[[(1), (0), (2)][a] * 0 + {1: 0, 0: 2, 2: 4}[a] + s]; u, v = [q[:, j] for j in range(3) if j != a]
                for x, y in SPOTS[num]:
                    if num == 6: x, y = x, y * .95
                    r0 = .0088 if num != 1 else .0135; d = np.hypot(u - x * .0245, v - y * .0245); t = (1 - S(d, r0 * .90, r0 * 1.08)) * on_; m.c = mix(m.c, rgb(24, 20, 18) if num != 1 else rgb(150, 30, 22), .95 * t); m.h -= .0030 * (1 - S(d, r0 * .55, r0)) * on_; m.r = mix(m.r, .5, t); rim = np.exp(-((d - r0 * 1.18) / .0011) ** 2) * on_; m.c *= (1 - .22 * rim)[:, None]
        return m
    return f
P('Dice', die1=bone(1, 371, (4, 3, 1, 6, 5, 2)), die2=bone(2, 372, (3, 4, 6, 1, 2, 5)))

# ── the duck ─────────────────────────────────────────────────────────────────
def duck(m, g, k):
    q = (g.P[k] - SP['GC_Duck'] - (0, 0, -.410)) / .2100; x, y, z = q.T; ax = np.abs(x); m.c = mix(m.c, rgb(236, 140, 24), .40 * S(-z, -.35, .02)); m.c = mix(m.c, rgb(240, 126, 50), .35 * np.exp(-((ax - .24) ** 2 + (z - .90) ** 2) / .006) * (y < -.2))
    for i in range(3): line(m, (1 - S(np.abs(z - .40 - .075 * i + .22 * (y - .30) ** 2 * 3), .005, .011)) * S(y, .10 + .06 * i, .16 + .06 * i) * (1 - S(y, .40, .46)) * (ax > .33), .60, .0016)
    # the helmet's strap: a brown band down the cheeks and under the beak
    d = np.abs(y + .165 + .16 * (1.0 - z)); w = (1 - S(d, .026, .032)) * (z > .74) * (z < 1.2); m.c = mix(m.c, rgb(92, 58, 38), w); m.h += .0014 * w; m.r = mix(m.r, .6, w); st = (1 - S(np.abs(d - .021), .002, .005)) * (np.abs(z / .03 - np.round(z / .03)) < .3) * w; m.c = mix(m.c, rgb(200, 170, 120), .8 * st)
def duck_eye(g, k): q = (g.P[k] - SP['GC_Duck'] - (0, 0, -.410)) / .2100; x, y, z = q.T; m = su.Mat(len(x), rgb(20, 18, 20), 0., .14); s = np.sign(x); a = 1 - S(np.hypot(x - s * .160 + .015, z - 1.062), .0135, .0180); b = 1 - S(np.hypot(x - s * .160 - .017, z - 1.018), .0065, .0100); m.c = mix(m.c, (.93, .93, .91), np.maximum(a, b)); return m
def beak_line(m, g, k): q = (g.P[k] - SP['GC_Duck'] - (0, 0, -.410)) / .2100; x, y, z = q.T; line(m, (1 - S(np.abs(z - .893 - .16 * (y + .5)), .004, .010)) * (y < -.42), .35, .0014); [line(m, 1 - S(np.hypot(np.abs(x) - .040, (y + .47) * .8), .010, .016), .30, .0012) for _ in (0,)]
_sign = mk.Canvas(-.10, .10, -.05, .05, 3000); mk.text(_sign, 'D-1', (0, 0), .030, middle=True, w=.0032, unsteady=.2)
helmet_sign = mk.painted(_sign, mk.flat(at('Duck', (0, -.080, -.152)), (0, -.86, .50), U, depth=.06, facing=.30), (.62, .60, .52), .2)
P('Duck', duck=vinyl((246, 192, 44), 381, rough=.30, then=duck, tint=(.46, .22, .03)), beak=vinyl((232, 104, 30), 382, rough=.32, then=beak_line), eye=duck_eye, helmet=enamel(383, (92, 100, 66), [helmet_sign], .9), helmetin=Lk('dark', light=1.6))

# ── the bulb ─────────────────────────────────────────────────────────────────
def glassy(g, k):
    """Old glass with its wire in it: amber, paler in the middle, the stem and the bent filament as one sees them through it."""
    q = g.P[k] - SP['GC_Bulb'] - (0, 0, -.330); x, y, z = q.T; r = np.hypot(x, y); s = x; m = su.Mat(len(x), rgb(250, 198, 116), 0., .14); m.c = mix(m.c, rgb(255, 232, 178), .8 * np.exp(-((z / .058) ** 2))); m.c = mix(m.c, rgb(168, 104, 46), .75 * S(z, .055, .130)); m.c = mix(m.c, rgb(226, 150, 70), .55 * S(-z, .045, .085))
    # stem and wires
    st = (1 - S(np.abs(s), .0085, .0125)) * S(z, .020, .026); m.c = mix(m.c, rgb(232, 196, 140), .55 * st)
    for a in (-1, 1): t = np.clip((.050 - z) / .046, 0, 1); d = np.abs(s - a * (.010 + .030 * t)); w = (1 - S(d, .0016, .0032)) * (z < .052) * (z > .004); m.c = mix(m.c, rgb(150, 100, 60), .60 * w)
    zz = .004 + .0125 * np.abs(((s / .0135 + 100) % 2) - 1); w = (1 - S(np.abs(z - zz), .0022, .0046)) * (np.abs(s) < .041); hal = np.exp(-((z - .010) / .018) ** 2) * (np.abs(s) < .050); m.c = mix(m.c, rgb(255, 214, 140), .50 * hal); m.c = mix(m.c, rgb(255, 236, 170), .9 * S(w, .1, .5)); m.c = mix(m.c, rgb(236, 96, 16), .95 * S(w, .55, .95)); m.c = mix(m.c, m.c * .82, .5 * S(nz(q, 24, 4, 5), .3, 1.1)); return m
P('Bulb', glass=glassy, screw=Lk('brass', seed=391, polish=.9, dirt=.8, then=[ar.toned((206, 166, 96), .92, .28, .08, seed=391), grooves('Bulb', 2, [-.113 - .0220 - i * .0145 for i in range(5)], .0034, .0045, .62)]), black=plain((.018, .016, .015), 0, .3))
