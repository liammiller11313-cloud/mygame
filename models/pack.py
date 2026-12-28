#!/usr/bin/env python3
"""pack.py: makes guns out of Blender ready for Studio's importer, and for the game.

    python3 models/pack.py models/Guns-1.glb UMP45=<folder> M1911A1=<folder> ...

A folder holds the gun's .glb (one mesh object per piece, one material, the pictures inside) and its gun.json
(models/README.md says what is in it). The name before the = is the weapon's id in Shared/Config/WeaponConfig.

What it does:
  * one .glb with all of them in it, side by side, so that one import brings them all;
  * every mesh gets a name nobody else's model has (UMP45_Barrel, and not Barrel): the game knows them by it;
  * helper points are dropped, and only the outside of a face is shown;
  * each gun.json, with what was read out of the .glb added, goes to models/source/guns/<id>/;
  * src/server/Assets/ImportedGuns.lua is written anew out of every gun.json there is.

The meshes and the pictures are not touched. Nothing but Python itself is needed."""
import glob, json, os, struct, sys

HERE = os.path.dirname(os.path.abspath(__file__))
SOURCE = os.path.join(HERE, 'source', 'guns')
TABLE = os.path.join(HERE, '..', 'src', 'server', 'Assets', 'ImportedGuns.lua')
MOVING = ('Slide', 'Bolt', 'Charge', 'Hammer', 'Trigger', 'Mag', 'Rounds', 'Charm', 'Pump', 'Shell', 'Barrels', 'Flare', 'Cylinder', 'Cartridges', 'Rod', 'Loader',
          'Rocket', 'Cover', 'Belt', 'Frizzen', 'Lever', 'Arrow', 'String', 'StringShot', 'Limbs', 'LimbsShot',
          'Lantern', 'Glass', 'Flame', 'Valve', 'Crackers', 'Spare1', 'Spare2', 'Spare3')
ONCE = ('Loader', 'Shell', 'Rounds', 'Charm', 'Cartridges', 'Flare', 'Rod', 'Glass', 'Flame', 'Crackers', 'Spare1', 'Spare2', 'Spare3')  # small, or not always there: nobody picks a gun up by these
MOST = 10000  # triangles a gun


def read(path):
    data = open(path, 'rb').read()
    magic, version, _ = struct.unpack('<4sII', data[:12])
    assert magic == b'glTF' and version == 2, path + ' is not a .glb'
    size = struct.unpack('<I', data[12:16])[0]
    rest = data[20 + size:]
    return json.loads(data[20:20 + size]), rest[8:8 + struct.unpack('<I', rest[:4])[0]]


def write(path, doc, binary):
    text = json.dumps(doc, separators=(',', ':')).encode()
    text += b' ' * (-len(text) % 4)
    binary += b'\0' * (-len(binary) % 4)
    with open(path, 'wb') as f:
        f.write(struct.pack('<4sII', b'glTF', 2, 28 + len(text) + len(binary)))
        f.write(struct.pack('<I4s', len(text), b'JSON') + text + struct.pack('<I4s', len(binary), b'BIN\0') + binary)


