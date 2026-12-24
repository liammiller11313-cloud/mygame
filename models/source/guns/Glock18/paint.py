"""paint.py: what every part of the Glock18 is made of, and what a holster and hands have done to it."""
import math, numpy as np, surface as su, marks as mk, onehand as oh, pistols
import gun as g_
from surface import S, V, nz, mix, f32
L = su.look; at, Y, Z = g_.at, g_.Y, g_.Z; LEFT, RIGHT, BACK = (-1, 0, 0), (1, 0, 0), (0, -1, 0); K = g_.S
kind, over, blob, coat = oh.kind, oh.over, oh.blob, oh.coat
pic = lambda p: (g_.HX - p[:, 1] / K, g_.HY - p[:, 2] / K)                                 # a place in the pixels of the owner's picture
def place(px, py, x, r, much): return (tuple(at(px, py, x)), r, much)

# ── sand colored polymer ─────────────────────────────────────────────────────
SAND = np.array((.300, .231, .137), f32); PALE = np.array((.430, .350, .235), f32); DIRT = (.060, .044, .026)
field = mk.Canvas(Y(1215), Y(770), Z(745), Z(360), 1900)                                   # the rough patches molded into both sides of the grip
def patch():
    a = [(808, 402), (832, 384), (985, 384), (1008, 398), (1036, 440), (1064, 497), (1098, 556), (1128, 612), (1148, 660), (1157, 706), (1148, 716), (916, 716), (905, 706), (880, 640), (850, 566), (822, 498), (804, 440)]
    return mk.dense([(Y(x), Z(y)) for x, y in a], 160)
IN = patch(); U_, V_ = field.grid(); D_ = mk.field(IN, U_, V_); PIT = .0128
rows = np.round(V_ / (PIT * .866)); q_ = np.hypot(su.frac(U_ / PIT + .5 * (rows % 2)) - .5, (V_ / (PIT * .866) - rows) * .866) * PIT
field.a = (S(D_, .0045, .0065) * (1 - S(q_, .0034, .0058))).astype(np.float32).reshape(field.a.shape); rim = mk.Canvas(Y(1215), Y(770), Z(745), Z(360), 1900); rim.a = (1 - S(np.abs(D_ - .0012), .0016, .0038)).astype(np.float32).reshape(rim.a.shape)
def sand(seed, dirt=.5, wear=1.0, polish=1.0):
    """Molded, with the fine pebble of its mold; paler where it is rubbed, brown where a hand has left its mark and in every corner."""
    def f(g, k):
        p, n = g.P[k], g.N[k]; m = su.Mat(len(p), SAND, 0.0, .66); f1, _, id_ = su.cells(p, 250, seed + 1); peb = S(f1, .12, .75); cloud, big, fine = nz(p, 9, 4, seed), nz(p, 2.6, 3, seed + 2), nz(p, 120, 2, seed + 3)
        hold = np.clip((blob(p, (0, -.055, .02), (.12, .15, .19)) + .8 * blob(p, at(480, 350), (.09, .035, .06)) + .5 * blob(p, at(760, 230), (.12, .10, .04))) * (.75 + .5 * nz(p, 7, 3, seed + 4)), 0, 1) * polish; flat = 1 - .75 * hold
        m.h -= .00026 * peb * flat; m.c *= (1 + .055 * cloud + .05 * big + .045 * fine + .07 * (.5 - peb) * flat)[:, None]; m.r += (.05 * peb * flat - .20 * hold + .03 * cloud).astype(f32)
        m.c = mix(m.c, SAND * [.80, .75, .68], .42 * hold * S(nz(p, 14, 4, seed + 5), -.4, .6)); m.c = mix(m.c, PALE, .30 * S(nz(p, 12, 4, seed + 6) + .9 * g.halo[k], .35, 1.3) * wear)
        e = S(g.edge[k] * (.75 + .5 * nz(p, 30, 3, seed + 9)), .30, .85) * wear; m.c = mix(m.c, PALE, .62 * e); m.r = mix(m.r, .45, .5 * e)
        su.line_wear(m, g, k, seed + 7, 34, (.50, .42, .30), .40, (.012, .07)); su.line_wear(m, g, k, seed + 17, 16, (.13, .098, .058), .45, (.010, .05)); su.grime(m, g, k, p, dirt, DIRT); return m
    return kind(f, 'polymer', tuple(SAND))
