"""view.py: pictures of the finished file. python view.py sheet|close A,B[,..] [wide=] [size=] [out=] [up=60] [warm=1] [samples=]"""
import sys, os, json, math
H = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, H); import smith
sys.path.insert(0, os.path.join(smith.S_, 'film71', 'blend', 'tool')); import bpy, numpy as np, bake
def true(P): return {k: tuple(1 / c for c in v) for k, v in P.STRETCH.items()}      # as the game will stretch them on a gun with a .2 x .5 magazine
def load(folder, name, only=None):
    m = bake.material(folder, name); out = []
    for o in bake.read(os.path.join(folder, name + '.glb')):
        k = o.name.split('.')[0]
        if only and k not in only: bpy.data.objects.remove(o); continue
        o.data.materials.clear(); o.data.materials.append(m); M = o.matrix_world.copy(); o.parent = None; o.data.transform(M); o.matrix_world.identity(); out.append(o)
    return out
def hang(objs, o, size):
    """As they hang from their nails: the eye in front of them, a little above."""
    from mathutils import Matrix
    gap = float(o.get('gap', .30)); n = len(objs); per = int(o.get('per', n)); drop = float(o.get('drop', .56))
    for i, q in enumerate(objs): q.matrix_world = Matrix.Translation(((i % per) * gap, 0, -(i // per) * drop)) @ Matrix.Rotation(math.radians(float(o.get('turn', 0))), 4, 'Z')
    rows = (n + per - 1) // per; c = np.array([(per - 1) * gap / 2, 0, float(o.get('mid', -.21)) - (rows - 1) * drop / 2]); m = bpy.data.materials.new('wood'); m.use_nodes = True; b = m.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value = (.085, .042, .02, 1); b.inputs['Roughness'].default_value = .7; bpy.ops.mesh.primitive_plane_add(size=12, location=(c[0], float(o.get('wall', .17)), c[2]), rotation=(math.pi / 2, 0, 0)); bpy.context.object.data.materials.append(m)
    s = bpy.data.materials.new('nail'); s.use_nodes = True; b = s.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value = (.4, .38, .35, 1); b.inputs['Metallic'].default_value = 1; b.inputs['Roughness'].default_value = .35
    for i in range(n if not o.get('bare') else 0): bpy.ops.mesh.primitive_cylinder_add(radius=.0045, depth=.22, location=((i % per) * gap, .06, -(i // per) * drop - .0095), rotation=(math.pi / 2, 0, 0)); bpy.context.object.data.materials.append(s)
    w = per * gap; h = rows * drop; r = max(w, h * size[0] / size[1]) / 2; up = math.radians(float(o.get('up', 12))); smith.light(c + (0, -.2, 0), r * 1.1, k=float(o.get('k', 1.1)))
    import bpy as _b
    from mathutils import Vector
    l = _b.data.lights.new('front', 'AREA'); l.size = r; l.energy = 26 * r * r; l.color = (1, .92, .82); q = _b.data.objects.new('front', l); q.location = c + np.array([-.6, -2.2, 1.2]) * r; q.rotation_euler = (Vector(c) - q.location).to_track_quat('-Z', 'Y').to_euler(); _b.context.scene.collection.objects.link(q)
    d = max(w / 2 / (size[0] / size[1]), h / 2) / math.tan(math.radians(12)) * float(o.get('far', 1.05)); smith.shoot(o.get('out', os.path.join(H, 'work', 'hang.png')), c + d * np.array([0, -math.cos(up), math.sin(up)]), c, 24, size, int(o.get('samples', 24)))
def main(P, folder, name):
    a = [q for q in sys.argv[1:] if '=' not in q]; o = dict(q.split('=', 1) for q in sys.argv[1:] if '=' in q); only = [('' if n.startswith(P.PRE) else P.PRE) + n for n in a[1].split(',')] if len(a) > 1 else None
    bake.begin(); s = bpy.context.scene; objs = load(folder, name, only); order = only or list(P.ALL); objs.sort(key=lambda q: order.index(q.name.split('.')[0])); wide = float(o.get('wide', 5)); size = tuple(int(x) for x in o.get('size', '1600x1000').split('x')); up = float(o.get('up', 60))
    if a and a[0] == 'hang': return hang(objs, o, size)
    w, d = smith.lie(objs, None, None, wide, scale=true(P)); smith.table((w, d)); c = np.array([w / 2, -d / 2, .05]); smith.light(c, max(w, d * size[0] / size[1]) / 2, k=float(o.get('k', 1.6))); r = math.radians(up); fov = 24; asp = size[0] / size[1]; dist = max(w / 2 / asp, d / 2 * math.sin(r)) / math.tan(math.radians(fov / 2)) * float(o.get('far', 1.1))
    smith.shoot(o.get('out', os.path.join(H, 'work', 'view.png')), c + dist * np.array([0, -math.cos(r), math.sin(r)]), c, fov, size, int(o.get('samples', 24)))
if __name__ == '__main__': import parts; main(parts, os.path.join(H, 'final'), 'PARTS1')
