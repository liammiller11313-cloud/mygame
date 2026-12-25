#!/usr/bin/env python3
"""
events_fallback: the random events' own lamp search, and the rules that came
with it, held to the Luau that plays them.

    python3 -I scripts/events_fallback.py

None of the place's maps has an Events/Lights folder, so Blackout and Power
Failure switch off the lamps the game finds itself (src/server/Events/Lamps.lua,
EventConfig.Fallback). Every rule below fails silently in a round, and Studio
is the only other place that would notice:

  * an authored Events/Lights holding a Light wins, in every mode, and
    Support.lights and Support.dropPoints stay exactly the code Campaign's
    tower sites and helicopter landing were written against;
  * the radio mast ("Finale Beacon") is skipped by its name in every mode, and
    Lamps never reads the mode;
  * a tag keeps a fixture lit: DestructionConfig.ProtectedTags, Campaign's
    towers, mast and red lights, pickups, ammo crates, FL_KeepLit and every
    PuzzleConfig key ending in Tag; never a puzzle's object NAMES ("Light",
    "Door" and "Gate" fold onto half of every map);
  * a fire is judged by the light's own part and its nearest Model only, the
    model only when it is fixture-sized, and fire words as whole words;
  * Fallback.MinLamps gates the searched list, and Versus keeps only authored
    lights (Fallback.Versus = false);
  * Blackout's supported() and start() read the one list (Support.mains), so no
    banner announces a blackout with nothing in it, and start declines when
    there is nothing;
  * the list is built in slices, from Support.warm only (the round's prep, a
    map change, the Studio trigger), never from the director's tick, and is
    forgotten when the map changes; Lamps.survey, MapAudit's unsliced count, is
    never called by the game, and Lamps writes nothing;
  * the Studio trigger (FL_DebugEvent) is listened to only under
    RunService:IsStudio();
  * Classic's final wave is never fought in the dark (darkIntoFinalWave, from
    the wave table, Classic only, asked by eligible);
  * POWER ON does not wake every sleeper nest at once (SleeperService's
    POWERED_STATES, and CampaignService writes the Finale state before it
    resets the director);
  * a supply drop keeps a tower's ring + the pile's spread + a margin from
    every light tower and Campaign prop, and declines (false, why) rather than
    throwing, which the director turns into a draw that costs the round
    nothing and publishes nothing;
  * a lamp shot out in the dark is written down as it was before the blackout
    (DestructionService.collectLooks asks heldByEvent), and the blackout never
    relights a broken lamp (usable() in switch, putBack and stop);
  * the BONUS counts what the server counts and pays everybody in the round the
    same, once; it starts only in a wave, never in Versus, asks a small team for
    less, writes nothing of the round's own (its objective, its arrow, Campaign's
    card), and comes up without the siren;
  * MapAudit counts with that same search, prints the old "never offered"
    TODOs only while the search is off, and stays read-only.

The guards are regexes over tight() text (campaign_ladder.py's: comments
blanked, whitespace and stylua's wrapping folded away), each scoped to the
function it holds, with the sentence it fails with. Checking the code as text
is crude, but it is what fails the build the day somebody drops a rule. Needs
only Python 3, and runs isolated (python3 -I), as check.sh runs it.
"""
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)


def read(*parts):
    with open(os.path.join(ROOT, *parts), encoding="utf-8") as handle:
        return handle.read()


LAMPS = ("src", "server", "Events", "Lamps.lua")
SUPPORT = ("src", "server", "Events", "Support.lua")
DIRECTOR = ("src", "server", "Events", "RandomEventDirector.lua")
BLACKOUT = ("src", "server", "Events", "Events", "Blackout.lua")
SUPPLY = ("src", "server", "Events", "Events", "SupplyDrop.lua")
BONUS = ("src", "server", "Events", "Events", "BonusObjective.lua")
EVENT_SCREEN = ("src", "client", "UI", "EventController.lua")
ROUND = ("src", "server", "Round", "RoundService.lua")
SLEEPER = ("src", "server", "Director", "SleeperService.lua")
DESTRUCTION = ("src", "server", "Level", "DestructionService.lua")
CAMPAIGN = ("src", "server", "Round", "CampaignService.lua")
EVENT_CONFIG = ("src", "shared", "Config", "EventConfig.lua")
ATTRIBUTES = ("src", "shared", "Net", "Attributes.lua")
MAP_AUDIT = ("studio-scripts", "MapAudit.lua")


# ── reading Luau as text (campaign_ladder.py's helpers, copied) ─────────────


class ConfigError(Exception):
    pass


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
    """code_of, and blind to how stylua wraps a line: no space just inside a bracket and no
    trailing comma before a closing one."""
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


# ── the checks ──────────────────────────────────────────────────────────────

problems = []
checked = 0


def check(ok, message):
    global checked
    checked += 1
    if not ok:
        problems.append(message)
    return ok


# A gap inside a body that cannot run past a nested function's header.
GAP = r"(?:(?!\bfunction [\w.:]+\().)*?"

