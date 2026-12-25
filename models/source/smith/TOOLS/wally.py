"""Wally as a plush: the walrus of the night-light, sewn. The body sits with its back against the wall (bench's frame); the head has its own frame, origin at the neck, its face to +z."""
from stuff import *
from small import M, _m
FUR, DARK, PALE, CREAM = (150, 104, 74), (116, 78, 56), (216, 180, 146), (224, 200, 160)
AT = C(4.15, .63, -2.78); NECK = np.array((0, .545, -.045)); LEAN = R(-.07)          # what sits, sits a little back

def plush(name, base, A, seams=(), patch=None, bare=(), seed=0., nap=1., extra=None):
    """Short pile, combed this way and that, thin where he was held; seams(n, X) -> (distance to the line, way along it) with thread."""
    n = Mix(name); b = np.array(lin(base)); X = n.xyz(n.room((1, 1, 1), A)); v = n.room((1, 1, 1), A); big = n.noise(3.2, v, 4, .6, .5, seed); w0 = n.noise(4.5, v, 2, .5, 0, seed + 9, 'Color'); wv = n.new('ShaderNodeVectorMath', operation='MULTIPLY_ADD'); n.to(w0, wv.inputs[0]); wv.inputs[1].default_value = (.05, .05, .05); n.to(n.room((1, .30, 1), A), wv.inputs[2]); tuft = n.step(n.noise(52, wv.outputs[0], 2, .6, .3, seed + 1), .30, .70); fine = n.step(n.noise(110, wv.outputs[0], 2, .7, 0, seed + 2), .30, .70)
    c = n.new_mix(b, n.add(.44, n.add(n.mul(big, .36), n.add(n.mul(tuft, .42), n.mul(fine, .34))))); h = n.mul(n.add(n.mul(tuft, .8), n.mul(fine, .5)), nap); ro = .96
    # threadbare: the weave looks through, paler
    if bare:
        q = 0.
        for x, y, z, r in bare: d = n.new('ShaderNodeVectorMath', operation='DISTANCE'); n.to(v, d.inputs[0]); d.inputs[1].default_value = (x, y, z); q = n.math('MAXIMUM', q, n.step(n.add(d.outputs['Value'], n.mul(n.sub(n.noise(9, v, 4, .65, .4, seed + 4), .5), r * 1.3)), r, r * .55))
        w = n.math('MAXIMUM', n.math('SINE', n.mul(n.add(X[0], X[2]), 480.)), n.math('SINE', n.mul(X[1], 480.))); c = n.mix(c, n.new_mix(np.minimum(b * 1.65 + .03, .9), n.add(.86, n.mul(w, .16))), n.mul(q, .62)); h = n.mix(n.grey(h), n.grey(n.mul(w, .3)), q); h = n.xyz(h)[0]
    if patch: c, h = patch(n, X, c, h)
    for f in seams:
        d, along, thread = f(n, X); d = n.math('ABSOLUTE', d); h = n.sub(h, n.mul(n.step(d, .016, .002), 2.6)); c = n.new_mix(c, n.sub(1., n.mul(n.step(d, .011, .003), .45))); s = n.mul(n.step(d, .0135, .0105), n.step(n.math('PINGPONG', n.mul(along, 24.), .5), .17, .11)); c = n.mix(c, lin(*thread), n.mul(s, .92)); h = n.add(h, n.mul(s, 1.5))
    if extra: c, h = extra(n, X, c, h)
    dirt = n.mul(n.step(n.noise(2.6, v, 5, .65, .4, seed + 6), .54, .74), .38); c = n.new_mix(c, n.sub(1., dirt)); return n.done(c, ro, 0., h, .008)

def body_f(P):
    Q = np.stack([np.abs(P[..., 0]), P[..., 1], P[..., 2]], -1); d = d_egg(P, (0, .235, -.02), (.300, .275, .265)); d = melt(d, d_egg(P, (0, .235, .075), (.245, .215, .215)), .06); d = melt(d, d_egg(P, (0, .43, -.045), (.205, .150, .175)), .10); d = melt(d, d_egg(Q, (.205, .405, .005), (.085, .085, .085)), .07); return np.maximum(d, .012 - P[..., 1])
