"""tool/look.py with a room that has the right holes in it (the door's is 3.6 by 7.9, the kitchen's is open, the bulb is the game's: a clear ball with a wire in it),
and moves= for what turns:  inroom.py final [../TABLE/final ../CLOTH/final] people eye= look= fov= out= [moves=FrontDoor:1.7,WindowSash:1.2] [chain] ..."""
import sys, os, math
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, os.path.join(HERE, 'tool'))
import look, bpy, json, inspect
from mathutils import Matrix, Vector
src = inspect.getsource(look.room)
def sub(a, b):
    global src
    if a not in src: print('look.py has changed: ', a[:60]); return
    src = src.replace(a, b)
sub("wall(-13, 7, -12, -11); wall(10.1, 13, -12, -11); wall(7, 10.1, -12, -11, 7.4)", "wall(-13, 6.7, -12, -11); wall(10.3, 13, -12, -11); wall(6.7, 10.3, -12, -11, 7.9)")
sub("wall(13, 14, -11, 11)", "wall(13, 14, -11, 3); wall(13, 14, 9.2, 11); wall(13, 14, 3, 9.2, 7.9); kitchen(mat)")
sub("box((3, 7.4, .3), (8.55, 3.7, -11.2), mat('door', rgb(120, 52, 40), .5))", "box((6, 9, .1), (8.5, 4, -12.6), mat('porch', rgb(20, 22, 30), 1))")
sub("box((.07, 2, .07), (0, 9.1, -1), mat('cord', rgb(18, 14, 12))); bpy.ops.mesh.primitive_uv_sphere_add(radius=.32, location=B((0, 7.6, -1))); bpy.context.object.data.materials.append(mat('bulb', rgb(255, 206, 140), glow=9 * bulb)); bpy.context.object.visible_shadow = False", "globe(bulb)")
sub("lamp((0, 7.6, -1), 900 * bulb, (1, .74, .44), .35)", "lamp((0, 7.42, -1), 900 * bulb, (1, .74, .44), .12)")
# rail, boards and baseboard stop where a casing begins, as they have to in the game
cut = lambda lo, hi: "q = (z0, z1) if a else (x0, x1); q = (q[0] + (.42 if q[0] in %s else 0), q[1] - (.42 if q[1] in %s else 0)); c = (c[0], sum(q) / 2) if a else (sum(q) / 2, c[1]); d = (d[0], q[1] - q[0]) if a else (q[1] - q[0], d[1]); " % (lo, hi)
sub("slab(0, 10, 0, pa); slab(0, 3.1, .06, bo); slab(0, .62, .16, tr); slab(3, 3.2, .2, tr)", "slab(0, 10, 0, pa); slab(9.66, 10, .24, tr); " + cut("(10.3, 9.2)", "(6.7, 3)") + "slab(0, 3.1, .06, bo); slab(0, .62, .16, tr); " + cut("(1, 10.3, 9.2)", "(-6, 6.7, 3)") + "slab(3, 3.2, .2, tr)")
sub("slab(3, 3.2, .2, tr); slab(9.66, 10, .24, tr)", "slab(3, 3.2, .2, tr)")
def kitchen(mat):
    rgb = look.rgb; w = mat('kwall', rgb(196, 178, 134), .9); look.box((9, 1, 11), (18.4, -.5, 5.8), mat('kfloor', rgb(150, 148, 136), .4)); look.box((9, 1, 12), (18, 10.5, 5.8), mat('kceil', rgb(206, 196, 178), .9)); look.box((9, 10, 1), (18, 5, 11.5), w); look.box((1, 10, 12), (22.1, 5, 5.8), w); look.box((9, 10, 1), (18, 5, .1), w); look.lamp((18, 5.4, 9.2), 60, (1, .77, .47), .3); look.lamp((17.5, 9, 5), 120, (1, .77, .5), .6)
