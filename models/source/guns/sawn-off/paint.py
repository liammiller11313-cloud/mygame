"""paint.py: the surface. Fills the one unwrap with where every texel sits on the gun, then paints wood, blue, case colours, cloth and wear in the
gun's own space, so that grain and scratches run over the seams, at double size, and averages them down. Out come tex/color.png, metalness.png,
roughness.png and normal.png (OpenGL)."""
import os, math, ctypes, hashlib, time, zlib, struct
import numpy as np, bpy
import gun, graver as gr
from gun import P as PID, smooth, pchip
HERE = os.path.dirname(os.path.abspath(__file__)); W = os.path.join(HERE, 'work'); TEX = os.path.join(HERE, 'tex'); os.makedirs(W, exist_ok=True); os.makedirs(TEX, exist_ok=True)

# ── the quick helper in C ────────────────────────────────────────────────────
from fast import C
f32 = np.float32
def _p(a): return a.ctypes.data_as(ctypes.c_void_p)
def V(*q): n = max(np.size(a) for a in q); return np.stack([np.broadcast_to(np.asarray(a, f32), (n,)) for a in q], 1).astype(f32)
def nz(p, f=1.0, o=4, seed=1, lac=2.03, gain=0.5):
    """Cloudy noise about -1..1 at the points p, f times as fine (a number, or one for each axis)."""
    p = np.ascontiguousarray(np.asarray(p, f32) * np.asarray(f, f32)); out = np.empty(len(p), f32); C.fbm(_p(p), len(p), o, ctypes.c_float(lac), ctypes.c_float(gain), ctypes.c_uint32(seed), _p(out)); return out
def cells(p, f=1.0, seed=1, jit=0.9):
    p = np.ascontiguousarray(np.asarray(p, f32) * np.asarray(f, f32)); a, b, c = (np.empty(len(p), f32) for _ in range(3)); C.cells(_p(p), len(p), ctypes.c_uint32(seed), ctypes.c_float(jit), _p(a), _p(b), _p(c)); return a, b, c
def strokes(p, n, S):
    S = np.ascontiguousarray(np.asarray(S, f32)); a = np.zeros(len(p), f32); w = np.full(len(p), -1, np.int32)
    if len(S): C.strokes(_p(p), _p(n), len(p), _p(S), len(S), _p(a), _p(w))
    return a, w
def dents(p, n, D):
    D = np.ascontiguousarray(np.asarray(D, f32)); a = np.zeros(len(p), f32); r = np.zeros(len(p), f32)
    if len(D): C.dents(_p(p), _p(n), len(p), _p(D), len(D), _p(a), _p(r))
    return a, r
def outline(a, b, L):
    p = np.ascontiguousarray(V(a, b)); L = np.ascontiguousarray(np.asarray(L, f32)); d = np.empty(len(p), f32); C.outline(_p(p), len(p), _p(L), len(L), _p(d)); return d
def dilate(img, mask, it): img = np.ascontiguousarray(img, f32); m = mask.astype(np.uint8).copy(); C.dilate(_p(img), img.shape[2], _p(m), img.shape[1], img.shape[0], it); return img, m > 0

def mix(a, b, t): a, b = np.asarray(a, f32), np.asarray(b, f32); t = np.clip(np.asarray(t, f32), 0, 1); t = t[:, None] if (a.ndim > 1 or b.ndim > 1 or a.shape == (3,)) and t.ndim == 1 else t; return a + (b - a) * t
def ramp(t, stops): x = [s[0] for s in stops]; return np.stack([np.interp(t, x, [s[1][i] for s in stops]) for i in range(3)], 1).astype(f32)
def S(x, a, b): return smooth(x, a, b).astype(f32)
def frac(x): return x - np.floor(x)
def near(x, p): return np.abs(frac(np.asarray(x) / p + 0.5) - 0.5) * p         # how far from the nearest of lines p apart

# ── what the unwrap holds ────────────────────────────────────────────────────
class Ctx: pass
def gather(objs, res):
    T, I = [], []
    for o in objs:
        me = o.data; me.calc_loop_triangles(); n = len(me.loop_triangles); lt = np.empty(n * 3, np.int32); me.loop_triangles.foreach_get('loops', lt); pi = np.empty(n, np.int32); me.loop_triangles.foreach_get('polygon_index', pi)
        co = np.empty(len(me.vertices) * 3, f32); me.vertices.foreach_get('co', co); co = co.reshape(-1, 3); lv = np.empty(len(me.loops), np.int32); me.loops.foreach_get('vertex_index', lv); nr = np.empty(len(me.loops) * 3, f32); me.corner_normals.foreach_get('vector', nr); nr = nr.reshape(-1, 3)
        uv = np.empty(len(me.loops) * 2, f32); me.uv_layers['UVMap'].data.foreach_get('uv', uv); uv = uv.reshape(-1, 2); mt = np.empty(len(me.loops) * 2, f32); me.attributes['met'].data.foreach_get('vector', mt); mt = mt.reshape(-1, 2); pid = np.empty(len(me.polygons), np.int32); me.attributes['pid'].data.foreach_get('value', pid)
        T.append(np.concatenate([co[lv[lt]], nr[lt], mt[lt], uv[lt]], 1).reshape(n, 30)); I.append(pid[pi])
    T = np.ascontiguousarray(np.concatenate(T), f32); I = np.ascontiguousarray(np.concatenate(I), np.int32); img = np.zeros((res, res, 14), f32); ident = np.zeros((res, res), np.int32); C.raster(_p(T), _p(I), len(T), res, res, _p(img), _p(ident))
    g = Ctx(); g.res = res; g.id = ident; g.tris = T; g.at = np.flatnonzero(ident.ravel() > 0); a = img.reshape(-1, 14)[g.at]; g.P = np.ascontiguousarray(a[:, :3]); n = a[:, 3:6]; g.N = np.ascontiguousarray(n / np.maximum(np.linalg.norm(n, axis=1), 1e-6)[:, None]); g.M = a[:, 6:8]; g.pid = ident.ravel()[g.at]
    g.su = np.linalg.norm(a[:, 8:11], axis=1); g.sv = np.linalg.norm(a[:, 11:14], axis=1); g.key = hashlib.md5(T.tobytes()).hexdigest()[:10]; return g

def apart(objs):
    """Every loose shell to a place of its own. Gives back where the points were."""
    home = []; count = 0
    for o in objs:
        me = o.data; n = len(me.vertices); co = np.empty(n * 3, f32); me.vertices.foreach_get('co', co); home.append(co.copy()); e = np.empty(len(me.edges) * 2, np.int32); me.edges.foreach_get('vertices', e); e = e.reshape(-1, 2); lab = np.arange(n)
        while True:
            low = np.minimum(lab[e[:, 0]], lab[e[:, 1]]); new = lab.copy(); np.minimum.at(new, e[:, 0], low); np.minimum.at(new, e[:, 1], low); new = new[new]
            if (new == lab).all(): break
            lab = new
        u, k = np.unique(lab, return_inverse=True); k = k + count; count += len(u); co = co.reshape(-1, 3); co[:, 0] += (k % 6) * 1.5; co[:, 1] += (k // 6 % 6) * 4.0; co[:, 2] += (k // 36) * 2.5; me.vertices.foreach_set('co', co.ravel()); me.update()
    return home

def bake_helpers(objs, g, use=None):
    """What only the renderer knows: how open each spot is, where the edges are, and the edges rounded into the normals."""
    res = g.res; path = os.path.join(W, f'help_{use or g.key}_{res}.npz')
    if os.path.exists(path): z = np.load(path); return z['ao'], z['nrm']
    s = bpy.context.scene; s.render.engine = 'CYCLES'; s.cycles.use_denoising = False; s.cycles.use_adaptive_sampling = False; m = bpy.data.materials.new('Bake'); m.use_nodes = True; n, l = m.node_tree.nodes, m.node_tree.links; n.clear(); out = n.new('ShaderNodeOutputMaterial'); img = n.new('ShaderNodeTexImage'); n.active = img
    keep = [list(o.data.materials) for o in objs]
    for o in objs: o.data.materials.clear(); o.data.materials.append(m); o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]; got = []
    em = n.new('ShaderNodeEmission'); cb = n.new('ShaderNodeCombineXYZ'); l.new(cb.outputs[0], em.inputs[0])
    for i, dist in ((0, 0.13), (2, 0.030)): a = n.new('ShaderNodeAmbientOcclusion'); a.samples = 6; a.inputs['Distance'].default_value = dist; l.new(a.outputs['AO'], cb.inputs[i])
    a = n.new('ShaderNodeAmbientOcclusion'); a.samples = 8; a.inside = True; a.inputs['Distance'].default_value = 0.0125; em2 = n.new('ShaderNodeEmission'); l.new(a.outputs['AO'], em2.inputs[0])
    bs = n.new('ShaderNodeBsdfPrincipled'); bv = n.new('ShaderNodeBevel'); bv.samples = 8; bv.inputs['Radius'].default_value = 0.0050; l.new(bv.outputs[0], bs.inputs['Normal'])
    for kind, node, smp in (('EMIT', em, 10), ('EMIT', em2, 10), ('NORMAL', bs, 14)):
        home = apart(objs) if node is em2 else None
        im = bpy.data.images.new('bk_' + kind, res, res, alpha=True, float_buffer=True); im.colorspace_settings.name = 'Non-Color'; im.generated_color = (0, 0, 0, 0); img.image = im; l.new(node.outputs[0], out.inputs[0]); s.cycles.samples = smp; t = time.time()
        bpy.ops.object.bake(type=kind, margin=0, use_clear=False); a = np.empty(res * res * 4, f32); im.pixels.foreach_get(a); a = a.reshape(res, res, 4); d, _ = dilate(a[:, :, :3], a[:, :, 3] > 0.5, 4); got.append(d); [o.data.vertices.foreach_set('co', h) or o.data.update() for o, h in zip(objs, home or [])]; print(f'bake {kind}: {time.time() - t:.1f} s, {np.mean(a[:, :, 3] > .5):.0%} of the square used', flush=True)
    for o, k in zip(objs, keep): o.data.materials.clear(); [o.data.materials.append(q) for q in k]
    s.cycles.use_denoising = True; s.cycles.use_adaptive_sampling = True; got[0][:, :, 1] = got[1][:, :, 0]; np.savez(path, ao=got[0], nrm=got[2]); return got[0], got[2]

