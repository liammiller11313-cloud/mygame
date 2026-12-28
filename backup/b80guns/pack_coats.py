#!/usr/bin/env python3
"""pack_coats.py: makes the paint for the guns ready for Studio's importer.

    python3 models/pack_coats.py <folder>
    python3 models/pack_coats.py models/source/coats/out_night first=3 patterns=night       the six of THE LONG NIGHT
    python3 models/pack_coats.py models/source/coats/out also=models/source/coats/out_night first=4 patterns=all guns=MAC10,P90
                                                            everything for a few guns that came later, their gold as well

The folder holds one folder per gun, named after the weapon's id, and in it the gun's coats as the painter left them:
Solid.png, Blotch.png, Tiger.png, Wally.png and Gold.png, with normal.png and rough.png that go with all of them.

A script may not change the pictures of a SurfaceAppearance, but it may clone a whole one. So this file has a small
square for every gun and pattern, PT_<weapon id>_<pattern>, whose only use is the SurfaceAppearance on it:
Shared/Util/GunPaint takes a copy of that and puts it on the gun. In a coat the picture's alpha says which of the two
colors of a paint is on, so one coat does for every paint with that pattern.

  * models/Paint-1.glb, and Paint-2.glb, Paint-3.glb when one would be too big: a gun is never cut in two;
  * a picture that several squares use is in the file once;
  * the squares stand in rows, a gun a row, so that the import can be looked at: a wall of samples;
  * a square is a little higher in its middle. A mesh with no depth at all is a thing importers have trouble with.

  * `first` is the number the files begin with. What the owner has imported once is never written over with something
    else: a Paint file that is there and has other patterns in it is left alone, and nothing is written at all.

Nothing but Python itself is needed."""
import hashlib, json, os, struct, sys, zlib

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from pack import write  # noqa: E402

PATTERNS = ('Solid', 'Blotch', 'Tiger', 'Wally', 'Gold')
NIGHT = ('Rain', 'Static', 'Cracks', 'Edition', 'Drips', 'Pools')  # Paint-3.glb
ALL = (*PATTERNS, *NIGHT, 'Gilt')  # Paint-4.glb: the guns out of Guns-6.glb, with their gold (pack_gold.py says what that is)
MOST = 45e6  # bytes a file
SIDE, STEP = 0.9, 1.0  # studs: how big a square is, and how far from one to the next
DEEP = 0.05  # and how much higher its middle is


def png(color, side=8):
    """A picture of one color: the gold's roughness and metal need no more."""
    rows = (b'\0' + bytes(color) * side) * side
    chunk = lambda kind, data: struct.pack('>I', len(data)) + kind + data + struct.pack('>I', zlib.crc32(kind + data))
    return b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', side, side, 8, 2, 0, 0, 0)) + chunk(b'IDAT', zlib.compress(rows, 9)) + chunk(b'IEND', b'')


POLISHED = png((0, 56, 255))  # green = rough (0.22), blue = metal


