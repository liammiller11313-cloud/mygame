"""build.py: makes the finished Sawn-Off from nothing. All files land beside this script.

    python build.py              the shape, the unwrap, the four textures, sawnoff.glb, sawnoff.fbx, final.blend, and a check of the two files read back in
    python build.py check        only the check
    python build.py shoot hero   one picture of the game's version: sawnoff.glb read back in, with nothing on it but the four textures (hero fp action right muzzle; size=1920x1080 samples=96)

    gun.py the shape, graver.py the lock's lines and engraving, paint.py the surface, fast.c the slow parts in C, ../../studio_bl.py the studio.
    It needs Blender as a Python module (pip install bpy==5.0.1 numpy) and gcc.
Axes in the files: barrel -Z, top +Y, right +X, one unit is one stud, (0, 0, 0) the middle of the closed hand."""
import sys, os, math, time, json, struct, shutil
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE); sys.path.insert(0, os.path.join(HERE, '..', '..'))
MAPS = ('color', 'metalness', 'roughness', 'normal')
POINTS = {'Grip': (0, 0, 0), 'Muzzle': (0, 2.69, .41), 'Sight': (0, 0, .72), 'Support': (0, 1.47, -.04)}          # where WeaponModels.lua has them (game x, y, z = here x, z, -y)
AXLES = {'HammerR': (.2045, .582, .318), 'HammerL': (-.2045, .582, .318), 'Barrels': (0, 1.032, .197), 'TriggerParts': (0, .634, .126), 'Gun': (0, 0, 0)}    # what each piece turns about: its origin

def make():
    import bpy, studio_bl as st, gun, paint
    from mathutils import Matrix, Vector
    t = time.time(); st.reset(2); gun.build(); gun.cull(); n = gun.count(); gun.pack(); objs = gun.to_blender(); assert n <= 9000, n; paint.run(objs, 1024, {})
    for m in MAPS: a = os.path.join(paint.TEX, m + '.png'); b = os.path.join(HERE, f'sawnoff_{m}.png'); open(b, 'wb').write(open(a, 'rb').read())
    four(objs); shutil.rmtree(paint.TEX)
    for o in objs: p = Vector(AXLES[o.name]); o.data.transform(Matrix.Translation(-p)); o.location = p; o.data.name = o.name
    for name, p in POINTS.items(): e = bpy.data.objects.new(name, None); e.empty_display_type = 'ARROWS'; e.empty_display_size = .08; e.location = p; bpy.context.scene.collection.objects.link(e)
    for im in list(bpy.data.images):
        if not im.users: bpy.data.images.remove(im)
    for a in ('met', 'pid'):
        for o in objs:
            if a == 'met': o.data.attributes.remove(o.data.attributes[a])
    st.report(); write(); [im.pack() for im in bpy.data.images if im.filepath and os.path.exists(bpy.path.abspath(im.filepath))]; bpy.ops.wm.save_as_mainfile(filepath=os.path.join(HERE, 'final.blend'), compress=True); print('made in %.0f s' % (time.time() - t), flush=True)

def four(objs):
    """The game's material: the four pictures and nothing else."""
    import bpy
    m = bpy.data.materials.new('SawnOff'); m.use_nodes = True; n, l = m.node_tree.nodes, m.node_tree.links; b = n['Principled BSDF']; put = {}
    for k in MAPS: im = bpy.data.images.load(os.path.join(HERE, f'sawnoff_{k}.png'), check_existing=True); im.colorspace_settings.name = 'sRGB' if k == 'color' else 'Non-Color'; t = n.new('ShaderNodeTexImage'); t.image = im; put[k] = t.outputs['Color']
    l.new(put['color'], b.inputs['Base Color']); l.new(put['metalness'], b.inputs['Metallic']); l.new(put['roughness'], b.inputs['Roughness']); q = n.new('ShaderNodeNormalMap'); l.new(put['normal'], q.inputs['Color']); l.new(q.outputs[0], b.inputs['Normal'])
    for o in objs: o.data.materials.clear(); o.data.materials.append(m)

def write():
    import bpy
    for o in bpy.context.scene.objects: o.select_set(o.type in ('MESH', 'EMPTY') and not o.name.startswith('ST_'))
    bpy.ops.export_scene.gltf(filepath=os.path.join(HERE, 'sawnoff.glb'), export_format='GLB', use_selection=True, export_yup=True, export_normals=True, export_texcoords=True, export_image_format='AUTO', export_animations=False, export_extras=False)
    bpy.ops.export_scene.fbx(filepath=os.path.join(HERE, 'sawnoff.fbx'), use_selection=True, object_types={'MESH', 'EMPTY'}, axis_forward='-Z', axis_up='Y', global_scale=0.01, apply_unit_scale=True, apply_scale_options='FBX_SCALE_NONE', bake_space_transform=True, mesh_smooth_type='OFF', use_mesh_modifiers=False, add_leaf_bones=False, bake_anim=False, path_mode='COPY', embed_textures=True)

