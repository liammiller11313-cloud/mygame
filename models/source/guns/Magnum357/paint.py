"""paint.py: what every part of the Magnum357 is made of, and what a holster, a thumb and six thousand rounds have done to it."""
import math, numpy as np, surface as su, marks as mk
import gun as G_
from onehand import coat, over, kind, blob, lines, deep, STEEL
from surface import S, V, nz, mix, f32
L, Y, Z, p2 = su.look, G_.Y, G_.Z, G_.p
RIGHT, LEFT, BACK = (1, 0, 0), (-1, 0, 0), (0, -1, 0)
B_, A_ = G_.BORE, G_.AXIS
# ── the darks: warm gunmetal, a blacker sight, a lighter greenish cylinder ───
GUN, SIGHT, CYL, WHITE = (.0425, .0398, .0398), (.0190, .0185, .0180), (.1720, .1720, .1480), (.46, .455, .43)
holster = [((0, Y(75), B_), (.10, .055, .10), .75), ((0, Y(80), Z(285)), (.07, .05, .03), .9), ((.06, Y(300), B_), (.02, .30, .012), .38), ((-.06, Y(330), B_), (.02, .32, .012), .42), ((.048, Y(300), Z(254)), (.02, .36, .010), .45), ((-.048, Y(260), Z(254)), (.02, .25, .010), .45)]
body = [((0, Y(752), Z(440)), (.10, .040, .05), .7), ((.062, Y(760), Z(330)), (.02, .05, .10), .35), ((-.062, Y(760), Z(200)), (.02, .05, .06), .4), ((0, Y(1330), Z(262)), (.08, .07, .04), .18), ((0, Y(930), Z(88)), (.07, .18, .02), .22), ((.06, Y(1230), Z(330)), (.02, .10, .07), .30), ((-.06, Y(1230), Z(330)), (.02, .10, .07), .30)]
ring = [((0, Y(1030), Z(604)), (.06, .13, .03), .15), ((0, Y(912), Z(530)), (.06, .05, .08), .12)]
frame = coat(GUN, .34, .57, 3, brushed=.35, handled=[(c, q, w * .75) for c, q, w in body], blotch=.22, scratches=34); barrel = coat(GUN, .34, .55, 11, brushed=.6, handled=[(c, q, w * .6) for c, q, w in holster], blotch=.26, scratches=34)
def sideplate(m, g, k):
    """The joint of the plate that closes the frame on the right: a fine dark line, rubbed bright on one side of it."""
    p, n = g.P[k], g.N[k]; on = S(n[:, 0], .80, .95); q = np.stack([p[:, 1], p[:, 2]], 1); d = np.full(len(q), 9., f32)
    P = np.asarray(G_.sh.spline(p2((985, 470), (988, 420), (1015, 403), (1085, 400), (1150, 378), (1186, 320), (1212, 268), (1262, 262), (1330, 300)), 60), f32)
    for a, b in zip(P, P[1:]): u = b - a; t = np.clip(((q - a) @ u) / (u @ u), 0, 1); d = np.minimum(d, np.linalg.norm(q - a - t[:, None] * u, axis=1))
    c = (1 - S(d, .0010, .0030)) * on; e = (1 - S(np.abs(d - .0040), .0008, .0026)) * on; m.c = mix(m.c, STEEL * .5, .25 * e); m.h -= .0016 * c; m.c *= (1 - .75 * c)[:, None]
WAY = np.asarray(np.r_[p2((722, 225)), G_.sh.rounded(p2((640, 225), (503, 225), (503, 271), (640, 271)), (0, .025, .025, 0), 6), p2((722, 271))], f32)
def wayedge(m, g, k):
    """The rim of the slot the rod's head lies in: one even bright line, as a finger leaves it."""
    p, n = g.P[k], g.N[k]; q = p[:, 1:]; d = np.full(len(q), 9., f32)
    for a, b in zip(WAY, WAY[1:]): u = b - a; t = np.clip(((q - a) @ u) / (u @ u), 0, 1); d = np.minimum(d, np.linalg.norm(q - a - t[:, None] * u, axis=1))
    on = (p[:, 0] < -.030); c = (1 - S(d, .0030, .0062)) * on; m.c = mix(m.c, STEEL * .42, c); m.m = np.maximum(m.m * (1 - c), .85 * c); m.r = mix(m.r, .42, c)
