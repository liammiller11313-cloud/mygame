"""pair_paint.py: what the two Dual Pistols are made of: plain gray steel all over, smooth and clean, darker flat grips, a darker trigger, safety and slide stop. looks(seed, worn, number): the same gun in another life."""
import math, numpy as np, surface as su, marks as mk, onehand as oh, pair as g_, pistols
from surface import S, V, nz, mix, f32
L = su.look; K = g_.K; at, Y, Z = (lambda *q: g_.at(*q) * K), g_.Y, g_.Z; LEFT, RIGHT, BACK = (-1, 0, 0), (1, 0, 0), (0, -1, 0); MM = g_.MM
kind, over, blob, coat = oh.kind, oh.over, oh.blob, oh.coat
own = lambda g, k: g.P[k] / K                                                                 # a place in the size pair.py is written in
uv = lambda p: (p[:, 1] / MM + g_.U0, g_.unwarp(g_.V0 - p[:, 2] / MM).astype(f32))                                 # a place in the millimeters pair.py is written in
def place(u, v, x, r, much): return (tuple(at(u, v, x)), tuple(K * q for q in r), much)
STEEL, DARK, BRIGHT = (.0890, .0870, .0842), (.0285, .0277, .0265), (.47, .46, .44)

def topline(m, g, k):
    """A dull matt band down the top of the slide, with a fine line on each side of it."""
    p = own(g, k); u, v = uv(p); on = S(g.N[k][:, 2], .80, .93) * (v < 3); a = on * (1 - S(np.abs(p[:, 0]), .0220, .0235)); c = on * (1 - S(np.abs(np.abs(p[:, 0]) - .0245), .0008, .0024)) * (u > 17); m.r = mix(m.r, .68, a); m.c = mix(m.c, m.c * .86, a); m.h -= .0011 * c; m.c *= (1 - .45 * c)[:, None]
    line = nz(V(p[:, 0] * 320, p[:, 1] * 5, p[:, 2] * 40), 1, 2, 51) * a; m.h += (.00010 * line).astype(f32)
def ridges(m, g, k):
    p = own(g, k); a = np.clip(S(g.halo[k], .05, .40) * (.55 + .35 * nz(p, 24, 3, 331)), 0, 1); m.c = mix(m.c, (.30, .295, .285), .55 * a); m.r = mix(m.r, .40, .5 * a); d = np.clip(1.05 - g.ao2[k], 0, 1); m.c *= (1 - .75 * d)[:, None]
def straps(m, g, k):
    """Fine upright cuts down the front and the back of the grip, and bars across the front of the guard."""
    p, n = own(g, k), g.N[k]; u, v = uv(p); out = np.abs(p[:, 0]); ff, bb = S(n[:, 1], .74, .88), S(-n[:, 1], .74, .88)
    on = np.maximum(ff * S(v, 67, 69) * (1 - S(v, 113, 115)) * (u < 44), bb * S(v, 58, 60) * (1 - S(v, 113, 115)) * (u < 0)) * (1 - S(out, .0410, .0430)); c = (1 - S(su.near(p[:, 0], .0118), .0013, .0036)) * on; m.h -= .0014 * c; m.c *= (1 - .48 * c)[:, None]; m.r = mix(m.r, .70, c)
    c = ff * (out < .034) * S(v, 38.5, 39.5) * (1 - S(v, 54, 55)) * (u > 90) * (1 - S(su.near(p[:, 2], .0124), .0016, .0040)); m.h -= .0013 * c; m.c *= (1 - .45 * c)[:, None]
def calm(f0):
    """The frame's rails are thin walls: seen from the bake their whole height is one edge. Only their top is."""
    def f(g, k):
        u, v = uv(own(g, k)); keep = 1 - .92 * S(v, 17.9, 18.5) * (1 - S(v, 24.5, 27)) * S(np.abs(g.N[k][:, 0]), .75, .95); e, h = g.edge.copy(), g.halo.copy(); g.edge = e.copy(); g.halo = h.copy(); g.edge[k] = e[k] * keep; g.halo[k] = h[k] * keep; m = f0(g, k); g.edge, g.halo = e, h; return m
    return kind(f, f0.kind, f0.colour)
