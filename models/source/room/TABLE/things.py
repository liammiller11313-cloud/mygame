"""Everything of the TABLE set but Wally: the table, what is on it, the things for the hands, the TV, its bench, the cabinet."""
from stuff import *
WOOD, WOOD_DARK, WOOD_PALE = (118, 74, 43), (84, 51, 31), (164, 114, 70)
BLACK, INK, CREAM, RED = (22, 22, 25), (32, 32, 37), (232, 218, 188), (154, 46, 38)
pi = math.pi
ALL = {}
def thing(f): ALL[f.__name__] = f; return f
_m = {}
def once(name, f, *a, **k):
    """A material is made once and used by all."""
    m = _m.get(name)
    if m is None: m = _m[name] = f(name, *a, **k)
    return m
def tall(objs): return dict(objects=objs)
TABLE = C(0, 1.5, -1.6)          # the middle of the coffee table's top

# ── the coffee table ─────────────────────────────────────────────────────────
@thing
def CoffeeTable():
    o = []; rings = [(2.45, -.85, .205, 1.), (1.02, -.62, .20, .75), (-1.12, -.44, .19, .5)]
    top = once('table_top', wood, WOOD, 'x', plank=.675, gloss=.40, wear=.75, seed=2, dents=1., rings=rings, at=C(0, 0, -1.6 + 1.35)); dark = once('table_dark', wood, WOOD_DARK, 'x', gloss=.46, wear=.6, seed=5); leg = once('table_leg', wood, WOOD_DARK, 'y', gloss=.46, wear=.9, seed=7)
    o.append(slab('top', rrect(6.2, 2.7, .16, 4), TABLE @ C(0, -.17, 0), top, .17, .045, 3, weight=1.15))
    o.append(rbox('apron', (5.72, .24, 2.22), TABLE @ C(0, -.285, 0), dark, .02, 1, off='yY', weight=.7)); o.append(rbox('shelf', (5.5, .11, 2.06), TABLE @ C(0, -1.08, 0), once('table_shelf', wood, WOOD, 'x', plank=.69, gloss=.5, wear=.5, seed=9, at=C(0, 0, -1.6)), .025, 1, weight=.65, off='y'))
    for i, (x, z) in enumerate(((-1, -1), (1, -1), (-1, 1), (1, 1))):
        def taper(V): k = .80 + .20 * S(V[:, 1:2], -.65, .1); return V * np.concatenate([k, np.ones_like(k), k], 1)
        o.append(rbox('leg%d' % i, (.30, 1.36, .30), TABLE @ C(x * 2.72, -.82, z * 1.0), leg, .04, 1, off='y', bend=taper, cuts=(0, 2, 0), weight=.75))
    # below: two games and what was read last month
    fibre = once('box_side_blue', card, (46, 76, 112), 3); fr = once('box_side_red', card, (150, 52, 40), 4); inner = once('box_low', card, (214, 200, 170), 5)
    def game(nm, w, h, d, at, pic, side, words):
        t = lambda p, n: (p[0] / w + .5, .5 - p[2] / d) if n[1] > .7 else (.01, .01); sd = lambda p, n: (0, 0)
        o.append(rbox(nm + 'lid', (w, h * .74, d), at @ C(0, h * .13, 0), once(nm + 'print', printed, pic, .5), .022, 1, off='y', uv=t, weight=.9)); o.append(rbox(nm + 'low', (w - .05, h * .4, d - .05), at @ C(0, -h * .3, 0), inner, .015, 1, off='yY', weight=.5)); dens(o[-2], lambda c, n: 1. if n[1] > .5 else .6)
    game('blue', 1.7, .27, 1.2, TABLE @ C(-1.3, -.888, .12) @ R(0, .08, 0), 'game_blue', fibre, ''); game('red', 1.5, .23, 1.1, TABLE @ C(-1.22, -.638, .10) @ R(0, -.12, 0), 'game_red', fr, '')
    pages = once('pages', leaves); mags = [((60, 92, 96), .2), ((206, 160, 70), .05), ((168, 70, 54), .32), ((90, 104, 134), .16)]
    for i, (c, t) in enumerate(mags):
        at = TABLE @ C(1.25 + .03 * (i % 2), -1.025 + .058 * i + .03, .16) @ R(0, t, 0); o.append(rbox('old%d' % i, (.92, .056, 1.22), at, once('cover%d' % i, printed_plain, c, i), .012, 1, off='y', weight=.55))
    # a mug on a cork mat, cocoa gone cold in it
    glaze = once('mug', plastic, (222, 216, 202), .16, .1, .3); at = TABLE @ C(2.52, 0, .74); o.append(lathe('mat', [(.29, 0), (.29, .025), (.275, .034), (0, .034)], at, once('cork', cork), 20, 40, weight=.9)); at = at @ C(0, .034, 0) @ R(0, -.6, 0)
    o.append(lathe('mug', [(.135, 0), (.165, .012), (.176, .05), (.180, .40), (.186, .420), (.166, .418), (.163, .345)], at, once('mug_band', mug_band), 20, 60, weight=1.2)); o.append(lathe('cocoa', [(.165, .345), (.150, .340), (0, .340)], at, once('cocoa', cocoa), 20, 60)); o.append(tube('ear', [(.165, .335, 0), (.25, .352, 0), (.305, .30, 0), (.312, .22, 0), (.27, .145, 0), (.168, .115, 0)], .032, glaze, 7, at, ends=False, smooth=None))
    # what missed the bowl
    hi = {}
    for i, (x, z) in enumerate(((2.92, -.12), (2.62, .16), (1.32, .02), (1.72, .28))):
        at = TABLE @ C(x, .072, z) @ R(i * 1.3, i * 2.1, .4); k = kernel('crumb%d' % i, i % 3, at, .165); k['weight'] = 1.; k['cage'] = .032; o.append(k); hi[k.name] = [kernel('hc%d' % i, i % 3, at, .165, True)]
    return dict(objects=o, high=hi, weight=1.)

def leaves(name):
    n = Mix(name); v = n.room((.6, 60, .6)); c = n.mix(lin(226, 214, 188), lin(176, 158, 128), n.step(n.noise(2, v, 2), .4, .7)); return n.done(c, .85)
def printed_plain(name, c, seed):
    n = Mix(name); X = n.xyz(n.geo.outputs['Normal']); g = n.noise(4, None, 5, .6, .4, seed); lines = n.noise(1.4, n.room((.5, 90, .5)), 2, .5, 0, seed); side = n.mix(lin(222, 210, 186), lin(150, 134, 110), n.step(lines, .4, .65)); top = n.new_mix(lin(*c), n.add(.85, n.mul(g, .3))); return n.done(n.mix(side, top, n.step(X[2], .4, .8)), n.add(.35, n.mul(g, .2)), 0, n.noise(2, None, 3), .01)
def cork(name): n = Mix(name); g = n.noise(30, None, 3, .7); c = n.mix(lin(192, 142, 92), lin(120, 78, 44), n.step(g, .5, .68)); return n.done(c, .9, 0, g, .006)
def mug_band(name):
    n = Mix(name); X = n.xyz(n.P); y = n.sub(X[2], 1.534); a = n.math('MAXIMUM', n.math('MULTIPLY', n.step(y, .10, .108), n.step(y, .175, .167)), n.math('MULTIPLY', n.step(y, .20, .208), n.step(y, .232, .224))); return n.done(n.mix(lin(226, 220, 206), lin(170, 70, 50), a), n.add(.14, n.mul(n.noise(5, None, 4), .12)), 0, n.noise(7, None, 2), .004)
