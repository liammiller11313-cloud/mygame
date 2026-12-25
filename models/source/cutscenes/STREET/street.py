"""What stands along the street: two houses, the lamp, the pole, the tree, the hydrant. Each in its own frame, on the ground at 0."""
import math
import numpy as np
from sheet import *
from geo import C, A, look, rgb

TRIM, ROOF, STONE, DOOR = rgb(206, 200, 184), rgb(58, 54, 58), rgb(120, 116, 110), rgb(84, 46, 38)

def bx(p, size, at, mat, tint, skip='', k=(0, 0, 0)):
    """A plain block of few faces; skip as in geo.box."""
    x, y, z = np.array(size, float) / 2; V = np.array([(a, b, c) for a in (-x, x) for b in (-y, y) for c in (-z, z)]); F = {'-x': [0, 1, 3, 2], '+x': [4, 6, 7, 5], '-y': [0, 4, 5, 1], '+y': [2, 3, 7, 6], '-z': [0, 2, 6, 4], '+z': [1, 5, 7, 3]}; off = skip.split(); p.add(V, [f for n, f in F.items() if n not in off], mat, tint, V, k, at if isinstance(at, np.ndarray) else C(*at), jitter=.06)

def window(p, y, z, h, w, shut=None, drape=None, bars=(1, 1)):
    """Casing, sill, bars before the pane. The pane is the game's: its middle at x = -.22."""
    o = .0
    for s in (-1, 1): bx(p, (.16, h + .5, .28), (.08, y, z + s * (w / 2 + .12)), 'boards', TRIM, '-x')
    bx(p, (.20, .36, w + .84), (.10, y + h / 2 + .16, z), 'boards', TRIM, '-x'); bx(p, (.34, .16, w + .8), (.17, y - h / 2 - .08, z), 'boards', TRIM, '-x')
    bx(p, (.14, .13, w), (-.06, y + .02, z), 'boards', TRIM, '-x -z +z')                    # where the two halves meet
    for i in range(bars[0]): bx(p, (.10, h, .10), (-.08, y, z - w / 2 + w * (i + 1) / (bars[0] + 1)), 'boards', TRIM, '-x -y +y')
    for s in (-1, 1): bx(p, (.12, h, .13), (-.07, y, z + s * (w / 2 - .065)), 'boards', TRIM, '-x -y +y')
    for s in (-1, 1): bx(p, (.12, .13, w), (-.07, y + s * (h / 2 - .065), z), 'boards', TRIM, '-x -z +z')
    if shut is not None:
        for s in (-1, 1):
            c = z + s * (w / 2 + .26 + .56); bx(p, (.10, h + .3, 1.0), (.05, y, c), 'boards', shut, '-x')
            for q in (-1, 1): bx(p, (.05, h * .5 - .28, .66), (.115, y + q * (h * .25 + .0), c), 'boards', tuple(np.array(shut) * .62), '-x')
    if drape is not None:
        for s in (-1, 1):
            wide = w * .30; n = 6; zs = np.linspace(0, wide, n + 1); V = []
            for yy, pull in ((h / 2 - .1, 1.), (-h * .10, .62), (-h / 2 + .1, .78)): V += [(-.165 + .035 * (i % 2), y + yy, z + s * (w / 2 - .06 - u * pull)) for i, u in enumerate(zs)]
            F = [[j * (n + 1) + i, j * (n + 1) + i + 1, (j + 1) * (n + 1) + i + 1, (j + 1) * (n + 1) + i][::-s] for j in range(2) for i in range(n)]; p.add(V, F, 'drape', drape, None)
        # and across the top
        n = 8; V = [(-.15 + .03 * (i % 2), y + h / 2 - .08 - d * (.36 + .10 * math.sin(i * 1.4)), z - w / 2 + .08 + (w - .16) * i / n) for d in (0, 1) for i in range(n + 1)]; p.add(V, [[i, n + 1 + i, n + 2 + i, i + 1][::-1] for i in range(n)], 'drape', drape)

