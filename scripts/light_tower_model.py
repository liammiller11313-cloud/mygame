#!/usr/bin/env python3
"""
The light tower's default model: a portable work-light tower, as geometry.

One source, two outputs:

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

Roblox conventions mirrored exactly, so the preview is the model:
  * CFrame.Angles(rx, ry, rz) == Rx @ Ry @ Rz
  * a Cylinder part's axis is its local X; diameter = min(Size.Y, Size.Z)
  * a Ball part's diameter = min(Size)
  * LookVector is -Z, so a SpotLight with Face = Front shines down local -Z
Origin: the mast's foot on the ground. +X is the tongue end.
"""
import math
import sys

D = math.radians


# ── CFrame ────────────────────────────────────────────────────────────────
def mat_mul(a, b):
    return [[sum(a[i][k] * b[k][j] for k in range(3)) for j in range(3)] for i in range(3)]


def mat_vec(a, v):
    return [sum(a[i][k] * v[k] for k in range(3)) for i in range(3)]


def rx(t):
    c, s = math.cos(t), math.sin(t)
    return [[1, 0, 0], [0, c, -s], [0, s, c]]


def ry(t):
    c, s = math.cos(t), math.sin(t)
    return [[c, 0, s], [0, 1, 0], [-s, 0, c]]


def rz(t):
    c, s = math.cos(t), math.sin(t)
    return [[c, -s, 0], [s, c, 0], [0, 0, 1]]


IDENTITY = [[1, 0, 0], [0, 1, 0], [0, 0, 1]]


class CF:
    def __init__(self, R=None, p=(0.0, 0.0, 0.0)):
        self.R = R if R is not None else IDENTITY
        self.p = list(p)

    def __mul__(self, o):
        if isinstance(o, CF):
            q = mat_vec(self.R, o.p)
            return CF(mat_mul(self.R, o.R), [q[i] + self.p[i] for i in range(3)])
        q = mat_vec(self.R, o)
        return [q[i] + self.p[i] for i in range(3)]

    def look(self):
        return [-self.R[0][2], -self.R[1][2], -self.R[2][2]]


def at(x, y, z):
    return CF(None, (x, y, z))


def ang(ax=0.0, ay=0.0, az=0.0):
    return CF(mat_mul(mat_mul(rx(D(ax)), ry(D(ay))), rz(D(az))))


def euler_xyz(R):
    """Inverse of Rx(a) Ry(b) Rz(c): returns degrees (a, b, c)."""
    s = max(-1.0, min(1.0, R[0][2]))
    b = math.asin(s)
    if abs(s) < 0.999999:
        a = math.atan2(-R[1][2], R[2][2])
        c = math.atan2(-R[0][1], R[0][0])
    else:
        a = math.atan2(R[2][1], R[1][1])
        c = 0.0
    return math.degrees(a), math.degrees(b), math.degrees(c)


# ── Palette (matches UITheme: Accent 226,148,44 / AccentDim 132,84,24) ───────
PAINT = (226, 148, 44)
PAINT_DIM = (132, 84, 24)
FRAME = (50, 51, 54)
STEEL = (118, 120, 124)
ALU = (176, 179, 184)
DARK = (34, 34, 36)
BLACK = (22, 22, 24)
RUBBER = (30, 30, 32)
CHROME = (198, 200, 204)
HAZARD = (236, 190, 36)
RED = (168, 30, 26)
LENS = (206, 211, 216)
AMBER = (255, 150, 40)
WHITE = (228, 228, 228)
BLUE = (40, 68, 122)
LIGHT_COLOR = (255, 224, 172)
LIGHT_ANGLE = 100
FILL_RANGE = 16

PARTS = []
GROUP = [""]


def group(title):
    GROUP[0] = title


def part(name, size, frame, color, material="SmoothPlastic", shape="Block", **kw):
    row = dict(
        name=name,
        size=tuple(float(v) for v in size),
        cf=frame,
        color=tuple(color),
        material=material,
        shape=shape,
        group=GROUP[0],
    )
    row.update(kw)
    PARTS.append(row)
    return row


