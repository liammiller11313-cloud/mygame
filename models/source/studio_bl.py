"""studio_bl.py: one photo studio for every version of the gun, so that pictures can be compared.

    import sys; sys.path.insert(0, '<this folder>'); import studio_bl as st
    st.reset()                          an empty file, Cycles on the CPU, two threads
    ... build the gun ...
    st.shoot('/path/prefix', ['hero', 'fp'], size=(960, 540), samples=24)    writes prefix_hero.png ...

Axes and size, the game's own: the muzzle points to +Y, the top is +Z, the right side is +X, one unit is one stud, and
(0, 0, 0) is the middle of the closed hand. glTF and FBX exports with "Y up" then come out barrel -Z, top +Y, as the game wants.
Cameras: hero (front right, a little above), right, left, fp (what the player sees in first person), top, action (the locks close up),
muzzle, grip, back34 (behind left), hero_left."""
import bpy, math, os, time
from mathutils import Vector

CAMS = {
    # name: (eye, looks at, focal length)
    'hero':      ((4.4, 5.0, 2.35), (0.0, 1.06, 0.06), 58),
    'hero_left': ((-4.4, 5.0, 2.35), (0.0, 1.06, 0.06), 58),
    'back34':    ((-3.6, -3.4, 2.4), (0.0, 1.0, 0.12), 50),
    'right':     ((9.5, 1.06, 0.35), (0.0, 1.06, 0.02), 88),
    'left':      ((-9.5, 1.06, 0.35), (0.0, 1.06, 0.02), 88),
    'top':       ((0.0, 0.9, 9.0), (0.0, 1.02, 0.0), 86),
    'fp':        ((-0.5, -1.5, 1.12), (0.02, 1.5, 0.12), 32),
    'action':    ((2.35, -0.55, 1.45), (0.0, 0.74, 0.32), 82),
    'action_left': ((-2.35, -0.55, 1.45), (0.0, 0.74, 0.32), 82),
    'muzzle':    ((1.35, 4.35, 1.05), (0.0, 2.25, 0.36), 62),
    'grip':      ((2.3, -1.9, 0.55), (0.0, -0.15, -0.05), 74),
}

def reset(threads=2):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s = bpy.context.scene
    s.render.engine = 'CYCLES'
    s.cycles.device = 'CPU'
    s.render.threads_mode = 'FIXED'
    s.render.threads = threads
    s.cycles.use_denoising = True
    s.cycles.denoiser = 'OPENIMAGEDENOISE'
    s.cycles.max_bounces = 6
    s.cycles.use_adaptive_sampling = True
    s.view_settings.view_transform = 'AgX'
    s.view_settings.look = 'AgX - Medium High Contrast'
    return s

def _area(name, at, to, size, power, color):
    l = bpy.data.lights.new(name, 'AREA'); l.shape = 'RECTANGLE'; l.size, l.size_y = size; l.energy = power; l.color = color
    o = bpy.data.objects.new(name, l); o.location = at
    o.rotation_euler = (Vector(to) - Vector(at)).to_track_quat('-Z', 'Y').to_euler()
    bpy.context.scene.collection.objects.link(o); return o