def shieldrim(m, g, k):
    """Left on the shield's edge, where the cylinder comes home and the thumb pushes: down to pale steel, as on the owner's own."""
    p, n = g.P[k], g.N[k]; a = S(p[:, 1], Y(1096), Y(1088)) * S(-p[:, 0], .070, .095) * (1 - S(np.abs(p[:, 2] - Z(241)), .055, .115)) * (.80 + .35 * nz(p, 34, 4, 65)); a = np.clip(a, 0, 1); m.c = mix(m.c, (.265, .255, .225), .85 * a); m.m = np.maximum(m.m, .85 * a); m.r = mix(m.r, .42, a)
def flats(m, g, k):
    """The top strap and the rib's back are blasted dull, so that nothing shines into the eye."""
    q = g.P[k]; a = S(g.N[k][:, 2], .90, .985) * S(q[:, 2], Z(100), Z(92)); m.r = mix(m.r, .70, a); m.c = mix(m.c, np.asarray(SIGHT) * 1.6, .55 * a)
ribtop = lines(lambda p, n: S(n[:, 2], .92, .99) * S(p[:, 2], Z(95), Z(88)) * (np.abs(p[:, 0]) < .0175) * (p[:, 1] > Y(708)), lambda p: p[:, 0] + .0032, .0064, .0010, .40, (.0010, .0026))
def heat(m, g, k):
    """What the flash leaves: gray soot round the gap between barrel and cylinder, on the frame above it most."""
    p = g.P[k]; d = np.abs(p[:, 1] - Y(810)); a = np.exp(-(d / .030) ** 2) * S(p[:, 2], Z(230), Z(120)) * (.65 + .5 * nz(p, 30, 4, 61)); a = np.clip(a, 0, 1); m.c = mix(m.c, (.012, .0115, .011), .75 * a); m.r = mix(m.r, .82, .7 * a); m.m *= 1 - .6 * a
def turnline(m, g, k):
    """The line the stop drags round a cylinder, notch to notch; and soot at its front edge."""
    p, n = g.P[k], g.N[k]; r = np.hypot(p[:, 0], p[:, 2] - A_); on = S(r, G_.RC - .006, G_.RC - .002); y = p[:, 1]; c = (1 - S(np.abs(y - Y(1026)), .0022, .0075)) * on * (.62 + .5 * nz(V(p[:, 0] * 14, y * 160, p[:, 2] * 14), 1, 3, 71)); c = np.clip(c, 0, 1); m.c = mix(m.c, WHITE, .60 * c); m.r = mix(m.r, .30, .8 * c); m.m = np.maximum(m.m, c)
    s = S(y, Y(850), Y(812)) * (.55 + .6 * nz(p, 26, 4, 72)); s = np.clip(s, 0, 1) * S(n[:, 1], -.4, .5); m.c = mix(m.c, (.030, .029, .026), .72 * s); m.r = mix(m.r, .80, .6 * s)
def spur(m, g, k):
    p, n = g.P[k], g.N[k]; on = S(n[:, 2], .15, .45) * (p[:, 1] < Y(1204)); c = np.maximum(1 - S(su.near(p[:, 1] + p[:, 0], .0100), .0011, .0030), 1 - S(su.near(p[:, 1] - p[:, 0], .0100), .0011, .0030)) * on; m.h -= .0013 * c; m.c *= (1 - .62 * c)[:, None]
