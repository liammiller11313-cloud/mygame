"""The house: walls of lapped boards, trim, both windows, the round one; the roof; the porch with its lantern and bench.
FR: on the front wall, x = the room's z, y up, z = out of the wall (0 is x = -14). SD: on the wall behind the porch, x = -(room's x), z = out (0 is z = -12.2)."""
import math
import numpy as np
from geo import Piece, C, A, rgb, look, at_point
FR = C(-14, 0, 0) @ A(0, -math.pi / 2, 0); SD = C(0, 0, -12.2) @ A(0, math.pi, 0)
SIDING, SIDING_DARK, TRIM, ROOF, STONE = rgb(168, 174, 166), rgb(132, 138, 132), rgb(226, 220, 204), rgb(58, 54, 58), rgb(120, 116, 110)
WOOD, INK, SHUT = rgb(98, 72, 50), rgb(26, 26, 30), rgb(52, 74, 76)
NEW, PRIMED, SAGE = rgb(196, 192, 176), rgb(190, 172, 150), rgb(142, 156, 146)
EAVE, G = 10.9, -.5; LEFT, RIGHT, MID = -12., 17., 2.5; LAP = .5; FOOT = .42
WALL = math.pi / 2
SLOPE = math.atan2(8.2, 14.5); TAN = math.tan(SLOPE); roof_y = lambda z: 19.48 - TAN * abs(z - MID)       # the middle of the roof's slab
rnd = np.random.default_rng(76)

def quad(p, P, mat, tint=(.5, .5, .5), at=None, g=None, k=(0, 0, 0), u=None, **kw): p.add(P, [[0, 1, 2, 3]], mat, tint, g, k, at, u=u, **kw)

def board(p, x0, x1, y, at, tint, worn=0., us=.62, vs=1.5, x2=None, x3=None, out=.17, dens=1., cuts=1, top=None):
    """One lapped board: its face leans out toward the foot, under it a lip. x2, x3: its ends above, where the roof cuts it off."""
    x2 = x0 if x2 is None else x2; x3 = x1 if x3 is None else x3; t = LAP if top is None else top; V, K, F, U, GG = [], [], [], [], []
    dy = rnd.normal(0, .006, cuts + 1); dz = rnd.normal(0, .005, cuts + 1)
    for i in range(cuts + 1):
        f = i / cuts; a, b = x0 + (x1 - x0) * f, x2 + (x3 - x2) * f; h = out + dz[i]
        for (x, yy, z, v) in ((a, y + .012 + dy[i], .035, -.03), (a, y + dy[i], h, 0), (b, y + t + .012, .055 + (out - .055) * (1 - t / LAP), t / LAP)): V.append((x, yy, z)); K.append((worn, x, v)); GG.append((x, yy, z))
    vv = [-.115 * vs, 0, math.hypot(t, out - .05) * vs]
    for i in range(cuts):
        for j in (0, 1): a, b, c, d = i * 3 + j, i * 3 + j + 3, i * 3 + j + 4, i * 3 + j + 1; F.append([a, b, c, d]); U.append([(V[q][0] * us, vv[q % 3]) for q in (a, b, c, d)])
    was, p.dens = p.dens, dens; p.add(V, F, 'siding', tint, GG, K, at, u=U, jitter=.045); p.dens = was

def rows(p, lo, hi, spans, at, long=(7, 13), special=(), **kw):
    """spans(y) -> [(x0, x1)] free of windows. Boards of uneven length, their joints never over one another."""
    y = lo; i = 0; last = []
    while y < hi - .05:
        t = min(LAP, hi - y); now = []
        for a, b in spans(y):
            x = a
            while x < b - .01:
                e = x + rnd.uniform(*long)
                if b - e < 2.6: e = b
                elif any(abs(e - q) < .9 for q in last): e += 1.7
                e = min(e, b); f = next((s for s in special if s[0] == i and x < s[1] < e), None)
                tint = SIDING; worn = float(np.clip(rnd.normal(.12, .16), 0, .6))
                if f: tint, worn = f[2], f[3]
                board(p, x, e - (.02 if e < b else 0), y, at, tint, worn, top=t, cuts=2 if e - x > 5 else 1, **{'dens': 1.45, **kw}); now.append(e); x = e
        last = now; y += LAP; i += 1

def casing(w, out, base=.0): return [(0, base), (0, out - .02), (.02, out), (w * .7, out), (w * .74, out + .03), (w - .02, out + .03), (w, out + .01), (w, base)]

