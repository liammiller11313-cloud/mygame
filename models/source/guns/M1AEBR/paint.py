"""paint.py: what every part of the M1A EBR is made of. Shared: belt.steel, far.sockets ... Colours linear, heights in studs.

The colours are the owner's own (ref/M1AEBR_color_side.png): a chassis and its rails in worn pale sand, black in every recess, black covers, grip, cheek piece and butt, a dark magazine with pale edges, the old receiver violet-black, barrel and gas cylinder in dark steel."""
import math, numpy as np, surface as su, marks as mk, belt, far, gun
from belt import dark, L, A, S, V, nz, mix, edgy, sooty, dusty, rubbed, grooves, seams, run_marks, calm, rgb, UP, DOWN, FRONT, BACK, RIGHT, LEFT
from far import sockets
from gun import Y, Z, P, B, CW, RW, MUZ
f32 = np.float32
SAND, PALE, STAIN, BROWN = rgb(148, 134, 121), rgb(204, 194, 180), rgb(92, 83, 76), rgb(112, 90, 74)
IRON, STEEL, MAGC, BLACK, GRIPC = rgb(52, 48, 53), rgb(66, 64, 66), rgb(82, 75, 74), rgb(42, 40, 40), rgb(66, 60, 63)
WHITE = (.55, .52, .46)
HANDS = [((0, 0, 0), .20), ((0, Y(870), Z(150)), .30), ((0, Y(200), Z(72)), .22), ((RW + .12, Y(673), Z(130)), .06), ((.12, Y(544), Z(69)), .06), ((-.12, Y(544), Z(69)), .06)]

# ── worn sand ────────────────────────────────────────────────────────────────
def sand(seed, light=1.0, wear=1.0, then=(), along=FRONT):
    """Aluminum with a thin sand coat that years have rubbed: gray stains in it, long fine scratches, every edge pale, every corner black."""
    then = [then] if callable(then) else list(then)
    def f(g, k):
        p, n = g.P[k], g.N[k]; m = su.Mat(len(p), tuple(q * 1.22 for q in SAND), .16, .56); a, x, h = su.frame_of(p, along); cl, f1 = nz(p, 4.5, 4, seed), nz(p, 40, 3, seed + 1); st = nz(V(a * 5, x * 34, h * 34), 1, 4, seed + 2)
        m.c = m.c * light * (1 + .10 * cl + .05 * f1)[:, None]; m.c = mix(m.c, STAIN, .62 * S(nz(p, (6, 3.4, 6), 4, seed + 3) + .30 * st, .02, .85) * wear); m.c = mix(m.c, BROWN, .30 * S(nz(p, 7.5, 4, seed + 4), .28, .95)); m.c = mix(m.c, PALE, .34 * S(st + .4 * cl, .28, 1.0) * wear); m.r += (.05 * cl + .03 * f1).astype(f32); m.h += (.00012 * f1 - .00012 * st).astype(f32)
        # years of dirt drawn along it, darker toward every corner; the coat worn thin in long pale strokes
        gr = S(nz(V(a * 1.6, x * 15, h * 15), 1, 4, seed + 12) + .75 * nz(p, (9, 4, 9), 4, seed + 13) + 1.1 * (.90 - g.ao2[k]), .12, .95) * wear; m.c = mix(m.c, A(STAIN) * .62, .62 * gr); m.r += (.06 * gr).astype(f32); bl = S(nz(V(a * 3, x * 60, h * 60), 1, 3, seed + 14), .42, .85) * S(nz(p, 3.4, 3, seed + 15), -.15, .5) * wear; m.c = mix(m.c, A(PALE) * 1.05, .50 * bl)
        su.rub(m, g, k, su.hand(g, k), A(STAIN) * 1.1, .42, .55); su.line_wear(m, g, k, seed + 7, 70, A(PALE) * 1.15, .70, (.02, .16), along); su.line_wear(m, g, k, seed + 8, 18, A(STAIN) * .5, .5, (.02, .10), along)
        v = nz(p, 24, 4, seed + 5); fl = S(nz(p, 46, 3, seed + 6) + 1.3 * g.halo[k], .98, 1.22); e = np.maximum(S(g.edge[k] * (1 + .5 * v), .10, .42) * (.60 + .40 * S(nz(p, 6, 3, seed + 9), -.5, .3)), .55 * fl) * S(g.ao2[k], .34, .62) * wear; ln = S(g.halo[k], .10, .45) * (1 - S(g.edge[k], .05, .25)) * wear; m.c = m.c * (1 - .34 * ln)[:, None]; m.c = mix(m.c, A(PALE) * 1.18, .95 * e); m.m = mix(m.m, .55, e); m.r = mix(m.r, .40, .8 * e)
        d = np.clip((.86 - g.ao[k]) * 1.25 + (.88 - g.ao2[k]) * 1.25 + .16 * nz(p, 24, 4, seed + 10), 0, 1); m.c = mix(m.c, (.012, .011, .010), .88 * d); m.r = mix(m.r, .75, .7 * d); m.m *= 1 - .6 * d
        [q(m, g, k) for q in then]; return m
    f.colour = SAND; return f
