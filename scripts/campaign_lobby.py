#!/usr/bin/env python3
"""
campaign_lobby: Campaign's menu, map vote, matchmaking and join guards, and the
main menu's own layout held to a model of every screen.

    python3 -I scripts/campaign_lobby.py

Campaign is a third mode, on the menu since alpha52 (CampaignConfig.Enabled
off hides it again). What it added to the menu, the map vote, matchmaking,
the spectate card and the solo pause has to leave Classic and Versus exactly as
they were, and this holds the lines that make it so. It also holds the page the
third mode made hard: the mode cards, side by side beside tonight's poster, on
anything from a phone to a 4K monitor.

1. The menu. A model of MainMenuController.layoutColumns and of
   MenuTonight:layout, which places the NOW SHOWING sheet. Every number and
   every statement it uses is read out of the Luau. The ones that decide the
   most, and the ones that put the answers on the screen, are held word for
   word (PINS), so a change to one has to be made here too, by somebody who
   has read what it does to every screen; the rest are found by name and
   evaluated as they stand. Swept over reference heights 480 to 1600 in half
   steps, at 4:3 to 21:9, with two modes and with three:

     A. every card starts under the heading row, ends one gap above the nav
        row (so clear of the row's rule), and is a thumb across both ways;
     B. the cards stand apart, end inside their share of the screen, and never
        meet the sheet;
     C. thumbs: MENU.ENTRY_TAP_MIN is 42 real pixels or more at
        UITheme.Scale.Min, a phone's heading row is at least that tall, and at
        640x360 every card and heading button is 42 real pixels on its short
        side; and the extra height a tablet's heading buttons are pressed at
        stays inside the gaps over and under the row;
     D. PLAY: its word stands inside its frame and over its strapline, which
        ends inside the frame too; the subtitle line clears it wherever it
        shows; and it ends left of the sheet;
     E. the sheet's fixed rows and the countdown under them fit its height, and
        LAST TEN's tape, hung under the digits, ends above their caption;
     F. the heading row fits, in one of its four tiers, at every width.

2. The guards, as text with comments stripped and whitespace and stylua's
   wrapping folded (see GUARDS): each Campaign branch with the condition in
   front of it, so dropping or flipping one fails here rather than in Studio.
   RoundService's own guards are campaign_ladder.py's. Joining a running round
   works alike in Classic and Campaign, so those lines are held for both.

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
MENU_TONIGHT = ("src", "client", "UI", "MenuTonight.lua")
UI_THEME = ("src", "shared", "Config", "UITheme.lua")
PLAY = ("src", "client", "UI", "PlayController.lua")
SPECTATE = ("src", "client", "UI", "SpectateController.lua")
MATCHMAKING = ("src", "server", "Round", "MatchmakingService.lua")
BOOTSTRAP = ("src", "server", "init.server.lua")
MAP_VOTE = ("src", "server", "Round", "MapVoteService.lua")
PAUSE = ("src", "server", "Round", "PauseService.lua")
ESCAPE = ("src", "server", "Round", "Campaign", "Cutscene.lua")
FILM = ("src", "client", "Effects", "CutsceneController.lua")
DEATH = ("src", "client", "UI", "DeathNotice.lua")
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


# ── 1. the menu ─────────────────────────────────────────────────────────────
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
    (stylua wraps a long `local row = ...` over several, and may put the last
    bracket back at `indent`), or None."""
    lines = body.split("\n")
    for index, line in enumerate(lines):
        if line.startswith(indent + head):
            parts = [line[len(indent) + len(head) :]]
            for following in lines[index + 1 :]:
                if not following.strip():
                    continue  # a comment's line, blanked by code_of(keep_lines=True)
                opened = sum(part.count(c) for part in parts for c in "([{")
                closed = sum(part.count(c) for part in parts for c in ")]}")
                deeper = following.startswith(indent + "\t") and not following.strip().startswith("--")
                if deeper or opened > closed:
                    parts.append(following.strip())
                else:
                    break
            return " ".join(" ".join(parts).split())
    return None


def grab(body, pattern):
    match = re.search(pattern, body, re.S)
    return " ".join(match.group(1).split()) if match else None


def inline_ifs(expr):
    """Luau's `if a then b elseif c then d else e`, wherever it stands in an
    expression, as Python's `((b) if (a) else (...))`. The last `if` first: nothing
    is nested in that one, and turning it round leaves one fewer."""
    while True:
        starts = [match.start() for match in re.finditer(r"\bif\b", expr)]
        if not starts:
            return expr.replace("\x01", "if").replace("\x02", "else")
        start, depth, cuts, end = starts[-1], 0, [], len(expr)
        for match in re.finditer(r"\b(?:then|elseif|else)\b|[(\[{]|[)\]},]", expr[start:]):
            token = match.group(0)
            if token in "([{":
                depth += 1
            elif depth == 0 and token in ")]},":
                end = start + match.start()
                break
            elif token in ")]}":
                depth -= 1
            elif depth == 0 and token != "," and len(cuts) < 2:
                cuts.append((start + match.start(), token))
        (then_at, _), (else_at, word) = cuts
        otherwise = expr[else_at + (len("else") if word == "elseif" else len(word)) : end]
        expr = "%s((%s) \x01 (%s) \x02 (%s))%s" % (
            expr[:start],
            expr[then_at + len("then") : else_at].strip(),
            expr[start + len("if") : then_at].strip(),
            otherwise.strip(),
            expr[end:],
        )


