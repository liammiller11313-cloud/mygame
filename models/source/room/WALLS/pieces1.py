"""What is seen close: the window, the plant, the front door and its casing, the bulb's cord and socket, the clock, the calendar."""
import math
import numpy as np
from geo import Piece, C, A, rgb, look, at_point
TRIM, DARK, BRASS = rgb(222, 208, 182), rgb(196, 180, 152), rgb(190, 146, 62)
RED, RED2 = rgb(120, 52, 40), rgb(106, 44, 34)
WALL = math.pi / 2
arc = lambda c, r, a0, a1, n: [(c[0] + r * math.cos(a0 + (a1 - a0) * i / n), c[1] + r * math.sin(a0 + (a1 - a0) * i / n)) for i in range(n + 1)]

def bezel(w, out, base=0.):
    """A casing board seen from its end: from the inner edge (0) to the outer (w). A bead, a wide hollow, a heavier back band."""
    return [(0, base), (0, out * .52), (.018, out * .66), (.05, out * .72), (.082, out * .62), (.10, out * .50), (w * .42, out * .47), (w * .62, out * .56), (w * .72, out * .80), (w * .78, out * .98), (w * .84, out), (w - .02, out), (w, out - .02), (w, base)]

def rosette(p, c, size, at, tint=TRIM, thick=.24):
    q = at @ C(*c); p.box((size, size, thick), q @ C(0, 0, thick / 2), 'white', tint, .022, 'y', '-z')
    p.lathe([(size * .40, 0), (size * .40, .02), (size * .35, .034), (size * .28, .016), (size * .20, .012), (size * .15, .034), (.0, .046)], q @ C(0, 0, thick - .002) @ A(WALL, 0, 0), 'white', tint, 20)

def slot_screw(p, at, r=.035, turn=.4, k=(.3, 0, 0), mat='brass'):
    """Its head stands toward +Z of `at`."""
    p.lathe([(r, 0), (r * .8, r * .38), (0, r * .5)], at @ A(WALL, 0, 0), mat, BRASS, 8, k); p.box((r * 1.5, r * .24, r * .2), at @ C(0, 0, r * .43) @ A(0, 0, turn), 'dark', rgb(30, 22, 14), .002, 'x', '-z')

# ── the window ──────────────────────────────────────────────────────────────
WIN = C(-13, 4.8, -2.5) @ A(0, math.pi / 2, 0)
W, H, MUL = 7., 5., -.7
def sash_bars(p, at, x0, x1, y0, y1, bar, thick, z, dens=1.3):
    """Stiles, rails and thin bars with putty on both sides. The glass of the game lies in the middle of it."""
    p.dens = dens; hw, hh = (x1 - x0) / 2, (y1 - y0) / 2; q = at @ C((x0 + x1) / 2, (y0 + y1) / 2, z); t = thick / 2
    for s in (1, -1):
        m = q @ A(0, 0 if s > 0 else math.pi, 0); p.dens = dens if s > 0 else .55
        p.rects([(hw - .002, hh - .002, t - .02), (hw - .016, hh - .016, t), (hw - bar + .06, hh - bar + .06, t), (hw - bar + .045, hh - bar + .045, t - .012), (hw - bar + .014, hh - bar + .014, .036), (hw - bar, hh - bar, .028), (hw - bar, hh - bar, 0)], m, 'white', TRIM, k=(.85, .7, 0))
    p.dens = dens

def bar(p, a, b, at, wide=.1, deep=.085, foot=.0, dens=1.3):
    """A thin bar between two panes: flat on top, hollow at its sides. From a to b."""
    a, b = np.array(a, float), np.array(b, float); d = b - a; L = np.linalg.norm(d); m = at @ C(*a) @ A(0, 0, math.atan2(d[1], d[0])); w = wide / 2
    for s in (0, math.pi):
        p.dens = dens if s == 0 else .5
        p.run([(-w, foot), (-w, .026), (-w * .5, deep * .72), (-w * .42, deep), (w * .42, deep), (w * .5, deep * .72), (w, .026), (w, foot)], 0, L, m @ C(L / 2, 0, 0) @ A(s, 0, 0) @ C(-L / 2, 0, 0), 'white', TRIM, k=(.8, .6, 0))
    p.dens = 1