def along(p0, p1):
    """A frame at the midpoint of p0-p1 whose local Y runs along the segment."""
    d = [p1[i] - p0[i] for i in range(3)]
    n = math.sqrt(sum(v * v for v in d))
    y = [v / n for v in d]
    ref = [0.0, 0.0, 1.0] if abs(y[2]) < 0.9 else [1.0, 0.0, 0.0]
    x = [y[1] * ref[2] - y[2] * ref[1], y[2] * ref[0] - y[0] * ref[2], y[0] * ref[1] - y[1] * ref[0]]
    xn = math.sqrt(sum(v * v for v in x))
    x = [v / xn for v in x]
    z = [x[1] * y[2] - x[2] * y[1], x[2] * y[0] - x[0] * y[2], x[0] * y[1] - x[1] * y[0]]
    R = [[x[0], y[0], z[0]], [x[1], y[1], z[1]], [x[2], y[2], z[2]]]
    mid = [(p0[i] + p1[i]) / 2 for i in range(3)]
    return CF(R, mid), n


def axis_z():  # a cylinder lying along Z
    return ang(0, 90, 0)


def axis_y():  # a cylinder standing up
    return ang(0, 0, 90)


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
part("Strobe", (0.56, 0.56, 0.56), at(1.0, 5.3, 1.15), AMBER, "Glass", shape="Ball", transparency=0.2, strobe=True)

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
         fill=(k == 0))
    part("Visor", (1.7, 0.05, 0.36), head * at(0, 0.535, -0.36), DARK, "Metal")
    for fx in (-0.45, 0.0, 0.45):
        part("Heat Fin", (0.05, 0.8, 0.16), head * at(fx, 0, 0.33), DARK, "Metal")
    for fx in (-0.86, 0.86):
        part("Yoke", (0.06, 0.66, 0.36), head * at(fx, 0.16, 0), FRAME, "Metal")


# ── The seat ───────────────────────────────────────────────────────────────
def footprint():
    xs, zs = [], []
    for row in PARTS:
        sx, sy, sz = row["size"]
        hx, hy, hz = sx / 2, sy / 2, sz / 2
        for cx in (-hx, hx):
            for cy in (-hy, hy):
                for cz in (-hz, hz):
                    w = row["cf"] * [cx, cy, cz]
                    xs.append(w[0])
                    zs.append(w[2])
    return min(xs), max(xs), min(zs), max(zs)


X0, X1, Z0, Z1 = footprint()
BASE_CX = round((X0 + X1) / 2, 2)
BASE_CZ = round((Z0 + Z1) / 2, 2)
BASE_SIZE = (round(X1 - X0 + 0.1, 2), 0.2, round(Z1 - Z0 + 0.1, 2))
group("Seat")
part("Base", BASE_SIZE, at(BASE_CX, 0.1, BASE_CZ), (90, 90, 90), "SmoothPlastic", transparency=1.0, base=True)


def bounds_y():
    ys = []
    for row in PARTS:
        if row.get("base"):
            continue
        sx, sy, sz = row["size"]
        for cx in (-sx / 2, sx / 2):
            for cy in (-sy / 2, sy / 2):
                for cz in (-sz / 2, sz / 2):
                    ys.append((row["cf"] * [cx, cy, cz])[1])
    return min(ys), max(ys)


# ── Luau ────────────────────────────────────────────────────────────────────
def fmt(v):
    r = round(v, 3)
    if abs(r) < 0.0005:
        r = 0.0
    s = ("%.3f" % r).rstrip("0").rstrip(".")
    return "0" if s in ("-0", "") else s


def fmt_deg(v):
    r = round(v, 2)
    if abs(r) < 0.005:
        return "0"
    return ("%.2f" % r).rstrip("0").rstrip(".")