def pieces(doc, gun):
    """Every mesh of a gun: its node, its box and its triangles. In the file the barrel is -Z and the top +Y, as in the game."""
    out = []
    for node in doc['nodes']:
        if 'mesh' not in node: continue
        assert not any(k in node for k in ('children', 'rotation', 'scale', 'matrix')), f'{gun}: {node["name"]} is turned or scaled: apply it in Blender'
        mesh = doc['meshes'][node['mesh']]
        assert len(mesh['primitives']) == 1, f'{gun}: {node["name"]} has more than one material'
        part = mesh['primitives'][0]
        box, at = doc['accessors'][part['attributes']['POSITION']], node.get('translation', [0, 0, 0])
        low, high = [a + b for a, b in zip(at, box['min'])], [a + b for a, b in zip(at, box['max'])]
        out.append({'node': node, 'mesh': mesh, 'name': node['name'].split('.')[0], 'at': at, 'low': low, 'high': high,
                    'triangles': doc['accessors'][part['indices']]['count'] // 3})
    return out


def join(whole, binary, doc, more):
    """Puts one .glb into another: everything in it is counted on from what is there already."""
    start = {k: len(whole.setdefault(k, [])) for k in ('bufferViews', 'accessors', 'meshes', 'materials', 'textures', 'images', 'samplers')}
    binary += b'\0' * (-len(binary) % 4)
    for view in doc['bufferViews']: whole['bufferViews'].append({**view, 'buffer': 0, 'byteOffset': view.get('byteOffset', 0) + len(binary)})
    for a in doc['accessors']: whole['accessors'].append({**a, 'bufferView': a['bufferView'] + start['bufferViews']})
    for image in doc.get('images', []): whole['images'].append({**image, 'bufferView': image['bufferView'] + start['bufferViews']})
    whole['samplers'] += doc.get('samplers', [])
    for t in doc.get('textures', []):
        t = {**t, 'source': t['source'] + start['images']}
        if 'sampler' in t: t['sampler'] += start['samplers']
        whole['textures'].append(t)

    def moved(part):
        if isinstance(part, dict): return {k: v + start['textures'] if k == 'index' and isinstance(v, int) else moved(v) for k, v in part.items()}
        return part
    for material in doc.get('materials', []): whole['materials'].append({k: v for k, v in moved(material).items() if k != 'doubleSided'})
    for mesh in doc['meshes']:
        mesh = json.loads(json.dumps(mesh))
        for part in mesh['primitives']:
            part['attributes'] = {k: v + start['accessors'] for k, v in part['attributes'].items()}
            part['indices'] += start['accessors']
            if 'material' in part: part['material'] += start['materials']
        whole['meshes'].append(mesh)
    return binary + more, start['meshes']


def game(p):
    """From Blender's axes to the game's."""
    return [p[0], p[2], -p[1]]


GLOWS = ('green', 'amber', 'red', 'yellow', 'white', 'violet', 'blue')  # Assets/ImportedModels has them too


def glow(light):
    """What a light glows in, by its name. The artist may have written a color down instead: that is green, amber or red. Without one it is amber, as the kit draws it."""
    c = light.get('color') or 'amber'
    if isinstance(c, str): return next((n for n in GLOWS if c.startswith(n)), 'amber')
    r, g, b = c[:3]
    return 'red' if g < 0.35 * r else 'amber' if r > 1.2 * g and b < 0.6 * r else 'green'


def V(p): return 'V(' + ', '.join(f'{round(q, 4) + 0:g}' for q in p) + ')'


def recipe(gun, d):
    """One gun as a table for ImportedModels, out of its gun.json."""
    mesh = lambda name: f'{gun}_{name}'
    out = [f'\t{gun} = {{', f'\t\tfile = "{d["file"]}",', '\t\tmeshes = {']
    out += [f'\t\t\t{mesh(n)} = {V(p["box"][0])},' for n, p in d['pieces'].items()]
    out.append('\t\t},\n\t\tmoves = {')
    for n, p in d['pieces'].items():
        if n not in MOVING or n == 'Trigger' and 'slides' in p: continue  # one that slides goes a hair's breadth
        start = V(p['pivot'])
        # where a hand takes it, and a second motion: a cylinder turns with every shot, the handle of a bolt is lifted
        spin = p.get('spins')
        more = f', {V(game(p["handle"]))}' if p.get('handle') else ', nil' if spin else ''
        if spin: more += f', {{ {V(game(spin["at"]))}, {V(game(spin["about"]))}, {spin["degrees"]:g} }}'
        if 'turns' in p:
            degrees = p['degrees']
            assert p.get('rest', 'down') == 'down', f'{gun}: a hammer has to lie in the file as it has fallen'
            out.append(f'\t\t\t{mesh(n)} = {{ "{n}", {start}, {V(game(p["turns"]))}, {degrees:g}{more} }},')
        elif 'slides' in p:
            out.append(f'\t\t\t{mesh(n)} = {{ "{n}", {start}, {V(game(p["slides"]))}, {p["far"]:g}{more} }},')
        else: out.append(f'\t\t\t{mesh(n)} = {{ "{n}", {start} }},')
    out.append('\t\t},')
    # What sits on a piece that moves goes with it. The sights of a pistol are on its slide, whether gun.json says so or not.
    rides = {n: p.get('on') or p['with'] for n, p in d['pieces'].items() if p.get('on') or p.get('with')}
    if d.get('class') == 'Pistol' and 'Slide' in d['pieces']:
        rides.update({n: 'Slide' for n in d['pieces'] if n.startswith('Sight') and n not in rides})
    if rides: out += ['\t\trides = {'] + [f'\t\t\t{mesh(n)} = "{on}",' for n, on in rides.items()] + ['\t\t},']
    for kind in ('lights', 'always'):
        if not d.get(kind): continue
        out.append(f'\t\t{kind} = {{')
        for l in d[kind]:
            on = l.get('on') or l.get('piece')
            on = f', "{rides.get(on, on)}"' if on in MOVING or on in rides else ''
            if l.get('shape') == 'plate':
                # flat: how thick it is as well, and which way its wide side looks
                assert len(l['size']) == 3 and l.get('faces'), f'{gun}: a plate has a size of three numbers, and a side it faces'
                on = f'{on or ", nil"}, {l["size"][2]:g}, {V(game(l["faces"]))}'
            out.append(f'\t\t\t{{ {V(game(l["at"]))}, {V(game(l["along"]))}, {l["size"][0]:g}, {l["size"][1]:g}, "{glow(l)}"{on} }},')
        out.append('\t\t},')
    space = {n: p['box'][1][0] * p['box'][1][1] * p['box'][1][2] for n, p in d['pieces'].items()}
    big = [n for n in d['pieces'] if space[n] > 0.04 * sum(space.values()) and n not in ONCE]
    out.append('\t\tbulk = { ' + ', '.join(f'{mesh(n)} = true' for n in big) + ' },')
    body = d['pieces']['Body']['box'][0]
    out.append(f'\t\thandle = {{ V(0.3, 0.3, 0.3), {V([0, body[1], body[2]])} }},')
    for n in ('Muzzle', 'Sight', 'Support'):
        if d['points'].get(n): out.append(f'\t\t{n.lower()} = {V(game(d["points"][n]))},')
    port = d.get('port') or d['points'].get('Port')
    assert bool(port) == ('Shell' in d['pieces']), f'{gun}: a shell and the port it goes in through belong together'
    if port: out.append(f'\t\tport = {V(game(port))},')
    if d['points'].get('Eject'): out.append(f'\t\teject = {V(game(d["points"]["Eject"]))},')
    if d['points'].get('Breech'):
        # the open chambers: in the cylinder of a revolver, in the barrel of a gun that breaks open
        host = 'Cylinder' if 'Cylinder' in d['pieces'] else 'Barrels'
        assert host in d['pieces'], f'{gun}: a Breech, and no piece it is in'
        out.append(f'\t\tbreech = {{ {V(game(d["points"]["Breech"]))}, "{mesh(host)}" }},')
    out.append('\t},')
    return '\n'.join(out)


def table():
    guns = {}
    for path in sorted(glob.glob(os.path.join(SOURCE, '*', 'gun.json'))):
        d = json.load(open(path)); guns[d['weapon']] = d
    text = '''--!strict
--[[
	ImportedGuns — the guns modeled in Blender, as numbers.

	models/pack.py writes this file out of the gun.json beside each gun's source and the .glb it
	packs. Do not write in it by hand. Assets/ImportedModels says what the fields are.
]]

local function V(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end

local GUNS: { [string]: any } = {
''' + '\n'.join(recipe(gun, d) for gun, d in guns.items()) + '\n}\n\nreturn table.freeze(GUNS)\n'
    open(TABLE, 'w').write(text)
    print(f'{os.path.relpath(TABLE, os.path.join(HERE, ".."))}: {", ".join(guns) or "no guns"}')


def main(out, *guns):
    whole = {'asset': {'version': '2.0', 'generator': 'models/pack.py'}, 'scene': 0, 'scenes': [{'nodes': []}], 'nodes': []}
    binary, beside = b'', 0
    for one in guns:
        gun, folder = one.split('=', 1)
        files = glob.glob(os.path.join(folder, '*.glb')); assert len(files) == 1, f'{gun}: one .glb belongs in {folder}, and there are {len(files)}'
        d = json.load(open(os.path.join(folder, 'gun.json'))); doc, more = read(files[0])
        parts = pieces(doc, gun); names = [p['name'] for p in parts]
        assert sorted(names) == sorted(d['pieces']), f'{gun}: the file has {sorted(names)}, gun.json has {sorted(d["pieces"])}'
        total = sum(p['triangles'] for p in parts); assert total <= MOST, f'{gun}: {total} triangles'
        binary, first = join(whole, binary, doc, more)
        # side by side in Studio, each turned as it is held
        width = max(p['high'][0] for p in parts) - min(p['low'][0] for p in parts)
        children = []
        for p in parts:
            name = f'{gun}_{p["name"]}'
            whole['meshes'][first + p['node']['mesh']]['name'] = name
            children.append(len(whole['nodes'])); whole['nodes'].append({'name': name, 'mesh': first + p['node']['mesh'], 'translation': p['at']})
            row = d['pieces'][p['name']]
            row['box'] = [[round((a + b) / 2, 5) for a, b in zip(p['low'], p['high'])], [round(b - a, 5) for a, b in zip(p['low'], p['high'])]]
            row['pivot'] = [round(q, 5) for q in p['at']]
        whole['scenes'][0]['nodes'].append(len(whole['nodes'])); whole['nodes'].append({'name': gun, 'children': children, 'translation': [beside + width / 2, 0, 0]})
        beside += width + 1
        d['weapon'], d['file'], d['triangles'] = gun, os.path.basename(out), total
        home = os.path.join(SOURCE, gun); os.makedirs(home, exist_ok=True); json.dump(d, open(os.path.join(home, 'gun.json'), 'w'), indent=1)
        print(f'{gun}: {total} triangles in {len(parts)} meshes, {len(doc.get("images", []))} pictures, {len(d.get("lights", []))} lights')
    whole['buffers'] = [{'byteLength': len(binary) + (-len(binary) % 4)}]
    write(out, {k: v for k, v in whole.items() if v != []}, binary)
    print(f'{out}: {os.path.getsize(out) / 1e6:.1f} MB')
    table()


if __name__ == '__main__':
    if len(sys.argv) < 3: sys.exit(__doc__)
    main(*sys.argv[1:])
