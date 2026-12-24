"""What stands farther off: the shelf, the five pictures, the lamp by the armchair, the coat hooks, the stand by the door, the kitchen."""
import math
import numpy as np
from geo import Piece, C, A, rgb, look, at_point
from pieces1 import bezel, rosette, TRIM, DARK, BRASS, WALL, arc, slot_screw, LEFT, clock, calendar, window, sash, plant
WOOD, WOODD, PALE, INK, CREAM = rgb(112, 70, 40), rgb(78, 47, 28), rgb(156, 108, 66), rgb(30, 30, 34), rgb(230, 216, 186)
RED, MUST = rgb(150, 44, 36), rgb(206, 150, 54)

# ── the shelf ───────────────────────────────────────────────────────────────
def book(p, at, thick, tall, deep, color, seed, back=True):
    """Stands on `at` (its foot, in the middle of its thickness), the back toward +Z. A round back, boards a little larger than the leaves."""
    h, d = thick / 2, deep / 2; b = min(.045, thick * .3); n = 4
    outer = [(-h, -d)] + [(-h, d - b)] + [(h * math.cos(a) * -1, d - b + b * math.sin(a)) for a in np.linspace(0, math.pi, n + 1)[1:-1]] + [(h, d - b), (h, -d)]
    V, F, U, K, G = [], [], [], [], []; s = np.r_[0, np.cumsum([math.dist(a, b_) for a, b_ in zip(outer, outer[1:])])]
    for y in (0, tall):
        for i, (x, z) in enumerate(outer): V.append((x, y, z)); K.append((y / tall, seed, 1. if 0 < i < len(outer) - 1 else 0.)); G.append((y, s[i], 0))
    m = len(outer)
    d0, off, tint = p.dens, p.rng.uniform(-40, 40, 3), np.array(color) * p.rng.uniform(.95, 1.05)
    for lo, hi, w in ((0, 1, .36), (1, m - 2, 1.3), (m - 2, m - 1, .36)):      # its sides are mostly hidden: the picture is for the back
        F = [[i, i + 1, m + i + 1, m + i] for i in range(lo, hi)]; U = [[(s[i], 0), (s[i + 1], 0), (s[i + 1], tall), (s[i], tall)] for i in range(lo, hi)]; p.dens = d0 * w
        use = sorted({v for f in F for v in f}); new = {v: q for q, v in enumerate(use)}; p.add([V[v] for v in use], [[new[v] for v in f] for f in F], 'book', tint, [np.array(G[v]) for v in use], [K[v] for v in use], at, u=U, jitter=0)
    p.dens = d0
    # its top: the boards' edge and the leaves lower between them
    e = .016; inn = [(-h + e, -d)] + [(-h + e, d - b)] + [((h - e) * -math.cos(a), d - b + (b - e) * math.sin(a)) for a in np.linspace(0, math.pi, n + 1)[1:-1]] + [(h - e, d - b), (h - e, -d)]
    V = [(x, tall, z) for x, z in outer] + [(x, tall, z) for x, z in inn]; F = [[i, i + 1, m + i + 1, m + i] for i in range(m - 1)]; p.dens *= .5; p.add(V, F, 'book', color, None, (0, 0, 0), at)
    V = [(x, tall - .02, z) for x, z in inn]; p.add(V, [list(range(m))], 'pages', CREAM, [(z, x, 0) for x, _, z in V], (0, 0, 0), at); p.dens /= .5

