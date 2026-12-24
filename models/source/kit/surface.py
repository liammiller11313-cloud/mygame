"""surface.py: the surface. Fills the one unwrap with where every texel sits on the gun, then paints each part in the gun's own space, so that grain and
scratches run over the seams, at double size, and averages them down. Out come <folder>/<Name>_color.png, _metalness.png, _roughness.png, _normal.png (OpenGL).

    looks = {'slide': su.look('blued', seed=3, then=letters), 'grip': su.look('walnut', along=(0, -.3, -.95)), 'odd': my_function}
    su.run(objs, looks, hands=[((0, 0, 0), .20)])

A look is a function (g, k) -> Mat for the texels k. g.P place, g.N normal, g.M place in the unwrap in studs (across the strip from its middle, along it), g.ao how open (1 = open), g.ao2 the same for
small corners, g.edge how sharp an edge, g.halo the same spread out, g.pid part, g.obj piece. Mat has c (linear colour), m metal, r rough, h height in studs. `then` is (m, g, k) or a list of such: what is laid over the material."""
import os, math, ctypes, hashlib, time, zlib, struct
import numpy as np, bpy
import shape as sh
from shape import smooth, pchip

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
        T.append(np.concatenate([co[lv[lt]], nr[lt], mt[lt], uv[lt]], 1).reshape(n, 30)); I.append(pid[pi] + 4096 * len(I))
    T = np.ascontiguousarray(np.concatenate(T), f32); I = np.ascontiguousarray(np.concatenate(I), np.int32); img = np.zeros((res, res, 14), f32); ident = np.zeros((res, res), np.int32); C.raster(_p(T), _p(I), len(T), res, res, _p(img), _p(ident))
    g = Ctx(); g.res = res; g.id = ident; g.tris = T; g.at = np.flatnonzero(ident.ravel() > 0); a = img.reshape(-1, 14)[g.at]; g.P = np.ascontiguousarray(a[:, :3]); n = a[:, 3:6]; g.N = np.ascontiguousarray(n / np.maximum(np.linalg.norm(n, axis=1), 1e-6)[:, None]); g.M = a[:, 6:8]; g.pid = ident.ravel()[g.at] & 4095; g.obj = ident.ravel()[g.at] >> 12
    g.su = np.linalg.norm(a[:, 8:11], axis=1); g.sv = np.linalg.norm(a[:, 11:14], axis=1); g.key = hashlib.md5(T.tobytes()).hexdigest()[:10]; return g

