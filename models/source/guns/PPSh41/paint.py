"""paint.py: what every part of the PPSh-41 is made of: bright worn gray steel, pressed and welded, and red-orange varnished wood. From families/ak.py: ak.bare_steel, ak.steel, ak.figured, ak.through. Colours linear, heights in studs."""
import math, numpy as np, surface as su, marks as mk, ak, gun
from ak import steel, through, bare_steel, figured, L, A, S, nz, mix, UP, FRONT, BACK, RIGHT, LEFT
f32 = np.float32; _s = ak._st
FLAT = dict(ak.FLAT, **{n: _s(q, .45) for n, q in dict(jacket=.12, jacketin=.03, slotedge=.1, band=.3, cover=.13, hood=.13, latch=.05, housing=.11, pivot=.13, trigplate=.08, strap=.13, selplate=.05, selector=.15, hub=.15, face=.13, drum=.12, clip=.2, swivel=.13, swivelin=.02, hoodring=.08, sightbase=.07, tang=.12).items()}, stock=(.22, .06, .012, 0, .4), stockend=(.1, .03, .01, 0, .5))
HANDS = [(gun.at(*c), r) for c, r in (((0, 0, 0), .20), ((0, .99, -.04), .24), ((.22, 1.25, .28), .07), ((0, -.75, .06), .16))]
Y, Z, R = gun.DRUM
SHEET, DRUMC, PALE = (.1080, .1045, .0970), (.1800, .1745, .1640), A((.420, .400, .355))

def worn(seed, to=SHEET, left=.24, rough=.46, extra=None, along=FRONT, edge=1.0, pits=.35, brushed=1.0, brown=1.0, metal=.72, **kw):
    """Bright worn gray steel: patches of what is left of its black, brushed fine along the gun, pale at every fold."""
    base = bare_steel(seed, to, left, rough, along, pits=pits, **{**dict(scratches=36, base=(.050, .048, .043), rusty=.10, dirt=.8), **kw})
    def f(g, k):
        m = base(g, k); p = g.P[k]; a, x, h = su.frame_of(p, along); line = nz(su.V(a * 2.5, x * 95, h * 95), 1, 3, seed + 90); cl = nz(p, (4, 3, 4), 4, seed + 91); m.c *= (1 + .10 * brushed * line + .13 * cl)[:, None]; m.c = mix(m.c, m.c * A((1.14, 1.01, .86)), .30 * brown * S(cl, .15, .9)); m.r += (.03 * brushed * line).astype(f32)
        e = S(g.edge[k] * (1 + .8 * nz(p, 22, 4, seed + 92)), .26, .66) * S(g.ao2[k], .40, .78) * edge; m.c = mix(m.c, PALE, .70 * e); m.r = mix(m.r, .38, .5 * e); m.m = np.minimum(m.m, metal); extra and extra(m, g, k); m.r = np.clip(m.r, .34, 1); return m
    return f
def seam(m, d, wide=.0045, deep=.0020, dark=.75): q = np.clip(1.25 - np.abs(d) / wide, 0, 1); m.c *= (1 - dark * q)[:, None]; m.h -= (deep * q).astype(f32); m.r = mix(m.r, .7, .6 * q)

NUM = mk.Canvas(-.20, .20, -.03, .03); mk.text(NUM, 'M 3418', (0, 0), .0330, middle=True, w=.0036, unsteady=.6)
def cover(m, g, k):
    """The weld that joins cover and jacket, a number struck in by hand on the left, the bright line where the bolt's handle runs, soot at the port."""
    p, n = g.P[k], g.N[k]; seam(m, p[:, 1] - 1.612, .0050); q = mk.on(NUM, mk.flat((-gun.W, 1.440, .2940), LEFT, depth=.02))(g, k); su.engrave(m, g, k, q, .0018, .12)
    d = np.hypot(np.maximum(np.abs(p[:, 1] - 1.40) - .12, 0), np.maximum(np.abs(p[:, 0]) - .055, 0)); su.soot(m, p, .42 * (1 - S(d, .004, .060)) * S(p[:, 2], .32, .35) * (.6 + .7 * nz(p, 14, 4, 531)))
    t = (1 - S(np.abs(p[:, 2] - .3150), .004, .014)) * S(n[:, 0], .6, .9) * S(p[:, 1], .69, .74) * (1 - S(p[:, 1], 1.30, 1.34)); m.c = mix(m.c, (.30, .285, .25), .6 * t)
