"""firstperson.py: the picture that counts: a gun in the hands of the player, as the game draws it.

    python firstperson.py <folder> <Name> [hip|aim|both] [1920x1080] [samples] [lit=5] [moves=Slide:1,Hammer:.5] [crop=x0:y0:x1:y1] [out=path]
    fp.Scene(folder, 'Name').draw('pics/fp.png', size=(1920, 1080), aim=False, lit=5, moves={'Slide': 1})

The camera is 70 degrees high. The gun's class, length, points, lights and movements come from gun.json, its shape from <Name>.glb with the four pictures."""
import sys, os, math, json
HERE = os.path.dirname(os.path.abspath(__file__))
for _p in (os.path.join(HERE, '..'), HERE):
    if _p not in sys.path: sys.path.insert(0, _p)
import numpy as np
#            right, up, forward of the eye      tilt  aiming  long
POSE = dict(Pistol=((.70, -.62, -1.20), -4, .85, .95), SMG=((.80, -.70, -1.40), -3, 1.0, 1.55), Rifle=((.85, -.75, -1.60), -3, 1.1, 1.9), Marksman=((.88, -.78, -1.75), -2, .7, 2.15), Shotgun=((.90, -.80, -1.70), -2, 1.2, 2.0), LMG=((.92, -.86, -1.85), -3, 1.15, 2.3), Launcher=((1.05, -.55, -1.70), -8, 1.1, 2.6), Special=((.86, -.80, -1.45), -5, 1.05, 1.35))
SIZES = dict(computer=(1920, 1080), ipad=(1080, 810), phone=(844, 390))
def scale(klass, long):
    """What the game does to a gun's size: nothing, as long as it is less than 1.45 times off its class's length."""
    k = POSE[klass][3] / long; return k if max(k, 1 / k) > 1.45 else 1.0
def _turn(axis, deg):
    a = np.asarray(axis, float); a = a / np.linalg.norm(a); t = math.radians(deg); K = np.array([[0, -a[2], a[1]], [a[2], 0, -a[0]], [-a[1], a[0], 0]]); return np.eye(3) + math.sin(t) * K + (1 - math.cos(t)) * K @ K
def moved(piece, part=1.0):
    """The 4 x 4 of a piece of gun.json that has gone part of its way (0 rest, 1 all of it), in Blender's axes."""
    M = np.eye(4); c = np.array(piece.get('from', (0, 0, 0)), float)
    if 'slides' in piece: d = np.array(piece['slides'], float); M[:3, 3] = d / np.linalg.norm(d) * piece['far'] * part
    if 'turns' in piece: R = _turn(piece['turns'], piece['degrees'] * part); M[:3, :3] = R; M[:3, 3] += c - R @ c
    return M
def view(klass, k, sight, aim=False, hip=None, tilt=None):
    """Gun (Blender's axes, its own studs) -> eye (x right, y up, z back), 4 x 4."""
    A = np.array([[1, 0, 0], [0, 0, 1], [0, -1, 0]], float); h, t, d, _ = POSE[klass]; h = np.array(hip or h, float); t = t if tilt is None else tilt; M = np.eye(4)
    if aim: M[:3, :3] = A * k; M[:3, 3] = np.array([0, 0, -d]) - A @ np.array(sight, float) * k
    else: M[:3, :3] = _turn((0, 0, 1), t) @ A * k; M[:3, 3] = h
    return M
def eye(klass, k, sight, aim=False):
    """Where the player's eye is, in the gun's own studs."""
    return (np.linalg.inv(view(klass, k, sight, aim)) @ [0, 0, 0, 1])[:3]

