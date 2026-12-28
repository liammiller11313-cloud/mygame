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
  * Campaign/TowerPuzzleDeal.lua, the ladder: rounds of every length dealt with
    this build's boards and with all of them (none twice, one of First first and
    never the one before's, both sorts in every one, every puzzle at every tower
    but the first), and the rows of the ladder themselves (a column a level, none
    easier than the one before, level 1 what it was before there was one).
  * Level/Puzzles/TowerCode.lua and TowerOrder.lua, over 5,000 rolls each, at
    every level's length, a torn note laid over itself too:
    the code and the switch order printed exactly once in each text, equal
    to the answer read back out of the same roll; never all one digit, never
    left to right; no placeholder left; the print short enough for the paper.
  * Shared/Util/WireFlow.lua and Level/Puzzles/TowerFuse.lua, the wires behind
    tower 1's fuse, over FUSE_DEALS boards: each can be finished, is dark as
    dealt and stays dark whatever one tile is turned, takes the current into
    its first tile, needs between FuseTurns' turns, and is like no other of its
    round; the fewest turns are counted again by brute force on small boards;
    and three kinds of player who have never seen one play it, to hold how long
    it takes them and how often each earns the bonus.

A port vouches only for the code it was ported from, so each ported function
is also held to the exact Luau the port was written from (comments and line
wrapping aside; see campaign_ladder.tight and LUAU_PORTED): change one without
the other and this fails, naming the function and where the two part.

Then the config (Kinds' first three are the user's, for the ladder off, the bands nest, the
marker reaches past the arrow's arrival, every cooldown over the packet
floor, the box and the papers still the sizes their looks are drawn for), the
format arguments of every Campaign Copy line that takes any (COPY_ARGS), no
word of the Campaign's that says "beacon" (that the guide's sentences fit the
card is touch_hud.py's), the name test (no name the puzzles place or ask an author for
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
import json
import math
import os
import random
import re
import struct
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
GUIDE_UI_PATH = ("src", "client", "UI", "CampaignGuide.lua")
MODEL_PATH = ("src", "server", "Assets", "LightTowerModel.lua")
SPOTS_PATH = ("src", "server", "Round", "Campaign", "TowerPuzzleSpots.lua")
PROPS_PATH = ("src", "server", "Round", "Campaign", "TowerPuzzleProps.lua")
LOOKS_PATH = ("src", "server", "Round", "Campaign", "TowerPuzzleModels.lua")
TOWERS_PATH = ("src", "server", "Round", "Campaign", "Towers.lua")
CODE_PATH = ("src", "server", "Level", "Puzzles", "TowerCode.lua")
FUSE_PATH = ("src", "server", "Level", "Puzzles", "TowerFuse.lua")
FLOW_PATH = ("src", "shared", "Util", "WireFlow.lua")
ECONOMY_PATH = ("src", "shared", "Config", "EconomyConfig.lua")
ORDER_PATH = ("src", "server", "Level", "Puzzles", "TowerOrder.lua")
DEAL_PATH = ("src", "server", "Round", "Campaign", "TowerPuzzleDeal.lua")
PIECES_PATH = ("src", "server", "Assets", "ImportedPuzzlePieces.lua")
THINGS_PATH = ("src", "server", "Round", "Campaign", "TowerPuzzleThings.lua")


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


# The longest a slow player is given to connect the fuse once it is in its box, seconds (fuse_checks plays it).
CONNECT_WORST = 25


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
    GUIDE = luau.table_after(CC, "CampaignConfig.Guide = table.freeze({", RESOLVE)
    NUDGE = luau.table_after(CC, "CampaignConfig.Nudge = table.freeze({", RESOLVE)
    WAY_OUT = luau.table_after(CC, "CampaignConfig.WayOutWords = table.freeze({", RESOLVE)
    DEBUG = luau.table_after(CC, "CampaignConfig.Debug = table.freeze({", RESOLVE)
    for key in ("SpotRoom", "JunctionSize"):
        PUZZLES[key] = as_vector(PUZZLES[key])
    NOTE, TAG = PUZZLES["Note"], PUZZLES["Tag"]
    for spec in (NOTE, TAG):
        spec["paper"] = as_vector(spec["paper"])
    LINES = PUZZLES["Lines"]
    LADDER = PUZZLES["Ladder"]
    LEVELS = len(LADDER["Cans"])  # TowerPuzzleDeal.Levels

    GC = luau.read(*GENERATOR_PATH)
    GENERATOR_KINDS = luau.table_after(GC, "GeneratorConfig.Kind = table.freeze({", RESOLVE)
    WIRES = re.findall(r'name = "(\w+)"', luau.block_after(GC, "GeneratorConfig.Wires = table.freeze({"))
    TECHNICIANS = luau.table_after(luau.read(*PUZZLE_PATH), "PuzzleConfig.Technicians = table.freeze({", RESOLVE)
    NEVER_STAND_ON = luau.table_after(luau.read(*MAP_PATH), "MapConfig.NeverStandOn = table.freeze({", RESOLVE)
    INTERACTION = luau.table_after(luau.read(*GAME_PATH), "GameConfig.Interaction = table.freeze({", RESOLVE)
    ARRIVED = int(re.search(r"^local ARRIVED = (\d+)", luau.read(*WAYPOINT_PATH), re.M).group(1))
    PUZZLE_SPOT_RE = re.compile(r"beacon\d+")

    FUSE = luau.read(*FUSE_PATH)
    FUSE_TRIES = luau_constant(FUSE, "TRIES")
    FUSE_SHAPES = [
        int(sides)
        for sides in re.search(r"^local SHAPES = table\.freeze\(\{([\d, ]+)\}\)", FUSE, re.M).group(1).split(",")
    ]
    MAX_ANSWER = int(re.search(r"^GeneratorConfig\.MaxAnswer = (\d+)", GC, re.M).group(1))
    CLEAN_BONUS = int(re.search(r"^EconomyConfig\.CleanFuseBonus = (\d+)", luau.read(*ECONOMY_PATH), re.M).group(1))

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
    pool = list(PUZZLES["OldPanels"])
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
    if measure.get("bench") is True:
        return False, "near the workbench"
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


def code_generate(rng, index, length=None):  # TowerCode.generate
    count = length or PUZZLES["CodeDigits"]
    while True:
        digits = [rng.NextInteger(0, 9) for _ in range(count)]
        if count < 2 or not all_same(digits):
            break
    tech = TECHNICIANS[rng.NextInteger(1, len(TECHNICIANS)) - 1]
    return {
        "tower": index,
        "count": count,
        "digits": digits,
        "variant": rng.NextInteger(1, len(NOTE["texts"])),
        "tech": "%s %s" % (tech["first"], tech["last"]),
        "date": roll_date(rng),
        "line": LINES[rng.NextInteger(1, len(LINES)) - 1],
    }


def code_answer(values):  # TowerCode.answer
    parts = []
    for slot in range(1, values["count"] + 1):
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


