"""Makes the maps the tools are tried with: a made-up town of every kind of part, in the form Studio saves (.rbxmx),
and turns each into .rbxm with Rojo. No real map is in here; they are built after what the tester's pictures show.

  python3 -I test/make.py            writes test/in/*.rbxm(x), test/bad/*, test/truth.json
"""
import base64, hashlib, json, math, os, random, struct, subprocess, sys
from xml.sax.saxutils import escape
H = os.path.dirname(os.path.abspath(__file__)) + '/'; ROJO = os.path.abspath(H + '../../rojo/bin/rojo')
os.makedirs(H + 'in', exist_ok=True); os.makedirs(H + 'bad', exist_ok=True); os.makedirs(H + 'tmp', exist_ok=True)
MAT = dict(Plastic=256, SmoothPlastic=272, Neon=288, Wood=512, WoodPlanks=528, Marble=784, Slate=800, Concrete=816, Granite=832, Brick=848, Pebble=864, Cobblestone=880,
           Rock=896, Sandstone=912, CorrodedMetal=1040, DiamondPlate=1056, Metal=1088, Grass=1280, Sand=1296, Fabric=1312, Ice=1536, Glass=1568, Asphalt=1376, LeafyGrass=1284)
SHARED = {}; _n = [0]
def mul(a, b): return [sum(a[i*3+k]*b[k*3+j] for k in range(3)) for i in range(3) for j in range(3)]
def app(m, v): return [sum(m[i*3+k]*v[k] for k in range(3)) for i in range(3)]
def ry(t): c, s = math.cos(t), math.sin(t); return [c, 0, s, 0, 1, 0, -s, 0, c]
def rx(t): c, s = math.cos(t), math.sin(t); return [1, 0, 0, 0, c, -s, 0, s, c]
def rz(t): c, s = math.cos(t), math.sin(t); return [c, -s, 0, s, c, 0, 0, 0, 1]
I = [1, 0, 0, 0, 1, 0, 0, 0, 1]
def item(cls, props, kids=()):
    _n[0] += 1; return f'<Item class="{cls}" referent="R{_n[0]}"><Properties>{"".join(props)}</Properties>{"".join(kids)}</Item>'
def s(n, v): return f'<string name="{n}">{escape(v)}</string>'
def v3(n, v): return f'<Vector3 name="{n}"><X>{v[0]:.9g}</X><Y>{v[1]:.9g}</Y><Z>{v[2]:.9g}</Z></Vector3>'
def cf(p, r): return '<CoordinateFrame name="CFrame">' + ''.join(f'<{k}>{x:.9g}</{k}>' for k, x in zip(['X', 'Y', 'Z', 'R00', 'R01', 'R02', 'R10', 'R11', 'R12', 'R20', 'R21', 'R22'], list(p) + list(r))) + '</CoordinateFrame>'
def tok(n, v): return f'<token name="{n}">{v}</token>'
def fl(n, v): return f'<float name="{n}">{v}</float>'
def ident(n, v): return f'<Content name="{n}"><url>{escape(v)}</url></Content>'
def shared(n, b):
    k = base64.b64encode(hashlib.md5(b).digest()).decode(); SHARED[k] = base64.b64encode(b).decode(); return f'<SharedString name="{n}">{k}</SharedString>'
def tags(*t): return f'<BinaryString name="Tags">{base64.b64encode(chr(0).join(t).encode()).decode()}</BinaryString>'
class Frame:
    "a place and a turn that everything in a building hangs on"
    def __init__(s, p=(0, 0, 0), r=I): s.p, s.r = p, r
    def at(s, p, r=I): q = app(s.r, p); return [a+b for a, b in zip(s.p, q)], mul(s.r, r)
W0 = Frame()
def part(name, size, pos, col, mat='SmoothPlastic', f=W0, r=I, cls='Part', shape=1, tr=0, extra=(), kids=()):
    p, q = f.at(pos, r); c = (255 << 24) | (col[0] << 16) | (col[1] << 8) | col[2]
    pr = [s('Name', name), cf(p, q), v3('size', size), f'<Color3uint8 name="Color3uint8">{c}</Color3uint8>', tok('Material', MAT[mat]), '<bool name="Anchored">true</bool>']
    if cls == 'Part': pr.append(tok('shape', shape))
    if tr: pr.append(fl('Transparency', tr))
    return item(cls, pr + list(extra), kids)
