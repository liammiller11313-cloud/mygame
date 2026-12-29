"""one.py: a map alone, to choose what of it goes into the picture.

  python -I one.py <Name> [top|look|both] [w=900] [s=16] [yaw=..] [width=..] [center=x,z]
top   the whole map from straight above with a grid in studs: read "center" and "width" off it
look  the piece that is chosen in maps.json, as the picture's camera sees it, from four sides
"""
import sys, os; H = os.path.dirname(os.path.abspath(__file__))+'/'; sys.path.insert(0, H)
import bpy, math, json, numpy as np, time
from mathutils import Vector
import mapmodel
from PIL import Image, ImageDraw, ImageFont
a = sys.argv[1:]; name = a[0]; what = next((x for x in a[1:] if '=' not in x), 'both'); o = dict(x.split('=') for x in a if '=' in x); OUT = o.get('out', H+'out/')
def config(name):
    c = json.load(open(o.get('cfg', H+'maps.json')))[name]; c = {k: v for k, v in c.items() if not k.startswith('_')}
    for k in ('yaw', 'width', 'cut'):
        if k in o: c[k] = float(o[k])
    if 'center' in o: c['center'] = [float(v) for v in o['center'].split(',')]
    return c
def scene():
    bpy.ops.wm.read_factory_settings(use_empty=True); mapmodel._M.clear(); mapmodel._solids.clear(); s = bpy.context.scene; s.render.engine = 'CYCLES'; s.cycles.device = 'CPU'; s.cycles.use_denoising = True; s.cycles.max_bounces = 4; s.render.threads_mode = 'FIXED'; s.render.threads = int(o.get('t', 2)); s.view_settings.view_transform = 'AgX'; s.view_settings.look = 'AgX - Medium High Contrast'
    w = bpy.data.worlds.new('w'); s.world = w; w.use_nodes = True; b = w.node_tree.nodes['Background']; b.inputs[0].default_value = (.55, .62, .75, 1); b.inputs[1].default_value = .7
    l = bpy.data.lights.new('sun', 'SUN'); l.energy = 3.2; l.angle = .05; l.color = (1, .9, .75); q = bpy.data.objects.new('sun', l); s.collection.objects.link(q); q.rotation_euler = (math.radians(48), 0, math.radians(-38)); return s
def shoot(s, f, w, h): s.render.resolution_x, s.render.resolution_y = int(w), int(h); s.cycles.samples = int(o.get('s', 16)); s.render.filepath = f; bpy.ops.render.render(write_still=True)
def font(n): return ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf', n) if os.path.exists('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf') else ImageFont.load_default(n)
C = config(name); F = OUT+name+'.json'; W = int(o.get('w', 900))
if what in ('top', 'both'):
    s = scene(); c = {**C, 'width': None, 'center': None, 'yaw': 0, 'outline': 'square', 'base': 'none', 'studs': False, 'edge_walls': True}; t = time.time(); m = mapmodel.Map(F, c); q = m.box[1]-m.box[0]; m.build(0, 0, 0, fit=(10, 10)); k = m.k; cam = bpy.data.cameras.new('c'); cam.type = 'ORTHO'; cam.ortho_scale = 10.6; cam.clip_end = 500; co = bpy.data.objects.new('c', cam); s.collection.objects.link(co); co.location = (0, 0, 100); s.camera = co; shoot(s, OUT+name+'_top.png', W, W)
    im = Image.open(OUT+name+'_top.png').convert('RGB'); d = ImageDraw.Draw(im); fo = font(max(12, W//60)); step = next(v for v in (20, 50, 100, 200, 500) if m.width/v < 14); sx = lambda X: W/2+(X-m.center[0])*k*W/10.6; sz = lambda Z: W/2+(Z-m.center[1])*k*W/10.6
    for i in range(-60, 61):
        for v, f in ((sx(i*step), 0), (sz(i*step), 1)):
            if 0 <= v < W: d.line([(v, 0), (v, W)] if not f else [(0, v), (W, v)], fill=(255, 255, 255) if i == 0 else (205, 200, 120), width=1); d.text((v+3, 2) if not f else (3, v+2), ('x ' if not f else 'z ')+str(i*step), fill=(255, 235, 90), font=fo, stroke_width=2, stroke_fill=(0, 0, 0))
    n = mapmodel.Map(F, C); g = n.fitted(n.c['fit']); h = g[0]/n.k/2; hz = g[1]/n.k/2; yy = math.radians(C.get('yaw', 0)); P = [(n.center[0]+u*math.cos(yy)-v*math.sin(yy), n.center[1]+u*math.sin(yy)+v*math.cos(yy)) for u, v in ((-h, -hz), (h, -hz), (h, hz), (-h, hz), (-h, -hz))]; d.line([(sx(x), sz(z)) for x, z in P], fill=(255, 60, 30), width=4); im.save(OUT+name+'_top.png')
    print(f'{name}: ground at {m.y:g}, ceiling {m.ceil}, {len(m.P)} parts of {len(m.d["parts"])} ({m.gone}), {len(m.cl)} buildings/trees/things; box {np.round(m.box[0]).tolist()} to {np.round(m.box[1]).tolist()}; piece: center {np.round(n.center).tolist()} width {n.width:g}; {time.time()-t:.0f} s')
    for (w_, i), p in sorted(m.guess.items(), key=lambda g: -len(g[1]))[:12]: print(f'   no shape in the file: {w_} {i} x{len(p)}, for example {p[0]}')
if what in ('look', 'both'):
    ims = []
    for q in ([0] if 'yaw' in o or o.get('n') == '1' else [0, 90, 180, 270]):
        s = scene(); t = time.time(); m = mapmodel.Map(F, {**C, 'yaw': C.get('yaw', 0)+q}); z = .36; ob = m.build(0, 0, z, fit=tuple(C.get('fit', (5.8, 4.65)))); bpy.ops.mesh.primitive_plane_add(size=60); g = bpy.data.materials.new('g'); g.use_nodes = True; g.node_tree.nodes['Principled BSDF'].inputs[0].default_value = (.36, .3, .22, 1); bpy.context.object.data.materials.append(g); build = time.time()-t
        cam = bpy.data.cameras.new('c'); cam.lens = 62; co = bpy.data.objects.new('c', cam); s.collection.objects.link(co); co.location = (0, -11.5, 9.2); co.rotation_euler = (Vector((0, .1, .75))-co.location).to_track_quat('-Z', 'Y').to_euler(); s.camera = co; f = OUT+f'{name}_yaw{int(C.get("yaw", 0)+q)}.png'; t = time.time(); shoot(s, f, W, W*.8); print(f'{name} yaw {C.get("yaw", 0)+q:g}: {int(m.used.sum())} parts, {len(ob)} meshes, {sum(len(x.data.polygons) for x in ob)} faces, built in {build:.1f} s, rendered in {time.time()-t:.0f} s {m.say}'); ims.append((f, C.get('yaw', 0)+q))
    if len(ims) == 4:
        sh = Image.new('RGB', (W*2, int(W*.8)*2)); d = ImageDraw.Draw(sh)
        for i, (f, q) in enumerate(ims): sh.paste(Image.open(f).convert('RGB'), (i % 2*W, i//2*int(W*.8))); d.text((i % 2*W+14, i//2*int(W*.8)+10), f'yaw {q:g}', fill=(255, 235, 90), font=font(26), stroke_width=3, stroke_fill=(0, 0, 0)); os.remove(f)
        sh.save(OUT+name+'_look.png')