def shelf():
    p = Piece('Shelf'); at = C(-8.6, 0, -11); W, T, D = 3.1, 5.8, 1.3; r = np.random.default_rng(21); p.dens = .52
    # sides cut in a curve at the foot, boards with a rounded lip, planks behind, a small cornice
    for s in (-1, 1):
        L = [(0.02, 0), (.30, 0), (.38, .10), (.62, .13), (.92, .10), (1.0, 0), (D, 0), (D, T - .05), (.02, T - .05)]; p.slab(L if s > 0 else L, -.07, .07, at @ C(s * W / 2, 0, 0) @ A(0, -WALL, 0) if s < 0 else at @ C(s * W / 2, 0, 0) @ A(0, -WALL, 0), 'wood', WOOD, .018, True, 'y', (.6, 0, 0))
    n = 5
    for i in range(n): p.box((W / n - .008, T - .3, .05), at @ C(-W / 2 + (i + .5) * W / n, T / 2 + .1, .05), 'wood', WOODD, .012, 'y', '-z -y +y')
    for i in range(4): p.box((W - .13, .12, D - .09), at @ C(0, .2 + i * 1.38, D / 2 - .01), 'wood', WOOD, .02, 'x', '-z -x +x', (.5, 0, 0))
    p.box((W - .12, .15, .05), at @ C(0, .08, D - .16), 'wood', WOOD, .01, 'x', '-z -y')
    p.run([(-.17, -D / 2), (-.17, D / 2 + .01), (-.13, D / 2 + .03), (-.10, D / 2 + .09), (-.075, D / 2 + .10), (-.07, D / 2 + .13), (-.05, D / 2 + .145), (-.015, D / 2 + .14), (0, D / 2 + .12), (0, -D / 2)], -W / 2 - .19, W / 2 + .19, at @ C(0, T + .0, D / 2), 'wood', WOOD, (True, True), k=(.6, 0, 0))
    colors = [rgb(120, 44, 38), rgb(44, 72, 96), rgb(196, 176, 134), rgb(58, 88, 62), rgb(170, 112, 48), rgb(70, 52, 84), rgb(206, 196, 172), rgb(36, 44, 58), rgb(128, 134, 120), rgb(150, 84, 60)]
    p.dens = 1.25
    def row(level, x, stop, lean=None):
        y = .262 + level * 1.38; last = -1
        while x < stop:
            th = r.uniform(.12, .25); tall = r.uniform(.78, 1.12); dp = r.uniform(.72, .92); c = int(r.integers(len(colors))); c = (c + 1) % len(colors) if c == last else c; last = c
            book(p, at @ C(x + th / 2, y, .16 + dp / 2 + r.uniform(0, .08) + (.92 - dp) * .6), th - .008, tall, dp, colors[c], r.random()); x += th
        return x, y
    # below: big old ones, a row that ends with one fallen against it, and two lying flat with a small car on them
    x, y = row(0, -1.46, .35); th, tl = .17, 1.0; a = .30; book(p, at @ C(x + .10 + math.sin(a) * tl * .5 + .10, y + .5 * th * math.sin(a), .62) @ A(0, .0, a) @ C(0, 0, 0), th, tl, .8, colors[1], .7)
    flat = lambda x, y, z, th, tl, dp, c, t: book(p, at @ C(x, y, z) @ A(0, t, 0) @ A(0, 0, WALL) @ C(th / 2, -tl / 2, 0), th, tl, dp, c, r.random())
    for i, (th_, c, t, tl_, dp_) in enumerate(((.16, 4, .06, .92, .72), (.13, 3, -.10, .82, .66))): book(p, at @ C(1.42 - i * .04, .262 + (.16 if i else 0) + th_ / 2, .60) @ A(0, t, 0) @ A(0, 0, WALL), th_, tl_, dp_, colors[c], r.random())
    # a small tin car that has driven farther than any other
    m = at @ C(.98, .262 + .29, .66) @ A(0, .35, 0); p.dens = 1.3; p.slab([(-.27, .05), (.27, .05), (.28, .13), (.16, .16), (.10, .25), (-.10, .25), (-.17, .165), (-.28, .15)], -.115, .115, m, 'enamel', rgb(184, 58, 44), .022, True); p.slab([(.12, .165), (.085, .232), (-.09, .232), (-.135, .165)], .112, .118, m, 'glazed', rgb(60, 78, 90), .002)
    for x in (-.16, .16): p.lathe([(0, -.128), (.03, -.128), (.062, -.122), (.062, .122), (.03, .128), (0, .128)], m @ C(x, .06, 0) @ A(WALL, 0, 0), 'rubber', INK, 10)
    x, y = row(1, -1.46, -.42); a = -.0
    # the photograph of the two of them with the cup, and a jar of marbles
    q = at @ C(.22, y + .40, .70) @ A(-.16, .16, 0); p.rects([(.38, .31, -.02), (.38, .31, .03), (.35, .28, .045), (.315, .245, .03), (.30, .23, .02)], q, 'wood', rgb(176, 132, 74), k=(.4, 0, 0)); p.dens = 1.5; p.picture(.6, .46, q @ C(0, 0, .02), 'pic_photo'); p.dens = 1.; p.box((.06, .5, .03), q @ C(0, -.08, -.10) @ A(.3, 0, 0), 'wood', WOODD, .006, 'y')
    j = at @ C(1.05, y, .74); p.lathe([(.17, .0), (.20, .015), (.21, .05), (.21, .36), (.19, .41), (.17, .43)], j, 'glazed', rgb(142, 164, 160), 16); p.lathe([(.185, .43), (.19, .45), (.19, .53), (.17, .55), (0, .56)], j, 'steel', rgb(176, 70, 52), 16)
    # the third: books, one lying over the standing ones' end, a game in its box and the island on it
    x, y = row(2, -1.46, -.30); th = .16; a = .24; book(p, at @ C(x + .06 + .5 * math.sin(a) * .95 + .08, y + .5 * th * math.sin(a), .62) @ A(0, 0, a), th, .95, .82, colors[3], .8)
    q = at @ C(.92, y + .115, .70) @ A(0, -.07, 0); p.box((1.0, .22, .86), q, 'card', rgb(44, 84, 92), .012, 'x', '-y -z'); p.dens = 1.5; p.picture(.99, .205, q @ C(0, 0, .431), 'pic_boxgame'); p.dens = 1.; p.box((.86, .15, .74), q @ C(-.03, .187, -.02) @ A(0, .12, 0), 'card', rgb(176, 70, 52), .012, 'x', '-y -z'); p.box((.5, .10, .42), q @ C(.06, .312, .0) @ A(0, -.3, 0), 'card', rgb(222, 186, 98), .01, 'x', '-y -z')
    # above: a shoe box of odds and ends, tied up, and the globe
    y = .262 + 3 * 1.38; q = at @ C(-.62, y + .27, .66) @ A(0, .05, 0); p.box((1.5, .54, .84), q, 'card', rgb(96, 112, 122), .012, 'x', '-y -z'); p.box((1.57, .16, .91), q @ C(0, .24, 0), 'card', rgb(122, 138, 146), .012, 'x', '-z'); p.box((.5, .22, .008), q @ C(-.2, -.04, .424), 'paper', rgb(232, 222, 196), .002, 'x', '-z'); p.tube([(.30, -.27, .43), (.30, .15, .432), (.30, .165, .462), (.30, .327, .465), (.30, .33, -.4)], .014, 'cloth', rgb(196, 170, 120), 5, q, False)
    g = at @ C(.92, y, .66); p.lathe([(.23, 0), (.235, .03), (.20, .055), (.09, .075), (.05, .10), (.035, .14), (.035, .20)], g, 'wood', WOODD, 16, (.5, 0, 0)); ax = g @ C(0, .60, 0) @ A(0, .5, 0) @ A(0, 0, -.40)
    seg, n = 20, 10; V, K, F, U = [], [], [], []
    for i in range(n + 1):
        t = math.pi * i / n - WALL
        for j_ in range(seg + 1): a = math.tau * j_ / seg; V.append((.345 * math.cos(t) * math.cos(a), .345 * math.sin(t), -.345 * math.cos(t) * math.sin(a))); K.append((j_ / seg, i / n))
    for i in range(n):
        for j_ in range(seg): a, b, c, d = i * (seg + 1) + j_, i * (seg + 1) + j_ + 1, (i + 1) * (seg + 1) + j_ + 1, (i + 1) * (seg + 1) + j_; F.append([a, b, c, d] if 0 < i < n - 1 else ([a, c, d] if i == 0 else [a, b, d]))
    p.dens = 1.1; p.add(V, F, 'pic_globe', (1, 1, 1), at=ax, uv=[[K[v] for v in f] for f in F], jitter=0, u=[[(K[v][0] * math.tau * .345 * .8, K[v][1] * math.pi * .345) for v in f] for f in F])
    p.tube([(.40 * math.sin(t), .40 * math.cos(t), 0) for t in np.linspace(-.05, math.pi + .05, 13)], .018, 'brass', BRASS, 6, ax, True, (.5, 0, 0)); p.tube([(.40 * math.sin(math.pi - .40 + 0), -.40 * math.cos(.40), 0), (.05, -.45, 0)], .02, 'brass', BRASS, 6, ax) if False else p.tube([(0, .19, 0), (0, .245, 0)], .03, 'brass', BRASS, 8, g); [p.lathe([(.02, 0), (.026, .02), (0, .04)], ax @ C(0, s * .34, 0) @ A(0 if s > 0 else math.pi, 0, 0), 'brass', BRASS, 8) for s in (-1, 1)]
    # on top: the cup, first place in something a long time ago, and a basketball
    q = at @ C(.72, T, .66); gold = rgb(214, 168, 74); p.dens = 1.2; p.box((.56, .10, .56), q @ C(0, .05, 0), 'wood', INK, .015, 'x', '-y'); p.box((.46, .15, .46), q @ C(0, .17, 0), 'wood', INK, .02, 'x', '-y'); p.box((.32, .10, .012), q @ C(0, .17, .232), 'brass', gold, .004, 'x', '-z', (.8, 0, 0))
    p.lathe([(.15, .245), (.155, .26), (.11, .285), (.05, .32), (.038, .37), (.065, .395), (.038, .42), (.06, .455), (.16, .52), (.235, .61), (.268, .72), (.272, .84), (.264, .93), (.285, .985), (.29, 1.0), (.278, 1.004), (.25, .94), (.25, .80), (.18, .62), (0, .55)], q, 'brass', gold, 22, (1., 0, 0))
    for s in (-1, 1): p.tube([(s * .262, .90, 0), (s * .35, .955, 0), (s * .43, .90, 0), (s * .43, .78, 0), (s * .36, .68, 0), (s * .235, .625, 0)], [.022, .026, .028, .026, .022, .02], 'brass', gold, 6, q, True, (1., 0, 0), up=(0, 0, 1))
    b = at @ C(-.85, T + .47, .66) @ A(.4, .5, .3); R = .47; seg, n = 24, 12; V, F, G, T_ = [], [], [], []
    p.lathe([(R * math.cos(t), R * math.sin(t)) for t in np.linspace(-WALL, WALL, 13)], b, 'ball', rgb(190, 92, 42), 22)
    p.moved = b
    return p