def code_tear(rng, count):  # TowerCode.tear
    side = [1 if slot <= count // 2 else 2 for slot in range(1, count + 1)]
    for slot in range(count, 1, -1):
        swap = rng.NextInteger(1, slot)
        side[slot - 1], side[swap - 1] = side[swap - 1], side[slot - 1]
    return side


def code_masked(values, side, half):  # TowerCode.masked
    answer = code_answer(values)
    parts = []
    for slot in range(1, len(answer) + 1):
        parts.append(answer[slot - 1] if side[slot - 1] == half else "_")
    return " ".join(parts)


def code_halves(values, side):  # TowerCode.halves
    out = []
    for half in (1, 2):
        spoken = code_masked(values, side, half)
        filled = {
            "tower": values["tower"],
            "code": spoken,
            "tech": values["tech"],
            "date": values["date"],
            "line": values["line"],
        }
        texts = NOTE["halfTexts"]
        page = texts[half - 1] if half <= len(texts) else texts[0]
        out.append({"print": fill(NOTE["halfPrint"], filled), "page": fill(page, filled), "spoken": spoken})
    return out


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


def order_generate(rng, index, count=None):  # TowerOrder.generate
    palette = shuffled(rng, len(WIRES))
    bank = []
    for slot in range(1, min(count or PUZZLES["SwitchCount"], len(palette)) + 1):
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
    for slot in range(1, len(values["bank"]) + 1):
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


# ── the ports: WireFlow and TowerFuse ───────────────────────────────────────
#
# A board is WireFlow.Board as a dict; a tile is its number, from 1, and lists of tiles start at 0 here.

SIDES = (1, 2, 4, 8)  # WireFlow.Sides: Up, Right, Down, Left
OPPOSITE = {1: 4, 2: 8, 4: 1, 8: 2}  # WireFlow.Opposite


def flow_turned(sides, turns):  # WireFlow.turned
    for _ in range(turns % 4):
        sides = (sides - 8) * 2 + 1 if sides >= 8 else sides * 2
    return sides


def flow_has(sides, wanted):  # WireFlow.has
    return sides & wanted == wanted


def flow_beside(board, tile, side):  # WireFlow.beside
    columns = board["columns"]
    column = (tile - 1) % columns + 1
    if side == 1:
        return tile - columns if tile > columns else 0
    if side == 2:
        return tile + 1 if column < columns else 0
    if side == 4:
        return tile + columns if tile <= columns * (board["rows"] - 1) else 0
    return tile - 1 if column > 1 else 0


def flow_gates(board):  # WireFlow.gates
    return (board["entry"] - 1) * board["columns"] + 1, board["exit"] * board["columns"]


def flow_of(board, turns):  # WireFlow.flow: (depth, from, ends, lit)
    count = board["columns"] * board["rows"]
    first, last = flow_gates(board)
    tiles = board["tiles"]
    depth, came = [0] * count, [0] * count
    ends, lit = [], False
    if not flow_has(flow_turned(tiles[first - 1], turns[first - 1]), 8):
        ends.append((0, 2, first))
        return depth, came, ends, lit
    depth[first - 1], came[first - 1] = 1, 8
    queue = [first]
    head = 0
    while head < len(queue):
        tile = queue[head]
        head += 1
        sides = flow_turned(tiles[tile - 1], turns[tile - 1])
        for side in SIDES:
            if side == came[tile - 1] or not flow_has(sides, side):
                continue
            if tile == last and side == 2:
                lit = True
                continue
            after = flow_beside(board, tile, side)
            joined = after > 0 and flow_has(flow_turned(tiles[after - 1], turns[after - 1]), OPPOSITE[side])
            if not joined:
                ends.append((tile, side, after))
            elif depth[after - 1] == 0:
                depth[after - 1], came[after - 1] = depth[tile - 1] + 1, OPPOSITE[side]
                queue.append(after)
    return depth, came, ends, lit


def fuse_ways(board, low, high):  # TowerFuse.ways
    first, last = flow_gates(board)
    found = []
    way = [first]
    used = {first}

    def go(tile):
        if tile == last and len(way) >= low:
            found.append(list(way))
        if len(way) >= high:
            return
        for side in SIDES:
            after = flow_beside(board, tile, side)
            if after > 0 and after not in used:
                used.add(after)
                way.append(after)
                go(after)
                way.pop()
                used.discard(after)

    go(first)
    return found


def fuse_side_to(board, tile, other):  # TowerFuse.lua sideTo
    for side in SIDES:
        if flow_beside(board, tile, side) == other:
            return side
    return 0


def fuse_other_side(sides, place):  # TowerFuse.lua otherSide
    for side in SIDES:
        if not flow_has(sides, side):
            place -= 1
            if place == 0:
                return side
    return 0


def fuse_turns_to(sides, wanted):  # TowerFuse.lua turnsTo
    for turns in range(4):
        if flow_has(flow_turned(sides, turns), wanted):
            return turns
    return None


def fuse_fewest(board):  # TowerFuse.fewest
    first, last = flow_gates(board)
    best = None
    used = {first}

    def go(tile, came, spent):
        nonlocal best
        for side in SIDES:
            turns = fuse_turns_to(board["tiles"][tile - 1], came + side) if side != came else None
            if turns is not None and (best is None or spent + turns < best):
                if tile == last and side == 2:
                    best = spent + turns
                else:
                    after = flow_beside(board, tile, side)
                    if after > 0 and after not in used:
                        used.add(after)
                        go(after, OPPOSITE[side], spent + turns)
                        used.discard(after)

    go(first, 8, 0)
    return best


def fuse_size(level=None):  # TowerFuse.size
    if not level:
        return {
            "columns": PUZZLES["FuseColumns"],
            "rows": PUZZLES["FuseRows"],
            "route": PUZZLES["FuseRoute"],
            "turns": PUZZLES["FuseTurns"],
        }
    return {
        "columns": LADDER["FuseColumns"][level - 1],
        "rows": LADDER["FuseRows"][level - 1],
        "route": [LADDER["FuseRouteLeast"][level - 1], LADDER["FuseRouteMost"][level - 1]],
        "turns": [LADDER["FuseTurnsLeast"][level - 1], LADDER["FuseTurnsMost"][level - 1]],
    }


def fuse_lay(rng, size, ways=fuse_ways):  # TowerFuse.lua lay (`ways`: fuse_checks hands in one that remembers)
    columns, rows = size["columns"], size["rows"]
    board = {
        "columns": columns,
        "rows": rows,
        "entry": rng.NextInteger(1, rows),
        "exit": rng.NextInteger(1, rows),
        "tiles": [0] * (columns * rows),
    }
    tiles = board["tiles"]
    found = ways(board, size["route"][0], size["route"][1])
    if len(found) == 0:
        return None
    way = found[rng.NextInteger(1, len(found)) - 1]
    for place, tile in enumerate(way, start=1):
        came = 8 if place == 1 else fuse_side_to(board, tile, way[place - 2])
        to = 2 if place == len(way) else fuse_side_to(board, tile, way[place])
        tiles[tile - 1] = came + to
        if rng.NextNumber() < PUZZLES["FuseTee"]:
            tiles[tile - 1] += fuse_other_side(came + to, rng.NextInteger(1, 2))
    for tile in range(1, columns * rows + 1):
        if tiles[tile - 1] == 0:
            tiles[tile - 1] = FUSE_SHAPES[rng.NextInteger(1, len(FUSE_SHAPES)) - 1]
        tiles[tile - 1] = flow_turned(tiles[tile - 1], rng.NextInteger(0, 3))
    first = way[0]
    tiles[first - 1] = flow_turned(tiles[first - 1], fuse_turns_to(tiles[first - 1], 8) or 0)
    return board


def fuse_key(board):  # TowerFuse.key
    return "%d:%d:%s" % (board["entry"], board["exit"], ",".join(str(sides) for sides in board["tiles"]))


def fuse_deal(rng, dealt, ways=fuse_ways, level=None):  # TowerFuse.deal
    size = fuse_size(level)
    low, high = size["turns"][0], size["turns"][1]
    for _ in range(FUSE_TRIES):
        board = fuse_lay(rng, size, ways)
        if not board:
            return None
        fewest = fuse_fewest(board)
        key = fuse_key(board)
        if fewest is not None and low <= fewest <= high and key not in dealt:
            dealt.add(key)
            return dict(board, fewest=fewest, budget=fewest + PUZZLES["FuseSlack"])
    return None


def fuse_read(deal, answer):  # TowerFuse.read
    count = deal["columns"] * deal["rows"]
    if len(answer) != count + 1:
        return None, 0
    turns = []
    least = 0
    for tile in range(1, count + 1):
        turn = answer[tile - 1]
        if turn < 0 or turn > 3:
            return None, 0
        turns.append(turn)
        least += min(turn, 4 - turn)
    return turns, max(answer[count], least)


def fuse_check(deal, turns):  # TowerFuse.check
    return flow_of(deal, turns)[3]


# ── the ports: TowerPuzzleDeal, the ladder ──────────────────────────────────


def ladder_shuffled(listed, rng):  # TowerPuzzleDeal.lua shuffled
    out = list(listed)
    for index in range(len(out), 1, -1):
        swap = rng.NextInteger(1, index)
        out[index - 1], out[swap - 1] = out[swap - 1], out[index - 1]
    return out


def ladder_take(listed, but=None):  # TowerPuzzleDeal.lua take
    for index, name in enumerate(listed):
        if name != but:
            del listed[index]
            return name
    return listed.pop() if listed else None


def ladder_boards():  # TowerPuzzleDeal.boards
    return [name for name in PUZZLES["PanelKinds"] if name in GENERATOR_KINDS]


def ladder_pick(name):  # TowerPuzzleDeal.pick
    if name in LADDER["Walks"]:
        return {"kind": name, "panel": None}
    return {"kind": "Panel", "panel": name}


def ladder_round(count, rng, last=None, all_boards=None):  # TowerPuzzleDeal.round (all_boards: as once every board is there)
    walks = ladder_shuffled(LADDER["Walks"], rng)
    boards = ladder_shuffled(all_boards or ladder_boards(), rng)
    starts = [name for name in ladder_shuffled(LADDER["First"], rng) if name in walks or name in boards]
    picks = []
    lead = 0
    for tower in range(1, count + 1):
        name = None
        if tower == 1:
            name = ladder_take(starts, last)
        if not name:
            walk = lead < 0 or (lead == 0 and rng.NextInteger(1, 2) == 1)
            if walk:
                name = ladder_take(walks) or ladder_take(boards)
            else:
                name = ladder_take(boards) or ladder_take(walks)
        if not name:
            break
        for listed in (walks, boards):
            if name in listed:
                listed.remove(name)
        pick = ladder_pick(name)
        lead += -1 if pick["panel"] else 1
        picks.append(pick)
    return picks


def ladder_level(lit):  # TowerPuzzleDeal.levelOf
    return clamp(math.floor(lit) + 1, 1, LEVELS)


def ladder_at(row, level):  # TowerPuzzleDeal.at
    return row[clamp(level, 1, len(row)) - 1]


def ladder_name(pick):  # TowerPuzzleDeal.nameOf
    return pick["panel"] or pick["kind"]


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
        '.clone(PUZZLES.OldPanels) for index = #pool, 2, -1 do local swap = random:NextInteger(1, index) '
        'pool[index], pool[swap] = pool[swap], pool[index] end local dealt = {} for slot = 1, math.max(ma'
        'th.floor(count), 0) do table.insert(dealt, pool[(slot - 1) % #pool + 1]) end return dealt end'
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
        'y" end if measure.bench == true then return false, "near the workbench" end if (measure.spawn or'
        ' math.huge) < PUZZLES.SpotFromSpawn then return false, "near the spawn" end if (measure.spot or '
        'math.huge) < PUZZLES.SpotFromSpot then return false, "near a spot" end if measure.wet == nil or '
        'measure.room == nil or measure.sky == nil or way == nil then return false, UNMEASURED end return'
        ' true, if measure.sky and way == "Straight" then "Open" else "Covered" end'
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
        'function TowerCode.generate(random: Random, index: number, length: number?): Values local count '
        '= length or PUZZLES.CodeDigits local digits = {} repeat for slot = 1, count do digits[slot] = ra'
        'ndom:NextInteger(0, 9) end until count < 2 or not allSame(digits) local tech = PuzzleConfig.Tech'
        'nicians[random:NextInteger(1, #PuzzleConfig.Technicians)] return {tower = index, count = count, '
        'digits = digits, variant = random:NextInteger(1, #NOTE.texts), tech = string.format("%s %s", tec'
        'h.first, tech.last), date = rollDate(random), line = PUZZLES.Lines[random:NextInteger(1, #PUZZLE'
        'S.Lines)]} end'
    ),
    (
        ('src', 'server', 'Level', 'Puzzles', 'TowerCode.lua'),
        'function TowerCode.answer(',
        'code_answer',
        'function TowerCode.answer(values: Values): string local parts = {} for slot = 1, values.count do'
        ' local digit = values.digits[slot] if typeof(digit) ~= "number" or digit < 0 or digit > 9 or dig'
        'it % 1 ~= 0 then return "" end table.insert(parts, tostring(digit)) end return table.concat(part'
        's) end'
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
        ('src', 'server', 'Level', 'Puzzles', 'TowerCode.lua'),
        'function TowerCode.tear(',
        'code_tear',
        'function TowerCode.tear(random: Random, count: number): {number} local side = {} for slot = 1, c'
        'ount do side[slot] = if slot <= count // 2 then 1 else 2 end for slot = count, 2, -1 do local sw'
        'ap = random:NextInteger(1, slot) side[slot], side[swap] = side[swap], side[slot] end return side'
        ' end'
    ),
    (
        ('src', 'server', 'Level', 'Puzzles', 'TowerCode.lua'),
        'function TowerCode.masked(',
        'code_masked',
        'function TowerCode.masked(values: Values, side: {number}, half: number): string local answer = T'
        'owerCode.answer(values) local parts = {} for slot = 1, #answer do table.insert(parts, if side[sl'
        'ot] == half then string.sub(answer, slot, slot) else "_") end return table.concat(parts, " ") en'
        'd'
    ),
    (
        ('src', 'server', 'Level', 'Puzzles', 'TowerCode.lua'),
        'function TowerCode.halves(',
        'code_halves',
        'function TowerCode.halves(values: Values, side: {number}): {{print: string, page: string, spoken'
        ': string}} local out = {} for half = 1, 2 do local spoken = TowerCode.masked(values, side, half)'
        ' local fill = {tower = values.tower, code = spoken, tech = values.tech, date = values.date, line'
        ' = values.line} local page = NOTE.halfTexts[half] or NOTE.halfTexts[1] out[half] = {print = Puzz'
        'leConfig.fill(NOTE.halfPrint, fill), page = PuzzleConfig.fill(page, fill), spoken = spoken} end '
        'return out end'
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
        'function TowerOrder.generate(random: Random, index: number, count: number?): Values local palett'
        'e = shuffled(random, #GeneratorConfig.Wires) local bank = {} for slot = 1, math.min(count or PUZ'
        'ZLES.SwitchCount, #palette) do bank[slot] = GeneratorConfig.Wires[palette[slot]].name end local '
        'order repeat order = shuffled(random, #bank) until #bank < 2 or not inPlace(order) local tech = '
        'PuzzleConfig.Technicians[random:NextInteger(1, #PuzzleConfig.Technicians)] return {tower = index'
        ', bank = bank, order = order, variant = random:NextInteger(1, #TAG.texts), tech = string.format('
        '"%s %s", tech.first, tech.last), date = rollDate(random), line = PUZZLES.Lines[random:NextIntege'
        'r(1, #PUZZLES.Lines)]} end'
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
        'function TowerOrder.answer(values: Values): string local parts = {} for slot = 1, #values.bank d'
        'o local position = values.order[slot] if typeof(position) ~= "number" or values.bank[position] ='
        '= nil then return "" end table.insert(parts, tostring(position)) end return table.concat(parts) '
        'end'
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
    (
        ('src', 'shared', 'Util', 'WireFlow.lua'),
        'function WireFlow.turned(',
        'flow_turned',
        'function WireFlow.turned(sides: number, turns: number): number for _ = 1, turns % 4 do sides = i'
        'f sides >= 8 then (sides - 8) * 2 + 1 else sides * 2 end return sides end'
    ),
    (
        ('src', 'shared', 'Util', 'WireFlow.lua'),
        'function WireFlow.has(',
        'flow_has',
        'function WireFlow.has(sides: number, wanted: number): boolean return bit32.band(sides, wanted) ='
        '= wanted end'
    ),
    (
        ('src', 'shared', 'Util', 'WireFlow.lua'),
        'function WireFlow.beside(',
        'flow_beside',
        'function WireFlow.beside(board: Board, tile: number, side: number): number local columns = board'
        '.columns local column = (tile - 1) % columns + 1 if side == 1 then return if tile > columns then'
        ' tile - columns else 0 elseif side == 2 then return if column < columns then tile + 1 else 0 els'
        'eif side == 4 then return if tile <= columns * (board.rows - 1) then tile + columns else 0 end r'
        'eturn if column > 1 then tile - 1 else 0 end'
    ),
    (
        ('src', 'shared', 'Util', 'WireFlow.lua'),
        'function WireFlow.gates(',
        'flow_gates',
        'function WireFlow.gates(board: Board): (number, number) return (board.entry - 1) * board.columns'
        ' + 1, board.exit * board.columns end'
    ),
    (
        ('src', 'shared', 'Util', 'WireFlow.lua'),
        'function WireFlow.flow(',
        'flow_of',
        'function WireFlow.flow(board: Board, turns: {number}): Flow local count = board.columns * board.'
        'rows local first, last = WireFlow.gates(board) local depth, from = table.create(count, 0), table'
        '.create(count, 0) local ends: {End} = {} local flow = {depth = depth, from = from, ends = ends, '
        'lit = false} if not WireFlow.has(WireFlow.turned(board.tiles[first], turns[first]), 8) then tabl'
        'e.insert(ends, {tile = 0, side = 2, next = first}) return flow end depth[first], from[first] = 1'
        ', 8 local queue = {first} local head = 1 while head <= #queue do local tile = queue[head] head +'
        '= 1 local sides = WireFlow.turned(board.tiles[tile], turns[tile]) for _, side in SIDES do if sid'
        'e == from[tile] or not WireFlow.has(sides, side) then continue end if tile == last and side == 2'
        ' then flow.lit = true continue end local next = WireFlow.beside(board, tile, side) local joined '
        '= next > 0 and WireFlow.has(WireFlow.turned(board.tiles[next], turns[next]), OPPOSITE[side]) if '
        'not joined then table.insert(ends, {tile = tile, side = side, next = next}) elseif depth[next] ='
        '= 0 then depth[next], from[next] = depth[tile] + 1, OPPOSITE[side] table.insert(queue, next) end'
        ' end end return flow end'
    ),
    (
        ('src', 'server', 'Level', 'Puzzles', 'TowerFuse.lua'),
        'function TowerFuse.ways(',
        'fuse_ways',
        'function TowerFuse.ways(board: WireFlow.Board, low: number, high: number): {{number}} local firs'
        't, last = WireFlow.gates(board) local found = {} local way = {first} local used = {[first] = tru'
        'e} local function go(tile: number) if tile == last and #way >= low then table.insert(found, tabl'
        'e.clone(way)) end if #way >= high then return end for _, side in SIDES do local next = WireFlow.'
        'beside(board, tile, side) if next > 0 and not used[next] then used[next] = true table.insert(way'
        ', next) go(next) table.remove(way) used[next] = nil end end end go(first) return found end'
    ),
    (
        ('src', 'server', 'Level', 'Puzzles', 'TowerFuse.lua'),
        'local function sideTo(',
        'fuse_side_to',
        'local function sideTo(board: WireFlow.Board, tile: number, other: number): number for _, side in'
        ' SIDES do if WireFlow.beside(board, tile, side) == other then return side end end return 0 end'
    ),
    (
        ('src', 'server', 'Level', 'Puzzles', 'TowerFuse.lua'),
        'local function otherSide(',
        'fuse_other_side',
        'local function otherSide(sides: number, place: number): number for _, side in SIDES do if not Wi'
        'reFlow.has(sides, side) then place -= 1 if place == 0 then return side end end end return 0 end'
    ),
    (
        ('src', 'server', 'Level', 'Puzzles', 'TowerFuse.lua'),
        'local function turnsTo(',
        'fuse_turns_to',
        'local function turnsTo(sides: number, wanted: number): number? for turns = 0, 3 do if WireFlow.h'
        'as(WireFlow.turned(sides, turns), wanted) then return turns end end return nil end'
    ),
    (
        ('src', 'server', 'Level', 'Puzzles', 'TowerFuse.lua'),
        'function TowerFuse.fewest(',
        'fuse_fewest',
        'function TowerFuse.fewest(board: WireFlow.Board): number? local first, last = WireFlow.gates(boa'
        'rd) local best: number? = nil local used = {[first] = true} local function go(tile: number, from'
        ': number, spent: number) for _, side in SIDES do local turns = if side ~= from then turnsTo(boar'
        'd.tiles[tile], from + side) else nil if turns and (best == nil or spent + turns < best) then if '
        'tile == last and side == 2 then best = spent + turns else local next = WireFlow.beside(board, ti'
        'le, side) if next > 0 and not used[next] then used[next] = true go(next, OPPOSITE[side], spent +'
        ' turns) used[next] = nil end end end end end go(first, 8, 0) return best end'
    ),
    (
        ('src', 'server', 'Level', 'Puzzles', 'TowerFuse.lua'),
        'function TowerFuse.size(',
        'fuse_size',
        'function TowerFuse.size(level: number?): Size if not level then return {columns = PUZZLES.FuseCo'
        'lumns, rows = PUZZLES.FuseRows, route = PUZZLES.FuseRoute, turns = PUZZLES.FuseTurns} end local '
        'ladder = PUZZLES.Ladder return {columns = ladder.FuseColumns[level], rows = ladder.FuseRows[leve'
        'l], route = {ladder.FuseRouteLeast[level], ladder.FuseRouteMost[level]}, turns = {ladder.FuseTur'
        'nsLeast[level], ladder.FuseTurnsMost[level]}} end'
    ),
    (
        ('src', 'server', 'Level', 'Puzzles', 'TowerFuse.lua'),
        'local function lay(',
        'fuse_lay',
        'local function lay(random: Random, size: Size): WireFlow.Board? local columns, rows = size.colum'
        'ns, size.rows local board = {columns = columns, rows = rows, entry = random:NextInteger(1, rows)'
        ', exit = random:NextInteger(1, rows), tiles = table.create(columns * rows, 0)} local ways = Towe'
        'rFuse.ways(board, size.route[1], size.route[2]) if #ways == 0 then return nil end local way = wa'
        'ys[random:NextInteger(1, #ways)] for place, tile in way do local from = if place == 1 then 8 els'
        'e sideTo(board, tile, way[place - 1]) local to = if place == #way then 2 else sideTo(board, tile'
        ', way[place + 1]) board.tiles[tile] = from + to if random:NextNumber() < PUZZLES.FuseTee then bo'
        'ard.tiles[tile] += otherSide(from + to, random:NextInteger(1, 2)) end end for tile = 1, columns '
        '* rows do if board.tiles[tile] == 0 then board.tiles[tile] = SHAPES[random:NextInteger(1, #SHAPE'
        'S)] end board.tiles[tile] = WireFlow.turned(board.tiles[tile], random:NextInteger(0, 3)) end loc'
        'al first = way[1] board.tiles[first] = WireFlow.turned(board.tiles[first], turnsTo(board.tiles[f'
        'irst], 8) or 0) return board end'
    ),
    (
        ('src', 'server', 'Level', 'Puzzles', 'TowerFuse.lua'),
        'function TowerFuse.key(',
        'fuse_key',
        'function TowerFuse.key(board: WireFlow.Board): string return string.format("%d:%d:%s", board.ent'
        'ry, board.exit, table.concat(board.tiles, ",")) end'
    ),
    (
        ('src', 'server', 'Level', 'Puzzles', 'TowerFuse.lua'),
        'function TowerFuse.deal(',
        'fuse_deal',
        'function TowerFuse.deal(random: Random, dealt: {[string]: boolean}, level: number?): Deal? local'
        ' size = TowerFuse.size(level) local low, high = size.turns[1], size.turns[2] for _ = 1, TRIES do'
        ' local board = lay(random, size) if not board then return nil end local fewest = TowerFuse.fewes'
        't(board) local key = TowerFuse.key(board) if fewest and fewest >= low and fewest <= high and not'
        ' dealt[key] then dealt[key] = true return {columns = board.columns, rows = board.rows, entry = b'
        'oard.entry, exit = board.exit, tiles = board.tiles, fewest = fewest, budget = fewest + PUZZLES.F'
        'useSlack} end end return nil end'
    ),
    (
        ('src', 'server', 'Level', 'Puzzles', 'TowerFuse.lua'),
        'function TowerFuse.read(',
        'fuse_read',
        'function TowerFuse.read(deal: Deal, answer: {number}): ({number}?, number) local count = deal.co'
        'lumns * deal.rows if #answer ~= count + 1 then return nil, 0 end local turns = {} local least = '
        '0 for tile = 1, count do local turn = answer[tile] if turn < 0 or turn > 3 then return nil, 0 en'
        'd turns[tile] = turn least += math.min(turn, 4 - turn) end return turns, math.max(answer[count +'
        ' 1], least) end'
    ),
    (
        ('src', 'server', 'Level', 'Puzzles', 'TowerFuse.lua'),
        'function TowerFuse.check(',
        'fuse_check',
        'function TowerFuse.check(deal: Deal, turns: {number}): boolean return WireFlow.flow(deal, turns)'
        '.lit end'
    ),
    (
        ('src', 'server', 'Round', 'Campaign', 'TowerPuzzleDeal.lua'),
        'local function shuffled(',
        'ladder_shuffled',
        'local function shuffled(list: {string}, random: Random): {string} local out = table.clone(list) '
        'for index = #out, 2, -1 do local swap = random:NextInteger(1, index) out[index], out[swap] = out'
        '[swap], out[index] end return out end'
    ),
    (
        ('src', 'server', 'Round', 'Campaign', 'TowerPuzzleDeal.lua'),
        'local function take(',
        'ladder_take',
        'local function take(list: {string}, but: string?): string? for index, name in list do if name ~='
        ' but then table.remove(list, index) return name end end return table.remove(list) end'
    ),
    (
        ('src', 'server', 'Round', 'Campaign', 'TowerPuzzleDeal.lua'),
        'function TowerPuzzleDeal.boards(',
        'ladder_boards',
        'function TowerPuzzleDeal.boards(): {string} local out = {} for _, name in PUZZLES.PanelKinds do '
        'if (GeneratorConfig.Kind :: any)[name] ~= nil then table.insert(out, name) end end return out en'
        'd'
    ),
    (
        ('src', 'server', 'Round', 'Campaign', 'TowerPuzzleDeal.lua'),
        'function TowerPuzzleDeal.pick(',
        'ladder_pick',
        'function TowerPuzzleDeal.pick(name: string): Pick if table.find(LADDER.Walks, name) then return '
        '{kind = name} end return {kind = "Panel", panel = name} end'
    ),
    (
        ('src', 'server', 'Round', 'Campaign', 'TowerPuzzleDeal.lua'),
        'function TowerPuzzleDeal.round(',
        'ladder_round',
        'function TowerPuzzleDeal.round(count: number, random: Random, last: string?): {Pick} local walks'
        ' = shuffled(LADDER.Walks, random) local boards = shuffled(TowerPuzzleDeal.boards(), random) loca'
        'l starts = {} for _, name in shuffled(LADDER.First, random) do if table.find(walks, name) or tab'
        'le.find(boards, name) then table.insert(starts, name) end end local picks = {} local lead = 0 fo'
        'r tower = 1, count do local name: string? = nil if tower == 1 then name = take(starts, last) end'
        ' if not name then local walk = lead < 0 or (lead == 0 and random:NextInteger(1, 2) == 1) name = '
        'if walk then take(walks) or take(boards) else take(boards) or take(walks) end if not name then b'
        'reak end for _, list in {walks, boards} do local at = table.find(list, name) if at then table.re'
        'move(list, at) end end local pick = TowerPuzzleDeal.pick(name) lead += if pick.panel then -1 els'
        'e 1 table.insert(picks, pick) end return picks end'
    ),
    (
        ('src', 'server', 'Round', 'Campaign', 'TowerPuzzleDeal.lua'),
        'function TowerPuzzleDeal.levelOf(',
        'ladder_level',
        'function TowerPuzzleDeal.levelOf(lit: number): number return math.clamp(math.floor(lit) + 1, 1, '
        'TowerPuzzleDeal.Levels) end'
    ),
    (
        ('src', 'server', 'Round', 'Campaign', 'TowerPuzzleDeal.lua'),
        'function TowerPuzzleDeal.at(',
        'ladder_at',
        'function TowerPuzzleDeal.at(row: {number}, level: number): number return row[math.clamp(level, 1'
        ', #row)] end'
    ),
    (
        ('src', 'server', 'Round', 'Campaign', 'TowerPuzzleDeal.lua'),
        'function TowerPuzzleDeal.nameOf(',
        'ladder_name',
        'function TowerPuzzleDeal.nameOf(pick: Pick): string return pick.panel or pick.kind end'
    ),
)


