#!/usr/bin/env python3
"""
touch_hud: everything drawn during a round, laid out on every phone, tablet and
desktop size the game is played on, and nothing on top of anything else.

    python3 -I scripts/touch_hud.py              check (check.sh runs this)
    python3 -I scripts/touch_hud.py --table      also print where things stand
    python3 -I scripts/touch_hud.py --alpha61    list what the numbers of alpha61 put on what
    python3 -I scripts/touch_hud.py --alpha63    the same for alpha63's loadout card
    python3.12 -I scripts/touch_hud.py --sheet hud.png [--fonts DIR]
                                                 draw the phones and the tablets (needs PIL)

A dozen controllers draw during a round, each in its own file, and a phone has
520 reference pixels for all of them. The tester's pictures of alpha61 showed
what that comes to when each file only knows its own numbers: health bars under
ability cards under a clue card, BRACE through REGROUP, a prompt over JUMP.

So `Hud` below is that whole screen in one place. Under it are the rules of
src/client/UI/TouchLayout.lua and UI/TopStack.lua, line for line; in it is where
each controller puts its piece, with the sizes read out of the Luau. Those two
files are pinned whole (ENTIRE), every function copied out of a controller is as
well (WHOLE), and the odd statement by itself (STATEMENTS): where a piece hangs
from, how large it is set, and what tells it that the screen or the strip has
moved. So a change there that is not copied here fails here, rather than checking a
screen nobody draws.

`Alpha61` is the same screen by the numbers those pictures were taken with. It
is in here for two reasons. The check has to find in it every overlap the tester
photographed (PHOTOGRAPHED), or it is not checking anything; and on a desktop
with a mouse the two have to come out the same to the pixel. `Alpha63` is this
screen with PICK A LOADOUT by its numbers, which the tester found over the pad and
over the seconds to the start (REPORTED), and is here for the first reason.

Every piece is a list of marks (a panel, a line of type, a ring), what is
compared is the marks' ink with their borders, and --sheet draws the same marks,
so the picture is of what was checked. Text is measured with the two faces' own
advance widths; on the tester's screenshots that lands within 3%.

What is not in it, and why. The wave poster and the boss card cover a band of the
screen on purpose, from edge to edge, for under two seconds, and UI/Stage has them
take turns, with the Campaign card going down under the second; the SAVED stamp stands
for about one where the prompt just was. The waypoint's arrow and its words go round a
ring to wherever the target is, so they reach everything in turn (WaypointController):
they fade under the strip and the countdown, pass behind the prompt and the subtitles
with the target behind you, and over the rim of the pad's end and the top of the hotbar on a
phone, which are still there to press. The Campaign's sign looks for a place clear of
all this every frame (Signpost). Marks on somebody in the world (names, beacons, damage) move with them. The
infected's side of Versus has a screen of its own, whose picker is a menu over the
pad (InfectedController). And a phone held upright: the game is laid out for
landscape.

Needs only Python 3 and runs isolated (python3 -I); --sheet needs PIL.
"""
import math
import os
import re
import sys
import zlib
from functools import lru_cache
from itertools import permutations

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)

from campaign_lobby import table_numbers, tight  # noqa: E402

UI = os.path.join(ROOT, "src", "client", "UI")
CONFIG = os.path.join(ROOT, "src", "shared", "Config")

problems = []


def complain(message):
    if message not in problems:
        problems.append(message)


# ── the Luau ────────────────────────────────────────────────────────────────
@lru_cache(None)
def source(name):
    folder = CONFIG if name in ("UITheme", "GameModeConfig", "CampaignConfig", "AbilityConfig", "EventConfig",
                                "CalloutConfig", "LoadoutConfig", "WeaponConfig", "PuzzleConfig",
                                "PlayerListConfig") else UI
    with open(os.path.join(folder, name + ".lua"), encoding="utf-8") as handle:
        return handle.read()


@lru_cache(None)
def tight_source(name):
    return tight(source(name))


def number(name, constant):
    """`local CONSTANT = 12` out of a controller."""
    match = re.search(r"^local %s = (-?[0-9.]+)\b" % constant, source(name), re.M)
    if not match:
        raise KeyError(f"{name}.lua has no `local {constant} = <number>`")
    return float(match.group(1))


def theme(table):
    return table_numbers(source("UITheme"), f"UITheme.{table} = table.freeze(")


LAYOUT, TEXT, SCALE = theme("Layout"), theme("TextSize"), theme("Scale")
CROSSHAIR, MOMENT, PANEL = theme("Crosshair"), theme("Moment"), theme("Panel")
LAST, RUN, LEDGER, WHEEL = theme("LastLight"), theme("KillRun"), theme("Ledger"), theme("Wheel")
SHAPE = theme("Shape")  # how round a thing is, and the thin line round it, which TouchLayout's STROKE leaves room for
TINY, SMALL, BODY, LARGE, HEADING, DISPLAY, TITLE = (
    TEXT[key] for key in ("Tiny", "Small", "Body", "Large", "Heading", "Display", "Title"))
MARGIN, GAP, PAD, STROKE = LAYOUT["ScreenMargin"], LAYOUT["ElementGap"], LAYOUT["PanelPadding"], LAYOUT["BorderThickness"]
PANEL_W, PANEL_H, PANEL_GAP = LAYOUT["SurvivorPanelWidth"], LAYOUT["SurvivorPanelHeight"], LAYOUT["SurvivorPanelGap"]


def clamp(value, low, high):
    return min(max(value, low), high)


def middle_of(screen, left, right, width):
    """TouchLayout.middle."""
    return max(left + width / 2, min(screen.width / 2, right - width / 2))


# ── type ────────────────────────────────────────────────────────────────────
# Advance widths, thousandths of an em, from space to ~, out of the two TTFs' hmtx tables: UITheme.Font's
# Heading and Display are Oswald, Body and Numeric are Roboto Condensed. Roblox's TextSize is the height of a
# whole line, so an em is TextSize over the face's line height.
OSWALD = (
    229, 208, 266, 486, 491, 891, 606, 127, 298, 260, 398, 415, 187, 303, 188, 369, 517, 378, 478, 477, 483, 476, 503,
    386, 499, 502, 197, 215, 373, 415, 373, 483, 904, 492, 524, 515, 527, 407, 391, 535, 561, 248, 301, 495, 397, 660,
    528, 539, 480, 541, 519, 473, 413, 543, 505, 729, 482, 481, 417, 340, 369, 310, 443, 344, 278, 409, 447, 411, 442,
    421, 287, 441, 445, 229, 230, 429, 229, 680, 439, 425, 446, 443, 321, 374, 308, 440, 385, 588, 389, 392, 347, 300,
    239, 321, 447,
)
CONDENSED = (
    229, 246, 320, 548, 494, 633, 544, 175, 314, 319, 431, 497, 197, 248, 264, 371, 494, 494, 494, 494, 494, 494, 494,
    494, 494, 494, 233, 203, 446, 479, 460, 422, 769, 577, 546, 567, 571, 497, 481, 591, 620, 250, 483, 545, 476, 755,
    620, 601, 554, 601, 531, 519, 521, 562, 561, 762, 551, 525, 523, 250, 370, 250, 371, 405, 309, 479, 493, 462, 496,
    469, 316, 493, 483, 229, 224, 451, 229, 753, 484, 502, 493, 500, 305, 456, 296, 483, 428, 650, 439, 417, 439, 307,
    244, 307, 589,
)
# UITheme.Font's Sign, the stencil: the magazine's number, and what has happened to a player on the floor.
ELITE = (
    293, 276, 352, 555, 527, 667, 676, 196, 279, 282, 523, 496, 336, 636, 350, 557, 611, 570, 574, 557, 612, 538, 588,
    555, 599, 584, 343, 329, 463, 637, 463, 470, 665, 550, 604, 579, 623, 639, 605, 615, 653, 495, 541, 583, 603, 698,
    628, 617, 553, 602, 637, 589, 594, 622, 611, 644, 582, 561, 592, 312, 557, 312, 400, 682, 218, 565, 565, 547, 603,
    544, 473, 583, 617, 568, 416, 621, 541, 664, 632, 583, 587, 568, 579, 520, 510, 639, 605, 679, 661, 593, 529, 275,
    260, 277, 559,
)
FACES = {
    "head": (OSWALD, {"—": 1030, "–": 559, "·": 176, "×": 383, "…": 553, "’": 178}, 1.482),
    "body": (CONDENSED, {"—": 678, "–": 572, "·": 244, "×": 471, "…": 590, "’": 195}, 1.172),
    "stencil": (ELITE, {}, 1.0),
}
STENCIL_TOP, STENCIL_FOOT = -0.03, 0.737  # the ink of its digits, as shares of their line
UNKNOWN = 1000  # a glyph neither face has comes from a fallback, a whole em at most


@lru_cache(None)
def text_width(text, size, face):
    widths, extra, line = FACES[face]
    total = sum(extra.get(c) or (widths[ord(c) - 32] if 32 <= ord(c) < 127 else UNKNOWN) for c in text)
    return total * size / 1000 / line


def fit_text(text, face, room, largest, smallest):
    size = largest
    while size > smallest and text_width(text, size, face) > room:
        size -= 1
    return size


def scaled(s, text, face, wide, tall, largest, smallest):
    """The size TextScaled sets a line at in a box of ours, under a UITextSizeConstraint, which is in REAL px."""
    return fit_text(text, face, wide, min(tall, largest / s.factor), min(tall, smallest / s.factor))


def cut(text, size, face, room):
    """`text` as TextTruncate leaves it in `room`."""
    while text_width(text, size, face) > room:
        text = text[:-2] + "…"
    return text


def break_lines(text, size, face, room):
    """`text` as TextWrapped sets it in `room`, breaking at its spaces."""
    lines = [""]
    for word in text.split(" "):
        longer = f"{lines[-1]} {word}" if lines[-1] else word
        if lines[-1] and text_width(longer, size, face) > room:
            lines.append(word)
        else:
            lines[-1] = longer
    return lines


# ── marks and pieces ────────────────────────────────────────────────────────
class Piece:
    """One thing on the screen: `name`, and its marks, each of which has a shape and can be drawn.

    A shape is (x0, y0, x1, y1) or, for a ring, (cx, cy, radius), in reference px from the top left of the
    device-safe picture, border included."""

    def __init__(self, name, kind="", taps=False):
        self.name, self.kind, self.taps = name, kind, taps
        self.marks, self.shapes = [], []
        self.box = None

    def _add(self, mark, shape):
        self.marks.append(mark)
        self.shapes.append(shape)
        x0, y0, x1, y1 = shape if len(shape) == 4 else (
            shape[0] - shape[2], shape[1] - shape[2], shape[0] + shape[2], shape[1] + shape[2])
        old = self.box
        self.box = (x0, y0, x1, y1) if old is None else (
            min(old[0], x0), min(old[1], y0), max(old[2], x1), max(old[3], y1))
        return self

    def panel(self, x, y, w, h, stroke=None, fill="panel"):
        s = STROKE if stroke is None else stroke
        return self._add(("panel", x, y, w, h, s, fill), (x - s, y - s, x + w + s, y + h + s))

    def text(self, words, size, face, x, y, align="left", colour="text"):
        """One line of type, `y` its line's top. Its shape is the ink of the line, side to side."""
        w = text_width(words, size, face)
        left = x if align == "left" else x - w if align == "right" else x - w / 2
        return self._add(("text", words, size, face, left, y, colour), (left, y, left + w, y + size))

    def ring(self, cx, cy, size, stroke, words="", colour="accent"):
        return self._add(("ring", cx, cy, size / 2, stroke, words, colour), (cx, cy, size / 2 + stroke))


def shape_gap(a, b):
    """The clear space between two shapes, or minus how far one is into the other."""
    if len(a) == 3 and len(b) == 3:
        return math.hypot(a[0] - b[0], a[1] - b[1]) - a[2] - b[2]
    if len(a) == 3:
        a, b = b, a
    if len(b) == 3:
        x, y = clamp(b[0], a[0], a[2]), clamp(b[1], a[1], a[3])
        if x == b[0] and y == b[1]:
            return -b[2] - min(b[0] - a[0], a[2] - b[0], b[1] - a[1], a[3] - b[1])
        return math.hypot(b[0] - x, b[1] - y) - b[2]
    dx, dy = max(b[0] - a[2], a[0] - b[2]), max(b[1] - a[3], a[1] - b[3])
    if dx < 0 and dy < 0:
        return max(dx, dy)
    return math.hypot(max(dx, 0), max(dy, 0))


def piece_gap(a, b):
    return min(shape_gap(one, other) for one in a.shapes for other in b.shapes)


# ── the screens ─────────────────────────────────────────────────────────────
TOPBAR = 58  # points: Roblox's own top bar, on everything
FINGER = 44  # points: the least a fingertip can be asked to hit, whatever TouchLayout says
CHROME = (16, 12, 208, 56)  # and its buttons in it, measured on the tester's iPad

# (name, width, height, what a notch takes off each side), in points.
PHONES = (("640x360", 640, 360, 0), ("667x375", 667, 375, 0), ("800x360", 800, 360, 0), ("812x375", 812, 375, 50),
          ("844x390", 844, 390, 47), ("915x412", 915, 412, 0), ("932x430", 932, 430, 59))
TABLETS = (("960x600", 960, 600, 0), ("1080x810", 1080, 810, 0), ("1133x744", 1133, 744, 0), ("1366x1024", 1366, 1024, 0))
DESKTOPS = (("1920x1080", 1920, 1080, 0), ("1366x768", 1366, 768, 0), ("1280x720", 1280, 720, 0))


class Screen:
    def __init__(self, name, width, height, notch, scheme):
        self.name, self.scheme = f"{name} {scheme}", scheme
        self.device = name
        self.factor = factor = clamp(height / SCALE["ReferenceHeight"], SCALE["Min"], SCALE["Max"])
        self.glass = width / factor  # with what is beside a notch, which nothing here is drawn in
        width -= 2 * notch
        self.width, self.height = width / factor, height / factor
        self.touch = scheme == "touch"
        self.short = self.height < MOMENT["CompactHeight"]
        self.topbar = TOPBAR / factor
        self.chrome = CHROME[2] / factor
        self.tap = math.ceil(FINGER / factor)
        self.stick, self.stick_top, self.stick_right = None, 0, 0
        if self.touch:
            out, up, radius = T["STICK_BIG" if min(width, height - TOPBAR) > T["STICK_SPLIT"] else "STICK_SMALL"]
            self.stick = (out / factor, self.height - up / factor, radius / factor)
            self.stick_top, self.stick_right = (up + radius) / factor, (out + radius) / factor


# ── the rules: UI/TouchLayout.lua ───────────────────────────────────────────
def layout_numbers():
    """TouchLayout.lua's own constants."""
    text = source("TouchLayout")
    out = {key: number("TouchLayout", key) for key in (
        "CLEAR", "STICK_SPLIT", "STICK_CLEAR", "SLIM_PANEL", "MAX_PANELS", "CARD_WIDTH", "CLOCK_HALF", "PIPS_HALF",
        "PIPS_AT", "DIGIT_TOP", "DIGIT_FOOT", "TIGHT", "SMALLEST", "PROMPT_Y", "PROMPT_CLEAR", "STATUS_Y",
        "STATUS_HALF", "FINGER")}
    for key in ("STICK_SMALL", "STICK_BIG"):
        stick = re.search(r"^local %s = table\.freeze\(\{ out = (\d+), up = (\d+), radius = (\d+) \}\)" % key, text, re.M)
        out[key] = tuple(float(value) for value in stick.groups())
    picker = re.search(r"^local PICKER = table\.freeze\(\{ (.*) \}\)", text, re.M).group(1)
    out["PICKER"] = {key: float(value) for key, value in re.findall(r"(\w+) = (\d+)", picker)}
    for key in ("PICKER_FULL", "PICKER_SHORT"):
        out[key] = table_numbers(text, f"local {key} = table.freeze(")
    for key in ("RingIdle", "RingHeld", "PadReach", "NoticeY", "Focus", "PromptHeight", "PickerBar"):
        out[key] = float(re.search(r"^TouchLayout\.%s = ([0-9.]+)" % key, text, re.M).group(1))
    spots = re.findall(r"^\t(\w+) = \{ x = (\d+), y = (\d+), size = (\d+) \} :: Spot,", text, re.M)
    out["Pad"] = {name: (float(x), float(y), float(size)) for name, x, y, size in spots}
    return out


T = layout_numbers()
CLEAR = T["CLEAR"]
REACH = CROSSHAIR["MaxGap"] + CROSSHAIR["Length"]
CARD_KEEP_OUT = 210 + STROKE + MARGIN + STROKE + CLEAR
NOTICE_HEIGHT = HEADING + 6
CAPTION_LINE, CAPTION_BOX, NUMBER_BOX = SMALL, SMALL + GAP, TITLE
COUNTDOWN_BOX = CAPTION_BOX + NUMBER_BOX
DIGITS = T["DIGIT_FOOT"] - T["DIGIT_TOP"]
INK_TOP = (CAPTION_BOX - CAPTION_LINE) / 2
INK_FOOT = CAPTION_BOX + NUMBER_BOX * T["DIGIT_FOOT"]
MAX_PANELS = int(T["MAX_PANELS"])


def small_text(s):
    return SMALL if s.touch or s.short else TINY


def card_top(s):
    return math.floor((0 if s.short else MARGIN) + s.topbar + GAP + 0.5)


def card_width(s):
    return min(T["CARD_WIDTH"], math.floor(s.width / 2 - CARD_KEEP_OUT)) if s.short else T["CARD_WIDTH"]


def panel_foot(s):
    return math.ceil(s.stick_top) + T["STICK_CLEAR"] if s.touch else MARGIN


def panel_height(s, mine):
    return T["SLIM_PANEL"] if s.short and not mine else PANEL_H


def stack_height(s, count):
    return panel_height(s, True) + (count - 1) * (panel_height(s, False) + PANEL_GAP) if count > 0 else 0


def ability_foot(s):
    return panel_foot(s) + stack_height(s, MAX_PANELS) + (8 if s.short else 14)


def pad_foot(s):
    foot = MARGIN + LAYOUT["HotbarSlotHeight"] + GAP + LAYOUT["AmmoPanelHeight"] + GAP
    return foot if s.short else foot + LAYOUT["WalletHeight"] + GAP


def button(s, name, abilities=2):
    # HEAL on a phone is the next one along from the abilities.
    x, y, size = T["Pad"][("Ability1", "Ability2", "Ping")[min(abilities, 2)] if name == "Heal" and not ping_apart(s) else name]
    pause = MARGIN + LAYOUT["PauseButtonSize"] + STROKE + CLEAR
    highest = s.height - pause - T["RingHeld"] - size
    return MARGIN + x, min(pad_foot(s) + y, highest), size


def pad_left(s, top, bottom):
    """TouchLayout.padLeft: how far in from the left a mark between these two heights may reach before it is under the pad."""
    left = math.inf
    for name in T["Pad"] if s.touch else ():
        right, foot, size = button(s, name)
        low = s.height - foot
        if top < low + T["RingHeld"] and bottom > low - size - T["RingHeld"]:
            left = min(left, s.width - right - size - T["RingHeld"])
    return left


PAD_ENDS = ("Melee", "Reload")  # TouchLayout.PadEnds


def ping_apart(s):
    return s.touch and not s.short


# The button with the people on it, WHO IS HERE (PlayerListConfig). 0 with the list switched off.
PEOPLE = (float(re.search(r"^PlayerListConfig\.ButtonSize = (\d+)", source("PlayerListConfig"), re.M).group(1))
          if re.search(r"^PlayerListConfig\.Enabled = true", source("PlayerListConfig"), re.M) else 0)


def corner(s):
    """TouchLayout.corner: PAUSE, and under a thumb the people beside it."""
    return LAYOUT["PauseButtonSize"] + (GAP + PEOPLE if s.touch and PEOPLE else 0)


def feed_rows(s, abilities, row, most):
    _, foot, size = button(s, "Ability1" if abilities or ping_apart(s) else PAD_ENDS[0])
    top = s.height - foot - size - T["RingHeld"]
    return clamp(math.floor((top - CLEAR - MARGIN) / row), 1, most)


def feed_width(s, rows, row, most, beside):
    deep = MARGIN + rows * row > block_top(s) + T["PIPS_AT"]
    half = max(T["PIPS_HALF"] if deep else T["CLOCK_HALF"], beside)
    right = MARGIN + corner(s) + GAP
    return min(most, math.floor(s.width / 2 - half - GAP - right))


def block_top(s):
    return PAD if s.short else MARGIN


def strip_top(s, top, across):
    if s.width / 2 - across / 2 - STROKE >= s.chrome + CLEAR:
        return top
    return max(top, math.floor(s.topbar))


def strip_floor(s):
    floor = s.height / 2 - REACH - CLEAR
    if not s.touch:
        return floor, math.inf, math.inf
    right, foot, size = button(s, PAD_ENDS[0])
    shoulder = s.height - foot - size - T["RingHeld"] - CLEAR
    half = s.width / 2 - right - size - T["RingHeld"] - CLEAR
    return floor, shoulder, half


def over_crosshair(s, wanted):
    return min(wanted, s.height / 2 - REACH)


def band_foot(s, armed):
    foot = s.height / 2 - (REACH if armed else 0)
    if not s.short:
        foot = min(foot, over_crosshair(s, s.height * T["NoticeY"]) - NOTICE_HEIGHT)
    return foot


def countdown(s, above, armed):
    """(centre, height, caption, number, largest, captioned, swell)"""
    top, foot = above + GAP, band_foot(s, armed) - CLEAR
    room = foot - top
    if room >= INK_FOOT - INK_TOP:
        half = COUNTDOWN_BOX / 2
        centre = max(top - INK_TOP + half, min(s.height * T["Focus"], foot - INK_FOOT + half))
        rise = (centre - above - STROKE) / (half - INK_TOP)
        fall = (foot + CLEAR - centre) / (INK_FOOT - half)
        return centre, COUNTDOWN_BOX, 0, CAPTION_BOX + NUMBER_BOX / 2, NUMBER_BOX, True, min(rise, fall) - 1
    captioned = room >= CAPTION_LINE + T["TIGHT"] + T["SMALLEST"] * DIGITS
    space = room - CAPTION_LINE - T["TIGHT"] if captioned else room
    largest = min(math.floor(space / DIGITS), NUMBER_BOX)
    if largest < T["SMALLEST"]:
        largest = 0
    return (top + max(room, 0) / 2, max(room, 0), -INK_TOP, room - (T["DIGIT_FOOT"] - 0.5) * largest, largest,
            captioned, CLEAR * 2 / max(room, 1))


def strip_room(s, foot, most):
    if not s.short:
        return most
    _, shoulder, half = strip_floor(s)
    side = s.width / 2 - MARGIN - card_width(s) - STROKE - GAP
    return 2 * (min(side, half) if foot > shoulder else side)