def house():
    p = Piece('House'); p.dens = 1.
    # the foot of the wall and the board that throws the water off it
    fx0, fx1 = LEFT - .38, RIGHT + .15
    p.dens = .62; p.add([(fx0, G - .05, .26), (fx1, G - .05, .26), (fx1, .30, .24), (fx0, .30, .24), (fx0, .30, -.2), (fx0, G - .05, -.2)], [[0, 1, 2, 3], [5, 0, 3, 4]], 'stone', STONE, at=FR, u=[[(fx0, 0), (fx1, 0), (fx1, .85), (fx0, .85)], [(fx0 - .46, 0), (fx0, 0), (fx0, .85), (fx0 - .46, .85)]])
    p.dens = .8
    for a, b in ((fx0 - .03, 2.8), (2.8, fx1)): p.run([(.24, .1), (.24, .30), (.27, .335), (.32, .335), (.42, .18), (.44, .1)], a, b, FR, 'white', TRIM, (a < 0, False), k=(.5, 1, 0))
    # dark behind the boards, wherever a joint stands open
    p.dens = .05
    for a, b, c, d in ((-12.2, .3, 16.9, 2.35), (-12.2, 2.35, -5.75, 7.2), (.75, 2.35, 9.05, 7.4), (11.95, 2.35, 16.9, 7.4), (-12.2, 7.1, 16.9, 10.8), (9., 2.35, 12., 3.7)): quad(p, [(a, b, .03), (c, b, .03), (c, d, .03), (a, d, .03)], 'dark', (.004, .004, .004), FR)
    p.dens = 1.
    big = lambda y: y + LAP > 2.45 and y < 7.35; small = lambda y: y + LAP > 3.65 and y < 7.15; x0, x1 = LEFT + .0, RIGHT - .35
    def spans(y):
        s = [(x0, x1)]
        def cut(s, a, b): return [q for m, n in s for q in ((m, min(n, a)), (max(m, b), n)) if q[1] - q[0] > .05]
        if big(y): s = cut(s, -7.45, 2.45)
        if small(y): s = cut(s, 8.9, 12.1)
        return s
    # two boards that were put in new and never painted to match, one only primed, one from another tin
    rows(p, FOOT, 10.42, spans, FR, special=((2, -9.5, NEW, 0.), (7, 5., PRIMED, .25), (17, -3., SAGE, .05), (11, 14., NEW, .1)))
    rows(p, 11.02, 18.9, lambda y: [], FR)
    # the gable, seen from farther and never as near
    p.dens = .05; p.add([(-12.3, 10.8, .03), (17.3, 10.8, .03), (MID, 19.1, .03)], [[0, 1, 2]], 'dark', (.004, .004, .004), at=FR); y = 11.02; last = 0
    while y < 18.75:
        lim = lambda q: (19.48 - .16 - q) / TAN; a, b = lim(y), max(lim(y + LAP), .02); j = float(rnd.uniform(-.55, .55)) * a if a > 4 else None
        if j is None: board(p, MID - a, MID + a, y, FR, SIDING, .1, x2=MID - b, x3=MID + b, dens=.55)
        else:
            if abs(j - last) < 1.2: j += 1.8
            board(p, MID - a, MID + j, y, FR, SIDING, float(rnd.uniform(0, .3)), x2=MID - b, dens=.55); board(p, MID + j + .02, MID + a, y, FR, SIDING, float(rnd.uniform(0, .3)), x3=MID + b, dens=.55); last = j
        y += LAP
    # the wall behind the porch, seen along itself
    p.dens = 1
    d0, d1 = 6.55, 10.45
    def back(y): return [(-13.6, -d1), (-d0, 13.75)] if y < 8.1 else [(-13.6, 13.75)]
    rows(p, FOOT, 10.6, back, SD, long=(9, 14), us=.30, vs=1.1, dens=.42)
    p.dens = .04; quad(p, [(-d0, -.3, .03), (13.9, -.3, .03), (13.9, 10.6, .03), (-d0, 10.6, .03)], 'dark', (.004, .004, .004), SD); quad(p, [(-13.6, -.3, .03), (-d1, -.3, .03), (-d1, 10.6, .03), (-13.6, 10.6, .03)], 'dark', (.004, .004, .004), SD); quad(p, [(-d1, 8.15, .03), (-d0, 8.15, .03), (-d0, 10.6, .03), (-d1, 10.6, .03)], 'dark', (.004, .004, .004), SD)
    p.dens = .3
    for x in (d0 - .12, d1 + .12): p.box((.4, 8.2, .3), SD @ C(-x, 4.05, .12), 'white', TRIM, .03, 'y', '-z -y', (.3, .4, 0))
    p.box((4.6, .42, .34), SD @ C(-8.5, 8.32, .14), 'white', TRIM, .03, 'x', '-z', (.2, .4, 0)); p.box((3.9, .12, .5), SD @ C(-8.5, -.02, .1), 'porchwood', WOOD, .02, 'x', '-z -y', (.8, .6, 0))
    p.box((.4, 10.4, .3), SD @ C(-13.7, 5.6, .12), 'white', TRIM, .03, 'y', '-z', (.3, .4, 0))
    # boards on the corners. The one by the porch carries the sign
    p.dens = .9
    p.add([(-12.0, .32, .0), (-12.0, .32, .27), (-12.02, .32, .29), (-12.50, .32, .29), (-12.52, .32, .27), (-12.52, .32, -.3)] + [(-12.0, 10.5, .0), (-12.0, 10.5, .27), (-12.02, 10.5, .29), (-12.50, 10.5, .29), (-12.52, 10.5, .27), (-12.52, 10.5, -.3)], [[i + 1, i, i + 6, i + 7] for i in range(5)], 'white', TRIM, [(y * 10.1, x, 0) for y in (0, 1) for x in (0, .3, .33, .8, .83, 1.4)], (.35, .8, 0), FR, u=[[(a[i + 1], 0), (a[i], 0), (a[i], 10.1), (a[i + 1], 10.1)] for a in [(0, .3, .33, .8, .83, 1.4)] for i in range(5)])
    p.box((.5, 10.1, .34), FR @ C(RIGHT - .1, 5.46, .16), 'white', TRIM, .02, 'y', '-z -y +y', (.3, .8, 0))
    # under the eave: a flat board with a bead below it, and over the gutter a strip of lead
    p.dens = .8
    for a, b in ((LEFT - .52, 1.7), (1.7, RIGHT + .15)): p.run([(10.36, .05), (10.36, .20), (10.40, .225), (10.44, .20), (10.45, .19), (10.95, .19)], a, b, FR, 'white', TRIM, (a < 0, False), k=(.15, .8, 0)); p.dens = .5; p.run([(10.93, .19), (10.96, .42), (10.985, .42), (11.07, .12)], a, b, FR, 'gutter', rgb(120, 118, 112), k=(.2, 0, 0)); p.dens = .8
    window(p); second(p); attic(p)
    return p

