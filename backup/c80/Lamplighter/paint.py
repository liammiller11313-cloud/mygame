"""paint.py: what every part of the Lamplighter is made of, and what a hundred winters of lighting a town's lamps have done to it. Colors linear, heights in studs."""
import math, numpy as np, surface as su, marks as mk, gun
from surface import S, V, nz, mix, f32
from gun import Y, Z, Q, AXIS, W, K, CY, ZB, ZT, FOOT, half
L = su.look; A = lambda *q: np.asarray(q, f32); UP, DOWN, BACK, FRONT, RIGHT, LEFT = gun.UP, gun.DOWN, gun.BACK, gun.FRONT, gun.RIGHT, gun.LEFT
def kind(f, name, colour=None): f.kind, f.colour = name, colour; return f
def over(f0, *then):
    def f(g, k): m = f0(g, k); [q(m, g, k) for q in then]; return m
    return kind(f, getattr(f0, 'kind', None), getattr(f0, 'colour', None))
CREAM = (.640, .540, .350)
mk.STAMP['&'] = '80191B3C5B5914123050' + '84'                                 # a sign the kit's letters do not have

# ── the light in the lantern: painted on what it falls on, so that it is warm in there by day as well ─────────────────
FIRE = A(0, CY, FOOT[2] + .150)
def inside(p, more=.004): return (np.abs(p[:, 0]) < half(p[:, 2]) + more) & (np.abs(p[:, 1] - CY) < half(p[:, 2]) + more) & (p[:, 2] > ZB - .002) & (p[:, 2] < ZT + .08)
def warm(much=1.0, soft=.25):
    def f(m, g, k):
        p, n = g.P[k], g.N[k]; d = FIRE - p; r = np.linalg.norm(d, axis=1); c = (n * d).sum(1) / np.maximum(r, 1e-6); w = np.clip((c + soft) / (1 + soft), 0, 1) / (1 + (r / .17) ** 2) * inside(p) * much; w = w * (1 + .10 * nz(p, 9, 3, 901))
        m.c = m.c * (1 + 2.2 * w[:, None]) + w[:, None] * A(.72, .330, .062); m.m *= 1 - .8 * np.clip(w * 1.5, 0, 1); m.r = mix(m.r, .6, np.clip(w * 1.6, 0, 1)); m.c = np.clip(m.c, 0, .97)
    return f
def sooty(much=1.0):
    """What a flame leaves above it."""
    def f(m, g, k):
        p = g.P[k]; e = np.hypot(p[:, 0], p[:, 1] - CY); w = S(p[:, 2], ZT - .10, ZT + .03) * (1 - .75 * S(e, .05, .24)) * inside(p) * (1 + .5 * nz(p, 13, 4, 903)); su.soot(m, p, w * much)
    return f

# ── laid over things ─────────────────────────────────────────────────────────
def edgy(lo, hi, to, rough=.30, much=1.0, seed=61):
    def f(m, g, k): p = g.P[k]; v = nz(p, 17, 4, seed); e = S(g.edge[k] * (1 + .55 * v), lo, hi) * S(g.ao2[k], .38, .72) * (.50 + .50 * S(nz(p, 5, 3, seed + 1), -.5, .4)) * much; m.c = mix(m.c, to, e); m.r = mix(m.r, rough, .8 * e)
    return f
def sockets(m, g, k):
    """The slot in every head gun.py has set."""
    p, n = g.P[k], g.N[k]
    for i, (c, l, r) in enumerate(gun.HEADS):
        l = A(*l); l = l / np.linalg.norm(l); d = p - A(*c); h = d @ l; on = (n @ l > .5) & (np.abs(h) < .02); q = d - h[:, None] * l; on = on & (np.linalg.norm(q, axis=1) < r * 1.1)
        if not on.any(): continue
        a = A(0, 1, 0) if abs(l[1]) < .9 else A(1, 0, 0); u = a - l * (a @ l); u /= np.linalg.norm(u); v = np.cross(l, u); t = i * 1.9; y = q @ v * math.cos(t) - q @ u * math.sin(t); e = np.linalg.norm(q, axis=1); w = np.where(on, (1 - S(np.abs(y), max(r * .13, .0016), max(r * .26, .0032))) * (e < r * .88), 0).astype(f32); m.h -= .004 * w; m.c = mix(m.c, (.010, .008, .006), .93 * w); m.r = mix(m.r, .8, w); m.m = m.m * (1 - .7 * w)
def words(t, at, look, size, up=UP, filled=None, deep=.0022, worn=.35, long=.6, hand='stamp', w=.105, space=1.0): c = mk.Canvas(-long, long, -.12, .12); mk.text(c, t, (0, 0), size, hand, middle=True, w=size * w, unsteady=.3, space=space); return mk.cut(c, mk.flat(at, look, up), deep, .12, filled, worn)
def along_pole(t, y, size, right=True, w=.10):
    """Letters struck along the pole."""
    c = mk.Canvas(-.12, .12, -.5, .5); mk.text(c, t, (0, 0), size, turn=90 if right else -90, middle=True, w=size * w, unsteady=.4); return mk.cut(c, mk.rolled((0, y, AXIS), FRONT, gun.POLE, zero=RIGHT if right else LEFT), .0020, .12)
