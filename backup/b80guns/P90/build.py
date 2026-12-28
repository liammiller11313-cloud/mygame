"""build.py: makes the P90 from nothing: shape (gun.py), surface (paint.py), the four pictures, the GLB, gun.json; then looks for faults.

    python build.py                          all of it into final/ (or into its own folder, if that is final/), then the check
    python build.py quick hero,right,hip,aim the shape in plain colours into work/ (also moves=Pump:.5, size=, samples=, crop)
    python build.py paint | check | shoot hero ... as in the kit's files.py
    python build.py fp hip@phone,aim@ipad    first person of the finished file into work/          python build.py finals hero,fp_hip [to=folder]      what is handed over"""
import sys, os, json
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE); OUT = HERE if os.path.basename(HERE) == 'final' else os.path.join(HERE, 'final'); TOP = os.path.dirname(OUT)
for up in (('..', '..'), ('..', '..', '..')):
    for q in ('families', 'kit'):
        if os.path.exists(os.path.join(HERE, *up, 'kit', 'shape.py')): sys.path.insert(0, os.path.join(HERE, *up, q))
import numpy as np, shape as sh, surface as su, files as fi
import gun, paint
shape = lambda: gun.shape(OUT); CAMS = paint.CAMS; WORK = os.path.join(TOP, 'work'); PICS = os.path.join(TOP, 'pics'); [os.makedirs(q, exist_ok=True) for q in (WORK, PICS)]
LOOK = dict(hip=(.50, 0, 1.0, .56), aim=(.34, .20, .66, .62))
def after():
    """What gun.json says beyond the kit."""
    p = os.path.join(OUT, 'gun.json'); a = json.load(open(p)); a.update(gun.MORE); a['lights'] = []; [a['pieces'][k].update(v) for k, v in getattr(gun, 'EXTRA', {}).items()]; json.dump(a, open(p, 'w'), indent=1)

def check():
    """The kit's check; that there are no glow vials is right here, as on the other guns of the shop."""
    bad = [q for q in fi.check(OUT, gun.NAME, most=10000) if '0 lights' not in q]; print('P90:', f'{len(bad)} faults: ' + '; '.join(bad) if bad else 'no fault'); return bad
def quick(what, size, samples, moves=None, crop=False, tag='q'):
    import bpy, studio_bl as st, firstperson as fp
    from mathutils import Matrix
    st.reset(2); shape(); G = sh.NOW; sh.count(); C = su.flat_colours(paint.LOOKS); mats = {}
    for o in G.objs.values(): o.met = o.uv
    objs = sh.to_blender()
    for name, num in G.parts.items(): c = C.get(name, (.4, .1, .4, 0, .5)); m = bpy.data.materials.new(name); m.use_nodes = True; b = m.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value = (*c[:3], 1); b.inputs['Metallic'].default_value = c[3]; b.inputs['Roughness'].default_value = c[4]; mats[num] = m
    for o in objs:
        pid = np.zeros(len(o.data.polygons), np.int32); o.data.attributes['pid'].data.foreach_get('value', pid); used = sorted(set(pid.tolist())); o.data.materials.clear(); [o.data.materials.append(mats[u]) for u in used]; o.data.polygons.foreach_set('material_index', np.searchsorted(used, pid).astype(np.int32)); o.data.update()
    about = {'name': G.name, 'class': G.klass, 'points': {k: list(v) for k, v in gun.POINTS.items()}, 'pieces': {o.name: {'from': list(o.at), **{k: list(v) if isinstance(v, tuple) else v for k, v in o.moves.items()}} for o in G.objs.values()}, 'lights': []}
    for o in objs: o.select_set(True)
    glb = os.path.join(WORK, 'clay.glb'); bpy.ops.export_scene.gltf(filepath=glb, export_format='GLB', use_selection=True, export_yup=True, export_animations=False); studio = [w for w in what if w.split('@')[0] not in ('hip', 'aim')]; hands = [w for w in what if w not in studio]
    if studio:
        f = sh.stage(objs); f.floor -= 4 if 'nofloor' in sys.argv else 0; base = {o.name: o.matrix_world.copy() for o in objs}; M0 = base['Body'] if 'Body' in base else None
        for o in objs:
            t = (moves or {}).get(o.name)
            if t: o.matrix_world = base[o.name] @ Matrix(fp.moved(about['pieces'][o.name], t).tolist())
        bpy.context.view_layer.update(); sh.shots(os.path.join(WORK, tag), studio, size, samples, CAMS, f, f.floor)
    if hands: fpv(fp.Scene(OUT, G.name, glb=glb, about=about, keep_materials=True), hands, size, samples, moves, crop, tag)
