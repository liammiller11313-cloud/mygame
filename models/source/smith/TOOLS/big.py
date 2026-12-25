"""The large ones: lamp, vise, tool roll, radio, label maker."""
from stuff import *
from small import M, steel, dark, brass, tin, rubber, _m

# ── the lamp: enamel on iron, on an iron arm that comes out of the wall ──
def lamp(mouth=(-.4, 5.4, .3)):
    x, y0, z = mouth; A = C(x, y0, z); o = []
    green = enamel('lampgreen', (44, 74, 62), (44, 38, 36), .20, .95, 1., dirt=.45, rust=.8, scale=4.6, flake=(.585, .605), r=.06); white = enamel('lampwhite', (224, 218, 200), (52, 42, 38), .22, .95, 6., dirt=.30, rust=.8, scale=4.6, flake=(.60, .62), r=.06, rubs=0.)
    out = [(.690, -.006), (.704, .012), (.690, .034), (.664, .046), (.610, .100), (.520, .190), (.400, .305), (.285, .400), (.205, .468), (.172, .520), (.165, .600), (.150, .625), (.075, .640), (.05, .645)]
    o.append(lathe('shade', out, A, green, 28, 40, weight=1.)); o.append(lathe('inside', [(.150, .600), (.155, .520), (.190, .455), (.270, .385), (.385, .290), (.505, .175), (.595, .085), (.650, .030), (.670, .004), (.690, -.006)], A, white, 28, 40, weight=.8))
    # what holds it: porcelain socket inside, a cap with a loop above
    o.append(lathe('cap', [(.082, .636), (.092, .650), (.088, .70), (.060, .725), (.034, .735), (.030, .78), (0, .782)], A, brass(), 12, 40, weight=.8)); por = plastic('porcelain', (222, 214, 196), .25, .2, .3, 3.); o.append(lathe('socket', [(.055, .36), (.085, .365), (.092, .38), (.092, .47), (.15, .50)], A, por, 12, 40, weight=.6))
    n = Mix('bulb'); X = n.xyz(n.room((1, 1, 1), A)); B = n.done(n.mix(lin(252, 236, 196), lin(255, 214, 140), n.step(X[1], .16, .36)), .18); o.append(lathe('bulb', [(0, .080), (.062, .090), (.108, .128), (.118, .180), (.100, .245), (.066, .305), (.055, .365)], A, B, 12, 180, weight=.7))
    # the cage round it
    W = M('cage', lambda: metal('cage', (128, 128, 126), .34, 15., .5, .8))
    for i in range(6):
        a = i * math.pi / 3 + .26; P = [(r * math.sin(a), y, r * math.cos(a)) for r, y in ((.150, .475), (.215, .36), (.262, .22), (.268, .08), (.225, -.045), (.130, -.115), (.030, -.135))]; o.append(tube('w%d' % i, P, .0125, W, 4, A, ends=False, weight=.5, **({'twin': 'w0'} if i else {})))
    for k, (r, y) in enumerate(((.266, .12), (.225, -.045), (.045, -.134))): o.append(ringtube('r%d' % k, r, y, .0125, 16 if k < 2 else 7, W, A, 4, weight=.5))
    o.append(lathe('collarring', [(.140, .462), (.162, .466), (.162, .492), (.140, .496)], A, W, 14, 40, weight=.5))
    # the chain with its ball, from the socket
    P, Q = [], []
    for i in range(25): t = i / 24; P.append((.115 + .012 * math.sin(t * 2.4), .42 - 1.02 * t, .072 + .020 * t)); Q.append(.015 if i % 2 == 0 else .005)
    o.append(tube('chain', P, Q, brass(), 5, A, ends=False, weight=.5)); e = P[-1]; o.append(lathe('ball', [(0, -.098), (.024, -.092), (.044, -.070), (.050, -.046), (.042, -.020), (.022, -.004), (.012, .006)], A @ C(*e), M('ballwood', lambda: wood('ballwood', (156, 70, 44), 'y', .6, 1.4, 0, .25, .8, 3., None, .2)), 10, 60, weight=.9))
    # the arm: a plate on the wall, a swan's neck, a brace, a hook
    I = enamel('iron', (42, 42, 44), (92, 84, 78), .42, .9, 9., dirt=.4, rust=.6, scale=8., flake=(.60, .63)); top = .782; wy, wz = 6.12, -3.385; o.append(rbox('plate', (.24, .50, .05), C(x, wy - .12, wz + .022), I, .02, 1, off='z', weight=.7))
    for s in (-1, 1): o.append(lathe('ps%d' % s, [(.040, 0), (.038, .014), (.022, .022), (0, .022)], C(x, wy - .12 + s * .195, wz + .046) @ R(math.pi / 2), steel(), 8, 40, weight=.6))
    N = [(x, wy + .02, wz + .03), (x, wy + .07, -3.05), (x, wy + .30, -2.55), (x, wy + .56, -1.85), (x, wy + .70, -1.10), (x, wy + .70, -.40), (x, wy + .58, .10), (x, wy + .40, .29), (x, wy + .245, .300)]; o.append(tube('arm', N, .042, I, 8, smooth=2, ends=2, weight=.6)); o.append(tube('brace', [(x, wy - .20, wz + .03), (x, wy - .13, -3.10), (x, wy + .15, -2.50), (x, wy + .50, -1.75)], .026, I, 6, smooth=2, ends=False, weight=.5))
    o.append(ringtube('eye', .046, 0, .015, 9, W, C(x, y0 + top + .030, z) @ R(0, 0, math.pi / 2), weight=.6)); o.append(ringtube('eye2', .040, 0, .014, 9, W, C(x, wy + .200, z) @ R(math.pi / 2), weight=.6))
    # its cord: out of the cap, a loose loop, along the arm to the wall
    n = Mix('cord'); g = n.noise(7, None, 4); tw = n.math('SINE', n.add(n.mul(n.xyz(n.P)[0], 300.), n.mul(n.add(n.xyz(n.P)[1], n.xyz(n.P)[2]), 210.))); K = n.done(n.new_mix(lin(120, 84, 48), n.add(.7, n.add(n.mul(g, .4), n.mul(tw, .15)))), .85, 0., tw, .004); yy = wy
    P = [(x + .05, y0 + .69, z), (x + .16, y0 + .76, z - .02), (x + .23, y0 + .92, z - .10), (x + .17, yy + .50, z - .26), (x + .055, yy + .655, -.22), (x + .05, yy + .735, -.60), (x + .055, yy + .735, -1.10), (x + .062, yy + .64, -1.50), (x + .055, yy + .59, -1.85), (x + .07, yy + .36, -2.28), (x + .055, yy + .32, -2.60), (x + .05, yy + .13, -3.02), (x + .09, yy - .02, -3.28), (x + .10, yy - .20, -3.375)]; o.append(tube('cord', P, .0195, K, 5, smooth=2, ends=False, weight=.45))
    for k, (cy, cz) in enumerate(((yy + .70, -.42), (yy + .70, -1.10), (yy + .57, -1.88), (yy + .30, -2.55))): o.append(lathe('tie%d' % k, [(.069, -.03), (.069, .03)], C(x + .012, cy, cz) @ R(math.pi / 2 + (0 if k < 2 else -.32), 0, 0), rubber(), 8, 80, squash=(1.12, 1.), weight=.4))
    return o
