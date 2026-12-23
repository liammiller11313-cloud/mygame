#!/usr/bin/env python3
"""
campaign_puzzles: the light towers' puzzles, checked against the real config.

    python3 -I scripts/campaign_puzzles.py          the checks (check.sh runs this)
    python3 -I scripts/campaign_puzzles.py --pins   print the Luau each port is held to

It ports the pure half of the tower puzzles function for function and runs the
port against CampaignConfig as it is written, so what it checks is the rule the
round plays:

  * Campaign/TowerPuzzleSpots.lua: kindFor, dealPanels, candidates, judge (and
    stepOk, legOk and wayOf under it), pick, searchSpot, searchCentre and
    junctionAims. The spot search is run on synthetic worlds through a
    mirror of the module's measuring (an open field; a fence with and without
    a gap; an awning; an 8-stud platform; a pond; a ditch; the radio mast 30
    studs out; another tower 60 out; a pad on the floor and a pad on a crate;
    walled yards that send it to Near and on to Junction; a starved ray
    budget), and every spot it picks is checked again against the world on
    its own: in the band, on the ring's level, dry, with room, reachable from
    the ring's edge without a step, a gap, a drop or a fence in the way, and
    clear of the other towers, the mast, Wally, the spawn and the other
    spots, inside RayBudget and SpotBudget. The junction box's aim is cast at
    the built-in light tower (LightTowerModel's own rows) and must land on
    the generator housing, clear of the Panel, the door handles and the roof;
    so must every part of the cabinet drawn round it (TowerPuzzleModels' own
    rows: its rain hood, its open door, its conduit).
  * Level/Puzzles/TowerCode.lua and TowerOrder.lua, over 5,000 rolls each:
    the code and the switch order printed exactly once in each text, equal
    to the answer read back out of the same roll; never all one digit, never
    left to right; no placeholder left; the print short enough for the paper.

A port vouches only for the code it was ported from, so each ported function
is also held to the exact Luau the port was written from (comments and line
wrapping aside; see campaign_ladder.tight and LUAU_PORTED): change one without
the other and this fails, naming the function and where the two part.

Then the config (Kinds' first three are the user's, the bands nest, the
marker reaches past the arrow's arrival, every cooldown over the packet
floor, the box and the papers still the sizes their looks are drawn for), the
format arguments and length of every Campaign Copy line that
takes any (COPY_ARGS), the phone card's one row (every line that can take it,
a stamp, a ring readout or an urgent step, fits its 224 px at TextSize.Tiny
with its widest values, measured in Oswald's advances; a name cut to
CARD.NameChars), the name test (no name the puzzles place or ask an author for
folds to Crossroads' Beacon 1..4), pacing (a slow team's last tower lit before
overtime, with the worst puzzle budgets) and brute force (one player guessing
is never quicker than reading; four taking turns can match a reader on the
switches, which the design accepts, and the summary prints that figure).

Last, the wiring the lanes merged (lead_checks, THE LEAD'S HOOK below):
Towers.unlock, Towers.seal, Towers.solve and TowerPuzzles.needs ported and
pinned like the rest, and the unlock CampaignService makes of them run over
every switch; and guards over the merged files: a Sealed tower stepped by
its puzzle and never by Towers.step, never counting workers, abandoned and
solved when its arm fails or its step throws, its solve said and torn down
with the round (props, tags, pads, FL_CarryingFuse, throttle); a leaver's
rows dropped; the act handler behind live(); onAct's packet floor and its
unknown-prop drop ahead of any answer, and no answer in any payload; the
fuse, the note, the tag and the plate aimable while armed and not after; the
fix round's fuse, spot and pad rules; the client's tower prompts, acts and
boards, its two panels' routes, the card's phone lines, its controller list
and the remote pair. And what the server and the card share by name
(contract_checks): the puzzle's step words, the beats the card stamps, and
every string.format of a Campaign Copy line, its argument count and, where a
line takes a %s and a %d, which argument is the tower.

Needs only Python 3, runs isolated (python3 -I), and borrows campaign_ladder.py's
Luau reader, putting scripts/ on sys.path itself.
"""
import itertools
import math
import os
import random
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
    sys.path.insert(0, HERE)

import campaign_ladder as luau  # noqa: E402  (the Luau table reader, tight() and the ladder)

ConfigError = luau.ConfigError

CAMPAIGN_PATH = ("src", "shared", "Config", "CampaignConfig.lua")
ENUMS_PATH = ("src", "shared", "Enums", "init.lua")
GENERATOR_PATH = ("src", "shared", "Config", "GeneratorConfig.lua")
PUZZLE_PATH = ("src", "shared", "Config", "PuzzleConfig.lua")
MAP_PATH = ("src", "shared", "Config", "MapConfig.lua")
GAME_PATH = ("src", "shared", "Config", "GameConfig.lua")
WAYPOINT_PATH = ("src", "client", "UI", "WaypointController.lua")
CARD_UI_PATH = ("src", "client", "UI", "CampaignController.lua")
THEME_PATH = ("src", "shared", "Config", "UITheme.lua")
MODEL_PATH = ("src", "server", "Assets", "LightTowerModel.lua")
SPOTS_PATH = ("src", "server", "Round", "Campaign", "TowerPuzzleSpots.lua")
PROPS_PATH = ("src", "server", "Round", "Campaign", "TowerPuzzleProps.lua")
LOOKS_PATH = ("src", "server", "Round", "Campaign", "TowerPuzzleModels.lua")
CODE_PATH = ("src", "server", "Level", "Puzzles", "TowerCode.lua")
ORDER_PATH = ("src", "server", "Level", "Puzzles", "TowerOrder.lua")


# ── vectors and Random ──────────────────────────────────────────────────────


class V3:
    """Enough of Roblox's Vector3 for the ports to read like the Luau."""

    __slots__ = ("X", "Y", "Z")

    def __init__(self, x=0.0, y=0.0, z=0.0):
        self.X, self.Y, self.Z = float(x), float(y), float(z)

    def __add__(self, other):
        return V3(self.X + other.X, self.Y + other.Y, self.Z + other.Z)

    def __sub__(self, other):
        return V3(self.X - other.X, self.Y - other.Y, self.Z - other.Z)

    def __mul__(self, k):
        return V3(self.X * k, self.Y * k, self.Z * k)

    __rmul__ = __mul__

    def __neg__(self):
        return V3(-self.X, -self.Y, -self.Z)

    def Dot(self, other):  # noqa: N802  (the Luau method's name)
        return self.X * other.X + self.Y * other.Y + self.Z * other.Z

    def Cross(self, other):  # noqa: N802
        return V3(
            self.Y * other.Z - self.Z * other.Y,
            self.Z * other.X - self.X * other.Z,
            self.X * other.Y - self.Y * other.X,
        )

    @property
    def Magnitude(self):  # noqa: N802
        return math.sqrt(self.Dot(self))

    @property
    def Unit(self):  # noqa: N802
        size = self.Magnitude
        return V3(self.X / size, self.Y / size, self.Z / size)

    def __repr__(self):
        return f"({self.X:.2f}, {self.Y:.2f}, {self.Z:.2f})"


UP = V3(0, 1, 0)


class Rng:
    """Roblox's Random, as the ports use it: NextNumber(low, high) in [low, high),
    NextInteger(low, high) in [low, high], both ends included."""

    def __init__(self, seed):
        self._random = random.Random(seed)
        self.draws = []

    def NextNumber(self, low=0.0, high=1.0):  # noqa: N802  (the Luau method's name)
        value = low + (high - low) * self._random.random()
        self.draws.append(value)
        return value

    def NextInteger(self, low, high):  # noqa: N802
        value = self._random.randint(low, high)
        self.draws.append(value)
        return value


def clamp(value, low, high):
    return max(low, min(high, value))


def flat_distance(a, b):
    return math.hypot(a.X - b.X, a.Z - b.Z)


def as_vector(value):
    if isinstance(value, luau.Call) and value.name == "Vector3.new" and len(value.args) == 3:
        return V3(*value.args)
    raise ConfigError(f"expected a Vector3.new(x, y, z), found {value!r}")


# ── the config, read from the Luau ──────────────────────────────────────────


def luau_constant(text, name):
    """A module-level `local NAME = <number>` (or a quoted string), read from the Luau itself."""
    match = re.search(rf'^local {name} = (-?[\d.]+|"[^"]*")\s*(?:--.*)?$', text, re.M)
    if not match:
        raise ConfigError(f"local {name} = ... not found")
    value = match.group(1)
    return value[1:-1] if value.startswith('"') else luau.number(value)


def luau_vector(text, name):
    match = re.search(rf"^local {name} = Vector3\.new\((-?[\d.]+), (-?[\d.]+), (-?[\d.]+)\)", text, re.M)
    if not match:
        raise ConfigError(f"local {name} = Vector3.new(...) not found")
    return V3(*(float(v) for v in match.groups()))


try:
    CC = luau.read(*CAMPAIGN_PATH)
    ENUMS = {"Infected": luau.table_after(luau.read(*ENUMS_PATH), "Enums.Infected = table.freeze({", luau.Sym)}
    RESOLVE = luau.resolver(ENUMS)
    PUZZLES = luau.table_after(CC, "CampaignConfig.TowerPuzzles = table.freeze({", RESOLVE)
    TOWERS = luau.table_after(CC, "CampaignConfig.Towers = table.freeze({", RESOLVE)
    SITES = luau.table_after(CC, "CampaignConfig.Sites = table.freeze({", RESOLVE)
    MODELS = luau.table_after(CC, "CampaignConfig.Models = table.freeze({", RESOLVE)
    COPY = luau.table_after(CC, "CampaignConfig.Copy = table.freeze({", RESOLVE)
    DEBUG = luau.table_after(CC, "CampaignConfig.Debug = table.freeze({", RESOLVE)
    for key in ("SpotRoom", "JunctionSize"):
        PUZZLES[key] = as_vector(PUZZLES[key])
    NOTE, TAG = PUZZLES["Note"], PUZZLES["Tag"]
    for spec in (NOTE, TAG):
        spec["paper"] = as_vector(spec["paper"])
    LINES = PUZZLES["Lines"]

    GC = luau.read(*GENERATOR_PATH)
    GENERATOR_KINDS = luau.table_after(GC, "GeneratorConfig.Kind = table.freeze({", RESOLVE)
    WIRES = re.findall(r'name = "(\w+)"', luau.block_after(GC, "GeneratorConfig.Wires = table.freeze({"))
    TECHNICIANS = luau.table_after(luau.read(*PUZZLE_PATH), "PuzzleConfig.Technicians = table.freeze({", RESOLVE)
    NEVER_STAND_ON = luau.table_after(luau.read(*MAP_PATH), "MapConfig.NeverStandOn = table.freeze({", RESOLVE)
    INTERACTION = luau.table_after(luau.read(*GAME_PATH), "GameConfig.Interaction = table.freeze({", RESOLVE)
    ARRIVED = int(re.search(r"^local ARRIVED = (\d+)", luau.read(*WAYPOINT_PATH), re.M).group(1))
    PUZZLE_SPOT_RE = re.compile(r"beacon\d+")

    SPOTS = luau.read(*SPOTS_PATH)
    UNMEASURED = luau_constant(SPOTS, "UNMEASURED")
    SEARCH_BEARINGS = luau_constant(SPOTS, "SEARCH_BEARINGS")
    SEARCH_STEP = luau_constant(SPOTS, "SEARCH_STEP")
    JUNCTION_SLIDE = luau_constant(SPOTS, "JUNCTION_SLIDE")
    # What the measuring mirror below reads, so it cannot drift from the module it mirrors.
    ROOM_LIFT = luau_constant(SPOTS, "ROOM_LIFT")
    EDGE_ROOM = luau_vector(SPOTS, "EDGE_ROOM")
    WATER_LIFT = luau_constant(SPOTS, "WATER_LIFT")
    WATER_STOP = luau_constant(SPOTS, "WATER_STOP")
    SKY_LIFT = luau_constant(SPOTS, "SKY_LIFT")
    SPOT_MAST_PAD = luau_constant(SPOTS, "SPOT_MAST_PAD")
    INVISIBLE = luau_constant(SPOTS, "INVISIBLE")
    FLAT_FACE = luau_constant(SPOTS, "FLAT_FACE")
    FACING = luau_constant(SPOTS, "FACING")
    JUNCTION_CLEAR = luau_constant(SPOTS, "JUNCTION_CLEAR")
    JUNCTION_REACH = luau_constant(SPOTS, "JUNCTION_REACH")
    JUNCTION_PAST = luau_constant(SPOTS, "JUNCTION_PAST")
    JUNCTION_GAP = luau_constant(SPOTS, "JUNCTION_GAP")
    GROUND_RISE = luau_constant(luau.read("src", "server", "Round", "Campaign", "ModelKit.lua"), "GROUND_RISE")
except (ConfigError, OSError, KeyError, ValueError, AttributeError, IndexError, TypeError) as err:
    print(f"campaign puzzles: FAILED\n  - could not read the config this checks: {type(err).__name__}: {err}", file=sys.stderr)
    sys.exit(1)


# ── the ports: TowerPuzzleSpots' pure core ──────────────────────────────────
#
# Every function below is a line-for-line port of the Luau one named beside it,
# and LUAU_PORTED is that Luau exactly as the port was written from it. A pad is
# a dict {position, part}; a candidate, a leg, a way, a measure and a verdict are
# dicts with the Luau tables' fields; None is Luau's nil, and a missing floor in
# a leg is False, as in the Luau.


def kind_for(index):  # TowerPuzzleSpots.kindFor
    kinds = PUZZLES["Kinds"]
    number = index if isinstance(index, (int, float)) else 1
    return kinds[(max(math.floor(number), 1) - 1) % len(kinds)]


def deal_panels(count, rng):  # TowerPuzzleSpots.dealPanels
    pool = list(PUZZLES["PanelKinds"])
    for index in range(len(pool), 1, -1):
        swap = rng.NextInteger(1, index)
        pool[index - 1], pool[swap - 1] = pool[swap - 1], pool[index - 1]
    dealt = []
    for slot in range(1, max(math.floor(count), 0) + 1):
        dealt.append(pool[(slot - 1) % len(pool)])
    return dealt


def candidates(centre, front, pads, rng, near=False):  # TowerPuzzleSpots.candidates
    out = []
    if not near:
        for pad in pads:
            flat = V3(pad["position"].X - centre.X, 0, pad["position"].Z - centre.Z)
            radius = flat.Magnitude
            if PUZZLES["SpotMin"] <= radius <= PUZZLES["SpotMax"]:
                off = math.degrees(math.acos(clamp(flat.Unit.Dot(front), -1, 1)))
                out.append(
                    {
                        "position": pad["position"],
                        "radius": radius,
                        "off": off,
                        "pad": pad.get("part"),
                        "score": abs(radius - PUZZLES["SpotTarget"])
                        + PUZZLES["SpotApproachPenalty"] * off / 90
                        - PUZZLES["SpotPadBonus"]
                        + rng.NextNumber(0, PUZZLES["SpotJitter"]),
                    }
                )
    radii = PUZZLES["NearRadii"] if near else PUZZLES["SpotRadii"]
    step = 360 / PUZZLES["SpotBearings"]
    for radius in radii:
        for bearing in range(PUZZLES["SpotBearings"]):
            degrees = bearing * step
            off = min(degrees, 360 - degrees)
            c, s = math.cos(math.radians(degrees)), math.sin(math.radians(degrees))
            out_dir = V3(front.X * c - front.Z * s, 0, front.X * s + front.Z * c)
            out.append(
                {
                    "position": centre + out_dir * radius,
                    "radius": radius,
                    "off": off,
                    "pad": None,
                    "score": abs(radius - PUZZLES["SpotTarget"])
                    + PUZZLES["SpotApproachPenalty"] * off / 90
                    + rng.NextNumber(0, PUZZLES["SpotJitter"]),
                }
            )
    out.sort(key=lambda candidate: candidate["score"])
    return out


def step_ok(from_, to, blocked):  # TowerPuzzleSpots.lua stepOk
    return (
        to is not False
        and to - from_ <= PUZZLES["SpotStepUp"]
        and from_ - to <= PUZZLES["SpotStepDown"]
        and not blocked
    )


def leg_ok(leg):  # TowerPuzzleSpots.lua legOk
    floors = leg["floors"]
    if not leg["reached"] or len(floors) < 2 or floors[0] is False:
        return False
    for index in range(2, len(floors) + 1):
        blocked = index - 1 <= len(leg["blocked"]) and leg["blocked"][index - 2] is True
        if not step_ok(floors[index - 2], floors[index - 1], blocked):
            return False
    return True


def way_of(ways):  # TowerPuzzleSpots.lua wayOf
    for index, way in enumerate(ways, start=1):
        passes = way["clear"] and len(way["legs"]) > 0
        for leg in way["legs"]:
            passes = passes and leg_ok(leg)
        if passes:
            return "Straight" if index == 1 else "Detour"
    return None


def judge(measure):  # TowerPuzzleSpots.judge
    floor = measure.get("floor")
    if floor is None:
        return False, "no floor"
    if abs(floor - measure["ringY"]) > PUZZLES["SpotRise"]:
        return False, "off level"
    if measure.get("wet") is True:
        return False, "water"
    if measure.get("room") is False:
        return False, "no room"
    way = way_of(measure["ways"]) if measure.get("ways") else None
    if measure.get("ways") and not way:
        return False, "no way"
    if _or_huge(measure.get("other")) < PUZZLES["SpotFromOther"]:
        return False, "near a tower"
    if _or_huge(measure.get("mast")) < PUZZLES["SpotFromMast"] or measure.get("inMast") is True:
        return False, "near the mast"
    if _or_huge(measure.get("wally")) < PUZZLES["SpotFromWally"]:
        return False, "near Wally"
    if _or_huge(measure.get("spawn")) < PUZZLES["SpotFromSpawn"]:
        return False, "near the spawn"
    if _or_huge(measure.get("spot")) < PUZZLES["SpotFromSpot"]:
        return False, "near a spot"
    if measure.get("wet") is None or measure.get("room") is None or measure.get("sky") is None or way is None:
        return False, UNMEASURED
    return True, "Open" if measure["sky"] and way == "Straight" else "Covered"


def _or_huge(value):  # Luau's `(x or math.huge)`
    return math.inf if value is None else value


def pick(verdicts):  # TowerPuzzleSpots.pick
    ranked = []
    for tier in ("Open", "Covered"):
        for verdict in verdicts:
            if verdict["ok"] and verdict.get("tier") == tier:
                ranked.append(verdict)
    spares = []
    for index in range(2, min(len(ranked), PUZZLES["SpotKeep"]) + 1):
        spares.append(ranked[index - 1])
    return (ranked[0] if ranked else None), spares


def search_spot(thing, offsets, floor_at):  # TowerPuzzleSpots.searchSpot
    for index in range(1, min(len(offsets), SEARCH_BEARINGS) + 1):
        floor = floor_at(thing + offsets[index - 1])
        if floor is not None and abs(floor.Y - thing.Y) <= SEARCH_STEP:
            return floor
    return thing


def junction_aims(box_centre, box_size, front, axis, panel):  # TowerPuzzleSpots.junctionAims
    height = box_centre.Y - box_size.Y / 2 + PUZZLES["JunctionHeight"]

    def on_plane(point):
        level = V3(point.X, height, point.Z)
        return level - front * (level - box_centre).Dot(front)

    if panel is not None:
        side = -1 if (panel - box_centre).Dot(axis) < 0 else 1
        return [
            on_plane(panel - axis * side * PUZZLES["JunctionFromPanel"]),
            on_plane(panel + axis * side * PUZZLES["JunctionFromPanel"]),
            on_plane(box_centre),
        ]
    return [
        on_plane(box_centre - axis * JUNCTION_SLIDE),
        on_plane(box_centre + axis * JUNCTION_SLIDE),
        on_plane(box_centre),
    ]


def search_centre(thing, rng, ground_below):  # TowerPuzzleSpots.searchCentre (ground_below: ModelKit.groundBelow)
    offsets = []
    start = rng.NextNumber(0, math.pi * 2)
    low, high = PUZZLES["SearchOffset"][0], PUZZLES["SearchOffset"][1]
    for bearing in range(SEARCH_BEARINGS):
        angle = start + bearing * (math.pi * 2 / SEARCH_BEARINGS)
        distance = rng.NextNumber(low, high)
        offsets.append(V3(math.cos(angle) * distance, 0, math.sin(angle) * distance))
    return search_spot(thing, offsets, lambda point: ground_below(V3(point.X, thing.Y, point.Z), SEARCH_STEP))


# ── the ports: TowerCode and TowerOrder ─────────────────────────────────────


def fill(template, values):  # PuzzleConfig.fill: {key} for every %w+ key that has a value
    def swap(match):
        value = values.get(match.group(1))
        return match.group(0) if value is None else luau_tostring(value)

    return re.sub(r"\{([A-Za-z0-9]+)\}", swap, template)


def luau_tostring(value):
    if isinstance(value, float) and value.is_integer():
        return str(int(value))
    return str(value)


def roll_date(rng):  # TowerCode.lua / TowerOrder.lua rollDate
    return "%02d/%02d" % (rng.NextInteger(1, 12), rng.NextInteger(1, 28))


def all_same(digits):  # TowerCode.lua allSame
    for index in range(2, len(digits) + 1):
        if digits[index - 1] != digits[0]:
            return False
    return True


def code_generate(rng, index):  # TowerCode.generate
    while True:
        digits = [rng.NextInteger(0, 9) for _ in range(PUZZLES["CodeDigits"])]
        if PUZZLES["CodeDigits"] < 2 or not all_same(digits):
            break
    tech = TECHNICIANS[rng.NextInteger(1, len(TECHNICIANS)) - 1]
    return {
        "tower": index,
        "digits": digits,
        "variant": rng.NextInteger(1, len(NOTE["texts"])),
        "tech": "%s %s" % (tech["first"], tech["last"]),
        "date": roll_date(rng),
        "line": LINES[rng.NextInteger(1, len(LINES)) - 1],
    }


