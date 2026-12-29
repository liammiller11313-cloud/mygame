#!/usr/bin/env python3
"""
screen_edges: every screen the client builds says how it meets the edges of the
glass, and whatever darkens, tints or fills the picture reaches them.

    python3 -I scripts/screen_edges.py            check (check.sh runs this)
    python3 -I scripts/screen_edges.py --table    also print the list, and what it cannot follow

A phone with a notch draws the world to the edges of its glass and keeps every
ScreenGui inside the device's safe area, which on an iPhone 14 held sideways is
47 points in from each end. A tint that does not ask for more stops there, and
the world stands bright in a strip down each side of a darkened screen. Nothing
shows it in a window on a desk, so the next full-screen layer would forget as
every one before it did. src/client/UI/SafeArea.lua is what they ask.

1. The list. SCREENS names every ScreenGui in src/client, with its class and why:

       DECORATION  nothing on it is read or pressed, so all of it goes to the
                   glass: SafeArea.bleed
       BACKDROP    something that fills the picture, behind words or buttons:
                   that piece goes to the glass and the rest stays safe, by
                   SafeArea.cover, SafeArea.inner, or Widgets.panel and
                   Widgets.scrim, which cover their own
       WORDS       nothing on it fills the picture, so all of it stays safe
       FAR         its paint is placed from the world, so its corner has to stay
                   where those numbers count from, and stands far past every edge
                   by itself: it switches the clipping off, and nothing else

   It fails on a screen that is not listed, an entry nothing builds any more, a
   class the code does not live up to, IgnoreGuiInset missing or set after the
   bleed it would undo, a screen that bleeds in a file that places things from
   the world (its corner is no longer the one those numbers count from), and a
   layout measured from a screen that inner() took to the glass.

2. The calls. SafeArea.cover works from the piece as it finds it, so it fails on
   one made before the piece is on its screen or has its Size, on a covered piece
   that is sized, moved or covered again afterwards, and on `sides` that leave
   out an end the paint runs to.

3. The pieces. Anything as wide or as tall as its screen is followed up to the
   screen it is on, and fails if it stops at the safe area, so a new tint on an
   old screen is caught as well. CLEAR lists the ones that draw nothing. Words
   and buttons are followed the same way, and fail if they go past it.

4. The arithmetic. cover(), inner() and the whole-number offsets they are
   written in, copied from SafeArea.lua and held to it by PINS, over DEVICES:
   a cover reaches every edge that has a margin and never moves one that has
   none, and inner()'s frame never leaves the safe area.

It reads the code as this codebase writes it, one `name = value` to a line, and
follows a value through the names it is given, an if, a table's fields, a
function's parameters, and what a function hands back. A Size it cannot read
counts as the whole screen, so that it is asked about. What it cannot follow at
all is a Size given to a loop's variable, or to a field of something the file
was only handed (`row.fill.Size = ...`): --table ends with those. Needs only
Python 3; runs isolated (python3 -I) and puts scripts/ on sys.path itself for
campaign_lobby's readers.
"""
import math
import os
import re
import sys
from collections import defaultdict, namedtuple

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)

from campaign_lobby import table_numbers, tight  # noqa: E402

CLIENT = os.path.join(ROOT, "src", "client")
UI_THEME = os.path.join(ROOT, "src", "shared", "Config", "UITheme.lua")
SAFE_AREA = "UI/SafeArea.lua"
SCALE_LAYER = "UI/ScaleLayer.lua"
WIDGETS = "UI/Widgets.lua"

problems = []

# ── 1. the list ─────────────────────────────────────────────────────────────
DECORATION, BACKDROP, WORDS, FAR = "decoration", "backdrop", "words", "far"

