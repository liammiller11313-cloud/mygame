#!/usr/bin/env python3
"""
Static audit for Fading Light.

stylua proves the code parses; it cannot prove that a name resolves. Almost every
runtime failure in a Roblox codebase this size is a name that is spelled slightly
differently in two places: a remote that no longer exists, an enum key that was
renamed, a service looked up under the wrong string. This walks the tree and
checks those cross-references, which is exactly the class of bug that only shows
up when a player happens to trigger that one line.
"""
import re, sys, pathlib, collections

ROOT = pathlib.Path(__file__).resolve().parent.parent
SRC = ROOT / "src"
files = sorted(SRC.rglob("*.lua"))
problems = []
notes = []

def read(p): return p.read_text(encoding="utf-8", errors="replace")
def rel(p): return str(p.relative_to(ROOT))

def lineno(text, idx): return text.count("\n", 0, idx) + 1

def strip_comments(text):
    """
    Blank out --[[ ]] blocks and -- line comments so that comment prose is not
    audited. Comments are replaced with spaces of the SAME LENGTH, preserving
    newlines, so every byte offset still matches the original file — otherwise
    every reported line number would be wrong, which is worse than no report.
    """
    def blank(m):
        return "".join("\n" if c == "\n" else " " for c in m.group(0))
    text = re.sub(r"--\[(=*)\[.*?\]\1\]", blank, text, flags=re.S)
    text = re.sub(r"--[^\n]*", blank, text)
    # String literals too: a warn() that mentions "spawn(" is prose, not a call.
    text = re.sub(r'"(?:[^"\\\n]|\\.)*"', blank, text)
    text = re.sub(r"'(?:[^'\\\n]|\\.)*'", blank, text)
    text = re.sub(r"\[(=*)\[.*?\]\1\]", blank, text, flags=re.S)
    return text

sources = {p: strip_comments(read(p)) for p in files}
raw = {p: read(p) for p in files}

def strip_comments_only(text):
    def blank(m):
        return "".join("\n" if c == "\n" else " " for c in m.group(0))
    text = re.sub(r"--\[(=*)\[.*?\]\1\]", blank, text, flags=re.S)
    return re.sub(r"--[^\n]*", blank, text)

# `sources` blanks string literals, which is right for spotting deprecated calls
# and wrong for anything that reads a remote name OUT of a string argument.
code = {p: strip_comments_only(read(p)) for p in files}

# ── speed: ask the cheap question first ─────────────────────────────────────
# Many checks below ask "does this file use that name?" of every name in every
# file, and nearly every answer is no. A regex is a slow way to hear no, and here
# a very slow one: re remembers 512 compiled patterns, these build thousands, so
# most were compiled afresh each time they were asked. That was forty of this
# script's fifty seconds.
#
# So each check asks `name in text` first. It cannot change an answer: a pattern
# that spells the name out cannot match a text that does not contain it. And the
# patterns that can only match STARTING at the name go through search_at, which
# tries them where the name is instead of at every character.
def search_at(pattern, text, name):
    """re.search(pattern, text), for a pattern whose match can only begin at `name`."""
    at = text.find(name)
    if at == -1:
        return None
    compiled = re.compile(pattern)
    while at != -1:
        # match(text, at), not a slice: a lookbehind still sees what comes before.
        m = compiled.match(text, at)
        if m:
            return m
        at = text.find(name, at + 1)
    return None

# ── 1. Enums ────────────────────────────────────────────────────────────────
enums_text = read(SRC / "shared/Enums/init.lua")
enum_tables = {}
for m in re.finditer(r"Enums\.(\w+)\s*=\s*table\.freeze\(\{(.*?)\n\}\)", enums_text, re.S):
    enum_tables[m.group(1)] = set(re.findall(r"^\s*(\w+)\s*=", m.group(2), re.M))

for p, text in sources.items():
    for m in re.finditer(r"\bEnums\.(\w+)\.(\w+)", text):
        table, key = m.group(1), m.group(2)
        if table not in enum_tables:
            continue
        if key not in enum_tables[table]:
            problems.append(f"{rel(p)}:{lineno(text, m.start())}  Enums.{table}.{key} does not exist")

# ── 2. Remotes ──────────────────────────────────────────────────────────────
rem_text = read(SRC / "shared/Net/Remotes.lua")
def manifest_block(text, marker):
    """
    The names between `local <marker> ... = {` and its matching closing brace.

    Splitting on the first "]" was wrong: a comment like `{[string]: number}`
    contains one, which silently truncated the manifest and made every remote
    declared after it look missing.
    """
    start = text.index(marker)
    # Anchor on the assignment, not the first brace: `local EVENTS: { string } = {`
    # opens a brace in its TYPE annotation before the table itself begins.
    open_brace = text.index("{", text.index("=", start))
    depth, i = 0, open_brace
    while i < len(text):
        if text[i] == "{":
            depth += 1
        elif text[i] == "}":
            depth -= 1
            if depth == 0:
                break
        i += 1
    return set(re.findall(r'^\t"(\w+)"', text[open_brace:i], re.M))

events = manifest_block(rem_text, "local EVENTS")
funcs = manifest_block(rem_text, "local FUNCTIONS")

used_events, fired, listened = set(), set(), set()
for p, text in sources.items():
    for m in re.finditer(r"Remotes\.Event\.(\w+)", text):
        name = m.group(1)
        used_events.add(name)
        if name not in events:
            problems.append(f"{rel(p)}:{lineno(text, m.start())}  Remotes.Event.{name} is not in the manifest")
        tail = text[m.end():m.end()+40]
        if "Fire" in tail: fired.add(name)
        if "OnServerEvent" in tail or "OnClientEvent" in tail: listened.add(name)
    for m in re.finditer(r"Remotes\.Function\.(\w+)", text):
        if m.group(1) not in funcs:
            problems.append(f"{rel(p)}:{lineno(text, m.start())}  Remotes.Function.{m.group(1)} is not in the manifest")
    # fireNearSegment is fireInRange measured to a segment (tracers); missing
    # it here made TracerEffect read as "listened for but never fired".
    for m in re.finditer(r'Remotes\.fire(?:AllExcept|InRange|NearSegment)\(\s*"(\w+)"', code[p]):
        used_events.add(m.group(1)); fired.add(m.group(1))
        if m.group(1) not in events:
            problems.append(f"{rel(p)}:{lineno(text, m.start())}  fired remote \"{m.group(1)}\" is not in the manifest")

for name in sorted((events - funcs) - used_events):
    notes.append(f"remote {name!r} is declared but never referenced")
for name in sorted(fired - listened):
    if name in events: notes.append(f"remote {name!r} is fired but nothing listens for it")
for name in sorted(listened - fired):
    if name in events: notes.append(f"remote {name!r} is listened for but never fired")

# ── 3. Attributes ───────────────────────────────────────────────────────────
attr_text = read(SRC / "shared/Net/Attributes.lua")
attr_groups = {}
for m in re.finditer(r"Attributes\.(\w+)\s*=\s*table\.freeze\(\{(.*?)\n\}\)", attr_text, re.S):
    attr_groups[m.group(1)] = set(re.findall(r"^\s*(\w+)\s*=", m.group(2), re.M))

alias_re = re.compile(r"local\s+(\w+)\s*=\s*Attributes\.(\w+)\b")
for p, text in sources.items():
    aliases = {m.group(1): m.group(2) for m in alias_re.finditer(text)}
    for m in re.finditer(r"\bAttributes\.(\w+)\.(\w+)", text):
        g, k = m.group(1), m.group(2)
        if g in attr_groups and k not in attr_groups[g]:
            problems.append(f"{rel(p)}:{lineno(text, m.start())}  Attributes.{g}.{k} does not exist")
    for alias, group in aliases.items():
        if group not in attr_groups: continue
        for m in re.finditer(rf"\b{alias}\.(\w+)", text):
            if m.group(1) not in attr_groups[group]:
                problems.append(f"{rel(p)}:{lineno(text, m.start())}  {alias}.{m.group(1)} (Attributes.{group}) does not exist")

# ── 3b. UITheme, through an alias ───────────────────────────────────────────
# The bug this exists for: `local LAYOUT = UITheme.Layout` and then
# `LAYOUT.RowHeightTouch`, which lives on UITheme.Panel. Luau is happy — a
# missing key is nil — and the failure lands three lines later as
# `UDim2.fromOffset(138, nil)`, which throws at BUILD time and takes the whole
# controller with it. stylua parses it, selene sees a defined name, and the
# check that would have caught it only knew about Attributes.
#
# Same shape as check 3 above, and for the same reason: a theme table is a
# frozen namespace read through a short alias in forty files, which is exactly
# the shape where a key drifts to a neighbouring table and nothing notices.
theme_text = read(SRC / "shared/Config/UITheme.lua")
theme_groups = {}
for m in re.finditer(r"UITheme\.(\w+)\s*=\s*table\.freeze\(\{(.*?)\n\}\)", theme_text, re.S):
    theme_groups[m.group(1)] = set(re.findall(r"^\t(\w+)\s*=", m.group(2), re.M))

theme_alias_re = re.compile(r"^local\s+(\w+)\s*=\s*UITheme\.(\w+)\s*$", re.M)
for p, text in sources.items():
    body = strip_comments(text)
    for alias, group in theme_alias_re.findall(text):
        if group not in theme_groups or not theme_groups[group]: continue
        for m in re.finditer(rf"\b{alias}\.(\w+)", body):
            key = m.group(1)
            if key in theme_groups[group]: continue
            owner = [g for g, keys in theme_groups.items() if key in keys]
            where = f" — it is on UITheme.{owner[0]}" if owner else ""
            problems.append(
                f"{rel(p)}:{lineno(body, m.start())}  {alias}.{key} "
                f"(UITheme.{group}) does not exist{where}"
            )

# ── 4. Registry ─────────────────────────────────────────────────────────────
registered = collections.Counter()
for p, text in sources.items():
    for m in re.finditer(r'Registry\.register\(\s*"(\w+)"', code[p]):
        registered[m.group(1)] += 1
for name, n in registered.items():
    if n > 1:
        problems.append(f"service {name!r} is registered {n} times — Registry.register errors on a duplicate")
for p, text in sources.items():
    for m in re.finditer(r'Registry\.(?:get|find|waitFor)\(\s*"(\w+)"', code[p]):
        if m.group(1) not in registered:
            problems.append(f"{rel(p)}:{lineno(text, m.start())}  Registry lookup {m.group(1)!r} is never registered")

# ── 5. Config keys ──────────────────────────────────────────────────────────
def table_keys(text, name):
    m = re.search(rf"{re.escape(name)}\s*=\s*(?:table\.freeze\()?\{{", text)
    if not m: return None
    i = text.index("{", m.start()); depth, j = 0, i
    while j < len(text):
        if text[j] == "{": depth += 1
        elif text[j] == "}":
            depth -= 1
            if depth == 0: break
        j += 1
    body = text[i:j]
    keys = set(re.findall(r"^\t(\w+)\s*=", body, re.M))
    keys |= set(re.findall(r"\[Enums\.\w+\.(\w+)\]\s*=", body))
    return keys

audio_text = strip_comments(read(SRC / "shared/Config/AudioConfig.lua"))
for cat in ("WeaponFire", "WeaponReload", "Impact", "Gore", "Infected", "Survivor", "UI", "Music", "Mix"):
    keys = table_keys(audio_text, f"AudioConfig.{cat}")
    if keys is None: continue
    for p, text in sources.items():
        for m in re.finditer(rf"AudioConfig\.{cat}\.(\w+)", text):
            if m.group(1) not in keys:
                problems.append(f"{rel(p)}:{lineno(text, m.start())}  AudioConfig.{cat}.{m.group(1)} does not exist")

# ── 5b. EVERY config module's keys, direct and through an alias ─────────────
# The bug this exists for, caught the hard way: ShotPattern was edited to read
# GameConfig.Recoil.FirstShotScale and friends in the same change that was
# supposed to add them — and the half that added them silently did not apply.
# Every one of those reads was nil, every arithmetic on them would have thrown
# on the first shot fired, and the whole toolchain said the file was clean:
# stylua parses it, selene sees a table index on a defined name, and check 5
# only knows about AudioConfig.
#
# This started as a GameConfig-only check and covered one module out of
# twenty-one. Generalised, because nothing about that bug was specific to
# GameConfig — it is the shape of every frozen namespace read through a short
# alias in forty files, and the other twenty modules had no cover at all.
#
# Aliased on purpose, because that is how these are actually used: nobody writes
# GameConfig.Recoil.ViewScale at the call site, they write
# `local RECOIL = GameConfig.Recoil` once and RECOIL.ViewScale after. Check 3
# learned the same lesson for Attributes.
_cfg_groups = {}
for _f in sorted((SRC / "shared/Config").glob("*.lua")):
    _mod = _f.stem
    _text = strip_comments(read(_f))
    _g = {}
    for _group in re.findall(rf"^{_mod}\.(\w+)\s*=\s*(?:table\.freeze\()?\{{", _text, re.M):
        _keys = table_keys(_text, f"{_mod}.{_group}")
        if _keys:
            _g[_group] = _keys
    if _g:
        _cfg_groups[_mod] = _g

_seen_cfg = set()
for p, text in sources.items():
    for _mod, _groups in _cfg_groups.items():
        if _mod not in text:
            continue
        # Direct reads: Config.Group.Key
        for _group, _keys in _groups.items():
            if f"{_mod}.{_group}." not in text:
                continue
            for m in re.finditer(rf"\b{_mod}\.{_group}\.(\w+)", text):
                if m.group(1) not in _keys:
                    _msg = (f"{rel(p)}:{lineno(text, m.start())}  "
                            f"{_mod}.{_group}.{m.group(1)} does not exist")
                    if _msg not in _seen_cfg:
                        _seen_cfg.add(_msg)
                        problems.append(_msg)
        # Aliased reads: `local A = Config.Group` … `A.Key`.
        #
        # Deliberately NOT `local A = Config.Group[k]`, which binds one ELEMENT
        # of the group and has entirely different keys — SettingsConfig.Difficulty
        # is a table of profiles, and `profile.incomingDamage` is a real read of
        # one of them rather than a missing key on the group.
        for _alias, _group in re.findall(rf"local\s+(\w+)\s*=\s*{_mod}\.(\w+)\s*(?![\[.\w])", text):
            if _group not in _groups:
                continue
            for m in re.finditer(rf"\b{_alias}\.(\w+)", text):
                if m.group(1) not in _groups[_group]:
                    _msg = (f"{rel(p)}:{lineno(text, m.start())}  "
                            f"{_alias}.{m.group(1)} ({_mod}.{_group}) does not exist")
                    if _msg not in _seen_cfg:
                        _seen_cfg.add(_msg)
                        problems.append(_msg)

# ── 6. Module hygiene ───────────────────────────────────────────────────────
for p, text in raw.items():
    name = p.name
    body = sources[p].rstrip()
    if name.endswith((".server.lua", ".client.lua")):
        continue
    if not re.search(r"\breturn\b[^\n]*$", body):
        problems.append(f"{rel(p)}  ModuleScript does not end in a return statement")

# ── 7. Obvious runtime hazards ──────────────────────────────────────────────
for p, text in sources.items():
    for m in re.finditer(r"(?<![.:\w])wait\s*\(", text):
        problems.append(f"{rel(p)}:{lineno(text, m.start())}  bare wait() — use task.wait()")
    for m in re.finditer(r"(?<![.:\w])spawn\s*\(", text):
        problems.append(f"{rel(p)}:{lineno(text, m.start())}  bare spawn() — use task.spawn()")
    for m in re.finditer(r"(?<![.:\w])delay\s*\(", text):
        problems.append(f"{rel(p)}:{lineno(text, m.start())}  bare delay() — use task.delay()")
    for m in re.finditer(r":FindFirstChild\(\s*\"Humanoid\"\s*\)", text):
        problems.append(f"{rel(p)}:{lineno(text, m.start())}  Humanoid looked up by NAME — the Rusher rig names its Humanoid \"Zombie\"; use FindFirstChildOfClass")


