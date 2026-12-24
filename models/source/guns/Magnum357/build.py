"""build.py: makes the gun from nothing: shape (gun.py), surface (paint.py), the four pictures, the GLB, gun.json; then looks for faults.

    python build.py                               all of it into final/ (or into its own folder, if that is final/), then the check
    python build.py quick hero,right,hip,aim      the shape in plain colours into work/, and its outline over the original's (moves=Cylinder:1, show=Loader, size=, samples=, crop)
    python build.py paint | check | shoot hero    as in the kit's files.py             python build.py fp hip@phone,aim@ipad     first person of the finished file into work/
    python build.py way Cylinder,Rod with=Cylinder:1     a moving piece on its whole way: a sheet, and what it runs through
    python build.py finals hero,fp_hip            what is handed over, into pics/
A piece that is `on` another one goes along with it in every picture; gun.HIDDEN (a loader that only comes at a reload) is left out unless show= names it."""
import sys, os, json, subprocess
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE); OUT = HERE if os.path.basename(HERE) == 'final' else os.path.join(HERE, 'final'); TOP = os.path.dirname(OUT)
for up in (('..', '..'), ('..', '..', '..')):
    for q in ('families', 'kit'):
        if os.path.exists(os.path.join(HERE, *up, 'kit', 'shape.py')): sys.path.insert(0, os.path.join(HERE, *up, q))
import numpy as np, shape as sh, surface as su, files as fi, firstperson as fp
import gun, paint
shape = lambda: gun.shape(OUT); CAMS = paint.CAMS; WORK = os.path.join(TOP, 'work'); PICS = os.path.join(TOP, 'pics'); [os.makedirs(q, exist_ok=True) for q in (WORK, PICS)]
LOOK = dict(hip=(.42, 0, .92, .56), aim=(.34, .0, .66, .54)); fi.NAMES = tuple(fi.NAMES) + ('Cartridges', 'Rod', 'Loader', 'Barrels', 'Flare')
REF = os.path.join(TOP, '..', 'ref'); MV, FULL, EX = {}, [0.0], getattr(gun, 'EXTRA', {}); HIDE = set(getattr(gun, 'HIDDEN', ()))
# ── a piece on a piece ───────────────────────────────────────────────────────
_moved, PIECES = fp.moved, {}
def moved(piece, part=1.0):
    M = _moved(piece, part); on = piece.get('on')
    if 'spins' in piece and MV.get('Spin'): q = piece['spins']; R = fp._turn(q['about'], q['degrees'] * MV['Spin']); c = np.array(q['at']); A = np.eye(4); A[:3, :3] = R; A[:3, 3] = c - R @ c; M = M @ A
    if on: q = PIECES[on]; M = moved(q, FULL[0] if on not in MV else MV[on]) @ M
    return M
fp.moved = moved
def learn(about): PIECES.clear(); PIECES.update(about['pieces'])
def poses(mv):
    """A number for every piece, so that one that only goes along is moved as well."""
    MV.clear(); MV.update(mv or {}); return {n: max(MV.get(n, 0), 1e-9) for n in PIECES}
def bare(src, out):
    """The same file without what is hidden."""
    import struct; raw = open(src, 'rb').read(); n = struct.unpack_from('<I', raw, 12)[0]; doc = json.loads(raw[20:20 + n]); [q.pop('mesh') for q in doc['nodes'] if q.get('name') in HIDE and 'mesh' in q]; j = json.dumps(doc).encode(); j += b' ' * (-len(j) % 4); rest = raw[20 + n:]
    open(out, 'wb').write(struct.pack('<III', 0x46546C67, 2, 20 + len(j) + len(rest)) + struct.pack('<II', len(j), 0x4E4F534A) + j + rest); return out
def outline(glb, out): subprocess.check_call([fi.PIL_PYTHON, '-I', '-B', os.path.join(REF, 'outline.py'), gun.NAME, bare(glb, os.path.join(WORK, 'bare.glb')), out])
_read = fi.read
def read(*a, **k):
    import bpy; o = _read(*a, **k); [bpy.data.objects.remove(q) for q in o if q.name in HIDE]; return [q for q in bpy.context.scene.objects if q.type == 'MESH']
def after():
    """What gun.json says beyond the kit."""
    f = os.path.join(OUT, 'gun.json'); a = json.load(open(f)); a.update(gun.MORE); a['lights'] = []; [a['pieces'][k].update(v) for k, v in EX.items()]; json.dump(a, open(f, 'w'), indent=1)

