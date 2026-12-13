#!/usr/bin/env python3
"""
The rescue helicopter: Campaign's ride out, built in code.

A utility helicopter in olive drab with an amber stripe: a hollow cabin with
its left door slid open onto two red benches, a rounded nose with a tinted
canopy, a searchlight under the chin, a four-blade main rotor and a two-blade
tail rotor, each a child model that spins about its own pivot.

    python3 scripts/helicopter_model.py --luau src/shared/Models/HelicopterModel.lua
    python3 scripts/helicopter_model.py --render helicopter.png

Edit the geometry below and regenerate; never hand-edit HelicopterModel.lua.
It lives in Shared (ReplicatedStorage.Shared.Models) because the cutscene is
played by each CLIENT on its own copy: the server never builds one.
A model saved as ReplicatedStorage > Assets > Objectives > Helicopter wins.

Origin: on the ground under the main rotor, skids standing on it. The nose
points down -Z (LookVector), so CFrame.lookAt flies it nose first.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from modelkit import D, Kit, Ref, along, ang, at, axis_y, axis_z, emit_luau, render  # noqa: E402

kit = Kit()
group = kit.group


def part(*args, **kw):
    # A cinematic prop: nothing collides and rays pass straight through.
    kw.setdefault("ghost", True)
    return kit.part(*args, **kw)


OLIVE = kit.color("OLIVE", (66, 72, 46))
OLIVE_DARK = kit.color("OLIVE_DARK", (46, 51, 33))
GUNMETAL = kit.color("GUNMETAL", (46, 47, 50))
STEEL = kit.color("STEEL", (128, 131, 136))
BLADE = kit.color("BLADE", (28, 28, 30))
BLACK = kit.color("BLACK", (20, 20, 22))
GLASS = kit.color("GLASS", (38, 50, 58))
AMBER = kit.color("AMBER", (226, 148, 44))
WHITE = kit.color("WHITE", (230, 230, 230))
CROSS = kit.color("CROSS", (188, 32, 28))
INTERIOR = kit.color("INTERIOR", (36, 38, 30))
SEAT = kit.color("SEAT", (118, 36, 30))
CHROME = kit.color("CHROME", (196, 198, 202))
LENS = kit.color("LENS", (230, 236, 240))
NAV_RED = kit.color("NAV_RED", (255, 46, 40))
NAV_GREEN = kit.color("NAV_GREEN", (48, 255, 96))
NAV_WHITE = kit.color("NAV_WHITE", (255, 248, 236))

SEARCH_COLOR = (235, 242, 255)
kit.light(
    "search",
    "SpotLight",
    Face="Right",
    Color=Ref("HelicopterModel.SearchColor", SEARCH_COLOR),
    Range=Ref("HelicopterModel.SearchRange", 60),
    Angle=Ref("HelicopterModel.SearchAngle", 28),
    Brightness=Ref("HelicopterModel.SearchBrightness", 8),
    Shadows=True,
    Enabled=False,
)
kit.light("navred", "PointLight", Color=NAV_RED, Range=6, Brightness=1.5, Shadows=False, Enabled=True)
kit.light("navgreen", "PointLight", Color=NAV_GREEN, Range=6, Brightness=1.5, Shadows=False, Enabled=True)
kit.light("tail", "PointLight", Color=NAV_WHITE, Range=5, Brightness=1, Shadows=False, Enabled=True)
kit.light("collision", "PointLight", Color=NAV_RED, Range=12, Brightness=2, Shadows=False, Enabled=False)
kit.light("cabin", "PointLight", Color=(255, 214, 160), Range=9, Brightness=0.8, Shadows=False, Enabled=True)


def tube(name, p0, p1, d, color, material="Metal", **kw):
    """A cylinder from p0 to p1."""
    frame, length = along(p0, p1)
    return part(name, (length, d, d), frame * ang(0, 0, 90), color, material, shape="Cylinder", **kw)


# ── The cabin: hollow, with the left door open ──────────────────────────────
CAB_Z0, CAB_Z1 = -3.6, 4.0  # the passenger cabin
COCKPIT_Z0 = -6.0
Y0, Y1 = 3.2, 9.4
HALF = 3.6
DOOR_Z0, DOOR_Z1 = -3.5, 1.0
DOOR_Y0, DOOR_Y1 = 3.5, 8.4
DOOR_ZC = (DOOR_Z0 + DOOR_Z1) / 2
DOOR_W = DOOR_Z1 - DOOR_Z0

group("Cabin")
part("Belly", (6.6, 0.5, CAB_Z1 - COCKPIT_Z0 - 0.6), at(0, 3.0, (CAB_Z1 + COCKPIT_Z0) / 2), OLIVE_DARK, shadow=True)
part("Floor", (7.0, 0.3, CAB_Z1 - CAB_Z0), at(0, 3.35, (CAB_Z0 + CAB_Z1) / 2), INTERIOR, "DiamondPlate")
part("Roof", (2 * HALF, 0.3, CAB_Z1 - COCKPIT_Z0), at(0, Y1 - 0.15, (CAB_Z1 + COCKPIT_Z0) / 2), OLIVE, shadow=True)
part("Cockpit", (2 * HALF, Y1 - Y0, CAB_Z0 - COCKPIT_Z0), at(0, (Y0 + Y1) / 2, (CAB_Z0 + COCKPIT_Z0) / 2), OLIVE,
     shadow=True)
part("Bulkhead", (7.0, 6.0, 0.1), at(0, (Y0 + Y1) / 2, CAB_Z0 + 0.06), INTERIOR)
part("Rear Wall", (7.0, Y1 - Y0, 0.2), at(0, (Y0 + Y1) / 2, CAB_Z1 - 0.1), OLIVE, shadow=True)
part("Right Wall", (0.2, Y1 - Y0, CAB_Z1 - CAB_Z0), at(HALF - 0.1, (Y0 + Y1) / 2, (CAB_Z0 + CAB_Z1) / 2), OLIVE,
     shadow=True)
# the left wall, around the open door
part("Left Wall", (0.2, Y1 - Y0, CAB_Z1 - DOOR_Z1), at(-HALF + 0.1, (Y0 + Y1) / 2, (DOOR_Z1 + CAB_Z1) / 2), OLIVE,
     shadow=True)
part("Left Wall", (0.2, Y1 - DOOR_Y1, DOOR_W), at(-HALF + 0.1, (DOOR_Y1 + Y1) / 2, DOOR_ZC), OLIVE)
part("Door Sill", (0.2, DOOR_Y0 - Y0, DOOR_W), at(-HALF + 0.1, (Y0 + DOOR_Y0) / 2, DOOR_ZC), OLIVE)
part("Left Wall", (0.2, Y1 - Y0, DOOR_Z0 - CAB_Z0), at(-HALF + 0.1, (Y0 + Y1) / 2, (CAB_Z0 + DOOR_Z0) / 2), OLIVE)
# the slid-back door and its rail
part("Sliding Door", (0.15, DOOR_Y1 - DOOR_Y0, DOOR_W), at(-HALF - 0.1, (DOOR_Y0 + DOOR_Y1) / 2, 2.6), OLIVE,
     shadow=True)
part("Door Window", (0.05, 1.2, 2.4), at(-HALF - 0.2, 7.5, 2.6), GLASS, "Glass")
part("Door Rail", (0.12, 0.12, 9.4), at(-HALF - 0.06, DOOR_Y1 + 0.15, 0.2), GUNMETAL, "Metal")
part("Door Rail", (0.12, 0.12, 9.4), at(-HALF - 0.06, DOOR_Y0 - 0.1, 0.2), GUNMETAL, "Metal")
# the closed right door
for zz in (DOOR_Z0, DOOR_Z1):
    part("Door Seam", (0.04, DOOR_Y1 - DOOR_Y0, 0.05), at(HALF + 0.01, (DOOR_Y0 + DOOR_Y1) / 2, zz), BLACK)
for yy in (DOOR_Y0, DOOR_Y1):
    part("Door Seam", (0.04, 0.05, DOOR_W), at(HALF + 0.01, yy, DOOR_ZC), BLACK)
part("Door Window", (0.05, 1.6, 2.4), at(HALF + 0.02, 7.3, DOOR_ZC), GLASS, "Glass")
part("Door Handle", (0.08, 0.14, 0.6), at(HALF + 0.05, 5.8, DOOR_Z1 - 0.6), CHROME, "Metal")
# inside: two red benches and a warm cabin light
part("Bench", (6.0, 0.9, 1.4), at(0, 3.95, CAB_Z1 - 1.0), SEAT, "Fabric")
part("Bench Back", (6.0, 2.6, 0.4), at(0, 5.55, CAB_Z1 - 0.4), SEAT, "Fabric")
part("Bench", (1.3, 0.9, 5.4), at(HALF - 0.85, 3.95, -0.6), SEAT, "Fabric")
part("Bench Back", (0.4, 2.6, 5.4), at(HALF - 0.4, 5.55, -0.6), SEAT, "Fabric")
part("Cabin Light", (0.8, 0.12, 0.8), at(0, Y1 - 0.36, 0.4), NAV_WHITE, "Neon", lights=["cabin"])

# ── The nose ────────────────────────────────────────────────────────────────
group("Nose")
part("Nose", (6.4, 5.2, 9.4), at(0, 5.8, -8.3), OLIVE, shape="Ellipsoid", shadow=True)
# The windshield is the top of a glass ellipsoid that rises out of the nose's
# upper front; the chin windows are two small ones out of its lower front.
part("Canopy", (5.8, 3.8, 7.2), at(0, 7.4, -9.3), GLASS, "Glass", shape="Ellipsoid")
part("Canopy Frame", (0.18, 2.6, 0.18), at(0, 8.2, -11.9) * ang(-45, 0, 0), OLIVE_DARK)
for sx in (-1, 1):
    part("Chin Window", (1.5, 1.2, 2.2), at(sx * 1.3, 4.3, -11.4), GLASS, "Glass", shape="Ellipsoid")
for sx in (-1, 1):
    part("Cockpit Window", (0.08, 2.6, 2.2), at(sx * (HALF + 0.02), 7.3, -4.8), GLASS, "Glass")
part("Pitot Tube", (1.2, 0.08, 0.08), at(0.9, 5.6, -13.1) * axis_z(), CHROME, "Metal", shape="Cylinder")

# ── The engine and the tail ─────────────────────────────────────────────────
group("Engine")
part("Cowling", (5.0, 1.9, 8.0), at(0, 10.45, 0.2), OLIVE, shadow=True)
part("Cowling Nose", (5.0, 1.9, 3.0), at(0, 10.45, -3.8), OLIVE, shape="Ellipsoid", shadow=True)
for sx in (-1, 1):
    part("Intake", (0.1, 0.9, 1.6), at(sx * 2.52, 10.5, -1.8), BLACK)
    part("Exhaust", (1.6, 0.7, 0.7), at(sx * 1.2, 10.8, 4.6) * ang(-15, 0, 0) * axis_z(), GUNMETAL, "CorrodedMetal",
         shape="Cylinder")
part("Mast", (1.6, 0.5, 0.5), at(0, 12.2, 0.4) * axis_y(), STEEL, "Metal", shape="Cylinder")
part("Swashplate", (0.3, 1.1, 1.1), at(0, 11.85, 0.4) * axis_y(), GUNMETAL, "Metal", shape="Cylinder")
part("Antenna", (1.4, 0.06, 0.06), at(1.6, 10.0, 3.2) * ang(30, 0, 0) * axis_y(), BLACK, shape="Cylinder")
part("Anti-Collision Light", (0.42, 0.42, 0.42), at(0, 11.55, 3.6), NAV_RED, "Neon", shape="Ball",
     lights=["collision"])

group("Tail")
part("Tail Fairing", (5.4, 4.6, 9.0), at(0, 7.6, 4.2), OLIVE, shape="Ellipsoid", shadow=True)
part("Tail Boom", (9.5, 2.6, 2.6), at(0, 7.8, 10.5) * axis_z(), OLIVE, shape="Cylinder", shadow=True)
part("Boom Collar", (0.4, 2.3, 2.3), at(0, 7.9, 15.2) * axis_z(), OLIVE_DARK, shape="Cylinder")
part("Tail Boom", (9.5, 1.8, 1.8), at(0, 8.0, 19.4) * axis_z(), OLIVE, shape="Cylinder", shadow=True)
part("Stabilizer", (6.4, 0.22, 1.5), at(0, 8.0, 18.0), OLIVE_DARK, shadow=True)
part("Tail Fin", (0.45, 5.6, 2.8), at(0, 10.4, 23.4) * ang(22, 0, 0), OLIVE, shadow=True)
part("Ventral Fin", (0.35, 1.8, 1.6), at(0, 6.9, 23.0) * ang(-20, 0, 0), OLIVE_DARK)
part("Gearbox", (0.6, 0.7, 0.8), at(-0.3, 12.2, 24.0), OLIVE_DARK)
part("Nav Light", (0.36, 0.36, 0.36), at(-3.25, 8.0, 18.0), NAV_RED, "Neon", shape="Ball", lights=["navred"])
part("Nav Light", (0.36, 0.36, 0.36), at(3.25, 8.0, 18.0), NAV_GREEN, "Neon", shape="Ball", lights=["navgreen"])
part("Tail Light", (0.3, 0.3, 0.3), at(0, 8.0, 24.25), NAV_WHITE, "Neon", shape="Ball", lights=["tail"])

# ── Markings ────────────────────────────────────────────────────────────────
group("Markings")
for sx in (-1, 1):
    part("Stripe", (0.06, 0.45, CAB_Z1 - COCKPIT_Z0), at(sx * (HALF + 0.03), 4.6, (CAB_Z1 + COCKPIT_Z0) / 2), AMBER)
part("Cross Plate", (0.06, 2.2, 2.2), at(HALF + 0.03, 6.6, 2.6), WHITE)
part("Cross", (0.06, 1.7, 0.56), at(HALF + 0.05, 6.6, 2.6), CROSS)
part("Cross", (0.06, 0.56, 1.7), at(HALF + 0.05, 6.6, 2.6), CROSS)
part("Cross Plate", (0.06, 2.2, 2.2), at(-HALF - 0.2, 5.3, 2.6), WHITE)
part("Cross", (0.06, 1.7, 0.56), at(-HALF - 0.22, 5.3, 2.6), CROSS)
part("Cross", (0.06, 0.56, 1.7), at(-HALF - 0.22, 5.3, 2.6), CROSS)

# ── Skids ───────────────────────────────────────────────────────────────────
group("Skids")
SKID_X = 3.3
for sx in (-1, 1):
    part("Skid", (15.0, 0.45, 0.45), at(sx * SKID_X, 0.225, -0.6) * axis_z(), GUNMETAL, "Metal", shape="Cylinder",
         shadow=True)
    tube("Skid Tip", (sx * SKID_X, 0.225, -8.05), (sx * SKID_X, 1.0, -9.4), 0.45, GUNMETAL)
    for z in (-4.2, 2.6):
        tube("Skid Leg", (sx * 3.5, 2.62, z), (sx * SKID_X, 0.35, z), 0.36, GUNMETAL)
for z in (-4.2, 2.6):
    part("Cross Tube", (7.2, 0.4, 0.4), at(0, 2.62, z), GUNMETAL, "Metal", shape="Cylinder")

# ── The searchlight ─────────────────────────────────────────────────────────
group("Searchlight")
part("Searchlight Mount", (0.5, 0.6, 0.5), at(0, 2.95, -9.8), GUNMETAL, "Metal")
housing = at(0, 2.45, -9.95) * ang(-25, 0, 0) * axis_z()
part("Searchlight Housing", (1.1, 1.0, 1.0), housing, GUNMETAL, "Metal", shape="Cylinder", shadow=True)
part("Searchlight", (0.08, 0.88, 0.88), housing * at(0.56, 0, 0), LENS, "Glass", shape="Cylinder", lamp=True,
     lights=["search"])

# ── The main rotor: a child model spinning about its pivot's Y axis ────────
ROTOR = at(0, 13.6, 0.4)
BLADE_LEN = 19.0
kit.submodel("Main Rotor", ROTOR, "Main Rotor Hub")
group("Main rotor")
part("Main Rotor Hub", (0.6, 1.4, 1.4), ROTOR * axis_y(), STEEL, "Metal", shape="Cylinder", parent="Main Rotor")
part("Hub Cap", (0.7, 0.7, 0.7), ROTOR * at(0, 0.35, 0), GUNMETAL, "Metal", shape="Ball", parent="Main Rotor")
for k in range(4):
    arm = ROTOR * ang(0, 45 + 90 * k, 0)
    part("Rotor Blade", (BLADE_LEN, 0.12, 1.05), arm * at(0.7 + BLADE_LEN / 2, 0, 0) * ang(4, 0, 0), BLADE,
         shadow=True, parent="Main Rotor")
    part("Blade Tip", (0.8, 0.13, 1.06), arm * at(0.7 + BLADE_LEN - 0.4, 0, 0) * ang(4, 0, 0), AMBER,
         parent="Main Rotor")
    part("Blade Grip", (1.0, 0.3, 0.5), arm * at(0.9, 0, 0), STEEL, "Metal", parent="Main Rotor")
part("Rotor Blur", (2 * (0.7 + BLADE_LEN), 0.06, 2 * (0.7 + BLADE_LEN)), ROTOR, (40, 40, 42), shape="Ellipsoid",
     transparency=1.0, parent="Main Rotor")

# ── The tail rotor: a child model whose pivot's Y axis points across ───────
TAIL = at(-0.62, 12.2, 24.0) * ang(0, 0, 90)
kit.submodel("Tail Rotor", TAIL, "Tail Rotor Hub")
group("Tail rotor")
part("Tail Rotor Hub", (0.5, 0.6, 0.6), TAIL * axis_y(), STEEL, "Metal", shape="Cylinder", parent="Tail Rotor")
part("Tail Rotor Blade", (0.45, 0.1, 4.8), TAIL * at(0, 0.18, 0), BLADE, parent="Tail Rotor")
part("Tail Rotor Blade", (4.8, 0.1, 0.45), TAIL * at(0, 0.18, 0), BLADE, parent="Tail Rotor")

# ── Markers for the cutscene ────────────────────────────────────────────────
group("Markers")
part("Door", (2.0, 0.2, 2.0), at(-HALF - 1.0, 3.4, DOOR_ZC), WHITE, transparency=1.0)
part("Cabin", (6.4, 4.8, CAB_Z1 - CAB_Z0 - 1.6), at(0, 6.0, (CAB_Z0 + CAB_Z1) / 2 - 0.4), WHITE, transparency=1.0)
# Where the people boarding sit: thin plates whose tops are the seats and whose
# fronts face the way the sitter does. 1 and 2 are on the open door's sill with
# their legs out over the side; 3 to 6 are on the two benches inside.
SEATS = (
    (-HALF + 0.55, 3.5, DOOR_ZC - 1.15, 90),  # 1: the door, forward
    (-HALF + 0.55, 3.5, DOOR_ZC + 1.15, 90),  # 2: the door, aft
    (HALF - 1.1, 4.4, -2.0, 90),  # 3: the side bench, forward
    (HALF - 1.1, 4.4, 0.6, 90),  # 4: the side bench, aft
    (-1.5, 4.4, CAB_Z1 - 1.1, 0),  # 5: the rear bench, left
    (1.1, 4.4, CAB_Z1 - 1.1, 0),  # 6: the rear bench, right
)
for number, (sx_, sy_, sz_, yaw) in enumerate(SEATS, 1):
    part("Seat %d" % number, (1.0, 0.2, 1.0), at(sx_, sy_ - 0.1, sz_) * ang(0, yaw, 0), WHITE, transparency=1.0)

# ── The seat ───────────────────────────────────────────────────────────────
group("Seat")
SEAT_Z = -0.6
part("Base", (2 * SKID_X + 0.6, 0.2, 18.0), at(0, 0.1, SEAT_Z), (90, 90, 90), transparency=1.0, base=True)

DOC = """\tHelicopterModel — the Campaign rescue helicopter, as built when nobody has
\tsupplied one.