def mesh(ty, scale=(1, 1, 1), off=(0, 0, 0), id=None): return item('SpecialMesh', [tok('MeshType', ty), v3('Scale', scale), v3('Offset', off)] + ([ident('MeshId', id)] if id else []))
def decal(face, id, name='Decal', cls='Decal', more=()): return item(cls, [s('Name', name), tok('Face', face), ident('Texture', id)] + list(more))
def model(name, kids, cls='Model', extra=()): return item(cls, [s('Name', name)] + list(extra), kids)
def save(name, body):
    x = '<roblox version="4">' + body + '<SharedStrings>' + ''.join(f'<SharedString md5="{k}">{v}</SharedString>' for k, v in SHARED.items()) + '</SharedStrings></roblox>'
    open(H + f'in/{name}.rbxmx', 'w', encoding='utf8').write(x); binary(H + f'in/{name}.rbxmx', H + f'in/{name}.rbxm')
def binary(a, b):
    j = H + 'tmp/x.project.json'; open(j, 'w').write(json.dumps({'name': os.path.basename(a).split('.')[0], 'tree': {'$path': a}})); r = subprocess.run([ROJO, 'build', j, '-o', b], capture_output=True, text=True)
    if r.returncode: print(r.stderr); sys.exit(1)
# ---------------------------------------------------------------- shapes that lie inside the file
KEY = bytes([86, 46, 110, 88, 49, 32, 48, 4, 52, 105, 12, 119, 12, 1, 94, 0, 26, 96, 55, 105, 29, 82, 43, 7, 79, 36, 89, 101, 83, 4, 122])
def phys(meshes, version=3):
    o = b'CSGPHS' + struct.pack('<I', version)
    if version == 7: o += b'\3' + struct.pack('<10f', *[1]*10)
    for v, f in meshes: o += struct.pack('<I16xI', 16, 16) + struct.pack('<4f', 0, 0, 0, 1) + struct.pack('<II', len(v)*3, 4) + b''.join(struct.pack('<3f', *p) for p in v) + struct.pack('<I', len(f)*3) + b''.join(struct.pack('<3I', *t) for t in f)
    return o
def pict(v, f):
    b = b'CSGMDL' + struct.pack('<I', 2) + bytes(32) + struct.pack('<II', len(v), 84)
    for p in v: b += struct.pack('<6f4BI2f16x3f16x', *p, 0, 1, 0, 200, 200, 200, 255, 2, 0, 0, 1, 0, 0)
    b += struct.pack('<I', len(f)*3) + b''.join(struct.pack('<3I', *t) for t in f)
    return bytes(x ^ KEY[i % 31] for i, x in enumerate(b))
def zstd(b):
    "a zstd frame that holds its bytes as they are"
    o = b'\x28\xb5\x2f\xfd' + bytes([0b10100000]) + struct.pack('<I', len(b)); parts = [b[i:i+100000] for i in range(0, len(b), 100000)]
    for i, p in enumerate(parts): o += struct.pack('<I', (len(p) << 3) | (i == len(parts)-1))[:3] + p
    return o
def phys8(ms):
    fr, fa, pr, po = [0], [], [0], []
    for v, f in ms: fa += [i for t in f for i in t]; fr.append(len(fa)); po += [c for p in v for c in p]; pr.append(len(po))
    raw = struct.pack(f'<I{len(fr)}I{len(fa)}I', len(fr), *fr, *fa) + struct.pack(f'<I{len(pr)}I{len(po)}f', len(pr), *pr, *po)
    return b'CSGPHS' + struct.pack('<I', 8) + b'\3\0' + zstd(struct.pack('<9I6f', 0, 0, 0, 0, 0, len(raw), 0, 0, 0, -6, -5, -.5, 6, 5, .5) + raw)
def pict5(v, f):
    n = len(v); idx = [i for t in f for i in t]; d = b''; at = 0
    for i in idx: q = i-at; at = i; d += bytes([q if q >= 0 else q+128]) if -64 <= q < 64 else bytes([128+((q >> 16) & 127), (q >> 8) & 255, q & 255])
    return bytes(x ^ KEY[i] for i, x in enumerate(b'CSGMDL' + struct.pack('<I', 5))) + struct.pack('<H', n) + b''.join(struct.pack('<3f', *p) for p in v) + struct.pack('<HI', n, n*6) + bytes(n*6) + struct.pack('<H', n) + bytes([200, 60, 60, 255])*n + struct.pack('<H', n) + b'\2'*n + struct.pack('<H', n) + bytes(n*8) + struct.pack('<HI', n, n*6) + bytes(n*6) + struct.pack('<II', len(idx), len(d)) + d + b'\2' + struct.pack('<2I', 0, len(idx))
def ident_box(c, z):
    v = [(c[0]+a*z[0]/2, c[1]+b*z[1]/2, c[2]+d*z[2]/2) for a in (-1, 1) for b in (-1, 1) for d in (-1, 1)]
    f = [(0, 1, 3), (0, 3, 2), (4, 6, 7), (4, 7, 5), (0, 4, 5), (0, 5, 1), (2, 3, 7), (2, 7, 6), (0, 2, 6), (0, 6, 4), (1, 5, 7), (1, 7, 3)]; return v, f
