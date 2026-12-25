"""python see.py day|night out.png eye look fov [cabin] [people] [size=..] [samples=..] ... several pictures in one go: out|ex,ey,ez|lx,ly,lz|fov
The finished files, put together as the game will, with the game's own lamps, strips and lens."""
import sys, os, json, math; HERE = os.path.dirname(os.path.abspath(__file__)); os.chdir(HERE); sys.path[:0] = [HERE, os.path.join(HERE, '../../film71/blend/tool')]
import bake; bake.begin(2)
import look
from geo import *
from mathutils import Matrix
A = sys.argv[1:]; words = {a for a in A if '|' not in a and '=' not in a}; opt = dict(a.split('=') for a in A if '=' in a and '|' not in a); night = 'night' in words
got = look.load(['final'] + (['../CABIN/final'] if 'cabin' in words else []), own_place=False)
def put(o, M): Bm = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1))); o.matrix_world = Bm @ Matrix(M.tolist()) @ Bm.inverted() @ o.matrix_world
spin = float(opt.get('spin', 20))
if 'HC_MainRotor' in got: put(got['HC_MainRotor'], move(0, 13.6, .4) @ rot((0, 1, 0), spin))
if 'HC_TailRotor' in got: put(got['HC_TailRotor'], move(-.62, 12.2, 24) @ rot((0, 0, 1), 90) @ rot((0, 1, 0), 15))
if 'HC_Searchlight' in got: put(got['HC_Searchlight'], move(0, 2.45, -9.95) @ rot((1, 0, 0), -25))
g = got.get('HC_Glass')
if g:
    m = look.mat('glass_', (.03, .055, .062, 1), .06); b = next(n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED'); b.inputs['Alpha'].default_value = .42; g.data.materials.clear(); g.data.materials.append(m)
if 'facing' in words:
    from facing import facing
    for o in got.values(): o.data.materials.clear(); o.data.materials.append(look.mat('f', (1, 1, 1, 1)))
    if g: g.hide_render = True
    facing([o for o in got.values()])
N = json.load(open('numbers.json')); glow = 1.
def part(r, m, size=None, turn=0): look.box(size or r['size'], r['center'], m, turn)
def ball(c, d, m): bpy.ops.mesh.primitive_uv_sphere_add(radius=d / 2, location=B(c)); bpy.context.object.data.materials.append(m); bpy.context.object.visible_shadow = False
form = look.mat('form', look.rgb(150, 220, 110), .5, glow=2.2 if night else .5); red, grn, wht = (look.mat(n, look.rgb(*c), .5, glow=14 if night else 2) for n, c in (('r', (255, 46, 40)), ('g', (48, 255, 96)), ('w', (255, 248, 236))))
if 'bare' not in words:
    for r in N['lamps']['Formation Light'] + N['lamps']['Step Strip']: look.box([b - a for a, b in zip(r['lo'], r['hi'])], r['center'], form)
    L = N['lamps']['Nav Light']; ball(L[0]['center'], .32, grn); ball(L[1]['center'], .32, red); ball(N['lamps']['Tail Light'][0]['center'], .3, wht); ball(N['lamps']['Anti-Collision Light'][0]['center'], .42, red); ball(N['lamps']['Anti-Collision Light'][1]['center'], .36, red)
    M = move(0, 2.45, -9.95) @ rot((1, 0, 0), -25); c = M[:3, 3] + M[:3, :3] @ V(0, 0, -.56); m = Mesh('x').lathe([(-.04, .44), (.04, .44)], c, M[:3, :3] @ V(0, 0, -1), 24); o = m.object('lens', lambda n: look.mat('lens', look.rgb(230, 236, 240), .1, glow=60 if night else .2))
    part(N['lamps']['Door Light'][0], look.mat('dl', look.rgb(46, 47, 50), .5), (.2, .16, .5)); q = N['lamps']['Door Light Lens'][0]; look.box((.18, .03, .44), q['center'], look.mat('dll', look.rgb(255, 235, 205), .5, glow=12 if night else 1))
if 'people' in words:
    look_m = [look.mat('p%d' % i, look.rgb(*c)) for i, c in enumerate(((204, 160, 128), (224, 132, 40), (60, 62, 70), (108, 68, 150)))]
    for z, sh in ((-2.45, 1), (.75, 3)):
        look.box((1, 2, 2), (-3.05, 4.5, z), look_m[sh]); look.box((1.2, 1.2, 1.2), (-3.05, 6.1, z), look_m[0])
        for s in (-.5, .5): look.box((1.6, 1, 1), (-3.75, 3.95, z + s), look_m[2]); look.box((1, 2, 1), (-4.2, 2.6, z + s), look_m[2])
        for s in (-1.4, 1.4): look.box((.9, 1.9, .8), (-3.05, 4.5, z + s), look_m[sh])
gnd = look.mat('ground', (.10, .10, .095, 1), .85); 
if 'fly' not in words: look.box((400, .02, 400), (0, -.012, 0), gnd)
w = bpy.context.scene.world; w.use_nodes = True; bg = w.node_tree.nodes['Background']
if night:
    bg.inputs[0].default_value = (.10, .14, .24, 1); bg.inputs[1].default_value = float(opt.get('sky', .30)); s = bpy.data.lights.new('moon', 'SUN'); s.energy = float(opt.get('moon', .55)); s.color = (.62, .74, 1); s.angle = .03; o = bpy.data.objects.new('moon', s); bpy.context.scene.collection.objects.link(o); o.rotation_euler = Vector(B((.5, -.8, .35))).to_track_quat('-Z', 'Y').to_euler()
    look.lamp((-3.75, 8.2, -.85), 90, (1, .86, .66), .15); look.lamp((0, 9.0, .2), 60, (1, .80, .56), .3); look.lamp((0, 12.4, 3.6), 45, (1, .1, .08), .1); look.lamp((-3.6, 8.37, 16.6), 14, (1, .1, .08), .1); look.lamp((3.6, 8.37, 16.6), 14, (.1, 1, .25), .1); look.lamp((0, 8.5, 25.5), 14, (1, .95, .9), .1); look.lamp((0, 1.0, -13.5), 500, (.9, .95, 1), .3)
    look.lamp((-30, 14, -14), 2600, (1, .82, .60), .8)                          # the lamps of their mast
else:
    bg.inputs[0].default_value = (.62, .70, .84, 1); bg.inputs[1].default_value = .8; s = bpy.data.lights.new('sun', 'SUN'); s.energy = 3.2; s.color = (1, .93, .82); s.angle = .05; o = bpy.data.objects.new('sun', s); bpy.context.scene.collection.objects.link(o); o.rotation_euler = Vector(B((.62, -.75, .5))).to_track_quat('-Z', 'Y').to_euler()
size = tuple(int(x) for x in opt.get('size', '960x540').split('x'))
for a in A:
    if '|' in a: out, e, l, f = a.split('|'); look.shoot(out, tuple(map(float, e.split(','))), tuple(map(float, l.split(','))), float(f), size, int(opt.get('samples', 24)), 2, exposure=float(opt.get('exposure', 0)))
