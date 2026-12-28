#!/usr/bin/env python3
"""
campaign_finale: the radio mast's pure rules, checked against the real config,
and the guards that keep POWER ON Campaign's alone.

    python3 -I scripts/campaign_finale.py

It ports the pure Luau the finale is decided by and runs the port against
CampaignConfig as it is written, so what it checks is what the round does:

  * Landing.pick (src/server/Round/Campaign/Landing.lua, with flatDistance and
    facing, which it calls): a passing Helicopter Pad wins outright (the map
    author's own word), then SupplyDrops over ring samples by
    |distance - PreferDistance| + SourcePenalty; a place without open sky, too
    steep, out of the floor band, or within Cutscene.LandingFromMast of the
    mast's foot (the ground straight below the highest tagged red light,
    measured flat, never the finale site) never passes; with nothing passing it
    hovers over the best place with ground, the skids obstacle top + HoverPad
    up, capped at HoverMax; with nothing at all it still answers; and the nose
    is flat(board - lz):Cross(Vector3.yAxis).Unit for the site's board, which
    turns the helicopter's open LEFT door toward the site;
  * Finale.switchSpots: the Power Switch fallback's search order, SwitchDistances
    out from the foot, nearest first, each ring starting at the side the team
    comes from and turning out either way, the last straight behind;
  * the aviation pulse of section 16.4 (a peak of 1 through the flash, never
    below the floor, about forty flashes a minute), against the config, and
    the cutscene preview's pulse held to the same formula;
  * the name rule: ModelKit's (which Finale finds the Red Beacon Lights by) and
    CutsceneController's isRedLightName (the preview's) both take "Red Beacon
    Light", "red beacon lights" and "Red Beacon Light 3", and neither takes
    "Beacon 1" or "Red Light"; and nothing Finale names folds to Crossroads'
    "Beacon <n>".

A port vouches only for the code it was ported from, so each ported function
is also held to the exact Luau it was ported from (comments and line wrapping
aside, see tight and LUAU_PORTED): change one without the other and this
fails, saying where the two texts part.

Then the guards (the build plan's section 15.5): SurvivorService's POWER ON
hold and PromptController's prompt are each behind the FL_CampaignPower tag,
held here as text with the condition in front of them, and only Campaign's own
modules ever put that tag on anything, so Classic and Versus never see either.
Landing keeps only the Helicopter Pads within SearchRadius of the finale site
(a passing pad wins outright), stands on only those of them inside the Finale
Beacon where it sees past the mast, and explains a hover in the Output by
pick's own four tests (failedTests, each of pick's conditions negated); the
radio mast is found in ModelKit.findFirst's order over a Part, or a Model or
a Folder with a part in it (findBeacon); and the fallback switch box always
stands on a floor with nothing solid in it, never in the air. And the lens
rule Finale lights the mast by is the cutscene preview's (the same INVISIBLE,
the same Neon-or-Glass test), as section 16.4 asks.

And the escape's (sections 16.6, 16.7 and 18.3): the radio mast's top light is
one rule, ranksAbove, with the same body on the server (Campaign/Cutscene) and
on every screen (CutsceneController), and Landing.mastFoot and both of the
screen's mast finders rank by it; the real finale plays only in a Campaign
round with a start time, never for a player who walked out or one sitting in
the main menu; the round-start preview never starts by itself in Campaign; a
preview leaves a powered mast's lights to CampaignController, and lets them go
if POWER ON lands mid-preview; no horde drums play under the flight; nobody is
hurt while the escape plays; only the escape lifts _respawn's refusal of the
eliminated; and the Campaign card shows only in a Campaign round.

Nothing here reads CampaignConfig.Enabled: the finale is the same switched on
or off. Needs only Python 3, and runs isolated (python3 -I), as check.sh runs
it. The Luau reader below is campaign_ladder.py's, copied rather than imported
so the two scripts never break each other.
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


CAMPAIGN_PATH = ("src", "shared", "Config", "CampaignConfig.lua")
LANDING_PATH = ("src", "server", "Round", "Campaign", "Landing.lua")
FINALE_PATH = ("src", "server", "Round", "Campaign", "Finale.lua")
SWITCH_PATH = ("src", "shared", "Models", "PowerSwitchModel.lua")
MODELKIT_PATH = ("src", "server", "Round", "Campaign", "ModelKit.lua")
CUTSCENE_PATH = ("src", "client", "Effects", "CutsceneController.lua")
SURVIVOR_PATH = ("src", "server", "Survivors", "SurvivorService.lua")
PROMPT_PATH = ("src", "client", "UI", "PromptController.lua")
ATTRIBUTES_PATH = ("src", "shared", "Net", "Attributes.lua")
ESCAPE_PATH = ("src", "server", "Round", "Campaign", "Cutscene.lua")
CARD_PATH = ("src", "client", "UI", "CampaignController.lua")
MUSIC_PATH = ("src", "client", "Audio", "MusicController.lua")
CAMPAIGN_MODULES = os.path.join("src", "server", "Round", "Campaign") + os.sep


# ── a small reader for Luau table constructors (campaign_ladder.py's) ───────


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
    def __init__(self, toks):
        self.toks = [(k, v) for k, v, _, _ in toks if k not in ("space", "comment", "longcomment")]
        self.at = 0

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
            return Sym(name)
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


def table_after(text, marker):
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
    return Parser(collected).table()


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
    """code_of, and blind to how stylua wraps a line: no space just inside a bracket
    and no trailing comma before a closing one."""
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


def first_difference(expected, actual):
    """Where two tight() texts part, as a few words of each either side."""
    at = next((i for i, (a, b) in enumerate(zip(expected, actual)) if a != b), min(len(expected), len(actual)))
    low = max(at - 40, 0)
    return f"The port has …{expected[low:at + 50]}… where the Luau has …{actual[low:at + 50]}…"


# ── the config, read from the Luau ──────────────────────────────────────────

try:
    CC = read(*CAMPAIGN_PATH)
    LANDING = table_after(CC, "CampaignConfig.Landing = table.freeze({")
    FINALE = table_after(CC, "CampaignConfig.Finale = table.freeze({")
    FINALE_WAVES = table_after(CC, "CampaignConfig.FinaleWaves = table.freeze({")
    MODELS = table_after(CC, "CampaignConfig.Models = table.freeze({")
    COPY = table_after(CC, "CampaignConfig.Copy = table.freeze({")
    CUTSCENE_BLOCK = CC[CC.index("CampaignConfig.Cutscene = table.freeze({") :]

    def cutscene_number(key):
        match = re.search(rf"^\t{key} = (-?[\d.]+),", CUTSCENE_BLOCK, re.M)
        if not match:
            raise ConfigError(f"Cutscene.{key} not found")
        return number(match.group(1))

    LANDING_FROM_MAST = cutscene_number("LandingFromMast")
    PENALTY = LANDING["SourcePenalty"]
except (ConfigError, OSError, KeyError, ValueError, AttributeError, IndexError, TypeError) as err:
    print(f"campaign finale: FAILED\n  - could not read the config this checks: {type(err).__name__}: {err}", file=sys.stderr)
    sys.exit(1)


# ── vectors (x, y, z) ───────────────────────────────────────────────────────


def v(x, y, z):
    return (float(x), float(y), float(z))


def add(a, b):
    return (a[0] + b[0], a[1] + b[1], a[2] + b[2])


def scale(a, k):
    return (a[0] * k, a[1] * k, a[2] * k)


def magnitude(a):
    return math.sqrt(a[0] * a[0] + a[1] * a[1] + a[2] * a[2])


def unit(a):
    m = magnitude(a)
    return (a[0] / m, a[1] / m, a[2] / m)


def dot(a, b):
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


def cross(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


UP = v(0, 1, 0)
X_AXIS = v(1, 0, 0)


# ── the port ────────────────────────────────────────────────────────────────
#
# Every function below is a line-for-line port of the Luau one named beside it,
# and LUAU_PORTED is that Luau exactly as this port was written from it
# (comments dropped, spacing collapsed: see tight). Changing a rule is changing
# both: the Luau, the Python beside it, and the entry.

LUAU_PORTED = (
    (
        LANDING_PATH,
        "local function flatDistance(",
        "flat_distance",
        "local function flatDistance(a: Vector3, b: Vector3): number return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude end",
    ),
    (
        LANDING_PATH,
        "function Landing.facing(",
        "facing",
        "function Landing.facing(lz: Vector3, board: Vector3, foot: Vector3): Vector3 "
        "local toward = Vector3.new(board.X - lz.X, 0, board.Z - lz.Z) if toward.Magnitude < 1e-3 then "
        "toward = Vector3.new(foot.X - lz.X, 0, foot.Z - lz.Z) end if toward.Magnitude < 1e-3 then "
        "toward = Vector3.xAxis end return toward:Cross(UP).Unit end",
    ),
    (
        LANDING_PATH,
        "function Landing.pick(",
        "pick",
        "function Landing.pick(input: LandingInput): Landing local site, foot = input.site, input.foot "
        "local pad = nil local best, bestScore = nil, math.huge local fallback, fallbackScore = nil, math.huge "
        "for _, candidate in input.candidates do local position = candidate.position "
        "local grounded = math.abs(position.Y - input.siteGround) <= LANDING.FloorBand "
        "if grounded and flatDistance(position, foot) >= CUTSCENE.LandingFromMast then "
        "local penalty = LANDING.SourcePenalty[candidate.source] or LANDING.SourcePenalty.Ring "
        "local score = math.abs(flatDistance(position, site) - LANDING.PreferDistance) + penalty "
        "if candidate.skyClear and candidate.maxStep <= LANDING.MaxStep then if candidate.source == \"Pad\" then "
        "pad = pad or candidate elseif score < bestScore then best, bestScore = candidate, score end end "
        "if score < fallbackScore then fallback, fallbackScore = candidate, score end end end "
        "local chosen = pad or best local position, hover, source if chosen then "
        "position, hover, source = chosen.position, 0, chosen.source elseif fallback then "
        "position = fallback.position "
        "hover = math.clamp(fallback.obstacleTop - position.Y + LANDING.HoverPad, 0, LANDING.HoverMax) "
        "source = \"Hover\" else local out = Vector3.new(site.X - foot.X, 0, site.Z - foot.Z) "
        "local first = input.candidates[1] if out.Magnitude < 1e-3 and first then "
        "out = Vector3.new(first.position.X - foot.X, 0, first.position.Z - foot.Z) end "
        "if out.Magnitude < 1e-3 then out = Vector3.xAxis end "
        "position = Vector3.new(foot.X, input.siteGround, foot.Z) + out.Unit * CUTSCENE.LandingFromMast "
        "hover = LANDING.HoverMax source = \"Hover\" end return {position = position, "
        "facing = Landing.facing(position, site, foot), hover = hover, board = site, source = source} end",
    ),
    (
        FINALE_PATH,
        "function Finale.switchSpots(",
        "switch_spots",
        "function Finale.switchSpots(foot: Vector3, approach: Vector3): {Vector3} "
        "local toward = Vector3.new(approach.X, 0, approach.Z) "
        "toward = if toward.Magnitude > 1e-6 then toward.Unit else Vector3.xAxis "
        "local step = 2 * math.pi / FINALE.SwitchBearings local spots = {} "
        "for _, distance in FINALE.SwitchDistances do for k = 0, FINALE.SwitchBearings - 1 do "
        "local angle = math.ceil(k / 2) * (if k % 2 == 1 then step else -step) "
        "local c, s = math.cos(angle), math.sin(angle) "
        "local direction = Vector3.new(toward.X * c + toward.Z * s, 0, toward.Z * c - toward.X * s) "
        "table.insert(spots, foot + direction * distance) end end return spots end",
    ),
    (
        MODELKIT_PATH,
        "local function squash(",
        "squash",
        'local function squash(name: string): string return string.lower((string.gsub(name, "[^%w]", ""))) end',
    ),
    (
        MODELKIT_PATH,
        "function ModelKit.fold(",
        "fold",
        'function ModelKit.fold(name: string): string if typeof(name) ~= "string" then return "" end '
        'local folded = squash(name) if #folded > 1 and string.sub(folded, -1) == "s" then '
        "folded = string.sub(folded, 1, -2) end return folded end",
    ),
    (
        MODELKIT_PATH,
        "function ModelKit.numbered(",
        "numbered",
        'function ModelKit.numbered(name: string, base: string): number? if typeof(name) ~= "string" or '
        'typeof(base) ~= "string" then return nil end local wanted = ModelKit.fold(base) if wanted == "" then '
        "return nil end if ModelKit.fold(name) == wanted then return 0 end "
        'local stem, digits = string.match(name, "^(.-)[%s%p]*(%d+)[%s%p]*$") '
        "if stem and ModelKit.fold(stem) == wanted then return tonumber(digits) end return nil end",
    ),
    (
        CUTSCENE_PATH,
        "local function foldName(",
        "fold_name",
        'local function foldName(name: string): string return (string.gsub(string.lower(name), "[^%w]", "")) end',
    ),
    (
        CUTSCENE_PATH,
        "local function isRedLightName(",
        "is_red_light_name",
        "local function isRedLightName(name: string): boolean local folded = foldName(name) "
        'local base = "redbeaconlight" if string.sub(folded, 1, #base) ~= base then return false end '
        'local rest = string.sub(folded, #base + 1) return rest == "" or rest == "s" or '
        'string.match(rest, "^s?%d+$") ~= nil end',
    ),
)


def flat_distance(a, b):
    return magnitude(v(a[0] - b[0], 0, a[2] - b[2]))


def facing(lz, board, foot):
    toward = v(board[0] - lz[0], 0, board[2] - lz[2])
    if magnitude(toward) < 1e-3:
        toward = v(foot[0] - lz[0], 0, foot[2] - lz[2])
    if magnitude(toward) < 1e-3:
        toward = X_AXIS
    return unit(cross(toward, UP))


def pick(given):
    site, foot = given["site"], given["foot"]
    pad = None
    best, best_score = None, math.inf
    fallback, fallback_score = None, math.inf
    for candidate in given["candidates"]:
        position = candidate["position"]
        grounded = abs(position[1] - given["siteGround"]) <= LANDING["FloorBand"]
        if grounded and flat_distance(position, foot) >= LANDING_FROM_MAST:
            penalty = PENALTY.get(candidate["source"], PENALTY["Ring"])
            score = abs(flat_distance(position, site) - LANDING["PreferDistance"]) + penalty
            if candidate["skyClear"] and candidate["maxStep"] <= LANDING["MaxStep"]:
                if candidate["source"] == "Pad":
                    pad = pad or candidate
                elif score < best_score:
                    best, best_score = candidate, score
            if score < fallback_score:
                fallback, fallback_score = candidate, score
    chosen = pad or best
    if chosen:
        position, hover, source = chosen["position"], 0, chosen["source"]
    elif fallback:
        position = fallback["position"]
        hover = min(max(fallback["obstacleTop"] - position[1] + LANDING["HoverPad"], 0), LANDING["HoverMax"])
        source = "Hover"
    else:
        out = v(site[0] - foot[0], 0, site[2] - foot[2])
        first = given["candidates"][0] if given["candidates"] else None
        if magnitude(out) < 1e-3 and first:
            out = v(first["position"][0] - foot[0], 0, first["position"][2] - foot[2])
        if magnitude(out) < 1e-3:
            out = X_AXIS
        position = add(v(foot[0], given["siteGround"], foot[2]), scale(unit(out), LANDING_FROM_MAST))
        hover = LANDING["HoverMax"]
        source = "Hover"
    return {
        "position": position,
        "facing": facing(position, site, foot),
        "hover": hover,
        "board": site,
        "source": source,
    }


def switch_spots(foot, approach):
    toward = v(approach[0], 0, approach[2])
    toward = unit(toward) if magnitude(toward) > 1e-6 else X_AXIS
    step = 2 * math.pi / FINALE["SwitchBearings"]
    spots = []
    for distance in FINALE["SwitchDistances"]:
        for k in range(FINALE["SwitchBearings"]):
            angle = math.ceil(k / 2) * (step if k % 2 == 1 else -step)
            c, s = math.cos(angle), math.sin(angle)
            direction = v(toward[0] * c + toward[2] * s, 0, toward[2] * c - toward[0] * s)
            spots.append(add(foot, scale(direction, distance)))
    return spots


def squash(name):
    return re.sub(r"[^0-9A-Za-z]", "", name).lower()


def fold(name):
    if not isinstance(name, str):
        return ""
    folded = squash(name)
    if len(folded) > 1 and folded[-1] == "s":
        folded = folded[:-1]
    return folded


# Lua's %p: ASCII punctuation; %s: whitespace.
_PUNCT = r"!-/:-@\[-`{-~"
_NUMBERED = re.compile(rf"^(.*?)[\s{_PUNCT}]*(\d+)[\s{_PUNCT}]*$", re.S)


def numbered(name, base):
    if not isinstance(name, str) or not isinstance(base, str):
        return None
    wanted = fold(base)
    if wanted == "":
        return None
    if fold(name) == wanted:
        return 0
    match = _NUMBERED.match(name)
    if match and fold(match.group(1)) == wanted:
        return int(match.group(2))
    return None


def fold_name(name):
    return re.sub(r"[^0-9a-z]", "", name.lower())


def is_red_light_name(name):
    folded = fold_name(name)
    base = "redbeaconlight"
    if folded[: len(base)] != base:
        return False
    rest = folded[len(base):]
    return rest == "" or rest == "s" or re.fullmatch(r"s?\d+", rest) is not None


def pulse(t, period, on, floor):
    """Section 16.4: v in [floor, 1]; t is the server's clock, so every client is in phase."""
    phase = t % period
    if phase < on:
        return 1
    fall = (phase - on) / (period - on)
    return floor + (1 - floor) * (1 - fall) ** 2