def window():
    p = Piece('WindowFrame'); w, h = W / 2, H / 2
    # the lining in the thickness of the wall, with a step for the panes to close against
    for a, b, turn, ln in ((0, h, math.pi, W), (0, -h, 0, W), (-w, 0, -WALL, H), (w, 0, WALL, H)):
        th = .20 if turn != math.pi else .22; m = C(a, b, 0) @ A(0, 0, turn); p.dens = .52
        p.run([(th, -.99), (th, -.68), (th + .05, -.66), (th + .05, -.645), (th - .02, -.64), (th - .02, -.40), (th, -.39), (th + .012, -.375), (th, -.36), (th, -.03), (th - .02, -.004), (0, -.004)][::-1], -ln / 2, ln / 2, m, 'white', TRIM, miter=(1, -1), k=(.1, .8, 0))
    # the post between the sash and the wide pane
    p.dens = 1.2; q = C(MUL, 0, -.55)
    p.run([(-.13, -.17), (-.13, .14), (-.11, .165), (-.055, .165), (-.045, .185), (0, .195), (.045, .185), (.055, .165), (.11, .165), (.13, .14), (.13, -.17)], -h + .19, h - .21, q @ A(0, 0, WALL) @ A(0, 0, 0), 'white', TRIM, k=(.9, .5, 0))
    p.dens = .4; p.run([(-.13, -.17), (.13, -.17)][::-1], -h + .19, h - .21, q @ A(0, 0, WALL), 'white', TRIM); p.dens = 1.
    # the wide pane's own frame and bars
    x0, x1, y0, y1 = MUL + .13, w - .19, -h + .19, h - .21; sash_bars(p, C(), x0, x1, y0, y1, .15, .15, -.55, 1.15)
    bar(p, (x0 + .14, 1.35, -.55), (x1 - .14, 1.35, -.55), C(), .12)
    for f in (1 / 3, 2 / 3): bar(p, (x0 + (x1 - x0) * f, 1.40, -.55), (x0 + (x1 - x0) * f, y1 - .14, -.55), C(), .085, .07)
    # the casing on the wall: two sides, a head with a small cornice, blocks with a turned rose in the corners
    for s in (-1, 1): p.run(bezel(.42, .2), -h, h, C(s * w, 0, 0) @ A(0, 0, WALL) @ A(math.pi if s > 0 else 0, 0, 0) if False else (C(s * w, 0, 0) @ (A(0, 0, -WALL) if s > 0 else A(0, 0, WALL))), 'white', TRIM, k=(.25, .3, 0))
    p.run(bezel(.44, .2), -w - .0, w + .0, C(0, h, 0), 'white', TRIM, k=(.1, .3, 0))
    for s in (-1, 1): rosette(p, (s * (w + .22), h + .22, 0), .46, C())
    p.run([(0, .20), (.02, .25), (.05, .27), (.07, .33), (.10, .37), (.15, .38), (.165, .36)], -w - .62, w + .62, C(0, h + .43, 0), 'white', TRIM, (True, True), k=(.2, .4, 0))
    # the sill: a thick board with a round nose and little horns, and the apron under it
    nose = [(-.17, .20), (-.17, .60), (-.155, .66), (-.12, .70), (-.07, .715), (-.02, .70), (.0, .66), (.004, .60), (.004, -.004)]; p.dens = 1.25
    p.run(nose, -w - .62, w + .62, C(0, -h, 0) @ C(0, 0, 0), 'white', TRIM, (True, True), k=(.62, .9, 0), cuts=1); p.dens = .6
    p.run([(-.52, 0), (-.52, .05), (-.49, .085), (-.45, .095), (-.42, .12), (-.27, .12), (-.23, .15), (-.19, .22), (-.165, .24)], -w - .4, w + .4, C(0, -h, 0), 'white', DARK, (True, True), k=(.1, .5, 0))
    # brass on the post: the catch the sash's handle turns into; and a stay with holes lying on the sill
    p.dens = 1.6; p.box((.13, .34, .03), C(MUL, -.4, -.342), 'brass', BRASS, .012, 'y', '-z', (.5, 0, 0)); p.box((.07, .12, .07), C(MUL - .03, -.4, -.30), 'brass', BRASS, .015, 'y', '-z', (.7, 0, 0)); [slot_screw(p, C(MUL + .03, -.4 + y, -.329), .022, y * 9) for y in (-.13, .13)]
    s = C(-2.0, -h + .02, -.20); p.box((1.15, .03, .09), s @ C(0, .0, 0) @ A(0, .06, 0), 'brass', BRASS, .012, 'x', '-y', (.4, 0, 0)); [p.lathe([(.022, 0), (0, .0005)], s @ A(0, .06, 0) @ C(x, .0155, 0), 'dark', rgb(24, 18, 12), 8) for x in (-.3, -.1, .1, .3)]
    p.tube([(-.56, .01, 0), (-.63, .012, .015), (-.66, .012, .06), (-.62, .012, .10)], .024, 'brass', BRASS, 6, s @ A(0, .06, 0), True, (.5, 0, 0)); p.lathe([(.05, -.01), (.05, .02), (.03, .035), (.03, .075), (.045, .085), (.03, .11), (0, .115)], s @ A(0, .06, 0) @ C(.5, 0, 0), 'brass', BRASS, 10, (.5, 0, 0))
    p.V = [v @ WIN[:3, :3].T + WIN[:3, 3] for v in p.V]
    return p

