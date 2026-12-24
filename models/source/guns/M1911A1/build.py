"""build.py: makes the whole M1911A1 from nothing: gun.py is its shape, paint.py its surface, the kit does the rest.

    python build.py                 everything into final/ (or into its own folder, if that is final/), then the check
    python build.py clay right,fp   the shape in plain colours into work/       python build.py hand hip,aim,open      the same in first person, in the game's own pose
    python build.py paint | check | shoot hero,right ... | see hip,aim,...      as the kit does it; `see` = first person of the finished file with the front bead always lit"""
import sys, os, math, json
HERE = os.path.dirname(os.path.abspath(__file__)); OUT = HERE if os.path.basename(HERE) == 'final' else os.path.join(HERE, 'final'); sys.path.insert(0, HERE)
import gun, numpy as np, shape as sh, surface as su, files as fi, paint
shape = lambda: gun.shape(OUT)
#              name: (eye, looks at, focal length), in the gun's own studs
CAMS = {'hero2': ((2.75, 3.35, 1.55), (0, .345, .045), 74), 'right2': ((4.4, .36, .02), (0, .36, -.055), 70), 'left2': ((-4.4, .36, .02), (0, .36, -.055), 70), 'back2': ((-2.5, -2.35, 1.75), (0, .27, -.075), 55), 'sun': ((-.55, -1.05, .88), (.0, -.12, .415), 85), 'sunback': ((0, -1.6, .62), (0, -.17, .40), 95), 'port': ((1.15, .02, .98), (.0, .36, .37), 85), 'openport': ((.85, -.55, 1.15), (0, .16, .33), 80), 'muzzle': ((.75, 2.05, .62), (0, .92, .35), 75), 'gripl': ((-1.75, -.35, .02), (0, -.06, -.08), 70), 'gripr': ((1.75, .10, .02), (0, -.05, -.08), 70),
        'tail': ((-.95, -1.15, .62), (0, -.14, .24), 75), 'gills': ((-1.02, -.10, 1.02), (0, .72, .40), 72), 'under': ((1.3, 1.1, -1.3), (0, .15, .05), 60), 'butt': ((-.9, -1.3, -.75), (0, -.18, -.45), 70), 'front': ((0, 3.4, .55), (0, .5, .33), 100), 'control': ((-1.4, .20, .62), (0, .20, .29), 80), 'topview': ((-.02, .30, 3.2), (0, .32, .3), 70)}
GLOW = ((1.0, .34, .045), 1.7)                            # what the game's glow looks like, near enough
ALWAYS = lambda a: a['lights'] + a.get('always', [])

def after():
    """What gun.json says beyond the kit: the bead that never goes out; that the sight rides on the slide; and that the gun stands cocked in the hand (the hammer rests down in the file)."""
    p = os.path.join(OUT, 'gun.json'); a = json.load(open(p)); a['always'] = sh.NOW.always; a['pieces']['Sight']['with'] = 'Slide'; a['ready'] = {'Hammer': 1}
    L = a['lights']; L[5], L[7] = L[7], L[5]                # the last two to burn do not stand level, or they are a pair of eyes
    for q in L + a['always']: q['color'] = 'amber'
    json.dump(a, open(p, 'w'), indent=1)

PICS = dict(hero=('hero2', None, None), right=('right2', None, None), left=('left2', None, None), back34=('back2', dict(Hammer=1), None), light=('sun', dict(Hammer=1), None), proud=('gills', None, None), fp_hip=('cocked', None, 8), fp_aim=('aimcocked', None, 8), fp_hip_open=('open', None, 0), carving=('gripl', None, None), open=('openport', dict(Slide=1, Sight=1, Hammer=1), None), front=('front', None, None))
HOW = dict(hip={}, aim=dict(aim=True), open=dict(moves=dict(Slide=1, Sight=1, Hammer=1)), cocked=dict(moves=dict(Hammer=1)), openaim=dict(aim=True, moves=dict(Slide=1, Sight=1, Hammer=1)), aimcocked=dict(aim=True, moves=dict(Hammer=1)))
def draw(S, names, size, samples, lit, tag='', crop=None, bigger=1, out=None):
    """lit: how many of the eight rays still burn. The bead burns always."""
    S.about = {**S.about, 'lights': ALWAYS(S.about)}
    for n in names:
        kw = dict(HOW[n]); S.draw(out or os.path.join(HERE, 'work', f'{tag}{n}_{size[0]}{"" if lit is None else f"_l{lit}"}{"c" if crop else ""}.png'), size, lit=None if lit is None else lit + 1, samples=samples, crop=crop, bigger=bigger, colour=GLOW[0], strength=GLOW[1], **kw)