def to_py(expr):
    expr = re.sub(r"\bUITheme\.Cinema\.(\w+)", r"CINEMA['\1']", expr)
    expr = re.sub(r"\b(MENU|LAYOUT|TEXT|SHEET|TEN)\.(\w+)", r"\1['\2']", expr)
    expr = expr.replace("inset.top", "inset_top")
    expr = expr.replace("math.clamp(", "clamp(").replace("math.max(", "max(").replace("math.min(", "min(")
    expr = expr.replace("math.ceil(", "ceil(")
    return inline_ifs(expr.replace("~=", "!="))


def clamp(value, low, high):
    return min(max(value, low), high)


def ceil(value):
    return int(-(-value // 1))


def frange(low, high, step):
    value = low
    while value <= high + 1e-9:
        yield round(value, 4)
        value += step


# The statements the menu's shape hangs on, word for word: a change to one of these
# is a change to this file as well. The last few of each function put what it worked
# out on the screen: without them the model would go on passing a menu drawn
# somewhere else.
PINS = (
    (MAIN_MENU, "local function layoutColumns(", (
        "local backHeight = if compact then MENU.BACK_HEIGHT_COMPACT else MENU.BACK_HEIGHT",
        "local headingTop = if compact then math.max(top, inset.top + 4) else bandTop",
        "local rowTop = headingTop + backHeight + MENU.HEADING_GAP",
        "local rowBottom = navTop - LAYOUT.ElementGap",
        "local cardGap = if compact then MENU.ROW_GAP_COMPACT * referenceWidth else MENU.ROW_GAP",
        "local slim = (MENU.ROW_WIDTH * referenceWidth) / count - MENU.ROW_GAP < MENU.CARD_LEAST_WIDTH",
        "local across = if count > 3 and slim then 2 else count",
        "local down = math.ceil(count / across)",
        "local cardWidth = math.min((MENU.ROW_WIDTH * referenceWidth - (across - 1) * cardGap) / across, "
        "MENU.CARD_MAX_WIDTH)",
        "local cardHeight = math.min((rowBottom - rowTop - (down - 1) * rowGap) / down, MENU.CARD_MAX_HEIGHT)",
        "rowTop + (index - 1) // across * (cardHeight + rowGap)",
        "playButton.Position = UDim2.new(MENU.COLUMN_X + playWidth * 0.5, 0, 0, playTop + playHeight * 0.5)",
        "playButton.Size = UDim2.new(playWidth, 0, 0, playHeight)",
        "entry.button.Size = UDim2.fromOffset(cardWidth, cardHeight)",
        "heading.row.Position = UDim2.fromOffset(MENU.COLUMN_X * referenceWidth, headingTop)",
        "heading.row.Size = UDim2.fromOffset(rowWidth, backHeight)",
    )),
    (MENU_TONIGHT, "function MenuTonight:layout(", (
        "local width = if compact then SHEET.WidthCompact * referenceWidth else math.min(math.clamp(SHEET.Width * "
        "referenceWidth, SHEET.WidthMin, SHEET.WidthMax), SHEET.WidthCap * referenceWidth)",
        "local top = topBar + (if compact then SHEET.GapCompact else SHEET.Gap)",
        "local height = navTop - SHEET.BottomGap - top",
        "local capped = not compact and height > SHEET.HeightCap * width",
        "local pad = if compact then SHEET.PadCompact else SHEET.Pad",
        "local stillHeight = math.min((width - 2 * pad) / SHEET.StillAspect, if compact then SHEET.StillMaxCompact "
        "else SHEET.StillMaxFrac * math.min(height, SHEET.HeightCap * width))",
        "local short = compact or math.min(height, SHEET.HeightCap * width) < SHEET.ShortBelow",
        "parts.panel.Position = UDim2.fromOffset(right, top + (height - tall) / 2)",
        "parts.panel.Size = UDim2.fromOffset(width, tall)",
        "labels.number.Position = UDim2.fromOffset(width - pad, middle)",
        "putLine(labels.caption, width - pad, foot - captionRow, inner, captionRow)",
    )),
)

# The rest of what the model needs, read by name and evaluated as it stands, in the
# order the function works it out.
MENU_READS = (
    "compact", "titleLine", "top", "topBar", "titleBottom", "navTop", "bandTop", "room", "playHeight", "playTop",
    "backHeight", "headingTop", "rowTop", "rowBottom", "cardGap", "slim", "across", "down",
    "cardWidth", "rowGap", "cardHeight", "rowWidth", "wide", "least", "all", "listed", "narrow", "full", "tiny", "offered",
)
SHEET_READS = (
    "width", "top", "height", "capped", "pad", "stillHeight", "short", "right", "tall", "gap", "headerRow", "y",
    "captionRow", "numberRow", "foot", "numberTop", "messageTop", "middle", "numberSize",
)
# Roblox's own top bar, and the project's tap size: the two numbers no file here owns, in real px.
TOP_BAR = 58
TAP = 42
# How far over and under the middle of a line of Oswald its capitals reach, as a share of TextSize,
# measured from the font.
CAPS_OVER, CAPS_UNDER = 0.242, 0.305


def compiled(body, names, where):
    """(name, code) for each `local name = ...` at the top level of a function."""
    out = []
    for name in names:
        rule = statement(body, f"local {name} =")
        if check(rule, f"{where}: cannot find `local {name} = ...`, which the menu's model is worked out from"):
            out.append((name, compile(to_py(rule), f"{where}: {name}", "eval")))
    return out if len(out) == len(names) else None


def menu_checks():
    MENU = table_numbers(read(MENU_LAYOUT), "local MainMenuLayout = table.freeze(")
    theme = read(UI_THEME)
    TEXT = table_numbers(theme, "UITheme.TextSize = table.freeze(")
    LAYOUT = table_numbers(theme, "UITheme.Layout = table.freeze(")
    CINEMA = table_numbers(theme, "UITheme.Cinema = table.freeze(")
    SHEET = table_numbers(theme, "UITheme.Tonight = table.freeze(")
    SCALE = table_numbers(theme, "UITheme.Scale = table.freeze(")
    TEN = table_numbers(theme, "UITheme.LastTen = table.freeze(")

    held = True
    for path, head, pins in PINS:
        body = tight(function_body(read(path), head))
        for pin in pins:
            held = check(tight(pin) in body, f"{path[-1]}: `{pin}` is not there word for word. The menu's model is "
                         "built on it: put it back, or change the pin here and see what the sweep says") and held
    if not held:
        return

    # Comments blanked first: a trailing note on a line, or a note between a wrapped
    # statement's lines, must neither break the model nor cut a statement short.
    source = read(MAIN_MENU)
    columns = code_of(function_body(source, PINS[0][1]), keep_lines=True)
    poster = code_of(function_body(read(MENU_TONIGHT), PINS[1][1]), keep_lines=True)
    menu_code = compiled(columns, MENU_READS, "MainMenuController.layoutColumns")
    sheet_code = compiled(poster, SHEET_READS, "MenuTonight:layout")
    folded, sheet_folded = tight(columns), tight(poster)
    # The few that are not a `local` of their own.
    single = {
        "a card's x": grab(folded, r"entry\.button\.Position = UDim2\.fromOffset\((.*?), rowTop \+ "),
        "PLAY's width": grab(folded, r"local playWidth = (if .*?) playButton\.Position"),
        "the name's row": grab(sheet_folded, r"local nameRow = (if .*?) local size"),
        "the room the optional rows get": grab(sheet_folded, r"local free = (.*?) local function claim"),
        "the foot of LAST TEN's tape": grab(sheet_folded, r"state\.tapeUnder = (.*?) state\.tapeOver"),
        "DIGIT_FOOT": grab(read(MENU_TONIGHT), r"\nlocal DIGIT_FOOT = (.*?)\n"),
        "TAPE_GAP": grab(read(MENU_TONIGHT), r"\nlocal TAPE_GAP = (.*?)\n"),
        "the subtitle's top": grab(folded, r'"placeSubtitle", MENU\.COLUMN_X \* referenceWidth, (.*?), sheetLeft'),
        "when the subtitle shows": grab(folded, r", 24, (not compact and .*?)\) if state\.reveal"),
        "TITLE_LINE": grab(source, r"\nlocal TITLE_LINE = (.*?)\n"),
        "TITLE_LINE_COMPACT": grab(source, r"\nlocal TITLE_LINE_COMPACT = (.*?)\n"),
    }
    missing = [name for name, rule in single.items() if not rule]
    for line in ("y += stillHeight + gap", "y += nameRow + gap"):
        if line not in sheet_folded:
            missing.append(f"`{line}`")
    if not check(not missing, f"the menu's model cannot find {', '.join(missing)}") or not menu_code or not sheet_code:
        return
    single = {name: compile(to_py(rule), name, "eval") for name, rule in single.items()}
    tables = dict(MENU=MENU, TEXT=TEXT, LAYOUT=LAYOUT, CINEMA=CINEMA, SHEET=SHEET, TEN=TEN, clamp=clamp, ceil=ceil)
    lines = {name: eval(single[name], dict(tables))
             for name in ("TITLE_LINE", "TITLE_LINE_COMPACT", "DIGIT_FOOT", "TAPE_GAP")}

    def lay(R, W, count, alone=True):
        """The menu at R reference px tall and W wide, with `count` modes: layoutColumns' names,
        and the sheet's under "sheet". `alone` is nobody in the player's party, who has QUICK MATCH too."""
        # The factor is the real height over ReferenceHeight between its two ends, so every screen
        # between them is ReferenceHeight tall; the smaller factor is the taller bar.
        factor = SCALE["Min"] if R <= SCALE["ReferenceHeight"] else SCALE["Max"]
        env = dict(tables, **lines, referenceHeight=R, referenceWidth=W, count=count, alone=alone, inset_top=TOP_BAR / factor)
        for name, code in menu_code:
            env[name] = eval(code, env)
        env["playWidth"] = eval(single["PLAY's width"], env)
        env["cards"] = [eval(single["a card's x"], dict(env, index=index)) for index in range(1, count + 1)]
        sheet = dict(tables, **lines, referenceWidth=W, topBar=env["topBar"], navTop=env["navTop"],
                     compact=env["compact"])
        for name, code in sheet_code:
            sheet[name] = eval(code, sheet)
        sheet["nameRow"] = eval(single["the name's row"], sheet)
        sheet["y"] += sheet["stillHeight"] + sheet["gap"] + sheet["nameRow"] + sheet["gap"]
        sheet["free"] = eval(single["the room the optional rows get"], sheet)
        sheet["tape"] = eval(single["the foot of LAST TEN's tape"], sheet)
        sheet["left"] = sheet["right"] - sheet["width"]
        env["sheet"] = sheet
        return env

    def back_width(g):
        return MENU["BACK_WIDTH_TINY" if g["tiny"] else "BACK_WIDTH"]

    aspects = {"4:3": 4 / 3, "3:2": 1.5, "16:10": 1.6, "16:9": 16 / 9, "19.5:9": 19.5 / 9, "21:9": 21 / 9}
    found = {}
    for shape, aspect in aspects.items():
        for R in frange(480, 1600, 0.5):
            W = R * aspect
            for count, alone in ((2, True), (3, True), (4, True), (4, False)):
                g = lay(R, W, count, alone)
                sheet, cards, faults = g["sheet"], g["cards"], []
                last = max(cards) + g["cardWidth"]
                # A. the cards in their band
                if g["rowTop"] < g["headingTop"] + g["backHeight"] - 1e-6:
                    faults.append("the cards start inside the heading row")
                if g["rowTop"] + g["down"] * g["cardHeight"] + (g["down"] - 1) * g["rowGap"] > g["navTop"] - LAYOUT["ElementGap"] + 1e-6:
                    faults.append("the cards run into the nav row")
                if min(g["cardWidth"], g["cardHeight"]) < MENU["ENTRY_TAP_MIN"] - 1e-6:
                    faults.append("a card is under MENU.ENTRY_TAP_MIN on its short side")
                # B. apart, in their share, and clear of the sheet
                if any(after - before <= g["cardWidth"] for before, after in zip(cards, cards[1 : g["across"]])):
                    faults.append("two cards touch")
                if last > (MENU["COLUMN_X"] + MENU["ROW_WIDTH"]) * W + 1e-6:
                    faults.append("the cards run past their share of the width")
                if last >= sheet["left"] - 1e-6:
                    faults.append("the cards meet the sheet")
                # D. PLAY, and the subtitle line under it
                if (MENU["COLUMN_X"] + g["playWidth"]) * W >= sheet["left"] - 1e-6:
                    faults.append("PLAY meets the sheet")
                if eval(single["when the subtitle shows"], g) and (
                    eval(single["the subtitle's top"], g) < g["playTop"] + g["playHeight"]
                ):
                    faults.append("the subtitle line runs into PLAY")
                # E. the sheet's fixed rows
                if sheet["free"] < -1e-6:
                    faults.append("the sheet's fixed rows run into its countdown")
                if sheet["tape"] > sheet["foot"] - sheet["captionRow"] + 1e-6:
                    faults.append("LAST TEN's tape runs into the countdown's caption")
                # F. the heading row
                if not g["offered"]:
                    faults.append("the heading row has no room for its buttons in any tier")
                elif back_width(g) + (g["wide"] if g["full"] else g["narrow"]) >= g["rowWidth"]:
                    faults.append("the heading row's buttons run into BACK")
                for fault in faults:
                    low, high = found.get((shape, count, fault), (R, R))
                    found[(shape, count, fault)] = (min(low, R), max(high, R))
    for (shape, count, fault), (low, high) in sorted(found.items()):
        problems.append(f"the menu at {shape} with {count} modes: {fault} at reference heights {low:.1f} to {high:.1f}")

    # C. Thumbs. The floor first: every other number here is reference px, and it is what makes them real.
    floor = SCALE["Min"]
    check(MENU["ENTRY_TAP_MIN"] * floor >= TAP - 1e-6,
          f"MENU.ENTRY_TAP_MIN is {MENU['ENTRY_TAP_MIN'] * floor:.1f} real px at UITheme.Scale.Min ({floor:g}), under "
          f"the project's {TAP}: the menu's buttons would be too small to tap")
    check(MENU["BACK_HEIGHT_COMPACT"] >= MENU["ENTRY_TAP_MIN"],
          f"MENU.BACK_HEIGHT_COMPACT is {MENU['BACK_HEIGHT_COMPACT']:g}, under MENU.ENTRY_TAP_MIN: a phone's heading "
          "row would be too small to tap")
    for count in (2, 3, 4):
        g = lay(360 / floor, 640 / floor, count)
        suffix = "" if g["full"] else "_SHORT"
        sizes = {"a mode card": min(g["cardWidth"], g["cardHeight"]), "BACK": min(back_width(g), g["backHeight"])}
        for name in ("QUICK", "PARTY", "JOIN", "SERVERS"):
            sizes[name] = min(MENU[f"{name}_WIDTH{suffix}"], g["backHeight"])
        for name, size in sizes.items():
            check(size * floor >= TAP - 1e-6, f"at 640x360 with {count} modes {name} is {size * floor:.1f} real px on "
                  f"its short side ({TAP} is the project's tap size)")
    # A tablet's heading buttons are drawn BACK_HEIGHT tall and pressed at ENTRY_TAP_MIN.
    spill = (MENU["ENTRY_TAP_MIN"] - MENU["BACK_HEIGHT"]) / 2
    check(spill < min(MENU["HEADING_GAP"], LAYOUT["ScreenMargin"]),
          f"a tablet's heading buttons are pressed {spill:g} px past the row above and below, which reaches the "
          "cards or the title's rule")

    # D. PLAY's own rows (the statements are among the guards below).
    strapline = LAYOUT["PanelPadding"] + TEXT["Title"] + 8
    ends = strapline + TEXT["Body"] + 4
    check(ends <= MENU["PLAY_HEIGHT"],
          f"PLAY's strapline ends {ends:g} px down a button MENU.PLAY_HEIGHT ({MENU['PLAY_HEIGHT']:g}) tall: it "
          "hangs out of the frame")
    for size, tall, limit, what in (
        ("PLAY_TEXT", "PLAY_HEIGHT", strapline, "its strapline"),
        ("PLAY_TEXT_COMPACT", "PLAY_HEIGHT_COMPACT", MENU["PLAY_HEIGHT_COMPACT"], "the foot of its frame"),
    ):
        middle = MENU["PLAY_WORD_AT"] * MENU[tall] + LAYOUT["PanelPadding"]
        head, foot = middle - CAPS_OVER * MENU[size], middle + CAPS_UNDER * MENU[size]
        check(head > 0 and foot < limit,
              f"PLAY's word at MENU.{size} ({MENU[size]:g}) stands from {head:.0f} to {foot:.0f} px down its button, "
              f"past the top of its frame or {what} ({limit:g})")


# ── 2. the guards ───────────────────────────────────────────────────────────
# (the file, the text, what is lost without it), and how many times it has to be there where
# once is not enough.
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
    # The menu's one countdown, and the statements its model leans on without evaluating.
    (MAIN_MENU, "LobbyClock.follow( state.open or state.teleporting or (state.results and state.reveal:isCompact()), "
     "state.voteOpen )",
     "the menu no longer calls LobbyClock.follow twice: from refreshVisibility, as the poster, the vote or HOLD ON "
     "comes and goes, and from its poll, which is all that notices a panel open over them. One countdown on screen "
     "takes both, and HOLD ON has none of this server's", 2),
    (MENU_TONIGHT, "local ours = not LobbyClock.isShown() if parts.clock.Visible ~= ours then "
     "parts.clock.Visible = ours end",
     "the NOW SHOWING sheet no longer puts its countdown away while the lobby clock's chip is up: the two "
     "would show together under a panel, whose scrim hides neither"),
    (MAIN_MENU, 'callController("PlayController", "close") for _, entry in navEntries do '
     'callController(entry.controller, "close") end end',
     "the menu closing for a round leaves the panels it opens up, over a player who has just been spawned"),
    # Where the model (A) puts the nav row's rule: PanelPadding above the row, nav_top + PanelPadding.
    (MAIN_MENU, 'local rule = Widgets.rule(row, "Rule", COLOR.Border) '
     "rule.Position = UDim2.fromOffset(0, -LAYOUT.PanelPadding)",
     "the nav row's rule no longer hangs PanelPadding above the row, under where the card model checks that "
     "every mode card ends: move the model's floor with it"),
    (MAIN_MENU, "label.AnchorPoint = Vector2.new(0, 0.5) label.Position = UDim2.new(0, MENU.ENTRY_TEXT_INSET, "
     "MENU.PLAY_WORD_AT, LAYOUT.PanelPadding)",
     "PLAY's word no longer hangs by its middle from MENU.PLAY_WORD_AT, which is where the menu's model (D) has it"),
    (MAIN_MENU, "label.TextSize = if compact then MENU.PLAY_TEXT_COMPACT else MENU.PLAY_TEXT",
     "PLAY's word is no longer MENU.PLAY_TEXT, or PLAY_TEXT_COMPACT on a phone, the sizes the menu's model (D) fits"),
    (MAIN_MENU, "playLine.Position = UDim2.fromOffset(MENU.ENTRY_TEXT_INSET + 2, LAYOUT.PanelPadding + TEXT.Title + 8)",
     "PLAY's strapline no longer starts 8 under the room kept for the word, which is where the menu's model (D) "
     "measures it from"),
    (MAIN_MENU, "playLine.Size = UDim2.new(1, -MENU.ENTRY_TEXT_INSET * 2 - 2, 0, TEXT.Body + 4)",
     "PLAY's strapline is no longer TEXT.Body + 4 tall, which is what the menu's model (D) allows it"),
    (MAIN_MENU, "local pressHeight = if UserInputService.TouchEnabled then math.max(backHeight, MENU.ENTRY_TAP_MIN) "
     "else backHeight",
     "a tablet's heading buttons are no longer pressed at a thumb's height: they are drawn 40 tall"),
    (PLAY, "if CampaignConfig.Enabled then table.insert(ids, MODES.Campaign) end",
     "the play panel's Campaign button is no longer behind CampaignConfig.Enabled"),
    # Matchmaking: refused while off, Campaign's own rules only for Campaign.
    (MATCHMAKING, "local mode = MODES[value] if mode == MODES.Campaign and not CampaignConfig.Enabled then "
     "return nil end return mode",
     "matchmaking no longer refuses Campaign while CampaignConfig.Enabled is off"),
    (MATCHMAKING, "return if mode == MODES.Versus then GameModeConfig.Versus elseif mode == MODES.Campaign then "
     "GameModeConfig.Campaign elseif mode == EVERYMAN then GameModeConfig.EveryMan else GameModeConfig.Classic",
     "modeConfig no longer gives Versus and Classic their own headcounts"),
    # Two doors: what this server advertises to others, and what it offers a player who is already in it.
    (MATCHMAKING, "if running == MODES.Campaign then local state = "
     'Workspace:GetAttribute(Attributes.Game.CampaignState) local open = state == nil or state == "" or '
     'state == "Prep" or state == "Towers" return not CampaignConfig.Join.UntilFinale or open end',
     "a Campaign round no longer stops taking strangers from other servers once every tower has been lit, or "
     "its rule has reached another mode"),
    (MATCHMAKING, "if running == MODES.Versus then return roundWaveIndex() <= MM.JoinInProgressUntilWave end "
     "if running == EVERYMAN then return roundWaveIndex() <= 1 end return roundWaveIndex() < GameModeConfig.getWaveCount() end",
     "strangers are sent into Versus past its early waves, or into Classic's last wave, which has no breather "
     "after it for them to join at"),
    (MATCHMAKING, 'if roundMode() == MODES.Versus or not service or typeof(service.hasWayIn) ~= "function" then '
     "return acceptsJoinInProgress() end local ok, way = pcall(service.hasWayIn, service) return ok and "
     "way == true end",
     "a player in this server is held to the door strangers meet again, so a friend who arrives with every "
     "tower lit cannot join the team"),
    (MATCHMAKING, "if isJoinableHere(mode) or belongsHere(player, mode) then admit(player, mode) return true end",
     "requestMode looks for another server for somebody who could watch the round running here, which sends "
     "one of two friends to a server full of strangers"),
    (MATCHMAKING, "if state == Enums.RoundState.InProgress then if mode == MODES.Versus then "
     'return typeof(entry.waveIndex) == "number" and entry.waveIndex <= MM.JoinInProgressUntilWave end '
     'if mode == EVERYMAN then return typeof(entry.waveIndex) == "number" and entry.waveIndex <= 1 end '
     "return true end",
     "the server browser no longer keeps the wave rule for Versus entries, or keeps it for the others (their "
     "servers take an entry down as their own door shuts)"),
    (MATCHMAKING, "if running and roundMode() == MODES.Campaign then",
     "the browser's re-advertise on a Campaign state change is no longer Campaign's alone"),
    (MATCHMAKING, "player:SetAttribute(Attributes.Player.LeftMatch, false) admittedMidRound[player] = nil "
     "movingAdmitted[player] = nil",
     "requestMode no longer decides a mid-round admission again when it clears LeftMatch, or leaves FIND "
     "ANOTHER SERVER's withdrawn admission for a late failure to hand back over what this ask decided"),
    (MATCHMAKING, 'local answer = "watch" local service = round() if service and typeof(service.letIn) == '
     '"function" then local ok, said = pcall(service.letIn, service, player) if ok then answer = said else',
     "admit() no longer asks RoundService what becomes of a player it lets into a running round (letIn is what "
     "knows who left it and who is out of lives: a body for either is full health and their lives back for a "
     "trip to the menu)"),
    (MATCHMAKING, 'local waiting = answer == "breather" or answer == "wave" admittedMidRound[player] = if waiting '
     "then true else nil",
     "admit() marks somebody for a drop-in that RoundService did not promise them"),
    (MATCHMAKING, "dropIn = if waiting then true else nil",
     "RoundInProgress.dropIn is no longer whether this player joins the team in the round that is running"),
    (MATCHMAKING, "local function findAnotherServer(player: Player) if findYielding[player] then return end "
     "if movingAdmitted[player] == nil then movingAdmitted[player] = admittedMidRound[player] == "
     "true end admittedMidRound[player] = nil findYielding[player] = true local ok, err = pcall(function() "
     "TeleportService:TeleportAsync(game.PlaceId, {player}) end) findYielding[player] = nil "
     "if ok then local mark: any = {} findMark[player] = mark task.delay(MOVE_LOST, function() "
     "if player.Parent and findMark[player] == mark and movingAdmitted[player] ~= nil then restoreAdmission(player)",
     "FIND ANOTHER SERVER no longer withdraws a mid-round admission before its teleport (a breather during it "
     "would drop the player in just before they vanish), or no longer hands it back when nothing comes of the move"),
    (MATCHMAKING, 'end end) return end restoreAdmission(player) warnOnce("teleport", "TeleportAsync threw for a joiner: "',
     "FIND ANOTHER SERVER no longer hands a withdrawn admission back when TeleportAsync throws"),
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
    (MATCHMAKING, "if mode == EVERYMAN or (roundIsRunning() and isJoinableHere(mode)) then arriving[player] = mode "
     "if booted[player] then self:onClientBooted(player) end end",
     "seedFromJoinData admits a teleported arrival before its client has booted again (a Campaign breather "
     "would spawn a body standing still on a loading screen into the next wave), or no longer remembers it"),
    # A party's own server: START speaks for its first round alone, and nobody in it is sent to strangers.
    (MATCHMAKING, "local late = IS_PRIVATE and begunHere if mode and late then local service = round() mode = if "
     "service and service:isComingBack(player) then nil else roundMode() end if mode and desired[player] == nil "
     "then if not late then desired[player] = mode pickedFresh[player] = true refreshClaim() end",
     "a friend who comes by the party's code in a later round votes again for the mode START was pressed for: "
     "left in the menu beside a round in another mode, or starting the old one by himself"),
    (MATCHMAKING, "table.clear(pickedFresh) begunHere = true",
     "a round starting no longer ends the time in which the party's code picks a mode for whoever comes by it"),
    (MATCHMAKING, "local together = IS_PRIVATE or (lobbies ~= nil and lobbies:hasCompany(player)) local "
     "candidates = if together then {} else browse(mode)",
     "a player who is here with friends is sent to a stranger's server for picking a mode this one is not on"),
    (MATCHMAKING, "booted[player] = true local mode = arriving[player] if mode ~= nil then arriving[player] = nil "
     "if roundIsRunning() and isJoinableHere(mode) then admit(player, mode) elseif mode == EVERYMAN and not "
     "roundIsRunning() and othersAsking(player) > 0 then admit(player, mode)",
     "onClientBooted no longer lets a remembered arrival in only once, and only into a round still running "
     "that still takes that mode"),
    (MATCHMAKING, "local ok, back = pcall(service.isComingBack, service, player) if ok and back == true then "
     "pickedFresh[player] = true admit(player, roundMode()) end end",
     "onClientBooted no longer puts somebody whose connection dropped back into the round they were playing"),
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
    (SPECTATE, 'local fighting = Attributes.get(Workspace, GA.WavePhase, "") == "Active" local endsAt = '
     "Attributes.get(Workspace, GA.WaveEndsAt, 0) local lastWave = fighting and endsAt >= "
     "Attributes.get(Workspace, GA.RoundEndsAt, 0) - 0.5 if state.dropIn and not lastWave and "
     "DeathNotice.othersStand(player) then if "
     'Attributes.get(Workspace, GA.CampaignPowered, false) == true then return "YOU JOIN AT THE NEXT WAVE" end',
     "the late card promises this round without the server's dropIn, or in its last wave, or with nobody left "
     "standing to get it to a breather, or promises a breather once the finale (which has none) has started"),
    (SPECTATE, 'local hint = if state.late then lateHint() elseif target then hintText() else ""',
     "the late card's second line is no longer lateHint's, or has reached somebody who is not late"),
    (SPECTATE, 'return if Attributes.get(Workspace, GA.Mode, "") == CampaignConfig.Mode then '
     '"PICK A MODE AGAIN WHEN THE ROUND ENDS" else "YOU ARE IN THE NEXT ROUND" end',
     "the late card, for somebody not joining this round, promises a Campaign watcher the next "
     "round (a Campaign round's whole team goes back to the main menu after its poster)"),
    (SPECTATE, "for _, key in { GA.WaveIndex, GA.WavePhase, GA.CampaignWave, GA.CampaignPowered } do "
     "trove:connect(Workspace:GetAttributeChangedSignal(key), function() if state.watching then "
     "redraw() end end) end",
     "the late card (and a dead survivor's) no longer redraws when the finale starts: POWER ON publishes FL_CampaignPowered after "
     "beginCampaignFinale's wave, so the card would go on promising a breather until the next wave; or not as a "
     "breather starts, and it would call that a wave in progress"),
    (SPECTATE, 'local between = Attributes.get(Workspace, GA.WavePhase, "") == "Breather" text = if '
     'Attributes.get(Workspace, GA.CampaignPowered, false) == true then "FINALE IN PROGRESS" elseif Rivals.isOn() then "ROUND IN PROGRESS" elseif wave <= 0 then '
     '"ROUND IN PROGRESS" else string.format(if between then "WAVE %d CLEARED" else "WAVE %d IN PROGRESS", wave)',
     "the late card calls a breather, or the finale, a wave in progress, beside a wave box that says otherwise"),
    (DEATH, 'function DeathNotice.wayBack(player: Player): string if Rivals.isOn() then return if RivalsKit.isWaiting(player) '
     'then string.format("BACK IN %d", RivalsKit.backIn(player)) else "" end if Attributes.get(player, PA.Eliminated, false) == '
     'true or not DeathNotice.othersStand(player) then return "" end',
     "a dead survivor is promised the next breather with nobody left standing: the round is lost in a moment"),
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
    # It waits for a friend whose connection dropped until their game is up, and no longer.
    (PAUSE, "function PauseService:onClientBooted(player: Player) loaded[player] = true if owner ~= nil and owner ~= "
     "player then release() end end",
     "a second player whose game has loaded no longer ends the pause"),
    (PAUSE, "local function expect(player: Player) task.delay(LOADING_LIMIT, function() if player.Parent == Players "
     "then self:onClientBooted(player) end end) end serviceTrove:connect(Players.PlayerAdded, expect)",
     "one client that never says it has loaded holds somebody else's pause for good, or the pause ends again as a "
     "friend connects, up to forty seconds before they can play"),
    (BOOTSTRAP, 'local pause = Registry.find("PauseService") if pause and typeof(pause.onClientBooted) == "function" '
     "then local ok, err = protect(pause.onClientBooted, pause, player)",
     "the bootstrap no longer tells PauseService that a client has booted, so a pause outlasts the arrival it "
     "was waiting for by up to LOADING_LIMIT"),
    # Nobody whose connection dropped is left behind by the helicopter, or without its film.
    (ESCAPE, "if state ~= STATE.Spectating then return state == STATE.Dead end local ok, back = "
     'serviceCall("RoundService", "isComingBack", player) return ok and back == true end',
     "the escape no longer knows a teammate who is back after a dropped connection from a watcher"),
    (ESCAPE, "for _, player in Players:GetPlayers() do if not inMenu(player) and needsBody(player) then",
     "the escape stands up only the dead: a teammate back after a dropped connection in the finale's last wave is "
     "the one the helicopter leaves behind"),
    (FILM, "trove:connect(Remotes.Event.RoundInProgress.OnClientEvent, function() task.defer(playFinale) end)",
     "somebody let back into the round while the escape runs sees no film, only a team standing still"),
)


def guard_checks():
    cache = {}
    for path, snippet, what, *times in GUARDS:
        if path not in cache:
            cache[path] = tight(read(path))
        found = cache[path].count(tight(snippet))
        check(found == times[0] if times else found > 0, f"{'/'.join(path)}: {what}")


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
        "campaign lobby: with two, three or four modes, the cards, the heading row, PLAY and the NOW SHOWING sheet fit, "
        "stay apart and are thumb-sized on every screen from 480 to 1600 reference px tall and 4:3 to 21:9; "
        f"{sum(len(pins) for _, _, pins in PINS)} layout statements and {len(GUARDS)} menu, vote, matchmaking, arrival, "
        "spectate and pause guards hold"
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