def code_answer(values):  # TowerCode.answer
    parts = []
    for slot in range(1, PUZZLES["CodeDigits"] + 1):
        digit = values["digits"][slot - 1] if slot <= len(values["digits"]) else None
        if not isinstance(digit, (int, float)) or digit < 0 or digit > 9 or digit % 1 != 0:
            return ""
        parts.append(luau_tostring(digit))
    return "".join(parts)


def code_spoken(values):  # TowerCode.spoken
    answer = code_answer(values)
    parts = []
    for slot in range(1, len(answer) + 1):
        parts.append(answer[slot - 1])
    return " ".join(parts)


def code_surfaces(values):  # TowerCode.surfaces
    filled = {
        "tower": values["tower"],
        "code": code_spoken(values),
        "tech": values["tech"],
        "date": values["date"],
        "line": values["line"],
    }
    texts = NOTE["texts"]
    page = texts[values["variant"] - 1] if 1 <= values["variant"] <= len(texts) else texts[0]
    return fill(NOTE["print"], filled), fill(page, filled)


def shuffled(rng, count):  # TowerOrder.lua shuffled
    out = list(range(1, count + 1))
    for index in range(count, 1, -1):
        swap = rng.NextInteger(1, index)
        out[index - 1], out[swap - 1] = out[swap - 1], out[index - 1]
    return out


def in_place(order):  # TowerOrder.lua inPlace
    for index, position in enumerate(order, start=1):
        if position != index:
            return False
    return True


def order_generate(rng, index):  # TowerOrder.generate
    palette = shuffled(rng, len(WIRES))
    bank = []
    for slot in range(1, min(PUZZLES["SwitchCount"], len(palette)) + 1):
        bank.append(WIRES[palette[slot - 1] - 1])
    while True:
        order = shuffled(rng, len(bank))
        if len(bank) < 2 or not in_place(order):
            break
    tech = TECHNICIANS[rng.NextInteger(1, len(TECHNICIANS)) - 1]
    return {
        "tower": index,
        "bank": bank,
        "order": order,
        "variant": rng.NextInteger(1, len(TAG["texts"])),
        "tech": "%s %s" % (tech["first"], tech["last"]),
        "date": roll_date(rng),
        "line": LINES[rng.NextInteger(1, len(LINES)) - 1],
    }


def order_order(values):  # TowerOrder.order
    return list(values["order"])


def order_answer(values):  # TowerOrder.answer
    parts = []
    for slot in range(1, PUZZLES["SwitchCount"] + 1):
        position = values["order"][slot - 1] if slot <= len(values["order"]) else None
        if not isinstance(position, int) or not 1 <= position <= len(values["bank"]):
            return ""
        parts.append(str(position))
    return "".join(parts)


def order_colours(values):  # TowerOrder.colours
    return list(values["bank"])


def order_spoken(values):  # TowerOrder.spoken
    names = []
    for position in values["order"]:
        names.append(values["bank"][position - 1] if 1 <= position <= len(values["bank"]) else "?")
    return ", ".join(names)


def order_surfaces(values):  # TowerOrder.surfaces
    filled = {
        "tower": values["tower"],
        "sequence": order_spoken(values),
        "tech": values["tech"],
        "date": values["date"],
        "line": values["line"],
    }
    texts = TAG["texts"]
    page = texts[values["variant"] - 1] if 1 <= values["variant"] <= len(texts) else texts[0]
    return fill(TAG["print"], filled), fill(page, filled)


# What each port above was written from, exactly (campaign_ladder.tight of it).
# Filled from `--pins`; a function that changes fails the run until its port and
# this text are brought back into step.
LUAU_PORTED = (
    (
        ('src', 'server', 'Round', 'Campaign', 'TowerPuzzleSpots.lua'),
        'function TowerPuzzleSpots.kindFor(',
        'kind_for',
        'function TowerPuzzleSpots.kindFor(index: number): string local kinds = PUZZLES.Kinds return kind'
        's[(math.max(math.floor(tonumber(index) or 1), 1) - 1) % #kinds + 1] end'
    ),
    (
        ('src', 'server', 'Round', 'Campaign', 'TowerPuzzleSpots.lua'),
        'function TowerPuzzleSpots.dealPanels(',
        'deal_panels',
        'function TowerPuzzleSpots.dealPanels(count: number, random: Random): {string} local pool = table'
        '.clone(PUZZLES.PanelKinds) for index = #pool, 2, -1 do local swap = random:NextInteger(1, index)'
        ' pool[index], pool[swap] = pool[swap], pool[index] end local dealt = {} for slot = 1, math.max(m'
        'ath.floor(count), 0) do table.insert(dealt, pool[(slot - 1) % #pool + 1]) end return dealt end'
    ),
    (
        ('src', 'server', 'Round', 'Campaign', 'TowerPuzzleSpots.lua'),
        'function TowerPuzzleSpots.candidates(',
        'candidates',
        'function TowerPuzzleSpots.candidates(centre: Vector3, front: Vector3, pads: {Pad}, random: Rando'
        'm, near: boolean?): {Candidate} local list = {} if not near then for _, pad in pads do local fla'
        't = Vector3.new(pad.position.X - centre.X, 0, pad.position.Z - centre.Z) local radius = flat.Mag'
        'nitude if radius >= PUZZLES.SpotMin and radius <= PUZZLES.SpotMax then local off = math.deg(math'
        '.acos(math.clamp(flat.Unit:Dot(front), -1, 1))) table.insert(list, {position = pad.position, rad'
        'ius = radius, off = off, pad = pad.part, score = math.abs(radius - PUZZLES.SpotTarget) + PUZZLES'
        '.SpotApproachPenalty * off / 90 - PUZZLES.SpotPadBonus + random:NextNumber(0, PUZZLES.SpotJitter'
        ')}) end end end local radii = if near then PUZZLES.NearRadii else PUZZLES.SpotRadii local step ='
        ' 360 / PUZZLES.SpotBearings for _, radius in radii do for bearing = 0, PUZZLES.SpotBearings - 1 '
        'do local degrees = bearing * step local off = math.min(degrees, 360 - degrees) local c, s = math'
        '.cos(math.rad(degrees)), math.sin(math.rad(degrees)) local out = Vector3.new(front.X * c - front'
        '.Z * s, 0, front.X * s + front.Z * c) table.insert(list, {position = centre + out * radius, radi'
        'us = radius, off = off, pad = nil, score = math.abs(radius - PUZZLES.SpotTarget) + PUZZLES.SpotA'
        'pproachPenalty * off / 90 + random:NextNumber(0, PUZZLES.SpotJitter)}) end end table.sort(list, '
        'function(a: Candidate, b: Candidate): boolean return a.score < b.score end) return list end'
    ),
    (
        ('src', 'server', 'Round', 'Campaign', 'TowerPuzzleSpots.lua'),
        'local function stepOk(',
        'step_ok',
        'local function stepOk(from: number, to: number | false, blocked: boolean): boolean return to ~= '
        'false and to - from <= PUZZLES.SpotStepUp and from - to <= PUZZLES.SpotStepDown and not blocked '
        'end'
    ),
    (
        ('src', 'server', 'Round', 'Campaign', 'TowerPuzzleSpots.lua'),
        'local function legOk(',
        'leg_ok',
        'local function legOk(leg: Leg): boolean local floors = leg.floors if not leg.reached or #floors '
        '< 2 or floors[1] == false then return false end for index = 2, #floors do if not stepOk(floors[i'
        'ndex - 1], floors[index], leg.blocked[index - 1] == true) then return false end end return true '
        'end'
    ),
    (
        ('src', 'server', 'Round', 'Campaign', 'TowerPuzzleSpots.lua'),
        'local function wayOf(',
        'way_of',
        'local function wayOf(ways: {Way}): string? for index, way in ways do local passes = way.clear an'
        'd #way.legs > 0 for _, leg in way.legs do passes = passes and legOk(leg) end if passes then retu'
        'rn if index == 1 then "Straight" else "Detour" end end return nil end'
    ),
    (
        ('src', 'server', 'Round', 'Campaign', 'TowerPuzzleSpots.lua'),
        'function TowerPuzzleSpots.judge(',
        'judge',
        'function TowerPuzzleSpots.judge(measure: Measure): (boolean, string) local floor = measure.floor'
        ' if floor == nil then return false, "no floor" end if math.abs(floor - measure.ringY) > PUZZLES.'
        'SpotRise then return false, "off level" end if measure.wet == true then return false, "water" en'
        'd if measure.room == false then return false, "no room" end local way = if measure.ways then way'
        'Of(measure.ways) else nil if measure.ways and not way then return false, "no way" end if (measur'
        'e.other or math.huge) < PUZZLES.SpotFromOther then return false, "near a tower" end if (measure.'
        'mast or math.huge) < PUZZLES.SpotFromMast or measure.inMast == true then return false, "near the'
        ' mast" end if (measure.wally or math.huge) < PUZZLES.SpotFromWally then return false, "near Wall'
        'y" end if (measure.spawn or math.huge) < PUZZLES.SpotFromSpawn then return false, "near the spaw'
        'n" end if (measure.spot or math.huge) < PUZZLES.SpotFromSpot then return false, "near a spot" en'
        'd if measure.wet == nil or measure.room == nil or measure.sky == nil or way == nil then return f'
        'alse, UNMEASURED end return true, if measure.sky and way == "Straight" then "Open" else "Covered'
        '" end'
    ),
    (
        ('src', 'server', 'Round', 'Campaign', 'TowerPuzzleSpots.lua'),
        'function TowerPuzzleSpots.pick(',
        'pick',
        'function TowerPuzzleSpots.pick(verdicts: {Verdict}): (Verdict?, {Verdict}) local ranked = {} for'
        ' _, tier in {"Open", "Covered"} do for _, verdict in verdicts do if verdict.ok and verdict.tier '
        '== tier then table.insert(ranked, verdict) end end end local spares = {} for index = 2, math.min'
        '(#ranked, PUZZLES.SpotKeep) do table.insert(spares, ranked[index]) end return ranked[1], spares '
        'end'
    ),
    (
        ('src', 'server', 'Round', 'Campaign', 'TowerPuzzleSpots.lua'),
        'function TowerPuzzleSpots.searchSpot(',
        'search_spot',
        'function TowerPuzzleSpots.searchSpot(thing: Vector3, offsets: {Vector3}, floorAt: (Vector3) -> V'
        'ector3?): Vector3 for index = 1, math.min(#offsets, SEARCH_BEARINGS) do local floor = floorAt(th'
        'ing + offsets[index]) if floor and math.abs(floor.Y - thing.Y) <= SEARCH_STEP then return floor '
        'end end return thing end'
    ),
    (
        ('src', 'server', 'Round', 'Campaign', 'TowerPuzzleSpots.lua'),
        'function TowerPuzzleSpots.junctionAims(',
        'junction_aims',
        'function TowerPuzzleSpots.junctionAims(boxCentre: Vector3, boxSize: Vector3, front: Vector3, axi'
        's: Vector3, panel: Vector3?): {Vector3} local height = boxCentre.Y - boxSize.Y / 2 + PUZZLES.Jun'
        'ctionHeight local function onPlane(point: Vector3): Vector3 local level = Vector3.new(point.X, h'
        'eight, point.Z) return level - front * (level - boxCentre):Dot(front) end if panel then local si'
        'de = if (panel - boxCentre):Dot(axis) < 0 then -1 else 1 return {onPlane(panel - axis * side * P'
        'UZZLES.JunctionFromPanel), onPlane(panel + axis * side * PUZZLES.JunctionFromPanel), onPlane(box'
        'Centre)} end return {onPlane(boxCentre - axis * JUNCTION_SLIDE), onPlane(boxCentre + axis * JUNC'
        'TION_SLIDE), onPlane(boxCentre)} end'
    ),
    (
        ('src', 'server', 'Round', 'Campaign', 'TowerPuzzleSpots.lua'),
        'function TowerPuzzleSpots.searchCentre(',
        'search_centre',
        'function TowerPuzzleSpots.searchCentre(thing: Vector3, random: Random): Vector3 local offsets = '
        '{} local start = random:NextNumber(0, math.pi * 2) local low, high = PUZZLES.SearchOffset[1], PU'
        'ZZLES.SearchOffset[2] for bearing = 0, SEARCH_BEARINGS - 1 do local angle = start + bearing * (m'
        'ath.pi * 2 / SEARCH_BEARINGS) local distance = random:NextNumber(low, high) table.insert(offsets'
        ', Vector3.new(math.cos(angle) * distance, 0, math.sin(angle) * distance)) end return TowerPuzzle'
        'Spots.searchSpot(thing, offsets, function(point: Vector3): Vector3? return (ModelKit.groundBelow'
        '(Vector3.new(point.X, thing.Y, point.Z), {}, SEARCH_STEP)) end) end'
    ),
    (
        ('src', 'server', 'Level', 'Puzzles', 'TowerCode.lua'),
        'local function rollDate(',
        'roll_date',
        'local function rollDate(random: Random): string return string.format("%02d/%02d", random:NextInt'
        'eger(1, 12), random:NextInteger(1, 28)) end'
    ),
    (
        ('src', 'server', 'Level', 'Puzzles', 'TowerCode.lua'),
        'local function allSame(',
        'all_same',
        'local function allSame(digits: {number}): boolean for index = 2, #digits do if digits[index] ~= '
        'digits[1] then return false end end return true end'
    ),
    (
        ('src', 'server', 'Level', 'Puzzles', 'TowerCode.lua'),
        'function TowerCode.generate(',
        'code_generate',
        'function TowerCode.generate(random: Random, index: number): Values local digits = {} repeat for '
        'slot = 1, PUZZLES.CodeDigits do digits[slot] = random:NextInteger(0, 9) end until PUZZLES.CodeDi'
        'gits < 2 or not allSame(digits) local tech = PuzzleConfig.Technicians[random:NextInteger(1, #Puz'
        'zleConfig.Technicians)] return {tower = index, digits = digits, variant = random:NextInteger(1, '
        '#NOTE.texts), tech = string.format("%s %s", tech.first, tech.last), date = rollDate(random), lin'
        'e = PUZZLES.Lines[random:NextInteger(1, #PUZZLES.Lines)]} end'
    ),
    (
        ('src', 'server', 'Level', 'Puzzles', 'TowerCode.lua'),
        'function TowerCode.answer(',
        'code_answer',
        'function TowerCode.answer(values: Values): string local parts = {} for slot = 1, PUZZLES.CodeDig'
        'its do local digit = values.digits[slot] if typeof(digit) ~= "number" or digit < 0 or digit > 9 '
        'or digit % 1 ~= 0 then return "" end table.insert(parts, tostring(digit)) end return table.conca'
        't(parts) end'
    ),
    (
        ('src', 'server', 'Level', 'Puzzles', 'TowerCode.lua'),
        'function TowerCode.spoken(',
        'code_spoken',
        'function TowerCode.spoken(values: Values): string local answer = TowerCode.answer(values) local '
        'parts = {} for slot = 1, #answer do table.insert(parts, string.sub(answer, slot, slot)) end retu'
        'rn table.concat(parts, " ") end'
    ),
    (
        ('src', 'server', 'Level', 'Puzzles', 'TowerCode.lua'),
        'function TowerCode.surfaces(',
        'code_surfaces',
        'function TowerCode.surfaces(values: Values): (string, string) local fill = {tower = values.tower'
        ', code = TowerCode.spoken(values), tech = values.tech, date = values.date, line = values.line} l'
        'ocal page = NOTE.texts[values.variant] or NOTE.texts[1] return PuzzleConfig.fill(NOTE.print, fil'
        'l), PuzzleConfig.fill(page, fill) end'
    ),
    (
        ('src', 'server', 'Level', 'Puzzles', 'TowerOrder.lua'),
        'local function rollDate(',
        'roll_date',
        'local function rollDate(random: Random): string return string.format("%02d/%02d", random:NextInt'
        'eger(1, 12), random:NextInteger(1, 28)) end'
    ),
    (
        ('src', 'server', 'Level', 'Puzzles', 'TowerOrder.lua'),
        'local function shuffled(',
        'shuffled',
        'local function shuffled(random: Random, count: number): {number} local out = {} for index = 1, c'
        'ount do out[index] = index end for index = count, 2, -1 do local swap = random:NextInteger(1, in'
        'dex) out[index], out[swap] = out[swap], out[index] end return out end'
    ),
    (
        ('src', 'server', 'Level', 'Puzzles', 'TowerOrder.lua'),
        'local function inPlace(',
        'in_place',
        'local function inPlace(order: {number}): boolean for index, position in order do if position ~= '
        'index then return false end end return true end'
    ),
    (
        ('src', 'server', 'Level', 'Puzzles', 'TowerOrder.lua'),
        'function TowerOrder.generate(',
        'order_generate',
        'function TowerOrder.generate(random: Random, index: number): Values local palette = shuffled(ran'
        'dom, #GeneratorConfig.Wires) local bank = {} for slot = 1, math.min(PUZZLES.SwitchCount, #palett'
        'e) do bank[slot] = GeneratorConfig.Wires[palette[slot]].name end local order repeat order = shuf'
        'fled(random, #bank) until #bank < 2 or not inPlace(order) local tech = PuzzleConfig.Technicians['
        'random:NextInteger(1, #PuzzleConfig.Technicians)] return {tower = index, bank = bank, order = or'
        'der, variant = random:NextInteger(1, #TAG.texts), tech = string.format("%s %s", tech.first, tech'
        '.last), date = rollDate(random), line = PUZZLES.Lines[random:NextInteger(1, #PUZZLES.Lines)]} en'
        'd'
    ),
    (
        ('src', 'server', 'Level', 'Puzzles', 'TowerOrder.lua'),
        'function TowerOrder.order(',
        'order_order',
        'function TowerOrder.order(values: Values): {number} return table.clone(values.order) end'
    ),
    (
        ('src', 'server', 'Level', 'Puzzles', 'TowerOrder.lua'),
        'function TowerOrder.answer(',
        'order_answer',
        'function TowerOrder.answer(values: Values): string local parts = {} for slot = 1, PUZZLES.Switch'
        'Count do local position = values.order[slot] if typeof(position) ~= "number" or values.bank[posi'
        'tion] == nil then return "" end table.insert(parts, tostring(position)) end return table.concat('
        'parts) end'
    ),
    (
        ('src', 'server', 'Level', 'Puzzles', 'TowerOrder.lua'),
        'function TowerOrder.colours(',
        'order_colours',
        'function TowerOrder.colours(values: Values): {string} return table.clone(values.bank) end'
    ),
    (
        ('src', 'server', 'Level', 'Puzzles', 'TowerOrder.lua'),
        'function TowerOrder.spoken(',
        'order_spoken',
        'function TowerOrder.spoken(values: Values): string local names = {} for _, position in values.or'
        'der do table.insert(names, values.bank[position] or "?") end return table.concat(names, ", ") en'
        'd'
    ),
    (
        ('src', 'server', 'Level', 'Puzzles', 'TowerOrder.lua'),
        'function TowerOrder.surfaces(',
        'order_surfaces',
        'function TowerOrder.surfaces(values: Values): (string, string) local fill = {tower = values.towe'
        'r, sequence = TowerOrder.spoken(values), tech = values.tech, date = values.date, line = values.l'
        'ine} local page = TAG.texts[values.variant] or TAG.texts[1] return PuzzleConfig.fill(TAG.print, '
        'fill), PuzzleConfig.fill(page, fill) end'
    ),
)


# ── the checks ──────────────────────────────────────────────────────────────

problems = []


def check(ok, message):
    if not ok:
        problems.append(message)
    return ok