# ── the checks ──────────────────────────────────────────────────────────────

problems = []


def check(ok, message):
    if not ok:
        problems.append(message)
    return ok


def near(a, b, eps=1e-6):
    return magnitude(v(a[0] - b[0], a[1] - b[1], a[2] - b[2])) <= eps


def candidate(x, z, source="Ring", y=0.0, sky=True, step=0.0, top=None):
    position = v(x, y, z)
    return {
        "position": position,
        "source": source,
        "skyClear": sky,
        "maxStep": step,
        "obstacleTop": position[1] if top is None else top,
    }


def landing_input(candidates, site=v(0, 0, 0), foot=None, ground=0.0):
    return {"site": site, "siteGround": ground, "foot": foot or site, "candidates": candidates}


def door_faces_board(result):
    """With the nose along `facing` (lookAt), the open LEFT door, the model's -X, is
    -RightVector = UP x facing; it must point at the board."""
    toward = v(result["board"][0] - result["position"][0], 0, result["board"][2] - result["position"][2])
    if magnitude(toward) < 1e-3:
        return True
    door = cross(UP, result["facing"])
    return dot(unit(door), unit(toward)) > 0.999


def config_checks():
    check(
        LANDING_FROM_MAST >= LANDING["MinFromMast"],
        f"Cutscene.LandingFromMast ({LANDING_FROM_MAST}) is under the {LANDING['MinFromMast']} studs the plan asks "
        f"a landing zone to keep from the mast at least (Landing.MinFromMast, which it supersedes)",
    )
    check(
        PENALTY["Pad"] < PENALTY["SupplyDrop"] < PENALTY["Ring"],
        f"Landing.SourcePenalty must rank a pad, then a supply drop, then a ring sample: {PENALTY}",
    )
    check(0 <= LANDING["HoverPad"] <= LANDING["HoverMax"], "Landing.HoverPad must sit between 0 and HoverMax")
    for key in ("Clearance", "SkyCheck", "MaxStep", "FloorBand", "PreferDistance", "SearchRadius", "Bearings"):
        check(LANDING[key] > 0, f"Landing.{key} is {LANDING[key]}; it must be above 0")
    radii = LANDING["RingRadii"]
    check(radii == sorted(radii) and radii[0] > 0, f"Landing.RingRadii must climb from above 0: {radii}")
    check(
        LANDING["SearchRadius"] >= max(radii),
        f"Landing.SearchRadius ({LANDING['SearchRadius']}) is short of the furthest ring sample ({max(radii)})",
    )

    distances, bearings = FINALE["SwitchDistances"], FINALE["SwitchBearings"]
    check(
        distances == sorted(distances) and distances[0] > 0,
        f"Finale.SwitchDistances must climb from above 0, nearest first: {distances}",
    )
    check(
        bearings >= 4 and bearings % 2 == 0,
        f"Finale.SwitchBearings is {bearings}: an even count of at least 4, so the search ends straight behind",
    )
    check(FINALE["SwitchUp"] > 0, "Finale.SwitchUp must lift the room test off the floor")
    for key in ("ProceduralRedSize", "RedRange", "RedBrightness", "LureEvery", "LureBase", "LureCap"):
        check(FINALE[key] > 0, f"Finale.{key} is {FINALE[key]}; it must be above 0")
    check(0 < FINALE["StandbyTransparency"] < 1, "Finale.StandbyTransparency must be half see-through, not gone")
    finale_seconds = sum(row["duration"] for row in FINALE_WAVES)
    check(
        finale_seconds > FINALE["ChopperCallAt"] > FINALE["LastCallAt"] > 0,
        f"the chopper's callouts ({FINALE['ChopperCallAt']} s and {FINALE['LastCallAt']} s left) must fall inside "
        f"the {finale_seconds} s finale, the minute out before the last call",
    )
    for key in ("PowerLure", "Lure"):
        row = FINALE[key]
        check(row["Radius"] > 0 and row["Seconds"] > 0, f"Finale.{key} needs a radius and a duration")
    check(
        len(FINALE["PowerPanicWaves"]) == 8 and FINALE["PowerPanicWaves"][0] == 0,
        "Finale.PowerPanicWaves is a per-roster row of 8 and a solo POWER ON never panics",
    )
    check(
        COPY.get("PromptVerb") == "POWER ON" and COPY.get("PromptMast") == "RADIO MAST",
        "the prompt reads HOLD E · POWER ON — RADIO MAST: Copy.PromptVerb and Copy.PromptMast changed",
    )
    check(
        "beacon" not in (COPY.get("PromptMast", "") + COPY.get("PromptSignal", "")).lower(),
        "the word beacon is in a POWER ON prompt label",
    )