SCREENS = {
    # Nothing here is read or pressed.
    "FL_DreadEdges": (DECORATION, "the dark that closes in from the four edges"),
    "FL_DreadHaze": (DECORATION, "the haze over the whole picture"),
    "FL_Vignette": (DECORATION, "the dark and the red at the edges, blood, a Boomer's bile, the adrenaline tint"),
    "FL_Fade": (DECORATION, "the fade to black"),
    "FL_ScreenBlood": (DECORATION, "blood on the lens"),
    "FL_RivalsDark": (DECORATION, "the dark at the edges outside the light, in EVERY MAN FOR THEMSELVES"),
    "FL_CutsceneFade": (DECORATION, "the black either side of the film"),
    "FL_WayOut": (DECORATION, "the black and the white of the walk out of the exit door"),
    "FL_Curtain": (DECORATION, "the black before the splash, while the modules are still being read"),
    "FL_LightBeam": (BACKDROP, "the column falls from the top of the glass and stands over a countdown "
                     "centred on the safe area, so only its top goes past"),
    # A panel: Widgets.panel's scrim behind it.
    "FL_Abilities_Panel": (BACKDROP, "a panel"),
    "FL_Backpack": (BACKDROP, "a panel"),
    "FL_Brief": (BACKDROP, "a panel"),
    "FL_Career": (BACKDROP, "a panel"),
    "FL_Codes_Panel": (BACKDROP, "a panel"),
    "FL_Feedback": (BACKDROP, "Wally asks how the round was; the dark is there only behind the page to write on"),
    "FL_FeedbackPage": (BACKDROP, "WHAT PLAYERS SAY, the owner's page"),
    "FL_BouncerPage": (BACKDROP, "a panel"),
    "FL_Generator": (BACKDROP, "a panel"),
    "FL_Inventory": (BACKDROP, "the owner's light and the locker, on the scrim; the labels, the clipboard and the avatar "
                     "stay safe"),
    "FL_Leaderboard": (BACKDROP, "a panel"),
    "FL_Loadouts": (BACKDROP, "a panel"),
    "FL_Play": (BACKDROP, "a panel"),
    "FL_PlayerList": (BACKDROP, "a panel"),
    "FL_Requisitions": (BACKDROP, "a panel"),
    "FL_Season": (BACKDROP, "the night, the road and the row of lamps reach the glass, on the scrim and beside it; the "
                  "tapes and the papers stay safe"),
    "FL_Settings": (BACKDROP, "a panel"),
    "FL_Shop": (BACKDROP, "a panel"),
    "FL_Vault": (BACKDROP, "a panel"),
    "FL_Gunsmith": (BACKDROP, "the workbench: a clear scrim that catches every press, and the dark it opens and shuts in; "
                    "tapes and tags are placed from WorldToViewportPoint and stay safe"),
    # Words or buttons on something of the screen's own that fills the picture.
    "FL_Splash": (BACKDROP, "black, with the studio's picture and its light in the middle; the tip and the bar at the "
                  "foot stay safe"),
    "FL_Cutscene": (BACKDROP, "letterbox bars and black; the lines on the bars stay safe"),
    "FL_Intro": (BACKDROP, "the black and the letterbox of the film before a Campaign round; the words and SKIP stay safe"),
    "FL_MainMenu": (BACKDROP, "the picture behind the menu, its letterbox, the results' scrim"),
    "FL_MapVote": (BACKDROP, "ground, picture and scrims behind the case files"),
    "FL_Difficulty": (BACKDROP, "ground and lamplight behind the four sheets that ask how hard tonight is"),
    "FL_Marquee": (BACKDROP, "the boss card's band and the dark at the four edges, behind its name"),
    "FL_Overlay": (BACKDROP, "the dark behind the card that says how the round ended"),
    "FL_Pause": (BACKDROP, "the scrim behind the pause stack"),
    "FL_Tour": (BACKDROP, "Wally shows you around: the dark round the lit thing, behind his card"),
    "FL_Wave": (BACKDROP, "the slab behind a wave's poster"),
    # Placed from the world, and larger than any screen.
    "FL_Scope": (FAR, "what an eye at a scope sees: the black round it is six times as large as the picture"),
    # Words, marks and buttons, and nothing that fills the picture behind them.
    "FL_Abilities": (WORDS, "the two ability cards, and the line that asks where one should land"),
    "FL_VoiceTryout": (WORDS, "Studio only: the number of the voice that is speaking"),
    "FL_Award": (WORDS, "the card that says what a round was worth"),
    "FL_BossBar": (WORDS, "the boss's name and health"),
    "FL_BossBreak": (WORDS, "the pieces a boss's bar breaks into: nothing to read, but they are thrown from where "
                     "the bar hangs, so they stay on the rect FL_BossBar has"),
    "FL_Callouts": (WORDS, "teammates' pings and messages: marks and chips placed from WorldToViewportPoint, or on the "
                    "ring round the crosshair"),
    "FL_CampaignCard": (WORDS, "the Campaign card: what to do next, the route of towers, the finale's bar, its stamps"),
    "FL_ClueTracker": (WORDS, "how many of the vault's clues are found"),
    "FL_Crosshair": (WORDS, "four lines, placed from WorldToViewportPoint"),
    "FL_Event": (WORDS, "the event banner"),
    "FL_Hitmarkers": (WORDS, "hit marks, and damage numbers placed from WorldToViewportPoint"),
    "FL_Hud": (WORDS, "the HUD"),
    "FL_Notes": (WORDS, "the tile of papers the team has read, and a new one's name"),
    "FL_BoardsHud": (WORDS, "how many boards one carries in Classic, beside the slots; nothing to press"),
    "FL_ImageCheck": (WORDS, "two labels 2 px across that find out whether an image loads"),
    "FL_InfectedPicker": (WORDS, "the class picker, a panel with no scrim"),
    "FL_PlayedInfected": (WORDS, "a zombie player's own health and attack in VERSUS, in the left column"),
    "FL_InventoryNote": (WORDS, "one strip of tape: IN YOUR INVENTORY, and what is"),
    "FL_LastLight": (WORDS, "the brackets and the team row round the finale's countdown, which is on FL_Wave"),
    "FL_Lesson": (WORDS, "one tip at a time"),
    "FL_BadgeCard": (WORDS, "a badge that has been earned"),
    "FL_TurretSeat": (WORDS, "how to get out of a turret, at the foot of the screen"),
    "FL_Lifeline": (WORDS, "rescue marks on a ring round the crosshair; WorldToViewportPoint says who is out of sight"),
    "FL_LoadoutPicker": (WORDS, "the loadout card at the start of a round, which has no scrim on purpose"),
    "FL_LobbyClock": (WORDS, "the lobby's countdown"),
    "FL_Orders": (WORDS, "the orders card"),
    "FL_PaintAhead": (WORDS, "nothing to read: a square of 160 px that lets all but a fiftieth through, in which meshes are "
                      "drawn so that Roblox fetches their paint"),
    "FL_PartyInvite": (WORDS, "an invitation to a party, and the line that says whose pick it was"),
    "FL_Rivals": (WORDS, "EVERY MAN FOR THEMSELVES: its card under the clock and the list of who is still in"),
    "FL_RivalsOut": (WORDS, "the card of whoever is out of it, in the middle, with nothing behind it"),
    "FL_QuickMatch": (WORDS, "the search for other players, a card at the top of the menu"),
    "FL_PauseButton": (WORDS, "the pause button"),
    "FL_PeopleButton": (WORDS, "the button for who is here: beside the pause button, and in the margin of the menu"),
    "FL_Prompt": (WORDS, "the use prompt"),
    "FL_Spectate": (WORDS, "who is being watched, and FIND ANOTHER SERVER under it"),
    "FL_Subtitles": (WORDS, "the subtitles"),
    "FL_Touch": (WORDS, "the thumb buttons"),
    "FL_Walrus": (WORDS, "a walrus's health, its clock and the key that breathes fire"),
    "FL_Signpost": (WORDS, "the Campaign's sign, over the next thing to do or beside the crosshair"),
    "FL_Waypoint": (WORDS, "the arrow to the objective, on a ring round the crosshair"),
    "FL_Wheel": (WORDS, "the message wheel, eight plates in the middle while PING is held"),
}

# Listed as it will be and not there yet: said on every run, and a failure the moment it is there.
WAITING = {}

# (file, piece): as wide or as tall as its screen, and may stop where that does, since it draws nothing.
CLEAR = {
    ("CrosshairController.lua", "reticle"): "holds the four lines",
    ("Glass.lua", "front"): "holds the tapes, the tags, the clipboard and the buttons over the workbench",
    ("DifficultyPage.lua", "root"): "the board: the pad's selection group",
    ("DifficultyPage.lua", "sheets"): "holds the four sheets",
    ("InventoryController.lua", "front"): "holds the labels, the clipboard and the avatar; the wall behind them is on the scrim",
    ("MapVoteController.lua", "root"): "the board: the pad's selection group",
    ("MapVoteController.lua", "ui.cardsHolder"): "holds the case files",
    ("MarqueeController.lua", "card"): "slides the band and the words in as one",
    ("OverlayController.lua", "cardPanel"): "holds a card and its scrim",
    ("ShopController.lua", "front"): "holds the shop's guns, words and buttons; the wall behind them is on the scrim",
    ("ShopController.lua", "ui.grip"): "takes hold of the gun on the counter",
    ("Titles.lua", "film"): "holds the bars and the words of the film before a Campaign round",
    ("Titles.lua", "title"): "holds the words of its title; the black is behind them",
    ("TouchController.lua", "pad"): "holds the thumb buttons",
    ("WaveController.lua", "callout"): "holds the countdown",
    ("WaveFx.lua", "cleared"): "holds the words for a wave that is over",
    ("WaveFx.lua", "group"): "holds the slab and the poster",
    ("WaveFx.lua", "lockup"): "holds the words over the slab",
    ("WaveFx.lua", "poster"): "holds the words over the slab",
}

# (file, piece): the same, and drawn: the covered piece inside it is the same paint on out to the glass.
CARRIED = {
    ("CutsceneController.lua", "frame"): "reach",
}

# (file, piece): can be pressed, and goes to the glass all the same.
PRESSED = {
    ("SplashController.lua", "button"): "the whole picture, so that no press reaches the menu under the splash",
    ("SplashLight.lua", "label"): "the studio's name, for a picture that did not come: in the middle of the picture, "
                                  "at most SplashLight's WIDE of it, and no notch is anywhere near",
    ("TourSpot.lua", "side"): "the dark round the lit thing, which keeps a press from what is under it, at a notch too",
}