def window(p):
    """The big one from outside. The living room's own lining ends .01 before the wall, .2 inside the hole (.22 above): this begins there."""
    W = FR @ C(-2.5, 4.8, 0); w, h = 3.5, 2.5; p.dens = 1.25
    for s in (-1, 1):                                       # a stop close round the lining, then the casing
        m = W @ C(s * (w - .235), 0, 0) @ (A(0, 0, -WALL) if s > 0 else A(0, 0, WALL)); a, b = (-h + .05, h - .2) if s < 0 else (-h + .2, h - .05); a, b = (-h - .1, h + .02)
        a, b = (a, b) if s < 0 else (-b, -a)
        p.run([(0, -.03), (0, .09), (.02, .11), (.17, .11), (.17, .22), (.19, .24), (.44, .24), (.47, .28), (.58, .28), (.60, .26), (.60, .04)], a, b, m, 'white', TRIM, k=(.35, .75, 0))
    m = W @ C(0, h - .255, 0)
    p.run([(0, -.03), (0, .09), (.02, .11), (.19, .11), (.19, .235), (.21, .255), (.56, .255), (.58, .30), (.64, .34), (.66, .42), (.70, .42), (.74, .05)], -w - .47, w + .47, m, 'white', TRIM, (True, True), k=(.2, .7, 0))
    # the sill, sloping out, with a nose and an apron below
    p.dens = 1.5; p.run([(-.245, .10), (-.225, .52), (-.21, .585), (-.17, .615), (-.12, .605), (-.095, .56), (.0, .24), (.06, .02), (.10, -.03)], -w - .55, w + .55, W @ C(0, -h + .13, 0), 'white', TRIM, (True, True), k=(.75, 1., 0))
    p.dens = .8; p.run([(-.42, .05), (-.42, .20), (-.39, .23), (-.14, .23), (-.14, .05)], -w - .32, w + .32, W @ C(0, -h + .06, 0), 'white', TRIM, (True, True), k=(.3, .9, 0))
    # shutters with slats that can no longer turn. The right one hangs on one hinge and a half
    for s in (-1, 1):
        q = W @ C(s * 4.54, .02, .165) @ A(0, 0, -.016 if s > 0 else .0); sw, sh = .65, 2.65; p.dens = 1.15
        for x in (-1, 1): p.box((.17, 2 * sh, .15), q @ C(x * (sw - .085), 0, .075), 'shutter', SHUT, .018, 'y', '', (.3, .7, 0))
        for y, t in ((-sh + .15, .30), (-.12, .22), (sh - .13, .26)): p.box((2 * sw - .34, t, .13), q @ C(0, y, .065), 'shutter', SHUT, .016, 'x', '-z -x +x', (.35, .7, 0))
        for lo, hi in ((-sh + .30, -.23), (-.01, sh - .26)):
            n = 12; st = (hi - lo) / n; X0 = sw - .17
            for i in range(n):
                y = lo + st * i; b = float(rnd.normal(0, .008)); g = [(-X0, 0, 0), (X0, 0, 0), (X0, .1, 0), (-X0, .1, 0), (X0, .3, 0), (-X0, .3, 0)]; l = st * 1.05
                p.sub('slat', 7).add([(-X0, y, .035), (X0, y, .035), (X0, y + b, .115), (-X0, y + b, .115), (X0, y + l, .045), (-X0, y + l, .045)], [[0, 1, 2, 3], [3, 2, 4, 5]], 'shutter', SHUT, g, (.25 + .5 * (i == 3 and s < 0), .7, 0), q, u=[[(-X0 * .8, 0), (X0 * .8, 0), (X0 * .8, .09), (-X0 * .8, .09)], [(-X0 * .8, .09), (X0 * .8, .09), (X0 * .8, .32), (-X0 * .8, .32)]])
        p.dens = 1.
        for y in (-1.75, 1.75): p.box((.42, .09, .03), q @ C(-s * (sw - .16), y, .16), 'black', INK, .008, 'x', '-z', (.5, 0, 0)); p.lathe([(.035, -.1), (.035, .1), (0, .11)], q @ C(-s * (sw + .01), y, .15), 'black', INK, 6, (.5, 0, 0))
        # the iron S that holds it open against the wind
        e = q @ C(s * .34, -sh - .06, .17); p.tube([(-.10, .16, .02), (-.14, .08, .03), (-.05, .02, .03), (.05, -.03, .03), (.13, -.10, .03), (.08, -.18, .02)], .028, 'black', INK, 5, e, True, (.4, 0, 0))

