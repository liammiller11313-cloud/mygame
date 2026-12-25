"""The first picture of the film with everything in it: this set, the living room behind the window, the game's own street, rain and lamps.
    python scene.py views.json name ...      a view: {"eye":, "look":, "fov":, "size":, "samples":, "exposure":, "bare": true (no rain)}"""
import json, math, os, sys, random, time
H = os.path.dirname(os.path.abspath(__file__)); R = os.path.join(H, '..', '..', 'film71', 'blend', 'ROOM'); sys.path[:0] = [R, os.path.join(R, '..', 'tool')]
import bpy, numpy as np, look, bake, room
from look import B, rgb, mat, box, lamp
from mathutils import Matrix, Vector
N = room.N; link = room.link
MINE = {'Siding', 'Foundation', 'House Side', 'Corner Board', 'Outer Casing', 'Shutter', 'Outer Sill', 'Dark Window', 'Gable', 'Roof', 'Barge Board', 'Attic Window', 'Gutter', 'Downpipe', 'Chimney', 'Flower Bed', 'Bush', 'Porch Floor', 'Porch Roof', 'Porch Beam', 'Porch Post', 'Porch Rail', 'Baluster', 'Porch Step', 'Porch Lantern', 'Path', 'Mailbox', 'Mailbox Post', 'Mailbox Flag', 'Tire', 'Bicycle', 'Saddle', 'Handlebar', 'House Number'}
STREET = os.path.join(H, '..', 'STREET', 'final')
def outside(f, v):
    grass = mat('grass', (.02, .03, .012, 1), .75); n = N(grass); a = n.noise(n.pos(), 9, 6, .75); b = n.noise(n.pos(), .7, 3); c = n.mix(n.rng(a, .3, .72), (.010, .018, .006, 1), (.052, .075, .028, 1)); n.color(n.mix(n.rng(b, .35, .7, 0, .55), c, (.05, .045, .022, 1))); n.bump(a, .16, .9); n.rough(n.rng(a, .3, .7, .45, .8))
    wet = mat('wet', (.012, .014, .018, 1), .04); road = mat('road', (.022, .023, .026, 1), .3); n = N(road); q = n.noise(n.pos(), 1.1, 5); n.rough(n.rng(q, .35, .65, .12, .6)); n.bump(n.noise(n.pos(), 14, 2), .01, .3)
    for p in f['parts']:
        x, y, z = p['cf'][0], p['cf'][1] - 4000, p['cf'][2]; k = p['n']
        out = x < -13.9 or k in ('Yard', 'House Side', 'Porch Floor', 'Chimney', 'Roof', 'Gable') or (z < -11.9 and (k.startswith('Porch') or k == 'Bench')) 
        if not out or y < -40 or k in MINE or (k == 'Bench' and z < -12) or k in ('Window Frame', 'Lamp On The Road', 'House Light', 'Rain', 'Splash', 'Drop') or p['a'] > .95: continue
        o = part(p); 
        if k in ('Lawn', 'Yard'): o.data.materials[0] = grass
        elif k == 'Road': o.data.materials[0] = road
        elif k == 'Puddle': o.data.materials[0] = wet
    lamp((-36.2, 13., -2.5), 6500, (1, .78, .50), .35, 'SPOT', to=(-36.2, 0, -2.5)).data.spot_size = math.radians(150); lamp((-35.4, 12.4, -2.5), 2600, (1, .78, .50), .5)
    lamp((-8.6, 7.35, -13), 330, (1, .75, .43), .16); lamp((-44, 26, -30), 16000, (.36, .52, 1), 8)
    if not v.get('bare'):
        rnd = random.Random(5); V, F = [], []; eye = v['eye']
        for i in range(2600):
            x, z, y, l = rnd.uniform(-46, -15.6), rnd.uniform(-26, 24), rnd.uniform(-1, 19), rnd.uniform(.3, .8); d = math.dist((x, y, z), eye)
            if d < 3: continue
            w = .0011 * d ** .8; a = B((x, y, z)); e = B((l * .05, -l, l * .04)); s = B((eye[2] - z, 0, x - eye[0])); s = s / s.length * w; k = len(V); V += [a - s, a + s, a + e + s, a + e - s]; F.append((k, k + 1, k + 2, k + 3))
        me = bpy.data.meshes.new('rain'); me.from_pydata(V, [], F); m = mat('rain', (.75, .82, .95, 1), .3); n = N(m); far = n.new('VectorMath', operation='DISTANCE'); n.L(n.pos(), far.inputs[0]); far.inputs[1].default_value = B((-36, 11, -2.5)); g = n.rng(far.outputs['Value'], 3, 26, .55, .07); n.p.inputs['Emission Color'].default_value = (.95, .88, .75, 1); n.L(g, n.p.inputs['Emission Strength']); n.p.inputs['Alpha'].default_value = .20; me.materials.append(m); o = link(bpy.data.objects.new('rain', me)); o.visible_shadow = o.visible_diffuse = o.visible_glossy = False
    # 42, as the game writes it on the board
    c = bpy.data.curves.new('42', 'FONT'); c.body = '42'; c.size = .78; c.align_x = 'CENTER'; c.align_y = 'CENTER'; c.materials.append(mat('gold', rgb(236, 206, 140), .5)); o = link(bpy.data.objects.new('42', c)); o.matrix_world = Matrix.Translation(B((-14.39, 5.7, -12.9))) @ Matrix.Rotation(-math.pi / 2, 4, 'Z') @ Matrix.Rotation(math.pi / 2, 4, 'X')
