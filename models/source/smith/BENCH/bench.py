"""The shapes of the BENCH set, in the bench's own axes (x right, y up, z toward the player). ALL[name]() -> dict(objects=..., and what bake.Set.piece takes)."""
import math, os
import numpy as np
import bpy
import stuff
from stuff import mesh, rbox, lathe, tube, slab, leaf, rrect, dens, Mix, C, R, go, lin, metal, plastic, PAINT, skin, d_egg, melt
import paint_places as pp
PI = math.pi; _m = {}
def once(f):
    def g(*a, **k):
        key = (f.__name__, a, tuple(sorted(k.items())))
        if key not in _m: _m[key] = f(*a, **k)
        return _m[key]
    return g

# ── materials ────────────────────────────────────────────────────────────────
@once
def sheet(pic, tint=(1, 1, 1), edge=0., deep=1.15, rough=0., name=None):
    """A painted picture with its height and roughness. edge: how much the corners of the shape are rubbed bare."""
    n = Mix(name or 'sheet_' + pic + str(len(_m))); c = n.pic(pic + '_c'); ro = n.xyz(n.pic(pic + '_r', data=True))[0]; h = n.xyz(n.pic(pic + '_h', data=True))[0]
    if tuple(tint) != (1, 1, 1): k = n.new('ShaderNodeMix', data_type='RGBA', blend_type='MULTIPLY'); k.inputs[0].default_value = 1; n.to(c, k.inputs[6]); n.to(tuple(tint), k.inputs[7]); c = k.outputs[2]
    if rough: ro = n.add(ro, rough)
    if edge: e = n.mul(n.edge(.03, .02, .25), n.step(n.noise(6, None, 4, .65, 0, 3), .30, .60)); k = n.new('ShaderNodeMix', data_type='RGBA', blend_type='ADD'); k.inputs[0].default_value = 1; n.to(n.new_mix(c, 1.25), k.inputs[6]); k.inputs[7].default_value = (.05, .032, .018, 1); c = n.mix(c, k.outputs[2], n.mul(e, edge)); ro = n.sub(ro, n.mul(e, .10))
    return n.done(c, ro, 0., n.mul(h, .2 * deep), 1.)
@once
def swatch(pic): n = Mix('swatch_' + pic); return n.done(n.pic(pic + '_c'), n.xyz(n.pic(pic + '_r', data=True))[0], 0., n.mul(n.xyz(n.pic(pic + '_h', data=True))[0], .2), 1.)
@once
def screwhead(): n = Mix('screwhead'); return n.done(n.pic('screw_c'), n.xyz(n.pic('screw_r', data=True))[0], .4, n.mul(n.xyz(n.pic('screw_h', data=True))[0], .2), 1.)
@once
def steel(kind='tool'):
    """Tool steel: dark skin from the forge, bright where it is used, brown spots."""
    n = Mix('steel_' + kind); base = {'tool': (134, 131, 125), 'dark': (92, 88, 83), 'bright': (176, 172, 164)}[kind]; b = np.array(lin(base)); f = n.noise(24, None, 4, .6, 0, 1); g = n.noise(4.2, None, 5, .62, .8, 2); c = n.new_mix(b, n.add(.72, n.mul(f, .5))); rust = n.step(n.noise(5.5, None, 5, .7, .3, 7), .56, .72); c = n.mix(c, lin(96, 58, 34), n.mul(rust, .75)); e = n.mul(n.edge(.03, .02, .25), n.step(n.noise(9, None, 3, .6, 0, 9), .3, .55)); c = n.mix(c, lin(206, 202, 194), n.mul(e, .8)); ro = n.add(.36, n.add(n.mul(g, .22), n.mul(rust, .3))); return n.done(c, ro, n.sub(.6, n.mul(rust, .5)), n.add(n.mul(f, .3), n.mul(rust, .3)), .004)
@once
def brass(kind='pull'):
    """Brass: brown and dull in the corners, bright where a thousand hands were."""
    n = Mix('brass_' + kind); f = n.noise(16, None, 4, .6, 0, 1); g = n.noise(3.4, None, 5, .62, .8, 2); e = n.edge(.05, .015, .2); c = n.mix(lin(156, 122, 62), lin(226, 192, 116), n.step(n.add(n.mul(g, .8), n.mul(e, .4)), .28, .62)); c = n.new_mix(c, n.add(.8, n.mul(f, .36))); c = n.mix(c, lin(84, 62, 34), n.mul(n.step(n.noise(4.6, None, 5, .65, 0, 5), .56, .74), .7)); return n.done(c, n.sub(n.add(.30, n.mul(f, .16)), n.mul(e, .08)), .8, n.mul(f, .2), .003)
@once
def dipped(col): return plastic('dipped%d' % len(_m), col, .5, .5, .5, 3, .5, 40, 1.9)
@once
def painted(col, name, word=None):
    """Sheet steel with paint on it, knocked off at the corners; a stencil by the 'paint' layer."""
    n = Mix('painted_' + name); b = np.array(lin(col)); g = n.noise(2.4, None, 5, .62, .4, 3); f = n.noise(40, None, 2, .6, 0, 4); c = n.new_mix(b, n.add(.72, n.add(n.mul(g, .36), n.mul(f, .16))))
    if word: c = n.mix(c, lin(214, 198, 142), n.mul(n.xyz(n.pic(word, data=True, extend='CLIP'))[0], .85))
    e = n.mul(n.edge(.04, .02, .22), n.step(n.noise(8, None, 4, .65, 0, 6), .34, .56)); sp = n.step(n.noise(9, None, 5, .7, 0, 8), .66, .72); e = n.math('MAXIMUM', e, n.mul(sp, .8)); c = n.mix(c, lin(110, 84, 62), n.mul(e, .85)); c = n.mix(c, lin(120, 108, 88), n.mul(n.step(n.noise(2.2, None, 4, .6, 0, 11), .5, .8), .35)); return n.done(c, n.add(.55, n.mul(g, .2)), n.mul(e, .5), n.add(n.mul(f, .25), n.mul(e, -.6)), .006)
@once
def copper(): n = Mix('copper'); f = n.noise(30, None, 3, .6, 0, 2); return n.done(n.new_mix(lin(196, 112, 72), n.add(.78, n.mul(f, .4))), n.add(.30, n.mul(f, .1)), 1.)
@once
def plain(col, name, rough=.8, m=0.): n = Mix(name); return n.done(n.new_mix(lin(col), n.add(.8, n.mul(n.noise(9, None, 3, .6, 0, 1), .4))), rough, m)

# ── boards out of the sheet of planks ────────────────────────────────────────
def plank(row, along='x', at=0., big=1.):
    """uv for rbox: grain along one axis, the others wound round the board; ends from the row of sawn ends."""
    def f(p, n):
        i = 'xyz'.index(along); k = int(np.argmax(np.abs(n)))
        o = [q for q in range(3) if q != i]
        if k == i: return ((row % 8) + .5 + np.clip(p[o[0]] / big, -.48, .48)) / 8, (.5 + np.clip(p[o[1]] / big, -.48, .48)) / 9
        s = p[o[1]] if k == o[0] else p[o[0]] + (.37 if n[k] > 0 else -.21); u = ((p[i] / big + at) % 8.0001) / 8; return u, 1 - (row + min(max(.5 + s / big, .02), .98)) / 9
    return f
def board(name, size, at, row, along='x', shift=0., mat=None, bevel=.02, seg=1, off='', tint=None, big=1., **k):
    """rbox with grain; the picture must not run out within one face, so shift + length <= 8."""
    return rbox(name, size, at, mat or sheet('planks', tint or (1, 1, 1), .8), bevel, seg, off, uv=plank(row, along, shift + size['xyz'.index(along)] / 2 / big, big), **k)
def onto(o, uv, name):
    """The object lies on a swatch: its corners' places in the swatch's own square."""
    me = o.data
    for l in list(me.uv_layers): me.uv_layers.remove(l)
    me.uv_layers.new(name='UV').data.foreach_set('uv', np.asarray(uv, np.float32).ravel()); o['on'] = name; return o
def loops(o): a = np.empty(len(o.data.loops), np.int32); o.data.loops.foreach_get('vertex_index', a); return a

def strip(name, xs, prof, mat, puv, zone=lambda x: 0, skip=None, weight=1., zw=None, flip=False, angle=50):
    """A board as a skin over x: prof(x) -> [(z, y, t)], t = the place across in its picture (and in the unwrapping). zone(x middle, j) -> number: another zone, another island; zw[zone]: how sharp."""
    V = []; T = None
    for x in xs: q = prof(x); V += [(x if len(p) < 4 else p[3], p[1], p[0]) for p in q]; T = [p[2] for p in q]
    n = len(T); F, U, P, D = [], [], [], []
    for i in range(len(xs) - 1):
        for j in range(n - 1):
            xm = (xs[i] + xs[i + 1]) / 2; zm = (V[i * n + j][2] + V[i * n + j + 1][2]) / 2
            if skip and skip(xm, zm, j): continue
            c = [(i, j), (i, j + 1), (i + 1, j + 1), (i + 1, j)]; c = c[::-1] if flip else c; z = zone(xm) if zone.__code__.co_argcount == 1 else zone(xm, zm); F.append([a * n + b for a, b in c]); U.append([(xs[a] + 50 * z, T[b]) for a, b in c]); P.append([puv(xs[a], T[b]) for a, b in c]); D.append((zw or {}).get(z, 1.))
    V = np.array(V, float); used = np.unique(np.concatenate(F)); re = -np.ones(len(V), int); re[used] = np.arange(len(used)); F = [[int(re[i]) for i in f] for f in F]
    o = mesh(name, V[used], F, mat, uv=P, angle=angle); o.data.uv_layers.new(name='UV').data.foreach_set('uv', np.concatenate([np.asarray(q, np.float32).reshape(-1) for q in U])); o['unwrap'] = 'keep'; o['weight'] = weight; o.data.attributes.new('dens', 'FLOAT', 'FACE').data.foreach_set('value', D); return o