def second(p):
    """A window of a room where nobody is: three across, three and a half high, the curtain drawn."""
    W = FR @ C(10.5, 5.4, 0); w, h = 1.5, 1.8; p.dens = 1.1
    P = [(-w, -h, .06), (w, -h, .06), (w, h, .06), (-w, h, .06)]; quad(p, P, 'pane', (.03, .03, .04), W, k=[(-1, -1, 0), (1, -1, 0), (1, 1, 0), (-1, 1, 0)], jitter=0)
    for a, b, r, l in ((-w, 0, WALL, h), (w, 0, -WALL, h)): p.run([(-.17, .06), (-.17, .14), (-.15, .16), (-.0, .16), (0, .26), (.02, .28), (.25, .28), (.28, .30), (.32, .30), (.32, .04)], -l - (.1 if r > 0 else 0), l + (0 if r > 0 else .1), W @ C(a, b, 0) @ A(0, 0, r), 'white', TRIM, k=(.3, .8, 0))
    p.run([(-.17, .06), (-.17, .14), (-.15, .16), (-.0, .16), (0, .26), (.02, .28), (.30, .28), (.33, .36), (.36, .38), (.42, .05)], -w - .42, w + .42, W @ C(0, h, 0), 'white', TRIM, (True, True), k=(.2, .7, 0))
    p.run([(-.20, .08), (-.19, .42), (-.17, .46), (-.10, .46), (-.07, .42), (.0, .18), (.13, .16), (.15, .14), (.15, .06)], -w - .42, w + .42, W @ C(0, -h, 0), 'white', TRIM, (True, True), k=(.6, 1, 0))
    p.run([(-.36, .05), (-.36, .18), (-.34, .20), (-.18, .20)], -w - .25, w + .25, W @ C(0, -h, 0), 'white', TRIM, (True, True), k=(.3, .8, 0))
    p.box((.11, 2 * h - .3, .09), W @ C(0, 0, .11), 'white', TRIM, .02, 'y', '-z -y +y', (.35, .5, 0)); p.box((2 * w - .3, .16, .13), W @ C(0, -.05, .12), 'white', TRIM, .02, 'x', '-z -x +x', (.35, .5, 0))

def attic(p):
    W = FR @ C(MID, EAVE + 3.6, 0); p.dens = .9; n = 28
    a = [(math.cos(math.tau * i / n), math.sin(math.tau * i / n)) for i in range(n)]
    p.add([(.84 * x, .84 * y, .20) for x, y in a], [list(range(n))], 'pane', (.03, .03, .04), None, [(x, y, 0) for x, y in a], W, jitter=0)
    p.lathe([(.80, .19), (.80, .26), (.84, .30), (.98, .30), (1.0, .28), (1.03, .25), (1.10, .25), (1.13, .22), (1.13, .06)][::-1], W @ A(WALL, 0, 0) @ C(0, 0, 0), 'white', TRIM, n, (.2, .5, 0), round_=True)
    for r in (0, WALL): p.box((1.64, .10, .07), W @ C(0, 0, .235) @ A(0, 0, r), 'white', TRIM, .015, 'x', '-z -x +x', (.2, .5, 0))
    for i in range(4): m = W @ A(0, 0, i * WALL) @ C(1.05, 0, .20); p.box((.30, .26, .16), m, 'white', TRIM, .025, 'x', '-z', (.2, .5, 0))

