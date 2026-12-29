#!/usr/bin/env python3
"""
campaign_ladder: Campaign's wave ladder, checked against the real config,
and the Classic and Versus paths the Campaign edits must leave alone.

    python3 -I scripts/campaign_ladder.py

It ports src/server/Round/Campaign/Ladder.lua function for function (rowFor,
stageOf, extend, build, finale) and runs the port against GameModeConfig and
CampaignConfig as they are written, so what it checks is the schedule the
round plays:

  * rungs 1 to 14 are GameModeConfig.Waves[1..14] field for field, but for the
    four CampaignConfig.Ladder changes: each lasts Longer times Classic's, to
    the second and breathers included, and has its specials later and fewer;
  * the stage (FL_WaveIndex) never passes StageCap before the finale, so the
    wave bonus, wave XP, quests, events, sleepers and joining all see a number
    in Classic's range however long a team stalls;
  * overtime stays inside its caps and gets harder (never easier) wave by
    wave, with a plain Tank on every OvertimeTankEvery-th overtime wave and no
    substitute or pack;
  * the schedule stays contiguous and monotonic through every extension, and
    RoundService's extension rule never lets a hitch of up to ExtendWhenLeft
    phases run the ladder dry;
  * the finale is three back-to-back waves summing to 150 s (60 with
    QuickTest) on stages 13, 14 and 15, the last on Classic's last wave index,
    wherever it replaces the ladder;
  * the three spellings of the mode name agree, and the config numbers the
    round leans on (the no-clock horizon, the event clock cap, the cutscene
    watchdog) still make sense against the config they are measured against.

A port vouches only for the code it was ported from, so each function of
Ladder.lua is also held to the exact Luau the port was written from (comments
and line wrapping aside, see LUAU_PORTED): change one without the other and
this fails, rather than passing on a Python copy of a rule the game no longer
plays.

Then the Classic invariants (the build plan's section 15.5): RoundService still
holds every Classic objective line and callout verbatim, each in the arm of its
`mode == CAMPAIGN` branch that Classic takes, the unconditional Victory at the
schedule's end, Classic's fifteen-minute clock and the Classic-only modifier
roll; and every Campaign edit to a shared system is still behind its guard (in
RoundService every branch and every Campaign-only method's refusal, see
ROUND_GUARDS, and in WaveController and OverlayController the HUD's, see
WAVE_HUD_GUARDS and OVERLAY_GUARDS), so Classic and Versus are untouched. Checking the code as text
is crude, but it is what fails the build the day somebody drops a guard, and
Studio is the only other place that would notice.

And three edits the Campaign wire-up made to systems every mode plays, each held
in the function that makes it (SHARED_GUARDS): the Emergency Broadcast leaves
every script that says nobody is coming (deniesTransport) out of a Campaign
round, where a chopper does come; the vault's cash pile is found, and kept out
of a blast's reach, by each of its aliases as well as its object name; and the
objective line drops in only when the objective changes, and under Reduce Motion
fades in where it rests instead. With the two configs they lean on: every
EventConfig broadcast whose words deny transport is flagged, and Campaign keeps
at least one; and every PuzzleConfig stockpile row takes both spellings of the
pile, Dollar Stackpile and Dollar Stockpile, as its object or an alias, folded
as MapConfig.folderMatches folds names (ported and pinned, see MAP_PORTED).

Nothing here reads CampaignConfig.Enabled: the ladder is the same switched on
or off. Needs only Python 3, and runs isolated (python3 -I), as check.sh runs
it.
"""
import math
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)


def read(*parts):
    with open(os.path.join(ROOT, *parts), encoding="utf-8") as handle:
        return handle.read()


GAME_MODE_PATH = ("src", "shared", "Config", "GameModeConfig.lua")
CAMPAIGN_PATH = ("src", "shared", "Config", "CampaignConfig.lua")
MAP_PATH = ("src", "shared", "Config", "MapConfig.lua")
EVENT_PATH = ("src", "shared", "Config", "EventConfig.lua")
ENUMS_PATH = ("src", "shared", "Enums", "init.lua")
LADDER_PATH = ("src", "server", "Round", "Campaign", "Ladder.lua")
ROUND_PATH = ("src", "server", "Round", "RoundService.lua")
EXTRACTION_PATH = ("src", "server", "Round", "ExtractionService.lua")
PUZZLE_PATH = ("src", "server", "Level", "PuzzleService.lua")
EVENTS_PATH = ("src", "server", "Events", "RandomEventDirector.lua")
ATMOSPHERE_PATH = ("src", "server", "Level", "AtmosphereService.lua")
SLEEPER_PATH = ("src", "server", "Director", "SleeperService.lua")
PAUSE_PATH = ("src", "server", "Round", "PauseService.lua")
WAVE_HUD_PATH = ("src", "client", "UI", "WaveController.lua")
OVERLAY_PATH = ("src", "client", "UI", "OverlayController.lua")
BROADCAST_PATH = ("src", "server", "Events", "Events", "EmergencyBroadcast.lua")
DESTRUCTION_PATH = ("src", "server", "Level", "DestructionService.lua")
PUZZLE_CONFIG_PATH = ("src", "shared", "Config", "PuzzleConfig.lua")
HUD_PATH = ("src", "client", "UI", "HudController.lua")


# ── a small reader for Luau table constructors ──────────────────────────────
#
# Enough of the language for the config tables this reads: numbers, strings,
# booleans, nil, nested tables, dotted names, calls (table.freeze(x) is x) and
# + - * / arithmetic. Anything else is a ConfigError naming where it stopped,
# rather than a guess.


class ConfigError(Exception):
    pass


class Sym(str):
    """A dotted name that resolved to nothing this reader knows (Enum.KeyCode.F8)."""


class Call:
    def __init__(self, name, args):
        self.name, self.args = name, args

    def __repr__(self):
        return f"{self.name}({', '.join(map(repr, self.args))})"


_TOKEN = re.compile(
    r"""
    (?P<space>\s+)
    |(?P<longcomment>--\[(?P<level>=*)\[.*?\](?P=level)\])
    |(?P<comment>--[^\n]*)
    |(?P<longstring>\[(?P<slevel>=*)\[.*?\](?P=slevel)\])
    |(?P<string>"(?:[^"\\\n]|\\.)*"|'(?:[^'\\\n]|\\.)*')
    |(?P<number>0[xX][0-9a-fA-F_]+|(?:\d[\d_]*(?:\.\d*)?|\.\d+)(?:[eE][+-]?\d+)?)
    |(?P<name>[A-Za-z_]\w*)
    |(?P<op>::|\.\.\.|\.\.|==|~=|<=|>=|//|->|\S)
    """,
    re.S | re.X,
)
_KINDS = ("space", "longcomment", "comment", "longstring", "string", "number", "name", "op")


def tokens(text, start=0):
    """(kind, value, start, end) for every token from `start`, comments and spaces included."""
    pos = start
    while pos < len(text):
        match = _TOKEN.match(text, pos)
        if not match:
            raise ConfigError(f"cannot read {text[pos:pos + 30]!r}")
        kind = next(k for k in _KINDS if match.group(k) is not None)
        yield kind, match.group(0), match.start(), match.end()
        pos = match.end()


def unquote(literal):
    body = literal[1:-1]
    out, index = [], 0
    escapes = {"n": "\n", "t": "\t", "r": "\r", "\\": "\\", '"': '"', "'": "'"}
    while index < len(body):
        char = body[index]
        if char == "\\" and index + 1 < len(body):
            out.append(escapes.get(body[index + 1], body[index + 1]))
            index += 2
            continue
        out.append(char)
        index += 1
    return "".join(out)


def number(literal):
    literal = literal.replace("_", "")
    if literal.lower().startswith("0x"):
        return int(literal, 16)
    if re.fullmatch(r"\d+", literal):
        return int(literal)
    return float(literal)


class Parser:
    def __init__(self, toks, resolve):
        self.toks = [(k, v) for k, v, _, _ in toks if k not in ("space", "comment", "longcomment")]
        self.at = 0
        self.resolve = resolve

    def peek(self, ahead=0):
        index = self.at + ahead
        return self.toks[index] if index < len(self.toks) else (None, None)

    def take(self, value=None):
        token = self.peek()
        if token[0] is None or (value is not None and token[1] != value):
            raise ConfigError(f"expected {value!r}, found {token[1]!r}")
        self.at += 1
        return token

    def expression(self):
        left = self.term()
        while self.peek()[1] in ("+", "-"):
            op = self.take()[1]
            right = self.term()
            left = left + right if op == "+" else left - right
        return left

    def term(self):
        left = self.unary()
        while self.peek()[1] in ("*", "/"):
            op = self.take()[1]
            right = self.unary()
            left = left * right if op == "*" else left / right
        return left

    def unary(self):
        if self.peek()[1] == "-":
            self.take()
            return -self.unary()
        return self.primary()

    def primary(self):
        kind, value = self.peek()
        if kind == "number":
            self.take()
            return number(value)
        if kind == "string":
            self.take()
            return unquote(value)
        if kind == "name":
            self.take()
            if value in ("true", "false"):
                return value == "true"
            if value == "nil":
                return None
            name = value
            while self.peek()[1] in (".", ":") and self.peek(1)[0] == "name":
                self.take()
                name += "." + self.take()[1]
            if self.peek()[1] == "(":
                self.take("(")
                args = []
                while self.peek()[1] != ")":
                    args.append(self.expression())
                    if self.peek()[1] == ",":
                        self.take()
                self.take(")")
                if name == "table.freeze" and args:
                    return args[0]
                return Call(name, args)
            return self.resolve(name)
        if value == "{":
            return self.table()
        if value == "(":
            self.take()
            inner = self.expression()
            self.take(")")
            return inner
        raise ConfigError(f"cannot read a value at {value!r}")

    def table(self):
        self.take("{")
        array, record = [], {}
        while self.peek()[1] != "}":
            kind, value = self.peek()
            if value == "[":
                self.take()
                key = self.expression()
                self.take("]")
                self.take("=")
                record[key] = self.expression()
            elif kind == "name" and self.peek(1)[1] == "=":
                self.take()
                self.take("=")
                record[value] = self.expression()
            else:
                array.append(self.expression())
            if self.peek()[1] in (",", ";"):
                self.take()
            elif self.peek()[1] != "}":
                raise ConfigError(f"expected ',' or '}}', found {self.peek()[1]!r}")
        self.take("}")
        if not record:
            return array
        for index, item in enumerate(array, start=1):
            record[index] = item
        return record


def resolver(enums):
    def resolve(name):
        parts = name.split(".")
        if len(parts) == 3 and parts[0] == "Enums" and parts[1] in enums:
            values = enums[parts[1]]
            if parts[2] not in values:
                raise ConfigError(f"{name} is not an enum value")
            return values[parts[2]]
        return Sym(name)

    return resolve


def table_after(text, marker, resolve):
    """The table constructor that starts at the first '{' of `marker`."""
    at = text.find(marker)
    if at < 0:
        raise ConfigError(f"{marker!r} not found")
    start = text.index("{", at)
    collected, depth = [], 0
    for token in tokens(text, start):
        collected.append(token)
        if token[1] == "{":
            depth += 1
        elif token[1] == "}":
            depth -= 1
            if depth == 0:
                break
    return Parser(collected, resolve).table()


