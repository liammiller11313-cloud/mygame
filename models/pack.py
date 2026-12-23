#!/usr/bin/env python3
"""pack.py <gun.glb out of Blender> <prefix> <out.glb>: makes a gun ready for Studio's importer.

A gun is several meshes, and the game knows each of them by name (src/server/Assets/ImportedModels.lua), so the
names have to be ones nobody else's model has: SawnOff_Barrels, and not Barrels. This gives them, drops the
helper points that Studio would make empty models of, and shows only the outside of every face. The meshes and
the pictures are not touched. At the end it prints what ImportedModels has to know: the middle of every mesh, in
studs, with the barrel -Z, the top +Y and (0, 0, 0) in the closed hand, and the point each moving one turns about.

Nothing but Python itself is needed."""
import json, struct, sys

SHORT = {'TriggerParts': 'Triggers'}


def read(path):
    data = open(path, 'rb').read()
    magic, version, _ = struct.unpack('<4sII', data[:12])
    assert magic == b'glTF' and version == 2, 'not a .glb'
    size = struct.unpack('<I', data[12:16])[0]
    return json.loads(data[20:20 + size]), data[20 + size:]


def write(path, doc, rest):
    text = json.dumps(doc, separators=(',', ':')).encode()
    text += b' ' * (-len(text) % 4)
    whole = 12 + 8 + len(text) + len(rest)
    with open(path, 'wb') as f:
        f.write(struct.pack('<4sII', b'glTF', 2, whole) + struct.pack('<I4s', len(text), b'JSON') + text + rest)


def main(source, prefix, out):
    doc, rest = read(source)
    nodes = [n for n in doc['nodes'] if 'mesh' in n]
    assert not any('children' in n or 'rotation' in n or 'scale' in n or 'matrix' in n for n in nodes), 'a mesh is turned or scaled: apply it in Blender'
    total = 0
    rows = []
    for node in nodes:
        name = prefix + '_' + SHORT.get(node['name'], node['name'])
        at = node.get('translation', [0, 0, 0])
        low, high, count = [9e9] * 3, [-9e9] * 3, 0
        for part in doc['meshes'][node['mesh']]['primitives']:
            box = doc['accessors'][part['attributes']['POSITION']]
            low = [min(a, b) for a, b in zip(low, box['min'])]
            high = [max(a, b) for a, b in zip(high, box['max'])]
            count += doc['accessors'][part['indices']]['count'] // 3
        assert len(doc['meshes'][node['mesh']]['primitives']) == 1, name + ' has more than one material'
        node['name'] = doc['meshes'][node['mesh']]['name'] = name
        rows.append((name, [a + (l + h) / 2 for a, l, h in zip(at, low, high)], at, [h - l for l, h in zip(low, high)], count))
        total += count
    doc['nodes'] = nodes
    doc['scenes'][doc.get('scene', 0)]['nodes'] = list(range(len(nodes)))
    for material in doc.get('materials', []):
        material.pop('doubleSided', None)
    write(out, doc, rest)
    print(f'{out}: {total} triangles in {len(nodes)} meshes, {len(doc.get("images", []))} pictures')
    v = lambda p: 'V(' + ', '.join(f'{round(q, 4) + 0:g}' for q in p) + ')'
    print('meshes = {')
    for name, middle, _, _, _ in rows: print(f'\t{name} = {v(middle)},')
    print('}\nturns about = {')
    for name, _, at, _, _ in rows: print(f'\t{name} = {v(at)},')
    print('}')
    for name, _, _, size, count in rows: print(f'  {name}: {v(size)}, {count} triangles')


if __name__ == '__main__':
    main(*sys.argv[1:4])