def roof():
    p = Piece('Roof'); p.dens = .55
    c, s = math.cos(SLOPE), math.sin(SLOPE); T, B = .20, -.20; L = 15.62 / c + .1; n = 26; st = L / n
    for side in (-1, 1):
        # along the slope from the ridge down: d; the slab's own frame: x out of the front (-room x), y up off the roof, z down the slope
        at = lambda x, d, h: (x, 19.48 + h * c - d * s, MID + side * (d * c + h * s))
        X0, X1, XB = -15.74, -13.2, -.5
        for i in range(n):          # the edge that shows against the sky is cut course by course
            d0, d1 = L - st * (i + 1), L - st * i + .03; w = float(rnd.normal(0, .03)); up, lo = T - .005, T + .075; P = [at(X0 + w, d1, lo), at(X1, d1, lo), at(X1, d0, up), at(X0 + w, d0, up), at(X0 + w, d1, lo - .085), at(X1, d1, lo - .085), at(X0 + w, d0, up - .085)]
            F = [[0, 1, 2, 3], [4, 5, 1, 0], [6, 4, 0, 3]]; F = F if side > 0 else [f[::-1] for f in F]; gg = [(0, 0, 0), (2.5, 0, 0), (2.5, .6, 0), (0, .6, 0), (0, -.09, 0), (2.5, -.09, 0), (-.09, .6, 0)]; u = [[(gg[q][0], gg[q][1]) for q in f] for f in F]
            u[2] = [(({4: 0, 0: .085, 3: .085, 6: 0}[q]) - .3, {4: 0, 0: 0, 3: .6, 6: .6}[q]) for q in F[2]]; p.sub('course%d' % side, 6).add(P, F, 'shingles', ROOF, gg, (i, 0, 0), u=u, jitter=.12)
        p.dens = .1; P = [at(X1, L, T + .03), at(XB, L, T + .03), at(XB, 0, T + .03), at(X1, 0, T + .03)]; quad(p, P if side > 0 else P[::-1], 'shingles', ROOF, g=([(0, 0, 0), (12.7, 0, 0), (12.7, L, 0), (0, L, 0)] if side > 0 else [(0, L, 0), (12.7, L, 0), (12.7, 0, 0), (0, 0, 0)])); p.dens = .55
        P = [at(-15.7, L, B), at(-.5, L, B), at(-.5, L, T + .04), at(-15.7, L, T + .04)]; p.dens = .3; quad(p, P if side > 0 else P[::-1], 'white', TRIM, k=(.4, 1, 0)); p.dens = .55
        # the boards under the overhang, lit from below by whatever is on
        P = [at(-15.5, L, B), at(-15.5, 0, B), at(-14.05, 0, B), at(-14.05, L, B)]; p.dens = .42; quad(p, P if side > 0 else P[::-1], 'white', TRIM, g=[(0, 0, 0), (L, 0, 0), (L, 1.4, 0), (0, 1.4, 0)] if side > 0 else [(0, 1.4, 0), (L, 1.4, 0), (L, 0, 0), (0, 0, 0)], k=(.1, .9, 0)); P = [at(-14.05, L, B), at(-14.05, L - 3.2, B), at(-.5, L - 3.2, B), at(-.5, L, B)]; p.dens = .12; quad(p, P if side > 0 else P[::-1], 'white', TRIM, k=(.1, .9, 0)); p.dens = .55
        # the board that closes the edge, a molding on it, and brackets that carry it
        m = np.eye(4); m[:3, 0] = np.array([0, -s, side * c]) * side; m[:3, 1] = [0, c, side * s]; m[:3, 2] = [-1, 0, 0]; m[:3, 3] = [-15.44, 19.48, MID]; q = lambda a: (a, L) if side > 0 else (-L, -a)
        p.dens = .85; a, b = q(-.0); mi = (TAN, 0) if side > 0 else (0, -TAN); mi = (-mi[0], -mi[1]); p.run([(-.46, 0), (-.46, .20), (-.43, .22), (-.02, .22), (.0, .27), (.05, .29), (.19, .29), (.195, .0)], a, b, m, 'white', TRIM, (side < 0, side > 0), mi, k=(.35, .8, 0))
        p.dens = .5; e = [(-.46, 0), (-.46, -.03), (-.2, -.03)]; p.run(e[::-1], a, b, m, 'white', TRIM, k=(.1, .8, 0))
        for d in (3.6, 8.6, 13.4): o = at(0, d, B - .165); p.sub('look', 2).box((1.3, .34, .26), C(-14.78, o[1], o[2]) @ A(side * SLOPE, 0, 0), 'white', TRIM, .03, 'x', '+x +y', (.2, .7, 0)); p.sub('leg', 2).box((.34, .85, .24), C(-14.32, o[1] - .52, o[2]), 'white', TRIM, .03, 'y', '+x', (.2, .7, 0))
    # the gutter under the gable, on iron straps, a leaf or two over its edge; and its pipe
    p.dens = .75; R = .19; pr = [(R * math.sin(a), R * math.cos(a)) for a in np.linspace(math.pi * 1.0, math.pi * 1.5, 1)]
    ga = [(-R * math.sin(t), -R * math.cos(t) * 1.) for t in np.linspace(0, math.pi, 9)]; prof = [(y + EAVE + .02, z + .44) for y, z in ga][0:] + [(EAVE + .05, .645), (EAVE + .05, .615), (EAVE + .0, .61)]
    for a, b in ((LEFT - .55, 2.6), (2.6, RIGHT + .45)): p.run(prof, a, b, FR, 'gutter', TRIM, (False, False), k=(.35, 0, 0), cuts=3)
    for x, f in ((LEFT - .55, -1), (RIGHT + .45, 1)): L_ = [(z + .44, y + EAVE + .02) for y, z in ga]; V = [(x, b, a) for a, b in L_]; ids = list(range(len(V))); p.add(V, [ids if f > 0 else ids[::-1]], 'gutter', TRIM, k=(.4, 0, 0), at=FR)
    for x in np.linspace(LEFT + .3, RIGHT - .4, 9): p.sub('hanger', 2).run([(y * 1.07 + EAVE + .02, z * 1.07 + .44) for y, z in ga[1:]], x - .035, x + .035, FR, 'gutter', rgb(150, 146, 136), k=(.9, 0, 0))
    p.lathe([(.17, -.05), (.235, -.05), (.235, .05), (.17, .05)], FR @ C(2.6, EAVE + .02, .44) @ A(0, 0, WALL) @ C(0, 0, 0), 'gutter', TRIM, 14, (.8, 0, 0))
    d = FR @ C(RIGHT - .5, 0, 0); p.dens = .8; p.tube([(0, 10.74, .44), (0, 10.55, .44), (0, 10.36, .40), (0, 10.16, .33), (0, 9.9, .31), (0, 6.5, .31), (0, 3.2, .31), (0, .35, .31), (0, .05, .35), (.0, -.2, .52), (.0, -.3, .72)], .135, 'gutter', TRIM, 9, d, False, (.35, 0, 0))
    for y in (9.6, 6.4, 3.1, .5): p.lathe([(.152, -.05), (.165, -.04), (.165, .04), (.152, .05)], d @ C(0, y, .31), 'gutter', rgb(190, 184, 170), 9, (.9, 0, 0)); p.box((.44, .1, .03), d @ C(0, y, .185), 'gutter', rgb(190, 184, 170), .008, 'x', '-z', (.8, 0, 0))
    # the chimney: only its head shows over the ridge
    ch = C(-7, 0, MID + 7); p.dens = .5; p.box((2.2, 6.2, 2), ch @ C(0, 17.75, 0), 'brick', (1, 1, 1), .03, 'y', '-y +x'); p.box((2.5, .24, 2.3), ch @ C(0, 20.72, 0), 'brick', (1, 1, 1), .03, 'x', '-y'); p.box((2.7, .2, 2.5), ch @ C(0, 20.94, 0), 'stone', STONE, .05, 'x', '')
    for z in (-.45, .5): p.lathe([(.34, 0), (.36, .1), (.29, .2), (.27, .75), (.33, .8), (.33, .9), (.24, .92), (.22, .5)], ch @ C(0, 21.03, z), 'clay', rgb(150, 82, 56), 10, (.3, 0, 0))
    return p