def drips(m, g, k): p, n = g.P[k], g.N[k]; w = S(nz(V(p[:, 0] * 34, p[:, 1] * 34, p[:, 2] * 3.0), 1, 3, 71), .25, .9) * S(1 - np.abs(n[:, 2]), .5, .9); m.c = mix(m.c, m.c * .55 + A(.010, .008, .005), .5 * w)

# ── wood ─────────────────────────────────────────────────────────────────────
TONES = [(0.0, (.030, .0112, .0055)), (.26, (.088, .0330, .0140)), (.52, (.165, .0660, .0270)), (.78, (.262, .1140, .0470)), (1.05, (.360, .1800, .0800))]
def grown(p):
    """Along the butt, and bending down into the grip."""
    y, z = p[:, 1], p[:, 2]; d = np.clip((.16 - z) / .40, 0, 1) * np.exp(-((y + .02) / .24) ** 2); return (y + .9 * d * (z - .16)).astype(f32), p[:, 0].astype(f32), (z - .10 * y + .9 * d * y).astype(f32)
def wood(seed, along, dents=46, story=(), light=1.0, hold=.55):
    def f(g, k):
        m, a, x, h = su._wood(g, k, seed, along, TONES, 1.0, 1.0, dents, list(story) or None, 1.0, (.420, .240, .115), 1.0, 1.0, hold); p, n = g.P[k], g.N[k]; m.c *= light
        fl = nz(V(a * 8.5 + 1.8 * nz(p, 3, 2, seed + 61), x * 2.2, h * 2.2), 1, 3, seed + 62); m.c *= np.exp(np.clip(fl, -.8, .8)[:, None] * A(.26, .34, .40))                                   # bands across the grain that come and go in the light
        worn = S(nz(p, 5, 4, seed + 63) + .5 * g.halo[k], .25, 1.05); m.c = mix(m.c, m.c * A(1.30, 1.34, 1.42) + .008, .55 * worn); m.r = mix(m.r + .05, .60, .5 * worn); su.grime(m, g, k, p, .7, (.024, .013, .007)); return m
    return kind(f, 'walnut', (.140, .056, .023))
marks_ = mk.Canvas(-.36, .36, -.12, .12); mk.tally(marks_, (-.262, -.062), 14, .124, 'brush', seed=4, w=.0066); on_right = mk.flat((.088, Y(-.815), Z(.112)), RIGHT, up=(0, .055, 1), depth=.05)
story_ = mk.Canvas(-.30, .30, -.16, .16)                          # on the left, where the player sees it: the lamp and the first star, burned in with a hot wire
def _story():
    c = story_; mk.drawing(c, 'house', (-.170, -.018), .170, w=.0062, seed=2); mk.drawing(c, 'candle', (.0, -.004), .200, w=.0062, seed=3); mk.drawing(c, 'star', (.120, .062), .070, w=.0050, seed=5); mk.drawing(c, 'star', (.205, .010), .046, w=.0050, seed=6); mk.drawing(c, 'moon1', (.190, .088), .070, w=.0050, seed=7); c.stroke([(-.265, -.106), (-.06, -.103), (.10, -.105), (.250, -.102)], .0050, None, 1, True)
_story(); on_leftbutt = mk.flat((-.088, Y(-.80), Z(.105)), LEFT, up=(0, -.055, 1), depth=.05)
def burned(m, g, k):
    b = mk.on(story_, on_leftbutt)(g, k); gl = su.soft(g, b, 8 * g.res / 2048, k); v = .85 + .3 * nz(g.P[k], 40, 3, 71); m.c = mix(m.c, m.c * A(.36, .27, .22), .80 * S(gl, .03, .45)); m.c = mix(m.c, (.0085, .0060, .0048), .93 * S(b * v, .22, .55)); m.r = mix(m.r, .82, S(b, .2, .5)); m.h -= (.0030 * S(b * v, .15, .60)).astype(f32)
def tallied(m, g, k):
    """Scratched in with a nail and rubbed with white lead: one for every street that burned again."""
    q = mk.on(marks_, on_right)(g, k); m.h -= .0022 * q; su.paint_on(m, g, k, q, CREAM, .25, 311, .0, .7)
stock = over(wood(11, grown, 54), tallied, burned); forearm = wood(23, FRONT, 40, light=.95)

