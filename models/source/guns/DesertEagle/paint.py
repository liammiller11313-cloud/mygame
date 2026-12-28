"""paint.py: what every part of the DesertEagle is made of, and what its people did to it. Colors linear, heights in studs.

The slide and the frame are brushed steel, the barrel is dark blue, the grips are walnut with cut checkering. It belonged to somebody who counted: seven rounds, seven strokes, a stone from home let into the left grip.
Right grip: once split from its foot upward, mended with a key of pale wood."""
import math
import numpy as np, surface as su, marks as mk, shape as sh, gun
from gun import A, UP, DOWN, BACK, FRONT, RIGHT, LEFT, Q, X0, H0, W, Y, Z, BORE, SW, FW, BR
L, nz, S, mix, V = su.look, su.nz, su.S, su.mix, su.V; f32 = np.float32
HANDS, ALONE = [((0, 0, -.05), .19), ((0, .06, .42), .07)], ('Slide', 'SightRear', 'Hammer', 'Mag', 'Trigger')
STEEL, DARK, WARM = A((.40, .395, .385)), A((.0300, .0325, .0400)), A((.400, .352, .280))
xh = lambda p: (X0 - p[:, 1] / Q, p[:, 2] / Q - H0)                             # back to millimeters: behind the muzzle, above the bore
on = lambda cv, where: mk.on(cv, where)

