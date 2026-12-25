"""Pictures of the set. python view.py raw|final out.png eye=x,y,z look=x,y,z [fov=34] [size=1280x720] [samples=40] [only=GS_Top,..] [open=1.95] [gun] [rounds=7] [dividers=3] [light=lamp|torch|soft] [legs] ; stations: home slot flat board
raw: the shapes with their own materials, before anything is baked. final: the finished files."""
import json, math, os, sys; H = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [H, os.path.join(H, 'tool')]
import bpy, numpy as np, bake
from mathutils import Matrix, Vector
S = os.path.join(H, '..', '..', '..'); BV = lambda p: Vector((p[0], -p[2], p[1])); OWN = ('GS_DrawerFront', 'GS_DrawerBox', 'GS_Divider', 'GS_Round')
def lamp(kind, at, watt, col, to=None, size=.1, spot=1.6, blend=.5):
    l = bpy.data.lights.new('l', kind); l.energy = watt; l.color = col; l.shadow_soft_size = size
    if kind == 'SPOT': l.spot_size = spot; l.spot_blend = blend
    o = bpy.data.objects.new('l', l); o.location = BV(at); bpy.context.scene.collection.objects.link(o)
    if to: o.rotation_euler = (BV(to) - BV(at)).to_track_quat('-Z', 'Y').to_euler()
def station(n, aspect=16 / 9):
    f = 1.2; w, h = 1920, 1920 / aspect; pw = 300; free = (8 * f, w - (pw + 40) * f, 54 * f, h - 14 * f); seen, pitch = {'home': ((-.35, 7.7, -2.75, 2.45), 58), 'slot': ((-.35, 8.1, -1.35, 4.75), 60), 'flat': ((-.35, 7.7, -3.2, 1.5), 46)}[n]; p = math.radians(pitch); px = min((free[1] - free[0]) / seen[1], (free[3] - free[2]) / ((seen[3] - seen[2]) * math.sin(p) + (.5 if n == 'home' else 1.4 if n == 'flat' else .15))); far = h / 2 / math.tan(math.radians(17)) / px
    d = np.array((0, math.sin(p), math.cos(p))); up = np.array((0, math.cos(p), -math.sin(p))); mid = np.array((seen[0], 0, (seen[2] + seen[3]) / 2)); sx, sy = (free[0] + free[1]) / 2 - w / 2, (free[2] + free[3]) / 2 - h / 2
    if n == 'flat': mid = mid + np.array((0, .75, 0))
    eye = mid + d * far - np.array((1, 0, 0)) * sx / px + up * sy / px; return eye, eye - d