def config_checks():
    kinds, towers = PUZZLES["Kinds"], TOWERS["MaxTowers"]
    allowed = {"Fuse", "Code", "Switches", "Panel"}
    check(len(kinds) >= towers, f"TowerPuzzles.Kinds has {len(kinds)} rows for up to {towers} towers")
    check(set(kinds) <= allowed, f"TowerPuzzles.Kinds {kinds} has a kind outside {sorted(allowed)}")
    check(
        list(kinds[:3]) == ["Fuse", "Code", "Switches"],
        f"TowerPuzzles.Kinds starts {list(kinds[:3])}: the first three are Fuse, Code, Switches, the user's three; "
        f"change them only with the user",
    )
    check(kind_for(1) == "Fuse" and kind_for(len(kinds) + 1) == "Fuse", "kindFor no longer wraps past the end of Kinds")

    radius, spot_min, spot_max = TOWERS["Radius"], PUZZLES["SpotMin"], PUZZLES["SpotMax"]
    radii, near = PUZZLES["SpotRadii"], PUZZLES["NearRadii"]
    check(
        radius + 4 <= spot_min <= min(radii) <= max(radii) <= spot_max and spot_min <= PUZZLES["SpotTarget"] <= spot_max,
        f"the spot band must nest: Radius + 4 ({radius + 4}) <= SpotMin ({spot_min}) <= SpotRadii {radii} <= SpotMax "
        f"({spot_max}), with SpotTarget ({PUZZLES['SpotTarget']}) inside",
    )
    check(
        max(near) < spot_min and min(near) > radius,
        f"NearRadii {near} must sit outside the ring ({radius}) and inside SpotMin ({spot_min})",
    )
    low, high = PUZZLES["SearchOffset"]
    check(
        0 < low <= high and high + 2 <= PUZZLES["SearchRadius"] < ARRIVED,
        f"SearchOffset {[low, high]} + 2 must fit inside SearchRadius ({PUZZLES['SearchRadius']}), which must be under "
        f"WaypointController's ARRIVED ({ARRIVED}): the thing is always inside the circle, never in its middle, and "
        f"the arrow hides before the circle stops helping",
    )
    check(PUZZLES["DroppedRadius"] >= 3, f"DroppedRadius {PUZZLES['DroppedRadius']} is too small to see")
    check(PUZZLES["CodeDigits"] in (3, 4), f"CodeDigits is {PUZZLES['CodeDigits']}, not 3 or 4")
    check(
        3 <= PUZZLES["SwitchCount"] <= len(WIRES),
        f"SwitchCount is {PUZZLES['SwitchCount']}, outside 3..{len(WIRES)} (GeneratorConfig.Wires)",
    )
    # TowerPuzzleModels is drawn for these sizes and does not follow them: change one, and draw it again.
    for name, size, drawn in (
        ("JunctionSize", PUZZLES["JunctionSize"], (2, 2.4, 0.9)),
        ("Note.paper", NOTE["paper"], (1.6, 2, 0.05)),
        ("Tag.paper", TAG["paper"], (1.2, 1.6, 0.05)),
    ):
        check(
            max(abs(a - b) for a, b in zip((size.X, size.Y, size.Z), drawn)) < 1e-6,
            f"TowerPuzzles.{name} is {size}, but TowerPuzzleModels draws what goes round it for {drawn}",
        )
    panel_kinds = PUZZLES["PanelKinds"]
    check(len(panel_kinds) > 0, "TowerPuzzles.PanelKinds is empty")
    check(
        set(panel_kinds) <= set(GENERATOR_KINDS.values()),
        f"PanelKinds {panel_kinds} names a kind GeneratorConfig.Kind does not have",
    )
    check(
        not ({"BreakerOrder", "PressureValve"} & set(panel_kinds)),
        "PanelKinds may not hold BreakerOrder (too like the switches) or PressureValve (a reflex, no Reduce Motion version)",
    )
    panels = kinds[:towers].count("Panel")
    check(
        len(set(panel_kinds)) >= panels,
        f"{panels} Panel towers but only {len(set(panel_kinds))} PanelKinds: two would get the same generator panel",
    )
    floor = PUZZLES["PacketFloor"]
    for key in ("CodeCooldown", "SwitchCooldown", "PanelCooldown"):
        check(floor <= PUZZLES[key], f"PacketFloor ({floor}) is over {key} ({PUZZLES[key]}): a fair retry would be dropped")
    check(PUZZLES["RayBudget"] > 0, f"TowerPuzzles.RayBudget is {PUZZLES['RayBudget']}: the spot search could measure nothing")
    check(1 <= PUZZLES["SpotKeep"] <= PUZZLES["SpotBudget"], "SpotKeep must be at least 1 and no more than SpotBudget")
    check(
        PUZZLES["FuseReturnSeconds"] > 0 and PUZZLES["FuseIdleSeconds"] > 0 and PUZZLES["FuseSayGap"] > 0,
        "the fuse's timers must all be positive",
    )
    check(
        PUZZLES["FuseClaimRange"] >= INTERACTION["PickupRange"],
        f"FuseClaimRange ({PUZZLES['FuseClaimRange']}) is under the client's PickupRange ({INTERACTION['PickupRange']}): "
        f"a fuse the prompt offers would be refused",
    )
    check(
        PUZZLES["SpotRoom"].Y > GROUND_RISE and PUZZLES["SpotSky"] > PUZZLES["SpotRoom"].Y,
        f"SpotRoom must stand taller than groundBelow's {GROUND_RISE}-stud rise (recheck's floor ray must never start over "
        f"a cover the room test let through) and SpotSky taller still",
    )
    check(isinstance(DEBUG.get("SkipPuzzles"), bool), "Debug.SkipPuzzles is missing")
    check(isinstance(PUZZLES.get("Enabled"), bool), "TowerPuzzles.Enabled is missing")


# ── the templates, over 5,000 rolls ─────────────────────────────────────────

SPACED_RUN = re.compile(r"(?<!\d)(?<!\d )(\d(?: \d)+)(?!\d)")
PLACEHOLDER = re.compile(r"\{[A-Za-z0-9]+\}")


def spaced_runs(text):
    return SPACED_RUN.findall(text)


def whole_word(name, text):
    return len(re.findall(rf"(?<![A-Za-z]){re.escape(name)}(?![A-Za-z])", text))


def print_fits(text, what):
    lines = text.split("\n")
    check(
        len(lines) <= 3 and all(len(line) <= 28 for line in lines),
        f"{what} prints {len(lines)} line(s), the longest {max(len(line) for line in lines)} characters: at most 3 lines "
        f"of 28 fit the paper ({text!r})",
    )


def template_checks():
    digits = PUZZLES["CodeDigits"]
    for spec, name, slot in ((NOTE, "Note", "{code}"), (TAG, "Tag", "{sequence}")):
        check(spec["print"].count(slot) == 1, f"{name}.print must hold {slot} exactly once: {spec['print']!r}")
        for number, text in enumerate(spec["texts"], start=1):
            check(text.count(slot) == 1, f"{name}.texts[{number}] must hold {slot} exactly once: {text!r}")
    for flavour, what in [(line, "a Line") for line in LINES] + [
        (f"{tech['first']} {tech['last']}", "a technician") for tech in TECHNICIANS
    ]:
        check(not spaced_runs(flavour), f"{what} has a spaced run of digits a player could take for the code: {flavour!r}")
        for wire in WIRES:
            check(whole_word(wire, flavour) == 0, f"{what} says {wire}, a switch colour: {flavour!r}")
    for text in [NOTE["print"], TAG["print"], NOTE["prompt"], TAG["prompt"]] + list(NOTE["texts"]) + list(TAG["texts"]) + list(LINES):
        check("beacon" not in text.lower(), f"a puzzle text says \"beacon\": {text!r}")

    seen_codes, seen_orders = set(), set()
    for seed in range(5000):
        rng = Rng(seed)
        values = code_generate(rng, 1 + seed % TOWERS["MaxTowers"])
        answer = code_answer(values)
        check(len(answer) == digits and answer.isdigit(), f"seed {seed}: the code {answer!r} is not {digits} digits")
        check(len(set(answer)) > 1, f"seed {seed}: the code {answer} is all one digit")
        seen_codes.add(answer)
        printed, page = code_surfaces(values)
        for text, what in ((printed, "the note's print"), (page, "the note's page")):
            runs = spaced_runs(text)
            check(
                runs == [" ".join(answer)],
                f"seed {seed}: {what} holds the spaced digit runs {runs}, not exactly one, {' '.join(answer)!r}: {text!r}",
            )
            check(not PLACEHOLDER.search(text), f"seed {seed}: {what} has a placeholder left: {text!r}")
        print_fits(printed, f"seed {seed}: the note")
        if problems:
            return

        values = order_generate(rng, 1 + seed % TOWERS["MaxTowers"])
        order, bank, answer = order_order(values), order_colours(values), order_answer(values)
        check(len(bank) == PUZZLES["SwitchCount"] and len(set(bank)) == len(bank), f"seed {seed}: the bank {bank} repeats a colour")
        check(sorted(order) == list(range(1, len(bank) + 1)), f"seed {seed}: the order {order} is not a permutation")
        check(not in_place(order), f"seed {seed}: the order {order} is left to right")
        check(answer == "".join(map(str, order)), f"seed {seed}: the answer {answer} is not the order {order}")
        seen_orders.add(answer)
        printed, page = order_surfaces(values)
        for text, what in ((printed, "the tag's print"), (page, "the tag's page")):
            for wire in WIRES:
                want = 1 if wire in bank else 0
                check(
                    whole_word(wire, text) == want,
                    f"seed {seed}: {what} says {wire} {whole_word(wire, text)} time(s), not {want}: {text!r}",
                )
            named = sorted(bank, key=lambda wire: re.search(rf"(?<![A-Za-z]){wire}(?![A-Za-z])", text).start())
            check(
                "".join(str(bank.index(wire) + 1) for wire in named) == answer,
                f"seed {seed}: {what} names the colours in an order that is not the answer {answer}: {text!r}",
            )
            check(not PLACEHOLDER.search(text), f"seed {seed}: {what} has a placeholder left: {text!r}")
        print_fits(printed, f"seed {seed}: the tag")
        if problems:
            return
    check(len(seen_codes) > 500, f"5,000 rolls gave only {len(seen_codes)} different codes")
    check(len(seen_orders) == math.factorial(PUZZLES["SwitchCount"]) - 1, f"5,000 rolls gave {len(seen_orders)} switch orders")

    # The longest values at once: the highest tower number, the longest four colour names.
    longest = sorted(WIRES, key=len, reverse=True)[: PUZZLES["SwitchCount"]]
    widest = {"tower": TOWERS["MaxTowers"], "code": " ".join("8" * digits), "sequence": ", ".join(longest), "tech": "", "date": "", "line": ""}
    print_fits(fill(NOTE["print"], widest), "the note with its longest values")
    print_fits(fill(TAG["print"], widest), "the tag with its longest values")


# ── the spot search on synthetic worlds ─────────────────────────────────────
#
# A small world (flat terrain with gaps, solid boxes with names, terrain water)
# answers what TowerPuzzleSpots measures, with Roblox's rules for the ones that
# bite: a ray never hits the part it starts inside, groundBelow starts
# GROUND_RISE over its point and answers nothing for a Roof, Wall or Ceiling,
# room boxes see past the terrain and the floor's own part, groundBelow sees a
# pond's bed. measure_spot, walk, way_to and search below mirror the Luau's
# measureSpot, walk, wayTo and search, ray for ray, so the count held to
# RayBudget is the module's; what they find goes through the PINNED judge and
# pick above.

NEVER = {re.sub(r"[^0-9a-z]", "", name.lower()) for name in NEVER_STAND_ON}


class Box:
    def __init__(self, x0, x1, y0, y1, z0, z1, name="Part", collide=True):
        self.x0, self.x1 = min(x0, x1), max(x0, x1)
        self.y0, self.y1 = min(y0, y1), max(y0, y1)
        self.z0, self.z1 = min(z0, z1), max(z0, z1)
        self.name, self.collide = name, collide

    def holds(self, p):
        return self.x0 < p.X < self.x1 and self.y0 < p.Y < self.y1 and self.z0 < p.Z < self.z1

    def above(self, x, z):
        return self.x0 <= x <= self.x1 and self.z0 <= z <= self.z1


class World:
    def __init__(self, ground=0.0):
        self.ground = ground
        self.boxes = []
        self.gaps = []
        self.levels = []
        self.ponds = []

    def box(self, *args, **kwargs):
        self.boxes.append(Box(*args, **kwargs))
        return self.boxes[-1]

    def terrain(self, x, z):
        for x0, x1, z0, z1 in self.gaps:
            if x0 <= x <= x1 and z0 <= z <= z1:
                return None
        for x0, x1, z0, z1, height in self.levels:
            if x0 <= x <= x1 and z0 <= z <= z1:
                return height
        return self.ground

    def ground_below(self, point, drop):  # ModelKit.groundBelow(point, {}, drop)
        origin = point.Y + GROUND_RISE
        low = point.Y - drop
        best, part = None, None
        terrain = self.terrain(point.X, point.Z)
        if terrain is not None and low <= terrain <= origin:
            best = terrain
        for box in self.boxes:
            if box.collide and box.above(point.X, point.Z) and not (box.y0 < origin < box.y1):
                if low <= box.y1 <= origin and (best is None or box.y1 > best):
                    best, part = box.y1, box
        if best is None or (part is not None and re.sub(r"[^0-9a-z]", "", part.name.lower()) in NEVER):
            return None, None
        return V3(point.X, best, point.Z), part

    def room_clear(self, centre, size, floor_part):  # GetPartBoundsInBox, RespectCanCollide, terrain aside
        half = size * 0.5
        for box in self.boxes:
            if box.collide and box is not floor_part:
                if (
                    box.x0 < centre.X + half.X
                    and box.x1 > centre.X - half.X
                    and box.y0 < centre.Y + half.Y
                    and box.y1 > centre.Y - half.Y
                    and box.z0 < centre.Z + half.Z
                    and box.z1 > centre.Z - half.Z
                ):
                    return False
        return True

    def ray_hits(self, a, b):  # Workspace:Raycast from a to b, solid boxes only
        for box in self.boxes:
            if box.collide and not box.holds(a) and segment_meets(a, b, box):
                return True
        return False

    def wet(self, floor, top, stop):  # the Terrain-only water ray, from `top` down to `stop`
        if top <= stop:
            return False
        for cx, cz, radius, surface in self.ponds:
            if (floor.X - cx) ** 2 + (floor.Z - cz) ** 2 <= radius * radius and stop <= surface <= top:
                return True
        return False


def segment_meets(a, b, box):
    t0, t1 = 0.0, 1.0
    for start, end, low, high in ((a.X, b.X, box.x0, box.x1), (a.Y, b.Y, box.y0, box.y1), (a.Z, b.Z, box.z0, box.z1)):
        delta = end - start
        if abs(delta) < 1e-12:
            if start < low or start > high:
                return False
            continue
        u0, u1 = (low - start) / delta, (high - start) / delta
        if u0 > u1:
            u0, u1 = u1, u0
        t0, t1 = max(t0, u0), min(t1, u1)
        if t0 > t1:
            return False
    return True


class Meter:  # TowerPuzzleSpots.lua's Meter and spend
    def __init__(self, budget):
        self.left = max(budget, 0)
        self.spent = 0

    def spend(self):
        if self.left <= 0:
            return False
        self.left -= 1
        self.spent += 1
        return True


def paid_floor(world, meter, point, drop):  # paidFloor
    if not meter.spend():
        return False, None, None
    floor, part = world.ground_below(point, drop)
    return True, floor, part


def room_at(world, meter, floor, part, size):  # roomAt
    if not meter.spend():
        return False, False
    return True, world.room_clear(floor + UP * (size.Y / 2 + ROOM_LIFT), size, part)


def blocked_between(world, meter, a, b):  # blockedBetween
    if not meter.spend():
        return False, False
    if (b - a).Magnitude < 1e-3:
        return True, False
    return True, world.ray_hits(a, b)


def walk(world, meter, from_, to):  # walk
    leg = {"floors": [from_.Y], "blocked": [], "reached": False}
    flat = V3(to.X - from_.X, 0, to.Z - from_.Z)
    steps = max(math.ceil(flat.Magnitude / PUZZLES["SpotPathStep"]), 1)
    previous = from_
    for step in range(1, steps + 1):
        t = step / steps
        probe = V3(from_.X + flat.X * t, previous.Y + PUZZLES["SpotStepUp"], from_.Z + flat.Z * t)
        paid, floor, _ = paid_floor(world, meter, probe, PUZZLES["SpotStepUp"] + PUZZLES["SpotStepDown"])
        if not paid:
            return None
        if floor is None:
            leg["floors"].append(False)
            leg["blocked"].append(False)
            return leg
        blocked = False
        for height in (PUZZLES["SpotKnee"], PUZZLES["SpotChest"]):
            if not blocked:
                afforded, hit = blocked_between(world, meter, previous + UP * height, floor + UP * height)
                if not afforded:
                    return None
                blocked = hit
        leg["floors"].append(floor.Y)
        leg["blocked"].append(blocked)
        if not step_ok(previous.Y, floor.Y, blocked):
            return leg
        previous = floor
    leg["floors"].append(to.Y)
    leg["blocked"].append(False)
    leg["reached"] = True
    return leg


def way_to(world, env, meter, bearing, spot, bend):  # wayTo
    edge = env["centre"] + bearing * (TOWERS["Radius"] - 1)
    paid, floor, part = paid_floor(
        world, meter, V3(edge.X, env["ringY"] + PUZZLES["SpotStepUp"], edge.Z), PUZZLES["SpotStepUp"] + PUZZLES["SpotStepDown"]
    )
    if not paid:
        return None
    if floor is None:
        return {"clear": False, "legs": []}
    afforded, clear = room_at(world, meter, floor, part, EDGE_ROOM)
    if not afforded:
        return None
    way = {"clear": clear, "legs": []}
    if not clear:
        return way
    from_ = floor
    for goal in ([bend, spot] if bend is not None else [spot]):
        leg = walk(world, meter, from_, goal)
        if leg is None:
            return None
        way["legs"].append(leg)
        if not leg_ok(leg):
            return way
        from_ = goal
    return way


def refused(measure):
    ok, why = judge(measure)
    return not ok and why != UNMEASURED


def turned(vector, degrees):  # CFrame.Angles(0, rad, 0):VectorToWorldSpace(vector)
    a = math.radians(degrees)
    c, s = math.cos(a), math.sin(a)
    return V3(vector.X * c + vector.Z * s, vector.Y, -vector.X * s + vector.Z * c)


def measure_spot(world, env, meter, candidate):  # measureSpot
    measure = {"ringY": env["ringY"]}
    at = candidate["position"]
    paid, floor, part = paid_floor(world, meter, V3(at.X, env["ringY"] + PUZZLES["SpotRise"], at.Z), PUZZLES["SpotRise"] * 2)
    if not paid:
        return measure, None, False
    measure["floor"] = floor.Y if floor is not None else None
    if floor is None or refused(measure):
        return measure, floor, True

    measure["other"] = min([flat_distance(floor, other) for other in env["others"]] or [math.inf])
    measure["mast"] = flat_distance(floor, env["mast"]) if env["mast"] is not None else math.inf
    measure["inMast"] = False
    if env["mastLow"] is not None:
        low, high = env["mastLow"] - V3(1, 1, 1) * SPOT_MAST_PAD, env["mastHigh"] + V3(1, 1, 1) * SPOT_MAST_PAD
        measure["inMast"] = low.X <= floor.X <= high.X and low.Z <= floor.Z <= high.Z and low.Y <= floor.Y <= high.Y
    measure["wally"] = flat_distance(floor, env["wally"]) if env["wally"] is not None else math.inf
    measure["spawn"] = flat_distance(floor, env["spawn"]) if env["spawn"] is not None else math.inf
    measure["spot"] = min([flat_distance(floor, other) for other in env["taken"]] or [math.inf])
    if refused(measure):
        return measure, floor, True

    if not meter.spend():
        return measure, floor, False
    measure["wet"] = world.wet(floor, env["ringY"] + PUZZLES["SpotRise"] + WATER_LIFT, floor.Y + WATER_STOP)
    if refused(measure):
        return measure, floor, True

    afforded, room = room_at(world, meter, floor, part, PUZZLES["SpotRoom"])
    if not afforded:
        return measure, floor, False
    measure["room"] = room
    if refused(measure):
        return measure, floor, True

    if not meter.spend():
        return measure, floor, False
    measure["sky"] = not world.ray_hits(floor + UP * SKY_LIFT, floor + UP * (SKY_LIFT + PUZZLES["SpotSky"]))

    flat = V3(floor.X - env["centre"].X, 0, floor.Z - env["centre"].Z)
    out = flat.Unit if flat.Magnitude > 1e-3 else V3(0, 0, 1)
    radius = flat_distance(floor, env["centre"])
    straight = way_to(world, env, meter, out, floor, None)
    if straight is None:
        return measure, floor, False
    ways = [straight]
    if way_of(ways) is None:
        for side in (1, -1):
            bearing = turned(out, PUZZLES["DetourAngle"] * side)
            bend_at = env["centre"] + bearing * (radius * PUZZLES["DetourAt"])
            bend_paid, bend, _ = paid_floor(
                world, meter, V3(bend_at.X, env["ringY"] + PUZZLES["SpotRise"], bend_at.Z), PUZZLES["SpotRise"] * 2
            )
            if not bend_paid:
                return measure, floor, False
            detour = way_to(world, env, meter, bearing, floor, bend) if bend is not None else {"clear": False, "legs": []}
            if detour is None:
                return measure, floor, False
            ways.append(detour)
            if way_of([detour]) is not None:
                break
    measure["ways"] = ways
    return measure, floor, True


def search(world, env, meter, listed, rejected):  # search
    verdicts, open_count, measured = [], 0, 0
    for index, candidate in enumerate(listed, start=1):
        if index > PUZZLES["SpotBudget"] or open_count >= PUZZLES["SpotKeep"] or meter.left <= 0:
            break
        measure, floor, finished = measure_spot(world, env, meter, candidate)
        measured += 1
        if not finished:
            break
        ok, word = judge(measure)
        position = floor if floor is not None else candidate["position"]
        if ok:
            verdicts.append({"position": position, "ok": True, "tier": word, "pad": candidate["pad"]})
            if word == "Open":
                open_count += 1
        else:
            verdicts.append({"position": position, "ok": False, "reason": word, "pad": candidate["pad"]})
            rejected.append({"position": position, "reason": word})
    env["measured"].append(measured)
    return verdicts


def plan_spot(world, seed, pads=(), others=(), mast=None, mast_box=None, wally=None, spawn=None, taken=(), budget=None):
    """TowerPuzzleSpots.plan's search for a ring at the origin facing +Z: (tier, spot, spares, rejected, env, meter)."""
    env = {
        "centre": V3(0, 0, 0),
        "ringY": 0.0,
        "others": list(others),
        "mast": mast,
        "mastLow": mast_box[0] if mast_box else None,
        "mastHigh": mast_box[1] if mast_box else None,
        "wally": wally,
        "spawn": spawn,
        "taken": list(taken),
        "measured": [],
    }
    front = V3(0, 0, 1)
    rng = Rng(seed)
    meter = Meter(PUZZLES["RayBudget"] if budget is None else budget)
    rejected = []
    verdicts = search(world, env, meter, candidates(env["centre"], front, [{"position": p, "part": p} for p in pads], rng), rejected)
    chosen, spares = pick(verdicts)
    tier = chosen["tier"] if chosen else None
    if not chosen:
        verdicts = search(world, env, meter, candidates(env["centre"], front, [], rng, True), rejected)
        chosen, spares = pick(verdicts)
        tier = "Near" if chosen else None
    if not chosen:
        return "Junction", None, [], rejected, env, meter
    return tier, chosen, spares, rejected, env, meter