# ── hands of a painter: scratches and dents laid on at random, or where the story wants them ─────────────────────
def scatter(rng, p, n, count, length, width, depth, axis=None, spread=1.0, bow=0.06):
    out = []
    for i in rng.integers(0, len(p), count):
        d = rng.normal(size=3) if axis is None else np.asarray(axis, float) + rng.normal(size=3) * spread; d = d - n[i] * np.dot(d, n[i]); d /= np.linalg.norm(d) + 1e-9; ln = length[0] * (length[1] / length[0]) ** rng.random()
        out.append([*(p[i] - d * ln / 2), *(p[i] + d * ln / 2), rng.uniform(*width), rng.uniform(*depth), rng.normal() * bow * ln])
    return out
def knock(rng, p, n, count, radius, stretch, depth):
    out = []
    for i in rng.integers(0, len(p), count): d = rng.normal(size=3); d -= n[i] * np.dot(d, n[i]); d /= np.linalg.norm(d); out.append([*p[i], *d, radius[0] * (radius[1] / radius[0]) ** rng.random(), rng.uniform(*stretch), rng.uniform(*depth)])
    return out

# ── wood ─────────────────────────────────────────────────────────────────────
W_DARK, W_LOW, W_MID, W_HIGH, W_PALE = (.0150, .0068, .0038), (.0500, .0205, .0092), (.1060, .0440, .0180), (.1830, .0810, .0335), (.2600, .1290, .0580)
def straight(p):
    """The grip laid out straight: along it, across, up."""
    s = np.interp(-p[:, 1], -gun.SPINE[:, 0], gun._S); y, z = p[:, 1], p[:, 2]; ta = np.radians(pchip(gun.GRIP[:, 0], gun.GRIP[:, 2], gun._S))
    for _ in range(14):
        a = np.interp(s, gun._S, ta); cy, cz = np.interp(s, gun._S, gun.SPINE[:, 0]), np.interp(s, gun._S, gun.SPINE[:, 1]); s = np.clip(s + 0.8 * (-(y - cy) * np.cos(a) - (z - cz) * np.sin(a)), 0, 1.32)
    a = np.interp(s, gun._S, ta); cy, cz = np.interp(s, gun._S, gun.SPINE[:, 0]), np.interp(s, gun._S, gun.SPINE[:, 1]); return s.astype(f32), p[:, 0], (-(y - cy) * np.sin(a) + (z - cz) * np.cos(a)).astype(f32)

def grain(a, x, h, seed, curl=None, cut=False):
    """Walnut: yearly rings cut by the shape, dark veins, fine fibre, pores. a runs along the grain. Gives colour, pores, ring darkness."""
    p = V(a, x, h); q = x * 0.55 + h * 0.835; r = -x * 0.835 + h * 0.55
    q = q + 0.040 * nz(p, (1.0, 2.2, 2.2), 2, seed) + 0.0110 * nz(p, (3.6, 6.0, 6.0), 3, seed + 1)
    if curl is not None: q = q + curl
    g = q * 41 + 1.5 * nz(V(q * 7.0, a * 0.5, r * 0.5), 1, 2, seed + 2); t = frac(g); ring = S(t, .22, .90) * (1 - S(t, .93, 1.0)); yr = np.floor(g); tint = nz(V(yr * 0.73, 0, 0), 1, 1, seed + 9)
    bands = nz(V(q * 8.5, a * 0.42, r * 1.1), 1, 3, seed + 3); vein = 1 - np.abs(nz(V(q * 10.5 + 4, a * 0.38, r * 0.9), 1, 2, seed + 4)) * 5.0; vein = S(vein, 0.0, 1.0) * S(nz(V(q * 3, a * 0.9, r), 1, 2, seed + 8), -0.35, 0.45)
    fibre = nz(V(a * 5.0, q * 150, r * 110), 1, 2, seed + 5); fine = nz(V(a * 16.0, q * 260, r * 200), 1, 2, seed + 11); figure = nz(V(a * 12 + q * 14, q * 5, r * 4), 1, 3, seed + 6)
    tone = 0.56 + 0.27 * bands - 0.25 * ring + 0.10 * tint + 0.095 * fibre + 0.06 * fine + 0.085 * figure - 0.42 * vein
    c = ramp(tone, [(0.0, W_DARK), (0.26, W_LOW), (0.52, W_MID), (0.78, W_HIGH), (1.05, W_PALE)])
    # the pores: fine, short, uneven, thickest where the dark wood of a year begins
    f1, _, k = cells(V(a * (1.0 if cut else 62.0) + 0.6 * nz(p, 9, 1, seed + 21), q * 215, r * 215), 1, seed + 7, 0.95); crowd = 0.45 * (1 - ring) + 0.22 * nz(V(a * 3.0, q * 14, r * 14), 1, 2, seed + 22); pore = S(0.44 - f1, 0.0, 0.18) * S(k + crowd, 0.66, 0.98) * (0.45 + 0.55 * S(nz(p, 40, 1, seed + 23), -.6, .6)); return c * (1 - 0.40 * pore[:, None]), pore, ring

def checker(a, b, pitch, deg, flat=0.80):
    """Two sets of cuts crossing: 1 on a diamond's top, 0 in the cut."""
    c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg)); return np.minimum(np.minimum(near(a * s + b * c, pitch), near(-a * s + b * c, pitch)) / (pitch / 2), flat) / flat

GRIP_PANEL = [(0.305, -0.002), (0.440, 0.086), (0.72, 0.094), (0.72, -0.096), (0.440, -0.088)]
FORE_PANEL = [(1.815, .195), (1.650, .284), (1.385, .284), (1.222, .195), (1.385, .106), (1.650, .106)]
def cut_checkering(m, a, b, L, worn, pitch=0.0208, deg=28.0, deep=0.0066):
    d = outline(a, b, L); inside = S(-d, 0.0010, 0.0032); top = checker(a, b, pitch, deg); w = np.clip(worn, 0, 0.85); h = -deep * (1 - top) * (1 - w) - 0.0008 * w; line = S(0.0050 - np.abs(d), 0.0, 0.0030)
    m.h = m.h * (1 - inside) + h * inside - 0.0042 * line; dirt = (1 - top) ** 1.3 * inside; m.c = m.c * (1 - (0.70 - 0.28 * w) * dirt)[:, None] * (1 - 0.66 * line)[:, None]; m.c *= 1 + 0.20 * (top * inside * (1 - 0.5 * w))[:, None]; m.r = mix(m.r, 0.62, dirt * 0.8); return inside