def jacket(m, g, k):
    """Heat has colored it brown and blue where the barrel ends, soot at the nose; two rows of spot welds."""
    p, n = g.P[k], g.N[k]; b = S(p[:, 1], 2.75, 3.10) * (1 - S(p[:, 1], 3.15, 3.36)) * S(nz(p, 5, 4, 541), -.5, .6); m.c = mix(m.c, m.c * A((1.12, .90, .72)), .55 * b); u = S(p[:, 1], 3.10, 3.34) * S(nz(p, 9, 4, 542), -.7, .5); su.soot(m, p, .34 * u)
    ak.welds(m, g, k, [(y, .150) for y in (2.178, 2.430, 2.560, 2.813)] + [(1.700, .310), (1.840, .310)], .0100); seam(m, p[:, 1] - 1.640, .0040, .0012, .45)
def hood(m, g, k):
    """A line pressed round its foot, spot welds, rubbed where the palm opens it."""
    p = g.P[k]; ak.welds(m, g, k, [(y, .352) for y in (.375, .450, .525)], .0085); seam(m, np.where(np.abs(g.N[k][:, 2]) > .8, np.minimum(np.abs(p[:, 1] - .350), np.abs(p[:, 1] - .545)), 9), .0040, .0014, .55)
    t = np.exp(-((p[:, 0] / .040) ** 2 + ((p[:, 1] - .440) / .085) ** 2)) * S(g.N[k][:, 2], .8, .95) * S(nz(p, 14, 4, 571), -.6, .5); m.c = mix(m.c, PALE * .72, .45 * t)
def housing(m, g, k):
    p, n = g.P[k], S(np.abs(g.N[k][:, 0]), .8, .95); q = np.clip(1.2 - np.abs(p[:, 2] - .2480) / .0045, 0, 1) * n * S(p[:, 1], 1.30, 1.32); m.c *= (1 - .6 * q)[:, None]; m.h -= (.0016 * q).astype(f32)          # where the sheet is folded over
    low = S(-g.N[k][:, 2], .7, .9); through(m, g, k, .7 * low, (.24, .225, .19), .42, 551, 14)
def rings(at, deep=.0018, wide=.0040, dark=.60):
    """Concentric rings pressed into the drum's face."""
    def f(m, g, k):
        p = g.P[k]; r = np.hypot(p[:, 0], p[:, 2] - Z); flat = S(np.abs(g.N[k][:, 1]), .7, .92); d = np.min([np.abs(r - q) for q in at], 0); q = np.clip(1.2 - d / wide, 0, 1) * flat; m.c *= (1 - dark * q)[:, None]; m.h -= (deep * q).astype(f32); q = np.clip(1.1 - np.abs(d - wide * 1.8) / (wide * .7), 0, 1) * flat; m.c = mix(m.c, m.c * 1.5 + .03, .60 * q * S(nz(p, 11, 4, 561), -.6, .4)); m.r = mix(m.r, .36, .5 * q)
        a = np.arctan2(p[:, 2] - Z, p[:, 0]); turn = nz(su.V(np.cos(a) * 1.2, np.sin(a) * 1.2, r * 190), 1, 2, 562); fine = nz(su.V(np.cos(a) * 3, np.sin(a) * 3, r * 420), 1, 2, 565); m.c *= (1 + (.09 * turn + .08 * fine) * flat)[:, None]; lip = S(r, .352, .362) * flat; m.c = mix(m.c, m.c * 1.22, lip); m.r += (.05 * turn * flat).astype(f32)          # turned, and turned in its cover a thousand times
        m.c *= (1 - .12 * flat * (1 - S(r, .02, .15)))[:, None]; seam(m, np.where((np.abs(p[:, 0]) < .012) & (p[:, 2] < Z - .30), p[:, 0], 9), .0038, .0014, .6); foul = S(nz(p, 6, 5, 563), .30, 1.0); m.c = mix(m.c, m.c * A((.70, .69, .66)), .45 * foul)
    return f
