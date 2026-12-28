"""build.py: makes the MAC-10 from nothing: shape (gun.py), surface (paint.py), the four pictures, the GLB, gun.json; then looks for faults.

    python build.py                          all of it into final/, then the check
    python build.py clay hero,fp             the shape in plain colors into work/ (moves=Bolt:1,Mag:1 size= samples= tag=)
    python build.py paint | check            the same shape painted again | what is wrong with the files
    python build.py shoot hero,right         studio pictures of the finished file into the folder for pictures (moves=, tag=)
    python build.py hands hip,aim@phone      first person of the finished file
    python build.py beside KrissVector ../../../Guns-3.glb      next to a finished gun, at the same scale (from=<file>)"""
import sys, os, json, math, shutil
HERE = os.path.dirname(os.path.abspath(__file__)); OUT = os.path.join(HERE, 'final'); WORK = os.path.join(HERE, 'work'); sys.path[:0] = [HERE, os.path.join(HERE, '..', '..', 'kit')]
PICS = os.path.join(HERE, '..', '..', '..', '..', 'pics', 'MAC10'); PICS = PICS if os.path.isdir(PICS) else os.path.join(HERE, 'pics'); [os.makedirs(q, exist_ok=True) for q in (OUT, WORK, PICS)]
import numpy as np, shape as sh, surface as su, files as fi, firstperson as fp
import gun, paint
fi.NAMES = tuple(fi.NAMES) + ('Strap',); MOST = 10000          # GUNS.md: a strap of its own, and at most 10,000 triangles
_pack = sh.pack; sh.pack = lambda res, **k: _pack(res, apart=12.5, **k)          # the kit's 11 texels leave two of this gun's islands five apart, and six are asked for
#               the eye, what it looks at, focal length: in the gun's own studs
CAMS = {'hero': ((2.75, 2.95, 1.40), (0, .17, -.085), 46), 'heroleft': ((-2.8, 2.9, 1.30), (0, .17, -.085), 46), 'open': ((3.4, 1.9, 1.50), (0, -.12, -.30), 34), 'right': ((5.6, .23, -.10), (0, .23, -.17), 62), 'left': ((-5.6, .23, -.10), (0, .23, -.17), 62), 'back': ((-2.5, -2.9, 1.45), (0, .17, -.10), 45), 'backright': ((2.6, -2.9, 1.4), (0, .17, -.10), 45), 'plate': ((1.5, -.30, .62), (.1, -.25, .42), 85),
        'top': ((-.01, .25, 4.2), (0, .25, .3), 62), 'under': ((1.7, 1.6, -2.2), (0, .30, .05), 58), 'port': ((1.75, -.10, 1.15), (0, .25, .42), 75), 'portclose': ((1.15, .05, .75), (.10, .18, .41), 85), 'front': ((1.0, 2.75, .85), (0, .80, .36), 75), 'rear': ((-.85, -1.75, .98), (0, -.50, .42), 75), 'knob': ((-1.0, -.35, 1.25), (0, .50, .60), 78), 'strap': ((1.7, 2.1, .25), (0, .80, .0), 80),
        'lowerleft': ((-2.4, .30, .20), (0, .20, .18), 75), 'label': ((-1.9, -.25, .55), (0, -.22, .40), 85), 'gripr': ((2.2, .10, -.05), (0, .02, -.08), 75), 'straight': ((0, 4.6, .30), (0, .3, -.14), 72), 'behind': ((0, -4.6, .45), (0, .1, -.14), 72)}

def after():
    """What gun.json says beyond the kit."""
    p = os.path.join(OUT, 'gun.json'); a = json.load(open(p)); a['lights'] = []; json.dump(a, open(p, 'w'), indent=1)
def check():
    bad = fi.check(OUT, gun.NAME, most=MOST); left = [q for q in bad if not q.startswith('0 lights')]; print('faults' if left else 'NOTHING WRONG', left, '(this gun has no glow vials, as every gun since the UMP-45; the kit still asks for five)' if len(left) < len(bad) else '', flush=True); return left

def clay(names, size, samples, moves, tag):
    """Studio cameras, and hip / aim in first person, all from one building of the shape."""
    import bpy, studio_bl as st; from mathutils import Matrix, Vector
    st.reset(2); shape = gun.shape(WORK if False else HERE); G = sh.NOW; sh.count(); C = su.flat_colours(paint.LOOKS); mats = {}
    for o in G.objs.values(): o.met = o.uv
    objs = sh.to_blender()
    for name, num in G.parts.items(): c = C.get(name, (.4, .1, .4, 0, .5)); m = bpy.data.materials.new(name); m.use_nodes = True; b = m.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value = (*c[:3], 1); b.inputs['Metallic'].default_value = c[3]; b.inputs['Roughness'].default_value = c[4]; mats[num] = m
    for o in objs:
        pid = np.zeros(len(o.data.polygons), np.int32); o.data.attributes['pid'].data.foreach_get('value', pid); used = sorted(set(pid.tolist())); o.data.materials.clear(); [o.data.materials.append(mats[u]) for u in used]; o.data.polygons.foreach_set('material_index', np.searchsorted(used, pid).astype(np.int32)); o.data.update()
    about = {'name': G.name, 'class': G.klass, 'points': {k: list(v) for k, v in gun.POINTS.items()}, 'pieces': {o.name: {'from': list(o.at), **{k: list(v) if isinstance(v, tuple) else v for k, v in o.moves.items()}} for o in G.objs.values()}, 'lights': []}
    for o in objs: o.select_set(True)
    glb = os.path.join(WORK, 'clay.glb'); bpy.ops.export_scene.gltf(filepath=glb, export_format='GLB', use_selection=True, export_yup=True, export_animations=False); hands = [n for n in names if n.split('@')[0] in ('hip', 'aim')]; studio = [n for n in names if n not in hands]
    if studio:
        for o in objs:
            t = (moves or {}).get(o.name)
            if t: o.matrix_world = Matrix(fp.moved(about['pieces'][o.name], t).tolist())
        bpy.context.view_layer.update(); f = sh.stage(objs); f.floor -= 4 if 'under' in studio else 0; sh.shots(os.path.join(WORK, tag), studio, size, samples, CAMS, f, f.floor)
    if hands: person(fp.Scene(HERE, G.name, glb=glb, about=about, keep_materials=True), hands, size, samples, moves, os.path.join(WORK, tag))
