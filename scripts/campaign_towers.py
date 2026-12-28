#!/usr/bin/env python3
"""
campaign_towers: Campaign's light towers, checked against the real config.

    python3 -I scripts/campaign_towers.py          the checks (check.sh runs this)
    python3 -I scripts/campaign_towers.py --pins   print the Luau each port is held to

It ports the pure half of the light towers function for function and runs the
port against CampaignConfig as it is written, so what it checks is the rule
the round plays:

  * Campaign/Towers.lua: step (capture, contest, kindle, the halfway call,
    lit, knock, overrun, blown, relight), workSeconds, hostiles, outCount,
    pressure and skyShift, with CampaignConfig.perRoster and crewRate under
    them. Capture takes BaseSeconds x crewRate(min(roster, 4)) /
    crewRate(min(workers, 4)) for every roster and crew from 1 to 8, to the
    tick; the ring blocks at ContestBase + workers; progress never decays; a
    knock blows at KnockSeconds and starts again when the boss leaves; an
    overrun blows at OverrunSeconds only with nobody holding the ring; a
    relight is RelightFactor of the work with no halfway call (and the flag
    that keeps its cache from dropping again); the dark spreads to DarkCap and
    no further.
  * Campaign/Sites.lua: pick (and targets and its helpers) on synthetic
    routes: towers in route order, tower 1 a short walk from the spawn, every
    pair MinSpacing apart, no hop past MaxHop, NoFlowTargets on a map with no
    route, fewer good spots giving fewer towers, an author's numbered markers
    before the unnumbered ones, a spot with something over its lamps used
    only when no clear one fits and a footprint that failed only after that,
    and the jitter seeded by the Random it is handed.
  * the three new reads Campaign added to shared services, each ported and
    run too: InfectedService:countNear (no corpse, no sleeper, no Witch),
    LevelService:getPointAtFlow, and StatsService:credit's allow-list, with
    StatsService's blank() held to its twenty counters, `lights` not one of
    them, so nothing about a light tower is ever sent in Classic or Versus.

A port vouches only for the code it was ported from, so each ported function
is also held to the exact Luau the port was written from (comments and line
wrapping aside; see campaign_ladder.tight and LUAU_PORTED): change one without
the other and this fails, naming the function and where the two part.

Then the guards. CampaignService gives the neutral answer outside a Campaign
round from every public read (no clause, no respawn spot, (1, 1), "",
nothing lit, nothing refused, no verdict), its tick does nothing outside one,
its teardown touches nothing a Campaign prep did not arm, a heavy event is
refused only while a tower is being lit (the target until it lights, a relight
while it is worked), the arrow is healed only when the screen has none,
Towers.build takes a half-built tower down before it rethrows, and the first
lighting alone credits the workers and drops the cache. And the
name test: no name Campaign places or asks an author for folds to Crossroads'
`Beacon 1`..`Beacon 4` (MapConfig's fold), and no Campaign player-facing
string says "beacon".

Nothing here reads CampaignConfig.Enabled, and Debug.QuickTest is run both
ways rather than read. Needs only Python 3, runs isolated (python3 -I), and
borrows campaign_ladder.py's Luau reader, putting scripts/ on sys.path itself.
"""
import math
import os
import random
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
    sys.path.insert(0, HERE)

import campaign_ladder as luau  # noqa: E402  (the Luau table reader and tight())

ConfigError = luau.ConfigError

CAMPAIGN_PATH = ("src", "shared", "Config", "CampaignConfig.lua")
ENUMS_PATH = ("src", "shared", "Enums", "init.lua")
PUZZLE_PATH = ("src", "shared", "Config", "PuzzleConfig.lua")
TOWERS_PATH = ("src", "server", "Round", "Campaign", "Towers.lua")
SITES_PATH = ("src", "server", "Round", "Campaign", "Sites.lua")
SERVICE_PATH = ("src", "server", "Round", "CampaignService.lua")
INFECTED_PATH = ("src", "server", "Infected", "InfectedService.lua")
LEVEL_PATH = ("src", "server", "Level", "LevelService.lua")
STATS_PATH = ("src", "server", "Round", "StatsService.lua")
MODEL_PATH = ("src", "server", "Assets", "LightTowerModel.lua")


# ── the config, read from the Luau ──────────────────────────────────────────

try:
    CC = luau.read(*CAMPAIGN_PATH)
    ENUMS = {"Infected": luau.table_after(luau.read(*ENUMS_PATH), "Enums.Infected = table.freeze({", luau.Sym)}
    RESOLVE = luau.resolver(ENUMS)
    TOWERS = luau.table_after(CC, "CampaignConfig.Towers = table.freeze({", RESOLVE)
    SITES = luau.table_after(CC, "CampaignConfig.Sites = table.freeze({", RESOLVE)
    MODELS = luau.table_after(CC, "CampaignConfig.Models = table.freeze({", RESOLVE)
    COPY = luau.table_after(CC, "CampaignConfig.Copy = table.freeze({", RESOLVE)
    CUTSCENE_LINES = dict(
        re.findall(r'^\t(Pilot\w+) = "([^"]*)"', luau.block_after(CC, "CampaignConfig.Cutscene = table.freeze({"), re.M)
    )
    INFECTED = ENUMS["Infected"]
except (ConfigError, OSError, KeyError, ValueError, AttributeError, IndexError, TypeError) as err:
    print(f"campaign towers: FAILED\n  - could not read the config this checks: {type(err).__name__}: {err}", file=sys.stderr)
    sys.exit(1)


# ── the ports ───────────────────────────────────────────────────────────────
#
# Every function below is a line-for-line port of the Luau one named beside it,
# and LUAU_PORTED is that Luau exactly as the port was written from it. A
# Tower is a dict with the fields Towers.build gives one; a Vector3 a tuple.

EPSILON = 1e-6  # Towers.lua EPSILON
QUICK_FACTOR = 4  # Towers.lua QUICK_FACTOR
HALF = 0.5  # Towers.lua HALF


def clamp(value, low, high):
    return max(low, min(high, value))


def per_roster(row, roster):  # CampaignConfig.perRoster
    count = clamp(math.floor(roster if isinstance(roster, (int, float)) else 1), 1, len(row))
    return row[count - 1]


def crew_rate(workers):  # CampaignConfig.crewRate
    n = min(math.floor(workers if isinstance(workers, (int, float)) else 0), TOWERS["MaxWorkers"])
    if n <= 0:
        return 0
    return 1 + TOWERS["WorkerStep"] * (n - 1)


def work_seconds(tower, roster, quick):  # Towers.workSeconds (quick = Debug.QuickTest)
    base = TOWERS["BaseSeconds"]
    seconds = base[clamp(tower["index"], 1, len(base)) - 1] * crew_rate(max(roster, 1))
    if tower["relight"]:
        seconds *= TOWERS["RelightFactor"]
    if quick:
        seconds /= QUICK_FACTOR
    return seconds


def hostiles(commons, specials, boss_kind):  # Towers.hostiles
    if boss_kind is None:
        boss = 0
    elif TOWERS["KnockKinds"].get(boss_kind):
        boss = TOWERS["BossContestWeight"]
    else:
        boss = 1
    return commons + specials + boss


def step(tower, census, roster, dt, quick=False):  # Towers.step
    tower["age"] += dt
    state = tower["state"]
    if state == "Locked":
        return None

    if state == "Blown":
        tower["workers"] = 0
        if tower["age"] - tower["blownAt"] >= TOWERS["BlownCooldown"] - EPSILON:
            tower["state"] = "Dark"
            tower["progress"] = 0
            tower["kindled"] = False
            tower["relight"] = True
            return "Dark"
        return None

    tower["workers"] = census["workers"]

    if state == "Lit":
        tower["contested"] = False
        before = tower["knock"]
        boss = census.get("bossKind")
        if TOWERS["KnockEnabled"] and boss is not None and TOWERS["KnockKinds"].get(boss):
            tower["knock"] += dt
        else:
            tower["knock"] = 0
        crowd = per_roster(TOWERS["OverrunCount"], roster)
        if TOWERS["OverrunEnabled"] and census["workers"] == 0 and census["commons"] >= crowd:
            tower["overrun"] += dt
        else:
            tower["overrun"] = 0
        tower["threat"] = clamp(
            max(tower["knock"] / TOWERS["KnockSeconds"], tower["overrun"] / TOWERS["OverrunSeconds"]), 0, 1
        )
        if tower["knock"] >= TOWERS["KnockSeconds"] - EPSILON or tower["overrun"] >= TOWERS["OverrunSeconds"] - EPSILON:
            tower["state"] = "Blown"
            tower["blownAt"] = tower["age"]
            tower["knock"] = 0
            tower["overrun"] = 0
            tower["threat"] = 0
            return "Blown"
        if (
            before < TOWERS["KnockWarnAt"] - EPSILON
            and tower["knock"] >= TOWERS["KnockWarnAt"] - EPSILON
            and tower["age"] - tower["lastThreatSay"] >= TOWERS["ThreatSayCooldown"] - EPSILON
        ):
            tower["lastThreatSay"] = tower["age"]
            return "Threat"
        return None

    tower["contested"] = census["hostiles"] >= TOWERS["ContestBase"] + census["workers"]
    if census["workers"] <= 0 or tower["contested"]:
        return None
    tower["progress"] = min(
        tower["progress"] + dt * crew_rate(census["workers"]) / work_seconds(tower, roster, quick), 1
    )
    event = None
    if not tower["kindled"] and tower["progress"] > 0:
        tower["kindled"] = True
        tower["state"] = "Kindling"
        event = "Kindled"
    if not tower["relight"] and not tower["halfDone"] and tower["index"] >= 2 and tower["progress"] >= HALF - EPSILON:
        tower["halfDone"] = True
        event = "Half"
    if tower["progress"] >= 1 - EPSILON:
        tower["progress"] = 1
        tower["state"] = "Lit"
        tower["everLit"] = True
        tower["knock"] = 0
        tower["overrun"] = 0
        tower["threat"] = 0
        event = "Lit"
    return event