def card_height(rows):
    return rows["top"] + rows["say"] + rows["sub"] + rows["row"] + rows["foot"]


def measure_card(rows, room, said, towers=5):
    """CampaignController's `measure`: the Campaign card's words set in `room`."""
    short = rows is not CARD_FULL
    crew = max(said["dots"] * (CARD["Dot"] + CARD["DotGap"]) - CARD["DotGap"], 0)
    beside = (CARD["Needle"] + CARD["Gap"] if said["pointing"] else 0) + (crew + CARD["Gap"] if said["dots"] else 0)
    measured = said["figure"] != ""
    if measured:
        far = CARD["Gap"] + text_width(said["figure"], CARD["FarSizePhone" if short else "FarSize"], "body")
        measured = not said["pointing"] or text_width(said["say"], CARD["SayLeast"], "head") + beside + far <= room
        beside += far if measured else 0
    say = fit_text(said["say"], "head", room - beside, rows["saySize"], CARD["SayLeast"])
    across = text_width(said["say"], say, "head") + beside
    route, words, sub = 0, 0, rows["subSize"]
    if rows["sub"] > 0:
        if short:
            route = towers * (CARD["Pip"] + CARD["PipGap"]) + CARD["Pip"] + CARD["RouteGap"]
            sub = fit_text(said["sub"], "body", room - route, rows["subSize"], SMALL)
            if text_width(said["sub"], sub, "body") > room - route:
                route = 0
        sub = fit_text(said["sub"], "body", room - route, rows["subSize"], TINY)
        words = text_width(said["sub"], sub, "body")
    width = math.ceil((max(across, route + words) + CARD["Side"] * 2) / CARD["Step"]) * CARD["Step"]
    width = max(width, CARD["LeastPhone" if short else "Least"])
    return dict(rows=rows, width=width, say=say, sub=sub, across=across, measured=measured, route=route, words=words,
                routed=rows is CARD_FULL or route > 0, left=math.floor((width - route - words) / 2),
                over=max(across, route + words) - room)


def fit_card(s, strip, said, towers=5):
    """And its `fit`: on a phone the card's two lines, or its sentence alone when what else is in the strip would not
    clear the crosshair or the pad with both there."""
    side = CARD["Side"] * 2
    if not s.short:
        return measure_card(CARD_FULL, CARD["Most"] - side, said, towers)
    clear = s.width - (s.chrome + CARD["Clear"]) * 2
    card = measure_card(CARD_PHONE, min(strip_room(s, 0, CARD["Most"]), clear) - side, said, towers)
    if strip.fits("Campaign", card_height(CARD_PHONE), card["width"], *strip_floor(s)):
        return card
    foot = strip.top("Campaign") + card_height(CARD_BRIEF)
    return measure_card(CARD_BRIEF, min(strip_room(s, foot, CARD["Most"]), clear) - side, said, towers)


def light_box(s, above, centre, width, height):
    foot = band_foot(s, True)
    tall = max(min(height, 2 * min(centre - above - STROKE, foot - STROKE - centre)), 0)
    _, shoulder, half = strip_floor(s)
    return min(width, 2 * half) if centre + tall / 2 > shoulder else width, tall


def prompt_room(s):
    clear = T["PROMPT_CLEAR"] + STROKE
    left = MARGIN + PANEL_W + STROKE + clear
    right = s.width - left
    if s.touch:
        for name in PAD_ENDS:
            edge, _, size = button(s, name)
            right = min(right, s.width - edge - size - T["RingHeld"] - clear)
    top = s.height * T["PROMPT_Y"] - T["PromptHeight"] / 2
    if s.short:
        top = max(top, s.height / 2 + REACH + GAP)
    return left, right, top


def under_prompt(s):
    return None if s.short else prompt_room(s)[2] + T["PromptHeight"] + T["PROMPT_CLEAR"] + STROKE * 2


def loadout(s, count, above, below):
    """Where PICK A LOADOUT is, and how its cards share it."""
    shape = T["PICKER_SHORT" if s.short else "PICKER_FULL"]
    gap, (left, right, prompt) = shape["gap"], prompt_room(s)
    top = prompt + T["PromptHeight"] + T["PROMPT_CLEAR"] + STROKE * 2
    foot = s.height - (MARGIN + LAYOUT["ItemSlotSize"] + GAP * 3 + BODY * 2) - GAP - STROKE
    left = max(left, s.stick_right + GAP + STROKE)
    if s.short:
        left, right = MARGIN, s.width / 2 - REACH - CLEAR - STROKE
        top = max(card_top(s), above + GAP + STROKE)
        foot = min(below - GAP, prompt - T["PROMPT_CLEAR"] - STROKE) - STROKE
    width = min(T["PICKER"]["Width"], right - left)
    three = shape["first"] + shape["title"] + shape["weapon"] + shape["other"]
    least, worst = (s.tap, s.tap) if s.touch else (three, three - shape["other"])
    height = clamp(foot - top, T["PickerBar"] + worst, T["PICKER"]["Height"])
    spare = max(height - T["PickerBar"] - least, 0)
    header = shape["header"] if spare >= shape["header"] + gap else 0
    cards = height - T["PickerBar"] - header - gap
    whole = three + shape["other"] * (shape["others"] - 1)
    footer = shape["footer"] if header > 0 and cards - shape["footer"] >= whole else 0
    over = header if header > 0 else min(gap, spare / 2)
    under = gap + footer if header > 0 else over
    edit = max(T["PICKER"]["Edit"], s.tap) if s.touch or header == 0 else 0
    row = width - gap * (count + 1) - (edit + gap if edit > 0 else 0)
    return dict(shape, left=clamp(s.width / 2, left + width / 2, right - width / 2) - width / 2, top=top, width=width,
                height=height, header=header, footer=footer, cardTop=T["PickerBar"] + over,
                cardWidth=math.floor(row / count), cardHeight=height - T["PickerBar"] - over - under, edit=edit)


def status_room(s):
    if s.touch or s.short:
        return prompt_room(s)
    return MARGIN, s.width - MARGIN, max(s.height * T["STATUS_Y"] - T["STATUS_HALF"], s.height / 2)


# ── the strip under the clock: UI/TopStack.lua ──────────────────────────────
class Strip:
    """TopStack. Whoever listens to it is told the moment something in it changes, in the middle of whatever changed
    it, as `announce` does there: which of two pieces steps aside can come down to that."""

    # Rivals is EVERY MAN FOR THEMSELVES' own card, and 0 in every mode this draws.
    ORDER = ("Boss", "Spectate", "Objective", "Campaign", "Rivals", "Event", "Notice")

    def __init__(self, base, start):
        self.base, self.start = base, start
        self.heights, self.widths, self.asides = {}, dict(STRIP_WIDTHS), {}
        self.listeners, self.deep = [], 0
        # What the pieces' own files work out as they place them.
        self.objective, self.objective_bar, self.notice = BODY, OBJECTIVE_BAR, LARGE

    def announce(self):
        if self.deep > 40:
            raise RecursionError
        self.deep += 1
        for listener in self.listeners:
            listener()
        self.deep -= 1

    def claim(self, slot):
        return 0 if self.asides.get(slot) else self.heights.get(slot, 0)

    def set(self, slot, height, width):
        same = self.heights.get(slot) == height and (height == 0 or self.widths[slot] == width)
        self.heights[slot], self.widths[slot] = height, width
        if not same:
            self.announce()

    def aside(self, slot, reason, on):
        reasons = self.asides.setdefault(slot, set())
        if (reason in reasons) != on:
            (reasons.add if on else reasons.discard)(reason)
            self.announce()

    def rest(self):
        """What is up, where and how big: all that is drawn of it."""
        return tuple((slot, self.top(slot), self.claim(slot), self.widths[slot])
                     for slot in self.ORDER if self.claim(slot) > 0)

    def top(self, slot):
        y = self.base
        for other in self.ORDER:
            if other == slot:
                break
            if self.claim(other) > 0:
                y = self.start(y + GAP, self.widths[other]) + self.claim(other)
        return self.start(y + GAP, self.widths[slot])

    def bottom(self):
        y = self.base
        for slot in self.ORDER:
            if self.claim(slot) > 0:
                y = self.start(y + GAP, self.widths[slot]) + self.claim(slot)
        return y

    def beside(self, top, bottom):
        y, reach = self.base, 0
        for slot in self.ORDER:
            if self.claim(slot) > 0:
                start = self.start(y + GAP, self.widths[slot])
                y = start + self.claim(slot)
                if start < bottom and y > top:
                    reach = max(reach, self.widths[slot] / 2 + STROKE)
        return reach

    def fits(self, slot, height, width, floor, shoulder, half, counted=None):
        y = self.base
        for other in self.ORDER:
            claimed = height if other == slot else self.heights.get(other, 0) if other == counted else self.claim(other)
            if claimed > 0:
                across = width if other == slot else self.widths[other]
                y = self.start(y + GAP, across) + claimed
                if y > floor or (y > shoulder and across / 2 > half):
                    return False
        return True


# ── the controllers' own sizes ──────────────────────────────────────────────
WAVE_COUNT = len(re.findall(r"\n\t\{\n\t\tname = ", source("GameModeConfig"))) or 15
LABEL_H, CLOCK_H, PIP_H, MODIFIER_H = SMALL + 4, HEADING + 4, number("WaveController", "PIP_HEIGHT"), TINY + 4
BLOCK_H = LABEL_H + CLOCK_H + PIP_H + MODIFIER_H + GAP * 2
PIP_GAP = 4 if WAVE_COUNT > 8 else GAP
PIP_W = clamp(math.floor((number("WaveController", "BLOCK_WIDTH") - 36 - (WAVE_COUNT - 1) * PIP_GAP) / WAVE_COUNT), 8, 26)
PIPS_W = WAVE_COUNT * PIP_W + (WAVE_COUNT - 1) * PIP_GAP
PUNCH_CALM, PUNCH_TENSE = number("WaveController", "PUNCH_CALM"), number("WaveController", "PUNCH_TENSE")
BOSS_W, BOSS_H = number("BossBarController", "BAR_WIDTH"), SMALL + 2 + GAP + number("BossBarController", "BAR_HEIGHT")
WATCH_W, WATCH_H = number("SpectateController", "CARD_WIDTH"), number("SpectateController", "CARD_HEIGHT")
WATCH_BACK = number("SpectateController", "BACK_LINE")  # a dead player's line: when they are back, and their lives
WATCH_FOOT = number("SpectateController", "CARD_FOOT")  # and what is left under the last line
LEAVE_W, LEAVE_H = number("SpectateController", "LEAVE_WIDTH"), PANEL["RowHeightTouch"]
CARD = table_numbers(source("CampaignController"), "local CARD = table.freeze(")
CARD_FULL, CARD_PHONE, CARD_BRIEF = ({key: float(value) for key, value in re.findall(r"(\w+) = ([0-9.]+)", re.search(
    r"^\t%s = table\.freeze\(\{ (.*) \}\)" % look, source("CampaignController"), re.M).group(1))}
    for look in ("Full", "Phone", "Brief"))
CARD_EDGE = theme("Shape")["Edge"]
# What the Campaign's guide can say, by the names CampaignConfig.Guide has for it, and the moments the card stamps.
GUIDE, CAMPAIGN_COPY = (dict(re.findall(r'^\t(\w+) = "([^"]+)",', re.search(
    r"^CampaignConfig\.%s = (.*?)^\}\)" % table, source("CampaignConfig"), re.M | re.S).group(1), re.M)) for table in ("Guide", "Copy"))
STAMPS = {key: text for key, text in CAMPAIGN_COPY.items() if key.startswith("Stamp")}
# And what it says in place of those in the Backrooms.
WAY_OUT = dict(re.findall(r'^\t\t(\w+) = "([^"]+)",', re.search(
    r"^CampaignConfig\.WayOutWords = (.*?)^\}\)", source("CampaignConfig"), re.M | re.S).group(1), re.M))
EVENT_W, EVENT_H, EVENT_PAD = number("EventController", "BANNER_WIDTH"), BODY + 14, number("EventController", "BANNER_PAD")
COUNTER_PAD, COUNTER_GAP, COUNTER_POP = (number("EventController", "COUNTER_" + key) for key in ("PAD", "GAP", "POP"))
OBJECTIVE_H, OBJECTIVE_W = number("HudController", "OBJECTIVE_HEIGHT"), number("HudController", "OBJECTIVE_WIDTH")
# The guide to a Classic round's loot room (UI/ClueGuide): each sentence with the line under it, a number or a code in both.
LOOT = dict(re.findall(r'^\t(\w+) = "([^"]+)",', re.search(
    r"^PuzzleConfig\.Guide = (.*?)^\}\)", source("PuzzleConfig"), re.M | re.S).group(1), re.M))
LOOT_SAYS = (
    (LOOT["ClueFind"] % 4, "HANDWRITTEN NOTE"), (LOOT["CodeType"] % "5832", LOOT["CodeSub"]),
    (LOOT["MachinePower"] % 5, LOOT["MachineSub"]), (LOOT["BoxOn"] % 4, LOOT["BoxSub"] % "3, 1, 4, 2"),
    (LOOT["BoxAny"], LOOT["BoxAnySub"]), (LOOT["FireLight"] % 4, LOOT["FireSub"] % 4),
    (LOOT["RoomGo"], LOOT["RoomSub"]))
OBJECTIVE_BAR = number("HudController", "OBJECTIVE_BAR")
STRIP_WIDTHS = table_numbers(source("TopStack"), "number } = table.freeze(")
NOTICE_LINE = LARGE + 6
FEED_ROW, FEED_W, FEED_NARROW = (number("HudController", "KILLFEED_" + key) for key in ("ROW_HEIGHT", "WIDTH", "NARROW"))
FEED_MAX, TOUCH_FEED = number("HudController", "KILLFEED_MAX") + 2, number("HudController", "TOUCH_FEED_LIMIT")
EARN_Y, EARN_RISE = number("HudController", "EARN_Y"), number("HudController", "EARN_RISE")
EARN, SWAP, MARKER = ({key: float(value) for key, value in re.findall(
    r"(\w+) = ([0-9.]+)", re.search(r"^local %s = (.*)$" % table, source("HudController"), re.M).group(1))}
    for table in ("EARN_SHORT", "SWAP", "MARKER"))
TILES = re.search(r"^local HOTBAR_SLOTS = \{(.*)\}", source("HudController"), re.M).group(1).count("SLOT.")
# How narrow a tile may be, and the line round the one in the player's hands.
TILE_MIN, TILE_LIT = number("HudController", "HOTBAR_SLOT_MIN_WIDTH"), SHAPE["Edge"] + MARKER["Held"]
OBJECTIVE_LINE = number("HudController", "OBJECTIVE_LINE")
AMMO_W, AMMO_H, RESERVE_W = LAYOUT["AmmoPanelWidth"], LAYOUT["AmmoPanelHeight"], number("HudController", "RESERVE_WIDTH")
HOTBAR_H = LAYOUT["HotbarSlotHeight"]
AMMO_FOOT = MARGIN + HOTBAR_H + GAP
LEVEL_H, ORDER_BAR = number("OrdersController", "LEVEL_HEIGHT"), number("OrdersController", "BAR_HEIGHT")
ORDER_H, ORDER_GAP = number("OrdersController", "ORDER_HEIGHT"), number("OrdersController", "ORDER_GAP")
SCRIP_W, PENDING_SHORT = number("OrdersController", "SCRIP_WIDTH"), number("OrdersController", "PENDING_INSET_SHORT")
ORDERS = 3
ORDERS_H = PAD * 2 + LEVEL_H + ORDER_BAR + GAP + ORDERS * (ORDER_H + ORDER_GAP)
HEADER_H = PAD * 2 + LEVEL_H + ORDER_BAR
TRACKER_H, TRACKER_LINES = number("VaultController", "TRACKER_HEIGHT"), number("VaultController", "TRACKER_LINES")
TRACKER_HEAD, TRACKER_FOOT = 6 + BODY + 4, number("VaultController", "TRACKER_FOOT")
CLUE_ROW, CLUE_NEEDLE, CLUE_GAP, CLUE_FAR, CLUE_SAY, CLUE_LEAST = (
    number("ClueLine", key) for key in ("ROW", "NEEDLE", "GAP", "FAR", "SAY", "SAY_LEAST"))
ABILITY_W, ABILITY_GAP = number("AbilityController", "CARD_WIDTH"), number("AbilityController", "CARD_GAP")
ABILITY_H = PANEL["RowHeightTouch"]
ABILITY_STACK = 2 * (ABILITY_H + ABILITY_GAP) - ABILITY_GAP
# Where the words of a card with a colour down its side start: eight clear of the colour.
STRIPED = SHAPE["StripeInset"] + SHAPE["StripeWidth"] + 8
ABILITY_TOP = number("AbilityController", "CARD_TOP")
BAR_W = number("AbilityController", "BAR_WIDTH")
SECONDS_SIZE = LARGE
PROMPT_W, PROMPT_H, KEY_BOX = (number("PromptController", key) for key in ("PROMPT_WIDTH", "PROMPT_HEIGHT", "KEY_BOX"))
TOUCH_PAD, TOUCH_TEXT_MIN = number("PromptController", "TOUCH_PAD"), number("PromptController", "TOUCH_TEXT_MIN")
# While a hold runs: along the foot of a thumb's plate and inside it, or right under the words where there is no plate.
HOLD_BAR, HOLD_FOOT = number("PromptController", "PROGRESS_HEIGHT"), number("PromptController", "PROGRESS_FOOT")
KEY_PAD, LOSS_DROP, LOSS_LIFT = (number("PromptController", key) for key in ("KEY_PAD", "LOSS_DROP", "LOSS_LIFT"))
# The message wheel's plates: (what one says, its middle from the wheel's, its width), clockwise from the top.
PHRASES = re.findall(r'^\ttable\.freeze\(\{ label = "([^"]+)", line = ', source("CalloutConfig"), re.M)
WHEEL_EDGE = SHAPE["Edge"] * 2
CAPTION_FOOT = MARGIN + LAYOUT["ItemSlotSize"] + GAP * 3
CAPTION_W, CAPTION_MIN = number("SubtitleController", "LINE_WIDTH"), number("SubtitleController", "LINE_MIN_WIDTH")
BOX_MIN, ROW_BOX_MIN, ROW_INSET, COUNT_GAP = (
    number("LastLightController", key) for key in ("BOX_MIN", "ROW_BOX_MIN", "ROW_INSET", "COUNT_GAP"))
RAIL_H = HEADING + 2 + 2 + 1 + TINY + 1 + 3 + RUN["FuseHeight"] + 2 + SMALL
WALRUS_W, WALRUS_H = number("WalrusController", "PANEL_WIDTH"), number("WalrusController", "PANEL_HEIGHT")
WALRUS_FOOT, WALRUS_LOW = MARGIN + number("WalrusController", "BOTTOM_LIFT"), number("WalrusController", "PANEL_HEIGHT_LOW")


# PICK A LOADOUT's cards: a loadout as it comes, one with the longest names there are, and one whose own name is as long
# as a player can make it.
LOADOUTS, NAME_MOST = (int(re.search(r"^LoadoutConfig\.%s = (\d+)" % key, source("LoadoutConfig"), re.M).group(1))
                       for key in ("MaxLoadouts", "MaxNameLength"))
ROSTER = re.findall(r'displayName = "([^"]+)",(?:(?!displayName).)*?\bslot = Enums\.Slot\.(\w+)', source("WeaponConfig"), re.S)
LONGEST = [max((name.upper() for name, slot in ROSTER if slot == wanted), key=lambda name: text_width(name, SMALL, "body"))
           for wanted in ("Primary", "Secondary", "Melee")]
OWNED = (("LOADOUT 1", "UMP-45", "M1911A1", "COMBAT KNIFE"), ("LOADOUT 2", *LONGEST),
         ("M" * NAME_MOST, "KRISS VECTOR .45", "M1911A1", "FIRE AXE"))
BADGE_W, LOADOUT_GAP, FOOTER_GAP, TYPE_SLACK = (
    number("LoadoutController", key) for key in ("BADGE_WIDTH", "CARD_GAP", "FOOTER_GAP", "TYPE_SLACK"))
PICKER_HINTS = {"touch": ("TAP TO CHOOSE",), "mouse": ("◄ ►  CHOOSE      ENTER  CONFIRM", "ENTER  CONFIRM"), "pad": ()}


def status_rows(shape):
    """The lines of the card of somebody down, and its bar: {which: (from its top, how tall, its type or how wide)}."""
    text = re.search(r"^local %s = table\.freeze\(\{(.*?)^\}\)" % shape, source("OverlayController"), re.M | re.S)
    rows = re.findall(r"(\w+) = table\.freeze\(\{ y = (\d+), tall = (\d+), (?:size = TEXT\.|across = )(\w+) \}\)",
                      text.group(1))
    return {row: (float(y), float(tall), TEXT.get(last) or float(last)) for row, y, tall, last in rows}


STATUS_FULL, STATUS_SHORT = status_rows("STATUS_FULL"), status_rows("STATUS_SHORT")

# What a panel has inside it, full and slim (HudController's PANEL_SHAPE): the name's line, its height and type, the
# bar and what is under it, and what is left of all that and right of it.
PANEL_FULL = dict(nameY=3, line=18, text=BODY, bar=LAYOUT["HealthBarHeight"], foot=8, left=STRIPED, right=12)
PANEL_SLIM = dict(nameY=2, line=16, text=SMALL, bar=6, foot=4, left=STRIPED, right=12)
# The most the word on the right may take of either, the least kept for one, and what is between it and the name.
PANEL_WORD, LEAST_WORD, BETWEEN = 96, number("TeamPanel", "LEAST_WORD"), number("TeamPanel", "BETWEEN")

# The team and the word on each panel (UI/TeamPanel), you first and then by their numbers, which is from the top of the
# stack down to you: the longest name there is beside the longest thing anybody can hold, and two in trouble.
TEAM = (("NICK", "", "dim"), ("XX_SHADOWHUNTER_2011", "CLASSIC ROCKET LAUNCHER", "dim"), ("ROCHELLE", "UP IN 3", "accent"),
        ("ELLIS", "CHARGER", "danger"))
# A row of the feed as it is said: who, with what, a headshot or not, and whom.
FEED = (("XX_SHADOWHUNTER_2011", "CLASSIC ROCKET LAUNCHER", True, "CHARGER"), ("NICK", "AK-47", False, "HUNTER"),
        ("ROCHELLE", "KRISS VECTOR .45", True, "SMOKER"), ("ELLIS", "", False, "XX_SHADOWHUNTER_2011"),
        ("NICK", "TACTICAL SHOTTY", False, "BOOMER"))
LONGEST_REFUSAL = "COLLECT THE THIRD CLUE FIRST — HANDWRITTEN NOTE"


# ── the screen as this tree draws it ────────────────────────────────────────
SETTLED = {}