def sash():
    hinge = WIN @ C(-3.3, 0, -.55); L = 2.47
    p = Piece('WindowSash', hinge=[round(float(v), 4) for v in hinge[:3, 3]], axis=[0, 1, 0]); y0, y1 = -2.29, 2.28
    sash_bars(p, C(), .012, L - .012, y0, y1, .20, .17, 0, 1.35); bar(p, (.19, 1.35, 0), (L - .19, 1.35, 0), C(), .12); bar(p, (L / 2, 1.40, 0), (L / 2, y1 - .19, 0), C(), .085, .07)
    # its narrow sides, seen when it stands open
    p.dens = .5; e = .064
    for x, s in ((.012, -1), (L - .012, 1)): p.box((.012, y1 - y0 - .01, .13), C(x - s * .006, (y0 + y1) / 2, 0), 'white', DARK, .003, 'y', '-x' if s > 0 else '+x', (.5, .6, 0))
    for y, s in ((y0, -1), (y1, 1)): p.box((L - .03, .012, .13), C(L / 2, y - s * .006, 0), 'white', DARK, .003, 'x', '-y' if s > 0 else '+y', (.3, .6, 0))
    # the handle: a plate, a boss, a grip hanging from it like a drop
    p.dens = 2.; h = C(L - .105, -.4, .085); p.slab(arc((0, .15), .062, 0, math.pi, 6) + arc((0, -.15), .062, math.pi, math.tau, 6), -.004, .022, h, 'brass', BRASS, .008, grain='y', k=(.4, 0, 0)); [slot_screw(p, h @ C(0, y, .02), .022, y * 7) for y in (-.165, .165)]
    p.lathe([(.05, .018), (.05, .05), (.038, .06), (.034, .10), (.04, .108), (.03, .125), (0, .128)], h @ A(WALL, 0, 0), 'brass', BRASS, 12, (.9, 0, 0))
    p.tube([(0, .02, .085), (0, -.03, .10), (0, -.10, .115), (0, -.18, .118), (0, -.25, .112), (0, -.295, .105)], [.032, .026, .022, .030, .036, .024], 'brass', BRASS, 9, h, True, (1.1, 0, 0), up=(1, 0, 0)); p.tube([(-.0, .02, .085), (-.07, .02, .08), (-.12, .015, .06)], [.024, .02, .016], 'brass', BRASS, 6, h, True, (.6, 0, 0))
    p.dens = 1.; [p.lathe([(.026, -.17), (.032, -.16), (.032, -.004), (.029, 0), (.032, .004), (.032, .16), (.026, .17), (0, .18)], C(.004, y, .088), 'brass', BRASS, 8, (.1, 0, 0)) for y in (-1.75, 1.75)]
    p.V = [v @ hinge[:3, :3].T + hinge[:3, 3] for v in p.V]
    return p

def plant():
    p = Piece('Plant'); at = WIN @ C(2.5, -2.5, .26); r = np.random.default_rng(5); t = rgb(172, 90, 56)
    p.dens = .8; p.lathe([(.20, .0), (.33, .0), (.37, .02), (.385, .05), (.375, .058), (.33, .05), (.18, .05)][1:], at, 'clay', rgb(150, 78, 50), 18, close=(False, False)); p.dens = 1.1
    p.lathe([(.195, .045), (.205, .05), (.268, .40), (.268, .405), (.318, .41), (.326, .425), (.33, .53), (.322, .548), (.30, .552), (.285, .54), (.28, .47)], at, 'clay', t, 20, squash=(1, 1)); p.dens = .6; p.lathe([(.285, .472), (.2, .49), (.09, .50), (0, .505)], at, 'soil', t, 12); p.dens = 1.
    # a mother-in-law's little garden: broad leaves on stalks, each its own bend
    n = 13
    for i in range(n):
        turn = i * 2.4 + r.uniform(-.25, .25); inner = i / n; lean = .95 - .72 * inner + r.uniform(-.1, .1); long = .40 + .42 * inner + r.uniform(-.05, .08); size = .36 - .05 * inner + r.uniform(-.03, .04); wide = size * .40
        d = np.array([math.cos(turn), 0, math.sin(turn)]); base = d * .07 + (0, .49, 0); rise = np.array([0, 1., 0]) * math.cos(lean) + d * math.sin(lean); tip = base + rise * long; tip[2] = tip[2] if tip[2] > -.55 else -.55; mid = (base + tip) / 2 + np.array([0, .06, 0]) - d * .02; q = [base * (1 - f) ** 2 + 2 * f * (1 - f) * mid + tip * f * f for f in (0, .35, .7, 1)]
        g = [rgb(70, 106, 52), rgb(92, 128, 62), rgb(58, 92, 50), rgb(104, 136, 66)][i % 4]; p.tube(q, [.020, .016, .013, .012], 'leaf', rgb(120, 134, 76), 5, at, False, (.3, .5, 0))
        out = q[-1] - q[-2]; out /= np.linalg.norm(out); f = out * .55 + d * .65 + np.array([0, -.25 + .35 * inner, 0]); f /= np.linalg.norm(f); side = np.cross(f, (0, 1, 0)); side /= np.linalg.norm(side); up = np.cross(side, f); droop = r.uniform(.25, .55); fold = r.uniform(.16, .3)
        nu, nv = 4, 5; V, K = [], []
        for v in range(nv + 1):
            s = v / nv; ww = wide * (math.sin(math.pi * min(s * 1.06 + .04, 1) ** .72) ** .8 if v < nv else .0) + .004
            for u in range(nu + 1): e = u / nu * 2 - 1; V.append(q[-1] + f * size * s + side * ww * e + up * (-droop * size * s * s + fold * ww * abs(e) * 1.2 + .012 * math.sin(s * 17 + i) * abs(e))); K.append((s, u / nu, 0))
        F = [[v * 5 + u, v * 5 + u + 1, (v + 1) * 5 + u + 1, (v + 1) * 5 + u] for v in range(nv) for u in range(nu)]; U = [[(K[c][1] * wide * 2, K[c][0] * size) for c in fc] for fc in F]
        p.dens = 1.; p.add(V, F, 'leaf', g, None, K, at, u=U); p.dens = .5; p.add(np.array(V) - np.array([up * (.007 if 0 < q_ % 5 < 4 and q_ < nv * 5 else 0) for q_ in range(len(V))]), [fc[::-1] for fc in F], 'leaf', tuple(np.array(g) * .8), None, K, at, u=[u_[::-1] for u_ in U]); p.dens = 1.
    return p

