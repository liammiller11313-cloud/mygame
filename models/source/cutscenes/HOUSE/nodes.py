"""What things are made of: Principled materials out of nodes, fed by G, T, K (geo.py) and by the place in the room.
A tiny language over the nodes, so that a paint is a few lines."""
import bpy, os
import numpy as np
from geo import rgb

class X:
    """A socket one can reckon with."""
    def __init__(s, t, o): s.t, s.o = t, o
    def _m(s, op, *a): return s.t.math(op, s, *a)
    def __add__(s, b): return s._m('ADD', b)
    __radd__ = __add__
    def __sub__(s, b): return s._m('SUBTRACT', b)
    def __rsub__(s, b): return s.t.math('SUBTRACT', b, s)
    def __mul__(s, b): return s._m('MULTIPLY', b)
    __rmul__ = __mul__
    def __truediv__(s, b): return s._m('DIVIDE', b)

class Tree:
    def __init__(s, name):
        s.m = bpy.data.materials.new(name); s.m.use_nodes = True; s.nt = s.m.node_tree; s.nt.nodes.clear(); s.memo = {}
        s.G, s.T, s.K, s.Q = (s.attr(a) for a in 'GTKP')
        geo = s.n('ShaderNodeNewGeometry'); p = X(s, geo.outputs['Position']); x, y, z = s.split(p); s.P = s.join(x, z, y * -1); s.x, s.y, s.z = x, z, y * -1
        s.k0, s.k1, s.k2 = s.split(s.K)
    def n(s, kind, **k):
        n = s.nt.nodes.new(kind)
        for a, b in k.items(): setattr(n, a, b)
        return n
    def put(s, sock, v):
        if isinstance(v, X): s.nt.links.new(v.o, sock)
        elif hasattr(v, '__len__'):
            sock.default_value = tuple(v) + ((1,) if len(sock.default_value) == 4 and len(v) == 3 else ())
        else:
            try: sock.default_value = v
            except (TypeError, ValueError): sock.default_value = (v, v, v, 1) if len(sock.default_value) == 4 else (v, v, v)
    def attr(s, a): return X(s, s.n('ShaderNodeAttribute', attribute_name=a).outputs['Vector'])
    def math(s, op, *a, clamp=False):
        n = s.n('ShaderNodeMath', operation=op, use_clamp=clamp)
        for i, v in enumerate(a): s.put(n.inputs[i], v)
        return X(s, n.outputs[0])
    def split(s, v): n = s.n('ShaderNodeSeparateXYZ'); s.put(n.inputs[0], v); return [X(s, o) for o in n.outputs]
    def join(s, *a):
        n = s.n('ShaderNodeCombineXYZ')
        for i, v in enumerate(a): s.put(n.inputs[i], v)
        return X(s, n.outputs[0])
    def scale(s, v, k):
        n = s.n('ShaderNodeVectorMath', operation='MULTIPLY'); s.put(n.inputs[0], v); s.put(n.inputs[1], k if hasattr(k, '__len__') or isinstance(k, X) else (k, k, k)); return X(s, n.outputs[0])
    def shift(s, v, k):
        n = s.n('ShaderNodeVectorMath', operation='ADD'); s.put(n.inputs[0], v); s.put(n.inputs[1], k); return X(s, n.outputs[0])
    def far(s, v, c): n = s.n('ShaderNodeVectorMath', operation='DISTANCE'); s.put(n.inputs[0], v); s.put(n.inputs[1], c); return X(s, n.outputs['Value'])
    def noise(s, v, k=1., detail=2., rough=.5, bend=0.):
        """0..1, spread wide enough to use."""
        n = s.n('ShaderNodeTexNoise'); s.put(n.inputs['Vector'], s.scale(v, k)); n.inputs['Scale'].default_value = 1; n.inputs['Detail'].default_value = detail; n.inputs['Roughness'].default_value = rough; n.inputs['Distortion'].default_value = bend
        return s.S(X(s, n.outputs[0]), .22, .78, soft=False)
    def cells(s, v, k=1., edge=False, rnd=1.):
        n = s.n('ShaderNodeTexVoronoi', feature='DISTANCE_TO_EDGE' if edge else 'F1'); s.put(n.inputs['Vector'], s.scale(v, k)); n.inputs['Scale'].default_value = 1; n.inputs['Randomness'].default_value = rnd; return X(s, n.outputs['Distance'])
    def S(s, x, a, b, soft=True):
        n = s.n('ShaderNodeMapRange', interpolation_type='SMOOTHSTEP' if soft else 'LINEAR', clamp=True); s.put(n.inputs['Value'], x); s.put(n.inputs['From Min'], a); s.put(n.inputs['From Max'], b); return X(s, n.outputs[0])
    def mix(s, a, b, f, kind='MIX'):
        n = s.n('ShaderNodeMix', data_type='RGBA', blend_type=kind); c = [i for i in n.inputs if i.type == 'RGBA']; s.put(n.inputs[0], f); s.put(c[0], a); s.put(c[1], b); return X(s, next(o for o in n.outputs if o.type == 'RGBA'))
    def lit(s, c, k):
        """A color times a number."""
        return s.scale(c, s.join(k, k, k) if isinstance(k, X) else k) if isinstance(c, X) else s.scale(s.join(*c), s.join(k, k, k) if isinstance(k, X) else k)
    def edge(s, d=.05):
        """1 where two faces meet outward."""
        if ('e', d) not in s.memo: n = s.n('ShaderNodeAmbientOcclusion', inside=True, only_local=True, samples=2); n.inputs['Distance'].default_value = d; s.memo['e', d] = s.S(X(s, n.outputs['AO']), .97, .45, soft=False)
        return s.memo['e', d]
    def nook(s, d=.2):
        """1 where dust stays."""
        if ('n', d) not in s.memo: n = s.n('ShaderNodeAmbientOcclusion', samples=2); n.inputs['Distance'].default_value = d; s.memo['n', d] = s.S(X(s, n.outputs['AO']), .9, .3, soft=False)
        return s.memo['n', d]
    def image(s, path, v=None):
        n = s.n('ShaderNodeTexImage', extension='EXTEND'); n.image = path; n.interpolation = 'Cubic'; s.put(n.inputs['Vector'], v if v is not None else s.Q); return X(s, n.outputs['Color'])
    def done(s, color, rough=.5, metal=0., high=None, strong=1.):
        """high: a height in studs."""
        b = s.n('ShaderNodeBsdfPrincipled'); o = s.n('ShaderNodeOutputMaterial'); s.nt.links.new(b.outputs[0], o.inputs[0])
        s.put(b.inputs['Base Color'], color); s.put(b.inputs['Roughness'], rough); s.put(b.inputs['Metallic'], metal)
        if high is not None:
            u = s.n('ShaderNodeBump'); u.inputs['Strength'].default_value = strong; u.inputs['Distance'].default_value = 1; s.put(u.inputs['Height'], high); s.nt.links.new(u.outputs[0], b.inputs['Normal'])
        return s.m