def landing_checks():
    lfm, prefer = LANDING_FROM_MAST, LANDING["PreferDistance"]
    band, steepest = LANDING["FloorBand"], LANDING["MaxStep"]

    # A pad, then supply drops, then ring samples.
    result = pick(
        landing_input(
            [
                candidate(prefer, 3, "Ring"),
                candidate(prefer, -3, "SupplyDrop"),
                candidate(0, prefer + 60, "Pad"),
            ]
        )
    )
    check(
        result["source"] == "Pad" and near(result["position"], v(0, 0, prefer + 60)),
        f"Landing.pick did not take the passing Helicopter Pad over closer supply drops and ring samples: {result}",
    )
    pads = [candidate(lfm + 25, 0, "Pad"), candidate(0, lfm + 5, "Pad"), candidate(prefer, 3, "Ring")]
    result = pick(landing_input(pads))
    check(
        result["source"] == "Pad" and near(result["position"], pads[0]["position"]),
        "of two passing pads Landing.pick must take the first (gather lists them nearest the mast's foot first)",
    )
    result = pick(landing_input([candidate(prefer, 3, "Ring"), candidate(prefer, -3, "SupplyDrop")]))
    check(
        result["source"] == "SupplyDrop",
        f"at the same distance a supply drop must beat a ring sample (SourcePenalty): {result}",
    )
    gap = (PENALTY["Ring"] - PENALTY["SupplyDrop"]) / 2
    result = pick(landing_input([candidate(prefer, 0, "Ring"), candidate(prefer + gap, 0, "SupplyDrop")]))
    check(
        result["source"] == "SupplyDrop",
        "a supply drop a little further from PreferDistance than a ring sample must still win by its penalty",
    )
    result = pick(landing_input([candidate(lfm + 2, 0, "Ring"), candidate(prefer + 1, 0, "Ring")]))
    check(
        near(result["position"], v(prefer + 1, 0, 0)),
        "between ring samples Landing.pick must take the one nearer PreferDistance from the site",
    )
    result = pick(landing_input([candidate(prefer, 0, "Ring"), candidate(prefer, 5, "Ring")]))
    check(near(result["position"], v(prefer, 0, 0)), "on a tie Landing.pick must keep the first candidate in order")

    # What never passes.
    rejected = (
        (candidate(prefer, 0, "Pad", sky=False), "a pad under something (no open sky)"),
        (candidate(prefer, 0, "SupplyDrop", step=steepest + 0.5), "a supply drop steeper than MaxStep"),
        (candidate(prefer, 0, "Ring", y=band + 0.5), "a place above the floor band"),
        (candidate(prefer, 0, "Ring", y=-band - 0.5), "a place below the floor band"),
        (candidate(lfm - 0.1, 0, "Pad"), "a pad inside LandingFromMast of the mast's foot"),
        (candidate(0, -(lfm - 1), "Ring"), "a ring sample inside LandingFromMast of the mast's foot"),
    )
    fallback = candidate(-(prefer + 50), 0, "Ring")
    for bad, what in rejected:
        result = pick(landing_input([bad, fallback]))
        check(
            near(result["position"], fallback["position"]) and result["source"] == "Ring",
            f"Landing.pick took {what}: {result}",
        )
    passing = (
        (candidate(prefer, 0, "Ring", step=steepest), "a place exactly MaxStep steep"),
        (candidate(prefer, 0, "Ring", y=band), "a place exactly FloorBand above the site's ground"),
        (candidate(lfm, 0, "Ring"), "a place exactly LandingFromMast from the foot"),
    )
    for good, what in passing:
        result = pick(landing_input([good, fallback]))
        check(near(result["position"], good["position"]), f"Landing.pick refused {what}")

    # LandingFromMast is measured flat from the mast's foot, not from the site.
    foot = v(-8, 0, 0)
    near_foot = candidate(lfm - 4, 0, "Ring")  # lfm - 4 from the site, lfm + 4 from the foot
    result = pick(landing_input([near_foot], foot=foot))
    check(near(result["position"], near_foot["position"]), "Landing.pick measured LandingFromMast from the site")
    beside_foot = candidate(-8, lfm - 2, "Ring")  # beyond it from the site, inside it from the foot
    result = pick(landing_input([beside_foot, fallback], foot=foot))
    check(
        near(result["position"], fallback["position"]),
        "Landing.pick took a place within LandingFromMast of the mast's foot because it was far enough from the site",
    )
    # A foot far overhead (a mast on a cliff): flat, its height counts for nothing.
    under = candidate(prefer, 0, "Ring")
    result = pick(landing_input([under, fallback], foot=v(prefer + lfm - 10, 400, 0)))
    check(
        near(result["position"], fallback["position"]),
        "Landing.pick measured LandingFromMast in 3D: a place inside it flat from the foot passed because the "
        "foot stands high above it",
    )

    # Nothing open: hover over the best place with ground.
    tops = ((10, 10 + LANDING["HoverPad"]), (60, LANDING["HoverMax"]), (-30, 0))
    for rise, hover in tops:
        result = pick(landing_input([candidate(prefer, 0, "Ring", sky=False, top=rise)]))
        check(
            result["source"] == "Hover" and abs(result["hover"] - hover) < 1e-9,
            f"with nothing open and the highest obstacle {rise} studs up, Landing.pick must hover {hover} up "
            f"(obstacle top + HoverPad, between 0 and HoverMax): {result}",
        )
    result = pick(
        landing_input(
            [
                candidate(lfm - 5, 0, "Ring", sky=False, top=2),
                candidate(prefer + 30, 0, "Ring", step=steepest + 3, top=4),
                candidate(prefer + 2, 0, "SupplyDrop", sky=False, top=8),
            ]
        )
    )
    check(
        result["source"] == "Hover"
        and near(result["position"], v(prefer + 2, 0, 0))
        and abs(result["hover"] - (8 + LANDING["HoverPad"])) < 1e-9,
        f"with nothing passing, Landing.pick must hover over the best-scoring place with ground, never one "
        f"inside LandingFromMast of the foot: {result}",
    )
    result = pick(landing_input([candidate(prefer, 0, "Ring", y=band + 5), candidate(lfm - 10, 0, "Ring")]))
    check(
        result["source"] == "Hover" and abs(result["hover"] - LANDING["HoverMax"]) < 1e-9,
        f"with no place with ground that keeps from the mast, Landing.pick must still answer (HoverMax up): {result}",
    )
    result = pick(landing_input([], site=v(5, 2, 0), foot=v(0, 0, 0), ground=2))
    check(
        result["source"] == "Hover"
        and abs(flat_distance(result["position"], v(0, 0, 0)) - lfm) < 1e-6
        and abs(result["position"][1] - 2) < 1e-9
        and dot(unit(v(result["position"][0], 0, result["position"][2])), X_AXIS) > 0.999,
        f"with no candidate at all, Landing.pick must hover LandingFromMast out from the foot on the site's side, "
        f"on the site's ground: {result}",
    )
    result = pick(landing_input([]))
    check(
        all(math.isfinite(c) for c in result["position"] + result["facing"]),
        f"Landing.pick answered NaN with the site on the foot and no candidate: {result}",
    )

    # The nose: the open left door toward the site's board, every time.
    sites = (v(0, 0, 0), v(12, 3, -40), v(-200, -6, 75))
    for site in sites:
        for bearing in range(0, 360, 30):
            angle = math.radians(bearing)
            lz = add(site, v(math.cos(angle) * prefer, 0, math.sin(angle) * prefer))
            result = pick(landing_input([candidate(lz[0], lz[2], "Ring", y=site[1])], site=site, ground=site[1]))
            expected = unit(cross(v(site[0] - lz[0], 0, site[2] - lz[2]), UP))
            check(
                result["board"] == site
                and near(result["facing"], expected, 1e-9)
                and abs(magnitude(result["facing"]) - 1) < 1e-9
                and result["facing"][1] == 0
                and door_faces_board(result),
                f"Landing.pick's facing is not flat(board - lz):Cross(Vector3.yAxis).Unit with the door toward the "
                f"site (site {site}, landing zone {lz}): {result}",
            )
    check(
        near(facing(v(3, 0, 3), v(3, 9, 3), v(0, 0, 0)), unit(cross(v(-3, 0, -3), UP))),
        "Landing.facing with the board on the landing zone must turn the door toward the foot instead",
    )
    check(
        near(facing(v(1, 0, 1), v(1, 0, 1), v(1, 5, 1)), unit(cross(X_AXIS, UP))),
        "Landing.facing with board, landing zone and foot together must fall back to +X, never NaN",
    )