def house(p, wide, high, paint, wins, door, door_col, two=False):
    """Its front looks along +X and stands at x = 0; 12 deep; the gable is to the street."""
    h2, rise = wide / 2, wide * .3; f = lambda D: np.c_[np.zeros(len(D)), D[:, 1], D[:, 0]]; dz, dw, dh, sill = door, 2.6, 5.4, .45
    P = [(-h2, .7), (h2, .7), (h2, high), (0, high + rise), (-h2, high)]; holes = [([(z - w / 2, y - h / 2), (z + w / 2, y - h / 2), (z + w / 2, y + h / 2), (z - w / 2, y + h / 2)], 'none') for y, z, h, w in wins]
    p.dens = 1.; p.panel(f, P, 'none', 'siding', paint, holes=holes, ref=(-5, 5, 0), k=(1, 0, 0), normals='mesh')
    for y, z, h, w in wins:                                                 # the wall is so thick
        c = np.array([(0, y - h / 2, z - w / 2), (0, y - h / 2, z + w / 2), (0, y + h / 2, z + w / 2), (0, y + h / 2, z - w / 2), (0, y - h / 2, z - w / 2)]); p.dens = .5; p.stitch(c, c - (.26, 0, 0), 'boards', TRIM, flip=False)
    p.dens = .6
    for s in (-1, 1): V = [(-12, .7, s * h2), (0, .7, s * h2), (0, high, s * h2), (-12, high, s * h2)]; p.add(V, [[0, 1, 2, 3][::s]], 'siding', paint)
    bx(p, (12.1, .8, wide + .1), (-6, .35, 0), 'stone', STONE, '-x -y +y')
    for s in (-1, 1): bx(p, (.30, high - .7, .42), (-.05, high / 2 + .35, s * (h2 - .12)), 'boards', TRIM, '-y +y'); 
    # the roof: two slopes, thick at the edge, over the front by half a stud
    a = math.atan2(rise, h2); L = math.hypot(rise, h2) + .95
    for s in (-1, 1):
        d = np.array([0, -math.sin(a), s * math.cos(a)]); n = np.array([0, math.cos(a), s * math.sin(a)]); R0 = np.array([0, high + rise + .10, 0.]); q = lambda x, l, t: R0 + d * l + n * t + (x, 0, 0); x0, x1 = -12.2, .75
        V = [q(x0, 0, .28), q(x1, 0, .28), q(x1, L, .28), q(x0, L, .28)]; p.dens = .62; p.add(V, [[0, 1, 2, 3][::-s]], 'shingle', ROOF, [(x0, L, 0), (x1, L, 0), (x1, 0, 0), (x0, 0, 0)])
        p.dens = .8; V = [q(x1, -.02, .30), q(x1, L, .30), q(x1, L, -.22), q(x1, .0, -.22), q(x1 - .5, L, -.22), q(x1 - .5, 0, -.22)]; p.add(V, [[0, 3, 2, 1][::-s], [3, 5, 4, 2][::-s]], 'boards', TRIM)
        V = [q(x0, L, .28), q(x1, L, .28), q(x1, L, -.14), q(x0, L, -.14)]; p.add(V, [[0, 1, 2, 3][::s]], 'boards', TRIM)
        V = [q(x0, L, -.14), q(x1 - .5, L, -.14), q(x1 - .5, L - 1.0, -.14), q(x0, L - 1.0, -.14)]; p.add(V, [[0, 1, 2, 3][::s]], 'boards', TRIM)
        g = q(0, L + .14, .02); p.dens = .5; p.tube([(x0, g[1], g[2]), (x1 - .1, g[1], g[2])], .17, 'boards', TRIM, seg=5); p.tube([(-.5, g[1] - .1, g[2]), (-.35, g[1] - .5, g[2] - s * .3), (-.28, high - .9, s * (h2 + .12)), (-.28, .5, s * (h2 + .12))], .11, 'boards', TRIM, seg=5)
    p.dens = .8; bx(p, (.26, .42, wide + .2), (.10, high - .02, 0), 'boards', TRIM, '-x')
    # up in the gable: a slatted vent
    y = high + rise * .52; bx(p, (.14, 1.25, 1.0), (.07, y, 0), 'boards', TRIM, '-x')
    for i in range(4): bx(p, (.08, .15, .74), C(.15, y - .40 + i * .26, 0) @ A(0, 0, .5), 'boards', tuple(np.array(TRIM) * .55), '-x -z +z')
    # chimney
    zc = wide * .24; top = high + rise + 2.0; low = high + rise * (1 - zc / h2); bx(p, (1.6, top - low + 1.2, 1.6), (-6, (top + low - 1.2) / 2, zc), 'brick', rgb(112, 64, 50), '-y'); bx(p, (1.95, .3, 1.95), (-6, top + .1, zc), 'stone', STONE); p.lathe([(.32, 0), (.30, .7), (.24, .7), (0, .3)], C(-6, top + .25, zc), 'brick', rgb(120, 70, 52), seg=8)
    # the door: a leaf with panels, a step, a small roof on two posts, a lamp that is off
    p.dens = 1.; bx(p, (.12, dh, dw), (.03, sill + dh / 2, dz), 'boards', door_col, '-x')
    for i, (y, h) in enumerate(((1.35, 1.5), (3.05, 1.5))):
        for s in (-1, 1): bx(p, (.05, h, .82), (.105, sill + y, dz + s * .56), 'boards', tuple(np.array(door_col) * .7), '-x')
    bx(p, (.05, .8, 1.9), (.10, sill + 4.55, dz), 'dark', (.012, .016, .022), '-x'); p.lathe([(.05, 0), (.11, .08), (.09, .17), (0, .19)], C(.09, sill + 2.35, dz + 1.05) @ A(0, 0, -math.pi / 2), 'iron', rgb(170, 140, 80), seg=8)
    for s in (-1, 1): bx(p, (.20, dh + .3, .30), (.10, sill + dh / 2 + .1, dz + s * (dw / 2 + .13)), 'boards', TRIM, '-x')
    bx(p, (.24, .36, dw + .9), (.12, sill + dh + .16, dz), 'boards', TRIM, '-x')
    bx(p, (2.4, .42, 5.0), (1.2, .21, dz), 'stone', STONE, '-x -y'); bx(p, (.9, .22, 3.4), (2.8, .11, dz), 'stone', STONE, '-x -y')
    y = sill + dh + 1.0
    for s in (-1, 1): bx(p, (.26, y - .5, .26), (1.95, (y + .3) / 2, dz + s * 2.15), 'boards', TRIM, '-y +y')
    e = 2.75; r = 1.15; V = lambda dy, dx: [(0, y + dy, dz - e), (2.4 + dx, y + dy, dz - e), (2.4 + dx, y + r + dy, dz), (0, y + r + dy, dz), (2.4 + dx, y + dy, dz + e), (0, y + dy, dz + e)]
    v = V(.12, 0); p.dens = .7; p.add(v, [[0, 3, 2, 1], [3, 5, 4, 2]], 'shingle', ROOF, [(0, 0, 0), (2.4, 0, 0), (2.4, 3, 0), (0, 3, 0), (2.4, 0, 0), (0, 0, 0)]); w_ = V(-.16, 0); p.add([v[1], v[2], v[4], w_[1], w_[2], w_[4]], [[0, 1, 4, 3], [1, 2, 5, 4]], 'boards', TRIM)
    p.add([(2.3, y - .1, dz - e + .1), (2.3, y - .1, dz + e - .1), (2.3, y + r - .1, dz)], [[0, 2, 1]], 'siding', paint); bx(p, (.22, .3, 4.6), (1.95, y - .28, dz), 'boards', TRIM, '-x')
    p.add([(0, y - .16, dz - e), (2.4, y - .16, dz - e), (2.4, y - .16, dz + e), (0, y - .16, dz + e)], [[0, 1, 2, 3]], 'dark', (.02, .02, .02))
    bx(p, (.26, .5, .26), (.16, sill + 4.4, dz + 1.95), 'iron', rgb(30, 30, 34), '-x')
    # a wreath: it is December
    q = [(.20, sill + 3.75 + .44 * math.cos(t), dz + .44 * math.sin(t)) for t in np.linspace(0, math.tau, 11)]; p.dens = .8; p.tube(q, .13, 'leaves', rgb(48, 78, 44), seg=5, ends=False); bx(p, (.10, .22, .34), (.33, sill + 3.32, dz), 'drape', rgb(150, 34, 28), '-x')