# ── steel, brushed; blue, worn ───────────────────────────────────────────────
def brushed(g, k, seed=1, light=1.0, along=(0, 1, 0), wear=1.0, dirt=.62, stain=1.0, fine=1.0, rough=.33, scratches=34, holster=0.0, edge=1.0):
    """Bright steel that was brushed one way and then carried for years: gray clouds where it was wiped and not wiped, a breath of straw, the holster's shine on its nose, black in the corners."""
    p, n = g.P[k], g.N[k]; a, x, h = su.frame_of(p, along); l = nz(V(a * 4, x * 200, h * 200), 1, 2, seed) * .7 + nz(V(a * 1.2, x * 64, h * 64), 1, 2, seed + 1) * .6; long = nz(V(a * .8, x * 22, h * 22), 1, 3, seed + 2)
    m = su.Mat(len(p), A((.335, .333, .328)) * light, 1.0, rough); cl, b = nz(p, 6.5, 4, seed + 3), nz(V(p[:, 0] * 9, p[:, 1] * 7, p[:, 2] * 15), 1, 4, seed + 4, gain=.58)
    m.c *= (1 + fine * (.13 * l + .08 * long) + .07 * cl)[:, None]; m.r += (.05 * fine * l + .03 * cl).astype(f32); m.h += (.00011 * fine * l).astype(f32)
    d, w = S(b, .12, .75) * stain, S(-b, .05, .70) * stain; m.c = mix(m.c, m.c * [.66, .665, .69], .62 * d); m.r += (.09 * d).astype(f32); m.c = mix(m.c, m.c * [1.22, 1.20, 1.16], .55 * w); m.r -= (.03 * w).astype(f32)
    y = S(nz(p, (13, 8, 13), 4, seed + 5) + .9 * np.clip(.85 - g.ao2[k], 0, 1), .32, 1.15) * stain; m.c = mix(m.c, m.c * WARM / WARM.max() * 1.0, .75 * y)
    su.rub(m, g, k, su.hand(g, k), A((.42, .415, .40)) * light, rough - .07, .42 * wear)
    if holster: q = S(p[:, 1], .92, 1.27) * (.30 + .70 * S(nz(p, (15, 5, 15), 4, seed + 11) + 1.2 * g.halo[k], -.30, .80)); m.c = mix(m.c, (.50, .49, .47), .60 * holster * q); m.r = mix(m.r, .24, .6 * holster * q)
    su.line_wear(m, g, k, seed + 7, scratches, (.62, .605, .58), .50, (.02, .16), along); su.line_wear(m, g, k, seed + 8, scratches // 2, (.085, .080, .075), .42, (.015, .07)); su.worn_edges(m, g, k, p, 'stainless', wear * edge); su.grime(m, g, k, p, dirt, (.024, .021, .018)); return m
def blue(g, k, seed=1, light=1.0, along=(0, 1, 0), wear=1.0, dirt=.5, rough=.36, holster=0.0, scratches=26, grain=1.0, edge=1.0):
    """Deep blue gone to black, a fine grain in it; gray where it wears thin, bright only at the edges."""
    p, n = g.P[k], g.N[k]; m = su.Mat(len(p), DARK * light, 1.0, rough); a, x, h = su.frame_of(p, along); l = nz(V(a * 4, x * 130, h * 130), 1, 2, seed + 9); f1, _, id_ = su.cells(p, 330, seed + 3); cl, big = nz(p, 9, 4, seed), nz(p, 3.0, 3, seed + 2)
    m.c *= (1 + .10 * cl + .10 * big + grain * .13 * (id_ - .5) + .07 * l)[:, None]; m.r += (.05 * cl + .03 * l).astype(f32); m.h += (.00006 * grain * (id_ - .5) + .00004 * l).astype(f32); m.c = mix(m.c, m.c * [1.65, 1.30, 1.12], .45 * S(nz(p, (6, 2.6, 6), 3, seed + 1), .10, 1.0))
    thin = S(.62 * nz(p, 26, 5, seed + 6, gain=.6) + .35 * nz(p, 6, 2, seed + 13) + 1.5 * g.halo[k], .42, 1.45) * wear; m.c = mix(m.c, A((.088, .090, .094)), .48 * thin); m.r = mix(m.r, rough + .03, .4 * thin); su.rub(m, g, k, su.hand(g, k), (.105, .106, .108), rough - .07, .40 * wear)
    if holster: q = S(p[:, 1], .95, 1.40) * S(.7 * nz(p, (34, 9, 34), 5, seed + 11, gain=.6) + 1.9 * g.halo[k], .05, 1.05); m.c = mix(m.c, (.200, .198, .193), .55 * holster * q); m.r = mix(m.r, .27, .6 * holster * q)
    su.line_wear(m, g, k, seed + 7, scratches, (.25, .248, .24), .45, (.015, .10)); e = S(1.12 * g.edge[k] * (.74 + .48 * nz(p, 46, 3, seed + 12) + .42 * nz(p, 7, 2, seed + 10)), .32, .72) * S(g.ao2[k], .36, .72) * wear * edge; m.c = mix(m.c, STEEL * 1.05, .92 * e); m.r = mix(m.r, .27, e); su.grime(m, g, k, p, dirt, (.021, .019, .017)); return m
def lines(m, across, where, pitch, deep=.0014, dark=.5, wide=(.0014, .0038)): c = (1 - S(su.near(across, pitch), *wide)) * where; m.h -= (deep * c).astype(f32); m.c *= (1 - dark * c)[:, None]
def inside(g, k, seed=81, light=1.0): m = su.dark(g, k, 2.6 * light); m.m[:] = .9; m.r[:] = .46; q = S(nz(g.P[k], (14, 4, 14), 3, seed), -.1, 1); m.c = mix(m.c, A((.115, .113, .110)) * light, .6 * q); return m

# ── the barrel ───────────────────────────────────────────────────────────────
SLOPE = lambda q: A((q * (10.0 + 1.2), 0, 15.7 - 9.0)) / math.hypot(11.2, 6.7); MIDS = lambda q, x: A((q * W(12.35), Y(x), Z(4.4)))          # the two slopes of the roof, and a place in their middle
STAMPR = mk.Canvas(-.50, .50, -.03, .03); mk.text(STAMPR, '.50 HEAVY', (-.395, -.016), .0320, w=.0033, seed=4); mk.text(STAMPR, 'PROOF 9', (.185, -.016), .0320, w=.0033, seed=9)
STAMPL = mk.Canvas(-.50, .50, -.03, .03); mk.text(STAMPL, 'LOT 71', (.205, -.016), .0320, w=.0033, seed=14, unsteady=.35, deep=1.05)
def barrel(g, k):
    p, n = g.P[k], g.N[k]; m = blue(g, k, 3, 1.0, holster=1.0, scratches=30)
    for q, cv in ((1, STAMPR), (-1, STAMPL)): c = on(cv, mk.flat(MIDS(q, 82), SLOPE(q), UP))(g, k); su.engrave(m, g, k, c, .0022, .10); su.fill(m, g, k, c, (.46, .45, .42), .50)
    x, h = xh(p); su.soot(m, p, .55 * S(-x + 4.0, 0, 5.5) * S(nz(p, 22, 4, 31), -.45, .8)); return m
def rail(g, k):
    p, n = g.P[k], g.N[k]; m = blue(g, k, 11, .86, holster=.7, scratches=18, rough=.42, along=(1, 0, 0)); x, h = xh(p); return m
def muzzle(g, k): m = blue(g, k, 15, 1.5, wear=1.4, rough=.30); p = g.P[k]; su.soot(m, p, .50 * S(nz(p, 26, 4, 32), -.4, .9)); return m
def crown(g, k): m = su.cutout(g, k, 17); m.c *= .55; su.soot(m, g.P[k], .55 * S(nz(g.P[k], 26, 4, 33), -.5, .7)); return m
def ringed(g, k): m = su.bright(g, k, 19, .62, dirt=1.0); su.soot(m, g.P[k], .45 * S(nz(g.P[k], 30, 4, 34), -.3, .8)); return m
def bore(g, k):
    """Polished at the mouth, black further in, and the six grooves that turn as they go."""
    p = g.P[k]; d = Y(0) - p[:, 1]; m = su.bore(g, k, (0, Y(0), BORE), FRONT, .15, 1.25); a = np.arctan2(p[:, 2] - BORE, p[:, 0]) + d * 6.0; land = S(np.cos(6 * a), -.25, .25); m.c *= (.46 + .95 * land)[:, None]; m.h += (.0012 * land).astype(f32); return m
def chamber(g, k): p = g.P[k]; d = np.clip((p[:, 1] - Y(BR)) / .12, 0, 1); m = su.Mat(len(p), (.26, .255, .245), 1.0, .28); m.c *= ((1 - d) ** 1.8 * .95 + .05)[:, None] * (1 + .15 * nz(p, (60, 9, 60), 3, 35))[:, None]; return m
def plug(g, k): m = blue(g, k, 21, 1.35, wear=1.3, rough=.34); su.soot(m, g.P[k], .6 * S(nz(g.P[k], 24, 4, 36), -.5, .7)); return m

# ── the slide ────────────────────────────────────────────────────────────────
WORDS = mk.Canvas(-.48, .48, -.05, .05); mk.text(WORDS, 'SEVEN IS PLENTY', (-.448, -.0185), .0370, w=.0036, unsteady=.6)
for _i in range(7): _x = .120 + _i * .0310 + .0012 * math.sin(_i * 2.7); WORDS.stroke([(_x + .0060 + .0012 * math.sin(_i * 4), .0190 + .002 * math.cos(_i * 3)), (_x - .0030, -.0195 + .002 * math.sin(_i * 5))], .0044, .0028)
RULE = mk.Canvas(-.62, .62, -.012, .012); RULE.stroke([(-.60, 0), (.60, 0)], .0030)
LOT = mk.Canvas(-.30, .30, -.03, .03); mk.text(LOT, 'NORTH 4   0718', (0, 0), .0300, middle=True, w=.0031, seed=21)
MESA = mk.Canvas(-.20, .20, -.055, .055)                                        # the country the stone comes from: two table mountains, a low sun, a road
def _mesa():
    c = MESA; c.stroke([(-.185, -.0300), (.185, -.0300)], .0032, None, 1); c.stroke([(-.158, -.0300), (-.136, .0060), (-.127, .0200), (-.066, .0205), (-.056, .0050), (-.030, -.0300)], .0036); c.stroke([(.052, -.0300), (.068, -.0010), (.074, .0110), (.112, .0112), (.120, -.0020), (.140, -.0300)], .0036)
    for x, z in ((-.112, -.004), (-.095, .001), (-.080, -.006)): c.stroke([(x, z + .014), (x - .004, z - .010)], .0026, .0016)
    for x, z in ((.086, -.006), (.102, -.010)): c.stroke([(x, z + .010), (x - .003, z - .010)], .0026, .0016)
    t = np.linspace(0, math.pi, 22); s = A((.010, -.0300)); c.stroke(s + np.c_[.0235 * np.cos(t), .0235 * np.sin(t)], .0034)
    for a in np.radians((22, 56, 90, 124, 158)): e = A((math.cos(a), math.sin(a))); c.stroke([s + e * .0320, s + e * .0480], .0036, .0014)
    c.stroke([(-.120, -.0415), (-.030, -.0405)], .0028, .0014); c.stroke([(-.005, -.0420), (.095, -.0412)], .0028, .0014)
_mesa()
def slide(g, k):
    p, n = g.P[k], g.N[k]; m = brushed(g, k, 5, 1.0, holster=1.0); x, h = xh(p)
    for q in (1, -1): su.engrave(m, g, k, on(RULE, mk.flat((q * W(SW), Y(112), Z(-25.4)), (q, 0, 0)))(g, k), .0016, .10)                              # a line along its lower edge
    su.engrave(m, g, k, on(WORDS, mk.flat((-W(SW), Y(112), Z(-16.2)), LEFT))(g, k), .0026, .20); su.engrave(m, g, k, on(MESA, mk.flat((W(SW), Y(72), Z(-15.6)), RIGHT))(g, k), .0024, .18); su.engrave(m, g, k, on(LOT, mk.flat((W(SW), Y(152), Z(-16.4)), RIGHT))(g, k), .0020, .16)
    back = S(-n[:, 1], .85, .95) * S(x, 240, 242); lines(m, p[:, 2], back, .0098, .0014, .50)                                                                    # its back: cut across, so that it does not shine in the eye
    top = S(n[:, 2], .90, .97) * S(x, 199, 200.5) * (1 - S(x, 217, 218)); lines(m, p[:, 0], top * S(W(7.4) - np.abs(p[:, 0]), 0, .002), .0086, .0012, .42)       # and lengthwise before the notch
    for q in (1, -1):
        d = np.hypot(p[:, 1] - Y(226.6), p[:, 2] - Z(-17.6)); w = S(q * n[:, 0], .8, .95); a, r = S(.0128 - d, 0, .0024) * w, S(.0100 - d, 0, .0022) * w; m.h -= (.0016 * a).astype(f32); m.c = mix(m.c, su.DIRT, .85 * a); r = r * (1 - .55 * S(nz(p, 60, 3, 41 + q), .1, .8)); m.c = mix(m.c, (.46, .032, .020), r); m.m *= 1 - r; m.r = mix(m.r, .5, r)       # the red dot under the lever
    s = np.exp(-((x - 152) / 9) ** 2) * S(h, -9, 0) * .35; su.soot(m, p, s * S(nz(p, 19, 4, 42), -.3, .8)); return m
def port(g, k): m = brushed(g, k, 27, .82, stain=1.3, dirt=.9); p = g.P[k]; x, h = xh(p); su.soot(m, p, .75 * np.exp(-np.clip(x - 149, 0, 99) / 14) * S(nz(p, 17, 4, 43), -.6, .7)); return m
def serr(g, k): return brushed(g, k, 29, .92, along=(0, .29, 1), dirt=1.1, edge=1.25)
def bolt(g, k):
    """The one thing on it that is polished: rings of long turning, black from the powder in front."""
    p, n = g.P[k], g.N[k]; x, h = xh(p); r = np.hypot(p[:, 0], p[:, 2] - BORE); a = np.arctan2(p[:, 2] - BORE, p[:, 0]); m = su.bright(g, k, 31, 1.16, 1.0, .7, 18, (0, 1, 0), .35); t = nz(V(p[:, 1] * 170, a * .6, 0), 1, 2, 44); m.c *= (1 + .13 * t)[:, None]; m.r = np.clip(m.r + .05 + .05 * t, .16, 1).astype(f32)
    w = S(np.cos(a - 1.0 - (x - 184) * .055), .86, .97) * S(x, 162, 166); m.c = mix(m.c, m.c * [.62, .60, .58], .55 * w); su.soot(m, p, .62 * np.exp(-np.clip(x - 151, 0, 99) / 8.5) * S(nz(p, 24, 4, 45) + .3, -.4, .9)); return m
def piston(g, k): p = g.P[k]; x, h = xh(p); m = su.bright(g, k, 33, .8, stain=.8); su.soot(m, p, (.25 + .6 * S(-x, -20, -10)) * S(nz(p, (20, 7, 20), 4, 46), -.4, .8)); return m

# ── the frame ────────────────────────────────────────────────────────────────
FNUM = mk.Canvas(-.20, .20, -.03, .03); mk.text(FNUM, 'D 4471', (0, 0), .0290, middle=True, w=.0030, seed=31)
SMITH = mk.Canvas(-.06, .06, -.04, .04); SMITH.stroke([(-.022, -.016), (0, .020), (.022, -.016)], .0032); SMITH.stroke([(-.030, -.0205), (.030, -.0205)], .0030); SMITH.dot((0, -.004), .0042)          # the mark of whoever fitted the grips
def frame(g, k):
    p, n = g.P[k], g.N[k]; m = brushed(g, k, 41, .80, fine=.45, rough=.42, stain=1.15, dirt=.75, holster=.5, scratches=32); f1, _, id_ = su.cells(p, 250, 47); m.c *= (1 + .10 * (id_ - .5))[:, None]; m.h += (.00010 * (id_ - .5)).astype(f32)
    su.engrave(m, g, k, on(FNUM, mk.flat((W(FW), Y(125), Z(-37.0)), RIGHT))(g, k), .0020, .16); su.engrave(m, g, k, on(SMITH, mk.flat((-W(FW), Y(239.4), Z(-43.6)), LEFT))(g, k), .0018, .14); return m
def guard(g, k):
    p, n = g.P[k], g.N[k]; m = brushed(g, k, 43, .84, along=(0, .8, -.4), fine=.5, rough=.38, dirt=.6, edge=1.1); x, h = xh(p); w = S(n[:, 1], .45, .65) * S(-h, 54, 57) * (1 - S(-h, 72, 74)) * S(W(5.4) - np.abs(p[:, 0]), 0, .002); lines(m, p[:, 2], w, .0100, .0014, .45); return m
def framein(g, k): m = brushed(g, k, 45, .70, stain=1.4, dirt=1.0, rough=.36, scratches=60); return m
def spring(g, k):
    """A long spring on its rod, seen when the slide is back."""
    p = g.P[k]; c = np.where(p[:, 0] > 0, W(5.6), -W(5.6)); a = np.arctan2(p[:, 2] - Z(-24.6), p[:, 0] - c); t = su.frac(p[:, 1] / .0150 + a / (2 * math.pi)); w = np.abs(t - .5) * 2; on_ = S(1 - w, .25, .55); m = su.Mat(len(p), (.030, .029, .028), .9, .5); m.c = mix(m.c, A((.255, .245, .225)) * (.8 + .5 * S(1 - w, .5, 1))[:, None], on_); m.r = mix(m.r, .30, on_); m.h += (.0026 * np.sqrt(np.clip(1 - w ** 2, 0, 1))).astype(f32); su.grime(m, g, k, p, .5); return m
def control(g, k):
    p, n = g.P[k], g.N[k]; m = blue(g, k, 51, 1.05, wear=1.25, rough=.33, dirt=.6); x, h = xh(p); w = S(np.abs(p[:, 0]), W(SW + 3.0), W(SW + 3.2)) * S(np.abs(n[:, 0]), .85, .95) * S(x, 222.6, 223.2) * (1 - S(x, 228.4, 229.0)); lines(m, p[:, 1] + .3 * p[:, 2], w, .0088, .0018, .55); return m          # the wing of the safety is cut for the thumb
def button(g, k):
    p, n = g.P[k], g.N[k]; m = blue(g, k, 53, 1.0, wear=1.3, rough=.34); q = su.checker(p[:, 1], p[:, 2], .0100, 45, .72); w = S(np.abs(n[:, 0]), .9, .97); m.h -= (.0018 * (1 - q) * w).astype(f32); m.c *= (1 - .6 * (1 - S(q, .05, .6)) * w)[:, None]; m.c = mix(m.c, STEEL * .8, .45 * S(q, .75, 1) * w); return m
def hammer(g, k):
    p, n = g.P[k], g.N[k]; m = blue(g, k, 55, 1.2, along=(0, -.3, 1), wear=1.1, rough=.36); x, h = xh(p); w = S(n[:, 2], .55, .75) * S(x, 251, 253) * S(h, 2, 3.5); lines(m, p[:, 1], w, .0090, .0020, .55); f = S(n[:, 1], .85, .95) * S(h, -5, -3); m.c = mix(m.c, STEEL * .9, .75 * f); return m
def trigger(g, k):
    p, n = g.P[k], g.N[k]; m = blue(g, k, 57, 1.0, along=(0, 0, 1), wear=1.3, rough=.30); w = S(n[:, 1], .5, .7) * S(W(3.4) - np.abs(p[:, 0]), 0, .002); lines(m, p[:, 0] + .0037, w, .0074, .0013, .5); m.c = mix(m.c, (.27, .265, .255), .42 * w * S(nz(p, 16, 3, 58), -.4, .7)); m.r = mix(m.r, .24, .5 * w); return m

# ── the walnut ───────────────────────────────────────────────────────────────
GM = (Y(231), Z(-100))          # its grain and its checkering follow the hand; the middle of the carved field
_v = A((0, gun.LEAN, 1.0)); UPW = _v / np.linalg.norm(_v)
def _edges(h):
    """Front and back edge of the wood at a height, in millimeters."""
    f, b = zip(*[(r[0], r[1]) for r in gun.RINGS]); f, b = A(f)[::-1], A(b)[::-1]; return np.interp(h, f[:, 1], f[:, 0]), np.interp(h, b[:, 1], b[:, 0])
def _uv(q, x, h): """What mk.flat below makes of a place given in millimeters."""; d = A((q * .1, Y(x), Z(h))) - A((q * .1, *GM)); n = A((q, 0, 0)); b = UPW; a = np.cross(b, n); return float(d @ a), float(d @ b)
def _panel(q):
    """The carved field: its sides follow the wood, its upper and lower edge run to a low point in the middle."""
    f = [_uv(q, _edges(h)[0] + 7.6, h) for h in np.linspace(-124.0, -80.0, 24)]; b = [_uv(q, _edges(h)[1] - 7.2, h) for h in np.linspace(-78.0, -124.0, 24)]; t = np.linspace(0, 1, 9)[1:-1]; arch = lambda P0, P1, up: [tuple(A(P0) * (1 - s) + A(P1) * s + (0, up * (1 - abs(2 * s - 1) ** 1.6))) for s in t]
    return A(f + arch(f[-1], b[0], .034) + b + arch(b[-1], f[0], -.022))
PANEL = {q: _panel(q) for q in (1, -1)}
FOOT, SPLIT, KEY = _uv(1, 238.0, -139.0), [_uv(1, *q) for q in ((238.0, -140), (238.8, -134), (237.2, -128), (238.2, -122.5), (235.8, -116), (236.4, -110), (234.2, -104), (234.0, -99.5))], _uv(1, 237.4, -117.5)
CRACK = mk.Canvas(-.30, .30, -.30, .30); _c = mk.cr(SPLIT, False, 10); CRACK.stroke(_c + np.c_[.0012 * np.sin(np.arange(len(_c)) * 1.9), 0 * _c[:, 0]], .0058, .0022)
BOW = A([(-.041, .0185), (0, .0065), (.041, .0185), (.041, -.0185), (0, -.0065), (-.041, -.0185)]) + A(KEY)
def wood(g, k):
    p, n = g.P[k], g.N[k]; m = su.walnut(g, k, 14, tuple(UPW), 1.15, .45, 30); m.c *= 1.10; hd = np.clip(su.hand(g, k) * (.8 + .4 * nz(p, 8, 3, 91)), 0, 1)
    for q in (1, -1):
        i = np.flatnonzero(p[:, 0] * q > 0)
        if not len(i): continue
        P = p[i].astype(float); u, v, w = mk.flat((q * .1, *GM), (q, 0, 0), UPW, depth=.12, facing=.28)(P, n[i].astype(float)); f = mk.field(PANEL[q], u, v)
        if q > 0: key = mk.field(BOW, u, v); f = np.minimum(f, -key - .0065)          # the checkering stops round the key
        area = S(f, .0030, .0046) * w; c = su.checker(u, v, .0130, 31, .74); keep = 1 - .55 * S(hd[i], .55, 1) * (.7 + .5 * nz(p[i], 12, 3, 92))
        m.h[i] -= (.0030 * (1 - c) * area * np.clip(keep, .3, 1)).astype(f32); m.c[i] *= (1 - .60 * (1 - S(c, .05, .62)) * area)[:, None]; m.c[i] = mix(m.c[i], (.215, .110, .050), .26 * S(c, .82, 1) * area * keep)
        b = np.clip(1 - np.abs(f) / .0036, 0, 1) * w; d = S(b, .10, .60); m.h[i] -= (.0030 * b).astype(f32); m.c[i] = mix(m.c[i], (.0105, .0058, .0030), .88 * d); m.r[i] = mix(m.r[i], .72, d)
        if q > 0:
            r = CRACK.at(u, v) * w * (1 - S(key, -.001, .001)); d = S(r, .12, .6); m.h[i] -= (.0050 * r).astype(f32); m.c[i] = mix(m.c[i], (.0085, .0050, .0030), .95 * d); m.r[i] = mix(m.r[i], .8, d)
            a = S(key, -.0006, .0012) * w; e = np.clip(1 - np.abs(key) / .0028, 0, 1) * w; pale, _, _ = su.grain(u.astype(f32), P[:, 0].astype(f32), v.astype(f32), 71, tones=[(0.0, (.17, .082, .030)), (.4, (.35, .200, .085)), (.8, (.47, .300, .145)), (1.05, (.56, .385, .205))]); pale = pale * (1 - .28 * S(hd[i], .3, 1))[:, None]; m.c[i] = mix(m.c[i], pale, a); m.r[i] = mix(m.r[i], .40, a); m.h[i] = mix(m.h[i], .0004, a); m.c[i] = mix(m.c[i], (.012, .007, .004), .85 * S(e, .2, .8)); m.h[i] -= (.0016 * e).astype(f32)
    s = (1 - S(np.abs(p[:, 0]), .0012, .0042)) * S(np.abs(n[:, 1]), .35, .6); m.c = mix(m.c, (.0105, .0060, .0035), .90 * s); m.h -= (.0024 * s).astype(f32); m.r = mix(m.r, .75, s); return m          # where the two halves meet
def stone(g, k):
    """Turquoise: blue going to green, brown veins like a dried-out river bed."""
    p = g.P[k]; c = p + .010 * np.stack([nz(p, 24, 2, 61 + i) for i in range(3)], 1).astype(f32); f1, f2, id_ = su.cells(c, 62, 62); vein = 1 - S(f2 - f1, .02, .13); vein *= S(nz(p, 38, 3, 65), -.35, .30); cl = nz(p, 26, 3, 66); m = su.Mat(len(p), (.018, .300, .300), 0.0, .20); m.c = mix(A((.010, .235, .285)), A((.040, .370, .290)), .5 + .55 * cl + .35 * (id_ - .5)); m.c = mix(m.c, (.060, .034, .016), .88 * vein); m.r += (.18 * vein).astype(f32); m.h -= (.0006 * vein).astype(f32); q = np.clip((.80 - g.ao2[k]) * 1.4, 0, 1); m.c = mix(m.c, (.02, .02, .015), .6 * q); return m
def silver(g, k):
    p, n = g.P[k], g.N[k]; m = su.bright(g, k, 67, 1.35, 1.1, 1.0, 16, stain=.15); c = A((0, Y(gun.STONE[0]), Z(gun.STONE[1]))); a = np.arctan2(p[:, 2] - c[2], p[:, 1] - c[1]); r = np.hypot(p[:, 2] - c[2], p[:, 1] - c[1]); w = S(-n[:, 0], .4, .7) * S(r, W(gun.STONE[2] + .2), W(gun.STONE[2] + .4)); b = 1 - S(np.abs(su.frac(a * 24 / (2 * math.pi)) - .5), .28, .46); m.h += (.0010 * b * w).astype(f32); m.c *= (1 - .55 * (1 - b) * w)[:, None]; return m

# ── the magazine and the small things ────────────────────────────────────────
SEVEN = mk.Canvas(-.09, .09, -.09, .09); mk.text(SEVEN, '7', (0, 0), .100, 'brush', middle=True, seed=3)
def mag(g, k):
    p, n = g.P[k], g.N[k]; m = blue(g, k, 71, 1.25, along=tuple(UPW), wear=1.0, rough=.37, scratches=46); w = S(np.abs(n[:, 0]), .75, .92); x, h = xh(p)
    for i in range(7): hh = -36.0 - i * 14.2; d = np.hypot(p[:, 1] - Y(gun.MC(hh) + 6.5), p[:, 2] - Z(hh)); o, b = S(.0145 - d, 0, .0022) * w, S(.0118 - d, 0, .0030) * w; m.c = mix(m.c, (.010, .009, .008), o); m.c = mix(m.c, A((.52, .335, .120)) * (.30 + .70 * S(d, .0005, .0105))[:, None], b); m.h -= (.0030 * o).astype(f32); m.r = mix(m.r, .30, o)          # small round windows, brass behind them
    return m
def magfoot(g, k):
    p, n = g.P[k], g.N[k]; m = blue(g, k, 73, .95, wear=1.35, rough=.42, dirt=.7); su.paint_on(m, g, k, on(SEVEN, mk.flat((0, Y(233), Z(-145.4)), DOWN, (0, 1, 0), depth=.03))(g, k), (.70, .69, .63), .30); return m
def case(g, k):
    p, n = g.P[k], g.N[k]; return su.brass(g, k, 75, .85, .5)
def bead(g, k): m = su.brass(g, k, 77, 1.1, .3, .6); m.c = mix(m.c, (.90, .56, .15), .75); m.m[:] = .35; m.r[:] = .30; return m          # half gold, half enamel: the eye has to find it in the dark too
def dot(g, k): p = g.P[k]; m = su.Mat(len(p), (.74, .73, .66), 0.0, .5); m.c *= (1 + .06 * nz(p, 60, 2, 78))[:, None]; return m
def sight(g, k):
    p, n = g.P[k], g.N[k]; m = blue(g, k, 79, .72, wear=.9, rough=.50); x, h = xh(p); w = S(-n[:, 1], .7, .85); lines(m, p[:, 2], w, .0084, .0010, .35); m.r = mix(m.r, .66, .8 * w); return m          # what the eye looks at is dull and cut across

su.BASE['blued'] = (.032, .035, .043, 1, .36)
steel = lambda s, l=.62: (lambda g, k: su.bright(g, k, s, l, 1.0, .8, 20))
LOOKS = dict(slide=slide, serr=serr, port=port, cut=L('bright', seed=35, light=.7), stop=lambda g, k: brushed(g, k, 37, 1.12, along=(0, 0, 1), stain=.6, dirt=.9), slidein=inside, bolt=bolt, extractor=lambda g, k: blue(g, k, 39, 1.8, wear=1.3), piston=piston,
             barrel=barrel, barrelin=lambda g, k: blue(g, k, 7, .9, dirt=.8, wear=.8), rail=rail, muzzle=muzzle, crown=crown, breechring=ringed, plug=plug, bore=bore, chamber=chamber, cylin=L('dark', light=1.6), sight=sight, bead=bead, dot=dot,
             frame=frame, framein=framein, guard=guard, well=inside, slotin=inside, spring=spring, control=control, button=button, ring=lambda g, k: blue(g, k, 59, 1.35, wear=1.3), pin=lambda g, k: blue(g, k, 63, 1.5, wear=1.5, rough=.32), screw=lambda g, k: blue(g, k, 65, 1.3, wear=1.5, rough=.32),
             hammer=hammer, trigger=trigger, wood=wood, woodfoot=L('walnut', along=tuple(UPW), seed=19, wear=1.2), gripscrew=lambda g, k: blue(g, k, 68, 1.4, wear=1.5, rough=.30), washer=lambda g, k: brushed(g, k, 69, .9, dirt=1.0), silver=silver, stone=stone, mag=mag, maginside=inside, magfoot=magfoot, case=case, bullet=L('copper', seed=76, polish=.85, dirt=.4))
S_, D, K = (.42, .41, .39, 1, .34), (.035, .037, .042, 1, .35), (.02, .02, .022, 1, .4)          # the plain colors for looking at the shape alone
FLAT = {**{q: S_ for q in 'slide frame serr guard stop framein'.split()}, **{q: D for q in 'barrel barrelin rail muzzle crown breechring plug'.split()}, **{q: K for q in 'sight control button ring hammer trigger screw pin gripscrew washer spring slidein slotin well chamber bore cylin cut maginside mag magfoot'.split()},
        'bolt': (.6, .6, .58, 1, .25), 'piston': (.5, .5, .48, 1, .3), 'port': (.35, .35, .33, 1, .35), 'extractor': (.25, .25, .24, 1, .3), 'silver': (.6, .6, .58, 1, .3), 'stone': (.03, .33, .33, 0, .25), 'wood': (.16, .07, .03, 0, .45), 'woodfoot': (.12, .05, .025, 0, .5), 'dot': (.8, .8, .75, 0, .5), 'bead': (.7, .45, .15, 1, .3), 'case': (.6, .4, .15, 1, .3), 'bullet': (.55, .25, .13, 1, .3)}
