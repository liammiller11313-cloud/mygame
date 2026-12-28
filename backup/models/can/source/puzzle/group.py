"""group.py: from shapes in the kit's words to one group of the tower puzzles' things: a can with its cap and its band,
a key with its ring and its tag. Every piece is a mesh of its own, all of a group share one frame and one square of four
pictures.

    python build.py                 everything: shape, unwrap, pictures, final/<GROUP>.glb, final/pieces.json, check
    python build.py clay            the shape in plain colors -> work/clay_*.png
    python build.py paint           painted again on the same shape (the baked shadows are kept in work/)
    python build.py see front,back  pictures of the finished file -> work/see_*.png   (size=640x360 samples=16)

A group's build.py has: NAME, MOST (triangles), shape(), LOOKS, and CAMS {name: (eye, looks at, focal length)}.
It may have: HANDS (where hands polish), CLAY (plain colors), HIDE (pieces left out of its pictures), ANGLE, TRIES, PICTURE.

Kit axes: x as in the game, y toward whoever stands in front of the thing (the game's -Z), z up. The exporter turns them:
the file has the game's own axes, one unit is one stud, and 0, 0, 0 is the middle the thing has in the game
(TowerPuzzleThings, CAN and KEY; TowerPuzzleModels, FUSE, CASE and CABINET). GLOW names the pieces that are of one color and
shine there, GLASS the ones one looks through: neither has pictures in the game."""
import json, math, os, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
for _p in (os.path.join(HERE, '..'), os.path.join(HERE, '..', 'kit'), HERE):
    if _p not in sys.path: sys.path.insert(0, _p)
import numpy as np


def build(G, looks, paint=True, ss=2):
    import bpy, studio_bl as st, shape as sh, surface as su
    folder = os.path.dirname(os.path.abspath(G.__file__)); t = time.time(); st.reset(2)
    sh.begin(folder, G.NAME, 'Special'); G.shape(); sh.cull(); n = sh.count(); assert n <= G.MOST, f'{n} triangles, {G.MOST} are allowed'
    if not paint: return sh.to_plain() if hasattr(sh, 'to_plain') else plain()
    size = getattr(G, 'PICTURE', 1024); sh.pack(size, tries=getattr(G, 'TRIES', 90)); objs = sh.to_blender(getattr(G, 'ANGLE', 50)); print('shape and unwrap %.0f s' % (time.time() - t), flush=True)
    su.run(objs, looks, getattr(G, 'HANDS', ()), size, ss); lighten(folder, G.NAME); su.material(objs); rows = {}
    for o in objs:
        me = o.data; me.name = o.name; [me.attributes.remove(me.attributes[a]) for a in ('met', 'pid')]
        v = np.empty(len(me.vertices) * 3, np.float32); me.vertices.foreach_get('co', v); v = v.reshape(-1, 3)[:, (0, 2, 1)] * (1, 1, -1); lo, hi = v.min(0), v.max(0); r = lambda a: [round(float(c), 4) for c in a]
        rows[o.name] = dict(center=r((lo + hi) / 2), size=r(hi - lo), triangles=len(me.polygons), file=G.NAME)
    final = os.path.join(folder, 'final'); os.makedirs(final, exist_ok=True); [q.select_set(q in objs) for q in bpy.context.scene.objects]
    bpy.ops.export_scene.gltf(filepath=os.path.join(final, G.NAME + '.glb'), export_format='GLB', use_selection=True, export_yup=True, export_normals=True, export_texcoords=True, export_image_format='AUTO', export_animations=False, export_extras=False)
    lighter(os.path.join(final, G.NAME + '.glb'))
    for m in su.MAPS: os.replace(os.path.join(folder, f'{G.NAME}_{m}.png'), os.path.join(final, f'{G.NAME}_{m}.png'))
    open(os.path.join(final, 'pieces.json'), 'w').write('{\n' + ',\n'.join('  %s: %s' % (json.dumps(k), json.dumps(x)) for k, x in sorted(rows.items())) + '\n}\n')
    print('made in %.0f s, %.1f MB' % (time.time() - t, os.path.getsize(os.path.join(final, G.NAME + '.glb')) / 1e6), flush=True); return objs


def lighten(folder, name):
    """The same pictures in smaller files, where pillow is there."""
    try: from PIL import Image
    except ImportError: return
    import surface as su
    for m in su.MAPS: q = os.path.join(folder, f'{name}_{m}.png'); im = Image.open(q); im.load(); im.save(q, optimize=True)