# ── 8. Calls to names that are never defined ────────────────────────────────
# The bug this exists for: an edit deletes a local function while leaving its
# call sites behind. Luau parses that perfectly happily and it only fails when a
# player pulls the trigger. Anything not defined in the file, not a parameter,
# not a loop variable and not a known global is reported.
LUA_GLOBALS = {
    "assert","error","getfenv","getmetatable","ipairs","loadstring","newproxy","next",
    "pairs","pcall","print","rawequal","rawget","rawlen","rawset","require","select",
    "setmetatable","tonumber","tostring","type","typeof","unpack","warn","xpcall",
    "collectgarbage","gcinfo","delay","spawn","wait","tick","time","elapsedTime",
    "settings","UserSettings","version","Instance","Vector2","Vector3","CFrame","Color3","UDim","UDim2",
    "Ray","Rect","Region3","BrickColor","NumberRange","NumberSequence","ColorSequence",
    "NumberSequenceKeypoint","ColorSequenceKeypoint","PhysicalProperties","TweenInfo",
    "Random","Enum","game","workspace","script","shared","string","table","math","os",
    "coroutine","task","utf8","bit32","debug","buffer","Font","OverlapParams",
    "RaycastParams","Faces","Axes","DateTime","CatalogSearchParams","FloatCurveKey",
    "RotationCurveKey","SharedTable","Content","Secret","Path2D","if","then","else",
    "elseif","end","and","or","not","return","function","local","for","while","do",
    "repeat","until","break","continue","true","false","nil","in",
}

DECL_PATTERNS = [
    r"local\s+function\s+(\w+)",
    r"local\s+([\w\s,]+?)\s*[:=]",
    r"function\s+[\w.:]*[.:](\w+)\s*\(",
    r"function\s+(\w+)\s*\(",
    r"for\s+([\w\s,]+?)\s+in\b",
    r"for\s+(\w+)\s*=",
]

for p, text in sources.items():
    defined = set(LUA_GLOBALS)

    for pattern in DECL_PATTERNS:
        for m in re.finditer(pattern, text):
            for name in re.split(r"[,\s]+", m.group(1)):
                name = name.strip()
                if name:
                    defined.add(name)

    # Every parameter list, including anonymous functions.
    for m in re.finditer(r"function\s*[\w.:]*\s*\(([^)]*)\)", text):
        for param in m.group(1).split(","):
            name = param.split(":")[0].strip().lstrip(".")
            if name:
                defined.add(name)

    # Table fields declared as `name = function(...)`.
    for m in re.finditer(r"(\w+)\s*=\s*function", text):
        defined.add(m.group(1))

    for m in re.finditer(r"(?<![.:\w\"])(\w+)\s*\(", text):
        name = m.group(1)
        if name in defined or name.isdigit():
            continue
        problems.append(
            f"{rel(p)}:{lineno(text, m.start())}  calls {name}() which is never defined in this file"
        )



# ── 9. Constants used but never defined ─────────────────────────────────────
# The bug this exists for: a rename replaces a constant's definition and some,
# but not all, of its uses. Luau reads the survivors as nil globals and only
# fails when that line runs — which for UI construction means the whole
# controller dies at init and takes everything built after it down with it.
#
# Limited to SCREAMING_CASE names on purpose. Those are module constants by
# convention, so an undefined one is essentially always a real bug, whereas
# checking every lowercase identifier would need a real scope analysis to avoid
# drowning in false positives.
CONST_RE = re.compile(r"(?<![.:\w])([A-Z][A-Z0-9_]{2,})\b")

for p, text in sources.items():
    defined = set()
    for m in re.finditer(r"local\s+([A-Z][A-Z0-9_]{2,})\s*[:=]", text):
        defined.add(m.group(1))
    for m in re.finditer(r"local\s+function\s+([A-Z][A-Z0-9_]{2,})", text):
        defined.add(m.group(1))
    # Multiple declarations on one line: `local A, B = 1, 2`
    for m in re.finditer(r"local\s+([A-Z][A-Z0-9_,\s]*?)\s*=", text):
        for name in re.split(r"[,\s]+", m.group(1)):
            if name:
                defined.add(name)
    # Loop variables and parameters can be shouty too.
    for m in re.finditer(r"for\s+([\w\s,]+?)\s+in\b", text):
        for name in re.split(r"[,\s]+", m.group(1)):
            if name:
                defined.add(name)
    for m in re.finditer(r"function\s*[\w.:]*\s*\(([^)]*)\)", text):
        for param in m.group(1).split(","):
            name = param.split(":")[0].strip()
            if name:
                defined.add(name)

    for m in CONST_RE.finditer(text):
        name = m.group(1)
        if name in defined or name in LUA_GLOBALS:
            continue
        # A name being ASSIGNED is a declaration or a table key, not a read.
        # `SMG = { ... }` inside a config table is the common case.
        after = text[m.end():m.end() + 4]
        if re.match(r"\s*=(?!=)", after):
            continue
        problems.append(
            f"{rel(p)}:{lineno(text, m.start())}  uses {name} which is never defined in this file"
        )


# ── 9b. Services used without being fetched ─────────────────────────────────
# The bug this exists for: `Workspace.CurrentCamera` in a file that never wrote
# `local Workspace = game:GetService("Workspace")`. Roblox's global is `workspace`
# in lowercase — capitalised `Workspace` is not a global at all, so the line
# throws "attempt to index nil" the first time it runs and nothing catches it
# earlier, because it parses perfectly and reads exactly like every other file.
#
# Check 9 misses these because it only looks at SCREAMING_CASE names, and
# widening that to any capitalised identifier would need real scope analysis.
# A fixed list of service names does not.
SERVICE_NAMES = [
    "Workspace", "Players", "Lighting", "ReplicatedStorage", "ServerStorage",
    "ServerScriptService", "StarterGui", "StarterPlayer", "RunService",
    "UserInputService", "ContextActionService", "TweenService", "Debris",
    "CollectionService", "HttpService", "TeleportService", "MemoryStoreService",
    "DataStoreService", "MarketplaceService", "SoundService", "PhysicsService",
    "GuiService", "ChangeHistoryService", "TextService", "PathfindingService",
    "MessagingService", "InsertService", "ContentProvider", "Chat", "Teams",
]

for p, text in sources.items():
    fetched = set(re.findall(r'local\s+(\w+)\s*=\s*game:GetService\(', text))
    # A local of the same name from any other source counts too.
    declared = set(re.findall(r'local\s+(\w+)\s*[:=]', text))
    for name in SERVICE_NAMES:
        if name in fetched or name in declared:
            continue
        m = search_at(r'(?<![.:\w"])' + name + r'\s*[.:]', text, name)
        if m:
            problems.append(
                f"{rel(p)}:{lineno(text, m.start())}  uses {name} but never did "
                f'game:GetService("{name}") — capitalised service names are not globals'
            )


# ── 9c. Local functions called before they are declared ─────────────────────
# The bug this exists for: `applyTouchLayout` at line 926 calling `feedLimit()`,
# which is `local function feedLimit` at line 1046. A Lua closure binds only the
# locals that EXIST where it is written — a local declared further down is a
# different variable the closure never sees, so the name resolves to a global and
# is nil. Nothing complains until that line runs, and it ran in start(): the HUD
# died and took every screen with it.
#
# Check 8 misses this because the name IS defined in the file, just too late.
#
# A bare forward declaration (`local f` early, `f = function()` later) is the
# correct way to do this deliberately, so a call after one of those is fine.
for p, text in sources.items():
    lines = text.split("\n")
    starts = [0]              # where each line begins in `text`
    for line in lines:
        starts.append(starts[-1] + len(line) + 1)

    declared_at = {}          # name -> line of `local function name`
    forward_at = {}           # name -> line of a bare `local name` declaration
    for index, line in enumerate(lines, start=1):
        m = re.match(r'\s*local function ([A-Za-z_]\w*)', line)
        if m and m.group(1) not in declared_at:
            declared_at[m.group(1)] = index
        m = re.match(r'\s*local ([A-Za-z_]\w*)\s*(?::\s*[^=]+)?$', line)
        if m and m.group(1) not in forward_at:
            forward_at[m.group(1)] = index

    for name, decl_line in declared_at.items():
        forward = forward_at.get(name)
        if forward and forward < decl_line:
            continue          # properly forward-declared
        if text.find(name, 0, starts[decl_line - 1]) == -1:
            continue          # not written anywhere above its declaration
        for index, line in enumerate(lines[: decl_line - 1], start=1):
            if name not in line:
                continue
            if re.match(r'\s*(--|\])', line):
                continue
            if re.search(r'(?<![.:\w])' + re.escape(name) + r'\s*\(', line):
                problems.append(
                    f"{rel(p)}:{index}  calls {name}() but `local function {name}` is not until "
                    f"line {decl_line} — the closure binds a nil global, not that local"
                )
                break


# ── 9d. A local used inside a closure written before it is declared ─────────
# The general form of 9c: not just `local function`, any module-level local. A
# closure binds the locals that exist where it is WRITTEN, so a name declared
# further down resolves to a nil global instead. Reported as a note rather than a
# problem because the crude function-boundary tracking here can pick up a mention
# inside a long comment block.
DECL_RE = re.compile(r'^local (?:function )?([A-Za-z_]\w*)')

for p, text in sources.items():
    lines = text.split("\n")
    decl = {}
    for index, line in enumerate(lines, start=1):
        m = DECL_RE.match(line)
        if m:
            decl.setdefault(m.group(1), index)

    fn_start = None
    for index, line in enumerate(lines, start=1):
        if re.match(r'(local function|function)\b', line):
            fn_start = index
            continue
        if fn_start is None:
            continue
        if re.match(r'end\b', line):
            fn_start = None
            continue
        if re.match(r'\s*(--|\s*\])', line):
            continue
        for m in re.finditer(r'(?<![.:\w"])([A-Za-z_]\w*)\s*\(', line):
            at = decl.get(m.group(1))
            if at and at > fn_start:
                notes.append(
                    f"{rel(p)}:{index}  '{m.group(1)}' is called here but `local {m.group(1)}` is "
                    f"line {at} — if that is a real reference it binds a nil global"
                )
                break


# ── 9e. A style table missing a field its applier reads ─────────────────────
# The bug this exists for: GoreController's STYLES holds one entry per look and
# applyStyle copies every field of it onto an emitter. Add a field to one entry
# and forget the other, and the effect works everywhere except the one case that
# uses the other style — a Char burst that only happens when something burns.
# Silent, rare, and exactly the shape that reaches players.
#
# Generalises to any `local NAME = { A = { ... }, B = { ... } }` whose sibling
# entries are meant to be interchangeable: they must all carry the same keys.
for p, text in sources.items():
    for table_match in re.finditer(
        r'local ([A-Z][A-Z_]*) = \{\n(.*?)\n\}\n', text, re.S
    ):
        name, block = table_match.group(1), table_match.group(2)
        entries = {}
        for m in re.finditer(r'\n\t(\w+) = \{(.*?)\n\t\},', "\n" + block, re.S):
            keys = set(re.findall(r'\n\t\t(\w+) = ', m.group(2)))
            if keys:
                entries[m.group(1)] = keys
        if len(entries) < 2:
            continue
        union = set()
        for keys in entries.values():
            union |= keys
        for entry, keys in sorted(entries.items()):
            gap = union - keys
            # Only complain when an entry is nearly complete. Two tables that
            # share three keys out of thirty are not siblings, they just live in
            # the same variable.
            if gap and len(keys) >= len(union) * 0.6:
                problems.append(
                    f"{rel(p)}:{lineno(text, table_match.start())}  {name}.{entry} is missing "
                    f"{', '.join(sorted(gap))} — its siblings define them, so whatever reads this "
                    f"table gets nil for that entry"
                )


# ── 9f. A local function nobody calls ───────────────────────────────────────
# The bug this exists for: `warnFriendlyFire` was written, committed, described
# at length in the commit message — and never called. The edit that was meant to
# call it was lost by a patch script that asserted after writing, so friendly
# fire went on being applied at 0.25 while everything ABOUT the change was in the
# tree. Nothing failed. The file parsed, the audit passed, and the feature was
# simply absent.
#
# That shape — helper landed, call site lost — is the most expensive kind of
# silent failure in this codebase, because the evidence that the work was done is
# all present.
#
# A problem rather than a note: a module-level local function with no caller in
# its own file is either dead code or a missing call, and both want removing.
for p, text in sources.items():
    lines = text.split("\n")
    for index, line in enumerate(lines, start=1):
        m = re.match(r"local function ([A-Za-z_]\w*)", line)
        if not m:
            continue
        name = m.group(1)
        # `name(` anywhere else in the file, or the name passed as a value
        # (`trove:connect(sig, name)`, `table.sort(t, name)`, `return name`).
        rest = text.replace(line, "", 1)
        if search_at(r"(?<![.:\w])" + re.escape(name) + r"\s*[({\"']", rest, name):
            continue
        # `= name` at the end of a line covers `local alias = fn` and, with the
        # optional trailing comma, `[Kind.Wire] = buildWireMatch,` — a dispatch
        # table. A function put into a table IS passed somewhere, and requiring
        # the line to end at the name flagged every such table as dead code.
        # `{ first, second }`, a list of them to be tried in turn, is one as well.
        passed = re.search(
            r"[(,{]\s*" + re.escape(name) + r"\s*[,)}]|=\s*" + re.escape(name) + r"\s*,?\s*$",
            rest,
            re.M,
        )
        if not passed:
            problems.append(
                f"{rel(p)}:{index}  local function {name}() is never called or passed anywhere "
                f"in this file — either it is dead code, or the call site that was meant to use "
                f"it never landed"
            )


# ── 9g. A require or a constant nobody uses ─────────────────────────────────
# Cheap, and it catches the residue of every refactor: a service still required
# after the code that used it moved out, a constant left behind by the block it
# tuned. Neither breaks anything, but both read as "this file does that" to the
# next person, and a require that is not used is a module loaded for nothing.
#
# A note rather than a problem: something declared a minute ago and about to be
# used is a normal state to be in halfway through writing a file.
for p, text in sources.items():
    for pattern in (
        r'^local (\w+) = (?:require\([^)]*\)|game:GetService\("[^"]+"\))\s*$',
        r'^local ([A-Z][A-Z0-9_]{2,}) = ',
    ):
        for m in re.finditer(pattern, text, re.M):
            name = m.group(1)
            elsewhere = text[: m.start()] + text[m.end() :]
            if not search_at(r"(?<![.\w])" + re.escape(name) + r"(?![\w])", elsewhere, name):
                notes.append(
                    f"{rel(p)}:{lineno(text, m.start())}  {name} is declared and never used"
                )


# ── 9h. A bootstrap list naming a module that is not there ──────────────────
# Both bootstraps walk a list of paths and require each one. A path that does not
# resolve is REPORTED AND SKIPPED — deliberately, because during development
# something in that list is always half-written and the rest of the game still
# has to run. The cost of that kindness is that a typo costs you a whole
# controller and says so once, in a boot log, among twenty other lines.
#
# Nothing else in this file can catch it: the name is a string, and the module it
# names never existed to be cross-referenced.
for bootstrap, folder in (
    ("src/client/init.client.lua", "src/client"),
    ("src/server/init.server.lua", "src/server"),
):
    path = ROOT / bootstrap
    if not path.exists():
        continue
    text = path.read_text(encoding="utf-8")
    for list_name in ("CONTROLLERS", "MODULES", "SERVICES"):
        marker = f"local {list_name} = {{"
        if marker not in text:
            continue
        block = text[text.index(marker) :]
        block = block[: block.index("\n}")]
        for m in re.finditer(r'^\t"([\w/]+)",', block, re.M):
            if not (ROOT / folder / f"{m.group(1)}.lua").exists():
                problems.append(
                    f"{bootstrap}  {list_name} names {m.group(1)!r}, but "
                    f"{folder}/{m.group(1)}.lua does not exist — the bootstrap will "
                    f"warn once and run without it"
                )


# ── 9i. Calling a function a required module does not have ──────────────────
# The bug this exists for: `Attributes.set(player, key, value)` was written in
# three places against a module that only ever defined `get`. Every call threw
# "attempt to call a nil value (field 'set')" the first time it ran, which took
# out crouching and personal difficulty — and nothing said so until somebody
# happened to grep the module for what it actually exported.
#
# Luau's own analysis would catch it in a strict file. Most of this codebase is
# --!nonstrict, deliberately, because Roblox instance types fight it constantly.
# So this does the one narrow version that is worth doing without a type checker:
# for `local X = require(Shared.Foo)`, resolve Foo, collect what it defines, and
# flag `X.name(` where `name` is not one of them.
#
# DOT calls only, never colon: a method call on a returned object is not a call
# on the module. Fields that are tables of data (X.Config.Thing) are skipped for
# the same reason — only a direct call is checked, which is where the runtime
# error actually is.
SHARED_DIR = ROOT / "src" / "shared"


