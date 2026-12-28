#!/usr/bin/env python3
"""pack_puzzle.py: makes the things of the light towers' puzzles out of Blender ready for Studio's importer, and for the
game.

    python3 models/pack_puzzle.py [<folder>]

The folder (models/source/puzzle when none is given) holds one folder per thing: CAN, KEY, FUSE, CASE, BOX. In each of them final/ has the
thing's .glb (every piece a mesh of its own, named PZ_ and what it is, one material and its pictures inside) and
pieces.json, and beside final/ lie the scripts it was made with (python build.py makes final/). It can be run again
whenever one of them has changed: everything is written anew.

What it does:
  * models/Puzzle-1.glb: all of it in one file, so that one import brings all of them;
  * src/server/Assets/ImportedPuzzlePieces.lua: where each piece's middle is, how big it is and where its thing's own
    0, 0, 0 lies in the file. Assets/ImportedPuzzle knows an import by these numbers;
  * models/source/puzzle/: the scripts and pieces.json, when the folder is another one.

One more thing is one more line in GROUPS here, and one more entry in THINGS of Round/Campaign/TowerPuzzleMeshes.lua,
which says what each piece is called in the game. The meshes and the pictures are not touched. Nothing but Python itself
is needed."""
import json, os, shutil, sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from pack import join, read, write, V  # noqa: E402

OUT = os.path.join(HERE, 'Puzzle-1.glb')
SOURCE = os.path.join(HERE, 'source', 'puzzle')
TABLE = os.path.join(HERE, '..', 'src', 'server', 'Assets', 'ImportedPuzzlePieces.lua')
# Each thing: its folder, how many triangles it may have, and where its own 0, 0, 0 lies in the file. They stand side by
# side there, each as high over the ground as in the game, so that nothing is in anything.
GROUPS = (
    ('CAN', 6000, (0, 0.8, 0)),
    ('KEY', 2500, (2.6, 0.09, 0)),
    ('FUSE', 2000, (4.8, 0.24, 0)),
    ('CASE', 3500, (7.4, 0, 0)),
    ('BOX', 6000, (13.4, 3.85, 0)),   # its stand reaches 0.3 into the ground
)
MOST = 12e6  # bytes of the whole file


def pieces(folder):
    """Every piece of every thing: what pieces.json says of it, and its box as the .glb has it."""
    out, files = {}, []
    for name, most, origin in GROUPS:
        final = os.path.join(folder, name, 'final')
        said = json.load(open(os.path.join(final, 'pieces.json')))
        doc, binary = read(os.path.join(final, name + '.glb'))
        assert len(doc['materials']) == 1, f'{name}: one material for the whole thing'
        here = []
        for node in doc['nodes']:
            if 'mesh' not in node: continue
            own = node['name'].split('.')[0]
            assert own.startswith('PZ_') and own in said and own not in out, f'{name}: {own} is there twice, or pieces.json does not know it'
            assert not any(k in node for k in ('children', 'rotation', 'scale', 'matrix')), f'{own} is turned or scaled: apply it in Blender'
            parts = doc['meshes'][node['mesh']]['primitives']; assert len(parts) == 1, f'{own} has more than one material'
            box, at = doc['accessors'][parts[0]['attributes']['POSITION']], node.get('translation', [0, 0, 0])
            low, high = [a + b for a, b in zip(at, box['min'])], [a + b for a, b in zip(at, box['max'])]
            row = {'node': node, 'at': at, 'origin': origin, 'triangles': doc['accessors'][parts[0]['indices']]['count'] // 3,
                   'middle': [(a + b) / 2 for a, b in zip(low, high)], 'box': [b - a for a, b in zip(low, high)]}
            off = max(abs(a - b) for a, b in zip(row['middle'] + row['box'], said[own]['center'] + said[own]['size']))
            assert off < 0.01, f'{own}: pieces.json is {off:.3f} studs off the file'
            here.append(own); out[own] = row
        lost = [n for n in said if n not in here]; assert not lost, f'{name}: not in its file: {lost}'
        total = sum(out[n]['triangles'] for n in here); assert total <= most, f'{name}: {total} triangles, {most} are allowed'
        files.append((name, doc, binary, here))
    return out, files


def table(files, all_):
    rows = []
    for name, _, _, here in files:
        rows.append(f'\t-- {name}')
        for own in sorted(here):
            d = all_[own]
            rows += [f'\t{own} = {{', f'\t\tcenter = {V([a + b for a, b in zip(d["middle"], d["origin"])])},', f'\t\tsize = {V(d["box"])},', f'\t\torigin = {V(d["origin"])},', '\t},']
    text = '''--!strict
--[[
	ImportedPuzzlePieces — the things of the light towers' puzzles modeled in Blender, as numbers.

	models/pack_puzzle.py writes this file out of the .glb files it packs into one. Do not write in it by hand.
	Everything is in studs, as it lies in the file.

	`center`   the middle of the piece's box
	`size`     how big that is
	`origin`   where the 0, 0, 0 of its thing lies in the file: the middle the same thing has when it is laid out of
	           parts (Round/Campaign/TowerPuzzleThings, TowerPuzzleModels)
]]

local function V(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end

export type Piece = { center: Vector3, size: Vector3, origin: Vector3? }

local PIECES: { [string]: Piece } = {
''' + '\n'.join(rows) + f'''
}}

return table.freeze({{ File = "{os.path.basename(OUT)}", Pieces = PIECES }})
'''
    open(TABLE, 'w').write(text)


def sources(folder):
    if os.path.realpath(folder) == os.path.realpath(SOURCE): return
    for at, to in [(folder, SOURCE)] + [(os.path.join(folder, g[0]), os.path.join(SOURCE, g[0])) for g in GROUPS]:
        os.makedirs(to, exist_ok=True)
        for n in sorted(os.listdir(at)):
            if n.endswith('.py'): shutil.copy(os.path.join(at, n), os.path.join(to, n))
        if at != folder:
            os.makedirs(os.path.join(to, 'final'), exist_ok=True)
            for n in sorted(os.listdir(os.path.join(at, 'final'))): shutil.copy(os.path.join(at, 'final', n), os.path.join(to, 'final', n))


def main(folder):
    all_, files = pieces(folder)
    whole = {'asset': {'version': '2.0', 'generator': 'models/pack_puzzle.py'}, 'scene': 0, 'scenes': [{'nodes': [0]}], 'nodes': [{'name': 'Puzzle', 'children': []}]}
    binary = b''
    for name, doc, more, here in files:
        binary, first = join(whole, binary, doc, more)
        for own in here:
            d = all_[own]; mesh = first + d['node']['mesh']; whole['meshes'][mesh]['name'] = own
            whole['nodes'][0]['children'].append(len(whole['nodes'])); whole['nodes'].append({'name': own, 'mesh': mesh, 'translation': [a + b for a, b in zip(d['at'], d['origin'])]})
        print(f'{name}: {len(here)} pieces, {sum(all_[n]["triangles"] for n in here)} triangles')
    whole['buffers'] = [{'byteLength': len(binary) + (-len(binary) % 4)}]
    write(OUT, {k: v for k, v in whole.items() if v != []}, binary)
    size = os.path.getsize(OUT); assert size < MOST, f'{size / 1e6:.1f} MB'
    table(files, all_); sources(folder)
    print(f'{os.path.relpath(OUT)}: {len(all_)} pieces, {size / 1e6:.1f} MB')


if __name__ == '__main__':
    if len(sys.argv) > 2: sys.exit(__doc__)
    main(os.path.abspath(sys.argv[1]) if len(sys.argv) == 2 else SOURCE)