# ── the pictures ────────────────────────────────────────────────────────────
BACK = C(0, 0, 11) @ A(0, math.pi, 0)
def frame(name, x, y, turn, w, h, pic, kind, sharp=1.5):
    p = Piece(name); q = BACK @ C(x, y, 0) @ A(0, 0, turn); W, H = w / 2 + .13, h / 2 + .13
    if kind == 'gold':   # a wide old molding, gilt gone brown in the hollows
        R = [(W, H, 0), (W, H, .10), (W - .02, H - .02, .125), (W - .05, H - .05, .125), (W - .065, H - .065, .10), (W - .12, H - .12, .07), (W - .16, H - .16, .06), (W - .175, H - .175, .075), (W - .20, H - .20, .075), (W - .21, H - .21, .05)]; mat, tint, k, inn = 'brass', rgb(176, 132, 62), (.25, 0, 0), .21
    elif kind == 'thin': R = [(W - .03, H - .03, 0), (W - .03, H - .03, .11), (W - .045, H - .045, .125), (W - .095, H - .095, .125), (W - .11, H - .11, .11), (W - .11, H - .11, .06)]; mat, tint, k, inn = 'enamel', rgb(40, 34, 34), (0, 0, 0), .11
    else: R = [(W, H, 0), (W, H, .07), (W - .018, H - .018, .09), (W - .07, H - .07, .10), (W - .09, H - .09, .125), (W - .13, H - .13, .125), (W - .15, H - .15, .10), (W - .165, H - .165, .05)]; mat, tint, k, inn = 'wood', kind, (.7, 0, 0), .165
    p.dens = .8; p.rects(R, q, mat, tint, k=k); mount = 0 if kind == 'gold' or kind == WOODD else .10
    a, b = W - inn, H - inn
    if mount: z = R[-1][2]; p.dens = .5; p.rects([(a, b, z), (a - mount, b - mount, z), (a - mount - .012, b - mount - .012, z - .014)], q, 'paper', rgb(226, 214, 188)); a, b = a - mount - .012, b - mount - .012
    p.dens = sharp; p.picture(2 * a, 2 * b, q @ C(0, 0, R[-1][2] - (.014 if mount else 0)), pic)
    # the wire over its nail
    p.dens = .5; p.tube([(-W * .45, H - .02, .02), (0, H + .11, .03), (W * .45, H - .02, .02)], .010, 'steel', rgb(110, 100, 88), 4, q, False); p.lathe([(.03, .0), (.03, .05), (0, .06)], q @ C(0, H + .115, 0) @ A(WALL, 0, 0), 'steel', rgb(140, 128, 104), 7)
    return p
FRAMES = [lambda: frame('FrameA', .2, 6.5, .012, 3., 2., 'pic_hills', WOODD), lambda: frame('FrameB', 6.4, 6.3, -.01, 2.1, 1.5, 'pic_boat', rgb(122, 78, 46), 1.8), lambda: frame('FrameC', -2.85, 6.85, -.02, 1.5, 1.9, 'pic_family', 'gold', 2.1), lambda: frame('FrameD', 3.1, 6.7, .03, 1.4, 1.4, 'pic_dog', 'thin', 1.9), lambda: frame('FrameE', -5.3, 6.6, .02, 1.5, 1.5, 'pic_map', rgb(146, 100, 60), 3.1)]

