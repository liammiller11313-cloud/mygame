#!/usr/bin/env python3
"""
vote_board: the map vote's case files, laid out by UI/VoteBoardLayout, checked
over every screen the game is played on.

    python3 -I scripts/vote_board.py            check (check.sh runs this)
    python3 -I scripts/vote_board.py --table    also print the reference sizes

cardIn and fit below are line-for-line copies of src/client/UI/VoteBoardLayout.lua,
reading UITheme.VoteBoard. The statements VoteBoardLayout marks PINNED are read
back out of the Luau (PINS), so a change there that this file does not copy
fails here rather than drawing a vote nobody checked.

It sweeps 1920x1080, 2560x1440, 3840x2160, 1366x768, 1024x768, 844x390 (with an
iPhone's notch and home-bar insets), 667x375, 640x360, 800x360 and 2560x1080,
two to six maps, mouse and touch, with Roblox's top bar (58 px) and without, and
fails on: two cards overlapping; a card, a text or a button outside the safe
rect or above the top line (the LobbyClock strip and Roblox's buttons); a card
whose 1.06 winner would meet a header, a footer, the column or a button; two
texts or a text and a button overlapping; a card under 56 px on a side; a
button under 56 on touch or 44 with a mouse; a photo aspect outside its limits;
a card smaller than 1.5 times today's; and a text size under TextSize.Tiny.

Needs only Python 3; runs isolated (python3 -I) and puts scripts/ on sys.path
itself for campaign_lobby's table reader.
"""
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)

from campaign_lobby import table_numbers, tight  # noqa: E402

UI_THEME = os.path.join(ROOT, "src", "shared", "Config", "UITheme.lua")
LAYOUT_LUA = os.path.join(ROOT, "src", "client", "UI", "VoteBoardLayout.lua")

problems = []


def read(path):
    with open(path, encoding="utf-8") as handle:
        return handle.read()


THEME = read(UI_THEME)
B = table_numbers(THEME, "UITheme.VoteBoard = table.freeze(")
TEXT = table_numbers(THEME, "UITheme.TextSize = table.freeze(")
SCALE = table_numbers(THEME, "UITheme.Scale = table.freeze(")


def clamp(value, low, high):
    return min(max(value, low), high)


def rect(x, y, w, h):
    return dict(x=x, y=y, w=w, h=h)


# ── the mirror ──────────────────────────────────────────────────────────────
def border_for(w):
    return clamp(B["BorderFrac"] * w, B["BorderMin"], B["BorderMax"])


def strip_for(h, compact):
    low = B["StripMinCompact"] if compact else B["StripMin"]
    return clamp(B["StripFrac"] * h, low, B["StripMax"])


def card_in(cell_w, cell_h, compact):
    aspect_min = B["AspectMinCompact"] if compact else B["AspectMin"]
    aspect_max = B["AspectMax"]
    low = B["StripMinCompact"] if compact else B["StripMin"]
    w, h = cell_w, cell_h
    b, s = border_for(w), strip_for(h, compact)
    photo_w, photo_h = w - 2 * b, h - b - s
    if photo_w <= 0 or photo_h <= 0:
        return None
    if photo_w / photo_h > aspect_max:
        photo_w = aspect_max * photo_h
        w = photo_w + 2 * b
        for _ in range(4):
            b = border_for(w)
            w = photo_w + 2 * b
    elif photo_w / photo_h < aspect_min:
        photo_h = photo_w / aspect_min
        h = (photo_h + b) / (1 - B["StripFrac"])
        s = B["StripFrac"] * h
        if s < low:
            s = low
            h = photo_h + b + s
        elif s > B["StripMax"]:
            s = B["StripMax"]
            h = photo_h + b + s
    b, s = border_for(w), strip_for(h, compact)
    return dict(w=w, h=h, border=b, strip=s, photoW=w - 2 * b, photoH=h - b - s)


