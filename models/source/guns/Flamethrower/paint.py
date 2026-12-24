"""paint.py: what every part of the Flamethrower is made of. Colours linear, heights in studs. The owner's colours: blue-gray steel, light steel pipes, two red bottles, one yellow band, dark straps, one brass valve."""
import math, numpy as np, surface as su, marks as mk, ak, gun
from ak import steel
from surface import S, V, nz, mix, f32
L = su.look; A = lambda c: np.asarray(c, f32); FRONT, BACK, UP, LEFT, RIGHT = (0, 1, 0), (0, -1, 0), (0, 0, 1), (-1, 0, 0), (1, 0, 0)
HANDS = [((0, 0, 0), .20), ((0, 1.85, .60), .30), ((-.05, .85, .85), .12)]
BLUEGRAY, LIGHT = (.101, .105, .134), (.335, .345, .392)
RED, YELLOW, WEB = (.560, .0090, .0070), (.740, .480, .040), (.0125, .0250, .0375)

# ── what fire and a welding torch leave on steel ─────────────────────────────
TINT = [(0.0, (.090, .088, .092)), (.18, (.100, .115, .165)), (.34, (.105, .130, .260)), (.50, (.215, .125, .225)), (.68, (.400, .235, .105)), (.86, (.440, .350, .200))]
def heat(m, g, k, d, much=.8, seed=5):
    """d: 0 at the fire, 1 where it was never hot. Gray scale, blue, plum, straw."""
    p = g.P[k]; d = np.clip(d + .055 * nz(p, 4, 3, seed) + .020 * nz(p, 26, 3, seed + 1), 0, 1.2); m.c = mix(m.c, su.ramp(d, TINT), much * (1 - S(d, .70, 1.05))); m.r = mix(m.r, .50, .5 * (1 - S(d, .1, .5)))
def seam(m, g, k, places, axis=1, wide=.075, much=.55):
    """The colours beside a weld."""
    q = g.P[k][:, axis]; d = np.min([np.abs(q - y) for y in places], 0); heat(m, g, k, .30 + d / wide, much, 41)
def metal(seed, c=BLUEGRAY, rough=.42, wear=1.0, tint=(), **kw):
    kw = dict(dict(matte=.35, dirt=.85, scratches=26, plum=.12, rusty=.22, to=A(c) * 1.35 + .03, hand=.35), **kw)
    def f(g, k):
        m = steel(g, k, seed, c, rough, wear, **kw); p = g.P[k]; blot = S(nz(p, 7, 5, seed + 60), .10, 1.0); m.c = m.c * (1 - .24 * blot)[:, None]; m.r += (.07 * blot).astype(f32); m.m = m.m * .66
        for a, w, much in tint: seam(m, g, k, a, 1, w, much)
        return m
    f.kind = 'blued'; return f

def pipe(seed, hot=None):
    """Bare water pipe: drawn along its length, stained, some rust, and the colours of the fire toward its end."""
    def f(g, k):
        p = g.P[k]; m = steel(g, k, seed, LIGHT, .36, 1.0, matte=.1, dirt=.9, scratches=40, plum=.10, rusty=.42, to=(.46, .455, .45), hand=.45); a = nz(V(p[:, 1] * 1.3, p[:, 0] * 34, p[:, 2] * 34), 1, 3, seed + 3); m.c = m.c * (1 + .10 * a)[:, None]; m.r += (.04 * a).astype(f32)
        run = S(nz(V(p[:, 1] * 2.2, p[:, 0] * 12, p[:, 2] * 12), 1, 4, seed + 5), .25, 1.0); m.c = mix(m.c, m.c * A((.70, .62, .54)), .55 * run); m.r += (.08 * run).astype(f32)                                # old water stains
        w = np.arctan2(p[:, 0], p[:, 2] - (gun.MZ if p[:, 2].mean() > .6 else gun.PZ)); s = np.clip(1 - np.abs(w - 2.55) / .035, 0, 1); m.h += .0009 * s; m.c = m.c * (1 - .22 * s)[:, None]                              # the seam the pipe was rolled with
        if hot: heat(m, g, k, (hot[0] - p[:, 1]) / hot[1], .85, seed + 9); su.soot(m, p, .55 * S(p[:, 1], hot[0] - .22, hot[0]) * (.7 + .5 * nz(p, 12, 4, seed + 11)))
        seam(m, g, k, [1.17], 1, .09, .45); return m
    f.kind = 'bright'; return f