# ── the checks ──────────────────────────────────────────────────────────────

problems = []


def check(ok, message):
    if not ok:
        problems.append(message)
    return ok


# The boards the ladder brought: PanelKinds lists them, and a build without one never deals it.
NEW_BOARDS = {"Echo", "Dial", "Crank"}


def ladder_config_checks():
    """TowerPuzzles.Ladder: a column for every level in every row, none easier than the one before, level 1 of what was
    here before what it was, and lists that a round can be dealt from."""
    check(isinstance(LADDER.get("Enabled"), bool), "TowerPuzzles.Ladder.Enabled is not true or false")
    check(LEVELS >= TOWERS["MaxTowers"], f"the ladder has {LEVELS} levels for up to {TOWERS['MaxTowers']} towers")
    walks = LADDER["Walks"]
    check(set(walks) == {"Fuse", "Code", "Switches", "Fuel", "Key"}, f"Ladder.Walks is {walks}, not the five there are")
    check(
        set(LADDER["First"]) <= set(walks) | set(PUZZLES["PanelKinds"]) and len(set(LADDER["First"]) - NEW_BOARDS) >= 2,
        f"Ladder.First {LADDER['First']} needs two that every build has, or one round would begin like the one before it",
    )
    for key, row in LADDER.items():
        if isinstance(row, list) and row and isinstance(row[0], (int, float)):
            check(len(row) == LEVELS, f"Ladder.{key} has {len(row)} columns for {LEVELS} levels")
            check(all(a <= b for a, b in zip(row, row[1:])), f"Ladder.{key} {row} gets easier on the way up")
    check(fuse_size(1) == fuse_size(None), f"level 1 of the fuse {fuse_size(1)} is not what the fuse was, {fuse_size(None)}")
    check(LADDER["CodeDigits"][0] == PUZZLES["CodeDigits"], "level 1 of the code is not CodeDigits long")
    check(LADDER["Switches"][0] == PUZZLES["SwitchCount"], "level 1 of the switches is not SwitchCount of them")
    check(max(LADDER["Switches"]) <= len(WIRES), f"Ladder.Switches wants more colours than the {len(WIRES)} Wires")
    check(max(LADDER["CodeDigits"]) <= 8, "the keypad takes 8 digits at most (VaultController's openPad)")
    for level in range(1, LEVELS + 1):
        size = fuse_size(level)
        tiles = size["columns"] * size["rows"]
        check(
            tiles + 1 <= MAX_ANSWER,
            f"the fuse's board of level {level} answers with {tiles + 1} numbers, over GeneratorConfig.MaxAnswer "
            f"({MAX_ANSWER}): Pack.sanitise would refuse every answer and nobody could connect it",
        )
    check(1 <= LADDER["CansAlone"] <= 2, f"Ladder.CansAlone is {LADDER['CansAlone']}: nobody alone walks for more than two")
    check(1 <= LADDER["Cans"][0] and max(LADDER["Cans"]) <= 3, f"Ladder.Cans {LADDER['Cans']} is outside 1 to 3")
    check(2 <= PUZZLES["PourSeconds"] <= 3, f"a can takes {PUZZLES['PourSeconds']} s to pour, not about 2.5")
    check(
        PUZZLES["KeyRadius"] < PUZZLES["KeyNear"] < PUZZLES["KeyLeash"],
        "the one with the key must be called back from outside KeyRadius with nobody within KeyNear, and from KeyLeash always",
    )
    check(
        LADDER["BoardLetThrough"] >= 4 * max(WORST["Echo"]),
        f"BoardLetThrough ({LADDER['BoardLetThrough']} s) lets a board through before a slow player has had four goes at it",
    )


