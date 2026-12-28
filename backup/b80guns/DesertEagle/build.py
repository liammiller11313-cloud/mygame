"""build.py: makes the DesertEagle from nothing: shape (gun.py), surface (paint.py), the four pictures, the GLB, gun.json; then looks for faults.

    python build.py                               all of it into final/, then the check
    python build.py clay hero,right,hip,aim       the shape in plain colors into work/ (moves=Slide:1,Hammer:1, size=, samples=, crop=x0:y0:x1:y1, tag=)
    python build.py paint | check                 as in the kit's files.py
    python build.py see hero,hip,aim@phone        the finished file from any camera into work/ (the same options; without=Mag leaves a piece out)
    python build.py hits                          does a moving piece run through another one?
    python build.py beside M1911A1,Magnum357      this gun and finished ones at one scale (models=<folder with Guns-*.glb>)
    python build.py pics [names]                  the pictures that are handed over, into pics/"""
import sys, os, json, glob
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE); OUT = HERE if os.path.basename(HERE) == 'final' else os.path.join(HERE, 'final'); TOP = os.path.dirname(OUT)
import gun, numpy as np, shape as sh, surface as su, files as fi, firstperson as fp, paint
WORK, FAR = os.path.join(TOP, 'work'), os.path.join(TOP, '..', '..', '..', '..', 'pics', gun.NAME); PICS = os.path.abspath(FAR) if os.path.isdir(FAR) else os.path.join(TOP, 'pics'); [os.makedirs(q, exist_ok=True) for q in (OUT, WORK, PICS)]
shape = lambda: gun.shape(OUT); MOST = 10000; OPEN = dict(Slide=1, SightRear=1, Hammer=1, Trigger=.4)
#            the eye             looks at          focal length, in the gun's own studs
CAMS = {'hero': ((3.0, 3.6, 1.65), (0, .56, .18), 74), 'right': ((6.2, .55, .30), (0, .55, .14), 84), 'left': ((-6.2, .55, .30), (0, .55, .14), 84), 'back34': ((-2.5, -2.3, 1.7), (0, .40, .22), 66), 'top': ((-.5, .3, 5.6), (0, .55, .3), 84), 'under': ((2.1, 1.7, -2.0), (0, .45, .15), 66),
        'nose': ((.95, 3.0, 1.0), (0, 1.25, .46), 82), 'front': ((0, 5.2, .75), (0, .5, .22), 92), 'tail': ((-1.35, -1.75, 1.15), (0, -.02, .42), 78), 'rear': ((0, -3.2, 1.0), (0, 0, .25), 80), 'port': ((1.75, -.15, 1.35), (0, .36, .46), 82), 'grip': ((-2.3, -.55, .1), (0, -.02, -.06), 78), 'gripr': ((2.3, -.45, .1), (0, -.02, -.06), 78), 'mid': ((-2.2, .55, .75), (0, .38, .30), 82), 'midr': ((2.2, .55, .75), (0, .38, .30), 82),
        'open': ((2.6, -1.2, 1.9), (0, .42, .16), 66), 'openw': ((3.0, 2.0, 1.35), (0, .38, .02), 41), 'openl': ((-2.6, 2.6, 1.7), (0, .42, .10), 62), 'breech': ((1.0, -.75, 1.35), (0, .43, .46), 84), 'butt': ((-1.3, -1.5, -1.5), (0, -.03, -.25), 66), 'barrel': ((1.5, 2.2, 1.5), (0, .95, .5), 82), 'magcam': ((1.6, 2.0, .9), (0, .15, -.3), 60)}
PIC = dict(hero=('hero', {}), right=('right', {}), left=('left', {}), fp_hip=('hip', dict(Hammer=1)), fp_aim=('aim', dict(Hammer=1)), moved=('openw', {**OPEN, 'Mag': .62}), slide_back=('breech', OPEN), back34=('back34', dict(Hammer=1)), rail=('barrel', {}), grip_left=('grip', {}), grip_right=('gripr', {}), fp_moved=('hip', OPEN))