def join(ms):
    V, F = [], []
    for v, f in ms: o = len(V); V += v; F += [tuple(i+o for i in t) for t in f]
    return V, F
def inside(parts):
    "a small binary file for ChildData"
    global SHARED; keep, SHARED = SHARED, {}; open(H + 'tmp/c.rbxmx', 'w').write('<roblox version="4">' + model('c', parts, 'Folder') + '</roblox>'); SHARED = keep
    # Rojo writes one root; the parts of a union are roots themselves, so the reader has to look below a folder too
    j = H + 'tmp/c.project.json'; open(j, 'w').write(json.dumps({'name': 'c', 'tree': {'$path': H + 'tmp/c.rbxmx'}})); subprocess.run([ROJO, 'build', j, '-o', H + 'tmp/c.rbxm'], check=True, capture_output=True); return open(H + 'tmp/c.rbxm', 'rb').read()
def arch(name, pos, col, f, how):
    "a wall 12 x 10 x 1 with a gate 4 x 7 in it, as a union, in one of the ways a file can hold it"
    ms = [ident_box((-4, 0, 0), (4, 10, 1)), ident_box((4, 0, 0), (4, 10, 1)), ident_box((0, 3.5, 0), (4, 3, 1))]; init = v3('InitialSize', (12, 10, 1)); ex = [init]
    if how == 'picture': ex.append(shared('MeshData2', pict(*join(ms))))
    elif how == 'picture5': ex.append(shared('MeshData2', pict5(*join(ms))))
    elif how == 'hulls8': ex.append(shared('PhysicalConfigData', phys8(ms)))
    elif how == 'hulls3': ex.append(shared('PhysicalConfigData', phys(ms, 3)))
    elif how == 'hulls7': ex.append(shared('PhysicalConfigData', phys(ms, 7)))
    elif how == 'pieces': ex.append(shared('ChildData2', inside([part('w', (12, 10, 1), (0, 0, 0), col), part('hole', (4, 7, 2), (0, -1.5, 0), col, cls='NegateOperation')])))
    elif how == 'cloud': ex.append(ident('AssetId', 'rbxassetid://123456789'))
    return part(name, (12, 10, 1), pos, col, 'Brick', f, cls='UnionOperation', extra=ex)
# ---------------------------------------------------------------- a town
R = random.Random(5); truth = {}
G = [(39, 70, 45), (52, 142, 64), (40, 127, 71), (75, 151, 75)]; TRUNK = (106, 57, 9)
def tree(x, z, h, y=0, k='cone'):
    t = part('Trunk', (h*.13, h*.3, h*.13), (x, y+h*.15, z), TRUNK, 'Wood')
    if k == 'cone': return model('Tree', [t, part('Leaves', (h*.6, h*.75, h*.6), (x, y+h*.62, z), R.choice(G), kids=[mesh(5, (h*.6, h*.75, h*.6), id='http://www.roblox.com/asset/?id=1033714')])])
    return model('Tree', [t, part('Leaves', (h*.5, h*.5, h*.5), (x, y+h*.5, z), R.choice(G), shape=0 if k == 'ball' else 1, kids=[] if k == 'ball' else [mesh(3, (1, .8, 1))])])
def wall(f, a, b, y, h, holes, col, mat, name='Smooth Block Model', t=1):
    """a wall from a to b (x,z) with holes [(from, to, low, high)] cut out of it, in blocks, as the owner's maps have them"""
    L = math.dist(a, b); d = ((b[0]-a[0])/L, (b[1]-a[1])/L); yaw = math.atan2(-d[1], d[0]); out = []; cuts = sorted(holes); u = 0
    def put(u0, u1, y0, y1):
        if u1-u0 > .01 and y1-y0 > .01: m = (u0+u1)/2; out.append(part(name, (u1-u0, y1-y0, t), (a[0]+d[0]*m, y+(y0+y1)/2, a[1]+d[1]*m), col, mat, f, ry(yaw)))
    for (p, q, lo, hi) in cuts: put(u, p, 0, h); put(p, q, 0, lo); put(p, q, hi, h); u = q
    put(u, L, 0, h); return out
