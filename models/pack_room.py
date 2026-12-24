#!/usr/bin/env python3
"""pack_room.py: makes the living room out of Blender ready for Studio's importer, and for the game.

    python3 models/pack_room.py <folder>

The folder holds one folder per set (CLOTH, TABLE, WALLS). In each of them final/ has the set's .glb files (every
piece a mesh of its own, named LR_<Piece>, one material and its pictures inside) and pieces.json, and beside final/
lie the scripts it was made with. It can be run again whenever a piece has changed: everything is written anew.

What it does:
  * models/LivingRoom-1.glb: all the pieces in one file, each where it stands in the room, each set of pictures once;
  * src/server/Assets/ImportedRoomPieces.lua: where each piece's middle is, how big it is, what it turns about, and
    how it lies when nobody holds it. Assets/ImportedRoom finds the import by these numbers;
  * models/source/room/<SET>/: the scripts and pieces.json.

A piece with a frame of its own (a remote, a bowl) is modeled round 0, 0, 0, where the hand has it. In the file it is
put where it lies in the room, not turned, so that nothing lies on the floor in the middle.

The meshes and the pictures are not touched. Nothing but Python itself is needed."""
import json, math, os, shutil, sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from pack import join, read, write, V  # noqa: E402

OUT = os.path.join(HERE, 'LivingRoom-1.glb')
SOURCE = os.path.join(HERE, 'source', 'room')
TABLE = os.path.join(HERE, '..', 'src', 'server', 'Assets', 'ImportedRoomPieces.lua')
SETS = ('CLOTH', 'TABLE', 'WALLS')
MOST = 10000  # triangles a piece: the importer takes twice that
# Pieces with a frame of their own and no place to lie: where the file has them. A chain hangs by the door.
APART = {'LR_ChainLink': [6.86, 4.8, -10.92, 0]}


def pieces(folder):
    """Every piece of every set: what pieces.json says of it, and its box as the .glb has it."""
    out, files = {}, []
    for one in SETS:
        final = os.path.join(folder, one, 'final')
        said = json.load(open(os.path.join(final, 'pieces.json')))
        for name in sorted({row['file'] for row in said.values()}):
            doc, binary = read(os.path.join(final, name + '.glb'))
            assert len(doc['materials']) == 1, f'{name}: one material for the whole file'
            here = []
            for node in doc['nodes']:
                if 'mesh' not in node: continue
                own = node['name'].split('.')[0]
                assert own in said and own not in out, f'{name}: {own} is there twice, or pieces.json does not know it'
                assert not any(k in node for k in ('children', 'rotation', 'scale', 'matrix')), f'{own} is turned or scaled: apply it in Blender'
                parts = doc['meshes'][node['mesh']]['primitives']; assert len(parts) == 1, f'{own} has more than one material'
                box, at = doc['accessors'][parts[0]['attributes']['POSITION']], node.get('translation', [0, 0, 0])
                low, high = [a + b for a, b in zip(at, box['min'])], [a + b for a, b in zip(at, box['max'])]
                triangles = doc['accessors'][parts[0]['indices']]['count'] // 3
                assert triangles <= MOST, f'{own}: {triangles} triangles'
                row = dict(said[own], name=own, set=one, node=node, at=at, triangles=triangles,
                           middle=[(a + b) / 2 for a, b in zip(low, high)], box=[b - a for a, b in zip(low, high)])
                off = max(abs(a - b) for a, b in zip(row['middle'] + row['box'], row['center'] + row['size']))
                assert off < 0.01, f'{own}: pieces.json is {off:.3f} studs off the file'
                row['rest'] = said[own].get('rest') or APART.get(own)
                row['own'] = said[own].get('frame') == 'own'
                assert not row['own'] or row['rest'], f'{own} has no place to lie'
                here.append(own); out[own] = row
            files.append((name, doc, binary, here))
        lost = [n for n in said if n not in out]; assert not lost, f'{one}: not in any file: {lost}'
    return out, files