def block_after(text, marker):
    """The source of the table constructor that starts at the first '{' of `marker`."""
    at = text.find(marker)
    if at < 0:
        raise ConfigError(f"{marker!r} not found")
    start, depth = text.index("{", at), 0
    for _, value, _, end in tokens(text, start):
        if value == "{":
            depth += 1
        elif value == "}":
            depth -= 1
            if depth == 0:
                return text[start:end]
    raise ConfigError(f"{marker!r} never closes")


def numbers_in(text, marker, *keys):
    """Top-level `Key = <number>,` fields of one table, read alone: the rest of the
    table can hold anything (it is not this script's to read)."""
    block = block_after(text, marker)
    out = {}
    for key in keys:
        match = re.search(rf"^\t{key} = (-?[\d.]+),", block, re.M)
        if not match:
            raise ConfigError(f"{key} not found in {marker!r}")
        out[key] = number(match.group(1))
    return out


def scalar_string(text, name):
    match = re.search(rf'^{re.escape(name)} = "([^"]*)"', text, re.M)
    if not match:
        raise ConfigError(f"{name} = \"...\" not found")
    return match.group(1)


def code_of(text):
    """The source with its comments blanked and every run of whitespace one space."""
    out, last = [], 0
    for kind, _, start, end in tokens(text):
        if kind in ("comment", "longcomment"):
            out.append(text[last:start])
            out.append(" ")
            last = end
    out.append(text[last:])
    return re.sub(r"\s+", " ", "".join(out))


def tight(text):
    """code_of, and blind to how stylua wraps a line as well: no space just inside a
    bracket and no trailing comma before a closing one, so a call or a table folded onto
    one line or spread over several reads the same."""
    code = code_of(text)
    code = re.sub(r"([(\[{]) ", r"\1", code)
    code = re.sub(r" ([)\]}])", r"\1", code)
    code = re.sub(r",\s*([)\]}])", r"\1", code)
    return code.strip()


def body_of(text, header):
    """A top-level function, from its header to the `end` in column 0 that closes it."""
    start = text.find(header)
    if start < 0:
        return None
    end = text.find("\nend\n", start)
    return text[start:end if end >= 0 else len(text)]


# ── the config, read from the Luau ──────────────────────────────────────────

try:
    GM = read(*GAME_MODE_PATH)
    CC = read(*CAMPAIGN_PATH)
    MC = read(*MAP_PATH)
    EC = read(*EVENT_PATH)

    ENUMS = {"Infected": table_after(read(*ENUMS_PATH), "Enums.Infected = table.freeze({", lambda name: Sym(name))}
    RESOLVE = resolver(ENUMS)

    WAVES = table_after(GM, "GameModeConfig.Waves = {", RESOLVE)
    CLASSIC = table_after(GM, "GameModeConfig.Classic = table.freeze({", RESOLVE)
    MODES = table_after(GM, "GameModeConfig.Modes = table.freeze({", RESOLVE)
    GM_CAMPAIGN_BLOCK = GM[GM.find("GameModeConfig.Campaign = table.freeze({") :]
    GM_CAMPAIGN_BLOCK = GM_CAMPAIGN_BLOCK[: GM_CAMPAIGN_BLOCK.find("\n})")]

    LADDER = table_after(CC, "CampaignConfig.Ladder = table.freeze({", RESOLVE)
    CLOCK = table_after(CC, "CampaignConfig.Clock = table.freeze({", RESOLVE)
    FINALE = numbers_in(CC, "CampaignConfig.Finale = table.freeze({", "QuickWaveSeconds")
    FINALE_WAVES = table_after(CC, "CampaignConfig.FinaleWaves = table.freeze({", RESOLVE)
    # FIND THE WAY OUT's three waves, laid over those (Ladder.finale's `over`).
    DOOR_WAVES = table_after(CC[CC.find("CampaignConfig.Door = table.freeze({") :], "Waves = table.freeze({", RESOLVE)
    CUTSCENE = numbers_in(
        CC,
        "CampaignConfig.Cutscene = table.freeze({",
        "Duration",
        "ServerGrace",
        "Watchdog",
        "LateSeat",
        "BlackWait",
        "BlackHold",
        "HoldFade",
    )
    EVENTS = table_after(CC, "CampaignConfig.Events = table.freeze({", RESOLVE)

    CAMPAIGN_MODE = scalar_string(CC, "CampaignConfig.Mode")
    MAP_CAMPAIGN_MODE = scalar_string(MC, "MapConfig.CampaignMode")

    NO_START_AFTER = int(re.search(r"^EventConfig\.NoStartAfter = (\d+)", EC, re.M).group(1))
    EVENT_MAX_TIMES = [int(v) for v in re.findall(r"^\s+maxTime = (\d+),", EC, re.M)]

    PREP = CLASSIC["PrepDuration"]
    TANK = ENUMS["Infected"]["Tank"]
    WAVE_COUNT = len(WAVES)
except (ConfigError, OSError, KeyError, ValueError, AttributeError, IndexError, TypeError) as err:
    print(f"campaign ladder: FAILED\n  - could not read the config this checks: {type(err).__name__}: {err}", file=sys.stderr)
    sys.exit(1)


# ── the port of Ladder.lua ──────────────────────────────────────────────────
#
# Every function below is a line-for-line port of the Luau one named beside it,
# and LUAU_PORTED is that Luau exactly as this port was written from it (comments
# dropped, spacing collapsed: see tight). A port can only vouch for the Luau it
# was ported from, so invariant_checks fails the build the moment a function in
# Ladder.lua stops reading as its entry here, comments aside. Changing the ladder
# is changing both: the Luau, the Python beside it, and the entry.

LUAU_PORTED = (
    (
        "local function ladderRow(",
        "ladder_row",
        "local function ladderRow(rung: number): any "
        "local row = table.clone(GameModeConfig.Waves[math.max(rung, 1)]) "
        "row.duration = CampaignConfig.waveSeconds(row.duration) "
        "row.breather = CampaignConfig.waveSeconds(row.breather) "
        "row.specialInterval *= LADDER.SpecialsLater "
        "if row.maxSpecialsAlive > 1 then "
        "row.maxSpecialsAlive = math.max(row.maxSpecialsAlive - LADDER.SpecialsFewer, 1) end "
        "return table.freeze(row) end",
    ),
    (
        "local function overtimeRow(",
        "overtime_row",
        "local function overtimeRow(rung: number): any local base = Ladder.rowFor(LADDER.Rows) "
        "local k = rung - LADDER.Rows local tank = k % LADDER.OvertimeTankEvery == 0 "
        "local row = table.clone(base) row.name = LADDER.OvertimeName "
        "row.populationScale = base.populationScale "
        "* (1 + math.min(LADDER.OvertimePopulationStep * k, LADDER.OvertimePopulationCap)) "
        "row.spawnRateScale = base.spawnRateScale * (1 + math.min(LADDER.OvertimeSpawnStep * k, LADDER.OvertimeSpawnCap)) "
        "row.maxSpecialsAlive = base.maxSpecialsAlive "
        "+ math.min(math.floor(k / LADDER.OvertimeSpecialEvery), LADDER.OvertimeSpecialCap) "
        "row.specialInterval = math.max(base.specialInterval - LADDER.OvertimeIntervalStep * k, "
        "LADDER.OvertimeIntervalFloor) "
        "row.bosses = table.freeze(if tank then {Enums.Infected.Tank} else {}) row.bossPool = nil "
        "row.bossPoolChance = nil row.bossPack = false row.witchChance = nil "
        "row.announcement = if tank then LADDER.OvertimeTankAnnouncement else LADDER.OvertimeAnnouncement "
        "return table.freeze(row) end",
    ),
    (
        "function Ladder.rowFor(",
        "row_for",
        "function Ladder.rowFor(rung: number): any local row = rows[rung] "
        "if not row then row = if rung <= LADDER.Rows then ladderRow(rung) else overtimeRow(rung) "
        "rows[rung] = row end return row end",
    ),
    (
        "function Ladder.stageOf(",
        "stage_of",
        "function Ladder.stageOf(rung: number): number return math.min(rung, LADDER.StageCap) end",
    ),
    (
        "function Ladder.extend(",
        "extend",
        "function Ladder.extend(schedule: {Entry}, count: number) local last = schedule[#schedule] "
        "if not last or last.finale ~= nil then return end local rung = last.rung or 0 local at = last.endsAt "
        "for _ = 1, math.max(math.floor(count), 0) do rung += 1 local wave = Ladder.rowFor(rung) "
        "local stage = Ladder.stageOf(rung) table.insert(schedule, {phase = Ladder.PHASE.Active, "
        "index = stage, rung = rung, wave = wave, startsAt = at, endsAt = at + wave.duration, finale = nil, "
        "campaign = true}) at += wave.duration if wave.breather > 0 then table.insert(schedule, "
        "{phase = Ladder.PHASE.Breather, index = stage, rung = rung, wave = wave, startsAt = at, "
        "endsAt = at + wave.breather, finale = nil, campaign = true}) at += wave.breather end end end",
    ),
    (
        "function Ladder.build(",
        "build",
        "function Ladder.build(prepDuration: number): {Entry} local schedule: {Entry} = {{phase = "
        "Ladder.PHASE.Prep, index = 0, rung = 0, wave = nil, startsAt = 0, endsAt = prepDuration, "
        "finale = nil, campaign = true}} Ladder.extend(schedule, LADDER.Rows + LADDER.BuildAhead) "
        "return schedule end",
    ),
    (
        "function Ladder.finale(",
        "finale",
        "function Ladder.finale(at: number, quick: boolean?, afterRung: number?, over: {any}?): {Entry} "
        "local entries: {Entry} = {} local start = at local rung = afterRung or 0 "
        "for order, row in CampaignConfig.FinaleWaves do local wave: any = row "
        "local other = if over then over[order] else nil if other then wave = table.clone(row) "
        "wave.signalName, wave.signalAnnouncement = nil, nil "
        "wave.bossTier, wave.bossPool, wave.bossPoolChance = nil, nil, nil "
        "for field, value in other do wave[field] = value end end if quick then "
        "wave = table.clone(wave) wave.duration = CampaignConfig.Finale.QuickWaveSeconds end "
        "table.insert(entries, {phase = Ladder.PHASE.Active, index = math.max(row.index, Ladder.stageOf(rung)), "
        "rung = rung + order, "
        "wave = wave, startsAt = start, endsAt = start + wave.duration, finale = order, campaign = true}) "
        "start += wave.duration end return entries end",
    ),
)

PHASE = {"Prep": "Prep", "Active": "Active", "Breather": "Breather"}
_rows = {}


def wave_seconds(seconds):
    return math.floor(seconds * LADDER["Longer"] + 0.5)


def ladder_row(rung):
    row = dict(WAVES[max(rung, 1) - 1])
    row["duration"] = wave_seconds(row["duration"])
    row["breather"] = wave_seconds(row["breather"])
    row["specialInterval"] *= LADDER["SpecialsLater"]
    if row["maxSpecialsAlive"] > 1:
        row["maxSpecialsAlive"] = max(row["maxSpecialsAlive"] - LADDER["SpecialsFewer"], 1)
    return row


