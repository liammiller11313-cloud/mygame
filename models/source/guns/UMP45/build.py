"""build.py: makes the UMP45 from nothing: shape (gun.py), surface (paint.py), the four pictures, UMP45.glb, gun.json, and looks for faults.

    python build.py                          all of it, then the check
    python build.py quick hero,right,hip,aim the shape in plain colours, studio and first person with the hands
    python build.py paint | check | shoot ... | sheet      as in the kit's files.py
    python build.py fp hip@phone,aim@computer lit=2 moves=Bolt:1      first person, every lamp in its own colour
    python build.py finals                  the pictures that are handed over"""
import sys, os, json
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
KIT = next(p for p in (os.path.join(HERE, *['..'] * n, 'kit') for n in (2, 3, 4)) if os.path.exists(os.path.join(p, 'shape.py'))); sys.path.insert(0, KIT)
import numpy as np, shape as sh, surface as su, files as fi
import gun, paint

CAMS = {   # name: (eye, looks at, focal length), in the gun's own studs
    'hero': ((3.75, 4.95, 1.80), (0, .93, .03), 55), 'right': ((9.5, .93, .1), (0, .93, -.08), 98), 'left': ((-9.5, .93, .1), (0, .93, -.08), 98), 'back34': ((-3.3, -3.3, 1.9), (0, .80, .03), 55), 'heroleft': ((-3.75, 4.95, 1.80), (0, .93, .02), 60),
    'light': ((-.47, -2.16, .80), (.004, -.385, .420), 74), 'tail': ((-1.25, -1.75, 1.05), (-.02, -.05, .44), 58), 'top': ((-.55, -1.10, 1.75), (0, .52, .60), 52), 'port': ((2.1, .35, 1.05), (.12, .62, .42), 62), 'well': ((-2.4, .9, .35), (-.1, .70, .20), 70), 'nose': ((-1.7, 3.3, 1.15), (0, 1.75, .50), 62), 'foot': ((1.9, 2.0, -.4), (.05, .75, -.35), 60),
    'slot': ((-.62, -.62, 1.62), (.0, .40, .60), 62), 'under': ((-1.9, 1.6, -1.35), (0, .55, .10), 56), 'flank': ((-1.9, -.55, .95), (-.10, .28, .42), 60), 'gate': ((1.35, .20, 1.15), (.05, .74, .46), 66)}

LOOK = dict(hip=(.50, 0, .92, .50), aim=(.34, .02, .66, .52))          # where the gun is in the picture
def quick(what, size=(960, 540), samples=20, moves=None, crop=False, cull=False):
    """Plain colours, no unwrap: the studio's cameras by name, and 'hip', 'aim' as the player sees it."""
    import bpy, studio_bl as st, firstperson as fp
    st.reset(2); gun.shape(); G = sh.NOW; n = sh.count()
    if cull: sh.cull(); sh.count()
    for o in G.objs.values(): o.met = o.uv
    objs = sh.to_blender(); C = su.flat_colours(paint.LOOKS); mats = {}
    for name, num in G.parts.items(): c = C.get(name, (.4, .4, .4, 0, .5)); m = bpy.data.materials.new(name); m.use_nodes = True; b = m.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value = (*c[:3], 1); b.inputs['Metallic'].default_value = c[3]; b.inputs['Roughness'].default_value = c[4]; mats[num] = m
    for o in objs:
        pid = np.zeros(len(o.data.polygons), np.int32); o.data.attributes['pid'].data.foreach_get('value', pid); used = sorted(set(pid.tolist())); o.data.materials.clear(); [o.data.materials.append(mats[u]) for u in used]; o.data.polygons.foreach_set('material_index', np.searchsorted(used, pid).astype(np.int32)); o.data.update()
    about = {'name': G.name, 'class': G.klass, 'points': {k: list(v) for k, v in gun.POINTS.items()}, 'pieces': {o.name: {'from': list(o.at), **{k: list(v) if isinstance(v, tuple) else v for k, v in o.moves.items()}} for o in G.objs.values()}, 'lights': G.lights}
    for o in objs: o.select_set(True)
    glb = os.path.join(G.work, 'clay.glb'); bpy.ops.export_scene.gltf(filepath=glb, export_format='GLB', use_selection=True, export_yup=True, export_animations=False)
    studio = [w for w in what if w.split('@')[0] not in ('hip', 'aim')]; hands = [w for w in what if w not in studio]
    if studio:
        if moves:
            from mathutils import Matrix
            for o in objs:
                if moves.get(o.name): o.matrix_world = Matrix(fp.moved(about['pieces'][o.name], moves[o.name]).tolist()) @ o.matrix_world
            bpy.context.view_layer.update()
        f = sh.stage(objs); sh.shots(os.path.join(G.work, 'q'), studio, size, samples, CAMS, f, f.floor)
    if hands:
        s = fp.Scene(HERE, G.name, glb=glb, about=about, keep_materials=True)
        for w in hands: h, _, sz = w.partition('@'); sz = fp.SIZES.get(sz) or size; s.draw(os.path.join(G.work, f'q_{h}{"_" + w.partition("@")[2] if "@" in w else ""}.png'), sz, h == 'aim', 5, moves, samples, crop=LOOK[h] if crop else None)