class Scene:
    def __init__(s, folder, name, glb=None, about=None, k=None, hip=None, tilt=None, keep_materials=False):
        """glb, about (a dict like gun.json), k, hip, tilt: to show something that has no gun.json, or in another pose."""
        import bpy; from mathutils import Matrix, Vector
        s.folder = os.path.abspath(folder); s.about = about or json.load(open(os.path.join(folder, 'gun.json'))); s.klass = s.about.get('class', 'Rifle'); s.C = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1))); C = s.C          # eye x, y, z -> the scene's x, -z, y
        bpy.ops.wm.read_factory_settings(use_empty=True); sc = s.sc = bpy.context.scene; sc.render.engine = 'CYCLES'; sc.cycles.device = 'CPU'; sc.cycles.use_denoising = True; sc.render.threads_mode = 'FIXED'; sc.render.threads = 2; sc.view_settings.view_transform = 'AgX'
        bpy.ops.import_scene.gltf(filepath=glb or os.path.join(folder, name + '.glb')); s.gun = {o.name: o for o in sc.objects if o.type == 'MESH'}; bpy.context.view_layer.update(); s.base = {n: o.matrix_world.copy() for n, o in s.gun.items()}
        p = np.array([m @ Vector(c) for n, m in s.base.items() for c in s.gun[n].bound_box]); s.long = float((p.max(0) - p.min(0)).max()); s.k = k or scale(s.klass, s.long); s.hip, s.tilt = hip, tilt
        if not keep_materials and os.path.exists(os.path.join(folder, name + '_color.png')): import surface; surface.material(list(s.gun.values()), s.folder, name)
        wd = bpy.data.worlds.new('W'); sc.world = wd; wd.use_nodes = True; wd.node_tree.nodes['Background'].inputs[0].default_value = (.085, .10, .13, 1); wd.node_tree.nodes['Background'].inputs[1].default_value = .9
        def lamp(at, e, size, col): l = bpy.data.lights.new('L', 'AREA'); l.energy = e; l.size = size; l.color = col; o = bpy.data.objects.new('L', l); o.location = C @ Vector(at); o.rotation_euler = (C @ Vector((.6, -.6, -1.8)) - o.location).to_track_quat('-Z', 'Y').to_euler(); sc.collection.objects.link(o)
        lamp((-2.5, 2.6, .8), 130, 1.6, (1, .95, .88)); lamp((3, 1.5, -4), 90, 2, (.75, .85, 1)); lamp((0, 2.5, -5), 60, 2, (1, .8, .6))
        cam = bpy.data.cameras.new('C'); cam.sensor_fit = 'VERTICAL'; cam.angle_y = math.radians(70); cam.clip_start = .01; co = bpy.data.objects.new('C', cam); co.matrix_world = Matrix.Rotation(math.pi / 2, 4, 'X'); sc.collection.objects.link(co); sc.camera = co
        def mat(n, c, r=.6, m=0): q = bpy.data.materials.new(n); q.use_nodes = True; b = q.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value = (*c, 1); b.inputs['Roughness'].default_value = r; b.inputs['Metallic'].default_value = m; return q
        s.mat = mat; skin, sleeve = mat('skin', (.56, .34, .22)), mat('sleeve', (.09, .10, .12), .9)
        def wall(pts, c): me = bpy.data.meshes.new('W'); me.from_pydata([C @ Vector(v) for v in pts], [], [(0, 1, 2, 3)]); o = bpy.data.objects.new('W', me); o.data.materials.append(mat('wall', c, .85)); sc.collection.objects.link(o)
        wall(((-40, -4, 5), (40, -4, 5), (40, -4, -60), (-40, -4, -60)), (.055, .058, .055)); wall(((-14, -4, -24), (14, -4, -24), (14, 9, -24), (-14, 9, -24)), (.15, .13, .11)); wall(((-14, -4, 6), (-14, -4, -24), (-14, 9, -24), (-14, 9, 6)), (.10, .10, .11)); wall(((14, -4, 6), (14, -4, -24), (14, 9, -24), (14, 9, 6)), (.10, .10, .11))
        def bulb(at, e, col): l = bpy.data.lights.new('B', 'POINT'); l.energy = e; l.shadow_soft_size = .5; l.color = col; o = bpy.data.objects.new('B', l); o.location = C @ Vector(at); sc.collection.objects.link(o)
        bulb((-5, 6, -19), 1500, (1, .72, .42)); bulb((7, 6, -10), 700, (.55, .70, 1))
        def box(size, m, bev=.03):
            bpy.ops.mesh.primitive_cube_add(size=1); o = bpy.context.object; o.scale = (size[0], size[2], size[1]); bpy.ops.object.transform_apply(scale=True); q = o.modifiers.new('b', 'BEVEL'); q.width = bev; q.segments = 3; o.data.materials.append(m); return o
        def lie(centre, run): z = -Vector(run).normalized(); up = Vector((0, 1, 0)); x = up.cross(-z).normalized(); y = (-z).cross(x); return Matrix.Translation(centre) @ Matrix(((x[0], y[0], -z[0], 0), (x[1], y[1], -z[1], 0), (x[2], y[2], -z[2], 0), (0, 0, 0, 1)))
        A = .24 * abs((hip or POSE[s.klass][0])[2]); s.across = A
        def arm(at, run):
            r = Vector(run).normalized(); hand = box((A, A * .92, A * .95), skin, .05); fore = box((A * .98, A * .98, 2.2), sleeve, .05); at = Vector(at); return [(hand, lie(at, run)), (fore, lie(at + r * (1.1 + A * .42), run))]
        x, y, z = s.about['points']['Support']; s.arms = arm((0, 0, 0), (.42, -.34, 1)) + ([] if s.klass == 'Pistol' else arm((x * s.k, z * s.k, -y * s.k), (-.58, -.30, 1))); s.glow = []
    def draw(s, out, size=(1920, 1080), aim=False, lit=None, moves=None, samples=32, hands=True, crop=None, colour=(1.0, .50, .13), strength=2.2, bigger=1):
        """lit: how many lights still burn (the first of gun.json goes dark first), or a list of which. moves: {piece: 0..1}, or {piece: a 4 x 4 in the gun's own axes}. crop: (x0, y0, x1, y1), parts of the picture from the lower left; bigger: draws it that many times as fine."""
        import bpy; from mathutils import Matrix, Vector
        sc = s.sc; V = Matrix(view(s.klass, s.k, s.about['points']['Sight'], aim, s.hip, s.tilt).tolist()); way = {}
        for n, o in s.gun.items():
            t = (moves or {}).get(n, 0); M = Matrix(np.asarray(moved(s.about['pieces'][n], t) if np.isscalar(t) and t else np.eye(4) if np.isscalar(t) else t).tolist()); way[n] = M; o.matrix_world = s.C @ V @ M @ s.base[n]
        R = V.to_3x3().normalized(); at = V.to_translation(); G = Matrix.Translation(at) @ (R @ Matrix(((1, 0, 0), (0, 0, -1), (0, 1, 0)))).to_4x4()                       # the gun's frame in the game's own axes, without its scale
        for o, m in s.arms: o.hide_render = not hands; o.matrix_world = s.C @ G @ m @ s.C.inverted()
        for o in s.glow: bpy.data.objects.remove(o)
        s.glow = []; L = s.about.get('lights', []); which = range(len(L) - lit, len(L)) if isinstance(lit, int) else lit or []
        for i in which:
            q = L[i]; n, a = Vector(q['faces']), Vector(q['along']); b = n.cross(a); bpy.ops.mesh.primitive_uv_sphere_add(segments=20, ring_count=12, radius=.5); o = bpy.context.object; bpy.ops.object.shade_smooth(); l, w = q['size']; F = Matrix(((a[0], b[0], n[0], q['at'][0]), (a[1], b[1], n[1], q['at'][1]), (a[2], b[2], n[2], q['at'][2]), (0, 0, 0, 1)))
            m = bpy.data.materials.new('Neon'); m.use_nodes = True; bs = m.node_tree.nodes['Principled BSDF']; bs.inputs['Base Color'].default_value = (0, 0, 0, 1); bs.inputs['Emission Color'].default_value = (*colour, 1); bs.inputs['Emission Strength'].default_value = strength; o.data.materials.append(m); o.matrix_world = s.C @ V @ way.get(q.get('piece'), Matrix.Identity(4)) @ F @ Matrix.Diagonal((l * 1.06, w * 1.06, w * 1.02, 1)); s.glow.append(o)
        sc.render.resolution_x, sc.render.resolution_y = size; sc.render.resolution_percentage = 100 * bigger; sc.cycles.samples = samples; r = sc.render; r.use_border = r.use_crop_to_border = bool(crop)
        if crop: r.border_min_x, r.border_min_y, r.border_max_x, r.border_max_y = crop
        os.makedirs(os.path.dirname(os.path.abspath(out)), exist_ok=True); sc.render.image_settings.file_format = 'PNG'; sc.render.filepath = os.path.abspath(out); bpy.ops.render.render(write_still=True); print('drawn', out, f'scale {s.k:.3f}, {s.long:.2f} studs long', flush=True); return out

if __name__ == '__main__':
    a = [q for q in sys.argv[1:] if '=' not in q]; opt = dict(q.split('=', 1) for q in sys.argv[1:] if '=' in q); folder, name = a[:2]; how, size, smp = (a[2:] + ['hip', '1920x1080', '32'][len(a) - 2:])[:3]; S_ = Scene(folder, name); size = SIZES.get(size) or tuple(int(q) for q in size.split('x'))
    kw = dict(size=size, samples=int(smp), lit=int(opt['lit']) if 'lit' in opt else None, moves={q.split(':')[0]: float(q.split(':')[1]) for q in opt['moves'].split(',')} if 'moves' in opt else None, crop=tuple(float(q) for q in opt['crop'].split(':')) if 'crop' in opt else None, bigger=int(opt.get('bigger', 1)))
    for h in (('hip', 'aim') if how == 'both' else (how,)): S_.draw(opt.get('out') or os.path.join(folder, 'pics', f'fp_{h}_{size[0]}.png'), aim=h == 'aim', **kw)