def out_count(towers):  # Towers.outCount
    return sum(1 for tower in towers if tower["everLit"] and tower["state"] != "Lit")


def pressure(out):  # Towers.pressure
    population = 1 + min(TOWERS["DarkPopulation"] * out, TOWERS["DarkCap"])
    spawn = 1 + min(TOWERS["DarkSpawn"] * out, TOWERS["DarkCap"])
    return population, spawn


def sky_shift(out):  # Towers.skyShift
    return min(TOWERS["DarkSky"] * out, TOWERS["DarkSkyCap"])


def new_tower(index, state="Dark"):
    """A tower as Towers.build makes one, already unlocked unless told otherwise."""
    return {
        "index": index,
        "state": state,
        "progress": 0,
        "workers": 0,
        "contested": False,
        "everLit": False,
        "kindled": False,
        "halfDone": False,
        "relight": False,
        "knock": 0,
        "overrun": 0,
        "blownAt": 0,
        "lastThreatSay": -math.inf,
        "age": 0,
        "threat": 0,
    }


def census(workers=0, commons=0, specials=0, boss=None):
    return {"workers": workers, "hostiles": hostiles(commons, specials, boss), "commons": commons, "bossKind": boss}


# Vectors are (x, y, z) tuples.
def vsub(a, b):
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def magnitude(v):
    return math.sqrt(v[0] * v[0] + v[1] * v[1] + v[2] * v[2])


Z_AXIS = (0.0, 0.0, 1.0)


def flat_unit(vector):  # Sites.lua flatUnit
    if vector is None:
        return None
    level = (vector[0], 0.0, vector[2])
    size = magnitude(level)
    return (level[0] / size, 0.0, level[2] / size) if size > 1e-3 else None


def targets(count, flow_length):  # Sites.targets
    out = []
    if flow_length > 0:
        fractions = SITES["Fractions"].get(count)
        for slot in range(1, count + 1):
            fraction = fractions[slot - 1] if fractions else slot / (count + 1)
            out.append(fraction * flow_length)
    else:
        reach = SITES["NoFlowTargets"]
        for slot in range(1, count + 1):
            if slot <= len(reach):
                out.append(reach[slot - 1])
            else:
                out.append(reach[-1] + (slot - len(reach)) * (reach[-1] - reach[-2]))
    return out


def site_of(candidate, heading):  # Sites.lua siteOf
    return {
        "position": candidate["position"],
        "heading": heading,
        "source": candidate["source"],
        "pad": candidate.get("pad"),
        "along": candidate["along"],
        "open": candidate["open"],
    }


def heading_from(candidate, previous):  # Sites.lua headingFrom
    return flat_unit(candidate.get("heading")) or flat_unit(vsub(candidate["position"], previous)) or Z_AXIS


def pick_authored(data, count):  # Sites.lua pickAuthored
    def key(candidate):
        number = candidate.get("order") or 0
        return (0 if number > 0 else 1, number, candidate["along"])

    order = sorted(data["candidates"], key=key)
    sites = []
    previous = data["spawn"]
    for slot in range(min(count, len(order))):
        candidate = order[slot]
        sites.append(site_of(candidate, heading_from(candidate, previous)))
        previous = candidate["position"]
    return sites


def fits(data, candidate, sites):  # Sites.lua fits
    spawn = data["spawn"]
    from_spawn = magnitude(vsub(candidate["position"], spawn))
    if from_spawn < SITES["SpawnClearance"]:
        return False
    if data.get("wallyPad") is not None and magnitude(vsub(candidate["position"], data["wallyPad"])) < SITES["WallyClearance"]:
        return False
    previous = sites[-1] if sites else None
    if previous is None:
        return SITES["FirstBandMin"] <= from_spawn <= SITES["FirstBandMax"]
    for site in sites:
        if magnitude(vsub(candidate["position"], site["position"])) < SITES["MinSpacing"]:
            return False
    if data["flowLength"] > 0:
        if candidate["along"] <= previous["along"]:
            return False
        hop = candidate["along"] - previous["along"]
    else:
        hop = magnitude(vsub(candidate["position"], previous["position"]))
    return hop <= SITES["MaxHop"]


OPEN_PENALTY = {"Strict": 0, "Relaxed": SITES["OpenPenaltyRelaxed"], "Any": SITES["OpenPenaltyAny"]}


def score_of(data, candidate, target):  # Sites.lua scoreOf
    stage = candidate["open"] if candidate["footprint"] else "Any"
    return (
        abs(candidate["along"] - target)
        + SITES["SourcePenalty"].get(candidate["source"], SITES["SourcePenalty"]["Ring"])
        + OPEN_PENALTY.get(stage, OPEN_PENALTY["Any"])
        + (0 if candidate["headroom"] else SITES["HeadroomPenalty"])
        + data["rng"].NextNumber(0, SITES["Jitter"])
    )


def pick(data):  # Sites.pick
    count = clamp(math.floor(data["count"]), 0, TOWERS["MaxTowers"])
    if data["authored"]:
        return pick_authored(data, count)
    aims = targets(count, data["flowLength"])
    used = set()
    sites = []
    for slot in range(1, count + 1):
        best, best_score = None, math.inf
        for stage in (1, 2, 3, 4):  # `pass` in the Luau
            for index, candidate in enumerate(data["candidates"], start=1):
                rank = (1 if candidate["footprint"] else 3) + (1 if candidate.get("covered") else 0)
                if index not in used and rank == stage and fits(data, candidate, sites):
                    score = score_of(data, candidate, aims[slot - 1])
                    if score < best_score:
                        best, best_score = index, score
            if best is not None:
                break
        if best is not None:
            used.add(best)
            candidate = data["candidates"][best - 1]
            previous = sites[-1]["position"] if sites else data["spawn"]
            sites.append(site_of(candidate, heading_from(candidate, previous)))
    return sites


class Rng:
    """Roblox's Random, as pick uses it: NextNumber(low, high) in [low, high)."""

    def __init__(self, seed):
        self._random = random.Random(seed)
        self.draws = []

    def NextNumber(self, low, high):  # noqa: N802  (the Luau method's name)
        value = low + (high - low) * self._random.random()
        self.draws.append(value)
        return value


def count_near(records, position, radius, height):  # InfectedService:countNear
    radius_squared = radius * radius
    commons, specials, boss = 0, 0, None
    for record in records:
        if record.get("dead") or record.get("dormant"):
            continue
        root = record.get("root")
        if root is None:
            continue
        offset = vsub(root, position)
        if abs(offset[1]) > height or offset[0] * offset[0] + offset[2] * offset[2] > radius_squared:
            continue
        definition = record["definition"]
        if definition["isBoss"]:
            if record["kind"] != INFECTED["Witch"] and boss is None:
                boss = record["kind"]
        elif definition["isSpecial"]:
            specials += 1
        else:
            commons += 1
    return commons, specials, boss


def point_at_flow(points, distance):  # LevelService:getPointAtFlow (the spline is rebuilt from points)
    starts, segments, total = [], [], 0.0
    for index in range(len(points) - 1):
        length = magnitude(vsub(points[index + 1], points[index]))
        starts.append(total)
        segments.append(length)
        total += length
    count = len(points)
    if count < 2 or total <= 0 or not isinstance(distance, (int, float)) or distance != distance:
        return None
    along = clamp(distance, 0, total)
    for index in range(count - 1):
        length = segments[index]
        if along <= starts[index] + length or index == count - 2:
            alpha = clamp((along - starts[index]) / length, 0, 1) if length > 1e-6 else 0
            a, b = points[index], points[index + 1]
            return (a[0] + (b[0] - a[0]) * alpha, a[1] + (b[1] - a[1]) * alpha, a[2] + (b[2] - a[2]) * alpha)
    return points[-1]


