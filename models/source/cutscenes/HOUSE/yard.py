"""What stands in front of the house: the bushes and their bed, the mailbox, the bicycle, the path, the trash cans. All in the room's frame."""
import math
import numpy as np
from geo import Piece, C, A, rgb, look, at_point
G = -.5; WALL = math.pi / 2; INK, WOOD, STONE = rgb(26, 26, 30), rgb(98, 72, 50), rgb(120, 116, 110)
rnd = np.random.default_rng(12)
def unit(v): return v / np.linalg.norm(v)

# ── bushes ──────────────────────────────────────────────────────────────────
def ico(n=2):
    f = (1 + 5 ** .5) / 2; V = [unit(np.array(v, float)) for v in ((-1, f, 0), (1, f, 0), (-1, -f, 0), (1, -f, 0), (0, -1, f), (0, 1, f), (0, -1, -f), (0, 1, -f), (f, 0, -1), (f, 0, 1), (-f, 0, -1), (-f, 0, 1))]
    F = [(0, 11, 5), (0, 5, 1), (0, 1, 7), (0, 7, 10), (0, 10, 11), (1, 5, 9), (5, 11, 4), (11, 10, 2), (10, 7, 6), (7, 1, 8), (3, 9, 4), (3, 4, 2), (3, 2, 6), (3, 6, 8), (3, 8, 9), (4, 9, 5), (2, 4, 11), (6, 2, 10), (8, 6, 7), (9, 8, 1)]
    for _ in range(n):
        N, mid = [], {}
        def m(a, b):
            k = (min(a, b), max(a, b))
            if k not in mid: V.append(unit(V[a] + V[b])); mid[k] = len(V) - 1
            return mid[k]
        for a, b, c in F: d, e, g = m(a, b), m(b, c), m(c, a); N += [(a, d, g), (b, e, d), (c, g, e), (d, e, g)]
        F = N
    return np.array(V), F
LUMPS = [[(unit(np.random.default_rng(s * 40 + i).normal(0, 1, 3) * (1, .8, 1) + (0, .35, 0)), np.random.default_rng(s * 40 + i + 9).uniform(.35, .6)) for i in range(9)] for s in range(3)]
def radius(d, s):
    """How far the bush reaches that way: some round heads of twigs, and dips between them."""
    r = .74
    for c, w in LUMPS[s]: r = max(r, .74 + .26 * max(0, 1 - (np.linalg.norm(d - c) / (w * 1.7)) ** 2))
    return r * (1 if d[1] > -.1 else 1 - .28 * (-d[1] - .1))
SHAPE = lambda size: np.array([size / 2, size * .56, size * .56])
ROWS = [(-8.35, 2.5, 0, 0), (-6.75, 1.8, 1, 1), (-5.05, 1.15, 2, 2), (2.35, 1.9, 1, 1), (4.45, 2.8, 2, 0), (6.05, 1.35, 0, 1), (15.35, 2.7, 0, 2)]      # z, size, shape, sort
SORT = [rgb(56, 82, 46), rgb(74, 94, 50), rgb(38, 66, 46)]
VIEW = unit(np.array([-1, .02, -.34]))          # where the camera is, from here
def place(row): z, size, s, k = row; return np.array([-15.62, G + size * .44, z]), SHAPE(size), s, k
def core(row, i, V, F, twin=None):
    at, sh, s, k = place(row); turn = i * 1.0 if False else 0.
    P = np.array([v * radius(v, s) for v in V]); keep = [f for f in F if P[list(f)].mean(0)[1] > -.86 and not (unit(P[list(f)].mean(0)) @ (1, 0, .3) > .62)]
    used = sorted({v for f in keep for v in f}); idx = {v: j for j, v in enumerate(used)}
    p = Piece('Core%d' % i); p.add(P[used] * sh * (.90 + .07 * np.random.default_rng(i).random(len(used))[:, None]) + at, [[idx[v] for v in f] for f in keep], 'soil', (.1, .1, .1), jitter=0); return p
def leaf_at(base, d, up, l, w, bend=.25):
    """A leaf from its stalk along d, its upper side toward `up`: two triangles with a fold along the middle."""
    x = unit(np.cross(d, up)); n = unit(np.cross(x, d)); return [base, base + d * l * .45 + x * w / 2 + n * w * .13, base + d * l - n * l * bend * .4, base + d * l * .45 - x * w / 2 + n * w * .13], n