def thumb(m, g, k):
    p, n = g.P[k], g.N[k]; on = S(-n[:, 0], .75, .9); c = np.maximum(1 - S(su.near(p[:, 1] + p[:, 2], .0088), .0011, .0028), 1 - S(su.near(p[:, 1] - p[:, 2], .0088), .0011, .0028)) * on; m.h -= .0012 * c; m.c *= (1 - .6 * c)[:, None]
trig = lines(lambda p, n: S(n[:, 1], .35, .7) * (p[:, 2] < Z(496)) * (np.abs(p[:, 0]) < .017), lambda p: p[:, 0], .0095, .0011, .45, (.0011, .0030))
blade = lines(lambda p, n: S(-n[:, 1], .80, .93), lambda p: p[:, 2], .0068, .0009, .45, (.0009, .0024))
ramp = lines(lambda p, n: S(n[:, 2], .3, .6), lambda p: p[:, 1], .0090, .0008, .35, (.0009, .0026))
# ── the rubber: small raised squares in a smooth border ──────────────────────
FIELD = G_.sh.rounded(p2((1332, 356), (1370, 350), (1398, 404), (1444, 508), (1488, 610), (1512, 706), (1518, 782), (1350, 790), (1338, 752), (1330, 706), (1304, 654), (1288, 604), (1262, 556), (1212, 526), (1178, 498), (1262, 468), (1312, 424)), (.02, .02, .06, .08, .08, .06, .02, .02, .04, .05, .05, .05, .05, .03, .015, .06, .06), 4)
net = mk.Canvas(Y(1530), Y(1160), Z(805), Z(335), 1700); c_ = np.array([Y(1370), Z(560)])
for s_ in (1, -1):
    d_ = np.array([math.sin(math.radians(24 + s_ * 45)), math.cos(math.radians(24 + s_ * 45))]); n_ = np.array([-d_[1], d_[0]]); [net.stroke([c_ + n_ * i * .0128 - d_ * .6, c_ + n_ * i * .0128 + d_ * .6], .0038, .0038) for i in range(-45, 46)]
net.keep_inside(FIELD, .0090); mk.bordered(net, FIELD, .0060, .0030)
def grip(g, k):
    m = su.rubber(g, k, seed=41, colour=(.0092, .0091, .0087)); p, n = g.P[k], g.N[k]; on = S(np.abs(n[:, 0]), .55, .75); c = net.at(p[:, 1], p[:, 2]) * on; m.h -= .0021 * c; m.c *= (1 - .55 * c)[:, None]; m.r = mix(m.r, .85, c)
    inside = np.clip(S(net.at(p[:, 1] + .0045, p[:, 2]) + net.at(p[:, 1] - .0045, p[:, 2]) + net.at(p[:, 1], p[:, 2] + .0045), -.1, .1), 0, 1) * on; top = (1 - c) * inside; m.c = mix(m.c, (.0265, .0262, .0245), .60 * top * (.8 + .4 * nz(p, 9, 3, 43))); m.r = mix(m.r, .55, .5 * top)
    d = blob(p, (0, Y(1470), Z(470)), (.12, .06, .12)) + blob(p, (0, Y(1240), Z(610)), (.05, .05, .12)) * .8; a = np.clip(d * (.6 + .5 * nz(p, 30, 4, 45)), 0, 1) * (1 - inside); m.r = mix(m.r, .56, .7 * a); m.c = mix(m.c, (.020, .0197, .0188), .4 * a)          # the web of the hand and the fingers have polished it
    seam = (1 - S(np.abs(p[:, 0]), .0010, .0026)) * S(np.abs(n[:, 1]), .3, .6); m.h += .0006 * seam; m.c = mix(m.c, m.c * 1.7, .5 * seam); return m          # the mold's joint, front and back