# ── the code, as text ───────────────────────────────────────────────────────
QUOTED = r'"(?:\\.|[^"\\\n])*"|\'(?:\\.|[^\'\\\n])*\'|`(?:\\.|[^`\\])*`'
TOKEN = re.compile(r"--\[(=*)\[.*?\]\1\]|--[^\n]*|" + QUOTED, re.S)
MARK = re.compile(QUOTED + r"|[()\[\]{},\n]")
CHOICE = re.compile(QUOTED + r"|[()\[\]{}]|\b(?:then|elseif|else|or)\b")
CARRIES_ON = re.compile(r"\s*(?:(then|elseif|else)\b|(?:and|or)\b|\.\.|[-+*/.:])")
FUNCTION = re.compile(r"\bfunction\b ?([\w.:]*)\(([^)]*)\)([^\n]*)")
MADE = re.compile(r"^\t*(local )?([A-Za-z_][\w.]*)(?:[:,] [^=\n]+)? =\s+(?=\S)", re.M)
NAME = re.compile(r"[A-Za-z_]\w*(?:\.[A-Za-z_]\w*)*")
CALLED = re.compile(r"([\w.:]+)\(")
GOAL = re.compile(r"\b(Size|Position|AnchorPoint|BackgroundTransparency) = (?=\S)")
CAST = re.compile(r"\s*::\s*[\w.?]+$")
REQUIRED = re.compile(r"^require\([^()\n]*?(\w+)\)(?=\.)")
NUMBER = re.compile(r"-?\d+(?:\.\d+)?")
SCREEN = re.compile(r"""Instance\.new\(\s*["']ScreenGui["']\s*[,)]""")
ASKED_FOR = re.compile(r"""(?:IsA\(|FindFirst\w+\(|ClassName [=~]=)\s*["']ScreenGui["']""")
# What a file that draws anything has in it somewhere.
DRAWS = re.compile(r"""UDim2|SafeArea|["'](?:ScreenGui|Frame|CanvasGroup|\w+Frame|Text\w+|Image\w+)["']""")
FROM_THE_WORLD = re.compile(r"\b(WorldToViewportPoint|WorldToScreenPoint|AbsolutePosition)\b")

# The properties of a piece this asks about.
PROPERTIES = {"Parent", "Size", "Position", "AnchorPoint", "BackgroundTransparency", "Name", "IgnoreGuiInset", "SafeAreaCompatibility", "ClipToDeviceSafeArea",
              "ScreenInsets"}
# Two of the client's functions that are not read through: above() says what each hands back.
KNOWN = {"ScaleLayer.new", "SafeArea.inner"}
READ = {"TextLabel", "TextButton", "TextBox", "ImageButton"}
PICTURES = {"ImageLabel", "ImageButton", "ViewportFrame", "VideoFrame"}
ENDS = (("left", "right"), ("top", "bottom"))
DEEPEST = 24  # more names behind a value, or frames behind a frame, than anything here has

Function = namedtuple("Function", "start end name takes tabs")
# An Instance by one of its names: the file, the name, and where what that name was given starts.
Piece = namedtuple("Piece", "source name made")
# A call is (file, offset, arguments). `bound` below is the call each function was entered by, on the way into one
# that hands something back; `learnt` is the same for the way out of one, by each of its callers in turn.
#
# What an expression comes to: the text behind it and where that stands. `names` are the Pieces it goes by, from the
# one asked about in to the one it was made under; the first `own` of them are the asker's, the rest its maker's.
Value = namedtuple("Value", "source text at bound learnt names own")
# A property given something: what, where that is written, and `when`, the place its owner would say it happens.
Write = namedtuple("Write", "source text at bound when")
# A piece passed on the way up to a screen: its class, whether it is inner()'s frame, and when it was parented.
Step = namedtuple("Step", "names own bound kind safe hung")


def blank(match):
    """A comment down to its line breaks, so a line is still the line it was; a string as it is."""
    text = match.group(0)
    return "\n" * text.count("\n") if text.startswith("--") else text


def closing(code, opened):
    """Where the bracket at `opened` is shut."""
    depth = 0
    for mark in MARK.finditer(code, opened):
        depth += {"(": 1, "[": 1, "{": 1, ")": -1, "]": -1, "}": -1}.get(mark.group(0), 0)
        if depth == 0:
            return mark.start()
    return len(code)


def arguments(code, opened):
    """What stands between the commas of the brackets that open at `opened`, as text."""
    found, depth, start = [], 0, opened + 1
    for mark in MARK.finditer(code, opened):
        char = mark.group(0)
        if char in "([{":
            depth += 1
        elif char in ")]}":
            depth -= 1
            if depth == 0:
                last = code[start : mark.start()].strip()
                return found + [last] if last else found
        elif char == "," and depth == 1:
            found.append(code[start : mark.start()].strip())
            start = mark.end()
    return found


def bare(text):
    """An expression without a cast, the brackets round it, or a require() where a module's name could stand."""
    text = text.strip()
    if "::" in text:
        text = CAST.sub("", text)
    if text.startswith("(") and closing(text, 0) == len(text) - 1:
        return bare(text[1:-1])
    return REQUIRED.sub(r"\1", text) if text.startswith("require(") else text


def choices(text):
    """What `if a then b else c`, or `a or b`, can come to; anything else is its own one choice."""
    asks = text.startswith("if ")
    if not asks and " or " not in text:
        return [text]
    found, depth, start = [], 0, None if asks else 0
    for mark in CHOICE.finditer(text):
        word = mark.group(0)
        if word in ("(", "[", "{"):
            depth += 1
        elif word in (")", "]", "}"):
            depth -= 1
        elif depth == 0 and word in ("then", "elseif", "else", "or") and asks == (word != "or"):
            if start is not None:
                found.append(text[start : mark.start()].strip())
            start = None if word == "elseif" else mark.end()
    return found + [text[start or 0 :].strip()]


class Source:
    """One Luau file: what each name in it was given, and what was written to it since."""

    def __init__(self, path):
        self.path = os.path.relpath(path, CLIENT).replace(os.sep, "/")
        self.file = os.path.basename(path)
        with open(path, encoding="utf-8") as handle:
            said = handle.read()
        self.code = TOKEN.sub(blank, said) if DRAWS.search(said) else ""
        self.functions, self.values, self.homes = [], {}, {}
        for head in FUNCTION.finditer(self.code):
            before = self.code[self.code.rfind("\n", 0, head.start()) + 1 : head.start()]
            tabs = len(before) - len(before.lstrip("\t"))
            shut = "\n" + "\t" * tabs + "end"
            end = head.end() if re.search(r"\bend\b", head.group(3)) else self.code.find(shut, head.end())
            while end > head.end() and re.match(r"\w", self.code[end + len(shut) :][:1]):
                end = self.code.find(shut, end + 1)  # a name that only starts with "end"
            takes = [each.split(":")[0].strip() for each in head.group(2).split(",")]
            end = end if end >= 0 else len(self.code)
            self.functions.append(Function(head.start(), end, head.group(1), takes, tabs))
        self.made = defaultdict(list)  # name -> [(the statement, what it is given, local?)]
        self.wrote = defaultdict(list)  # (name, property) -> [(the statement, what it is given)]
        self.holder, self.begun = {}, {}  # where what is given starts -> the name it is given to, and the statement
        for each in MADE.finditer(self.code):
            name, value = each.group(2), each.end()
            owner, _, field = name.rpartition(".")
            if owner and field in PROPERTIES:
                self.wrote[(owner, field)].append((each.start(), value))
            else:
                self.made[name].append((each.start(), value, bool(each.group(1))))
                self.holder[value], self.begun[value] = name, each.start()
        for each in re.finditer(r"\bTweenService:Create\(", self.code):  # a tween writes its goals too
            shut, given = closing(self.code, each.end() - 1), arguments(self.code, each.end() - 1)
            for goal in GOAL.finditer(self.code, each.end(), shut):
                self.wrote[(given[0], goal.group(1))].append((each.start(), goal.end()))

    def given(self, at):
        """(the whole expression that starts at `at`, however many lines it takes, whether it is a table's field)."""
        if at not in self.values:
            code, depth, end = self.code, 0, len(self.code)
            for mark in MARK.finditer(code, at):
                char = mark.group(0)
                if char in "([{":
                    depth += 1
                elif char in ")]},":
                    if depth == 0:
                        end = mark.start()
                        break
                    depth -= char != ","
                elif char == "\n" and depth == 0:
                    more = CARRIES_ON.match(code, mark.end())
                    if more and more.group(1):  # an if-expression's own else, or the statement's round it?
                        said = code[at : mark.start()]
                        more = len(re.findall(r"\bif\b", said)) > len(re.findall(r"\belse\b", said))
                    if not more:
                        end = mark.start()
                        break
            self.values[at] = (code[at:end].strip(), code[end : end + 1] == ",")
        return self.values[at]

    def line(self, offset):
        return f"{self.file}:{self.code.count(chr(10), 0, offset) + 1}"

    def around(self, offset):
        """The functions `offset` is inside, the innermost first."""
        if offset not in self.homes:
            self.homes[offset] = [each for each in reversed(self.functions) if each.start <= offset < each.end]
        return self.homes[offset]

    def body(self, name):
        """The code of a function by its name; the whole file for None."""
        for each in self.functions:
            if each.name == name:
                return self.code[each.start : each.end]
        return self.code if name is None else ""

    def back(self, function):
        """Where what `function` hands back is written, or None: the last return at its own depth."""
        found = None
        for each in re.compile(r"^" + "\t" * (function.tabs + 1) + r"return (?=\S)", re.M).finditer(
                self.code, function.start, function.end):
            found = each.end()
        return found

    def latest(self, name, offset):
        """Where `name` got what it holds at `offset`: ("made", the statement, what it is given), the last one that
        can be seen from there; ("given", function, index), a parameter; or None."""
        inside, found = self.around(offset), None
        for at, value, own in self.made.get(name, ()):
            home = self.around(at)
            seen = not own or not home or home[0] in inside
            if seen and (at <= offset or found is None) and not self.given(value)[1]:
                found = ("made", at, value)
        for function in inside:
            if name in function.takes:
                if not (found and function.start < found[1] <= offset):
                    found = ("given", function, function.takes.index(name))
                break
        return found