def apart(objs):
    """Every loose shell to a place of its own. Gives back where the points were."""
    home = []; count = 0; big = np.zeros(3); labs = []
    for o in objs:
        me = o.data; n = len(me.vertices); co = np.empty(n * 3, f32); me.vertices.foreach_get('co', co); home.append(co.copy()); e = np.empty(len(me.edges) * 2, np.int32); me.edges.foreach_get('vertices', e); e = e.reshape(-1, 2); lab = np.arange(n)
        while True:
            low = np.minimum(lab[e[:, 0]], lab[e[:, 1]]); new = lab.copy(); np.minimum.at(new, e[:, 0], low); np.minimum.at(new, e[:, 1], low); new = new[new]
            if (new == lab).all(): break
            lab = new
        u, k = np.unique(lab, return_inverse=True); k = k + count; count += len(u); co = co.reshape(-1, 3); lo, hi = np.full((count, 3), 9e9), np.full((count, 3), -9e9); np.minimum.at(lo, k, co); np.maximum.at(hi, k, co); big = np.maximum(big, (hi - lo).max(0)); labs.append((me, co, k, lo))
    for me, co, k, lo in labs: co = co - lo[k] + np.stack([k % 12, k // 12 % 12, k // 144], 1) * (big + .1); me.vertices.foreach_set('co', co.astype(f32).ravel()); me.update()          # each in a cell as large as the largest of them
    return home
def away(objs, names):
    """The named pieces each to a place of its own."""
    home = []; n = 0
    for o in objs:
        me = o.data; co = np.empty(len(me.vertices) * 3, f32); me.vertices.foreach_get('co', co); home.append(co.copy())
        if o.name in names: n += 1; co = co.reshape(-1, 3); co[:, 0] += 3.0 * n; me.vertices.foreach_set('co', co.ravel()); me.update()
    return home

def bake_helpers(objs, g, alone=()):
    """What only the renderer knows: how open each spot is, where the edges are, and the edges rounded into the normals. alone: pieces that move and show what lay under them; their shadow is taken mostly
    as if nothing were round them, and that of what they cover too. Kept in work/ and used again as long as the shape stays."""
    res = g.res; path = os.path.join(sh.NOW.work, f'help_{g.key}_{hashlib.md5(repr(sorted(alone)).encode()).hexdigest()[:4]}_{res}.npz')
    if os.path.exists(path): z = np.load(path); return z['ao'], z['nrm']
    s = bpy.context.scene; s.render.engine = 'CYCLES'; s.cycles.use_denoising = False; s.cycles.use_adaptive_sampling = False; m = bpy.data.materials.new('Bake'); m.use_nodes = True; n, l = m.node_tree.nodes, m.node_tree.links; n.clear(); out = n.new('ShaderNodeOutputMaterial'); img = n.new('ShaderNodeTexImage'); n.active = img
    keep = [list(o.data.materials) for o in objs]
    for o in objs: o.data.materials.clear(); o.data.materials.append(m); o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]; got = []
    em = n.new('ShaderNodeEmission'); cb = n.new('ShaderNodeCombineXYZ'); l.new(cb.outputs[0], em.inputs[0])
    for i, dist in ((0, 0.13), (2, 0.030)): a = n.new('ShaderNodeAmbientOcclusion'); a.samples = 6; a.inputs['Distance'].default_value = dist; l.new(a.outputs['AO'], cb.inputs[i])
    a = n.new('ShaderNodeAmbientOcclusion'); a.samples = 8; a.inside = True; a.inputs['Distance'].default_value = 0.0125; em2 = n.new('ShaderNodeEmission'); l.new(a.outputs['AO'], em2.inputs[0])
    bs = n.new('ShaderNodeBsdfPrincipled'); bv = n.new('ShaderNodeBevel'); bv.samples = 8; bv.inputs['Radius'].default_value = 0.0050; l.new(bv.outputs[0], bs.inputs['Normal'])
    for kind, node, smp in [('EMIT', em, 10), ('EMIT', em2, 10), ('NORMAL', bs, 14)] + ([('EMIT', em, 10)] if alone else []):
        home = apart(objs) if node is em2 else away(objs, alone) if len(got) == 3 else None
        im = bpy.data.images.new('bk_' + kind, res, res, alpha=True, float_buffer=True); im.colorspace_settings.name = 'Non-Color'; im.generated_color = (0, 0, 0, 0); img.image = im; l.new(node.outputs[0], out.inputs[0]); s.cycles.samples = smp; t = time.time()
        bpy.ops.object.bake(type=kind, margin=0, use_clear=False); a = np.empty(res * res * 4, f32); im.pixels.foreach_get(a); a = a.reshape(res, res, 4); d, _ = dilate(a[:, :, :3], a[:, :, 3] > 0.5, 4); got.append(d); [o.data.vertices.foreach_set('co', h) or o.data.update() for o, h in zip(objs, home or [])]; print(f'bake {kind}: {time.time() - t:.1f} s, {np.mean(a[:, :, 3] > .5):.0%} of the square used', flush=True)
    for o, k in zip(objs, keep): o.data.materials.clear(); [o.data.materials.append(q) for q in k]
    s.cycles.use_denoising = True; s.cycles.use_adaptive_sampling = True; got[0][:, :, 1] = got[1][:, :, 0]
    if alone: got[0][:, :, ::2] = got[0][:, :, ::2] * .3 + got[3][:, :, ::2] * .7
    np.savez(path, ao=got[0], nrm=got[2]); return got[0], got[2]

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

class Mat:
    def __init__(s, n, c=(.5, .5, .5), m=0.0, r=0.5): s.c = np.tile(np.asarray(c, f32), (n, 1)); s.m = np.full(n, m, f32); s.r = np.full(n, r, f32); s.h = np.zeros(n, f32)

def wood_wear(m, g, p, n, seed, story, count, raw=(.215, .120, .060)):
    """Dents pressed dark, scratches through the finish: old ones filled with dirt, new ones pale."""
    rng = np.random.default_rng(seed); D = knock(rng, p, n, count, (0.005, 0.015), (1.6, 4.5), (0.0006, 0.0021)); d, rim = dents(p, n, D); m.h -= d; m.c *= (1 - 0.34 * S(d, 0.0003, 0.0022) + 0.07 * rim * (d < 0.0004))[:, None]
    A = scatter(rng, p, n, int(count * 1.1), (0.03, 0.17), (0.0014, 0.0025), (0.0004, 0.0011), None, 1.0, 0.03); s, w = strokes(p, n, A); old = (w % 3 != 0); k = S(s, 0.0001, 0.0009); m.h -= s; m.c = np.where((old & (w >= 0))[:, None], m.c * (1 - 0.48 * k[:, None]), mix(m.c, np.asarray(raw, f32), 0.55 * k)); m.r = mix(m.r, 0.62, k * 0.7)
    if len(story): s, w = strokes(p, n, story); k = S(s, 0.0002, 0.0022); m.h -= s; m.c = mix(m.c, (.012, .007, .004), 0.86 * k); m.r = mix(m.r, 0.75, k)

# ── wood ─────────────────────────────────────────────────────────────────────
W_DARK, W_LOW, W_MID, W_HIGH, W_PALE = (.0150, .0068, .0038), (.0500, .0205, .0092), (.1060, .0440, .0180), (.1830, .0810, .0335), (.2600, .1290, .0580)
WALNUT = [(0.0, W_DARK), (0.26, W_LOW), (0.52, W_MID), (0.78, W_HIGH), (1.05, W_PALE)]
def grain(a, x, h, seed, curl=None, cut=False, tones=None):
    """Walnut: yearly rings cut by the shape, dark veins, fine fibre, pores. a runs along the grain. Gives colour, pores, ring darkness."""
    p = V(a, x, h); q = x * 0.55 + h * 0.835; r = -x * 0.835 + h * 0.55
    q = q + 0.040 * nz(p, (1.0, 2.2, 2.2), 2, seed) + 0.0110 * nz(p, (3.6, 6.0, 6.0), 3, seed + 1)
    if curl is not None: q = q + curl
    g = q * 41 + 1.5 * nz(V(q * 7.0, a * 0.5, r * 0.5), 1, 2, seed + 2); t = frac(g); ring = S(t, .22, .90) * (1 - S(t, .93, 1.0)); yr = np.floor(g); tint = nz(V(yr * 0.73, 0, 0), 1, 1, seed + 9)
    bands = nz(V(q * 8.5, a * 0.42, r * 1.1), 1, 3, seed + 3); vein = 1 - np.abs(nz(V(q * 10.5 + 4, a * 0.38, r * 0.9), 1, 2, seed + 4)) * 5.0; vein = S(vein, 0.0, 1.0) * S(nz(V(q * 3, a * 0.9, r), 1, 2, seed + 8), -0.35, 0.45)
    fibre = nz(V(a * 5.0, q * 150, r * 110), 1, 2, seed + 5); fine = nz(V(a * 16.0, q * 260, r * 200), 1, 2, seed + 11); figure = nz(V(a * 12 + q * 14, q * 5, r * 4), 1, 3, seed + 6)
    tone = 0.56 + 0.27 * bands - 0.25 * ring + 0.10 * tint + 0.095 * fibre + 0.06 * fine + 0.085 * figure - 0.42 * vein
    c = ramp(tone, tones or WALNUT)
    # the pores: fine, short, uneven, thickest where the dark wood of a year begins
    f1, _, k = cells(V(a * (1.0 if cut else 62.0) + 0.6 * nz(p, 9, 1, seed + 21), q * 215, r * 215), 1, seed + 7, 0.95); crowd = 0.45 * (1 - ring) + 0.22 * nz(V(a * 3.0, q * 14, r * 14), 1, 2, seed + 22); pore = S(0.44 - f1, 0.0, 0.18) * S(k + crowd, 0.66, 0.98) * (0.45 + 0.55 * S(nz(p, 40, 1, seed + 23), -.6, .6)); return c * (1 - 0.40 * pore[:, None]), pore, ring

def checker(a, b, pitch, deg, flat=0.80):
    """Two sets of cuts crossing: 1 on a diamond's top, 0 in the cut."""
    c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg)); return np.minimum(np.minimum(near(a * s + b * c, pitch), near(-a * s + b * c, pitch)) / (pitch / 2), flat) / flat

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
def soot(m, p, q, tint=(.0135, .0125, .0118)): q = np.clip(q, 0, 1); m.c = mix(m.c, tint, 0.90 * q); m.m *= 1 - 0.75 * q; m.r = mix(m.r, 0.80, 0.9 * q)

# ── what is laid over a material ─────────────────────────────────────────────
def paint_on(m, g, k, q, colour=(.70, .69, .64), worn=.35, seed=301, thick=.0006, rough=.62):
    """Paint put on by hand where q is 1: thin at its edges, dry where the brush ran out, rubbed off where the gun is rubbed. q: 0..1 for the texels k, e.g. from a marks.Canvas."""
    p = g.P[k]; dry = nz(p, (70, 26, 70), 3, seed); gone = S(nz(p, 17, 4, seed + 1) + 1.1 * g.halo[k] + 1.5 * g.edge[k], 1.05 - 1.1 * worn, 1.55 - .9 * worn); a = np.clip(S(q + .10 * dry * (q > .02), .22, .52) * (1 - .92 * gone), 0, 1)
    c = np.asarray(colour, f32) * (1 + .10 * dry[:, None]) * (1 - .16 * S(nz(p, 9, 3, seed + 2), 0, .9))[:, None]; m.c = mix(m.c, c, a); m.m = m.m * (1 - a); m.r = mix(m.r, rough, a); m.h += thick * a; return a