def dimples(spots, r, face=0, deep=.012):
    """Round holes in a flank that are too small to be cut: black, with a rubbed rim. spots: (y, z), on both sides."""
    ax = [i for i in range(3) if i != face]
    def f(m, g, k):
        p, n = g.P[k], np.abs(g.N[k][:, face]) > .7; d = np.min([np.hypot(p[:, ax[0]] - a, p[:, ax[1]] - b) for a, b in spots], 0); w = (1 - S(d, r * .82, r)) * n; rim = np.clip(1 - np.abs(d - r * 1.16) / (r * .26), 0, 1) * n; m.c = mix(m.c, A(PALE) * 1.1, .75 * rim); m.h -= (deep * w).astype(f32); m.c = mix(m.c, (.006, .006, .006), .95 * w); m.r = mix(m.r, .85, w); m.m *= 1 - w
    return f
def frames(pairs, half=.0036, face=0): 
    """Pale rubbed ridges along a flank."""
    ax = [i for i in range(3) if i != face]
    def f(m, g, k):
        p = g.P[k][:, ax]; w = np.zeros(len(p), f32)
        for a, b in pairs: a, b = A(a), A(b); d = b - a; t = np.clip(((p - a) @ d) / (d @ d), 0, 1); w = np.maximum(w, 1 - S(np.linalg.norm(p - a - t[:, None] * d, axis=1), half * .5, half * 1.3))
        w = w * (np.abs(g.N[k][:, face]) > .55) * (.30 + .70 * S(nz(g.P[k], 20, 4, 61) + .5 * nz(g.P[k], 70, 2, 62), -.35, .45)); m.c = mix(m.c, A(PALE) * 1.1, .85 * w); m.h += (.0016 * w).astype(f32)
    return f
def words(t, where, size, filled=None, long=.4, deep=.0022, worn=.4): c = mk.Canvas(-long, long, -.05, .05); mk.text(c, t, (0, 0), size, middle=True, w=size * .125, unsteady=.35); return mk.cut(c, where, deep, .10, filled, worn)
HOLES = P(*[(x, 147.5) for x in (620, 641, 661, 679, 699, 717)])
SEAMS = [P((526, 126), (734, 126)), P((472, 165), (600, 165))]
chassis = sand(101, .93, 1.1, then=[dimples(HOLES, .0165), seams(SEAMS, .0030, .0035), frames([P((527, 123), (734, 123))]), words('7.62 MM', mk.flat((-CW, Y(700), Z(134)), LEFT, depth=.02), .034), words('104 882', mk.flat((-CW, Y(588), Z(157)), LEFT, depth=.02), .034)])
def slots(spots, half, r, face=0):
    """Long holes too small to be cut, on a leaning face: black, with a rubbed rim. spots: (y, z), on both sides."""
    def f(m, g, k):
        p = g.P[k]; n = np.abs(g.N[k][:, face]) > .5; d = np.min([np.hypot(np.maximum(np.abs(p[:, 1] - a) - half, 0), (p[:, 2] - b) * 1.35) for a, b in spots], 0); w = (1 - S(d, r * .80, r)) * n; rim = np.clip(1 - np.abs(d - r * 1.2) / (r * .30), 0, 1) * n; m.c = mix(m.c, A(PALE) * 1.1, .8 * rim); m.h -= (.012 * w).astype(f32); m.c = mix(m.c, (.006, .006, .006), .95 * w); m.r = mix(m.r, .85, w); m.m *= 1 - w
    return f