def decal(name, polys, uvs, sw):
    """Flat things that lie on a swatch, all in one object. polys: lists of points, counter-clockwise seen from outside."""
    V, F, U = [], [], []
    for p, u in zip(polys, uvs): F.append(list(range(len(V), len(V) + len(p)))); V += [tuple(q) for q in p]; U += [tuple(q) for q in u]
    return onto(mesh(name, V, F, swatch(sw) if sw != 'screw' else screwhead(), angle=180, weighted=False), U, 'sw_' + sw)
def disc(c, r, n=8, turn=0., up='y'):
    out, uv = [], []
    for i in range(n):
        a = 2 * PI * (i + .5) / n; x, y = math.cos(a), math.sin(a); out.append((c[0] + r * x, c[1], c[2] - r * y) if up == 'y' else (c[0] + r * x, c[1] + r * y, c[2])); ca, sa = math.cos(turn), math.sin(turn); uv.append((.5 + .5 * (x * ca - y * sa), .5 + .5 * (x * sa + y * ca)))
    return out, uv
def sliver(a, b, w, hgt=None):
    """A long thin cut from a to b (x, z), its middle a little off."""
    a, b = np.array(a, float), np.array(b, float); d = b - a; L = np.linalg.norm(d); d /= L; q = np.array((d[1], -d[0])); m1, m2 = a + (b - a) * .3, a + (b - a) * .75; P = [a, m1 - q * w / 2, m2 - q * w / 2, b, m2 + q * w / 2, m1 + q * w / 2]; U = [(0, .5), (.3, 0), (.75, 0), (1, .5), (.75, 1), (.3, 1)]
    s = sum(P[i][0] * P[(i + 1) % 6][1] - P[(i + 1) % 6][0] * P[i][1] for i in range(6))
    if s > 0: P, U = P[::-1], U[::-1]
    return [(p[0], hgt(p[0], p[1]), p[1]) for p in P], U

# ── the top ──────────────────────────────────────────────────────────────────
Z = [-2.6, -1.596, -.592, .412, 1.416, 2.42]; LOW = [-.010, -.003, -.007, -.002, -.004]
S = lambda x, a, b: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
rubbed = lambda x: float(np.clip(np.exp(-((x + 2.15) / 1.15) ** 2) + np.exp(-((x - 1.55) / 1.2) ** 2) + .18, 0, 1))
def hollow(x, z): return -.030 * rubbed(x) * float(S(z, 1.75, 2.35))
def top_y(x, z):
    i = min(max(int(np.searchsorted(Z, z)) - 1, 0), 4); return LOW[i] + (hollow(x, z) if i == 4 else 0)
def topuv(x, t): return (x + 7.2) / 14.4, 1 - (t + 2.6) / 5.4
HOLE = (-3.93, 3.23, -1.27, 1.27)
def in_hole(x, z): return HOLE[0] < x < HOLE[1] and HOLE[2] < z < HOLE[3] and not (x > 2.6 and z > .7)
def top():
    xs = sorted({-7.2, -7.19, 7.19, 7.2, HOLE[0], HOLE[1], 2.6, -5.65, 5.15, -.35} | {round(-7.2 + 14.4 * i / 14, 4) for i in range(15)}); r = np.random.default_rng(5); wob = {(i, x): r.normal(0, .0035) for i in range(6) for x in xs}; out = []
    zone = lambda x, z: 4 if z < -2.16 else 0 if x < -5.65 else 1 if x < -.35 else 2 if x < 5.15 else 3; zw = {0: .62, 1: 1., 2: 1., 3: .62, 4: .36}; g = .015
    def end(x): return -.012 if abs(x) > 7.195 else 0.
    for i in range(5):
        fine = i == 4
        def prof(x, i=i):
            a, b = Z[i] + (g + wob[i, x] if i else 0), Z[i + 1] - (g + wob[i + 1, x]); y = LOW[i] + end(x); P = []
            if i: P += [(a, -.085, a - .05), (a, y - .012, a - .004), (a + .012, y, a + .012)]
            else: P += [(-2.6, y, -2.6), (-2.16, y, -2.16)]
            for z in ([HOLE[2]] if i == 1 else [.7] if i == 3 else []): P.append((z, y, z))
            if i == 3: P.append((HOLE[3], y, HOLE[3]))
            if i < 4: P += [(b - .012, y, b - .012), (b, y - .012, b + .004), (b, -.085, b + .05), (Z[i + 1] + .03, -.085, b + .08)]
            else:
                w = rubbed(x); k = .025 + .035 * w + wob[4, x] * 1.5
                for z in (1.75, 1.95, 2.15, 2.27): P.append((z, y + hollow(x, z), z))
                h = y + hollow(x, 2.4)
                for q in (.0, .35, .7, 1.): a_ = q * PI / 2; P.append((2.42 - k + k * math.sin(a_), h - k * .85 + k * .85 * math.cos(a_), 2.42 - k * .6 + q * k * 1.2))
                P.append((2.42, -.30, 2.735))
            return P
        xx = xs if not fine else sorted(set(xs) | {round(-7.2 + 14.4 * k / 40, 4) for k in range(41)} - {-7.2, 7.2})
        if fine:
            for x in xx:
                for q in (4, 5): wob.setdefault((q, x), float(r.normal(0, .003)))
        out.append(strip('top%d' % i, xx, prof, sheet('top'), topuv, zone, (lambda x, z, j: in_hole(x, z)) if i in (1, 2, 3) else None, 1., zw))
    # the sawn ends
    for s in (-1, 1):
        for i in range(5): out.append(board('end%d%d' % (s, i), (.03, .285, Z[i + 1] - Z[i] - 2 * g), C(s * 7.187, -.158, (Z[i] + Z[i + 1]) / 2), i + (3 if s > 0 else 0), 'x', bevel=.008, seg=1, off='yY' + ('X' if s < 0 else 'x') + 'zZ', weight=.55))
    dr, cu, sc = [], [], []
    for x, z, r_ in pp.DRILLS: dr.append(disc((x, top_y(x, z) + .0018, z), r_ * .92, 9))
    for a, b, w in pp.CUTS: cu.append(sliver(a, b, w, lambda x, z: top_y(x, z) + .0018))
    for x, z in pp.SCREWS:
        if abs(x) < 7: sc.append(disc((x, top_y(x, z) + .002, z), .050, 8, (x * 7.1 + z * 13) % 6.28))
    out += [decal('drills', [q[0] for q in dr], [[(.4 + .2 * u, .5 + .3 * (v - .5)) for u, v in q[1]] for q in dr], 'cut'), decal('cuts', *zip(*cu), 'cut'), decal('screws', *zip(*sc), 'screw')]
    return dict(objects=out, weight=1.)

# ── the mat ──────────────────────────────────────────────────────────────────
def lift(x, z): return .115 * float(np.clip((.80 - ((3.35 - x) + (1.38 - z))) / .80, 0, 1)) ** 1.6
def digits(word, size, at, turn=0.):
    f = bpy.data.fonts.load(pp.FONT, check_existing=True); c = bpy.data.curves.new('d', 'FONT'); c.body = word; c.size = size; c.align_x = 'CENTER'; c.align_y = 'CENTER'; c.resolution_u = 1; c.font = f; o = bpy.data.objects.new('d', c); bpy.context.scene.collection.objects.link(o); dg = bpy.context.evaluated_depsgraph_get(); me = bpy.data.meshes.new_from_object(o.evaluated_get(dg)); bpy.data.objects.remove(o)
    V = [(v.co.x, v.co.y) for v in me.vertices]; ca, sa = math.cos(turn), math.sin(turn); return [[(at[0] + V[i][0] * ca - V[i][1] * sa, 0, at[1] - (V[i][0] * sa + V[i][1] * ca)) for i in p.vertices] for p in me.polygons]