class Mat:
    def __init__(s, n, c=(.5, .5, .5), m=0.0, r=0.5): s.c = np.tile(np.asarray(c, f32), (n, 1)); s.m = np.full(n, m, f32); s.r = np.full(n, r, f32); s.h = np.zeros(n, f32)

def wood_wear(m, g, p, n, seed, story, count, raw=(.215, .120, .060)):
    """Dents pressed dark, scratches through the finish: old ones filled with dirt, new ones pale."""
    rng = np.random.default_rng(seed); D = knock(rng, p, n, count, (0.005, 0.015), (1.6, 4.5), (0.0006, 0.0021)); d, rim = dents(p, n, D); m.h -= d; m.c *= (1 - 0.34 * S(d, 0.0003, 0.0022) + 0.07 * rim * (d < 0.0004))[:, None]
    A = scatter(rng, p, n, int(count * 1.1), (0.03, 0.17), (0.0014, 0.0025), (0.0004, 0.0011), None, 1.0, 0.03); s, w = strokes(p, n, A); old = (w % 3 != 0); k = S(s, 0.0001, 0.0009); m.h -= s; m.c = np.where((old & (w >= 0))[:, None], m.c * (1 - 0.48 * k[:, None]), mix(m.c, np.asarray(raw, f32), 0.55 * k)); m.r = mix(m.r, 0.62, k * 0.7)
    if len(story): s, w = strokes(p, n, story); k = S(s, 0.0002, 0.0022); m.h -= s; m.c = mix(m.c, (.012, .007, .004), 0.86 * k); m.r = mix(m.r, 0.75, k)

def tally():
    """Somebody has kept count, on the right of the butt: five, and three more."""
    out = []
    def cut(s0, h0, s1, h1, wd=0.0040):
        L = [gun.grip_line(s, 0, dense=True) for s in (s0, s1)]; q = [gun.grip_place(s, np.interp(h, l[:, 1], l[:, 0]), h) for s, h, l in ((s0, h0, L[0]), (s1, h1, L[1]))]; out.append([*q[0], *q[1], wd, 0.0038, 0.003])
    for i, (e, f) in enumerate(((0, .004), (.003, -.002), (-.004, .003), (.002, 0))): cut(1.018 + i * 0.020 + e * .4, 0.060 + f, 1.023 + i * 0.020, -0.012 + e)
    cut(1.003, 0.004, 1.103, 0.050, 0.0043)
    for i, (e, f) in enumerate(((0, 0), (.004, .003), (-.003, .001))): cut(1.127 + i * 0.021, 0.058 + f, 1.131 + i * 0.021 + e * .5, -0.014 + e)
    return out

def paint_grip(g, k):
    p, n = g.P[k], g.N[k]; a, x, h = straight(p); m = Mat(len(p)); eye = np.hypot((a - 1.05) / 1.7, h + 0.055); curl = 0.075 * S(a, 0.62, 1.25) * np.sin((h + 0.05) * 9 + a * 3.0) + 0.050 * np.exp(-(eye / 0.062) ** 2) * S(x, -0.05, 0.08)
    m.c, pore, ring = grain(a, x, h, 11, curl); m.h -= 0.00020 * pore + 0.00006 * ring; m.r[:] = 0.42 + 0.05 * nz(p, 9, 3, 41) + 0.12 * pore
    hand = np.exp(-((a - 0.46) / 0.23) ** 2); sweat = np.clip(0.75 * hand + 0.30 * nz(p, 6.5, 4, 42) * S(hand, .1, .5), 0, 1); m.c = mix(m.c, m.c * [0.52, 0.46, 0.44], 0.66 * sweat); m.r = mix(m.r, 0.34, 0.50 * hand)
    wood_wear(m, g, p, n, 5, tally(), 46)
    hh, ww = np.interp(a, gun.GRIP[:, 0], gun.GRIP[:, 3]), np.interp(a, gun.GRIP[:, 0], gun.GRIP[:, 4]); b = 0.147 * np.arctan2(h / hh, np.abs(x) / ww); worn = 0.12 + 0.70 * S(nz(p, 7, 3, 43), 0.15, 0.80) * np.where(x > 0, 0.8, 0.6); cut_checkering(m, a, b, GRIP_PANEL, worn)
    # a small blank oval let into the top of the wrist
    top = (h > 0.05); du, dv = (a - 0.330) / 0.0335, x / 0.0205; d = (np.hypot(du, dv) - 1) * 0.024; on = S(-d, 0.0, 0.0022) * top; ring_ = S(0.0030 - np.abs(d), 0, 0.0026) * top; pins = S(0.0036 - np.hypot(np.abs(a - 0.330) - 0.0225, x), 0, 0.0016) * top
    m.c = mix(m.c, mix(np.array([.330, .245, .120], f32), np.array([.500, .395, .215], f32), 0.5 + 0.6 * nz(p, 30, 3, 47)), on); m.m = on.copy(); m.r = mix(m.r, 0.31 + 0.10 * nz(p, 40, 3, 48), on); m.h = m.h * (1 - on) + 0.0004 * on - 0.0016 * ring_; m.c = mix(m.c, (.014, .009, .006), 0.85 * ring_ + 0.55 * pins * on); m.m *= 1 - 0.8 * ring_
    rng = np.random.default_rng(6); q = np.flatnonzero(on > 0.9); s_, w_ = strokes(p, n, scatter(rng, p[q], n[q], 12, (0.015, 0.045), (0.0011, 0.0018), (0.0003, 0.0006), None, 1.0, 0.02) if len(q) else []); m.c = mix(m.c, (.62, .54, .36), 0.6 * S(s_, 0, .0004) * on)
    # oil and dirt where wood meets metal, and at the tape; the sawn edge rubbed pale
    joint = np.maximum(1 - S(a + gun.bow(x) * (1 - S(a, 0, .115)), 0.0, 0.045), 0.9 * S(0.018 - outline(p[:, 1], p[:, 2], LOCK), 0, 0.018)); w = np.interp(-p[:, 1], -STRAP[:, 0], STRAP[:, 1], 0.0, 0.0); joint = np.maximum(joint, S(w + 0.012 - np.abs(x), 0, 0.012) * (w > 0) * (h > .05)); m.c *= (1 - 0.52 * np.clip(joint * (0.75 + 0.4 * nz(p, 24, 3, 44)), 0, 1))[:, None]
    t = S(a, 0.925, 0.950) * (1 - S(a, 0.950, 0.990 + 0.012 * nz(p, 30, 2, 45))); m.c = mix(m.c, (.022, .015, .010), 0.50 * t); m.r = mix(m.r, 0.55, t)
    e = S(g.edge[k] + 0.25 * nz(p, 36, 3, 46), 0.40, 0.85) * S(a, 1.15, 1.22); m.c = mix(m.c, (.270, .165, .088), 0.78 * e); m.r = mix(m.r, 0.62, e); return m

def paint_fore(g, k):
    p, n = g.P[k], g.N[k]; a, x, h = p[:, 1], p[:, 0], p[:, 2] - 0.25; m = Mat(len(p)); m.c, pore, ring = grain(a * 1.0 + 3.1, x * 0.95, h * 0.95 + 0.4, 23); m.h -= 0.00020 * pore + 0.00006 * ring; m.r[:] = 0.42 + 0.05 * nz(p, 9, 3, 51) + 0.12 * pore
    hold = np.exp(-((a - 1.52) / 0.20) ** 2); m.c = mix(m.c, m.c * [0.62, 0.57, 0.55], 0.50 * np.clip(hold + 0.3 * nz(p, 7, 3, 52), 0, 1)); m.r = mix(m.r, 0.32, 0.5 * hold); wood_wear(m, g, p, n, 8, [], 30)
    cut_checkering(m, a, np.abs(g.M[k, 0]), FORE_PANEL, 0.06 + 0.60 * S(nz(p, 8, 3, 53), 0.25, 0.9), deep=0.0072); d = np.maximum(1 - S(a, 1.160, 1.195), S(a, 1.838, 1.862)); d = np.maximum(d, 0.8 * (1 - S(g.ao[k], 0.35, 0.75))); m.c *= (1 - 0.50 * np.clip(d * (0.8 + 0.4 * nz(p, 26, 3, 54)), 0, 1))[:, None]; return m