def emit_luau(path):
    colors = {}

    def color_name(c):
        names = {
            PAINT: "PAINT", PAINT_DIM: "PAINT_DIM", FRAME: "FRAME", STEEL: "STEEL", ALU: "ALUMINIUM",
            DARK: "DARK", BLACK: "BLACK", RUBBER: "RUBBER", CHROME: "CHROME", HAZARD: "HAZARD",
            RED: "RED", LENS: "LENS", AMBER: "AMBER", WHITE: "WHITE", BLUE: "BLUE",
        }
        if c in names:
            colors[names[c]] = c
            return names[c]
        return "rgb(%d, %d, %d)" % c

    rows = []
    last = None
    for row in PARTS:
        if row["group"] != last:
            last = row["group"]
            rows.append("\t-- %s" % last)
        x, y, z = row["cf"].p
        a, b, c = euler_xyz(row["cf"].R)
        # recompose and check
        chk = mat_mul(mat_mul(rx(D(round(a, 2))), ry(D(round(b, 2)))), rz(D(round(c, 2))))
        err = max(abs(chk[i][j] - row["cf"].R[i][j]) for i in range(3) for j in range(3))
        assert err < 1e-3, (row["name"], err)
        if fmt_deg(a) == "0" and fmt_deg(b) == "0" and fmt_deg(c) == "0":
            where = "at(%s, %s, %s)" % (fmt(x), fmt(y), fmt(z))
        else:
            where = "at(%s, %s, %s, %s, %s, %s)" % (fmt(x), fmt(y), fmt(z), fmt_deg(a), fmt_deg(b), fmt_deg(c))
        sx, sy, sz = row["size"]
        flags = []
        if row["shape"] == "Cylinder":
            flags.append("cyl")
        elif row["shape"] == "Ball":
            flags.append("ball")
        if row.get("solid"):
            flags.append("solid")
        if row.get("shadow"):
            flags.append("shadow")
        if row.get("lamp"):
            flags.append("light")
        if row.get("fill"):
            flags.append("fill")
        t = row.get("transparency") or 0
        if t >= 0.999:
            flags.append("clear")
        elif t > 0:
            flags.append("tint")
        fields = [
            '"%s"' % row["name"],
            "V(%s, %s, %s)" % (fmt(sx), fmt(sy), fmt(sz)),
            where,
            color_name(row["color"]),
            "M.%s" % row["material"],
        ]
        if flags:
            fields.append('"%s"' % " ".join(flags))
        rows.append("\t{ %s }," % ", ".join(fields))

    palette = []
    order = ["PAINT", "PAINT_DIM", "FRAME", "STEEL", "ALUMINIUM", "DARK", "BLACK", "RUBBER", "CHROME",
             "HAZARD", "RED", "LENS", "AMBER", "WHITE", "BLUE"]
    for n in order:
        if n in colors:
            palette.append("local %s = rgb(%d, %d, %d)" % ((n,) + colors[n]))

    y0, y1 = bounds_y()
    out = TEMPLATE.format(
        palette="\n".join(palette),
        rows="\n".join(rows),
        count=len(PARTS),
        height=fmt(y1),
        base_off_x=fmt(-BASE_CX),
        base_off_z=fmt(-BASE_CZ),
        length=fmt(X1 - X0),
        width=fmt(Z1 - Z0),
        light=", ".join(str(v) for v in LIGHT_COLOR),
    )
    with open(path, "w") as fh:
        fh.write(out)
    import os
    import shutil
    import subprocess
    stylua = shutil.which("stylua") or ("/root/.cargo/bin/stylua" if os.path.exists("/root/.cargo/bin/stylua") else None)
    if stylua:
        subprocess.run([stylua, path], check=True)
    print("wrote %s: %d parts, %.2f studs tall, footprint %.2f x %.2f" % (path, len(PARTS), y1, X1 - X0, Z1 - Z0))


