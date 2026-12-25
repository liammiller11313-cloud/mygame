"""Colours what is seen from behind red: every face whose back shows."""
import bpy
def facing(objs):
    m = bpy.data.materials.new('face'); m.use_nodes = True; nt = m.node_tree; nt.nodes.clear(); g = nt.nodes.new('ShaderNodeNewGeometry'); mx = nt.nodes.new('ShaderNodeMix'); mx.data_type = 'RGBA'; mx.inputs[6].default_value = (.3, .32, .3, 1); mx.inputs[7].default_value = (1, 0, 0, 1); nt.links.new(g.outputs['Backfacing'], mx.inputs[0]); d = nt.nodes.new('ShaderNodeBsdfDiffuse'); nt.links.new(mx.outputs[2], d.inputs[0]); o = nt.nodes.new('ShaderNodeOutputMaterial'); nt.links.new(d.outputs[0], o.inputs[0])
    for x in objs:
        for i in range(len(x.data.materials)): x.data.materials[i] = m