def bush(p, x, y, z, r, tint, seed):
    rng = np.random.default_rng(seed); n = 9; V, F = [], []
    for i, (a, b) in enumerate(((1.0, 0), (1.08, .55), (.86, 1.12), (.46, 1.5))):
        for j in range(n): t = math.tau * (j + .5 * (i % 2)) / n; q = r * a * (1 + rng.uniform(-.13, .13)); V.append((x + q * .8 * math.cos(t), y + r * b * (1 + rng.uniform(-.07, .07)), z + q * 1.15 * math.sin(t)))
    V.append((x, y + r * 1.66, z)); m = len(V) - 1
    for i in range(3):
        for j in range(n): a, b = i * n + j, i * n + (j + 1) % n; F.append([a, a + n, b + n, b])
    F += [[3 * n + j, m, 3 * n + (j + 1) % n] for j in range(n)]; p.add(V, F, 'leaves', tint)

A_WIN = [(4.8, -5.4, 3.2, 4.2), (4.8, 6.2, 3.2, 3.0)]; B_WIN = [(4.6, -5.2, 3.2, 3.4), (4.6, 5.3, 3.2, 3.4), (10.0, -4.6, 2.6, 2.6), (10.0, 4.6, 2.6, 2.6)]
PANE = -.22
def home_a():
    p = Sheet('HomeA'); house(p, 18.5, 9.7, rgb(132, 118, 96), A_WIN, 1.1, rgb(92, 48, 40)); p.dens = .85
    window(p, *A_WIN[0], shut=rgb(62, 70, 62), drape=rgb(176, 138, 96), bars=(3, 0)); window(p, *A_WIN[1], shut=rgb(62, 70, 62), drape=None)
    for x, z, r, s in ((1.3, -7.9, 1.15, 1), (1.2, -5.6, .95, 2), (1.25, -3.4, 1.05, 3), (1.3, 6.4, 1.1, 4), (1.2, 8.2, .85, 5)): p.dens = .55; bush(p, x, -.05, z, r, rgb(52, 70, 44), s)
    return p
