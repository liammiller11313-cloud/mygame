"""street.py out.png width samples : a night street from the side with five street lamps, the first burning, the second just being lit by somebody with a long pole, three dark; morning far off on the right."""
import sys, math, bpy, random
from mathutils import Vector, Matrix
out, W, SAMP = sys.argv[-3], int(sys.argv[-2]), int(sys.argv[-1]); R = random.Random(4)
bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene
bpy.ops.import_scene.gltf(filepath='/tmp/claude-0/s/685061719814/scratchpad/c80/models/source/guns/Lamplighter/Lamplighter.glb')
src = {b.name.split('.')[0]: b for b in sc.objects if b.type == 'MESH'}; lan = {n: src[n] for n in ('Lantern', 'Glass', 'Flame')}
for n, b in src.items():
    b.parent = None
    if n not in lan: bpy.data.objects.remove(b)
def mat(name, col, rough=.7, metal=0, emit=0, ecol=None):
    m = bpy.data.materials.new(name); m.use_nodes = True; p = m.node_tree.nodes['Principled BSDF']; p.inputs['Base Color'].default_value = (*col, 1); p.inputs['Roughness'].default_value = rough; p.inputs['Metallic'].default_value = metal
    if emit: p.inputs['Emission Color'].default_value = (*(ecol or col), 1); p.inputs['Emission Strength'].default_value = emit
    return m
def box(x, y, z, w, d, h, m, bev=.02, rot=0):
    bpy.ops.mesh.primitive_cube_add(size=1, location=(x, y, z + h / 2)); o = bpy.context.object; o.scale = (w, d, h); o.rotation_euler[2] = rot; o.data.materials.append(m)
    if bev: b = o.modifiers.new('b', 'BEVEL'); b.width = bev; b.segments = 2
    return o
def cyl(x, y, z, r, h, m, r2=None, v=24):
    bpy.ops.mesh.primitive_cone_add(vertices=v, radius1=r, radius2=r if r2 is None else r2, depth=h, location=(x, y, z + h / 2)); o = bpy.context.object; o.data.materials.append(m); bpy.ops.object.shade_smooth_by_angle(); return o
iron = mat('iron', (.035, .038, .04), .42, .8); wall = [mat('w%d' % i, c, .9) for i, c in enumerate(((.075, .062, .05), (.055, .06, .075), (.085, .05, .042), (.06, .066, .06), (.07, .058, .07)))]
dark = mat('dark', (.012, .014, .018), .3); lit = mat('lit', (.6, .3, .1), .5, 0, .85, (1, .50, .13)); walk = mat('walk', (.085, .085, .09), .8); pine = mat('pine', (.012, .04, .025), .9); trunk = mat('trunk', (.06, .035, .02), .9)
# the road: wet, so that every lamp stands on its own light
road = mat('road', (.028, .029, .033), .25); T, L = road.node_tree.nodes, road.node_tree.links; no = T.new('ShaderNodeTexNoise'); no.inputs['Scale'].default_value = 1.4; no.inputs['Detail'].default_value = 6; mr = T.new('ShaderNodeMapRange'); mr.inputs[1].default_value = .35; mr.inputs[2].default_value = .7; mr.inputs[3].default_value = .10; mr.inputs[4].default_value = .55; L.new(no.outputs[0], mr.inputs[0]); L.new(mr.outputs[0], T['Principled BSDF'].inputs['Roughness']); bp = T.new('ShaderNodeBump'); bp.inputs['Strength'].default_value = .12; L.new(no.outputs[0], bp.inputs['Height']); L.new(bp.outputs[0], T['Principled BSDF'].inputs['Normal'])
box(0, -7, -.2, 90, 14, .2, road, 0); box(0, 2.2, -.2, 90, 4.4, .36, walk, .03)
for i in range(-22, 23): box(i * 2, .02, .16, 1.94, .28, .03, walk, .02)
# houses behind, windows warm where a lamp burns already
x = -26
while x < 27:
    w = R.uniform(3.6, 6.2); h = R.uniform(4.6, 9.4); h = h if x < 5 else 4.2 + (h - 4.2) * .42; y = R.uniform(5.2, 6.4); m = R.choice(wall); box(x + w / 2, y + 2, 0, w, 4, h, m, .03)
    if R.random() < .55: box(x + w / 2, y + 2, h, w + .3, 4.3, .22, iron, .02)
    n = max(2, int(w / 1.35))
    for r in range(int((h - 1.4) / 1.7)):
        for k in range(n):
            on = R.random() < (.42 if x < -7 else .16 if x < 0 else .03); box(x + (k + .5) * w / n, y - .02, 1.3 + r * 1.7, .62, .08, .9, lit if on else dark, .01)
    x += w + (R.uniform(.05, .9) if R.random() < .7 else 2.6)