def switch_checks():
    foot = v(10, 4, -20)
    approach = unit(v(3, 0, 4))
    spots = switch_spots(foot, approach)
    distances, bearings = FINALE["SwitchDistances"], FINALE["SwitchBearings"]
    check(len(spots) == len(distances) * bearings, f"Finale.switchSpots gave {len(spots)} spots, not {len(distances) * bearings}")
    step = 360 / bearings
    turns = [0]
    for k in range(1, bearings):
        turns.append(math.ceil(k / 2) * (1 if k % 2 == 1 else -1))
    for index, spot in enumerate(spots):
        ring, k = divmod(index, bearings)
        offset = v(spot[0] - foot[0], spot[1] - foot[1], spot[2] - foot[2])
        expected_turn = turns[k] * step
        # Turned by +angle about +Y the way CFrame.Angles(0, angle, 0) turns: +X toward -Z.
        expected = v(
            approach[0] * math.cos(math.radians(expected_turn)) + approach[2] * math.sin(math.radians(expected_turn)),
            0,
            approach[2] * math.cos(math.radians(expected_turn)) - approach[0] * math.sin(math.radians(expected_turn)),
        )
        check(
            abs(offset[1]) < 1e-9
            and abs(magnitude(offset) - distances[ring]) < 1e-9
            and near(unit(offset), expected, 1e-9),
            f"Finale.switchSpots' spot {index + 1} is not {distances[ring]} studs out at {expected_turn:+.0f} degrees "
            f"from the approach, at the foot's height: {spot}",
        )
    check(near(spots[0], add(foot, scale(approach, distances[0]))), "the first switch spot is not straight toward the team")
    behind = spots[bearings - 1]
    check(
        near(unit(v(behind[0] - foot[0], 0, behind[2] - foot[2])), scale(approach, -1), 1e-9),
        "each ring of switch spots must end straight behind the mast from the team",
    )
    plain = switch_spots(foot, v(6, 9, 8))
    check(
        near(plain[0], add(foot, scale(unit(v(6, 0, 8)), distances[0]))),
        "Finale.switchSpots must flatten and normalise the approach it is given",
    )
    lost = switch_spots(foot, v(0, 5, 0))
    check(near(lost[0], add(foot, scale(X_AXIS, distances[0]))), "Finale.switchSpots with no approach must start at +X")


def pulse_checks():
    for prefix, label in (("Pulse", "powered"), ("Standby", "standby")):
        period, on, floor = FINALE[f"{prefix}Period"], FINALE[f"{prefix}On"], FINALE[f"{prefix}Floor"]
        check(0 < on < period, f"Finale.{prefix}On must fall inside {prefix}Period ({label})")
        check(0 < floor < 1, f"Finale.{prefix}Floor is {floor}: the {label} red lights are never fully off")
        samples = [pulse(i * period / 600, period, on, floor) for i in range(1201)]
        check(max(samples) == 1, f"the {label} pulse never reaches its peak of 1")
        check(min(samples) >= floor - 1e-12, f"the {label} pulse falls below its floor {floor}")
        check(min(samples) <= floor + 0.01, f"the {label} pulse never comes down to its floor {floor}")
        check(
            all(pulse(t, period, on, floor) == 1 for t in (0, on * 0.5, on - 1e-9)),
            f"the {label} pulse is not at its peak through the flash",
        )
        fall = [pulse(on + (period - on) * i / 100, period, on, floor) for i in range(100)]
        check(all(a >= b for a, b in zip(fall, fall[1:])), f"the {label} pulse rises again before the next flash")
        check(
            all(abs(pulse(t, period, on, floor) - pulse(t + 7 * period, period, on, floor)) < 1e-9 for t in (0.1, 0.7, 1.3)),
            f"the {label} pulse is not periodic in {prefix}Period",
        )
    flashes = 60 / FINALE["PulsePeriod"]
    check(
        36 <= flashes <= 44,
        f"Finale.PulsePeriod gives {flashes:.1f} flashes a minute: an aviation obstruction light is about forty",
    )
    check(
        FINALE["StandbyPeriod"] > FINALE["PulsePeriod"],
        "the standby pulse must be slower than the powered one, so power-on reads as a change",
    )

    # The preview pulses a powered mast by the very same formula.
    cutscene = tight(body_of(read(*CUTSCENE_PATH), "local function pulseRedLights(") or "")
    for piece in (
        "local phase = serverNow() % FINALE.PulsePeriod",
        "if phase >= FINALE.PulseOn then",
        "local fall = (phase - FINALE.PulseOn) / (FINALE.PulsePeriod - FINALE.PulseOn)",
        "v = FINALE.PulseFloor + (1 - FINALE.PulseFloor) * (1 - fall) ^ 2",
        "light.glow.Brightness = FINALE.RedBrightness * v",
        "part.Transparency = (1 - v) * 0.6",
    ):
        check(
            piece in cutscene,
            f"CutsceneController's pulseRedLights no longer has `{piece}`: the preview and the real finale must "
            f"pulse a powered mast by section 16.4's one formula",
        )


MATCH = (
    "Red Beacon Light",
    "red beacon lights",
    "Red Beacon Light 3",
    "RedBeaconLight",
    "RED BEACON LIGHT",
    "Red_Beacon_Light_2",
    "Red Beacon Light12",
    "Red Beacon Lights 3",
)
NO_MATCH = (
    "Beacon 1",
    "Red Light",
    "Beacon",
    "Red Beacon",
    "Beacon Light",
    "Finale Beacon",
    "Red Beacon Lamp",
    "Red Beacon Light Housing",
)


