"""build.py: makes this gun from nothing: gun.py is its shape, paint.py its surface, the kit and families/ar15.py do the rest. The files go to final/ (or into its own folder, if that is final/).

    python build.py                        all of it, then the check
    python build.py quick hero,left,hip,aim@phone   [moves=Bolt:1]   the shape in plain colours, studio and first person, into work/
    python build.py outline [glb=]         the original's outline against ours
    python build.py paint | check          as in the kit's files.py
    python build.py see left,hip,aim@phone [moves=Bolt:1] [crop=x0:y0:x1:y1]     the finished file, into work/
    python build.py pics hero,...          what is handed over, 1280 x 720, 24 samples, into pics/"""
import sys, os, json, subprocess
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import gun, numpy as np, shape as sh, surface as su, files as fi, paint
OUT, NAME = gun.OUT, gun.NAME; fi.NAMES = fi.NAMES + ('Foregrip',); WORK = os.path.join(HERE, 'work')
CAMS = {**{   # name: (eye, looks at, focal length), in the gun's own studs
    'hero': ((5.1, 7.2, 2.6), (0, 1.22, .16), 62), 'heroleft': ((-5.1, 7.2, 2.6), (0, 1.22, .16), 62), 'right': ((13.5, 1.24, .5), (0, 1.24, .16), 92), 'left': ((-13.5, 1.24, .5), (0, 1.24, .16), 92), 'back34': ((-4.6, -4.6, 2.9), (0, 1.0, .20), 58), 'back34r': ((4.6, -4.6, 2.9), (0, 1.0, .20), 58),
    'rear': ((-1.55, -2.1, 1.85), (0, .15, .78), 62), 'recl': ((-3.4, .30, 1.15), (0, .52, .52), 66), 'recr': ((3.4, .75, 1.15), (0, .55, .52), 66), 'port': ((1.9, .55, 1.15), (.10, .78, .56), 66), 'nose': ((2.2, 5.2, 1.5), (0, 2.95, .62), 62), 'nosel': ((-2.4, 4.3, 1.4), (0, 2.65, .66), 62), 'guard': ((-2.7, 2.7, 1.55), (0, 1.80, .55), 60), 'stock': ((-2.6, -1.9, 1.15), (0, -.72, .36), 66), 'stockr': ((2.6, -.2, .2), (0, -.72, .30), 66),
    'mag': ((-2.6, 2.3, .2), (0, .95, -.05), 60), 'under': ((-2.2, 2.4, -2.1), (0, .60, .10), 56), 'below': ((0, 1.2, -9), (0, 1.2, 0), 66), 'top': ((-.35, -.3, 3.6), (0, .55, .9), 60), 'gripl': ((-2.3, -.7, .3), (0, .05, -.02), 66), 'sight': ((-1.0, -1.35, 1.75), (0, .30, .95), 88), 'mouth': ((1.1, 5.2, 1.1), (0, 3.5, .58), 90)}, **getattr(gun, 'CAMS', {})}

def plain():
    """The shape in its plain colours as a file: work/clay.glb and clay.json."""
    import bpy, studio_bl as st
    st.reset(2); gun.shape(WORK); G = sh.NOW; G.folder = HERE; n = sh.count(); sh.cull(); sh.count()
    for o in G.objs.values(): o.met = o.uv
    objs = sh.to_blender(); C = su.flat_colours(paint.LOOKS); mats = {}
    for name, num in G.parts.items(): c = C.get(name, (.8, .1, .6, 0, .5)); name in C or print('no look for', name); q = bpy.data.materials.new(name); q.use_nodes = True; b = q.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value = (*c[:3], 1); b.inputs['Metallic'].default_value = c[3]; b.inputs['Roughness'].default_value = c[4]; mats[num] = q
    for o in objs:
        pid = np.zeros(len(o.data.polygons), np.int32); o.data.attributes['pid'].data.foreach_get('value', pid); used = sorted(set(pid.tolist())); o.data.materials.clear(); [o.data.materials.append(mats[u]) for u in used]; o.data.polygons.foreach_set('material_index', np.searchsorted(used, pid).astype(np.int32)); o.data.update()
    about = {'name': G.name, 'class': G.klass, 'points': {k: list(map(float, v)) for k, v in gun.POINTS.items()}, 'pieces': {o.name: {'from': list(o.at), **{k: list(v) if isinstance(v, tuple) else v for k, v in o.moves.items()}} for o in G.objs.values()}, 'lights': [], 'always': getattr(gun, 'ALWAYS', [])}
    json.dump(about, open(os.path.join(WORK, 'clay.json'), 'w')); [o.select_set(True) for o in objs]; bpy.ops.export_scene.gltf(filepath=os.path.join(WORK, 'clay.glb'), export_format='GLB', use_selection=True, export_yup=True, export_animations=False)