def reachable(world, env, spot):
    """The spot's way checked again on its own, with no budget: straight, or one bend either side."""
    meter = Meter(10**9)
    flat = V3(spot.X, 0, spot.Z)
    out = flat.Unit
    ways = [way_to(world, env, meter, out, spot, None)]
    for side in (1, -1):
        bearing = turned(out, PUZZLES["DetourAngle"] * side)
        bend_at = bearing * (flat.Magnitude * PUZZLES["DetourAt"])
        bend, _ = world.ground_below(V3(bend_at.X, PUZZLES["SpotRise"], bend_at.Z), PUZZLES["SpotRise"] * 2)
        if bend is not None:
            ways.append(way_to(world, env, meter, bearing, spot, bend))
    return way_of(ways) is not None


def placement_invariants(name, world, tier, chosen, spares, env, meter, budget=None):
    limit = PUZZLES["RayBudget"] if budget is None else budget
    check(meter.spent <= limit, f"{name}: the search spent {meter.spent} rays and box queries, over RayBudget {limit}")
    check(
        all(count <= PUZZLES["SpotBudget"] for count in env["measured"]),
        f"{name}: measured {env['measured']} spots, over SpotBudget {PUZZLES['SpotBudget']}",
    )
    check(len(spares) <= PUZZLES["SpotKeep"] - 1, f"{name}: {len(spares)} spares, over SpotKeep - 1")
    for verdict in ([chosen] if chosen else []) + spares:
        spot = verdict["position"]
        tag = f"{name}: the {'chosen spot' if verdict is chosen else 'spare'} at {spot}"
        radius = flat_distance(spot, env["centre"])
        if tier == "Near":
            check(min(PUZZLES["NearRadii"]) - 0.01 <= radius <= max(PUZZLES["NearRadii"]) + 0.01, f"{tag} is {radius:.1f} out, off the Near ring")
        else:
            check(PUZZLES["SpotMin"] - 0.01 <= radius <= PUZZLES["SpotMax"] + 0.01, f"{tag} is {radius:.1f} out, outside the band")
        floor, part = world.ground_below(V3(spot.X, PUZZLES["SpotRise"], spot.Z), PUZZLES["SpotRise"] * 2)
        check(floor is not None and abs(floor.Y - spot.Y) < 1e-6, f"{tag} is not on the floor there")
        check(abs(spot.Y) <= PUZZLES["SpotRise"], f"{tag} is {spot.Y:.1f} off the ring's level")
        check(not world.wet(spot, PUZZLES["SpotRise"] + WATER_LIFT, spot.Y + WATER_STOP), f"{tag} is in the water")
        room = PUZZLES["SpotRoom"]
        check(world.room_clear(spot + UP * (room.Y / 2 + ROOM_LIFT), room, part), f"{tag} has something solid in its room")
        check(reachable(world, env, spot), f"{tag} cannot be reached from the ring's edge")
        for other in env["others"]:
            check(flat_distance(spot, other) >= PUZZLES["SpotFromOther"], f"{tag} is within SpotFromOther of another tower")
        if env["mast"] is not None:
            check(flat_distance(spot, env["mast"]) >= PUZZLES["SpotFromMast"], f"{tag} is within SpotFromMast of the mast")
        if env["mastLow"] is not None:
            low, high = env["mastLow"] - V3(2, 2, 2), env["mastHigh"] + V3(2, 2, 2)
            check(not (low.X <= spot.X <= high.X and low.Z <= spot.Z <= high.Z), f"{tag} is inside the mast's footprint")
        if env["wally"] is not None:
            check(flat_distance(spot, env["wally"]) >= PUZZLES["SpotFromWally"], f"{tag} is within SpotFromWally of Wally")
        if env["spawn"] is not None:
            check(flat_distance(spot, env["spawn"]) >= PUZZLES["SpotFromSpawn"], f"{tag} is within SpotFromSpawn of the spawn")
        for other in env["taken"]:
            check(flat_distance(spot, other) >= PUZZLES["SpotFromSpot"], f"{tag} is within SpotFromSpot of another spot")


SCENARIOS = []


def scenario(name, build, seeds=range(1, 9), expect=None, **kwargs):
    """Plans every seed in `build()`'s world, holds the invariants, and hands each result to `expect`."""
    SCENARIOS.append(name)
    tiers = {}
    for seed in seeds:
        world = build()
        try:
            tier, chosen, spares, rejected, env, meter = plan_spot(world, seed, **kwargs)
        except (ArithmeticError, KeyError, TypeError, ValueError, AttributeError) as err:
            check(False, f"{name} (seed {seed}): the search threw {type(err).__name__}: {err}")
            continue
        tiers[tier] = tiers.get(tier, 0) + 1
        placement_invariants(f"{name} (seed {seed})", world, tier, chosen, spares, env, meter, kwargs.get("budget"))
        if expect:
            expect(seed, tier, chosen, rejected)
    return tiers


def open_field():
    return World()


def fence(gap):
    def build():
        world = World()
        for i in range(30):
            if not (gap and i in (14, 15)):
                world.box(-60 + i * 4, -56 + i * 4, 0, 4, 25, 25.4, name="Fence")
        return world

    return build


def placement_checks():
    def wants(tiers_allowed, extra=None):
        def expect(seed, tier, chosen, rejected):
            check(tier in tiers_allowed, f"seed {seed}: tier {tier}, expected one of {tiers_allowed}")
            if chosen is not None and extra:
                extra(seed, chosen["position"])

        return expect

    def open_ok(seed, spot):
        off = math.degrees(math.acos(clamp(V3(spot.X, 0, spot.Z).Unit.Dot(V3(0, 0, 1)), -1, 1)))
        radius = flat_distance(spot, V3())
        check(
            24 <= radius <= 42 and off <= 45,
            f"an open field (seed {seed}) put the spot {radius:.0f} studs out and {off:.0f} degrees off the team's side",
        )

    scenario("an open field", open_field, expect=wants({"Open"}, open_ok))
    scenario("a fence across the approach with a gap", fence(True), expect=wants({"Open", "Covered"}))
    scenario(
        "a fence across the approach",
        fence(False),
        expect=wants({"Open", "Covered"}, lambda seed, spot: check(spot.Z < 25, f"seed {seed}: a spot across the fence at {spot}")),
    )

    def awning():
        world = World()
        world.box(-40, 40, 9, 9.5, 18, 60, name="Awning")
        return world

    scenario(
        "an awning over the approach",
        awning,
        expect=wants({"Open"}, lambda seed, spot: check(not (-40 <= spot.X <= 40 and 18 <= spot.Z <= 60), f"seed {seed}: under the awning at {spot}")),
    )

    def everywhere_awning():
        world = World()
        world.box(-80, 80, 9, 9.5, -80, 80, name="Awning")
        return world

    scenario("an awning over everything", everywhere_awning, expect=wants({"Covered"}))

    def platform():
        world = World()
        world.box(-40, 40, 0, 8, 18, 60, name="Platform")
        return world

    scenario(
        "an 8-stud platform on the approach",
        platform,
        expect=wants({"Open", "Covered"}, lambda seed, spot: check(spot.Y < 1, f"seed {seed}: on the platform at {spot}")),
    )

    def pond():
        world = World()
        world.ponds.append((0, 35, 20, 0.5))
        return world

    scenario("a pond on the approach", pond, expect=wants({"Open", "Covered"}))

    def ditch():
        world = World()
        world.gaps.append((-80, 80, 20, 24))
        return world

    scenario(
        "a ditch across the approach",
        ditch,
        expect=wants({"Open", "Covered"}, lambda seed, spot: check(spot.Z < 20, f"seed {seed}: across the ditch at {spot}")),
    )

    def ledge():
        world = World()
        world.levels.append((-80, 80, 20, 80, -5))
        return world

    scenario(
        "a 5-stud drop across the approach",
        ledge,
        expect=wants({"Open", "Covered"}, lambda seed, spot: check(spot.Z < 20, f"seed {seed}: over the drop at {spot}")),
    )

    def mast_world():
        world = World()
        world.box(-3, 3, 0, 60, 27, 33, name="Finale Beacon")
        return world

    scenario(
        "the radio mast 30 out",
        mast_world,
        mast=V3(0, 0, 30),
        mast_box=(V3(-3, 0, 27), V3(3, 60, 33)),
        expect=wants({"Open", "Covered"}),
    )
    scenario("another tower 60 out", open_field, others=[V3(0, 0, 60)], expect=wants({"Open", "Covered"}))
    scenario("Wally and the spawn on the approach", open_field, wally=V3(0, 0, 32), spawn=V3(8, 0, 36), expect=wants({"Open", "Covered"}))
    scenario("another tower's spot on the approach", open_field, taken=[V3(0, 0, 33)], expect=wants({"Open", "Covered"}))

    floor_pad, crate_pad = V3(0, 0, 32), V3(-5, 6, 31)

    def crate():
        world = World()
        world.box(-6.5, -3.5, 0, 6, 29.5, 32.5, name="Crate")
        return world

    def pads_expect(seed, tier, chosen, rejected):
        check(
            chosen is not None and flat_distance(chosen["position"], floor_pad) < 0.5,
            f"seed {seed}: the pad on the floor was not chosen ({chosen and chosen['position']})",
        )
        crate_reasons = [r["reason"] for r in rejected if flat_distance(r["position"], crate_pad) < 0.5]
        check(crate_reasons in ([], ["no way"]), f"seed {seed}: the pad on the crate was refused for {crate_reasons}, not 'no way'")

    scenario("a pad on the floor and a pad on a crate", crate, pads=[floor_pad, crate_pad], expect=pads_expect)

    def crate_reason(seed, tier, chosen, rejected):
        reasons = [r["reason"] for r in rejected if flat_distance(r["position"], crate_pad) < 0.5]
        check(reasons == ["no way"], f"seed {seed}: the pad on the crate alone was refused for {reasons}, not 'no way'")

    scenario("a pad on a crate alone", crate, pads=[crate_pad], expect=crate_reason)

    def yard(radius):
        """A round wall `radius` out, 12 high: posts 1.4 across every stud of its length, so no ray slips between."""

        def build():
            world = World()
            posts = math.ceil(2 * math.pi * radius)
            for k in range(posts):
                angle = 2 * math.pi * k / posts
                x, z = math.cos(angle) * radius, math.sin(angle) * radius
                world.box(x - 0.7, x + 0.7, 0, 12, z - 0.7, z + 0.7, name="Fence")
            return world

        return build

    def square_yard(half):
        def build():
            world = World()
            world.box(-60, 60, 0, 12, half, half + 0.6, name="Fence")
            world.box(-60, 60, 0, 12, -half - 0.6, -half, name="Fence")
            world.box(half, half + 0.6, 0, 12, -60, 60, name="Fence")
            world.box(-half - 0.6, -half, 0, 12, -60, 60, name="Fence")
            return world

        return build

    def walled(seed, tier, chosen, rejected):
        check(tier == "Junction", f"seed {seed}: a walled yard went {tier}, not Junction")
        near = [r for r in rejected if abs(flat_distance(r["position"], V3()) - min(PUZZLES["NearRadii"])) < 0.5]
        check(near, f"seed {seed}: a walled yard went to Junction without trying the Near ring")

    scenario("a walled yard just outside the ring", yard(15.3), expect=walled)
    scenario("a walled yard with room just outside the ring", yard(19), expect=wants({"Near"}))
    # A square yard as tight leaves its corners: the Near ring finds them.
    scenario("a square yard just outside the ring", square_yard(15), expect=wants({"Near"}))
    for budget in (0, 1, 7, 60, 200):
        scenario(
            f"an open field on a budget of {budget}",
            open_field,
            budget=budget,
            expect=wants({"Open", "Covered", "Near", "Junction"} if budget else {"Junction"}),
        )
    scenario(f"a walled yard on a budget of {PUZZLES['RayBudget']}", yard(15.3), seeds=range(1, 4), expect=walled)


# A row of LightTowerModel's or TowerPuzzleModels': its name, size, place, turn and flags.
MODEL_ROW = re.compile(
    r'^\t\{ "([^"]+)", V\((-?[\d.]+), (-?[\d.]+), (-?[\d.]+)\), at\((-?[\d.]+), (-?[\d.]+), (-?[\d.]+)((?:, -?[\d.]+)*)\), '
    r'(?:rgb\([^)]*\)|[\w.]+), [\w.]+(?:, "([^"]*)")?',
    re.M,
)


def posed(v, angles):
    """`v` as CFrame.Angles turns it, in degrees: about Z, then Y, then X."""
    rx, ry, rz = (math.radians(a) for a in angles)
    x, y = v.X * math.cos(rz) - v.Y * math.sin(rz), v.X * math.sin(rz) + v.Y * math.cos(rz)
    x, z = x * math.cos(ry) + v.Z * math.sin(ry), v.Z * math.cos(ry) - x * math.sin(ry)
    return V3(x, y * math.cos(rx) - z * math.sin(rx), y * math.sin(rx) + z * math.cos(rx))


def looks_on_tower_checks(rows, centre):
    """What stands out of the box in its looks (TowerPuzzleModels: the rain hood, the open door, the
    conduit) goes into nothing on the tower either. Each part by the box round it, in the tower's space."""
    looks = luau.read(*LOOKS_PATH)
    hinge = re.search(r"^local HINGE = at\((-?[\d.]+), (-?[\d.]+), (-?[\d.]+), 0, (-?[\d.]+), 0\)", looks, re.M)
    if not check(hinge, "TowerPuzzleModels' HINGE is gone, or turns about more than Y"):
        return
    pin, swing = V3(*(float(hinge.group(i)) for i in (1, 2, 3))), (0, float(hinge.group(4)), 0)
    for table in ("CABINET", "DOOR", "FITTINGS"):
        block = re.search(rf"^local {table} = \{{\n(.*?)^\}}", looks, re.M | re.S)
        text = block.group(1) if block else ""
        parts, named = list(MODEL_ROW.finditer(text)), re.findall(r'\{\s*"', text)
        check(
            parts and len(parts) == len(named),
            f"{len(parts)} of the {len(named)} rows in TowerPuzzleModels' {table} could be read; the pattern stopped matching",
        )
        for match in parts:
            half = V3(*(float(match.group(i)) for i in (2, 3, 4))) * 0.5
            at = V3(*(float(match.group(i)) for i in (5, 6, 7)))
            angles = ([float(v) for v in match.group(8).split(",")[1:]] + [0, 0, 0])[:3]
            corners = []
            for signs in itertools.product((-1, 1), repeat=3):
                corner = at + posed(V3(half.X * signs[0], half.Y * signs[1], half.Z * signs[2]), angles)
                if table == "DOOR":
                    corner = pin + posed(corner, swing)
                # The box looks out along the tower's +Z, and its own front is -Z: half a turn about Y.
                corners.append((centre.X - corner.X, centre.Y + corner.Y, centre.Z - corner.Z))
            low, high = [min(axis) for axis in zip(*corners)], [max(axis) for axis in zip(*corners)]
            for row in rows:
                size, c = row["size"] * 0.5, row["centre"]
                if row["clear"]:
                    continue
                inset = 0.01  # it may rest against the housing, as its lugs and its flange do
                into = (
                    low[0] + inset < c.X + size.X
                    and high[0] - inset > c.X - size.X
                    and low[1] + inset < c.Y + size.Y
                    and high[1] - inset > c.Y - size.Y
                    and low[2] + inset < c.Z + size.Z
                    and high[2] - inset > c.Z - size.Z
                )
                check(not into, f"the junction box's {match.group(1)} goes into the built-in tower's {row['name']}")


def junction_checks():
    """The junction box's first aim, cast at the built-in light tower, lands on the
    generator housing beside the Panel, and the box mounted there touches nothing
    of the tower but the face it is bolted to: not the roof's overhang, the Panel
    or a door handle."""
    model = luau.read(*MODEL_PATH)
    rows = []
    for match in MODEL_ROW.finditer(model):
        name = match.group(1)
        size = V3(*(float(match.group(i)) for i in (2, 3, 4)))
        centre = V3(*(float(match.group(i)) for i in (5, 6, 7)))
        angles = [float(v) for v in match.group(8).split(",")[1:]] if match.group(8) else []
        flags = (match.group(9) or "").split()
        if any(abs(a) % 180 not in (0.0, 90.0) for a in angles):
            continue  # a slanted part: none sits on the housing's front
        if any(abs(a) % 180 == 90.0 for a in angles[:3]):
            # A quarter turn swaps two sides; only cylinders and trim are turned, so the box is a fair stand-in.
            rx, ry, rz = (angles + [0, 0, 0])[:3]
            sx, sy, sz = size.X, size.Y, size.Z
            if abs(rx) % 180 == 90:
                sy, sz = sz, sy
            if abs(ry) % 180 == 90:
                sx, sz = sz, sx
            if abs(rz) % 180 == 90:
                sx, sy = sy, sx
            size = V3(sx, sy, sz)
        rows.append(
            {
                "name": name,
                "size": size,
                "centre": centre,
                "clear": "clear" in flags,
                "ghost": "ghost" in flags,
                "solid": "solid" in flags,
            }
        )
    named = {row["name"]: row for row in rows}
    if not check({"Housing", "Roof", "Panel", "Base"} <= set(named), "LightTowerModel's Housing, Roof, Panel or Base rows are gone"):
        return
    base = named["Base"]
    box_centre = V3(base["centre"].X, 0, base["centre"].Z)
    top = max(row["centre"].Y + row["size"].Y / 2 for row in rows)
    box_centre.Y = top / 2
    box_size = V3(base["size"].X, top, base["size"].Z)
    front, axis = V3(0, 0, 1), V3(1, 0, 0)
    panel = named["Panel"]["centre"]
    aims = junction_aims(box_centre, box_size, front, axis, panel)
    first = aims[0]
    check(
        abs(abs(first.X - panel.X) - PUZZLES["JunctionFromPanel"]) < 1e-6 and abs(first.Y - PUZZLES["JunctionHeight"]) < 1e-6,
        f"junctionAims' first aim {first} is not JunctionFromPanel along the trailer from the Panel at JunctionHeight",
    )
    check(abs(first.Z - box_centre.Z) < 1e-6, f"junctionAims' first aim {first} is off the tower's middle plane")
    bare = junction_aims(box_centre, box_size, front, axis, None)
    check(
        abs(bare[0].X - (box_centre.X - JUNCTION_SLIDE)) < 1e-6 and abs(bare[2].X - box_centre.X) < 1e-6,
        "junctionAims without a Panel is no longer JUNCTION_SLIDE either side of the middle, then the middle",
    )

    # The face ray: from in front of the tower's box back along -front, the first part it meets.
    start = first + front * (box_size.Z / 2 + JUNCTION_REACH)
    end = start - front * (box_size.Z / 2 + JUNCTION_REACH + JUNCTION_PAST)
    hit, depth = None, -math.inf
    for row in rows:
        if row["ghost"]:
            continue
        half = row["size"] * 0.5
        c = row["centre"]
        if c.X - half.X <= first.X <= c.X + half.X and c.Y - half.Y <= first.Y <= c.Y + half.Y:
            face = c.Z + half.Z
            if end.Z <= face <= start.Z and face > depth:
                hit, depth = row, face
    if not check(hit is not None and hit["name"] == "Housing", f"the junction box's first aim meets {hit and hit['name']}, not the Housing"):
        return
    check(not hit["clear"], f"the junction box's face is a see-through part (Transparency {INVISIBLE} or more)")
    check(
        0 < FLAT_FACE <= 1 and 0 < FACING <= 1,
        f"FLAT_FACE ({FLAT_FACE}) and FACING ({FACING}) must sit in (0, 1], or no face ever takes the junction box",
    )
    size = PUZZLES["JunctionSize"]
    centre = V3(first.X, first.Y, depth + size.Z / 2 + JUNCTION_GAP)
    check(
        (centre - panel).Magnitude >= size.X / 2 + JUNCTION_CLEAR,
        f"the junction box's middle is {(centre - panel).Magnitude:.2f} from the Panel's: under JunctionSize.X / 2 + {JUNCTION_CLEAR}",
    )
    housing = named["Housing"]
    check(
        housing["centre"].X - housing["size"].X / 2 <= first.X <= housing["centre"].X + housing["size"].X / 2,
        "the junction box's aim is off the end of the housing",
    )
    # It may rest against trim (it sits on the wheel's fender a fifth of a stud), but never run into
    # anything solid (the roof's overhang above all, C13) or over the Panel and what is on it.
    keep_clear = {"Panel", "Panel Label", "Gauge", "Gauge Rim", "Stop Button", "Indicator", "Door Handle"}
    for row in rows:
        if row is hit or row["clear"] or not (row["solid"] or row["name"] in keep_clear):
            continue
        half, c = row["size"] * 0.5, row["centre"]
        inset = 0.01
        overlaps = (
            c.X - half.X < centre.X + size.X / 2 - inset
            and c.X + half.X > centre.X - size.X / 2 + inset
            and c.Y - half.Y < centre.Y + size.Y / 2 - inset
            and c.Y + half.Y > centre.Y - size.Y / 2 + inset
            and c.Z - half.Z < centre.Z + size.Z / 2 - inset
            and c.Z + half.Z > centre.Z - size.Z / 2 + inset
        )
        check(not overlaps, f"the junction box on the built-in tower runs into its {row['name']} (JunctionHeight {PUZZLES['JunctionHeight']})")
    looks_on_tower_checks(rows, centre)