TEMPLATE = '''--!strict
--[[
	LightTowerModel — a Campaign light tower, as built when nobody has supplied one.

	A portable work-light tower: a single-axle trailer on four outriggers, an
	amber generator housing with its control panel, a telescoping mast, and a
	light bar of four floodlights aimed out and down at the four points of the
	compass, so a lit tower throws light all the way round itself.

	Generated by scripts/light_tower_model.py, which also renders the previews.
	Change the geometry THERE and regenerate; an edit made only here is lost
	the next time it runs. To change the look by hand instead, build one into
	the world with studio-scripts/BuildLightTower.lua, edit it in Studio and save
	it as ReplicatedStorage > Assets > Objectives > Light Tower: a supplied model
	always wins over this one.

	── THE NAMES OTHER CODE RELIES ON ─────────────────────────────────────────
	  Base     the invisible plate under the footprint: the seat, the
	           PrimaryPart, and the pivot (its PivotOffset puts the pivot on the
	           ground at the foot of the mast, so PivotTo(point) stands the mast
	           on the point and the light bar right over it)
	  Lamp, Lamp 2, Lamp 3, Lamp 4
	           the floodlight lenses. Each holds a SpotLight on its Front face,
	           built DISABLED: lighting a tower is the tower service's job
	  Strobe   the amber dome on the housing roof
	  Panel    the generator's control panel, on the +Z side of the housing
	Nothing else is named for code, and nothing else may start with "Lamp".

	── WHAT IT IS ─────────────────────────────────────────────────────────────
	{count} parts, {height} studs from the ground to the top of the light bar,
	{length} x {width} studs of footprint. Everything is anchored. The big
	pieces (housing, roof, deck, rails, tyres, mast) collide; the trim does not,
	so a survivor can stand on the trailer without snagging on a door handle.
	Shadows are cast only by the pieces large enough to read in one.

	Nothing runs at require time. build() returns a fresh, unparented Model.
]]

local LightTowerModel = {{}}

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local function V(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end

--[[ Position, then rotation in DEGREES, applied as CFrame.Angles does. ]]
local function at(x: number, y: number, z: number, rx: number?, ry: number?, rz: number?): CFrame
	local frame = CFrame.new(x, y, z)
	if rx or ry or rz then
		frame *= CFrame.Angles(math.rad(rx or 0), math.rad(ry or 0), math.rad(rz or 0))
	end
	return frame
end

{palette}

--[[ The floodlights' light: a warm sodium white, wide enough that four of them
     overlap into one pool round the tower. Range is capped at 60 by Roblox. ]]
LightTowerModel.LightColor = rgb({light})
LightTowerModel.LightRange = 42
LightTowerModel.LightAngle = 100
LightTowerModel.LightBrightness = 2.6
LightTowerModel.FillRange = 16
LightTowerModel.FillBrightness = 1.1

--[[ One row per part: name, size, where, colour, material, then flags.
       cyl / ball   the part's shape (a Cylinder lies along its own X axis)
       solid        it collides; trim does not
       shadow       it casts one; only the big pieces do
       light        a floodlight lens: carries a SpotLight, built disabled
       fill         also carries the PointLight that lights the ground below
       tint / clear glass at 0.2 transparency / the invisible Base ]]
local M = Enum.Material

local PARTS: {{ {{ any }} }} = {{
{rows}
}}

--[[ The pivot sits on the ground at the foot of the mast, which is the model's
     origin; the Base plate is centred on the footprint instead, so its offset
     is the distance between the two. ]]
local BASE_OFFSET = CFrame.new({base_off_x}, -0.1, {base_off_z})

function LightTowerModel.build(): Model
	local model = Instance.new("Model")
	model.Name = "Light Tower"

	local base: BasePart? = nil
	for _, row in PARTS do
		local name = row[1] :: string
		local flags = (row[6] or "") :: string
		local function has(flag: string): boolean
			return string.find(" " .. flags .. " ", " " .. flag .. " ", 1, true) ~= nil
		end

		local part = Instance.new("Part")
		part.Name = name
		part.Shape = if has("cyl")
			then Enum.PartType.Cylinder
			elseif has("ball") then Enum.PartType.Ball
			else Enum.PartType.Block
		part.Size = row[2] :: Vector3
		part.CFrame = row[3] :: CFrame
		part.Color = row[4] :: Color3
		part.Material = row[5] :: Enum.Material
		part.Transparency = if has("clear") then 1 elseif has("tint") then 0.2 else 0
		part.Anchored = true
		part.CanCollide = has("solid")
		part.CanTouch = false
		part.CastShadow = has("shadow")
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		if has("light") then
			local light = Instance.new("SpotLight")
			light.Face = Enum.NormalId.Front
			light.Color = LightTowerModel.LightColor
			light.Range = LightTowerModel.LightRange
			light.Angle = LightTowerModel.LightAngle
			light.Brightness = LightTowerModel.LightBrightness
			light.Shadows = false
			light.Enabled = false
			light.Parent = part
		end
		if has("fill") then
			-- The pool under the crown, which the four spots aim past.
			local fill = Instance.new("PointLight")
			fill.Color = LightTowerModel.LightColor
			fill.Range = LightTowerModel.FillRange
			fill.Brightness = LightTowerModel.FillBrightness
			fill.Shadows = false
			fill.Enabled = false
			fill.Parent = part
		end
		if name == "Base" then
			part.CanQuery = false
			base = part
		end
		part.Parent = model
	end

	if base then
		base.PivotOffset = BASE_OFFSET
		model.PrimaryPart = base
	end
	return model
end

return LightTowerModel
'''