def overtime_row(rung):
    base = row_for(LADDER["Rows"])
    k = rung - LADDER["Rows"]
    tank = k % LADDER["OvertimeTankEvery"] == 0
    row = dict(base)
    row["name"] = LADDER["OvertimeName"]
    row["populationScale"] = base["populationScale"] * (
        1 + min(LADDER["OvertimePopulationStep"] * k, LADDER["OvertimePopulationCap"])
    )
    row["spawnRateScale"] = base["spawnRateScale"] * (
        1 + min(LADDER["OvertimeSpawnStep"] * k, LADDER["OvertimeSpawnCap"])
    )
    row["maxSpecialsAlive"] = base["maxSpecialsAlive"] + min(
        math.floor(k / LADDER["OvertimeSpecialEvery"]), LADDER["OvertimeSpecialCap"]
    )
    row["specialInterval"] = max(
        base["specialInterval"] - LADDER["OvertimeIntervalStep"] * k, LADDER["OvertimeIntervalFloor"]
    )
    row["bosses"] = [TANK] if tank else []
    row.pop("bossPool", None)
    row.pop("bossPoolChance", None)
    row["bossPack"] = False
    row.pop("witchChance", None)
    row["announcement"] = LADDER["OvertimeTankAnnouncement"] if tank else LADDER["OvertimeAnnouncement"]
    return row


def row_for(rung):
    if rung not in _rows:
        _rows[rung] = ladder_row(rung) if rung <= LADDER["Rows"] else overtime_row(rung)
    return _rows[rung]


def stage_of(rung):
    return min(rung, LADDER["StageCap"])


def entry(phase, index, rung, wave, starts, ends, finale=None):
    return {
        "phase": phase,
        "index": index,
        "rung": rung,
        "wave": wave,
        "startsAt": starts,
        "endsAt": ends,
        "finale": finale,
        "campaign": True,
    }


def extend(schedule, count):
    last = schedule[-1] if schedule else None
    if last is None or last["finale"] is not None:
        return
    rung, at = last["rung"] or 0, last["endsAt"]
    for _ in range(max(math.floor(count), 0)):
        rung += 1
        wave = row_for(rung)
        stage = stage_of(rung)
        schedule.append(entry(PHASE["Active"], stage, rung, wave, at, at + wave["duration"]))
        at += wave["duration"]
        if wave["breather"] > 0:
            schedule.append(entry(PHASE["Breather"], stage, rung, wave, at, at + wave["breather"]))
            at += wave["breather"]


def build(prep):
    schedule = [entry(PHASE["Prep"], 0, 0, None, 0, prep)]
    extend(schedule, LADDER["Rows"] + LADDER["BuildAhead"])
    return schedule


def finale(at, quick=False, after_rung=0, over=None):
    entries, start = [], at
    for order, row in enumerate(FINALE_WAVES, start=1):
        wave = row
        other = over[order - 1] if over and order <= len(over) else None
        if other:
            gone = ("signalName", "signalAnnouncement", "bossTier", "bossPool", "bossPoolChance")
            wave = {key: value for key, value in row.items() if key not in gone}
            wave.update(other)
        if quick:
            wave = dict(wave)
            wave["duration"] = FINALE["QuickWaveSeconds"]
        entries.append(
            entry(
                PHASE["Active"],
                max(row["index"], stage_of(after_rung or 0)),
                (after_rung or 0) + order,
                wave,
                start,
                start + wave["duration"],
                order,
            )
        )
        start += wave["duration"]
    return entries


def classic_schedule():
    """RoundService.buildSchedule as Classic plays it: (phase, index, startsAt, endsAt, wave)."""
    out, at = [(PHASE["Prep"], 0, 0, PREP, None)], PREP
    for wave in WAVES:
        out.append((PHASE["Active"], wave["index"], at, at + wave["duration"], wave))
        at += wave["duration"]
        if wave["breather"] > 0:
            out.append((PHASE["Breather"], wave["index"], at, at + wave["breather"], wave))
            at += wave["breather"]
    return out


# ── the checks ──────────────────────────────────────────────────────────────

problems = []


def check(ok, message):
    if not ok:
        problems.append(message)
    return ok


WAVE_FIELDS = (
    "index",
    "name",
    "duration",
    "breather",
    "populationScale",
    "spawnRateScale",
    "maxSpecialsAlive",
    "specialInterval",
    "bosses",
    "bossTier",
    "bossPool",
    "bossPoolChance",
    "bossPack",
    "itemDropChance",
    "announcement",
)
# What RoundService reads off a wave it enters (_enterWave, _enterBreather, _restock).
ENTERED_FIELDS = (
    "name",
    "duration",
    "breather",
    "populationScale",
    "spawnRateScale",
    "maxSpecialsAlive",
    "specialInterval",
    "bosses",
    "itemDropChance",
    "announcement",
)


def config_checks():
    check(
        CAMPAIGN_MODE == MODES.get("Campaign") == MAP_CAMPAIGN_MODE,
        f"the mode is spelled three ways: CampaignConfig.Mode {CAMPAIGN_MODE!r}, "
        f"GameModeConfig.Modes.Campaign {MODES.get('Campaign')!r}, MapConfig.CampaignMode "
        f"{MAP_CAMPAIGN_MODE!r} — every gate compares against one of them, so they must agree",
    )
    check(
        MODES.get("Classic") == "Classic" and MODES.get("Versus") == "Versus",
        "GameModeConfig.Modes no longer has Classic and Versus under their own names",
    )

    # GameModeConfig.Waves is Classic's and is not edited for Campaign.
    check(WAVE_COUNT == 15, f"GameModeConfig.Waves has {WAVE_COUNT} rows, not 15")
    for position, wave in enumerate(WAVES, start=1):
        check(wave.get("index") == position, f"GameModeConfig.Waves[{position}] says index {wave.get('index')}")
    total = PREP + sum(w["duration"] + w["breather"] for w in WAVES)
    check(
        total == CLASSIC["TotalDuration"] == 900,
        f"Classic's schedule is prep {PREP} + waves and breathers = {total}s against TotalDuration "
        f"{CLASSIC['TotalDuration']}s; it must still be the fifteen minutes (900 s)",
    )
    check(WAVES[-1]["breather"] == 0, "Classic's last wave has a breather; the schedule must end on it")
    for word in ("duration", "breather", "populationScale"):
        check(
            re.search(rf"\b{word}\s*=", GM_CAMPAIGN_BLOCK) is None,
            f"GameModeConfig.Campaign has a `{word} =` line: economy.py and audit rule 17 read every such "
            f"line in that file as a Classic wave. Campaign's numbers live in CampaignConfig",
        )

    rows, cap = LADDER["Rows"], LADDER["StageCap"]
    check(
        1 <= rows < WAVE_COUNT,
        f"Ladder.Rows is {rows}: the ladder plays Classic's waves 1..Rows and never its last wave "
        f"({WAVE_COUNT}), whose index is what arms EVAC and Classic's finale roll",
    )
    check(
        1 <= cap < WAVE_COUNT,
        f"Ladder.StageCap is {cap}: a ladder stage must stay below Classic's last wave ({WAVE_COUNT}), "
        f"which only the finale's last wave may publish",
    )
    for key in ("BuildAhead", "ExtendWhenLeft", "ExtendBy", "OvertimeTankEvery", "OvertimeSpecialEvery"):
        check(LADDER[key] >= 1, f"Ladder.{key} is {LADDER[key]}; it must be at least 1")
    for key in (
        "OvertimePopulationStep",
        "OvertimePopulationCap",
        "OvertimeSpawnStep",
        "OvertimeSpawnCap",
        "OvertimeSpecialCap",
        "OvertimeIntervalStep",
    ):
        check(LADDER[key] >= 0, f"Ladder.{key} is {LADDER[key]}: overtime may never get easier")
    check(LADDER["OvertimeIntervalFloor"] > 0, "Ladder.OvertimeIntervalFloor must be above 0 seconds")

    horizon = CLOCK["NoClockHorizon"]
    check(
        horizon >= 3600,
        f"Clock.NoClockHorizon is {horizon}s: FL_RoundEndsAt before the finale is a sentinel no round may "
        f"ever reach (and never 0, which every client reads as no round); keep it hours out",
    )

    cap_seconds, smallest = EVENTS["ClockCap"], min(EVENT_MAX_TIMES) if EVENT_MAX_TIMES else None
    check(smallest is not None, "EventConfig has no maxTime rows this script can read")
    if smallest is not None:
        check(
            0 < cap_seconds < smallest and cap_seconds <= NO_START_AFTER,
            f"Events.ClockCap is {cap_seconds}s: it must sit under the smallest event maxTime ({smallest}s) and "
            f"NoStartAfter ({NO_START_AFTER}s), or a long Campaign round closes event windows for good",
        )

    grace, late, watchdog = CUTSCENE["ServerGrace"], CUTSCENE["LateSeat"], CUTSCENE["Watchdog"]
    black_wait, black_hold = CUTSCENE["BlackWait"], CUTSCENE["BlackHold"]
    check(
        CUTSCENE["Duration"] > 0 and black_wait >= 0 and watchdog > grace + late + black_wait,
        f"Cutscene.Watchdog ({watchdog}s) must outlast ServerGrace + LateSeat + BlackWait "
        f"({grace + late + black_wait}s): the cutscene starts up to BlackWait + LateSeat after the round holds "
        f"and ends ServerGrace after Duration, and the watchdog must never end a cutscene that is still running "
        f"properly",
    )
    check(
        0 <= CUTSCENE["HoldFade"] < black_wait,
        f"Cutscene.HoldFade ({CUTSCENE['HoldFade']}s) must stay under BlackWait ({black_wait}s): every screen says "
        f"it has gone black only once its fade is whole, and the server stops waiting at BlackWait, so it would "
        f"clear the board under screens still fading",
    )
    check(
        black_hold > black_wait + late,
        f"Cutscene.BlackHold ({black_hold}s) must outlast BlackWait + LateSeat ({black_wait + late}s): a screen "
        f"would lift its black before the flight coming to take it, and show the board being cleared",
    )

    check(len(FINALE_WAVES) == 3, f"CampaignConfig.FinaleWaves has {len(FINALE_WAVES)} rows, not 3")
    for order, row in enumerate(FINALE_WAVES, start=1):
        missing = [field for field in ENTERED_FIELDS if field not in row]
        check(not missing, f"FinaleWaves[{order}] lacks {', '.join(missing)}, which RoundService reads off a wave")
        check(row.get("breather") == 0, f"FinaleWaves[{order}] has a breather; the finale is one fight")
    quick = FINALE["QuickWaveSeconds"]
    check(quick > 0, f"Finale.QuickWaveSeconds is {quick}")