# ── brass and copper ─────────────────────────────────────────────────────────
def yellow(seed, base=(.560, .345, .108), dull=(.150, .086, .030), polish=.5, wear=1.0, dirt=.8, scratches=30, bright=(.86, .62, .27), green=.35, metal=1.0, then=(), rough=.30, spots=1.0):
    """Old brass: gold where hands and cloths go, brown in clouds where nobody rubs, black in its corners, a breath of green in the deepest."""
    then = [then] if callable(then) else list(then)
    def f(g, k):
        p, n = g.P[k], g.N[k]; m = su.Mat(len(p), base, metal, rough); hd = su.hand(g, k); cl = nz(p, 6.5, 4, seed) + .45 * nz(p, 21, 3, seed + 1); t = S(cl + 1.1 * (1 - g.ao[k]) - 1.2 * hd + .25 - polish, -.45, .75); m.c = mix(m.c, dull, .88 * t); m.r = (m.r + .20 * t + .03 * nz(p, 40, 2, seed + 2)).astype(f32)
        br = S(nz(p, (13, 9, 13), 4, seed + 3), .15, .9); m.c = mix(m.c, m.c * A(.62, .50, .42), .55 * br); sp = S(nz(p, 38, 3, seed + 4) + .3 * cl, .62, .95) * spots; m.c = mix(m.c, A(*dull) * .55, .75 * sp); m.r = mix(m.r, .62, .6 * sp); m.h -= (.0004 * sp).astype(f32)
        su.line_wear(m, g, k, seed + 7, scratches, A(*bright) * .85, .45, (.02, .12)); edgy(.16, .50, bright, .24, .95 * wear, seed + 8)(m, g, k); gr = S((.62 - g.ao2[k]) * 1.8 + .30 * nz(p, 17, 3, seed + 9), .25, .8) * green; m.c = mix(m.c, (.070, .125, .080), .6 * gr); m.m *= 1 - .7 * gr; m.r = mix(m.r, .85, gr); su.grime(m, g, k, p, dirt, (.026, .017, .008)); [q(m, g, k) for q in then]; return m
    return kind(f, 'brass', tuple(base))
OLD = dict(base=(.400, .235, .072), dull=(.082, .048, .019), polish=.30)
TOPZ = Z(.358)
block = yellow(101, **OLD, scratches=60, spots=.55, then=[drips, words('OPEN', (0, Y(.245), TOPZ), UP, .046, up=FRONT), words('NO. 112', (-W, Y(.392), Z(.1205)), LEFT, .0290, w=.115), words('LOT 4-118', (W, Y(.392), Z(.1205)), RIGHT, .0290, w=.115)])
def arrow_(m, g, k): c = arrow_.c; mk.cut(c, mk.flat((0, Y(.180), TOPZ), UP, FRONT), .0022, .12)(m, g, k)
arrow_.c = mk.Canvas(-.09, .09, -.03, .03); _t = np.radians(np.linspace(140, 40, 16)); arrow_.c.stroke(np.c_[.075 * np.cos(_t), -.055 + .075 * np.sin(_t)], .0040, None, 1, True); arrow_.c.fill([(-.072, -.018), (-.046, .012), (-.040, -.014)])
block = over(block, arrow_)
P0 = (Y(.075), Z(.232)); plate_ = mk.Canvas(-.26, .26, -.13, .13); mk.text(plate_, 'NORTH 4', (.012, .032), .056, middle=True, w=.0056, unsteady=.3, space=.9); mk.text(plate_, 'GAS & LAMP CO.', (.006, -.034), .0285, middle=True, w=.0031, unsteady=.3, space=.8)
rim_ = mk.Canvas(-.26, .26, -.13, .13); mk.bordered(rim_, np.array(gun.PLATE) - np.array(P0), .0110, .0030)
on_plate = mk.flat((W + .010, *P0), RIGHT, depth=.012)
def plated(m, g, k): su.engrave(m, g, k, mk.on(rim_, on_plate)(g, k), .0016, .05); q = mk.on(plate_, on_plate)(g, k); su.engrave(m, g, k, q, .0016, .10); su.fill(m, g, k, q, CREAM, .22)
plate = yellow(111, (.300, .170, .052), (.060, .036, .016), .25, .9, .8, 34, then=plated)
L0 = (Y(.080), Z(.222)); lid_ = mk.Canvas(-.26, .26, -.13, .13); mk.text(lid_, 'KEEP THEM', (-.006, .030), .0400, middle=True, w=.0044, unsteady=.5, space=.85); mk.text(lid_, 'LIT', (0, -.036), .0460, middle=True, w=.0048, unsteady=.5); [lid_.stroke([(s * .075, -.036), (s * .150, -.036)], .0030) for s in (1, -1)]; [lid_.dot((s * .164, -.036), .0062, 1, True) for s in (1, -1)]
rimL = mk.Canvas(-.26, .26, -.13, .13); mk.bordered(rimL, (np.array(gun.LID) - np.array(L0)) * [-1, 1], .0110, .0030); on_lid = mk.flat((-W - .0085, *L0), LEFT, depth=.012)
lid = yellow(121, (.480, .290, .092), (.110, .064, .024), .45, 1.0, .8, 40, then=[mk.cut(lid_, on_lid, .0028, .14), mk.cut(rimL, on_lid, .0018, .08)])
gaugecase = yellow(131, (.500, .300, .095), polish=.4); rim = yellow(133, polish=.75, dirt=.6)
def knurls(m, g, k): p = g.P[k]; a = np.arctan2(p[:, 2] - gun.GAUGE[1], p[:, 1] - gun.GAUGE[0]); on = np.abs(g.N[k][:, 0]) < .5; w = (1 - S(np.abs(su.frac(a / (2 * np.pi) * 36) - .5) * 2, .20, .60)) * on; m.h -= .0030 * w; m.c *= (1 - .65 * w)[:, None]; r = np.hypot(p[:, 2] - gun.GAUGE[1], p[:, 1] - gun.GAUGE[0]); q = (1 - S(np.abs(p[:, 2] - gun.GAUGE[1]), .0045, .0075)) * (r < .040) * ~on; m.h -= .004 * q; m.c *= (1 - .85 * q)[:, None]; e = np.exp(-((r - .052) / .0024) ** 2) * ~on; m.c *= (1 - .5 * e)[:, None]
knurled = yellow(135, polish=.6, then=knurls)
def dial(g, k):
    """White enamel gone yellow, a scale, a red end, the wall round it in shadow. The hand is a piece of its own over it."""
    p, n = g.P[k], g.N[k]; u, v = p[:, 1] - gun.GAUGE[0], p[:, 2] - gun.GAUGE[1]; face = n[:, 0] > .6; m = su.Mat(len(p), (.780, .710, .520), 0., .34); m.c *= (1 + .06 * nz(p, 26, 3, 141))[:, None]; q = dial.c.at(u, v); m.c = mix(m.c, (.012, .010, .010), .95 * S(q, .2, .6)); q = dial.r.at(u, v); m.c = mix(m.c, (.560, .035, .012), .92 * S(q, .2, .6)); r = np.hypot(u, v)
    st = S(nz(p, 15, 4, 142) + 1.3 * S(r, .035, .072), .75, 1.7); m.c = mix(m.c, (.300, .180, .070), .6 * st); m.c *= (1 - .35 * S(r, .060, .071))[:, None]; m.c = np.where(face[:, None], m.c, A(.20, .125, .045)); return m
