"""lit.py <glb> <out folder> <size> <samples> <views.json>: the Long Pole burning, on a clear ground, for its pass icon. One run, many views.
A view: name, az, el, fov, roll, at, dist, swing (degrees the lantern hangs back toward plumb), heat, exp, glass (how clear), sky."""
import sys, math, json, bpy
from mathutils import Vector, Matrix
src, out, size, samples, views = sys.argv[1], sys.argv[2], int(sys.argv[3]), int(sys.argv[4]), json.load(open(sys.argv[5])); only = sys.argv[6:] 
bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=src); sc = bpy.context.scene
P = {b.name.split('.')[0]: b for b in sc.objects if b.type == 'MESH'}; bpy.context.view_layer.update()
def box(b): c = [b.matrix_world @ v.co for v in b.data.vertices]; return Vector([min(p[i] for p in c) for i in range(3)]), Vector([max(p[i] for p in c) for i in range(3)])
for n, b in P.items(): lo, hi = box(b); print('BOX', n, [round(t, 3) for t in lo], [round(t, 3) for t in hi], len(b.data.polygons))
flo, fhi = box(P['Flame']); F = (flo + fhi) / 2; llo, lhi = box(P['Lantern'])
sc.render.engine = 'CYCLES'; c = sc.cycles; c.samples = samples; c.use_denoising = True; c.max_bounces = 10; c.transparent_max_bounces = 24; c.sample_clamp_indirect = 6; sc.render.film_transparent = True; sc.render.resolution_x = sc.render.resolution_y = size
sc.render.image_settings.color_mode = 'RGBA'; sc.view_settings.view_transform = 'Khronos PBR Neutral'; c.filter_width = 1.2; sc.render.threads_mode = 'FIXED'; sc.render.threads = 3
def nodes(b, name):
    m = bpy.data.materials.new(name); m.use_nodes = True; T = m.node_tree.nodes; T.clear(); old = b.data.materials[0] if b.data.materials else None; b.data.materials.clear(); b.data.materials.append(m); return m, T, m.node_tree.links, old
# the glass: old wavy panes, warm all through, brightest right before the flame
m, T, L, old = nodes(P['Glass'], 'GlassLit'); tex = None
if old and old.use_nodes:
    for n in old.node_tree.nodes:
        if n.type == 'TEX_IMAGE' and tex is None: tex = n.image
geo = T.new('ShaderNodeNewGeometry'); dist = T.new('ShaderNodeVectorMath'); dist.operation = 'DISTANCE'; L.new(geo.outputs['Position'], dist.inputs[0]); dist.inputs[1].default_value = F; GLASS_AT = dist.inputs[1]
rr = T.new('ShaderNodeMapRange'); rr.interpolation_type = 'SMOOTHERSTEP'; rr.inputs[1].default_value = .20; rr.inputs[2].default_value = .47; L.new(dist.outputs['Value'], rr.inputs[0])
ramp = T.new('ShaderNodeValToRGB'); e = ramp.color_ramp.elements; e[0].color = (1, .60, .16, 1); e[1].color = (.78, .20, .018, 1); k = e.new(.45); k.color = (1, .40, .055, 1); L.new(rr.outputs[0], ramp.inputs[0])
wav = T.new('ShaderNodeTexNoise'); wav.inputs['Scale'].default_value = 3.2; wav.inputs['Detail'].default_value = 3; wav.inputs['Distortion'].default_value = 2.2; L.new(geo.outputs['Position'], wav.inputs['Vector'])
str_ = T.new('ShaderNodeMapRange'); str_.inputs[1].default_value = .0; str_.inputs[2].default_value = 1; str_.inputs[3].default_value = .46; str_.inputs[4].default_value = .30; L.new(rr.outputs[0], str_.inputs[0])
mul = T.new('ShaderNodeMath'); mul.operation = 'MULTIPLY'; L.new(str_.outputs[0], mul.inputs[0]); wr = T.new('ShaderNodeMapRange'); wr.inputs[1].default_value = .3; wr.inputs[2].default_value = .7; wr.inputs[3].default_value = .72; wr.inputs[4].default_value = 1.22; L.new(wav.outputs['Fac'] if 'Fac' in wav.outputs else wav.outputs[0], wr.inputs[0]); L.new(wr.outputs[0], mul.inputs[1])
em = T.new('ShaderNodeEmission'); L.new(ramp.outputs[0], em.inputs[0])
if tex:                                                     # its paint (the 4, the soot, the dust) lies on it as a shade
    ti = T.new('ShaderNodeTexImage'); ti.image = tex; bw = T.new('ShaderNodeRGBToBW'); L.new(ti.outputs[0], bw.inputs[0]); q = T.new('ShaderNodeMapRange'); q.inputs[1].default_value = .10; q.inputs[2].default_value = .55; q.inputs[3].default_value = .30; q.inputs[4].default_value = 1.12; L.new(bw.outputs[0], q.inputs[0]); m2 = T.new('ShaderNodeMath'); m2.operation = 'MULTIPLY'; L.new(mul.outputs[0], m2.inputs[0]); L.new(q.outputs[0], m2.inputs[1]); L.new(m2.outputs[0], em.inputs[1])