class Client:
    """Every file under src/client, and the ways from a piece up to its screen."""

    def __init__(self):
        self.sources = []
        for folder, _, files in sorted(os.walk(CLIENT)):
            for name in sorted(files):
                if name.endswith((".lua", ".luau")):
                    self.sources.append(Source(os.path.join(folder, name)))
        with open(UI_THEME, encoding="utf-8") as handle:
            self.theme = handle.read()
        self.tables = {}  # "UITheme.Panel" -> its numbers, by name
        self.found = {}  # (function name, file or None) -> [(source, offset, arguments)]
        self.shared = {}  # the full name of a module's function -> (source, function)
        for source in self.sources:
            for function in source.functions:
                if re.search(r"[.:]", function.name):
                    self.shared.setdefault(function.name, (source, function))
        self.ways = {}  # what climb() has already followed
        self.writes = {}  # (piece, property) -> [Write], as written() finds them
        self.handed = defaultdict(list)  # the same, for a piece that goes by another name where it is given it
        for source in self.sources:
            for (name, field), rows in source.wrote.items():
                for at, value in rows if source.path != SAFE_AREA else ():
                    self.hand(source, name, field, at, value)
        self.screens = {}  # (the screen's name, the Piece it was made under) -> where, in words
        for source in self.sources:
            for each in SCREEN.finditer(source.code):
                self.find_screen(source, each.start())
            for each in re.finditer(r"""["']ScreenGui["']""", source.code):
                before = source.code[max(each.start() - 40, 0) : each.end() + 1]
                if not (SCREEN.search(before) or ASKED_FOR.search(before)):
                    problems.append(f"{source.line(each.start())} speaks of a ScreenGui some way other than "
                                    'Instance.new("ScreenGui"), which this script cannot follow')

    def hand(self, source, name, field, at, value):
        """A write to a parameter, or to a table's field, under every piece that can be. (Not SafeArea's own: what
        it writes to the pieces it is handed is the point of it.)"""
        if (source.latest(name, at) or ("",))[0] != "made" and ("." in name or source.around(at)):
            for each in self.what(source, name, at, {}):
                when = next((call[:2] for call in each.learnt.values()), (source, at))
                for piece in each.names[: each.own]:
                    self.handed[(piece, field)].append(Write(source, source.given(value)[0], at, each.learnt, when))

    def find_screen(self, source, at):
        holder = source.holder.get(at)
        found = [(way[0], place, where) for place, text, where in self.outermost(Piece(source, holder, at))
                 for way in self.climb(place, text, where)] if holder else []
        for screen, place, where in found:
            self.screens[screen] = place.line(where)
        if not found or any(not re.fullmatch(r"\w+", screen[0]) for screen, _, _ in found):
            problems.append(f"{source.line(at)} builds a ScreenGui whose name cannot be read: write "
                            '`gui = Instance.new("ScreenGui")`, then `gui.Name = "FL_..."` straight under it')

    def calls(self, name, only=None):
        """Every call of `name`, in `only` that file for a local function."""
        key = (name, only and only.path)
        if key not in self.found:
            rows = self.found[key] = []
            for source in [only] if only else self.sources:
                at = source.code.find(name + "(")
                while at >= 0:
                    if not re.search(r"[\w.:]$|function $", source.code[max(at - 9, 0) : at]):
                        rows.append((source, at, arguments(source.code, at + len(name))))
                    at = source.code.find(name + "(", at + 1)
                if ":" in name:  # and through the Registry: callController("MenuBackdrop", "attach", root)
                    asked = 'callController("%s", "%s"' % tuple(name.split(":"))
                    at = source.code.find(asked)
                    while at >= 0:
                        rows.append((source, at, arguments(source.code, source.code.index("(", at))[2:]))
                        at = source.code.find(asked, at + 1)
        return self.found[key]

    def callers(self, source, function):
        shared = re.search(r"[.:]", function.name)
        return self.calls(function.name, None if shared else source) if function.name else []

    def meant(self, source, name, at):
        """(file, function) a call of `name` at `at` runs, if it is one of the client's own."""
        if re.search(r"[.:]", name):
            return self.shared.get(name)
        found = None
        for each in source.functions:
            if each.name == name and (found is None or each.start <= at):
                found = each
        return found and (source, found)

    def what(self, source, text, at, bound, deep=0):
        """What an expression comes to, as Values: the call, number or table behind its names, its choices, the
        parameters and the functions that hand one back. What it cannot get behind comes back as it is written."""
        if deep > DEEPEST:
            return []
        text = bare(text)
        parts = choices(text)
        if len(parts) > 1 and text.startswith("if "):
            return [each for part in parts for each in self.what(source, part, at, bound, deep + 1)]
        if len(parts) > 1:  # `a or b` is b only when nothing was given for a
            for part in parts:
                found = self.what(source, part, at, bound, deep + 1)
                if [each.text for each in found] not in ([], ["nil"]):
                    break
            return found
        plain = [Value(source, text, at, bound, {}, (), 0)]
        if NAME.fullmatch(text):
            return self.held(source, text, at, bound, deep) or plain
        call = CALLED.match(text)
        if call and call.group(1) not in KNOWN and closing(text, call.end() - 1) == len(text) - 1:
            meant = self.meant(source, call.group(1), at)
            back = meant and meant[0].back(meant[1])
            if back:
                home, function = meant
                entered = (home.path, function.start), (source, at, arguments(text, call.end() - 1))
                return [each._replace(own=0) for each in self.what(
                    home, home.given(back)[0], back, {**bound, entered[0]: entered[1]}, deep + 1)]
        return plain

    def held(self, source, name, at, bound, deep):
        """What a name comes to at `at`: what it was given, what its caller passed, or a field of a table."""
        found, out = source.latest(name, at), []
        if found and found[0] == "made":
            _, start, value = found
            return [each._replace(names=(Piece(source, name, value),) + each.names, own=each.own + 1)
                    for each in self.what(source, source.given(value)[0], start - 1, bound, deep + 1)]
        if found:
            _, function, index = found
            key = (source.path, function.start)
            rest = {each: call for each, call in bound.items() if each != key}
            for call in [bound[key]] if key in bound else self.callers(source, function):
                caller, where, given = call
                if key not in bound and function in caller.around(where):
                    continue  # it calls itself, and hands on what it was handed
                learnt = {} if key in bound else {key: call}
                for each in self.what(caller, given[index] if index < len(given) else "nil", where, rest, deep + 1):
                    out.append(each._replace(learnt={**each.learnt, **learnt}))
            return out
        owner, _, field = name.rpartition(".")
        for table in self.what(source, owner, at, bound, deep + 1) if owner else ():
            if table.text.startswith("UITheme."):
                if table.text not in self.tables:
                    head = table.text + " = table.freeze("
                    self.tables[table.text] = table_numbers(self.theme, head) if head in self.theme else {}
                said = self.tables[table.text].get(field, table.text + "." + field)
                out.append(table._replace(text=str(said), names=(), own=0))
            for each in arguments(table.text, 0) if table.text.startswith("{") else ():
                if each.startswith(field + " = "):
                    for value in self.what(table.source, each[len(field) + 3 :], table.at, table.bound, deep + 1):
                        out.append(value._replace(learnt={**value.learnt, **table.learnt}))
        return out

    def written(self, names, field):
        """Every Write of a property to a piece, by any of its names."""
        for key in ((piece, field) for piece in names):
            if key not in self.writes:
                source, name, made = key[0]
                self.writes[key] = [
                    Write(source, source.given(value)[0], at, {}, (source, at))
                    for at, value in source.wrote.get((name, field), ())
                    if source.latest(name, at) == ("made", source.begun[made], made)] + self.handed.get(key, [])
        return [each for piece in names for each in self.writes[(piece, field)]]

    def climb(self, source, text, at, bound=None, deep=0):
        """Every way from an expression up to a ScreenGui: (the screen, the Steps from the lowest up, and what was
        learnt on the way)."""
        ways = []
        for each in self.what(source, text, at, bound or {}) if deep < DEEPEST else ():
            by = tuple((key, call[:2]) for calls in (each.bound, each.learnt) for key, call in calls.items())
            asked = (each.names, each.own, each.at, len(each.bound), by)
            if not each.names or asked not in self.ways:  # the way up from a piece is the same whoever asks
                self.ways[asked] = self.above(each, deep)
            ways += self.ways[asked]
        return ways

    def above(self, each, deep):
        """climb(), from one of the things its expression comes to."""
        call = CALLED.match(each.text)
        callee, given = (call.group(1), arguments(each.text, call.end() - 1)) if call else ("", [])
        kind = given[0].strip("\"'") if callee == "Instance.new" and given else ""
        if kind == "ScreenGui":
            return [((name.text.strip("\"'"), each.names[-1]), [], {**name.learnt, **each.learnt})
                    for named in self.written(each.names, "Name")[:1]
                    for name in self.what(named.source, named.text, named.at, {**each.bound, **named.bound})]
        up, step = None, None
        if callee == "ScaleLayer.new":  # the layer is what it is in, at another scale: no step of its own
            up = (each.source, given[0], each.at, each.bound)
        elif callee == "SafeArea.inner":  # the safe rect of a screen that goes to the glass, or of a root on one
            up = (each.source, given[2] if len(given) > 2 else given[0], each.at, each.bound)
            step = Step(each.names, each.own, None, "Frame", True, None)
        elif kind:
            hung = next(iter(self.written(each.names, "Parent")), None)
            step = Step(each.names, each.own, None, kind, False, hung and hung.when)
            if hung:
                up = (hung.source, hung.text, hung.at, {**each.bound, **hung.bound})
            elif len(given) > 1:
                up = (each.source, given[1], each.at, each.bound)
        ways = []
        for screen, steps, learnt in self.climb(*up, deep + 1) if up else ():
            learnt = {**learnt, **each.learnt}
            here = [step._replace(bound={**learnt, **each.bound})] if step else []
            ways.append((screen, here + steps, learnt))
        return ways

    def outermost(self, piece, deep=0):
        """A piece as whoever ends up with it knows it: (source, expression, where) for each call of the function
        that makes it and hands it back, or for itself."""
        source, name, made = piece
        function = next(iter(source.around(made)), None)
        back = source.back(function) if function and function.name and deep < DEEPEST else None
        if back and bare(source.given(back)[0]) == name and source.latest(name, back) == (
                "made", source.begun[made], made):
            out = []
            for caller, where, _ in self.callers(source, function):
                if where in caller.holder:
                    out += self.outermost(Piece(caller, caller.holder[where], where), deep + 1)
                else:
                    shut = closing(caller.code, caller.code.index("(", where))
                    out.append((caller, caller.code[where : shut + 1], where))
            if out:
                return out
        return [(source, name, made)]

    def number(self, each, text):
        """The number an expression comes to, the largest if it can be several, or None when it cannot be told."""
        found = [text] if NUMBER.fullmatch(text) else [
            value.text for value in self.what(each.source, text, each.at, each.bound)]
        if all(NUMBER.fullmatch(said) for said in found):
            return max(map(float, found), default=None)
        return -1 if all(said.startswith("-") for said in found) else None  # taking off, however much

    def size(self, source, text, at, bound):
        """(the whole width?, the whole height?, what of it cannot be read) of what the piece is in. What cannot be
        read counts as whole, so that it is asked about rather than passed over."""
        whole, unread = [False, False], ""
        for each in self.what(source, text, at, bound):
            call = re.match(r"UDim2\.(new|fromScale|fromOffset)\(", each.text)
            given = arguments(each.text, call.end() - 1) if call else [each.text]
            if call and (call.group(1) == "fromOffset" or not given):
                continue
            if call and call.group(1) == "fromScale":
                given = [given[0], "0", given[-1], "0"]
            if len(given) != 4:
                whole, unread = [True, True], unread or each.text
                continue
            for axis in (0, 1):
                scale = self.number(each, given[axis * 2])
                if not whole[axis] and (scale is None or scale >= 1):
                    offset = self.number(each, given[axis * 2 + 1])
                    whole[axis] = offset is None or offset >= 0
        return whole[0], whole[1], unread

    def full_size(self):
        """(every piece that is ever given the whole width or height of what it is in, as outermost() names it;
        and where that is given to something this cannot follow)."""
        found, lost = {}, []
        for source in self.sources:
            for (name, field), rows in source.wrote.items():
                if field != "Size" or source.path in (SAFE_AREA, SCALE_LAYER):
                    continue
                for at, value in rows:
                    if not any(self.size(source, source.given(value)[0], at, {})[:2]):
                        continue
                    held = [each for each in self.what(source, name, at, {}) if each.own]
                    for each in held:
                        for piece in each.names[: each.own]:
                            found.update(dict.fromkeys(self.outermost(piece)))
                    if not held:
                        lost.append(f"{source.line(at)}: {name}")
        return found, lost

    def last_written(self, step, field):
        """The writes that count: its owner's, or what the function that made it left it with."""
        for names in [step.names[: step.own]] + [(each,) for each in step.names[step.own :]]:
            found = self.written(names, field)
            if found:
                return [(each.source, each.text, each.at, {**step.bound, **each.bound}) for each in found]
        return []

    def spans(self, step):
        """size() of a piece, over every Size it is ever given."""
        if step.safe:
            return True, True, ""
        across, down, unread = False, False, ""
        for each in self.last_written(step, "Size"):
            wide, tall, blind = self.size(*each)
            across, down, unread = across or wide, down or tall, unread or blind
        return across, down, unread

    def clear(self, step):
        """Whether a piece paints nothing, as far as it is written down."""
        found = [value.text for each in self.last_written(step, "BackgroundTransparency") for value in self.what(*each)]
        return step.safe or (step.kind not in PICTURES and bool(found) and all(text == "1" for text in found))

    def asked(self, call):
        """Every use of one of SafeArea's calls: (source, offset, its arguments)."""
        pattern = re.compile(r"\bSafeArea\)?\." + call + r"\(")
        short = re.compile(r"\blocal " + call + r" = require\([^\n]*\bSafeArea\)\." + call + r"\b")
        for source in self.sources:
            if "SafeArea" not in source.code or source.path == SAFE_AREA:
                continue
            places = list(pattern.finditer(source.code))
            if f"local {call} = " in source.code and short.search(source.code):
                places += re.compile(r"(?<![\w.:])" + call + r"\(").finditer(source.code)
            for each in places:
                yield source, each.start(), arguments(source.code, each.end() - 1) + [""]