def ringtube(name, r, y, w, seg, mat, at, sides=5, **k):
    P = [(r * math.cos(t), y, r * math.sin(t)) for t in np.linspace(0, 2 * math.pi, seg, endpoint=False)]; V = []
    for i, p in enumerate(P):
        t = 2 * math.pi * i / seg; u = np.array((math.cos(t), 0, math.sin(t)))
        for s in range(sides): a = 2 * math.pi * s / sides; V.append(np.array(p) + w * (math.cos(a) * u + math.sin(a) * np.array((0, 1, 0))))
    F = [[i * sides + s, i * sides + (s + 1) % sides, ((i + 1) % seg) * sides + (s + 1) % sides, ((i + 1) % seg) * sides + s] for i in range(seg) for s in range(sides)]; o = mesh(name, V, F, mat, at, angle=180, weighted=False, **k); u, v = 2 * math.pi * r / seg, 2 * math.pi * w / sides; return keepuv(o, [[(u * i, v * s), (u * i, v * (s + 1)), (u * (i + 1), v * (s + 1)), (u * (i + 1), v * s)] for i in range(seg) for s in range(sides)])

# ── the vise ──
def vise(at=(5.7, 0, -1.4), turn=-.16):
    A = C(*at) @ R(0, turn, 0) @ C(0, 0, -.12); o = []; P = enamel('visepaint', (66, 92, 108), (74, 72, 72), .42, .85, 2., dirt=.55, rust=.55, scale=5.2, flake=(.585, .625), orange=.35, r=.045); J = metal('jawsteel', (150, 148, 144), .34, 5., .6, .6)
    n = Mix('teeth'); X = n.xyz(n.room((1, 1, 1), A)); st = np.array(lin(140, 138, 134)); a, b = (n.math('PINGPONG', n.mul(n.add(X[0], n.mul(X[1], s)), 26.), .5) for s in (1, -1)); t = n.math('MINIMUM', a, b); g = n.noise(5, None, 5, .65, .4, 3); worn = n.step(n.math('ABSOLUTE', n.add(X[0], .06)), .30, .10); c = n.new_mix(st, n.add(.5, n.mul(t, 1.3))); c = n.mix(c, st * 1.25, n.mul(worn, .5)); c = n.mix(c, lin(110, 66, 40), n.mul(n.step(g, .52, .7), .5)); TE = n.done(c, n.add(.34, n.mul(g, .16)), 1., n.mul(t, n.sub(1.2, n.mul(worn, .8))), .014)
    # foot, held down by three bolts
    prof = [(.40, 0), (.41, .02), (.405, .075), (.385, .09), (.30, .10), (.275, .115), (.262, .175), (.27, .20), (.255, .215), (0, .22)]; o.append(lathe('foot', prof, A @ C(0, 0, .02), P, 24, 40, wob=lambda a, r, y: (r * (1 + .15 * max(0, math.cos(3 * a)) ** 3 * (r > .35)), y), weight=1.))
    for k in range(3):
        a = k * 2 * math.pi / 3; q = A @ C(.385 * math.sin(a), .088, .02 + .385 * math.cos(a)); o.append(lathe('washer%d' % k, [(.068, 0), (.066, .010), (.03, .012)], q, steel(), 12, 40, weight=.7)); o.append(lathe('bolt%d' % k, [(.046, .010), (.046, .040), (.038, .048), (0, .049)], q @ R(0, .4 * k, 0), dark(), 6, 40, weight=.8))
    # the fixed half: a side view, thick, with a horn behind; its jaw wider than itself
    back = [(-.62, .54), (-.60, .47), (-.44, .40), (-.30, .26), (-.22, .20), (.18, .20), (.26, .26), (.30, .40), (.12, .43), (.02, .50), (.0, .60), (.0, .80), (-.20, .80), (-.26, .72), (-.36, .67), (-.60, .665)]; back = [tuple(p) for p in smoothline(back, 2)]
    o.append(extrude('back', back, .40, A, P, .045, 2, weight=1.)); o.append(rbox('backjaw', (.86, .225, .235), A @ C(0, .800, -.115), P, .035, 2, off='', weight=1.)); o.append(rbox('anvil', (.30, .026, .26), A @ C(0, .672, -.44), J, .012, 1, off='y', weight=.9))
    # the sliding half
    front = [(.20, .60), (.24, .50), (.24, .44), (.22, .40), (.26, .27), (.52, .27), (.585, .33), (.590, .52), (.54, .60), (.46, .67), (.43, .80), (.20, .80)]; gap = .115; o.append(extrude('front', [tuple(p) for p in smoothline([(z - .06 + gap - .115 + .115, y) for z, y in front], 2)], .36, A, P, .042, 2, weight=1.)); zf = .245
    o.append(rbox('frontjaw', (.86, .225, .20), A @ C(0, .800, zf + .01), P, .035, 2, weight=1.))
    for k, (z, s) in enumerate(((.012, 1), (zf - .105, -1))): o.append(rbox('plate%d' % k, (.84, .165, .036), A @ C(0, .832, z), TE, .010, 1, off='z' if s > 0 else 'Z', weight=1.1))
    for k in (-1, 1):
        for z, s in ((.030, 1), (zf - .123, -1)): o.append(lathe('js%d%d' % (k, s), [(.028, 0), (.026, .008), (0, .004)], A @ C(k * .27, .832, z) @ R(s * math.pi / 2), dark(), 8, 40, weight=.6))
    o.append(rbox('slide', (.21, .19, .62), A @ C(0, .345, .06), J, .02, 1, off='zZ', weight=.8))
    # the screw with its threads, the head and the bar with a ball at each end
    V = []; seg, turns, z0, z1, m = 12, 7, .545, .690, 14 * 2 + 1; n = Mix('thread'); X = n.xyz(n.room((1, 1, 1), A)); g = n.noise(9, None, 5, .65, .3, 4); r = n.math('SQRT', n.add(n.math('POWER', X[0], 2.), n.math('POWER', n.sub(X[1], .43), 2.))); c = n.mix(lin(48, 42, 36), lin(170, 166, 158), n.step(r, .050, .064)); c = n.mix(c, lin(70, 48, 26), n.mul(n.step(g, .5, .7), .6)); TH = n.done(c, .28, 1., g, .003); sp = A @ C(0, .43, 0) @ R(math.pi / 2)
    o.append(lathe('screw', [(.066 if i % 2 else .047, z0 + (z1 - z0) * i / 18) for i in range(19)], sp, TH, seg, 20, wob=lambda a, r, y: (r, y + (z1 - z0) / 9 * (a / (2 * math.pi) - .5)), weight=1.))
    o.append(lathe('boss', [(.115, .515), (.115, .545), (.095, .560), (.05, .560)], sp, P, 16, 40, weight=.8)); o.append(lathe('head', [(.05, .680), (.082, .685), (.092, .700), (.092, .800), (.082, .820), (.05, .827), (0, .827)], sp, J, 16, 40, weight=1.))
    T_ = A @ C(0, .43, .752) @ R(0, 0, .52); bar = 'x'; o.append(tube('bar', [(-.30, 0, 0), (-.1, 0, 0), (.1, 0, 0), (.45, 0, 0)], .0275, J, 8, T_, ends=False, weight=.9))
    for k, x in ((0, -.30), (1, .45)): o.append(egg('knob%d' % k, (.095, .095, .095), T_ @ C(x, 0, 0), J, 9, 6, weight=.8))
    return o

