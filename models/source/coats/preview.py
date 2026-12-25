"""preview.py: a painted gun, drawn as Roblox would mix it.

    python3 preview.py jobs.json          [{"gun": "M4A1", "paint": "Tiger", "view": "bench", "out": "x.png", "size": [960, 540], "samples": 24, "coats": "<folder>"}, ...]
    python3 preview.py M4A1 Tiger bench x.png [960 540 24]

view: side (standing, from the left), right, bench (lying on the mat, camera 9 studs off, 34 degrees), close (the bench, 3.6 studs from the receiver), hip, aim (first person; frames of the game's own code in fp_frames.txt)
paint: a name out of paints.PAINTS, "-" for the gun as it is, or "Blotch:104,112,70:52,40,30"

For others (sys.path.insert(0, <this folder>); import preview):
    objs = preview.gun('M4A1')                              -> {piece name: Blender object}, x = X, y = -Z, z = Y of the game, studs
    preview.paint(objs, 'M4A1', 'Tiger')                    dresses the pieces that are painted, the rest keeps the gun's own pictures
    preview.painted('M4A1', 'Tiger') -> material;  preview.plain('M4A1') -> material"""
import sys, os, math, json, tempfile
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import numpy as np, bpy
from mathutils import Matrix, Vector
import guns, paints
COATS = os.path.join(HERE, 'out'); C = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))
lin = lambda c: tuple(((q / 255 + .055) / 1.055) ** 2.4 if q > 10 else q / 255 / 12.92 for q in c)
_mats, _img = {}, {}
def image(path, data=None, color=False):
    if path not in _img:
        if data: f = os.path.join(tempfile.gettempdir(), f'coat_{os.getpid()}.png'); open(f, 'wb').write(data); i = bpy.data.images.load(f, check_existing=False); i.pack(); os.remove(f)
        else: i = bpy.data.images.load(path, check_existing=False)
        i.colorspace_settings.name = 'sRGB' if color else 'Non-Color'; i.alpha_mode = 'CHANNEL_PACKED'; _img[path] = i
    return _img[path]
def _material(name, color, normal, rough, first=None, second=None, fixed=None):
    m = bpy.data.materials.new(name); m.use_nodes = True; T = m.node_tree; N, L = T.nodes, T.links; b = N['Principled BSDF']; t = lambda i: (lambda n: (setattr(n, 'image', i), n)[1])(N.new('ShaderNodeTexImage')); c = t(color)
    if first:
        mul = N.new('ShaderNodeVectorMath'); mul.operation = 'MULTIPLY'; mul.inputs[1].default_value = lin(first); L.new(c.outputs['Color'], mul.inputs[0]); mix = N.new('ShaderNodeMix'); mix.data_type = 'RGBA'; mix.inputs[6].default_value = (*lin(second), 1)
        L.new(c.outputs['Alpha'], mix.inputs[0]); L.new(mul.outputs[0], mix.inputs[7]); L.new(mix.outputs[2], b.inputs['Base Color'])
    else: L.new(c.outputs['Color'], b.inputs['Base Color'])
    n = t(normal); k = N.new('ShaderNodeNormalMap'); L.new(n.outputs['Color'], k.inputs['Color']); L.new(k.outputs['Normal'], b.inputs['Normal'])
    if fixed: b.inputs['Roughness'].default_value, b.inputs['Metallic'].default_value = fixed
    else: r = t(rough); s = N.new('ShaderNodeSeparateColor'); L.new(r.outputs['Color'], s.inputs[0]); L.new(s.outputs[1], b.inputs['Roughness']); L.new(s.outputs[2], b.inputs['Metallic'])
    m.use_backface_culling = True; return m
def plain(gun):
    if gun not in _mats: p = guns.pictures(gun); _mats[gun] = _material(gun, image(gun + 'c', p['color'], True), image(gun + 'n', p['normal']), image(gun + 'r', p['rough']))
    return _mats[gun]
def look(paint):
    paint = paint.lstrip('~')
    if ':' not in paint: return paints.PAINTS[paint]
    a, b, *c = paint.split(':'); return {'pattern': a, 'first': tuple(map(int, b.split(','))), 'second': tuple(map(int, c[0].split(','))) if c else (0, 0, 0)}