# ── the front door ──────────────────────────────────────────────────────────
DW, DT, TH = 3.6, 7.9, .24
SILL = C(8.5, 0, -11)
ROWS = ((.78, 2.40), (2.98, 4.70), (5.22, 7.36))
def door():
    hinge = SILL @ C(DW / 2, 0, -.32); p = Piece('FrontDoor', hinge=[round(float(v), 4) for v in hinge[:3, 3]], axis=[0, 1, 0])
    xl, xr, y0, y1 = -DW + .04, -.04, .03, DT - .03; st, mid = .56, .34; cx = (xl + xr) / 2; px = [(xl + st, cx - mid / 2), (cx + mid / 2, xr - st)]; f = TH / 2
    for s in (1, -1):
        m = C() if s > 0 else C(cx, 0, 0) @ A(0, math.pi, 0) @ C(-cx, 0, 0); D = 1. if s > 0 else .24; p.dens = D
        z = lambda *a: C(*a[:2], f - .02)
        b = lambda x0, x1, ya, yb, g, k=0.: p.box((x1 - x0, yb - ya, .04), m @ C((x0 + x1) / 2, (ya + yb) / 2, f - .02), 'door', RED, .007, g, '-z', (k, 0, 0))
        b(xl, xl + st, y0, y1, 'y', .3); b(xr - st, xr, y0, y1, 'y')
        ys = [y0] + [v for r in ROWS for v in r] + [y1]
        for i in range(0, 8, 2): b(xl + st, xr - st, ys[i], ys[i + 1], 'x', .5 if i == 0 else 0)
        for lo, hi in ROWS:
            b(cx - mid / 2, cx + mid / 2, lo, hi, 'y')
            for x0, x1 in px:
                hw, hh = (x1 - x0) / 2, (hi - lo) / 2
                p.rects([(hw, hh, f - .007), (hw - .012, hh - .012, f - .012), (hw - .03, hh - .03, f - .016), (hw - .058, hh - .058, f - .048), (hw - .07, hh - .07, f - .072), (hw - .10, hh - .10, f - .074), (hw - .20, hh - .20, f - .030), (hw - .212, hh - .212, f - .022)], m @ C((x0 + x1) / 2, (lo + hi) / 2, 0), 'door', RED2 if s > 0 else RED2, fill=('door', RED2, 'y'))
    # its edges: the lock's side is seen when it stands open
    p.dens = .6; p.box((.02, y1 - y0, TH - .04), C(xl + .01, (y0 + y1) / 2, 0), 'door', RED, .004, 'y', '+x', (.7, 0, 0)); p.box((.02, y1 - y0, TH - .04), C(xr - .01, (y0 + y1) / 2, 0), 'door', RED, .004, 'y', '-x', (.4, 0, 0)); p.box((xr - xl, .02, TH - .04), C(cx, y1 - .01, 0), 'door', RED, .004, 'x', '-y'); p.dens = 1.4
    p.box((.02, .36, .13), C(xl - .003, 3.35, 0), 'brass', BRASS, .008, 'y', '+x', (.6, 0, 0)); p.box((.09, .09, .06), C(xl - .035, 3.35, 0), 'brass', BRASS, .015, 'y', '+x', (.9, 0, 0))
    # a brass rail at the foot, bent where a boot has caught it, and a strip that drags on the sill
    e = -DW + .36
    p.dens = .8; p.run([(-.02, .0), (-.02, .03), (.0, .05), (.05, .055), (.08, .03), (.085, 0)], xl + .02, xr - .02, C(0, .06, f), 'brass', rgb(166, 126, 58), (True, True), k=(.0, 0, 0), cuts=1)
    # knob: a long plate with a keyhole, a turned neck, a big round grip bright from hands
    p.dens = 2.; q = C(e, 3.35, f); hw, hh = .16, .46
    L = [(-hw, -hh + .06)] + arc((0, -hh + .06), .12, math.pi * 1.0, math.tau, 8) + [(hw, -hh + .06), (hw, hh - .06)] + arc((0, hh - .06), .12, 0, math.pi, 8) + [(-hw, hh - .06)]
    p.slab(L, -.003, .034, q @ C(0, -.10, 0), 'brass', BRASS, .014, grain='y', k=(.35, 0, 0)); [slot_screw(p, q @ C(0, -.10 + y, .032), .028, y * 5) for y in (-.47, .47)]
    p.dens = 2.; p.slab(arc((0, .0), .034, -.9, math.pi + .9, 8) + [(-.026, -.10), (.026, -.10)], -.001, .036, q @ C(0, -.33, 0), 'dark', rgb(14, 10, 8), 0, grain='y')
    p.lathe([(.125, .03), (.125, .05), (.10, .068), (.062, .075), (.052, .10), (.052, .17), (.07, .19), (.11, .205), (.155, .235), (.182, .28), (.186, .325), (.17, .37), (.135, .405), (.085, .422), (.075, .417), (0, .425)], q @ A(WALL, 0, 0), 'brass', BRASS, 22, (1.25, 0, 0))
    # the bolt above it, with a turn like a butterfly
    q = C(e, 4.15, f); p.lathe([(.185, -.003), (.185, .03), (.165, .046), (.12, .052), (.11, .07), (.07, .076), (0, .078)], q @ A(WALL, 0, 0), 'brass', BRASS, 20, (.4, 0, 0))
    p.slab([(-.165, -.036), (-.08, -.03), (0, -.05), (.08, -.03), (.165, -.036), (.182, 0), (.165, .036), (.08, .03), (0, .05), (-.08, .03), (-.165, .036), (-.182, 0)], .06, .15, q @ A(0, 0, .0), 'brass', BRASS, .014, k=(1.1, 0, 0))
    # the letter slot: a flap in a frame, never quite shut
    q = C(cx, 2.69, f); p.dens = 1.5; p.rects([(.70, .185, -.002), (.70, .185, .022), (.688, .173, .034), (.62, .122, .034), (.608, .11, .024), (.608, .11, .004)], q, 'brass', BRASS, k=(.2, 0, 0)); p.box((1.2, .20, .026), q @ C(0, -.002, .034) @ A(-.12, 0, 0) @ C(0, 0, .0), 'brass', BRASS, .010, 'x', '-z', (.7, 0, 0)); p.tube([(-.57, .096, .035), (.57, .096, .035)], .018, 'brass', BRASS, 6, q, True, (.1, 0, 0)); [slot_screw(p, q @ C(x, 0, .033), .026, x) for x in (-.654, .654)]
    # what one looks out through, with its little cover pushed aside
    q = C(cx, 5.35, f); p.lathe([(.082, -.003), (.082, .022), (.07, .034), (.046, .036), (.042, .026)], q @ A(WALL, 0, 0), 'brass', BRASS, 16, (.4, 0, 0)); p.lathe([(.043, .024), (.03, .032), (0, .036)], q @ A(WALL, 0, 0), 'glazed', rgb(24, 32, 40), 12); p.lathe([(.055, .036), (.055, .046), (.03, .052), (0, .053)], q @ C(.07, .082, 0) @ A(WALL, 0, 0), 'brass', BRASS, 12, (.8, 0, 0), close=(False, False))
    # the track the chain hangs in
    q = C(e + .3, 4.95, f); p.dens = 1.5; p.rects([(.38, .092, -.003), (.38, .092, .05), (.366, .078, .064), (.30, .026, .064), (.30, .026, .02)], q, 'brass', BRASS, fill=('dark', rgb(20, 14, 10), 'x'), k=(.45, 0, 0)); [slot_screw(p, q @ C(x, 0, .062), .024, x * 9) for x in (-.335, .335)]
    p.lathe([(.05, .02), (.05, .085), (.034, .10), (0, .104)], q @ C(-.04, 0, 0) @ A(WALL, 0, 0), 'brass', BRASS, 10, (.9, 0, 0))
    # three hinges, their knuckles in the room
    p.dens = 1.
    for y in (.95, 3.95, 6.95):
        p.box((.13, .52, .012), C(xr - .06, y, f + .002), 'brass', rgb(160, 122, 56), .004, 'y', '-z', (.0, 0, 0)); p.lathe([(0, -.32), (.026, -.305), (.034, -.285), (.024, -.27), (.046, -.262), (.046, -.09), (.041, -.087), (.046, -.084), (.046, .084), (.041, .087), (.046, .09), (.046, .262), (.024, .27), (.034, .285), (.026, .305), (0, .32)], C(-.012, y, f + .03), 'brass', rgb(170, 130, 58), 9, (.1, 0, 0))
        [slot_screw(p, C(xr - .075, y + d, f + .007), .02, d * 8) for d in (-.18, 0, .18)]
    # outside, plain: a knob and a knocker's shadow is enough
    p.dens = .5; q = C(e, 3.35, -f) @ A(0, math.pi, 0); p.lathe([(.17, -.002), (.17, .03), (.06, .06), (.05, .16), (.12, .2), (.18, .28), (.17, .36), (.09, .41), (0, .42)], q @ A(WALL, 0, 0), 'brass', BRASS, 14, (.6, 0, 0))
    p.V = [v @ hinge[:3, :3].T + hinge[:3, 3] for v in p.V]
    return p