dial.c, dial.r = mk.Canvas(-.08, .08, -.08, .08, 3000), mk.Canvas(-.08, .08, -.08, .08, 3000)
for i in range(13): a = math.radians(225 - 22.5 * i); e = A(math.cos(a), math.sin(a)); dial.c.stroke([e * (.0500 if i % 2 == 0 else .0535), e * .0610], (.0030 if i % 2 == 0 else .0020), None, 1, True)
_t = np.radians(np.linspace(225, -45, 90)); dial.c.stroke(np.c_[.0620 * np.cos(_t), .0620 * np.sin(_t)], .0020, None, 1, True); _t = np.radians(np.linspace(0, -45, 24)); dial.r.stroke(np.c_[.0565 * np.cos(_t), .0565 * np.sin(_t)], .0052, None, 1, True)
for t, a in (('0', 225), ('20', 135), ('40', 45), ('60', -45)): mk.text(dial.c, t, (.0375 * math.cos(math.radians(a)), .0375 * math.sin(math.radians(a))), .0185, middle=True, w=.0025, unsteady=.2, space=.7)
kind(dial, 'sheet', (.70, .62, .44))
def plain(c, r=.5, m=0.0, seed=1, name='sheet'):
    def f(g, k): p = g.P[k]; q = su.Mat(len(p), c, m, r); q.c *= (1 + .10 * nz(p, 40, 3, seed))[:, None]; su.grime(q, g, k, p, .5); return q
    return kind(f, name, c)
pole = yellow(151, polish=.62, scratches=50, then=[along_pole('NORTH 4', Y(1.32), .040), along_pole('LAMP DEPT.', Y(1.335), .036, False)]); collar = yellow(153, (.500, .300, .092), polish=.45); nut = yellow(155, **OLD); neck = yellow(157, **OLD); guard = yellow(159, polish=.6, then=words('112', (0, Y(.050), Z(-.1330)), DOWN, .032, up=FRONT)); butt = yellow(161, (.480, .285, .088), polish=.45, scratches=70, then=words('N4', (0, Y(-1.236), Z(.02)), BACK, .060))
tag_ = yellow(163, (.520, .325, .105), polish=.45, then=[words('LAMP', (.0045, gun.TAG[0], gun.TAG[1] - .036), RIGHT, .0285, w=.125, space=.85), words('112', (.0045, gun.TAG[0], gun.TAG[1] - .088), RIGHT, .0400, w=.11), words('NORTH', (-.0045, gun.TAG[0], gun.TAG[1] - .036), LEFT, .0250, w=.125, space=.8), words('4', (-.0045, gun.TAG[0], gun.TAG[1] - .086), LEFT, .0440, w=.11)])
link = yellow(165, polish=.4); stem = yellow(167, polish=.4); hub = yellow(169, polish=.7); brass = yellow(171, polish=.60, dirt=.7); ring = yellow(173, polish=.7)
# the bottle
R_ = .1485; full = mk.Canvas(-.20, .20, -.07, .07)
def _full():
    """FULL, as a typewriter would say it, with a brush."""
    h, w = .080, .0062; x = -.137; st = lambda *P, k=1.0: full.stroke([(x + a * h, (b - .5) * h) for a, b in P], w * k, None, 1, True)
    for ch in 'FULL':
        if ch == 'F': st((.10, 0), (.10, 1)); st((0, 0), (.24, 0), k=.8); st((0, 1), (.62, 1), k=.9); st((.62, 1), (.62, .78), k=.8); st((.10, .52), (.44, .52), k=.9); st((.44, .62), (.44, .42), k=.7); x += .84 * h
        elif ch == 'U': t = np.linspace(np.pi, 2 * np.pi, 12); st((.12, 1), (.12, .30), *[(.36 + .24 * math.cos(a), .28 + .28 * math.sin(a)) for a in t], (.60, .30), (.60, 1)); st((0, 1), (.26, 1), k=.8); st((.46, 1), (.74, 1), k=.8); x += .96 * h
        else: st((.12, 1), (.12, 0)); st((0, 1), (.28, 1), k=.8); st((0, 0), (.62, 0), k=.9); st((.62, 0), (.62, .24), k=.8); x += .84 * h