def main(argv):
    words = [a for a in argv if '=' not in a]; o = dict(a.split('=', 1) for a in argv if '=' in a); mode, out = words[0], words[1]; vec = lambda k, d: tuple(float(x) for x in o[k].split(',')) if k in o else d; bake.begin(int(o.get('threads', 2))); only = set(o['only'].split(',')) if 'only' in o else None; got = {}
    if mode == 'raw':
        import bench
        for n, f in bench.ALL.items():
            if n == '_trim' or (only and n not in only and not (n == 'GS_BoardTools' and 'GS_Board' in only)) or (n == 'GS_Legs' and 'legs' not in words): continue
            got[n] = f()['objects']
    else:
        m = bake.material(os.path.join(H, 'final'), 'BENCH1')
        for q in bake.read(os.path.join(H, 'final', 'BENCH1.glb')):
            n = q.name.split('.')[0]
            if (only and n not in only) or (n == 'GS_Legs' and 'legs' not in words): bpy.data.objects.remove(q); continue
            q.data.materials.clear(); q.data.materials.append(m); got[n] = [q]
    def put(n, places):
        if n not in got: return
        src = got[n]; base = [q.matrix_world.copy() for q in src]
        for i, M in enumerate(places):
            for q, b in zip(src, base):
                p = q if i == 0 else q.copy()
                if i: bpy.context.scene.collection.objects.link(p)
                p.matrix_world = M @ b
        if not places:
            for q in src: bpy.data.objects.remove(q)
    if 'own' not in words:
        op = float(o.get('open', 0)); T = lambda *p: Matrix.Translation(BV(p)); D = T(-.35, -.36, 2.44 + op); put('GS_DrawerFront', [D]); put('GS_DrawerBox', [D]); k = int(o.get('dividers', 3)) if op else 0; put('GS_Divider', [T(-.35 - 3.89 + 7.78 * (i + 1) / (k + 1), -.36 - .215, 2.44 + op - .98) for i in range(k)]); put('GS_Round', [T(-3.55 + (i % 10) * .3, .07, 1.76 + (i // 10) * .22) for i in range(int(o.get('rounds', 7)))])
    if 'gun' in words:
        g = os.path.join(S, 'blender', 'guns', 'M4A1', 'final'); m = bake.material(g, 'M4A1'); objs = bake.read(os.path.join(g, 'M4A1.glb')); J = json.load(open(os.path.join(g, 'gun.json')))
        A = {'Muzzle': (0, 0, -.36), 'Barrel': (0, 0, -.17), 'Guard': (0, 0, -.05), 'Stock': (0, 0, .34), 'Grip': (0, -.18, .04), 'Mag': (0, -.3, 0), 'Sight': (0, .26, 0), 'SightFront': (0, .14, -.05), 'Charge': (0, 0, .08)}; V = np.concatenate([np.array([q.matrix_world @ v.co for v in q.data.vertices]) for q in objs]); G = np.stack([V[:, 0], V[:, 2], -V[:, 1]], 1); lo, hi = G.min(0), G.max(0); L = hi[2] - lo[2]; k = min(max(3.35 + .57 * (L - 1.2), 3.3), 7) / L; mid = (lo + hi) / 2; h = .05 + hi[0] * k
        for q in objs:
            n = q.name.split('.')[0].split('_')[-1]; a = np.array(A.get(n, (0, 0, 0)), float); q.data.materials.clear(); q.data.materials.append(m)
            # gun (x, y, z) -> bench: right (0,-1,0), up (0,0,-1), back (1,0,0); in Blender's axes through both turns
            R3 = np.array([[0, 0, 1], [-1, 0, 0], [0, -1, 0]], float); t = -R3 @ (mid * k) + R3 @ (a * k) + np.array((-.35, 0, .05)); t[1] = h; gb = np.array([[1, 0, 0], [0, 0, 1], [0, -1, 0]], float); M = np.eye(4); M[:3, :3] = gb.T @ (R3 * k) @ gb; M[:3, 3] = gb.T @ t; q.matrix_world = Matrix(M.tolist()) @ q.matrix_world
        print('gun', L, k, sorted(q.name for q in objs))
    li = o.get('light', 'lamp'); w = bpy.context.scene.world; w.use_nodes = True; bg = w.node_tree.nodes['Background']; bg.inputs[0].default_value = (.55, .6, .8, 1)
    if li == 'lamp': bg.inputs[1].default_value = .10; lamp('SPOT', (-.4, 5.3, .3), 1500, (1, .80, .60), (-.4, 0, .3), .12, 2.3, .6); lamp('POINT', (9, 5, 1), 140, (.5, .65, 1), None, .5); lamp('POINT', (0, 5, 7), 110, (1, .8, .6), None, 1.5)
    elif li == 'torch': bg.inputs[1].default_value = .05; e = vec('eye', (0, 1.5, 7)); lamp('SPOT', (e[0] + .4, e[1] - .3, e[2]), 1500, (1, .95, .86), vec('look', (0, -1.5, 0)), .05, 1.35, .8)
    else: bg.inputs[1].default_value = .55; lamp('POINT', (-4, 7, 5), 700, (1, .93, .84), None, 1.6); lamp('POINT', (6, 4, 5), 220, (.8, .9, 1), None, 1.6)
    if 'legs' in words: me = bpy.data.meshes.new('f'); me.from_pydata([(-20, -20, -3.25), (20, -20, -3.25), (20, 20, -3.25), (-20, 20, -3.25)], [], [(0, 1, 2, 3)]); q = bpy.data.objects.new('f', me); bpy.context.scene.collection.objects.link(q); mm = bpy.data.materials.new('f'); mm.diffuse_color = (.2, .2, .2, 1); mm.use_nodes = True; mm.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value = (.12, .11, .10, 1); me.materials.append(mm)
    sys.path.insert(0, os.path.join(S, 'film71', 'blend', 'tool')); import look; size = tuple(int(x) for x in o.get('size', '1280x720').split('x')); st = next((x for x in words if x in ('home', 'slot', 'flat')), None); e, l = station(st, size[0] / size[1]) if st else (vec('eye', (0, 8.2, 5.2)), vec('look', (0, 0, 0)))
    look.shoot(out, e, l, fov=float(o.get('fov', 34)), size=size, samples=int(o.get('samples', 40)), exposure=float(o.get('exposure', 0)))
if __name__ == '__main__': main(sys.argv[1:])
