"""Shapes without paint, their backs in pink:  python clay.py out.png eye look fov [only=..] [size=] [samples=]"""
import sys, os
H = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, H); sys.path.append(os.path.join(H, '..', '..', 'film71', 'blend', 'tool'))
import bpy, build, look
a = [x for x in sys.argv[1:] if '=' not in x]; o = dict(x.split('=', 1) for x in sys.argv[1:] if '=' in x); made = build.make(o['only'].split(',') if 'only' in o else ())
m = bpy.data.materials.new('clay'); m.use_nodes = True; nt = m.node_tree; b = next(n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED'); g = nt.nodes.new('ShaderNodeNewGeometry'); x = nt.nodes.new('ShaderNodeMix'); x.data_type = 'RGBA'; nt.links.new(g.outputs['Backfacing'], x.inputs[0]); at = nt.nodes.new('ShaderNodeAttribute'); at.attribute_name = 'T'; nt.links.new(at.outputs['Vector'], x.inputs[6]); x.inputs[7].default_value = (1, 0, .6, 1); nt.links.new(x.outputs[2], b.inputs['Base Color']); nt.links.new(x.outputs[2], b.inputs['Emission Color']); q = nt.nodes.new('ShaderNodeMath'); q.operation = 'MULTIPLY'; q.inputs[1].default_value = 1.5; nt.links.new(g.outputs['Backfacing'], q.inputs[0]); nt.links.new(q.outputs[0], b.inputs['Emission Strength']); b.inputs['Roughness'].default_value = .7
for n, obs, high, w in made:
    for ob in obs: ob.data.materials.clear(); ob.data.materials.append(m)
    for hs in (high or {}).values():
        for h in hs: h.hide_render = True
V = lambda s: tuple(float(v) for v in s.split(',')); w = bpy.context.scene.world; w.use_nodes = True; w.node_tree.nodes['Background'].inputs[0].default_value = (.6, .7, .9, 1); w.node_tree.nodes['Background'].inputs[1].default_value = .55
l = look.lamp((-34, 16, -8), 26000, (1, .95, .88), 1.5); look.box((90, .02, 90), (-30, -.51, 0), look.mat('g', look.rgb(70, 84, 56), .9))
E_ = a
for i in range(0, len(E_), 4): look.shoot(E_[i], V(E_[i + 1]), V(E_[i + 2]), float(E_[i + 3]), tuple(int(v) for v in o.get('size', '1200x675').split('x')), int(o.get('samples', 12)), 2)