def paint_end(g, k):
    """The sawn end: pale raw wood with the tree's rings end on, the saw's own lines, a step where the last bit broke off, some dirt from being put down."""
    p, n = g.P[k], g.N[k]; a, x, h = straight(p); m = Mat(len(p), r=0.80); c, pore, ring = grain(a * 0 + 1.25, x, h, 11, 0.075 * np.sin((h + 0.05) * 9 + 3.7), cut=True); lum = np.clip(c.mean(1) * 7.5, 0, 1); m.c = mix(np.array([.215, .120, .060], f32), np.array([.500, .345, .200], f32), lum); m.c *= (1 - 0.35 * pore)[:, None]
    ang = np.where(h < -0.03 + 0.12 * x, 0.32, -0.10); w = h * np.cos(ang) + x * np.sin(ang); saw = nz(V(w * 190, x * 3, 0), 1, 2, 61); m.h += 0.0010 * saw - 0.0010 * pore; step = np.abs(h + 0.03 - 0.12 * x + 0.003 * nz(p, 40, 2, 62)); m.h -= 0.0045 * S(0.006 - step, 0, 0.006); m.c *= (1 + 0.15 * saw)[:, None]; m.c *= (1 - 0.50 * S(0.007 - step, 0, 0.006))[:, None]
    rim = 1 - S(g.dist_end[k], 0.0, 0.050); dirt = np.clip(0.06 + 0.42 * rim + 0.30 * nz(p, 10, 4, 63), 0, 1); m.c = mix(m.c, m.c * [0.42, 0.35, 0.29], dirt); return m

# ── cloth tape ───────────────────────────────────────────────────────────────
def paint_tape(g, k):
    """Old cloth tape: a weave one feels rather than counts, folds pulled across it, grey where it has rubbed, frayed along its edges."""
    p, n = g.P[k], g.N[k]; u, v = g.M[k, 0] + 0.0034 * nz(p, 11, 3, 70), g.M[k, 1] + 0.0034 * nz(p, 11, 3, 71); m = Mat(len(p), r=0.90); t = 0.0112; iu, iv = np.floor(u / t), np.floor(v / t); fu, fv = frac(u / t) - .5, frac(v / t) - .5; over = (iu + iv) % 2 == 0
    warp = np.cos(np.pi * fu) * (0.55 + 0.45 * np.cos(np.pi * fv)); weft = np.cos(np.pi * fv) * (0.55 + 0.45 * np.cos(np.pi * fu)); hh = np.where(over, warp, weft) * (0.45 + 0.55 * S(nz(p, 9, 3, 69), -.5, .5)); tw, tf = nz(V(iu * .91, v * 6, 0), 1, 2, 72), nz(V(iv * .87, u * 6, 5), 1, 2, 73); thread = np.where(over, tw, tf)
    fold = nz(V((u + .75 * v) * 26 + .35 * nz(p, 7, 2, 68), (v - .75 * u) * 5.5, 0), 1, 3, 79, gain=.42); fold2 = np.clip(1 - np.abs(nz(V((u + .8 * v) * 15, (v - .8 * u) * 4.0, 2), 1, 2, 80)) * 4.5, 0, 1) ** 1.5 * S(nz(p, 6, 2, 81), -.1, .7); m.h += 0.00070 * hh + 0.0026 * fold - 0.0016 * fold2
    m.c = mix((.050, .046, .037), (.092, .085, .067), np.clip(0.5 + 0.38 * thread + 0.40 * nz(p, 11, 3, 74), 0, 1)); half = np.maximum(np.abs(u).max(), 1e-3); edge = S(np.abs(u) / half, 0.80, 0.97)
    rub = np.clip(S(nz(p, 7, 4, 75) + 0.55 * fold, -0.10, 0.95) + 0.8 * S(g.edge[k], .3, .8), 0, 1); m.c = mix(m.c, (.190, .174, .135), 0.55 * rub * (0.80 + 0.20 * hh)); lip = S(np.abs(u) / half, 0.70, 0.90) * (1 - S(np.abs(u) / half, 0.955, 0.985)); m.c *= (1 - 0.40 * lip * (0.8 + 0.4 * nz(p, 18, 3, 76)))[:, None]; m.c *= ((0.80 + 0.20 * S(hh, .1, .8)) * (1 - 0.20 * fold2) * (1 + .10 * fold))[:, None]
    grime = np.clip(0.9 - g.ao[k], 0, 1) * 1.2 + 0.45 * S(nz(p, 5, 3, 77), 0.1, 0.8); m.c *= (1 - 0.50 * np.clip(grime, 0, 1))[:, None]; loose = nz(V(u * 14, v * 170, 0), 1, 2, 78); m.h += 0.0010 * edge * loose; m.c *= (1 + 0.22 * edge * loose)[:, None]; return m

# ── steel ────────────────────────────────────────────────────────────────────
BRIGHT = np.array([.50, .485, .46], f32); SILVER = np.array([.40, .39, .37], f32); DIRT = np.array([.020, .0155, .012], f32)
def grime(m, g, k, p, amount=0.8, tint=(.020, .015, .011)):
    q = np.clip((0.80 - g.ao[k]) * 1.45 + (0.84 - g.ao2[k]) * 0.9 + 0.16 * nz(p, 26, 4, 91), 0, 1) * amount; m.c = mix(m.c, np.asarray(tint, f32), 0.80 * q); m.m *= 1 - 0.60 * q; m.r = mix(m.r, 0.70, 0.80 * q)
def edges(m, g, k, p, lo=0.34, hi=0.78, to=BRIGHT, rough=0.24, noise=0.40, seed=92):
    v = nz(p, 19, 4, seed); open_ = S(g.ao2[k], 0.42, 0.80); halo = S(g.halo[k] * (1 + 0.8 * v), 0.10, 0.52) * open_; m.c = mix(m.c, SILVER * 0.80, 0.46 * halo); e = S(g.edge[k] * (1 + 1.5 * noise * v), lo, hi) * open_; m.c = mix(m.c, to, e); m.r = mix(m.r, rough, 0.85 * e); return e
def rust(m, p, amount, seed=93, f=23):
    r = nz(p, f * 1.0, 5, seed, gain=0.55) + 0.45 * nz(p, 5, 2, seed + 50); r = S(r, 0.72, 1.45) * amount * 0.8; m.c = mix(m.c, (.046, .0200, .0100), 0.80 * r); m.m *= 1 - 0.70 * r; m.r = mix(m.r, 0.80, r); m.h += 0.0005 * r
def scratch_steel(m, p, n, S_, to=BRIGHT, k=0.8):
    s, w = strokes(p, n, S_); q = S(s, 0.00005, 0.0007); tone = 0.55 + 0.45 * ((w * 37) % 11) / 10; m.h -= s; m.c = mix(m.c, to, k * q * tone); m.r = mix(m.r, 0.30, 0.6 * q)
def engrave(m, g, k, q, deep=0.0026, ground=0.16):
    """Lines cut with a graver: black at the bottom, and the steel round them a little darker, as it is never wiped quite clean there."""
    d = S(q, .10, .62); near_ = soft(g, q, 4.5 * g.res / 2048, k); m.c *= (1 - ground * S(near_, .02, .30))[:, None]; m.h -= deep * q; m.c = mix(m.c, DIRT, .90 * d); m.r = mix(m.r, .55, d); m.m *= 1 - .3 * d

def blue(p, n, axis_noise, seed, deep=1.0):
    """Old blue: deep where it is left, plum and grey where it thins."""
    m = Mat(len(p), m=1.0); cl = nz(p, 5.0, 4, seed); m.c = mix(np.array([.034, .043, .070], f32), np.array([.058, .067, .094], f32), 0.5 + 0.55 * cl); plum = S(nz(p, (6.0, 2.6, 6.0), 3, seed + 1), 0.10, 1.15); m.c = mix(m.c, (.072, .063, .065), 0.34 * plum); m.c *= deep * (1 + 0.10 * axis_noise)[:, None]
    m.r = (0.305 + 0.035 * cl + 0.055 * plum + 0.035 * axis_noise).astype(f32); return m

def grey(p, seed, light=1.0, colour=1.0):
    """Case-hardened once: most of the colour rubbed away to grey, some blue and straw left where no hand goes."""
    m = Mat(len(p), m=1.0); w = p + 0.030 * np.stack([nz(p, 7, 2, seed + i) for i in range(3)], 1); a, b, f = nz(w, 8, 4, seed + 4, gain=.45), nz(w, 11, 4, seed + 5, gain=.45), nz(p, 46, 3, seed + 6); m.c = np.tile(np.array([.415, .400, .370], f32) * light, (len(p), 1))
    m.c = mix(m.c, np.array([.200, .225, .275], f32) * light, 0.72 * colour * S(a, -.10, .85)); m.c = mix(m.c, np.array([.365, .265, .160], f32) * light, 0.62 * colour * S(b, .05, .95)); m.c = mix(m.c, (.120, .086, .062), 0.30 * S(f, .35, 1.1)); m.r = (0.33 + 0.055 * a + 0.03 * f).astype(f32); m.h += 0.00012 * nz(p, 70, 3, seed + 7); return m