def ink(m, g, k, q, colour=(.012, .012, .016)):
    """A felt pen on cloth or wood."""
    a = S(q + .16 * nz(g.P[k], 90, 2, 311) * (q > .02), .2, .55) * (.86 + .14 * nz(g.P[k], 30, 2, 312)); m.c = mix(m.c, colour, .92 * np.clip(a, 0, 1)); m.r = mix(m.r, .7, a)
def fill(m, g, k, q, colour=(.62, .60, .55), worn=.3):
    """Letters cut in and filled with paint: call it after engrave()."""
    a = S(q, .25, .6) * (1 - worn * S(nz(g.P[k], 24, 3, 313), 0, .9)); m.c = mix(m.c, colour, a); m.m *= 1 - a; m.r = mix(m.r, .6, a)
def hand(g, k):
    """How much this place is under a hand: 0..1, from run(hands=)."""
    p = g.P[k]; a = np.zeros(len(p), f32)
    for c, r in g.hands: a = np.maximum(a, np.exp(-((p - np.asarray(c, f32)) ** 2).sum(1) / r ** 2))
    return a
def rub(m, g, k, where, to, rough, much=.6, seed=321):
    """Worn bright where a hand, a holster or a sleeve goes: where 0..1."""
    a = np.clip(where * (.75 + .5 * nz(g.P[k], 13, 4, seed)), 0, 1) * much; m.c = mix(m.c, to, a); m.r = mix(m.r, rough, a)
def area(g, k): """How many square studs these texels are."""; return float((g.su[k] * g.sv[k]).sum())
def line_wear(m, g, k, seed, count, to, much=.4, length=(.015, .09), axis=None):
    """Fine scratches of use, laid on at random: `count` on a square stud."""
    p, n = g.P[k], g.N[k]; count = int(round(count * min(area(g, k), 6))); rng = np.random.default_rng(seed); scratch_steel(m, p, n, scatter(rng, p, n, count, length, (.0011, .0020), (.0001, .0005), axis, .2 if axis is not None else 1.0, .02), to, much)
def frame_of(p, along):
    """Places along a direction, across it (sideways first) and up from it."""
    a = np.asarray(along, float); a = a / np.linalg.norm(a); x = np.array([1., 0, 0]) if abs(a[0]) < .9 else np.array([0, 0, 1.]); x = x - a * (x @ a); x /= np.linalg.norm(x); return (p @ a).astype(f32), (p @ x).astype(f32), (p @ np.cross(a, x)).astype(f32)

# ── the library ──────────────────────────────────────────────────────────────
# wear: (what shows at an edge, how rough that is, where it starts, where it is through). A higher start = less wear.
WEAR = dict(phosphate=((.235, .230, .222), .40, .40, .95), blued=(BRIGHT, .24, .30, .74), bright=((.60, .58, .55), .20, .30, .80), stainless=((.68, .66, .63), .22, .32, .82), anodized=((.62, .62, .63), .30, .46, .84), sand=((.60, .59, .57), .32, .50, .88),
            sheet=((.40, .39, .37), .34, .34, .56), polymer=((.095, .095, .098), .50, .42, .98), rubber=((.055, .053, .050), .88, .45, 1.0), bakelite=((.36, .125, .040), .40, .42, 1.0), brass=((.80, .58, .26), .20, .30, .85), copper=((.80, .42, .26), .22, .30, .85))
BASE = dict(phosphate=(.070, .072, .074, 1, .6), blued=(.044, .053, .080, 1, .32), bright=(.44, .43, .40, 1, .32), stainless=(.52, .51, .49, 1, .34), anodized=(.030, .031, .034, .8, .45), sand=(.36, .27, .165, .5, .5), sheet=(.105, .120, .080, 0, .5), polymer=(.026, .027, .029, 0, .6), rubber=(.016, .016, .016, 0, .85),
            walnut=(.106, .044, .018, 0, .42), birch=(.42, .27, .13, 0, .42), laminated=(.17, .085, .04, 0, .42), bakelite=(.19, .045, .014, 0, .25), brass=(.60, .39, .14, 1, .3), copper=(.60, .27, .15, 1, .3), tape=(.075, .068, .055, 0, .9), cord=(.12, .115, .07, 0, .85), white=(.68, .67, .62, 0, .6), vial=(.62, .66, .44, 0, .2), socket=(.05, .05, .055, 1, .35), dark=(.012, .011, .010, .5, .7), case=(.33, .32, .30, 1, .3), bore=(.03, .03, .03, 1, .4))
def worn_edges(m, g, k, p, kind, wear=1.0, seed=92):
    to, rough, lo, hi = WEAR[kind]; d = (1 - wear) * .30; return edges(m, g, k, p, lo + d, hi + d, np.asarray(to, f32), rough, .40, seed)

def phosphate(g, k, seed=1, light=1.0, wear=1.0, dirt=.7, scratches=24):
    """Grey-black, dead matt, a crystal grain one can see close up; rubbed through to soft grey steel."""
    p, n = g.P[k], g.N[k]; m = Mat(len(p), m=.92); f1, _, id_ = cells(p, 230, seed + 3); f, cl = nz(p, 95, 2, seed + 1), nz(p, 6, 4, seed); m.c = np.asarray((.058, .061, .064), f32) * (light * (1 + .07 * cl + .10 * f + .22 * (id_ - .5)))[:, None]; m.r = (.60 + .05 * cl + .06 * f).astype(f32); m.h += .00010 * (id_ - .5) + .00005 * f
    m.c = mix(m.c, (.050, .046, .038), .22 * S(nz(p, 4, 3, seed + 5), .1, 1.0)); w = S(nz(p, 9, 4, seed + 6) + .8 * g.halo[k], .35, 1.3); m.c = mix(m.c, (.135, .135, .133), .45 * wear * w); m.r = mix(m.r, .46, .5 * w); rub(m, g, k, hand(g, k), (.12, .12, .118), .40, .45 * wear)
    line_wear(m, g, k, seed + 7, scratches, WEAR['phosphate'][0], .55); worn_edges(m, g, k, p, 'phosphate', wear); grime(m, g, k, p, dirt); return m
def blued(g, k, seed=1, deep=1.0, wear=1.0, dirt=.75, scratches=30, along=(0, 1, 0), rusty=.15):
    """Old blue: deep where it is left, plum and grey where it thins, polished along `along`."""
    p, n = g.P[k], g.N[k]; a, x, h = frame_of(p, along); line = nz(V(a * 3, x * 90, h * 90), 1, 2, seed + 9); m = blue(p, n, line, seed, deep); m.h += .00007 * line; rub(m, g, k, np.maximum(hand(g, k), .8 * S(nz(p, (9, 4, 9), 3, seed + 6), .35, 1.1)), (.175, .175, .178), .29, .50 * wear)
    line_wear(m, g, k, seed + 7, scratches, SILVER, .40); worn_edges(m, g, k, p, 'blued', wear); rust(m, p, rusty, seed + 4); grime(m, g, k, p, dirt); return m
