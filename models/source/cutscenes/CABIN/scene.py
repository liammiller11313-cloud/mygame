"""Where it is looked at: the block helicopter's outside round it (or HELI's), stand-ins on the seats, its own lamps, the night."""
import sys, os, math; H = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [H, os.path.join(H, 'tool')]
import bpy, look, numpy as np
from mathutils import Matrix, Vector
from stuff import C, R, go
HELI = os.path.join(H, '..', 'HELI', 'final')
VIEWS = dict(ride=((-11.05, 10.4, 6.15), (-7.05, 3.4, -6.35), 60), ridein=((-9.5, 8.2, 3.2), (-2.2, 5., -1.6), 42), board=((-17, 5.6, -7), (-2.5, 5.7, -.4), 26), boardaft=((-16, 5.5, 6), (-2.5, 5.6, -1.2), 26), door=((-7.6, 6.6, -.9), (1.5, 5.6, .2), 62), bulk=((-.3, 6.9, 3.6), (-.7, 6.0, -3.6), 62), rear=((-1.6, 6.9, -3.2), (.9, 5.6, 4.7), 66), cockpit=((0, 7.6, -4.2), (0, 5.4, -8.9), 70), cockl=((-6.5, 7.6, -5.2), (0, 6., -7), 50), floor=((-4.6, 6.2, -.9), (-1.2, 3.5, -.6), 55), nose=((-3.5, 8.6, -14), (0, 6.3, -6), 34), ceil=((-2.6, 5.2, -2.6), (1.2, 9.2, 2.4), 72), kit=((-.9, 7.1, .2), (-1.4, 6.9, -3.6), 50), net=((.9, 7.0, -.4), (1.0, 6.7, -3.5), 58), seat=((-1.6, 6.6, .6), (2.8, 4.9, -.6), 50), seatr=((-.9, 6.8, .7), (.4, 5.0, 4.6), 55), pilot=((-.4, 7.2, -7.6), (-.6, 5.6, -4.4), 72), dash=((0, 6.6, -6.3), (0, 5.95, -8.8), 60), under=((-7.4, 4.5, -.6), (2.5, 4.2, 1.0), 45))
def rgbm(name, c, rough=.6, metal=0, glow=0, alpha=1): m = look.mat(name, look.rgb(*c), rough, metal, glow); return m
def rows():
    for l in open(os.path.join(H, 'work', 'parts.txt')): 
        n, s, a, m, f = [q.strip() for q in l.rstrip('\n').split('|')]; yield n, [float(q) for q in s.split(',')], [float(q) for q in a.split(',')], m, f
INSIDE = ('Cockpit Floor', 'Instrument Panel', 'Glare Shield', 'Display', 'Console', 'Console Display', 'Cockpit Seat', 'Seat Armour', 'Harness', 'Cyclic', 'Cyclic Grip', 'Headrest', 'Collective', 'Collective Grip', 'Pedal', 'Headset', 'Overhead Console', 'Overhead Panel', 'Compass', 'Compass Face', 'Floor', 'Bulkhead', 'Rear Wall', 'Ceiling', 'Bench', 'Bench Back', 'Seat Tube', 'Seat Strut', 'Seat Belt', 'Wall Padding', 'Cargo Net', 'First Aid Kit', 'First Aid Cross', 'Extinguisher', 'Quilt', 'Ceiling Frame', 'Grab Rail', 'Seat Strap', 'Left Wall Lining')
COL = dict(OLIVE=(78, 85, 54), OLIVE_DARK=(52, 57, 38), OLIVE_LIGHT=(90, 97, 64), OLIVE_SHADE=(70, 76, 48), FRAME=(33, 36, 27), GUNMETAL=(46, 47, 50), STEEL=(128, 131, 136), BLACK=(20, 20, 22), BLADE=(30, 31, 33), AMBER=(226, 148, 44), WHITE=(230, 230, 226), CROSS=(188, 32, 28), CHROME=(196, 198, 202), NAV_WHITE=(255, 248, 236), NAV_RED=(255, 46, 40), FORMATION=(104, 136, 74), LENS=(230, 236, 240))
def block(n, s, a, m, f, own):
    ang = [math.radians(q) for q in (a[3:] + [0, 0, 0])[:3]]; at = C(*a[:3]) @ R(*ang); c, mt = (m.split() + [''])[:2]; mat = own.get(m) or own.setdefault(m, rgbm(m, COL.get(c, (80, 80, 80)), .5, 0, 2.2 if mt == 'Neon' else 0)); cyl = 'cyl' in f.split()
    if cyl: bpy.ops.mesh.primitive_cylinder_add(radius=.5, depth=1, vertices=24); at = at @ R(0, 0, math.pi / 2); s = [s[1], s[0], s[2]]
    elif 'ball' in f.split() or 'round' in f.split(): bpy.ops.mesh.primitive_uv_sphere_add(radius=.5, segments=16, ring_count=10)
    else: bpy.ops.mesh.primitive_cube_add(size=1)
    q = np.array([[1, 0, 0, 0], [0, 0, -1, 0], [0, 1, 0, 0], [0, 0, 0, 1]], float); M = q @ at @ np.diag([*s, 1]) @ q.T; o = bpy.context.object; o.matrix_world = Matrix(M.tolist()); o.data.materials.append(mat); o.name = n; return o