def name_checks():
    base = MODELS["RedBeaconLight"]
    check(base == "Red Beacon Light", f"Models.RedBeaconLight is {base!r}, not the contract's \"Red Beacon Light\"")
    for name in MATCH:
        check(numbered(name, base) is not None, f"ModelKit does not take {name!r} for a {base}")
        check(is_red_light_name(name), f"the cutscene preview does not take {name!r} for a {base}")
    for name in NO_MATCH:
        check(numbered(name, base) is None, f"ModelKit takes {name!r} for a {base}")
        check(not is_red_light_name(name), f"the cutscene preview takes {name!r} for a {base}")
    check(numbered("Red Beacon Light 3", base) == 3, "ModelKit reads the wrong number off \"Red Beacon Light 3\"")
    check(numbered("Power Switch", MODELS["PowerSwitch"]) == 0, "ModelKit does not take \"Power Switch\" for itself")
    check(numbered("power_switch", MODELS["PowerSwitch"]) == 0, "ModelKit does not fold \"power_switch\"")
    check(numbered("Helicopter Pad 2", MODELS["HelicopterPad"]) == 2, "ModelKit does not number a second pad")

    finale = read(*FINALE_PATH)
    check(
        "ModelKit.findAll(beacon, MODELS.RedBeaconLight)" in finale,
        "Finale.lua no longer finds the Red Beacon Lights with ModelKit.findAll, the rule ported here",
    )
    tight_finale = tight(finale)
    check(
        "local beacon, empty = nil, nil if root then beacon, empty = ModelKit.findBeacon(root) end" in tight_finale
        and "ModelKit.childNamed(beacon, MODELS.PowerSwitch)" in finale,
        "Finale.lua no longer finds the Finale Beacon (findBeacon, live map) and its Power Switch (childNamed, "
        "inside it) the section 16.3 way",
    )
    tight_modelkit = tight(read(*MODELKIT_PATH))
    for snippet, what in BEACON_GUARDS:
        check(snippet in tight_modelkit, f"ModelKit: {what}")
    check(
        "local count = #ModelKit.beaconsIn(root)" in tight_finale,
        "Finale.arm no longer counts the radio masts with ModelKit.beaconsIn, so a second mast could pass "
        "without a warning",
    )
    # Crossroads' puzzle finds "Beacon <n>" by folded name: nothing Finale puts up may answer to it.
    named = set(re.findall(r'\bprop\(\s*"([^"]+)"', finale))
    named |= set(re.findall(r'\.Name = "([^"]+)"', finale))
    named |= set(re.findall(r'local GLOW_NAME = "([^"]+)"', finale))
    named |= {MODELS["RedBeaconLight"], MODELS["PowerSwitch"], MODELS["Panel"]}
    # The switch box's parts are the rows of its own model, and the Box it makes by hand.
    check(
        "PowerSwitchModel.build(" in finale,
        "Finale.lua no longer builds its switch box from PowerSwitchModel, whose part names are read below",
    )
    switch = read(*SWITCH_PATH)
    named |= set(re.findall(r'\{\s*"([^"]+)",\s*V\(', switch)) | set(re.findall(r'\bnewPart\("([^"]+)"', switch))
    check(len(named) >= 30, f"found only {sorted(named)} as the names Finale puts up; the name test is not reading them")
    for name in sorted(named):
        check(
            re.fullmatch(r"beacon\d+", fold(name)) is None,
            f"Finale names something {name!r}, which folds to Crossroads' beacon puzzle's names",
        )


# The POWER ON hold and prompt, each with the condition in front of it (tight() text).
SURVIVOR_GUARDS = (
    (
        'Rescue = "Rescue", Resupply = "Resupply", Give = "Give", PowerOn = "PowerOn", Work = "Work"})',
        "INTERACT no longer has PowerOn beside Classic's kinds",
    ),
    (
        "if CollectionService:HasTag(target, Attributes.CampaignPowerTag) then local campaign = "
        'Registry.find("CampaignService") if campaign and typeof(campaign.canPowerOn) == "function" then '
        "local ok, can = pcall(campaign.canPowerOn, campaign, target) if ok and can == true then",
        "_classify's POWER ON is no longer behind the FL_CampaignPower tag and CampaignService:canPowerOn",
    ),
    (
        'return INTERACT.PowerOn, nil, seconds, "Power On" end end end if GameConfig.RespawnClosetsEnabled',
        "_classify's POWER ON branch no longer sits just before the closet's, Classic's kinds untouched",
    ),
    (
        "local subject = targetPlayer and targetPlayer.Name or target.Name if kind == INTERACT.PowerOn then "
        "subject = tostring(Workspace:GetAttribute(Attributes.Game.CampaignMastLabel) or subject) "
        "elseif kind == INTERACT.Pour then subject = CampaignConfig.Copy.PromptCan "
        "elseif work then subject = WorkHolds.subjectOf(work, target) end "
        "Remotes.Event.InteractPromptChanged:FireClient(player, {visible = true, verb = verb, subject = subject, "
        "duration = record.interaction.duration, player = targetPlayer, elapsed = elapsed})",
        "_beginInteract's hold reply no longer names Classic's subject outside POWER ON, Campaign's fuel and Round/WorkHolds",
    ),
    (
        'elseif kind == INTERACT.PowerOn then local campaign = Registry.find("CampaignService") if campaign and '
        'typeof(campaign.onPowerOn) == "function" then task.spawn(function() pcall(campaign.onPowerOn, campaign, '
        "player, target) end) end end end",
        "_completeInteraction's POWER ON no longer hands the finished hold to CampaignService:onPowerOn, "
        "spawned, as the last branch",
    ),
)
# A passing pad wins outright (D-a), so only pads the team can reach count.
LANDING_GUARDS = (
    (
        "for _, pad in padsIn(root, foot) do local centre = centreOf(pad) if centre and flatDistance(centre, site) "
        "<= LANDING.SearchRadius then table.insert(pads, pad)",
        "Landing.gather no longer keeps only the Helicopter Pads within SearchRadius of the finale site: a pad "
        "wins outright when it passes, so one across the map would take the landing zone",
    ),
    (
        "for _, pad in pads do local centre = centreOf(pad) if centre then table.insert(tried, {pad = pad, "
        'candidate = add(centre.X, centre.Z, "Pad")}) end end',
        "Landing.gather's Pad candidates no longer come from the pads kept within SearchRadius",
    ),
    # Where the ground test sees past the Finale Beacon, only the pads kept above that are inside it are
    # ground: never the mast's hut, legs or plinth, and never a pad the search does not measure.
    (
        "local keep: {Instance} = {} if beacon then for _, pad in pads do if pad:IsDescendantOf(beacon) then "
        "table.insert(keep, pad) end end end",
        "Landing.gather no longer stands only on the kept Helicopter Pads that are inside the Finale Beacon "
        "where it sees past the mast: the mast's own parts could be landed on, or a pad in it never stood on",
    ),
    (
        "local ground = ModelKit.groundBelow(start, through, FLOOR_FROM - 3 + LANDING.FloorBand + 1, keep)",
        "Landing's groundAt no longer sees past the Finale Beacon but for the pads inside it (ModelKit.groundBelow's "
        "keep)",
    ),
)
# report explains a hover by pick's own tests: failedTests is each of pick's four conditions, negated,
# so the Output never blames a test pick does not apply, nor misses one it does.
PICK_TESTS = (
    "math.abs(position.Y - input.siteGround) <= LANDING.FloorBand",
    "flatDistance(position, foot) >= CUTSCENE.LandingFromMast",
    "candidate.skyClear",
    "candidate.maxStep <= LANDING.MaxStep",
)
# The radio mast: ModelKit's name rule (fold, ported above) in findFirst's order, the exact name anywhere
# first, over what the cutscene preview's findFinaleBeacon takes, a Part or a Model or a Folder, and only
# one with a part in it (an empty one's box is a point, an empty Folder's the world's origin).
BEACON_GUARDS = (
    (
        "function ModelKit.findBeacon(root: Instance): (Instance?, Instance?) local wanted = "
        "ModelKit.fold(MODELS.FinaleBeacon) local descendants = root:GetDescendants() local empty: Instance? = nil "
        "for pass = 1, 2 do for _, instance in descendants do local named = if pass == 1 then instance.Name == "
        "MODELS.FinaleBeacon else ModelKit.fold(instance.Name) == wanted if named and ModelKit.mastShaped(instance) "
        "then return instance, nil",
        "findBeacon no longer finds the radio mast in ModelKit.findFirst's order (the exact name anywhere first, "
        "then ModelKit.fold's) over what mastShaped takes",
    ),
    (
        'function ModelKit.mastShaped(instance: Instance): boolean if instance:IsA("BasePart") then return true end '
        'return (instance:IsA("Model") or instance:IsA("Folder")) and '
        'instance:FindFirstChildWhichIsA("BasePart", true) ~= nil end',
        "mastShaped no longer takes a Part, or a Model or a Folder with a part in it, for the radio mast: a Folder "
        "the cutscene preview climbs would be skipped by the round, or an empty one taken, its box a point",
    ),
    (
        "if ModelKit.fold(instance.Name) == wanted and ModelKit.mastShaped(instance) then",
        "beaconsIn no longer counts what findBeacon takes, so a second radio mast could pass without a warning",
    ),
)
# placeSwitch's last resort: the box stands on a floor with nothing solid in it, never SwitchUp over the
# foot (buildSwitchBox stands it ON the point it is given).
SWITCH_GUARDS = (
    (
        "local firm = OverlapParams.new() firm.FilterType = Enum.RaycastFilterType.Exclude "
        "firm.FilterDescendantsInstances = aroundIgnore firm.RespectCanCollide = true "
        "for _, spot in Finale.switchSpots(foot, approach) do local floor = ModelKit.groundBelow(spot + UP * "
        "FINALE.SwitchUp, {}, FINALE.SwitchUp + SWITCH_STEP) if floor and math.abs(floor.Y - foot.Y) <= "
        "FINALE.SwitchUp + SWITCH_STEP then local box = CFrame.new(floor + UP * FINALE.SwitchUp) if "
        "#Workspace:GetPartBoundsInBox(box, FINALE.SwitchBox, firm) == 0 and (#solid == 0 or "
        "#Workspace:GetPartBoundsInBox(box, FINALE.SwitchBox, inside) == 0) then return floor, false end end end "
        "return foot, false end",
        "placeSwitch's last resort no longer stands the box on a floor with nothing solid in it (the first such "
        "spot, else the foot): buildSwitchBox stands it ON the point it is given, so foot + SwitchUp floats it, "
        "and a spot whose ray starts inside a wall would build it in the wall",
    ),
)
PROMPT_GUARDS = (
    (
        "if CollectionService:HasTag(node, Attributes.CampaignPowerTag) then local label = "
        "Attributes.get(Workspace, GA.CampaignMastLabel, CampaignConfig.Copy.PromptMast) "
        "return node, CampaignConfig.Copy.PromptVerb, label, true, COLOR.Danger end "
        "if CollectionService:HasTag(node, CLOSET_TAG) then",
        "classifyInstance's POWER ON is no longer a hold behind the FL_CampaignPower tag, just before the closet's",
    ),
)