guard = sand(111, .86, 1.15, then=[slots([(Y(x), Z(141.5)) for x in (1014, 1040, 1066, 1092)], .030, .0170), frames([P((966, 93), (1118, 93)), P((1118, 93), (1118, 131)), P((1000, 131.5), (1118, 131.5)), P((742, 76.5), (1130, 76.5))], .0042), slots([(Y(x), Z(88)) for x in (985, 1060, 1108)], .0, .0110), seams([P((966, 96), (1115, 96))], .0040, .0040), seams([((x, Y(752)), (x, Y(1128))) for x in ()] or [((0, 0), (0, .001))], face=1), sooty(1, Y(1128), Y(1139), .35, 112)])
rails = calm(sand(113, .90, 1.1), .80); rails.colour = SAND
butt = sand(114, .97, then=[frames([P((120, 168), (88, 262)), P((143, 172), (104, 250))])])

# ── black things ─────────────────────────────────────────────────────────────
def plastic(seed, c, rough=.62, then=(), grain=1.0, to=(.085, .080, .076), much=.8):
    then = [then] if callable(then) else list(then)
    def f(g, k):
        m = su.polymer(g, k, seed, c, wear=.9, dirt=.75, grain_=grain, scratches=20); m.r = m.r - np.median(m.r) + rough; belt.scuffed(seed + 3, (.095, .090, .086), .7, rough)(m, g, k); edgy(.16, .55, to, .46, much, seed + 5)(m, g, k); dusty(.40, (.095, .085, .070), seed + 6)(m, g, k); [q(m, g, k) for q in then]; return m
    f.colour = c; return f
def cover_lines(m, g, k):
    """A step along the lower cover, short grooves across the side covers."""
    seams([P((742, 141), (980, 141))], .0038, .0050)(m, g, k); p = g.P[k]; on = (p[:, 2] > Z(118)) * (p[:, 2] < Z(90)) * (np.abs(g.N[k][:, 0]) > .8); t = su.near(p[:, 1] - Y(780), Y(415 + 20)) / Y(415 + 20); w = (1 - S(t, .07, .13)) * on * (p[:, 1] > Y(768)) * (p[:, 1] < Y(934)); m.h -= (.0045 * w).astype(f32); m.c = m.c * (1 - .6 * w)[:, None]
cover = plastic(121, BLACK, .62, then=[cover_lines])
def grip(g, k):
    """Hard rubber with waves over its cheeks, as the original has them, smooth where the fingers lie."""
    p, n = g.P[k], g.N[k]; m = _grip(g, k); a = p[:, 1] * .93 - p[:, 2] * .36; b = p[:, 2] * .93 + p[:, 1] * .36; t = b + .020 * np.sin(a * 34) + .008 * nz(p, 7, 2, 133); w = np.abs(su.frac(t / .0400) - .5) * 2; on = S(np.abs(n[:, 0]), .80, .95) * S(p[:, 2], Z(306), Z(300)) * (1 - S(p[:, 2], Z(204), Z(198))) * (1 - S(p[:, 1] - np.interp(p[:, 2], [Z(306), Z(262), Z(204)], [Y(425), Y(434), Y(450)]), -.03, .02))
    q = S(w, .25, .85); m.h += (.0045 * (q - .5) * on).astype(f32); m.c = m.c * (1 + (.55 * (q - .55)) * on)[:, None]; seams([P((398, 211), (462, 211))], .0034, .004)(m, g, k); return m
_grip = plastic(131, GRIPC, .46, grain=.7); grip.colour = GRIPC
def rubber(g, k):
    """The butt: black rubber, bars across its back, gray where it has stood on the ground."""
    p, n = g.P[k], g.N[k]; m = su.rubber(g, k, 141, (.0150, .0145, .0143), 1.2, 1.0); b = S(-n[:, 1], .70, .88) * S(p[:, 2], Z(284), Z(278)) * (1 - S(p[:, 2], Z(128), Z(122))) * (1 - S(np.abs(p[:, 0]), .050, .056)); t = su.near(p[:, 2], .0420) / .0210; w = (1 - S(t, .22, .42)) * b; m.h -= (.0070 * w).astype(f32); m.c = m.c * (1 - .7 * w)[:, None]; m.c = mix(m.c, (.060, .056, .050), .5 * S(nz(p, 6, 4, 142), .0, .9) * b * (1 - w)); seams([P((58, 124), (58, 286))], .0040, .0050)(m, g, k); return m
rubber.colour = (.015, .015, .015)
def cheek(g, k):
    p, n = g.P[k], g.N[k]; m = _cheek(g, k); w = S(p[:, 1], Y(284), Y(290)) * S(-n[:, 2], .15, .45); m.c = mix(m.c, (.007, .007, .007), .85 * w); m.r = mix(m.r, .85, w); grooves(1, [Y(140), Y(196), Y(250)], .0030, .0016, .25)(m, g, k); return m