for px in (-21.5, -9.4, 3.1, 14.9, 20.6):
    y = 4.4 + R.random(); cyl(px, y, 0, .14, 1, trunk)
    for k in range(4): cyl(px, y, .8 + k * .95, 1.25 - k * .26, 1.5, pine, .04, 14)
# the five lamps
LX = [-12, -6, 0, 6, 12]; ring = Vector((0, 2.816, 1.107)); S = 1.42; FL = None
def shine(name, col, k):
    m = bpy.data.materials.new(name); m.use_nodes = True; T = m.node_tree.nodes; T.clear(); g = T.new('ShaderNodeNewGeometry'); s = T.new('ShaderNodeSeparateXYZ'); m.node_tree.links.new(g.outputs['Position'], s.inputs[0]); r = T.new('ShaderNodeMapRange'); r.inputs[1].default_value = 3.55; r.inputs[2].default_value = 4.75; r.inputs[3].default_value = 1.12; r.inputs[4].default_value = .62; m.node_tree.links.new(s.outputs[2], r.inputs[0]); x = T.new('ShaderNodeMath'); x.operation = 'MULTIPLY'; x.inputs[1].default_value = k; m.node_tree.links.new(r.outputs[0], x.inputs[0]); e = T.new('ShaderNodeEmission'); e.inputs[0].default_value = (*col, 1); m.node_tree.links.new(x.outputs[0], e.inputs[1]); o = T.new('ShaderNodeOutputMaterial'); m.node_tree.links.new(e.outputs[0], o.inputs[0]); return m
glow = shine('glow2', (1, .50, .10), .98); hot = mat('hot', (1, .8, .5), .5, 0, 2.6, (1, .84, .46)); cold = mat('cold', (.05, .06, .06), .12); green = None
for i, lx in enumerate(LX):
    cyl(lx, .55, .16, .22, .5, iron, .15); cyl(lx, .55, .6, .085, 4.5, iron, .06); cyl(lx, .55, 1.5, .12, .08, iron); cyl(lx, .55, 3.4, .11, .08, iron)
    c = bpy.data.curves.new('arm', 'CURVE'); c.dimensions = '3D'; c.bevel_depth = .055; c.bevel_resolution = 4; sp = c.splines.new('BEZIER'); sp.bezier_points.add(2)
    for p, (a, b, h1, h2) in zip(sp.bezier_points, (((0, 5.05), 0, (0, 4.6), (0, 5.6)), ((.62, 5.72), 0, (.25, 5.76), (.98, 5.68)), ((1.05, 5.22), 0, (1.06, 5.46), (1.04, 5.1)))): p.co = (a[0], 0, a[1]); p.handle_left = (h1[0], 0, h1[1]); p.handle_right = (h2[0], 0, h2[1])
    o = bpy.data.objects.new('arm', c); o.location = (lx, .55, 0); c.materials.append(iron); sc.collection.objects.link(o)
    on = i < 2; M = Matrix.Translation((lx + 1.05, .55, 5.18)) @ Matrix.Rotation(math.radians(28), 4, 'Z') @ Matrix.Scale(S, 4) @ Matrix.Translation(-ring)
    for n, b in lan.items():
        if n == 'Flame' and not on: continue
        q = b.copy(); q.data = b.data.copy(); sc.collection.objects.link(q); q.matrix_world = M @ b.matrix_world
        if n == 'Glass': q.data.materials.clear(); q.data.materials.append(glow if on else cold); q.visible_shadow = False
        if n == 'Flame': q.data.materials.clear(); q.data.materials.append(hot); q.visible_shadow = False
    if on:
        l = bpy.data.objects.new('L', bpy.data.lights.new('L', 'POINT')); l.data.energy = 760 if i == 0 else 520; l.data.color = (1, .58, .24); l.data.shadow_soft_size = .3; l.location = (lx + 1.05, -.2, 4.1); sc.collection.objects.link(l)