# ── paint on bottles ─────────────────────────────────────────────────────────
def scuffs(m, g, k, seed, base):
    """Where the paint has been polished thin by sleeves and straps: a paler, duller red, and dark smears of oil."""
    p = g.P[k]; a = S(nz(p, 5, 4, seed), .05, 1.0); m.c = mix(m.c, A(base) * 1.25 + A((.02, .012, .010)), .40 * a); m.r = (m.r + .10 * a - .10).astype(f32); b = S(nz(p, (5, 9, 14), 4, seed + 1), .35, 1.1); m.c = m.c * (1 - .35 * b)[:, None]
def knocks(m, g, k, seed, much):
    """Where a bottle has been dragged and dropped: long scrapes down to gray primer and bare steel, more of them at its widest places."""
    p, n = g.P[k], g.N[k]; rng = np.random.default_rng(seed); count = int(26 * much * min(su.area(g, k), 3)); st = su.scatter(rng, p, n, count, (.04, .20), (.0022, .0050), (.0004, .0010), (.3, 1, .4), .5, .05); q, w = su.strokes(p, n, st); t = S(q, .0001, .0006) * S(nz(p, 60, 3, seed + 1), -.55, .25)
    m.c = mix(m.c, (.150, .140, .132), t); m.r = mix(m.r, .60, t); e = t * S(nz(p, 26, 3, seed + 2), .0, .4); m.c = mix(m.c, (.34, .33, .32), e); m.m = np.maximum(m.m, .9 * e); m.h -= (.0006 * t).astype(f32)
    q = .85 * nz(p, 24, 5, seed + 3, gain=.6) + .62 * nz(p, 3.4, 3, seed + 4) + .30 * g.halo[k]; a = S(q, .76, .83) * min(1, 1.3 * much); m.c = mix(m.c, (.140, .125, .118), a); m.r = mix(m.r, .7, a); b = S(q, .90, .96) * min(1, 1.3 * much); m.c = mix(m.c, (.30, .285, .27), b); m.m = np.maximum(m.m, .9 * b); m.h -= .0007 * a
stencil = mk.Canvas(-.20, .20, -.06, .06); mk.text(stencil, '15 BAR', (0, 0), .052, 'stamp', middle=True, w=.0075)
test = mk.Canvas(-.12, .12, -.03, .03); mk.text(test, '1204', (0, 0), .040, 'stamp', middle=True, w=.0044)
def red(seed, chips=1.0, hanging=True):
    def f(g, k):
        m = su.sheet(g, k, seed, RED, 1.35, .95, chips + .75, 60, (.115, .100, .095)); scuffs(m, g, k, seed + 20, RED); knocks(m, g, k, seed + 30, .55 if hanging else .75)
        if hanging:
            for s, n in ((1, RIGHT), (-1, LEFT)): su.paint_on(m, g, k, mk.on(stencil, mk.flat((s * gun.BYR, gun.BY, -.075), n, depth=.06))(g, k), (.62, .60, .55), .50)
            p = g.P[k]; e = np.minimum(np.abs(p[:, 2] - .035), np.abs(p[:, 2] - .225)); m.c = m.c * (1 - .35 * (1 - S(e, .001, .006)))[:, None]
        else: su.engrave(m, g, k, mk.on(test, mk.flat((-.125, -.478, gun.TANK[0] + .118), (-.66, .38, .63), (0, 0, 1), depth=.05))(g, k), .0018, .2)
        return m
    f.kind, f.colour = 'sheet', RED; return f
def yellow(g, k): m = su.sheet(g, k, 33, YELLOW, 1.2, .9, 1.4, 50, RED); knocks(m, g, k, 58, .5); scuffs(m, g, k, 57, YELLOW); p = g.P[k]; e = np.minimum(np.abs(p[:, 2] - .035), np.abs(p[:, 2] - .225)); m.c = m.c * (1 - .30 * (1 - S(e, .001, .005)))[:, None]; return m
yellow.kind, yellow.colour = 'sheet', YELLOW
def tip(g, k): m = su.sheet(g, k, 35, RED, 1.1, .9, 1.1, 20, (.115, .100, .095)); p = g.P[k]; knocks(m, g, k, 59, .8); su.soot(m, p, 1.1 * S(p[:, 1] + .03 * nz(p, 9, 4, 36), 3.79, 3.885)); return m
tip.kind, tip.colour = 'sheet', RED