def already(when, now, piece=None):
    """Whether one place in the code has run by the time another does: above it, and not inside some other
    function, which runs when it likes; or in the function that made the `piece`, when another one asks."""
    (source, at), (here, limit) = when, now
    home, around = source.around(at)[:1], here.around(limit)
    if piece and source is piece.source and home and home == source.around(piece.made)[:1] and home[0] not in around:
        return True
    return source is here and at < limit and (not home or home[0] in around)


def sides_of(client, source, text, at):
    """The sides a cover goes past: all of them, or the ones its table gives anything but false."""
    found = set()
    for each in client.what(source, text, at, {}):
        if each.text.startswith("{"):
            pairs = [part.partition(" = ") for part in arguments(each.text, 0)]
            found.update(side for side, _, wanted in pairs if wanted not in ("false", "nil"))
        else:
            found.update(ENDS[0] + ENDS[1])
            if each.text not in ("", "nil"):
                problems.append(f"{source.line(at)} names the sides of a cover by `{each.text}`, which this script "
                                "cannot read: write the table in the call")
    return found


def check_covers(client):
    """Every SafeArea.cover, as it is called. Returns the sides each piece goes past, and what is done on each
    screen to take something to the glass."""
    covers, does, made = {}, defaultdict(set), []
    for source, at, given in client.asked("cover"):
        name, ways = given[0], client.climb(source, given[0], at)
        if not ways:
            problems.append(f"{source.line(at)} covers `{name}`, and which screen that is on cannot be followed: "
                            "parent it by `.Parent =`, or in the function that makes it")
        for screen, _, _ in ways:
            away = "" if client.screens.get(screen, "").startswith(source.file + ":") else f" in {source.file}"
            does[screen].add(f"cover {name}{away}")
        sides = sides_of(client, source, given[1], at)
        for each in client.what(source, name, at, {}):
            made.append((name, (source, at), each, ways))
            covers.update((piece, sides) for piece in each.names[: each.own])
    seen = set()
    for name, now, each, ways in made:
        where, own = now[0].line(now[1]), list(each.names[: each.own])
        now = next((call[:2] for call in each.learnt.values()), now)  # for a function handed the piece, its call
        if seen & set(own) or any(piece in covers for piece in each.names[each.own :]):
            problems.append(f"{where} covers `{name}` a second time: the first keeps it right already, and this one "
                            "takes the size it was grown to for its own")
        seen.update(own)
        late = [step.hung for _, steps, _ in ways for step in steps if step.hung and already(now, step.hung)]
        if late:
            problems.append(f"{where} covers `{name}` before {late[0][0].line(late[0][1])} hangs it on its screen: "
                            "cover() finds no ScreenGui above it and leaves it alone. Parent it first")
        sizes, first = client.written(own, "Size"), own[-1] if own else None
        if not (any(already(write.when, now, first) for write in sizes)
                or not sizes and client.written(each.names[each.own :], "Size")):
            problems.append(f"{where} covers `{name}` before it has its Size, and cover() works from the one it finds: "
                            "give it its Size first")
            continue
        for piece in own:  # and by the names it goes by once the function that covered it has handed it back
            own += [Piece(place, text, held) for place, text, held in client.outermost(piece)
                    if place.holder.get(held) == text and Piece(place, text, held) not in own]
        for field in ("Size", "Position", "AnchorPoint"):
            for write in client.written(own, field):
                if not already(write.when, now, first):
                    there = write.when[0].line(write.when[1])
                    problems.append(f"{there} writes the {field} of `{name}`, which {where} covers: cover() keeps it "
                                    "right from then on, and this undoes it. Put a piece that goes on changing inside "
                                    "a clear frame, and cover that")
    return covers, does