for b in lan.values(): bpy.data.objects.remove(b)
# somebody with a long pole, putting a flame to the second lamp
skin, coat, trou, cap = mat('skin', (.62, .42, .28), .7), mat('coat', (.05, .10, .085), .8), mat('trou', (.035, .035, .045), .8), mat('cap', (.03, .03, .032), .8)
ax, ay, u = -7.42, -.42, .40; turn = math.radians(64); RT = Matrix.Rotation(turn, 4, 'Z'); parts = [((-.25, 0, 0), (.48, .5, 1), trou), ((.25, 0, 0), (.48, .5, 1), trou), ((0, 0, 1), (1, .5, 1), coat), ((0, 0, 2.02), (.62, .62, .6), skin), ((0, 0, 2.52), (.70, .70, .22), cap), ((0, .14, 2.50), (.80, .95, .06), cap)]
for (x, y, z), (w, d, h), m in parts:
    q = RT @ Vector((-x, -y, 0)); o = box(ax + q.x * u * 2, ay + q.y * u * 2, .02 + z * u * 2, w * u * 2, d * u * 2, h * u * 2, m, .03, turn)
def limb(a, b, t, m):
    a, b = Vector(a), Vector(b); v = b - a; bpy.ops.mesh.primitive_cube_add(size=1, location=(a + b) / 2); o = bpy.context.object; o.scale = (t, t, v.length); o.rotation_mode = 'QUATERNION'; o.rotation_quaternion = v.to_track_quat('Z', 'Y'); o.data.materials.append(m); k = o.modifiers.new('b', 'BEVEL'); k.width = .03; k.segments = 2; return o