def search_checks():
    radius = PUZZLES["SearchRadius"]
    low, high = PUZZLES["SearchOffset"]
    for seed in range(10000):
        rng = Rng(seed)
        thing = V3(rng.NextNumber(-50, 50), rng.NextNumber(-3, 3), rng.NextNumber(-50, 50))
        holes = rng.NextInteger(0, 8)
        lumps = Rng(seed + 77777)

        def ground_below(point, drop, holes=holes, lumps=lumps):
            if lumps.NextInteger(1, 8) <= holes:
                return None, None
            height = thing.Y + lumps.NextNumber(-5, 5)
            if not (point.Y - drop <= height <= point.Y + GROUND_RISE):
                return None, None
            return V3(point.X, height, point.Z), None

        centre = search_centre(thing, rng, lambda point, drop: ground_below(point, drop)[0])
        away = flat_distance(centre, thing)
        on = away < 1e-9 and abs(centre.Y - thing.Y) < 1e-9
        check(
            on or (low - 1e-6 <= away <= high + 1e-6 and abs(centre.Y - thing.Y) <= SEARCH_STEP),
            f"seed {seed}: the circle's centre is {away:.2f} from the thing and {centre.Y - thing.Y:+.2f} up",
        )
        check(away <= radius, f"seed {seed}: the thing is {away:.2f} from the circle's centre, outside its {radius}")
        if problems:
            return


def deal_checks():
    kinds = PUZZLES["PanelKinds"]
    for seed in range(200):
        dealt = deal_panels(len(kinds), Rng(seed))
        check(sorted(dealt) == sorted(kinds), f"seed {seed}: dealPanels({len(kinds)}) gave {dealt}, not every PanelKind once")
        more = deal_panels(len(kinds) + 2, Rng(seed))
        check(more[: len(kinds)] == dealt and more[len(kinds):] == dealt[:2], f"seed {seed}: dealPanels repeats before every kind is out")
        check(deal_panels(0, Rng(seed)) == [] and deal_panels(-3, Rng(seed)) == [], "dealPanels dealt for a count of nothing")
    firsts = {deal_panels(1, Rng(seed))[0] for seed in range(200)}
    check(firsts == set(kinds), f"200 rounds dealt tower 4 only {sorted(firsts)}")


# ── Copy and names ──────────────────────────────────────────────────────────

# Each new line and the arguments the code passes it, in order (d: a number, the tower's unless
# said; s: a name, the spoken code or the spoken order, a boss or a panel's title). "" takes none.
COPY_ARGS = {
    "SayFuse": "d", "SayCode": "d", "SaySwitches": "d", "SayPanel": "d", "SayGotFuse": "", "SayReadCode": "s",
    "SayReadOrder": "s", "ClauseFuse": "d", "ClauseCode": "d", "ClauseSwitches": "d", "ClausePanel": "d",
    "HintFuse": "d", "HintFuseCarry": "d", "HintFuseHeld": "s", "HintCode": "d", "HintCodeKnown": "sd",
    "HintSwitches": "d", "HintSwitchesKnown": "sd", "HintPanel": "d", "RingSealed": "", "RingFuse": "",
    "RingFuseCarry": "", "RingFuseHeld": "s", "RingCode": "", "RingCodeKnown": "s", "RingSwitches": "",
    "RingSwitchesKnown": "s", "RingPanel": "", "StampReady": "d", "StampFuseDropped": "", "ArrowFuse": "",
    "ArrowNote": "", "ArrowTag": "", "PromptFuse": "", "PadHeading": "d", "PadStatus": "", "SwitchTitle": "d",
    "SwitchInstruction": "", "PanelTitle": "ds", "BoxNoFuse": "", "BoxLocked": "", "BoxSwitches": "",
    "BoxWiring": "", "BoxReady": "", "ReplyStepUp": "", "ReplyWait": "", "ReplyLocked": "", "ReplyWrongCode": "",
    "ReplyUnlocked": "", "ReplyWrongOrder": "", "ReplySwitchesSet": "", "ReplyFault": "", "ReplyFixed": "",
    "ReplyDone": "", "ReplyFuseTaken": "", "ReplyPutDown": "", "ReplyNoFuse": "",
    # Every other Campaign line that takes an argument, and two the lobby and the finale show bare. A wave
    # (LobbyTowers, SayNoSites, SayNoSitesSignal, Poster*, HintNoSites, WaveLabel, FinaleLabel), a count
    # (LobbyTowers' and the posters' towers lit and total), a percentage (RingLighting) or the boss's name
    # (SayThreat) where it is not the tower. HintHoldOut takes none, though the card passes it the finale
    # wave all the same (COPY_SPARE_ARGS).
    "LobbyTowers": "dd", "LobbyFinale": "", "ClauseTower": "d", "ClauseSignal": "d", "ClauseFinaleSignal": "d",
    "SayUnlock": "d", "SayLit": "d", "SayThreat": "sd", "SayBlown": "d", "SayRelit": "d", "SayAllLitSignal": "d",
    "SayNoSites": "d", "SayNoSitesSignal": "d", "PosterVerdictWin": "dd", "PosterVerdictLoss": "ddd",
    "PosterVerdictFinale": "dd", "PosterVerdictWally": "dd", "PosterVerdictWatched": "dd", "PosterVerdictLossNoTowers": "d",
    "PosterVerdictFinaleSignal": "dd", "PosterReached": "d", "HintGetTo": "d", "HintOut": "d",
    "HintPowerOnTower": "d", "HintThreat": "d", "HintHoldOut": "", "HintNoSites": "d", "RingLighting": "d",
    "StampLit": "d", "StampLost": "d", "ArrowTower": "d", "WaveLabel": "d", "FinaleLabel": "d",
}
# A player's name on the card: Roblox display names run to 20 characters.
LONGEST_NAME = "W" * 20


def copy_checks():
    longest_code = " ".join("8" * PUZZLES["CodeDigits"])
    longest_order = ", ".join(sorted(WIRES, key=len, reverse=True)[: PUZZLES["SwitchCount"]])
    for key, wanted in COPY_ARGS.items():
        text = COPY.get(key)
        if not check(isinstance(text, str), f"Copy.{key} is missing"):
            continue
        found = "".join(re.findall(r"%([ds])", text.replace("%%", "")))
        check(found == wanted, f"Copy.{key} takes %{', %'.join(found) or ' nothing'}, but the code passes {wanted or 'nothing'}: {text!r}")
        check("beacon" not in text.lower(), f"Copy.{key} says \"beacon\" on screen: {text!r}")
        if key.startswith(("Hint", "Ring")):
            subs = {
                "HintFuseHeld": LONGEST_NAME, "RingFuseHeld": LONGEST_NAME, "HintCodeKnown": longest_code,
                "RingCodeKnown": longest_code, "HintSwitchesKnown": longest_order, "RingSwitchesKnown": longest_order,
            }
            values = [subs.get(key, "") if kind == "s" else str(TOWERS["MaxTowers"]) for kind in wanted]
            shown = text
            for value in values:
                shown = re.sub(r"%[ds]", lambda _m, v=value: v, shown, count=1)
            check(len(shown) <= 52, f"Copy.{key} is {len(shown)} characters with its longest values (at most 52): {shown!r}")


# ── the phone card's one row ────────────────────────────────────────────────
#
# On a phone the Campaign card is one row, CompactWidth less two Pad (224 reference px), drawn at the 0.75
# floor, where TextSize.Tiny (12) is the 9 real px no text may go under (docs/UI_MOTION.md). A stamp, the
# readout of the ring a player stands in or an urgent step line takes it, TextScaled (CampaignController's
# newLine), so a line too wide for 224 px at 12 is drawn smaller than that. The 52-character cap above is the
# desktop's proxy; this measures.

# Oswald Regular (UITheme.Font.Heading, the face of every line that can take the row), thousandths of an em
# per character, read from the TTF's hmtx table. No kerning, so a sum is never narrower than Roblox draws it
# (checked against a kerned layout of every line below: 0 to 143 per mille wider). Anything else counts a
# whole em, as a fallback glyph would.
OSWALD_EM = {
    " ": 229, "A": 492, "B": 524, "C": 515, "D": 527, "E": 407, "F": 391, "G": 535, "H": 561, "I": 248,
    "J": 301, "K": 495, "L": 397, "M": 660, "N": 528, "O": 539, "P": 480, "Q": 541, "R": 519, "S": 473,
    "T": 413, "U": 543, "V": 505, "W": 729, "X": 482, "Y": 481, "Z": 417, "0": 517, "1": 378, "2": 478,
    "3": 477, "4": 483, "5": 476, "6": 503, "7": 386, "8": 499, "9": 502, ",": 187, ".": 188, "'": 127,
    "%": 891, "—": 1030, "–": 559, "-": 303, ":": 197, "·": 176, "…": 553, "?": 483, "!": 208,
}
# Every Copy line that can take the row: the stamps (onBeat), the ring readouts (readoutFor, RingLighting
# measured with its dots below) and the urgent step lines (stepFor: the target's puzzle, a tower under
# attack). puzzleWords' lines are all here, the ring's and the step line's, but for HintSwitchesKnown, which
# is measured only if the code builds a phone's step line with it (phone_row_checks asks).
PHONE_LINES = (
    "StampLit", "StampLost", "StampReady", "StampFuseDropped", "StampPower", "HudSignal", "StampLive",
    "StampSignal", "StampChopper", "RingIdle", "RingBlocked", "RingLit", "RingRelight", "RingSealed", "RingFuse",
    "RingFuseCarry", "RingFuseHeld", "RingCode", "RingCodeKnown", "RingSwitches", "RingSwitchesKnown",
    "RingPanel", "HintFuse", "HintFuseCarry", "HintFuseHeld", "HintCode", "HintCodeKnown", "HintSwitches",
    "HintPanel", "HintThreat",
)
# What each %s on the row is filled with: a display name, the spoken code or the spoken order.
PHONE_TEXT = {
    "RingFuseHeld": "name", "HintFuseHeld": "name", "RingCodeKnown": "code", "HintCodeKnown": "code",
    "RingSwitchesKnown": "order", "HintSwitchesKnown": "order",
}
FORMAT_FIELD = re.compile(r"%[-+ #0]*\d*(?:\.\d+)?[a-zA-Z]")


def oswald_em(text):
    return sum(OSWALD_EM.get(ch, 1000) for ch in text) / 1000


def format_fields(line):
    """A format string's fields, by letter, in order (%% is no field)."""
    return [field[-1] for field in FORMAT_FIELD.findall(line.replace("%%", ""))]


def formatted(line, values):
    """`line` as string.format draws it with `values`, in order."""
    queue = list(values)
    return re.sub(r"%%|" + FORMAT_FIELD.pattern, lambda m: "%" if m.group(0) == "%%" else str(queue.pop(0)), line)


def scoped(path, header):
    """luau.tight() of the top-level function `header` in the file at `path`, or None when it has none."""
    body = luau.body_of(luau.read(*path), header)
    return luau.tight(body + "\nend") if body is not None else None


def phone_row_checks():
    """Every line that can take the phone card's one row fits it at TextSize.Tiny with its widest values.
    Returns how many lines it measured."""
    card = luau.read(*CARD_UI_PATH)
    sizes = luau.numbers_in(card, "local CARD = table.freeze({", "CompactWidth", "Pad")
    cut = re.search(r"^\tNameChars = (\d+),", luau.block_after(card, "local CARD = table.freeze({"), re.M)
    # A display name runs to 20 characters. On a phone, carrierOf leaves one of NameChars or fewer whole, and cuts
    # a longer one to NameChars (the last an ellipsis, narrower than a W) only when Roblox measures its line too
    # wide for the row; so NameChars W's is the widest name the row ever draws. No NameChars: no name is cut.
    name_chars = min(int(cut.group(1)), 20) if cut else 20
    theme = luau.read(*THEME_PATH)
    tiny = luau.numbers_in(theme, "UITheme.TextSize = table.freeze({", "Tiny")["Tiny"]
    row = sizes["CompactWidth"] - 2 * sizes["Pad"]
    room = row / tiny
    check(
        re.search(r"^\tHeading = Enum\.Font\.Oswald,", luau.block_after(theme, "UITheme.Font = table.freeze({"), re.M)
        is not None,
        "UITheme.Font.Heading is no longer Oswald, the face OSWALD_EM measures the phone card's row in",
    )
    layout = scoped(CARD_UI_PATH, "local function applyLayout(") or ""
    check(
        "UDim2.fromOffset(if compact then CARD.CompactWidth else CARD.Width, cardHeight())" in layout
        and "label.Size = UDim2.new(1, -CARD.Pad * 2, 0, height)" in layout,
        "applyLayout no longer makes the phone's row CompactWidth less two Pad wide, the width phone_row_checks "
        "measures every line that can take it against",
    )

    # Which lines can take the row, from the code that builds them.
    words = scoped(CARD_UI_PATH, "local function puzzleWords(") or ""
    lines = list(PHONE_LINES)
    if not re.search(r"\bif inRing or state\.compact then string\.format\(COPY\.RingSwitchesKnown, shown\)", words):
        lines.append("HintSwitchesKnown")  # a phone builds the switch order's step line as the desktop does
    named = set(re.findall(r"\bCOPY\.(\w+)", words))
    for header in ("local function onBeat(", "local function readoutFor("):
        named |= set(re.findall(r"\bCOPY\.(\w+)", scoped(CARD_UI_PATH, header) or ""))
    steps = scoped(CARD_UI_PATH, "local function stepFor(") or ""
    for urgent in re.findall(r"\breturn ((?:(?!\breturn\b).)*?), FONT\.\w+, true\b", steps):
        named |= set(re.findall(r"\bCOPY\.(\w+)", urgent))
    if "HintSwitchesKnown" not in lines:
        named.discard("HintSwitchesKnown")
    for key in sorted(named - set(lines) - {"RingLighting"}):
        check(
            False,
            f"Copy.{key} can take the phone card's one row (a stamp, a ring readout or an urgent step line) but "
            "phone_row_checks does not measure it: add it to PHONE_LINES",
        )
    check(
        len(named) >= 25, f"the phone row's producers named only {len(named)} Copy lines; their patterns stopped matching"
    )

    # Each at its widest: the widest tower number, code and switch bank by advance, the widest name.
    tower = max((str(n) for n in range(1, TOWERS["MaxTowers"] + 1)), key=oswald_em)
    digit = int(max("0123456789", key=oswald_em))
    count = PUZZLES["SwitchCount"]
    bank = sorted(WIRES, key=oswald_em, reverse=True)[:count]
    fills = {
        "name": "W" * name_chars,
        "code": code_spoken({"digits": [digit] * PUZZLES["CodeDigits"]}),
        "order": order_spoken({"bank": bank, "order": list(range(1, count + 1))}),
    }
    for key in lines:
        line = COPY.get(key)
        if not check(isinstance(line, str), f"Copy.{key} is missing"):
            continue
        values = [tower if field == "d" else fills.get(PHONE_TEXT.get(key)) for field in format_fields(line)]
        if not check(
            None not in values, f"phone_row_checks does not know what fills Copy.{key}'s %s: add it to PHONE_TEXT"
        ):
            continue
        shown = formatted(line, values)
        check(
            oswald_em(shown) <= room,
            f"Copy.{key} is {oswald_em(shown):.2f} em with its widest values, over the {room:.2f} that fit the phone "
            f"card's {row}-px row at TextSize.Tiny ({tiny}): TextScaled would draw it under 9 real px: {shown!r}",
        )
    # The readout while a ring fills: the percentage and a dot per worker out of MaxWorkers, an em each (not Oswald's).
    lighting = formatted(COPY.get("RingLighting", ""), [100]) + " " + "●" * TOWERS["MaxWorkers"]
    check(
        oswald_em(lighting) <= room,
        f"the ring readout {lighting!r} is {oswald_em(lighting):.2f} em, over the {room:.2f} that fit the phone "
        "card's row",
    )
    return len(lines) + 1


def fold(name):
    """MapConfig.folderMatches' fold (ModelKit.fold): case, spaces, punctuation, one trailing 's'."""
    folded = re.sub(r"[^0-9a-z]", "", name.lower())
    if len(folded) > 1 and folded.endswith("s"):
        folded = folded[:-1]
    return folded


def name_checks():
    names = set()
    for key, value in MODELS.items():
        if isinstance(key, str) and key.endswith("Name") and isinstance(value, str):
            for n in range(0, TOWERS["MaxTowers"] + 1):
                names.add(value.replace("%d", str(n)))
            names.add(re.sub(r"\s*%d", "", value))
    for n in range(1, TOWERS["MaxTowers"] + 1):
        names.add(f"{MODELS['PuzzleSpot']} {n}")
    names.add(MODELS["PuzzleSpot"])
    for path in (SPOTS_PATH, PROPS_PATH, LOOKS_PATH):
        text = luau.read(*path)
        names |= set(re.findall(r'\.Name = "([^"]+)"', text))
        names |= set(re.findall(r'\b(?:piece|run)\(\s*"([^"]+)"', text))
        names |= set(re.findall(r'\{\s*"([^"]+)",\s*(?:V\(|KEY_SIZE)', text))
        names |= set(re.findall(r'cube\("([^"]+)"', text))
    reasons = set(re.findall(r'return false, "([^"]+)"', SPOTS)) | {UNMEASURED}
    names |= {"Puzzle " + reason for reason in reasons}
    check(len(reasons) >= 10, f"the name test found only {len(reasons)} of judge's reasons; its pattern stopped matching")
    taken = {fold(f"Beacon {n}") for n in range(1, 5)}
    for name in sorted(names):
        check(
            fold(name) not in taken and not PUZZLE_SPOT_RE.fullmatch(fold(name)),
            f"{name!r} folds to {fold(name)!r}, which is a Crossroads puzzle beacon's name: PuzzleService would take it for one",
        )
    check(
        fold(MODELS["PuzzleSpot"]) != fold(MODELS["TowerSpot"]),
        "a Light Tower Puzzle Spot must never fold to a Light Tower Spot: it would place a tower",
    )
    check(len(names) > 40, f"the name test found only {len(names)} names to check; its patterns stopped matching")


# ── pacing and brute force ──────────────────────────────────────────────────

# The worst a puzzle takes a slow team, seconds, by kind (the design's budgets).
WORST = {"Fuse": 35, "Code": 40, "Switches": 40, "Panel": 20}
TYPICAL = {"Fuse": 22, "Code": 25, "Switches": 25, "Panel": 12}
SLOW_TEAM = {"speed": 5, "charge": 1.75, "regroup": 30}
ROUTES = {3: 880, 4: 1200, 5: 1500}


def mmss(seconds):
    seconds = int(round(seconds))
    return f"{seconds // 60}:{seconds % 60:02d}"


def pacing_checks():
    schedule = luau.build(luau.PREP)
    luau.extend(schedule, 24)
    overtime = next(
        (e["startsAt"] for e in schedule if e["phase"] == "Active" and e["rung"] == luau.LADDER["Rows"] + 1), None
    )
    if not check(overtime is not None, "the ladder has no overtime wave to measure against"):
        return []
    margins = []
    for count, route in ROUTES.items():
        fractions = SITES["Fractions"].get(count)
        if not check(fractions is not None, f"Sites.Fractions has no row for {count} towers"):
            continue
        along = [f * route for f in fractions]
        first = min(max(along[0], SITES["FirstBandMin"]), SITES["FirstBandMax"])
        hops = [first] + [min(b - a, SITES["MaxHop"]) for a, b in zip(along, along[1:])]
        t = luau.PREP
        for index in range(count):
            walk_time = hops[index] / SLOW_TEAM["speed"]
            if index == 0:
                walk_time = max(walk_time - luau.PREP, 0)
            t += walk_time + WORST[kind_for(index + 1)] + TOWERS["BaseSeconds"][index] * SLOW_TEAM["charge"] + SLOW_TEAM["regroup"]
            if index < count - 1:
                t += TOWERS["UnlockDelay"]
        margins.append((count, route, t, overtime - t))
        check(
            t < overtime,
            f"{count} towers on a {route}-stud route: a slow team with the worst puzzle budgets lights its last tower at "
            f"{mmss(t)}, at or after overtime ({mmss(overtime)})",
        )
    return margins