def cocoa(name): n = Mix(name); c = n.mix(lin(76, 42, 24), lin(126, 82, 54), n.step(n.noise(9, None, 4, .6, 1.5), .54, .66)); return n.done(c, .12)

# ── popcorn ──────────────────────────────────────────────────────────────────
def corn_f(kind):
    r = np.random.default_rng(20 + kind); n = 7; d = r.normal(size=(n, 3)); d /= np.linalg.norm(d, axis=1, keepdims=True)
    for _ in range(40):                                     # even them out, so that it is a flower and not a lump
        q = d[:, None] - d[None]; d += .05 * (q / np.maximum((q ** 2).sum(-1, keepdims=True), .05)).sum(1); d /= np.linalg.norm(d, axis=1, keepdims=True)
    rad = r.uniform(.17, .26, n); far = r.uniform(.24, .31, n)
    def f(P):
        o = np.linalg.norm(P, axis=-1) - .20
        for u, a, b in zip(d, rad, far): o = melt(o, np.linalg.norm(P - u * b, axis=-1) - a, .035)
        return o
    return f
_corn = {}
def corn_mat(name):
    n = Mix(name); co = n.new('ShaderNodeTexCoord').outputs['Object']; l = n.new('ShaderNodeVectorMath', operation='LENGTH'); n.to(co, l.inputs[0]); d = l.outputs['Value']; g = n.noise(5, co, 3); c = n.mix(lin(226, 166, 70), lin(252, 238, 200), n.step(n.add(d, n.mul(n.sub(g, .5), .24)), .255, .40)); c = n.mix(c, lin(255, 247, 220), n.step(d, .43, .53)); return n.done(c, .72, 0, n.noise(9, co, 3, .55), .0035)
def kernel(name, kind, at, size, fine=False):
    m = at.copy(); m[:3, :3] = m[:3, :3] * size
    k_ = (kind, fine)
    if k_ not in _corn:
        o = skin('corn%d' % kind, corn_f(kind), (-.62,) * 3, (.62,) * 3, .06, once('corn', corn_mat), coarse=not fine)
        if not fine:                                       # the rough one is the fine one with most of its corners taken away, so its lobes stay where they are
            q = o.modifiers.new('d', 'DECIMATE'); q.use_collapse_triangulate = True; q.ratio = 84. / sum(len(p.vertices) - 2 for p in o.data.polygons); dg = bpy.context.evaluated_depsgraph_get(); m2 = bpy.data.meshes.new_from_object(o.evaluated_get(dg)); bpy.data.objects.remove(o); o = bpy.data.objects.new('c', m2); m2.polygons.foreach_set('use_smooth', np.ones(len(m2.polygons), bool))
        _corn[k_] = (o.name, o.data); bpy.data.objects.remove(o)
    base, me = _corn[k_]; o = bpy.data.objects.new(name, me.copy()); bpy.context.scene.collection.objects.link(o); Q = np.array([[1, 0, 0], [0, 0, -1], [0, 1, 0]], float); M = np.eye(4); M[:3, :3] = Q @ m[:3, :3] @ Q.T; M[:3, 3] = Q @ m[:3, 3]
    from mathutils import Matrix
    o.matrix_world = Matrix(M.tolist()); return o

@thing
def PopcornBowl():
    """In its own frame, as CastProps has it: the foot on 0, the rim at .5, 1.12 across."""
    n = Mix('enamel'); b = np.array(lin(178, 52, 42)); X = n.xyz(n.P); r = n.math('SQRT', n.add(n.math('POWER', X[0], 2.), n.math('POWER', X[1], 2.))); g = n.noise(3, None, 4, .6, .4); c = n.new_mix(b, n.add(.86, n.mul(g, .28))); rim = n.step(X[2], .468, .476); c = n.mix(c, lin(236, 226, 206), rim); up = n.step(n.xyz(n.geo.outputs['Normal'])[2], .05, .25); ins = n.mul(up, n.step(r, .555, .54)); c = n.mix(c, lin(232, 222, 202), ins); chip = n.mul(n.step(n.noise(7, None, 3, .6, 0, 3), .66, .70), n.edge(.03, .05, .25)); c = n.mix(c, lin(48, 40, 40), chip)
    dots = n.math('MULTIPLY', n.step(n.math('ABSOLUTE', n.sub(X[2], .30)), .034, .030), n.sub(1, ins)); a = n.math('ARCTAN2', X[1], X[0]); w = n.math('PINGPONG', n.mul(a, 16 / 2 / pi), .5); c = n.mix(c, lin(236, 226, 206), n.mul(dots, n.step(w, .27, .22))); M = n.done(c, n.add(.22, n.mul(n.step(n.noise(4, None, 5, .6, 1), .45, .65), .16)), 0, n.sub(0, chip), .004)
    prof = [(.30, 0), (.335, .0), (.345, .02), (.335, .055), (.37, .075), (.47, .17), (.525, .29), (.548, .42), (.556, .462), (.568, .480), (.566, .498), (.548, .506), (.530, .494), (.515, .42), (.49, .30), (.43, .18), (.32, .10), (0, .085)]
    return dict(objects=[dens(lathe('bowl', [(0, .018), (.27, .018)] + prof, C(), M, 30, 50), lambda c, n: .3 if c[1] < .05 and n[1] < -.5 else (.5 if n[1] > .3 and c[1] < .3 else 1.))], weight=1.05, alone=True, more=dict(frame='own', grip=[0, .1, 0], rest=[2.15, 1.5, -2.15, 0]))
@thing
def Popcorn():
    """What is in the bowl, in the bowl's own frame."""
    r = np.random.default_rng(4); o = []; n = Mix('heap'); g = n.cells(13, None, 'F1'); k = n.noise(16, None, 3); c = n.mix(lin(246, 224, 172), lin(196, 134, 56), n.step(n.add(g, n.mul(k, .35)), .42, .95)); c = n.mix(c, lin(110, 68, 28), n.step(g, .55, .85)); H_ = n.done(c, .8, 0, n.sub(1, g), .06)
    o.append(lathe('heap', [(.522, .43), (.49, .475), (.40, .52), (.25, .56), (0, .58)], C(), H_, 18, 180, wob=lambda a, q, y: (q, y + (.018 * math.sin(a * 5 + q * 20) if q < .5 else 0)), weight=.7)); pts = []
    for i in range(900):
        t, q = r.random() * 2 * pi, .465 * r.random() ** .42; y = .535 + .12 * (1 - (q / .5) ** 2); p = np.array((q * math.cos(t), y + r.uniform(-.005, .02), q * math.sin(t)))
        if all(np.linalg.norm(p - w) > .122 for w in pts): pts.append(p)
        if len(pts) == 26: break
    for p in list(pts)[:4]: 
        q = p * (.55, 1, .55) + (0, .085, 0)
        if all(np.linalg.norm(q - w) > .125 for w in pts): pts.append(q)
    hi = {}
    for i, p in enumerate(pts):
        at, z = C(*p) @ R(*r.uniform(0, 6, 3)), r.uniform(.17, .215); k = kernel('pc%d' % i, i % 3, at, z); k['weight'] = 1.8; k['cage'] = .032; o.append(k)
        if i < 3: hi['pc%d' % i] = [kernel('hi%d' % i, i, at, z, True)]
        else: k['twin'] = 'pc%d' % (i % 3)
    return dict(objects=o, high=hi, weight=1.05, alone=True, more=dict(frame='own', open='below', rest=[2.15, 1.5, -2.15, 0]))