def fpv(s, what, size, samples, moves, crop, tag, bigger=1):
    import firstperson as fp
    for w in what: h, _, z = w.partition('@'); s.draw(os.path.join(WORK, f'{tag}_{h}{"_" + z if z else ""}.png'), fp.SIZES.get(z) or size, h == 'aim', None, moves, samples, crop=LOOK[h] if crop is True else crop or None, bigger=bigger)
def finals(names, size, samples):
    """From the finished file with its four pictures and nothing else, into guns/pics/P90 or into pics/. The red dot in the ring is the one the game sets there (gun.json, always)."""
    import bpy, firstperson as fp
    to = os.path.abspath(opt.get('to', PICS)); os.makedirs(to, exist_ok=True); all_ = {'Bolt': 1, 'Mag': 1, 'Trigger': 1}
    for n in names:
        if n.startswith('fp_'):
            about = json.load(open(os.path.join(OUT, 'gun.json'))); about['lights'] = [{**q, 'piece': 'Sight'} for q in about['always']]
            fp.Scene(OUT, gun.NAME, about=about).draw(os.path.join(to, n + '.png'), size, n == 'fp_aim', 1, {'Mag': .45, 'Bolt': 1} if n == 'fp_moved' else None, samples, colour=(1.0, .04, .02), strength=6)
        else: fi.shoot(OUT, gun.NAME, [n], size, samples, CAMS, all_ if n.startswith('moved') else None, out=os.path.join(to, 'x')); os.replace(os.path.join(to, f'x_{n}.png'), os.path.join(to, n + '.png'))
        print('finished', n, flush=True)

if __name__ == '__main__':
    a = [q for q in sys.argv[1:] if '=' not in q]; opt = dict(q.split('=', 1) for q in sys.argv[1:] if '=' in q); what = a[0] if a else 'all'; names = a[1].split(',') if len(a) > 1 else []; size = tuple(int(q) for q in opt.get('size', '960x540').split('x')); smp = int(opt.get('samples', 16)); mv = {q.split(':')[0]: float(q.split(':')[1]) for q in opt['moves'].split(',')} if 'moves' in opt else None; crop = tuple(float(q) for q in opt['crop'].split(':')) if 'crop' in opt else 'crop' in a
    if what == 'quick': quick(names, size, smp, mv, crop, opt.get('tag', 'q'))
    elif what == 'fp':
        import firstperson as fp
        fpv(fp.Scene(OUT, gun.NAME), names, size, smp, mv, crop, opt.get('tag', 'p'), int(opt.get('bigger', 1)))
    elif what == 'finals': finals(names, tuple(int(q) for q in opt.get('size', '1600x900').split('x')), int(opt.get('samples', 48)))
    elif what == 'shoot' and 'nofloor' in a:                       # from below: the floor is taken away
        old = sh.stage
        def far(o, *q): f = old(o, *q); f.floor -= 4; return f
        sh.stage = far; fi.shoot(OUT, gun.NAME, names, size, smp, CAMS, mv, out=os.path.join(WORK, opt.get('tag', 's')))
    elif what == 'shoot': fi.shoot(OUT, gun.NAME, names, size, smp, CAMS, mv, out=os.path.join(WORK, opt.get('tag', 's')))
    elif what == 'check': check()
    else: fi.make(shape, paint.LOOKS, gun.POINTS, paint.HANDS, paint.ALONE, int(opt.get('tries', 160)), most=10000); after(); what == 'all' and check()