def person(s, names, size, samples, moves, out, crop=None, bigger=1):
    for n in names: h, _, z = n.partition('@'); s.draw(f'{out}_fp_{h}{"_" + z if z else ""}.png', fp.SIZES.get(z) or size, h == 'aim', None, moves, samples, crop=crop, bigger=bigger)
def beside(name, path, size, samples, cam):
    """A finished gun out of a pack file above this one: same scale, same light."""
    import bpy, studio_bl as st; from mathutils import Matrix
    st.reset(2); bpy.ops.import_scene.gltf(filepath=path); bpy.context.view_layer.update(); other = [o for o in bpy.context.scene.objects if o.type == 'MESH' and o.name.startswith(name + '_')]; keep = {o.name for o in other}
    for o in other: o.matrix_world = o.matrix_world.copy() if o.parent is None else o.matrix_world
    M = {o.name: o.matrix_world.copy() for o in other}; root = other[0].parent.matrix_world.copy(); [setattr(o, 'parent', None) for o in other]
    for o in other: o.matrix_world = root.inverted() @ M[o.name]
    for o in list(bpy.context.scene.objects):
        if o.name not in keep: bpy.data.objects.remove(o)
    mine = fi.read(OUT, gun.NAME); mine = [o for o in mine if o.name not in keep]; bpy.context.view_layer.update(); box = lambda q: np.array([o.matrix_world @ __import__('mathutils').Vector(c) for o in q for c in o.bound_box]); a, b = box(other), box(mine); up = a[:, 2].max() - b[:, 2].min() + .18
    for o in other: o.matrix_world = Matrix.Translation((0, (b[:, 1].min() + b[:, 1].max() - a[:, 1].min() - a[:, 1].max()) / 2, -up)) @ o.matrix_world
    bpy.context.view_layer.update(); f = sh.stage(other + mine); f.floor -= 3; c = np.r_[box(mine), box(other)]; c = (c.min(0) + c.max(0)) / 2; inv = lambda q: tuple(np.asarray(q))
    own = {'side': ((6.0, 0, 0), (0, 0, 0), 76), 'hero': ((4.0, 4.0, 1.6), (0, 0, 0), 60)}; st.CAMS['beside'] = ((0 + own[cam][0][0], 1.06 + own[cam][0][1], .10 + own[cam][0][2]), (0, 1.06, .10), own[cam][2]); sh.shots(os.path.join(PICS, f'beside_{name}_{cam}'), ['beside'], size, samples, None, None, f.floor)

if __name__ == '__main__':
    a = [q for q in sys.argv[1:] if '=' not in q]; opt = dict(q.split('=', 1) for q in sys.argv[1:] if '=' in q); what = a[0] if a else 'all'; names = a[1].split(',') if len(a) > 1 else ['hero']; size = tuple(int(q) for q in opt.get('size', '960x540').split('x')); smp = int(opt.get('samples', 16)); mv = {q.split(':')[0]: float(q.split(':')[1]) for q in opt['moves'].split(',')} if 'moves' in opt else None; crop = tuple(float(q) for q in opt['crop'].split(':')) if 'crop' in opt else None
    if what == 'clay': clay(names, size, smp, mv, opt.get('tag', 'clay'))
    elif what == 'check': check()
    elif what == 'shoot':
        old = sh.stage
        def far(o, *q): f = old(o, *q); f.floor -= 4 if 'nofloor' in a else 0; return f
        sh.stage = far; fi.shoot(OUT, gun.NAME, names, size, smp, CAMS, mv, out=os.path.join(PICS, opt['tag']) if 'tag' in opt else os.path.join(WORK, 's'), looks_like_hand=('back', 'backright', 'rear', 'behind'))
    elif what == 'hands': person(fp.Scene(OUT, gun.NAME), names, size, smp, mv, os.path.join(PICS, opt['tag']) if 'tag' in opt else os.path.join(WORK, 's'), crop, int(opt.get('bigger', 1)))
    elif what == 'beside': beside(a[1], opt['from'], size, smp, opt.get('cam', 'side'))
    else: fi.make(lambda: gun.shape(OUT), paint.LOOKS, gun.POINTS, paint.HANDS, paint.ALONE, int(opt.get('tries', 90)), most=MOST); after(); what == 'all' and check()
