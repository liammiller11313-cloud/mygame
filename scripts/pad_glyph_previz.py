#!/usr/bin/env python3
"""
pad_glyph_previz.py — render the touch-pad glyph table from a Lua source file.

    python3 scripts/pad_glyph_previz.py src/client/UI/PadGlyph.lua out.png

Reads the `local GLYPHS ... = { Name = { { "kind", ... }, ... }, ... }` table out
of the file (comments are stripped first), checks every part, and draws a sheet:
one row per glyph; columns are idle / held / cooling / named at the phone scale
(0.75) and at 1.0, each over a dark and a bright world colour. Cooling is any
button a press would do nothing on (an ability on its clock, FIRE with a
defibrillator up, most of them for somebody who is down): UITheme.PadIcon's
Cooling ink and CoolingRing edge on its darker CoolingFill. Named is the smaller
picture that has its word under it (BUTTON NAMES; the word itself is not drawn).
A second file, <out>_zoom.png, is the phone-size idle column at 4x for shape
review, with the named one under it.

Part kinds, units in a 100x100 box, origin top-left, y down, rotation in degrees
clockwise (Roblox GuiObject.Rotation):
  { "bar",  x, y, w, h, r }          filled rectangle, its corners taken off (CORNER)
  { "pill", x, y, w, h, r }          rectangle with fully rounded ends
  { "dot",  x, y, d }                filled circle
  { "ring", x, y, d, t }             circle outline: outer diameter d, stroke t
  { "arc",  x, y, d, t, side, keep } ring clipped by a box over its outer extent;
                                     side R/L/T/B is the side cut away, keep the
                                     fraction of d left standing
  { "dome", x, y, w, h, keep }       pill clipped to its top `keep` fraction

Exit status 1 when a part is malformed or reaches outside the box by more than
2 units, so it can be run as a check.

Needs Pillow (pip install pillow); use whichever python3 has it. It is a
look-before-you-ship tool for whoever edits the table, not part of check.sh.
"""
import math
import re
import sys

from PIL import Image, ImageDraw

SS = 8
SCALE = 0.62  # UITheme.PadIcon.Scale: the glyph box as a fraction of the button
NAMED = (0.46, 0.37)  # TouchController's NAMED: the same with a word under it, and where its middle comes
CORNER = 3  # PadGlyph's BAR_CORNER

PANEL = (21, 20, 15)
BORDER = (109, 99, 84)
BORDER_BRIGHT = (170, 120, 52)
ACCENT_BRIGHT = (255, 176, 66)
TEXT_PRIMARY = (240, 236, 228)
TEXT_SECONDARY = (154, 147, 136)

# The button fill's opacity (1 - BackgroundTransparency) in each state:
# TouchController's 0.45 at rest, 0.22 on FIRE and JUMP, 0.1 held, and
# UITheme.PadIcon.CoolingFill (0.25) for a button a press would do nothing on.
FILL_IDLE = 0.55
FILL_HEAVY = 0.78
FILL_HELD = 0.9
FILL_COOLING = 0.75

# Which button each glyph sits on in the game, for its size in reference px.
# FIRE is 86, JUMP 80 and RELOAD 60; Back sits on AIM and so takes the default 64.
# Cancel is the touch CANCEL under an ability placement, a 56-tall bar whose X is
# drawn at PadIcon.Scale of that height, which a 56 circle here reproduces.
SIZE = {"Shoot": 86, "Throw": 86, "Heal": 86, "Pills": 86, "Next": 86, "Jump": 80, "Reload": 60, "Cancel": 56}
# FIRE's and JUMP's: a held button's ring and a darker fill at rest as well.
HEAVY = {"Shoot", "Throw", "Heal", "Pills", "Next", "Jump"}
ARITY = {"bar": 6, "pill": 6, "dot": 4, "ring": 5, "arc": 7, "dome": 6}