def _module_exports(path):
    """Every name a Shared module makes callable, by any of the four spellings."""
    try:
        text = path.read_text(encoding="utf-8")
    except OSError:
        return None
    module = path.stem
    names = set()
    names |= set(re.findall(r"^function [\w.]+\.(\w+)", text, re.M))
    names |= set(re.findall(r"^\s*(\w+)\s*=\s*function", text, re.M))
    names |= set(re.findall(rf"^{re.escape(module)}\.(\w+)\s*=", text, re.M))
    names |= set(re.findall(r"^\s*(\w+)\s*=\s*[^=]", text, re.M))
    return names


_export_cache = {}


def _exports_for(dotted):
    if dotted in _export_cache:
        return _export_cache[dotted]
    parts = dotted.split(".")
    candidates = [SHARED_DIR.joinpath(*parts).with_suffix(".lua"),
                  SHARED_DIR.joinpath(*parts) / "init.lua"]
    result = None
    for candidate in candidates:
        if candidate.exists():
            result = _module_exports(candidate)
            break
    _export_cache[dotted] = result
    return result


for p, text in sources.items():
    for m in re.finditer(r"^local (\w+) = require\(Shared\.([\w.]+)\)$", text, re.M):
        alias, dotted = m.group(1), m.group(2)
        exports = _exports_for(dotted)
        # Unresolvable module, or one whose shape this parser cannot read: say
        # nothing rather than guess. A false positive here would be noise on
        # every file that requires it.
        if not exports:
            continue
        for call in re.finditer(r"(?<![.:\w])" + re.escape(alias) + r"\.(\w+)\s*\(", text):
            name = call.group(1)
            if name not in exports:
                problems.append(
                    f"{rel(p)}:{lineno(text, call.start())}  {alias}.{name}() is called, but "
                    f"Shared/{dotted.replace('.', '/')} does not define {name} — this throws "
                    f"'attempt to call a nil value' the first time it runs"
                )


# ── 9j2. Every require path names a module that exists ──────────────────────
# The bug this exists for: BacteriaMonster required `Shared.Net.Types`. The file
# is `src/shared/Types.lua` — `Shared.Types`, which every other module in the
# game requires — and `Shared/Net` holds only Attributes and Remotes. Indexing a
# child that is not there throws at load, InfectedService's pcall caught it, and
# from the day the file was written every Bacteria Monster ran on the plain
# zombie brain: the Backrooms finale never once had its mechanic.
#
# Nothing here could see it. selene checks GLOBALS, and an instance index is not
# one. Check 9i above resolves `require(Shared.X)` too, but on purpose says
# nothing when it cannot — which was correct for a module it could not PARSE and
# wrong for one that does not EXIST, and it could not tell those apart.
#
# This tells them apart, and checks relative requires the same way. Rojo turns
# `dir/Name.lua` into a ModuleScript `Name` whose script.Parent is `dir`, and
# `dir/init.lua` into the ModuleScript `dir` whose script.Parent is dir's parent.
def _module_at(folder: pathlib.Path, dotted: str):
    target = folder.joinpath(*dotted.split("."))
    for candidate in (target.with_suffix(".lua"), target / "init.lua",
                      target.with_suffix(".luau"), target / "init.luau"):
        if candidate.exists():
            return candidate
    return None


_REQUIRE_SHARED = re.compile(r"require\(\s*Shared\.([\w.]+)\s*\)")
_REQUIRE_RELATIVE = re.compile(r"require\(\s*script((?:\.Parent)*)((?:\.\w+)+)\s*\)")

for _rq_p, _rq_text in sources.items():
    # Comments may quote a require as an example; strip them, keep offsets honest.
    _rq_code = strip_comments(_rq_text)
    for _rq_m in _REQUIRE_SHARED.finditer(_rq_code):
        _rq_dotted = _rq_m.group(1)
        if not _module_at(SHARED_DIR, _rq_dotted):
            problems.append(
                f"{rel(_rq_p)}:{lineno(_rq_code, _rq_m.start())}  requires Shared.{_rq_dotted}, and "
                f"src/shared/{_rq_dotted.replace('.', '/')} does not exist — the require throws "
                f"the moment this module loads, and anything that pcalls it fails silently"
            )
    # Where `script` sits on disk: the file's own folder for an init module,
    # otherwise the file itself.
    _rq_is_init = _rq_p.stem == "init"
    _rq_here = _rq_p.parent if _rq_is_init else _rq_p.with_suffix("")
    for _rq_m in _REQUIRE_RELATIVE.finditer(_rq_code):
        _rq_ups = _rq_m.group(1).count(".Parent")
        _rq_names = _rq_m.group(2).lstrip(".")
        _rq_base = _rq_here
        for _ in range(_rq_ups):
            _rq_base = _rq_base.parent
        # `script.Name` with no Parent hop means a CHILD of this module, which
        # only an init module can have on disk.
        if _rq_ups == 0 and not _rq_is_init:
            continue
        if not _module_at(_rq_base, _rq_names) and not _rq_base.joinpath(*_rq_names.split(".")).is_dir():
            problems.append(
                f"{rel(_rq_p)}:{lineno(_rq_code, _rq_m.start())}  requires script{_rq_m.group(1)}.{_rq_names}, "
                f"which resolves to {rel(_rq_base)}/{_rq_names.replace('.', '/')} — no such module, so "
                f"this throws when the file loads"
            )


# ── 9k. A Shared module used without being required ─────────────────────────
# The bug this exists for: LoadoutController grew a call to
# `Attributes.get(Workspace, ...)` in a file that had never required Attributes.
# In Luau that is a read of a nil GLOBAL, so it does not fail to compile, does
# not fail to load, and does not fail until the exact line runs — which was
# inside a start-up branch that only fires for a client booting during the round
# start window. Check 9i could not see it: it only inspects aliases that WERE
# required.
#
# So: for every module under src/shared, if a file mentions it as `Name.` or
# `Name(` and does not require it, that is a nil global.
#
# Deliberately conservative. A file that declares a local of the same name is
# skipped entirely, as is the module's own source, as is any name that appears
# on the left of an assignment — those are all legitimate ways for the identifier
# to be something other than the module.
SHARED_MODULE_NAMES = set()
for candidate in SHARED_DIR.rglob("*.lua"):
    SHARED_MODULE_NAMES.add(
        candidate.parent.name if candidate.stem == "init" else candidate.stem
    )

for p, text in sources.items():
    own = p.parent.name if p.stem == "init" else p.stem
    required = set(re.findall(r"^local (\w+) = require\(", text, re.M))
    declared = set(re.findall(r"^\s*local (\w+)", text, re.M))
    declared |= set(re.findall(r"^\s*(\w+)\s*=[^=]", text, re.M))
    for name in SHARED_MODULE_NAMES:
        if name == own or name in required or name in declared:
            continue
        m = search_at(r"(?<![.:\w])" + re.escape(name) + r"\s*[.(]", text, name)
        if not m:
            continue
        problems.append(
            f"{rel(p)}:{lineno(text, m.start())}  uses {name} but never requires it — "
            f"that is a nil global, and it throws the first time this line actually runs "
            f"rather than at load"
        )


# ── 9l. A Roblox service used without GetService ────────────────────────────
# The bug this exists for: `sound.Parent = SoundService` was written into
# WeaponController, which had never called game:GetService("SoundService").
# Same failure as 9k and same reason it slipped past it — 9k only knows the
# names of modules under src/shared, and a Roblox service is not one of those.
# In Luau it is a read of a nil global: it compiles, it loads, and it throws the
# first time that line runs, which for a weapon sound is the first shot fired.
#
# `sources` rather than `code`, and getting that backwards is most of this
# check's history. sources blanks STRING LITERALS, which is exactly what is
# wanted in both directions:
#
#   * the usage half must not see "…at ServerScriptService.Server…" inside a
#     warning string and call it a nil global, which the code version did, twice;
#   * the declaration half still works, because `local SoundService` is real code
#     — only the "SoundService" argument to GetService is blanked, and nothing
#     needs to read that.
#
# The first version matched only `Service.` and `Service:`, so it could not see
# the bare `sound.Parent = SoundService` that prompted it. It was inert in both
# directions at once and reported nothing at all.
ROBLOX_SERVICES = (
    "Players", "ReplicatedStorage", "ServerStorage", "ServerScriptService",
    "RunService", "SoundService", "Lighting", "TweenService",
    "UserInputService", "ContextActionService", "HttpService", "TeleportService",
    "DataStoreService", "CollectionService", "ContentProvider", "GuiService",
    "PathfindingService", "PhysicsService", "Debris", "MarketplaceService",
    "TextChatService", "ChangeHistoryService", "StarterGui", "MessagingService",
)

for p, text in sources.items():
    declared = set(re.findall(r"^\s*local (\w+)", text, re.M))
    declared |= set(re.findall(r"^\s*(\w+)\s*=[^=]", text, re.M))
    for params in re.findall(r"function\s*[\w.:]*\s*\(([^)]*)\)", text):
        declared |= {a.strip().split(":")[0].strip() for a in params.split(",") if a.strip()}
    for name in ROBLOX_SERVICES:
        if name in declared:
            continue
        # A bare identifier, not the same word inside the GetService string that
        # would have defined it, and not a field of something else.
        m = search_at(r'(?<![.:\w"\'])' + re.escape(name) + r"(?![\w\"])", text, name)
        if not m:
            continue
        problems.append(
            f"{rel(p)}:{lineno(text, m.start())}  uses {name} but never calls "
            f'game:GetService("{name}") — that is a nil global, and it throws the first '
            f"time this line actually runs rather than at load"
        )


# ── 9j. An Animation destroyed after it was loaded ──────────────────────────
# The bug this exists for: animations that loaded "sometimes".
#
#     local animation = Instance.new("Animation")
#     animation.AnimationId = "rbxassetid://" .. id
#     local track = animator:LoadAnimation(animation)
#     animation:Destroy()
#
# LoadAnimation returns a track immediately but the KeyframeSequence behind it is
# fetched ASYNCHRONOUSLY, and the track resolves that fetch through the Animation
# instance it was handed. Destroy the instance and the track is left pointing at
# nothing: it works when the id happened to be cached already and silently never
# plays when it was not. Two files did this, and the symptom was intermittent in
# exactly the way that makes it hard to attribute.
#
# Shared/Util/AnimationCache exists so nobody has to write that sequence again.
#
# `code` rather than `sources`: sources blanks string literals so that a warn()
# mentioning "spawn(" is not read as a call, which also means `Instance.new(
# "Animation")` can never match there. code keeps the strings and drops only the
# comments, which is exactly what this needs.
for p, text in code.items():
    if p.name == "AnimationCache.lua":
        continue
    for m in re.finditer(r'Instance\.new\(\s*"Animation"\s*\)', text):
        line = lineno(text, m.start())
        problems.append(
            f"{rel(p)}:{line}  builds an Animation by hand — use AnimationCache.get(id) or "
            f".load(animator, id) instead. A hand-built one is destroyed on the next line "
            f"often enough that it is worth not offering the option; see check 9j"
        )
    for m in re.finditer(r"(\w+)\s*:\s*Destroy\(\)", text):
        name = m.group(1)
        if name not in ("animation", "anim", "track"):
            continue
        # Only when the same name was loaded just above: this is the sequence,
        # not any variable that happens to be called `animation`.
        window = text[max(0, m.start() - 400) : m.start()]
        if re.search(r"LoadAnimation\s*\([^)]*" + re.escape(name), window) or re.search(
            r"LoadAnimation,\s*\w+,\s*" + re.escape(name), window
        ):
            problems.append(
                f"{rel(p)}:{lineno(text, m.start())}  destroys {name} after LoadAnimation — the "
                f"track resolves its asset fetch through that instance, so this plays only when "
                f"the id was already cached. Use AnimationCache; see check 9j"
            )


# ── 10. Signals fired into the void ─────────────────────────────────────────
# The bug this exists for: a module declares a Signal, fires it faithfully on
# every state change, and nothing anywhere connects to it. Nothing errors, no
# test fails, and the feature it was carrying is simply absent — WeaponController
# predicted the ammo count down on the frame the trigger went and fired
# ammoChanged for a year with no listener, so the HUD rendered the server's
# number a full round trip late and looked, in Studio, exactly right.
#
# A note rather than a problem: a signal with no consumer yet is a normal state
# during development, and the point is to make it visible rather than to fail
# the build over it.
# A FIELD, not a bare local. `Module.thing = Signal.new()` is a public signal
# somebody is expected to connect to; `local x = Signal.new()` inside a factory
# is private plumbing handed out by a method, and its consumers reach it through
# that method rather than by name — InputController's per-action store is the
# example, and counting it produced a note nobody could ever action.
SIGNAL_DECL_RE = re.compile(r"(?:^|\n)\s*[\w.]+\.(\w+)\s*=\s*Signal\.new\(\)")

declared = {}   # signal name -> file that declares it
for p, text in sources.items():
    for m in SIGNAL_DECL_RE.finditer(text):
        declared.setdefault(m.group(1), []).append((p, lineno(text, m.start())))

# A connect is only evidence for a DECLARING FILE if the connecting file could
# plausibly be talking to that module. Without this the census matched by bare
# name across the whole tree, so two modules that both declare `fired` covered
# for each other and an entirely unconsumed signal never appeared — which is
# exactly what hid WeaponController.fired behind BallisticsService.fired.
def _mentions_module(decl_path, consumer_path):
    # `code` keeps string literals; `sources` blanks them, and a module is very
    # often named ONLY inside one — Registry.find("SettingsController"). Reading
    # the blanked text here made every Registry-based consumer invisible.
    stem = pathlib.Path(decl_path).stem
    return re.search(r"\b" + re.escape(stem) + r"\b", code[consumer_path]) is not None


for name, sites in sorted(declared.items()):
    shared = len(sites) > 1
    for decl_path, decl_line in sites:
        consumed = False
        for p, text in sources.items():
            if name not in text:
                continue
            # A name declared in ONE place is answered by a connect anywhere: the
            # reference is unambiguous. A name declared in several has to be
            # answered by a file that at least names the module it belongs to,
            # or one module's consumer silently vouches for another's.
            if shared and p != decl_path and not _mentions_module(decl_path, p):
                continue
            # `x.name:connect(` / `:once(` anywhere, including the declaring file.
            if re.search(r"[.:]" + re.escape(name) + r"\s*[:.]\s*(?:connect|Connect|once|Once)\b", text):
                consumed = True
                break
            # Passed to something that will connect it: `trove:connect(x.name, fn)`.
            if re.search(r"connect\s*\(\s*[\w.]*\.?" + re.escape(name) + r"\s*,", text):
                consumed = True
                break
        if not consumed:
            notes.append(
                f"{rel(decl_path)}:{decl_line}  Signal '{name}' is declared and fired but nothing "
                f"connects to it — either a consumer is missing, or a direct call/attribute already "
                f"does the job and the signal is dead weight"
            )



# ── 10. Luau's 200-locals-per-scope limit ───────────────────────────────────
#
# This one is invisible to every other tool in this script. Luau allocates one
# register per live local and allows 200 per FUNCTION SCOPE — and a module's top
# level is a single function scope. Go over it and the module does not compile:
#
#   MainMenuController:1930: Out of local registers when trying to allocate
#   layoutColumns: exceeded limit 200
#
# stylua parsed it, selene linted it, and every check above passed, because the
# file is perfectly valid source. It just cannot be turned into bytecode. The
# controller had 205 and the main menu simply never appeared, with the failure
# buried in the client's require log.
#
# Only column-0 `local` counts: anything declared inside a function body or a
# `do` block gets its registers back when that scope ends.
LOCAL_LIMIT = 200
LOCAL_FAIL = 185   # leaves room for the compiler's own temporaries
LOCAL_WARN = 165