# (name, path, scope, regex over tight() text, message[, present]): `scope` is the header of
# the top-level function the regex runs on (body_of), or None for the whole file; `present`
# False is a pattern that must NOT match.
GUARDS = (
    # ── an authored Events/Lights wins ──
    (
        "authored-wins",
        SUPPORT,
        "function Support.mains(",
        r"local authored = Support\.lights\(FOLDERS\.Lights\) if #authored > 0 then return authored, false end"
        + GAP
        + r"return Lamps\.find\(root\), true",
        "Support.mains no longer returns an authored Events/Lights holding a Light before it asks the game's own "
        "search: the designer's own lamps must win, in every mode and on every map",
    ),
    (
        "search-off-is-old",
        SUPPORT,
        "function Support.mains(",
        r"^function Support\.mains\(\): \(\{Light\}, boolean\) if not FALLBACK\.Enabled then return "
        r"Support\.lights\(FOLDERS\.Lights\), false end",
        "Support.mains with Fallback.Enabled = false is no longer exactly the old answer (the authored "
        "Events/Lights, nothing searched): switching the search off must give back the old game",
    ),
    # ── the radio mast, in every mode ──
    (
        "mast-skipped",
        LAMPS,
        "local function filter(",
        r"local function kept\(node: Instance\): boolean" + GAP + r"or isMastName\(node\.Name\)",
        "Lamps' filter no longer skips everything inside the radio mast by its name (isMastName in kept): in "
        "Classic its fourteen red lights carry no tag, so they would go dark and count as the map's lamps",
    ),
    (
        "mast-name",
        LAMPS,
        None,
        r"local MAST = CampaignConfig\.Models\.FinaleBeacon\b.*known = MapConfig\.folderMatches\(name, MAST\)",
        "Lamps no longer finds the mast as Campaign does, by CampaignConfig.Models.FinaleBeacon folded through "
        "MapConfig.folderMatches",
    ),
    (
        "mast-every-mode",
        LAMPS,
        None,
        r"\.Mode\b|FL_Mode|getMode|isCampaign",
        "Lamps reads the round's mode: every skip, the radio mast's above all, must hold in every mode (in "
        "Classic only its name keeps the mast lit and out of the count)",
        False,
    ),
    # ── tags keep a fixture lit; names never do ──
    (
        "deny-protected",
        LAMPS,
        None,
        r"for _, tag in DestructionConfig\.ProtectedTags do DENY_TAG\[tag\] = true end",
        "Lamps' deny list no longer takes every DestructionConfig.ProtectedTags tag: puzzle props, pickups, "
        "ammo crates, the level's markers and Campaign's props would go dark in a blackout",
    ),
    (
        "deny-keeplit",
        LAMPS,
        None,
        r"for _, tag in \{[^}]*\bAttributes\.KeepLitTag\b[^}]*\} do DENY_TAG\[tag\] = true end",
        "FL_KeepLit (Attributes.KeepLitTag) is no longer on Lamps' deny list: the one fix a tester can make in "
        "Studio, with no code change, would keep nothing lit",
    ),
    (
        "deny-campaign",
        LAMPS,
        None,
        r"for _, tag in \{(?=[^}]*\bAttributes\.LightTowerTag\b)(?=[^}]*\bAttributes\.CampaignBeaconTag\b)"
        r"(?=[^}]*\bAttributes\.CampaignRedLightTag\b)(?=[^}]*\bAttributes\.PickupTag\b)"
        r"(?=[^}]*\bMapConfig\.AmmoCrates\.Tag\b)[^}]*\} do DENY_TAG\[tag\] = true end",
        "Lamps' deny list lost one of FL_LightTower, FL_CampaignBeacon, FL_CampaignRedLight, FL_Pickup or "
        "MapConfig.AmmoCrates.Tag: that thing's lights would go dark with the map's",
    ),
    (
        "deny-puzzle-tags",
        LAMPS,
        None,
        r'for key, value in PuzzleConfig do if typeof\(key\) == "string" and string\.sub\(key, -3\) == "Tag" '
        r'and typeof\(value\) == "string" then DENY_TAG\[value\] = true end end',
        "Lamps no longer reads every PuzzleConfig key ending in Tag into its deny list: a puzzle tag added later "
        "would leave that puzzle's props to go dark",
    ),
    (
        "deny-asked",
        LAMPS,
        "local function filter(",
        r"local function kept\(node: Instance\): boolean" + GAP + r"if node == root then result = hasDenyTag\(node\)"
        + GAP
        + r"or hasDenyTag\(node\)",
        "Lamps' filter no longer asks hasDenyTag of the map's root and of every node from the light up: a tag "
        "on a fixture's model (FL_KeepLit, a puzzle prop) would no longer keep it lit",
    ),
    (
        "deny-tags-read",
        LAMPS,
        "local function hasDenyTag(",
        r"for _, tag in node:GetTags\(\) do if DENY_TAG\[tag\] then return true end end return false",
        "hasDenyTag no longer checks the node's own tags against DENY_TAG",
    ),
    # ── fires: the light's own part and its nearest model, fixture-sized ──
    (
        "fire-part-then-model",
        LAMPS,
        "local function isFire(",
        r"local part = Lamps\.partOf\(light\)" + GAP + r"if Lamps\.nameIsFire\(part\.Name\) or holdsFlame\(part\) then "
        r"return true end local model = nearestModel\(part, root\)",
        "isFire no longer judges the light's own part first and then its nearest Model: a fire's light (a "
        "barrel, a torch) would go dark while the flames keep burning",
    ),
    (
        "fire-model-size",
        LAMPS,
        "local function isFire(",
        r"math\.max\(size\.X, size\.Y, size\.Z\) <= FALLBACK\.FireModelSize and \(Lamps\.nameIsFire\(model\.Name\) "
        r"or holdsFlame\(model\)\)",
        "isFire no longer holds both the nearest model's name and its flames to FireModelSize: a building called "
        "Fire Dept, or one with a smoking chimney, would keep every lamp hanging in it lit",
    ),
    (
        "fire-no-ancestors",
        LAMPS,
        "local function isFire(",
        r"\.Parent\b|\bwhile\b|\brepeat\b|GetDescendants|FindFirstAncestor",
        "isFire walks the tree itself: only the light's own part and its nearest Model may say fire, or a Fire "
        "Station keeps the whole street lit",
        False,
    ),
    (
        "fire-nearest-only",
        LAMPS,
        "local function nearestModel(",
        r'while node and node ~= root do if node:IsA\("Model"\) then return node end node = node\.Parent end return nil',
        "nearestModel no longer stops at the FIRST Model above the part, short of the map's root: the fire test "
        "would judge whole buildings",
    ),
    (
        "fire-whole-words",
        LAMPS,
        "function Lamps.nameIsFire(",
        r'for word in string\.gmatch\(string\.lower\(spaced\), "%a\+"\) do table\.insert\(words, word\) end'
        + GAP
        + r'if FIRE_WORD\[word\] and not NOT_FIRE_AFTER\[words\[index \+ 1\] or ""\] then',
        "nameIsFire no longer splits a name into whole words and lets a NotFireAfter word (Station, Exit, "
        "Alarm) undo the fire word before it",
    ),
    (
        "fire-no-substring",
        LAMPS,
        "function Lamps.nameIsFire(",
        r"string\.find|string\.match|:find\(|:match\(",
        "nameIsFire matches inside words: Firestone or Burnside would be fires and keep their lamps lit",
        False,
    ),
    # ── the gate, and the one list ──
    (
        "gate-minlamps",
        BLACKOUT,
        "function Blackout.supported(",
        r"local lights, searched = Support\.mains\(\) return #lights >= \(if searched then FALLBACK\.MinLamps else 1\) end",
        "Blackout.supported no longer reads Support.mains and holds a searched list to Fallback.MinLamps (an "
        "authored one to one light): a map with one lamp and a radio mast would be announced a blackout",
    ),
    (
        "shared-start",
        BLACKOUT,
        "function Blackout.start(",
        r"^function Blackout\.start\(context: any\) local state = context\.state local lights, searched = "
        r"Support\.mains\(\) if #lights == 0 then return false, Support\.mainsReport\(\) end" + GAP
        + r"state\.mains = capture\(lights\)",
        "Blackout.start no longer reads Support.mains first, declines (false, why) when it is empty, and switches "
        "exactly that list: supported() and start() must read the one list in the same tick",
    ),
    (
        "shared-no-side-door",
        BLACKOUT,
        None,
        r"Support\.lights\(FOLDERS\.Lights\)|\bLamps\b",
        "Blackout reads lights around Support.mains (Support.lights(FOLDERS.Lights) or Lamps itself): what "
        "supported() counted and what start() switches could differ",
        False,
    ),
    (
        "mains-no-yield",
        SUPPORT,
        "function Support.mains(",
        r"task\.|Lamps\.build|warm\(|survey|GetDescendants",
        "Support.mains can wait, build or walk the map: it runs inside the director's pcall'd Heartbeat tick",
        False,
    ),
    (
        "filter-no-yield",
        LAMPS,
        "local function filter(",
        r"task\.|walk\(|GetDescendants",
        "Lamps' filter can wait or walk the map: it runs inside the director's tick",
        False,
    ),
    # ── Versus ──
    (
        "versus-gate",
        SUPPORT,
        "local function searchRefusal(",
        r"if not FALLBACK\.Versus and Workspace:GetAttribute\(Attributes\.Game\.Mode\) == GameModeConfig\.Modes\.Versus "
        r'then return "',
        "searchRefusal no longer turns the search off in Versus unless Fallback.Versus says otherwise",
    ),
    (
        "versus-refused",
        SUPPORT,
        "function Support.mains(",
        r"if searchRefusal\(\) then return \{\}, true end" + GAP + r"return Lamps\.find\(root\), true",
        "Support.mains no longer stops at searchRefusal() before the search: Versus and SkipMaps maps would get "
        "searched blackouts",
    ),
    # ── built in slices, never in the tick, forgotten with the map ──
    (
        "build-sliced",
        LAMPS,
        "function Lamps.build(",
        r"task\.defer\(function\(\) local ok, result = pcall\(walk, root, function\(\): boolean task\.wait\(\) "
        r"return generation == mine and root\.Parent ~= nil end\)",
        "Lamps.build no longer defers its walk, waits a frame between slices and stops when overtaken: a whole "
        "map walked at once is a hitch at every prep, in the frames Campaign sets up in",
    ),
    (
        "walk-pauses",
        LAMPS,
        "local function walk(",
        r"if pause and work % slice == 0 and not pause\(\) then return nil end" + GAP
        + r"if pause and index % slice == 0 and not pause\(\) then return nil end",
        "Lamps' walk no longer pauses every SliceSize instances, through the tree and through the fire test",
    ),
    (
        "warm-at-prep",
        DIRECTOR,
        "function RandomEventDirector:start(",
        r"if state == Enums\.RoundState\.Starting then self:reset\(\) schedule\(serverNow\(\), true\) Support\.warm\(\)",
        "the director no longer starts the lamp list at the round's prep: Blackout would not be offered until "
        "something else built it",
    ),
    (
        "tick-no-build",
        DIRECTOR,
        "local function step(",
        r"warm\(|\bLamps\b|survey|forgetMap",
        "the director's tick (step) starts, walks or forgets the lamp list: it runs every half second inside "
        "Heartbeat",
        False,
    ),
    (
        "draw-no-build",
        DIRECTOR,
        "local function eligible(",
        r"warm\(|\bLamps\b|survey",
        "eligible() starts or walks the lamp list: it runs in the tick, once per event per draw",
        False,
    ),
    (
        "map-change-forgets",
        DIRECTOR,
        "function RandomEventDirector:start(",
        r"maps\.mapChanged:connect\(function\(\) Support\.forgetMap\(\) Support\.warm\(\) end\)",
        "the director no longer forgets the lamp list and the Events folder when MapService says the map changed, "
        "and starts the new map's: a new map would be searched with the old one's destroyed list",
    ),
    (
        "forget-clears",
        SUPPORT,
        "function Support.forgetMap(",
        r"cachedRoot = nil cachedEvents = nil Lamps\.forget\(\)",
        "Support.forgetMap no longer clears the cached Events folder and the lamp list",
    ),
    (
        "forget-stops-walk",
        LAMPS,
        "function Lamps.forget(",
        r"generation \+= 1 built = nil building = nil",
        "Lamps.forget no longer drops the list and moves the generation on, which stops a walk in progress",
    ),
    (
        "events-cache",
        SUPPORT,
        "function Support.eventsFolder(",
        r"if not FALLBACK\.Enabled then return findFolder\(root, FOLDERS\.Root\) end" + GAP
        + r"if known == NONE then return nil end if known and known\.Parent ~= nil and known:IsDescendantOf\(root\) "
        r"then return known end",
        "Support.eventsFolder's cache is no longer behind Fallback.Enabled, or no longer keeps 'none' explicitly "
        "and checks a cached folder is still inside the map",
    ),
    # ── the Studio trigger ──
    (
        "studio-only",
        DIRECTOR,
        "function RandomEventDirector:start(",
        r"if RunService:IsStudio\(\) then Workspace:SetAttribute\(GA\.DebugEvent, nil\) "
        r"serviceTrove:connect\(Workspace:GetAttributeChangedSignal\(GA\.DebugEvent\), function\(\)",
        "the FL_DebugEvent listener is no longer behind RunService:IsStudio(), clearing a value left from Edit mode "
        "first: a live server would start events for anyone who can write a Workspace attribute",
    ),
    # ── Classic's final wave ──
    (
        "final-dark-only",
        DIRECTOR,
        "local function darkIntoFinalWave(",
        r"if not EventConfig\.DarkEvents\[definition\.id\] then return false end",
        "darkIntoFinalWave no longer applies to EventConfig.DarkEvents alone",
    ),
    (
        "final-classic-only",
        DIRECTOR,
        "local function darkIntoFinalWave(",
        r"if Workspace:GetAttribute\(GA\.Mode\) ~= GameModeConfig\.Modes\.Classic then return false end",
        "the final-wave rule is no longer Classic's alone: Versus keeps its draws, and Campaign's finale refuses "
        "every event already",
    ),
    (
        "final-from-wave-table",
        DIRECTOR,
        "local function darkIntoFinalWave(",
        r"local finalWave = GameModeConfig\.getWaveStartTime\(GameModeConfig\.getWaveCount\(\)\) "
        r"return seconds \+ definition\.duration \+ TICK_INTERVAL > finalWave",
        "the final-wave rule no longer measures the event's whole run, plus one tick, against the wave table's "
        "own start for the last wave",
    ),
    (
        "final-asked",
        DIRECTOR,
        "local function eligible(",
        r"if darkIntoFinalWave\(definition, seconds\) then return false end",
        "eligible() no longer asks darkIntoFinalWave: a Blackout or Power Failure could run into Classic's final "
        "wave and Last Light's run to the flare, and its end would wake every nest there",
    ),
    # ── POWER ON and the nests ──
    (
        "nests-dark-events",
        SLEEPER,
        None,
        r"local DARK_EVENTS = EventConfig\.DarkEvents\b",
        "SleeperService's dark events are no longer EventConfig.DarkEvents, the list the director's final-wave "
        "rule reads",
    ),
    (
        "nests-powered-states",
        SLEEPER,
        None,
        r"local POWERED_STATES = table\.freeze\(\{Finale = true, Cutscene = true, Ended = true\}\)",
        "SleeperService's POWERED_STATES no longer holds Finale, Cutscene and Ended",
    ),
    (
        "nests-power-on",
        SLEEPER,
        "local function onEvent(",
        r'if POWERED_STATES\[tostring\(Workspace:GetAttribute\(GA\.CampaignState\) or ""\)\] then trace\([^)]*\) '
        r'else wakeAll\("the lights came back on"\) end',
        "SleeperService wakes every nest when a dark event ends even when POWER ON ended it: every nest at once, "
        "on top of POWER ON's own horde",
    ),
    (
        "nests-one-wake",
        SLEEPER,
        None,
        r'wakeAll\("the lights came back on"\).*wakeAll\("the lights came back on"\)',
        "SleeperService has a second 'lights came back on' wake, outside the POWER ON check",
        False,
    ),
    (
        "power-on-order",
        CAMPAIGN,
        "function CampaignService:onPowerOn(",
        r'ctx\.state = "Finale" setGame\(GA\.CampaignState, ctx\.state\)' + GAP
        + r'serviceCall\("RandomEventDirector", "reset"\)',
        "CampaignService.onPowerOn no longer writes the Finale state before it resets the director: SleeperService "
        "would see the dark end before POWER ON and wake every nest",
    ),
    # ── the supply drop ──
    (
        "drop-clearance",
        SUPPLY,
        None,
        r"local CLEARANCE = CampaignConfig\.Towers\.Radius \+ SPREAD \+ DROPS\.TowerMargin\b",
        "SupplyDrop's clearance is no longer a tower's ring radius + the pile's spread + Drops.TowerMargin",
    ),
    (
        "drop-clear-points",
        SUPPLY,
        "local function clearPoints(",
        r"local boxes = Support\.campaignBoxes\(\)" + GAP + r"for _, point in Support\.dropPoints\(\) do" + GAP
        + r"if Support\.boxDistance\(point\.Position, box\.frame, box\.size\) < CLEARANCE then clear = false",
        "clearPoints no longer drops every pad within CLEARANCE of a light tower's or Campaign prop's bounding box: "
        "the pile could land inside a tower standing on the same pad",
    ),
    (
        "drop-clear-ground",
        SUPPLY,
        "local function clearGround(",
        r"local boxes = Support\.campaignBoxes\(\)" + GAP + r"for _, spot in OpenGround\.reached\(" + GAP
        + r"if Support\.boxDistance\(spot, box\.frame, box\.size\) < CLEARANCE then clear = false",
        "clearGround no longer drops found ground within CLEARANCE of a light tower or a Campaign prop, or takes "
        "ground no path has reached",
    ),
    (
        "alarm-aimed-only",
        DESTRUCTION,
        "function DestructionService:hit(",
        r'if listener and \(cause == "Bullet" or cause == "Melee"\) then listener\(\) end',
        "DestructionService.hit tells a car's alarm about more than a shot or a swing somebody aimed",
    ),
    (
        "promised-not-in-the-dark",
        DIRECTOR,
        "local function begin(",
        r"if promised and \(EventConfig\.DarkEvents\[definition\.id\]",
        "a blackout can start over wave 13's lamps again: the rest of them would come on in the middle of it",
    ),
    (
        "drop-boxes",
        SUPPORT,
        None,
        r"local KEPT_CLEAR = table\.freeze\(\{\s*Attributes\.LightTowerTag,\s*Attributes\.CampaignPropTag,\s*"
        r"Attributes\.GunBenchTag,?\s*\}\)",
        "Support.campaignBoxes no longer measures from every light tower, every Campaign prop and the workbench",
    ),
    (
        "drop-supported",
        SUPPLY,
        "function SupplyDrop.supported(",
        r"if #clearPoints\(\) == 0 and #clearGround\(\) == 0 then return false end",
        "SupplyDrop.supported no longer reads clearPoints and clearGround: a drop could be drawn where start can "
        "find no clear pad and no open ground",
    ),
    (
        "drop-start-declines",
        SUPPLY,
        "function SupplyDrop.start(",
        r"^function SupplyDrop\.start\(context: any\) local points = if context\.marker then \{context\.marker\} "
        r"else clearPoints\(\) if #points == 0 then context\.state\.pad = layPad\(\) points = \{context\.state\.pad\} end "
        r"if #points == 0 then return "
        r"false, SupplyDrop\.explain\(\) end" + GAP + r'if not placer or typeof\(placer\.spawnPickup\) ~= "function" '
        r"then return false, " + GAP + r"if #spawned == 0 then return false, ",
        "SupplyDrop.start no longer declines (false, why) with no clear pad, no ItemPlacer, or nothing built",
    ),
    (
        "drop-never-throws",
        SUPPLY,
        "function SupplyDrop.start(",
        r"\berror\(|\bassert\(",
        "SupplyDrop.start throws: a throw prints a stack trace and still spends the event's cooldown and count; "
        "decline with `return false, why`",
        False,
    ),
    (
        "drop-start-clear-only",
        SUPPLY,
        "function SupplyDrop.start(",
        r"Support\.dropPoints\(\)",
        "SupplyDrop.start reads every drop point instead of clearPoints: the towers would be ignored",
        False,
    ),
    (
        "decline-costs-nothing",
        DIRECTOR,
        "local function begin(",
        r"local ok, started, why = pcall\(module\.start, context\)" + GAP
        + r"if started == false then active = nil entry\.count -= 1" + GAP
        + r'return "declined" end if not context\.tellLater then tell\(context\) end',
        "the director no longer turns `return false, why` from a start into a decline that costs nothing (count "
        "undone, nothing active) before it publishes FL_EventId: a declined blackout would flicker FL_EventId "
        "and wake every nest",
    ),
    # ── broken lamps ──
    (
        "look-pre-blackout",
        DESTRUCTION,
        "local function collectLooks(",
        r'local value = anyChild\.Enabled if child:IsA\("Light"\) then local held = heldByEvent\(child\) if held ~= nil '
        r'then value = held end end table\.insert\(looks, \{instance = child, property = "Enabled", value = value\}\)',
        "DestructionService.collectLooks no longer writes down a held light's state from before the blackout "
        "(heldByEvent): a lamp shot out in the dark would come back dark next round, and every round after on "
        "that map",
    ),
    (
        "look-asks-director",
        DESTRUCTION,
        "local function heldByEvent(",
        r'Registry\.find\("RandomEventDirector"\)' + GAP + r"pcall\(director\.heldLight, director, light\)",
        "heldByEvent no longer asks RandomEventDirector:heldLight",
    ),
    (
        "look-director-asks-event",
        DIRECTOR,
        "function RandomEventDirector:heldLight(",
        r"pcall\(module\.held, running, light\)",
        "RandomEventDirector:heldLight no longer asks the running event's module (held)",
    ),
    (
        "look-saved",
        BLACKOUT,
        "function Blackout.start(",
        r"state\.saved = \{\} for _, entry in state\.mains do state\.saved\[entry\.light\] = entry\.was end",
        "Blackout.start no longer records every light's state from before the event for held()",
    ),
    (
        "broken-usable",
        BLACKOUT,
        "local function usable(",
        r"return entry\.light\.Parent ~= nil and not \(entry\.part ~= nil and Support\.isBroken\(entry\.part\)\)",
        "Blackout's usable() no longer skips a destroyed light, or one whose part DestructionService has broken",
    ),
    (
        "broken-switch",
        BLACKOUT,
        "local function switch(",
        r"if usable\(entry\) then entry\.light\.Enabled = on end",
        "switch() writes lights without asking usable(): a broken lamp would flicker on inside its shattered lens",
    ),
    (
        "broken-putback",
        BLACKOUT,
        "local function putBack(",
        r"if usable\(entry\) then entry\.light\.Enabled = entry\.was end",
        "putBack() writes lights without asking usable(): a lamp shot out in the dark would light up again inside "
        "its shattered lens",
    ),
    (
        "broken-stop",
        BLACKOUT,
        "function Blackout.stop(",
        r"putBack\(state\.mains or \{\}\) putBack\(state\.emergency or \{\}\)",
        "Blackout.stop no longer puts its lights back through putBack, which skips broken lamps",
    ),
    # ── the bonus ──
    (
        "bonus-modes",
        BONUS,
        "function BonusObjective.supported(",
        r"return Workspace:GetAttribute\(GA\.Mode\) ~= GameModeConfig\.Modes\.Versus and statsService\(\) ~= nil end",
        "BonusObjective.supported no longer refuses Versus, where one half's goal would be the other half's "
        "disadvantage, or no longer wants the StatsService it counts with",
    ),
    (
        "bonus-in-a-wave",
        BONUS,
        "function BonusObjective.start(",
        r"round:getPhase\(\) ~= FIGHTING then return false, ",
        "BonusObjective.start no longer declines outside a wave: a goal that starts in a breather starts with "
        "nothing to count",
    ),
    (
        "bonus-wave-word",
        BONUS,
        None,
        r'local FIGHTING = "Active"',
        "BonusObjective's word for a wave being fought is no longer RoundService's PHASE.Active",
    ),
    (
        "bonus-wave-word-screen",
        EVENT_SCREEN,
        None,
        r'local FIGHTING = "Active"',
        "EventController's word for a wave being fought is no longer RoundService's PHASE.Active: a phone would "
        "never show the bonus's counter",
    ),
    (
        "bonus-wave-word-round",
        ROUND,
        None,
        r'local PHASE = table\.freeze\(\{Prep = "Prep", Active = "Active", ',
        "RoundService's word for a wave being fought is no longer \"Active\", which BonusObjective and "
        "EventController compare FL_WavePhase and getPhase() with",
    ),
    (
        "bonus-team-size",
        BONUS,
        "local function targetFor(",
        r"goal\.full \* GameModeConfig\.headcountRow\(team\)\.population",
        "the bonus asks two players for what it asks four: its target no longer follows the horde's own headcount "
        "scale",
    ),
    (
        "bonus-server-counts",
        BONUS,
        "local function addUp(",
        r"tonumber\(stats:get\(player\)\[state\.goal\.stat\]\) or 0",
        "the bonus no longer counts off StatsService's own row: a second tally is one more to disagree with the "
        "poster",
    ),
    (
        "bonus-hears-no-client",
        BONUS,
        None,
        r"OnServerEvent|OnServerInvoke|InvokeClient",
        "BonusObjective listens to a client: nothing a client sends may count toward the bonus",
        False,
    ),
    (
        "bonus-once",
        BONUS,
        "function BonusObjective.update(",
        r"if state\.done or not state\.goal or not stats then return end" + GAP
        + r"if state\.total < state\.target then return end state\.done = true" + GAP + r"pay\(stats\)",
        "BonusObjective.update can pay twice: `done` has to be asked first and set before anybody is paid",
    ),
    (
        "bonus-same-for-all",
        BONUS,
        "local function pay(",
        r'if isTakingPart\(player\) then paid \+= 1 stats:credit\(player, "bonus", 1\)',
        "the bonus no longer pays everybody taking part one each, through StatsService's `bonus` counter",
    ),
    (
        "bonus-writes",
        BONUS,
        None,
        r"SetAttribute\((?!GA\.EventGoal,|GA\.EventCount,|GA\.EventTarget,)|Remotes\.(?!Event\.Notice:)|"
        r"setObjective|CampaignService|LevelService",
        "BonusObjective writes something besides its own three attributes and the notice that pays it: the "
        "objective line, the arrow and Campaign's card belong to the round",
        False,
    ),
    (
        "bonus-no-siren",
        EVENT_SCREEN,
        "function EventController:start(",
        r"if payload\.id == ID\.BonusObjective then cue\(AudioConfig\.UI\.ObjectiveChange\) refreshWorld\(\) "
        r"return end show\(payload\.name\) if payload\.siren ~= false then cue\(AudioConfig\.Event\.Siren\) end",
        "the bonus comes up with the siren, which says something is coming for you, or the other events without it "
        "(but for one whose own warning it would drown: the surge's howl)",
    ),
    (
        "event-heard-where-seen",
        EVENT_SCREEN,
        "local function cue(",
        r"if gui\.Enabled then UiSound\.play\(definition\) end",
        "the sounds of an event's banner are no longer kept to where the banner is seen: a siren would go off in "
        "the main menu over somebody else's round",
    ),
    # ── MapAudit says what the game does ──
    (
        "audit-reads-switch",
        MAP_AUDIT,
        "local function auditEvents(",
        r'local fallback = EventConfig\.Fallback local searching = typeof\(fallback\) == "table" and '
        r"fallback\.Enabled == true",
        "MapAudit's Events section no longer reads EventConfig.Fallback.Enabled, so it cannot say whether the "
        "game's own lamp search runs",
    ),
    (
        "audit-same-search",
        MAP_AUDIT,
        "local function auditEvents(",
        r"pcall\(Lamps\.survey, root, taggedAtArm\(root, root\.Name\)\)" + GAP + r"if #lamps >= fallback\.MinLamps then",
        "MapAudit no longer counts with the game's own search (Lamps.survey) against Fallback.MinLamps: the audit "
        "and a round could disagree about whether a map gets blackouts",
    ),
    (
        "audit-requires-lamps",
        MAP_AUDIT,
        None,
        r'local Lamps = eventsModule\("Lamps"\)',
        "MapAudit no longer requires the game's own Server.Events.Lamps",
    ),
    (
        "audit-no-events-folder",
        MAP_AUDIT,
        "local function auditEvents(",
        r'if searching then searchLine\(string\.format\("no %s folder", names\.Root\)\)' + GAP
        + r'else todo\(string\.format\("no %q folder: no Blackout, no Power Failure',
        "MapAudit says 'no Blackout, no Power Failure' for a map with no Events folder while the game's own search "
        "is on: the tester would report that the Backrooms cannot go dark when it does",
    ),
    (
        "audit-no-lights",
        MAP_AUDIT,
        "local function auditEvents(",
        r'if not mains and searching then searchLine\(string\.format\("no %s/%s", names\.Root, names\.Lights\)\) '
        r'elseif not mains then todo\(string\.format\("no %s/%s: Blackout and Power Failure are never offered here"',
        "MapAudit says 'never offered here' for a map with no Events/Lights while the game's own search is on: "
        "the tester would report that Clinton cannot go dark when it does",
    ),
)

