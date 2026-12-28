"""before_after_box.py: the fuse, its case and the junction box, laid of parts as the game does without the import, and out
of the packed file.

    python before_after_box.py <folder for the pictures> [scale=100 samples=64 only=box_before,box_after,...]

For each of the three a picture before and one after, with the same camera and the same light, and all six in
FUSE_CASE_BOX_before_after.png (1920 x 1080 at scale=100). close_fuse, close_case and close_box are the new ones alone. The
parts are read out of the rows of TowerPuzzleModels.lua, the meshes out of models/Puzzle-1.glb. The plate with the screen,
the lamp and the empty socket are the game's own and the same in both."""
import math, os, re, sys
HERE = os.path.dirname(os.path.abspath(__file__)); MODELS = os.path.join(HERE, '..', '..')
for p in (HERE, MODELS): sys.path.insert(0, p)
import group, before_after as ba
import bpy
from mathutils import Euler, Matrix, Vector
LUA = os.path.join(MODELS, '..', 'src', 'server', 'Round', 'Campaign', 'TowerPuzzleModels.lua')
ba.GLOW.update({'PZ_FuseWire': (255, 170, 60)}); GLASS = {'PZ_FuseGlass': (214, 158, 74)}
I = Matrix.Identity(4); TURN = ba.TURN; FONT = '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf'
SEAT = Matrix.Translation((0, 0, .713)); UP = Matrix.Translation((0, 0, 3.55))


def cframe(q): w = [float(v) for v in q.split(',')] + [0, 0, 0]; return Matrix.Translation(w[:3]) @ Euler([math.radians(v) for v in w[3:6]], 'ZYX').to_matrix().to_4x4()
def rows(name):
    text = open(LUA).read(); colors = {n: tuple(int(q) for q in c.split(',')) for n, c in re.findall(r'^local (\w+) = rgb\(([\d, ]+)\)', text, re.M)}; body = re.search(r'^local %s = \{\n(.*?)^\}' % name, text, re.M | re.S).group(1)
    for n, size, where, color, material, flag in re.findall(r'\{ "([^"]+)", V\(([^)]*)\), at\(([^)]*)\), (rgb\([^)]*\)|\w+), M\.(\w+)(?:, "([^"]*)")? \}', body): yield n, [float(q) for q in size.split(',')], cframe(where), colors[color] if color in colors else tuple(int(q) for q in re.findall(r'\d+', color)), material, flag.split()
def look(color, material, flags):
    if material == 'Neon': return group.shining(color, ba.SHINE)
    if 'glass' in flags: return group.clear(color)
    m = bpy.data.materials.new('part'); m.use_nodes = True; b = m.node_tree.nodes['Principled BSDF']; metal = material == 'Metal'; b.inputs['Base Color'].default_value = (*ba.linear(color), 1); b.inputs['Metallic'].default_value = .35 if metal else 0; b.inputs['Roughness'].default_value = .42 if metal else .8 if material == 'Rubber' else .35; return m
def part(size, where, color, material, flags, at):
    if 'cyl' in flags: bpy.ops.mesh.primitive_cylinder_add(vertices=48, radius=.5, depth=1); o = bpy.context.object; o.data.transform(Matrix.Rotation(math.pi / 2, 4, 'Y')); o.data.polygons.foreach_set('use_smooth', [len(p.vertices) == 4 for p in o.data.polygons])
    elif 'ball' in flags: bpy.ops.mesh.primitive_uv_sphere_add(segments=32, ring_count=16, radius=.5); o = bpy.context.object; bpy.ops.object.shade_smooth()
    else:
        bpy.ops.mesh.primitive_cube_add(size=1); o = bpy.context.object
        if 'wedge' in flags:                                        # full height at the back (+Z), nothing at the front
            for v in o.data.vertices:
                if v.co.z < 0 and v.co.y > 0: v.co.y = -.5
    o.matrix_world = at @ TURN @ where @ Matrix.Diagonal((*size, 1)); o.data.materials.append(look(color, material, flags)); return o
def lay(name, at, frame=I, only=None, but=()): [part(s, frame @ w, c, m, f, at) for n, s, w, c, m, f in rows(name) if (not only or n in only) and n not in but]
def words(text, at, size, color, place, lit=True, back=False):
    """Words on a face that looks at the reader: their middle `at` in the game's axes, no larger than `size`."""
    c = bpy.data.curves.new('w', 'FONT'); c.body = text; c.align_x = 'CENTER'; c.align_y = 'CENTER'; c.font = bpy.data.fonts.load(FONT, check_existing=True); o = bpy.data.objects.new('w', c); bpy.context.scene.collection.objects.link(o); bpy.context.view_layer.update(); k = min(size[0] / o.dimensions.x, size[1] / o.dimensions.y); o.data.materials.append(look(color, 'SmoothPlastic', ()) if lit else group.shining(color, .8))
    o.matrix_world = place @ TURN @ Matrix.Translation(at) @ Matrix.Rotation(math.pi, 4, 'Y') @ Matrix.Scale(k, 4)
