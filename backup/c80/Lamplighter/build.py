"""build.py: makes the Lamplighter from nothing: shape (gun.py), surface (paint.py), the four pictures, Lamplighter.glb and gun.json; then looks for faults.

    python build.py                           all of it, then the check
    python build.py clay hero,left,aim,hip    the shape in its materials' plain colors into work/ (moves=Mag:1,Valve:1,Lantern:1  size=  samples=  crop=x0:y0:x1:y1); names ending in _ want no floor
    python build.py paint | check             the surface alone | what is wrong with the files
    python build.py shoot hero,right          studio pictures of the finished file into work/ (night: by its own light)        python build.py fp hip,aim@phone     first person of the finished file into work/

Two pieces are not what the kit's one material makes of them: the panes are see-through and the flame shines by itself. dress() shows them so, with the numbers the game should take."""
import sys, os, json
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE); sys.path.insert(0, os.path.join(HERE, '..', '..', 'kit'))
import numpy as np, shape as sh, surface as su, files as fi, firstperson as fp
import gun, paint
fi.NAMES = tuple(fi.NAMES) + ('Lantern', 'Glass', 'Flame', 'Valve'); WORK = os.path.join(HERE, 'work'); os.makedirs(WORK, exist_ok=True); CAMS = gun.CAMS; MOST = 10000
GLASS, SHELL, BURN = .28, .72, 3.2                    # how solid the panes are, how solid the flame is, how strongly it shines
shape = lambda: gun.shape(HERE)

# what is behind the glass is seen through it: the panes and the flame cast no shadow into the pictures
_bake = su.bake_helpers
def bake(objs, g, alone=()):
    home = []
    for i, o in enumerate(q for q in objs if q.name in ('Glass', 'Flame')): co = np.empty(len(o.data.vertices) * 3, np.float32); o.data.vertices.foreach_get('co', co); home.append((o, co.copy())); co[2::3] += 40 + 20 * i; o.data.vertices.foreach_set('co', co); o.data.update()
    r = _bake(objs, g, alone); [(o.data.vertices.foreach_set('co', c), o.data.update()) for o, c in home]; return r
su.bake_helpers = bake
_cull = sh.cull; sh.cull = lambda *a: _cull(keep_parts=('heart', 'glass', 'glassedge'))          # the heart is seen through the drop
# a piece that hangs on another goes along with it
ABOUT = {}; _moved = fp.moved
def moves_of(moves, about):
    """{piece: how far} as matrices, those of the panes and the flame out of the lantern's."""
    out = {k: _moved(about['pieces'][k], v) for k, v in (moves or {}).items()}; [out.__setitem__(k, out[p]) for k, p in gun.PARENT.items() if p in out and k in about['pieces']]; return out

def heart_last(path):
    """The flame's faces in the file: first the drop, then the heart in it, so that a see-through flame is drawn from outside in and its heart lies over it."""
    import struct
    d = bytearray(open(path, 'rb').read()); n = struct.unpack('<I', d[12:16])[0]; j = json.loads(d[20:20 + n]); p = next(m for m in j['meshes'] if m['name'].startswith('Flame'))['primitives'][0]
    def place(i): a = j['accessors'][i]; v = j['bufferViews'][a['bufferView']]; return 28 + n + v.get('byteOffset', 0) + a.get('byteOffset', 0), a['count'], {5123: '<u2', 5125: '<u4', 5126: '<f4'}[a['componentType']]
    o, c, t = place(p['attributes']['POSITION']); P = np.frombuffer(bytes(d), t, c * 3, o).reshape(-1, 3).astype(float); o, c, t = place(p['indices']); I = np.frombuffer(bytes(d), t, c, o).reshape(-1, 3).copy(); _, same = np.unique(np.round(P, 5), axis=0, return_inverse=True); same = same.ravel(); T = same[I]; body = np.arange(same.max() + 1)
    while True:                                                    # which faces hang together
        low = body[T].min(1); new = body.copy(); np.minimum.at(new, T.ravel(), np.repeat(low, 3))
        if (new == body).all(): break
        body = new
    b = body[T[:, 0]]; kinds = sorted(set(b.tolist()), key=lambda q: -np.ptp(P[I[b == q]].reshape(-1, 3)[:, 1])); assert len(kinds) == 2, kinds; I = np.concatenate([I[b == q] for q in kinds]); d[o:o + I.nbytes] = I.astype(t).tobytes(); open(path, 'wb').write(d)

def after():
    heart_last(os.path.join(HERE, gun.NAME + '.glb'))
    """What gun.json says beyond the kit."""
    p = os.path.join(HERE, 'gun.json'); a = json.load(open(p)); a.update(gun.MORE); a['lights'] = []; [a['pieces'][k].update(v) for k, v in gun.EXTRA.items()]; json.dump(a, open(p, 'w'), indent=1)

