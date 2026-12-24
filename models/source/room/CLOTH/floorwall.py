"""floorwall.py: the rug, the door mat, the curtains on their rod."""
import numpy as np, soft as so
from soft import S, bump, PI, Frame, noise
from make import Grid
from stuff import *

# ── the rug: 15.6 by 9.6 about (0, -2.2), as thick as a thumb ────────────────
def rug():
    p = 'LR_Rug'; C0 = (0., -2.2); x, z = np.meshgrid(np.linspace(-7.8, 7.8, 157), np.linspace(4.8, -4.8, 97)); e = np.minimum(7.8 - np.abs(x), 4.8 - np.abs(z)); y = .088 * np.sqrt(1 - np.clip(1 - e / .09, 0, 1) ** 2) + .004
    P0 = np.stack([x, 0 * x, z], -1); y = y + (.012 * (noise(P0, .35, 3) + 1) + .035 * bump(x - .5 * z, 5.9, .45) * S(z, 4.3, 2.5) * S(z, -1., 1.) + .05 * bump(z + .15 * x, -4.4, .28) * bump(x, -2.6, 1.8)) * S(e, 0, .4)   # it has crept a little under all those feet
    c = np.clip((-x - z * 1.0 - 10.6) / 2., 0, 1); y = y + .22 * c ** 2; x2 = x + .06 * so.line(z, .3, 7) * S(np.abs(x), 6, 7.8); z2 = z + .05 * so.line(x, .25, 8) * S(np.abs(z), 3.5, 4.8) ; P = np.stack([x2 + C0[0], y, z2 + C0[1]], -1); P = facing(P, (0, 1, 0)); g = [Grid(p, 'Rug', P, [0, 2, 8, 20, 34, 48, 62, 76, 88, 94, 96], [0, 2, 10, 24, 40, 56, 78, 100, 116, 132, 146, 154, 156], 'rug', dens=1., soft=(1, 1), size=(15.6, 9.6), info=dict(rx=x if P[0, 0, 0] < 0 else x[:, ::-1], rz=z))]
    rng = np.random.default_rng(8); k = 0
    for side in (-1, 1):
        for i in range(27):
            t = -4.62 + i * 9.24 / 26; j = np.argmin(np.abs(z[:, 0] - t)); q = P[j, 0 if (P[0, 0, 0] < 0) == (side < 0) else -1]; long = .36 * rng.uniform(.85, 1.15); w = rng.normal(0, .22); a = np.linspace(0, PI, 9); L = np.linspace(0, 1, 7); d = np.array([side * np.cos(w), 0, np.sin(w)]); sd = np.array([-d[2], 0, d[0]]); base = np.array([q[0] - side * .03, 0, q[2]]); lift = max(q[1] - .02, 0); T = np.stack([base + d * long * l + sd * (.05 * np.sin(l * 4 + i) * l) + np.array([0, lift * (1 - l) ** 2, 0]) + (sd * np.cos(a)[:, None] * wd + np.array([0, 1., 0]) * np.sin(a)[:, None] * hh) for l, wd, hh in zip(L, .075 * np.array([.9, .75, .55, .95, 1.1, 1.0, .75]), .055 * np.array([1, .95, .8, 1, .9, .7, .35]))]); T = facing(T, (0, 1, 0)); g.append(Grid(p, 'Fringe%d' % k, T, [0, 2, 6], 4, 'rug_fringe', dens=1.2, twin='Fringe0' if k else None, soft=0, size=(.22, .36))); k += 1
    return g

def mat():
    p = 'LR_DoorMat'; x, z = np.meshgrid(np.linspace(-1.7, 1.7, 90), np.linspace(.95, -.95, 52)); e = np.minimum(1.7 - np.abs(x), .95 - np.abs(z)); y = .10 * np.sqrt(1 - np.clip(1 - e / .05, 0, 1) ** 2) + .002 + .05 * np.clip((x - z - 2.0) / .65, 0, 1) ** 2 - .014 * bump(x, 0, .9) * bump(z, 0, .6); P = Frame((8.5, 0, -9.65), (0, .03, 0))(np.stack([x, y, z], -1)); P = facing(P, (0, 1, 0)); return [Grid(p, 'Mat', P, [0, 2, 10, 25, 41, 49, 51], [0, 2, 14, 30, 45, 59, 75, 87, 89], 'mat', dens=1.15, soft=(.7, .7), info=dict(rx=x if P[0, 0, 0] < 8.5 else x[:, ::-1], rz=z))]

