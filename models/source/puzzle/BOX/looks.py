"""looks.py: what the junction box is painted with."""
import math, numpy as np, surface as su, marks as mk, coat, letters, box
S, mix, nz, f32 = su.S, su.mix, su.nz, np.float32
ORANGE, PALE, FRAME, BLACK, WHITE, RED, INK, YELLOW = (.600, .225, .020), (.700, .390, .110), (.036, .037, .040), (.014, .013, .012), (.700, .680, .610), (.400, .022, .014), (.020, .017, .014), (.720, .430, .025)
FRONT, REAR, RIGHT, LEFT, UP = (0, 1, 0), (0, -1, 0), (1, 0, 0), (-1, 0, 0), (0, 0, 1)
PRIMER = (.150, .055, .034)


def rivets(places, look, r=.017, high=.0055):
    """Heads pressed flat: round, a dark line where each meets the sheet."""
    def f(m, g, k):
        p, n = g.P[k], g.N[k]; face = S(n @ np.asarray(look, f32), .7, .9)
        for c in places: d = np.sqrt(((p - np.asarray(c, f32)) ** 2).sum(1)); q = S(r - d, 0, r * .45) * face; m.h += high * q; rim = np.exp(-((d - r) / .0045) ** 2) * face; m.c *= (1 - .60 * rim)[:, None]; m.c = mix(m.c, m.c * 1.4 + .025, .5 * S(r * .6 - d, 0, r * .4) * face)
    return f
def draw(size, lines, ppu=600, boxes=()):
    """Printed words and bars on a canvas: (words, middle, height, gap between letters), (from x, from y, to x, to y)."""
    cv = mk.Canvas(-size[0] / 2, size[0] / 2, -size[1] / 2, size[1] / 2, ppu)
    for s, at, h, *gap in lines: letters.draw(cv, s, at, h, False, *(gap or (2.6,)))
    for a, b, c, d in boxes: cv.fill([(a, b), (c, b), (c, d), (a, d)])
    return cv


def streaked(places, seed=61, tint=(.120, .038, .012)):
    """Rust that has run down from single places: (where it begins, how wide, how long)."""
    def f(m, g, k):
        p, n = g.P[k], g.N[k]
        for i, (c, w, l) in enumerate(places):
            side = np.abs(np.asarray(c)[0] - p[:, 0]) < .1 if abs(c[1]) < .4 and abs(c[0]) > .9 else np.abs(p[:, 1] - c[1]) < .1; x = (p[:, 1] - c[1]) if abs(c[1]) < .4 and abs(c[0]) > .9 else (p[:, 0] - c[0]); t = (c[2] - p[:, 2]) / l; x = x + .010 * nz(su.V(p[:, 2] * 7, i * 3.1, 0), 1, 2, seed); q = np.exp(-(x / (w * (1 - .45 * np.clip(t, 0, 1)))) ** 2) * S(t, -.02, .05) * (1 - S(t, .25, 1)) * side * np.clip(.65 + .7 * nz(su.V(x * 60, p[:, 2] * 2.2, i), 1, 3, seed + 1), 0, 1); m.c = mix(m.c, tint, .85 * q); m.r = mix(m.r, .8, q); m.m *= 1 - q
    return f


def orange(seed, *then, chips=1.0, fade=.5, low=None, mud=0.0, band=(-1.2, -.7), runs=.25, dirt=.8): return su.look('sheet', colour=ORANGE, seed=seed, chips=chips, wear=.9, dirt=dirt, primer=PRIMER, scratches=16, then=[coat.faded(PALE, fade, seed + 10), coat.knocked(seed + 20, 26, (.018, .070), (.0010, .0050)), *then, coat.rusting(seed + 40, .95, .85, low), coat.runs(seed + 50, runs), coat.dusty(*band, max(mud, .001) + .3, seed + 60)])
def dark(seed, *then, chips=.9, light=1.0, low=None, runs=.22): return su.look('sheet', colour=tuple(q * light for q in FRAME), seed=seed, chips=chips, wear=.9, dirt=.6, primer=PRIMER, scratches=18, then=[coat.faded(np.asarray(FRAME) * 2.4 + .01, .5, seed + 10), coat.knocked(seed + 20, 18, (.014, .05), (.0008, .0036)), *then, coat.rusting(seed + 40, .85, .8, low), coat.runs(seed + 50, runs, (.10, .040, .016))])
def steel(seed, light=.72, *then): return su.look('bright', seed=seed, light=light, stain=.8, dirt=.9, scratches=24, then=[*then, coat.rusting(seed + 3, .55, .9)])