def after():
    """What gun.json says beyond the kit."""
    f = os.path.join(OUT, 'gun.json'); a = json.load(open(f)); a.update(gun.MORE); a['lights'] = []; [a['pieces'][k].update(v) for k, v in gun.EXTRA.items()]; json.dump(a, open(f, 'w'), indent=1)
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
def draw(names, plain, size, samples, moves, tag='', crop=None, without=(), out=None, bigger=1):
    """Studio and first person, from a file. plain: the clay one."""
    import bpy, studio_bl as st; from mathutils import Matrix
    glb, ab = (os.path.join(WORK, 'clay.glb'), json.load(open(os.path.join(WORK, 'clay.json')))) if plain else (os.path.join(OUT, gun.NAME + '.glb'), json.load(open(os.path.join(OUT, 'gun.json')))); hands = [n for n in names if n.split('@')[0] in ('hip', 'aim')]; studio = [n for n in names if n not in hands]
    put = lambda n: out or os.path.join(WORK, tag + n.replace('@', '_') + '.png')
    if studio:
        st.reset(2); bpy.ops.import_scene.gltf(filepath=glb); bpy.context.view_layer.update(); o = [q for q in bpy.context.scene.objects if q.type == 'MESH']; plain or su.material(o, OUT, gun.NAME); f = sh.stage(o); home = {q.name: q.matrix_world.copy() for q in o}; B = Matrix(((f.k, 0, 0, f((0, 0, 0))[0]), (0, f.k, 0, f((0, 0, 0))[1]), (0, 0, f.k, f((0, 0, 0))[2]), (0, 0, 0, 1)))
        for q in o: q.hide_render = q.name in without; q.matrix_world = B @ Matrix(fp.moved(ab['pieces'][q.name], moves.get(q.name, 0)).tolist()) @ B.inverted() @ home[q.name]
        if moves.get('Mag'): f.floor -= .9 * moves['Mag'] * f.k
        st.lights(True, f.floor); r = bpy.context.scene.render; r.use_border = r.use_crop_to_border = bool(crop)
        if crop: r.border_min_x, r.border_min_y, r.border_max_x, r.border_max_y = crop
        for n in studio: e, t, l = CAMS[n]; bpy.data.objects['ST_Floor'].hide_render = e[2] < -.6; st.CAMS[n] = (f(e), f(t), l); q, = st.shoot(os.path.join(WORK, 'x'), [n], size, samples); os.replace(q, put(n)); print('drawn', put(n), flush=True)
    if hands:
        s = fp.Scene(OUT, gun.NAME, glb=glb, about=ab, keep_materials=plain); [setattr(q, 'hide_render', n in without) for n, q in s.gun.items()]
        for n in hands: h, _, z = n.partition('@'); s.draw(put(n), fp.SIZES.get(z) or size, h == 'aim', None, moves, samples, crop=crop, bigger=bigger)
def hits():
    import studio_bl as st; from mathutils import Vector; from mathutils.bvhtree import BVHTree
    st.reset(2); shape(); G = sh.NOW; T = {}
    for n, o in G.objs.items(): t = [(q, sh.part_name(r)) for f, r in zip(o.f, o.pid) for q in sh.triangles(o.v, f)]; T[n] = (np.array(o.v), [q for q, _ in t], [r for _, r in t])
    tree = lambda V, F: BVHTree.FromPolygons([Vector(v) for v in V], F, all_triangles=True); P = {n: {'from': o.at, **o.moves} for n, o in G.objs.items()}; still = {n: tree(*T[n][:2]) for n in T}
    for n in [n for n, o in G.objs.items() if o.moves]:
        said = {}
        for i in range(21):
            M = fp.moved(P[n], i / 20); V = T[n][0] @ M[:3, :3].T + M[:3, 3]; t = tree(V, T[n][1])
            for k in T:
                if k != n and {k, n} != {'Slide', 'SightRear'}:
                    for a, b in t.overlap(still[k]): said.setdefault((f'{n}.{T[n][2][a]}', f'{k}.{T[k][2][b]}'), {}).setdefault(i * 5, []).append(V[list(T[n][1][a])].mean(0))
        print(n, 'on its way:'); [print('   %s in %s at %s percent, e.g. %s' % (a, b, ' '.join(map(str, d)), np.round(list(d.values())[0][0], 3))) for (a, b), d in said.items()]