def parse(path):
    text = open(path, encoding="utf-8").read()
    text = re.sub(r"--\[(=*)\[.*?\]\1\]", "", text, flags=re.S)
    text = re.sub(r"--[^\n]*", "", text)
    m = re.search(r"local\s+GLYPHS\b[^=]*=\s*\{", text)
    if not m:
        sys.exit("no `local GLYPHS = {` table in " + path)
    i = m.end() - 1
    depth, j = 0, i
    while j < len(text):
        if text[j] == "{":
            depth += 1
        elif text[j] == "}":
            depth -= 1
            if depth == 0:
                break
        j += 1
    body = text[i + 1 : j]
    glyphs = {}
    for gm in re.finditer(r"(\w+)\s*=\s*\{((?:[^{}]|\{[^{}]*\})*)\}", body):
        parts = []
        for pm in re.finditer(r"\{([^{}]*)\}", gm.group(2)):
            fields = [f.strip() for f in pm.group(1).split(",") if f.strip()]
            kind = fields[0].strip('"')
            vals = []
            for f in fields[1:]:
                vals.append(f.strip('"') if f.startswith('"') else float(f))
            parts.append(tuple([kind] + vals))
        glyphs[gm.group(1)] = parts
    return glyphs


def check(glyphs):
    bad = []
    for name, parts in glyphs.items():
        if not parts:
            bad.append(f"{name}: no parts")
        for p in parts:
            kind = p[0]
            if kind not in ARITY or len(p) != ARITY[kind]:
                bad.append(f"{name}: malformed part {p}")
                continue
            x, y = p[1], p[2]
            if kind in ("bar", "pill"):
                w, h, r = p[3], p[4], math.radians(p[5])
                ex = abs(w / 2 * math.cos(r)) + abs(h / 2 * math.sin(r))
                ey = abs(w / 2 * math.sin(r)) + abs(h / 2 * math.cos(r))
            elif kind == "dome":
                ex, ey = p[3] / 2, p[4] / 2
            else:
                ex = ey = p[3] / 2
            if x - ex < -2 or x + ex > 102 or y - ey < -2 or y + ey > 102:
                bad.append(f"{name}: {p} reaches outside the 100 box")
            if kind in ("arc",) and p[5] not in ("R", "L", "T", "B"):
                bad.append(f"{name}: arc side must be R/L/T/B, got {p[5]}")
    return bad


def blend(a, b, alpha):
    return tuple(int(round(a[k] * (1 - alpha) + b[k] * alpha)) for k in range(3))


def draw_part(mask, p, ox, oy, s):
    d = ImageDraw.Draw(mask)
    kind = p[0]
    if kind in ("bar", "pill"):
        _, x, y, w, h, r = p
        round_off = min(w, h) / 2 if kind == "pill" else min(CORNER, min(w, h) / 2)
        m = Image.new("L", (int(w * s) + 4, int(h * s) + 4), 0)
        ImageDraw.Draw(m).rounded_rectangle([2, 2, 2 + w * s, 2 + h * s], radius=round_off * s, fill=255)
        m = m.rotate(-r, resample=Image.BICUBIC, expand=True)
        mask.paste(255, (int(ox + x * s - m.width / 2), int(oy + y * s - m.height / 2)), m)
    elif kind == "dot":
        _, x, y, dia = p
        cx, cy, rr = ox + x * s, oy + y * s, dia * s / 2
        d.ellipse([cx - rr, cy - rr, cx + rr, cy + rr], fill=255)
    elif kind in ("ring", "arc"):
        x, y, dia, t = p[1:5]
        cx, cy, ro, ri = ox + x * s, oy + y * s, dia * s / 2, (dia - 2 * t) * s / 2
        m = Image.new("L", mask.size, 0)
        dd = ImageDraw.Draw(m)
        dd.ellipse([cx - ro, cy - ro, cx + ro, cy + ro], fill=255)
        dd.ellipse([cx - ri, cy - ri, cx + ri, cy + ri], fill=0)
        if kind == "arc":
            side, keep = p[5], p[6]
            L, T, R, B = cx - ro, cy - ro, cx + ro, cy + ro
            box = {
                "R": [L, T, L + keep * 2 * ro, B],
                "L": [R - keep * 2 * ro, T, R, B],
                "B": [L, T, R, T + keep * 2 * ro],
                "T": [L, B - keep * 2 * ro, R, B],
            }[side]
            clip = Image.new("L", mask.size, 0)
            ImageDraw.Draw(clip).rectangle(box, fill=255)
            m = Image.composite(m, Image.new("L", mask.size, 0), clip)
        mask.paste(255, (0, 0), m)
    elif kind == "dome":
        _, x, y, w, h, keep = p
        cx, cy = ox + x * s, oy + y * s
        L, T = cx - w * s / 2, cy - h * s / 2
        m = Image.new("L", mask.size, 0)
        dd = ImageDraw.Draw(m)
        dd.rounded_rectangle([L, T, L + w * s, T + h * s], radius=min(w, h) * s / 2, fill=255)
        dd.rectangle([0, T + keep * h * s, mask.size[0], mask.size[1]], fill=0)
        mask.paste(255, (0, 0), m)


