"""HC_Cockpit: two empty seats, sticks, console, dashboard. HC_Panel: every face that glows, a mesh of its own."""
from shapes import *
from seats import at3, plate, buckle
from cabin import CELLS, cellquad
DASH = C(0, 5.9, -8.8) @ R(math.radians(-16), 0, 0); CON = C(0, 4, -7.32) @ R(math.radians(11.23), 0, 0)
GLASS = {}
def pt(m, *p): return go(m, [p])[0]
def frame(name, w, h, b, d, at, mat, **k):
    """A picture frame round a hole w x h: b wide, d high, its rim sloped inward."""
    V, F = [], []; rings = [(w / 2 + b, h / 2 + b, 0), (w / 2 + b * .85, h / 2 + b * .85, d), (w / 2 + b * .25, h / 2 + b * .25, d), (w / 2 - .004, h / 2 - .004, d * .35)]
    for x, y, z in rings: V += [(-x, -y, z), (x, -y, z), (x, y, z), (-x, y, z)]
    for r in range(3):
        for i in range(4): j = (i + 1) % 4; F.append((r * 4 + i, r * 4 + j, r * 4 + 4 + j, r * 4 + 4 + i))
    return mesh(name, V, F, mat, at, weighted=False, angle=25, **k)
def disc(name, key, r, at, mat, seg=14, **k):
    x, y, cw, ch = CELLS['panel'][key]; a = [2 * math.pi * i / seg for i in range(seg)]; return mesh(name, [(r * math.cos(q), r * math.sin(q), 0) for q in a], [list(range(seg))], mat, at, uv=[[((x + cw / 2 + cw * .48 * math.cos(q)) / 1024, 1 - (y + ch / 2 - ch * .48 * math.sin(q)) / 1024) for q in a]], weighted=False, **k)