def dot(about):
    """The holo sight's red dot, as the game draws it: kept out of `lights`, but drawn by the first-person camera."""
    about['lights'] = [dict(q, piece='Sight') for q in about.get('always', [])]; return len(about['lights'])
def pictures(names, clay, size, samples, moves=None, crop=None, bigger=1, out=None, tag='', without=()):
    import bpy, studio_bl as st, firstperson as fp
    from mathutils import Matrix
    folder, glb, about = (WORK, os.path.join(WORK, 'clay.glb'), json.load(open(os.path.join(WORK, 'clay.json')))) if clay else (OUT, None, json.load(open(os.path.join(OUT, 'gun.json'))))
    studio = [n for n in names if n.split('@')[0] not in ('hip', 'aim')]; hand = [n for n in names if n not in studio]; path = lambda n: (out or {}).get(n) or os.path.join(WORK, f'{tag}{"c" if clay else "p"}_{n.replace("@", "_")}.png')
    if studio:
        st.reset(2); bpy.context.scene.cycles.adaptive_threshold = .03
        if clay: bpy.ops.import_scene.gltf(filepath=glb); bpy.context.view_layer.update(); o = [q for q in bpy.context.scene.objects if q.type == 'MESH']
        else: o = fi.read(OUT, NAME)
        for q in list(o):
            if q.name in without: o.remove(q); bpy.data.objects.remove(q); continue
            if (moves or {}).get(q.name): q.matrix_world = Matrix(fp.moved(about['pieces'][q.name], moves[q.name]).tolist()) @ q.matrix_world
        bpy.context.view_layer.update(); f = sh.stage(o); st.lights(True, f.floor)
        for n in studio: e, t, l = CAMS[n]; st.CAMS[n] = (f(e), f(t), l); q, = st.shoot(os.path.join(WORK, 'x'), [n], size, samples); os.replace(q, path(n)); print('drawn', path(n), flush=True)
    if hand:
        k = dot(about); s = fp.Scene(folder, NAME, glb=glb, about=about, keep_materials=clay)
        for n in hand: h, _, z = n.partition('@'); s.draw(path(n), fp.SIZES.get(z) or (tuple(int(q) for q in z.split('x')) if z else size), h == 'aim', k or None, moves, samples, crop=crop, bigger=bigger, colour=(1.0, .02, .01), strength=5.0)

def renamed(glb):
    """outline.py leaves out what is called Grip or Muzzle (it takes them for the points): a copy in which those two pieces have other names."""
    import struct
    d = open(glb, 'rb').read(); n = struct.unpack_from('<I', d, 12)[0]; j = json.loads(d[20:20 + n]); [q.__setitem__('name', 'piece_' + q['name']) for q in j['nodes'] if 'mesh' in q]; t = json.dumps(j).encode(); t += b' ' * (-len(t) % 4); rest = d[20 + n:]
    out = os.path.join(WORK, 'outline.glb'); os.makedirs(WORK, exist_ok=True); open(out, 'wb').write(d[:8] + struct.pack('<III', 20 + len(t) + len(rest), len(t), 0x4E4F534A) + t + rest); return out