def ladder_checks():
    schedule = build(PREP)
    classic = classic_schedule()
    rows = LADDER["Rows"]

    first = schedule[0]
    check(
        first["phase"] == PHASE["Prep"] and first["startsAt"] == 0 and first["endsAt"] == PREP and first["rung"] == 0,
        f"the ladder does not open on Classic's prep (0 to {PREP}s, rung 0): {first}",
    )
    waves = [e for e in schedule if e["phase"] == PHASE["Active"]]
    check(
        len(waves) == rows + LADDER["BuildAhead"],
        f"build() made {len(waves)} waves, not Rows + BuildAhead = {rows + LADDER['BuildAhead']}",
    )

    # Rungs 1..Rows: Classic's own waves in Classic's order, each Longer times as long, with the specials a little
    # later and a little fewer (CampaignConfig.Ladder) and everything else as Classic has it.
    check(
        1 <= LADDER["Longer"] <= 1.3 and LADDER["SpecialsLater"] >= 1 and LADDER["SpecialsFewer"] >= 0,
        f"Ladder.Longer {LADDER['Longer']}, SpecialsLater {LADDER['SpecialsLater']}, SpecialsFewer "
        f"{LADDER['SpecialsFewer']}: a Campaign wave is never shorter than Classic's, nor its specials more",
    )
    changed = {"duration", "breather", "specialInterval", "maxSpecialsAlive"}
    classic_by_key = {(phase, index): (s, e, w) for phase, index, s, e, w in classic}
    climbed = PREP
    for item in schedule[1:]:
        if item["rung"] > rows:
            break
        key = (item["phase"], item["rung"])
        if not check(key in classic_by_key, f"rung {item['rung']}'s {item['phase']} has no Classic twin"):
            continue
        starts, ends, wave = classic_by_key[key]
        length, twin = item["endsAt"] - item["startsAt"], ends - starts
        check(
            item["startsAt"] == climbed and abs(length - twin * LADDER["Longer"]) <= 0.5,
            f"rung {item['rung']}'s {item['phase']} runs {item['startsAt']}-{item['endsAt']}s, {length}s against "
            f"Classic's {twin}s: it must be Ladder.Longer ({LADDER['Longer']:.3f}) times that, to the second",
        )
        climbed = item["endsAt"]
        for field in WAVE_FIELDS:
            if field in changed:
                continue
            check(
                item["wave"].get(field) == wave.get(field),
                f"rung {item['rung']}'s {field} is {item['wave'].get(field)!r}, GameModeConfig.Waves"
                f"[{item['rung']}] says {wave.get(field)!r}",
            )
        check(
            item["wave"]["specialInterval"] >= wave["specialInterval"]
            and (wave["maxSpecialsAlive"] > 0) == (item["wave"]["maxSpecialsAlive"] > 0)
            and item["wave"]["maxSpecialsAlive"] <= wave["maxSpecialsAlive"],
            f"rung {item['rung']} has more specials than Classic's wave, or none where that has one",
        )
        check(item["index"] == item["rung"], f"rung {item['rung']} publishes stage {item['index']}")
    # A team that lights a tower every few waves must have the time it always had before OVERTIME (17:00 less Classic's
    # last wave, until alpha 79y).
    check(climbed >= 855, f"the ladder reaches OVERTIME after {climbed}s; it must leave a slow team 14:15 at the least")

    # Overtime, k = 1..60.
    base = row_for(rows)
    previous = base
    for k in range(1, 61):
        rung = rows + k
        row = row_for(rung)
        tag = f"overtime k={k} (rung {rung})"
        check(row is row_for(rung), f"{tag}: rowFor does not hand back the same cached row")
        check(row["index"] == base["index"] < WAVE_COUNT, f"{tag}: index {row['index']}, not wave {rows}'s")
        check(row["name"] == LADDER["OvertimeName"], f"{tag}: named {row['name']!r}")
        population_cap = base["populationScale"] * (1 + LADDER["OvertimePopulationCap"])
        spawn_cap = base["spawnRateScale"] * (1 + LADDER["OvertimeSpawnCap"])
        check(row["populationScale"] <= population_cap, f"{tag}: population {row['populationScale']} over its cap")
        check(row["spawnRateScale"] <= spawn_cap, f"{tag}: spawn rate {row['spawnRateScale']} over its cap")
        check(
            row["maxSpecialsAlive"] <= base["maxSpecialsAlive"] + LADDER["OvertimeSpecialCap"],
            f"{tag}: {row['maxSpecialsAlive']} specials alive, over the cap",
        )
        check(
            LADDER["OvertimeIntervalFloor"] <= row["specialInterval"] <= base["specialInterval"],
            f"{tag}: a special every {row['specialInterval']}s, outside "
            f"{LADDER['OvertimeIntervalFloor']}..{base['specialInterval']}s",
        )
        for field in ("populationScale", "spawnRateScale", "maxSpecialsAlive"):
            check(row[field] >= previous[field], f"{tag}: {field} fell from {previous[field]} to {row[field]}")
        check(
            row["specialInterval"] <= previous["specialInterval"],
            f"{tag}: specials came less often than the wave before",
        )
        tank = k % LADDER["OvertimeTankEvery"] == 0
        check(
            row["bosses"] == ([TANK] if tank else []),
            f"{tag}: bosses {row['bosses']}; a plain Tank on every OvertimeTankEvery-th "
            f"({LADDER['OvertimeTankEvery']}) overtime wave and no boss otherwise",
        )
        check(
            row.get("bossPool") is None and row.get("bossPoolChance") is None and row.get("bossPack") is False,
            f"{tag}: an overtime Tank must not be substituted or bring a pack",
        )
        check(
            row["announcement"]
            == (LADDER["OvertimeTankAnnouncement"] if tank else LADDER["OvertimeAnnouncement"]),
            f"{tag}: announces {row['announcement']!r}",
        )
        for field in ("duration", "breather", "itemDropChance"):
            check(row[field] == base[field], f"{tag}: {field} {row[field]} is not wave {rows}'s {base[field]}")
        previous = row
    capped = rows + math.ceil(LADDER["OvertimePopulationCap"] / LADDER["OvertimePopulationStep"]) + 1
    check(
        row_for(capped)["populationScale"] == base["populationScale"] * (1 + LADDER["OvertimePopulationCap"]),
        "overtime's population never reaches its cap",
    )

    # Extending, as RoundService's _step does it, through a hitch of up to
    # ExtendWhenLeft phases at once: contiguous, monotonic, never dry.
    left_rule, by = LADDER["ExtendWhenLeft"], LADDER["ExtendBy"]
    for hitch in range(1, left_rule + 1):
        walk = build(PREP)
        cursor = 1  # Lua's index of the entry being played
        dry = False
        while walk[-1]["rung"] < 80:
            if len(walk) - cursor < left_rule:
                extend(walk, by)
            cursor += hitch
            if cursor > len(walk):
                dry = True
                break
        check(
            not dry,
            f"a hitch of {hitch} phase(s) ran the ladder dry: ExtendWhenLeft {left_rule} and ExtendBy {by} "
            f"leave RoundService on its insurance path",
        )
        contiguity(walk, f"the ladder extended through a {hitch}-phase hitch")

    # Nothing follows the finale.
    tail = build(PREP)[:5] + finale(500.0, False, 2)
    before = len(tail)
    extend(tail, by)
    check(len(tail) == before, "extend() appended waves after the finale")


def contiguity(schedule, what):
    for before, after in zip(schedule, schedule[1:]):
        if not check(
            after["startsAt"] == before["endsAt"],
            f"{what}: rung {after['rung']} {after['phase']} starts at {after['startsAt']}s, "
            f"the entry before ends at {before['endsAt']}s",
        ):
            return
    for item in schedule:
        if not check(item["endsAt"] > item["startsAt"], f"{what}: an entry of no length at rung {item['rung']}"):
            return
        if item["finale"] is None:
            check(
                item["index"] == stage_of(item["rung"]) <= LADDER["StageCap"],
                f"{what}: rung {item['rung']} publishes stage {item['index']}, over StageCap",
            )
    ladder = [e for e in schedule if e["phase"] == PHASE["Active"] and e["finale"] is None]
    check(
        [e["rung"] for e in ladder] == list(range(1, len(ladder) + 1)),
        f"{what}: the rungs do not count 1, 2, 3, ...",
    )
    for item, after in zip(schedule, schedule[1:]):
        if item["phase"] == PHASE["Active"] and item["finale"] is None and item["wave"]["breather"] > 0:
            check(
                after["phase"] == PHASE["Breather"] and after["rung"] == item["rung"],
                f"{what}: rung {item['rung']}'s wave is not followed by its breather",
            )


def finale_checks():
    # FIND THE WAY OUT's: other words and one boss, at the same seconds and under the same pressure.
    check(len(DOOR_WAVES) == len(FINALE_WAVES), f"CampaignConfig.Door.Waves has {len(DOOR_WAVES)} rows")
    for plain, door in zip(finale(0.0, False, 9), finale(0.0, False, 9, DOOR_WAVES)):
        order = door["finale"]
        for field in ("startsAt", "endsAt", "index", "rung"):
            check(plain[field] == door[field], f"Door.Waves[{order}] moves the finale's {field}")
        for field in ("duration", "populationScale", "spawnRateScale", "maxSpecialsAlive", "specialInterval"):
            check(plain["wave"][field] == door["wave"][field], f"Door.Waves[{order}] changes {field}")
        check(
            len(door["wave"]["bosses"]) == (1 if order == 2 else 0) and "bossPool" not in door["wave"],
            f"Door.Waves[{order}]: the finale at the exit door has one boss, in its second wave",
        )
    for quick in (False, True):
        for at, after in ((0.0, 0), (431.5, 9), (2048.25, 31)):
            entries = finale(at, quick, after)
            tag = f"finale({at}, quick={quick}, afterRung={after})"
            check(len(entries) == 3, f"{tag}: {len(entries)} entries, not 3")
            check(all(e["phase"] == PHASE["Active"] for e in entries), f"{tag}: has a breather")
            check(entries[0]["startsAt"] == at, f"{tag}: starts at {entries[0]['startsAt']}, not {at}")
            contiguity(entries, tag)
            length = entries[-1]["endsAt"] - at
            want = 3 * FINALE["QuickWaveSeconds"] if quick else 150
            check(length == want, f"{tag}: lasts {length}s, not {want}s")
            # The rows' own 13/14/15, never under the stage the team was on at POWER ON.
            want_stages = [max(row["index"], stage_of(after)) for row in FINALE_WAVES]
            check(
                [e["index"] for e in entries] == want_stages,
                f"{tag}: stages {[e['index'] for e in entries]}, not {want_stages}",
            )
            check(
                all(b["index"] >= a["index"] for a, b in zip(entries, entries[1:]))
                and entries[0]["index"] >= stage_of(after),
                f"{tag}: the stage drops somewhere in the finale (FL_WaveIndex, and the waves paid, would fall)",
            )
            check(
                entries[-1]["index"] == WAVE_COUNT,
                f"{tag}: the last finale wave is stage {entries[-1]['index']}, not Classic's last ({WAVE_COUNT}): "
                f"it takes Classic's last-wave boss roll (Apex, Metallic or the rare Harbinger) by that index",
            )
            check([e["finale"] for e in entries] == [1, 2, 3], f"{tag}: finale numbers {[e['finale'] for e in entries]}")
            check(
                [e["rung"] for e in entries] == [after + 1, after + 2, after + 3],
                f"{tag}: the count of waves fought does not carry on through the finale",
            )
            for item, row in zip(entries, FINALE_WAVES):
                check(
                    item["wave"]["duration"] == item["endsAt"] - item["startsAt"],
                    f"{tag}: finale {item['finale']}'s row says {item['wave']['duration']}s, the entry "
                    f"{item['endsAt'] - item['startsAt']}s",
                )
                for field in ENTERED_FIELDS:
                    if field != "duration":
                        check(item["wave"].get(field) == row.get(field), f"{tag}: finale {item['finale']}'s {field}")

    # The finale replacing the ladder wherever power-on lands, as
    # RoundService:beginCampaignFinale does it: the current entry and the rest
    # go, the finale goes in from now.
    ladder = build(PREP)
    extend(ladder, LADDER["ExtendBy"])
    for cursor in range(1, len(ladder) + 1):
        current = ladder[cursor - 1]
        now = (current["startsAt"] + current["endsAt"]) / 2
        replaced = ladder[: cursor - 1] + finale(now, False, current["rung"])
        contiguity_before = cursor == 1 or replaced[cursor - 2]["endsAt"] <= now
        check(
            contiguity_before,
            f"a finale begun in rung {current['rung']}'s {current['phase']} starts before the entry it follows ends",
        )
        check(
            replaced[-1]["endsAt"] - now == 150,
            f"a finale begun in rung {current['rung']}'s {current['phase']} does not end 150 s later",
        )