BARE = rgb(142, 104, 68)          # the wood under the paint

def white(marks=None):
    """Old white paint: brushed on many times, yellow in the corners, gone from the edges here and there. k0: how worn, k1: how dirty."""
    t = Tree('Marked' if marks else 'White'); streak = t.noise(t.G, (1.6, 34, 34), 2); wide = t.noise(t.G, (.5, 1.6, 1.6), 2)
    col = t.lit(t.T, 1.02 + .10 * wide + .05 * (streak - .5)); col = t.mix(col, rgb(196, 170, 122), t.S(t.noise(t.P, .9, 3), .55, 1.) * .22)
    lumps = t.noise(t.P, 6.5, 3, .55); big = t.noise(t.P, 1.3, 2)
    e = t.edge(.045); q = e * .62 + lumps * .60 + (big - .5) * .85 + t.k0 * .16; c = t.S(q, 1.16, 1.22); rim = t.S(q, 1.08, 1.19)
    under = t.mix(BARE, rgb(150, 166, 150), t.S(t.noise(t.P, 24, 2), .5, .62)); under = t.lit(under, .75 + .4 * streak)
    dirt = t.S(t.nook(.16) * (.6 + .6 * t.noise(t.P, 5, 3)), .15, 1.1) * (.4 + .6 * t.k1)
    col = t.mix(col, rgb(120, 92, 60), dirt * .42); col = t.mix(col, t.lit(col, .82), rim * .4); col = t.mix(col, under, c)
    if marks:                                                       # pencil on it: a strip of the casing, by its place in the room
        path, x0, x1, y0, y1 = marks; v = t.join((t.x - x0) / (x1 - x0), (t.y - y0) / (y1 - y0), 0); inside = t.S(t.y, y0 - .001, y0, False) * t.S(t.y, y1 + .001, y1, False) * t.S(t.x, x0 - .001, x0, False) * t.S(t.x, x1 + .001, x1, False); col = t.mix(col, t.image(path, v), inside * (1 - c) * .8, 'MULTIPLY')
    # the old paint has broken into fine plates in places
    crack = t.S(t.cells(t.G, (3.2, 11, 11), edge=True), .035, 0.) * t.S(t.noise(t.P, .8, 2), .70, .92); col = t.mix(col, rgb(120, 96, 66), crack * .42)
    return t.done(col, (.4 + .12 * wide) * (1 - c) + .82 * c, 0, .0035 * streak - .010 * c - .004 * crack)

