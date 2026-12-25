#!/usr/bin/env python3
"""pack_smith.py: makes the workbench out of Blender ready for Studio's importer, and for the game.

    python3 models/pack_smith.py <folder>

The folder holds one folder per set (BENCH, TOOLS, PARTS, CHARMS, CARDS). In each of them final/ has the set's .glb files
(every piece a mesh of its own, named GS_, GP_ or GC_ and what it is, one material and its pictures inside) and
pieces.json, and beside final/ lie the scripts it was made with. It can be run again whenever a piece has changed:
everything is written anew.

What it does:
  * models/Gunsmith-1.glb: all the pieces in one file, each set of pictures once;
  * src/server/Assets/ImportedSmithPieces.lua: how big each piece is, where its middle is in its own frame, and the
    points in it. Assets/ImportedSmith knows an import by these numbers, and gives every piece its frame back;
  * models/source/smith/<SET>/: the scripts and pieces.json.

What stands on the bench lies in the file where it stands. A piece with a frame of its own (a sight, a spray can, a
cartridge) is modeled round 0, 0, 0; in the file those lie in rows in front of the bench, not turned, so that nobody
who opens it finds forty things in one place.

The meshes and the pictures are not touched. Nothing but Python itself is needed."""
import json, os, shutil, sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from pack import join, read, write, V  # noqa: E402

OUT = os.path.join(HERE, 'Gunsmith-1.glb')
SOURCE = os.path.join(HERE, 'source', 'smith')
TABLE = os.path.join(HERE, '..', 'src', 'server', 'Assets', 'ImportedSmithPieces.lua')
SETS = ('BENCH', 'TOOLS', 'PARTS', 'CHARMS', 'CARDS')
MOST = 10000  # triangles a piece: the importer takes twice that
ALL = 28500  # and a set
# The points of a piece by their names in pieces.json, and what the game calls them (Shared/Util/SmithPieces).
POINTS = {'line': 'Line', 'lens': 'Lens', 'glow': 'Glow', 'hold': 'Hold', 'foot': 'Foot', 'neck': 'Neck'}


def pieces(folder):
    """Every piece of every set: what pieces.json says of it, and its box as the .glb has it."""
    out, files = {}, []
    for one in SETS:
        final = os.path.join(folder, one, 'final')
        said = json.load(open(os.path.join(final, 'pieces.json')))
        total = 0
        for name in sorted({row['file'].removesuffix('.glb') for row in said.values()}):
            doc, binary = read(os.path.join(final, name + '.glb'))
            assert len(doc['materials']) == 1, f'{name}: one material for the whole file'
            here = []
            for node in doc['nodes']:
                if 'mesh' not in node: continue
                own = node['name'].split('.')[0]
                assert own in said and own not in out, f'{name}: {own} is there twice, or pieces.json does not know it'
                assert own[:3] in ('GS_', 'GP_', 'GC_'), own
                assert not any(k in node for k in ('children', 'rotation', 'scale', 'matrix')), f'{own} is turned or scaled: apply it in Blender'
                parts = doc['meshes'][node['mesh']]['primitives']; assert len(parts) == 1, f'{own} has more than one material'
                box, at = doc['accessors'][parts[0]['attributes']['POSITION']], node.get('translation', [0, 0, 0])
                low, high = [a + b for a, b in zip(at, box['min'])], [a + b for a, b in zip(at, box['max'])]
                triangles = doc['accessors'][parts[0]['indices']]['count'] // 3; total += triangles
                assert triangles <= MOST, f'{own}: {triangles} triangles'
                row = dict(said[own], name=own, set=one, node=node, at=at, triangles=triangles,
                           middle=[(a + b) / 2 for a, b in zip(low, high)], box=[b - a for a, b in zip(low, high)])
                off = max(abs(a - b) for a, b in zip(row['middle'] + row['box'], row['center'] + row['size']))
                assert off < 0.01, f'{own}: pieces.json is {off:.3f} studs off the file'
                row['own'] = said[own].get('frame') == 'own'
                here.append(own); out[own] = row
            files.append((name, doc, binary, here))
        lost = [n for n in said if n not in out]; assert not lost, f'{one}: not in any file: {lost}'
        assert total <= ALL, f'{one}: {total} triangles'
    return out, files


