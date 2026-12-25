"""cards.py: the plates of painted tin that lie beside the spray cans: one for every paint of GunsmithConfig, with its true
pattern, made by the painter that paints the guns (../../coats/make_coats.py). A plate lies flat round its own 0, 0, 0:
.66 wide (x), .44 deep (z), face up, .024 thick. python3 cards.py writes final/CARDS1.glb, its pictures and pieces.json."""
import json, os, struct, sys
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, os.path.join(HERE, '..', '..', 'coats'))
import numpy as np
from PIL import Image
import make_coats as mc, paints, wally
WIDE, DEEP, HIGH = .66, .44, .024
W, H, COLS = 1024, 512, 5                       # the picture; a plate has 204 x 124 of it, about 300 to a stud
CW, CH, PAD = W // COLS, H // 4, 4
lin = lambda c: (np.asarray(c, 'f8') / 255) ** 2.2


class Plate:
    """A flat piece, as the painter wants a gun: places in space, and how it is worn."""
    def __init__(g, seed):
        w, h = CW - 2 * PAD, CH - 2 * PAD; g.w, g.h = w, h; u, v = np.meshgrid((np.arange(w) + .5) / w, (np.arange(h) + .5) / h); g.u, g.v = u.ravel(), v.ravel()
        x, y = (g.u - .5) * WIDE, (.5 - g.v) * DEEP; g.x, g.y = x, y; at = seed * 1.37                                        # each plate from another place of the pattern
        g.P = np.stack([np.full_like(x, .05), y + at, x - at * .6], 1).astype('f4'); g.small = True; n = mc.noise
        g.fine, g.mid, big = n(g.P, 92, 2, seed + 3), n(g.P, 20, 3, seed + 2), n(g.P, 3.3, 3, seed + 1)
        edge = np.minimum(np.minimum(g.u, 1 - g.u) * WIDE, np.minimum(g.v, 1 - g.v) * DEEP); e = 1 - np.clip(edge / .024, 0, 1)
        hole = np.hypot(x + WIDE / 2 - .052, y - DEEP / 2 + .052); g.hole = 1 - mc.S(hole, .017, .021); e = np.maximum(e, 1 - np.clip((hole - .019) / .014, 0, 1))
        g.bare = mc.S(e * (.55 + .5 * np.clip(.5 + .55 * big, 0, 1)) + .22 * g.mid + .14 * g.fine, .56, .74)
        rng = np.random.default_rng(seed + 50)
        for _ in range(3):                       # what lying in a drawer does to it: hair thin, and to a point at both ends
            a, b, t, l = rng.uniform(-.3, .3), rng.uniform(-.18, .18), rng.normal(.3, .5), rng.uniform(.06, .2); s = (x - a) * np.cos(t) + (y - b) * np.sin(t); q = np.abs(-(x - a) * np.sin(t) + (y - b) * np.cos(t) + .02 * s * s / l)
            g.bare = np.maximum(g.bare, mc.S(.0030 * np.sqrt(np.clip(1 - np.abs(s) / (l / 2), 0, 1)) - q, -.0008, .0016) * .55 * np.clip(.7 + g.fine, 0, 1))
        g.shade = np.clip((1 - .06 * np.clip(.5 + big, 0, 1.4)) * (1 - .05 * np.clip(.5 + g.fine, 0, 1)) * (1 - .10 * e * (1 - g.bare)), .1, 1); g.metal = np.clip(.46 * (1 + .2 * g.mid + .15 * g.fine), .1, .7)

    def Wally(g):
        half, p, ink = .100, np.ones(len(g.x)), np.zeros(len(g.x))
        for a, b, t in ((-.205, .055, .16), (.012, -.045, -.12), (.222, .060, .10), (-.13, -.235, .3), (.235, -.225, -.3), (-.40, -.13, .1)):
            u, v = (g.x - a) / half, (g.y - b) / half; u, v = u * np.cos(t) + v * np.sin(t), -u * np.sin(t) + v * np.cos(t); on = (np.abs(u) < 1) & (np.abs(v) < 1); c, i = wally.look(u, v, half * CW / WIDE)
            p = np.where(on, np.minimum(p, c), p); ink = np.where(on, np.maximum(ink, i), ink)
        g.ink = ink; return p

    def look(g, paint):
        """linear color, how rough, how metal"""
        g.ink = 0; gold = paint['pattern'] == 'Gold'
        p = g.Wally() if paint['pattern'] == 'Wally' else np.ones(len(g.x)) if paint['pattern'] in ('Solid', 'Gold') else getattr(mc.Gun, paint['pattern'])(g)
        w = g.bare * (0 if gold else 1); s = g.shade ** 2.2 * (1 - w) * (1 - g.ink)
        c = p[:, None] * s[:, None] * lin(paint['first']) + (1 - p)[:, None] * s[:, None] * lin(paint['second']) + (w * g.metal ** 2.2)[:, None] + (np.asarray(g.ink) * (1 - w) * .012)[..., None] * np.ones(3)
        rough = np.full(len(w), .22) + .05 * g.fine if gold else (.72 + .06 * g.mid) * (1 - w) + .38 * w; metal = np.ones(len(w)) if gold else .55 * w
        c = c * (1 - g.hole)[:, None] + g.hole[:, None] * .010; rough = rough * (1 - g.hole) + .9 * g.hole; metal = metal * (1 - g.hole)
        return c, rough, metal