\tA utility helicopter in olive drab with an amber stripe: a hollow cabin with
\tits left door slid open onto two red benches, a rounded nose with a tinted
\tcanopy, a searchlight under the chin, a four-blade main rotor and a
\ttwo-blade tail rotor.

\tGenerated by scripts/helicopter_model.py, which also renders the previews.
\tChange the geometry THERE and regenerate. A model saved as
\tReplicatedStorage > Assets > Objectives > Helicopter always wins over this one.

\t── THE NAMES OTHER CODE RELIES ON ─────────────────────────────────────────
\t  Base         the invisible plate under the skids: the PrimaryPart, and the
\t               pivot (its PivotOffset puts the pivot on the ground under the
\t               main rotor). The nose points down the pivot's -Z, so
\t               CFrame.lookAt(from, to) flies it nose first.
\t  Main Rotor   a child Model. Spin it about its OWN pivot's Y axis:
\t               rotor:PivotTo(rotor:GetPivot() * CFrame.Angles(0, step, 0)).
\t               Its "Rotor Blur" disc is built invisible; set its Transparency
\t               to about 0.8 while the blades turn fast.
\t  Tail Rotor   a child Model, spun the same way about its own pivot's Y axis
\t               (that axis points across the tail, not up)
\t  Searchlight  the lens under the chin, holding a SpotLight on its Right face
\t               aimed forward and down, built DISABLED
\t  Door         an invisible plate just outside the open left door, level
\t               with the cabin floor: where somebody boarding steps up to
\t  Cabin        an invisible box filling the cabin, where the boarded ride
\t  Seat 1 to 6  invisible plates, the top of each a seat and its front the way
\t               the sitter faces. 1 and 2 are on the open door's sill, legs
\t               out over the side; the rest are the benches inside. The
\t               cutscene fills the inside first and the door last
\t  Anti-Collision Light  a red lamp on the cowling; its PointLight is built
\t               disabled so a cutscene can blink it
\tThe navigation lights and the cabin light are built ON.