def mat():
    xs = [-4.05, -4.042, -4.02] + list(np.linspace(-3.2, 2.4, 6)) + [2.55, 2.7, 2.85, 3.0, 3.15, 3.32, 3.342, 3.35]; H = .05
    def prof(x):
        e = min(x + 4.05, 3.35 - x); y0 = H - (.020 if e < .004 else .006 if e < .012 else 0.)
        P = [(-1.38, -.02, -1.445), (-1.38, y0 - .018, -1.385), (-1.372, y0 - .005, -1.372), (-1.35, y0, -1.35)] + [(z, y0, z) for z in (-.45, .45, .62, .78, .94, 1.10, 1.23)] + [(1.35, y0, 1.35), (1.372, y0 - .005, 1.372), (1.38, y0 - .018, 1.385), (1.38, -.02, 1.445)]
        return [(z, y + lift(x, z), t) for z, y, t in P]
    uv = lambda x, t: (np.clip((x + 4.05) / 7.4, .001, .999), 1 - np.clip((t + 1.38) / 2.76, .002, .998)); out = [strip('mat', xs, prof, sheet('mat'), uv, lambda x: 0 if x < -.35 else 1)]
    for s, x in ((-1, -4.05), (1, 3.35)):
        zs = [-1.38, -.4, .4, .78, 1.0, 1.2, 1.38]; V = [(x, y + lift(x, z), z) for z in zs for y in (-.02, H - .02)]; F = [[2 * i, 2 * i + 2, 2 * i + 3, 2 * i + 1] for i in range(len(zs) - 1)]; F = F if s < 0 else [f[::-1] for f in F]; out.append(mesh('side%d' % s, V, F, sheet('mat'), uv=[[((V[i][2] + 1.38) / 7.4 + .2, .02 + .016 * (i % 2)) for i in f] for f in F], weight=.6))
    top = lambda x, z: H + lift(x, z) + .0022
    P, U = [], []
    def bar(a, b, w, k=8, flip=False):
        a, b = np.array(a, float), np.array(b, float); d = (b - a) / np.linalg.norm(b - a); q = np.array((d[1], -d[0])) * w / 2; t = np.linspace(0, 1, k + 1)
        if max(a[0], b[0]) < 2.4 or max(a[1], b[1]) < .4: t = np.array((0, 1.))
        L = np.linalg.norm(b - a); u0 = (abs(a[0] * 3.7 + a[1] * 1.9) % 1.) * max(0, 1 - L / 7)
        for i in range(len(t) - 1):
            m, n = a + (b - a) * t[i], a + (b - a) * t[i + 1]; c = [m + q, m - q, n - q, n + q]; f = [u0 + (1 - u0) * v if L < 3 else v for v in (t[i], t[i], t[i + 1], t[i + 1])]; f = [1 - v for v in f] if flip else f; g = [(p[0], top(*p), p[1]) for p in c]; s = sum(c[j][0] * c[(j + 1) % 4][1] - c[(j + 1) % 4][0] * c[j][1] for j in range(4)); uu = list(zip(f, (0, 1, 1, 0)))
            if s > 0: g, uu = g[::-1], uu[::-1]
            P.append(g); U.append(uu)
    x0, x1, z1 = -3.90, 3.20, 1.22
    for k in range(1, 8): bar((-4.05 + k, -z1), (-4.05 + k, z1), .016, 8, k % 2 == 0)
    for z in (-.5, .5): bar((x0, z), (-.35, z), .016, 1, z > 0); bar((-.35, z), (x1, z), .016, 10, z < 0)
    for a, b in (((x0, -z1), (-.35, -z1)), ((x1, -z1), (-.35, -z1)), ((x0, z1), (-.35, z1)), ((x1, z1), (-.35, z1)), ((x0, -z1), (x0, z1)), ((x1, z1), (x1, -z1))): bar(a, b, .022, 12)
    out.append(decal('print', P, U, 'print')); P, U = [], []
    def tick(x, z, w, h): g = [(x - w / 2, z - h / 2), (x - w / 2, z + h / 2), (x + w / 2, z + h / 2), (x + w / 2, z - h / 2)]; P.append([(p[0], top(*p), p[1]) for p in g]); U.append([(.5 + math.sin(x * 9) * .3 + dx, .5 + math.sin(z * 9 + x * 5) * .3 + dz) for dx, dz in ((0, 0), (0, .15), (.05, .15), (.05, 0))])
    for i in range(1, 71): 
        if i % 10: h = .075 if i % 5 == 0 else .042; tick(-4.05 + .15 + i * .1 - .05 + .05 - .15 + (0), z1 - h / 2, .009, h) if -4.05 + i * .1 > x0 + .03 and -4.05 + i * .1 < x1 - .02 else None
    for i in range(1, 25):
        z = -1.5 + i * .1
        if (i % 10) and abs(z) < z1 - .02: h = .075 if i % 5 == 0 else .042; tick(x0 + h / 2, z, h, .009)
    for k in range(1, 8):
        for poly in digits(str(k), .125, (-4.05 + k, 1.298)): P.append([(p[0], top(p[0], p[2]), p[2]) for p in poly]); U.append([(.5 + (p[0] + 4.05 - k) * 4, .5 + (p[2] - 1.298) * 4) for p in poly])
    for k, z in ((1, .5), (2, -.5)):
        for poly in digits(str(k), .125, (-3.977, z)): P.append([(p[0], top(p[0], p[2]), p[2]) for p in poly]); U.append([(.5 + (p[0] + 3.977) * 4, .5 + (p[2] - z) * 4) for p in poly])
    out.append(decal('ink', P, U, 'ink')); return dict(objects=out, weight=1.)

# ── the shelf ────────────────────────────────────────────────────────────────
def shelf():
    out = []
    def s(name, turn, twin=None):
        o = board(name, (7.196, .05, .975), C(3.6 if turn else -3.6, .605, -2.7625) @ R(0, PI if turn else 0, 0), 2, 'x', .2, tint=(.86, .84, .82), bevel=.01, seg=1, off='yXxzZ', weight=.72, big=1.)
        if twin: o['twin'] = twin
        return o
    out += [s('shelfA', False), s('shelfB', True, 'shelfA')]
    xs = [-7.2, -5.4, -3.0, -1.0, -.62, .62, 1.0, 3.0, 5.4, 7.2]; uv = lambda x, t: ((x + 7.2) / 14.4, 1 - t / .5)
    def prof(x): e = .004 * math.sin(x * 2.1) - (.004 if abs(x) < 3 else 0); return [(-2.275, .60, .005), (-2.275, .655 + e, .03), (-2.262, .670 + e, .045), (-2.216, .670 + e, .082), (-2.2, .652 + e, .102), (-2.2, .366, .392), (-2.212, .35, .41), (-2.27, .35, .47)]
    out.append(strip('lip', xs, prof, sheet('lip'), uv, lambda x: 0 if x < -.8 else 2 if x > .8 else 1, None, 1., {0: .74, 1: 2.0, 2: .74}))
    for sx in (-1, 1): out.append(board('lipend%d' % sx, (.02, .32, .07), C(sx * 7.189, .51, -2.236), 3, 'x', bevel=.004, off='yYzZ' + ('X' if sx < 0 else 'x'), weight=.6))
    for i in range(10): 
        x = -1.6 + i * .36; o = tube('nail%d' % i, [(x, .418, -2.205), (x, .4215, -2.150), (x, .4225, -2.143)], [.0085, .0085, .021], steel('dark'), 7, ends=2, weight=2.2)
        if i: o['twin'] = 'nail0'
        out.append(o)
    # what carries it: seen from a person's height only
    for i, x in enumerate((-6.7, -2.4, 2.4, 6.7)):
        a = board('up%d' % i, (.16, .58, .09), C(x, .29, -3.30), 5, 'y', .2 + i, bevel=.012, seg=1, off='yYz', weight=.5); b = board('arm%d' % i, (.12, .075, .86), C(x, .545, -2.80), 6, 'z', 1 + i, bevel=.01, seg=1, off='YzZ', weight=.5); c = board('knee%d' % i, (.10, .08, .80), C(x, .29, -2.98) @ R(-.72, 0, 0), 4, 'z', 2 + i, bevel=.01, seg=1, off='zZ', weight=.5)
        if i:
            for o, n in ((a, 'up0'), (b, 'arm0'), (c, 'knee0')): o['twin'] = n
        out += [a, b, c]
    return dict(objects=out, weight=1.)

# ── the board and what hangs on it ───────────────────────────────────────────
ZB = -3.4
def flat(x, y, z=.03, turn=0.): return C(x, y, ZB + z) @ R(0, 0, turn) @ R(PI / 2, 0, 0)       # an outline (x, -up) that stands out toward the player
def poly(pts): return [(x, -y) for x, y in pts]
def bow(pts, n=3):
    """Corners made round: a smooth closed line through the points."""
    P = np.array(pts, float); m = len(P); out = []
    for i in range(m):
        a, b, c, d = P[i - 1], P[i], P[(i + 1) % m], P[(i + 2) % m]
        for k in range(n): u = k / n; out.append(tuple(.5 * (2 * b + (c - a) * u + (2 * a - 5 * b + 4 * c - d) * u * u + (3 * b - a - 3 * c + d) * u ** 3)))
    return out