# ── the Classic invariants, and the guards on every shared edit ─────────────

CLASSIC_STRINGS = (
    '"Wave %d of %d — %s"',
    '"Regroup — wave %d in %d seconds"',
    '"Gear up — first wave in %d seconds"',
    '"Requisition and ready up — wave 1 waits for the team"',
    '"%d minutes until the lights come back on. Spend what you have, then call it."',
    '"%d seconds! Hold on!"',
    '"Wave %d down. %d seconds — reload."',
    '"You held out."',
    '"That\'s it. We held."',
)

# Every other Campaign branch in RoundService, read as tight() code. A Classic string
# being somewhere in the file is not enough on its own: with its branch's condition
# flipped it would still be there, in the arm Classic no longer takes. So each line
# is held here together with the condition in front of it, and each Campaign-only
# method with the refusal that keeps it inert outside Campaign. The last few are the
# RoundService half of what the port above checks (the finale splice, the hitch path,
# the published count and the cutscene watchdog).
ROUND_GUARDS = (
    (
        "if mode == CAMPAIGN or rivals then lastBudget = {populationScale, spawnRateScale, maxSpecials, specialInterval, "
        "isBreather, roster} end",
        "setWaveBudget keeps refreshBudget's copy outside a Campaign or EVERY MAN round",
    ),
    (
        "setGameAttribute(Attributes.Game.WaveEndsAt, phaseEndsAt) if mode == CAMPAIGN then "
        "setGameAttribute(Attributes.Game.CampaignWave, entry.rung or 0) end end",
        "_publishPhase writes FL_CampaignWave outside Campaign, or no longer writes the rung in it (R4)",
    ),
    (
        'local payload = {index = entry.index, name = if wave then wave.name else "", announcement = if wave '
        'then wave.announcement else "", isBreather = isBreather, endsAt = phaseEndsAt} if mode == CAMPAIGN then '
        "payload.rung = entry.rung payload.finale = entry.finale payload.campaign = true end "
        'if not isBreather then payload.stage = askStages("starts", entry.index) end '
        "Remotes.Event.WaveChanged:FireAllClients(payload)",
        "WaveChanged is no longer five fields with Campaign's three added in Campaign only, and `stage` when a part "
        "of a Classic round begins",
    ),
    (
        'setObjective(if rivals then "Be the last one standing" else "Requisition and ready up — wave 1 waits for '
        'the team") if mode == CAMPAIGN then '
        "say(CampaignConfig.Copy.Radio, CampaignConfig.Copy.PrepSay, SAY_ANNOUNCE) elseif not rivals then say(\"\", "
        'string.format("%d minutes until the lights come back on. Spend what you have, then call it.", '
        "math.floor(CLASSIC.TotalDuration / 60)), SAY_ANNOUNCE) end",
        "_enterPrep's opening line is no longer Classic's outside Campaign (and the gate's line in every mode)",
    ),
    (
        'if kind == "release" then return if clause then "Gear up — " .. clause else "Gear up — the first wave is '
        'coming" elseif clause then return string.upper(string.sub(clause, 1, 1)) .. string.sub(clause, 2) end',
        "campaignLine no longer says the goal alone once CampaignService gives a clause: a wave's count, a "
        "breather's seconds (frozen under the live countdown) or a finale's k/3 would be back on the line, which "
        "the wave box and the countdown already carry, and HudController would punch it in at every phase edge",
    ),
    (
        'if mode == CAMPAIGN then lastLine = {"wave", entry} setObjective(campaignLine("wave", entry)) elseif '
        'rivals then setObjective("Be the last one standing") else '
        'setObjective(string.format("Wave %d of %d — %s", entry.index, GameModeConfig.getWaveCount(), '
        "wave.name)) end",
        "_enterWave's objective is no longer `Wave %d of %d — %s` outside Campaign",
    ),
    (
        "local announcement = wave.announcement if mode == CAMPAIGN and entry.finale and wave.signalAnnouncement "
        "and Workspace:GetAttribute(Attributes.Game.CampaignMastLabel) == CampaignConfig.Copy.PromptSignal then "
        'announcement = wave.signalAnnouncement end if entry.index ~= 1 or not stillShort() then '
        'say("", announcement, SAY_ANNOUNCE)',
        "_enterWave's callout is no longer the wave's own announcement outside a Campaign finale with no "
        "radio mast (HOLD THE LINE there, as the wave poster says)",
    ),
    (
        'if mode == CAMPAIGN then lastLine = {"breather", entry, seconds} setObjective(campaignLine("breather", '
        'entry, seconds)) say("", string.format("Wave %d down. %d seconds — reload.", entry.rung or entry.index, '
        'seconds), SAY_ANNOUNCE) else setObjective(string.format("Regroup — wave %d in %d seconds", '
        'entry.index + 1, seconds)) say("", line or string.format("Wave %d down. %d seconds — reload.", '
        "entry.index, seconds), SAY_ANNOUNCE) end",
        "_enterBreather's line and callout are no longer Classic's outside Campaign",
    ),
    (
        "local function takesLateArrivals(): boolean if mode == CAMPAIGN then return "
        "CampaignConfig.Join.DropInAtBreather == true end if mode == EVERYMAN then return waveIndex <= 1 end "
        "return mode == GameModeConfig.Modes.Classic end",
        "late arrivals are put on the team in Versus, where VersusService puts them on a side, or no longer in "
        "Classic, or in Campaign with Join.DropInAtBreather off",
    ),
    (
        "or not takesLateArrivals() then return end for slot, player in Players:GetPlayers() do if "
        "survivors:getState(player) == Enums.SurvivorState.Spectating and "
        "player:GetAttribute(Attributes.Player.LeftMatch) ~= true then local ok, admitted = "
        "pcall(matchmaking.isAdmitted, matchmaking, player) if ok and admitted == true then "
        "self:_dropIn(survivors, player, slot) end end end end",
        "_dropInWaiting puts somebody on the team who was not let into this round: a player in the menu, or a "
        "Versus ghost",
    ),
    (
        "if entry.finale then self:_dropInWaiting() end",
        "the finale's waves no longer let in whoever is waiting to join, and the finale has no breather to do it",
    ),
    (
        "local function campaignSpot(slot: number): CFrame? local campaign = campaignService()",
        "campaignSpot no longer asks campaignService(), which is nil outside Campaign",
    ),
    (
        'local cframe: CFrame? = campaignSpot(slot) if not cframe then local level = Registry.find("LevelService") '
        'if level and typeof(level.getSurvivorSpawnCFrame) == "function" then cframe = '
        "level:getSurvivorSpawnCFrame(slot) end end",
        "_respawnSurvivor no longer falls through to the map's spawn whenever Campaign gives no spot",
    ),
    (
        'local target = if pendingMap ~= "" then pendingMap else MapConfig.DefaultMap if mode == CAMPAIGN then '
        "target = MapConfig.resolveForMode(target, mode, maps:getCurrentId(), maps:getAvailableIds()) or target end "
        "maps:ensure(target)",
        "startRound's map is no longer the vote's outside Campaign",
    ),
    (
        "if victory and mode == CAMPAIGN then setObjective(CampaignConfig.Copy.VictoryLine) say(\"\", "
        'CampaignConfig.Copy.VictorySay, SAY_ANNOUNCE) elseif victory then setObjective("You held out.") '
        "say(\"\", if dawn then \"That's it. We held. It's getting light.\" else \"That's it. We held.\", "
        "SAY_ANNOUNCE) if dawn then playUi(AudioConfig.UI.Dawn) end else",
        "endRound's victory line is no longer Classic's outside Campaign",
    ),
    (
        "if mode == CAMPAIGN then setGameAttribute(Attributes.Game.CampaignWave, 0) end",
        "_returnToLobby writes FL_CampaignWave outside Campaign",
    ),
    (
        'if mode == CAMPAIGN then lastLine = {"release"} setObjective(campaignLine("release", nil)) else '
        'setObjective(string.format("Gear up — first wave in %d seconds", math.floor(prepSeconds()))) end',
        "_releaseHold's line is no longer `Gear up — first wave in %d seconds` outside Campaign",
    ),
    (
        "if campaignCutsceneAt > 0 then if serverNow() - campaignCutsceneAt > CampaignConfig.Cutscene.Duration "
        "+ CampaignConfig.Cutscene.Watchdog then",
        "_step's cutscene hold is not the stamp-guarded hold with its Duration + Watchdog watchdog",
    ),
    (
        "function RoundService:_campaignScheduleEnd() if not campaignFinale then Ladder.extend(schedule, "
        "CampaignConfig.Ladder.ExtendBy) cursor = math.min(cursor, #schedule) self:_enter(schedule[cursor]) "
        "return end campaignCutsceneAt = serverNow()",
        "_campaignScheduleEnd's hitch path no longer extends the ladder and enters its next entry before "
        "anything can hold the round for a cutscene",
    ),
    (
        "function RoundService:beginCampaignFinale(): boolean if mode ~= CAMPAIGN or campaignFinale or not "
        "self:isRunning() or cursor < 1 or cursor > #schedule then return false end",
        "beginCampaignFinale no longer refuses outside a running Campaign round",
    ),
    (
        "generation += 1 local afterRung = schedule[cursor].rung or 0 local at = math.max(serverNow() - startedAt, 0) "
        "for index = #schedule, cursor, -1 do table.remove(schedule, index) end "
        "local over = if CampaignConfig.wayOut() then CampaignConfig.Door.Waves else nil for _, entry in "
        "Ladder.finale(at, CampaignConfig.Debug.QuickTest, afterRung, over) do table.insert(schedule, entry) end "
        "campaignFinale = true roundEndsAt = startedAt + schedule[#schedule].endsAt "
        "setGameAttribute(Attributes.Game.RoundEndsAt, roundEndsAt) self:_enter(schedule[cursor]) return true end",
        "beginCampaignFinale no longer splices the finale in the way this script checks it (from now, the "
        "current entry and the rest replaced, the rung carried on, QuickTest honoured, FL_RoundEndsAt published)",
    ),
    (
        "function RoundService:finishCampaignFinale(): boolean if mode ~= CAMPAIGN or not campaignFinale or "
        "campaignCutsceneAt > 0 or not self:isRunning() then return false end if #schedule == 0 or "
        "cursor ~= #schedule then return false end self:_campaignScheduleEnd() return true end",
        "finishCampaignFinale (everybody at the exit door) no longer comes to the very end the finale's clock "
        "does, once, and only from its last wave",
    ),
    (
        "function RoundService:refreshObjective() if mode ~= CAMPAIGN or not self:isRunning() or not lastLine "
        "then return end",
        "refreshObjective no longer refuses outside a running Campaign round",
    ),
    (
        "function RoundService:refreshBudget() if everyMan() and lastBudget and phase == PHASE.Active then "
        "setWaveBudget(table.unpack(lastBudget, 1, 5)) return end if mode ~= CAMPAIGN or not self:isRunning() or not lastBudget "
        "or campaignCutsceneAt > 0 then return end",
        "refreshBudget no longer refuses outside a running Campaign round, or during the cutscene",
    ),
    (
        "function RoundService:isCampaignCutscene(): boolean return campaignCutsceneAt > 0 end",
        "isCampaignCutscene no longer reads the stamp that is 0 outside Campaign",
    ),
    (
        "return if mode == CAMPAIGN and entry then entry.rung or 0 else 0 end",
        "getCampaignWave no longer answers 0 outside Campaign",
    ),
    (
        "function RoundService:getCampaignFinale(): number local entry = if cursor >= 1 then "
        "schedule[math.min(cursor, #schedule)] else nil return if mode == CAMPAIGN and entry then "
        "entry.finale or 0 else 0 end",
        "getCampaignFinale no longer reads the finale number off the schedule entry under way, 0 outside Campaign",
    ),
    (
        "if phase == PHASE.Active or phase == PHASE.Breather then return true end return phase == PHASE.Prep and "
        "((player:GetAttribute(Attributes.Player.Health) or 0) < GameConfig.Survivor.StartHealth or "
        "(player:GetAttribute(Attributes.Player.IncapCount) or 0) > 0 or "
        "(player:GetAttribute(Attributes.Player.Deaths) or 0) > 0) end",
        "hasSpent no longer counts any body once the first wave is under way, or in the prep one already hurt, "
        "downed or dead there",
    ),
    (
        "local spent = hasSpent(player) local left = false "
        'local survivors = Registry.find("SurvivorService") if survivors and typeof(survivors.leaveRound) == '
        '"function" then left = survivors:leaveRound(player) == true end local owed = dropped[player.UserId] if '
        "owed and owed.fresh then owed = nil dropped[player.UserId] = nil end if (left or owed ~= "
        "nil) and spent and mode ~= GameModeConfig.Modes.Versus and self:isRunning() then "
        'leavers[player.UserId] = true end local versus = Registry.find("VersusService")',
        "the LeaveMatch handler no longer remembers who walked out of a running round (by UserId, so leaving the "
        "server too changes nothing; read before leaveRound takes the body; only when SurvivorService took a "
        "body or a corpse, asked before VersusService's leaveMatch, which says "
        "true for any watcher holding a Versus slot; or when they were waiting to come back from a dropped "
        "connection), so a trip to the menu could buy a fresh body at a "
        "breather, or a watcher who never had one could lose the drop-in on a server that has hosted Versus; or "
        "it no longer forgets somebody who dropped out before the round had begun, who would then be put back in "
        "the round they had just left by hand",
    ),
    (
        "table.clear(leavers) table.clear(dropped) table.clear(heralded) breathers = 0 mode = if "
        "typeof(requestedMode)",
        "startRound no longer forgets who left the last round, and what they had spent of it, before the new "
        "round's mode is set",
    ),
    (
        "local fresh = not hasSpent(player) local dead = not fresh and state == Enums.SurvivorState.Dead "
        "dropped[id] = {fresh = fresh, deaths = if fresh then 0 else "
        "player:GetAttribute(Attributes.Player.Deaths) or 0, falls = if fresh then 0 elseif dead then "
        "CLASSIC.RespawnFalls else player:GetAttribute(Attributes.Player.IncapCount) or 0, dead = dead, "
        "breathers = breathers}",
        "what somebody had spent when they left the server is no longer kept by UserId (a rejoin is a new "
        "Player: without it, a fresh body and every life back), or not that they had spent nothing (without it, "
        "the menu for whoever drops out while the map loads or in the prep)",
    ),
    (
        "if mode == GameModeConfig.Modes.Versus or mode == EVERYMAN or not self:isRunning() or "
        "player:GetAttribute(Attributes.Player.LeftMatch) == true then return end local id = player.UserId "
        "local state = player:GetAttribute(Attributes.Player.State) local watching = bodiesOut and "
        "(state == nil or state == Enums.SurvivorState.Spectating)",
        "whoever drops out while the map loads, before anybody has a body, is no longer kept a place, or "
        "somebody who had already walked out is",
    ),
    (
        "local spent = dropped[player.UserId] if spent and not spent.fresh then survivors:returnSurvivor(player, "
        "spot, CLASSIC.RespawnHealth, spent.deaths, spent.falls) else if spot then",
        "_dropIn gives somebody back from a dropped connection more than they had left",
    ),
    (
        "if leavers[player.UserId] or survivors:isEliminated(player) or (spent and spent.deaths >= "
        'GameConfig.Survivor.DeathsPerRound) then return "watch" end',
        "letIn lets somebody back onto the team who walked out of this round, or who is out of lives",
    ),
    (
        "local justGone = spent ~= nil and spent.breathers == breathers if phase == PHASE.Breather and not "
        'justGone then self:_dropIn(survivors, player, slot) return "in" end',
        "dropping out and coming back in the same breather is a heal again",
    ),
    (
        'if not way or (way == "wave" and justGone and (spent :: Spent).dead) then return "watch" end',
        "somebody who died in the finale can quit and rejoin to get up in it again, which nobody who stays can",
    ),
)
# startRound's fallback, as a pattern so its two warnings can be reworded freely.
ROUND_FALLBACK = (
    r'if mode == CAMPAIGN then local maps = Registry\.find\("MapService"\) local available = .*? '
    r'if not CampaignConfig\.Enabled then warnOnce\("[^"]*", "[^"]*"\) mode = GameModeConfig\.Modes\.Classic '
    r'elseif #MapConfig\.idsForMode\(mode, available\) == 0 then warnOnce\("[^"]*", "[^"]*"\) '
    r"mode = GameModeConfig\.Modes\.Classic end end campaignFinale = false campaignCutsceneAt = 0 lastLine = nil "
    r"generation \+= 1 local mine = generation rollModifier\(\)"
)