def link():
    """One link of the chain, lying along X, in its own frame: 0.23 long, so that each reaches into the next."""
    p = Piece('ChainLink', frame='own'); P = [(x, y, 0) for x, y in arc((.062, 0), .042, -WALL, WALL, 5) + arc((-.062, 0), .042, WALL, 3 * WALL, 5)]; P.append(P[0]); p.dens = 1.2
    p.tube(P, .0175, 'brass', BRASS, 6, None, False, (.5, 0, 0), up=(0, 0, 1)); return p

def casing():
    p = Piece('DoorCasing'); w, m = DW / 2, SILL
    for s in (-1, 1):
        p.dens = 1.75 if s < 0 else .8; q = m @ C(s * w, 0, 0) @ (A(0, 0, -WALL) if s > 0 else A(0, 0, WALL)); a, b = (.72, DT) if s < 0 else (-DT, -.72)
        p.run(bezel(.42, .2), a, b, q, 'marked' if s < 0 else 'white', TRIM, k=(.3, .35, 0))
        p.box((.46, .72, .25), m @ C(s * (w + .215), .36, .125), 'white', TRIM, .025, 'y', '-z -y', (.75, .8, 0)); rosette(p, (s * (w + .215), DT + .23, 0), .46, m)
        # the lining, with the stop the door shuts against
        p.dens = .42; p.run([(0, -.002), (.0, -.44), (-.07, -.45), (-.07, -.56), (0, -.57), (0, -1.02)][::-1] if s < 0 else [(0, -.002), (.0, -.44), (.07, -.45), (.07, -.56), (0, -.57), (0, -1.02)], 0, DT, m @ C(s * (w - .012), 0, 0) @ A(0, 0, WALL) @ C(0, 0, 0), 'white', TRIM, k=(.35, .6, 0))
    p.dens = .6; p.run(bezel(.44, .2), -w, w, m @ C(0, DT, 0), 'white', TRIM, k=(.0, .3, 0)); p.run([(0, .20), (.02, .25), (.05, .27), (.07, .33), (.10, .37), (.15, .38), (.165, .36)], -w - .62, w + .62, m @ C(0, DT + .43, 0), 'white', TRIM, (True, True), k=(.1, .4, 0))
    p.dens = .5; p.run([(0, -.002), (.0, -.44), (-.07, -.45), (-.07, -.56), (0, -.57), (0, -1.02)][::-1], -w, w, m @ C(0, DT - .012, 0), 'white', TRIM, k=(.1, .6, 0))
    # an oak sill worn hollow by feet, with a brass strip let into it
    p.dens = .9; p.sheet(lambda u, v: ((u - .5) * DW, .1 - .028 * math.sin(math.pi * u) ** 2 - (.045 if v in (0, 1) else 0), .06 - v * 1.12), 8, 4, m, 'wood', rgb(134, 100, 66), size=(DW, 1.12), k=(1., 0, 0)); p.add([(-w, .0, .062), (w, 0, .062), (w, .056, .06), (0, .028, .06), (-w, .056, .06)], [[0, 1, 2, 3, 4]], 'wood', rgb(120, 88, 58), at=m)
    p.dens = 1.; p.run([(-.0, -.075), (.012, -.06), (.02, 0), (.012, .06), (0, .075)][::-1], -w, w, m @ C(0, .078, -.32) @ A(0, 0, 0), 'brass', rgb(172, 132, 62), k=(.8, 0, 0))
    # the chain's plate, the bolt's plate
    p.dens = 1.5; q = m @ C(-w - .3, 5, .10); p.box((.2, .4, .055), q @ C(0, 0, .022), 'brass', BRASS, .016, 'y', '-z', (.4, 0, 0)); p.tube([(-.055, 0, .04), (-.05, 0, .10), (0, 0, .125), (.05, 0, .10), (.055, 0, .04)], .018, 'brass', BRASS, 6, q, False, (.8, 0, 0)); [slot_screw(p, q @ C(0, y, .049), .026, y * 9) for y in (-.14, .14)]
    p.dens = .9
    for y, h in ((4.15, .5), (3.35, .5)): p.box((.012, h, .15), m @ C(-w + .005, y, -.30), 'brass', BRASS, .004, 'y', '-x', (.5, 0, 0)); p.box((.014, .16, .08), m @ C(-w + .006, y, -.30), 'dark', rgb(16, 12, 10), .002, 'y', '-x')
    # keys: a little painted board the shape of a house, three hooks, two bunches
    q = m @ C(2.66, 4.72, 0); p.dens = 1.5; p.slab([(-.30, -.16), (.30, -.16), (.30, .12), (0, .36), (-.30, .12)], 0, .05, q, 'wood', rgb(150, 104, 62), .012, k=(.4, 0, 0)); p.slab([(-.05, -.06), (.05, -.06), (.05, .06), (0, .11), (-.05, .06)], .048, .056, q @ C(0, .12, 0), 'plastic', rgb(172, 62, 48), .003)
    for i, x in enumerate((-.18, .02, .2)):
        p.tube([(x, -.07, .05), (x, -.09, .10), (x, -.12, .105), (x, -.13, .085)][:4], .014, 'brass', BRASS, 6, q, True, (.6, 0, 0))
        if i == 1: continue
        ring = [(x + .045 * math.cos(a), -.155 + .045 * math.sin(a), .095) for a in np.linspace(0, math.tau, 11)]; p.tube(ring, .008, 'steel', rgb(170, 172, 176), 5, q, False)
        for j, (tn, c) in enumerate(((-.22, rgb(182, 150, 78)), (.16, rgb(170, 172, 178)))): z = q @ C(x, -.19, .082 + j * .02) @ A(0, 0, tn + i * .1); p.slab(arc((0, -.05), .045, -.95, math.pi + .95, 8) + [(-.018, -.30), (.0, -.32), (.018, -.30)], -.006, .006, z, 'steel', c, .003, True, 'y', (.6, 0, 0))
        if i == 2: p.box((.07, .16, .03), q @ C(x + .06, -.33, .075) @ A(0, 0, .35), 'plastic', rgb(206, 150, 54), .012, 'y')
    return p

