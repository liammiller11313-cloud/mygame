from lib import *
W, H0, R0, L0, L1 = .56, .34, .28, -.12, 1.34       # width, straight side, dome, back, front
def arch(d=0, n=16, h=H0):
    r = R0 - d; P = [(-r, d), (r, d), (r, h)]; return P + [(r * math.cos(pi * i / n), h + r * math.sin(pi * i / n)) for i in range(1, n)] + [(-r, h)]
def build(fire=0):
    def stripes(q):
        sep = q.n('ShaderNodeSeparateXYZ'); q.L.new(q.pos, sep.inputs[0]); z = sep.outputs['Z']; wob = q.math('MULTIPLY', q.math('SUBTRACT', q.noise(6, 2, .5, 8), .5), .012); z = q.math('ADD', z, wob)
        s = q.math('GREATER_THAN', q.math('FRACT', q.math('DIVIDE', z, .117)), .5); c = q.mix(s, (.60, .53, .42), (.50, .035, .025)); return q.mix(q.math('GREATER_THAN', z, .292), c, (.035, .075, .20))
    tin = metal('tin', (.50, .51, .50), .34, 3, .6, .32, dent=.10); body = paint('body', None, 5, (.45, .45, .44), 1.12, .30, .45, .45, .9, col2=stripes, bump=.5); blue = paint('blue', (.035, .075, .20), 6, (.45, .45, .44), 1.1, .3, rust=.45); red = paint('red', (.62, .03, .02), 7, (.45, .45, .44), 1.0, .1, .38, .3)
    tin2 = plain('tin2', (.40, .39, .36), .42, .9, 5, .22, .7, .15, 7, edge=(.75, .73, .68))
    inner = plain('inner', (.10, .085, .07), .7, .3, dirt=.8); iron = metal('iron', (.16, .15, .14), .5, 9, .6, .45); brass = metal('brass', (.72, .47, .17), .28, 10, .7); dark = plain('dark', (.012, .01, .009), .8)
    pine = wood('pine', (.36, .23, .13), (.19, .115, .062), 4, 'Y', .7, 0, .5, (.55, .40, .25)); cedar = wood('cedar', (.23, .17, .125), (.10, .068, .046), 14, 'Z', .85, 0, .6, (.36, .27, .19)); tape = plain('tape', (.028, .027, .026), .55, f=60, var=.4, bump=.4, edge=(.16, .15, .14)); card = plain('card', (.42, .29, .17), .85, f=40, var=.15, stretch=(1, .1, 1)); white = ink('white', (.80, .74, .60), 3, .40)
    T = lambda a, b, h: (a, h, b)
    # the box: a shell with pressed beads, a rolled lip
    plate(arch(), T, L0, L1, body, .004, [arch(.014)[::-1]], 'shell'); 
    for y in (L0 + .035, L0 + .20, L1 - .20, L1 - .05): tube([(a, y, b) for a, b in arch(-.002)], .0135, body if y < 1 else tin, 10, 'bead', True, flat=(1, .8))
    tube([(a, L1, b) for a, b in arch(.004)], .017, tin, 10, 'lip', True); plate(arch(.012), T, L0 + .004, L0 + .02, tin, .004, name='back'); plate(arch(.045), T, L0 - .012, L0 + .006, blue, .008, name='back2'); box((.52, L1 - L0 - .04, .01), (0, (L0 + L1) / 2, .022), inner, 0); plate(arch(.016), T, .55, .56, inner, .002, name='bulk')
    # what is inside: tubes of card, seven of them, rockets in them
    P = [(0, .335)] + [(.158 * math.cos(math.radians(a)), .335 + .158 * math.sin(math.radians(a))) for a in (30, 90, 150, 210, 270, 330)]; nose = [red, paint('nw', (.72, .68, .58), 21, chips=.1, rust=0), paint('nb', (.03, .10, .42), 22, chips=.15, rust=0)]
    for i, (a, b) in enumerate(P):
        lathe([(.56, .066), (1.265, .066), (1.27, .072), (1.27, .079), (.56, .079)], card, (a, 0, b), seg=24, name='tube')
        if i == 2 and fire is not None: continue
        m = nose[i % 3]; m2 = nose[(i + 1) % 3]; y = 1.16 + (.03 * ((i * 7) % 3)); lathe([(.7, .05), (y, .05)], m2, (a, 0, b), seg=18); lathe([(y, .058), (y + .03, .056), (y + .10, .034), (y + .155, .008), (y + .16, .001)], m, (a, 0, b), seg=20, name='nose')
        tube(smooth([(a + .045, 1.10, b + .03), (a + .055, 1.24, b + .045), (a + .06, 1.31, b + .02 + .02 * (i % 2)), (a + .05, 1.35, b - .015)]), .0045, plain('fuse', (.32, .36, .20), .9), 6)
    # door: hangs open, hinged below; its inside is seen
    with Group() as g:
        plate(arch(-.012), T, 0, .012, tin2, .004, name='door'); tube([(a, .004, b) for a, b in arch(-.012)], .016, blue, 10, 'rim', True); plate(arch(.06), T, .010, .020, blue, .006, name='panel')
        for s, a0 in (('4', 0),): text(s, .34, lambda a, b, h: (-a, .0225 + h, b + .355), white, HERE + '/fonts/oswald700.ttf', .001, .03)
        text('JULY LANE', .085, lambda a, b, h: (-a, .0225 + h, b + .125), white, 'oswald700', .001, .03, space=1.08)
        plate(rnd([(-.05, .60), (.05, .60), (.05, .70), (-.05, .70)], .02), T, -.004, .008, iron, .003, name='tab'); tube([(-.035, .008, .68), (-.035, .05, .69), (.035, .05, .69), (.035, .008, .68)], .009, iron, 10, 'pull')
    # door plane y=0 (outside +y); open: turned about x at the hinge so that the outside looks down-forward
    move(g.o, Matrix.Translation((0, L1 + .02, .0)) @ rx(-112).to_4x4())
    for x in (-.17, .17): cyl((x - .05, L1 + .02, -.004), (x + .05, L1 + .02, -.004), .018, iron); screw((x, L1 - .06, -.0), (0, 0, -1), .02, iron, dark)
    # catch on the roof
    box((.07, .11, .014), (0, L1 - .035, H0 + R0 + .012), iron, .004); tube([(0, L1 - .07, H0 + R0 + .02), (0, L1 + .0, H0 + R0 + .034), (0, L1 + .045, H0 + R0 + .012)], .012, iron, 10, flat=(2, .7))
    # flag on the right, up
    X = W / 2; cyl((X - .01, .92, .30), (X + .035, .92, .30), .046, iron, .006); screw((X + .034, .92, .30), (1, 0, 0), .024, brass, dark); A = 4
    with Group() as g:
        plate(rnd([(-.028, -.06), (.028, -.06), (.022, .44), (.022, .52), (.20, .52), (.235, .60), (.20, .68), (-.022, .68)], [.02, .02, .0, .0, .012, .012, .012, .012]), lambda a, b, h: (h, a, b), .0, .013, red, .003, name='flag'); star_m = ink('fs', (.85, .80, .68), 12, .36); plate(star(.052), lambda a, b, h: (h, a + .085, b + .60), .0125, .0145, star_m, .0003)
    move(g.o, Matrix.Translation((X + .02, .92, .30)) @ rx(A).to_4x4())
    # painted on the sides
    side = lambda y, z: (lambda a, b, h: (X + .0015 + h, y + a, z + b))
    stencil = ink('sten', (.78, .72, .58), 5, .42)
    for y, z in ((.10, .43), (.36, .43), (.62, .43), (1.05, .43)):
        def dome(a, b, h, y=y, z=z):
            s = z + b; t = max(0, s - H0) / R0; r = R0 + .002 + h; return (r * math.cos(t), y + a, H0 + r * math.sin(t)) if s > H0 else (r, y + a, s)
        for sx in (1, -1): plate(star(.075), (lambda a, b, h, d=dome, sx=sx: (sx * d(a, b, h)[0], d(a, b, h)[1], d(a, b, h)[2])), 0, .0014, stencil, .0002, cut=.03, wn=False)
    for y in (.23, .49, .84):
        def top(a, b, h, y=y): t = .98 + b / R0; r = R0 + .002 + h; return (r * math.cos(t), y + a, H0 + r * math.sin(t))
        for sx in (1, -1): plate(star(.066), (lambda a, b, h, d=top, sx=sx: (sx * d(a, b, h)[0], d(a, b, h)[1], d(a, b, h)[2])), 0, .0014, stencil, .0002, cut=.03, wn=False)
    # house numbers, nailed plate
    pl = plate(rnd([(-.225, -.075), (.225, -.075), (.225, .075), (-.225, .075)], .02), side(.36, .15), 0, .012, paint('plate', (.70, .64, .50), 15, chips=.45, rust=.7), .004, name='plate'); blk = ink('blk', (.02, .018, .016), 7, .36); text('4 JULY LN', .098, (lambda a, b, h: (X + .0135 + h, .36 + a, .150 + b)), blk, 'oswald700', .0008, space=1.03)
    for y in (.158, .562): screw((X + .012, y, .15), (1, 0, 0), .012, iron, dark, 40)
    bk = lambda a, b, h: (a, L0 - .0125 - h, b); wh = ink('wh', (.85, .80, .66), 9, .40, f=30)
    text('RETURN', .088, lambda a, b, h: bk(a, .255 + b, h), wh, 'oswald700', .0006, space=1.1); text('TO', .045, lambda a, b, h: bk(a, .184 + b, h), wh, 'oswald700', .0006, space=1.2); text('SENDER', .088, lambda a, b, h: bk(a, .112 + b, h), wh, 'oswald700', .0006, space=1.1)
    for a in (-.10, .10): plate(rnd([(-.05, -.004), (.05, -.004), (.05, .004), (-.05, .004)], .001), lambda x, b, h, a=a: bk(a + x, .184 + b, h), 0, .0008, wh, .0001)
    for i in range(6): t = math.radians(-20 + 44 * i); screw((.215 * math.cos(t), L0 - .010, .335 + .215 * math.sin(t)), (0, -1, 0), .012, iron, dark, 33 * i) if i in (0, 1, 3, 4) else None
    # the plank below: a stock sawn from a two by four
    S = [(-1.42, -.44), (-1.24, -.46), (-.62, -.20), (-.30, -.155), (1.22, -.155), (1.28, -.09), (1.28, -.022), (-.42, -.022), (-.60, -.04), (-1.10, -.09), (-1.40, -.11)]
    plate(rnd(S, [.03, .03, .1, .05, .04, .02, .01, .02, .1, .1, .03]), lambda a, b, h: (h, a, b), -.085, .085, pine, .014, name='stock', seg=3); plate(rnd([(-1.455, -.445), (-1.415, -.445), (-1.395, -.105), (-1.435, -.105)], .012), lambda a, b, h: (h, a, b), -.078, .078, plain('rubber', (.13, .035, .025), .8, f=60, var=.3), .012, name='pad')
    for i, y in enumerate((-1.18, -1.115, -1.05, -.985)): z0, z1 = -.435 + (y + 1.24) * .42, -.098 + .1 * (y + 1.18); tube(rr((0, y, (z0 + z1) / 2), .087, abs(z1 - z0) / 2 + .003, .03 * (-1) ** i), .034, tape, 8, 'wrap', True, flat=(.18, 1), up=(0, 1, 0), sharp=60)
    for y in (.0, .52, 1.10):       # iron straps and bolts
        box((.60, .06, .016), (0, y, -.012), iron, .004)
        for sx in (-1, 1): box((.014, .06, .10), (sx * .294, y, .032), iron, .004); screw((sx * .301, y, .045), (sx, 0, 0), .020, brass if y == .52 else iron, dark, 60)
        cyl((0, y, -.175), (0, y, -.150), .032, iron, .005, 6); cyl((0, y, -.195), (0, y, -.17), .015, iron, .003, 12)
    # front hand: the rest of the post, sawn off, a nail and wire still in it
    with Group() as g: 
        plate(rnd([(-.105, -.56), (.105, -.49), (.105, 0), (-.105, 0)], .012), lambda a, b, h: (h, a, b), -.105, .105, cedar, .016, name='post', seg=3)
        for z in (-.12, -.14, -.163): tube(rr2((0, 0, z), .112, .02), .0055, iron, 6, 'wire', True)
        tube(smooth([(.112, .03, -.14), (.16, .06, -.12), (.19, .04, -.17), (.17, .0, -.20)]), .0055, iron, 6); cyl((.10, -.05, -.30), (.135, -.055, -.295), .007, iron, .002, 8)
        for i in range(4): box((.004, .008, .085), (.1055, -.055 + i * .026, -.40), dark, 0, rx(4 * (-1) ** i))
        text('NORTH 4', .062, lambda a, b, h: (.1055 + h, .0 + a, -.235 + b), ink('ns', (.75, .70, .56), 8, .36), 'oswald700', .0008, space=1.05)
        box((.004, .13, .008), (.1055, -.015, -.40), dark, 0, rx(28))
    move(g.o, Matrix.Translation((0, .80, -.15)) @ rx(-7).to_4x4())
    # grip: a hammer handle; the trigger is the hook of a screen door; guard of strap iron
    with Group() as g:
        w2 = wood('hick', (.40, .16, .055), (.20, .07, .022), 9, 'Z', .35, .5, .6, (.60, .33, .15)); PG = smooth([(0, 0, .04), (0, -.012, -.10), (0, -.035, -.22), (0, -.06, -.34), (0, -.075, -.40)]); tube(PG, lambda s: .062 + .012 * math.sin(s * 5) + .012 * s, w2, 20, 'grip', flat=(.88, 1.15)); 
        for k in range(6): c = PG[13 + 2 * k]; tube(rr3(c, .064, .080), .0125, tape, 8, 'gt', True)
    move(g.o, Matrix.Translation((0, -.36, -.17)))
    tube(smooth([(0, -.30, -.16), (0, -.24, -.30), (0, -.12, -.36), (0, .02, -.33), (0, .06, -.17)]), .011, iron, 10, 'guard', flat=(2.6, .7), up=(1, 0, 0)) if 0 else tube(smooth([(0, -.31, -.25), (0, -.22, -.345), (0, -.08, -.345), (0, .0, -.28), (0, .02, -.16)]), .012, iron, 10, 'guard', flat=(1, 2.2), up=(1, 0, 0)); tube(smooth([(0, -.13, -.16), (0, -.12, -.22), (0, -.14, -.27), (0, -.115, -.31)]), .014, brass, 10, 'trig')
    tube(smooth([(.09, -.12, -.12), (.10, .05, -.085), (.10, .40, -.10), (.10, .75, -.09), (.10, 1.12, -.10), (.13, 1.30, -.03)]), .006, iron, 6, 'pullwire')
    for y in (.08, .42, .70, 1.0): tube([(.085, y, -.115), (.108, y, -.115), (.108, y, -.07), (.085, y, -.07)], .006, brass, 6, 'staple')
    # tallies burnt into the stock
    for i in range(5): box((.006, .010, .085), (.085, -.72 + i * .032, -.135), dark, 0, rx(5 * (-1) ** i))
    box((.006, .17, .010), (.085, -.665, -.135), dark, 0, rx(24)); 
    for i in range(3): box((.006, .010, .085), (.085, -.52 + i * .032, -.105), dark, 0, rx(4 * (-1) ** i))
    # a small brass bell under the back: the mailman's
    lathe([(0, .012), (.012, .03), (.03, .044), (.065, .050), (.095, .062), (.10, .070), (.095, .062), (.06, .04)], brass, (0, L0 - .035, .52), (0, -.25, -1), 28, 'bell', cap=False); tube(smooth([(0, L0 + .01, .56), (0, L0 - .03, .565), (0, L0 - .035, .525)]), .008, iron, 8); cyl((0, L0 - .062, .425), (0, L0 - .058, .44), .014, iron)