# ── Preview renderer ────────────────────────────────────────────────────────
def render(path):
    import numpy as np
    from PIL import Image, ImageDraw, ImageFilter, ImageFont

    def tess(row):
        sx, sy, sz = row["size"]
        tris = []
        if row["shape"] == "Block":
            hx, hy, hz = sx / 2, sy / 2, sz / 2
            faces = [
                ((1, 0, 0), [(hx, -hy, -hz), (hx, hy, -hz), (hx, hy, hz), (hx, -hy, hz)]),
                ((-1, 0, 0), [(-hx, -hy, hz), (-hx, hy, hz), (-hx, hy, -hz), (-hx, -hy, -hz)]),
                ((0, 1, 0), [(-hx, hy, -hz), (-hx, hy, hz), (hx, hy, hz), (hx, hy, -hz)]),
                ((0, -1, 0), [(-hx, -hy, hz), (-hx, -hy, -hz), (hx, -hy, -hz), (hx, -hy, hz)]),
                ((0, 0, 1), [(hx, -hy, hz), (hx, hy, hz), (-hx, hy, hz), (-hx, -hy, hz)]),
                ((0, 0, -1), [(-hx, -hy, -hz), (-hx, hy, -hz), (hx, hy, -hz), (hx, -hy, -hz)]),
            ]
            for n, q in faces:
                tris.append((q[0], q[1], q[2], n, n, n))
                tris.append((q[0], q[2], q[3], n, n, n))
        elif row["shape"] == "Cylinder":
            r = min(sy, sz) / 2
            h = sx / 2
            seg = 24
            for i in range(seg):
                a0 = 2 * math.pi * i / seg
                a1 = 2 * math.pi * (i + 1) / seg
                y0, z0 = r * math.cos(a0), r * math.sin(a0)
                y1, z1 = r * math.cos(a1), r * math.sin(a1)
                n0 = (0, math.cos(a0), math.sin(a0))
                n1 = (0, math.cos(a1), math.sin(a1))
                tris.append(((-h, y0, z0), (h, y0, z0), (h, y1, z1), n0, n0, n1))
                tris.append(((-h, y0, z0), (h, y1, z1), (-h, y1, z1), n0, n1, n1))
                tris.append(((h, 0, 0), (h, y0, z0), (h, y1, z1), (1, 0, 0), (1, 0, 0), (1, 0, 0)))
                tris.append(((-h, 0, 0), (-h, y1, z1), (-h, y0, z0), (-1, 0, 0), (-1, 0, 0), (-1, 0, 0)))
        elif row["shape"] == "Ball":
            r = min(sx, sy, sz) / 2
            st, sl = 10, 16

            def pt(i, j):
                th = math.pi * i / st
                ph = 2 * math.pi * j / sl
                n = (math.sin(th) * math.cos(ph), math.cos(th), math.sin(th) * math.sin(ph))
                return (r * n[0], r * n[1], r * n[2]), n

            for i in range(st):
                for j in range(sl):
                    (p00, n00), (p10, n10) = pt(i, j), pt(i + 1, j)
                    (p11, n11), (p01, n01) = pt(i + 1, j + 1), pt(i, j + 1)
                    tris.append((p00, p10, p11, n00, n10, n11))
                    tris.append((p00, p11, p01, n00, n11, n01))
        out = []
        for a, b, c, na, nb, nc in tris:
            wa, wb, wc = row["cf"] * list(a), row["cf"] * list(b), row["cf"] * list(c)
            ra = mat_vec(row["cf"].R, na)
            rb = mat_vec(row["cf"].R, nb)
            rc = mat_vec(row["cf"].R, nc)
            out.append((wa, wb, wc, ra, rb, rc))
        return out

    def srgb_to_lin(c):
        c = np.asarray(c, dtype=float) / 255.0
        return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)

    def lin_to_srgb(c):
        c = np.clip(c, 0, 1)
        return np.where(c <= 0.0031308, c * 12.92, 1.055 * np.power(c, 1 / 2.4) - 0.055)

    def scene(lit, W, H, cam, target, fov):
        cam = np.array(cam, float)
        target = np.array(target, float)
        fwd = target - cam
        fwd /= np.linalg.norm(fwd)
        right = np.cross(fwd, [0, 1, 0])
        right /= np.linalg.norm(right)
        up = np.cross(right, fwd)
        f = 1 / math.tan(math.radians(fov) / 2)
        aspect = W / H
        depth = np.full((H, W), np.inf)
        albedo = np.zeros((H, W, 3))
        normal = np.zeros((H, W, 3))
        pos = np.zeros((H, W, 3))
        emis = np.zeros((H, W, 3))
        spec = np.zeros((H, W))

        def raster(tri, col, em, sp):
            P = np.array(tri[:3], float)
            N = np.array(tri[3:], float)
            d = P - cam
            z = d @ fwd
            if np.any(z < 0.3):
                return
            x = d @ right
            y = d @ up
            sx = (x / z * f / aspect * 0.5 + 0.5) * W
            sy = (0.5 - y / z * f * 0.5) * H
            x0 = max(int(math.floor(sx.min())), 0)
            x1 = min(int(math.ceil(sx.max())), W - 1)
            y0 = max(int(math.floor(sy.min())), 0)
            y1 = min(int(math.ceil(sy.max())), H - 1)
            if x0 > x1 or y0 > y1:
                return
            area = (sx[1] - sx[0]) * (sy[2] - sy[0]) - (sx[2] - sx[0]) * (sy[1] - sy[0])
            if abs(area) < 1e-9:
                return
            px, py = np.meshgrid(np.arange(x0, x1 + 1) + 0.5, np.arange(y0, y1 + 1) + 0.5)
            w0 = ((sx[1] - px) * (sy[2] - py) - (sx[2] - px) * (sy[1] - py)) / area
            w1 = ((sx[2] - px) * (sy[0] - py) - (sx[0] - px) * (sy[2] - py)) / area
            w2 = 1 - w0 - w1
            inside = (w0 >= -1e-6) & (w1 >= -1e-6) & (w2 >= -1e-6)
            if not inside.any():
                return
            iz = w0 / z[0] + w1 / z[1] + w2 / z[2]
            zp = 1 / np.where(iz > 0, iz, 1e-9)
            sub = depth[y0:y1 + 1, x0:x1 + 1]
            m = inside & (zp < sub)
            if not m.any():
                return
            sub[m] = zp[m]
            k0 = (w0 / z[0] * zp)[m][:, None]
            k1 = (w1 / z[1] * zp)[m][:, None]
            k2 = (w2 / z[2] * zp)[m][:, None]
            pos[y0:y1 + 1, x0:x1 + 1][m] = k0 * P[0] + k1 * P[1] + k2 * P[2]
            nn = k0 * N[0] + k1 * N[1] + k2 * N[2]
            nn /= np.linalg.norm(nn, axis=1, keepdims=True) + 1e-9
            normal[y0:y1 + 1, x0:x1 + 1][m] = nn
            albedo[y0:y1 + 1, x0:x1 + 1][m] = col
            emis[y0:y1 + 1, x0:x1 + 1][m] = em
            spec[y0:y1 + 1, x0:x1 + 1][m] = sp

        # ground: asphalt with painted parking lines, tiled for clipping
        g = 2.0
        ground = srgb_to_lin((52, 52, 55))
        line = srgb_to_lin((150, 140, 110))
        for gx in np.arange(-34, 40, g):
            for gz in np.arange(-34, 34, g):
                col = ground
                if abs((gz + 17) % 10 - 5) < 0.12 or abs(gx - 18) < 0.12:
                    col = line
                q = [(gx, 0, gz), (gx + g, 0, gz), (gx + g, 0, gz + g), (gx, 0, gz + g)]
                n = (0, 1, 0)
                raster((q[0], q[1], q[2], n, n, n), col, (0, 0, 0), 0.05)
                raster((q[0], q[2], q[3], n, n, n), col, (0, 0, 0), 0.05)

        lights = []
        for row in PARTS:
            if row.get("base"):
                continue
            col = srgb_to_lin(row["color"])
            em = np.zeros(3)
            sp = {"Metal": 0.35, "Glass": 0.6, "SmoothPlastic": 0.25, "DiamondPlate": 0.3, "Rubber": 0.03,
                  "CorrodedMetal": 0.08}.get(row["material"], 0.15)
            if lit and row.get("lamp"):
                col = srgb_to_lin(LIGHT_COLOR)
                em = srgb_to_lin(LIGHT_COLOR) * 9.0
                lights.append((np.array(row["cf"].p), np.array(row["cf"].look())))
            elif row.get("lamp"):
                col = srgb_to_lin((60, 64, 70))
                sp = 0.9
            if lit and row.get("strobe"):
                em = srgb_to_lin(AMBER) * 5.0
            for tri in tess(row):
                raster(tri, col, em, sp)

        hit = np.isfinite(depth)
        # lighting
        if lit:
            sun_dir = np.array([-0.35, 0.8, 0.5])
            sun_col = np.array([0.12, 0.14, 0.24]) * 0.9
            sky = np.array([0.035, 0.042, 0.070])
            gnd = np.array([0.012, 0.010, 0.010])
        else:
            sun_dir = np.array([-0.45, 0.62, 0.65])
            sun_col = np.array([1.00, 0.72, 0.48]) * 1.25
            sky = np.array([0.30, 0.34, 0.46])
            gnd = np.array([0.10, 0.08, 0.06])
        sun_dir = sun_dir / np.linalg.norm(sun_dir)
        ndl = np.clip(np.einsum("ijk,k->ij", normal, sun_dir), 0, 1)
        hemi = 0.5 + 0.5 * normal[..., 1]
        amb = gnd[None, None, :] * (1 - hemi[..., None]) + sky[None, None, :] * hemi[..., None]
        view = cam[None, None, :] - pos
        view /= np.linalg.norm(view, axis=2, keepdims=True) + 1e-9
        half = view + sun_dir[None, None, :]
        half /= np.linalg.norm(half, axis=2, keepdims=True) + 1e-9
        spec_term = np.clip(np.einsum("ijk,ijk->ij", normal, half), 0, 1) ** 40 * spec
        color = albedo * (amb + sun_col[None, None, :] * ndl[..., None]) + sun_col[None, None, :] * spec_term[..., None]

        light_rgb = srgb_to_lin(LIGHT_COLOR)
        cos_out = math.cos(math.radians(LIGHT_ANGLE / 2))
        cos_in = math.cos(math.radians(LIGHT_ANGLE / 2 * 0.55))
        rng = 42.0
        for lp, ld in lights:
            vec = pos - lp[None, None, :]
            dist = np.linalg.norm(vec, axis=2) + 1e-9
            dirn = vec / dist[..., None]
            ca = np.einsum("ijk,k->ij", dirn, ld)
            cone = np.clip((ca - cos_out) / (cos_in - cos_out), 0, 1)
            cone = cone * cone * (3 - 2 * cone)
            att = np.clip(1 - dist / rng, 0, 1) ** 2
            nl = np.clip(np.einsum("ijk,ijk->ij", normal, -dirn), 0, 1)
            color += albedo * light_rgb[None, None, :] * (2.6 * 2.2 * cone * att * nl)[..., None]
        if lit:
            for row in PARTS:
                if row.get("fill"):
                    lp = np.array(row["cf"].p)
                    vec = pos - lp[None, None, :]
                    dist = np.linalg.norm(vec, axis=2) + 1e-9
                    att = np.clip(1 - dist / FILL_RANGE, 0, 1) ** 2
                    nl = np.clip(np.einsum("ijk,ijk->ij", normal, -vec / dist[..., None]), 0, 1)
                    color += albedo * light_rgb[None, None, :] * (1.1 * 2.2 * att * nl)[..., None]
        color += emis

        # background and fog
        yy = np.linspace(0, 1, H)[:, None]
        if lit:
            top, bot = np.array([0.004, 0.006, 0.014]), np.array([0.030, 0.034, 0.050])
            fog_col, fog_k = np.array([0.020, 0.024, 0.036]), 0.030
        else:
            top, bot = np.array([0.18, 0.24, 0.40]), np.array([0.95, 0.62, 0.38])
            fog_col, fog_k = np.array([0.55, 0.45, 0.40]), 0.016
        bg = top[None, :] * (1 - yy) + bot[None, :] * yy
        bg = np.broadcast_to(bg[:, None, :], (H, W, 3)).copy()
        dz = np.where(hit, depth, 200.0)
        fog = 1 - np.exp(-fog_k * np.clip(dz - 6, 0, None))
        color = np.where(hit[..., None], color * (1 - fog[..., None]) + fog_col * fog[..., None], bg)

        # light shafts in the haze
        if lit:
            px, py = np.meshgrid(np.arange(W) + 0.5, np.arange(H) + 0.5)
            dx = (px / W - 0.5) * 2 * aspect / f
            dy = (0.5 - py / H) * 2 / f
            rays = fwd[None, None, :] + dx[..., None] * right[None, None, :] + dy[..., None] * up[None, None, :]
            rays /= np.linalg.norm(rays, axis=2, keepdims=True)
            tmax = np.minimum(np.where(hit, depth, 80.0), 80.0)
            steps = 40
            shaft = np.zeros((H, W))
            for s in range(steps):
                t = tmax * (s + 0.5) / steps
                p = cam[None, None, :] + rays * t[..., None]
                for lp, ld in lights:
                    vec = p - lp[None, None, :]
                    dist = np.linalg.norm(vec, axis=2) + 1e-9
                    ca = np.einsum("ijk,k->ij", vec / dist[..., None], ld)
                    cone = np.clip((ca - cos_out) / (cos_in - cos_out), 0, 1)
                    att = np.clip(1 - dist / rng, 0, 1) ** 2
                    shaft += cone * att * (tmax / steps)
            color += light_rgb[None, None, :] * shaft[..., None] * 0.0065

        # bloom from emissive
        lum = np.clip(color - 1.0, 0, None)
        glow = lum + emis * 0.08
        g8 = np.clip(glow / 4.0, 0, 1)
        img = Image.fromarray((g8 * 255).astype(np.uint8))
        b1 = np.asarray(img.filter(ImageFilter.GaussianBlur(6))).astype(float) / 255 * 4.0
        b2 = np.asarray(img.filter(ImageFilter.GaussianBlur(22))).astype(float) / 255 * 4.0
        color = color + b1 * 0.55 + b2 * 0.45

        exposure = 1.6 if lit else 1.0
        mapped = 1 - np.exp(-color * exposure)
        out = (lin_to_srgb(mapped) * 255).astype(np.uint8)
        return Image.fromarray(out)

    W, H = 960, 760
    views = [
        (False, (17.5, 8.0, 19.0), (3.0, 5.2, 0.0), 42, "UNLIT  -  waiting to be lit"),
        (True, (21.0, 12.5, 23.0), (2.6, 4.4, 0.0), 46, "LIT  -  your team holds it"),
        (False, (-9.0, 6.5, 15.0), (1.8, 4.6, 0.0), 44, "REAR  -  mast, winch, fuel"),
        (False, (9.5, 3.6, 8.0), (4.2, 3.6, 1.5), 40, "PANEL  -  the generator side"),
    ]
    if "--crown" in sys.argv:
        views = [
            (False, (6.5, 13.6, 7.5), (0.0, 11.6, 0.0), 40, "CROWN  -  four floodlights"),
            (True, (6.5, 13.6, 7.5), (0.0, 11.6, 0.0), 40, "CROWN  -  lit"),
            (False, (3.2, 30.0, 1.2), (3.2, 0.0, 0.0), 40, "TOP"),
            (True, (0.01, 34.0, 12.0), (0.01, 0.0, 0.0), 60, "LIT  -  the pool it throws"),
        ]
    tiles = []
    for lit, cam, target, fov, label in views:
        im = scene(lit, W, H, cam, target, fov)
        d = ImageDraw.Draw(im)
        try:
            font = ImageFont.truetype("DejaVuSans-Bold.ttf", 26)
        except Exception:
            font = ImageFont.load_default()
        d.rectangle([0, H - 46, W, H], fill=(11, 10, 8))
        d.text((18, H - 40), label, fill=(255, 176, 66), font=font)
        tiles.append(im)
    sheet = Image.new("RGB", (W * 2, H * 2), (11, 10, 8))
    for i, im in enumerate(tiles):
        sheet.paste(im, ((i % 2) * W, (i // 2) * H))
    sheet.save(path)
    print("rendered", path)


if __name__ == "__main__":
    args = sys.argv[1:]
    if "--luau" in args:
        emit_luau(args[args.index("--luau") + 1])
    if "--render" in args:
        render(args[args.index("--render") + 1])
    if not args:
        print(__doc__)