def lighter(path):
    """The pictures in a finished .glb in fewer bytes: color and normals in steps of 2 of 255, metal and rough in steps of 4, which nobody sees and a file is a third smaller for. A second time changes nothing."""
    try: from PIL import Image
    except ImportError: return
    import io; sys.path.insert(0, os.path.join(HERE, '..', '..')); import pack
    doc, binary = pack.read(path); step = {i['bufferView']: 2 if i['name'].endswith(('_color', '_normal')) else 4 for i in doc['images']}; out = b''; was = os.path.getsize(path)
    for n, v in enumerate(doc['bufferViews']):
        a = v.get('byteOffset', 0); data = binary[a:a + v['byteLength']]
        if n in step: k = step[n]; im = io.BytesIO(); Image.fromarray(np.clip(np.round(np.array(Image.open(io.BytesIO(data))).astype(float) / k) * k, 0, 255).astype(np.uint8)).save(im, 'PNG', optimize=True); data = im.getvalue()
        out += b'\0' * (-len(out) % 4); v['byteOffset'], v['byteLength'] = len(out), len(data); out += data
    doc['buffers'] = [{'byteLength': len(out) + (-len(out) % 4)}]; pack.write(path, doc, out); print('%s: %.2f MB, was %.2f' % (os.path.basename(path), os.path.getsize(path) / 1e6, was / 1e6), flush=True)


def plain():
    """The shape as it is, not unwrapped."""
    import bpy, shape as sh
    objs = []
    for o in sh.NOW.objs.values(): o.met = [list(q) for q in o.uv]
    return sh.to_blender()


def stand(floor):
    """The studio for one thing that stands on a floor: a dark warm room, one flashlight-like key from the front, a cold rim, and something for metal to mirror."""
    import bpy; from mathutils import Vector
    s = bpy.context.scene; w = bpy.data.worlds.new('w'); s.world = w; w.use_nodes = True; b = w.node_tree.nodes['Background']; b.inputs[0].default_value = (.040, .032, .028, 1); b.inputs[1].default_value = .7
    def lamp(name, at, to, size, power, color):
        l = bpy.data.lights.new(name, 'AREA'); l.shape = 'RECTANGLE'; l.size, l.size_y = size; l.energy = power; l.color = color; o = bpy.data.objects.new(name, l); o.location = at; o.rotation_euler = (Vector(to) - Vector(at)).to_track_quat('-Z', 'Y').to_euler(); s.collection.objects.link(o)
    lamp('ST_Key', (2.6, 5.2, 4.2), (0, 0, 0), (1.7, 1.2), 260, (1.0, .90, .77)); lamp('ST_Rim', (-4.2, -2.6, 3.0), (0, 0, .1), (3.4, .8), 210, (.66, .80, 1.0)); lamp('ST_Side', (-4.4, 3.0, 1.4), (0, 0, 0), (2.2, 2.6), 70, (1.0, .84, .68)); lamp('ST_Back', (3.8, -3.6, 1.6), (0, 0, .2), (.8, 2.6), 110, (1.0, .70, .42))
    bpy.ops.mesh.primitive_plane_add(size=60, location=(0, 0, floor)); f = bpy.context.object; f.name = 'ST_Floor'; m = bpy.data.materials.new('ST_Floor'); m.use_nodes = True; n, l = m.node_tree.nodes, m.node_tree.links; b = n['Principled BSDF']
    a, r = n.new('ShaderNodeTexNoise'), n.new('ShaderNodeValToRGB'); a.inputs['Scale'].default_value = 9; a.inputs['Detail'].default_value = 9; r.color_ramp.elements[0].color = (.017, .0125, .0095, 1); r.color_ramp.elements[1].color = (.052, .039, .029, 1); r.color_ramp.elements[0].position = .32; r.color_ramp.elements[1].position = .74
    c = n.new('ShaderNodeTexCoord'); l.new(c.outputs['Object'], a.inputs['Vector']); l.new(a.outputs[0], r.inputs[0]); l.new(r.outputs[0], b.inputs['Base Color']); b.inputs['Roughness'].default_value = .78
    u = n.new('ShaderNodeBump'); u.inputs['Strength'].default_value = .35; u.inputs['Distance'].default_value = .02; l.new(a.outputs[0], u.inputs['Height']); l.new(u.outputs[0], b.inputs['Normal']); f.data.materials.append(m)


def shining(color, strength=1.0):
    """What the game's Neon looks like in a picture: a color that gives light. color: 0..255 as one sees it."""
    import bpy
    m = bpy.data.materials.new('Neon'); m.use_nodes = True; n = m.node_tree.nodes; n.clear(); e, o = n.new('ShaderNodeEmission'), n.new('ShaderNodeOutputMaterial'); m.node_tree.links.new(e.outputs[0], o.inputs[0])
    e.inputs[0].default_value = (*[((c / 255 + .055) / 1.055) ** 2.4 if c / 255 > .04045 else c / 255 / 12.92 for c in color], 1); e.inputs[1].default_value = strength; return m