# What each port above was written from, exactly (campaign_ladder.tight of it).
# Filled from `--pins`; a function that changes fails the run until its port and
# this text are brought back into step.
LUAU_PORTED = (
    (
        ('src', 'shared', 'Config', 'CampaignConfig.lua'),
        'function CampaignConfig.perRoster(',
        'per_roster',
        'function CampaignConfig.perRoster(row: {number}, roster: number?): number local count = math.cla'
        'mp(math.floor(tonumber(roster) or 1), 1, #row) return row[count] end'
    ),
    (
        ('src', 'shared', 'Config', 'CampaignConfig.lua'),
        'function CampaignConfig.crewRate(',
        'crew_rate',
        'function CampaignConfig.crewRate(workers: number): number local towers = CampaignConfig.Towers l'
        'ocal n = math.min(math.floor(tonumber(workers) or 0), towers.MaxWorkers) if n <= 0 then return 0'
        ' end return 1 + towers.WorkerStep * (n - 1) end'
    ),
    (
        ('src', 'server', 'Round', 'Campaign', 'Towers.lua'),
        'function Towers.workSeconds(',
        'work_seconds',
        'function Towers.workSeconds(tower: Tower, roster: number): number local base = TOWERS.BaseSecond'
        's local seconds = base[math.clamp(tower.index, 1, #base)] * CampaignConfig.crewRate(math.max(ros'
        'ter, 1)) if tower.relight then seconds *= TOWERS.RelightFactor end if CampaignConfig.Debug.Quick'
        'Test then seconds /= QUICK_FACTOR end return seconds end'
    ),
    (
        ('src', 'server', 'Round', 'Campaign', 'Towers.lua'),
        'function Towers.hostiles(',
        'hostiles',
        'function Towers.hostiles(commons: number, specials: number, bossKind: string?): number local bos'
        's = if bossKind == nil then 0 elseif TOWERS.KnockKinds[bossKind] then TOWERS.BossContestWeight e'
        'lse 1 return commons + specials + boss end'
    ),
    (
        ('src', 'server', 'Round', 'Campaign', 'Towers.lua'),
        'function Towers.step(',
        'step',
        'function Towers.step(tower: Tower, census: Census, roster: number, dt: number): string? tower.ag'
        'e += dt local state = tower.state if state == "Locked" then return nil end if state == "Blown" t'
        'hen tower.workers = 0 if tower.age - tower.blownAt >= TOWERS.BlownCooldown - EPSILON then tower.'
        'state = "Dark" tower.progress = 0 tower.kindled = false tower.relight = true return "Dark" end r'
        'eturn nil end tower.workers = census.workers if state == "Lit" then tower.contested = false loca'
        'l before = tower.knock if TOWERS.KnockEnabled and census.bossKind ~= nil and TOWERS.KnockKinds[c'
        'ensus.bossKind] then tower.knock += dt else tower.knock = 0 end local crowd = CampaignConfig.per'
        'Roster(TOWERS.OverrunCount, roster) if TOWERS.OverrunEnabled and census.workers == 0 and census.'
        'commons >= crowd then tower.overrun += dt else tower.overrun = 0 end tower.threat = math.clamp(m'
        'ath.max(tower.knock / TOWERS.KnockSeconds, tower.overrun / TOWERS.OverrunSeconds), 0, 1) if towe'
        'r.knock >= TOWERS.KnockSeconds - EPSILON or tower.overrun >= TOWERS.OverrunSeconds - EPSILON the'
        'n tower.state = "Blown" tower.blownAt = tower.age tower.knock = 0 tower.overrun = 0 tower.threat'
        ' = 0 return "Blown" end if before < TOWERS.KnockWarnAt - EPSILON and tower.knock >= TOWERS.Knock'
        'WarnAt - EPSILON and tower.age - tower.lastThreatSay >= TOWERS.ThreatSayCooldown - EPSILON then '
        'tower.lastThreatSay = tower.age return "Threat" end return nil end tower.contested = census.host'
        'iles >= TOWERS.ContestBase + census.workers if census.workers <= 0 or tower.contested then retur'
        'n nil end tower.progress = math.min(tower.progress + dt * CampaignConfig.crewRate(census.workers'
        ') / Towers.workSeconds(tower, roster), 1) local event = nil if not tower.kindled and tower.progr'
        'ess > 0 then tower.kindled = true tower.state = "Kindling" event = "Kindled" end if not tower.re'
        'light and not tower.halfDone and tower.index >= 2 and tower.progress >= HALF - EPSILON then towe'
        'r.halfDone = true event = "Half" end if tower.progress >= 1 - EPSILON then tower.progress = 1 to'
        'wer.state = "Lit" tower.everLit = true tower.knock = 0 tower.overrun = 0 tower.threat = 0 event '
        '= "Lit" end return event end'
    ),
    (
        ('src', 'server', 'Round', 'Campaign', 'Towers.lua'),
        'function Towers.outCount(',
        'out_count',
        'function Towers.outCount(towers: {Tower}): number local out = 0 for _, tower in towers do if tow'
        'er.everLit and tower.state ~= "Lit" then out += 1 end end return out end'
    ),
    (
        ('src', 'server', 'Round', 'Campaign', 'Towers.lua'),
        'function Towers.pressure(',
        'pressure',
        'function Towers.pressure(out: number): (number, number) local population = 1 + math.min(TOWERS.D'
        'arkPopulation * out, TOWERS.DarkCap) local spawn = 1 + math.min(TOWERS.DarkSpawn * out, TOWERS.D'
        'arkCap) return population, spawn end'
    ),
    (
        ('src', 'server', 'Round', 'Campaign', 'Towers.lua'),
        'function Towers.skyShift(',
        'sky_shift',
        'function Towers.skyShift(out: number): number return math.min(TOWERS.DarkSky * out, TOWERS.DarkS'
        'kyCap) end'
    ),
    (
        ('src', 'server', 'Round', 'Campaign', 'Sites.lua'),
        'local function flatUnit(',
        'flat_unit',
        'local function flatUnit(vector: Vector3?): Vector3? if not vector then return nil end local leve'
        'l = Vector3.new(vector.X, 0, vector.Z) return if level.Magnitude > 1e-3 then level.Unit else nil'
        ' end'
    ),
    (
        ('src', 'server', 'Round', 'Campaign', 'Sites.lua'),
        'function Sites.targets(',
        'targets',
        'function Sites.targets(count: number, flowLength: number): {number} local targets = {} if flowLe'
        'ngth > 0 then local fractions = SITES.Fractions[count] for slot = 1, count do local fraction = i'
        'f fractions then fractions[slot] else slot / (count + 1) table.insert(targets, fraction * flowLe'
        'ngth) end else local reach = SITES.NoFlowTargets for slot = 1, count do local target = reach[slo'
        't] or (reach[#reach] + (slot - #reach) * (reach[#reach] - reach[#reach - 1])) table.insert(targe'
        'ts, target) end end return targets end'
    ),
    (
        ('src', 'server', 'Round', 'Campaign', 'Sites.lua'),
        'local function siteOf(',
        'site_of',
        'local function siteOf(candidate: Candidate, heading: Vector3): Site return {position = candidate'
        '.position, heading = heading, source = candidate.source, pad = candidate.pad, along = candidate.'
        'along, open = candidate.open} end'
    ),
    (
        ('src', 'server', 'Round', 'Campaign', 'Sites.lua'),
        'local function headingFrom(',
        'heading_from',
        'local function headingFrom(candidate: Candidate, previous: Vector3): Vector3 return flatUnit(can'
        'didate.heading) or flatUnit(candidate.position - previous) or Vector3.zAxis end'
    ),
    (
        ('src', 'server', 'Round', 'Campaign', 'Sites.lua'),
        'local function pickAuthored(',
        'pick_authored',
        'local function pickAuthored(input: SiteInput, count: number): {Site} local order = table.clone(i'
        'nput.candidates) table.sort(order, function(a: Candidate, b: Candidate): boolean local left, rig'
        'ht = a.order or 0, b.order or 0 if (left > 0) ~= (right > 0) then return left > 0 end if left ~='
        ' right then return left < right end return a.along < b.along end) local sites = {} local previou'
        's = input.spawn for slot = 1, math.min(count, #order) do local candidate = order[slot] table.ins'
        'ert(sites, siteOf(candidate, headingFrom(candidate, previous))) previous = candidate.position en'
        'd return sites end'
    ),
    (
        ('src', 'server', 'Round', 'Campaign', 'Sites.lua'),
        'local function fits(',
        'fits',
        'local function fits(input: SiteInput, candidate: Candidate, sites: {Site}): boolean local spawn '
        '= input.spawn local fromSpawn = (candidate.position - spawn).Magnitude if fromSpawn < SITES.Spaw'
        'nClearance then return false end if input.wallyPad and (candidate.position - input.wallyPad).Mag'
        'nitude < SITES.WallyClearance then return false end local previous = sites[#sites] if not previo'
        'us then return fromSpawn >= SITES.FirstBandMin and fromSpawn <= SITES.FirstBandMax end for _, si'
        'te in sites do if (candidate.position - site.position).Magnitude < SITES.MinSpacing then return '
        'false end end local hop if input.flowLength > 0 then if candidate.along <= previous.along then r'
        'eturn false end hop = candidate.along - previous.along else hop = (candidate.position - previous'
        '.position).Magnitude end return hop <= SITES.MaxHop end'
    ),
    (
        ('src', 'server', 'Round', 'Campaign', 'Sites.lua'),
        'local function scoreOf(',
        'score_of',
        'local function scoreOf(input: SiteInput, candidate: Candidate, target: number): number local sta'
        'ge = if candidate.footprint then candidate.open else "Any" return math.abs(candidate.along - tar'
        'get) + (SITES.SourcePenalty[candidate.source] or SITES.SourcePenalty.Ring) + (OPEN_PENALTY[stage'
        '] or OPEN_PENALTY.Any) + (if candidate.headroom then 0 else SITES.HeadroomPenalty) + input.rng:N'
        'extNumber(0, SITES.Jitter) end'
    ),
    (
        ('src', 'server', 'Round', 'Campaign', 'Sites.lua'),
        'function Sites.pick(',
        'pick',
        'function Sites.pick(input: SiteInput): {Site} local count = math.clamp(math.floor(input.count), '
        '0, TOWERS.MaxTowers) if input.authored then return pickAuthored(input, count) end local targets '
        '= Sites.targets(count, input.flowLength) local used = {} local sites = {} for slot = 1, count do'
        ' local best, bestScore = nil, math.huge for pass = 1, 4 do for index, candidate in input.candida'
        'tes do local rank = (if candidate.footprint then 1 else 3) + (if candidate.covered then 1 else 0'
        ') if not used[index] and rank == pass and fits(input, candidate, sites) then local score = score'
        'Of(input, candidate, targets[slot]) if score < bestScore then best, bestScore = index, score end'
        ' end end if best then break end end if best then used[best] = true local candidate = input.candi'
        'dates[best] local previous = if #sites > 0 then sites[#sites].position else input.spawn table.in'
        'sert(sites, siteOf(candidate, headingFrom(candidate, previous))) end end return sites end'
    ),
    (
        ('src', 'server', 'Infected', 'InfectedService.lua'),
        'function InfectedService:countNear(',
        'count_near',
        'function InfectedService:countNear(position: Vector3, radius: number, height: number): (number, '
        'number, string?) if typeof(position) ~= "Vector3" then return 0, 0, nil end local radiusSquared '
        '= radius * radius local commons, specials, boss = 0, 0, nil for _, record in self._alive do if r'
        'ecord.dead or record.dormant then continue end local root = record.root if not root or not root.'
        'Parent then continue end local offset = root.Position - position if math.abs(offset.Y) > height '
        'or offset.X * offset.X + offset.Z * offset.Z > radiusSquared then continue end local definition '
        '= record.definition if definition.isBoss then if record.kind ~= Enums.Infected.Witch and boss =='
        ' nil then boss = record.kind end elseif definition.isSpecial then specials += 1 else commons += '
        '1 end end return commons, specials, boss end'
    ),
    (
        ('src', 'server', 'Level', 'LevelService.lua'),
        'function LevelService:getPointAtFlow(',
        'point_at_flow',
        'function LevelService:getPointAtFlow(distance: number): Vector3? if flowDirty then rebuildFlow()'
        ' end local count = #flowPoints if count < 2 or flowTotal <= 0 or typeof(distance) ~= "number" or'
        ' distance ~= distance then return nil end local along = math.clamp(distance, 0, flowTotal) for i'
        'ndex = 1, count - 1 do local length = flowSegment[index] if along <= flowStart[index] + length o'
        'r index == count - 1 then local alpha = if length > 1e-6 then math.clamp((along - flowStart[inde'
        'x]) / length, 0, 1) else 0 return flowPoints[index]:Lerp(flowPoints[index + 1], alpha) end end r'
        'eturn flowPoints[count] end'
    ),
)