# Built before any module can be asked for anything, SafeArea included: they set by hand what SafeArea.bleed sets.
BY_HAND = {"FL_Curtain": (("ScreenInsets", "Enum.ScreenInsets.None"),
                          ("SafeAreaCompatibility", "Enum.SafeAreaCompatibility.None"))}


def check_list(client, does):
    """The list against the code. Returns the screens that go to the glass whole."""
    whole = set()
    for call in ("bleed", "inner"):
        for source, at, given in client.asked(call):
            name, now = given[0], (source, at)
            ways = [screen for screen, steps, _ in client.climb(source, name, at) if not steps]
            if not ways:
                problems.append(f"{source.line(at)} calls SafeArea.{call} on `{name}`, which is not a ScreenGui "
                                "this script can follow")
            for each in client.what(source, name, at, {}):
                for field in ("IgnoreGuiInset", "ScreenInsets"):
                    for write in client.written(each.names[: each.own], field):
                        if not already(write.when, now, each.names[0]):
                            problems.append(f"{write.when[0].line(write.when[1])} sets {field} after SafeArea.{call}, "
                                            "which puts the screen back inside the safe area: set it first")
            for screen in ways:
                whole.add(screen)
                does[screen].add(call)
            world = FROM_THE_WORLD.search(source.code)
            if world:
                problems.append(f"{source.line(world.start())} places something by {world.group(1)}, in a file whose "
                                f"`{name}` goes to the glass by SafeArea.{call}: that screen's corner is not the one "
                                "the number counts from. SafeArea.cover the piece instead, or keep the two apart")
            measured = re.search(r"\b" + re.escape(name) + r"\.AbsoluteSize\b|\busable\(" + re.escape(name) + r"\)",
                                 source.code) if call == "inner" else None
            if measured:
                problems.append(f"{source.line(measured.start())} measures `{name}`, which SafeArea.inner has taken to "
                                "the glass: what is read has the room inner() handed back, so measure that")

    for screen, where in client.screens.items():
        name, piece = screen
        if [each.text for each in client.written((piece,), "IgnoreGuiInset")] != ["true"]:
            problems.append(f"{piece.source.line(piece.made)} does not set IgnoreGuiInset = true, once, which every "
                            "margin in SafeArea is counted from")
        if name not in SCREENS:
            problems.append(f"{where} builds {name}, which SCREENS does not list: give it a class, and SafeArea.bleed "
                            "or SafeArea.cover if anything on it fills the picture")
            continue
        kind, done = SCREENS[name][0], does[screen]
        if name in WAITING and done:
            problems.append(f"WAITING lists {name}, which reaches the glass now ({', '.join(sorted(done))}): take it "
                            "out, or nothing here is watching that screen")
        elif name in BY_HAND:
            for field, wanted in BY_HAND[name]:
                if [each.text for each in client.written((piece,), field)] != [wanted]:
                    problems.append(f"{where}: {name} is built before SafeArea can be asked, and does not set {field} = "
                                    f"{wanted}, once, as SafeArea.bleed would: it stops at a phone's notch")
        elif kind == DECORATION and "bleed" not in done:
            problems.append(f"{where}: {name} is listed as decoration and never calls SafeArea.bleed, so it stops at "
                            "a phone's notch")
        elif kind == BACKDROP and not done and name not in WAITING:
            problems.append(f"{where}: {name} is listed as a backdrop with words on it and nothing on it reaches the "
                            "glass: SafeArea.cover, SafeArea.inner, Widgets.panel or Widgets.scrim")
        elif kind == FAR and (done or [each.text for each in client.written((piece,), "ClipToDeviceSafeArea")]
                              != ["false"]):
            problems.append(f"{where}: {name} is listed as reaching past every edge by itself: it sets "
                            "ClipToDeviceSafeArea = false, once, and leaves the rest of SafeArea alone")
        elif kind == WORDS and done:
            problems.append(f"{where}: {name} is listed as words only and takes something to the glass "
                            f"({', '.join(sorted(done))}): list it as what it is now")
    built = {name for name, _ in client.screens}
    for name in SCREENS:
        if name not in built:
            problems.append(f"SCREENS lists {name}, which nothing in src/client builds any more: take it out")
    for name in WAITING:
        if name not in SCREENS:
            problems.append(f"WAITING lists {name}, which SCREENS does not")
    return whole