def neck_f(P): return d_egg(P, (0, .520, -.045), (.150, .085, .140))
def arm_f(P):
    Q = np.stack([np.abs(P[..., 0]), P[..., 1], P[..., 2]], -1); d = d_line(Q, (.222, .420, .005), (.325, .290, .085), .068, .060); d = melt(d, d_line(Q, (.325, .290, .085), (.205, .205, .285), .058, .046), .045); m = R(0, .50, 0) @ R(.50, 0, .16); d = melt(d, d_egg(Q, (.130, .180, .345), (.092, .043, .084), m), .045)
    for x, y, z in ((.060, .196, .368), (.070, .160, .400), (.112, .134, .418)): d = melt(d, d_egg(Q, (x, y, z), (.038, .032, .034)), .030)      # three soft fingers
    return d
def foot_f(P):
    Q = np.stack([np.abs(P[..., 0]), P[..., 1], P[..., 2]], -1); d = d_egg(Q, (.170, .080, .190), (.100, .074, .160)); d = melt(d, d_egg(Q, (.232, .076, .385), (.118, .052, .140), R(0, .40, 0)), .06)
    for x, z in ((.180, .515), (.262, .512), (.338, .470)): d = melt(d, d_egg(Q, (x, .076, z), (.050, .044, .062), R(0, .4, 0)), .03)
    return np.maximum(d, .010 - P[..., 1])
def turned(f): L = np.linalg.inv(LEAN); return lambda P: f(P @ L[:3, :3].T)