# ── the checks ──────────────────────────────────────────────────────────────

problems = []


def check(ok, message):
    if not ok:
        problems.append(message)
    return ok


def config_checks():
    base = TOWERS["BaseSeconds"]
    check(len(base) >= TOWERS["MaxTowers"], f"Towers.BaseSeconds has {len(base)} rows for up to {TOWERS['MaxTowers']} towers")
    check(all(b > 0 for b in base) and base == sorted(base), f"Towers.BaseSeconds {base} must be positive and never shrink tower to tower")
    for name in ("LureLimit", "HalfPanicWaves", "OverrunCount"):
        row = TOWERS[name]
        check(len(row) == 8, f"Towers.{name} has {len(row)} rows; per-roster tables have eight, for 1 to 8 players")
    check(
        0 < TOWERS["KnockWarnAt"] < TOWERS["KnockSeconds"],
        f"Towers.KnockWarnAt ({TOWERS['KnockWarnAt']}) must come before KnockSeconds ({TOWERS['KnockSeconds']}), or the threat line never plays",
    )
    check(0 < TOWERS["RelightFactor"] < 1, f"Towers.RelightFactor {TOWERS['RelightFactor']} must make a relight cheaper, not dearer")
    check(TOWERS["ContestBase"] >= 1, "Towers.ContestBase must be at least 1, or a lone Common blocks a solo player")
    for kind in ("Tank", "Metallic", "BacteriaMonster"):
        check(TOWERS["KnockKinds"].get(INFECTED.get(kind)) is True, f"Towers.KnockKinds lacks {kind}")
    check(INFECTED.get("Witch") not in TOWERS["KnockKinds"], "Towers.KnockKinds lists the Witch, who never knocks a tower out")
    for count in (3, 4, 5):
        fractions = SITES["Fractions"].get(count)
        check(
            fractions is not None and len(fractions) == count and all(0 < f < 1 for f in fractions) and fractions == sorted(fractions),
            f"Sites.Fractions[{count}] must be {count} rising fractions of the route, not {fractions}",
        )
    check(
        TOWERS["Count"] in SITES["Fractions"] and TOWERS["LongRouteCount"] in SITES["Fractions"] and TOWERS["MaxTowers"] in SITES["Fractions"],
        "Sites.Fractions must have rows for Towers.Count, LongRouteCount and MaxTowers",
    )
    reach = SITES["NoFlowTargets"]
    check(len(reach) >= TOWERS["MaxTowers"] and reach == sorted(reach), f"Sites.NoFlowTargets {reach} must rise, one per tower")
    check(
        SITES["SpawnClearance"] <= SITES["FirstBandMin"] < SITES["FirstBandMax"],
        "Sites: SpawnClearance <= FirstBandMin < FirstBandMax, or tower 1 has nowhere to stand",
    )
    check(SITES["MinSpacing"] < SITES["MaxHop"], "Sites.MinSpacing must be under MaxHop, or no second tower ever fits")
    check(
        TOWERS["Radius"] * 2 < SITES["MinSpacing"],
        f"two rings ({TOWERS['Radius']} studs) would overlap at MinSpacing ({SITES['MinSpacing']}): a worker would count for both",
    )
    check(set(SITES["SourcePenalty"]) >= {"SupplyDrop", "Pad", "Flow", "SpawnNode", "Crate", "Ring"}, "Sites.SourcePenalty lacks a source gather offers")


def capture_time(index, roster, workers, relight=False, quick=False, dt=0.05):
    tower = new_tower(index)
    tower["relight"] = relight
    tower["everLit"] = relight
    tower["halfDone"] = relight
    elapsed = 0.0
    for _ in range(100000):
        elapsed += dt
        if step(tower, census(workers=workers), roster, dt, quick) == "Lit":
            return elapsed
    return math.inf


def capture_checks():
    dt = 0.05
    base = TOWERS["BaseSeconds"]
    for index in range(1, TOWERS["MaxTowers"] + 1):
        for roster in range(1, 9):
            for workers in range(1, 9):
                expected = base[index - 1] * crew_rate(min(roster, 4)) / crew_rate(min(workers, 4))
                actual = capture_time(index, roster, workers, dt=dt)
                check(
                    abs(actual - expected) <= dt + 1e-9,
                    f"tower {index}, roster {roster}, {workers} worker(s): lit in {actual:.2f}s, the rule says "
                    f"BaseSeconds x crewRate(min(roster,4)) / crewRate(min(workers,4)) = {expected:.2f}s",
                )
    # The whole team in the ring takes exactly BaseSeconds, whatever its size.
    for roster in range(1, 9):
        full = capture_time(1, roster, min(roster, TOWERS["MaxWorkers"]), dt=dt)
        check(abs(full - base[0]) <= dt + 1e-9, f"a full crew of {roster} lit tower 1 in {full:.2f}s, not {base[0]}s")
    # A relight is RelightFactor of the work; QuickTest divides it by four.
    first = capture_time(2, 4, 4, dt=dt)
    again = capture_time(2, 4, 4, relight=True, dt=dt)
    check(abs(again - first * TOWERS["RelightFactor"]) <= dt + 1e-9, f"a relight took {again:.2f}s against {first:.2f}s")
    quick = capture_time(2, 4, 4, quick=True, dt=dt)
    check(abs(quick - first / QUICK_FACTOR) <= dt + 1e-9, f"QuickTest lit it in {quick:.2f}s against {first:.2f}s")
    # Nobody in the ring: nothing moves, and nothing kindles.
    idle = new_tower(1)
    for _ in range(200):
        check(step(idle, census(workers=0), 4, 0.2) is None, "a ring with nobody in it said something")
    check(idle["progress"] == 0 and idle["state"] == "Dark", "a ring with nobody in it filled")


def contest_checks():
    for workers in range(1, 5):
        threshold = TOWERS["ContestBase"] + workers
        tower = new_tower(1)
        step(tower, {"workers": workers, "hostiles": threshold - 1, "commons": threshold - 1, "bossKind": None}, 4, 0.2)
        check(tower["progress"] > 0 and not tower["contested"], f"{threshold - 1} hostiles stopped {workers} worker(s); {threshold} should")
        tower = new_tower(1)
        step(tower, {"workers": workers, "hostiles": threshold, "commons": threshold, "bossKind": None}, 4, 0.2)
        check(tower["progress"] == 0 and tower["contested"], f"{threshold} hostiles did not stop {workers} worker(s)")
    check(TOWERS["ContestBase"] + 1 == 3, "solo should need 3 hostiles to block (the plan's T7); ContestBase moved")
    check(hostiles(0, 0, INFECTED["Tank"]) >= TOWERS["ContestBase"] + TOWERS["MaxWorkers"], "one Tank no longer stops a full crew")
    check(hostiles(2, 1, None) == 3, "Commons and specials must count one each")
    # Progress never decays: a contested or empty ring holds what it had.
    tower = new_tower(2)
    for _ in range(10):
        step(tower, census(workers=2), 4, 0.2)
    held = tower["progress"]
    for _ in range(300):
        step(tower, census(workers=0), 4, 0.2)
    for _ in range(300):
        step(tower, census(workers=1, commons=10), 4, 0.2)
    check(held > 0 and tower["progress"] == held and tower["state"] == "Kindling", f"progress decayed from {held} to {tower['progress']}")


def lit_tower(index=1):
    tower = new_tower(index)
    for _ in range(100000):
        if step(tower, census(workers=4), 4, 0.1) == "Lit":
            break
    return tower