class Hud:
    """Every piece on screen `s` in situation `at` (see `situations`)."""

    small = staticmethod(small_text)

    def __init__(self, s, at, strip=None):
        self.s, self.at = s, at
        self.cx, self.cy = s.width / 2, s.height / 2
        self.strip = strip or self.settle(self.arrivals())

    @classmethod
    def all(cls, s, at):
        """This screen, once for every way its strip can come to rest."""
        key = (cls, s.name, at["name"])
        if key not in SETTLED:
            hud = cls(s, at)
            strips = [hud.settle(order) for order in permutations(hud.arrivals())]
            SETTLED[key] = list({strip.rest(): strip for strip in reversed(strips)}.values())
        return [cls(s, at, strip) for strip in SETTLED[key]]

    # the strip ---------------------------------------------------------------
    def block_top(self):
        return block_top(self.s)

    def reserved(self):
        block = self.at["block"]
        tall = LABEL_H if block == "label" else LABEL_H + GAP + CLOCK_H if block == "clock" else BLOCK_H
        return self.block_top() + tall

    def strip_start(self, top, across):
        return strip_top(self.s, top, across)

    def event_words(self):
        name = self.at["event"]
        if strip_floor(self.s)[2] * 2 >= EVENT_W:
            return f"■ RANDOM EVENT ■  {name}", EVENT_W
        return name, text_width(name, BODY, "head") + EVENT_PAD * 2

    def counter(self):
        """How wide the bonus's counter is, and (how far in its ends are, whether BONUS is on it, where the count's
        middle is): layCounter. Its box is measured on DONE, wider than any time the clock shows."""
        room, word = strip_floor(self.s)[2] * 2, math.ceil(text_width("BONUS", BODY, "head")) + COUNTER_GAP
        if room >= EVENT_W:
            return EVENT_W, (EVENT_PAD, True, EVENT_W / 2)
        count, clock = math.ceil(text_width(self.at["bonus"], BODY, "head")), math.ceil(text_width("DONE", BODY, "body"))
        wide = COUNTER_PAD + count + COUNTER_GAP + clock + COUNTER_PAD
        worded = wide + word <= room
        wide += word if worded else 0
        return wide, (COUNTER_PAD, worded, wide - (COUNTER_PAD + clock + COUNTER_GAP + count / 2))

    def place_event(self, strip):
        """EventController's place, for either of the two things its banner can have on it."""
        s, at = self.s, self.at
        width = self.counter()[0] if at["bonus"] else self.event_words()[1]
        strip.aside("Event", "Counter", bool(at["bonus"]) and s.short and not (at["fought"] and strip.fits(
            "Event", EVENT_H, width, *strip_floor(s), counted="Objective")))
        strip.set("Event", EVENT_H, width)

    def arrivals(self):
        """What comes up in the strip in whatever order the round has it. The objective and the towers are there first."""
        at = self.at
        return [name for name in ("Boss", "Spectate", "Event", "Notice", "Focus") if (
            at["countdown"] and self.s.short if name == "Focus" else at["event"] or at["bonus"] if name == "Event"
            else at[{"Spectate": "watch"}.get(name, name.lower())])]

    def settle(self, order):
        """The strip once everything in `order` has come up, one after another."""
        s, at, up = self.s, self.at, set()
        strip = Strip(self.reserved(), self.strip_start)
        strip.listeners = [lambda: self.place_objective(strip), lambda: self.towers_told() and self.place_card(strip),
                           lambda: self.place_notice(strip, "Notice" in up), lambda: "Event" in up and self.place_event(strip)]
        try:
            strip.announce()
            for name in order:
                up.add(name)
                if name == "Boss":
                    strip.set("Boss", BOSS_H, BOSS_W)
                elif name == "Spectate":
                    strip.set("Spectate", self.watch_height() + (GAP + LEAVE_H if at["watch"] == "leave" else 0), WATCH_W)
                elif name == "Focus":
                    strip.aside("Objective", "Focus", True)
                else:
                    strip.announce()
        except RecursionError:
            complain(f"{s.name}, {at['name']}: the strip never settles; two of its pieces keep moving each other")
        return strip

    def towers_told(self):
        return self.at["campaign"]

    def place_card(self, strip):
        """The Campaign card, in the objective line's place and as wide as what it says."""
        strip.aside("Objective", "Campaign", True)
        strip.card = fit_card(self.s, strip, self.at["campaign"])
        strip.set("Campaign", card_height(strip.card["rows"]), strip.card["width"])

    def place_objective(self, strip):
        s, at = self.s, self.at
        claimed = OBJECTIVE_H if at["objective"] else 0
        room = strip_room(s, strip.top("Objective") + OBJECTIVE_H, OBJECTIVE_W)
        size = fit_text(at["objective"], "head", room, BODY, SMALL) if s.short else BODY
        strip.objective, strip.objective_bar = size, min(OBJECTIVE_BAR, room)
        width = text_width(at["objective"], size, "head")
        if at["progress"]:
            width = max(width, strip.objective_bar)
        strip.set("Objective", claimed, width)
        strip.aside("Objective", "Room",
                    s.short and claimed > 0 and not strip.fits("Objective", claimed, width, *strip_floor(s)))

    def place_notice(self, strip, up):
        s, words = self.s, self.at["notice"] if up else ""
        if not s.short:
            return
        room = strip_room(s, strip.top("Notice") + NOTICE_LINE, OBJECTIVE_W)
        size = strip.notice = fit_text(words, "head", room, LARGE, SMALL)
        width = text_width(words, size, "head")
        strip.set("Notice", NOTICE_LINE if words else 0, width)
        strip.aside("Event", "Notice", bool(words) and not strip.fits(
            "Notice", NOTICE_LINE, width, *strip_floor(s), counted="Event"))

    # the middle --------------------------------------------------------------
    def block(self):
        top, at = self.block_top(), self.at
        yield Piece("wave block").text(self.told() or at["label"], SMALL, "head", self.cx, top + 2, "centre", "dim")
        if at["block"] == "label":
            return
        clock_top = top + LABEL_H + GAP
        piece = Piece("wave clock").text(at["clock"], HEADING, "body", self.cx, clock_top + 2, "centre")
        if at["block"] == "full":
            foot = top + BLOCK_H - MODIFIER_H
            piece.panel(self.cx - PIPS_W / 2, foot - PIP_H, PIPS_W, PIP_H, 0, "pips")
            if at["modifier"]:
                size = self.modifier_size()
                piece.text(at["modifier"], size, "head", self.cx, foot + (MODIFIER_H - size) / 2, "centre", "accent")
        yield piece

    def modifier_size(self):
        return small_text(self.s)

    def cards_in_strip(self):
        at, strip, cx, short = self.at, self.strip, self.cx, self.s.short
        if strip.claim("Boss"):
            top = strip.top("Boss")
            yield (Piece("boss bar").text("TANK", SMALL, "head", cx - BOSS_W / 2, top + 1)
                   .text("4120 / 6000", SMALL, "body", cx + BOSS_W / 2, top + 1, "right")
                   .panel(cx - BOSS_W / 2, top + BOSS_H - 10, BOSS_W, 10, STROKE, "health"))
        if strip.claim("Spectate"):
            top = strip.top("Spectate")
            piece = Piece("spectate card").panel(cx - WATCH_W / 2, top, WATCH_W, self.watch_height())
            piece.text("SPECTATING  XX_SHADOWHUNTER_2011", BODY, "head", cx, top + 6, "centre", "accent")
            size = self.watch_hint()
            line = top + WATCH_H - WATCH_FOOT - size + 1
            piece.text("TAP THE ARROWS TO CHANGE", size, "body", cx, line, "centre", "dim")
            if self.watch_height() > WATCH_H:
                piece.text("BACK WHEN THE WAVE ENDS \u00b7 2 LIVES LEFT", size, "body", cx, line + WATCH_BACK, "centre")
            yield piece
            if at["watch"] == "leave":
                yield (Piece("leave button", taps=True).panel(cx - LEAVE_W / 2, top + WATCH_H + GAP, LEAVE_W, LEAVE_H)
                       .text("FIND ANOTHER SERVER", SMALL, "head", cx, top + WATCH_H + GAP + LEAVE_H / 2 - 7, "centre"))
        if strip.claim("Objective"):
            top = strip.top("Objective")
            size = strip.objective
            piece = Piece("objective").text(at["objective"], size, "head", cx, top + (20 - size) / 2, "centre", "accent")
            if at["progress"]:
                piece.panel(cx - strip.objective_bar / 2, top + 22, strip.objective_bar, OBJECTIVE_LINE, 0, "accent")
            yield piece
        if strip.claim("Campaign"):
            yield self.campaign_card(strip.top("Campaign"))
        if strip.claim("Event") and at["bonus"]:
            top, (w, (pad, worded, middle)) = strip.top("Event"), self.counter()
            left, line = cx - w / 2, top + (EVENT_H - BODY) / 2
            piece = Piece("bonus counter").panel(left, top, w, EVENT_H, None, "warning")
            if worded:
                piece.text("BONUS", BODY, "head", left + pad, line, "left", "accent")
            piece.text(at["bonus"], BODY, "head", left + middle, line, "centre")
            yield piece.text("DONE" if at["notice"] else "0:41", BODY, "body", left + w - pad, line, "right", "dim")
        elif strip.claim("Event"):
            top = strip.top("Event")
            words, w = self.event_words()
            yield (Piece("event banner").panel(cx - w / 2, top, w, EVENT_H, None, "warning")
                   .text(words, BODY, "head", cx, top + (EVENT_H - BODY) / 2, "centre", "warning"))

    def campaign_card(self, top):
        """The sentence with what stands beside it; then, unless that is all there is room for, the line under it, the
        route (a row of its own, or on a phone the head of that line) and the bar at the foot."""
        said, card, cx = self.at["campaign"], self.strip.card, self.cx
        rows, w, short = card["rows"], card["width"], card["rows"] is not CARD_FULL
        piece = Piece("Campaign card").panel(cx - w / 2, top, w, card_height(rows), CARD_EDGE)
        x, middle = cx - card["across"] / 2, top + rows["top"] + rows["say"] / 2
        if said["pointing"]:
            piece.panel(x, middle - CARD["Needle"] / 2, CARD["Needle"], CARD["Needle"], 0, "accent")
            x += CARD["Needle"] + CARD["Gap"]
        piece.text(said["say"], card["say"], "head", x, middle - card["say"] / 2, "left", "accent" if said["stamp"] else "text")
        x += text_width(said["say"], card["say"], "head") + CARD["Gap"]
        if card["measured"]:
            size = CARD["FarSizePhone" if short else "FarSize"]
            piece.text(said["figure"], size, "body", x, middle - size / 2, "left", "accent")
            x += text_width(said["figure"], size, "body") + CARD["Gap"]
        for dot in range(said["dots"]):
            piece.panel(x + dot * (CARD["Dot"] + CARD["DotGap"]), middle - CARD["Dot"] / 2, CARD["Dot"], CARD["Dot"], 1, "accent")
        if rows["sub"] <= 0:
            return piece
        second = top + rows["top"] + rows["say"]
        piece.text(said["sub"], card["sub"], "body", cx - w / 2 + card["left"] + card["route"],
                   second + (rows["sub"] - card["sub"]) / 2, "left", "dim")
        # Five towers' pips and the mast's.
        pitch = CARD["Pip"] + CARD["PipGap"]
        wide, left, y = 6 * pitch - CARD["PipGap"], cx - w / 2 + card["left"], second + rows["sub"] / 2
        if not short:
            # The title and the count are the towers' own, and stand down for the finale.
            title, count = ("LIGHT TOWERS", "3/5") if self.at["block"] != "clock" else ("", "")
            before, after = (8 + text_width(words, SMALL, face) if words else 0
                             for words, face in ((title, "head"), (count, "body")))
            left, y = cx - (before + wide + after) / 2 + before, second + rows["sub"] + rows["row"] / 2
            if title:
                piece.text(title, SMALL, "head", left - before, y - SMALL / 2, "left", "dim")
                piece.text(count, SMALL, "body", left + wide + 8, y - SMALL / 2, "left", "dim")
        for tower in range(6) if card["routed"] else ():
            piece.panel(left + tower * pitch, y - CARD["Pip"] / 2, CARD["Pip"], CARD["Pip"], 0, "health" if tower < 3 else "raised")
            if tower < 5:
                piece.text(str(tower + 1), TINY, "body", left + tower * pitch + CARD["Pip"] / 2, y - TINY / 2, "centre")
        return piece.panel(cx - w / 2 + CARD["Side"], top + card_height(rows) - (rows["foot"] + CARD["Bar"]) / 2,
                           w - CARD["Side"] * 2, CARD["Bar"], 1, "accent")

    def watch_hint(self):
        return small_text(self.s)

    def watch_height(self):
        """Somebody dead has a third line. Somebody who came late has a button instead."""
        return WATCH_H + (WATCH_BACK if self.at["watch"] == "card" else 0)

    def notice(self):
        s, words = self.s, self.at["notice"]
        if not words:
            return
        if self.strip.claim("Notice"):
            size, top = self.strip.notice, self.strip.top("Notice")
            # Words too long for one line even at the smallest size wrap into two of those, which are no taller.
            lines = break_lines(words, size, "head", strip_room(s, top + NOTICE_LINE, OBJECTIVE_W) + 4)
            if len(lines) * size > NOTICE_LINE:
                complain(f"{s.name}: {words!r} takes {len(lines)} lines of the strip at {size:g}")
            piece, top = Piece("notice"), top + (NOTICE_LINE - len(lines) * size) / 2
            for index, line in enumerate(lines):
                piece.text(line, size, "head", self.cx, top + index * size, "centre", "danger")
            yield piece
        else:
            yield self.tall_notice(words, over_crosshair(s, s.height * T["NoticeY"]))

    def tall_notice(self, words, foot):
        """In its box over the crosshair, TextScaled to at most Heading in REAL px."""
        s = self.s
        size = fit_text(words, "head", s.width - 2 * MARGIN, min(36, math.floor(30 / s.factor)), 12)
        top = foot - 36 + (36 - size) / 2
        return Piece("notice").text(words, size, "head", self.cx, top, "centre", "danger")

    def countdown_place(self):
        return countdown(self.s, self.strip.bottom(), not self.at["watch"])

    def caption_of(self):
        """The words over the number. The team's count is with them where there is no room for its row."""
        caption = self.at["countdown"][0]
        return f"{caption} 3/4" if self.at["light"] and not self.has_row() else caption

    def told(self):
        """What the block's line says instead of its own, where the strip leaves the countdown no room at all."""
        if not self.at["countdown"]:
            return ""
        (caption, seconds, _), (_, _, _, _, largest, captioned, _) = self.at["countdown"], self.countdown_place()
        if self.at["light"]:  # the last wave's clock is right under the line, and is the same one
            return "" if captioned and largest > 0 else self.caption_of()
        return "" if largest > 0 else f"{'NEXT WAVE IN' if caption == 'BRACE' else caption} {seconds}"

    def countdown(self):
        _, seconds, tense = self.at["countdown"]
        caption = self.caption_of()
        centre, height, caption_top, number_at, largest, captioned, swell = self.countdown_place()
        size = min(TITLE if tense else DISPLAY, largest)
        if size <= 0:
            return
        kick = 1 + clamp(swell, 0, PUNCH_TENSE if tense else PUNCH_CALM)
        top = centre - height / 2
        piece = Piece("countdown")
        if captioned:
            self.swollen(piece, caption, SMALL, "head", top + caption_top + (CAPTION_BOX - SMALL) / 2, centre, kick, "dim")
        self.swollen(piece, str(seconds), size, "body", top + number_at - size / 2, centre, kick,
                     "danger" if tense else "accent", T["DIGIT_TOP"], T["DIGIT_FOOT"])
        yield piece

    def swollen(self, piece, words, size, face, top, centre, kick, colour, ink_top=0.0, ink_foot=1.0):
        """A centred line inside the countdown's frame, at the size a tick's punch swells it to about the
        frame's middle. The digits' shape is their ink, which leaves the top and foot of their line empty."""
        w = text_width(words, size, face) * kick
        y0, y1 = (centre + (edge - centre) * kick for edge in (top + size * ink_top, top + size * ink_foot))
        piece._add(("text", words, size, face, self.cx - w / kick / 2, top, colour), (self.cx - w / 2, y0, self.cx + w / 2, y1))

    def light_size(self):
        s = self.s
        most = (LAST["BoxWidthCompact"], LAST["BoxHeightCompact"]) if s.short else (LAST["BoxWidth"], LAST["BoxHeight"])
        return light_box(s, self.strip.bottom(), self.countdown_place()[0], *most)

    def has_row(self):
        return not self.s.short and self.light_size()[1] >= ROW_BOX_MIN

    def light(self):
        """The IN THE LIGHT box round the countdown, and the team's row in a tall one."""
        centre, (width, height) = self.countdown_place()[0], self.light_size()
        if height >= BOX_MIN:
            yield Piece("light box", "frame").panel(self.cx - width / 2, centre - height / 2, width, height, 0, "round")
        if self.has_row():
            yield self.team_row(centre + height / 2 - ROW_INSET)

    def team_row(self, y):
        wide = 4 * LAST["PipWidth"] + 3 * LAST["PipGap"]
        return (Piece("team row").panel(self.cx - wide / 2, y - LAST["PipHeight"] / 2, wide, LAST["PipHeight"], 0, "pips")
                .text("3/4", SMALL, "head", self.cx + wide / 2 + COUNT_GAP, y - SMALL / 2, "left", "dim"))

    def crosshair(self):
        half = CROSSHAIR["Thickness"] / 2
        yield (Piece("crosshair").panel(self.cx - half, self.cy - REACH, half * 2, REACH * 2, 0, "cross")
               .panel(self.cx - REACH, self.cy - half, REACH * 2, half * 2, 0, "cross"))

    def earned(self):
        words, size = "+$1,250", LARGE
        if self.s.short:
            piece = Piece("earned money")
            piece.text(words, size, "body", self.cx - EARN["Beside"], self.cy + EARN["Below"] - size / 2, "right", "accent")
            yield self.climbing(piece, EARN["Climb"])
        else:
            yield self.tall_earned(words, size)

    def climbing(self, piece, how_far):
        x0, y0, x1, y1 = piece.shapes[0]
        return piece._add(("climb",), (x0, y0 - how_far, x1, y1))

    def tall_earned(self, words, size, under=None):
        # From the floor, and dead, it climbs to under the card that is in its place, but for a thumb: that card is lower.
        if under is None:
            under = 104 if (self.at["status"] or self.at["watch"] == "card") and not self.s.touch else 0
        piece = Piece("earned money")
        piece.text(words, size, "body", self.cx, self.s.height * EARN_Y + under - size / 2, "centre", "accent")
        return self.climbing(piece, EARN_RISE)

    def status(self):
        """The card of somebody down, hanging or dead: what has happened, what is coming about it, a word of warning
        and the bar of whoever is helping (OverlayController)."""
        s, (title, line, warning, helped) = self.s, self.at["status"]
        shape = STATUS_SHORT if s.short else STATUS_FULL
        left, right, top = status_room(s)
        width, rows = shape["bar"][2], []
        for row, words, face, tone in (("title", title, "stencil", "danger"), ("line", line, "body", "dim"),
                                       ("warning", warning, "head", "danger")):
            y, tall, most = shape[row]
            size = fit_text(words, face, right - left, most, TINY)
            width = max(width, 2 * math.ceil(text_width(words, size, face) / 2))
            rows.append((words, size, face, top + y + (tall - size) / 2, tone))
        if width > right - left:
            complain(f"{s.name}: the card of somebody down is {width:.0f} wide in its room of {right - left:.0f}")
        lines = [*(shape[row] for row in ("title", "line", "warning")), (shape["bar"][0], 0, 0)]
        if any(size > tall or y + tall > below[0] for (y, tall, size), below in zip(lines, lines[1:])):
            complain(f"{s.name}: the lines of the card of somebody down run into each other")
        yield self.status_card(shape, middle_of(s, left, right, width), top, rows, helped)

    def status_card(self, shape, middle, top, rows, helped):
        piece = Piece("status card")
        for words, size, face, y, tone in rows:
            if words:
                piece.text(words, size, face, middle, y, "centre", tone)
        if helped:
            y, tall, across = shape["bar"]
            piece.panel(middle - across / 2, top + y, across, tall, 0, "accent")
        return piece

    def run(self):
        """KillRun's rail: another file's, and here because it stands beside the crosshair."""
        yield (Piece("kill run").text("27", HEADING, "head", self.cx + RUN["RailOffset"], self.cy - RAIL_H / 2)
               .panel(self.cx + RUN["RailOffset"], self.cy - RAIL_H / 2, RUN["RailWidth"], RAIL_H, 0, "none"))

    def prompt(self):
        s, words, loss = self.s, self.at["prompt"], self.at["loss"]
        left, right, top = prompt_room(s)
        if not s.touch:
            if s.short:
                yield self.keyed_prompt(top, min(PROMPT_W, right - left), PROMPT_H, KEY_BOX, HOLD_BAR, SMALL)
            else:
                yield self.keyed_prompt(s.height * 0.63 - PROMPT_H / 2, PROMPT_W, PROMPT_H, KEY_BOX, HOLD_BAR)
            return
        room = right - left - TOUCH_PAD * 2
        size = fit_text(words, "head", room, LARGE, TOUCH_TEXT_MIN)
        wide = max(text_width(words, size, "head"), text_width(loss, SMALL, "head"))
        if wide > room:
            complain(f"{s.name}: the prompt {words!r} is wider than its room of {room:.0f} at {size:g}")
        width = min(wide, room) + TOUCH_PAD * 2
        middle = middle_of(s, left, right, width)
        centre = top + T["PromptHeight"] / 2 - (LOSS_LIFT if loss else 0)
        piece = Piece("prompt", "prompt", taps=True).panel(middle - width / 2, top, width, T["PromptHeight"], None, "raised")
        piece.text(words, size, "head", middle, centre - size / 2, "centre")
        self.loss(piece, middle, centre, "centre")
        if self.at["holding"]:
            piece.panel(middle - width / 2 + TOUCH_PAD, top + T["PromptHeight"] - HOLD_FOOT - HOLD_BAR, width - TOUCH_PAD * 2,
                        HOLD_BAR, 0, "accent")
        yield piece

    def loss(self, piece, x, centre, align):
        """The smaller line under a prompt's words, about their middle: what taking this puts on the floor."""
        words, size = self.at["loss"], SMALL
        if words:
            piece.text(words, size, "head", x, centre + LOSS_DROP - size / 2, align, "dim")
            line, under = piece.shapes[-2], piece.shapes[-1]
            if line[3] > under[1] + 1e-6 or (self.s.touch and under[3] > piece.shapes[0][3] - STROKE):
                complain(f"{self.s.name}: the prompt's second line, {words!r}, is not clear of the first or of its plate")

    def keyed_prompt(self, top, w, h, key, bar, smallest=22):
        """With a key to press: the glyph's box and the words after it, the two of them in the middle together, no wider
        than `w`, and the hold's bar as long as they are."""
        words = self.at["prompt"].replace("TAP TO ", "PRESS  ").replace("HOLD TO ", "HOLD  ")
        box = max(math.ceil(text_width(self.at["key"], BODY, "head")) + KEY_PAD * 2, key)
        size = fit_text(words, "head", w - box - 12, 22, smallest)
        wide = max(text_width(words, size, "head"), text_width(self.at["loss"], SMALL, "head"))
        w = box + 12 + math.ceil(wide)
        left = self.cx - w / 2
        piece = Piece("prompt").panel(left, top + (h - key) / 2, box, key, None, "key")
        piece.text(words, size, "head", left + box + 12, top + (h - size) / 2)
        self.loss(piece, left + box + 12, top + h / 2, "left")
        return piece.panel(left, top + h - bar, w, bar, 0, "accent") if self.at["holding"] else piece

    def wheel(self):
        """The message wheel while PING is held. Every plate is drawn as it stands and measured as large as it gets."""
        s, turn = self.s, 2 * math.pi / len(PHRASES)
        lit, plates = WHEEL["LitScale"], []
        for index, words in enumerate(PHRASES):
            plates.append((words, math.sin(index * turn) * WHEEL["RadiusX"], -math.cos(index * turn) * WHEEL["RadiusY"],
                           math.ceil(text_width(words, BODY, "head") + WHEEL["PlatePad"] * 2)))
        reach_left, reach_right = (max((w / 2 + WHEEL_EDGE) * lit + side * x for _, x, _, w in plates) for side in (-1, 1))
        x, thumb = s.width / 2, None
        if s.touch:
            right, _, size = button(s, PAD_ENDS[0])
            x = min(x, s.width - right - size - T["RingHeld"] - WHEEL["Clear"] - reach_right)
            right, foot, size = button(s, "Ping" if ping_apart(s) else "Interact")
            thumb = (s.width - right - size / 2, s.height - foot - size / 2, size / 2 + T["RingHeld"])
        y = s.height / 2
        if self.at.get("holding") and not s.short:
            # Over the words of the hold, which stay up under it. A phone has no room for both, and they go.
            y = min(y, prompt_room(s)[2] - WHEEL["Clear"] - WHEEL["RadiusY"] - (WHEEL["PlateHeight"] / 2 + WHEEL_EDGE) * lit)
        x, y = math.floor(max(x, reach_left + WHEEL["Clear"])), math.floor(y)
        piece, tall = Piece("message wheel", "wheel"), WHEEL["PlateHeight"]
        size = small_text(s)
        wide, high = number("CalloutWheel", "HUB_WIDTH"), (size + number("CalloutWheel", "HUB_LEADING") + number("CalloutWheel", "HUB_PAD")) * 2
        piece.panel(x - wide / 2, y - high / 2, wide, high, 0)
        for index, words in enumerate(WHEEL_SAYS[s.scheme]):
            piece.text(words, size, "head", x, y + (index - 1) * size, "centre", "dim")
            if text_width(words, size, "head") > wide - 8:
                complain(f"{s.name}: the wheel's middle cannot hold {words!r}")
        for words, dx, dy, w in plates:
            left, top = x + dx - w / 2, y + dy - tall / 2
            half_w, half_h = (w / 2 + WHEEL_EDGE) * lit, (tall / 2 + WHEEL_EDGE) * lit
            box = (x + dx - half_w, y + dy - half_h, x + dx + half_w, y + dy + half_h)
            for other, ox, oy, ow in plates:
                if other != words and shape_gap(box, (x + ox - ow / 2 - STROKE, y + oy - tall / 2 - STROKE,
                                                      x + ox + ow / 2 + STROKE, y + oy + tall / 2 + STROKE)) < RINGS_APART:
                    complain(f"{s.name}: the wheel's {words!r}, lit, is on {other!r}")
            if thumb and shape_gap(box, thumb) < WHEEL["Clear"]:
                complain(f"{s.name}: the wheel's {words!r} is under the thumb that is choosing")
            piece._add(("panel", left, top, w, tall, STROKE, "panel"), box)
            piece.text(words, BODY, "head", x + dx, y + dy - BODY / 2, "centre")
        yield piece

    def barred(self):
        """Whether a placement's words are a bar in the prompt's place, and the prompt away."""
        return self.s.touch or self.s.short

    def placement(self):
        s = self.s
        if not self.barred():
            size = small_text(s)
            lines = SMALL + 6 + size + 2
            yield self.placement_lines(over_crosshair(s, s.height * 0.42 - 20 + lines) - lines, size)
            return
        left, right, top = prompt_room(s)
        if self.at["holding"]:
            top = under_prompt(s)
            if top is None:
                return  # on a phone it waits for the hold to end
        height = T["PromptHeight"]
        width = min(BAR_W, right - left)
        x = middle_of(s, left, right, width) - width / 2
        inset = PAD + (height if s.touch else 0)
        room = width - inset - (GAP if s.touch else PAD)
        hint = "TAP THE ABILITY BUTTON AGAIN TO PLACE IT" if s.touch else "AIM AND FIRE TO PLACE IT"
        lines = break_lines(hint, SMALL, "body", room)
        if len(lines) * SMALL > height - 8 - SMALL - 2:
            complain(f"{s.name}: the placement's hint does not fit its bar ({width:.0f} wide)")
        piece = Piece("placement", "prompt" if s.touch else "", taps=s.touch).panel(x, top, width, height, 0, "raised")
        if s.touch:
            piece.panel(x, top, height, height, None, "raised")
            piece.text("X", LARGE, "head", x + height / 2, top + 17, "centre")
        at, align = (x + inset, "left") if s.touch else (x + width / 2, "centre")
        piece.text("TURRET", SMALL, "head", at, top + 5, align, "accent")
        for index, line in enumerate(lines):
            piece.text(line, SMALL, "body", at, top + 4 + SMALL + 2 + index * SMALL, align, "dim")
        yield piece

    def placement_lines(self, top, size):
        """Over the crosshair, two lines of type and nothing behind them."""
        return (Piece("placement").text("TURRET", 14, "head", self.cx, top + 1, "centre", "accent")
                .text("AIM AND FIRE TO PLACE IT", size, "body", self.cx, top + 21, "centre", "dim"))

    def caption_width(self):
        side = max(max(PANEL_W, AMMO_W) + MARGIN + STROKE, self.s.stick_right + GAP)
        return max(min(CAPTION_W, self.s.width - side * 2), CAPTION_MIN)

    def caption(self):
        words = f"RADIO  {longest_caption()}"
        room = self.caption_width()
        lines = break_lines(words, BODY, "body", room)
        if len(lines) > 2:
            complain(f"{self.s.name}: a caption runs to {len(lines)} lines ({words!r}), and a third is in the prompt")
        piece = Piece("caption")
        for index, line in enumerate(reversed(lines)):
            piece.text(line, BODY, "body", self.cx, self.s.height - CAPTION_FOOT - (index + 1) * BODY, "centre")
        yield piece

    def loadout_place(self):
        above = self.strip.bottom()
        # The wave block by itself is narrow as low as this starts.
        reached = self.strip.beside(card_top(self.s) - GAP - STROKE, above) > 0
        return loadout(self.s, LOADOUTS, above if reached else 0, self.column_floor())

    def loadout(self):
        """PICK A LOADOUT, up for the first seconds of a round that is getting ready (LoadoutController)."""
        s, place, small = self.s, self.loadout_place(), small_text(self.s)
        left, top, gap, bar = place["left"], place["top"], place["gap"], T["PickerBar"]
        right, solid = left + place["width"], "solid" if s.short else "panel"  # over two cards on a phone
        piece = Piece("loadout card", "loadout", taps=True).panel(left, top, place["width"], place["height"], None, solid)
        piece.panel(left, top, place["width"] * 0.7, bar, 0, "accent")

        def heading(words, size, face, x, align, colour):
            piece.text(words, size, face, x, top + bar + (place["header"] - size) / 2, align, colour)
            return piece.shapes[-1]
        if place["header"]:
            said = heading("PICK A LOADOUT", BODY, "head", left + gap, "left", "text")
            clock = heading("14", LARGE, "body", right - gap, "right", "dim")
            edit = clock if place["edit"] else heading("EDIT", SMALL, "body", right - gap - 56, "right", "dim")
            if said[2] > edit[0] or edit[2] > clock[0] and edit is not clock:
                complain(f"{s.name}: the words in the loadout card's heading run into each other")

        card, tall = top + place["cardTop"], place["cardHeight"]
        cells = [(left + gap + index * (place["cardWidth"] + gap), place["cardWidth"]) for index in range(LOADOUTS)]
        for index, ((x, wide), owned) in enumerate(zip(cells, OWNED)):
            piece.panel(x, card, wide, tall, None, solid if index else "raised")
            self.loadout_card(piece, x + gap, card, place, small, index == 0, *owned)
        if place["edit"]:
            cells.append((right - gap - place["edit"], place["edit"]))
            piece.panel(right - gap - place["edit"], card, place["edit"], tall, None, solid)
            piece.text("EDIT", SMALL, "body", right - gap - place["edit"] / 2, card + (tall - SMALL) / 2, "centre", "dim")
        least = min(tall, *(wide for _, wide in cells))
        if s.touch and least < FINGER / s.factor - 1e-6:
            complain(f"{s.name}, {self.at['name']}: a finger has {least * s.factor:.0f} points of the loadout card to hit, "
                     f"under {FINGER}")

        if place["footer"]:
            room, line = place["width"] - gap * 2, top + place["height"] - (place["footer"] + small) / 2
            words, hint = f"KEEPING {'M' * NAME_MOST} IF YOU DO NOT CHOOSE", 0
            free = room - text_width(words, small, "body") * TYPE_SLACK - FOOTER_GAP
            for told in PICKER_HINTS[s.scheme]:
                if not hint and text_width(told, small, "body") * TYPE_SLACK <= free:
                    hint = text_width(told, small, "body") * TYPE_SLACK + FOOTER_GAP
                    piece.text(told, small, "body", right - gap, line, "right", "dim")
            piece.text(cut(words, small, "body", room - hint), small, "body", left + gap, line, "left", "dim")
        yield piece

    def loadout_card(self, piece, x, top, place, small, active, name, weapon, sidearm, melee):
        """The lines of one of its cards, from the top (layoutPickerCard)."""
        room, tall, y = place["cardWidth"] - place["gap"] * 2, place["cardHeight"], place["first"]

        def line(words, face, high, largest, wide, colour, wraps=True, under=0):
            nonlocal y
            size = fit_text(words, face, wide / TYPE_SLACK, largest, min(largest, SMALL))
            rows = break_lines(words, size, face, wide / TYPE_SLACK) if wraps else [words]
            left = tall - y
            if size * len(rows) > left or (size * len(rows) + under > left and high + under <= left):
                most = max(math.floor((tall - y) / size), 1) if words == weapon else 1
                rows = rows[:most - 1] + [" ".join(rows[most - 1:])]
            high = max(size * len(rows), high)
            shown, at = y + high <= tall, top + y + (high - size * len(rows)) / 2
            for index, row in enumerate(rows if shown else ()):
                piece.text(cut(row, size, face, wide), size, face, x, at + index * size, "left", colour)
            y += high
            return shown and all(text_width(row, size, face) <= wide for row in rows)

        badged = text_width(name, small, "body") * TYPE_SLACK + LOADOUT_GAP + BADGE_W <= room
        if badged and active:
            piece.text("ACTIVE", small, "body", x + room, top + y + (place["title"] - small) / 2, "right", "accent")
        line(name, "body", place["title"], small, room - LOADOUT_GAP - BADGE_W if badged else room, "accent", False)
        three = place["first"] + place["title"] + place["weapon"] + place["other"]
        if not line(weapon, "head", place["weapon"], BODY, room, "text") and tall >= three:
            complain(f"{self.s.name}, {self.at['name']}: the loadout card has no room for the whole of {weapon!r}")
        both = f"{sidearm}   ·   {melee}"
        if text_width(both, SMALL, "body") * TYPE_SLACK <= room:
            line(both, "body", place["other"], SMALL, room, "dim")
        else:
            line(sidearm, "body", place["other"], SMALL, room, "dim", under=place["other"])
            line(melee, "body", place["other"], SMALL, room, "dim")

    def walrus(self):
        """Over the captions; under a thumb on the floor beside the hotbar, and on a phone with a controller on the
        ammo panel."""
        s, x, w, h, foot = self.s, self.cx, WALRUS_W, WALRUS_H, WALRUS_FOOT
        if s.touch:
            right = s.width - MARGIN - (LAYOUT["HotbarSlotWidth"] * TILES + LAYOUT["ItemSlotGap"] * (TILES - 1))
            x, w = (s.stick_right + right) / 2, min(WALRUS_W, right - s.stick_right - (GAP + STROKE) * 2)
            h, foot = WALRUS_LOW, MARGIN
        elif s.short:
            x, w, h, foot = s.width - MARGIN - AMMO_W / 2, AMMO_W, WALRUS_LOW, pad_foot(s)
        yield (Piece("walrus panel").panel(x - w / 2, s.height - foot - h, w, h)
               .text("WALRUS", SMALL, "head", x - w / 2 + PAD, s.height - foot - h + 6, "left", "accent")
               .text("2:41", SMALL, "body", x + w / 2 - PAD, s.height - foot - h + 6, "right"))

    # the left column -----------------------------------------------------------
    def survivors(self):
        s, foot, up = self.s, panel_foot(self.s), 0
        for row in self.rows():
            height = panel_height(s, row == 0)
            y = s.height - foot - up - height
            shape = PANEL_SLIM if height < PANEL_H else PANEL_FULL
            yield self.survivor(row, y, height, shape, small_text(s))
            up += height + PANEL_GAP

    def rows(self):
        """Whose health bar is where, from the bottom up: you, and over you whoever has the highest number."""
        return [0, *range(self.at["survivors"] - 1, 0, -1)]

    def survivor(self, row, y, height, shape, small):
        piece = Piece("health bar" if row else "your health bar", "column").panel(MARGIN, y, PANEL_W, height)
        (name, status, tone), wide = TEAM[row], PANEL_W - shape["left"] - shape["right"]
        # The name has what the word beside it leaves (TeamPanel.fit), or in alpha61 what the longest one would have.
        word = math.ceil(text_width(status, small, "body")) if status else 0
        room = wide - shape.get("kept", clamp(word, LEAST_WORD, PANEL_WORD) + BETWEEN)
        name = cut(name, shape["text"], "head", room)
        status = cut(status, small, "body", PANEL_WORD)
        piece.text(name, shape["text"], "head", MARGIN + shape["left"],
                   y + shape["nameY"] + (shape["line"] - shape["text"]) / 2)
        if status:
            piece.text(status, small, "body", MARGIN + PANEL_W - shape["right"],
                       y + shape["nameY"] + (shape["line"] - small) / 2, "right", tone)
        bar_top = y + height - shape["foot"] - shape["bar"]
        return piece.panel(MARGIN + shape["left"], bar_top, wide, shape["bar"], 0, "health")

    def panel_top(self):
        n = self.at["survivors"]
        return self.s.height - panel_foot(self.s) - stack_height(self.s, n) - STROKE if n else None

    def cards_drawn(self):
        """Whether the ability cards are up: with a key to press, and never on touch."""
        return not self.s.touch and self.at["abilities"] > 0

    def ability_top(self):
        return self.s.height - ability_foot(self.s) - ABILITY_STACK

    def column_floor(self):
        tops = [self.s.height, self.panel_top()]
        if self.cards_drawn():
            tops.append(self.ability_top() - STROKE)
        return min(top for top in tops if top is not None)

    def orders_open(self):
        if not self.s.short:
            return True
        need = card_top(self.s) + ORDERS_H + GAP
        # Asked with the clue card as tall as it is under the header, which is what it was a moment ago.
        if self.at["clue"]:
            need += self.clue_layout(card_top(self.s) + HEADER_H)[1] + GAP
        return self.at["moment"] and need <= self.column_floor()

    def orders_bottom(self):
        top = card_top(self.s)
        return top + (ORDERS_H if self.orders_open() else HEADER_H) if self.at["orders"] else top

    def orders(self):
        s, small, w, top = self.s, small_text(self.s), card_width(self.s), card_top(self.s)
        yield self.order_card(top, w, small, self.orders_open(), PENDING_SHORT if s.short else SCRIP_W + 2)

    def order_card(self, top, w, small, open_, pending):
        x = MARGIN + PAD
        piece = Piece("orders card", "column").panel(MARGIN, top, w, ORDERS_H if open_ else HEADER_H)
        said = self.at["moment"] and not open_
        if said:
            words = "ORDER DONE · +350 XP · ◈ 50 PENDING"
            size = scaled(self.s, words, "head", w - PAD * 2, LEVEL_H, SMALL, TINY)
            if text_width(words, size, "head") > w - PAD * 2:
                complain(f"{self.s.name}: the orders card's header cannot hold {words!r}")
            piece.text(words, size, "head", x, top + PAD + (LEVEL_H - size) / 2, "left", "accent")
        else:
            right, figures = MARGIN + w - PAD, top + PAD + 2 + (LEVEL_H - small) / 2
            size = scaled(self.s, "LEVEL 100 +2", "head", LEDGER["LevelWidth"], LEVEL_H, SMALL, LEDGER["LevelMinText"])
            piece.text("LEVEL 100 +2", size, "head", x, top + PAD + (LEVEL_H - size) / 2)
            piece.text("+9,999 XP", small, "body", right - pending, figures, "right", "accent")
            piece.text("◈ 12345", small, "body", right, figures, "right", "accent")
            spans = [shape[0:3:2] for shape in piece.shapes[1:]]
            for one, other in zip(spans, spans[1:]):
                if one[1] > other[0] + 0.5:
                    complain(f"{self.s.name}: two figures in the orders card's header run into each other")
        piece.panel(x, top + PAD + LEVEL_H, w - PAD * 2, ORDER_BAR, 0, "accent")
        if open_:
            for index, (words, count) in enumerate((("KILL 8 SPECIAL INFECTED", "5 / 8"), ("SURVIVE A WHOLE ROUND", "0 / 1"),
                                                    ("GET 4 TEAMMATES BACK ON THEIR FEET", "DONE"))):
                y = top + PAD + LEVEL_H + ORDER_BAR + GAP + index * (ORDER_H + ORDER_GAP)
                piece.text(cut(words, small, "body", w - PAD * 2 - 52), small, "body", x, y + 1)
                piece.text(count, small, "body", MARGIN + w - PAD, y + 1, "right", "dim")
                piece.panel(x, y + ORDER_H - 4 - (ORDER_BAR - 1), w - PAD * 2, ORDER_BAR - 1, 0, "dim")
        return piece

    def clue_layout(self, below=None):
        """(top, height, lines, a refusal has the count's line too, what there is room for of the guide's lines)"""
        size = small_text(self.s)
        line = size + 2
        top = (self.orders_bottom() if below is None else below) + GAP
        room = self.column_floor() - GAP - STROKE - top
        lines = clamp(math.floor((room - TRACKER_HEAD - TRACKER_FOOT) / line), 0, TRACKER_LINES)
        height = min(TRACKER_H, room) if lines == TRACKER_LINES else TRACKER_HEAD + lines * line + TRACKER_FOOT
        guided = self.at["clue"] == "guide" and not self.at["refusal"]
        under = room - TRACKER_HEAD - TRACKER_FOOT
        both, bare = under >= CLUE_ROW + line, under < CLUE_ROW
        if guided and not both:
            height = (TRACKER_FOOT if bare else TRACKER_HEAD) + CLUE_ROW + TRACKER_FOOT
        return top, height, int(lines), self.at["refusal"] and lines < TRACKER_LINES, (both, bare) if guided else None

    def clue(self):
        top, height, lines, whole, guided = self.clue_layout()
        size, w = small_text(self.s), card_width(self.s)
        if guided:
            yield self.guide_card(top, w, height, size, *guided)
            return
        lines_open = math.floor((height - TRACKER_FOOT * 2) / (size + 2)) if whole else lines
        yield self.clue_card(top, w, height, size, whole, lines_open)

    def guide_card(self, top, w, height, size, both, bare):
        """The same card with what comes next on it (UI/ClueLine), at the longest it can say."""
        piece, left, wide = Piece("clue card", "column").panel(MARGIN, top, w, height), MARGIN + PAD, w - PAD * 2
        if not bare:
            piece.text(f"{LOOT['Title']}  2/4", BODY, "head", left, top + 6 + 1, "left", "accent")
        room = wide - CLUE_NEEDLE - CLUE_GAP - text_width("888m", CLUE_FAR, "head") - CLUE_GAP
        for say, sub in LOOT_SAYS:
            if text_width(say, CLUE_LEAST, "head") > room:
                complain(f"{self.s.name}: {say} does not fit beside how far it is")
            if both and text_width(sub, size, "body") > wide:
                complain(f"{self.s.name}: {sub} is cut on the clue card")
        say, sub = max(LOOT_SAYS, key=lambda two: text_width(two[0], CLUE_SAY, "head"))
        y, tall = top + (TRACKER_FOOT if bare else TRACKER_HEAD), fit_text(say, "head", room, CLUE_SAY, CLUE_LEAST)
        piece.panel(left, y + (CLUE_ROW - CLUE_NEEDLE) / 2, CLUE_NEEDLE, CLUE_NEEDLE, 0, "accent")
        piece.text(say, tall, "head", left + CLUE_NEEDLE + CLUE_GAP, y + (CLUE_ROW - tall) / 2)
        piece.text("888m", CLUE_FAR, "head", left + wide, y + (CLUE_ROW - CLUE_FAR) / 2, "right", "accent")
        if both:
            piece.text(sub, size, "body", left, y + CLUE_ROW + 1, "left", "dim")
        return piece

    def clue_card(self, top, w, height, size, whole, lines_open):
        piece = Piece("clue card", "column").panel(MARGIN, top, w, height)
        if not whole:
            piece.text("CLUES  2/4", BODY, "head", MARGIN + PAD, top + 6 + 1, "left", "accent")
        words = LONGEST_REFUSAL if self.at["refusal"] else "FIND THE THIRD CLUE: SECURITY REPORT"
        said = break_lines(words, size, "body", w - PAD * 2)
        if self.at["refusal"] and len(said) > lines_open:
            complain(f"{self.s.name}: a refusal needs {len(said)} lines of the clue card and has {lines_open}")
        for index, words in enumerate(said[:lines_open]):
            y = top + (TRACKER_FOOT if whole else TRACKER_HEAD) + index * size
            piece.text(words, size, "body", MARGIN + PAD, y, "left", "danger" if self.at["refusal"] else "dim")
        return piece

    def ability_cards(self):
        if not self.cards_drawn():
            return
        top, small = self.ability_top(), small_text(self.s)
        for index in range(self.at["abilities"]):
            yield self.ability_card(index, top + index * (ABILITY_H + ABILITY_GAP), small)

    def ability_card(self, index, y, small, key=None):
        words = (("TURRET", "42s", "Z"), ("CRYO BLAST", "READY", "X"))[index]
        if self.s.scheme == "pad":
            words = (*words[:2], "VIEW+" + "XY"[index])
        words = (*words[:2], key or words[2])
        taken = math.ceil(text_width(words[2], small, "body")) + GAP
        if text_width(words[0], small, "head") > ABILITY_W - STRIPED - PAD - taken:
            complain(f"{self.s.name}: {words[0]!r} is cut short beside {words[2]!r} on its card")
        return (Piece("ability card", "column").panel(MARGIN, y, ABILITY_W, ABILITY_H)
                .text(words[0], small, "head", MARGIN + STRIPED, y + ABILITY_TOP + 1)
                .text(words[1], BODY, "body", MARGIN + STRIPED, y + ABILITY_TOP + small + 4)
                .text(words[2], small, "body", MARGIN + ABILITY_W - PAD, y + ABILITY_TOP + 1, "right", "dim"))

    # the corners ---------------------------------------------------------------
    def feed_shape(self):
        """(rows, how wide)"""
        s = self.s
        rows = FEED_MAX
        if s.touch:
            up = self.at["abilities"] > 0 and not self.at["watch"]
            rows = feed_rows(s, up, FEED_ROW, TOUCH_FEED)
        while True:
            width = feed_width(s, rows, FEED_ROW, FEED_W, self.strip.beside(MARGIN, MARGIN + rows * FEED_ROW))
            if rows <= 1 or width >= FEED_NARROW:
                return int(rows), width
            rows -= 1

    def feed(self):
        rows, room = self.feed_shape()
        yield self.feed_piece(rows, room, self.s.touch or room < FEED_W)

    def feed_piece(self, rows, room, fitted):
        right = self.s.width - MARGIN - self.corner() - GAP
        piece = Piece("kill feed")
        said = FEED if self.at["mixed"] else FEED[:1] * 9
        for index, (who, gun, head, whom) in enumerate(said[:rows]):
            size, tail = 14, ("HS  " if head else "") + whom
            line, gun = f"{who}  ×  ", f"{gun} " if gun else ""
            if fitted:
                if text_width(line + gun + tail, size, "body") > room:
                    gun = ""
                size = fit_text(line + gun + tail, "body", room, size, 12)
                if text_width(line + gun + tail, size, "body") > room:
                    # A name too long at the smallest size ends in dots, the killer's first and down to half the room.
                    mark = "HS  " if head else ""
                    left = room - text_width("  ×  " + gun + mark, size, "body")
                    who = cut(who, size, "body", max(left - text_width(whom, size, "body"), left / 2))
                    whom = cut(whom, size, "body", left - text_width(who, size, "body"))
                    line, tail = f"{who}  ×  ", mark + whom
                    if min(len(who), len(whom)) < 6:
                        complain(f"{s.name}: a name in the kill feed is down to {min(who, whom, key=len)}, in {self.at['name']}")
                if text_width(line + gun + tail, size, "body") > room:
                    complain(f"{self.s.name}: a row of the kill feed is cut off at {room:.0f} px, in {self.at['name']}")
            piece.text(line + gun + tail, size, "body", right, 22 + index * 18 + (18 - size) / 2, "right", "dim")
        # The holder clips, so however long a row is its ink stops there.
        piece.shapes = [(max(x0, right - room), y0, x1, y1) for x0, y0, x1, y1 in piece.shapes]
        piece.box = (max(piece.box[0], right - room), *piece.box[1:])
        return piece

    def corner(self):
        return corner(self.s)

    def people(self):
        """WHO IS HERE, left of PAUSE and on one line with it at the foot: all of what takes a finger."""
        s, left = self.s, self.s.width - MARGIN - corner(self.s)
        if s.touch and PEOPLE:
            yield (Piece("people button", taps=True)
                   .panel(left, MARGIN + LAYOUT["PauseButtonSize"] - PEOPLE, PEOPLE, PEOPLE, 0))

    def corners(self):
        s = self.s
        yield from self.people()
        x = s.width - MARGIN - LAYOUT["PauseButtonSize"]
        size = LAYOUT["PauseButtonSize"]
        yield (Piece("pause button", taps=True).panel(x, MARGIN, size, size)
               .panel(x + 15, MARGIN + 12, 4, 16, 0, "text").panel(x + 21, MARGIN + 12, 4, 16, 0, "text"))
        top = s.height - AMMO_FOOT - AMMO_H
        # Wider to the left by the two arrows that say it is the button that swaps the two guns, where it is one.
        wide = AMMO_W + (SWAP["Tab"] if self.swaps() else 0)
        ammo = Piece("ammo panel", taps=self.swaps()).panel(s.width - MARGIN - wide, top, wide, AMMO_H)
        if self.swaps():  # and the line between them and the counter
            ammo.panel(s.width - MARGIN - wide + SWAP["Tab"] + PAD / 2 - 2, top + SHAPE["Card"], 2,
                       AMMO_H - SHAPE["Card"] * 2, 0, "quiet")
        right, name, count = s.width - MARGIN - PAD, "CLASSIC ROCKET LAUNCHER", "/ 426"
        size = scaled(s, name, "head", AMMO_W - PAD * 2, 16, SMALL, TINY)
        ammo.text(name, size, "head", right, top + self.WEAPON_TOP + (16 - size) / 2, "right", "dim")
        size = scaled(s, count, "body", RESERVE_W, LARGE + 4, LARGE, SMALL)
        ammo.text(count, size, "body", right, top + AMMO_H - 10 - (LARGE + 4 + size) / 2, "right", "dim")
        self.reload_line(ammo, s.width - MARGIN - wide, top, wide)
        # Under the reserve, the longest of what is said there; its shape is its capitals' ink, as the digits' is below.
        said, line = "HOLD TO RELOAD", top + AMMO_H - 3 - SMALL
        ammo._add(("text", said, SMALL, "body", right - text_width(said, SMALL, "body"), line, "accent"),
                  (right - text_width(said, SMALL, "body"), line + SMALL * T["DIGIT_TOP"], right, line + SMALL * T["DIGIT_FOOT"]))
        # The most the roster holds, and the digits' own ink: they stand to the top of their line and stop short of its foot.
        size = scaled(s, "200", "stencil", AMMO_W - RESERVE_W - PAD * 2, DISPLAY, DISPLAY, HEADING)
        wide, line = text_width("200", size, "stencil"), top + AMMO_H - 4 - (DISPLAY + size) / 2
        ammo._add(("text", "200", size, "stencil", right - RESERVE_W - wide, line, "text"),
                  (right - RESERVE_W - wide, line + size * STENCIL_TOP, right - RESERVE_W, line + size * STENCIL_FOOT))
        yield ammo
        yield self.wallet()
        yield self.hotbar(LAYOUT["ItemSlotGap"], SHAPE["Edge"], TILE_LIT)

    WEAPON_TOP = 3  # the gun's name, from the top of the ammo panel

    def reload_line(self, ammo, left, top, wide):
        """While it reloads: on the panel's own foot, from one round corner to the other."""
        ammo.panel(left + SHAPE["Card"], top + AMMO_H - 0.5, wide - SHAPE["Card"] * 2, 3, 0, "dim")

    def hotbar(self, gap, edge, lit):
        s, gaps = self.s, (TILES - 1) * gap
        width = clamp((s.width - MARGIN * 2 - gaps) / TILES, TILE_MIN, LAYOUT["HotbarSlotWidth"])
        hotbar = Piece("hotbar", taps=s.touch)
        for slot in range(TILES):
            left = s.width - MARGIN - (TILES * width + gaps) + slot * (width + gap)
            hotbar.panel(left, s.height - MARGIN - HOTBAR_H, width, HOTBAR_H, edge if slot else lit)
        return hotbar

    def swaps(self):
        """Whether the ammo panel is a button, with its tab: under a thumb."""
        return self.s.touch

    def wallet(self):
        s = self.s
        if s.short:
            left, foot = s.width - MARGIN - AMMO_W + PAD, s.height - AMMO_FOOT - 3
            return Piece("wallet").text("$123,456", SMALL, "body", left, foot - SMALL, "left", "dim")
        return self.tall_wallet(PAD)

    def tall_wallet(self, inset):
        tall = LAYOUT["WalletHeight"]
        top = self.s.height - AMMO_FOOT - AMMO_H - GAP - tall
        return Piece("wallet").text("$123,456", BODY, "body", self.s.width - MARGIN - inset, top + (tall - BODY) / 2,
                                    "right", "dim")

    # the pad -------------------------------------------------------------------
    WORDS = {"Fire": "FIRE", "Reload": "RELOAD", "Aim": "AIM", "Jump": "JUMP", "Melee": "MELEE", "Shove": "SHOVE",
             "Interact": "REVIVE", "Crouch": "CROUCH", "Ability1": "42", "Ability2": "CRYO", "Ping": "PING", "Heal": "HEAL"}

    def pad_names(self):
        """The buttons that are up: the camera's two while watching (and PING, until the server stops taking
        one), and an ability's only with an ability in its slot. PING has a button of its own on a tablet and is
        the other face of the one for doors and friends on a phone. A tablet's comes and goes with something to do,
        which can be any moment, so it counts as up. So does HEAL, wherever there is an ability beside it: alone it
        leaves the feed no more rows than they do (refreshState), so that is the same screen with less on it."""
        apart = ["Ping"] if ping_apart(self.s) else []
        if self.at["watch"]:
            return ["Fire", "Aim"] + ((apart or ["Interact"]) if self.at["watch"] == "card" else [])
        return ["Fire", "Reload", "Aim", "Jump", "Melee", "Shove", "Interact", "Crouch"] + apart + (
            ["Heal"] if "Heal" in T["Pad"] and self.at["abilities"] and not self.at["status"] else []) + [
            f"Ability{slot}" for slot in range(1, self.at["abilities"] + 1)]

    def pad(self):
        s = self.s
        for name in self.pad_names():
            right, foot, size = button(s, name, self.at["abilities"])
            words = self.WORDS[name]
            if self.at["placing"] and name == "Ability1":
                words = "TURRET"
            if self.at["watch"]:
                words = {"Fire": "NEXT", "Aim": "BACK"}.get(name, "PING")
            elif self.at["wheel"] and name == "Interact" and not ping_apart(s):
                words = "PING"
            piece = Piece(name.upper(), "ring", taps=True)
            # As far out as its ring is with a thumb on it, and in the colour it is without: lit while its placement is
            # open, grey while its seconds run.
            lit = self.at["placing"] and name == "Ability1"
            piece.ring(s.width - right - size / 2, s.height - foot - size / 2, size, T["RingHeld"], words,
                       "bright" if lit else "quiet" if words.isdigit() else "ring")
            if words.isdigit() and SECONDS_SIZE < SMALLEST:
                complain(f"{s.name}: an ability's seconds are {SECONDS_SIZE:g}, under {SMALLEST}")
            yield piece

    # Roblox's own --------------------------------------------------------------
    def roblox(self):
        s, f = self.s, self.s.factor
        yield Piece("Roblox's buttons", "roblox").panel(CHROME[0] / f, CHROME[1] / f, (CHROME[2] - CHROME[0]) / f,
                                                        (CHROME[3] - CHROME[1]) / f, 0, "roblox")
        if s.stick:
            piece = Piece("thumbstick", "roblox")
            yield piece._add(("ring", *s.stick, 1, "", "roblox"), s.stick)

    # everything ----------------------------------------------------------------
    def pieces(self):
        at, s, out = self.at, self.s, []
        out.extend(self.block())
        out.extend(self.cards_in_strip())
        out.extend(self.notice())
        if at["countdown"]:
            out.extend(self.countdown())
            if at["light"]:
                out.extend(self.light())
        if at["earned"]:
            out.extend(self.earned())
        if at["status"]:
            out.extend(self.status())
        elif not at["watch"]:
            out.extend(self.crosshair())
            if at["run"]:
                out.extend(self.run())
        if at["placing"]:
            out.extend(self.placement())
        # The placement has the prompt's place, but for a hold.
        away = at["watch"] or at["wheel"] or at["placing"] and self.barred() and not at["holding"]
        if at["prompt"] and not away:
            out.extend(self.prompt())
        if at["caption"]:
            out.extend(self.caption())
        if at["walrus"]:
            out.extend(self.walrus())
        if at["orders"]:
            out.extend(self.orders())
        if at["clue"]:
            out.extend(self.clue())
        out.extend(self.survivors())
        out.extend(self.ability_cards())
        out.extend(self.feed())
        out.extend(self.corners())
        if s.touch:
            out.extend(self.pad())
        out.extend(self.roblox())
        if at["wheel"]:
            if at.get("holding") and not s.short:
                out.extend(self.prompt())
            out.extend(self.wheel())
        if at["picking"]:
            out.extend(self.loadout())
        return out


