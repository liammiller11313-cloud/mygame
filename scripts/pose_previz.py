#!/usr/bin/env python3
"""
pose_previz: the code-built survivor poses (downed, hanging from a ledge, pinned
by each special, dead), solved, checked and drawn offline from the same numbers
the game plays.

    python3 -I scripts/pose_previz.py
        checks every pose in SurvivorPoseConfig.Poses on block R6 and R15 rigs
        and prints one line when they all hold (pure Python, about a second):
          1  the config parses under its format contract, every field known;
          2  floor poses after the floor fit: torso and head resting 0.02-0.06
             on the floor, no limb deeper than the limb dip, the chest not
             floating (the Charger's slam excepted);
          3  standing poses after the raise-only clamp: nothing below the dip;
          4  the ledge, at wall gaps 0.4, 1.2, 2.5 and 4.0, hanging free, on the
             late one-handed grip and pulled half and all the way up: hands on
             their targets, nothing in the wall, the head no higher than allowed;
          5  no limb through a torso;  6  joint limits;
          7  each special's partner: the Hunter on the chest, the tongue at the
             chest, the Jockey at the head, the carry at the Charger's front,
             the pummel's feet at the Charger, the pistol at the shooter's eye;
          8  2-7 again over 2.4 s of motion and every sub-state, 0.08 looser;
          9  every transition in SurvivorPoseConfig.Blend, nothing far through
             the floor on the way;  10  the downed legs and trunk folding off a
             wall in front and behind.
        Exit 1 with the pose, rig, sample and check on any failure.
    python3 -I scripts/pose_previz.py --verbose
        the same, then the measured numbers behind each check.

    python3 -I scripts/pose_previz.py --golden [--rig FILE]
        prints the POSE_GOLDEN lines studio-scripts/PoseSelfTest.lua prints in
        Studio, solved here, for the block rigs (or the rigs in FILE).
    python3 -I scripts/pose_previz.py --rig FILE
        the checks, on the rigs in FILE (POSE_RIG lines from PoseSelfTest)
        instead of the built-in block rigs.
    python3 -I scripts/pose_previz.py --config FILE
        the same checks on a copy of SurvivorPoseConfig.lua, to try a number
        before it goes into the shared file (any mode takes --config).
    python3 -I scripts/pose_previz.py --proposed
        the same checks with three rule changes proposed to the spec (the R6
        pull-up, the wall fold, a floor clamp on blends; see PROPOSED below).
        Off by default: the default run checks the spec as written.
    python3 -I scripts/pose_previz.py --compare LOG
        reads a pasted Studio Output holding PoseSelfTest's POSE_RIG and
        POSE_GOLDEN lines, rebuilds those exact rigs, solves every pose here
        and reports every value more than 0.05 studs from the engine's (exit
        1); then runs the geometry checks on those real rigs (report only).
    /usr/bin/python3 -I scripts/pose_previz.py --render DIR [Pose ...]
        PNG sheets (needs numpy and pillow): one per pose, both rigs, from the
        front three-quarter, the left side, high behind and 30 studs away, with
        the partner and the ledge wall drawn; the ledge's variants; and a
        transitions strip per rig.

It ports, function for function, PoseRig's solver (spec A4: rest rotations, the
joint formula, the root joint solved in target space, the R6 chord fold, FK and
the ledge IK), the fits (A5: the floor fit and the raise-only clamp, the ledge
frame and its closed-form height, the carry frame, the partner yaw, the wall
fold), the motion and sub-states (B3), the transitions (B4), and
SurvivorPoseConfig.standHeight and .hunterSeat; and reads every number from
src/shared/Config/SurvivorPoseConfig.lua with the regexes in spec B5. Keep the
port in step with the Luau: PoseSelfTest and --compare exist to prove it is.

The built-in R15 rig is the block rig with its knee and ankle rows only
approximate (the split of the leg between thigh, shin and foot was never
measured in Studio); --rig with a PoseSelfTest dump supersedes it.
"""
import json
import math
import os
import re
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
from modelkit import CF, ang, at  # noqa: E402

CONFIG_FILE = os.path.join(ROOT, "src", "shared", "Config", "SurvivorPoseConfig.lua")
MAP_CONFIG = os.path.join(ROOT, "src", "shared", "Config", "MapConfig.lua")
GAME_CONFIG = os.path.join(ROOT, "src", "shared", "Config", "GameConfig.lua")

# ── the config, read from the Luau (spec B5's regexes) ──────────────────────
#
# SurvivorPoseConfig's header promises a format this file can read without a
# Lua parser: one field per line, plain numbers, vectors on one line. Anything
# else fails here, loudly, rather than being half-read: a pose block the
# regexes skipped would simply never be checked, and nobody would notice.


class ConfigError(Exception):
    pass


_NUM = r"(-?\d+(?:\.\d+)?)"
_VEC = r"\{ " + _NUM + r", " + _NUM + r", " + _NUM + r" \}"
TABLE_START = re.compile(r"^SurvivorPoseConfig\.(\w+) = table\.freeze\(\{$")
BLOCK_START = re.compile(r"^\t(\w+) = table\.freeze\(\{$")
BLOCK_END = re.compile(r"^\t\}\),$")
POSE_NUM = re.compile(r"^\t\t(\w+) = " + _NUM + r",$")
POSE_VEC = re.compile(r"^\t\t(\w+) = " + _VEC + r",$")
POSE_STR = re.compile(r'^\t\t(\w+) = "(\w*)",$')
MOTION_ROW = re.compile(r'^\t\t\{ "(\w+)", ([123]), ' + _NUM + r", " + _NUM + r", " + _NUM + r", ([012]) \},$")
SCALAR_NUM = re.compile(r"^\t(\w+) = " + _NUM + r",$")
SCALAR_VEC = re.compile(r"^\t(\w+) = " + _VEC + r",$")
SCALAR_STR = re.compile(r'^\t(\w+) = "(\w*)",$')
SCALAR_BOOL = re.compile(r"^\t(\w+) = (true|false),$")

# Every field a pose block may carry (spec A4 and B1); r6_<field> replaces
# <field> on R6. A name outside these is a typo that would silently do nothing.
VEC_FIELDS = ("pelvis", "trunk", "waist", "neck", "shoulderR", "wristR", "shoulderL", "wristL",
              "hipR", "ankleR", "hipL", "ankleL")
BEND_FIELDS = ("elbowR", "elbowL", "kneeR", "kneeL")
WORD_FIELDS = {
    "anchor": ("floor", "root", "ledge", "carry"),
    "mask": ("full", "upper"),
    "face": ("root", "partner", "wall"),
    "arms": ("ik", "ikR"),
}

# The numbers this port reads, table by table. A missing one is a config
# change the port has not followed, so it fails check 1 by name.
REQUIRED = {
    "Flags": ("WallFold", "GroundPitch"),
    "Fit": ("FloorClearance", "LimbDipR15", "LimbDipR6", "FoldMargin", "FoldKnee", "FoldHip", "FoldTrunkTo",
            "FoldNeck", "YawRate"),
    "Ledge": ("Ray", "RayTop", "RayMid", "RayLow", "LipSearch", "LipProbeIn", "LipProbeUp", "FaceYawMax",
              "ChestGap", "HandGap", "GripUp", "GripOut", "FreeAhead", "ElbowBend", "ElbowMax", "PoleOut",
              "PoleBack", "FinalBefore", "LateSwing", "FinalKick", "TrembleHz", "Tremble", "PullLift", "PullHip",
              "PullKnee", "ScrabbleLift", "ScrabbleShift", "ShiftMax"),
    "Downed": ("AimPitchMin", "AimPitchMax", "AimYaw", "RecoilSpeed", "RecoilDamping", "RecoilShoulder",
               "RecoilElbow", "RecoilNeck", "ReloadShoulder", "ReloadElbow", "ReloadWrist", "ReviveFull",
               "RescuerYaw", "WeakFrom", "WeakTo", "WeakAim", "WeakTrunk", "WeakNeck", "BreathBW", "WritheHip",
               "WritheKnee"),
    "Hunter": ("Height", "Back", "Pitch"),
    "Charger": ("CarryPelvis", "CarryRootHeight", "VictimOffset", "SlamPeriod", "SlamImpactAt", "SlamLiftEnd",
                "SlamLift", "SlamTrunk", "SlamHip", "SlamBounce", "SlamArms"),
    "Jockey": ("LeanMax", "RiderOffset"),
    "Blend": ("ToDowned", "ToDownedVia", "ToDownedViaAt", "PoseToDowned", "LedgeToDowned", "GetUp", "GetUpVia",
              "GetUpViaAt", "ToLedge", "LedgeUp", "LedgeUpFrom", "ToHunter", "ToSmoker", "SmokerSwap", "ToCarry",
              "CarryToPummel", "ToUpper", "UprightRelease", "ToCorpse", "CorpseFromUpright", "Retarget",
              "SettleOmega", "SettleZeta", "SettleTrunk", "SettlePelvis"),
    "R6Fold": ("ArmUpper", "ArmLower", "LegUpper", "LegLower"),
}

# The two functions in SurvivorPoseConfig this file ports by hand. If either
# line changes in the Luau, the port below no longer matches it, and check 1
# says so instead of the previz quietly checking yesterday's maths.
PORTED_LINES = (
    ("standHeight", 'local legHeight = if leg and leg:IsA("BasePart") then leg.Size.Y else 2'),
    ("standHeight", "return math.max(legHeight + root.Size.Y / 2 + humanoid.HipHeight, 1)"),
    ("standHeight", "return math.max(humanoid.HipHeight + root.Size.Y / 2, 1)"),
    ("hunterSeat", "local back = if flat.Magnitude > 1e-3 then -flat.Unit else Vector3.zAxis"),
    ("hunterSeat", "local seat = Vector3.new(position.X, floorY + pin.Height * scale, position.Z) + back * "
                   "(pin.Back * scale)"),
    ("hunterSeat", "return CFrame.lookAt(seat, seat + back) * CFrame.Angles(-math.rad(pin.Pitch), 0, 0)"),
)


def _code_lines(body):
    """The lines that carry values: blank lines and comments (a whole-line
    `--` or a `--[[ ]]` block) are allowed between fields by the contract."""
    out = []
    in_block = False
    for n, line in body:
        s = line.strip()
        if in_block:
            if "]]" in s:
                in_block = False
            continue
        if not s:
            continue
        if s.startswith("--[["):
            in_block = "]]" not in s
            continue
        if s.startswith("--"):
            continue
        out.append((n, line))
    return out


def _scalar_table(name, body):
    out = {}
    for n, line in _code_lines(body):
        m = SCALAR_NUM.match(line)
        if m:
            key, value = m.group(1), float(m.group(2))
        else:
            m = SCALAR_VEC.match(line)
            if m:
                key, value = m.group(1), (float(m.group(2)), float(m.group(3)), float(m.group(4)))
            else:
                m = SCALAR_STR.match(line) or SCALAR_BOOL.match(line)
                if not m:
                    raise ConfigError("SurvivorPoseConfig.lua:%d in %s does not read as `Key = value,` at one tab "
                                      "(the header's format contract): %r" % (n, name, line.strip()))
                key, value = m.group(1), m.group(2)
                if value in ("true", "false") and SCALAR_BOOL.match(line):
                    value = value == "true"
        if key in out:
            raise ConfigError("SurvivorPoseConfig.%s.%s is set twice (line %d)" % (name, key, n))
        out[key] = value
    return out


def _field_kind(key):
    base = key[3:] if key.startswith("r6_") else key
    if base in VEC_FIELDS:
        return "vector"
    if base in BEND_FIELDS:
        return "number"
    if base in WORD_FIELDS and not key.startswith("r6_"):
        return "word"
    return None


def _blocks(body, what, row_reader):
    """Splits Poses or Motion into its blocks. The count must equal the number
    of `= table.freeze({` lines inside the table: a block indented or closed
    differently from the rest would otherwise vanish without a word."""
    declared = sum(1 for _, line in body if "= table.freeze({" in line)
    blocks = {}
    current = None
    rows = None
    for n, line in _code_lines(body):
        if current is None:
            m = BLOCK_START.match(line)
            if not m:
                raise ConfigError("SurvivorPoseConfig.lua:%d in %s is outside every block and opens none: %r"
                                  % (n, what, line.strip()))
            current = m.group(1)
            if current in blocks:
                raise ConfigError("SurvivorPoseConfig.%s.%s is declared twice (line %d)" % (what, current, n))
            rows = row_reader.start()
            continue
        if BLOCK_END.match(line):
            blocks[current] = rows
            current = None
            continue
        row_reader.read(current, rows, n, line)
    if current is not None:
        raise ConfigError("SurvivorPoseConfig.%s.%s is never closed with `}),` at one tab" % (what, current))
    if len(blocks) != declared:
        raise ConfigError("SurvivorPoseConfig.%s has %d `= table.freeze({` lines but %d blocks parse: one is "
                          "indented or closed differently from the rest" % (what, declared, len(blocks)))
    return blocks


class _PoseReader:
    def start(self):
        return {}

    def read(self, pose, fields, n, line):
        m = POSE_VEC.match(line)
        if m:
            key, value = m.group(1), (float(m.group(2)), float(m.group(3)), float(m.group(4)))
            got = "vector"
        else:
            m = POSE_NUM.match(line)
            if m:
                key, value, got = m.group(1), float(m.group(2)), "number"
            else:
                m = POSE_STR.match(line)
                if not m:
                    raise ConfigError("SurvivorPoseConfig.lua:%d in pose %s does not read as a field at two tabs "
                                      "(number, `{ x, y, z }` or a quoted word, nothing after the comma): %r"
                                      % (n, pose, line.strip()))
                key, value, got = m.group(1), m.group(2), "word"
        want = _field_kind(key)
        if want is None:
            raise ConfigError("pose %s has an unknown field %s (SurvivorPoseConfig.lua:%d): known fields are %s, "
                              "their r6_ forms, and %s" % (pose, key, n, ", ".join(VEC_FIELDS + BEND_FIELDS),
                                                          ", ".join(WORD_FIELDS)))
        if want != got:
            raise ConfigError("pose %s: %s should be a %s, not a %s (SurvivorPoseConfig.lua:%d)"
                              % (pose, key, want, got, n))
        if got == "word" and value not in WORD_FIELDS[key]:
            raise ConfigError("pose %s: %s = %r is not one of %s (SurvivorPoseConfig.lua:%d)"
                              % (pose, key, value, ", ".join(WORD_FIELDS[key]), n))
        if key in fields:
            raise ConfigError("pose %s sets %s twice (SurvivorPoseConfig.lua:%d)" % (pose, key, n))
        fields[key] = value


class _MotionReader:
    def start(self):
        return []

    def read(self, pose, rows, n, line):
        m = MOTION_ROW.match(line)
        if not m:
            raise ConfigError("SurvivorPoseConfig.lua:%d in Motion.%s does not read as "
                              '`{ "joint", axis, amp, hz, phase, wave },`: %r' % (n, pose, line.strip()))
        rows.append((m.group(1), int(m.group(2)), float(m.group(3)), float(m.group(4)), float(m.group(5)),
                     int(m.group(6))))


def read_config(path=CONFIG_FILE):
    with open(path, encoding="utf-8") as fh:
        text = fh.read()
    lines = text.split("\n")
    tables = {}
    i = 0
    while i < len(lines):
        m = TABLE_START.match(lines[i])
        if m:
            name = m.group(1)
            start = i + 1
            while i < len(lines) and lines[i] != "})":
                i += 1
            if i >= len(lines):
                raise ConfigError("SurvivorPoseConfig.%s is never closed with `})` at column 0" % name)
            tables[name] = [(k + 1, lines[k]) for k in range(start, i)]
        i += 1
    cfg = {"source": text}
    for name in list(REQUIRED) + ["Poses", "Motion", "Jolt"]:
        if name not in tables:
            raise ConfigError("SurvivorPoseConfig.%s is missing (or not written `SurvivorPoseConfig.%s = "
                              "table.freeze({`)" % (name, name))
    for name, body in tables.items():
        if name not in ("Poses", "Motion"):
            cfg[name] = _scalar_table(name, body)
    cfg["Poses"] = _blocks(tables["Poses"], "Poses", _PoseReader())
    cfg["Motion"] = _blocks(tables["Motion"], "Motion", _MotionReader())
    _validate(cfg)
    return cfg