def place_chrome(board, width, height, margin, grid_left, grid_right):
    compact = board["compact"]
    top = board["top"]
    button_h = B["ButtonHeightTouch"] if board["touch"] else B["ButtonHeight"]
    if board["shell"] == "TOP":
        header_h = B["HeaderTopCompact"] if compact else B["HeaderTop"]
        footer_h = B["FooterTopCompact"] if compact else B["FooterTop"]
        header = rect(margin, top, width - 2 * margin, header_h)
        footer = rect(margin, height - margin - footer_h, width - 2 * margin, footer_h)
        board["header"], board["footer"] = header, footer
        if compact:
            sw = B["SecondsWidthCompact"]
            board["kicker"] = None
            board["title"] = rect(header["x"], header["y"], header["w"] - sw - 8 - B["DecidedWidthCompact"] - 8,
                                  B["TitleRowCompact"])
            board["seconds"] = rect(header["x"] + header["w"] - sw, header["y"], sw, B["TitleRowCompact"])
            board["fuse"] = rect(header["x"], header["y"] + 42, header["w"], B["FuseTrack"])
            board["decided"] = rect(board["seconds"]["x"] - 8 - B["DecidedWidthCompact"], header["y"] + 6,
                                    B["DecidedWidthCompact"], B["DecidedHeightCompact"])
        else:
            sw = B["SecondsWidth"]
            side = B["DecidedWidth"] + 8
            board["kicker"] = rect(header["x"] + side, header["y"], header["w"] - 2 * side, B["KickerRow"])
            board["title"] = rect(header["x"] + side, header["y"] + 18, header["w"] - 2 * side, B["TitleRow"])
            row_y = header["y"] + 18 + B["TitleRow"] + 4
            board["seconds"] = rect(grid_right - sw, row_y, sw, B["FuseRow"] - 2)
            board["fuse"] = rect(grid_left, row_y + (B["FuseRow"] - 2) / 2 - 2, grid_right - grid_left - sw - 12,
                                 B["FuseTrack"])
            board["decided"] = rect(header["x"], header["y"] + 18 + (B["TitleRow"] - B["DecidedHeight"]) / 2,
                                    B["DecidedWidth"], B["DecidedHeight"])
        menu = rect(footer["x"], footer["y"] + footer["h"] - button_h, B["MenuButtonWidth"], button_h)
        hide = rect(footer["x"] + footer["w"] - B["HideButtonWidth"], menu["y"], B["HideButtonWidth"], button_h)
        board["menu"], board["hide"] = menu, hide
        board["turnout"] = rect(menu["x"] + menu["w"] + 16, menu["y"], hide["x"] - 16 - (menu["x"] + menu["w"] + 16),
                                button_h)
        board["dossier"] = None
        board["hint"] = None
        return
    column_w = B["ColumnCompact"] if compact else B["Column"]
    pad = B["ColumnPadCompact"] if compact else B["ColumnPad"]
    column = rect(margin, top, column_w, height - margin - top)
    inner = column_w - pad
    board["header"], board["footer"] = column, None
    y = column["y"]
    if compact:
        board["kicker"] = None
        board["title"] = rect(column["x"], y, inner, 2 * B["TitleRowCompact"])
        y = board["title"]["y"] + board["title"]["h"] + 6
        sw, fuse_row = B["SecondsWidthCompact"], B["FuseRowCompact"]
        decided_w, decided_h, turnout_row = B["DecidedWidthCompact"], B["DecidedHeightCompact"], B["TurnoutRowCompact"]
    else:
        board["kicker"] = rect(column["x"], y, inner, B["KickerRow"])
        board["title"] = rect(column["x"], y + 18, inner, 2 * B["TitleRow"])
        y = board["title"]["y"] + board["title"]["h"] + 10
        sw, fuse_row = B["SecondsWidth"], B["FuseRowCompact"]
        decided_w, decided_h, turnout_row = B["DecidedWidth"], B["DecidedHeight"], B["TurnoutRow"]
    board["seconds"] = rect(column["x"] + inner - sw, y, sw, fuse_row)
    board["fuse"] = rect(column["x"], y + fuse_row / 2 - 2, inner - sw - 12, B["FuseTrack"])
    y += fuse_row + 4
    board["decided"] = rect(column["x"], y, decided_w, decided_h)
    y += decided_h + B["RowGap"]
    board["turnout"] = rect(column["x"], y, inner, turnout_row)
    y += turnout_row + 12
    menu_w, hide_w = min(B["MenuButtonWidth"], inner), B["HideButtonWidth"]
    if menu_w + 8 + hide_w > inner:
        menu_w = (inner - 8) / 2
        hide_w = menu_w
    menu = rect(column["x"], column["y"] + column["h"] - button_h, menu_w, button_h)
    board["menu"] = menu
    board["hide"] = rect(column["x"] + inner - hide_w, menu["y"], hide_w, button_h)
    board["hint"] = rect(column["x"], menu["y"] - B["RowGap"] - B["HintRow"], inner, B["HintRow"])
    slip = board["hint"]["y"] - 12 - y
    board["dossier"] = rect(column["x"], y, inner, slip) if slip >= B["SlipMin"] else None