def box(name, cell, metal):
    """top and four sides; nobody sees it from below"""
    x, y, z = WIDE / 2, HIGH / 2, DEEP / 2; i, j = cell; u = lambda a: (i * CW + PAD + a * (CW - 2 * PAD)) / W; v = lambda b: (j * CH + PAD + b * (CH - 2 * PAD)) / H; mu, mv = [(q + .5) / s for q, s in zip(metal, (W, H))]
    P, N, U, I = [], [], [], []
    def quad(pts, n, uv): k = len(P); P.extend(pts); N.extend([n] * 4); U.extend(uv); I.extend([k, k + 1, k + 2, k, k + 2, k + 3])
    quad([(-x, y, z), (x, y, z), (x, y, -z), (-x, y, -z)], (0, 1, 0), [(u(0), v(1)), (u(1), v(1)), (u(1), v(0)), (u(0), v(0))]); m = [(mu, mv)] * 4
    quad([(-x, -y, z), (x, -y, z), (x, y, z), (-x, y, z)], (0, 0, 1), m); quad([(x, -y, -z), (-x, -y, -z), (-x, y, -z), (x, y, -z)], (0, 0, -1), m)
    quad([(x, -y, z), (x, -y, -z), (x, y, -z), (x, y, z)], (1, 0, 0), m); quad([(-x, -y, -z), (-x, -y, z), (-x, y, z), (-x, y, -z)], (-1, 0, 0), m)
    return np.array(P, '<f4'), np.array(N, '<f4'), np.array(U, '<f4'), np.array(I, '<u2')


