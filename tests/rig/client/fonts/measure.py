#!/usr/bin/env python3
"""Reads the font files beside it and writes metrics.json: what text.luau needs to measure a line.

    python3 -I tests/rig/client/fonts/measure.py [folder with the unpacked fontsource packages]

With the folder it first copies the files it wants out of the packages (latin and latin-ext, the
weights the game uses). Per face: ascent, descent and advance widths in thousandths of an em, and the
kerning of every pair of the characters a sentence is made of. Roblox shapes text with HarfBuzz, which
kerns, and so does the browser that draws the pictures.
"""
import glob
import json
import os
import shutil
import sys

from fontTools.ttLib import TTFont

HERE = os.path.dirname(os.path.abspath(__file__))
# our name of a face -> package, file stem, weights and styles
FACES = {
    "Oswald": ("oswald", "oswald", ["400-normal", "500-normal", "700-normal"]),
    "RobotoCondensed": ("roboto-condensed", "roboto-condensed", ["400-normal", "400-italic", "500-normal", "700-normal"]),
    "SpecialElite": ("special-elite", "special-elite", ["400-normal"]),
    "Roboto": ("roboto", "roboto", ["400-normal", "500-normal", "700-normal"]),
}
SUBSETS = ["latin", "latin-ext", "math", "symbols"]
KERNED = [c for c in range(32, 127)] + [0xB7, 0x2013, 0x2014, 0x2018, 0x2019, 0x201C, 0x201D, 0x2026, 0xD7]


def value(record):
    return (record.XAdvance if record is not None and hasattr(record, "XAdvance") else 0) or 0


def kerning(font, cmap):
    """Pair adjustments of GPOS lookups under 'kern', the first that names a pair wins in each lookup."""
    if "GPOS" not in font:
        return {}
    table = font["GPOS"].table
    wanted = sorted({i for f in table.FeatureList.FeatureRecord if f.FeatureTag == "kern" for i in f.Feature.LookupListIndex})
    glyphs = {cp: cmap[cp] for cp in KERNED if cp in cmap}
    pairs = {}
    for index in wanted:
        lookup = table.LookupList.Lookup[index]
        done = set()
        for sub in lookup.SubTable:
            if sub.LookupType == 9:
                sub = sub.ExtSubTable
            if sub.LookupType != 2:
                continue
            covered = {g: i for i, g in enumerate(sub.Coverage.glyphs)}
            for a, ga in glyphs.items():
                if ga not in covered:
                    continue
                if sub.Format == 1:
                    for rec in sub.PairSet[covered[ga]].PairValueRecord:
                        for b, gb in glyphs.items():
                            if gb == rec.SecondGlyph and (a, b) not in done:
                                done.add((a, b))
                                pairs[(a, b)] = pairs.get((a, b), 0) + value(rec.Value1)
                else:
                    row = sub.Class1Record[sub.ClassDef1.classDefs.get(ga, 0)].Class2Record
                    for b, gb in glyphs.items():
                        if (a, b) in done:
                            continue
                        done.add((a, b))
                        v = value(row[sub.ClassDef2.classDefs.get(gb, 0)].Value1)
                        if v:
                            pairs[(a, b)] = pairs.get((a, b), 0) + v
    return {k: v for k, v in pairs.items() if v}


def main():
    if len(sys.argv) > 1:
        for name, (package, stem, styles) in FACES.items():
            folder = glob.glob(os.path.join(sys.argv[1], f"fontsource-{package}-[0-9]*"))[0] + "/package"
            shutil.copy(folder + "/LICENSE", os.path.join(HERE, f"LICENSE-{name}.txt"))
            for style in styles:
                for subset in SUBSETS:
                    source = f"{folder}/files/{stem}-{subset}-{style}.woff2"
                    if os.path.exists(source):
                        shutil.copy(source, os.path.join(HERE, f"{name}-{style}-{subset}.woff2"))
    out = {}
    for name, (_, _, styles) in FACES.items():
        for style in styles:
            face = {"advance": {}, "kern": {}}
            for subset in SUBSETS:
                path = os.path.join(HERE, f"{name}-{style}-{subset}.woff2")
                if not os.path.exists(path):
                    continue
                font = TTFont(path)
                upem, cmap = font["head"].unitsPerEm, font.getBestCmap()
                k = 1000 / upem
                if subset == "latin":
                    # Roblox's line height: what the font's own hhea table says stands over and under the line.
                    face["ascent"], face["descent"] = round(font["hhea"].ascent * k, 3), round(-font["hhea"].descent * k, 3)
                    # Only the pairs a sentence can hold, as "first,second" of code points.
                    for (a, b), v in kerning(font, cmap).items():
                        face["kern"][f"{a},{b}"] = round(v * k, 2)
                for cp, glyph in cmap.items():
                    face["advance"].setdefault(str(cp), round(font["hmtx"][glyph][0] * k, 2))
            weight, slant = style.split("-")
            out[f"{name}:{weight}:{slant}"] = face
            print(name, style, "ascent", face["ascent"], "descent", face["descent"], "glyphs", len(face["advance"]), "pairs", len(face["kern"]))
    with open(os.path.join(HERE, "metrics.json"), "w") as file:
        json.dump(out, file, separators=(",", ":"), sort_keys=True)


main()