def seat(x, tag, first):
    o = []; tw = lambda n: {} if first else dict(twin='L' + n); add = lambda f, n, *a, **k: o.append(f(tag + n, *a, **k, **tw(n)))
    cu = once('cush' + tag, cushion, CUSHION, 1, x); sh = once('shell', paint, OLIVE_DARK, .5, 1., 41, rows=[('y', 'z', -4.55, .35)]); st = once('steel', paint, STEEL, .38, .5, 5, (178, 178, 172), 0); wb = once('web', web, STRAP, 3); bk = once('blk', plastic, (30, 30, 31), .5, .6, .4, 6, .4)
    # rails and legs, then a pan of armour with a cushion in it
    for s in (-1, 1): add(rbox, 'rail%d' % s, (.12, .09, 1.7), C(x + s * .52, 3.54, -4.75), st, .02, 1, off='y', weight=.5); add(rbox, 'stand%d' % s, (.10, .62, .95), C(x + s * .52, 3.86, -4.75), sh, .02, 1, off='yY', weight=.6)
    add(rbox, 'pan', (1.52, .42, 1.42), C(x, 4.36, -4.83), sh, .09, 2, weight=.8)
    def sit(V): d = np.exp(-(V[:, 0] / .48) ** 2 - ((V[:, 2] + .02) / .5) ** 2); k = V[:, 1] > 0; V = V.copy(); V[:, 1] += k * (.05 * (1 - (V[:, 0] / .75) ** 4) - .11 * d); V[:, 1] -= k * .05 * S(V[:, 2], -.45, -.7); return V
    add(rbox, 'seat', (1.42, .42, 1.36), C(x, 4.70, -4.86), cu, .13, 2, bend=sit, cuts=(3, 0, 3), off='y', weight=.95)
    B = C(x, 6.30, -4.05) @ R(math.radians(8), 0, 0)
    add(rbox, 'back_shell', (1.54, 2.95, .16), B @ C(0, 0, .10), sh, .06, 2, weight=.75)
    def lean(V): k = V[:, 2] < 0; V = V.copy(); V[:, 2] -= k * (.06 * np.cos(V[:, 0] * 1.9) * (1 + .5 * np.sin(V[:, 1] * 2.2)) - .09 * np.exp(-(V[:, 0] / .4) ** 2 - ((V[:, 1] + .5) / .7) ** 2)); return V
    add(rbox, 'back', (1.40, 2.72, .28), B @ C(0, .02, -.08), cu, .11, 2, bend=lean, cuts=(3, 3, 0), off='Z', weight=.95)
    add(rbox, 'head', (.95, .55, .32), C(x, 7.95, -3.83) @ R(math.radians(8), 0, 0), cu, .12, 2, weight=.8); [add(rbox, 'horn%d' % s, (.06, .40, .05), B @ C(s * .26, 1.45, .10), st, .015, 0, off='yY', weight=.4) for s in (-1, 1)]
    # the armour wing on the door's side
    s = 1 if x > 0 else -1; A = C(x + s * .82, 5.85, -4.4) @ R(math.radians(8), 0, 0); q = [(-.52, -1.25), (.40, -1.25), (.52, -.9), (.52, .55), (.30, 1.12), (.02, 1.25), (-.52, 1.25)]
    V = [(e, b_, a_) for e in (-.06, .06) for a_, b_ in q]; k = len(q); F = [list(range(k))[::-1], [i + k for i in range(k)]] + [(i, (i + 1) % k, k + (i + 1) % k, k + i) for i in range(k)]; F = [f[::-1] for f in F] if np.cross(np.array(V[F[0][1]]) - V[F[0][0]], np.array(V[F[0][2]]) - V[F[0][0]])[0] > 0 else F
    a_ = mesh(tag + 'wing', V, F, sh, A, angle=30, weight=.7); e = a_.modifiers.new('b', 'BEVEL'); e.width = .025; e.segments = 1; a_.modifiers.move(1, 0); o.append(a_)
    # the harness, buckled over an empty seat
    f = lambda *p: go(B, np.array(p, float)); al = (1, 0, 0); G = lambda y: -.225 - .06 * math.cos(.33 * 1.9) * (1 + .5 * math.sin(y * 2.2))
    for s in (-1, 1): add(ribbon, 'har%d' % s, np.concatenate([f((s * .30, 1.42, .16), (s * .30, 1.46, .02), (s * .31, 1.38, -.235), (s * .32, .95, G(.95) - .022), (s * .32, .3, G(.3) - .022), (s * .29, -.35, G(-.35) - .01), (s * .20, -.85, G(-.85) - .02), (s * .13, -1.08, G(-1.08) - .05)), [(x + s * .08, 4.955, -4.72)]]), al, .15, wb, .022, weight=.8); add(buckle, 'hb%d' % s, f((s * .32, .55, G(.55) - .045))[0], (1, 0, 0), B[:3, 1], .21, .15, st)
    c = np.array([x, 4.88, -4.80]); add(lathe, 'boss', [(.13, 0), (.13, .05), (.10, .07), (0, .07)], C(*c) @ R(math.radians(-16), 0, 0), st, 10, 40, weight=1.)
    for s in (-1, 1): add(ribbon, 'lap%d' % s, [(x + s * .755, 4.62, -4.66), (x + s * .73, 4.87, -4.69), (x + s * .60, 4.965, -4.72), (x + s * .36, 4.945, -4.77), (x + s * .10, 4.925, -4.80)], (0, .42, -.9), .16, wb, .022, 0, weight=.8)
    # a headset over the headrest
    # stick, lever, pedals
    boot = once('boot', cloth, (34, 34, 33), 51); add(lathe, 'boot', [(.21, 0), (.20, .06), (.13, .12), (.14, .17), (.07, .28)], C(x, 3.5, -6.0), boot, 9, 60, weight=.6)
    add(cord, 'cyc', [(x, 3.7, -6.0), (x, 4.3, -6.12), (x, 4.75, -6.28), (x, 5.15, -6.30), (x, 5.45, -6.21)], [.06, .055, .05, .048, .05], bk, 6, 1, weight=.7); gr = C(x, 5.62, -6.22) @ R(math.radians(-10), 0, 0)
    add(lathe, 'grip', [(.05, -.21), (.085, -.19), (.075, -.08), (.09, .0), (.08, .09), (.10, .17), (.075, .235), (0, .245)], gr, bk, 8, 60, weight=1.); add(rbox, 'trig', (.05, .10, .05), gr @ C(0, .03, -.095), once('red_btn', plastic, (170, 40, 32), .35, .3), .015, 1, weight=.7); add(rbox, 'hat', (.06, .04, .06), gr @ C(.03, .245, .02), once('red_btn', plastic, (170, 40, 32), .35, .3), .015, 1, weight=.7)
    cx = x - .95; add(cord, 'col', [(cx, 3.72, -4.62), (cx, 4.1, -4.95), (cx, 4.42, -5.45), (cx, 4.60, -5.78)], .055, bk, 6, 1, weight=.6); add(cord, 'colg', [(cx, 4.57, -5.70), (cx, 4.64, -5.86), (cx, 4.76, -6.12), (cx, 4.80, -6.22)], [.085, .095, .095, .08], bk, 9, weight=.8); add(rbox, 'colh', (.19, .12, .16), C(cx, 4.84, -6.24) @ R(math.radians(-26), 0, 0), bk, .03, 1, weight=.8)
    for s in (-1, 1):
        p = C(x + s * .36, 3.78, -7.70) @ R(math.radians(-22), 0, 0); add(rbox, 'ped%d' % s, (.32, .50, .06), p, once('pedal', paint, (70, 72, 74), .5, 1.2, 52, rows=[('x', 'y', 3.70, .07), ('x', 'y', 3.78, .07), ('x', 'y', 3.86, .07)]), .02, 1, weight=.7); add(cord, 'pa%d' % s, [(x + s * .36, 3.52, -7.55), (x + s * .36, 3.62, -7.95), (x + s * .36, 3.76, -7.76)], .035, st, 5, weight=.4)
    # the headset, on the headrest
    hb = [(x - .60, 7.92, -3.84), (x - .61, 8.12, -3.82), (x - .44, 8.30, -3.79), (x, 8.37, -3.78), (x + .44, 8.30, -3.79), (x + .61, 8.12, -3.82), (x + .60, 7.92, -3.84)]; add(ribbon, 'band', hb, (0, .12, 1), .13, bk, .045, 0, weight=.7)
    for s in (-1, 1): add(lathe, 'cup%d' % s, [(.12, 0), (.20, .03), (.20, .10), (.12, .15), (0, .155)], C(x + s * .485, 7.88, -3.84) @ R(0, 0, -s * math.pi / 2), bk, 9, 60, weight=.8)
    add(cord, 'mic', [(x - .68, 7.80, -3.92), (x - .69, 7.62, -4.12), (x - .55, 7.52, -4.34), (x - .30, 7.50, -4.42)], .022, bk, 4, 1, weight=.5); add(rbox, 'mich', (.14, .09, .08), C(x - .24, 7.50, -4.43), boot, .03, 1, weight=.7)
    return o