def config_checks():
    kinds, towers = PUZZLES["Kinds"], TOWERS["MaxTowers"]
    allowed = {"Fuse", "Code", "Switches", "Panel"}
    check(len(kinds) >= towers, f"TowerPuzzles.Kinds has {len(kinds)} rows for up to {towers} towers")
    check(set(kinds) <= allowed, f"TowerPuzzles.Kinds {kinds} has a kind outside {sorted(allowed)}")
    check(
        list(kinds[:3]) == ["Fuse", "Code", "Switches"],
        f"TowerPuzzles.Kinds starts {list(kinds[:3])}: with the ladder off the first three are Fuse, Code, Switches, the "
        f"user's three; change them only with the user",
    )
    ladder_config_checks()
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
    panel_kinds, old_panels = PUZZLES["PanelKinds"], PUZZLES["OldPanels"]
    check(len(old_panels) > 0, "TowerPuzzles.OldPanels is empty")
    check(
        set(old_panels) <= set(GENERATOR_KINDS.values()) and set(old_panels) <= set(panel_kinds),
        f"OldPanels {old_panels} names a board GeneratorConfig.Kind or PanelKinds does not have",
    )
    check(
        set(panel_kinds) - set(GENERATOR_KINDS.values()) <= NEW_BOARDS,
        f"PanelKinds {panel_kinds} names a board GeneratorConfig.Kind does not have, so no tower is ever dealt it "
        f"(TowerPuzzleDeal.boards)",
    )
    check(
        not ({"BreakerOrder", "PressureValve"} & set(panel_kinds)),
        "PanelKinds may not hold BreakerOrder (too like the switches) or PressureValve (a reflex, no Reduce Motion version)",
    )
    panels = kinds[:towers].count("Panel")
    check(
        len(set(old_panels)) >= panels,
        f"{panels} Panel towers but only {len(set(old_panels))} OldPanels: two would get the same generator panel",
    )
    floor = PUZZLES["PacketFloor"]
    for key in ("CodeCooldown", "SwitchCooldown", "PanelCooldown"):
        check(floor <= PUZZLES[key], f"PacketFloor ({floor}) is over {key} ({PUZZLES[key]}): a fair retry would be dropped")
    check(floor <= PUZZLES["FuseCooldown"], f"PacketFloor ({floor}) is over FuseCooldown ({PUZZLES['FuseCooldown']})")
    tiles = PUZZLES["FuseColumns"] * PUZZLES["FuseRows"]
    check(
        tiles + 1 <= MAX_ANSWER,
        f"a fuse's board of {tiles} tiles answers with {tiles + 1} numbers, over GeneratorConfig.MaxAnswer "
        f"({MAX_ANSWER}): Pack.sanitise would refuse every answer and nobody could connect it",
    )
    check(
        2 <= PUZZLES["FuseTurns"][0] <= PUZZLES["FuseTurns"][1] and PUZZLES["FuseSlack"] >= 0,
        f"FuseTurns {list(PUZZLES['FuseTurns'])} must start at 2 or more (never lit by one lucky tap), in order, with a "
        f"FuseSlack of 0 or more",
    )
    towers = luau.read(*TOWERS_PATH)
    most, half = luau_constant(towers, "HEAD_START_MOST"), luau_constant(towers, "HALF")
    check(
        0 < PUZZLES["FuseCharge"] <= most < half,
        f"FuseCharge ({PUZZLES['FuseCharge']}) must be over 0 and no more than Towers' HEAD_START_MOST ({most}), itself "
        f"under HALF ({half}), where the horde is called",
    )
    check(
        PUZZLES["FuseLetThrough"] >= 4 * CONNECT_WORST,
        f"FuseLetThrough ({PUZZLES['FuseLetThrough']} s) lets a fuse through before a slow player ({CONNECT_WORST} s) has "
        f"had four goes at it: the mini game would finish itself",
    )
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


def wrapped(line, width):
    """`line` as a label of `width` characters breaks it, at its spaces."""
    out = [""]
    for word in line.split(" "):
        if out[-1] and len(out[-1]) + 1 + len(word) > width:
            out.append(word)
        else:
            out[-1] = f"{out[-1]} {word}".strip()
    return out


def print_fits(text, what):
    lines = [part for line in text.split("\n") for part in wrapped(line, 28)]
    check(
        len(lines) <= 3 and all(len(line) <= 28 for line in lines),
        f"{what} prints {len(lines)} line(s), the longest {max(len(line) for line in lines)} characters: at most 3 lines "
        f"of 28 fit the paper ({text!r})",
    )


def template_checks():
    digits = PUZZLES["CodeDigits"]
    check(NOTE["halfPrint"].count("{code}") == 1 and len(NOTE["halfTexts"]) == 2, "a torn note is a print and two pages")
    for text in NOTE["halfTexts"]:
        check(text.count("{code}") == 1, f"a page of a torn note must hold {{code}} exactly once: {text!r}")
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
    for text in [NOTE["print"], TAG["print"], NOTE["prompt"], TAG["prompt"]] + list(NOTE["texts"]) + list(
        TAG["texts"]
    ) + list(LINES) + [NOTE["halfPrint"], NOTE["halfPrompt"]] + list(NOTE["halfTexts"]):
        check("beacon" not in text.lower(), f"a puzzle text says \"beacon\": {text!r}")

    seen_codes, seen_orders = set(), set()
    for seed in range(5000):
        rng = Rng(seed)
        level = seed % (LEVELS + 1)  # 0: with the ladder off
        digits = ladder_at(LADDER["CodeDigits"], level) if level else PUZZLES["CodeDigits"]
        values = code_generate(rng, 1 + seed % TOWERS["MaxTowers"], digits if level else None)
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
        if digits >= 4:
            # Torn: each digit on one paper and in its own place on both, nothing given away twice, two on either at least.
            halves = code_halves(values, code_tear(rng, digits))
            rows = [half["spoken"].split(" ") for half in halves]
            check(
                all(sorted(pair) == sorted(("_", digit)) for digit, *pair in zip(answer, *rows)),
                f"seed {seed}: the halves {rows} of {answer} do not lie over each other",
            )
            check(all(digits - row.count("_") >= 2 for row in rows), f"seed {seed}: one half of {rows} is hardly worth finding")
            for half in halves:
                for text in (half["print"], half["page"]):
                    check(text.count(half["spoken"]) == 1 and not PLACEHOLDER.search(text), f"seed {seed}: a half says {text!r}")
                    check(" ".join(answer) not in text, f"seed {seed}: one half gives the whole code away: {text!r}")
                print_fits(half["print"], f"seed {seed}: half the note")
        if problems:
            return

        count = ladder_at(LADDER["Switches"], level) if level else PUZZLES["SwitchCount"]
        values = order_generate(rng, 1 + seed % TOWERS["MaxTowers"], count if level else None)
        order, bank, answer = order_order(values), order_colours(values), order_answer(values)
        check(len(bank) == count and len(set(bank)) == len(bank), f"seed {seed}: the bank {bank} repeats a colour")
        check(sorted(order) == list(range(1, len(bank) + 1)), f"seed {seed}: the order {order} is not a permutation")
        check(not in_place(order), f"seed {seed}: the order {order} is left to right")
        check(answer == "".join(map(str, order)), f"seed {seed}: the answer {answer} is not the order {order}")
        if count == PUZZLES["SwitchCount"]:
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

    # The longest values at once: the highest tower number, the longest colour names, as many as there ever are.
    digits = max(LADDER["CodeDigits"])
    longest = sorted(WIRES, key=len, reverse=True)[: max(LADDER["Switches"])]
    widest = {"tower": TOWERS["MaxTowers"], "code": " ".join("8" * digits), "sequence": ", ".join(longest), "tech": "", "date": "", "line": ""}
    print_fits(fill(NOTE["print"], widest), "the note with its longest values")
    print_fits(fill(TAG["print"], widest), "the tag with its longest values")


# ── the fuse's boards, and who plays them ───────────────────────────────────

FUSE_DEALS = 2000
LEVEL_DEALS = 150  # and as many again of every level's
# How long each level's board may take somebody new, seconds: the middle of them, and one in ten of the slowest.
FUSE_SECONDS = ((10, 20, 25), (12, 25, 32), (13, 30, 38), (14, 35, 45), (18, 45, 60))
# Who plays: seconds to think before each tile, how often they turn one once too often, how far ahead they look.
PLAYERS = {
    "careful": {"think": 1.0, "slip": 0.02, "look": 3},
    "ordinary": {"think": 0.9, "slip": 0.05, "look": 2},
    "careless": {"think": 0.6, "slip": 0.15, "look": 1},
}
SECONDS_TO_LOOK, SECONDS_A_TAP = 1.5, 0.32


def play_fuse(deal, rng, think, slip, look):
    """Somebody who has never seen the board, at it. They follow the light: they turn the tile it stops at until
    it takes the current on, toward the lamp where they can and where it looks, `look` tiles ahead, as if one could
    go on; they turn back and try another way when they are stuck. Returns their turns and their seconds."""
    tiles = list(deal["tiles"])
    board = dict(deal, tiles=tiles)
    still = [0] * len(tiles)
    first, last = flow_gates(board)
    columns = board["columns"]
    used, seconds = 0, SECONDS_TO_LOOK

    def ways_on(tile, came, seen):
        for side in SIDES:
            if side == came or fuse_turns_to(tiles[tile - 1], came + side) is None:
                continue
            after = flow_beside(board, tile, side)
            if tile == last and side == 2:
                yield side, 0
            elif after > 0 and after not in seen:
                yield side, after

    def hopeful(tile, came, seen, ahead):
        return ahead == 0 or any(
            after == 0 or hopeful(after, OPPOSITE[side], seen | {after}, ahead - 1)
            for side, after in ways_on(tile, came, seen)
        )

    def go(tile, came, seen):
        nonlocal used, seconds
        choices = []
        for side, after in ways_on(tile, came, seen):
            if after == 0:
                choices.append((-9, side, after))
            elif hopeful(after, OPPOSITE[side], seen | {after}, look - 1):
                column, row = (after - 1) % columns + 1, (after - 1) // columns + 1
                away = columns - column + abs(row - board["exit"])
                choices.append((away + rng.NextNumber(0, 0.9), side, after))
        for _, side, after in sorted(choices):
            seconds += think * rng.NextNumber(0.6, 1.5)
            while not flow_has(tiles[tile - 1], came + side) or rng.NextNumber() < slip:
                tiles[tile - 1] = flow_turned(tiles[tile - 1], 1)
                used += 1
                seconds += SECONDS_A_TAP * rng.NextNumber(0.7, 1.4)
            if after == 0 or go(after, OPPOSITE[side], seen | {after}):
                return True
        return False

    done = go(first, 8, {first})
    check(done and flow_of(board, still)[3], f"a player finds no way across the board {fuse_key(deal)}")
    return used, seconds


def at_share(values, share):
    return sorted(values)[int(len(values) * share)]


def fuse_checks():
    """Every board dealt keeps TowerFuse's promises. Returns what the summary says of them."""
    remembered = {}

    def ways(board, low, high):  # fuse_ways, once for each pair of rows
        key = (board["entry"], board["exit"])
        if key not in remembered:
            remembered[key] = fuse_ways(board, low, high)
        return remembered[key]

    # The fewest turns, counted again without any of the port's cleverness: every way to turn a small board.
    rng = Rng(4)
    for number in range(8):
        small = {"columns": 3, "rows": 2, "entry": rng.NextInteger(1, 2), "exit": rng.NextInteger(1, 2)}
        small["tiles"] = [flow_turned(FUSE_SHAPES[rng.NextInteger(1, len(FUSE_SHAPES)) - 1], rng.NextInteger(0, 3)) for _ in range(6)]
        lit = [sum(turns) for turns in itertools.product(range(4), repeat=6) if flow_of(small, turns)[3]]
        counted = min(lit) if lit else None
        check(
            fuse_fewest(small) == counted,
            f"small board {number} ({fuse_key(small)}): TowerFuse.fewest says {fuse_fewest(small)}, trying every way "
            f"to turn it says {counted}",
        )

    levels = [fuse_level_checks(level) for level in range(2, LEVELS + 1)]
    if problems:
        return None

    low, high = PUZZLES["FuseTurns"]
    rows_met, keys, needed, shapes = set(), set(), [], {2: 0, 3: 0}
    played = {name: ([], [], []) for name in PLAYERS}
    for seed in range(FUSE_DEALS):
        rng = Rng(seed)
        dealt = set()
        deal = fuse_deal(rng, dealt, ways)
        if not check(deal is not None, f"seed {seed}: no board in {FUSE_TRIES} tries: the fuse would connect by being fitted"):
            return None
        what = f"seed {seed}, board {fuse_key(deal)}"
        first, _ = flow_gates(deal)
        depth, _, ends, lit = flow_of(deal, [0] * len(deal["tiles"]))
        check(not lit, f"{what}: the lamp is lit as dealt")
        check(depth[first - 1] == 1 and len(ends) > 0, f"{what}: the first tile does not take the current, so nothing shows how it runs")
        check(low <= deal["fewest"] <= high, f"{what}: it needs {deal['fewest']} turns, outside FuseTurns {[low, high]}")
        check(deal["budget"] == deal["fewest"] + PUZZLES["FuseSlack"], f"{what}: its budget is not its fewest turns and FuseSlack")
        rows_met.add((deal["entry"], deal["exit"]))
        keys.add(fuse_key(deal))
        needed.append(deal["fewest"])
        for sides in deal["tiles"]:
            shapes[bin(sides).count("1")] += 1
        if seed < 300:
            for tile in range(len(deal["tiles"])):
                for turn in (1, 2, 3):
                    turns = [0] * len(deal["tiles"])
                    turns[tile] = turn
                    check(not fuse_check(deal, turns), f"{what}: turning tile {tile + 1} alone lights the lamp")
        if seed < 250:
            again = fuse_deal(Rng(seed), dealt, ways)
            check(again is not None and fuse_key(again) != fuse_key(deal), f"{what}: a second one in its round is the same, or none")
            for name, kind in PLAYERS.items():
                used, seconds = play_fuse(deal, rng, **kind)
                played[name][0].append(used)
                played[name][1].append(seconds)
                played[name][2].append(used <= deal["budget"])
        if problems:
            return None
    rows = PUZZLES["FuseRows"]
    check(len(rows_met) == rows * rows, f"{FUSE_DEALS} boards put the fuse and the lamp in only {len(rows_met)} pairs of rows")
    check(len(keys) >= FUSE_DEALS * 0.99, f"{FUSE_DEALS} boards were only {len(keys)} different ones")
    check(at_share(needed, 0.5) >= (low + high) / 2 - 2, f"half the boards need {at_share(needed, 0.5)} turns or fewer: too few")

    # What comes back: a board's shape, every tile's turns in range, and never fewer turns than those can have taken.
    count = len(deal["tiles"])
    for answer, why in (([0] * count, "a number short"), ([0] * (count + 2), "a number over"),
                        ([4] + [0] * count, "a tile turned 4"), ([-1] + [0] * count, "a tile turned -1"), ([], "nothing")):
        check(fuse_read(deal, answer) == (None, 0), f"TowerFuse.read takes an answer with {why}")
    check(fuse_read(deal, [1, 2, 3] + [0] * (count - 3) + [0]) == ([1, 2, 3] + [0] * (count - 3), 4), "a claim of no turns at all is believed")
    check(fuse_read(deal, [1] + [0] * (count - 1) + [9])[1] == 9, "TowerFuse.read forgets turns that were made")

    # Ten to twenty seconds for somebody new, about a dozen turns, and a bonus that care earns.
    used, seconds, clean = played["ordinary"]
    check(
        10 <= at_share(seconds, 0.5) <= 20 and at_share(seconds, 0.9) <= CONNECT_WORST,
        f"the fuse's board takes somebody new {at_share(seconds, 0.5):.0f} s, one in ten over {at_share(seconds, 0.9):.0f}: "
        f"it is meant for ten to twenty, and the pacing below gives it {CONNECT_WORST}",
    )
    check(9 <= at_share(used, 0.5) <= 15, f"the fuse's board takes somebody new {at_share(used, 0.5)} turns, not a dozen or so")
    share = {name: sum(played[name][2]) / len(played[name][2]) for name in PLAYERS}
    check(
        share["careful"] >= 0.65 and share["careless"] <= 0.65 and share["careful"] > share["ordinary"] > share["careless"],
        "the clean job goes to " + ", ".join(f"{100 * part:.0f}% of {name} players" for name, part in share.items())
        + ": care should earn it more often than not, and haste should not",
    )
    return at_share(used, 0.5), at_share(seconds, 0.5), share, levels