_full(); MID = gun.BOTTLE + gun.LEAN * .395; on_full = mk.rolled(MID, -gun.LEAN, R_, zero=(1, .35, 0)); on_back = mk.rolled(MID, -gun.LEAN, R_, zero=(-1, -.35, 0)); gas = mk.Canvas(-.20, .20, -.09, .09); mk.text(gas, 'LAMP GAS', (0, .030), .040, middle=True, w=.0044); mk.text(gas, 'NORTH 4', (0, -.032), .034, middle=True, w=.0038)
def bottled(m, g, k):
    p = g.P[k]; d = (p - A(*gun.BOTTLE)) @ A(*gun.LEAN); w = S(nz(V(p[:, 0] * 9, p[:, 1] * 9, p[:, 2] * 2.6), 1, 4, 181), .0, .75); m.c = mix(m.c, m.c * A(.42, .32, .30), .60 * w); hot = np.exp(-((d - .10) / .05) ** 2); m.c = mix(m.c, (.170, .060, .050), .5 * hot); rng = np.random.default_rng(5); dd, rr = su.dents(p, g.N[k], su.knock(rng, p, g.N[k], 7, (.022, .045), (1.2, 2.2), (.0016, .0034))); m.h -= dd; m.c *= (1 - .10 * S(dd, .0005, .003))[:, None]
    mk.cut(gas, on_back, .0022, .12)(m, g, k); q = mk.on(full, on_full)(g, k); su.paint_on(m, g, k, q, (.74, .65, .46), .22, 183, .0005, .55)
bottle = yellow(181, (.560, .185, .078), (.120, .036, .017), .52, .9, .8, 46, (.90, .47, .28), .5, then=bottled, rough=.27, spots=.45); hoop = yellow(185, polish=.55); pipe = yellow(187, (.560, .190, .085), (.10, .035, .018), .4, bright=(.86, .45, .27), then=warm(1.2)); 

# ── iron and steel ───────────────────────────────────────────────────────────
def forged(seed=201, rusty=1.0, paint=(.0165, .0165, .0175)):
    """Hammered iron under stove black: the hammer's flats, gray where it is rubbed, rust where rain stands and where the ring has worked."""
    def f(g, k):
        p, n = g.P[k], g.N[k]; m = su.Mat(len(p), paint, .55, .50); f1, _, id_ = su.cells(p, (26, 26, 26), seed); m.h += (.0030 * S(f1, 0, .7) * (.5 + .5 * id_)).astype(f32); m.c *= (1 + .30 * nz(p, 9, 3, seed + 1) + .16 * (id_ - .5))[:, None]; m.r += (.06 * nz(p, 14, 3, seed + 2)).astype(f32)
        w = S(nz(p, 8, 4, seed + 3) + .9 * g.halo[k], .30, 1.2); m.c = mix(m.c, (.105, .100, .095), .45 * w); m.r = mix(m.r, .38, .5 * w); top_ = S(n[:, 2], .2, .9); ru = S(nz(p, 12, 4, seed + 4, gain=.6) + .45 * top_ + .8 * np.clip(.6 - g.ao2[k], 0, 1), .62, 1.10) * rusty; m.c = mix(m.c, mix(A(.095, .030, .010), A(.330, .098, .022), S(nz(p, 40, 3, seed + 5), -.4, .6)), .88 * ru); m.m *= 1 - .8 * ru; m.r = mix(m.r, .85, ru); m.h += (.0010 * ru).astype(f32)
        near = np.exp(-(np.linalg.norm(p - A(*gun.PIVOT), axis=1) / .045) ** 2); m.c = mix(m.c, (.33, .31, .28), .8 * near); m.m = mix(m.m, 1, near); m.r = mix(m.r, .28, near); su.line_wear(m, g, k, seed + 7, 26, (.20, .19, .18), .45, (.02, .10)); edgy(.25, .60, (.22, .21, .20), .34, .8, seed + 8)(m, g, k); su.grime(m, g, k, p, .6); return m
    return kind(f, 'phosphate', (.040, .040, .042))
iron = forged(); strap = forged(211, .8); wheel = forged(221, .35, (.026, .024, .023)); knob_ = forged(231, .5)
steel = lambda seed, **kw: L('bright', seed=seed, **{**dict(stain=.8, scratches=46), **kw}); screw = over(L('bright', seed=241, light=.62, stain=.9, scratches=0, dirt=.6), sockets); bolt = L('bright', seed=243, light=.55, stain=1.0, scratches=0)

