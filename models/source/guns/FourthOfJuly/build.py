"""build.py: makes the FourthOfJuly from nothing: shape (gun.py), surface (paint.py), the four pictures, the GLB, gun.json into final/; then looks for faults.

    python build.py                               all of it, then the check
    python build.py clay hero,right,hip,aim       the shape in plain colors into work/ (moves=Mag:.5, size=, samples=, crop=x0:y0:x1:y1, tag=, without=Mag)
    python build.py paint | check                 the surface alone | what is wrong with the files
    python build.py see hero,hip,aim@phone        the finished file from any camera into work/ (the same options)
    python build.py icon                          the finished gun as the icon of its pass sees it, and both side by side
    python build.py air                           the rocket alone in the night sky, as a player sees it fly
    python build.py beside Shotgun                this gun and finished ones at one scale (models=<folder with Guns-*.glb>)
    python build.py pics [names]                  the pictures that are handed over"""
import sys, os, json, glob, math
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE); OUT = HERE if os.path.basename(HERE) == 'final' else os.path.join(HERE, 'final'); TOP = os.path.dirname(OUT)
import gun, numpy as np, shape as sh, surface as su, files as fi, firstperson as fp, paint
WORK, FAR = os.path.join(TOP, 'work'), os.path.join(TOP, '..', '..', '..', '..', 'pics', gun.NAME); PICS = os.path.abspath(FAR) if os.path.isdir(FAR) else os.path.join(TOP, 'pics'); [os.makedirs(q, exist_ok=True) for q in (OUT, WORK, PICS)]
fi.NAMES = tuple(fi.NAMES) + ('Crackers', 'Spare1', 'Spare2', 'Spare3')
shape = lambda: gun.shape(OUT); MOST = 10000; ICON = os.path.join(TOP, '..', '..', '..', '..', 'look', 'july_pass_icon_big.png')
OPEN = dict(Mag=.55, Crackers=1, Trigger=1); SPARES = ('Spare1', 'Spare2', 'Spare3')
#            the eye             looks at          focal length, in the gun's own studs
CAMS = {'hero': ((4.9, 7.2, 2.7), (0, 1.52, .52), 62), 'right': ((13, 1.50, .8), (0, 1.50, .42), 92), 'left': ((-13, 1.50, .8), (0, 1.50, .42), 92), 'back34': ((-3.3, -4.4, 2.5), (0, 1.05, .50), 50), 'top': ((-.8, 1.5, 12), (0, 1.5, .6), 92), 'under': ((4.2, 3.6, -4.4), (0, 1.4, .4), 62),
        'nose': ((1.7, 5.9, 1.45), (0, 2.75, .68), 74), 'mouth': ((1.1, 4.6, 1.5), (0, 2.6, .66), 78), 'front': ((0, 9, 1.0), (0, 1, .5), 92), 'tail': ((-1.5, -2.5, 1.35), (.03, .10, .58), 66), 'rear': ((-.05, -3.6, 1.0), (.03, 0, .52), 78), 'tailr': ((2.6, -1.9, 1.3), (.1, .15, .52), 66), 'balls': ((3.0, 1.5, 1.2), (.1, .30, .55), 74), 'tubel': ((-3.2, 1.9, 1.2), (0, 1.55, .6), 66), 'tuber': ((3.4, 2.3, 1.3), (0, 1.6, .5), 60), 'gripl': ((-2.6, -.2, .3), (0, .10, .12), 72),
        'moved': ((5.8, 7.6, 2.9), (0, 1.95, .50), 58), 'magside': ((-7, 1.0, 1.4), (0, 2.1, .64), 70), 'magtail': ((-1.6, -1.9, 1.3), (0, 1.7, .62), 70)}
PIC = dict(hero=('hero', {}), right=('right', {}), left=('left', {}), fp_hip=('hip', {}), fp_aim=('aim', {}), moved=('moved', OPEN), back34=('back34', {}), tail=('tail', {}), nose=('nose', {}), balls=('balls', {}), fp_moved=('hip', dict(Mag=.55)))

def after():
    """What gun.json says beyond the kit."""
    f = os.path.join(OUT, 'gun.json'); a = json.load(open(f)); a['lights'] = []; a['pieces']['Mag']['handle'] = [0, 2.85, .42]; json.dump(a, open(f, 'w'), indent=1)
def check():
    """The kit's check. It asks for five glow lights, as the first guns had them; the ones since the Kriss Vector have none, and neither has this one."""
    bad = [q for q in fi.check(OUT, gun.NAME, most=MOST) if not q.startswith('0 lights')]; print('faults that count:', len(bad), *bad, sep='\n  ', flush=True); return bad