def fuse_level_checks(level):
    """The board of `level`: dealt every time, inside its own turns, dark, and played by somebody new in the time a level
    has. Returns its middle seconds and turns."""
    size, remembered, played, spent, tries = fuse_size(level), {}, [], [], 0

    def ways(board, low, high):
        key = (board["entry"], board["exit"])
        if key not in remembered:
            remembered[key] = fuse_ways(board, low, high)
        return remembered[key]

    dealt = set()
    for seed in range(LEVEL_DEALS):
        rng = Rng(seed)
        deal = fuse_deal(rng, dealt, ways, level)
        if not check(deal is not None, f"level {level}, seed {seed}: no board in {FUSE_TRIES} tries"):
            return 0, 0
        check(not flow_of(deal, [0] * len(deal["tiles"]))[3], f"level {level}, seed {seed}: the lamp is lit as dealt")
        check(size["turns"][0] <= deal["fewest"] <= size["turns"][1], f"level {level}, seed {seed}: {deal['fewest']} turns")
        used, seconds = play_fuse(deal, rng, **PLAYERS["ordinary"])
        played.append(seconds)
        spent.append(used)
    low, high, worst = FUSE_SECONDS[level - 1]
    middle, slow = at_share(played, 0.5), at_share(played, 0.9)
    check(
        low <= middle <= high and slow <= worst,
        f"level {level}'s fuse takes somebody new {middle:.0f} s, one in ten over {slow:.0f}: meant for {low} to {high}, "
        f"{worst} at the most",
    )
    return middle, at_share(spent, 0.5)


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
            clear_of_tower(rows, match.group(1), corners)
    meshes_on_tower_checks(rows, centre)


def clear_of_tower(rows, name, corners):
    """Whether the box round `corners` goes into no part of the tower."""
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
        if not check(not into, f"the junction box's {name} goes into the built-in tower's {row['name']}"):
            return False
    return True


# The box out of Blender, and those of its pieces that hang on the tower's face with the Panel on its -X side, as the rows are drawn.
MESHES = os.path.join(HERE, "..", "models", "Puzzle-1.glb")
ON_FACE = ("PZ_Box", "PZ_BoxSigns", "PZ_BoxDoorR", "PZ_BoxPapersR", "PZ_BoxPipeL")


def mesh_triangles():
    """{piece: its triangles in the box's own space}, out of the file the owner imports."""
    with open(MESHES, "rb") as file:
        data = file.read()
    size = struct.unpack("<I", data[12:16])[0]
    doc, binary = json.loads(data[20 : 20 + size]), data[28 + size :]
    text = luau.read(*PIECES_PATH)

    def numbers(index, form, count):
        accessor = doc["accessors"][index]
        start = doc["bufferViews"][accessor["bufferView"]].get("byteOffset", 0) + accessor.get("byteOffset", 0)
        return struct.unpack_from(f"<{accessor['count'] * count}{form}", binary, start)

    out = {}
    for node in doc["nodes"]:
        if node["name"] not in ON_FACE:
            continue
        origin = re.search(rf"^\t{node['name']} = \{{.*?origin = V\(([^)]*)\)", text, re.M | re.S)
        origin = [float(v) for v in origin.group(1).split(",")] if origin else [0.0, 0.0, 0.0]
        shift = [a - b for a, b in zip(node.get("translation", [0, 0, 0]), origin)]
        part = doc["meshes"][node["mesh"]]["primitives"][0]
        flat = numbers(part["attributes"]["POSITION"], "f", 3)
        points = [tuple(flat[i + k] + shift[k] for k in range(3)) for i in range(0, len(flat), 3)]
        kind = {5121: "B", 5123: "H", 5125: "I"}[doc["accessors"][part["indices"]]["componentType"]]
        order = numbers(part["indices"], kind, 1)
        out[node["name"]] = [[points[v] for v in order[i : i + 3]] for i in range(0, len(order), 3)]
    return out


def meshes_on_tower_checks(rows, centre):
    """The same of the box out of Blender, triangle by triangle. A checkout without the models has nothing to measure."""
    if not os.path.exists(MESHES):
        return
    pieces = mesh_triangles()
    for name in ON_FACE:
        if not check(name in pieces, f"models/Puzzle-1.glb has no {name}"):
            continue
        for triangle in pieces[name]:
            if not clear_of_tower(rows, name, [(centre.X - x, centre.Y + y, centre.Z - z) for x, y, z in triangle]):
                break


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
    kinds = PUZZLES["OldPanels"]
    for seed in range(200):
        dealt = deal_panels(len(kinds), Rng(seed))
        check(sorted(dealt) == sorted(kinds), f"seed {seed}: dealPanels({len(kinds)}) gave {dealt}, not every PanelKind once")
        more = deal_panels(len(kinds) + 2, Rng(seed))
        check(more[: len(kinds)] == dealt and more[len(kinds):] == dealt[:2], f"seed {seed}: dealPanels repeats before every kind is out")
        check(deal_panels(0, Rng(seed)) == [] and deal_panels(-3, Rng(seed)) == [], "dealPanels dealt for a count of nothing")
    firsts = {deal_panels(1, Rng(seed))[0] for seed in range(200)}
    check(firsts == set(kinds), f"200 rounds dealt tower 4 only {sorted(firsts)}")
    ladder_deal_checks()


def ladder_deal_checks():
    """The ladder's rounds, for this build's boards and for all of them: no puzzle twice, one of First first and never
    the one before's, both sorts in every one and never two more of one than of the other, and every puzzle turns up at
    every tower but the first."""
    walks, met = set(LADDER["Walks"]), {}
    for boards in ([name for name in ladder_boards()], list(PUZZLES["PanelKinds"])):
        for count in range(1, TOWERS["MaxTowers"] + 1):
            last = None
            for seed in range(600):
                picks = ladder_round(count, Rng(seed * 31 + count), last, boards)
                names = [ladder_name(pick) for pick in picks]
                what = f"seed {seed}, {count} towers: {names}"
                check(len(names) == count and len(set(names)) == count, f"{what}: short, or the same one twice")
                check(names[0] in LADDER["First"] and names[0] != last, f"{what}: begins wrong (the round before: {last})")
                walked = [name in walks for name in names]
                check(abs(2 * sum(walked) - count) <= 1, f"{what}: {sum(walked)} to walk for of {count}")
                check(
                    not any(all(walked[i : i + 3]) for i in range(count - 2)), f"{what}: three to walk for in a row"
                )
                for pick in picks:
                    check((pick["kind"] == "Panel") == (pick["panel"] is not None), f"{what}: a pick of {pick}")
                last = names[0]
                for place, name in enumerate(names):
                    met.setdefault(place, set()).add(name)
                if problems:
                    return
    for place in range(1, TOWERS["MaxTowers"]):
        every = walks | set(PUZZLES["PanelKinds"])
        check(met[place] == every, f"tower {place + 1} is never dealt {sorted(every - met[place])}")
    check(met[0] == set(LADDER["First"]), f"tower 1 is only ever dealt {sorted(met[0])}")
    check([ladder_level(lit) for lit in range(7)] == [1, 2, 3, 4, 5, 5, 5], "levelOf is no longer one more than are lit")


# ── Copy and names ──────────────────────────────────────────────────────────

# Each new line and the arguments the code passes it, in order (d: a number, the tower's unless
# said; s: a name, the spoken code or the spoken order, a boss or a panel's title). "" takes none.
COPY_ARGS = {
    "SayFuse": "d", "SayCode": "d", "SaySwitches": "d", "SayPanel": "d", "SayGotFuse": "", "SayReadCode": "s",
    "SayReadOrder": "s", "SayFuseIn": "", "ClauseFuse": "d", "ClauseConnect": "d", "ClauseCode": "d", "ClauseSwitches": "d",
    "ClausePanel": "d", "StampReady": "d", "StampFuseDropped": "", "StampFuseIn": "", "StampCleanFuse": "ss",
    "ArrowFuse": "", "ArrowConnect": "", "ArrowNote": "", "ArrowTag": "", "PromptNoFuse": "", "PromptFuse": "",
    "PromptConnect": "", "FuseTitle": "", "FuseTouch": "", "FuseMouse": "", "FusePad": "", "FuseMouseBack": "",
    "FusePadBack": "", "FuseBonus": "s", "FuseLabel": "", "LampLabel": "", "PadHeading": "d", "SwitchTitle": "d",
    "PanelTitle": "ds", "BoxNoFuse": "", "BoxLocked": "", "BoxSwitches": "",
    "BoxWiring": "", "BoxConnect": "", "BoxReady": "", "BoxLit": "",
    "ReplyConnected": "", "ReplyClean": "", "ReplyGap": "", "ReplyStepUp": "", "ReplyWait": "", "ReplyLocked": "", "ReplyWrongCode": "",
    "ReplyUnlocked": "", "ReplyWrongOrder": "", "ReplySwitchesSet": "", "ReplyFault": "", "ReplyFixed": "",
    "ReplyDone": "", "ReplyFuseTaken": "", "ReplyPutDown": "", "ReplyNoFuse": "",
    # The ladder's: the fuel, the key, a torn note and the three new boards.
    "SayCodeHalves": "d", "SayFuel": "d", "SayKey": "d", "SayEcho": "d", "SayDial": "d", "SayCrank": "d", "SayGotCan": "",
    "SayPoured": "", "SayKeyOut": "", "SayGotKey": "", "SayReadHalf": "s", "ClauseFuel": "d", "ClauseKey": "d",
    "ClauseEcho": "d", "ClauseDial": "d", "ClauseCrank": "d", "StampCanDropped": "", "StampKeyDropped": "", "ArrowCan": "",
    "ArrowKey": "", "PromptNoCan": "", "PromptCan": "", "PromptNoKey": "", "PromptKey": "", "BoxFuel": "dd", "BoxKey": "",
    "BoxEcho": "", "BoxDial": "", "BoxCrank": "", "ReplyEcho": "", "ReplyDial": "", "ReplyCrank": "", "ReplyCanTaken": "",
    "ReplyHandsFull": "", "ReplyCanDown": "", "ReplyFueled": "", "ReplyKeyTaken": "", "ReplyNoKey": "", "ReplyKeyDown": "",
    # Every other Campaign line that takes an argument, and two the lobby and the finale show bare. A wave
    # (LobbyTowers, SayNoSites, SayNoSitesSignal, Poster*, WaveLabel, FinaleLabel), a count (LobbyTowers' and the
    # posters' towers lit and total, StampToGo's still to go) or the boss's name (SayThreat) where it is not the
    # tower.
    "LobbyTowers": "dd", "LobbyFinale": "", "ClauseTower": "d", "ClauseSignal": "d", "ClauseFinaleSignal": "d",
    "SayUnlock": "d", "SayLit": "d", "SayThreat": "sd", "SayBlown": "d", "SayRelit": "d", "SayAllLitSignal": "d",
    "SayNoSites": "d", "SayNoSitesSignal": "d", "PosterVerdictWin": "dd", "PosterVerdictLoss": "ddd",
    "PosterVerdictFinale": "dd", "PosterVerdictWally": "dd", "PosterVerdictWatched": "dd", "PosterVerdictLossNoTowers": "d",
    "PosterVerdictFinaleSignal": "dd", "PosterReached": "d", "StampLit": "d", "StampToGo": "dd", "StampAllLit": "",
    "StampLost": "d", "ClauseSignalStart": "", "ArrowTower": "d", "WaveLabel": "d", "FinaleLabel": "d",
}