# ── the lantern's paint ──────────────────────────────────────────────────────
GREEN = (.0215, .0720, .0490)
def corners(p):
    """How near a place is to an edge of the lantern's own that hands, ladders and hail find: 1 on it, 0 a finger beside it."""
    x, y, z = np.abs(p[:, 0]), np.abs(p[:, 1] - CY), p[:, 2]; near = lambda d, w: np.exp(-(d / w) ** 2); h = half(z) + gun.OUTER; big = np.maximum(x, y)
    post = near(np.maximum(h - x, h - y), .0085) * (z > ZB - .01) * (z < ZT - .01); e = .285 * K
    lips = np.maximum.reduce([near(z - ZT + .006, .006) * (big > e - .02), near(z - ZT - .031, .0075) * (big > e - .02), near(z - ZT - .200, .005) * (big > .12), near(z - ZT - .220, .006) * (big > .12), near(z - ZB + .014, .009) * (big > gun.WB + .015)])
    ends = near(np.maximum(big - np.minimum(x, y), 0), .014) * np.maximum.reduce([near(z - ZT - .012, .025) * (big > e - .03), near(z - ZT - .21, .02) * (big > .11), near(z - ZB + .014, .02) * (big > gun.WB + .01)])
    return np.maximum.reduce([post, lips, ends]).astype(f32)
def rivets(m, g, k):
    """The heads that hold the sheet: a row round the eave, one where each bar meets its post."""
    p, n = g.P[k], g.N[k]; x, y, z = p[:, 0], p[:, 1] - CY, p[:, 2]; side = np.abs(n[:, 0]) > np.abs(n[:, 1]); u = np.where(side, y, x); big = np.maximum(np.abs(x), np.abs(y)); d = np.full(len(p), 1., f32)
    row = np.hypot((su.frac(u / .0880 + .5) - .5) * .0880, big - (.285 * K - .036)); d = np.where((z > ZT + .037) & (z < ZT + .09) & (np.abs(u) < .24), row, d)
    h = half(z) + gun.OUTER; on = (np.abs(big - h) < .006) & (z > ZB) & (z < ZT) & (np.maximum(np.abs(n[:, 0]), np.abs(n[:, 1])) > .8)
    for t in (ZB + .019, ZB + .70 * (ZT - ZB), ZT - .018): d = np.where(on, np.minimum(d, np.hypot(np.abs(u) - h + .030, z - t)), d)
    r = .0088; m.h += (.0042 * np.sqrt(np.clip(1 - (d / r) ** 2, 0, 1))).astype(f32); ring_ = np.exp(-((d - r * 1.12) / .0026) ** 2); m.c *= (1 - .55 * ring_)[:, None]; rust_ = S(1 - d / .022, 0, 1) * (d > r) * S(nz(p, 9, 3, 391), -.1, .5); m.c = mix(m.c, (.075, .035, .013), .45 * rust_); top_ = (1 - S(d, .003, .0066)) * S(nz(p, 14, 2, 392), -.35, .15); m.c = mix(m.c, (.420, .255, .085), .85 * top_); m.m = np.maximum(m.m, .9 * top_); m.r = mix(m.r, .36, top_)
def painted(seed, colour=GREEN, chips=1.0, then=()):
    """Street green over brown primer over brass, forty coats of it: thick, sun-bleached above, chipped at every edge down to the metal."""
    def f(g, k):
        p, n = g.P[k], g.N[k]; m = su.Mat(len(p), colour, 0.0, .44); lump, cl = nz(p, 24, 3, seed + 1), nz(p, 5, 4, seed); m.c *= (1 + .16 * cl + .06 * lump)[:, None]; m.h += (.00045 * lump + .0004).astype(f32); br = nz(V(p[:, 0] * 60, p[:, 1] * 60, p[:, 2] * 8), 1, 2, seed + 9); m.c *= (1 + .06 * br)[:, None]; m.h += (.00015 * br).astype(f32)
        sun = S(n[:, 2] + .35 * nz(p, 7, 4, seed + 8), .15, 1.0); m.c = mix(m.c, A(*colour) * A(1.75, 1.42, 1.45) + .010, .50 * sun); m.r = mix(m.r, .60, .5 * sun)
        q = nz(p, 30, 4, seed + 2, gain=.62) * .62 + nz(p, 8, 3, seed + 3) * .34 + 2.1 * g.edge[k] * S(g.ao2[k], .35, .8) + 1.0 * g.halo[k] + (1.05 + .35 * nz(p, 11, 3, seed + 6)) * corners(p) + .16 * S(nz(p, 4.5, 3, seed + 10), .1, .7) - 1.34 + .22 * (chips - 1); a, b = S(q, -.05, .0), S(q, .035, .085); m.c = mix(m.c, (.135, .052, .026), a); m.r = mix(m.r, .74, a); met = mix(A(.420, .255, .085), A(.175, .105, .042), S(nz(p, 26, 3, seed + 4), -.3, .7)); m.c = mix(m.c, met, b); m.m = np.maximum(m.m, .95 * b); m.r = mix(m.r, .36, b); m.h -= (.0011 * a + .0005 * b).astype(f32)
        su.line_wear(m, g, k, seed + 7, 26, A(*colour) * 2.6 + .03, .5); st = S(nz(V(p[:, 0] * 30, p[:, 1] * 30, p[:, 2] * 3.4), 1, 3, seed + 5), .15, .9) * S(1 - np.abs(n[:, 2]), .3, .8); m.c = mix(m.c, (.070, .040, .018), .32 * st); su.grime(m, g, k, p, .75, (.022, .018, .011)); [t(m, g, k) for t in ([then] if callable(then) else then)]; return m
    return kind(f, 'sheet', colour)