def lay(all_):
    """Rows in front of the bench for what has a frame of its own: where that frame's 0, 0, 0 lies in the file."""
    x, z, deep = -7.0, 5.0, 0.0
    for name in sorted(n for n, d in all_.items() if d['own']):
        d = all_[name]; wide, high, long_ = d['box']
        if x + wide > 7.0: x, z, deep = -7.0, z + deep + 0.4, 0.0
        d['origin'] = [x + wide / 2 - d['middle'][0], high / 2 - d['middle'][1] - 3.0, z + long_ / 2 - d['middle'][2]]
        x += wide + 0.35; deep = max(deep, long_)


def table(all_):
    rows = []
    for name in sorted(all_):
        d = all_[name]; from_ = d.get('origin') or [0, 0, 0]
        words = [f'center = {V([a + b for a, b in zip(d["middle"], from_)])}', f'size = {V(d["box"])}']
        if d['own']: words.append(f'origin = {V(from_)}')
        for key, called in POINTS.items():
            if d.get(key): words.append(f'{called} = {V(d[key])}')
        rows.append(f'\t{name} = {{ {", ".join(words)} }},')
    text = '''--!strict
--[[
	ImportedSmithPieces — the workbench modeled in Blender, as numbers.

	models/pack_smith.py writes this file out of the .glb files it packs into one. Do not write in it by hand.
	Everything is in studs, as it lies in the file, and the file has the bench's frame: its top at 0, x to the
	right, z toward whoever sits at it.

	`center`   the middle of the piece's box
	`size`     how big that is
	`origin`   only on what has a frame of its own: where that frame's 0, 0, 0 lies in the file
	and the points in it, in its own frame, by the names the game has for them (Shared/Util/SmithPieces)
]]

local function V(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end

export type Piece = {
	center: Vector3,
	size: Vector3,
	origin: Vector3?,
	Line: Vector3?,
	Lens: Vector3?,
	Glow: Vector3?,
	Hold: Vector3?,
	Foot: Vector3?,
	Neck: Vector3?,
}

local PIECES: { [string]: Piece } = {
''' + '\n'.join(rows) + f'''
}}

return table.freeze({{ File = "{os.path.basename(OUT)}", Pieces = PIECES }})
'''
    open(TABLE, 'w').write(text)


def sources(folder):
    shutil.rmtree(SOURCE, ignore_errors=True)
    for one in SETS:
        at, to = os.path.join(folder, one), os.path.join(SOURCE, one); os.makedirs(to, exist_ok=True)
        for n in sorted(os.listdir(at)):
            if not n.endswith(('.py', '.c')): continue
            text = open(os.path.join(at, n)).read()
            # (What only looks at somebody's own work tree is no source.)
            if '/home/' not in text: open(os.path.join(to, n), 'w').write(text)
        shutil.copy(os.path.join(at, 'final', 'pieces.json'), os.path.join(to, 'pieces.json'))


def main(folder):
    all_, files = pieces(folder); lay(all_)
    whole = {'asset': {'version': '2.0', 'generator': 'models/pack_smith.py'}, 'scene': 0, 'scenes': [{'nodes': [0]}], 'nodes': [{'name': 'Gunsmith', 'children': []}]}
    binary = b''
    for name, doc, more, here in files:
        binary, first = join(whole, binary, doc, more)
        for own in here:
            d = all_[own]; mesh = first + d['node']['mesh']; whole['meshes'][mesh]['name'] = own
            node = {'name': own, 'mesh': mesh}; at = [a + b for a, b in zip(d['at'], d.get('origin') or [0, 0, 0])]
            if any(at): node['translation'] = at
            whole['nodes'][0]['children'].append(len(whole['nodes'])); whole['nodes'].append(node)
        print(f'{name}: {len(here)} pieces, {sum(all_[n]["triangles"] for n in here)} triangles')
    whole['buffers'] = [{'byteLength': len(binary) + (-len(binary) % 4)}]
    write(OUT, {k: v for k, v in whole.items() if v != []}, binary)
    table(all_); sources(folder)
    print(f'{os.path.relpath(OUT)}: {len(all_)} pieces, {os.path.getsize(OUT) / 1e6:.1f} MB')


if __name__ == '__main__':
    if len(sys.argv) != 2: sys.exit(__doc__)
    main(sys.argv[1])