def slab2(name, pts, x, y, z, mat, high, bevel, turn=0., seg=1, **k): return slab(name, poly(pts), flat(x, y, z, turn), mat, high, bevel, seg, **k)
def hammer(x, y, t=0.):
    q = lambda p: tuple(go(C(x, y, ZB) @ R(0, 0, t), p)); wood_ = sheet('planks', (1.05, .95, .82), .6)
    h = tube('h_handle', [q((0, -1.72, .10)), q((0, -1.66, .10)), q((.004, -1.3, .10)), q((-.004, -.9, .10)), q((0, -.4, .10)), q((0, .12, .10))], [.05, .082, .078, .060, .056, .062], handle(), 8, ends=1, squash=(.78, 1.15), weight=1.)
    head = slab2('h_head', [(-.40, .085), (-.40, -.085), (-.31, -.085), (-.25, -.055), (-.13, -.095), (.10, -.095), (.17, -.03), (.33, -.055), (.47, -.14), (.55, -.25), (.585, -.235), (.53, -.09), (.42, .03), (.26, .095), (.10, .115), (-.13, .115), (-.25, .06), (-.31, .085)], x, y, .025, steel('tool'), .16, .03, t, 1)
    face = lathe('h_face', [(.098, 0), (.112, .02), (.112, .10), (.095, .125), (0, .128)], C(x, y, ZB + .105) @ R(0, 0, t) @ C(-.38, 0, 0) @ R(0, 0, PI / 2), steel('bright'), 12)
    pin = lathe('h_top', [(.058, 0), (.056, .025), (0, .03)], C(x, y, ZB + .105) @ R(0, 0, t) @ C(0, .108, 0), handle(), 8); return [h, head, face, pin]
@once
def handle(): n = Mix('handle'); v = n.room((9, .8, 9)); f = n.noise(3., v, 4, .62, .3, 5); p = n.noise(9., v, 2, .5, 0, 6); c = n.mix(lin(120, 80, 46), lin(196, 150, 98), n.step(f, .3, .7)); c = n.mix(c, lin(64, 40, 24), n.mul(n.step(p, .58, .72), .6)); g = n.step(n.noise(2.2, None, 5, .62, .4, 8), .42, .68); c = n.mix(c, lin(70, 48, 32), n.mul(g, .6)); return n.done(c, n.add(.40, n.mul(g, .16)), 0., n.mul(p, -.4), .004)
def pliers(x, y, col, nose='long', t=0., k=1.):
    m = C(x, y, ZB) @ R(0, 0, t); q = lambda p: tuple(go(m, (p[0] * k, p[1] * k, p[2]))); out = []
    J = {'long': [(-.095, -.10), (-.125, .02), (-.10, .14), (-.055, .40), (-.022, .56), (.022, .56), (.055, .40), (.10, .14), (.125, .02), (.095, -.10)], 'cut': [(-.10, -.10), (-.15, .04), (-.155, .18), (-.10, .32), (-.02, .37), (.02, .37), (.10, .32), (.155, .18), (.15, .04), (.10, -.10)]}[nose]
    out.append(slab2('p_jaw' + str(x), [(a * k, b * k) for a, b in J], x, y, .035, steel('tool'), .085, .018, t, 1)); out.append(lathe('p_pin' + str(x), [(.052 * k, 0), (.048 * k, .018), (0, .022)], C(x, y, ZB + .118) @ R(PI / 2, 0, 0), steel('bright'), 10))
    gap = [q((0, .08, .1215)), q((0, .54 if nose == 'long' else .35, .1215))]; w = .006 * k; ca, sa = math.cos(t) * w, math.sin(t) * w; out.append(decal('p_gap' + str(x), [[(gap[0][0] - ca, gap[0][1] - sa, gap[0][2]), (gap[0][0] + ca, gap[0][1] + sa, gap[0][2]), (gap[1][0] + ca, gap[1][1] + sa, gap[1][2]), (gap[1][0] - ca, gap[1][1] - sa, gap[1][2])]], [[(0, 0), (0, 1), (1, 1), (1, 0)]], 'cut'))
    for s in (-1, 1):
        o = tube('p_h%d%s' % (s, x), [q((s * .055, -.05, .078)), q((s * .10, -.18, .078)), q((s * .175, -.45, .08)), q((s * .185, -.75, .08)), q((s * .135, -1.02, .08)), q((s * .125, -1.10, .08))], np.array([.040, .050, .054, .050, .046, .036]) * k, dipped(col), 7, squash=(1.05, .72)); out.append(o)
    return out
def hacksaw(x, y, t=0.):
    m = C(x, y, ZB) @ R(0, 0, t); q = lambda p: tuple(go(m, p)); out = [tube('s_frame', [q((-1.12, -.10, .07)), q((-1.12, .28, .07)), q((-1.02, .40, .07)), q((.0, .43, .07)), q((.72, .43, .07)), q((.84, .34, .07)), q((.86, -.04, .07))], .036, painted((62, 84, 104), 'saw'), 6, squash=(1.3, .8))]
    out.append(slab2('s_blade', [(-1.16, -.10), (-1.16, -.03), (.92, -.03), (.92, -.10)] , x, y, .06, steel('bright'), .014, .003, t, 1)); teeth = []
    for i in range(34): a = -1.10 + i * .058; teeth.append([q((a, -.10, .0735)), q((a + .029, -.128, .0735)), q((a + .058, -.10, .0735))])
    V = [p for g in teeth for p in g]; tm = mesh('s_teeth', V, [[3 * i, 3 * i + 1, 3 * i + 2] for i in range(len(teeth))], steel('dark'), angle=180, weighted=False); onto(tm, [(.3, .3), (.5, .6), (.7, .3)] * len(teeth), 'sw_cut'); out.append(tm)
    G = bow([(.86, .16), (1.02, .20), (1.13, .10), (1.21, -.12), (1.33, -.46), (1.30, -.56), (1.16, -.55), (1.04, -.30), (.96, -.17), (.86, -.18)], 2); out.append(slab2('s_grip', G, x, y, .02, handle(), .12, .035, t, 2)); out += [lathe('s_nut%d' % i, [(.032, 0), (.03, .02), (0, .024)], C(*q((a, b, .135))) @ R(PI / 2, 0, 0), brass(), 8) for i, (a, b) in enumerate(((1.10, -.05), (1.21, -.34)))]
    for a in (-1.12, .88): out.append(lathe('s_pin%s' % a, [(.03, 0), (.03, .05), (0, .055)], C(*q((a, -.065, .06))) @ R(PI / 2, 0, 0), steel('dark'), 7))
    return out
def wrench(x, y, L, t=0., k=1.):
    """Open jaw above, ring below; hung by the jaw."""
    g = .105 * k; a = .26; ca, sa = math.cos(a), math.sin(a); J = [(-.10, -.20), (-.19, -.02), (-.205, .10), (-.15, .235), (-.085, .255), (-.085, .06), (-.03, .0), (.03, .0), (.085, .06), (.085, .255), (.15, .235), (.205, .10), (.19, -.02), (.10, -.20)]; J = [((p * ca - q * sa) * k, (p * sa + q * ca) * k) for p, q in J]; out = [slab2('w_jaw%s' % x, J, x, y, .035, steel('tool'), .07 * k, .014, t, 1)]
    out.append(slab2('w_bar%s' % x, [(-.062 * k, -L + .12 * k), (.062 * k, -L + .12 * k), (.070 * k, -.14 * k), (-.070 * k, -.14 * k)], x, y, .045, steel('tool'), .045 * k, .014, t, 1))
    P, sides = [], 6; m = C(x, y, ZB) @ R(0, 0, t)
    for i in range(14):
        b = 2 * PI * i / 14
        for s in range(sides): c = 2 * PI * (s + .5) / sides; r = .135 * k + .055 * k * math.cos(c); P.append(go(m, (r * math.cos(b), -L + r * math.sin(b), .07 + .045 * k * math.sin(c))))
    F = [[i * sides + s, ((i + 1) % 14) * sides + s, ((i + 1) % 14) * sides + (s + 1) % sides, i * sides + (s + 1) % sides] for i in range(14) for s in range(sides) if 0 <= s <= 3 or s == 5]; out.append(mesh('w_ring%s' % x, P, F, steel('tool'), angle=60)); return out
def file_(x, y, t=0.):
    m = C(x, y, ZB) @ R(0, 0, t); out = [slab2('f_blade', [(-.075, 0), (.075, 0), (.082, .62), (.066, 1.22), (.045, 1.32), (-.045, 1.32), (-.066, 1.22), (-.082, .62)], x, y, .05, filed(), .035, .008, t, 1), lathe('f_grip', [(.045, 0), (.085, .03), (.098, .20), (.070, .42), (.072, .56), (.058, .60)], m @ C(0, -.62, .075), handle(), 10), lathe('f_ring', [(.066, 0), (.068, .02), (.068, .10), (.045, .11), (.03, .12), (.02, .16)], m @ C(0, -.06, .075), brass(), 10)]; return out
@once
def filed():
    n = Mix('filed'); X = n.xyz(n.room()); a = n.math('SINE', n.mul(n.add(X[0], n.mul(X[1], .8)), 190.)); b = n.math('SINE', n.mul(n.sub(X[0], n.mul(X[1], .8)), 190.)); h = n.math('MAXIMUM', a, b); c = n.mix(lin(78, 76, 74), lin(150, 146, 140), n.step(h, .2, 1.)); c = n.mix(c, lin(96, 70, 48), n.mul(n.step(n.noise(5, None, 4, .6, 0, 3), .52, .7), .6)); return n.done(c, .5, .55, h, .003)