def beside(names, models, size, samples, plain, out=None, cam=None):
    """Finished guns and this one, each with its own pictures, at one scale, one over the other."""
    import bpy, studio_bl as st; from mathutils import Matrix, Vector
    st.reset(2); bpy.ops.import_scene.gltf(filepath=os.path.join(WORK, 'clay.glb') if plain else os.path.join(OUT, gun.NAME + '.glb')); mine = [o for o in bpy.context.scene.objects if o.type == 'MESH']; plain or su.material(mine, OUT, gun.NAME); rows = [mine]
    for f in sorted(glob.glob(os.path.join(models, 'Guns-*.glb'))):
        old = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=f); new = [o for o in bpy.data.objects if o not in old]
        for n in names:
            q = [o for o in new if o.type == 'MESH' and o.name.split('_')[0] == n and '_Loader' not in o.name and '_Shell' not in o.name]
            if q: rows.append(q)
        for o in new:
            if not any(o in r for r in rows): bpy.data.objects.remove(o)
    bpy.context.view_layer.update(); y = 0
    for r in rows:
        P = np.array([o.matrix_world @ Vector(c) for o in r for c in o.bound_box]); lo, hi = P.min(0), P.max(0); M = Matrix.Translation((-(lo[0] + hi[0]) / 2, y - lo[1], -lo[2]))
        for o in r: o.matrix_world = M @ o.matrix_world
        y += hi[1] - lo[1] + .16
    wide = y - .16; k = 3.6 / wide; M = Matrix.Translation((0, 1.0 - 1.8, -.55)) @ Matrix.Scale(k, 4)
    for r in rows:
        for o in r: o.matrix_world = M @ o.matrix_world
    bpy.context.view_layer.update(); st.lights(True, -.62)
    for n, c in {'side': ((9.5, 1.0, .75), (0, 1.0, -.02), 86), 'above': ((5.4, -4.2, 4.6), (0, .95, -.1), 74), 'sideleft': ((-9.5, 1.0, .75), (0, 1.0, -.02), 86)}.items():
        if cam in (None, n): st.CAMS[n] = c; q, = st.shoot(os.path.join(WORK, 'x'), [n], size, samples); f = out or os.path.join(WORK, f'beside_{n}.png'); os.replace(q, f); print('drawn', f, flush=True)

if __name__ == '__main__':
    a = [q for q in sys.argv[1:] if '=' not in q]; opt = dict(q.split('=', 1) for q in sys.argv[1:] if '=' in q); what = a[0] if a else 'all'; names = a[1].split(',') if len(a) > 1 else []; size = tuple(int(q) for q in opt.get('size', '960x540').split('x')); smp = int(opt.get('samples', 16)); mv = {q.split(':')[0]: float(q.split(':')[1]) for q in opt.get('moves', '').split(',') if q}; mv = {**OPEN, **mv} if 'opened' in a else mv
    crop = tuple(float(q) for q in opt['crop'].split(':')) if 'crop' in opt else None; without = opt.get('without', '').split(','); tag = opt.get('tag', ''); MODELS = opt.get('models', '/home/user/mygame/models')
    if what == 'clay':
        if 'old' not in a: claymodel()
        if names: draw(names, True, size, smp, mv, 'c_' + tag, crop, without)
    elif what == 'see': draw(names, False, size, smp, mv, 'p_' + tag, crop, without, bigger=int(opt.get('bigger', 1)))
    elif what == 'hits': hits()
    elif what == 'check': sys.exit(bool(check()))
    elif what == 'beside': beside(names or ['Magnum357', 'M1911A1'], MODELS, size, smp, 'plain' in a)
    elif what == 'pics':
        size = size if 'size' in opt else (1600, 900); smp = smp if 'samples' in opt else 40
        for n in names or [*PIC, 'beside', 'beside_above']:
            f = os.path.join(PICS, n + '.png')
            if n.startswith('beside'): beside(['Magnum357', 'M1911A1'], MODELS, size, smp, False, f, 'above' if n.endswith('above') else 'side')
            else: draw([PIC[n][0]], False, size, smp, PIC[n][1], out=f)
    else:
        fi.make(shape, paint.LOOKS, gun.POINTS, paint.HANDS, paint.ALONE, tries=int(opt.get('tries', 60)), most=MOST); after()
        if what == 'all': check()
