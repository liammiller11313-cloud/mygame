import bpy, math, sys, os
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../film71/blend/tool'))
import look; from geo import *
def clay(objs, dark=False):
    m = look.mat('clay', (.35, .36, .33, 1), .45); 
    for o in objs:
        for i in range(max(1, len(o.data.materials))):
            if len(o.data.materials) <= i: o.data.materials.append(m)
            else: o.data.materials[i] = m
    sky()
def sky(strength=1., floor=True):
    w = bpy.context.scene.world; w.use_nodes = True; w.node_tree.nodes['Background'].inputs[0].default_value = (.55, .62, .75, 1); w.node_tree.nodes['Background'].inputs[1].default_value = strength
    look.lamp((-25, 40, -30), 42000, (1, .95, .88), 4, 'POINT'); look.lamp((25, 20, 25), 12000, (.8, .9, 1), 6)
    if floor: look.box((300, .02, 300), (0, -.012, 0), look.mat('ground', (.16, .15, .14, 1), .8))
def shot(out, eye, to, fov=40, size=(960, 540), samples=16, **k): look.shoot(out, eye, to, fov, size, samples, 2, **k)