frame = painted(301, then=[rivets, sooty(.7), warm(1.1)]); roof = painted(311, chips=1.35, then=rivets); ceiling = painted(321, chips=.6, then=[sooty(1.2), warm(1.0)]); floorlow = painted(331); floor = painted(341, chips=1.0, then=[warm(1.5)])
def vent(g, k):
    """The black collar between the two roofs: slots all round it for the smoke, soot out of every one."""
    p, n = g.P[k], g.N[k]; m = su.Mat(len(p), (.030, .029, .028), .4, .62); m.c *= (1 + .25 * nz(p, 18, 4, 351))[:, None]; side = np.abs(n[:, 0]) > np.abs(n[:, 1]); u = np.where(side, p[:, 1] - CY, p[:, 0]); z = p[:, 2] - ZT; w = (1 - S(np.abs(su.frac(u / .0320 + .5) - .5) * 2, .42, .56)) * (1 - S(np.abs(z - .183), .010, .0125)) * (np.abs(u) < .080); m.h -= (.006 * w).astype(f32); m.c = mix(m.c, (.003, .003, .003), .95 * w); m.r = mix(m.r, .9, w); su.grime(m, g, k, p, .5); return m
kind(vent, 'phosphate', (.03, .03, .03))
def heated(m, g, k):
    """Straw, violet and blue where the fire has licked, black inside."""
    p = g.P[k]; d = (p - A(*gun.pane(1)(0, gun.up_(gun.MOUTHZ), 0))) @ A(0, 1, -gun.SLOPE); n = nz(p, 11, 3, 361); q = d + .010 * n; band = lambda c, w: np.exp(-((q - c) / w) ** 2); on = S(p[:, 1], CY, CY + .1); m.c = mix(m.c, (.360, .150, .045), .60 * band(.032, .012) * on); m.c = mix(m.c, (.150, .062, .075), .45 * band(.050, .010) * on); m.c = mix(m.c, (.080, .090, .150), .38 * band(.064, .008) * on); s = S(q, .066, .080) * on; m.c = mix(m.c, (.045, .032, .024), .45 * s); m.r = mix(m.r, .5, s)
mouth = yellow(361, (.540, .320, .100), (.120, .064, .024), .55, then=[heated, warm(.7)])
def mouthin(g, k): p = g.P[k]; m = su.Mat(len(p), (.055, .036, .024), .6, .6); m.c *= (1 + .3 * nz(p, 20, 3, 371))[:, None]; su.soot(m, p, .6 * S(nz(p, 12, 3, 372), -.4, .6)); d = p[:, 1] - CY; w = np.exp(-((np.abs(d) - .20) / .05) ** 2) * .6; m.c = m.c + w[:, None] * A(.62, .230, .050); return m
kind(mouthin, 'phosphate', (.16, .07, .03))
def holes(m, g, k): p = g.P[k]; a = np.arctan2(p[:, 1] - CY, p[:, 0]); z = p[:, 2] - ZB; e = np.hypot((su.frac(a / (2 * np.pi) * 14) - .5) * 2 * np.pi / 14 * .056, z - .060); w = (1 - S(e, .0058, .0078)) * (np.hypot(p[:, 0], p[:, 1] - CY) > .050); m.c = mix(m.c, (.95, .42, .10), .9 * w); m.m *= 1 - w; m.h -= (.003 * w).astype(f32)
burner = yellow(381, polish=.55, then=[warm(1.3), holes])
def tip(g, k): p = g.P[k]; m = su.Mat(len(p), (.62, .54, .40), 0., .6); s = S(p[:, 2], FOOT[2] - .022, FOOT[2]); m.c = mix(m.c, (.05, .04, .035), .7 * s * S(nz(p, 40, 3, 391) + .3, -.2, .5)); m.c = mix(m.c, (.95, .55, .20), .55); return m
kind(tip, 'sheet', (.7, .5, .28))
def four(g, k):
    """White enameled tin, a chip out of it here and there."""
    p, n = g.P[k], g.N[k]; m = su.Mat(len(p), (.800, .735, .560), 0., .30); m.c *= (1 + .05 * nz(p, 30, 3, 401))[:, None]; q = nz(p, 42, 3, 402) + 1.6 * g.edge[k]; m.c = mix(m.c, (.050, .032, .022), S(q, 2.25, 2.4)); m.c = mix(m.c, (.34, .20, .09), .4 * S(nz(p, 15, 4, 403), .2, .9)); return m
kind(four, 'sheet', (.76, .69, .50))