KNOB, FOOT = (7.06, 3.35, -11.2), 0.
def door():
    """Heavy red paint over older coats. Hands round the knob, boots at the foot."""
    t = Tree('Door'); streak = t.noise(t.G, (1.1, 30, 30), 2); grain = t.noise(t.G, (.5, 11, 11), 3, .6, 1.2); wide = t.noise(t.P, .7, 2)
    col = t.lit(t.T, .86 + .24 * wide + .12 * (grain - .5)); lumps = t.noise(t.P, 9, 3, .58)
    foot = t.S(t.y, 1.5, .15); hand = t.S(t.far(t.P, KNOB), 1.05, .15)
    dirt = t.S(t.nook(.2) * (.55 + .7 * t.noise(t.P, 4, 3)), .1, 1.); col = t.mix(col, rgb(48, 22, 18), dirt * .6)
    e = t.edge(.05); w = e * .70 + lumps * .52 + foot * .30 + hand * .16 + (t.noise(t.P, 1.6, 2) - .5) * .75 + t.k0 * .14
    c = t.S(w, 1.16, 1.21); rim = t.S(w, 1.06, 1.18)
    # what boots leave: long light scrapes, and black rubber
    a = t.noise(t.join(t.x * 1.7 + t.y * .8, t.y * 24 - t.x * 5, 3.3), 1, 3, .65); scrape = t.S(a * (.62 + .38 * foot) , .60, .70) * t.S(t.y, 1.35, .35)
    b = t.noise(t.join(t.x * 1.3 - t.y * .9, t.y * 11 + t.x * 4, 9.1), 1, 2); rubber = t.S(b, .66, .80) * t.S(t.y, 1.7, .6)
    dust = t.S(t.y + t.noise(t.P, 3, 3) * .5, .95, .2); col = t.mix(col, rgb(122, 84, 66), dust * .38); col = t.mix(col, rgb(28, 22, 22), rubber * .6); col = t.mix(col, rgb(178, 118, 96), scrape * .6)
    col = t.mix(col, rgb(70, 28, 22), hand * t.noise(t.P, 5, 3) * .55); col = t.mix(col, t.lit(col, .62), rim * .5)
    under = t.mix(BARE, rgb(202, 186, 150), t.S(t.noise(t.P, 20, 2), .42, .56)); col = t.mix(col, under, c)
    return t.done(col, t.math('ADD', .36 + .14 * wide + .3 * foot * lumps + .4 * c, -.1 * hand, clamp=True), 0, .0025 * streak + .0032 * grain - .010 * c - .003 * scrape)

def wood():
    t = Tree('Wood'); warp = t.noise(t.G, (.45, 2.6, 2.6), 3, .55, .4); ring = t.math('SINE', warp * 26) * .5 + .5; fine = t.noise(t.G, (2.5, 60, 60), 2); wide = t.noise(t.P, .8, 2)
    col = t.mix(t.lit(t.T, .66), t.lit(t.T, 1.18), t.S(ring * .7 + fine * .5, .15, 1.05)); col = t.lit(col, .88 + .24 * wide)
    e = t.edge(.05); w = t.S(e * .8 + t.noise(t.P, 8, 3) * .5 + t.k0 * .25, .72, 1.1); col = t.mix(col, t.mix(t.lit(t.T, 1.9), rgb(196, 152, 104), .35), w * .55)
    col = t.mix(col, t.lit(t.T, .28), t.S(t.nook(.18), .2, 1.) * .55)
    return t.done(col, .36 + .2 * fine + .12 * w, 0, .003 * fine + .002 * ring)