# The escape (sections 16.6, 16.7 and 18.3), each line with the condition in front of it.
# The radio mast's top light is one rule on the server and every screen, so the landing
# zone the server keeps off the mast's foot is off the foot every screen's climb starts at.
ESCAPE_LANDING_GUARDS = (
    (
        "local Cutscene = require(script.Parent.Cutscene)",
        "Landing no longer requires Campaign/Cutscene, whose ranksAbove mastFoot ranks the red lights by",
    ),
    (
        "if centre and (not top or Cutscene.ranksAbove(centre, top)) then top, topLight = centre, light end",
        "Landing.mastFoot no longer ranks the tagged red lights by Cutscene.ranksAbove, the rule every screen "
        "ranks them by: two lights about as high could give the server one mast foot and every screen another, "
        "and the landing zone could stand inside LandingFromMast of the foot the climb starts at",
    ),
)
ESCAPE_SCREEN_GUARDS = (
    (
        "local centre = if outermost then centreOf(each) else nil if centre and (not top or "
        "CutsceneController.ranksAbove(centre, top)) then top, topLight = centre, each end",
        "the real finale's mast (finaleMast) no longer ranks the tagged red lights by ranksAbove",
    ),
    (
        "local above = centre ~= nil and (if fromCampaign and top then CutsceneController.ranksAbove(centre, top) "
        "else centre.Y > highest)",
        "resolveBeacon no longer ranks Campaign's tagged lights by ranksAbove (the climb and the fitted flight "
        "must take the same top light), or no longer keeps the strict height test for every other mast",
    ),
    (
        'local startedAt = tonumber(Workspace:GetAttribute(GA.CampaignCutsceneAt)) or 0 if startedAt <= 0 or '
        '(run ~= nil and not run.preview) then return end if Attributes.get(Workspace, GA.Mode, "") ~= '
        "GameModeConfig.Modes.Campaign or not inRound() then return end if player:GetAttribute(PA.LeftMatch) == "
        'true then return end local menu = Registry.find("MainMenuController") if menu and typeof(menu.isOpen) '
        '== "function" then local asked, open = pcall(menu.isOpen, menu) if asked and open == true then return '
        "end end",
        "playFinale no longer plays only in a Campaign round with a start time, never for a player who walked "
        "out (LeftMatch) or one sitting in the main menu",
    ),
    (
        "light = state.preview and Workspace:GetAttribute(GA.CampaignPowered) ~= true state.campaignRed = light",
        "resolveBeacon no longer leaves a powered mast's lights to CampaignController (a preview would add a "
        "second light and fight the pulse), or no longer marks the lights a preview lit as Campaign's",
    ),
    # Anchored on the function's head: the let-go has to come before the frame's writes, or the
    # frame POWER ON lands on still writes once, and that write is the one taken for the server's.
    (
        "local function pulseRedLights(state) if not state.redLights then return end if state.campaignRed and "
        "(Workspace:GetAttribute(GA.CampaignPowered) == true or Workspace:GetAttribute(GA.CampaignState) == "
        '"Finale") then for _, light in state.redLights do light.glow:Destroy() end state.redLights = nil '
        "table.clear(state.redSaved) return end",
        "pulseRedLights no longer lets Campaign's lights go, ahead of its writes, at POWER ON's first sign "
        "(FL_CampaignState Finale, which lands before the server's lens writes, or FL_CampaignPowered) during a "
        "preview: its next write would be taken for the server's value and put back over the authored look "
        "after the round",
    ),
    # The radio mast is one rule on the server and every screen: these are the screen's half of
    # BEACON_GUARDS (Finale's findBeacon and mastShaped), so the preview climbs the mast a round
    # powers, and structureOf takes the one the server lit.
    (
        "local function findFinaleBeacon(): Instance? local camera = Workspace.CurrentCamera local function "
        "usable(instance: Instance): boolean if camera ~= nil and instance:IsDescendantOf(camera) then return "
        'false end if instance:IsA("BasePart") then return true end return (instance:IsA("Model") or '
        'instance:IsA("Folder")) and instance:FindFirstChildWhichIsA("BasePart", true) ~= nil end',
        "findFinaleBeacon no longer takes for the radio mast what Campaign/Finale's mastShaped takes (a Part, or a "
        "Model or a Folder with a part in it), never anything under the camera: the preview could climb an empty "
        "one the round passes over, or skip a Folder mast the round powers",
    ),
    (
        "if name == MODELS.FinaleBeacon then if usable(descendant) then return descendant end elseif not loose "
        "and #name >= shortest and MapConfig.folderMatches(name, MODELS.FinaleBeacon) and usable(descendant) then "
        "loose = descendant end end return loose end",
        "findFinaleBeacon no longer falls back from the exact name to the round's name rule (MapConfig."
        "folderMatches, ModelKit.fold's: case, spaces, punctuation and one trailing \"s\", digits kept), the exact "
        "name winning outright: the preview would miss a \"Finale Beacons\" the round powers, or take a different "
        "mast from it",
    ),
)
# The black before the flight (CutsceneController:start's hold): for the players the
# flight is for, from Campaign's hold, said to the server once whole, and lifted by
# every way out, so it never stays.
ESCAPE_SCREEN_GUARDS += (
    (
        "if heldBlack or CampaignConfig.wayOut() or not CUT.Enabled or (run ~= nil and not run.preview) then "
        "return end if "
        'Attributes.get(Workspace, GA.Mode, "") ~= GameModeConfig.Modes.Campaign or not inRound() then return end '
        "if player:GetAttribute(PA.LeftMatch) == true then return end local menu = "
        'Registry.find("MainMenuController")',
        "the black before the flight no longer keeps to a Campaign round in progress, or now blacks out a player "
        "who walked out or sits in the main menu (playFinale's gate)",
    ),
    (
        "playFinale() if run and not run.preview then heldBlack = nil elseif heldBlack then liftBlack() end",
        "the start time no longer gives the black before the flight back when this screen plays nothing (no "
        "landing zone published, a fit that failed): it would stay black until BlackHold",
    ),
    (
        "task.delay(CUT.BlackHold, function() if heldBlack == gui then liftBlack() end end)",
        "the black before the flight no longer lifts by itself when no flight comes to take it",
    ),
    (
        "task.delay(CUT.HoldFade, function() if heldBlack == gui then Remotes.Event.CampaignBlack:FireServer() end "
        "end)",
        "the black before the flight no longer tells the server once it is whole: the server would wait out "
        "BlackWait every time, or clear the board under a screen still fading",
    ),
    (
        "trove:connect(Workspace:GetAttributeChangedSignal(GA.RoundState), function() if heldBlack and not "
        "inRound() then liftBlack() end end)",
        "the black before the flight no longer lifts when the round leaves InProgress",
    ),
)
# The round-start preview never starts by itself in Campaign, which flies the real
# escape at its end (a lone player would be moved to the radio mast in wave 1).
ESCAPE_PREVIEW_GUARDS = (
    (
        "if automatic and not alone() then return end if automatic and Attributes.get(Workspace, GA.Mode, \"\") == "
        "GameModeConfig.Modes.Campaign then return end previewPending = true",
        "previewWhenReady no longer refuses to start a preview by itself in a Campaign round: a lone player would "
        "watch the finale's flight, and be moved to the radio mast, a second and a half into wave 1",
    ),
    # The switch split (lead decision): the round-start preview off as committed, the replay
    # key live in Studio whatever the switch says, and neither in a published game.
    (
        "if not RunService:IsStudio() then return end if DEBUG.PreviewCutscene then local wasInRound = false",
        "the round-start preview is no longer Studio-only and behind Debug.PreviewCutscene alone",
    ),
    (
        "end trove:connect(UserInputService.InputBegan, function(input: InputObject, processed: boolean) if not "
        "processed and input.KeyCode == DEBUG.PreviewReplayKey and inRound() and "
        'Workspace:GetAttribute(GA.CampaignState) ~= "Cutscene" then previewWhenReady(false) end end) end',
        "the replay key went back under Debug.PreviewCutscene (F8 would die with the round-start preview), or it can "
        "start a preview over Campaign's own escape, moving the character the server is about to hold",
    ),
)
# The escape's music: no horde drums under the flight (FL_WavePhase stays Active through it,
# and no phase edge comes to retire a panic called in the finale's last seconds).
ESCAPE_MUSIC_GUARDS = (
    (
        'if Attributes.get(Workspace, GA.CampaignState, "") == "Cutscene" then return PACING_CUE[state.pacing] '
        'or CUE.Ambient end if state.overrideCue ~= "" and now < state.overrideUntil then return '
        "state.overrideCue end local shaped = ",
        "MusicController no longer hands Campaign's escape to the Director's pacing cue ahead of the panic "
        "override and the wave phases, so the horde's drums play under the flight (a wave's, or those of a "
        "panic called in the finale's last seconds, which no phase edge retires before the round ends)",
    ),
)
ESCAPE_SURVIVOR_GUARDS = (
    (
        'local campaign = Registry.find("CampaignService") if campaign and typeof(campaign.isCutscene) == '
        '"function" then local ok, cutscene = pcall(campaign.isCutscene, campaign) if ok and cutscene == true '
        "then return Types.blockedResult(self:_effective(record)) end end ctx = ctx or Types.newDamageContext()",
        "SurvivorService:damage no longer refuses every hit while Campaign's escape plays (CampaignService:"
        "isCutscene), ahead of everything else: an acid pool or a fire under a held boarder would down them "
        "mid-run in the cutscene",
    ),
    (
        "function SurvivorService:_respawn(player: Player, cframe: CFrame?, health: number, forCutscene: "
        "boolean?) local record = self:_ensureRecord(player) if not record or (record.eliminated and "
        "forCutscene ~= true) then return end",
        "_respawn's refusal of the eliminated is no longer lifted by forCutscene == true alone",
    ),
)
CARD_GUARDS = (
    (
        "local function cardWanted(): boolean if not state.visible or state.cinematic then return false end if "
        "Workspace:GetAttribute(GA.Mode) ~= CAMPAIGN then return false end local round = "
        "Workspace:GetAttribute(GA.RoundState) if round ~= ROUND.Starting and round ~= ROUND.InProgress then "
        "return false end",
        "CampaignController's card no longer shows only in a Campaign round that is starting or under way",
    ),
    ("local CAMPAIGN = GameModeConfig.Modes.Campaign", "CampaignController's CAMPAIGN is no longer the Campaign mode"),
)