def bar(at, size, color, place): part((*size, .004), Matrix.Translation(at), color, 'SmoothPlastic', (), place)


INK, WHITE, RED = (28, 26, 24), (236, 234, 228), (190, 32, 28)
def own(at):
    """What the game keeps: the plate, the screen, the lamp, the socket with its print, the words on the rail and the number."""
    part((1.8, 1.6, .1), Matrix.Translation((0, .35, -.5)), (30, 32, 34), 'SmoothPlastic', (), at); part((1.62, .544, .004), Matrix.Translation((0, .814, -.552)), (10, 14, 12), 'SmoothPlastic', (), at); words('NO FUSE', (0, .814, -.556), (1.2, .22), (255, 72, 60), at, False)
    part((.42, .42, .42), Matrix.Translation((.6, 1.47, 0)), (220, 40, 30), 'Neon', ('ball',), at); below = Matrix.Translation((0, .35 - 1.6 * .19, -.55)); lay('SOCKET', at, below); f = at @ TURN @ below @ TURN.inverted(); words('70A', (0, 0, -.103), (.5, .26), INK, f)
    for i in range(7): [bar((.81 - 1.62 * (.2 + i * .1), y, -.101), (.113, .03), INK, f) for y in (.236, -.236)]
    words('MAIN FUSE', (0, -.565, -.637), (1.5, .14), WHITE, at, False); words('JB-1', (.45, -.812, -.6135), (.7, .125), INK, at)
def danger(at, size, place): x, y, z = at; bar((x, y + size[1] * .27, z), (size[0], size[1] * .46), RED, place); words('DANGER', (x, y + size[1] * .27, z - .004), (size[0] * .8, size[1] * .27), WHITE, place); words('HIGH VOLTAGE', (x, y - size[1] * .22, z - .004), (size[0] * .84, size[1] * .24), INK, place)


def old_box(at):
    lay('CABINET', at); lay('PLATES', at); hinge = cframe('1.05, 0, -0.6, 0, 12, 0'); lay('DOOR', at, hinge); lay('FITTINGS', at); own(at); danger((-.45, -.87, -.612), (.84, .32), at); words('240 V   60 HZ', (.45, -.97, -.612), (.7, .07), INK, at)
    for s in range(8): bar((1.06 - 2.12 * (s * 2 + 1) / 16, 1.205, -.822), (.1325, .09), (236, 190, 36), at)
    d = at @ TURN @ hinge @ TURN.inverted(); words('WIRING DIAGRAM', (1, .83, -.102), (1.05, .09), INK, d); bar((1.36, .5, -.102), (.29, .19), INK, d); bar((.86, .51, -.102), (.72, .026), INK, d); bar((1.04, .52, -.104), (.17, .12), RED, d)
    for i in range(4): x = 1.6 - 1.2 * (.611 + i * .0955); bar((x, .43, -.102), (.026, .2), INK, d); bar((x, .30, -.103), (.086, .086), (255, 170, 60), d)
    words('LAMPS 1 TO 4', (1, .16, -.102), (1.0, .08), INK, d); bar((1, -.495, -.192), (1.04, .57), (236, 230, 214), d); words('SERVICE LOG', (1, -.31, -.196), (.8, .09), INK, d)
    for i in range(4): y = -.21 - .57 * (.42 + i * .14) + .0; bar((1.32, y + .02, -.196), (.27, .028), (150, 144, 130), d); bar((.86, y + .02, -.196), (.5 - i % 2 * .12, .028), (150, 144, 130), d)
def meshes(places):
    ba.meshes(places)
    for o in bpy.context.scene.objects:
        n = o.name.split('.')[0]
        if n in GLASS: o.data.materials.clear(); o.data.materials.append(group.clear(GLASS[n]))
def drop(*names): [bpy.data.objects.remove(o) for o in list(bpy.context.scene.objects) if o.name.split('.')[0] in names]
def new_box(at, mount='Face', side=1): meshes({'BOX': at}); drop(*(['PZ_BoxDoorL', 'PZ_BoxPapersL', 'PZ_BoxPipeR'] + (['PZ_BoxStand'] if mount == 'Face' else ['PZ_BoxPipeL']))); own(at)
def old_case(at):
    lay('CASE', at); hinge = cframe('0, 0.59, 0.85, 102, 0, 0'); lay('LID', at, hinge); words('SPARES', (0, .255, -.835), (1.0, .28), (236, 206, 90), at, False); f = at @ TURN @ hinge @ cframe('0, -0.04, -0.92, -90, 0, 0') @ TURN.inverted(); words('FUSE, 70A', (0, .11, -.02), (.78, .2), INK, f); words('QTY 3', (0, -.11, -.02), (.6, .16), INK, f); lay('FUSE', at @ SEAT)