def hands(what, moves=None, lit=5, samples=32, crop=False, bigger=1, out=None, folder=None):
    """First person from the finished file: hip@computer, aim@phone ... Each lamp glows in its own colour (gun.json: color). lit: how many still burn, or their numbers 0+2+4."""
    import bpy, firstperson as fp
    folder = folder or HERE; s = fp.Scene(folder, 'UMP45'); L = s.about['lights']; which = [int(q) for q in lit.split('+')] if isinstance(lit, str) and '+' in lit else list(range(5 - int(lit), 5))
    for w in what:
        h, _, sz = w.partition('@'); sz = sz or 'computer'; size = fp.SIZES.get(sz) or tuple(int(q) for q in sz.split('x')); path = out or os.path.join(folder, 'pics', f'fp_{h}_{sz}.png'); s.draw(path, (32, 18), h == 'aim', which, moves, 1)
        for o, i in zip(s.glow, which): e = o.data.materials[0].node_tree.nodes['Principled BSDF'].inputs; c = np.array(L[i].get('color', (1, .5, .13))); e['Emission Color'].default_value = (*(c ** 1.6), 1); e['Emission Strength'].default_value = 1.9 if c[1] > .3 else 1.5          # this renderer bleaches what is bright: a little deeper here, so that red stays red
        r = bpy.context.scene.render; bpy.context.scene.cycles.adaptive_threshold = .03; r.resolution_x, r.resolution_y = size; r.resolution_percentage = 100 * bigger; bpy.context.scene.cycles.samples = samples; r.use_border = r.use_crop_to_border = bool(crop)
        if crop: r.border_min_x, r.border_min_y, r.border_max_x, r.border_max_y = LOOK[h] if crop is True else crop
        bpy.ops.render.render(write_still=True); print('drawn', path, flush=True)

def lit(cams, size=(960, 540), samples=32, which=(0, 1, 2, 3, 4), moves=None, out='lit'):
    """A studio picture of the finished file with these lamps burning."""
    import bpy, studio_bl as st, firstperson as fp
    from mathutils import Matrix, Vector
    st.reset(2); o = fi.read(HERE, 'UMP45'); about = json.load(open(os.path.join(HERE, 'gun.json')))
    for q in o:
        if (moves or {}).get(q.name): q.matrix_world = Matrix(fp.moved(about['pieces'][q.name], moves[q.name]).tolist()) @ q.matrix_world
    bpy.context.view_layer.update(); f = sh.stage(o); st.lights(True, f.floor); C = {k: (f(e), f(t), l) for k, (e, t, l) in CAMS.items()}; st.CAMS.update(C)
    for i in which:
        q = about['lights'][i]; bpy.ops.mesh.primitive_uv_sphere_add(segments=28, ring_count=16, radius=.5 * q['size'][1] * f.k, location=f(q['at'])); a = bpy.context.object; bpy.ops.object.shade_smooth(); m = bpy.data.materials.new('Glow'); m.use_nodes = True; e = m.node_tree.nodes['Principled BSDF'].inputs; c = np.array(q['color']); e['Base Color'].default_value = (0, 0, 0, 1); e['Emission Color'].default_value = (*(c ** 1.6), 1); e['Emission Strength'].default_value = 2.6 if c[1] > .3 else 2.0; a.data.materials.append(m)
    for c in cams: st.shoot(os.path.join(HERE, 'pics', out), [c], size, samples)