def _names_declared(line: str) -> int:
    """How many registers this one declaration burns. `local function f` is 1;
    `local a, b, c = ...` is 3. Type annotations can themselves contain commas
    (`local t: {[string]: number}, n`), so split at bracket depth zero."""
    decl = line[len("local "):]
    if decl.lstrip().startswith("function"):
        return 1
    decl = decl.split("=", 1)[0]
    depth, count, seen = 0, 0, False
    for ch in decl:
        if ch in "({[<":
            depth += 1
        elif ch in ")}]>":
            depth -= 1
        elif ch == "," and depth == 0:
            count += 1
            seen = False
            continue
        elif not ch.isspace():
            seen = True
    return count + (1 if seen else 0)

for p, text in sources.items():
    total = 0
    for line in text.split("\n"):
        if line.startswith("local "):
            total += _names_declared(line)
    if total >= LOCAL_FAIL:
        problems.append(
            f"{rel(p)}  {total} top-level locals — Luau's hard limit is {LOCAL_LIMIT} per scope "
            f"and a module's top level is one scope. Move a self-contained subsystem into its "
            f"own module; shaving one or two locals just breaks again on the next addition."
        )
    elif total >= LOCAL_WARN:
        notes.append(
            f"{rel(p)}  {total} top-level locals, heading for Luau's {LOCAL_LIMIT}-per-scope limit "
            f"— worth splitting before it stops compiling"
        )



# ── 11. Assigning a top-level local before it is declared ───────────────────
#
# In Lua, `FOO = x` inside a function assigns a GLOBAL unless a `local FOO` is
# already in scope. So a helper written ABOVE the local it means to update
# silently creates a global, and the real local keeps its initial value forever:
#
#     local function adoptDeviceScale()
#         HOLE_POOL = Device.pick(...)   -- writes a global
#     end
#     local HOLE_POOL = 56               -- declared AFTER; stays 56
#
# It parses, it runs, and nothing errors — the pool just never changes size. It
# happened exactly like that, and selene reports it only as an "unused variable"
# warning on the assignment, which reads like tidiness rather than a bug.
#
# Only names this file declares as a top-level local are considered, so a real
# global from another module is not flagged.
for p, text in sources.items():
    lines = text.split("\n")
    declared: dict = {}
    for i, line in enumerate(lines):
        m = re.match(r"^local (?:function )?([A-Za-z_]\w*)", line)
        if m and m.group(1) not in declared:
            declared[m.group(1)] = i

    # Brace depth, so a TABLE FIELD is never mistaken for an assignment. Both
    # look like `    name = value`, and the first pass at this check reported two
    # of them — `state = { editing = 1, ... }` beside a separate
    # `local function editing()`. Same spelling, different things, no bug.
    # `sources` has comments and string literals blanked, so counting is safe.
    depth = 0
    for i, line in enumerate(lines):
        at_line_start = depth
        depth += line.count("{") - line.count("}")

        if at_line_start > 0:
            continue
        # Indented, so inside a function. `name = ...` but not `name.x =`,
        # `name[i] =`, `==`, or a local declaration of its own.
        m = re.match(r"^[ \t]+([A-Za-z_]\w*)\s*(=[^=]|[-+*/%]=|\.\.=)", line)
        if not m:
            continue
        name = m.group(1)
        at = declared.get(name)
        if at is not None and at > i:
            problems.append(
                f"{rel(p)}:{i + 1}  assigns '{name}' but `local {name}` is not declared until "
                f"line {at + 1} — this writes a GLOBAL and the local keeps its initial value"
            )

# ── 11b. READING a top-level local before it is declared ────────────────────
#
# Same trap as 11, other direction, and it bites harder. A function written
# above the local it reads does not see that local at all — the name resolves to
# a global, which is nil:
#
#     local function latchedState()
#         return Attributes.get(player, ...)   -- `player` is nil here
#     end
#     local player = Players.LocalPlayer       -- declared AFTER
#
# 11 catches the write and reports a value that never changes. This is the read,
# and it does not fail quietly: it errors the first time the function is called,
# which on a control surface is the first time somebody presses the button.
#
# Only inside a `local function` body, and only for a name the function does not
# introduce itself as a parameter or a local of its own.
for p, text in sources.items():
    lines = text.split("\n")
    declared: dict = {}
    for i, line in enumerate(lines):
        m = re.match(r"^local (?:function )?([A-Za-z_]\w*)", line)
        if m and m.group(1) not in declared:
            declared[m.group(1)] = i

    start = None
    shadowed: set = set()
    for i, line in enumerate(lines):
        head = re.match(r"^local function [A-Za-z_]\w*\(([^)]*)\)", line)
        if head:
            start = i
            shadowed = {a.split(":")[0].strip() for a in head.group(1).split(",") if a.strip()}
            continue
        if start is None:
            continue
        if line == "end":
            start = None
            continue
        own = re.match(r"^[ \t]+local (?:function )?([A-Za-z_]\w*)", line)
        if own:
            shadowed.add(own.group(1))
        for m in re.finditer(r"(?<![.:\w])([A-Za-z_]\w*)", line):
            name = m.group(1)
            if name in shadowed:
                continue
            # The assignment form is 11's to report, not this one's.
            if re.match(r"^[ \t]*" + re.escape(name) + r"\s*(=[^=]|[-+*/%]=|\.\.=)", line):
                continue
            at = declared.get(name)
            if at is not None and at > i and at > start:
                problems.append(
                    f"{rel(p)}:{i + 1}  reads '{name}' but `local {name}` is not declared until "
                    f"line {at + 1} — inside this function the name is a GLOBAL, so it is nil "
                    f"and the call errors the first time anything reaches it"
                )



# ── 12. The two corpse ceilings must agree ──────────────────────────────────
#
# GoreService takes math.min(GoreConfig.Budget.MaxActiveRagdolls,
# GameConfig.Corpses.MaxRagdolls). Raising one and not the other is a change
# that does nothing and looks like it worked — which is exactly what happened
# the first time this was raised.
def _number_in(path: str, table_name: str, key: str):
    for p, text in sources.items():
        if not str(p).endswith(path):
            continue
        block = text.split(table_name, 1)
        if len(block) < 2:
            return None
        m = re.search(r"^\t%s = (\d+)," % key, block[1], re.M)
        return int(m.group(1)) if m else None
    return None

_gore_cap = _number_in("GoreConfig.lua", "GoreConfig.Budget", "MaxActiveRagdolls")
_game_cap = _number_in("GameConfig.lua", "GameConfig.Corpses", "MaxRagdolls")
if _gore_cap is not None and _game_cap is not None and _gore_cap != _game_cap:
    problems.append(
        f"GoreConfig.Budget.MaxActiveRagdolls ({_gore_cap}) and "
        f"GameConfig.Corpses.MaxRagdolls ({_game_cap}) disagree — GoreService takes the "
        f"tighter of the two, so the larger one has no effect and reads like it does"
    )


# ── 13. The round-end clock has to fit what it plays ────────────────────────
#
# A round ends in three acts on two independent task.delay timers:
# ResultsDuration later the map vote opens, and PostRoundDuration later the
# server returns to the lobby regardless. So PostRoundDuration has to cover the
# results screen AND the whole vote (after a wipe or a Campaign there is no vote,
# and the lobby is back right after the results), or the server walks out on a vote that is
# still open — the winner is discarded, the next round loads the old map, and
# nothing anywhere says why.
#
# GameModeConfig's own comment already claims this is audited. It was not.
_results = _number_in("GameModeConfig.lua", "GameModeConfig.Matchmaking", "ResultsDuration")
_post = _number_in("GameModeConfig.lua", "GameModeConfig.Matchmaking", "PostRoundDuration")
_vote = _number_in("MapConfig.lua", "MapConfig.Vote", "DurationSeconds")
if None not in (_results, _post, _vote) and _results + _vote > _post:
    problems.append(
        f"GameModeConfig.Matchmaking.PostRoundDuration ({_post}s) is shorter than "
        f"ResultsDuration ({_results}s) + MapConfig.Vote.DurationSeconds ({_vote}s) = "
        f"{_results + _vote}s — the server returns to the lobby with the vote still open, "
        f"so the winner is thrown away and the next round reloads the old map"
    )

# And after a won Classic round the difficulty is voted on as well (DifficultyVoteService), behind the map and into the
# countdown that follows the results. It holds that countdown when it has to; it is not to have to, or everybody
# would wait longer for the next round than they did before there was such a vote.
_hardness = read(ROOT / "src/shared/Config/HardnessConfig.lua")
_asked = re.search(r"^HardnessConfig\.Vote = .*?\bSeconds = ([\d.]+).*?\bShow = ([\d.]+)", _hardness, re.M | re.S)
_ask, _show = (float(_asked.group(1)), float(_asked.group(2))) if _asked else (None, None)
_count = _number_in("GameModeConfig.lua", "GameModeConfig.Matchmaking", "LobbyCountdown")
if None in (_results, _post, _vote, _ask, _show, _count):
    problems.append("audit.py cannot find how long the votes after a round are, so nothing holds them to its clock")
elif _results + _vote + _ask + _show > _post + _count:
    problems.append(
        f"after a won round the map ({_vote}s) and the difficulty ({_ask:g}s and {_show}s for its winner) are voted on "
        f"{_results}s in, which ends {_results + _vote + _ask + _show:g}s after it: later than the next one could "
        f"begin ({_post}s + {_count}s of countdown)"
    )

# MEDIUM is the game every other number was made for: 1 in each of its columns, but for what your own blast costs you,
# which is GameConfig's.
_rows = {
    m.group(1): dict(re.findall(r"\b(\w+) = ([\d.]+),", m.group(0)))
    for m in re.finditer(r'\{\s*id = "(\w+)",.*?\n\t\}', _hardness, re.S)
}
_medium = _rows.get("Medium", {})
for _key, _want in (
    ("infectedDamage", 1), ("populationScale", 1), ("specialInterval", 1), ("specialHealth", 1),
    ("bossHealth", 1), ("supplies", 1), ("win", 1), ("scrip", 0), ("friendlyFire", 0.25),
):
    if float(_medium.get(_key, "nan")) != _want:
        problems.append(f"HardnessConfig: MEDIUM's {_key} is {_medium.get(_key)} and has to be {_want}: tune a wave, "
                        f"a price or GameConfig instead, or everything written for the game is about another one")
for _key, _way in (("infectedDamage", 1), ("populationScale", 1), ("specialInterval", -1), ("specialHealth", 1),
                   ("bossHealth", 1), ("supplies", -1), ("win", 1), ("scrip", 1), ("friendlyFire", 1)):
    _row = [_way * float(_rows[i][_key]) for i in ("Easy", "Medium", "Hard", "Devil") if _key in _rows.get(i, {})]
    if len(_row) != 4 or _row != sorted(_row):
        problems.append(f"HardnessConfig: {_key} does not go one way from EASY to DEVIL")


# ── 14. One animation id may not be declared under two different rigs ───────
#
# A Roblox animation addresses joints BY NAME. An R6 clip keys "Left Arm" and
# "Right Hip"; an R15 rig has no joints called that, so the track loads, reports
# IsPlaying, has a real Length, and moves absolutely nothing — and
# InfectedPoseController stands down for any body with a track playing, so the
# body is animated by neither the clip nor the fallback.
#
# That is why the sets are keyed by rig. Listing the SAME id under two of them
# says the one clip addresses both skeletons, which no clip does.
#
# Found the hard way: 85609984089861 was the death clip in ZOMBIE_R6 and in
# ZOMBIE_R15. It is an R6 clip. Every R15 special therefore froze upright for
# the 0.97s GoreService held its ragdoll waiting for a collapse that was never
# going to play. CheckAnimations could not catch it either — its `expected` map
# is keyed by id, so the second set overwrote the first and the mismatch test
# compared the id against itself.
def _enclosing_table(text: str, at: int):
    """The brace-balanced { ... } that directly contains offset `at`."""
    depth, start = 0, None
    for i in range(at, -1, -1):
        c = text[i]
        if c == "}":
            depth += 1
        elif c == "{":
            if depth == 0:
                start = i
                break
            depth -= 1
    if start is None:
        return None
    depth = 0
    for i in range(start, len(text)):
        c = text[i]
        if c == "{":
            depth += 1
        elif c == "}":
            depth -= 1
            if depth == 0:
                return text[start : i + 1]
    return None

_ANIM = next((t for p, t in code.items() if str(p).endswith("AnimationConfig.lua")), None)
if _ANIM:
    _rig_of_id = {}
    # Anchored on the `rig` FIELD rather than on the `AnimationSet` type
    # annotation, so a per-kind override under AnimationConfig.Infected — which
    # is written inline and carries no annotation — is covered by the same rule
    # as the two named sets. That table is empty today; it is where the next one
    # of these comes from.
    for _m in re.finditer(r'rig = "(\w+)"', _ANIM):
        _block = _enclosing_table(_ANIM, _m.start())
        if _block is None:
            continue
        for _id in set(re.findall(r"\b(\d{6,})\b", _block)):
            _rig_of_id.setdefault(_id, set()).add(_m.group(1))
    # SurvivorHold is the same hazard in a flatter shape: R6 = id, R15 = id.
    _hold = re.search(r"SurvivorHold = table\.freeze\(\{(.*?)\}\)", _ANIM, re.S)
    if _hold:
        for _rig, _id in re.findall(r"(\w+) = (\d{6,})", _hold.group(1)):
            _rig_of_id.setdefault(_id, set()).add(_rig)
    for _id, _rigs in sorted(_rig_of_id.items()):
        if len(_rigs) > 1:
            problems.append(
                f"src/shared/Config/AnimationConfig.lua  animation {_id} is declared under "
                f"{' and '.join(sorted(_rigs))} — one clip addresses ONE skeleton's joint names, "
                f"so on the other build it loads, reports itself playing, and moves nothing while "
                f"the procedural poser stands down for it"
            )


# ── 15. The three copies of the R6 joint basis must agree ───────────────────
#
# An animation's rotations are applied inside a Motor6D's C0, so they are read in
# the joint's OWN axes. Roblox's R6 shoulders and hips are turned a quarter-turn
# about Y and its neck and root are tipped onto their backs; a joint framed any
# other way holds the limb in a perfect rest pose and then swings it sideways the
# moment a clip plays — an arm sticking straight out, legs splaying instead of
# stepping, the body dragging. No rest-pose check can see it.
#
# Three files state those constants: RigUtil repairs bodies at spawn with them,
# RigDoctor repairs the saved models, and ProveAnimation reports on them. This
# project has already been bitten once by three hand-written copies of one
# predicate drifting apart — the rival-joint test — where the game went on
# cutting a joint the report called clean. Same shape, worse failure, so the
# copies are checked rather than trusted.
_BASIS_FILES = {
    "src/shared/Util/RigUtil.lua": ("LEFT_LIMB_BASIS", "RIGHT_LIMB_BASIS", "AXIAL_BASIS"),
    "studio-scripts/RigDoctor.lua": ("LEFT_LIMB", "RIGHT_LIMB", "AXIAL"),
    "studio-scripts/ProveAnimation.lua": ("LEFT_LIMB", "RIGHT_LIMB", "AXIAL"),
}
_EXPECTED = (
    "CFrame.Angles(0, -math.pi / 2, 0)",
    "CFrame.Angles(0, math.pi / 2, 0)",
    "CFrame.Angles(-math.pi / 2, 0, math.pi)",
)
for _path, _names in _BASIS_FILES.items():
    try:
        _text = (ROOT / _path).read_text(encoding="utf-8")
    except OSError:
        problems.append(f"{_path} is missing — it carries one of the three copies of the R6 joint basis")
        continue
    for _name, _want in zip(_names, _EXPECTED):
        _decl = f"local {_name} = "
        _at = _text.find(_decl)
        if _at < 0:
            problems.append(
                f"{_path} no longer declares {_name} — it is one of the three copies of the R6 "
                f"joint basis, and a rig framed on the wrong axes animates sideways while every "
                f"rest-pose check calls it clean"
            )
            continue
        _got = _text[_at + len(_decl):_text.index("\n", _at)].strip()
        if _got != _want:
            problems.append(
                f"{_path}  {_name} is {_got}, but the R6 joint basis is {_want} — the three "
                f"copies of this constant have drifted, so a body repaired by one of them will "
                f"be judged broken by another"
            )