def body():
    A = AT; B = AT @ LEAN; o = []
    def middle(n, X): return n.add(X[0], n.mul(n.math('SINE', n.mul(X[1], 23.)), .0016)), n.add(X[1], n.mul(X[2], .6)), (188, 144, 104)
    def oval(n, X):         # the belly's cloth is let in: a line all round it
        a, b_ = n.math('DIVIDE', X[0], .195), n.math('DIVIDE', n.sub(X[1], .235), .205); r = n.math('SQRT', n.add(n.mul(a, a), n.mul(b_, b_))); front = n.step(X[2], .02, .05); return n.add(n.mul(n.sub(r, 1.), .19), n.mul(n.sub(1., front), 9.)), n.mul(n.math('ARCTAN2', a, b_), .2), (112, 72, 48)
    def belly(n, X, c, h):
        a, b_ = n.math('DIVIDE', X[0], .195), n.math('DIVIDE', n.sub(X[1], .235), .205); r = n.math('SQRT', n.add(n.mul(a, a), n.mul(b_, b_))); q = n.mul(n.step(r, 1.005, .995), n.step(X[2], .02, .05)); f = n.noise(46, None, 3, .7, .3, 3); k = n.new_mix(lin(*CREAM), n.add(.66, n.add(n.mul(f, .3), n.mul(n.noise(4, None, 4, .6, .3, 8), .36)))); c = n.mix(c, k, q)
        # a patch from another cloth, sewn on by somebody who meant well
        u, w = n.sub(n.add(X[0], n.mul(X[1], .18)), .118), n.sub(n.sub(X[1], n.mul(X[0], .18)), .275); e = n.math('MAXIMUM', n.math('ABSOLUTE', u), n.math('ABSOLUTE', w)); m = n.mul(n.step(e, .062, .059), n.step(X[2], .02, .05)); ch = n.add(n.step(n.math('PINGPONG', n.mul(u, 24.), .5), .23, .27), n.step(n.math('PINGPONG', n.mul(w, 24.), .5), .23, .27)); pc = n.mix(lin(58, 84, 118), lin(212, 204, 182), n.mul(ch, .5)); pc = n.new_mix(pc, n.add(.8, n.mul(n.noise(60, None, 2), .4))); c = n.mix(c, pc, m); h = n.mix(n.grey(h), n.grey(n.add(1.1, n.mul(n.noise(80, None, 2), .3))), m); h = n.xyz(h)[0]
        al = n.math('MINIMUM', n.math('ABSOLUTE', u), n.math('ABSOLUTE', w)); al = n.add(u, w); st = n.mul(n.mul(n.step(n.math('ABSOLUTE', n.sub(e, .060)), .013, .010), n.step(n.math('PINGPONG', n.mul(al, 15.), .5), .33, .40)), n.step(X[2], .02, .05)); c = n.mix(c, lin(206, 92, 52), st); h = n.add(h, n.mul(st, 1.2)); return c, h
    F1 = plush('plushbody', FUR, B, (middle, oval), belly, ((-.17, .42, .13, .07), (.26, .10, .05, .08), (-.10, .10, .29, .07)), 2.)
    o.append(skin('body', body_f, (-.36, .0, -.34), (.36, .62, .36), .0605, F1, B, keep=lambda M_: (M_[:, 1] > .018) & (neck_f(M_) > -.02), weight=1.15, angle=75)); o[-1]['angle'] = 75; dens(o[-1], lambda c, n: .45 if n[2] < -.45 else 1.)
    N_ = plush('plushneck', DARK, B, seed=5.); o.append(skin('neck', neck_f, (-.2, .40, -.24), (.2, .64, .16), .058, N_, B, keep=lambda M_: body_f(M_) > -.02, weight=.7))
    def side(n, X): return n.sub(X[1], n.add(.135, n.mul(n.math('ABSOLUTE', X[0]), .0))), X[0], (84, 54, 38)
    def fingers(n, X, c, h):
        q = 0.
        for (x0, y0), (x1, y1) in (((.052, .176), (.112, .186)), ((.082, .142), (.132, .164))):
            ux, uy = x1 - x0, y1 - y0; l = math.hypot(ux, uy); ux, uy = ux / l, uy / l; dx, dy = n.sub(n.math('ABSOLUTE', X[0]), x0), n.sub(X[1], y0); al = n.add(n.mul(dx, ux), n.mul(dy, uy)); ac = n.math('ABSOLUTE', n.sub(n.mul(dx, uy), n.mul(dy, ux))); q = n.math('MAXIMUM', q, n.mul(n.step(ac, .0075, .0048), n.mul(n.step(al, -.03, -.02), n.step(al, l + .004, l))))
        q = n.mul(q, n.step(X[2], .33, .345)); return n.mix(c, lin(60, 38, 28), n.mul(q, .9)), n.sub(h, n.mul(q, 2.2))
    F2 = plush('plusharm', DARK, B, (), None, ((.17, .22, .33, .05), (-.33, .30, .14, .05)), 7., extra=fingers); o.append(skin('arms', arm_f, (-.4405, .06, -.12), (.4405, .52, .50), (.0489, .0455, .047), F2, B, keep=lambda M_: body_f(M_) > -.022, weight=1.15, angle=75)); o[-1]['angle'] = 75
    # feet: they lie on the shelf, so they do not lean
    def toes(n, X, c, h):
        q = 0.
        for x0, z0 in ((.221, .47), (.300, .455)): dx = n.sub(n.sub(n.math('ABSOLUTE', X[0]), x0), n.mul(n.sub(X[2], z0), .42)); q = n.math('MAXIMUM', q, n.mul(n.step(n.math('ABSOLUTE', dx), .0085, .0055), n.step(X[2], .435, .45)))
        c = n.mix(c, lin(60, 38, 28), n.mul(q, .9)); return c, n.sub(h, n.mul(q, 2.2))
    F3 = plush('plushfoot', DARK, A, (), None, ((.24, .14, .40, .07), (-.30, .13, .42, .06)), 11., extra=toes); o.append(skin('feet', foot_f, (-.48, .0, .0), (.48, .20, .62), (.055, .046, .055), F3, A, keep=lambda M_: (turned(body_f)(M_) > -.02) & (M_[:, 1] > .016), weight=1.15, angle=75)); o[-1]['angle'] = 75
    # the little flag in his seam
    n = Mix('flag'); T = n.done(n.pic('tag'), .85, 0., n.noise(90, None, 2), .003); V = [(0, 0, 0), (.115, -.012, .012), (.110, .056, .016), (0, .066, 0)]; U = [(0, 0), (1, 0), (1, 1), (0, 1)]; Vb = [(x, y, z - .005) for x, y, z in V]
    o.append(mesh('flag', V + Vb, [(0, 1, 2, 3), (7, 6, 5, 4)], T, B @ C(.292, .150, .045) @ R(0, -.25, -.12), angle=30, uv=[U, U[::-1]], weighted=False, weight=1.3)); return o

# ── the head ──
EY = (.112, .262, .205)
def head_f(P):
    Q = np.stack([np.abs(P[..., 0]), P[..., 1], P[..., 2]], -1); d = d_egg(P, (0, .205, .015), (.268, .222, .245)); d = melt(d, d_egg(Q, (.140, .130, .110), (.108, .095, .105)), .06); d = melt(d, d_egg(Q, (.105, .322, .165), (.075, .034, .055)), .04); return d