def rr(c, hx, hz, tw=0): return [V(c) + V((sx * (hx if a else hx * .8), tw * sx, sz * (hz * .8 if a else hz))) for sx, sz, a in ((1, -1, 1), (1, 1, 1), (1, 1, 0), (-1, 1, 0), (-1, 1, 1), (-1, -1, 1), (-1, -1, 0), (1, -1, 0))]
def rr2(c, h, j): return [V(c) + V((sx * h, sy * h, j * sx * sy)) for sx, sy in ((1, -1), (1, 1), (-1, 1), (-1, -1))]
def rr3(c, a, b): return [V(c) + V((a * math.cos(2 * pi * i / 20), b * math.sin(2 * pi * i / 20), .012 * math.sin(2 * pi * i / 20))) for i in range(20)]
def rocket(at, d, s=1):
    d = V(d).normalized(); at = V(at); r = paint('rn', (.62, .03, .02), 31, chips=.1, rust=0); w = paint('rw', (.72, .68, .58), 32, chips=.1, rust=0); b = paint('rb', (.03, .10, .42), 33, chips=.1, rust=0); st = plain('stick', (.55, .40, .22), .8)
    lathe([(0, .05 * s), (.09 * s, .05 * s)], w, at, d, 20); lathe([(.09 * s, .0505 * s), (.16 * s, .0505 * s)], b, at, d, 20); lathe([(.16 * s, .05 * s), (.22 * s, .05 * s)], w, at, d, 20); lathe([(.22 * s, .058 * s), (.25 * s, .056 * s), (.32 * s, .034 * s), (.375 * s, .008 * s), (.38 * s, .001)], r, at, d, 20); q, u, _ = basis(d); cyl(at + u * .056 * s + d * .18 * s, at + u * .056 * s - d * .55 * s, .009 * s, st, .002, 8)