class File:
    def __init__(self):
        self.doc = {'asset': {'version': '2.0', 'generator': 'models/pack_coats.py'}, 'scene': 0, 'scenes': [{'nodes': []}], 'nodes': [], 'meshes': [], 'materials': [],
                    'textures': [], 'images': [], 'samplers': [{'magFilter': 9729, 'minFilter': 9987}], 'accessors': [], 'bufferViews': []}
        self.binary, self.known, self.rows = bytearray(), {}, 0
        h = SIDE / 2
        self.square = [self.numbers(v, w, kind) for v, w, kind in (
            ([(-h, -h, 0), (h, -h, 0), (h, h, 0), (-h, h, 0), (0, 0, DEEP)], 5126, 'VEC3'), ([(0, 0, 1)] * 5, 5126, 'VEC3'),
            ([(0, 1), (1, 1), (1, 0), (0, 0), (0.5, 0.5)], 5126, 'VEC2'), ([(n,) for a in range(4) for n in (a, (a + 1) % 4, 4)], 5123, 'SCALAR'))]

    def view(self, data):
        self.binary += b'\0' * (-len(self.binary) % 4)
        self.doc['bufferViews'].append({'buffer': 0, 'byteOffset': len(self.binary), 'byteLength': len(data)})
        self.binary += data
        return len(self.doc['bufferViews']) - 1

    def numbers(self, rows, kind, shape):
        data = b''.join(struct.pack('<%d%s' % (len(r), 'f' if kind == 5126 else 'H'), *r) for r in rows)
        self.doc['accessors'].append({'bufferView': self.view(data), 'componentType': kind, 'count': len(rows), 'type': shape,
                                      'min': [min(c) for c in zip(*rows)], 'max': [max(c) for c in zip(*rows)]})
        return len(self.doc['accessors']) - 1

    def picture(self, name, data):
        key = hashlib.sha1(data).hexdigest()
        if key not in self.known:
            self.doc['images'].append({'bufferView': self.view(data), 'mimeType': 'image/png', 'name': name})
            self.doc['textures'].append({'sampler': 0, 'source': len(self.doc['images']) - 1})
            self.known[key] = len(self.doc['textures']) - 1
        return {'index': self.known[key]}

    def gun(self, gun, pictures, patterns=PATTERNS):
        normal = self.picture(f'PT_{gun}_normal', pictures['normal'])
        for i, pattern in enumerate(patterns):
            name = f'PT_{gun}_{pattern}'
            rough = self.picture('PT_polished', POLISHED) if pattern == 'Gold' else self.picture(f'PT_{gun}_rough', pictures['rough'])
            bumps = normal
            if pattern == 'Gilt':
                from pack_gold import GLINT
                bumps, rough = self.picture(f'PT_{gun}_Gilt_normal', pictures['Gilt_normal']), self.picture('PT_glint', GLINT)
            material = {'name': name, 'normalTexture': bumps, 'pbrMetallicRoughness': {'baseColorTexture': self.picture(name, pictures[pattern]), 'metallicRoughnessTexture': rough}}
            # Said out loud, so that no program that reads the file throws the alpha away. The game itself says what it means (GunPaint).
            if pictures[pattern][25] in (4, 6): material['alphaMode'] = 'BLEND'
            self.doc['materials'].append(material)
            p, n, u, k = self.square
            self.doc['meshes'].append({'name': name, 'primitives': [{'attributes': {'POSITION': p, 'NORMAL': n, 'TEXCOORD_0': u}, 'indices': k, 'material': len(self.doc['materials']) - 1}]})
            self.doc['scenes'][0]['nodes'].append(len(self.doc['nodes']))
            self.doc['nodes'].append({'name': name, 'mesh': len(self.doc['meshes']) - 1, 'translation': [i * STEP, (self.rows + 0.5) * STEP, 0]})
        self.rows += 1

    def save(self, path):
        self.doc['buffers'] = [{'byteLength': len(self.binary) + (-len(self.binary) % 4)}]
        write(path, self.doc, bytes(self.binary))
        print(f'{path}: {os.path.getsize(path) / 1e6:.1f} MB, {self.rows} guns, {len(self.doc["meshes"])} squares, {len(self.doc["images"])} pictures')


def inside(path):
    """Which patterns a Paint file has."""
    with open(path, 'rb') as f:
        n, = struct.unpack_from('<I', f.read(20), 12)
        return {m['name'].rsplit('_', 1)[1] for m in json.loads(f.read(n))['meshes']}


def main(folder, out=HERE, first=1, patterns=PATTERNS, also=None, guns=None):
    files = [File()]
    for gun in sorted(d for d in os.listdir(folder) if os.path.isdir(os.path.join(folder, d)) and (not guns or d in guns)):
        # `also`: a second folder like the first, for what is not in that
        path = lambda name: next(p for p in (os.path.join(f, gun, name + '.png') for f in (folder, also or folder)) if os.path.exists(p))
        read = lambda name: open(path(name), 'rb').read()
        pictures = {name: read(name) for name in (*patterns, 'normal', 'rough', *(('Gilt_normal',) if 'Gilt' in patterns else ()))}
        if len(files[-1].binary) + sum(map(len, pictures.values())) > MOST - 4e5: files.append(File())
        files[-1].gun(gun, pictures, patterns)
    paths = [os.path.join(out, f'Paint-{i + first}.glb') for i in range(len(files))]
    for path in paths:
        if os.path.exists(path) and inside(path) != set(patterns): sys.exit(f'{path} has other patterns in it: say first=<a number that is free>. Nothing was written.')
    for one, path in zip(files, paths): one.save(path)


if __name__ == '__main__':
    if len(sys.argv) < 2: sys.exit(__doc__)
    said = dict(a.split('=', 1) for a in sys.argv[1:] if '=' in a)
    which = said.get('patterns', 'old')
    main(*[a for a in sys.argv[1:] if '=' not in a], first=int(said.get('first', 1)), patterns={'old': PATTERNS, 'night': NIGHT, 'all': ALL}.get(which) or tuple(which.split(',')),
         also=said.get('also'), guns=said['guns'].split(',') if 'guns' in said else None)
