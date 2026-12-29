"""mapmodel: the list mapread wrote, as a small model in Blender.

  import mapmodel; m = mapmodel.Map('out/Zombieville.json', cfg); objs = m.build(x, y, z, fit=(5.8, 4.6))

All of a map's parts end up in one mesh for each material, with the color of each part painted on its points, so
that thousands of parts cost Blender no more than a dozen. Studs are measured as Roblox does (X right, Y up, Z back);
the model's own units are those of the picture (k of them to a stud), and textures are measured in THOSE: bricks as
small as they really are would be a tenth of a pixel, so a brick is as large as a hand would paint it on a model.

What cfg may hold is written down in maps.json's own first lines.
"""
import json, math, random, re
import numpy as np, bpy, bmesh
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from mathutils.geometry import convex_hull_2d

DEF = dict(center=None, width=None, yaw=0, outline='round', off=[], cut=None, open='auto', ground=None, hide=[], only=None, edge_walls='auto', studs=None, stud=.21, base='earth',
           meshes={}, textures={}, colors=[], lit=.22, glow=0, bright=1.0, drop_under=6, lift=1.0, cap=(74, 58, 30), least=0, tall=1.0, lamps=1.2, bricks=1.0, fit=(5.8, 4.65), seed=1, keep=[], halves='whole')
HIDE = [r'^FL_', r'spawn', r'^kill', r'hitbox|trigger|invisible|boundary|barrier|killbrick']
# classic meshes that hundreds of old levels share; the file only holds their number. size = as large as they are at Scale 1
MESHES = {'1033714': dict(shape='Cone', size=[1, 1.5, 1]), '9856898': dict(shape='Block', size=[1, 1, 1]), '3270017': dict(shape='Ring', size=[2, 2, .3])}
WORDS = [(r'brick', 'Brick'), (r'cobble', 'Cobblestone'), (r'plank|floorboard', 'WoodPlanks'), (r'wood', 'Wood'), (r'grass', 'Grass'), (r'concrete|asphalt|road', 'Concrete'), (r'stud', 'Studs'),
         (r'wall ?paper', 'Wallpaper'), (r'carpet|fabric', 'Fabric'), (r'metal|steel|iron', 'Metal'), (r'shingle|tile', 'Tiles'), (r'stone|rock', 'Rock')]

def lin(c): c = np.asarray(c, float)/255; return np.where(c <= .04045, c/12.92, ((c+.055)/1.055)**2.4)
def digits(s): m = re.search(r'(\d{4,})', s or ''); return m.group(1) if m else (s or '')

