from lib import *
from mailbox import rr3, trail
from pinwheel import star_ball
ZB, ZU, ZL = .44, .02, -.25          # bell tube, upper and lower slide tube
YB, YM = -.95, 1.32                  # where the bow starts, the mouth of the bell
def flare(n=46):
    out = []
    for i in range(n + 1):
        t = i / n; y = -.30 + (YM + .30) * t; e = YM - y; r = .052 + .050 * t ** 1.5 + .0385 / (e + .085) ** .93 - .0385 / (YM + .30 + .085) ** .93 * (1 - t); out.append((y, r))
    return out
FL = flare()
def rad(y):
    for (a, ra), (b, rb) in zip(FL, FL[1:]):
        if a <= y <= b: return ra + (rb - ra) * (y - a) / (b - a)
    return FL[-1][1] if y > YM else .052
def onbell(y0, ang, turn=1):
    """letters round the outside of the bell, read from behind: up is toward the mouth"""
    def f(a, b, h):
        y = y0 + b; r = rad(y) + .0025 + h; w = ang + a / max(rad(y0), .1) * turn; return (r * math.sin(w), y, ZB + r * math.cos(w))
    return f
def build(pump=0):
    def heat(q, c):
        sep = q.n('ShaderNodeSeparateXYZ'); q.L.new(q.pos, sep.inputs[0]); y = sep.outputs['Y']; w = q.math('ADD', y, q.math('MULTIPLY', q.math('SUBTRACT', q.noise(4, 4, .6, 9), .5), .10))
        c = q.mix(q.step(w, .55, .72), c, (.80, .36, .10)); c = q.mix(q.step(w, .72, .82), c, (.62, .20, .20)); c = q.mix(q.step(w, .82, .92), c, (.30, .24, .52)); c = q.mix(q.step(w, .92, 1.04), c, (.70, .52, .28)); return q.mix(q.step(w, 1.04, 1.18), c, (.86, .58, .22))
    brass = metal('brass', (.86, .58, .22), .27, 3, .6, dent=.06, soil=(.34, .27, .16), soft=.95); bell = metal('bell', (.86, .58, .22), .28, 5, .4, .0, dent=.12, tint=heat, soil=(.34, .27, .16), soft=.95); inb = metal('inb', (.80, .50, .18), .34, 6, .6, .0, dent=.08, soil=(.34, .27, .16), soft=.95); nick = metal('nick', (.60, .58, .54), .18, 7, .7, .15, dent=.06); steel = metal('steel', (.32, .31, .30), .4, 8, .7, .4); dark = plain('dark', (.012, .01, .009), .8); soot = plain('soot', (.010, .008, .006), .95, dirt=0)
    navy = paint('navy', (.025, .06, .20), 9, (.74, .48, .17), 1.05, .15, .3, 0, .6, coat=.3); redp = paint('redp', (.50, .025, .02), 10, (.74, .48, .17), 1.0, .1, .3, 0, .6, coat=.3); wal = wood('wal', (.27, .115, .045), (.10, .038, .015), 6, 'Z', .35, .5, .6, (.50, .27, .12)); lea = plain('lea', (.20, .075, .028), .55, f=45, var=.35, bump=.5, dirt=.7, edge=(.45, .24, .11)); felt = plain('felt', (.42, .02, .02), .95, f=90, var=.3)
    kr = plain('kr', (.55, .035, .025), .8, var=.18); kw = plain('kw', (.66, .60, .48), .85, var=.12); kb = plain('kb', (.03, .085, .30), .8, var=.18); paper = plain('paper', (.74, .68, .53), .85, f=12, var=.10, dirt=.35); ink_ = ink('ink', (.02, .018, .02), 2, .26)
    # ---- the bell
    lathe(FL, bell, (0, 0, ZB), (0, 1, 0), 72, 'bell', cap=False, sharp=70); inn = [(y, r - .010) for y, r in FL if y > .2]; lathe(inn[::-1], inb, (0, 0, ZB), (0, 1, 0), 72, 'inside', cap=False, sharp=70); yy, rm = FL[-1]; tube([(rm * math.cos(2 * pi * i / 72), YM, ZB + rm * math.sin(2 * pi * i / 72)) for i in range(72)], .0135, brass, 10, 'rim', True)
    lathe([(.62, rad(.62) - .012), (.35, .07), (.3, .001)], soot, (0, 0, ZB), (0, 1, 0), 40, 'throat', cap=False)
    # a painted band: blue with stars between two red lines, seen by the one who plays it
    B = [(y, rad(y) + .0022) for y in np.linspace(1.085, 1.232, 12)]; lathe(B, navy, (0, 0, ZB), (0, 1, 0), 72, 'band', cap=False)
    for a, b in ((1.062, 1.078), (1.239, 1.252)): lathe([(y, rad(y) + .0022) for y in np.linspace(a, b, 4)], redp, (0, 0, ZB), (0, 1, 0), 72, 'line', cap=False)
    wst = ink('wst', (.82, .76, .62), 4, .37)
    for i in range(14): 
        w = 2 * pi * i / 14; y0 = 1.168; plate(star(.050), (lambda a, b, h, w=w: onbell(y0, w)(a * 1.0, b * .80, h)), 0, .0014, wst, .0002, cut=.018, wn=False)
    # letters of the school's band along the bell
    q = ink('q', (.03, .02, .012), 6, .36); 
    def along(y0, ang):
        def f(a, b, h): y = y0 + a; r = rad(y) + .002 + h; w = ang - b / r; return (r * math.sin(w), y, ZB + r * math.cos(w))
        return f
    text('NORTH 4', .088, along(.520, math.radians(76)), q, 'oswald700', .0006, .02, space=1.08); text('MARCHING BAND', .034, along(.520, math.radians(114)), q, 'oswald500', .0006, .02, space=1.1)
    for y in (-.30, .02, .82): lathe([(y - .02, rad(y) + .002), (y - .017, rad(y) + .010), (y + .017, rad(y) + .010), (y + .02, rad(y) + .002)], brass, (0, 0, ZB), (0, 1, 0), 40, 'ring', cap=False)
    # ---- the big bow behind: the shoulder
    zc, rb = (ZB + ZL) / 2, (ZB - ZL) / 2; bow = [(0, -.32, ZB), (0, YB, ZB)] + [(0, YB - rb * .92 * math.sin(pi * i / 24), zc + rb * math.cos(pi * i / 24)) for i in range(1, 24)] + [(0, YB, ZL), (0, -.42, ZL)]; tube(bow, .052, brass, 22, 'bow')
    for y, z in ((YB + .02, ZB), (YB + .02, ZL), (-.46, ZL)): lathe([(-.05, .053), (-.047, .064), (.047, .064), (.05, .053)], nick, (0, y, z), (0, 1, 0), 32, 'ferrule')
    P = [V((0, YB - rb * .92 * math.sin(w), zc + rb * math.cos(w))) for w in np.linspace(.85, pi - .85, 26)]; tube(P, .069, lea, 18, 'leather', sharp=60)
    for i in range(12): p = P[2 + 2 * i] if 2 + 2 * i < 26 else P[-1]; o = V((0, p.y - YB, p.z - zc)).normalized(); r_ = V((1, 0, 0)); c = p - o * .062; tube([c + r_ * .030 + V((0, 0, .006)), c - o * .012, c - r_ * .030 - V((0, 0, .006))], .0045, plain('lace', (.62, .50, .33), .8), 5, 'lace')
    for z in (ZB - .13, ZL + .13): pass
    cyl((0, YB - .02, ZB - .04), (0, YB - .02, ZL + .04), .020, nick, .004); lathe([(-.03, .022), (-.022, .034), (.022, .034), (.03, .022)], brass, (0, YB - .02, zc), (0, 0, 1), 24)
    # braces between bell tube and slide
    cyl((0, -.16, ZB - .05), (0, -.16, ZU + .03), .018, nick, .003); [lathe([(0, .036), (.008, .036), (.022, .02)], brass, (0, -.16, z), (0, 0, s), 22) for z, s in ((ZB - .057, -1), (ZU + .042, 1))]
    # ---- the slide: inner tubes stay, the outer ones come and go
    for z in (ZU, ZL): cyl((0, -.42, z), (0, 1.75, z), .030, nick, .003); lathe([(-.42, .034), (-.415, .046), (-.36, .046), (-.35, .040), (-.05, .040), (-.045, .050), (.0, .050), (.005, .034)], brass, (0, 0, z), (0, 1, 0), 28)
    plate(rnd([(-.17, ZL - .062), (-.02, ZL - .062), (-.02, ZU + .062), (-.17, ZU + .062)], .05), lambda a, b, h: (h, a, b), -.030, .030, brass, .010, name='block'); [screw((sx * .030, -.095, z), (sx, 0, 0), .018, steel, dark, 30) for sx in (-1, 1) for z in (ZU, ZL)]
    with Group() as g:
        for z in (ZU, ZL): lathe([(.12, .034), (.12, .049), (.16, .049), (.165, .041), (1.93, .041)], nick, (0, 0, z), (0, 1, 0), 28, 'outer'); [lathe([(y - .022, .041), (y - .018, .050), (y + .018, .050), (y + .022, .041)], brass, (0, 0, z), (0, 1, 0), 28, 'fer') for y in (1.90, .62)]
        tube([(0, 1.92, ZU)] + [(0, 1.92 + .135 * math.sin(pi * i / 16), (ZU + ZL) / 2 + .135 * math.cos(pi * i / 16)) for i in range(1, 16)] + [(0, 1.92, ZL)], .043, brass, 20, 'endbow'); zz = (ZU + ZL) / 2
        lathe([(0, .02), (.02, .034), (.05, .034), (.055, .03)], nick, (0, 2.045, zz), (0, 1, -.1), 22, 'bumper'); tube(smooth([(.045, 1.93, ZL - .02), (.07, 1.99, ZL + .02), (.05, 2.05, ZL + .07)]), .008, nick, 8); cyl((0, 1.99, ZL - .035), (0, 2.0, ZL - .075), .013, nick, .003)
        # the hand's brace: walnut round a rod, two disks
        lathe([(0, .012), (.010, .040), (.022, .046), (.05, .042), (.09, .046), (.13, .044), (.155, .036), (.165, .012)], wal, (0, .40, ZL + .052), (0, 0, 1), 28, 'pumpgrip'); [lathe([(0, .055), (.010, .058), (.018, .05)], brass, (0, .40, z), (0, 0, s), 28) for z, s in ((ZL + .042, 1), (ZU - .042, -1))]; cyl((0, .62, ZU), (0, .62, ZL), .016, nick, .003)
        # wood on the lower tube, ribbed
        pr = [(.20, .044), (.21, .064)]; 
        for i in range(8): y = .225 + i * .046; pr += [(y, .070), (y + .032, .070), (y + .036, .062), (y + .042, .062)]
        lathe(pr + [(.60, .066), (.612, .044)], wal, (0, 0, ZL - .012), (0, 1, 0), 30, 'fore', sharp=30)
    move(g.o, Matrix.Translation((0, -pump, 0)))
    # ---- mouthpiece at the end of the upper tube, by the player's cheek
    lathe([(0, .030), (.04, .036), (.10, .022), (.16, .026), (.215, .040), (.245, .062), (.262, .066), (.272, .060), (.268, .048), (.235, .030), (.22, .004)], nick, (0, -.40, ZU), (0, -1, 0), 36, 'mouthpiece', cap=False, sharp=60)
    # ---- grip, trigger
    PG = [(-.115, -.36), (.035, -.33), (.055, -.05), (.12, .02), (-.17, .02), (-.10, -.06)]; mv = lambda a, b, h: (h, -.44 + a + .32 * (b), ZL - .055 + b); plate(rnd(PG, [.03, .03, .08, .02, .03, .05]), mv, -.048, .048, wal, .020, name='grip', seg=4); plate(rnd([(-.118, -.375), (.038, -.345), (.036, -.328), (-.112, -.357)], .006), mv, -.044, .044, brass, .004, name='cap'); 
    for sx in (-1, 1): plate(star(.034), lambda a, b, h: mv(a - .025, b - .20, sx * (.0475 + h)), 0, .004, brass, .001); screw(mv(-.01, -.035, sx * .046), (sx, 0, 0), .013, brass, dark, 50)
    box((.075, .36, .026), (0, -.34, ZL - .052), brass, .006); tube(smooth([(0, -.39, ZL - .22), (0, -.31, ZL - .235), (0, -.20, ZL - .20), (0, -.165, ZL - .06)]), .0125, brass, 10, 'guard', flat=(1.7, .8), up=(1, 0, 0) if 0 else None); tube(smooth([(0, -.30, ZL - .05), (0, -.285, ZL - .11), (0, -.30, ZL - .165), (0, -.275, ZL - .195)]), .0135, nick, 10, 'trigger')
    # ---- the gate: three trumpet pistons on a block, a paper shell half in it
    BX = -.60; box((.13, .30, .15), (0, BX, ZB), brass, .022)
    for i, y in enumerate((-.10, 0, .10)): cyl((0, BX + y, ZB + .06), (0, BX + y, ZB + .15), .040, nick, .006); cyl((0, BX + y, ZB - .14), (0, BX + y, ZB - .06), .036, nick, .006); cyl((0, BX + y, ZB + .15), (0, BX + y, ZB + .20 - .02 * (i == 1)), .012, nick, .002); lathe([(0, .02), (.006, .036), (.016, .038), (.022, .034), (.023, .001)], (kr, kw, kb)[i], (0, BX + y, ZB + .20 - .02 * (i == 1)), (0, 0, 1), 24, 'button'); lathe([(-.004, .044), (.012, .044)], brass, (0, BX + y, ZB + .138), (0, 0, 1), 26)
    cyl((.0, BX + .02, ZB - .0), (.095, BX + .02, ZB), .052, nick, .006) if 0 else None
    # paper shells held in leather loops along the left and the right of the bell tube
    for sx in (-1, 1):
        for i in range(4):
            y = -.07 + i * .100 - .0; c = V((sx * (rad(y) + .042), y + .02, ZB - .045)); m = (kr, kw, kb)[(i + (sx > 0)) % 3]; m2 = (kw, kb, kw)[(i + (sx > 0)) % 3]; lathe([(-.085, .036), (-.08, .040), (.075, .040), (.085, .034), (.086, .001)], m, c, (0, 0, 1), 22, 'shell'); lathe([(.030, .0405), (.052, .0405)], m2, c, (0, 0, 1), 22, cap=False); lathe([(-.095, .034), (-.093, .043), (-.080, .043), (-.045, .0408)], brass, c, (0, 0, 1), 22); lathe([(-.028, .0435), (-.026, .0465), (.012, .0465), (.014, .0435)], lea, c, (0, 0, 1), 22, 'loop', cap=False); tube(smooth([c + V((0, 0, .085)), c + V((sx * .01, .0, .115)), c + V((sx * .03, .012, .125))]), .005, plain('fz', (.32, .36, .20), .95), 5)
        plate(rnd([(-.12, -.02), (.31, -.02), (.31, .02), (-.12, .02)], .012), lambda a, b, h: (sx * (rad(a + .0) + .002 + h), a, ZB - .053 + b), 0, .006, lea, .002, cut=.05)
    # ---- the lyre with the march on it
    c = V((0, -.20, ZB + .055)); cyl(c, c + V((0, 0, .06)), .010, nick, .002); 
    LY = [(-.0, .0), (-.055, .03), (-.075, .10), (-.05, .17), (-.075, .225)]; 
    for sx in (-1, 1): tube(smooth([c + V((sx * -a, .012, .05 + b * .62)) for a, b in LY]), .0075, nick, 8, 'lyre')
    for z in (.075, .13): cyl(c + V((-.05, .012, z)), c + V((.05, .012, z)), .005, nick, .001, 8)
    with Group() as g:
        plate([(-.15, -.0), (.15, -.0), (.148, .20), (-.15, .205)], lambda a, b, h: (a, h + .06 * (a / .15) ** 2 * .25 + .02 * (b / .2) ** 2, b), 0, .003, paper, .0005, cut=.04); W = lambda a, b, h: (a, -.0012 - h + .06 * (a / .15) ** 2 * .25 + .02 * (b / .2) ** 2, b)
        text('GRAND FINALE', .030, lambda a, b, h: W(a, b + .178, h), ink_, 'elite', .0004, .02); rn = random.Random(5)
        for k in range(3):
            z0 = .115 - k * .048
            for j in range(5): plate([(-.135, -.0006), (.135, -.0006), (.135, .0006), (-.135, .0006)], lambda a, b, h: W(a, z0 + j * .0065 + b, h), 0, .0004, ink_, .0001, cut=.05, wn=False)
            for j in range(9): a0 = -.115 + j * .028; b0 = z0 + rn.randrange(8) * .00325; plate([(.0052 * math.cos(t), .0040 * math.sin(t)) for t in np.linspace(0, 2 * pi, 10)[:-1]], lambda a, b, h: W(a0 + a, b0 + b, h), 0, .0006, ink_, .0001, wn=False); plate([(.004, 0), (.0056, 0), (.0056, .021), (.004, .021)], lambda a, b, h: W(a0 + a, b0 + b, h), 0, .0006, ink_, .0001, wn=False)
        cyl((-.0, -.012, .195), (.0, .012, .215), .009, nick, .002, 10)
    move(g.o, Matrix.Translation(c + V((0, -.030, .095))) @ rx(-14).to_4x4())
    # ---- streamers and a cockade on the bell's brace
    c = V((rad(.86) * 1.0 + .010, .86, ZB)); 
    for r0, m, h in ((.078, kr, 0), (.056, kw, .006), (.034, kb, .012)): L = [((r0 * (1 + .07 * math.cos(16 * t))) * math.cos(t), (r0 * (1 + .07 * math.cos(16 * t))) * math.sin(t)) for t in np.linspace(0, 2 * pi, 97)[:-1]]; plate(L, lambda a, b, z: (c.x + h + z, c.y + a, c.z + b), 0, .007, m, .002, sharp=60)
    plate(star(.022), lambda a, b, z: (c.x + .018 + z, c.y + a, c.z + b), 0, .005, brass, .001)
    for i, (m, a) in enumerate(((kr, -14), (kb, 12))): plate([(-.022, 0), (.022, 0), (.026, -.20), (.0, -.17), (-.026, -.20)], lambda u, v, z: (c.x + .002 + z + .02 * math.sin(v * 22 + i), c.y + u * math.cos(math.radians(a)) - v * math.sin(math.radians(a)), c.z - .05 + v * math.cos(math.radians(a))), 0, .004, m, .001, cut=.03, sharp=80)