def home_b():
    p = Sheet('HomeB'); house(p, 17.5, 13.2, rgb(108, 112, 122), B_WIN, 1.0, rgb(58, 74, 84)); p.dens = .85
    window(p, *B_WIN[0], drape=rgb(150, 92, 74)); window(p, *B_WIN[1], drape=None, bars=(1, 0)); window(p, *B_WIN[2], shut=rgb(50, 54, 66), drape=rgb(190, 176, 150)); window(p, *B_WIN[3], shut=rgb(50, 54, 66))
    bx(p, (.20, .34, 17.5), (.08, 7.55, 0), 'boards', TRIM, '-x')
    for x, z, r, s in ((1.3, -7.2, 1.2, 6), (1.2, -4.6, 1.0, 7), (1.3, 6.0, 1.15, 8)): p.dens = .55; bush(p, x, -.05, z, r, rgb(50, 66, 46), s)
    return p

HEAD = np.array([-2.3, 13.9, -4.0]); YAW = .6
def lamp():
    """The arm reaches from the post to over the sidewalk; the glass under its head is the game's."""
    S_ = rgb(64, 70, 70); p = Sheet('Lamp')
    p.lathe([(.55, 0), (.55, .10), (.47, .14), (.43, .22), (.41, .82), (.36, .92), (.235, 1.02)], C(), 'galvan', S_, seg=10); p.lathe([(.225, 1.0), (.215, 4.5), (.195, 8.5), (.175, 12.55), (.20, 12.6), (.20, 12.8), (0, 12.92)], C(), 'galvan', S_, seg=10)
    for i in range(4): t = math.tau * (i + .5) / 4; p.lathe([(.075, 0), (.075, .09), (0, .13)], C(.48 * math.cos(t), .10, .48 * math.sin(t)), 'iron', rgb(96, 92, 88), seg=6)
    p.box((.05, .5, .3), C(.42, .52, 0), 'galvan', tuple(np.array(S_) * .8), bev=.015, skip='-x')
    d = np.array([math.sin(YAW), 0, math.cos(YAW)]); end = HEAD + d * .72 + (0, .06, 0); s = np.linspace(0, 1, 8); a, b, c, e = np.array([0, 12.55, 0]), np.array([-.05, 14.6, -.1]), HEAD + d * 2.1 + (0, .42, 0), end
    Q = [((1 - t) ** 3)[None][0] * a + 3 * (1 - t) ** 2 * t * b + 3 * (1 - t) * t * t * c + t ** 3 * e for t in s]; p.tube(Q, np.linspace(.135, .10, 8), 'galvan', S_, seg=8)
    p.tube([(-.05, 11.0, -.1), (-.45, 12.3, -.8), Q[4] - (0, .08, 0)], .055, 'galvan', S_, seg=5)
    for y in (11.0, 12.1): p.lathe([(.20, -.09), (.245, -.08), (.245, .08), (.19, .09)], C(0, y, 0), 'iron', rgb(80, 80, 78), seg=10)
    # the head: rounded above, flat and open below
    M = C(*HEAD) @ A(0, YAW, 0); rows = [(.98, .16, .10, .05), (.82, .24, .17, -.02), (.50, .42, .27, -.13), (.0, .54, .30, -.17), (-.55, .55, .26, -.17), (-.80, .47, .16, -.17), (-.90, .36, .04, -.16)]; V, F = [], []; m = 9
    for z, w, t, bo in rows:
        for j in range(m): f = math.pi * j / (m - 1); V.append((w * math.cos(f), bo + (t - bo) * math.sin(f) ** .75, z))
    for i in range(len(rows) - 1):
        for j in range(m - 1): F.append([i * m + j, i * m + j + 1, (i + 1) * m + j + 1, (i + 1) * m + j][::-1])
    F.append(list(range((len(rows) - 1) * m, len(rows) * m))[::-1]); F.append(list(range(m))); p.add(V, F, 'galvan', S_, None, at=M)
    g = [(.40, .65), (.40, -.65), (-.40, -.65), (-.40, .65), (.40, .65)]; o = [(.54, .74), (.54, -.80), (-.54, -.80), (-.54, .74), (.54, .74)]; p.stitch([(M @ (x, -.17, z, 1))[:3] for x, z in o], [(M @ (x, -.17, z, 1))[:3] for x, z in g], 'galvan', S_, flip=True); p.stitch([(M @ (x, -.17, z, 1))[:3] for x, z in g], [(M @ (x, -.10, z, 1))[:3] for x, z in g], 'galvan', S_, flip=True); p.add([(.40, -.11, .65), (.40, -.11, -.65), (-.40, -.11, -.65), (-.40, -.11, .65)], [[3, 2, 1, 0]], 'porcelain', rgb(200, 196, 186), None, at=M)
    p.add([(-.54, -.17, .74), (.54, -.17, .74), (.3, .02, .95), (-.3, .02, .95)], [[0, 1, 2, 3]], 'galvan', S_, None, at=M)
    p.lathe([(.12, 0), (.13, .12), (.09, .2), (0, .22)], M @ C(0, .24, .25), 'iron', rgb(50, 52, 60), seg=8); return p