# Exactly the code Campaign's Sites and Landing (dropPoints) and an authored Lights folder
# (lights) were written against. Change one on purpose and copy its new tight() text here.
PINNED = (
    (
        SUPPORT,
        "function Support.lights(",
        'function Support.lights(kind: string): {Light} local events = Support.eventsFolder() local folder = '
        "findFolder(events, kind) local out: {Light} = {} if not folder then return out end local parts = 0 for _, "
        'descendant in folder:GetDescendants() do if descendant:IsA("Light") then table.insert(out, descendant) '
        'elseif descendant:IsA("BasePart") then parts += 1 end end if #out == 0 and parts > 0 then '
        'warnOnce("nolights:" .. kind, string.format("the map\'s Events/%s folder has %d part(s) in it and no Light '
        'objects, " .. "so a blackout there would turn nothing off. Put a PointLight, " .. "SpotLight or '
        'SurfaceLight in each fixture.", kind, parts)) end return out end',
    ),
    (
        SUPPORT,
        "function Support.dropPoints(",
        "function Support.dropPoints(): {BasePart} local events = Support.eventsFolder() local folder = "
        "findFolder(events, FOLDERS.SupplyDrops) local out: {BasePart} = {} if not folder then return out end for _, "
        'descendant in folder:GetDescendants() do if descendant:IsA("BasePart") then table.insert(out, descendant) '
        "end end return out end",
    ),
)