def rail_line(m, g, k):
    """The upper edge of the frame, along which the slide runs: rubbed to a thin bright line."""
    p, n = own(g, k), g.N[k]; u, v = uv(p); c = S(n[:, 2], .35, .7) * (1 - S(np.abs(v - 17.8), .5, 1.0)) * (np.abs(p[:, 0]) > .07) * (.65 + .5 * nz(p, 9, 3, 61)); c = np.clip(c, 0, 1); m.c = mix(m.c, (.235, .23, .222), .60 * c); m.r = mix(m.r, .40, .6 * c); m.m = np.maximum(m.m, .8 * c)
def thumb(m, g, k):
    """Five cuts across the slope of the slide stop's wedge, where a thumb pushes it."""
    p, n = own(g, k), g.N[k]; u, v = uv(p); on = S(np.abs(p[:, 0]), g_.FW + .0150, g_.FW + .0175) * S(np.abs(n[:, 0]), .45, .75) * S(v, 21.4, 22.0) * (1 - S(v, 26.0, 26.7)) * (1 - S(u, 85, 86)) * S(u, 75.2, 76); c = (1 - S(su.near(p[:, 1], .0118), .0009, .0025)) * on; m.h -= .0007 * c; m.c *= (1 - .74 * c)[:, None]; m.r = mix(m.r, .74, c)
def shelf(m, g, k):
    """Cuts across the top of the safety's shelf."""
    p, n = own(g, k), g.N[k]; u, v = uv(p); on = S(n[:, 2], .72, .9) * S(np.abs(p[:, 0]), g_.FW + .0085, g_.FW + .0110) * S(u, 42.9, 43.5) * (1 - S(u, 54, 55)); c = (1 - S(su.near(p[:, 1], .0112), .0010, .0027)) * on; m.h -= .0010 * c; m.c *= (1 - .70 * c)[:, None]; m.r = mix(m.r, .74, c)
def foot(m, g, k):
    """The magazine's floor plate: from below the round hole with its catch, and the line where the plate slides on; round its side one groove."""
    p, n = own(g, k), g.N[k]; on = S(-n[:, 2], .85, .97); d = np.hypot(p[:, 0], p[:, 1] - Y(-3)); c = (1 - S(d, .0150, .0172)) * on; e = (1 - S(np.abs(d - .0100), .0010, .0026)) * on; m.h -= .0022 * c; m.c *= (1 - .55 * c - .25 * e)[:, None]; m.r = mix(m.r, .74, c)
    q = (1 - S(np.abs(np.abs(p[:, 0]) - .0700), .0010, .0030)) * on * (p[:, 1] < Y(12)); m.h -= .0011 * q; m.c *= (1 - .42 * q)[:, None]
def knurl(m, g, k):
    p = own(g, k); c = np.maximum(1 - S(su.near(p[:, 1] + p[:, 2], .0115), .0012, .0032), 1 - S(su.near(p[:, 1] - p[:, 2], .0115), .0012, .0032)) * S(np.abs(g.N[k][:, 0]), .85, .97); m.h -= .0012 * c; m.c = mix(m.c, m.c * .42, c)
def spur(m, g, k):
    """Cuts across the hammer's ring, where a thumb pulls it."""
    p = own(g, k); c0 = np.array(g_.P(g_.HC)[0]); a = np.arctan2(p[:, 2] - c0[1], p[:, 1] - c0[0]); c = (1 - S(su.near(a, .19), .026, .062)) * (np.hypot(p[:, 1] - c0[0], p[:, 2] - c0[1]) > (g_.HR - .15) * MM) * (np.abs(p[:, 0]) < .0165) * S(a, .9, 1.0); m.h -= .0014 * c; m.c *= (1 - .55 * c)[:, None]
def spring(g, k):
    p = own(g, k); w = np.arctan2(p[:, 0], p[:, 2] - Z(g_.ROD)) / (2 * np.pi); q = su.frac(p[:, 1] / .0165 + w) - .5; h = np.sqrt(np.clip(1 - (q / .36) ** 2, 0, 1)); m = su.Mat(len(p), (.38, .375, .36), 1.0, .32); m.c = mix(np.array((.010, .009, .008), f32), m.c * (.35 + .65 * h)[:, None], S(h, .05, .45)); m.r = mix(np.full(len(p), .7, f32), m.r, S(h, .05, .4)); m.h += .0024 * h; return m