def painted(gun, paint, coats=None):
    k = (gun, paint, coats)
    if k not in _mats:
        if paint[0] == '~':                                                                     # ~Brick: as it looks without the file, the gun's own pictures tinted
            p = guns.pictures(gun); c = tuple(q * .7 + 255 * .3 for q in look(paint)['first']); _mats[k] = _material(f'{gun} {paint}', image(gun + 'c', p['color'], True), image(gun + 'n', p['normal']), image(gun + 'r', p['rough']), c, c); return _mats[k]
        d = os.path.join(coats or (COATS if os.path.isdir(os.path.join(COATS, gun)) else COATS + '_more'), gun); q = look(paint); _mats[k] = _material(f'{gun} {paint}', image(f'{d}/{q["pattern"]}.png', color=True), image(d + '/normal.png'), image(d + '/rough.png') if q['pattern'] != 'Gold' else None, q['first'], q['second'], (.22, 1) if q['pattern'] == 'Gold' else None)
    return _mats[k]
def gun(name):
    names, P, N, U, I = guns.load(name); out = {}
    for k, n in enumerate(names):
        w = I == k; p, nn, u = P[w].reshape(-1, 3), N[w].reshape(-1, 3), U[w].reshape(-1, 2); q = np.stack([p[:, 0], -p[:, 2], p[:, 1]], 1); m = bpy.data.meshes.new(name + '_' + n); m.from_pydata(q.tolist(), [], np.arange(len(q)).reshape(-1, 3).tolist())
        l = m.uv_layers.new(name='UVMap'); l.data.foreach_set('uv', np.stack([u[:, 0], 1 - u[:, 1]], 1).ravel().astype('f4')); m.polygons.foreach_set('use_smooth', [True] * len(m.polygons)); m.normals_split_custom_set(np.stack([nn[:, 0], -nn[:, 2], nn[:, 1]], 1).tolist()); m.materials.append(plain(name)); o = bpy.data.objects.new(name + '_' + n, m); bpy.context.scene.collection.objects.link(o); out[n] = o
    return out
def paint(objs, name, paint, coats=None):
    for n, o in objs.items(): o.data.materials[0] = painted(name, paint, coats) if paint != '-' and paints.painted(name, n, look(paint)['pattern']) else plain(name)
def pieces(name): return ['DualBerettasL', 'DualBerettasR'] if name == 'DualBerettas' else [name]

def fresh(w, h, samples):
    bpy.ops.wm.read_factory_settings(use_empty=True); _mats.clear(); _img.clear(); sc = bpy.context.scene; sc.render.engine = 'CYCLES'; sc.cycles.device = 'CPU'; sc.cycles.samples = samples; sc.cycles.use_denoising = True; sc.render.threads_mode = 'FIXED'; sc.render.threads = 2; sc.render.resolution_x, sc.render.resolution_y = w, h; sc.view_settings.view_transform = 'AgX'; sc.view_settings.look = 'AgX - Medium High Contrast' if False else 'None'; return sc
def _lamp(sc, at, to, e, size, col, kind='AREA'):
    l = bpy.data.lights.new('L', kind); l.energy = e; l.color = col
    if kind == 'AREA': l.size = size
    else: l.shadow_soft_size = size
    o = bpy.data.objects.new('L', l); o.location = at; o.rotation_euler = (Vector(to) - Vector(at)).to_track_quat('-Z', 'Y').to_euler(); sc.collection.objects.link(o)
def _camera(sc, at, to, fov, up='Y'):
    c = bpy.data.cameras.new('C'); c.sensor_fit = 'VERTICAL'; c.angle_y = math.radians(fov); c.clip_start = .01; o = bpy.data.objects.new('C', c); o.location = at; o.rotation_euler = (Vector(to) - Vector(at)).to_track_quat('-Z', up).to_euler(); sc.collection.objects.link(o); sc.camera = o
def _world(sc, c, s): w = bpy.data.worlds.new('W'); sc.world = w; w.use_nodes = True; b = w.node_tree.nodes['Background']; b.inputs[0].default_value = (*c, 1); b.inputs[1].default_value = s
def _flat(sc, pts, c, r=.9):
    m = bpy.data.meshes.new('F'); m.from_pydata([Vector(p) for p in pts], [], [(0, 1, 2, 3)]); o = bpy.data.objects.new('F', m); q = bpy.data.materials.new('F'); q.use_nodes = True; b = q.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value = (*c, 1); b.inputs['Roughness'].default_value = r; m.materials.append(q); sc.collection.objects.link(o)
