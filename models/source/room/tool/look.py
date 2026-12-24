"""Draws finished .glb files with their pictures. See README.md."""
import json, math, os, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import numpy as np
from mathutils import Vector, Matrix
import bake

B = lambda p: Vector((p[0], -p[2], p[1]))              # the room's axes -> Blender's
rgb = lambda r, g, b: tuple(((c / 255 / 12.92) if c / 255 <= .04045 else ((c / 255 + .055) / 1.055) ** 2.4) for c in (r, g, b)) + (1,)

def mat(name, col, rough=.8, metal=0, glow=0, tex=None):
    m = bpy.data.materials.new(name); m.use_nodes = True; b = next(n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED'); b.inputs['Base Color'].default_value = col; b.inputs['Roughness'].default_value = rough; b.inputs['Metallic'].default_value = metal
    if glow: b.inputs['Emission Color'].default_value = col; b.inputs['Emission Strength'].default_value = glow
    if tex: tex(m.node_tree, b)
    return m

def box(size, at, m, turn=0):
    """In the room's axes, as RoomKit:box."""
    bpy.ops.mesh.primitive_cube_add(size=1, location=B(at)); o = bpy.context.object; o.scale = (size[0], size[2], size[1]); o.rotation_euler[2] = turn; o.data.materials.append(m); return o

def lamp(at, watt, col, size=.1, kind='POINT', to=None, area=None):
    l = bpy.data.lights.new('l', kind); l.energy = watt; l.color = col[:3]
    if kind == 'AREA': l.shape = 'RECTANGLE'; l.size, l.size_y = area
    else: l.shadow_soft_size = size
    o = bpy.data.objects.new('l', l); o.location = B(at); bpy.context.scene.collection.objects.link(o)
    if to: o.rotation_euler = (B(to) - B(at)).to_track_quat('-Z', 'Y').to_euler()
    return o

def room(bulb=1., tv=1., glass=None, wally=0., table_lamp=1., got=()):
    """Stand-ins for what is not made in Blender: walls, floor, ceiling, the light."""
    def planks(nt, b):
        g = nt.nodes.new('ShaderNodeTexCoord'); mp = nt.nodes.new('ShaderNodeMapping'); br = nt.nodes.new('ShaderNodeTexBrick'); br.inputs['Color1'].default_value = rgb(126, 82, 49); br.inputs['Color2'].default_value = rgb(108, 68, 40); br.inputs['Mortar'].default_value = rgb(56, 34, 20); br.inputs['Scale'].default_value = 1; br.inputs['Mortar Size'].default_value = .012; br.inputs['Brick Width'].default_value = 5.5; br.inputs['Row Height'].default_value = .8
        geo = nt.nodes.new('ShaderNodeNewGeometry'); nt.links.new(geo.outputs['Position'], br.inputs['Vector']); nt.links.new(br.outputs['Color'], b.inputs['Base Color'])
    def paper(nt, b):
        geo = nt.nodes.new('ShaderNodeNewGeometry'); s = nt.nodes.new('ShaderNodeSeparateXYZ'); nt.links.new(geo.outputs['Position'], s.inputs[0]); a = nt.nodes.new('ShaderNodeMath'); a.operation = 'ADD'; nt.links.new(s.outputs[0], a.inputs[0]); nt.links.new(s.outputs[1], a.inputs[1]); w = nt.nodes.new('ShaderNodeMath'); w.operation = 'PINGPONG'; w.inputs[1].default_value = .95; nt.links.new(a.outputs[0], w.inputs[0]); r = nt.nodes.new('ShaderNodeMath'); r.operation = 'GREATER_THAN'; r.inputs[1].default_value = .5; nt.links.new(w.outputs[0], r.inputs[0]); m = nt.nodes.new('ShaderNodeMix'); m.data_type = 'RGBA'; m.inputs[6].default_value = rgb(118, 128, 104); m.inputs[7].default_value = rgb(136, 143, 114); nt.links.new(r.outputs[0], m.inputs[0]); nt.links.new(m.outputs[2], b.inputs['Base Color'])
    fl, pa, bo, tr, ce = mat('floor', rgb(122, 78, 46), .55, tex=planks), mat('paper', rgb(118, 128, 104), .9, tex=paper), mat('boards', rgb(206, 192, 164), .6), mat('trim', rgb(222, 208, 182), .5), mat('ceiling', rgb(206, 196, 178), .95)
    box((27, 1, 23), (0, -.5, 0), fl); box((27, 1, 23), (0, 10.5, 0), ce)
    def wall(x0, x1, z0, z1, y0=0, y1=10):
        c = ((x0 + x1) / 2, (z0 + z1) / 2); d = (x1 - x0, z1 - z0); a = 0 if d[0] > d[1] else 1; s = [-1, 1][(c[1] if a == 0 else c[0]) < 0]
        def slab(lo, hi, thick, m):
            lo, hi = max(lo, y0), min(hi, y1)
            if hi > lo: box((d[0] + (2 * thick if a else 0), hi - lo, d[1] + (0 if a else 2 * thick)), (c[0], (lo + hi) / 2, c[1]), m)
        slab(0, 10, 0, pa); slab(0, 3.1, .06, bo); slab(0, .62, .16, tr); slab(3, 3.2, .2, tr); slab(9.66, 10, .24, tr)
    wall(-13, 7, -12, -11); wall(10.1, 13, -12, -11); wall(7, 10.1, -12, -11, 7.4); wall(-13, 13, 11, 12)
    wall(-14, -13, -11, -6); wall(-14, -13, 1, 11); wall(-14, -13, -6, 1, 0, 2.3); wall(-14, -13, -6, 1, 7.3); wall(13, 14, -11, 11)
    if 'LR_FrontDoor' not in got: box((3, 7.4, .3), (8.55, 3.7, -11.2), mat('door', rgb(120, 52, 40), .5))
    # the night, a street lamp in it
    box((.1, 12, 16), (-20, 5, -2.5), mat('night', rgb(24, 32, 52), 1, glow=.5)); lamp((-18, 9, -2.5), 700, (.55, .68, 1), .6)
    if bulb:
        if 'LR_Pendant' not in got: box((.07, 2, .07), (0, 9.1, -1), mat('cord', rgb(18, 14, 12))); bpy.ops.mesh.primitive_uv_sphere_add(radius=.32, location=B((0, 7.6, -1))); bpy.context.object.data.materials.append(mat('bulb', rgb(255, 206, 140), glow=9 * bulb)); bpy.context.object.visible_shadow = False
        lamp((0, 7.6, -1), 900 * bulb, (1, .74, .44), .35); lamp((2, 9, 4), 160 * bulb, (1, .8, .6), 2.5)
    if table_lamp: lamp((-11.6, 3.8, 8.1), 230 * table_lamp, (1, .68, .38), .5)
    def picture(nt, b):
        if glass: t = nt.nodes.new('ShaderNodeTexImage'); t.image = bpy.data.images.load(glass); nt.links.new(t.outputs['Color'], b.inputs['Emission Color']); b.inputs['Emission Strength'].default_value = 1.5 * tv
    m = mat('glass', rgb(12, 13, 16), .08, tex=picture) if glass or not tv else mat('glass', rgb(90, 130, 190), .1, glow=1.6 * tv)
    me = bpy.data.meshes.new('g'); w, h = 3.6, 2.025; me.from_pydata([(-w, 10.15, 4.2 - h), (w, 10.15, 4.2 - h), (w, 10.15, 4.2 + h), (-w, 10.15, 4.2 + h)], [], [(0, 1, 2, 3)]); me.uv_layers.new(name='UV').data.foreach_set('uv', [0, 0, 1, 0, 1, 1, 0, 1]); me.materials.append(m); o = bpy.data.objects.new('glass', me); bpy.context.scene.collection.objects.link(o)
    if tv: lamp((0, 4.2, -9.9), 330 * tv, (.62, .78, 1), kind='AREA', to=(0, 3.4, 5), area=(7, 3.9))

def people(n=3):
    """Plain bodies the size of an avatar, on the couch."""
    for i, x in enumerate([0, -3.2, 3.2][:n]):
        a, b, c = mat('skin', rgb(204, 160, 128)), mat('shirt', [rgb(70, 90, 130), rgb(140, 60, 50), rgb(90, 120, 80)][i]), mat('legs', rgb(50, 52, 66))
        box((1.9, 2, 1), (x, 2.25, 3.05), b); box((1.2, 1.2, 1.2), (x, 3.9, 3.0), a)
        for s in (-1, 1): box((.85, .85, 2.0), (x + s * .48, 1.68, 2.2), c); box((.85, 1.3, .85), (x + s * .48, .65, 1.6), c); box((.7, .8, 1.6), (x + s * 1.25, 2.3, 2.5), b)

def load(paths, only=None, hide=(), glow=1., own_place=True):
    """The pieces, with the four pictures that lie beside each file. {name: object}"""
    got = {}
    for p in paths:
        p = p if p.endswith('.glb') else p; files = [p] if p.endswith('.glb') else [os.path.join(p, f) for f in sorted(os.listdir(p)) if f.endswith('.glb')]
        for f in files:
            d, n = os.path.split(os.path.abspath(f)); n = n[:-4]; m = bake.material(d, n); j = os.path.join(d, 'pieces.json'); t = json.load(open(j)) if os.path.exists(j) else {}
            for o in bake.read(f):
                k = o.name.split('.')[0]; short = k[3:]
                if (only and k not in only and short not in only) or k in hide or short in hide: bpy.data.objects.remove(o); continue
                o.data.materials.clear(); o.data.materials.append(m); r = t.get(k, {})
                if r.get('frame') == 'own' and own_place and r.get('rest'): x, y, z, a, e = (list(r['rest']) + [0, 0])[:5]; o.matrix_world = Matrix.Translation(B((x, y, z))) @ Matrix.Rotation(math.radians(a), 4, 'Z') @ Matrix.Rotation(math.radians(e), 4, 'X') @ o.matrix_world
                if (k.endswith('Belly') or k.endswith('Shine')) and glow:
                    m2 = m.copy(); b = next(q for q in m2.node_tree.nodes if q.type == 'BSDF_PRINCIPLED'); l = b.inputs['Base Color'].links[0].from_socket; m2.node_tree.links.new(l, b.inputs['Emission Color']); b.inputs['Emission Strength'].default_value = (1.6 if k.endswith('Belly') else .8) * glow; o.data.materials.clear(); o.data.materials.append(m2)
                got[k] = o
    return got

def studio(objs, dark=False):
    """A quiet studio round whatever is there: big soft light from the left, a cool one from the right, a floor under it."""
    P = np.concatenate([np.array([o.matrix_world @ Vector(c) for c in o.bound_box]) for o in objs]); lo, hi = P.min(0), P.max(0); c, r = (lo + hi) / 2, np.linalg.norm(hi - lo) / 2; g = lambda v: (v[0], v[2], -v[1])
    f = mat('ground', rgb(120, 112, 104) if not dark else rgb(90, 70, 52), .7); box((r * 60, .02, r * 60), (c[0], lo[2] - .011, -c[1]), f); w = bpy.context.scene.world; w.use_nodes = True; w.node_tree.nodes['Background'].inputs[0].default_value = (.5, .5, .52, 1); w.node_tree.nodes['Background'].inputs[1].default_value = .35 if not dark else .004
    if not dark: lamp(g(c + r * np.array([-2.2, -2.2, 2.6])), 95 * r * r, (1, .93, .84), kind='AREA', to=g(c), area=(r * 2.2, r * 2.2)); lamp(g(c + r * np.array([3, -1, 1.2])), 28 * r * r, (.8, .9, 1), kind='AREA', to=g(c), area=(r * 1.5, r * 2)); lamp(g(c + r * np.array([.5, 3, 2.5])), 40 * r * r, (1, 1, 1), kind='AREA', to=g(c), area=(r * 2, r))
    return g(c), r

def shoot(out, eye, look, fov=50, size=(960, 540), samples=32, threads=2, exposure=0.):
    s = bpy.context.scene; c = bpy.data.cameras.new('c'); c.sensor_fit = 'VERTICAL'; c.angle = math.radians(fov); c.clip_start = .02; o = bpy.data.objects.new('c', c); s.collection.objects.link(o); o.location = B(eye); o.rotation_euler = (B(look) - B(eye)).to_track_quat('-Z', 'Y').to_euler(); s.camera = o
    s.render.engine = 'CYCLES'; s.cycles.device = 'CPU'; s.render.threads_mode = 'FIXED'; s.render.threads = threads; s.render.resolution_x, s.render.resolution_y = size; s.render.resolution_percentage = 100; s.cycles.samples = samples; s.cycles.use_adaptive_sampling = True; s.cycles.adaptive_threshold = .03; s.cycles.max_bounces = 5; s.cycles.sample_clamp_indirect = 4; s.cycles.caustics_reflective = s.cycles.caustics_refractive = False
    try: s.cycles.use_denoising = True; s.cycles.denoiser = 'OPENIMAGEDENOISE'
    except Exception: s.cycles.use_denoising = False
    try: s.view_settings.view_transform = 'Khronos PBR Neutral'
    except Exception: s.view_settings.view_transform = 'Standard'
    s.view_settings.exposure = exposure; s.render.image_settings.file_format = 'PNG'; s.render.filepath = os.path.abspath(out); t = time.time(); bpy.ops.render.render(write_still=True); bpy.data.objects.remove(o); print(out, '%.0f s' % (time.time() - t), flush=True)

def main(argv):
    paths = [a for a in argv if '=' not in a and (a.endswith('.glb') or os.path.isdir(a))]; words = {a for a in argv if '=' not in a} - set(paths); o = dict(a.split('=', 1) for a in argv if '=' in a)
    vec = lambda k, d: tuple(float(x) for x in o[k].split(',')) if k in o else d
    bake.begin(int(o.get('threads', 2))); got = load(paths, set(o['only'].split(',')) if 'only' in o else None, set(o.get('hide', '').split(',')), float(o.get('glow', 1)), 'studio' not in words or 'rest' in words); size = tuple(int(x) for x in o.get('size', '960x540').split('x')); kw = dict(fov=float(o.get('fov', 50)), size=size, samples=int(o.get('samples', 32)), threads=int(o.get('threads', 2)), exposure=float(o.get('exposure', 0)))
    if not got: raise SystemExit('nothing to draw')
    out = o.get('out', 'look.png')
    if 'studio' in words:
        c, r = studio(list(got.values()), 'dark' in words); a, up = math.radians(float(o.get('turn', 30))), math.radians(float(o.get('up', 22))); f = min(kw['fov'], 30); kw['fov'] = f; d = r / math.sin(math.radians(f / 2)) * .8 * float(o.get('far', 1)); e = (c[0] + d * math.sin(a) * math.cos(up), c[1] + d * math.sin(up), c[2] + d * math.cos(a) * math.cos(up)); shoot(out, vec('eye', e), vec('look', c), **kw); return
    dark = 'dark' in words
    if dark: w = bpy.context.scene.world; w.use_nodes = True; w.node_tree.nodes['Background'].inputs[0].default_value = (.5, .55, .8, 1); w.node_tree.nodes['Background'].inputs[1].default_value = .03
    room(float(o.get('bulb', 0 if dark else 1)), float(o.get('tv', 0 if dark else 1)), o.get('glass'), got=got, table_lamp=float(o.get('lamp', 0 if dark else 1)))
    if 'people' in words: people()
    if any(k.endswith('Belly') for k in got): l = lamp((4.85, 3.45, -8.7), 70 if dark else 6, (1, .72, .36), .3); l.data.use_shadow = False      # as the game has it: in front of him, a little above the belly, throwing no shadow, so that his face and the wall have it
    shoot(out, vec('eye', (8, 4.2, .5)), vec('look', (-3, 3, 2.5)), **kw)

if __name__ == '__main__': main(sys.argv[1:])