@thing
def Kernel():
    """One, for the air."""
    k = kernel('single', 1, C(), .17); k['cage'] = .032
    return dict(objects=[k], high=[kernel('hisingle', 1, C(), .17, True)], weight=1.2, alone=True, more=dict(frame='own', rest=[1.95, 1.572, -.75, 0]))

# ── the pizza ────────────────────────────────────────────────────────────────
GAP_AT = -1.62                     # where the slice is gone: toward the couch, a little to the right
BOX = TABLE @ C(-.55, 0, -.1) @ R(0, .1, 0)
@thing
def PizzaBox():
    o = []; c = once('card', card, (200, 164, 116), 1, rib='x', at=BOX); inside = once('card_in', card, (188, 150, 102), 2, grease=[(.42, .60, .34), (.1, .55, .30), (.35, .95, .22), (-.8, .85, .12), (.9, -.8, .1)], rib='x', at=BOX); W = 2.3
    o.append(rbox('floor', (W - .06, .04, W - .06), BOX @ C(0, .022, 0), inside, .01, 1, off='yxXzZ', weight=.6))
    def bow(k): return lambda V: V + np.stack([np.zeros(len(V)), np.zeros(len(V)), k * (1 - (2 * V[:, 0] / W) ** 2) * S(V[:, 1], -.1, .13)], 1)
    for i, (t, k) in enumerate(((0, .02), (pi / 2, .03), (-pi / 2, .025), (pi, .0))): o.append(rbox('wall%d' % i, (W, .26, .045), BOX @ R(0, t, 0) @ C(0, .132, W / 2 - .022), c, .015, 1, off='y', cuts=(3, 0, 0), bend=bow(k), weight=.8))
    LID = BOX @ C(0, .25, -W / 2 + .02) @ R(-2.33, 0, 0)       # hangs over the table's far edge with its end on the rug: standing up it would be in front of the TV and of their faces, and half open it would hang in the air
    lin_ = once('card_lid', card, (194, 156, 108), 3, grease=[(.35, 1.25, .5), (-.4, .8, .38), (.1, .5, .3)], rib='x', at=LID @ R(pi / 2, 0, 0)); pr = once('card_print', card, (206, 172, 126), 4, print_='lid')
    def sag(V): return V + np.stack([np.zeros(len(V)), np.zeros(len(V)), -.07 * (V[:, 1] / 1.13) * np.abs(V[:, 1] / 1.13) - .035 * (V[:, 0] / 1.15) ** 2 + .03 * (V[:, 0] / 1.15) * (V[:, 1] / 1.13)], 1)
    o.append(rbox('lid_in', (W, 2.26, .02), LID @ C(0, 1.13, .012), lin_, .008, 1, off='zxXyY', cuts=(4, 4, 0), bend=sag, weight=.7)); o.append(rbox('lid_out', (W, 2.26, .02), LID @ C(0, 1.13, -.012), pr, .008, 1, off='Z', cuts=(4, 4, 0), bend=sag, uv=lambda p, n: (.5 - p[0] / W, p[1] / 2.26 + .5), weight=.85))
    # the lid's flaps, that fold in when it is shut
    for s in (-1, 1): o.append(rbox('flap%d' % s, (.03, 2.02, .22), LID @ C(s * (W / 2 - .045), 1.13, .125) @ R(0, s * .22, 0), c, .01, 1, off='', bend=lambda V, s=s: sag(V + (s * (W / 2 - .045), 0, 0)) - (s * (W / 2 - .045), 0, 0), cuts=(0, 2, 0), weight=.6))
    o.append(rbox('flapt', (1.96, .21, .03), LID @ C(0, 2.21, .10) @ R(1.15, 0, 0), c, .01, 1, cuts=(2, 0, 0), bend=lambda V: V + np.stack([V[:, 0] * 0, V[:, 0] * 0, .035 * (V[:, 0] / 1.15) ** 2], 1), weight=.6))
    # the pizza: seven slices, one gone, each a little on its own
    pm = once('pizza', printed, 'pizza_color', .4, 0., 'pizza_height', .05, .4, 'pizza_rough'); cut = once('pizza_side', side_of_pizza); RP = 1.03; r = np.random.default_rng(5); PZ = BOX @ C(0, .042, 0)
    for i in range(7):
        t0 = GAP_AT + pi / 4 + i * pi / 4; mid = t0 + pi / 8; sl = PZ @ C(.013 * math.cos(mid) * (1 + r.random()), 0, -.013 * math.sin(mid) * (1 + r.random())) @ (R(0, 0, 0)); V, F, U, ids = [], [], [], []; rad = [0, .22, .42, .62, .78, .86, .90, .95, .99, 1.0]; hi = [.085, .088, .09, .09, .088, .098, .135, .148, .11, .045]; na = 6
        for k in range(na + 1):
            a = t0 + .006 + (pi / 4 - .012) * k / na; bump = .010 * math.sin(a * 9) + .008 * math.sin(a * 17 + 1)
            for q, h in zip(rad, hi): rr = q * RP * (1 + (.018 * math.sin(3 * a) + .010 * math.sin(7 * a + 2)) * q); V.append((rr * math.cos(a), h + (bump if q > .84 and q < 1 else 0) + .006 * math.sin(a * 11 + q * 13), -rr * math.sin(a)))
        nr = len(rad); uv = lambda p: (p[0] / RP / 2 / 1.02 + .5, .5 + -p[2] / RP / 2 / 1.02)
        for k in range(na):
            for j in range(nr - 1):
                f = [k * nr + j, k * nr + j + 1, (k + 1) * nr + j + 1, (k + 1) * nr + j]; f = f[1:] if j == 0 else f; F.append(f); U.append([uv(V[w]) for w in f]); ids.append(0)
        if i in (0, 6):                                                # only where the gap shows it
            k = 0 if i == 0 else na; b0 = len(V); V += [(V[k * nr + j][0], 0., V[k * nr + j][2]) for j in range(nr)]
            for j in range(nr - 1): f = [k * nr + j, k * nr + j + 1, b0 + j + 1, b0 + j]; F.append(f[::-1] if k == 0 else f); U.append([(0, 0)] * 4); ids.append(1)
        o.append(mesh('slice%d' % i, V, F, [pm, cut], sl, angle=60, uv=U, matids=ids, weight=1.6))
    pep = once('pepperoni', pepper); spots = [(.40, 0), (.42, 1), (.70, 2), (.36, 3), (.70, 4), (.40, 5), (.70, 6), (.68, 0), (.71, 1.05), (.66, 3.05), (.67, 5.1)]
    for i, (q, k) in enumerate(spots):
        a = GAP_AT + pi / 4 + (k + .5) * pi / 4 + r.uniform(-.12, .12); q *= RP; p = (q * math.cos(a), .098, -q * math.sin(a)); size = r.uniform(.135, .155); prof = [(1., -.10), (1.0, .10), (.93, .17), (.80, .12), (.4, .03), (0, .02)]
        o.append(lathe('pep%d' % i, [(u * size, v * size * 1.0) for u, v in prof[1:]], PZ @ C(*p) @ R(r.uniform(-.08, .08), r.uniform(0, 6), r.uniform(-.08, .08)), pep, 10, 70, wob=lambda t, u, v, i=i: (u * (1 + .04 * math.sin(2 * t + i)), v + .10 * size * math.sin(2 * t + i) * (u > .1)), weight=1.45, **({'twin': 'pep%d' % (i % 4)} if i > 3 else {})))
    return dict(objects=o, weight=1.)