def patches(m, g, k):
    """Small raised points in a field with a groove round it; a hand has worn their tops smooth and left dark between them."""
    p = g.P[k]; on = S(np.abs(g.N[k][:, 0]), .86, .97); a = field.at(p[:, 1], p[:, 2]) * on; inner = S(field.at(p[:, 1] + .003, p[:, 2]) + field.at(p[:, 1] - .003, p[:, 2]) + field.at(p[:, 1], p[:, 2] + .003) + a, .05, .5) * on; e = rim.at(p[:, 1], p[:, 2]) * on
    m.h += .0015 * a; m.c *= (1 - .26 * inner * (1 - a))[:, None]; m.c = mix(m.c, PALE * .92, .20 * a * S(nz(p, 10, 3, 71), -.3, .7)); m.r = mix(m.r, .52, .5 * a); m.h -= .0011 * e; m.c *= (1 - .30 * e)[:, None]
def straps(m, g, k):
    """The same points down the front between the fingers and all the way down the back, and bars across the front of the guard."""
    p, n = g.P[k], g.N[k]; x, y = pic(p); ff = S(n[:, 1], .70, .86); bb = S(-n[:, 1], .70, .84); out = np.abs(p[:, 0]); d = g_.STRAP(y) - x
    a = ff * (1 - S(out, .0300, .0340)) * S(y, 446, 452) * (1 - S(y, 690, 696)) * (1 - S(np.abs(d), 6, 11)) * (x > 740); b = bb * (1 - S(out, .0340, .0380)) * S(y, 372, 380) * (1 - S(y, 690, 700)) * (x > 1000); on = np.maximum(a, b); pit = .0128
    s = p[:, 2] / .93; q = np.maximum(1 - S(su.near(p[:, 0], pit), .0013, .0034), 1 - S(su.near(s, pit), .0013, .0034)) * on; m.h -= .0014 * q; m.c *= (1 - .34 * q)[:, None]; m.r = mix(m.r, .72, q)
    c = ff * (np.abs(p[:, 0]) < .036) * S(y, 316, 322) * (1 - S(y, 384, 390)) * (x < 500) * (1 - S(su.near(p[:, 2], .0132), .0018, .0042)); m.h -= .0014 * c; m.c *= (1 - .36 * c)[:, None]
def molded(m, g, k):
    """The seam of the mold: a hair line over the front and the back of the frame, scraped flat."""
    p, n = g.P[k], g.N[k]; x, y = pic(p); c = (1 - S(np.abs(p[:, 0]), .0010, .0026)) * S(np.abs(n[:, 0]) * -1 + 1, .5, .8) * ((y > 235) & (x < 640)); m.h += .0003 * c; m.c = mix(m.c, PALE, .18 * c)

def foot(m, g, k):
    """The floor plate from below: the round hole a pin goes into to take it off, with its raised rim, and the line where the plate slides on."""
    p, n = g.P[k], g.N[k]; on = S(-n[:, 2], .85, .97); d = np.hypot(p[:, 0], p[:, 1] - Y(1052)); c = (1 - S(d, .0128, .0148)) * on; e = (1 - S(np.abs(d - .0225), .0012, .0030)) * on; m.h -= .0024 * c + .0010 * e; m.c *= (1 - .88 * c - .32 * e)[:, None]; m.r = mix(m.r, .8, c)
    q = (1 - S(np.abs(np.abs(p[:, 0]) - .0600), .0010, .0028)) * on * (p[:, 1] < Y(960)); m.h -= .0010 * q; m.c *= (1 - .32 * q)[:, None]

# ── gray steel, black steel, bright steel ────────────────────────────────────
GRAY, BLACK, BRIGHT = (.0510, .0470, .0443), (.0225, .0218, .0208), (.47, .46, .44)
holster = [place(100, 130, 0, (.12, .045, .07), .55), place(560, 97, .0700, (.010, .45, .009), .42), place(560, 97, -.0700, (.010, .45, .009), .42), place(155, 40, 0, (.03, .04, .010), .6), place(1095, 110, 0, (.10, .05, .02), .45)]
gray = lambda seed, **kw: coat(kw.pop('c', GRAY), .24, kw.pop('rough', .54), seed, under=(.36, .355, .34), handled=holster, brushed=.3, blotch=kw.pop('blotch', .55), dirt=kw.pop('dirt', .4), wear=kw.pop('wear', .95), pale=kw.pop('pale', 1.45), **kw)
black = lambda seed, **kw: coat(kw.pop('c', BLACK), kw.pop('metal', .35), kw.pop('rough', .56), seed, under=kw.pop('under', (.30, .295, .285)), scratches=kw.pop('scratches', 10), pale=1.7, **kw)
def topline(m, g, k):
    """The top of the slide is blasted dull, so that nothing shines into the eye."""
    p = g.P[k]; a = S(g.N[k][:, 2], .92, .99) * S(p[:, 2], Z(76), Z(74)); m.r = mix(m.r, .70, a); m.h += (.00012 * nz(p, 210, 2, 77) * a).astype(f32)
