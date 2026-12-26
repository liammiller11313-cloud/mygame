#!/usr/bin/env python3
"""pack_film.py: makes the Campaign's street, house and helicopter out of Blender ready for Studio's importer, and for
the game.

    python3 models/pack_film.py <folder>

The folder holds one folder per set (HELI, CABIN, HOUSE, STREET). In each of them final/ has the set's .glb files (every
piece a mesh of its own, named HC_ or ST_ and what it is, one material and its pictures inside) and pieces.json, and
beside final/ lie the scripts it was made with. It can be run again whenever a piece has changed: everything is written
anew.

What it does:
  * models/Cutscenes-2.glb: all of it in one file, each set of pictures once, so that one import brings both films'
    models: the house and the street of THE LAST QUIET NIGHT, and beside them the helicopter of the escape;
  * the blades of both rotors become pieces of their own (HC_MainBlades, HC_TailBlades): the escape makes blades that
    turn half clear, and not the hub they are on;
  * the pieces whose picture is another one than in the file before (Cutscenes-1.glb: a red cross on the helicopter's hull
    and its slid door, which is a protected emblem, and a red first-aid box in its cabin) have letters behind their names (NAMES). The game
    knows a piece by how its name begins, so it finds both, and by the letters it tells the new from the old;
  * src/server/Assets/ImportedCutscenePieces.lua: where each piece's middle is, how big it is and where its own frame
    is. Assets/ImportedCutscenes finds the import by these numbers;
  * models/source/cutscenes/<SET>/: the scripts and pieces.json.

The house stands in the living room's frame (Shared/Config/IntroConfig, Room). Cars, homes, the lamp and what else can
stand anywhere are modeled round 0, 0, 0 with the ground at 0, and lie in the file where the film has them, not turned.
The helicopter has the frame of Shared/Models/HelicopterModel and lies to the side, so that nothing is in anything.

The meshes and the pictures are not touched. Nothing but Python itself is needed."""
import array, json, math, os, shutil, struct, sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from pack import join, read, write, V  # noqa: E402

OUT = os.path.join(HERE, 'Cutscenes-2.glb')
SOURCE = os.path.join(HERE, 'source', 'cutscenes')
TABLE = os.path.join(HERE, '..', 'src', 'server', 'Assets', 'ImportedCutscenePieces.lua')
SETS = ('HOUSE', 'STREET', 'HELI', 'CABIN')
KINDS = {'ST_': 'STREET', 'HC_': 'HELICOPTER'}
MOST = 10000  # triangles a piece: the importer takes twice that
AWAY = [48, 0, 0]  # the helicopter's frame in the file
# What is cut in two: the shapes of a mesh that reach further than this from its axis are a piece of their own.
BLADES = {'HC_MainRotor': ('HC_MainBlades', 5), 'HC_TailRotor': ('HC_TailBlades', 1)}
# What a mesh is called in the file, where that is more than its piece's name. A picture that is changed again needs other letters.
NAMES = {'HC_Hull': 'HC_HullRing', 'HC_DoorSlid': 'HC_DoorSlidRing', 'HC_Kit': 'HC_KitGreen'}
# Frames of their own that pieces.json has only in words: x, y, z, turned about Y, tipped about X, rolled about Z.
RESTS = {'HC_Searchlight': [0, 2.45, -9.95, 0, -25, 0], 'HC_MainRotor': [0, 13.6, 0.4], 'HC_TailRotor': [-0.62, 12.2, 24, 0, 0, 90]}

KIND = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3}
CODE = {5126: 'f', 5123: 'H', 5125: 'I'}


def numbers(doc, binary, i):
    a = doc['accessors'][i]; view = doc['bufferViews'][a['bufferView']]
    assert 'byteStride' not in view and 'sparse' not in a
    start = view.get('byteOffset', 0) + a.get('byteOffset', 0); out = array.array(CODE[a['componentType']])
    out.frombytes(binary[start:start + a['count'] * KIND[a['type']] * out.itemsize])
    return out