def bright(g, k, seed=1, light=1.0, wear=1.0, dirt=.8, scratches=40, along=(0, 1, 0), stain=.5):
    """Bare steel that hands and parts have polished: scratches along the way it moves, thin brown stains."""
    p, n = g.P[k], g.N[k]; a, x, h = frame_of(p, along); line = nz(V(a * 2.2, x * 130, h * 130), 1, 2, seed); m = Mat(len(p), np.asarray((.455, .440, .415)) * light, 1.0, .30); cl = nz(p, 7, 4, seed + 1); m.c *= (1 + .10 * cl + .13 * line)[:, None]; m.r += (.05 * cl + .07 * line).astype(f32); m.h += .00010 * line
    m.c = mix(m.c, (.235, .195, .155), stain * .55 * S(nz(p, 13, 4, seed + 2), .15, 1.0)); line_wear(m, g, k, seed + 3, scratches // 2, (.62, .60, .57), .5, (.05, .3), along); line_wear(m, g, k, seed + 7, scratches // 2, (.10, .095, .09), .35); worn_edges(m, g, k, p, 'bright', wear); rust(m, p, .25 * stain, seed + 4); grime(m, g, k, p, dirt); return m
def stainless(g, k, seed=1, light=1.0, wear=1.0, dirt=.55, scratches=24, along=(0, 1, 0)):
    """Brushed all one way, pale and even, never brown."""
    p, n = g.P[k], g.N[k]; a, x, h = frame_of(p, along); line = nz(V(a * 5, x * 210, h * 210), 1, 2, seed) * .7 + nz(V(a * 1.5, x * 70, h * 70), 1, 2, seed + 1) * .5; m = Mat(len(p), np.asarray((.545, .540, .525)) * light, 1.0, .35); m.c *= (1 + .11 * line + .04 * nz(p, 5, 3, seed + 2))[:, None]; m.r += (.055 * line).astype(f32); m.h += .00011 * line
    rub(m, g, k, hand(g, k), (.60, .59, .57), .25, .4 * wear); line_wear(m, g, k, seed + 7, scratches, (.72, .70, .67), .35); worn_edges(m, g, k, p, 'stainless', wear); grime(m, g, k, p, dirt, (.030, .028, .026)); return m
def anodized(g, k, seed=1, colour='black', light=1.0, wear=1.0, dirt=.7, scratches=22):
    """A thin hard skin on aluminum, even and satin; where it is through, white aluminum shows in small sharp nicks. colour: 'black', 'sand', or three numbers."""
    p, n = g.P[k], g.N[k]; sand = colour == 'sand'; c = (.028, .029, .033) if colour == 'black' else (.375, .275, .165) if sand else colour; kind = 'sand' if sand or not isinstance(colour, str) else 'anodized'; m = Mat(len(p), np.asarray(c) * light, .45 if kind == 'sand' else .72, .47 if kind == 'sand' else .43); f, cl = nz(p, 130, 2, seed + 1), nz(p, 4, 3, seed)
    m.c *= (1 + .05 * f + .07 * cl)[:, None]; m.r += (.03 * f + .03 * cl).astype(f32); m.h += .00006 * f; rub(m, g, k, hand(g, k), np.asarray(c) * 1.25 + .012, .32, .6 * wear); nick = S(nz(p, 62, 3, seed + 5) + 2.6 * g.halo[k] * S(g.ao2[k], .5, .8), 1.42, 1.62) * wear; m.c = mix(m.c, WEAR['anodized'][0], .8 * nick); m.m = mix(m.m, 1, nick)
    line_wear(m, g, k, seed + 7, scratches, np.asarray(c) * .35 + .20, .5); e = worn_edges(m, g, k, p, kind, wear * .9); m.m = mix(m.m, 1, e); grime(m, g, k, p, dirt, (.030, .024, .018) if kind == 'sand' else (.022, .018, .014)); return m
def sheet(g, k, seed=1, colour=(.105, .122, .078), wear=1.0, dirt=.8, chips=1.0, scratches=26, primer=(.175, .062, .038)):
    """Stamped steel sheet, painted: the paint thick and a little lumpy, chipped down to red primer and bare steel at edges and where it was knocked."""
    p, n = g.P[k], g.N[k]; m = Mat(len(p), colour, 0.0, .50); lump, cl = nz(p, 22, 3, seed + 1), nz(p, 5, 4, seed); m.c *= (1 + .10 * cl + .05 * lump)[:, None]; m.r += (.06 * cl).astype(f32); m.h += .00035 * lump + .00025; m.c = mix(m.c, np.asarray(colour) * 1.5 + .02, .35 * S(nz(p, 8, 4, seed + 8), .2, 1.1)); rub(m, g, k, hand(g, k), np.asarray(colour) * .8, .34, .6)
    q = nz(p, 34, 4, seed + 2, gain=.6) * .62 + nz(p, 9, 3, seed + 3) * .30 + 2.0 * g.edge[k] * S(g.ao2[k], .4, .8) + .95 * g.halo[k] - (1.62 - .22 * wear) + .20 * (chips - 1); a, b = S(q, -.045, .0), S(q, .035, .085)
    m.c = mix(m.c, primer, a); m.r = mix(m.r, .72, a); steel = np.asarray((.275, .265, .245), f32) * (1 + .16 * nz(p, 26, 3, seed + 4))[:, None]; m.c = mix(m.c, steel, b); m.m = np.maximum(m.m, .95 * b); m.r = mix(m.r, .40, b); m.h -= .0009 * a + .0004 * b
    line_wear(m, g, k, seed + 7, scratches, (.24, .23, .21), .5); rust(m, p, .30 * b + .06, seed + 5, 34); grime(m, g, k, p, dirt, (.028, .022, .015)); return m
def polymer(g, k, seed=1, colour=(.026, .027, .029), wear=1.0, dirt=.6, grain_=1.0, scratches=22):
    """Molded, with a fine pebble grain that hands have polished flat and shiny."""
    p, n = g.P[k], g.N[k]; m = Mat(len(p), colour, 0.0, .60); f1, _, _ = cells(p, 135, seed + 1); peb = S(f1, .15, .75); hd = np.clip(hand(g, k) * (.8 + .4 * nz(p, 8, 3, seed + 3)), 0, 1); flat = np.clip(1 - .85 * hd * wear, 0, 1) * grain_; m.h -= .0006 * peb * flat; m.c *= (1 + .07 * nz(p, 6, 3, seed) + .10 * (.5 - peb) * flat)[:, None]
    m.r = (.60 + .05 * nz(p, 18, 3, seed + 2) + .05 * peb * flat).astype(f32); m.r = mix(m.r, .30, .85 * hd * wear); m.c = mix(m.c, np.asarray(colour) * 1.9 + .022, .30 * S(nz(p, 7, 4, seed + 4), .2, 1.2) * wear * (1 - hd)); line_wear(m, g, k, seed + 7, scratches, np.asarray(colour) * 2 + .06, .5); worn_edges(m, g, k, p, 'polymer', wear)
    if max(colour) > .12: e = S(g.edge[k], .4, .9) * wear; m.c = mix(m.c, np.asarray(colour) * 1.35 + .03, .5 * e)
    grime(m, g, k, p, dirt, (.052, .045, .036) if max(colour) < .06 else (.030, .025, .018)); return m
def rubber(g, k, seed=1, colour=(.0165, .0160, .0158), wear=1.0, dust=.8):
    """Black that gives no light back, dust in every corner, grey where it has been stepped on."""
    p, n = g.P[k], g.N[k]; m = Mat(len(p), colour, 0.0, .86); f = nz(p, 60, 3, seed + 1); m.c *= (1 + .16 * f)[:, None]; m.h += .00025 * f; w = S(nz(p, 9, 4, seed + 2) + .9 * g.halo[k], .1, 1.3); m.c = mix(m.c, (.046, .044, .041), .55 * w * wear); worn_edges(m, g, k, p, 'rubber', wear); m.r = np.full(len(p), .86, f32) - .22 * hand(g, k)
    d = np.clip((.85 - g.ao2[k]) * 1.3 + (.8 - g.ao[k]) * .5 + .22 * nz(p, 14, 4, seed + 3), 0, 1) * dust; m.c = mix(m.c, (.105, .092, .070), .60 * d); return m
def _wood(g, k, seed, along, tones, oil, wear, count, story, curl, raw, coarse=1.0, pores=1.0, hold=.66):
    p, n = g.P[k], g.N[k]; a, x, h = along(p) if callable(along) else frame_of(p, along); m = Mat(len(p)); eye = np.exp(-(np.hypot((a - .35) / 1.6, h + .02) / .06) ** 2); c0, pore, ring = grain(a * coarse + seed * .37, x * coarse, h * coarse + seed * .11, seed, curl * (.060 * np.sin(h * 9 + a * 3.0 + seed) + .040 * eye), tones=tones); m.c = c0 / (1 - .40 * pore[:, None]) * (1 - .40 * pores * pore[:, None]); m.h -= (.00020 * pores * pore + .00006 * ring).astype(f32)
    m.r = (.50 - .10 * oil + .05 * nz(p, 9, 3, seed + 41) + .12 * pore * pores).astype(f32); hd = np.clip(hand(g, k) + .30 * nz(p, 6.5, 4, seed + 42) * hand(g, k), 0, 1); m.c = mix(m.c, m.c * [.56, .50, .48], hold * hd); m.r = mix(m.r, .33, .55 * hd); wood_wear(m, g, p, n, seed + 5, story or [], int(round(count * min(area(g, k), 3))), raw)
    e = S(g.edge[k] + .25 * nz(p, 36, 3, seed + 46), .42, .90) * wear; m.c = mix(m.c, np.asarray(raw) * 1.15, .62 * e); m.r = mix(m.r, .60, e); d = np.clip(1 - S(g.ao[k], .35, .80), 0, 1); m.c *= (1 - .52 * np.clip(d * (.8 + .4 * nz(p, 26, 3, seed + 44)), 0, 1))[:, None]; return m, a, x, h
def walnut(g, k, seed=11, along=(0, 1, 0), oil=1.0, wear=1.0, dents=40, story=None, curl=1.0):
    """Dark brown, veined, oiled; pale raw wood at knocked edges. along: which way it grew, or a function p -> along, across, up. story: cuts [x0 y0 z0 x1 y1 z1 width depth bow], e.g. from marks.cuts()."""
    return _wood(g, k, seed, along, WALNUT, oil, wear, dents, story, curl, (.215, .120, .060))[0]
BIRCH = [(0.0, (.120, .050, .016)), (.26, (.270, .135, .050)), (.52, (.400, .235, .100)), (.78, (.500, .325, .155)), (1.05, (.600, .430, .235))]
def birch(g, k, seed=31, along=(0, 1, 0), oil=1.0, wear=1.0, dents=40, story=None, stain=(.80, .60, .42)):
    """Honey yellow, closed, with flames across the grain and short brown flecks; hands leave it dark. stain: what it was once stained with."""
    m, a, x, h = _wood(g, k, seed, along, BIRCH, oil, wear, dents, story, .8, (.52, .37, .21), 1.0, .25, .74); fl = nz(V(a * 9 + 2.0 * nz(g.P[k], 3, 2, seed + 61), x * 2.0, h * 2.0), 1, 2, seed + 62); m.c *= (1 + .17 * fl)[:, None] * np.asarray(stain, f32); f1, _, id_ = cells(V(a * 26, x * 150, h * 150), 1, seed + 63); m.c *= (1 - .42 * S(.42 - f1, 0, .2) * (id_ > .72))[:, None]; m.r -= .03 * fl; return m
def laminated(g, k, seed=51, along=(0, 1, 0), layer=.0165, across=0, wear=1.0, dents=30, story=None, tints=((1.05, .92, .80), (.55, .50, .47), (.80, .60, .48))):
    """Thin boards glued together, each its own shade, with dark glue lines: on a round part they show as contour lines. across: 0 they lie side by side, 1 one on the other."""
    m, a, x, h = _wood(g, k, seed, along, [(q, tuple(np.array(c) * 1.05 + .010)) for q, c in WALNUT], 1.1, wear, dents, story, .2, (.30, .19, .10), 1.0, .7); q = (h if across else x) / layer + .10 * nz(V(a * 2, x, h), 1, 2, seed + 71); i = np.floor(q).astype(int); t = np.asarray(tints, f32)[(i * 7 + (i // 3)) % len(tints)]; e = np.abs(frac(q) - .5) * 2; m.c = np.clip(m.c * 1.55 + .012, 0, 1) * t; glue = S(e, .80, .97); m.c *= (1 - .62 * glue)[:, None]; m.h -= .00018 * glue; return m
def bakelite(g, k, seed=1, colour=(.215, .050, .0145), wear=1.0, dirt=.6, scratches=26):
    """Red-brown, half clear, cloudy with flakes of filler in it, a high shine gone dull in patches."""
    p, n = g.P[k], g.N[k]; m = Mat(len(p), colour, 0.0, .20); w = p + .05 * np.stack([nz(p, 6, 2, seed + i) for i in range(3)], 1); sw = nz(w, (11, 5, 7), 4, seed + 4); m.c = mix(np.asarray(colour) * [.34, .30, .34], np.asarray(colour) * [1.55, 2.1, 2.0], np.clip(.46 + .52 * sw, 0, 1)); f1, _, id_ = cells(p * np.asarray([1, .55, 1], f32), 62, seed + 6); fl = S(.36 - f1, 0, .16); m.c = mix(m.c, np.asarray(colour) * [2.1, 3.2, 3.0], .55 * fl * (id_ > .62)); m.c = mix(m.c, np.asarray(colour) * .22, .55 * fl * (id_ < .25))
    m.r = (.21 + .07 * S(nz(p, 6, 4, seed + 7), -.1, 1.0)).astype(f32); m.h += .00010 * nz(p, 24, 2, seed + 8); line_wear(m, g, k, seed + 9, scratches, np.asarray(colour) * 1.7 + .03, .45); worn_edges(m, g, k, p, 'bakelite', wear); grime(m, g, k, p, dirt); return m
def _yellow(g, k, seed, base, dull, kind, polish, dirt, wear):
    p, n = g.P[k], g.N[k]; m = Mat(len(p), base, 1.0, .27); t = S(nz(p, 9, 4, seed) + .9 * (1 - g.ao[k]) - .9 * hand(g, k), -.35, 1.0) * (1.25 - polish); m.c = mix(m.c, dull, np.clip(.75 * t, 0, 1)); m.r = (m.r + .22 * t + .03 * nz(p, 40, 2, seed + 1)).astype(f32); line_wear(m, g, k, seed + 7, 18, np.asarray(base) * 1.3, .4); worn_edges(m, g, k, p, kind, wear); grime(m, g, k, p, dirt, (.030, .021, .010)); return m
def brass(g, k, seed=1, polish=.6, dirt=.75, wear=1.0): "Warm yellow, brown where nobody rubs it."; return _yellow(g, k, seed, (.640, .415, .150), (.215, .125, .045), 'brass', polish, dirt, wear)
def copper(g, k, seed=1, polish=.55, dirt=.75, wear=1.0): "Red, going to dark brown."; return _yellow(g, k, seed, (.640, .275, .150), (.170, .070, .040), 'copper', polish, dirt, wear)
def tape(g, k, seed=70, colour=(.075, .068, .055), rub_=.55, thread=.0112):
    """Old cloth tape, any colour: a weave one feels rather than counts, folds, grey where it has rubbed, frayed along its edges. Its strips have to run along v (grid() and sweep() do that)."""
    p, n = g.P[k], g.N[k]; c = np.asarray(colour, f32); u, v = g.M[k, 0] + .0034 * nz(p, 11, 3, seed), g.M[k, 1] + .0034 * nz(p, 11, 3, seed + 1); m = Mat(len(p), r=.90); t = thread; iu, iv = np.floor(u / t), np.floor(v / t); fu, fv = frac(u / t) - .5, frac(v / t) - .5; over = (iu + iv) % 2 == 0
    warp = np.cos(np.pi * fu) * (.55 + .45 * np.cos(np.pi * fv)); weft = np.cos(np.pi * fv) * (.55 + .45 * np.cos(np.pi * fu)); hh = np.where(over, warp, weft) * (.45 + .55 * S(nz(p, 9, 3, seed - 1), -.5, .5)); thr = np.where(over, nz(V(iu * .91, v * 6, 0), 1, 2, seed + 2), nz(V(iv * .87, u * 6, 5), 1, 2, seed + 3)); fold = nz(V((u + .75 * v) * 26 + .35 * nz(p, 7, 2, seed - 2), (v - .75 * u) * 5.5, 0), 1, 3, seed + 9, gain=.42)
    m.h += .00070 * hh + .0022 * fold; m.c = mix(c * .68, c * 1.25, np.clip(.5 + .38 * thr + .40 * nz(p, 11, 3, seed + 4), 0, 1)); half = np.maximum(np.abs(u).max(), 1e-3); edge = S(np.abs(u) / half, .84, .98); r_ = np.clip(S(nz(p, 7, 4, seed + 5) + .55 * fold, -.10, .95) + .8 * S(g.edge[k], .3, .8), 0, 1); m.c = mix(m.c, c * 1.5 + .055, rub_ * r_ * (.80 + .20 * hh)); m.c *= ((.80 + .20 * S(hh, .1, .8)) * (1 + .10 * fold))[:, None]
    m.c *= (1 - .50 * np.clip(np.clip(.9 - g.ao[k], 0, 1) * 1.2 + .45 * S(nz(p, 5, 3, seed + 7), .1, .8), 0, 1))[:, None]; loose = nz(V(u * 14, v * 170, 0), 1, 2, seed + 8); m.h += .0010 * edge * loose; m.c *= (1 + .22 * edge * loose)[:, None]; return m
def cord(g, k, seed=1, colour=(.125, .118, .072), second=(.060, .062, .045), strand=.0125, dirt=.8):
    """Braided cord. For tube() and coil(): u runs round it, v along it. Two shades of yarn cross each other."""
    p = g.P[k]; u, v = g.M[k, 0], g.M[k, 1]; a, b = (v + u * 1.25) / strand, (v - u * 1.25) / strand; ia, ib = np.floor(a), np.floor(b); over = (ia + ib) % 2 == 0; fa, fb = frac(a) - .5, frac(b) - .5; hh = np.where(over, np.cos(np.pi * fa) * (.6 + .4 * np.cos(np.pi * fb)), np.cos(np.pi * fb) * (.6 + .4 * np.cos(np.pi * fa))); m = Mat(len(p), r=.86); dark = np.where(over, ia % 4 == 0, ib % 4 == 1)
    m.c = np.where(dark[:, None], np.asarray(second, f32), np.asarray(colour, f32)) * (.62 + .48 * hh + .10 * nz(p, 60, 2, seed))[:, None]; m.h += .0016 * hh; m.c = mix(m.c, np.asarray(colour) * 1.5 + .04, .35 * S(nz(p, 12, 3, seed + 1) + g.halo[k], .1, 1.2)); q = np.clip((.85 - g.ao[k]) * 1.1 + .35 * hand(g, k) + .2 * nz(p, 8, 3, seed + 2), 0, 1) * dirt; m.c = mix(m.c, (.022, .018, .013), .62 * q); return m
def white(g, k, seed=1, over='phosphate', colour=(.70, .69, .64), worn=.4, **kw):
    """A whole part brushed white by hand, over another material."""
    m = LOOKS[over](g, k, seed=seed, **kw); paint_on(m, g, k, np.ones(len(k), f32), colour, worn, seed + 301); return m
def vial(g, k, seed=1, colour='green', dirt=.5):
    """A glow vial with its light gone: milky glass, slightly green-yellow, or 'amber'. Paler in the middle, a thread of the dead stuff in it, dust round its foot."""
    p, n = g.P[k], g.N[k]; amber = colour == 'amber'; c = np.asarray((.600, .345, .105) if amber else (.560, .610, .385) if colour == 'green' else colour, f32); m = Mat(len(p), c, 0.0, .17); cl = nz(p, 45, 3, seed); m.c *= (1 + .10 * cl)[:, None]; m.c = mix(m.c, c * .45 + .42, .45 * S(g.ao2[k], .70, 1.0) * S(cl, -.6, .8)); m.c = mix(m.c, c * [.50, .52, .45], .60 * (1 - S(g.ao2[k], .35, .85)))
    m.r = (.17 + .06 * S(nz(p, 70, 2, seed + 1), 0, 1)).astype(f32); q = np.clip((.70 - g.ao2[k]) * 1.6, 0, 1) * dirt; m.c = mix(m.c, (.10, .085, .055), .55 * q); return m
def socket(g, k, seed=1, deep=1.0, wear=1.0):
    """The rim a vial sits in: nearly black, its top edge polished once round."""
    p, n = g.P[k], g.N[k]; m = blue(p, n, nz(p, 40, 2, seed), seed + 1, .62 * deep); e = S(g.edge[k] * (1 + .5 * nz(p, 25, 2, seed + 2)), .45, .95) * S(g.ao2[k], .55, .85); m.c = mix(m.c, (.30, .29, .28), .60 * wear * e); m.r = mix(m.r, .28, e); q = 1 - S(g.ao2[k], .25, .62); m.c = mix(m.c, (.010, .009, .008), .8 * q); m.r = mix(m.r, .7, q); return m
def dark(g, k, light=1.0): "The floor of a slot, the inside of anything."; m = Mat(len(k), np.asarray((.0145, .0130, .0118)) * light, .5, .72); m.c *= (1 + .2 * nz(g.P[k], 20, 3, 5))[:, None]; return m
def bore(g, k, mouth=None, axis=(0, 1, 0), deep=.26, light=1.0):
    """Down a barrel: polished at the mouth, black further in. mouth: a point at the muzzle; without it the place is taken from how open it is."""
    p = g.P[k]; d = -((p - np.asarray(mouth, f32)) @ np.asarray(axis, f32)) if mouth is not None else (1 - g.ao[k]) * deep * 1.2; m = Mat(len(p), np.asarray((.135, .130, .124)) * light, 1.0, .32); m.c *= (1 + .22 * nz(p, (40, 7, 40), 3, 131))[:, None]; m.c *= 1 - .95 * S(d, -.02, deep)[:, None]; soot(m, p, .5 * np.exp(-np.abs(d) / .03)); return m
def case_colours(g, k, seed=1, left=.4, wear=1.0, dirt=.8, scratches=30):
    """Case hardened: blue, straw and brown clouds; left = how much of them is left (0 grey steel, 1 new)."""
    p, n = g.P[k], g.N[k]; m = case(p, seed); b = grey(p, seed + 20, .95, .9); m.c = mix(b.c, m.c, left); m.r = mix(b.r, m.r, left); m.h += b.h; line_wear(m, g, k, seed + 7, scratches, BRIGHT, .42); edges(m, g, k, p, .30, .80, BRIGHT * 1.06, .22); rust(m, p, .15, seed + 4); grime(m, g, k, p, dirt); return m
def end_grain(g, k, seed=11, along=(0, 1, 0), raw=((.215, .120, .060), (.500, .345, .200)), dirt=.4):
    """Sawn wood seen end on: pale, with the tree's rings and the saw's lines."""
    p = g.P[k]; a, x, h = along(p) if callable(along) else frame_of(p, along); m = Mat(len(p), r=.80); c, pore, _ = grain(a * 0 + 1.25, x, h, seed, cut=True); m.c = mix(np.asarray(raw[0], f32), np.asarray(raw[1], f32), np.clip(c.mean(1) * 7.5, 0, 1)); m.c *= (1 - .35 * pore)[:, None]; saw = nz(V((h + .3 * x) * 190, x * 3, 0), 1, 2, seed + 61); m.h += .0010 * saw - .0010 * pore; m.c *= (1 + .15 * saw)[:, None]; q = np.clip(.10 + .5 * S(g.halo[k], .05, .4) + .3 * nz(p, 10, 4, seed + 63), 0, 1) * dirt * 2; m.c = mix(m.c, m.c * [.42, .35, .29], q); return m
def cutout(g, k, seed=1):
    """Fresh cut metal: the crown of a barrel, a filed face."""
    p, n = g.P[k], g.N[k]; m = Mat(len(p), BRIGHT * 1.15, 1.0, .36); l = nz(V(p[:, 2] * 255 + p[:, 0] * 60, 0, 1), 1, 2, seed); m.h += .0003 * l; m.c *= (1 + .15 * l)[:, None]; grime(m, g, k, p, .6); return m
LOOKS = dict(phosphate=phosphate, blued=blued, bright=bright, stainless=stainless, anodized=anodized, sheet=sheet, polymer=polymer, rubber=rubber, walnut=walnut, birch=birch, laminated=laminated, bakelite=bakelite, brass=brass, copper=copper, tape=tape, cord=cord, white=white, vial=vial, socket=socket, dark=dark, bore=bore, case=case_colours, end_grain=end_grain, cutout=cutout)
def look(name, then=(), **kw):
    """A material by name with its numbers, and what is laid over it."""
    then = [then] if callable(then) else list(then); fn = LOOKS[name]
    def f(g, k):
        m = fn(g, k, **kw); [q(m, g, k) for q in then]; return m
    f.kind = name; f.colour = kw.get('colour'); return f
ALWAYS = dict(slot=look('dark'), bore=look('bore'), maginside=look('dark', light=1.6), socket=look('socket'), vial=look('vial'))      # parts the shapes name themselves
def flat_colours(looks):
    """For shape.clay(): each part in its material's own colour."""
    out = {}
    for k, f in {**ALWAYS, **looks}.items():
        kind = getattr(f, 'kind', None)
        if kind: b = BASE.get(kind, (.4, .4, .4, 1, .4)); b = BASE['sand'] if f.colour == 'sand' else (.60, .345, .105, 0, .2) if f.colour == 'amber' else (*f.colour, *b[3:]) if isinstance(f.colour, (tuple, list)) else b; out[k] = b
    return out


# ── out ──────────────────────────────────────────────────────────────────────
def png(path, a):
    """8 bit, bottom row first in, top row first out."""
    a = np.clip(np.rint(np.asarray(a) * 255), 0, 255).astype(np.uint8)[::-1]; h, w = a.shape[:2]; ch = 1 if a.ndim == 2 else a.shape[2]; raw = np.concatenate([np.zeros((h, 1), np.uint8), a.reshape(h, -1)], 1).tobytes(); k = lambda t, d: struct.pack('>I', len(d)) + t + d + struct.pack('>I', zlib.crc32(t + d))
    open(path, 'wb').write(b'\x89PNG\r\n\x1a\n' + k(b'IHDR', struct.pack('>IIBBBBB', w, h, 8, {1: 0, 3: 2}[ch], 0, 0, 0)) + k(b'IDAT', zlib.compress(raw, 6)) + k(b'IEND', b''))
def srgb(c): return np.where(c <= 0.0031308, c * 12.92, 1.055 * np.maximum(c, 1e-9) ** (1 / 2.4) - 0.055)

def soft(g, v, sigma, k=slice(None)):
    """v spread out a little over the unwrap, inside the islands only. k: which of the texels v is for."""
    at = g.at[k]; r = int(sigma * 2.5)
    if not len(at): return np.zeros(0, f32)
    y, x = at // g.res, at % g.res; y = y - y.min() + r; x = x - x.min() + r; a = np.zeros((y.max() + r + 1, x.max() + r + 1), f32); w = np.zeros_like(a); a[y, x] = v; w[y, x] = 1; q = np.exp(-0.5 * (np.arange(-r, r + 1) / sigma) ** 2).astype(f32)          # only the piece of the picture these texels lie in
    for ax in (0, 1): a, w = sum(c * np.roll(a, i - r, ax) for i, c in enumerate(q)), sum(c * np.roll(w, i - r, ax) for i, c in enumerate(q))
    return (a / np.maximum(w, 1e-6))[y, x]

def normals(g, H_, base, strength=1.0):
    """The baked round edges, with the painted height on top."""
    res = g.res; h = np.zeros(res * res, f32); h[g.at] = H_; ok = np.zeros(res * res, bool); ok[g.at] = True; r, c = g.at // res, g.at % res; out = []
    for dr, dc, size in ((0, 1, g.su), (1, 0, g.sv)):
        a = np.clip(r + dr, 0, res - 1) * res + np.clip(c + dc, 0, res - 1); b = np.clip(r - dr, 0, res - 1) * res + np.clip(c - dc, 0, res - 1); far = lambda q: np.linalg.norm(g.Pf[q] - g.P, axis=1) < 4 * size + 1e-4
        ga, gb = ok[a] & far(a), ok[b] & far(b); d = np.where(ga, h[a], H_) - np.where(gb, h[b], H_); out.append(d / (np.maximum(ga.astype(f32) + gb, 1) * np.maximum(size, 1e-6)))
    d = np.stack([-out[0] * strength, -out[1] * strength, np.ones(len(H_), f32)], 1); d /= np.linalg.norm(d, axis=1)[:, None]; b = base.reshape(-1, 3)[g.at] * 2 - 1; b /= np.maximum(np.linalg.norm(b, axis=1), 1e-6)[:, None]; q = np.stack([b[:, 0] * d[:, 2] + d[:, 0] * b[:, 2], b[:, 1] * d[:, 2] + d[:, 1] * b[:, 2], b[:, 2] * d[:, 2]], 1); return q / np.linalg.norm(q, axis=1)[:, None]

def twice(a):
    """A picture at double size, softly."""
    a = np.repeat(np.repeat(a, 2, 0), 2, 1); [a := (np.roll(a, 1, ax) + 2 * a + np.roll(a, -1, ax)) / 4 for ax in (0, 1)]; return a.astype(f32)

def crisp(a, ok, much=(.45, .45, .45, 0, .30, 0, 0, 0), limit=.35):
    """Averaging down softens; this gives the colour some of its bite back, without rings: a texel may leave its neighbours' range by a third of that range at most."""
    w = ok.astype(f32); b = a * w[:, :, None]; lo, hi = np.where(ok[:, :, None], a, 9e9), np.where(ok[:, :, None], a, -9e9)
    for ax in (0, 1): b, w = (np.roll(b, 1, ax) + 2 * b + np.roll(b, -1, ax)) / 4, (np.roll(w, 1, ax) + 2 * w + np.roll(w, -1, ax)) / 4; lo, hi = np.minimum(lo, np.minimum(np.roll(lo, 1, ax), np.roll(lo, -1, ax))), np.maximum(hi, np.maximum(np.roll(hi, 1, ax), np.roll(hi, -1, ax)))
    q = a + (a - b / np.maximum(w, 1e-6)[:, :, None]) * np.asarray(much, f32); r = (hi - lo) * limit; low = np.where(np.arange(8) < 3, np.maximum(lo - r, lo * .7), lo - r)      # beside bright steel that third is so much that dark wood would lose its green and blue
    return np.where(ok[:, :, None], np.clip(np.clip(q, low, hi + r), 0 * a - (np.arange(8) > 4), 1), a).astype(f32)

MAPS = ('color', 'metalness', 'roughness', 'normal')
def picture(name): return os.path.join(sh.NOW.folder, f'{sh.NOW.name}_{name}.png')
def material(objs, folder=None, name=None):
    """The game's material: the four pictures and nothing else."""
    folder = folder or sh.NOW.folder; name = name or sh.NOW.name; m = bpy.data.materials.new(name); m.use_nodes = True; n, l = m.node_tree.nodes, m.node_tree.links; b = n['Principled BSDF']; put = {}
    for k in MAPS: im = bpy.data.images.load(os.path.join(folder, f'{name}_{k}.png'), check_existing=True); im.colorspace_settings.name = 'sRGB' if k == 'color' else 'Non-Color'; t = n.new('ShaderNodeTexImage'); t.image = im; put[k] = t.outputs['Color']
    l.new(put['color'], b.inputs['Base Color']); l.new(put['metalness'], b.inputs['Metallic']); l.new(put['roughness'], b.inputs['Roughness']); q = n.new('ShaderNodeNormalMap'); l.new(put['normal'], q.inputs['Color']); l.new(q.outputs[0], b.inputs['Normal'])
    for o in objs: o.data.materials.clear(); o.data.materials.append(m)

def paint_all(g, looks):
    n = len(g.at); C_, M_, R_, H_ = np.zeros((n, 3), f32), np.zeros(n, f32), np.zeros(n, f32), np.zeros(n, f32); looks = {**ALWAYS, **looks}; miss = [q for q in sh.NOW.parts if q not in looks and (g.pid == sh.NOW.parts[q]).any()]; assert not miss, f'no look for {miss}'
    for name, num in sh.NOW.parts.items():
        k = np.flatnonzero(g.pid == num)
        if len(k):
            t = time.time(); m = looks[name](g, k); C_[k] = m.c; M_[k] = m.m; R_[k] = m.r; H_[k] = m.h; t = time.time() - t
            if t > 3: print(f'  {name}: {t:.0f} s for {len(k)} texels', flush=True)
    return np.clip(C_, 0, 1), np.clip(M_, 0, 1), np.clip(R_, .14, 1), H_

def run(objs, looks, hands=(((0, 0, 0), .19),), res=1024, ss=2, alone=()):
    """Paints every part and writes the four pictures. hands: [(point, how far a hand reaches)]. alone: pieces that move away from what they cover. ss=1: a quick, coarser try."""
    t = time.time(); R = res * ss; g = gather(objs, R); print(f'unwrap filled: {len(g.at) / R**2:.0%} of the square, {time.time() - t:.1f} s', flush=True); ao, nrm = bake_helpers(objs, type('B', (), dict(res=res, key=g.key)), alone); t = time.time()
    none = nrm.max(2) < .05; nrm = np.where(none[:, :, None], np.array([.5, .5, 1], f32), nrm); ao = np.where(none[:, :, None], np.array([.5, 1, .5], f32), ao)              # slivers that are thinner than a texel: flat, not black
    if ss == 2: ao, nrm = twice(ao), twice(nrm)
    a = ao.reshape(-1, 3)[g.at]; g.ao, g.edge, g.ao2 = a[:, 0], 1 - a[:, 1], a[:, 2]; g.Pf = np.zeros((R * R, 3), f32); g.Pf[g.at] = g.P; g.halo = soft(g, g.edge, 5.0 * R / 1024); g.hands = list(hands)
    c, m, r, h = paint_all(g, looks); h = soft(g, h, .7 * R / 2048); n = normals(g, h, nrm)             # the heights a touch rounder, so that slanting cuts do not turn into steps
    full = np.zeros((R * R, 9), f32); full[g.at] = np.concatenate([c, m[:, None], r[:, None], n, np.ones((len(c), 1), f32)], 1)
    full = full.reshape(res, ss, res, ss, 9).sum((1, 3)); ok = full[:, :, 8] > 0; full = crisp(full[:, :, :8] / np.maximum(full[:, :, 8:], 1), ok); full, ok2 = dilate(full, ok, max(8, res // 85))
    full[~ok2] = [.03, .025, .02, 0, .6, 0, 0, 1]; q = full[:, :, 5:]; q /= np.maximum(np.linalg.norm(q, axis=2), 1e-6)[:, :, None]
    png(picture('color'), srgb(full[:, :, :3])); png(picture('metalness'), full[:, :, 3]); png(picture('roughness'), full[:, :, 4]); png(picture('normal'), q * .5 + .5); print(f'painted at {R}, kept at {res}, in {time.time() - t:.1f} s', flush=True)