def keys_of(step):
    return {(piece.source.file, piece.name) for piece in step.names}


def called(source, name, at):
    """(a piece as a problem names it, what to say to do about it): one nobody named goes by the call that makes it."""
    if NAME.fullmatch(name):
        return f"{source.line(at)}: `{name}`", f"SafeArea.cover({name})"
    return f"{source.line(at)}: what `{' '.join(name.split())[:60]}` makes", "SafeArea.cover it"


def check_pieces(client, starts, whole, covers):
    """Every piece as wide or as tall as its screen, up to the screen it is on. Returns how many."""
    followed, used = set(), set()
    for source, name, at in starts:
        for screen, steps, _ in client.climb(source, name, at):
            across, down = (all(client.spans(step)[axis] for step in steps) for axis in (0, 1))
            clear = client.clear(steps[0])
            safe = any(step.safe for step in steps)
            if not (across or down) or (clear and steps[0].kind in ("TextLabel", "TextBox")):
                continue  # a row of words is only as wide as its words, whatever its box
            if safe and (clear or not (across and down)):
                continue  # and inner()'s frame is there for rows and layers: only paint all over it is out of place
            followed.add((source, name, at))
            keys = keys_of(steps[0])
            used |= keys
            on = screen[0]
            reached = {side for step in steps for piece in step.names for side in covers.get(piece, ())}
            if screen in whole and not safe:
                reached.update(ENDS[0] + ENDS[1])
            missing = [side for axis, runs in enumerate((across, down)) if runs for side in ENDS[axis]
                       if side not in reached]
            if not missing or on in WAITING or SCREENS.get(on, (DECORATION,))[0] == DECORATION:
                continue  # at the glass, or on a screen the list has already spoken for
            if clear and any(piece in covers for piece in steps[0].names):
                continue  # a clear frame that goes past for what it holds: that is asked for itself
            where, cure = called(source, name, at)
            big = "big" if across and down else "wide" if across else "tall"
            unread = client.spans(steps[0])[2]
            carried = next((CARRIED[key] for key in keys if key in CARRIED), None)
            if carried:
                inner = [(piece, way) for piece in covers if piece.name == carried
                         for way in client.climb(piece.source, piece.name, piece.made)
                         if len(way[1]) > 1 and way[1][1].names[-1] == steps[0].names[-1]]
                if not any(set(missing) <= covers[piece] and not client.clear(way[1][0]) for piece, way in inner):
                    problems.append(f"{where} is drawn and CARRIED says `{carried}` takes it on to the glass, which is "
                                    "not inside it, is not covered on every side it runs to, or draws nothing")
            elif keys & set(CLEAR):
                if not clear:
                    problems.append(f"{where} is in CLEAR, which is for what draws nothing, and is given a colour to "
                                    f"show: {cure}")
            elif reached:
                problems.append(f"{where} is as {big} as {on}, and what takes it to the glass leaves out "
                                f"{' and '.join(missing)}: name every side it runs to, or none for all four")
            else:
                size = f", as far as this can tell from `{unread}`" if unread else ""
                problems.append(f"{where} is as {big} as {on}{size} and stops where that does, at a phone's notch: "
                                f"{cure}, or list it in CLEAR if it draws nothing")
    for key in list(CLEAR) + list(CARRIED):
        if key not in used:
            problems.append(f"{key[1]} in {key[0]} is listed as big as its screen, and is not any more: take it out")
    return len(followed)


def check_words(client, whole, covers):
    """Nothing that is read or pressed goes past the safe area with the paint. Returns how many were followed."""
    starts = {}
    for source in client.sources:
        for each in re.finditer(r"""Instance\.new\(\s*["'](\w+)["']""", source.code):
            if each.group(1) in READ and each.start() in source.holder:
                starts.update(dict.fromkeys(client.outermost(
                    Piece(source, source.holder[each.start()], each.start()))))
    followed, used = 0, set()
    for source, name, at in starts:
        for screen, steps, _ in client.climb(source, name, at):
            followed += 1
            above = steps if steps[0].kind in ("TextLabel", "TextBox") else steps[1:]  # a scrim is a button too
            on = next((step for step in above if any(piece in covers for piece in step.names)), None)
            bare_screen = screen in whole and not any(step.safe for step in steps)
            if not (on or bare_screen):
                continue
            if keys_of(steps[0]) & set(PRESSED):
                used |= keys_of(steps[0])
                continue
            what = f"hangs on `{on.names[0].name}`" if on else f"is on {screen[0]}"
            what = "is covered" if on is steps[0] else what
            problems.append(f"{called(source, name, at)[0]} {what}, which goes to the glass, and can be read or "
                            "pressed: at a phone's notch it would be under it. Hang it on something that stays in the "
                            "safe area")
    for key in PRESSED:
        if key not in used:
            problems.append(f"PRESSED lists {key[1]} in {key[0]}, which is not at the glass any more: take it out")
    return followed