def pole():
    WOOD = rgb(78, 63, 51); I = rgb(64, 68, 70); p = Sheet('Pole'); up_ = lambda r0, r1, y0, y1, n: [(r0 + (r1 - r0) * i / n, y0 + (y1 - y0) * i / n) for i in range(n + 1)]
    p.lathe([(.40, 0)] + up_(.335, .245, .5, 18.9, 5) + [(.12, 19.06), (0, 19.08)], C(), 'pole', WOOD, seg=11, k=(1, 0, 0), wob=lambda a, y: .035 * math.sin(a * 2 + y * .3))
    p.box((4.4, .32, .26), C(0, 17.6, .33), 'pole', WOOD, bev=.03, grain='x'); 
    for s in (-1, 1): bx(p, (1.62, .13, .05), C(s * .72, 17.03, .30) @ A(0, 0, s * .62), 'iron', I); 
    p.tube([(0, 17.6, .2), (0, 17.6, .52)], .06, 'iron', I, seg=6)
    for x in (-1.9, -.95, .95, 1.9): p.lathe([(.035, 0), (.035, .12), (.14, .17), (.085, .23), (.115, .30), (.06, .37), (0, .44)], C(x, 17.76, .33), 'porcelain', rgb(98, 62, 44) if abs(x) > 1 else rgb(120, 130, 128), seg=7)
    # the transformer: a can on the street's side
    T_ = rgb(108, 114, 112); c = C(.98, 13.6, .12)
    p.lathe([(0, 0), (.50, .02), (.58, .10), (.60, .14), (.60, 1.95), (.655, 1.98), (.655, 2.10), (.60, 2.13), (.35, 2.24), (0, 2.28)], c, 'galvan', T_, seg=14)
    for y in (.55, 1.55): p.lathe([(.60, -.05), (.635, 0), (.60, .05)], c @ C(0, y, 0), 'iron', I, seg=14); p.box((.42, .16, .30), C(.32, 13.6 + y, .1), 'iron', I, bev=.02, skip='-x +x')
    for i in range(5): t = -1.2 + i * .6; bx(p, (.13, 1.0, .05), c @ A(0, -t, 0) @ C(.66, 1.05, 0), 'galvan', T_, skip='-x')
    for z in (-.26, .26): p.lathe([(.05, 0), (.13, .06), (.07, .14), (.12, .20), (.065, .28), (.03, .42), (0, .44)], c @ C(-.05, 2.14, z) @ A(z * .8, 0, 0), 'porcelain', rgb(104, 58, 40), seg=7)
    for z, x in ((-.26, .95), (.26, 1.9)): e = np.array([.93, 16.1, .12 + z * 1.35]); f = np.array([x, 17.98, .33]); p.tube([e, e + (.12, .55, .05), (e + f) / 2 + (.12, .22, 0), f], .032, 'cable', rgb(24, 24, 26), seg=3, ends=False)
    for i, z in enumerate((-.35, 0, .35)): p.tube([(1.45, 14.75, .12 + z), (1.75, 14.55, .1 + z), (1.5, 13.3, .1 + z * .6), (.55, 13.0, .1 + z * .5), (.30, 12.55, .05)], .036, 'cable', rgb(24, 24, 26), seg=3, ends=False)
    p.tube([(.0, 13.2, .30), (.02, 9, .335), (.0, 4, .35), (0, .4, .37)], .026, 'iron', rgb(96, 84, 66), seg=4); p.box((.10, 2.6, .12), C(0, 1.5, .37), 'galvan', T_, bev=.02, skip='-z')
    # the lower arm of the telephone's wires, a box, steps, small plates without a word
    p.box((.30, .9, .62), C(-.36, 10.4, .0), 'galvan', T_, bev=.04, skip='+x'); p.tube([(-.36, 10.8, 0), (-.34, 11.6, .1), (-.26, 12.3, .1)], .035, 'cable', rgb(24, 24, 26), seg=4)
    for i in range(8): s = 1 if i % 2 else -1; bx(p, (.46, .06, .06), (s * .42, 5.2 + i * .85, -.10), 'iron', I, '-x' if s > 0 else '+x')
    for y, h in ((3.7, .3), (4.1, .18)): bx(p, (.03, h, .34), (.325, y, 0), 'iron', rgb(168, 168, 162), '-x')
    return p