def brass(name='Brass', old=0.):
    """k0: how much of it is touched (1 = bright)."""
    t = Tree(name); spots = t.noise(t.P, 7, 4, .6); wide = t.noise(t.P, 1.6, 2)
    tarn = t.S(t.nook(.12) * .9 + spots * .55 + wide * .25 - t.k0 * .45 + old * .30, .38, .95); e = t.edge(.03)
    col = t.mix(t.lit(t.T, 1.15 - .25 * old), t.mix(rgb(86, 58, 28), rgb(74, 74, 48), t.S(spots, .5, .9)), tarn * .85); col = t.mix(col, rgb(238, 202, 124), t.S(e * (.6 + .6 * spots), .45, 1.) * .55)
    return t.done(col, .24 + .34 * tarn + .1 * spots, .92 - .3 * tarn, .0015 * spots)

def plain(name, rough, metal=0., mott=.1, rough2=.1, edge=.3, bump=0., scale=6.):
    """One color with a little life in it: enamel, plastic, iron, rubber, leaves..."""
    t = Tree(name); a = t.noise(t.P, scale, 3); b = t.noise(t.P, 1.3, 2)
    col = t.lit(t.T, 1 - mott + mott * 2 * (a * .5 + b * .5)); col = t.mix(col, t.lit(t.T, 1.7), t.edge(.03) * edge * a); col = t.mix(col, t.lit(t.T, .3), t.S(t.nook(.15), .2, 1.) * .5)
    return t.done(col, rough + rough2 * (a - .5), metal, bump * a)

def cloth():
    t = Tree('Cloth'); gx, gy, _ = t.split(t.G); w = t.noise(t.G, (26, 9, 1), 2) + t.noise(t.G, (9, 26, 1), 2) - 1; a = t.noise(t.P, 3, 3); e = t.edge(.05)
    col = t.lit(t.T, .82 + .3 * a + .08 * w); col = t.mix(col, t.lit(t.T, 1.6), e * .35)
    return t.done(col, .88, 0, .002 * w)

def book():
    """k0: how far up the back (0..1), k1: which of the looks, k2: 1 on the back only."""
    t = Tree('Book'); a = t.noise(t.P, 5, 3); e = t.edge(.03); h = t.k0; col = t.lit(t.T, .84 + .3 * a); col = t.mix(col, t.lit(t.T, 1.7), e * .45 * a)
    band = lambda at, w: t.S(t.math('ABSOLUTE', h - at), w, w * .7)
    b = t.math('MAXIMUM', band(.12, .012), t.math('MAXIMUM', band(.88, .012), band(.16, .006))); label = band(.68, .115); lines = t.S(t.math('SINE', h * 130), .1, .5) * band(.68, .085) * t.S(t.noise(t.G, (1, 14, 1), 1), .3, .4)
    on = t.S(t.k1, .3, .31) * t.k2; two = t.S(t.k1, .62, .63) * t.k2
    col = t.mix(col, rgb(212, 172, 92), b * on * .85); col = t.mix(col, t.mix(rgb(218, 204, 170), rgb(30, 26, 26), lines * .8), label * two * .92); col = t.mix(col, rgb(214, 178, 100), lines * on * (1 - two) * .8)
    return t.done(col, .62 + .2 * a, 0, .002 * a)

def pages():
    t = Tree('Pages'); l = t.noise(t.G, (.4, 90, 90), 1); return t.done(t.mix(rgb(196, 172, 126), rgb(236, 222, 188), l), .9, 0, .003 * l)

def cord():
    """Cotton round a wire: two threads over and under one another. G: along, around."""
    t = Tree('Cord'); x, y, _ = t.split(t.G); a = t.math('SINE', x * 210 + y * 150); b = t.math('SINE', x * 210 - y * 150); w = t.math('MAXIMUM', a, b); fine = t.noise(t.P, 30, 2); old = t.noise(t.P, 3, 3)
    col = t.mix(t.lit(t.T, .45), t.lit(t.T, 1.35), t.S(w, -.2, 1.)); tr = t.S(a - b, 1.2, 1.7); col = t.mix(col, rgb(168, 122, 66), tr * .75); col = t.lit(col, .7 + .45 * old)
    return t.done(col, .85, 0, .003 * w + .001 * fine)