SIDE = lambda look, seed: coat.stenciled([('NORTH 4', (0, .055), .120), ('N4-J', (0, -.075), .070)], (.94 * look[0], -.06, .905), look, color=BLACK, worn=.40, seed=seed, size=(1.0, .5), depth=.015)
VENTED = streaked([((s * .94, y, -.10), w, l) for s in (-1, 1) for y, w, l in ((-.26, .022, .62), (.05, .015, .40), (.17, .028, .75))])
def seam(m, g, k):
    """A line of spot welds down each side, where the frame inside is fixed."""
    p, n = g.P[k], g.N[k]; on = S(np.abs(n[:, 0]), .7, .9); z = (su.frac(p[:, 2] / .21) - .5) * .21; d = np.hypot(z, p[:, 1] - .345); q = np.exp(-(d / .013) ** 2) * on; m.h -= .0040 * q; m.c *= (1 - .35 * np.exp(-((d - .014) / .006) ** 2) * on)[:, None]
SHEET = orange(1, seam, SIDE(RIGHT, 85), SIDE(LEFT, 86), VENTED, low=-.80, mud=.4)


FRAMED = dark(21, streaked([((x, .63, z), .020, .30) for x in (-.947, .947) for z in (1.02, -.36)], 71), low=-1.0)
COVER = orange(31, rivets([(x, .590, z) for x in (-.845, .845) for z in (-.725, -1.035)], FRONT, .016, .006), fade=.35, runs=.35)
def gasket(m, g, k):
    """Black rubber round the inside of the bezel, dust in it."""
    p = g.P[k]; d = np.maximum(np.abs(p[:, 0]) - .816, np.abs(p[:, 2] - .814) - .278); q = S(.016 - d, 0, .003); m.c = mix(m.c, (.013, .013, .013), q); m.m *= 1 - q; m.r = mix(m.r, .85, q)


def lip(m, g, k):
    """The trailer's stripes along the edge of the hood."""
    p, n = g.P[k], g.N[k]; on = S(n[:, 1], .5, .7) * S(p[:, 1], .74, .78) * (1 - S(p[:, 2], 1.238, 1.246)); s = S(np.abs(su.frac((p[:, 0] + p[:, 2] * .9) / .264) - .5), .245, .255); su.paint_on(m, g, k, on * s, YELLOW, .38, 311); su.paint_on(m, g, k, on * (1 - s) * .9, (.016, .016, .016), .3, 312)
def seams(m, g, k):
    """Two folds along the roof, that keep it stiff."""
    p, n = g.P[k], g.N[k]; on = S(n[:, 2], .7, .9)
    for x in (-.55, .22): d = np.abs(p[:, 0] - x); q = S(.026 - d, 0, .016) * on * S(p[:, 1], -.33, -.30) * (1 - S(p[:, 1], .69, .73)); m.h += .012 * q; e = 4 * q * (1 - q); m.c *= (1 - .3 * e)[:, None]
HOOD = dark(41, seams, lip, coat.scraped([((.3, .5, 1.28), .8, (1, .3, 0), 30)], 45), light=1.1)


def spun(m, g, k):
    p = g.P[k]; a = np.arctan2(p[:, 1], p[:, 0] - .6); r = np.hypot(p[:, 1], p[:, 0] - .6); on = S(r, .312, .317) * (1 - S(p[:, 2], 1.36, 1.372)); w = np.abs(su.frac(a * 30 / (2 * math.pi)) - .5) * 2; m.h -= .006 * on * S(w, .5, .9); m.c *= (1 - .35 * on * S(w, .5, .9))[:, None]
def ruled(fn, *then):
    def f(g, k): m = fn(g, k); [q(m, g, k) for q in then]; return m
    return f


# ── the plates ───────────────────────────────────────────────────────────────
def enamel(seed, *then, color=WHITE, rust=.95):
    """Enamel on a steel plate: smooth, yellowed, black chips at its edges and round its rivets, with a brown rim to each."""
    def f(g, k):
        p = g.P[k]; m = su.Mat(len(p), color, 0, .32); v = nz(p, 6, 4, seed); m.c *= (1 + .04 * nz(p, 40, 2, seed + 1))[:, None]; m.c = mix(m.c, np.asarray(color) * (.80, .66, .42), .55 * S(v, -.1, .9)); [q(m, g, k) for q in then]
        q = nz(p, 24, 4, seed + 2, gain=.6) + 1.1 * g.halo[k] + 1.7 * g.edge[k]; a, b = S(q, 1.20, 1.45) * rust, S(q, 1.38, 1.46) * rust; m.c = mix(m.c, coat.RUST_LIGHT, .8 * a); m.c = mix(m.c, (.030, .018, .013), b); m.r = mix(m.r, .75, a); m.h -= .0014 * b; coat.runs(seed + 5, .28)(m, g, k); su.grime(m, g, k, p, .6); return m
    return f
