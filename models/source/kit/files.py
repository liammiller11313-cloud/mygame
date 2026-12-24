"""files.py: from a gun's own build.py to finished files, and back again to see whether they are right.

    fi.main(__file__, shape, looks, points={...}, hands=[...], alone=('Barrel',), cams={...})        the last line of a gun's build.py. Then:
    python build.py                   all of it: shape, unwrap, pictures, <Name>.glb, gun.json, check
    python build.py clay hero,fp      the shape in plain colours (960x540, 24 samples), without unwrap or paint: seconds
    python build.py paint             the same shape painted again (the unwrap and the baked shadows are kept in work/)
    python build.py check             what is wrong with the files
    python build.py shoot hero,right  studio pictures of the finished file into pics/
    python build.py hands both 1920x1080 lit=5 moves=Slide:1       first person (firstperson.py)
    python build.py sheet             a contact sheet of pics/

Axes in the file: barrel -Z, top +Y, right +X, one unit is one stud."""
import sys, os, math, time, json, struct, subprocess
HERE = os.path.dirname(os.path.abspath(__file__))
for _p in (os.path.join(HERE, '..'), HERE):
    if _p not in sys.path: sys.path.insert(0, _p)
import numpy as np
NAMES = ('Body', 'Barrel', 'Muzzle', 'Stock', 'Grip', 'Guard', 'Sight', 'SightRear', 'SightFront', 'Mag', 'Slide', 'Bolt', 'Charge', 'Hammer', 'Trigger', 'Pump', 'Cylinder', 'Rounds', 'Charm')
PIL_PYTHON = os.path.join(HERE, '..', '..', 'venv', 'bin', 'python')

def make(shape, looks, points, hands=(((0, 0, 0), .19),), alone=(), tries=240, res=1024, ss=2, most=9000):
    """shape(): calls sh.begin() and builds. Everything else happens here. Gives back the triangles."""
    import bpy, studio_bl as st, shape as sh, surface as su
    from mathutils import Matrix, Vector
    t = time.time(); st.reset(2); shape(); G = sh.NOW; sh.cull(); n = sh.count(); assert n <= most, f'{n} triangles, {most} are allowed'; sh.pack(res, tries=tries); objs = sh.to_blender(); print('shape and unwrap %.0f s' % (time.time() - t), flush=True); su.run(objs, looks, hands, res, ss, alone); su.material(objs)
    where = {o.name: ([np.mean([o.v[i] for i in f], 0) for f in o.f], [sh.part_name(p) for p in o.pid], o.isl) for o in G.objs.values()}; np.savez_compressed(os.path.join(G.work, 'parts.npz'), **{f'{k}_{t}': np.array(w[i]) for k, w in where.items() for i, t in enumerate(('at', 'name', 'isl'))})
    about = {'name': G.name, 'class': G.klass, 'triangles': n, 'points': {k: [round(float(c), 4) for c in p] for k, p in points.items()}, 'pieces': {}, 'lights': G.lights}
    for o in objs:
        q = G.objs[o.name]; v = np.array(q.v); p = Vector(q.at); o.data.transform(Matrix.Translation(-p)); o.location = p; o.data.name = o.name; d = {'middle': [round(float(c), 4) for c in (v.min(0) + v.max(0)) / 2]}
        if q.moves or any(q.at): d['from'] = [round(c, 4) for c in q.at]
        about['pieces'][o.name] = {**d, **{k: list(w) if isinstance(w, (tuple, list, np.ndarray)) else w for k, w in q.moves.items()}}
        for a in ('met', 'pid'): o.data.attributes.remove(o.data.attributes[a])
    for name, p in points.items(): e = bpy.data.objects.new(name, None); e.empty_display_size = .08; e.location = p; bpy.context.scene.collection.objects.link(e)
    json.dump(about, open(os.path.join(G.folder, 'gun.json'), 'w'), indent=1); write(G.folder, G.name); print('made in %.0f s' % (time.time() - t), flush=True); return n

def write(folder, name):
    import bpy
    for o in bpy.context.scene.objects: o.select_set(o.type in ('MESH', 'EMPTY') and not o.name.startswith('ST_'))
    bpy.ops.export_scene.gltf(filepath=os.path.join(folder, name + '.glb'), export_format='GLB', use_selection=True, export_yup=True, export_normals=True, export_texcoords=True, export_image_format='AUTO', export_animations=False, export_extras=False)

def read(folder, name, dress=True):
    """The file as another program would open it; the pictures it brings are taken off and the four put on."""
    import bpy, surface as su
    bpy.ops.import_scene.gltf(filepath=os.path.join(folder, name + '.glb')); bpy.context.view_layer.update(); o = [o for o in bpy.context.scene.objects if o.type == 'MESH']
    if dress: su.material(o, folder, name)
    return o