def _validate(cfg):
    for table, keys in REQUIRED.items():
        for key in keys:
            if key not in cfg[table]:
                raise ConfigError("SurvivorPoseConfig.%s.%s is missing, and pose_previz.py reads it" % (table, key))
    poses = cfg["Poses"]
    for key, fields in poses.items():
        for need in ("anchor", "mask", "face"):
            if need not in fields:
                raise ConfigError("pose %s has no %s" % (key, need))
    for key, rows in cfg["Motion"].items():
        if key not in poses:
            raise ConfigError("Motion.%s names no pose in SurvivorPoseConfig.Poses" % key)
        for joint, axis, _, _, _, _ in rows:
            if joint not in VEC_FIELDS and joint not in BEND_FIELDS:
                raise ConfigError("Motion.%s moves %r, which is not a pose field" % (key, joint))
            if joint in BEND_FIELDS and axis != 1:
                raise ConfigError("Motion.%s moves the bend %s on axis %d: bends use axis 1" % (key, joint, axis))
            if joint == "pelvis" and axis != 2:
                raise ConfigError("Motion.%s moves pelvis on axis %d: only axis 2 (height) is defined" % (key, axis))
    for key, value in cfg["Jolt"].items():
        if key not in poses:
            raise ConfigError("Jolt.%s names no pose in SurvivorPoseConfig.Poses" % key)
        if not isinstance(value, tuple):
            raise ConfigError("Jolt.%s should be { pelvis, waist.x, tau }" % key)
    for via in ("ToDownedVia", "GetUpVia", "LedgeUpFrom"):
        if cfg["Blend"][via] not in poses:
            raise ConfigError("Blend.%s = %r names no pose in SurvivorPoseConfig.Poses" % (via, cfg["Blend"][via]))
    source = cfg["source"]
    for function, line in PORTED_LINES:
        if line not in source:
            raise ConfigError("SurvivorPoseConfig.%s no longer contains `%s`: pose_previz.py ports that function "
                              "by hand, so bring its port in step with the Luau" % (function, line))


def read_other(path, table, key):
    """One number from another config table (MapConfig.Ledges.HangDrop,
    GameConfig.Survivor.LedgeHangTime); a comment after the value is allowed
    there, as those files allow it."""
    with open(path, encoding="utf-8") as fh:
        text = fh.read()
    start = text.index("%s = table.freeze({" % table)
    end = text.index("\n})", start)
    m = re.search(r"^\t%s = (-?\d+(?:\.\d+)?)," % key, text[start:end], re.M)
    if not m:
        raise ConfigError("%s.%s not found in %s" % (table, key, os.path.relpath(path, ROOT)))
    return float(m.group(1))


# --proposed: three rule changes this lane proposes to the spec (see the report
# that came with this file), off by default so the default run checks the spec
# exactly as written. They change the maths, never a check's limit:
#   R6 pull-up    raise the hand target instead of sliding it inland (A5 step 11)
#   wall fold     R6 folds at the hip only; folded knees <= 150, hips <= 140; a
#                 trunk sat up by the head wall adds the same to both hips (A5)
#   blends        the raise-only clamp on the blended body every frame (A7)
PROPOSED = False

CFG = None
FIT = LEDGE = DOWNED = HUNTER_CFG = CHARGER_CFG = JOCKEY_CFG = BLEND = JOLT = FOLD = POSES = MOTION = FLAGS = None
HANG_DROP = LEDGE_HANG_TIME = None


def bind(cfg):
    global CFG, FIT, LEDGE, DOWNED, HUNTER_CFG, CHARGER_CFG, JOCKEY_CFG, BLEND, JOLT, FOLD, POSES, MOTION, FLAGS
    global HANG_DROP, LEDGE_HANG_TIME
    CFG = cfg
    FLAGS, FIT, LEDGE, DOWNED = cfg["Flags"], cfg["Fit"], cfg["Ledge"], cfg["Downed"]
    HUNTER_CFG, CHARGER_CFG, JOCKEY_CFG = cfg["Hunter"], cfg["Charger"], cfg["Jockey"]
    BLEND, JOLT, FOLD, POSES, MOTION = cfg["Blend"], cfg["Jolt"], cfg["R6Fold"], cfg["Poses"], cfg["Motion"]
    HANG_DROP = read_other(MAP_CONFIG, "MapConfig.Ledges", "HangDrop")
    LEDGE_HANG_TIME = read_other(GAME_CONFIG, "GameConfig.Survivor", "LedgeHangTime")


# ── CFrame maths ────────────────────────────────────────────────────────────
#
# modelkit's CF is the frame type throughout (R as rows, p as a position,
# CFrame.Angles == Rx @ Ry @ Rz). The products are written out by hand here
# because the check runs thousands of solves and modelkit's general ones are
# five times slower; angles() is checked against modelkit's ang() at start-up.

IDENTITY = CF()


def mul(a, b):
    (a00, a01, a02), (a10, a11, a12), (a20, a21, a22) = a.R
    (b00, b01, b02), (b10, b11, b12), (b20, b21, b22) = b.R
    bx, by, bz = b.p
    ax, ay, az = a.p
    return CF([[a00 * b00 + a01 * b10 + a02 * b20, a00 * b01 + a01 * b11 + a02 * b21,
                a00 * b02 + a01 * b12 + a02 * b22],
               [a10 * b00 + a11 * b10 + a12 * b20, a10 * b01 + a11 * b11 + a12 * b21,
                a10 * b02 + a11 * b12 + a12 * b22],
               [a20 * b00 + a21 * b10 + a22 * b20, a20 * b01 + a21 * b11 + a22 * b21,
                a20 * b02 + a21 * b12 + a22 * b22]],
              (a00 * bx + a01 * by + a02 * bz + ax, a10 * bx + a11 * by + a12 * bz + ay,
               a20 * bx + a21 * by + a22 * bz + az))


def pt(a, v):
    (a00, a01, a02), (a10, a11, a12), (a20, a21, a22) = a.R
    x, y, z = v
    ax, ay, az = a.p
    return (a00 * x + a01 * y + a02 * z + ax, a10 * x + a11 * y + a12 * z + ay, a20 * x + a21 * y + a22 * z + az)


def vrot(a, v):
    (a00, a01, a02), (a10, a11, a12), (a20, a21, a22) = a.R
    x, y, z = v
    return (a00 * x + a01 * y + a02 * z, a10 * x + a11 * y + a12 * z, a20 * x + a21 * y + a22 * z)


def inv(a):
    (a00, a01, a02), (a10, a11, a12), (a20, a21, a22) = a.R
    x, y, z = a.p
    return CF([[a00, a10, a20], [a01, a11, a21], [a02, a12, a22]],
              (-(a00 * x + a10 * y + a20 * z), -(a01 * x + a11 * y + a21 * z), -(a02 * x + a12 * y + a22 * z)))


def rot(a):
    """x.Rotation: the same turn, at the origin."""
    return CF([list(a.R[0]), list(a.R[1]), list(a.R[2])])


def trans(v):
    return at(v[0], v[1], v[2])


def angles(x, y, z):
    """CFrame.Angles(rad x, rad y, rad z) for degrees: Rx @ Ry @ Rz."""
    a, b, c = math.radians(x), math.radians(y), math.radians(z)
    ca, sa, cb, sb, cc, sc = math.cos(a), math.sin(a), math.cos(b), math.sin(b), math.cos(c), math.sin(c)
    return CF([[cb * cc, -cb * sc, sb],
               [sa * sb * cc + ca * sc, ca * cc - sa * sb * sc, -sa * cb],
               [sa * sc - ca * sb * cc, sa * cc + ca * sb * sc, ca * cb]])


def rx(deg):
    a = math.radians(deg)
    c, s = math.cos(a), math.sin(a)
    return CF([[1.0, 0.0, 0.0], [0.0, c, -s], [0.0, s, c]])


def ry(deg):
    a = math.radians(deg)
    c, s = math.cos(a), math.sin(a)
    return CF([[c, 0.0, s], [0.0, 1.0, 0.0], [-s, 0.0, c]])


def from12(c):
    """A CFrame from CFrame:GetComponents() order: x, y, z, R00 ... R22."""
    x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 = (float(v) for v in c)
    return CF([[r00, r01, r02], [r10, r11, r12], [r20, r21, r22]], (x, y, z))


def add(a, b):
    return (a[0] + b[0], a[1] + b[1], a[2] + b[2])


def sub(a, b):
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def scale(a, k):
    return (a[0] * k, a[1] * k, a[2] * k)


def dot(a, b):
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


