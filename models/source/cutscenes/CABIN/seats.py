"""HC_Seats: two red canvas benches between tubes, their straps and belts. Tops at y 4.40."""
from shapes import *
from soft import noise2
def bench(tag, spots, cuts, deep, to, lean=0.):
    """Along a, up y, out from the wall d. spots: the middles of who sits. cuts: the sections' ends."""
    o = []; LOW = []; T = lambda P: to(np.asarray(P, float)); red = lambda i: once('red%s%d' % (tag, i), canvas, SEAT, 3 + 4 * i + (9 if tag == 'S' else 0), seams=SEAMS[tag][:1] if i == 0 else SEAMS[tag][1:], wear=WEAR[tag], flat=i == 0, patch=PATCH[tag] if i else None); tb = once('tube', metal, (168, 170, 166), .34, 3, .7, .35); st = once('steel', paint, STEEL, .38, .5, 5, (178, 178, 172), 0); wb = once('web', web, STRAP, 3); up = T([(0, 1, 0)]) - T([(0, 0, 0)]); al = (T([(1, 0, 0)]) - T([(0, 0, 0)]))[0]; ou = (T([(0, 0, 1)]) - T([(0, 0, 0)]))[0]
    a0, a1 = cuts[0][0], cuts[-1][1]; D = deep
    # tubes
    for nm, y, d, r in (('front', 4.325, D, .07), ('back', 4.33, .20, .06), ('top', 6.90, .15, .06)): o.append(cord(tag + nm, T([(a0 - .05, y, d), ((a0 + a1) / 2, y, d), (a1 + .05, y, d)]), r, tb, 8, weight=.8)); [o.append(mesh_cap(tag + nm + str(q), T([(e, y, d)])[0], al * q, r, tb)) for e, q in ((a0 - .05, -1), (a1 + .05, 1))]
    # legs, a foot under each, a brace back to the wall
    ls = [a0 + .15, (cuts[0][1] + cuts[-1][0]) / 2, a1 - .15]
    for i, a in enumerate(ls):
        tw = lambda n: {} if i == 0 else dict(twin=tag + n + '0'); o.append(cord(tag + 'leg%d' % i, T([(a, 4.30, D), (a, 3.52, D - .10)]), .052, tb, 7, weight=.7, **tw('leg'))); o.append(cord(tag + 'brace%d' % i, T([(a, 4.22, D - .02), (a, 3.62, .06)]), .038, tb, 6, weight=.5, **tw('brace'))); c = T([(a, 3.5, D - .10)])[0]; o.append(lathe(tag + 'foot%d' % i, [(.13, 0), (.12, .03), (.065, .05), (.058, .11)], C(*c), st, 10, 50, weight=.6, **tw('foot'))); o.append(rbox(tag + 'knee%d' % i, (.15, .16, .15), C(*T([(a, 4.30, D)])[0]), st, .035, 1, weight=.7, **tw('knee')))
    for i, (s0, s1) in enumerate(cuts):
        # the seat: laced to the back tube, over the front one and under
        w = s1 - s0; u = np.array([0, .04, .13, .25, .38, .5, .62, .75, .87, .96, 1.]); path = np.array([(4.36, .13), (4.415, .22), (4.405, .45), (4.395, .75), (4.395, 1.0), (4.41, D - .06), (4.402, D + .045), (4.34, D + .098), (4.26, D + .06), (4.235, D - .06), (4.26, D - .25)]); G = np.zeros((11, len(path), 3)); mid = 4 * u * (1 - u); inn = np.array([0, .1, .7, 1, .85, .12, 0, 0, 0, 0, 0])
        G[..., 0] = s0 + u[:, None] * w; G[..., 1] = path[None, :, 0]; G[..., 2] = path[None, :, 1]; sag = np.zeros(11)
        for sp in spots: sag += np.exp(-((G[:, 0, 0] - sp) / .72) ** 2)
        low = lambda a, d: 4.43 - np.interp(d, path[:7, 1], inn[:7]) * np.interp(a, G[:, 0, 0], .075 * sag + .030 * mid); LOW.append((s0, s1, low))
        G[..., 1] -= (.075 * sag + .030 * mid)[:, None] * inn; G[..., 1] += .022 * noise2(G[..., 0], G[..., 2], (2.6, 1.1), 3 + i, 2) * inn; edge = np.abs(u - .5) * 2; G[..., 1] += (.012 * S(edge, .8, 1.))[:, None] * inn; o.append(sheet(tag + 'seat%d' % i, T(G), red(0), .035, True, up=up[0], at_=5, weight=1.2, angle=70))
        # the back: hung from the top tube, slack in the middle, its foot laced below
        v = np.array([0, .04, .12, .3, .5, .7, .86, .95, 1.]); pb = [(6.80, .06), (6.93, .08), (6.965, .15), (6.92, .225), (6.80, .245), (6.35, .27), (5.75, .31), (5.15, .33), (4.72, .285), (4.46, .22)]; G = np.zeros((11, len(pb), 3)); G[..., 0] = s0 + u[:, None] * w; G[..., 1] = np.array(pb)[None, :, 0]; G[..., 2] = np.array(pb)[None, :, 1]; inn = np.array([0, 0, 0, 0, .3, .8, 1, 1, .7, 0]); g2 = np.sin(np.pi * 3 * u + 1.2 * i)
        G[..., 2] += (.09 * mid - .03 + .022 * g2)[:, None] * inn - (.05 * sag)[:, None] * np.array([0, 0, 0, 0, 0, .2, .7, 1, .9, .2]) + .035 * noise2(G[..., 0], G[..., 1], (2.2, .9), 8 + i, 2) * inn; o.append(sheet(tag + 'back%d' % i, T(G), red(1), .035, False, up=-0. + ou, weight=1.05, angle=70))
        for j, a in enumerate((s0 + .32, s1 - .32)):         # straps sewn down the back's front, over the tube and up to the ceiling
            k = int(np.argmin(np.abs(G[:, 0, 0] - a))); q = [np.interp(a, G[:, m, 0], G[:, m, 2]) for m in range(3, len(pb))]; pts = [(a, pb[m][0], q[m - 3] + .012) for m in range(3, len(pb))][::-1]; pts += [(a, 6.985, .16), (a, 7.0, .08)]; nm = tag + 'sew%d%d' % (i, j); o.append(ribbon(nm, T(pts), al, .15, wb, .02, weight=.75, **({} if (i, j) == (0, 0) else dict(twin=tag + 'sew00'))))
    top = 9.16
    for i, a in enumerate((a0 + .10, (cuts[0][1] + cuts[-1][0]) / 2, a1 - .10)):
        tw = lambda n: {} if i == 0 else dict(twin=tag + n + '0'); o.append(ribbon(tag + 'hang%d' % i, T([(a, 6.86, .235), (a, 6.98, .17), (a, 7.2, .17), (a, 7.9, .185), (a, 8.7, .19), (a, 9.05, .30 if tag == 'S' else .16), (a, 9.22, .42 if tag == 'S' else .14)]), al, .14, wb, .022, weight=.75, **tw('hang'))); o.append(buckle(tag + 'lad%d' % i, T([(a, 7.42, .195)])[0], al, up[0], .22, .16, st, **tw('lad'))); o.append(ribbon(tag + 'tail%d' % i, T([(a, 7.40, .20), (a, 7.33, .235), (a + .015, 7.15, .245), (a + .03, 6.98, .24)]), al, .13, wb, .018, weight=.6, **tw('tail')))
    # lap belts: one half thrown over the front, the other half back on its own hook; a harness hanging from the top tube
    for i, sp in enumerate(spots):
        ly = lambda a, d: next(f for s0, s1, f in LOW if s0 - .2 <= a <= s1 + .2)(a, d)
        tw = lambda n: {} if i == 0 else dict(twin=tag + n + '0'); a = sp - 1.20; b = sp + 1.20 - (.30 if sp + 1.2 > a1 - .1 else 0); f = lambda *p: T(p)
        o.append(ribbon(tag + 'lapA%d' % i, T([(a, 4.36, .25), (a, 4.45, .30), (a + .02, ly(a, .55) + .01, .55), (a + .05, ly(a, .9) + .01, .9), (a + .06, 4.445, D - .05), (a + .06, 4.43, D + .09), (a + .055, 4.30, D + .135), (a + .045, 4.1, D + .13), (a + .03, 3.93, D + .125)]), al, .15, wb, .022, weight=.95, **tw('lapA'))); o.append(plate(tag + 'tongue%d' % i, T([(a + .02, 3.82, D + .125)])[0], al, up[0], .17, .24, st, **tw('tongue')))
        o.append(ribbon(tag + 'lapB%d' % i, T([(b, 4.36, .27), (b, 4.46, .32), (b - .03, ly(b, .55) + .01, .55), (b - .10, ly(b - .1, .82) + .01, .82), (b - .17, 4.445, D - .10), (b - .19, 4.43, D + .09), (b - .19, 4.32, D + .13), (b - .185, 4.21, D + .13)]), al, .15, wb, .022, weight=.95, **tw('lapB'))); o.append(box_buckle(tag + 'buckle%d' % i, T([(b - .185, 4.10, D + .13)])[0], al, up[0], ou, st, tw('buckle')))
        c = sp - .52; o.append(ribbon(tag + 'sh%d' % i, T([(c, 6.98, .10), (c, 7.0, .17), (c, 6.93, .262), (c, 6.7, .30), (c + .03, 6.2, .33), (c + .06, 5.85, .36), (c + .07, 5.62, .372)]), al, .15, wb, .022, weight=.95, **tw('sh'))); o.append(plate(tag + 'shp%d' % i, T([(c + .07, 5.52, .372)])[0], al, up[0], .17, .22, st, **tw('shp')))
    return o