@lru_cache(None)
def longest_caption():
    """The longest line the radio says (CampaignConfig.Copy's Say lines), as it is said."""
    said = re.findall(r'^\t\w*Say\w* = "([^"]+)"', source("CampaignConfig"), re.M)
    return max((line.replace("%d", "15").replace("%s", "horde") for line in said), key=lambda w: text_width(w, BODY, "body"))


# ── the screen as alpha61 drew it ───────────────────────────────────────────
class Alpha61(Hud):
    """The same pieces by the numbers of 3.0.0-alpha61, the build in the tester's pictures. They are written
    out here, and not read from anywhere, because that build is not going to change."""

    PAD = {"Fire": (0, 0, 86), "Reload": (94, 0, 64), "Aim": (166, 0, 64), "Jump": (232, 0, 76), "Melee": (22, 94, 64),
           "Shove": (94, 94, 64), "Interact": (166, 94, 64), "Crouch": (238, 94, 64), "Ability1": (94, 188, 64),
           "Ability2": (166, 188, 64)}

    def block_top(self):
        return 22

    def modifier_size(self):
        return 12

    def watch_hint(self):
        return 12

    # watch_height is today's: a dead player's third line is alpha62's own, and it moves what hangs under the card.

    def strip_start(self, top, across):
        return top

    def event_words(self):
        return f"■ RANDOM EVENT ■  {self.at['event']}", 300

    def arrivals(self):
        # The line stayed where it was with the countdown up.
        return [name for name in Hud.arrivals(self) if name != "Focus"]

    def towers_told(self):
        # The card is what gave way on a phone then, and the line under it did not.
        return self.at["campaign"] and not (self.s.short and self.at["countdown"])

    def place_card(self, strip):
        strip.set("Campaign", 32 if self.s.short else 61, 236 if self.s.short else 320)

    def campaign_card(self, top):
        # One row, centred: what it is about where there is room for it, the towers and the mast, and the count.
        helicopter, short, cx = self.at["block"] == "clock", self.s.short, self.cx
        w, h = (236, 32) if short else (320, 61)
        piece, row = Piece("Campaign card").panel(cx - w / 2, top, w, h), top + 6
        title, count = "CHOPPER" if helicopter else "" if short else "LIGHT TOWERS", "" if helicopter else "3/5"
        wide = 6 * 22 - 6
        before, after = (8 + text_width(words, 14, face) if words else 0
                         for words, face in ((title, "head"), (count, "body")))
        x = cx - (before + wide + after) / 2
        if title:
            piece.text(title, 14, "head", x, row + 3)
        for tower in range(6):
            left = x + before + tower * 22
            piece.panel(left, row + 2, 16, 16, 0, "health" if tower < 3 else "raised")
            if tower < 5:
                piece.text(str(tower + 1), 12, "body", left + 8, row + 4, "centre")
        if count:
            piece.text(count, 14, "body", x + before + wide + 8, row + 3)
        if not short:
            hint = "HOLD OUT" if helicopter else "GET TO LIGHT TOWER 3"
            size = scaled(self.s, hint, "body", w - 12, 18, 14, 9)
            piece.text(hint, size, "body", cx, top + h - 6 - (18 + size) / 2, "centre", "dim")
        return piece

    def place_objective(self, strip):
        strip.objective, strip.objective_bar = 17, 220
        strip.set("Objective", 28 if self.at["objective"] else 0, 560)

    def place_notice(self, strip, up):
        pass

    def countdown_place(self):
        # 104 tall round the focal point whatever is there: a caption line, then the number, both at full size.
        return self.s.height * 0.3, 104, 0, 62, 84, True, 1

    def has_row(self):
        return not self.s.short

    def light(self):
        short = self.s.short
        width, height = (260, 110) if short else (300, 130)
        centre = self.s.height * 0.3
        yield Piece("light box", "frame").panel(self.cx - width / 2, centre - height / 2, width, height, 0, "brackets")
        if not short:
            yield self.team_row(centre + height / 2 - 9)

    def notice(self):
        if self.at["notice"]:
            yield self.tall_notice(self.at["notice"], self.s.height * 0.42)

    def earned(self):
        yield self.tall_earned("+$1,250", 22, 0)

    def status(self):
        # 760 across and centred at 0.58 of every screen.
        title, line, warning, helped = self.at["status"]
        top, shape = self.s.height * 0.58 - 60, {"bar": (100, 8, 240)}
        yield self.status_card(shape, self.cx, top, (
            (title, 30, "stencil", top + 4, "danger"), (line, 17, "body", top + 45.5, "dim"),
            (warning, 17, "head", top + 73.5, "danger")), helped)

    def barred(self):
        return False

    def prompt(self):
        top = self.s.height * 0.63 - 23
        if not self.s.touch:
            yield self.keyed_prompt(top, 460, 46, 26, 3)
            return
        # No TO yet, and the whole 460 of it takes a tap.
        words = self.at["prompt"].replace("TAP TO", "TAP ").replace("HOLD TO", "HOLD ").replace("SET THE SWITCHES AT", "SWITCHES")
        yield (Piece("prompt", "prompt", taps=True).panel(self.cx - 230, top, 460, 46, None, "raised")
               .text(words, 22, "head", self.cx, top + 12, "centre"))

    def keyed_prompt(self, top, w, h, key, bar, smallest=22):
        # From the left end of a clear panel 460 wide, with a bar as wide as that.
        words = self.at["prompt"].replace("TAP TO ", "PRESS  ").replace("HOLD TO ", "HOLD  ")
        box = max(math.ceil(text_width(self.at["key"], BODY, "head")) + KEY_PAD * 2, key)
        left, size = self.cx - w / 2, fit_text(words, "head", w - box - 12, 22, smallest)
        piece = Piece("prompt").panel(left, top + (h - key) / 2, box, key, None, "key")
        piece.text(words, size, "head", left + box + 12, top + (h - size) / 2)
        self.loss(piece, left + box + 12, top + h / 2, "left")
        return piece.panel(left, top + h - bar, w, bar, 0, "accent") if self.at["holding"] else piece

    def placement(self):
        if not self.s.touch:
            yield self.placement_lines(self.s.height * 0.42 - 20, 12)
            return
        top = self.s.height * 0.42 - 20
        yield (Piece("placement", taps=True).text("TURRET", 14, "head", self.cx, top + 1, "centre", "accent")
               .text("TAP THE ABILITY AGAIN TO PLACE IT", 12, "body", self.cx, top + 21, "centre", "dim")
               .panel(self.cx - 70, top + 46, 140, 56, None, "raised").text("CANCEL", 14, "head", self.cx, top + 67, "centre"))

    def caption_width(self):
        return max(min(720, self.s.width - (214 + 22) * 2), 260)

    def survivors(self):
        foot = 22 + (200 if self.s.touch else 0)
        for up, row in enumerate(self.rows()):
            yield self.survivor(row, self.s.height - foot - up * 46 - 42, 42, self.PANEL, 12)

    PANEL = dict(nameY=3, line=18, text=17, bar=9, foot=7, left=13, right=10, kept=98)
    WEAPON_TOP = 5

    def reload_line(self, ammo, left, top, wide):
        ammo.panel(left + 10, top + 72, 170, 2, 0, "dim")

    def hotbar(self, gap, edge, lit):
        return super().hotbar(5, 2, 3)

    def cards_drawn(self):
        return self.at["abilities"] > 0

    def ability_cards(self):
        if self.cards_drawn():
            top = self.s.height - 210 - 124
            for index in range(self.at["abilities"]):
                yield self.ability_card(index, top + index * 62, 12, "TAP" if self.s.touch else None)

    def card_top(self):
        return math.floor(22 + self.s.topbar + 6 + 0.5)

    def orders(self):
        yield self.order_card(self.card_top(), 208, 12, True, 60)

    def clue(self):
        top = self.card_top() + (135 if self.at["orders"] else 0) + 6
        yield self.clue_card(top, 208, 68, 12, False, 2)

    def feed(self):
        yield self.feed_piece(4 if self.s.touch else 7, 380, False)

    def swaps(self):
        return False

    def wallet(self):
        return self.tall_wallet(0)

    def pad_names(self):
        # Every button stayed up over a dead player's screen.
        return [f"Ability{slot}" for slot in range(1, self.at["abilities"] + 1)] + [
            "Fire", "Reload", "Aim", "Jump", "Melee", "Shove", "Interact", "Crouch"]

    def pad(self):
        s = self.s
        for name in self.pad_names():
            x, y, size = self.PAD[name]
            words = {"Ability1": "TURRET"}.get(name, self.WORDS[name])
            yield Piece(name.upper(), "ring", taps=True).ring(
                s.width - 22 - x - size / 2, s.height - 194 - y - size / 2, size, 3, words)