def sprig(o, out, rng, n=6, l=.27, w=.14):
    """A twig's end: leaves in pairs round it and one ahead."""
    d = unit(out + rng.normal(0, .28, 3) + (0, .30, 0)); a = rng.uniform(0, 6); q = unit(np.cross(d, (.3, .1, .9))); r = np.cross(d, q); R = []
    for i in range(n):
        t = i / (n - 1); a += 2.4; side = q * math.cos(a) + r * math.sin(a); dd = unit(d * (.35 + 1.1 * t) + side * (1.05 - .75 * t)); L, nn = leaf_at(o + d * (.24 * t), dd, unit(d * .15 + VIEW * 1.0 + (0, .55, 0) + rng.normal(0, .22, 3)), l * (1.05 - .35 * t) * rng.uniform(.85, 1.15), w)
        P = np.array(L); m = np.cross(P[1] - P[0], P[2] - P[0]) + np.cross(P[2] - P[0], P[3] - P[0]); R.append((P, m @ VIEW > 0))
    return R
def leaves(row, i, part, count, rng, name):
    global VIEW
    at, sh, s, k = place(row); p = Piece(name); made = 0; VIEW = unit(np.array([-44, 4.7, -12.3]) - at)      # turned to where the film's camera goes by
    while made < count:
        d = unit(rng.normal(0, 1, 3) * (1, 1, 1)); e = d @ VIEW
        if d[1] < -.5 or e < -.12 or (rng.random() > .95 - .45 * max(e, 0) ** 2): continue
        o = d * radius(d, s) * sh * .92 + at
        if o[1] < G + .15 or o[0] > -14.45: continue
        for P, ok in sprig(o, unit(d / sh), rng, l=.20 + .028 * row[1], w=.115 + .013 * row[1]):
            if not ok: P = P[[0, 3, 2, 1]]
            f = float(rng.uniform(.72, 1.25)); c = np.array(SORT[k]) * f * (1, 1, rng.uniform(.8, 1.1)); c = c * (1.25, 1.05, .75) if rng.random() < .10 else c
            K = [(0, 0, 0), (.45, 1, 0), (1, 0, 0), (.45, -1, 0)] if ok else [(0, 0, 0), (.45, -1, 0), (1, 0, 0), (.45, 1, 0)]; b = .27; p.add(P, [[0, 1, 2], [0, 2, 3]], 'leaf', tuple(c), None, K, u=[[(0, 0), (.45 * b, -.07), (b, 0)], [(0, 0), (b, 0), (.45 * b, .07)]], jitter=0)
        made += 1
    return p
def thick(row, i, n=5200):
    """The same bush with every leaf it has: only for the picture on the simple one."""
    at, sh, s, k = place(row); rng = np.random.default_rng(900 + i); V, F, T, K = [], [], [], []; j = 0
    while j < n:
        d = unit(rng.normal(0, 1, 3)); deep = rng.uniform(.88, .97); o = d * radius(d, s) * sh * deep + at; out = unit(d / sh); t = unit(out * .55 + rng.normal(0, .55, 3) + (0, .15, 0)); P, _ = leaf_at(o, t, out, rng.uniform(.20, .32), rng.uniform(.10, .15)); c = np.array(SORT[k]) * rng.uniform(.6, 1.2) * (.55 + 5 * (deep - .88))
        if rng.random() < .07: c = c * (1.4, 1.05, .7)
        a = len(V); V += P; F += [[a, a + 1, a + 2], [a, a + 2, a + 3]]; T += [tuple(c)] * 4; K += [(0, 0, 0), (.45, 1, 0), (1, 0, 0), (.45, -1, 0)]; j += 1
    p = Piece('Thick%d' % i); p.add(np.array(V), F, 'leaf', T, None, K, u=[[(0, 0)] * 3] * len(F), jitter=0); q = core(row, 100 + i, *ico(3)); q.V = [(v - at) * .93 + at for v in q.V]; q.M = ['dark'] * len(q.M); q.T = [np.tile((.012, .018, .008), (len(t), 1)) for t in q.T]
    return p, q