# ── over the table ──────────────────────────────────────────────────────────
BULB = C(0, 7.6, -1)
def pendant():
    p = Piece('Pendant'); at = BULB; top = 2.4; n = 34
    # the rose at the ceiling: turned, painted with it once, two screws, a neck the cord comes out of
    p.dens = .55; p.lathe([(.045, 2.12), (.075, 2.125), (.085, 2.15), (.075, 2.175), (.09, 2.20), (.17, 2.215), (.26, 2.245), (.335, 2.285), (.37, 2.32), (.375, 2.335), (.41, 2.342), (.43, 2.36), (.435, 2.385), (.435, top + .003)], at, 'brass', rgb(176, 136, 66), 28, (.15, 0, 0)); [p.lathe([(.032, 0), (.026, .014), (0, .018)], at @ C(x, 2.262, 0) @ A(0, 0, 0) @ A(math.pi, 0, 0), 'oldbrass', BRASS, 8, (.4, 0, 0)) for x in (-.25, .25)]
    # two cotton cords laid round one another
    y0, y1 = .985, 2.14; p.dens = 3.6
    for ph in (0, math.pi):
        P = []
        for i in range(n + 1): f = i / n; y = y0 + (y1 - y0) * f; a = ph + y * 11.5 + .35 * math.sin(y * 3); r = .034 * min(1, .55 + f * 9, .55 + (1 - f) * 9); P.append((r * math.cos(a), y, r * math.sin(a)))
        p.tube(P, .036, 'cord', rgb(74, 48, 34), 7, at, False)
    # the socket, from its cap down to the mouth
    p.dens = 6.2; seg = 28; cap = [(.050, 1.03), (.066, 1.028), (.074, 1.012), (.074, .972), (.066, .958), (.070, .945), (.074, .935), (.078, .915), (.082, .892), (.10, .872), (.135, .852), (.160, .826), (.170, .795), (.172, .772), (.1765, .766), (.1765, .752), (.171, .746)]
    p.lathe(cap[::-1], at, 'oldbrass', BRASS, seg, (.38, 0, 0)); body = [(.166, .748), (.166, .620)]
    for i in range(3): y = .612 - i * .030; body += [(.166, y), (.1745, y - .008), (.1745, y - .016), (.166, y - .024)]
    body += [(.166, .505), (.166, .455), (.172, .445), (.186, .432), (.192, .418), (.192, .402), (.186, .392), (.174, .390), (.166, .40), (.160, .44)]; p.lathe(body[::-1], at, 'oldbrass', BRASS, seg, (.30, 0, 0))
    # inside its mouth: the thread of the bulb, and a ring of dark card
    p.dens = 2.; p.lathe([(.158, .43), (.142, .40), (.142, .39), (.148, .382), (.142, .374), (.148, .366), (.142, .358), (.13, .345), (.10, .335), (0, .33)][::-1], at, 'steel', rgb(150, 132, 98), 20, (0, 0, 0))
    # the glass foot inside the globe, that the wires are melted into
    p.lathe([(.0, .150), (.030, .152), (.050, .168), (.052, .19), (.040, .215), (.046, .26), (.066, .31), (.088, .345)], at, 'glazed', rgb(206, 196, 176), 14)
    # the switch: a boss at the side with a flat key, and the seam the shell is pressed together at
    q = at @ C(.150, .685, 0) @ A(0, 0, -WALL); p.dens = 4.6; p.lathe([(.052, .0), (.052, .026), (.046, .034), (.030, .036), (.024, .042), (.022, .075), (.030, .082), (.030, .092)], q, 'oldbrass', BRASS, 18, (.6, 0, 0))
    key = q @ C(0, .155, 0) @ A(0, .55, 0) @ C(0, 0, -.0); p.slab([(-.024, -.07), (.024, -.07), (.030, -.05), (.048, -.032), (.066, -.012), (.075, .014), (.072, .040), (.056, .058), (.034, .062), (.012, .056), (0, .052), (-.012, .056), (-.034, .062), (-.056, .058), (-.072, .040), (-.075, .014), (-.066, -.012), (-.048, -.032), (-.030, -.05)], -.013, .013, key, 'oldbrass', BRASS, .006, True, 'x', (1.2, 0, 0))
    p.dens = 4.; q = at @ A(0, 2.2, 0); p.box((.012, .125, .024), q @ C(.168, .685, 0), 'oldbrass', BRASS, .004, 'y', '-x', (.2, 0, 0)); [slot_screw(p, q @ A(0, .0, 0) @ C(.171, y, 0) @ A(0, WALL, 0) @ A(0, 0, 0), .012, .5) for y in (.655, .715)]
    return p