# ── the round-start picker as alpha63 drew it ───────────────────────────────
class Alpha63(Hud):
    """PICK A LOADOUT by the numbers of 3.0.0-alpha63, written out for the same reason: 720 by 168, its foot 194 up,
    whatever was there. On a tablet it had the prompt's width. The rest is this tree's, which is what it was, but for
    the pad: its buttons have changed places since."""

    PAD = {"Fire": (0, 0, 86), "Reload": (96, 0, 64), "Aim": (170, 0, 64), "Jump": (244, 0, 76), "Melee": (22, 96, 64),
           "Shove": (96, 96, 64), "Interact": (170, 96, 64), "Crouch": (250, 96, 64), "Ability1": (22, 190, 64),
           "Ability2": (96, 190, 64), "Ping": (170, 190, 64)}

    def pad(self):
        now, T["Pad"] = T["Pad"], self.PAD
        try:
            pieces = list(super().pad())
        finally:
            T["Pad"] = now
        return iter(pieces)

    def loadout(self):
        s = self.s
        width, middle = min(720, max(s.glass - 44, 300)), s.width / 2
        if s.touch and not s.short:
            left, right, _ = prompt_room(s)
            width, middle = min(720, right - left), (left + right) / 2
        yield Piece("loadout card", "loadout", taps=True).panel(middle - width / 2, s.height - 194 - 168, width, 168)


