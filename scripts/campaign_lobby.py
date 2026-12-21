#!/usr/bin/env python3
"""
campaign_lobby: Campaign's menu, map vote, matchmaking and join guards, and the
main menu's mode entries checked against the layout they must keep.

    python3 -I scripts/campaign_lobby.py

Campaign is a third mode, on the menu since alpha52 (CampaignConfig.Enabled
off hides it again). What it added to the menu, the map vote, matchmaking,
the spectate card and the solo pause has to leave Classic and Versus exactly as
they were, and this holds the lines that make it so.

1. The mode entries. A model of MainMenuController.layoutColumns, with its
   rules (`tight`, `row`, the row's size, the briefing column) read out of the
   Luau, so a change there changes what is checked:

     A. two entries (the menu without Campaign) lay out exactly as the base
        formula did, at every reference height from 300 to 1600;
     B. three entries never run past the nav row, overlap, print a pitch line
        over the next entry or into the nav row's rule, meet the lobby panel,
        or meet the briefing column while it shows, at 4:3 to 21:9;
     C. three entries are thumb-sized: 42 real pixels on the short side at
        640x360, and never shorter than MENU.ENTRY_TAP_MIN where they stack,
        which is itself 42 real pixels or more at UITheme.Scale.Min.

2. The guards, as text with comments stripped and whitespace and stylua's
   wrapping folded (see GUARDS): each Campaign branch with the condition in
   front of it, so dropping or flipping one fails here rather than in Studio.
   RoundService's own guards are campaign_ladder.py's.

Nothing here reads CampaignConfig.Enabled. Needs only Python 3, and runs
isolated (python3 -I), as check.sh runs it.
"""
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)

MAIN_MENU = ("src", "client", "UI", "MainMenuController.lua")
MENU_LAYOUT = ("src", "client", "UI", "MainMenuLayout.lua")
UI_THEME = ("src", "shared", "Config", "UITheme.lua")
PLAY = ("src", "client", "UI", "PlayController.lua")
SPECTATE = ("src", "client", "UI", "SpectateController.lua")
MATCHMAKING = ("src", "server", "Round", "MatchmakingService.lua")
BOOTSTRAP = ("src", "server", "init.server.lua")
MAP_VOTE = ("src", "server", "Round", "MapVoteService.lua")
PAUSE = ("src", "server", "Round", "PauseService.lua")
MAP_CONFIG = ("src", "shared", "Config", "MapConfig.lua")

problems = []


def read(parts):
    with open(os.path.join(ROOT, *parts), encoding="utf-8") as handle:
        return handle.read()


def check(ok, message):
    if not ok:
        problems.append(message)
    return ok


# ── Luau as text ────────────────────────────────────────────────────────────
LONG_OPEN = re.compile(r"\[(=*)\[")


def code_of(text, keep_lines=False):
    """The source with its comments blanked (strings kept, long ones included) and
    every run of whitespace one space; or (keep_lines) with only the comments gone,
    their line breaks kept, so the layout rules below can still be read by line."""
    out, i, n = [], 0, len(text)
    while i < n:
        if text.startswith("--", i):
            start = i
            long = LONG_OPEN.match(text, i + 2)
            if long:
                close = "]" + long.group(1) + "]"
                end = text.find(close, long.end())
                i = n if end < 0 else end + len(close)
            else:
                end = text.find("\n", i)
                i = n if end < 0 else end
            out.append("\n" * text.count("\n", start, i) if keep_lines else " ")
            continue
        char = text[i]
        if char in "\"'":
            j = i + 1
            while j < n and text[j] != char and text[j] != "\n":
                j += 2 if text[j] == "\\" else 1
            out.append(text[i : j + 1])
            i = j + 1
            continue
        long = LONG_OPEN.match(text, i) if char == "[" else None
        if long:
            close = "]" + long.group(1) + "]"
            end = text.find(close, long.end())
            end = n if end < 0 else end + len(close)
            out.append(text[i:end])
            i = end
            continue
        out.append(char)
        i += 1
    return "".join(out) if keep_lines else re.sub(r"\s+", " ", "".join(out))


