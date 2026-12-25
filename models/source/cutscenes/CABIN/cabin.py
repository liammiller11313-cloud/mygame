"""HC_Cabin: floor, walls, ceiling, bulkhead. x right, y up, z aft; studs."""
from shapes import *
import json
L, W0 = 3.40, -3.51
CELLS = json.load(open(os.path.join(H, 'paint', 'cells.json')))
def cellquad(name, pic, key, at, w, h, mat, inset=0, **k):
    x, y, cw, ch = CELLS[pic][key]; u0, u1, v0, v1 = (x + inset) / 1024, (x + cw - inset) / 1024, 1 - (y + ch - inset) / 1024, 1 - (y + inset) / 1024
    return mesh(name, [(-w / 2, -h / 2, 0), (w / 2, -h / 2, 0), (w / 2, h / 2, 0), (-w / 2, h / 2, 0)], [(0, 1, 2, 3)], mat, at, uv=[[(u0, v0), (u1, v0), (u1, v1), (u0, v1)]], weighted=False, **k)

def build():
    o = []; P = lambda *a, **k: o.append(pad(*a, **k)); Q = lambda *a, **k: o.append(quad(*a, **k))
    # ── floor, in three pieces that meet in the plates' own joints ──
    fl = once('floor', floor); up = Y_
    Q('floor_door', X_, Z_, (-L, 3.5, W0), 3.1, 5.49, up, fl, 2, 3, weight=1.45); Q('floor_mid', X_, Z_, (-.3, 3.5, W0), 2.5, 5.49, up, fl, 1, 2, weight=1.); Q('floor_bench', X_, Z_, (2.2, 3.5, W0), 1.2, 5.49, up, fl, weight=.4)
    Q('floor_aft', X_, Z_, (-L, 3.5, 1.98), 6.8, 1.72, up, fl, 2, 1, weight=.75); Q('floor_under', X_, Z_, (-L, 3.5, 3.70), 6.8, 1.05, up, fl, weight=.35)
    # the sill's plate, amber once
    am = once('amber', paint, AMBER, .5, 1.25, 4, (150, 151, 147), .5, 3.45, rows=[('z', 'x', -3.30, .55)]); o.append(rbox('sill', (.21, .05, 5.30), C(-3.295, 3.497, -.85), am, .02, 2, off='yx', cuts=(0, 0, 3), weight=1.5))
    st = once('steel', paint, STEEL, .38, .5, 5, (178, 178, 172), 0)
    for i, (x, z) in enumerate(RINGS):
        a = i * 1.1; tw = {} if i == 0 else dict(twin='ring0'); lay = np.array([math.sin(a) * .10, .995, math.cos(a) * .10]); d = np.cross(lay, Y_); d = d / np.linalg.norm(d)
        o.append(ring('ring%d' % i, (x + .02 * math.cos(a), 3.507, z + .02 * math.sin(a)), .125, .027, lay, st, 9, 4, weight=1., **tw)); o.append(rbox('lug%d' % i, (.13, .05, .08), C(x + d[0] * .125, 3.50, z + d[2] * .125) @ R(0, math.atan2(-d[2], d[0]) + math.pi / 2, 0), st, .015, 1, off='y', weight=.8, **({} if i == 0 else dict(twin='lug0'))))
    # ── bulkhead ──
    low = once('low', paint, (66, 71, 53), .55, .8, 6, dirt=.75, rows=[('x', 'y', 4.80, .30), ('x', 'y', 3.66, .30)], seams=[('x', -1.68), ('x', 0), ('x', 1.68)], grease=.4)
    Q('bulk_low', X_, Y_, (-L, 3.5, W0), 6.8, 1.45, Z_, low, 2, 1, weight=1.05); hid = once('hid', paint, (44, 47, 37), .7, .4, 8); Q('bulk_hid', X_, Y_, (-L, 4.95, W0), 6.8, 4.32, Z_, hid, weight=.16)
    fr = [(-3.38, 3.3), (3.38, 3.3), (3.38, 8.7), (3.27, 9.08), (3.0, 9.33), (-3.0, 9.33), (-3.27, 9.08), (-3.38, 8.7)]; o.append(mesh('bulk_front', [(x, y, -3.62) for x, y in fr], [list(range(8))[::-1]], once('front', paint, (44, 48, 36), .65, .5, 9, seams=[('y', 6.4), ('x', 0)], rows=[('x', 'y', 6.55, .32)]), weighted=False, weight=.4)) 
    rail = once('rail', paint, OLIVE_DARK, .5, 1., 10, rows=[('x', 'y', 4.965, .42)]); o.append(rbox('bulk_rail', (6.76, .12, .10), C(0, 4.965, W0 + .045), rail, .03, 2, off='zxX', weight=.8))
    su, sv = 1.68, 2.02; qa = once('quiltA', quilt, 'xy', (1.70, 7.1), (su, sv), seed=2, dirt=.05); X0 = -3.36
    qs = once('quiltS', quilt, 'xy', (X0, 5.05), (su, sv), seed=5, stain=[(.80, .95, .36, (66, 44, 22), 1.), (1.12, .52, .13, (50, 42, 28), .9)], dirt=.7); qb = once('quiltT', quilt, 'xy', (X0 + su, 5.05), (su, sv), seed=8, dirt=.6, stain=[(1.25, .35, .2, (40, 40, 34), .8)])
    P('A', X_, Y_, Z_, (1.70 - .01, 7.1, W0), su, sv, qa, weight=.95)
    for c in range(4):
        for r in range(2):
            if (c, r) == (3, 1): continue
            org = (X0 + c * (su + .005) - .005, 5.05 + r * (sv + .03), W0); m, k = (qs, dict(weight=1.15)) if (c, r) == (0, 0) else ((qb, dict(weight=1.)) if (c, r) == (1, 0) else (qa, dict(twin='A'))); P('A%d%d' % (c, r), X_, Y_, Z_, org, su, sv, m, **k)
    # ── rear wall ──
    zr = 4.75; und = once('under', paint, (56, 60, 46), .6, .5, 12, dirt=.8, rows=[('x', 'y', 4.2, .34), ('z', 'y', 4.2, .34)]); Q('rear_low', X_, Y_, (-L, 3.5, zr), 6.8, 1.0, (0, 0, -1), und, weight=.55); Q('rear_hid', X_, Y_, (-L, 4.5, zr), 6.8, 4.77, (0, 0, -1), hid, weight=.16)
    for c in range(4): P('R%d' % c, X_, Y_, (0, 0, -1), (X0 + c * (su + .005) - .005, 7.03, zr), su, sv, qa, twin='A')
    # ── right wall: the window's hole z -2.05..0.35, y 6.9..8.15 ──
    n = (-1, 0, 0); Q('right_low', Z_, Y_, (L, 3.5, W0), 8.26, 1.0, n, und, 2, 1, weight=.6); Q('right_hidA', Z_, Y_, (L, 4.5, W0), 8.26, 2.4, n, hid, weight=.16); LP = True; Q('right_hidB', Z_, Y_, (L, 6.9, W0), 1.46, 2.07, n, hid, weight=.16); Q('right_hidC', Z_, Y_, (L, 6.9, .35), 4.40, 2.07, n, hid, weight=.16); Q('right_top', Z_, Y_, (L, 8.15, -2.05), 2.4, .82, n, hid, weight=.2)
    bu, bv = 1.44, 1.98; qw = once('quiltB', quilt, 'zy', (1.87, 6.98), (bu, bv), seed=11, dirt=.12); P('B', Z_, Y_, X_, (-L, 6.98, 1.87), bu, bv, qw, weight=.8); P('B1', Z_, Y_, X_, (-L, 6.98, 1.87 + bu + .003), bu, bv, qw, twin='B')
    for i, z in enumerate((-3.5, .41, .41 + bu + .003, .41 + 2 * bu + .006)): P('B%d' % (i + 2), Z_, Y_, n, (L, 6.98, z), bu, bv, qw, twin='B')
    for i in (0, 1): P('L%d' % i, Z_, Y_, n, (L, 4.92, 1.98 + i * 1.363), 1.36, 1.98, qw, twin='B')
    P('over', Z_, Y_, n, (L, 8.27, -1.94), 2.18, .69, once('quiltO', quilt, 'zy', (-1.94, 8.27), (2.18, .69), seed=12, dirt=0), nu=4, nv=2, weight=.6)
    wf = once('frame', paint, OLIVE_DARK, .5, 1., 14, rows=[('z', 'y', 8.21, .3), ('z', 'y', 6.84, .3), ('y', 'z', -2.11, .3), ('y', 'z', .41, .3)]); b = .12
    for i, (z, y, a, h) in enumerate(((-.85, 8.21, 2.64, b), (-.85, 6.84, 2.64, b), (-2.11, 7.525, b, 1.25), (.41, 7.525, b, 1.25))): o.append(rbox('win%d' % i, (.09, h, a), C(L - .035, y, z), wf, .03, 2, off='X', weight=.8))
    # ── left wall aft of the door, the strip over the door ──
    lw = once('left_low', paint, (66, 71, 53), .55, .8, 15, dirt=.7, rows=[('z', 'y', 6.86, .3), ('z', 'y', 4.6, .3), ('y', 'z', 2.02, .3)], seams=[('z', 3.3)]); Q('left_low', Z_, Y_, (-L, 3.5, 1.8), 2.95, 3.4, X_, lw, 1, 2, weight=.7); Q('left_hid', Z_, Y_, (-L, 6.9, 1.8), 2.95, 2.07, X_, hid, weight=.16); Q('left_head', Z_, Y_, (-L, 8.40, W0), 5.31, .57, X_, once('head', paint, (66, 71, 53), .55, .9, 16, rows=[('z', 'y', 8.87, .3)]), weight=.75)
    rb = once('rubber', plastic, (30, 30, 29), .7, .5, .4, 3, .4); o.append(ribbon('seal_top', [(-L + .035, 8.43, W0), (-L + .035, 8.43, 1.80)], Y_, .07, rb, .07, weight=.6)); o.append(ribbon('seal_aft', [(-L + .035, 3.52, 1.835), (-L + .035, 8.46, 1.835)], Z_, .07, rb, .07, weight=.6))
    # ── round corners up into the ceiling ──
    cv = once('cove', paint, (58, 62, 48), .6, .5, 17, rows=[('z', 'x', 3.33, .38), ('z', 'x', -3.33, .38)]); a = np.linspace(0, math.pi / 2, 5)
    for s in (-1, 1):
        G = np.array([[(s * (3.10 + .30 * math.cos(q)), 8.97 + .30 * math.sin(q), z) for q in a] for z in (W0, 0, 4.75)]); V, F = grid(G); q = V[F[0]]
        if np.cross(q[1] - q[0], q[2] - q[0])[0] * s > 0: F = [f[::-1] for f in F]
        o.append(mesh('cove%d' % s, V, F, cv, angle=180, weighted=False, weight=.5, **({} if s < 0 else dict(twin='cove-1'))))
    # ── ceiling ──
    Q('ceil', X_, Z_, (-3.1, 9.27, W0), 6.2, 8.26, (0, -1, 0), hid, weight=.16); qc = once('quiltC', quilt, 'xz', (.52, -.63), (2.55, 1.44), base=(70, 74, 60), seed=21, dirt=0)
    bays = [(-3.48, 1.17), (-2.09, 1.44), (-.63, 1.42), (1.01, 1.14), (2.17, 1.13), (3.51, 1.22)]; P('C', X_, Z_, (0, -1, 0), (.52, 9.27, -.63), 2.55, 1.44, qc, .03, 3, 2, .03, weight=.6)
    for i, (z, ln) in enumerate(bays):
        for s in (0, 1):
            if (i, s) != (2, 1): P('C%d%d' % (i, s), X_, Z_, (0, -1, 0), (-3.07 if s == 0 else .52, 9.27, z), 2.55, ln, qc, .03, 3, 2, .03, twin='C')
    o.append(rbox('spine', (.98, .06, 8.24), C(0, 9.265, .62), once('spine', paint, OLIVE_DARK, .5, .8, 22, rows=[('z', 'x', -.42, .4), ('z', 'x', .42, .4)]), .02, 1, off='YzZ', cuts=(0, 0, 2), weight=.5))
    rib = once('rib', paint, OLIVE_DARK, .5, 1.1, 23, rows=[('x', 'z', -2.2, .5), ('x', 'z', .9, .5), ('x', 'z', 3.4, .5)])
    for i, z in enumerate((-2.2, .9, 3.4)):
        o.append(rbox('rib%d' % i, (6.42, .15, .18), C(0, 9.205, z), rib, .03, 2, off='YxX', cuts=(3, 0, 0), weight=.7, **({} if i == 0 else dict(twin='rib0'))))
    bz = once('bezel', paint, (58, 60, 56), .4, .9, 24)
    o.append(lathe('bezel', [(.44, .085), (.455, .095), (.50, .09), (.535, .04), (.55, 0)], C(0, 9.245, .2) @ R(math.pi, 0, 0), bz, 22, 60, weight=.8))
    for i, z in enumerate((-1.6, 2.2)): o.append(lathe('red%d' % i, [(.185, .045), (.20, .055), (.225, .05), (.25, 0)], C(0, 9.245, z) @ R(math.pi, 0, 0), bz, 14, 60, weight=.7, **({} if i == 0 else dict(twin='red0'))))
    # ── what runs along it ──
    tb = once('tube', metal, (168, 170, 166), .34, 3, .7, .35); o.append(cord('grab', [(-2.85, 9.02, -3.35), (-2.85, 9.02, -1), (-2.85, 9.02, 2), (-2.85, 9.02, 4.6)], .05, tb, 8, weight=.7))
    for i, z in enumerate((-3.25, -2.2, .9, 3.4, 4.5)): o.append(rbox('hang%d' % i, (.17, .22, .09), C(-2.85, 9.09, z), rib, .03, 1, off='Y', weight=.6, **({} if i == 0 else dict(twin='hang0'))))
    wb = once('web', web, STRAP, 3)
    for i, z in enumerate((-1.45, .25)):
        t = np.linspace(0, 2 * math.pi, 13); sw = .05 * (1 - 2 * i); y = 8.80 - .30 * np.cos(t); pts = np.stack([-2.85 + .10 * np.sin(t) * (1.2 - .5 * np.cos(t)) + sw * (9.1 - y), y - .0, z + 0 * t], 1); o.append(ribbon('loop%d' % i, pts, Z_, .13, wb, .02, weight=.8, **({} if i == 0 else dict(twin='loop0'))))
    blk = once('cable', plastic, (24, 24, 25), .5, .4, .4, 5); red_ = once('cable_red', plastic, (112, 34, 28), .5, .4, .4, 6); grn = once('cable_ol', plastic, (84, 86, 62), .55, .4, .4, 7)
    zz = [-3.46, -3.2, -2.75, -2.2, -1.45, -.65, .15, .9, 1.7, 2.5, 3.4, 4.1, 4.66]; tie = {-3.2, -2.2, -.65, .9, 2.5, 3.4}; rng = np.random.default_rng(4)
    for i, (x, r, m) in enumerate(((2.30, .042, blk), (2.42, .034, red_), (2.52, .045, grn), (2.63, .030, blk))): o.append(cord('run%d' % i, [(x + (0 if z in tie else rng.uniform(-.035, .035)), 9.07 - (0 if z in tie else rng.uniform(.03, .10)), z) for z in zz], r, m, 5, 2 if i == 0 else 1, weight=.6))
    for i, z in enumerate((-3.2, -2.2, -.65, .9, 2.5, 3.4)): o.append(rbox('clamp%d' % i, (.46, .05, .10), C(2.465, 9.005, z), st, .0, 0, weight=.6, **({} if i == 0 else dict(twin='clamp0')))); o.append(rbox('post%d' % i, (.06, .18, .06), C(2.465, 9.12, z), st, .01, 0, off='yY', weight=.4, **({} if i == 0 else dict(twin='post0'))))
    o.append(cord('pipe', [(1.45, 9.10, -3.5), (1.45, 9.10, 0), (1.45, 9.10, 4.7)], .055, once('pipe', paint, (92, 98, 74), .45, .9, 31, seams=[('z', -.65), ('z', 2.0)]), 8, weight=.55)); o.append(rbox('junction', (.42, .17, .58), C(1.42, 9.14, 1.55), once('junction', paint, (70, 74, 66), .45, 1., 32, rows=[('x', 'z', 1.33, .3), ('x', 'z', 1.77, .3)]), .035, 2, off='Y', weight=.8))
    # one goes over to the box the headset hangs under
    o.append(cord('drop', [(2.30, 9.06, -3.36), (1.2, 9.03, -3.38), (0, 9.07, -3.38), (-1.3, 9.02, -3.38), (-2.35, 9.06, -3.38), (-2.70, 8.96, -3.39), (-2.78, 8.70, -3.40), (-2.78, 8.42, -3.41)], .036, blk, 5, 2, weight=.7))
    # hand holds
    for i, (x, z, y0, y1, dx, dz) in enumerate(((-3.12, W0, 5.45, 6.65, 0, 1), (-L, 2.06, 5.2, 6.6, 1, 0))):
        d = .17; o.append(cord('hold%d' % i, [(x + dx * .015, y0, z + dz * .015), (x + dx * d * .75, y0 + .03, z + dz * d * .75), (x + dx * d, y0 + .13, z + dz * d), (x + dx * d, (y0 + y1) / 2, z + dz * d), (x + dx * d, y1 - .13, z + dz * d), (x + dx * d * .75, y1 - .03, z + dz * d * .75), (x + dx * .015, y1, z + dz * .015)], .042, once('hold', paint, (196, 158, 58), .45, 1.1, 33), 7, 1, weight=1.))
        for j, y in enumerate((y0, y1)): f = R(math.pi / 2, 0, 0) if dz else R(0, 0, -math.pi / 2); o.append(lathe('foot%d%d' % (i, j), [(.10, 0), (.095, .025), (.04, .036)], C(x, y, z) @ C(dx * .04, 0, dz * .05) @ f, st, 12, 50, weight=.6))
    # what it says
    lt = once('placard', lettered, 'placard')
    # off the quilts, on the metal
    o.append(cellquad('p_belts', 'placard', 'belts', C(-2.52, 4.36, W0 + .012), 1.10, .43, lt, weight=2.4)); o.append(cellquad('p_load', 'placard', 'load', C(.55, 4.36, W0 + .012), .92, .42, lt, weight=2.0)); o.append(cellquad('p_head', 'placard', 'head', C(-3.385, 8.66, -.85) @ R(0, math.pi / 2, 0), .95, .28, lt, weight=1.6))
    return o