def knock_checks():
    dt = 0.1
    tank = INFECTED["Tank"]
    tower = lit_tower()
    events, elapsed = [], 0.0
    while tower["state"] == "Lit" and elapsed < 10:
        elapsed += dt
        event = step(tower, census(workers=2, boss=tank), 4, dt)
        if event:
            events.append((round(elapsed, 3), event))
    blown = [at for at, event in events if event == "Blown"]
    threat = [at for at, event in events if event == "Threat"]
    check(
        blown and abs(blown[0] - TOWERS["KnockSeconds"]) < dt / 2,
        f"a Tank in a lit ring blew it at {blown}, not at KnockSeconds {TOWERS['KnockSeconds']}",
    )
    check(
        threat and abs(threat[0] - TOWERS["KnockWarnAt"]) < dt / 2,
        f"the threat came at {threat}, not at KnockWarnAt {TOWERS['KnockWarnAt']}",
    )
    check(len(threat) == 1, f"one knock said its threat {len(threat)} times")

    # The boss leaving resets the knock: two stints short of KnockSeconds never blow it.
    tower = lit_tower()
    short = TOWERS["KnockSeconds"] - 0.5
    for _ in range(3):
        for _ in range(int(round(short / dt))):
            check(step(tower, census(boss=tank), 4, dt) != "Blown", "a knock that was interrupted still blew the tower")
        step(tower, census(), 4, dt)
        check(tower["knock"] == 0, "the knock timer kept running after the boss left the ring")
    check(tower["state"] == "Lit", "interrupted knocks blew the tower")

    # The threat line: once per ThreatSayCooldown of the tower's clock.
    tower = lit_tower()
    said = 0
    for _ in range(3):
        for _ in range(int(round((TOWERS["KnockWarnAt"] + 0.2) / dt))):
            if step(tower, census(boss=tank), 4, dt) == "Threat":
                said += 1
        step(tower, census(), 4, dt)
    check(said == 1, f"three knocks inside the cooldown said the threat {said} times")
    for _ in range(int(TOWERS["ThreatSayCooldown"] / dt) + 1):
        step(tower, census(), 4, dt)
    late = [step(tower, census(boss=tank), 4, dt) for _ in range(int(round((TOWERS["KnockWarnAt"] + 0.2) / dt)))]
    check("Threat" in late, "a knock after the cooldown did not say the threat again")

    # Witches never knock; neither does anything with KnockEnabled off (not tested: config).
    tower = lit_tower()
    for _ in range(200):
        step(tower, census(boss=INFECTED["Witch"]), 4, dt)
    check(tower["state"] == "Lit" and tower["knock"] == 0, "a Witch knocked a tower out")


def overrun_checks():
    dt = 0.1
    for roster in (1, 4, 8):
        crowd = per_roster(TOWERS["OverrunCount"], roster)
        tower = lit_tower()
        elapsed, blown = 0.0, None
        while elapsed < 20 and blown is None:
            elapsed += dt
            if step(tower, census(workers=0, commons=crowd), roster, dt) == "Blown":
                blown = elapsed
        check(
            blown is not None and abs(blown - TOWERS["OverrunSeconds"]) < dt / 2,
            f"roster {roster}: {crowd} Commons alone in a lit ring overran it at {blown}, not at {TOWERS['OverrunSeconds']}s",
        )
        tower = lit_tower()
        for _ in range(400):
            step(tower, census(workers=1, commons=crowd + 5), roster, dt)
        check(tower["state"] == "Lit", f"roster {roster}: a ring with a worker in it was overrun")
        tower = lit_tower()
        for _ in range(400):
            step(tower, census(workers=0, commons=crowd - 1), roster, dt)
        check(tower["state"] == "Lit", f"roster {roster}: {crowd - 1} Commons overran a ring that needs {crowd}")
        tower = lit_tower()
        for _ in range(int(round(TOWERS["OverrunSeconds"] / 2 / dt))):
            step(tower, census(workers=0, commons=crowd), roster, dt)
        step(tower, census(workers=1, commons=crowd), roster, dt)
        check(tower["overrun"] == 0, f"roster {roster}: the overrun timer survived a worker stepping in")
    check(TOWERS["OverrunCount"][0] < TOWERS["OverrunCount"][-1], "OverrunCount should grow with the roster")


def relight_checks():
    dt = 0.1
    tower = lit_tower(2)
    check(tower["halfDone"], "a first lighting of tower 2 never made its halfway call")
    # Knocked down with a crew still in the ring, so the cooldown below proves
    # the readout drops to nobody working rather than keeping that crew.
    for _ in range(int(round(TOWERS["KnockSeconds"] / dt))):
        step(tower, census(workers=2, boss=INFECTED["Tank"]), 4, dt)
    check(tower["state"] == "Blown" and tower["everLit"], "the knock did not blow the tower, or forgot it was lit")
    waited, dark, idle = 0.0, None, True
    while dark is None and waited < 30:
        waited += dt
        if step(tower, census(workers=4), 4, dt) == "Dark":
            dark = waited
        elif tower["workers"] != 0:
            idle = False
    check(idle, "a blown tower counted the crew standing in its ring as working it during the cooldown")
    check(
        dark is not None and abs(dark - TOWERS["BlownCooldown"]) < dt / 2,
        f"a blown tower came back at {dark}, not after BlownCooldown {TOWERS['BlownCooldown']}s",
    )
    check(tower["relight"] and tower["progress"] == 0 and not tower["kindled"], "a blown tower came back without a fresh relight cycle")
    events = []
    while tower["state"] != "Lit" and len(events) < 100000:
        events.append(step(tower, census(workers=4), 4, dt))
    named = [e for e in events if e]
    check(named == ["Kindled", "Lit"], f"a relight said {named}: it kindles (and lures) and lights, never makes the halfway call")
    check(tower["relight"], "a relit tower forgot it was a relight (CampaignService reads it to skip the cache and the credit)")
    fresh = new_tower(3)
    first = step(fresh, census(workers=4), 4, dt)
    check(first == "Kindled" and fresh["state"] == "Kindling", f"a first lighting began with {first}")
    again = [step(fresh, census(workers=4), 4, dt) for _ in range(3)]
    check("Kindled" not in again, "a tower kindled twice in one cycle (the kindle lure would fire again)")


def pressure_checks():
    for out in range(0, TOWERS["MaxTowers"] + 1):
        population, spawn = pressure(out)
        expected = 1 + min(0.1 * out, 0.3)
        check(abs(population - expected) < 1e-9 and abs(spawn - expected) < 1e-9, f"{out} out: pressure ({population}, {spawn}), not {expected}")
        check(population <= 1 + TOWERS["DarkCap"] + 1e-9, f"{out} out: pressure {population} passed the cap")
        check(sky_shift(out) <= TOWERS["DarkSkyCap"] + 1e-9, f"{out} out: the sky moved {sky_shift(out)} of the round")
    check(pressure(0) == (1, 1), "nothing out must lean on nothing: (1, 1)")
    check(abs(max(pressure(5)) - 1.3) < 1e-9, f"the dark should cap at 1.30, not {pressure(5)}")
    towers = [new_tower(i) for i in range(1, 5)]
    towers[0].update(everLit=True, state="Lit")
    towers[1].update(everLit=True, state="Blown")
    towers[2].update(everLit=True, state="Kindling", relight=True)
    check(out_count(towers) == 2, "outCount must count towers lit once and out now, and only those")


# ── Sites.pick on synthetic routes ──────────────────────────────────────────


def candidate(x, z=0.0, along=None, source="Flow", open_="Strict", headroom=True, footprint=True, order=None, heading=None, covered=False):
    return {
        "position": (float(x), 0.0, float(z)),
        "source": source,
        "pad": None,
        "along": float(x if along is None else along),
        "open": open_,
        "headroom": headroom,
        "footprint": footprint,
        "covered": covered,
        "order": order,
        "heading": heading,
    }


def route(length=1000, step_size=10, count=4, seed=1, extra=()):
    """A straight route along +X from a spawn at the origin, a candidate every few studs."""
    cands = [candidate(x) for x in range(step_size, length + 1, step_size)] + list(extra)
    return {"spawn": (0.0, 0.0, 0.0), "flowLength": float(length), "count": count, "candidates": cands, "authored": False, "wallyPad": None, "rng": Rng(seed)}


def spacing_ok(sites):
    for i, a in enumerate(sites):
        for b in sites[i + 1:]:
            if magnitude(vsub(a["position"], b["position"])) < SITES["MinSpacing"] - 1e-9:
                return False
    return True