# Instance writes. Lamps and MapAudit make none: one only reads a map, the other is pasted into Studio.
WRITES = re.compile(
    r":SetAttribute\(|:AddTag\(|:RemoveTag\(|:Destroy\(|Instance\.new\(|\.Parent = |:Clone\(|\.Enabled = |"
    r":PivotTo\(|:ClearAllChildren\(|\.CFrame = |\.Anchored = |\.Transparency = "
)


def first_difference(expected, actual):
    at = next((i for i, (a, b) in enumerate(zip(expected, actual)) if a != b), min(len(expected), len(actual)))
    low = max(at - 40, 0)
    return f"It should read …{expected[low:at + 50]}… where it now has …{actual[low:at + 50]}…"


def guard_checks():
    sources, codes = {}, {}
    for row in GUARDS:
        _, path, scope, pattern, what = row[:5]
        present = row[5] if len(row) > 5 else True
        name = os.path.splitext(path[-1])[0]
        source = sources.setdefault(path, read(*path))
        if scope is None:
            code = codes.setdefault((path, None), tight(source))
        else:
            body = body_of(source, scope)
            if body is None:
                problems.append(f"{name} has no `{scope}`, which a guard here holds: {what}")
                continue
            code = codes.setdefault((path, scope), tight(body + "\nend"))
        check((re.search(pattern, code, re.S) is not None) == present, f"{name}: {what}")

    for path, scope, expected in PINNED:
        body = body_of(read(*path), scope)
        if body is None:
            problems.append(f"Support has no `{scope}`, which Campaign's sites and landing lean on")
            continue
        actual = tight(body + "\nend")
        check(
            actual == expected,
            f"{scope[9:-1]} changed: Campaign's tower sites and helicopter landing read Support.dropPoints, and an "
            f"authored Events/Lights is read by Support.lights, so both stay exactly the code they were written against. "
            f"{first_difference(expected, actual)}",
        )


