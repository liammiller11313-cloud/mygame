"""build.py: makes the LeverAction from nothing: shape (gun.py), surface (paint.py), the four pictures, LeverAction.glb and gun.json; then looks for faults.

    python build.py                           all of it, then the check
    python build.py clay hero,left,aim,hip    the shape in its materials' plain colours into work/ (moves=Lever:1,Bolt:1,Hammer:1  size=  samples=  crop=x0:y0:x1:y1); names ending in _ want no floor
    python build.py paint | check             as in the kit's files.py
    python build.py shoot hero,right          studio pictures of the finished file into work/        python build.py fp hip,aim@phone     first person of the finished file into work/"""
import sys, os, json
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE); sys.path.insert(0, os.path.join(HERE, '..', '..', 'kit'))
import numpy as np, shape as sh, surface as su, files as fi, firstperson as fp
import gun, paint
fi.NAMES = tuple(fi.NAMES) + ('Lever', 'Tube', 'Shell'); WORK = os.path.join(HERE, 'work'); os.makedirs(WORK, exist_ok=True); CAMS = paint.CAMS; MOST = 10000
shape = lambda: gun.shape(HERE)
def after():
    """What gun.json says beyond the kit."""
    p = os.path.join(HERE, 'gun.json'); a = json.load(open(p)); a.update(gun.MORE); a['lights'] = []; [a['pieces'][k].update(v) for k, v in gun.EXTRA.items()]; json.dump(a, open(p, 'w'), indent=1)
def clay(what, size, samples, moves, crop, tag):
    """The shape as it is, in plain colours: no unwrap and no paint."""
    import bpy, studio_bl as st
    from mathutils import Matrix
    st.reset(2); shape(); G = sh.NOW; n = sh.count(); C = su.flat_colours(paint.LOOKS); mats = {}
    for o in G.objs.values(): o.met = o.uv
    objs = sh.to_blender()
    for name, num in G.parts.items(): c = C.get(name, (.4, .1, .4, 0, .5)); m = bpy.data.materials.new(name); m.use_nodes = True; b = m.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value = (*c[:3], 1); b.inputs['Metallic'].default_value = c[3]; b.inputs['Roughness'].default_value = c[4]; mats[num] = m
    for o in objs:
        pid = np.zeros(len(o.data.polygons), np.int32); o.data.attributes['pid'].data.foreach_get('value', pid); used = sorted(set(pid.tolist())); o.data.materials.clear(); [o.data.materials.append(mats[u]) for u in used]; o.data.polygons.foreach_set('material_index', np.searchsorted(used, pid).astype(np.int32)); o.data.update()
    about = {'name': G.name, 'class': G.klass, 'points': {k: list(v) for k, v in gun.POINTS.items()}, 'pieces': {o.name: {'from': list(o.at), **{k: list(v) if isinstance(v, tuple) else v for k, v in o.moves.items()}} for o in G.objs.values()}, 'lights': []}
    for o in objs: o.select_set(True)
    glb = os.path.join(WORK, 'clay.glb'); bpy.ops.export_scene.gltf(filepath=glb, export_format='GLB', use_selection=True, export_yup=True, export_animations=False); json.dump(about, open(os.path.join(WORK, 'clay.json'), 'w')); hands = [w for w in what if w.split('@')[0] in ('hip', 'aim')]; studio = [w for w in what if w not in hands]
    if studio:
        f = sh.stage(objs)
        for o in objs:
            t = (moves or {}).get(o.name)
            if t: o.matrix_world = o.matrix_world @ Matrix(fp.moved(about['pieces'][o.name], t).tolist())
        f.floor -= 4 * any(w[-1] == '_' for w in studio); bpy.context.view_layer.update(); sh.shots(os.path.join(WORK, tag), studio, size, samples, CAMS, f, f.floor)
    if hands: first(fp.Scene(HERE, G.name, glb=glb, about=about, keep_materials=True), hands, size, samples, moves, crop, tag)
def first(s, what, size, samples, moves, crop, tag, bigger=1, out=WORK):
    s.gun['Shell'].hide_render = not (moves or {}).get('Shell')                      # the game shows a round only while one is brought
    for w in what: h, _, z = w.partition('@'); s.draw(os.path.join(out, f'{tag}_{h}{"_" + z if z else ""}.png'), fp.SIZES.get(z) or size, h == 'aim', None, moves, samples, crop=crop, bigger=bigger)

if __name__ == '__main__':
    a = [q for q in sys.argv[1:] if '=' not in q]; opt = dict(q.split('=', 1) for q in sys.argv[1:] if '=' in q); what = a[0] if a else 'all'; names = a[1].split(',') if len(a) > 1 else ['hero']; size = tuple(int(q) for q in opt.get('size', '960x540').split('x')); smp = int(opt.get('samples', 16)); mv = {q.split(':')[0]: float(q.split(':')[1]) for q in opt['moves'].split(',')} if 'moves' in opt else None; crop = tuple(float(q) for q in opt['crop'].split(':')) if 'crop' in opt else None
    if what == 'clay': clay(names, size, smp, mv, crop, opt.get('tag', 'clay'))
    elif what == 'fp': first(fp.Scene(HERE, gun.NAME), names, size, smp, mv, crop, opt.get('tag', 'fp'), int(opt.get('bigger', 1)), opt.get('out', WORK))
    elif what == 'shoot':
        old = sh.stage
        def far(o, *q): f = old(o, *q); f.floor -= 4 * any(w[-1] == '_' for w in names); return f                    # from below, or with the lever down: the floor is taken away
        sh.stage = far; fi.shoot(HERE, gun.NAME, names, size, smp, CAMS, mv, out=os.path.join(opt.get('out', WORK), opt.get('tag', 's')))
    elif what == 'check': fi.check(HERE, gun.NAME, most=MOST)
    else:
        fi.make(shape, paint.LOOKS, gun.POINTS, paint.HANDS, paint.ALONE, int(opt.get('tries', 60)), most=MOST); after(); what == 'all' and fi.check(HERE, gun.NAME, most=MOST)