# ── 16. A weapon must be complete before it is a weapon ─────────────────────
# The bug this exists for: fifteen of thirty-one weapons fired in total silence.
# AudioConfig.WeaponFire is indexed directly — `AudioConfig.WeaponFire[weaponId]`
# — with no fallback and no warning, so a weapon added to WeaponConfig without a
# row there is simply silent, and nothing anywhere says so. The same shape of
# mistake leaves a gun with no price (unbuyable), no ammo row (no casing, no
# magazine on reload), or a class with no viewmodel pose (held at the generic
# length, which on a machine gun is through the player's own chest).
#
# Every one of those is a table somebody has to remember to update, which is
# exactly the kind of thing that should not depend on remembering.
_wc = read(SRC / "shared/Config/WeaponConfig.lua")
_ac = read(SRC / "shared/Config/AudioConfig.lua")
_mc = read(SRC / "shared/Config/AmmoConfig.lua")
_ec = read(SRC / "shared/Config/EconomyConfig.lua")
_vm = read(SRC / "client/Weapon/ViewmodelController.lua")

_weapons = {
    m.group(1): re.search(r'class = "(\w+)"', m.group(2)).group(1)
    for m in re.finditer(r"\[Enums\.Weapon\.(\w+)\]\s*=\s*\{(.*?)\n\t\},", _wc, re.S)
    if re.search(r'class = "(\w+)"', m.group(2))
}
if _weapons:
    # Comments out, and only the WeaponFire table itself (it used to run on
    # through WeaponLoop and WeaponVoice): a commented-out row is a silent gun,
    # which is exactly what this check exists to catch.
    _ac_code = strip_comments_only(_ac)
    _fire_block = _ac_code[_ac_code.index("AudioConfig.WeaponFire = {"):_ac_code.index("AudioConfig.WeaponLoop = {")]
    # sound(...), varied({...}), trimmed(...) or instead(...): each of them is a row.
    _fire = set(re.findall(r"\[Enums\.Weapon\.(\w+)\] = (?:sound|varied|trimmed|instead)\(", _fire_block))
    _ammo = set(re.findall(r"\[Enums\.Weapon\.(\w+)\] = \{ casing", _mc))
    _shop = set(re.findall(r"id = Enums\.Weapon\.(\w+),", _ec))
    _pose_block = _vm[_vm.index("local CLASS_POSE"):_vm.index("local WEAPON_POSE")]
    _poses = set(re.findall(r"^\t(\w+) = \{", _pose_block, re.M))

    # Weapons that declare themselves found-not-bought. Parsed off the same text
    # the class map came from, so a flag added to a definition is seen here
    # without a second list to keep in step.
    _pass_claimed = set()
    _floor_only = set()
    _code_only = set()
    for _m in re.finditer(r"\[Enums\.Weapon\.(\w+)\]\s*=\s*\{(.*?)\n\t\},", _wc, re.S):
        if re.search(r"^\s*floorOnly\s*=\s*true", _m.group(2), re.M):
            _floor_only.add(_m.group(1))
        if re.search(r"^\s*passOnly\s*=\s*true", _m.group(2), re.M):
            _pass_claimed.add(_m.group(1))
        if re.search(r"^\s*codeOnly\s*=\s*true", _m.group(2), re.M):
            _code_only.add(_m.group(1))

    # What the CODES actually grant, read from CodeConfig the same way the pass
    # grants are read from PassConfig. A weapon that claims codeOnly and no code
    # hands over is exactly as unreachable as a passOnly weapon no pass grants.
    _cc = read(SRC / "shared/Config/CodeConfig.lua")
    _code_granted = set()
    for _m in re.finditer(r"weapons\s*=\s*\{(.*?)\}", _cc, re.S):
        _code_granted.update(re.findall(r"Enums\.Weapon\.(\w+)", _m.group(1)))

    # And the same two-way check for ABILITIES, which have their own codeOnly and
    # their own grant list. Read here rather than in the ability section because
    # this is where CodeConfig is already parsed.
    _ac = read(SRC / "shared/Config/AbilityConfig.lua")
    _ability_code_only = set()
    for _m in re.finditer(r"id = Enums\.Ability\.(\w+),(.*?)\n\t\}\),", _ac, re.S):
        if re.search(r"^\s*codeOnly\s*=\s*true", _m.group(2), re.M):
            _ability_code_only.add(_m.group(1))
    _ability_granted = set()
    for _m in re.finditer(r"abilities\s*=\s*\{(.*?)\}", _cc, re.S):
        _ability_granted.update(re.findall(r"Enums\.Ability\.(\w+)", _m.group(1)))

    for _id in sorted(_ability_code_only - _ability_granted):
        problems.append(
            f"ability {_id} says codeOnly = true but no CodeConfig code lists it in abilities — "
            f"nothing grants it, and the purchase path refuses it, so it is unreachable"
        )
    for _id in sorted(_ability_granted - _ability_code_only):
        problems.append(
            f"a CodeConfig code grants ability {_id!r}, which is not marked codeOnly = true in "
            f"AbilityConfig — a code handing over something the shop also sells"
        )

    for _id in sorted(_code_only - _code_granted):
        problems.append(
            f"{_id} says codeOnly = true but no CodeConfig code lists it in weapons — "
            f"nothing grants it, so it is in the game and unreachable"
        )
    for _id in sorted(_code_granted - _code_only):
        problems.append(
            f"a CodeConfig code grants {_id!r}, which is not a WeaponConfig weapon marked "
            f"codeOnly = true — a code promising something the roster does not gate that way"
        )
    for _id in sorted(_code_only & (_floor_only | _pass_claimed)):
        problems.append(
            f"{_id} is codeOnly AND floorOnly or passOnly — a weapon has exactly one way in, "
            f"and a second one makes the first a lie"
        )

    # What the passes ACTUALLY grant, read from PassConfig rather than believed
    # from the weapon's own flag. Two files that have to agree, so the build
    # checks that they do instead of hoping.
    _pc = read(SRC / "shared/Config/PassConfig.lua")
    _pass_only = set()
    for _m in re.finditer(r"grantsWeapons\s*=\s*\{(.*?)\}", _pc, re.S):
        _pass_only.update(re.findall(r'"(\w+)"', _m.group(1)))

    for _id in sorted(_pass_claimed - _pass_only):
        problems.append(
            f"{_id} says passOnly = true but no PassConfig pass lists it in grantsWeapons — "
            f"nothing unlocks it, so it is in the game and unreachable"
        )
    for _id in sorted(_pass_only - _pass_claimed):
        problems.append(
            f"a PassConfig pass grants {_id!r}, which is not a WeaponConfig weapon marked "
            f"passOnly = true — the storefront promises something the roster does not have"
        )
    for _id in sorted(_pass_only & _floor_only):
        problems.append(
            f"{_id} is both passOnly and floorOnly — a paid weapon the Director also leaves "
            f"on a shelf has not been made cheaper, it has been made free"
        )

    for _id, _class in sorted(_weapons.items()):
        if _id not in _fire:
            problems.append(
                f"{_id} has no AudioConfig.WeaponFire row — that table is indexed directly, "
                f"so this weapon fires in silence and nothing warns about it"
            )
        if _id not in _ammo:
            problems.append(
                f"{_id} has no AmmoConfig.Weapons row — it will eject no casing and drop no "
                f'magazine. A weapon that genuinely has neither still needs the row, as '
                f'{{ casing = "", magazine = "" }}, so "has none" is distinguishable from '
                f"\"was forgotten\""
            )
        # A weapon can legitimately be FOUND rather than bought, and then it is
        # absent from the catalogue on purpose. InventoryService:pickup reads
        # FL_Slot / FL_ItemId and never asks about ownership, so the pickup path
        # works with no shop row; the loadout path does not, which is the point.
        # `floorOnly = true` is the only way to say that — everything else that
        # is missing from the catalogue is a mistake, and far more often.
        # passOnly is the third way to own a weapon, beside bought and found:
        # unlocked by a Robux game pass, with no shop row and never one.
        # ProfileService merges PassService's grants into the set it sanitises
        # against, and LoadoutConfig.candidates already appends anything in
        # WeaponConfig the catalogue does not list, so the loadout path works.
        if _id not in _shop and _id not in _floor_only and _id not in _pass_only and _id not in _code_only:
            problems.append(
                f"{_id} is in WeaponConfig but not in EconomyConfig.Catalogue — there is no way "
                f"to buy it or put it in a loadout. If it is meant to be found on the floor "
                f"instead, say so with floorOnly = true, passOnly = true if a game pass unlocks "
                f"it, or codeOnly = true if a code does"
            )
        if _id in _shop and _id in _floor_only:
            problems.append(
                f"{_id} is floorOnly = true AND in EconomyConfig.Catalogue — it is either "
                f"found or sold, and a weapon that is both makes the vault reward buyable"
            )
        if _class not in _poses:
            problems.append(
                f"{_id} is class {_class!r}, which has no ViewmodelController CLASS_POSE — it "
                f"falls back to the generic long-gun pose, which is the wrong length for any "
                f"class that needed its own"
            )

# ── 17. The lighting keyframes must still be spread across the round ────────
# The bug this exists for: AtmosphereService anchors its five lighting keyframes
# to WAVE NUMBERS — 3, 5 and 7 for a seven-wave round, which put them at 0.24,
# 0.51 and 0.82 of the way through. The schedule then became fifteen waves and
# the same three numbers landed at 0.11, 0.21 and 0.33: the whole evening
# collapsed into the first third and the remaining eleven minutes were one flat
# interpolation to black.
#
# Nothing failed. The file's own runtime guard only catches keyframes that land
# out of ORDER, which these did not — they were merely all at the start. The
# round just got dark early and then stopped changing, which is the entire arc
# the file exists to produce, silently deleted by a change in another file.
#
# So: the numeric anchors have to keep spanning the round. Anything that retunes
# the wave schedule has to come back and re-anchor them.
_atm = read(SRC / "server/Level/AtmosphereService.lua")
_gm = read(SRC / "shared/Config/GameModeConfig.lua")
_anchors = [int(m) for m in re.findall(r"^\t\tanchor = (\d+),", _atm, re.M)]
_durations = [
    (int(a), int(b))
    for a, b in re.findall(r"^\t\tduration = (\d+),\n\t\tbreather = (\d+),", _gm, re.M)
]
_prep = re.search(r"PrepDuration = (\d+)", _gm)
_total = re.search(r"TotalDuration = (\d+)", _gm)
if _anchors and _durations and _prep and _total:
    _prep, _total = int(_prep.group(1)), int(_total.group(1))

    def _wave_t(index):
        seconds = _prep
        for d, b in _durations[: index - 1]:
            seconds += d + b
        return seconds / _total

    _ts = [_wave_t(a) for a in _anchors]
    # The last numeric keyframe is the one that says "it is night now". Landing
    # it before two thirds through leaves the rest of the round with nowhere to
    # go, which is what a stale anchor looks like.
    if _ts[-1] < 0.6:
        problems.append(
            f"AtmosphereService's last wave-anchored lighting keyframe (wave {_anchors[-1]}) is "
            f"{_ts[-1]:.2f} of the way through the round — the light finishes changing in the "
            f"first half and the rest of the round is flat. Re-anchor the keyframes against the "
            f"current wave schedule; see the note above KEYFRAMES"
        )
    # And they must not bunch: five looks crammed into a quarter of the round is
    # the same failure in a less obvious shape.
    if _ts[-1] - _ts[0] < 0.4:
        problems.append(
            f"AtmosphereService's wave-anchored lighting keyframes span only "
            f"{_ts[-1] - _ts[0]:.2f} of the round (waves {_anchors[0]} to {_anchors[-1]}) — they "
            f"are bunched rather than spread, so the round changes light all at once and then "
            f"holds. Re-anchor them against the current wave schedule"
        )

# ── 32. Two verbs on one button ─────────────────────────────────────────────
#
# The bug this exists for has not happened yet, and that is the point: the
# keymap is one list of literals that four different features append to, and a
# collision in it is silent. Two actions on ButtonX means one of them is
# unreachable on every console in the world and nothing anywhere says so — the
# player just finds that a button does the wrong thing.
#
# Cheap to check and impossible to notice by eye once the table is twenty rows.
_input = ROOT / "src/client/Input/InputController.lua"
if _input.exists():
    _text = _input.read_text(encoding="utf-8")
    _start = _text.find("local BINDINGS: { Binding } = {")
    if _start != -1:
        _block = _text[_start:]
        _block = _block[: _block.index("\n}\n")]
        # Split at each entry rather than matching action-then-keys across the
        # block. A spanning match pairs an entry that has no `keys` with the NEXT
        # entry's keys and reports a collision that is not there — which is not
        # hypothetical: the same pattern over `touch` silently attributed Jump's
        # button to Sprint, which has none.
        _bounds = [m.start() for m in re.finditer(r"action = Action\.\w+", _block)]
        _bounds.append(len(_block))
        _seen = {}
        for _i in range(len(_bounds) - 1):
            _chunk = _block[_bounds[_i] : _bounds[_i + 1]]
            _action = re.match(r"action = Action\.(\w+)", _chunk).group(1)
            _km = re.search(r"keys = \{([^}]*)\}", _chunk)
            if not _km:
                continue
            for _key in re.findall(r"Enum\.(?:KeyCode|UserInputType)\.(\w+)", _km.group(1)):
                if _key in _seen and _seen[_key] != _action:
                    problems.append(
                        f"InputController binds {_key} to both {_seen[_key]!r} and {_action!r} — "
                        f"one of the two is unreachable on whatever device that key belongs to, "
                        f"and nothing warns at runtime"
                    )
                _seen[_key] = _action

        # ── AND THE ABILITY KEYS, WHICH ARE NOT IN THIS TABLE ───────────────
        # InputController keeps the ability hotkeys in a separate ABILITY_KEYS
        # list, indexed by slot and bound only as far as AbilityConfig.MaxSlots.
        # This check could not see them, which is a blind spot in exactly the
        # place it was written for: the list is a second set of literals that a
        # feature can append to, and it is longer than the number of slots that
        # are live.
        #
        # Live keys are a collision now and a problem. Keys past MaxSlots are
        # reserved rather than bound, so they are a NOTE — the walrus SPECIAL is
        # on F, which is ABILITY_KEYS[3] against a MaxSlots of 2. Nothing is
        # wrong today and something will be the day somebody grants a third slot.
        _keys_m = re.search(r"local ABILITY_KEYS = \{([^}]*)\}", _text)
        _slots_m = re.search(
            r"^AbilityConfig\.MaxSlots = (\d+)",
            read(SRC / "shared/Config/AbilityConfig.lua"),
            re.M,
        )
        if _keys_m and _slots_m:
            _ability_keys = re.findall(r"Enum\.KeyCode\.(\w+)", _keys_m.group(1))
            _live = int(_slots_m.group(1))
            for _slot, _key in enumerate(_ability_keys, start=1):
                if _key not in _seen:
                    continue
                if _slot <= _live:
                    problems.append(
                        f"InputController binds {_key} to {_seen[_key]!r} in BINDINGS and to "
                        f"ability slot {_slot} in ABILITY_KEYS — both are live at "
                        f"AbilityConfig.MaxSlots = {_live}, so one of them never fires"
                    )
                else:
                    notes.append(
                        f"InputController binds {_key} to {_seen[_key]!r}, and it is also "
                        f"ABILITY_KEYS[{_slot}] — unbound while AbilityConfig.MaxSlots is "
                        f"{_live}, and a collision the moment somebody raises it to {_slot}"
                    )

        # And the verbs a player cannot finish a round without. A console build
        # that cannot pick a gun up is not a console build.
        _pad = {k for k in _seen if k.startswith("Button") or k.startswith("DPad")}
        # The melee weapon has none of its own: the bumpers go round all three weapons.
        for _need in ("Fire", "Aim", "Reload", "Interact", "Jump", "Crouch", "NextWeapon", "PreviousWeapon", "Shove"):
            _has = any(
                _seen[k] == _need for k in _pad
            )
            if not _has:
                problems.append(
                    f"InputController has no gamepad button bound to {_need!r} — a controller "
                    f"player cannot do it at all. Every essential verb needs a pad key in BINDINGS"
                )