def claymodel():
    """The shape in its plain colors as a file, with a gun.json beside it."""
    import bpy, studio_bl as st; from mathutils import Matrix, Vector
    st.reset(2); shape(); G = sh.NOW; 'cull' in sys.argv and sh.cull(); n = sh.count(); C = su.flat_colours(paint.LOOKS); mats = {}
    if 'parts' in sys.argv: [print('  ', o.name, sorted({sh.part_name(q): sum(len(f) - 2 for f, r in zip(o.f, o.pid) if r == q) for q in set(o.pid)}.items(), key=lambda t: -t[1])) for o in G.objs.values()]
    for o in G.objs.values(): o.met = o.uv
    objs = sh.to_blender(); about = {'name': G.name, 'class': G.klass, 'points': {k: list(v) for k, v in gun.POINTS.items()}, 'pieces': {}, 'lights': []}
    for o in objs:
        q = G.objs[o.name]; me = o.data; pid = np.zeros(len(me.polygons), np.int32); me.attributes['pid'].data.foreach_get('value', pid); me.materials.clear(); used = np.unique(pid)
        for k in used:
            name = sh.part_name(k); c = paint.FLAT.get(name) or C.get(name) or (.4, .1, .4, 0, .5); name not in paint.LOOKS and name not in su.ALWAYS and print('no look for', name)
            if k not in mats: m = mats[k] = bpy.data.materials.new(name); m.use_nodes = True; b = m.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value = (*c[:3], 1); b.inputs['Metallic'].default_value = c[3]; b.inputs['Roughness'].default_value = c[4]
            me.materials.append(mats[k])
        me.polygons.foreach_set('material_index', np.searchsorted(used, pid).astype(np.int32)); at = Vector(q.at); me.transform(Matrix.Translation(-at)); o.location = at; about['pieces'][o.name] = {'from': list(q.at), **{k: list(w) if isinstance(w, (tuple, list, np.ndarray)) else w for k, w in q.moves.items()}}
    [o.select_set(True) for o in objs]; bpy.ops.export_scene.gltf(filepath=os.path.join(WORK, 'clay.glb'), export_format='GLB', use_selection=True, export_yup=True, export_normals=True, export_animations=False); json.dump(about, open(os.path.join(WORK, 'clay.json'), 'w')); return n
def files(plain): return (os.path.join(WORK, 'clay.glb'), json.load(open(os.path.join(WORK, 'clay.json')))) if plain else (os.path.join(OUT, gun.NAME + '.glb'), json.load(open(os.path.join(OUT, 'gun.json'))))
def draw(names, plain, size, samples, moves, tag='', crop=None, without=(), out=None, bigger=1):
    """Studio and first person, from a file. plain: the clay one."""
    import bpy, studio_bl as st; from mathutils import Matrix
    glb, ab = files(plain); hands = [n for n in names if n.split('@')[0] in ('hip', 'aim')]; studio = [n for n in names if n not in hands]
    put = lambda n: out or os.path.join(WORK, tag + n.replace('@', '_') + '.png')
    if studio:
        st.reset(2); bpy.ops.import_scene.gltf(filepath=glb); bpy.context.view_layer.update(); o = [q for q in bpy.context.scene.objects if q.type == 'MESH']; plain or su.material(o, OUT, gun.NAME); f = sh.stage(o); home = {q.name: q.matrix_world.copy() for q in o}; B = Matrix(((f.k, 0, 0, f((0, 0, 0))[0]), (0, f.k, 0, f((0, 0, 0))[1]), (0, 0, f.k, f((0, 0, 0))[2]), (0, 0, 0, 1)))
        for q in o: q.hide_render = q.name in without; q.matrix_world = B @ Matrix(fp.moved(ab['pieces'][q.name], moves.get(q.name, 0)).tolist()) @ B.inverted() @ home[q.name]
        st.lights(True, f.floor); r = bpy.context.scene.render; r.use_border = r.use_crop_to_border = bool(crop)
        if crop: r.border_min_x, r.border_min_y, r.border_max_x, r.border_max_y = crop
        for n in studio: e, t, l = CAMS[n]; bpy.data.objects['ST_Floor'].hide_render = e[2] < -.6; st.CAMS[n] = (f(e), f(t), l); q, = st.shoot(os.path.join(WORK, 'x'), [n], size, samples); os.replace(q, put(n)); print('drawn', put(n), flush=True)
    if hands:
        s = fp.Scene(OUT, gun.NAME, glb=glb, about=ab, keep_materials=plain); [setattr(q, 'hide_render', n in without) for n, q in s.gun.items()]
        for n in hands: h, _, z = n.partition('@'); s.draw(put(n), fp.SIZES.get(z) or size, h == 'aim', None, moves, samples, crop=crop, bigger=bigger)