# ── cloth, rubber, wire ──────────────────────────────────────────────────────
def web(g, k):
    """Woven belt: ribs along it, threads across, a stitched edge, dust in it."""
    p, n = g.P[k], g.N[k]; c = np.min([np.abs(p[:, 1] - .10 * (p[:, 2] - .55) - y) for y in gun.STRAPS], 0); v = np.where(np.abs(n[:, 2]) > .7, p[:, 0], p[:, 2]); u = p[:, 1] - .10 * (p[:, 2] - .55); m = su.Mat(len(p), WEB, 0, .82)
    rib = .5 + .5 * np.cos(2 * np.pi * u / .0110); th = .5 + .5 * np.cos(2 * np.pi * (v / .0085 + .5 * np.round(u / .0110))); w = rib * (.45 + .55 * th); m.c *= (.55 + .85 * w)[:, None]; m.h += .0014 * w; m.c *= (1 + .18 * nz(p, 30, 3, 71))[:, None]
    m.c = mix(m.c, A(WEB) * 3.2 + .02, .50 * S(nz(p, 9, 4, 72) + .5 * g.halo[k], .15, 1.2)); e = S(c, .037, .042); m.c = mix(m.c, A(WEB) * 2.2 + .012, .6 * e); q = np.clip(1.1 - g.ao[k], 0, 1); m.c = mix(m.c, (.070, .060, .046), .35 * q); return m
web.kind, web.colour = 'cord', WEB
def hose(g, k): m = su.rubber(g, k, 74, (.0235, .0232, .0240), 1.0, .8); p = g.P[k]; w = su.near(p[:, 1] * .9 + p[:, 2] * .6 + p[:, 0] * .5, .0130) / .0065; m.h += .0007 * w; m.c *= (.82 + .30 * w)[:, None]; return m
def wire(g, k): m = su.polymer(g, k, 76, (.044, .043, .046), 1.0, .6, .3, 20); m.r = np.maximum(m.r - .12, .3); return m

# ── welds, knurls, small steel ───────────────────────────────────────────────
def weld(g, k):
    """Scales one behind the other, as a hand lays them; brown and blue where it was hot."""
    p = g.P[k]; w = np.where(np.abs(p[:, 0]) > .001, np.arctan2(p[:, 0], p[:, 2] - .702), 0) * .115; q = su.frac(w / .0175 + .10 * nz(p, 30, 2, 78)); a = np.sqrt(np.clip(1 - (2 * q - 1) ** 2, 0, 1)); m = su.Mat(len(p), (.150, .146, .150), .95, .46); m.c *= (.55 + .40 * a)[:, None]; m.h += .0022 * a; m.c = mix(m.c, m.c * A((1.05, .72, .50)), .6 * S(nz(p, 18, 3, 79), -.3, .8)); m.c = mix(m.c, m.c * A((.65, .75, 1.25)), .5 * S(nz(p, 12, 3, 80), .0, .9)); su.grime(m, g, k, p, .7); return m
def knurl(g, k):
    """The grip: a piece of pipe, knurled, worn smooth where the palm lies."""
    m = metal(81, A(BLUEGRAY) * 1.12, .44, 1.1, scratches=12, matte=.2)(g, k); p = g.P[k]; ax = A(gun.AX); a = p @ ax; o = p - a[:, None] * ax; side = np.cross(ax, (1, 0, 0)); w = np.arctan2(o @ side.astype(f32), o[:, 0]) * .078; q = su.checker(a, w, .0195, 45, .78); lo, hi = -.150, .155; z = S(a, lo, lo + .004) * (1 - S(a, hi, hi + .004)) * S(np.abs(g.N[k] @ ax), .6, .3)
    keep = 1 - .55 * su.hand(g, k); m.h -= (.0032 * (1 - q) * z * keep).astype(f32); m.c = m.c * (1 - .46 * (1 - S(q, .05, .75)) * z)[:, None]; m.c = mix(m.c, (.30, .30, .315), .55 * S(q, .82, 1) * z * (.6 + .4 * nz(p, 20, 3, 82))); return m
def band(g, k):
    """Hose clamps: springy bright steel with the slots of the worm."""
    m = su.stainless(g, k, 84, .82, 1.0, .9, 20, FRONT); p = g.P[k]; w = np.arctan2(p[:, 0], p[:, 2] - gun.LZ) * .1; low = p[:, 2] < .4; s = low * (1 - S(np.abs(su.frac(w / .0150) - .5) * .0150, .0024, .0038)) * (1 - S(np.min([np.abs(p[:, 1] - y) for y in (-.978, -.888, -.798)], 0), .009, .0115)) * (1 - S(np.abs(g.N[k][:, 1]), .4, .7)); m.h -= .0016 * s; m.c = m.c * (1 - .82 * s)[:, None]; return m