def bounds(objs): v = [o.matrix_world @ Vector(c) for o in objs for c in o.bound_box]; return Vector([min(p[i] for p in v) for i in range(3)]), Vector([max(p[i] for p in v) for i in range(3)])

def draw(j):
    w, h = j.get('size', (960, 540)); sc = fresh(w, h, j.get('samples', 24)); view, name = j['view'], j['gun']; all_ = {}
    for n in pieces(name): o = gun(n); paint(o, n, j['paint'], j.get('coats')); all_[n] = o
    objs = [o for g in all_.values() for o in g.values() if o.name.split('_')[1] not in ('Shell', 'Rounds', 'Loader', 'Flare') or view in ('hip', 'aim')]
    for g in all_.values():
        for n, o in g.items():
            if o not in objs: o.hide_render = True
    if view in ('hip', 'aim'): return first_person(sc, j, all_)
    if len(all_) == 2:                                                                       # a pair: one behind the other
        for o in all_['DualBerettasR'].values(): o.location = (0, -1.36, 0)
    bpy.context.view_layer.update(); lo, hi = bounds(objs)
    if view in ('side', 'right'):
        s = -1 if view == 'side' else 1; mid = (lo + hi) / 2; long, tall = hi[1] - lo[1], hi[2] - lo[2]; f = 20; d = max(long * h / w, tall) / 2 * 1.12 / math.tan(math.radians(f / 2)); _camera(sc, mid + Vector((s * d, 0, d * .10)), mid, f, 'Y'); k = long / 5
        _world(sc, (.30, .33, .38), .55); _lamp(sc, mid + Vector((s * 5, -2.5, 6)) * k, mid, 420 * k * k, 3 * k, (1, .95, .88)); _lamp(sc, mid + Vector((s * 4, 6, 0)) * k, mid, 160 * k * k, 3 * k, (.8, .88, 1)); _lamp(sc, mid + Vector((-s * 4, -2, 5)) * k, mid, 200 * k * k, 2 * k, (1, .9, .8)); _flat(sc, [mid + Vector((-s * 3 * k, y, z)) for y, z in ((-40, -40), (40, -40), (40, 40), (-40, 40))], (.055, .058, .065))
    else:
        long = hi[1] - lo[1]; k = min(max(3.35 + .57 * (long - 1.2), 3.3), 7) / long * (.8 if len(all_) == 2 else 1); L = Matrix(((0, -1, 0, 0), (0, 0, 1, 0), (-1, 0, 0, 0), (0, 0, 0, 1)))      # muzzle left, top away, its left side up
        L = Matrix.Scale(k, 4) @ L
        for o in [o for g in all_.values() for o in g.values()]: o.matrix_world = L @ o.matrix_world
        bpy.context.view_layer.update(); lo, hi = bounds(objs); mv = Matrix.Translation(Vector((-(lo[0] + hi[0]) / 2 - (0 if view == 'bench' else 0), -(lo[1] + hi[1]) / 2, -lo[2] + .05)))
        for o in [o for g in all_.values() for o in g.values()]: o.matrix_world = mv @ o.matrix_world
        a = math.radians(59); d = 9 if view == 'bench' else 3.8; to = Vector((0, -.1, .1)) if view == 'bench' else Vector((j.get('x', .3), 0, .15)); _camera(sc, to + Vector((0, -math.cos(a), math.sin(a))) * d, to, 34)
        _flat(sc, ((-9, -4, 0), (9, -4, 0), (9, 5, 0), (-9, 5, 0)), (.16, .075, .035), .6); _flat(sc, ((-4.05, -1.38, .05), (3.35, -1.38, .05), (3.35, 1.38, .05), (-4.05, 1.38, .05)), (.030, .042, .032), .8)
        _world(sc, (.05, .055, .07), .9); _lamp(sc, (-.4, -.3, 5.4), (-.3, 0, 0), 420, .7, (1, .82, .60)); _lamp(sc, (7, 1, 4), (0, 0, 0), 90, 1.2, (.6, .75, 1)); _lamp(sc, (-5, -6, 5), (0, 0, 0), 130, 3, (1, .85, .7))
    sc.render.filepath = j['out']; bpy.ops.render.render(write_still=True)