def blast(s, n=420, sp=17, y=None, reach=(1.5, 6.5), gain=1, w=.0045):
    o = V((0, y or YM - .25, ZB)); r = s.r
    for i in range(n):
        d = s.dirn((0, 1, .03), sp); v = d * r.uniform(*reach); t = .03 + r.random() * .40; p = o + V((d.x, 0, d.z)) * .25; s.fly(p, v, t * .72, t + .02, w, GOLD if i % 3 else cols([CR, CW, CB][i % 9 // 3], k=7), 1.2, 1.6, 6, gain)
        if i % 6 == 0: X = p + v * ((1 - math.exp(-1.6 * t)) / 1.6); s.dot(X, w * 1.9, tuple(9 * x + 3 for x in [CR, CW, CB][i % 18 // 6]))
def hero(size, smp, th, out):
    build(0); s = Sparks(4); blast(s, 420, 24, None, (.6, 3.6), 1, .0030); s.make(); ground(-.76, (1.6, 4.8), (0, .4)); world((.055, .045, .05), 1)
    lamp((3.0, .4, 2.6), (0, .3, .1), 150, 1.4, (1, .76, .48)); lamp((-2.2, -2.4, 2.0), (0, 0, .2), 110, 1.2, (.42, .58, 1)); lamp((2.6, 3.0, .0), (0, 1, 0), 30, 1.4, (1, .60, .32)); lamp((-1.6, 2.6, 2.6), (0, .6, .3), 80, .8, (1, .62, .3)); lamp((3.4, -1.6, .6), (0, -.4, 0), 60, 1.8, (1, .7, .45)); lamp((2.2, .4, -.5), (0, .3, .1), 16, 1.6, (1, .55, .28))
    lamp((0, YM - .35, ZB), 0, 5, .06, (1, .50, .16), 'POINT'); lamp((0, YM + .35, ZB - .1), 0, 13, .06, (1, .55, .2), 'POINT')
    lamp((.4, 1.95, -.38), 0, 26, .10, (1, .48, .16), 'POINT')
    camera((3.35, 2.75, 1.0), (0, .52, .12), 41.5, 4.2, 5.6); picture(out, size, smp, th, 1.0, seed=8)
def first(size, smp, th, out):
    build(.0); world((.012, .016, .035), 1); street(); sk, sl = SKIN(), SLEEVE((.05, .08, .05)); arm((0, -.56, -.50), (.36, -1, -.5), sk, sl, .32); arm((0, .42, -.20), (-.85, -1, -.36), sk, sl, .32); s = Sparks(6); blast(s, 620, 19, None, (3, 15), 1, .008)
    for c, k in (((-1.2, 10, 2.4), CR), ((.5, 12, 3.6), CG), ((-3.2, 13, 2.9), CB), ((2.4, 14, 2.8), CW)): s.burst(c, 1.5, 54, tuple(x * 5 for x in k), .02)
    s.make(); lamp((0, YM + .5, ZB), 0, 14, .06, (1, .55, .2), 'POINT'); lamp((-.6, 7, 1.0), 0, 700, .3, (1, .55, .25), 'POINT'); lamp((-1.6, -2.0, 2.0), (0, .2, .2), 75, .8, (1, .80, .58)); lamp((2.5, -1, 2.2), (0, .5, 0), 25, 1, (.5, .65, 1)); fp((-.68, -1.60, 1.10), (.08, 0, -.22), 60); picture(out, size, smp, th, 1.0, back=False)
if __name__ == '__main__':
    begin(); v = arg('view', 'hero'); w, h = (int(x) for x in arg('size', '480x320').split('x')); smp = int(arg('s', 12)); (hero if v == 'hero' else first)((w, h), smp, int(arg('t', 1)), arg('out', HERE + f'/work/{os.path.basename(__file__)[:-3]}_{v}.png'))