def trail(s, P, w, col, n=150, spread=.05):
    P = smooth(P, 14); s.path(P, w, [(0, tuple(x * .02 for x in col)), (.6, tuple(x * 2.2 for x in col)), (.9, (8, 5, 2.5)), (1, (16, 13, 9))])
    for i in range(n): t = s.r.random() ** .6; k = min(len(P) - 2, int(t * (len(P) - 1))); d = (P[k] - P[k + 1]).normalized(); v = (d + V([s.r.gauss(0, .45) for _ in range(3)])) * s.r.uniform(.2, .8); s.fly(P[k], v, 0, s.r.uniform(.04, .15), w * .28, GOLD, 1.5, 1.5, 5, .5 + .7 * t)
def hero(size, smp, th, out):
    build(0); s = Sparks(4); a, b = .158 * math.cos(math.radians(90)), .335 + .158; HP = [(0, 1.18, .49), (.0, 1.42, .50), (.13, 1.50, .53), (.14, 1.60, .66), (-.02, 1.66, .80), (-.14, 1.70, .78), (-.12, 1.74, .68), (.02, 1.80, .68), (.08, 1.86, .78)]; HP = [V(p) for p in HP]
    end = HP[-1]; d = V((.30, .52, .50)); rocket(end + d.normalized() * .03, d, .82); trail(s, HP, .011, (1, .35, .05), 170)
    for i in range(60): v = s.dirn((0, 1, .1), 24) * s.r.uniform(1, 3); s.fly((.0, 1.25, .49), v, .02, s.r.uniform(.1, .3), .0035, GOLD, 1.5, 2, 6)
    s.make(); G = -.74; ground(G, (1.6, 4.6), (0, .3)); world((.02, .024, .045), 1)
    lamp((3.2, 1.2, 2.6), (0, .1, .1), 150, 1.4, (1, .76, .48)); lamp((-2.2, -2.4, 2.0), (0, 0, .2), 80, 1.2, (.42, .58, 1)); lamp((1.5, 3.4, .1), (0, 1, 0), 22, 1.2, (1, .55, .28)); lamp((-1.6, 2.6, 2.6), (0, .6, .3), 60, .8, (1, .62, .3)); lamp((.0, .95, .335), 0, 1.4, .05, (1, .5, .15), 'POINT'); lamp(end - d.normalized() * .12, 0, 6, .05, (1, .6, .25), 'POINT'); lamp((.1, 1.5, .25), 0, 13, .04, (1, .50, .18), 'POINT')
    lamp((.5, 1.75, -.25), 0, 26, .10, (1, .48, .16), 'POINT')
    camera((3.15, 3.05, 1.15), (0.02, .61, .17), 45.5, 4.2, 5.6); picture(out, size, smp, th, 1.0, seed=2)
