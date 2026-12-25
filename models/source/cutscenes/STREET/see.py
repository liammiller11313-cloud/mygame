"""Pictures of the finished files. see.py studio FILE.glb only=A,B turn= up= far= out=   |   see.py street out= eye= look= fov= [crash=1] [bar=red|blue|both] (the game's street, wet, at night, out of the finished files)"""
import json, math, os, sys; HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, HERE + '/tool']
import bpy, bake, look as lk, numpy as np
from mathutils import Matrix, Vector
o_ = dict(a.split('=', 1) for a in sys.argv[1:] if '=' in a); words = [a for a in sys.argv[1:] if '=' not in a]; F = HERE + '/final/'; rgb = lk.rgb; B = lk.B
OUT = lambda i: (o_['out'][:-4] if o_['out'].endswith('.png') else o_['out']) + '%d.png' % i
table = json.load(open(F + 'pieces.json')); bake.begin(2)
def pane(alpha=.45):
    m = lk.mat('glass', rgb(20, 28, 34), .05); b = next(n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED'); b.inputs['Alpha'].default_value = alpha; return m
def glowing(m0, k):
    m = m0.copy(); b = next(q for q in m.node_tree.nodes if q.type == 'BSDF_PRINCIPLED'); l = b.inputs['Base Color'].links[0].from_socket; m.node_tree.links.new(l, b.inputs['Emission Color']); b.inputs['Emission Strength'].default_value = k; return m
def files(which):
    got = {}
    for n in which:
        if not os.path.exists(F + n + '.glb'): continue
        m = bake.material(F[:-1], n)
        b = next(q for q in m.node_tree.nodes if q.type == 'BSDF_PRINCIPLED'); 
        # the game shows only the fronts of faces: a back is not there
        g = m.node_tree.nodes.new('ShaderNodeNewGeometry'); inv = m.node_tree.nodes.new('ShaderNodeMath'); inv.operation = 'SUBTRACT'; inv.inputs[0].default_value = 1; m.node_tree.links.new(g.outputs['Backfacing'], inv.inputs[1]); m.node_tree.links.new(inv.outputs[0], b.inputs['Alpha'])
        for o in bake.read(F + n + '.glb'): k = o.name.split('.')[0]; o.data.materials.clear(); o.data.materials.append(m); got[k] = o
    return got
def at(o, x, y, z, turn=0, tip=0, roll=0, tint=None):
    n = o.copy(); n.data = o.data.copy(); bpy.context.scene.collection.objects.link(n); n.hide_render = False; n.matrix_world = Matrix.Translation(B((x, y, z))) @ Matrix.Rotation(math.radians(turn), 4, 'Z') @ Matrix.Rotation(math.radians(tip), 4, 'X') @ Matrix.Rotation(math.radians(-roll), 4, 'Y') @ o.matrix_world
    if tint:
        m = n.data.materials[0].copy(); b = next(q for q in m.node_tree.nodes if q.type == 'BSDF_PRINCIPLED'); l = b.inputs['Base Color'].links[0].from_socket; x = m.node_tree.nodes.new('ShaderNodeMix'); x.data_type = 'RGBA'; x.blend_type = 'MULTIPLY'; x.inputs[0].default_value = 1; m.node_tree.links.new(l, x.inputs[6]); x.inputs[7].default_value = [c ** 2.2 for c in tint] + [1]; m.node_tree.links.new(x.outputs[2], b.inputs['Base Color']); n.data.materials[0] = m
    return n
size = tuple(int(x) for x in o_.get('size', '960x540').split('x')); kw = dict(size=size, samples=int(o_.get('samples', 24)), exposure=float(o_.get('exposure', 0)))
vec = lambda k, d: tuple(float(x) for x in o_[k].split(',')) if k in o_ else d
if 'studio' in words:
    got = files(['STREET1', 'STREET2']); only = {'ST_' + x for x in o_['only'].split(',')}
    for k in list(got):
        if k not in only: bpy.data.objects.remove(got.pop(k))
    for k, o in got.items():
        if k.endswith('Glass'): o.data.materials[0] = pane()
        if k in ('ST_BarRed', 'ST_BarBlue'): o.data.materials[0] = glowing(o.data.materials[0], .4)
    c, r = lk.studio(list(got.values())); f = 24
    for i, s in enumerate(o_.get('views', '%s,%s,%s' % (o_.get('turn', 30), o_.get('up', 15), o_.get('far', 1))).split('/')):
        a, u, fr = (float(x) for x in s.split(',')[:3]); a, u = math.radians(a), math.radians(u); d = r / math.sin(math.radians(f / 2)) * .8 * fr; aim = tuple(float(x) for x in s.split(',')[3:6]) or c
        e = (aim[0] + d * math.sin(a) * math.cos(u), aim[1] + d * math.sin(u), aim[2] + d * math.cos(a) * math.cos(u)); lk.shoot(OUT(i), e, aim, fov=f, **{**kw, 'exposure': float(o_.get('exposure', 1.4))})
    raise SystemExit
# ── the street of Street.lua ──
got = files(['STREET1', 'STREET2']); G = -.5
for o in got.values(): o.hide_render = True
def wet(name, col, r, puddle=0.):
    def tex(nt, b):
        geo = nt.nodes.new('ShaderNodeNewGeometry'); n = nt.nodes.new('ShaderNodeTexNoise'); n.inputs['Scale'].default_value = .35; n.inputs['Detail'].default_value = 4; nt.links.new(geo.outputs['Position'], n.inputs['Vector']); mp = nt.nodes.new('ShaderNodeMapRange'); mp.inputs[1].default_value = .4; mp.inputs[2].default_value = .62; mp.inputs[3].default_value = puddle; mp.inputs[4].default_value = r; nt.links.new(n.outputs[0], mp.inputs[0]); nt.links.new(mp.outputs[0], b.inputs['Roughness'])
        f = nt.nodes.new('ShaderNodeTexNoise'); f.inputs['Scale'].default_value = 9; f.inputs['Detail'].default_value = 3; nt.links.new(geo.outputs['Position'], f.inputs['Vector']); u = nt.nodes.new('ShaderNodeBump'); u.inputs['Strength'].default_value = .25; u.inputs['Distance'].default_value = .05; nt.links.new(f.outputs[0], u.inputs['Height']); nt.links.new(u.outputs[0], b.inputs['Normal'])
    return lk.mat(name, col, r, tex=tex)
walk, road, lawn, curb = wet('walk', rgb(96, 96, 94), .55, .2), wet('road', rgb(34, 36, 40), .42, .07), wet('lawn', rgb(38, 48, 32), .9, .7), wet('curb', rgb(118, 116, 110), .5, .3)
lk.box((17, 1, 130), (-22, G - .5, 0), lawn); lk.box((4.6, 1.06, 190), (-32.3, G - .5, 0), walk); lk.box((.5, 1.1, 190), (-34.8, G - .5, 0), curb); lk.box((14, 1, 260), (-42, G - .62, 0), road); lk.box((.5, 1.1, 190), (-49.2, G - .5, 0), curb); lk.box((4.6, 1.06, 190), (-51.7, G - .5, 0), walk); lk.box((34, 1, 190), (-71, G - .5, 0), lawn)
line = lk.mat('line', rgb(186, 158, 74), .5)
for i in range(-3, 3): lk.box((.32, .02, 3.4), (-42, G - .11, i * 8 + 1), line)
w = bpy.context.scene.world; w.use_nodes = True; w.node_tree.nodes['Background'].inputs[0].default_value = (.35, .42, .62, 1); w.node_tree.nodes['Background'].inputs[1].default_value = float(o_.get('sky', .035))
def put(name, **k):
    if name in got: r = table[name].get('rest') or [0, 0, 0, 0, 0]; return at(got[name], *(list(r) + [0, 0])[:5], **k)
for n in ('ST_Lamp', 'ST_Tree', 'ST_Hydrant'): put(n)
if 'ST_Pole' in got: [at(got['ST_Pole'], -51.6, G, z) for z in (-21, 27)]
wire = lk.mat('wire', rgb(20, 20, 22), .6)
def run(a, b, r=.035): a, b = B(a), B(b); bpy.ops.mesh.primitive_cylinder_add(radius=r, depth=(b - a).length, location=(a + b) / 2, vertices=6); q = bpy.context.object; q.rotation_euler = (b - a).to_track_quat('Z', 'Y').to_euler(); q.data.materials.append(wire)
for x in (-1.9, 1.9): run((-51.6 + x, 17.72, -21), (-51.6 + x, 16.2, 3)); run((-51.6 + x, 16.2, 3), (-51.6 + x, 17.72, 27))
WARM, HONEY, PALE, BLUE = rgb(255, 190, 104), rgb(255, 172, 84), rgb(255, 222, 168), rgb(120, 156, 224)
def windows(name, z, on):
    t = table.get(name)
    for i, p in enumerate((t or {}).get('panes', [])):
        c = on[i % len(on)]; m = lk.mat('p', c, .3, glow=2.2) if c else lk.mat('p', rgb(12, 15, 21), .06); lk.box((.06, p[3], p[4]), (-66 + p[0], G + p[1], z + p[2]), m)
        if c: lk.lamp((-66 + 1.6, G + p[1], z + p[2]), 26, c, .6)
if 'ST_HomeA' in got:
    T1, T2 = table['ST_HomeA'].get('tints', [None, None]); at(got['ST_HomeA'], -66, G, -36, tint=T1); at(got['ST_HomeA'], -66, G, 13, tint=T2); windows('ST_HomeA', -36, [WARM, HONEY]); windows('ST_HomeA', 13, [HONEY, BLUE])
if 'ST_HomeB' in got:
    T1, T2 = table['ST_HomeB'].get('tints', [None, None]); at(got['ST_HomeB'], -66, G, -12, tint=T1); at(got['ST_HomeB'], -66, G, 38, tint=T2); windows('ST_HomeB', -12, [WARM, BLUE, PALE, None]); windows('ST_HomeB', 38, [WARM, None, None, HONEY])
crash = o_.get('crash', '1') == '1'; bar = o_.get('bar', 'both')
def car(name, extra, rest, lit=()):
    for n in [name] + extra:
        if n not in got: continue
        o = at(got[n], *rest)
        if n.endswith('Glass'): o.data.materials[0] = pane()
        if n in lit: o.data.materials[0] = glowing(o.data.materials[0], lit[n])
    return Matrix.Translation(B(rest[:3])) @ Matrix.Rotation(math.radians(rest[3]), 4, 'Z') @ Matrix.Rotation(math.radians(rest[4]), 4, 'X')
def world(m, p): q = m @ B(p); return (q[0], q[2], -q[1])
car('ST_Sedan', ['ST_CarGlass', 'ST_HeadLamps', 'ST_TailLamps'], table['ST_Sedan']['rest'])
q = table['ST_PatrolWreck' if crash else 'ST_Patrol']; r = list(q['rest']) + [q.get('roll', 0)] if 'car' not in o_ else vec('car', None); lit = {'ST_BarRed': 5 if bar in ('red', 'both') else .05, 'ST_BarBlue': 6 if bar in ('blue', 'both') else .05, 'ST_TailLamps': 1.6, 'ST_HeadLamps': 0 if crash else 14}
m = car('ST_PatrolWreck' if crash else 'ST_Patrol', (['ST_WreckGlass'] if crash else ['ST_CarGlass', 'ST_HeadLamps']) + ['ST_TailLamps', 'ST_BarRed', 'ST_BarBlue'], r, lit)
if bar in ('red', 'both'): lk.lamp(world(m, (-1.0, 5.15, .9)), 170, (1, .06, .04), .4)
if bar in ('blue', 'both'): lk.lamp(world(m, (1.0, 5.15, .9)), 260, (.08, .2, 1), .4)
if crash:
    lk.lamp(world(m, (.2, 4.4, -4.4)), 1100, (1, .42, .12), .9); lk.lamp(world(m, (.1, 3.0, -4.3)), 160, (1, .4, .1), .5)
    fm = bpy.data.materials.new('fire'); fm.use_nodes = True; nt = fm.node_tree; b = next(n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED'); b.inputs['Base Color'].default_value = (0, 0, 0, 1); tc = nt.nodes.new('ShaderNodeTexCoord'); n = nt.nodes.new('ShaderNodeTexNoise'); n.inputs['Scale'].default_value = 1.3; n.inputs['Detail'].default_value = 4; nt.links.new(tc.outputs['Object'], n.inputs['Vector']); lw = nt.nodes.new('ShaderNodeLayerWeight'); lw.inputs[0].default_value = .5; a = nt.nodes.new('ShaderNodeMath'); a.operation = 'SUBTRACT'; nt.links.new(n.outputs[0], a.inputs[0]); nt.links.new(lw.outputs['Facing'], a.inputs[1]); mr = nt.nodes.new('ShaderNodeMapRange'); mr.inputs[1].default_value = -.05; mr.inputs[2].default_value = .55; nt.links.new(a.outputs[0], mr.inputs[0]); nt.links.new(mr.outputs[0], b.inputs['Alpha']); cr = nt.nodes.new('ShaderNodeMix'); cr.data_type = 'RGBA'; cr.inputs[6].default_value = (1, .13, .02, 1); cr.inputs[7].default_value = (1, .62, .2, 1); nt.links.new(mr.outputs[0], cr.inputs[0]); nt.links.new(cr.outputs[2], b.inputs['Emission Color']); b.inputs['Emission Strength'].default_value = 1.6
    rng = np.random.default_rng(4)
    for i in range(22): p = (rng.normal(0, .75), 2.9 + rng.uniform(0, 1.9), -4.5 + rng.normal(0, .45)); f = (p[1] - 2.9) / 1.9; bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=3, radius=1, location=B(world(m, p))); q = bpy.context.object; q.scale = (.26 * (1.1 - f * .5), .26 * (1.1 - f * .5), .62 + .4 * f); q.rotation_euler = (rng.normal(0, .2), rng.normal(0, .2), rng.uniform(0, 6)); q.data.materials.append(fm); q.visible_shadow = False
else:
    for x in (-1.8, 1.8): l = lk.lamp(world(m, (x, 2.0, -7.3)), 1500, (1, .93, .8), .15, 'SPOT', to=world(m, (x, .6, -30))); l.data.spot_size = math.radians(55)
if 'nolamp' not in words:
    g = table.get('ST_Lamp', {}).get('glass') or [-36.2, 13.18, -2.5]; lk.lamp((g[0], g[1] - .25, g[2]), 2600, (1, .8, .52), .5); bpy.ops.mesh.primitive_cube_add(size=1, location=B(g)); q = bpy.context.object; q.scale = (.8, 1.3, .1); q.rotation_euler[2] = .6; q.data.materials.append(lk.mat('lg', rgb(255, 214, 150), glow=9)); q.visible_shadow = False
lk.lamp((-14, 5, -2.5), 90, (1, .7, .4), 1.5)
for i, s in enumerate((o_.get('shots') or '%s,%s,%s' % (o_.get('eye', '-13,4.6,-2.5'), o_.get('look', '-46,3,-17'), o_.get('fov', '33'))).split('/')): q = [float(x) for x in s.split(',')]; lk.shoot(OUT(i), q[:3], q[3:6], fov=q[6], **kw)