# WaveController's Campaign edits, as tight() text, each with its guard.
WAVE_HUD_GUARDS = (
    (
        'local function isCampaign(): boolean return Attributes.get(Workspace, GA.Mode, "") == '
        "GameModeConfig.Modes.Campaign end",
        "isCampaign is no longer FL_Mode == Campaign",
    ),
    ("pipsShown = true,", "the pip row no longer starts shown, so Classic would lose it"),
    (
        "local campaign = isCampaign() local powered = campaign and Attributes.get(Workspace, GA.CampaignPowered, "
        "false) == true",
        "refresh's campaign and powered are no longer read off FL_Mode and FL_CampaignPowered",
    ),
    (
        "state.lastLight = state.active and state.phase == PHASE.Active and state.waveIndex >= WAVE_COUNT and "
        'Attributes.get(Workspace, GA.Mode, "") ~= GameModeConfig.Modes.Versus and not campaign',
        "LAST LIGHT is no longer Classic's last wave outside Versus, never Campaign's",
    ),
    (
        "clockLabel.Visible = not campaign or powered",
        "the clock is no longer always shown outside Campaign, and in Campaign only once powered (no 1440:00)",
    ),
    (
        'waveLabel.Text = if holding() then "READY UP" else "PREPARE" waveLabel.TextColor3 = COLOR.TextSecondary '
        "elseif campaign then",
        "refresh's Campaign label (WAVE n, FINALE k/3) is no longer behind FL_Mode == Campaign, straight after "
        "the prep's, so Classic and Versus would read it",
    ),
    ("showPips(not campaign and not rivals) refreshPips() end",
     "refresh no longer shows the pip row outside Campaign (and EVERY MAN FOR THEMSELVES, which has no waves)"),
    (
        "local function showPips(shown: boolean) if state.pipsShown == shown then return end state.pipsShown = shown "
        "WaveTubes.settle()",
        "showPips is no longer a no-op when nothing changes (Classic, every refresh)",
    ),
    (
        "if state.pipsShown then WaveTubes.step(dt) end",
        "the tubes no longer step whenever the pip row is shown (every frame in Classic and Versus), or step "
        "under a hidden Campaign row, ticking UI.TubeStrike for pips nobody can see",
    ),
    (
        "local lastWave = state.active and state.phase == PHASE.Active and state.waveIndex >= WAVE_COUNT and not "
        "isCampaign()",
        "the last-wave HOLD countdown and the red last thirty seconds are no longer Classic's and Versus's last "
        "wave alone, never Campaign's finale wave 3 (whose clock goes red by its own rule, at the last call)",
    ),
    (
        "local short = campaign and not powered local clockOnly = campaign and powered",
        "state.clockOnly is no longer Campaign's finale alone (FL_Mode == Campaign and FL_CampaignPowered): the "
        "last-call red below would reach Classic and Versus, or a Campaign clock before POWER ON",
    ),
    (
        "local lastCall = state.active and state.clockOnly and roundLeft <= LAST_CALL_AT",
        "the clock's last-call red is no longer Campaign's finale alone (state.clockOnly: Campaign and powered), "
        "or no longer waits for the chopper's last CampaignConfig.Finale.LastCallAt seconds",
    ),
    (
        "local LAST_CALL_AT = CampaignConfig.Finale.LastCallAt",
        "the clock's last call is no longer CampaignConfig.Finale.LastCallAt, the seconds RADIO's last call "
        "lands on",
    ),
    (
        "clockLabel.TextColor3 = if red or lastCall then COLOR.Danger else COLOR.TextPrimary",
        "the clock's colour is no longer Classic's red, or Campaign's last call, over TextPrimary, written on "
        "the whole second it already rewrites on",
    ),
    (
        "if payload.campaign == true then campaignWaveChanged(payload, index) return end",
        "onWaveChanged no longer hands only a Campaign payload to campaignWaveChanged",
    ),
)
# OverlayController's result card: Campaign's subtitle and title behind their guards.
OVERLAY_GUARDS = (
    (
        'local campaign = payload.campaign if typeof(campaign) == "table" then',
        "resultSubtitle's Campaign branch no longer needs RoundEnded.campaign, which only Campaign sends",
    ),
    (
        'if victory and Attributes.get(Workspace, GA.Mode, "") == GameModeConfig.Modes.Campaign then',
        "showResult's Campaign title is no longer for a Campaign victory alone",
    ),
)