def side_of_pizza(name): n = Mix(name); X = n.xyz(n.P); y = n.sub(X[2], 1.542); c = n.mix(lin(222, 172, 106), lin(246, 206, 128), n.step(y, .045, .06)); c = n.mix(c, lin(196, 74, 34), n.mul(n.step(y, .048, .056), n.step(y, .072, .064))); return n.done(n.new_mix(c, n.add(.8, n.mul(n.noise(20, None, 3), .4))), .6, 0, n.noise(26, None, 3), .02)
def pepper(name):
    n = Mix(name); co = n.new('ShaderNodeTexCoord').outputs['Object']; g = n.noise(22, None, 3, .6); up = n.xyz(n.geo.outputs['Normal'])[2]; c = n.mix(lin(178, 72, 46), lin(146, 50, 32), n.noise(9, None, 3)); c = n.mix(c, lin(226, 134, 98), n.mul(n.step(g, .58, .68), .7)); e = n.edge(.03, .02, .16); c = n.mix(c, lin(104, 28, 16), n.mul(e, .75)); return n.done(c, n.add(.24, n.mul(g, .2)), 0, g, .008)

# ── cans, paper, the pad ─────────────────────────────────────────────────────
def can(o, i, at, label, crushed=0.):
    al = once('alu', metal, (196, 198, 202), .28, 2, .4, .1); m = Mix('m' + label); c = m.pic(label); g = m.noise(3, None, 4, .6, .5, i); m.done(m.new_mix(c, m.add(.9, m.mul(g, .2))), m.add(.24, m.mul(m.step(g, .42, .66), .16)), .55, m.mul(m.noise(3, None, 2), .5), .01); r = .18
    def wob(a, q, y):
        if not crushed or not .08 < y < .64: return q, y
        k = math.exp(-((y - .34) / .13) ** 2); return q * (1 - crushed * k * (.45 + .40 * math.cos(a - .6) + .16 * math.cos(3 * a + 1))), y - .07 * k * math.cos(a - .4)
    ys = [.075] + ([.075 + .54 * k / 8 for k in range(1, 8)] if crushed else [.35]) + [.615]
    o.append(lathe('can%d' % i, [(r, y) for y in ys], at, m.m, 18, 80, wob=wob, uv=True, weight=1.)); o.append(lathe('canb%d' % i, [(.128, 0), (.138, .008), (r, .075)], at, al, 18, 50, weight=.7)); o.append(lathe('cant%d' % i, [(r, .615), (.158, .668), (.156, .690), (.146, .690), (.140, .668), (0, .668)], at, al, 18, 40, weight=.9))
    o.append(slab('tab%d' % i, [(.030 * math.cos(t), .055 * math.sin(t) - .035) for t in np.linspace(0, 2 * pi, 10, endpoint=False)], at @ C(0, .672, 0) @ R(.10, .8, 0), al, .012, .004, 1, weight=.8)); o.append(mesh('hole%d' % i, [(.036 * math.cos(t), 0, .048 * math.sin(t) + .072) for t in np.linspace(2 * pi, 0, 10, endpoint=False)], [list(range(10))], once('hole', plastic, (14, 12, 12), .6), at @ C(0, .6705, 0) @ R(0, .8, 0), weighted=False, weight=.6))
@thing
def Cans():
    o = []; can(o, 0, TABLE @ C(1.05, 0, -.78) @ R(0, 2.4, 0), 'can_red'); can(o, 1, TABLE @ C(1.50, 0, -.44) @ R(0, -.5, 0), 'can_blue'); can(o, 2, TABLE @ C(-2.88, .172, .98) @ R(0, .12, 0) @ R(-pi / 2, 0, 0) @ R(0, 2.1, 0) @ C(0, -.34, 0), 'can_green', .55); return dict(objects=o, weight=1.15)
@thing
def Magazine():
    at = TABLE @ C(-2.17, 0, .66) @ R(0, -.10, 0); w, d = .86, 1.1
    def curl(V): u = V[:, 0] / w + .5; v = V[:, 2] / d + .5; k = np.maximum(u + v - 1.15, 0); return V + np.stack([-.05 * k, .16 * k ** 2 * (.4 + .6 * S(V[:, 1], -.02, .02)) + .012 * np.sin(u * 4 + v * 2) * S(V[:, 1], -.05, .02), -.04 * k], 1)
    pages = once('pages_open', leaves); o = [rbox('inside', (w - .03, .055, d - .03), at @ C(0, .030, 0), pages, .006, 1, off='yY', cuts=(5, 0, 6), bend=curl, weight=.7), rbox('cover', (w, .012, d), at @ C(0, .062, 0), once('mag', printed, 'magazine', .28, fold=.6), .004, 1, off='y', cuts=(5, 0, 6), bend=curl, uv=lambda p, n: (p[0] / w + .5, .5 - p[2] / d), weight=1.15)]
    # a pencil on it
    o.append(tube('pencil', [(-.16, .094, .30), (.30, .094, .12)], .024, once('pencil', plastic, (214, 156, 50), .4), 6, at, weight=.8)); o.append(tube('tip', [(-.16, .094, .30), (-.235, .094, .33)], [.024, .005], once('tip', wood, (206, 164, 112), 'x', gloss=.7), 6, at, ends=2, weight=.8)); o.append(tube('rubber', [(.30, .094, .12), (.35, .094, .1005)], .025, once('rubber', plastic, (196, 100, 92), .8), 6, at, ends=2, weight=.8)); return dict(objects=o, weight=1.15)
@thing
def Controller():
    at = TABLE @ C(-2.52, .085, -.62) @ R(0, .5, 0); o = []; body = once('pad', plastic, (64, 66, 76), .46, .8, .5, 3, .25)
    def f(P): Q = np.stack([np.abs(P[..., 0]), P[..., 1], P[..., 2]], -1); d = d_box(P, (0, .01, -.03), (.36, .082, .19), .07); d = melt(d, d_line(Q, (.34, .012, .02), (.43, -.025, .34), .112, .088), .09); return melt(d, d_egg(Q, (.30, .02, -.04), (.17, .092, .16)), .04)
    o.append(skin('pad', f, (-.62, -.16, -.34), (.62, .2, .54), (.064, .05, .064), body, at, keep=lambda M: M[:, 1] > -.062, weight=1.15)); black = once('padblack', plastic, (26, 26, 30), .5, .6, .3); grey = once('padgrey', plastic, (150, 152, 158), .4, .4)
    for s, (x, z) in enumerate(((-.155, .115), (.155, .115))): p = at @ C(x, .078, z) @ R([.10, -.06][s], 0, [.08, .14][s]); o.append(lathe('stick%d' % s, [(.030, 0), (.030, .055), (.066, .070), (.072, .082), (.066, .094), (.045, .086), (0, .084)], p, black, 12, 60, weight=1.)); o.append(lathe('well%d' % s, [(.098, .002), (.098, .016), (.086, .020), (.074, .006), (0, .004)], at @ C(x, .078, z), black, 14, 60, weight=.7))
    o.append(rbox('dx', (.19, .035, .062), at @ C(-.30, .108, -.055), grey, .012, 1, off='y')); o.append(rbox('dz', (.062, .035, .19), at @ C(-.30, .109, -.055), grey, .012, 1, off='y'))
    for i, (c, x, z) in enumerate((((206, 74, 62), .07, 0), ((74, 134, 200), -.07, 0), ((222, 182, 74), 0, -.07), ((92, 170, 96), 0, .07))): o.append(lathe('b%d' % i, [(.036, 0), (.036, .018), (.028, .027), (0, .030)], at @ C(.30 + x, .100, -.055 + z), once('pb%d' % i, plastic, c, .25, .2), 10, 60))
    for s in (-1, 1): o.append(leaf('mid%d' % s, .07, .032, at @ C(s * .07, .0975, -.07) @ R(-pi / 2, 0, 0), grey, weight=.8)); o.append(rbox('sh%d' % s, (.2, .06, .07), at @ C(s * .27, .03, -.225) @ R(0, -s * .12, 0), black, .02, 1, off='Z', weight=.7))
    o.append(rbox('led', (.06, .012, .018), at @ C(0, .092, -.02), once('led', plastic, (90, 170, 220), .3), .004, 1, off='y', weight=.7))
    g = lambda *p: tuple(go(at, p)); w = np.array; cord = [g(0, .01, -.22), g(0, .012, -.34), (-2.70, 1.535, -2.72), (-2.72, 1.525, -2.90), (-2.72, 1.47, -3.00), (-2.72, 1.1, -3.03), (-2.72, .40, -3.07), (-2.68, .15, -3.26), (-2.25, .135, -4.05), (-1.65, .135, -5.1), (-1.95, .13, -6.4), (-1.6, .10, -7.7), (-1.15, .05, -8.7)]
    o.append(tube('padcord', cord, .032, once('padcord', plastic, (30, 30, 34), .55), 4, smooth=2, ends=False, weight=.3)); return dict(objects=o, weight=1.0)