def config_checks():
    config = read(*EVENT_CONFIG)
    fallback = code_of(block_after(config, "EventConfig.Fallback = table.freeze({"))
    versus = re.search(r"\bVersus = (true|false)\b", fallback)
    check(
        versus is not None and versus.group(1) == "false",
        "EventConfig.Fallback.Versus is not false: Versus keeps only authored Events/Lights unless the user says "
        "otherwise",
    )
    lamps = re.search(r"\bMinLamps = (\d+)\b", fallback)
    check(
        lamps is not None and int(lamps.group(1)) >= 2,
        "EventConfig.Fallback.MinLamps is not a whole number of 2 or more: one street lamp and a radio mast "
        "are not a blackout",
    )
    check(
        re.search(r"\bEnabled = (true|false)\b", fallback) is not None,
        "EventConfig.Fallback.Enabled is not a plain true or false",
    )
    check(
        re.search(
            r"EventConfig\.DarkEvents = table\.freeze\(\{\[ID\.Blackout\] = true, \[ID\.PowerFailure\] = true\}\)",
            tight(config),
        )
        is not None,
        "EventConfig.DarkEvents is no longer exactly Blackout and Power Failure: the final-wave rule and the "
        "nests' wake-up read it",
    )
    check(
        'Attributes.KeepLitTag = "FL_KeepLit"' in tight(read(*ATTRIBUTES)),
        'Attributes.KeepLitTag is no longer "FL_KeepLit", the tag the docs tell the tester to use',
    )


