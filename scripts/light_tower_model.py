#!/usr/bin/env python3
"""
The light tower: Campaign's capture point, built in code. A portable
work-light tower: a single-axle trailer on four outriggers, an amber
generator housing, a telescoping mast and a crown of four floodlights.

    python3 scripts/light_tower_model.py --luau src/server/Assets/LightTowerModel.lua
        regenerates the Luau builder (and runs stylua on it when stylua is
        on PATH). Needs nothing but Python 3.

    python3 scripts/light_tower_model.py --render tower.png [--crown]
        renders a preview sheet: unlit, lit, rear and panel views, or with
        --crown the light crown, a top view and the pool of light it throws.
        Needs numpy and pillow (pip install numpy pillow).

Edit the geometry below and regenerate; never hand-edit LightTowerModel.lua.
To change the look in Studio instead, see studio-scripts/BuildLightTower.lua:
a model saved as ReplicatedStorage > Assets > Objectives > Light Tower always wins.

Origin: the mast's foot on the ground. +X is the tongue end.
The shared machinery (CFrame maths, Luau, renderer) is scripts/modelkit.py.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from modelkit import D, Kit, Ref, along, ang, at, axis_y, axis_z, emit_luau, render  # noqa: E402

kit = Kit()
part = kit.part
group = kit.group

# ── Palette (matches UITheme: Accent 226,148,44 / AccentDim 132,84,24) ───────
PAINT = kit.color("PAINT", (226, 148, 44))
PAINT_DIM = kit.color("PAINT_DIM", (132, 84, 24))
FRAME = kit.color("FRAME", (50, 51, 54))
STEEL = kit.color("STEEL", (118, 120, 124))
ALU = kit.color("ALUMINIUM", (176, 179, 184))
DARK = kit.color("DARK", (34, 34, 36))
BLACK = kit.color("BLACK", (22, 22, 24))
RUBBER = kit.color("RUBBER", (30, 30, 32))
CHROME = kit.color("CHROME", (198, 200, 204))
HAZARD = kit.color("HAZARD", (236, 190, 36))
RED = kit.color("RED", (168, 30, 26))
LENS = kit.color("LENS", (206, 211, 216))
AMBER = kit.color("AMBER", (255, 150, 40))
WHITE = kit.color("WHITE", (228, 228, 228))
BLUE = kit.color("BLUE", (40, 68, 122))

# ── The lights ──────────────────────────────────────────────────────────────
LIGHT_COLOR = (255, 224, 172)
kit.light(
    "flood",
    "SpotLight",
    Face="Front",
    Color=Ref("LightTowerModel.LightColor", LIGHT_COLOR),
    Range=Ref("LightTowerModel.LightRange", 42),
    Angle=Ref("LightTowerModel.LightAngle", 100),
    Brightness=Ref("LightTowerModel.LightBrightness", 2.6),
    Shadows=False,
    Enabled=False,
)
kit.light(
    "fill",
    "PointLight",
    Color=Ref("LightTowerModel.LightColor", LIGHT_COLOR),
    Range=Ref("LightTowerModel.FillRange", 16),
    Brightness=Ref("LightTowerModel.FillBrightness", 1.1),
    Shadows=False,
    Enabled=False,
)

# ── The trailer ─────────────────────────────────────────────────────────────
DECK_X0, DECK_X1 = -2.3, 6.1
DECK_CX = (DECK_X0 + DECK_X1) / 2
DECK_LEN = DECK_X1 - DECK_X0
DECK_TOP = 2.0
AXLE_X = 2.1
WHEEL_R = 1.0
WHEEL_Z = 2.3

group("Trailer")
for sz in (-1, 1):
    part("Rail", (DECK_LEN, 0.5, 0.35), at(DECK_CX, 1.55, sz * 1.6), FRAME, "Metal", solid=True)
for x in (-2.1, 0.3, 3.5, 5.9):
    part("Crossmember", (0.35, 0.4, 3.2), at(x, 1.55, 0), FRAME, "Metal")
part("Deck", (DECK_LEN, 0.2, 3.8), at(DECK_CX, 1.9, 0), STEEL, "DiamondPlate", solid=True, shadow=True)
part("Axle", (4.6, 0.32, 0.32), at(AXLE_X, WHEEL_R, 0) * axis_z(), FRAME, "Metal", shape="Cylinder")
for sz in (-1, 1):
    part("Leaf Spring", (1.7, 0.18, 0.3), at(AXLE_X, 1.22, sz * 1.6), DARK, "Metal")
    part("Tire", (0.7, 2.0, 2.0), at(AXLE_X, WHEEL_R, sz * WHEEL_Z) * axis_z(), RUBBER, "Rubber",
         shape="Cylinder", solid=True, shadow=True)
    part("Wheel", (0.74, 1.15, 1.15), at(AXLE_X, WHEEL_R, sz * WHEEL_Z) * axis_z(), CHROME, "Metal", shape="Cylinder")
    part("Hub Cap", (0.8, 0.42, 0.42), at(AXLE_X, WHEEL_R, sz * WHEEL_Z) * axis_z(), DARK, "Metal", shape="Cylinder")
    for k in range(5):
        a = D(90 + k * 72)
        part("Lug Nut", (0.84, 0.1, 0.1),
             at(AXLE_X + 0.36 * math.cos(a), WHEEL_R + 0.36 * math.sin(a), sz * WHEEL_Z) * axis_z(),
             CHROME, "Metal", shape="Cylinder")
    # fender: a flat top and two sloped ends
    part("Fender", (2.3, 0.12, 0.95), at(AXLE_X, 2.26, sz * WHEEL_Z), FRAME, "Metal", shadow=True)
    part("Fender", (0.95, 0.12, 0.95), at(AXLE_X + 1.15 + 0.364, 1.955, sz * WHEEL_Z) * ang(0, 0, -40), FRAME, "Metal")
    part("Fender", (0.95, 0.12, 0.95), at(AXLE_X - 1.15 - 0.364, 1.955, sz * WHEEL_Z) * ang(0, 0, 40), FRAME, "Metal")
    part("Fender Stay", (0.22, 0.32, 0.5), at(AXLE_X, 2.05, sz * 2.0), FRAME, "Metal")
    part("Reflector", (0.06, 0.16, 0.3), at(AXLE_X + 1.62, 1.72, sz * WHEEL_Z) * ang(0, 0, -40), AMBER, "SmoothPlastic")

group("Tongue")
for sz in (-1, 1):
    part("Tongue", (2.64, 0.35, 0.3), at(7.2, 1.55, sz * 0.835) * ang(0, sz * 33.0, 0), FRAME, "Metal")
part("Coupler", (0.9, 0.38, 0.5), at(8.65, 1.55, 0), FRAME, "Metal")
part("Hitch Ball", (0.5, 0.5, 0.5), at(9.05, 1.5, 0), CHROME, "Metal", shape="Ball")
part("Jack", (1.45, 0.3, 0.3), at(7.6, 0.88, 0) * axis_y(), CHROME, "Metal", shape="Cylinder")
part("Jack Body", (0.42, 0.7, 0.42), at(7.6, 1.45, 0), FRAME, "Metal")
part("Jack Foot", (0.55, 0.1, 0.55), at(7.6, 0.05, 0), BLACK, "Metal")
part("Jack Crank", (0.06, 0.06, 0.5), at(7.6, 1.86, 0.22), CHROME, "Metal")
part("Jack Knob", (0.16, 0.16, 0.16), at(7.6, 1.86, 0.48), BLACK, "SmoothPlastic", shape="Ball")

group("Rear bumper")
STRIPES = 6
for k in range(STRIPES):
    w = 3.8 / STRIPES
    zc = -1.9 + w * (k + 0.5)
    part("Bumper Stripe", (0.3, 0.32, w), at(DECK_X0 - 0.15, 1.42, zc), HAZARD if k % 2 == 0 else BLACK, "SmoothPlastic")
for sz in (-1, 1):
    part("Tail Light", (0.08, 0.22, 0.42), at(DECK_X0 - 0.33, 1.42, sz * 1.42), RED, "SmoothPlastic")

group("Outriggers")
for xo in (-1.9, 5.7):
    for sz in (-1, 1):
        part("Outrigger", (0.42, 0.42, 1.7), at(xo, 1.45, sz * 2.75), FRAME, "Metal")
        part("Outrigger Leg", (1.3, 0.3, 0.3), at(xo, 0.8, sz * 3.35) * axis_y(), CHROME, "Metal", shape="Cylinder")
        part("Outrigger Foot", (0.85, 0.12, 0.85), at(xo, 0.06, sz * 3.35), BLACK, "Metal")
        part("Outrigger Handle", (0.5, 0.06, 0.06), at(xo, 1.76, sz * 3.35), CHROME, "Metal")
        part("Outrigger Stem", (0.08, 0.3, 0.08), at(xo, 1.62, sz * 3.35), CHROME, "Metal")

# ── The generator housing ──────────────────────────────────────────────────
HX0, HX1 = 0.35, 5.35
HCX = (HX0 + HX1) / 2
HY0, HY1 = 2.0, 4.8
HCY = (HY0 + HY1) / 2
HZ = 1.7

group("Housing")
part("Housing", (HX1 - HX0, HY1 - HY0, 2 * HZ), at(HCX, HCY, 0), PAINT, "SmoothPlastic", solid=True, shadow=True)
part("Roof", (HX1 - HX0 + 0.2, 0.2, 2 * HZ + 0.2), at(HCX, HY1 + 0.1, 0), FRAME, "Metal", solid=True, shadow=True)
part("Skirt", (HX1 - HX0 + 0.08, 0.12, 2 * HZ + 0.08), at(HCX, HY0 + 0.06, 0), FRAME, "Metal")
for sz in (-1, 1):
    part("Door Seam", (0.05, 2.5, 0.04), at(HCX, HCY, sz * (HZ + 0.01)), DARK, "SmoothPlastic")
    part("Door Seam", (0.05, 2.5, 0.04), at(HX0 + 0.12, HCY, sz * (HZ + 0.01)), DARK, "SmoothPlastic")
    part("Door Seam", (0.05, 2.5, 0.04), at(HX1 - 0.12, HCY, sz * (HZ + 0.01)), DARK, "SmoothPlastic")
    for dx in (-0.25, 0.25):
        part("Door Handle", (0.1, 0.38, 0.08), at(HCX + dx, 3.35, sz * (HZ + 0.03)), CHROME, "Metal")
    part("Reflector Strip", (HX1 - HX0 - 0.1, 0.1, 0.03), at(HCX, 2.38, sz * (HZ + 0.015)), WHITE, "SmoothPlastic")
# front grille, facing +X (the tongue end)
part("Grille", (0.06, 1.7, 2.7), at(HX1 + 0.02, 3.45, 0), BLACK, "SmoothPlastic")
for k in range(7):
    part("Grille Slat", (0.1, 0.07, 2.6), at(HX1 + 0.06, 2.75 + k * 0.233, 0), PAINT_DIM, "Metal")
# side vent on the far side
part("Vent", (2.0, 1.0, 0.06), at(1.6, 3.9, -(HZ + 0.02)), BLACK, "SmoothPlastic")
for k in range(4):
    part("Vent Slat", (1.9, 0.07, 0.1), at(1.6, 3.53 + k * 0.245, -(HZ + 0.05)), PAINT_DIM, "Metal")

group("Control panel")
PZ = HZ + 0.015
part("Panel", (1.3, 0.95, 0.06), at(4.45, 3.75, PZ), BLACK, "SmoothPlastic")
part("Panel Label", (1.3, 0.18, 0.03), at(4.45, 4.32, PZ), WHITE, "SmoothPlastic")
for gx in (4.08, 4.48):
    part("Gauge", (0.05, 0.3, 0.3), at(gx, 3.93, PZ + 0.04) * axis_z(), WHITE, "SmoothPlastic", shape="Cylinder")
    part("Gauge Rim", (0.04, 0.36, 0.36), at(gx, 3.93, PZ + 0.025) * axis_z(), CHROME, "Metal", shape="Cylinder")
part("Stop Button", (0.12, 0.26, 0.26), at(4.88, 3.93, PZ + 0.06) * axis_z(), RED, "SmoothPlastic", shape="Cylinder")
part("Breaker", (0.07, 0.24, 0.07), at(4.2, 3.48, PZ + 0.06) * ang(-25, 0, 0), CHROME, "Metal")
part("Indicator", (0.12, 0.12, 0.04), at(4.62, 3.48, PZ + 0.03), (40, 92, 44), "SmoothPlastic")

group("Roof gear")
part("Muffler", (0.9, 0.35, 0.5), at(4.4, 5.17, -1.05), (72, 70, 68), "CorrodedMetal")
part("Exhaust", (1.3, 0.32, 0.32), at(4.4, 5.65, -1.05) * axis_y(), (72, 70, 68), "CorrodedMetal", shape="Cylinder")
part("Exhaust Cap", (0.42, 0.05, 0.42), at(4.43, 6.33, -1.05) * ang(0, 0, 25), DARK, "Metal")
part("Fuel Cap", (0.12, 0.36, 0.36), at(3.0, 5.06, 1.2) * axis_y(), BLACK, "SmoothPlastic", shape="Cylinder")
part("Lifting Eye", (0.55, 0.09, 0.09), at(2.6, 5.36, 0), CHROME, "Metal")
for dx in (-0.23, 0.23):
    part("Lifting Eye", (0.09, 0.36, 0.09), at(2.6 + dx, 5.18, 0), CHROME, "Metal")
part("Strobe Base", (0.18, 0.56, 0.56), at(1.0, 5.09, 1.15) * axis_y(), BLACK, "SmoothPlastic", shape="Cylinder")
part("Strobe", (0.56, 0.56, 0.56), at(1.0, 5.3, 1.15), AMBER, "Glass", shape="Ball", transparency=0.2, glow=True)

group("Rear deck")
part("Jerry Can", (0.56, 0.8, 0.26), at(-1.3, 2.4, 1.15), RED, "SmoothPlastic")
part("Jerry Can Handle", (0.42, 0.1, 0.12), at(-1.3, 2.85, 1.15), (120, 20, 18), "SmoothPlastic")
part("Jerry Can Spout", (0.22, 0.1, 0.1), at(-1.08, 2.88, 1.15) * ang(0, 0, 40), (120, 20, 18), "SmoothPlastic", shape="Cylinder")
part("Toolbox", (0.95, 0.42, 0.45), at(-1.35, 2.21, -1.05), BLUE, "SmoothPlastic")
part("Toolbox Handle", (0.5, 0.06, 0.06), at(-1.35, 2.47, -1.05), BLACK, "SmoothPlastic")

# ── The mast ────────────────────────────────────────────────────────────────
group("Mast")
part("Mast Plate", (0.9, 0.15, 0.9), at(0, DECK_TOP + 0.075, 0), FRAME, "Metal")
part("Mast", (0.58, 6.0, 0.58), at(0, 1.9 + 3.0, 0), ALU, "Metal", solid=True, shadow=True)
part("Mast Collar", (0.76, 0.28, 0.76), at(0, 7.8, 0), FRAME, "Metal")
part("Mast", (0.44, 3.5, 0.44), at(0, 9.55, 0), ALU, "Metal", solid=True, shadow=True)
part("Mast Collar", (0.58, 0.22, 0.58), at(0, 11.2, 0), FRAME, "Metal")
part("Mast", (0.32, 1.2, 0.32), at(0, 11.8, 0), ALU, "Metal", solid=True)
part("Mast Clamp", (0.75, 0.3, 0.75), at(0, 4.9, 0), FRAME, "Metal")
part("Mast Clamp", (0.35, 0.25, 1.2), at(0.28, 4.9, 0), FRAME, "Metal")
part("Mast Bracket", (0.4, 0.4, 0.9), at(0.2, 2.6, 0), FRAME, "Metal")
part("Winch", (0.4, 0.5, 0.5), at(-0.48, 3.0, 0) * axis_z(), FRAME, "Metal", shape="Cylinder")
part("Winch Drum", (0.42, 0.36, 0.36), at(-0.48, 3.0, 0) * axis_z(), CHROME, "Metal", shape="Cylinder")
part("Winch Crank", (0.08, 0.5, 0.08), at(-0.72, 2.8, 0.26), CHROME, "Metal")
part("Winch Knob", (0.18, 0.18, 0.18), at(-0.72, 2.55, 0.26), BLACK, "SmoothPlastic", shape="Ball")
part("Mast Cable", (7.0, 0.1, 0.1), at(0, 8.5, 0.44) * axis_y(), BLACK, "Rubber", shape="Cylinder")
for sz in (-1, 1):
    frame, length = along((0.75, 5.0, sz * 1.25), (0.05, 7.0, sz * 0.18))
    part("Mast Brace", (0.12, length, 0.12), frame, FRAME, "Metal")
for k in range(4):
    part("Mast Band", (0.6, 0.14, 0.6), at(0, 2.42 + k * 0.14, 0), HAZARD if k % 2 == 0 else BLACK, "SmoothPlastic")

# ── The light crown ────────────────────────────────────────────────────────
BAR_Y = 12.45
FRAME_HALF = 1.22
HEAD_OUT = 1.72
HEAD_Y = 12.12
TILT = 40.0

group("Light crown")
part("Light Bar Hub", (0.52, 0.34, 0.52), at(0, BAR_Y, 0), DARK, "Metal")
part("Light Bar", (2 * FRAME_HALF, 0.16, 0.16), at(0, BAR_Y, 0), DARK, "Metal")
part("Light Bar", (0.16, 0.16, 2 * FRAME_HALF), at(0, BAR_Y, 0), DARK, "Metal")
for sz in (-1, 1):
    part("Light Frame", (2 * FRAME_HALF + 0.2, 0.2, 0.2), at(0, BAR_Y, sz * FRAME_HALF), DARK, "Metal", shadow=True)
    part("Light Frame", (0.2, 0.2, 2 * FRAME_HALF + 0.2), at(sz * FRAME_HALF, BAR_Y, 0), DARK, "Metal", shadow=True)
part("Mast Cap", (0.4, 0.14, 0.4), at(0, BAR_Y + 0.24, 0), FRAME, "Metal")

LAMP_NAMES = ["Lamp", "Lamp 2", "Lamp 3", "Lamp 4"]
for k, yaw in enumerate((0.0, 90.0, 180.0, 270.0)):
    o = (-math.sin(D(yaw)), 0.0, -math.cos(D(yaw)))
    head = at(o[0] * HEAD_OUT, HEAD_Y, o[2] * HEAD_OUT) * ang(0, yaw, 0) * ang(-TILT, 0, 0)
    part("Floodlight", (1.62, 1.02, 0.5), head, DARK, "Metal", shadow=True)
    part("Floodlight Bezel", (1.54, 0.94, 0.05), head * at(0, 0, -0.265), BLACK, "Metal")
    part(LAMP_NAMES[k], (1.4, 0.8, 0.06), head * at(0, 0, -0.28), LENS, "Glass", transparency=0.2, lamp=True,
         lights=["flood", "fill"] if k == 0 else ["flood"])
    part("Visor", (1.7, 0.05, 0.36), head * at(0, 0.535, -0.36), DARK, "Metal")
    for fx in (-0.45, 0.0, 0.45):
        part("Heat Fin", (0.05, 0.8, 0.16), head * at(fx, 0, 0.33), DARK, "Metal")
    for fx in (-0.86, 0.86):
        part("Yoke", (0.06, 0.66, 0.36), head * at(fx, 0.16, 0), FRAME, "Metal")


# ── The seat ───────────────────────────────────────────────────────────────
X0, X1, _, _, Z0, Z1 = kit.bounds()
BASE_CX = round((X0 + X1) / 2, 2)
BASE_CZ = round((Z0 + Z1) / 2, 2)
BASE_SIZE = (round(X1 - X0 + 0.1, 2), 0.2, round(Z1 - Z0 + 0.1, 2))
group("Seat")
part("Base", BASE_SIZE, at(BASE_CX, 0.1, BASE_CZ), (90, 90, 90), "SmoothPlastic", transparency=1.0, base=True)

DOC = """\tLightTowerModel — a Campaign light tower, as built when nobody has supplied one.