def site_checks():
    # Ordering, the first band, spacing and hops on straight routes of every length a map has,
    # with the count towerCount gives each (and five, as only markers give, on a long one).
    plans = [(length, TOWERS["LongRouteCount"] if length >= TOWERS["LongRoute"] else TOWERS["Count"]) for length in (400, 700, 900, 1400)]
    plans.append((1400, TOWERS["MaxTowers"]))
    for length, count in plans:
        for seed in range(1, 6):
            data = route(length=length, count=count, seed=seed)
            sites = pick(data)
            alongs = [s["along"] for s in sites]
            check(alongs == sorted(alongs) and len(set(alongs)) == len(alongs), f"route {length}, {count} towers: out of route order {alongs}")
            if sites:
                first = magnitude(vsub(sites[0]["position"], data["spawn"]))
                check(SITES["FirstBandMin"] <= first <= SITES["FirstBandMax"], f"route {length}: tower 1 is {first:.0f} studs from the spawn")
            check(spacing_ok(sites), f"route {length}, {count} towers: two towers nearer than MinSpacing: {alongs}")
            hops = [b - a for a, b in zip(alongs, alongs[1:])]
            check(all(h <= SITES["MaxHop"] + 1e-9 for h in hops), f"route {length}, {count} towers: a hop past MaxHop: {hops}")
            check(len(sites) == count, f"route {length}: {len(sites)} of {count} towers on a route with a spot every 10 studs")
            for site in sites:
                check(abs(magnitude(site["heading"]) - 1) < 1e-9 and site["heading"][1] == 0, "a site's heading is not a flat unit")
            # Each Panel looks back the way the team comes: the heading runs away from the last.
            if sites:
                check(sites[0]["heading"][0] > 0.99, f"tower 1 does not face back toward the spawn: {sites[0]['heading']}")

    # The targets on a long route are where the towers go (bar the first band and the jitter).
    data = route(length=1000, count=4, seed=3)
    sites = pick(data)
    aims = targets(4, 1000)
    check(abs(sites[1]["along"] - aims[1]) <= SITES["Jitter"] + 10, f"tower 2 at {sites[1]['along']}, aimed at {aims[1]}")

    # No route: NoFlowTargets straight out from the spawn.
    check(targets(3, 0) == SITES["NoFlowTargets"][:3], f"no route: targets {targets(3, 0)}, not NoFlowTargets")
    ring = [candidate(r * math.cos(a), r * math.sin(a), along=r, source="Ring") for r in range(60, 640, 20) for a in (0.0, 1.0, 2.0, 3.0, 4.0, 5.0)]
    data = {"spawn": (0.0, 0.0, 0.0), "flowLength": 0.0, "count": 3, "candidates": ring, "authored": False, "wallyPad": None, "rng": Rng(4)}
    sites = pick(data)
    check(len(sites) == 3, f"no route: {len(sites)} towers among {len(ring)} spots")
    for site, aim in zip(sites[1:], SITES["NoFlowTargets"][1:]):
        check(abs(site["along"] - aim) <= SITES["Jitter"] + 20, f"no route: a tower at {site['along']:.0f} studs out, aimed at {aim}")
    hops = [magnitude(vsub(b["position"], a["position"])) for a, b in zip(sites, sites[1:])]
    check(all(h <= SITES["MaxHop"] + 1e-9 for h in hops) and spacing_ok(sites), f"no route: hops {hops}")
    # And on what gather really offers a map with no markup at all (Crossroads untagged): only
    # the spawn's ring samples, RingRadii x RingBearings, kept within NoFlowReach. Those share
    # their distance a dozen at a time, so Towers.Count must still fit among them, spaced and
    # hopped right (route order is a route's rule; with none, the targets set the order).
    kept = [r for r in SITES["RingRadii"] if r <= SITES["NoFlowReach"]]
    bare = [
        candidate(r * math.cos(b * 2 * math.pi / SITES["RingBearings"]), r * math.sin(b * 2 * math.pi / SITES["RingBearings"]), along=r, source="Ring")
        for r in kept
        for b in range(SITES["RingBearings"])
    ]
    for seed in range(1, 11):
        data = {"spawn": (0.0, 0.0, 0.0), "flowLength": 0.0, "count": TOWERS["Count"], "candidates": bare, "authored": False, "wallyPad": None, "rng": Rng(seed)}
        sites = pick(data)
        hops = [magnitude(vsub(b["position"], a["position"])) for a, b in zip(sites, sites[1:])]
        check(
            len(sites) == TOWERS["Count"] and spacing_ok(sites) and all(h <= SITES["MaxHop"] + 1e-9 for h in hops),
            f"no route, ring samples only (seed {seed}): {len(sites)} of {TOWERS['Count']} towers at {[round(s['along']) for s in sites]}, hops {hops}",
        )

    # Fewer good spots, fewer towers; none, none (F9).
    sparse = route(length=1000, count=4, seed=2)
    sparse["candidates"] = [candidate(140), candidate(180), candidate(330)]
    sites = pick(sparse)
    check([s["along"] for s in sites] == [140.0, 330.0], f"three spots, one too near the first: {[s['along'] for s in sites]}")
    # Spacing where it binds: tower 2's best spot is too near tower 1, so it goes further on.
    close = route(length=300, count=3, seed=9)
    close["candidates"] = [candidate(100), candidate(160), candidate(300)]
    sites = pick(close)
    check([s["along"] for s in sites] == [100.0, 300.0], f"a spot {SITES['MinSpacing']} studs short of tower 1 was taken: {[s['along'] for s in sites]}")
    # Route order where it binds: the one spot left for tower 2 is behind tower 1 along a route
    # that loops back (well clear of it in a straight line, and scoring worse for tower 1), so
    # it is refused rather than taken: the round has one tower, not two in the wrong order.
    behind = route(length=1000, count=3, seed=11)
    behind["candidates"] = [candidate(150), candidate(0, z=150, along=120)]
    check([s["along"] for s in pick(behind)] == [150.0], f"a tower was put behind the last along the route: {[s['along'] for s in pick(behind)]}")
    empty = route(length=1000, count=4)
    empty["candidates"] = []
    check(pick(empty) == [], "no spot at all must give no tower (F9)")
    beyond = route(length=1000, count=4)
    beyond["candidates"] = [candidate(30), candidate(200)]
    check(pick(beyond) == [], "nothing in tower 1's band must give no tower: spots at 30 and 200 studs")

    # The spawn and Wally keep their distance. Wally is put exactly where tower 1, then tower 2,
    # stands when he is not there (so the rule has something to refuse), and the same seed is
    # picked again with him in place: no tower within WallyClearance of him, and none lost.
    for seed in (5, 6, 7, 8):
        free = pick(route(length=1000, count=3, seed=seed))
        if not check(len(free) == 3, f"seed {seed}: {len(free)} of 3 towers on an open 1000-stud route"):
            continue
        for slot in (0, 1):
            wally = free[slot]["position"]
            walled = route(length=1000, count=3, seed=seed)
            walled["wallyPad"] = wally
            sites = pick(walled)
            check(len(sites) == 3, f"seed {seed}: Wally on tower {slot + 1}'s spot cost a tower: {[s['along'] for s in sites]}")
            near = [s["along"] for s in sites if magnitude(vsub(s["position"], wally)) < SITES["WallyClearance"]]
            check(not near, f"seed {seed}: a tower at {near} stands within WallyClearance of Wally at {wally}")
    # SpawnClearance holds past tower 1 too, where a route loops back by the spawn: a spot
    # inside it is refused, and one just outside it (but short of tower 1's band, so it can only
    # be tower 2) is taken, so the refusal is the rule's and not spacing's or the hop's.
    looped = route(length=1000, count=3, seed=10)
    looped["candidates"] = [candidate(100), candidate(-(SITES["SpawnClearance"] - 10), along=300)]
    check([s["along"] for s in pick(looped)] == [100.0], "a tower stood inside SpawnClearance where the route loops back past the spawn")
    if SITES["SpawnClearance"] < SITES["FirstBandMin"]:
        looped["candidates"] = [candidate(100), candidate(-(SITES["SpawnClearance"] + SITES["FirstBandMin"]) / 2, along=300)]
        looped["rng"] = Rng(10)
        check([s["along"] for s in pick(looped)] == [100.0, 300.0], "a looped route's spot clear of the spawn was refused")

    # A footprint that failed only when nothing that passed fits the slot.
    fallback = route(length=1000, count=3, seed=6)
    fallback["candidates"] = [candidate(150, footprint=False), candidate(110, source="Ring", open_="Any", headroom=False)]
    sites = pick(fallback)
    check(sites and sites[0]["along"] == 110.0, "a spot whose footprint failed beat one whose footprint passed")
    fallback["candidates"] = [candidate(150, footprint=False)]
    fallback["rng"] = Rng(6)
    sites = pick(fallback)
    check(sites and sites[0]["along"] == 150.0, "with nothing else, a spot whose footprint failed must still take the slot")

    # Something over the lamps (Sites' SKY): a covered spot is taken only when no clear one fits
    # the slot, yet before any whose footprint failed (a ledge, a wall in the box), and among
    # those open sky goes first. Each time the spot the score alone prefers is the worse one.
    sky = route(length=1000, count=3, seed=6)
    plain = dict(source="Ring", open_="Any", headroom=False)
    for cands, wanted, why in (
        ([candidate(150, covered=True), candidate(110, **plain)], 110.0, "a covered spot beat a clear one"),
        ([candidate(150, footprint=False), candidate(110, covered=True, **plain)], 110.0, "a failed footprint beat a covered spot whose footprint passed"),
        ([candidate(150, footprint=False, covered=True), candidate(110, footprint=False, **plain)], 110.0, "among failed footprints, a covered spot beat open sky"),
        ([candidate(150, covered=True)], 150.0, "with nothing else, a covered spot must still take the slot"),
    ):
        sky["candidates"] = cands
        sky["rng"] = Rng(6)
        sites = pick(sky)
        check(sites and sites[0]["along"] == wanted, why)

    # Penalties: a strict supply drop beats a cramped ring sample at the same distance.
    tie = route(length=1000, count=3, seed=7)
    tie["candidates"] = [candidate(120, source="Ring", open_="Relaxed"), candidate(121, z=40, source="SupplyDrop")]
    sites = pick(tie)
    check(sites and sites[0]["source"] == "SupplyDrop", "a cramped ring sample beat a supply drop at the same spot")

    # The author's markers: numbered first, in number order, then the rest by how far along.
    marked = {
        "spawn": (0.0, 0.0, 0.0),
        "flowLength": 600.0,
        "count": 5,
        "authored": True,
        "wallyPad": None,
        "rng": Rng(8),
        "candidates": [
            candidate(400, source="Spot", order=0),
            candidate(300, source="Spot", order=3),
            candidate(20, source="Spot", order=1),
            candidate(250, source="Spot", order=0),
            candidate(500, source="Spot", order=2, heading=(-1.0, 0.0, 0.0)),
        ],
    }
    sites = pick(marked)
    check([s["along"] for s in sites] == [20.0, 500.0, 300.0, 250.0, 400.0], f"markers in the wrong order: {[s['along'] for s in sites]}")
    check(sites[1]["heading"] == (-1.0, 0.0, 0.0), "a marker's front face did not set its tower's facing")
    marked["count"] = 2
    check(len(pick(marked)) == 2, "more markers than towers wanted must give only the towers wanted")
    many = dict(marked, count=9, candidates=[candidate(100 * i, source="Spot", order=i) for i in range(1, 8)])
    check(len(pick(many)) == TOWERS["MaxTowers"], "markers past MaxTowers must be left over")

    # The jitter: from the Random handed in, so the same seed picks the same sites.
    for seed in (11, 12, 13):
        a = pick(route(length=1000, count=4, seed=seed))
        b = pick(route(length=1000, count=4, seed=seed))
        check([s["along"] for s in a] == [s["along"] for s in b], f"seed {seed} picked two different sets of sites")
    seen = {tuple(s["along"] for s in pick(route(length=1000, count=4, seed=seed))) for seed in range(1, 40)}
    check(len(seen) > 1, "forty seeds picked the same sites: the jitter is not reaching the score")
    data = route(length=1000, count=4, seed=21)
    pick(data)
    check(all(0 <= d < SITES["Jitter"] for d in data["rng"].draws), "a jitter draw outside [0, Jitter)")