def fit(width, height, count, top_inset, touch):
    n = max(int(math.floor(count)), 1)
    compact = height < B["CompactHeight"]
    margin = B["MarginCompact"] if compact else B["Margin"]
    gap = B["GapCompact"] if compact else B["Gap"]
    top = max(B["TopMin"], top_inset + B["TopClear"])
    bottom = height - margin
    best = None
    for shell in ("TOP", "SIDE"):
        if shell == "TOP":
            header_h = B["HeaderTopCompact"] if compact else B["HeaderTop"]
            footer_h = B["FooterTopCompact"] if compact else B["FooterTop"]
            area = rect(margin, top + header_h, width - 2 * margin, bottom - footer_h - (top + header_h))
        else:
            column_w = B["ColumnCompact"] if compact else B["Column"]
            area = rect(margin + column_w + gap, top, width - 2 * margin - column_w - gap, bottom - top)
        if area["w"] > 0 and area["h"] > 0:
            for rows in (1, 2, 3):
                cols = math.ceil(n / rows)
                allowed = not (rows > 1 and n <= 3) and (rows - 1) * cols < n
                if allowed:
                    cell_w = (area["w"] - (cols - 1) * gap) / (cols + B["GrowRoom"])
                    cell_h = (area["h"] - (rows - 1) * gap) / (rows + B["GrowRoom"])
                    card = card_in(cell_w, cell_h, compact)
                    if card:
                        ok = min(card["w"], card["h"]) >= B["CardMinShort"]
                        score = card["photoW"] * card["photoH"]
                        if best is None or (ok and not best["ok"]) or (ok == best["ok"] and score > best["score"] + 1e-6):
                            best = dict(shell=shell, rows=rows, cols=cols, card=card, area=area, ok=ok, score=score)
    if best is None:
        side = B["CardMinShort"]
        best = dict(shell="TOP", rows=1, cols=n, ok=False, score=0,
                    card=dict(w=side, h=side, border=B["BorderMin"], strip=0, photoW=side - 2 * B["BorderMin"],
                              photoH=side),
                    area=rect(margin, top, max(width - 2 * margin, side), max(bottom - top, side)))
    card, area, rows, cols = best["card"], best["area"], best["rows"], best["cols"]
    block_h = rows * card["h"] + (rows - 1) * gap
    block_y = area["y"] + (area["h"] - block_h) / 2
    cards = []
    grid_left, grid_right = math.inf, -math.inf
    for index in range(1, n + 1):
        row, col = (index - 1) // cols, (index - 1) % cols
        in_row = n - row * cols if row == rows - 1 else cols
        row_w = in_row * card["w"] + (in_row - 1) * gap
        row_x = area["x"] + (area["w"] - row_w) / 2
        cell = rect(row_x + col * (card["w"] + gap), block_y + row * (card["h"] + gap), card["w"], card["h"])
        cards.append(cell)
        grid_left = min(grid_left, cell["x"])
        grid_right = max(grid_right, cell["x"] + cell["w"])
    board = dict(shell=best["shell"], compact=compact, touch=touch, rows=rows, cols=cols, top=top, card=card,
                 cards=cards, ok=best["ok"])
    place_chrome(board, width, height, margin, grid_left, grid_right)
    return board