def cross(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def length(a):
    return math.sqrt(a[0] * a[0] + a[1] * a[1] + a[2] * a[2])


def unit(a):
    n = length(a)
    return (a[0] / n, a[1] / n, a[2] / n) if n > 1e-12 else (0.0, 0.0, 0.0)


def clamp(v, lo, hi):
    return lo if v < lo else hi if v > hi else v


def lerp(a, b, t):
    return a + (b - a) * t


def look_at(p, target, up=(0.0, 1.0, 0.0)):
    """CFrame.lookAt: at p, LookVector (-Z) toward target."""
    f = unit(sub(target, p))
    r = unit(cross(f, up))
    u = cross(r, f)
    return CF([[r[0], u[0], -f[0]], [r[1], u[1], -f[1]], [r[2], u[2], -f[2]]], p)


def yaw_of(cf):
    """atan2(-look.X, -look.Z) of the flattened LookVector, in degrees."""
    return math.degrees(math.atan2(cf.R[0][2], cf.R[2][2]))


def bearing(p, target):
    """The yaw that faces from p toward target, flat."""
    return math.degrees(math.atan2(-(target[0] - p[0]), -(target[2] - p[2])))


def turn_toward(current, target, dt):
    """The partner yaw's turn (A5): straight to the bearing at the start, then
    at most Fit.YawRate degrees a second."""
    delta = (target - current + 180.0) % 360.0 - 180.0
    step = FIT["YawRate"] * dt
    return target if abs(delta) <= step else current + math.copysign(step, delta)


def quat(R):
    m00, m01, m02 = R[0]
    m10, m11, m12 = R[1]
    m20, m21, m22 = R[2]
    tr = m00 + m11 + m22
    if tr > 0:
        s = math.sqrt(tr + 1.0) * 2
        return (0.25 * s, (m21 - m12) / s, (m02 - m20) / s, (m10 - m01) / s)
    if m00 > m11 and m00 > m22:
        s = math.sqrt(1.0 + m00 - m11 - m22) * 2
        return ((m21 - m12) / s, 0.25 * s, (m01 + m10) / s, (m02 + m20) / s)
    if m11 > m22:
        s = math.sqrt(1.0 + m11 - m00 - m22) * 2
        return ((m02 - m20) / s, (m01 + m10) / s, 0.25 * s, (m12 + m21) / s)
    s = math.sqrt(1.0 + m22 - m00 - m11) * 2
    return ((m10 - m01) / s, (m02 + m20) / s, (m12 + m21) / s, 0.25 * s)


def quat_matrix(q):
    w, x, y, z = q
    return [[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
            [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
            [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]]


def lerp_cf(a, b, t):
    """CFrame:Lerp: the position straight, the turn the short way round."""
    qa, qb = quat(a.R), quat(b.R)
    d = qa[0] * qb[0] + qa[1] * qb[1] + qa[2] * qb[2] + qa[3] * qb[3]
    if d < 0:
        qb = (-qb[0], -qb[1], -qb[2], -qb[3])
        d = -d
    if d > 0.99995:
        q = tuple(qa[i] + (qb[i] - qa[i]) * t for i in range(4))
    else:
        th = math.acos(min(1.0, d))
        s0, s1 = math.sin((1 - t) * th) / math.sin(th), math.sin(t * th) / math.sin(th)
        q = tuple(qa[i] * s0 + qb[i] * s1 for i in range(4))
    n = math.sqrt(sum(v * v for v in q))
    q = tuple(v / n for v in q)
    return CF(quat_matrix(q), tuple(a.p[i] + (b.p[i] - a.p[i]) * t for i in range(3)))


def lo_y(cf, size):
    """The lowest corner of a box, without building its eight corners."""
    R = cf.R
    return cf.p[1] - 0.5 * (abs(R[1][0]) * size[0] + abs(R[1][1]) * size[1] + abs(R[1][2]) * size[2])


def hi_y(cf, size):
    R = cf.R
    return cf.p[1] + 0.5 * (abs(R[1][0]) * size[0] + abs(R[1][1]) * size[1] + abs(R[1][2]) * size[2])


def corners(cf, size):
    hx, hy, hz = size[0] / 2, size[1] / 2, size[2] / 2
    return [pt(cf, (x, y, z)) for x in (-hx, hx) for y in (-hy, hy) for z in (-hz, hz)]


def local_of(point, cf):
    R = cf.R
    d = (point[0] - cf.p[0], point[1] - cf.p[1], point[2] - cf.p[2])
    return (R[0][0] * d[0] + R[1][0] * d[1] + R[2][0] * d[2], R[0][1] * d[0] + R[1][1] * d[1] + R[2][1] * d[2],
            R[0][2] * d[0] + R[1][2] * d[1] + R[2][2] * d[2])


def inside(point, cf, size, shrink=0.0):
    loc = local_of(point, cf)
    return all(abs(loc[i]) < size[i] / 2 - shrink for i in range(3))


def depth_in(point, cf, size):
    """How deep a point is inside a box (the shortest way out); 0 outside."""
    loc = local_of(point, cf)
    return max(0.0, min(size[i] / 2 - abs(loc[i]) for i in range(3)))


# ── rigs ────────────────────────────────────────────────────────────────────
#
# The built-in rigs are spec C1's tables, written the way PoseSelfTest dumps a
# real rig (POSE_RIG JSON: parts, and joints keyed by Part1 with C0/C1 in
# GetComponents order), so a dump from Studio goes through exactly the same
# code as these.

ROOT_PART = "HumanoidRootPart"
R6_AXIAL = (-1, 0, 0, 0, 0, 1, 0, 1, 0)
R6_RIGHT = (0, 0, 1, 0, 1, 0, -1, 0, 0)
R6_LEFT = (0, 0, -1, 0, 1, 0, 1, 0, 0)
NO_TURN = (1, 0, 0, 0, 1, 0, 0, 0, 1)


def _joint(child, parent, p0, r0, p1, r1):
    return {"child": child, "parent": parent, "c0": tuple(p0) + tuple(r0), "c1": tuple(p1) + tuple(r1)}


BLOCK_R6 = {
    "name": "BlockR6", "kind": "R6", "rigType": "R6", "jointType": "Motor6D", "hipHeight": 0.0,
    "parts": {ROOT_PART: (2, 2, 1), "Torso": (2, 2, 1), "Head": (2, 1, 1), "Right Arm": (1, 2, 1),
              "Left Arm": (1, 2, 1), "Right Leg": (1, 2, 1), "Left Leg": (1, 2, 1)},
    "joints": [
        _joint("Torso", ROOT_PART, (0, 0, 0), R6_AXIAL, (0, 0, 0), R6_AXIAL),
        _joint("Head", "Torso", (0, 1, 0), R6_AXIAL, (0, -0.5, 0), R6_AXIAL),
        _joint("Right Arm", "Torso", (1, 0.5, 0), R6_RIGHT, (-0.5, 0.5, 0), R6_RIGHT),
        _joint("Left Arm", "Torso", (-1, 0.5, 0), R6_LEFT, (0.5, 0.5, 0), R6_LEFT),
        _joint("Right Leg", "Torso", (1, -1, 0), R6_RIGHT, (0.5, 1, 0), R6_RIGHT),
        _joint("Left Leg", "Torso", (-1, -1, 0), R6_LEFT, (-0.5, 1, 0), R6_LEFT),
    ],
}

# The R15 block rig. Its knee and ankle rows (where the thigh ends and the shin
# and foot begin) are approximate: nobody has measured them in Studio. A
# PoseSelfTest dump (--rig, --compare) supersedes them.
BLOCK_R15 = {
    "name": "BlockR15", "kind": "R15", "rigType": "R15", "jointType": "Motor6D", "hipHeight": 2.0,
    "approximate": "knee and ankle rows",
    "parts": {ROOT_PART: (2, 2, 1), "LowerTorso": (2, 0.4, 1), "UpperTorso": (2, 1.6, 1), "Head": (2, 1, 1),
              "RightUpperArm": (1, 1.169, 1), "RightLowerArm": (1, 1.052, 1), "RightHand": (1, 0.3, 1),
              "LeftUpperArm": (1, 1.169, 1), "LeftLowerArm": (1, 1.052, 1), "LeftHand": (1, 0.3, 1),
              "RightUpperLeg": (1, 1.217, 1), "RightLowerLeg": (1, 1.193, 1), "RightFoot": (1, 0.3, 1),
              "LeftUpperLeg": (1, 1.217, 1), "LeftLowerLeg": (1, 1.193, 1), "LeftFoot": (1, 0.3, 1)},
    "joints": [
        _joint("LowerTorso", ROOT_PART, (0, -1, 0), NO_TURN, (0, -0.2, 0), NO_TURN),
        _joint("UpperTorso", "LowerTorso", (0, 0.2, 0), NO_TURN, (0, -0.8, 0), NO_TURN),
        _joint("Head", "UpperTorso", (0, 0.8, 0), NO_TURN, (0, -0.5, 0), NO_TURN),
        _joint("RightUpperArm", "UpperTorso", (1, 0.563, 0), NO_TURN, (-0.5, 0.394, 0), NO_TURN),
        _joint("LeftUpperArm", "UpperTorso", (-1, 0.563, 0), NO_TURN, (0.5, 0.394, 0), NO_TURN),
        _joint("RightLowerArm", "RightUpperArm", (0, -0.334, 0), NO_TURN, (0, 0.259, 0), NO_TURN),
        _joint("LeftLowerArm", "LeftUpperArm", (0, -0.334, 0), NO_TURN, (0, 0.259, 0), NO_TURN),
        _joint("RightHand", "RightLowerArm", (0, -0.501, 0), NO_TURN, (0, 0.125, 0), NO_TURN),
        _joint("LeftHand", "LeftLowerArm", (0, -0.501, 0), NO_TURN, (0, 0.125, 0), NO_TURN),
        _joint("RightUpperLeg", "LowerTorso", (0.5, -0.2, 0), NO_TURN, (0, 0.42, 0), NO_TURN),
        _joint("LeftUpperLeg", "LowerTorso", (-0.5, -0.2, 0), NO_TURN, (0, 0.42, 0), NO_TURN),
        _joint("RightLowerLeg", "RightUpperLeg", (0, -0.409, 0), NO_TURN, (0, 0.394, 0), NO_TURN),  # approximate
        _joint("LeftLowerLeg", "LeftUpperLeg", (0, -0.409, 0), NO_TURN, (0, 0.394, 0), NO_TURN),  # approximate
        _joint("RightFoot", "RightLowerLeg", (0, -0.547, 0), NO_TURN, (0, 0.08, 0), NO_TURN),  # approximate
        _joint("LeftFoot", "LeftLowerLeg", (0, -0.547, 0), NO_TURN, (0, 0.08, 0), NO_TURN),  # approximate
    ],
}


def scaled(spec, k, name):
    """A rig at InfectedConfig scale k: every size and joint offset times k."""
    out = dict(spec, name=name, hipHeight=spec["hipHeight"] * k)
    out["parts"] = {n: tuple(v * k for v in size) for n, size in spec["parts"].items()}
    out["joints"] = [dict(j, c0=tuple(v * k for v in j["c0"][:3]) + tuple(j["c0"][3:]),
                          c1=tuple(v * k for v in j["c1"][:3]) + tuple(j["c1"][3:])) for j in spec["joints"]]
    return out


# PoseRig's segment for each body part (spec A4). An R6 limb is one part, so
# its segment is the fold (armR6 = armR turned by the elbow's chord).
R15_SEG = {"LowerTorso": "pelvis", "UpperTorso": "chest", "Head": "head",
           "RightUpperArm": "armR", "RightLowerArm": "foreR", "RightHand": "handR",
           "LeftUpperArm": "armL", "LeftLowerArm": "foreL", "LeftHand": "handL",
           "RightUpperLeg": "legR", "RightLowerLeg": "shinR", "RightFoot": "footR",
           "LeftUpperLeg": "legL", "LeftLowerLeg": "shinL", "LeftFoot": "footL"}
R6_SEG = {"Torso": "chest", "Head": "head", "Right Arm": "armR6", "Left Arm": "armL6",
          "Right Leg": "legR6", "Left Leg": "legL6"}
REQUIRED_PARTS = {
    "R15": ("LowerTorso", "UpperTorso", "Head", "RightUpperArm", "RightLowerArm", "LeftUpperArm", "LeftLowerArm",
            "RightUpperLeg", "RightLowerLeg", "LeftUpperLeg", "LeftLowerLeg"),
    "R6": ("Torso", "Head", "Right Arm", "Left Arm", "Right Leg", "Left Leg"),
}
# The joints an upper-mask pose owns (spec A2); the rest stay with the Animator.
UPPER_MASK = {
    "R15": frozenset(("UpperTorso", "Head", "RightUpperArm", "RightLowerArm", "RightHand", "LeftUpperArm",
                      "LeftLowerArm", "LeftHand")),
    "R6": frozenset(("Head", "Right Arm", "Left Arm")),
}
NAMES = {
    "R15": {"pelvis": "LowerTorso", "chest": "UpperTorso", "torsos": ("UpperTorso", "LowerTorso"),
            "hips": ("RightUpperLeg", "LeftUpperLeg"), "upper": {"R": "RightUpperArm", "L": "LeftUpperArm"},
            "lower": {"R": "RightLowerArm", "L": "LeftLowerArm"}, "hand": {"R": "RightHand", "L": "LeftHand"},
            "shin": {"R": "RightLowerLeg", "L": "LeftLowerLeg"}, "foot": {"R": "RightFoot", "L": "LeftFoot"}},
    "R6": {"pelvis": "Torso", "chest": "Torso", "torsos": ("Torso",), "hips": ("Right Leg", "Left Leg"),
           "upper": {"R": "Right Arm", "L": "Left Arm"}, "lower": {"R": "Right Arm", "L": "Left Arm"},
           "hand": {"R": "Right Arm", "L": "Left Arm"}, "shin": {"R": "Right Leg", "L": "Left Leg"},
           "foot": {"R": "Right Leg", "L": "Left Leg"}},
}


class RigError(Exception):
    pass


class Joint:
    __slots__ = ("child", "parent", "c0", "c1", "c0i", "c1i", "q", "qi")

    def __init__(self, child, parent, c0, c1):
        self.child, self.parent, self.c0, self.c1 = child, parent, c0, c1
        self.c0i, self.c1i = inv(c0), inv(c1)
        self.q = self.qi = None


def stand_height(rig_type, hip_height, root_size, left_leg_size):
    """SurvivorPoseConfig.standHeight: R15 HipHeight + RootPart.Size.Y/2; R6 the
    left leg's height + RootPart.Size.Y/2 + HipHeight; 3 with no root."""
    if root_size is None:
        return 3.0
    if rig_type == "R6":
        leg = left_leg_size[1] if left_leg_size else 2.0
        return max(leg + root_size[1] / 2 + hip_height, 1.0)
    return max(hip_height + root_size[1] / 2, 1.0)


def hunter_seat(victim, floor_y, k):
    """SurvivorPoseConfig.hunterSeat: over the lying survivor's chest, behind
    their root, facing their head, pitched forward."""
    look = (-victim.R[0][2], -victim.R[1][2], -victim.R[2][2])
    flat = (look[0], 0.0, look[2])
    back = scale(unit(flat), -1.0) if length(flat) > 1e-3 else (0.0, 0.0, 1.0)
    p = victim.p
    seat = add((p[0], floor_y + HUNTER_CFG["Height"] * k, p[2]), scale(back, HUNTER_CFG["Back"] * k))
    return mul(look_at(seat, add(seat, back)), angles(-HUNTER_CFG["Pitch"], 0, 0))


class Rig:
    """A rig, and what PoseRig derives from it once (spec A4): the joints in
    tree order from the root, rest frames and rest rotations, each joint's Q,
    the hip centre, standHeight, and the arm's rest vectors for the IK."""

    def __init__(self, spec):
        self.name = spec["name"]
        self.kind = spec["kind"]
        if self.kind not in ("R6", "R15"):
            raise RigError("%s: kind %r is neither R6 nor R15" % (self.name, self.kind))
        self.rig_type = spec.get("rigType", self.kind)
        self.joint_type = spec.get("jointType", "Motor6D")
        self.hip_height = float(spec.get("hipHeight", 0.0))
        self.approximate = spec.get("approximate")
        self.sizes = {n: tuple(float(v) for v in s) for n, s in spec["parts"].items()}
        self.dumped_stand = spec.get("standHeight")
        joints = []
        seen = set()
        for j in spec["joints"]:
            if j["child"] in seen:
                raise RigError("%s: two joints drive %s" % (self.name, j["child"]))
            seen.add(j["child"])
            joints.append(Joint(j["child"], j["parent"], from12(j["c0"]), from12(j["c1"])))
        kids = {}
        for j in joints:
            kids.setdefault(j.parent, []).append(j)
        order, frontier = [], [ROOT_PART]
        while frontier:
            nxt = []
            for p in frontier:
                for j in kids.get(p, ()):
                    order.append(j)
                    nxt.append(j.child)
            frontier = nxt
        self.order = order
        self.by_child = {j.child: j for j in order}
        names = NAMES[self.kind]
        missing = [n for n in REQUIRED_PARTS[self.kind] if n not in self.by_child]
        if missing:
            raise RigError("%s: required joint(s) missing or not reached from the root: %s"
                           % (self.name, ", ".join(missing)))
        for n in list(self.by_child) + [ROOT_PART]:
            if n not in self.sizes:
                raise RigError("%s: no size for part %s" % (self.name, n))
        self.pelvis_part, self.chest_part = names["pelvis"], names["chest"]
        self.root_joint = self.by_child[self.pelvis_part]
        if self.root_joint.parent != ROOT_PART:
            raise RigError("%s: the root joint's Part0 is %s, not the root" % (self.name, self.root_joint.parent))
        # Rest frames from the root (Rest[HRP] = identity), and each joint's Q:
        # the parent's rest rotation times C0's own, which lets one formula pose
        # R6's quarter-turned bases and R15's square ones alike.
        rest = {ROOT_PART: IDENTITY}
        for j in order:
            rest[j.child] = mul(mul(rest[j.parent], j.c0), j.c1i)
        self.rest = rest
        self.rr = {n: rot(cf) for n, cf in rest.items()}
        for j in order:
            j.q = mul(self.rr[j.parent], rot(j.c0))
            j.qi = inv(j.q)
        segmap = R6_SEG if self.kind == "R6" else R15_SEG
        self.seg = {ROOT_PART: None}
        for j in order:
            self.seg[j.child] = segmap.get(j.child, self.seg[j.parent])
        hips = [self.by_child[h] for h in names["hips"]]
        for h in hips:
            if h.parent != self.pelvis_part:
                raise RigError("%s: hip %s hangs from %s, not the pelvis part" % (self.name, h.child, h.parent))
        self.hipc = scale(add(hips[0].c0.p, hips[1].c0.p), 0.5)
        self.stand = stand_height(self.rig_type, self.hip_height, self.sizes.get(ROOT_PART),
                                  self.sizes.get("Left Leg"))
        self.s = self.stand / 3.0
        self.dip = FIT["LimbDipR6"] if self.kind == "R6" else FIT["LimbDipR15"]
        self.torsos = names["torsos"]
        self.torso_parts = tuple(dict.fromkeys((self.pelvis_part, self.chest_part, "Head")))
        self.limb_parts = tuple(j.child for j in order if j.child not in self.torso_parts)
        self.limbs = tuple(n for n in self.limb_parts if n not in self.torsos)
        self.names = names
        self.hand = {s: (names["hand"][s] if names["hand"][s] in self.by_child else names["lower"][s]) for s in "RL"}
        self.foot = {s: (names["foot"][s] if names["foot"][s] in self.by_child else names["shin"][s]) for s in "RL"}
        # The arm's rest vectors for the ledge IK (A4), in the root-aligned rest
        # frame: shoulder to elbow (u) and elbow to hand end (f) on R15, and the
        # whole straight arm (c) on R6.
        self.ik = {}
        for side in "RL":
            sj = self.by_child[names["upper"][side]]
            shoulder = pt(rest[sj.parent], sj.c0.p)
            hand = self.hand[side]
            end = pt(rest[hand], (0.0, -self.sizes[hand][1] / 2, 0.0))
            if self.kind == "R15":
                ej = self.by_child[names["lower"][side]]
                elbow = pt(rest[ej.parent], ej.c0.p)
                self.ik[side] = {"u": sub(elbow, shoulder), "f": sub(end, elbow)}
            else:
                self.ik[side] = {"c": sub(end, shoulder)}
        hand_part = "RightHand" if self.kind == "R15" and "RightHand" in self.by_child else names["upper"]["R"]
        self.hand_depth = self.sizes[hand_part][2]
        # legLen and torsoLen for the wall fold (A5), from the rest pose.
        hip_joint_y = pt(rest[self.pelvis_part], hips[0].c0.p)[1]
        sole = min(lo_y(rest[self.foot[s]], self.sizes[self.foot[s]]) for s in "RL")
        self.leg_len = hip_joint_y - sole
        self.torso_len = hi_y(rest["Head"], self.sizes["Head"]) - pt(rest[self.pelvis_part], self.hipc)[1]


def load_rig_file(path):
    """POSE_RIG lines (PoseSelfTest's output, or just the JSON) from a file."""
    with open(path, encoding="utf-8", errors="replace") as fh:
        text = fh.read()
    specs = parse_rig_lines(text)
    if not specs:
        try:
            specs = {"rig": json.loads(text)}
        except ValueError:
            pass
    return list(specs.values())


def parse_rig_lines(text):
    specs = {}
    dec = json.JSONDecoder()
    for line in text.splitlines():
        at_ = line.find("POSE_RIG ")
        if at_ < 0:
            continue
        rest = line[at_ + len("POSE_RIG "):]
        brace = rest.find("{")
        if brace < 0:
            continue
        try:
            spec, _ = dec.raw_decode(rest[brace:])
        except ValueError as e:
            raise RigError("a POSE_RIG line does not decode as JSON (%s): %s..." % (e, line[:120]))
        name = spec.get("name") or rest[:brace].strip()
        spec["name"] = name
        specs[name] = spec
    return specs


# ── the solver (spec A4) ────────────────────────────────────────────────────


def chord(phi, a, b):
    """An R6 limb is one part, so a bend is shown by turning it to the chord
    from the shoulder (or hip) to where the bent limb's end would be."""
    t = math.radians(phi)
    return math.degrees(math.atan2(b * math.sin(t), a + b * math.cos(t)))


def compile_pose(raw, kind):
    """PoseRig.compile: a config block for this rig kind (r6_ fields applied),
    with every angle defaulting to 0 and the pelvis to standing, (0, 2, 0)."""
    pose = {}
    for k, v in raw.items():
        if not k.startswith("r6_"):
            pose[k] = list(v) if isinstance(v, tuple) else v
    if kind == "R6":
        for k, v in raw.items():
            if k.startswith("r6_"):
                pose[k[3:]] = list(v) if isinstance(v, tuple) else v
    for f in VEC_FIELDS:
        if f not in pose:
            pose[f] = [0.0, 2.0, 0.0] if f == "pelvis" else [0.0, 0.0, 0.0]
    for f in BEND_FIELDS:
        pose.setdefault(f, 0.0)
    return pose


def copy_pose(pose):
    return {k: (list(v) if isinstance(v, list) else v) for k, v in pose.items()}


def segments(rig, pose, overrides=None):
    """Each segment's rotation in the pose frame F (A4)."""
    S = {}
    pelvis = angles(*pose["trunk"])
    chest = mul(pelvis, angles(*pose["waist"]))
    S["pelvis"], S["chest"] = pelvis, chest
    S["head"] = mul(chest, angles(*pose["neck"]))
    r6 = rig.kind == "R6"
    for side in "RL":
        held = overrides.get("arm" + side) if overrides else None
        if held is not None:
            arm = held
            fore = overrides.get("fore" + side, arm)
            hand = overrides.get("hand" + side, fore)
        else:
            arm = mul(chest, angles(*pose["shoulder" + side]))
            fore = mul(arm, rx(pose["elbow" + side]))
            hand = mul(fore, angles(*pose["wrist" + side]))
        leg = mul(pelvis, angles(*pose["hip" + side]))
        shin = mul(leg, rx(-pose["knee" + side]))
        S["arm" + side], S["fore" + side], S["hand" + side] = arm, fore, hand
        S["leg" + side], S["shin" + side] = leg, shin
        S["foot" + side] = mul(shin, angles(*pose["ankle" + side]))
        if r6:
            S["arm" + side + "6"] = held if held is not None else mul(
                arm, rx(chord(pose["elbow" + side], FOLD["ArmUpper"], FOLD["ArmLower"])))
            S["leg" + side + "6"] = mul(leg, rx(-chord(pose["knee" + side], FOLD["LegUpper"], FOLD["LegLower"])))
    return S


def solve(rig, pose, F, hrp, overrides=None):
    """PoseRig.solve: Part1 name -> Transform, every joint of the rig."""
    S = segments(rig, pose, overrides)
    T = {}
    s = rig.s
    for j in rig.order:
        if j is rig.root_joint:
            # Solved in target space: put the pelvis part where the pose wants
            # it in the world, then read back the Transform that does it.
            pel = pose["pelvis"]
            H = pt(F, (pel[0] * s, pel[1] * s, pel[2] * s))
            W = mul(mul(rot(F), S[rig.seg[j.child]]), rig.rr[j.child])
            hc = rig.hipc
            D = mul(mul(trans(H), W), at(-hc[0], -hc[1], -hc[2]))
            T[j.child] = mul(mul(j.c0i, mul(inv(hrp), D)), j.c1)
            continue
        s0, s1 = rig.seg[j.parent], rig.seg[j.child]
        if s0 is None or s1 is None:
            T[j.child] = IDENTITY
            continue
        T[j.child] = mul(mul(j.qi, mul(inv(S[s0]), S[s1])), j.q)
    return T


def fk(rig, T, hrp):
    """PoseRig.fk: part name -> world CFrame."""
    world = {ROOT_PART: hrp}
    for j in rig.order:
        world[j.child] = mul(mul(mul(world[j.parent], j.c0), T.get(j.child, IDENTITY)), j.c1i)
    return world


def masked(rig, T, mask):
    """What the controller writes: an upper-mask pose leaves the other joints
    to the Animator, which this previz shows as the rest pose."""
    if mask != "upper":
        return T
    keep = UPPER_MASK[rig.kind]
    return {k: v for k, v in T.items() if k in keep}


def hip_centre(rig, world):
    return pt(world[rig.pelvis_part], rig.hipc)


def end_of(rig, world, part):
    return pt(world[part], (0.0, -rig.sizes[part][1] / 2, 0.0))


def shoulder_at(rig, world, side):
    j = rig.by_child[rig.names["upper"][side]]
    return pt(world[j.parent], j.c0.p)


# ── IK (A4) ─────────────────────────────────────────────────────────────────


def _bent(u, f, phi):
    """u + Rx(phi) f, and its length."""
    a = math.radians(phi)
    c, s = math.cos(a), math.sin(a)
    v = (u[0] + f[0], u[1] + f[1] * c - f[2] * s, u[2] + f[1] * s + f[2] * c)
    return v, length(v)


def _perp(v, axis, fallback):
    a = unit(axis)
    w = sub(v, scale(a, dot(v, a)))
    if length(w) < 1e-6:
        w = sub(fallback, scale(a, dot(fallback, a)))
    return unit(w)


def _basis_turn(t, ew, c, el):
    """[t, ew, t x ew] . [c, el, c x el]^T: the turn taking c to t and el to ew."""
    tz, cz = cross(t, ew), cross(c, el)
    a = (t, ew, tz)
    b = (c, el, cz)
    return CF([[sum(a[k][i] * b[k][j] for k in range(3)) for j in range(3)] for i in range(3)])


def two_bone(rig, side, shoulder, target, pole):
    """R15: the elbow bend that makes the arm reach the target (20-step
    bisection in [0, ElbowMax]), then the turn that points it there with the
    elbow toward the pole. Everything in F's frame."""
    u, f = rig.ik[side]["u"], rig.ik[side]["f"]
    t = sub(target, shoulder)
    want = length(t)
    top = LEDGE["ElbowMax"]
    r0, r1 = _bent(u, f, 0.0)[1], _bent(u, f, top)[1]
    falling = r0 >= r1
    if (want >= r0) if falling else (want <= r0):
        phi = 0.0
    elif (want <= r1) if falling else (want >= r1):
        phi = top
    else:
        lo, hi = 0.0, top
        for _ in range(20):
            mid = (lo + hi) / 2
            longer = _bent(u, f, mid)[1] > want
            if longer == falling:
                lo = mid
            else:
                hi = mid
        phi = (lo + hi) / 2
    c = _bent(u, f, phi)[0]
    el = _perp(u, c, (0.0, 0.0, -1.0))
    ew = _perp(pole, t, (0.0, 0.0, 1.0))
    arm = _basis_turn(unit(t), ew, unit(c), el)
    fore = mul(arm, rx(phi))
    return {"arm" + side: arm, "fore" + side: fore, "hand" + side: fore}, phi


def aim(rig, side, shoulder, target):
    """R6: the straight arm pointed at the target, its front toward the wall."""
    c = rig.ik[side]["c"]
    t = sub(target, shoulder)
    front = (0.0, 0.0, -1.0)
    el = _perp(front, c, (1.0, 0.0, 0.0))
    ew = _perp(front, t, (1.0, 0.0, 0.0))
    return {"arm" + side: _basis_turn(unit(t), ew, unit(c), el)}


# ── fits (A5) ───────────────────────────────────────────────────────────────


def floor_frame(hrp, floor_y, yaw):
    return mul(at(hrp.p[0], floor_y, hrp.p[2]), ry(yaw))


def _placed(rig, pose, y, F, hrp):
    p = copy_pose(pose)
    p["pelvis"] = [pose["pelvis"][0], y, pose["pelvis"][2]]
    return fk(rig, solve(rig, p, F, hrp), hrp)


def floor_fit(rig, pose, F, hrp, floor_y, raise_only):
    """PoseRig.floorFit, returning the fitted pelvis.y: the lowest torso or
    head corner at floor + FloorClearance, then the body raised if a limb sinks
    past the limb dip. raise_only (the root anchor) does the second step only."""
    y = pose["pelvis"][1]
    if not raise_only:
        world = _placed(rig, pose, y, F, hrp)
        low_t = min(lo_y(world[n], rig.sizes[n]) for n in rig.torso_parts)
        y += (floor_y + FIT["FloorClearance"] - low_t) / rig.s
    world = _placed(rig, pose, y, F, hrp)
    low_l = min(lo_y(world[n], rig.sizes[n]) for n in rig.limb_parts)
    if low_l < floor_y - rig.dip:
        y += (floor_y - rig.dip - low_l) / rig.s
    return y


def carry_frame(cr, cr_size_y):
    """F for the carry, from the Charger's own root (A5)."""
    k = cr_size_y / CHARGER_CFG["CarryRootHeight"]
    cp = CHARGER_CFG["CarryPelvis"]
    return mul(mul(trans(cr.p), ry(yaw_of(cr))), at(cp[0] * k, cp[1] * k, cp[2] * k))


class Box:
    def __init__(self, cf, size, label="wall"):
        self.cf, self.size, self.label = cf, tuple(size), label


def raycast(origin, direction, boxes):
    """(distance, point, normal) of the nearest box face the ray enters, or
    None; like Workspace:Raycast, a ray starting inside a box does not hit it."""
    best = None
    span = length(direction)
    for b in boxes:
        ib = inv(b.cf)
        o, d = pt(ib, origin), vrot(ib, direction)
        tmin, tmax, axis, sign = 0.0, 1.0, None, 0
        missed = False
        for i in range(3):
            h = b.size[i] / 2
            if abs(d[i]) < 1e-12:
                if o[i] < -h or o[i] > h:
                    missed = True
                    break
                continue
            t1, t2 = (-h - o[i]) / d[i], (h - o[i]) / d[i]
            enter = -1 if d[i] > 0 else 1
            if min(t1, t2) > tmin:
                tmin, axis, sign = min(t1, t2), i, enter
            tmax = min(tmax, max(t1, t2))
            if tmin > tmax:
                missed = True
                break
        if missed or axis is None:
            continue
        dist = tmin * span
        if best is None or dist < best[0]:
            normal = [0.0, 0.0, 0.0]
            normal[axis] = float(sign)
            best = (dist, add(origin, scale(direction, tmin)), vrot(b.cf, normal))
    return best


class LedgeFit:
    pass


def ledge_fit(rig, raw_pose, hrp, boxes, late, progress):
    """The ledge fit (A5 steps 1-8 and 10-11): the edge frame from three rays,
    the chest set ChestGap off the wall, hand-end targets at the edge, and the
    hanging height in closed form from the arm's reach."""
    fit = LedgeFit()
    s = rig.s
    look = unit((-hrp.R[0][2], 0.0, -hrp.R[2][2]))
    lip0 = hrp.p[1] + HANG_DROP
    up = (0.0, 1.0, 0.0)

    def ray(drop):
        return raycast((hrp.p[0], lip0 - drop, hrp.p[2]), scale(look, LEDGE["Ray"]), boxes)

    top = ray(LEDGE["RayTop"])
    fit.extra = 0.0
    if top is not None and top[0] <= LEDGE["ShiftMax"]:
        n = unit((top[2][0], 0.0, top[2][2]))
        against = scale(n, -1.0)
        facing = against if math.degrees(math.acos(clamp(dot(against, look), -1, 1))) <= LEDGE["FaceYawMax"] else look
        probe_from = add(add(top[1], scale(facing, LEDGE["LipProbeIn"])), scale(up, LEDGE["LipProbeUp"]))
        probe = raycast(probe_from, (0.0, -3.0, 0.0), boxes)
        lip = probe[1][1] if probe is not None and abs(probe[1][1] - lip0) <= LEDGE["LipSearch"] else lip0
        E = (top[1][0], lip, top[1][2])
        fit.free = False
        for drop in (LEDGE["RayMid"], LEDGE["RayLow"]):
            low = ray(drop)
            if low is not None and low[0] < top[0]:
                fit.extra = max(fit.extra, top[0] - low[0])
    else:
        lip = lip0
        E = add((hrp.p[0], lip, hrp.p[2]), scale(look, LEDGE["FreeAhead"]))
        facing = look
        fit.free = True
    F = look_at(E, add(E, facing))
    fit.F, fit.lip = F, lip
    fit.sides = ("R",) if late else ("R", "L")
    # 5-6: the trunk alone with the hips on the edge, then pushed off the wall
    # until the torso's front is ChestGap off it.
    trunk = copy_pose(raw_pose)
    trunk["pelvis"] = [0.0, 0.0, 0.0]
    world = fk(rig, solve(rig, trunk, F, hrp), hrp)
    iF = inv(F)
    s0 = {side: pt(iF, shoulder_at(rig, world, side)) for side in "RL"}
    zF = (F.R[0][2], F.R[1][2], F.R[2][2])
    min_z = 1e9
    for n in rig.torso_parts:
        for c in corners(world[n], rig.sizes[n]):
            min_z = min(min_z, dot(sub(c, F.p), zF))
    hz = 0.0 if fit.free else LEDGE["ChestGap"] - min_z
    hz += fit.extra
    if late:
        hz += LEDGE["LateSwing"] * s
    # 7: hand-end targets just over the lip, their wall-side faces HandGap off it.
    targets = {}
    for side in "RL":
        sign = 1.0 if side == "R" else -1.0
        tz = s0[side][2] + hz if fit.free else LEDGE["HandGap"] + rig.hand_depth / 2
        targets[side] = (sign * (abs(s0[side][0]) + LEDGE["GripOut"] * s), LEDGE["GripUp"], tz)
    # 8: hang so the shoulder sits one reach from its target. The reach keeps
    # an ElbowBend on R15 so the arm is not locked dead straight.
    if rig.kind == "R15":
        reach = _bent(rig.ik["R"]["u"], rig.ik["R"]["f"], LEDGE["ElbowBend"])[1]
    else:
        reach = length(rig.ik["R"]["c"])
    hy = None
    for side in fit.sides:
        dx = targets[side][0] - s0[side][0]
        dz = targets[side][2] - (s0[side][2] + hz)
        y = targets[side][1] - s0[side][1] - math.sqrt(max(0.0, reach * reach - dx * dx - dz * dz))
        hy = y if hy is None else min(hy, y)
    hy += LEDGE["PullLift"] * s * progress
    fit.H = (0.0, hy, hz)
    fit.targets = targets
    fit.reach = reach
    return fit


def wall_fold(rig, pose, F, floor_y, boxes):
    """The wall fold (A5) at its settled value: feet near a wall fold the
    knees and hips, a wall behind sits the trunk up."""
    s = rig.s
    pel = pose["pelvis"]
    hip = pt(F, (pel[0] * s, pel[1] * s, pel[2] * s))
    ahead = unit((-F.R[0][2], 0.0, -F.R[2][2]))
    feet_len = rig.leg_len + FIT["FoldMargin"] * s
    hit = raycast((hip[0], floor_y + 0.5 * s, hip[2]), scale(ahead, feet_len), boxes)
    f = clamp((feet_len - hit[0]) / rig.leg_len, 0.0, 1.0) if hit else 0.0
    head_len = rig.torso_len + FIT["FoldMargin"] * s
    hit2 = raycast((hip[0], floor_y + 0.8 * s, hip[2]), scale(ahead, -head_len), boxes)
    f2 = clamp((head_len - hit2[0]) / rig.torso_len, 0.0, 1.0) if hit2 else 0.0
    p = copy_pose(pose)
    for side in "RL":
        if not (PROPOSED and rig.kind == "R6"):
            # (An R6 leg shows a bent knee by turning to its chord, backward,
            # which undoes the hip's fold; --proposed leaves it out on R6.)
            p["knee" + side] += FIT["FoldKnee"] * f
        p["hip" + side][0] += FIT["FoldHip"] * f
    p["trunk"][0] = lerp(p["trunk"][0], FIT["FoldTrunkTo"], f2)
    p["neck"][0] += FIT["FoldNeck"] * f2
    if PROPOSED:
        for side in "RL":
            p["hip" + side][0] = min(p["hip" + side][0] + pose["trunk"][0] - p["trunk"][0], 140.0)
            p["knee" + side] = min(p["knee" + side], 150.0)
    return p, f, f2


# ── motion and sub-states (B3) ──────────────────────────────────────────────


def wave_value(amp, hz, phase, wave, t):
    x = math.sin(2 * math.pi * hz * t + phase)
    if wave == 1:
        return amp * max(0.0, x)
    if wave == 2:
        return amp * (0.5 + 0.5 * x)
    return amp * x


def bump(pose, joint, axis, v):
    if joint in BEND_FIELDS:
        if axis == 1:
            pose[joint] += v
    else:
        pose[joint][axis - 1] += v


def apply_rows(pose, rows, t, gain=None):
    for joint, axis, amp, hz, phase, wave in rows:
        g = gain(joint) if gain else 1.0
        bump(pose, joint, axis, wave_value(amp * g, hz, phase, wave, t))


def lerp_pose(a, b, w):
    out = copy_pose(a)
    for k, v in a.items():
        if isinstance(v, list):
            out[k] = [lerp(v[i], b[k][i], w) for i in range(3)]
        elif isinstance(v, float):
            out[k] = lerp(v, b[k], w)
    return out


def smoothstep(w):
    w = clamp(w, 0.0, 1.0)
    return w * w * (3 - 2 * w)


class Spring:
    """src/shared/Util/Spring.lua for a number: semi-implicit Euler, dt at
    most 1/20."""

    def __init__(self, initial, speed, damping):
        self.position, self.velocity, self.target = initial, 0.0, initial
        self.speed, self.damping = speed, damping

    def update(self, dt):
        dt = min(dt, 1 / 20)
        spring = (self.position - self.target) * -(self.speed * self.speed)
        damping = self.velocity * -(2 * self.damping * self.speed)
        self.velocity += (spring + damping) * dt
        self.position += self.velocity * dt
        return self.position

    def impulse(self, amount):
        self.velocity += amount


def recoil_impulse(dt=1 / 60):
    """The Spring.impulse that peaks the Downed recoil at r = 1 (B3), at 60 Hz:
    the spring is linear, so it is 1 over the peak of a unit kick."""
    sp = Spring(0.0, DOWNED["RecoilSpeed"], DOWNED["RecoilDamping"])
    sp.impulse(1.0)
    peak = max(sp.update(dt) for _ in range(240))
    return 1.0 / peak


def slam_cycle(since_hit):
    return (since_hit + CHARGER_CFG["SlamImpactAt"]) % CHARGER_CFG["SlamPeriod"]


def slam_lift(c):
    """The Charger pummel's lift through its cycle: up (ease-out), down
    (ease-in) onto the impact, then small bounces."""
    end, hit, period = CHARGER_CFG["SlamLiftEnd"], CHARGER_CFG["SlamImpactAt"], CHARGER_CFG["SlamPeriod"]
    if c < end:
        k = c / end
        return 1 - (1 - k) ** 2
    if c < hit:
        k = (c - end) / (hit - end)
        return 1 - k * k
    k = (c - hit) / (period - hit)
    return CHARGER_CFG["SlamBounce"] * math.exp(-6 * k) * abs(math.sin(9 * k))


def slam_flop(c):
    hit, period = CHARGER_CFG["SlamImpactAt"], CHARGER_CFG["SlamPeriod"]
    if c < hit:
        return 0.0
    k = (c - hit) / (period - hit)
    return math.exp(-6 * k) * math.sin(9 * k)


def settle(t):
    w, z = BLEND["SettleOmega"], BLEND["SettleZeta"]
    return math.exp(-z * w * t) * math.cos(w * t * math.sqrt(1 - z * z))


def pose_at(sc, t, st):
    """The pose's values at time t (None: at rest, no motion) with the
    sub-states in `st` applied in angle space, before the solve (B3)."""
    key = sc.key
    base = sc.pose
    if st.get("revive"):
        base = lerp_pose(sc.pose, sc.revive_pose, smoothstep(clamp(st["revive"] / DOWNED["ReviveFull"], 0, 1)))
    p = copy_pose(base)
    rows = MOTION.get(key, ())
    if key == "Downed" and st.get("bw"):
        bw = DOWNED["BreathBW"]
        rows = [(r[0], r[1], bw[0], bw[1], bw[2], r[5]) if (r[0], r[1]) == ("trunk", 1) else r for r in rows]
    if t is not None and rows:
        gain = None
        if sc.anchor == "ledge":
            kick = (1.0 - sc.progress) * (LEDGE["FinalKick"] if st.get("final") else 1.0)
            gain = (lambda joint: kick if joint[:3] in ("hip", "kne") else 1.0)
        apply_rows(p, rows, t, gain)
    if key == "ChargerPummel" and (t is not None or "slam" in st):
        c = st["slam"] if "slam" in st else slam_cycle(t)
        lift = slam_lift(c)
        p["pelvis"][1] += CHARGER_CFG["SlamLift"] * lift
        p["trunk"][0] += CHARGER_CFG["SlamTrunk"] * lift
        flop = CHARGER_CFG["SlamArms"] * slam_flop(c)
        for side in "RL":
            p["hip" + side][0] += CHARGER_CFG["SlamHip"] * lift
            p["shoulder" + side][0] += flop
    if "aim" in st:
        pitch, yaw = st["aim"]
        p["shoulderR"][0] += clamp(pitch, DOWNED["AimPitchMin"], DOWNED["AimPitchMax"])
        p["shoulderR"][1] += clamp(yaw, -DOWNED["AimYaw"], DOWNED["AimYaw"])
    if st.get("recoil"):
        r = st["recoil"]
        p["shoulderR"][0] += DOWNED["RecoilShoulder"] * r
        p["elbowR"] += DOWNED["RecoilElbow"] * r
        p["neck"][0] += DOWNED["RecoilNeck"] * r
    if st.get("reload"):
        w = st["reload"]
        p["shoulderR"] = [lerp(p["shoulderR"][i], DOWNED["ReloadShoulder"][i], w) for i in range(3)]
        p["elbowR"] = lerp(p["elbowR"], DOWNED["ReloadElbow"], w)
        p["wristR"] = [lerp(p["wristR"][i], DOWNED["ReloadWrist"][i], w) for i in range(3)]
    if st.get("rescuer") is not None:
        p["neck"][1] += clamp(st["rescuer"], -DOWNED["RescuerYaw"], DOWNED["RescuerYaw"])
    if "weak_t" in st:
        w = clamp((st["weak_t"] - DOWNED["WeakFrom"]) / (DOWNED["WeakTo"] - DOWNED["WeakFrom"]), 0, 1)
        p["shoulderR"][0] += DOWNED["WeakAim"] * w
        p["trunk"][0] += DOWNED["WeakTrunk"] * w
        p["neck"][0] += DOWNED["WeakNeck"] * w
    if st.get("writhe"):
        p["hipR"][0] += DOWNED["WritheHip"] * st["writhe"]
        p["kneeR"] += DOWNED["WritheKnee"] * st["writhe"]
    if st.get("jolt"):
        j = JOLT[key]
        p["pelvis"][1] += j[0]
        p["waist"][0] += j[1]
    if "lean" in st and sc.rig.kind == "R15":
        lx, lz = st["lean"]
        p["waist"][0] += clamp(lx, -JOCKEY_CFG["LeanMax"], JOCKEY_CFG["LeanMax"])
        p["waist"][2] += clamp(lz, -JOCKEY_CFG["LeanMax"], JOCKEY_CFG["LeanMax"])
    if "settle" in st:
        g = st["settle"]
        p["trunk"][0] += BLEND["SettleTrunk"] * g
        p["pelvis"][1] += BLEND["SettlePelvis"] * g
    return p


# ── scenes ──────────────────────────────────────────────────────────────────
#
# A scene is one pose on one rig, set up the way the game sets it up: the root
# where the server leaves it, the partner where the server's own formula puts
# it, the floor at y = 0, and the pose fitted once at rest (motion never
# refits). Partners are block proxies at InfectedConfig's scales.

HUNTER = CHARGER = SMOKER = JOCKEY = None
PIN_KEYS = ("HunterPin", "HunterFend", "SmokerDrag", "SmokerHold", "ChargerCarry", "ChargerPummel", "JockeyRide",
            "Struggle")
LEDGE_ROOT_Y = 5.0  # PoseLineup's ledge mannequins: the root 5.0 up, the lip at 7.6
LEDGE_WALL = (6.0, 7.6, 2.0)


def make_partners():
    global HUNTER, CHARGER, SMOKER, JOCKEY
    HUNTER = Rig(scaled(BLOCK_R6, 1.0, "Hunter"))
    JOCKEY = Rig(scaled(BLOCK_R6, 0.82, "Jockey"))
    CHARGER = Rig(scaled(BLOCK_R15, 1.25, "Charger"))
    SMOKER = Rig(scaled(BLOCK_R15, 1.1, "Smoker"))


class Partner:
    def __init__(self, label, rig, root, pose=None):
        self.label, self.rig, self.root = label, rig, root
        if pose is None:
            self.world = fk(rig, {}, root)
        else:
            p = compile_pose(pose, rig.kind)
            F = mul(root, at(0.0, -rig.stand, 0.0))
            self.world = fk(rig, solve(rig, p, F, root), root)


class Scene:
    def __init__(self, rig, key, gap=1.2, free=False, progress=0.0):
        self.rig, self.key = rig, key
        self.raw = POSES[key]
        self.anchor, self.mask, self.face = self.raw["anchor"], self.raw["mask"], self.raw["face"]
        self.pose = compile_pose(self.raw, rig.kind)
        self.partner = None
        self.boxes = []
        self.floor_y = 0.0
        self.gap, self.free, self.progress = gap, free, progress
        self.ledge = None
        self.revive_pose = None
        self.label = key
        if self.anchor == "ledge":
            self._ledge(gap, free, progress)
        elif self.anchor == "carry":
            self._carry()
        else:
            self._standing()

    def _standing(self):
        rig, key = self.rig, self.key
        self.hrp = at(0.0, self.floor_y + rig.stand, 0.0)
        hrp = self.hrp
        look = (-hrp.R[0][2], 0.0, -hrp.R[2][2])
        if key == "HunterPin":
            self.partner = Partner("Hunter", HUNTER, hunter_seat(hrp, self.floor_y, rig.s))
        elif key == "HunterFend":
            # Today's ride (Hunter.lua stepPin): what FloorPin off leaves.
            p = hrp.p
            ride = look_at(add(add(p, (0.0, 1.1, 0.0)), scale(look, 1.2)), sub(p, (0.0, 1.0, 0.0)))
            self.partner = Partner("Hunter", HUNTER, ride)
        elif key in ("SmokerDrag", "SmokerHold"):
            # Off to the victim's right, as PoseLineup places it, so the body has
            # to turn to face it: 10 studs while dragging, 6 while holding.
            dist = 10.0 if key == "SmokerDrag" else 6.0
            right = (hrp.R[0][0], 0.0, hrp.R[2][0])
            sp = add((hrp.p[0], self.floor_y + SMOKER.stand, hrp.p[2]), scale(right, dist))
            self.partner = Partner("Smoker", SMOKER, look_at(sp, (hrp.p[0], sp[1], hrp.p[2])))
        elif key == "ChargerPummel":
            # The victim root faces world -Z after the slam (Charger.lua); the
            # Charger stands so that its root * (0, -1, -3) is the victim's spot.
            cy = self.floor_y + CHARGER.stand
            cr = look_at((hrp.p[0] + 3.0, cy, hrp.p[2]), (hrp.p[0], cy, hrp.p[2]))
            self.partner = Partner("Charger", CHARGER, cr, {"shoulderR": (40, 0, 10), "elbowR": 30})
        elif key == "JockeyRide":
            ro = JOCKEY_CFG["RiderOffset"]
            self.partner = Partner("Jockey", JOCKEY, mul(hrp, at(*ro)),
                                   {"hipR": (80, 0, 30), "hipL": (80, 0, -30), "shoulderR": (120, 0, 10),
                                    "shoulderL": (120, 0, -10)})
        yaw = yaw_of(hrp)
        if self.face == "partner" and self.partner is not None:
            # The bearing to the partner's root, reached straight away (A5).
            yaw = turn_toward(yaw, bearing(hrp.p, self.partner.root.p), 1e9)
        self.F = floor_frame(hrp, self.floor_y, yaw)
        self.pose["pelvis"][1] = floor_fit(self.rig, self.pose, self.F, hrp, self.floor_y, self.anchor == "root")
        if key == "Downed":
            other = Scene(rig, "DownedRevive")
            self.revive_pose = other.pose

    def _ledge(self, gap, free, progress):
        rig = self.rig
        self.hrp = at(0.0, self.floor_y + LEDGE_ROOT_Y, 0.0)
        lip = self.hrp.p[1] + HANG_DROP
        if not free:
            w, h, d = LEDGE_WALL
            self.boxes = [Box(at(0.0, lip - h / 2, -(gap + d / 2)), (w, h, d))]
        late = self.raw.get("arms") == "ikR"
        self.late = late
        self.ledge = ledge_fit(rig, self.pose, self.hrp, self.boxes, late, progress)
        self.F = self.ledge.F
        H = self.ledge.H
        self.pose["pelvis"] = [H[0] / rig.s, H[1] / rig.s, H[2] / rig.s]

    def _carry(self):
        rig = self.rig
        # The Charger on the floor facing -Z; the victim's root where the
        # Charger's CARRY_OFFSET (Charger.VictimOffset) holds it.
        cy = self.floor_y + CHARGER.stand
        vo = CHARGER_CFG["VictimOffset"]
        cr = at(0.0, cy, -vo[2])
        self.partner = Partner("Charger", CHARGER, cr, {"shoulderR": (70, 0, 10), "elbowR": 60})
        self.hrp = mul(cr, at(*vo))
        self.F = carry_frame(cr, CHARGER.sizes[ROOT_PART][1])


def sample(sc, t=None, st=None):
    """One instant of a scene: (pose values, written Transforms, world frames,
    extras)."""
    st = st or {}
    pose = pose_at(sc, t, st)
    if sc.anchor == "ledge":
        return ledge_sample(sc, pose, st)
    T = masked(sc.rig, solve(sc.rig, pose, sc.F, sc.hrp), sc.mask)
    return pose, T, fk(sc.rig, T, sc.hrp), {}


def pole_of(side):
    return ((1.0 if side == "R" else -1.0) * LEDGE["PoleOut"], 0.0, LEDGE["PoleBack"])


def ledge_sample(sc, pose, st):
    """A5 step 9 onward: the hands locked on their targets by IK every frame
    while the trunk and legs move; the late grip's free arm flails by FK."""
    rig, fit, p = sc.rig, sc.ledge, sc.progress
    for side in "RL":
        pose["hip" + side][0] += LEDGE["PullHip"] * p
        pose["knee" + side] += LEDGE["PullKnee"] * p
    if st.get("final"):
        pose["trunk"][2] += LEDGE["Tremble"] * st["final"]
    world = fk(rig, solve(rig, pose, sc.F, sc.hrp), sc.hrp)
    iF = inv(sc.F)
    targets, overrides, phis = {}, {}, {}
    for side in fit.sides:
        S = pt(iF, shoulder_at(rig, world, side))
        W = list(fit.targets[side])
        if st.get("scrabble") == side:
            W[0] += math.copysign(LEDGE["ScrabbleShift"], W[0]) * st.get("shift", 1.0)
            W[1] += LEDGE["ScrabbleLift"]
        if st.get("final"):
            W[1] += 0.03 * st["final"]
        if rig.kind == "R6" and p > 0:
            c = length(rig.ik[side]["c"])
            if length(sub(W, S)) < c:
                dx = W[0] - S[0]
                if PROPOSED:
                    # The straight arm stays on the drop side of the face and the
                    # hand rises over the lip; sliding inland runs it through the edge.
                    W[1] = S[1] + math.sqrt(max(0.0, c * c - dx * dx - (W[2] - S[2]) ** 2))
                else:
                    W[2] = max(S[2] - math.sqrt(max(0.0, c * c - (W[1] - S[1]) ** 2 - dx * dx)), -1.5 * rig.s)
        W = tuple(W)
        targets[side] = (S, W)
        if rig.kind == "R15":
            o, phis[side] = two_bone(rig, side, S, W, pole_of(side))
        else:
            o = aim(rig, side, S, W)
        overrides.update(o)
    T = solve(rig, pose, sc.F, sc.hrp, overrides)
    return pose, T, fk(rig, T, sc.hrp), {"targets": targets, "overrides": overrides, "phi": phis}


# ── checks (spec C1) ────────────────────────────────────────────────────────

ENVELOPE = 0.08
# The fits land some values exactly on a limit (the raise-only clamp leaves the
# lowest limb at exactly -LimbDip); this keeps float noise from failing them.
EPS = 1e-6


class Report:
    def __init__(self):
        self.fails = []
        self.samples = 0
        self.numbers = {}
        self.notes = []

    def fail(self, key, rig, label, check, detail):
        self.fails.append((key, rig.name, label, check, detail))

    def keep(self, name, value):
        self.numbers[name] = value

    def worst(self, name, value, larger=True):
        old = self.numbers.get(name)
        if old is None or (value > old if larger else value < old):
            self.numbers[name] = value


CHECK_NAMES = {1: "parse", 2: "floor pose", 3: "standing pose", 4: "ledge", 5: "limb through torso",
               6: "joint limits", 7: "special", 9: "transition", 10: "wall fold", 0: "solver"}


def check_floor(rep, sc, label, world, extra, lifted):
    """Check 2: torso and head resting on the floor, limbs within the dip."""
    rig, fy = sc.rig, sc.floor_y
    low_t = min(lo_y(world[n], rig.sizes[n]) for n in rig.torso_parts) - fy
    if low_t < 0.02 - extra - EPS or (not lifted and low_t > 0.06 + extra + EPS):
        rep.fail(sc.key, rig, label, 2, "torso/head lowest corner %.3f above the floor (want 0.02-0.06%s)"
                 % (low_t, " +-%.2f" % extra if extra else ""))
    for n in rig.limbs:
        low = lo_y(world[n], rig.sizes[n]) - fy
        if low < -rig.dip - extra - EPS:
            rep.fail(sc.key, rig, label, 2, "%s %.3f below the floor (limit %.2f)" % (n, -low, rig.dip + extra))
    chest = lo_y(world[rig.chest_part], rig.sizes[rig.chest_part]) - fy
    if not lifted and chest > 0.6 + extra:
        rep.fail(sc.key, rig, label, 2, "chest floats %.3f above the floor (limit %.2f)" % (chest, 0.6 + extra))
    return low_t


def check_standing(rep, sc, label, world, extra):
    """Check 3: nothing below the limb dip."""
    rig = sc.rig
    for n in rig.limb_parts:
        low = lo_y(world[n], rig.sizes[n]) - sc.floor_y
        if low < -rig.dip - extra - EPS:
            rep.fail(sc.key, rig, label, 3, "%s %.3f below the floor (limit %.2f)" % (n, -low, rig.dip + extra))


def limb_hits(rig, world, shrink):
    """Check 5: nine points down each limb's axis, none inside a torso part
    shrunk by `shrink`; a limb is never tested against its own parent near the
    joint it hangs from (an R15 thigh's top is inside the pelvis at rest)."""
    hits = []
    for name in rig.limbs:
        cf = world[name]
        sy = rig.sizes[name][1]
        j = rig.by_child[name]
        pivot = pt(world[j.parent], j.c0.p)
        for k in range(9):
            tt = -0.45 + 0.9 * k / 8
            p = pt(cf, (0.0, tt * sy, 0.0))
            for torso in rig.torsos:
                if torso == j.parent and length(sub(p, pivot)) < 0.55 * sy + 0.3:
                    continue
                if inside(p, world[torso], rig.sizes[torso], shrink):
                    hits.append("%s in %s at %+.2f of its length" % (name, torso, tt))
    return hits


def check_limbs(rep, sc, label, world, extra):
    hits = limb_hits(sc.rig, world, 0.12 + extra)
    if hits:
        rep.fail(sc.key, sc.rig, label, 5, "; ".join(hits[:3]) + (" (+%d more)" % (len(hits) - 3)
                                                                  if len(hits) > 3 else ""))


def check_limits(rep, sc, label, pose, extras):
    """Check 6: elbows and knees 0-150, neck pitch +-70 and yaw +-80, waist +-45
    on every axis, shoulder |z| <= 120, on the pose's values. An arm the ledge IK
    drives has no shoulder values to read, only the IK's own elbow bend (R15)."""
    rig = sc.rig
    bends = {f: pose[f] for f in BEND_FIELDS}
    shoulders = {s: pose["shoulder" + s][2] for s in "RL"}
    overrides = extras.get("overrides") or {}
    for side in "RL":
        if ("arm" + side) in overrides:
            shoulders.pop(side)
            bends["elbow" + side] = extras["phi"][side] if rig.kind == "R15" else pose["elbow" + side]
    for f, v in bends.items():
        if v < -1e-9 or v > 150:
            rep.fail(sc.key, rig, label, 6, "%s %.1f outside 0-150" % (f, v))
    if abs(pose["neck"][0]) > 70:
        rep.fail(sc.key, rig, label, 6, "neck pitch %.1f outside +-70" % pose["neck"][0])
    if abs(pose["neck"][1]) > 80:
        rep.fail(sc.key, rig, label, 6, "neck yaw %.1f outside +-80" % pose["neck"][1])
    for i, axis in enumerate("xyz"):
        if abs(pose["waist"][i]) > 45:
            rep.fail(sc.key, rig, label, 6, "waist %s %.1f outside +-45" % (axis, pose["waist"][i]))
    for side, z in shoulders.items():
        if abs(z) > 120:
            rep.fail(sc.key, rig, label, 6, "shoulder%s z %.1f outside +-120" % (side, z))


def forearm_angles(rig, world, F):
    """The pistol forearm's pitch and yaw in the pose frame (0, 0 is level and
    straight ahead of the body)."""
    arm = rig.names["lower"]["R"]
    d = vrot(world[arm], (0.0, -1.0, 0.0))
    dl = vrot(inv(F), d)
    return math.degrees(math.asin(clamp(dl[1], -1, 1))), math.degrees(math.atan2(-dl[0], -dl[2]))


def check_special(rep, sc, label, pose, world, extra, st):
    """Check 7: each pose against its partner, placed by the server's formula."""
    rig, key = sc.rig, sc.key
    if key == "HunterPin":
        h = sc.partner
        chest_top = hi_y(world[rig.chest_part], rig.sizes[rig.chest_part])
        torso_low = lo_y(h.world["Torso"], h.rig.sizes["Torso"])
        lowest = min(lo_y(cf, h.rig.sizes[n]) for n, cf in h.world.items() if n != ROOT_PART) - sc.floor_y
        gap = torso_low - chest_top
        rep.worst("HunterPin %s Hunter gap" % rig.name, gap)
        rep.worst("HunterPin %s Hunter lowest" % rig.name, lowest, larger=False)
        if not (0.05 - extra <= gap <= 0.45 + extra):
            rep.fail(key, rig, label, 7, "Hunter torso %.3f above the victim's chest (want 0.05-0.45)" % gap)
        if lowest < 0.05 - extra:
            rep.fail(key, rig, label, 7, "Hunter's lowest point %.3f above the floor (want >= 0.05)" % lowest)
    elif key in ("SmokerDrag", "SmokerHold"):
        d = length(sub(world[rig.chest_part].p, sc.hrp.p))
        rep.worst("%s %s chest to root" % (key, rig.name), d)
        if d > 0.9 + extra:
            rep.fail(key, rig, label, 7, "chest centre %.3f from the root, where the tongue ends (limit 0.9)" % d)
    elif key == "JockeyRide":
        d = length(sub(world["Head"].p, sc.partner.root.p))
        rep.worst("JockeyRide %s head to rider" % rig.name, d)
        if d > 1.8 + extra:
            rep.fail(key, rig, label, 7, "head %.3f from the rider's root (limit 1.8)" % d)
    elif key == "ChargerCarry":
        c = sc.partner
        chest = c.world["UpperTorso"]
        hc = hip_centre(rig, world)
        ahead = -local_of(hc, chest)[2] - c.rig.sizes["UpperTorso"][2] / 2
        depth = max(depth_in(hc, c.world[n], c.rig.sizes[n]) for n in ("UpperTorso", "LowerTorso"))
        rep.worst("ChargerCarry %s hips ahead of the Charger's chest" % rig.name, ahead)
        if ahead > 1.0 + extra:
            rep.fail(key, rig, label, 7, "hip centre %.3f in front of the Charger's chest (limit 1.0)" % ahead)
        if depth > 0.1 + extra:
            rep.fail(key, rig, label, 7, "hip centre %.3f inside the Charger's torso (limit 0.1)" % depth)
    elif key == "ChargerPummel":
        c = sc.partner
        cp = c.root.p
        for side in "RL":
            end = end_of(rig, world, rig.foot[side])
            d = math.hypot(end[0] - cp[0], end[2] - cp[2])
            rep.worst("ChargerPummel %s foot to Charger" % rig.name, d)
            if d > 2.0 + extra:
                rep.fail(key, rig, label, 7, "%s foot end %.3f from the Charger's root, flat (limit 2.0)"
                         % (side, d))
            for p in (end, world[rig.foot[side]].p):
                for n in ("UpperTorso", "LowerTorso"):
                    if inside(p, c.world[n], c.rig.sizes[n]):
                        rep.fail(key, rig, label, 7, "%s foot inside the Charger's %s" % (side, n))
    elif key == "Downed" and not (st.get("reload") or st.get("revive") or "weak_t" in st):
        end = end_of(rig, world, rig.hand["R"])
        eye = (sc.hrp.p[0], sc.floor_y + 1.9, sc.hrp.p[2])
        d = length(sub(end, eye))
        rep.worst("Downed %s pistol hand to the tracer origin" % rig.name, d)
        if d > 1.6 + extra:
            rep.fail(key, rig, label, 7, "pistol-hand end %.3f from the tracer origin (root XZ, floor + 1.9; "
                                         "limit 1.6)" % d)
        pitch, yaw = forearm_angles(rig, world, sc.F)
        want_pitch, want_yaw = 0.0, 0.0
        if "aim" in st:
            want_pitch = clamp(st["aim"][0], DOWNED["AimPitchMin"], DOWNED["AimPitchMax"])
            want_yaw = clamp(st["aim"][1], -DOWNED["AimYaw"], DOWNED["AimYaw"])
        rep.worst("Downed %s forearm off the aim" % rig.name, max(abs(pitch - want_pitch), abs(yaw - want_yaw)))
        if abs(pitch - want_pitch) > 15 or abs(yaw - want_yaw) > 15:
            rep.fail(key, rig, label, 7, "forearm pitch %+.1f, yaw %+.1f against the aim's %+.0f, %+.0f "
                                         "(limit 15)" % (pitch, yaw, want_pitch, want_yaw))


def wall_depth(world, rig, F, boxes, below=0.02):
    """How far the deepest body corner below the lip is past the wall's face
    (along F's -Z, into the wall), within the wall's width and height."""
    worst, who = 0.0, None
    iF = inv(F)
    for n, cf in world.items():
        if n == ROOT_PART:
            continue
        for c in corners(cf, rig.sizes[n]):
            lc = pt(iF, c)
            if lc[1] >= -below or lc[2] >= 0:
                continue
            if not any(_within_footprint(c, b) for b in boxes):
                continue
            if -lc[2] > worst:
                worst, who = -lc[2], n
    return worst, who


def _within_footprint(point, box):
    loc = local_of(point, box.cf)
    return abs(loc[0]) <= box.size[0] / 2 and abs(loc[1]) <= box.size[1] / 2


def check_ledge(rep, sc, label, world, extras, extra):
    """Check 4: hands on their targets, nothing in the wall below the lip, the
    head no higher than the rig's limit for this grip."""
    rig, fit = sc.rig, sc.ledge
    iF = inv(sc.F)
    miss = 0.0
    for side, (_, W) in extras["targets"].items():
        end = pt(iF, end_of(rig, world, rig.hand[side]))
        d = length(sub(end, W))
        miss = max(miss, d)
        if d > 0.05 + extra:
            rep.fail(sc.key, rig, label, 4, "%s hand end %.3f from its target (limit 0.05)" % (side, d))
    rep.worst("ledge %s hand miss%s" % (rig.name, "" if extra == 0 else " (motion)"), miss)
    if not fit.free:
        depth, who = wall_depth(world, rig, sc.F, sc.boxes)
        rep.worst("ledge %s wall penetration" % rig.name, depth)
        if depth > 0.06 + extra:
            rep.fail(sc.key, rig, label, 4, "%s %.3f into the wall below the lip (limit 0.06)" % (who, depth))
    top = hi_y(world["Head"], rig.sizes["Head"]) - fit.lip
    if sc.progress > 0:
        limit, what = 0.8, "pulled up"
    elif sc.late:
        limit, what = (0.15 if rig.kind == "R15" else 0.65), "late grip"
    else:
        limit, what = (0.0 if rig.kind == "R15" else 0.35), "hanging"
    if extra == 0:
        rep.keep("ledge %s %s%s head top" % (rig.name, sc.label, ""), top)
    if top > limit + extra:
        rep.fail(sc.key, rig, label, 4, "head top %+.3f against the lip (%s limit %+.2f)" % (top, what, limit))


def run_sample(rep, sc, label, t, st, extra):
    pose, T, world, extras = sample(sc, t, st)
    rep.samples += 1
    lifted = False
    if sc.key == "ChargerPummel":
        c = st["slam"] if "slam" in st else (slam_cycle(t) if t is not None else None)
        lifted = c is not None and c < CHARGER_CFG["SlamImpactAt"]
    if sc.anchor == "floor":
        check_floor(rep, sc, label, world, extra, lifted)
    elif sc.anchor == "root":
        check_standing(rep, sc, label, world, extra)
    elif sc.anchor == "ledge":
        check_ledge(rep, sc, label, world, extras, extra)
    check_limbs(rep, sc, label, world, extra)
    check_limits(rep, sc, label, pose, extras)
    check_special(rep, sc, label, pose, world, extra, st)
    return pose, world, extras


MOTION_TIMES = [k * 0.1 for k in range(24)]


def sub_samples(sc):
    """The sub-state samples (check 8): the spec's list, plus black-and-white
    breathing, the writhe and each pose's hit jolt."""
    key, out = sc.key, []
    if key == "Downed":
        for pitch in (DOWNED["AimPitchMin"], 0.0, DOWNED["AimPitchMax"]):
            out.append(("aim %+.0f with peak recoil" % pitch, 0.0, {"aim": (pitch, 0.0), "recoil": 1.0}))
        out.append(("reload", None, {"reload": 1.0}))
        out.append(("revive p=1", None, {"revive": 1.0}))
        for b in (-DOWNED["RescuerYaw"], DOWNED["RescuerYaw"]):
            out.append(("revive p=1, rescuer at %+.0f" % b, None, {"revive": 1.0, "rescuer": b}))
        out.append(("weakening T=%.0f" % DOWNED["WeakTo"], None, {"weak_t": DOWNED["WeakTo"]}))
        out += [("black and white t=%.1f" % t, t, {"bw": True}) for t in MOTION_TIMES]
        out.append(("writhe at its peak", None, {"writhe": 1.0}))
    if key == "ChargerPummel":
        out.append(("slam at peak lift", None, {"slam": CHARGER_CFG["SlamLiftEnd"]}))
    if key == "JockeyRide" and sc.rig.kind == "R15":
        lm = JOCKEY_CFG["LeanMax"]
        for lx in (-lm, 0.0, lm):
            for lz in (-lm, 0.0, lm):
                if lx or lz:
                    out += [("lean %+.0f/%+.0f t=%.1f" % (lx, lz, t), t, {"lean": (lx, lz)}) for t in MOTION_TIMES]
    return out


def check_scene(rep, sc, prefix=""):
    run_sample(rep, sc, prefix + "rest", None, {}, 0.0)
    for t in MOTION_TIMES:
        run_sample(rep, sc, prefix + "t=%.1f" % t, t, {}, ENVELOPE)
    for label, t, st in sub_samples(sc):
        run_sample(rep, sc, prefix + label, t, st, ENVELOPE)


def ledge_variants():
    return [("gap 0.4", "Ledge", dict(gap=0.4)), ("gap 1.2", "Ledge", dict(gap=1.2)),
            ("gap 2.5", "Ledge", dict(gap=2.5)), ("gap 4.0", "Ledge", dict(gap=4.0)),
            ("free hang", "Ledge", dict(free=True)), ("late grip", "LedgeLate", dict(gap=1.2)),
            ("pulled up p=0.5", "Ledge", dict(gap=1.2, progress=0.5)),
            ("pulled up p=1", "Ledge", dict(gap=1.2, progress=1.0))]


def ledge_info(rep, sc):
    """Not gating (spec C1 lists no limit for them): how far the hands miss
    while scrabbling and trembling in the final seconds."""
    worst = 0.0
    for side in sc.ledge.sides:
        for shift in (-1.0, 1.0):
            _, _, world, extras = sample(sc, None, {"scrabble": side, "shift": shift})
            S, W = extras["targets"][side]
            end = pt(inv(sc.F), end_of(sc.rig, world, sc.rig.hand[side]))
            worst = max(worst, length(sub(end, W)))
    rep.worst("ledge %s scrabble hand miss" % sc.rig.name, worst)
    worst = 0.0
    for sign in (-1.0, 1.0):
        for t in MOTION_TIMES:
            _, _, world, extras = sample(sc, t, {"final": sign})
            for side, (S, W) in extras["targets"].items():
                end = pt(inv(sc.F), end_of(sc.rig, world, sc.rig.hand[side]))
                worst = max(worst, length(sub(end, W)))
    rep.worst("ledge %s final-seconds hand miss" % sc.rig.name, worst)


def jolt_info(rep, sc):
    """Not gating (spec C1's sub-state list leaves the hit jolts out): what a
    jolt at its peak does to the floor contact and, pinned, to the Hunter's
    clearance over the chest."""
    _, _, world, _ = sample(sc, None, {"jolt": True})
    rig = sc.rig
    if sc.anchor == "floor":
        low_t = min(lo_y(world[n], rig.sizes[n]) for n in rig.torso_parts) - sc.floor_y
        rep.keep("%s %s jolt peak torso/head lowest corner" % (sc.key, rig.name), low_t)
    if sc.key == "HunterPin":
        chest_top = hi_y(world[rig.chest_part], rig.sizes[rig.chest_part])
        h = sc.partner
        rep.keep("HunterPin %s jolt peak Hunter gap" % rig.name,
                 lo_y(h.world["Torso"], h.rig.sizes["Torso"]) - chest_top)


# ── transitions (B4, check 9) ───────────────────────────────────────────────

EASES = {
    "smoothstep": smoothstep,
    "inQuad": lambda w: w * w,
    "outCubic": lambda w: 1 - (1 - w) ** 3,
}


def transition_rows():
    """Spec B4, every row with a duration, as (label, from, to, duration, via,
    via_at, ease, ease_after_via, settle). "upright" and "released" are the
    Animator's own pose; `from` may be a (pose, "at new root") pair."""
    B = BLEND
    rows = [("upright -> Downed", "upright", "Downed", B["ToDowned"], B["ToDownedVia"], B["ToDownedViaAt"],
             "smoothstep", "inQuad", True)]
    rows += [("%s -> Downed" % k, k, "Downed", B["PoseToDowned"], None, 0, "smoothstep", None, True) for k in PIN_KEYS]
    rows += [("%s -> Downed" % k, k, "Downed", B["LedgeToDowned"], None, 0, "smoothstep", None, True)
             for k in ("Ledge", "LedgeLate")]
    rows += [("%s -> released" % k, k, "released", B["GetUp"], B["GetUpVia"], B["GetUpViaAt"], "smoothstep",
              "outCubic", False) for k in ("Downed", "HunterPin", "ChargerPummel")]
    rows += [("%s -> pulled up" % k, B["LedgeUpFrom"], "released", B["LedgeUp"], None, 0, "outCubic", None, False)
             for k in ("Ledge", "LedgeLate")]
    rows.append(("upright -> Ledge", "upright", "Ledge", B["ToLedge"], None, 0, "smoothstep", None, False))
    rows.append(("Ledge -> LedgeLate", "Ledge", "LedgeLate", B["Retarget"], None, 0, "smoothstep", None, False))
    rows.append(("LedgeLate -> Ledge", "LedgeLate", "Ledge", B["Retarget"], None, 0, "smoothstep", None, False))
    rows.append(("upright -> HunterPin", "upright", "HunterPin", B["ToHunter"], None, 0, "inQuad", None, True))
    rows.append(("upright -> HunterFend", "upright", "HunterFend", B["ToHunter"], None, 0, "inQuad", None, False))
    for k in ("SmokerDrag", "SmokerHold"):
        rows.append(("upright -> %s" % k, "upright", k, B["ToSmoker"], None, 0, "smoothstep", None, False))
    rows.append(("SmokerDrag -> SmokerHold", "SmokerDrag", "SmokerHold", B["SmokerSwap"], None, 0, "smoothstep",
                 None, False))
    rows.append(("SmokerHold -> SmokerDrag", "SmokerHold", "SmokerDrag", B["SmokerSwap"], None, 0, "smoothstep",
                 None, False))
    rows.append(("upright -> ChargerCarry", "upright", "ChargerCarry", B["ToCarry"], None, 0, "inQuad", None, False))
    rows.append(("ChargerCarry -> ChargerPummel", "ChargerCarry", "ChargerPummel", B["CarryToPummel"], None, 0,
                 "inQuad", None, True))
    for k in ("JockeyRide", "Struggle"):
        rows.append(("upright -> %s" % k, "upright", k, B["ToUpper"], None, 0, "smoothstep", None, False))
    rows += [("%s -> released" % k, k, "released", B["UprightRelease"], None, 0, "outCubic", None, False)
             for k in ("HunterFend", "SmokerDrag", "SmokerHold", "ChargerCarry", "JockeyRide", "Struggle")]
    rows += [("%s -> Corpse" % k, k, "Corpse", B["ToCorpse"], None, 0, "smoothstep", None, True)
             for k in ("Downed", "DownedRevive", "Ledge", "LedgeLate") + PIN_KEYS]
    rows.append(("upright -> Corpse", "upright", "Corpse", B["CorpseFromUpright"], B["ToDownedVia"],
                 B["ToDownedViaAt"], "smoothstep", "inQuad", True))
    # "Anything else": the unknown-pin Struggle resolving to a known kind.
    rows += [("Struggle -> %s" % k, "Struggle", k, B["Retarget"], None, 0, "smoothstep", None, k == "HunterPin")
             for k in PIN_KEYS if k != "Struggle"]
    return rows


class Transitioner:
    """The blend of A7 for the previz: per joint, from:Lerp(target, ease)
    (via a keyframe when the row has one), joints entering or leaving a mask
    blending from or to the Animator's pose (the identity here)."""

    def __init__(self, rig):
        self.rig = rig
        self.scenes = {}

    def scene(self, key):
        if key not in self.scenes:
            self.scenes[key] = Scene(self.rig, key)
        return self.scenes[key]

    def written(self, key):
        """The Transforms a settled pose writes, relative to its own root."""
        if key in ("upright", "released"):
            return {}
        return sample(self.scene(key), None, {})[1]



def blend_value(frm, via, to, w, via_at, ease, ease_b, joint):
    a = frm.get(joint, IDENTITY)
    b = to.get(joint, IDENTITY)
    if via is not None:
        v = via.get(joint, IDENTITY)
        if w < via_at:
            return lerp_cf(a, v, EASES[ease](w / via_at))
        return lerp_cf(v, b, EASES[ease_b]((w - via_at) / (1 - via_at)))
    return lerp_cf(a, b, EASES[ease](w))


def transition_frames(tr, row, fractions):
    """The bodies a row passes through: (fraction, world frames, floor y)."""
    label, frm, to, dur, via_key, via_at, ease, ease_b, settles = row
    rig = tr.rig
    standing = at(0.0, rig.stand, 0.0)
    if to in ("upright", "released"):
        hrp, F_floor = standing, floor_frame(standing, 0.0, 0.0)
        to_sc = None
    else:
        to_sc = tr.scene(to)
        hrp, F_floor = to_sc.hrp, to_sc.F
        if to_sc.anchor in ("ledge", "carry"):
            F_floor = floor_frame(hrp, 0.0, yaw_of(hrp))
    from_T = tr.written(frm)
    via_T = None
    if via_key:
        vsc = Scene(rig, via_key)
        vpose = copy_pose(vsc.pose)
        vF = F_floor
        vpose["pelvis"][1] = floor_fit(rig, vpose, vF, hrp, 0.0, True)
        via_T = solve(rig, vpose, vF, hrp)
    frames = []
    joints = [j.child for j in rig.order]
    for frac in fractions:
        tsec = frac * dur
        if to_sc is None:
            to_T = {}
        elif settles:
            to_T = sample(to_sc, None, {"settle": settle(tsec)})[1]
        else:
            to_T = sample(to_sc, None, {})[1]
        out = {j: blend_value(from_T, via_T, to_T, frac, via_at, ease, ease_b, j) for j in joints}
        world = fk(rig, out, hrp)
        if PROPOSED:
            low = min(lo_y(world[n], rig.sizes[n]) for n in rig.limb_parts)
            lift = (0.0 - rig.dip) - low
            if lift > 0:
                # Lift the root joint's written Transform, so the whole body rises.
                j = rig.root_joint
                up = mul(mul(inv(mul(hrp, j.c0)), at(0.0, lift, 0.0)), mul(hrp, j.c0))
                out[j.child] = mul(up, out[j.child])
                world = fk(rig, out, hrp)
        frames.append((frac, world, 0.0))
    return frames


def check_transitions(rep, rig):
    tr = Transitioner(rig)
    worst = 0.0
    for row in transition_rows():
        fractions = [k / 6 for k in range(1, 7)]
        if row[4]:
            fractions = sorted(set(fractions + [row[5]]))
        for frac, world, fy in transition_frames(tr, row, fractions):
            rep.samples += 1
            low = min(lo_y(cf, rig.sizes[n]) for n, cf in world.items() if n != ROOT_PART) - fy
            worst = min(worst, low)
            limit = 0.35 if rig.kind == "R15" else 0.45
            if low < -limit - EPS:
                rep.fail(row[0], rig, "w=%.2f" % frac, 9, "%.3f below the floor (limit %.2f)" % (-low, limit))
    rep.worst("transitions %s deepest below the floor" % rig.name, -worst)


# ── the wall fold, synthetic (check 10) ─────────────────────────────────────


def check_wall_fold(rep, rig):
    sc = Scene(rig, "Downed")
    s = rig.s
    pel = sc.pose["pelvis"]
    hip = pt(sc.F, (pel[0] * s, pel[1] * s, pel[2] * s))
    ahead = unit((-sc.F.R[0][2], 0.0, -sc.F.R[2][2]))
    for side, sign in (("in front", 1.0), ("behind", -1.0)):
        for dist in (1.0, 1.6):
            n = scale(ahead, sign)
            centre = add((hip[0], 4.0, hip[2]), scale(n, dist + 1.0))
            wall = Box(look_at(centre, add(centre, n)), (12.0, 8.0, 2.0))
            pose, f, f2 = wall_fold(rig, sc.pose, sc.F, sc.floor_y, [wall])
            T = solve(rig, pose, sc.F, sc.hrp)
            world = fk(rig, T, sc.hrp)
            rep.samples += 1
            parts = list(rig.torso_parts) + [rig.foot["R"], rig.foot["L"]]
            worst, who = 0.0, None
            for name in parts:
                pts_ = corners(world[name], rig.sizes[name])
                if name in (rig.foot["R"], rig.foot["L"]) and rig.kind == "R6":
                    pts_ = [pt(world[name], (x, -rig.sizes[name][1] / 2, z)) for x in (-0.5, 0.5) for z in (-0.5, 0.5)]
                for c in pts_:
                    d = dot(sub(c, add(hip, scale(n, dist))), n)
                    if d > worst:
                        worst, who = d, name
            label = "wall %s at %.1f" % (side, dist)
            rep.worst("wall fold %s deepest" % rig.name, worst)
            rep.keep("wall fold %s %s folds" % (rig.name, label), (f, f2, pose["kneeR"], pose["trunk"][0]))
            if worst > 0.15:
                rep.fail("Downed", rig, label, 10, "%s %.3f inside the wall after the fold (limit 0.15; feet fold "
                                                   "%.2f, trunk %.2f)" % (who, worst, f, f2))


# ── the solver's own promises (A4 "Behaviour") ──────────────────────────────


def check_solver(rep, rigs):
    """A4: at rest every Transform is the identity on a standard rig, and R6's
    quarter-turned bases and R15's square ones give the same pose. A failure
    here is a bug in this port, not in the config."""
    for x, y, z in ((10, 20, 30), (-62, 18, 7), (150, -40, 95)):
        a, b = angles(x, y, z), ang(x, y, z)
        if max(abs(a.R[i][j] - b.R[i][j]) for i in range(3) for j in range(3)) > 1e-12:
            rep.fail("solver", rigs[0], "angles", 0, "angles() disagrees with modelkit.ang")
    for rig in rigs:
        if rig.name not in ("BlockR6", "BlockR15"):
            continue
        hrp = at(0.0, rig.stand, 0.0)
        pose = compile_pose({}, rig.kind)
        T = solve(rig, pose, floor_frame(hrp, 0.0, 0.0), hrp)
        for n, cf in T.items():
            err = max([abs(cf.R[i][j] - (1.0 if i == j else 0.0)) for i in range(3) for j in range(3)]
                      + [abs(v) for v in cf.p])
            if err > 1e-9:
                rep.fail("solver", rig, "rest", 0, "%s Transform is not the identity at rest (%.2g off)" % (n, err))
    by_kind = {r.kind: r for r in rigs if r.name in ("BlockR6", "BlockR15")}
    if len(by_kind) == 2:
        for key, raw in POSES.items():
            worlds = {}
            for kind, rig in by_kind.items():
                pose = compile_pose(raw, "R15")
                for f in BEND_FIELDS:
                    pose[f] = 0.0
                hrp = at(0.0, rig.stand, 0.0)
                worlds[kind] = fk(rig, solve(rig, pose, floor_frame(hrp, 0.0, 0.0), hrp), hrp)
            for r6, r15 in (("Torso", "UpperTorso"), ("Head", "Head"), ("Right Arm", "RightUpperArm"),
                            ("Left Arm", "LeftUpperArm"), ("Right Leg", "RightUpperLeg"), ("Left Leg", "LeftUpperLeg")):
                a, b = worlds["R6"][r6].R, worlds["R15"][r15].R
                if max(abs(a[i][j] - b[i][j]) for i in range(3) for j in range(3)) > 1e-9:
                    rep.fail(key, by_kind["R6"], "R6 against R15", 0,
                             "%s and %s turn differently: the R6 bases are not handled" % (r6, r15))


# ── running the checks ──────────────────────────────────────────────────────


def check_all(rigs, rep=None):
    rep = rep or Report()
    check_solver(rep, rigs)
    for rig in rigs:
        for key, raw in POSES.items():
            if raw["anchor"] == "ledge":
                continue
            sc = Scene(rig, key)
            check_scene(rep, sc)
            if key == "Downed":
                _downed_numbers(rep, sc)
            if key in JOLT:
                jolt_info(rep, sc)
            if key == "ChargerCarry":
                world = sample(sc, None, {})[2]
                rep.keep("ChargerCarry %s lowest point (feet off the ground)" % rig.name,
                         min(lo_y(cf, rig.sizes[n]) for n, cf in world.items() if n != ROOT_PART) - sc.floor_y)
            if key in ("HunterPin", "ChargerPummel", "Corpse", "DownedRevive"):
                rep.keep("%s %s fitted pelvis.y" % (key, rig.name), sc.pose["pelvis"][1])
            if raw["anchor"] == "root":
                world = sample(sc, None, {})[2]
                low = min(lo_y(cf, rig.sizes[n]) for n, cf in world.items() if n != ROOT_PART)
                rep.keep("%s %s lowest point" % (key, rig.name), low - sc.floor_y)
        for label, key, kw in ledge_variants():
            sc = Scene(rig, key, **kw)
            sc.label = label
            check_scene(rep, sc, label + " ")
            if label == "gap 1.2":
                ledge_info(rep, sc)
                # The hips against where they sit when this root stands on a floor.
                standing_hips = sc.hrp.p[1] - rig.stand + 2.0 * rig.s
                rep.keep("ledge %s hips above standing" % rig.name, pt(sc.F, sc.ledge.H)[1] - standing_hips)
        check_transitions(rep, rig)
        check_wall_fold(rep, rig)
    return rep


def _downed_numbers(rep, sc):
    rig = sc.rig
    world = sample(sc, None, {})[2]
    head = world["Head"].p
    rep.keep("Downed %s fitted pelvis.y" % rig.name, sc.pose["pelvis"][1])
    rep.keep("Downed %s head up, behind" % rig.name, (head[1] - sc.floor_y, head[2] - sc.hrp.p[2]))
    end = end_of(rig, world, rig.hand["R"])
    rep.keep("Downed %s pistol hand to tracer origin (rest)" % rig.name,
             length(sub(end, (sc.hrp.p[0], sc.floor_y + 1.9, sc.hrp.p[2]))))


def print_fails(fails, limit=3):
    groups = {}
    for f in fails:
        groups.setdefault((f[0], f[1], f[3]), []).append(f)
    for (key, rig, check), items in groups.items():
        for key_, rig_, label, check_, detail in items[:limit]:
            print("FAIL %s %s [%s] check %d (%s): %s" % (key_, rig_, label, check_, CHECK_NAMES.get(check_, "?"),
                                                          detail))
        if len(items) > limit:
            print("     ... and %d more %s %s check %d failure(s)" % (len(items) - limit, key, rig, check))


def print_numbers(rep):
    for name in sorted(rep.numbers):
        v = rep.numbers[name]
        if isinstance(v, tuple):
            text = ", ".join("%.3f" % x for x in v)
        else:
            text = "%.3f" % v
        print("  %-60s %s" % (name, text))


def summary(rep, rigs, seconds):
    n = rep.numbers
    rig_names = [r.name for r in rigs]

    def g(name, fmt="%.2f"):
        v = n.get(name)
        return "?" if v is None else fmt % v

    if rig_names == ["BlockR6", "BlockR15"]:
        bits = ["Downed pelvis %s/%s" % (g("Downed BlockR6 fitted pelvis.y"), g("Downed BlockR15 fitted pelvis.y")),
                "HunterPin gap %s" % g("HunterPin BlockR15 Hunter gap"),
                "ledge head top %s/%s" % (g("ledge BlockR6 gap 1.2 head top", "%+.2f"),
                                          g("ledge BlockR15 gap 1.2 head top", "%+.2f")),
                "Jockey head %s" % g("JockeyRide BlockR15 head to rider")]
        rigs_text = "block R6 and R15 (R15 knee and ankle rows approximate)"
    else:
        bits = []
        rigs_text = ", ".join(rig_names)
    return ("pose previz: %d poses on %s, %d samples, checks 1-10 hold%s%s in %.1f s"
            % (len(POSES), rigs_text, rep.samples, (" (" + ", ".join(bits) + ")") if bits else "",
               " WITH THE PROPOSED RULE CHANGES (--proposed)" if PROPOSED else "", seconds))


# ── golden lines (spec C2) ──────────────────────────────────────────────────


def golden_points(rig, key):
    """PoseSelfTest's procedure: compile, F at (root X, floorY, root Z) with
    yaw 0, floorFit (floor) or the raise-only clamp (root), solve, fk; points
    relative to (root X, floorY, root Z). pelvis is the hip centre."""
    raw = POSES[key]
    pose = compile_pose(raw, rig.kind)
    hrp = at(0.0, rig.stand, 0.0)
    floor_y = hrp.p[1] - rig.stand
    F = at(hrp.p[0], floor_y, hrp.p[2])
    pose["pelvis"][1] = floor_fit(rig, pose, F, hrp, floor_y, raw["anchor"] == "root")
    T = masked(rig, solve(rig, pose, F, hrp), raw["mask"])
    world = fk(rig, T, hrp)
    base = (hrp.p[0], floor_y, hrp.p[2])
    return {
        "pelvis": sub(hip_centre(rig, world), base),
        "chest": sub(world[rig.chest_part].p, base),
        "head": sub(world["Head"].p, base),
        "handR": sub(end_of(rig, world, rig.hand["R"]), base),
        "footR": sub(end_of(rig, world, rig.foot["R"]), base),
    }


GOLDEN_POINTS = ("pelvis", "chest", "head", "handR", "footR")


def golden_keys():
    return sorted(k for k, raw in POSES.items() if raw["anchor"] in ("floor", "root"))


def golden_line(rig, key):
    pts_ = golden_points(rig, key)
    return "POSE_GOLDEN %s %s %s" % (key, rig.name, " ".join(
        "%s=(%.3f,%.3f,%.3f)" % ((name,) + tuple(pts_[name])) for name in GOLDEN_POINTS))


GOLDEN_RE = re.compile(r"POSE_GOLDEN (\w+) (\S+) (.*)")
POINT_RE = re.compile(r"(\w+)=\((-?[\d.]+),(-?[\d.]+),(-?[\d.]+)\)")


def compare(path):
    with open(path, encoding="utf-8", errors="replace") as fh:
        text = fh.read()
    try:
        specs = parse_rig_lines(text)
    except RigError as e:
        print("compare: %s" % e)
        return 1
    goldens = {}
    for line in text.splitlines():
        m = GOLDEN_RE.search(line)
        if m:
            goldens[(m.group(1), m.group(2))] = {p: tuple(float(v) for v in xyz)
                                                 for p, *xyz in POINT_RE.findall(m.group(3))}
    print("compare: %d POSE_RIG and %d POSE_GOLDEN line(s) in %s" % (len(specs), len(goldens), path))
    if not specs:
        print("compare: no POSE_RIG lines: paste the whole PoseSelfTest output")
        return 1
    rigs, bad = {}, 0
    for name, spec in specs.items():
        try:
            rig = Rig(spec)
        except (RigError, KeyError, ValueError, TypeError) as e:
            print("  %s: cannot rebuild (%s)" % (name, e))
            bad += 1
            continue
        rigs[name] = rig
        stand = spec.get("standHeight")
        note = "" if stand is None else " (Luau %.3f%s)" % (stand, "" if abs(stand - rig.stand) < 1e-3 else
                                                            " DIFFERENT")
        if stand is not None and abs(stand - rig.stand) >= 1e-3:
            bad += 1
        print("  %-24s %s %s, %d joints, standHeight %.3f%s" % (name, rig.kind, rig.joint_type, len(rig.order),
                                                                 rig.stand, note))
    off = 0
    for (key, rig_name), got in sorted(goldens.items()):
        rig = rigs.get(rig_name)
        if rig is None:
            print("  %s %s: no POSE_RIG line for that rig" % (key, rig_name))
            bad += 1
            continue
        if key not in POSES:
            print("  %s %s: no such pose in SurvivorPoseConfig" % (key, rig_name))
            bad += 1
            continue
        want = golden_points(rig, key)
        for point in GOLDEN_POINTS:
            if point not in got:
                print("  %s %s: %s missing from the golden line" % (key, rig_name, point))
                bad += 1
                continue
            for i, axis in enumerate("xyz"):
                d = abs(got[point][i] - want[point][i])
                if d > 0.05:
                    off += 1
                    print("  %s %s %s.%s: Luau %.3f, here %.3f (%.3f off)" % (key, rig_name, point, axis,
                                                                              got[point][i], want[point][i], d))
    for name, rig in rigs.items():
        for key in golden_keys():
            if (key, name) not in goldens:
                print("  %s %s: no POSE_GOLDEN line (the self-test errored on it, or the pose is new)" % (key, name))
                bad += 1
    print("compare: %d value(s) more than 0.05 studs off, %d other problem(s)" % (off, bad))
    if rigs:
        print("geometry checks on the Studio rigs (report only):")
        make_partners()
        rep = check_all(list(rigs.values()))
        if rep.fails:
            print_fails(rep.fails)
        else:
            print("  every check holds on %s" % ", ".join(rigs))
    return 1 if (off or bad) else 0


# ── render ──────────────────────────────────────────────────────────────────

SKIN, SHIRT, PANTS, FACE = (214, 180, 150), (60, 96, 150), (52, 56, 66), (226, 192, 160)
INFECTED, INFECTED_DARK = (112, 138, 96), (70, 86, 60)


def colour_of(name, infected=False):
    if infected:
        return INFECTED_DARK if "Torso" in name or name == "Head" else INFECTED
    if name == "Head":
        return FACE
    if "Torso" in name:
        return SHIRT
    if "Leg" in name or "Foot" in name:
        return PANTS
    return SKIN


def scene_kit(sc, world):
    from modelkit import Kit, along
    kit = Kit()
    rig = sc.rig
    for n, cf in world.items():
        if n != ROOT_PART:
            kit.part("V_" + n, rig.sizes[n], cf, colour_of(n))
    if sc.key in ("Downed", "DownedRevive"):
        hand = rig.hand["R"]
        size = rig.sizes[hand]
        grip = mul(mul(world[hand], at(0.0, -size[1] / 2 + (0.15 if rig.kind == "R15" else 0.25), 0.0)),
                   angles(-90, 0, 0))
        kit.part("V_gun", (0.22, 0.45, 1.0), mul(grip, at(0.0, -0.12, -0.35)), (30, 30, 34))
    if sc.partner is not None:
        p = sc.partner
        for n, cf in p.world.items():
            if n != ROOT_PART:
                kit.part(p.label + "_" + n, p.rig.sizes[n], cf, colour_of(n, True))
        if p.label == "Smoker":
            frame, span = along(pt(p.root, (0.0, 1.2, -0.6)), sc.hrp.p)
            kit.part("tongue", (0.18, span, 0.18), frame, (176, 70, 90))
    for b in sc.boxes:
        kit.part(b.label, b.size, b.cf, (120, 112, 104), "Concrete")
    return kit


def views(sc, world, kit, label):
    """Spec C1's cameras, turned with the body so "front" is its front. They
    frame the survivor and a partner close enough to share the shot (the
    Smoker, 6-10 studs off, is drawn but left to the edge of the frame)."""
    pts_ = [c for n, cf in world.items() if n != ROOT_PART for c in corners(cf, sc.rig.sizes[n])]
    if sc.partner is not None and length(sub(sc.partner.root.p, sc.hrp.p)) <= 5.0:
        pts_ += [c for n, cf in sc.partner.world.items() if n != ROOT_PART
                 for c in corners(cf, sc.partner.rig.sizes[n])]
    lo = [min(p[i] for p in pts_) for i in range(3)]
    hi = [max(p[i] for p in pts_) for i in range(3)]
    c = tuple((lo[i] + hi[i]) / 2 for i in range(3))
    span = max(hi[i] - lo[i] for i in range(3))
    d = span * 1.35 + 4.5
    yaw = yaw_of(sc.F)
    names = ("front 3/4", "left side", "high behind")
    if sc.anchor == "ledge":
        # The body faces the wall: turn the set round so "front" is the drop
        # side and "high behind" looks down from the top of the wall.
        yaw += 180.0
        names = ("drop side 3/4", "side", "from the top of the wall")
    turn = ry(yaw)
    frames = []
    for off, name in zip(((0.62, 0.30, -0.78), (-1.0, 0.1, 0.0), (-0.5, 0.62, 0.70)), names):
        o = vrot(turn, off)
        frames.append((kit, False, add(c, scale(o, d)), c, 40, "%s: %s" % (label, name)))
    # 30 studs out in front at eye height, swung 30 degrees to the body's right
    # so a partner standing straight in front (the Smoker) does not hide it.
    ahead = vrot(mul(turn, ry(-30.0)), (0.0, 0.0, -1.0))
    cam = (c[0] + ahead[0] * 30, sc.floor_y + 4.5, c[2] + ahead[2] * 30)
    frames.append((kit, False, cam, c, 70, "%s: 30 studs" % label))
    return frames


def render(out_dir, keys, rigs):
    from modelkit import Kit, render_frames
    os.makedirs(out_dir, exist_ok=True)
    keys = keys or list(POSES)
    paths = []
    common = dict(tile=(600, 440), ground=[(-10, 10, -10, 10, 1.0)], fog=0.003)
    for key in keys:
        frames = []
        for rig in rigs:
            sc = Scene(rig, key)
            world = sample(sc, None, {})[2]
            frames += views(sc, world, scene_kit(sc, world), "%s %s" % (key, rig.kind))
        path = os.path.join(out_dir, "pose_%s.png" % key)
        render_frames(frames, path, cols=4, **common)
        paths.append(path)
    if not keys or any(POSES[k]["anchor"] == "ledge" for k in keys):
        frames = []
        for rig in rigs:
            for label, key, kw in ledge_variants():
                sc = Scene(rig, key, **kw)
                world = sample(sc, None, {})[2]
                frames.append(views(sc, world, scene_kit(sc, world), "%s %s %s" % (key, label, rig.kind))[0])
        path = os.path.join(out_dir, "ledge_variants.png")
        render_frames(frames, path, cols=4, **common)
        paths.append(path)
    strip = ("upright -> Downed", "Downed -> released", "upright -> HunterPin", "ChargerCarry -> ChargerPummel",
             "Ledge -> pulled up", "upright -> Corpse")
    rows = {r[0]: r for r in transition_rows()}
    for rig in rigs:
        tr = Transitioner(rig)
        frames = []
        for name in strip:
            row = rows[name]
            # Watched from the body's left, whichever way the target pose faces,
            # by one camera for the whole row, so a drop or a rise reads as one.
            shown = row[2] if row[2] in POSES else row[1]
            turn = ry(yaw_of(tr.scene(shown).F)) if shown in POSES else IDENTITY
            row_frames = transition_frames(tr, row, [k / 6 for k in range(1, 7)])
            pts_ = [c for _, world, _ in row_frames for n, cf in world.items() if n != ROOT_PART
                    for c in corners(cf, rig.sizes[n])]
            c = tuple((min(p[i] for p in pts_) + max(p[i] for p in pts_)) / 2 for i in range(3))
            span = max(max(p[i] for p in pts_) - min(p[i] for p in pts_) for i in range(3))
            cam = add(c, vrot(turn, (-(span * 1.35 + 4.5), 0.9, 0.01)))
            short = name.replace("Charger", "")
            for frac, world, fy in row_frames:
                kit = Kit()
                for n, cf in world.items():
                    if n != ROOT_PART:
                        kit.part("V_" + n, rig.sizes[n], cf, colour_of(n))
                frames.append((kit, False, cam, c, 40, "%s %s  w %.2f" % (short, rig.kind, frac)))
        path = os.path.join(out_dir, "transitions_%s.png" % rig.kind)
        render_frames(frames, path, cols=6, **common)
        paths.append(path)
    return paths


# ── main ────────────────────────────────────────────────────────────────────


def arg_value(args, flag):
    if flag not in args:
        return None
    i = args.index(flag)
    if i + 1 >= len(args) or args[i + 1].startswith("--"):
        sys.exit("%s needs a file" % flag)
    return args[i + 1]


def main(argv):
    started = time.time()
    args = argv[1:]
    global PROPOSED
    PROPOSED = "--proposed" in args
    config = arg_value(args, "--config") or CONFIG_FILE
    try:
        bind(read_config(config))
    except (ConfigError, OSError, ValueError) as e:
        print("FAIL config [%s] check 1 (parse): %s" % (os.path.basename(config), e))
        return 1
    try:
        make_partners()
        if "--compare" in args:
            return compare(arg_value(args, "--compare"))
        rig_file = arg_value(args, "--rig")
        rigs = [Rig(s) for s in load_rig_file(rig_file)] if rig_file else [Rig(BLOCK_R6), Rig(BLOCK_R15)]
    except RigError as e:
        print("FAIL rig check 1 (parse): %s" % e)
        return 1
    if not rigs:
        print("FAIL rig check 1 (parse): no POSE_RIG line in %s" % rig_file)
        return 1
    if "--golden" in args:
        for rig in rigs:
            for key in golden_keys():
                print(golden_line(rig, key))
        return 0
    if "--render" in args:
        out_dir = arg_value(args, "--render")
        i = args.index("--render")
        keys = [a for a in args[i + 2:] if not a.startswith("--") and a not in (rig_file, config)]
        unknown = [k for k in keys if k not in POSES]
        if unknown:
            sys.exit("no such pose: %s (poses: %s)" % (", ".join(unknown), ", ".join(POSES)))
        for path in render(out_dir, keys, rigs):
            print("wrote", path)
        return 0
    rep = check_all(rigs)
    if rep.fails:
        print_fails(rep.fails)
        print("pose previz: %d failure(s) in %d samples" % (len(rep.fails), rep.samples))
        if "--verbose" in args or "-v" in args:
            print_numbers(rep)
        return 1
    print(summary(rep, rigs, time.time() - started))
    if "--verbose" in args or "-v" in args:
        print_numbers(rep)
        print("  %-60s %.3f" % ("Downed recoil impulse for a peak of 1 (Spring.impulse at 60 Hz)", recoil_impulse()))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
