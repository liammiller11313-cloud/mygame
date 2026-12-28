"""Makes api.json: every class of Roblox with its properties, methods and events, and every enum.

    python3 -I make_api.py <package/include/generated of @rbxts/types> <database.msgpack of rbx_reflection_database> [api.json]

The TypeScript list says what a script may name (methods, events, read-only, the class a reference may hold);
the reflection database says what type a property has and what a new instance starts with. Needs python's msgpack.

The shape (kept short, because it is read at every start of the engine):
  classes.<Name> = { s: superclass, n: 1 if Instance.new refuses it, v: 1 if it is a service,
                     p: { <property>: [type, read-only 0/1] }, d: { <property>: default }, m: [methods], e: [events],
                     a: { <old name>: <name it stands for> } }
  p, m, e hold only what the class itself adds; d holds what differs from the superclass.
  enums.<Name> = { <item>: number }
"""
import json
import re
import sys

import msgpack

DTS, DB = sys.argv[1], sys.argv[2]
OUT = sys.argv[3] if len(sys.argv) > 3 else __file__.rsplit("/", 1)[0] + "/api.json"

TS_TYPES = {"boolean": "Bool", "number": "Float64", "string": "String", "ContentId": "ContentId"}
SKIP = {"UniqueId", "HistoryId", "SerializedOverrides", "Attributes", "Tags", "Capabilities", "SourceAssetId"}


# What the database has no default for because a file never stores it, and that is not simply nothing.
KNOWN = [
    ("Humanoid", "Health", 100),
    ("WeldConstraint", "Enabled", True),
    ("BaseScript", "Enabled", True),
    ("BasePart", "Friction", 0.3),
    ("BasePart", "Elasticity", 0.5),
    ("Workspace", "FilteringEnabled", True),
    ("Lighting", "ClockTime", 14),
    ("Player", "AutoJumpEnabled", True),
    ("Player", "CameraMaxZoomDistance", 128),
    ("Player", "CameraMinZoomDistance", 0.5),
    ("Player", "CanLoadCharacterAppearance", True),
    ("Player", "Neutral", True),
    ("Player", "HealthDisplayDistance", 100),
    ("Player", "NameDisplayDistance", 100),
    ("UserInputService", "MouseIconEnabled", True),
    ("UserInputService", "MouseDeltaSensitivity", 1),
    ("GuiService", "AutoSelectGuiEnabled", True),
    ("GuiService", "GuiNavigationEnabled", True),
    ("GuiService", "TouchControlsEnabled", True),
    ("StarterGui", "ProcessUserInput", True),
    ("GetTextBoundsParams", "Size", 20),
    ("Tool", "GripForward", [0, 0, -1]),
    ("Tool", "GripRight", [1, 0, 0]),
    ("Tool", "GripUp", [0, 1, 0]),
]


def round_number(value):
    """Defaults were stored as 32-bit numbers: 0.2 came out as 0.20000000298."""
    if isinstance(value, float):
        if value in (float("inf"), float("-inf")):
            return "inf" if value > 0 else "-inf"
        return int(value) if value == int(value) and abs(value) < 1e15 else float(f"{value:.7g}")
    if isinstance(value, (list, tuple)):
        return [round_number(v) for v in value]
    return value


def read_typescript(path):
    classes, current = {}, None
    text = re.sub(r"/\*.*?\*/", "", open(path, encoding="utf8").read(), flags=re.S)
    depth = 0
    for line in text.split("\n"):
        if depth == 0:
            m = re.match(r"interface (\w+)(?:<.*?>)?(?: extends (\w+))?.*\{", line)
            if m:
                current = {"s": m.group(2), "p": {}, "m": [], "e": []}
                classes[m.group(1)] = current
        elif depth == 1 and current is not None:
            m = re.match(r"    (readonly |get )?(\w+)(\(\))?(\??): (.*)", line)
            method = re.match(r"    (\w+)(?:<.*>)?\((this: |\)|$)", line)
            if method and not line.strip().startswith("get "):
                if method.group(1) not in current["m"]:
                    current["m"].append(method.group(1))
            elif m and not m.group(2).startswith("_nominal"):
                kind = m.group(5).rstrip(";").strip()
                if kind.startswith("RBXScriptSignal"):
                    current["e"].append(m.group(2))
                elif kind.startswith("<") and "(this: " in kind:
                    current["m"].append(m.group(2))
                elif kind == "unknown" and m.group(2).endswith("Async"):
                    # GlobalDataStore's, which its two kinds spell out.
                    current["m"].append(m.group(2))
                elif kind.startswith("((") or "=> " in kind:
                    current["p"][m.group(2)] = ["Callback", 0]
                else:
                    current["p"][m.group(2)] = [kind, 1 if m.group(1) else 0]
        depth += line.count("{") - line.count("}")
    return classes


def read_enums(path):
    enums, name, item = {}, None, None
    for line in open(path, encoding="utf8"):
        m = re.match(r"    export namespace (\w+) \{", line)
        if m:
            name = m.group(1)
            enums[name] = {}
            continue
        m = re.match(r'            Name: "(.*)";', line)
        if m:
            item = m.group(1)
        m = re.match(r"            Value: (-?\d+);", line)
        if m and name:
            enums[name][item] = int(m.group(1))
    return enums