# ── the curtains ─────────────────────────────────────────────────────────────
#  in the window's own frame: a along the wall to the TV, y up from the floor, d into the room
ROD, DEEP, TOPY, HEM = 8.02, .62, 7.93, .80
def W(a, y, d): return np.stack([-13 + d, y, -2.5 - a], -1)
def curtain(piece, side, wind, first, seed=1, k=1.):
    """side -1: by the couch, over the sash that opens. wind 0: it hangs; more: how far the wind pushes it into the room."""
    H, Wd = 120, 260; PLEATS = 7; s, l = np.meshgrid(np.linspace(0, 1, Wd), np.linspace(0, 1, H)); near = 1 - s; long = TOPY - HEM; ph = 2 * PI * PLEATS * s
    # s = 0 is the edge at the middle of the window. Folds wander on their way down, and two of them run together
    m = noise(np.stack([s * 2.6, l * 1.1, 0 * s], -1), 1., 20 + seed, 2); down = S(l, .02, .5); ph = ph + (1.5 * m * down + .5 * np.sin(2 * PI * s * 2 + 1) * down)
    amp = (.125 + .075 * S(l, 0, .35) + .035 * so.line(s * PLEATS, .9, 3 + seed) * down); k_ = .014 + .008 * down; full = S(l, .15, .9) * min(wind, 1); amp = amp * (1 - .50 * full * (.4 + .6 * near)); wide = 2.02 + .16 * S(l, .1, 1) * 1 + .55 * full; inner = 3.08 - .05 * S(l, .1, 1) - (.62 * full) * 1
    a = inner + wide * s + k_ * np.sin(2 * ph) * (1 - .6 * full); d = amp * np.sin(ph) + .018 * np.sin(2 * ph + .7)
    # the weight of it: pinched at the head, over the sill, then plumb
    base = DEEP + .33 * S(l, .42, .78) + .03 * noise(np.stack([s * 1.4, l * 1.7, 0 * s], -1), 1., 5 + seed)
    if wind:
        th = wind * (.14 + .60 * near ** .8) * S(l, .03, .42) * (1 - .55 * S(l, .72, 1.02)) + wind * (.26 * np.sin(l * 6.4 - 2.4 * s - .4) * S(l, .25, .6) * (.35 + .65 * near)) + wind * .09 * np.sin(l * 13 + s * 5) * S(l, .4, .8); dl = long / (H - 1); out = np.cumsum(np.sin(th), 0) * dl; fall = np.cumsum(np.cos(th), 0) * dl; out -= out[:1]; fall -= fall[:1]; base = np.maximum(DEEP + out * 1.0, base * (1 - full) + full * DEEP); y = TOPY - fall; n_a = np.gradient(base, axis=1) / np.gradient(a.mean(0))[None]; a = a - .5 * d * np.clip(n_a, -1, 1) * full; d = d * np.cos(th) ; y = y + d * np.sin(th) * 0
    else: y = TOPY - long * l
    y = y + .035 * S(l, .9, 1) * np.sin(ph * .5 + 1) + .02 * so.line(s, 3, 6) * S(l, .8, 1); P = W(side * a, y, base + d); P = facing(P, (1, 0, 0)); fl = np.abs(P[0, 0] - W(side * a[:1, :1], y[:1, :1], (base + d)[:1, :1])[0, 0]).sum() > 1e-6; P = so.folds(P, .03, .05, .035 * S(l, .02, .2) * S(l, 1., .97), .02, seed=seed + 60, step=.16, spare=.5, hold=(1, 1, 0, 0))
    # as many columns as a fold needs to stay round: six to each
    c = np.unique(np.round(np.linspace(0, 1, PLEATS * 8 + 1) * (Wd - 1)).astype(int)); r = [0, 6, 22, 42, 62, 82, 102, 119] if not wind else [0, 7, 18, 29, 40, 51, 63, 76, 90, 105, 119] if wind > .8 else [0, 7, 21, 35, 49, 64, 82, 101, 119]; nm = piece[3:]; same = first is not None; un = (5.6, 7.1); flipped = P[0, 0, 2] != W(side * a, y, base + d)[0, 0, 2]
    # every curtain is the same cloth: the first one is painted, the others are cut from it. The columns run the way that looks into the room, so the other side's is that cloth in a mirror
    g = []; Q = P
    if same and first[1] != (P[0, 0, 2] < P[0, -1, 2]) ^ False and False: pass
    order = s[0, 0] < s[0, -1]; edge_first = np.abs(P[0, 0] - W(side * a, y, base + d)[0, 0]).sum() < .2   # column 0 is the edge at the middle of the window
    if same and first[1] != edge_first: Q = P[:, ::-1]; mir = True
    else: mir = False
    G0 = Grid(piece, nm + 'Front', Q, r, c, 'curtain', dens=k, twin=first[0] if same else None, mirror=mir, soft=(1.5, .9), size=un); g.append(G0); N = G0.M if not mir else G0.M; B = G0.Q - (-1 if False else 1) * N * .045; gb = Grid(piece, nm + 'Rear', B, r, c, 'curtain', dens=k, twin=first[0] if same else nm + 'Front', mirror=not mir, soft=0, size=un); gb.N, gb.M = -N, -N; g.append(gb)
    for i, (F0, B0, look_, pick) in enumerate(((G0.Q[:, 0], B[:, 0], 'curtain_edge', r), (G0.Q[:, -1], B[:, -1], 'curtain_edge', r), (G0.Q[-1], B[-1], 'curtain_edge', c), (G0.Q[0], B[0], 'curtain_edge', c))):
        T = np.stack([F0, B0]); q = G0.Q; want = (q[:, 0] - q[:, 2], q[:, -1] - q[:, -3], q[-1] - q[-3], q[0] - q[2])[i]; T = T if (so.normals(T)[0] * want).sum() > 0 else T[:, ::-1]; pk = pick if np.allclose(T[0, 0], F0[0]) else sorted(len(F0) - 1 - np.array(pick)); g.append(Grid(piece, nm + 'Edge%d' % i, T, 2, pk, look_, dens=.3, twin=first[2] if same else ('%sEdge0' % nm if i else None), soft=0, size=(5., .10)))
    # rings, one to each fold that comes forward
    pin = [W(np.array(side * (3.08 + 2.02 * (i + .5) / 6)), np.array(ROD - .015), np.array(DEEP)) for i in range(6)]
    for i, q in enumerate(pin):
        w = np.linspace(0, 2 * PI, 33); R = .135; L = np.stack([q[0] + R * np.sin(w), q[1] - .03 + R * np.cos(w), np.full(33, q[2]) + .03 * np.sin(i * 2.1) * np.cos(w)], 1); T = so.tube(L, .032, 8, up=(0, 0, 1), closed=True); T = outward_ring(T, L); g.append(Grid(piece, nm + 'Ring%d' % i, T, 4, 8, 'brass', dens=.8, twin=first[3] if same else (nm + 'Ring0' if i else None), soft=0, size=(.85, .2)))
    return g, (nm + 'Front', edge_first, nm + 'Edge0', nm + 'Ring0')