# ── the canvas roll ──
SHAFTS = [(4.255, .003), (4.515, .005), (4.775, -.006), (5.035, .004)]
def roll(at=(5.0, 0, .1)):
    o = []; base = (172, 150, 108)
    def canvas(name, stitched=True, back=False, seed=1.):
        n = Mix(name); X = n.xyz(n.room()); b = np.array(lin(*base)); w1, w2 = n.math('SINE', n.mul(X[0], 400.)), n.math('SINE', n.mul(X[2], 400.)); th = n.math('MAXIMUM', w1, w2); g = n.noise(2.6, None, 6, .62, .5, seed); c = n.new_mix(b, n.add(.70, n.add(n.mul(g, .50), n.mul(th, .08)))); oil = n.step(n.noise(1.9, None, 6, .66, .8, seed + 3), .56, .66); c = n.mix(c, b * np.array((.34, .28, .22)), n.mul(oil, .70)); fr = n.edge(.02, .03, .3); c = n.mix(c, b * 1.35, n.mul(fr, .5)); smud = n.step(n.noise(7, n.room((1, 1, 2.2)), 3, .5, .3, seed + 7), .63, .70); c = n.mix(c, lin(36, 31, 27), n.mul(smud, .55)); h = n.add(n.mul(th, .16), n.mul(n.noise(5.5, None, 4, .6, .9, seed + 5), 1.3))
        if stitched:
            def run(across, along, at_, lo, hi):
                q = n.step(n.math('ABSOLUTE', n.sub(across, at_)), .0065, .0045); f = n.step(n.math('PINGPONG', n.mul(along, 19.), .5), .13, .18); z = n.mul(n.step(along, lo, lo + .002), n.step(along, hi, hi - .002)); gr = n.mul(n.step(n.math('ABSOLUTE', n.sub(across, at_)), .020, .004), z); return n.mul(n.mul(q, f), z), gr
            for a, l, p, lo, hi in ([(X[0], X[2], 4.145 + .26 * i, .27, .82) for i in range(6)] if back else []) + [(X[2], X[0], .815, 4.0, 5.6), (X[2], X[0], .315 if back else -.615, 4.0, 5.6)] + [(X[0], X[2], 4.09, -.7, .84)]: s, gr = run(a, l, p, lo, hi); c = n.mix(c, lin(216, 196, 152), n.mul(s, .9)); h = n.add(h, n.sub(n.mul(s, .7), n.mul(gr, 1.1)))
        return n.done(c, .90, 0., h, .008)
    x0, x1, z0, z1 = 4.055, 5.60, -.65, .85; rng = np.random.default_rng(2)
    wav = lambda x, z: .010 * np.sin(5.1 * x + 1.7 * z) + .008 * np.sin(9 * z - 4 * x) + .030 * np.exp(-((x - 4.055) / .10) ** 2) * (.5 + .5 * np.sin(3.2 * z + .6)) + .020 * np.exp(-((z + .65) / .10) ** 2) * (.5 + .5 * np.sin(6 * x))
    def sheet(name, xs, zs, f, mat, lip, **k):
        XX, ZZ = np.meshgrid(xs, zs, indexing='ij'); P = np.stack([XX + (.010 * np.sin(6 * ZZ) if lip == 'all' else 0), f(XX, ZZ), ZZ + (.008 * np.sin(5 * XX) if lip == 'all' else 0)], -1); V, F = grid(P, flip=True); V = [tuple(p) for p in V]; m, n_ = P.shape[:2]
        rim = [i * n_ for i in range(m)] + [(m - 1) * n_ + j for j in range(1, n_)] + [i * n_ + n_ - 1 for i in range(m - 2, -1, -1)] + [j for j in range(n_ - 2, 0, -1)] if lip == 'all' else [i * n_ for i in range(m)]; base_ = len(V)
        for i in rim: p = V[i]; V.append((p[0], max(p[1] - .024, -.002) if lip == 'all' else p[1] - .020, p[2] + (0 if lip == 'all' else .004)))
        q = len(rim)
        for i in range(q if lip == 'all' else q - 1): a, b = rim[i], rim[(i + 1) % q]; F.append([a, b, base_ + (i + 1) % q, base_ + i])
        ob = mesh(name, V, F, mat, angle=70, weighted=False, **k); return ob
    o.append(sheet('cloth', np.linspace(x0, 5.52, 12), np.linspace(z0, z1, 9), lambda x, z: .026 + wav(x, z), canvas('canvas'), 'all', weight=.9)); r_ = .045
    def pocket(x, z):
        h = .036 + wav(x, z)
        for i, (sx, _) in enumerate(SHAFTS + [(5.295, 0)]): h = h + (.074 if i < 4 else .016) * np.exp(-((x - sx) / .050) ** 2) * (1 - .25 * S(z, .33, .66)) * (1 - .8 * S(z, .67, .80))
        for i, (sx, _) in enumerate(SHAFTS): zt = -.06 + .03 * [0, 1.3, -1.2, .5][i]; need = (.100 - .062 * (z - zt) + .038) * (1 - S(z, .74, .815)); h = np.maximum(h, need * np.clip(1.32 - np.abs(x - sx) / .068, 0, 1))
        return h + .012 * S(z, .42, .31)
    xs = sorted({round(q, 4) for i in range(6) for q in (4.145 + .26 * i,)} | {round(s + d, 4) for s, _ in SHAFTS for d in (-.060, 0., .060)} | {4.065, 5.295, 5.52}); xs = [x for x in xs if x < 5.53]
    o.append(sheet('pocket', xs, [.285, .33, .50, .68, .745, .80, .842], pocket, canvas('canvaspocket', True, True, 4.), 'front', weight=1.05))
    # what is still rolled up, with a strap round it
    c0, r0 = (5.70, .205), .205; n = Mix('rollend'); X = n.xyz(n.P); X = n.xyz(n.room()); dx, dy = n.sub(X[0], c0[0]), n.sub(X[1], c0[1]); rr = n.math('SQRT', n.add(n.math('POWER', dx, 2.), n.math('POWER', dy, 2.))); an = n.math('DIVIDE', n.math('ARCTAN2', dy, dx), 2 * math.pi); q = n.math('FRACT', n.sub(n.add(n.mul(rr, 26.), n.mul(n.sub(n.noise(6, None, 2), .5), .6)), an)); ln = n.step(n.math('ABSOLUTE', n.sub(q, .5)), .12, .40); b = np.array(lin(*base)); END = n.done(n.new_mix(n.mix(b * .10, b * 1.05, ln), n.add(.7, n.mul(n.noise(7, None, 4), .5))), .9, 0., n.mul(ln, 1.), .03)
    seg = 18; rows = []; zs = [z0 + .01, z0 + .14, -.30, .06, .42, z1 - .14, z1 - .01]
    for j, z in enumerate(zs):
        row = []
        for i in range(seg + 1): a = -math.pi / 2 - 2 * math.pi * i / seg; r = r0 * (1 - .10 * i / seg) * (1 - .06 * math.exp(-((z - .06) / .10) ** 2)) * (1 + .02 * math.sin(3 * a + 4 * z)) * (.965 if j in (0, len(zs) - 1) else 1); row.append((c0[0] + r * math.cos(a) + .012 * math.sin(4 * z), max(c0[1] + r * math.sin(a), .004), z))
        rows.append(row)
    P = np.array(rows); V, F = grid(P); o.append(mesh('rolled', V, F, canvas('canvasroll', False, False, 9.), angle=60, weighted=False, weight=.95))
    mc = P.mean((0, 1)); f = o[-1].data; 
    for k, (row, s) in enumerate(((P[0], -1), (P[-1], 1))):
        V = [(c0[0], c0[1], row[0][2] - s * .03)] + [tuple(p) for p in row] + [tuple(np.array([c0[0], c0[1], p[2]]) * (1, 1, 1) * .45 + np.array(p) * .55 + (0, 0, -s * .004)) for p in row]; m = seg + 1; F = []
        for i in range(seg): F += [[1 + i, 1 + m + i, 1 + m + i + 1, 1 + i + 1], [1 + m + i, 0, 1 + m + i + 1]]
        N0 = np.cross(np.subtract(V[F[0][1]], V[F[0][0]]), np.subtract(V[F[0][2]], V[F[0][0]])); F = F if N0[2] * s > 0 else [q[::-1] for q in F]; o.append(mesh('end%d' % k, V, F, END, angle=60, weighted=False, weight=.95))
    L = leatherish('strap', (112, 62, 34), 2.); rs = lambda a: r0 * 1.02; st = []
    for w in (-.050, .050):
        for i in range(13): a = -math.pi * .30 - 2 * math.pi * .86 * i / 12; k = 1 - .10 * i / 12; st.append((c0[0] + (r0 * .965 * k + .020) * math.cos(a), max(c0[1] + (r0 * .965 * k + .020) * math.sin(a), .012), .06 + w))
    F = [[i, i + 1, 14 + i, 13 + i] for i in range(12)]; c_ = np.array(st[6]); N0 = np.cross(np.subtract(st[F[6][1]], st[F[6][0]]), np.subtract(st[F[6][2]], st[F[6][0]])); F = F if N0 @ (c_ - (c0[0], c0[1], .06)) > 0 else [q[::-1] for q in F]; o.append(mesh('strap', st, F, L, angle=60, weighted=False, weight=.9))
    # its loose end across the open cloth, and the buckle
    o.append(rbox('strapend', (.46, .016, .10), C(5.42, .062, -.005) @ R(0, .30, .02), L, .006, 1, off='y', cuts=(5, 0, 0), bend=lambda V: V + np.stack([0 * V[:, 0], .022 * np.sin(V[:, 0] * 11 + .6) + .02, 0 * V[:, 0]], 1), weight=.9)); q = C(c0[0] - .012, c0[1] + r0 * .985 + .018, .06) @ R(0, 0, .08)
    for k, (p, s) in enumerate((((-.05, 0, 0), (.018, .022, .15)), ((.05, 0, 0), (.018, .022, .15)), ((0, 0, -.066), (.10, .022, .018)), ((0, 0, .066), (.10, .022, .018)), ((0, .004, 0), (.012, .016, .13)))): o.append(pbox('buckle%d' % k, s, q @ C(*p), brass(), off='y', weight=.6))
    # the screwdrivers: handles away from the player, points in the pockets
    def driver(i, x, yaw, zt, L, handle, tip='flat', hl=.52, hr=.062, lie=0.):
        """zt: where the handle ends toward the pocket."""
        B = C(x, .100 + lie, zt) @ R(.062 if i < 4 else .075, yaw, 0); a = []; sr = .0215 if i != 4 else .017
        a.append(lathe('sh%d' % i, [(sr, -.02), (sr, .30), (sr, L - .06)] + ([(sr * 1.25, L - .035), (sr * .8, L)] if tip == 'flat' else [(sr, L - .035), (sr * .3, L)]), B @ R(math.pi / 2), M('drivershaft', lambda: metal('drivershaft', (186, 188, 192), .22, 41., .5, .35)), 8, 40, wob=(lambda a_, r, y: (r * (1 if y < L - .05 else (1.25 if abs(math.sin(a_)) > .5 else .35)), y)) if tip == 'flat' else None, weight=.8)); H_ = B @ R(-math.pi / 2)
        a.append(handle(H_, hl, hr)); return a
    def fluted(k, col, stripe=None, rough=.22, n_=6, wear=.6, deep=.12):
        def f(H_, hl, hr):
            nn = Mix(k); X = nn.xyz(nn.room((1, 1, 1), H_)); b = np.array(lin(*col)); g = nn.noise(6, None, 5, .62, .5, 3); c = nn.new_mix(b, nn.add(.74, nn.mul(g, .5))); an = nn.math('ARCTAN2', X[0], X[2]); fl = nn.math('COSINE', nn.mul(an, float(n_))); mid = nn.mul(nn.step(X[1], .06, .10), nn.step(X[1], hl - .05, hl - .10))
            if stripe: q = nn.mul(nn.step(fl, -.35, -.5), mid); c = nn.mix(c, lin(*stripe), q)
            c = nn.new_mix(c, nn.sub(1., nn.mul(nn.mul(nn.step(fl, -.4, -1.), mid), .35))); e = nn.edge(.012, .03, .3); c = nn.mix(c, np.minimum(b * 1.7 + .05, .95), nn.mul(nn.mul(e, nn.step(g, .4, .6)), wear)); d = nn.step(nn.noise(8, None, 5, .7, .3, 8), .56, .7); c = nn.mix(c, lin(44, 36, 30), nn.mul(d, .55)); m = nn.done(c, nn.add(rough, nn.add(nn.mul(g, .14), nn.mul(d, .2))), 0., nn.mul(g, .3), .004)
            pr = [(hr * .42, -.012), (hr * .62, .0), (hr * .70, .05), (hr * .60, .085), (hr * .92, .14), (hr, .22), (hr * 1.0, hl * .7), (hr * .92, hl - .06), (hr * .62, hl - .008), (0, hl)]; return lathe(k, pr, H_, m, 12, 46, wob=lambda a, r, y: (r * (1 - deep * (.5 - .5 * math.cos(6 * a)) * (.12 < y < hl - .03)), y), weight=1.15)
        return f
    def wooden(k):
        def f(H_, hl, hr): W = wood(k, (158, 106, 62), 'z', .5, 1.5, 0, .34, .9, 3., None, .4); a = lathe(k, [(hr * .5, -.012), (hr * .66, .0), (hr * .66, .05), (hr * .80, .06), (hr * .72, .10), (hr * 1.02, .20), (hr * 1.12, .32), (hr * 1.0, hl - .10), (hr * .72, hl - .02), (0, hl)], H_, W, 12, 46, squash=(1.1, .95), weight=1.15); return a
        return f
    H4 = [(fluted('dred', (150, 40, 32), None, .24, wear=.8), .50, .062, 'cross'), (wooden('dwood'), .48, .064, 'cross'), (fluted('dblue', (44, 80, 124), (206, 198, 174), .30, wear=.8), .52, .060, 'cross'), (fluted('dyellow', (200, 146, 48), (36, 34, 34), .34, wear=.8), .46, .066, 'cross')]
    for i, ((x, yaw), (h, hl, hr, tip)) in enumerate(zip(SHAFTS, H4)): o += driver(i, x, yaw, -.06 + .03 * [0, 1.3, -1.2, .5][i], .69, h, tip, hl, hr)
    # the fifth lies across, taken out and not put back
    o += driver(4, 5.330, -.50, .04, .42, fluted('dgreen', (58, 88, 62), None, .5, 6, .3, .16), 'flat', .30, .056, -.018)
    # a handle looks out of the roll
    o.append(lathe('peep', [(.05, 0), (.052, .06), (.040, .10), (0, .108)], C(5.73, .235, -.62) @ R(-math.pi / 2 + .05), fluted.__call__ and M('peepm', lambda: plastic('peepm', (36, 36, 38), .5, .5, .4, 9., .5)), 10, 46, weight=.8)); return o

