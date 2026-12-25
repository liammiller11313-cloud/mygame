#!/usr/bin/env python3
"""pack_gold.py: makes the gold for the guns ready for Studio's importer.

    python3 models/pack_gold.py <folder>

The folder is the painter's own (models/source/coats/out): one folder per gun, named after the weapon's id, and in it
Gilt.png, that gun in gold with everything the gold mirrors painted in, and Gilt_normal.png, the bumps that are left on it
when it is polished.

models/Gold-1.glb is made like the Paint files (pack_coats.py says how and what for): a small square for every gun,
PT_<weapon id>_Gilt, whose only use is the SurfaceAppearance on it. It is a file of its own so that whoever has imported
the paint has only this one to add, and so that the game can do without it: Shared/Util/GunPaint.

One small picture says for all of them how smooth and how much of a metal the gold is. Not much of either: what a game
mirrors in a metal is its sky, and this game's evenings have next to none. It is there for the lamps, which still
put a glint of their own on the gold. (It is 64 texels wide. The first gold's was eight, and may not have come through.)

Nothing but Python itself is needed."""
import os, sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from pack_coats import File, STEP, png  # noqa: E402

COAT = 'Gilt'  # the game knows it by this name: Shared/Util/GunPaint
GLINT = png((0, 77, 64), 64)  # green = rough (0.30), blue = metal (0.25)
ROW = 8  # squares side by side


class Gold(File):
    def __init__(self):
        super().__init__()
        self.doc['asset']['generator'] = 'models/pack_gold.py'
        self.guns = 0

    def gun(self, gun, picture, normal):
        name = f'PT_{gun}_{COAT}'
        self.doc['materials'].append({
            'name': name, 'normalTexture': self.picture(f'PT_{gun}_{COAT}_normal', normal),
            'pbrMetallicRoughness': {'baseColorTexture': self.picture(name, picture), 'metallicRoughnessTexture': self.picture('PT_glint', GLINT)}})
        p, n, u, k = self.square
        self.doc['meshes'].append({'name': name, 'primitives': [{'attributes': {'POSITION': p, 'NORMAL': n, 'TEXCOORD_0': u}, 'indices': k, 'material': len(self.doc['materials']) - 1}]})
        self.doc['scenes'][0]['nodes'].append(len(self.doc['nodes']))
        self.doc['nodes'].append({'name': name, 'mesh': len(self.doc['meshes']) - 1, 'translation': [self.guns % ROW * STEP, (self.guns // ROW + 0.5) * STEP, 0]})
        self.guns += 1
        self.rows = self.guns


def main(folder, out=HERE):
    read = lambda gun, name: open(os.path.join(folder, gun, name + '.png'), 'rb').read()
    file = Gold()
    for gun in sorted(os.listdir(folder)):
        if os.path.exists(os.path.join(folder, gun, COAT + '.png')): file.gun(gun, read(gun, COAT), read(gun, COAT + '_normal'))
    assert file.guns, f'no {COAT}.png in {folder}: models/source/coats/make_coats.py makes them'
    file.save(os.path.join(out, 'Gold-1.glb'))


if __name__ == '__main__':
    if len(sys.argv) < 2: sys.exit(__doc__)
    main(*sys.argv[1:])