def muzzle_f(P):
    Q = np.stack([np.abs(P[..., 0]), P[..., 1], P[..., 2]], -1); d = d_egg(Q, (.083, .132, .258), (.108, .090, .092)); return melt(d, d_egg(P, (0, .150, .24), (.06, .075, .085)), .018)
def chin_f(P): return d_egg(P, (0, .045, .225), (.078, .052, .070))
DOTS = [(u, y) for y, us in ((.170, (.078, .112, .146)), (.132, (.064, .098, .132, .162)), (.094, (.078, .112, .144))) for u in us]
def head():
    A = np.eye(4); o = []
    def middle(n, X): return n.add(X[0], n.mul(n.math('SINE', n.mul(n.add(X[1], X[2]), 21.)), .002)), n.add(n.sub(X[1], X[2]), n.mul(n.math('MINIMUM', X[2], 0.), 0.)), (188, 144, 104)
    def across(n, X): q = n.sub(n.add(X[2], n.mul(X[1], .12)), -.015); return q, n.add(X[0], n.mul(X[1], .8)), (188, 144, 104)
    F1 = plush('plushhead', FUR, A, (middle, across), None, ((.10, .42, .05, .10), (-.21, .20, .14, .07), (.0, .36, -.14, .10)), 3.)
    o.append(skin('head', head_f, (-.33, -.07, -.28), (.33, .47, .33), .050, F1, A, keep=lambda V: muzzle_f(V) > -.022, weight=1.1, angle=75)); o[-1]['angle'] = 75; dens(o[-1], lambda c, n: .6 if n[2] < -.4 or n[1] < -.6 else 1.)
    def snout(n, X, c, h):
        ax = n.math('ABSOLUTE', X[0]); d = 0.
        for u, y in DOTS: d = n.math('MAXIMUM', d, n.step(n.math('SQRT', n.add(n.math('POWER', n.sub(ax, u), 2.), n.math('POWER', n.sub(X[1], y), 2.))), .0072, .0045))
        c = n.mix(c, lin(70, 44, 32), n.mul(d, .92)); h = n.sub(h, n.mul(d, 1.8)); m = n.mul(n.step(ax, .0085, .0045), n.step(X[1], .178, .165)); c = n.mix(c, lin(58, 36, 28), m); h = n.sub(h, n.mul(n.step(ax, .02, .004), 2.)); return n.mix(c, lin(204, 128, 104), n.mul(n.mul(n.step(ax, .10, .17), n.step(X[1], .10, .16)), .30)), h
    o.append(skin('muzzle', muzzle_f, (-.22, .01, .12), (.22, .26, .38), .0395, plush('plushmuzzle', PALE, A, (), None, ((-.12, .19, .33, .05),), 8., .7, snout), A, keep=lambda V: head_f(V) > -.018, weight=1.5)); o.append(skin('chin', chin_f, (-.1, -.02, .12), (.1, .11, .32), .036, plush('plushchin', (196, 142, 114), A, (), None, (), 12., .7), A, keep=lambda V: (head_f(V) > -.015) & (muzzle_f(V) > -.012), weight=.9))
    # nose: a satin triangle, stitched
    n = Mix('satin'); X = n.xyz(n.P); t = n.math('SINE', n.mul(n.xyz(n.room())[0], 520.)); c = n.new_mix(lin(46, 32, 30), n.add(.8, n.mul(t, .35))); NO = n.done(c, .38, 0., t, .004); o.append(egg('nose', (.118, .080, .078), C(0, .214, .334) @ R(-.32), NO, 10, 7, weight=1.3))
    # eyes: coat buttons with four holes and a cross of thread
    BU = Mix('button'); 
    for s in (-1, 1):
        E_ = C(s * EY[0], EY[1], EY[2]); nv = np.array((s * .32, .16, 1.)); nv /= np.linalg.norm(nv); p = np.array((s * EY[0], EY[1], .10))
        for _ in range(60): p = p + nv * max(-float(head_f(p[None])[0]), 0) * .7 if head_f(p[None])[0] < 0 else p
        E_ = look(p - nv * .004, p + nv, (0, 1, 0)); n = Mix('button%d' % s); X = n.xyz(n.room((1, 1, 1), E_)); hole = 0.
        for a in (-1, 1): hole = n.math('MAXIMUM', hole, n.step(n.math('SQRT', n.add(n.math('POWER', n.sub(X[0], a * .0145), 2.), n.math('POWER', X[2], 2.))), .0085, .0055))
        r = n.math('SQRT', n.add(n.math('POWER', X[0], 2.), n.math('POWER', X[2], 2.))); th = n.mul(n.step(n.math('ABSOLUTE', X[2]), .0066, .0048), n.step(n.math('ABSOLUTE', X[0]), .0165, .0145)); gl = n.math('MAXIMUM', 0., 0.)
        c = n.new_mix(lin(30, 24, 26), n.add(.75, n.mul(n.noise(7, None, 4), .5))); c = n.mix(c, lin(6, 5, 5), hole); c = n.mix(c, lin(110, 72, 46), th)
        # a light in it, so that he looks at you
        up = np.linalg.inv(E_)[:3, :3] @ np.array((-.45, .85, 0)); g = n.math('SQRT', n.add(n.math('POWER', n.sub(X[0], up[0] * .031), 2.), n.math('POWER', n.sub(X[2], up[2] * .031), 2.))); q = n.step(g, .0165, .0130); g2 = n.math('SQRT', n.add(n.math('POWER', n.add(X[0], up[0] * .034), 2.), n.math('POWER', n.add(X[2], up[2] * .034), 2.))); q = n.math('MAXIMUM', q, n.mul(n.step(g2, .0085, .006), .8)); c = n.mix(c, (.92, .91, .88), q); m = n.done(c, n.add(.13, n.mul(th, .6)), 0., n.add(n.mul(n.step(r, .036, .042), .6), n.sub(n.mul(th, .7), n.mul(hole, 1.))), .008)
        o.append(lathe('eye%d' % s, [(.057, -.004), (.060, .008), (.054, .018), (.040, .0185), (.036, .014), (0, .015)], E_, m, 16, 50, weight=1.7))
        # brow: a felt strip over the button
        FE = M('felt', lambda: plush('felt', (92, 62, 44), A, seed=14., nap=.5)); q0 = [p + nv * .008 + np.array((s * (k * .050 - .004), .084 - .016 * k * k - .011 * k, -.012 * k * k - .024)) for k in (-1., -.35, .35, 1.)]; o.append(tube('brow%d' % s, q0, [.007, .0135, .0135, .007], FE, 6, A, smooth=1, weight=.8))
    # tusks: two halves of felt, a line of blanket stitch where they meet
    n = Mix('feltivory'); X = n.xyz(n.room()); b = np.array(lin(236, 226, 200)); f = n.noise(60, None, 3, .7, .4, 3); c = n.new_mix(b, n.add(.70, n.add(n.mul(f, .28), n.mul(n.noise(6, None, 4), .24)))); c = n.mix(c, lin(168, 134, 92), n.mul(n.step(X[1], -.02, .07), .65)); mid = n.math('ABSOLUTE', n.sub(n.math('ABSOLUTE', X[0]), n.add(.088, n.mul(X[1], -.10)))); s_ = n.math('MAXIMUM', n.step(mid, .0036, .0024), n.mul(n.step(mid, .0135, .011), n.step(n.math('PINGPONG', n.mul(X[1], 32.), .5), .10, .06))); c = n.mix(c, lin(178, 138, 92), n.mul(s_, .85)); I = n.done(c, .92, 0., n.add(n.mul(f, .6), n.mul(s_, -.7)), .005)
    for s in (-1, 1): o.append(tube('tusk%d' % s, [(s * .070, .085, .285), (s * .080, .035, .325), (s * .090, -.030, .347), (s * .098, -.095, .350), (s * .099, -.140, .340), (s * .097, -.166, .330)], [.036, .040, .037, .029, .019, .009], I, 8, A, smooth=1, weight=1.5, ends=2))
    W = M('thread', lambda: plastic('thread', (232, 220, 194), .8, .2))
    for s in (-1, 1):
        for i, (y, d, l) in enumerate(((.170, .15, .165), (.132, .01, .19), (.094, -.15, .16))): o.append(tube('w%d%d' % (s, i), [(s * .150, y, .325), (s * (.155 + l * .5), y + d * .24 + .010, .322), (s * (.150 + l), y + d * .72 - .016, .270)], [.0068, .0062, .0045], W, 4, A, weight=.4, ends=2))
    return o