# ── 33. A sound cue that does not exist ─────────────────────────────────────
#
# Every cue is played by NAME through AudioService, and a name with no row in
# AudioConfig is not an error anywhere: the service warns once at startup and
# then stays silent for the life of the server. That is the right behaviour for
# a half-filled bank and the wrong one for a typo, and the two are
# indistinguishable from the output window.
#
# It matters most for exactly the cues you cannot afford to lose. A special's
# vocalisations are the game's early-warning system — the wind-up before a
# charge, the vent that says the damage window is open — and a boss shipped with
# six new cue names and no rows would be a boss with no tells, silently, on
# every machine.
_audio_src = (ROOT / "src/shared/Config/AudioConfig.lua").read_text(encoding="utf-8")
_audio_groups = {}
for _m in re.finditer(r"^AudioConfig\.(\w+)\s*=\s*\{(.*?)^\}", _audio_src, re.S | re.M):
    _g, _body = _m.group(1), _m.group(2)
    _keys = set(re.findall(r"^\t(\w+)\s*=\s*(?:sound|varied|trimmed|instead)\(", _body, re.M))
    _keys |= set(re.findall(r"^\t(\w+)\s*=\s*\{", _body, re.M))
    _audio_groups[_g] = _keys

# Over `code` rather than `sources`: sources blanks string literals, and the cue
# name IS a string literal. Comments are still stripped, so a name mentioned in
# prose is not mistaken for a call.
for _path, _text in code.items():
    if _path.name == "AudioConfig.lua":
        continue
    _refs = [(m.group(1), m.group(2), m.start()) for m in
             re.finditer(r'(?::play|:playAt|playSound)\(\s*"(\w+)"\s*,\s*"(\w+)"', _text)]
    # Specials/Support.playSound takes the key alone and always means Infected.
    _refs += [("Infected", m.group(1), m.start()) for m in
              re.finditer(r'Support\.playSound\(\s*"(\w+)"', _text)]
    for _group, _key, _at in _refs:
        if _group not in _audio_groups or _key in _audio_groups[_group]:
            continue
        problems.append(
            f"{rel(_path)}:{_text[:_at].count(chr(10)) + 1}  plays AudioConfig.{_group}.{_key}, "
            f"which does not exist. AudioService warns once at startup and is then silent "
            f"forever, so this is a cue that never plays and never complains again"
        )


# ── 34. A property the class does not have ──────────────────────────────────
#
# Setting one throws, and in this codebase a throw during a controller's init()
# is caught by the boot runner and reported as one failed service among forty.
# The symptom is not an error anybody chases: it is a layer of the interface
# that silently does not exist, on a screen nobody thought to check.
#
# That is exactly how it happened. A full-screen atmosphere layer set `Active`
# on its ScreenGui — a real property, on GuiObject, which ScreenGui is not — and
# the entire effect would have drawn nothing at all while every test of the code
# around it passed.
#
# Only the small, closed classes are listed. A Frame or a TextLabel has upwards
# of eighty inherited properties and a list of those would be wrong within a
# release; these seven are leaf classes with short, stable surfaces, which is
# what makes an exhaustive list defensible at all.
_UI_PROPS = {
    "ScreenGui": {
        "Enabled", "DisplayOrder", "IgnoreGuiInset", "ResetOnSpawn", "ZIndexBehavior",
        "ClipToDeviceSafeArea", "ScreenInsets", "SafeAreaCompatibility", "OnTopOfCoreBlur",
        "SelectionBehaviorUp", "SelectionBehaviorDown", "SelectionBehaviorLeft",
        "SelectionBehaviorRight", "SelectionGroup", "AutoLocalize", "RootLocalizationTable",
    },
    "UIGradient": {"Color", "Enabled", "Offset", "Rotation", "Transparency"},
    "UIStroke": {"ApplyStrokeMode", "Color", "Enabled", "LineJoinMode", "Thickness", "Transparency"},
    "UIScale": {"Scale"},
    "UIPadding": {"PaddingBottom", "PaddingLeft", "PaddingRight", "PaddingTop"},
    "UICorner": {"CornerRadius"},
    "UIAspectRatioConstraint": {"AspectRatio", "AspectType", "DominantAxis"},
}
# Every Instance has these, whatever it is.
_UI_COMMON = {"Name", "Parent", "Archivable"}

for _path, _text in code.items():
    for _m in re.finditer(r'\b(?:local\s+)?(\w+)\s*=\s*Instance\.new\("(\w+)"\)', _text):
        _var, _cls = _m.group(1), _m.group(2)
        _allowed = _UI_PROPS.get(_cls)
        if not _allowed:
            continue
        # Only up to the point the same name is pointed at a different instance.
        _tail = _text[_m.end():]
        _next = re.search(r"\b" + re.escape(_var) + r"\s*=\s*Instance\.new\(", _tail)
        _region = _tail[: _next.start()] if _next else _tail
        for _pm in re.finditer(r"\b" + re.escape(_var) + r"\.(\w+)\s*=[^=]", _region):
            _prop = _pm.group(1)
            if _prop in _allowed or _prop in _UI_COMMON:
                continue
            problems.append(
                f"{rel(_path)}:{_text[: _m.end() + _pm.start()].count(chr(10)) + 1}  sets "
                f"{_var}.{_prop}, and {_var} is a {_cls}, which has no such property. "
                f"This throws at runtime; inside a controller's init() the boot runner "
                f"swallows it and the whole layer silently does not exist"
            )


# ── 22. A special or boss missing from the tables that make it real ─────────
# The bug this exists for: the Backrooms finale was added with an Enums entry, a
# full InfectedConfig definition and a behaviour module, and was missing from
# three other tables — each of which fails SILENTLY and differently.
#
#   EconomyConfig.KillRewards      -> falls to DefaultKillReward, so the longest
#                                     fight on the map pays the Common rate of 2
#   PlaceholderFactory SHAPES      -> buildRig returns nil, so a kind whose model
#                                     is missing does not grey-box, it does not
#                                     ARRIVE
#   InfectedController blurbs      -> the kill feed has no line against the kill
#
# Every one of those is a thing you find by playing a fifteen-wave round to its
# finale and noticing something absent. Commons are exempt: they are the
# baseline the default reward exists for, and they have their own shape path.
_inf_enum = re.search(r"Enums\.Infected = table\.freeze\(\{(.*?)\n\}\)",
                      read(SRC / "shared/Enums/init.lua"), re.S)
if _inf_enum:
    _kinds = re.findall(r"^\t(\w+) = ", _inf_enum.group(1), re.M)
    _ic = read(SRC / "shared/Config/InfectedConfig.lua")
    _econ = read(SRC / "shared/Config/EconomyConfig.lua")
    _shapes = read(SRC / "server/Assets/PlaceholderFactory.lua")
    _blurbs = read(SRC / "client/UI/InfectedController.lua")

    for _kind in _kinds:
        if _kind == "Common":
            continue
        # Only kinds that actually have a definition — an enum entry with no
        # InfectedConfig row is a different problem and check 1 owns it.
        _block = re.search(r"\[Enums\.Infected\.%s\] = \{(.*?)\n\t\}," % _kind, _ic, re.S)
        if not _block:
            continue
        _boss = re.search(r"^\s*isBoss = true", _block.group(1), re.M) is not None
        _ref = "Enums.Infected." + _kind + "]"

        if _boss and _ref not in _econ:
            problems.append(
                f"InfectedConfig has boss {_kind!r} and EconomyConfig.KillRewards does not — "
                f"it would pay DefaultKillReward, the Common rate, for the longest fight "
                f"in the round"
            )
        if _ref not in _shapes:
            problems.append(
                f"InfectedConfig has {_kind!r} and PlaceholderFactory's SHAPES does not — "
                f"buildRig returns nil without one, so a round whose supplied model is "
                f"missing or misnamed does not grey-box it, it never spawns it at all"
            )
        if _ref not in _blurbs:
            problems.append(
                f"InfectedConfig has {_kind!r} and InfectedController's blurbs do not — "
                f"the kill feed reads that table, so killing one draws a line with no "
                f"text against it"
            )


# ── 23. The melee ladder: duplicate niches, and paying past the economy ─────
# `penetration` on a melee is not armour piercing — MeleeService reads it as how
# many bodies one arc goes through, and since every one of those bodies is a dead
# Common, it IS the weapon's crowd throughput. Together with damage x rate it is
# what separates the melee roster from a list of things that all one-shot a
# Common, so two SHOP melees sharing a penetration value means two prices buying
# the same swing. That is how the Fire Axe and the Machete were both found
# sitting on 3.
#
# passOnly melee are exempt from that rule and get a stricter one. A Robux
# weapon is meant to sit BESIDE something in the Dollars roster, which means
# sharing a niche is the point — the Classic Sword deliberately shares the
# Knife's single-target arc. What it must never do is top the roster, because
# then a hundred Robux has bought past an economy the whole round loop is built
# to make you earn.
#
# Also checked: every melee must still one-shot the toughest Common tier. A
# melee that has to swing twice at a Common is not a melee, and the tier
# multipliers in InfectedConfig move independently of WeaponConfig's damage.
_wc = read(SRC / "shared/Config/WeaponConfig.lua")
_ic23 = read(SRC / "shared/Config/InfectedConfig.lua")
_common_hp = re.search(r"\[Enums\.Infected\.Common\] = \{.*?\n\t\thealth = (\d+),", _ic23, re.S)
_tier_mults = [float(x) for x in re.findall(r"^\t\t\thealth = ([\d.]+),", _ic23, re.M)]
_TOUGHEST_COMMON = (
    int(_common_hp.group(1)) * max(_tier_mults + [1.0]) if _common_hp else 0
)

_shop_pen: dict[int, list[str]] = {}
_shop_dps: dict[str, float] = {}
_paid_dps: dict[str, float] = {}
for _m in re.finditer(r"\[Enums\.Weapon\.(\w+)\] = \{(.*?)\n\t\},", _wc, re.S):
    _wid, _body = _m.group(1), _m.group(2)
    if not re.search(r'^\t\tclass = "Melee",', _body, re.M):
        continue
    _paid = re.search(r"^\t\tpassOnly = true,", _body, re.M) is not None
    _dmg = re.search(r"^\t\tdamage = (\d+),", _body, re.M)
    _rpm = re.search(r"^\t\trpm = (\d+),", _body, re.M)
    _pen = re.search(r"^\t\tpenetration = (\d+),", _body, re.M)

    if _dmg and int(_dmg.group(1)) < _TOUGHEST_COMMON:
        problems.append(
            f"WeaponConfig melee {_wid!r} does {_dmg.group(1)} damage and the toughest "
            f"Common tier has {_TOUGHEST_COMMON:g} health — melee's whole identity is "
            f"that a swing which lands is a body on the floor, and this one needs two"
        )
    if _pen and not _paid:
        _shop_pen.setdefault(int(_pen.group(1)), []).append(_wid)
    if _dmg and _rpm:
        (_paid_dps if _paid else _shop_dps)[_wid] = int(_dmg.group(1)) * int(_rpm.group(1)) / 60

for _pen, _ids in sorted(_shop_pen.items()):
    if len(_ids) > 1:
        problems.append(
            f"WeaponConfig melee {' and '.join(sorted(_ids))} all sit on penetration "
            f"{_pen} — that number is bodies-per-arc, so it is the only thing telling "
            f"these weapons apart, and two of them sharing it means two Dollars prices "
            f"buying the same swing"
        )

# Free weapons are not part of "the economy" a paid weapon must not buy past —
# beating the starting knife is the entire reason anything is on the shelf.
_earned = {
    _wid: _dps for _wid, _dps in _shop_dps.items()
    if re.search(r"id = Enums\.Weapon\.%s, category = \"MELEE\", price = 0" % _wid,
                 read(SRC / "shared/Config/EconomyConfig.lua")) is None
}
if _earned and _paid_dps:
    _best = max(_earned.values())
    for _wid, _dps in sorted(_paid_dps.items()):
        if _dps > _best:
            _top = max(_earned, key=lambda k: _earned[k])
            problems.append(
                f"WeaponConfig melee {_wid!r} is passOnly and does {_dps:.0f} single-target "
                f"damage per second, above every melee on the Dollars shelf (best is "
                f"{_top} at {_best:.0f}) — a Robux weapon is meant to sit beside the "
                f"roster, and this one is on top of it"
            )

# ── 35. A clue that asks for a value its template never rolls ───────────────
# PuzzleConfig.fill is deliberately dumb: it swaps `{key}` for the value the
# template supplied and leaves anything it does not recognise exactly as
# written. That is the right failure mode — a typo shows up on the prop as
# `{squd}` rather than as a crash in front of a player — and it is only the
# right failure mode if somebody is looking. Nobody is: the round arms, the
# document prints, and the one field the puzzle is carried by reads as a piece
# of punctuation until a tester happens to walk past that exact prop.
#
# So the pairing is checked here instead. Every placeholder in every clue's
# `texts` has to be a key the definition's own template actually writes —
# either into the table `generate` returns, or into `filled` inside `surfaces`,
# or from a list of names the template indexes by (FuseSequence hands each
# document only the position it owns, and those names live in a frozen list).
_pz = read(SRC / "shared/Config/PuzzleConfig.lua")
_pz_end = _pz.index("PuzzleConfig.Puzzles = table.freeze")
_pz_ids = [(m.start(), m.group(1)) for m in re.finditer(r'id = "(\w+)"', _pz) if m.start() < _pz_end]

for _n, (_at, _pid) in enumerate(_pz_ids):
    _stop = _pz_ids[_n + 1][0] if _n + 1 < len(_pz_ids) else _pz_end
    _block = _pz[_at:_stop]
    _tname = re.search(r'template = "(\w+)"', _block)
    if not _tname:
        # The generator kind has no template and no documents; nothing to pair.
        continue

    _used = set()
    for _m in re.finditer(r"texts = table\.freeze\(\{(.*?)\}\),", _block, re.S):
        _used |= set(re.findall(r"\{(\w+)\}", _m.group(1)))
    if not _used:
        continue

    _tpath = SRC / ("server/Level/Puzzles/%s.lua" % _tname.group(1))
    if not _tpath.exists():
        problems.append(
            f"puzzle {_pid!r} names the template {_tname.group(1)!r}, and there is no "
            f"Server/Level/Puzzles module by that name — the round will refuse to arm"
        )
        continue

    _tsrc = read(_tpath)
    # What `generate` returns, what `surfaces` fills in by name, and any frozen
    # list of key names the template indexes `filled` by.
    _supplied = set(re.findall(r"^\t\t(\w+) = ", _tsrc, re.M))
    _supplied |= set(re.findall(r"filled\.(\w+)\s*=", _tsrc))
    for _lit in re.finditer(r"local [A-Z_]+ = table\.freeze\(\{(.*?)\}\)", _tsrc, re.S):
        _supplied |= set(re.findall(r'"(\w+)"', _lit.group(1)))

    for _key in sorted(_used - _supplied):
        problems.append(
            f"puzzle {_pid!r} prints {{{_key}}} on a clue and {_tname.group(1)} never supplies "
            f"it — PuzzleConfig.fill leaves an unknown placeholder exactly as written, so that "
            f"document goes into the world with {{{_key}}} where the answer should be"
        )

# ── 36. A cross-controller call to a method nobody wrote ────────────────────
# The bug this exists for: three of them, found in one sweep, all invisible.
#
# Every UI controller carries the same tiny helper — find the controller by
# name, check the method is a function, call it — and the check is there for
# ORDERING, because a panel can be built before the controller it talks to has
# registered. What it also does, silently, is swallow a method that was never
# written at all. GeneratorController asked InputController to `setSuppressed`,
# which does not exist, so opening a generator's mini-puzzle left the player
# free to walk, shoot and be shot at through a full-screen panel. CodesController
# and LeaderboardController asked the same of MainMenuController, so their
# suppression was a no-op too.
#
# Nothing errored, nothing warned, and every one of them had been shipped.
_ctrl_src = {}
for _p in files:
    if "client" in _p.parts:
        _ctrl_src[_p.stem] = read(_p)

for _p in files:
    if "client" not in _p.parts:
        continue
    _here = read(_p)
    for _m in re.finditer(r'callController\(\s*"([A-Za-z_]+)"\s*,\s*"([A-Za-z_]+)"', _here):
        _target, _method = _m.group(1), _m.group(2)
        _src = _ctrl_src.get(_target)
        if _src is None:
            problems.append(
                f"{_p.name} calls {_target}:{_method}() and there is no {_target}.lua under "
                f"src/client — callController is silent when a name does not resolve, so this "
                f"call has never done anything"
            )
            continue
        if re.search(r"function %s[:.]%s\b" % (re.escape(_target), re.escape(_method)), _src) is None:
            problems.append(
                f"{_p.name} calls {_target}:{_method}() and {_target}.lua defines no such "
                f"method — the typeof guard in callController exists for ORDERING and cannot "
                f"tell a controller that is not registered yet from a method that was never "
                f"written, so this call silently does nothing"
            )