def house(name, x, z, yaw, w, d, floors, col, roof=(88, 80, 82), mat='SmoothPlastic', kind='gable', fh=11, y=0, doors=('front',), glass=(163, 194, 217)):
    """hollow, with a door 5 x 8 in each side of `doors`, windows 6 x 4, floors a stud thick, stairs up"""
    f = Frame((x, y, z), ry(yaw)); K = []; n = 0; X, Z = w/2, d/2; sides = {'front': ((-X, Z-.5), (X, Z-.5), w), 'back': ((X, -Z+.5), (-X, -Z+.5), w), 'left': ((-X+.5, -Z+1), (-X+.5, Z-1), d-2), 'right': ((X-.5, Z-1), (X-.5, -Z+1), d-2)}
    for i in range(floors):
        yy = .5 + i*fh
        if i == 0: K.append(part('Floor', (w, .5, d), (0, .25, 0), (160, 140, 110), 'WoodPlanks', f))
        else:
            # the hole the stairs come up through: 5 wide, 14 long, in the left back corner
            K += [part('Floor', (w-2-5, .5, d-2), (2.5, yy-.25, 0), (160, 140, 110), 'WoodPlanks', f), part('Floor', (5, .5, d-2-14), (-X+3.5, yy-.25, 7), (160, 140, 110), 'WoodPlanks', f)]
        for s_, (a, b, L) in sides.items():
            holes = []
            if i == 0 and s_ in doors: holes.append((L/2-2.5, L/2+2.5, 0, 8))
            for u in [L*.2, L*.8] + ([L/2] if L > 34 and not (i == 0 and s_ in doors) else []): holes.append((u-3, u+3, 3, 7)); n += 1
            K += wall(f, a, b, yy, fh-.5, holes, col, mat)
            dx, dz = (b[0]-a[0])/L, (b[1]-a[1])/L; ww = ry(math.atan2(-dz, dx))
            for (p, q, lo, hi) in holes:
                if lo: K.append(part('Window', (q-p, hi-lo, .3), (a[0]+dx*(p+q)/2, yy+(lo+hi)/2, a[1]+dz*(p+q)/2), glass, 'Glass' if mat == 'Brick' else 'SmoothPlastic', f, ww, tr=.3))
        if i+1 < floors:
            st = 11; K += [part('Step', (5, (j+1)*fh/st, 14/st), (-X+3.5, yy+(j+1)*fh/st/2, Z-2-14/st*(j+.5)-(d-2-14-2)), (120, 100, 80), 'Wood', f) for j in range(st)]
    top = .5 + floors*fh
    K.append(part('Ceiling', (w, .5, d), (0, top-.25, 0), (200, 200, 200), 'SmoothPlastic', f))
    if kind == 'gable':
        g = w*.3
        for q in (1, -1): K.append(item('WedgePart', [s('Name', 'Roof'), cf(*f.at((q*w/4, top+g/2, 0), ry(-q*math.pi/2))), v3('size', (d+2, g, w/2)), f'<Color3uint8 name="Color3uint8">{(255<<24)|(roof[0]<<16)|(roof[1]<<8)|roof[2]}</Color3uint8>', tok('Material', 272)]))
    else: K.append(part('Roof', (w+2, 1, d+2), (0, top+.5, 0), roof, 'Slate', f))
    truth.setdefault(name, []).append(dict(x=x, z=z, w=w, d=d, floors=floors, doors=len(doors), windows=n)); return model(name, K)
def road(a, b, w, y, col, mat='Concrete'):
    L = math.dist(a, b); return part('Road', (L, .2, w), ((a[0]+b[0])/2, y+.1, (a[1]+b[1])/2), col, mat, r=ry(math.atan2(-(b[1]-a[1]), b[0]-a[0])))
def mast(x, z, h, w=8):
    K = []; n = int(h/14)
    for i in range(n):
        c = (196, 40, 28) if i % 2 else (242, 243, 243)
        for a in (-1, 1):
            for b in (-1, 1): K.append(item('TrussPart', [s('Name', 'Truss'), cf((x+a*w/2, 7+i*14, z+b*w/2), I), v3('size', (2, 14, 2)), f'<Color3uint8 name="Color3uint8">{(255<<24)|(c[0]<<16)|(c[1]<<8)|c[2]}</Color3uint8>', tok('Material', 1088)]))
        for q in (0, 1): K.append(part('Brace', (.6, math.hypot(w, 14), .6), (x, 7+i*14, z+(q*2-1)*w/2), c, 'Metal', r=rz(math.atan2(w, 14)*(q*2-1))))
    K.append(part('Lamp', (3, 3, 3), (x, n*14+2, z), (255, 0, 0), 'Neon', shape=0, kids=[item('PointLight', [s('Name', 'PointLight'), fl('Range', 40), fl('Brightness', 3)])])); return model('RadioMast', K)