def clear(color, dark=.45):
    """What the game's Glass looks like in a picture: half of what is behind it, in its color, and a sharp gleam."""
    import bpy
    m = bpy.data.materials.new('Glass'); m.use_nodes = True; n, l = m.node_tree.nodes, m.node_tree.links; n.clear(); c = [(q / 255) ** 2.2 for q in color]; t, g, f, x, o, d, y = [n.new(q) for q in ('ShaderNodeBsdfTransparent', 'ShaderNodeBsdfGlossy', 'ShaderNodeFresnel', 'ShaderNodeMixShader', 'ShaderNodeOutputMaterial', 'ShaderNodeBsdfDiffuse', 'ShaderNodeMixShader')]
    t.inputs[0].default_value = (*[1 - (1 - q) * .55 for q in c], 1); d.inputs[0].default_value = (*c, 1); y.inputs[0].default_value = dark * .4; g.inputs['Roughness'].default_value = .08; f.inputs[0].default_value = 1.5; l.new(t.outputs[0], y.inputs[1]); l.new(d.outputs[0], y.inputs[2]); l.new(f.outputs[0], x.inputs[0]); l.new(y.outputs[0], x.inputs[1]); l.new(g.outputs[0], x.inputs[2]); l.new(x.outputs[0], o.inputs[0]); return m


def shoot(out, cams, size=(640, 360), samples=16):
    import bpy; from mathutils import Vector
    s = bpy.context.scene; s.render.resolution_x, s.render.resolution_y = size; s.cycles.samples = samples; s.render.image_settings.file_format = 'PNG'; cam = bpy.data.objects.new('ST_Cam', bpy.data.cameras.new('c')); s.collection.objects.link(cam); s.camera = cam
    for name, (eye, to, lens) in cams.items():
        for f in [f for f in s.objects if f.name == 'ST_Floor']: f.hide_render = eye[2] < f.location[2]    # from below: nothing in the way
        cam.location = eye; cam.data.lens = lens; cam.data.clip_start = .01; cam.rotation_euler = (Vector(to) - Vector(eye)).to_track_quat('-Z', 'Y').to_euler(); s.render.filepath = f'{out}_{name}.png'; t = time.time(); bpy.ops.render.render(write_still=True); print(f'{name}: {time.time() - t:.0f} s', flush=True)


def load(folder, name, glow=None, glass=None):
    """The finished file as another program opens it, with what shines in the game shining."""
    import bpy
    had = set(bpy.context.scene.objects); bpy.ops.import_scene.gltf(filepath=os.path.join(folder, 'final', name + '.glb')); bpy.context.view_layer.update(); objs = [o for o in bpy.context.scene.objects if o not in had and o.type == 'MESH']
    for o in objs:
        for k, c in (glass or {}).items():
            if o.name.split('.')[0] == k: o.data.materials.clear(); o.data.materials.append(clear(c))
        for k, c in (glow or {}).items():
            if o.name.split('.')[0] == k: o.data.materials.clear(); o.data.materials.append(shining(c))
    return objs


def hide(G):
    """HIDE: pieces that are never seen together with the others."""
    import bpy
    for o in bpy.context.scene.objects:
        if o.name.split('.')[0] in getattr(G, 'HIDE', ()): o.hide_render = True


def main(G, looks):
    import bpy, studio_bl as st, shape as sh, surface as su
    a = [q for q in sys.argv[1:] if '=' not in q]; o = dict(q.split('=', 1) for q in sys.argv[1:] if '=' in q); what = a[0] if a else 'all'; folder = os.path.dirname(os.path.abspath(G.__file__)); size = tuple(int(q) for q in o.get('size', '640x360').split('x')); smp = int(o.get('samples', 16))
    GLASS = getattr(G, 'GLASS', {}); pick = lambda: {k: v for k, v in G.CAMS.items() if len(a) < 2 or k in a[1].split(',')}
    if what == 'clay':
        objs = build(G, None, False); c = su.flat_colours(looks); c.update(getattr(G, 'CLAY', {})); sh.clay(objs, c); [(q.data.materials.clear(), q.data.materials.append(shining(G.GLOW[q.name]))) for q in objs if q.name in G.GLOW]; [(q.data.materials.clear(), q.data.materials.append(clear(GLASS[q.name]))) for q in objs if q.name in GLASS]; hide(G); stand(G.FLOOR); shoot(os.path.join(folder, 'work', 'clay'), pick(), size, smp); return
    if what in ('all', 'paint'): build(G, looks)
    if what == 'count': build(G, None, False); return
    st.reset(2); load(folder, G.NAME, G.GLOW, GLASS); hide(G); stand(G.FLOOR); shoot(os.path.join(folder, 'work', 'see'), pick(), size, smp)