def ways(steps=(0, .1, .25, .5, .75, 1)):
    """Every moving piece on its whole way: which parts does it cut that it does not touch at rest?"""
    import studio_bl as st, firstperson as fp
    from mathutils import Vector
    from mathutils.bvhtree import BVHTree
    st.reset(2); gun.shape(WORK); G = sh.NOW; T = {n: [(t, sh.part_name(p)) for f, p in zip(o.f, o.pid) for t in sh.triangles(o.v, f)] for n, o in G.objs.items()}
    tree = lambda V, n: BVHTree.FromPolygons([Vector(v) for v in V], [t for t, _ in T[n]], all_triangles=True); still = {n: tree(o.v, n) for n, o in G.objs.items()}
    for n, o in G.objs.items():
        if not o.moves: continue
        for q in steps:
            M = fp.moved({'from': o.at, **o.moves}, q); V = np.array(o.v) @ M[:3, :3].T + M[:3, 3]; a = tree(V, n); hits = {}
            for k, b in still.items():
                if k != n:
                    for i, j in a.overlap(b): hits.setdefault(f'{T[n][i][1]} in {k}.{T[k][j][1]}', []).append(np.mean([V[c] for c in T[n][i][0]], 0).round(2).tolist())
            print(n, q, {k: (len(v), v[0]) for k, v in hits.items()}, flush=True)
def after():
    """What gun.json says beyond the kit."""
    p = os.path.join(OUT, 'gun.json'); a = json.load(open(p)); a['lights'] = []; a.update(getattr(gun, 'ALSO', {}))
    if getattr(gun, 'ALWAYS', None): a['always'] = gun.ALWAYS
    json.dump(a, open(p, 'w'), indent=1)

if __name__ == '__main__':
    a = [q for q in sys.argv[1:] if '=' not in q]; opt = dict(q.split('=', 1) for q in sys.argv[1:] if '=' in q); what = a[0] if a else 'all'; names = a[1].split(',') if len(a) > 1 else []
    size = tuple(int(q) for q in opt.get('size', '960x540').split('x')); smp = int(opt.get('samples', 16)); mv = {q.split(':')[0]: float(q.split(':')[1]) for q in opt['moves'].split(',')} if 'moves' in opt else None; crop = tuple(float(q) for q in opt['crop'].split(':')) if 'crop' in opt else None; more = dict(moves=mv, crop=crop, bigger=int(opt.get('bigger', 1)), tag=opt.get('tag', ''), without=opt.get('without', '').split(','))
    if what == 'quick': 'old' in opt or plain(); pictures(names, True, size, smp, **more)
    elif what == 'see': pictures(names, False, size, smp, **more)
    elif what == 'ways': ways()
    elif what == 'outline': g = opt.get('glb') or os.path.join(OUT, NAME + '.glb'); subprocess.check_call([fi.PIL_PYTHON, '-I', next(p for p in (os.path.join(HERE, *['..'] * n, 'ref', 'outline.py') for n in (1, 2)) if os.path.exists(p)), NAME, renamed(g), opt.get('out') or os.path.join(HERE, 'pics', 'outline.png')])
    elif what == 'pics': P = dict(getattr(gun, 'PICS', {}), fp_hip='hip', fp_aim='aim'); [pictures([P.get(n, n)], False, (1280, 720), 24, out={P.get(n, n): os.path.join(HERE, 'pics', n + '.png')}) for n in names]
    else:
        fi.main(os.path.join(OUT, 'build.py'), lambda: gun.shape(OUT), paint.LOOKS, gun.POINTS, hands=paint.HANDS, alone=('Bolt', 'Charge', 'Mag', 'Sight', 'Stock'), cams=CAMS, name=NAME if what == 'check' else None, tries=60)
        if what in ('all', 'paint'): after()