def main():
    color, orm = np.full((H, W, 3), 60, 'u1'), np.zeros((H, W, 3), 'u1'); orm[..., 1] = 180; cells = {}
    for k, (name, paint) in enumerate(paints.PAINTS.items()):
        i, j = k % COLS, k // COLS; g = Plate(k + 1); c, r, m = g.look(paint); a = np.clip(c, 0, 1) ** (1 / 2.2); a = np.round(a * 255).astype('u1').reshape(g.h, g.w, 3); q = np.stack([np.zeros_like(r), r, m], 1); q = np.round(np.clip(q, 0, 1) * 255).astype('u1').reshape(g.h, g.w, 3)
        pad = lambda t: np.pad(t, ((PAD, PAD), (PAD, PAD), (0, 0)), mode='edge'); color[j * CH:(j + 1) * CH, i * CW:(i + 1) * CW] = pad(a); orm[j * CH:(j + 1) * CH, i * CW:(i + 1) * CW] = pad(q); cells[name] = (i, j)
    k = len(cells); i, j = k % COLS, k // COLS; y, x = j * CH + CH // 2, i * CW + CW // 2; color[j * CH:(j + 1) * CH, i * CW:(i + 1) * CW] = 122; orm[j * CH:(j + 1) * CH, i * CW:(i + 1) * CW] = (0, 100, 150)
    out = os.path.join(HERE, 'final'); os.makedirs(out, exist_ok=True); pics = []
    for n, a in (('color', color), ('rough', orm)): f = f'{out}/CARDS1_{n}.png'; mc.save(Image.fromarray(a), f); pics.append(open(f, 'rb').read())
    doc = {'asset': {'version': '2.0', 'generator': 'cards.py'}, 'scene': 0, 'scenes': [{'nodes': []}], 'nodes': [], 'meshes': [], 'accessors': [], 'bufferViews': [], 'samplers': [{'magFilter': 9729, 'minFilter': 9987}],
           'materials': [{'name': 'CARDS1', 'pbrMetallicRoughness': {'baseColorTexture': {'index': 0}, 'metallicRoughnessTexture': {'index': 1}}}], 'textures': [{'sampler': 0, 'source': 0}, {'sampler': 0, 'source': 1}], 'images': []}
    data = b''
    def view(b, **more):
        nonlocal data; data += b'\0' * (-len(data) % 4); doc['bufferViews'].append({'buffer': 0, 'byteOffset': len(data), 'byteLength': len(b), **more}); data += b; return len(doc['bufferViews']) - 1
    def acc(a, kind, target): v = view(a.tobytes(), target=target); q = {'bufferView': v, 'componentType': 5123 if a.dtype == np.dtype('<u2') else 5126, 'count': len(a), 'type': kind}; q.update({'min': a.min(0).tolist(), 'max': a.max(0).tolist()} if kind == 'VEC3' else {}); doc['accessors'].append(q); return len(doc['accessors']) - 1
    said = {}
    for name, cell in cells.items():
        P, N, U, I = box(name, cell, (x, y)); own = 'GS_Card_' + name; at = {'POSITION': acc(P, 'VEC3', 34962), 'NORMAL': acc(N, 'VEC3', 34962), 'TEXCOORD_0': acc(U, 'VEC2', 34962)}
        doc['meshes'].append({'name': own, 'primitives': [{'attributes': at, 'indices': acc(I, 'SCALAR', 34963), 'material': 0}]}); doc['nodes'].append({'name': own, 'mesh': len(doc['meshes']) - 1}); doc['scenes'][0]['nodes'].append(len(doc['nodes']) - 1)
        said[own] = {'center': [0, 0, 0], 'size': [WIDE, HIGH, DEEP], 'triangles': len(I) // 3, 'file': 'CARDS1', 'frame': 'own'}
    for n, b in zip(('CARDS1_color', 'CARDS1_metalness-CARDS1_roughness'), pics): doc['images'].append({'bufferView': view(b), 'mimeType': 'image/png', 'name': n})
    data += b'\0' * (-len(data) % 4); doc['buffers'] = [{'byteLength': len(data)}]; j = json.dumps(doc, separators=(',', ':')).encode(); j += b' ' * (-len(j) % 4)
    open(f'{out}/CARDS1.glb', 'wb').write(struct.pack('<4sII', b'glTF', 2, 28 + len(j) + len(data)) + struct.pack('<I4s', len(j), b'JSON') + j + struct.pack('<I4s', len(data), b'BIN\0') + data)
    json.dump(said, open(f'{out}/pieces.json', 'w'), indent=1); print(len(said), 'plates,', os.path.getsize(f'{out}/CARDS1.glb') // 1024, 'KB')


if __name__ == '__main__': main()