def ranks_rule(text, header):
    """ranksAbove's body under its header, as tight() text: the rule, not its name."""
    body = body_of(text, header)
    return None if body is None else tight(body[len(header):] + "\nend")


def escape_checks():
    landing = tight(read(*LANDING_PATH))
    for snippet, what in ESCAPE_LANDING_GUARDS:
        check(snippet in landing, f"Landing: {what}")
    screen_source = read(*CUTSCENE_PATH)
    screen = tight(screen_source)
    for snippet, what in ESCAPE_SCREEN_GUARDS:
        check(snippet in screen, f"CutsceneController: {what}")
    for snippet, what in ESCAPE_PREVIEW_GUARDS:
        check(snippet in screen, f"CutsceneController: {what}")
    music = tight(read(*MUSIC_PATH))
    for snippet, what in ESCAPE_MUSIC_GUARDS:
        check(snippet in music, what)
    survivor = tight(read(*SURVIVOR_PATH))
    for snippet, what in ESCAPE_SURVIVOR_GUARDS:
        check(snippet in survivor, f"SurvivorService: {what}")
    card = tight(read(*CARD_PATH))
    for snippet, what in CARD_GUARDS:
        check(snippet in card, what)

    # The one rule, on the server and on every screen.
    server_rule = ranks_rule(read(*ESCAPE_PATH), "function Cutscene.ranksAbove(")
    screen_rule = ranks_rule(screen_source, "function CutsceneController.ranksAbove(")
    if check(server_rule is not None, "Campaign/Cutscene.lua has no `function Cutscene.ranksAbove(`") and check(
        screen_rule is not None, "CutsceneController.lua has no `function CutsceneController.ranksAbove(`"
    ):
        check(
            server_rule == screen_rule,
            "Cutscene.ranksAbove and CutsceneController.ranksAbove no longer rank the red lights by the same "
            f"rule, so the server and the screens can take different top lights. {first_difference(server_rule, screen_rule)}",
        )

    # Only the escape lifts the refusal: every other _respawn call passes three arguments,
    # whatever they are, so nothing else can hand it a fourth (`mode == CAMPAIGN` included).
    # Rojo syncs .luau files from src exactly as it does .lua ones.
    lifted, unread = [], []
    for folder, _, files in os.walk(os.path.join(ROOT, "src")):
        for name in files:
            if not name.endswith((".lua", ".luau")):
                continue
            path = os.path.join(folder, name)
            relative = os.path.relpath(path, ROOT)
            with open(path, encoding="utf-8") as handle:
                source = handle.read()
            if "_respawn" not in source:
                continue
            for form, count in respawn_calls(source):
                if form == "unread":
                    unread.append(relative)
                elif count > 3:
                    lifted.append(f"{relative} ({form}, {count} arguments)")
    check(
        len(lifted) == 1 and lifted[0].startswith(os.path.join("src", "server", "Round", "Campaign", "Cutscene.lua")),
        f"_respawn is given a fourth argument (forCutscene, lifting the refusal of the eliminated) in {lifted}, "
        f"not once and only by Campaign's escape cutscene",
    )
    check(
        not unread,
        f"_respawn is handed on as a value in {unread} in a way this script cannot count the arguments of "
        f"(it reads x:_respawn(...), x._respawn(...) and pcall/task.spawn/task.defer(x._respawn, ...), each "
        f"ending in a single value: `...` or a call as the last argument can hand it any number, so put that "
        f"call in parentheses, (f()), or in a local; and never the string \"_respawn\", as in "
        f"x[\"_respawn\"] or rawget(x, \"_respawn\"))",
    )


LUAU_KEYWORDS = frozenset(
    "and break continue do else elseif end false for function if in local nil not or repeat return then true "
    "until while".split()
)


def respawn_calls(source):
    """Every call of _respawn in a Luau source, as (form, arguments not counting self).
    x:_respawn(a, b, c) is a method call; x._respawn(x, a, b, c) and pcall(x._respawn, x, a, b,
    c) (or task.spawn / task.defer) pass self first. The definition, typeof(x._respawn) and any
    mention in a string or comment are not calls. Anything else handing the function on is
    `unread`, with no count, and so are two forms that name or call it in a way a count of
    commas would misread: "_respawn" as a string of its own (the key of x["_respawn"](...) or
    rawget(x, "_respawn"), which tokenizes as a string, never as the name), and a call whose
    last argument is `...` or itself a call (f(), x:f(), f"s", f{...}), which Luau spreads into
    every value it gives, none or many, so commas that say three can be four arguments. Such a
    call whose commas already say four or more, the spreading one counted as one, is counted as
    that many: it can pass a fourth. In parentheses, (f()), a call is one value, as Luau has it;
    so is one under an operator (h + f(), if a then b else f()), which this still reads as a
    spread, and so fails safe. Built to read what somebody would write, not to outwit somebody
    hiding a call (a key built with .., say)."""
    toks = [t for t in tokens(source) if t[0] not in ("space", "comment", "longcomment")]

    def literal(kind, value):
        if kind == "string":
            return unquote(value)
        body = re.match(r"\[(=*)\[(.*)\]\1\]$", value, re.S).group(2)
        return body[1:] if body.startswith("\n") else body

    def ends_in_call(last):
        """Whether the argument whose last token is toks[last] ends in a call: that token closes
        a (...) or {...} opened straight after a name, a `)`, a `]` or a string, or is itself a
        string straight after one of those (f"s")."""
        at = last
        if toks[at][1] in (")", "}"):
            depth = 0
            while at >= 0:
                if toks[at][1] in (")", "}", "]"):
                    depth += 1
                elif toks[at][1] in ("(", "{", "["):
                    depth -= 1
                    if depth == 0:
                        break
                at -= 1
        elif toks[at][0] not in ("string", "longstring"):
            return False
        if at <= 0:
            return False
        kind, value = toks[at - 1][0], toks[at - 1][1]
        if kind == "name":
            return value not in LUAU_KEYWORDS  # f(...), never `and (...)` or `not (...)`
        return value in (")", "]") or kind in ("string", "longstring")

    def arguments(open_at):
        """(how many arguments the call whose `(` is toks[open_at] is given, whether its last one
        can spread into more), or None when it is never closed."""
        depth, count, empty = 0, 0, True
        for at in range(open_at, len(toks)):
            value = toks[at][1]
            if value in ("(", "{", "["):
                depth += 1
                if depth == 1:
                    continue
            elif value in (")", "}", "]"):
                depth -= 1
                if depth == 0:
                    if empty:
                        return 0, False
                    vararg = toks[at - 1][1] == "..." and toks[at - 2][1] in (",", "(")
                    return count + 1, vararg or ends_in_call(at - 1)
            elif value == "," and depth == 1:
                count += 1
                continue
            empty = False
        return None

    calls = []
    for i, (kind, value, _, _) in enumerate(toks):
        if kind in ("string", "longstring") and literal(kind, value) == "_respawn":
            calls.append(("unread", None))  # x["_respawn"](...), rawget(x, "_respawn"): handed on by name
            continue
        if kind != "name" or value != "_respawn":
            continue
        before = [t[1] for t in toks[max(i - 4, 0):i]]
        after = toks[i + 1][1] if i + 1 < len(toks) else ""
        # The definition: `function` and then only names, dots and colons up to this one
        # (function SurvivorService:_respawn(...), local function _respawn(...)). Not a bare
        # call opening a function's body, function() _respawn(...), which has `)` between.
        back = i - 1
        while back >= 0 and (
            toks[back][1] in (".", ":") or (toks[back][0] == "name" and toks[back][1] not in LUAU_KEYWORDS)
        ):
            back -= 1
        if back >= 0 and toks[back][1] == "function":
            continue
        if after == "(" and before[-1:] == [":"]:
            form, opened, own = "method", i + 1, 0
        elif after == "(" and before[-1:] == ["."]:
            form, opened, own = "dot", i + 1, 1
        elif before[-1:] == ["."] and len(before) == 4 and before[1] == "(" and before[0] in ("pcall", "spawn", "defer"):
            form, opened, own = before[0], i - 3, 2
        elif before[-1:] == ["."] and len(before) == 4 and before[1] == "(" and before[0] == "typeof":
            continue  # typeof(x._respawn) ~= "function", a check
        else:
            calls.append(("unread", None))
            continue
        read = arguments(opened)
        if read is None:
            calls.append(("unread", None))
            continue
        count, spreads = max(read[0] - own, 0), read[1]
        calls.append(("unread", None) if spreads and count <= 3 else (form, count))
    return calls