def case(p, seed):
    """Case colours as they came out of the pack: blue into straw into brown, with grey between."""
    m = Mat(len(p), m=1.0); q = p + 0.035 * np.stack([nz(p, 8, 2, seed + i) for i in range(3)], 1); n = 0.500 + 0.250 * (0.70 * nz(q, (8.5, 6.0, 8.5), 3, seed + 4) + 0.36 * nz(q, 19, 3, seed + 5)); m.c = ramp(n, [(.33, (.062, .100, .180)), (.43, (.145, .180, .235)), (.50, (.330, .318, .295)), (.58, (.330, .225, .118)), (.68, (.150, .092, .075))]); m.r = (0.27 + n * 0.12).astype(f32); return m

def bar_angle(p): s = np.sign(p[:, 0]); xc = gun.barrel_x(p[:, 1]) * s; return s, np.arctan2(p[:, 2] - gun.ZB, (p[:, 0] - xc) * s)         # 0 outward, +90 up
def soot(m, p, q, tint=(.0135, .0125, .0118)): q = np.clip(q, 0, 1); m.c = mix(m.c, tint, 0.90 * q); m.m *= 1 - 0.75 * q; m.r = mix(m.r, 0.80, 0.9 * q)

def paint_barrel(g, k):
    p, n = g.P[k], g.N[k]; s, th = bar_angle(p); y = p[:, 1]; line = nz(V(th * 13, y * 1.6, s * 3), 1, 3, 101) * 0.6 + nz(V(th * 34, y * 3.5, s * 5), 1, 2, 102) * 0.5; m = blue(p, n, line, 103); m.h += 0.00010 * line; ym = np.where(s > 0, gun.Y_MUZ[1], gun.Y_MUZ[-1]); d = ym - y
    # thin along the side it is carried by, and along the top, where it also is rougher and does not flare up in the hand
    side = np.exp(-((th - 0.05) / 0.30) ** 2) * S(y, 1.80, 2.20) * (1 - S(y, 2.36, 2.56)) * (0.75 + 0.25 * s); top = np.exp(-((th - 1.45) / 0.36) ** 2); thin = np.clip(0.60 * side + 0.26 * top * (0.55 * S(y, 1.9, 2.5) + 0.45 * (1 - S(y, 0.85, 1.25))), 0, 1) * np.clip(0.55 + 0.80 * nz(V(p[:, 0] * 16, y * 6, p[:, 2] * 16), 1, 4, 104), 0, 1); m.c = mix(m.c, (.185, .180, .175), 0.62 * thin); m.r = mix(m.r, 0.30, 0.4 * thin); m.r += 0.095 * top
    rng = np.random.default_rng(31); vis = np.flatnonzero((th > -0.9) & (th < 2.2)); A = scatter(rng, p[vis], n[vis], 60, (0.05, 0.42), (0.0010, 0.0017), (0.0001, 0.0004), (0, 1, 0), 0.05, 0.012) + scatter(rng, p[vis], n[vis], 24, (0.02, 0.075), (0.0012, 0.0021), (0.0002, 0.0006), None, 1.0, 0.02); scratch_steel(m, p, n, A, SILVER, 0.36)
    edges(m, g, k, p, 0.30, 0.72); rust(m, p, 0.45 * S(0.93 - g.ao[k], 0.0, 0.25) + 0.05); grime(m, g, k, p, 0.70)
    for at in (0.8065, 0.8175): ln = S(0.0027 - np.abs(y - at), 0, 0.0018); m.h -= 0.0016 * ln; m.c *= (1 - 0.72 * ln)[:, None]; m.r = mix(m.r, 0.6, ln)
    # powder: a ragged grey haze that thickens to the mouth and leaves the rubbed edge free
    haze = S(0.27 - d, 0, 0.25) * S(nz(V(th * 3.2, y * 9, s * 4), 1, 4, 105) + 0.95 * S(0.13 - d, 0, 0.13), 0.15, 1.05); lick = S(0.10 - d + 0.030 * nz(V(th * 5.5, s, 0), 1, 3, 106), 0, 0.075); soot(m, p, (0.52 * haze + 0.45 * lick) * S(d, 0.0015, 0.0115)); return m

def paint_rib(g, k):
    p, n = g.P[k], g.N[k]; y = p[:, 1]; cross = nz(V(y * 175, p[:, 0] * 9, 0), 1, 2, 111); m = blue(p, n, cross * .5, 112); m.r += 0.17; m.h += 0.00028 * cross * S(n[:, 2], .6, .9); m.c *= 0.88; edges(m, g, k, p, 0.36, 0.80); rust(m, p, 0.40, 113); grime(m, g, k, p, 0.85); d = 2.598 - y; soot(m, p, (0.60 * np.exp(-d / 0.06) + 0.3 * np.exp(-d / 0.16)) * (0.6 + 0.5 * nz(p, 16, 3, 114)) * S(d, 0, .01)); return m

def paint_cut(g, k):
    """What the hacksaw left: fine bright lines that change direction where the hand was moved, a little smoke round the bore."""
    p, n = g.P[k], g.N[k]; m = Mat(len(p), BRIGHT * 1.34, 0.94, 0.41); s, th = bar_angle(p); r = np.hypot(np.abs(p[:, 0]) - gun.barrel_x(p[:, 1]), p[:, 2] - gun.ZB); sel = nz(p * [1, 0, 1], 5.5, 2, 121) + 0.35 * s; ang = np.where(sel > 0.12, 0.42, np.where(sel < -0.35, -0.55, 0.05)) + 0.2 * s; w = p[:, 2] * np.cos(ang) + p[:, 0] * np.sin(ang)
    l = nz(V(w * 255, 0, s), 1, 2, 122); l2 = nz(V(w * 60, 5, s), 1, 1, 123); flat = S(n[:, 1], 0.6, 0.95); m.h += (0.00030 * l + 0.00018 * l2) * flat; m.c *= (1 + 0.17 * l * flat + 0.07 * l2 * flat)[:, None]; m.r += 0.08 * np.abs(l)
    tube = r < gun.barrel_r(p[:, 1]) + 0.002; m.c = np.where(tube[:, None], m.c, m.c * [0.42, 0.425, 0.44]); m.r = np.where(tube, m.r, 0.50); q = 1 - S(r - gun.R_BORE, -0.0010, 0.0042 + 0.0022 * nz(V(np.cos(th) * 7, np.sin(th) * 7, s), 1, 3, 124)); soot(m, p, tube * (0.76 * q + 0.34 * S(nz(V(np.cos(th) * 2.1, np.sin(th) * 2.1, s * 3.7), 1, 3, 127), 0.20, 0.95) * (1 - 0.65 * S(r - gun.R_BORE, 0.004, 0.024))), (.030, .027, .025)); rust(m, p, 0.12, 126, 30); grime(m, g, k, p, np.where(tube, 0.10, 0.85)); return m

def paint_bore(g, k):
    p = g.P[k]; d = np.where(p[:, 0] > 0, gun.Y_MUZ[1], gun.Y_MUZ[-1]) - p[:, 1]; s, th = bar_angle(p); m = Mat(len(p), (.135, .130, .124), 1.0, 0.32); m.c *= (1 + 0.26 * nz(V(th * 5, d * 7, s), 1, 3, 131))[:, None]; deep = S(d, -0.02, 0.26)[:, None]; m.c *= 1 - 0.95 * deep; soot(m, p, 0.55 * np.exp(-d / 0.030) + 0.28 * S(nz(V(th * 3, d * 9, s), 1, 3, 132), -0.1, 0.8)); return m

def paint_breech(g, k):
    """The back of the barrels, seen only when the gun is broken open: bright worn steel round two holes, a line where the extractor sits, soot where shells have been."""
    p = g.P[k]; r = np.hypot(np.abs(p[:, 0]) - gun.barrel_x(.78), p[:, 2] - gun.ZB); m = grey(p, 401, 1.05, .3); ln = S(.0034 - np.abs(r - .1050), 0, .0026) * S(gun.barrel_x(.78) - np.abs(p[:, 0]), -.01, .01) * S(gun.ZB + .02 - p[:, 2], 0, .02) * (r < .118); m.h -= .0012 * ln; m.c = mix(m.c, DIRT, .75 * ln)
    rim = np.exp(-(r - gun.R_CHAMBER) / .0040); soot(m, p, .55 * rim * (.75 + .4 * nz(p, 38, 3, 402))); m.c = mix(m.c, BRIGHT, .35 * S(r, .1140, .1185)); return m