def porch():
    p = Piece('Porch'); X0, X1 = -14.1, 12.9; Z0, Z1 = -12.2, -18.1; TOP = -.04
    # floor: boards across, a rim under their ends
    p.dens = .5; P = [(X0, TOP, Z0), (X0, TOP, Z1), (X1, TOP, Z1), (X1, TOP, Z0)][::-1]; far = -2.
    for a, b, d in ((X0, -7., .62), (-7., 1., .38), (1., X1, .22)): p.dens = d; quad(p, [(a, TOP, Z0), (b, TOP, Z0), (b, TOP, Z1), (a, TOP, Z1)], 'deck', rgb(110, 82, 58), g=[(Z0, a, 0), (Z0, b, 0), (Z1, b, 0), (Z1, a, 0)], u=[[(0, a), (0, b), (5.9, b), (5.9, a)]])
    p.dens = .9; nose = [(-.46, 0), (-.46, .10), (-.12, .10), (-.12, .15), (-.02, .17), (.0, .14), (.002, 0)]
    p.run(nose, Z1 - .1, Z0 - .2, C(X0, TOP, 0) @ A(0, -WALL, 0), 'porchwood', WOOD, (True, True), k=(.9, .9, 0)); p.dens = .4; p.run(nose, -X1, -X0 + .1, C(0, TOP, Z1) @ A(0, math.pi, 0), 'porchwood', WOOD, (False, True), k=(.6, .8, 0))
    # posts on blocks, with a cap and a molding under it
    p.dens = .8
    for i, x in enumerate((-14., -7.4, -.8, 5.6, 12.4)):
        near = i < 2; p.dens = (.95, .7, .4, .3, .25)[i]; m = C(x, 0, -17.8); w = p; p = p.sub('post', 1)
        p.box((.60, 1.0, .60), m @ C(0, .46, 0), 'white', TRIM, .03, 'y', '-y +y', (.7, .9, 0)); p.box((.66, .1, .66), m @ C(0, 1.0, 0), 'white', TRIM, .03, 'x', '', (.5, .7, 0)); p.box((.44, 6.45, .44), m @ C(0, 4.25, 0), 'white', TRIM, .05, 'y', '-y +y', (.4, .7, 0))
        p.box((.56, .12, .56), m @ C(0, 7.45, 0), 'white', TRIM, .03, 'x', '', (.3, .4, 0)); p.box((.64, .16, .64), m @ C(0, 7.93, 0), 'white', TRIM, .03, 'x', '+y', (.2, .4, 0)); p.box((.48, .40, .48), m @ C(0, 7.68, 0), 'white', TRIM, .03, 'y', '+y -y', (.2, .4, 0))
        p = w
        if i < 3:            # a cut bracket on each side of the head
            for t in ((0, 1) if i else (0,)) : b = m @ A(0, math.pi * t, 0) @ C(.22, 8.0, 0); p.sub('knee', 1).slab([(0, 0), (0, -1.0), (.10, -1.0), (.16, -.72), (.34, -.62), (.40, -.36), (.66, -.28), (.72, -.10), (.95, -.08), (.95, 0)], -.05, .05, b, 'white', TRIM, .015, back=True, k=(.3, .5, 0))
    m = C(-14., 0, -17.8) @ A(0, -WALL, 0) @ C(.22, 8.0, 0); p.dens = .8; p.slab([(0, 0), (0, -1.0), (.10, -1.0), (.16, -.72), (.34, -.62), (.40, -.36), (.66, -.28), (.72, -.10), (.95, -.08), (.95, 0)], -.05, .05, m, 'white', TRIM, .015, back=True, k=(.3, .5, 0))
    # the beam on them
    p.dens = .55; p.box((27.6, .56, .4), C(-.6, 8.3, -17.8), 'white', TRIM, .03, 'x', '+x', (.2, .6, 0)); p.dens = .95; p.box((.4, .56, 5.5), C(-14.2, 8.3, -15.1), 'white', TRIM, .03, 'z', '+z -z', (.25, .7, 0)); p.box((.44, 1.5, .3), C(-14.2, 7.9, -12.5), 'white', TRIM, .03, 'y', '-z', (.2, .5, 0))
    # the rail: a rounded hand rail, a lower one, square balusters
    for a, b, d in ((-13.75, -7.65, 1.), (-7.15, -1.05, .5), (-.55, 5.35, .3), (5.85, 12.15, .25)):
        p.dens = d; m = C(0, 0, -17.8) @ A(0, math.pi, 0); p.run([(2.60, -.06), (2.60, -.10), (2.66, -.15), (2.74, -.15), (2.80, -.09), (2.80, .09), (2.74, .15), (2.66, .15), (2.60, .10), (2.60, -.06)][::-1], -b, -a, m, 'white', TRIM, k=(.7, .8, 0)); p.box((b - a, .15, .2), C((a + b) / 2, .60, -17.8), 'white', TRIM, .02, 'x', '-x +x', (.4, .9, 0))
        n = max(2, round((b - a) / (.62 if d > .4 else 1.0))); p.dens = d * .9
        for j in range(1, n): x = a + (b - a) * j / n; p.box((.13, 1.94, .13), C(x, 1.635, -17.8), 'white', TRIM, .0, 'y', '-y +y', (.35, .6, 0)) if False else post(p, x, .67, 2.61, -17.8, .065)
    # the roof from below: rafters and boards; from the side its edge
    R = C(-.6, 9.1, -15.3) @ A(-.14, 0, 0); p.dens = .62; hx, hz = 14.2, 3.5
    for a, b, d in ((-hx, -7., .75), (-7., 1., .4), (1., hx, .2)): p.dens = d; quad(p, [(a, -.12, -hz), (b, -.12, -hz), (b, -.12, hz), (a, -.12, hz)], 'white', rgb(206, 200, 182), R, g=[(a, -hz, 0), (b, -hz, 0), (b, hz, 0), (a, hz, 0)], k=(0, .8, 0))
    for i, x in enumerate(np.arange(-13.25, 13, 1.65)): p.dens = .8 if i < 4 else .4 if i < 8 else .2; p.sub('rafter', 4).box((.16, .30, 6.7), R @ C(x, -.27, .05), 'white', TRIM, .015, 'z', '+y +z', (.15, .5, 0))
    for z in (-2.3, -1.15, 0., 1.15, 2.3):       # the seams between the boards, as thin battens: only near the end
        p.dens = .5; p.box((9., .03, .10), R @ C(-9.7, -.135, z), 'white', TRIM, .008, 'x', '+y +x', (.1, .5, 0))
    p.dens = .8; p.run([(-.16, 0), (-.16, .06), (.10, .06), (.13, .10), (.24, .10), (.25, 0)], -hz, hz, R @ C(-hx, 0, 0) @ A(0, -WALL, 0), 'white', TRIM, (True, True), k=(.4, .9, 0)); p.dens = .4; p.run([(-.16, 0), (-.16, .06), (.10, .06), (.13, .10), (.24, .10), (.25, 0)], -hx, hx, R @ C(0, 0, -hz) @ A(0, math.pi, 0), 'white', TRIM, k=(.4, .9, 0))
    p.dens = .3; p.run([(.24, .0), (-.16, .0)], -hx, hx, R @ C(0, 0, -hz + .01), 'white', TRIM, k=(.1, .8, 0)); p.run([(.24, .0), (-.16, .0)][::-1], -hz, hz, R @ C(-hx + .01, 0, 0) @ A(0, WALL, 0), 'white', TRIM, k=(.1, .8, 0))
    p.dens = .15; quad(p, [(-hx - .12, .26, hz), (hx, .26, hz), (hx, .26, -hz - .12), (-hx - .12, .26, -hz - .12)], 'shingles', ROOF, R, g=[(0, 7, 0), (28, 7, 0), (28, 0, 0), (0, 0, 0)]); p.dens = .5
    for z in np.linspace(-hz + .2, hz - .3, 9): p.sub('tab', 3).box((.5, .07, .74), R @ C(-hx + .06, .285, z), 'shingles', ROOF, .008, 'z', '-y +x', (float(rnd.integers(9)), 0, 0), jitter=.2)
    # the step at the street's end, hollowed by boots
    p.dens = 1.1; q = C(-14.75, 0, -15.1); n = 6
    for i, x in enumerate((-.34, .34)):
        V = []; w = .32
        for j in range(n + 1): z = -2.25 + 4.5 * j / n; dip = .035 * math.exp(-((z - .1) / .9) ** 2); V += [(x - w, -.245, z), (x - w, -.21 - dip, z), (x - w + .03, -.18 - dip * 1.2, z), (x + w, -.18 - dip * .7, z)]
        F = [[j * 4 + e, j * 4 + e + 4, j * 4 + e + 5, j * 4 + e + 1] for j in range(n) for e in range(3)]; vv = [0, .05, .09, .72]; p.add(V, F, 'wetwood', rgb(118, 88, 62), [(v[2], v[0], v[1]) for v in V], (1, .5, 0), q, u=[[(V[a][2], vv[a % 4]) for a in f] for f in F])
        for s, a in ((-1, 0), (1, n * 4)): p.add([V[a + e] for e in range(4)], [[0, 1, 2, 3] if s > 0 else [3, 2, 1, 0]], 'wetwood', rgb(118, 88, 62), at=q) if False else None
    p.dens = .7; p.box((1.24, .34, .1), q @ C(.02, -.40, -2.15), 'porchwood', WOOD, .015, 'x', '-y', (.6, 1, 0)); p.box((1.24, .34, .1), q @ C(.02, -.40, 2.15), 'porchwood', WOOD, .015, 'x', '-y', (.6, 1, 0)); p.box((.08, .30, 4.2), q @ C(-.56, -.41, 0), 'porchwood', WOOD, .01, 'z', '-y +x', (.6, 1, 0))
    # the board for the number, on an iron arm from the corner of the house
    p.dens = 1.4; z = -12.9; a = C(-14.335, 0, 0); p.box((.05, .56, .12), a @ C(.02, 6.42, -12.40), 'black', INK, .012, 'y', '+x', (.3, 0, 0)); p.tube([(0, 6.52, -12.38), (0, 6.52, -13.0), (0, 6.52, -13.5), (0, 6.55, -13.62), (0, 6.64, -13.62), (0, 6.64, -13.54)], .032, 'black', INK, 6, a, True, (.3, 0, 0)); p.tube([(0, 6.24, -12.42), (0, 6.27, -12.65), (0, 6.38, -12.95), (0, 6.50, -13.05)], .026, 'black', INK, 5, a, True, (.3, 0, 0))
    for y in (-.36, .36): p.tube([(0, 6.52, z + y), (.02, 6.28, z + y), (0, 6.06, z + y)], .018, 'black', INK, 5, a, True, (.4, 0, 0))
    b = C(-14.335, 5.7, z) @ A(0, -WALL, 0); p.slab([(-.60, -.33), (-.52, -.41), (.52, -.41), (.60, -.33), (.60, .33), (.52, .41), (-.52, .41), (-.60, .33)], -.04, .04, b, 'timber', rgb(60, 48, 40), .02, back=True, k=(.2, 0, 0))
    return p