def outward_ring(T, L):
    n = so.normals(T); return T if (n * (T - L[None])).sum() > 0 else T[::-1]
def rod(piece, tw=None):
    g = []; L = W(np.linspace(-5.2, 5.2, 9), np.full(9, ROD) - .02 * np.cos(np.linspace(-1.4, 1.4, 9)), np.full(9, DEEP)); T = so.tube(L, .07, 12, up=(0, 1, 0)); T = outward_ring(T, L); nm = piece[3:]; g.append(Grid(piece, nm + 'Rod', T, 9, [0, 4, 8], 'brass', dens=.35, soft=0, twin=tw and tw + 'Rod'))
    for i, sg in enumerate((-1, 1)):
        prof = [(.07, 0), (.115, .03), (.09, .07), (.15, .14), (.175, .24), (.14, .36), (.05, .43), (.004, .445)]; F = Frame((-13 + DEEP, ROD, -2.5 - sg * 5.18), (-sg * PI / 2, 0, 0)); q = turned(piece, nm + 'Finial%d' % i, F, prof, 'brass', n=9, rows=[0, 3, 7, 11, 15, 19, 23], dens=.7, twin=(tw or nm) + 'Finial0' if (i or tw) else None); g.append(q)
        # the arm that holds it, and its plate on the wall
        L = so.path([(-12.99, ROD - .16, 0), (-12.75, ROD - .20, 0), (-12.45, ROD - .16, 0), (-13 + DEEP, ROD - .07, 0)], 12) + np.array([0, 0, -2.5 - sg * 4.75]); T = outward_ring(so.tube(L, .055, 8), L); g.append(Grid(piece, nm + 'Arm%d' % i, T, 6, 4, 'brass', dens=.5, soft=0, twin=(tw or nm) + 'Arm0' if (i or tw) else None)); q = turned(piece, nm + 'Plate%d' % i, Frame((-13, ROD - .16, -2.5 - sg * 4.75), (0, 0, -PI / 2)), [(.02, .06), (.13, .05), (.16, .0)], 'brass', n=8, rows=[0, 10, 23], dens=.6, twin=(tw or nm) + 'Plate0' if (i or tw) else None); g.append(q)
    return g
def curtains():
    g, first = curtain('LR_CurtainL', -1, 0, None, 1); g += rod('LR_CurtainL')
    for args in (('LR_CurtainR', 1, 0, first, 2), ('LR_CurtainLBlown', -1, 1., first, 1), ('LR_CurtainRBlown', 1, .5, first, 2)): g += curtain(*args)[0]
    return g + rod('LR_CurtainLBlown', 'CurtainL')