# ── 4. the arithmetic ───────────────────────────────────────────────────────
# The statements of SafeArea this copies, what tells it a margin may have moved, and what every panel's scrim rests
# on, blind to how a line is wrapped. (file, function, statement); no function is anywhere in the file.
PINS = (
    (SAFE_AREA, "offsetFor", "return math.ceil(real / scale)"),
    (SAFE_AREA, "SafeArea.bleed", "gui.ScreenInsets = Enum.ScreenInsets.None"),
    (SAFE_AREA, "SafeArea.bleed", 'gui:GetPropertyChangedSignal("AbsolutePosition"):Connect(schedule)'),
    (SAFE_AREA, "SafeArea.cover", "gui.ClipToDeviceSafeArea = false"),
    (SAFE_AREA, "SafeArea.cover", "return if goes and margin > 0 then offsetFor(margin + 1, scale) else 0"),
    (SAFE_AREA, "SafeArea.cover", "piece.Size = size + UDim2.fromOffset(across, down)"),
    (SAFE_AREA, "SafeArea.cover",
     "piece.Position = position + UDim2.fromOffset(anchor.X * across - left, anchor.Y * down - top)"),
    (SAFE_AREA, "SafeArea.cover", "local connection = SafeArea.changed:connect(place)"),
    (SAFE_AREA, "SafeArea.inner", "SafeArea.bleed(gui)"),
    (SAFE_AREA, "SafeArea.inner",
     "local left, top = offsetFor(real.left, scale), offsetFor(real.top, scale) "
     "frame.Position = UDim2.fromOffset(left, top) "
     "frame.Size = UDim2.new(1, -left - offsetFor(real.right, scale), 1, -top - offsetFor(real.bottom, scale))"),
    (SAFE_AREA, "SafeArea.inner", "local connection = SafeArea.changed:connect(place)"),
    (SAFE_AREA, "SafeArea.edges", "left = offsetFor(real.left, scale)"),
    (SAFE_AREA, "watchCamera", 'camera:GetPropertyChangedSignal("ViewportSize"):Connect(resized)'),
    (SAFE_AREA, "resized", "schedule()"),
    (SAFE_AREA, None, 'playerGui:GetPropertyChangedSignal("CurrentScreenOrientation"):Connect(function() '
     "schedule() task.delay(TURN_SETTLE, schedule) end)"),
    (WIDGETS, "Widgets.scrim", "SafeArea.cover(scrim)"),
    (WIDGETS, "Widgets.panel", "local scrim = Widgets.scrim(parent, PANEL.Scrim)"),
)

# (name, the glass in px, its margins: left, top, right, bottom).
DEVICES = (
    ("iPhone 14", 844, 390, (47, 0, 47, 0)),
    ("iPhone 14, home bar counted", 844, 390, (47, 0, 47, 21)),
    ("iPhone 14 Pro", 852, 393, (59, 0, 59, 21)),
    ("iPhone 14 upright", 390, 844, (0, 47, 0, 34)),
    ("a phone with its camera on the left", 915, 412, (36.36, 0, 0, 0)),
    ("the same phone turned over", 915, 412, (0, 0, 36.36, 0)),
    ("a small phone, no notch", 667, 375, (0, 0, 0, 0)),
    ("iPad 9", 1080, 810, (0, 0, 0, 0)),
    ("a tablet with a cutout in its top edge", 1480, 924, (0, 24, 0, 0)),
    ("a window", 1100, 620, (0, 0, 0, 0)),
    ("a desktop", 1920, 1080, (0, 0, 0, 0)),
    ("a big desktop", 3840, 2160, (0, 0, 0, 0)),
    ("a television", 1920, 1080, (0, 0, 0, 0)),
)

# The sides a piece goes past: all four, a band's two, a beam's one, a letterbox bar's three.
SIDES = ((1, 1, 1, 1), (1, 0, 1, 0), (0, 1, 0, 0), (1, 1, 1, 0), (1, 0, 1, 1))


def offset_for(real, scale):
    return math.ceil(real / scale)


def cover(length, before, after, goes_before, goes_after, scale, anchor):
    """One axis of SafeArea.cover, for a piece that fills a safe area `length` long: how far past
    the safe area it is drawn at each end, in px. An offset is stored as a whole number."""
    first = offset_for(before + 1, scale) if goes_before and before > 0 else 0
    both = first + (offset_for(after + 1, scale) if goes_after and after > 0 else 0)
    size = length + math.trunc(both) * scale
    start = anchor * length + math.trunc(anchor * both - first) * scale - anchor * size
    return -start, start + size - length


def check_pins(client):
    by_path = {source.path: source for source in client.sources}
    for path, function, statement in PINS:
        if tight(statement) not in tight(by_path[path].body(function)):
            problems.append(f"{path}: {function or 'the file'} no longer has `{statement[:80]}`: if that is meant, "
                            "copy it into screen_edges.py")


def check_arithmetic():
    """cover() and inner() over DEVICES. Returns how many covers it tried."""
    with open(UI_THEME, encoding="utf-8") as handle:
        limits = table_numbers(handle.read(), "UITheme.Scale = table.freeze(")
    tried, faults = 0, []
    for device, width, height, (left, top, right, bottom) in DEVICES:
        safe = (width - left - right, height - top - bottom)
        layer = min(max(safe[1] / 900, limits["Min"]), limits["Max"])
        for scale in (layer, 1):
            for sides in SIDES:
                for axis, margins in enumerate(((left, right), (top, bottom))):
                    for anchor in (0, 0.5, 1):
                        ends = cover(safe[axis], *margins, sides[axis], sides[axis + 2], scale, anchor)
                        tried += 1
                        for margin, goes, past in zip(margins, (sides[axis], sides[axis + 2]), ends):
                            if goes and margin and not margin <= past <= margin + 1 + 2 * scale:
                                faults.append(f"{device} at {scale:.3f}: a cover goes {past:.2f} px past the safe "
                                              f"area, where the glass is {margin:g} px away")
                            elif margins == (0, 0) and abs(past) > 1e-9:
                                faults.append(f"{device} at {scale:.3f}: a cover moved an edge with no margin by "
                                              f"{past:.2f} px")
            for margin in (left, top, right, bottom):
                loose = offset_for(margin, scale) * scale - margin
                if not (-1e-9 <= loose < scale and (margin or loose == 0)):
                    faults.append(f"{device} at {scale:.3f}: inner() is {-loose:.2f} px outside the safe area")
    problems.extend(faults)
    return tried


def main():
    try:
        client = Client()
        check_pins(client)  # first: a statement gone from there is why what follows fails
        covers, does = check_covers(client)
        whole = check_list(client, does)
        starts, lost = client.full_size()
        pieces = check_pieces(client, starts, whole, covers)
        words = check_words(client, whole, covers)
        tried = check_arithmetic()
        if "--table" in sys.argv[1:]:
            for kind in (DECORATION, BACKDROP, WORDS):
                for screen, where in sorted(client.screens.items(), key=lambda each: (each[0][0], each[1])):
                    if SCREENS.get(screen[0], ("",))[0] == kind:
                        print(f"{kind:10s} {screen[0]:19s} {where:32s} "
                              f"{', '.join(sorted(does[screen])) or '-':42s} {SCREENS[screen[0]][1]}")
            print("given the whole of something, and not followed:\n  " + "\n  ".join(lost))
    except (OSError, KeyError, ValueError, IndexError) as err:
        problems.append(f"could not read what this checks: {type(err).__name__}: {err}")
    if problems:
        said = list(dict.fromkeys(problems))  # a piece several callers build is one fault, said once
        print("screen edges: FAILED", file=sys.stderr)
        for problem in said[:40]:
            print(f"  - {problem}", file=sys.stderr)
        if len(said) > 40:
            print(f"  ... and {len(said) - 40} more", file=sys.stderr)
        return 1
    count = [sum(1 for kind, _ in SCREENS.values() if kind == each) for each in (DECORATION, BACKDROP, WORDS)]
    print(f"screen edges: {len(SCREENS)} screens listed ({count[0]} decoration, {count[1]} backdrops, {count[2]} words "
          f"only); {len(covers)} pieces covered, {pieces} full-size ones followed and none stops at a notch, {words} "
          f"labels and buttons and none goes past it; {len(DEVICES)} devices, {tried} covers to the glass and nothing "
          f"moved where there is no notch; {len(PINS)} statements pinned"
          + "".join(f"\n  not yet: {name}, {why}" for name, why in WAITING.items()))
    return 0


if __name__ == "__main__":
    sys.exit(main())