else: L.new(mul.outputs[0], em.inputs[1])
clear = T.new('ShaderNodeBsdfTransparent'); clear.inputs[0].default_value = (1, .90, .72, 1); mix = T.new('ShaderNodeMixShader'); L.new(clear.outputs[0], mix.inputs[1]); L.new(em.outputs[0], mix.inputs[2]); cl = T.new('ShaderNodeMapRange'); L.new(rr.outputs[0], cl.inputs[0]); cl.inputs[3].default_value = .40; cl.inputs[4].default_value = .86; L.new(cl.outputs[0], mix.inputs[0]); GLASS = cl.inputs[3]
gl = T.new('ShaderNodeBsdfGlossy'); gl.inputs['Roughness'].default_value = .18; gl.inputs[0].default_value = (.9, .95, 1, 1); fr = T.new('ShaderNodeFresnel'); fr.inputs[0].default_value = 1.18; m3 = T.new('ShaderNodeMixShader'); fm = T.new('ShaderNodeMath'); fm.operation = 'MULTIPLY'; fm.inputs[1].default_value = .30; L.new(fr.outputs[0], fm.inputs[0]); L.new(fm.outputs[0], m3.inputs[0]); L.new(mix.outputs[0], m3.inputs[1]); L.new(gl.outputs[0], m3.inputs[2]); o = T.new('ShaderNodeOutputMaterial'); L.new(m3.outputs[0], o.inputs[0])
# the flame: white in the middle, orange at the rim, blue at the foot
m, T, L, _ = nodes(P['Flame'], 'FlameLit'); lw = T.new('ShaderNodeLayerWeight'); lw.inputs[0].default_value = .45; rp = T.new('ShaderNodeValToRGB'); e = rp.color_ramp.elements; e[0].color = (1, .94, .70, 1); e[1].color = (.80, .20, .008, 1); e[1].position = .86; k = rp.color_ramp.elements.new(.46); k.color = (.92, .60, .15, 1); k = rp.color_ramp.elements.new(.24); k.color = (1, .88, .52, 1); L.new(lw.outputs['Facing'], rp.inputs[0]); fe = T.new('ShaderNodeEmission'); L.new(rp.outputs[0], fe.inputs[0]); fe.inputs[1].default_value = 14; o = T.new('ShaderNodeOutputMaterial'); L.new(fe.outputs[0], o.inputs[0]); FLAME = fe.inputs[1]
fire = bpy.data.objects.new('Fire', bpy.data.lights.new('Fire', 'POINT')); fire.data.color = (1, .47, .12); fire.data.shadow_soft_size = .11; fire.location = F + Vector((0, 0, .05)); sc.collection.objects.link(fire)
P['Glass'].visible_shadow = False; P['Flame'].visible_shadow = False
w = bpy.data.worlds.new('W'); sc.world = w; w.use_nodes = True; T, L = w.node_tree.nodes, w.node_tree.links; bg = T['Background']; tc = T.new('ShaderNodeTexCoord'); s = T.new('ShaderNodeSeparateXYZ'); mr = T.new('ShaderNodeMapRange'); rp = T.new('ShaderNodeValToRGB'); mr.inputs[1].default_value = -1; e = rp.color_ramp.elements; e[0].position = .35; e[0].color = (.012, .020, .018, 1); e[1].color = (.36, .50, .50, 1)
L.new(tc.outputs['Generated'], s.inputs[0]); L.new(s.outputs[2], mr.inputs[0]); L.new(mr.outputs[0], rp.inputs[0]); L.new(rp.outputs[0], bg.inputs[0])
cam = bpy.data.objects.new('C', bpy.data.cameras.new('C')); sc.collection.objects.link(cam); sc.camera = cam; cam.data.clip_start = .02
lights = []
for col in ((1, .95, .86), (.62, .86, 1), (1, .74, .46)):
    l = bpy.data.objects.new('L', bpy.data.lights.new('L', 'AREA')); l.data.color = col; sc.collection.objects.link(l); lights.append(l)