def quick(what, size, samples, moves=None, crop=False, tag='q'):
    import bpy, studio_bl as st
    from mathutils import Matrix, Vector
    st.reset(2); shape(); G = sh.NOW; n = sh.count(); print('triangles', {o.name: sum(len(f) - 2 for f in o.f) for o in G.objs.values()}, n); C = su.flat_colours(paint.LOOKS); mats = {}
    if 'parts' in sys.argv: [print('  ', o.name, sorted({sh.part_name(q): sum(len(f) - 2 for f, r in zip(o.f, o.pid) if r == q) for q in set(o.pid)}.items(), key=lambda t: -t[1])) for o in G.objs.values()]
    for o in G.objs.values(): o.met = o.uv
    objs = sh.to_blender()
    for name, num in G.parts.items(): c = getattr(paint, 'FLAT', {}).get(name) or C.get(name, (.4, .1, .4, 0, .5)); m = bpy.data.materials.new(name); m.use_nodes = True; b = m.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value = (*c[:3], 1); b.inputs['Metallic'].default_value = c[3]; b.inputs['Roughness'].default_value = c[4]; mats[num] = m
    for o in objs:
        pid = np.zeros(len(o.data.polygons), np.int32); o.data.attributes['pid'].data.foreach_get('value', pid); used = sorted(set(pid.tolist())); o.data.materials.clear(); [o.data.materials.append(mats[u]) for u in used]; o.data.polygons.foreach_set('material_index', np.searchsorted(used, pid).astype(np.int32)); o.data.update()
    about = {'name': G.name, 'class': G.klass, 'points': {k: list(v) for k, v in gun.POINTS.items()}, 'pieces': {o.name: {'from': list(o.at), **{k: list(v) if isinstance(v, tuple) else v for k, v in o.moves.items()}, **EX.get(o.name, {})} for o in G.objs.values()}, 'lights': []}; learn(about); mv = poses(moves); json.dump(about, open(os.path.join(WORK, 'clay.json'), 'w'))
    for o in objs: o.select_set(True)
    glb = os.path.join(WORK, 'clay.glb'); bpy.ops.export_scene.gltf(filepath=glb, export_format='GLB', use_selection=True, export_yup=True, export_animations=False); outline(glb, os.path.join(WORK, 'outline.png')); studio = [w for w in what if w.split('@')[0] not in ('hip', 'aim')]; hands = [w for w in what if w not in studio]
    [setattr(o, 'hide_render', True) for o in objs if o.name in HIDE]
    if studio:
        f = sh.stage(objs); f.floor -= 4 if 'nofloor' in sys.argv else 0; base = {o.name: o.matrix_world.copy() for o in objs}
        for o in objs: o.matrix_world = base[o.name] @ Matrix(moved(about['pieces'][o.name], mv[o.name]).tolist())
        bpy.context.view_layer.update(); sh.shots(os.path.join(WORK, tag), studio, size, samples, CAMS, f, f.floor)
    if hands: s = fp.Scene(OUT, G.name, glb=glb, about=about, keep_materials=True); fpv(s, hands, size, samples, mv, crop, tag)
def fpv(s, what, size, samples, moves, crop, tag, bigger=1):
    [setattr(o, 'hide_render', True) for n, o in s.gun.items() if n in HIDE]
    for w in what: h, _, z = w.partition('@'); s.draw(os.path.join(WORK, f'{tag}_{h}{"_" + z if z else ""}.png'), fp.SIZES.get(z) or size, h == 'aim', None, moves, samples, crop=LOOK[h] if crop is True else crop or None, bigger=bigger)
def finals(names, size, samples):
    """From the finished file with its four pictures and nothing else."""
    for n in names:
        if n == 'outline': outline(os.path.join(OUT, gun.NAME + '.glb'), os.path.join(PICS, 'outline.png')); continue
        if n in ('fp_hip', 'fp_aim'): s = fp.Scene(OUT, gun.NAME); [setattr(o, 'hide_render', True) for q, o in s.gun.items() if q in HIDE]; s.draw(os.path.join(PICS, n + '.png'), size, n == 'fp_aim', None, None, samples)
        else: fi.shoot(OUT, gun.NAME, [n], size, samples, CAMS, out=os.path.join(PICS, 'x')); os.replace(os.path.join(PICS, f'x_{n}.png'), os.path.join(PICS, n + '.png'))
        print('finished', n, flush=True)