FACE = rings((.118, .262, .386))
def drum(m, g, k): p = g.P[k]; seam(m, np.where(p[:, 2] < Z - .1, p[:, 0], 9), .0042, .0016, .6); foul = S(nz(p, 6, 5, 564), .2, 1.0); m.c = mix(m.c, m.c * A((.62, .60, .55)), .6 * foul)
LEAFCV = mk.Canvas(-.05, .05, -.06, .06); mk.text(LEAFCV, '20', (0, .004), .040, middle=True, w=.0040, unsteady=.2)
def leaf(g, k): m = steel(g, k, 571, (.034, .034, .034), .5, .8, matte=.4, clouds=0, metal=.6, scratches=6); q = mk.on(LEAFCV, mk.flat((0, .778, .396), UP, (0, 1, 0), depth=.004))(g, k); su.engrave(m, g, k, q, .0014, .1); su.fill(m, g, k, q, (.66, .64, .57), .12); return m
dark = lambda seed, c, rough=.50, wear=1.0, **kw: (lambda g, k: steel(g, k, seed, c, rough, wear, **{**dict(matte=.45, clouds=0, metal=.62, plum=.12, scratches=14, to=(.17, .162, .142)), **kw}))
notch = dark(572, (.036, .035, .034), .56, .9)
def post(g, k): m = dark(573, (.050, .048, .044))(g, k); t = S(g.P[k][:, 2], .402, .416); m.c = mix(m.c, (.88, .86, .76), t); m.m *= 1 - t; m.r = mix(m.r, .55, t); return m
def round_(f, *extra):
    """For what is turned: the brushing runs round the drum's middle, not across it."""
    def h(g, k):
        p = g.P
        if getattr(g, 'polar', None) is None: a = np.arctan2(p[:, 0], p[:, 2] - Z); g.polar = np.ascontiguousarray(np.stack([a * .30, p[:, 1], np.hypot(p[:, 0], p[:, 2] - Z)], 1).astype(f32))
        g.P = g.polar
        try: m = f(g, k)
        finally: g.P = p
        [q(m, g, k) for q in extra]; return m
    return h
def calm(f, much=.22):
    """A thin wall is all edge to the baker: it would be painted bright all over."""
    def h(g, k): e = g.edge[k].copy(), g.halo[k].copy(); g.edge[k], g.halo[k] = e[0] * much, e[1] * much; m = f(g, k); g.edge[k], g.halo[k] = e; return m
    return h
def dull(seed, c, r=.7):
    def f(g, k): p = g.P[k]; m = su.Mat(len(k), c, .2, r); m.c *= (1 + .3 * nz(p, 20, 4, seed))[:, None]; su.grime(m, g, k, p, .6); return m
    return f
def crown(g, k): m = su.cutout(g, k, 580); su.soot(m, g.P[k], .5 + .3 * nz(g.P[k], 22, 3, 581)); return m

# ── the wood ─────────────────────────────────────────────────────────────────
RED = [(0.0, (.062, .0110, .0028)), (.24, (.135, .0255, .0048)), (.50, (.245, .0510, .0085)), (.76, (.345, .0860, .0150)), (1.05, (.430, .1500, .0380))]
def ends(p):
    """Darker toward the butt, along its lower edge, at its front end and where the hand holds it."""
    butt = .74 * (1 - S(p[:, 1], -1.45, -.55)); foot = .55 * (1 - S(p[:, 2] - np.interp(p[:, 1], (-1.5, -.45, -.255, .2, 1.2), (-.68, -.40, -.41, -.06, -.035)), .0, .085)); front = .75 * S(p[:, 1], 1.150, 1.230); wrist = .45 * np.exp(-((p[:, 1] + .02) / .26) ** 2); return np.maximum.reduce([butt, foot, front, wrist])
FLOW = A((1, .42, 1))                                   # the figure runs along the stock in long flames: painted as if the stock were that much shorter
_wood = figured(520, (0, 1, .05), RED, light=1.08, bold=.80, size=.86, stains=.55, pale=.42, burnt=lambda p: ends(p / FLOW), dents=22, gloss=.40, raw=(.440, .180, .055), burn=(.36, .22, .22), wear=.9)
def wood(g, k):
    p, h = g.P, g.hands; g.P, g.hands = np.ascontiguousarray(p * FLOW), [(tuple(A(c) * FLOW), r * .75) for c, r in h]
    try: m = _wood(g, k)
    finally: g.P, g.hands = p, h
    q = g.P[k]; w = .030 * nz(q, (2, 3, 3), 2, 591); y, x, z = q[:, 1], q[:, 0] + w, q[:, 2] - .05 * q[:, 1] + w          # over the big figure the fine one: thin dark lines and pores one sees from near
    line = S(nz(su.V(y * 2.2, x * 46, z * 46), 1, 3, 592), .05, .55); pore = S(nz(su.V(y * 9, x * 150, z * 150), 1, 2, 593), .28, .55); m.c *= (1 - .26 * line - .24 * pore)[:, None]; m.c *= 1.10; m.h -= (.00022 * pore).astype(f32); m.r += (.05 * pore).astype(f32); return m
