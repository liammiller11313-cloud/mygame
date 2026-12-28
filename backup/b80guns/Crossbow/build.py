"""build.py: makes the Crossbow from nothing: shape (gun.py), surface (paint.py), the four pictures, Crossbow.glb and gun.json into final/; then looks for faults.

    python build.py                            all of it, then the check
    python build.py clay hero,fp,aim           the shape in plain colors into work/ (also state=shot, moves=Trigger:1, size=, samples=, crop=x0:y0:x1:y1, tag=)
    python build.py paint | check              the surface alone | what is wrong with the files, once drawn and once shot, as the game shows it
    python build.py see hero,fp,aim state=...  the finished file from any camera into work/
    python build.py finals [names]             the pictures that are handed over

The file holds the limbs and the string twice, drawn and shot. A picture and a check show one of the two states: state=drawn (without another word) or state=shot."""
import sys, os, json, struct
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE); OUT = HERE if os.path.basename(HERE) == 'final' else os.path.join(HERE, 'final'); TOP = os.path.dirname(OUT)
for up in (('..', '..'), ('..', '..', '..')):
    if os.path.exists(os.path.join(HERE, *up, 'kit', 'shape.py')): sys.path.insert(0, os.path.join(HERE, *up, 'kit'))
import numpy as np, shape as sh, surface as su, files as fi
import gun, paint
shape = lambda: gun.shape(OUT); WORK = os.path.join(TOP, 'work'); PICS = os.path.join(TOP, 'pics'); [os.makedirs(q, exist_ok=True) for q in (WORK, PICS, OUT)]
fi.NAMES = tuple(fi.NAMES) + ('Limbs', 'LimbsShot', 'String', 'StringShot', 'Arrow', 'Quiver')
HIDE = dict(drawn=gun.SHOT, shot=gun.DRAWN, all=()); MOST = 10000

# the two states lie in one another: their shadows are baked with the second one far away
_bake, _away = su.bake_helpers, su.away
def bake(objs, g, alone=()):
    home = []
    for o in objs:
        if o.name in gun.SHOT: co = np.empty(len(o.data.vertices) * 3, np.float32); o.data.vertices.foreach_get('co', co); home.append((o, co.copy())); co[2::3] += 40; o.data.vertices.foreach_set('co', co); o.data.update()
    r = _bake(objs, g, alone); [(o.data.vertices.foreach_set('co', c), o.data.update()) for o, c in home]; return r
def away(objs, names):
    home = []; n = 0
    for o in objs:
        co = np.empty(len(o.data.vertices) * 3, np.float32); o.data.vertices.foreach_get('co', co); home.append(co.copy())
        if o.name in names: n += 1; co[0::3] += 9.0 * n; o.data.vertices.foreach_set('co', co); o.data.update()
    return home
su.bake_helpers, su.away = bake, away

def after():
    """What gun.json says beyond the kit."""
    p = os.path.join(OUT, 'gun.json'); a = json.load(open(p)); a.update(gun.MORE); a['lights'] = []; json.dump(a, open(p, 'w'), indent=1)
def draw(names, glb, about, plain, tag, size, smp, moves, state, crop, bigger=1, hands=True):
    import bpy, studio_bl as st, firstperson as fp
    from mathutils import Matrix
    held = [n for n in names if n.split('@')[0] in ('fp', 'aim')]; studio = [n for n in names if n not in held]; made = []; put = lambda n: os.path.join(WORK, f"{tag}_{n.replace('@', '_')}.png"); hide = HIDE[state]
    if studio:
        st.reset(2); bpy.ops.import_scene.gltf(filepath=glb); bpy.context.view_layer.update(); o = [q for q in bpy.context.scene.objects if q.type == 'MESH']; plain or su.material(o, OUT, gun.NAME); f = sh.stage(o); st.lights(True, f.floor); r = bpy.context.scene.render; bpy.context.scene.cycles.adaptive_threshold = .03
        B = np.array([[f.k, 0, 0, f((0, 0, 0))[0]], [0, f.k, 0, f((0, 0, 0))[1]], [0, 0, f.k, f((0, 0, 0))[2]], [0, 0, 0, 1]])
        for q in o: q.hide_render = q.name in hide; t = moves.get(q.name, 0); q.matrix_world = Matrix((B @ fp.moved(about['pieces'][q.name], t) @ np.linalg.inv(B)).tolist()) @ q.matrix_world
        for n in studio:
            e, t, l = gun.CAMS[n]; st.CAMS[n] = (f(e), f(t), l); bpy.data.objects['ST_Floor'].hide_render = e[2] < 0; r.use_border = r.use_crop_to_border = bool(crop)
            if crop: r.border_min_x, r.border_min_y, r.border_max_x, r.border_max_y = crop
            q, = st.shoot(os.path.join(WORK, 'x'), [n], size, smp); os.replace(q, put(n)); made.append(put(n))
    if held:
        s = fp.Scene(OUT, gun.NAME, glb=glb, about=about, keep_materials=plain); [setattr(o, 'hide_render', n in hide) for n, o in s.gun.items()]
        for n in held: h, _, z = n.partition('@'); s.draw(put(n), fp.SIZES.get(z) or size, h == 'aim', None, moves, smp, crop=crop, bigger=bigger, hands=hands); made.append(put(n))
    return made