# ── 37. A modal that never asks how big the screen is ───────────────────────
# The bug this exists for: the keypad and the generator panel, the only two
# modals in the game a player opens WHILE PLAYING, were the only two that set a
# fixed size and never clamped it. 460x520 and 500x440 — 576 and 496 once the
# touch row is added — against a phone held sideways, which is about 390 real
# pixels tall and therefore 520 reference pixels, because the scale factor
# floors at 0.75. Both went off the top and the bottom of the screen, taking
# the header and the CLOSE with them.
#
# Every other modal in that folder already worked it out: real pixels over the
# scale factor is the reference viewport, and the panel is min(want, that minus
# margins). So the rule is simply that a file which builds one of these panels
# has to have asked the question, of the camera or of SafeArea.usable, which
# answers it for a screen that has never been drawn as well.
_modal_ok = ("ScaleLayer.getFactor", "ViewportSize")
for _p in files:
    if "client" not in _p.parts or _p.stem == "Widgets":
        continue
    _src = read(_p)
    if "Widgets.panel(" not in _src:
        continue
    if "SafeArea.usable(" not in _src and not all(_needle in _src for _needle in _modal_ok):
        problems.append(
            f"{_p.name} builds a Widgets.panel and never measures the viewport — a modal "
            f"that sets a fixed size draws off the top and the bottom of any screen shorter "
            f"than it, and the scale factor floors at 0.75 so a phone held sideways is only "
            f"about 520 reference pixels tall. Clamp it the way every other panel does: "
            f"camera.ViewportSize / ScaleLayer.getFactor(), minus the screen margins"
        )

# ── 38. A puzzle definition missing the block its kind needs ────────────────
# Every arming function in PuzzleService opens the same way: check the fields
# this kind requires, warn by name, and turn the objective off for the round.
# That is the right runtime behaviour — a map with a half-built puzzle should
# still be playable — and it means the failure is a line in the server log on a
# map somebody has to actually load to see.
#
# Which is the worst place for it, because these are the objectives nobody plays
# every session. A definition that lost its gate block during an edit is a loot
# room that never opens, on one map, discovered by a tester rather than by the
# build. The kinds and their required fields are a fixed, short list; there is
# no reason for it to be checked only at three in the morning on Crossroads.
_pz = read(SRC / "shared/Config/PuzzleConfig.lua")
_pz_end = _pz.index("PuzzleConfig.Puzzles = table.freeze")
_pz_ids = [(m.start(), m.group(1)) for m in re.finditer(r'id = "(\w+)"', _pz) if m.start() < _pz_end]

# Field lists mirror the guard at the top of each arm* function, not a wish.
_KIND_NEEDS = {
    "Investigation": ("template", "digits", "keypad", "door", "clues",
                      "attemptCooldown", "lockoutAfter", "lockoutSeconds"),
    "Generators": ("generators", "gate"),
    "Fuses": ("template", "fuses", "gate", "clues"),
    "Beacons": ("beacons", "gate"),
}

for _n, (_at, _pid) in enumerate(_pz_ids):
    _stop = _pz_ids[_n + 1][0] if _n + 1 < len(_pz_ids) else _pz_end
    _block = _pz[_at:_stop]

    _kind = re.search(r"kind = PuzzleConfig\.Kind\.(\w+)", _block)
    _kind = _kind.group(1) if _kind else "Investigation"
    _needs = _KIND_NEEDS.get(_kind)
    if _needs is None:
        problems.append(
            f"puzzle {_pid!r} is kind {_kind!r}, which audit.py has no field list for — add it "
            f"to _KIND_NEEDS beside the guard in the matching arm* function"
        )
        continue

    for _field in _needs + ("reward",):
        if re.search(r"^\t\t%s = " % re.escape(_field), _block, re.M) is None:
            problems.append(
                f"puzzle {_pid!r} is kind {_kind!r} and has no {_field!r} block — PuzzleService "
                f"warns and turns the objective off for the round, which means a loot room that "
                f"never opens on one map and a line in a log nobody is reading"
            )

    # The keypad kinds carry one more relationship: a pad that wants four digits
    # from three documents is a pad nobody in the world can satisfy.
    _digits = re.search(r"^\t\tdigits = (\d+),", _block, re.M)
    if _digits and "clues = table.freeze" in _block:
        _clues = len(re.findall(r"^\t\t\t\t\torder = \d+,", _block, re.M))
        if _clues and _clues != int(_digits.group(1)):
            problems.append(
                f"puzzle {_pid!r} has {_clues} clue(s) against a {_digits.group(1)}-digit code — "
                f"armInvestigation refuses to arm on exactly this mismatch"
            )

# ── 38. An entitlement gate reading the stored set instead of the held one ──
#
# ProfileService keeps two tables of things a player was GRANTED — profile.owned
# for weapons, profile.abilities for abilities — and neither is the whole answer
# to "do they hold this". A pass is asked of Roblox, a code writes a third table,
# and the game's owner holds everything without any of them. unlockedSet and
# abilitySet are where those roads merge, and every gate has to read one of them.
#
# For a year the two halves were not symmetrical. Weapons went through
# unlockedSet/editableSet everywhere; abilities were gated on profile.abilities
# directly — which is the same table for everybody except an owner, so it was
# correct until the day it wasn't. The owner grant landed, the loadout picker
# drew BECOME WALRUS live because the payload is built from abilitySet, and
# setLoadout dropped it on the way back in because that path read the stored
# table. The row worked, the click did nothing, and nothing anywhere said why.
#
# Both sanitisers take (loadout, owned, abilitiesOwned). Every call in this file
# must pass a merged set or an explicit nil for each — nil meaning "shape only,
# ownership is checked at the point of use", which deserialise deliberately does.
_ps = read(SRC / "server/Economy/ProfileService.lua")
_MERGED = ("nil", "unlockedSet(", "editableSet(", "abilitySet(")

for _m in re.finditer(r"LoadoutConfig\.sanitise(?:All)?\(", _ps):
    # Walk the call's parens so a wrapped argument list reads the same as one line.
    _i, _depth, _args, _cur = _m.end(), 1, [], ""
    while _i < len(_ps) and _depth > 0:
        _c = _ps[_i]
        if _c in "([{":
            _depth += 1
        elif _c in ")]}":
            _depth -= 1
            if _depth == 0:
                break
        if _c == "," and _depth == 1:
            _args.append(_cur)
            _cur = ""
        else:
            _cur += _c
        _i += 1
    _args.append(_cur)
    _args = [" ".join(a.split()) for a in _args]
    _line = _ps[:_m.start()].count("\n") + 1

    for _n, _what in ((1, "weapon"), (2, "ability")):
        if _n >= len(_args):
            continue
        _arg = _args[_n]
        if not any(_arg.startswith(_ok) for _ok in _MERGED):
            problems.append(
                f"ProfileService.lua:{_line} sanitises the {_what} half against {_arg!r} — "
                f"that is a stored grant table, not what the player holds. Pass "
                f"{'unlockedSet/editableSet' if _n == 1 else 'abilitySet'}(player, profile), or "
                f"an explicit nil to check ownership at the point of use"
            )

# And the one gate that is not a sanitise call: setAbilitySlot's early refusal.
# To "\nend" at column zero, not the first "\n\tend" — the nested one closes the
# profile-missing guard two lines ABOVE the gate this is here to read.
_gate = re.search(r"function ProfileService:setAbilitySlot.*?\nend$", _ps, re.S | re.M)
if _gate and "profile.abilities[id]" in _gate.group(0):
    problems.append(
        "ProfileService:setAbilitySlot refuses on profile.abilities[id] — the stored grant "
        "table, which does not include what an owner holds. Read abilitySet(player, profile)"
    )


# ── 39. A part welded to something, still anchored ──────────────────────────
#
# Anchored outranks every constraint attached to a part. A WeldConstraint onto
# an anchored part is not a weld that loses an argument with physics — it is a
# weld that does nothing at all, silently, with no warning and no error.
#
# This cost BECOME WALRUS an entire release. `dress` set Massless, CanCollide,
# CanQuery, CanTouch and the CollisionGroup on every part of the supplied model,
# welded each one to the character root, and never unanchored them. A model
# built in Studio — where anchoring everything is the default habit — was
# therefore nailed to the spot it was cloned at. The player walked away and left
# the walrus standing in an empty corridor.
#
# It survived testing because the player who becomes the walrus is in first
# person and cannot see their own body. Only other people could see it, and only
# by looking. The same omission was sitting in both of ProjectileService's
# dressing loops, unfound.
#
# The pattern is narrow on purpose: a loop over GetDescendants that builds a
# WeldConstraint is adopting somebody else's model, which is exactly when the
# parts are not yours and their Anchored state is not yours to assume.
#
# Two things this gets right that the first version did not. The loop body is
# bounded by INDENTATION — walk to the `end` at the for's own depth — rather
# than by the first `end` at any depth, which stopped at a nested if and would
# have missed a weld in a later branch. And comments are stripped before the
# body is read, because the first version was satisfied by the word "Anchored"
# appearing in a comment ABOUT the missing line. It passed on code that had the
# bug, which is the one failure mode a check like this must not have.
_COMMENT_BLOCK = re.compile(r"--\[\[.*?\]\]", re.S)
_COMMENT_LINE = re.compile(r"--[^\n]*")
_ANCHOR_SET = re.compile(r"\.Anchored\s*=\s*false\b")


def _loop_body(lines, start: int) -> str:
    """From the `for` at lines[start] to the `end` at its own indentation."""
    depth = len(lines[start]) - len(lines[start].lstrip("\t"))
    out = []
    for index in range(start + 1, len(lines)):
        line = lines[index]
        if line.strip() and len(line) - len(line.lstrip("\t")) <= depth:
            if line.strip() == "end" or line.strip().startswith("end"):
                break
        out.append(line)
    return "\n".join(out)


# RAW text, not `sources`. strip_comments blanks string LITERALS as well as
# comments -- deliberately, so a warn() mentioning "spawn(" is not read as a
# call -- which erases the very literal this check looks for. Reading `sources`
# here meant `"WeldConstraint" not in body` was true of every file in the game
# and the check could not fire at all. Found by putting the walrus bug back and
# watching nothing happen; a check that cannot fail is not a check.
for _path in files:
    _text = read(_path)
    _lines = _text.split("\n")
    for _index, _line in enumerate(_lines):
        if "GetDescendants()" not in _line or not re.search(r"^\t*for\s", _line):
            continue
        _body = _loop_body(_lines, _index)
        _body = _COMMENT_LINE.sub("", _COMMENT_BLOCK.sub("", _body))
        # CREATING a weld, not mentioning one. ViewmodelArms walks its
        # descendants to DESTROY every WeldConstraint it finds and then anchors
        # the part on purpose, which the bare literal read as the bug it is the
        # opposite of. Instance.new is the thing that means "I am adopting this".
        if 'Instance.new("WeldConstraint")' not in _body and 'Instance.new("Weld")' not in _body:
            continue
        if _ANCHOR_SET.search(_body):
            continue
        problems.append(
            f"{_path.name}:{_index + 1} welds parts of a model it did not build without setting "
            f"Anchored = false — an anchored part ignores its weld completely, so the model "
            f"stays where it was cloned while the thing it was welded to moves away"
        )


# ── 40. The service record: titles nobody can mistake, on rungs that exist ───
#
# The bug this exists for has not happened yet, and its shape is known. An
# earned title is worn in the callsign slot, the very string a pass callsign is
# stored in, and ProfileService decides which of the two an id is by asking the
# pass FIRST (rewardTier) and RecordConfig only when the pass says no. So a
# title whose id is also a pass id is not a title at all: the server lets
# anybody who bought that tier wear it, the counter meant to earn it is never
# read — and ServiceTag, which resolves titles first, draws it with the earned
# mark on every one of them. Nothing errors anywhere. A label that repeats a
# pass label, a grade or a debrief badge word is the same confusion on the
# screen: "◆ TEAM MEDIC" beside the TEAM MEDIC badge a debrief just stamped
# reads as one thing when it is two. The pass's own labels are held to the
# badges the same way. That one did happen: its first callsign and the badge for
# a round with nothing special in it were both SURVIVOR, on one row.
#
# The lengths are budgets other files spend. The id is saved in the profile's
# callsign slot, so its length is bytes in every save that wears it; eleven is
# the budget the progression build set, against the pass track's ten. The
# label is drawn after the mark in AwardController's "NEW TITLE · ◆ <LABEL>",
# which has thirty characters while the LEVEL chip is on the card; fourteen
# (GUARDIAN ANGEL) leaves that line two spare.
#
# The rest is the arithmetic RecordConfig and its readers lean on, all of it
# silent when wrong:
#   * a title's `at` must be a rung of its own stat's ladder, and no two titles
#     may share one — titleEarned reads the counter, but the feats and the
#     record view find a title BY ITS RUNG (titleAt, first match), so an
#     off-ladder or second title is earned and never announced;
#   * every ladder stat must be a LeaderboardConfig.blankLifetime key, or one of
#     RecordConfig.Mastery's counts, which recordOf adds up from the kills by
#     weapon — a ladder on a counter nobody keeps reads 0 for everybody, forever;
#   * a Mastery count is never also a saved counter — recordOf starts each one at
#     0, so the saved number would be drawn as nothing — and its key is a class
#     some gun in WeaponConfig has, or nothing ever adds to it;
#   * every campaign's counter and every personal best is a saved counter, for
#     the reason a ladder's is;
#   * rungs strictly ascending — reached() and nextRung() walk them in order;
#   * Significance names every ladder exactly once, and LiveStats names only
#     ladders — crossed() ranks by the one, the pending marks walk the other;
#   * grades start at level 1 and ascend — gradeFor takes the LAST band at or
#     below a level, so a band out of order swallows the ones after it;
#   * every grade has a UITheme.ServiceTag.Grades style with a `text` colour —
#     ServiceTag indexes the style by grade id on every chip it draws.
#
# Every table this reads is found by name. One that has moved is a problem, not
# a pass: a check that cannot find what it compares against is not checking.
_RECORD_PATH = SRC / "shared/Config/RecordConfig.lua"
_TITLE_ID_MAX = 11
_TITLE_LABEL_MAX = 14


def _balanced40(text: str, open_at: int):
    """The { ... } opening at text[open_at], braces inside strings ignored."""
    depth, i, n = 0, open_at, len(text)
    while i < n:
        c = text[i]
        if c in "\"'":
            j = i + 1
            while j < n and text[j] != c:
                j += 2 if text[j] == "\\" else 1
            i = j + 1
            continue
        if c == "{":
            depth += 1
        elif c == "}":
            depth -= 1
            if depth == 0:
                return text[open_at : i + 1]
        i += 1
    return None


def _table40(text: str, marker: str):
    """(body, offset) of the table assigned after `marker`, or (None, -1). Anchored
    on the `=`, because `local PASS_TRACK: { PassTier } = ...` opens a brace in
    its type annotation before the table itself begins."""
    at = text.find(marker)
    if at < 0:
        return None, -1
    equals = text.find("=", at + len(marker) - 1)
    brace = text.find("{", equals) if equals >= 0 else -1
    if brace < 0:
        return None, -1
    body = _balanced40(text, brace)
    return (body, brace) if body else (None, -1)


def _rows40(body: str, key: str):
    """Split a table of rows at each `key = "..."`: [(value, start, chunk)]."""
    starts = list(re.finditer(r'\b%s = "([^"]*)"' % key, body))
    out = []
    for n, m in enumerate(starts):
        end = starts[n + 1].start() if n + 1 < len(starts) else len(body)
        out.append((m.group(1), m.start(), body[m.start() : end]))
    return out


def _numbers40(text: str):
    return [int(x.replace("_", "")) for x in re.findall(r"\d[\d_]*", text)]