def bed():
    """Earth heaped against the wall, stones along its edge, leaves of last autumn and three red berries' worth of holly."""
    p = Piece('Bed'); p.dens = .55
    for z0, z1 in ((-9.7, 7.0), (13.9, 16.9)):
        n = max(4, int((z1 - z0) / .8)); V = []; prof = [(-17.02, -.02), (-16.8, .30), (-16.2, .43), (-15.3, .50), (-14.2, .52)]
        for j in range(n + 1):
            z = z0 + (z1 - z0) * j / n; e = min(1, 6 * min(j, n - j) / n + .12) if j in (0, n) else 1
            for i, (x, h) in enumerate(prof): V.append((x + .06 * math.sin(z * 2.1 + i), G - .03 + (h + (.05 * math.sin(z * 3.7 + x * 5) if 0 < i < 4 else 0)) * (.1 if j in (0, n) else 1), z))
        c = len(prof); vv = [0, .39, 1.0, 1.9, 3.0]; p.add(V, [[j * c + i, j * c + i + c, j * c + i + c + 1, j * c + i + 1] for j in range(n) for i in range(c - 1)], 'soil', (.1, .1, .1), u=[[(V[q][2], vv[q % c]) for q in (j * c + i, j * c + i + c, j * c + i + c + 1, j * c + i + 1)] for j in range(n) for i in range(c - 1)], jitter=0)
        z = z0 - .1; p.dens = .8
        while z < z1 + .1:
            l = float(rnd.uniform(.42, .8)); h = float(rnd.uniform(.26, .42)); w = float(rnd.uniform(.26, .38)); m = C(-17.05 + float(rnd.normal(0, .035)), G - .06, z + l / 2) @ A(0, float(rnd.normal(0, .12)), float(rnd.normal(0, .08))); a, b = l / 2 - .02, w / 2; k = .74
            V = [(-b, 0, -a), (b, 0, -a), (b, 0, a), (-b, 0, a), (-b * 1.0, h * .62, -a), (b, h * .7, -a), (b, h * .7, a), (-b, h * .66, a), (-b * k * .8, h, -a * k), (b * k, h * .96, -a * k), (b * k, h, a * k * .9), (-b * k * .9, h * .95, a * k)]
            p.sub('stone', 9).add(V, [[0, 3, 7, 4], [3, 2, 6, 7], [1, 0, 4, 5], [4, 7, 11, 8], [7, 6, 10, 11], [5, 4, 8, 9], [6, 5, 9, 10], [8, 11, 10, 9]], 'stone', rgb(128, 122, 114), at=m, jitter=.16); z += l + .01
        p.dens = .55
    p.dens = 1.3                                  # leaves that fell and stuck
    for i in range(46):
        x, z = (float(rnd.uniform(-18.6, -16.0)), float(rnd.uniform(-9.5, 9))) if i < 34 else (float(rnd.uniform(-24, -17)), float(rnd.uniform(-9, 12))); y = G + (.33 if x > -16.75 else .015); a = float(rnd.uniform(0, 6.3)); s = float(rnd.uniform(.085, .14)); m = C(x, y, z) @ A(float(rnd.normal(0, .18)), a, float(rnd.normal(0, .18))); V = [(-s, 0, 0), (0, .02, -s * .62), (s, .015, 0), (0, .03, s * .62)]
        p.add(V, [[0, 2, 3], [0, 1, 2]] if False else [[0, 3, 2], [0, 2, 1]], 'leaf', [rgb(124, 82, 42), rgb(98, 60, 36), rgb(138, 106, 54)][i % 3], None, [(0, 0, 0), (.5, -1, 0), (1, 0, 0), (.5, 1, 0)], m, u=[[(0, 0), (s, s * .6), (2 * s, 0)], [(0, 0), (2 * s, 0), (s, -s * .6)]])
    return p
def berries():
    p = Piece('Berries'); p.dens = 1.4; rng = np.random.default_rng(5); row = ROWS[2]
    for row, n in ((ROWS[2], 9), (ROWS[6], 14)):
        at, sh, s, k = place(row)
        for i in range(n):
            d = unit(VIEW + rng.normal(0, .5, 3)); o = d * radius(d, s) * sh * 1.02 + at
            for j in range(2): q = o + rng.normal(0, .05, 3); p.sub('b', 5).lathe([(0, -.045), (.045, 0), (0, .045)], C(*q), 'berry', rgb(170, 30, 26), 4)
    return p