def paint_chamber(g, k):
    """Down the chamber: polished steel at the mouth, black a little further in."""
    p = g.P[k]; d = p[:, 1] - .7773; s, th = bar_angle(p); m = Mat(len(p), (.115, .110, .104), 1.0, .30); m.c *= (1 + .22 * nz(V(th * 5, d * 9, s), 1, 3, 403))[:, None]; m.c *= 1 - .96 * S(d, .004, .115)[:, None]; m.r = mix(m.r, .70, S(d, .02, .12)); m.m *= 1 - .6 * S(d, .04, .14); return m

def paint_face(g, k):
    p = g.P[k]; m = grey(p, 411, .80, .5); r = np.hypot(np.abs(p[:, 0]) - gun.barrel_x(.78), p[:, 2] - gun.ZB); on = (p[:, 1] > .74) & (p[:, 1] < .79); hole = S(.0085 - r, 0, .002) * on; m.c = mix(m.c, DIRT, .9 * hole); m.h -= .003 * hole; soot(m, p, .35 * on * S(nz(p, 14, 3, 412), 0, .8)); grime(m, g, k, p, .6); return m

def paint_action(g, k):
    p, n = g.P[k], g.N[k]; m = grey(p, 141, 0.94, 0.95); x, y, z = p.T; ax = np.abs(x); q = np.zeros(len(p), f32)
    # the wreath behind each barrel, a line in front of it, scrolls on the shoulders, a line along the wood, rays round the hinge pin
    xf = float(gun.barrel_x(.78)); th = np.arctan2(z - gun.ZB, ax - xf) + math.pi; q = np.maximum(q, ENG['fence'].at(th * gr.BALL_R, y + .004) * S(ax, .062, .068) * S(z, .334, .346) * (y < .7695)); q = np.maximum(q, S(.0036 - np.abs(y - .7600), 0, .0032) * S(z, .334, .346) * (np.abs(n[:, 1]) < .8))
    q = np.maximum(q, ENG['top'].at(x, y) * S(n[:, 2], .45, .70)); q = np.maximum(q, S(.0034 - np.abs(y - (gun.Y_REAR + gun.bow(x) + .0125)), 0, .0030) * (np.abs(n[:, 1]) < .8)); q = np.maximum(q, ENG['bar'].at(y, z) * S(np.abs(n[:, 0]), .45, .65)); engrave(m, g, k, q)
    carry = np.exp(-((z - 0.105) / 0.045) ** 2) * S(nz(p, 7, 3, 142), -0.6, 0.3); m.c = mix(m.c, SILVER * 1.05, 0.55 * carry); m.r = mix(m.r, 0.28, 0.4 * carry); rng = np.random.default_rng(43); A = scatter(rng, p, n, 46, (0.02, 0.12), (0.0011, 0.0020), (0.0001, 0.0006), None, 1.0, 0.02)
    slots = np.maximum(*[S(.0190 - np.abs(x - cx), 0, .0025) * S(.0240 - np.abs(y - cy), 0, .0025) * (z < .135) for cx, cy in ((.0205, .7120), (-.0205, .5555))]); m.c = mix(m.c, DIRT * .7, .92 * slots); m.r = mix(m.r, .75, slots); m.h -= .002 * slots
    scratch_steel(m, p, n, A, BRIGHT, 0.42); edges(m, g, k, p, 0.30, 0.80, BRIGHT * 1.06, 0.22); rust(m, p, 0.22, 144); grime(m, g, k, p, 0.85); return m

def paint_plate(g, k):
    p, n = g.P[k], g.N[k]; m = grey(p, 161, 1.06, 0.80); x, y, z = p.T; q = np.where(x > 0, ENG['plateR'].at(y, z), ENG['plateL'].at(y, z)) * (np.abs(n[:, 0]) > .75); engrave(m, g, k, q, .0028, .24); rng = np.random.default_rng(44); A = scatter(rng, p, n, 40, (0.02, 0.11), (0.0010, 0.0018), (0.0001, 0.0005), None, 1.0, 0.02)
    for s_ in (1, -1):                                                          # where a screwdriver has slipped
        for ((a, b), r), c, e in zip(gr.PLATE_SCREWS, (-0.055, 0.048), (0.017, 0.010)): X = lambda q: s_ * (gun.lock_x(q) + 0.0084); A.append([X(a), a, b, X(a + c), a + c, b + e * s_, 0.0019, 0.00045, 0.0015])
    scratch_steel(m, p, n, A, BRIGHT * 1.1, 0.45); edges(m, g, k, p, 0.30, 0.80, BRIGHT * 1.10, 0.22); rust(m, p, 0.16, 154); grime(m, g, k, p, 0.75); return m

def paint_hammer(g, k):
    p, n = g.P[k], g.N[k]; m = blue(p, n, nz(p, 40, 2, 171), 172, .88); x, y, z = p.T; ax = np.abs(x) - gr.HX(z); out = n[:, 0] * np.sign(x) > .70; engrave(m, g, k, ENG['hammer'].at(y, z) * out, .0022, .10)
    thumb = S(z, .603, .663) * S(n[:, 2], .2, .6); m.c = mix(m.c, SILVER, .78 * thumb * np.clip(.8 + .5 * nz(p, 14, 3, 172), 0, 1)); m.r = mix(m.r, .27, .7 * thumb); rub = S(np.abs(n[:, 0]), .8, .97) * S(nz(p, (9, 6, 9), 3, 176), .25, .9); m.c = mix(m.c, (.165, .165, .170), .45 * rub)
    back = S(-n[:, 1], .35, .80) * np.clip(.85 + .4 * nz(p, 12, 3, 177), 0, 1); m.c = mix(m.c, (.150, .153, .165), .50 * back); m.r = mix(m.r, .36, .5 * back)      # what the player looks at: worn by the sleeve
    pad = S(.502 - y, 0, .006) * S(y - .384, 0, .006) * S(z, .633, .643) * S(n[:, 2], .35, .60); top = checker(y * 1.12, ax, .0150, 45, .80); m.h -= .0046 * (1 - top) * pad; m.c = mix(m.c, (.026, .023, .020), .85 * (1 - top) ** 1.1 * pad); m.r = mix(m.r, .6, .8 * (1 - top) * pad); m.c = mix(m.c, SILVER * 1.15, .5 * top * pad)
    rng = np.random.default_rng(47); scratch_steel(m, p, n, scatter(rng, p, n, 30, (.015, .06), (.0010, .0017), (.0001, .0004), None, 1., .02), BRIGHT, .36); edges(m, g, k, p, .24, .70, BRIGHT * 1.08, .21); rust(m, p, .16, 174); grime(m, g, k, p, .75); return m

STRAP = np.array([(.568, .0465), (.470, .0460), (.42, .0445), (.35, .0425), (.27, .0400), (.222, .0360), (.200, .0250), (.190, .0115)])          # its half width along the gun
LEVER_W = np.array([(.660, .036), (.586, .0290), (.555, .0215), (.520, .0180), (.490, .0172), (.462, .0180), (.424, .0205), (.396, .0262), (.369, .0318), (.343, .0345), (.317, .0325), (.299, .0225), (.290, .0105)])
def paint_strap(g, k):
    p, n = g.P[k], g.N[k]; m = case(p, 211); m.c = mix(m.c, grey(p, 141, .94, .95).c, .65); x, y, z = p.T; w = np.interp(-y, -STRAP[:, 0], STRAP[:, 1]); s, lift = gun.STRAP_S; at = gun.wood_line(s, 1, lift); r = np.hypot(x, (y - at[0]) / .92); a = np.arctan2(y - at[0], x)
    q = S(.0036 - np.abs(np.abs(x) - (w - .0085)), 0, .0030) * (y > .212); q = np.maximum(q, S(.0036 - np.abs(np.hypot(x, y - .2215) - .0255), 0, .0030) * (y <= .212)); t = near(a / (2 * np.pi) * 14, 1.0) * 2 * np.pi / 14 * r; q = np.maximum(q, S(.0030 * (1 - (r - .0235) / .0135) - t, 0, .0022) * (r > .0235) * (r < .0355)); engrave(m, g, k, q * S(n[:, 2], .3, .6), .0024, .12)
    rng = np.random.default_rng(211); scratch_steel(m, p, n, scatter(rng, p, n, 26, (.015, .08), (.0011, .0019), (.0001, .0005), None, 1., .02), BRIGHT, .45); wear = S(nz(p, (12, 7, 12), 3, 213), .15, .95); m.c = mix(m.c, SILVER, .22 * wear); edges(m, g, k, p, .34, .84, BRIGHT); rust(m, p, .15, 214); grime(m, g, k, p, .80); return m

