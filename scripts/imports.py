#!/usr/bin/env python3
"""
The files the owner imports, against what the game knows of them.

A .glb out of models/ is known by a table that the script which packed it wrote beside it. One without the
other is an import that does nothing and says nothing: the workbench stays made of blocks and its meshes lie
in the running game. So both have the same pieces in the same places, and there is a coat of paint for
every gun of the workbench.

    python3 scripts/imports.py [the root of the tree]

Run from scripts/check.sh.
"""
import json, pathlib, re, struct, sys

ROOT = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else __file__).resolve()
ROOT = ROOT if ROOT.is_dir() else ROOT.parent.parent
MODELS, ASSETS = ROOT / "models", ROOT / "src/server/Assets"
problems = []


def meshes(path):
    """Every node with a mesh: the middle of its box in the file and its size. Only the head of the file is read,
    which can have 40 MB."""
    with open(path, "rb") as f:
        f.seek(12)
        doc = json.loads(f.read(struct.unpack("<II", f.read(8))[0]))
    out = {}
    for node in doc["nodes"]:
        if "mesh" in node:
            parts = doc["meshes"][node["mesh"]]["primitives"]
            boxes = [doc["accessors"][p["attributes"]["POSITION"]] for p in parts]
            low = [min(v) for v in zip(*(q["min"] for q in boxes))]
            high = [max(v) for v in zip(*(q["max"] for q in boxes))]
            at = node.get("translation", [0, 0, 0])
            out[node["name"]] = [t + (a + b) / 2 for t, a, b in zip(at, low, high)] + [b - a for a, b in zip(low, high)]
    return out


def pieces(module):
    """The same six numbers of every piece in the table, by what its mesh is called in the file."""
    text = (ASSETS / (module + ".lua")).read_text(encoding="utf-8")
    three = r"(?:V|Vector3\.new)\(([^)]*)\)"
    rows = re.findall(r"^\t(\w+) = \{\s*center = " + three + r",\s*size = " + three, text, re.M)
    called = dict(re.findall(r'^\t(\w+) = \{\n(?:\t\t.*\n)*?\t\tcalled = "(\w+)"', text, re.M))
    return {called.get(n, n): [float(v) for v in (middle + "," + size).split(",")] for n, middle, size in rows}


for file, module, how in (
    ("Gunsmith-1.glb", "ImportedSmithPieces", "models/pack_smith.py"),
    ("LivingRoom-1.glb", "ImportedRoomPieces", "models/pack_room.py"),
    ("Cutscenes-2.glb", "ImportedCutscenePieces", "models/pack_film.py"),
    ("Puzzle-1.glb", "ImportedPuzzlePieces", "models/pack_puzzle.py"),
):
    known, path = pieces(module), MODELS / file
    if not path.exists():
        problems.append(f"models/{file} is not there. {how} makes it.")
        continue
    there = meshes(path)
    if not known:
        problems.append(f"{module}.lua has no pieces: whoever imports {file} gets nothing. {how} writes both.")
        continue
    odd = {n for n in known.keys() & there.keys() if max(abs(a - b) for a, b in zip(known[n], there[n])) > 0.01}
    odd |= known.keys() ^ there.keys()
    if odd:
        problems.append(f"models/{file} and {module}.lua are not of one run of {how}: {', '.join(sorted(odd)[:6])}")

config = (ROOT / "src/shared/Config/GunsmithConfig.lua").read_text(encoding="utf-8")
guns = re.findall(r"^\t(\w+) = \{", config[config.index("GunsmithConfig.Guns = ") :].split("\n}", 1)[0], re.M)
patterns = set(re.findall(r'^\t\w+ = paint\("\w+", "[^"]+", \d+, \d+, "(\w+)"', config, re.M))
# The paints of THE LONG NIGHT have patterns of their own, in Paint-3.glb, and one each that they wear without it.
later = dict(re.findall(r'= seasonPaint\(\s*"\w+",\s*"[^"]+",\s*\d+,\s*"(\w+)",\s*"(\w+)"', config))
coats = set().union(*(meshes(p).keys() for p in MODELS.glob("Paint-*.glb")))
golden = set().union(*(meshes(p).keys() for p in MODELS.glob("Gold-*.glb")))
# (The guns out of Guns-6.glb have all of theirs in Paint-4.glb, the gold too.)
golden |= {name for name in coats if name.endswith("_Gilt")}
coats -= golden
assert guns and patterns and len(later) == len(re.findall(r"= seasonPaint\(", config)), "scripts/imports.py cannot read GunsmithConfig any more"
problems += [f"{own} is like {like}, which no paint in Paint-1 and 2 has" for own, like in later.items() if like not in patterns]
night = any(name.rsplit("_", 1)[1] in later for name in coats)
if night:
    patterns |= later.keys()
else:
    print("note: models/Paint-3.glb is not there. The paints of THE LONG NIGHT wear the patterns they are like.")
# A gun whose own file is not in models/ is not in the game either (Shared/Util/NewGuns), and needs no coats yet.
table = (ASSETS / "ImportedGuns.lua").read_text(encoding="utf-8")
home = dict(re.findall(r'^\t(\w+) = \{\n\t\tfile = "([^"]+)"', table, re.M))
away = [gun for gun in guns if gun in home and not (MODELS / home[gun]).exists()]
if away:
    files = ", ".join(sorted({"models/" + home[gun] for gun in away}))
    print(f"note: {files} is not there. Not in the game without it: {', '.join(away)}.")
# And the guns themselves: every mesh of a file is in the table, under its own name and in its own place.
rows = re.findall(r'^\t(\w+) = \{\n\t\tfile = "([^"]+)",\n\t\tmeshes = \{\n(.*?)^\t\t\},', table, re.M | re.S)
assert len(rows) == len(home), "scripts/imports.py cannot read ImportedGuns any more"
for file in sorted(set(home.values())):
    if not (MODELS / file).exists():
        continue
    there, known = meshes(MODELS / file), {}
    for gun, its, places in rows:
        if its == file:
            for name, place in re.findall(r"^\t\t\t(\w+) = V\(([^)]*)\)", places, re.M):
                known[name] = [float(v) for v in place.split(",")]
    odd = known.keys() ^ there.keys()
    odd |= {n for n in known.keys() & there.keys() if max(abs(a - b) for a, b in zip(known[n], there[n])) > 0.01}
    if odd:
        problems.append(f"models/{file} and ImportedGuns.lua are not of one run of models/pack.py: {', '.join(sorted(odd)[:6])}")
for gun in guns:
    if gun in away:
        continue
    for one in (gun + "L", gun + "R") if f"PT_{gun}L_Solid" in coats else (gun,):
        lost = sorted(p for p in patterns if f"PT_{one}_{p}" not in coats)
        if lost:
            problems.append(f"no coat of paint in models/Paint-*.glb for {one}: {', '.join(lost)}")
        if f"PT_{one}_Gilt" not in golden:
            problems.append(f"no coat of gold in models/Gold-*.glb or Paint-*.glb for {one}")

if problems:
    print(f"── {len(problems)} PROBLEM(S) with the files to import ──")
    for line in problems:
        print("  " + line)
else:
    count = sum((MODELS / file).exists() for file in home.values())
    print(f"── the files to import are the ones the game knows ({count} models of guns, {len(guns)} guns on the workbench, {len(coats)} coats, {len(golden)} of gold) ──")
sys.exit(1 if problems else 0)