def tree():
    """Bare and wet, in December: a short trunk that parts into four, and each of them again."""
    p = Sheet('Tree'); rng = np.random.default_rng(41); BARK = rgb(66, 55, 48); up_ = np.array([0, 1., 0])
    def limb(P0, d, length, r0, r1, n, seg, lift, wig, dens, k):
        P = [np.array(P0, float)]; d = np.array(d, float); d /= np.linalg.norm(d); step = length / n
        for i in range(n): P.append(P[-1] + d * step); d = d + rng.normal(0, wig, 3) + up_ * lift; d /= np.linalg.norm(d)
        P = np.array(P); r = r0 + (r1 - r0) * np.linspace(0, 1, n + 1) ** .85; p.dens = dens; p.tube(P, r, 'bark', BARK, seg=seg, k=(k, 0, 0), ends=False); return P, r
    T = np.array([(0, -.45, 0), (0, .1, 0), (.03, .8, .02), (.12, 2.6, .10), (.20, 4.6, .14), (.24, 6.3, .10), (.25, 7.3, .1)]); r = np.array([.92, .72, .57, .50, .47, .50, .30]); p.dens = 1.; p.tube(T, r, 'bark', BARK, seg=9, k=(1, 0, 0), ends=False)
    for i in range(5): a = i * 1.26 + .4; p.tube([(math.cos(a) * .35, .75, math.sin(a) * .35), (math.cos(a) * .66, .18, math.sin(a) * .66), (math.cos(a + .1) * 1.15, -.2, math.sin(a + .1) * 1.15)], (.24, .22, .07), 'bark', BARK, seg=5, k=(1, 0, 0), ends=False)
    top = np.array([.24, 6.0, .1]); rows = ((.3, .95, 9.2, .30), (1.95, .85, 8.6, .27), (3.4, 1.05, 9.6, .31), (4.95, .72, 8.2, .25), (.9, 3.4, 10.6, .33))
    for li, (a, rise, L, r0) in enumerate(rows):
        d = np.array([math.cos(a), rise * 1.15, math.sin(a)]); P, rr = limb(top - (0, .5 * (li % 2), 0), d, L, r0, .022, 6, 6, .13, .10, .85, .7)
        for j in range(5):
            q = 1.5 + j * .95; m = min(int(q), 5); X0 = P[m] + (P[m + 1] - P[m]) * (q - m); t = P[m + 1] - P[m]; t = t / np.linalg.norm(t); ang = j * 2.4 + li; s1 = np.cross(t, up_ + (.01, 0, .02)); s1 /= np.linalg.norm(s1); s2 = np.cross(t, s1); sd = s1 * math.cos(ang) + s2 * math.sin(ang) * .7
            d = t * .75 + sd * .85 + up_ * .28; l2 = (3.9 - .45 * j) * rng.uniform(.85, 1.15); P2, r2 = limb(X0, d, l2, max(float(np.interp(q, range(7), rr)) * .62, .05), .022, 4, 4, .07, .15, .55, .2)
            for u in range(4 if j < 2 else 3):
                w = .9 + u * .8; m2 = min(int(w), 3); X2 = P2[m2] + (P2[m2 + 1] - P2[m2]) * (w - m2); t2 = P2[m2 + 1] - P2[m2]; t2 = t2 / np.linalg.norm(t2); sd = np.cross(t2, rng.normal(0, 1, 3)); sd /= np.linalg.norm(sd); limb(X2, t2 * .8 + sd * .75 + up_ * .25, l2 * rng.uniform(.32, .52), .034, .007, 2, 3, .1, .18, .42, 0)
    return p