def paint_lever(g, k):
    """Dark blue, a line round it, the thumb's leaf checkered and rubbed bright."""
    p, n = g.P[k], g.N[k]; m = blue(p, n, nz(p, 40, 2, 191), 192, .80); x, y, z = p.T; c, s = math.cos(math.radians(gun.LEVER_TURN)), math.sin(math.radians(gun.LEVER_TURN)); y0 = gun.LEVER_AT[0]; u = x * c + (y - y0) * s; v = y0 - x * s + (y - y0) * c; cx = np.interp(-v, -LEVER_W[:, 0], [0, 0, -.001, -.002, -.002, -.001, .001, .003, .005, .006, .006, .0055, .005]); u = u - cx; w = np.interp(-v, -LEVER_W[:, 0], LEVER_W[:, 1]); up = S(n[:, 2], .45, .70); r = np.hypot(x, y - y0); head = r < .0435
    leaf = S(.392 - v, 0, .005) * S(v - .2985, 0, .005) * S(w - .0075 - np.abs(u), 0, .0025) * up; top = checker(v * 1.10, u, .0142, 45, .78); m.h -= .0042 * (1 - top) * leaf; m.c = mix(m.c, SILVER * 1.05, .62 * leaf * top * np.clip(.85 + .5 * nz(p, 22, 3, 193), 0, 1)); m.c = mix(m.c, (.022, .020, .018), .88 * (1 - top) ** 1.1 * leaf); m.r = mix(m.r, .55, .7 * (1 - top) * leaf)
    ln = S(.0032 - np.abs(np.abs(u) - (w - .0055)), 0, .0028) * up * (~head) * S(v - .300, 0, .004) * (v < .585); ln = np.maximum(ln, S(.0032 - np.abs(v - .3965), 0, .0028) * up * (np.abs(u) < w - .0055)); ln = np.maximum(ln, S(.0030 - np.abs(r - .0350), 0, .0026) * up * head); engrave(m, g, k, ln, .0020, .06)
    rub = S(.47 - v, 0, .10) * up * (1 - leaf) * S(nz(p, 16, 3, 194), -.5, .6); m.c = mix(m.c, SILVER * .9, .50 * rub); rng = np.random.default_rng(191); scratch_steel(m, p, n, scatter(rng, p, n, 24, (.012, .06), (.0010, .0018), (.0001, .0005), None, 1., .02), BRIGHT, .38); edges(m, g, k, p, .26, .72, BRIGHT * 1.05); rust(m, p, .12, 195); grime(m, g, k, p, .80); return m

def paint_guard(g, k):
    p, n = g.P[k], g.N[k]; m = blue(p, n, nz(p, 40, 2, 201), 202); m.r += .02; z = p[:, 2]; low = S(-.070 - z, 0, .055) * S(-n[:, 2], .3, .8) * S(nz(p, (7, 9, 7), 4, 203) + .3, -.2, .7); m.c = mix(m.c, SILVER * .95, .62 * low); m.r = mix(m.r, .28, .5 * low)
    rng = np.random.default_rng(201); scratch_steel(m, p, n, scatter(rng, p, n, 30, (.012, .08), (.0011, .0020), (.0001, .0006), None, 1., .02), BRIGHT, .42); edges(m, g, k, p, .24, .72); rust(m, p, .25, 204); grime(m, g, k, p, .85); return m

def paint_iron(g, k):
    """The irons of the fore-end: the one that turns on the action is grey like it, the tip has gone from blue to the grey of a pocket knife."""
    p, n = g.P[k], g.N[k]; y = p[:, 1]; m = grey(p, 221, .80, .8); b = blue(p, n, nz(p, 40, 2, 222), 223); w = np.clip(.62 + .45 * nz(p, 7, 4, 224), 0, 1); tip = y > 1.5; m.c = np.where(tip[:, None], mix(b.c * 1.25, (.190, .192, .200), w), m.c); m.r = np.where(tip, .37 + .06 * nz(p, 11, 3, 225), m.r)
    rng = np.random.default_rng(221); scratch_steel(m, p, n, scatter(rng, p, n, 34, (.012, .08), (.0011, .0020), (.0001, .0006), None, 1., .02), BRIGHT, .45); edges(m, g, k, p, .24, .70, BRIGHT); rust(m, p, .16, 226); grime(m, g, k, p, np.where(tip, .45, .8)); return m

def paint_slot(g, k): return Mat(len(k), (.0155, .0135, .0120), .6, .70)