def globe(bulb):
    rgb = look.rgb; B = look.B; bpy.ops.mesh.primitive_uv_sphere_add(radius=.43, segments=48, ring_count=24, location=B((0, 7.6, -1))); o = bpy.context.object; bpy.ops.object.shade_smooth(); o.visible_shadow = False; m = bpy.data.materials.new('globe'); m.use_nodes = True; nt = m.node_tree; nt.nodes.clear(); f = nt.nodes.new('ShaderNodeLayerWeight'); f.inputs[0].default_value = .35; a = nt.nodes.new('ShaderNodeEmission'); a.inputs[0].default_value = rgb(255, 176, 92); a.inputs[1].default_value = 1.3 * bulb; b = nt.nodes.new('ShaderNodeBsdfTransparent'); x = nt.nodes.new('ShaderNodeMixShader'); r = nt.nodes.new('ShaderNodeMapRange'); r.inputs[3].default_value = .16; r.inputs[4].default_value = .8; out = nt.nodes.new('ShaderNodeOutputMaterial'); L = nt.links.new; L(f.outputs[1], r.inputs[0]); L(r.outputs[0], x.inputs[0]); L(b.outputs[0], x.inputs[1]); L(a.outputs[0], x.inputs[2]); L(x.outputs[0], out.inputs[0]); o.data.materials.append(m)
    c = bpy.data.curves.new('wire', 'CURVE'); c.dimensions = '3D'; c.bevel_depth = .011; s = c.splines.new('POLY'); P = [(-.09, .36, 0), (-.10, .14, 0)] + [(-.10 + .2 * i / 40, .14 + .035 * math.sin(i * .9), .035 * math.cos(i * .9)) for i in range(41)] + [(.10, .14, 0), (.09, .36, 0)]; s.points.add(len(P) - 1); [setattr(s.points[i], 'co', (*B((p[0], p[1] + 7.6, p[2] - 1)), 1)) for i, p in enumerate(P)]; w = bpy.data.objects.new('wire', c); w.visible_shadow = False; c.materials.append(look.mat('wire', rgb(255, 214, 150), glow=22 * bulb)); bpy.context.scene.collection.objects.link(w)
look.kitchen, look.globe = kitchen, globe; exec(src, look.__dict__)
argv = sys.argv[1:]; moves = dict(q.split(':') for a in argv if a.startswith('moves=') for q in a[6:].split(',')); chain = 'chain' in argv; load = look.load
def load2(*a, **k):
    got = load(*a, **k); t = json.load(open(os.path.join(HERE, 'final', 'pieces.json')))
    for n, r in moves.items():
        h = Vector(look.B(t['LR_' + n]['hinge'])); o = got['LR_' + n]; o.matrix_world = Matrix.Translation(h) @ Matrix.Rotation(float(r), 4, 'Z') @ Matrix.Translation(-h) @ o.matrix_world
    dark = 'dark' in sys.argv
    for n, k, e in (('LR_LampShade', 1.1, (1, .72, .42)), ('LR_KitchenGlow', 2.2, (1, .84, .6))):    # what glows by itself in the game
        if n in got and not dark:
            m = got[n].data.materials[0].copy(); b = next(q for q in m.node_tree.nodes if q.type == 'BSDF_PRINCIPLED'); x = m.node_tree.nodes.new('ShaderNodeMix'); x.data_type = 'RGBA'; x.blend_type = 'MULTIPLY'; x.inputs[0].default_value = 1; x.inputs[7].default_value = (*e, 1); m.node_tree.links.new(b.inputs['Base Color'].links[0].from_socket, x.inputs[6]); m.node_tree.links.new(x.outputs[2], b.inputs['Emission Color']); b.inputs['Emission Strength'].default_value = k; got[n].data.materials.clear(); got[n].data.materials.append(m)
    l = got.get('LR_ChainLink')
    if l:                                       # seven of them where the game hangs them (RoomShell.lua, door)
        a, b = (7.32, 4.95, -11.08), (6.4, 5.0, -10.76)
        for i in range(7):
            f = (i + .5) / 7; p = [x + (y - x) * f for x, y in zip(a, b)]; p[1] -= math.sin(f * math.pi) * .26; o = l if i == 0 else l.copy(); 
            if i: bpy.context.scene.collection.objects.link(o)
            sl = math.atan2(-math.cos(f * math.pi) * .26 * math.pi - .05, -.92); o.matrix_world = Matrix.Translation(look.B(p)) @ Matrix.Rotation(math.atan2(-.32, -.92), 4, 'Z') @ Matrix.Rotation(-(-math.cos(f * math.pi) * .85), 4, 'Y') @ Matrix.Rotation((i % 2) * 1.5 + .3, 4, 'X') if True else None
            for m in l.data.materials: pass
    return got
look.load = load2; look.main([a for a in argv if not a.startswith('moves=') and a != 'chain'])