# ---------------------------------------------------------------- the shapes, one stud large around their middle
def _box(): return [(x, y, z) for x in (-.5, .5) for y in (-.5, .5) for z in (-.5, .5)], [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
def _wedge(): return [(-.5, -.5, -.5), (.5, -.5, -.5), (.5, -.5, .5), (-.5, -.5, .5), (-.5, .5, .5), (.5, .5, .5)], [(0, 1, 2, 3), (3, 2, 5, 4), (1, 0, 4, 5), (0, 3, 4), (1, 5, 2)]
def _corner(): return [(-.5, -.5, -.5), (.5, -.5, -.5), (.5, -.5, .5), (-.5, -.5, .5), (.5, .5, -.5)], [(0, 1, 2, 3), (1, 0, 4), (2, 1, 4), (0, 3, 4), (3, 2, 4)]
def _cyl(n, r2=.5, ax=0):
    v = [(-.5, .5*math.cos(t), .5*math.sin(t)) for t in [i*2*math.pi/n for i in range(n)]] + [(.5, r2*math.cos(t), r2*math.sin(t)) for t in [i*2*math.pi/n for i in range(n)]]
    f = [(i, (i+1) % n, (i+1) % n+n, i+n) for i in range(n)] + [tuple(range(n-1, -1, -1)), tuple(range(n, 2*n))]
    if ax == 1: v = [(-y, x, z) for x, y, z in v]
    return v, f
def _cone(n): v = [(.5*math.cos(t), -.5, -.5*math.sin(t)) for t in [i*2*math.pi/n for i in range(n)]] + [(0, .5, 0)]; return v, [(i, (i+1) % n, n) for i in range(n)] + [tuple(range(n-1, -1, -1))]
def _ball(n, m):
    v = [(0, .5, 0)] + [(.5*math.sin(a)*math.cos(b), .5*math.cos(a), -.5*math.sin(a)*math.sin(b)) for a in [math.pi*j/m for j in range(1, m)] for b in [2*math.pi*i/n for i in range(n)]] + [(0, -.5, 0)]; q = lambda j, i: 1+(j-1)*n+i % n
    return v, [(0, q(1, i), q(1, i+1)) for i in range(n)] + [(q(j, i), q(j+1, i), q(j+1, i+1), q(j, i+1)) for j in range(1, m-1) for i in range(n)] + [(len(v)-1, q(m-1, i+1), q(m-1, i)) for i in range(n)]
def _pyramid(): return [(-.5, -.5, -.5), (.5, -.5, -.5), (.5, -.5, .5), (-.5, -.5, .5), (0, .5, 0)], [(0, 1, 2, 3), (1, 0, 4), (2, 1, 4), (3, 2, 4), (0, 3, 4)]
def _prism(): return [(-.5, -.5, -.5), (.5, -.5, -.5), (.5, -.5, .5), (-.5, -.5, .5), (-.5, .5, 0), (.5, .5, 0)], [(0, 1, 2, 3), (1, 0, 4, 5), (3, 2, 5, 4), (0, 3, 4), (2, 1, 5)]
def _ring(n=20, m=8, r=.18):
    v = [((.5-r+r*math.cos(b))*math.cos(a), (.5-r+r*math.cos(b))*math.sin(a), .5*math.sin(b)) for a in [2*math.pi*i/n for i in range(n)] for b in [2*math.pi*j/m for j in range(m)]]
    return v, [(i*m+j, (i+1) % n*m+j, (i+1) % n*m+(j+1) % m, i*m+(j+1) % m) for i in range(n) for j in range(m)]
SHAPES = {'Block': _box(), 'Wedge': _wedge(), 'CornerWedge': _corner(), 'Pyramid': _pyramid(), 'Prism': _prism(), 'Ring': _ring(), 'Cylinder': _cyl(28), 'Cylinder8': _cyl(8), 'CylinderY': _cyl(28, ax=1), 'CylinderY8': _cyl(8, ax=1),
          'Ball': _ball(24, 14), 'Ball8': _ball(10, 6), 'Cone': _cone(24), 'Cone8': _cone(8), 'Head': _cyl(24, ax=1)}
SMOOTH = {'Cylinder', 'Cylinder8', 'CylinderY', 'CylinderY8', 'Ball', 'Ball8', 'Cone', 'Cone8', 'Ring', 'Head'}
def _outward(v, f):
    "every face looking away from the middle (all these shapes are convex but the ring, which is written right)"
    v = np.array(v); return [t if np.dot(np.cross(v[t[1]]-v[t[0]], v[t[2]]-v[t[1]]), v[list(t)].mean(0)) >= 0 else tuple(reversed(t)) for t in f]
class Tmpl:
    def __init__(s, name):
        v, f = SHAPES[name]; f = f if name == 'Ring' else _outward(v, f); s.v = np.array(v, float); s.f = f; s.loop = np.array([i for t in f for i in t]); s.n = np.array([len(t) for t in f]); ax = []
        for t in f:
            p = s.v[list(t)]; n = np.abs(np.cross(p[1]-p[0], p[2]-p[1])); a = int(n.argmax()); ax += [((2, 1), (0, 2), (0, 1))[a]]*len(t)
        s.ax = np.array(ax); s.smooth = name in SMOOTH; s.flat = np.array([s.smooth and len(t) <= 4 for t in f])
_T = {}
def tmpl(n):
    if n not in _T: _T[n] = Tmpl(n)
    return _T[n]

# ---------------------------------------------------------------- materials that are known by the size of a hand
_M = {}
def surface(kind, bright=1.0, glow=0, bricks=1.0):
    key = (kind, bright, glow, bricks)
    if key in _M: return _M[key]
    m = bpy.data.materials.new('map '+kind); m.use_nodes = True; nt = m.node_tree; N, L = nt.nodes, nt.links; b = N['Principled BSDF']
    at = N.new('ShaderNodeAttribute'); at.attribute_name = 'paint'; col = at.outputs['Color']; uv = N.new('ShaderNodeUVMap').outputs[0]; ob = N.new('ShaderNodeTexCoord').outputs['Object']
    def mth(op, a, c=None, d=None):
        n = N.new('ShaderNodeMath'); n.operation = op
        for i, q in enumerate((a, c, d)):
            if q is None: continue
            if isinstance(q, (int, float)): n.inputs[i].default_value = q
            else: L.new(q, n.inputs[i])
        return n.outputs[0]
    def noise(sc, det=6, vec=ob, dist=0): t = N.new('ShaderNodeTexNoise'); t.inputs['Scale'].default_value = sc; t.inputs['Detail'].default_value = det; t.inputs['Distortion'].default_value = dist; L.new(vec, t.inputs['Vector']); return t.outputs['Fac']
    def dark(c, f): "a color times a number"; n = N.new('ShaderNodeVectorMath'); n.operation = 'SCALE'; L.new(c, n.inputs[0]); (L.new(f, n.inputs['Scale']) if not isinstance(f, (int, float)) else setattr(n.inputs['Scale'], 'default_value', f)); return n.outputs[0]
    def mix(f, a, c): n = N.new('ShaderNodeMix'); n.data_type = 'RGBA'; (L.new(f, n.inputs[0]) if not isinstance(f, (int, float)) else setattr(n.inputs[0], 'default_value', f)); [L.new(q, n.inputs[i]) if not isinstance(q, tuple) else setattr(n.inputs[i], 'default_value', (*q, 1)) for i, q in ((6, a), (7, c))]; return n.outputs[2]
    def bump(h, s=.4, d=.012): n = N.new('ShaderNodeBump'); n.inputs['Strength'].default_value = s; n.inputs['Distance'].default_value = d; L.new(h, n.inputs['Height']); L.new(n.outputs[0], b.inputs['Normal'])
    def span(x, lo, hi): "0..1 of a noise to lo..hi"; n = N.new('ShaderNodeMapRange'); n.inputs[1].default_value = .3; n.inputs[2].default_value = .7; n.inputs[3].default_value = lo; n.inputs[4].default_value = hi; L.new(x, n.inputs[0]); return n.outputs[0]
    def brick(w, h, mortar, freq=2): t = N.new('ShaderNodeTexBrick'); t.inputs['Scale'].default_value = 1; t.inputs['Brick Width'].default_value = w; t.inputs['Row Height'].default_value = h; t.inputs['Mortar Size'].default_value = mortar; t.inputs['Mortar Smooth'].default_value = .2; t.offset_frequency = freq; t.inputs['Color1'].default_value = (0, 0, 0, 1); t.inputs['Color2'].default_value = (1, 1, 1, 1); t.inputs['Mortar'].default_value = (0, 0, 0, 1); L.new(uv, t.inputs['Vector']); return t
    rough, metal, k = .55, 0, kind
    if k == 'Brick':
        t = brick(.19*bricks, .072*bricks, .009*bricks); tone = span(t.outputs['Color'], .78, 1.16); col = mix(t.outputs['Fac'], dark(col, tone), mix(.62, col, (.42, .36, .30))); bump(mth('SUBTRACT', 1, t.outputs['Fac']), .7, .01); rough = .82
    elif k in ('Wood', 'WoodPlanks'):
        mp = N.new('ShaderNodeMapping'); mp.inputs['Scale'].default_value = (3, 34, 1); L.new(uv, mp.inputs['Vector']); g = noise(1.6, 8, mp.outputs[0], .8); col = dark(col, span(g, .72, 1.18)); rough = .7
        if k == 'WoodPlanks': t = brick(.62, .095, .006, 2); col = mix(mth('MULTIPLY', t.outputs['Fac'], .75), dark(col, span(t.outputs['Color'], .84, 1.12)), (.02, .012, .008)); bump(mth('SUBTRACT', 1, t.outputs['Fac']), .5, .008)
        else: bump(g, .25, .006)
    elif k == 'Tiles':
        t = brick(.13, .13, .008, 1); t.offset = 0; col = mix(t.outputs['Fac'], col, dark(col, .5)); bump(mth('SUBTRACT', 1, t.outputs['Fac']), .5, .008); rough = .4
    elif k in ('Cobblestone', 'Rock', 'Slate', 'Pebble'):
        v = N.new('ShaderNodeTexVoronoi'); v.feature = 'DISTANCE_TO_EDGE'; v.inputs['Scale'].default_value = {'Cobblestone': 8, 'Rock': 5, 'Slate': 4, 'Pebble': 18}[k]; L.new(uv if k == 'Cobblestone' else ob, v.inputs['Vector'])
        e = mth('MINIMUM', mth('MULTIPLY', v.outputs['Distance'], 9 if k == 'Cobblestone' else 4), 1); col = dark(col, mth('MULTIPLY', span(noise(9), .8, 1.15), mth('ADD', .5, mth('MULTIPLY', e, .5)))); bump(e, .7, .016); rough = .9
    elif k == 'Grass':
        n = noise(34, 9); big = noise(2.2, 3); col = dark(col, mth('MULTIPLY', span(n, .62, 1.38), span(big, .86, 1.12))); bump(n, .8, .025); rough = .95
    elif k in ('Sand', 'Fabric', 'Concrete'):
        n = noise({'Sand': 60, 'Fabric': 130, 'Concrete': 26}[k], 8); big = noise(3, 3); col = dark(col, mth('MULTIPLY', span(n, .86, 1.12), span(big, .92, 1.06))); bump(n, .45, .008); rough = .92
    elif k == 'Wallpaper':
        t = N.new('ShaderNodeSeparateXYZ'); L.new(uv, t.inputs[0]); s = mth('PINGPONG', mth('MULTIPLY', t.outputs[0], 14), .5); col = dark(col, mth('ADD', .82, mth('MULTIPLY', s, .5))); rough = .8
    elif k == 'CorrodedMetal':
        n = noise(11, 10); col = mix(span(n, 0, .75), dark(col, .85), (.13, .042, .014)); bump(n, .3, .01); rough, metal = .75, .25
    elif k in ('Metal', 'DiamondPlate'):
        rough, metal = .38, .55; col = dark(col, span(noise(18, 6), .88, 1.08))
        if k == 'DiamondPlate': t = brick(.07, .035, .008); bump(t.outputs['Fac'], .5, .006)
    elif k == 'Glass': rough = .12; b.inputs['Coat Weight'].default_value = .5
    elif k == 'Ice' or k == 'Marble': rough = .25; col = dark(col, span(noise(6, 8, ob, 1.5), .85, 1.08))
    elif k == 'Studs': rough = .42; b.inputs['Coat Weight'].default_value = .2
    else: rough = .5
    if bright != 1: col = dark(col, bright)
    L.new(col, b.inputs['Base Color']); b.inputs['Roughness'].default_value = rough; b.inputs['Metallic'].default_value = metal
    e = N.new('ShaderNodeAttribute'); e.attribute_name = 'shine'; L.new(col, b.inputs['Emission Color'])
    L.new(mth('ADD', e.outputs['Fac'], glow), b.inputs['Emission Strength'])
    if k == 'Clear': b.inputs['Alpha'].default_value = .32; b.inputs['Roughness'].default_value = .1
    _M[key] = m; return m
KIND = {'Plastic': 'Plain', 'SmoothPlastic': 'Plain', 'Neon': 'Plain', 'Granite': 'Concrete', 'Sandstone': 'Concrete', 'Limestone': 'Concrete', 'Pavement': 'Concrete', 'Asphalt': 'Concrete', 'Salt': 'Concrete', 'Basalt': 'Rock', 'CrackedLava': 'Rock', 'Mud': 'Sand', 'Snow': 'Sand', 'Ground': 'Sand',
        'LeafyGrass': 'Grass', 'Foil': 'Metal', 'Glacier': 'Ice', 'ForceField': 'Clear', 'Cardboard': 'Plain', 'Carpet': 'Fabric', 'Leather': 'Plain', 'Plaster': 'Plain', 'Rubber': 'Plain', 'CeramicTiles': 'Tiles', 'ClayRoofTiles': 'Tiles', 'RoofShingles': 'Tiles'}
KNOWN = {'Brick', 'Wood', 'WoodPlanks', 'Tiles', 'Cobblestone', 'Rock', 'Slate', 'Pebble', 'Grass', 'Sand', 'Fabric', 'Concrete', 'Wallpaper', 'CorrodedMetal', 'Metal', 'DiamondPlate', 'Glass', 'Ice', 'Marble', 'Studs', 'Plain', 'Clear'}

# ---------------------------------------------------------------- one mesh for each material
class Batch:
    def __init__(s): s.v, s.l, s.n, s.uv, s.sm, s.c, s.e, s.at = [], [], [], [], [], [], [], 0
    def many(s, t, V, U, C, E):
        "N copies of a shape: V (N, points, 3), U (N, corners, 2), C (N, 3), E (N)"
        N, P = len(V), len(t.v); s.v.append(V.reshape(-1, 3)); s.l.append((t.loop[None] + (np.arange(N)*P)[:, None] + s.at).ravel()); s.n.append(np.tile(t.n, N)); s.uv.append(U.reshape(-1, 2)); s.sm.append(np.tile(t.flat, N))
        s.c.append(np.repeat(C, P, 0)); s.e.append(np.repeat(E, P)); s.at += N*P
    def soup(s, v, faces, uv, c, e, smooth=False):
        v = np.asarray(v, float); s.v.append(v); s.l.append(np.array([i for f in faces for i in f])+s.at); s.n.append(np.array([len(f) for f in faces])); s.uv.append(np.asarray(uv, float).reshape(-1, 2)); s.sm.append(np.full(len(faces), smooth))
        c = np.asarray(c, float); s.c.append(c if c.ndim == 2 else np.repeat(c[None], len(v), 0)); s.e.append(np.full(len(v), e)); s.at += len(v)
    def make(s, name, mat):
        v, l, n = np.concatenate(s.v), np.concatenate(s.l), np.concatenate(s.n); me = bpy.data.meshes.new(name); me.vertices.add(len(v)); me.vertices.foreach_set('co', v.astype('f').ravel()); me.loops.add(len(l)); me.loops.foreach_set('vertex_index', l.astype('i')); me.polygons.add(len(n)); me.polygons.foreach_set('loop_start', np.concatenate([[0], np.cumsum(n)[:-1]]).astype('i'))
        me.update(calc_edges=True); u = me.uv_layers.new(name='UVMap'); u.data.foreach_set('uv', np.concatenate(s.uv).astype('f').ravel()); a = me.attributes.new('paint', 'FLOAT_COLOR', 'POINT'); a.data.foreach_set('color', np.c_[np.concatenate(s.c), np.ones(len(v))].astype('f').ravel()); a = me.attributes.new('shine', 'FLOAT', 'POINT'); a.data.foreach_set('value', np.concatenate(s.e).astype('f'))
        me.polygons.foreach_set('use_smooth', np.concatenate(s.sm)); me.materials.append(mat); me.validate(); o = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(o); return o

def rounded(w, d, n=12, r=.32):
    "a rectangle w by d with round corners, counterclockwise"
    q = r*min(w, d); P = []
    for cx, cy, a in ((w/2-q, d/2-q, 0), (-w/2+q, d/2-q, 1), (-w/2+q, -d/2+q, 2), (w/2-q, -d/2+q, 3)): P += [(cx+q*math.cos((a+i/n)*math.pi/2), cy+q*math.sin((a+i/n)*math.pi/2)) for i in range(n+1)]
    return P

# ---------------------------------------------------------------- the map
class Map:
    def __init__(s, file, cfg=None):
        s.d = json.load(open(file)); s.c = {**DEF, **(cfg or {})}; s.say = []; c = s.c; D = s.d; nodes = D['nodes']
        up = []
        for n in nodes: up.append((up[n['up']] if n['up'] >= 0 else []) + [n['name']])
        hide = [re.compile(x, re.I) for x in HIDE+c['hide']]; keep = [re.compile(x, re.I) for x in c['keep']]; only = re.compile(c['only'], re.I) if c['only'] else None; off = [re.compile(x, re.I) for x in c['off']]; P = []; gone = {}
        for p in D['parts']:
            path = up[p['up']] if p['up'] >= 0 else []; names = path[1:]+[p['name']]; p['path'] = '.'.join(path+[p['name']]); why = None
            if p.get('tr', 0) >= .95: why = 'invisible'
            elif p['shape'] == 'Negative': why = 'negative'
            elif p['class'] == 'SpawnLocation': why = 'spawn'
            elif only and not only.search(p['path']): why = 'not asked for'
            elif any(h.search(n) for h in hide for n in names): why = 'hidden by name'
            elif any(h.search(n) for h in off for n in names): why = 'taken off (roof, ceiling)'
            if why and why != 'negative' and any(h.search(p['path']) for h in keep): why = None
            if why: gone[why] = gone.get(why, 0)+1
            else: P.append(p)
        if not P: raise SystemExit('no part of this map is left to draw: look at "hide", "only" and "off"')
        s.P = P; s.gone = gone; s.shape(); s.level(); s.clusters(); s.window()
    def shape(s):
        "what each part looks like: a shape, how large, and where"
        P = s.P; n = len(P); s.pos = np.array([p['pos'] for p in P], float);  s.rot = np.array([p['rot'] for p in P], float).reshape(-1, 3, 3); s.size = np.array([p['size'] for p in P], float); s.off = np.zeros((n, 3)); s.sh = []; table = {**MESHES, **{digits(k): v for k, v in s.c['meshes'].items()}}; s.guess = {}
        for i, p in enumerate(P):
            sh = p['shape']; m = p.get('mesh')
            if sh == 'Ball': s.size[i] = s.size[i].min()
            if sh == 'Cylinder': s.size[i, 1:] = s.size[i, 1:].min()
            if m and sh not in ('Mesh', 'Union'):
                sc = np.array(m['scale'], float); s.off[i] = m['offset']; t = m['type']; full = s.size[i]*sc if sh not in ('Ball', 'Cylinder') else np.array(p['size'])*sc
                if t == 'FileMesh':
                    k = table.get(digits(m.get('id')))
                    if k: sh = k['shape']; s.size[i] = sc*np.array(k.get('size', [1, 1, 1])); s.off[i] += sc*np.array(k.get('offset', [0, 0, 0]))
                    else:
                        # its shape is not in the file. A leaf is a cone or a ball, anything else a block as large as it can be told
                        sh = s.stand(p); big = sc; r = big.max()/max(p['size']); s.size[i] = big if .3 < r < 6 else np.array(p['size']); s.guess.setdefault(('special mesh', digits(m.get('id'))), []).append(p['path'])
                else: sh = {'Brick': 'Block', 'Torso': 'Block', 'Sphere': 'Ball', 'Head': 'Head', 'ParallelRamp': 'Block', 'RightAngleRamp': 'Wedge'}.get(t, t); s.size[i] = full
                if p['class'] != 'Part' and False: pass
                if t == 'Cylinder' and s.c.get('cylinder_mesh_axis', 'X') == 'Y': sh = 'CylinderY'
            if sh in ('Mesh', 'Union'):
                g = p.get('geom', {}); a = p.get('inner'); sh = 'Soup' if g or (a and (len(a) > 1 or sh == 'Union')) else None
                if sh is None: sh = s.stand(p); s.guess.setdefault((p['shape'].lower(), digits(p.get('meshid') or p.get('assetid'))), []).append(p['path'])
            s.sh.append(sh)
        s.size = np.maximum(np.abs(s.size), .02); ext = np.einsum('nij,nj->ni', np.abs(s.rot), s.size)/2; s.mid = s.pos+np.einsum('nij,nj->ni', s.rot, s.off); s.lo, s.hi = s.mid-ext, s.mid+ext
    def stand(s, p):
        n = (p['path']).lower(); return 'Cone' if re.search(r'pine|spruce|fir\b|christmas|cone', n) else 'Ball' if re.search(r'leaf|leaves|tree|bush|foliage|plant|shrub', n) else 'Block'
    def flat(s): return np.abs(s.rot[:, 1, :]).max(1) > .9995
    def level(s):
        "how high the ground is, and the ceiling, if there is one over most of it"
        A = (s.hi[:, 0]-s.lo[:, 0])*(s.hi[:, 2]-s.lo[:, 2])*s.flat(); H = np.round(s.hi[:, 1]*2)/2; s.lv = lv = sorted(((float(A[H == h].sum()), float(h)) for h in np.unique(H)), reverse=True); top = lv[0][0]; big = sorted(h for a, h in lv if a > .4*top); y = big[0]
        for h in big:
            if h-y < 5: y = h
        s.y = s.c['ground'] if s.c['ground'] is not None else y; near = (s.lo[:, 1] < s.y+3) & (s.hi[:, 1] > s.y-3) | (np.abs(s.hi[:, 1]-s.y) < 3)
        w = near & (A > .02*A[near].max()); s.box = np.array([s.lo[w].min(0), s.hi[w].max(0)]); full = np.prod((s.box[1]-s.box[0])[[0, 2]]); s.ceil = None; L = np.round(s.lo[:, 1]*2)/2
        for h in np.unique(L[(L > s.y+5) & (A > 0)]):
            q = (np.abs(L-h) < 1.01) & (s.hi[:, 1]-s.lo[:, 1] < 6)
            if A[q].sum() > .55*full: s.ceil = float(h); break
        s.cut = s.c['cut'] if s.c['cut'] is not None else (s.ceil-s.y-.5 if s.ceil is not None and s.c['open'] == 'auto' else None)
        s.gr = s.hi[:, 1] <= s.y+1.6
        W = s.box[1]-s.box[0]; e = s.hi-s.lo; long = np.maximum(e[:, 0]/W[0], e[:, 2]/W[2]); edge = np.minimum.reduce([np.abs(s.mid[:, 0]-s.box[0, 0])/W[0], np.abs(s.mid[:, 0]-s.box[1, 0])/W[0], np.abs(s.mid[:, 2]-s.box[0, 2])/W[2], np.abs(s.mid[:, 2]-s.box[1, 2])/W[2]]); thin = np.minimum(e[:, 0]/W[0], e[:, 2]/W[2])
        s.edge = (long > .3) & (edge < .06) & (thin < .08) & (e[:, 1] > 8) & ~s.gr & (s.ceil is None if s.c['edge_walls'] == 'auto' else not s.c['edge_walls'])
        s.stay = ~s.edge & (s.hi[:, 1] > s.y-s.c['drop_under'])
        if s.cut is not None: s.stay &= s.lo[:, 1] < s.y+s.cut-.3
        dome = (e[:, 0] > .6*W[0]) & (e[:, 2] > .6*W[2]) & (e[:, 1] > 30) & ~s.gr; s.stay &= ~dome    # a sky or a box of fog around it all
        if dome.any(): s.gone['a shell around the whole map'] = int(dome.sum())
    def clusters(s):
        "what touches is one building or one tree"
        ids = np.where(s.stay & ~s.gr)[0]; lo, hi = s.lo[ids]-.3, s.hi[ids]+.3; f = np.arange(len(ids))
        def root(a):
            while f[a] != a: f[a] = f[f[a]]; a = f[a]
            return a
        o = np.argsort(lo[:, 0]); lo, hi, ids = lo[o], hi[o], ids[o]
        for i in range(len(ids)):
            j = np.searchsorted(lo[:, 0], hi[i, 0]); q = np.where((hi[i+1:j, 0] >= lo[i, 0]) & (lo[i+1:j, 2] <= hi[i, 2]) & (hi[i+1:j, 2] >= lo[i, 2]) & (lo[i+1:j, 1] <= hi[i, 1]) & (hi[i+1:j, 1] >= lo[i, 1]))[0]
            for b in q: a, b = root(i), root(b+i+1); f[max(a, b)] = min(a, b)
        g = {}
        for i in range(len(ids)): g.setdefault(root(i), []).append(int(ids[i]))
        s.cl = sorted(({'i': np.array(v), 'lo': s.lo[v].min(0), 'hi': s.hi[v].max(0)} for v in g.values()), key=lambda c: -np.prod(c['hi']-c['lo']))
    def window(s):
        "which piece of a large map: the one with the most buildings around the tallest thing"
        W = s.box[1]-s.box[0]; s.width = s.c['width']; s.center = s.c['center']
        if s.width == 'auto':
            # so wide that an ordinary building is as large as the ones of the sketch (0.9 of its units)
            B = [max((c['hi']-c['lo'])[[0, 2]]) for c in s.cl if c['hi'][1]-c['lo'][1] > 7 and min((c['hi']-c['lo'])[[0, 2]]) > 14 and len(c['i']) > 6]; s.width = min(float(max(W[0], W[2])), round(float(np.median(B))*s.c['fit'][0]/.9, -1)) if B else None
            if s.ceil is not None:
                # a maze: so wide that its walls can be told apart
                B = [max((s.hi[i]-s.lo[i])[[0, 2]]) for i in np.where(s.stay & ~s.gr)[0] if s.hi[i, 1]-s.lo[i, 1] > 6]; B = [b for b in B if 6 < b < .5*max(W[0], W[2])]; f = s.c['fit']; w = float(np.median(B))*f[0]/.3 if B else 1e9; s.width = round(w, -1) if w < .85*min(W[0], W[2]*f[0]/f[1]) else None
            if s.width is None: s.c['width'] = None
        if s.center is None:
            w = s.width or max(W[0], W[2]); m = (s.box[0]+s.box[1])/2; s.center = [float(m[0]), float(m[2])]
            if w < .9*max(W[0], W[2]):
                H = [c for c in s.cl if c['hi'][1]-c['lo'][1] > 6 and max((c['hi']-c['lo'])[[0, 2]]) < .4*max(W[0], W[2])]; C = np.array([((c['lo']+c['hi'])/2)[[0, 2]] for c in H]); V = np.array([np.prod((c['hi']-c['lo'])[[0, 2]])**.5*(c['hi'][1]-c['lo'][1])**.5 for c in H]); best = -1; h = w/2*.88
                if len(H): T = np.array([c['hi'][1]-c['lo'][1] for c in H]); V = V/np.sort(V)[-12:].sum(); G = .5*(T == T.max())*(T.max() > 1.6*np.median(np.sort(T)[-12:]))
                if len(H):
                    for x in np.linspace(s.box[0, 0]+w/2, s.box[1, 0]-w/2, 21):
                        for z in np.linspace(s.box[0, 2]+w/2, s.box[1, 2]-w/2, 21):
                            r = np.maximum(np.abs(C[:, 0]-x), np.abs(C[:, 1]-z)); q = ((V*(1.3-.6*r/h)+G*(1.2-1.1*r/h))*(r < h)).sum()*(1.1-.1*math.hypot(x-m[0], z-m[2])/max(W[0], W[2]))
                            if q > best: best, s.center = q, [float(x), float(z)]
        if s.width is None: s.width = float(max(W[0], W[2]))
    def fitted(s, fit):
        "how large the piece really gets: a map shown whole keeps its own proportions inside `fit`"
        if s.c['width'] is not None: s.k = fit[0]/s.width; return tuple(fit)
        q = s.stay & ~s.edge & (s.mid[:, [0, 2]] > s.box[0][[0, 2]]-2).all(1) & (s.mid[:, [0, 2]] < s.box[1][[0, 2]]+2).all(1); lo, hi = np.maximum(s.lo[q].min(0), s.box[0]-6), np.minimum(s.hi[q].max(0), s.box[1]+6); lo, hi = np.minimum(lo, s.box[0]), np.maximum(hi, s.box[1])
        if s.c['center'] is None: s.center = [float((lo[0]+hi[0])/2), float((lo[2]+hi[2])/2)]
        W = (hi-lo)[[0, 2]]+.4; a = math.radians(s.c['yaw']); u, v = abs(math.cos(a)), abs(math.sin(a)); W = np.array([W[0]*u+W[1]*v, W[0]*v+W[1]*u]); s.k = min(fit[0]/W[0], fit[1]/W[1]); return float(W[0]*s.k), float(W[1]*s.k)
    # ------------------------------------------------------------ building it
    def kind(s, p):
        c = s.c; own = {digits(k): v for k, v in c['textures'].items()}
        for f in p.get('faces', []):
            t = own.get(digits(f.get('id')))
            if t: return t.get('as', 'Plain'), t.get('color')
        a = own.get(digits(p.get('texid') or (p.get('mesh') or {}).get('tex')))
        if a: return a.get('as', 'Plain'), a.get('color')
        words = ' '.join([p.get('variant', '')]+[f['name'] for f in p.get('faces', []) if f['kind'] == 'Texture']).lower()
        if words.strip():
            for w, k in WORDS:
                if re.search(w, words): return k, None
        k = p['mat']; k = KIND.get(k, k); return (k if k in KNOWN else 'Plain'), None
    def paint(s, i, p):
        "material, color and shine of a part"
        k, col = s.kind(p); col = col or p['color']
        for pat, c in s.c['colors']:
            if re.search(pat, p['path'], re.I): col = c
        e = 0.; t = p.get('tr', 0); n = p['name'].lower(); size = np.sort(s.size[i]); pane = re.search(r'window|glass|pane', n) or p['mat'] == 'Glass' or (.02 < t < .95 and size[0] < 1.5)
        if p['mat'] == 'Neon': e = 1.6
        elif pane and size[0] < 2 and size[1] < 30:
            k = 'Glass' if t < .75 else 'Clear'
            if s.R.random() < s.c['lit']: col, e = (255, 206, 122), 1.5
        elif t > .25: k = 'Clear'
        return k, lin(col), e
    def build(s, x, y, z, fit=(5.8, 4.6), outline=None):
        c = s.c; s.R = random.Random(c['seed']); fit = s.fitted(fit); k = s.k; o = outline or (rounded(*fit) if c['outline'] == 'round' else rounded(*fit, n=1, r=.02)); cx, cz = s.center; a = math.radians(c['yaw']); Y = np.array([[math.cos(a), 0, math.sin(a)], [0, 1, 0], [-math.sin(a), 0, math.cos(a)]]); s.org = np.array([x, y, z], float); BL = np.array([[1, 0, 0], [0, 0, -1], [0, 1, 0]], float)
        s.size = np.maximum(s.size, c['least']/k*(~s.gr[:, None])); pos = np.einsum('ij,nj->ni', BL@Y, s.mid-np.array([cx, s.y, cz])); rot = np.einsum('ij,njk->nik', BL@Y, s.rot)    # now x right, y away, z up, in studs
        ext = np.einsum('nij,nj->ni', np.abs(rot), s.size)/2; lo, hi = pos-ext, pos+ext; s.out = np.array(o)/k
        if c['outline'] == 'round' and c['width'] is not None and c['halves'] == 'whole': s.out, k = s.bulge(s.out, fit, pos, ext); s.k = k
        lo, hi = pos-ext, pos+ext; O = s.out; E = np.roll(O, -1, 0)-O; Nn = np.c_[E[:, 1], -E[:, 0]]; Nn /= np.linalg.norm(Nn, axis=1)[:, None]; Dn = (Nn*O).sum(1)    # outside where N.p > D
        out_mid = ((pos[:, :2]@Nn.T)-Dn).max(1); reach = ((pos[:, :2]@Nn.T)+ext[:, :2]@np.abs(Nn).T-Dn).max(1); near = ((pos[:, :2]@Nn.T)-ext[:, :2]@np.abs(Nn).T-Dn).max(1); use = s.stay.copy(); use &= near < 0; R = O.max(); slack = np.zeros(len(pos)); span = max(s.box[1]-s.box[0])
        for q in s.cl:
            i = q['i']; w = np.prod(s.size[i], 1)**.5; f = (w*(out_mid[i] < 0)).sum()/w.sum(); big = max((q['hi']-q['lo'])[[0, 2]])
            if big > .45*span: use[i] &= out_mid[i] < 0; slack[i] = 0
            elif big > .25*span or c['halves'] == 'cut': use[i] = f > .5; slack[i] = .02*R
            elif reach[i].max() > .025*R:
                # nothing hangs over the edge: it is in the picture whole or not at all, and its floor goes with it
                use[i] = False; a, b = (pos[i]-ext[i]).min(0)-1, (pos[i]+ext[i]).max(0)+1; use &= ~(s.gr & (pos[:, :2] > a[:2]).all(1) & (pos[:, :2] < b[:2]).all(1) & (np.prod(ext[:, :2], 1)*4 < 1.6*np.prod((b-a)[:2])))
            else: slack[i] = .03*R
        clip = use & ((reach > slack+.01) | (s.gr & (lo[:, 2] < -.05/k))); clip |= use & (hi[:, 2] > (s.cut if s.cut is not None else 1e9)); use &= ~(s.gr & (hi[:, 2] < -.05/k)); vol = np.argsort(np.argsort(-np.prod(s.size, 1))); grow = (.0003+.0026*vol/len(vol))/k; B = {}; s.big = []
        def bat(kd): return B.setdefault(kd, Batch())
        pack = {}; col = np.zeros((len(pos), 3)); shine = np.zeros(len(pos)); s.studded = np.zeros(len(pos), bool)
        for i in np.where(use)[0]:
            p = s.P[i]; kd, col[i], shine[i] = s.paint(i, p); sh = s.sh[i]
            top = [f for f, q in p.get('surf', {}).items() if q in ('Studs', 'Universal')]; s.studded[i] = kd == 'Studs' or (c['studs'] is not False and p['mat'] in ('Plastic', 'SmoothPlastic') and 'Top' in top) or (bool(c['studs']) and s.gr[i] and s.size[i][[0, 2]].min() > 60)
            if s.studded[i] and kd == 'Plain': kd = 'Studs'
            if sh == 'Soup' or clip[i] or sh == 'Truss':
                if sh == 'Soup': V, F, C = s.soup(p); C = col[i] if C is None else C
                elif sh == 'Truss': V, F = truss(s.size[i], .012/k); C = col[i]
                else: t = tmpl(sh); V, F, C = t.v*(s.size[i]+2*grow[i]), t.f, col[i]
                W = V@rot[i].T+pos[i]
                if clip[i]: W, F, C = cutout(W, F, C, [(Nn[j], Dn[j]+slack[i]) for j in range(len(Nn))], -.05/k if s.gr[i] else -1e9, s.cut if s.cut is not None else 1e9)
                if not len(F): continue
                if clip[i] and s.cut is not None and c['cap']:
                    # where a wall was cut its inside shows: painted dark, as on an architect's model, so that a maze reads as a plan
                    tops = [bool((np.abs(W[list(f), 2]-s.cut) < 1e-3).all()) for f in F]; G = [f for f, q in zip(F, tops) if q]; F = [f for f, q in zip(F, tops) if not q]
                    if G: bat('Cap').soup(W*k+s.org, G, np.zeros((sum(map(len, G)), 2)), lin(c['cap']), 0)
                    if not F: continue
                bat(kd).soup(W*k+s.org, F, unwrap((W-pos[i])@rot[i], F)*k, C, shine[i], smooth=False)
            else:
                small = np.sort(s.size[i])[1]*k < .07; name = sh+'8' if small and sh+'8' in SHAPES else sh; pack.setdefault((kd, name), []).append(i)
        for (kd, name), ii in pack.items():
            t = tmpl(name); ii = np.array(ii); L = t.v[None]*(s.size[ii]+2*grow[ii][:, None])[:, None]; V = np.einsum('nij,npj->npi', rot[ii], L)+pos[ii][:, None]; U = L[:, t.loop][:, np.arange(len(t.loop))[:, None], t.ax]*k; bat(kd).many(t, V*k+s.org, U, col[ii], shine[ii])
        s.used = use; s.objs = [b.make(f'{s.d["file"]} {kd}', surface(*(('Plain',) if kd == 'Cap' else (kd, c['bright'], c['glow'], c['bricks'])))) for kd, b in B.items()]; s.lay(pos, ext, use, col); s.stud_field(pos, ext, col, use); s.pos_, s.use_ = pos, use
        if c['tall'] != 1:
            for ob in s.objs:
                if ob.name != 'base': v = np.empty(len(ob.data.vertices)*3, 'f'); ob.data.vertices.foreach_get('co', v); v[2::3] = z+(v[2::3]-z)*c['tall']; ob.data.vertices.foreach_set('co', v); ob.data.update()
        return s.objs
    def lamps(s, most=6):
        "the brightest lights of the map that are in the picture: (place, strength, color)"
        L = [(q.get('bright') or 1)*(q.get('range') or 8)*1. if q.get('on') is not False else 0 for q in [max(p.get('lights') or [{'on': False}], key=lambda l: (l.get('bright') or 0)) for p in s.P]]; ii = [i for i in np.argsort(-np.array(L))[:most*3] if L[i] > 0 and s.use_[i]][:most]; r = []
        for i in ii: q = s.pos_[i]*s.k; q[2] *= s.c['tall']; r.append((tuple(q+s.org+[0, 0, .06]), float(s.c['lamps']), tuple(int(v) for v in (s.P[i]['lights'][0].get('color') or (255, 240, 200)))))
        return r
    def bulge(s, O, fit, pos, ext):
        "the edge gives way to the buildings that stand on it, so that they are in the picture whole; then all of it is made to fit again"
        def norm(O): E = np.roll(O, -1, 0)-O; N = np.c_[E[:, 1], -E[:, 0]]; N /= np.linalg.norm(N, axis=1)[:, None]; return N, (N*O).sum(1)
        N, D = norm(O); R = O.max(); P = [tuple(p) for p in O]; span = max(s.box[1]-s.box[0])
        for q in s.cl:
            i = q['i']; a, b = (pos[i]-ext[i]).min(0)[:2]-3, (pos[i]+ext[i]).max(0)[:2]+3; g = max(b-a)
            if g < 12 or g > .25*span or (N@((a+b)/2)-D).max() > 0: continue
            K = np.array([(x, y) for x in (a[0], b[0]) for y in (a[1], b[1])]); K = K[(K@N.T-D).max(1) > 0]
            if len(K) and (K@N.T-D).max() < .24*R: P += [tuple(p) for p in K]
        h = np.array([P[i] for i in convex_hull_2d([Vector(p) for p in P])])
        q = np.roll(h, -1, 0)
        if (h[:, 0]*q[:, 1]-h[:, 1]*q[:, 0]).sum() < 0: h = h[::-1]
        for _ in range(2): h = np.concatenate([[a*.82+b*.18, a*.18+b*.82] for a, b in zip(h, np.roll(h, -1, 0))])
        h = h[np.linalg.norm(h-np.roll(h, 1, 0), axis=1) > .05]; m = (h.max(0)+h.min(0))/2; h = h-m; pos[:, :2] -= m; z = np.ptp(h, 0); return h, float(min(fit[0]/z[0], fit[1]/z[1]))
    def soup(s, p):
        "a shape out of the file, fitted into the part's box"
        size = np.array(p['size'], float); g = p.get('geom', {}); C = None; init = np.array(p.get('init') or p['size'], float)
        if 'picture' in g or 'hulls' in g:
            q = s.d['geoms'][g.get('picture', g.get('hulls'))]; V = np.array(q['v'], float).reshape(-1, 3); F = [tuple(t) for t in np.array(q['f']).reshape(-1, 3).tolist()]
            if 'c' in q and not p.get('own'): C = lin(np.array(q['c']).reshape(-1, 3))
            elif 'picture' not in g and not p.get('own') and p.get('inner'): C = lin(p['inner'][0]['color'])
        else: V, F, C = pieces(p); C = None if p.get('own') else C
        W = V*size/np.maximum(init, 1e-4); b = np.ptp(W, 0); m = (W.max(0)+W.min(0))/2
        if (np.abs(b-size) > .12*size+.1).any() or (np.abs(m) > .06*size+.05).any(): W = (V-(V.max(0)+V.min(0))/2)/np.maximum(np.ptp(V, 0), 1e-5)*size
        return W, F, C
    def lay(s, pos, ext, use, col):
        "the earth under it, as wide as the piece that was cut out, with the ground's own color where the map has a hole"
        k, x, y, z = s.k, *s.org; g = np.where(use & s.gr)[0]
        if not len(g): g = np.where(use)[0][:1]
        if not len(g): raise SystemExit('nothing of the map is inside the piece that was chosen: look at center and width')
        w = np.prod(ext[g][:, :2], 1) if len(g) else np.array([1.]); c = col[g[w.argmax()]] if len(g) else lin((92, 98, 60)); s.ground_color = c; O = s.out*k; n = len(O); mats = {'earth': ('Sand', lin((96, 66, 42))), 'plate': ('Studs', c), 'none': (None, None), 'grass': ('Grass', c)}[s.c['base']]
        if not mats[0]: return
        def slab(z0, z1, grow, kind, col): m = Batch(); G = O*(1+grow); V = np.r_[np.c_[G, np.full(n, z0)], np.c_[G, np.full(n, z1)]]+[x, y, z]; F = [tuple(range(n-1, -1, -1)), tuple(range(n, 2*n))]+[(i, (i+1) % n, (i+1) % n+n, i+n) for i in range(n)]; m.soup(V, F, unwrap(V, F), col, 0); s.objs.append(m.make('base', surface(kind)))
        slab(-z+.02 if s.c.get('deep') is None else -s.c['deep'], -.03, .004, *mats)
        if s.c['base'] == 'earth': slab(-.075, -.004, .008, 'Grass' if any(s.kind(s.P[i])[0] == 'Grass' for i in g[np.argsort(-w)[:3]]) else 'Plain', c)
    def stud_field(s, pos, ext, col, use):
        "real studs on the old levels' plates, larger than life, and only where nothing stands on them"
        ii = [i for i in np.where(use & s.studded)[0] if (ext[i][:2]*2*s.k > 2.2*s.c['stud']).all() and abs(s.rot[i][1]).max() > .999 and s.sh[i] == 'Block' and (s.gr[i] or s.c['studs'] == 'all')]
        if not ii or s.c['studs'] is False: return
        tree = BVHTree.FromPolygons(*polys(s.objs)); p, k = s.c['stud'], s.k; O = s.out*k*.985; E = np.roll(O, -1, 0)-O; N = np.c_[E[:, 1], -E[:, 0]]; N /= np.linalg.norm(N, axis=1)[:, None]; D = (N*O).sum(1); t = tmpl('CylinderY' if p > .1 else 'CylinderY8'); by = {}
        for i in ii:
            z = (pos[i][2]+ext[i][2])*k; lo, hi = (pos[i]-ext[i])[:2]*k, (pos[i]+ext[i])[:2]*k
            for a in np.arange(math.ceil(max(lo[0], O[:, 0].min())/p)*p+p/2, min(hi[0], O[:, 0].max())-p*.4, p):
                for b in np.arange(math.ceil(max(lo[1], O[:, 1].min())/p)*p+p/2, min(hi[1], O[:, 1].max())-p*.4, p):
                    if (N@[a, b]-D).max() > -p*.38: continue
                    r = p*.33; free = True
                    for u, v in ((0, 0), (r, 0), (-r, 0), (0, r), (0, -r)):
                        h = tree.ray_cast(Vector((s.org[0]+a+u, s.org[1]+b+v, s.org[2]+50)), Vector((0, 0, -1)))
                        if h[0] is None or abs(h[0].z-s.org[2]-z) > .012: free = False; break
                    if free: by.setdefault(i, []).append((a, b, z))
        m = Batch(); Rx = np.array([[1, 0, 0], [0, 0, -1], [0, 1, 0]], float)
        for i, q in by.items(): q = np.array(q); V = (t.v*[p*.62, p*.24, p*.62])@Rx.T; V = V[None]+q[:, None]+[0, 0, p*.12]+s.org; m.many(t, V, np.zeros((len(q), len(t.loop), 2)), np.repeat(col[i][None], len(q), 0), np.zeros(len(q)))
        if by: s.objs.append(m.make('studs', surface('Studs', s.c['bright']))); s.say.append(f'{sum(map(len, by.values()))} studs')
def polys(objs):
    V, F, n = [], [], 0
    for o in objs: m = o.data; V += [v.co.copy() for v in m.vertices]; F += [[i+n for i in p.vertices] for p in m.polygons]; n += len(m.vertices)
    return V, F
def unwrap(L, F):
    "corners laid on the side their face looks to, in the units they come in"
    U = []
    for f in F:
        p = L[list(f)]; n = np.zeros(3)
        for i in range(1, len(f)-1): n += np.cross(p[i]-p[0], p[i+1]-p[0])
        a = int(np.abs(n).argmax()); U.append(p[:, ((2, 1), (0, 2), (0, 1))[a]])
    return np.concatenate(U)
def truss(z, least):
    "four rails and a zigzag on each side; thin things are made as thick as a line one can see"
    z = np.array(z, float); a = int(z.argmax()); b, c = [i for i in range(3) if i != a]; t = max(.14*min(z[b], z[c]), least); V, F = [], []; bx = tmpl('Block')
    def bar(p, q, w):
        p, q = np.array(p), np.array(q); d = q-p; l = np.linalg.norm(d); d /= l; u = np.cross(d, [0, 0, 1.] if abs(d[2]) < .9 else [1., 0, 0]); u /= np.linalg.norm(u); v = np.cross(d, u); n = len(V)*8; V.append(bx.v@np.array([d*l, u*w, v*w])+(p+q)/2); F.extend(tuple(i+n for i in f) for f in bx.f)
    def at(A, B, C): r = np.zeros(3); r[a], r[b], r[c] = A, B, C; return r
    hb, hc, L = z[b]/2-t/2, z[c]/2-t/2, z[a]
    for p in (-1, 1):
        for q in (-1, 1): bar(at(-L/2, p*hb, q*hc), at(L/2, p*hb, q*hc), t)
    n = max(1, min(24, round(L/max(z[b], z[c])/1.2))); s = L/n
    for i in range(n):
        d = 1 if i % 2 else -1; A, B = -L/2+i*s, -L/2+(i+1)*s
        for q in (-1, 1): bar(at(A, -d*hb, q*hc), at(B, d*hb, q*hc), t*.7); bar(at(A, q*hb, -d*hc), at(B, q*hb, d*hc), t*.7)
    return np.concatenate(V), F
def cutout(W, F, C, sides, low, high):
    "what is left of a shape inside the outline, over `low` and under `high`, with its cuts closed"
    bm = bmesh.new(); vs = [bm.verts.new(v) for v in W]; many = np.ndim(C) == 2
    if many:
        ly = bm.verts.layers.float_vector.new('c')
        for v, c in zip(vs, C): v[ly] = c
    for f in F:
        try: bm.faces.new([vs[i] for i in f])
        except ValueError: pass
    for no, d in [((*n, 0), d) for n, d in sides]+[((0, 0, -1), -low), ((0, 0, 1), high)]:
        no = Vector(no)
        if not any(v.co.dot(no) > d+1e-5 for v in bm.verts): continue
        r = bmesh.ops.bisect_plane(bm, geom=list(bm.verts)+list(bm.edges)+list(bm.faces), dist=1e-5, plane_co=no*d, plane_no=no, clear_outer=True); e = [q for q in r['geom_cut'] if isinstance(q, bmesh.types.BMEdge)]
        if len(e) > 2:
            try: bmesh.ops.holes_fill(bm, edges=e, sides=0)
            except Exception: pass
        if not bm.faces: break
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces)); bm.verts.index_update(); V = np.array([v.co[:] for v in bm.verts]).reshape(-1, 3); G = [tuple(v.index for v in f.verts) for f in bm.faces]
    if many: C = np.array([v[ly][:] for v in bm.verts]).reshape(-1, 3)
    bm.free(); return V, G, C