if _RECORD_PATH in code:
    _rc = code[_RECORD_PATH]
    _rc_rel = rel(_RECORD_PATH)

    def _missing40(what: str, why: str):
        problems.append(
            f"audit.py check 40 cannot find {what} — {why}. Point the check at wherever it "
            f"lives now; a check that cannot find what it compares against passes everything"
        )

    # ── what the record is compared against ──
    _pc_text = code.get(SRC / "shared/Config/ProgressionConfig.lua", "")
    _pass_body, _pass_at = _table40(_pc_text, "local PASS_TRACK")
    _pass_ids, _pass_labels = set(), set()
    if _pass_body:
        _pass_ids = set(re.findall(r'\bid = "([^"]*)"', _pass_body))
        _pass_labels = set(re.findall(r'\blabel = "([^"]*)"', _pass_body))
    else:
        _missing40("ProgressionConfig's PASS_TRACK", "title ids and labels cannot be checked against the pass")

    _rr_text = code.get(SRC / "client/UI/ResultsReveal.lua", "")
    _rules_body, _ = _table40(_rr_text, "local RULES")
    _badge_words = set()
    if _rules_body:
        _badge_words = set(re.findall(r'\btitle = "([^"]+)"', _rules_body))
        # The two fallbacks (MADE IT, FELL FIGHTING) are constants badgesFor hands out.
        _hands_out = re.search(r"function ResultsReveal\.badgesFor\b.*?\nend\b", _rr_text, re.S)
        if _hands_out:
            for _const, _word in re.findall(r'^local ([A-Z][A-Z0-9_]*) = "([^"]+)"$', _rr_text, re.M):
                if re.search(r"\b%s\b" % _const, _hands_out.group(0)):
                    _badge_words.add(_word)
        for _tier in re.finditer(r'\blabel = "([^"]*)"', _pass_body or ""):
            for _word in sorted(_badge_words):
                # The poster takes the callsign off a row stamped with the same word (sayOnce).
                if re.search(r"\bsayOnce\(row\.name, title\)", _rr_text):
                    continue
                if re.search(r"(?<![A-Z])%s(?![A-Z])" % re.escape(_word), _tier.group(1)):
                    problems.append(
                        f"{rel(SRC / 'shared/Config/ProgressionConfig.lua')}:{lineno(_pc_text, _pass_at + _tier.start())}  "
                        f"the pass's {_tier.group(1)!r} carries the debrief badge {_word!r} — somebody "
                        f"wearing it can have the same word twice on their row of the poster"
                    )
    else:
        _missing40("ResultsReveal's badge RULES", "title labels cannot be checked against the debrief's words")

    # The row the function returns: `return {` has no `=` to anchor on.
    _lb_text = code.get(SRC / "shared/Config/LeaderboardConfig.lua", "")
    _lb_fn = _lb_text.find("function LeaderboardConfig.blankLifetime")
    _lb_ret = _lb_text.find("return", _lb_fn) if _lb_fn >= 0 else -1
    _lb_brace = _lb_text.find("{", _lb_ret) if _lb_ret >= 0 else -1
    _blank_body = _balanced40(_lb_text, _lb_brace) if _lb_brace >= 0 else None
    _blank = set(re.findall(r"^\s*(\w+)\s*=", _blank_body, re.M)) if _blank_body else set()
    if not _blank:
        _missing40("LeaderboardConfig.blankLifetime's keys", "no ladder can be checked against a counter")

    _ut_text = code.get(SRC / "shared/Config/UITheme.lua", "")
    _st_body, _ = _table40(_ut_text, "UITheme.ServiceTag =")
    _styles = {}
    if _st_body:
        _gs_body, _ = _table40(_st_body, "Grades =")
        for _m in re.finditer(r"^\t\t(\w+) = table\.freeze\(\{", _gs_body or "", re.M):
            _styles[_m.group(1)] = _balanced40(_gs_body, _m.end() - 1) or ""
    if not _styles:
        _missing40("UITheme.ServiceTag.Grades", "no grade can be checked for a chip style")

    # ── what is counted by weapon and by campaign, and the bests ──
    _wc_text = code.get(SRC / "shared/Config/WeaponConfig.lua", "")
    _classes = set(re.findall(r'\bclass = "([^"]+)"', _wc_text))
    if not _classes:
        _missing40("WeaponConfig's classes", "no mastery can be checked against a gun")
    _ma_body, _ma_at = _table40(_rc, "RecordConfig.Mastery =")
    _mastery = dict(re.findall(r'\b(\w+) = "(\w+)"', _ma_body or ""))
    if not _mastery:
        _missing40("RecordConfig.Mastery", "its ladders cannot be told from counters nobody keeps")
    for _class, _stat in _mastery.items():
        _line = lineno(_rc, _ma_at)
        if _classes and _class not in _classes:
            problems.append(
                f"{_rc_rel}:{_line}  RecordConfig.Mastery has a row for {_class!r}, which is no "
                f"WeaponConfig class — no kill ever adds to {_stat!r}"
            )
        if _stat in _blank:
            problems.append(
                f"{_rc_rel}:{_line}  RecordConfig.Mastery counts {_stat!r}, which is also a "
                f"LeaderboardConfig.blankLifetime key — recordOf writes the count over the saved number"
            )
    _ca_body, _ca_at = _table40(_rc, "RecordConfig.Campaigns =")
    _campaigns = dict(re.findall(r'\b(\w+) = "(\w+)"', _ca_body or ""))
    if not _campaigns:
        _missing40("RecordConfig.Campaigns", "no campaign's counter can be checked")
    _be_body, _be_at = _table40(_rc, "RecordConfig.Bests =")
    _bests = [_stat for _stat, _, _ in _rows40(_be_body or "", "stat")]
    if not _bests:
        _missing40("RecordConfig.Bests", "no personal best can be checked")
    for _what, _stats, _at40 in (
        ("Campaigns", _campaigns.values(), _ca_at),
        ("Bests", _bests, _be_at),
    ):
        for _stat in _stats:
            if _blank and _stat not in _blank:
                problems.append(
                    f"{_rc_rel}:{lineno(_rc, _at40)}  RecordConfig.{_what} names {_stat!r}, which is not "
                    f"a LeaderboardConfig.blankLifetime key — it is never saved, so it reads 0 forever"
                )

    # ── the record itself ──
    _ladders = {}  # stat -> (rungs, line)
    _lad_body, _lad_at = _table40(_rc, "RecordConfig.Ladders =")
    if not _lad_body:
        _missing40("RecordConfig.Ladders", "no mark or title can be checked")
    for _stat, _start, _chunk in _rows40(_lad_body or "", "stat"):
        _line = lineno(_rc, _lad_at + _start)
        _rm = re.search(r"\brungs = (?:table\.freeze\()?\{([^}]*)\}", _chunk)
        _rungs = _numbers40(_rm.group(1)) if _rm else []
        if _stat in _ladders:
            problems.append(
                f"{_rc_rel}:{_line}  RecordConfig has two ladders on {_stat!r} — reached() and "
                f"nextRung() find the first by stat, so the second's marks are counted in total() "
                f"and can never be reached"
            )
        _ladders.setdefault(_stat, (_rungs, _line))
        if _blank and _stat not in _blank and _stat not in _mastery.values():
            problems.append(
                f"{_rc_rel}:{_line}  RecordConfig ladder {_stat!r} is neither a "
                f"LeaderboardConfig.blankLifetime key nor one of RecordConfig.Mastery's counts — "
                f"nothing counts it, so every player reads 0 on it forever and its marks cannot be earned"
            )
        if not _rungs:
            problems.append(f"{_rc_rel}:{_line}  RecordConfig ladder {_stat!r} has no rungs audit.py can read")
        elif any(b <= a for a, b in zip(_rungs, _rungs[1:])):
            problems.append(
                f"{_rc_rel}:{_line}  RecordConfig ladder {_stat!r} rungs {_rungs} are not strictly "
                f"ascending — reached() and nextRung() walk them in order, so the bar and the "
                f"next-rung line go wrong past the first one out of place"
            )

    for _name in ("Significance", "LiveStats"):
        _list_body, _list_at = _table40(_rc, f"RecordConfig.{_name} =")
        if not _list_body:
            _missing40(f"RecordConfig.{_name}", "its stats cannot be checked against the ladders")
            continue
        _stats = re.findall(r'"(\w+)"', _list_body)
        _line = lineno(_rc, _list_at)
        for _stat in sorted(set(_stats)):
            if _ladders and _stat not in _ladders:
                problems.append(f"{_rc_rel}:{_line}  RecordConfig.{_name} names {_stat!r}, which has no ladder")
        if _name == "Significance":
            for _stat in sorted(set(_stats)):
                if _stats.count(_stat) > 1:
                    problems.append(f"{_rc_rel}:{_line}  RecordConfig.Significance names {_stat!r} twice")
            for _stat in sorted(set(_ladders) - set(_stats)):
                problems.append(
                    f"{_rc_rel}:{_line}  RecordConfig.Significance leaves out {_stat!r} — crossed() "
                    f"sorts it after everything, so a round's one named mark is never that ladder's"
                )

    _grade_labels = set()
    _gr_body, _gr_at = _table40(_rc, "RecordConfig.Grades =")
    if not _gr_body:
        _missing40("RecordConfig.Grades", "no grade can be checked")
    _previous_from = 0
    for _gid, _start, _chunk in _rows40(_gr_body or "", "id"):
        _line = lineno(_rc, _gr_at + _start)
        _lm = re.search(r'\blabel = "([^"]*)"', _chunk)
        if _lm:
            _grade_labels.add(_lm.group(1))
        _fm = re.search(r"\bfrom = (\d[\d_]*)", _chunk)
        _from = _numbers40(_fm.group(1))[0] if _fm else None
        if _from is None or _from <= _previous_from or (_previous_from == 0 and _from != 1):
            problems.append(
                f"{_rc_rel}:{_line}  RecordConfig grade {_gid!r} starts at {_from} after "
                f"{_previous_from} — grades must start at level 1 and ascend, because gradeFor takes "
                f"the last band at or below a level"
            )
        _previous_from = _from if _from is not None else _previous_from
        _style = _styles.get(_gid)
        if _styles and _style is None:
            problems.append(
                f"{_rc_rel}:{_line}  RecordConfig grade {_gid!r} has no UITheme.ServiceTag.Grades "
                f"style — every chip at that grade draws in ServiceTag's fallback instead of its own"
            )
        elif _style is not None and re.search(r"\btext\s*=", _style) is None:
            problems.append(
                f"src/shared/Config/UITheme.lua  UITheme.ServiceTag.Grades.{_gid} has no `text` — "
                f"ServiceTag colours every chip's figure from it"
            )

    _ti_body, _ti_at = _table40(_rc, "RecordConfig.Titles =")
    if not _ti_body:
        _missing40("RecordConfig.Titles", "no title can be checked")
    _seen_ids, _seen_labels, _seen_rungs = {}, {}, {}
    for _tid, _start, _chunk in _rows40(_ti_body or "", "id"):
        _line = lineno(_rc, _ti_at + _start)
        _lm = re.search(r'\blabel = "([^"]*)"', _chunk)
        _sm = re.search(r'\bstat = "(\w+)"', _chunk)
        _am = re.search(r"\bat = (\d[\d_]*)", _chunk)
        _label = _lm.group(1) if _lm else ""
        _stat = _sm.group(1) if _sm else ""
        _at = _numbers40(_am.group(1))[0] if _am else None

        if _tid == "":
            problems.append(
                f"{_rc_rel}:{_line}  a RecordConfig title has an empty id — getTitle reads an "
                f"empty id as no title, so it can never be worn"
            )
        if _tid in _seen_ids:
            problems.append(
                f"{_rc_rel}:{_line}  RecordConfig title id {_tid!r} is used twice (line "
                f"{_seen_ids[_tid]}) — getTitle answers with the last row, so the first is never "
                f"the one worn, checked or announced"
            )
        _seen_ids.setdefault(_tid, _line)
        if len(_tid) > _TITLE_ID_MAX:
            problems.append(
                f"{_rc_rel}:{_line}  RecordConfig title id {_tid!r} is {len(_tid)} characters; the "
                f"budget is {_TITLE_ID_MAX} — it is saved in the callsign slot of every profile that wears it"
            )
        if _tid in _pass_ids:
            problems.append(
                f"{_rc_rel}:{_line}  RecordConfig title id {_tid!r} is a pass id — ProfileService asks "
                f"the pass first, so anybody who bought that tier can wear it, nobody earns it, and "
                f"ServiceTag draws it with the earned mark"
            )

        if not _label:
            problems.append(f"{_rc_rel}:{_line}  RecordConfig title {_tid!r} has no label")
        elif len(_label) > _TITLE_LABEL_MAX:
            problems.append(
                f"{_rc_rel}:{_line}  RecordConfig title {_tid!r} label {_label!r} is {len(_label)} "
                f"characters; the budget is {_TITLE_LABEL_MAX} — \"NEW TITLE · ◆ {_label}\" no longer "
                f"fits the award card's thirty while the LEVEL chip is up"
            )
        if _label and _label in _seen_labels:
            problems.append(
                f"{_rc_rel}:{_line}  RecordConfig title label {_label!r} is used twice (line "
                f"{_seen_labels[_label]}) — two titles nobody can tell apart"
            )
        if _label:
            _seen_labels.setdefault(_label, _line)
        if _label in _pass_labels:
            problems.append(
                f"{_rc_rel}:{_line}  RecordConfig title label {_label!r} is a pass label — the earned "
                f"one and the bought one read as the same callsign everywhere but the ◆"
            )
        if _label in _grade_labels:
            problems.append(
                f"{_rc_rel}:{_line}  RecordConfig title label {_label!r} is a grade — a title that "
                f"reads like the chip beside it"
            )
        for _word in sorted(_badge_words):
            if _label and re.search(r"(?<![A-Z])%s(?![A-Z])" % re.escape(_word), _label):
                problems.append(
                    f"{_rc_rel}:{_line}  RecordConfig title label {_label!r} carries the debrief "
                    f"badge {_word!r} — on the poster the earned title and this round's badge "
                    f"read as one thing"
                )

        _ladder = _ladders.get(_stat)
        if _ladders and _ladder is None:
            problems.append(
                f"{_rc_rel}:{_line}  RecordConfig title {_tid!r} is earned on {_stat!r}, which has no "
                f"ladder — the record view cannot show its progress and no feat names it"
            )
        elif _ladder is not None and _at not in _ladder[0]:
            problems.append(
                f"{_rc_rel}:{_line}  RecordConfig title {_tid!r} is earned at {_stat} {_at}, which is "
                f"not a rung of that ladder {_ladder[0]} — titleAt finds titles by rung, so it is "
                f"earned and never announced"
            )
        _key = (_stat, _at)
        if _ladder is not None and _key in _seen_rungs:
            problems.append(
                f"{_rc_rel}:{_line}  RecordConfig titles {_seen_rungs[_key]!r} and {_tid!r} share "
                f"the rung {_stat} {_at} — titleAt returns the first, so this one is never announced"
            )
        _seen_rungs.setdefault(_key, _tid)


# ── 41. the published game is one that teens can play ─────────────────────────
# GoreConfig.Ceiling is what the answers to Roblox's content form rest on: with anything over
# "Teen" bodies come apart, and that is a game for adults only, which a place cannot take back.
# Whoever wants the full version on purpose changes this line as well as that one.
_CEILING = "Teen"
_gore_path = SRC / "shared/Config/GoreConfig.lua"
_ceiling = re.findall(r'^GoreConfig\.Ceiling = "(\w+)"', code.get(_gore_path, ""), re.M)
if _ceiling != [_CEILING]:
    problems.append(
        f"{rel(_gore_path)}  GoreConfig.Ceiling is {_ceiling or 'not set where check 41 looks'} and has to be "
        f"{_CEILING!r}: that is what the game was published as. To change it on purpose, change _CEILING in "
        f"scripts/audit.py too"
    )
for _p, _t in code.items():
    if _p != _gore_path and re.search(r"GoreConfig\s*(?:::\s*any\s*\))?\.Ceiling\s*=[^=]", _t):
        problems.append(f"{rel(_p)}  sets GoreConfig.Ceiling, which only its own file may")


print(f"audited {len(files)} Luau files\n")
if problems:
    print(f"── {len(problems)} PROBLEM(S) ──")
    for x in problems: print("  " + x)
else:
    print("── no problems found ──")
if notes:
    print(f"\n── {len(notes)} note(s) (not necessarily wrong) ──")
    for x in notes: print("  " + x)
sys.exit(1 if problems else 0)
