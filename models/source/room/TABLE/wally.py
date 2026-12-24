"""Wally the Night-Light: a small walrus of warm brown plastic on a base, with a round belly that glows. His own frame: y up from what he stands on, his face to -z (WALLY in Assets/PickupModels)."""
from stuff import *
HIDE, DARK, PALE, IVORY, EYE, CREAM = (166, 118, 86), (120, 82, 60), (226, 190, 160), (242, 234, 214), (20, 17, 18), (255, 226, 170)
UP = .165                                            # how high the base is
BC, BH = np.array([0, .475, -.275]), np.array([.40, .41, .385])      # the belly: its middle and half its size

def body_f(P):
    d = d_egg(P, (0, .55, .17), (.60, .50, .68)); d = melt(d, d_egg(P, (0, .92, -.03), (.475, .36, .42)), .16); d = melt(d, d_egg(P, (0, 1.20, -.17), (.44, .40, .405)), .13)
    # cheeks and a bit of a forehead: that is where he looks kind
    ax = np.abs(P[..., 0]); Q = np.stack([ax, P[..., 1], P[..., 2]], -1); d = melt(d, d_egg(Q, (.235, 1.07, -.36), (.165, .15, .15)), .09); d = melt(d, d_egg(Q, (.17, 1.40, -.42), (.12, .055, .085)), .06)
    # shoulders, so the flippers grow out of him
    d = melt(d, d_egg(Q, (.47, .50, -.12), (.17, .24, .22)), .12)
    # two soft folds at the neck, behind and at the sides
    f = np.exp(-((P[..., 1] - .985 - .10 * P[..., 2]) / .030) ** 2) + .8 * np.exp(-((P[..., 1] - .845 - .14 * P[..., 2]) / .032) ** 2); d = d + .026 * f * S(P[..., 2], -.12, .16)
    return d
def ring():
    """The line where the belly comes out of him, all round."""
    out = []
    for a in np.linspace(0, 2 * math.pi, 30, endpoint=False):
        t = np.linspace(0, 2.4, 1200); P = BC + BH * np.stack([np.sin(t) * math.cos(a), np.sin(t) * math.sin(a), -np.cos(t)], 1); i = np.argmax(body_f(P) < 0); out.append(P[i])
    return np.array(out)
def flip_f(P):
    """A front flipper: out of the shoulder, down, and flat on the base with three soft fingers. Both sides at once."""
    Q = np.stack([np.abs(P[..., 0]), P[..., 1], P[..., 2]], -1); d = d_line(Q, (.47, .52, -.10), (.66, .27, -.22), .13, .12); d = melt(d, d_egg(Q, (.72, .150, -.37), (.205, .062, .25), R(0, .34, -.10)), .10)
    for i, (x, z) in enumerate(((.625, -.540), (.735, -.565), (.838, -.525))): d = melt(d, d_egg(Q, (x, .135, z), (.080, .042, .085), R(0, [.12, -.1, -.42][i], 0)), .055)
    return np.maximum(d, .066 - P[..., 1])
def tail_f(P):
    Q = np.stack([np.abs(P[..., 0]), P[..., 1], P[..., 2]], -1); d = d_egg(Q, (.17, .20, .74), (.17, .09, .24), R(0, .35, 0)); d = melt(d, d_egg(Q, (.32, .185, .90), (.10, .055, .15), R(0, .75, 0)), .05); d = melt(d, d_egg(Q, (.18, .185, .96), (.09, .055, .13), R(0, .1, 0)), .05); return d
def muzzle_f(P):
    Q = np.stack([np.abs(P[..., 0]), P[..., 1], P[..., 2]], -1); d = d_egg(Q, (.128, 1.075, -.545), (.168, .142, .150)); d = np.minimum(d, d_egg(P, (0, 1.10, -.52), (.09, .11, .13))); d = melt(d, d_egg(Q, (.128, 1.075, -.545), (.168, .142, .150)), .02); return d