def way(names, clay, base):
    """Each named piece at 0, 25, 50, 75, 100 percent (rows), seen from the side, from below and from behind; and which other pieces it cuts on its way."""
    import bpy, studio_bl as st; from mathutils import Vector; from mathutils.bvhtree import BVHTree
    st.reset(2); bpy.ops.import_scene.gltf(filepath=os.path.join(WORK, 'clay.glb') if clay else os.path.join(OUT, gun.NAME + '.glb')); bpy.context.view_layer.update(); about = json.load(open(os.path.join(WORK, 'clay.json') if clay else os.path.join(OUT, 'gun.json'))); learn(about); P = {}
    for o in bpy.context.scene.objects:
        if o.type == 'MESH': o.data.calc_loop_triangles(); P[o.name] = (np.array([o.matrix_world @ v.co for v in o.data.vertices]), [tuple(t.vertices) for t in o.data.loop_triangles])
    tree = lambda V, T: BVHTree.FromPolygons([Vector(v) for v in V], T, all_triangles=True); at = lambda n, mv: (lambda M: P[n][0] @ M[:3, :3].T + M[:3, 3])(moved(about['pieces'][n], mv[n]))
    for n in names:
        shots = []; print(n)
        rest = {}
        for part in (0, .1, .25, .5, .75, 1):
            mv = poses({**base, n: part}); V = {m: at(m, mv) for m in P if m not in HIDE or m == n}; out = []; go = [m for m in V if m == n or about['pieces'][m].get('on') == n]
            for g in go:
                t = tree(V[g], P[g][1])
                for m in V:
                    if m in go or (about['pieces'][g].get('on') == m and m != n and g != n): continue
                    hit = t.overlap(tree(V[m], P[m][1]))
                    if hit: c = np.array([V[g][list(P[g][1][i])].mean(0) for i, _ in hit]); lo, hi = c.min(0), c.max(0); out.append(f'{g}-{m}: {len(hit)} x {lo[0]:.2f}..{hi[0]:.2f} y {lo[1]:.2f}..{hi[1]:.2f} z {lo[2]:.2f}..{hi[2]:.2f}')
            print('  %3d%%  ' % (part * 100), ' | '.join(out) or 'clear')
            if part != .1: shots.append(np.concatenate([V[m][np.array(P[m][1])] for m in V]))
        np.savez(os.path.join(WORK, 'way.npz'), **{f's{i}': q for i, q in enumerate(shots)}); subprocess.check_call([fi.PIL_PYTHON, '-I', '-B', '-c', SHEET, REF, os.path.join(WORK, 'way.npz'), os.path.join(PICS if not clay else WORK, f'way_{n}.png')])
SHEET = """
import sys, math, numpy as np; sys.path.insert(0, sys.argv[1]); import outline as ol; from PIL import Image
Z = np.load(sys.argv[2]); W, H = 560, 400; S = Image.new('RGB', (W * 3, H * len(Z.files)))
def turn(a, d): a = np.array(a, float); t = math.radians(d); K = np.array([[0, -a[2], a[1]], [a[2], 0, -a[0]], [-a[1], a[0], 0]]); return np.eye(3) + math.sin(t) * K + (1 - math.cos(t)) * K @ K
for i, k in enumerate(Z.files):
    T = Z[k]
    for j, M in enumerate((turn((0, 0, 1), 180), turn((0, 1, 0), -70), turn((0, 0, 1), 105))):
        U = T @ M.T; B = np.stack([U[..., 0], U[..., 2], -U[..., 1]], -1); img, _ = ol.draw(B, 'ahead', W, H); S.paste(Image.fromarray(np.uint8(img)), (j * W, i * H))
S.save(sys.argv[3])
"""

if __name__ == '__main__':
    a = [q for q in sys.argv[1:] if '=' not in q]; opt = dict(q.split('=', 1) for q in sys.argv[1:] if '=' in q); what = a[0] if a else 'all'; names = a[1].split(',') if len(a) > 1 else []; size = tuple(int(q) for q in opt.get('size', '960x540').split('x')); smp = int(opt.get('samples', 16)); mv = {q.split(':')[0]: float(q.split(':')[1]) for q in opt.get('moves', '').split(',') if q}; crop = tuple(float(q) for q in opt['crop'].split(':')) if 'crop' in opt else 'crop' in a
    HIDE -= set(opt.get('show', '').split(','))
    if what in ('fp', 'finals', 'shoot', 'check'): learn(json.load(open(os.path.join(OUT, 'gun.json'))))
    if what == 'quick': quick(names, size, smp, mv, crop, opt.get('tag', 'q'))
    elif what == 'fp': fpv(fp.Scene(OUT, gun.NAME), names, size, smp, poses(mv), crop, opt.get('tag', 'p'), int(opt.get('bigger', 1)))
    elif what == 'finals': fi.read = read; finals(names, tuple(int(q) for q in opt.get('size', '1280x720').split('x')), int(opt.get('samples', 24)))
    elif what == 'way': way(names, 'clay' in a, {q.split(':')[0]: float(q.split(':')[1]) for q in opt.get('with', '').split(',') if q})
    elif what == 'shoot':
        fi.read = read; old = sh.stage
        def far(o, *q): f = old(o, *q); f.floor -= 4 * ('nofloor' in a); return f                                     # from below: the floor is taken away
        sh.stage = far; fi.shoot(OUT, gun.NAME, names, size, smp, CAMS, poses(mv), out=os.path.join(WORK, opt.get('tag', 's')))
    elif what == 'check': FULL[0] = 1.0; fi.check(OUT, gun.NAME)
    else:
        fi.make(shape, paint.LOOKS, gun.POINTS, paint.HANDS, paint.ALONE, int(opt.get('tries', 60))); after(); learn(json.load(open(os.path.join(OUT, 'gun.json')))); FULL[0] = 1.0
        if what == 'all': fi.check(OUT, gun.NAME)
        if OUT != HERE: import shutil; [shutil.copy(os.path.join(HERE, q), OUT) for q in ('gun.py', 'paint.py', 'build.py')]