# ── the shared services' new reads ──────────────────────────────────────────


def shared_checks():
    common = {"isBoss": False, "isSpecial": False}
    special = {"isBoss": False, "isSpecial": True}
    boss = {"isBoss": True, "isSpecial": True}
    centre = (0.0, 0.0, 0.0)
    records = [
        {"kind": INFECTED["Common"], "definition": common, "root": (3.0, 0.0, 0.0)},
        {"kind": INFECTED["Common"], "definition": common, "root": (0.0, 9.0, 13.0)},
        {"kind": INFECTED["Common"], "definition": common, "root": (0.0, 11.0, 0.0)},  # too high
        {"kind": INFECTED["Common"], "definition": common, "root": (14.5, 0.0, 0.0)},  # outside
        {"kind": INFECTED["Common"], "definition": common, "root": (1.0, 0.0, 1.0), "dead": True},
        {"kind": INFECTED["Common"], "definition": common, "root": (1.0, 0.0, 1.0), "dormant": True},
        {"kind": INFECTED["Hunter"], "definition": special, "root": (0.0, 0.0, 2.0)},
        {"kind": INFECTED["Witch"], "definition": boss, "root": (2.0, 0.0, 0.0)},
        {"kind": INFECTED["Tank"], "definition": boss, "root": (-5.0, 0.0, 0.0)},
        {"kind": INFECTED["Metallic"], "definition": boss, "root": (-6.0, 0.0, 0.0)},
        {"kind": INFECTED["Common"], "definition": common, "root": None},
    ]
    found = count_near(records, centre, TOWERS["Radius"], TOWERS["RadiusHeight"])
    check(found == (2, 1, INFECTED["Tank"]), f"countNear saw {found}: two Commons, a Hunter and the first boss that is not a Witch")
    check(count_near(records[:8], centre, 14, 10)[2] is None, "countNear named a Witch as the boss in a ring")

    line = [(0.0, 0.0, 0.0), (10.0, 0.0, 0.0), (10.0, 0.0, 30.0)]
    check(point_at_flow(line, 5) == (5.0, 0.0, 0.0), "getPointAtFlow(5) is not halfway along the first segment")
    check(point_at_flow(line, 25) == (10.0, 0.0, 15.0), "getPointAtFlow(25) is not halfway along the second segment")
    check(point_at_flow(line, -50) == (0.0, 0.0, 0.0) and point_at_flow(line, 999) == (10.0, 0.0, 30.0), "getPointAtFlow does not clamp to the ends")
    check(point_at_flow(line[:1], 3) is None and point_at_flow([(1.0, 2.0, 3.0)] * 3, 1) is None, "getPointAtFlow answered on a map with no route")

    stats = luau.read(*STATS_PATH)
    blank = luau.body_of(stats, "local function blank()")
    check(
        blank is not None
        and luau.tight(blank + "\nend")
        == "local function blank(): {[string]: number} return {kills = 0, specialKills = 0, bossKills = 0, "
        "headshots = 0, shots = 0, hits = 0, damageDealt = 0, shotgunDamage = 0, damageTaken = 0, friendlyFire = 0, "
        "revives = 0, frees = 0, saves = 0, covers = 0, heals = 0, healed = 0, incaps = 0, downs = 0, deaths = 0, bonus = 0} end",
        "StatsService's blank() changed: a snapshot must keep exactly its twenty counters (Campaign's "
        "`lights` is credited lazily, never blanked in)",
    )
    code = luau.code_of(stats)
    check(
        re.search(r"local CREDITABLE = table\.freeze\(\{ lights = true, heals = true, bonus = true, hushes = true, stages = true \}\)", code) is not None,
        "StatsService.credit's allow-list must be { lights = true, heals = true, bonus = true, hushes = true, stages = true } and nothing else",
    )
    check(
        re.search(r"function StatsService:credit\(.*?if not CREDITABLE\[key\]", code) is not None,
        "StatsService:credit no longer refuses a key off its allow-list",
    )


# ── the guards ──────────────────────────────────────────────────────────────

# Each public read of CampaignService, and the neutral answer it opens with
# outside a Campaign round (tight text, so a regex over one line).
NEUTRAL = (
    ("onPrep", r"function CampaignService:onPrep\(\) if not campaignRound\(\) then return end"),
    ("getClause", r"function CampaignService:getClause\(\): string\? if not live\(\) then return nil end"),
    ("getRespawnCFrame", r"function CampaignService:getRespawnCFrame\(slot: number\): CFrame\? if not live\(\) then return nil end"),
    ("getPressureScale", r"function CampaignService:getPressureScale\(\): \(number, number\) if not live\(\) then return 1, 1 end"),
    ("onFinaleSurvived", r"function CampaignService:onFinaleSurvived\(\) local round = campaignRound\(\) if not round then return end"),
    ("resolve", r"function CampaignService:resolve\(victory: boolean, elapsed: number\?\): CampaignVerdict\? if not live\(\) then return nil end"),
    ("isCutscene", r"function CampaignService:isCutscene\(\): boolean if not live\(\) then return false end"),
    ("isActive", r"function CampaignService:isActive\(\): boolean return live\(\) end"),
    ("getState", r'function CampaignService:getState\(\): string return if live\(\) then \(context :: Ctx\)\.state else "" end'),
    (
        "getSkyElapsed",
        r'function CampaignService:getSkyElapsed\(elapsed: number, total: number\): number if not live\(\) or typeof\(elapsed\) ~= "number" '
        r'or typeof\(total\) ~= "number" then return elapsed end',
    ),
    ("refusesEvent", r"function CampaignService:refusesEvent\(intensity: number\): boolean if not live\(\) then return false end"),
    ("getLitPositions", r"function CampaignService:getLitPositions\(\): \{Vector3\} local positions = \{\} if not live\(\) then return positions end"),
    ("canPowerOn", r'function CampaignService:canPowerOn\(target: Instance\): boolean if not live\(\) or \(context :: Ctx\)\.state ~= "Unlocked"'),
    ("onPowerOn", r"function CampaignService:onPowerOn\(player: Player, target: Instance\) if not self:canPowerOn\(target\) then return end"),
    ("getVerdict", r"function CampaignService:getVerdict\(\): CampaignVerdict\? if not campaignRound\(\) or not context then return nil end"),
    ("hasEscaped", r"function CampaignService:hasEscaped\(player: Player\): boolean local verdict = self:getVerdict\(\) if not verdict"),
)
# And what those lean on.
GATES = (
    (
        r"local function campaignRound\(\): any\? local round = Registry\.find\(\"RoundService\"\).*?"
        r"return if ok and mode == CAMPAIGN then round else nil end",
        "campaignRound() must answer nil unless RoundService is running a Campaign round",
    ),
    (
        r"local function live\(\): boolean return context ~= nil and context\.active and campaignRound\(\) ~= nil end",
        "live() must need an armed context AND a Campaign round",
    ),
    (
        r"RunService\.Heartbeat:Connect\(function\(dt\) if not context or not context\.active then accumulator = 0 return end.*?"
        r"if Workspace:GetAttribute\(GA\.Paused\) == true or not campaignRound\(\) then return end",
        "the tick must do nothing outside an armed Campaign round, or while the round is paused",
    ),
    (
        r"local function teardown\(\) local ctx = context if not ctx or not ctx\.active then return end",
        "teardown must touch nothing unless a Campaign prep armed it, so a Classic or Versus round ending "
        "(even on a server that once ran Campaign) never resets Campaign's pieces",
    ),
    (
        r"local function clearGame\(name: string, neutral: any\) local current = Workspace:GetAttribute\(name\) "
        r"if current ~= nil and current ~= neutral then",
        "clearGame must leave unset attributes unset, so a Classic server never gains an FL_Campaign attribute",
    ),
    (
        r'for _, tower in ctx\.towers do if tower\.state == "Kindling" and \(\(tower\.workers or 0\) > 0 or '
        r"tower\.isTarget\) then return true end end",
        "refusesEvent must turn heavy events down while a tower is being lit, and only then: the target from its "
        "first progress until it is lit (E1), a relight only while a crew works it (progress never decays, so an "
        "abandoned relight would keep them away for the rest of the round)",
    ),
    (
        r"Remotes\.Event\.CampaignBeat:FireAllClients\(payload\)",
        "CampaignService no longer fires CampaignBeat (remotes.py and the card need the sender)",
    ),
    (
        r'local function healArrow\(\) if arrowLabel ~= nil and \(Workspace:GetAttribute\(GA\.WaypointLabel\) or ""\) == "" '
        r"then refreshArrow\(true\) end end",
        "healArrow must put Campaign's arrow back only when the screen has none (an empty label) and Campaign had one "
        "up: a loot room's arrow keeps the screen until the next breather (T15), and EVAC is never written over",
    ),
    (
        r"beginTowers\(true\) end healArrow\(\) return end .*?publish\(\) healArrow\(\) end",
        "step() no longer heals the arrow in the prep and after each publish: PuzzleService's round-start clear "
        "would leave the team with no arrow to light tower 1",
    ),
)
# Towers.build's tail: a throw after the pads are reserved and the model is parented takes
# both down before it reaches buildTowers' pcall (tight text, so a plain substring).
TOWER_GUARDS = (
    (
        "local finished, why = pcall(function() setAttribute(model, TA.Index, index) "
        "setAttribute(model, TA.Radius, radius) Towers.apply(tower) end) "
        "if not finished then Towers.destroy(tower) error(why, 0) end return tower end",
        "Towers.build no longer takes a half-built tower down and rethrows: a throw there would leave its model in "
        "FL_Campaign.Towers and its item pads reserved for every later round, Classic included",
    ),
    (
        "local radius = if indoors then CampaignConfig.Maze.Radius else TOWERS.Radius",
        "Towers.build gives a light tower some other circle than TOWERS.Radius, or a work light another than Maze.Radius",
    ),
)