def build():
    o, g = [], []; bk = once('blk', plastic, (30, 30, 31), .5, .6, .4, 6, .4); da = once('dash', dash); sc = once('screens', screens); st = once('steel', paint, STEEL, .38, .5, 5, (178, 178, 172), 0); kn = once('knob', plastic, (96, 97, 95), .45, .4, .4, 8, .6); wh = once('white', plastic, (206, 204, 192), .4, .3, .5, 9); am = once('amb_kn', plastic, (196, 150, 50), .4, .3, .5, 10)
    # floor
    f = [(-3.38, -3.62), (3.38, -3.62), (3.38, -7.5), (2.75, -10.3), (-2.75, -10.3), (-3.38, -7.5)]; m = mesh('cfloor', [(x, 3.5, z) for x, z in f], [list(range(6))], once('cfloor', paint, (54, 57, 47), .55, 1., 61, rows=[('z', 'x', -.62, .4), ('z', 'x', .62, .4), ('x', 'z', -5.9, .4)], seams=[('x', 0), ('z', -6)], dirt=.5, low=3.5), weighted=False, weight=.6); o.append(m)
    o += seat(-1.55, 'L', True) + seat(1.55, 'R', False)
    # ── the dashboard ──
    o.append(rbox('dash', (5.5, 1.72, .24), DASH, da, .06, 2, cuts=(0, 0, 0), weight=.95)); o.append(rbox('dfoot', (1.5, 1.35, .30), C(0, 4.45, -9.0), da, .05, 1, off='yY', weight=.5))
    leg = [rbox('dleg%d' % s, (.10, 1.6, .22), C(s * 2.3, 4.3, -9.05), da, .02, 1, off='yY', weight=.4) for s in (-1, 1)]; o += leg
    sh = once('hood', plastic, (30, 31, 31), .85, 1., .2, 11, .5, 60, 2.2, dust=.5)
    def hood(V): V = V.copy(); V[:, 1] -= .05 * S(np.abs(V[:, 0]), 2.2, 2.85) + .07 * S(V[:, 2], .2, .5); return V
    o.append(rbox('hood', (5.7, .15, 1.0), C(0, 6.84, -8.55) @ R(math.radians(-4), 0, 0), sh, .06, 1, bend=hood, cuts=(3, 0, 1), weight=.7))
    for i, x in enumerate((-2, -.95, .95, 2)):
        a = DASH @ C(x, .05, .122); tw = lambda n: {} if i == 0 else dict(twin=n + '0'); o.append(frame('bez%d' % i, .86, .66, .085, .055, a, bk, weight=1.1, **tw('bez'))); g.append(cellquad('scr%d' % i, 'panel', 'd%d' % i, DASH @ C(x, .05, .145), .86, .66, sc, 3, weight=1.))
        for j in range(5): o.append(rbox('key%d%d' % (i, j), (.10, .055, .04), a @ C(-.30 + .15 * j, -.375, .05), kn, .012, 0, off='z', weight=.8, **({} if (i, j) == (0, 0) else dict(twin='key00'))))
        if 0: o.append(lathe('dk%d' % i, [(.055, 0), (.045, .075), (0, .075)], a @ C(.36, .375, .04) @ R(math.pi / 2, 0, 0), kn, 8, 50, weight=.8, **tw('dk')))
    for i, (x, y) in enumerate(((-.24, .25), (.24, .25), (-.24, -.21), (.24, -.21))):
        a = DASH @ C(x, y, .12); o.append(lathe('rim%d' % i, [(.225, 0), (.222, .045), (.195, .055), (.175, .02)], a @ R(math.pi / 2, 0, 0), bk, 11, 50, weight=1.1, **({} if i == 0 else dict(twin='rim0')))); g.append(disc('dial%d' % i, 'r%d' % i, .178, DASH @ C(x, y, .142), sc, weight=1.15))
        0 and [o.append(rbox('scw%d%d' % (i, j), (.035, .035, .02), a @ C(sx * .2, sy * .2, .0), st, .008, 0, off='z', weight=.6, **({} if (i, j) == (0, 0) else dict(twin='scw00')))) for j, (sx, sy) in enumerate(((-1, 1), (1, 1)))]
    a = DASH @ C(0, .635, .122); o.append(frame('anf', 1.62, .20, .05, .04, a, bk, weight=.9)); g.append(cellquad('ann', 'panel', 'an', DASH @ C(0, .635, .14), 1.62, .20, sc, 2, weight=1.2))
    for i in range(16):     # switches in two rows, knobs between
        x = -2.45 + i * .33
        if abs(x) < .45: continue
        a = DASH @ C(x, -.52, .12); up = 1 if (i * 7) % 5 else -1; q = cord('sw%d' % i, [pt(a, 0, 0, .02), pt(a, 0, up * .035, .08), pt(a, 0, up * .05, .12)], [.016, .02, .024], wh if i % 4 else am, 4, weight=.7); o.append(q)
        if i % 2 == 0: o.append(lathe('kn%d' % i, [(.078, 0), (.066, .055), (.045, .10), (0, .10)], DASH @ C(x + .165, -.70, .12) @ R(math.pi / 2, 0, 0), kn, 7, 50, weight=.8, **({} if i == 0 else dict(twin='kn0'))))
    # the compass, and a walrus somebody stuck beside it
    o.append(rbox('comp', (.36, .28, .28), C(0, 7.05, -8.55), bk, .06, 2, off='', weight=.9)); g.append(cellquad('compf', 'panel', 'com', C(0, 7.05, -8.405), .22, .165, sc, 2, weight=1.2)); o.append(frame('compr', .22, .165, .03, .012, C(0, 7.05, -8.411), st, weight=.7))
    wa = once('wally', plastic, (120, 84, 60), .5, .5, .4, 12, .3); tu = once('tusk', plastic, (232, 222, 200), .35, .2, .2, 13); A = C(-1.45, 6.885, -8.30) @ R(0, .25, 0)
    o += [egg('w_body', (.30, .30, .26), A @ C(0, .11, 0), wa, 9, 5, weight=1.2), egg('w_head', (.22, .20, .20), A @ C(0, .30, .035), wa, 9, 5, weight=1.2), egg('w_nose', (.17, .10, .11), A @ C(0, .265, .115), once('snout', plastic, (176, 136, 104), .5, .5, .3, 14), 8, 4, weight=1.)]
    o += [cord('w_t%d' % s, [pt(A, s * .04, .235, .15), pt(A, s * .045, .16, .165), pt(A, s * .04, .11, .155)], [.018, .015, .006], tu, 4, weight=.8) for s in (-1, 1)] + [egg('w_e%d' % s, (.03, .035, .02), A @ C(s * .055, .33, .122), once('eye', plastic, (14, 14, 14), .15, .1), 5, 3, weight=.6) for s in (-1, 1)] + [egg('w_f%d' % s, (.16, .05, .13), A @ C(s * .15, .03, .06) @ R(0, s * .5, 0), wa, 6, 4, weight=.7) for s in (-1, 1)]
    # ── the console between the seats ──
    o.append(rbox('con', (1.0, 1.75, 3.16), CON, da, .07, 2, off='yz', weight=.8)); T = CON @ C(0, .876, 0) @ R(-math.pi / 2, 0, 0)       # its top: x right, y toward the nose, z up
    o.append(frame('conf', .62, .90, .05, .04, T @ C(0, .0, 0), bk, weight=1.)); g.append(cellquad('cons', 'panel', 'con', T @ C(0, .0, .018), .62, .90, sc, 2, weight=1.1))
    for i in range(12): o.append(lathe('ck%d' % i, [(.065, 0), (.052, .055), (.036, .09), (0, .09)], T @ C(-.32 + .213 * (i % 4), -.66 - .20 * (i // 4), 0) @ R(math.pi / 2, 0, 0), am if i == 5 else kn, 6, 50, weight=.75, **({} if i in (0, 5) else dict(twin='ck0'))))
    o.append(frame('conp', .82, .62, .025, .02, T @ C(0, -.86, 0), bk, weight=.6)); o.append(rbox('gear', (.28, .05, .34), T @ C(-.24, .74, .02) @ R(math.pi / 2, 0, 0), da, .015, 1, off='y', weight=.7))
    for i, (x, h) in enumerate(((-.30, .30), (-.18, .30), (.22, .26))): c = pt(T, x, .74, .02); e = pt(T, x, .66 - .1 * i, h); o.append(cord('lev%d' % i, [c, e], .018, st, 5, weight=.6)); o.append(egg('levk%d' % i, (.09, .10, .09), C(*e), once('red_btn', plastic, (170, 40, 32), .35, .3) if i < 2 else am, 6, 4, weight=.8))
    # a folded map stuck beside the console
    mp = once('map', printed_map); o.append(rbox('map', (.05, .62, .95), C(.535, 4.18, -6.6) @ R(math.radians(11), 0, -.06), mp, .012, 1, off='x', weight=.8))
    # ── over the pilots' heads ──
    o.append(rbox('over', (1.1, .34, 2.6), C(0, 9.18, -6.3), da, .06, 2, off='Y', weight=.7))
    for i, z in enumerate((-7.15, -6.45, -5.75)):
        a = C(0, 9.01, z) @ R(math.pi / 2, 0, 0) @ R(0, 0, 0); o.append(frame('of%d' % i, .86, .42, .045, .03, a, bk, weight=.8, **({} if i == 0 else dict(twin='of0')))); g.append(cellquad('opan%d' % i, 'panel', 'o%d' % i, C(0, 8.993, z) @ R(math.pi / 2, 0, 0), .86, .42, sc, 2, weight=.9))
    for i in range(6): o.append(cord('osw%d' % i, [(-.40 + .16 * i, 9.0, -5.32), (-.40 + .16 * i, 8.93, -5.30), (-.40 + .16 * i, 8.89, -5.28)], [.016, .02, .024], wh if i % 3 else am, 4, weight=.6))
    return dict(cockpit=o, panel=g)
def printed_map(name):
    n = N(name); y, z = n.X[1], n.X[2]; g = n.noise(2.2, n.R, 4, .6, .5, 5); r = n.line(n.noise(1.6, n.R, 2, .5, .4, 9), .5, .018); c = n.mix(A((214, 206, 176)), A((150, 172, 128)), n.step(g, .46, .52)); c = n.mix(c, A((120, 156, 180)), n.step(n.noise(1.3, n.R, 3, .5, .3, 6), .60, .63)); c = n.mix(c, A((170, 60, 44)), r); return n.done(n.new_mix(c, .8), .8)