# ── the checks ──────────────────────────────────────────────────────────────
# (name, width, height, left inset, right inset, bottom inset) in real px.
SCREENS = (
    ("1920x1080", 1920, 1080, 0, 0, 0),
    ("2560x1440", 2560, 1440, 0, 0, 0),
    ("3840x2160", 3840, 2160, 0, 0, 0),
    ("1366x768", 1366, 768, 0, 0, 0),
    ("1024x768", 1024, 768, 0, 0, 0),
    ("844x390 notch", 844, 390, 47, 47, 21),
    ("667x375", 667, 375, 0, 0, 0),
    ("640x360", 640, 360, 0, 0, 0),
    ("800x360", 800, 360, 0, 0, 0),
    ("2560x1080", 2560, 1080, 0, 0, 0),
)
TOPBARS = (58, 0)
COUNTS = range(2, 7)

# Reference rows the contract promises: (screen, maps) -> (shell, rows, cols, card w, card h), ref px.
GOLDEN = {
    ("1920x1080", 4): ("SIDE", 2, 2, 566.2, 372.0),
    ("1920x1080", 3): ("TOP", 1, 3, 479.5, 411.0),
    ("1024x768", 4): ("TOP", 2, 2, 477.0, 287.0),
    ("640x360", 4): ("SIDE", 2, 2, 278.9, 173.3),
    ("640x360", 3): ("TOP", 1, 3, 253.2, 233.0),
}

# VoteBoardLayout.lua's statements this file copies, comment-blind and wrapping-blind.
PINS = (
    "local cellW = (area.w - (cols - 1) * gap) / (cols + BOARD.GrowRoom)",
    "local cellH = (area.h - (rows - 1) * gap) / (rows + BOARD.GrowRoom)",
    "local allowed = not (rows > 1 and n <= 3) and (rows - 1) * cols < n",
    "local top = math.max(BOARD.TopMin, topInset + BOARD.TopClear)",
    "return math.clamp(BOARD.BorderFrac * w, BOARD.BorderMin, BOARD.BorderMax)",
    "return math.clamp(BOARD.StripFrac * h, low, BOARD.StripMax)",
    "photoW = aspectMax * photoH w = photoW + 2 * b for _ = 1, 4 do b = borderFor(w) w = photoW + 2 * b end",
    "photoH = photoW / aspectMin h = (photoH + b) / (1 - BOARD.StripFrac) s = BOARD.StripFrac * h if s < low then "
    "s = low h = photoH + b + s elseif s > BOARD.StripMax then s = BOARD.StripMax h = photoH + b + s end",
    "if best == nil or (ok and not best.ok) or (ok == best.ok and score > best.score + 1e-6) then",
    "local inRow = if row == rows - 1 then n - row * cols else cols",
)


def factor_for(height):
    return clamp(height / 900.0, SCALE["Min"], SCALE["Max"])


def overlaps(a, b):
    return a["x"] < b["x"] + b["w"] and b["x"] < a["x"] + a["w"] and a["y"] < b["y"] + b["h"] and b["y"] < a["y"] + a["h"]