# ── the clock, the calendar ─────────────────────────────────────────────────
LEFT = C(-13, 0, 0) @ A(0, math.pi / 2, 0)
def clock():
    p = Piece('Clock'); q = LEFT @ C(-5.2, 7, 0) @ A(WALL, 0, 0); wd = rgb(92, 56, 34); p.dens = .8
    p.lathe([(.80, 0), (.86, .02), (.88, .06), (.875, .10), (.855, .125), (.86, .14), (.85, .175), (.82, .205), (.785, .215), (.762, .205)], q, 'wood', wd, 36, (.4, 0, 0), round_=True); p.dens = 1.2; p.lathe([(.765, .200), (.765, .222), (.752, .232), (.738, .224), (.733, .19)], q, 'brass', BRASS, 36, (.6, 0, 0)); p.dens = 2.2
    m = LEFT @ C(-5.2, 7, .192); n = 24; V = [(math.cos(a) * .737, math.sin(a) * .737, 0) for a in np.arange(n) / n * math.tau]; p.add(V, [list(range(n))], 'pic_clock', (1, 1, 1), at=m, uv=[[(.5 + math.cos(a) / 2, .5 + math.sin(a) / 2) for a in np.arange(n) / n * math.tau]], jitter=0)
    p.dens = 1.; p.lathe([(.05, .0), (.05, .012), (.03, .018), (0, .019)], q @ C(0, .19, 0), 'brass', BRASS, 12, (.6, 0, 0)); return p