def bonus_checks():
    config = read(*EVENT_CONFIG)
    row = re.search(r"table\.freeze\(\{id = ID\.BonusObjective,.*?\}\)", tight(config))
    fields = dict(re.findall(r"(\w+) = ([\w.]+)", row.group(0))) if row else {}
    check(
        fields.get("repeatable") == "false",
        "the bonus's row in EventConfig is gone or repeatable: it pays, so a round sees it once",
    )
    longest = max(int(float(n)) for n in re.findall(r"\bbreather = (\d+)", read("src", "shared", "Config", "GameModeConfig.lua")))
    check(
        float(fields.get("duration", 0)) > longest * 2,
        f"the bonus runs for less than twice the longest breather ({longest} s): one could begin at a wave's end and "
        "be over before there was anything left to count",
    )
    goals = tight(block_after(config, "EventConfig.Bonus = table.freeze({"))
    asks = re.findall(r'ask = "([^"]*)"', goals)
    check(
        len(asks) >= 2 and all(ask.count("%d") == 1 and ask.upper().replace("%D", "%d") == ask for ask in asks),
        "a goal in EventConfig.Bonus does not say what it asks for in capitals, with its number in it once",
    )


def lamps_checks():
    lamps = tight(read(*LAMPS))
    reads = re.findall(r"(?<![\w.])PuzzleConfig\s*[.:\[]\s*\w*", lamps)
    check(
        not reads,
        "Lamps reads PuzzleConfig beyond its keys ending in Tag (" + ", ".join(reads) + "): the runtime filter goes "
        "by tags only, because a puzzle's 'Light' or 'Door' folds onto every folder called Lights or Doors and "
        "the blackout would quietly take nothing",
    )
    names = re.findall(r'"(?:Light|Lights|Door|Doors|Gate|Gates|Indicator)"', re.sub(r'IsA\("Light"\)', "", lamps), re.I)
    check(
        not names,
        "Lamps compares a name with " + ", ".join(names) + ": those fold onto half of every map, and a blackout "
        "would skip every lamp in a folder called Lights",
    )
    writes = WRITES.findall(lamps)
    check(not writes, "Lamps writes to an instance (" + ", ".join(writes) + "): it only ever reads a map")

    # Lamps.survey is MapAudit's; Lamps.build is reached from Support.warm alone.
    survey, build = [], []
    for folder, _, files in os.walk(os.path.join(ROOT, "src")):
        for file in files:
            if not file.endswith(".lua"):
                continue
            path = os.path.join(folder, file)
            relative = os.path.relpath(path, ROOT)
            with open(path, encoding="utf-8") as handle:
                raw = handle.read()
            if "survey" not in raw and "Lamps.build" not in raw:
                continue
            code = tight(raw)
            mine = relative == os.path.join(*LAMPS)
            # Campaign's Maze.survey is another thing: a walk with a limit of its own (Maze.MostSeconds).
            code = re.sub(r"\bMaze\.survey\b", "", code)
            survey += [relative] * len(re.findall(r"\.survey\b", code.replace("function Lamps.survey(", "") if mine else code))
            build += [relative] * len(re.findall(r"\bLamps\.build\(", code.replace("function Lamps.build(", "") if mine else code))
    check(
        not survey,
        "the game calls Lamps.survey (" + ", ".join(survey) + "): it walks a whole map in one go, the hitch the "
        "sliced build exists to avoid, and is MapAudit's alone",
    )
    warm = tight(body_of(read(*SUPPORT), "function Support.warm(") or "")
    check(
        build == [os.path.join(*SUPPORT)] and "Lamps.build(root," in warm,
        "Lamps.build is called from somewhere besides Support.warm (" + ", ".join(build) + "): the list must be "
        "started only at prep, on a map change or by the Studio trigger, never from the tick",
    )