def night(plain, glb, pieces, eye, to, lens, size, samples, out, moves=None, roll=0.0, dark=False, shift=(0, 0)):
    """Under a dark blue sky without a floor: for the picture beside the icon, and for the rocket in the air."""
    import bpy, studio_bl as st; from mathutils import Matrix, Vector
    st.reset(2); bpy.ops.import_scene.gltf(filepath=glb); bpy.context.view_layer.update(); o = [q for q in bpy.context.scene.objects if q.type == 'MESH']; plain or su.material(o, OUT, gun.NAME); ab = files(plain)[1]
    for q in o:
        q.hide_render = pieces is not None and q.name not in pieces
        if moves: q.matrix_world = Matrix(fp.moved(ab['pieces'][q.name], moves.get(q.name, 0)).tolist()) @ q.matrix_world
    s = bpy.context.scene; w = bpy.data.worlds.new('N'); s.world = w; w.use_nodes = True; n, l = w.node_tree.nodes, w.node_tree.links; bg = n['Background']; bg.inputs[0].default_value = (.30, .36, .50, 1) if not dark else (.05, .06, .12, 1); bg.inputs[1].default_value = .75
    b2 = n.new('ShaderNodeBackground'); b2.inputs[0].default_value = (.010, .013, .075, 1); mixer = n.new('ShaderNodeMixShader'); lp = n.new('ShaderNodeLightPath'); l.new(lp.outputs['Is Camera Ray'], mixer.inputs[0]); l.new(bg.outputs[0], mixer.inputs[1]); l.new(b2.outputs[0], mixer.inputs[2]); l.new(mixer.outputs[0], n['World Output'].inputs[0])
    def lamp(at, e, size_, col): q = bpy.data.lights.new('L', 'AREA'); q.energy = e; q.size = size_; q.color = col; p = bpy.data.objects.new('L', q); p.location = Vector(at); p.rotation_euler = (Vector(to) - p.location).to_track_quat('-Z', 'Y').to_euler(); s.collection.objects.link(p)
    k = .35 if dark else 1; E, T = Vector(eye), Vector(to); d = (T - E).normalized(); r = d.cross(Vector((0, 0, 1))).normalized(); u = r.cross(d); r, u = r * math.cos(roll) + u * math.sin(roll), u * math.cos(roll) - r * math.sin(roll)
    lamp(T - d * 5 + r * 1.5 + u * 5, 620 * k, 2.4, (1, .96, .88)); lamp(T - d * 4 - r * 5 + u * 1, 160 * k, 3, (.80, .88, 1)); lamp(T + d * 3 - r * 2 + u * 5, 300 * k, 2, (1, .85, .65)); lamp(T + d * 2 + r * 5 - u * 2, 160 * k, 3, (.55, .65, 1))
    c = bpy.data.cameras.new('C'); c.sensor_width = 36; c.lens = lens; c.shift_x, c.shift_y = shift; p = bpy.data.objects.new('C', c); s.collection.objects.link(p); s.camera = p; p.matrix_world = Matrix(((r.x, u.x, -d.x, E.x), (r.y, u.y, -d.y, E.y), (r.z, u.z, -d.z, E.z), (0, 0, 0, 1)))
    s.render.resolution_x, s.render.resolution_y = size; s.render.resolution_percentage = 100; s.cycles.samples = samples; s.render.filepath = os.path.abspath(out); s.render.image_settings.file_format = 'PNG'; bpy.ops.render.render(write_still=True); print('drawn', out, flush=True)
# the icon's camera, found by fitting the ellipses of the tube to it: angles, distance and shift in tube radii and pixels of its 1125
FIT = dict(az=1.0355, el=.2168, roll=-1.0671, far=10.487, focal=1335.0, cx=498.3, cy=599.4)
def icon(plain, out=None, size=900, samples=32):
    from PIL import Image
    q = FIT; to = np.array([0, gun.U(3), gun.Z]); v = np.array([math.cos(q['el']) * math.cos(q['az']), math.cos(q['el']) * math.sin(q['az']), math.sin(q['el'])]); one = out or os.path.join(WORK, 'c_icon.png' if plain else 'p_icon.png'); x = os.path.join(WORK, 'x_icon.png')
    night(plain, files(plain)[0], None, to + v * q['far'] * gun.R, to, q['focal'] / 1125 * 36, (size, size), samples, x, roll=q['roll'], shift=((562.5 - q['cx']) / 1125, (q['cy'] - 562.5) / 1125))
    a = Image.open(ICON).convert('RGB').resize((size, size)); b = Image.open(x).convert('RGB'); c = Image.new('RGB', (size * 2 + 10, size)); c.paste(a, (0, 0)); c.paste(b, (size + 10, 0)); c.save(one); print('side by side', one)
def air(plain, out=None, size=(960, 540), samples=24, how='behind'):
    glb = files(plain)[0]; V = dict(behind=((-1.5, -2.4, 1.75), (0, 2.05, .60), 50), side=((-5.2, 1.6, 1.5), (0, 2.1, .64), 60), front=((3.2, 6.6, 1.6), (0, 2.1, .64), 60))[how]; night(plain, glb, ('Mag',), *V, size, samples, out or os.path.join(WORK, f"{'c' if plain else 'p'}_air_{how}.png"))