def grown(r, frac):
    dx, dy = r["w"] * frac / 2, r["h"] * frac / 2
    return rect(r["x"] - dx, r["y"] - dy, r["w"] + 2 * dx, r["h"] + 2 * dy)


def rotated(r, degrees):
    a = math.radians(abs(degrees))
    w = r["w"] * math.cos(a) + r["h"] * math.sin(a)
    h = r["h"] * math.cos(a) + r["w"] * math.sin(a)
    return rect(r["x"] + r["w"] / 2 - w / 2, r["y"] + r["h"] / 2 - h / 2, w, h)


def today_card(real_w, factor, n):
    """The vote card before the case files (MapVoteController's old layoutPanel)."""
    available = real_w / factor
    wanted = 320 * n + 18 * (n - 1)
    room = max(available - 68, 240)
    shrink = min(room / max(wanted, 1), 1)
    return math.floor(320 * shrink), math.floor(146 * shrink)


def inside(r, width, height):
    return r["x"] >= -1e-6 and r["y"] >= -1e-6 and r["x"] + r["w"] <= width + 1e-6 and r["y"] + r["h"] <= height + 1e-6


def check_board(label, board, width, height, real_w, factor, n):
    faults = []
    cards = board["cards"]
    chrome = [k for k in ("header", "footer", "menu", "hide", "kicker", "title", "seconds", "fuse", "decided",
                          "turnout", "dossier", "hint") if board.get(k)]
    for i, c in enumerate(cards):
        if not inside(c, width, height):
            faults.append(f"card {i + 1} is outside the safe rect")
        if c["y"] < board["top"] - 1e-6:
            faults.append(f"card {i + 1} reaches above the top line (the clock strip and Roblox's buttons)")
        if min(c["w"], c["h"]) < B["CardMinShort"] - 1e-6:
            faults.append(f"card {i + 1} is {min(c['w'], c['h']):.1f} on its short side, under {B['CardMinShort']:g}")
        for j in range(i + 1, len(cards)):
            if overlaps(c, cards[j]):
                faults.append(f"cards {i + 1} and {j + 1} overlap")
        g = grown(c, B["GrowRoom"] * 0.97)
        for key in chrome:
            other = rotated(board[key], B["DecidedTilt"]) if key == "decided" else board[key]
            if overlaps(g, other):
                faults.append(f"card {i + 1}'s 1.06 winner meets the {key}")
    card = board["card"]
    aspect = card["photoW"] / card["photoH"]
    low = B["AspectMinCompact"] if board["compact"] else B["AspectMin"]
    if aspect < low - 1e-3 or aspect > B["AspectMax"] + 1e-3:
        faults.append(f"the photo is {aspect:.2f}:1, outside {low:g} to {B['AspectMax']:g}")
    tap = B["ButtonHeightTouch"] if board["touch"] else B["ButtonHeight"]
    for key in ("menu", "hide"):
        if min(board[key]["w"], board[key]["h"]) < tap - 1e-6:
            faults.append(f"the {key} button is under {tap:g}")
        if not inside(board[key], width, height):
            faults.append(f"the {key} button is outside the safe rect")
    if overlaps(board["menu"], board["hide"]):
        faults.append("MAIN MENU meets HIDE")
    # Nothing above the top line, the buttons included: Roblox's own buttons live there.
    for key in chrome:
        r = rotated(board[key], B["DecidedTilt"]) if key == "decided" else board[key]
        if r["y"] < board["top"] - 1e-6:
            faults.append(f"the {key} reaches above the top line (the clock strip and Roblox's buttons)")
    texts = [k for k in ("kicker", "title", "seconds", "decided", "turnout", "dossier", "hint") if board.get(k)]
    for i, k1 in enumerate(texts):
        r1 = rotated(board[k1], B["DecidedTilt"]) if k1 == "decided" else board[k1]
        for k2 in texts[i + 1:]:
            r2 = rotated(board[k2], B["DecidedTilt"]) if k2 == "decided" else board[k2]
            if overlaps(r1, r2):
                faults.append(f"the {k1} meets the {k2}")
        for k2 in ("menu", "hide"):
            if overlaps(r1, board[k2]):
                faults.append(f"the {k1} meets the {k2} button")
    tw, th = today_card(real_w, factor, n)
    if card["w"] * card["h"] < 1.5 * tw * th - 1e-6:
        faults.append(f"a {card['w']:.0f}x{card['h']:.0f} card is under 1.5 times today's {tw}x{th}")
    for fault in faults:
        problems.append(f"{label}: {fault}")
    return not faults