# ── what happens together ───────────────────────────────────────────────────
NOTHING = dict(block="full", label="WAVE 12 / 15", clock="8:41", modifier="", boss=False, watch="", objective="",
               progress=False, campaign=None, event="", bonus="", fought=True, notice="", countdown=None, light=False,
               earned=False, run=False, prompt="", holding=False, loss="", key="E", wheel=False, placing=False, status=None,
               caption=False, walrus=False, orders=True, moment=False, clue=False, refusal=False, survivors=4, abilities=2,
               mixed=False, new=False, picking=False, unguided=False)
SHORT_PROMPT = "TAP TO TAKE MEDKIT"
LONG_PROMPTS = ("HOLD TO REVIVE XX_SHADOWHUNTER_2011", "TAP TO TAKE CLASSIC ROCKET LAUNCHER",
                "TAP TO SET THE SWITCHES AT LIGHT TOWER 3", "TAP TO SHOVE XX_SHADOWHUNTER_2011 FREE")
# With the seconds that are left of it, as it is while the finger is down (`holding`).
HELD_PROMPT = "PULLING UP XX_SHADOWHUNTER_2011 · 0"
LOSS = "DROPS YOUR CLASSIC PAINTBALL GUN"
# What the middle of the message wheel says while nothing on it is chosen (CalloutWheel's HOW and CANCEL).
WHEEL_SAYS = {"touch": ("SLIDE YOUR THUMB", "LET GO TO CANCEL"), "mouse": ("MOVE THE MOUSE", "LET GO TO CANCEL"),
              "pad": ("PUSH THE RIGHT STICK", "LET GO TO CANCEL")}
EVENT_NAME = "EMERGENCY BROADCAST"
# The longest warning there is: a book refused (EnchantService).
NOTICE = "THIS WEAPON CANNOT HOLD AN ENCHANTMENT — SWITCH WEAPONS"
# What the card of somebody down says: the title, the longest line there can be under it, the warning, and whether there
# is a helper's bar (OverlayController, DeathNotice).
DOWN = ("YOU ARE DOWN", "WAITING FOR HELP", "", False)
HELPED = ("YOU ARE DOWN", "XX_SHADOWHUNTER_2011 IS REVIVING YOU · 3", "BLACK AND WHITE — THE NEXT DOWN IS FATAL", True)
HANGING = ("HANGING ON", "XX_SHADOWHUNTER_2011 IS PULLING YOU UP · 3", "", True)
DEAD = ("YOU ARE DEAD", "ONLY A DEFIBRILLATOR BRINGS YOU BACK NOW", "2 LIVES LEFT", False)
SAVED = ("YOU ARE DEAD", "XX_SHADOWHUNTER_2011 IS BRINGING YOU BACK · 3", "LAST LIFE", True)
OUT = ("OUT FOR THE ROUND", "SPECTATING UNTIL THE NEXT ROUND", "", False)
# The widest the bonus's count can be, and what comes up under it as it is met (BonusObjective).
BONUS = max((f"{full} / {full} {noun}" for full, noun in re.findall(r'full = (\d+), noun = "([^"]+)"', source("EventConfig"))),
            key=lambda count: text_width(count, BODY, "head"))
BONUS_PAID = "BONUS DONE · +75 XP AT ROUND END"


def says(say, sub, figure="888m", pointing=True, dots=0, stamp=False):
    """What the Campaign card has on it: the guide's sentence and the line under it, how far at its widest (or how much
    of the circle is lit, and a dot for each of the crew). A `stamp` is a moment, over the sentence of the next job."""
    return dict(say=say, sub=sub, figure="" if stamp else figure, pointing=pointing and not stamp, dots=dots, stamp=stamp)


# The longest a teammate's name is on the card (Guide.NameChars), in the widest letters a name comes in.
MATE = "SHADOWHUNTER_…"


def situations():
    """(name, what is on, whether it can be with a clue hunt running), each a moment of a round that comes up."""
    wave = dict(objective="WAVE 12 OF 15 — THE LAST LIGHT", modifier="EXPLODER INVASION", caption=True, earned=True)
    rest = dict(label="WAVE 11 CLEARED", objective="REGROUP — WAVE 12 IN 25 SECONDS", caption=True, fought=False)
    towers = dict(block="label", label="WAVE 6", campaign=says(GUIDE["SwitchSet"], "GREEN · VIOLET · YELLOW · WHITE"),
                  objective="SET LIGHT TOWER 3'S SWITCHES", caption=True)
    finale = dict(block="clock", label="FINALE 1/3", campaign=says(GUIDE["FinaleMast"], GUIDE["FinaleSub"]),
                  objective="HOLD THE RADIO MAST — CHOPPER INBOUND")
    ready = says(GUIDE["TowerGo"] % 1, GUIDE["TowerLook"])
    last = dict(label="LAST LIGHT", clock="0:38", objective="WAVE 15 OF 15 — THE LAST LIGHT", light=True,
                countdown=("GET IN THE LIGHT", 38, True), caption=True, earned=True)
    tense = dict(rest, countdown=("BRACE", 10, True))
    yield "a wave", dict(wave, prompt=SHORT_PROMPT), True
    yield "a wave, helping somebody up", dict(wave, prompt=HELD_PROMPT, holding=True, run=True), True
    yield "a wave, over a gun", dict(wave, prompt=LONG_PROMPTS[1]), False
    # `new`: alpha61 had no such line, so there is nothing of its to hold these against.
    yield "a wave, over a gun with one already", dict(wave, new=True, prompt=LONG_PROMPTS[1], loss=LOSS), False
    yield "a wave, a friend held down", dict(wave, new=True, prompt=LONG_PROMPTS[3], key="MMB"), True
    yield "choosing a message", dict(wave, new=True, prompt=SHORT_PROMPT, wheel=True), True
    # `holding`: a hold that is running, whose words stay up.
    yield "choosing a message while helping somebody up", dict(wave, new=True, prompt="PULLING UP XX_SHADOWHUNTER_2011 · 0",
                                                               holding=True, wheel=True), True
    yield "a wave with a Tank", dict(wave, boss=True, prompt=SHORT_PROMPT, progress=True), True
    yield "a wave with an event and a warning", dict(wave, event=EVENT_NAME, notice=NOTICE), True
    yield "a wave with a Tank, an event and a warning", dict(wave, boss=True, event=EVENT_NAME, notice=NOTICE), True
    yield "picking a spot", dict(wave, placing=True, prompt=SHORT_PROMPT), True
    yield "picking a spot while helping somebody up", dict(wave, prompt=HELD_PROMPT, holding=True, placing=True), True
    yield "a walrus", dict(wave, walrus=True, prompt=SHORT_PROMPT), False
    yield "a daily order done", dict(wave, moment=True), True
    yield "a clue out of order", dict(wave, refusal=True), True
    yield "a wave, without the guide", dict(wave, unguided=True), True
    yield "getting ready", dict(label="READY UP", objective="REQUISITION AND READY UP — WAVE 1 WAITS FOR THE TEAM",
                                prompt=SHORT_PROMPT, countdown=("STARTS IN", 90, False), fought=False), True
    # The round is getting ready and the loadout card is up, which is over everything else here. No event comes up before
    # wave 1, and there is room for one all the same.
    picking = dict(label="READY UP", objective="REQUISITION AND READY UP — WAVE 1 WAITS FOR THE TEAM", new=True, picking=True,
                   modifier="EXPLODER INVASION", countdown=("STARTS IN", 45, False), caption=True, fought=False)
    yield "picking a loadout", dict(picking, prompt=LONG_PROMPTS[1], loss=LOSS), True
    yield "picking a loadout, a warning", dict(picking, countdown=("BRACE", 10, True), notice=NOTICE, prompt=SHORT_PROMPT), True
    yield "picking a loadout, an event", dict(picking, event=EVENT_NAME, prompt=SHORT_PROMPT), True
    yield "Campaign, picking a loadout", dict(picking, block="label", campaign=ready, prompt=SHORT_PROMPT), False
    yield "Campaign, picking a loadout, a warning", dict(picking, block="label", campaign=ready, notice=NOTICE), False
    yield "the break", dict(rest, countdown=("NEXT WAVE IN", 25, False), prompt=SHORT_PROMPT), True
    yield "the break's last seconds", dict(tense, prompt=LONG_PROMPTS[1]), True
    yield "the break with a Tank left over", dict(tense, boss=True), True
    yield "the break with a Tank and an event", dict(tense, boss=True, event=EVENT_NAME), True
    yield "the break with a warning", dict(tense, notice=NOTICE), True
    yield "Last Light", last, False
    yield "Last Light with a Tank", dict(last, boss=True), False
    yield "Last Light with a Tank and an event", dict(last, boss=True, event=EVENT_NAME), False
    yield "Campaign, the towers", dict(towers, prompt=LONG_PROMPTS[2], progress=True), False
    yield "Campaign, the towers with a Tank and an event", dict(towers, boss=True, event=EVENT_NAME, campaign=says(
        GUIDE["RingStay"], GUIDE["RingAgain"] % 3, "100%", False, dots=4)), False
    yield "Campaign, the towers, everything", dict(towers, boss=True, event=EVENT_NAME, notice=NOTICE, campaign=says(
        GUIDE["FuseCover"] % MATE, GUIDE["FuseCoverSub"])), False
    yield "Campaign, a tower lit", dict(towers, prompt=SHORT_PROMPT, campaign=says(
        "LIGHT TOWER 2 LIT, 3 TO GO", GUIDE["TowerGo"] % 3, stamp=True)), False
    pause = dict(towers, countdown=("BRACE", 10, True), fought=False, campaign=says(GUIDE["TowerGo"] % 4, GUIDE["TowerLook"]))
    yield "Campaign, the break", dict(pause, label="WAVE 6 CLEARED"), False
    yield "Campaign, the break with a Tank", dict(pause, boss=True), False
    yield "Campaign, the finale", dict(finale, prompt=SHORT_PROMPT), False
    yield "Campaign, the finale with a Tank and an event", dict(finale, boss=True, event=EVENT_NAME), False
    yield "down", dict(wave, status=DOWN), True
    yield "down, being helped", dict(wave, status=HELPED, notice=NOTICE), True
    yield "down, a Tank and an event", dict(wave, status=HELPED, boss=True, event=EVENT_NAME), True
    yield "down in the break with a Tank", dict(tense, status=HELPED, boss=True), True
    yield "hanging", dict(wave, status=HANGING), True
    yield "dead", dict(wave, watch="card", status=DEAD), True
    dead = dict(tense, watch="card", status=DEAD)
    yield "dead in the break", dead, True
    yield "dead in the break with a Tank", dict(dead, boss=True), True
    yield "dead in the break with a Tank and an event", dict(dead, boss=True, event=EVENT_NAME), True
    yield "dead, being brought back", dict(dead, status=SAVED, boss=True, earned=True), True
    yield "out for the round", dict(wave, watch="card", status=OUT), True
    yield "watching", dict(wave, watch="card", earned=False), True
    yield "watching with a Tank", dict(wave, watch="card", boss=True, event=EVENT_NAME, earned=False), True
    yield "watching the break", dict(tense, watch="card"), True
    yield "watching the break with a Tank and an event", dict(tense, watch="card", boss=True, event=EVENT_NAME), True
    yield "joined late", dict(wave, watch="leave", earned=False), True
    yield "joined late, the break", dict(tense, watch="leave"), True
    yield "joined late, the break with a Tank", dict(tense, watch="leave", boss=True), True
    yield "Campaign, watching", dict(towers, watch="card", boss=True, campaign=says(
        GUIDE["RingHelp"], GUIDE["RingMate"] % MATE)), False
    # The bonus, which can be up with any of it but the last wave and Campaign's finale. On a phone it comes and goes,
    # and these are the seconds it is there.
    yield "a wave with a bonus", dict(wave, bonus=BONUS, prompt=SHORT_PROMPT), True
    yield "a wave with a bonus done", dict(wave, bonus=BONUS, notice=BONUS_PAID), True
    yield "a wave with a Tank and a bonus", dict(wave, boss=True, bonus=BONUS, progress=True), True
    yield "a wave with a Tank and a bonus done", dict(wave, boss=True, bonus=BONUS, notice=BONUS_PAID), True
    yield "the break with a bonus", dict(rest, countdown=("BRACE", 10, True), bonus=BONUS), True
    yield "the break with a Tank and a bonus", dict(rest, countdown=("BRACE", 10, True), boss=True, bonus=BONUS), True
    yield "Campaign, the towers with a bonus", dict(towers, bonus=BONUS, prompt=LONG_PROMPTS[2], progress=True), False
    yield "Campaign, the towers with a Tank and a bonus", dict(towers, boss=True, bonus=BONUS), False
    yield "Campaign, the towers with a bonus done", dict(towers, bonus=BONUS, notice=BONUS_PAID), False
    yield "Campaign, the break with a bonus", dict(pause, bonus=BONUS), False
    yield "watching with a bonus", dict(wave, watch="card", bonus=BONUS, earned=False), True
    yield "watching with a Tank and a bonus", dict(wave, watch="card", boss=True, bonus=BONUS, earned=False), True
    yield "watching the break with a bonus", dict(rest, watch="card", countdown=("BRACE", 10, True), bonus=BONUS), True
    yield "joined late with a bonus", dict(wave, watch="leave", bonus=BONUS, earned=False), True


def every_situation(full):
    """Each of them with every team, loadout and hunt it can have; or, when not `full`, the largest only."""
    for name, on, hunts in situations():
        for survivors in (1, 2, 3, 4) if full else (4,):
            for abilities in (0, 1, 2) if full else (2,):
                # The guide is on the card but for a refusal, a player who has turned it off, and Versus.
                plain = on.get("refusal") or on.get("unguided")
                for clue in ((False, "guide") if hunts and not plain else (hunts,)):
                    yield dict(NOTHING, **on, name=name, survivors=survivors, abilities=abilities, clue=clue)


# ── what may touch what ─────────────────────────────────────────────────────
# What was promised, whatever TouchLayout's own numbers say: clear space between two rings, clear space round the
# prompt and how tall it is under a thumb, and the smallest type read in a fight on a screen held in the hand.
RINGS_APART, PROMPT_APART, PROMPT_TALL, SMALLEST = 4, 12, 56, 14
# (one, the other, where, how far at most, why). A piece's name, or a set of them. Everything not in here is a fault, and
# so is any of these a little further into the other than it is today.
RINGS = {name.upper() for name in T["Pad"]}
LEFT = {"orders card", "clue card", "health bar", "your health bar", "ability card"}
ALLOWED = (
    ("light box", "countdown", lambda s: True, 90,
     "the box is two round brackets, one either side of the countdown"),
    ("team row", "light box", lambda s: True, 17,
     "the row sits on the box's lower edge, where neither bracket reaches"),
    ("earned money", "crosshair", lambda s: not s.short, 32,
     "it climbs out from under the lower tick, which only comes down that far at the widest a gun can spread"),
    ("wallet", "ammo panel", lambda s: s.short, 21,
     "a phone keeps the balance inside the panel, in the corner under the magazine's number (checked apart)"),
    ("kill run", RINGS, lambda s: s.short and s.width < 930, 40,
     "KillRun's rail, two digits beside the crosshair for as long as a streak lasts, reaches RELOAD and MELEE on "
     "the two narrowest phones; it takes no touch"),
    ("message wheel", {"crosshair", "caption", "earned money", "objective", "wave clock", "wave block", "event banner", "notice",
                       "kill run", "kill feed"} | LEFT, lambda s: True, math.inf,
     "it is up for as long as PING is held and no longer, over the middle of the screen and whatever is there; it is "
     "drawn over all of that and takes no touch, and the pad is what it has to keep off"),
    ("HEAL", {"boss bar", "notice"}, lambda s: s.short and s.width < 900, 42,
     "on the two narrowest phones, for a player with both abilities: a boss bar and the widest warnings reach the "
     "third button of the pad's top row, which is drawn over their last tenth and there to press"),
    ("loadout card", {"orders card", "clue card"}, lambda s: s.short, math.inf,
     "on a phone it is up there for the fourteen seconds nothing on those two is needed, and drawn solid over them"),
)


def allowed(s, a, b, gap):
    for one, other, where, most, _ in ALLOWED:
        others = {other} if isinstance(other, str) else other
        if (a.name == one and b.name in others or b.name == one and a.name in others) and where(s) and -gap <= most:
            return True
    return False


def needed(a, b):
    """How much clear space two pieces must have between them."""
    kinds = {a.kind, b.kind}
    if kinds == {"ring"}:
        return RINGS_APART
    if "prompt" in kinds and (kinds == {"prompt"} or kinds & {"ring", "column"}):
        return PROMPT_APART
    if kinds == {"wheel", "ring"}:
        return RINGS_APART
    if "loadout" in kinds and kinds & {"ring", "prompt"}:
        return PROMPT_APART
    return 0


def the(name):
    return name if name.startswith(("your", "the ", "Roblox")) or name.isupper() else f"the {name}"


def faults(hud):
    """[(one, the other, the space between them, the space they need)] for everything too close together."""
    pieces, s, out = hud.pieces(), hud.s, []
    for index, a in enumerate(pieces):
        ax0, ay0, ax1, ay1 = a.box
        if ax0 < -1e-6 or ay0 < -1e-6 or ax1 > s.width + 1e-6 or ay1 > s.height + 1e-6:
            out.append((a.name, "the edge of the screen", min(ax0, ay0, s.width - ax1, s.height - ay1), 0))
        for b in pieces[index + 1:]:
            bx0, by0, bx1, by1 = b.box
            need = needed(a, b)
            if ax0 - bx1 >= need or bx0 - ax1 >= need or ay0 - by1 >= need or by0 - ay1 >= need:
                continue
            gap = piece_gap(a, b)
            if gap < need - 1e-6 and not allowed(s, a, b, gap):
                out.append((a.name, b.name, gap, need))
    return out


# Type under TextSize.Small on a phone or a tablet, and why each is.
SMALL_PRINT = {
    "kill feed": "a row too long for the room beside the clock is set smaller, down to TextSize.Tiny, before it is cut",
    "prompt": "a prompt with a twenty-letter name in it is set smaller, and never cut",
    "status card": "so is the line that says who is helping, on the two narrowest phones",
    "Campaign card": "the towers' numbers, in pips eighteen px across, and a second line too long for the narrowest phones",
}


THUMB = 44  # real px, the least a fingertip is given


def reach_faults(hud):
    """A button of the pad takes a finger a little outside its ring (TouchLayout.PadReach), and no further than the next
    button does, or than anything else there is to press. The bottom row reaches further down (REACH_UNDER), over the top
    of the ammo counter where that is right under it, and leaves the counter a thumb's height."""
    s, pads = hud.s, {}
    under = float(re.search(r"^local REACH_UNDER = (\d+)", source("TouchController"), re.M).group(1))
    for name in hud.pad_names():
        right, foot, size = button(s, name)
        out = 0 if name.startswith("Ability") else T["PadReach"]
        pads[name.upper()] = (s.width - right - size - out, s.height - foot - size - out,
                              s.width - right + out, s.height - foot + out)
    # Their boxes without the borders, which take nothing.
    others = [(piece.name, (x, y, x + wide, y + tall)) for piece in hud.pieces() if piece.taps
              for kind, x, y, wide, tall, *_ in piece.marks if kind == "panel"]
    for name, box in pads.items():
        lower = box[3] + under
        for other, shape in others if T["Pad"].get(name.title(), (0, 1))[1] == 0 else ():
            if min(box[2], shape[2]) - max(box[0], shape[0]) > 1e-6 and shape[1] < lower and shape[3] > box[3]:
                if other != "ammo panel" or (shape[3] - lower) * s.factor < THUMB:
                    complain(f"{s.name}, {hud.at['name']}: under {name} a finger is taken from {the(other)}")
        for other, shape in others + [(other, shape) for other, shape in pads.items() if other > name]:
            if min(box[2], shape[2]) - max(box[0], shape[0]) > 1e-6 and min(box[3], shape[3]) - max(box[1], shape[1]) > 1e-6:
                complain(f"{s.name}, {hud.at['name']}: a finger beside {name} is taken from {the(other)}")


MARK = 16 + 4  # half of a friend's mark with its border, and the air to the pad (LifelineController's PAD_GAP)


def mark_faults(hud):
    """A friend's mark is held at the pad's edge (LifelineController's offThePad). There has to be a place for one there
    that is off the crosshair as it rests, at every height a mark can be. (Spread all the way, its tick meets one on a
    640 px phone.)"""
    s = hud.s
    for y in range(int(block_top(s)) + MARK, int(s.height) - MARK, 4) if s.touch else ():
        if pad_left(s, y - MARK, y + MARK) - MARK * 2 < s.width / 2 + CROSSHAIR["MinGap"] + CROSSHAIR["Length"]:
            complain(f"{s.name}: at {y} a friend's mark beside the pad is on the crosshair")
            break


def touch_faults(hud):
    """What a thumb needs, and an eye at a phone's distance, piece by piece."""
    s, pieces = hud.s, hud.pieces()
    reach_faults(hud)
    mark_faults(hud)
    for piece in pieces:
        for mark in piece.marks:
            # In our px, or for the two pieces whose type is in real px, in those.
            if mark[0] == "text" and mark[2] * max(s.factor, 1) < SMALLEST - 1e-6 and piece.name not in SMALL_PRINT:
                complain(f"{s.name}: {the(piece.name)} prints {mark[1]!r} at {mark[2]:g}, under {SMALLEST}")
        tall = piece.marks[0][4] if piece.marks[0][0] == "panel" else 0  # the first mark is the box the rest is in
        if piece.kind == "prompt" and tall < PROMPT_TALL - 1e-6:
            complain(f"{s.name}: {the(piece.name)} is {tall:.0f} tall, under {PROMPT_TALL}")
        if piece.name == "your health bar" and tall < PANEL_H:
            complain(f"{s.name}: your own health bar is not full size")
        if piece.name == "ability card":
            complain(f"{s.name}: an ability has a card as well as a button")
    if s.short:
        ammo, wallet = (next(p for p in pieces if p.name == name) for name in ("ammo panel", "wallet"))
        if min(shape_gap(wallet.shapes[0], ink) for ink in ammo.shapes[1:]) < 0:
            complain(f"{s.name}: the balance is on something else in the ammo panel")


# The overlaps in the tester's pictures of alpha61, which this has to find in Alpha61: (the picture's device, a
# piece, what it was on). The ghost behind the iPad's clock is a turret's bar, which is in the world: see billboards.
PHOTOGRAPHED = (
    ("844x390", "ability card", ("health bar", "your health bar", "orders card", "clue card")),
    ("844x390", "clue card", ("your health bar",)),
    ("844x390", "orders card", ("health bar",)),
    ("844x390", "objective", ("countdown",)),
    ("844x390", "prompt", ("JUMP",)),
    ("844x390", "AIM", ("JUMP",)),
    ("844x390", "kill feed", ("ABILITY1",)),
    ("1080x810", "ability card", ("health bar", "your health bar")),
    ("1080x810", "AIM", ("JUMP",)),
)