def lights(floor=True, floor_at=-1.15):
    """A dark room with two long softboxes, so that metal has something to reflect."""
    s = bpy.context.scene
    if bpy.data.objects.get('ST_Key'): return
    w = bpy.data.worlds.new('Studio'); s.world = w; w.use_nodes = True
    n, k = w.node_tree.nodes, w.node_tree.links; n.clear()
    co = n.new('ShaderNodeTexCoord'); sep = n.new('ShaderNodeSeparateXYZ'); ramp = n.new('ShaderNodeValToRGB')
    bg = n.new('ShaderNodeBackground'); out = n.new('ShaderNodeOutputWorld')
    ramp.color_ramp.elements[0].position = 0.35; ramp.color_ramp.elements[0].color = (0.012, 0.012, 0.014, 1)
    ramp.color_ramp.elements[1].position = 1.0; ramp.color_ramp.elements[1].color = (0.42, 0.45, 0.50, 1)
    add = n.new('ShaderNodeMath'); add.operation = 'MULTIPLY_ADD'; add.inputs[1].default_value = 0.5; add.inputs[2].default_value = 0.5
    k.new(co.outputs['Generated'], sep.inputs[0]); k.new(sep.outputs['Z'], add.inputs[0]); k.new(add.outputs[0], ramp.inputs[0])
    k.new(ramp.outputs[0], bg.inputs[0]); k.new(bg.outputs[0], out.inputs[0]); bg.inputs[1].default_value = 0.8
    mid = (0, 1.0, 0.1)
    _area('ST_Key', (3.2, 4.2, 5.2), mid, (5.0, 2.0), 640, (1.0, 0.93, 0.84))
    _area('ST_Rim', (-4.6, 0.2, 3.4), mid, (6.0, 1.1), 620, (0.74, 0.85, 1.0))
    _area('ST_Fill', (4.6, -3.4, 1.6), mid, (4.0, 3.2), 190, (1.0, 0.95, 0.9))
    _area('ST_Front', (0.6, 7.0, 1.4), mid, (2.8, 0.9), 170, (1.0, 0.97, 0.92))
    if floor:
        bpy.ops.mesh.primitive_plane_add(size=60, location=(0, 0, floor_at)); f = bpy.context.object; f.name = 'ST_Floor'
        m = bpy.data.materials.new('ST_Floor'); m.use_nodes = True; b = m.node_tree.nodes['Principled BSDF']
        b.inputs['Base Color'].default_value = (0.035, 0.034, 0.034, 1); b.inputs['Roughness'].default_value = 0.42
        f.data.materials.append(m)

def shoot(prefix, names=('hero',), size=(960, 540), samples=24, floor=True, ortho=False):
    s = bpy.context.scene; lights(floor)
    os.makedirs(os.path.dirname(os.path.abspath(prefix)), exist_ok=True)
    s.render.resolution_x, s.render.resolution_y = size; s.render.resolution_percentage = 100
    s.cycles.samples = samples; s.render.image_settings.file_format = 'PNG'
    cam = bpy.data.objects.get('ST_Cam')
    if not cam:
        cam = bpy.data.objects.new('ST_Cam', bpy.data.cameras.new('ST_Cam')); s.collection.objects.link(cam)
    s.camera = cam; made = []
    for name in names:
        eye, to, lens = CAMS[name]; cam.location = eye; cam.data.lens = lens; cam.data.clip_start = 0.01
        d = Vector(to) - Vector(eye)
        cam.rotation_euler = d.to_track_quat('-Z', 'Y' if name != 'top' else 'X').to_euler()
        t = time.time(); s.render.filepath = f'{prefix}_{name}.png'; bpy.ops.render.render(write_still=True)
        made.append(s.render.filepath); print(f'{name}: {time.time() - t:.1f} s', flush=True)
    return made

def report(objects=None):
    """Triangles, sizes and the usual faults of what is in the file."""
    import bmesh
    dg = bpy.context.evaluated_depsgraph_get(); total = 0; lo = Vector((1e9,) * 3); hi = Vector((-1e9,) * 3)
    for o in objects or bpy.context.scene.objects:
        if o.type != 'MESH' or o.name.startswith('ST_'): continue
        e = o.evaluated_get(dg); me = e.to_mesh(); me.calc_loop_triangles(); n = len(me.loop_triangles); total += n
        bm = bmesh.new(); bm.from_mesh(me); open_ = sum(1 for x in bm.edges if len(x.link_faces) == 1); odd = sum(1 for x in bm.edges if len(x.link_faces) > 2); thin = sum(1 for f in bm.faces if f.calc_area() < 1e-9); bm.free()
        for v in me.vertices:
            p = o.matrix_world @ v.co; lo = Vector(map(min, lo, p)); hi = Vector(map(max, hi, p))
        print(f'  {o.name:24s} {n:7d} tris  open edges {open_:4d}  edges with 3+ faces {odd:4d}  empty faces {thin:4d}  materials {len(o.data.materials)}  uv {len(o.data.uv_layers)}')
        e.to_mesh_clear()
    print(f'TOTAL {total} triangles, from {tuple(round(x, 2) for x in lo)} to {tuple(round(x, 2) for x in hi)}')
    return total