\t── WHAT IT IS ─────────────────────────────────────────────────────────────
\t{count} parts, {length} studs from nose to tail, {height} studs to the rotor
\thub, {span} studs across the rotor. Everything is anchored, nothing
\tcollides and nothing can be hit by a ray: it is flown by PivotTo in a
\tcutscene, never stood on or shot.

\tNothing runs at require time. build() returns a fresh, unparented Model."""

CONSTANTS = """--[[ The searchlight: a cold white pencil beam, the one hard light in the
     scene. Range is capped at 60 by Roblox. ]]
HelicopterModel.SearchColor = rgb(235, 242, 255)
HelicopterModel.SearchRange = 60
HelicopterModel.SearchAngle = 28
HelicopterModel.SearchBrightness = 8
"""


def luau(path):
    x0, x1, y0, y1, z0, z1 = kit.bounds()
    doc = DOC.format(
        count=len(kit.parts),
        length="%.1f" % (z1 - z0),
        height="%.1f" % ROTOR.p[1],
        span="%.1f" % (2 * (0.7 + BLADE_LEN)),
    )
    emit_luau(
        kit,
        path,
        module="HelicopterModel",
        model_name="Helicopter",
        doc=doc,
        constants=CONSTANTS,
        pivot=at(0, -0.1, -SEAT_Z),
    )
    print("wrote %s: %d parts, %.1f long, rotor span %.1f" % (path, len(kit.parts), z1 - z0, 2 * (0.7 + BLADE_LEN)))


VIEWS = [
    (False, (-27.0, 11.0, -24.0), (0.0, 6.5, 2.0), 48, "THE RIDE OUT  -  door open"),
    (True, (-30.0, 12.0, -30.0), (0.0, 4.0, -8.0), 50, "NIGHT  -  searchlight on"),
    (False, (36.0, 8.0, 4.0), (0.0, 7.5, 5.0), 50, "RIGHT SIDE"),
    (False, (24.0, 26.0, 36.0), (0.0, 9.0, 6.0), 48, "ROTORS"),
]

if __name__ == "__main__":
    args = sys.argv[1:]
    if "--luau" in args:
        luau(args[args.index("--luau") + 1])
    if "--render" in args:
        render(kit, args[args.index("--render") + 1], VIEWS, lit_color=SEARCH_COLOR)
    if not args:
        print(__doc__)