def clay():
    import bpy, studio_bl as st; from mathutils import Matrix, Vector
    st.reset(2); shape(); G = sh.NOW; sh.count(); C = su.flat_colours(paint.LOOKS); mats = {}
    for n, o in G.objs.items(): print('  ', n, ' '.join(f'{k}:{v}' for k, v in sorted({sh.part_name(q): sum(len(f) - 2 for f, p in zip(o.f, o.pid) if p == q) for q in set(o.pid)}.items(), key=lambda t: -t[1])))
    for o in G.objs.values(): o.met = o.uv
    objs = sh.to_blender(); about = {'name': G.name, 'class': G.klass, 'points': {k: list(v) for k, v in gun.POINTS.items()}, 'pieces': {}, 'lights': []}
    for o in objs:
        q = G.objs[o.name]; me = o.data; pid = np.zeros(len(me.polygons), np.int32); me.attributes['pid'].data.foreach_get('value', pid); me.materials.clear(); used = np.unique(pid)
        for k in used:
            if k not in mats: c = C.get(sh.part_name(k), (.4, .1, .4, 0, .5)); m = mats[k] = bpy.data.materials.new(sh.part_name(k)); m.use_nodes = True; b = m.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value = (*c[:3], 1); b.inputs['Metallic'].default_value = c[3]; b.inputs['Roughness'].default_value = c[4]
            me.materials.append(mats[k])
        me.polygons.foreach_set('material_index', np.searchsorted(used, pid).astype(np.int32)); p = Vector(q.at); me.transform(Matrix.Translation(-p)); o.location = p; about['pieces'][o.name] = {'from': list(q.at), **{k: list(w) if isinstance(w, tuple) else w for k, w in q.moves.items()}}
    [o.select_set(True) for o in objs]; f = os.path.join(WORK, 'clay.glb'); bpy.ops.export_scene.gltf(filepath=f, export_format='GLB', use_selection=True, export_yup=True, export_normals=True); json.dump(about, open(os.path.join(WORK, 'clay.json'), 'w')); return f, about

def check():
    """The kit's check for each state by itself. A crossbow has no lights: that line of the check is left out, as for the M24."""
    import bpy, studio_bl as st, shutil
    bad = []; ab = json.load(open(os.path.join(OUT, 'gun.json'))); print(f"all of it: {ab['triangles']} triangles in {len(ab['pieces'])} pieces"); ab['triangles'] > MOST and bad.append('too many triangles')
    for state in ('drawn', 'shot'):
        d = os.path.join(WORK, 'check_' + state); os.makedirs(os.path.join(d, 'work'), exist_ok=True); st.reset(2); bpy.ops.import_scene.gltf(filepath=os.path.join(OUT, gun.NAME + '.glb')); [bpy.data.objects.remove(o) for o in list(bpy.context.scene.objects) if o.name in HIDE[state]]; bpy.context.view_layer.update(); print(f'\n== {state} ==')
        for o in bpy.context.scene.objects: o.select_set(True)
        bpy.ops.export_scene.gltf(filepath=os.path.join(d, gun.NAME + '.glb'), export_format='GLB', use_selection=True, export_yup=True, export_normals=True, export_texcoords=True, export_animations=False); q = dict(ab); q['pieces'] = {k: v for k, v in ab['pieces'].items() if k not in HIDE[state]}; q['triangles'] = sum(len(o.data.polygons) for o in bpy.context.scene.objects if o.type == 'MESH'); json.dump(q, open(os.path.join(d, 'gun.json'), 'w'))
        [shutil.copy(os.path.join(OUT, f'{gun.NAME}_{m}.png'), d) for m in su.MAPS]; shutil.copy(os.path.join(OUT, 'work', 'parts.npz'), os.path.join(d, 'work')); bad += [f'{state}: {w}' for w in fi.check(d, gun.NAME, most=MOST) if 'lights, the brief wants' not in w]
    print(f'\n{len(bad)} faults' if bad else '\nno fault (a crossbow has no lights)'); [print('!', q) for q in bad]; return bad

if __name__ == '__main__':
    a = [q for q in sys.argv[1:] if '=' not in q]; opt = dict(q.split('=', 1) for q in sys.argv[1:] if '=' in q); what = a[0] if a else 'all'; names = a[1].split(',') if len(a) > 1 else []; size = tuple(int(q) for q in opt.get('size', '960x540').split('x')); smp = int(opt.get('samples', 12)); mv = {q.split(':')[0]: float(q.split(':')[1]) for q in opt['moves'].split(',')} if 'moves' in opt else {}; crop = tuple(float(q) for q in opt['crop'].split(':')) if 'crop' in opt else None; state = opt.get('state', 'drawn'); rest = (size, smp, mv, state, crop, int(opt.get('bigger', 1)), 'nohands' not in a)
    done = lambda: (os.path.join(OUT, gun.NAME + '.glb'), json.load(open(os.path.join(OUT, 'gun.json'))))
    if what == 'clay': f, about = (os.path.join(WORK, 'clay.glb'), json.load(open(os.path.join(WORK, 'clay.json')))) if 'old' in a else clay(); names and draw(names, f, about, True, opt.get('tag', 'c'), *rest)
    elif what == 'see': draw(names, *done(), False, opt.get('tag', 'p'), *rest)
    elif what == 'check': sys.exit(1 if check() else 0)
    elif what == 'finals':
        ALL = dict(hero=('hero', 'drawn', {}), right=('right', 'drawn', {}), left=('left', 'drawn', {}), fp_hip=('fp', 'drawn', {}), fp_aim=('aim', 'drawn', {}), shot=('hero', 'shot', {'Trigger': 1}), top=('top', 'drawn', {}), close=('close', 'drawn', {}))
        for n in names or list(ALL): c, st_, m = ALL[n]; q, = draw([c], *done(), False, 'f', (1600, 900), 40, m, st_, None); os.replace(q, os.path.join(PICS, n + '.png')); print('finished', n, flush=True)
    else: fi.make(shape, paint.LOOKS, gun.POINTS, paint.HANDS, gun.ALONE, int(opt.get('tries', 60)), most=MOST); after(); what == 'all' and check()