# And what they said of alpha63's loadout card: over half the buttons and the seconds to the start on an iPhone. On the
# iPad it was in the prompt's place.
REPORTED = (
    ("844x390", "loadout card", ("CROUCH", "JUMP", "INTERACT", "AIM", "RELOAD", "SHOVE", "countdown", "crosshair")),
    ("1080x810", "loadout card", ("prompt",)),
)


def pad_words():
    """BUTTON NAMES: every word a button can say under its picture, as (button, word, its size), and where that is:
    the picture's size, its middle and the word's, in shares of the button. Out of TouchController and the keymap."""
    pad, keys = source("TouchController"), open(os.path.join(ROOT, "src/client/Input/InputController.lua"), encoding="utf-8").read()
    named = re.search(r"^local NAMED = table\.freeze\(\{ Scale = ([\d.]+), Y = ([\d.]+), Word = ([\d.]+) \}\)", pad, re.M)
    said = dict(re.findall(r'^\t(\w+) = "([A-Z ]+)",', re.search(r"^local WORDS\b.*?^\}", pad, re.M | re.S).group(0), re.M))
    fire = {"Shoot", "Melee", "Throw", "Heal", "Pills", "Next"}
    # What the button for doors, friends and things on the floor says it would do this time.
    does = re.search(r"^local DOES\b.*?^\}", pad, re.M | re.S).group(0)
    does = set(re.findall(r'= "([A-Z ]+)",', does)) | {re.search(r'^local DOES_SOMETHING = "([A-Z]+)"', pad, re.M).group(1)}
    words = [("Fire" if picture in fire else "Aim" if picture == "Back" else "Crouch" if picture == "Slide" else "Ability1", word)
             for picture, word in said.items()]
    words += [(name, word) for name, word in re.findall(r'action = Action\.(\w+),[^{}]*\{[^{}]*\},[^{}]*?touch = "([A-Z]+)"', keys)
              if name in T["Pad"]]
    heavy = re.findall(r"(\w+) = true", re.search(r"^local PROMINENT\b.*$", pad, re.M).group(0))
    words = [(name, word, LARGE if name in heavy else BODY) for name, word in words + [("Interact", "PING"), ("Jump", "GET OUT")] +
             # What JUMP does for a zombie player of VERSUS (UI/PlayedInfected).
             [("Jump", word) for word in re.findall(r'"([A-Z]+)"', re.search(r"^local VERB\b.*?^local ANY_VERB.*?$", source("PlayedInfected"), re.M | re.S).group(0))]]
    words += [("Interact", word, BODY) for word in sorted(does)]
    return words, tuple(float(share) for share in named.groups())


def name_faults():
    """Each of those words inside its button's ring, and under the picture and not on it."""
    words, (scale, middle, line) = pad_words()
    for name, word, tall in words:
        size = T["Pad"][name][2]
        # Its capitals, which are half of a line of Oswald and stand in the middle of it.
        low = (line - 0.5) * size + tall * 0.27
        room = 2 * math.sqrt(max((size / 2) ** 2 - low ** 2, 0)) - 4
        wide = text_width(word, tall, "head")
        if wide > room:
            complain(f"{word} is {wide:.0f} wide under {name.upper()}'s picture, where the ring leaves it {room:.0f}")
        if line * size - tall / 2 < (middle + scale / 2) * size:
            complain(f"{word} runs into the picture on {name.upper()}")
    return len(words)


def faults_of(layout, screens, wanted):
    """{(device, one, the other): the least space between them} over everything that can be up in `wanted`."""
    found = {}
    for s in screens:
        for at in filter(wanted, every_situation(False)):
            for one, other, gap, _ in faults(layout(s, at)):
                for key in ((s.device, one, other), (s.device, other, one)):
                    found[key] = min(gap, found.get(key, gap))
    return found


def older_faults(build, screens):
    if build == "alpha63":
        return faults_of(Alpha63, screens, lambda at: at["picking"])
    # alpha61 had neither the bonus nor the wheel, nor a second line under the prompt.
    return faults_of(Alpha61, screens, lambda at: not at["new"] and not at["bonus"])


# What may stand differently from alpha61 on a desktop: these, and only where alpha61 printed one of them on something.
# The block's line is in it for the words it takes over from a countdown that has no room.
MOVES = {"countdown", "light box", "team row", "wave block", "earned money"}


# What alpha66 made round (UITheme.Shape), with even gaps and its words clear of its edges. That is not alpha61's to the
# pixel any more. It is still in its place, and that is what is asked of it: no side of it further out than alpha61 had
# it by more than this. The hotbar's six tiles are a pixel further apart, the balance ends over the last digit of the
# count under it and not over the panel's edge, and four health bars are two pixels less with even gaps, so the ability
# cards over them stand as much lower.
RESHAPED = {"health bar": 0, "your health bar": 0, "ammo panel": 1, "wallet": PAD, "hotbar": 5, "prompt": 1, "light box": 0,
            "ability card": 2}


def reshaped(s, at, one, other):
    """The pieces of alpha66's that are not in the place alpha61 had them in."""
    now, then = ([(p.name, p.box) for p in pieces if p.name in RESHAPED] for pieces in (one, other))
    if at["prompt"] and s.scheme == "mouse":
        # Its words hung from the left end of a clear box 460 wide. They are in the middle of it.
        then = [(name, (s.width / 2 - 230, box[1], s.width / 2 + 230, box[3]) if name == "prompt" else box) for name, box in then]
    if [name for name, _ in now] != [name for name, _ in then]:
        return {name for name, _ in now} ^ {name for name, _ in then} or {name for name, _ in now}
    return {name for (name, a), (_, b) in zip(now, then)
            if max(b[0] - a[0], b[1] - a[1], a[2] - b[2], a[3] - b[3]) > RESHAPED[name] + 1e-6}


def unmoved(s, at):
    """Whether every piece is where alpha61 had it, to the pixel but for what is RESHAPED."""
    old = Alpha61(s, at)
    pieces = Hud(s, at).pieces(), old.pieces()
    for name in sorted(reshaped(s, at, *pieces)):
        complain(f"{s.name}, {at['name']}: the {name} is not where alpha61 had it, and it was only to be made round")
    one, other = ([(p.name, p.shapes, [m[1:3] for m in p.marks if m[0] == "text"]) for p in drawn if p.name not in RESHAPED]
                  for drawn in pieces)
    different = {piece[0] for piece in one if piece not in other} | {piece[0] for piece in other if piece not in one}
    if different and (different - MOVES or not {name for fault in faults(old) for name in fault[:2]} & MOVES):
        complain(f"{s.name}, {at['name']}: the {' and the '.join(sorted(different))} moved from where alpha61 had it, "
                 "with nothing in its way there")
    return not different


def bonus_faults(hud):
    """What is in the counter stands clear in it, with the count at the top of its jump. And the bonus is the one
    thing in the strip nobody has to do, so on a phone, where the strip is short of room, it takes none from what they
    do: the objective line is up whenever it would have been without it, and the countdown is where it was and as
    large."""
    s, at = hud.s, hud.at
    for piece in hud.pieces():
        if piece.name == "bonus counter":
            (left, _, right, _), *words = piece.shapes
            count = words[-2]
            jump = (count[2] - count[0]) * (COUNTER_POP - 1) / 2
            words[-2] = (count[0] - jump, 0, count[2] + jump, 0)
            edges = [left + STROKE, *(x for word in words for x in (word[0], word[2])), right - STROKE]
            if edges != sorted(edges):
                complain(f"{s.name}, {at['name']}: the bonus's count is on the word or the clock beside it")
    if not s.short:
        return
    without = Hud.all(s, dict(at, bonus="", name=at["name"] + ", without it"))
    if not hud.strip.claim("Objective") and any(other.strip.claim("Objective") for other in without):
        complain(f"{s.name}, {at['name']}: the bonus puts the objective line away")
    if at["countdown"] and hud.countdown_place() not in [other.countdown_place() for other in without]:
        complain(f"{s.name}, {at['name']}: the bonus moves the countdown, or makes it smaller")


# Which of the guide's words are the card's sentence and which the line under it. The rest are on the boards and the sign,
# which are not in here. And the longest thing each %s and %d stands for, where it is no name and no light tower.
SENTENCES = """TowerGo TowerWait TowerFix FuseFind FuseFit FuseCover FuseConnect FuseGuard CodeFind CodeHalf CodeType SwitchFind
    SwitchSet PanelFix EchoFix DialFix CrankFix FuelFind FuelMore FuelPour KeyHunt KeyFind KeyUse RingStand RingStay RingHelp RingBack RingClear MastGo MastHold SignalGo StartGo SignalHold FinaleMast
    FinaleTower FinaleHold WaveHold DoorGo DoorWait""".split()
UNDER = """TowerLook TowerFirst TowerSoon InCircle ByTower BoxFuse FuseCoverSub BoxConnect FuseGuardSub BoxCode BoxPanel BoxAny
    BoxEcho BoxDial BoxCrank BoxKey FuelCount FuelPourSub FuelCoverSub KeyHuntSub KeyCoverSub CodeHalfSub
    RingFaster RingAlone RingMate RingKept RingClearSub RingAgain MastGoSub MastHoldSub SignalGoSub FinaleSub WaveMast
    WaveSignal DoorGoSub DoorWaitSub UnderAttack WentOut""".split()
ELSEWHERE = ("Pad", "Switch", "Mark", "Somebody", "Title", "FuseHeld", "FuelHeld", "KeyHeld", "KeyOn")
FILLED = {"CodeType": "7 4 9 1 8", "CodeHalfSub": "_ 4 _ 1 8", "FuelCount": (2, 3), "FuelPourSub": (2, 3), "MastHoldSub": "POWER", "WaveHold": 13, "RingKept": 100, "StampCleanFuse": ("$888", "88%"),
          "StampToGo": (5, 4)}


def guide_faults(phones):
    """Each of them, and every stamp, is whole on every phone with nothing else in the strip: the sentence no smaller
    than CARD.SayLeast, and the line under it no smaller than anything else there. Returns how many there are."""
    for key in GUIDE:
        if key not in SENTENCES and key not in UNDER and not key.startswith(ELSEWHERE):
            complain(f"Guide.{key} is a sentence or the line under one, and touch_hud.py does not know which")
    lines = {key: GUIDE.get(key, "") for key in SENTENCES + UNDER} | STAMPS
    lines |= {"WayOut." + key: WAY_OUT[key] for key in lines if key in WAY_OUT}
    for name, text in lines.items():
        key = name.removeprefix("WayOut.")
        if not text:
            complain(f"CampaignConfig.Guide has no {key}, which touch_hud.py lays out")
        elif "%" in text:
            lines[name] = text % FILLED.get(key, MATE if "%s" in text else 5)
    for s in phones:
        room = min(strip_room(s, 0, CARD["Most"]), s.width - (s.chrome + CARD["Clear"]) * 2) - CARD["Side"] * 2
        for name, text in lines.items():
            key = name.removeprefix("WayOut.")
            if key in UNDER:
                size = fit_text(text, "body", room, CARD_PHONE["subSize"], SMALL)
                over = text_width(text, size, "body") - room
            else:
                over = measure_card(CARD_BRIEF, room, says(text, "", stamp=key in STAMPS))["over"]
            if over > 0.5:
                complain(f"{s.name}: the Campaign card has no room for {text!r} ({name}), by {over:.0f} px")
    return len(lines)


def billboards():
    """What TopStack.covers says of a turret's bar and a name, which the world draws under all of this: behind the
    clock, behind a card in the strip, and clear of both. Copied from it, on the tester's iPad."""
    s = Screen(*next(device for device in TABLETS if device[0] == "1080x810"), "touch")
    strip = Hud(s, dict(NOTHING, name="billboards", objective="WAVE 12 OF 15 — THE LAST LIGHT")).strip
    block = number("WaveController", "BLOCK_WIDTH")

    def covers(left, top, right, bottom):
        y = strip.base
        if top < y and right > -block / 2 and left < block / 2:
            return True
        for slot in strip.ORDER:
            if strip.claim(slot) > 0:
                start = strip.start(y + GAP, strip.widths[slot])
                y, half = start + strip.claim(slot), strip.widths[slot] / 2
                if top < y and bottom > start and right > -half and left < half:
                    return True
        return False

    wide, tall = number("TurretController", "BAR_WIDTH") / s.factor / 2, 17 / s.factor
    for name, x, y, wanted in (("behind the clock", 0, 60, True), ("at the block's edge", 200, 80, True),
                               ("behind the objective line", 60, 126, True), ("beside it all", 320, 60, False),
                               ("under the strip", 0, 190, False)):
        if covers(x - wide, y - tall, x + wide, y + tall) != wanted:
            complain(f"a turret's bar {name} on an iPad {'does not fade' if wanted else 'fades'}")


# ── the pins ────────────────────────────────────────────────────────────────
# The two files copied from top to bottom, and the functions copied out of the others, by the checksum of their code:
# comments, wrapping and spacing do not count. When one changes, this fails. Copy the change into the function here that
# does the same job, look at --sheet, and put the new number in; the message says what it is.
ENTIRE = {"TouchLayout": 2790059395, "TopStack": 1768352493}
WHOLE = {
    "WaveController": (
        ("local function sizeNumber(", 1283347035), ("local function placeCallout(", 380181115),
        ("local function holdObjective(", 575712352), ("local function relayout(", 3297514310),
        ("function WaveController:getReservedTopHeight(", 3172199178),
    ),
    "HudController": (
        ("local function shapePanel(", 2345068083), ("local function relayout(", 1192202524),
        ("local function feedLimit(", 2355855023), ("local function setRow(", 3856733904),
        ("local function layoutFeed(", 1799931147), ("local function placeWallet(", 3679646650),
        ("local function positionObjective(", 2347109540), ("local function placeNotice(", 3486874818),
        ("local function earnPosition(", 3393782312), ("function HudController:getPanelTop(", 2042468950),
    ),
    "TeamPanel": (
        ("function TeamPanel.fit(", 1657789066),
    ),
    "OrdersController": (
        ("local function roomForRows(", 2528588965), ("local function layoutCard(", 665956881),
        ("function OrdersController:getBottom(", 3342713609),
    ),
    "VaultController": (
        ("local function trackerTop(", 2389727728), ("local function layoutTracker(", 3114314636),
    ),
    "AbilityController": (
        ("local function isBarred(", 3077824425), ("local function layoutCards(", 1724642335),
        ("function layoutReticle(", 833153418), ("local function promptHeld(", 1437469582),
        ("function AbilityController:getReadout(", 3662691114),
        ("function AbilityController:getCardTop(", 3334770773),
    ),
    "TouchController": (
        ("local function layoutPad(", 2093917604), ("local function keptWhileWatching(", 863612394),
        ("local function setSeconds(", 3616375760),
    ),
    "PromptController": (
        ("local function layoutPrompt(", 3094354130), ("local function placing(", 980366350),
        ("local function healingSelf(", 4076812426), ("local function holdingUse(", 3747751848),
    ),
    "CalloutWheel": (
        ("local function placeWheel(", 1251091188),
    ),
    "OverlayController": (
        ("local function placeStatus(", 3272306489),
    ),
    "SubtitleController": (
        ("local function lineWidth(", 4207179326),
    ),
    "EventController": (
        ("local function wording(", 425938791), ("local function widthOf(", 3719222426),
        ("local function layCounter(", 770509881), ("local function counterInTheWay(", 1373116376),
        ("local function place(", 3567375259),
    ),
    "LastLightController": (
        ("local function measure(", 2418688977), ("local function layout(", 366868602),
    ),
    "SpectateController": (
        ("local function sizeHint(", 653377637),
    ),
    "LoadoutController": (
        ("local function layoutPickerCard(", 2953836412), ("function refreshPickerSize(", 1012723057),
    ),
    "WalrusController": (
        ("local function place(", 1927215425),
    ),
    "CampaignController": (
        ("local function cardWidth(", 42443655), ("local function cardHeight(", 967533779),
        ("local function heightOf(", 3227097680), ("local function place(", 2776286638),
        ("local function measure(", 3206163554), ("local function fit(", 1974654382),
    ),
}