def leaf():
    """G: along the leaf, across it."""
    t = Tree('Leaf'); x, y, _ = t.split(t.K); rib = t.S(t.math('ABSOLUTE', y - .5), .06, .0); side = t.S(t.math('SINE', x * 34 - t.math('ABSOLUTE', y - .5) * 22), .72, 1.) * .5; a = t.noise(t.P, 4, 3)
    col = t.lit(t.T, .75 + .5 * a); col = t.mix(col, rgb(168, 186, 112), rib * .7 + side * .35); col = t.mix(col, rgb(150, 122, 62), t.S(x + (a - .5) * .3, .93, 1.05) * .8)
    return t.done(col, .42 + .15 * a, 0, -.004 * rib - .002 * side)

def soil():
    t = Tree('Soil'); a = t.noise(t.P, 26, 3, .7); return t.done(t.mix(rgb(38, 26, 20), rgb(92, 66, 46), a), .95, 0, .02 * a)

def clay():
    t = Tree('Clay'); a = t.noise(t.P, 5, 4, .6); lime = t.S(t.noise(t.scale(t.P, (2, 3.5, 2)), 1.6, 3), .55, .95); col = t.lit(t.T, .8 + .35 * a); col = t.mix(col, rgb(206, 178, 146), lime * .42); col = t.mix(col, t.lit(t.T, 1.5), t.edge(.03) * .4)
    turn = t.math('SINE', t.y * 130); return t.done(t.mix(col, t.lit(t.T, .4), t.nook(.15) * .5), .85, 0, .0012 * turn + .002 * a)

def tiles():
    """Glazed squares with lines between, by the place on the wall. T is the color of the tile."""
    t = Tree('Tiles'); x, y, _ = t.split(t.G); f = lambda v: t.math('ABSOLUTE', t.math('FRACT', v / .56) - .5); d = t.math('MAXIMUM', f(x), f(y)); g = t.S(d, .435, .465); a = t.noise(t.P, 2.4, 3)
    n = t.n('ShaderNodeTexWhiteNoise'); t.put(n.inputs['Vector'], t.join(t.math('FLOOR', x / .56), t.math('FLOOR', y / .56), 0)); one = X(t, n.outputs['Value'])
    col = t.lit(t.T, .84 + .2 * one + .1 * a); col = t.mix(col, rgb(120, 104, 84), g); return t.done(col, .22 + .55 * g, 0, -.01 * g)

def picture(name, path, rough=.6, weave=0., gloss=0.):
    t = Tree(name); c = t.image(path); r = t.S(X(t, t.n('ShaderNodeRGBToBW').outputs[0]), 0, 1) if False else None
    n = t.n('ShaderNodeRGBToBW'); t.put(n.inputs[0], c); l = X(t, n.outputs[0]); q = t.split(t.P)
    h = .006 * l * weave if weave else None
    return t.done(c, rough, 0, h)

def shade():
    """Linen over a frame, stained by the bulb behind it."""
    t = Tree('Shade'); x, y, _ = t.split(t.G); w = t.noise(t.G, (90, 7, 1), 2) + t.noise(t.G, (7, 90, 1), 2); a = t.noise(t.P, 1.5, 3); col = t.lit(t.T, .74 + .16 * w + .1 * a)
    return t.done(col, .9, 0, .002 * w)

def ball():
    """A basketball: pebbled, with its black lines; worn pale where it hits the ground. By the place on the ball."""
    t = Tree('Ball'); n = t.n('ShaderNodeVectorMath', operation='SUBTRACT'); t.put(n.inputs[0], t.P); n.inputs[1].default_value = (-9.45, 6.27, -10.34); d = X(t, n.outputs[0]); r = t.n('ShaderNodeVectorRotate', rotation_type='EULER_XYZ'); t.put(r.inputs['Vector'], d); r.inputs['Rotation'].default_value = (.4, .6, .3); x, y, z = t.split(X(t, r.outputs[0]))
    ab = lambda v: t.math('ABSOLUTE', v); c = t.math('SQRT', y * y + z * z); w = t.math('MINIMUM', t.math('MINIMUM', ab(x), ab(y)), ab(ab(z) - (.17 + (x * x) * .85))); line = t.S(w, .019, .012); peb = t.cells(t.P, 34); a = t.noise(t.P, 4, 3)
    col = t.lit(t.T, .75 + .45 * a); col = t.mix(col, rgb(206, 140, 92), t.S(a, .6, .95) * .35); col = t.mix(col, rgb(26, 20, 18), line); return t.done(col, .7, 0, -.012 * peb - .008 * line)
