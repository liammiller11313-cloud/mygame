"""smith.py: from shapes in the kit's words to one file with many pieces: every piece in its own frame, one square of four pictures.
    python build.py                 everything: shape, unwrap, pictures, .glb, pieces.json, check
    python build.py clay A,B        the shapes in plain colours, seconds -> work/clay.png
    python build.py paint           painted again on the same shape
    python build.py check           the finished files, looked at from all sides"""
import sys, os, json, math, time
H = os.path.dirname(os.path.abspath(__file__)); S_ = os.path.abspath(os.path.join(H, '..', '..', '..')); [sys.path.insert(0, p) for p in (os.path.join(S_, 'blender'), os.path.join(S_, 'blender', 'kit'), H) if p not in sys.path]
import numpy as np
APART = 2.6
def spots(names): return {n: np.array([(i % 6) * APART, (i // 6) * APART, 0.]) for i, n in enumerate(names)}
AREA = {}
def less(G, o, first, n, P):
    """The side nobody sees in the drawer and hardly on the gun gets fewer texels: islands that look to the right, down or forward."""
    from shape import triangles
    N = {}
    for f, k in zip(o.f, o.isl):
        for t in triangles(o.v, f): p = [np.array(o.v[i]) for i in t]; q = np.cross(p[1] - p[0], p[2] - p[0]) / 2; a = N.setdefault(k, [np.zeros(3), 0.]); a[0] += q; a[1] += np.linalg.norm(q)
    tot = 0
    for k, (v, a) in N.items():
        d = v / max(a, 1e-12); w = 1.0
        for ax, s, m in P.LESS.get(n, P.LESS['']): w = min(w, 1 - (1 - m) * float(np.clip((d[ax] * s - .30) / .40, 0, 1)))
        G.isl[k] *= w; tot += a * G.isl[k] ** 2
    AREA[n] = tot
def shapes(folder, name, P, only=None):
    """Builds every piece round its own origin and carries it to a place of its own, so that none throws a shadow on another."""
    import shape as sh
    G = sh.begin(folder, name, 'Rifle'); at = spots(list(P.ALL)); said = []
    for n, f in P.ALL.items():
        if only and n not in only: continue
        i = len(G.isl); o = sh.Obj(n); f(o); o.pid = [sh.part(n[3:] + '.' + sh.part_name(q)) for q in o.pid]; G.isl[i:] = [q * P.DENS[n] for q in G.isl[i:]]; less(G, o, i, n, P); o.v = [tuple(np.array(p) + at[n]) for p in o.v]; v = np.array(o.v) - at[n]; lo, hi = v.min(0), v.max(0); s = P.STRETCH.get(n, (1, 1, 1))
        said.append('%-16s %5d triangles   x %.3f..%.3f  y(-z) %.3f..%.3f  z(up) %.3f..%.3f' % (n, sum(len(q) - 2 for q in o.f), *(c for a in zip(lo, hi) for c in a)))
    if hasattr(P, 'after'): P.after(G, at)
    print('\n'.join(q + '   %4.1f%% of the picture' % (100 * AREA['GP_' * 0 + q.split()[0]] / sum(AREA.values())) for q in said), flush=True); return G, at
def lie(objs, at, names, wide=5, gx=1.05, gz=1.0, order=None, scale=None):
    """The pieces side by side as they lie in a drawer: left side up, top away, muzzle to the left. Moves the objects (mesh round its own origin)."""
    from mathutils import Matrix, Vector
    M = Matrix(((0, -1, 0, 0), (0, 0, 1, 0), (-1, 0, 0, 0), (0, 0, 0, 1)))
    out = {}
    x = y = row = 0; rows = []
    for o in objs:
        n = o.name.split('.')[0]; T = Matrix(((1, 0, 0, 0), (0, 0, 1, 0), (0, -1, 0, 0), (0, 0, 0, 1))) if n.startswith('GC_') else M if n not in ('GP_Trigger', 'GP_Spring', 'GP_Bolt') else Matrix(((0, -1, 0, 0), (1, 0, 0, 0), (0, 0, 1, 0), (0, 0, 0, 1))); k = scale.get(n, (1, 1, 1)) if scale else (1, 1, 1); o.matrix_world = T @ Matrix.Diagonal((*k, 1)) @ Matrix.Translation(-Vector(at[n]) if at else (0, 0, 0)); rows.append(o)
    import bpy; bpy.context.view_layer.update(); W = 0; i = 0; yy = 0
    box = {o: (np.array([o.matrix_world @ v.co for v in o.data.vertices]).min(0), np.array([o.matrix_world @ v.co for v in o.data.vertices]).max(0)) for o in rows}
    lines = []; cur = []; w = 0
    for o in rows:
        d = box[o][1] - box[o][0]
        if w + d[0] > wide and cur: lines.append(cur); cur = []; w = 0
        cur.append(o); w += d[0] + .16
    lines.append(cur); y = 0
    for ln in lines:
        h = max((box[o][1] - box[o][0])[1] for o in ln); tot = sum((box[o][1] - box[o][0])[0] for o in ln); gap = (wide - tot) / (len(ln) + 1); x = gap
        for o in ln: lo, hi = box[o]; c = (lo + hi) / 2; o.matrix_world = Matrix.Translation((x + (hi[0] - lo[0]) / 2 - c[0], y - h / 2 - c[1], -lo[2])) @ o.matrix_world; x += hi[0] - lo[0] + gap
        y -= h + .22
    bpy.context.view_layer.update(); return wide, -y
def pack(size=1024, gap=6, cell=2):
    """All islands into the square by their outline (pack.c). Islands with one key (twins) are laid once."""
    import ctypes, subprocess, shape as sh
    so, c = os.path.join(H, 'pack.lib'), os.path.join(H, 'pack.c')
    if not os.path.exists(so) or os.path.getmtime(so) < os.path.getmtime(c): subprocess.check_call(['gcc', '-O3', '-shared', '-fPIC', c, '-o', so + '.new', '-lm']); os.replace(so + '.new', so)
    lib = ctypes.CDLL(so); G = sh.NOW; T = {}
    for o in G.objs.values():
        o.met = [list(q) for q in o.uv]
        for f, uv, k in zip(o.f, o.uv, o.isl):
            u = np.array(uv, float) * G.isl[k]; idx = {j: i for i, j in enumerate(f)}
            for t in sh.triangles(o.v, f): T.setdefault(k, {}).setdefault(tuple(np.round(u[[idx[j] for j in t]].ravel(), 5)), u[[idx[j] for j in t]])
    keys = list(T); k = len(keys); P0 = [np.array(list(T[q].values())) for q in keys]; P1, size2, turn = [], np.zeros((k, 2)), []
    for i, P in enumerate(P0):
        q = P.reshape(-1, 2); best = None
        for a in range(0, 90, 3):
            r = math.radians(a); m = np.array([[math.cos(r), -math.sin(r)], [math.sin(r), math.cos(r)]]); w = q @ m.T; e = np.ptp(w, 0); v = e[0] * e[1] + 1e-3 * e.sum() * e.max()
            if best is None or v < best[0] * .995: best = (v, w - w.min(0), e, m, w.min(0))
        P1.append(best[1].reshape(-1, 6)); size2[i] = best[2]; turn.append(best[3:])
    seq = np.argsort(-(size2.max(1) + .5 * size2.min(1))); tri = np.ascontiguousarray(np.concatenate([P1[i] for i in seq])); fr = np.concatenate([[0], np.cumsum([len(P1[i]) for i in seq])]).astype(np.int32); sz = np.ascontiguousarray(size2[seq]); N = (size - 4) // cell; g = int(math.ceil(gap / cell)); X, Y, R = (np.zeros(k, np.int32) for _ in range(3)); ptr = lambda a: a.ctypes.data_as(ctypes.c_void_p)
    go = lambda s: lib.pack(ctypes.c_int(k), ptr(fr), ptr(tri), ptr(sz), ctypes.c_double(s), ctypes.c_int(N), ctypes.c_int(g), ptr(X), ptr(Y), ptr(R)); q = tri.reshape(-1, 3, 2); area = np.abs((q[:, 1, 0] - q[:, 0, 0]) * (q[:, 2, 1] - q[:, 0, 1]) - (q[:, 1, 1] - q[:, 0, 1]) * (q[:, 2, 0] - q[:, 0, 0])).sum() / 2; hi = N / math.sqrt(area); lo = hi * .2; t0 = time.time()
    for _ in range(12):
        m = (lo + hi) / 2
        if go(m): lo = m
        else: hi = m
        if hi / lo < 1.006: break
    assert go(lo); at = {}
    for j, i in enumerate(seq): at[keys[i]] = (*turn[i], size2[i], X[j], Y[j], R[j])
    for o in G.objs.values():
        for i, (uv, q) in enumerate(zip(o.uv, o.isl)):
            m, low, e, x, y, r = at[q]; u = ((np.array(uv, float) * G.isl[q]) @ m.T - low) * lo; u = np.stack([u[:, 1], e[0] * lo - u[:, 0]], 1) if r else u; o.uv[i] = [tuple(p) for p in ((u + (x, y)) * cell + 2) / size]
    G.density = lo * cell; print(f'unwrap: {k} islands, {G.density:.0f} texels a stud, {area * lo * lo / N / N:.0%} of the square, {time.time() - t0:.0f} s, the longest {size2.max():.2f}', flush=True)
def every(looks):
    """One look for each part there is: its own, or the one all pieces share."""
    import shape as sh, surface as su
    out = {}
    for n in list(sh.NOW.parts):
        b = n.partition('.')[2] or n; q = looks.get(n) or looks.get(b) or su.ALWAYS.get(b)
        if q is None and '.' in n: raise SystemExit('no look for ' + n)
        if q is not None: out[n] = q
    return out
def smooth_parts(P):
    """What is round and has few faces keeps the shading of its shape: no flats baked into its normal picture, no rubbed line where two faces meet."""
    import shape as sh, surface as su
    names = getattr(P, 'SMOOTH', ()); keep, paint = su.normals, su.paint_all; on = lambda g: np.isin(g.pid, [v for k, v in sh.NOW.parts.items() if k in names or k.partition('.')[2] in names])
    if not names: return
    def normals(g, H_, base, strength=1.0): b = base.reshape(-1, 3).copy(); b[g.at[on(g)]] = (.5, .5, 1); return keep(g, H_, b.reshape(base.shape), strength)
    def paint_all(g, looks): w = on(g); g.edge = np.where(w, g.edge * .12, g.edge); g.halo = np.where(w, g.halo * .12, g.halo); return paint(g, looks)
    su.normals, su.paint_all = normals, paint_all
def make(folder, name, P, looks, hands, most=28000, paint=False):
    import bpy, studio_bl as st, shape as sh, surface as su
    t = time.time(); st.reset(2); G, at = shapes(folder, name, P); sh.cull(); n = sh.count(); pack(1024); objs = sh.to_blender(getattr(P, 'ANGLE', 50)); print('shape and unwrap %.0f s' % (time.time() - t), flush=True)
    smooth_parts(P); su.run(objs, every(looks), hands, 1024, 2); su.material(objs); T = {}; per = {o: sum(len(f) - 2 for f in q.f) for o, q in G.objs.items()}
    from mathutils import Matrix, Vector
    for o in objs:
        k = P.STRETCH.get(o.name, (1, 1, 1)); me = o.data; N = np.empty(len(me.loops) * 3, np.float32); me.corner_normals.foreach_get('vector', N); N = N.reshape(-1, 3) / np.asarray(k, np.float32); N /= np.linalg.norm(N, axis=1)[:, None]; v = np.empty(len(me.vertices) * 3, np.float32); me.vertices.foreach_get('co', v); v = (v.reshape(-1, 3) - at[o.name]) * k; me.vertices.foreach_set('co', v.astype(np.float32).ravel()); me.update(); me.normals_split_custom_set(N.tolist()); me.name = o.name
        [me.attributes.remove(me.attributes[a]) for a in ('met', 'pid')]; g = v[:, (0, 2, 1)] * (1, 1, -1); lo, hi = g.min(0), g.max(0); r = lambda a: [round(float(c), 4) for c in a]; T[o.name] = dict(center=r((lo + hi) / 2), size=r(hi - lo), triangles=len(me.polygons), file=name, frame='own', **P.MORE.get(o.name, {}))
    total = sum(q['triangles'] for q in T.values()); print(total, 'triangles'); print('! too many') if total > most else None
    os.makedirs(os.path.join(folder, 'final'), exist_ok=True); [q.select_set(q in objs) for q in bpy.context.scene.objects]
    bpy.ops.export_scene.gltf(filepath=os.path.join(folder, 'final', name + '.glb'), export_format='GLB', use_selection=True, export_yup=True, export_normals=True, export_texcoords=True, export_image_format='AUTO', export_animations=False, export_extras=False)
    for m in su.MAPS: os.replace(os.path.join(folder, '%s_%s.png' % (name, m)), os.path.join(folder, 'final', '%s_%s.png' % (name, m)))
    open(os.path.join(folder, 'final', 'pieces.json'), 'w').write('{\n' + ',\n'.join('  %s: %s' % (json.dumps(k), json.dumps(x)) for k, x in sorted(T.items())) + '\n}\n'); print('made in %.0f s' % (time.time() - t), flush=True)
def table(size, tone=(.055, .035, .024)):
    import bpy
    bpy.ops.mesh.primitive_plane_add(size=1, location=(size[0] / 2, -size[1] / 2, 0)); t = bpy.context.object; t.scale = (size[0] * 6, size[1] * 6, 1); m = bpy.data.materials.new('felt'); m.use_nodes = True; b = m.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value = (*tone, 1); b.inputs['Roughness'].default_value = .95; t.data.materials.append(m); return t
def light(c, r, warm=True, k=1.0):
    """The bench's lamp: one warm light from above, a weak cold one from the right, a weak fill, and something for metal to mirror."""
    import bpy
    from mathutils import Vector
    def area(at, to, s, e, col): l = bpy.data.lights.new('l', 'AREA'); l.shape = 'RECTANGLE'; l.size, l.size_y = s; l.energy = e * k; l.color = col; o = bpy.data.objects.new('l', l); o.location = at; o.rotation_euler = (Vector(to) - Vector(at)).to_track_quat('-Z', 'Y').to_euler(); bpy.context.scene.collection.objects.link(o)
    c = np.asarray(c, float); area(c + (-.5 * r, .6 * r, 2.2 * r), c, (r * .7, r * .7), 60 * r * r, (1, .86, .68) if warm else (1, .95, .88)); area(c + (2.2 * r, .5 * r, 1.0 * r), c, (r * .8, r * 1.4), 13 * r * r, (.72, .84, 1)); area(c + (-1.8 * r, -1.2 * r, .9 * r), c, (r * 1.2, r * .5), 9 * r * r, (1, .93, .85))
    w = bpy.data.worlds.new('w'); bpy.context.scene.world = w; w.use_nodes = True; w.node_tree.nodes['Background'].inputs[0].default_value = (.35, .33, .32, 1); w.node_tree.nodes['Background'].inputs[1].default_value = .35
def shoot(out, eye, look, fov, size=(1280, 720), samples=24, ortho=None, clip=.01):
    import bpy
    from mathutils import Vector
    s = bpy.context.scene; c = bpy.data.cameras.new('c'); c.sensor_fit = 'VERTICAL'; c.angle = math.radians(fov); c.clip_start = clip; o = bpy.data.objects.new('c', c); s.collection.objects.link(o); o.location = eye; o.rotation_euler = (Vector(look) - Vector(eye)).to_track_quat('-Z', 'Y').to_euler(); s.camera = o
    if ortho: c.type = 'ORTHO'; c.ortho_scale = ortho
    s.render.resolution_x, s.render.resolution_y = size; s.render.resolution_percentage = 100; s.cycles.samples = samples; s.cycles.use_denoising = True; s.view_settings.view_transform = 'Khronos PBR Neutral'; s.view_settings.look = 'None'; s.render.image_settings.file_format = 'PNG'; s.render.filepath = os.path.abspath(out); t = time.time(); bpy.ops.render.render(write_still=True); print(out, '%.0f s' % (time.time() - t), flush=True)
def clay(folder, name, P, looks, only=None, out=None, wide=5, size=(1600, 1000), samples=16, eye_up=60, high=None):
    import bpy, studio_bl as st, shape as sh, surface as su
    st.reset(2); G, at = shapes(folder, name, P, only)
    for o in G.objs.values(): o.met = o.uv
    objs = sh.to_blender(); sh.clay(objs, su.flat_colours(every(looks)) if looks else None); w, d = lie(objs, at, None, wide); table((w, d)); c = np.array([w / 2, -d / 2, 0]); r = max(w, d * size[0] / size[1]) / 2; light(c, r); a = math.radians(eye_up); fov = 24; asp = size[0] / size[1]; dist = max(w / 2 / asp, d / 2 * math.sin(a)) / math.tan(math.radians(fov / 2)) * 1.12
    shoot(out or os.path.join(folder, 'work', 'clay.png'), c + dist * np.array([0, -math.cos(a), math.sin(a)]), c, fov, size, samples)
def main(folder, name, P, looks):
    a = [q for q in sys.argv[1:] if '=' not in q]; o = dict(q.split('=', 1) for q in sys.argv[1:] if '=' in q); what = a[0] if a else 'all'; only = {('' if n.startswith(P.PRE) else P.PRE) + n for n in a[1].split(',')} if len(a) > 1 else None; wh = lambda s: tuple(int(x) for x in s.split('x'))
    if what == 'clay': clay(folder, name, P, looks, only, o.get('out'), float(o.get('wide', 5)), wh(o.get('size', '1600x1000')), int(o.get('samples', 16)), float(o.get('up', 60)))
    elif what in ('all', 'paint'): make(folder, name, P, looks, P.HANDS() if hasattr(P, 'HANDS') else ()); check(folder, name)
    elif what == 'check': check(folder, name)
def check(folder, name):
    """The shared check of the living room's sets, on the finished files."""
    sys.path.insert(0, os.path.join(S_, 'film71', 'blend', 'tool')); import bake; bake.begin(); return bake.check(os.path.join(folder, 'final'), name)
