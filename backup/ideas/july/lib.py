import bpy, bmesh, math, os, random, sys
import numpy as np
from mathutils import Vector, Matrix
HERE = os.path.dirname(os.path.abspath(__file__)); F = HERE + '/fonts/'
V = Vector; pi = math.pi
def begin():
    bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene; sc.render.engine = 'CYCLES'; sc.cycles.device = 'CPU'
    return sc
def link(o): bpy.context.scene.collection.objects.link(o); return o
def finish(me, name, mat, bevel=0, seg=2, sharp=38, wn=True, sub=0):
    o = link(bpy.data.objects.new(name, me))
    if mat is not None: me.materials.clear(); me.materials.append(mat)
    if bevel:
        m = o.modifiers.new('b', 'BEVEL'); m.width = bevel; m.segments = seg; m.limit_method = 'ANGLE'; m.angle_limit = math.radians(32); m.harden_normals = False
    if sub: m = o.modifiers.new('s', 'SUBSURF'); m.levels = m.render_levels = sub
    if bevel or sub:
        dg = bpy.context.evaluated_depsgraph_get(); me2 = bpy.data.meshes.new_from_object(o.evaluated_get(dg)); o.modifiers.clear(); o.data = me2; me = me2
    me.polygons.foreach_set('use_smooth', [True] * len(me.polygons)); me.set_sharp_from_angle(angle=math.radians(sharp))
    if wn: m = o.modifiers.new('w', 'WEIGHTED_NORMAL'); m.keep_sharp = True
    return o
def mesh(vs, fs, name, mat, **k):
    me = bpy.data.meshes.new(name); me.from_pydata([tuple(v) for v in vs], [], fs); bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-6); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(me); bm.free(); me.update(); return finish(me, name, mat, **k)
def basis(d, up=(0, 0, 1)):
    d = V(d).normalized(); u = V(up); u = u - d * u.dot(d)
    if u.length < 1e-4: u = V((0, 1, 0)); u = u - d * u.dot(d)
    u.normalize(); r = d.cross(u); return r, u, d
def rings(R, name, mat, cap=True, closed=False, **k):
    n = len(R[0]); vs = [p for r in R for p in r]; fs = []; m = len(R)
    for i in range(m if closed else m - 1):
        for j in range(n): a = i * n; b = ((i + 1) % m) * n; q = (j + 1) % n; fs.append((a + j, a + q, b + q, b + j))
    if cap and not closed: fs.append(tuple(range(n))[::-1]); fs.append(tuple((m - 1) * n + j for j in range(n)))
    return mesh(vs, fs, name, mat, **k)
def lathe(prof, mat, at=(0, 0, 0), axis=(0, 1, 0), seg=40, name='lathe', cap=True, up=(0, 0, 1), **k):
    """prof [(along, r)]"""
    r, u, d = basis(axis, up); at = V(at); R = []
    for h, q in prof: q = max(q, 1e-5); R.append([at + d * h + (r * math.cos(t) + u * math.sin(t)) * q for t in [2 * pi * i / seg for i in range(seg)]])
    return rings(R, name, mat, cap=cap, **k)
def cyl(a, b, r, mat, bev=.006, seg=28, name='cyl', r2=None):
    a, b = V(a), V(b); L = (b - a).length; r2 = r if r2 is None else r2; bev = min(bev, r * .45, L * .45)
    return lathe([(0, r - bev), (bev * .3, r - bev * .3), (bev, r), (L - bev, r2), (L - bev * .3, r2 - bev * .3), (L, r2 - bev)], mat, a, b - a, seg, name)