# ── for the hands ────────────────────────────────────────────────────────────
@thing
def Remote():
    """Its own frame: as long as z, the eye to -z, the buttons up (CastProps)."""
    k = once('remote', remote_mat); o = []; W, D = .34, .98; pt = lambda p, n: (p[0] / W + .5, .5 - p[2] / D) if n[1] > .3 else (.002, .002)
    L = [(x * (1 - .10 * S(z, .05, .49) - .0 * z), z) for x, z in rrect(W, D, [.09, .09, .055, .055], 5)]; Lt = np.array(L)
    # the case: a flat back, waisted sides, a soft top
    rings = [(.90, -.052), (.965, -.045), (.995, -.02), (1., .008), (.985, .034), (.95, .050), (.90, .058), (.6, .062)]; V, F = [], []; n = len(Lt); c = Lt.mean(0)
    for s, y in rings: ins = (1 - s) * W / 2; V += [(q[0] - math.copysign(min(ins, abs(q[0])), q[0]), y + .010 * S(abs(q[1]), .30, .49) * -1 * (y > 0), q[1] - math.copysign(min(ins, abs(q[1])), q[1])) for q in Lt]
    for a in range(len(rings) - 1): F += [[a * n + i, a * n + (i + 1) % n, (a + 1) * n + (i + 1) % n, (a + 1) * n + i] for i in range(n)]
    F.append([(len(rings) - 1) * n + i for i in range(n)]); F.append(list(range(n))[::-1]); V = np.array(V); P = V[F[-2]]; nn = sum(np.cross(P[i] - P[0], P[i + 1] - P[0]) for i in range(1, n - 1))
    if nn[1] < 0: F = [f[::-1] for f in F]
    U = [[pt(V[i], np.cross(V[f[1]] - V[f[0]], V[f[2]] - V[f[0]]) / 1e-9 if False else (0, 1 if V[i][1] > .03 else 0, 0)) for i in f] for f in F]; o.append(mesh('case', V, F, k, None, angle=60, uv=U, weight=1.0)); dens(o[-1], lambda c, n: .35 if n[1] < -.6 else (.8 if abs(n[1]) < .5 else 1.)); o[-1]['weight'] = 1.0
    gum = lambda nm, c: once(nm, plastic, c, .55, .5, .5, 2)
    def key(nm, x, z, w, d, m, h=.030, r=.016): o.append(slab(nm, rrect(w, d, r, 3), C(x, .056, z), m, h, .010, 2, weight=1.05))
    key('power', -.08, -.365, .088, .080, gum('kred', (184, 48, 40)), .034, .038); num = once('kgum', remote_keys)
    for r_ in range(3):
        for q in (-1, 0, 1): x, z = q * .1, .14 + r_ * .12; o.append(slab('n%d%d' % (r_, q), rrect(.074, .078, .020, 3), C(x, .056, z), num, .028, .010, 1, uv=lambda p, x=x, z=z: ((p[0] + x) / W + .5, .5 - (p[2] + z) / D), weight=1.1))
    # the ring of four and its heart
    dk = gum('kdark', (92, 92, 98)); ln = [(math.cos(t), math.sin(t)) for t in np.linspace(0, 2 * pi, 24, endpoint=False)]; o.append(lathe('ring', [(.108, 0), (.108, .020), (.098, .030), (.062, .024), (.052, .012), (.052, 0)], C(0, .054, -.125), dk, 26, 50, weight=1.05)); o.append(lathe('ok', [(.044, 0), (.044, .020), (.036, .028), (0, .031)], C(0, .056, -.125), gum('klight', (150, 148, 142)), 16, 50, weight=1.05))
    for t in range(4): o.append(slab('ar%d' % t, [(0, -.012), (.013, .008), (-.013, .008)], C(0, .0805, -.125) @ R(0, t * pi / 2, 0) @ C(0, 0, -.080), once('kprint', plastic, (222, 218, 206), .5), .004, .001, 1, weight=.9))
    for s in (-1, 1): o.append(slab('side%d' % s, rrect(.060, .068, .026, 3), C(s * .118, .054, .028), dk, .026, .010, 2, weight=1.)) if 0 else None
    # what it speaks through, and its battery lid's line is in the paint
    o.append(egg('eye', (.26, .072, .06), C(0, .004, -.472), once('ir', plastic, (58, 12, 16), .10, .1, .2), 10, 4, weight=.7)); o.append(lathe('lampwell', [(.026, 0), (.026, .008), (.020, .011), (.015, .004), (0, .003)], C(.1, .053, -.40), once('lampwell', plastic, (54, 16, 16), .3), 12, 60, weight=.8)); return dict(objects=o, weight=3.4, alone=True, more=dict(frame='own', grip=[0, 0, .18], rest=[.95, 1.553, -.75, math.degrees(.35)]))
def remote_mat(name):
    n = Mix(name); b = np.array(lin(38, 38, 43)); p = n.xyz(n.pic('remote_print', data=True))[0]; g = n.noise(7, None, 5, .62, 1.); s = n.step(g, .46, .64); worn = n.step(n.noise(16, None, 4, .6, 0, 4), .3, .45); X = n.xyz(n.P); c = n.new_mix(b, n.add(.85, n.mul(g, .3))); c = n.mix(c, lin(206, 204, 196), n.mul(p, n.add(.35, n.mul(worn, .55)))); e = n.mul(n.edge(.012, .03, .3), n.step(n.noise(11, None, 4, .6, 0, 6), .36, .6)); c = n.mix(c, b * 2.6 + .01, n.mul(e, .5)); line = n.step(n.math('ABSOLUTE', n.sub(X[2], .004)), .0075, .0040); c = n.new_mix(c, n.sub(1, n.mul(line, .6))); return n.done(c, n.add(.36, n.mul(s, .20)), 0, n.sub(n.mul(n.noise(260, None, 1), .4), n.mul(line, 2.)), .0016)