\tA portable work-light tower: a single-axle trailer on four outriggers, an
\tamber generator housing with its control panel, a telescoping mast, and a
\tcrown of four floodlights aimed out and down at the four points of the
\tcompass, so a lit tower throws light all the way round itself.

\tGenerated by scripts/light_tower_model.py, which also renders the previews.
\tChange the geometry THERE and regenerate; an edit made only here is lost
\tthe next time it runs. To change the look by hand instead, build one into
\tthe world with studio-scripts/BuildLightTower.lua, edit it in Studio and save
\tit as ReplicatedStorage > Assets > Objectives > Light Tower: a supplied model
\talways wins over this one.

\t── THE NAMES OTHER CODE RELIES ON ─────────────────────────────────────────
\t  Base     the invisible plate under the footprint: the seat, the
\t           PrimaryPart, and the pivot (its PivotOffset puts the pivot on the
\t           ground at the foot of the mast, so PivotTo(point) stands the mast
\t           on the point and the light crown right over it)
\t  Lamp, Lamp 2, Lamp 3, Lamp 4
\t           the floodlight lenses. Each holds a SpotLight on its Front face,
\t           and Lamp also holds the PointLight that fills the ground below,
\t           all built DISABLED: lighting a tower is the tower service's job
\t  Strobe   the amber dome on the housing roof
\t  Panel    the generator's control panel, on the +Z side of the housing
\t  Housing, Panel Label, Exhaust Cap
\t           dressed by Campaign/Towers on the built-in tower only: the
\t           stencilled number on the housing's -Z face, LIGHT TOWER n on
\t           the label strip, the exhaust smoke over the cap. Renaming one
\t           drops that piece with a warning; moving the lenses, the
\t           housing, its -Z door handle, seam or reflector strip means
\t           recomputing SHAFT_LENGTH and NUMBER_CENTRE/NUMBER_SIZE there
\tNothing else is named for code, and nothing else may start with "Lamp".