def main():
    table = "--table" in sys.argv[1:]
    try:
        luau = tight(read(LAYOUT_LUA))
        for pin in PINS:
            if tight(pin) not in luau:
                problems.append(f"VoteBoardLayout.lua no longer has `{pin[:70]}...`: copy the change into vote_board.py")
        for key in ("NameMin", "ObjectiveSize", "StampSize", "NextStampSize"):
            if B[key] < TEXT["Tiny"]:
                problems.append(f"UITheme.VoteBoard.{key} is {B[key]:g}, under TextSize.Tiny ({TEXT['Tiny']:g})")
        checked = 0
        for name, real_w, real_h, inset_l, inset_r, inset_b in SCREENS:
            factor = factor_for(real_h)
            width = (real_w - inset_l - inset_r) / factor
            height = (real_h - inset_b) / factor
            for n in COUNTS:
                for touch in (False, True):
                    for topbar in TOPBARS:
                        board = fit(width, height, n, topbar / factor, touch)
                        label = f"{name}, {n} maps, {'touch' if touch else 'mouse'}, top bar {topbar}"
                        check_board(label, board, width, height, real_w, factor, n)
                        checked += 1
                golden = GOLDEN.get((name, n))
                if golden:
                    board = fit(width, height, n, TOPBARS[0] / factor, False)
                    got = (board["shell"], board["rows"], board["cols"], board["card"]["w"], board["card"]["h"])
                    if got[:3] != golden[:3] or abs(got[3] - golden[3]) > 1 or abs(got[4] - golden[4]) > 1:
                        problems.append(f"{name}, {n} maps: fit gives {got[0]} {got[1]}x{got[2]} "
                                        f"{got[3]:.1f}x{got[4]:.1f}, the contract says {golden}")
                if table and n in (2, 3, 4):
                    board = fit(width, height, n, TOPBARS[0] / factor, False)
                    c = board["card"]
                    tw, th = today_card(real_w, factor, n)
                    print(f"{name:14s} {n} maps  {board['shell']:4s} {board['rows']}x{board['cols']}  card "
                          f"{c['w']:6.1f}x{c['h']:5.1f} ref = {c['w'] * factor:4.0f}x{c['h'] * factor:4.0f} px  "
                          f"photo {c['photoW'] * factor:4.0f}x{c['photoH'] * factor:4.0f} px  (today "
                          f"{tw * factor:.0f}x{th * factor:.0f})")
    except (OSError, KeyError, ValueError, ZeroDivisionError) as err:
        problems.append(f"could not read what this checks: {type(err).__name__}: {err}")
        checked = 0
    if problems:
        print("vote board: FAILED", file=sys.stderr)
        for problem in problems[:40]:
            print(f"  - {problem}", file=sys.stderr)
        if len(problems) > 40:
            print(f"  ... and {len(problems) - 40} more", file=sys.stderr)
        return 1
    print(f"vote board: {checked} boards fit (10 screens, 2-6 maps, mouse and touch, with and without the top bar): "
          f"no overlaps, every card 1.5x today's or more, photos {B['AspectMinCompact']:g}-{B['AspectMax']:g}:1, "
          f"targets and text at size; {len(PINS)} VoteBoardLayout statements pinned")
    return 0


if __name__ == "__main__":
    sys.exit(main())