# The wire-up's edits to systems every mode plays (the radio, the vault's cash pile, the
# objective line), as (path, scope, regex over tight() text, message[, present]) rows: `scope`
# is the header of the top-level function the regex runs on (body_of), or None for the whole
# file, and `present` False is a pattern that must NOT match. A gap inside a body is GAP, which
# cannot run past a nested function's header.
GAP = r"(?:(?!\bfunction [\w.:]+\().)*?"
SHARED_GUARDS = (
    (
        BROADCAST_PATH,
        "function EmergencyBroadcast.start(",
        r"local campaign = Workspace:GetAttribute\(Attributes\.Game\.Mode\) == CampaignConfig\.Mode local pool = \{\} "
        r"for _, message in EventConfig\.Broadcasts do if not \(campaign and message\.deniesTransport\) then "
        r"table\.insert\(pool, message\) end end if #pool == 0 then return end",
        "start no longer leaves every deniesTransport script out of a Campaign round's pool (FL_Mode == "
        "CampaignConfig.Mode), or no longer stops when that leaves the pool empty: RADIO would tell the team "
        "there is no transport in the one mode a chopper comes for them",
    ),
    (
        BROADCAST_PATH,
        "function EmergencyBroadcast.start(",
        r"state\.message = pool\[random:NextInteger\(1, #pool\)\]",
        "start no longer draws its script from the pool it filtered, so Campaign's deniesTransport filter would "
        "filter nothing",
    ),
    (
        BROADCAST_PATH,
        None,
        r"EventConfig\.Broadcasts.*EventConfig\.Broadcasts",
        "EventConfig.Broadcasts is read somewhere besides start's pool loop: a script taken from the whole list "
        "skips Campaign's deniesTransport filter",
        False,
    ),
    (
        PUZZLE_PATH,
        "local function resolveLoot(",
        r"local pile = if loot then loot\.stockpile else nil state\.stockpile = if pile then "
        r"findNamed\(folder, root, pile\.object\) else nil if pile and not state\.stockpile then "
        r"for _, alias in pile\.aliases or \{\} do state\.stockpile = findNamed\(folder, root, alias\) "
        r"if state\.stockpile then break end end end",
        "resolveLoot no longer looks for the cash pile by its object name and then by each alias in turn, keeping "
        "the first it finds: a pile spelled the other way (Dollar Stockpile, Dollar Stackpile) would be scenery "
        "that pays nothing",
    ),
    (
        DESTRUCTION_PATH,
        "local function protectedNameList(",
        r"if puzzle\.loot\.stockpile then table\.insert\(wanted, puzzle\.loot\.stockpile\.object\) "
        r"for _, alias in puzzle\.loot\.stockpile\.aliases or \{\} do table\.insert\(wanted, alias\) end"
        + GAP
        + r' for _, name in wanted do if typeof\(name\) == "string" and name ~= "" then table\.insert\(names, name\)',
        "protectedNameList no longer protects the cash pile by each of its aliases as well as its object name: a "
        "pile spelled the other way could be blasted apart before the vault opens and tags it",
    ),
    (
        HUD_PATH,
        "local function setObjective(",
        r"local rest = UDim2\.new\(0\.5, 0, 0, 0\) objective\.label\.TextTransparency = 1 if UiMotion\.isReduced\(\) "
        r"then objective\.label\.Position = rest TweenService:Create\(objective\.label, "
        r"TweenInfo\.new\(FEEL\.ReducedFade, Enum\.EasingStyle\.Linear\), \{TextTransparency = 0\}\):Play\(\) "
        r"else objective\.label\.Position = UDim2\.new\(0\.5, 0, 0, -6\)",
        "setObjective's Reduce Motion form is gone: under UiMotion.isReduced() a new objective is written where it "
        "rests and only fades in, over FEEL.ReducedFade with Linear easing, and only with motion on does it take "
        "the 6-px drop",
    ),
    (
        HUD_PATH,
        "local function setObjective(",
        r"local changed = text ~= state\.objectiveText state\.objectiveText = text"
        + GAP
        + r'if changed and text ~= "" then',
        "setObjective no longer punches the line in only when the objective changes: it arrives as both the "
        "attribute and the remote, and campaignLine sends the same goal at every phase edge, so it would drop in "
        "again each time",
    ),
)
# What a broadcast says when it tells the team nobody is coming for them, which is what
# deniesTransport marks: "There is no transport", "Do not wait for rescue", "Nobody is coming".
NO_TRANSPORT = re.compile(
    r"\bno (?:transport|rescue|evac\w*|extraction|pick-?up|helicopters?|choppers?)\b"
    r"|\b(?:do not|don['’]t|never) (?:wait|hope) for (?:transport|rescue|evac\w*|extraction|pick-?up|help|a ride"
    r"|the (?:helicopter|chopper))\b"
    r"|\bno(?:body| one|-one)(?: is|['’]s)? coming\b"
    r"|\b(?:help|rescue|transport|evac\w*|the (?:helicopter|chopper)) (?:(?:is|are) not|isn['’]t|aren['’]t) coming\b",
    re.I,
)
# The two names the cash pile goes by in the built places; every map's row must take both.
PILE_SPELLINGS = ("Dollar Stackpile", "Dollar Stockpile")


def fold_folder_name(name):  # MapConfig.lua foldFolderName
    folded = re.sub(r"[^0-9A-Za-z]", "", name).lower()
    if len(folded) > 1 and folded[-1] == "s":
        folded = folded[:-1]
    return folded


def folder_matches(name, wanted):  # MapConfig.folderMatches
    if not isinstance(name, str) or not isinstance(wanted, str):
        return False
    return fold_folder_name(name) == fold_folder_name(wanted)


# The MapConfig functions those two port, LUAU_PORTED's shape (header, ported_as, tight() text).
MAP_PORTED = (
    (
        "local function foldFolderName(",
        "fold_folder_name",
        'local function foldFolderName(name: string): string local folded = string.lower(string.gsub(name, "[^%w]", '
        '"")) if #folded > 1 and string.sub(folded, -1) == "s" then folded = string.sub(folded, 1, -2) end '
        "return folded end",
    ),
    (
        "function MapConfig.folderMatches(",
        "folder_matches",
        'function MapConfig.folderMatches(name: string, wanted: string): boolean if typeof(name) ~= "string" or '
        'typeof(wanted) ~= "string" then return false end return foldFolderName(name) == foldFolderName(wanted) end',
    ),
)


def guarded(code, pattern, what):
    check(re.search(pattern, code) is not None, what)


def invariant_checks():
    # Read here rather than at import, so a missing file is reported rather than raised.
    round_source = read(*ROUND_PATH)
    round_code = code_of(round_source)
    for literal in CLASSIC_STRINGS:
        check(literal in round_source, f"RoundService no longer says {literal} — Classic's line, which must not change")
    check(
        "self:endRound(Enums.RoundState.Victory)" in round_source,
        "RoundService no longer ends the round as a Victory anywhere — Classic wins at the schedule's end",
    )
    check(
        "else CLASSIC.TotalDuration" in round_source,
        "RoundService no longer sets Classic's round end from CLASSIC.TotalDuration",
    )
    roll = body_of(round_source, "local function rollModifier()")
    check(
        roll is not None and "if mode == GameModeConfig.Modes.Classic then" in roll,
        "rollModifier no longer rolls only in Classic",
    )

    step = code_of(body_of(round_source, "function RoundService:_step()") or "")
    guarded(
        step,
        r"if cursor > #schedule then if mode == CAMPAIGN then self:_campaignScheduleEnd\(\) return end "
        r"[^}]*?self:endRound\(Enums\.RoundState\.Victory\) return end",
        "RoundService:_step's end of schedule is not `Campaign: hand over, else Victory` — Classic must still "
        "win at the end of wave 15, and Campaign must never",
    )
    guarded(
        step,
        r"if mode ~= CAMPAIGN and mode ~= EVERYMAN and not warnedFinal and CLASSIC\.TotalDuration - elapsed <= FINAL_WARNING then",
        "the 30-second warning is no longer Classic's alone (it must be guarded with `mode ~= CAMPAIGN` and `mode ~= EVERYMAN`)",
    )
    guarded(
        step,
        r"if mode == CAMPAIGN and not campaignFinale and #schedule - cursor < CampaignConfig\.Ladder\.ExtendWhenLeft "
        r"then Ladder\.extend\(schedule, CampaignConfig\.Ladder\.ExtendBy\) end",
        "RoundService:_step extends the schedule outside a Campaign ladder",
    )
    guarded(
        round_code,
        r'local function campaignService\(\): any return if mode == CAMPAIGN then Registry\.find\("CampaignService"\) '
        r"else nil end",
        "campaignService() must answer nil outside Campaign: every CampaignService call in RoundService "
        "goes through it, and that nil is what keeps Classic and Versus untouched",
    )
    guarded(
        round_code,
        r"local function buildSchedule\(\): \{ any \} if mode == CAMPAIGN then return Ladder\.build\(CLASSIC\.PrepDuration\) "
        r"end local rivals = everyMan\(\) if rivals then return rivals\.schedule\(playersInTheMatch\(\)\) end "
        r"local entries = \{\}.*?for _, wave in GameModeConfig\.Waves do",
        "buildSchedule is no longer Classic's schedule behind Campaign's and EVERY MAN's early returns",
    )
    # And everyMan() is to the fourth mode what campaignService() is to Campaign.
    guarded(
        round_code,
        r'local EVERYMAN = GameModeConfig\.Modes\.EveryMan .*?local function everyMan\(\): any return if mode == EVERYMAN '
        r'then Registry\.find\("EveryManService"\) else nil end',
        "everyMan() must answer nil in every other mode: each line of EVERY MAN FOR THEMSELVES in RoundService "
        "goes through it, and that nil is what keeps Classic, Versus and Campaign untouched",
    )
    guarded(
        round_code,
        r"local darkPopulation, darkSpawn = 1, 1 local campaign = campaignService\(\)",
        "setWaveBudget's dark-spread factors no longer default to exactly 1 outside Campaign",
    )
    guarded(
        round_code,
        r"\* crew\.population \* darkPopulation.*?\* crew\.spawnRate \* darkSpawn",
        "setWaveBudget no longer applies the dark-spread factors at its one seam",
    )
    guarded(
        round_code,
        r"roundEndsAt = startedAt \+ \( ?if mode == CAMPAIGN then CampaignConfig\.Clock\.NoClockHorizon elseif "
        r"mode == EVERYMAN then schedule\[#schedule\]\.endsAt else CLASSIC\.TotalDuration ?\)",
        "startRound's round end is no longer Classic's fifteen minutes outside Campaign and EVERY MAN",
    )
    # Every Campaign-only call RoundService makes is behind the mode or campaignService().
    for method in ("onPrep", "getClause", "getRespawnCFrame", "getPressureScale", "onFinaleSurvived", "resolve"):
        for match in re.finditer(rf"campaign\.{method}\b", round_code):
            window = round_code[max(0, match.start() - 400) : match.start()]
            check(
                "campaignService()" in window,
                f"RoundService calls CampaignService's {method} without asking campaignService() first",
            )
    round_tight = tight(round_source)
    for snippet, what in ROUND_GUARDS:
        check(snippet in round_tight, f"RoundService: {what}")
    guarded(
        round_tight,
        ROUND_FALLBACK,
        "RoundService: startRound's fallback to Classic is not behind `mode == CAMPAIGN` (without it a "
        "switched-off Campaign turns every Versus round into Classic), or the Campaign state is no longer "
        "reset ahead of the modifier roll",
    )
    check(
        round_tight.count("campaignCutsceneAt = serverNow()") == 1,
        "RoundService stamps campaignCutsceneAt somewhere besides _campaignScheduleEnd's finale path, the one "
        "place only a Campaign finale reaches; anywhere else it could hold a Classic round still",
    )

    extraction = code_of(read(*EXTRACTION_PATH))
    guarded(
        extraction,
        r"if current == GameModeConfig\.Modes\.Versus or current == GameModeConfig\.Modes\.Campaign or "
        r"current == GameModeConfig\.Modes\.EveryMan then return end "
        r"state\.armed = true",
        "ExtractionService's arming guard must name Versus, Campaign and EVERY MAN: a Campaign finale's last wave "
        "publishes Classic's last wave index, and EVAC would arm on it",
    )

    puzzle = code_of(read(*PUZZLE_PATH))
    guarded(
        puzzle,
        r'if round and typeof\(round\.getMode\) == "function" and round:getMode\(\) == GameModeConfig\.Modes\.Campaign '
        r"then if kind == PuzzleConfig\.Kind\.Beacons or not CampaignConfig\.SidePuzzles or CampaignConfig\.wayOut\(\) "
        r"then return false end end",
        "PuzzleService.arm's Campaign refusal (Crossroads' beacons, SidePuzzles, and a FIND THE WAY OUT map) is not "
        "behind the mode",
    )

    events = code_of(read(*EVENTS_PATH))
    guarded(
        events,
        r"local function isCampaign\(\): boolean return Workspace:GetAttribute\(GA\.Mode\) == CampaignConfig\.Mode end",
        "RandomEventDirector's isCampaign() no longer reads the round's mode",
    )
    guarded(
        events,
        r"local seconds = elapsed\(\) if isCampaign\(\) then seconds = math\.min\(seconds, CampaignConfig\.Events\.ClockCap\) end",
        "RandomEventDirector's event clock cap is not Campaign's alone",
    )
    guarded(
        events,
        r"if active then return false end if isCampaign\(\) then if not CampaignConfig\.Events\.Enabled then return false end",
        "RandomEventDirector's Campaign refusals are not behind isCampaign()",
    )

    atmosphere = code_of(read(*ATMOSPHERE_PATH))
    guarded(
        atmosphere,
        r'if typeof\(round\.getMode\) == "function" and round:getMode\(\) == GameModeConfig\.Modes\.Campaign then '
        r'total \*= CampaignConfig\.Ladder\.Longer local campaign = Registry\.find\("CampaignService"\)'
        r'.*?end end self:setPhaseFromRound\(elapsed, total\)',
        "AtmosphereService's sky is no longer Classic's setPhaseFromRound(elapsed, total) with a "
        "Campaign-only adjustment",
    )

    sleeper = code_of(read(*SLEEPER_PATH))
    guarded(
        sleeper,
        r'local lit: \{ Vector3 \} = \{\} local round = Registry\.find\("RoundService"\) if round and '
        r'typeof\(round\.getMode\) == "function" and round:getMode\(\) == GameModeConfig\.Modes\.Campaign then',
        "SleeperService's lit-tower clearance list is no longer empty outside Campaign",
    )

    pause = code_of(read(*PAUSE_PATH))
    guarded(
        pause,
        r'local campaign = Registry\.find\("CampaignService"\) if campaign and typeof\(campaign\.isCutscene\) == '
        r'"function" then local ok, cutscene = pcall\(campaign\.isCutscene, campaign\) if ok and cutscene == true '
        r"then return false end end",
        "PauseService's cutscene refusal no longer rests on CampaignService:isCutscene(), false outside Campaign",
    )

    # The wave HUD (section 7.18): Campaign's label, pips, clock and poster each behind
    # FL_Mode == Campaign or payload.campaign, both false in Classic and Versus. pipsShown
    # starts true, so showPips is a no-op there and the tubes step every frame.
    wave_hud = tight(read(*WAVE_HUD_PATH))
    for snippet, what in WAVE_HUD_GUARDS:
        check(snippet in wave_hud, f"WaveController: {what}")
    overlay = tight(read(*OVERLAY_PATH))
    for snippet, what in OVERLAY_GUARDS:
        check(snippet in overlay, f"OverlayController: {what}")

    # The port in step with the Luau: Ladder.lua reads the keys the port does,
    # RoundService reads the two it owns, and nothing in CampaignConfig.Ladder
    # is left unread.
    ladder_source = read(*LADDER_PATH)
    for key in LADDER:
        used = f"LADDER.{key}" in ladder_source or f"CampaignConfig.Ladder.{key}" in round_source
        check(used, f"CampaignConfig.Ladder.{key} is read by neither Ladder.lua nor RoundService")
    for needle in (
        "GameModeConfig.Waves[math.max(rung, 1)]",
        "CampaignConfig.FinaleWaves",
        "CampaignConfig.Finale.QuickWaveSeconds",
        "Enums.Infected.Tank",
    ):
        check(needle in ladder_source, f"Ladder.lua no longer uses {needle}, which this port assumes")
    phase_luau = dict(re.findall(r'^\t(Prep|Active|Breather) = "(\w+)",', ladder_source, re.M))
    round_phase = dict(re.findall(r'^\t(Prep|Active|Breather) = "(\w+)",', round_source, re.M))
    check(
        phase_luau == round_phase == PHASE,
        f"Ladder.PHASE {phase_luau} and RoundService's PHASE {round_phase} must be the same strings",
    )
    # And every function the port mirrors is still the Luau it was ported from.
    for header, ported_as, luau in LUAU_PORTED:
        body = body_of(ladder_source, header)
        if not check(body is not None, f"Ladder.lua has no `{header}`, which this script ports as {ported_as}()"):
            continue
        actual = tight(body + "\nend")
        check(
            actual == luau,
            f"Ladder.lua's {header[:-1]} is no longer the code this script ports as {ported_as}(), so "
            f"nothing here vouches for it: port the change to {ported_as}() and copy the function's new "
            f"tight() text into LUAU_PORTED. {first_difference(luau, actual)}",
        )