def tight(text):
    """code_of, blind to how stylua wraps a line as well: no space just inside a
    bracket and no trailing comma before a closing one."""
    code = code_of(text)
    code = re.sub(r"([(\[{]) ", r"\1", code)
    code = re.sub(r" ([)\]}])", r"\1", code)
    code = re.sub(r",\s*([)\]}])", r"\1", code)
    return code.strip()


# ── 1. the mode entries ─────────────────────────────────────────────────────
def table_numbers(src, head):
    """The numeric fields of the table constructor that follows `head`."""
    start = src.index(head)
    i = src.index("{", start)
    depth, j = 0, i
    while True:
        if src[j] == "{":
            depth += 1
        elif src[j] == "}":
            depth -= 1
            if depth == 0:
                break
        j += 1
    block = code_of(src[i : j + 1])
    return {name: float(value) for name, value in re.findall(r"(\w+) = (-?[0-9.]+)\s*,", block)}


def function_body(src, header):
    start = src.index(header)
    return src[start : src.index("\nend\n", start)]


def statement(body, head, indent="\t"):
    """The whole statement `head ...` at `indent`, continuation lines included
    (stylua wraps a long `local row = ...` over several), or None."""
    lines = body.split("\n")
    for index, line in enumerate(lines):
        if line.startswith(indent + head):
            parts = [line[len(indent) + len(head) :]]
            for following in lines[index + 1 :]:
                if not following.strip():
                    continue  # a comment's line, blanked by code_of(keep_lines=True)
                if following.startswith(indent + "\t") and not following.strip().startswith("--"):
                    parts.append(following.strip())
                else:
                    break
            return " ".join(" ".join(parts).split())
    return None


def grab(body, pattern):
    match = re.search(pattern, body, re.S)
    return " ".join(match.group(1).split()) if match else None


def to_py(expr):
    expr = re.sub(r"\b(MENU|LAYOUT|TEXT)\.(\w+)", r"\1['\2']", expr)
    expr = expr.replace("math.clamp(", "clamp(").replace("math.max(", "max(").replace("math.min(", "min(")
    return expr.replace("~=", "!=")


def clamp(value, low, high):
    return min(max(value, low), high)


def frange(low, high, step):
    value = low
    while value <= high + 1e-9:
        yield round(value, 4)
        value += step