# ── the radio ──
def radio(at=(5.3, .63, -2.75), turn=-.10):
    A = C(*at) @ R(0, turn, 0); o = []; W, H_, D = 1.22, .76, .40; y0 = .03; cy = y0 + H_ / 2
    P = enamel('radiobody', (112, 146, 130), (170, 160, 136), .30, .55, 4., dirt=.5, rust=.0, scale=6., flake=(.625, .65), r=.03); K = M('bakelite', lambda: plastic('bakelite', (48, 30, 24), .18, .2, .5, 4., .5)); CR = plastic('cream', (222, 206, 166), .28, .25, .5, 6., .5)
    o.append(rbox('body', (W, H_, D), A @ C(0, cy, 0), P, .075, 3, off='z', weight=1.)); dens(o[0], lambda c, n: .55 if n[1] < -.5 or abs(n[0]) > .8 else 1.)
    for s in (-1, 1): o.append(rbox('ft%d' % s, (.12, .05, .30), A @ C(s * .46, .02, 0), rubber(), .012, 1, off='y', weight=.4))
    zf = D / 2; o.append(rbox('frame', (W - .13, H_ - .13, .030), A @ C(0, cy, zf + .008), CR, .014, 1, off='z', weight=1.))
    # cloth over the speaker, brass bars before it
    n = Mix('grille'); X = n.xyz(n.room((1, 1, 1), A)); a, b = n.math('SINE', n.mul(n.add(X[0], X[1]), 240.)), n.math('SINE', n.mul(n.sub(X[0], X[1]), 240.)); t = n.math('MAXIMUM', a, b); g = n.noise(3, None, 5, .6, .3, 2); c = n.mix(lin(70, 44, 26), lin(188, 146, 84), n.step(t, .1, .95)); c = n.new_mix(c, n.add(.65, n.mul(g, .6))); hole = n.step(n.math('SQRT', n.add(n.math('POWER', n.mul(n.sub(X[0], -.42), .8), 2.), n.math('POWER', n.sub(X[1], .22), 2.))), .040, .028); c = n.mix(c, lin(22, 15, 11), hole); cone = n.step(n.math('SQRT', n.add(n.math('POWER', n.add(X[0], .245), 2.), n.math('POWER', n.sub(X[1], cy), 2.))), .20, .25); c = n.new_mix(c, n.add(.72, n.mul(cone, .28))); GR = n.done(c, .88, 0., n.sub(n.mul(t, .5), n.mul(hole, 2.)), .010); gx, gw, gh = -.245, .50, .47
    o.append(rbox('grille', (gw, gh, .02), A @ C(gx, cy, zf + .020), GR, .006, 1, off='z', weight=1.1)); B = brass(); fz = zf + .030
    for k, (p, s) in enumerate((((gx - gw / 2, cy, fz), (.030, gh + .045, .030)), ((gx + gw / 2, cy, fz), (.030, gh + .045, .030)), ((gx, cy - gh / 2, fz), (gw, .030, .030)), ((gx, cy + gh / 2, fz), (gw, .030, .030)))): o.append(rbox('gb%d' % k, s, A @ C(*p), B, .010, 1, off='z', weight=.8))
    for k in (-1, 0, 1): o.append(rbox('bar%d' % k, (.018, gh, .016), A @ C(gx + k * .125, cy, fz + .004), B, .006, 1, off='zyY', weight=.7))
    # the dial: a printed round, its pointer, the wheel in the middle
    dx, dy, dr = .285, cy + .055, .190; n = Mix('dialp'); X = n.xyz(n.room((1, 1, 1), A)); w = n.new('ShaderNodeCombineXYZ'); n.to(n.add(n.math('DIVIDE', n.sub(X[0], dx), dr * 2), .5), w.inputs[0]); n.to(n.add(n.math('DIVIDE', n.sub(X[1], dy), dr * 2), .5), w.inputs[1]); c = n.pic('dial', v=w.outputs[0])
    ang = -.72; ux, uy = math.sin(ang), math.cos(ang); al = n.add(n.mul(n.sub(X[0], dx), ux), n.mul(n.sub(X[1], dy), uy)); ac = n.sub(n.mul(n.sub(X[0], dx), uy), n.mul(n.sub(X[1], dy), ux)); pt = n.mul(n.step(n.math('ABSOLUTE', ac), .0075, .0045), n.mul(n.step(al, .0, .01), n.step(al, .172, .168))); c = n.mix(c, lin(206, 74, 30), pt); DI = n.done(c, .10, 0., None); face = A @ C(dx, dy, zf + .024) @ R(math.pi / 2); o.append(lathe('dial', [(dr, 0), (0, .004)], face, DI, 28, 60, weight=1.7)); o.append(lathe('dialring', [(dr + .028, -.006), (dr + .026, .010), (dr + .016, .022), (dr + .002, .018), (dr - .004, .002)], face, B, 28, 50, weight=.9))
    kn = lambda a, r, y: (r * (1 - .045 * (math.cos(8 * a) > 0) * (.012 < y < .05)), y); o.append(lathe('tuner', [(.072, .004), (.074, .012), (.068, .046), (.058, .056), (.034, .052), (0, .052)], face, K, 16, 40, wob=kn, weight=.9))
    for k, x in enumerate((.165, .405)): q = A @ C(x, .185, zf + .022) @ R(math.pi / 2); o.append(lathe('knob%d' % k, [(.064, 0), (.066, .010), (.058, .058), (.048, .066), (.026, .062), (0, .062)], q, K, 16, 40, wob=kn, weight=.9)); o.append(pbox('mark%d' % k, (.008, .004, .034), q @ R(0, 2.6 - k * 1.7, 0) @ C(0, .0665, .034), CR, off='y', weight=.7))
    # a strip of tape with a word
    n = Mix('radiotape'); T = n.done(n.new_mix(n.pic('tape_radio'), n.add(.9, n.mul(n.noise(7, None, 3), .2))), .68, 0., n.noise(40, None, 2), .003); hw, hh = .205, .054; q = A @ C(-.27, y0 + H_ - .034, zf + .003) @ R(-.30, 0, .035); m = 4; V = []; F, U = [], []
    q = A @ C(-.250, .098, zf + .026) @ R(0, 0, -.03)
    for j in range(m + 1): t = j / m * 2 - 1; V += [(t * hw, -hh, .001), (t * hw + .004, hh, .001)]
    for j in range(m): F.append([2 * j, 2 * j + 2, 2 * j + 3, 2 * j + 1]); U.append([(j / m, 0), ((j + 1) / m, 0), ((j + 1) / m, 1), (j / m, 1)])
    o.append(mesh('tape', V, F, T, q, uv=U, angle=60, weighted=False, weight=1.4))
    # handle and aerial
    L = leatherish('radiostrap', (104, 58, 34), 5.); top = y0 + H_; P_ = [(-.40, .0, 0), (-.385, .045, 0), (-.30, .085, 0), (-.10, .110, 0), (.10, .105, 0), (.30, .082, 0), (.385, .042, 0), (.40, .0, 0)]; o.append(tube('strap', P_, .030, L, 6, A @ C(0, top - .004, .02), squash=(1.35, .42), smooth=1, ends=False, weight=.8))
    for s in (-1, 1): o.append(lathe('rivet%d' % s, [(.040, -.004), (.040, .012), (.026, .020), (0, .021)], A @ C(s * .40, top, .02), B, 9, 40, weight=.7))
    Q = A @ C(.52, top - .01, -.10); o.append(lathe('abase', [(.040, 0), (.040, .030), (.026, .044), (0, .046)], Q, dark(), 10, 40, weight=.7)); st = steel()
    p0, d1 = np.array((0, .03, 0)), np.array((-.30, 1., -.03)); d1 = d1 / np.linalg.norm(d1); P1 = p0 + d1 * .42; P2 = P1 + d1 * .36; K_ = [P2, P2 + d1 * .10, P2 + d1 * .16 + (-.03, 0, 0), P2 + d1 * .22 + (-.095, -.01, 0), P2 + d1 * .27 + (-.20, -.03, 0), P2 + d1 * .33 + (-.36, -.05, 0)]
    o.append(tube('a1', [p0, P1], .0145, st, 7, Q, weight=.7)); o.append(tube('a2', [P1 - d1 * .01, P2], .0105, st, 6, Q, weight=.7)); o.append(tube('a3', K_, .0075, st, 6, Q, smooth=1, ends=False, weight=.7)); o.append(egg('atip', (.034, .034, .034), Q @ C(*K_[-1]), st, 7, 5, weight=.7)); return o