def remote_keys(name): n = Mix(name); p = n.xyz(n.pic('remote_print', data=True))[0]; g = n.noise(20, None, 3); c = n.mix(n.new_mix(lin(158, 156, 148), n.add(.85, n.mul(g, .3))), lin(36, 34, 36), p); return n.done(c, .55, 0, n.noise(120, None, 2), .001)
@thing
def Torch():
    """Its own frame: it shines to -z (CastProps). The glass of the game's own lens goes over the mirror."""
    z = R(-pi / 2, 0, 0); o = []; body = once('torch', plastic, (52, 54, 58), .40, .28, .6, 4, .5, 90, 2.2); gum = once('torchgum', plastic, (26, 26, 29), .72, .45, .4, 5)
    # along the lathe's own height: 0 is the tail
    T = C(0, 0, .475) @ R(-pi / 2, 0, 0); o.append(lathe('barrel', [(.0, 0), (.085, 0), (.118, .012), (.130, .04), (.130, .07), (.140, .09)], T, body, 14, 50, weight=.8)); prof = [(.140, .09)]
    for k in range(4): y = .14 + k * .105; prof += [(.140, y), (.153, y + .016), (.153, y + .046), (.140, y + .062)]
    prof += [(.140, .60)]; o.append(lathe('grip', prof, T, gum, 14, 45, weight=.9)); o.append(lathe('neck', [(.140, .60), (.146, .625), (.146, .80), (.156, .83), (.225, .92), (.230, .94), (.230, 1.12), (.248, 1.14), (.252, 1.16), (.252, 1.205), (.244, 1.218), (.214, 1.218), (.206, 1.205), (.206, 1.19)], T, body, 20, 45, weight=1.)); n = Mix('mirror'); X = n.xyz(n.P); r = n.math('SQRT', n.add(n.math('POWER', X[0], 2.), n.math('POWER', X[2], 2.))); c = n.mix(lin(250, 232, 190), lin(150, 154, 160), n.step(r, .02, .12)); M = n.done(c, .18, .8, n.math('SINE', n.mul(r, 190.)), .002); o.append(lathe('mirror', [(.206, 1.19), (.19, 1.165), (.13, 1.12), (.055, 1.085), (.040, 1.095), (0, 1.115)], T, M, 20, 80, weight=.7))
    for i in range(4): a = i * pi / 2 + pi / 4; o.append(rbox('rib%d' % i, (.05, .016, .13), C(0, 0, -.55) @ R(0, 0, a) @ C(0, .232, 0), body, .007, 1, off='y', weight=.8))
    o.append(slab('plate', rrect(.10, .24, .04, 3), C(0, .136, -.215), gum, .022, .008, 1, weight=1.)); o.append(rbox('switch', (.066, .034, .10), C(0, .166, -.235) @ R(.10, 0, 0), once('torchswitch', plastic, (196, 74, 40), .45, .5, .4), .012, 1, off='y', weight=1.1)); o.append(tube('loop', [(.0, -.06, .485), (.0, -.115, .56), (0, -.07, .635), (0, .035, .64), (0, .085, .57), (0, .06, .485)], .018, gum, 5, smooth=2, weight=.6)); return dict(objects=o, weight=1.5, alone=True, more=dict(frame='own', grip=[0, 0, .1], rest=[6.6, .30, 1.6, math.degrees(.9), -4.8]))

# ── the TV ───────────────────────────────────────────────────────────────────
GX, GY, GZ, GW, GH = 0, 4.2, -10.2, 7.2, 4.05
@thing
def Tv():
    o = []; bez = once('bezel', bezel_mat); back = once('tvback', plastic, (24, 24, 27), .62, .9, .3, 6, .1, 40, 1.6, 0., .25); F0 = -10.085            # the front of the bezel
    # four bars, mitred, with a lip that falls to the glass; each long one in pieces so that the picture of it can be sharp
    lx, ly = GW / 2, GH / 2; ox = lx + .20; ot = ly + .20; ob = ly + .245; prof = [(1.0, -.24), (1.0, -.030), (.975, -.008), (.93, .0), (.24, .0), (.10, -.006), (.03, -.022), (0., -.060), (0, -.10)]     # across: 0 at the glass, 1 at the outside; how far back
    def bar(nm, p0, p1, q0, q1, cut):
        p0, p1, q0, q1 = (np.array(p, float) for p in (p0, p1, q0, q1))
        for k in range(cut):
            a, b = k / cut, (k + 1) / cut; V = []
            for t, d in prof: V += [(*((p0 + (p1 - p0) * w) * (1 - t) + (q0 + (q1 - q0) * w) * t), d) for w in (a, b)]
            Q = np.array([(GX + v[0], GY + v[1], F0 + v[2]) for v in V]); F = [[2 * i, 2 * i + 1, 2 * i + 3, 2 * i + 2] for i in range(len(prof) - 1)]; nn = np.cross(Q[F[4][1]] - Q[F[4][0]], Q[F[4][2]] - Q[F[4][0]]); F = [f[::-1] for f in F] if nn[2] < 0 else F
            o.append(mesh('%s%d' % (nm, k), Q, F, bez, angle=80, weight=1.4)); dens(o[-1], lambda c, n: .22 if abs(n[2]) < .3 and max(abs(c[0]) - lx, abs(c[1] - GY) - ly) > .12 else 1.)
    bar('low', (-lx, -ly), (lx, -ly), (-ox, -ob), (ox, -ob), 4); bar('high', (-lx, ly), (lx, ly), (-ox, ot), (ox, ot), 4); bar('left', (-lx, -ly), (-lx, ly), (-ox, -ob), (-ox, ot), 2); bar('right', (lx, -ly), (lx, ly), (ox, -ob), (ox, ot), 2)
    # the body behind: only its sides and top are ever seen
    Lb = [(-ox + .05, -ob + .05), (ox - .05, -ob + .05), (ox - .05, ot - .05), (-ox + .05, ot - .05)]; V, F = [], []; sh = [(1., 1., -.20), (.995, .99, -.36), (.96, .95, -.42), (.70, .72, -.50), (.66, .67, -.62)]
    for a, b, d in sh: V += [(GX + x * a, GY + (y - .0) * b, F0 + d) for x, y in Lb]
    for k in range(len(sh) - 1): F += [[k * 4 + i, k * 4 + (i + 1) % 4, (k + 1) * 4 + (i + 1) % 4, (k + 1) * 4 + i] for i in range(4)]
    V = np.array(V); P = V[F[2]]; nn = np.cross(P[1] - P[0], P[2] - P[0]); F = [f[::-1] for f in F] if nn[1] < 0 else F; F.append([(len(sh) - 1) * 4 + i for i in (3, 2, 1, 0)]); o.append(mesh('shell', V, F, back, angle=30, weight=.32)); dens(o[-1], lambda c, n: .25 if n[2] < -.5 or n[1] < -.5 else 1.)
    o.append(leaf('behind_glass', 7.2, 4.05, C(0, 4.2, -10.265), once('dark', plastic, (10, 10, 11), .7), weight=.08))
    # feet: a neck and a flat arch
    ft = once('tvfoot', metal, (44, 45, 50), .42, 5, .5, .2)
    for s in (-1, 1): x = s * 2.3; o.append(rbox('foot%d' % s, (.44, .05, 1.12), C(x, 1.73, -10.13), ft, .02, 1, off='y', weight=.5)); o.append(tube('neck%d' % s, [(x, 1.74, -10.0), (x, 1.84, -10.12), (x, 2.02, -10.2)], [.13, .10, .11], ft, 8, ends=False, squash=(1, .7), weight=.5))
    # where the little red light sits, and a star somebody small has stuck in the corner
    o.append(leaf('ledwell', .17, .05, C(3.3, 2.03, F0 + .003), once('ledwell', plastic, (12, 12, 13), .3), weight=.8)); st = [((.074 if i % 2 == 0 else .034) * math.cos(i * pi / 5 + pi / 2), (.074 if i % 2 == 0 else .034) * math.sin(i * pi / 5 + pi / 2)) for i in range(10)]; o.append(slab('star', st, C(-3.70, 2.05, F0 + .0005) @ R(0, 0, .3) @ R(pi / 2, 0, 0), once('star', star_mat), .006, .002, 1, weight=1.0)); return dict(objects=o, weight=1.75)