# And single statements, where the rest of the function is somebody else's business: the same rule.
STATEMENTS = (
    ("UITheme", "Display = Enum.Font.Oswald, Heading = Enum.Font.Oswald, Body = Enum.Font.RobotoCondensed, "
                "Numeric = Enum.Font.RobotoCondensed,"),
    ("TopStack", 'local ORDER = table.freeze({ "Boss", "Spectate", "Objective", "Campaign", "Rivals", "Event", "Notice" })'),
    ("WaveController", "local PIP_ROW_MAX = BLOCK_WIDTH - 36"),
    ("WaveController", "math.clamp(math.floor((PIP_ROW_MAX - (WAVE_COUNT - 1) * PIP_GAP) / WAVE_COUNT), 8, 26)"),
    ("WaveController", "local LABEL_HEIGHT = TEXT.Small + 4 local CLOCK_HEIGHT = TEXT.Heading + 4"),
    ("WaveController", "local BLOCK_HEIGHT = LABEL_HEIGHT + CLOCK_HEIGHT + PIP_HEIGHT + MODIFIER_HEIGHT "
                       "+ LAYOUT.ElementGap * 2"),
    ("WaveController", "clockLabel.Position = UDim2.new(0, 0, 0, LABEL_HEIGHT + LAYOUT.ElementGap)"),
    ("WaveController", "row.Position = UDim2.new(0.5, 0, 1, -MODIFIER_HEIGHT)"),
    ("WaveController", "calloutPunch:kick(1 + (if place then math.clamp(place.swell, 0, kick) else kick), PUNCH_DECAY)"),
    ("WaveController", "holdObjective(state.card ~= nil or state.occupying)"),
    ("WaveController", "trove:add(TopStack.onChanged(placeCallout))"),
    ("WaveController", 'calloutCaption = newLabel(callout, "Caption", FONT.Heading, TEXT.Small'),
    ("WaveController", "calloutCaption.Size = UDim2.new(1, 0, 0, TEXT.Small + LAYOUT.ElementGap)"),
    ("WaveController", "callout.AnchorPoint = Vector2.new(0.5, 0.5)"),
    ("WaveController", "calloutNumber.AnchorPoint = Vector2.new(0.5, 0.5)"),
    ("WaveController", "state.wantedSize = if finale or tense then TEXT.Title else TEXT.Display"),
    ("WaveController", 'clockLabel = newLabel(block, "Clock", FONT.Numeric, TEXT.Heading'),
    # Where the countdown has no room the block's own line says it; where the team's row has none the caption counts.
    ("WaveController", "local cut = place ~= nil and (place.largest <= 0 or finale and not place.captioned)"),
    ("WaveController", "local told = if cut then key * 1000 + whole else -1"),
    ("WaveController", 'waveLabel.Text = if finale then calloutCaption.Text '
                       'else string.format("%s %d", waitingFor, whole)'),
    ("WaveController", "caption ~= CAPTION.AllIn and not rowed"),
    ("HudController", "panelHolder.Position = UDim2.new(0, LAYOUT.ScreenMargin, 1, -(foot + TeamPanel.under))"),
    ("HudController", "local foot = TouchLayout.panelFoot(TouchLayout.now())"),
    ("HudController", "local PANEL_SHAPE = table.freeze({ Left = SHAPE.StripeInset + SHAPE.StripeWidth + 8, Right = 12, Word = 96,"),
    ("HudController", "Full = table.freeze({ nameY = 3, line = 18, text = TEXT.Body, bar = LAYOUT.HealthBarHeight, foot = 8,"),
    ("HudController", "Slim = table.freeze({ nameY = 2, line = 16, text = TEXT.Small, bar = 6, foot = 4,"),
    ("AbilityController", "card.name.Size = UDim2.new(1, -(CARD_LEFT + LAYOUT.PanelPadding + taken), 0, size + 2)"),
    ("HudController", "local NOTICE_LINE = TEXT.Large + 6"),
    ("HudController", "magazine.Position = UDim2.new(1, -(LAYOUT.PanelPadding + RESERVE_WIDTH), 1, -4)"),
    ("HudController", "word.Position = UDim2.new(0, LAYOUT.PanelPadding, 1, -3)"),
    ("HudController", "name.Position = UDim2.new(1, -LAYOUT.PanelPadding, 0, 3)"),
    ("HudController", "swap.Size = UDim2.new(0, SWAP.Tab + LAYOUT.PanelPadding / 2, 1, 0)"),
    ("HudController", "ammo.tap.Active = touch ammo.swap.Visible = touch ammo.panel.Size = UDim2.fromOffset(LAYOUT.AmmoPanelWidth "
                      "+ (if touch then SWAP.Tab else 0), LAYOUT.AmmoPanelHeight)"),
    ("HudController", "tap.Size = UDim2.fromScale(1, 1) tap.ZIndex = panel.ZIndex + 4"),
    ("HudController", "panelHolder.AnchorPoint = Vector2.new(0, 1)"),
    ("HudController", "applyTouchLayout() positionObjective() placeNotice()"),
    ("HudController", "trove:add(TopStack.onChanged(layoutFeed))"),
    ("HudController", "panel.AnchorPoint = Vector2.new(1, 1)"),
    ("HudController", "holder.Position = UDim2.new(1, -LAYOUT.ScreenMargin, 1, -LAYOUT.ScreenMargin)"),
    ("HudController", "label.Position = UDim2.fromScale(0.5, 0) label.Size = UDim2.new(1, 0, 0, 20)"),
    ("HudController", "slot.label.Position = earnPosition(screen, 0)"),
    ("HudController", "reserveBounds.MaxTextSize = TEXT.Large"),
    ("BossBarController", "local LABEL_HEIGHT = TEXT.Small + 2"),
    ("BossBarController", "local BLOCK_HEIGHT = LABEL_HEIGHT + LAYOUT.ElementGap + BAR_HEIGHT"),
    ("BossBarController", "block.Position = UDim2.new(0.5, state.jolt, 0, state.top)"),
    ("SpectateController", "height += LAYOUT.ElementGap + LEAVE_HEIGHT"),
    ("SpectateController", "local LEAVE_HEIGHT = UITheme.Panel.RowHeightTouch"),
    ("SpectateController", "card.AnchorPoint = Vector2.new(0.5, 0)"),
    ("SpectateController", "leaveButton.Position = UDim2.new(0.5, 0, 1, LAYOUT.ElementGap)"),
    ("CampaignController", "SubLeast = TEXT.Tiny, SubBesideRoute = TEXT.Small,"),
    ("CampaignController", 'TopStack.set("Campaign", if state.shown then cardHeight() + state.under else 0, cardWidth())'),
    ("CampaignController", 'TopStack.stepAside("Objective", "Campaign", shown)'),
    ("CampaignController", "card.AnchorPoint = Vector2.new(0.5, 0)"),
    ("CampaignController", "Widgets.edge(card, SHAPE.Card)"),
    ("CampaignController", "wear(if compact then CARD.Phone else CARD.Full) claim()"),
    ("EventController", "local BANNER_HEIGHT = TEXT.Body + 14"),
    ("EventController", "banner.AnchorPoint = Vector2.new(0.5, 0)"),
    ("EventController", "trove:add(TopStack.onChanged(place))"),
    ("OrdersController", "+ ProgressionConfig.DailyQuests * (ORDER_HEIGHT + ORDER_GAP)"),
    ("OrdersController", "local HEADER_HEIGHT = LAYOUT.PanelPadding * 2 + LEVEL_HEIGHT + BAR_HEIGHT"),
    ("OrdersController", "layoutCard(moments.row ~= nil)"),
    ("OrdersController", "moments.showing = false layoutCard()"),
    ("VaultController", "local TRACKER_HEAD = 6 + TEXT.Body + 4"),
    ("VaultController", "trackerCount.Position = UDim2.fromOffset(LAYOUT.PanelPadding, 6)"),
    ("VaultController", "trove:add(TouchLayout.onChanged(layoutTracker))"),
    # From the panel's own left end, however wide layoutPrompt has made it.
    ("PromptController", "keyBox.Position = UDim2.fromScale(0, 0.5)"),
    ("PromptController", 'tapButton.Name = "Tap" tapButton.Size = UDim2.fromScale(1, 1) '
                         "tapButton.BackgroundTransparency = 1"),
    ("PromptController", "tapPlate.Size = UDim2.fromScale(1, 1)"),
    ("PromptController", "state.plain = plain layoutPrompt()"),
    ("PromptController", "trove:add(TouchLayout.onChanged(readKeyGlyph))"),
    # A hold keeps the prompt, and the placement's bar waits or goes under it; anything else gives way at once.
    ("PromptController", "local barred = (placing() and not holdingUse()) or stamped()"),
    ("PromptController", "if barred then state.alpha = 0 end"),
    ("PromptController", "local tappable = plated and not healingSelf()"),
    ("AbilityController", "local CARD_HEIGHT = PANEL.RowHeightTouch"),
    ("AbilityController", "local CARD_LEFT = SHAPE.StripeInset + SHAPE.StripeWidth + 8"),
    ("AbilityController", "key.Position = UDim2.new(1, -LAYOUT.PanelPadding, 0, CARD_TOP)"),
    ("AbilityController", "AbilityConfig.MaxSlots * (CARD_HEIGHT + CARD_GAP) - CARD_GAP"),
    ("AbilityController", "stack.Visible = not screen.touch"),
    ("AbilityController", "stack.AnchorPoint = Vector2.new(0, 1)"),
    ("AbilityController", "trove:add(TouchLayout.onChanged(onScreen))"),
    ("AbilityController", "state.held = not state.held layoutReticle()"),
    # A press goes by what is in the slot. It went by whether the card was up, and on touch no card ever is.
    ("AbilityController", "local definition = if card then AbilityConfig.get(card.id) else nil "
                          "if not definition then return end"),
    ("CalloutWheel", "local x = math.sin(around) * WHEEL.RadiusX local y = -math.cos(around) * WHEEL.RadiusY"),
    ("CalloutWheel", "math.ceil(TouchLayout.textWidth(phrase.label, TEXT.Body, FONT.Heading) + WHEEL.PlatePad * 2)"),
    ("CalloutWheel", "local half = (width / 2 + EDGE_LIT) * WHEEL.LitScale reachLeft = math.max(reachLeft, half - x) "
                     "reachRight = math.max(reachRight, half + x)"),
    ("CalloutWheel", "local EDGE_LIT = SHAPE.Edge * 2"),
    ("CalloutWheel", 'Desktop = "MOVE THE MOUSE", Touch = "SLIDE YOUR THUMB", Gamepad = "PUSH THE RIGHT STICK"'),
    ("CalloutWheel", 'local CANCEL = "LET GO TO CANCEL"'),
    ("PromptController", 'if CalloutWheel.isUp() and not staysUnderWheel() then return "", "", state.shownKey, "" end'),
    ("PromptController", "return state.holding and not TouchLayout.now().short"),
    ("TouchController", "local PAD_LAYOUT: { [string]: any } = TouchLayout.Pad"),
    ("TouchController", "local SECONDS_SIZE = TEXT.Large"),
    ("TouchController", 'local wanted = (special or ability ~= "") and not spectating'),
    ("TouchController", "entry.frame.AnchorPoint = Vector2.new(1, 1)"),
    ("TouchController", "layoutPad() refreshState()"),
    ("TouchController", "trove:add(TouchLayout.onChanged(refresh))"),
    ("TouchController", "newButton(binding.action, binding.touch, place.size, PROMINENT[binding.action])"),
    ("TouchController", "count.TextSize = SECONDS_SIZE"),
    ("TouchController", "local size = if entry.prominent then TEXT.Large else TEXT.Body"),
    ("TouchController", 'local word = if seated then "GET OUT" elseif jumps ~= "" then jumps else entry.word'),
    ("TouchController", "setSeconds(entry, if special then 0 else seconds)"),
    ("TouchController", "local lit = aiming and not special"),
    # The pad lets go of a key only on its own way out: this runs at every resize, and a computer never has the pad up.
    ("TouchController", "if not gui.Enabled then if not was then return end"),
    ("SubtitleController", "local BOTTOM_OFFSET = LAYOUT.ScreenMargin + LAYOUT.ItemSlotSize + LAYOUT.ElementGap * 3"),
    ("SubtitleController", "line.Position = UDim2.new(0.5, 0, 1, -BOTTOM_OFFSET)"),
    ("SubtitleController", "line.AnchorPoint = Vector2.new(0.5, 1)"),
    ("SubtitleController", "line.TextSize = TEXT.Body"),
    ("SubtitleController", "line.Size = UDim2.fromOffset(lineWidth(), LINE_HEIGHT) end))"),
    ("OverlayController", "statusPanel.AnchorPoint = Vector2.new(0.5, 0)"),
    ("OverlayController", "statusPanel.Visible = downed or pin ~= nil or (dead and (seconds ~= nil or not state.watching))"),
    ("OverlayController", "trove:add(TouchLayout.onChanged(placeStatus))"),
    ("LastLightController", "local boxWanted = framed and mine and state.height >= BOX_MIN"),
    ("LastLightController", "return not state.compact and state.height >= ROW_BOX_MIN"),
    ("LastLightController", "stepRow(dt, now, framed and rowFits() and state.alive >= 2)"),
    ("LastLightController", "boxFrame.AnchorPoint = Vector2.new(0.5, 0.5)"),
    # What the world draws asks whether it is behind the strip, and goes out while it is.
    ("NametagController", "TopStack.coversBillboard(camera, at, width * scale, NAMETAG.Height * scale)"),
    ("NametagController", "alpha *= 1 - entry.behind"),
    ("TurretController", "TopStack.coversBillboard(camera, at, BAR_WIDTH, bar.gui.Size.Y.Offset)"),
    # The loadout card is where the room is when it comes up, and goes with it.
    ("LoadoutController", "state.pickerLocked = false state.pickerCursor = 0 refreshPickerSize()"),
    ("LoadoutController", "if TopStack.bottom() ~= state.pickerAbove or TouchLayout.columnFloor() ~= state.pickerBelow then "
                          "refreshPickerSize() end"),
    ("LoadoutController", 'finger = table.freeze({ "TAP TO CHOOSE" }), '
                          'keys = table.freeze({ "◄ ►  CHOOSE      ENTER  CONFIRM", "ENTER  CONFIRM" })'),
    ("LoadoutController", "return TouchLayout.textWidth(text, size, font) * TYPE_SLACK"),
    ("LoadoutController", 'pickerHead.title.Text = if below then "PICK A LOADOUT" else text'),
    ("LoadoutController", "trove:add(input.schemeChanged:connect(refreshPickerSize))"),
    # Not laid out by any of this: it stands where it always has.
    ("KillRun", "holder.Position = UDim2.new(0.5, RUN.RailOffset, 0.5, 0)"),
    ("PauseController", "pauseButton.Position = UDim2.new(1, -LAYOUT.ScreenMargin, 0, LAYOUT.ScreenMargin)"),
)


def body_of(name, header):
    text = source(name)
    start = text.find("\n" + header)
    return None if start < 0 else tight(text[start:text.index("\nend\n", start) + 4])


def pin_faults():
    pinned = 0
    for name, wanted in ENTIRE.items():
        got = zlib.crc32(tight_source(name).encode("utf-8"))
        if got != wanted:
            complain(f"{name}.lua changed: copy the change into touch_hud.py, then pin the file at {got}")
    for name, functions in WHOLE.items():
        for header, wanted in functions:
            body = body_of(name, header)
            if body is None:
                complain(f"{name}.lua has no `{header}`, which touch_hud.py copies")
                continue
            pinned += 1
            got = zlib.crc32(body.encode("utf-8"))
            if got != wanted:
                complain(f"{name}.lua's `{header}` changed: copy the change into touch_hud.py, then pin it at {got}")
    for name, wanted in STATEMENTS:
        pinned += 1
        if tight(wanted) not in tight_source(name):
            complain(f"{name}.lua no longer has `{wanted[:90]}`: copy the change into touch_hud.py")
    return pinned


# ── the picture ─────────────────────────────────────────────────────────────
COLOURS = {
    "text": (238, 234, 226), "dim": (168, 162, 150), "accent": (232, 148, 44), "bright": (255, 196, 92),
    "danger": (226, 66, 48), "warning": (240, 190, 70), "panel": (22, 20, 18), "raised": (52, 46, 40), "solid": (22, 20, 18),
    "health": (232, 148, 44), "pips": (190, 184, 172), "key": (238, 234, 226), "roblox": (120, 124, 130),
    "ring": (170, 120, 52), "quiet": (109, 99, 84),
}
# The sheet's cells, left to right and top to bottom: (device, how it is driven, the situation, what else).
SHEET = (
    ("844x390", "touch", "a wave", {}), ("844x390", "touch", "the break's last seconds", {}),
    ("844x390", "touch", "a wave with a Tank, an event and a warning", {}), ("844x390", "touch", "picking a spot", {}),
    ("844x390", "touch", "Last Light with a Tank", {}), ("844x390", "touch", "Campaign, the break", {}),
    ("844x390", "touch", "joined late, the break", {}), ("844x390", "pad", "a wave with a Tank", {}),
    ("667x375", "touch", "a wave, helping somebody up", {}),
    ("640x360", "touch", "Campaign, the towers with a Tank and an event", {}),
    ("844x390", "touch", "down, being helped", {}), ("844x390", "touch", "dead in the break with a Tank", {}),
    ("640x360", "touch", "down, being helped", {}), ("640x360", "touch", "the break with a Tank and an event", {}),
    ("932x430", "touch", "a daily order done", dict(survivors=2, clue=False)), ("800x360", "touch", "a clue out of order", {}),
    ("844x390", "touch", "Campaign, the towers with a bonus", {}), ("1080x810", "touch", "Campaign, the towers with a bonus done", {}),
    ("1080x810", "touch", "a wave with a Tank", {}), ("1366x1024", "touch", "the break with a Tank left over", {}),
    ("1080x810", "touch", "picking a spot while helping somebody up", {}),
    ("1080x810", "touch", "down, being helped", {}),
    ("1080x810", "touch", "choosing a message", {}), ("844x390", "touch", "choosing a message", {}),
    ("1080x810", "touch", "a wave, over a gun with one already", {}), ("844x390", "touch", "a wave, a friend held down", {}),
    ("844x390", "touch", "picking a loadout", {}), ("640x360", "touch", "picking a loadout, a warning", {}),
    ("1080x810", "touch", "picking a loadout", {}), ("844x390", "pad", "picking a loadout", {}),
)
CELL, GUTTER, HEAD = 1000, 28, 34
FILES = {"head": "oswald.ttf", "body": "robotocondensed.ttf", "stencil": "specialelite.ttf"}


def draw_sheet(path, fonts, layout=Hud):
    from PIL import Image, ImageDraw, ImageFont

    @lru_cache(None)
    def face(name, size):
        file = os.path.join(fonts or "", FILES[name])
        if fonts and os.path.exists(file):
            return ImageFont.truetype(file, max(size, 4))
        return ImageFont.load_default()

    wanted, cells = {name: (on, hunts) for name, on, hunts in situations()}, []
    for device, scheme, name, extra in SHEET:
        s = Screen(*next(d for d in PHONES + TABLETS if d[0] == device), scheme)
        on, hunts = wanted[name]
        plain = on.get("refusal") or on.get("unguided")
        cells.append((s, dict(NOTHING, clue="guide" if hunts and not plain else hunts, mixed=True, **on, name=name) | extra))
    rows = [cells[i:i + 2] for i in range(0, len(cells), 2)]
    heights = [max(math.ceil(s.height * CELL / s.width) for s, _ in row) + HEAD for row in rows]
    sheet = Image.new("RGB", (CELL * 2 + GUTTER * 3, sum(heights) + GUTTER * (len(rows) + 1)), (40, 42, 46))
    paint, top = ImageDraw.Draw(sheet), GUTTER
    for row, height in zip(rows, heights):
        for column, (s, at) in enumerate(row):
            left = GUTTER + column * (CELL + GUTTER)
            paint.text((left, top), f"{s.device}, {s.scheme}: {at['name']}", font=face("head", 20), fill=(235, 235, 235))
            sheet.paste(draw_screen(layout(s, at), CELL / s.width, face, Image, ImageDraw), (left, top + HEAD))
        top += height + GUTTER
    sheet.save(path)


def draw_screen(hud, k, face, Image, ImageDraw):
    s = hud.s
    w, h = CELL, math.ceil(s.height * k)
    picture = Image.new("RGB", (w, h))
    paint = ImageDraw.Draw(picture)
    for y in range(h):  # a night sky over a dark street
        shade = y / h
        paint.line((0, y, w, y), fill=(int(34 + 30 * shade), int(36 + 22 * shade), int(48 + 6 * shade)))
    over = Image.new("RGBA", (w, h))
    paint = ImageDraw.Draw(over)

    def at(*numbers):
        return tuple(round(n * k) for n in numbers)

    def write(words, name, size, place, colour, anchor):
        font = face(name, round(size * k / FACES[name][2]))
        paint.text(place, words, font=font, fill=(*colour, 255), anchor=anchor if hasattr(font, "path") else None)

    for piece in hud.pieces():
        for mark in piece.marks:
            if mark[0] == "panel":
                _, x, y, wide, tall, border, fill = mark
                box = at(x, y, x + wide, y + tall)
                if fill == "none":
                    continue
                if fill == "cross":
                    if tall > wide:
                        gap, length = 16 * k, CROSSHAIR["Length"] * k
                        cx, cy, half = hud.cx * k, hud.cy * k, max(k, 1)
                        for dx, dy in ((0, 1), (0, -1), (1, 0), (-1, 0)):
                            a, b = (cx + dx * gap, cy + dy * gap), (cx + dx * (gap + length), cy + dy * (gap + length))
                            paint.line((*a, *b), fill=(238, 234, 226, 230), width=round(half * 2))
                    continue
                if fill == "round":
                    thick, x0, y0, x1, y1 = *at(LAST["BracketThickness"]), *box
                    ring = Image.new("RGBA", over.size)
                    ImageDraw.Draw(ring).rounded_rectangle(box, *at(SHAPE["Modal"]), outline=(*COLOURS["text"], 255), width=thick)
                    third = (x1 - x0) * 0.3
                    for x in (x0, x1 - third):
                        half = (round(x), y0, round(x + third) + 1, y1 + 1)
                        over.paste(ring.crop(half), half[:2], ring.crop(half))
                    continue
                if fill == "brackets":  # alpha61's four
                    arm, thick = at(min(40, (tall - 4) / 2), 4)
                    x0, y0, x1, y1 = box
                    side = at(40)[0]
                    for cx, cy, dx, dy in ((x0, y0, 1, 1), (x1, y0, -1, 1), (x0, y1, 1, -1), (x1, y1, -1, -1)):
                        for ex, ey in ((cx + dx * side, cy + dy * thick), (cx + dx * thick, cy + dy * arm)):
                            corner = (min(cx, ex), min(cy, ey), max(cx, ex), max(cy, ey))
                            paint.rectangle(corner, fill=(*COLOURS["text"], 255))
                    continue
                if border:
                    paint.rectangle(at(x - border, y - border, x + wide + border, y + tall + border), fill=(108, 100, 88, 255))
                alpha = {"panel": 225, "raised": 215, "warning": 225, "roblox": 120}.get(fill, 255)
                paint.rectangle(box, fill=(*COLOURS["panel" if fill == "warning" else fill], alpha))
            elif mark[0] == "ring":
                _, cx, cy, radius, border, words, colour = mark
                if colour in ("ring", "quiet") and piece.name not in ("FIRE", "JUMP"):  # heavier at rest as well
                    border = T["RingIdle"]
                box = at(cx - radius - border, cy - radius - border, cx + radius + border, cy + radius + border)
                paint.ellipse(box, fill=(18, 17, 16, 120 if colour != "roblox" else 40), outline=(*COLOURS[colour], 255),
                              width=max(round(border * k), 1))
                seconds = words.isdigit()
                write(words, "body" if seconds else "head", SECONDS_SIZE if seconds else SMALL, at(cx, cy), COLOURS["text"], "mm")
            elif mark[0] == "text":
                _, words, size, name, x, y, colour = mark
                # Two marks the faces do not have, which Roblox draws from another.
                write(words.replace("◈", "$").replace("■", "!"), name, size, at(x, y + size / 2), COLOURS[colour], "lm")
    picture.paste(over, (0, 0), over)
    return picture


# ── main ────────────────────────────────────────────────────────────────────
def option(args, name):
    return args[args.index(name) + 1] if name in args and args.index(name) + 1 < len(args) else None


def print_table(screens):
    for s in screens:
        up = Hud(s, dict(NOTHING, name="table"))
        rest = Hud(s, dict(NOTHING, name="table", countdown=("BRACE", 10, True)))
        centre, _, _, _, largest, _, _ = rest.countdown_place()
        left, right, top = prompt_room(s)
        rows, wide = up.feed_shape()
        orders = card_top(s) + (HEADER_H if s.short else ORDERS_H)
        print(f"{s.name:16s} {s.width:4.0f}x{s.height:3.0f}  orders card {card_top(s):3.0f} to {orders:3.0f}, clue card to "
              f"{orders + GAP + TRACKER_H:3.0f}, 4 health bars {s.height - panel_foot(s) - stack_height(s, 4):3.0f} to "
              f"{s.height - panel_foot(s):3.0f}; feed {rows} x {wide:3.0f}; countdown at {centre:3.0f}, digits to {largest:g}"
              + (f"; prompt {left:.0f} to {right:.0f} at {top:.0f}; {pad_foot(s):.0f} under the pad" if s.touch else ""))
    said = {}
    for s in screens:
        for at in every_situation(False):
            for words in {hud.told() for hud in Hud.all(s, at)} - {""}:
                said.setdefault((at["name"], words), {})[s.name] = True
    print("No room for the whole countdown, so the line over the wave clock says it:")
    for (name, words), where in said.items():
        print(f"  {name}: {words}, on {', '.join(where)}")


def main():
    args = sys.argv[1:]
    touch = [Screen(*device, "touch") for device in PHONES + TABLETS]
    held = [Screen(*device, "pad") for device in PHONES + TABLETS]  # a controller clipped to one, or paired with it
    desktops = [Screen(*device, "mouse") for device in DESKTOPS]
    for build in ("alpha61", "alpha63"):
        if f"--{build}" in args:
            for (device, one, other), gap in sorted(older_faults(build, touch).items()):
                if one < other:
                    apart = f"{-gap:.0f} px over each other" if gap < 0 else f"{gap:.0f} px apart"
                    print(f"{device:9s} {the(one)} and {the(other)}: {apart}")
            return 0
    if option(args, "--sheet"):
        draw_sheet(option(args, "--sheet"), option(args, "--fonts"), Alpha61 if "--before" in args else Hud)
        return 0
    if "--table" in args:
        print_table(touch + held + desktops)

    pinned, layouts, still, worst = pin_faults(), 0, 0, {}
    for s in touch + held + desktops:
        for at in every_situation(True):
            for hud in Hud.all(s, at):
                layouts += 1
                for one, other, gap, need in faults(hud):
                    if (s.name, one, other) not in worst or gap < worst[s.name, one, other][0]:
                        worst[s.name, one, other] = (gap, need, at)
                if s.touch:
                    touch_faults(hud)
                if at["bonus"]:
                    bonus_faults(hud)
            # alpha61 had no bonus to have it anywhere, nor any of what is marked new, and its Campaign card was another.
            # Nor the guide's words on the clue card, which is as large with them as without.
            if s.scheme == "mouse" and not (at["bonus"] or at["new"] or at["campaign"]):
                still += unmoved(s, dict(at, clue=bool(at["clue"])))
    for (name, one, other), (gap, need, at) in worst.items():
        apart = f"{-gap:.0f} px over" if gap < 0 else f"{gap:.1f} px from"
        complain(f"{name}, {at['name']} ({at['survivors']} survivors, {at['abilities']} abilities"
                 f"{', a clue card' if at['clue'] else ''}): {the(one)} is {apart} {the(other)}"
                 + (f", which needs {need:g} clear" if need else ""))
    billboards()
    named = name_faults()
    told = guide_faults([s for s in touch if s.short])
    seen = [s for s in touch if s.device in ("844x390", "1080x810")]
    for build, had in (("alpha61", PHOTOGRAPHED), ("alpha63", REPORTED)):
        found = older_faults(build, seen)
        for device, one, others in had:
            for other in others:
                if (device, one, other) not in found:
                    complain(f"this check has gone blind: {build} had {the(one)} on {the(other)} on a {device}, and it "
                             "does not see it")
    if problems:
        print("touch hud: FAILED", file=sys.stderr)
        for problem in problems[:40]:
            print(f"  - {problem}", file=sys.stderr)
        if len(problems) > 40:
            print(f"  ... and {len(problems) - 40} more", file=sys.stderr)
        return 1
    print(f"touch hud: {layouts} layouts on {len(PHONES)} phones, {len(TABLETS)} tablets and {len(DESKTOPS)} desktops "
          f"(touch, a controller, a mouse): nothing on anything but {len(ALLOWED)} pairs written down, rings {RINGS_APART} apart, "
          f"{len(RESHAPED)} pieces rounder than alpha61's and in its places, "
          f"the prompt {PROMPT_APART} from the pad and the left column, the loadout card {PROMPT_APART} from the pad; "
          f"{named} words inside their buttons; {still} desktop layouts as alpha61 had them to the pixel; {told} lines of the Campaign's guide whole on every phone; "
          f"{' and '.join(name + '.lua' for name in ENTIRE)} and {pinned} functions and statements pinned")
    return 0


if __name__ == "__main__":
    try:
        code = main()
    except (OSError, KeyError, ValueError, AttributeError) as err:
        print(f"touch hud: FAILED\n  - could not read what this checks: {type(err).__name__}: {err}", file=sys.stderr)
        code = 1
    sys.exit(code)
