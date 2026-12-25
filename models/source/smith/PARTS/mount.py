"""mount.py: the parts on real guns, and the player's eye through the four optics. python mount.py m4 | m4b | m9 | eyes [samples=] [size=]"""
import sys, os, json, math
H = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, H); import smith, view, parts
import bpy, numpy as np, bake
from mathutils import Matrix, Vector
GUNS = os.path.join(smith.S_, 'blender', 'guns')
def gun(name, hide=()):
    out = []; d = os.path.join(GUNS, name, 'final'); m = bake.material(d, name)
    for o in bake.read(os.path.join(d, name + '.glb')):
        if o.name.split('.')[0] in hide: bpy.data.objects.remove(o); continue
        o.data.materials.clear(); o.data.materials.append(m); out.append(o)
    [bpy.data.objects.remove(o) for o in list(bpy.data.objects) if o.type == 'EMPTY']; return out
def put(objs, name, x, y, z, size=1.0, stretch=(1, 1, 1), turn=None):
    """At a place told in the gun's space (barrel -Z, top +Y); stretch in x, y, z of that space."""
    o = next(q for q in objs if q.name.split('.')[0] == 'GP_' + name); M = Matrix.Translation((x, -z, y)) @ (turn or Matrix()) @ Matrix.Diagonal((size * stretch[0], size * stretch[2], size * stretch[1], 1)); o.matrix_world = M; o['on'] = 1; return o
def scene(what):
    bake.begin(); P = view.load(os.path.join(H, 'final'), 'PARTS1'); k = .4359 / .42
    if what in ('m4', 'm4b'): G = gun('M4A1', ('Sight', 'Muzzle') if what == 'm4' else ('Sight', 'Muzzle'))
    if what == 'm4':
        put(P, 'RedDot', 0, .777, -.55); put(P, 'Suppressor', 0, .585, -3.41); put(P, 'Clamp', 0, .585, -1.85, 1, (k, k, 1)); put(P, 'Vertical', 0, .585 - .265 * k, -1.85)
    if what == 'm4b':
        put(P, 'Holo', 0, .777, -.62); put(P, 'Comp', 0, .585, -3.41); put(P, 'Clamp', 0, .585, -1.85, 1, (k, k, 1)); put(P, 'Light', 0, .585 - .265 * k, -1.85); put(P, 'CheekRest', 0, .714, .80, 1, (.19, 1, 1))
    if what == 'm9': G = gun('M9'); put(P, 'RedDot', 0, .493, -.12, .6); put(P, 'Suppressor', 0, .4468, -1.165, .62)
    [bpy.data.objects.remove(o) for o in P if not o.get('on')]; bpy.context.view_layer.update(); return G + [o for o in bpy.data.objects if o.get('on')]
def main():
    a = [q for q in sys.argv[1:] if '=' not in q]; o = dict(q.split('=', 1) for q in sys.argv[1:] if '=' in q); size = tuple(int(x) for x in o.get('size', '1500x800').split('x')); smp = int(o.get('samples', 24)); w = a[0]
    if w != 'eyes':
        objs = scene(w); P = np.concatenate([np.array([q.matrix_world @ Vector(c) for c in q.bound_box]) for q in objs]); lo, hi = P.min(0), P.max(0); c = (lo + hi) / 2; bpy.ops.mesh.primitive_plane_add(size=900, location=(0, 0, lo[2] - .3)); f = bpy.context.object; m = bpy.data.materials.new('f'); m.use_nodes = True; b = m.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value = (.13, .12, .11, 1); b.inputs['Roughness'].default_value = .9; f.data.materials.append(m); r = (hi - lo).max() / 2; smith.light(c, r, warm=False, k=2.4); bpy.context.scene.world.node_tree.nodes['Background'].inputs[1].default_value = .22; f_ = 24; d = r / math.tan(math.radians(f_ / 2)) / (size[0] / size[1]) * float(o.get('far', 1.12)); t, u = math.radians(float(o.get('turn', -90))), math.radians(float(o.get('up', 18))); at = np.array([float(x) for x in o['at'].split(',')]) if 'at' in o else c; e = at + d * np.array([math.cos(u) * math.sin(t), -math.cos(u) * math.cos(t), math.sin(u)]); smith.shoot(o.get('out', os.path.join(H, 'work', w + '.png')), e, at, f_, size, smp); return
    for n, y, back, fov in (('RedDot', .28, 1.15, 45), ('Holo', .28, 1.10, 42), ('Prism', .28, .95, 40), ('Scope', .30, 1.35, 40)):
        if len(a) > 1 and n not in a[1].split(','): continue
        bake.begin(); P = view.load(os.path.join(H, 'final'), 'PARTS1', ['GP_' + n]); G = gun('M4A1', ('Sight',)); z = -.55 if n in ('RedDot', 'Holo') else -.62 if n == 'Prism' else -.70; put(P, n, 0, .777, z)
        bpy.context.view_layer.update(); mat = lambda c, rough=.9: (lambda m: (setattr(m, 'use_nodes', True), m.node_tree.nodes['Principled BSDF'].inputs['Base Color'].__setattr__('default_value', (*c, 1)), m.node_tree.nodes['Principled BSDF'].inputs['Roughness'].__setattr__('default_value', rough), m)[-1])(bpy.data.materials.new('x'))
        def bx(s, at, m): bpy.ops.mesh.primitive_cube_add(size=1, location=at); q = bpy.context.object; q.scale = s; q.data.materials.append(m)
        bx((60, .5, 24), (0, 46, 6), mat((.30, .26, .20))); bx((60, 60, .3), (0, 20, -4), mat((.12, .11, .10))); [bx((1.0, .6, 14), (x, 42, 2), mat((.05, .045, .04))) for x in (-14, -6, 5, 13)]; bx((2.0, 1.0, 2), (0, 40, 2.3), mat((.20, .26, .16))); bx((2.0, 1, 3), (0, 40, -.4), mat((.10, .12, .20)))
        s = bpy.context.scene; wd = bpy.data.worlds.new('w'); s.world = wd; wd.use_nodes = True; wd.node_tree.nodes['Background'].inputs[0].default_value = (.55, .6, .7, 1); wd.node_tree.nodes['Background'].inputs[1].default_value = .7; l = bpy.data.lights.new('s', 'SUN'); l.energy = 2.2; l.color = (1, .88, .72); q = bpy.data.objects.new('s', l); q.rotation_euler = (.7, -.5, 0); s.collection.objects.link(q)
        e = np.array([0, -(z) - back, .777 + y]); smith.shoot(o.get('out', os.path.join(H, 'work', 'eye_%s.png' % n)), e, e + (0, 1, 0), fov, size, smp)
main()