# ── the lamp by the armchair ────────────────────────────────────────────────
LAMP = C(-11.5, 0, 8.2)
def tablelamp():
    p = Piece('TableLamp'); at = LAMP; p.dens = .9
    p.sheet_top = None; p.lathe([(.86, 2.03), (.94, 2.035), (.97, 2.06), (.985, 2.09), (1., 2.10), (1.005, 2.135), (.985, 2.165), (.95, 2.18)], at, 'wood', WOOD, 32, (.9, 0, 0)); n = 32; V = [(.951 * math.cos(a), 2.18, .951 * math.sin(a)) for a in np.arange(n) / n * math.tau]; p.add(V, [list(range(n))[::-1]], 'wood', WOOD, None, (.2, 0, 0), at)
    p.dens = .7; p.lathe([(.09, .34), (.13, .42), (.16, .52), (.12, .62), (.085, .70), (.12, .76), (.12, .80), (.08, .85), (.075, 1.2), (.09, 1.5), (.13, 1.7), (.10, 1.78), (.16, 1.86), (.26, 1.94), (.36, 2.02)], at, 'wood', WOODD, 16, (.4, 0, 0))
    for i in range(3):
        a = i * math.tau / 3 + .5; d = np.array([math.cos(a), 0, math.sin(a)]); P = [d * r_ + (0, y, 0) for r_, y in ((.08, .50), (.22, .50), (.38, .38), (.50, .20), (.62, .09), (.74, .085))]; p.tube(P, [.075, .075, .07, .06, .055, .07], 'wood', WOODD, 7, at, True, (.7, 0, 0))
    # a round belly of glazed clay, crackled, a brass neck, the harp
    q = at @ C(-.1, 2.18, -.1); teal = rgb(62, 92, 96); p.dens = 1.1; p.lathe([(.24, 0), (.25, .02), (.23, .045), (.19, .06), (.22, .10), (.31, .20), (.355, .34), (.35, .47), (.29, .62), (.19, .74), (.12, .82), (.105, .87), (.12, .895), (.09, .905)], q, 'glazed', teal, 24); p.lathe([(.10, .90), (.105, .92), (.05, .94), (.045, 1.06), (.07, 1.07), (.07, 1.24), (.0, 1.26)], q, 'brass', BRASS, 14, (.5, 0, 0)); p.tube([(0, 2.08, 0), (0, 2.18, 0)], .016, 'brass', BRASS, 6, q); p.lathe([(.018, 2.165), (.035, 2.19), (.045, 2.225), (.03, 2.26), (0, 2.275)], q, 'brass', BRASS, 10, (.8, 0, 0))
    p.tube([(.05, 1.10, .0), (.10, 1.10, .02), (.12, 1.09, .03)], .012, 'brass', BRASS, 5, q)
    # a cord with a small brass bell to pull; a book, the glasses on it, tea gone cold
    p.tube([(.20, 1.14, .30), (.20, .98, .30), (.205, .85, .305)], .010, 'cord', rgb(190, 160, 110), 5, q, False); p.lathe([(.03, -.07), (.032, -.05), (.016, 0), (0, .01)], q @ C(.205, .85, .305), 'brass', BRASS, 8, (.8, 0, 0))
    z = at @ C(.45, 2.18, .34) @ A(0, .5, 0); th, tl, dp = .15, .82, .60; p.dens = 1.1; p.box((tl, th, dp), z @ C(0, th / 2, 0), 'book', rgb(44, 72, 96), .012, 'x', '-y', (0, 0, 0)); p.box((tl - .03, th - .05, .02), z @ C(.0, th / 2, dp / 2 + .0), 'pages', CREAM, .002, 'x', '-z'); p.box((.02, th - .05, dp - .03), z @ C(tl / 2 + .0, th / 2, 0), 'pages', CREAM, .002, 'z', '-x'); p.box((.05, .006, .30), z @ C(-.1, th / 2 - .02, dp / 2 + .12) @ A(.25, 0, 0), 'cloth', RED, .002, 'z')
    e = z @ C(0, th + .012, 0) @ A(0, -.35, 0); dk = rgb(60, 38, 28)
    for s in (-1, 1): p.tube([(s * .125 + .088 * math.cos(a), .012 + .07 * (math.sin(a) * .16 + .16), .10 + .075 * math.sin(a)) for a in np.linspace(0, math.tau, 13)], .013, 'plastic', dk, 5, e, False); p.tube([(s * .21, .03, .08), (s * .225, .03, -.02), (s * .16, .018, -.20), (s * .05, .010, -.22)], .012, 'plastic', dk, 5, e)
    p.tube([(-.04, .03, .11), (0, .045, .115), (.04, .03, .11)], .013, 'plastic', dk, 5, e, False)
    m = at @ C(.47, 2.18, -.42); p.lathe([(.12, 0), (.15, .008), (.165, .04), (.17, .20), (.172, .36), (.178, .375), (.168, .385), (.155, .37), (.152, .30)], m, 'glazed', rgb(158, 50, 40), 18); p.lathe([(.153, .30), (0, .301)], m, 'glazed', rgb(74, 40, 20), 14); p.tube([(.16, .30, 0), (.24, .31, 0), (.275, .24, 0), (.26, .14, 0), (.162, .09, 0)], .026, 'glazed', rgb(158, 50, 40), 7, m @ A(0, .7, 0), False)
    return p
