"""before_after.py: the can and the key, laid of parts as the game does without the import, and out of the packed file.

    python before_after.py <folder for the pictures> [scale=100 samples=64 only=before,after,can,key]

Four pictures: before.png and after.png with the same camera and the same light, can.png and key.png close by; and the
first two side by side in GAS_CAN_AND_KEY_before_after.png (1920 x 1080 at scale=100). The parts are read out of the rows
CAN and KEY of TowerPuzzleThings.lua, the meshes out of models/Puzzle-1.glb with what shines in the game shining."""
import math, os, re, sys
HERE = os.path.dirname(os.path.abspath(__file__)); MODELS = os.path.join(HERE, '..', '..')
for p in (HERE, MODELS): sys.path.insert(0, p)
import group, pack_puzzle, studio_bl as st
import bpy
from mathutils import Euler, Matrix, Vector
THINGS = os.path.join(MODELS, '..', 'src', 'server', 'Round', 'Campaign', 'TowerPuzzleThings.lua')
GLOW = {'PZ_CanBand': (255, 170, 60), 'PZ_KeyTag': (255, 122, 36)}
SHINE = 1.15
# Where they stand in the picture, in the kit's axes: the can behind, the key before it.
TOGETHER = {'CAN': Matrix.Translation((.06, 0, .80)) @ Matrix.Rotation(math.radians(8), 4, 'Z'), 'KEY': Matrix.Translation((.19, 1.02, .09)) @ Matrix.Rotation(math.radians(-7), 4, 'Z')}
ALONE = {'CAN': Matrix.Translation((0, 0, .80)), 'KEY': Matrix.Translation((0, 0, .09))}
TURN = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))  # the game's axes -> Blender's
linear = lambda c: tuple(((q / 255 + .055) / 1.055) ** 2.4 if q > 10 else q / 255 / 12.92 for q in c)


def rows(name):
    text = open(THINGS).read(); colors = {n: tuple(int(q) for q in c.split(',')) for n, c in re.findall(r'^local (\w+) = rgb\(([\d, ]+)\)', text, re.M)}
    body = re.search(r'^local %s = \{\n(.*?)^\}' % name, text, re.M | re.S).group(1)
    for size, where, color, material, flag in re.findall(r'\{ "[^"]+", V\(([^)]*)\), at\(([^)]*)\), (\w+), M\.(\w+)(?:, "(\w+)")? \}', body):
        w = [float(q) for q in where.split(',')] + [0, 0, 0]
        yield [float(q) for q in size.split(',')], w[:3], w[3:6], colors[color], material, flag


def parts(name, at):
    for size, where, turn, color, material, flag in rows(name):
        if flag == 'cyl': bpy.ops.mesh.primitive_cylinder_add(vertices=48, radius=.5, depth=1); o = bpy.context.object; o.data.transform(Matrix.Rotation(math.pi / 2, 4, 'Y')); o.data.polygons.foreach_set('use_smooth', [len(p.vertices) == 4 for p in o.data.polygons])
        else: bpy.ops.mesh.primitive_cube_add(size=1); o = bpy.context.object
        o.matrix_world = at @ TURN @ Matrix.Translation(where) @ Euler([math.radians(q) for q in turn], 'ZYX').to_matrix().to_4x4() @ Matrix.Diagonal((*size, 1))
        if material == 'Neon': m = group.shining(color, SHINE)
        else: m = bpy.data.materials.new('part'); m.use_nodes = True; b = m.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value = (*linear(color), 1); b.inputs['Metallic'].default_value = .35 if material == 'Metal' else 0; b.inputs['Roughness'].default_value = .42 if material == 'Metal' else .35
        o.data.materials.append(m)


def meshes(places):
    had = set(bpy.context.scene.objects); bpy.ops.import_scene.gltf(filepath=pack_puzzle.OUT); bpy.context.view_layer.update(); new = [o for o in bpy.context.scene.objects if o not in had]
    of = {n: k for k, d in {g[0]: __import__('json').load(open(os.path.join(HERE, g[0], 'final', 'pieces.json'))) for g in pack_puzzle.GROUPS}.items() for n in d}; origin = {g[0]: g[2] for g in pack_puzzle.GROUPS}
    for o in new:
        if o.type != 'MESH': continue
        n = o.name.split('.')[0]; g = of[n]
        if g not in places: bpy.data.objects.remove(o); continue
        x, y, z = origin[g]; w = o.matrix_world.copy(); o.parent = None; o.matrix_world = places[g] @ Matrix.Translation((-x, z, -y)) @ w
        if n in GLOW: o.data.materials.clear(); o.data.materials.append(group.shining(GLOW[n], SHINE))


def scene():
    st.reset(2); group.stand(0)
    for l in bpy.data.lights: l.energy *= 1.7 if l.name != 'ST_Rim' else 1.0
CAMS = {'both': ((.60, 6.6, 3.55), (.0, .36, .70), 92), 'can': ((2.05, 5.2, 2.35), (.0, 0, .84), 55), 'key': ((.42, 2.35, 1.95), (-.20, -.03, .06), 60)}


def main():
    o = dict(q.split('=', 1) for q in sys.argv[1:] if '=' in q); out = os.path.abspath([q for q in sys.argv[1:] if '=' not in q][0]); os.makedirs(out, exist_ok=True); k, n, only = int(o.get('scale', 100)) / 100, int(o.get('samples', 64)), o.get('only', 'before,after,can,key').split(',')
    def shot(name, cam, size): group.shoot(os.path.join(out, 'x'), {name: CAMS[cam]}, (int(size[0] * k), int(size[1] * k)), n); os.replace(os.path.join(out, f'x_{name}.png'), os.path.join(out, name + '.png'))
    if 'before' in only: scene(); [parts(g, TOGETHER[g]) for g in ('CAN', 'KEY')]; shot('before', 'both', (960, 1080))
    if 'after' in only: scene(); meshes(TOGETHER); shot('after', 'both', (960, 1080))
    if 'can' in only: scene(); meshes({'CAN': ALONE['CAN']}); shot('can', 'can', (1920, 1080))
    if 'key' in only: scene(); meshes({'KEY': ALONE['KEY']}); shot('key', 'key', (1920, 1080))
    if all(os.path.exists(os.path.join(out, q + '.png')) for q in ('before', 'after')): beside(out)


def beside(out):
    from PIL import Image, ImageDraw, ImageFont
    a, b = [Image.open(os.path.join(out, q + '.png')).convert('RGB') for q in ('before', 'after')]; w, h = a.size; im = Image.new('RGB', (w * 2, h)); im.paste(a, (0, 0)); im.paste(b, (w, 0)); d = ImageDraw.Draw(im); size = max(10, h // 36)
    try: f = ImageFont.truetype('DejaVuSans-Bold.ttf', size)
    except OSError: f = ImageFont.load_default(size)
    e = h // 30; d.text((e, e), 'BEFORE', (214, 202, 184), f); d.text((w * 2 - e, e), 'AFTER', (214, 202, 184), f, anchor='ra'); d.line([(w, 0), (w, h)], (12, 10, 9), max(2, h // 270)); im.save(os.path.join(out, 'GAS_CAN_AND_KEY_before_after.png'))


if __name__ == '__main__': main()