def mesh_cap(name, c, d, r, mat):
    d = np.array(d, float); u = np.cross(d, (0, 1, 0)); w = np.cross(d, u); a = np.linspace(0, 2 * math.pi, 8, endpoint=False); V = [c + r * (math.cos(q) * u + math.sin(q) * w) for q in a] + [c + d * r * .4]; F = [(i, (i + 1) % 8, 8) for i in range(8)]; q = np.cross(V[1] - V[0], V[8] - V[0]); F = F if q @ d > 0 else [f[::-1] for f in F]; return mesh(name, V, F, mat, angle=180, weighted=False, weight=.4)
def frame3(x, y): x = unit(np.array(x, float)); y = unit(np.array(y, float)); z = np.cross(x, y); m = np.eye(4); m[:3, 0], m[:3, 1], m[:3, 2] = x, y, z; return m
def at3(c, x, y): m = frame3(x, y); m[:3, 3] = c; return m
def buckle(name, c, x, y, w, h, mat, **k):
    """A flat frame the strap goes through."""
    b = .035; P = []
    for z in (.016, -.016):
        for ww, hh in ((w / 2, h / 2), (w / 2 - b, h / 2 - b)): P += [(-ww, -hh, z), (ww, -hh, z), (ww, hh, z), (-ww, hh, z)]
    F = []
    for i in range(4): j = (i + 1) % 4; F += [(i, j, 4 + j, 4 + i), (8 + i, 12 + i, 12 + j, 8 + j), (i, 8 + i, 8 + j, j), (4 + i, 4 + j, 12 + j, 12 + i)]
    return mesh(name, P, F, mat, at3(c, x, y), weighted=False, angle=30, weight=.9, **k)