calib = mk.Canvas(-.24, .24, -.03, .03); mk.text(calib, '357 MAGNUM', (0, 0), .0320, 'stamp', middle=True, w=.0036); on_barrel = mk.flat((-G_.RB, Y(420), Z(170)), LEFT)
serial = mk.Canvas(-.12, .12, -.03, .03); mk.text(serial, '48213', (0, 0), .0290, 'stamp', middle=True, w=.0028); on_frame = mk.flat((G_.FW, Y(806), Z(425)), RIGHT)
small = lambda seed, c=(.075, .072, .066), **kw: coat(c, .60, .50, seed, scratches=8, wear=kw.pop('wear', 1.15), **kw)
steel = lambda seed, c=(.36, .352, .325), **kw: coat(c, .92, .40, seed, scratches=10, under=(.56, .55, .52), dirt=kw.pop('dirt', .8), **kw)
brass = L('brass', seed=39, polish=.9, dirt=.35)
def primer(g, k): m = su.brass(g, k, seed=52, polish=.95, dirt=.4); m.c = mix(m.c, m.c * [1.02, .98, 1.10] + [.05, .06, .09], .6); return m
def stamped(m, g, k):
    """The seam round the primer, and dents where letters would be: only the idea of a head stamp."""
    p = g.P[k]; best, ang = None, None
    for a in G_.CH: u, v = p[:, 0] - G_.OFF * math.cos(a), p[:, 2] - A_ - G_.OFF * math.sin(a); d = np.hypot(u, v); w = np.degrees(np.arctan2(v, u)) % 360; best, ang = (d, w) if best is None else (np.minimum(best, d), np.where(d < best, w, ang))
    c = 1 - S(np.abs(best - .0166), .0008, .0022); m.c *= (1 - .78 * c)[:, None]; m.h -= .0006 * c
    t = (1 - S(np.abs(best - .0262), .0018, .0034)) * (((ang % 22) < 10) & ((ang % 180) > 28) & ((ang % 180) < 152)); m.c *= (1 - .50 * t)[:, None]; m.h -= .0006 * t
chamber = deep((.20, .195, .18), (0, G_.C0, A_), (0, 1, 0), .30, 1.1, .42, .9)
def hole(m, g, k): p = g.P[k]; d = np.hypot(p[:, 0], p[:, 2] - B_); m.c = mix(m.c, (.004, .004, .004), 1 - S(d, .0050, .0068))
LOOKS = dict(frame=over(frame, flats, heat, sideplate, mk.cut(serial, on_frame, .0018, filled=(.012, .0115, .0105))), shield=over(coat(GUN, .36, .55, 5, handled=[((-.12, Y(1088), A_), (.05, .03, .10), .6), ((.12, Y(1088), A_), (.05, .03, .10), .5)], blotch=.26), shieldrim), guard=coat(GUN, .36, .54, 7, handled=ring, blotch=.16),
             window=over(coat((.050, .048, .046), .5, .58, 9, dirt=.9, wear=.8), heat), slotin=L('dark', light=1.4), breech=coat((.21, .205, .19), .9, .40, 13, wear=.6), pinring=over(steel(14), hole),
             barrel=over(barrel, wayedge, flats, ribtop, mk.cut(calib, on_barrel, .0020, filled=(.012, .0115, .0105))), vent=L('dark', light=.9), rodway=over(L('dark', light=1.8), wayedge), crown=steel(15, (.30, .295, .275)), cone=over(steel(16, (.17, .165, .15)), heat), bore=deep((.24, .235, .22), (0, Y(44), B_), (0, -1, 0), .26, 1.0, .35, 1.0),
             cylinder=over(coat(CYL, .55, .46, 17, under=(.52, .515, .49), brushed=.4, blotch=.5, scratches=20, shine=.36, pale=1.3), turnline), flute=over(coat((.118, .118, .101), .55, .50, 18, under=(.52, .515, .49), blotch=.4, scratches=4, wear=.7), turnline), notch=L('dark', light=2.4), chamber=chamber, crane=coat((.078, .075, .070), .5, .50, 19, blotch=.4, brushed=.4), collar=coat((.16, .16, .145), .7, .42, 20),
             case=brass, head=over(brass, stamped), primer=kind(primer, 'brass'), bullet=L('copper', seed=40, polish=.9, dirt=.35), star=steel(21, (.30, .295, .265)), rod=steel(22), rodhead=over(steel(23, (.26, .255, .235)), lines(lambda p, n: ((p[:, 1] > Y(560)) & (p[:, 1] < Y(520))).astype(f32), lambda p: p[:, 1], .0075, .0010, .4)), smallpin=steel(24), latch=coat((.215, .207, .182), .85, .42, 25, under=(.52, .51, .47), wear=1.3, brushed=.4, dirt=.6), button=over(steel(48, (.42, .41, .375), wear=1.3, dirt=.4), thumb),
             sight=over(coat(SIGHT, .45, .62, 26, scratches=6, grain=1.6, wear=.9), blade), white=L('white', over='phosphate', colour=(.80, .79, .72), worn=.03, seed=27), red=over(L('polymer', seed=28, colour=(.560, .020, .012), grain_=.2, scratches=3, dirt=.25), ramp),
             screw=steel(29, (.13, .127, .118), wear=1.4), pin=steel(30, (.20, .195, .18)), hammer=steel(31, (.27, .262, .240), brushed=.6, along=(0, .3, 1)), spur=over(steel(32, (.29, .282, .258)), spur), trigger=over(steel(33), trig), grip=kind(grip, 'rubber'), gripfoot=kind(grip, 'rubber'), loader=L('polymer', seed=42, colour=(.0145, .0143, .0138), scratches=16), knob=over(L('polymer', seed=43, colour=(.0145, .0143, .0138), scratches=10)))