def lampshade():
    """By itself, because it glows: linen on a frame, gathered in soft folds, a braid at both rims. Open above and below, so its inside is there too."""
    p = Piece('LampShade'); q = LAMP @ C(-.1, 2.18, -.1); n = 48; f = lambda a, y: .016 * math.sin(a * 16); y0, y1, r0, r1 = 1.04, 2.02, .70, .42; w = rgb(236, 198, 138)
    R = [(r0 + (r1 - r0) * t - .035 * math.sin(math.pi * t), y0 + (y1 - y0) * t) for t in (0, .33, .67, 1)]; p.lathe(R, q, 'shade', w, n, wob=f); p.dens = .4; p.lathe([(r - .008, y) for r, y in R][::-1], q, 'shade', w, 24)
    p.dens = .8
    for r_, y in ((r0 + .006, y0), (r1 + .006, y1)): p.lathe([(r_ - .02, y - .022), (r_ + .012, y - .026), (r_ + .02, y), (r_ + .010, y + .024), (r_ - .006, y + .026), (r_ - .02, y), (r_ - .02, y - .022)], q, 'cloth', rgb(134, 88, 48), 32)
    p.dens = .4; [p.tube([(0, y1 + .055, 0), (r1 * math.cos(a), y1 - .01, r1 * math.sin(a))], .012, 'brass', BRASS, 4, q, False) for a in (.4, .4 + math.tau / 3, .4 + 2 * math.tau / 3)]
    return p

# ── by the door ─────────────────────────────────────────────────────────────
HALL = C(13, 0, -7) @ A(0, -math.pi / 2, 0)
def coatrack():
    p = Piece('CoatRack'); q = HALL @ C(0, 6, 0); w = 1.95; p.dens = 1.1
    L = [(-w, -.20), (-w + .10, -.25), (w - .10, -.25), (w, -.20), (w, .12)] + [(w - .12 - (2 * w - .24) * i / 12, .20 + .07 * math.sin(math.pi * i / 12) ** 2 + .035 * (1 - math.cos(math.tau * i / 12 * 2)) / 2) for i in range(13)] + [(-w, .12)]
    p.slab(L, 0, .11, q, 'wood', PALE, .022, k=(.5, 0, 0)); p.run([(-.05, 0), (-.05, .40), (-.03, .43), (0, .435), (.02, .41), (.02, 0)], -w + .02, w - .02, q @ C(0, .33, 0), 'wood', PALE, (True, True), k=(.5, 0, 0)); [p.slab([(0, 0), (.33, .26), (.33, .30), (0, .30)], -.03, .03, q @ C(x, 0, .10) @ A(0, -WALL, 0), 'wood', PALE, .008, True) for x in (-1.72, 1.72)]
    for x in (-1.3, 0, 1.3):
        h = q @ C(x, 0, .11); p.dens = 1.4; p.slab(arc((0, .10), .062, 0, math.pi, 6) + arc((0, -.14), .062, math.pi, math.tau, 6), -.004, .02, h, 'iron', rgb(66, 58, 52), .007, grain='y'); [slot_screw(p, h @ C(0, y, .018), .02, y * 9) for y in (.115, -.155)]
        p.tube([(0, .02, .01), (0, .01, .12), (0, .02, .22), (0, .10, .29), (0, .17, .30)], [.036, .03, .026, .024, .022], 'iron', rgb(66, 58, 52), 7, h, True, up=(1, 0, 0)); p.tube([(0, -.05, .01), (0, -.10, .09), (0, -.12, .15), (0, -.07, .20)], [.03, .026, .023, .02], 'iron', rgb(66, 58, 52), 7, h, True, up=(1, 0, 0))
        p.lathe([(0, -.055), (.04, -.04), (.055, 0), (.04, .04), (0, .055)], h @ C(0, .215, .30), 'glazed', rgb(228, 216, 190), 12); p.lathe([(0, -.036), (.036, 0), (0, .036)], h @ C(0, -.045, .215), 'glazed', rgb(228, 216, 190), 8)
    # on its little shelf: a wool hat with a bobble, and a ball glove
    z = q @ C(-1.05, .35, .22); red = rgb(150, 54, 44); p.dens = 1.; p.lathe([(.26, 0), (.285, .02), (.29, .07), (.28, .12), (.262, .128), (.27, .16), (.25, .25), (.19, .34), (.10, .39), (0, .405)], z, 'knit', red, 20, squash=(1, .72)); p.lathe([(0, -.085), (.06, -.06), (.088, 0), (.06, .06), (0, .085)], z @ C(.02, .46, 0), 'knit', CREAM, 10)
    z = q @ C(.75, .36, .23) @ A(-.12, .25, 0); lea = rgb(142, 88, 50)
    # four fat fingers side by side, the thumb, a woven web between them, a pocket worn dark
    for i, (x, ln, a) in enumerate(((-.12, .30, .10), (.0, .34, .02), (.12, .33, -.06), (.23, .27, -.16))): p.tube([(x * .9, .06, 0), (x, .20, .05), (x - a * .5, .12 + ln * .9, .075), (x - a * .8, .16 + ln, .03)], [.080, .082, .076, .05], 'cloth', lea, 8, z, True, up=(0, 0, 1))
    p.tube([(-.16, .08, .03), (-.29, .17, .09), (-.33, .30, .13), (-.32, .38, .13)], [.08, .078, .07, .045], 'cloth', lea, 8, z); p.lathe([(0, -.08), (.15, -.07), (.25, -.01), (.24, .05), (.14, .085), (.09, .065), (0, .05)], z @ C(.03, .13, .02) @ A(WALL, 0, 0), 'cloth', lea, 14)
    p.slab([(-.27, .20), (-.17, .20), (-.17, .43), (-.29, .43)], .05, .085, z, 'cloth', rgb(104, 60, 34), .008, True); p.box((.30, .035, .02), z @ C(-.16, .40, .10) @ A(0, 0, .02), 'cloth', rgb(104, 60, 34), .005, 'x')
    return p