def menu_checks():
    MENU = table_numbers(read(MENU_LAYOUT), "local MainMenuLayout = table.freeze(")
    theme = read(UI_THEME)
    TEXT = table_numbers(theme, "UITheme.TextSize = table.freeze(")
    LAYOUT = table_numbers(theme, "UITheme.Layout = table.freeze(")
    # Comments blanked first: a trailing note on a rule's line, or a note between a
    # wrapped rule's lines, must neither break the model nor cut a rule short.
    body = code_of(function_body(read(MAIN_MENU), "local function layoutColumns("), keep_lines=True)
    # The mode entries' loop alone: the nav row's loop below it has an `entry.line` too.
    modes = body[body.index("for index, entry in modeEntries do") : body.index("if briefingColumn then")]

    rules = {
        "tight": statement(body, "local tight = "),
        "row": statement(body, "local row = "),
        "row height": grab(body, r"if row then\s*height = (.*?)\n"),
        "row width": statement(body, "local width = ", indent="\t\t\t"),
        "row x": grab(body, r"entry\.button\.Position =\s*UDim2\.new\((MENU\.COLUMN_X \+ \(index - 1\).*?), 0, 0, entryTop\)"),
        "stack title flag": grab(modes, r"entry\.title\.TextSize = if (\w+) then TEXT\.Heading else TEXT\.Display"),
        "stack line flag": grab(modes, r"entry\.line\.Visible = not (\w+)\s*\n"),
        "briefing": statement(body, "briefingColumn.Visible = ", indent="\t\t"),
    }
    missing = [name for name, rule in rules.items() if not rule]
    if not check(not missing, f"MainMenuController.layoutColumns: cannot find the {', '.join(missing)} rule"):
        return
    for name in ("ENTRY_TAP_MIN", "ENTRY_HEIGHT_COMPACT", "ENTRY_HEIGHT", "ENTRY_GAP", "COMPACT_HEIGHT"):
        if not check(name in MENU, f"MainMenuLayout has no {name}, which the mode entries are laid out by"):
            return

    title_line = TEXT["Title"] + 6
    title_line_compact = TEXT["Display"] + 6

    def layout(R, count, new=True):
        """layoutColumns' mode entries at reference height R: the Luau's rules, or
        (new=False) the base formula the menu had before Campaign."""
        compact = R < MENU["COMPACT_HEIGHT"]
        title_bottom = (
            R * 0.13
            + TEXT["Body"]
            + LAYOUT["ElementGap"]
            + (title_line_compact if compact else title_line) * 2
            + LAYOUT["PanelPadding"]
        )
        nav_top = R - LAYOUT["ScreenMargin"] * 2 - MENU["NAV_HEIGHT"] - LAYOUT["PanelPadding"] * 2
        room = nav_top - (title_bottom + LAYOUT["ScreenMargin"]) - LAYOUT["ElementGap"]
        height = clamp(
            (room - (count - 1) * MENU["ENTRY_GAP"]) / count, MENU["ENTRY_HEIGHT_COMPACT"], MENU["ENTRY_HEIGHT"]
        )
        stack = count * height + (count - 1) * MENU["ENTRY_GAP"]
        env = dict(MENU=MENU, LAYOUT=LAYOUT, TEXT=TEXT, clamp=clamp, compact=compact, height=height, room=room,
                   count=count)
        tight_ = compact
        row = False
        if new:
            tight_ = eval(to_py(rules["tight"]), {}, env)
            env["tight"] = tight_
            row = eval(to_py(rules["row"]), {}, env)
        if row:
            height = eval(to_py(rules["row height"]), {}, env)
            stack = height
        entry_top = title_bottom + LAYOUT["ScreenMargin"] + max((room - stack) * 0.5, 0)
        flags = {"compact": compact, "tight": tight_, "row": row}
        entries = []
        for index in range(1, count + 1):
            if row:
                env2 = dict(env, index=index)
                width = eval(to_py(rules["row width"]), {}, env2)
                env2["width"] = width
                entries.append(dict(x=eval(to_py(rules["row x"]), {}, env2), y=entry_top, w=width, h=height,
                                    title=TEXT["Large"], line=False))
            else:
                # Indexed, not .get(..., compact): a flag the model does not know is a KeyError
                # (reported below), never silently the base formula's `compact`.
                title_flag = flags[rules["stack title flag"]] if new else compact
                line_flag = flags[rules["stack line flag"]] if new else compact
                entries.append(dict(x=MENU["COLUMN_X"], y=entry_top + (index - 1) * (height + MENU["ENTRY_GAP"]),
                                    w=MENU["ENTRY_WIDTH"], h=height,
                                    title=TEXT["Heading"] if title_flag else TEXT["Display"], line=not line_flag))
        briefing = not compact
        if new:
            briefing = eval(to_py(rules["briefing"]), {}, dict(env, row=row, tight=tight_))
        return dict(compact=compact, row=row, nav_top=nav_top, entry_top=entry_top, stack=stack, entries=entries,
                    briefing=briefing)

    # A. Two entries: exactly the menu there was before Campaign.
    changed = [R for R in frange(300, 1600, 0.25)
               if (lambda old, new: old["entries"] != new["entries"] or old["briefing"] != new["briefing"])(
                   layout(R, 2, new=False), layout(R, 2))]
    check(not changed, "the two-entry menu (no Campaign) no longer lays out as it did, at reference heights "
          f"{min(changed or [0]):.2f} to {max(changed or [0]):.2f}: layoutColumns' rules must leave two "
          "entries alone")

    # B. Three entries: in the band, apart, readable, clear of the panels.
    line_bottom = LAYOUT["PanelPadding"] + TEXT["Display"] + 8 + TEXT["Body"] + 4
    aspects = {"4:3": 4 / 3, "3:2": 1.5, "16:10": 1.6, "16:9": 16 / 9, "19.5:9": 19.5 / 9, "21:9": 21 / 9}
    found = {}
    for name, aspect in aspects.items():
        for R in frange(480, 1600, 0.5):
            g = layout(R, 3)
            W = R * aspect
            entries = g["entries"]
            for i, e in enumerate(entries):
                faults = []
                if e["y"] + e["h"] > g["nav_top"] + 1e-6:
                    faults.append(f"entry {i + 1} runs past the nav row")
                # A pitch line overhangs a short entry; it must stop above the nav
                # row's rule, which hangs PanelPadding above the nav row's top.
                if not g["row"] and e["line"]:
                    line_end = (line_bottom if e["title"] == TEXT["Display"]
                                else LAYOUT["PanelPadding"] + e["title"] + 8 + TEXT["Body"] + 4)
                    if e["y"] + line_end > g["nav_top"] + LAYOUT["PanelPadding"] + 1e-6:
                        faults.append(f"entry {i + 1}'s pitch line runs into the nav row's rule")
                if not g["row"] and i + 1 < len(entries):
                    if e["line"]:
                        content = (line_bottom if e["title"] == TEXT["Display"]
                                   else LAYOUT["PanelPadding"] + e["title"] + 8 + TEXT["Body"] + 4)
                    else:
                        content = LAYOUT["PanelPadding"] + e["title"] + 6
                    if e["y"] + content > entries[i + 1]["y"] + 1e-6:
                        faults.append(f"entry {i + 1}'s text runs into entry {i + 2}")
                if g["row"] and i + 1 < len(entries) and e["x"] + e["w"] > entries[i + 1]["x"] + 1e-9:
                    faults.append(f"row entries {i + 1} and {i + 2} overlap")
                # The lobby panel: x 0.61 to 0.91 of the width, y 0.15R to 0.15R + 260.
                if e["x"] + e["w"] > 1 - 0.09 - 0.3 + 1e-9 and e["y"] < 0.15 * R + 260 and e["y"] + e["h"] > 0.15 * R:
                    faults.append(f"entry {i + 1} meets the lobby panel")
                # The briefing column: right-anchored at 0.91W, 300 wide, 205 tall, centred on the stack.
                if g["briefing"]:
                    top = g["entry_top"] + g["stack"] * 0.5 - 102.5
                    if (e["x"] + e["w"]) * W > 0.91 * W - 300 and e["y"] < top + 205 and e["y"] + e["h"] > top:
                        faults.append(f"entry {i + 1} meets the briefing column")
                for fault in faults:
                    low, high = found.get((name, fault), (R, R))
                    found[(name, fault)] = (min(low, R), max(high, R))
    for (name, fault), (low, high) in sorted(found.items()):
        problems.append(f"three mode entries at {name}: {fault} at reference heights {low:.1f} to {high:.1f}")

    # C. Thumb-sized: 42 real px at 640x360 (drawn at the 0.75 floor), and never a
    #    stacked entry under MENU.ENTRY_TAP_MIN, which is 42 real px at that floor.
    for i, e in enumerate(layout(480, 3)["entries"]):
        short = min(e["w"] * 640 / 0.75, e["h"]) * 0.75
        check(short >= 42 - 1e-6, f"at 640x360 mode entry {i + 1} of three is {short:.1f} real px on its short "
              "side (42 is the project's tap size)")
    stubby = [R for R in frange(300, 1600, 0.25)
              if not layout(R, 3)["row"] and layout(R, 3)["entries"][0]["h"] < MENU["ENTRY_TAP_MIN"] - 1e-6]
    check(not stubby, f"three stacked mode entries come out under MENU.ENTRY_TAP_MIN at reference heights "
          f"{min(stubby or [0]):.2f} to {max(stubby or [0]):.2f}: they should take the row there")
    # And the floor that check measures against: lowered, it would pass stubbier stacks.
    floor = table_numbers(theme, "UITheme.Scale = table.freeze(")["Min"]
    check(MENU["ENTRY_TAP_MIN"] * floor >= 42 - 1e-6,
          f"MENU.ENTRY_TAP_MIN is {MENU['ENTRY_TAP_MIN'] * floor:.1f} real px at UITheme.Scale.Min "
          f"({floor:g}), under the project's 42: three stacked entries would be too small to tap")