def beside(names, models, size, samples, plain, out=None, cam=None):
    """Finished guns and this one, each with its own pictures, at one scale, one over the other."""
    import bpy, studio_bl as st; from mathutils import Matrix, Vector
    st.reset(2); bpy.ops.import_scene.gltf(filepath=files(plain)[0]); mine = [o for o in bpy.context.scene.objects if o.type == 'MESH']; plain or su.material(mine, OUT, gun.NAME); rows = [mine]
    for f in sorted(glob.glob(os.path.join(models, 'Guns-*.glb'))):
        import struct
        d = open(f, 'rb').read(); j = json.loads(d[20:20 + struct.unpack('<I', d[12:16])[0]])
        if not any(n.get('name') in names for n in j['nodes']): continue
        old = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=f); new = [o for o in bpy.data.objects if o not in old]
        for n in names:
            q = [o for o in new if o.type == 'MESH' and o.name.split('_')[0] == n and '_Loader' not in o.name and '_Shell' not in o.name]
            if q: rows.append(q)
        for o in new:
            if not any(o in r for r in rows): bpy.data.objects.remove(o)
    bpy.context.view_layer.update(); z = 0
    for r in rows[::-1]:
        P = np.array([o.matrix_world @ Vector(c) for o in r for c in o.bound_box]); lo, hi = P.min(0), P.max(0); M = Matrix.Translation((-(lo[0] + hi[0]) / 2, -(lo[1] + hi[1]) / 2, z - lo[2]))
        for o in r: o.matrix_world = M @ o.matrix_world
        z += hi[2] - lo[2] + .12
    k = min(1.75 / z, .62); M = Matrix.Translation((0, 1.0, -.62)) @ Matrix.Scale(k, 4)
    for r in rows:
        for o in r: o.matrix_world = M @ o.matrix_world
    bpy.context.view_layer.update(); st.lights(True, -.62); st.CAMS['side'] = ((9.5, 1.0, .75), (0, 1.0, .24), 98); q, = st.shoot(os.path.join(WORK, 'x'), ['side'], size, samples); f = out or os.path.join(WORK, 'beside.png'); os.replace(q, f); print('drawn', f, flush=True)

if __name__ == '__main__':
    a = [q for q in sys.argv[1:] if '=' not in q]; opt = dict(q.split('=', 1) for q in sys.argv[1:] if '=' in q); what = a[0] if a else 'all'; names = a[1].split(',') if len(a) > 1 else []; size = tuple(int(q) for q in opt.get('size', '960x540').split('x')); smp = int(opt.get('samples', 16)); mv = {q.split(':')[0]: float(q.split(':')[1]) for q in opt.get('moves', '').split(',') if q}
    crop = tuple(float(q) for q in opt['crop'].split(':')) if 'crop' in opt else None; without = opt.get('without', '').split(','); tag = opt.get('tag', ''); MODELS = opt.get('models', os.path.join(TOP, '..', '..', '..', '..', 'base', 'models')); plain = 'plain' in a
    if what == 'clay':
        if 'old' not in a: claymodel()
        names = [n for n in names if n not in ('icon', 'cull', 'parts', 'old')]
        if names: draw(names, True, size, smp, mv, 'c_' + tag, crop, without)
        if 'icon' in sys.argv: icon(True, samples=smp)
    elif what == 'see': draw(names, False, size, smp, mv, 'p_' + tag, crop, without, bigger=int(opt.get('bigger', 1)))
    elif what == 'icon': icon(plain, samples=smp)
    elif what == 'air': [air(plain, None, size, smp, h) for h in (names if names and names != ['plain'] else ('behind', 'side'))]
    elif what == 'check': sys.exit(bool(check()))
    elif what == 'beside': beside(names or ['Shotgun'], MODELS, size, smp, plain)
    elif what == 'pics':
        size = size if 'size' in opt else (1600, 900); smp = smp if 'samples' in opt else 40
        for n in names or [*PIC, 'icon', 'air_behind', 'air_side', 'beside']:
            f = os.path.join(PICS, n + '.png')
            if n == 'beside': beside(['Shotgun'], MODELS, size, smp, False, f)
            elif n == 'icon': icon(False, f, 900, smp)
            elif n[:4] == 'air_': air(False, f, size, smp, n[4:])
            else: draw([PIC[n][0]], False, size, smp, PIC[n][1], out=f)
    else:
        fi.make(shape, paint.LOOKS, gun.POINTS, paint.HANDS, paint.ALONE, tries=int(opt.get('tries', 60)), most=MOST); after()
        if what == 'all': check()