def printed(cv, where, color, thin=.25, seed=5):
    on = mk.on(cv, where)
    return lambda m, g, k: m.c.__setitem__(slice(None), mix(m.c, color, on(g, k) * np.clip(1 - thin * S(nz(g.P[k], 13, 4, seed), .1, .8), 0, 1)))
def corners(c, w, h): return [(c[0] + a * w, c[1], c[2] + b * h) for a in (-1, 1) for b in (-1, 1)]
def bordered(w, h, t=.010, q=.018): return [(-w + q, -h + q, w - q, -h + q + t), (-w + q, h - q - t, w - q, h - q), (-w + q, -h + q, -w + q + t, h - q), (w - q - t, -h + q, w - q, h - q)]


D = mk.flat((-.45, .607, -.870), FRONT, UP, .03, .7); N = mk.flat((.45, .607, -.870), FRONT, UP, .03, .7)
DANGER = enamel(201, printed(draw((.84, .32), [], 700, [(-.405, .008, .405, .145)]), D, RED), printed(draw((.84, .32), [('DANGER', (0, .076), .098, 3.2)], 900), D, (.72, .70, .64), .15), printed(draw((.84, .32), [('HIGH VOLTAGE', (0, -.072), .072, 2.4)], 900), D, INK), rivets(corners((-.45, .607, -.870), .398, .135), FRONT, .012, .005))
# The number itself is the game's: every tower has its own.
NUMBER = enamel(211, printed(draw((.84, .32), [('240 V 60 HZ', (.0, -.098), .044, 3.0)], 900, bordered(.42, .16, .007)), N, INK), rivets(corners((.45, .607, -.870), .390, .128), FRONT, .012, .005))


# ── the door. Its two sides share the picture: here it hangs on the right. ───
def inside(p):
    """A place of the door in its own frame: out along it from the pin, toward its inside, up."""
    c, n = math.cos(box.TURN), math.sin(box.TURN); x, y = np.abs(p[:, 0]) - 1.05, p[:, 1] - .60; return x * c + y * n, -x * n + y * c, p[:, 2]
def sealed(m, g, k):
    """The rubber that keeps the rain out, glued round the inside of the door, torn in one place."""
    p, n = g.P[k], g.N[k]; x, y, z = inside(p); d = np.minimum(.97 - np.abs(x - 1.01), 1.17 - np.abs(z)); on = S(y, .066, .072) * S(d, .022, .025) * (1 - S(d, .092, .095)); torn = S(nz(p, 2.3, 3, 131), .42, .46); q = on * (1 - torn); m.c = mix(m.c, (.016, .016, .015), q); m.r = mix(m.r, .85, q); m.m *= 1 - q; m.h += .008 * q * (1 - .4 * np.exp(-((d - .058) / .010) ** 2)); m.c = mix(m.c, (.110, .085, .050), .35 * q * S(nz(p, 9, 4, 132), .0, .9)); m.c = mix(m.c, (.34, .26, .14), .5 * on * torn)
DOOR = orange(101, sealed, low=-1.0, mud=.35, chips=1.1)
def lining(g, k):
    """Pale gray inside, dirt splashed up its foot, a shadow where papers hung."""
    m = su.look('sheet', colour=(.330, .335, .310), seed=111, chips=.8, wear=.8, dirt=.8, primer=PRIMER, scratches=16, then=[coat.faded((.45, .43, .36), .5, 112), coat.runs(114, .30, (.11, .055, .022)), coat.rusting(116, .8, .8, -.95), coat.dusty(-1.05, -.55, .75, 118)])(g, k); return m
def on_door(middle, up=UP, look=1):
    """Where a canvas lies that is read on the door: `middle` in the door's own frame."""
    h = box.hung(1); at = h(np.asarray(middle, float)); return mk.flat(at, h(np.asarray((0, look, 0), float)) - h(np.zeros(3)), up, .03, .7)