def wall(at):
    """The generator's housing behind the box."""
    part((14, 9, .2), Matrix.Translation((0, 0, .58)), (150, 98, 32), 'SmoothPlastic', (), at)


CAMS = {'box': ((-.5, 8.6, 4.4), (.95, 0, 3.80), 61), 'fuse': ((.50, 2.55, 1.35), (0, 0, .22), 62), 'case': ((1.5, 4.7, 3.7), (.0, -.15, .84), 54), 'close_box': ((-1.6, 6.0, 4.5), (.60, .1, 3.72), 48), 'close_case': ((1.5, 4.9, 3.2), (.03, -.2, .98), 53), 'close_fuse': ((.42, 2.2, 1.15), (0, 0, .23), 62), 'stand': ((-2.2, 9.6, 4.2), (.75, 0, 2.55), 44), 'mirrored': ((.7, 8.6, 4.35), (-.62, 0, 3.62), 66)}
LIE = Matrix.Translation((0, 0, .24))
def lamps(name):
    """The box hangs higher than the things on the ground: the lamps go up with it."""
    if 'box' in name or name in ('stand', 'mirrored'):
        for o in bpy.context.scene.objects:
            if o.type == 'LIGHT': o.location = o.location * 1.75 + Vector((0, 0, 2.2)); o.data.energy *= 3.0
SCENES = {'box_before': lambda: (old_box(UP), wall(UP)), 'box_after': lambda: (new_box(UP), wall(UP)), 'fuse_before': lambda: lay('FUSE', LIE), 'fuse_after': lambda: meshes({'FUSE': LIE}), 'case_before': lambda: old_case(I), 'case_after': lambda: meshes({'CASE': I, 'FUSE': SEAT}),
          'close_box': lambda: (new_box(UP), wall(UP)), 'close_case': lambda: meshes({'CASE': I, 'FUSE': SEAT}), 'close_fuse': lambda: meshes({'FUSE': LIE}), 'stand': lambda: new_box(UP, 'Ground')}
SIZE = {'box': (960, 620), 'fuse': (480, 460), 'case': (480, 460)}


def main():
    o = dict(q.split('=', 1) for q in sys.argv[1:] if '=' in q); out = os.path.abspath([q for q in sys.argv[1:] if '=' not in q][0]); os.makedirs(out, exist_ok=True); k, n, only = int(o.get('scale', 100)) / 100, int(o.get('samples', 64)), o.get('only', ','.join(SCENES)).split(',')
    for name in only:
        cam = name if name in CAMS else name.split('_')[0]; size = SIZE.get(cam, (1920, 1080)); ba.scene(); SCENES[name](); lamps(name); group.shoot(os.path.join(out, 'x'), {name: CAMS[cam]}, (int(size[0] * k), int(size[1] * k)), n); os.replace(os.path.join(out, f'x_{name}.png'), os.path.join(out, name + '.png'))
    if all(os.path.exists(os.path.join(out, f'{q}_{w}.png')) for q in SIZE for w in ('before', 'after')): beside(out, k)


def beside(out, k):
    from PIL import Image, ImageDraw, ImageFont
    s = lambda v: int(v * k); im = Image.new('RGB', (s(1920), s(1080)), (12, 10, 9)); d = ImageDraw.Draw(im); f = ImageFont.truetype(FONT, max(9, s(30)))
    for x, w in ((0, 'before'), (960, 'after')):
        for q, (a, b) in {'box': (0, 0), 'case': (0, 620), 'fuse': (480, 620)}.items(): im.paste(Image.open(os.path.join(out, f'{q}_{w}.png')).convert('RGB').resize((s(SIZE[q][0]), s(SIZE[q][1]))), (s(x + a), s(b)))
        d.line([(s(x), s(620)), (s(x + 960), s(620))], (12, 10, 9), max(1, s(4))); d.line([(s(x + 480), s(620)), (s(x + 480), s(1080))], (12, 10, 9), max(1, s(4))); d.text((s(x + 36), s(32)), w.upper(), (232, 222, 204), f, stroke_width=max(1, s(3)), stroke_fill=(12, 10, 9))
    d.line([(s(960), 0), (s(960), s(1080))], (12, 10, 9), max(2, s(8))); im.save(os.path.join(out, 'FUSE_CASE_BOX_before_after.png'))


if __name__ == '__main__': main()