def star_mat(name): n = Mix(name); return n.done(n.new_mix(lin(214, 204, 140), n.add(.8, n.mul(n.noise(14, None, 4), .4))), .6)
def bezel_mat(name):
    """Dark, half gloss; dust in the corners and along the foot, the marks of fingers where it is taken hold of, edges gone a little pale."""
    n = Mix(name); b = np.array(lin(35, 35, 40)); X = n.xyz(n.room((1, 1, 1))); br = n.noise(20, n.room((.10, 1, 1)), 3, .6, 0, 2); big = n.noise(1.3, None, 4, .6, .4, 1); c = n.new_mix(b, n.add(.82, n.add(n.mul(br, .14), n.mul(big, .24))))
    e = n.mul(n.edge(.022, .02, .25), n.add(.25, n.mul(n.step(n.noise(4, None, 5, .65, 0, 4), .40, .62), .75))); c = n.mix(c, b * 3.2 + .012, n.mul(e, .55)); low = n.step(X[1], 2.16, 1.98); up = n.step(X[1], 6.36, 6.44); dust = n.mul(n.math('MAXIMUM', low, n.mul(up, .7)), n.step(n.noise(3.5, None, 6, .68, .3, 5), .34, .72)); c = n.mix(c, lin(120, 112, 100), n.mul(dust, .30))
    f = n.step(n.noise(5.5, None, 5, .62, 1.6, 7), .50, .68); near = n.math('MAXIMUM', n.step(n.math('ABSOLUTE', X[0]), 3.1, 3.5), n.mul(low, .6)); ro = n.add(.30, n.add(n.mul(n.mul(f, near), .24), n.add(n.mul(dust, .30), n.mul(big, .10)))); spec = n.step(n.cells(16, None, seed=3), .10, .05); c = n.mix(c, lin(140, 132, 120), n.mul(n.mul(spec, n.step(n.noise(2, None, 3, .5, 0, 9), .45, .6)), .35)); return n.done(c, ro, 0, n.add(n.mul(n.noise(90, None, 2), .3), n.mul(br, .25)), .0022)

# ── what it stands on ────────────────────────────────────────────────────────
@thing
def TvBench():
    o = []; top = 1.705; FL = C(0, 0, -11); pale = once('bench', wood, WOOD_PALE, 'x', plank=0, gloss=.42, wear=.55, seed=3, dents=.8); paley = once('benchy', wood, WOOD_PALE, 'y', gloss=.45, wear=.6, seed=4); dark = once('benchback', wood, WOOD_DARK, 'x', gloss=.6, seed=6)
    o.append(slab('top', [(x, z) for x, z in rrect(8.0, 2.0, [.12, .12, .045, .045], 3)], FL @ C(0, top - .16, 1.05), pale, .16, .035, 2, weight=.8)); o.append(rbox('under', (7.8, .13, 1.88), FL @ C(0, .30, 1.0), pale, .025, 1, off='yz', weight=.6)); o.append(rbox('back', (3.5, 1.2, .05), FL @ C(0, .95, .10), dark, .01, 1, off='zxXyY', weight=.35))
    for i, x in enumerate((-3.83, -1.75, 1.75, 3.83)): o.append(rbox('up%d' % i, (.14, 1.21, 1.86), FL @ C(x, .95, 1.0), paley, .02, 1, off='zyY' + ('' if i in (1, 2) else ''), weight=.55))
    for s in (-1, 1):
        d = once('door%d' % s, wood, WOOD, 'y', gloss=.42, wear=.9, seed=11 + s, dents=.8); fr = once('doorframe', wood, WOOD, 'y', gloss=.42, wear=.9, seed=14); fx = once('doorframex', wood, WOOD, 'x', gloss=.42, wear=.9, seed=15); at = FL @ C(s * 2.79, .95, 1.93); w, h = 1.88, 1.14
        o.append(rbox('panel%d' % s, (w - .36, h - .36, .03), at @ C(0, 0, .010), d, .008, 1, off='zxXyY', weight=.75)); 
        for q in (-1, 1): o.append(rbox('st%d%d' % (s, q), (.20, h, .08), at @ C(q * (w / 2 - .10), 0, .02), fr, .020, 1, off='z', weight=.75)); o.append(rbox('ra%d%d' % (s, q), (w - .38, .20, .074), at @ C(0, q * (h / 2 - .10), .018), fx, .020, 1, off='zxX', weight=.75))
        o.append(lathe('knob%d' % s, [(.035, 0), (.030, .03), (.034, .05), (.064, .075), (.070, .10), (.058, .125), (.03, .136), (0, .138)], at @ C(-s * (w / 2 - .10), .06, .06) @ R(pi / 2, 0, 0), once('knob', metal, (196, 150, 66), .26), 12, 50, weight=.9)); o.append(rbox('ft%d' % s, (.32, .24, .5), FL @ C(s * 3.35, .118, 1.55), once('benchfoot', wood, WOOD_DARK, 'y', gloss=.5), .03, 1, off='yYz', weight=.5))
    # between the doors: the console, the box for the channels under it, cases, one pulled half out
    cn = once('console', plastic, (44, 44, 51), .34, .4, .5, 8, .25, 70, 2, 0, .16); cl = once('consoletop', plastic, (70, 72, 82), .30, .4, .5, 9, 0, 70, 2, 0, .20); FC = FL @ C(-.78, .375, 1.08)
    o.append(slab('con', rrect(1.46, 1.08, [.10, .10, .04, .04], 3), FC, cn, .20, .018, 1, bottom=False, weight=.8)); o.append(slab('con2', rrect(1.34, 1.0, [.12, .12, .04, .04], 3), FC @ C(0, .205, -.01), cl, .085, .035, 2, weight=.8)); o.append(leaf('slot', .72, .022, FC @ C(.22, .125, .543), once('dark', plastic, (10, 10, 11), .7), weight=.7)); o.append(leaf('ledhole', .24, .06, FC @ C(-.47, .115, .543), once('dark', plastic, (10, 10, 11), .7), weight=.7)); o.append(lathe('eject', [(.032, 0), (.030, .012), (0, .014)], FC @ C(.64, .125, .54) @ R(pi / 2, 0, 0), once('padgrey', plastic, (150, 152, 158), .4, .4), 10, 50, weight=.8))
    for i in range(5): o.append(leaf('vent%d' % i, .05, .34, FC @ C(.12 + i * .09, .2925, -.15) @ R(-pi / 2, 0, 0), once('dark', plastic, (10, 10, 11), .7), weight=.5))
    sp = once('spine', printed, 'spines', .34)
    def book(nm, i, w, h, d, at, wt=.95): o.append(rbox(nm, (w, h, d), at, sp if i < 7 else once('bookcloth', printed, 'spines', .8), .012, 1, off='yz', uv=lambda p, n: ((i + .5 + np.clip(p[0] / w, -.49, .49)) / 12, .5 + p[1] / h * .99) if n[2] > .6 or abs(n[2]) < .01 and abs(n[0]) < .5 else ((i + .06) / 12, .30), weight=wt)); dens(o[-1], (lambda c, n: 1. if n[2] > .5 else .3) if i < 7 else (lambda c, n: 1.7 if n[2] > .5 else (.6 if n[1] > .5 else .4)))
    x = .30
    for i in range(7): tilt = [0, 0, 0, 0, 0, -.13, -.17][i]; book('case%d' % i, i, .135, .80, .60, FL @ C(x + (0 if i < 5 else .07 + .015 * (i - 5)), .368 + .40 + (0 if i < 5 else -.004), 1.34 + (.20 if i == 3 else 0) - .02 * (i % 2)) @ R(0, 0, -tilt)); x += .146
    # a stack of books lying on top of the bench, by the photograph
    y = top
    for i, (w, t, a) in enumerate(((.92, .13, .10), (.80, .10, -.12), (.84, .15, .22))): at = FL @ C(-2.98, y + t / 2, 1.45) @ R(0, a, 0) @ R(0, 0, pi / 2); book('bk%d' % i, 7 + [0, 3, 1][i], t, w, .62, at, .9); y += t
    white = once('router', plastic, (212, 208, 198), .42, .3, .5, 10, 0, 70, 1, 0, .2)
    RT = FL @ C(-3.40, top, .62); o.append(slab('router', rrect(.80, .50, .07, 3), RT, white, .13, .03, 2, weight=.6))
    for s in (-1, 1): o.append(tube('ant%d' % s, [(s * .32, .08, -.16), (s * .34, .30, -.19), (s * .37, .66, -.24)], [.032, .026, .022], white, 6, RT, weight=.5))
    o.append(rbox('outlet', (.36, .54, .05), C(-5.4, 1.15, -10.93), once('router', plastic, (212, 208, 198)), .02, 1, off='z', weight=.6))
    bl = once('padcord', plastic, (30, 30, 34), .55)
    for i, (P, r) in enumerate((([(-.9, 1.98, -10.55), (-1.1, 1.80, -10.62), (-1.5, 1.72, -10.72), (-1.9, 1.715, -10.90)], .032), ([(-3.95, 1.36, -10.5), (-4.12, 1.05, -10.66), (-4.35, .45, -10.72), (-4.7, .085, -10.62), (-5.05, .10, -10.58), (-5.28, .5, -10.70), (-5.38, 1.0, -10.80), (-5.4, 1.06, -10.86)], .034), ([(-3.95, 1.0, -10.72), (-4.25, .72, -10.80), (-4.75, .62, -10.80), (-5.15, .92, -10.78), (-5.38, 1.26, -10.82), (-5.4, 1.28, -10.88)], .030), ([(-1.15, .05, -8.7), (-1.02, .075, -8.98), (-.98, .30, -9.14), (-.98, .44, -9.30), (-.96, .47, -9.42)], .032))): o.append(tube('wire%d' % i, P, r, bl, 5, smooth=2, ends=False, weight=.35))
    o.append(rbox('plug0', (.17, .16, .13), C(-5.4, 1.045, -10.85), bl, .02, 1, off='z', weight=.5)); o.append(rbox('plug1', (.17, .16, .13), C(-5.4, 1.275, -10.85), bl, .02, 1, off='z', weight=.5))
    ph = FL @ C(3.56, top, 1.42) @ R(0, -.30, 0) @ R(-.17, 0, 0); br = once('photoframe', metal, (196, 150, 66), .30, 3, .4, .5); w, h = .46, .57
    for nm, s, p in (('fl', (.055, h, .045), (-w / 2 + .027, h / 2, 0)), ('fr', (.055, h, .045), (w / 2 - .027, h / 2, 0)), ('ft_', (w - .1, .055, .045), (0, h - .027, 0)), ('fb', (w - .1, .055, .045), (0, .027, 0))): o.append(rbox(nm, s, ph @ C(*p), br, .014, 1, off='z' + ('xX' if nm in ('ft_', 'fb') else ''), weight=.8))
    o.append(rbox('photo', (w - .08, h - .08, .01), ph @ C(0, h / 2, .002), once('photo', printed, 'photo', .14, fold=.05), .002, 1, off='zxXyY', uv=lambda p, n: (p[0] / (w - .08) + .5, p[1] / (h - .08) + .5), weight=1.3)); return dict(objects=o, weight=.95)