def shared_checks():
    """SHARED_GUARDS over the Luau, and the two configs they lean on, read as the game reads them."""
    sources, codes = {}, {}
    for row in SHARED_GUARDS:
        path, scope, pattern, what = row[0], row[1], row[2], row[3]
        present = row[4] if len(row) > 4 else True
        name = os.path.splitext(path[-1])[0]
        source = sources.setdefault(path, read(*path))
        if scope is None:
            code = codes.setdefault((path, None), tight(source))
        else:
            body = body_of(source, scope)
            if not check(body is not None, f"{name} has no `{scope}`, which a guard here holds: {what}"):
                continue
            code = codes.setdefault((path, scope), tight(body + "\nend"))
        check((re.search(pattern, code, re.S) is not None) == present, f"{name}: {what}")

    # The broadcasts' flag follows their words. EmergencyBroadcast.start leaves a deniesTransport
    # script out of Campaign, so one that says nobody is coming must carry it, every script must
    # say true or false rather than leave it to chance, and Campaign must keep one to play.
    broadcasts = table_after(EC, "EventConfig.Broadcasts = table.freeze({", RESOLVE)
    if check(
        isinstance(broadcasts, list) and all(isinstance(script, dict) for script in broadcasts) and broadcasts,
        "EventConfig.Broadcasts is not a list of scripts this script can read",
    ):
        for number, script in enumerate(broadcasts, start=1):
            lines, flag = script.get("lines"), script.get("deniesTransport")
            if not check(
                isinstance(lines, list) and all(isinstance(line, str) for line in lines),
                f"EventConfig.Broadcasts[{number}] has no lines this script can read",
            ):
                continue
            check(
                isinstance(flag, bool),
                f"EventConfig.Broadcasts[{number}] does not say deniesTransport = true or false: every script "
                f"decides whether Campaign, where a chopper does come, may play it",
            )
            said = next((line for line in lines if NO_TRANSPORT.search(line)), None)
            check(
                said is None or flag is True,
                f"EventConfig.Broadcasts[{number}] says {said!r} but is not deniesTransport = true: Campaign would "
                f"play it, and RADIO would tell the team nobody is coming in the one mode a chopper does",
            )
        check(
            any(not script.get("deniesTransport") for script in broadcasts),
            "every EventConfig.Broadcasts script is deniesTransport: Campaign's pool would be empty and the "
            "Emergency Broadcast would never say a word there",
        )

    # Every map's cash pile is found by both spellings, by its object name or an alias, as
    # MapConfig.folderMatches compares names: resolveLoot tries each, protectedNameList keeps each.
    puzzle_code = code_of(read(*PUZZLE_CONFIG_PATH))
    rows = 0
    for match in re.finditer(r"\bstockpile = ", puzzle_code):
        rows += 1
        maps = re.findall(r'\bmap = "([^"]*)"', puzzle_code[: match.start()])
        where = f"the stockpile row for {maps[-1]}" if maps else f"stockpile row {rows}"
        rest = puzzle_code[match.end() :]
        readable = rest.startswith(("table.freeze({", "{"))
        if not check(readable, f"PuzzleConfig: {where} is not a table this script can read"):
            continue
        pile = table_after(rest, "{", RESOLVE)
        pile = pile if isinstance(pile, dict) else {}
        aliases = pile.get("aliases")
        names = [pile.get("object")] + (aliases if isinstance(aliases, list) else [])
        for spelling in PILE_SPELLINGS:
            check(
                any(folder_matches(spelling, candidate) for candidate in names),
                f"PuzzleConfig: {where} ({' / '.join(map(str, names))}) is not found by {spelling!r}, as its object or "
                f"an alias: the matcher folds case and spacing, never letters, and the pile is called Stockpile on one "
                f"build and Stackpile on another, so a pile spelled that way would pay nothing and could be blasted "
                f"before the vault opens",
            )
    check(rows > 0, "PuzzleConfig has no `stockpile = ` row this script can find, so the two spellings went unchecked")

    # And the fold those rows were judged by is still MapConfig's.
    map_source = read(*MAP_PATH)
    for header, ported_as, luau in MAP_PORTED:
        body = body_of(map_source, header)
        if not check(body is not None, f"MapConfig.lua has no `{header}`, which this script ports as {ported_as}()"):
            continue
        actual = tight(body + "\nend")
        check(
            actual == luau,
            f"MapConfig.lua's {header[:-1]} is no longer the code this script ports as {ported_as}(), so the "
            f"stockpile rows above are judged by a fold the game no longer uses: port the change to {ported_as}() "
            f"and copy the function's new tight() text into MAP_PORTED. "
            f"{first_difference(luau, actual, 'MapConfig.lua')}",
        )


def first_difference(expected, actual, where="Ladder.lua"):
    """Where two tight() texts part, as a few words of each either side."""
    at = next((i for i, (a, b) in enumerate(zip(expected, actual)) if a != b), min(len(expected), len(actual)))
    low = max(at - 40, 0)
    return f"The port has …{expected[low:at + 50]}… where {where} has …{actual[low:at + 50]}…"


def main():
    try:
        config_checks()
        ladder_checks()
        finale_checks()
        invariant_checks()
        shared_checks()
    except (ConfigError, OSError, KeyError, ValueError, AttributeError, IndexError, TypeError) as err:
        problems.append(f"could not read what this checks: {type(err).__name__}: {err}")

    if problems:
        print("campaign ladder: FAILED", file=sys.stderr)
        for problem in problems:
            print(f"  - {problem}", file=sys.stderr)
        return 1

    rows = LADDER["Rows"]
    print(
        f"campaign ladder: rungs 1-{rows} are Classic's waves, {LADDER['Longer']:.2f} times as long; overtime stays in its caps "
        f"(a Tank every {LADDER['OvertimeTankEvery']} waves); stage <= {LADDER['StageCap']} until the finale's "
        f"{'/'.join(str(r['index']) for r in FINALE_WAVES)} "
        f"({sum(r['duration'] for r in FINALE_WAVES)} s, {3 * FINALE['QuickWaveSeconds']} quick, never under the "
        f"stage at POWER ON); "
        f"Classic invariants and every Campaign guard hold; RADIO never denies transport in Campaign, the cash pile "
        f"pays and is protected under both spellings, and the objective line fades in place under Reduce Motion"
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