# ── what is wrong with it ────────────────────────────────────────────────────
def _tree(V, T):
    from mathutils import Vector
    from mathutils.bvhtree import BVHTree
    return BVHTree.FromPolygons([Vector(q) for q in V], [tuple(map(int, t)) for t in T], all_triangles=True)
def behind(V, T, W, eyes, rays, seed=5, whole=None):
    """Rays at the gun: from points (eyes) or, without them, from all round. Where does one meet a face from behind, that is, see through the gun? {part: [share, places]}"""
    from mathutils import Vector
    N = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]]); N /= np.maximum(np.linalg.norm(N, axis=1), 1e-15)[:, None]; tree = _tree(V, T); rng = np.random.default_rng(seed); lo, hi = V.min(0) - .01, V.max(0) + .01; bad = {}; hits = 0
    C_ = rng.uniform(lo, hi, (rays, 3)); D = rng.normal(size=(rays, 3)); D /= np.linalg.norm(D, axis=1)[:, None]
    for i in range(rays):
        if eyes is None: d = D[i]; s = C_[i] - d * 9
        else: s = np.asarray(eyes[i % len(eyes)]); d = C_[i] - s; d = d / np.linalg.norm(d)
        q, _, f, _ = tree.ray_cast(Vector(s), Vector(d))
        if q is None: continue
        hits += 1
        if N[f] @ d > 1e-4: bad.setdefault(W[f], []).append(np.round(q, 3).tolist())
    return hits, bad
def flicker(V, T, W, tol=2.5e-4):
    """Faces that lie in one another and look the same way."""
    from mathutils import Vector
    P = V[T]; N = np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]); L = np.linalg.norm(N, axis=1); N /= np.maximum(L, 1e-15)[:, None]; tree = _tree(V, T); bad = {}; key = [set(map(tuple, np.round(p, 4))) for p in P]
    E = np.linalg.norm(P - np.roll(P, 1, 1), axis=2).max(1)
    for i in np.flatnonzero((L > 4e-6) & (L > .0015 * E)):                 # slivers lie beside their neighbours, not in them
        for w in ((1/3, 1/3, 1/3), (.6, .2, .2), (.2, .6, .2), (.2, .2, .6)):
            q = np.asarray(w) @ P[i]; hit = False
            for _, n, j, d in tree.find_nearest_range(Vector(q), tol):
                if j != i and N[j] @ N[i] > .999 and len(key[i] & key[j]) < 2 and L[j] > 4e-6: hit = True; break
            if hit: bad.setdefault(' / '.join(sorted({W[i], W[j]})), []).append((round(L[i] / 2, 6), np.round(q, 3).tolist())); break
    return bad