def halves(points, index, far):
    """The triangles of the shapes that reach further than `far` from the Y axis, and the rest: two lists of corners."""
    ids, known = [], {}
    for i in range(0, len(points), 3): ids.append(known.setdefault(tuple(round(q, 4) for q in points[i:i + 3]), len(known)))
    up = list(range(len(known)))
    def top(x):
        while up[x] != x: up[x] = up[up[x]]; x = up[x]
        return x
    for t in range(0, len(index), 3):
        a = top(ids[index[t]])
        for j in (1, 2): up[top(ids[index[t + j]])] = a
    reach = {}
    for i, one in enumerate(ids): k = top(one); reach[k] = max(reach.get(k, 0), math.hypot(points[3 * i], points[3 * i + 2]))
    out, rest = [], []
    for t in range(0, len(index), 3): (out if reach[top(ids[index[t]])] > far else rest).extend(index[t:t + 3])
    return out, rest


def cut(doc, binary):
    """Cuts the blades off their hubs, and leaves out what nothing uses any more."""
    for node in [n for n in doc['nodes'] if n.get('name') in BLADES]:
        name, far = BLADES[node['name']]
        mesh = doc['meshes'][node['mesh']]; part = mesh['primitives'][0]
        channels = {k: numbers(doc, binary, v) for k, v in part['attributes'].items()}
        far_, near = halves(channels['POSITION'], numbers(doc, binary, part['indices']), far)
        assert far_ and near, f'{node["name"]} is not in two halves'
        for corners, called in ((near, node['name']), (far_, name)):
            order = {c: i for i, c in enumerate(dict.fromkeys(corners))}
            def add(values, kind, target, **more):
                nonlocal binary
                binary += b'\0' * (-len(binary) % 4)
                doc['bufferViews'].append({'buffer': 0, 'byteOffset': len(binary), 'byteLength': len(values) * values.itemsize, 'target': target})
                binary += values.tobytes()
                doc['accessors'].append({'bufferView': len(doc['bufferViews']) - 1, 'componentType': {v: k for k, v in CODE.items()}[values.typecode], 'count': len(values) // KIND[kind], 'type': kind, **more})
                return len(doc['accessors']) - 1
            fresh = {}
            for key, values in channels.items():
                w = {'POSITION': 3, 'NORMAL': 3, 'TEXCOORD_0': 2}[key]
                kept = array.array('f', [q for c in order for q in values[c * w:c * w + w]])
                box = {'min': [min(kept[i::3]) for i in range(3)], 'max': [max(kept[i::3]) for i in range(3)]} if key == 'POSITION' else {}
                fresh[key] = add(kept, f'VEC{w}', 34962, **box)
            index = add(array.array('H' if len(order) < 65535 else 'I', [order[c] for c in corners]), 'SCALAR', 34963)
            primitive = {**part, 'attributes': fresh, 'indices': index}
            if called == node['name']: doc['meshes'][node['mesh']] = {**mesh, 'primitives': [primitive]}
            else:
                doc['meshes'].append({'name': called, 'primitives': [primitive]})
                doc['nodes'].append({'name': called, 'mesh': len(doc['meshes']) - 1})
    # What is used, in its order, and everything counted anew.
    parts = [p for m in doc['meshes'] for p in m['primitives']]
    used = sorted({i for p in parts for i in (*p['attributes'].values(), p['indices'])}); place = {a: i for i, a in enumerate(used)}
    for p in parts: p['attributes'] = {k: place[v] for k, v in p['attributes'].items()}; p['indices'] = place[p['indices']]
    doc['accessors'] = [doc['accessors'][i] for i in used]
    views = sorted({a['bufferView'] for a in doc['accessors']} | {i['bufferView'] for i in doc['images']}); place = {v: i for i, v in enumerate(views)}
    out = b''
    fresh = []
    for v in views:
        view = doc['bufferViews'][v]; out += b'\0' * (-len(out) % 4)
        fresh.append({**view, 'byteOffset': len(out)}); out += binary[view.get('byteOffset', 0):view.get('byteOffset', 0) + view['byteLength']]
    for a in doc['accessors'] + doc['images']: a['bufferView'] = place[a['bufferView']]
    doc['bufferViews'] = fresh
    return doc, out


def pieces(folder):
    """Every piece of every set: what pieces.json says of it, its box as the .glb has it, and its own frame."""
    out, files, said_all = {}, [], {}
    for one in SETS: said_all[one] = json.load(open(os.path.join(folder, one, 'final', 'pieces.json')))
    everyone = {k: v for said in said_all.values() for k, v in said.items()}
    for one in SETS:
        said, final = said_all[one], os.path.join(folder, one, 'final')
        for name in sorted({row['file'] for row in said.values()}):
            doc, binary = cut(*read(os.path.join(final, name + '.glb')))
            assert len(doc['materials']) == 1, f'{name}: one material for the whole file'
            here = []
            for node in doc['nodes']:
                if 'mesh' not in node: continue
                own = node['name'].split('.')[0]; whole = next((k for k, v in BLADES.items() if v[0] == own), own)
                assert whole in said and own not in out, f'{name}: {own} is there twice, or pieces.json does not know it'
                assert not any(k in node for k in ('children', 'rotation', 'scale', 'matrix')), f'{own} is turned or scaled: apply it in Blender'
                parts = doc['meshes'][node['mesh']]['primitives']; assert len(parts) == 1, f'{own} has more than one material'
                box, at = doc['accessors'][parts[0]['attributes']['POSITION']], node.get('translation', [0, 0, 0])
                low, high = [a + b for a, b in zip(at, box['min'])], [a + b for a, b in zip(at, box['max'])]
                triangles = doc['accessors'][parts[0]['indices']]['count'] // 3
                assert triangles <= MOST, f'{own}: {triangles} triangles'
                row = {'name': own, 'set': one, 'kind': own[:3], 'node': node, 'at': at, 'triangles': triangles,
                       'middle': [(a + b) / 2 for a, b in zip(low, high)], 'box': [b - a for a, b in zip(low, high)]}
                if own == whole and own not in BLADES:
                    off = max(abs(a - b) for a, b in zip(row['middle'] + row['box'], said[own]['center'] + said[own]['size']))
                    assert off < 0.01, f'{own}: pieces.json is {off:.3f} studs off the file'
                # What sits on a car has the car's frame.
                row['own'] = said[whole].get('frame') == 'own'
                if row['own']:
                    from_ = said[whole] if whole in RESTS or 'rest' in said[whole] else everyone[said[whole]['of'][0]]
                    rest = list(RESTS.get(whole) or from_['rest']); rest += [0] * (6 - len(rest)); rest[5] = rest[5] or from_.get('roll', 0)
                    row['rest'] = rest
                away = AWAY if row['kind'] == 'HC_' else [0, 0, 0]
                row['origin'] = [a + b for a, b in zip(away, row['rest'][:3] if row['own'] else [0, 0, 0])]
                here.append(own); out[own] = row
            files.append((name, doc, binary, here))
        lost = [n for n in said if n not in out]; assert not lost, f'{one}: not in any file: {lost}'
    return out, files


def table(all_):
    def turned(rest):
        x, y, z, turn, tip, roll = rest
        text = f'CFrame.new({x:g}, {y:g}, {z:g})'
        if turn: text += f' * CFrame.Angles(0, {math.radians(turn):.5g}, 0)'
        if tip: text += f' * CFrame.Angles({math.radians(tip):.5g}, 0, 0)'
        return text + (f' * CFrame.Angles(0, 0, {math.radians(roll):.5g})' if roll else '')
    def rows(kind):
        out = []
        for name in sorted(all_):
            d = all_[name]
            if d['kind'] != kind: continue
            words = [f'center = {V([a + b for a, b in zip(d["middle"], d["origin"])])}', f'size = {V(d["box"])}']
            if any(d['origin']): words.append(f'origin = {V(d["origin"])}')
            if d['own']: words.append(f'rest = {turned(d["rest"])}')
            if name in NAMES: words.append(f'called = "{NAMES[name]}"')
            out.append(f'\t{name} = {{\n' + ''.join(f'\t\t{w},\n' for w in words) + '\t},')
        return '\n'.join(out)
    text = '''--!strict
--[[
	ImportedCutscenePieces — the house, the street and the helicopter modeled in Blender for the Campaign's two
	films, as numbers.

	models/pack_film.py writes this file out of the .glb files it packs into one. Do not write in it by hand.
	Everything is in studs, as it lies in the file.

	`center`   the middle of the piece's box
	`size`     how big that is
	`origin`   where the 0, 0, 0 of the piece's own frame lies in the file. Without it that is the file's own, which
	           is the living room's (Shared/Config/IntroConfig, Room)
	`rest`     only on what has a frame of its own (a car, a street lamp, a rotor): where that frame belongs, and
	           turned how, in the room's frame or the helicopter's (Shared/Models/HelicopterModel)
	`called`   only on what had another picture in an earlier file: what its mesh is called in this one, by which
	           the two are told apart (Assets/ImportedSet)
]]

local function V(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end

export type Piece = {
	center: Vector3,
	size: Vector3,
	origin: Vector3?,
	rest: CFrame?,
	called: string?,
}

local STREET: { [string]: Piece } = {
''' + rows('ST_') + '''
}

local HELICOPTER: { [string]: Piece } = {
''' + rows('HC_') + f'''
}}

return table.freeze({{ File = "{os.path.basename(OUT)}", Street = STREET, Helicopter = HELICOPTER }})
'''
    open(TABLE, 'w').write(text)


def sources(folder):
    shutil.rmtree(SOURCE, ignore_errors=True)
    for one in SETS:
        at, to = os.path.join(folder, one), os.path.join(SOURCE, one)
        os.makedirs(to)
        for n in sorted(os.listdir(at)):
            if not n.endswith(('.py', '.c', '.sh', '.json')): continue
            text = open(os.path.join(at, n)).read()
            # (What only looks at somebody's own work tree is no source.)
            if '/home/' not in text and '/tmp/' not in text: open(os.path.join(to, n), 'w').write(text)
        shutil.copy(os.path.join(at, 'final', 'pieces.json'), os.path.join(to, 'pieces.json'))


def main(folder):
    all_, files = pieces(folder)
    # (No piece may begin like another one's longer name, or the game would take it for that.)
    assert all(n in all_ and called.startswith(n) and not any(m.startswith(n) and m != n for m in all_) for n, called in NAMES.items())
    whole = {'asset': {'version': '2.0', 'generator': 'models/pack_film.py'}, 'scene': 0, 'scenes': [{'nodes': [0]}], 'nodes': [{'name': 'Cutscenes', 'children': []}]}
    binary, pictures = b'', 0
    for name, doc, more, here in files:
        binary, first = join(whole, binary, doc, more); pictures += len(doc.get('images', []))
        for own in here:
            d = all_[own]; mesh = first + d['node']['mesh']; called = NAMES.get(own, own); whole['meshes'][mesh]['name'] = called
            node = {'name': called, 'mesh': mesh}; at = [a + b for a, b in zip(d['at'], d['origin'])]
            if any(at): node['translation'] = at
            whole['nodes'][0]['children'].append(len(whole['nodes'])); whole['nodes'].append(node)
        print(f'{name}: {len(here)} pieces, {sum(all_[n]["triangles"] for n in here)} triangles')
    whole['buffers'] = [{'byteLength': len(binary) + (-len(binary) % 4)}]
    write(OUT, {k: v for k, v in whole.items() if v != []}, binary)
    table(all_); sources(folder)
    for start, kind in KINDS.items(): print(f'{kind}: {sum(1 for d in all_.values() if d["kind"] == start)} pieces, {sum(d["triangles"] for d in all_.values() if d["kind"] == start)} triangles')
    print(f'{OUT}: {os.path.getsize(OUT) / 1e6:.1f} MB, {len(all_)} meshes, {sum(d["triangles"] for d in all_.values())} triangles, {len(files)} materials, {pictures} pictures')


if __name__ == '__main__':
    if len(sys.argv) != 2: sys.exit(__doc__)
    main(os.path.abspath(sys.argv[1]))