def smooth(P, n=8, closed=False):
    P = [V(p) for p in P]; out = []; m = len(P)
    for i in range(m if closed else m - 1):
        g = (lambda j: P[j % m]) if closed else (lambda j: P[max(0, min(m - 1, j))]); a, b, c, d = g(i - 1), g(i), g(i + 1), g(i + 2)
        for j in range(n): t = j / n; out.append(.5 * ((2 * b) + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    if not closed: out.append(P[-1])
    return out
def tube(P, r, mat, seg=14, name='tube', closed=False, cap=True, flat=None, up=None, **k):
    """r a number, list or f(s 0..1); flat=(a, b): scale of the ring across/up"""
    P = [V(p) for p in P]; m = len(P); T = []
    for i in range(m):
        a = P[i - 1] if i or closed else P[0]; b = P[(i + 1) % m] if i < m - 1 or closed else P[-1]; T.append((b - a).normalized())
    u = basis(T[0], up or (0, 0, 1))[1]; R = []; fl = flat or (1, 1)
    for i in range(m):
        if up: u = basis(T[i], up)[1]
        else: u = (u - T[i] * u.dot(T[i])).normalized()
        s = T[i].cross(u); q = r(i / (m - 1)) if callable(r) else r[i] if hasattr(r, '__len__') else r
        R.append([P[i] + (s * math.cos(t) * fl[0] + u * math.sin(t) * fl[1]) * q for t in [2 * pi * j / seg for j in range(seg)]])
    return rings(R, name, mat, cap=cap, closed=closed, **k)
def box(size, at, mat, bev=.012, rot=None, seg=3, name='box', taper=None):
    x, y, z = [s / 2 for s in size]; vs = [V((sx * x, sy * y, sz * z)) for sx in (-1, 1) for sy in (-1, 1) for sz in (-1, 1)]
    if taper: vs = [taper(v) for v in vs]
    M = Matrix.Translation(at) @ (rot.to_4x4() if rot else Matrix.Identity(4)); vs = [M @ v for v in vs]
    return mesh(vs, [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)], name, mat, bevel=bev, seg=seg)
def rx(d): return Matrix.Rotation(math.radians(d), 3, 'X')
def ry(d): return Matrix.Rotation(math.radians(d), 3, 'Y')
def rz(d): return Matrix.Rotation(math.radians(d), 3, 'Z')
def rnd(P, r, n=5):
    """corners rounded, 2d"""
    out = []; m = len(P); r = r if hasattr(r, '__len__') else [r] * m
    for i in range(m):
        p = V((*P[i], 0)); a = V((*P[i - 1], 0)) - p; b = V((*P[(i + 1) % m], 0)) - p; la, lb = a.length, b.length; a.normalize(); b.normalize(); q = min(r[i], la * .48, lb * .48)
        if q < 1e-5: out.append((p.x, p.y)); continue
        s, e = p + a * q, p + b * q
        for j in range(n + 1): t = j / n; w = s * (1 - t) ** 2 + p * 2 * t * (1 - t) + e * t * t; out.append((w.x, w.y))
    return out
def plate(L, place, lo, hi, mat, bev=.006, holes=(), name='plate', seg=2, cut=0, **k):
    """outline (a, b) pushed from h=lo to hi; place(a, b, h) -> point"""
    cu = bpy.data.curves.new(name, 'CURVE'); cu.dimensions = '2D'; cu.fill_mode = 'BOTH'
    for Q in [L, *holes]:
        s = cu.splines.new('POLY'); s.points.add(len(Q) - 1); s.use_cyclic_u = True
        for p, q in zip(s.points, Q): p.co = (*q, 0, 1)
    cu.extrude = max((hi - lo) / 2 - bev, 1e-5); cu.bevel_depth = bev; cu.bevel_resolution = seg; cu.offset = -bev
    return frm(cu, place, (lo + hi) / 2, name, mat, cut, **k)
def frm(cu, place, mid, name, mat, cut=0, **k):
    o = link(bpy.data.objects.new(name, cu)); dg = bpy.context.evaluated_depsgraph_get(); me = bpy.data.meshes.new_from_object(o.evaluated_get(dg)); bpy.data.objects.remove(o)
    bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    if cut:
        bmesh.ops.triangulate(bm, faces=bm.faces)
        for _ in range(6):
            E = [e for e in bm.edges if e.calc_length() > cut]
            if not E: break
            bmesh.ops.subdivide_edges(bm, edges=E, cuts=1); bmesh.ops.triangulate(bm, faces=bm.faces)
    for v in bm.verts: v.co = V(place(v.co.x, v.co.y, v.co.z + mid))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(me); bm.free(); me.materials.clear(); return finish(me, name, mat, **k)
def text(s, size, place, mat, font='oswald700', depth=.002, cut=0, align='CENTER', space=1.0, bev=0):
    cu = bpy.data.curves.new('t', 'FONT'); cu.body = s; cu.size = size; cu.align_x = align; cu.align_y = 'CENTER'; cu.space_character = space; cu.extrude = depth; cu.bevel_depth = bev
    cu.font = bpy.data.fonts.load(font if '/' in font else F + font + '.ttf', check_existing=True); return frm(cu, place, 0, 'text', mat, cut, wn=False)
def star(r, k=.42, n=5, a0=pi / 2): return [((r if i % 2 == 0 else r * k) * math.cos(a0 + pi * i / n), (r if i % 2 == 0 else r * k) * math.sin(a0 + pi * i / n)) for i in range(2 * n)]
def circ(r, n=24, at=(0, 0)): return [(at[0] + r * math.cos(2 * pi * i / n), at[1] + r * math.sin(2 * pi * i / n)) for i in range(n)]
def screw(at, nrm, r, mat, dark, turn=20, dome=.35, slot=True):
    r_, u, d = basis(nrm); at = V(at); lathe([(-.004, r), (r * .15, r), (r * .15 + r * dome * .6, r * .8), (r * .15 + r * dome, r * .4), (r * .15 + r * dome * 1.05, .0005)], mat, at, nrm, 18, 'screw')
    if slot:
        t = math.radians(turn); a = r_ * math.cos(t) + u * math.sin(t); b = d.cross(a); c = at + d * (r * .15 + r * dome * .75); M = Matrix((a, b, d)).transposed(); box((r * 1.7, r * .24, r * .75), c, dark, 0, M)
def coil(a, b, r, turns, wire, mat, seg=8, per=18, name='coil', phase=0):
    a, b = V(a), V(b); q, u, d = basis(b - a); L = (b - a).length; n = int(turns * per)
    return tube([a + d * L * i / n + (q * math.cos(2 * pi * i / per + phase) + u * math.sin(2 * pi * i / per + phase)) * (r(i / n) if callable(r) else r) for i in range(n + 1)], wire, mat, seg, name)
def move(objs, M):
    for o in objs: o.data.transform(M); o.data.update()
class Group:
    """with Group() as g: ...  -> g.o"""
    def __enter__(s): s.b = set(bpy.data.objects); return s
    def __exit__(s, *a): s.o = [o for o in bpy.data.objects if o not in s.b]
def dup(objs, M, mat=None):
    out = []
    for o in objs:
        q = o.copy(); q.data = o.data.copy(); link(q); q.data.transform(M); out.append(q)
        if M.determinant() < 0: q.data.flip_normals()
        if mat: q.data.materials.clear(); q.data.materials.append(mat)
    return out
# ------------------------------------------------------------ materials
class N:
    def __init__(s, name): s.m = bpy.data.materials.new(name); s.m.use_nodes = True; s.t = s.m.node_tree; s.t.nodes.clear(); s.L = s.t.links; s.pos = s.n('ShaderNodeTexCoord').outputs['Object']
    def n(s, k, **a):
        q = s.t.nodes.new(k)
        for x, y in a.items(): setattr(q, x, y)
        return q
    def put(s, sock, v):
        if isinstance(v, bpy.types.NodeSocket): s.L.new(v, sock)
        elif isinstance(v, (tuple, list)) and len(v) == 3 and sock.type == 'RGBA': sock.default_value = (*v, 1)
        else: sock.default_value = v
    def math(s, op, a, b=0, c=None, clamp=False):
        q = s.n('ShaderNodeMath', operation=op, use_clamp=clamp); s.put(q.inputs[0], a); s.put(q.inputs[1], b)
        if c is not None: s.put(q.inputs[2], c)
        return q.outputs[0]
    def step(s, x, a, b, y0=0, y1=1): q = s.n('ShaderNodeMapRange', interpolation_type='SMOOTHSTEP'); s.put(q.inputs[0], x); q.inputs[1].default_value = a; q.inputs[2].default_value = b; q.inputs[3].default_value = y0; q.inputs[4].default_value = y1; return q.outputs[0]
    def noise(s, f, det=4, rough=.6, seed=0, stretch=(1, 1, 1), dist=0, pos=None):
        mp = s.n('ShaderNodeMapping'); s.put(mp.inputs[0], pos or s.pos); mp.inputs['Location'].default_value = (seed * 3.1, seed * 1.7, seed * 2.3); mp.inputs['Scale'].default_value = stretch; q = s.n('ShaderNodeTexNoise'); s.put(q.inputs['Vector'], mp.outputs[0]); q.inputs['Scale'].default_value = f; q.inputs['Detail'].default_value = det; q.inputs['Roughness'].default_value = rough; q.inputs['Distortion'].default_value = dist; return q.outputs[0]
    def mix(s, f, a, b): q = s.n('ShaderNodeMix', data_type='RGBA'); s.put(q.inputs[0], f); s.put(q.inputs[6], a); s.put(q.inputs[7], b); return q.outputs[2]
    def mixf(s, f, a, b): q = s.n('ShaderNodeMix', data_type='FLOAT'); s.put(q.inputs[0], f); s.put(q.inputs[2], a); s.put(q.inputs[3], b); return q.outputs[0]
    def edge(s, w=.02):
        b = s.n('ShaderNodeBevel', samples=4); b.inputs[0].default_value = w; g = s.n('ShaderNodeNewGeometry'); d = s.n('ShaderNodeVectorMath', operation='DOT_PRODUCT'); s.L.new(b.outputs[0], d.inputs[0]); s.L.new(g.outputs['Normal'], d.inputs[1]); return s.math('SUBTRACT', 1, d.outputs['Value'])
    def ao(s, d=.15): a = s.n('ShaderNodeAmbientOcclusion', samples=4); a.inputs['Distance'].default_value = d; return a.outputs['AO']
    def done(s, col, rough, metal=0, bump=None, bs=.3, bd=.01, coat=0, emit=None, es=0, alpha=None, sheen=0, trans=0, ior=1.5):
        p = s.n('ShaderNodeBsdfPrincipled'); s.put(p.inputs['Base Color'], col); s.put(p.inputs['Roughness'], rough); s.put(p.inputs['Metallic'], metal); s.put(p.inputs['Coat Weight'], coat); p.inputs['Coat Roughness'].default_value = .15; p.inputs['IOR'].default_value = ior
        if trans: p.inputs['Transmission Weight'].default_value = trans
        if sheen: p.inputs['Sheen Weight'].default_value = sheen
        if emit is not None: s.put(p.inputs['Emission Color'], emit); s.put(p.inputs['Emission Strength'], es)
        if alpha is not None: s.put(p.inputs['Alpha'], alpha)
        if bump is not None: b = s.n('ShaderNodeBump'); b.inputs['Strength'].default_value = bs; b.inputs['Distance'].default_value = bd; s.put(b.inputs['Height'], bump); s.L.new(b.outputs[0], p.inputs['Normal'])
        o = s.n('ShaderNodeOutputMaterial'); s.L.new(p.outputs[0], o.inputs[0]); return s.m
RUST = (.16, .055, .02); STEEL = (.42, .42, .41)
def metal(name, col, rough=.3, seed=0, dirt=.6, rust=0, brush=None, dent=.25, bright=None, tint=None, soil=(.16, .16, .16), soft=.6):
    q = N(name); n1 = q.noise(5, 5, .65, seed); n2 = q.noise(38, 4, .7, seed + 1, brush or (1, 1, 1)); n3 = q.noise(2.2, 3, .5, seed + 2)
    ao = q.ao(.12); g = q.math('MULTIPLY', q.step(q.math('ADD', q.math('MULTIPLY', q.math('SUBTRACT', 1, ao), 1.6), q.math('MULTIPLY', n1, .9)), .55, .55 + soft), dirt, clamp=True)
    c = q.mix(q.step(n1, .35, .7), tuple(x * .78 for x in col), col)
    if tint: c = tint(q, c)
    c = q.mix(g, c, tuple(x * k for x, k in zip(col, soil))); e = q.step(q.math('MULTIPLY', q.edge(.018), q.step(n2, .3, .6)), .02, .12); c = q.mix(e, c, bright or tuple(min(1, x * 1.35 + .05) for x in col))
    r = q.mixf(q.step(n2, .3, .7), rough * .75, rough * 1.35); r = q.mixf(g, r, .7); m = q.mixf(g, 1.0, .55)
    if rust: k = q.step(q.math('ADD', n1, q.math('MULTIPLY', q.math('SUBTRACT', 1, ao), .5)), 1.0 - rust, 1.12 - rust); c = q.mix(k, c, q.mix(n2, RUST, (.33, .13, .04))); r = q.mixf(k, r, .85); m = q.mixf(k, m, .1)
    return q.done(c, r, m, q.math('ADD', q.math('MULTIPLY', n2, .12), n3), dent, .03)
def paint(name, col, seed=0, under=STEEL, chips=.5, fade=.3, rough=.42, rust=.4, dirt=.6, coat=.15, col2=None, bump=.12):
    """enamel on sheet: faded in patches, chipped to primer/metal at edges, rust round the chips. col2: f(q)->socket for patterned colour"""
    q = N(name); n1 = q.noise(4, 5, .65, seed); n2 = q.noise(22, 6, .72, seed + 1); n3 = q.noise(70, 2, .5, seed + 2); base = col2(q) if col2 else col
    c = q.mix(q.math('MULTIPLY', q.step(n1, .35, .75), fade), base, (.62, .60, .55)); ao = q.ao(.15); d = q.math('SUBTRACT', 1, ao)
    g = q.math('MULTIPLY', q.step(q.math('ADD', q.math('MULTIPLY', d, 1.5), q.math('MULTIPLY', n1, .9)), .55, 1.2), dirt, clamp=True); c = q.mix(g, c, (.035, .022, .014)); r = q.mixf(g, q.mixf(n2, rough * .7, rough * 1.3), .8)
    e = q.edge(.03); w = q.math('ADD', q.math('MULTIPLY', e, 1.7), q.math('ADD', q.math('MULTIPLY', n2, .85), q.math('MULTIPLY', n1, .25))); t = 1.02 - .32 * chips
    halo = q.step(w, t - .045, t); k = q.step(w, t, t + .012); c = q.mix(q.math('MULTIPLY', halo, .7), c, q.mix(rust, (.55, .52, .46), RUST))
    uc = q.mix(q.step(n3, .5 - .35 * rust, .75), under, RUST) if rust else under; c = q.mix(k, c, uc); r = q.mixf(k, r, .42); m = q.mixf(k, 0, .75)
    h = q.math('SUBTRACT', q.math('MULTIPLY', n1, .8), q.math('MULTIPLY', k, .22)); return q.done(c, r, m, h, .5, bump * .1, coat=q.mixf(k, coat, 0))
def wood(name, a=(.23, .10, .04), b=(.09, .035, .014), seed=0, along='Y', rough=.45, coat=.25, worn=.5, light=None):
    q = N(name); st = dict(X=(.08, 1, 1), Y=(1, .08, 1), Z=(1, 1, .08))[along]; big = q.noise(4.5, 3, .55, seed, st, .6); w = q.math('FRACT', q.math('MULTIPLY', big, 9)); w = q.step(q.math('ABSOLUTE', q.math('SUBTRACT', w, .5)), 0, .5); fib = q.noise(60, 3, .6, seed + 1, st); n1 = q.noise(5, 4, .6, seed + 2)
    c = q.mix(q.math('ADD', q.math('MULTIPLY', w, .6), q.math('MULTIPLY', fib, .45)), b, a); e = q.step(q.math('MULTIPLY', q.edge(.03), q.step(n1, .3, .6)), .03, .2); c = q.mix(q.math('MULTIPLY', e, worn), c, light or tuple(min(1, x * 2.2) for x in a))
    g = q.step(q.math('ADD', q.math('MULTIPLY', q.math('SUBTRACT', 1, q.ao(.12)), 1.4), q.math('MULTIPLY', n1, .7)), .6, 1.2); c = q.mix(q.math('MULTIPLY', g, .7), c, (.02, .01, .006)); return q.done(c, q.mixf(fib, rough * .8, rough * 1.4), 0, q.math('ADD', w, fib), .35, .006, coat=coat)
def plain(name, col, rough=.7, metal=0, seed=0, var=.25, dirt=.5, bump=.3, f=30, coat=0, stretch=(1, 1, 1), sheen=0, edge=None):
    q = N(name); n = q.noise(f, 4, .65, seed, stretch); n1 = q.noise(5, 4, .6, seed + 1); c = q.mix(n, tuple(x * (1 - var) for x in col), tuple(min(1, x * (1 + var)) for x in col)); g = q.step(q.math('ADD', q.math('MULTIPLY', q.math('SUBTRACT', 1, q.ao(.1)), 1.4), q.math('MULTIPLY', n1, .8)), .55, 1.2); c = q.mix(q.math('MULTIPLY', g, dirt), c, tuple(x * .12 + .006 for x in col))
    if edge: c = q.mix(q.step(q.math('MULTIPLY', q.edge(.02), q.step(n, .25, .55)), .03, .15), c, edge)
    return q.done(c, rough, metal, n, bump, .004, coat=coat, sheen=sheen)
def glow(name, col, s): q = N(name); return q.done((0, 0, 0), 1, 0, emit=col, es=s)
def ink(name, col, seed=0, worn=.45, rough=.55, f=26):
    q = N(name); n = q.noise(f, 6, .75, seed); return q.done(col, rough, 0, alpha=q.step(n, worn - .06, worn + .02))
def glass(name, col=(1, 1, 1), rough=.05): q = N(name); return q.done(col, rough, 0, trans=1)
# ------------------------------------------------------------ sparks
class Sparks:
    """streaks with colour along them, one mesh"""
    def __init__(s, seed=1): s.v, s.f, s.c = [], [], []; s.r = random.Random(seed)
    def path(s, P, w, cols, gain=1):
        """P points tail -> head, cols [(t, (r, g, b))]"""
        P = [V(p) for p in P]; m = len(P); b = len(s.v)
        for i, p in enumerate(P):
            t = i / (m - 1); d = (P[min(i + 1, m - 1)] - P[max(i - 1, 0)]); q, u, _ = basis(d if d.length > 1e-7 else (0, 0, 1)); ww = w * (.12 + .88 * t ** .7) * (1 if i < m - 1 else .35)
            k = 0
            while k < len(cols) - 2 and t > cols[k + 1][0]: k += 1
            (a, ca), (e, ce) = cols[k], cols[k + 1]; z = min(1, max(0, (t - a) / max(e - a, 1e-6))); col = [(ca[j] * (1 - z) + ce[j] * z) * gain for j in range(3)]
            for j in range(4): h = j * pi / 2; s.v.append(p + (q * math.cos(h) + u * math.sin(h)) * ww); s.c.append((*col, 1))
        for i in range(m - 1):
            for j in range(4): s.f.append((b + i * 4 + j, b + i * 4 + (j + 1) % 4, b + i * 4 + 4 + (j + 1) % 4, b + i * 4 + 4 + j))
        n = b + 4 * (m - 1); s.f.append((n, n + 1, n + 2, n + 3))
    def fly(s, p, v, t0, t1, w, cols, g=1.2, drag=1.2, n=7, gain=1):
        p, v = V(p), V(v); X = lambda t: p + v * ((1 - math.exp(-drag * t)) / drag) + V((0, 0, -g * t * t / 2)); s.path([X(t0 + (t1 - t0) * i / (n - 1)) for i in range(n)], w, cols, gain)
    def ball(s, p, r, col): s.path([V(p) - V((0, 0, r)), V(p) - V((0, 0, r * .5)), p, V(p) + V((0, 0, r * .5)), V(p) + V((0, 0, r))], r, [(0, col), (1, col)]); 
    def dot(s, p, r, col):
        b = len(s.v); p = V(p)
        for d in ((1, 0, 0), (0, 1, 0), (-1, 0, 0), (0, -1, 0), (0, 0, 1), (0, 0, -1)): s.v.append(p + V(d) * r); s.c.append((*col, 1))
        for i in range(4): s.f.append((b + i, b + (i + 1) % 4, b + 4)); s.f.append((b + (i + 1) % 4, b + i, b + 5))
    def dirn(s, axis, spread):
        q, u, d = basis(axis); a = s.r.uniform(0, 2 * pi); z = math.tan(math.radians(spread) * math.sqrt(s.r.random())); return (d + (q * math.cos(a) + u * math.sin(a)) * z).normalized()
    def burst(s, c, R, n, col, w, hot=(1, .9, .7), droop=.12, inner=.18, gain=1, tip=True):
        for i in range(n):
            z = 1 - 2 * (i + .5) / n; a = i * 2.39996; d = V((math.sqrt(1 - z * z) * math.cos(a), math.sqrt(1 - z * z) * math.sin(a), z)); L = R * s.r.uniform(.82, 1.05); pts = [V(c) + d * L * (inner + (1 - inner) * k / 6) + V((0, 0, -droop * R * (k / 6) ** 2)) for k in range(7)]
            s.path(pts, w, [(0, tuple(x * .04 for x in col)), (.55, col), (.93, col), (1, hot)], gain)
            if tip: s.dot(pts[-1], w * 1.9, tuple(gain * (x * .4 + h * 1.4) for x, h in zip(col, hot)))
    def make(s, name='sparks'):
        me = bpy.data.meshes.new(name); me.from_pydata([tuple(v) for v in s.v], [], s.f); a = me.attributes.new('Col', 'FLOAT_COLOR', 'POINT'); a.data.foreach_set('color', np.array(s.c, 'f').ravel()); q = N(name); at = q.n('ShaderNodeAttribute', attribute_name='Col'); e = q.n('ShaderNodeEmission'); q.L.new(at.outputs['Color'], e.inputs[0]); e.inputs[1].default_value = 1; o = q.n('ShaderNodeOutputMaterial'); q.L.new(e.outputs[0], o.inputs[0]); q.m.cycles.emission_sampling = 'NONE'; me.materials.append(q.m); ob = link(bpy.data.objects.new(name, me)); ob.visible_shadow = False; ob.visible_diffuse = False; return ob
GOLD = [(0, (.25, .03, 0)), (.5, (3, .8, .12)), (.9, (9, 4.2, 1.1)), (1, (14, 11, 6))]
def cols(c, hot=(12, 11, 9), k=5): return [(0, tuple(x * .15 for x in c)), (.5, tuple(x * k * .5 for x in c)), (.92, tuple(x * k + .3 for x in c)), (1, hot)]
CR, CW, CB, CG = (1, .06, .04), (1, .85, .6), (.08, .22, 1), (1, .5, .1)
# ------------------------------------------------------------ light, camera, picture
def lamp(at, to, e, size, col, kind='AREA'):
    l = bpy.data.lights.new('L', kind); l.energy = e; l.color = col
    if kind == 'AREA': l.size = size
    else: l.shadow_soft_size = size
    o = link(bpy.data.objects.new('L', l)); o.location = at
    if kind != 'POINT': o.rotation_euler = (V(to) - V(at)).to_track_quat('-Z', 'Y').to_euler()
    if kind == 'SPOT': l.spot_size = math.radians(60); l.spot_blend = .8
    return o
def world(col, s=1):
    w = bpy.data.worlds.new('W'); bpy.context.scene.world = w; w.use_nodes = True; b = w.node_tree.nodes.get('Background') or w.node_tree.nodes.new('ShaderNodeBackground'); b.inputs[0].default_value = (*col, 1); b.inputs[1].default_value = s
def ground(z, fade=(2.2, 6.5), at=(0, 0)):
    q = N('ground'); n = q.noise(3, 6, .7, 1); n2 = q.noise(55, 3, .7, 2); cr = q.noise(1.6, 6, .75, 4); c = q.mix(n, (.022, .018, .016), (.06, .048, .04)); c = q.mix(q.math('MULTIPLY', q.step(n2, .6, .75), .35), c, (.17, .14, .12)); wet = q.step(n, .50, .74)
    crk = q.math('SUBTRACT', 1, q.step(q.math('ABSOLUTE', q.math('SUBTRACT', cr, .5)), 0, .008)); c = q.mix(crk, c, (.004, .003, .003))
    ln = q.n('ShaderNodeVectorMath', operation='DISTANCE'); q.L.new(q.pos, ln.inputs[0]); ln.inputs[1].default_value = (*at, z); a = q.step(ln.outputs['Value'], fade[0], fade[1], 1, 0)
    m = q.done(c, q.mixf(wet, .8, .38), 0, q.math('SUBTRACT', n2, q.math('MULTIPLY', crk, 2)), .4, .02, alpha=a); return mesh([(-30, -30, z), (30, -30, z), (30, 30, z), (-30, 30, z)], [(0, 1, 2, 3)], 'ground', m, wn=False)
def camera(at, to, lens=50, dof=None, fstop=4, shift=(0, 0), roll=0):
    c = bpy.data.cameras.new('C'); c.lens = lens; c.shift_x, c.shift_y = shift; c.clip_start = .01; o = link(bpy.data.objects.new('C', c)); o.location = at; o.rotation_euler = ((V(to) - V(at)).to_track_quat('-Z', 'Y').to_matrix() @ Matrix.Rotation(math.radians(roll), 3, 'Z')).to_euler()
    if dof is not None: c.dof.use_dof = True; c.dof.focus_distance = dof; c.dof.aperture_fstop = fstop
    bpy.context.scene.camera = o; return o
def blur(a, s):
    """gauss by halving"""
    k = 0
    while s > 3: a = np.pad(a, ((0, a.shape[0] % 2), (0, a.shape[1] % 2), (0, 0)), 'edge'); a = (a[::2, ::2] + a[1::2, ::2] + a[::2, 1::2] + a[1::2, 1::2]) / 4; s /= 2; k += 1
    n = int(3 * s) + 1; w = np.exp(-.5 * (np.arange(-n, n + 1) / max(s, .3)) ** 2); w /= w.sum()
    for ax in (0, 1): b = np.pad(a, [(n, n) if i == ax else (0, 0) for i in range(3)], 'edge'); a = sum(w[i] * np.take(b, np.arange(i, i + a.shape[ax]), ax) for i in range(2 * n + 1))
    return a, k
def bloom(img, sc=1):
    H, W = img.shape[:2]; hot = np.maximum(img - .9, 0); hot = np.minimum(hot, 14); out = 0
    for s, g in ((2, .16), (7, .10), (22, .06), (60, .035)):
        b, k = blur(hot, s * sc)
        for _ in range(k): b = up2(b)
        out = out + b[:H, :W] * g
    return img + out
def up2(a):
    b = np.repeat(np.repeat(a, 2, 0), 2, 1); p = np.pad(b, ((1, 1), (1, 1), (0, 0)), 'edge'); return (p[:-2, 1:-1] + p[2:, 1:-1] + p[1:-1, :-2] + p[1:-1, 2:] + 2 * p[1:-1, 1:-1]) / 6
def film(x, ex=1.0):
    x = np.maximum(x, 0) * ex; M1 = np.array([[.59719, .35458, .04823], [.076, .90834, .01566], [.0284, .13383, .83777]]); M2 = np.array([[1.60475, -.53108, -.07367], [-.10208, 1.10813, -.00605], [-.00327, -.07276, 1.07602]])
    x = x @ M1.T * 1.15; x = (x * (x + .0245786) - .000090537) / (x * (.983729 * x + .4329510) + .238081); x = np.clip(x @ M2.T, 0, 1); return np.where(x < .0031308, x * 12.92, 1.055 * x ** (1 / 2.4) - .055)
def backdrop(W, H, kind=1, seed=1):
    """dark warm evening, lamps out of focus"""
    y, x = np.mgrid[0:H, 0:W].astype('f'); u = (x / W - .5) * W / H; v = 1 - y / H; g = np.exp(-((u - .1) ** 2 / .9 + (v - .50) ** 2 / .16)); b = np.stack([.012 + .085 * g, .008 + .036 * g, .008 + .016 * g], -1); r = random.Random(seed)
    for i in range(26):
        cx, cy, q = r.uniform(-.75, .75), r.gauss(.60, .10), r.uniform(.018, .045); c = r.choice([(1, .55, .2), (1, .62, .3), (1, .45, .15), (1, .7, .4), (.9, .18, .1), (.25, .4, .9)]); d = np.sqrt((u - cx) ** 2 + (v - cy) ** 2) / q; k = 1 / (1 + np.exp(((d - 1) * 16).clip(-40, 40))) * (.55 + .45 * d.clip(0, 1) ** 3) * r.uniform(.02, .13); b += k[..., None] * np.array(c)
    return b
def picture(out, size, samples=16, threads=1, ex=1.0, back=True, seed=1, exr=None):
    sc = bpy.context.scene; r = sc.render; r.resolution_x, r.resolution_y = size; r.resolution_percentage = 100; r.threads_mode = 'FIXED'; r.threads = threads; cy = sc.cycles; cy.samples = samples; cy.use_adaptive_sampling = True; cy.adaptive_threshold = .02; cy.use_denoising = True; cy.denoiser = 'OPENIMAGEDENOISE'; cy.max_bounces = 5; cy.diffuse_bounces = 2; cy.glossy_bounces = 3; cy.transmission_bounces = 4; cy.transparent_max_bounces = 8; cy.sample_clamp_indirect = 4; cy.caustics_reflective = cy.caustics_refractive = False
    if arg('sil'):
        for o in list(bpy.data.objects):
            if o.name.startswith(('ground', 'sparks')): bpy.data.objects.remove(o)
        bpy.context.view_layer.material_override = plain('blk', (0, 0, 0)); cy.samples = 4; r.film_transparent = True; r.image_settings.file_format = 'PNG'; r.image_settings.color_mode = 'RGBA'; r.filepath = out[:-4] + '_sil.png'; bpy.ops.render.render(write_still=True); return
    r.film_transparent = back; r.image_settings.file_format = 'OPEN_EXR'; r.image_settings.color_depth = '32'; r.image_settings.color_mode = 'RGBA'; sc.view_settings.view_transform = 'Raw'; e = exr or HERE + '/work/' + os.path.basename(out)[:-4] + '.exr'; r.filepath = e; r.use_persistent_data = False
    import time; t = time.time(); bpy.ops.render.render(write_still=True); post(e, out, ex, back, seed); print('drawn', out, f'{time.time() - t:.0f} s', flush=True)
def post(e, out, ex=1.0, back=True, seed=1):
    from PIL import Image
    im = bpy.data.images.load(e, check_existing=False); im.colorspace_settings.name = 'Non-Color'; W, H = im.size; a = np.empty(W * H * 4, 'f'); im.pixels.foreach_get(a); a = a.reshape(H, W, 4)[::-1]; c = a[..., :3]; al = a[..., 3:]
    if back: c = c + (1 - al.clip(0, 1)) * backdrop(W, H, 1, seed) / ex
    c = bloom(c * ex, W / 1200) ; y, x = np.mgrid[0:H, 0:W]; vg = 1 - .35 * (((x / W - .5) ** 2 + (y / H - .5) ** 2) / .5) ; c = film(c * vg[..., None]); c = c + np.random.default_rng(1).normal(0, .006, (H, W, 1)); Image.fromarray((np.clip(c, 0, 1) * 255 + .5).astype('u1')).save(out)
def arg(k, d=None):
    for a in sys.argv[1:]:
        if a.startswith(k + '='): return a[len(k) + 1:]
    return d
# ------------------------------------------------------------ first person
def arm(hand, run, skin, sleeve, w=.36, grip=(0, 0, 0)):
    """a blocky arm: the hand at a point, the arm going back along run"""
    d = V(run).normalized(); r, u, d = basis(d); M = Matrix((r, d, u)).transposed(); h = V(hand)
    box((w, w * .95, w * .92), h, skin, .035, M); box((w * 1.02, 2.6, w * .98), h + d * (1.3 + w * .42), sleeve, .035, M); box((w * 1.09, .10, w * 1.05), h + d * (w * .47 + .05), sleeve, .02, M)
def street(z=-3.6, seed=3, lampc=(1, .62, .28)):
    r = random.Random(seed); q = N('road'); n = q.noise(1.2, 6, .7, 1); n2 = q.noise(20, 3, .7, 2); road = q.done(q.mix(n, (.025, .023, .024), (.055, .048, .043)), q.mixf(q.step(n, .45, .6), .8, .25), 0, n2, .4, .02)
    mesh([(-60, -8, z), (60, -8, z), (60, 90, z), (-60, 90, z)], [(0, 1, 2, 3)], 'road', road, wn=False); hs = plain('house', (.10, .075, .06), .9, dirt=0); rf = plain('roof', (.03, .028, .03), .9, dirt=0); win = glow('win', (1, .55, .2), 3.0); dk = glow('wd', (.02, .025, .04), 1); pole = plain('pole', (.05, .04, .035), .8, dirt=0)
    for sx in (-1, 1):
        for i in range(5):
            y = 13 + i * 11 + r.uniform(-1, 1); x = sx * (12 + r.uniform(0, 2)); w, h = 7, r.uniform(4.5, 7); box((w, 7, h), (x, y, z + h / 2), hs, 0); vs = [(x - 4, y - 4, z + h), (x + 4, y - 4, z + h), (x + 4, y + 4, z + h), (x - 4, y + 4, z + h), (x, y - 4, z + h + 2.6), (x, y + 4, z + h + 2.6)]; mesh(vs, [(0, 1, 4), (2, 3, 5), (0, 4, 5, 3), (1, 2, 5, 4), (0, 3, 2, 1)], 'roof', rf, wn=False)
            for k in range(2):
                m = win if r.random() < .5 else dk; box((1.1, .05, 1.4), (x - 1.6 + 3.2 * k, y - 3.55, z + 2.4), m, 0); box((.05, 1.2, 1.4), (x - sx * 3.55, y - 1.7 + 3.4 * k, z + 2.4), win if r.random() < .45 else dk, 0)
        for y in (9, 27, 45):
            if sx > 0 and y == 9: y = 16
            cyl((sx * 6.2, y, z), (sx * 6.2, y, z + 8), .09, pole); cyl((sx * 6.2, y, z + 7.9), (sx * 5.0, y, z + 8.2), .06, pole); lathe([(0, .5), (.28, .16)], pole, (sx * 5.0, y, z + 7.9), (0, 0, 1), 16); box((.4, .4, .12), (sx * 5.0, y, z + 7.95), glow('bulb', (1, .7, .35), 25), 0); lamp((sx * 5.0, y, z + 7.7), 0, 420, .25, lampc, 'POINT')
    s = Sparks(9)
    for i in range(70): a = r.uniform(-1, 1); s.dot((a * 60, 80, r.uniform(8, 60)), r.uniform(.04, .13), tuple(r.uniform(.3, 1.2) * c for c in (1, .95, .85)))
    s.make('stars')
def fp(eye, look=(0, 0, 0), fov=62):
    """eye in the gun's axes, looks forward"""
    o = camera(eye, V(eye) + V((0, 1, 0)) + V(look), 50); c = o.data; c.sensor_fit = 'VERTICAL'; c.angle_y = math.radians(fov); return o
SKIN = lambda: plain('skin', (.50, .29, .18), .6, var=.05, dirt=.15, bump=.05); SLEEVE = lambda c=(.10, .13, .20): plain('sleeve', c, .9, f=90, var=.2, bump=.4)