def ridges(m, g, k):
    p = g.P[k]; a = np.clip(S(g.halo[k], .05, .40) * (.55 + .35 * nz(p, 24, 3, 331)), 0, 1); m.c = mix(m.c, (.24, .235, .225), .55 * a); m.r = mix(m.r, .42, .5 * a); d = np.clip(1.05 - g.ao2[k], 0, 1); m.c *= (1 - .8 * d)[:, None]
def dots(m, g, k):
    """One white dot for one shot at a time, two for all of them: the lever points at the two."""
    p, n = g.P[k], g.N[k]; x, y = pic(p); on = S(-n[:, 0], .7, .9)
    for px, py in ((842, 109), (840, 153.5), (840, 166)): d = np.hypot(x - px, y - py) * K; c = (1 - S(d, .0034, .0048)) * on; m.h -= .0006 * c; m.c = mix(m.c, (.72, .70, .63), .96 * c); m.r = mix(m.r, .6, c); m.m *= (1 - c)
def notch(m, g, k):
    """The white frame round the rear notch."""
    p, n = g.P[k], g.N[k]; x, y = pic(p); a = np.abs(p[:, 0]); on = S(-n[:, 1], .60, .80) * (x > 1046); c = np.maximum((1 - S(np.abs(a - .0195), .0028, .0042)) * S(y, 47, 50) * (1 - S(y, 71, 73)), (1 - S(np.abs(y - 69.5), 2.6, 4.0)) * (a < .0212)) * on; m.c = mix(m.c, (.74, .72, .66), .93 * c); m.r = mix(m.r, .6, c); m.m *= (1 - c)
def spring(g, k):
    """Flat wire turn by turn, black between."""
    p = g.P[k]; w = np.arctan2(p[:, 0], p[:, 2] - Z(g_.ROD)) / (2 * np.pi); q = su.frac(p[:, 1] / .0170 + w) - .5; h = np.sqrt(np.clip(1 - (q / .38) ** 2, 0, 1)); m = su.Mat(len(p), (.34, .335, .32), 1.0, .34); m.c = mix(np.array((.010, .009, .008), f32), m.c * (.35 + .65 * h)[:, None], S(h, .05, .45)); m.r = mix(np.full(len(p), .7, f32), m.r, S(h, .05, .4)); m.h += .0022 * h; return m
def lever_line(m, g, k):
    """The line along the selector that says where it points."""
    p = g.P[k]; a = np.array([Y(g_.SEL[0]), Z(g_.SEL[1])]); b = np.array([Y(g_.SEL[0] - 82), Z(g_.SEL[1] + 20.1)]); d = b - a; n_ = np.array([-d[1], d[0]]) / np.linalg.norm(d); q = p[:, 1:] - a; t = (q @ d) / (d @ d); c = (1 - S(np.abs(q @ n_), .0012, .0026)) * S(t, .28, .32) * (1 - S(t, .56, .60)) * S(-g.N[k][:, 0], .8, .95); m.c = mix(m.c, (.70, .68, .62), .85 * c); m.m *= (1 - c)