def brute_force_checks():
    combos = 10 ** PUZZLES["CodeDigits"] - 10  # never all one digit
    tries = (combos + 1) / 2
    cycle = PUZZLES["CodeLockAfter"] * PUZZLES["CodeCooldown"] + PUZZLES["CodeLockSeconds"]
    solo = tries / PUZZLES["CodeLockAfter"] * cycle
    check(solo >= 300, f"guessing the code averages {solo:.0f} s for one player: under 300 s, quicker than finding the note")
    check(solo / 4 >= 60, f"guessing the code averages {solo / 4:.0f} s for four players rotating: under 60 s")
    orders = math.factorial(PUZZLES["SwitchCount"]) - 1  # never left to right
    press = 0.35
    per_try = PUZZLES["SwitchCount"] * press + PUZZLES["SwitchCooldown"]
    cycle = PUZZLES["SwitchLockAfter"] * per_try + PUZZLES["SwitchLockSeconds"]
    switches = (orders + 1) / 2 / PUZZLES["SwitchLockAfter"] * cycle
    check(
        switches >= 2 * TYPICAL["Switches"],
        f"guessing the switches averages {switches:.0f} s for one player, under twice the reading budget ({2 * TYPICAL['Switches']} s)",
    )
    # Information, not a check: four players taking turns on their own boards, each with their own tries and
    # lockout (TowerPuzzles keeps them per player), so the squad's k-th try is in round ceil(k / 4). The mean
    # over where the answer lies, each try thrown in full (SwitchCount presses) before it is sent. Under the
    # reading budget, and the design accepts it: a coordinated squad can match a reader on the switches, and
    # the code (solo / 4 above) still takes them minutes.
    squad = 4
    first = PUZZLES["SwitchCount"] * press
    times = []
    for k in range(1, orders + 1):
        locks, tries = divmod((k - 1) // squad, PUZZLES["SwitchLockAfter"])
        times.append(first + locks * cycle + tries * per_try)
    return solo, switches, sum(times) / len(times)


# ── the pins ────────────────────────────────────────────────────────────────

PIN_SOURCES = (
    (SPOTS_PATH, "function TowerPuzzleSpots.kindFor(", "kind_for"),
    (SPOTS_PATH, "function TowerPuzzleSpots.dealPanels(", "deal_panels"),
    (SPOTS_PATH, "function TowerPuzzleSpots.candidates(", "candidates"),
    (SPOTS_PATH, "local function stepOk(", "step_ok"),
    (SPOTS_PATH, "local function legOk(", "leg_ok"),
    (SPOTS_PATH, "local function wayOf(", "way_of"),
    (SPOTS_PATH, "function TowerPuzzleSpots.judge(", "judge"),
    (SPOTS_PATH, "function TowerPuzzleSpots.pick(", "pick"),
    (SPOTS_PATH, "function TowerPuzzleSpots.searchSpot(", "search_spot"),
    (SPOTS_PATH, "function TowerPuzzleSpots.junctionAims(", "junction_aims"),
    (SPOTS_PATH, "function TowerPuzzleSpots.searchCentre(", "search_centre"),
    (CODE_PATH, "local function rollDate(", "roll_date"),
    (CODE_PATH, "local function allSame(", "all_same"),
    (CODE_PATH, "function TowerCode.generate(", "code_generate"),
    (CODE_PATH, "function TowerCode.answer(", "code_answer"),
    (CODE_PATH, "function TowerCode.spoken(", "code_spoken"),
    (CODE_PATH, "function TowerCode.surfaces(", "code_surfaces"),
    (ORDER_PATH, "local function rollDate(", "roll_date"),
    (ORDER_PATH, "local function shuffled(", "shuffled"),
    (ORDER_PATH, "local function inPlace(", "in_place"),
    (ORDER_PATH, "function TowerOrder.generate(", "order_generate"),
    (ORDER_PATH, "function TowerOrder.order(", "order_order"),
    (ORDER_PATH, "function TowerOrder.answer(", "order_answer"),
    (ORDER_PATH, "function TowerOrder.colours(", "order_colours"),
    (ORDER_PATH, "function TowerOrder.spoken(", "order_spoken"),
    (ORDER_PATH, "function TowerOrder.surfaces(", "order_surfaces"),
)


# ════════════════════════════════════════════════════════════════════════════
#  THE LEAD'S HOOK (plan AFTER 2): post-merge guards and Lane 1's pins
# ════════════════════════════════════════════════════════════════════════════
#
# Filled after the lanes merged. Lane 2's checks above hold the spot search and
# the two templates; these hold the wiring in Lane 1's and Lane 3's files that
# nothing above can run:
#
#   LEAD_PIN_SOURCES  (path, header, ported_as) rows, PIN_SOURCES' shape: Towers.unlock
#                     (unchanged), Towers.seal, Towers.solve and TowerPuzzles.needs.
#                     --pins prints them after Lane 2's.
#   LEAD_PORTED       their text, LUAU_PORTED's shape (pasted from --pins). Each is
#                     ported below and run in lead_checks(): the three moves between
#                     tower states and the unlock CampaignService makes of them.
#   LEAD_GUARDS       (path, scope, regex over luau.tight() text, message[, present])
#                     rows. `scope` is the header of the top-level function the
#                     regex is run on (body_of), or None for the whole file;
#                     `present` False is a pattern that must NOT match. Inside a
#                     scope a gap is tempered ((?:(?!...).)*) rather than a bare
#                     .*, so it cannot reach a sibling's copy of the same line.
#                     The first pass held the merge; the second the reviewers'
#                     lifecycle, exploit, contract and route findings and the fix
#                     round's changes, each row proven red on a mutant of what it
#                     holds.
#   contract_checks() what the server and the card share by name: the step words,
#                     the beats the card stamps, every Copy call's arguments.

SERVICE_PATH = ("src", "server", "Round", "CampaignService.lua")
TOWERS_PATH = ("src", "server", "Round", "Campaign", "Towers.lua")
PUZZLES_PATH = ("src", "server", "Round", "Campaign", "TowerPuzzles.lua")
PROMPT_PATH = ("src", "client", "UI", "PromptController.lua")
VAULT_UI_PATH = ("src", "client", "UI", "VaultController.lua")
GENERATOR_UI_PATH = ("src", "client", "UI", "GeneratorController.lua")
CLIENT_INIT_PATH = ("src", "client", "init.client.lua")
REMOTES_PATH = ("src", "shared", "Net", "Remotes.lua")
TOWER_UI_PATH = ("src", "client", "UI", "TowerPuzzleController.lua")
FINALE_PATH = ("src", "server", "Round", "Campaign", "Finale.lua")

TOWER_STATES = ("Locked", "Sealed", "Dark", "Kindling", "Lit", "Blown")  # Types.TowerState


def tower_unlock(tower):  # Towers.unlock
    if tower["state"] == "Locked":
        tower["state"] = "Dark"
        tower["progress"] = 0
        tower["kindled"] = False


def tower_seal(tower):  # Towers.seal
    if tower["state"] == "Locked":
        tower["state"] = "Sealed"
        tower["progress"] = 0
        tower["kindled"] = False


def tower_solve(tower):  # Towers.solve
    if tower["state"] == "Sealed":
        tower["state"] = "Dark"
        tower["progress"] = 0
        tower["kindled"] = False


def puzzle_needs(tower, enabled, skip):  # TowerPuzzles.needs (enabled: PUZZLES.Enabled, skip: DEBUG.SkipPuzzles)
    puzzle = tower.get("puzzle")
    return bool(enabled and not skip and puzzle is not None and not puzzle["solved"])


def unlock_tower(tower, enabled, skip, armed):
    """CampaignService's unlockTower, the states only (LEAD_GUARDS hold its text): a tower that
    needs its puzzle is sealed and armed; an arm that fails or throws is abandoned (its puzzle
    solved) and the tower solved; anything else is unlocked."""
    if puzzle_needs(tower, enabled, skip):
        tower_seal(tower)
        if not armed:
            tower["puzzle"]["solved"] = True  # TowerPuzzles.abandon
            tower_solve(tower)
    else:
        tower_unlock(tower)


LEAD_PIN_SOURCES = (
    (TOWERS_PATH, "function Towers.unlock(", "tower_unlock"),
    (TOWERS_PATH, "function Towers.seal(", "tower_seal"),
    (TOWERS_PATH, "function Towers.solve(", "tower_solve"),
    (PUZZLES_PATH, "function TowerPuzzles.needs(", "puzzle_needs"),
)
LEAD_PORTED = (
    (
        ('src', 'server', 'Round', 'Campaign', 'Towers.lua'),
        'function Towers.unlock(',
        'tower_unlock',
        'function Towers.unlock(tower: Tower) if tower.state == "Locked" then tower.state = "Dark" tower.'
        'progress = 0 tower.kindled = false end end'
    ),
    (
        ('src', 'server', 'Round', 'Campaign', 'Towers.lua'),
        'function Towers.seal(',
        'tower_seal',
        'function Towers.seal(tower: Tower) if tower.state == "Locked" then tower.state = "Sealed" tower.'
        'progress = 0 tower.kindled = false end end'
    ),
    (
        ('src', 'server', 'Round', 'Campaign', 'Towers.lua'),
        'function Towers.solve(',
        'tower_solve',
        'function Towers.solve(tower: Tower) if tower.state == "Sealed" then tower.state = "Dark" tower.p'
        'rogress = 0 tower.kindled = false end end'
    ),
    (
        ('src', 'server', 'Round', 'Campaign', 'TowerPuzzles.lua'),
        'function TowerPuzzles.needs(',
        'puzzle_needs',
        'function TowerPuzzles.needs(tower: Tower): boolean local puzzle = tower.puzzle return PUZZLES.En'
        'abled and not DEBUG.SkipPuzzles and puzzle ~= nil and not puzzle.solved end'
    ),
)

# What the merged wiring must keep doing, each in the function that does it.
REPLY_LEAK = r"\b(?:answer|order|deal|solution|spoken|values|code)\s*="
LEAD_GUARDS = (
    # CampaignService (Lane 1)
    (
        SERVICE_PATH,
        "local function stepTowers(",
        r'local state = tower\.state if state == "Sealed" then (?:(?!elseif state ~= "Locked" then).)*'
        r'(?:pcall\(TowerPuzzles\.step,|TowerPuzzles\.step\()(?:(?!elseif state ~= "Locked" then).)*'
        r'elseif state ~= "Locked" then',
        "stepTowers no longer sends a Sealed tower to TowerPuzzles.step in a branch of its own, ahead of its "
        '`elseif state ~= "Locked"` branch: a Sealed ring would charge before its puzzle is solved',
    ),
    (
        SERVICE_PATH,
        "local function stepTowers(",
        r'if state == "Sealed" then (?:(?!elseif state ~= "Locked" then).)*(?:pcall\(Towers\.step,|\bTowers\.step\()',
        "stepTowers calls Towers.step for a Sealed tower: its ring takes no workers and fills no bar until "
        "the puzzle is solved (Towers.step and its port in campaign_towers.py know nothing of Sealed)",
        False,
    ),
    (
        SERVICE_PATH,
        "local function gatherWorkers(",
        r'if tower\.state ~= "Locked" and tower\.state ~= "Sealed" and inRing\(tower, root\.Position\) then',
        "gatherWorkers no longer skips a Sealed tower: a sealed ring would count workers",
    ),
    (
        SERVICE_PATH,
        "local function unlockTower(",
        r"if TowerPuzzles\.needs\(tower\) then Towers\.seal\(tower\) local ok, armed, why = "
        r"pcall\(TowerPuzzles\.arm, context, tower\) if not ok or armed ~= true then "
        r"pcall\(TowerPuzzles\.abandon, context, tower\) Towers\.solve\(tower\)",
        "unlockTower no longer seals a tower that needs its puzzle, arms it, and on an arm that fails or "
        "throws abandons the puzzle and solves the tower: a tower could stay sealed for good",
    ),
    (
        SERVICE_PATH,
        "local function onPuzzleSolved(",
        r'Towers\.solve\(tower\) .*\bbeat\("TowerReady", .*\bsay\(string\.format\(COPY\.SayUnlock, tower\.index\)\)'
        r".*\brefreshObjective\(\) end$",
        "onPuzzleSolved no longer solves the tower, stamps TowerReady, says SayUnlock and refreshes the "
        "objective, in that order",
    ),
    (
        SERVICE_PATH,
        "local function teardown(",
        r"^local function teardown\(\) local ctx = context if not ctx or not ctx\.active then return end "
        r"local \w+, \w+ = pcall\(TowerPuzzles\.reset, ctx\)",
        "teardown no longer calls TowerPuzzles.reset straight after its opener, before the towers and the "
        "journal go: props, tags, reserved pads or FL_CarryingFuse would outlive the round",
    ),
    (
        SERVICE_PATH,
        "function CampaignService:start(",
        r"TowerPuzzleAct\.OnServerEvent:Connect\(function\([^)]*\) if live\(\) then "
        r"pcall\(TowerPuzzles\.onAct, context, ",
        "the TowerPuzzleAct handler no longer calls TowerPuzzles.onAct only behind live()",
    ),
    (
        SERVICE_PATH,
        None,
        r"(?:pcall\(TowerPuzzles\.onAct,|TowerPuzzles\.onAct\().*(?:pcall\(TowerPuzzles\.onAct,|TowerPuzzles\.onAct\()",
        "TowerPuzzles.onAct is called somewhere besides the TowerPuzzleAct handler behind live()",
        False,
    ),
    (
        SERVICE_PATH,
        "local function stepTowers(",
        r'if state == "Sealed" then local ok, event = pcall\(TowerPuzzles\.step, ctx, tower, dt, roster\) '
        r'if not ok then (?:(?!elseif event == "Solved").)*pcall\(TowerPuzzles\.abandon, ctx, tower\) '
        r'onPuzzleSolved\(tower\) elseif event == "Solved" then onPuzzleSolved\(tower\)',
        "stepTowers no longer abandons a puzzle whose step threw before it solves the tower (or no longer solves it "
        "on Solved): its props would stay tagged, its plate would keep taking aim and its carrier would keep "
        "FL_CarryingFuse and the cartridge all round",
    ),
    (
        SERVICE_PATH,
        "local function stepTowers(",
        r'local state = tower\.state if state == "Sealed" then (?:(?!\bfor _, tower in\b).)*\bend end refreshArrow\(\) '
        r"local out = Towers\.outCount\(ctx\.towers\)",
        "stepTowers no longer re-points the arrow after its loop over the towers: a fuse taken, dropped or sent home, "
        "or a note read, would leave the arrow on the old spot until something else moved it",
    ),
    (
        SERVICE_PATH,
        "function CampaignService:onPrep(",
        r"local (\w+), \w+ = pcall\(TowerPuzzles\.prepare, ctx\) if not \1 then (?:(?!\bend\b).)*"
        r"pcall\(TowerPuzzles\.reset, ctx\) end",
        "onPrep no longer resets the puzzles when TowerPuzzles.prepare throws: the towers planned before the throw "
        "would keep their puzzles and their reserved pads",
    ),
    (
        SERVICE_PATH,
        "function CampaignService:getClause(",
        r'local tower = ctx\.towers\[clauseTower\] if tower and tower\.state == "Sealed" then local ok, clause = '
        r'pcall\(TowerPuzzles\.clauseFor, tower\) if ok and typeof\(clause\) == "string" then return clause end end '
        r"return string\.format\(COPY\.ClauseTower, clauseTower\)",
        "getClause no longer names a Sealed tower's job (\"fit a fuse in light tower 1\") ahead of ClauseTower: the "
        "objective line would tell the team to fire up a ring that takes no workers",
    ),
    (
        SERVICE_PATH,
        "function CampaignService:start(",
        r"Players\.PlayerRemoving:Connect\(function\(player: Player\) pcall\(TowerPuzzles\.onLeft, context, player\) "
        r"end\)",
        "the PlayerRemoving hook no longer hands every leaver, Campaign round or not, to TowerPuzzles.onLeft: their "
        "throttle row and tries would outlive them, and a fuse they carried would wait for the next tick's backstop",
    ),
    (
        SERVICE_PATH,
        "function CampaignService:start(",
        r"stateChanged:connect\(function\(player: Player, newState: string\) if live\(\) then "
        r"pcall\(TowerPuzzles\.onState, context, player, newState\) end end\)(?:(?!PlayerRemoving).)*"
        r"wiped:connect\(function\(player: Player\) if live\(\) then pcall\(TowerPuzzles\.onLost, context, player\) "
        r"end end\)",
        "SurvivorService.stateChanged no longer reaches TowerPuzzles.onState, or InventoryService.wiped "
        "TowerPuzzles.onLost, behind live(): a carrier who respawns or is defibbed keeps the fuse with no cartridge "
        "on them (stepCarried's backstop only drops it for the downed and the bodiless)",
    ),
    # TowerPuzzles (Lane 1)
    (
        PUZZLES_PATH,
        "function TowerPuzzles.onAct(",
        r"^function TowerPuzzles\.onAct\((?:(?!sendResult\(|notice\(|callout\(|FireClient\().)*"
        r"PUZZLES\.PacketFloor then return end throttle\[player\] = now",
        "TowerPuzzles.onAct answers (sendResult, notice, a callout) before its PacketFloor return: a crafted "
        "client would get a reply for every packet it floods",
    ),
    (
        PUZZLES_PATH,
        "local function sendResult(",
        r"Remotes\.Event\.TowerPuzzleResult:FireClient\(player, \{",
        "sendResult no longer sends the TowerPuzzleResult payload",
    ),
    (
        PUZZLES_PATH,
        "local function sendResult(",
        r"FireClient\(player, \{(?:(?!\}\)).)*" + REPLY_LEAK,
        "the TowerPuzzleResult payload (sendResult) has an answer, order, deal, solution, spoken, values or "
        "code key: the answer would reach every client that asks",
        False,
    ),
    (
        PUZZLES_PATH,
        "local function notice(",
        r"Remotes\.Event\.Notice:FireClient\(player, \{text = text, tone = \"Warn\"\}\)",
        "notice's Notice payload is no longer just {text, tone}",
    ),
    (
        PUZZLES_PATH,
        None,
        r"TowerPuzzleResult:FireClient.*TowerPuzzleResult:FireClient|Notice:FireClient.*Notice:FireClient"
        r"|FireAllClients",
        "TowerPuzzles sends a TowerPuzzleResult or a Notice outside sendResult and notice (or fires every "
        "client): only those two payloads are held to carry no answer",
        False,
    ),
    (
        PUZZLES_PATH,
        "local function onOpen(",
        r"local drawable = puzzle\.deal\.challenge .*challenge = drawable",
        "onOpen no longer hands a panel only its deal's challenge (the drawable half) to draw",
    ),
    (
        PUZZLES_PATH,
        "local function onOpen(",
        r"\bpuzzle\.(?:order|answer|values|spoken)\b|\.solution\b|challenge = puzzle\.deal\b(?!\.)",
        "onOpen reads the order, the answer, the roll, the spoken code or a solution into what it sends",
        False,
    ),
    (
        PUZZLES_PATH,
        "local function onOpen(",
        r'if puzzle\.kind == "Switches" then sendResult\(player, "open", index, true, nil, nil, '
        r'\{kind = "TowerSwitches", challenge = \{colours = table\.clone\(puzzle\.colours or \{\}\)\}, '
        r"title = string\.format\(COPY\.SwitchTitle, index\)\}\) return end",
        'onOpen no longer opens the switches as kind "TowerSwitches" with the bank\'s colours alone: that is the only '
        "kind GeneratorController's BUILDERS and TowerPuzzleController draw as the switch bank, so light tower 3's "
        "board would never open",
    ),
    (
        PUZZLES_PATH,
        "function TowerPuzzles.onAct(",
        r"^function TowerPuzzles\.onAct\((?:(?!sendResult\(|notice\(|callout\(|FireClient\().)*"
        r"local row = lookup\[target\] if not row then return end",
        "TowerPuzzles.onAct answers (sendResult, notice, a callout) before it drops a target that is no prop of this "
        "round's, or answers that target: a crafted client would get a reply for any instance it names",
    ),
    (
        PUZZLES_PATH,
        "function TowerPuzzles.onAct(",
        r'if not row\.live then if act == "take" and puzzle\.carrier and puzzle\.carrier ~= player then '
        r"sendResult\(player, act, index, false, COPY\.ReplyFuseTaken\) notice\(player, COPY\.ReplyFuseTaken\) end "
        r"return end",
        "onAct's gone-fuse branch no longer tells only somebody else SOMEBODY ALREADY HAS THE FUSE: the carrier's own "
        "double tap would be told somebody has their fuse",
    ),
    (
        PUZZLES_PATH,
        "function TowerPuzzles.onAct(",
        r"sendResult\(player, act, index, false, COPY\.ReplyStepUp\) if act == \"take\" or act == \"fit\" or "
        r"act == \"open\" then notice\(player, COPY\.ReplyStepUp\) end return end",
        "onAct no longer says STEP UP TO IT as a Notice for a take, a fit or an open out of reach, which Remotes, "
        "Copy's Reply comment and TowerPuzzleController say it does (the client plays only a sound for them)",
    ),
    (
        PUZZLES_PATH,
        "local function sendResult(",
        r"Remotes\.Event\.TowerPuzzleResult:FireClient\(player, \{ok = ok, act = act, index = index, reason = reason, "
        r"retryAt = retryAt, kind = if board then board\.kind else nil, challenge = if board then board\.challenge "
        r"else nil, title = if board then board\.title else nil\}\) end$",
        "sendResult's TowerPuzzleResult payload is no longer exactly ok, act, index, reason, retryAt and the board's "
        "kind, challenge and title: without index the client opens no board (only one for the box it asked), and "
        "any other key could carry what the puzzle keeps",
    ),
    (
        PUZZLES_PATH,
        "local function onTake(",
        r'puzzle\.carrier = player puzzle\.step = "Carry" (?:(?!\bsendResult\().)*'
        r"setAttribute\(player, PA\.CarryingFuse, tower\.index\)",
        "onTake no longer sets FL_CarryingFuse to the tower's index: PromptController offers FIT, and letGo and the "
        "card find the carrier, only where it equals the box's FL_TowerIndex",
    ),
    (
        PUZZLES_PATH,
        "local function solvePuzzle(",
        r'^local function solvePuzzle\([^)]*\) puzzle\.solved = true puzzle\.step = "Done" '
        r"sendResult\(player, act, tower\.index, true, reason\) retireAll\(puzzle\)",
        "solvePuzzle no longer flips the state and answers the asker before it untags anything: their panel would "
        "close on its tag going before it says PANEL UNLOCKED",
    ),
    (
        PUZZLES_PATH,
        "local function solvePuzzle(",
        r"retireAll\(puzzle\) local plate = plateOf\(puzzle\) if plate then plate\.CanQuery = false end "
        r"hideSearch\(puzzle\) letGo\(tower, puzzle\)",
        "a solve no longer untags every prop, stops the junction box's plate taking aim, hides the circle and lets "
        "the carrier go: with no Finale Beacon (F8) the last tower's plate would swallow the POWER ON ray at its Panel",
    ),
    (
        PUZZLES_PATH,
        "function TowerPuzzles.abandon(",
        r"retireAll\(puzzle\) local plate = plateOf\(puzzle\) if plate then plate\.CanQuery = false end "
        r"hideSearch\(puzzle\) letGo\(tower, puzzle\)",
        "TowerPuzzles.abandon no longer untags every prop, stops the plate taking aim, hides the circle and lets the "
        "carrier go: a puzzle given up on would leave its props pressable and the fuse on a hip",
    ),
    (
        PUZZLES_PATH,
        "function TowerPuzzles.reset(",
        r"for _, tower in ctx\.towers do local puzzle = tower\.puzzle if puzzle then tower\.puzzle = nil "
        r"pcall\(letGo, tower, puzzle\) pcall\(function\(\) puzzle\.props:destroy\(\) end\) "
        r"(?:(?!\bfor _, tower in\b).)*for _, pad in pads do pcall\(placer\.releasePad, placer, pad\) end",
        "TowerPuzzles.reset no longer takes each tower's puzzle off it, lets its carrier go, destroys its props and "
        "releases the item pads its plan holds: props, a cartridge or held pads would outlive the round into Classic "
        "and Versus (ItemPlacer's reservations outlive clearPlaced)",
    ),
    (
        PUZZLES_PATH,
        "function TowerPuzzles.reset(",
        r"for instance, row in lookup do pcall\(CollectionService\.RemoveTag, CollectionService, instance, row\.tag\) "
        r"end table\.clear\(lookup\) for _, player in Players:GetPlayers\(\) do "
        r"if player:GetAttribute\(PA\.CarryingFuse\) ~= nil then player:SetAttribute\(PA\.CarryingFuse, nil\) end end "
        r"table\.clear\(throttle\)",
        "TowerPuzzles.reset no longer untags and forgets every row, clears FL_CarryingFuse on every player and empties "
        "the throttle: a tag, a fuse attribute or a throttle row would outlive the round into Classic and Versus",
    ),
    (
        PUZZLES_PATH,
        "function TowerPuzzles.onLeft(",
        r"^function TowerPuzzles\.onLeft\(ctx: Ctx\?, player: Player\) throttle\[player\] = nil if not ctx then return "
        r"end for _, tower in ctx\.towers do local puzzle = tower\.puzzle if puzzle then puzzle\.tries\[player\] = nil",
        "TowerPuzzles.onLeft no longer drops a leaver's throttle row first, with or without a round, and their tries "
        "in one: the rows would hold the Player that left until the teardown",
    ),
    (
        PUZZLES_PATH,
        "local function stepCarried(",
        r"local from = puzzle\.idleFrom if from and flat\(position - from\)\.Magnitude <= PUZZLES\.FuseIdleMove then",
        "stepCarried measures the carrier's idle drift with its height in again: a hop on the spot would restart the "
        "AFK put-down, and an anti-idle key would hold the fuse all round",
    ),
    (
        PUZZLES_PATH,
        "local function stepCarried(",
        r"local at = position local floor = ModelKit\.groundBelow\(position, \{\}, GROUND_PROBE, \{tower\.model\}\) "
        r"if not floor or floor\.Y > position\.Y then at = position - Vector3\.yAxis \* PROBE_RISE end "
        r"dropFuse\(tower, puzzle, at\) notice\(carrier, COPY\.ReplyPutDown\)",
        "stepCarried's idle put-down no longer looks again from the root's own height when the probe from over the "
        "root finds no floor under it: a hopper's fuse can land on an awning over their head, or go home from a "
        "Roof sheet while they are told YOU PUT THE FUSE DOWN",
    ),
    (
        PUZZLES_PATH,
        None,
        r"\blocal PROBE_RISE = 3\b",
        "PROBE_RISE is no longer 3, ModelKit.groundBelow's GROUND_RISE: a put-down's second look would start over "
        "the root, where a hop under a sheet puts the fuse on the sheet, or under the floor the carrier stands on",
    ),
    (
        PUZZLES_PATH,
        "function TowerPuzzles.prepare(",
        r"^function TowerPuzzles\.prepare\(ctx: Ctx\) TowerPuzzleSpots\.hideMarkers\(ctx\) "
        r"if not PUZZLES\.Enabled then return end",
        "TowerPuzzles.prepare no longer hides the authors' Light Tower Puzzle Spot markers ahead of its Enabled "
        "check: with TowerPuzzles.Enabled off they would stand in the street, seen and solid, all round",
    ),
    (
        PUZZLES_PATH,
        "function TowerPuzzles.prepare(",
        r'if kind ~= "Panel" and plan\.tier ~= "Marker" then local (\w+) = guarded\("besideBox", besideBox, tower, '
        r'plan\) if typeof\(\1\) == "Vector3" then guarded\("TowerPuzzleSpots\.reserve", TowerPuzzleSpots\.reserve, '
        r"ctx, plan, \1\)",
        "TowerPuzzles.prepare no longer reserves the item pads beside the junction box (besideBox) for a tower whose "
        "thing may go there: a restock could stock an item where the case or the paper then stands",
    ),
    (
        PUZZLES_PATH,
        "local function build(",
        r'if tier == "Spare" then guarded\("TowerPuzzleSpots\.reserve", TowerPuzzleSpots\.reserve, ctx, plan, '
        r"spot\) end",
        "build no longer reserves a spare's item pads when the unlock falls back to it: the next restock could stock "
        "an item under the case or the paper",
    ),
    (
        PUZZLES_PATH,
        "local function build(",
        r'plate\.CanQuery = true register\(plate, tower, puzzle, "plate", Attributes\.TowerPanelTag\)',
        "build no longer makes the junction box's plate take aim as it tags it: a player could not aim FIT, a code, "
        "OPEN or an answer at the box",
    ),
    # TowerPuzzleSpots and TowerPuzzleProps (the fix round)
    (
        SPOTS_PATH,
        "function TowerPuzzleSpots.plan(",
        r"local pads: \{BasePart\} = \{\} local ok, plan = pcall\(planInto, ctx, tower, kind, taken, random, pads\) "
        r"if ok then return plan end (?:(?!\breturn\b).)*for _, pad in pads do "
        r"pcall\(placer\.releasePad, placer, pad\) end end error\(plan, 0\) end$",
        "TowerPuzzleSpots.plan no longer runs planInto in a pcall and releases every pad it reserved before the error "
        "goes on: a plan that throws would keep them out of every restock until the server restarts",
    ),
    (
        SPOTS_PATH,
        "local function planInto(",
        r'mount = "Plate", pads = pads, rays = 0\}',
        "planInto's plan no longer keeps its reserved pads in the `pads` list plan() hands it: a throw would lose them",
    ),
    (
        SPOTS_PATH,
        "function TowerPuzzleSpots.recheck(",
        r"local (\w+) = OverlapParams\.new\(\) \1\.FilterType = Enum\.RaycastFilterType\.Include "
        r"\1\.FilterDescendantsInstances = CollectionService:GetTagged\(Attributes\.PickupTag\) "
        r"return #Workspace:GetPartBoundsInBox\(\w+, room, \1\) == 0 end$",
        "TowerPuzzleSpots.recheck no longer ends on a box query over the pickups alone (Include, PickupTag, CanCollide "
        "not respected): a spare a restock has filled since the prep would pass, and the case or the paper would go "
        "up over the item",
    ),
    (
        SPOTS_PATH,
        "function TowerPuzzleSpots.reserve(",
        r"reserveAround\(ctx\.root, plan, point, nil\) end$",
        "TowerPuzzleSpots.reserve no longer reserves through reserveAround into plan.pads: the teardown would not "
        "release what it holds",
    ),
    (
        PROPS_PATH,
        "local function buildSwitches(",
        r"local x = span / 2 - span \* \(slot - 0\.5\) / count local mount = base \* CFrame\.new\(x, [\d.]+, 0\) "
        r"(?:(?!table\.insert\(box\.switches|\blocal mount\b).)*local pivot = mount \* CFrame\.new\(0, "
        r'(?:(?!table\.insert\(box\.switches|\blocal mount\b).)*local name = piece\("Name", '
        r"(?:(?!table\.insert\(box\.switches|\blocal mount\b).)*mount \* CFrame\.new\(0, -NAME_DROP, ",
        "buildSwitches no longer puts switch 1 at the box's +X, the left of a player facing its front, with its own "
        "name straight under it: the handles would read mirrored against the board, or against their names",
    ),
    (
        PROPS_PATH,
        "function TowerPuzzleProps.fuse(",
        r'local hit = piece\("Hit", (?:(?!\blocal\b).)*hit\.CanQuery = true hit\.Parent = model '
        r"(?:(?!hit\.CanQuery).)*model\.PrimaryPart = hit return finish\(",
        "TowerPuzzleProps.fuse's hit box is no longer queryable and the model's PrimaryPart: TAKE could not be aimed "
        "at the fuse, or the server would measure the reach from somewhere else, and tower 1 stays Sealed",
    ),
    (
        PROPS_PATH,
        "function TowerPuzzleProps.paper(",
        r'local hit = piece\("Hit", (?:(?!\blocal\b).)*hit\.CanQuery = true hit\.Parent = model '
        r"(?:(?!hit\.CanQuery).)*model\.PrimaryPart = hit return finish\(",
        "TowerPuzzleProps.paper's hit part is no longer queryable and the model's PrimaryPart: READ could not be "
        "aimed at the note or the tag, or the server would measure the reach from somewhere else",
    ),
    (
        PROPS_PATH,
        "function TowerPuzzleProps.junction(",
        r'local plate = piece\("Plate", (?:(?!\blocal\b).)*plate\.CanQuery = true plate\.Parent = model',
        "TowerPuzzleProps.junction no longer builds the plate as the one part of the box that takes aim, as its "
        "header promises",
    ),
    # PromptController (Lane 3)
    (
        PROMPT_PATH,
        None,
        r"local TOWER_TAGS = table\.freeze\(\{Attributes\.TowerFuseTag, Attributes\.TowerNoteTag, "
        r"Attributes\.TowerPanelTag\}\)",
        "TOWER_TAGS no longer lists the three tower tags (fuse, note, junction box)",
    ),
    (
        PROMPT_PATH,
        "local function handlePuzzlePress(",
        r"local target = state\.target if not target then return false end for _, tag in TOWER_TAGS do if "
        r"CollectionService:HasTag\(target, tag\) then callController\(\"TowerPuzzleController\", \"press\", "
        r"target\) return true end end if state\.verb == \"KEYPAD\" then",
        "handlePuzzlePress no longer tests the tower tags first, before KEYPAD: a tower's READ would go to "
        "CollectClue and its TAKE to the stockpile",
    ),
    (
        PROMPT_PATH,
        "local function classifyInstance(",
        r"HasTag\(node, AMMO_CRATE_TAG\) then (?:(?!HasTag\(node, PuzzleConfig\.KeypadTag\)).)*"
        r"HasTag\(node, Attributes\.TowerFuseTag\) then (?:(?!HasTag\(node, PuzzleConfig\.KeypadTag\)).)*"
        r"HasTag\(node, Attributes\.TowerNoteTag\) then (?:(?!HasTag\(node, PuzzleConfig\.KeypadTag\)).)*"
        r"HasTag\(node, Attributes\.TowerPanelTag\) then (?:(?!HasTag\(node, PuzzleConfig\.KeypadTag\)).)*"
        r"HasTag\(node, PuzzleConfig\.KeypadTag\) then",
        "classifyInstance's three tower branches no longer sit after AMMO_CRATE_TAG and before "
        "PuzzleConfig.KeypadTag (beside POWER ON they fail campaign_finale.py's PROMPT_GUARDS)",
    ),
    (
        PROMPT_PATH,
        "local function classifyInstance(",
        r"HasTag\(node, Attributes\.Tower(?:Fuse|Note|Panel)Tag\)(?:(?!HasTag\(node, AMMO_CRATE_TAG\)).)*"
        r"HasTag\(node, AMMO_CRATE_TAG\)",
        "classifyInstance tests a tower tag ahead of the ammo crate's",
        False,
    ),
    (
        PROMPT_PATH,
        "local function classifyInstance(",
        r'if kind == "Fuse" then if tonumber\(Attributes\.get\(player, PA\.CarryingFuse, 0\)\) ~= index then '
        r'return nil, nil, nil, false, nil end return node, "FIT", ',
        "the junction box offers FIT FUSE to somebody not carrying that tower's fuse: a press the server refuses "
        "with YOU'RE NOT CARRYING THE FUSE, and on a phone a dead USE button",
    ),
    # VaultController and GeneratorController (Lane 3)
    (
        VAULT_UI_PATH,
        "function VaultController:start(",
        r"VaultCodeResult\.OnClientEvent, function\([^)]*\) if (?:(?!then).)*state\.route ~= \"vault\" then "
        r"return end",
        "the VaultCodeResult handler no longer acts only on the vault's route: the vault's answer could land "
        "on a tower's keypad",
    ),
    (
        VAULT_UI_PATH,
        "function VaultController:start(",
        r"GetAttributeChangedSignal\(GA\.VaultSolved\), function\(\) if (?:(?!then).)*state\.route == \"vault\" "
        r"then",
        "the VaultSolved watcher no longer closes only the vault's keypad: opening Clinton's vault would shut "
        "a light tower's",
    ),
    (
        GENERATOR_UI_PATH,
        "function GeneratorController:start(",
        r"GeneratorResult\.OnClientEvent, function\([^)]*\) if (?:(?!then).)*state\.route ~= \"generator\" "
        r"then return end",
        "the GeneratorResult handler no longer acts only on the generators' route",
    ),
    (
        GENERATOR_UI_PATH,
        "function GeneratorController:start(",
        r"GeneratorPowered\.OnClientEvent, function\([^)]*\) if (?:(?!then).)*state\.route ~= \"generator\" "
        r"then return end",
        "the GeneratorPowered handler no longer acts only on the generators' route: a generator coming on "
        "could close a light tower's panel",
    ),
    (
        GENERATOR_UI_PATH,
        None,
        r"local BUILDERS = \{(?:(?!\}).)*\[\"TowerSwitches\"\] = buildTowerSwitches",
        "GeneratorController's BUILDERS no longer draws the literal \"TowerSwitches\" board",
    ),
    (
        GENERATOR_PATH,
        None,
        r"GeneratorConfig\.Kind = table\.freeze\(\{(?:(?!\}\)).)*TowerSwitches",
        "GeneratorConfig.Kind has a TowerSwitches: Pack could deal light tower 3's board to a generator",
        False,
    ),
    (
        VAULT_UI_PATH,
        "function VaultController:isOpenFor(",
        r'return state\.open and state\.mode == "keypad" and state\.route == "tower" and target ~= nil and '
        r"state\.target == target end$",
        "VaultController:isOpenFor no longer asks for the tower route and that very box: a tower's code answer "
        "(padResult) could land on the vault's keypad, or on another tower's",
    ),
    (
        VAULT_UI_PATH,
        "function VaultController:padResult(",
        r'if typeof\(payload\) ~= "table" or not self:isOpenFor\(target\) then return end answer\(payload\)',
        "VaultController:padResult no longer acts only through isOpenFor: a tower's code answer could land on the "
        "vault's keypad, or on another tower's",
    ),
    (
        VAULT_UI_PATH,
        "function VaultController:start(",
        r'InputBegan, function\(input: InputObject, processed: boolean\) if processed or not state\.open or '
        r'state\.mode ~= "keypad" then return end local key = TYPED\[input\.KeyCode\]',
        "the keypad's keyboard typing, on either route, no longer skips input the game already took: a code typed "
        "into the chat would also type into a tower's pad or the vault's",
    ),
    (
        GENERATOR_UI_PATH,
        "function GeneratorController:panelResult(",
        r'if typeof\(payload\) ~= "table" or not state\.open or state\.route ~= "tower" or state\.target ~= target '
        r"then return end",
        "GeneratorController:panelResult no longer acts only on the tower route and the box that asked: a tower's "
        "answer could settle a generator's board, or another tower's",
    ),
    (
        GENERATOR_UI_PATH,
        "function GeneratorController:closeFor(",
        r'if not state\.open or state\.route ~= "tower" or state\.target ~= target then return end',
        "GeneratorController:closeFor no longer closes only the tower board open for that box: a junction box solved "
        "elsewhere could shut a generator's panel, or another tower's board",
    ),
    (
        GENERATOR_UI_PATH,
        "function GeneratorController:start(",
        r"local index = SWITCH_KEYS\[input\.KeyCode\] if processed or not index or not state\.open or not switchKey "
        r"then return end switchKey\(index\)",
        "the switch bank's number keys no longer skip input the game already took: a number typed into the chat "
        "would throw tower 3's switches",
    ),
    # TowerPuzzleController (Lane 3): what it sends and what it opens
    (
        TOWER_UI_PATH,
        "function TowerPuzzleController:press(",
        r'act\(target, "take"\)(?:(?!\bact\().)*act\(target, "read"\)(?:(?!\bact\().)*act\(target, "fit"\)'
        r'(?:(?!\bact\().)*act\(target, "code", code\)(?:(?!\bact\().)*act\(target, "open"\)',
        "TowerPuzzleController no longer names the tagged instance itself as the target of TAKE, READ, FIT, a code "
        "and OPEN: the server answers only a press on the instance its lookup holds, so the press would do nothing",
    ),
    (
        TOWER_UI_PATH,
        "local function openBoard(",
        r'local switches = kind == "TowerSwitches" (?:(?!\bact\().)*submit = function\(answer: \{number\}\) '
        r'act\(target, if switches then "switches" else "panel", nil, answer\) end',
        'TowerPuzzleController no longer takes kind "TowerSwitches" for the switch bank and sends its answer as '
        '"switches" on the tagged box: tower 3\'s answer would go up as a panel\'s, which the server never takes '
        "for switches",
    ),
    (
        TOWER_UI_PATH,
        "local function onResult(",
        r'elseif verb == "open" then local target = state\.asked state\.asked = nil local index = '
        r"math\.floor\(tonumber\(payload\.index\) or 0\) if ok and target and payload\.kind ~= nil and "
        r"towerOf\(target\) == index then openBoard\(target, payload\)",
        "TowerPuzzleController opens a board for an OPEN answer without checking that it carries a board and is for "
        "the box it asked",
    ),
    # CampaignController (Lane 3): the card's puzzle lines
    (
        CARD_UI_PATH,
        "local function puzzleWords(",
        r'local text = COPY\.RingSealed local color = COLOR\.TextPrimary if step == "Done" then text, color = '
        r"string\.format\(COPY\.StampReady, index\), COLOR\.AccentBright elseif ",
        "puzzleWords no longer reads step Done as LIGHT TOWER n READY ahead of every kind's own steps: for the tick "
        "between a solve and the tower going Dark the card says THIS LIGHT TOWER NEEDS FIXING FIRST",
    ),
    (
        CARD_UI_PATH,
        "local function puzzleWords(",
        r'elseif puzzle == "Switches" and step == "Throw" and shown ~= "" then text = if inRing or state\.compact '
        r"then string\.format\(COPY\.RingSwitchesKnown, shown\) else string\.format\(COPY\.HintSwitchesKnown, ",
        "puzzleWords names the tower in the switch order on a phone too: THROW, four colours and AT LIGHT TOWER n "
        "shrink under TextSize.Tiny in the phone's 224-px row (a phone takes RingSwitchesKnown)",
    ),
    (
        CARD_UI_PATH,
        "local function applyLayout(",
        r"^local function applyLayout\(compact: boolean\) state\.compact = compact state\.dirty = true ",
        "applyLayout no longer marks the card dirty as the layout flips: the phone's row keeps the desktop's words "
        "(the switch order with its tower, an uncut name) until the next refresh",
    ),
    (
        CARD_UI_PATH,
        "local function carrierOf(",
        r"local function carrierOf\(index: number, line: string\): string\? .*?"
        r"local name = string\.upper\(other\.DisplayName\) if state\.compact and \(utf8\.len\(name\) or 0\) > "
        r"CARD\.NameChars then local ok, size = pcall\(function\(\) return TextService:GetTextSize\("
        r"string\.format\(line, name\), TEXT\.Small, FONT\.Heading, [^)]*\)\) end\) "
        r"local room = \(CARD\.CompactWidth - CARD\.Pad \* 2\) \* TEXT\.Small / TEXT\.Tiny "
        r'if not ok or typeof\(size\) ~= "Vector2" or size\.X > room then '
        r'name = string\.sub\(name, 1, \(utf8\.offset\(name, CARD\.NameChars\) or 1\) - 1\) \.\. "…" end end return name',
        "carrierOf no longer cuts a phone's display name only when Roblox measures its line (FONT.Heading at "
        "TextSize.Small) too wide for the 224-px row at TextSize.Tiny, with the CARD.NameChars cut as the "
        "fallback when the measure fails: an ordinary 19- or 20-character name would lose its end although "
        "it fits, or twenty W's would shrink under TextSize.Tiny",
    ),
    (
        CARD_UI_PATH,
        "local function puzzleWords(",
        r"local held = if inRing then COPY\.RingFuseHeld else COPY\.HintFuseHeld local carrier = "
        r"carrierOf\(index, held\) if carrier then text = string\.format\(held, carrier\)",
        "puzzleWords no longer hands carrierOf the line it draws the name in (RingFuseHeld in the ring, "
        "HintFuseHeld on the step line), so a name could be measured in a line it is not drawn in",
    ),
    # CampaignConfig (the fix round)
    (
        CAMPAIGN_PATH,
        None,
        r'PanelTitle = "LIGHT TOWER %d · %s",',
        "Copy.PanelTitle is no longer LIGHT TOWER %d · %s: with the dash, LOOM SPLICE, BUS VOLTAGE and PHASE ALIGN "
        "run 12 to 18 px into CLOSE on the 500-px generator board (towers 4 and 5)",
    ),
    (
        CAMPAIGN_PATH,
        None,
        r'PadHeading = "LIGHT TOWER %d · PANEL",',
        "Copy.PadHeading is no longer LIGHT TOWER %d · PANEL: the keypad's title would not share PanelTitle's "
        "dot, so one round shows two separators",
    ),
    (
        CAMPAIGN_PATH,
        None,
        r'SwitchTitle = "LIGHT TOWER %d · SWITCHES",',
        "Copy.SwitchTitle is no longer LIGHT TOWER %d · SWITCHES: the switch board's title would not share "
        "PanelTitle's dot, so one round shows two separators",
    ),
    # The client's controller list and the remotes
    (
        CLIENT_INIT_PATH,
        None,
        r"local CONTROLLERS = \{(?:(?!\}).)*\"UI/PromptController\"(?:(?!\}).)*\"UI/VaultController\""
        r"(?:(?!\}).)*\"UI/GeneratorController\"(?:(?!\}).)*\"UI/TowerPuzzleController\"",
        "init.client.lua no longer lists UI/TowerPuzzleController after PromptController, VaultController "
        "and GeneratorController",
    ),
    (
        REMOTES_PATH,
        None,
        r"local EVENTS: \{string\} = \{(?:(?!\}).)*\"TowerPuzzleAct\", \"TowerPuzzleResult\"",
        "Remotes no longer declares the TowerPuzzleAct and TowerPuzzleResult pair",
    ),
    # Panel titles (Widgets.fitTitle): a long board, keypad or reader title stops short of CLOSE.
    (
        ("src", "client", "UI", "Widgets.lua"),
        "function Widgets.fitTitle(",
        r"local lettering = if clearButton then nil else inkWidth\(CLOSE_WORD, TEXT\.Body, FONT\.Heading\) "
        r"local inset = LAYOUT\.PanelPadding \* 4 \+ \(lettering or PANEL\.CloseWidth \+ CLOSE_FOCUS_RING\) "
        r"local room = width - inset (?:(?!local size = ).)*inkWidth\(text, size, title\.Font\)"
        r"(?:(?!local size = ).)*local size = TEXT\.Heading local wide = measure\(size\) if wide > room then "
        r"(?:(?!title\.Size = ).)*while size > TEXT\.Tiny and measure\(size\) > room do size -= 1 end end "
        r"title\.Size = UDim2\.new\(1, -inset, 0, PANEL\.HeaderHeight\) title\.TextSize = size title\.Text = text end$",
        "Widgets.fitTitle no longer fits a title to the room two paddings short of CLOSE's lettering (four paddings "
        "and the measured word; CLOSE's whole button and its gamepad ring when asked), keeping TEXT.Heading for a "
        "title that fits and stepping an overlong one down until Roblox measures it inside: GENERATOR 4 · FUEL "
        "PRESSURE would run into CLOSE on the 500-px board, or end within a pixel of it at the 0.75 scale",
    ),
    (
        ("src", "client", "UI", "Widgets.lua"),
        "function Widgets.panel(",
        r"closeLabel\.Text = CLOSE_WORD",
        "Widgets.panel's CLOSE no longer says CLOSE_WORD, the word Widgets.fitTitle measures to keep a title clear of it",
    ),
    (
        GENERATOR_UI_PATH,
        "function GeneratorController:open(",
        r'string\.format\("GENERATOR %d (?:\\194\\183|·) %s", order, if present then present\.title else "PANEL"\)',
        "GeneratorController:open no longer titles a generator board GENERATOR %d · %s, the tower boards' dot "
        "(Copy.PanelTitle): a Campaign round on Zombieville would show two separators",
    ),
    (
        GENERATOR_UI_PATH,
        "local function openBoard(",
        r"local width, height = panelSize\(\) panel\.Size = UDim2\.fromOffset\(width, height\) "
        r"Widgets\.fitTitle\(title, heading, width\)",
        "openBoard no longer fits the board's title to the width it gave the panel (Widgets.fitTitle): "
        "GENERATOR 4 · FUEL PRESSURE would run into CLOSE on the 500-px board",
    ),
    (
        GENERATOR_UI_PATH,
        "local function openBoard(",
        r"\btitle\.Text = ",
        "openBoard writes the board's title itself again, past Widgets.fitTitle, so a long one is not fitted",
        False,
    ),
    (
        GENERATOR_UI_PATH,
        "function GeneratorController:start(",
        r"local width, height = panelSize\(\) local wanted = UDim2\.fromOffset\(width, height\) if panel\.Size ~= "
        r"wanted then panel\.Size = wanted Widgets\.fitTitle\(title, title\.Text, width\) redraw\(\) end",
        "the board's refit (a window resized with it open) no longer refits its title to the new width",
    ),
    (
        VAULT_UI_PATH,
        "local function show(",
        r'panel\.Size = UDim2\.fromOffset\(fitWidth, fitHeight\) Widgets\.fitTitle\(title, heading, fitWidth, '
        r'mode == "document"\)',
        "VaultController's show no longer fits the heading to the width it gave the panel (Widgets.fitTitle), "
        "clear of CLOSE's whole button on a document: a long heading could run into CLOSE, or a document's digit "
        "sit under the gamepad highlight on CLOSE",
    ),
    (
        VAULT_UI_PATH,
        "local function show(",
        r"\btitle\.Text = ",
        "VaultController's show writes the heading itself again, past Widgets.fitTitle, so a long one is not fitted",
        False,
    ),
    (
        VAULT_UI_PATH,
        "local function applyPanelSize(",
        r'if panel\.Size ~= wanted then panel\.Size = wanted Widgets\.fitTitle\(title, title\.Text, w, '
        r'state\.mode == "document"\) end',
        "applyPanelSize no longer refits the heading, as show does, when it resizes the keypad or the reader",
    ),
)


def lead_checks():
    """The lead's post-merge guards (LEAD_GUARDS), and the ports of Lane 1's state moves run."""
    sources, codes = {}, {}
    for row in LEAD_GUARDS:
        path, scope, pattern, what = row[0], row[1], row[2], row[3]
        present = row[4] if len(row) > 4 else True
        source = sources.setdefault(path, luau.read(*path))
        if scope is None:
            code = codes.setdefault((path, None), luau.tight(source))
        else:
            body = luau.body_of(source, scope)
            if not check(body is not None, f"{'/'.join(path)} has no `{scope}`, which a guard here holds: {what}"):
                continue
            code = codes.setdefault((path, scope), luau.tight(body + "\nend"))
        found = re.search(pattern, code, re.S) is not None
        check(found == present, f"{'/'.join(path)}: {what}")

    pinned = {(path, header) for path, header, _, _ in LEAD_PORTED}
    for path, header, ported_as in LEAD_PIN_SOURCES:
        check((path, header) in pinned, f"{ported_as}() ports {'/'.join(path)}'s {header[:-1]} but has no pin in LEAD_PORTED")

    # The three moves: each changes only the state it is for, and never relight or everLit. So only a
    # Locked tower can be sealed, and a relight (Blown to Dark inside Towers.step) never asks again.
    moves = (
        ("unlock", tower_unlock, "Locked", "Dark"),
        ("seal", tower_seal, "Locked", "Sealed"),
        ("solve", tower_solve, "Sealed", "Dark"),
    )
    for name, move, source_state, target_state in moves:
        for state in TOWER_STATES:
            for flags in (False, True):
                tower = {"state": state, "progress": 0.5, "kindled": True, "relight": flags, "everLit": flags}
                move(tower)
                moved = state == source_state
                check(
                    tower["state"] == (target_state if moved else state),
                    f"Towers.{name} turns a {state} tower {tower['state']}: it moves {source_state} to "
                    f"{target_state} and nothing else",
                )
                check(
                    tower["relight"] == flags and tower["everLit"] == flags,
                    f"Towers.{name} changes relight or everLit on a {state} tower",
                )
                check(
                    (tower["progress"], tower["kindled"]) == ((0, False) if moved else (0.5, True)),
                    f"Towers.{name} leaves a {state} tower's bar or kindling wrong",
                )

    # TowerPuzzles.needs, and the unlock CampaignService makes of it: never Locked after it, Sealed
    # only with the puzzles on, not skipped, a puzzle still to solve and an arm that worked.
    for enabled in (False, True):
        for skip in (False, True):
            for solved in (None, False, True):  # None: no puzzle at all
                what = "no puzzle" if solved is None else "a solved puzzle" if solved else "a puzzle to solve"
                for armed in (False, True):
                    tower = {"state": "Locked", "progress": 0, "kindled": False}
                    if solved is not None:
                        tower["puzzle"] = {"solved": solved}
                    wanted = enabled and not skip and solved is False
                    check(
                        puzzle_needs(tower, enabled, skip) == wanted,
                        f"TowerPuzzles.needs says {not wanted} with Enabled {enabled}, SkipPuzzles {skip} and {what}",
                    )
                    unlock_tower(tower, enabled, skip, armed)
                    sealed = wanted and armed
                    check(
                        tower["state"] == ("Sealed" if sealed else "Dark"),
                        f"an unlock with Enabled {enabled}, SkipPuzzles {skip}, {what} and an arm that "
                        f"{'works' if armed else 'fails'} leaves the tower {tower['state']}, not "
                        f"{'Sealed' if sealed else 'Dark'}",
                    )
                    if tower["state"] == "Sealed":
                        tower["puzzle"]["solved"] = True  # TowerPuzzles.step says Solved...
                        tower_solve(tower)  # ...and onPuzzleSolved
                        check(tower["state"] == "Dark", "a tower whose puzzle is solved is not Dark after onPuzzleSolved")
                        check(not puzzle_needs(tower, enabled, skip), "a solved puzzle still needs solving")
    # What needs reads, as true or false (never their values: SkipPuzzles is a playtest switch).
    check(isinstance(PUZZLES.get("Enabled"), bool), "TowerPuzzles.Enabled is not true or false")
    check(isinstance(DEBUG.get("SkipPuzzles"), bool), "Debug.SkipPuzzles is not true or false")


# ── what the server and the card share by name ──────────────────────────────

# Copy lines a call formats with more arguments than they have fields, on purpose, and how many it passes:
# stepFor formats HintHoldOut with the finale wave, so a HintHoldOut that names it reads whole; HOLD OUT
# alone ignores it.
COPY_SPARE_ARGS = {"HintHoldOut": 1}
# Where a line takes a %s and a %d, the %d is the tower's number, passed as one of these (index, tower.index,
# towerOf(target)); the text never is.
TOWER_ARG = re.compile(r"(?:\w+\.)?index|towerOf\(\w+\)")


def call_args(code, open_at):
    """The arguments of the call whose '(' is at `open_at` in code_of text, split at the commas of its own
    depth (never one inside a string, a nested call or a table)."""
    depth, at, start, args = 0, open_at, open_at + 1, []
    while at < len(code):
        ch = code[at]
        if ch in "([{":
            depth += 1
        elif ch in ")]}":
            depth -= 1
            if depth == 0:
                args.append(code[start:at].strip())
                return args if args != [""] else []
        elif ch == "," and depth == 1:
            args.append(code[start:at].strip())
            start = at + 1
        elif ch in "\"'`":
            at += 1
            while at < len(code) and code[at] != ch:
                at += 2 if code[at] == "\\" else 1
        at += 1
    raise ConfigError(f"the call at {code[max(open_at - 30, 0):open_at + 30]!r} never closes")


def copy_call_checks():
    """Every file under src that reads CampaignConfig.Copy, by that name or a local alias (COPY, CAMPAIGN_COPY,
    copy): every key it names is in Copy, and every string.format of a line passes as many arguments as the line
    has fields, since one short throws where the line is built; and in a line with a %s and a %d, the tower's
    index goes in its %d (swapped, the %d gets text and throws). Returns how many calls it read."""
    calls = 0
    for folder, dirs, names in os.walk(os.path.join(luau.ROOT, "src")):
        dirs.sort()
        for name in sorted(names):
            if not name.endswith(".lua"):
                continue
            path = os.path.join(folder, name)
            with open(path, encoding="utf-8") as handle:
                text = handle.read()
            if "CampaignConfig.Copy" not in text:
                continue
            code = luau.code_of(text)
            aliases = [re.escape(alias) for alias in re.findall(r"\blocal (\w+) = CampaignConfig\.Copy\b(?!\.)", code)]
            ref = re.compile(r"(?<![\w.])(?:" + "|".join([r"CampaignConfig\.Copy"] + aliases) + r")\.([A-Z]\w*)")
            where = os.path.relpath(path, luau.ROOT).replace(os.sep, "/")
            for key in sorted(set(ref.findall(code)) - set(COPY)):
                check(False, f"{where} names Copy.{key}, which CampaignConfig.Copy does not have: it reads nil there")
            for match in re.finditer(r"\bstring\.format\(", code):
                args = call_args(code, match.end() - 1)
                keys = ref.findall(args[0]) if args else []
                if not keys:
                    continue
                calls += 1
                given = args[1:]
                call = f"string.format({', '.join(args)})"
                for key in keys:
                    line = COPY.get(key)
                    if not isinstance(line, str):
                        continue  # named above as a key Copy does not have
                    fields = format_fields(line)
                    spare = COPY_SPARE_ARGS.get(key)
                    check(
                        len(given) == len(fields) or (spare is not None and len(fields) < len(given) == spare),
                        f"{where}: {call} passes {len(given)} argument(s) to Copy.{key}, which takes {len(fields)} "
                        f"({line!r}): one short throws where the line is built, one over is a field the line lost",
                    )
                    if "s" in fields and "d" in fields and len(given) == len(fields):
                        for field, arg in zip(fields, given):
                            check(
                                (TOWER_ARG.fullmatch(arg) is not None) == (field == "d"),
                                f"{where}: {call} puts {arg} in Copy.{key}'s %{field} ({line!r}): its %d takes the "
                                "tower's index (TOWER_ARG) and its %s the text, or the %d gets text and "
                                "the line throws where it is built",
                            )
    return calls


def contract_checks():
    """What the server and the card share by name: FL_TowerPuzzleStep's words, the beats the card stamps, and
    every Copy call (copy_call_checks). Returns how many Copy calls it read."""
    puzzles = luau.code_of(luau.read(*PUZZLES_PATH))

    def steps_in(name):
        found = re.search(rf"\blocal {name} = table\.freeze\(\{{([^{{}}]*)\}}\)", puzzles)
        if not found:
            raise ConfigError(f"TowerPuzzles has no {name} table")
        return dict(re.findall(r'\b(\w+) = "(\w+)"', found.group(1)))

    # The steps: TowerPuzzles writes them (FIRST_STEP, READ_STEP, every `step = "..."`); puzzleWords reads them.
    # Not read: what publishPuzzle never publishes (Idle), and the steps of a kind whose branch asks no step
    # (Panel's Open: every panel step but Done says FIX THE WIRING).
    first, read = steps_in("FIRST_STEP"), steps_in("READ_STEP")
    written = set(first.values()) | set(read.values()) | set(re.findall(r'\bstep = "(\w+)"', puzzles))
    words = scoped(CARD_UI_PATH, "local function puzzleWords(") or ""
    tested = set(re.findall(r'\bstep == "(\w+)"', luau.code_of(luau.read(*CARD_UI_PATH))))
    publish = scoped(PUZZLES_PATH, "local function publishPuzzle(") or ""
    unpublished = set(re.findall(r'\bpuzzle\.step == "(\w+)"', publish))
    kind_only = set(re.findall(r'\bpuzzle == "(\w+)" then', words))
    by_kind = {first[kind] for kind in kind_only if kind in first} | {read[kind] for kind in kind_only if kind in read}
    for step in sorted(tested - written):
        check(
            False,
            f"CampaignController tests FL_TowerPuzzleStep {step!r}, which TowerPuzzles never writes (it writes "
            f"{', '.join(sorted(written))}): that card line can never show",
        )
    for step in sorted(written - unpublished - by_kind - tested):
        check(
            False,
            f"TowerPuzzles writes FL_TowerPuzzleStep {step!r}, which no card line tests: a tower on that step reads "
            "THIS LIGHT TOWER NEEDS FIXING FIRST",
        )
    check(
        len(written) >= 5 and len(tested) >= 4 and unpublished,
        f"the step words read only {sorted(written)}, {sorted(tested)} and {sorted(unpublished)}; their patterns "
        "stopped matching",
    )

    # The beats: CampaignBeat goes out through CampaignService's beat and Finale's, and TowerPuzzles' through
    # the beat CampaignService hands it (setHooks); the card stamps what onBeat tests.
    sent = set()
    for path in (SERVICE_PATH, FINALE_PATH):
        code = luau.code_of(luau.read(*path))
        for match in re.finditer(r"(?<![\w.:])beat\(", code):
            args = call_args(code, match.end() - 1)
            sent |= set(re.findall(r'"(\w+)"', args[0])) if args else set()
    start = scoped(SERVICE_PATH, "function CampaignService:start(") or ""
    if re.search(r"\bTowerPuzzles\.setHooks\(\{beat = beat\}\)", start):
        sent |= set(re.findall(r'\bpcall\(hooks\.beat, "(\w+)"', puzzles))
    heard = set(re.findall(r'\bkind == "(\w+)"', scoped(CARD_UI_PATH, "local function onBeat(") or ""))
    for kind in sorted(heard - sent):
        check(
            False,
            f"CampaignController stamps the {kind} beat, which neither CampaignService, Finale nor TowerPuzzles "
            "(through the beat setHooks hands it) sends: that stamp never shows",
        )
    for kind in ("TowerReady", "FuseDropped"):
        check(
            kind in sent,
            f"no server code sends the {kind} beat any more (CampaignService, Finale, or TowerPuzzles through the beat "
            "setHooks hands it): the card's stamp for it never shows",
        )
        check(kind in heard, f"CampaignController no longer stamps the {kind} beat the server sends")
    return copy_call_checks()


def first_difference(expected, actual):
    at = next((i for i, (a, b) in enumerate(zip(expected, actual)) if a != b), min(len(expected), len(actual)))
    low = max(at - 40, 0)
    return f"The port has …{expected[low:at + 50]}… where the Luau has …{actual[low:at + 50]}…"


def pin_checks():
    files = {}
    for path, header, ported_as, expected in LUAU_PORTED + LEAD_PORTED:
        source = files.setdefault(path, luau.read(*path))
        body = luau.body_of(source, header)
        if not check(body is not None, f"{'/'.join(path)} has no `{header}`, which this script ports as {ported_as}()"):
            continue
        actual = luau.tight(body + "\nend")
        check(
            actual == expected,
            f"{'/'.join(path)}'s {header[:-1]} is no longer the code this script ports as {ported_as}(), so nothing "
            f"here vouches for it: port the change to {ported_as}() and copy its new text (--pins) into "
            f"{'LEAD_PORTED' if (path, header, ported_as, expected) in LEAD_PORTED else 'LUAU_PORTED'}. "
            f"{first_difference(expected, actual)}",
        )
    pinned = {(path, header) for path, header, _, _ in LUAU_PORTED}
    for path, header, ported_as in PIN_SOURCES:
        check((path, header) in pinned, f"{ported_as}() ports {'/'.join(path)}'s {header[:-1]} but has no pin in LUAU_PORTED")


def print_pins():
    for name, sources in (("LUAU_PORTED", PIN_SOURCES), ("LEAD_PORTED", LEAD_PIN_SOURCES)):
        if not sources and name == "LEAD_PORTED":
            print(f"{name} = ()")
            continue
        print(f"{name} = (")
        for path, header, ported_as in sources:
            body = luau.body_of(luau.read(*path), header)
            text = luau.tight(body + "\nend") if body else None
            print(f"    (\n        {path!r},\n        {header!r},\n        {ported_as!r},")
            chunks = [text[i:i + 96] for i in range(0, len(text), 96)] if text else ["<missing>"]
            for chunk in chunks:
                print(f"        {chunk!r}")
            print("    ),")
        print(")")


def main():
    if "--pins" in sys.argv[1:]:
        print_pins()
        return 0
    margins, brute, phone, calls = [], (0, 0, 0), 0, 0
    try:
        config_checks()
        template_checks()
        deal_checks()
        placement_checks()
        junction_checks()
        search_checks()
        copy_checks()
        phone = phone_row_checks()
        name_checks()
        margins = pacing_checks()
        brute = brute_force_checks()
        pin_checks()
        lead_checks()
        calls = contract_checks()
        check(calls >= 40, f"the Copy call scan read only {calls} string.format calls; its patterns stopped matching")
    except (ConfigError, OSError, KeyError, ValueError, AttributeError, IndexError, TypeError, ZeroDivisionError) as err:
        problems.append(f"could not run what this checks: {type(err).__name__}: {err}")

    if problems:
        print("campaign puzzles: FAILED", file=sys.stderr)
        for problem in problems[:60]:
            print(f"  - {problem}", file=sys.stderr)
        if len(problems) > 60:
            print(f"  ... and {len(problems) - 60} more", file=sys.stderr)
        return 1

    pace = ", ".join(f"{count} towers {mmss(t)} ({margin:.0f} s to spare)" for count, _, t, margin in margins)
    print(
        f"campaign puzzles: Kinds {list(PUZZLES['Kinds'])}; codes and switch orders read back from 5,000 rolls each; "
        f"spots in the band, reachable and clear on {len(SCENARIOS)} synthetic worlds within RayBudget "
        f"{PUZZLES['RayBudget']}; the junction box lands on the housing; {phone} lines fit the phone card's row at "
        f"TextSize.Tiny; a slow team with the worst puzzles lights its last tower at {pace}; one player guessing takes "
        f"{brute[0]:.0f} s for a code and {brute[1]:.0f} s for the switches (a squad of four taking turns, about "
        f"{brute[2]:.0f} s for the switches, as the design accepts); {len(LUAU_PORTED) + len(LEAD_PORTED)} ports "
        f"pinned; {len(LEAD_GUARDS)} wiring guards hold; the step words and beats agree, and {calls} Copy calls "
        "match their lines"
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