def check(folder, name, rays=60000, most=9000, least=60):
    """Reads <Name>.glb and gun.json and says what is wrong. Gives back a list of faults (lines that begin with !)."""
    import bpy, studio_bl as st, firstperson as fp, ctypes
    from fast import C
    d = open(os.path.join(folder, name + '.glb'), 'rb').read(); j = json.loads(d[20:20 + struct.unpack('<I', d[12:16])[0]]); about = json.load(open(os.path.join(folder, 'gun.json'))); bad = []; say = lambda *a: print(*a, flush=True)
    def fault(t): bad.append(t); say('!', t)
    t0 = time.time(); st.reset(2); objs = read(folder, name, False); V, T, W, U, piece, home = [], [], [], [], [], []; n = 0; z = np.load(os.path.join(folder, 'work', 'parts.npz')) if os.path.exists(os.path.join(folder, 'work', 'parts.npz')) else {}; per = {}
    from mathutils.kdtree import KDTree
    for o in objs:
        me = o.data; me.calc_loop_triangles(); v = np.array([o.matrix_world @ q.co for q in me.vertices]); t = np.array([q.vertices for q in me.loop_triangles]); lp = np.array([q.loops for q in me.loop_triangles]); uv = np.empty(len(me.loops) * 2, np.float32); me.uv_layers[0].data.foreach_get('uv', uv); U.append(uv.reshape(-1, 2)[lp]); V.append(v); T.append(t + n); n += len(v); per[o.name] = len(t); piece += [o.name] * len(t); nm = o.name.split('.')[0]
        if f'{nm}_at' in z:
            a, b = z[f'{nm}_at'], z[f'{nm}_name']; kd = KDTree(len(a)); [kd.insert(p, i) for i, p in enumerate(a)]; kd.balance(); f_ = [kd.find(c)[1] for c in v[t].mean(1)]; W += [f'{nm}.{b[i]}' for i in f_]; home += [int(z[f'{nm}_isl'][i]) for i in f_]
        else: W += [nm] * len(t); home += [-1 - n - i for i in range(len(t))]
    V, T, U = np.concatenate(V), np.concatenate(T), np.concatenate(U); P = V[T]; piece = np.array(piece); W = np.array(W); total = sum(per.values()); lo, hi = V.min(0), V.max(0); long = float((hi - lo).max()); k = fp.scale(about.get('class', 'Rifle'), long)
    say(f'{name}: {total} triangles {per}; x {lo[0]:.3f} to {hi[0]:.3f}, y {lo[1]:.3f} to {hi[1]:.3f} (muzzle), z {lo[2]:.3f} to {hi[2]:.3f} (top); {long:.2f} studs long, the game draws it at {k:.2f}')
    if total > most: fault(f'{total} triangles, {most} are allowed')
    if total != about['triangles']: say(f"  gun.json says {about['triangles']} triangles, the file has {total}: faces without an area were dropped")
    # names, places, material
    for q in j['nodes']:
        if 'rotation' in q or 'scale' in q: fault(f"{q['name']} is turned or scaled")
    [fault(f'"{q}" is not one of the names') for q in per if q not in NAMES]; len(per) > 9 and fault(f'{len(per)} pieces, nine are allowed'); [fault(f'{q} is in one file only') for q in set(per) ^ set(about['pieces'])]; len(j.get('materials', [])) != 1 and fault(f"{len(j.get('materials', []))} materials"); [fault(f'point {q} is missing') for q in ('Grip', 'Muzzle', 'Sight', 'Support') if q not in about['points']]
    im = [q.get('name') for q in j.get('images', [])]; len(im) not in (3, 4) and fault(f'pictures {im}')                       # metalness and roughness travel as one picture inside a GLB
    for m in ('color', 'metalness', 'roughness', 'normal'):
        f = os.path.join(folder, f'{name}_{m}.png'); s = struct.unpack('>II', open(f, 'rb').read(24)[16:]) if os.path.exists(f) else None; s != (1024, 1024) and fault(f'picture {m}: {s}')
    # holes
    eyes = [fp.eye(about.get('class', 'Rifle'), k, about['points']['Sight'], a) for a in (False, True)]; put = {n_: fp.moved(q, 1.0) for n_, q in about['pieces'].items()}; V2 = V.copy()
    for n_, M in put.items(): i = np.unique(T[piece == n_]); V2[i] = V[i] @ M[:3, :3].T + M[:3, 3]
    def told(what, r, share):
        h, b = r; n_ = sum(map(len, b.values())); say(f'{what}: {n_} of {h} rays meet a face from behind')
        for q, a in sorted(b.items(), key=lambda q: -len(q[1]))[:6]: (fault if len(a) / h > share else say)(f'  {what}, one looks through {q}: {len(a) / h:.2%}, e.g. at {a[0]} {a[len(a) // 2]}')
    told('first person', behind(V, T, W, eyes, rays // 2), 1e-4); told('from outside', behind(V, T, W, None, rays), 2e-4)
    if any(np.abs(M - np.eye(4)).max() > 1e-9 for M in put.values()): told('first person, all moved', behind(V2, T, W, eyes, rays // 2), 3e-4); told('outside, all moved', behind(V2, T, W, None, rays // 2), 5e-4)
    for n_ in per: i = piece == n_; h, b = behind(V[np.unique(T[i])], np.searchsorted(np.unique(T[i]), T[i]), W[i], None, max(3000, rays // 12)); m_ = sum(map(len, b.values())); m_ / max(h, 1) > .004 and say(f"  {n_} by itself is open: {m_ / h:.1%} of the rays, most at {max(b, key=lambda q: len(b[q]))} {max(b.values(), key=len)[0]}")
    for q, a in sorted(flicker(V, T, W).items(), key=lambda q: -sum(c[0] for c in q[1]))[:8]: s = sum(c[0] for c in a); (fault if s > 2e-4 else say)(f'  faces lie in one another: {q}, {len(a)} triangles, {s:.5f} square studs, e.g. at {a[0][1]}')
    # the unwrap
    R = 1024; uv = U.reshape(-1, 2); key, key2 = (np.unique(np.floor(uv * 32768 + q).astype(np.int64), axis=0, return_inverse=True)[1].ravel() for q in (0, .5)); lab = np.arange(key.max() + 1); K3 = key.reshape(-1, 3)           # two grids, so that a corner on the border of one is not taken for two
    while True:
        m = lab[K3].min(1); new = lab.copy(); [np.minimum.at(new, K3[:, i], m) for i in range(3)]; m = np.full(key2.max() + 1, len(new)); np.minimum.at(m, key2, new[key]); np.minimum.at(new, key, m[key2]); new = new[new]
        if (new == lab).all(): break
        lab = new
    isl = np.unique(lab[K3[:, 0]], return_inverse=True)[1].ravel() + 1; tr = np.zeros((len(T), 3, 10), np.float32); tr[:, :, 8:] = U; tr = np.ascontiguousarray(tr.reshape(-1, 30)); idn = np.ascontiguousarray(isl.astype(np.int32)); img = np.zeros((R, R, 14), np.float32); L = np.zeros((R, R), np.int32); ptr = lambda a: a.ctypes.data_as(ctypes.c_void_p); C.raster(ptr(tr), ptr(idn), len(tr), R, R, ptr(img), ptr(L)); near = {}
    for dy in range(0, 7):
        for dx in range(-6, 7):
            if (dy == 0 and dx <= 0) or dx * dx + dy * dy >= 36: continue
            a = L[:R - dy, max(0, -dx):R - max(0, dx)]; b = L[dy:, max(0, dx):R - max(0, -dx)]; h = (a > 0) & (b > 0) & (a != b)
            if h.any():
                for p, q in np.unique(np.stack([a[h], b[h]], 1), axis=0): w = (min(p, q), max(p, q)); near[w] = min(near.get(w, 99), math.hypot(dx, dy))
    home = np.array(home); own = lambda i: W[np.flatnonzero(isl == i)[0]]; near = {q: w for q, w in near.items() if not set(home[isl == q[0]]) & set(home[isl == q[1]])}; near and fault(f'{len(near)} pairs of islands closer than 6 texels: ' + ', '.join(f'{own(a)} and {own(b)} {q:.1f}' for (a, b), q in sorted(near.items(), key=lambda q: q[1])[:5]))
    if uv.min() < 0 or uv.max() > 1: fault('the unwrap leaves the square')
    au = np.abs(np.cross(np.c_[U[:, 1] - U[:, 0], np.zeros(len(U))], np.c_[U[:, 2] - U[:, 0], np.zeros(len(U))])[:, 2]) / 2; a3 = np.linalg.norm(np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]), axis=1) / 2; den = np.sqrt(au / np.maximum(a3, 1e-12)) * R; once = np.unique(np.sort(np.round(U * 65536).astype(np.int64).reshape(-1, 3, 2) @ [70000, 1], axis=1), axis=0, return_index=True)[1]; used = (L > 0).mean(); over = au[once].sum() / max(used, 1e-9); say(f'unwrap: {isl.max()} islands, {used:.0%} of the square is gun'); over > 1.12 and fault(f'islands lie on one another ({over:.2f} times the room they take)')
    med = lambda i: float(np.sort(den[i])[np.searchsorted(np.cumsum(a3[i][np.argsort(den[i])]), a3[i].sum() / 2)]); say('texels a stud:', {n_: round(med(piece == n_)) for n_ in per}); say('  in first person a texel is', f'{771 * k / med(np.ones(len(T), bool)) / np.linalg.norm(fp.POSE[about.get("class", "Rifle")][0]):.1f}', 'pixels wide on a computer, at the grip')
    for q in sorted(set(W)):
        i = W == q; low = i & (den < least) & (a3 > 1e-7)
        if a3[low].sum() > .15 * a3[i].sum(): say(f'  under {least} texels a stud: {q}, {a3[low].sum() / a3[i].sum():.0%} of it, {med(i):.0f} in the middle')
    # the lights
    L_ = about.get('lights', []); 5 <= len(L_) <= 10 or fault(f'{len(L_)} lights, the brief wants 5 to 10'); at = np.array([q['at'] for q in L_]).reshape(-1, 3); tree = _tree(V, T)
    for i, q in enumerate(L_):
        if min(q['size']) * k < .018: fault(f"light {i} is {min(q['size']) * k:.4f} wide in the hand, .018 is the least")
        o_ = [np.linalg.norm(at[i] - at[m]) * k for m in range(i)]; o_ and min(o_) < .030 and fault(f'light {i} stands {min(o_):.4f} from light {int(np.argmin(o_))}, .030 is the least')
        r = tree.find_nearest(at[i])[3]; r is not None and r > .02 and fault(f'light {i} hangs in the air, {r:.3f} from the gun')
    say(f'checked in {time.time() - t0:.0f} s: ' + (f'{len(bad)} faults' if bad else 'nothing wrong')); return bad

# ── pictures ─────────────────────────────────────────────────────────────────
def shoot(folder, name, cams=('hero',), size=(960, 540), samples=32, own=None, moves=None, out=None, looks_like_hand=()):
    """Studio pictures of the finished file into pics/. The gun is put on the stage as large as the Sawn-Off, so the studio's cameras fit; own: {name: (eye, looks at, focal length)} in the gun's studs. moves: {piece: 0..1}."""
    import bpy, studio_bl as st, shape as sh, firstperson as fp
    from mathutils import Matrix
    st.reset(2); o = read(folder, name); about = json.load(open(os.path.join(folder, 'gun.json')))
    for q in o:
        t = (moves or {}).get(q.name, 0)
        if t: q.matrix_world = Matrix(fp.moved(about['pieces'][q.name], t).tolist()) @ q.matrix_world
    bpy.context.view_layer.update(); f = sh.stage(o); os.makedirs(os.path.join(folder, 'pics'), exist_ok=True); st.lights(True, f.floor); power = {q.name: q.data.energy for q in bpy.data.objects if q.type == 'LIGHT'}
    for c in cams:
        for q, e in power.items(): bpy.data.objects[q].data.energy = e * ({'ST_Key': .30, 'ST_Front': .25, 'ST_Rim': .75, 'ST_Fill': 1.7}[q] if c.partition('@')[0] == 'fp' or c in looks_like_hand else 1)       # from behind: the light comes over the shoulder, as a lamp does, and not into one's eyes
        sh.shots(out or os.path.join(folder, 'pics', 's'), [c], size, samples, own, f)
def clay(shape, looks, folder, cams=('hero', 'fp'), size=(960, 540), samples=24, own=None):
    """The shape in its materials' plain colours into work/clay_*.png, not unwrapped: some seconds."""
    import bpy, studio_bl as st, shape as sh, surface as su
    st.reset(2); shape(); sh.count()
    for o in sh.NOW.objs.values(): o.met = o.uv
    objs = sh.to_blender(); st.report(); sh.clay(objs, su.flat_colours(looks)); f = sh.stage(objs); sh.shots(os.path.join(folder, 'work', 'clay'), cams, size, samples, own, f, f.floor)
def sheet(folder, out=None, names=None, wide=3, cell=640): subprocess.check_call([PIL_PYTHON, '-I', os.path.join(HERE, 'contact.py'), folder, out or os.path.join(folder, 'pics', 'sheet.png'), str(wide), str(cell), *(names or [])])

def main(path, shape, looks, points, hands=(((0, 0, 0), .19),), alone=(), cams=None, name=None, tries=240, most=9000):
    """What build.py ends with. name: as in sh.begin()."""
    folder = os.path.dirname(os.path.abspath(path)); a = [q for q in sys.argv[1:] if '=' not in q]; opt = dict(q.split('=', 1) for q in sys.argv[1:] if '=' in q); what = a[0] if a else 'all'; wh = lambda s: tuple(int(q) for q in s.split('x')); size = wh(opt.get('size', '960x540')); smp = int(opt.get('samples', 32)); names = a[1].split(',') if len(a) > 1 else ['hero']; mv = {q.split(':')[0]: float(q.split(':')[1]) for q in opt['moves'].split(',')} if 'moves' in opt else None
    if name is None:
        import studio_bl as st, shape as sh
        if what in ('check', 'shoot', 'hands', 'sheet'): name = json.load(open(os.path.join(folder, 'gun.json')))['name']
    if what in ('all', 'paint'):
        make(shape, looks, points, hands, alone, int(opt.get('tries', tries)), ss=int(opt.get('ss', 2)), most=most); import shape as sh; what == 'all' and check(folder, sh.NOW.name, most=most)
    elif what == 'clay': clay(shape, looks, folder, names, size, smp, cams)
    elif what == 'check': return check(folder, name, most=most)
    elif what == 'shoot': shoot(folder, name, names, size, smp, cams, mv)
    elif what == 'hands':
        import firstperson as fp
        s = fp.Scene(folder, name); how = a[1] if len(a) > 1 else 'hip'; size = fp.SIZES.get(a[2]) or wh(a[2]) if len(a) > 2 else (1920, 1080)
        for h in (('hip', 'aim') if how == 'both' else (how,)): s.draw(opt.get('out') or os.path.join(folder, 'pics', f'fp_{h}_{size[0]}.png'), size, h == 'aim', int(opt['lit']) if 'lit' in opt else None, mv, smp, crop=tuple(float(q) for q in opt['crop'].split(':')) if 'crop' in opt else None, bigger=int(opt.get('bigger', 1)))
    elif what == 'sheet': sheet(folder)
