"""One square of four pictures for a set of things, out of ordinary Blender objects. See README.md."""
import json, math, os, sys, time, warnings
warnings.filterwarnings('ignore', category=DeprecationWarning)
import bpy, bmesh
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

GAP = 4            # texels between two islands
MOST_PIECE, MOST_SET = 4500, 28000
T0 = time.time()

def say(*a): print('[%6.1f]' % (time.time() - T0), *a, flush=True)

def begin(threads=2):
    """An empty scene, Cycles on the processor."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s = bpy.context.scene
    s.render.engine = 'CYCLES'; s.cycles.device = 'CPU'; s.render.threads_mode = 'FIXED'; s.render.threads = threads
    s.cycles.use_adaptive_sampling = False; s.render.use_persistent_data = False
    if s.world is None: s.world = bpy.data.worlds.new('World')
    return s

def _alone(objs, active=None):
    if bpy.context.object and bpy.context.object.mode != 'OBJECT': bpy.ops.object.mode_set(mode='OBJECT')
    for o in bpy.context.view_layer.objects: o.select_set(False)
    for o in objs: o.hide_set(False); o.select_set(True)
    bpy.context.view_layer.objects.active = active or objs[0]

def _plain(o):
    """The object with its modifiers done, in triangles. Its place in the room (matrix) stays as it is, so 'Object' coordinates do too."""
    dg = bpy.context.evaluated_depsgraph_get(); me = bpy.data.meshes.new_from_object(o.evaluated_get(dg), preserve_all_data_layers=True, depsgraph=dg)
    bm = bmesh.new(); bm.from_mesh(me)
    if any(len(f.verts) > 3 for f in bm.faces):
        had = me.has_custom_normals
        if had:                                     # keep them over the cut
            mod = o.modifiers.new('tri', 'TRIANGULATE'); mod.keep_custom_normals = True
            dg = bpy.context.evaluated_depsgraph_get(); me = bpy.data.meshes.new_from_object(o.evaluated_get(dg), preserve_all_data_layers=True, depsgraph=dg)
        else:
            bmesh.ops.triangulate(bm, faces=bm.faces[:], quad_method='BEAUTY'); bm.to_mesh(me)
    bm.free(); me.name = o.name + '.low'
    old = o.data; o.modifiers.clear()
    if o.type == 'MESH': o.data = me; return o
    n = bpy.data.objects.new(o.name + '.m', me); n.matrix_world = o.matrix_world.copy(); bpy.context.scene.collection.objects.link(n)
    for k in o.keys(): n[k] = o[k]
    bpy.data.objects.remove(o); return n

def _get(coll, name, shape, dtype=np.float32):
    a = np.empty(int(np.prod(shape)), dtype); coll.foreach_get(name, a); return a.reshape(shape)

def islands(vert, uv):
    """vert (n,3) numbers of corners, uv (n,3,2) -> number of the island of each triangle."""
    n = len(vert); q = np.round(uv.reshape(-1, 2) * 262144).astype(np.int64)
    key = np.stack([vert.reshape(-1), q[:, 0], q[:, 1]], 1); _, node = np.unique(key, axis=0, return_inverse=True); node = node.reshape(-1, 3)
    p = list(range(node.max() + 1))
    def f(i):
        while p[i] != i: p[i] = p[p[i]]; i = p[i]
        return i
    for a, b, c in node.tolist():
        a = f(a); b = f(b); p[b] = a; c = f(c); p[c] = a
    r = np.array([f(a) for a in node[:, 0].tolist()]); return np.unique(r, return_inverse=True)[1]

def _cover(uv, N, who, calm=()):
    """Which island covers each texel (0 none), and texels claimed by two different triangles that are not neighbours in the picture."""
    m = np.zeros((N, N), np.int32); twice = np.zeros((N, N), bool); P = uv * N
    for t in range(len(uv)):
        a, b, c = P[t]; x0, y0 = np.floor(P[t].min(0) - .5).astype(int); x1, y1 = np.ceil(P[t].max(0) + .5).astype(int); x0, y0 = max(x0, 0), max(y0, 0); x1, y1 = min(x1, N), min(y1, N)
        if x1 <= x0 or y1 <= y0: continue
        X, Y = np.meshgrid(np.arange(x0, x1) + .5, np.arange(y0, y1) + .5); d = (b[0] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (b[1] - a[1])
        if abs(d) < 1e-9: continue
        u = ((X - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (Y - a[1])) / d; v = ((b[0] - a[0]) * (Y - a[1]) - (X - a[0]) * (b[1] - a[1])) / d
        i = (u > 1e-4) & (v > 1e-4) & (u + v < 1 - 1e-4); s = m[y0:y1, x0:x1]; w = who[t] + 1; twice[y0:y1, x0:x1] |= i & (s != 0) & ((s != w) | (who[t] not in calm)); s[i] = w
    return m, twice

def _grow(m, k):
    m = m.copy()
    for _ in range(k):
        o = m.copy()
        for ax, d in ((0, 1), (0, -1), (1, 1), (1, -1)):
            r = np.roll(m, d, ax); e = (o == 0) & (r != 0); o[e] = r[e]
        m = o
    return m

def fill(img, have, steps=24):
    """What is between the islands takes the colour of the nearest island."""
    img = img.copy(); have = have.copy()
    for _ in range(steps):
        if have.all(): break
        s = np.zeros_like(img); n = np.zeros(have.shape, np.float32)
        for dx in (-1, 0, 1):
            for dy in (-1, 0, 1):
                if dx or dy: h = np.roll(have, (dy, dx), (0, 1)); s += np.roll(img, (dy, dx), (0, 1)) * h[..., None]; n += h
        e = ~have & (n > 0); img[e] = s[e] / n[e][:, None]; have |= e
    if not have.all(): img[~have] = img[have].mean(0)
    return img

def _srgb(x): x = np.clip(x, 0, 1); return np.where(x <= .0031308, x * 12.92, 1.055 * np.power(np.maximum(x, 1e-9), 1 / 2.4) - .055)

def save(path, a, data=True):
    """a (h, w, 3) from below upward, 0..1, just as it goes into the file."""
    h, w = a.shape[:2]; im = bpy.data.images.new('out', w, h, alpha=False, float_buffer=False); im.colorspace_settings.name = 'sRGB' if not data else 'Non-Color'
    px = np.ones((h, w, 4), np.float32); px[..., :3] = np.clip(a, 0, 1); im.pixels.foreach_set(px.ravel()); im.filepath_raw = path; im.file_format = 'PNG'; im.save(); bpy.data.images.remove(im)

def _pack(F, U, size, cell=2):
    """Islands into the square by their outline, as large as they go. F corners, U (n, 3, 2) already in the sizes wanted against each other."""
    import ctypes, subprocess
    here = os.path.dirname(os.path.abspath(__file__)); so, c = os.path.join(here, 'pack.lib'), os.path.join(here, 'pack.c')
    try:
        if not os.path.exists(so) or os.path.getmtime(so) < os.path.getmtime(c): t = '%s.%d' % (so, os.getpid()); subprocess.check_call(['gcc', '-O3', '-shared', '-fPIC', c, '-o', t, '-lm']); os.replace(t, so)
        lib = ctypes.CDLL(so)
    except Exception as e: say('no fast packer:', e); return None
    isl = islands(F, U); k = isl.max() + 1; order = np.argsort(isl, kind='stable'); start = np.concatenate([[0], np.cumsum(np.bincount(isl, minlength=k))]); P = U[order].copy(); size2 = np.zeros((k, 2))
    for i in range(k):                                      # each turned so that its box is smallest
        q = P[start[i]:start[i + 1]].reshape(-1, 2); best = None
        for a in range(0, 90, 3):
            r = math.radians(a); m = np.array([[math.cos(r), -math.sin(r)], [math.sin(r), math.cos(r)]]); w = q @ m.T; e = np.ptp(w, 0); v = e[0] * e[1] + 1e-3 * e.sum() * e.max()
            if best is None or v < best[0] * .995: best = (v, w - w.min(0), e)
        P[start[i]:start[i + 1]] = best[1].reshape(-1, 3, 2); size2[i] = best[2]
    seq = np.argsort(-(size2.max(1) + .5 * size2.min(1))); tri = np.concatenate([P[start[i]:start[i + 1]] for i in seq]).reshape(-1, 6); fr = np.concatenate([[0], np.cumsum([start[i + 1] - start[i] for i in seq])]).astype(np.int32); sz = size2[seq]
    N = (size - 4) // cell; gap = int(math.ceil(GAP / cell)); X, Y, T = (np.zeros(k, np.int32) for _ in range(3)); ptr = lambda a: a.ctypes.data_as(ctypes.c_void_p)
    def go(s): return lib.pack(ctypes.c_int(k), ptr(fr), ptr(np.ascontiguousarray(tri)), ptr(np.ascontiguousarray(sz)), ctypes.c_double(s), ctypes.c_int(N), ctypes.c_int(gap), ptr(X), ptr(Y), ptr(T))
    area = np.abs((P[:, 1, 0] - P[:, 0, 0]) * (P[:, 2, 1] - P[:, 0, 1]) - (P[:, 1, 1] - P[:, 0, 1]) * (P[:, 2, 0] - P[:, 0, 0])).sum() / 2; hi = N / math.sqrt(area); lo = hi * .2; t0 = time.time()
    for _ in range(11):
        m = (lo + hi) / 2
        if go(m): lo = m
        else: hi = m
        if hi / lo < 1.01: break
    if not go(lo): return None
    out = np.zeros_like(P)
    for j, i in enumerate(seq):
        q = P[start[i]:start[i + 1]] * lo
        if T[j]: q = np.stack([q[..., 1], size2[i, 0] * lo - q[..., 0]], -1)
        out[start[i]:start[i + 1]] = q + (X[j], Y[j])
    u = np.empty_like(out); u[order] = (out * cell + 2) / size; say('packed', k, 'islands,', len(F), 'triangles, %.0f%% of the square, %.0f s' % (100 * area * lo * lo / N / N, time.time() - t0)); return u.astype(np.float32)

class Set:
    def __init__(self, name, folder, size=1024):
        self.name, self.folder, self.size, self.pieces = name, folder, size, []; os.makedirs(folder, exist_ok=True)

    def piece(self, name, objects, weight=1., high=None, alone=False, **more):
        """name: LR_Something. objects: one or many mesh objects that become this one mesh.
        weight: texels to the stud against the others (2 = twice as sharp both ways). high: {low object: [high objects]} or one list for all.
        alone: it is moved in the film, so nothing else may throw its soft shadow on it. more: hinge=, axis=, grip=, frame='own', rest=[x, y, z, turn in degrees about Y].
        On an object: o['weight'] more or less than the piece, o['unwrap'] = 'smart' (default) | 'keep' (its own UVs) | 'seams', o['angle'] for smart,
        o['twin'] = name of another object of the piece list with the same faces: shares its place in the picture. A face attribute 'dens' weighs single faces."""
        assert name.startswith('GS_'), name
        self.pieces.append(dict(name=name, objects=list(objects), weight=weight, high=high, alone=alone, more=more))

    # ── unwrap and pack ──
    def _unwrap(self):
        self.parts = []
        for p in self.pieces:
            done = []
            for o in p['objects']:
                nm = o.name; n = _plain(o); high = p['high']
                if isinstance(high, dict): high = high.get(o) or high.get(nm)
                done.append(n); self.parts.append(dict(o=n, name=nm, piece=p, high=high, w=p['weight'] * float(n.get('weight', 1)), twin=n.get('twin'), how=n.get('unwrap', 'smart')))
            p['objects'] = done
        for q in self.parts:
            o = q['o']; me = o.data
            if q['twin']: continue
            keep = q['how'] == 'keep' and me.uv_layers
            if not keep:
                for l in [l.name for l in me.uv_layers if not l.name.startswith('paint')]: me.uv_layers.remove(me.uv_layers[l])
                me.uv_layers.new(name='UV'); me.uv_layers.active = me.uv_layers['UV']
                _alone([o]); bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.reveal(); bpy.ops.mesh.select_all(action='SELECT')
                if q['how'] == 'seams': bpy.ops.uv.unwrap(method='MINIMUM_STRETCH', margin=.001)
                else: bpy.ops.uv.smart_project(angle_limit=math.radians(o.get('angle', 66)), island_margin=.001, area_weight=.2, correct_aspect=False, scale_to_bounds=False)
                bpy.ops.object.mode_set(mode='OBJECT')
            else:
                act = me.uv_layers.get('UV') or me.uv_layers.active or me.uv_layers[0]; act.name = 'UV'; me.uv_layers.active = me.uv_layers['UV']
        mine = [q for q in self.parts if not q['twin']]
        # each island as big as its face in the room, times its weight; then all of them into the square as one mesh
        V, F, U, off = [], [], [], 0
        for q in mine:
            me = q['o'].data; n = len(me.polygons); v = _get(me.vertices, 'co', (-1, 3)) if False else np.empty(len(me.vertices) * 3, np.float32); me.vertices.foreach_get('co', v); v = v.reshape(-1, 3)
            M = np.array(q['o'].matrix_world); v = v @ M[:3, :3].T + M[:3, 3]; f = np.empty(n * 3, np.int32); me.loops.foreach_get('vertex_index', f); f = f.reshape(-1, 3)
            uv = np.empty(n * 6, np.float32); me.uv_layers['UV'].data.foreach_get('uv', uv); uv = uv.reshape(-1, 3, 2).astype(np.float64)
            isl = islands(f, uv); A = np.linalg.norm(np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]]), axis=1) / 2
            e1, e2 = uv[:, 1] - uv[:, 0], uv[:, 2] - uv[:, 0]; B = np.abs(e1[:, 0] * e2[:, 1] - e1[:, 1] * e2[:, 0]) / 2; k = isl.max() + 1
            d = np.ones(n)
            if 'dens' in me.attributes: a = np.empty(n, np.float32); me.attributes['dens'].data.foreach_get('value', a); d = a
            a3, a2 = np.bincount(isl, A, k), np.bincount(isl, B, k); dn = np.bincount(isl, A * d, k) / np.maximum(a3, 1e-12)
            s = np.sqrt(np.maximum(a3, 1e-10) / np.maximum(a2, 1e-14)) * q['w'] * dn; s[a2 < 1e-13] = 1e-3
            c = np.stack([np.bincount(isl, uv[..., i].mean(1), k) / np.maximum(np.bincount(isl, minlength=k), 1) for i in (0, 1)], 1)
            uv = (uv - c[isl][:, None]) * s[isl][:, None, None]; V.append(v); F.append(f + off); U.append(uv); off += len(v)
        V, F, U = np.concatenate(V), np.concatenate(F), np.concatenate(U)
        u = _pack(F, U, self.size)
        if u is None: u = self._pack_slow(V, F, U)
        i = 0; by = {}
        for q in mine:
            n = len(q['o'].data.polygons); q['o'].data.uv_layers['UV'].data.foreach_set('uv', u[i:i + n].ravel()); by[q['name']] = u[i:i + n]; i += n
        for q in self.parts:
            if not q['twin']: continue
            me = q['o'].data; src = by[q['twin']]; assert len(src) == len(me.polygons), q['name'] + ' is no twin of ' + q['twin']
            for l in [l.name for l in me.uv_layers if not l.name.startswith('paint')]: me.uv_layers.remove(me.uv_layers[l])
            me.uv_layers.new(name='UV').data.foreach_set('uv', src.ravel())

    def _pack_slow(self, V, F, U):
        """Blender's own packer, for a machine without a C compiler. Wastes half the square when there are hundreds of islands."""
        # lay the islands beside each other first, so the packer never takes two for one
        isl = islands(F + 0, U); k = isl.max() + 1; lo = np.full((k, 2), 1e9); hi = -lo
        for i in range(3): np.minimum.at(lo, isl, U[:, i]); np.maximum.at(hi, isl, U[:, i])
        wide = hi - lo; order = np.argsort(-wide[:, 1]); row = math.sqrt((wide.prod(1)).sum()) * 1.3 + wide[:, 0].max(); x = y = h = 0.; at = np.zeros((k, 2)); pad = .02 * wide.max()
        for i in order:
            if x + wide[i, 0] > row: x = 0; y += h + pad; h = 0
            at[i] = (x, y); x += wide[i, 0] + pad; h = max(h, wide[i, 1])
        U = U - lo[isl][:, None] + at[isl][:, None]; U /= max(U.max(), 1e-9)
        me = bpy.data.meshes.new('all'); vv = V[F].reshape(-1, 3)               # every triangle by itself would lose the islands: join by corner and uv
        q = np.concatenate([F.reshape(-1, 1), np.round(U.reshape(-1, 2) * 1e7).astype(np.int64)], 1); _, first, inv = np.unique(q, axis=0, return_index=True, return_inverse=True); inv = inv.reshape(-1, 3)
        me.from_pydata(vv[first].tolist(), [], inv.tolist()); me.uv_layers.new(name='UV')
        if len(me.polygons) != len(inv): raise SystemExit('two faces on the same three corners')
        me.uv_layers['UV'].data.foreach_set('uv', U.astype(np.float32).ravel()); o = bpy.data.objects.new('all', me); bpy.context.scene.collection.objects.link(o)
        say('packing', k, 'islands,', len(F), 'triangles'); _alone([o]); bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.context.scene.tool_settings.use_uv_select_sync = True
        bpy.ops.uv.pack_islands(rotate=True, rotate_method='ANY' if k < 400 else 'AXIS_ALIGNED', scale=True, merge_overlap=False, margin_method='FRACTION', margin=(GAP + 1.5) / self.size, shape_method='CONCAVE')
        bpy.ops.object.mode_set(mode='OBJECT'); u = np.empty(len(F) * 6, np.float32); me.uv_layers['UV'].data.foreach_get('uv', u); u = u.reshape(-1, 3, 2); bpy.data.objects.remove(o)
        lo = u.min((0, 1)); span = (u.max((0, 1)) - lo).max(); u = (u - lo) / span * (1 - 6 / self.size) + 3 / self.size
        return u

    # ── the pictures ──
    def _wire(self, mats, what, img):
        """Whatever feeds `what` of the Principled goes out as light for a moment."""
        undo = []
        for m in mats:
            nt = m.node_tree; out = next(n for n in nt.nodes if n.type == 'OUTPUT_MATERIAL' and n.is_active_output); 
            for n in nt.nodes: n.select = False
            t = nt.nodes.new('ShaderNodeTexImage'); t.image = img; t.select = True; nt.nodes.active = t; new = [t]; back = None
            if what in ('NORMAL', 'AO'):            # nothing but the bumps, or nothing at all: many times faster than the whole paint
                l = out.inputs['Surface'].links; b = l[0].from_node if l else None; back = l[0].from_socket if l else None; d = nt.nodes.new('ShaderNodeBsdfDiffuse'); new.append(d)
                if what == 'NORMAL' and b is not None and 'Normal' in b.inputs and b.inputs['Normal'].links: nt.links.new(b.inputs['Normal'].links[0].from_socket, d.inputs['Normal'])
                nt.links.new(d.outputs[0], out.inputs['Surface'])
            elif what:
                l = out.inputs['Surface'].links; b = l[0].from_node if l else None
                if b is None or b.type != 'BSDF_PRINCIPLED': raise SystemExit('material %s: one Principled into the output, please' % m.name)
                back = l[0].from_socket; e = nt.nodes.new('ShaderNodeEmission'); new.append(e)
                def carry(s, to):
                    if s.links: nt.links.new(s.links[0].from_socket, to)
                    else: v = s.default_value; to.default_value = (tuple(v) if hasattr(v, '__len__') else (v, v, v, 1)) if to.type == 'RGBA' else v
                if what == 'Both':              # how much metal in the red, how rough in the green: one go for two pictures
                    c = nt.nodes.new('ShaderNodeCombineColor'); new.append(c); carry(b.inputs['Metallic'], c.inputs[0]); carry(b.inputs['Roughness'], c.inputs[1]); nt.links.new(c.outputs[0], e.inputs['Color'])
                else: carry(b.inputs[what], e.inputs['Color'])
                nt.links.new(e.outputs['Emission'], out.inputs['Surface'])
            undo.append((nt, new, back, out))
        def f():
            for nt, new, back, out in undo:
                for n in new: nt.nodes.remove(n)
                if back: nt.links.new(back, out.inputs['Surface'])
        return f

    def _bake(self, samples, ao_far, floor, cache=None):
        import hashlib
        N = self.size; s = bpy.context.scene; mine = [q for q in self.parts if not q['twin']]; spare = bpy.data.materials.new('spare'); spare.use_nodes = True
        for q in self.parts:
            me = q['o'].data
            if not me.materials: me.materials.append(spare)
            for i, m in enumerate(me.materials):
                if m is None: me.materials[i] = spare
            for h in q['high'] or []:
                if not h.data.materials: h.data.materials.append(spare)
        s.world.light_settings.distance = ao_far; out = {}; everything = [o for o in s.objects]
        ground = None
        if floor:
            me = bpy.data.meshes.new('ground'); me.from_pydata([(-7.2, -2.42, 0), (7.2, -2.42, 0), (7.2, 2.6, 0), (-7.2, 2.6, 0), (-8, 3.4, 0), (8, 3.4, 0), (8, 3.4, 6.5), (-8, 3.4, 6.5), (-7.2, 2.22, .628), (7.2, 2.22, .628), (7.2, 3.25, .628), (-7.2, 3.25, .628)], [], [(0, 1, 2, 3), (4, 5, 6, 7), (8, 9, 10, 11)])      # the bench's top, the board behind, the shelf; me.materials.append(spare); ground = bpy.data.objects.new('ground', me); s.collection.objects.link(ground)
        # what is baked together is one object for it: many small ones cost a second each, in every picture
        groups = [(None, [q for q in mine if not q['piece']['alone']])] + [(p, [q for q in mine if q['piece'] is p]) for p in self.pieces if p['alone']]; one = {}
        def joined(objs):
            c = []
            for o in objs: d = o.copy(); d.data = o.data.copy(); s.collection.objects.link(d); c.append(d)
            _alone(c); 
            if len(c) > 1: bpy.ops.object.join()
            return bpy.context.view_layer.objects.active
        for g, qs in groups:
            low = [q['o'] for q in qs if not q['high']]
            if low: one[id(g)] = (joined(low), set(low))
        for q in mine:
            if q['high']:
                hh = q['high']; bpy.context.view_layer.update(); hh = [_plain(h) for h in hh]; j = joined(hh); [bpy.data.objects.remove(h) for h in hh]; q['high'] = [j]
        everything = [o for o in s.objects if o is not ground]
        sig = hashlib.md5(b''.join(np.round(self._uv(q['o']) * 4096).astype(np.int32).tobytes() for q in mine)).hexdigest()[:12]
        for what in ('Base Color', 'Both', 'NORMAL', 'AO'):
            keep = cache and os.path.join(cache, '%s_%s_%s.npy' % (self.name, what.split()[0], sig))
            if keep and os.path.exists(keep): out[what], have = np.load(keep).astype(np.float32), np.load(keep[:-4] + '.have.npy'); say('kept', what); continue
            img = bpy.data.images.new('bake', N, N, alpha=True, float_buffer=True); img.colorspace_settings.name = 'Non-Color'; a = np.full(N * N * 4, -9., np.float32); img.pixels.foreach_set(a)
            kind = what if what in ('NORMAL', 'AO') else 'EMIT'; s.cycles.samples = samples if kind != 'AO' else max(samples * 3, 16)
            low = {m for q in mine for m in q['o'].data.materials}; high = {m for q in mine for h in q['high'] or [] for m in h.data.materials}
            undo = self._wire(low | high, what, img)
            for p, qs in groups:
                if not qs: continue
                seen = {q['o'] for q in self.parts if (q['piece'] is p if p else not q['piece']['alone'])}; hs = {h for q in self.parts if q['o'] in seen for h in q['high'] or []}
                J, done = one.get(id(p), (None, set())); seen = (seen - done) | ({J} if J else set())
                for o in everything: o.hide_render = not (o in seen or o in hs)
                if ground: ground.hide_render = p is not None
                for h in hs: h.hide_set(False)
                kw = dict(type=kind, margin=0, use_clear=False, uv_layer='UV', target='IMAGE_TEXTURES')
                if kind == 'NORMAL': kw['normal_space'] = 'TANGENT'
                own = [q for q in qs if not q['high']]
                if own:
                    for h in hs: h.hide_render = kind != 'AO'
                    _alone([J]); bpy.ops.object.bake(**kw)
                for q in qs:
                    if not q['high']: continue
                    # the low one must not be in the way of the high one's own shadow
                    for h in hs: h.hide_render = not (h in q['high'] or kind == 'AO')
                    lows = [x['o'] for x in qs if x['high']]
                    for o in lows: o.hide_render = o is not q['o']
                    d = float(q['o'].get('cage', .06)); _alone(list(q['high']) + [q['o']], q['o']); bpy.ops.object.bake(use_selected_to_active=True, cage_extrusion=d, max_ray_distance=d * 2.2, **kw)
                    for o in lows: o.hide_render = False
            undo(); img.pixels.foreach_get(a); a = a.reshape(N, N, 4); out[what] = a[..., :3].copy(); have = a[..., 0] > -8; bpy.data.images.remove(img)
            if keep: os.makedirs(cache, exist_ok=True); np.save(keep[:-4] + '.have.npy', have); np.save(keep + '.tmp.npy', out[what].astype(np.float16)); os.replace(keep + '.tmp.npy', keep)
            say('baked', what, '%.0f%% of the square' % (100 * have.mean()))
        if ground: bpy.data.objects.remove(ground)
        for J, _ in one.values(): bpy.data.objects.remove(J)
        for o in list(s.objects): o.hide_render = False
        return out, have

    def run(self, samples=8, ao=.5, ao_far=1.2, floor=True, touch=None, cache=None):
        """touch(color, normal, metal, rough, where): last word on the pictures, linear arrays from below; where(piece name) -> mask."""
        self._unwrap(); b, have = self._bake(samples, ao_far, floor, cache); N = self.size
        have = have & (b['NORMAL'].sum(-1) > .05)            # where nothing of the fine one was met: from the neighbours, not black
        shade = np.clip(fill(b['AO'], have).mean(-1, keepdims=True), 0, 1)
        for _ in range(1): shade = (shade * 4 + sum(np.roll(shade, d, ax) for ax in (0, 1) for d in (1, -1))) / 8
        col = fill(np.clip(b['Base Color'], 0, 1), have) * (1 - ao + ao * shade); two = fill(b['Both'], have); met, rou = (np.repeat(two[..., i:i + 1], 3, 2) for i in (0, 1)); nor = b['NORMAL'].copy(); nor[~have] = (.5, .5, 1); nor = fill(nor, have)
        if touch: col, nor, met, rou = touch(col, nor, met, rou, self._where)
        f = os.path.join(self.folder, self.name); save(f + '_color.png', _srgb(col), False); save(f + '_normal.png', nor); save(f + '_metalness.png', met); save(f + '_roughness.png', rou)
        self._write(); return check(self.folder, self.name)

    def _uv(self, o): a = np.empty(len(o.data.polygons) * 6, np.float32); o.data.uv_layers['UV'].data.foreach_get('uv', a); return a
    def _where(self, name):
        u = []
        for q in self.parts:
            if q['piece']['name'] == name and not q['twin']: a = np.empty(len(q['o'].data.polygons) * 6, np.float32); q['o'].data.uv_layers['UV'].data.foreach_get('uv', a); u.append(a.reshape(-1, 3, 2))
        u = np.concatenate(u); return _grow(_cover(u, self.size, np.zeros(len(u), int))[0], 3) > 0

    # ── the file ──
    def _write(self):
        mat = material(self.folder, self.name); made = []; table = {}
        for p in self.pieces:
            V, F, U, W, off = [], [], [], [], 0
            for o in p['objects']:
                me = o.data; M = np.array(o.matrix_world); v = np.empty(len(me.vertices) * 3, np.float32); me.vertices.foreach_get('co', v); v = v.reshape(-1, 3) @ M[:3, :3].T + M[:3, 3]
                n = np.empty(len(me.loops) * 3, np.float32); me.corner_normals.foreach_get('vector', n); n = n.reshape(-1, 3) @ np.linalg.inv(M[:3, :3]); f = np.empty(len(me.loops), np.int32); me.loops.foreach_get('vertex_index', f); u = np.empty(len(me.loops) * 2, np.float32); me.uv_layers['UV'].data.foreach_get('uv', u)
                f = f.reshape(-1, 3); u = u.reshape(-1, 3, 2); n = n.reshape(-1, 3, 3)
                if np.linalg.det(M[:3, :3]) < 0: f, u, n = f[:, ::-1], u[:, ::-1], n[:, ::-1]
                V.append(v); F.append(f + off); U.append(u); W.append(n); off += len(v)
            V, F, U, W = map(np.concatenate, (V, F, U, W)); W /= np.maximum(np.linalg.norm(W, axis=-1, keepdims=True), 1e-9)
            me = bpy.data.meshes.new(p['name']); me.from_pydata(V.tolist(), [], F.tolist()); me.uv_layers.new(name='UV').data.foreach_set('uv', U.astype(np.float32).ravel()); me.polygons.foreach_set('use_smooth', np.ones(len(F), bool)); me.normals_split_custom_set(W.reshape(-1, 3).tolist()); me.materials.append(mat)
            for q in p['objects']: q.name = q.name + '.part'
            o = bpy.data.objects.new(p['name'], me); bpy.context.scene.collection.objects.link(o); made.append(o)
            g = V[:, (0, 2, 1)] * (1, 1, -1); lo, hi = g.min(0), g.max(0); r = lambda a: [round(float(x), 4) for x in a]
            table[p['name']] = dict(center=r((lo + hi) / 2), size=r(hi - lo), triangles=len(F), file=self.name, **{k: (list(x) if isinstance(x, (tuple, list)) else x) for k, x in p['more'].items()})
        _alone(made); path = os.path.join(self.folder, self.name + '.glb')
        bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', use_selection=True, export_yup=True, export_normals=True, export_texcoords=True, export_image_format='AUTO', export_animations=False, export_extras=False)
        j = os.path.join(self.folder, 'pieces.json'); old = json.load(open(j)) if os.path.exists(j) else {}; old = {k: x for k, x in old.items() if x.get('file') != self.name}; old.update(table)
        open(j, 'w').write('{\n' + ',\n'.join('  %s: %s' % (json.dumps(k), json.dumps(x)) for k, x in sorted(old.items())) + '\n}\n'); say('wrote', path, os.path.getsize(path) // 1024, 'KB')

def material(folder, name, inside=True):
    """The four pictures as one material, as the game will have it."""
    m = bpy.data.materials.new(name); m.use_nodes = True; nt = m.node_tree; b = next(n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED'); b.inputs['Specular IOR Level'].default_value = .5
    def pic(k, data):
        t = nt.nodes.new('ShaderNodeTexImage'); t.image = bpy.data.images.load(os.path.join(folder, '%s_%s.png' % (name, k)), check_existing=False); t.image.colorspace_settings.name = 'Non-Color' if data else 'sRGB'; return t
    nt.links.new(pic('color', False).outputs['Color'], b.inputs['Base Color']); nt.links.new(pic('metalness', True).outputs['Color'], b.inputs['Metallic']); nt.links.new(pic('roughness', True).outputs['Color'], b.inputs['Roughness'])
    n = nt.nodes.new('ShaderNodeNormalMap'); nt.links.new(pic('normal', True).outputs['Color'], n.inputs['Color']); nt.links.new(n.outputs['Normal'], b.inputs['Normal']); return m

def read(path):
    """The meshes of a .glb as another program finds them."""
    was = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=path); bpy.context.view_layer.update(); return [o for o in bpy.data.objects if o not in was and o.type == 'MESH']

def _arrays(o):
    me = o.data; M = np.array(o.matrix_world); me.calc_loop_triangles(); v = np.empty(len(me.vertices) * 3, np.float32); me.vertices.foreach_get('co', v); v = v.reshape(-1, 3) @ M[:3, :3].T + M[:3, 3]
    f = np.empty(len(me.loop_triangles) * 3, np.int32); me.loop_triangles.foreach_get('vertices', f); l = np.empty_like(f); me.loop_triangles.foreach_get('loops', l); u = np.empty(len(me.loops) * 2, np.float32); me.uv_layers.active.data.foreach_get('uv', u); return v, f.reshape(-1, 3), u.reshape(-1, 2)[l].reshape(-1, 3, 2).astype(np.float64)

def _walled(e, p): return False

def check(folder, name, rays=12000):
    """The finished files, opened again. Prints and gives back the lines; '!' is a fault."""
    lines, bad = [], 0; N = None
    def tell(t, wrong=False):
        nonlocal bad; bad += wrong; t = ('! ' if wrong else '  ') + t; lines.append(t); print(t, flush=True)
    objs = sorted(read(os.path.join(folder, name + '.glb')), key=lambda o: o.name.split('.')[0]); table = json.load(open(os.path.join(folder, 'pieces.json'))); total = 0
    for k in ('color', 'normal', 'metalness', 'roughness'):
        im = bpy.data.images.load(os.path.join(folder, '%s_%s.png' % (name, k)), check_existing=False); N = im.size[0]; tell('%s_%s.png is %d x %d' % (name, k, *im.size), tuple(im.size) != (1024, 1024)); bpy.data.images.remove(im)
    if len({m.name for o in objs for m in o.data.materials}) != 1: tell('more than one material', True)
    rng = np.random.default_rng(3); allU, allI, own, pid, n0, allV, n1, calm = [], [], [], [], 0, [], 0, set()      # calm: a cloth whose upper side and underside share a picture ("both" in pieces.json)
    # the pieces that stand in the room hide each other's open sides, so they are looked at together
    VV, FF, off, base = [], [], 0, {}
    for o in objs:
        nm = o.name.split('.')[0]
        if table.get(nm, {}).get('frame') != 'own': v, f, _ = _arrays(o); base[nm] = sum(map(len, FF)); VV.append(v); FF.append(f + off); off += len(v)
    whole = BVHTree.FromPolygons([Vector(q) for q in np.concatenate(VV)], np.concatenate(FF).tolist(), all_triangles=True) if VV else None
    named = {o.name.split('.')[0]: o for o in objs}
    for o in objs:
        nm = o.name.split('.')[0]; v, f, u = _arrays(o); total += len(f); t = table.get(nm)
        if t is None: tell(nm + ' is not in pieces.json', True); continue
        lo, hi = v.min(0), v.max(0); hi_ = hi; tree = whole if nm in base else BVHTree.FromPolygons(*(lambda w: ([Vector(q) for q in np.concatenate([v] + [x[0] for x in w])], np.concatenate([f] + [x[1] + len(v) for x in w]).tolist()))([_arrays(named[t['on']])] if t.get('on') else []), all_triangles=True); nn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]]); ln = np.linalg.norm(nn, axis=1); inward = {}; hits = 0; c, rad = (lo + hi) / 2, np.linalg.norm(hi - lo) / 2 + .01
        eyes = [o for o in EYES] if t.get('frame') != 'own' else []
        for i in range(rays // max(1, 4)):
            # from where people and cameras are: in the room, and round it, a little from below at the most
            if eyes and i % 2: e = np.array(eyes[i // 2 % len(eyes)], float); d = c + rng.uniform(-1, 1, 3) * (hi - lo) / 2 - e
            else:
                a = rng.uniform(0, 2 * math.pi); z = rng.uniform(-.05, 1) if t.get('frame') != 'own' or t.get('open') == 'below' else rng.uniform(-1, 1); q = math.sqrt(max(0, 1 - z * z)); e = c + rad * 2 * np.array([q * math.cos(a), q * math.sin(a), z]); d = c + rng.uniform(-1, 1, 3) * (hi - lo) / 2 - e
                if t.get('frame') != 'own' and (e[1] > 3.35 or e[2] < min(lo[2] + .03, 4)): continue       # behind the board, under the bench or the shelf
            d = Vector(d).normalized(); p, _, j, _ = tree.ray_cast(Vector(e), d)
            if j is None or (t.get('frame') != 'own' and _walled(e, p)): continue      # a thing's back is not looked at through the wall it hangs on
            j -= base.get(nm, 0)
            if not 0 <= j < len(f): continue
            hits += 1
            if ln[j] > 1e-12 and np.dot(nn[j], d) > .02 * ln[j]: inward.setdefault(j, tuple(round(float(x), 2) for x in (p[0], p[2], -p[1])))
        tell('%-18s %5d triangles, %.2f x %.2f x %.2f studs, middle %s' % (nm, len(f), *t['size'], t['center']), len(f) > MOST_PIECE)
        if len(inward) > max(2, hits * .004): tell('%s: %d faces seen from behind (%.1f%% of what is looked at), e.g. at %s' % (nm, len(inward), 100 * len(inward) / max(hits, 1), list(inward.values())[:3]), len(inward) > hits * .012)
        if (ln < 1e-10).any(): tell('%s: %d faces without a size' % (nm, (ln < 1e-10).sum()))
        A = ln.sum() / 2; e1, e2 = u[:, 1] - u[:, 0], u[:, 2] - u[:, 0]; B = np.abs(e1[:, 0] * e2[:, 1] - e1[:, 1] * e2[:, 0]).sum() / 2; tell('%-18s about %d texels a stud' % ('', math.sqrt(B / A) * N))
        at = np.unique(np.round(v * 4000).astype(np.int64), axis=0, return_inverse=True)[1].reshape(-1); isl = islands(at[f], u); allU.append(u); allV.append(isl + n1); n1 += isl.max() + 1      # corners the file has split are one again: which islands are there twice on purpose
        # corners with one place in the picture belong together: which are too near
        isl = islands(f * 0, u); calm |= set(range(n0, n0 + isl.max() + 1)) if t.get('both') else set(); allI.append(isl + n0); n0 += isl.max() + 1; pid += [nm] * (isl.max() + 1)
    tell('%d triangles in all' % total, total > MOST_SET); U, I, Q = np.concatenate(allU), np.concatenate(allI), np.concatenate(allV)
    if U.min() < 0 or U.max() > 1: tell('pictures reach over the edge (%.3f to %.3f)' % (U.min(), U.max()), True)
    # what has the same place in the picture on purpose counts once: twins, face by face, and two shapes of one thing (the curtain hanging and blown), whose islands have the same corners
    k = Q.max() + 1; lo = np.full((k, 2), 9.); hi = -lo
    for i in range(3): np.minimum.at(lo, Q, U[:, i]); np.maximum.at(hi, Q, U[:, i])
    _, one = np.unique(np.round(np.concatenate([lo, hi], 1) * N * 2).astype(int), axis=0, return_index=True); q = np.isin(Q, one); U, I = U[q], I[q]; k = I.max() + 1
    _, first = np.unique(np.round(U.reshape(len(U), -1) * 262144).astype(np.int64), axis=0, return_index=True); same = np.arange(k); keep = np.zeros(len(U), bool); keep[first] = True; first = np.unique(I[keep]); m, twice = _cover(U[keep], N, I[keep], calm)
    names = {same[i] + 1: pid[i] for i in range(k)}
    if twice.sum() > 30: y, x = np.nonzero(twice); tell('%d texels are used twice, e.g. at %s in %s' % (twice.sum(), (int(x[0]), int(y[0])), names[m[y[0], x[0]]]), twice.sum() > 300)
    g = _grow(m, GAP // 2 - 1); close = 0; who = set()
    for ax in (0, 1):
        r = np.roll(g, 1, ax); e = (g != 0) & (r != 0) & (g != r); close += e.sum()
        for a, b in list(zip(g[e].tolist(), r[e].tolist()))[:200]: who.add((names[a], names[b]))
    if close > 20: tell('%d places where two islands are nearer than %d texels: %s' % (close, GAP - 2, sorted(who)[:4]), close > 400)
    tell('%d islands, %.0f%% of the square in use' % (len(first), 100 * (m > 0).mean())); tell('%s: %s' % (name, 'nothing wrong' if not bad else '%d faults' % bad)); open(os.path.join(folder, name + '_check.txt'), 'w').write('\n'.join(lines) + '\n')
    for o in objs: bpy.data.objects.remove(o)
    return lines

# Where the player's camera hangs (HOME, close, the flat look at the shelf, the board) and where people stand before the bench inside a round, in Blender's axes.
EYES = [(0, -5.2, 8.2), (0, -8, 5), (0, -6, 3.6), (-4, -4, 4.5), (4, -4, 4.5), (-.4, -4.9, 7.6), (-3, -5, 2.2), (3.5, -5, 2.2), (0, -7, 2.0)]