FLAT = dict(frame=(.05, .047, .045, .6, .45), shield=(.05, .047, .045, .6, .45), guard=(.05, .047, .045, .6, .45), barrel=(.05, .047, .045, .6, .45), window=(.03, .03, .03, .6, .5), slotin=(.01, .01, .01, .3, .6), cylinder=(.16, .16, .135, .7, .4), flute=(.12, .12, .10, .7, .4), notch=(.03, .03, .03, .5, .5), hammer=(.4, .39, .36, 1, .35), spur=(.4, .39, .36, 1, .35), trigger=(.4, .39, .36, 1, .35), crane=(.07, .068, .062, .7, .4), sight=(.02, .02, .02, .4, .6), latch=(.05, .047, .045, .6, .45), button=(.25, .24, .22, 1, .4), rod=(.3, .3, .28, 1, .3), rodhead=(.2, .2, .18, 1, .3), star=(.3, .3, .27, 1, .3), crown=(.3, .3, .28, 1, .3), screw=(.15, .15, .14, 1, .4), pin=(.15, .15, .14, 1, .4), breech=(.2, .2, .18, 1, .4), pinring=(.3, .3, .28, 1, .3), collar=(.2, .2, .18, 1, .4), cone=(.2, .2, .18, 1, .4))
CAMS = {'hero': ((2.9, 3.9, 1.75), (0, .65, .15), 72), 'right': ((6.2, .65, .25), (0, .65, .15), 78), 'left': ((-6.2, .65, .25), (0, .65, .15), 78), 'back34': ((-2.4, -2.3, 1.9), (0, .42, .22), 62), 'close': ((-1.35, -1.05, 1.25), (0, .33, .36), 70), 'nose': ((1.2, 2.7, .95), (0, 1.3, .42), 75), 'top': ((-.35, -1.6, 1.6), (0, .3, .40), 58), 'open': ((-1.6, -1.7, 1.2), (-.12, .3, .22), 60), 'openf': ((-1.9, 1.9, .9), (-.1, .5, .25), 62), 'under': ((-1.4, 1.4, -1.0), (0, .35, .1), 62), 'closer': ((1.5, -1.0, .95), (0, .33, .34), 70), 'grip': ((-2.2, -.6, .2), (0, -.03, -.05), 75)}
HANDS, ALONE = [((0, 0, -.05), .17)], ('Cylinder', 'Cartridges', 'Rod', 'Loader', 'Hammer', 'Trigger')