def block_at(code, start):
    """The Luau block opening at `start` (an `if`, `for`, `while` or `function`), to its own `end`.
    Counts openers against `end` word by word, which holds for the statement blocks it is used
    on (an if-EXPRESSION has no `end`, so none may sit inside the block being measured)."""
    depth = 0
    for match in re.finditer(r"\b(if|for|while|function|end)\b", code[start:]):
        depth += -1 if match.group(1) == "end" else 1
        if depth == 0:
            return code[start:start + match.end()]
    return code[start:]


def guard_checks():
    code = luau.tight(luau.read(*SERVICE_PATH))
    for name, pattern in NEUTRAL:
        check(
            re.search(pattern, code) is not None,
            f"CampaignService:{name} no longer opens with its neutral answer outside a Campaign round (R1): every caller "
            f"relies on it instead of checking the mode itself",
        )
    for pattern, what in GATES:
        check(re.search(pattern, code) is not None, f"CampaignService: {what}")
    towers = luau.tight(luau.read(*TOWERS_PATH))
    for snippet, what in TOWER_GUARDS:
        check(snippet in towers, f"Towers: {what}")

    # The first lighting alone credits the workers and drops the cache: both calls live inside
    # `if not relit then ... end` and nowhere else (a relight is the same tower again).
    opener = re.search(r"local relit = tower\.relight .*?(if not relit then )", code)
    first_only = block_at(code, opener.start(1)) if opener else ""
    for call, what in ((r"Towers\.dropCache\(", "drops the cache"), (r'"StatsService", "credit"', "credits the workers")):
        check(
            len(re.findall(call, code)) == 1 and re.search(call, first_only) is not None,
            f"CampaignService {what} outside the first lighting's `if not relit then` block: only a first lighting may",
        )


def fold(name):
    """MapConfig.folderMatches' fold (ModelKit.fold): case, spaces, punctuation, one trailing 's'."""
    folded = re.sub(r"[^0-9a-z]", "", name.lower())
    if len(folded) > 1 and folded.endswith("s"):
        folded = folded[:-1]
    return folded


def name_checks():
    names = set()
    placed = MODELS["PlacedTowerName"]
    for n in range(1, TOWERS["MaxTowers"] + 1):
        names.add(placed.replace("%d", str(n)))
        names.add(placed.replace("%d", str(n)) + " Ring")
        names.add(f"{MODELS['TowerSpot']} {n}")
    for key in ("LightTower", "TowerSpot", "Base", "Lamp", "Strobe", "Panel", "FinaleBeacon", "RedBeaconLight", "PowerSwitch", "HelicopterPad", "Helicopter"):
        names.add(MODELS[key])
    towers = luau.read(*TOWERS_PATH)
    names |= set(re.findall(r'\.Name = "([^"]+)"', towers))
    names |= set(re.findall(r'holderPart\("([^"]+)"', towers))
    sites = luau.read(*SITES_PATH)
    names |= {"Site " + source for source in SITES["SourcePenalty"]} | set(re.findall(r'\.Name = "([^"]+)"', sites))
    model = luau.read(*MODEL_PATH)
    names |= set(re.findall(r'^\t\{ "([^"]+)",', model, re.M)) | set(re.findall(r'^\t\t"([^"]+)",\n', model, re.M))
    # Crossroads' beacon puzzle finds its four by name (PuzzleConfig.beaconName: object and a number).
    puzzle = luau.read(*PUZZLE_PATH)
    spec = re.search(r'beacons = table\.freeze\(\{\s*object = "([^"]+)",\s*count = (\d+),', puzzle)
    if not check(spec is not None, "PuzzleConfig's Crossroads beacons are no longer `object = ..., count = ...`; update this name test"):
        return
    taken = {fold(f"{spec.group(1)} {n}") for n in range(1, int(spec.group(2)) + 1)}
    check(taken == {fold(f"Beacon {n}") for n in range(1, 5)}, f"Crossroads' beacons are now {sorted(taken)}; the plan's name test is Beacon 1..4")
    for name in sorted(names):
        check(
            fold(name) not in taken and not re.fullmatch(r"beacon\d+", fold(name)),
            f"{name!r} folds to {fold(name)!r}, which is a Crossroads puzzle beacon's name: PuzzleService would take it for one",
        )
    check(len(names) > 30, f"the name test found only {len(names)} names to check; its patterns stopped matching")
    for key, text in list(COPY.items()) + list(CUTSCENE_LINES.items()):
        check("beacon" not in str(text).lower(), f"Copy.{key} says \"beacon\" on screen: {text!r} (the radio mast is never called one)")


def pin_checks():
    files = {}
    for path, header, ported_as, expected in LUAU_PORTED:
        source = files.setdefault(path, luau.read(*path))
        body = luau.body_of(source, header)
        if not check(body is not None, f"{'/'.join(path)} has no `{header}`, which this script ports as {ported_as}()"):
            continue
        actual = luau.tight(body + "\nend")
        check(
            actual == expected,
            f"{'/'.join(path)}'s {header[:-1]} is no longer the code this script ports as {ported_as}(), so nothing "
            f"here vouches for it: port the change to {ported_as}() and copy its new text (--pins) into LUAU_PORTED. "
            f"{first_difference(expected, actual)}",
        )
    check(len(LUAU_PORTED) >= 17, f"LUAU_PORTED holds {len(LUAU_PORTED)} functions; every port above needs its pin")


def first_difference(expected, actual):
    at = next((i for i, (a, b) in enumerate(zip(expected, actual)) if a != b), min(len(expected), len(actual)))
    low = max(at - 40, 0)
    return f"The port has …{expected[low:at + 50]}… where the Luau has …{actual[low:at + 50]}…"


PIN_SOURCES = (
    (CAMPAIGN_PATH, "function CampaignConfig.perRoster(", "per_roster"),
    (CAMPAIGN_PATH, "function CampaignConfig.crewRate(", "crew_rate"),
    (TOWERS_PATH, "function Towers.workSeconds(", "work_seconds"),
    (TOWERS_PATH, "function Towers.hostiles(", "hostiles"),
    (TOWERS_PATH, "function Towers.step(", "step"),
    (TOWERS_PATH, "function Towers.outCount(", "out_count"),
    (TOWERS_PATH, "function Towers.pressure(", "pressure"),
    (TOWERS_PATH, "function Towers.skyShift(", "sky_shift"),
    (SITES_PATH, "local function flatUnit(", "flat_unit"),
    (SITES_PATH, "function Sites.targets(", "targets"),
    (SITES_PATH, "local function siteOf(", "site_of"),
    (SITES_PATH, "local function headingFrom(", "heading_from"),
    (SITES_PATH, "local function pickAuthored(", "pick_authored"),
    (SITES_PATH, "local function fits(", "fits"),
    (SITES_PATH, "local function scoreOf(", "score_of"),
    (SITES_PATH, "function Sites.pick(", "pick"),
    (INFECTED_PATH, "function InfectedService:countNear(", "count_near"),
    (LEVEL_PATH, "function LevelService:getPointAtFlow(", "point_at_flow"),
)


def print_pins():
    print("LUAU_PORTED = (")
    for path, header, ported_as in PIN_SOURCES:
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
    try:
        config_checks()
        capture_checks()
        contest_checks()
        knock_checks()
        overrun_checks()
        relight_checks()
        pressure_checks()
        site_checks()
        shared_checks()
        guard_checks()
        name_checks()
        pin_checks()
    except (ConfigError, OSError, KeyError, ValueError, AttributeError, IndexError, TypeError) as err:
        problems.append(f"could not read what this checks: {type(err).__name__}: {err}")

    if problems:
        print("campaign towers: FAILED", file=sys.stderr)
        for problem in problems:
            print(f"  - {problem}", file=sys.stderr)
        return 1

    base = TOWERS["BaseSeconds"]
    print(
        f"campaign towers: capture is BaseSeconds {base[0]}-{base[-1]}s x crew for every roster and crew 1-8; "
        f"the ring blocks at {TOWERS['ContestBase']} + workers and never decays; knocks at {TOWERS['KnockSeconds']}s, "
        f"overruns at {TOWERS['OverrunSeconds']}s, relights at x{TOWERS['RelightFactor']}; the dark caps at "
        f"{1 + TOWERS['DarkCap']:.2f}; sites in route order, spaced and hopped right, markers first, seeded; "
        f"{len(LUAU_PORTED)} ports pinned and every neutral answer and guard holds"
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