def hook(x, y, n): return tube('hook' + n, [(x, y + .05, ZB + .002), (x, y, ZB + .02), (x, y - .005, ZB + .15), (x, y + .025, ZB + .185), (x, y + .07, ZB + .19)], .016, steel('dark'), 5, ends=2)

HUNG = [('hammer', lambda: hammer(-3.72, 4.95, .03)), ('hacksaw', lambda: hacksaw(-6.0, 5.35, -.02)), ('pliers1', lambda: pliers(-6.95, 3.05, (146, 70, 42), 'long', .03, 1.08)), ('pliers2', lambda: pliers(-5.72, 3.02, (56, 84, 116), 'cut', -.04, 1.08)),
        ('wrench1', lambda: wrench(3.45, 5.25, 1.95, .02, 1.12)), ('wrench2', lambda: wrench(4.22, 5.15, 1.60, -.02, .96)), ('wrench3', lambda: wrench(4.88, 5.05, 1.30, .03, .82)), ('file', lambda: file_(5.75, 4.10, -.03))]
# outlines with nothing in them: what was taken and never brought back
def ghosts():
    def scr(x, y): return [slab2('g1', bow([(-.09, 0), (-.105, -.25), (-.085, -.55), (.085, -.55), (.105, -.25), (.09, 0)], 3), x, y, .02, steel('tool'), .05, .01), slab2('g2', [(-.035, 0), (.035, 0), (.035, .95), (.055, 1.05), (.04, 1.15), (-.04, 1.15), (-.055, 1.05), (-.035, .95)], x, y - .05, .02, steel('tool'), .05, .01)]
    def snips(x, y):
        o = [slab2('g3', bow([(-.10, -.12), (-.13, .05), (-.07, .35), (-.01, .66), (.01, .66), (.07, .35), (.13, .05), (.10, -.12)], 2), x, y, .02, steel('tool'), .05, .01)]
        for s in (-1, 1): o.append(tube('g4%d' % s, [(x + s * .05, y - .08, ZB + .05), (x + s * .2, y - .35, ZB + .05), (x + s * .27, y - .7, ZB + .05), (x + s * .2, y - 1.05, ZB + .05), (x + s * .1, y - 1.12, ZB + .05)], .055, steel('tool'), 6))
        return o
    def adj(x, y): return [slab2('g5', bow([(-.06, -1.5), (.06, -1.5), (.10, -1.35), (.075, -.9), (.075, -.30), (.24, -.10), (.30, .10), (.27, .36), (.15, .34), (.13, .10), (-.04, .08), (-.04, .34), (-.16, .40), (-.25, .16), (-.20, -.10), (-.075, -.30), (-.075, -.9), (-.10, -1.35)], 2), x, y, .02, steel('tool'), .05, .01)]
    return [scr(6.62, 5.05), snips(7.05, 2.95), adj(-4.72, 3.35), scr(-7.55, 5.0) if False else snips(-3.45, 2.35) if False else scr(5.05, 2.95) if False else adj(4.0, 2.75) if False else []]