def dress(objs, night=False, mats=None):
    """The panes see-through, the flame burning."""
    import bpy
    for o in objs:
        n = o.name.split('.')[0]
        if n not in ('Glass', 'Flame') or not o.data.materials: continue
        new = {}
        for i, m in enumerate(list(o.data.materials)):
            m = m.copy(); o.data.materials[i] = m; t, l = m.node_tree.nodes, m.node_tree.links; b = t['Principled BSDF']
            if n == 'Glass':
                b.inputs['Alpha'].default_value = GLASS; b.inputs['Roughness'].default_value = .10; [l.remove(q) for q in list(b.inputs['Metallic'].links)]; b.inputs['Metallic'].default_value = 0
                tr = t.new('ShaderNodeBsdfTransparent'); mx = t.new('ShaderNodeMixShader'); lp = t.new('ShaderNodeLightPath'); out = next(q for q in t if q.type == 'OUTPUT_MATERIAL'); l.new(lp.outputs['Is Shadow Ray'], mx.inputs[0]); l.new(b.outputs[0], mx.inputs[1]); l.new(tr.outputs[0], mx.inputs[2]); l.new(mx.outputs[0], out.inputs[0])
            else:
                c = b.inputs['Base Color']; e = b.inputs['Emission Color']
                if c.links: l.new(c.links[0].from_socket, e); [l.remove(q) for q in list(c.links)]
                else: e.default_value = c.default_value
                c.default_value = (0, 0, 0, 1); b.inputs['Emission Strength'].default_value = BURN; b.inputs['Specular IOR Level'].default_value = 0
                if 'Alpha' in b.inputs:                                                            # the heart is seen through the drop: only the drop, which is all that looks away from the middle first, is see-through
                    b.inputs['Alpha'].default_value = SHELL
def lit(where, k=1.0, strength=1.0, scale=1.0):
    """The light the flame gives, on the picture's stage."""
    import bpy
    l = bpy.data.lights.new('Flame', 'POINT'); l.energy = 26 * k * k * strength; l.color = (1, .50, .17); l.shadow_soft_size = .07 * k; o = bpy.data.objects.new('Flame_light', l); o.location = where; bpy.context.scene.collection.objects.link(o); return o

def studio(objs, about, names, size, samples, moves, out, night=False):
    """The kit's studio, with the pieces moved as they hang together."""
    import bpy, studio_bl as st
    from mathutils import Matrix
    f = sh.stage(objs); f.floor -= 4 * any(w.split('@')[0][-1] == '_' for w in names); B = np.array([[f.k, 0, 0, f((0, 0, 0))[0]], [0, f.k, 0, f((0, 0, 0))[1]], [0, 0, f.k, f((0, 0, 0))[2]], [0, 0, 0, 1]]); mv = moves_of(moves, about)
    for o in objs:
        if o.name in mv: o.matrix_world = Matrix((B @ mv[o.name] @ np.linalg.inv(B)).tolist()) @ o.matrix_world
    bpy.context.view_layer.update(); st.lights(True, f.floor); at = np.array([*about.get('lamp', gun.MORE['lamp']), 1.0]); at = mv.get('Flame', np.eye(4)) @ at; lit(f(tuple(at[:3])), f.k, 1.6 if night else .8)
    if night:
        for q in bpy.data.objects:
            if q.type == 'LIGHT' and q.name.startswith('ST_'): q.data.energy *= .10
        w = bpy.context.scene.world.node_tree.nodes; next(q for q in w if q.type == 'BACKGROUND').inputs[1].default_value = .12
    sh.shots(out, [w.rstrip('_') if '@' not in w else w for w in names], size, samples, CAMS, f, f.floor)
def clay(what, size, samples, moves, crop, tag):
    """The shape as it is, in plain colors: no unwrap and no paint."""
    import bpy, studio_bl as st
    st.reset(2); shape(); G = sh.NOW; 'cull' in sys.argv and sh.cull(); n = sh.count(); C = su.flat_colours(paint.LOOKS); mats = {}
    for n_, o in G.objs.items(): print('  ', n_, ' '.join(f'{k}:{v}' for k, v in sorted({sh.part_name(q): sum(len(f) - 2 for f, p in zip(o.f, o.pid) if p == q) for q in set(o.pid)}.items(), key=lambda t: -t[1])))
    for o in G.objs.values(): o.met = o.uv
    objs = sh.to_blender()
    for name, num in G.parts.items(): c = C.get(name, (.4, .1, .4, 0, .5)); m = bpy.data.materials.new(name); m.use_nodes = True; b = m.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value = (*c[:3], 1); b.inputs['Metallic'].default_value = c[3]; b.inputs['Roughness'].default_value = c[4]; mats[num] = m
    for o in objs:
        pid = np.zeros(len(o.data.polygons), np.int32); o.data.attributes['pid'].data.foreach_get('value', pid); used = sorted(set(pid.tolist())); o.data.materials.clear(); [o.data.materials.append(mats[u]) for u in used]; o.data.polygons.foreach_set('material_index', np.searchsorted(used, pid).astype(np.int32)); o.data.update()
    about = {'name': G.name, 'class': G.klass, 'points': {k: list(v) for k, v in gun.POINTS.items()}, 'pieces': {o.name: {'from': list(o.at), **{k: list(v) if isinstance(v, tuple) else v for k, v in o.moves.items()}} for o in G.objs.values()}, 'lights': [], 'lamp': gun.MORE['lamp']}
    for o in objs: o.select_set(True)
    glb = os.path.join(WORK, 'clay.glb'); bpy.ops.export_scene.gltf(filepath=glb, export_format='GLB', use_selection=True, export_yup=True, export_animations=False); hands = [w for w in what if w.split('@')[0] in ('hip', 'aim')]; pics = [w for w in what if w not in hands]
    if pics: dress(objs); studio(objs, about, pics, size, samples, moves, os.path.join(WORK, tag))
    if hands: first(fp.Scene(HERE, G.name, glb=glb, about=about, keep_materials=True), hands, size, samples, moves, crop, tag)