def main():
    ts = read_typescript(DTS + "/None.d.ts")
    db = msgpack.unpackb(open(DB, "rb").read(), raw=False, strict_map_key=False)
    db_classes, db_enums = db[1], db[2]
    enums = read_enums(DTS + "/enums.d.ts")
    for name, (_, items) in db_enums.items():
        enums.setdefault(name, items)
    services = set(ts["Services"]["p"])
    skip_interfaces = {"Services", "Instances", "CreatableInstances", "RBXObject"}

    def lineage(name):
        while name in db_classes:
            yield name
            name = db_classes[name][2]

    out = {}
    for name in sorted(set(ts) | set(db_classes)):
        if name in skip_interfaces:
            continue
        t, d = ts.get(name), db_classes.get(name)
        if not d and not (t and t["s"]):
            continue
        entry = {"p": {}, "d": {}, "m": t["m"] if t else [], "e": t["e"] if t else [], "a": {}}
        parent = d[2] if d else t["s"]
        if parent == "Object" or parent == "RBXObject":
            parent = "Object"
        if name != "Object" and parent:
            entry["s"] = parent
        if (d and "NotCreatable" in d[1]) or name in services or not d:
            entry["n"] = 1
        if name in services or (d and "Service" in d[1]):
            entry["v"] = 1
        for prop, (kind, read_only) in (t["p"] if t else {}).items():
            clean = kind.replace(" | undefined", "").replace("globalThis.", "")
            if clean.startswith("Enum."):
                clean = "Enum:" + clean[5:]
            elif clean in TS_TYPES:
                clean = TS_TYPES[clean]
            elif clean in ts:
                clean = "Ref:" + clean
            entry["p"][prop] = [clean, read_only]
        if d:
            for prop, (pname, access, kind, tags, rest) in d[3].items():
                # Services are written with a security level the database does not keep; what neither list lets a
                # script read is left out.
                if prop in SKIP or access in ("None", "Custom"):
                    if prop not in entry["p"]:
                        continue
                if "Alias" in rest:
                    if access != "None":
                        entry["a"][prop] = rest["Alias"][0]
                    entry["p"].pop(prop, None)
                    continue
                known = entry["p"].get(prop)
                if "Enum" in kind:
                    ktype = "Enum:" + kind["Enum"]
                else:
                    ktype = kind["Value"]
                    if ktype == "Ref":
                        ktype = known[0] if known and known[0].startswith("Ref:") else "Ref:Instance"
                    if known and known[0] == "Callback":
                        ktype = "Callback"
                entry["p"][prop] = [ktype, known[1] if known else (1 if access == "Read" else 0)]
        for info in entry["p"].values():
            if info[0] == "T":
                info[0] = "Callback"
            elif not re.fullmatch(r"(Enum:|Ref:)?\w+", info[0]) or info[0] in ("unknown", "object", "false"):
                info[0] = "any"
        out[name] = entry
    # What every object has, which both lists keep apart from the classes.
    out["Object"]["m"] = ["IsA", "GetPropertyChangedSignal", "isA"]
    out["Object"]["e"] = ["Changed"]
    # Kept under another name in files, so no default was found.
    out["Humanoid"]["p"]["Health"] = ["Float32", 0]

    # Defaults, only where they differ from what the superclass would say.
    def visible(name):
        cls = name
        found = {}
        while cls in out:
            for prop, info in out[cls]["p"].items():
                found.setdefault(prop, info)
            cls = out[cls].get("s")
        return found

    defaults = {}
    for name, d in db_classes.items():
        if name not in out:
            continue
        mine = {}
        seen = visible(name)
        renames = {}
        for cls in lineage(name):
            for prop, info in db_classes[cls][3].items():
                rest = info[4]
                if "Canonical" in rest and isinstance(rest["Canonical"][0], dict):
                    if "SerializesAs" in rest["Canonical"][0]:
                        renames[rest["Canonical"][0]["SerializesAs"]] = prop
        for prop, value in d[4].items():
            prop = renames.get(prop, prop)
            if prop not in seen or prop in SKIP:
                continue
            kind, raw = next(iter(value.items()))
            if kind in ("BinaryString", "SharedString", "NetAssetRef", "UniqueId", "SecurityCapabilities"):
                continue
            mine[prop] = round_number(raw)
        defaults[name] = mine

    def inherited(name):
        parent = out[name].get("s")
        while parent:
            if defaults.get(parent):
                return defaults[parent]
            parent = out[parent].get("s") if parent in out else None
        return {}

    for name, mine in defaults.items():
        base = inherited(name)
        out[name]["d"] = {k: v for k, v in mine.items() if not (k in base and base[k] == v)}
    for name, prop, value in KNOWN:
        out[name]["d"][prop] = value
    for entry in out.values():
        for key in ("p", "d", "m", "e", "a"):
            if not entry[key]:
                del entry[key]

    text = json.dumps({"classes": out, "enums": enums}, separators=(",", ":"), sort_keys=True)
    open(OUT, "w").write(text)
    print(f"{OUT}: {len(out)} classes, {len(enums)} enums, {len(text) / 1e6:.2f} MB")


main()