def post(p, x, y0, y1, z, h):
    """A square stick: only its sides."""
    p = p.sub('stick', 9)
    V = [(x + a * h, y, z + b * h) for y in (y0, y1) for a, b in ((-1, -1), (-1, 1), (1, 1), (1, -1))]; l = y1 - y0; g = [((v[1]), i % 4 * .13, 0) for i, v in enumerate(V)]
    p.add(V, [[i, (i + 1) % 4, (i + 1) % 4 + 4, i + 4] for i in range(4)], 'white', TRIM, g, (.35, .6, 0), u=[[(i * .13, 0), (i * .13 + .13, 0), (i * .13 + .13, l), (i * .13, l)] for i in range(4)])

def lantern():
    p = Piece('PorchLantern'); m = C(-8.6, 0, -13); k = (.3, 0, 0); q = A(0, math.pi / 4, 0)
    p.box((.52, .06, .52), m @ C(0, 7.0, 0), 'black', INK, .02, 'x', '', k); p.box((.38, .05, .38), m @ C(0, 6.95, 0), 'black', INK, .015, 'x', '+y', k); p.lathe([(0, -.16), (.04, -.13), (.05, -.09), (.03, -.05), (.07, 0)], m @ C(0, 6.95, 0), 'black', INK, 8, k)
    for a in (-1, 1):
        for b in (-1, 1): p.sub('rod', 1).box((.055, .66, .055), m @ C(a * .225, 7.35, b * .225), 'black', INK, .01, 'y', '-y +y', k)
        p.box((.40, .035, .035), m @ C(0, 7.48, a * .225), 'black', INK, .006, 'x', '-x +x', k); p.box((.035, .035, .40), m @ C(a * .225, 7.48, 0), 'black', INK, .006, 'z', '-z +z', k)
    r = 2 ** .5; p.lathe([(.29 * r, 7.66), (.29 * r, 7.71), (.27 * r, 7.74), (.15 * r, 7.86), (.13 * r, 7.92), (.15 * r, 7.94), (.08 * r, 8.02), (.0, 8.04)], m @ q, 'black', INK, 4, k, flat=True); p.lathe([(0, 7.655), (.29 * r, 7.66)], m @ q, 'black', INK, 4, k, flat=True)
    p.tube([(.09 * math.cos(a), 8.10 + .09 * math.sin(a), 0) for a in np.linspace(0, math.tau, 11)], .018, 'black', INK, 5, m @ A(0, WALL, 0), False, k)
    p.tube([(0, 7.75, .62), (0, 8.0, .56), (0, 8.24, .40), (0, 8.30, .18), (0, 8.24, .02), (0, 8.17, .0)], .034, 'black', INK, 7, m, True, k); p.box((.22, .62, .05), m @ C(0, 7.78, .625), 'black', INK, .02, 'y', '+z', k); p.tube([(0, 8.0, .56), (0, 7.96, .36), (0, 8.08, .28), (0, 8.18, .38)], .02, 'black', INK, 5, m, True, k)
    return p