_solids = {}
def pieces(p):
    "a union out of what it was made of: the pieces put together and the negative ones taken away"
    key = json.dumps(p['inner'], sort_keys=True)
    if key in _solids: return _solids[key]
    def mesh(q):
        z = np.array(q['size'], float); sh = q['shape']; m = q.get('mesh')
        if m and m['type'] in ('Sphere', 'Wedge', 'Cylinder', 'Brick', 'CornerWedge', 'Pyramid', 'Prism'): sh = {'Sphere': 'Ball', 'Brick': 'Block'}.get(m['type'], m['type']); z = z*m['scale']
        elif sh == 'Ball': z[:] = z.min()
        elif sh == 'Cylinder': z[1:] = z[1:].min()
        if q.get('inner') and sh in ('Union', 'Negative'): V, F, _ = pieces(q)
        else: t = tmpl(sh if sh in SHAPES else 'Block'); V, F = t.v*z, t.f
        me = bpy.data.meshes.new('u'); me.from_pydata((V@np.array(q['rot'], float).reshape(3, 3).T+q['pos']).tolist(), [], [list(f) for f in F]); o = bpy.data.objects.new('u', me); bpy.context.collection.objects.link(o); return o
    good = [q for q in p['inner'] if q['shape'] != 'Negative'] or p['inner'][:1]; bad = [q for q in p['inner'] if q['shape'] == 'Negative']; base = [mesh(q) for q in good]; V, F, C = [], [], []; n = 0; cut = [mesh(q) for q in bad]
    for o, q in zip(base, good):
        for b in cut: md = o.modifiers.new('b', 'BOOLEAN'); md.operation = 'DIFFERENCE'; md.object = b; md.solver = 'EXACT'
        bpy.context.view_layer.update(); e = o.evaluated_get(bpy.context.evaluated_depsgraph_get()); m = e.to_mesh(); V += [v.co[:] for v in m.vertices]; F += [tuple(i+n for i in f.vertices) for f in m.polygons]; C += [lin(q['color'])]*len(m.vertices); n += len(m.vertices); e.to_mesh_clear()
    for o in base+cut: bpy.data.objects.remove(o)
    r = _solids[key] = (np.array(V, float), F, np.array(C)) if F else (tmpl('Block').v*np.array(p['size']), tmpl('Block').f, lin(p['color'])); return r