def paint_part(g, k, seed, wear=(0.30, 0.76), base=None, rough=0.0, count=30, rusty=0.35, bright=BRIGHT):
    p, n = g.P[k], g.N[k]; m = blue(p, n, nz(p, 40, 2, seed), seed + 1); m.r += rough
    if base is not None: m.c = mix(m.c, np.asarray(base, f32), 0.70 + 0.30 * nz(p, 9, 4, seed + 2))
    rng = np.random.default_rng(seed); scratch_steel(m, p, n, scatter(rng, p, n, count // 2, (0.012, 0.08), (0.0011, 0.0020), (0.0001, 0.0006), None, 1.0, 0.02), bright, 0.45); edges(m, g, k, p, *wear, bright); rust(m, p, rusty, seed + 3); grime(m, g, k, p, 0.85); return m

LOCK = None; ENG = {}
def paint_all(g):
    global LOCK
    LOCK = gr.dense(gr.PLATE, 200); ENG.update(gr.engravings()); n = len(g.at); C_, M_, R_, H_ = np.zeros((n, 3), f32), np.zeros(n, f32), np.zeros(n, f32), np.zeros(n, f32)
    L = gun.grip_line(gun.GRIP_LEN, dense=True); L = np.r_[L, L[::-1] * [-1, 1]][::6]; k = np.flatnonzero(g.pid == PID['end']); g.dist_end = np.zeros(n, f32); s, x, h = straight(g.P[k]); g.dist_end[k] = -outline(x, h, L)
    def part(names, fn, *a, **kw):
        k = np.flatnonzero(np.isin(g.pid, [PID[q] for q in names]))
        if len(k): m = fn(g, k, *a, **kw); C_[k] = m.c; M_[k] = m.m; R_[k] = m.r; H_[k] = m.h
    for names, fn in ((['grip'], paint_grip), (['fore'], paint_fore), (['end'], paint_end), (['tape'], paint_tape), (['barrel'], paint_barrel), (['rib'], paint_rib), (['cut'], paint_cut), (['bore'], paint_bore), (['breech'], paint_breech), (['chamber'], paint_chamber), (['face'], paint_face), (['action'], paint_action), (['plate'], paint_plate), (['hammer'], paint_hammer), (['lever'], paint_lever), (['tang'], paint_strap), (['guard'], paint_guard), (['iron'], paint_iron), (['slot'], paint_slot)): part(names, fn)
    part(['screw'], paint_part, 181, (0.30, 0.76), None, 0.0, 14, 0.15); part(['trigger'], paint_part, 231, (0.25, 0.7), (.400, .375, .330), -0.03, 24, 0.15); part(['pin'], paint_part, 241, (0.3, 0.76), (.360, .345, .315), 0.0, 14, 0.15); part(['striker'], paint_part, 251, (0.3, 0.7), (.380, .365, .335), 0.0, 6, 0.15)
    k = np.flatnonzero(g.pid == PID['bead']); m = Mat(len(k), (.72, .44, .135), 1.0, 0.24); m.c = mix(m.c, (.26, .150, .060), S(nz(g.P[k], 60, 3, 261), 0, .9) * 0.55 + 0.6 * (1 - S(g.ao[k], .4, .85))); C_[k] = m.c; M_[k] = m.m; R_[k] = m.r + 0.08 * nz(g.P[k], 70, 2, 262); return np.clip(C_, 0, 1), np.clip(M_, 0, 1), np.clip(R_, 0.14, 1), H_

# ── out ──────────────────────────────────────────────────────────────────────
def png(path, a):
    """8 bit, bottom row first in, top row first out."""
    a = np.clip(np.rint(np.asarray(a) * 255), 0, 255).astype(np.uint8)[::-1]; h, w = a.shape[:2]; ch = 1 if a.ndim == 2 else a.shape[2]; raw = np.concatenate([np.zeros((h, 1), np.uint8), a.reshape(h, -1)], 1).tobytes(); k = lambda t, d: struct.pack('>I', len(d)) + t + d + struct.pack('>I', zlib.crc32(t + d))
    open(path, 'wb').write(b'\x89PNG\r\n\x1a\n' + k(b'IHDR', struct.pack('>IIBBBBB', w, h, 8, {1: 0, 3: 2}[ch], 0, 0, 0)) + k(b'IDAT', zlib.compress(raw, 6)) + k(b'IEND', b''))
def srgb(c): return np.where(c <= 0.0031308, c * 12.92, 1.055 * np.maximum(c, 1e-9) ** (1 / 2.4) - 0.055)

def soft(g, v, sigma, k=slice(None)):
    """v spread out a little over the unwrap, inside the islands only. k: which of the texels v is for."""
    at = g.at[k]; a = np.zeros(g.res**2, f32); a[at] = v; w = np.zeros(g.res**2, f32); w[at] = 1; a, w = a.reshape(g.res, -1), w.reshape(g.res, -1); r = int(sigma * 2.5); q = np.exp(-0.5 * (np.arange(-r, r + 1) / sigma) ** 2)
    for ax in (0, 1): a, w = sum(c * np.roll(a, i - r, ax) for i, c in enumerate(q)), sum(c * np.roll(w, i - r, ax) for i, c in enumerate(q))
    return (a / np.maximum(w, 1e-6)).ravel()[at]

def normals(g, H_, base, strength=1.0):
    """The baked round edges, with the painted height on top."""
    res = g.res; h = np.zeros(res * res, f32); h[g.at] = H_; ok = np.zeros(res * res, bool); ok[g.at] = True; r, c = g.at // res, g.at % res; out = []
    for dr, dc, size in ((0, 1, g.su), (1, 0, g.sv)):
        a = np.clip(r + dr, 0, res - 1) * res + np.clip(c + dc, 0, res - 1); b = np.clip(r - dr, 0, res - 1) * res + np.clip(c - dc, 0, res - 1); far = lambda q: np.linalg.norm(g.Pf[q] - g.P, axis=1) < 4 * size + 1e-4
        ga, gb = ok[a] & far(a), ok[b] & far(b); d = np.where(ga, h[a], H_) - np.where(gb, h[b], H_); out.append(d / (np.maximum(ga.astype(f32) + gb, 1) * np.maximum(size, 1e-6)))
    d = np.stack([-out[0] * strength, -out[1] * strength, np.ones(len(H_), f32)], 1); d /= np.linalg.norm(d, axis=1)[:, None]; b = base.reshape(-1, 3)[g.at] * 2 - 1; b /= np.maximum(np.linalg.norm(b, axis=1), 1e-6)[:, None]; q = np.stack([b[:, 0] * d[:, 2] + d[:, 0] * b[:, 2], b[:, 1] * d[:, 2] + d[:, 1] * b[:, 2], b[:, 2] * d[:, 2]], 1); return q / np.linalg.norm(q, axis=1)[:, None]

def material(objs, folder=TEX):
    m = bpy.data.materials.get('Gun') or bpy.data.materials.new('Gun'); m.use_nodes = True; n, l = m.node_tree.nodes, m.node_tree.links; n.clear(); out = n.new('ShaderNodeOutputMaterial'); b = n.new('ShaderNodeBsdfPrincipled'); l.new(b.outputs[0], out.inputs[0])
    def tex(name, data):
        im = bpy.data.images.load(os.path.join(folder, name + '.png'), check_existing=False); im.name = 'gun_' + name; im.colorspace_settings.name = 'Non-Color' if data else 'sRGB'; t = n.new('ShaderNodeTexImage'); t.image = im; return t.outputs['Color']
    l.new(tex('color', False), b.inputs['Base Color']); l.new(tex('metalness', True), b.inputs['Metallic']); l.new(tex('roughness', True), b.inputs['Roughness']); q = n.new('ShaderNodeNormalMap'); l.new(tex('normal', True), q.inputs['Color']); l.new(q.outputs[0], b.inputs['Normal'])
    for o in objs: o.data.materials.clear(); o.data.materials.append(m)

def twice(a):
    """A picture at double size, softly."""
    a = np.repeat(np.repeat(a, 2, 0), 2, 1); [a := (np.roll(a, 1, ax) + 2 * a + np.roll(a, -1, ax)) / 4 for ax in (0, 1)]; return a.astype(f32)

def crisp(a, ok, much=(.45, .45, .45, 0, .30, 0, 0, 0), limit=.35):
    """Averaging down softens; this gives the colour some of its bite back, without rings: a texel may leave its neighbours' range by a third of that range at most."""
    w = ok.astype(f32); b = a * w[:, :, None]; lo, hi = np.where(ok[:, :, None], a, 9e9), np.where(ok[:, :, None], a, -9e9)
    for ax in (0, 1): b, w = (np.roll(b, 1, ax) + 2 * b + np.roll(b, -1, ax)) / 4, (np.roll(w, 1, ax) + 2 * w + np.roll(w, -1, ax)) / 4; lo, hi = np.minimum(lo, np.minimum(np.roll(lo, 1, ax), np.roll(lo, -1, ax))), np.maximum(hi, np.maximum(np.roll(hi, 1, ax), np.roll(hi, -1, ax)))
    q = a + (a - b / np.maximum(w, 1e-6)[:, :, None]) * np.asarray(much, f32); r = (hi - lo) * limit; low = np.where(np.arange(8) < 3, np.maximum(lo - r, lo * .7), lo - r)      # beside bright steel that third is so much that dark wood would lose its green and blue
    return np.where(ok[:, :, None], np.clip(np.clip(q, low, hi + r), 0 * a - (np.arange(8) > 4), 1), a).astype(f32)

def run(objs, res, opt):
    t = time.time(); ss = int(opt.get('ss', 2)); R = res * ss; g = gather(objs, R); print(f'unwrap filled: {len(g.at) / R**2:.0%} of the square, {time.time() - t:.1f} s', flush=True); b = Ctx(); b.res, b.key = res, g.key; ao, nrm = bake_helpers(objs, b, opt.get('help')); t = time.time()
    none = nrm.max(2) < .05; nrm = np.where(none[:, :, None], np.array([.5, .5, 1], f32), nrm); ao = np.where(none[:, :, None], np.array([.5, 1, .5], f32), ao)              # slivers between the tubes that are thinner than a texel: flat, not black
    if ss == 2: ao, nrm = twice(ao), twice(nrm)
    a = ao.reshape(-1, 3)[g.at]; g.ao, g.edge, g.ao2 = a[:, 0], 1 - a[:, 1], a[:, 2]; g.Pf = np.zeros((R * R, 3), f32); g.Pf[g.at] = g.P; g.halo = soft(g, g.edge, 5.0 * R / 1024)
    c, m, r, h = paint_all(g); h = soft(g, h, .7 * R / 2048); n = normals(g, h, nrm);             # the heights a touch rounder, so that slanting cuts do not turn into steps
    full = np.zeros((R * R, 9), f32); full[g.at] = np.concatenate([c, m[:, None], r[:, None], n, np.ones((len(c), 1), f32)], 1)
    full = full.reshape(res, ss, res, ss, 9).sum((1, 3)); ok = full[:, :, 8] > 0; full = crisp(full[:, :, :8] / np.maximum(full[:, :, 8:], 1), ok); full, ok2 = dilate(full, ok, max(8, res // 85))
    full[~ok2] = [.03, .025, .02, 0, .6, 0, 0, 1]; q = full[:, :, 5:]; q /= np.maximum(np.linalg.norm(q, axis=2), 1e-6)[:, :, None]; folder = TEX if res == 1024 else TEX + str(res); os.makedirs(folder, exist_ok=True)
    png(os.path.join(folder, 'color.png'), srgb(full[:, :, :3])); png(os.path.join(folder, 'metalness.png'), full[:, :, 3]); png(os.path.join(folder, 'roughness.png'), full[:, :, 4]); png(os.path.join(folder, 'normal.png'), q * 0.5 + 0.5); print(f'painted at {R}, kept at {res}, in {time.time() - t:.1f} s', flush=True); material(objs, folder)

def load_blend(path): bpy.ops.wm.open_mainfile(filepath=path); s = bpy.context.scene; s.render.threads_mode = 'FIXED'; s.render.threads = 2