_cheek = plastic(151, rgb(60, 57, 53), .60, grain=1.6); cheek.colour = rgb(52, 50, 47)

# ── steel ────────────────────────────────────────────────────────────────────
def even(spread=.55):
    """The clouds of the steel calmed, its fine grain left."""
    def f(m, g, k): mid = np.maximum(np.median(m.c, 0), 1e-4); m.c = np.clip(mid * (1 + (m.c / mid - 1) * spread), .002, 1).astype(f32); m.c *= (1 + .10 * nz(g.P[k], 48, 3, 65))[:, None]
    return f
def iron(seed, c=IRON, rough=.42, wear=1.0, then=(), **kw): return dark(seed, c, rough, wear, then=[even(), *([then] if callable(then) else then)], **{**dict(matte=.45, plum=.40, rusty=.24, to=(.170, .162, .160), metal=.80, scratches=24), **kw})
E = lambda seed, much=.85, to=(.36, .34, .32): edgy(.16, .52, to, .34, much, seed)
SOCK = [((s * (CW + .010), Y(x), Z(y)), (s, 0, 0), r, 'hex', 20 * s) for s in (1, -1) for x, y, r in ((391, 150, .030), (445, 150, .030), (531, 149, .036))] + [((s * .064, *P(q)[0]), (s, 0, 0), r, 'hex', 12) for s in (1, -1) for q, r in (((90, 142), .040), ((123, 146), .032))]
bigscrew = sand(161, 1.05, then=[sockets(SOCK)])
SLOTS = [((s * (.134 + .005), Y(544), Z(69)), (s, 0, 0), .024, 'slot', 35 * s) for s in (1, -1)] + [((0, Y(1285.3), Z(69.5)), BACK, .013, 'slot', 10)]
receiver = iron(171, then=[E(172, .95), dusty(.35, seed=173), rubbed((RW, Y(560), Z(100)), (.03, .50, .03), much=.18, seed=174), words('M14', mk.flat((-RW, Y(520), Z(100)), LEFT, depth=.03), .044, (.17, .16, .155))])
wall = iron(175, rgb(102, 106, 94), .46, then=[E(176, .9)], plum=.1); clip = iron(177, rgb(88, 88, 78), .48, then=[E(178, .95)], plum=.15)
bolt = dark(181, rgb(146, 146, 134), .34, 1.0, then=[E(182, .7, (.55, .54, .50)), run_marks(1, Y(560), Y(700), UP, .4, 183)], matte=.15, plum=.08, rusty=.10, to=(.42, .415, .40), metal=.95, scratches=30)
oprod = iron(185, rgb(70, 67, 68), .36, 1.1, then=[E(186, 1.0, (.42, .40, .375)), run_marks(1, Y(650), Y(740), RIGHT, .10, 187)], to=(.28, .27, .26)); handle = iron(188, rgb(104, 98, 92), .33, 1.2, then=[E(189, 1.0, (.52, .50, .46)), rubbed((RW + .124, Y(673), Z(130)), (.05, .05, .08), (.44, .42, .39), .8, .26, 190)], to=(.36, .35, .33))
def mag(g, k):
    p, n = g.P[k], g.N[k]; m = _mag(g, k); f = (p[:, 1] > Y(721)) * 1.0; m.c = mix(m.c, m.c * A((.88, .98, .85)), f); return m