def umbrellastand():
    p = Piece('UmbrellaStand'); at = C(12.1, 0, -10.1); blue = rgb(78, 96, 98); p.dens = .9
    p.lathe([(.40, 0), (.455, .012), (.47, .05), (.455, .085), (.41, .10), (.40, .13), (.425, .5), (.43, .9), (.415, 1.35), (.42, 1.6), (.43, 1.64), (.465, 1.66), (.478, 1.70), (.465, 1.745), (.43, 1.76), (.40, 1.745), (.39, 1.70), (.385, 1.30)], at, 'enamel', blue, 26); p.lathe([(.386, 1.32), (0, 1.32)], at, 'dark', rgb(10, 10, 12), 16)
    [p.lathe([(.4285, y - .035), (.440, y - .02), (.440, y + .02), (.4285, y + .035)], at, 'enamel', rgb(206, 192, 160), 26) for y in (.98, 1.12)]
    b = at @ C(.05, .35, .06) @ A(.09, 0, -.13); p.dens = 1.1; p.lathe([(.12, .1), (.135, .5), (.13, .95), (.112, 1.35), (.085, 1.75), (.066, 2.1), (.056, 2.45), (.055, 2.60)], b, 'wood', PALE, 14, (1., 0, 0)); p.lathe([(.060, 2.58)] + [(.060 + .007 * (i % 2), 2.60 + i * .045) for i in range(13)] + [(.060, 3.18)], b, 'cloth', INK, 12); p.lathe([(.058, 3.17), (.09, 3.21), (.094, 3.25), (.08, 3.285), (0, 3.295)], b, 'wood', PALE, 14, (1., 0, 0))
    u = at @ C(.02, .30, -.05) @ A(-.05, .4, .11); navy = rgb(44, 58, 96); f = lambda a, y: .10 * math.sin(a * 8 + y * 2.2) * min(1, max(.2, (2.6 - y)))
    p.lathe([(.05, .2), (.11, .6), (.15, 1.2), (.16, 1.7), (.135, 2.05), (.09, 2.32), (.055, 2.42), (.045, 2.46)], u, 'cloth', navy, 32, wob=f); p.lathe([(.138, 1.80), (.152, 1.81), (.150, 1.88), (.138, 1.89)], u, 'cloth', rgb(34, 44, 76), 14); p.lathe([(.05, 2.44), (.052, 2.50), (.032, 2.52), (.030, 2.80)], u, 'steel', rgb(150, 152, 156), 10)
    p.tube([(0, 2.72, 0), (0, 2.95, 0), (.0, 3.06, 0), (.05, 3.17, 0), (.14, 3.20, 0), (.23, 3.16, 0), (.27, 3.05, 0), (.26, 2.96, 0)], [.05, .052, .052, .053, .054, .054, .052, .046], 'wood', rgb(104, 62, 36), 10, u, True, (1., 0, 0), up=(0, 0, 1))
    return p

# ── the kitchen ─────────────────────────────────────────────────────────────
KIT = C(19.35, 0, 9.95) @ A(0, math.pi, 0); GREEN, GREEN2 = rgb(92, 112, 104), rgb(108, 128, 118)
def front(p, at, w, h, knob, hinges=True):
    """A cupboard's door with a sunk field."""
    p.rects([(w / 2, h / 2, 0), (w / 2, h / 2, .075), (w / 2 - .014, h / 2 - .014, .088), (w / 2 - .17, h / 2 - .17, .088), (w / 2 - .19, h / 2 - .19, .064), (w / 2 - .20, h / 2 - .20, .058)], at, 'white', GREEN2, fill=('white', GREEN2, 'y'), k=(.3, .6, 0)); p.lathe([(.035, .05), (.028, .09), (.055, .11), (.068, .135), (.05, .16), (0, .168)], at @ C(*knob, .03) @ A(WALL, 0, 0), 'brass', BRASS, 10, (.9, 0, 0))
def kitchencasing():
    """The boards round the opening to the kitchen: the same as the front door's."""
    p = Piece('KitchenCasing'); m = C(13, 0, 6.1) @ A(0, -WALL, 0); w, T = 3.1, 7.9
    for s in (-1, 1):
        p.dens = .8; a, b = (.72, T) if s < 0 else (-T, -.72); p.run(bezel(.42, .2), a, b, m @ C(s * w, 0, 0) @ (A(0, 0, -WALL) if s > 0 else A(0, 0, WALL)), 'white', TRIM, k=(.4, .35, 0)); p.box((.46, .72, .25), m @ C(s * (w + .215), .36, .125), 'white', TRIM, .025, 'y', '-z -y', (.75, .8, 0)); rosette(p, (s * (w + .215), T + .23, 0), .46, m)
        p.dens = .5; p.run([(0, -.002), (0, -1.0)][::-1 if s < 0 else 1], 0, T, m @ C(s * (w - .012), 0, 0) @ A(0, 0, WALL), 'white', TRIM, k=(.5, .5, 0))
    p.dens = .7; p.run(bezel(.44, .2), -w, w, m @ C(0, T, 0), 'white', TRIM, k=(.0, .3, 0)); p.run([(0, .20), (.02, .25), (.05, .27), (.07, .33), (.10, .37), (.15, .38), (.165, .36)], -w - .62, w + .62, m @ C(0, T + .43, 0), 'white', TRIM, (True, True), k=(.1, .4, 0)); p.dens = .4; p.run([(0, -.002), (0, -1.0)][::-1], -w, w, m @ C(0, T - .012, 0), 'white', TRIM, k=(.1, .5, 0)); return p