# ── the label maker ──
def labelmaker(at=(3.0, .63, -2.72), turn=.38):
    """Its nose to the player's left, its wheel on top, the tape comes out in front and hangs over the shelf's lip."""
    A = C(*at) @ R(0, turn, 0); o = []; P = enamel('labelbody', (190, 136, 58), (92, 84, 74), .34, .8, 8., dirt=.7, rust=.0, scale=7., flake=(.60, .62), r=.03); K = M('bakelite', lambda: plastic('bakelite', (48, 30, 24), .18, .2, .5, 4., .5)); D = plastic('labeldark', (40, 40, 44), .38, .4, .5, 8., .5); B = steel()
    # the body from the side: nose at the left, the back a round hood over the tape's reel
    side = [(-.44, .215), (-.445, .27), (-.40, .30), (-.10, .315), (.10, .33), (.26, .375), (.40, .35), (.47, .25), (.45, .14), (.36, .085), (.18, .09), (.02, .14), (-.18, .165), (-.36, .175)]; Rz = R(0, math.pi / 2, 0)
    o.append(extrude('body', [(p[0], p[1]) for p in smoothline(side, 2)], .235, A @ Rz, P, .040, 2, weight=1.))
    for s in (-1, 1): o.append(lathe('reel%d' % s, [(.115, -.004), (.115, .008), (.100, .014), (.03, .014), (.022, .018), (0, .018)], A @ C(.285, .225, s * .1175) @ R(s * math.pi / 2), D, 16, 40, weight=.8))
    # the trigger under it
    o.append(extrude('trigger', [(p[0], p[1]) for p in smoothline([(-.30, .12), (-.27, .150), (-.10, .10), (.10, .055), (.28, .060), (.33, .045), (.30, .012), (.05, .002), (-.12, .035)], 2)], .15, A @ Rz, D, .022, 1, weight=.8))
    # the wheel with the letters
    WM = Mix('wheelm'); wc = A @ C(-.165, .322, 0); X = WM.xyz(WM.room((1, 1, 1), wc)); rw = .235; w = WM.new('ShaderNodeCombineXYZ'); WM.to(WM.add(WM.math('DIVIDE', X[0], rw * 2), .5), w.inputs[0]); WM.to(WM.add(WM.math('DIVIDE', X[2], -rw * 2), .5), w.inputs[1]); c = WM.pic('wheel', v=w.outputs[0]); WMm = WM.done(c, .50, 0., WM.xyz(WM.pic('wheel', v=w.outputs[0], data=True))[0], .006)
    o.append(lathe('wheeltop', [(rw, .046), (0, .054)], wc, WMm, 40, 60, weight=2.1)); o.append(lathe('wheelrim', [(rw - .02, .0), (rw + .004, .010), (rw + .004, .040), (rw, .046)], wc, K, 40, 40, wob=lambda a, r, y: (r * (1 + .018 * (round(a / (2 * math.pi) * 40) % 2) * (y < .044)), y), weight=.7)); o.append(lathe('hub', [(.070, .050), (.068, .078), (.058, .086), (0, .088)], wc, P, 14, 40, weight=.9)); o.append(pbox('hubslot', (.085, .006, .014), wc @ C(0, .088, 0) @ R(0, .5, 0), dark(), off='y', weight=.6))
    # a pointer at the nose, the slot the tape comes through
    o.append(rbox('point', (.105, .032, .070), A @ C(-.425, .330, 0) @ R(0, 0, .12), B, .010, 1, off='y', weight=.8)); o.append(rbox('mouth', (.030, .052, .150), A @ C(-.448, .238, 0), D, .008, 1, off='X', weight=.7))
    # the tape: out of the mouth, up, down onto the shelf's lip and over it
    n = Mix('dymom'); c = n.pic('dymo'); T = n.done(c, .24, 0., n.xyz(n.pic('dymo_h', data=True))[0], .010); inv = np.linalg.inv(A); G = lambda p: go(inv, p); m0 = np.array((-.462, .240, 0)); e = lambda *p: G(p)
    lipz, lipy = -2.2, .67; a0 = go(A, m0); path = [m0, m0 + (-.07, .012, 0), m0 + (-.15, .012, .010)]; wx = a0[0] - .245
    path += [e(wx - .015, .845, -2.375), e(wx - .025, .775, -2.27), e(wx - .025, .700, -2.186), e(wx - .025, .600, -2.160), e(wx - .025, .500, -2.150), e(wx - .025, .415, -2.128), e(wx - .025, .355, -2.080)]
    C_ = smoothline(path, 3, False); m = len(C_); T_ = np.gradient(C_, axis=0); T_ /= np.linalg.norm(T_, axis=1, keepdims=True); hw = .052; V = []; L_ = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(C_, axis=0), axis=1))]); L_ /= L_[-1]
    ax0 = np.array((0, 0, 1.)); ax1 = np.linalg.inv(A[:3, :3]) @ np.array((1., 0, 0))                                                             # across the tape: at the mouth, and where it hangs
    S_ = []
    for i in range(m): t = float(S(L_[i], .10, .45)); s = ax0 * (1 - t) + ax1 * t; s = s - T_[i] * (s @ T_[i]); s /= np.linalg.norm(s); S_.append(s)
    for d in (0, 1):
        for i in range(m): nn = np.cross(S_[i], T_[i]); 
        for i in range(m): nn = np.cross(S_[i], T_[i]); V += [tuple(C_[i] - S_[i] * hw + nn * (.0010 if d == 0 else -.0005)), tuple(C_[i] + S_[i] * hw + nn * (.0010 if d == 0 else -.0005))]
    F, U, I = [], [], []; k = 2 * m
    for i in range(m - 1): F.append([2 * i, 2 * i + 1, 2 * i + 3, 2 * i + 2]); u0, u1 = L_[i], L_[i + 1]; U.append([(u0, 0), (u0, 1), (u1, 1), (u1, 0)]); I.append(0)
    for i in range(m - 1): F.append([k + 2 * i + 2, k + 2 * i + 3, k + 2 * i + 1, k + 2 * i]); U.append([(0, 0)] * 4); I.append(1)
    red = Mix('dymoback').done(lin(196, 188, 170), .5); N0 = np.cross(np.subtract(V[F[0][1]], V[F[0][0]]), np.subtract(V[F[0][2]], V[F[0][0]]))
    if N0[1] < 0: V = [V[j + 2 * m if j < 2 * m else j - 2 * m] for j in range(len(V))]; F, U = [f[::-1] for f in F], [u[::-1] for u in U]
    o.append(mesh('tape', V, F, [T, red], A, angle=60, uv=U, weighted=False, matids=I, weight=1.7)); return o