def table(all_):
    def turned(rest):
        x, y, z, turn, tip = (list(rest) + [0, 0])[:5]
        text = f'CFrame.new({x:g}, {y:g}, {z:g})'
        if turn or tip: text += f' * CFrame.Angles(0, {math.radians(turn):.5g}, 0)'
        return text + (f' * CFrame.Angles({math.radians(tip):.5g}, 0, 0)' if tip else '')
    rows = []
    for name in sorted(all_):
        d = all_[name]; from_ = d['rest'][:3] if d['own'] else [0, 0, 0]
        words = [f'center = {V([a + b for a, b in zip(d["middle"], from_)])}', f'size = {V(d["box"])}']
        if d['own']: words += [f'origin = {V(from_)}', f'rest = {turned(d["rest"])}']
        for key in ('hinge', 'axis', 'grip'):
            if d.get(key): words.append(f'{key} = {V(d[key])}')
        rows.append(f'\t{name} = {{\n' + ''.join(f'\t\t{w},\n' for w in words) + '\t},')
    text = '''--!strict
--[[
	ImportedRoomPieces — the living room modeled in Blender for the Campaign's film, as numbers.

	models/pack_room.py writes this file out of the .glb files it packs into one. Do not write in it by hand.
	Everything is in studs and in the room's own frame (Shared/Config/IntroConfig, Room), as it lies in the file.

	`center`   the middle of the piece's box
	`size`     how big that is
	`hinge`    a point on the line it turns about, and `axis` which way that line runs
	`origin`   only on what has a frame of its own, because it is held: where that frame's 0, 0, 0 lies in the file
	`rest`     where that frame is, and turned how, when it lies in the room and nobody holds it
	`grip`     in its own frame, the middle of the hand that holds it
]]

local function V(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end

export type Piece = {
	center: Vector3,
	size: Vector3,
	hinge: Vector3?,
	axis: Vector3?,
	origin: Vector3?,
	rest: CFrame?,
	grip: Vector3?,
}

local PIECES: { [string]: Piece } = {
''' + '\n'.join(rows) + f'''
}}

return table.freeze({{ File = "{os.path.basename(OUT)}", Pieces = PIECES }})
'''
    open(TABLE, 'w').write(text)


def sources(folder):
    shutil.rmtree(SOURCE, ignore_errors=True)
    def keep(at, to, names):
        os.makedirs(to, exist_ok=True)
        for n in sorted(names):
            text = open(os.path.join(at, n)).read()
            # (What only looks at somebody's own work tree is no source.)
            if '/home/' not in text: open(os.path.join(to, n), 'w').write(text)
    for one in SETS:
        at = os.path.join(folder, one)
        keep(at, os.path.join(SOURCE, one), [n for n in os.listdir(at) if n.endswith(('.py', '.c'))])
        shutil.copy(os.path.join(at, 'final', 'pieces.json'), os.path.join(SOURCE, one, 'pieces.json'))
    tool = os.path.join(folder, 'tool')
    if os.path.isdir(tool): keep(tool, os.path.join(SOURCE, 'tool'), [n for n in os.listdir(tool) if n.endswith(('.py', '.c', '.md'))])


def main(folder):
    all_, files = pieces(folder)
    whole = {'asset': {'version': '2.0', 'generator': 'models/pack_room.py'}, 'scene': 0, 'scenes': [{'nodes': [0]}], 'nodes': [{'name': 'LivingRoom', 'children': []}]}
    binary, pictures = b'', 0
    for name, doc, more, here in files:
        binary, first = join(whole, binary, doc, more); pictures += len(doc.get('images', []))
        for own in here:
            d = all_[own]; mesh = first + d['node']['mesh']; whole['meshes'][mesh]['name'] = own
            node = {'name': own, 'mesh': mesh}; at = [a + b for a, b in zip(d['at'], d['rest'][:3] if d['own'] else [0, 0, 0])]
            if any(at): node['translation'] = at
            whole['nodes'][0]['children'].append(len(whole['nodes'])); whole['nodes'].append(node)
        print(f'{name}: {len(here)} pieces, {sum(all_[n]["triangles"] for n in here)} triangles')
    whole['buffers'] = [{'byteLength': len(binary) + (-len(binary) % 4)}]
    write(OUT, {k: v for k, v in whole.items() if v != []}, binary)
    table(all_); sources(folder)
    print(f'{OUT}: {os.path.getsize(OUT) / 1e6:.1f} MB, {len(all_)} meshes, {sum(d["triangles"] for d in all_.values())} triangles, {len(files)} materials, {pictures} pictures')


if __name__ == '__main__':
    if len(sys.argv) != 2: sys.exit(__doc__)
    main(os.path.abspath(sys.argv[1]))