def counter():
    p = Piece('Counter'); q = KIT; p.dens = .8
    p.box((4.36, 2.62, 1.8), q @ C(0, 1.62, 0), 'white', GREEN, .01, 'x', '-z -y -x +y', (.1, .5, 0)); p.box((4.3, .32, 1.55), q @ C(0, .16, 0), 'dark', rgb(30, 26, 24), .01, 'x', '-z -y -x +y')
    p.run([(-.09, .90), (-.09, 1.02), (-.07, 1.05), (.06, 1.05), (.085, 1.03), (.09, .98), (.09, -1.0)], -2.25, 2.25, q @ C(0, 3.03, .03), 'wood', PALE, (True, True), k=(.8, 0, 0)); p.dens = .9
    for i in (-1, 0, 1): front(p, q @ C(i * 1.42, 1.38, .90), 1.32, 1.92, (.52 if i < 1 else -.52, .70)); p.rects([(.66, .19, 0), (.66, .19, .075), (.646, .176, .088)], q @ C(i * 1.42, 2.62, .90), 'white', GREEN2, fill=('white', GREEN2, 'x'), k=(.3, .5, 0)); p.lathe([(.035, .05), (.028, .09), (.055, .11), (.068, .135), (.05, .16), (0, .168)], q @ C(i * 1.42, 2.62, .93) @ A(WALL, 0, 0), 'brass', BRASS, 10, (.9, 0, 0))
    t = 3.12; red = rgb(172, 58, 44); k = q @ C(1.2, t, .05); p.dens = 1.; p.lathe([(.30, 0), (.345, .02), (.365, .09), (.355, .22), (.30, .37), (.20, .46), (.19, .475)], k, 'enamel', red, 20); p.lathe([(.20, .47), (.195, .49), (.10, .53), (.03, .54), (.028, .565), (.055, .58), (.055, .61), (0, .625)], k, 'enamel', red, 16); p.tube([(-.26, .20, 0), (-.40, .30, 0), (-.47, .44, 0), (-.52, .47, 0)], [.075, .055, .04, .036], 'enamel', red, 8, k); p.tube([(-.20, .42, 0), (-.20, .66, 0), (-.12, .78, 0), (.12, .78, 0), (.20, .66, 0), (.20, .42, 0)], .024, 'rubber', INK, 6, k, True, up=(0, 0, 1))
    j = q @ C(-.35, t, -.45); p.lathe([(.15, 0), (.18, .02), (.19, .10), (.18, .5), (.19, .54), (.165, .53), (.155, .40)], j, 'glazed', CREAM, 16); p.lathe([(.158, .42), (0, .42)], j, 'dark', INK, 10)
    for a, b, l in ((.10, .05, 1.0), (-.14, -.02, 1.06), (.02, -.12, .94)): m = j @ C(a * .4, .1, b * .4) @ A(b * 1.6, 0, -a * 1.6); p.tube([(0, 0, 0), (0, l - .2, 0)], .022, 'wood', PALE, 5, m); p.lathe([(.02, l - .24), (.06, l - .15), (.066, l - .06), (.04, l + .01), (0, l + .03)], m, 'wood', PALE, 8, squash=(1, .4))
    b = q @ C(-1.4, t, .1); p.lathe([(.16, 0), (.18, .03), (.28, .08), (.42, .20), (.475, .32), (.48, .34), (.46, .34), (.38, .20), (.20, .11), (0, .10)], b, 'glazed', rgb(74, 92, 124), 22)
    for x, y, z in ((-.17, .28, .09), (.17, .28, .12), (0, .27, -.18), (.0, .47, .04)): p.lathe([(.17 * math.cos(v), .165 * math.sin(v)) for v in np.linspace(-WALL * .9, WALL, 8)], b @ C(x, y, z) @ A(x * 3, 0, z * 4), 'fruit', rgb(224, 128, 38), 12); p.lathe([(.014, .162), (0, .172)], b @ C(x, y, z) @ A(x * 3, 0, z * 4), 'leaf', rgb(90, 104, 50), 5)
    # a towel over the edge
    p.sheet(lambda u, v: (-.42 + (u - .5) * .56 + .012 * math.sin(v * 5), (3.135 - .92 * (1 - v) / .82) if v < .82 else 3.128 + .006, .99 + .10 + .022 * math.sin(u * 13) * (1 - v) if v < .82 else 1.10 - (v - .82) / .18 * .30), 9, 6, q, 'towel', rgb(226, 214, 188), size=(.56, 1.2)); return p
def fridge():
    p = Piece('Fridge'); q = C(15.75, 0, 9.85) @ A(0, math.pi, 0); w = rgb(222, 218, 202); p.dens = .55
    # rounded at the shoulders like the old ones are
    L = lambda W, H, r: arc((W - r, H - r), r, 0, WALL, 4) + arc((-W + r, H - r), r, WALL, math.pi, 4) + arc((-W + r, r * .4), r * .4, math.pi, 1.5 * math.pi, 2) + arc((W - r * .4, r * .4), r * .4, -WALL, 0, 2)
    p.slab(L(1.35, 6.28, .28), -1.05, 1.0, q @ C(0, .12, 0), 'enamel', w, .04, k=(0, 0, 0)); p.dens = .3; p.box((2.5, .14, 1.9), q @ C(0, .07, 0), 'rubber', INK, .01, 'x', '-y -z')
    p.dens = .7; p.slab(L(1.32, 4.18, .10), .98, 1.22, q @ C(0, .22, 0), 'enamel', w, .06); p.slab(L(1.32, 1.86, .24), .98, 1.22, q @ C(0, 4.48, 0), 'enamel', w, .06)
    for y, h in ((4.98, .62), (3.62, 1.0)): p.tube([(-1.12, y - h / 2, 1.20), (-1.12, y - h / 2 + .03, 1.32), (-1.12, y, 1.345), (-1.12, y + h / 2 - .03, 1.32), (-1.12, y + h / 2, 1.20)], [.05, .042, .046, .042, .05], 'steel', rgb(178, 180, 182), 8, q, True, up=(1, 0, 0))
    p.dens = 1.3
    def note(pic, w_, h_, x, y, turn, mag):
        m = q @ C(x, y, 1.222) @ A(0, 0, turn); p.sheet(lambda u, v: ((u - .5) * w_, (v - .5) * h_, .004 + .05 * (1 - v) ** 2 * (.4 + u * .6)), 3, 4, m, pic, (1, 1, 1), size=(w_, h_), jitter=0); p.lathe([(.062, .0), (.062, .035), (.045, .05), (0, .054)], m @ C(0, h_ / 2 - .06, .006) @ A(WALL, 0, 0), 'plastic', mag, 10)
    note('pic_kidhouse', .92, .74, .42, 3.55, .06, RED); note('pic_kidfamily', .66, .86, -.42, 2.62, -.07, rgb(44, 92, 140)); note('pic_kidwally', .76, .74, .56, 2.50, -.03, rgb(70, 130, 74)); note('pic_shopping', .40, .66, -.42, 3.72, .04, MUST)
    for x, y, c in ((.75, 5.62, MUST), (.45, 5.5, RED), (.62, 5.86, rgb(44, 92, 140))): p.lathe([(.07, 0), (.07, .035), (.05, .05), (0, .055)], q @ C(x, y, 1.222) @ A(WALL, 0, 0), 'plastic', c, 6)
    c = q @ C(.55, 6.4 + .5, .3) @ A(0, .22, 0); p.dens = .8; p.box((.72, 1.0, .26), c, 'card', rgb(206, 112, 40), .01, 'y', '-y'); p.dens = 1.3; p.picture(.70, .98, c @ C(0, 0, .1325), 'pic_cereal'); return p