# ── the mailbox ─────────────────────────────────────────────────────────────
def mailbox():
    p = Piece('Mailbox'); BLUE = rgb(56, 78, 96); m = C(-29, G, -12.6) @ A(.012, 0, -.02); q = m @ A(0, -WALL, 0)       # q: a = the room's z, y up, out toward the road
    p.dens = .75; p.box((.27, 3.0, .27), m @ C(0, 1.48, 0), 'timber', rgb(116, 90, 64), .03, 'y', '-y +y', (.5, .6, 0)); p.box((1.36, .09, .56), m @ C(0, 3.045, 0), 'timber', rgb(116, 90, 64), .015, 'x', '', (.5, .5, 0))
    for s in (-1, 1): p.box((.72, .13, .12), m @ C(s * .34, 2.74, 0) @ A(0, 0, s * .80), 'timber', rgb(100, 78, 56), .015, 'x', '', (.4, .6, 0))
    p.dens = 1.1; arch = lambda w, r, lo: [(-w, lo), (w, lo)] + [(r * math.cos(a), 3.6 + r * math.sin(a)) for a in np.linspace(0, math.pi, 15)]
    p.slab(arch(.35, .35, 3.09), -.75, .70, q, 'mail', BLUE, .0, front=False, k=(.05, 0, 0)); p.dens = .5; p.slab(arch(.366, .366, 3.078), .62, .735, q, 'mail', BLUE, .012, k=(.45, 0, 0)) ; p.slab(arch(.366, .366, 3.078), -.74, -.66, q, 'mail', BLUE, .012, k=(.4, 0, 0)); p.dens = 1.1
    # inside its mouth: dark, and two letters; the door has not quite closed over them
    p.dens = .3; p.slab(arch(.335, .335, 3.105), .70, .738, q, 'dark', (.01, .01, .012), .0); p.dens = 1.5
    d = q @ C(0, 3.10, .75) @ A(.13, 0, 0) @ C(0, -3.10, 0); p.slab(arch(.352, .352, 3.11), -.03, .02, d, 'mail', BLUE, .015, back=True, k=(.3, 0, 0)); p.slab([(a * .80, 3.44 + (b - 3.44) * .78) for a, b in arch(.352, .352, 3.12)], .02, .036, d, 'mail', BLUE, .014, k=(.1, 0, 0))
    p.box((.09, .20, .03), d @ C(0, 3.86, .035), 'chrome', rgb(150, 150, 150), .008, 'y', '-z', (.4, 0, 0)); p.tube([(0, 3.80, .04), (0, 3.80, .11), (0, 3.86, .14), (0, 3.92, .13)], .022, 'chrome', rgb(150, 150, 150), 6, d, True, (.4, 0, 0)); p.tube([(-.30, 3.115, .02), (.30, 3.115, .02)], .025, 'chrome', rgb(120, 120, 120), 6, q @ C(0, 0, .745), True, (.6, 0, 0))
    for x, t, c in ((.05, .05, rgb(226, 220, 204)), (-.09, -.07, rgb(196, 176, 138))): p.box((.42, .30, .012), q @ C(x, 3.80 + x * .3, .725) @ A(.16, 0, t), 'paper', c, .002, 'x', '-y -z', jitter=.02)
    # the flag is up
    f = m @ C(.3, 0, -.4); p.box((.09, .74, .035), f @ C(0, 3.86, 0), 'red', rgb(190, 50, 40), .01, 'y', '', (.35, 0, 0)); p.slab([(-.045, 4.0), (.26, 4.0), (.31, 4.05), (.31, 4.17), (.26, 4.22), (-.045, 4.22)], -.018, .018, f, 'red', rgb(190, 50, 40), .008, back=True, k=(.35, 0, 0)); p.lathe([(.055, -.05), (.055, .05), (.03, .07), (0, .075)], f @ C(0, 3.57, 0) @ A(-WALL, 0, 0), 'chrome', rgb(140, 140, 140), 8, (.5, 0, 0))
    # grass that the mower does not reach
    p.dens = .7; tuft(p, (-29, -12.6), 15, .22); return p
def tuft(p, at, n, r, tall=.42):
    for i in range(n):
        a = math.tau * i / n + float(rnd.normal(0, .2)); x, z = at[0] + math.cos(a) * r * float(rnd.uniform(.7, 1.3)), at[1] + math.sin(a) * r * float(rnd.uniform(.7, 1.3)); h = tall * float(rnd.uniform(.55, 1.1)); w = .035; lean = float(rnd.normal(0, .10)), float(rnd.normal(0, .10))
        for t in (0,): s = np.array([.34, 0, -1]) * w; b = np.array([x, G - .02, z]); e = b + (lean[0] + math.cos(a) * .10, h, lean[1] + math.sin(a) * .10); P = [b - s, b + s, e]; n_ = np.cross(P[1] - P[0], P[2] - P[0]); P = P if n_ @ VIEW > 0 else [P[1], P[0], P[2]]; p.add(P, [[0, 1, 2]], 'leaf', rgb(86, 104, 58) if i % 3 else rgb(126, 118, 72), None, [(.1, .5, 0), (.1, -.5, 0), (1, 0, 0)], jitter=.15)

