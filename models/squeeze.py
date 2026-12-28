#!/usr/bin/env python3
"""squeeze.py: the same .glb with its pictures packed tighter. Not one texel changes (it looks, before it writes).

    python3 models/squeeze.py models/Guns-6.glb

Blender writes a PNG in a hurry. Packed again with care each is a fifth smaller, which is a fifth less to upload.
(python3 with pillow and numpy)"""
import io, json, os, struct, sys
import numpy as np
from PIL import Image


def main(path):
    data = open(path, 'rb').read(); size, = struct.unpack_from('<I', data, 12); doc = json.loads(data[20:20 + size]); old = data[28 + size:]
    pictures = {i['bufferView'] for i in doc['images']}; new = bytearray()
    for k, view in enumerate(doc['bufferViews']):
        part = old[view.get('byteOffset', 0):][:view['byteLength']]
        if k in pictures:
            image = Image.open(io.BytesIO(part)); out = io.BytesIO(); image.save(out, 'PNG', optimize=True)
            assert image.mode in ('RGB', 'RGBA') and np.array_equal(np.asarray(image), np.asarray(Image.open(io.BytesIO(out.getvalue())))), f'picture {k} came out different'
            if out.tell() < len(part): part = out.getvalue()
        new += b'\0' * (-len(new) % 4); view['byteOffset'], view['byteLength'] = len(new), len(part); new += part
    new += b'\0' * (-len(new) % 4); doc['buffers'] = [{'byteLength': len(new)}]
    text = json.dumps(doc, separators=(',', ':')).encode(); text += b' ' * (-len(text) % 4)
    with open(path, 'wb') as f: f.write(struct.pack('<4sII', b'glTF', 2, 28 + len(text) + len(new)) + struct.pack('<I4s', len(text), b'JSON') + text + struct.pack('<I4s', len(new), b'BIN\0') + new)
    print(f'{path}: {len(data) / 1e6:.2f} MB, now {os.path.getsize(path) / 1e6:.2f} MB')


if __name__ == '__main__':
    if len(sys.argv) < 2: sys.exit(__doc__)
    for p in sys.argv[1:]: main(p)