FINALS = 'hero,light,slot,fp_hip,fp_aim,fp_hip_back,left,right,back34,lit'
def finals(names, size=(1600, 900), samples=48):
    """The pictures that are handed over, from the finished file with its four textures and nothing else, into pics/ under their own names."""
    import bpy, studio_bl as st, firstperson as fp
    from mathutils import Matrix
    os.makedirs(os.path.join(HERE, 'pics'), exist_ok=True); studio, hand = [n for n in names if n in CAMS], [n for n in names if n.startswith('fp')]
    for group in (studio[:3], hand, studio[3:]):
        if group and group is not hand:
            st.reset(2); c = bpy.context.scene.cycles; bpy.context.scene.render.use_persistent_data = True; c.adaptive_threshold, c.adaptive_min_samples = .03, 12; o = fi.read(HERE, 'UMP45'); f = sh.stage(o); st.lights(True, f.floor)
            for n in group: e, t, l = CAMS[n]; st.CAMS[n] = (f(e), f(t), l); q, = st.shoot(os.path.join(HERE, 'pics', 'x'), [n], size, samples); os.replace(q, os.path.join(HERE, 'pics', n + '.png')); print('finished', n, flush=True)
        for n in group if group is hand else (): hands(['aim@%dx%d' % size if n == 'fp_aim' else 'hip@%dx%d' % size], {'Bolt': 1} if n == 'fp_hip_back' else None, 2 if n == 'fp_hip_back' else 5, samples, out=os.path.join(HERE, 'pics', n + '.png')); print('finished', n, flush=True)
    if 'lit' in names: lit(['light'], size, samples); os.replace(os.path.join(HERE, 'pics', 'lit_light.png'), os.path.join(HERE, 'pics', 'light_lit.png')); print('finished lit', flush=True)

def where():
    """Who gets the texels: each part's share of the picture, and the longest islands."""
    import studio_bl as st
    st.reset(2); gun.shape(); G = sh.NOW; sh.cull(); n = sh.count(); A, D = {}, {}
    for o in G.objs.values():
        for f, uv, k, p in zip(o.f, o.uv, o.isl, o.pid):
            u = np.array(uv) * G.isl[k]; a = abs(sum(u[i][0] * u[i - 1][1] - u[i - 1][0] * u[i][1] for i in range(len(u)))) / 2; q = f'{o.name}.{sh.part_name(p)}'; A.setdefault(q, {}).setdefault(k, 0); A[q][k] += a; D.setdefault(k, [q, u.min(0), u.max(0)]); D[k][1] = np.minimum(D[k][1], u.min(0)); D[k][2] = np.maximum(D[k][2], u.max(0))
    seen = {}; [seen.setdefault(k, q) for q, d in A.items() for k in d]; S_ = {q: sum(a for k, a in d.items() if seen[k] == q or True) for q, d in A.items()}; t = sum(S_.values())
    print('share of the picture:', ', '.join(f'{q} {a / t:.1%}' for q, a in sorted(S_.items(), key=lambda q: -q[1])[:44])); print('in all', round(t, 2)); print('longest:', ', '.join(f'{q} {b[0] - a[0]:.2f}x{b[1] - a[1]:.2f}' for q, a, b in sorted(D.values(), key=lambda q: -max(q[2] - q[1]))[:16]))

if __name__ == '__main__':
    a = [q for q in sys.argv[1:] if '=' not in q]; opt = dict(q.split('=', 1) for q in sys.argv[1:] if '=' in q)
    if a and a[0] == 'quick': quick(a[1].split(','), tuple(int(q) for q in opt.get('size', '960x540').split('x')), int(opt.get('samples', 20)), {q.split(':')[0]: float(q.split(':')[1]) for q in opt['moves'].split(',')} if 'moves' in opt else None, 'crop' in opt, 'cull' in opt)
    elif a and a[0] == 'where': where()
    elif a and a[0] == 'finals': finals((a[1] if len(a) > 1 else FINALS).split(','), tuple(int(q) for q in opt.get('size', '1600x900').split('x')), int(opt.get('samples', 48)))
    elif a and a[0] == 'lit': lit(a[1].split(','), tuple(int(q) for q in opt.get('size', '960x540').split('x')), int(opt.get('samples', 32)), [int(q) for q in opt.get('which', '0+1+2+3+4').split('+')], {q.split(':')[0]: float(q.split(':')[1]) for q in opt['moves'].split(',')} if 'moves' in opt else None)
    elif a and a[0] == 'fp': hands(a[1].split(','), {q.split(':')[0]: float(q.split(':')[1]) for q in opt['moves'].split(',')} if 'moves' in opt else None, opt.get('lit', 5), int(opt.get('samples', 32)), 'crop' in opt, int(opt.get('bigger', 1)), opt.get('out'))
    else: fi.main(__file__, gun.shape, paint.LOOKS, gun.POINTS, hands=[((0, 0, -.10), .20), ((0, 1.40, .15), .22)], alone=('Bolt', 'Charge', 'Mag', 'Stock', 'Charm'), cams=CAMS, tries=60)