def chin_f(P): return d_egg(P, (0, .925, -.525), (.125, .085, .115))

def hide(name, base, seed=1., mould=True):
    """The brown plastic, with where the two halves of the mould met: round him from side to side."""
    n = Mix(name); b = np.array(lin(base)); big = n.noise(1.6, None, 4, .6, .3, seed); c = n.new_mix(b, n.add(.88, n.mul(big, .24))); X = n.xyz(n.room((1, 1, 1), FRAME)); h = n.mul(n.noise(46, None, 2, .6, 0, seed + 1), .18); sm = n.step(n.noise(3.4, None, 5, .62, 1.1, seed + 2), .46, .68); ro = n.add(.33, n.mul(sm, .15))
    # darker below and in the back, a hand's shine on the head
    c = n.new_mix(c, n.step(X[1], .1, .95, .80, 1.06)); ro = n.sub(ro, n.mul(n.step(X[1], 1.25, 1.55), .07))
    e = n.mul(n.edge(.03, .03, .22), n.step(n.noise(6, None, 4, .6, 0, seed + 4), .42, .62)); c = n.mix(c, b * 1.55, n.mul(e, .35))
    if mould: q = n.step(n.math('ABSOLUTE', n.sub(X[2], n.add(.10, n.mul(X[1], -.06)))), .010, .003); h = n.sub(h, n.mul(q, 1.6)); c = n.new_mix(c, n.sub(1, n.mul(q, .36)))
    return n.done(c, ro, 0., h, .008)