def read(kind='glb'):
    """The file as another program would open it; the pictures it brings are taken off and the four put on."""
    import bpy
    if kind == 'glb': bpy.ops.import_scene.gltf(filepath=os.path.join(HERE, 'sawnoff.glb'))
    else: bpy.ops.import_scene.fbx(filepath=os.path.join(HERE, 'sawnoff.fbx'), global_scale=100)
    return [o for o in bpy.context.scene.objects if o.type == 'MESH']

def check():
    """What is really in the files: names, places, sizes, axes, triangles, the layout, the pictures."""
    import bpy, numpy as np, studio_bl as st
    d = open(os.path.join(HERE, 'sawnoff.glb'), 'rb').read(); n = struct.unpack('<I', d[12:16])[0]; j = json.loads(d[20:20 + n]); tri = 0; lo, hi = np.full(3, 9e9), np.full(3, -9e9)
    for o in j['nodes']:
        at = np.array(o.get('translation', (0, 0, 0))); say = f"  {o['name']:13s} at {at.round(3).tolist()}"; assert 'rotation' not in o and 'scale' not in o, o
        if 'mesh' in o:
            for p in j['meshes'][o['mesh']]['primitives']: a = j['accessors'][p['attributes']['POSITION']]; tri += j['accessors'][p['indices']]['count'] // 3; lo = np.minimum(lo, at + a['min']); hi = np.maximum(hi, at + a['max']); say += f", {j['accessors'][p['indices']]['count'] // 3} triangles, {a['count']} points"
        print(say)
    print(f'GLB: {tri} triangles, x {lo[0]:.3f} to {hi[0]:.3f}, y {lo[1]:.3f} to {hi[1]:.3f} (top), z {lo[2]:.3f} (muzzle) to {hi[2]:.3f} (butt); pictures {[i.get("name") for i in j.get("images", [])]}; {len(d) / 1e6:.1f} MB')
    from io_scene_fbx import parse_fbx
    root, ver = parse_fbx.parse(os.path.join(HERE, 'sawnoff.fbx')); find = lambda e, k: [q for q in e.elems if q.id == k]; pr = {p.props[0]: p.props[4:] for p in find(find(root, b'GlobalSettings')[0], b'Properties70')[0].elems}; print('FBX: unit', pr[b'UnitScaleFactor'], 'up axis', pr[b'UpAxis'], pr[b'UpAxisSign'], 'front axis', pr[b'FrontAxis'], pr[b'FrontAxisSign']); lo, hi = np.full(3, 9e9), np.full(3, -9e9)
    objs = find(root, b'Objects')[0]; place = {}
    for m in find(objs, b'Model'):
        q = {p.props[0]: p.props[4:] for p in find(m, b'Properties70')[0].elems}; place[m.props[1].split(b'\\x00')[0].split(b'\x00')[0].decode()] = (np.round(q.get(b'Lcl Translation', (0, 0, 0)), 3).tolist(), np.round(q.get(b'Lcl Rotation', (0, 0, 0)), 3).tolist(), np.round(q.get(b'Lcl Scaling', (1, 1, 1)), 3).tolist())
    for g in find(objs, b'Geometry'): v = np.array(find(g, b'Vertices')[0].props[0]).reshape(-1, 3); print(f"  {g.props[1].split(chr(0).encode())[0].decode():13s} raw x {v[:, 0].min():.3f} {v[:, 0].max():.3f}  y {v[:, 1].min():.3f} {v[:, 1].max():.3f}  z {v[:, 2].min():.3f} {v[:, 2].max():.3f}")
    print('  placed', place)
    for k in ('glb', 'fbx'): st.reset(2); o = read(k); print(k, 'read back:'); st.report()

HERO = ((4.4, 5.0, 2.35), (-0.194, 1.165, 0.26), 75.5)              # the studio's place, a longer lens, the gun in the middle
def shoot(names, size, samples):
    import bpy, studio_bl as st, gun
    st.CAMS['hero'] = HERO; st.reset(2)
    o = read('glb'); four(o); st.lights(); power = {q.name: q.data.energy for q in bpy.data.objects if q.type == 'LIGHT'}
    for n in names:
        for q, e in power.items(): bpy.data.objects[q].data.energy = e * ({'ST_Key': .30, 'ST_Front': .25, 'ST_Rim': .75, 'ST_Fill': 1.7}[q] if n == 'fp' else 1)       # in the hand: the light comes over the shoulder, as a lamp does, and not into one's eyes
        st.shoot(os.path.join(HERE, 'pics', 'x'), [n], size, samples); os.replace(os.path.join(HERE, 'pics', f'x_{n}.png'), os.path.join(HERE, 'pics', f'{n}.png'))

if __name__ == '__main__':
    a = [q for q in sys.argv[1:] if '=' not in q]; opt = dict(q.split('=') for q in sys.argv[1:] if '=' in q)
    if not a: make(); check()
    elif a[0] == 'check': check()
    elif a[0] == 'shoot': shoot(a[1:] or ['hero'], tuple(int(q) for q in opt.get('size', '1920x1080').split('x')), int(opt.get('samples', 96)))