def bench():
    """Slats on two frames, an arm at each end, and somebody's folded blanket."""
    p = Piece('Bench'); m = C(-10.6, 0, -13.4); F0 = -.04; tw = rgb(112, 80, 52)
    for i, z in enumerate((-.48, -.24, .0, .24, .47)): p.sub('seat', 3).box((3.4, .10, .205), m @ C(0, 1.53 + .012 * (i % 2), z) @ A(-.03, 0, float(rnd.normal(0, .003))), 'timber', tw, .022, 'x', '', (.6, .3, 0), jitter=.12)
    for y, z in ((1.86, .565), (2.14, .60), (2.42, .635), (2.72, .67)): p.sub('back', 2).box((3.4, .22, .08), m @ C(0, y, z) @ A(.12, 0, 0), 'timber', tw, .022, 'x', '', (.4, .3, 0), jitter=.12)
    for x in (-1.5, 1.5):
        w = p; p = p.sub('end', 1); q = m @ C(x, 0, 0); s = lambda y0, z0, y1, z1, w, d: p.box((d, math.hypot(y1 - y0, z1 - z0), w), q @ C(0, (y0 + y1) / 2, (z0 + z1) / 2) @ A(math.atan2(z1 - z0, y1 - y0), 0, 0), 'timber', rgb(92, 66, 44), .02, 'y', '', (.5, .7, 0))
        s(F0, -.46, 2.12, -.44, .17, .15); s(F0, .60, 1.5, .50, .17, .15); s(1.45, .50, 2.90, .74, .15, .15); p.box((.13, .16, 1.0), q @ C(0, 1.38, 0), 'timber', rgb(92, 66, 44), .02, 'z', '', (.3, .7, 0)); p.box((.11, .12, .95), q @ C(0, .50, .06), 'timber', rgb(92, 66, 44), .02, 'z', '', (.3, .7, 0)); p.box((.26, .08, 1.12), q @ C(0, 2.15, .02), 'timber', tw, .03, 'z', '', (.9, .2, 0)); p = w
    p.box((3., .10, .10), m @ C(0, .50, .06), 'timber', rgb(92, 66, 44), .015, 'x', '-x +x', (.3, .7, 0))
    # the blanket over the arm at the street's end
    c, d = rgb(150, 62, 48), rgb(204, 176, 128)
    prof = [(-.265, 1.20), (-.255, 1.62), (-.185, 1.80), (-.17, 2.16), (-.08, 2.235), (.08, 2.235), (.17, 2.17), (.19, 1.9), (.20, 1.62)]; w = .34; n = len(prof)
    for z0, z1, col in ((-.34, -.22, d), (-.22, .10, c), (.10, .22, d), (.22, .34, c)):
        V = []; g = []
        for z in (z0, z1): V += [(a + .012 * math.sin(z * 19 + b * 4), b - (.03 * math.sin(z * 9) if i == 0 else 0), z + .02 * (b < 1.9)) for i, (a, b) in enumerate(prof)]; g += [(i * .3, z * 6, 0) for i in range(n)]
        p.add(V, [[i, i + n, i + n + 1, i + 1] for i in range(n - 1)], 'cloth', col, g, at=m @ C(-1.5, 0, 0))
        e = V[:n]; 
    return p