def build(at, plug=None):
    """at: what he stands on. plug: points of his cord in the room, from his back to the wall. Gives (his parts, the belly's)."""
    global FRAME
    FRAME = at; A = at @ C(0, UP - .06, 0); up = lambda y: (lambda M: M[:, 1] > y); out = []
    H1, H2 = hide('hide', HIDE), hide('hide_dark', DARK, 5., False); me = A
    ok = lambda M: (M[:, 1] > .058) & (d_egg(M, BC, BH) > -.035)
    out.append(skin('body', body_f, (-.75, .0, -.85), (.75, 1.72, .95), .098, H1, me, keep=ok, unwrap='smart', angle=75, weight=1.0)); out[-1]['angle'] = 75
    out.append(skin('flippers', flip_f, (-1.05, .0, -.82), (1.05, .76, .15), (.074, .058, .074), H2, me, keep=lambda M: body_f(M) > -.05, angle=75)); out.append(skin('tail', tail_f, (-.6, .07, .4), (.6, .34, 1.2), (.09, .065, .09), H2, me, keep=lambda M: (body_f(M) > -.03) & (M[:, 1] > .0), angle=75, weight=.7))
    # the muzzle: paler, dotted where the whiskers grow
    n = Mix('muzzle'); b = np.array(lin(PALE)); X = n.xyz(n.room((1, 1, 1), A)); ax = n.math('ABSOLUTE', X[0]); dots = 0.
    for u, y in DOTS: dots = n.math('MAXIMUM', dots, n.step(n.math('SQRT', n.add(n.math('POWER', n.sub(ax, u), 2.), n.math('POWER', n.sub(X[1], y), 2.))), .0135, .007))
    c = n.new_mix(b, n.add(.9, n.mul(n.noise(3, None, 4, .6, 0, 3), .2))); c = n.mix(c, b * .30, n.mul(dots, .8)); mid = n.step(ax, .013, .004); c = n.mix(c, b * .4, n.mul(mid, n.step(X[1], 1.12, 1.06))); c = n.mix(c, lin(206, 130, 108), n.mul(n.step(ax, .14, .26), .28)); M = n.done(c, n.add(.36, n.mul(n.noise(4, None, 4, .6, 1, 6), .12)), 0., n.sub(n.mul(n.noise(46, None, 2), .15), n.mul(dots, .9)), .008)
    out.append(skin('muzzle', muzzle_f, (-.36, .88, -.78), (.36, 1.26, -.34), .053, M, A, keep=lambda V: body_f(V) > -.02, weight=1.4)); out.append(skin('chin', chin_f, (-.2, .82, -.66), (.2, 1.08, -.3), .045, hide('chin', (206, 150, 124), 7., False), A, keep=lambda V: (body_f(V) > -.02) & (muzzle_f(V) > -.02)))
    # nose, eyes with a light in them, brows
    gloss = Mix('nose'); g = gloss.done(lin(34, 26, 26), .16, 0.); out.append(egg('nose', (.185, .125, .13), A @ C(0, 1.205, -.655) @ R(-.25), g, 12, 8, weight=1.2, twin='') if False else egg('nose', (.185, .125, .13), A @ C(0, 1.205, -.655) @ R(-.25), g, 10, 7, weight=1.2))
    n = Mix('eye'); X = n.xyz(n.room((1, 1, 1), A)); shine = 0.
    for s in (-1, 1):
        for dx, dy, r in ((-.028, .038, .0285), (.030, -.030, .0135)): shine = n.math('MAXIMUM', shine, n.step(n.math('SQRT', n.add(n.math('POWER', n.sub(X[0], s * EYE_AT[0] + dx), 2.), n.math('POWER', n.sub(X[1], EYE_AT[1] + dy), 2.))), r, r * .72))
    low = n.step(X[1], EYE_AT[1] - .01, EYE_AT[1] - .07); c = n.mix(lin(*EYE), lin(74, 44, 26), n.mul(low, .8)); E = n.done(n.mix(c, (.95, .95, .93), shine), .08, 0.)
    for s in (-1, 1): out.append(egg('eye%d' % s, (.176, .204, .12), A @ C(s * EYE_AT[0], EYE_AT[1], EYE_AT[2]) @ R(.12, -s * .30, 0), E, 12, 7, weight=1.9))
    for s in (-1, 1): out.append(tube('lid%d' % s, [(s * (EYE_AT[0] + q * .092 + .004), EYE_AT[1] + .162 - .044 * q * q, EYE_AT[2] + .045 + .030 * q * q + .020 * q) for q in (-1.05, -.6, -.1, .4, .85, 1.15)], [.008, .021, .027, .026, .019, .008], H2, 6, A, weight=.9))
    shine_m = Mix('shine').done((.96, .96, .94), .2); glint = []
    for s in (-1, 1):
        x, y = s * EYE_AT[0] - .028, EYE_AT[1] + .038; E_ = A @ C(s * EYE_AT[0], EYE_AT[1], EYE_AT[2]) @ R(.12, -s * .30, 0); w0 = np.array([x, y, -9.]); h_ = np.array([.176, .204, .12]) / 2; M_ = np.linalg.inv(A) @ E_        # onto the eye, from the front
        def on(px, py, M_=M_):
            q0 = go(np.linalg.inv(M_), (px, py, -2)) / h_; q1 = go(np.linalg.inv(M_), (px, py, 0)) / h_; d = q1 - q0; a_, b_, c_ = d @ d, 2 * q0 @ d, q0 @ q0 - 1; t = (-b_ - math.sqrt(max(b_ * b_ - 4 * a_ * c_, 0))) / 2 / a_; p = q0 + d * t; n_ = p / np.linalg.norm(p); return go(M_, (p + n_ * .035) * h_)
        V = [on(x, y)] + [on(x + .025 * math.cos(t), y + .027 * math.sin(t)) for t in np.linspace(0, 2 * math.pi, 10, endpoint=False)]; F = [[0, 1 + (i + 1) % 10, 1 + i] for i in range(10)]; nn = np.cross(V[F[0][1]] - V[0], V[F[0][2]] - V[0]); F = F if nn[2] < 0 else [f[::-1] for f in F]; glint.append(mesh('glint%d' % s, V, F, shine_m, A, angle=180, weighted=False, weight=.6))
    # tusks and whiskers
    n = Mix('ivory'); b = np.array(lin(IVORY)); X = n.xyz(n.room((1, 1, 1), A)); c = n.mix(b, b * np.array((.80, .64, .42)), n.step(X[1], .80, .98)); I = n.done(n.new_mix(c, n.add(.92, n.mul(n.noise(5, n.room((1, .2, 1), A), 3), .16))), .24, 0., n.noise(24, n.room((1, .08, 1), A), 2), .003)
    for s in (-1, 1): out.append(tube('tusk%d' % s, [(s * .100, 1.03, -.575), (s * .122, .93, -.640), (s * .142, .81, -.682), (s * .150, .71, -.688), (s * .147, .64, -.672), (s * .143, .612, -.660)], [.060, .060, .053, .041, .026, .012], I, 9, A, weight=1.1))
    w = plastic('whisker', (236, 222, 196), .4, .2)
    for s in (-1, 1):
        for i, (y, d, l) in enumerate(((1.125, .13, .27), (1.07, .0, .31), (1.015, -.14, .26))): out.append(tube('w%d%d' % (s, i), [(s * .215, y, -.655), (s * (.215 + l * .5), y + d * .30 + .012, -.665), (s * (.215 + l), y + d * .75 - .012, -.60)], [.0165, .0145, .008], w, 5, A, weight=.5, **({'twin': 'w1%d' % i} if 0 else {})))
    Q = ring(); V, F = [], []; n_ = len(Q); T = np.roll(Q, -1, 0) - np.roll(Q, 1, 0); T /= np.linalg.norm(T, axis=1, keepdims=True); N_ = (Q - BC) / BH ** 2; N_ /= np.linalg.norm(N_, axis=1, keepdims=True); W_ = np.cross(T, N_)
    for i in range(n_): V += [Q[i] + .034 * (math.cos(t) * N_[i] + math.sin(t) * W_[i]) for t in np.linspace(0, 2 * math.pi, 5, endpoint=False)]
    F = [[i * 5 + k, ((i + 1) % n_) * 5 + k, ((i + 1) % n_) * 5 + (k + 1) % 5, i * 5 + (k + 1) % 5] for i in range(n_) for k in range(5)]; V = np.array(V); c_ = V[F[0]].mean(0); nn = np.cross(V[F[0][1]] - V[F[0][0]], V[F[0][2]] - V[F[0][0]]); F = F if nn @ (c_ - Q[0]) > 0 else [f[::-1] for f in F]
    out.append(mesh('ring', V, F, H2, A, angle=180, weighted=False, weight=.8))
    # the key of his music box, at the back
    B_ = metal('brass', (196, 150, 66), .28); K = A @ C(0, .93, .60); out.append(tube('stem', [(0, 0, -.22), (0, 0, .10)], .035, B_, 7, K, ends=2))
    for s in (-1, 1): out.append(slab('wing%d' % s, [(s * .115 + .10 * math.cos(t) - (0), .078 * math.sin(t)) for t in np.linspace(0, 2 * math.pi, 9, endpoint=False)], K @ C(0, 0, .085) @ R(0, math.pi / 2, 0) @ R(0, 0, 0) @ R(math.pi / 2, 0, 0) @ R(0, math.pi / 2, 0) @ C(0, -.02, 0) if 0 else K @ C(0, 0, .13) @ R(0, 0, .5) @ R(math.pi / 2, 0, 0) @ C(0, -.02, 0), B_, .04, .012, 1, bottom=True, weight=.6))
    # the base, with his name
    plain = plastic('base_plain', (84, 56, 42), .32, .15, .5, 12, .3)
    P = Mix('base'); b = np.array(lin(70, 46, 35)); w_ = P.xyz(P.pic('wally_name', data=True))[0]; X = P.xyz(P.room((1, 1, 1), at)); c = P.new_mix(b, P.add(.88, P.mul(P.noise(3, None, 4), .24))); worn = P.step(P.noise(9, None, 4, .6, 0, 4), .28, .42); c = P.mix(c, lin(238, 214, 160), P.mul(w_, P.add(.55, P.mul(worn, .45)))); e = P.edge(.03, .03, .25); c = P.mix(c, b * 1.7, P.mul(e, .3)); BM = P.done(c, P.add(.32, P.mul(P.noise(4, None, 5, .6, 1, 2), .2)), 0., P.mul(w_, 1.), .012)
    prof = [(.955, 0), (.968, .014), (.960, .032), (.922, .128), (.888, .154), (.60, .165), (0, .165)]; sq = np.array((.80, .83))
    o = dens(lathe('base', prof, at, plain, 32, 40, squash=tuple(sq), weight=.9), lambda c, n: .3 if n[1] > .8 else .8)
    # his name on a plate of its own, bent round the front
    V, F, U = [], [], []; rows = [(.957, .020, -.012), (.964, .026, .010), (.931, .122, .010), (.926, .128, -.012)]; m = 11; wide = .56
    for k, (q, y, off) in enumerate(rows):
        for a in range(m + 1): t = (a / m * 2 - 1) * (wide if 0 < k < 3 else wide + .012); V.append((-(q + off) * math.sin(t) * sq[0], y, -(q + off) * math.cos(t) * sq[1]))
    for k in range(3):
        for a in range(m): F.append([k * (m + 1) + a, k * (m + 1) + a + 1, (k + 1) * (m + 1) + a + 1, (k + 1) * (m + 1) + a]); U.append([(.10 + .80 * b / m, {0: .02, 1: .02, 2: .98, 3: .98}[c]) for b, c in ((a, k), (a + 1, k), (a + 1, k + 1), (a, k + 1))])
    nn = np.cross(np.subtract(V[F[m + 5][1]], V[F[m + 5][0]]), np.subtract(V[F[m + 5][2]], V[F[m + 5][0]]))
    if nn[2] > 0: F, U = [f[::-1] for f in F], [u[::-1] for u in U]
    out.append(mesh('name', V, F, BM, at, angle=60, uv=U, weight=3.2))
    out.append(o); out.append(tube('switch', [(-.46, .155, -.50), (-.46, .176, -.50)], .045, plastic('switch', (206, 70, 50), .35), 12, at, ends=2)); 
    ivory = plastic('cord', (222, 210, 182), .45, .3)
    if plug is not None: out.append(tube('cord', plug, .026, ivory, 5, smooth=2, weight=.45, ends=False))
    # the belly: a thin shell with the lamp behind it
    n = Mix('belly'); X = n.xyz(n.room((1, 1, 1), A)); d = n.math('SQRT', n.add(n.math('POWER', X[0], 2.), n.math('POWER', n.sub(X[1], .47), 2.))); b = np.array(lin(*CREAM)); c = n.mix(b * np.array((1, 1.04, 1.12)), b * np.array((.92, .74, .50)), n.step(d, .12, .43)); c = n.new_mix(c, n.add(.95, n.mul(n.noise(4, None, 4), .1))); BE = n.done(np.clip(1, 0, 1) and c, .38, 0., n.noise(40, None, 2), .003)
    belly = [skin('belly', lambda P: d_egg(P, BC, BH - .004), BC - .47, BC + .47, .090, BE, A, keep=lambda M: (body_f(M) > -.075) & (M[:, 1] > .058), angle=80)]
    return out, belly, glint
DOTS = [(u, y) for y, us in ((1.125, (.12, .17, .22)), (1.07, (.10, .15, .20, .25)), (1.015, (.12, .17, .22))) for u in us]
EYE_AT = (.186, 1.318, -.478)