def wallcabinets():
    p = Piece('WallCabinets'); q = KIT; p.dens = .8; p.box((4.4, 2.2, 1.0), q @ C(0, 6.6, -.5), 'white', GREEN, .012, 'x', '-z', (.1, .4, 0)); p.run([(0, .0), (0, .56), (.03, .58), (.06, .64), (.11, .66), (.12, .63), (.12, -.5)], -2.3, 2.3, q @ C(0, 7.70, -.5), 'white', GREEN2, (True, True), k=(.2, .4, 0)); p.dens = .9
    [front(p, q @ C(i * 1.42, 6.6, 0), 1.34, 2.0, (.54 if i < 1 else -.54, -.78)) for i in (-1, 0, 1)]
    p.dens = 1.25; z = -1.04; p.add([(-2.2, 3.12, z), (2.2, 3.12, z), (2.2, 5.5, z), (-2.2, 5.5, z)], [[0, 1, 2, 3]], 'tiles', rgb(216, 208, 186), at=q, g=np.array([(-2.2, 3.12, z), (2.2, 3.12, z), (2.2, 5.5, z), (-2.2, 5.5, z)]))
    # a rail with a ladle and a pan
    p.dens = .9; p.tube([(-1.9, 4.95, -.93), (.9, 4.95, -.93)], .026, 'steel', rgb(176, 178, 180), 7, q); [p.box((.05, .05, .13), q @ C(x, 4.95, -.98), 'steel', rgb(160, 162, 164), .008, 'x', '-z') for x in (-1.85, .85)]
    k = q @ C(-1.25, 4.22, -.88); p.lathe([(.0, .0), (.36, .0), (.39, .02), (.41, .10), (.40, .105), (.38, .03), (0, .02)][1:], k @ A(WALL, 0, 0), 'iron', rgb(44, 42, 44), 22, close=(False, False)); p.lathe([(.37, .022), (0, .022)], k @ A(WALL, 0, 0), 'iron', rgb(54, 52, 52), 18); p.box((.09, .52, .03), k @ C(0, .62, .04), 'iron', rgb(44, 42, 44), .01, 'y')
    m = q @ C(-.35, 4.9, -.86); p.tube([(0, .06, -.04), (0, .07, .02), (0, 0, .03), (0, -.62, .02)], .02, 'steel', rgb(182, 184, 186), 6, m); p.lathe([(0, -.11), (.09, -.085), (.13, 0), (.12, 0), (0, -.09)], m @ C(0, -.68, .08), 'steel', rgb(182, 184, 186), 12); return p
def kitchenlamp():
    p = Piece('KitchenLamp'); q = KIT @ C(.6, 5.5, -.3); p.dens = .9
    # a strip light under the cupboard: enamel hood, its ends, a pull switch
    p.run([(-.10, .16), (-.115, .18), (-.03, .205), (0, .20)], -1.25, 1.25, q, 'enamel', rgb(226, 220, 202)); p.run([(-.03, .15), (-.10, .16)][::1], -1.25, 1.25, q, 'enamel', rgb(226, 220, 202))
    p.box((2.5, .045, .38), q @ C(0, -.0235, 0), 'enamel', rgb(236, 230, 212), .006); [p.box((.05, .13, .42), q @ C(s * 1.27, -.06, 0), 'enamel', rgb(208, 200, 180), .012, 'y', '+y') for s in (-1, 1)]; p.tube([(1.0, -.10, .20), (1.0, -.36, .20)], .010, 'cord', rgb(210, 190, 150), 5, q); p.lathe([(.022, -.07), (.026, -.05), (.012, 0), (0, .01)], q @ C(1.0, -.36, .20), 'plastic', RED, 8); return p
def kitchenglow():
    p = Piece('KitchenGlow'); q = KIT @ C(.6, 5.5, -.3); p.dens = .5; p.run([(-.06, -.155), (-.105, -.12), (-.13, 0), (-.105, .12), (-.06, .155), (-.06, -.155)], -1.24, 1.24, q, 'glazed', rgb(255, 226, 176), (True, True)); return p
ALL = [window, sash, plant, clock, calendar, shelf] + FRAMES + [tablelamp, lampshade, coatrack, umbrellastand, kitchencasing, counter, fridge, wallcabinets, kitchenlamp, kitchenglow]
WEIGHT = dict(WindowFrame=1.25, WindowSash=1.35, Plant=1.1, Clock=1.2, Calendar=1.8, Shelf=1.15, FrameA=1.25, FrameB=1.25, FrameC=1.25, FrameD=1.25, FrameE=1.25, TableLamp=.85, LampShade=.8, CoatRack=.85, KitchenCasing=.5, UmbrellaStand=.8, Counter=.6, Fridge=.7, WallCabinets=.55, KitchenLamp=.5, KitchenGlow=.4)