# ── glass and fire ───────────────────────────────────────────────────────────
def glass(g, k):
    """Old window glass: amber with smoke, clean in the middle where a thumb has wiped it, dust in its corners, soot fans over the flame, the light caught in what clings to it. The game makes the piece see-through."""
    p, n = g.P[k], g.N[k]; x = np.abs(n[:, 0]) > np.abs(n[:, 1]); u = np.where(x, p[:, 1] - CY, p[:, 0]); z = p[:, 2]; h = half(z) - .006; edge = np.minimum(np.minimum(h - np.abs(u), z - ZB - .040), np.minimum(np.abs(z - (ZB + .70 * (ZT - ZB))) + .004, ZT - .036 - z)); q = V(u, z, np.where(x, np.sign(p[:, 0]), 3 * np.sign(p[:, 1] - CY)))
    m = su.Mat(len(p), (.270, .172, .040), 0., .16); cl = nz(q, 7, 4, 411); m.c *= (1 + .22 * cl)[:, None]; lamp = np.exp(-(np.hypot(u, (z - FIRE[2]) * .72) / .15) ** 2); m.c = mix(m.c, (.560, .330, .070), .70 * lamp); streak = S(nz(V(u * 34, z * 2.4, q[:, 2]), 1, 3, 412), .05, .8); m.c = mix(m.c, (.300, .205, .080), .45 * streak * (1 - lamp))
    d = np.clip(1 - S(edge + .012 * nz(q, 14, 4, 413), .0, .055), 0, 1); m.c = mix(m.c, (.160, .098, .045), .80 * d); m.r = mix(m.r, .60, .8 * d); so = S(z + .06 * nz(V(u * 11, z * 4, q[:, 2]), 1, 4, 414) - .35 * np.abs(u), ZT - .17, ZT - .02); m.c = mix(m.c, (.022, .016, .011), .85 * so); m.r = mix(m.r, .7, so)
    wipe = np.sin(np.hypot(u + .16, z - ZB - .10) * 260 + 2 * cl) * S(cl, .0, .5); m.c *= (1 + .10 * wipe)[:, None]; m.h += (.0009 * nz(q, 5, 2, 415)).astype(f32); return m
kind(glass, 'sheet', (.55, .36, .15))
def fire(g, k, heart=False):
    """The drop: blue where it leaves the burner, gold in its belly, orange above, red at the tip; three brighter tongues wind up it."""
    p = g.P[k]; t = (p[:, 2] - FOOT[2]) / gun.TALL; a = np.arctan2(p[:, 1] - CY, p[:, 0]); w = .5 + .5 * np.cos(3 * (a - 1.9 * t)); m = su.Mat(len(p), (1, .4, .1), 0., .9)
    if heart: t = (t - .05) / .60; m.c = su.ramp(t, [(0, (1.0, .56, .20)), (.12, (1.0, .80, .46)), (.45, (1.0, .92, .68)), (.75, (1.0, .78, .38)), (1, (1.0, .52, .12))]); return m
    lick = nz(V(np.cos(a - 1.9 * t) * 1.6, np.sin(a - 1.9 * t) * 1.6, t * 2.6), 1, 3, 421); t2 = t + .07 * lick + .10 * (w - .5) * S(t, .1, .4); m.c = su.ramp(t2, [(-.05, (.110, .180, .900)), (.03, (.380, .260, .620)), (.09, (1.0, .450, .060)), (.22, (1.0, .680, .130)), (.38, (1.0, .700, .140)), (.54, (1.0, .500, .050)), (.74, (1.0, .270, .014)), (1.05, (.850, .080, .008))]); return m
kind(fire, 'sheet', (1.0, .42, .06)); heart = kind(lambda g, k: fire(g, k, True), 'sheet', (1.0, .85, .50))

cord = over(L('cord', seed=501, colour=(.520, .430, .285), second=(.420, .335, .205), strand=.0150, dirt=.95), lambda m, g, k: m.c.__imul__((1 + .12 * nz(g.P[k], 5, 3, 502))[:, None]))
LOOKS = dict(stock=stock, forearm=forearm, butt=butt, screw=screw, block=block, plate=plate, gaugecase=gaugecase, rim=rim, dial=dial, needle=plain((.420, .018, .008), .4), needlepin=plain((.02, .02, .02), .4, .8), knurled=knurled, lid=lid, collar=collar, nut=nut, neck=neck, guard=guard, trigger=steel(601, light=.75), stem=stem, hub=hub, wheel=wheel, spoke=wheel, thread=yellow(603, polish=.6), steelnut=steel(605, light=.7), bottle=bottle, hoop=hoop, cord=cord, link=link, tag=tag_, pole=pole, jet=yellow(607, polish=.4), iron=iron, knob=knob_, strap=strap, bolt=bolt,
    hook=steel(609, light=.8), frame=frame, ceiling=ceiling, roof=roof, vent=vent, brass=brass, ring=ring, floorlow=floorlow, floor=floor, burner=burner, tip=tip, pipe=pipe, mouthin=mouthin, mouth=mouth, four=four, glass=glass, glassedge=plain((.10, .16, .10), .3), flame=fire, heart=heart)
HANDS = [((0, 0, -.05), .22), ((0, Y(.905), .32), .24), (gun.VALVE, .10), ((0, Y(-.8), .42), .20)]