def claymodel():
    """The shape in its plain colours as a file the first-person camera can read."""
    import bpy, studio_bl as st; from mathutils import Matrix, Vector
    st.reset(2); shape(); G = sh.NOW; n = sh.count(); C = su.flat_colours(paint.LOOKS)
    for o in G.objs.values(): o.met = o.uv
    objs = sh.to_blender(); about = dict(name=G.name, points={k: list(v) for k, v in gun.POINTS.items()}, pieces={}, lights=G.lights, always=G.always); about['class'] = 'Pistol'; mats = {}
    for o in objs:
        q = G.objs[o.name]; me = o.data; pid = np.zeros(len(me.polygons), np.int32); me.attributes['pid'].data.foreach_get('value', pid); me.materials.clear(); here = {}
        for k in np.unique(pid):
            c = C.get(sh.part_name(k), (.4, .4, .4, 1, .4)); m = mats.get(k)
            if m is None: m = mats[k] = bpy.data.materials.new(sh.part_name(k)); m.use_nodes = True; b = m.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value = (*c[:3], 1); b.inputs['Metallic'].default_value = c[3]; b.inputs['Roughness'].default_value = c[4]
            here[k] = len(me.materials); me.materials.append(m)
        me.polygons.foreach_set('material_index', np.array([here[k] for k in pid], np.int32)); p = Vector(q.at); me.transform(Matrix.Translation(-p)); o.location = p; about['pieces'][o.name] = {'from': list(q.at), **{k: list(w) if isinstance(w, (tuple, list)) else w for k, w in q.moves.items()}}
    f = os.path.join(HERE, 'work', 'clay.glb'); [o.select_set(True) for o in objs]; bpy.ops.export_scene.gltf(filepath=f, export_format='GLB', use_selection=True, export_yup=True, export_normals=True); json.dump(about, open(os.path.join(HERE, 'work', 'clay.json'), 'w')); return n

if __name__ == '__main__':
    a = [q for q in sys.argv[1:] if '=' not in q]; opt = dict(q.split('=', 1) for q in sys.argv[1:] if '=' in q); what = a[0] if a else 'all'; names = a[1].split(',') if len(a) > 1 else []
    size = tuple(int(q) for q in opt.get('size', '1280x720').split('x')); smp = int(opt.get('samples', 16)); lit = int(opt['lit']) if 'lit' in opt else None; crop = tuple(float(q) for q in opt['crop'].split(':')) if 'crop' in opt else None
    if what in ('hand', 'see'):
        import firstperson as fp
        if what == 'hand':
            if 'old' not in opt: claymodel()
            S = fp.Scene(HERE, 'M1911A1', glb=os.path.join(HERE, 'work', 'clay.glb'), about=json.load(open(os.path.join(HERE, 'work', 'clay.json'))), keep_materials=True)
        else: S = fp.Scene(OUT, 'M1911A1')
        draw(S, names or ['hip'], size, smp, lit, 'c_' if what == 'hand' else 'p_', crop, int(opt.get('bigger', 1)), opt.get('out'))
    elif what == 'claymoved':                                  # the shape with its pieces moved, in the studio: moves=Slide:1,Hammer:1
        import bpy, studio_bl as st, firstperson as fp; from mathutils import Matrix
        if 'old' not in opt: claymodel()
        st.reset(2); bpy.ops.import_scene.gltf(filepath=os.path.join(HERE, 'work', 'clay.glb')); bpy.context.view_layer.update(); o = [q for q in bpy.context.scene.objects if q.type == 'MESH']; ab = json.load(open(os.path.join(HERE, 'work', 'clay.json'))); mv = {q.split(':')[0]: float(q.split(':')[1]) for q in opt.get('moves', '').split(',') if q}
        for q in o:
            if mv.get(q.name) is not None: q.matrix_world = Matrix(fp.moved(ab['pieces'][q.name], mv[q.name]).tolist()) @ q.matrix_world
        for q in opt.get('without', '').split(','):
            for x in [x for x in o if x.name == q]: bpy.data.objects.remove(x); o = [y for y in bpy.context.scene.objects if y.type == 'MESH']
        bpy.context.view_layer.update(); f = sh.stage(o); sh.shots(os.path.join(HERE, 'work', 'm'), names, size, smp, CAMS, f, f.floor)
    elif what == 'pics':                                       # the pictures that go with the gun: pics hero,right,... size= samples=   from <Name>.glb and its four pictures, nothing else
        import shutil; at = os.path.join(HERE, 'pics'); os.makedirs(at, exist_ok=True); size = size if 'size' in opt else (1600, 900); smp = smp if 'samples' in opt else 48
        for n in names or PICS:
            c, mv, l = PICS[n]; f = os.path.join(at, n + '.png')
            if c in HOW: import firstperson as fp; draw(fp.Scene(OUT, 'M1911A1'), [c], size, smp, l, out=f)
            else: fi.shoot(OUT, 'M1911A1', [c], size, smp, CAMS, mv, os.path.join(HERE, 'work', 'pic')); shutil.move(os.path.join(HERE, 'work', f'pic_{c}.png'), f)
            print('picture', f, flush=True)
    elif what == 'clay': sh_out = OUT; import studio_bl; fi.clay(shape, paint.LOOKS, HERE, names or ('right', 'hero'), size, smp, CAMS)
    else:
        fi.main(os.path.join(OUT, 'build.py'), shape, paint.LOOKS, gun.POINTS, hands=paint.HANDS if hasattr(paint, 'HANDS') else [((0, 0, -.02), .17)], alone=('Slide', 'Sight', 'Mag', 'Grip'), cams=CAMS)
        if what in ('all', 'paint'): after()