def stockend(g, k): m = su.end_grain(g, k, 524); m.c = m.c * A((.70, .36, .22)); return m
PLATE = lambda seed, **kw: worn(seed, (.150, .142, .128), .16, .50, pits=.12, brushed=.35, metal=.6, along=(1, 0, .3), **kw)
LOOKS = ak.looks(500, jacket=worn(501, SHEET, .20, .46, jacket), jacketin=dull(502, (.030, .028, .025)), slotedge=worn(503, (.150, .142, .124), .2, .42), band=worn(504, (.290, .278, .250), .10, .40), cover=worn(505, (.185, .178, .163), .20, .45, cover), hood=worn(506, (.128, .123, .112), .30, .48, hood), latch=dark(507, (.040, .039, .037)), housing=worn(508, (.0930, .0890, .0815), .28, .48, housing), pivot=worn(509, (.135, .128, .113), .2, .44), inside=lambda g, k: ak._inside(g, k, 500), cutedge=L('bright', seed=510, light=.42, stain=.3),
    rivet=worn(511, (.165, .156, .135), .2, .42, scratches=0), pin=worn(512, (.190, .180, .155), .12, .40, scratches=4), trigplate=worn(513, (.075, .071, .063), .45, .50), strap=worn(514, (.118, .112, .100), .26, .44), selplate=dark(515, (.038, .037, .035)), selector=worn(516, (.160, .152, .132), .2, .42, along=UP), catch=worn(517, (.085, .080, .070), .42, .48), trigger=worn(518, (.150, .142, .124), .16, .42, along=UP), screw=worn(519, (.170, .160, .138), .2, .42, scratches=4),
    barrel=worn(521, (.120, .116, .118), .24, .44), breech=L('bright', seed=522, light=.7), crown=crown, stock=wood, stockend=stockend, plate=PLATE(525), door=PLATE(526), tang=worn(527, (.112, .106, .094), .30, .46), swivel=worn(528, (.118, .111, .098), .30, .46), swivelin=dull(529, (.020, .016, .013)),
    face=round_(worn(530, DRUMC, .08, .48, along=(1, 0, 0), brushed=.6, brown=.15, metal=.55, pits=.10, plum=.0), FACE), hub=round_(worn(531, (.190, .184, .172), .10, .46, along=(1, 0, 0), brushed=.6, brown=.15, metal=.55, pits=.10, plum=.0), FACE), drum=round_(worn(532, (.200, .194, .181), .10, .46, along=(1, 0, 0), brushed=.9, brown=.25, metal=.60, pits=.05, plum=.0), drum), clip=worn(533, (.170, .160, .138), .2, .42), lips=worn(534, (.165, .156, .136), .14, .40), maginside=dull(535, (.022, .020, .018)), case=L('brass', seed=536, polish=.8), bullet=L('copper', seed=537, polish=.8),
    carrier=ak.bolt_paint(540, .90), handle=ak.bolt_paint(541, .95), extractor=dark(542, (.050, .049, .047)), sightbase=dark(550, (.045, .044, .041)), ear=dark(551, (.042, .041, .038), .52, 1.2), leaf=leaf, notch=notch, hoodring=calm(dark(552, (.062, .059, .054), .56, 1.0)), fsight=dark(553, (.052, .050, .046), .52, 1.1), post=post)
def home(f):
    """Everything above is written in gun.py's own frame, with the wrist at (0, 0, 0): a look gets its places there."""
    def h(g, k):
        p, a = g.P, g.hands
        if getattr(g, 'low', None) is None: g.low = np.ascontiguousarray(p - gun.SHIFT.astype(f32)).astype(f32)
        g.P, g.hands = g.low, [(tuple(np.array(c) - gun.SHIFT), r) for c, r in a]
        try: return f(g, k)
        finally: g.P, g.hands = p, a
    return h
LOOKS = {n: home(f) for n, f in LOOKS.items()}