tip = Vector((LX[1] + .98, .30, 3.36)); hand = Vector((ax + .78, ay - .02, 1.86)); d = (tip - hand).normalized(); low = hand - d * .62
limb((ax + .10, ay - .40, 1.50), tuple(hand), .34, coat); limb((ax + .02, ay + .42, 1.50), tuple(low), .34, coat); limb(tuple(low - d * .55), tuple(tip), .055, mat('brass', (.65, .42, .12), .3, .9))
bpy.ops.mesh.primitive_uv_sphere_add(radius=.085, location=tip + Vector((0, 0, .06))); o = bpy.context.object; o.scale = (1, 1, 1.7); o.data.materials.append(hot)
l = bpy.data.objects.new('tip', bpy.data.lights.new('tip', 'POINT')); l.data.energy = 40; l.data.color = (1, .55, .2); l.location = tip + Vector((-.1, -.3, 0)); l.data.shadow_soft_size = .1; sc.collection.objects.link(l)
# the sky: night on the left, a thin morning at the far right
w = bpy.data.worlds.new('W'); sc.world = w; w.use_nodes = True; w.node_tree.nodes['Background'].inputs[0].default_value = (.018, .030, .055, 1); w.node_tree.nodes['Background'].inputs[1].default_value = .55
sky = mat('sky', (0, 0, 0), 1); T, L = sky.node_tree.nodes, sky.node_tree.links; T.clear(); tc = T.new('ShaderNodeTexCoord'); s = T.new('ShaderNodeSeparateXYZ'); L.new(tc.outputs['Generated'], s.inputs[0]); a = T.new('ShaderNodeValToRGB'); b = T.new('ShaderNodeValToRGB'); mx = T.new('ShaderNodeMix'); mx.data_type = 'RGBA'; em = T.new('ShaderNodeEmission'); ou = T.new('ShaderNodeOutputMaterial')
e = a.color_ramp.elements; e[0].color = (.010, .018, .038, 1); e[1].color = (.004, .007, .016, 1); e = b.color_ramp.elements; e[0].color = (1.0, .42, .12, 1); e[1].color = (.010, .018, .042, 1); e[1].position = .84; k = e.new(.40); k.color = (1.0, .40, .11, 1); k = e.new(.50); k.color = (.62, .20, .11, 1); k = e.new(.62); k.color = (.17, .08, .13, 1)
L.new(s.outputs[1], a.inputs[0]); L.new(s.outputs[1], b.inputs[0]); f = T.new('ShaderNodeMapRange'); f.interpolation_type = 'SMOOTHSTEP'; f.inputs[1].default_value = .50; f.inputs[2].default_value = .92; L.new(s.outputs[0], f.inputs[0]); L.new(f.outputs[0], mx.inputs[0]); L.new(a.outputs[0], mx.inputs[6]); L.new(b.outputs[0], mx.inputs[7]); L.new(mx.outputs[2], em.inputs[0]); em.inputs[1].default_value = 1.1; L.new(em.outputs[0], ou.inputs[0])
bpy.ops.mesh.primitive_plane_add(size=1, location=(0, 22, 9), rotation=(math.radians(90), 0, 0)); o = bpy.context.object; o.scale = (74, 26, 1); o.data.materials.append(sky); o.visible_shadow = False
star = mat('star', (1, 1, 1), 1, 0, 3, (.8, .88, 1))
for _ in range(90):
    x, z = R.uniform(-32, 12), R.uniform(7, 19); bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=R.uniform(.018, .045), location=(x, 21, z)); bpy.context.object.data.materials.append(star)
l = bpy.data.objects.new('moon', bpy.data.lights.new('moon', 'AREA')); l.data.energy = 900; l.data.size = 12; l.data.color = (.45, .62, 1); l.location = (-16, -14, 17); l.matrix_world = Matrix.Translation(l.location) @ (Vector((2, 2, 1)) - l.location).to_track_quat('-Z', 'Y').to_matrix().to_4x4(); sc.collection.objects.link(l)
l = bpy.data.objects.new('dawn', bpy.data.lights.new('dawn', 'AREA')); l.data.energy = 520; l.data.size = 9; l.data.color = (1, .5, .25); l.location = (27, 3, 4); l.matrix_world = Matrix.Translation(l.location) @ (Vector((8, 1, 2)) - l.location).to_track_quat('-Z', 'Y').to_matrix().to_4x4(); sc.collection.objects.link(l)
cam = bpy.data.objects.new('C', bpy.data.cameras.new('C')); sc.collection.objects.link(cam); sc.camera = cam; cam.data.lens = 36.5; cam.location = (.5, -31, 2.7); cam.matrix_world = Matrix.Translation(cam.location) @ (Vector((.5, 0, 3.7)) - cam.location).to_track_quat('-Z', 'Y').to_matrix().to_4x4()
sc.render.engine = 'CYCLES'; sc.cycles.samples = SAMP; sc.cycles.use_denoising = True; sc.cycles.max_bounces = 5; sc.cycles.sample_clamp_indirect = 4; sc.render.resolution_x = W; sc.render.resolution_y = round(W * .40); sc.view_settings.view_transform = 'Khronos PBR Neutral'; sc.view_settings.exposure = .25; sc.render.threads_mode = 'FIXED'; sc.render.threads = 2
sc.render.filepath = out; bpy.ops.render.render(write_still=True); print('done', out)