def _diagram():
    """The wiring: the generator, the main fuse in red, the breaker, four lamps on one line, and the earth."""
    k, r = mk.Canvas(-.60, .60, -.43, .43, 700), mk.Canvas(-.60, .60, -.43, .43, 700); w = .0050; L = lambda *P: [k.stroke([a, b], w, None, 1, True) for a, b in zip(P, P[1:])]; ring = lambda x, y, q, c=k: c.stroke(np.stack([x + q * np.cos(np.linspace(0, 6.284, 40)), y + q * np.sin(np.linspace(0, 6.284, 40))], 1), w, None, 1, True)
    letters.draw(k, 'WIRING DIAGRAM', (0, .345), .062, False, 3.0); k.fill([(-.55, .292), (.55, .292), (.55, .286), (-.55, .286)])
    ring(-.435, .06, .088); letters.draw(k, 'GEN', (-.435, .06), .042, False, 2.6); L((-.347, .06), (-.270, .06)); k.fill([(-.270, .025), (-.110, .025), (-.110, .095), (-.270, .095)]); r.fill([(-.262, .033), (-.118, .033), (-.118, .087), (-.262, .087)]); L((-.110, .06), (-.050, .06)); L((-.050, .06), (.030, .115)); [k.dot(q, .010) for q in ((-.050, .06), (.040, .06))]; L((.040, .06), (.500, .06))
    letters.draw(k, '70A', (-.190, .137), .036, False, 2.6); letters.draw(k, 'MAIN', (-.190, -.018), .030, False, 2.6)
    for i in range(4): x = .140 + .120 * i; k.dot((x, .06), .010); L((x, .06), (x, -.040)); ring(x, -.085, .045); L((x - .031, -.054), (x + .031, -.116)); L((x - .031, -.116), (x + .031, -.054)); L((x, -.130), (x, -.200)); letters.draw(k, str('1234'[i]), (x, .110), .034, False)
    L((.500, -.200), (-.435, -.200), (-.435, -.028)); L((-.200, -.200), (-.200, -.235)); [L((-.200 - q, -.235 - i * .020), (-.200 + q, -.235 - i * .020)) for i, q in enumerate((.050, .032, .014))]; letters.draw(k, 'LAMPS 1 TO 4', (.260, -.275), .044, False, 2.6); letters.draw(k, 'NORTH 4', (-.440, -.355), .036, False, 2.6); letters.draw(k, '240 V 60 HZ', (.330, -.355), .036, False, 2.6)
    for q in bordered(.60, .43, .006, .020): k.fill([(q[0], q[1]), (q[2], q[1]), (q[2], q[3]), (q[0], q[3])])
    return k, r
DIAGRAM = _diagram()
def diagram(g, k):
    at = on_door((.99, .063, .500)); m = enamel(121, printed(DIAGRAM[0], at, INK, .15), printed(DIAGRAM[1], at, RED, .1), color=(.660, .650, .560), rust=.6)(g, k); return m


def _log():
    cv, pen = mk.Canvas(-.58, .58, -.31, .31, 700), mk.Canvas(-.58, .58, -.31, .31, 700); letters.draw(cv, 'SERVICE LOG', (0, .205), .058, False, 3.0)
    for y in (.150, .075, .000, -.075, -.150, -.225): cv.fill([(-.49, y), (.49, y), (.49, y - .0040), (-.49, y - .0040)])
    cv.fill([(-.200, .150), (-.196, .150), (-.196, -.225), (-.200, -.225)])
    for i, (a, b) in enumerate((('AUG 2', 'LAMP 3 NEW'), ('SEP 9', 'ALL GOOD'), ('OCT 1', 'FUSE GETS HOT'), ('OCT 4', 'THEY COME TO'), ('', 'THE LIGHT'))): mk.text(pen, a, (-.470, .092 - i * .075), .044, 'brush', .0042, 0, False, 1, 3 + i, .8); mk.text(pen, b, (-.170, .092 - i * .075), .044, 'brush', .0042, 0, False, 1, 13 + i, .8 + .15 * i)
    return cv, pen
LOG = _log()
def paper(g, k, seed=141, color=(.640, .580, .440)):
    p = g.P[k]; m = su.Mat(len(p), color, 0, .75); a = nz(p, 5, 4, seed); m.c *= (1 + .08 * nz(p, 50, 3, seed + 1))[:, None]; m.c = mix(m.c, (.360, .235, .110), .5 * S(a, 0, 1.0)); return m
def pocket(g, k):
    """A steel pocket with a window of clear sheet, and the page in it."""
    p, n = g.P[k], g.N[k]; m = dark(151, light=1.3)(g, k); at = on_door((1.01, .160, -.520)); u, v, w = at(p.astype(float), n.astype(float)); u, v, w = u.astype(f32), v.astype(f32), w.astype(f32); q = S(.500 - np.abs(u), 0, .004) * S(.258 - np.abs(v), 0, .004) * w; s = paper(g, k); s.c = mix(s.c, INK, .85 * LOG[0].at(u, v)); s.c = mix(s.c, (.030, .040, .130), .85 * LOG[1].at(u, v)); m.c = mix(m.c, s.c * .90, q); m.m *= 1 - q; m.r = mix(m.r, .22 + .12 * S(nz(p, 8, 4, 153), 0, .8), q); m.h -= .003 * q
    rim = q * S(.014 - np.minimum(.500 - np.abs(u), .258 - np.abs(v)), 0, .010); m.c = mix(m.c, (.10, .070, .040), .5 * rim); top = S(n[:, 2], .7, .9); m.c = mix(m.c, (.012, .011, .010), .9 * top); return m