def words_in(table, name):
    """(name, line) for every line of a config table, tables in it included."""
    for key, value in table.items() if isinstance(table, dict) else enumerate(table, 1):
        if isinstance(value, str):
            yield f"{name}.{key}", value
        elif isinstance(value, (dict, list)):
            yield from words_in(value, f"{name}.{key}")


def copy_checks():
    for key, wanted in COPY_ARGS.items():
        text = COPY.get(key)
        if not check(isinstance(text, str), f"Copy.{key} is missing"):
            continue
        found = "".join(re.findall(r"%([ds])", text.replace("%%", "")))
        check(found == wanted, f"Copy.{key} takes %{', %'.join(found) or ' nothing'}, but the code passes {wanted or 'nothing'}: {text!r}")
    # A beacon is Crossroads' own, and nobody in Campaign may be sent to one.
    for table, name in ((COPY, "Copy"), (GUIDE, "Guide"), (NUDGE, "Nudge")):
        for where, text in words_in(table, name):
            check("beacon" not in text.lower(), f'{where} says "beacon" to a Campaign player: {text!r}')


# What there is none of in the Backrooms, whose Campaign is FIND THE WAY OUT.
NOT_IN_THERE = ("beacon", "tower", "mast", "chopper", "helicopter", "road")


def way_out_checks():
    """CampaignConfig.WayOutWords, said in place of Copy, Guide and Nudge on a wayOut map: every name in it is one of
    theirs, takes the same fields in the same order (whoever fills the line in does not know which it got), names
    nothing that is not in there, and is at most six letters longer than the line it stands for or no longer than the
    longest of that line's kind (Say, Stamp, a row of TONIGHT'S JOB), which is what every screen has room for."""

    def kind(where):
        return re.sub(r"\d+", "#", re.sub(r"([A-Z][a-z]+)[A-Z]\w*$", r"\1", where))

    for table, name in ((COPY, "Copy"), (GUIDE, "Guide"), (NUDGE, "Nudge")):
        plain = dict(words_in(table, name))
        most = {}
        for where, line in plain.items():
            most[kind(where)] = max(most.get(kind(where), 0), len(line))
        for where, text in words_in(WAY_OUT[name], name):
            if where.endswith(".picture"):
                continue
            line = plain.get(where)
            if not check(line is not None, f"WayOutWords.{where} stands for no line of CampaignConfig.{name}"):
                continue
            wanted, found = format_fields(line), format_fields(text)
            check(found == wanted, f"WayOutWords.{where} takes {found}, and the line it stands for {wanted}: {text!r}")
            check(len(text) <= max(len(line) + 6, most[kind(where)]), f"WayOutWords.{where} is {len(text) - len(line)} letters longer than {line!r}")
            for word in NOT_IN_THERE:
                check(word not in text.lower(), f'WayOutWords.{where} says "{word}" in the Backrooms: {text!r}')


FORMAT_FIELD = re.compile(r"%[-+ #0]*\d*(?:\.\d+)?[a-zA-Z]")


def format_fields(line):
    """A format string's fields, by letter, in order (%% is no field)."""
    return [field[-1] for field in FORMAT_FIELD.findall(line.replace("%%", ""))]


def scoped(path, header):
    """luau.tight() of the top-level function `header` in the file at `path`, or None when it has none."""
    body = luau.body_of(luau.read(*path), header)
    return luau.tight(body + "\nend") if body is not None else None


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
    for path in (SPOTS_PATH, PROPS_PATH, LOOKS_PATH, THINGS_PATH):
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

# The worst a puzzle takes a slow team, seconds, by kind and level (the design's budgets): what is walked for with the
# walk, from the box back to the box, and a board at the box alone.
_BOARD = (20, 26, 32, 38, 45)
WORST = {
    "Fuse": tuple(35 + worst for _, _, worst in FUSE_SECONDS),
    "Code": (40, 42, 42, 65, 65),
    "Switches": (40, 42, 42, 45, 45),
    "Fuel": (30, 55, 55, 60, 60),  # a slow team fetches two at once, or one after the other alone
    "Key": (45, 48, 50, 55, 60),
    **{board: _BOARD for board in ("WireMatch", "VoltageMatch", "PhaseAlign", "Echo", "Dial", "Crank")},
}
TYPICAL = {"Fuse": 36, "Code": 25, "Switches": 25, "Panel": 12}
SLOW_TEAM = {"speed": 5, "charge": 1.75, "regroup": 30}
ROUTES = {3: 880, 4: 1200, 5: 1500}


def mmss(seconds):
    seconds = int(round(seconds))
    return f"{seconds // 60}:{seconds % 60:02d}"