def common(y=0):
    "what stands in every map and must not be in the picture, and the strangest names there are"
    return [model('FL_Nodes', [part('Pad', (4, .2, 4), (20*i, y+.1, 5), (255, 200, 0), 'Neon', extra=[tags('FL_ItemSpawn', 'FL_FlowNode')]) for i in range(6)], 'Folder'),
            part('Kill\n"brick" \u2603 <&> ../../etc', (600, 1, 600), (0, y-40, 0), (255, 0, 0), tr=1), model('', [part('', (2, 2, 2), (3, y+1, 60), (10, 10, 10), 'Rock', extra=['<float name="Reflectance">0.5</float>'])]),
            item('Script', [s('Name', 'Virus?'), '<ProtectedString name="Source">while true do end</ProtectedString>'])]
def zombieville():
    K = [part('BasePlate', (666, 21, 666), (0, -10.5, 0), (92, 98, 60), 'Grass')]; rd = (150, 142, 146)
    pts = [(math.cos(t*math.pi/6)*75, math.sin(t*math.pi/6)*60) for t in range(13)]; K.append(model('Roads', [road(a, b, 18, .01*i, rd) for i, (a, b) in enumerate(zip(pts, pts[1:]))] + [road((75, 0), (330, 30), 18, .15, rd), road((-75, 0), (-330, -60), 18, .16, rd), road((0, 60), (20, 330), 18, .17, rd), road((0, -60), (-30, -330), 18, .18, rd)]))
    C = [(160, 96, 190), (238, 220, 176), (142, 196, 226), (166, 196, 178), (240, 240, 238), (150, 88, 60), (226, 184, 74)]; hs = []
    spots = [(-120, 70, .3), (-60, 125, -.2), (45, 130, .15), (130, 85, -.3), (140, -50, .2), (60, -125, .1), (-50, -120, -.15), (-135, -75, .4), (-215, 90, .1), (215, 100, -.1), (-220, -150, 0), (210, -160, .2), (110, 215, .3), (-110, 225, 0), (120, -240, .1), (-130, -245, .2), (0, 0, .5)]
    for i, (x, z, t) in enumerate(spots):
        if i == 16: continue
        hs.append(house(f'House {i%4}', x, z, t, R.choice([34, 40, 44]), R.choice([28, 32]), 1+(i % 5 == 1)+(i % 3 == 0), C[i % 7], kind='gable' if i % 3 else 'flat', doors=('front', 'back') if i % 2 else ('front',)))
    hs.append(house('Apartments', -30, 200, 0, 44, 40, 6, (214, 212, 220), kind='flat')); K.append(model('Houses', [model('Block A', hs[:8]), model('Block B', hs[8:])], 'Folder')); K.append(mast(5, 0, 170, 9))
    tr = []
    for _ in range(420):
        x, z = R.uniform(-300, 300), R.uniform(-300, 300)
        if math.hypot(x, z) > 90 and all(abs(x-a)+abs(z-b) > 52 for a, b, _ in spots) and abs(x+30)+abs(z-200) > 60: tr.append(tree(x, z, R.uniform(18, 34)))
    K.append(model('Trees', tr)); K += [part('Wall', (666, 60, 8), (0, 30, q*333), (120, 118, 116), 'Cobblestone') for q in (-1, 1)] + [part('Wall', (8, 60, 666), (q*333, 30, 0), (120, 118, 116), 'Cobblestone') for q in (-1, 1)]
    f = Frame((-20, 0, 25)); K.append(model('Unions', [arch(f'Union {h}', (16*i-30, 5, 0), (190, 90, 60), f, h) for i, h in enumerate(['picture', 'hulls3', 'hulls7', 'pieces', 'cloud'])]))
    K.append(part('Tank', (20, 20, 20), (-200, 30, 10), (150, 92, 64), 'CorrodedMetal', shape=2, r=rz(math.pi/2))); return model('Zombieville', K + common())