def hydrant():
    RED, PALE = rgb(156, 46, 34), rgb(176, 168, 150); p = Sheet('Hydrant'); p.lathe([(.46, -.05), (.46, .10), (.34, .13), (.31, .20), (.29, 1.28), (.38, 1.33), (.38, 1.43)], C(), 'coat', RED, seg=15); p.lathe([(.39, 1.43), (.39, 1.51), (.34, 1.55), (.30, 1.74), (.20, 1.90), (.10, 1.97), (.10, 2.04)], C(), 'coat', PALE, seg=15); p.lathe([(.085, 2.0), (.085, 2.16), (0, 2.17)], C(), 'coat', PALE, seg=5)
    for i in range(6): t = math.tau * i / 6; p.lathe([(.05, 0), (.05, .05), (0, .058)], C(.41 * math.cos(t), .10, .41 * math.sin(t)), 'iron', rgb(80, 70, 62), seg=5)
    for a, r, l in ((0, .20, .17), (math.pi / 2, .15, .15), (-math.pi / 2, .15, .15)):
        m = C(0, 1.02, 0) @ A(0, a, 0) @ C(.24, 0, 0) @ A(0, 0, -math.pi / 2); p.lathe([(r * .85, 0), (r * .85, .08), (r * 1.12, .09), (r * 1.12, l + .07), (0, l + .11)], m, 'coat', PALE, seg=9); p.lathe([(.055, 0), (.055, .09), (0, .1)], m @ C(0, l + .10, 0), 'coat', PALE, seg=5)
    return p