def guard_checks():
    survivor_source = read(*SURVIVOR_PATH)
    survivor = tight(survivor_source)
    for snippet, what in SURVIVOR_GUARDS:
        check(snippet in survivor, f"SurvivorService: {what}")
    uses = survivor.count("INTERACT.PowerOn")
    check(
        uses == 3,
        f"SurvivorService names INTERACT.PowerOn {uses} times, not 3 (_classify's return, _beginInteract's "
        f"subject and _completeInteraction's branch): anything more is a POWER ON path this script does not hold",
    )
    landing = tight(read(*LANDING_PATH))
    for snippet, what in LANDING_GUARDS:
        check(snippet in landing, f"Landing: {what}")
    check(
        landing.count("padsIn(") == 2,
        "Landing reads padsIn() somewhere besides its definition and gather's SearchRadius filter",
    )
    landing_source = read(*LANDING_PATH)
    pick_body = body_of(landing_source, "function Landing.pick(")
    failed_body = body_of(landing_source, "local function failedTests(")
    if check(
        pick_body is not None and failed_body is not None,
        "Landing.lua has no `function Landing.pick(` or no `local function failedTests(`, which report's "
        "reasons for a hover are held to",
    ):
        picked, failed = tight(pick_body + "\nend"), tight(failed_body + "\nend")
        for test in PICK_TESTS:
            negated = f"if not ({test}) then" if " " in test else f"if not {test} then"
            check(
                test in picked,
                f"Landing.pick no longer tests `{test}`: report's failedTests explains a hover by it, so change "
                f"failedTests, and PICK_TESTS here, with pick",
            )
            check(
                negated in failed,
                f"failedTests no longer has `{negated}`, pick's own test negated: the Output would explain a "
                f"hover by a test pick does not apply",
            )
        check(
            failed.count("table.insert(failed,") == len(PICK_TESTS),
            "failedTests gives a reason besides pick's four tests",
        )
    finale = tight(read(*FINALE_PATH))
    for snippet, what in SWITCH_GUARDS:
        check(snippet in finale, f"Finale: {what}")
    prompt = tight(read(*PROMPT_PATH))
    for snippet, what in PROMPT_GUARDS:
        check(snippet in prompt, f"PromptController: {what}")
    check(
        prompt.count("CampaignPowerTag") == 1,
        "PromptController reads FL_CampaignPower somewhere besides classifyInstance's one branch",
    )

    # A tag only Campaign ever sets: every write of it is in Campaign's own modules.
    attributes = read(*ATTRIBUTES_PATH)
    check(
        'Attributes.CampaignPowerTag = "FL_CampaignPower"' in attributes,
        "Attributes.CampaignPowerTag is no longer \"FL_CampaignPower\"",
    )
    writers, literal = [], []
    for folder, _, files in os.walk(os.path.join(ROOT, "src")):
        for name in files:
            if not name.endswith(".lua"):
                continue
            path = os.path.join(folder, name)
            relative = os.path.relpath(path, ROOT)
            with open(path, encoding="utf-8") as handle:
                code = code_of(handle.read())
            if re.search(r"(AddTag|:tag)\([^()]*CampaignPowerTag", code):
                writers.append(relative)
            if '"FL_CampaignPower"' in code and not relative.endswith("Attributes.lua"):
                literal.append(relative)
    outside = [path for path in writers if not path.startswith(CAMPAIGN_MODULES)]
    check(
        not outside,
        f"FL_CampaignPower is put on something outside Campaign's own modules, in {outside}: only Campaign may "
        f"tag it, which is what keeps POWER ON out of Classic and Versus",
    )
    check(bool(writers), "nothing tags FL_CampaignPower any more, so POWER ON can never be offered")
    check(not literal, f"the literal \"FL_CampaignPower\" is spelled out in {literal}; use Attributes.CampaignPowerTag")


def lens_checks():
    finale = read(*FINALE_PATH)
    cutscene = read(*CUTSCENE_PATH)
    finale_invisible = re.search(r"^local INVISIBLE = ([\d.]+)", finale, re.M)
    cutscene_invisible = re.search(r"^local INVISIBLE = ([\d.]+)", cutscene, re.M)
    check(
        finale_invisible is not None
        and cutscene_invisible is not None
        and finale_invisible.group(1) == cutscene_invisible.group(1) == "0.95",
        "Finale's lens rule and the cutscene preview's must both leave a part at Transparency 0.95 or more alone",
    )
    lens = tight(body_of(finale, "local function lensOf(") or "")
    preview = tight(body_of(cutscene, "local function lightRedLights(") or "")
    for piece in (
        "if part.Transparency < INVISIBLE then if part.Material == Enum.Material.Neon or part.Material == "
        "Enum.Material.Glass then table.insert(lens, part) end",
        "if #lens == 0 and largest then lens = {largest} end",
    ):
        check(piece in lens, f"Finale's lensOf no longer has `{piece}` (section 16.4's lens rule)")
        check(piece in preview, f"the cutscene preview's lightRedLights no longer has `{piece}` (its lens rule)")
    check(
        "light.Range = FINALE.RedRange" in finale
        and "light.Brightness = FINALE.RedBrightness" in finale
        and "light.Shadows = false" in finale,
        "POWER ON's PointLight is no longer RedRange, RedBrightness, no shadows",
    )

    # The config Finale and Landing read, and the two Landing keys superseded for the server.
    landing = read(*LANDING_PATH)
    for key in LANDING:
        used = f"LANDING.{key}" in landing or f"LANDING.{key}" in finale
        if key in ("MinFromMast", "OutboundTurn"):
            check(
                not used,
                f"Landing.{key} is read again: the landing zone keeps Cutscene.LandingFromMast from the mast's foot "
                f"and the server picks no way out (section 16.5)",
            )
        else:
            check(used, f"CampaignConfig.Landing.{key} is read by neither Landing.lua nor Finale.lua")
    check("CUTSCENE.LandingFromMast" in landing, "Landing.lua no longer keeps Cutscene.LandingFromMast from the foot")
    for key in (
        "SwitchDistances",
        "SwitchBearings",
        "SwitchUp",
        "SwitchBox",
        "RedColor",
        "RedRange",
        "RedBrightness",
        "StandbyTransparency",
        "ProceduralRedSize",
        "ProceduralRedLift",
        "PowerLure",
        "LureEvery",
        "Lure",
        "LureBase",
        "LurePerPlayer",
        "LureCap",
        "PowerPanicWaves",
        "ChopperCallAt",
        "LastCallAt",
    ):
        check(f"FINALE.{key}" in finale, f"Finale.lua no longer reads CampaignConfig.Finale.{key}")


def port_checks():
    sources = {}
    for path, header, ported_as, luau in LUAU_PORTED:
        source = sources.get(path)
        if source is None:
            source = sources[path] = read(*path)
        body = body_of(source, header)
        if not check(body is not None, f"{path[-1]} has no `{header}`, which this script ports as {ported_as}()"):
            continue
        actual = tight(body + "\nend")
        check(
            actual == luau,
            f"{path[-1]}'s {header[:-1]} is no longer the code this script ports as {ported_as}(), so nothing "
            f"here vouches for it: port the change to {ported_as}() and copy the function's new tight() text into "
            f"LUAU_PORTED. {first_difference(luau, actual)}",
        )


def main():
    try:
        config_checks()
        landing_checks()
        switch_checks()
        pulse_checks()
        name_checks()
        guard_checks()
        escape_checks()
        lens_checks()
        port_checks()
    except (ConfigError, OSError, KeyError, ValueError, AttributeError, IndexError, TypeError, ZeroDivisionError) as err:
        problems.append(f"could not read what this checks: {type(err).__name__}: {err}")

    if problems:
        print("campaign finale: FAILED", file=sys.stderr)
        for problem in problems:
            print(f"  - {problem}", file=sys.stderr)
        return 1

    print(
        f"campaign finale: the landing zone keeps {LANDING_FROM_MAST:g} studs from the mast's foot, a passing pad "
        f"first, hovers at most {LANDING['HoverMax']:g} up, its door to the team; the switch fallback tries "
        f"{len(FINALE['SwitchDistances']) * FINALE['SwitchBearings']} spots from the team's side; the red lights "
        f"pulse {60 / FINALE['PulsePeriod']:g} times a minute, never under {FINALE['PulseFloor']:g}; "
        f"POWER ON is Campaign's alone"
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