can = P['Mag'].matrix_world.copy(); clo, chi = box(P['Mag']); axis = (clo + chi) / 2
hang = {n: P[n].matrix_world.copy() for n in ('Lantern', 'Glass', 'Flame') if n in P}; ring = Vector((0, (llo.y + lhi.y) / 2, lhi.z))
for V in views:
    if only and V['name'] not in only: continue
    g = lambda k, d: V.get(k, d); sw = Matrix.Translation(ring) @ Matrix.Rotation(math.radians(g('swing', 0)), 4, 'X') @ Matrix.Translation(-ring)
    for n, mw in hang.items(): P[n].matrix_world = sw @ mw
    P['Mag'].matrix_world = Matrix.Translation(axis) @ Matrix.Rotation(math.radians(g('can', 0)), 4, 'Z') @ Matrix.Translation(-axis) @ can
    fire.location = sw @ (F + Vector((0, 0, .05))); GLASS_AT.default_value = sw @ F; fire.data.energy = g('heat', 34); FLAME.default_value = g('flame', 3.2); GLASS.default_value = g('glass', .40)
    at = Vector(g('at', [0, 2.4, .42])); az, el = math.radians(g('az', 44)), math.radians(g('el', 8)); D = Vector((math.cos(az) * math.cos(el), math.sin(az) * math.cos(el), math.sin(el))); d = g('dist', 2.3); cam.data.angle = math.radians(g('fov', 44)); cam.data.shift_x = g('sx', 0); cam.data.shift_y = g('sy', 0); sc.view_settings.exposure = g('exp', -.1); bg.inputs[1].default_value = g('sky', .5)
    x = Vector((0, 0, 1)).cross(D).normalized(); y = D.cross(x); M = Matrix((x, y, D)).transposed() @ Matrix.Rotation(math.radians(g('roll', 0)), 3, 'Z'); cam.matrix_world = Matrix.Translation(at + D * d) @ M.to_4x4(); X, Y = M.col[0], M.col[1]; k = d / 4
    for l, (a, b, c_), power, big in zip(lights, ((-2.2, 3.4, 2.6), (3.6, 1.6, -2.4), (-3.6, .4, -2.2)), (g('key', 300), g('cool', 620), g('warm', 520)), (2, 2, 1.8)):
        p = at + (X * a + Y * b + D * c_) * k; l.data.energy = power * k * k; l.data.size = big * k * 1.4; l.matrix_world = Matrix.Translation(p) @ (at - p).normalized().to_track_quat('-Z', 'Y').to_matrix().to_4x4()
    sc.render.filepath = f"{out}/{V['name']}.png"; bpy.context.view_layer.update(); bpy.ops.render.render(write_still=True)
    from bpy_extras.object_utils import world_to_camera_view as q
    f = q(sc, cam, fire.location); print('FLAME', V['name'], round(f.x - .5, 4), round(.5 - f.y, 4), flush=True)