def calendar():
    p = Piece('Calendar'); q = C(5.1, 6.5, -11); w, h = 1.15, 1.6; p.dens = .4; back = rgb(214, 204, 180)
    # a few leaves of the year behind, then the one of this month, lifting from the wall at its lower corner
    f = lambda k, z: (lambda u, v: ((u - .5) * w, (v - .5) * h, z + k * (.15 * max(0, u - .35) ** 2 * (1 - v) ** 2 * 3 + .035 * (1 - v) ** 2)))
    p.sheet(f(.35, .004), 8, 8, q @ C(.012, -.014, 0), 'paper', back, size=(w, h)); p.sheet(f(.6, .011), 8, 8, q @ C(-.008, -.008, 0), 'paper', rgb(230, 222, 200), size=(w, h)); p.dens = 2.; p.sheet(f(1., .034), 8, 8, q, 'pic_calendar', (1, 1, 1), size=(w, h), jitter=0)
    p.dens = .35; p.sheet(lambda u, v: (lambda a: (-a[0], a[1], a[2] - .002))(f(1., .032)(1 - u, v)) if False else f(1., .020)(1 - u, v), 8, 8, q, 'paper', back, size=(w, h))
    # wire through the top, and the nail it hangs by
    p.dens = .8; [p.tube([(x, h / 2 - .035, .036), (x, h / 2 - .01, .058), (x, h / 2 + .022, .05), (x, h / 2 + .026, .02), (x, h / 2 + .0, .004)], .0095, 'steel', rgb(150, 150, 152), 5, q, False) for x in np.linspace(-w / 2 + .06, w / 2 - .06, 15)]
    p.tube([(-.17, h / 2 + .012, .03), (-.10, h / 2 + .05, .03), (0, h / 2 + .10, .035), (.10, h / 2 + .05, .03), (.17, h / 2 + .012, .03)], .0095, 'steel', rgb(150, 150, 152), 5, q, False); p.tube([(0, h / 2 + .10, -.0), (0, h / 2 + .105, .07)], .013, 'steel', rgb(120, 116, 112), 6, q); p.lathe([(.034, 0), (.034, .008), (0, .012)], q @ C(0, h / 2 + .106, .07) @ A(WALL, 0, 0), 'steel', rgb(140, 136, 130), 9)
    return p
ALL = [door, casing, link, pendant]
WEIGHT = dict(WindowFrame=1., WindowSash=1.05, Plant=1., FrontDoor=1.6, DoorCasing=1.15, ChainLink=1.6, Pendant=1.15)