def worst_deal(count):
    """The slowest `count` towers a round can be dealt: every one ladder_round could make, or the old four sorts with the
    ladder off. Seconds by tower."""
    if not LADDER["Enabled"]:
        return [WORST["WireMatch" if kind_for(n) == "Panel" else kind_for(n)][0] for n in range(1, count + 1)]
    walks, boards = list(LADDER["Walks"]), list(PUZZLES["PanelKinds"])
    best = []

    def go(names, lead):
        nonlocal best
        if len(names) == count:
            seconds = [WORST[name][level] for level, name in enumerate(names)]
            if sum(seconds) > sum(best):
                best = seconds
            return
        # The boards all take as long as each other, so the first that is left stands for them.
        for name in walks + [board for board in boards if board not in names][:1]:
            walk = name in walks
            if name in names or (lead > 0 and walk) or (lead < 0 and not walk):
                continue
            go(names + [name], lead + (1 if walk else -1))

    for first in LADDER["First"]:
        go([first], 1 if first in walks else -1)
    return best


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
        worst = worst_deal(count)
        for index in range(count):
            walk_time = hops[index] / SLOW_TEAM["speed"]
            if index == 0:
                walk_time = max(walk_time - luau.PREP, 0)
            t += walk_time + worst[index] + TOWERS["BaseSeconds"][index] * SLOW_TEAM["charge"] + SLOW_TEAM["regroup"]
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
    # And no longer code or bank is quicker to guess than a shorter one, so this holds for every level.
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
    (CODE_PATH, "function TowerCode.tear(", "code_tear"),
    (CODE_PATH, "function TowerCode.masked(", "code_masked"),
    (CODE_PATH, "function TowerCode.halves(", "code_halves"),
    (ORDER_PATH, "local function rollDate(", "roll_date"),
    (ORDER_PATH, "local function shuffled(", "shuffled"),
    (ORDER_PATH, "local function inPlace(", "in_place"),
    (ORDER_PATH, "function TowerOrder.generate(", "order_generate"),
    (ORDER_PATH, "function TowerOrder.order(", "order_order"),
    (ORDER_PATH, "function TowerOrder.answer(", "order_answer"),
    (ORDER_PATH, "function TowerOrder.colours(", "order_colours"),
    (ORDER_PATH, "function TowerOrder.spoken(", "order_spoken"),
    (ORDER_PATH, "function TowerOrder.surfaces(", "order_surfaces"),
    (FLOW_PATH, "function WireFlow.turned(", "flow_turned"),
    (FLOW_PATH, "function WireFlow.has(", "flow_has"),
    (FLOW_PATH, "function WireFlow.beside(", "flow_beside"),
    (FLOW_PATH, "function WireFlow.gates(", "flow_gates"),
    (FLOW_PATH, "function WireFlow.flow(", "flow_of"),
    (FUSE_PATH, "function TowerFuse.ways(", "fuse_ways"),
    (FUSE_PATH, "local function sideTo(", "fuse_side_to"),
    (FUSE_PATH, "local function otherSide(", "fuse_other_side"),
    (FUSE_PATH, "local function turnsTo(", "fuse_turns_to"),
    (FUSE_PATH, "function TowerFuse.fewest(", "fuse_fewest"),
    (FUSE_PATH, "function TowerFuse.size(", "fuse_size"),
    (FUSE_PATH, "local function lay(", "fuse_lay"),
    (FUSE_PATH, "function TowerFuse.key(", "fuse_key"),
    (FUSE_PATH, "function TowerFuse.deal(", "fuse_deal"),
    (FUSE_PATH, "function TowerFuse.read(", "fuse_read"),
    (FUSE_PATH, "function TowerFuse.check(", "fuse_check"),
    (DEAL_PATH, "local function shuffled(", "ladder_shuffled"),
    (DEAL_PATH, "local function take(", "ladder_take"),
    (DEAL_PATH, "function TowerPuzzleDeal.boards(", "ladder_boards"),
    (DEAL_PATH, "function TowerPuzzleDeal.pick(", "ladder_pick"),
    (DEAL_PATH, "function TowerPuzzleDeal.round(", "ladder_round"),
    (DEAL_PATH, "function TowerPuzzleDeal.levelOf(", "ladder_level"),
    (DEAL_PATH, "function TowerPuzzleDeal.at(", "ladder_at"),
    (DEAL_PATH, "function TowerPuzzleDeal.nameOf(", "ladder_name"),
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
PUZZLES_PATH = ("src", "server", "Round", "Campaign", "TowerPuzzles.lua")
KIT_PATH = ("src", "server", "Round", "Campaign", "TowerPuzzleKit.lua")
CARRY_PATH = ("src", "server", "Round", "Campaign", "TowerPuzzleCarry.lua")
KEEPER_PATH = ("src", "server", "Round", "Campaign", "TowerPuzzleKeeper.lua")
SURVIVOR_PATH = ("src", "server", "Survivors", "SurvivorService.lua")
HORDE_PATH = ("src", "server", "Infected", "InfectedService.lua")
PROMPT_PATH = ("src", "client", "UI", "PromptController.lua")
VAULT_UI_PATH = ("src", "client", "UI", "VaultController.lua")
GENERATOR_UI_PATH = ("src", "client", "UI", "GeneratorController.lua")
CLIENT_INIT_PATH = ("src", "client", "init.client.lua")
REMOTES_PATH = ("src", "shared", "Net", "Remotes.lua")
TOWER_UI_PATH = ("src", "client", "UI", "TowerPuzzleController.lua")
FUSE_UI_PATH = ("src", "client", "UI", "FuseBoard.lua")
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
        KIT_PATH,
        "function TowerPuzzleKit.notice(",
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
    *(
        (
            path,
            None,
            r"TowerPuzzleResult:FireClient|FireAllClients|Notice:FireClient.*Notice:FireClient",
            "what is carried, the one with the key or the kit answers a client on its own: only sendResult and notice "
            "are held to carry no answer",
            False,
        )
        for path in (KIT_PATH, CARRY_PATH, KEEPER_PATH)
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
        r'if not row\.live then local load = row\.of if act == "take" and load and load\.carrier and '
        r"load\.carrier ~= player then local taken = Carry\.takenLine\(load\) "
        r"sendResult\(player, act, index, false, taken\) notice\(player, taken\) end return end",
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
        CARRY_PATH,
        "function TowerPuzzleCarry.take(",
        r'^function TowerPuzzleCarry\.take\((?:(?!\bif refused then\b).)*if load\.carrier or load\.spent or '
        r'load\.thing ~= thing then wordsOf\(load, "taken"\) elseif player:GetAttribute\(PA\.CarryingFuse\) ~= nil '
        r"then COPY\.ReplyHandsFull else nil if refused then answer\(false, refused\) notice\(player, refused\) return "
        r"end (?:(?!\banswer\().)*load\.carrier = player ",
        "take no longer turns down whoever is second, or has their hands full, before the state flips: two could carry "
        "the same thing, or one of them two",
    ),
    (
        CARRY_PATH,
        "function TowerPuzzleCarry.take(",
        r'load\.carrier = player (?:(?!\banswer\().)*restep\(puzzle\) setAttribute\(player, PA\.CarryingWhat, '
        r"load\.what\) setAttribute\(player, PA\.CarryingFuse, tower\.index\)",
        "take no longer sets FL_CarryingFuse to the tower's index: PromptController offers FIT, and letGo and the "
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
        r"Kit\.hideAll\(puzzle\) letGoAll\(tower, puzzle\) Keeper\.stop\(puzzle\) freeHands\(tower, puzzle\)",
        "a solve no longer untags every prop, stops the junction box's plate taking aim, hides the circle and lets "
        "the carrier go: with no Finale Beacon (F8) the last tower's plate would swallow the POWER ON ray at its Panel",
    ),
    (
        PUZZLES_PATH,
        "function TowerPuzzles.abandon(",
        r"retireAll\(puzzle\) local plate = plateOf\(puzzle\) if plate then plate\.CanQuery = false end "
        r"Kit\.hideAll\(puzzle\) letGoAll\(tower, puzzle\) Keeper\.stop\(puzzle\) freeHands\(tower, puzzle\)",
        "TowerPuzzles.abandon no longer untags every prop, stops the plate taking aim, hides the circle and lets the "
        "carrier go: a puzzle given up on would leave its props pressable and the fuse on a hip",
    ),
    (
        PUZZLES_PATH,
        "function TowerPuzzles.reset(",
        r"for _, tower in ctx\.towers do local puzzle = tower\.puzzle if puzzle then tower\.puzzle = nil "
        r"takeDown\(tower, puzzle\) releasePads\(puzzle\) pcall\(dropNotes, tower\) end end",
        "TowerPuzzles.reset no longer takes each tower's puzzle off it, lets its carrier go, destroys its props and "
        "releases the item pads its plan holds: props, a cartridge or held pads would outlive the round into Classic "
        "and Versus (ItemPlacer's reservations outlive clearPlaced)",
    ),
    (
        PUZZLES_PATH,
        "local function takeDown(",
        r"pcall\(Keeper\.stop, puzzle\) pcall\(letGoAll, tower, puzzle\) pcall\(freeHands, tower, puzzle\) "
        r"forgetAll\(puzzle\) pcall\(function\(\) puzzle\.props:destroy\(\) end\) end$",
        "takeDown no longer lets the one with the key and every carrier go before the props are destroyed, each in its own "
        "pcall: a mark, a can on a hip or a tag would outlive the puzzle",
    ),
    (
        PUZZLES_PATH,
        "local function releasePads(",
        r"for _, plan in puzzle\.more do releasePlan\(plan\) end releasePlan\(puzzle\.plan\) end$",
        "releasePads no longer gives back the item pads of every plan the puzzle has, the second and third can's too",
    ),
    (
        PUZZLES_PATH,
        "local function releasePlan(",
        r"for _, pad in pads do pcall\(placer\.releasePad, placer, pad\) end",
        "releasePlan no longer gives back every pad its plan holds: they would get no item in any mode until another map loads",
    ),
    (
        PUZZLES_PATH,
        "function TowerPuzzles.reset(",
        r"Kit\.reset\(\) for _, player in Players:GetPlayers\(\) do "
        r"for _, name in \{PA\.CarryingFuse, PA\.CarryingWhat, PA\.ConnectingFuse\} do "
        r"if player:GetAttribute\(name\) ~= nil then player:SetAttribute\(name, nil\) end end end "
        r"table\.clear\(throttle\)",
        "TowerPuzzles.reset no longer untags and forgets every row, clears the carrying attributes on every player and empties "
        "the throttle: a tag, an attribute or a throttle row would outlive the round into Classic and Versus",
    ),
    (
        KIT_PATH,
        "function TowerPuzzleKit.reset(",
        r"for instance, row in lookup do pcall\(CollectionService\.RemoveTag, CollectionService, instance, row\.tag\) "
        r"end table\.clear\(lookup\) end$",
        "TowerPuzzleKit.reset no longer untags every prop it knows and forgets it",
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
        CARRY_PATH,
        "local function stepCarried(",
        r"local from = load\.idleFrom if from and flat\(position - from\)\.Magnitude <= PUZZLES\.FuseIdleMove then",
        "stepCarried measures the carrier's idle drift with its height in again: a hop on the spot would restart the "
        "AFK put-down, and an anti-idle key would hold the fuse all round",
    ),
    (
        CARRY_PATH,
        "local function stepCarried(",
        r"local at = position local floor = ModelKit\.groundBelow\(position, \{\}, GROUND_PROBE, \{tower\.model\}\) "
        r"if not floor or floor\.Y > position\.Y then at = position - Vector3\.yAxis \* PROBE_RISE end "
        r'drop\(tower, puzzle, load, at\) notice\(carrier, wordsOf\(load, "down"\)\)',
        "stepCarried's idle put-down no longer looks again from the root's own height when the probe from over the "
        "root finds no floor under it: a hopper's fuse can land on an awning over their head, or go home from a "
        "Roof sheet while they are told YOU PUT THE FUSE DOWN",
    ),
    (
        CARRY_PATH,
        "local function stepLying(",
        r"if missing or \(not load\.atHome and load\.onGround >= PUZZLES\.FuseReturnSeconds - EPSILON\) then "
        r"if not sendHome\(tower, puzzle, load\) then error\(",
        "stepLying no longer throws when what is carried cannot be put back, or no longer puts it back when it is missing: "
        "the tower would stay sealed for good",
    ),
    (
        CARRY_PATH,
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
        "local function planFor(",
        r'if kind ~= "Panel" and plan\.tier ~= "Marker" then local (\w+) = guarded\("besideBox", besideBox, tower, '
        r'plan\) if typeof\(\1\) == "Vector3" then guarded\("TowerPuzzleSpots\.reserve", TowerPuzzleSpots\.reserve, '
        r"ctx, plan, \1\)",
        "TowerPuzzles' planFor no longer reserves the item pads beside the junction box (besideBox) for a tower whose "
        "thing may go there: a restock could stock an item where the case or the paper then stands",
    ),
    (
        PUZZLES_PATH,
        "local function build(",
        r'if tier == "Spare" then guarded\("TowerPuzzleSpots\.reserve", TowerPuzzleSpots\.reserve, ctx, own, '
        r"spot\) end",
        "build no longer reserves a spare's item pads when the unlock falls back to it: the next restock could stock "
        "an item under the case or the paper",
    ),
    (
        PUZZLES_PATH,
        "local function build(",
        r'plate\.CanQuery = true register\(plate, tower, puzzle, "plate", Attributes\.TowerPanelTag, nil\)',
        "build no longer makes the junction box's plate take aim as it tags it: a player could not aim FIT, a code, "
        "OPEN or an answer at the box",
    ),
    # The wires behind the fuse: TowerPuzzles' step Connect
    (
        PUZZLES_PATH,
        "local function onFit(",
        r'^local function onFit\([^)]*\) if puzzle\.step == "Connect" then handBoard\(tower, puzzle, player, "fit"\) '
        r'return end local load = Carry\.of\(puzzle, player\) local key = puzzle\.kind == "Key" if not load then '
        r'(?:(?!\bend end\b).)*return end if key or not puzzle\.deal then (?:(?!\breturn end\b).)*'
        r'Carry\.spend\(tower, puzzle, load\) solvePuzzle\(tower, puzzle, player, "fit", [^)]*\) return end '
        r'Carry\.spend\(tower, puzzle, load\) puzzle\.step = "Connect" puzzle\.connecting = 0 '
        r'handBoard\(tower, puzzle, player, "fit"\)',
        "onFit no longer takes the fuse off its carrier for good and hands them the wires at once, or no longer counts a "
        "fuse with no board to connect as solved by being fitted: tower 1 could stay sealed",
    ),
    (
        PUZZLES_PATH,
        "local function handBoard(",
        r"\bfewest\b|challenge = (?:puzzle\.deal|board)\b",
        "handBoard hands the whole deal to a screen: only what is drawn goes, never the fewest turns",
        False,
    ),
    (
        PUZZLES_PATH,
        "local function onConnect(",
        r"local lit = keepTurns\(puzzle, sent\) if lit then local ok, answer = pcall\(TowerFuse\.check, puzzle\.deal, "
        r"puzzle\.turns\) (?:(?!\blit =).)*lit = not ok or answer == true end if not lit then fault\(puzzle\)",
        "onConnect no longer has TowerFuse.check judge the turns against the board dealt here, or no longer counts a check "
        "that throws as lit: a screen could say its own lamp is lit, or a fault could seal the tower",
    ),
    (
        PUZZLES_PATH,
        "local function onConnect(",
        r"puzzle\.clean = puzzle\.used <= puzzle\.deal\.budget solvePuzzle\(",
        "the clean job is no longer the server's own count of the turns against the deal's budget",
    ),
    (
        PUZZLES_PATH,
        "function TowerPuzzles.onAct(",
        r"if row\.role ~= fit\.role or not fit\.kinds\[puzzle\.kind\] then return end (?:(?!atMachine\().)*"
        r'if act == "leave" then onLeave\(tower, puzzle, player, payload\.answer\) return end if not atMachine\(',
        "a board closed on somebody's screen is no longer heard ahead of the reach and the feet: going down or walking off "
        "would lose the turns they had made",
    ),
    (
        PUZZLES_PATH,
        "function TowerPuzzles.step(",
        r'puzzle\.clock \+= dt if puzzle\.step == "Connect" then if stepConnect\(tower, puzzle, dt\) then '
        r'TowerPuzzles\.abandon\(ctx, tower\) '
        r'readyBox\(puzzle\) return "Solved" end (?:(?!\belseif\b).)*elseif puzzle\.step == "Hunt" then '
        r"Keeper\.step\(tower, puzzle, dt\) elseif boardStuck\(puzzle\) then TowerPuzzles\.abandon\(ctx, tower\) "
        r'readyBox\(puzzle\) return "Solved" else Carry\.step\(tower, puzzle, dt\) end',
        "TowerPuzzles.step no longer minds a fitted fuse ahead of a lying one (it would be sent home out of its box), or no "
        "longer lets one through that nobody has connected, or a board nobody has got done",
    ),
    # The ladder: the key and who has it, the pouring, the level
    (
        PUZZLES_PATH,
        "function TowerPuzzles.arm(",
        r"if LADDER\.Enabled then local lit = 0 for _, other in ctx\.towers do lit \+= if other\.everLit then 1 else 0 end "
        r"puzzle\.level = if test\.name and test\.level then test\.level else Deal\.levelOf\(lit\) end "
        r"local ok, built, why = pcall\(build, ctx, tower, puzzle\)",
        "arm no longer goes by how many towers were ever lit, with the ladder on and only then: a tower that went out and is "
        "lit again would count twice, or the ladder's switch would not turn it off",
    ),
    (
        PUZZLES_PATH,
        "local function onKeyOut(",
        r'puzzle\.step ~= "Hunt" then return end hideSearch\(puzzle, puzzle\) puzzle\.step = "Find" '
        r"local floor = Carry\.fall\(tower, puzzle, load, position\)",
        "onKeyOut no longer ends the hunt before it lays the key: one that could not be laid would leave the tower sealed "
        "with nobody to kill",
    ),
    (
        KEEPER_PATH,
        "function TowerPuzzleKeeper.step(",
        r"if not infected:isTracked\(model\) or not root or not model\.Parent then uncrown\(puzzle\) "
        r"keeper\.lost \+= 1 if keeper\.lost > PUZZLES\.KeyReturns then keyOut\(puzzle, nil, nil\) end return end "
        r"keeper\.age \+= dt if keeper\.age >= PUZZLES\.KeyAway then if keeper\.fetched then keyOut\(puzzle, nil, nil\) return end",
        "the one with the key can be lost: gone without being killed another must have it, and after KeyReturns of those, or "
        "twice KeyAway, it must lie in the circle",
    ),
    (
        KEEPER_PATH,
        "function TowerPuzzleKeeper.start(",
        r"infected\.died:connect\(function\(model: Model, _kind: string, context: any\) local keeper = puzzle\.keeper "
        r"if not keeper or keeper\.model ~= model then return end ",
        "the key no longer falls by InfectedService.died, which every way there is of dying ends in",
    ),
    (
        HORDE_PATH,
        "function InfectedService:_trackMaroon(",
        r"if record\.priority or record\.dead or record\.dormant or record\.kept then return false end",
        "the horde's tidying takes the one with the key off the board while the team is busy elsewhere",
    ),
    (
        KEEPER_PATH,
        "local function uncrown(",
        r"infected:release\(model\)",
        "one who has the key no longer is never given back to the horde's tidying, and can hold up a wave from where nobody gets to him",
    ),
    (
        KEEPER_PATH,
        "local function herd(",
        r"math\.min\(wanted - with, wanted \* GUARD_TIMES - keeper\.guards\) if more > 0 and",
        "the one with the key calls for more of the horde without end",
    ),
    (
        PUZZLES_PATH,
        "function TowerPuzzles.canPour(",
        r'row\.role ~= "plate" or not row\.live then return false end local tower, puzzle = row\.tower, row\.puzzle return '
        r'tower\.puzzle == puzzle and tower\.state == "Sealed" and not puzzle\.solved and puzzle\.kind == "Fuel" and '
        r"Carry\.of\(puzzle, player\) ~= nil end$",
        "canPour no longer asks for a Sealed tower that wants fuel and a can in that very player's hands",
    ),
    (
        PUZZLES_PATH,
        "function TowerPuzzles.onPoured(",
        r"if not TowerPuzzles\.canPour\(ctx, player, target\) then return end .*Carry\.spend\(.*"
        r"puzzle\.have = \(puzzle\.have or 0\) \+ 1 .*if puzzle\.have >= \(puzzle\.want or 1\) then",
        "onPoured no longer takes the can off its carrier before it counts it: one can could be poured in twice",
    ),
    (
        SURVIVOR_PATH,
        "function SurvivorService:_stepInteraction(",
        r"interaction\.kind == INTERACT\.Pour and not Registry\.find\(\"CampaignService\"\)"
        r":canPour\(record\.player, target\)",
        "a hold on a can goes on after the can has left their hands, or after somebody else's was the last it wanted",
    ),
    (
        SERVICE_PATH,
        "local function stepTowers(",
        r'elseif event == "Fitted" then refreshObjective\(\)',
        "stepTowers no longer says the objective again once the fuse is in: the line would go on asking for a fuse",
    ),
    (
        SERVICE_PATH,
        "local function payCleanJob(",
        r"Attributes\.Player\.LeftMatch\) ~= true and \(not asked or tookPart\) then "
        r'serviceCall\("EconomyService", "award", player, EconomyConfig\.CleanFuseBonus\)',
        "the clean job's cash no longer goes by the round bonus' own rule (EconomyService): somebody reading the menu could "
        "be paid for a round they are not in",
    ),
    # TowerPuzzleSpots and TowerPuzzleProps (the fix round)
    (
        SPOTS_PATH,
        "function TowerPuzzleSpots.plan(",
        r"local pads: \{BasePart\} = \{\} local ok, plan = pcall\(planInto, ctx, tower, kind, taken, random, pads, more\) "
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
        "function TowerPuzzleProps.load(",
        r'local hit = piece\("Hit", (?:(?!\blocal\b).)*hit\.CanQuery = true hit\.Parent = model '
        r"(?:(?!hit\.CanQuery).)*model\.PrimaryPart = hit return finish\(",
        "TowerPuzzleProps.load's hit box is no longer queryable and the model's PrimaryPart: TAKE could not be aimed "
        "at what lies there, or the server would measure the reach from somewhere else, and the tower stays Sealed",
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
        r'local target = state\.target if not target or state\.verb == "POUR" then return false end '
        r"for _, tag in TOWER_TAGS do if "
        r"CollectionService:HasTag\(target, tag\) then callController\(\"TowerPuzzleController\", \"press\", "
        r"target\) return true end end if state\.verb == \"KEYPAD\" then",
        "handlePuzzlePress no longer tests the tower tags first, before KEYPAD: a tower's READ would go to "
        "CollectClue and its TAKE to the stockpile (POUR alone is no press: it is the server's hold, like a revive)",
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
        r'local where = CampaignGuide\.atBox\("Fuse", index\) return node, NEEDS, CampaignConfig\.Copy\.PromptNoFuse, '
        r'false, COLOR\.AccentBright, where end return node, "FIT", ',
        "the junction box offers FIT to somebody not carrying that tower's fuse (a press the server refuses with "
        "YOU'RE NOT CARRYING THE FUSE, and on a phone a dead USE button), or no longer tells them what it needs",
    ),
    (
        PROMPT_PATH,
        "local function classifyInstance(",
        r'if kind == "Fuse" and node:GetAttribute\(TA\.PuzzleStep\) == "Connect" then return node, "CONNECT", '
        r'(?:(?!\bend\b).)*end if kind == "Fuse" then if tonumber\(',
        "the junction box no longer offers CONNECT to anybody once the fuse is in it, ahead of FIT for its carrier: nobody "
        "could take the wires up again after the one who fitted it was called away",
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
        GENERATOR_UI_PATH,
        None,
        r"local BUILDERS = \{(?:(?!\}).)*\[\"TowerFuse\"\] = buildTowerFuse",
        "GeneratorController's BUILDERS no longer draws the literal \"TowerFuse\" board",
    ),
    (
        GENERATOR_UI_PATH,
        "function GeneratorController:close(",
        r"if fuse and spec and spec\.leave and state\.pendingAt ~= math\.huge then "
        r"spec\.leave\(FuseBoard\.answer\(state\.challenge\)\) end state\.open = false",
        "closing the fuse's board no longer hands its turns back to the box: what was turned would be lost, and its player "
        "would go on connecting it on everybody's card",
    ),
    (
        FUSE_UI_PATH,
        None,
        r"\bWireFlow\.flow\(board, board\.turns\)",
        "FuseBoard no longer runs its current by WireFlow, the rule the server judges by: a lamp could light on a screen "
        "that the server calls dark",
    ),
    (
        GENERATOR_PATH,
        None,
        r"GeneratorConfig\.Kind = table\.freeze\(\{(?:(?!\}\)).)*TowerFuse",
        "GeneratorConfig.Kind has a TowerFuse: Pack could deal light tower 1's wires to a generator",
        False,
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
        r'(?:(?!\bact\().)*kind == "Key" then state\.asked = target act\(target, "fit"\)'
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
        r'elseif verb == "open" or verb == "fit" then local target = state\.asked state\.asked = nil local index = '
        r"math\.floor\(tonumber\(payload\.index\) or 0\) if ok and target and payload\.kind ~= nil and "
        r"towerOf\(target\) == index then openBoard\(target, payload\)",
        "TowerPuzzleController opens a board for an OPEN or a FIT answer without checking that it carries a board and is "
        "for the box it asked",
    ),
    (
        TOWER_UI_PATH,
        "function TowerPuzzleController:press(",
        r'if kind == "Fuse" and target:GetAttribute\(TA\.PuzzleStep\) ~= "Connect" then state\.asked = target '
        r'act\(target, "fit"\)',
        "a press on a fitted fuse's box goes up as FIT again, or its answer is not waited for: the wires would not open",
    ),
    (
        TOWER_UI_PATH,
        "local function openFuse(",
        r'if up ~= true then act\(target, "leave"\) end end$',
        "a fuse's board that cannot come up is no longer handed straight back: its player would be connecting it, to "
        "everybody else, for good",
    ),
    # CampaignGuide: what the card, the sign and the boards all say of a tower's puzzle
    (
        GUIDE_UI_PATH,
        "local function sealed(",
        r'local box: any = propOf\(Attributes\.TowerPanelTag, index\) or model if doing == "Done" then '
        r'return toTower\(make\("ring\.stand", ',
        "sealed no longer reads step Done ahead of every kind's own steps: for the tick between a solve and the tower "
        "going Dark the guide sends the team back to fix it",
    ),
    (
        GUIDE_UI_PATH,
        "local function sealed(",
        r'end return toBox\("tower\.fix", string\.format\(GUIDE\.TowerFix, index\), GUIDE\.BoxAny, '
        r"GUIDE\.MarkFixHere, box\) end$",
        "sealed no longer ends in FIX LIGHT TOWER n for a step it has no words for: the card, the sign and the outline "
        "would all go blank on it",
    ),
    (
        GUIDE_UI_PATH,
        "local function nameOf(",
        r"if \(utf8\.len\(name\) or 0\) > GUIDE\.NameChars then name = string\.sub\(name, 1, "
        r'\(utf8\.offset\(name, GUIDE\.NameChars\) or 1\) - 1\) \.\. "…" end return name',
        "nameOf no longer cuts a long name to Guide.NameChars, the longest touch_hud.py lays the card out with",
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
        r"inset \+= title\.Position\.X\.Offset - LAYOUT\.PanelPadding refits\[title\] = function\(\) "
        r"Widgets\.fitTitle\(title, text, width, clearButton\) end "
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
        r"title\.Position = UDim2\.fromOffset\(math\.ceil\(x\), 0\) if refits\[title\] then refits\[title\]\(\) end",
        "Widgets.panel no longer fits a title again when it moves it clear of Roblox's own buttons: on a phone "
        "GENERATOR 4 · BREAKER PANEL would run into CLOSE",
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
        r'state\.mode == "document"\) if state\.mode == "keypad" then drawKeys\(w, h\)',
        "applyPanelSize no longer refits the heading, as show does, when it resizes the keypad or the reader, or "
        "no longer lays the keypad's keys out for the new size",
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
    """Every file under src that reads CampaignConfig.Copy or CampaignConfig.Guide, by that name or a local alias
    (COPY, CAMPAIGN_COPY, copy, GUIDE): every key it names is there, and every string.format of a line passes as many
    arguments as the line has fields, since one short throws where the line is built; and in a line with a %s and a
    %d, the tower's index goes in its %d (swapped, the %d gets text and throws). Returns how many calls it read."""
    return calls_to("Copy", COPY) + calls_to("Guide", GUIDE)


def calls_to(table, words):
    calls = 0
    for folder, dirs, names in os.walk(os.path.join(luau.ROOT, "src")):
        dirs.sort()
        for name in sorted(names):
            if not name.endswith(".lua"):
                continue
            path = os.path.join(folder, name)
            with open(path, encoding="utf-8") as handle:
                text = handle.read()
            if f"CampaignConfig.{table}" not in text:
                continue
            code = luau.code_of(text)
            aliases = [re.escape(alias) for alias in re.findall(rf"\blocal (\w+) = CampaignConfig\.{table}\b(?!\.)", code)]
            ref = re.compile(r"(?<![\w.])(?:" + "|".join([rf"CampaignConfig\.{table}"] + aliases) + r")\.([A-Z]\w*)")
            where = os.path.relpath(path, luau.ROOT).replace(os.sep, "/")
            for key in sorted(set(ref.findall(code)) - set(words)):
                check(False, f"{where} names {table}.{key}, which CampaignConfig.{table} does not have: it reads nil there")
            for match in re.finditer(r"\bstring\.format\(", code):
                args = call_args(code, match.end() - 1)
                keys = ref.findall(args[0]) if args else []
                if not keys:
                    continue
                calls += 1
                given = args[1:]
                call = f"string.format({', '.join(args)})"
                for key in keys:
                    line = words.get(key)
                    if not isinstance(line, str):
                        continue  # named above as a key it does not have
                    fields = format_fields(line)
                    check(
                        len(given) == len(fields),
                        f"{where}: {call} passes {len(given)} argument(s) to {table}.{key}, which takes {len(fields)} "
                        f"({line!r}): one short throws where the line is built, one over is a field the line lost",
                    )
                    if "s" in fields and "d" in fields and len(given) == len(fields):
                        for field, arg in zip(fields, given):
                            check(
                                (TOWER_ARG.fullmatch(arg) is not None) == (field == "d"),
                                f"{where}: {call} puts {arg} in {table}.{key}'s %{field} ({line!r}): its %d takes the "
                                "tower's index (TOWER_ARG) and its %s the text, or the %d gets text and "
                                "the line throws where it is built",
                            )
    return calls


def contract_checks():
    """What the server and the guide share by name: FL_TowerPuzzleStep's words, the beats the card stamps, and
    every Copy and Guide call (copy_call_checks). Returns how many of those it read."""
    # TowerPuzzles writes them, and what is carried has two of its own (TowerPuzzleCarry's restep).
    puzzles = luau.code_of(luau.read(*PUZZLES_PATH)) + luau.code_of(luau.read(*CARRY_PATH))

    def steps_in(name):
        found = re.search(rf"\blocal {name} = table\.freeze\(\{{([^{{}}]*)\}}\)", puzzles)
        if not found:
            raise ConfigError(f"TowerPuzzles has no {name} table")
        return dict(re.findall(r'\b(\w+) = "(\w+)"', found.group(1)))

    # The steps: TowerPuzzles writes them (FIRST_STEP, READ_STEP, every `step = "..."`); the guide's `sealed` reads
    # them. Not read: what publishPuzzle never publishes (Idle), and the steps of a kind whose branch asks no step
    # (Panel's Open: every panel step but Done says FIX THE WIRES).
    first, read = steps_in("FIRST_STEP"), steps_in("READ_STEP")
    written = set(first.values()) | set(read.values()) | set(re.findall(r'\bstep = "(\w+)"', puzzles))
    words = " ".join(
        scoped(GUIDE_UI_PATH, f"local function {name}(") or "" for name in ("sealed", "fuel", "key")
    )
    tested = set(re.findall(r'\bdoing == "(\w+)"', words))
    publish = scoped(KIT_PATH, "function TowerPuzzleKit.publishPuzzle(") or ""
    unpublished = set(re.findall(r'\bpuzzle\.step == "(\w+)"', publish))
    kind_only = set(re.findall(r'\bkind == "(\w+)" then', words))
    by_kind = {first[kind] for kind in kind_only if kind in first} | {read[kind] for kind in kind_only if kind in read}
    for step in sorted(tested - written):
        check(
            False,
            f"CampaignGuide tests FL_TowerPuzzleStep {step!r}, which TowerPuzzles never writes (it writes "
            f"{', '.join(sorted(written))}): that sentence can never show",
        )
    for step in sorted(written - unpublished - by_kind - tested):
        check(
            False,
            f"TowerPuzzles writes FL_TowerPuzzleStep {step!r}, which the guide has no words for: a tower on that step "
            "reads FIX LIGHT TOWER n",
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
        check("Carry.setBeat(hooks.beat)" in puzzles, "TowerPuzzles.setHooks no longer hands the beat on to what is carried")
        sent |= set(re.findall(r'\bpcall\((?:hooks\.)?beat, "(\w+)"', puzzles))
    heard = set(re.findall(r'\bkind == "(\w+)"', scoped(CARD_UI_PATH, "local function onBeat(") or ""))
    for kind in sorted(heard - sent):
        check(
            False,
            f"CampaignController stamps the {kind} beat, which neither CampaignService, Finale nor TowerPuzzles "
            "(through the beat setHooks hands it) sends: that stamp never shows",
        )
    for kind in ("TowerReady", "FuseDropped", "FuseIn", "CleanFuse"):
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
    margins, brute, calls, fuse = [], (0, 0, 0), 0, None
    try:
        config_checks()
        template_checks()
        deal_checks()
        fuse = fuse_checks()
        placement_checks()
        junction_checks()
        search_checks()
        copy_checks()
        way_out_checks()
        name_checks()
        margins = pacing_checks()
        brute = brute_force_checks()
        pin_checks()
        lead_checks()
        calls = contract_checks()
        check(calls >= 40, f"the Copy and Guide scan read only {calls} string.format calls; its patterns stopped matching")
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
        f"campaign puzzles: the ladder is {'on' if LADDER['Enabled'] else 'off'}: rounds of {', '.join(LADDER['Walks'])} and "
        f"{', '.join(ladder_boards())} dealt with none twice and both sorts in each; "
        "codes and switch orders read back from 5,000 rolls each; "
        f"{FUSE_DEALS:,} fuse boards can be finished, dark as dealt and no two alike, and take somebody new about "
        f"{fuse[0]} turns and {fuse[1]:.0f} s (the clean job: "
        + ", ".join(f"{100 * part:.0f}% of {name} players" for name, part in fuse[2].items())
        + "), and up the ladder " + ", ".join(f"{seconds:.0f} s ({turns} turns)" for seconds, turns in fuse[3]) + "; "
        f"spots in the band, reachable and clear on {len(SCENARIOS)} synthetic worlds within RayBudget "
        f"{PUZZLES['RayBudget']}; the junction box lands on the housing; "
        f"a slow team with the worst puzzles lights its last tower at {pace}; one player guessing takes "
        f"{brute[0]:.0f} s for a code and {brute[1]:.0f} s for the switches (a squad of four taking turns, about "
        f"{brute[2]:.0f} s for the switches, as the design accepts); {len(LUAU_PORTED) + len(LEAD_PORTED)} ports "
        f"pinned; {len(LEAD_GUARDS)} wiring guards hold; the step words and beats agree, and {calls} Copy and "
        "Guide calls match their lines"
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