# ── 2. the guards ───────────────────────────────────────────────────────────
GUARDS = (
    # The menu and the play panel list Campaign only while it is switched on.
    (MAIN_MENU, "if CampaignConfig.Enabled then table.insert(MODE_ENTRIES, {id = MODES.Campaign,",
     "the main menu's Campaign entry is no longer behind CampaignConfig.Enabled"),
    (MAIN_MENU, 'if typeof(payload) == "table" and typeof(payload.campaign) == "table" then',
     "the results poster's Campaign lines no longer wait for RoundEnded.campaign, which Classic and Versus "
     "never carry"),
    (MAIN_MENU, 'local fought = if Attributes.get(Workspace, GA.Mode, "") == MODES.Campaign then '
     "math.floor(tonumber(Workspace:GetAttribute(GA.CampaignWave)) or 0) else 0 if fought > 0 then wave = fought end",
     "the lobby panel's count of waves fought is no longer read off FL_CampaignWave only in a Campaign round "
     "(the count is not zeroed until the lobby, so a Classic round would show a Campaign number)"),
    (MAIN_MENU, 'local caption = "WAVE, IN PROGRESS" if fought > 0 then local stage = Attributes.get(Workspace, '
     'GA.CampaignState, "")',
     "the lobby panel's Campaign caption (LIGHT TOWERS k/N, THE FINALE) is no longer behind a count of Campaign "
     "waves fought, so a Classic or Versus round could read Campaign's attributes"),
    (MAIN_MENU, 'if stage == "Unlocked" or stage == "Finale" or stage == "Cutscene" then caption = '
     "CampaignConfig.Copy.LobbyFinale elseif lobby.joinable and total > 0 then",
     "the lobby panel no longer says THE FINALE from every tower lit, or counts light towers for a round that "
     "no longer takes joiners or has none to count"),
    (MAIN_MENU, "local total = math.floor(tonumber(Workspace:GetAttribute(GA.CampaignTowersTotal)) or 0)",
     "the lobby panel no longer reads FL_CampaignTowersTotal, the count its LIGHT TOWERS caption clamps the towers "
     "lit to and shows after the slash"),
    (MAIN_MENU, "local ever = math.floor(tonumber(Workspace:GetAttribute(GA.CampaignTowersEver)) or 0) caption = "
     "string.format(CampaignConfig.Copy.LobbyTowers, math.clamp(ever, 0, total), total) end end "
     'lobbyCaption.Text = if wave > 0 then caption else "ROUND IN PROGRESS"',
     "the lobby panel no longer fills CampaignConfig.Copy.LobbyTowers' two %d with the towers ever lit (clamped to "
     "the total) and the total, or no longer shows its caption under a wave number: a missing argument throws in "
     "refreshLobby every time the panel redraws while a Campaign round still takes joiners"),
    (MAIN_MENU, "for _, key in {GA.CampaignTowersEver, GA.CampaignState} do "
     "trove:connect(Workspace:GetAttributeChangedSignal(key), refreshLobby) end",
     "the lobby panel no longer redraws as a tower is lit or the door shuts: LobbyStateChanged is not re-sent "
     "for either, so its caption would lag by up to the slow repeat"),
    (MAIN_MENU, "local row = count > 2 and tight and",
     "the mode row is no longer for three entries only: the menu without Campaign would change"),
    # Where the model (B) puts the nav row's rule: PanelPadding above the row, nav_top + PanelPadding.
    (MAIN_MENU, 'local rule = Widgets.rule(row, "Rule", COLOR.Border) '
     "rule.Position = UDim2.fromOffset(0, -LAYOUT.PanelPadding)",
     "the nav row's rule no longer hangs PanelPadding above the row, which is where the mode-entry model "
     "checks that no pitch line runs into it: move the model's rule with it"),
    (PLAY, "if CampaignConfig.Enabled then table.insert(ids, MODES.Campaign) end",
     "the play panel's Campaign button is no longer behind CampaignConfig.Enabled"),
    # Matchmaking: refused while off, Campaign's own rules only for Campaign.
    (MATCHMAKING, "local mode = MODES[value] if mode == MODES.Campaign and not CampaignConfig.Enabled then "
     "return nil end return mode",
     "matchmaking no longer refuses Campaign while CampaignConfig.Enabled is off"),
    (MATCHMAKING, "return if mode == MODES.Versus then GameModeConfig.Versus elseif mode == MODES.Campaign then "
     "GameModeConfig.Campaign else GameModeConfig.Classic",
     "modeConfig no longer gives Versus and Classic their own headcounts"),
    (MATCHMAKING, "local function acceptsJoinInProgress(): boolean if roundMode() == MODES.Campaign then",
     "join-in-progress no longer applies Campaign's rule to Campaign rounds alone"),
    (MATCHMAKING, "return roundIsRunning() and roundWaveIndex() <= MM.JoinInProgressUntilWave end",
     "join-in-progress no longer keeps Classic's wave rule for every other mode"),
    (MATCHMAKING, "if state == Enums.RoundState.InProgress then if mode == MODES.Campaign then return true end "
     'return typeof(entry.waveIndex) == "number" and entry.waveIndex <= MM.JoinInProgressUntilWave end',
     "the server browser no longer keeps the wave rule for every entry but Campaign's"),
    (MATCHMAKING, "if running and roundMode() == MODES.Campaign then",
     "the browser's re-advertise on a Campaign state change is no longer Campaign's alone"),
    (MATCHMAKING, "player:SetAttribute(Attributes.Player.LeftMatch, false) admittedMidRound[player] = nil "
     "movingAdmitted[player] = nil",
     "requestMode no longer decides a mid-round admission again when it clears LeftMatch, or leaves FIND "
     "ANOTHER SERVER's withdrawn admission for a late failure to hand back over what this ask decided"),
    (MATCHMAKING, 'local eliminated = false if survivors and typeof(survivors.isEliminated) == "function" then '
     "local ok, out = pcall(survivors.isEliminated, survivors, player) eliminated = ok and out == true end "
     'local returning = false local service = round() if service and typeof(service.isCampaignReturner) == '
     '"function" then local ok, out = pcall(service.isCampaignReturner, service, player) returning = ok and '
     "out == true end admittedMidRound[player] = if eliminated or returning then nil else true",
     "admit() marks the eliminated, or a Campaign leaver, for a breather drop-in again (full health and "
     "their lives back for a trip to the menu), or no longer asks SurvivorService and RoundService which "
     "they are"),
    (MATCHMAKING, "dropIn = if roundMode() == MODES.Campaign and CampaignConfig.Join.DropInAtBreather and "
     "admittedMidRound[player] == true then true else nil",
     "RoundInProgress.dropIn is no longer Campaign's alone"),
    (MATCHMAKING, "local function findAnotherServer(player: Player) if findYielding[player] then return end "
     "if movingAdmitted[player] == nil then movingAdmitted[player] = admittedMidRound[player] == "
     "true end admittedMidRound[player] = nil findYielding[player] = true local ok, err = pcall(function() "
     "TeleportService:TeleportAsync(game.PlaceId, {player}) end) findYielding[player] = nil "
     "if ok then return end restoreAdmission(player)",
     "FIND ANOTHER SERVER no longer withdraws a mid-round admission before its teleport (a breather during it "
     "would drop the player in just before they vanish), or no longer hands it back when TeleportAsync throws"),
    (MATCHMAKING, "TeleportService.TeleportInitFailed, function(player: Player, result: any, message: any) "
     "if movingAdmitted[player] ~= nil then restoreAdmission(player) "
     "Remotes.Event.TeleportFailed:FireClient(player, {",
     "a FIND ANOTHER SERVER move that fails after TeleportAsync took it (TeleportInitFailed) no longer hands "
     "the admission back and tells the late card, which would go on promising a breather it cannot keep"),
    (MATCHMAKING, "local function restoreAdmission(player: Player) local was = movingAdmitted[player] "
     "movingAdmitted[player] = nil if was and roundIsRunning() then admittedMidRound[player] = true end end",
     "restoreAdmission no longer hands back exactly what FIND ANOTHER SERVER withdrew: a failed move would "
     "admit a player admit() refused (eliminated, or a Campaign leaver: a fresh body and their lives back), "
     "keep the admission it withdrew, or leave the move marked after answering it"),
    (MATCHMAKING, "}) end if not teleporting[player] then return end teleporting[player] = nil",
     "the late-failure branch returns before requestMode's own teleport is answered, so a failure while both "
     "are out would leave `teleporting` set and refuse every later mode pick in silence"),
    (MATCHMAKING, "if now - (teleportedAt[player] or 0) < 5 then if movingAdmitted[player] == nil then "
     "Remotes.Event.TeleportFailed:FireClient(player, {",
     "a FIND ANOTHER SERVER press inside the five-second throttle is dropped in silence again, leaving the "
     "late card on LOOKING"),
    (MATCHMAKING, "table.clear(admittedMidRound) table.clear(movingAdmitted)",
     "a round starting no longer forgets FIND ANOTHER SERVER's withdrawn admissions, so a late failure could "
     "hand one into the next round"),
    (MATCHMAKING, "function MatchmakingService:isAdmitted(player: Player): boolean return "
     "admittedMidRound[player] == true end",
     "isAdmitted no longer reads the admissions alone"),
    # A teleported arrival is admitted once its client has booted, never at PlayerAdded.
    (MATCHMAKING, "if roundIsRunning() and isJoinableHere(mode) then if booted[player] then admit(player, mode) "
     "else arriving[player] = mode end end",
     "seedFromJoinData admits a teleported arrival before its client has booted again (a Campaign breather "
     "would spawn a body standing still on a loading screen into the next wave), or no longer remembers it"),
    (MATCHMAKING, "booted[player] = true local mode = arriving[player] if mode == nil then return end "
     "arriving[player] = nil if roundIsRunning() and isJoinableHere(mode) then admit(player, mode) end end",
     "onClientBooted no longer lets a remembered arrival in only once, and only into a round still running "
     "that still takes that mode"),
    (MATCHMAKING, "table.clear(admittedMidRound) table.clear(movingAdmitted) table.clear(arriving)",
     "a round starting no longer forgets the arrivals still loading: it spawns them with everybody, and their "
     "boot would then make them watchers of it"),
    (MATCHMAKING, "admittedMidRound[player] = nil movingAdmitted[player] = nil arriving[player] = nil "
     "booted[player] = nil requestAdvertise()",
     "PlayerRemoving no longer forgets an arrival still loading, or whose client booted"),
    (BOOTSTRAP, 'local matchmaking = matchmakingService() if matchmaking and typeof(matchmaking.onClientBooted) == '
     '"function" then local ok, err = protect(matchmaking.onClientBooted, matchmaking, player)',
     "RequestInitialState no longer tells matchmaking that a client has booted, so a teleported arrival "
     "would never be let into the round it came for"),
    # The vote: Campaign's pool only on a Campaign vote, and a reopen only across Campaign.
    (MAP_VOTE, "options = MapConfig.idsForMode(voteMode, available)",
     "the vote's options no longer come from the mode's own pool"),
    (MAP_VOTE, "if settled and upcoming ~= voteMode and (upcoming == CAMPAIGN or voteMode == CAMPAIGN) then",
     "the idle vote can now reopen (throwing away votes) on a flip that does not involve Campaign"),
    (MAP_CONFIG, "if mode ~= MapConfig.CampaignMode then return true end",
     "MapConfig.allowsMode no longer allows every map to every mode but Campaign"),
    # The spectate card: the late card goes with a body, and its promise fits the mode.
    (SPECTATE, "if not WATCHING_STATES[Attributes.get(player, PA.State, STATE.Spectating)] then if state.late "
     "then state.late = false state.lateWave = 0 state.dropIn = false if leaveButton then "
     "leaveButton.Visible = false end end setWatching(false) return end",
     "the spectate card no longer drops the late card when the player has a body again (a Campaign drop-in "
     "who dies later would be offered FIND ANOTHER SERVER)"),
    (SPECTATE, "local joinsAtBreather = state.dropIn and Attributes.get(Workspace, GA.CampaignPowered, false) "
     '~= true local campaign = Attributes.get(Workspace, GA.Mode, "") == CampaignConfig.Mode '
     "local hint = if state.late and joinsAtBreather then CampaignConfig.Copy.DropInHint elseif "
     'state.late and campaign then "PICK A MODE AGAIN WHEN THE ROUND ENDS" elseif '
     'state.late then "YOU ARE IN THE NEXT ROUND" elseif target then hintText() else ""',
     "the late card's promise is no longer Classic's unless the server said dropIn, or it still promises a "
     "breather once the finale (which has none) has started, or it promises a Campaign watcher the next "
     "round (a Campaign round's whole team goes back to the main menu after its poster)"),
    (SPECTATE, "for _, key in { GA.WaveIndex, GA.CampaignWave, GA.CampaignPowered } do "
     "trove:connect(Workspace:GetAttributeChangedSignal(key), function() if state.late and state.watching then "
     "redraw() end end) end",
     "the late card no longer redraws when the finale starts: POWER ON publishes FL_CampaignPowered after "
     "beginCampaignFinale's wave, so the card would go on promising a breather until the next wave"),
    (SPECTATE, "state.dropIn = payload.dropIn == true",
     "the spectate card no longer reads RoundInProgress.dropIn strictly"),
    (SPECTATE, 'local live = if Attributes.get(Workspace, GA.Mode, "") == CampaignConfig.Mode then '
     "Attributes.get(Workspace, GA.CampaignWave, 0) else 0 if live <= 0 then live = "
     "Attributes.get(Workspace, GA.WaveIndex, 0) end",
     "the late card's WAVE line reads FL_CampaignWave outside a Campaign round (a count left over from one "
     "would replace Classic's and Versus's wave), or no longer falls back to FL_WaveIndex"),
    # The solo pause: never during Campaign's escape, whichever service says so.
    (PAUSE, 'local round = Registry.find("RoundService") if round == nil or not round:isRunning() then return false '
     'end if typeof(round.isCampaignCutscene) == "function" then local ok, holding = '
     "pcall(round.isCampaignCutscene, round) if ok and holding == true then return false end end return true end",
     "the solo pause no longer refuses outside a running round (Classic's rule, which the Campaign refusal "
     "was written into) or while RoundService holds the round for Campaign's escape cutscene"),
)


def guard_checks():
    cache = {}
    for path, snippet, what in GUARDS:
        if path not in cache:
            cache[path] = tight(read(path))
        check(tight(snippet) in cache[path], f"{'/'.join(path)}: {what}")


def main():
    try:
        menu_checks()
        guard_checks()
    except (OSError, KeyError, ValueError, IndexError, TypeError, SyntaxError, NameError) as err:
        problems.append(f"could not read what this checks: {type(err).__name__}: {err}")
    if problems:
        print("campaign lobby: FAILED", file=sys.stderr)
        for problem in problems:
            print(f"  - {problem}", file=sys.stderr)
        return 1
    print(
        "campaign lobby: the two-entry menu is unchanged at every height; three entries fit, stay apart and "
        f"are thumb-sized; {len(GUARDS)} menu, vote, matchmaking, arrival, spectate and pause guards hold"
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