def sheets(seed, color):
    """Pages that stand out of the pocket: ruled, too small to read."""
    def f(g, k):
        m = paper(g, k, seed, color); p = g.P[k]; x, y, z = inside(p); row = np.abs(su.frac(z / .034) - .5) * 2; word = S(nz(su.V(x * 26, np.floor(z / .034) * 7.7, 0), 1, 2, seed + 3), -.25, -.1); on = S(row, .62, .75) * word * S(np.abs(x - .96), .42, .40); m.c = mix(m.c, (.05, .05, .07), .55 * on); return m
    return f
SIGN_AT = on_door((.98, -.076, .350), UP, -1)
SIGN = enamel(221, printed(draw((1.1, .7), [], 500, [(-.515, .030, .515, .315)]), SIGN_AT, RED), printed(draw((1.1, .7), [('DANGER', (0, .172), .175, 3.2)], 700), SIGN_AT, (.72, .70, .64), .15), printed(draw((1.1, .7), [('HIGH VOLTAGE', (0, -.080), .098, 2.4), ('KEEP SHUT', (0, -.235), .080, 2.8)], 700), SIGN_AT, INK))


def slotted(m, g, k):
    """The channel of the posts: long holes one over the other, front and back."""
    p, n = g.P[k], g.N[k]; on = S(np.abs(n[:, 1]), .7, .9); x = np.abs(np.abs(p[:, 0]) - .64); z = (su.frac(p[:, 2] / .230) - .5) * .230; d = np.hypot(x, np.maximum(np.abs(z) - .050, 0)); q = S(.027 - d, 0, .006) * on; rim = np.exp(-((d - .030) / .006) ** 2) * on; m.c = mix(m.c, (.006, .006, .006), .95 * q); m.h -= .010 * q; m.m *= 1 - q; m.r = mix(m.r, .9, q); m.c = mix(m.c, m.c * 1.5 + .02, .5 * rim)
def muddy(m, g, k): coat.dusty(box.FLOOR - .1, box.FLOOR + .55, .95, 171)(m, g, k)
def galvanized(seed, *then):
    """Zinc: gray spangles, white where it has stood wet, brown where it is through."""
    def f(g, k):
        p = g.P[k]; m = su.Mat(len(p), (.285, .290, .292), .85, .46); c, d, i = su.cells(p, 20, seed); m.c *= (.84 + .32 * i)[:, None]; m.r += (.10 * (i - .5)).astype(f32); v = nz(p, 5, 4, seed + 1); m.c = mix(m.c, (.44, .44, .42), .40 * S(v, .1, 1)); m.m *= 1 - .4 * S(v, .1, 1); su.grime(m, g, k, p, .8); [q(m, g, k) for q in then]; coat.knocked(seed + 3, 12, (.012, .04), (.0006, .003))(m, g, k); coat.rusting(seed + 5, .75, .9)(m, g, k); return m
    return f


LOOKS = dict(sheet_=SHEET, vent=dark(11, light=.55), louver=orange(13, chips=1.3, fade=.6), slit=su.look('dark'), frame=FRAMED, frameside=dark(23), cover=COVER, bezel=dark(25, gasket, light=.8), hood=HOOD, hoodend=dark(43, light=1.1), cheek=dark(44, light=1.1), foot=ruled(su.look('polymer', seed=46, colour=(.020, .020, .021), wear=1.1, dirt=.9), spun), cage=steel(47, .70),
             bolt=steel(48, .80), screw=steel(49, .95), number=NUMBER, danger=DANGER, door=DOOR, doorwall=lining, lining=lining, rod=steel(51, .85), latch=steel(53, .72), knuckle=dark(55, light=1.2),
             diagram=diagram, pocket=pocket, sheets=sheets(161, (.650, .600, .470)), sheets2=sheets(163, (.560, .600, .610)), sign=SIGN, nut=steel(57, .50), pipe=galvanized(61, muddy), flange=dark(63, light=1.2), lug=galvanized(65), post=dark(71, slotted, muddy, light=1.15), strap=dark(73, muddy, light=1.15), footplate=dark(75, muddy, light=1.0), cable=su.look('rubber', seed=77, dust=1.0, then=[muddy]))