@thing
def Cabinet():
    o = []; FL = C(5.02, 0, -11); top = 2.4; tw = once('cab_top', wood, WOOD, 'x', gloss=.40, wear=.8, seed=21, dents=.9, plank=.6, at=C(0, 0, -11)); bx = once('cab', wood, WOOD_DARK, 'y', gloss=.46, wear=.7, seed=22); fr = once('cab_drawer', wood, WOOD, 'x', gloss=.40, wear=.9, seed=23, dents=.8)
    o.append(slab('top', rrect(1.92, 1.80, [.07, .07, .045, .045], 3), FL @ C(0, top - .14, .96), tw, .14, .035, 2, weight=1.1)); o.append(rbox('body', (1.76, top - .36, 1.58), FL @ C(0, (top - .14 + .22) / 2, .89), bx, .025, 1, off='yYz', weight=.75)); o.append(rbox('trim', (1.82, .06, 1.63), FL @ C(0, top - .175, .90), bx, .02, 1, off='zY', weight=.6))
    for i in range(2):
        y = .72 + i * .90; at = FL @ C(0, y, 1.70); o.append(rbox('draw%d' % i, (1.52, .78, .075), at, fr, .024, 1, off='z', weight=1.)); o.append(rbox('sunk%d' % i, (1.30, .56, .012), at @ C(0, 0, .036), fr, .010, 1, off='z', weight=.9))
        b = once('cabbrass', metal, (192, 146, 62), .28, 7, .5, .6); o.append(tube('pull%d' % i, [(-.22, .06, .05), (-.215, .045, .105), (-.17, .02, .125), (0, .012, .130), (.17, .02, .125), (.215, .045, .105), (.22, .06, .05)], [.024, .026, .026, .030, .026, .026, .024], b, 7, at, ends=False, weight=1.))
        for s in (-1, 1): o.append(lathe('rose%d%d' % (i, s), [(.058, 0), (.056, .010), (.034, .018), (0, .02)], at @ C(s * .22, .06, .040) @ R(pi / 2, 0, 0), b, 12, 50, weight=1.))
    for s in (-1, 1): o.append(rbox('leg%d' % s, (.20, .24, .20), FL @ C(s * .75, .115, 1.56), bx, .03, 1, off='yYz', weight=.6))
    # the crocheted mat under him, and the socket his cord goes to
    n = Mix('doily'); t = n.xyz(n.pic('doily', data=True))[0]; c = n.mix(lin(112, 78, 48), n.new_mix(lin(236, 226, 202), n.add(.86, n.mul(n.noise(9, None, 4), .24))), n.step(t, .15, .55)); M = n.done(c, .95, 0, t, .02); seg = 48
    o.append(lathe('doily', [(.80, -.012), (.80, .012), (.785, .020), (.45, .022), (0, .022)], C(5.0, top + .004, -10.02), M, seg, 60, wob=lambda a, r, y: (r * (1 + (.030 * abs(math.sin(a * 12)) if r > .7 else 0)), y), weight=1.05)); q = o[-1]; me = q.data; uv = me.uv_layers.new(name='paint').data
    for f in me.polygons:
        for li in f.loop_indices: p = me.vertices[me.loops[li].vertex_index].co; uv[li].uv = ((p[0] - 5.0) / 1.68 + .5, (p[1] - 10.02) / 1.68 + .5)
    iv = once('socket', plastic, (226, 220, 204), .38, .3, .4); o.append(rbox('outlet', (.36, .54, .05), C(6.2, 1.15, -10.93), iv, .02, 1, off='z', weight=.7)); dk = once('dark', plastic, (10, 10, 11), .7)
    for y in (1.02,): o += [leaf('sl%d' % i, .022, .075, C(6.2 + s * .045, y, -10.902), dk, weight=.6) for i, s in enumerate((-1, 1))]
    return dict(objects=o, weight=.95)