def shapes():
    "one of each: materials in the back row, shapes in the middle, unions and special meshes in front"
    K = [part('Plate', (220, 4, 170), (0, -2, 0), (99, 95, 98), 'Concrete')]; C = [(196, 74, 44), (124, 78, 50), (75, 151, 75), (163, 162, 165), (226, 184, 74), (99, 95, 98)]
    for i, m in enumerate(MAT): K.append(part(m, (14, 16, 14), (-100+(i % 12)*18, 8, -70+(i//12)*22), C[i % 6], m))
    sh = [('Ball', dict(shape=0)), ('Cylinder', dict(shape=2)), ('Up', dict(shape=2, r=rz(math.pi/2))), ('Wedge3', dict(shape=3)), ('WedgePart', dict(cls='WedgePart')), ('CornerWedge', dict(cls='CornerWedgePart')), ('Turned', dict(r=mul(ry(.6), rx(.5)))), ('Truss', dict(cls='TrussPart')), ('Glass', dict(mat='Glass', tr=.5)), ('Shiny', dict(tr=.3))]
    for i, (n, k) in enumerate(sh): K.append(part(n, (14, 14, 10) if n != 'Truss' else (4, 26, 4), (-90+i*20, 9 if n != 'Truss' else 13, 5), C[i % 6], **{'mat': 'SmoothPlastic', **k}))
    for i, ty in enumerate([0, 1, 2, 3, 4, 6, 7, 8, 11]): K.append(part(f'mesh{ty}', (10, 10, 10), (-90+i*20, 7, 32), C[i % 6], kids=[mesh(ty, (1, 1.2, 1))]))
    K.append(item('Part', [s('Name', 'CylMesh'), cf((90, 7, 32), I), v3('size', (10, 12, 10)), tok('Material', 272)], [item('CylinderMesh', [v3('Scale', (1, 1, 1))])]))
    f = Frame((0, 0, 60)); K += [arch(f'Union {h}', (16*i-94, 5, 0), (190, 90, 60), f, h) for i, h in enumerate(['picture', 'picture5', 'hulls3', 'hulls7', 'hulls8', 'pieces', 'cloud'])]
    K.append(part('Statue', (12, 20, 12), (50, 10, 60), (120, 160, 190), cls='MeshPart', extra=[ident('MeshId', 'rbxassetid://777'), v3('InitialSize', (6, 10, 6)), shared('PhysicalConfigData', phys([ident_box((0, -4, 0), (6, 2, 6)), ident_box((0, 1, 0), (2, 8, 2))], 7))])); K.append(part('Bush leaves', (14, 10, 14), (75, 5, 60), (75, 151, 75), cls='MeshPart', extra=[ident('MeshId', 'rbxassetid://778')])); return model('Shapes', K)
def big():
    "far more than any of the four: some thirteen thousand parts, in folders in folders"
    K = [part('BasePlate', (1500, 21, 1500), (0, -10.5, 0), (92, 98, 60), 'Grass')]; C = [(160, 96, 190), (238, 220, 176), (142, 196, 226), (166, 196, 178), (240, 240, 238)]; g = [(x, z) for x in range(-660, 661, 120) for z in range(-660, 661, 120)]
    h = [house('House', x, z, R.uniform(-.4, .4), 40, 32, R.choice([1, 2, 2]), R.choice(C), kind=R.choice(['gable', 'flat'])) for x, z in g]
    for _ in range(6): h = [model('Deeper', h, 'Folder')]
    return model('Big', K + h + [tree(R.uniform(-740, 740), R.uniform(-740, 740), R.uniform(14, 34)) for _ in range(1500)] + common())
def clinton():
    K = [part('Base', (420, 10, 360), (0, -5, 0), (96, 110, 58), 'Grass')]; dirt = (160, 72, 38); br = (164, 74, 44)
    K += [road((-210, 0), (210, 8), 44, 0, dirt, 'Sand'), road((40, 0), (30, 180), 36, .1, dirt, 'Sand')]
    K.append(house('Factory', -90, -75, 0, 90, 60, 2, br, (110, 62, 40), 'Brick', 'flat', doors=('front', 'right', 'back')))
    for q in (-25, 22): K.append(part('Silo', (24, 34, 34), (-90+q, 35, -75), (120, 62, 40), 'CorrodedMetal', shape=2, r=rz(math.pi/2)))
    K.append(house('Chicken', 40, -70, 0, 56, 44, 1, (226, 184, 74), (214, 206, 190), 'SmoothPlastic', 'flat', fh=18)); K.append(part('Stripe', (57, 5, 1), (40, 3, -92.6), (150, 40, 34)))
    K.append(house('Tower', 120, -70, .1, 34, 36, 4, br, (110, 62, 40), 'Brick', 'flat')); K.append(house('Shed', -80, 90, .2, 48, 32, 1, (222, 176, 66), (110, 62, 40), 'WoodPlanks')); K.append(house('Shop', 110, 90, -.15, 54, 34, 2, br, (110, 62, 40), 'Brick', 'flat', doors=('front', 'back')))
    K.append(mast(170, -140, 120, 6)); K += [tree(R.uniform(-200, 200), R.choice([R.uniform(-175, -120), R.uniform(130, 175)]), R.uniform(18, 30), k=R.choice(['cone', 'ball', 'mesh'])) for _ in range(60)]
    K.append(part('Sign', (30, 12, 1), (40, 28, -47), (240, 240, 235), kids=[decal(2, 'rbxassetid://111', 'Sign'), item('SurfaceGui', [s('Name', 'G'), tok('Face', 2)], [item('TextLabel', [s('Name', 'L'), s('Text', 'VOLT')])])]))
    return model('Clinton', K + common())
def crossroads():
    st = [tok(f'{k}Surface', v) for k, v in (('Top', 3), ('Bottom', 4))]; gr = (40, 127, 71); K = [part('Baseplate', (512, 4, 512), (0, -2, 0), gr, 'Plastic', extra=st)]
    K.append(model('Tower', [part('Smooth Block Model', (60, 70, 60), (-130, 35, -80), (120, 110, 100), 'Plastic')] + [part('Merlon', (10, 10, 6), (-130+a*13, 75, -80+q*27), (99, 95, 98), 'Plastic') for a in range(-2, 3) for q in (-1, 1)] + [part('Door', (14, 20, 1), (-130, 10, -49.4), (27, 42, 53))]))
    bk = [part('Pillar', (6, 90, 6), (130+a*24, 45, -80+b*24), (27, 27, 30), 'Plastic') for a in (-1, 0, 1) for b in (-1, 0, 1) if a or b] + [part('Glass', (60, 1.2, 60), (130, y, -80), (120, 160, 190), 'Plastic', tr=.4) for y in (30, 58)] + [part('Top', (64, 3, 64), (130, 91, -80), (27, 27, 30), 'Plastic')]
    K.append(model('Black Rock', bk + [part('Step', (8, 2, 6), (130, 2+i*2.6, -100+i*3.2), (245, 205, 48), 'Plastic') for i in range(12)]))
    K.append(part('Bridge', (170, 3, 26), (0, 50, -80), (160, 95, 53), 'Wood')); K.append(part('Ramp', (110, 2, 20), (-70, 14, 70), (218, 133, 65), 'Plastic', r=mul(ry(.4), rz(.26))))
    K.append(house('Little House', 120, 110, .1, 70, 48, 1, (215, 197, 154), (196, 40, 28), 'Plastic', fh=22)); K += [part('Sandy road', (512, .4, 40), (0, .2, 30), (226, 220, 188), 'Sand')]
    for x, z in [(-200, 40), (-190, 180), (0, 190), (210, 20), (20, -190), (-60, 150), (190, 200)]: K.append(model('Tree', [part('Trunk', (6, 30, 6), (x, 15, z), (124, 78, 50), 'Plastic', shape=1), part('Leaves', (32, 32, 32), (x, 42, z), (75, 151, 75), 'Plastic', shape=0)]))
    K += [part('Hill', (90, 40, 90), (-190, 0, -200), gr, 'Plastic', kids=[mesh(3)]), item('CornerWedgePart', [s('Name', 'CW'), cf((60, 6, 60), I), v3('size', (14, 12, 14)), tok('Material', 256)]), part('Pyr', (16, 14, 16), (85, 7, 40), (196, 40, 28), kids=[mesh(8)]), part('Ball', (18, 18, 18), (-20, 9, -20), (13, 105, 172), 'Plastic', shape=0)]
    return model('Crossroads', K + common())
def backrooms():
    N, c, h = 14, 34, 16; W = N*c; wp = (214, 196, 96); K = [part('Floor', (W, 2, W), (0, -1, 0), (190, 160, 92), 'Fabric')]; R2 = random.Random(9); seen = {(0, 0)}; st = [(0, 0)]; op = set()
    while st:
        x, y = st[-1]; n = [(x+a, y+b) for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1)) if 0 <= x+a < N and 0 <= y+b < N and (x+a, y+b) not in seen]
        if not n: st.pop(); continue
        q = R2.choice(n); op.add(frozenset(((x, y), q))); seen.add(q); st.append(q)
    for x in range(N):
        for y in range(N):
            for a, b in ((1, 0), (0, 1)):
                e = frozenset(((x, y), (x+a, y+b)))
                if x+a < N and y+b < N and e not in op and R2.random() < .62: px, pz = (x+.5+a*.5)*c-W/2, (y+.5+b*.5)*c-W/2; K.append(part('Wall', (2 if a else c+2, h, 2 if b else c+2), (px, h/2, pz), wp, 'Fabric', kids=[decal(5, 'rbxassetid://222', 'Wallpaper', 'Texture', [fl('StudsPerTileU', 4), fl('StudsPerTileV', 4)])]))
            if R2.random() < .25: K.append(part('Pillar', (6, h, 6), ((x+.5)*c-W/2, h/2, (y+.5)*c-W/2), wp, 'Fabric'))
            K.append(part('Celing Light', (8, .3, 4), ((x+.5)*c-W/2, h-.2, (y+.5)*c-W/2), (255, 250, 220), 'Neon'))
    K += [part('Wall', (W, h, 2), (0, h/2, q*W/2), wp, 'Fabric') for q in (-1, 1)] + [part('Wall', (2, h, W), (q*W/2, h/2, 0), wp, 'Fabric') for q in (-1, 1)]
    K += [part('Celing', (W/2, 2, W/2), (a*W/4, h+1, b*W/4), (230, 226, 200), 'Plastic') for a in (-1, 1) for b in (-1, 1)]
    return model('Backrooms', K + common(0))
def bad():
    good = open(H + 'in/Clinton.rbxm', 'rb').read(); x = open(H + 'in/Clinton.rbxmx', 'rb').read(); B = {}
    B['empty.rbxm'] = b''; B['text.rbxm'] = b'hello'; B['zip.rbxm'] = b'PK\3\4' + bytes(99); B['half.rbxm'] = good[:len(good)//2]; B['half.rbxmx'] = x[:len(x)//2]; B['head.rbxm'] = good[:40]
    B['huge.rbxm'] = good[:16] + struct.pack('<II', 10, 2**31-1) + good[24:]; B['picture.rbxm'] = b'\x89PNG\r\n' + bytes(500); B['nothing.rbxmx'] = b'<roblox version="4"></roblox>'; B['folder.rbxmx'] = b'<roblox version="4"><Item class="Folder" referent="a"><Properties><string name="Name">x</string></Properties></Item></roblox>'
    r = random.Random(1)
    for i in range(12): b = bytearray(good); [b.__setitem__(r.randrange(32, len(b)), r.randrange(256)) for _ in range(1+i*3)]; B[f'noise{i:02}.rbxm'] = bytes(b)
    deep = '<Item class="Model" referent="d"><Properties><string name="Name">d</string></Properties>'*3000; B['deep.rbxmx'] = ('<roblox version="4">' + deep + part('p', (1, 1, 1), (0, 0, 0), (1, 1, 1)) + '</Item>'*3000 + '</roblox>').encode()
    nan = part('p', (1, 1, 1), (0, 0, 0), (1, 1, 1)); B['nan.rbxmx'] = ('<roblox version="4">' + nan + nan.replace('<X>0</X>', '<X>NAN</X>', 1) + nan.replace('<X>1</X>', '<X>-5</X>', 1) + nan.replace('<X>1</X>', '<X>INF</X>', 1) + '</roblox>').encode()
    global SHARED; SHARED = {}; evil = [b'CSGPHS' + struct.pack('<I', 3) + struct.pack('<I16xI', 16, 16) + struct.pack('<4f', 0, 0, 0, 1) + struct.pack('<II', 2**32-1, 4) + b'\0'*20, b'CSGPHS\x08\0\0\0junkjunk', b'CSGMDL', b'\x15\x7d\x29\x15\x75\x6c\x35\x04\x34\x69' + b'\xff'*50, b'\xff'*300]
    ps = [part(f'u{i}', (4, 4, 4), (i*6, 2, 0), (200, 0, 0), cls='UnionOperation', extra=[shared('PhysicalConfigData', e), shared('MeshData2', e), shared('ChildData2', e)]) for i, e in enumerate(evil)]
    B['evil_unions.rbxmx'] = ('<roblox version="4">' + model('m', ps) + '<SharedStrings>' + ''.join(f'<SharedString md5="{k}">{v}</SharedString>' for k, v in SHARED.items()) + '</SharedStrings></roblox>').encode()
    for k, v in B.items(): open(H + 'bad/' + k, 'wb').write(v)
if __name__ == '__main__':
    for n, f in (('Zombieville', zombieville), ('Clinton', clinton), ('Crossroads', crossroads), ('Backrooms', backrooms)): SHARED = {}; b = f(); save(n, b); json.dump(truth, open(H + 'tmp/truth0.json', 'w')); print(n, os.path.getsize(H + f'in/{n}.rbxm'), 'bytes')
    j = H + 'tmp/place.project.json'; json.dump({'name': 'place', 'tree': {'$className': 'DataModel', 'ServerStorage': {'$className': 'ServerStorage', 'Maps': {'$className': 'Folder', **{n: {'$path': H + f'in/{n}.rbxmx'} for n in ('Zombieville', 'Clinton', 'Crossroads', 'Backrooms')}}}}}, open(j, 'w')); os.makedirs(H + 'place', exist_ok=True); subprocess.run([ROJO, 'build', j, '-o', H + 'place/All.rbxl'], check=True, capture_output=True)
    SHARED = {}; b = shapes(); save('Shapes', b); [os.replace(H + f'in/Shapes.{e}', H + f'big/Shapes.{e}') for e in ('rbxm', 'rbxmx') if os.path.isdir(H + 'big')]
    keep = dict(truth); SHARED = {}; b = big(); os.makedirs(H + 'big', exist_ok=True); save('Big', b); [os.replace(H + f'in/Big.{e}', H + f'big/Big.{e}') for e in ('rbxm', 'rbxmx')]; truth.clear(); truth.update(json.load(open(H + 'tmp/truth0.json')))
    bad(); json.dump(truth, open(H + 'truth.json', 'w'), indent=1)