def shroud(g, k):
    """Perforated pipe, burnt from the mouth back. The three rows below, which nobody looks into, are painted."""
    m = metal(86, BLUEGRAY, .46, 1.2, scratches=18, matte=.5)(g, k); p = g.P[k]; heat(m, g, k, (gun.MUZ + .16 - p[:, 1]) / .80, .60, 87); su.soot(m, p, 1.35 * S(p[:, 1] + .035 * nz(p, 7, 3, 88), 3.42, 3.70) * (.92 + .16 * nz(p, 16, 4, 89))); w = np.degrees(np.arctan2(p[:, 2] - gun.MZ - .004, p[:, 0])) % 360; u = (w - 270 + 180) % 360 - 180; d = np.full(len(p), 9., f32)
    for a in (-45, 0, 45):
        for i in range(5): d = np.minimum(d, np.hypot(np.radians(u - a) * .15, p[:, 1] - (3.245 + .086 + i * .090)))
    h = 1 - S(d, .0185, .0215); m.c = mix(m.c, (.008, .0078, .0076), h); m.m *= 1 - .6 * h; m.r = mix(m.r, .85, h); m.h -= .003 * h; ring = np.clip(1 - np.abs(d - .0235) / .003, 0, 1); m.c = mix(m.c, (.30, .29, .28), .4 * ring); return m
def burnt(seed, y0, y1, c=(.060, .056, .054)):
    def f(g, k): p = g.P[k]; m = steel(g, k, seed, c, .55, .8, matte=.8, rusty=.7, dirt=1.0); heat(m, g, k, (y1 - p[:, 1]) / (y1 - y0), .5, seed); su.soot(m, p, S(p[:, 1], y0, y1) * (.7 + .5 * nz(p, 14, 4, seed + 1))); return m
    return f
def plate(g, k):
    """Cut out by hand: file marks across it, a scriber's line that was not needed."""
    m = metal(90, LIGHT, .40, 1.1, rusty=.35, matte=.1, scratches=40)(g, k); p = g.P[k]; a = p[:, 1] * .80 + p[:, 2] * .60; b = -p[:, 1] * .60 + p[:, 2] * .80; f = nz(V(a * 210, b * 9, 0 * a), 1, 2, 91); m.c = m.c * (1 + .13 * f)[:, None]; m.h += (.00022 * f).astype(f32); s = np.clip(1 - np.abs(p[:, 2] - .505 - .10 * (p[:, 1] - .1)) / .0022, 0, 1) * S(np.abs(g.N[k][:, 0]), .8, .95); m.c = m.c * (1 - .45 * s)[:, None]; m.h -= .0006 * s; return m
def cast(seed, c=LIGHT, **kw):
    """Fittings out of the plumber's box: cast, a grain in it, the high places rubbed."""
    kw = dict(dict(matte=1.0, rusty=.40, scratches=16, dirt=1.0), **kw); base = metal(seed, A(c) * .94, .47, 1.15, **kw)
    def f(g, k): m = base(g, k); p = g.P[k]; b = nz(p, 70, 3, seed + 5); m.h += (.00030 * b).astype(f32); m.c = m.c * (1 + .08 * b)[:, None]; return m
    return f

# ── the gauge's face ─────────────────────────────────────────────────────────
c_ = np.array([-.188, .085, .742]); n_ = np.array([-.42, -.72, .55]); n_ = n_ / np.linalg.norm(n_); R_ = .083 * .865
dial, zone = mk.Canvas(-.075, .075, -.075, .075, 2400), mk.Canvas(-.075, .075, -.075, .075, 2400)
for i in range(16):
    t = math.radians(225 - i * 18); u = np.array([math.cos(t), math.sin(t)]); dial.stroke([u * (R_ - (.0195 if i % 5 == 0 else .0135)), u * (R_ - .006)], .0040 if i % 5 == 0 else .0026, None, 1, True)
for i, w in ((0, '0'), (5, '5'), (10, '10'), (15, '15')): t = math.radians(225 - i * 18); mk.text(dial, w, (math.cos(t) * (R_ - .0320), math.sin(t) * (R_ - .0310)), .0205, middle=True, w=.0034, unsteady=0)
zone.stroke([(math.cos(math.radians(a)) * (R_ - .0095), math.sin(math.radians(a)) * (R_ - .0095)) for a in np.linspace(17, -45, 14)], .0085, None, 1, True)
def face(g, k):
    p = g.P[k]; m = su.Mat(len(p), (.660, .630, .540), 0, .38); m.c *= (1 + .05 * nz(p, 30, 3, 95))[:, None]; w = mk.flat(c_, n_, (0, 0, 1), depth=.05); a = S(mk.on(zone, w)(g, k), .2, .6); m.c = mix(m.c, (.50, .020, .012), a); a = S(mk.on(dial, w)(g, k), .2, .6); m.c = mix(m.c, (.012, .012, .013), a); m.c = m.c * (.45 + .55 * S(g.ao[k], .2, .8))[:, None]; return m