# ── the bicycle, leaning at the wall. Its front is +X of its own frame, which is -Z of the room ─────
def bicycle():
    p = Piece('Bicycle'); RED = rgb(176, 60, 46); B = C(-15.02, G, 8.6) @ A(0, WALL, 0) @ A(.135, 0, 0); steer = .20; k = (.25, 0, 0); H = lambda x, y, z=0: np.array([x, y, z], float)
    hub, front, bb, seat, head, headl = H(-1.25, .84), H(1.25, .84), H(-.17, .82), H(-.56, 1.92), H(.80, 2.06), H(.88, 1.74)
    F = B @ C(1.25, .84, 0) @ A(0, steer, 0); wheels = ((B @ C(-1.25, .84, 0), 0), (F, 1)); R = .80
    for w, s in wheels:
        whole = p; p = p.sub('wheel', 1); n = 26; ring = lambda r: [(r * math.cos(a), r * math.sin(a), 0) for a in np.linspace(0, math.tau, n + 1)]; p.dens = .9; p.tube(ring(R - .02), .062, 'tread', INK, 6, w, False, up=(0, 0, 1)); p.dens = .8; p.tube(ring(R - .095), .030, 'chrome', rgb(168, 168, 166), 4, w, False, k, up=(0, 0, 1))
        p.dens = .5
        for i in range(12):
            a = math.tau * i / 12 + .13; z = .055 * (-1) ** i; o = a + .5 * (-1) ** (i // 2); a0, a1 = np.array([.06 * math.cos(o), .06 * math.sin(o), z]), np.array([(R - .1) * math.cos(a), (R - .1) * math.sin(a), 0]); p.tube([a0, a1], .0085, 'chrome', rgb(190, 190, 188), 3, w, False)
        p.dens = .8; p.lathe([(.03, -.13), (.075, -.075), (.045, -.06), (.045, .06), (.075, .075), (.03, .13), (0, .13)], w @ A(WALL, 0, 0), 'chrome', rgb(150, 150, 150), 7, (.4, 0, 0)); p = whole
        # mudguards, held by thin stays
        a0, a1 = (1.05, 3.55) if not s else (.35, 2.5); aa = np.linspace(a0, a1, 10); V = []
        for a in aa:
            for z, r in ((-.085, R + .055), (-.05, R + .085), (.05, R + .085), (.085, R + .055)): V.append((r * math.cos(a), r * math.sin(a), z))
        g = [(i // 4 * .22, i % 4 * .05, 0) for i in range(len(V))]; f = [[i * 4 + j, i * 4 + j + 1, i * 4 + j + 5, i * 4 + j + 4] for i in range(9) for j in range(3)]; u = [[(g[v][0], g[v][1]) for v in q] for q in f]; p.dens = 1.; p.add(V, [q[::-1] for q in f], 'bike', RED, g, k, w, u=[q[::-1] for q in u]); p.dens = .35; p.add([(x * .989, y * .989, z * .93) for x, y, z in V], f, 'dark', (.02, .02, .02), g, k, w, u=u)
        for z in (-.085, .085): p.tube([(0, 0, z * 1.4), ((R + .05) * math.cos(a1 - .25), (R + .05) * math.sin(a1 - .25), z)], .011, 'chrome', rgb(180, 180, 178), 3, w, False)
    T = lambda a, b, r, r2=None, seg=8, mat='bike', c=RED: p.tube([a, b], [r, r2 or r], mat, c, seg, B, False, k); p.dens = 1.1
    st = bb + (seat - bb) * 1.0; T(bb, st, .052); T(st + (0, -.12, 0), head, .056); T(bb, headl, .062); T(headl + (headl - head) * .12, head + (head - headl) * .16, .07); T(bb + (-.05, .1, 0), hub * 0 + H(-.44, 1.57), .001 + .012, seg=4)
    for z in (-.09, .09): p.tube([hub + (0, 0, z), hub + (.35, -.01, z), bb + (-.06, 0, z * .55)], [.028, .034, .036], 'bike', RED, 6, B, True, k); p.tube([hub + (0, 0, z), seat + (.02, -.05, z * .5)], [.024, .028], 'bike', RED, 6, B, True, k)
    J = F @ C(-1.25, -.84, 0)                                                    # what turns with the front wheel
    crown = H(.945, 1.62); sh = lambda pts, r, mat='bike', c=RED, seg=6: p.tube(pts, r, mat, c, seg, B, True, k)
    ft = at_point(np.linalg.inv(B) @ F, (0, 0, .10)), at_point(np.linalg.inv(B) @ F, (0, 0, -.10))
    for e, z in ((ft[0], .085), (ft[1], -.085)): sh([crown + (-.02, .05, z * .7), crown + (.05, -.18, z), (crown + e) / 2 + (-.02, -.08, 0), e + (-.05, .10, 0), e], [.036, .036, .033, .028, .026])
    sh([crown + (-.05, .06, -.06), crown + (-.05, .06, .06)], .045)
    stem = head + (head - headl) * .9; p.tube([head, stem], .034, 'chrome', rgb(180, 180, 178), 7, B, False, k); p.tube([stem, stem + (.13, .03, 0)], .032, 'chrome', rgb(180, 180, 178), 7, B, True, k)
    cs, sn = math.cos(steer), math.sin(steer); tn = lambda x, y, z: stem + (.13, .03, 0) + np.array([x * cs + z * sn, y, -x * sn + z * cs])
    p.tube([tn(-.52, -.02, -.56), tn(-.30, .04, -.55), tn(-.08, .10, -.42), tn(.0, .05, -.18), tn(0, 0, 0), tn(0, .05, .18), tn(-.08, .10, .42), tn(-.30, .04, .55), tn(-.52, -.02, .56)], .028, 'chrome', rgb(186, 186, 184), 7, B, True, k)
    for z in (-1, 1): p.tube([tn(-.24, .045, .55 * z), tn(-.56, -.03, .565 * z)], .045, 'rubber', rgb(44, 34, 30), 7, B, True); p.tube([tn(-.12, .06, .47 * z), tn(-.24, -.02, .55 * z), tn(-.42, -.07, .57 * z)], .013, 'chrome', rgb(180, 180, 178), 4, B, False)
    p.lathe([(.05, 0), (.075, .02), (.07, .06), (.03, .085), (0, .09)], B @ C(*tn(-.10, .125, -.40)), 'chrome', rgb(190, 190, 188), 9, k)
    p.tube([tn(-.05, .02, .1), tn(.12, -.16, .05), head + (.10, -.15, .03), headl + (.0, .0, .07)], .012, 'rubber', INK, 4, B, False)
    # lamp on the fork, reflector behind
    p.lathe([(0, -.10), (.05, -.08), (.085, .0), (.09, .06), (.075, .065), (0, .05)], B @ C(.99, 1.80, 0) @ A(0, steer, 0) @ A(0, 0, -WALL), 'chrome', rgb(180, 180, 176), 10, k)
    # saddle: wide, sprung, its leather cracked
    s0 = st + (st - bb) / np.linalg.norm(st - bb) * .24; T(st, s0, .032, None, 7, 'chrome', rgb(180, 180, 178)); L = [(-.36, .17, .02), (-.30, .20, .055), (-.12, .19, .055), (.06, .10, .035), (.24, .055, .03), (.34, .035, .01)]; V = []; seg = 8
    for x, w, h in L:
        for j in range(seg): a = math.pi * j / (seg - 1); V.append((x, h + .055 * math.sin(a) - .05, -w * math.cos(a) * (1 if 0 < j < seg - 1 else .97)) if 0 < j < seg - 1 else (x, h - .10, -w * math.cos(a) * .95))
    c = seg; f = [[i * c + j, i * c + j + 1, (i + 1) * c + j + 1, (i + 1) * c + j] for i in range(len(L) - 1) for j in range(seg - 1)]; ends = [list(range(c))[::-1], list(range((len(L) - 1) * c, len(L) * c))]; p.dens = 1.; low = [[i * c + c - 1, i * c, (i + 1) * c, (i + 1) * c + c - 1] for i in range(len(L) - 1)]; p.add(V, f + ends + low, 'plastic', rgb(74, 48, 34), at=B @ C(*(s0 + (0, .11, 0))) @ A(0, 0, .04), u=[[(V[v][0], (v % c) * .06) for v in q] for q in f] + [[(V[v][2], 5 + V[v][1]) for v in q] for q in ends] + [[(V[v][0], 9 + V[v][2]) for v in q] for q in low])
    # chain wheel, cranks, chain, pedals
    q = B @ C(*bb); p.lathe([(.05, -.10), (.05, .10)], q @ A(WALL, 0, 0), 'chrome', rgb(140, 140, 140), 7, k); cz = -.105       # the side toward the street
    p.lathe([(.0, -.012), (.19, -.012), (.205, 0), (.19, .012), (0, .012)], q @ C(0, 0, cz) @ A(WALL, 0, 0), 'chrome', rgb(150, 146, 140), 14, (.5, 0, 0)); an = .9
    for s in (-1, 1): e = np.array([math.cos(an) * .33 * s, -math.sin(an) * .33 * s, 0]); z = cz - .04 if s < 0 else .12; p.tube([(0, 0, z), e + (0, 0, z)], [.03, .022], 'chrome', rgb(176, 176, 174), 5, q, True, k); p.box((.20, .05, .18), q @ C(*(e + (0, 0, z + (-.11 if s < 0 else .11)))), 'rubber', INK, .012, 'x', '')
    hb = np.linalg.inv(q) @ B @ np.array([*hub, 1]); ch = [(0.0, .20, cz), (hb[0], hb[1] + .085, cz), (hb[0] - .085, hb[1], cz), (hb[0], hb[1] - .085, cz), (0, -.20, cz)]; p.tube(ch, .017, 'black', rgb(70, 60, 52), 4, q, False, (.8, 0, 0)); p.lathe([(0, -.01), (.085, -.01), (.085, .01), (0, .01)], q @ C(hb[0], hb[1], cz) @ A(WALL, 0, 0), 'chrome', rgb(120, 116, 110), 9, (.6, 0, 0))
    p.box((.16, .11, .02), B @ C(-1.25 - (R + .10) * .95, .84 + .30, 0) @ A(0, WALL, 0), 'berry', rgb(150, 24, 18), .01, 'x', '')
    # the stand hangs beside the wheel, folded; a carrier over it
    for z in (-.1, .1): p.tube([hub + (.0, .05, z), H(-1.28, 1.72, z)], .012, 'black', INK, 4, B, False, k)
    for z in (-.13, 0., .13): p.tube([H(-1.68, 1.735, z), H(-.62, 1.735, z)], .016, 'black', INK, 4, B, True, k)
    for x in (-1.66, -1.2, -.72): p.tube([H(x, 1.735, -.14), H(x, 1.735, .14)], .014, 'black', INK, 4, B, True, k)
    return p

# ── the path ────────────────────────────────────────────────────────────────
def path():
    """Eight slabs of slate, no two alike, sunk into the grass a little askew."""
    p = Piece('Path')
    for i in range(8):
        p.dens = 1.; w, d = 1.75 - .16, 2.5 - (i % 2) * .24; m = C(-16.6 - i * 1.75, G + .035, -15.1 + (i % 3 - 1) * .12) @ A(float(rnd.normal(0, .012)), float(rnd.normal(0, .035)), float(rnd.normal(0, .014))); n = 14; L = []
        c = float(rnd.uniform(.05, .16)); W, D = w / 2, d / 2
        for sx, sy in ((1, 1), (-1, 1), (-1, -1), (1, -1)):                 # four sides broken off by hand: a corner cut, two dents to a side
            jx, jy, k = float(rnd.normal(0, .05)), float(rnd.normal(0, .07)), float(rnd.uniform(.05, .22)); q = [(sx * W + jx, sy * (D - k) + jy), (sx * (W - k * .8) + jx, sy * D + jy)]; L += q if sx * sy > 0 else q[::-1]
            t = float(rnd.uniform(.3, .7)); L.append((sx * W * (1 - 2 * t), sy * D * float(rnd.uniform(.95, 1.03))) if sx * sy > 0 else (sx * W * float(rnd.uniform(.94, 1.03)), sy * D * (1 - 2 * t)))
        n = len(L)
        V = [(0, .055, 0)] + [(x * .7, .055 + float(rnd.normal(0, .007)), z * .7) for x, z in L] + [(x * .955, .045, z * .97) for x, z in L] + [(x, .01, z) for x, z in L] + [(x * 1.01, -.06, z * 1.01) for x, z in L]
        F = [[0, 1 + (j + 1) % n, 1 + j] for j in range(n)] + [[1 + r * n + j, 1 + r * n + (j + 1) % n, 1 + (r + 1) * n + (j + 1) % n, 1 + (r + 1) * n + j] for r in range(3) for j in range(n)]; K = [(1, 0, 0)] * (n + 1) + [(.12, 0, 0)] * n + [(.0, 0, 0)] * (2 * n)
        o = lambda v: (V[v][0] * (1 + .06 * (v > 2 * n) + .10 * (v > 3 * n)), V[v][2] * (1 + .04 * (v > 2 * n) + .07 * (v > 3 * n))); p.sub('slab', 5).add(V, F, 'flag', rgb(120, 116, 110) if i % 3 else rgb(112, 114, 118), None, K, m, u=[[o(v) for v in f] for f in F], jitter=.10)
        p.dens = .7; tuft(p, (m[0, 3] - .86, m[2, 3] + float(rnd.uniform(-1, 1))), 5, .16, .24)
    return p

# ── the trash cans ──────────────────────────────────────────────────────────
def can(p, m, dent=0.):
    p = p.sub('can', 1)
    r = lambda h: .60 + .06 * h; w = lambda a, y: -dent * math.exp(-((math.cos(a - 2.6) - 1) * 6) ** 2) * math.exp(-((y - 1.2) / .5) ** 2) + .006 * math.sin(a * 3 + y)
    Z = rgb(150, 154, 154); p.dens = 1.; p.lathe([(.56, .0), (.60, .03), (.605, .10), (.585, .13)], m, 'zinc', Z, 20, (.6, 0, 0), wob=w); p.lathe([(r(.13) - .02, .13), (r(.6), .60), (r(1.2), 1.20), (r(1.78), 1.78)], m, 'zinc', Z, 20, (.1, 1, 0), wob=w)
    p.lathe([(r(1.78), 1.78), (r(1.8) + .03, 1.81), (r(1.8) + .03, 1.85), (r(1.8), 1.88), (r(1.9), 1.94), (r(1.9) + .035, 1.965), (r(1.9) + .03, 2.0), (r(1.9), 1.995), (r(1.7) - .03, 1.6)], m, 'zinc', Z, 20, (.35, 0, 0), wob=w)
    for a in (.2, .2 + math.pi): e = m @ A(0, a, 0) @ C(r(1.5) + .0, 1.50, 0); p.box((.03, .16, .40), e, 'zinc', Z, .008, 'z', '-x', (.5, 0, 0)); p.tube([(.01, .03, -.15), (.10, .0, -.14), (.13, -.05, 0), (.10, .0, .14), (.01, .03, .15)], .022, 'chrome', rgb(130, 128, 124), 5, e, False, (.6, 0, 0))
def lid(p, m):
    p = p.sub('lid', 1)
    Z = rgb(150, 154, 154); p.dens = 1.; p.lathe([(.785, -.09), (.80, -.03), (.79, .0), (.72, .035), (.68, .03), (.52, .10), (.46, .10), (.26, .165), (0, .19)], m, 'zinc', Z, 20, (.25, 0, 0), wob=lambda a, y: .008 * math.sin(a * 2)); p.dens = .3; p.lathe([(0, .10), (.7, -.02), (.745, -.085)], m, 'zinc', rgb(80, 82, 82), 12, (.6, 0, 0)); p.dens = 1.
    p.tube([(-.16, .15, 0), (-.15, .27, 0), (-.06, .31, 0), (.06, .31, 0), (.15, .27, 0), (.16, .15, 0)], .024, 'chrome', rgb(130, 128, 124), 6, m, False, (.6, 0, 0))
def bins():
    """One stands. The other has fallen against it, its lid off and something hanging out of it."""
    p = Piece('Bin'); a = C(-15.35, G, 12.0); can(p, a @ A(0, .5, 0)); lid(p, a @ C(.03, 2.05, -.02) @ A(.05, .7, -.055))
    t = math.radians(37); foot = C(-15.45, G + .01, 13.93); b = foot @ A(0, .10, 0) @ A(-t, 0, 0) @ C(0, 0, .60); can(p, b @ A(0, 1.3, 0), .05); p.dens = .35; p.lathe([(0, .02), (.56, .0)][::-1], b, 'zinc', rgb(110, 110, 108), 14, (.8, 0, 0)); p.lathe([(.70, 1.99), (.66, 1.5), (0, 1.5)], b, 'dark', (.01, .01, .01), 14)
    # a bag that swells out of its mouth, tied, and the box of last week's pizza
    p.dens = .8; n = 13; bag = lambda a, y: .10 * math.sin(a * 5 + y * 4) + .06 * math.sin(a * 9 + 1); p.lathe([(.62, 1.78), (.66, 1.98), (.60, 2.16), (.42, 2.32), (.18, 2.42), (.05, 2.48), (.10, 2.60), (.13, 2.66), (0, 2.60)], b, 'bag', rgb(30, 31, 36), n, wob=bag)
    p.box((1.30, .13, 1.30), C(-16.42, G + .115, 13.35) @ A(.03, .5, .05), 'card', rgb(176, 136, 92), .012, 'x', '-y', (.3, 0, 0)); p.box((1.31, .02, 1.31), C(-16.43, G + .205, 13.34) @ A(.06, .53, .085), 'card', rgb(188, 148, 102), .004, 'x', '', (.3, 0, 0))
    lid(p, C(-18.05, G + .11, 14.35) @ A(-.035, .3, .05)) ; return p