def director_checks():
    source = read(*DIRECTOR)
    start = tight(body_of(source, "function RandomEventDirector:start(") or "")
    heartbeat = start.find("serviceTrove:connect(RunService.Heartbeat")
    check(
        heartbeat >= 0 and "warm(" not in start[heartbeat:] and "Lamps" not in start[heartbeat:],
        "the director's Heartbeat handler starts or walks the lamp list: the list is built at prep and on a map "
        "change, a slice a frame, never from the tick",
    )
    code = tight(source)
    studio = code.find("RunService:IsStudio()")
    beat = code.find("serviceTrove:connect(RunService.Heartbeat")
    uses = [m.start() for m in re.finditer(r"GA\.DebugEvent\b", code)]
    check(
        uses and studio >= 0 and all(studio < at < beat for at in uses),
        "the director reads FL_DebugEvent outside its RunService:IsStudio() block: the trigger must never be "
        "listened to in a live game",
    )
    others = []
    for folder, _, files in os.walk(os.path.join(ROOT, "src")):
        for file in files:
            if file.endswith(".lua") and file not in ("RandomEventDirector.lua", "Attributes.lua"):
                with open(os.path.join(folder, file), encoding="utf-8") as handle:
                    raw = handle.read()
                if "DebugEvent" in raw and "DebugEvent" in tight(raw):
                    others.append(file)
    check(not others, "FL_DebugEvent is read outside the director (" + ", ".join(others) + "): Studio's trigger is the director's alone")