def outline(objs, grow=.055, dpi=70, wide=.046, seed=0):
    """A white line painted round what hangs there: the shadow of the things on the board, made fatter, and its edge followed."""
    T = []
    for o in objs:
        me = o.data; M = np.array(o.matrix_world); v = np.array([M[:3, :3] @ np.array(q.co) + M[:3, 3] for q in me.vertices])[:, [0, 2]]
        for p in me.polygons: i = list(p.vertices); T += [v[[i[0], i[k], i[k + 1]]] for k in range(1, len(i) - 1)]
    T = np.array(T); lo = T.min((0, 1)) - .25; hi = T.max((0, 1)) + .25; w, h = (np.ceil((hi - lo) * dpi)).astype(int); g = np.zeros((h, w), bool); Y, X = np.mgrid[0:h, 0:w]; X = lo[0] + (X + .5) / dpi; Y = lo[1] + (Y + .5) / dpi
    for t in T:
        a, b, c = t; d = (b[0] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (b[1] - a[1])
        if abs(d) < 1e-9: continue
        x0, y0 = np.maximum(((t.min(0) - lo) * dpi - 1).astype(int), 0); x1, y1 = ((t.max(0) - lo) * dpi + 2).astype(int); s = (slice(y0, y1), slice(x0, x1)); u = ((X[s] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (Y[s] - a[1])) / d; vv = ((b[0] - a[0]) * (Y[s] - a[1]) - (X[s] - a[0]) * (b[1] - a[1])) / d; g[s] |= (u > -.02) & (vv > -.02) & (u + vv < 1.02)
    n = int(math.ceil((grow + .05) * dpi)); f = np.full((h, w), 9.); yy, xx = np.nonzero(g & ~(np.roll(g, 1, 0) & np.roll(g, -1, 0) & np.roll(g, 1, 1) & np.roll(g, -1, 1)))
    for dy in range(-n, n + 1):
        for dx in range(-n, n + 1):
            e = math.hypot(dx, dy) / dpi; np.minimum.at(f, (np.clip(yy + dy, 0, h - 1), np.clip(xx + dx, 0, w - 1)), e)
    f[g] = 0
    for _ in range(4): f = (f * 2 + np.roll(f, 1, 0) + np.roll(f, -1, 0) + np.roll(f, 1, 1) + np.roll(f, -1, 1)) / 6
    # the line f = grow, square by square
    E = {}
    def cut(p, q): a, b = f[p], f[q]; s = (grow - a) / (b - a); return (p[1] + (q[1] - p[1]) * s, p[0] + (q[0] - p[0]) * s)
    ins = f < grow; act = np.argwhere((ins[:-1, :-1].astype(int) + ins[1:, :-1] + ins[:-1, 1:] + ins[1:, 1:]) % 4 != 0)
    for i, j in act:
        c = [(i, j), (i, j + 1), (i + 1, j + 1), (i + 1, j)]; pts = []
        for k in range(4):
            p, q = c[k], c[(k + 1) % 4]
            if ins[p] != ins[q]: pts.append((tuple(sorted((p, q))), cut(p, q) if p < q else cut(q, p), ins[p]))
        if len(pts) == 2: a, b = (pts[0], pts[1]) if pts[0][2] else (pts[1], pts[0]); E[a[0]] = (b[0], a[1])
    loopsout = []
    while E:
        k0 = k = next(iter(E)); L = []
        while k in E: nx, p = E.pop(k); L.append(p); k = nx
        if len(L) > 60: loopsout.append(np.array(L))
    P, U = [], []; r = np.random.default_rng(seed)
    def thin(L, tol):
        def rec(a, b):
            if b - a < 2: return [a]
            d = L[b] - L[a]; n_ = np.linalg.norm(d); q = L[a + 1:b] - L[a]; e = np.abs(q[:, 0] * d[1] - q[:, 1] * d[0]) / n_ if n_ > 1e-6 else np.linalg.norm(q, axis=1); i = int(e.argmax())
            return rec(a, a + 1 + i) + rec(a + 1 + i, b) if e[i] > tol else [a]
        h_ = len(L) // 2; return rec(0, h_) + rec(h_, len(L) - 1)
    for L in loopsout:
        L = (L + .5) / dpi + lo; L = L[thin(L, .0085)]; m = len(L)
        if m < 5: continue
        d = np.roll(L, -1, 0) - L; d /= np.maximum(np.linalg.norm(d, axis=1, keepdims=True), 1e-9); nn = np.stack([d[:, 1], -d[:, 0]], 1); nv = nn + np.roll(nn, 1, 0); nv /= np.maximum((nv * nn).sum(1, keepdims=True), .55); w2 = wide / 2 * (1 + r.normal(0, .16, m))[:, None]; A, B = L - nv * w2, L + nv * w2; s = r.random() * .5; ln = np.linalg.norm(np.roll(L, -1, 0) - L, axis=1)
        gapat = r.integers(0, m)
        for i in range(m):
            j = (i + 1) % m
            if i == gapat and ln[i] < .25: continue          # the brush was lifted here
            u0 = s % 1.; u1 = min(u0 + ln[i] / 1.6, 1.); s += ln[i] / 1.6; q = [A[i], B[i], B[j], A[j]]; uu = [(u0, 0), (u0, 1), (u1, 1), (u1, 0)]; ar = sum(q[k][0] * q[(k + 1) % 4][1] - q[(k + 1) % 4][0] * q[k][1] for k in range(4))
            if ar < 0: q, uu = q[::-1], uu[::-1]
            P.append([(p[0], p[1], ZB + .004) for p in q]); U.append(uu)
    return P, U

def pegboard():
    out = []; W = 16 / 3
    for i in range(3):
        t = i == 2; at = C(-8 + W * (i + .5), 3.25, ZB) @ R(0, 0, PI if t else 0); a, b = W / 2, 3.25; o = mesh('sheet%d' % i, [(-a, -b, 0), (a, -b, 0), (a, b, 0), (-a, b, 0)], [(0, 1, 2, 3)], sheet('peg'), at, uv=[[(0, 0), (1, 0), (1, 1), (0, 1)]], weighted=False, weight=.40)
        if i: o['twin'] = 'sheet0'
        out.append(o)
    P, U = [], []; nx, ny = 42, 17
    for i in range(nx):
        for j in range(ny):
            x, y = (i - (nx - 1) / 2) * .38, .21 + j * .38
            if abs(x) > 7.78 or y > 6.28: continue
            p, u = disc((x, y, ZB + .0025), .060, 11, 0, 'z'); P.append(p); U.append([(.5 + (a - .5) * .75, .5 + (b - .5) * .75) for a, b in u])
    out.append(decal('holes', P, U, 'hole')); P, U = [], []
    for x in (-8 + W, 8 - W): P.append([(x - .012, 0, ZB + .0015), (x + .012, 0, ZB + .0015), (x + .012, 6.5, ZB + .0015), (x - .012, 6.5, ZB + .0015)]); U.append([(0, 0), (0, 1), (1, 1), (1, 0)])
    out.append(decal('joints', P, U, 'cut'))
    out.append(board('batT', (7.83, .17, .085), C(-3.915, 6.415, ZB + .045), 1, 'x', .1, off='zYxX', bevel=.012, weight=.4)); o = board('batT2', (7.83, .17, .085), C(3.915, 6.415, ZB + .045), 1, 'x', .1, off='zYxX', bevel=.012, weight=.4); o['twin'] = 'batT'; out.append(o)
    for i, s in enumerate((-1, 1)):
        o = board('batS%d' % i, (.17, 6.5, .09), C(s * 7.915, 3.25, ZB + .045), 4, 'y', .5, off='zy', bevel=.012, weight=.4)
        if i: o['twin'] = 'batS0'
        out.append(o)
    sc = [disc((x, y, ZB + .0915 if abs(x) > 7.8 or y > 6.3 else ZB + .004), .042, 8, x * 5 + y, 'z') for x, y in [(-7.915, y) for y in (.9, 2.6, 4.3, 6.0)] + [(7.915, y) for y in (.9, 2.6, 4.3, 6.0)] + [(x, 6.415) for x in (-5.6, -2.7, 2.7, 5.6)] + [(s * (W / 2 + d), y) for s in (-1, 1) for d in (-.10, .10) for y in (.95, 3.2, 5.5)]]; out.append(decal('bscrews', *zip(*sc), 'screw'))
    P, U = [], []; k = 0; keep = []
    for n, f in HUNG: a, b = outline(OBJ[n], seed=k); P += a; U += b; k += 1
    for g in ghosts():
        if g:
            a, b = outline(g, seed=k); P += a; U += b; k += 1
            for o in g: bpy.data.objects.remove(o)
    out.append(decal('outlines', P, U, 'stroke')); out.append(board('ledge', (14.4, .05, .80), C(0, -.045, ZB + .40), 5, 'x', 0, tint=(.62, .58, .54), off='yxXz', bevel=.006, weight=.3, big=2.2)); return dict(objects=out, weight=1.)
OBJ = {}
def boardtools():
    out = []
    for n, f in HUNG: OBJ[n] = f(); out += OBJ[n]
    out += [hook(-3.60, 4.87, 'a'), hook(-3.88, 4.88, 'b'), hook(-6.3, 5.66, 'c'), hook(-5.6, 5.64, 'd'), hook(-6.95, 2.84, 'e'), hook(-5.72, 2.81, 'f'), hook(3.45, 5.09, 'g'), hook(4.22, 5.01, 'h'), hook(4.88, 4.93, 'i')]
    for o in out:
        if o.name.startswith('hook') and o.name != 'hooka': o['twin'] = 'hooka'
    return dict(objects=out, weight=.62, alone=True)

# ── the drawer, in its own frame: the middle of the front's back face ────────
def drawerfront():
    T = .14; m = sheet('front', edge=.5)
    def uv(p, n):
        x = (p[0] + 4) / 8
        if abs(n[0]) > .8: return (.02 if p[0] < 0 else .98), 1 - (.5 + p[1]) / .9 * .8 - .1
        t = (.07 - p[2]) if n[1] > .8 else (.14 + (.3 - p[1])) if n[2] > .5 or abs(n[1]) < .8 else .75 + (.07 - p[2]); return x, 1 - min(max(t, .002), .898) / .9
    f = rbox('front', (8., .6, T), C(0, 0, T / 2), m, .016, 2, off='zy', uv=uv, cuts=(5, 0, 0)); out = [f]
    # two cup pulls and between them a holder with a paper card
    for i, x in enumerate((-1.9, 1.9)):
        a, b, c = .42, .17, .17; nu, nv = 14, 6; P = []; y0 = -.02
        for u in np.linspace(.05, PI - .05, nu + 1):
            for v in np.linspace(.06, PI / 2, nv + 1): s = math.sin(u) ** .8; P.append((x - a * math.cos(u), y0 + b * s * math.cos(v) ** .9, T + .004 + c * s * math.sin(v)))
        F = [[i_ * (nv + 1) + j, i_ * (nv + 1) + j + 1, (i_ + 1) * (nv + 1) + j + 1, (i_ + 1) * (nv + 1) + j] for i_ in range(nu) for j in range(nv)]; cup = mesh('cup%d' % i, P, F, brass(), angle=80)
        rim = tube('rim%d' % i, [(x - a * math.cos(u), y0 - .004, T + .006 + c * math.sin(u) ** .8) for u in np.linspace(.04, PI - .04, 13)], .013, brass(), 5)
        fl = slab('flange%d' % i, [(p, -q) for p, q in rrect(1.04, .15, .06, 3)], C(x, y0 + .02, T - .004) @ R(PI / 2, 0, 0), brass(), .018, .006, 1); sc = [lathe('ps%d%d' % (i, s), [(.030, 0), (.026, .012), (0, .015)], C(x + s * .465, y0 + .02, T + .014) @ R(PI / 2, 0, 0), brass(), 8) for s in (-1, 1)]
        for o, n in [(cup, 'cup0'), (rim, 'rim0'), (fl, 'flange0')] + [(q, 'ps0-1') for q in sc]:
            o['weight'] = 1.3 if o is cup else 1.
            if o.name != n: o['twin'] = n
            out.append(o)
    y = -.03
    for n, w, h, a, b in (('t', 1.04, .035, 0, .135), ('b', 1.04, .035, 0, -.135), ('l', .035, .27, -.5025, 0), ('r', .035, .27, .5025, 0)): out.append(rbox('holder' + n, (w, h, .022), C(a, y + b, T + .010), brass(), .006, 1, off='z'))
    n = Mix('label'); o = mesh('card', [(-.49, y - .12, T + .004), (.49, y - .12, T + .004), (.49, y + .12, T + .004), (-.49, y + .12, T + .004)], [(0, 1, 2, 3)], n.done(n.pic('label_c'), .85, 0.), uv=[[(0, 0), (1, 0), (1, 1), (0, 1)]], weighted=False); out.append(o)
    for s in (-1, 1): out.append(lathe('hs%d' % s, [(.024, 0), (.02, .010), (0, .012)], C(s * .575, y, T) @ R(PI / 2, 0, 0), brass(), 7))
    return dict(objects=out, weight=.92, alone=True, frame='own', shut=[-.35, -.36, 2.44], open=1.95)
FLOOR = -.215
def drawerbox():
    out = []; hgt = .485; y = -.295 + hgt / 2 + .005
    def uv(p, n): 
        k = p[2] + 1. ; return k / 2, 1 - (.1 + (hgt / 2 - p[1]) if abs(n[0]) > .5 else .05 + p[0] * .8) / .6
    for i, s in enumerate((-1, 1)): 
        o = rbox('side%d' % i, (.11, hgt, 1.998), C(s * 3.945, y, -1.) @ R(0, 0 if s > 0 else PI, 0), sheet('side', edge=.8), .010, 1, off='yzZ', uv=uv)
        if i: o['twin'] = 'side0'
        out.append(o)
    out.append(board('back', (7.78, hgt, .10), C(0, y, -1.95), 3, 'x', .1, bevel=.010, seg=1, off='yxX', weight=.7))
    for i in range(2):
        o = mesh('felt%d' % i, [(-3.89 + 3.89 * i, FLOOR, -1.905), (-3.89 + 3.89 * i, FLOOR, 0), (3.89 * i, FLOOR, 0), (3.89 * i, FLOOR, -1.905)], [(0, 1, 2, 3)], sheet('felt'), uv=[[(0, 1), (0, .02), (1, .02), (1, 1)]], weighted=False, noao=1)
        if i: o['twin'] = 'felt0'
        out.append(o)
    # the felt's edge is held by a thin strip all round
    for i, s in enumerate((-1, 1)):
        o = board('bead%d' % i, (.035, .035, 1.9), C(s * 3.872, FLOOR + .015, -.955) @ R(0, 0 if s > 0 else PI, 0), 5, 'z', 1, off='yzZX', bevel=.010, weight=.5)
        if i: o['twin'] = 'bead0'
        out.append(o)
    out.append(board('beadB', (7.75, .035, .035), C(0, FLOOR + .015, -1.888), 5, 'x', .1, off='yxXz', bevel=.010, weight=.4)); return dict(objects=out, weight=1., alone=True, frame='own', shut=[-.35, -.36, 2.44], floor=FLOOR)
def divider():
    a = rbox('wall', (.07, .42, 1.86), C(0, .21, 0), sheet('planks', (1.02, .98, .92), .9), .012, 1, off='y', uv=plank(6, 'z', 2.2), weight=.9); return dict(objects=[a], alone=True, frame='own')

def face():
    out = []; k = dict(bevel=.012, seg=1, off='zY')
    out.append(board('fL', (2.80, .60, .12), C(-5.80, -.60, 2.36), 0, 'x', .3, weight=.55, **k)); out.append(board('fR', (3.50, .60, .12), C(5.45, -.60, 2.36), 7, 'x', 1.2, weight=.55, **k)); out.append(board('fB', (8.10, .22, .12), C(-.35, -.79, 2.36), 3, 'x', 0, off='zxX', bevel=.012, seg=1, weight=.5, big=1.02))
    P = [disc((x, y, 2.4222), .045, 8, x * 4 + y, 'z') for x in (-6.9, -4.65, 3.95, 6.9) for y in (-.42, -.77)]; out.append(decal('fscrews', *zip(*P), 'screw')); return dict(objects=out, weight=1.)

def legs():
    out = []; F0 = -3.25; heavy = (.78, .74, .70)
    for i, (x, z) in enumerate(((-6.72, 2.02), (6.72, 2.02), (-6.72, -2.35), (6.72, -2.35))):
        h = 2.93 if z < 0 else 2.38; o = board('leg%d' % i, (.50, h, .50), C(x, F0 + h / 2, z), 4 + i % 2, 'y', .2 + (i // 2) * 3, tint=heavy, bevel=.035, seg=1, off='yY', weight=.42 if z > 0 else .3)
        if i in (1, 3): o['twin'] = 'leg%d' % (i - 1)
        out.append(o)
    out.append(board('beamF', (12.96 / 2, .34, .20), C(-3.24, -2.55, 2.06), 0, 'x', .4, tint=heavy, bevel=.025, off='zxX', weight=.40)); o = board('beamF2', (6.48, .34, .20), C(3.24, -2.55, 2.06) , 0, 'x', .4, tint=heavy, bevel=.025, off='zxX', weight=.40); o['twin'] = 'beamF'; out.append(o)
    for i, s in enumerate((-1, 1)):
        o = board('beamS%d' % i, (.20, .34, 3.9), C(s * 6.72, -2.55, -.16) @ R(0, 0 if s > 0 else PI, 0), 1, 'z', .4, tint=heavy, bevel=.025, off='yzZ', weight=.34)
        if i: o['twin'] = 'beamS0'
        out.append(o); o = board('braceF%d' % i, (.17, 1.62, .15), C(s * 5.98, -1.50, 2.13) @ R(0, 0, s * .80), 2, 'y', .4, tint=heavy, bevel=.022, off='yYz', weight=.40)
        if i: o['twin'] = 'braceF0'
        out.append(o); o = board('braceS%d' % i, (.15, 1.95, .17), C(s * 6.80, -1.55, 1.15) @ R(0, 0 if s > 0 else PI, 0) @ R(s * -.80, 0, 0), 6, 'y', .4, tint=heavy, bevel=.022, off='yY', weight=.32)
        if i: o['twin'] = 'braceS0'
        out.append(o)
    B = -2.36
    for i in range(3):
        for s in (-1, 1):
            o = board('low%d%d' % (i, s), (6.50, .08, 1.30), C(s * 3.26, B - .04, 1.25 - i * 1.33 + .02), 3 + i, 'x', .5, tint=(.72, .70, .68), bevel=.012, off='yxXz' if i else 'yxX', weight=[.42, .34, .26][i], big=1.32)
            if s > 0: o['twin'] = 'low%d-1' % i
            out.append(o)
    bolt = [(-6.72, -2.55), (6.72, -2.55), (-6.72, -1.1), (6.72, -1.1)]
    for i, (x, y) in enumerate(bolt):
        o = lathe('bolt%d' % i, [(.075, 0), (.072, .03), (0, .04)], C(x, y, 2.27 if y > -2 else 2.27) @ R(PI / 2, 0, 0), steel('dark'), 6, weight=.6)
        if i: o['twin'] = 'bolt0'
        out.append(o)
    # the ammunition can
    ac = C(-3.35, B, 1.12) @ R(0, .16, 0); gr = painted((84, 92, 58), 'can'); st = painted((84, 92, 58), 'canword', 'lot'); body = rbox('can', (1.36, .84, .66), ac @ C(0, .42, 0), st, .045, 2, off='y', uv=lambda p, n: ((p[0] / .92 + .5, (p[1] + .02) / .38 + .5) if n[2] > .8 else (-1, -1)), weight=.95); out.append(body)
    for q in (-.21, .21): out.append(rbox('rib%s' % q, (1.10, .035, .02), ac @ C(0, .42 + q * 1.35, .335), gr, .01, 1, off='z', weight=.6))
    out.append(rbox('canlid', (1.44, .15, .74), ac @ C(0, .885, 0), gr, .035, 2, off='y', weight=.7)); hd = [(-.42, .955, 0), (-.40, 1.03, .03), (-.28, 1.055, .05), (.28, 1.055, .05), (.40, 1.03, .03), (.42, .955, 0)]; out.append(tube('canhandle', [tuple(go(ac, p)) for p in hd], .026, steel('dark'), 6, weight=.6))
    out.append(rbox('latch', (.05, .52, .20), ac @ C(.715, .66, 0), steel('dark'), .012, 1, off='x', weight=.6)); out.append(tube('latchwire', [tuple(go(ac, p)) for p in ((.73, .50, .16), (.80, .46, .16), (.80, .46, -.16), (.73, .50, -.16))], .018, steel('dark'), 5, weight=.6)); out.append(rbox('hinge', (.04, .14, .46), ac @ C(-.70, .82, 0), gr, .012, 1, off='X', weight=.5))
    # the crate: slats on two frames, its lid not quite on
    cr = C(2.35, B, .98) @ R(0, -.09, 0); W, Hh, D = 2.30, 1.02, 1.32; pale = (1.18, 1.12, 1.0)
    for i in range(3):
        o = board('slF%d' % i, (W, .315, .07), cr @ C(0, .165 + i * .34, D / 2), i + 2, 'x', 2. + i, tint=pale, bevel=.012, off='zxX', weight=.55); out.append(o)
        for s in (-1, 1): 
            o = board('slS%d%d' % (i, s), (D, .315, .07), cr @ C(s * W / 2, .165 + i * .34, 0) @ R(0, s * PI / 2, 0), i + 5, 'x', 4. + i, tint=pale, bevel=.012, off='zxX', weight=.45)
            if s > 0: o['twin'] = 'slS%d-1' % i
            out.append(o)
    for s in (-1, 1):
        o = board('po%d' % s, (.20, 1.0, .06), cr @ C(s * (W / 2 - .12), .505, D / 2 + .055), 7, 'y', 1, tint=pale, bevel=.012, off='zy', weight=.55)
        if s > 0: o['twin'] = 'po-1'
        out.append(o)
    for i in range(4): out.append(board('lid%d' % i, (W + .10, .06, D / 4 - .012), cr @ C([.03, -.02, .05, 0][i], Hh + .04 + [0, .012, .004, .02][i], -D / 2 + D / 8 + i * D / 4 + .04) @ R(0, [0, .01, -.012, .03][i], 0), i, 'x', 1 + i, tint=pale, bevel=.012, off='y' if i in (0, 3) else 'y', weight=.5))
    P = [disc(tuple(go(cr, (s * (W / 2 - .12) + d, .165 + i * .34, 0)) - np.array((0, 0, 0))), .024, 6, 0, 'z') for i in range(3) for s in (-1, 1) for d in (-.05, .05)]; nails = []
    for i in range(3):
        for s in (-1, 1):
            for d in (-.05, .05):
                c, u = disc((s * (W / 2 - .12) + d, .165 + i * .34, D / 2 + .0865), .022, 6, 0, 'z'); nails.append(([tuple(go(cr, p)) for p in c], [(.4 + .2 * a, b) for a, b in u]))
    out.append(decal('crnails', *zip(*nails), 'cut'))
    # rags: one thrown over the crate's corner, one heap beside it
    n = sheet('rag', deep=1.); nx, nz = 20, 16; P = []
    for i in range(nx + 1):
        for j in range(nz + 1):
            u, v = i / nx, j / nz; x = -1.0 + 1.15 * u + .10 * math.sin(v * 5 + 1); s = v * 1.45; edge = .62; r = np.random.default_rng(1); fold = .045 * math.sin(u * 17 + 1.3 * math.sin(v * 4)) + .03 * math.sin(u * 31 + v * 3)
            if s < edge: y, z = Hh + .092 + abs(fold) * .5 + .02 * math.sin(v * 21 + u * 5), D / 2 + .065 - edge + s
            else: k = s - edge; y = Hh + .092 - max(0, k - .03) - .012; z = D / 2 + .125 + (.5 + fold / .06) * .05 * min(1, k * 4) + .02 * k; x += .05 * math.sin(k * 6) * (u - .5)
            P.append(tuple(go(cr, (x + .25, y + (.04 * math.sin(u * 5) if s > edge else 0) * v, z))))
    F = [[i * (nz + 1) + j, i * (nz + 1) + j + 1, (i + 1) * (nz + 1) + j + 1, (i + 1) * (nz + 1) + j] for i in range(nx) for j in range(nz)]; out.append(mesh('rag1', P, F, n, uv=[[(((q // (nz + 1)) / nx) * .55, (q % (nz + 1)) / nz * .62) for q in f] for f in F], angle=180, weighted=False, weight=.55))
    g, h2 = 22, 18; P = []; c0 = (-.25, .85)
    for i in range(g + 1):
        for j in range(h2 + 1):
            u, v = i / g * 2 - 1, j / h2 * 2 - 1; ro = math.hypot(u, v); a = math.atan2(v, u); x, z = u * (.62 + .10 * math.sin(a * 3 + 1)), v * (.48 + .08 * math.sin(a * 4)); y = .21 * max(0, 1 - ro ** 2) ** .55 * (1 + .30 * math.sin(u * 5 + 1 + v * 2)) + .075 * abs(math.sin(u * 5.5 + 2.2 * math.sin(v * 3 + .5))) * min(1, max(0, 1.25 - ro) * 3); P.append((c0[0] + x, B + .008 + max(y, 0), c0[1] + z))
    F = [[i * (h2 + 1) + j, i * (h2 + 1) + j + 1, (i + 1) * (h2 + 1) + j + 1, (i + 1) * (h2 + 1) + j] for i in range(g) for j in range(h2)]; F = [f for f in F if any(P[q][1] > B + .012 for q in f)]; out.append(mesh('rag2', P, F, sheet('rag', (1.0, .62, .44), deep=1.), uv=[[(.3 + (q // (h2 + 1)) / g * .6, .3 + (q % (h2 + 1)) / h2 * .5) for q in f] for f in F], angle=180, weighted=False, weight=.5))
    # inside, dark: nobody may look through between the boards
    return dict(objects=out, weight=.62)

# ── the loading block and its cartridge ──────────────────────────────────────
def block():
    X0, X1, Z0, Z1, H = -3.75, -.65, 1.62, 2.12, .22; r, deep, n = .065, .15, 12; b = .022; V, F, U = [], [], []; idx = {}
    def pt(p): 
        k = tuple(round(q, 5) for q in p)
        if k not in idx: idx[k] = len(V); V.append(p)
        return idx[k]
    def uv(p, side=0): t = (p[2] - Z0) + .22 if side == 0 else .72 + (H - p[1]) if side > 0 else p[1] - 0.; return (min(max((p[0] - X0) / 3.1, .002), .998), 1 - min(max(t, .003), .937) / .94)
    def face(ps, side=0): F.append([pt(p) for p in ps]); U.append([uv(p, side) for p in ps])
    xs = [X0 + b, -3.70] + [-3.70 + .3 * i for i in range(1, 11)] + [X1 - b]; xs = sorted({round(x, 4) for x in xs}); zs = [Z0 + b, 1.76 - .11, 1.87, 1.98 + .11, Z1 - b]; walls = []
    for i in range(len(xs) - 1):
        for j in range(4):
            a, c, e, f = xs[i], xs[i + 1], zs[j], zs[j + 1]; m = ((a + c) / 2, (e + f) / 2)
            if j in (1, 2) and abs(c - a - .3) < .01:
                cx, cz = m; ring = [(cx + r * math.sin(2 * PI * k / n), H, cz + r * math.cos(2 * PI * k / n)) for k in range(n)]; co = [(c, H, f), (c, H, e), (a, H, e), (a, H, f)]; co = {0: (c, H, f), 1: (c, H, e), 2: (a, H, e), 3: (a, H, f)}        # k = 0 looks to +z, then +x
                for k in range(n):
                    q = k * 4 // n; face([ring[k], co[q], ring[(k + 1) % n]])
                for q in range(4): k = (q * n // 4); face([ring[k], co[(q - 1) % 4], co[q]])
                walls.append((cx, cz))
            else: face([(a, H, e), (a, H, f), (c, H, f), (c, H, e)])
    A = [(X0, Z0), (X0, Z1), (X1, Z1), (X1, Z0)]; T = [(X0 + b, Z0 + b), (X0 + b, Z1 - b), (X1 - b, Z1 - b), (X1 - b, Z0 + b)]
    for k in range(4):
        p, q, s, t = A[k], A[(k + 1) % 4], T[k], T[(k + 1) % 4]; sd = [0, 1, 0, -1][k]; face([(s[0], H, s[1]), (p[0], H - b, p[1]), (q[0], H - b, q[1]), (t[0], H, t[1])], sd if sd else 0)
        if k == 3: continue
        face([(p[0], H - b, p[1]), (p[0], 0, p[1]), (q[0], 0, q[1]), (q[0], H - b, q[1])], sd) if sd else None
    out = [mesh('block', V, F, sheet('block', edge=.4), uv=U, angle=30)]
    for s, x in ((-1, X0), (1, X1)): z0, z1 = (Z0, Z1); q = [(x, 0, z0), (x, 0, z1), (x, H - b, z1), (x, H - b, z0)]; q = q if s < 0 else q[::-1]; out.append(mesh('blockend%d' % s, q, [(0, 1, 2, 3)], sheet('planks', (1.2, 1.1, 1.)), uv=[[(.3 + (p[2] - 1.87) / 8, .055 + p[1] / 9) for p in q]], weighted=False, weight=.8))
    out.append(mesh('blockback', [(X0, 0, Z0), (X0, H - b, Z0), (X1, H - b, Z0), (X1, 0, Z0)], [(0, 1, 2, 3)], sheet('block'), uv=[[uv((X0, 0, Z0), -1), uv((X0, H - b, Z0), -1), uv((X1, H - b, Z0), -1), uv((X1, 0, Z0), -1)]], weighted=False, weight=.3))
    n_ = Mix('bore'); dark = n_.done(n_.mix(lin(30, 19, 12), lin(96, 64, 38), n_.step(n_.xyz(n_.room())[1], .10, .215)), .7)
    for i, (x, z) in enumerate(walls):
        o = lathe('bore%d' % i, [(0, 0), (r, 0), (r, deep)], C(x, H - deep, z), dark, n, 40, weight=.8); bm = o.data; bm.flip_normals()
        if i: o['twin'] = 'bore0'
        out.append(o)
    return dict(objects=out, weight=1.25, holes=dict(floor=round(H - deep, 3), radius=r))
def round_():
    m = C(); out = [lathe('case', [(.040, .004), (.052, .0), (.0575, .005), (.0575, .018), (.050, .024), (.050, .032), (.0565, .040), (.0550, .185), (.0525, .200), (.0400, .228), (.0395, .262), (.0375, .265)], m, brass('case'), 14, 35, weight=1.6), lathe('nose', [(.0365, .262), (.0370, .268), (.0355, .295), (.0290, .320), (.0190, .335), (.0080, .3395), (0, .340)], m, copper(), 14, 80, weight=1.6)]
    n = Mix('foot'); c = n.mix(n.new_mix(lin(196, 150, 76), n.add(.75, n.mul(n.noise(20, None, 3, .6, 0, 1), .4))), lin(48, 34, 20), n.xyz(n.pic('stamp', data=True))[0]); k = 14; V = [(.040 * math.sin(2 * PI * i / k), .004, .040 * math.cos(2 * PI * i / k)) for i in range(k)]; F = [list(range(k))[::-1]]; out.append(mesh('foot', V, F, n.done(c, .35, 1.), uv=[[(.5 + V[i][0] / .08, .5 + V[i][2] / .08) for i in F[0]]], weighted=False, weight=2.6))
    out.append(lathe('primer', [(.0145, .0), (0, .0008)], C(0, .0035, 0) @ R(PI, 0, 0), copper(), 8, weight=1.)); return dict(objects=out, weight=2., alone=True, frame='own')

def trims():
    """The swatches other meshes lie on: baked, not written."""
    out = []
    for i, (n, w, h) in enumerate((('stroke', 1.6, .05), ('print', 2.8, .03), ('ink', .3, .3), ('hole', .16, .16), ('screw', .2, .2), ('cut', .6, .03))):
        W = {'stroke': 1., 'print': 1.1, 'ink': .9, 'hole': 1.5, 'screw': 1.6, 'cut': .7}[n]; hh = max(h, .07) if n in ('stroke', 'print', 'cut') else h; o = mesh('sw_' + n, [(0, i * 9., 0), (w, i * 9., 0), (w, i * 9. + hh, 0), (0, i * 9. + hh, 0)], [(0, 1, 2, 3)], screwhead() if n == 'screw' else swatch(n), C(0, 60, 0), uv=[[(0, 0), (1, 0), (1, 1), (0, 1)]], weighted=False, weight=W); out.append(o)
    return dict(objects=out, weight=1., alone=True)

ALL = {'GS_Top': top, 'GS_Mat': mat, 'GS_Shelf': shelf, 'GS_BoardTools': boardtools, 'GS_Board': pegboard, 'GS_DrawerFront': drawerfront, 'GS_DrawerBox': drawerbox, 'GS_Divider': divider, 'GS_Face': face, 'GS_Legs': legs, 'GS_Block': block, 'GS_Round': round_, '_trim': trims}