def hull(real=False):
    own = {}
    if real and os.path.exists(os.path.join(HELI, 'HELI1.glb')):
        look.load([HELI], hide=('Glass', 'MainRotor', 'TailRotor')); names = ('Cabin Light', 'Night Lamp', 'Formation Light')
        for r in rows():
            if r[0] in names: block(*r, own)
        return
    for r in rows():
        if r[0] in INSIDE or 'clear' in r[4] or 'Glass' in r[3] or r[2][2] > 9: continue
        block(*r, own)
def person(c, face, i):
    """An avatar's blocks. c: where it sits; face: the way it looks (degrees about y; 0 is toward -z)."""
    sk, sh, le = look.rgb(204, 160, 128), look.rgb(*[(70, 90, 130), (150, 96, 40), (60, 110, 80), (110, 70, 130), (140, 60, 50), (90, 100, 110)][i]), look.rgb(48, 50, 62); a = C(*c) @ R(0, math.radians(face), 0); sk, sh, le = (look.mat('p%d%d' % (i, j), q) for j, q in enumerate((sk, sh, le))); th = math.radians(face)
    def b(s, p, m): q = go(a, [p])[0]; look.box(s, tuple(q), m, th)
    b((2, 2, 1), (0, 1, 0), sh); b((1.2, 1.2, 1.2), (0, 2.6, 0), sk)
    for s in (-1, 1): b((.95, .95, 2), (s * .5, .45, -.8), le); b((.95, 1.15, .95), (s * .5, -.55, -1.35), le); b((.9, 2, .9), (s * 1.48, .95, -.15), sh)
SEATS = [((-3.05, 3.5, -2.45), 90), ((-3.05, 3.5, .75), 90), ((2.5, 4.4, -1.975), 90), ((2.5, 4.4, 1.025), 90), ((-1.5, 4.4, 4.1), 0), ((1.5, 4.4, 4.1), 0)]
def glow(o, k=1.6):
    m = o.data.materials[0].copy(); b = next(q for q in m.node_tree.nodes if q.type == 'BSDF_PRINCIPLED'); l = b.inputs['Base Color'].links; 
    if l: m.node_tree.links.new(l[0].from_socket, b.inputs['Emission Color'])
    b.inputs['Emission Strength'].default_value = k; o.data.materials.clear(); o.data.materials.append(m)
def shoot(objs, o, w):
    kw = dict(size=tuple(int(x) for x in o.get('size', '960x540').split('x')), samples=int(o.get('samples', 20)), threads=2, exposure=float(o.get('exposure', 0))); vec = lambda k, d: tuple(float(x) for x in o[k].split(',')) if k in o else d
    if 'studio' in w:
        c, r = look.studio(objs); a, up = math.radians(float(o.get('turn', 25))), math.radians(float(o.get('up', 15))); fov = 28; d = r / math.sin(math.radians(14)) * .82 * float(o.get('far', 1)); e = (c[0] + d * math.sin(a) * math.cos(up), c[1] + d * math.sin(up), c[2] + d * math.cos(a) * math.cos(up)); look.shoot(o.get('out'), vec('eye', e), vec('look', c), fov=float(o.get('fov', fov)), **kw); return
    if 'nohull' not in w: hull('real' in w)
    for i in [int(q) for q in o.get('sit', '').split(',') if q]: person(*SEATS[i], i)
    wd = bpy.context.scene.world; wd.use_nodes = True; wd.node_tree.nodes['Background'].inputs[0].default_value = (.35, .5, 1, 1); wd.node_tree.nodes['Background'].inputs[1].default_value = .10 if 'day' not in w else .9
    if 'nohull' not in w: look.box((200, .1, 200), (0, -.05, 0), look.mat('ground', look.rgb(70, 68, 64), .9))
    k = 1. if 'day' not in w else 1.6
    look.lamp((0, 8.95, .2), 230 * k, (1, .84, .63), .35); look.lamp((-3.9, 8.2, -.85), 90 * k, (1, .88, .7), .3, kind='SPOT', to=(-3.7, 3, -.85)).data.spot_size = 2.27; look.lamp((-30, 40, 10), 26000, (.6, .72, 1), 3); look.lamp((-14, 7, -6), 260 * float(o.get('fill', 1)), (.8, .86, 1), 3)
    if 'cock' in w: look.lamp((0, 8.7, -6.0), 60, (1, .9, .75), .4); look.lamp((0, 6.2, -8.1), 14, (.5, 1, .7), .4)
    for v in o.get('view', 'ride').split(','):
        e, l, f = VIEWS[v]; look.shoot(o['out'] if 'out' in o else os.path.join(H, 'work', v + '.png'), vec('eye', e), vec('look', l), fov=float(o.get('fov', f)), **kw)