def knit():
    t = Tree('Knit'); x, y, _ = t.split(t.G); a = t.math('ABSOLUTE', t.math('FRACT', y * 14) - .5); v = t.math('SINE', (x + a * .06) * 130) * .5 + .5; n = t.noise(t.P, 12, 3); h = v * .6 + (1 - a * 2) * .4
    return t.done(t.lit(t.T, .5 + .6 * h + .2 * (n - .5)), .95, 0, .012 * h)
def towel():
    t = Tree('Towel'); x, y, _ = t.split(t.G); f = t.math('FRACT', y / .56 + 0); n = t.noise(t.P, 20, 2); s = t.S(t.math('SINE', x * 26), .55, .7) * t.S(t.math('SINE', x * 5.2), -.2, .1); col = t.mix(t.T, RED_, s * .85); return t.done(t.lit(col, .85 + .25 * n), .95, 0, .004 * n)
RED_ = rgb(168, 60, 48)

# how many texels wide each picture comes out in the file: they are brought down to that first, so that thin lines stay lines
WIDE = dict(hills=270, boat=190, family=175, dog=130, map=215, clock=185, calendar=225, kidhouse=74, kidfamily=54, kidwally=60, shopping=34, cereal=44, boxgame=74, photo=52, globe=130, marks=60)
def fitted(paint, name):
    im = bpy.data.images.load(os.path.join(paint, name + '.png'), check_existing=True); w, h = im.size; W = min(w, WIDE.get(name, w)); H = max(1, round(h * W / w)); a = np.empty(w * h * 4, np.float32); im.pixels.foreach_get(a); a = a.reshape(h, w, 4)[..., :3].astype(np.float64)
    def down(a, n):                          # each new texel is the mean of all it covers, a little sharpened
        m = a.shape[0]; c = np.concatenate([np.zeros((1,) + a.shape[1:]), np.cumsum(a, 0)]); e = np.arange(n + 1) * m / n; i = np.minimum(e.astype(int), m - 1); f = (e - i)[:, None, None]; v = c[i] + (c[i + 1] - c[i]) * f; return (v[1:] - v[:-1]) * n / m
    b = down(down(a, H).transpose(1, 0, 2), W).transpose(1, 0, 2); s = b.copy(); s[1:-1, 1:-1] += .35 * (b[1:-1, 1:-1] - (b[:-2, 1:-1] + b[2:, 1:-1] + b[1:-1, :-2] + b[1:-1, 2:]) / 4)
    f = os.path.join(paint, '..', 'work', 'fit_' + name + '.png'); o = bpy.data.images.new('fit_' + name, W, H, alpha=False, float_buffer=False); px = np.ones((H, W, 4), np.float32); px[..., :3] = np.clip(s, 0, 1); o.colorspace_settings.name = 'sRGB'; o.pixels.foreach_set(px.ravel()); o.filepath_raw = f; o.file_format = 'PNG'; o.save(); bpy.data.images.remove(o); return bpy.data.images.load(f, check_existing=False)

def make(paint):
    P = lambda f: fitted(paint, f[:-4])
    m = dict(white=white(), marked=white((P('marks.png'), 6.28, 6.70, 2.4, 5.0)), door=door(), wood=wood(), brass=brass(), oldbrass=brass('OldBrass', 1.), cloth=cloth(), book=book(), pages=pages(), cord=cord(), ball=ball(), knit=knit(), towel=towel(), leaf=leaf(), soil=soil(), clay=clay(), tiles=tiles(), shade=shade(),
             enamel=plain('Enamel', .22, 0, .05, .08, .25), glazed=plain('Glazed', .16, 0, .14, .06, .2, .002, 3.), iron=plain('Iron', .5, .6, .2, .2, .5, .002, 9.), steel=plain('Steel', .3, .95, .08, .15, .5),
             rubber=plain('Rubber', .8, 0, .1, .1, .3), plastic=plain('Plastic', .4, 0, .04, .08, .2), card=plain('Card', .85, 0, .1, .1, .5, .001, 12.), paper=plain('Paper', .9, 0, .05, .05, .2), fruit=plain('Fruit', .45, 0, .12, .1, 0, .0025, 30.),
             dark=plain('Dark', .9, 0, .0, .0, 0.))
    for f in sorted(os.listdir(paint)):
        if f.endswith('.png') and f != 'marks.png': k = f[:-4]; m['pic_' + k] = picture('Pic_' + k, P(f), .5 if k in ('hills', 'boat', 'family', 'dog') else .8, 1. if k in ('hills', 'boat', 'family', 'dog') else 0.)
    return m
