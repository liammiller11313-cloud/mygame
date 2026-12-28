from lib import *
from mailbox import rr, rr3
C, R = V((0, 1.02, .12)), .60      # hub, tyre
def pt(a, r, x=0): return C + V((x, r * math.cos(a), r * math.sin(a)))
def build(spin=8, burn=()):
    chrome = metal('chrome', (.62, .62, .62), .16, 3, .8, .34, dent=.08); steel = metal('steel', (.36, .35, .34), .35, 4, .7, .4); brass = metal('brass', (.72, .47, .17), .25, 5, .6); dark = plain('dark', (.012, .01, .009), .8); rub = plain('rub', (.022, .021, .020), .75, f=70, var=.4, dirt=.2, edge=(.10, .095, .09)); ww = plain('ww', (.55, .51, .43), .7, f=9, var=.25, dirt=.8)
    fr = paint('fr', (.06, .23, .34), 8, (.40, .40, .39), .95, .25, .3, .5, coat=.4); cream = paint('cream', (.68, .60, .45), 9, (.4, .4, .39), .7, .1, .4, .5); red = paint('redp', (.55, .03, .02), 10, chips=.8, rust=.4)
    kr = plain('kr', (.55, .035, .025), .8, f=30, var=.18, dirt=.6, stretch=(1, 1, 1)); kw = plain('kw', (.66, .60, .48), .85, f=30, var=.12, dirt=.6); kb = plain('kb', (.03, .085, .30), .8, f=30, var=.18, dirt=.5); tw = plain('twine', (.42, .31, .17), .95, f=80, var=.4, bump=.7); vin = plain('vinyl', (.40, .015, .02), .32, f=140, var=.55, dirt=.45, bump=.25, coat=.5); pipe = plain('piping', (.70, .64, .52), .5, dirt=.5); grip = plain('grip', (.62, .56, .44), .6, f=30, var=.1, dirt=.9); cork = wood('peg', (.40, .24, .12), (.24, .13, .06), 3, 'Y', .7, 0); char = plain('char', (.010, .008, .007), .95)
    # ---- the wheel
    with Group() as g:
        TY = [(0, .055), (.035, .046), (.052, .018), (.050, -.012), (.030, -.036), (-.030, -.036), (-.050, -.012), (-.052, .018), (-.035, .046)]
        n = 96; rings([[pt(2 * pi * i / n, R - .055 + b, a) for a, b in TY] for i in range(n)], 'tyre', rub, closed=True, sharp=50)
        for i in range(60):
            a = 2 * pi * i / 60; M = (Matrix.Translation(pt(a, R + .001)) @ Matrix.Rotation(a, 4, 'X')); 
            for sx in (-1, 1): o = box((.036, .012, .034), (0, 0, 0), rub, .003, rz(24 * sx)); move([o], M @ Matrix.Translation((sx * .021, 0, 0)))
        for sx in (-1, 1): tube([pt(2 * pi * i / 72, R - .080, sx * .041) for i in range(72)], .017, ww, 8, 'ww', True, flat=(1, .55))
        RM = [(.034, .014), (.040, .0), (.030, -.014), (.012, -.024), (-.012, -.024), (-.030, -.014), (-.040, 0), (-.034, .014)]; r0 = R - .108; rings([[pt(2 * pi * i / 72, r0 + b, a) for a, b in RM] for i in range(72)], 'rim', chrome, closed=True)
        lathe([(-.075, .018), (-.070, .058), (-.055, .062), (-.045, .03), (.045, .03), (.055, .062), (.070, .058), (.075, .018)], chrome, C, (1, 0, 0), 30, 'hub')
        for i in range(24):
            sx = 1 if i % 2 else -1; a = 2 * pi * i / 24; b = a + (.62 if (i // 2) % 2 else -.62); p0 = pt(b, .050, sx * .062); p1 = pt(a, r0 - .012, sx * .008); cyl(p0, p1, .0048, steel, .001, 8, 'spoke'); cyl(p1 + (p0 - p1).normalized() * .045, p1, .008, brass, .002, 8)
        # firework tubes: tied along the rim outside, their mouths all one way
        k = 8; K = [kr, kw, kb]
        for i in range(k):
            a = 2 * pi * i / k; t = V((0, math.sin(a), -math.cos(a))); up = V((0, math.cos(a), math.sin(a))); tilt = math.radians(9); d = (t * math.cos(tilt) + up * math.sin(tilt)).normalized(); c = pt(a, R + .062); L = .185; m, m2 = K[i % 3], K[(i + 1) % 3]
            lathe([(-L, .004), (-L, .050), (-L + .012, .056), (L - .05, .056)], m, c, d, 24, 'gerb', cap=True); lathe([(L - .05, .0555), (L - .008, .0555), (L, .052), (L, .028), (L - .05, .024)], m2 if i not in burn else char, c, d, 24, 'mouth', cap=False)
            for h, w in ((-.115, .034), (.045, .022)): lathe([(h - w / 2, .0567), (h + w / 2, .0567)], m2, c, d, 24, 'band', cap=False)
            for h in (-.075, .085):
                for j in range(3): q = c + d * (h + j * .0115); tube([q + (V((1, 0, 0)) * math.cos(w) * .0605 + up * (math.sin(w) * .0605 if math.sin(w) > 0 else math.sin(w) * .165)) for w in [2 * pi * z / 22 for z in range(22)]], .0062, tw, 6, 'tie', True)
            for sx in (-1, 1): plate(star(.036), lambda aa, bb, h: c + d * (aa + .005) + V((sx * ((.0575 + h) ** 2 - bb * bb) ** .5, 0, 0)) + up * bb, 0, .001, kw if i % 3 != 1 else kb, .0001, cut=.02, wn=False)
            e = c + d * L; e2 = pt(a + 2 * pi / k, R + .062); nx = c - d * L; tube(smooth([c - d * (L - .01) + up * .02 + V((.03, 0, 0)), c - d * (L + .05) + up * .03 + V((.035, 0, 0)), pt(a + pi / k, R + .03, .058), pt(a + pi / k + .16, R - .02, .062)]), .006, plain('fz', (.30, .34, .18), .95, f=90), 6, 'fuse')
        # a playing card in the spokes, held with a clothes peg; reflector
        a = math.radians(205); M = Matrix.Translation(pt(a, .36, .03)) @ Matrix.Rotation(a, 4, 'X') @ rz(8).to_4x4()
        with Group() as c: plate(rnd([(-.085, -.12), (.085, -.12), (.085, .12), (-.085, .12)], .015), lambda a, b, h: (h, a, b), 0, .004, plain('card', (.72, .68, .56), .5, dirt=.5), .001); plate(star(.055), lambda a, b, h: (.0045 + h, a, b), 0, .001, kr, .0001); text('4', .05, lambda a, b, h: (.0045 + h, a - .055, b + .085), kr, 'elite', .0005); text('4', .05, lambda a, b, h: (.0045 + h, -a + .055, -b - .085), kr, 'elite', .0005)
        move(c.o, M)
        a = math.radians(-20); M = Matrix.Translation(pt(a, .38, .028)) @ Matrix.Rotation(a, 4, 'X'); 
        with Group() as c: box((.022, .075, .19), (0, 0, 0), paint('refl', (.75, .20, .02), 3, chips=.1, rust=0, coat=1), .008); box((.012, .09, .205), (-.004, 0, 0), dark, .004)
        move(c.o, M)
    move(g.o, Matrix.Translation(C) @ Matrix.Rotation(math.radians(spin), 4, 'X') @ Matrix.Translation(-C))
    # ---- fork, crown, axle
    for sx in (-1, 1):
        tube(smooth([(sx * .115, .16, .20), (sx * .118, .45, .20), (sx * .112, .85, .155), (sx * .100, C.y - .03, C.z + .01)]), lambda s: .040 - .015 * s, fr, 16, 'fork', flat=(.8, 1)); plate(rnd([(-.045, -.035), (.055, -.035), (.055, .035), (-.045, .035)], .025), lambda a, b, h, sx=sx: (sx * (.098 + h), C.y + a, C.z + b), 0, .012, chrome, .003)
        cyl((sx * .110, C.y, C.z), (sx * .128, C.y, C.z), .034, steel, .004, 6); cyl((sx * .12, C.y, C.z), (sx * .152, C.y, C.z), .016, chrome, .003, 14); lathe([(0, .042), (.012, .046), (.05, .044), (.06, .02)], red, (sx * .148, C.y, C.z), (sx, 0, 0), 24)
    tube(smooth([(-.118, .20, .20), (-.105, .10, .205), (0, .055, .21), (.105, .10, .205), (.118, .20, .20)]), .045, fr, 16, 'crown', flat=(1, .9)); cyl((0, .06, .21), (0, -.16, .215), .062, chrome, .01); cyl((0, .075, .21), (0, .035, .21), .072, chrome, .008); cyl((0, -.15, .215), (0, -.18, .215), .074, chrome, .008, 6)
    # half a mudguard between the wheel and the hand
    A = [math.radians(a) for a in np.linspace(118, 243, 34)]; MG = [(-.100, -.055), (-.094, -.012), (-.060, .018), (0, .028), (.060, .018), (.094, -.012), (.100, -.055)]; MG = MG + [(x * .93, z - .008) for x, z in MG[::-1]]; mgm = paint('mg', (.62, .55, .42), 12, (.45, .45, .44), .9, .2, .35, .5); rings([[pt(a, R + .165 + z, x) for x, z in MG] for a in A], 'guard', mgm); 
    for sx in (-1, 1): tube(smooth([pt(A[2], R + .115, sx * .103), pt(A[2] + .25, R - .05, sx * .125), (sx * .125, C.y - .06, C.z + .04), (sx * .128, C.y, C.z)]), .0075, chrome, 8); tube([pt(a, R + .115, sx * .1) for a in A], .009, mgm, 8)
    for sx in (-1, 1): rings([[pt(a, R + .165 + z, x) for x, z in ((sx * .040, .0265), (sx * .056, .0235), (sx * .056, .0205), (sx * .040, .0215))] for a in A], 'gline', red)
    for i in range(9): q = math.radians(127 + i * 13); plate(star(.030), (lambda a, b, h, q=q: pt(q - a / (R + .19), R + .1935 + h - .1 * abs(b) ** 1.6, b)), 0, .001, ink('gs', (.03, .07, .25), i, .36), .0002, cut=.02, wn=False)
    # ---- frame: one tube, a gusset; the seat is the stock
    tube([(0, -.17, .215), (0, -1.05, .205)], .050, fr, 20, 'top'); tube(smooth([(0, -.12, .16), (0, -.30, .06), (0, -.62, .02), (0, -.98, .10), (0, -1.10, .19)]), .034, fr, 16, 'down'); lathe([(-.06, .058), (.06, .058)], cream, (0, -.36, .213), (0, -1, 0), 24, 'band'); 
    for y in (-.31, -.415): lathe([(-.006, .0592), (.006, .0592)], red, (0, y, .213), (0, 1, 0), 24, 'pin')
    # banana seat, tail down: the shoulder
    S = smooth([(0, -.42, .385), (0, -.62, .375), (0, -.92, .335), (0, -1.22, .285), (0, -1.45, .28), (0, -1.60, .335)], 9); m = len(S); hw = lambda s: .058 + .092 * min(1, s / .55) ** 1.1 if s < .96 else .15; seat = []; edge = []; edge2 = []
    for i, p in enumerate(S):
        s = i / (m - 1); w = hw(s) * (1 if s > .06 and s < .95 else (max(0, 1 - ((.06 - s) / .06) ** 2) ** .5 if s <= .06 else max(0, 1 - ((s - .95) / .052) ** 2) ** .5)) + .004; h = .052 + .035 * s; r_, u, d = basis(S[min(i + 1, m - 1)] - S[max(i - 1, 0)]); dip = 1 - .10 * (abs(math.sin(s * 24)) < .12)
        seat.append([p + r_ * (w * math.cos(t) * (1 if math.sin(t) > 0 else .96)) + u * ((h * dip * abs(math.sin(t)) ** .7) if math.sin(t) > 0 else -.040 * abs(math.sin(t)) ** .4) for t in [2 * pi * j / 28 for j in range(28)]]); edge.append(p + r_ * (w + .001)); edge2.append(p - r_ * (w + .001))
    rings(seat, 'seat', vin, sharp=70); tube(edge + edge2[::-1], .0085, pipe, 8, 'piping', True); 
    for y0 in (-.75, -1.05): tube(smooth([(-.05, y0, .29), (-.055, y0 - .03, .21), (0, y0 - .04, .14), (.055, y0 - .03, .21), (.05, y0, .29)]), .011, chrome, 8)
    for sx in (-1, 1): tube(smooth([(sx * .15, -1.36, .265), (sx * .155, -1.24, .16), (sx * .11, -1.10, .11), (sx * .045, -1.0, .10)]), .0125, chrome, 10); screw((sx * .163, -1.36, .262), (sx, 0, 0), .018, chrome, dark)
    # tear mended with tape
    # name plate under the seat
    with Group() as c: 
        plate(rnd([(-.17, -.062), (.17, -.062), (.17, .062), (-.17, .062)], .018), lambda a, b, h: (h, a, b), 0, .010, paint('np', (.70, .62, .42), 13, chips=.7, rust=.5), .003); text('NORTH 4', .085, lambda a, b, h: (.0112 + h, a, b - .012), ink('np2', (.45, .02, .015), 4, .38), 'oswald700', .0008, space=1.05); text('JULY', .026, lambda a, b, h: (.0112 + h, a, b + .046), ink('np3', (.03, .05, .15), 4, .30), 'oswald700', .0006, space=1.5)
        for sx in (-1, 1): screw((.010, sx * .145, .043), (1, 0, 0), .010, steel, dark)
    move(c.o, Matrix.Translation((.052, -.72, .105)) @ rx(-1).to_4x4())
    # ---- hands: two rubber handlebar grips, one with streamers, the brake lever is the trigger
    def rubber(a, b, m):
        a, b = V(a), V(b); L = (b - a).length; pr = [(0, .050), (.012, .062)]
        for i in range(9): h = .03 + i * (L - .075) / 9; pr += [(h, .058), (h + .006, .052), (h + .012, .052), (h + .018, .058)]
        pr += [(L - .03, .058), (L - .025, .072), (L - .006, .072), (L, .058), (L + .002, .02)]; lathe(pr, m, a, b - a, 26, 'rubber', sharp=30)
    cyl((0, -.42, .06), (0, -.45, -.02), .036, chrome, .004); rubber((0, -.435, .02), (0, -.545, -.37), grip); tube(smooth([(.0, -.18, .10), (.0, -.205, .02), (.0, -.26, -.10), (.0, -.315, -.24), (0, -.29, -.285)]), .016, chrome, 10, 'lever', flat=(1.25, .7)); box((.05, .10, .055), (0, -.21, .13), chrome, .012, rx(-15)); lathe([(0, .02), (.03, .02)], steel, (-.03, -.185, .10), (1, 0, 0), 14)
    tube(smooth([(0, -.17, .14), (.05, -.08, .10), (.10, .06, .10), (.125, .20, .16), (.10, .32, .235)]), .012, plain('cable', (.02, .02, .022), .4), 8, 'cable')
    for sx in (-1, 1): box((.03, .10, .05), (sx * .085, .335, .275), steel, .008); box((.02, .085, .026), (sx * .064, .345, .285), rub, .005)
    tube(smooth([(-.085, .32, .29), (-.07, .30, .345), (0, .29, .37), (.07, .30, .345), (.085, .32, .29)]), .013, chrome, 10, flat=(1, .8)); 
    cyl((0, .055, .17), (0, .035, .06), .036, chrome, .004); rubber((0, .045, .10), (0, -.02, -.30), grip); r = random.Random(3)
    for (e, d0) in (((0, -.547, -.375), (0, -.25, -1)), ((0, -.021, -.305), (0, -.15, -1))):
        for i in range(16):
            a = 2 * pi * i / 16 + r.uniform(-.2, .2); q = .020; o = V((math.cos(a), math.sin(a), 0)); L = r.uniform(.20, .30); P = [V(e) + o * q * .6, V(e) + o * .045 + V((0, 0, -.05)), V(e) + o * .075 + V((0, -.02, -L * .55)), V(e) + o * (.06 + r.uniform(0, .05)) + V((0, -.04, -L))]; tube(smooth(P, 5), .0085, [kr, kw, kb][i % 3], 4, 'streamer', flat=(1, .3), up=(o.x, o.y, .01), sharp=80)
    # ---- a bell and a little dynamo lamp
    b = V((-.10, -.30, .285)); cyl(b - V((0, 0, .05)), b, .016, steel); lathe([(0, .066), (.012, .070), (.028, .064), (.045, .045), (.054, .02), (.056, .001)], chrome, b, (-.25, 0, 1), 30, 'bell'); lathe([(-.018, .05), (-.0, .066)], steel, b, (-.25, 0, 1), 24); box((.02, .07, .008), b + V((.02, -.085, .0)), steel, .003); lathe([(0, .012), (.05, .012)], steel, (0, 0, 0), (0, 0, 1), 6) if 0 else None
    c = V((.0, .10, .395)); cyl((0, .06, .25), (0, .08, .36), .016, steel); lathe([(-.09, .01), (-.075, .035), (-.03, .062), (.03, .072), (.045, .078), (.06, .076), (.062, .066)], chrome, c, (0, 1, .04), 32, 'lamp', cap=False); lathe([(.045, .066), (.056, .05), (.062, .001)], glow('lens', (1, .72, .38), 9), c, (0, 1, .04), 28, 'lens'); tube(smooth([(0, .02, .39), (-.05, -.02, .30), (-.10, .10, .26), (-.12, .28, .24)]), .006, dark, 6)
    return K
def wheel_sparks(s, spin, k=8, gain=1, n=3000, om=2.6, lo=-48, hi=112):
    """what flies: a spark leaves where its tube was a moment ago, so the arms bend"""
    r = s.r
    for i in range(n):
        q = r.randrange(k); age = r.random() ** 1.7 * .40; a = 2 * pi * q / k + math.radians(spin); a = (a + pi) % (2 * pi) - pi
        b = a - om * age
        if not (math.radians(lo) < a < math.radians(hi)): continue
        t = V((0, math.sin(b), -math.cos(b))); up = V((0, math.cos(b), math.sin(b))); d = (t * .93 + up * .37).normalized(); p = pt(b, R + .062) + (t * .985 + up * .16) * .185; v = s.dirn(d, 5 + 13 * r.random()) * r.uniform(2.2, 5.2); L = r.uniform(.03, .09) * (.6 + age * 2)
        s.fly(p, v, max(0, age - L), age, .0030, GOLD if r.random() < .8 else cols([CR, CW, CB][q % 3], k=7), 1.5, 3.0, 5, gain * (1.35 - 1.9 * age))
        if r.random() < .10: s.dot(p + v * ((1 - math.exp(-3 * age)) / 3), .0055, tuple(8 * x + 3 for x in [CR, CW, CB][q % 3]))
def star_ball(s, p, d, c, w=.02, L=.5):
    d = V(d).normalized(); p = V(p); s.path([p - d * L * (1 - i / 7) + V((0, 0, -.06 * L * (1 - i / 7) ** 2)) for i in range(8)], w * .7, [(0, tuple(x * .05 for x in c)), (.6, tuple(x * 2 for x in c)), (1, tuple(x * 7 for x in c))]); s.dot(p, w * 1.5, tuple(x * 9 + 2 for x in c))
    for i in range(16): v = (-d + V([s.r.gauss(0, .4) for _ in range(3)])) * s.r.uniform(.4, 1.4); s.fly(p - d * L * s.r.random() * .8, v, 0, s.r.uniform(.05, .18), w * .16, cols(c, k=6), 1.5, 1.5, 5)
def hero(size, smp, th, out):
    build(8); s = Sparks(4); wheel_sparks(s, 8); s.make(); ground(-.80, (1.6, 4.8), (0, .4)); world((.02, .024, .045), 1)
    lamp((3.0, .2, 2.6), (0, .1, .1), 190, 1.4, (1, .76, .48)); lamp((-2.2, -2.4, 2.0), (0, 0, .2), 90, 1.2, (.42, .58, 1)); lamp((2.4, 3.0, .2), (0, 1, 0), 25, 1.2, (1, .60, .32)); lamp((-1.6, 2.6, 2.6), (0, .6, .3), 70, .8, (1, .62, .3))
    for p in (pt(1.2, 1.0, .12), pt(0, .95, .18), pt(-1.0, .85, .2)): lamp(p, 0, 14, .06, (1, .55, .2), 'POINT')
    lamp((.45, 1.9, -.35), 0, 26, .10, (1, .48, .16), 'POINT')
    camera((3.5, 2.35, 1.0), (0, .50, .16), 42, 4.2, 5.6); picture(out, size, smp, th, 1.0, seed=5)
def first(size, smp, th, out):
    build(20); world((.012, .016, .035), 1); street(); sk, sl = SKIN(), SLEEVE((.30, .05, .04)); arm((0, -.49, -.16), (.36, -1, -.5), sk, sl, .32); arm((0, .0, -.12), (-.80, -1, -.42), sk, sl, .32); s = Sparks(6); wheel_sparks(s, 20); r = s.r
    for i, (y, x, z) in enumerate(((2.5, -.12, 1.08), (3.6, -.50, 1.30), (5.2, -.75, 1.75), (7.2, -1.7, 1.9), (9.6, -2.0, 2.4), (12.5, -3.4, 2.3))): star_ball(s, (x, y, z), (-.22, 1, .10 - .03 * i), (CR, CW, CB)[i % 3], .050 + .012 * i, .9 + .35 * i)
    s.burst((-4.6, 15, 4.4), 1.8, 54, tuple(x * 5 for x in CR), .022); s.burst((.2, 17, 5.4), 1.8, 54, tuple(x * 5 for x in CG), .022); s.burst((-1.6, 19, 3.6), 1.5, 50, tuple(x * 5 for x in CB), .022); s.make(); lamp((0, 1.5, 1.2), 0, 12, .06, (1, .6, .25), 'POINT'); lamp((-1, 9, 1.4), 0, 500, .3, (1, .45, .3), 'POINT'); lamp((-1.6, -2.0, 2.0), (0, .2, .2), 130, .8, (1, .80, .58)); lamp((2.5, -1, 2.2), (0, .5, 0), 25, 1, (.5, .65, 1)); fp((-.80, -1.62, 1.00), (.08, 0, -.20), 60); picture(out, size, smp, th, 1.0, back=False)
if __name__ == '__main__':
    begin(); v = arg('view', 'hero'); w, h = (int(x) for x in arg('size', '480x320').split('x')); smp = int(arg('s', 12)); (hero if v == 'hero' else first)((w, h), smp, int(arg('t', 1)), arg('out', HERE + f'/work/{os.path.basename(__file__)[:-3]}_{v}.png'))