def first(s, what, size, samples, moves, crop, tag, bigger=1, out=WORK, night=False):
    import bpy
    from mathutils import Vector
    dress(s.gun.values()); mv = moves_of(moves, s.about); lamp = None
    for w in what:
        h, _, z = w.partition('@'); V = fp.view(s.klass, s.k, s.about['points']['Sight'], h == 'aim', s.hip, s.tilt); p = (V @ mv.get('Flame', np.eye(4)) @ np.array([*s.about['lamp'], 1.0]))[:3]
        if lamp: bpy.data.objects.remove(lamp)
        lamp = lit(s.C @ Vector(p), s.k, 1.6 if night else .8)
        if night and not getattr(s, 'dark', False):
            s.dark = True
            for q in bpy.data.objects:
                if q.type == 'LIGHT' and not q.name.startswith('Flame'): q.data.energy *= .16
            s.sc.world.node_tree.nodes['Background'].inputs[1].default_value = .2
        s.draw(os.path.join(out, f'{tag}_{h}{"_" + z if z else ""}.png'), fp.SIZES.get(z) or size, h == 'aim', None, mv, samples, crop=crop, bigger=bigger)

def check():
    """The kit's check, the panes and the flame going along with the lantern. The kit wants five lights or more on every gun: this one carries a lantern instead, so that line is left out, as for the M24."""
    folder = os.path.join(WORK, 'check'); os.makedirs(os.path.join(folder, 'work'), exist_ok=True); import shutil
    for q in [gun.NAME + '.glb'] + [f'{gun.NAME}_{m}.png' for m in su.MAPS]: shutil.copy(os.path.join(HERE, q), folder)
    shutil.copy(os.path.join(WORK, 'parts.npz'), os.path.join(folder, 'work')); a = json.load(open(os.path.join(HERE, 'gun.json')))
    for k, p in gun.PARENT.items(): a['pieces'][k] = {**a['pieces'][p], 'middle': a['pieces'][k]['middle']}
    json.dump(a, open(os.path.join(folder, 'gun.json'), 'w')); bad = [w for w in fi.check(folder, gun.NAME, most=MOST) if 'lights, the brief wants' not in w]; print(f'\n{len(bad)} faults' if bad else '\nno fault (its light is the flame)'); [print('!', q) for q in bad]; return bad

if __name__ == '__main__':
    a = [q for q in sys.argv[1:] if '=' not in q]; opt = dict(q.split('=', 1) for q in sys.argv[1:] if '=' in q); what = a[0] if a else 'all'; names = a[1].split(',') if len(a) > 1 else ['hero']; size = tuple(int(q) for q in opt.get('size', '960x540').split('x')); smp = int(opt.get('samples', 16)); mv = {q.split(':')[0]: float(q.split(':')[1]) for q in opt['moves'].split(',')} if 'moves' in opt else None; crop = tuple(float(q) for q in opt['crop'].split(':')) if 'crop' in opt else None; out = opt.get('out', WORK)
    if what == 'clay': clay(names, size, smp, mv, crop, opt.get('tag', 'clay'))
    elif what == 'fp': first(fp.Scene(HERE, gun.NAME), names, size, smp, mv, crop, opt.get('tag', 'fp'), int(opt.get('bigger', 1)), out, 'night' in a)
    elif what == 'shoot':
        import studio_bl as st
        st.reset(2); objs = fi.read(HERE, gun.NAME); dress(objs); studio(objs, json.load(open(os.path.join(HERE, 'gun.json'))), names, size, smp, mv, os.path.join(out, opt.get('tag', 's')), 'night' in a)
    elif what == 'check': sys.exit(1 if check() else 0)
    else:
        fi.make(shape, paint.LOOKS, gun.POINTS, paint.HANDS, gun.ALONE, int(opt.get('tries', 60)), most=MOST); after(); what == 'all' and check()
