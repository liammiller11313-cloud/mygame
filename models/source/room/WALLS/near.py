"""A quick look before baking, with the real materials:  near.py <1|2> <Piece[,Piece]> eye=x,y,z look=x,y,z fov=40 out=x.png [clay] [size=640x400] [samples=24]
The light: a warm one from the bulb, a cold one from the side, in the room's own frame."""
import sys, math, numpy as np, os
from wallsmake import make, HERE
import bpy
from mathutils import Vector
a = dict(x.split('=', 1) for x in sys.argv[3:] if '=' in x); only = sys.argv[2].split(',') if sys.argv[2] != 'all' else (); mod, out = make(sys.argv[1], only)
B = lambda s: Vector((lambda v: (v[0], -v[2], v[1]))([float(q) for q in s.split(',')])); s = bpy.context.scene
if 'clay' in sys.argv:
    m = bpy.data.materials.new('clay'); m.use_nodes = True; m.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value = (.5, .48, .45, 1); s.view_layers[0].material_override = m
w = bpy.data.worlds[0] if bpy.data.worlds else bpy.data.worlds.new('w'); s.world = w; w.use_nodes = True; bg = w.node_tree.nodes['Background']; bg.inputs[0].default_value = (.30, .32, .38, 1); bg.inputs[1].default_value = .55
eye, look = B(a['eye']), B(a['look'])
def lamp(p, e, c, r=.5): l = bpy.data.lights.new('l', 'POINT'); l.energy = e; l.color = c; l.shadow_soft_size = r; o = bpy.data.objects.new('l', l); o.location = p; s.collection.objects.link(o)
d = (look - eye).length; d_ = (look - eye).normalized(); right = d_.cross(Vector((0, 0, 1))).normalized(); lamp(eye - right * d * .7 + Vector((0, 0, d * .8)), 60 * d * d, (1, .80, .58), d * .10); lamp(eye + right * d * .9, 14 * d * d, (.6, .75, 1), d * .2)
if 'wall' in a:
    me = bpy.data.meshes.new('wall'); ax, v = a['wall'].split(':'); v = float(v); me.from_pydata([(-40, -v, -5), (40, -v, -5), (40, -v, 15), (-40, -v, 15)] if ax == 'z' else [(v, -40, -5), (v, 40, -5), (v, 40, 15), (v, -40, 15)], [], [(0, 1, 2, 3)]); m = bpy.data.materials.new('p'); m.use_nodes = True; m.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value = (.18, .21, .14, 1); me.materials.append(m); o = bpy.data.objects.new('wall', me); s.collection.objects.link(o)
c = bpy.data.cameras.new('c'); c.sensor_fit = 'VERTICAL'; c.angle = math.radians(float(a.get('fov', 40))); o = bpy.data.objects.new('c', c); o.location = eye; o.rotation_euler = (look - eye).to_track_quat('-Z', 'Y').to_euler(); s.collection.objects.link(o); s.camera = o; c.clip_start = .01
W, H = (int(v) for v in a.get('size', '640x400').split('x')); s.render.resolution_x, s.render.resolution_y = W, H; s.cycles.samples = int(a.get('samples', 20)); s.cycles.use_denoising = True; s.cycles.max_bounces = 3; s.view_settings.view_transform = 'Standard'; s.render.filepath = os.path.join(HERE, a['out']); bpy.ops.render.render(write_still=True)