def plate(name, c, x, y, w, h, mat, **k): return rbox(name, (w, h, .028), at3(c, x, y), mat, .02, 1, weight=1., **k)
def box_buckle(name, c, x, y, out, mat, tw): m = at3(c, x, y); s = 1 if m[:3, 2] @ out > 0 else -1; return rbox(name, (.22, .24, .07), m @ C(0, 0, 0), mat, .025, 2, weight=1.1, **tw)
_sheet = sheet
def sheet(name, P, mat, th, both, up=None, at_=5, **k):
    m, n = P.shape[:2]; i, j = m // 2, at_ if at_ < n - 1 else n // 2; du = P[i + 1, j - 1] - P[i, j - 1]; dv = P[i, j] - P[i, j - 1]; return _sheet(name, P, mat, th, both, flip=bool(np.cross(du, dv) @ np.asarray(up) < 0), **k)
PATCH = {'S': ('z', .74, 1.30, 'y', 5.62, 6.12), 'R': ('x', -1.02, -.62, 'y', 4.86, 5.24)}
SEAMS = {'R': [('z', 4.05), ('y', 5.45), ('y', 6.35)], 'S': [('x', 2.75), ('y', 5.45), ('y', 6.35)]}
WEAR = {'R': [(-1.5, 4.4, 4.0, .8), (1.5, 4.4, 4.0, .8), (-1.5, 5.5, 4.45, .9), (1.5, 5.5, 4.45, .9)], 'S': [(2.6, 4.4, -1.975, .8), (2.6, 4.4, 1.025, .8), (3.05, 5.5, -1.975, .9), (3.05, 5.5, 1.025, .9)]}
def build():
    rear = lambda P: np.stack([P[..., 0], P[..., 1], 4.72 - P[..., 2]], -1); side = lambda P: np.stack([3.37 - P[..., 2], P[..., 1], P[..., 0]], -1)
    return bench('R', (-1.5, 1.5), [(-2.98, -.03), (.03, 2.98)], 1.21, rear) + bench('S', (-1.975, 1.025), [(-3.30, -.50), (-.44, 1.95)], 1.26, side)