def needle(g, k): return su.Mat(len(k), (.013, .012, .012), 0, .45)

def split(f0):
    """The clamp is two half shells: the gap between them, dark, its edges rubbed."""
    def f(g, k): m = f0(g, k); p = g.P[k]; d = np.abs(p[:, 2] - gun.MZ); s = S(np.abs(p[:, 0]), .09, .10) * S(p[:, 1], .70, .72); h = (1 - S(d, .0035, .0055)) * s; m.c = mix(m.c, (.008, .0078, .008), h); m.m *= 1 - .6 * h; m.r = mix(m.r, .85, h); m.h -= .003 * h; e = np.clip(1 - np.abs(d - .0085) / .0035, 0, 1) * s; m.c = mix(m.c, (.26, .26, .28), .45 * e * (.6 + .6 * nz(p, 24, 3, 98))); return m
    return f
G2 = A(BLUEGRAY)
LOOKS = dict(sleeve=metal(1, G2 * 1.02, tint=[((-.10, .54), .085, .60)]), neck=metal(2, G2 * .9), clamp=split(metal(3, G2 * .92, .46, 1.15, matte=.7)), ear=split(metal(4, G2 * 1.0, .46, 1.25, matte=.7)), frame=metal(5, G2, .41, 1.05, tint=[((gun.YU + .165,), .07, .5)], scratches=34), nut=metal(6, G2 * .85, .46, 1.2, matte=.6), trigger=metal(7, G2 * 1.25, .40, 1.5, hand=.8),
    house=metal(8, LIGHT, .40, 1.1, rusty=.35), sideplate=plate, valve=cast(10), collar=cast(11, A(BLUEGRAY) * 1.45), union=cast(12), stub=cast(13), pipe=pipe(14, (3.25, .95)), pipe2=pipe(15, (3.80, .75)), band=band, bolt=metal(17, (.300, .300, .305), .36, 1.2, rusty=.5, dirt=1.0), buckle=metal(18, (.330, .330, .335), .33, 1.2), crimp=metal(19, (.32, .32, .325), .33), gripr=knurl,
    red=red(20, 1.0), foot=red(21, 1.5), tank=red(22, .95, False), yellow=yellow, tip=tip, strap=web, hose=hose, wire=wire, brass=L('brass', seed=26, polish=.70, dirt=.9), brassfit=L('brass', seed=27, polish=.55), gaugecase=L('brass', seed=28, polish=.85, dirt=.8), gaugein=L('brass', seed=29, polish=.4), face=face, needle=needle,
    weld=weld, dark=L('dark'), edgecut=metal(30, (.25, .25, .26), .40), shroud=shroud, shroudin=burnt(31, 3.2, 3.80), holeedge=burnt(32, 3.3, 3.80, (.17, .165, .16)), burner=burnt(33, 3.2, 3.62, (.10, .095, .09)), burnerin=burnt(34, 3.3, 3.66), bore=L('dark', light=.7))
_s = lambda r, g, b, m=1, ro=.4: (r, g, b, m, ro); D, Q = _s(*BLUEGRAY), _s(*LIGHT, 1, .35)
FLAT = {**{k: D for k in ('sleeve', 'neck', 'clamp', 'ear', 'frame', 'shroud', 'gripr', 'trigger', 'nut')}, **{k: Q for k in ('house', 'sideplate', 'valve', 'collar', 'pipe', 'pipe2', 'stub', 'union', 'band', 'bolt', 'buckle', 'crimp')}, 'red': _s(*RED, 0), 'tank': _s(*RED, 0), 'tip': _s(*RED, 0), 'foot': _s(*RED, 0), 'yellow': _s(*YELLOW, 0), 'strap': _s(*WEB, 0, .8), 'weld': _s(.2, .2, .22), 'face': _s(.7, .67, .6, 0), 'needle': _s(.02, .02, .02, 0), 'burner': _s(.03, .03, .03), 'burnerin': _s(.01, .01, .01), 'shroudin': _s(.04, .04, .04)}
for _k, _f in LOOKS.items():
    if not hasattr(_f, 'kind'): _f.kind = 'dark'
    if not hasattr(_f, 'colour'): _f.colour = None