\t── WHAT IT IS ─────────────────────────────────────────────────────────────
\t{count} parts, {height} studs from the ground to the top of the crown,
\t{length} x {width} studs of footprint. Everything is anchored. The big
\tpieces (housing, roof, deck, rails, tyres, mast) collide; the trim does not,
\tso a survivor can stand on the trailer without snagging on a door handle.
\tShadows are cast only by the pieces large enough to read in one.

\tNothing runs at require time. build() returns a fresh, unparented Model."""

CONSTANTS = """--[[ The floodlights' light: a warm sodium white, wide enough that four of them
     overlap into one pool round the tower. Range is capped at 60 by Roblox. ]]
LightTowerModel.LightColor = rgb(255, 224, 172)
LightTowerModel.LightRange = 42
LightTowerModel.LightAngle = 100
LightTowerModel.LightBrightness = 2.6
LightTowerModel.FillRange = 16
LightTowerModel.FillBrightness = 1.1
"""


def luau(path):
    x0, x1, _, y1, z0, z1 = kit.bounds()
    doc = DOC.format(
        count=len(kit.parts),
        height="%.2f" % y1,
        length="%.2f" % (x1 - x0),
        width="%.2f" % (z1 - z0),
    )
    emit_luau(
        kit,
        path,
        module="LightTowerModel",
        model_name="Light Tower",
        doc=doc,
        constants=CONSTANTS,
        pivot=at(-BASE_CX, -0.1, -BASE_CZ),
    )
    print("wrote %s: %d parts, %.2f studs tall, footprint %.2f x %.2f" % (path, len(kit.parts), y1, x1 - x0, z1 - z0))


VIEWS = [
    (False, (17.5, 8.0, 19.0), (3.0, 5.2, 0.0), 42, "UNLIT  -  waiting to be lit"),
    (True, (21.0, 12.5, 23.0), (2.6, 4.4, 0.0), 46, "LIT  -  your team holds it"),
    (False, (-9.0, 6.5, 15.0), (1.8, 4.6, 0.0), 44, "REAR  -  mast, winch, fuel"),
    (False, (9.5, 3.6, 8.0), (4.2, 3.6, 1.5), 40, "PANEL  -  the generator side"),
]
CROWN_VIEWS = [
    (False, (6.5, 13.6, 7.5), (0.0, 11.6, 0.0), 40, "CROWN  -  four floodlights"),
    (True, (6.5, 13.6, 7.5), (0.0, 11.6, 0.0), 40, "CROWN  -  lit"),
    (False, (3.2, 30.0, 1.2), (3.2, 0.0, 0.0), 40, "TOP"),
    (True, (0.01, 34.0, 12.0), (0.01, 0.0, 0.0), 60, "LIT  -  the pool it throws"),
]

if __name__ == "__main__":
    args = sys.argv[1:]
    if "--luau" in args:
        luau(args[args.index("--luau") + 1])
    if "--render" in args:
        render(kit, args[args.index("--render") + 1], CROWN_VIEWS if "--crown" in args else VIEWS, lit_color=LIGHT_COLOR)
    if not args:
        print(__doc__)