# the grips: flat dark plates with a groove along their edge and a finely stippled field
IN = g_.sh.rounded(g_.P(*g_.PANEL), g_.ROUND, 4); net = mk.Canvas(Y(-24), Y(44), Z(116), Z(21), 1700); U_, V_ = net.grid(); D_ = mk.field(IN, U_, V_); net.a = (1 - S(np.abs(D_ - .0165), .0012, .0034)).astype(np.float32).reshape(net.a.shape); fld = mk.Canvas(Y(-24), Y(44), Z(116), Z(21), 1700); fld.a = S(D_, .0185, .0215).astype(np.float32).reshape(fld.a.shape)
fld.a *= S(np.hypot(U_ - Y(g_.SCREW[0]), V_ - Z(g_.SCREW[1])), .0300, .0325).reshape(fld.a.shape)
def panels(seed, worn):
    c0 = np.array((.0425, .0400, .0395), f32)
    def f(g, k):
        p, n = own(g, k), g.N[k]; m = su.Mat(len(p), c0, 0.0, .60); on = S(np.abs(n[:, 0]), .84, .96); c = net.at(p[:, 1], p[:, 2]) * on; a = fld.at(p[:, 1], p[:, 2]) * on; f1, _, id_ = su.cells(p, 165, seed + 1); peb = 1 - S(f1, .10, .66); cloud, fine = nz(p, 9, 4, seed), nz(p, 130, 2, seed + 2)
        hold = np.clip(blob(p, (0, .01, -.03), (.3, .13, .20)) * (.8 + .5 * nz(p, 8, 3, seed + 3)), 0, 1) * worn; m.h += .00055 * peb * a * (1 - .35 * hold); m.c *= (1 + .06 * cloud + .05 * fine + a * (.17 * (peb - .40)))[:, None]; m.c = mix(m.c, c0 * 1.85 + .006, .30 * hold * peb * a); m.r = (.60 + .04 * cloud - .15 * hold * (peb * a + 1 - a) + .06 * a * (1 - peb)).astype(f32)
        m.h -= .0016 * c; m.c *= (1 - .5 * c)[:, None]; e = S(g.edge[k] * (.75 + .5 * nz(p, 30, 3, seed + 9)), .30, .85) * worn; m.c = mix(m.c, (.105, .100, .096), .6 * e); m.r = mix(m.r, .42, .5 * e); su.line_wear(m, g, k, seed + 7, int(16 * worn), (.13, .125, .12), .45, (.012, .06)); su.grime(m, g, k, p, .55, (.030, .026, .021)); return m
    return kind(f, 'polymer', tuple(c0))