def _cf(v): x, y, z, *r = v; return Matrix(((r[0], r[1], r[2], x), (r[3], r[4], r[5], y), (r[6], r[7], r[8], z), (0, 0, 0, 1)))
def first_person(sc, j, all_):
    want = f'{j["gun"]} {j["view"]}'; row = next((l for l in open(j.get('frames', os.path.join(HERE, 'fp_frames.txt'))) if l.split('\t')[1] == want), None); assert row, want + ' is not in the frames'; have = {o.name: o for g in all_.values() for o in g.values()}; box = {}
    for n, o in have.items(): c = [C.inverted() @ Vector(p) for p in o.bound_box]; lo, hi = [min(p[i] for p in c) for i in range(3)], [max(p[i] for p in c) for i in range(3)]; box[n] = Vector([(a + b) / 2 for a, b in zip(lo, hi)]), [b - a for a, b in zip(lo, hi)]; o.hide_render = True
    _world(sc, (.085, .10, .13), .9); P = lambda *v: C @ Vector(v); to = P(.6, -.6, -1.8)
    for at, e, s, c in (((-2.5, 2.6, .8), 130, 1.6, (1, .95, .88)), ((3, 1.5, -4), 90, 2, (.75, .85, 1)), ((0, 2.5, -5), 60, 2, (1, .8, .6))): _lamp(sc, P(*at), to, e, s, c)
    _camera(sc, (0, 0, 0), P(0, 0, -1), 70); sc.camera.matrix_world = Matrix.Rotation(math.pi / 2, 4, 'X')
    for pts, c in ((((-40, -4, 5), (40, -4, 5), (40, -4, -60), (-40, -4, -60)), (.055, .058, .055)), (((-14, -4, -24), (14, -4, -24), (14, 9, -24), (-14, 9, -24)), (.15, .13, .11)), (((-14, -4, 6), (-14, -4, -24), (-14, 9, -24), (-14, 9, 6)), (.1, .1, .11)), (((14, -4, 6), (14, -4, -24), (14, 9, -24), (14, 9, 6)), (.1, .1, .11))): _flat(sc, [P(*p) for p in pts], c)
    _lamp(sc, P(-5, 6, -19), to, 1500, .5, (1, .72, .42), 'POINT'); _lamp(sc, P(7, 6, -10), to, 700, .5, (.55, .70, 1), 'POINT')
    for r in row.rstrip('\n').split('\t')[2:]:
        n, c, s, tr, col, kind, side = r.split('|'); F = _cf([float(q) for q in c.split(',')]); size = [float(q) for q in s.split(',')]
        if n == 'FL_MuzzleFlash' or float(tr) > .95: continue
        if n in have: mid, full = box[n]; i = max(range(3), key=lambda q: full[q]); have[n].matrix_world = C @ F @ Matrix.Scale(size[i] / full[i], 4) @ Matrix.Translation(-mid) @ C.inverted(); have[n].hide_render = False; continue
        if kind == 'round': bpy.ops.mesh.primitive_cylinder_add(vertices=32, radius=.5, depth=1); o = bpy.context.object; o.data.transform(Matrix.Rotation(math.pi / 2, 4, 'Y')); o.data.transform(C @ Matrix.Diagonal((*size, 1)))
        else: bpy.ops.mesh.primitive_cube_add(size=1); o = bpy.context.object; o.data.transform(C @ Matrix.Diagonal((*size, 1)) @ C.inverted())
        o.matrix_world = C @ F @ C.inverted(); q = bpy.data.materials.new('b'); q.use_nodes = True; b = q.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value = (*(float(v) ** 2.2 for v in col.split(',')), 1); b.inputs['Roughness'].default_value = .65
        if kind == 'neon': b.inputs['Emission Color'].default_value = b.inputs['Base Color'].default_value; b.inputs['Emission Strength'].default_value = 4
        o.data.materials.append(q)
    sc.render.filepath = j['out']; bpy.ops.render.render(write_still=True)

if __name__ == '__main__':
    a = sys.argv[1:]
    jobs = json.load(open(a[0])) if a[0].endswith('.json') else [{'gun': a[0], 'paint': a[1], 'view': a[2], 'out': os.path.abspath(a[3]), **({'size': [int(a[4]), int(a[5])], 'samples': int(a[6])} if len(a) > 6 else {})}]
    for j in jobs:
        if os.path.exists(j['out']) and j.get('keep'): continue
        os.makedirs(os.path.dirname(j['out']), exist_ok=True); draw(j); print('done', j['out'], flush=True)