def blackout_checks():
    blackout = tight(read(*BLACKOUT))
    writes = re.findall(r"\.Enabled = ", blackout)
    check(
        len(writes) == 2,
        f"Blackout writes a light's Enabled {len(writes)} time(s), where only switch() and putBack() should: "
        "those two skip a broken lamp, anywhere else would relight one inside its shattered lens",
    )


def audit_checks():
    audit = tight(read(*MAP_AUDIT))
    writes = WRITES.findall(audit)
    check(
        not writes,
        "MapAudit writes to an instance (" + ", ".join(writes) + "): it is pasted into Studio's command bar and "
        "promises to change nothing in the place",
    )


def main():
    try:
        guard_checks()
        config_checks()
        lamps_checks()
        director_checks()
        blackout_checks()
        bonus_checks()
        audit_checks()
    except (ConfigError, OSError, KeyError, ValueError, AttributeError, IndexError, TypeError) as err:
        problems.append(f"could not read what this checks: {type(err).__name__}: {err}")

    if problems:
        print("events fallback: FAILED", file=sys.stderr)
        for problem in problems:
            print(f"  - {problem}", file=sys.stderr)
        return 1

    print(
        f"events fallback: {checked} checks hold; an authored Events/Lights wins and the mast is "
        "never taken, in every mode; tags keep a fixture lit, names never do; fires by their own part and a "
        "fixture-sized model; MinLamps gates the search and Versus keeps authored lights only; the list is built "
        "in slices off the tick and forgotten with the map; no dark event reaches Classic's final wave; POWER ON "
        "wakes no nest; drops keep clear of the towers and decline without throwing; a lamp shot out in the dark "
        "comes back lit next round; the bonus counts on the server, pays everybody once and writes nothing of the "
        "round's; MapAudit counts with the same search and writes nothing"
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
