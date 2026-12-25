"""Quick look at pieces before they are baked, with their own node materials: view.py out.png Name[,Name] [turn=20] [up=35] [size=640x480] [samples=16] [near=1] [clay] [bench]"""
import sys, os, math, time; H = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [H]
import bpy, numpy as np, bake; from mathutils import Vector; import stuff
import importlib
def make(name):
    import pieces; return pieces.make(name)
B = lambda p: Vector((p[0], -p[2], p[1]))
def lamp(at, watt, col, to, size, kind='AREA'):
    l = bpy.data.lights.new('l', kind); l.energy = watt; l.color = col
    if kind == 'AREA': l.size = size
    else: l.shadow_soft_size = size
    o = bpy.data.objects.new('l', l); o.location = B(at); bpy.context.scene.collection.objects.link(o); o.rotation_euler = (B(to) - B(at)).to_track_quat('-Z', 'Y').to_euler(); return o
def flatmat(name, c, r=.7):
    m = bpy.data.materials.new(name); m.use_nodes = True; b = next(n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED'); b.inputs['Base Color'].default_value = (*stuff.lin(*c), 1); b.inputs['Roughness'].default_value = r; return m
def cam(eye, look, fov): c = bpy.data.cameras.new('c'); c.sensor_fit = 'VERTICAL'; c.angle = math.radians(fov); c.clip_start = .02; o = bpy.data.objects.new('c', c); bpy.context.scene.collection.objects.link(o); o.location = B(eye); o.rotation_euler = (B(look) - B(eye)).to_track_quat('-Z', 'Y').to_euler(); bpy.context.scene.camera = o
def render(out, size, samples, exposure=0.):
    s = bpy.context.scene; s.render.engine = 'CYCLES'; s.cycles.device = 'CPU'; s.render.threads_mode = 'FIXED'; s.render.threads = 2; s.render.resolution_x, s.render.resolution_y = size; s.cycles.samples = samples; s.cycles.max_bounces = 4; s.cycles.use_denoising = True; s.cycles.denoiser = 'OPENIMAGEDENOISE'; s.view_settings.view_transform = 'Khronos PBR Neutral'; s.view_settings.exposure = exposure; s.render.filepath = os.path.abspath(out); s.render.image_settings.file_format = 'PNG'; t = time.time(); bpy.ops.render.render(write_still=True); print(out, '%.0f s' % (time.time() - t))
def studio(objs, turn, up, near, size, samples, out, fov=26):
    bpy.context.view_layer.update(); P = np.concatenate([np.array([o.matrix_world @ Vector(c) for c in o.bound_box]) for o in objs]); g = lambda v: np.array((v[0], v[2], -v[1])); lo, hi = P.min(0), P.max(0); c, r = g((lo + hi) / 2), np.linalg.norm(hi - lo) / 2
    me = bpy.data.meshes.new('floor'); y = lo[2] - .002; me.from_pydata([(-60, -60, y), (60, -60, y), (60, 60, y), (-60, 60, y)], [], [(0, 1, 2, 3)]); me.materials.append(flatmat('floor', (122, 106, 90))); o = bpy.data.objects.new('floor', me); bpy.context.scene.collection.objects.link(o)
    w = bpy.context.scene.world; w.use_nodes = True; w.node_tree.nodes['Background'].inputs[0].default_value = (.5, .5, .54, 1); w.node_tree.nodes['Background'].inputs[1].default_value = .4
    a, e = math.radians(turn), math.radians(up); v = np.array([math.sin(a) * math.cos(e), math.sin(e), math.cos(a) * math.cos(e)]); sd = np.array([math.cos(a), 0, -math.sin(a)]); f = np.cross(sd, (0, 1, 0)) * -1; f = np.array([math.sin(a), 0, math.cos(a)])
    lamp(c + r * (-2.0 * sd + 2.6 * np.array((0, 1, 0)) + 1.5 * f), 100 * r * r, (1, .93, .84), c, r * 2); lamp(c + r * (2.6 * sd + 1.2 * np.array((0, 1, 0)) + .6 * f), 30 * r * r, (.8, .9, 1), c, r * 1.6); lamp(c + r * (.4 * sd + 2.4 * np.array((0, 1, 0)) - 2.6 * f), 45 * r * r, (1, 1, 1), c, r * 1.5)
    asp = size[0] / size[1]; d = r / math.sin(math.radians(fov / 2)) * .86 / near; cam(c + v * d, c, fov); render(out, size, samples)
if __name__ == '__main__':
    out, names = sys.argv[1], sys.argv[2].split(','); kw = dict(a.split('=') for a in sys.argv[3:] if '=' in a); size = tuple(int(x) for x in kw.get('size', '640x480').split('x')); bake.begin(2); objs = []; hid = []
    for n in names:
        d = make(n); q = d['objects']; objs += q; hid += [h for l in (d.get('high') or {}).values() for h in l]
    if 'high' not in sys.argv:
        for h in hid: h.hide_render = True
    dg = bpy.context.evaluated_depsgraph_get(); by = {}
    for o in objs: me = o.evaluated_get(dg).to_mesh(); me.calc_loop_triangles(); by[o.name] = len(me.loop_triangles)
    print('triangles', sum(by.values()), sorted(by.items(), key=lambda x: -x[1])[:14])
    if 'clay' in sys.argv:
        m = flatmat('clay', (190, 180, 168), .5)
        for o in objs: o.data.materials.clear(); o.data.materials.append(m)
    studio(objs, float(kw.get('turn', 20)), float(kw.get('up', 35)), float(kw.get('near', 1)), size, int(kw.get('samples', 16)), out)