def button(parts, size_px, world, fill, fill_alpha, ring, ring_px, ink, place=(SCALE, 0.5)):
    pad = int(ring_px) + 3
    W = int(size_px + 2 * pad)
    big = W * SS
    img = Image.new("RGB", (big, big), world)
    fm = Image.new("L", (big, big), 0)
    ImageDraw.Draw(fm).ellipse([pad * SS, pad * SS, (pad + size_px) * SS, (pad + size_px) * SS], fill=255)
    img.paste(blend(world, fill, fill_alpha), (0, 0), fm)
    rm = Image.new("L", (big, big), 0)
    dr = ImageDraw.Draw(rm)
    o = ring_px * SS
    dr.ellipse([pad * SS - o, pad * SS - o, (pad + size_px) * SS + o, (pad + size_px) * SS + o], fill=255)
    dr.ellipse([pad * SS, pad * SS, (pad + size_px) * SS, (pad + size_px) * SS], fill=0)
    img.paste(ring, (0, 0), rm)
    box = size_px * place[0]
    s = box * SS / 100.0
    left, top = ((pad + size_px * middle - box / 2) * SS for middle in (0.5, place[1]))
    gm = Image.new("L", (big, big), 0)
    for p in parts:
        draw_part(gm, p, left, top, s)
    img.paste(ink, (0, 0), gm)
    return img.resize((W, W), Image.LANCZOS)


def sheet(glyphs, out):
    worlds = [(70, 72, 78), (190, 192, 200)]
    rows = []
    for name, parts in glyphs.items():
        size = SIZE.get(name, 64)
        row = []
        heavy = name in HEAVY
        for sc in (0.75, 1.0):
            rest = (3 if heavy else 2) * sc
            for state in ("idle", "held", "cooling", "named"):
                for world in worlds:
                    if state == "held":
                        fa, ring, rp, ink = FILL_HELD, ACCENT_BRIGHT, 3 * sc, ACCENT_BRIGHT
                    elif state == "cooling":
                        fa, ring, rp, ink = FILL_COOLING, BORDER, rest, TEXT_SECONDARY
                    else:
                        fa, ring, rp, ink = FILL_HEAVY if heavy else FILL_IDLE, BORDER_BRIGHT, rest, TEXT_PRIMARY
                    place = NAMED if state == "named" else (SCALE, 0.5)
                    row.append(button(parts, size * sc, world, PANEL, fa, ring, rp, ink, place))
        rows.append((name, row))
    cw = max(im.width for _, r in rows for im in r) + 6
    ch = max(im.height for _, r in rows for im in r) + 6
    big = Image.new("RGB", (cw * len(rows[0][1]) + 110, ch * len(rows)), (30, 30, 30))
    d = ImageDraw.Draw(big)
    for i, (name, row) in enumerate(rows):
        d.text((4, i * ch + ch // 2 - 6), name, fill=(220, 220, 220))
        for j, im in enumerate(row):
            big.paste(im, (110 + j * cw, i * ch))
    big.save(out)
    # One cell per glyph, as wide as the largest zoomed button. A fixed 240 cut
    # FIRE's 86-pixel button (288 at 4x) off and let its neighbour paint over it.
    cell = max(row[0].width for _, row in rows) * 4
    zoom = Image.new("RGB", (len(rows) * cell, cell * 2), (30, 30, 30))
    for i, (_, row) in enumerate(rows):
        for j, im in enumerate((row[0], row[6])):  # idle, and named
            zoom.paste(im.resize((im.width * 4, im.height * 4), Image.NEAREST), (i * cell, j * cell))
    zoom.save(out.rsplit(".", 1)[0] + "_zoom.png")


if __name__ == "__main__":
    if len(sys.argv) < 3:
        sys.exit(__doc__)
    glyphs = parse(sys.argv[1])
    problems = check(glyphs)
    for line in problems:
        print("PROBLEM", line)
    sheet(glyphs, sys.argv[2])
    print(f"{len(glyphs)} glyphs, {sum(len(v) for v in glyphs.values())} parts -> {sys.argv[2]}")
    sys.exit(1 if problems else 0)