_ribs = [q for x in (625, 685, 717.7) for q in [P((x, 168), (x, 305))]]
_mag = iron(191, MAGC, .48, 1.0, then=[frames(_ribs, .0062), E(192, 1.0, tuple(A(PALE) * .9)), belt.welds([(Y(655), Z(y)) for y in (176, 296)], .012), rubbed((.07, Y(655), Z(230)), (.03, .16, .22), (.115, .108, .104), .5, .42, 193), dusty(.35, seed=194), sockets([])], plum=.25, metal=.6, to=(.16, .15, .145)); mag.colour = MAGC
barrel = iron(201, STEEL, .38, then=[E(202, .6), sooty(1, Y(1255), Y(1300), .35)], plum=.2, scratches=36); gastube = iron(203, rgb(58, 57, 60), .40, then=[E(204, .7)]); gasblock = iron(205, rgb(60, 58, 58), .44, then=[E(206, 1.0)])
hider = iron(207, rgb(124, 114, 108), .40, 1.0, then=[E(208, .9, (.50, .47, .44)), sooty(1, Y(1345), Y(1372), .45)], plum=.10, to=(.30, .285, .27))
def crown(g, k): m = su.cutout(g, k, 209); su.soot(m, g.P[k], .22 + .3 * nz(g.P[k], 22, 3, 210)); return m
olive = iron(211, rgb(104, 102, 76), .62, 1.1, then=[E(212, .9, (.36, .35, .26))], plum=.05, rusty=.3, metal=.35)
def post(g, k): m = olive(g, k); t = S(g.P[k][:, 2], gun.AIM - .045, gun.AIM - .020); m.c = mix(m.c, (.50, .49, .44), .75 * t); return m
post.colour = rgb(104, 102, 74)
warm = lambda seed, light=1.0, then=(): iron(seed, tuple(q * light for q in rgb(124, 110, 102)), .44, 1.1, then=[E(seed + 1, 1.0, (.40, .36, .33)), *then], plum=.2, rusty=.45, to=(.24, .215, .20))
def knob(g, k):
    """Knurled round its rim, a white scale of clicks on its face."""
    m = _knob(g, k); p, n = g.P[k], g.N[k]; a = np.arctan2(p[:, 2] - Z(69), p[:, 1] - Y(544)); r = np.hypot(p[:, 2] - Z(69), p[:, 1] - Y(544)); on = (np.abs(n[:, 0]) < .5) * S(r, .058, .064); t = np.abs(su.frac(a / (2 * np.pi) * 34) - .5) * 2; w = (1 - S(t, .22, .55)) * on; m.h -= (.0032 * w).astype(f32); m.c = m.c * (1 - .6 * w)[:, None]; m.c = mix(m.c, (.36, .33, .30), .4 * S(t, .75, .95) * on)
    f = (np.abs(n[:, 0]) > .8) * S(r, .044, .046) * (1 - S(r, .055, .057)); q = (1 - S(np.abs(su.frac(a / (2 * np.pi) * 16) - .5) * 2, .16, .28)) * f; m.c = mix(m.c, WHITE, .8 * q); return m
_knob = warm(221, .95); knob.colour = rgb(100, 86, 80)
brass = belt.case_paint(231, .418, Y(628))
LOOKS = dict(chassis=chassis, toprail=rails, hook=sand(102, .95), well=L('dark'), groove=L('dark'), bigscrew=bigscrew, pin=iron(162, rgb(74, 70, 70), .38, then=E(163)), receiver=receiver, raceway=iron(179, rgb(64, 62, 64), .40, plum=.2), wall=wall, clip=clip, lever=iron(195, rgb(50, 48, 50), .42, then=E(196)), tguard=iron(197, rgb(66, 62, 62), .38, 1.1, then=[E(198, 1.0), rubbed((0, Y(520), Z(212)), (.05, .10, .04), much=.6, seed=199)]),
    barrel=barrel, bore=L('bore'), gastube=gastube, band=gasblock, gasblock=gasblock, plugnut=iron(213, rgb(84, 82, 82), .36, then=E(214)), hider=hider, hiderin=L('dark', light=1.4), slotcut=L('dark', light=1.2), crown=crown, fsight=olive, ear=olive, post=post, screw=iron(215, rgb(70, 66, 64), .38, 1.0, then=[sockets(SLOTS)], scratches=0),
    base=warm(223), aperture=warm(225, 1.05), peep=L('dark'), knob=knob, knobneck=warm(227, .8), guard=guard, vent=L('dark', light=1.3), inside=L('dark', light=1.0), rail=rails, siderail=rails, cover=cover, tube=iron(241, rgb(66, 63, 62), .36, 1.0, then=[run_marks(1, Y(150), Y(385), UP, .22, 242), E(243)], plum=.25), shell=sand(115, .98, then=[grooves(1, [Y(209), Y(228)], .0030, .003, .6)]), clamp=sand(116, 1.06), butt=butt, pocket=sand(117, .60, 1.35, then=[frames([P((86, 176), (86, 238)), P((94, 214), (94, 238)), P((86, 238), (94, 238))], .0040)]), holes=L('dark'), cheekpost=dark(244, rgb(150, 146, 140), .30, 1.0), rubber=rubber, cheek=cheek,
    grip=grip, mag=mag, maginside=L('dark', light=1.6), follower=iron(233, rgb(90, 86, 82), .4), magfoot=iron(234, MAGC, .46, then=E(235, 1.0, tuple(A(PALE) * .8))), lips=dark(236, rgb(130, 126, 120), .34, 1.0), case=brass, tip=L('copper', seed=232, polish=.85, dirt=.4), bolt=bolt, oprod=oprod, handle=handle, trigger=dark(237, rgb(120, 114, 108), .34, 1.1, then=E(238), along=UP))