calib = mk.Canvas(-.20, .20, -.04, .04); mk.text(calib, '18', (-.105, -.002), .0480, 'stamp', middle=True, w=.0046); mk.text(calib, '9X19', (.055, -.002), .0320, 'stamp', middle=True, w=.0034)
serial = mk.Canvas(-.05, .05, -.03, .03); mk.text(serial, '183', (0, 0), .0280, 'stamp', middle=True, w=.0026)
hood = mk.Canvas(-.10, .10, -.03, .03); mk.text(hood, '9X19', (0, 0), .0320, 'stamp', middle=True, w=.0034)
on_slide = mk.flat(at(400, 130, -g_.SW), LEFT); on_hood = mk.flat(at(622, 88, .004), (0, 0, 1), (-1, 0, 0)); on_plate = mk.flat(at(296, 275), (0, 0, -1), (1, 0, 0))
LOOKS = dict(frame=over(sand(3), patches, straps, molded), rail=sand(5, polish=0), guard=over(sand(4), straps, molded), magfoot=over(sand(6, wear=.8), foot), inside=coat((.115, .088, .053), 0, .75, 7, wear=.2, dirt=.9, under=(.2, .16, .1), scratches=0), well=L('dark', light=2.4),
             block=coat((.16, .157, .15), .90, .42, 8, brushed=1), plate=over(coat((.30, .295, .28), .9, .44, 9, brushed=.8, scratches=5), mk.cut(serial, on_plate, .0016, filled=(.02, .019, .018))), lever=black(10, wear=.35, rough=.6), button=black(11, metal=0, rough=.6, under=(.07, .069, .066)), pin=black(12, wear=.8),
             chamber=over(coat((.27, .262, .245), .92, .38, 13, brushed=1, scratches=10), mk.cut(hood, on_hood, .0016, filled=(.02, .019, .018))), breech=coat((.30, .29, .27), .92, .36, 14, scratches=2), chamberbore=oh.deep((.30, .29, .27), at(700, 131), (0, 1, 0), .03, mouth=.3), barrel=coat((.22, .215, .20), .92, .38, 15, brushed=1, scratches=14), spring=kind(spring, 'bright'), rod=black(16, wear=1.2),
             cap=coat((.44, .425, .395), .90, .40, 17, brushed=.6, scratches=22, under=(.62, .60, .56), dirt=.5), crown=L('cutout', seed=18),
             slide=over(gray(21), topline, mk.cut(calib, on_slide, .0022, filled=(.010, .0095, .009))), channel=coat((.045, .043, .040), .7, .50, 22, wear=.7), portcut=gray(23, wear=1.2), serrbed=gray(24, c=(.022, .0205, .0195), wear=.2), serr=over(gray(25, wear=.6), ridges), housing=gray(26), extractor=black(27, c=(.034, .033, .031), wear=1.3),
             selbed=over(gray(28, c=(.044, .041, .039), wear=.9), dots), selector=over(black(29, wear=1.0), lever_line), backplate=black(30, c=(.0275, .0268, .0255), metal=0, rough=.62, under=(.085, .083, .080), wear=.9), sight=over(black(31, metal=.1, rough=.66, wear=.8, under=(.12, .118, .112)), notch), dot=L('white', over='phosphate', colour=(.78, .77, .70), worn=.03, seed=32),
             trigger=black(33, metal=0, rough=.48, under=(.080, .078, .075), handled=[place(645, 350, 0, (.05, .03, .05), .35)]), blade=black(34, metal=0, rough=.42, c=(.030, .0295, .0285), under=(.09, .088, .084)), mag=over(coat((.0265, .0258, .0247), .03, .60, 35, under=(.10, .098, .094), wear=.5, edge=.22, dirt=.3, scratches=14, pale=1.7), pistols.mag_paint(g_.mag_at, .0600, .1040, ('6', '10', '14', '18'), (.13, .118), (.30, .295, .28), catch=(.1645, 1))), maginside=L('dark', light=2.2), case=L('brass', seed=36, polish=.95, dirt=.3), bullet=L('copper', seed=37, polish=.95, dirt=.3), primer=L('brass', seed=38, polish=1.0, dirt=.2))
f = lambda px, py, x: tuple(at(px, py, x))
CAMS = {'hero': (f(-1450, -800, 2.65), f(612, 402, 0), 72), 'right': (f(614, 330, 5.2), f(614, 395, 0), 90), 'left': (f(614, 330, -5.2), f(614, 395, 0), 90), 'back34': (f(3700, -1500, -2.6), f(660, 390, 0), 72), 'tail': (f(2300, -500, -1.1), f(960, 180, 0), 95), 'control': (f(1100, -400, -1.9), f(850, 220, 0), 95), 'nose': (f(-1100, -350, 1.3), f(200, 170, 0), 95), 'port': (f(1100, -900, 1.5), f(660, 130, 0), 95), 'under': (f(-600, 2200, 1.5), f(560, 380, 0), 80), 'foot': (f(2300, 2300, -1.5), f(980, 640, 0), 80), 'front': (f(-1500, 700, .8), f(500, 420, 0), 80), 'open': (f(2000, -1500, .8), f(820, 150, 0), 85), 'close': (f(2150, -450, -1.35), f(890, 190, 0), 84)}
HANDS, ALONE = [((0, 0, 0), .17)], ('Slide', 'SightRear', 'SightFront', 'Mag', 'Trigger', 'Muzzle')