def part(p):
    k = p['n']; o = room.part(p, glow=(.75 if 'Window' in k else 5 if k == 'Porch Lamp' else 2.2)); return o
def scene(v):
    t0 = time.time(); bake.begin(2); room._mesh.clear(); room._mats.clear(); f = json.load(open(os.path.join(H, 'work', 't2.json')))['frames'][0]; got = {}
    if not v.get('house_only'):
        got = look.load([os.path.join(R, '..', s, 'final') for s in ('TABLE', 'CLOTH', 'WALLS')], hide={'Kernel', 'CurtainLBlown', 'CurtainRBlown'} | set(v.get('hide', []))); room.shell(); room.glass(f); room.bulb(1); room.people(f, got)
        for p in f['parts']:
            if (p['n'] in room.SHELL or p['n'].startswith('Kitchen')) and p['cf'][0] > -13.4 and p['n'] not in ('Pane', 'Sash Pane', 'Wire', 'Wire Post', 'Glow', 'Kitchen Light'): room.part(p)
        lamp((18, 5.3, 9.3), 90, (1, .77, .47), .3); lamp((17.5, 9, 5), 190, (1, .77, .5), .6)
        lamp((0, 7.42, -1), 1500, (1, .75, .46), .22); lamp((0, 8.3, 1), 330, (1, .78, .54), 3); lamp((-11.6, 3.85, 8.1), 300, (1, .66, .35), .25)
        if 'LR_LampShade' in got: room.glowing(got['LR_LampShade'], 1.25, (1, .72, .42))
    outside(f, v); mine = look.load([os.path.join(H, 'final', v.get('set', 'HOUSE1') + '.glb')], hide=set(v.get('hide', [])))
    for o in mine.values(): cull(o)
    w = bpy.context.scene.world; w.use_nodes = True; bg = w.node_tree.nodes['Background']; bg.inputs[0].default_value = (.20, .30, .62, 1); bg.inputs[1].default_value = .035; print('scene %.0f s' % (time.time() - t0), flush=True)
def cull(o):
    """A face seen from behind is not there, as in the game."""
    m = o.data.materials[0]; nt = m.node_tree
    if 'cull' in m: return
    m['cull'] = 1; b = next(n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED'); g = nt.nodes.new('ShaderNodeNewGeometry'); s = nt.nodes.new('ShaderNodeMath'); s.operation = 'SUBTRACT'; s.inputs[0].default_value = 1; nt.links.new(g.outputs['Backfacing'], s.inputs[1]); nt.links.new(s.outputs[0], b.inputs['Alpha'])
def main():
    V = json.load(open(sys.argv[1])); last = None
    for name in sys.argv[2:] or list(V):
        v = V[name]; key = (json.dumps(v.get('hide')), v.get('house_only'), v.get('bare'), v.get('set'), None if v.get('bare') else str(v['eye']))
        if key != last: scene(v); last = key
        out = os.path.join(H, 'pics', name + '.png'); look.shoot(out, v['eye'], v['look'], v.get('fov', 40), tuple(v.get('size', (1280, 720))), v.get('samples', 16), 2, v.get('exposure', .55))
if __name__ == '__main__': main()