def first(size, smp, th, out):
    build(None); world((.012, .016, .035), 1); street(); sk, sl = SKIN(), SLEEVE((.16, .10, .06)); arm((0, -.40, -.42), (.30, -1, -.55), sk, sl); arm((-.10, .80, -.40), (-1.0, -.85, -.22), sk, sl); s = Sparks(6)
    for c, k in (((-.6, 9, 1.6), CR), ((1.0, 11, 3.4), CW), ((-3.0, 13, 3.6), CB)): s.burst(c, 1.7, 64, tuple(x * 5 for x in k), .022)
    for i, (e, k) in enumerate((((-.15, 6.0, .9), (1, .3, .05)), ((1.6, 7.5, 1.5), (1, .3, .05)), ((-1.3, 5.2, 1.6), (1, .3, .05)))):
        A = V((0, 1.4, .45)); B = V(e); P = [A.lerp(B, t / 9) + V((math.cos(t * 1.5 + i * 2), 0, math.sin(t * 1.5 + i * 2))) * .16 * min(1, t / 3) for t in range(10)]; trail(s, P, .02, k, 120)
    for i in range(70): v = s.dirn((0, 1, .1), 28) * s.r.uniform(1.5, 5); s.fly((.0, 1.35, .42), v, .02, s.r.uniform(.12, .35), .005, GOLD, 1.5, 2, 6)
    s.make(); lamp((-.0, 1.7, .5), 0, 9, .06, (1, .6, .25), 'POINT'); lamp((-.6, 9, 1.6), 0, 700, .3, (1, .3, .2), 'POINT'); lamp((-1.6, -2.4, 1.6), (0, .0, .2), 90, .8, (1, .80, .58)); lamp((2.5, -1, 2.2), (0, .5, 0), 25, 1, (.5, .65, 1)); fp((-.80, -1.85, 1.0), (.10, 0, -.22), 60); picture(out, size, smp, th, 1.0, back=False)
if __name__ == '__main__':
    begin(); v = arg('view', 'hero'); w, h = (int(x) for x in arg('size', '480x320').split('x')); smp = int(arg('s', 12)); (hero if v == 'hero' else first)((w, h), smp, int(arg('t', 1)), arg('out', HERE + f'/work/{os.path.basename(__file__)[:-3]}_{v}.png'))