def looks(seed=0, worn=1.0, number='3027'):
    s = seed; hol = [place(168, 14, 0, (.11, .05, .10), .60 * worn), place(80, 9, g_.SW, (.012, .45, .010), .38 * worn), place(80, 9, -g_.SW, (.012, .45, .010), .42 * worn), place(160, -4, 0, (.03, .04, .012), .7), place(2, 6, 0, (.10, .05, .05), .30 * worn)]
    low = [place(132, 28, 0, (.11, .05, .05), .55 * worn), place(94, 60, 0, (.07, .035, .05), .50 * worn), place(66, 66, 0, (.06, .16, .015), .45 * worn), place(-22, 30, 0, (.09, .05, .03), .50 * worn), place(18, 120, 0, (.10, .15, .02), .35 * worn)]
    steel = lambda n, h=hol, **kw: coat(kw.pop('c', STEEL), kw.pop('metal', .12), kw.pop('rough', .52), s + n, under=(.40, .395, .385), handled=h, brushed=kw.pop('brushed', .55), blotch=kw.pop('blotch', .30 + .25 * (worn > 1)), dirt=kw.pop('dirt', .40), wear=kw.pop('wear', .85) * worn, scratches=kw.pop('scratches', int(26 * worn)), pale=1.40, **kw)
    dark = lambda n, **kw: coat(kw.pop('c', DARK), kw.pop('metal', .25), kw.pop('rough', .54), s + n, under=(.30, .295, .285), scratches=8, wear=kw.pop('wear', .9) * worn, pale=1.7, **kw)
    bright = lambda n, c=BRIGHT, **kw: coat(c, .92, kw.pop('rough', .38), s + n, scratches=kw.pop('scratches', 5), **kw)
    num = mk.Canvas(-.13, .13, -.03, .03); mk.text(num, number, (0, 0), .0300, 'stamp', middle=True, w=.0027); cal = mk.Canvas(-.12, .12, -.03, .03); mk.text(cal, '9 MM', (0, 0), .0340, 'stamp', middle=True, w=.0038); hood = mk.Canvas(-.10, .10, -.03, .03); mk.text(hood, '9 MM', (0, 0), .0290, 'stamp', middle=True, w=.0028)
    ink = (.012, .0115, .0105)
    return dict(frame=over(calm(steel(13, low)), straps, rail_line, mk.cut(num, mk.flat(at(119, 25.6, -g_.FW), LEFT), .0018, filled=ink)), guard=over(steel(14, low), straps), boss=steel(15, low), inside=coat((.060, .058, .055), .5, .52, s + 16, dirt=.9, scratches=4), well=L('dark', light=2.2), block=bright(17, (.17, .167, .16), brushed=1), magfoot=over(steel(18, low, c=(.066, .064, .061)), foot),
                slide=over(steel(21), topline, mk.cut(cal, mk.flat(at(112, 10.0, -g_.SW), LEFT), .0022, filled=ink)), nose=steel(22), channel=coat((.052, .050, .047), .7, .48, s + 23, wear=.7), portcut=steel(24, wear=1.2), serrbed=steel(25, c=(.030, .0285, .027), wear=.2), serr=over(steel(26, wear=.5), ridges), dovetail=dark(27), firingpin=bright(28), hammerway=steel(29, c=(.050, .048, .046), wear=.4), extractor=dark(30, c=(.052, .050, .048), wear=1.1),
                lever=over(dark(31), thumb), safety=over(dark(32), shelf), stoppin=dark(33, c=(.060, .058, .055)), pin=dark(34, c=(.055, .053, .050), wear=.7), button=over(dark(35, c=(.040, .039, .037)), knurl), trigger=dark(36, handled=[place(60, 49, 0, (.05, .03, .05), .45 * worn)]), hammer=over(dark(37, c=(.062, .060, .057), wear=1.2), spur), sight=dark(38, metal=.2, rough=.64, wear=.7), dot=L('white', over='phosphate', colour=(.78, .77, .70), worn=.03, seed=s + 39),
                barrel=bright(41, (.30, .295, .28), brushed=1, scratches=12, handled=[place(172, 9.6, 0, (.08, .05, .08), .5)]), crown=L('cutout', seed=s + 42), breech=bright(43, (.30, .295, .28)), chamberbore=oh.deep((.30, .29, .27), at(62, 9.6), (0, 1, 0), .03, mouth=.3), spring=kind(spring, 'bright'), rod=bright(44, (.20, .195, .185), brushed=1), screw=bright(45, rough=.40, wear=1.1), panel=panels(s + 46, worn),
                mag=over(coat((.066, .064, .060), .55, .50, s + 47, brushed=.6, wear=.45 * worn, edge=.22, dirt=.3, scratches=12), pistols.mag_paint(lambda x, f_, a_: g_.mag_at(x, f_, a_) * K, .0600 * K, .1030 * K, ('5', '10', '15'), (.14 * K, .145 * K), (.30, .295, .285), catch=(.1910 * K, 1))), maginside=L('dark', light=2.2), case=L('brass', seed=s + 48, polish=.95, dirt=.3), bullet=L('copper', seed=s + 49, polish=.95, dirt=.3), primer=L('brass', seed=s + 50, polish=1.0, dirt=.2))
f = lambda u, v, x: tuple(at(u, v, x))
CAMS = {'hero': (f(400, -140, 2.5), f(76, 52, 0), 66), 'right': (f(75, 50, 5.2), f(75, 60, 0), 88), 'left': (f(75, 50, -5.2), f(75, 60, 0), 88), 'back34': (f(-420, -190, -2.6), f(66, 55, 0), 72), 'tail': (f(-210, -100, -1.15), f(12, 22, 0), 92), 'close': (f(-190, -90, 1.35), f(24, 24, 0), 84), 'control': (f(-10, -60, -1.9), f(40, 25, 0), 92), 'nose': (f(330, -60, 1.3), f(140, 18, 0), 92), 'port': (f(-40, -140, 1.5), f(70, 10, 0), 92), 'under': (f(260, 300, 1.5), f(75, 55, 0), 78), 'foot': (f(-200, 330, -1.5), f(10, 90, 0), 76), 'open': (f(-160, -190, .8), f(45, 14, 0), 80), 'owner': (f(60, 600, -2.2), f(60, 45, 0), 80)}
HANDS, ALONE = [((0, 0, 0), .17)], ('Slide', 'SightRear', 'SightFront', 'Hammer', 'Mag', 'Trigger', 'Grip')
