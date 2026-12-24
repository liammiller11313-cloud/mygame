#!/usr/bin/env python3
"""
pose_previz: the code-built survivor poses (downed, hanging from a ledge, pinned
by each special, dead), solved, checked and drawn offline from the same numbers
the game plays.

    python3 -I scripts/pose_previz.py
        checks every pose in SurvivorPoseConfig.Poses on block R6 and R15 rigs
        and prints one line when they all hold (pure Python, about two seconds):
          1  the config parses under its format contract, every field known,
             and the two functions this file ports by hand are unchanged;
          2  floor poses after the floor fit: torso and head resting 0.02-0.06
             on the floor, no limb deeper than the limb dip, the chest not
             floating (the Charger's slam may lift it by its own lift, no more);
          3  standing poses after the raise-only clamp: nothing below the dip;
          4  the ledge, at wall gaps 0.4, 1.2, 2.5 and 4.0, hanging free, on the
             late one-handed grip and pulled half and all the way up: hands on
             their targets and their ends on the lip, nothing in the wall, the
             arms and the chest near it, the body hanging from its arms and the
             head no higher than allowed. On the block rigs and on eleven other
             builds (LEDGE_RIGS: a real avatar, short and long arms, a big head,
             bulky limbs, mitts, slim hands, R6 and R15), since it is the one
             pose whose fit is worked out from the avatar's own proportions;
          5  no limb through a torso;  6  joint limits;
          7  each special's partner: the Hunter on the chest, the tongue at the
             chest, the Jockey at the head, the carry at the Charger's front,
             the pummel's feet at the Charger, and the pistol forearm on the
             aim (low, level and high, to the left, ahead and to the right),
             with the hand at the shooter's eye when aimed straight ahead; and
             the slide: hips low, a leg well out in front and near the floor,
             the head no higher than a crouch, the hands off the ground;
          8  2-7 again over 2.4 s of motion and every sub-state, 0.08 looser;
          9  every transition in SurvivorPoseConfig.Blend, lifted the way the
             game lifts a blend (PoseRig.liftToFloor, its floor lowered only as
             far as the target pose itself rests below it): nothing deeper
             than the limb dip on the way;
          10 the downed body sliding and folding off a single wall in front or
             behind (PoseRig.wallFold), then refitted: out of the wall, still
             lying on the floor, its feet down.
        Measured and printed under --verbose but not gated, each the lead's
        call (the comments at each say why): the wall fold in a 2.6-stud
        corridor (walls in front AND behind), the ledge forearm's twist (D2),
        and the side-aimed pistol hand's distance from the tracer origin (D6).
        Exit 1 with the pose, rig, sample and check on any failure; exit 2 with
        this text on an option or argument it does not know.
    python3 -I scripts/pose_previz.py --verbose
        the same, then the measured numbers behind each check, the report-only
        ones marked so.

    python3 -I scripts/pose_previz.py --golden [--rig FILE]
        prints the POSE_GOLDEN lines studio-scripts/PoseSelfTest.lua prints in
        Studio, solved here, for the block rigs (or the rigs in FILE).
    python3 -I scripts/pose_previz.py --rig FILE
        the checks, on the rigs in FILE (POSE_RIG lines from PoseSelfTest)
        instead of the built-in block rigs.
    python3 -I scripts/pose_previz.py --config FILE
        the same checks on a copy of SurvivorPoseConfig.lua, to try a number
        before it goes into the shared file (any mode takes --config).
    python3 -I scripts/pose_previz.py --compare LOG
        reads a pasted Studio Output holding PoseSelfTest's POSE_RIG and
        POSE_GOLDEN lines, rebuilds those exact rigs, solves every pose here
        and reports every value more than 0.05 studs from the engine's (exit
        1); then runs the geometry checks on those real rigs (report only).
    /usr/bin/python3 -I scripts/pose_previz.py --render DIR [Pose ...] [--transitions]
        PNG sheets (needs numpy and pillow): one per pose, both rigs, from the
        front three-quarter, the left side, high behind and 30 studs away, with
        the partner and the ledge wall drawn. With no pose named it also draws
        the ledge's variants and other builds, the wall fold's cases and a
        transitions strip per rig; --transitions draws the strips beside named
        poses too.

It ports, function for function, PoseRig's solver (spec A4: rest rotations, the
joint formula, the root joint solved in target space, the R6 chord fold, a
slide's twist and held arms, FK and the ledge IK with the elbow taken from its
hinge), its pure fits (the floor fit
and the raise-only clamp, wallFold, liftToFloor, ledgeHang, ledgeTargets), the
rest of A5 (the ledge frame, the carry frame, the partner yaw), the motion and
sub-states (B3, the aim's yaw turning the arm about the vertical), the
transitions (B4), and SurvivorPoseConfig.standHeight and .hunterSeat; and reads
every number from src/shared/Config/SurvivorPoseConfig.lua with the regexes in
spec B5. Keep the port in step with the Luau: PoseSelfTest, --compare and the
offline Luau cross-check exist to prove it is.

The built-in R15 rig is the block rig with its knee and ankle rows only
approximate (the split of the leg between thigh, shin and foot was never
measured in Studio); --rig with a PoseSelfTest dump supersedes it.
"""
import hashlib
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
    "face": ("root", "partner", "wall", "travel"),
    "arms": ("ik", "ikR", "hold", "holdR"),
}

# The numbers this port reads, table by table. A missing one is a config
# change the port has not followed, so it fails check 1 by name.
REQUIRED = {
    "Flags": ("WallFold",),
    "Fit": ("FloorClearance", "LimbDipR15", "LimbDipR6", "FoldMargin", "FoldKnee", "FoldHip", "FoldNeck",
            "SlideMax", "FoldHipMaxR6", "YawRate"),
    "Ledge": ("Ray", "RayTop", "RayMid", "RayLow", "LipSearch", "LipProbeIn", "LipProbeUp", "FaceYawMax",
              "ChestGap", "HandGap", "GripUp", "GripOut", "FreeAhead", "ElbowBend", "ElbowMax", "PoleOut",
              "PoleBack", "FinalBefore", "LateSwing", "LateReach", "FinalKick", "TrembleHz", "Tremble", "PullLift",
              "PullHip", "PullKnee", "ScrabbleLift", "ScrabbleShift", "ShiftMax"),
    "Downed": ("AimPitchMin", "AimPitchMax", "AimYaw", "RecoilSpeed", "RecoilDamping", "RecoilShoulder",
               "RecoilElbow", "RecoilNeck", "ReloadShoulder", "ReloadElbow", "ReloadWrist", "ReviveFull",
               "RescuerYaw", "WeakFrom", "WeakTo", "WeakAim", "WeakTrunk", "WeakNeck", "BreathBW", "WritheHip",
               "WritheKnee"),
    "Hunter": ("Height", "Back", "Pitch"),
    "Charger": ("CarryPelvis", "CarryRootHeight", "VictimOffset", "SlamPeriod", "SlamImpactAt", "SlamLiftEnd",
                "SlamLift", "SlamTrunk", "SlamHip", "SlamBounce", "SlamArms"),
    "Jockey": ("LeanMax", "RiderOffset"),
    "Slide": ("TravelYaw", "SlopeMax", "SlopeChest"),
    "Blend": ("ToDowned", "ToDownedVia", "ToDownedViaAt", "PoseToDowned", "LedgeToDowned", "GetUp", "GetUpVia",
              "GetUpViaAt", "ToLedge", "LedgeUp", "LedgeUpFrom", "ToHunter", "ToSmoker", "SmokerSwap", "ToCarry",
              "CarryToPummel", "ToUpper", "UprightRelease", "ToSlide", "SlideUp", "ToCorpse", "CorpseFromUpright",
              "Retarget", "SettleOmega", "SettleZeta", "SettleTrunk", "SettlePelvis"),
    "R6Fold": ("ArmUpper", "ArmLower", "LegUpper", "LegLower"),
}

# The two functions in SurvivorPoseConfig this file ports by hand
# (stand_height and hunter_seat below), each pinned by a hash of its whole text,
# from `function` to its closing `end`. Pinning a few lines let an edit to any
# other line slip through, and the previz would go on checking yesterday's
# maths; now any change at all to either function fails check 1, by name, until
# the port is brought in step and the new hash written here.
PORTED = {
    "standHeight": "1107c33f1d3513f5",
    "hunterSeat": "deb01294ecda4aa4",
}


def ported_text(source, name):
    """The whole text of `function SurvivorPoseConfig.<name>(...)` up to the
    `end` at column 0 that closes it, or None when the file no longer has it."""
    start = source.find("\nfunction SurvivorPoseConfig.%s(" % name)
    if start < 0:
        return None
    end = source.find("\nend\n", start)
    if end < 0:
        return None
    return source[start + 1:end + 4]


def ported_hash(text):
    return hashlib.sha256(text.replace("\r\n", "\n").encode("utf-8")).hexdigest()[:16]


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
    source = cfg["source"].replace("\r\n", "\n")
    for function, digest in PORTED.items():
        text = ported_text(source, function)
        if text is None:
            raise ConfigError("SurvivorPoseConfig.%s is gone (or no longer closed by an `end` at column 0): "
                              "pose_previz.py ports it by hand" % function)
        got = ported_hash(text)
        if got != digest:
            raise ConfigError("SurvivorPoseConfig.%s has changed (hash %s, the port was written against %s): "
                              "bring pose_previz.py's port of it in step with the Luau, then set PORTED[%r] = "
                              "%r" % (function, got, digest, function, got))


def read_other(path, table, key):
    """One number from another config table (MapConfig.Ledges.HangDrop); a
    comment after the value is allowed there, as that file allows it."""
    with open(path, encoding="utf-8") as fh:
        text = fh.read()
    start = text.index("%s = table.freeze({" % table)
    end = text.index("\n})", start)
    m = re.search(r"^\t%s = (-?\d+(?:\.\d+)?)," % key, text[start:end], re.M)
    if not m:
        raise ConfigError("%s.%s not found in %s" % (table, key, os.path.relpath(path, ROOT)))
    return float(m.group(1))


CFG = None
FIT = LEDGE = DOWNED = HUNTER_CFG = CHARGER_CFG = JOCKEY_CFG = BLEND = JOLT = FOLD = POSES = MOTION = FLAGS = None
SLIDE_CFG = None
HANG_DROP = None


def bind(cfg):
    global CFG, FIT, LEDGE, DOWNED, HUNTER_CFG, CHARGER_CFG, JOCKEY_CFG, BLEND, JOLT, FOLD, POSES, MOTION, FLAGS
    global HANG_DROP, SLIDE_CFG
    CFG = cfg
    FLAGS, FIT, LEDGE, DOWNED = cfg["Flags"], cfg["Fit"], cfg["Ledge"], cfg["Downed"]
    HUNTER_CFG, CHARGER_CFG, JOCKEY_CFG, SLIDE_CFG = cfg["Hunter"], cfg["Charger"], cfg["Jockey"], cfg["Slide"]
    BLEND, JOLT, FOLD, POSES, MOTION = cfg["Blend"], cfg["Jolt"], cfg["R6Fold"], cfg["Poses"], cfg["Motion"]
    HANG_DROP = read_other(MAP_CONFIG, "MapConfig.Ledges", "HangDrop")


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


# "builtin" marks the two tables written here: the solver's own promises (check
# 0: identity at rest, R6 against R15) hold for these exact tables, and only for
# them. A Studio dump can carry the same name and different proportions.
BLOCK_R6 = {
    "name": "BlockR6", "kind": "R6", "rigType": "R6", "jointType": "Motor6D", "hipHeight": 0.0, "builtin": True,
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
    "name": "BlockR15", "kind": "R15", "rigType": "R15", "jointType": "Motor6D", "hipHeight": 2.0, "builtin": True,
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
    out = dict(spec, name=name, hipHeight=spec["hipHeight"] * k, builtin=False)
    out["parts"] = {n: tuple(v * k for v in size) for n, size in spec["parts"].items()}
    out["joints"] = [dict(j, c0=tuple(v * k for v in j["c0"][:3]) + tuple(j["c0"][3:]),
                          c1=tuple(v * k for v in j["c1"][:3]) + tuple(j["c1"][3:])) for j in spec["joints"]]
    return out


def reshaped(spec, name, factors):
    """A rig with some of its parts another size: factors is {part: (x, y, z)}.
    Each end of a joint moves with the part it is on, which is how Roblox moves
    an avatar's attachments when one of its parts is another size. Marked `odd`:
    the limits written for the block body's own proportions do not hold it."""
    def grown(v, part):
        k = factors.get(part, (1, 1, 1))
        return tuple(v[i] * k[i] for i in range(3)) + tuple(v[3:])

    out = dict(spec, name=name, builtin=False, odd=True)
    out["parts"] = {n: grown(size, n) for n, size in spec["parts"].items()}
    out["joints"] = [dict(j, c0=grown(j["c0"], j["parent"]), c1=grown(j["c1"], j["child"])) for j in spec["joints"]]
    return out


def _pair(k, *parts):
    """{part: k} for the right and the left of each named limb part."""
    return {side + part: k for side in ("Right", "Left") for part in parts}


def _twins(part, parent, p0, p1):
    """The joints of a left and a right part whose offsets mirror each other in
    x, from the right one's."""
    named = lambda side, name: name if "Torso" in name else side + name
    return [_joint(side + part, named(side, parent), (k * p0[0], p0[1], p0[2]), NO_TURN,
                   (k * p1[0], p1[1], p1[2]), NO_TURN) for side, k in (("Right", 1), ("Left", -1))]


# A real avatar: the one the alpha61 test hung from a ledge, straight out of its
# POSE_RIG line. A bulky astronaut on AnimationConstraints, with mitts four times
# as long as the block body's hand, seen from another player's screen with its
# fingers over the lip. It is held to the block body's own limits, so a rule
# that lifts it out of that hang, as one written for the build after did (by a
# whole stud, with every check still green), cannot come back.
ASTRONAUT = {
    "name": "Astronaut", "kind": "R15", "rigType": "R15", "jointType": "AnimationConstraint", "hipHeight": 2.01675,
    "parts": dict({ROOT_PART: (2, 2, 1), "LowerTorso": (1.86858, 0.69343, 1.17817),
                   "UpperTorso": (2.27675, 1.85148, 1.4212), "Head": (1.19342, 1.20015, 1.19513)},
                  **_pair((0.80447, 1.01908, 0.81101), "UpperArm"), **_pair((0.90661, 0.71316, 0.93247), "LowerArm"),
                  **_pair((0.85005, 1.17642, 0.99728), "Hand"), **_pair((0.80738, 1.17787, 0.759), "UpperLeg"),
                  **_pair((0.93351, 1.14988, 0.91255), "LowerLeg"), **_pair((0.95043, 0.46177, 1.21512), "Foot")),
    "joints": [
        _joint("LowerTorso", ROOT_PART, (0, -1, 0), NO_TURN, (0, -0.26639, 0.05), NO_TURN),
        _joint("UpperTorso", "LowerTorso", (0, 0.13856, 0.05), NO_TURN, (0, -0.68445, 0.03212), NO_TURN),
        _joint("Head", "UpperTorso", (0, 0.93533, 0.03212), NO_TURN, (0, -0.58464, 0), NO_TURN),
    ] + _twins("UpperArm", "UpperTorso", (1.00132, 0.6954, 0.03212), (-0.25962, 0.45653, -0.07368))
      + _twins("LowerArm", "UpperArm", (0.24296, -0.28143, -0.07368), (0.04606, 0.32455, -0.09779))
      + _twins("Hand", "LowerArm", (0.04606, -0.44585, -0.09779), (-0.00124, 0.099, -0.06801))
      + _twins("UpperLeg", "LowerTorso", (0.50066, -0.26639, 0.05), (0.01116, 0.34299, 0.03546))
      + _twins("LowerLeg", "UpperLeg", (0.01116, -0.49565, 0.03546), (-0.00818, 0.51336, 0.01507))
      + _twins("Foot", "LowerLeg", (-0.00818, -0.43138, 0.01507), (-0.0082, 0.00249, 0.16511)),
}

# What check 4 hangs from a ledge beside the block rigs. The block body's arm is
# as wide as it is deep and ends in a stub a third of that long, so no mistake
# about an arm's length, or about which of its sides faces the wall, can show on
# it. After the real avatar, each of these takes one proportion to its far end;
# Mitts and Bulky have the thin, broad hands that tell X from Z.
_ARMS, _LEGS, _MITT = ("UpperArm", "LowerArm"), ("UpperLeg", "LowerLeg"), (0.62, 2.6, 1.3)
LEDGE_RIGS = [
    ASTRONAUT,
    reshaped(BLOCK_R15, "ShortArms", _pair((1, 0.7, 1), *_ARMS)),
    reshaped(BLOCK_R15, "LongArms", _pair((1, 1.35, 1), *_ARMS)),
    reshaped(BLOCK_R15, "BigHead", {"Head": (1.9, 1.9, 1.9)}),
    reshaped(BLOCK_R15, "Bulky", dict(_pair((1.25, 1, 1.25), *_ARMS), **_pair((1.25, 1, 1.25), *_LEGS),
                                      **_pair(_MITT, "Hand"), UpperTorso=(1.1, 1.06, 1.5))),
    reshaped(BLOCK_R15, "Mitts", dict(_pair((0.75, 1, 0.75), *_ARMS), **_pair(_MITT, "Hand"),
                                      UpperTorso=(1, 1, 1.42))),
    reshaped(BLOCK_R15, "SlimHands", dict(_pair((0.5, 1.2, 0.5), *_ARMS), **_pair((0.4, 2.2, 0.5), "Hand"),
                                          UpperTorso=(0.75, 0.9, 0.8))),
    reshaped(BLOCK_R6, "ShortArmsR6", _pair((1, 0.75, 1), " Arm")),
    reshaped(BLOCK_R6, "LongArmsR6", _pair((1, 1.3, 1), " Arm")),
    reshaped(BLOCK_R6, "BigHeadR6", {"Head": (1.8, 1.8, 1.8)}),
    reshaped(BLOCK_R6, "BulkyR6", _pair((1.4, 1, 1.4), " Arm", " Leg")),
]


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
        self.name = spec.get("name") or "rig"
        self.kind = spec.get("kind")
        if self.kind not in ("R6", "R15"):
            raise RigError("%s: kind %r is neither R6 nor R15" % (self.name, self.kind))
        self.rig_type = spec.get("rigType", self.kind)
        self.joint_type = spec.get("jointType", "Motor6D")
        self.hip_height = float(spec.get("hipHeight", 0.0))
        self.approximate = spec.get("approximate")
        self.builtin = bool(spec.get("builtin"))
        self.odd = bool(spec.get("odd"))
        self.sizes = {n: tuple(float(v) for v in s) for n, s in spec["parts"].items()}
        self.dumped_stand = spec.get("standHeight")
        segmap = R6_SEG if self.kind == "R6" else R15_SEG
        joints = []
        seen = set()
        for j in spec["joints"]:
            if j["child"] not in segmap:
                # PoseRig.resolve skips a joint whose Part1 is not a body part
                # (a jointed prop, a tail): it is neither posed nor counted by
                # the floor fit, so it is not here either.
                continue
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
        self.seg = {ROOT_PART: None}
        for j in order:
            self.seg[j.child] = segmap[j.child]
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
        # whole straight arm (c) on both. An R6 arm is all c, and its front face
        # (the arm part's own -Z at rest) is the one the aim turns to the wall.
        # reach is how far the hand end gets from the shoulder: |u +
        # Rx(ElbowBend) f| on R15, so the hanging arm keeps a slight bend, and
        # |c| on R6. deep is half of what the arm's end is thick toward the
        # wall: an R6 arm's Z, and on R15 the hand's X and Z weighed by how the
        # elbow's pole turns them there (wall_side; PoseRig.measure says why).
        self.ik = {}
        for side in "RL":
            sj = self.by_child[names["upper"][side]]
            shoulder = pt(rest[sj.parent], sj.c0.p)
            hand = self.hand[side]
            end = pt(rest[hand], (0.0, -self.sizes[hand][1] / 2, 0.0))
            c = sub(end, shoulder)
            if self.kind == "R15":
                ej = self.by_child[names["lower"][side]]
                elbow = pt(rest[ej.parent], ej.c0.p)
                u, f = sub(elbow, shoulder), sub(end, elbow)
                self.ik[side] = {"u": u, "f": f, "c": c, "reach": _bent(u, f, LEDGE["ElbowBend"])[1],
                                 "deep": wall_side(self.sizes[hand]) / 2}
            else:
                self.ik[side] = {"c": c, "front": vrot(self.rr[sj.child], (0.0, 0.0, -1.0)), "reach": length(c),
                                 "deep": self.sizes[hand][2] / 2}
        # legLen and torsoLen for the wall fold (PoseRig.measure), standing at
        # rest: hip centre down to the lower sole, hip centre up to the crown,
        # never under half a stud.
        hip_y = pt(rest[self.pelvis_part], self.hipc)[1]
        sole = min(lo_y(rest[self.foot[s]], self.sizes[self.foot[s]]) for s in "RL")
        self.leg_len = max(hip_y - sole, 0.5)
        self.torso_len = max(hi_y(rest["Head"], self.sizes["Head"]) - hip_y, 0.5)


def load_rig_file(path):
    """POSE_RIG lines (PoseSelfTest's output, or just the JSON) from a file."""
    with open(path, encoding="utf-8", errors="replace") as fh:
        text = fh.read()
    specs = parse_rig_lines(text)
    if not specs:
        try:
            spec = json.loads(text)
        except ValueError:
            spec = None
        if isinstance(spec, dict):
            # A bare dump, pasted without its POSE_RIG prefix, may carry no name.
            spec.setdefault("name", "rig")
            specs = {spec["name"]: spec}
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
        if not isinstance(spec, dict):
            raise RigError("a POSE_RIG line holds JSON that is not an object: %s..." % line[:120])
        name = spec.get("name") or rest[:brace].strip() or "rig"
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
    # Not a config field (the parser refuses it there): the Downed aim's yaw in
    # degrees, which segments() turns the right arm by about F's vertical (D6).
    pose.setdefault(AIM_YAW, 0.0)
    # Nor is this one: how far a slide's frame is turned from where the body
    # faces, in degrees (the controller's, from the way the body is going).
    pose.setdefault(TWIST, 0.0)
    return pose


AIM_YAW = "aimYaw"  # PoseRig.segments reads the same fields
TWIST = "twist"


def holds(arms, side):
    """PoseRig's holds: whether a pose leaves this arm in the avatar's own hold."""
    return arms == "hold" or (arms == "holdR" and side == "R")


def copy_pose(pose):
    return {k: (list(v) if isinstance(v, list) else v) for k, v in pose.items()}


def segments(rig, pose, overrides=None):
    """Each segment's rotation in the pose frame F (A4). An IK override replaces
    a segment outright; a forearm or hand with no override of its own follows
    the segment above it straight, as PoseRig's does."""
    S = {}
    pelvis = angles(*pose["trunk"])
    chest = mul(pelvis, angles(*pose["waist"]))
    # A slide's twist: the chest and what hangs from it turned back to where
    # the body faces, about F's vertical, while the legs go on where F points.
    facing = IDENTITY
    if pose.get(TWIST):
        facing = ry(-pose[TWIST])
        chest = mul(facing, chest)
    S["pelvis"], S["chest"] = pelvis, chest
    S["head"] = mul(chest, angles(*pose["neck"]))
    r6 = rig.kind == "R6"
    overrides = overrides or {}
    for side in "RL":
        held = overrides.get("arm" + side)
        # An arm in the avatar's own hold hangs from the facing: the hold does
        # not lean with the chest. The config's angles stand in for that hold.
        arm = mul(facing if holds(pose.get("arms"), side) else chest, angles(*pose["shoulder" + side]))
        if side == "R" and pose.get(AIM_YAW):
            # D6: the aim's yaw turns the whole arm about F's vertical (pre-
            # multiplied, in F's frame). Added to shoulderR.y it twisted the arm
            # about its own axis, and the forearm followed 3-4 degrees of 25.
            arm = mul(ry(pose[AIM_YAW]), arm)
        leg = mul(pelvis, angles(*pose["hip" + side]))
        if r6:
            S["arm" + side + "6"] = held if held is not None else mul(
                arm, rx(chord(pose["elbow" + side], FOLD["ArmUpper"], FOLD["ArmLower"])))
            S["leg" + side + "6"] = mul(leg, rx(-chord(pose["knee" + side], FOLD["LegUpper"], FOLD["LegLower"])))
            continue
        if held is not None:
            # An overridden arm: a forearm or hand the override leaves out
            # follows the segment above it straight (PoseRig.segments).
            arm = held
            fore = overrides.get("fore" + side) or held
            hand = overrides.get("hand" + side) or fore
        else:
            fore = mul(arm, rx(pose["elbow" + side]))
            hand = mul(fore, angles(*pose["wrist" + side]))
        shin = mul(leg, rx(-pose["knee" + side]))
        S["arm" + side], S["fore" + side], S["hand" + side] = arm, fore, hand
        S["leg" + side], S["shin" + side] = leg, shin
        S["foot" + side] = mul(shin, angles(*pose["ankle" + side]))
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


def _across(v, axis):
    """The unit part of v square to the unit axis, or None when v runs along it
    (PoseRig's `across`)."""
    w = sub(v, scale(axis, dot(v, axis)))
    n = length(w)
    if n < 1e-6:
        return None
    return (w[0] / n, w[1] / n, w[2] / n)


def _basis_turn(t, ew, c, el):
    """[t, ew, t x ew] . [c, el, c x el]^T: the turn taking c to t and el to ew."""
    tz, cz = cross(t, ew), cross(c, el)
    a = (t, ew, tz)
    b = (c, el, cz)
    return CF([[sum(a[k][i] * b[k][j] for k in range(3)) for j in range(3)] for i in range(3)])


FRONT = (0.0, 0.0, -1.0)
X_AXIS = (1.0, 0.0, 0.0)
Y_AXIS = (0.0, 1.0, 0.0)


def align(chain, side, target, pole):
    """PoseRig's align: the turn laying `chain` onto `target` with `side` (a
    rest direction square to the chain) turned toward `pole`. Each pair builds
    an orthonormal frame; a pair running parallel falls back to F's -Z, then X,
    then Y, in that order, exactly as the Luau does."""
    if length(chain) < 1e-6 or length(target) < 1e-6:
        return IDENTITY
    c, t = unit(chain), unit(target)
    from_side = _across(side, c) or _across(FRONT, c) or _across(X_AXIS, c) or Y_AXIS
    to_side = _across(pole, t) or _across(FRONT, t) or _across(X_AXIS, t) or Y_AXIS
    return _basis_turn(t, to_side, c, from_side)


def elbow_direction(c):
    """D2: the way the elbow points when the arm bends about its hinge, the arm
    segment's own X axis, taken square to the chord c: c x X. On a hanging arm
    (c down -Y) that is +Z, back, which is where a positive (catalogue) bend
    sends the elbow while the forearm swings forward. The rest shoulder-to-
    elbow vector u is not used: on R15 it carries the shoulder pivot's fixed
    sideways offset, and laying that onto the back-tilted pole turned the arm
    boxes about their own length, corners into the wall."""
    return cross(c, X_AXIS)


def elbow_for(u, f, want):
    """PoseRig's elbowFor: the bend in [0, ElbowMax] at which |u + Rx(phi) f| is
    `want`, by 20 halvings, clamped at the ends. On any real arm bending
    shortens the chord; the other case is kept so both sides agree on odd rigs."""
    top = LEDGE["ElbowMax"]
    straight, folded = length(add(u, f)), _bent(u, f, top)[1]
    falling = straight >= folded
    if (want >= straight) if falling else (want <= straight):
        return 0.0
    if (want <= folded) if falling else (want >= folded):
        return top
    lo, hi = 0.0, top
    for _ in range(20):
        mid = (lo + hi) / 2
        if (_bent(u, f, mid)[1] > want) == falling:
            lo = mid
        else:
            hi = mid
    return (lo + hi) / 2


def two_bone(rig, side, shoulder, target, pole):
    """PoseRig.twoBone, everything in F's frame: the elbow bend that makes the
    arm reach the target, then the turn that lays the chord on the target with
    the elbow toward the pole."""
    u, f = rig.ik[side]["u"], rig.ik[side]["f"]
    t = sub(target, shoulder)
    phi = elbow_for(u, f, length(t))
    c = _bent(u, f, phi)[0]
    arm = align(c, elbow_direction(c), t, pole)
    fore = mul(arm, rx(phi))
    return {"arm" + side: arm, "fore" + side: fore, "hand" + side: fore}, phi


def wall_side(size):
    """PoseRig's wallSide: how thick a hanging R15 arm's end of `size` is toward
    the wall, its elbow out at the side and leaning back off it (pole_of)."""
    out, back = LEDGE["PoleOut"], LEDGE["PoleBack"]
    return (size[0] * out + size[2] * back) / (out + back)


def aim(rig, side, shoulder, target):
    """PoseRig.aim for R6: the straight arm laid on the target, its front face
    (its rest -Z) turned toward F's -Z, the wall."""
    ik = rig.ik[side]
    return {"arm" + side: align(ik["c"], ik["front"], sub(target, shoulder), FRONT)}


# ── fits (A5) ───────────────────────────────────────────────────────────────


def floor_frame(hrp, floor_y, yaw):
    return mul(at(hrp.p[0], floor_y, hrp.p[2]), ry(yaw))


def floor_fit(rig, pose, F, hrp, floor_y, raise_only):
    """PoseRig.floorFit, returning the fitted pelvis.y in pose units: the lowest
    torso or head corner at floor + FloorClearance, then the body raised if a
    limb sinks past the limb dip. raise_only (the root anchor) does the second
    step only. One solve, as the Luau does it: moving pelvis.y moves every part
    by the same height, so the limbs' lowest point is shifted, not re-measured,
    and one unit of pelvis.y lifts the body max(F's up.Y, 0.2) * s studs."""
    world = fk(rig, solve(rig, pose, F, hrp), hrp)
    lift = max(F.R[1][1], 0.2) * rig.s
    y = pose["pelvis"][1]
    low_limb = min(lo_y(world[n], rig.sizes[n]) for n in rig.limb_parts)
    if not raise_only:
        shift = floor_y + FIT["FloorClearance"] - min(lo_y(world[n], rig.sizes[n]) for n in rig.torso_parts)
        y += shift / lift
        low_limb += shift
    if low_limb < floor_y - rig.dip:
        y += (floor_y - rig.dip - low_limb) / lift
    return y


# ── the pure functions D1 moved into PoseRig ────────────────────────────────
#
# Geometry the runtime and this checker must agree on to the last decimal, each
# a pure function of its arguments in PoseRig.lua (the spec delta's D1), ported
# here with the same arguments in the same units so the offline Luau cross-check
# can compare them value for value.


def wall_fold(rig, pose, front_dist, back_dist, s):
    """PoseRig.wallFold(rig, pose, frontDist, backDist, scale) -> (pose, shift).

    front_dist / back_dist: where the feet ray (from the hip centre at floorY +
    0.5 s along F's -Z) and the head ray (at floorY + 0.8 s along +Z) hit, in
    studs from their origins; None is no wall. The runtime casts them legLen +
    (FoldMargin + SlideMax)*s and torsoLen + (FoldMargin + SlideMax)*s long, so
    it also sees a wall the slide could run into. Returns a folded copy of the
    pose and the pelvis Z shift in pose units (positive backward, +Z). The shift
    is NOT in the returned pose: the caller adds it to pelvis.z and refits the
    floor on the folded pose (D4.6).

      1. raw overlaps: legLen + m - frontDist and torsoLen + m - backDist (m =
         FoldMargin*s); the overlap is the raw value at least 0, and the room
         on that side (how far the body may slide toward it and keep m clear)
         its negation at least 0; with no wall, no overlap and no limit;
      2. slide = clamp(front - back, +-SlideMax*s) along Z, then no further
         toward the far side than its room ("never into the other wall");
      3. what the slide could not clear at the feet folds the legs: f =
         clamp(max(0, frontRaw - slide) / legLen, 0, 1); R15 knees + FoldKnee*f
         (at most 150) and hips.x + FoldHip*f (at most 140); R6 hips.x only, at
         most FoldHipMaxR6 (an R6 knee bend turns its one-part leg back to its
         chord, undoing the hip); never lowering a value the pose already has;
      4. what it could not clear behind tucks the chin, and only that: neck.x +
         FoldNeck * clamp(max(0, backRaw + slide) / torsoLen, 0, 1). The trunk
         never sits up (FoldTrunkTo is not read)."""
    m = FIT["FoldMargin"] * s
    leg, torso = rig.leg_len, rig.torso_len
    front_raw = leg + m - front_dist if front_dist is not None else None
    back_raw = torso + m - back_dist if back_dist is not None else None
    front = max(0.0, front_raw) if front_raw is not None else 0.0
    back = max(0.0, back_raw) if back_raw is not None else 0.0
    room_front = max(0.0, -front_raw) if front_raw is not None else math.inf
    room_back = max(0.0, -back_raw) if back_raw is not None else math.inf
    limit = FIT["SlideMax"] * s
    slide = clamp(front - back, -limit, limit)
    if slide > 0:
        slide = min(slide, room_back)
    elif slide < 0:
        slide = max(slide, -room_front)
    f = clamp((max(0.0, front_raw - slide) if front_raw is not None else 0.0) / leg, 0.0, 1.0)
    f2 = clamp((max(0.0, back_raw + slide) if back_raw is not None else 0.0) / torso, 0.0, 1.0)
    p = copy_pose(pose)
    if f > 0:
        hip_max = FIT["FoldHipMaxR6"] if rig.kind == "R6" else 140.0
        for side in "RL":
            hip = p["hip" + side]
            hip[0] = max(hip[0], min(hip[0] + FIT["FoldHip"] * f, hip_max))
            if rig.kind != "R6":
                knee = p["knee" + side]
                p["knee" + side] = max(knee, min(knee + FIT["FoldKnee"] * f, 150.0))
    if f2 > 0:
        p["neck"][0] += FIT["FoldNeck"] * f2
    return p, slide / s


def lift_to_floor(rig, T, hrp, floor_y):
    """PoseRig.liftToFloor(rig, transforms, rootCFrame, floorY) -> transforms.

    The transforms again, with the root joint's lifted so that no body part is
    lower than floorY - LimbDip; never lowered. A missing transform counts as
    the identity, as fk() counts it. The lift is a straight world-up move of the
    pelvis part, written in the root joint's own C0 space:
    T' = CFrame.new((root*C0):VectorToObjectSpace((0, lift, 0))) * T."""
    world = fk(rig, T, hrp)
    low = min(lo_y(world[j.child], rig.sizes[j.child]) for j in rig.order)
    lift = floor_y - rig.dip - low
    if lift <= 0:
        return T
    j = rig.root_joint
    base = mul(hrp, j.c0)
    out = dict(T)
    out[j.child] = mul(trans(vrot(inv(rot(base)), (0.0, lift, 0.0))), T.get(j.child, IDENTITY))
    return out


R6_SPREAD = 1.5  # the furthest an R6 hand slides out along the lip, times s, from the shoulder's X


def ledge_targets(rig, shoulders, targets, s):
    """The per-frame hand targets on the ledge (D1's PoseRig.ledgeTargets, for
    D3): shoulders and targets are { side: (x, y, z) } in the edge frame's own
    space (studs), the targets already moved by the scrabble and the tremble;
    returns the targets the arms reach for.

    An R15 arm bends, so its target stands. A rigid R6 arm cannot shorten: once
    the pull-up (or the sway) brings the shoulder nearer its target than the
    arm is long, the hand slides OUTWARD along the lip, away from the body's
    midline, until it is exactly an arm's length away, keeping its height (on
    the lip) and depth (at the edge), and no further out than 1.5 * s from the
    shoulder's X. Sliding it inland over the top instead ran the straight arm
    through the lip's corner, because the shoulder is still below the lip."""
    out = {}
    for side, W in targets.items():
        S = shoulders[side]
        if rig.kind == "R6":
            reach = rig.ik[side]["reach"]
            if length(sub(W, S)) < reach:
                dy, dz = W[1] - S[1], W[2] - S[2]
                spread = math.sqrt(max(0.0, reach * reach - dy * dy - dz * dz))
                outward = 1.0 if side == "R" else -1.0
                W = (S[0] + outward * min(spread, R6_SPREAD * s), W[1], W[2])
        out[side] = W
    return out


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


def ledge_hang(rig, shoulders, nearest, push, free, late):
    """PoseRig.ledgeHang: where a hanging body goes and where its hands hold on,
    in the edge frame's own space (origin on the lip's edge, -Z inland, +Z the
    drop). `shoulders` are the shoulder pivots and `nearest` the wall-side
    corner of the trunk and head, both with the hip centre at the origin;
    `push` is how far a wall jutting out lower down holds the body off.
    Returns (the hip centre, the hand-end targets)."""
    s = rig.s
    gripping = "R" if late else "RL"
    hz = 0.0 if free else LEDGE["ChestGap"] - nearest + push
    if late:
        hz += LEDGE["LateSwing"] * s
    if not free:
        # Arms thicker than the chest, and the late grip's free arm when it is
        # long, hold the body further off: neither may go through the wall.
        for side in gripping:
            hz = max(hz, LEDGE["HandGap"] + rig.ik[side]["deep"] - shoulders[side][2])
        if late:
            hz = max(hz, LEDGE["LateReach"] * length(rig.ik["L"]["c"]) - shoulders["L"][2])
    hy, targets = math.inf, {}
    for side in "RL":
        S, ik = shoulders[side], rig.ik[side]
        W = ((1.0 if side == "R" else -1.0) * (abs(S[0]) + LEDGE["GripOut"] * s), LEDGE["GripUp"],
             S[2] + hz if free else LEDGE["HandGap"] + ik["deep"])
        targets[side] = W
        if side in gripping:
            dx, dz = W[0] - S[0], W[2] - (S[2] + hz)
            hy = min(hy, W[1] - S[1] - math.sqrt(max(0.0, ik["reach"] ** 2 - dx * dx - dz * dz)))
    return (0.0, hy, hz), targets


class LedgeFit:
    pass


def box_low(cf, size, axis):
    """PoseRig's boxLow: the lowest point of a box along a unit axis."""
    R = cf.R
    reach = (abs(R[0][0] * axis[0] + R[1][0] * axis[1] + R[2][0] * axis[2]) * size[0]
             + abs(R[0][1] * axis[0] + R[1][1] * axis[1] + R[2][1] * axis[2]) * size[1]
             + abs(R[0][2] * axis[0] + R[1][2] * axis[1] + R[2][2] * axis[2]) * size[2])
    return dot(cf.p, axis) - reach / 2


def ledge_fit(rig, raw_pose, hrp, boxes, late, progress):
    """The ledge fit (A5 steps 1-8 and 10-11), as SurvivorPoseFit's ledgeFit
    works it: the edge frame from three rays, the trunk alone measured in it,
    then ledge_hang for the hips and the grips."""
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
                # A wall jutting out lower down pushes the body back off it,
                # measured along the facing (SurvivorPoseFit's lowerPush).
                fit.extra = max(fit.extra, (top[0] - low[0]) * dot(look, facing))
    else:
        lip = lip0
        E = add((hrp.p[0], lip, hrp.p[2]), scale(look, LEDGE["FreeAhead"]))
        facing = look
        fit.free = True
    F = look_at(E, add(E, facing))
    fit.F, fit.lip = F, lip
    # A late grip holds with the right hand only, until a pull-up takes both again.
    fit.sides = ("R",) if late and progress <= 0 else ("R", "L")
    # 5-6: the trunk alone with the hips on the edge, then pushed off the wall
    # until the torso's front is ChestGap off it.
    trunk = copy_pose(raw_pose)
    trunk["pelvis"] = [0.0, 0.0, 0.0]
    world = fk(rig, solve(rig, trunk, F, hrp), hrp)
    iF = inv(F)
    s0 = {side: pt(iF, shoulder_at(rig, world, side)) for side in "RL"}
    zF = (F.R[0][2], F.R[1][2], F.R[2][2])
    nearest = min(box_low(world[n], rig.sizes[n], zF) for n in rig.torso_parts) - dot(F.p, zF)
    # 7-8: the hips off the wall and as low as the arms are long, the hands on
    # the lip (PoseRig.ledgeHang), then the pull-up's lift.
    H, fit.targets = ledge_hang(rig, s0, nearest, fit.extra, fit.free, late)
    fit.H = add(H, (0.0, LEDGE["PullLift"] * s * progress, 0.0))
    return fit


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


def recoil_impulse(dt=1 / 240):
    """The Spring.impulse that peaks the Downed recoil at r = 1 (B3) when the
    spring is stepped dt at a time: it is linear, so 1 over a unit kick's peak."""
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
        # Full aim weight: pitch on shoulderR.x (B3), yaw about F's vertical (D6).
        pitch, yaw = st["aim"]
        p["shoulderR"][0] += clamp(pitch, DOWNED["AimPitchMin"], DOWNED["AimPitchMax"])
        p[AIM_YAW] += clamp(yaw, -DOWNED["AimYaw"], DOWNED["AimYaw"])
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
    if "twist" in st:
        p[TWIST] = st["twist"]
    if "slope" in st:
        # The ground's own slope turns the whole frame, floor and all, so what is
        # left to check in it is what the chest gives back.
        p["waist"][0] -= SLIDE_CFG["SlopeChest"] * st["slope"]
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
SLIDE_KEYS = ("Slide", "SlideOneHand")
HEAL_KEYS = ("HealKneel", "HealStand", "HealFriend")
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
    shoulders, wanted = {}, {}
    for side in fit.sides:
        shoulders[side] = pt(iF, shoulder_at(rig, world, side))
        W = list(fit.targets[side])
        if st.get("scrabble") == side:
            W[0] += math.copysign(LEDGE["ScrabbleShift"], W[0]) * st.get("shift", 1.0)
            W[1] += LEDGE["ScrabbleLift"]
        if st.get("final"):
            W[1] += 0.03 * st["final"]
        wanted[side] = tuple(W)
    reached = ledge_targets(rig, shoulders, wanted, rig.s)
    targets, overrides, phis = {}, {}, {}
    for side in fit.sides:
        S, W = shoulders[side], reached[side]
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


def check_floor(rep, sc, label, world, extra, lift):
    """Check 2: torso and head resting on the floor, limbs within the dip.
    `lift` is the Charger slam's lift (0-1) while its cycle is before the
    impact, else None. The slam lifts the body by SlamLift * lift * s on
    purpose, so then the torso may rise that much plus 0.3 (what the slam's
    trunk and hip swing add), and no more. That bound moves with SlamLift
    itself, so it cannot catch a mistyped SlamLift on its own: a 50% slip
    passes every sample, and only a gross one (8) fails, on the samples that
    land just after the impact, where the plain band holds again."""
    rig, fy = sc.rig, sc.floor_y
    low_t = min(lo_y(world[n], rig.sizes[n]) for n in rig.torso_parts) - fy
    top = 0.06 if lift is None else 0.06 + CHARGER_CFG["SlamLift"] * lift * rig.s + 0.3
    if low_t < 0.02 - extra - EPS or low_t > top + extra + EPS:
        rep.fail(sc.key, rig, label, 2, "torso/head lowest corner %.3f above the floor (want 0.02-%.2f%s)"
                 % (low_t, top, " +-%.2f" % extra if extra else ""))
    for n in rig.limbs:
        low = lo_y(world[n], rig.sizes[n]) - fy
        if low < -rig.dip - extra - EPS:
            rep.fail(sc.key, rig, label, 2, "%s %.3f below the floor (limit %.2f)" % (n, -low, rig.dip + extra))
    chest = lo_y(world[rig.chest_part], rig.sizes[rig.chest_part]) - fy
    if lift is None and chest > 0.6 + extra:
        rep.fail(sc.key, rig, label, 2, "chest floats %.3f above the floor (limit %.2f)" % (chest, 0.6 + extra))
    return low_t


def check_standing(rep, sc, label, world, extra):
    """Check 3: no part below the limb dip, the torso and head included."""
    rig = sc.rig
    for j in rig.order:
        low = lo_y(world[j.child], rig.sizes[j.child]) - sc.floor_y
        if low < -rig.dip - extra - EPS:
            rep.fail(sc.key, rig, label, 3, "%s %.3f below the floor (limit %.2f)" % (j.child, -low,
                                                                                    rig.dip + extra))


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


SLIDE_HIPS = 1.1  # a slide's hip centre, at most this high (2.0 standing), times the rig's scale
SLIDE_LEG = 1.2  # its front foot at least this far ahead of the hips, legs turned to the side and all
SLIDE_FOOT = 0.75  # and its sole at most this high
SLIDE_HEAD = 4.0  # the crown at most this high (5.2 standing)
SLIDE_HAND = 0.5  # the hands at least this high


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
        rep.worst("ChargerCarry %s hips off the Charger's chest front, either way" % rig.name, abs(ahead))
        # Both ways: "within 1.0 of the front plane" also fails a body hung
        # behind it (a sign slip in CarryPelvis.z), not only one too far ahead.
        if abs(ahead) > 1.0 + extra:
            rep.fail(key, rig, label, 7, "hip centre %+.3f off the Charger's chest front (in front +; limit 1.0 "
                                         "either way)" % ahead)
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
    elif key in SLIDE_KEYS:
        s = rig.s
        hips = hip_centre(rig, world)
        foot = local_of(end_of(rig, world, rig.foot["R"]), sc.F)
        lead = local_of(hips, sc.F)[2] - foot[2]
        crown = hi_y(world["Head"], rig.sizes["Head"]) - sc.floor_y
        hands = min(end_of(rig, world, rig.hand[side])[1] for side in "RL") - sc.floor_y
        rep.worst("%s %s hips up" % (key, rig.name), hips[1] - sc.floor_y)
        rep.worst("%s %s front foot ahead of the hips" % (key, rig.name), lead, larger=False)
        rep.worst("%s %s crown up" % (key, rig.name), crown)
        for what, value, limit, over in (("hips %.3f up", hips[1] - sc.floor_y, SLIDE_HIPS * s, True),
                                         ("front foot %.3f ahead of the hips", lead, SLIDE_LEG * s, False),
                                         ("front sole %.3f up", foot[1], SLIDE_FOOT * s, True),
                                         ("crown %.3f up", crown, SLIDE_HEAD * s, True),
                                         ("a hand %.3f up", hands, SLIDE_HAND * s, False)):
            if (value > limit + extra) if over else (value < limit - extra):
                rep.fail(key, rig, label, 7, (what + " (%s %.2f)") % (value, "at most" if over else "at least", limit))
    elif key == "Downed" and not (st.get("reload") or st.get("revive")):
        # The pistol is lowered on purpose to reload and while being revived (no
        # shots then). A weakening survivor still shoots until the bleed-out,
        # so the weakening samples are held to the aim like the rest.
        end = end_of(rig, world, rig.hand["R"])
        eye = (sc.hrp.p[0], sc.floor_y + 1.9, sc.hrp.p[2])
        d = length(sub(end, eye))
        if "aim" in st and st["aim"][1] != 0:
            # Aimed off to one side (D6's yaw samples): the arm now turns about
            # the vertical, so the hand swings round the shoulder, away from
            # the tracer origin on the right, by design: the hand follows the
            # yaw. These samples are held to the forearm clause below; the 1.6
            # distance is reported, not gated, which the lead signed off
            # (2026-12-21). Gated, it could never pass: at yaw 25 the hand is
            # 2.1-2.3 from the origin whatever AimPitchMax is.
            rep.worst("Downed %s pistol hand to the tracer origin, aimed to a side (report only)" % rig.name, d)
        else:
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


def face_twist(cf, F):
    """Degrees the box at `cf` is turned about its own long axis (its Y) away
    from square-on to the wall (F's Z): both Z axes laid square to that long
    axis, the angle between them folded into 0-45, since a box looks the same
    after a quarter turn about its length."""
    a = vrot(cf, (0.0, 1.0, 0.0))
    wall = vrot(F, (0.0, 0.0, 1.0))
    flat = sub(wall, scale(a, dot(wall, a)))
    if length(flat) < 1e-6:
        return 0.0
    flat = unit(flat)
    z = vrot(cf, (0.0, 0.0, 1.0))
    turn = abs(math.degrees(math.atan2(dot(cross(flat, z), a), dot(flat, z)))) % 90.0
    return min(turn, 90.0 - turn)


def check_grip(rep, sc, label, world, extras):
    """Check 4's rest clauses, which hold for any build: each gripping hand ends
    AT the lip, with its arm against the wall and not hovering off it; the body
    hangs from its arms with its chest, or whatever sticks out furthest,
    against the wall."""
    rig, fit = sc.rig, sc.ledge
    iF, zF = inv(sc.F), (sc.F.R[0][2], sc.F.R[1][2], sc.F.R[2][2])
    off = dot(sc.F.p, zF)

    def bad(text):
        rep.fail(sc.key, rig, label, 4, text)

    for side, (S, W) in extras["targets"].items():
        hand = rig.hand[side]
        # Where the hand is, not where it was sent.
        low = pt(iF, end_of(rig, world, hand))[1]
        rep.worst("ledge %s hand end above the lip" % rig.name, low, larger=False)
        if low < -0.1:
            bad("%s hand ends %.2f below the lip (limit 0.10)" % (side, -low))
        if not fit.free:
            # The hand, or a forearm thicker than it: that is what rests there.
            gap = min(box_low(world[n], rig.sizes[n], zF) for n in (hand, rig.names["lower"][side])) - off
            limit = 0.12 if sc.progress == 0 else 0.25
            rep.worst("ledge %s arm off the wall" % rig.name, gap)
            if gap > limit:
                bad("%s arm %.2f off the wall (limit %.2f)" % (side, gap, limit))
        if sc.progress == 0:
            rise, reach = W[1] - S[1], rig.ik[side]["reach"]
            rep.worst("ledge %s arm raised, share of its reach" % rig.name, rise / reach, larger=False)
            if rise < 0.6 * reach:
                bad("%s shoulder only %.2f below the grip (reach %.2f; at least 0.6 of it)" % (side, rise, reach))
    if not (fit.free or sc.late):
        gap = min(box_low(world[n], rig.sizes[n], zF) for n in rig.torso_parts) - off
        rep.worst("ledge %s chest off the wall" % rig.name, gap)
        if not 0.1 <= gap <= 0.3:
            bad("the trunk hangs %.2f off the wall (0.10-0.30)" % gap)


def check_ledge(rep, sc, label, world, extras, extra):
    """Check 4: hands on their targets, nothing in the wall below the lip, the
    grip and the hang themselves (check_grip, at rest), the head no higher than
    the block rig's limit for this grip. The forearm and hand twist is measured
    and reported, not gated (see below)."""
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
    if extra == 0:
        check_grip(rep, sc, label, world, extras)
        # D2 also asked for the gripping forearm and hand boxes to twist less
        # than 2 degrees about their own long axis. The lead signed that clause
        # off as report only (2026-12-21): it cannot be met by construction.
        # The hinge rule turns the arm about its elbow hinge alone (roll about
        # the hinge is exactly 0), so the boxes' faces follow the elbow pole,
        # which leans back off the wall (PoleBack 0.4 against PoleOut 1 is
        # about 22 degrees; up to 27 measured on the late grip), and no pole
        # value gets every sample under 2 (the reviews found PoleBack 0 still
        # 9-15 off on the pull-up). Check 4's depth into the wall is the part
        # that matters, and it gates above.
        twist = max(face_twist(world[n], sc.F) for side in extras["targets"]
                    for n in {rig.names["lower"][side], rig.hand[side]})
        rep.worst("ledge %s forearm/hand twist off square to the wall, degrees (D2, report only)" % rig.name,
                  twist)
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
    # These limits are for a head about the block's size on arms about the
    # block's length. How high an odd build's head comes is how long its arms
    # are; check_grip's share of the reach is what answers for those.
    if not rig.odd and top > limit + extra:
        rep.fail(sc.key, rig, label, 4, "head top %+.3f against the lip (%s limit %+.2f)" % (top, what, limit))


def run_sample(rep, sc, label, t, st, extra):
    pose, T, world, extras = sample(sc, t, st)
    rep.samples += 1
    lift = None
    if sc.key == "ChargerPummel":
        c = st["slam"] if "slam" in st else (slam_cycle(t) if t is not None else None)
        if c is not None and c < CHARGER_CFG["SlamImpactAt"]:
            lift = slam_lift(c)
    if sc.anchor == "floor":
        check_floor(rep, sc, label, world, extra, lift)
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
    breathing and the writhe. The Downed aim is sampled at every corner of its
    range, pitch low, level and high crossed with yaw left, ahead and right
    (D6), each at the recoil's peak."""
    key, out = sc.key, []
    if key == "Downed":
        for pitch in (DOWNED["AimPitchMin"], 0.0, DOWNED["AimPitchMax"]):
            for yaw in (-DOWNED["AimYaw"], 0.0, DOWNED["AimYaw"]):
                out.append(("aim pitch %+.0f yaw %+.0f, peak recoil" % (pitch, yaw), 0.0,
                            {"aim": (pitch, yaw), "recoil": 1.0}))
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
    if key in SLIDE_KEYS:
        # Going to either side of where it faces, on the flat and on a ramp.
        for twist in (-SLIDE_CFG["TravelYaw"], 0.0, SLIDE_CFG["TravelYaw"]):
            for slope in (-SLIDE_CFG["SlopeMax"], 0.0, SLIDE_CFG["SlopeMax"]):
                out.append(("legs %+.0f, slope %+.0f" % (twist, slope), None, {"twist": twist, "slope": slope}))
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
    # The slide: in from the run, out to it, and whatever catches a slider.
    for k in SLIDE_KEYS:
        rows.append(("upright -> %s" % k, "upright", k, B["ToSlide"], None, 0, "smoothstep", None, False))
        rows.append(("%s -> released" % k, k, "released", B["SlideUp"], None, 0, "smoothstep", None, False))
        rows.append(("%s -> Downed" % k, k, "Downed", B["PoseToDowned"], None, 0, "smoothstep", None, True))
        rows.append(("%s -> Corpse" % k, k, "Corpse", B["ToCorpse"], None, 0, "smoothstep", None, True))
    # A medkit: down on a knee or bent over it, up again, and whatever catches somebody at it.
    for k in HEAL_KEYS:
        rows.append(("upright -> %s" % k, "upright", k, B["ToHeal"], None, 0, "smoothstep", None, False))
        rows.append(("%s -> released" % k, k, "released", B["HealUp"], None, 0, "smoothstep", None, False))
        rows.append(("%s -> Downed" % k, k, "Downed", B["Retarget"], None, 0, "smoothstep", None, True))
        rows.append(("%s -> Corpse" % k, k, "Corpse", B["ToCorpse"], None, 0, "smoothstep", None, True))
        rows += [("%s -> %s" % (k, r[2]), k) + r[2:] for r in list(rows)
                 if r[1] == "upright" and r[2] in PIN_KEYS + ("Ledge",)]
    rows.append(("HealKneel -> HealStand", "HealKneel", "HealStand", B["ToHeal"], None, 0, "smoothstep", None, False))
    rows.append(("HealStand -> HealKneel", "HealStand", "HealKneel", B["ToHeal"], None, 0, "smoothstep", None, False))
    rows.append(("Slide -> SlideOneHand", "Slide", "SlideOneHand", B["Retarget"], None, 0, "smoothstep", None, False))
    rows.append(("SlideOneHand -> Slide", "SlideOneHand", "Slide", B["Retarget"], None, 0, "smoothstep", None, False))
    rows += [("Slide -> %s" % r[2], "Slide") + r[2:] for r in list(rows)
             if r[1] == "upright" and r[2] in PIN_KEYS + ("Ledge",)]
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
        self.corpses = {}

    def scene(self, key):
        if key not in self.scenes:
            self.scenes[key] = Scene(self.rig, key)
        return self.scenes[key]

    def written(self, key):
        """The Transforms a settled pose writes, relative to its own root."""
        if key in ("upright", "released"):
            return {}
        return sample(self.scene(key), None, {})[1]

    def corpse_after(self, key):
        """(root, frame, fitted pose) of the Corpse a body posed as `key` dies
        into (A10): frozen in the frame it was posed in when that frame lay on
        the floor (a floor or root pose, its partner yaw and all), else, for a
        body posed off the floor (the ledge, the carry), on the floor under its
        root, as SurvivorPoseController's startCorpse does it."""
        if key not in self.corpses:
            rig, sc = self.rig, self.scene(key)
            hrp = sc.hrp
            F = sc.F if sc.anchor in ("floor", "root") else floor_frame(hrp, sc.floor_y, yaw_of(hrp))
            pose = compile_pose(POSES["Corpse"], rig.kind)
            pose["pelvis"][1] = floor_fit(rig, pose, F, hrp, sc.floor_y, False)
            self.corpses[key] = (hrp, F, pose)
        return self.corpses[key]


def blend_value(frm, via, to, w, via_at, ease, ease_b, joint):
    a = frm.get(joint, IDENTITY)
    b = to.get(joint, IDENTITY)
    if via is not None:
        v = via.get(joint, IDENTITY)
        if w < via_at:
            return lerp_cf(a, v, EASES[ease](w / via_at))
        return lerp_cf(v, b, EASES[ease_b]((w - via_at) / (1 - via_at)))
    return lerp_cf(a, b, EASES[ease](w))


def settled(pose, g):
    """A pose with the landing settle at g (A7): the trunk and pelvis offsets."""
    p = copy_pose(pose)
    p["trunk"][0] += BLEND["SettleTrunk"] * g
    p["pelvis"][1] += BLEND["SettlePelvis"] * g
    return p


# Below this a target's depth under the lift's line is float noise (the floor
# fit puts a clamped limb exactly on it): SurvivorPoseController.REST_SINK_NOISE.
REST_SINK_NOISE = 1e-6


def lowest_point(rig, world):
    """The lowest box corner of every body part but the root, as PoseRig.lowest."""
    return min(lo_y(world[j.child], rig.sizes[j.child]) for j in rig.order)


def rest_sink(rig, rest_T, hrp, floor_y):
    """SurvivorPoseController.measureRestSink: how far the target pose, at rest
    (no motion, no settle), sinks below the line the lift holds a blend to
    (LimbDip under the floor). The lift's floor is lowered by it, so a blend is
    never held above where its own pose rests: the lead's floor rule for D5,
    min(floorY, the pose's lowest point + LimbDip). None (a release, or a pose
    that leaves the root to the Animator) sinks 0. On this flat floor every
    fitted target sinks 0; only a pose resting below the floor would not."""
    if rest_T is None:
        return 0.0
    sink = floor_y - rig.dip - lowest_point(rig, fk(rig, rest_T, hrp))
    return sink if sink > REST_SINK_NOISE else 0.0


def transition_frames(tr, row, fractions):
    """The bodies a row passes through, (fraction, world frames, floor y, how
    far the lift raised it), each blended joint by joint and then lifted off
    the floor by liftToFloor, as the controller does every frame of a blend
    (D5), against the floor lowered by the target's own rest depth (rest_sink).
    The landing settle rides on the target at its full height for the whole
    blend and only decays once the blend is over (SurvivorPoseController starts
    its clock at the blend's end)."""
    label, frm, to, dur, via_key, via_at, ease, ease_b, settles = row
    rig = tr.rig
    floor_y = 0.0
    g = 1.0 if settles else 0.0
    standing = at(0.0, rig.stand, 0.0)
    if to in ("upright", "released"):
        hrp, F_floor = standing, floor_frame(standing, floor_y, 0.0)
        to_T, rest_T = {}, None
    elif to == "Corpse" and frm not in ("upright", "released"):
        hrp, F_floor, pose = tr.corpse_after(frm)
        to_T = solve(rig, settled(pose, g), F_floor, hrp)
        rest_T = solve(rig, pose, F_floor, hrp)
    else:
        to_sc = tr.scene(to)
        hrp, F_floor = to_sc.hrp, to_sc.F
        if to_sc.anchor in ("ledge", "carry"):
            F_floor = floor_frame(hrp, floor_y, yaw_of(hrp))
        to_T = sample(to_sc, None, {"settle": g} if settles else {})[1]
        rest_T = None if POSES[to]["mask"] == "upper" else sample(to_sc, None, {})[1]
    floor = floor_y - rest_sink(rig, rest_T, hrp, floor_y)
    from_T = tr.written(frm)
    via_T = None
    if via_key:
        vsc = Scene(rig, via_key)
        vpose = copy_pose(vsc.pose)
        vpose["pelvis"][1] = floor_fit(rig, vpose, F_floor, hrp, floor_y, True)
        via_T = solve(rig, vpose, F_floor, hrp)
    frames = []
    joints = [j.child for j in rig.order]
    for frac in fractions:
        out = {j: blend_value(from_T, via_T, to_T, frac, via_at, ease, ease_b, j) for j in joints}
        lift = max(0.0, floor - rig.dip - lowest_point(rig, fk(rig, out, hrp)))
        out = lift_to_floor(rig, out, hrp, floor)
        frames.append((frac, fk(rig, out, hrp), floor_y, lift))
    return frames


def check_transitions(rep, rig):
    """Check 9: six samples per B4 row (and the via moment), each lifted by
    liftToFloor; nothing may then sink deeper than the limb dip (D5). The lift
    makes that hold by construction, so how far each row had to be lifted (how
    far its plain blend would have sunk, and so how far it floats over a
    straight-line blend) is reported too, for the rows that lift at all."""
    tr = Transitioner(rig)
    worst = 0.0
    for row in transition_rows():
        fractions = [k / 6 for k in range(1, 7)]
        if row[4]:
            fractions = sorted(set(fractions + [row[5]]))
        row_lift = 0.0
        for frac, world, fy, lift in transition_frames(tr, row, fractions):
            rep.samples += 1
            row_lift = max(row_lift, lift)
            low = min(lo_y(cf, rig.sizes[n]) for n, cf in world.items() if n != ROOT_PART) - fy
            worst = min(worst, low)
            if low < -rig.dip - EPS:
                rep.fail(row[0], rig, "w=%.2f" % frac, 9, "%.3f below the floor after the lift (limit %.2f)"
                         % (-low, rig.dip))
        if row_lift > 0.001:
            rep.keep("transition %s %s: largest lift (report only)" % (rig.name, row[0]), row_lift)
    rep.worst("transitions %s deepest below the floor" % rig.name, -worst)


# ── the wall fold, synthetic (check 10) ─────────────────────────────────────


# The walls of check 10, each (side, distance from the hip centre): +1 in front
# of the body (F's -Z, past the feet), -1 behind it (past the head). D4 adds the
# two corners to spec C1's four single walls.
FOLD_CASES = (
    ("wall in front at 1.0", ((1.0, 1.0),)),
    ("wall in front at 1.6", ((1.0, 1.6),)),
    ("wall behind at 1.0", ((-1.0, 1.0),)),
    ("wall behind at 1.6", ((-1.0, 1.6),)),
    ("corner, in front 1.0 and behind 1.6", ((1.0, 1.0), (-1.0, 1.6))),
    ("corner, in front 1.6 and behind 1.0", ((1.0, 1.6), (-1.0, 1.0))),
)
FOOT_CAP = 1.2  # D4: a folded body's foot ends stay this low (studs above the floor)

# The two corners are measured and printed but do not gate: the lead's call
# (2026-12-21), after the fix round showed them impossible under D4's own rules.
# "Corner" here is walls in front AND behind, a corridor 2.6 studs wide; the
# downed body lies 4.3 (R15) to 4.6 (R6) studs long from feet to crown, and D4
# forbids the one thing that would shorten it enough, sitting the trunk up. With
# both rays hitting there is no room to slide either way, so only the knees, the
# thighs and the chin can fold, and the head or a leg stays 0.9-1.6 inside a
# wall. Under D4 a corridor passes only from 5.1 studs wide (R15) or 5.6 (R6).
# On R6 the two corridors also break the 1.2-stud foot cap (the feet end about
# 2.1 and 1.7 up): the Downed r6_hipR of 36 cures the four single walls' foot
# caps, not these, which are reported with the rest of the corridor measures.
# Should D4 ever allow a trunk sit-up for a blocked head, gate these again.
FOLD_REPORT_ONLY = frozenset(label for label, walls in FOLD_CASES if len(walls) > 1)


class FoldSample:
    pass


def fold_scene(sc, walls):
    """A floor scene beside synthetic walls, slid and folded as the controller
    does it: the two rays from the hip centre of the fitted body at rest (A5;
    the rest hip, so the slide never moves the next probe's origin), wallFold,
    the pelvis shifted along Z, then the floor fit run again on the folded pose
    (D4.6)."""
    rig, s = sc.rig, sc.rig.s
    pel = sc.pose["pelvis"]
    hip = pt(sc.F, (pel[0] * s, pel[1] * s, pel[2] * s))
    ahead = unit((-sc.F.R[0][2], 0.0, -sc.F.R[2][2]))
    fs = FoldSample()
    fs.boxes, fs.faces = [], []
    for sign, dist in walls:
        n = scale(ahead, sign)
        centre = add((hip[0], sc.floor_y + 4.0, hip[2]), scale(n, dist + 1.0))
        fs.boxes.append(Box(look_at(centre, add(centre, n)), (12.0, 8.0, 2.0)))
        fs.faces.append((add(hip, scale(n, dist)), n))
    # As long as the runtime's (SurvivorPoseFit): SlideMax past the overlap
    # they measure, so wallFold also sees a wall the slide could run into.
    reach = (FIT["FoldMargin"] + FIT["SlideMax"]) * s
    hit = raycast((hip[0], sc.floor_y + 0.5 * s, hip[2]), scale(ahead, rig.leg_len + reach), fs.boxes)
    hit2 = raycast((hip[0], sc.floor_y + 0.8 * s, hip[2]), scale(ahead, -(rig.torso_len + reach)), fs.boxes)
    fs.front, fs.back = (hit[0] if hit else None), (hit2[0] if hit2 else None)
    pose, shift = wall_fold(rig, sc.pose, fs.front, fs.back, s)
    fs.slide = shift * s
    pose["pelvis"][2] += shift
    pose["pelvis"][1] = floor_fit(rig, pose, sc.F, sc.hrp, sc.floor_y, False)
    fs.pose = pose
    fs.world = fk(rig, solve(rig, pose, sc.F, sc.hrp), sc.hrp)
    return fs


def fold_measures(sc, fs):
    """(deepest corner of the torso, head or a foot past any wall face, who,
    torso/head lowest corner, lowest limb, highest foot end), heights from the
    floor. An R6 leg's foot is the bottom face of the leg."""
    rig, world = sc.rig, fs.world
    worst, who = 0.0, None
    for name in list(rig.torso_parts) + [rig.foot["R"], rig.foot["L"]]:
        pts_ = corners(world[name], rig.sizes[name])
        if name in (rig.foot["R"], rig.foot["L"]) and rig.kind == "R6":
            sx, sy, sz = rig.sizes[name]
            pts_ = [pt(world[name], (x, -sy / 2, z)) for x in (-sx / 2, sx / 2) for z in (-sz / 2, sz / 2)]
        for c in pts_:
            for face, n in fs.faces:
                d = dot(sub(c, face), n)
                if d > worst:
                    worst, who = d, name
    low_t = min(lo_y(world[n], rig.sizes[n]) for n in rig.torso_parts) - sc.floor_y
    low_l = min(lo_y(world[n], rig.sizes[n]) for n in rig.limbs) - sc.floor_y
    feet = max(end_of(rig, world, rig.foot[sd])[1] for sd in "RL") - sc.floor_y
    return worst, who, low_t, low_l, feet


def check_wall_fold(rep, rig):
    """Check 10: Downed beside each single wall, slid, folded and refitted
    (D4): no torso, head or foot more than 0.15 inside a wall; then check 2's
    floor bands on the folded body (torso/head lowest corner 0.02-0.06 above
    the floor, no limb deeper than the limb dip) and its foot ends at most
    FOOT_CAP up. The two corridor cases go through the same fold and the same
    measures but are only reported (FOLD_REPORT_ONLY says why). Skipped when
    Flags.WallFold is off, as the game skips it."""
    if not FLAGS["WallFold"]:
        rep.notes.append("check 10 skipped: SurvivorPoseConfig.Flags.WallFold is false")
        return
    sc = Scene(rig, "Downed")
    for label, walls in FOLD_CASES:
        fs = fold_scene(sc, walls)
        depth, who, low_t, low_l, feet = fold_measures(sc, fs)
        if label in FOLD_REPORT_ONLY:
            rep.keep("wall fold %s %s: slide, depth, torso low, limb low, feet (report only, %s)"
                     % (rig.name, label, who or "nothing in a wall"), (fs.slide, depth, low_t, low_l, feet))
            continue
        rep.samples += 1
        rep.keep("wall fold %s %s: slide, depth, torso low, limb low, feet" % (rig.name, label),
                 (fs.slide, depth, low_t, low_l, feet))
        rep.worst("wall fold %s deepest" % rig.name, depth)
        how = "slid %+.2f, knees %.0f/%.0f, hips %.0f/%.0f, neck %.0f" % (
            fs.slide, fs.pose["kneeR"], fs.pose["kneeL"], fs.pose["hipR"][0], fs.pose["hipL"][0],
            fs.pose["neck"][0])
        if depth > 0.15:
            rep.fail("Downed", rig, label, 10, "%s %.3f inside a wall after the slide and fold (limit 0.15; %s)"
                     % (who, depth, how))
        if low_t < 0.02 - EPS or low_t > 0.06 + EPS:
            rep.fail("Downed", rig, label, 10, "torso/head lowest corner %.3f above the floor after the fold "
                                               "(want 0.02-0.06; %s)" % (low_t, how))
        if low_l < -rig.dip - EPS:
            rep.fail("Downed", rig, label, 10, "a limb %.3f below the floor after the fold (limit %.2f; %s)"
                     % (-low_l, rig.dip, how))
        if feet > FOOT_CAP + EPS:
            rep.fail("Downed", rig, label, 10, "a foot end %.3f above the floor after the fold (cap %.1f; %s)"
                     % (feet, FOOT_CAP, how))


def fold_info(rep, rig):
    """Not gating (check 10 is the downed body's, spec C1): the same walls for
    the Corpse, which the controller also slides and folds once, at the freeze
    (A10)."""
    if not FLAGS["WallFold"]:
        return
    sc = Scene(rig, "Corpse")
    for label, walls in FOLD_CASES:
        fs = fold_scene(sc, walls)
        depth, who, low_t, low_l, feet = fold_measures(sc, fs)
        rep.keep("corpse fold %s %s: slide, depth, torso low, limb low, feet (report only)" % (rig.name, label),
                 (fs.slide, depth, low_t, low_l, feet))


# ── the solver's own promises (A4 "Behaviour") ──────────────────────────────


def check_solver(rep, rigs):
    """A4: at rest every Transform is the identity on a standard rig, and R6's
    quarter-turned bases and R15's square ones give the same pose. Run on the
    built-in tables only (their `builtin` flag, not their name: a Studio dump
    may be called anything, and a real avatar's hips need not sit exactly 2 s
    up, so identity at rest is not a promise about it). A failure here is a bug
    in this port, not in the config."""
    for x, y, z in ((10, 20, 30), (-62, 18, 7), (150, -40, 95)):
        a, b = angles(x, y, z), ang(x, y, z)
        if max(abs(a.R[i][j] - b.R[i][j]) for i in range(3) for j in range(3)) > 1e-12:
            rep.fail("solver", rigs[0], "angles", 0, "angles() disagrees with modelkit.ang")
    for rig in rigs:
        if not rig.builtin:
            continue
        hrp = at(0.0, rig.stand, 0.0)
        pose = compile_pose({}, rig.kind)
        T = solve(rig, pose, floor_frame(hrp, 0.0, 0.0), hrp)
        for n, cf in T.items():
            err = max([abs(cf.R[i][j] - (1.0 if i == j else 0.0)) for i in range(3) for j in range(3)]
                      + [abs(v) for v in cf.p])
            if err > 1e-9:
                rep.fail("solver", rig, "rest", 0, "%s Transform is not the identity at rest (%.2g off)" % (n, err))
    by_kind = {r.kind: r for r in rigs if r.builtin}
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
        fold_info(rep, rig)
    if all(rig.builtin for rig in rigs):
        for spec in LEDGE_RIGS:
            rig = Rig(spec)
            for label, key, kw in ledge_variants():
                sc = Scene(rig, key, **kw)
                sc.label = label
                check_scene(rep, sc, label + " ")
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
        rigs_text = ("block R6 and R15 (R15 knee and ankle rows approximate), the ledge on %d other builds"
                     % len(LEDGE_RIGS))
    else:
        bits = []
        rigs_text = ", ".join(rig_names)
    skipped = "" if FLAGS["WallFold"] else " (check 10 skipped: Flags.WallFold is off)"
    # Say so in the one line too, so a reader of the default run knows these
    # measures pass by the lead's sign-off rather than by holding.
    ungated = (["corridor folds"] if FLAGS["WallFold"] else []) + ["D2 twist", "D6 side-aim hand"]
    report_only = "; reported, not gated: %s (--verbose)" % ", ".join(ungated)
    return ("pose previz: %d poses on %s, %d samples, checks 1-10 hold%s%s in %.1f s%s"
            % (len(POSES), rigs_text, rep.samples, (" (" + ", ".join(bits) + ")") if bits else "", skipped,
               seconds, report_only))


# ── golden lines (spec C2) ──────────────────────────────────────────────────


# The cross-check's probe poses, test-only (never in the config): on the
# standard rigs no configured pose makes the floor fit's limb-dip raise (A5 step
# 3) fire, so a bug there could not show in --compare. The first two make it
# fire. The third is turned the way a slide to the side is, which no pose at rest
# is. studio-scripts/PoseSelfTest.lua carries the same three tables.
PROBE_POSES = {
    "ProbeLegDown": {"anchor": "floor", "mask": "full", "face": "root", "pelvis": (0.0, 0.6, 0.2),
                     "trunk": (88.0, 0.0, 0.0), "hipR": (-88.0, 0.0, 0.0)},
    "ProbeLowStand": {"anchor": "root", "mask": "full", "face": "root", "pelvis": (0.0, 1.3, 0.0)},
    "ProbeTwist": {"anchor": "root", "mask": "full", "face": "root", "arms": "holdR", "twist": 40.0,
                   "pelvis": (0.0, 1.4, 0.2), "trunk": (30.0, 0.0, 0.0), "waist": (-10.0, 0.0, 0.0),
                   "shoulderR": (60.0, 0.0, 0.0), "shoulderL": (20.0, 0.0, -30.0)},
}


def golden_raw(key):
    return POSES[key] if key in POSES else PROBE_POSES[key]


def golden_points(rig, key):
    """PoseSelfTest's procedure: compile, F at (root X, floorY, root Z) with
    yaw 0, floorFit (floor) or the raise-only clamp (root), solve, fk; points
    relative to (root X, floorY, root Z). pelvis is the hip centre. A ledge pose
    hangs at rest from a wall 1.2 in front (its goldenLedge)."""
    raw = golden_raw(key)
    if raw["anchor"] == "ledge":
        sc = Scene(rig, key, gap=1.2)
        world, hrp = sample(sc, None, {})[2], sc.hrp
    else:
        pose = compile_pose(raw, rig.kind)
        hrp = at(0.0, rig.stand, 0.0)
        floor_y = hrp.p[1] - rig.stand
        F = at(hrp.p[0], floor_y, hrp.p[2])
        pose["pelvis"][1] = floor_fit(rig, pose, F, hrp, floor_y, raw["anchor"] == "root")
        world = fk(rig, masked(rig, solve(rig, pose, F, hrp), raw["mask"]), hrp)
    base = (hrp.p[0], hrp.p[1] - rig.stand, hrp.p[2])
    return {
        "pelvis": sub(hip_centre(rig, world), base),
        "chest": sub(world[rig.chest_part].p, base),
        "head": sub(world["Head"].p, base),
        "handR": sub(end_of(rig, world, rig.hand["R"]), base),
        "footR": sub(end_of(rig, world, rig.foot["R"]), base),
    }


GOLDEN_POINTS = ("pelvis", "chest", "head", "handR", "footR")


def golden_keys():
    return sorted([k for k, raw in POSES.items() if raw["anchor"] != "carry"] + list(PROBE_POSES))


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
        if key not in POSES and key not in PROBE_POSES:
            print("  %s %s: no such pose in SurvivorPoseConfig (nor a probe)" % (key, rig_name))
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
    if sc.key in SLIDE_KEYS:
        # The hold stands in for the real one, and so does this for the gun.
        end = end_of(rig, world, rig.hand["R"])
        hold = mul(at(*end), ry(yaw_of(sc.hrp)))
        kit.part("V_gun", (0.22, 0.45, 2.6), mul(hold, at(0.0, 0.2, -0.5)), (30, 30, 34))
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


def render(out_dir, named, rigs, strips=False):
    """One sheet per pose; with no pose named, also the ledge's variants, the
    wall fold's cases and the transition strips (`strips` draws those beside
    named poses too)."""
    from modelkit import Kit, render_frames
    os.makedirs(out_dir, exist_ok=True)
    keys = named or list(POSES)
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
    if not named or "Downed" in named:
        # Check 10's cases, each seen from the body's left and above, with the
        # wall faces where the check puts them (drawn 3 studs tall so the body
        # stays in view), so a foot or a head left in a wall shows at a glance.
        frames = []
        for rig in rigs:
            sc = Scene(rig, "Downed")
            pel = sc.pose["pelvis"]
            hip = pt(sc.F, (pel[0] * rig.s, pel[1] * rig.s, pel[2] * rig.s))
            left = vrot(sc.F, (-1.0, 0.0, 0.0))
            look = (hip[0], sc.floor_y + 0.8, hip[2])
            cam = add(look, add(scale(left, 9.0), (0.0, 5.0, 0.0)))
            for label, walls in FOLD_CASES:
                fs = fold_scene(sc, walls)
                kit = scene_kit(sc, fs.world)
                for (face, n), b in zip(fs.faces, fs.boxes):
                    centre = add((face[0], sc.floor_y + 1.5, face[2]), scale(n, 0.5))
                    kit.part("wall", (12.0, 3.0, 1.0), look_at(centre, add(centre, n)), (120, 112, 104), "Concrete")
                depth, _, low_t, _, feet = fold_measures(sc, fs)
                short = "+".join("%s%.1f" % ("F" if sign > 0 else "B", dist) for sign, dist in walls)
                frames.append((kit, False, cam, look, 45, "%s wall %s: slid %+.1f, in %.2f, feet %.2f" % (
                    rig.kind, short, fs.slide, depth, feet)))
        path = os.path.join(out_dir, "wall_fold.png")
        render_frames(frames, path, cols=3, **dict(common, tile=(760, 440)))
        paths.append(path)
    if not named or any(POSES[k]["anchor"] == "ledge" for k in named):
        frames = []
        for rig in rigs:
            for label, key, kw in ledge_variants():
                sc = Scene(rig, key, **kw)
                world = sample(sc, None, {})[2]
                frames.append(views(sc, world, scene_kit(sc, world), "%s %s %s" % (key, label, rig.kind))[0])
        path = os.path.join(out_dir, "ledge_variants.png")
        render_frames(frames, path, cols=4, **common)
        paths.append(path)
    if not named:
        # The builds check 4 also hangs, two hands and one, from the drop side
        # and from the side, where a hand off the lip or the wall shows at once.
        frames = []
        for spec in LEDGE_RIGS:
            for label, key, kw in ledge_variants():
                if label in ("gap 1.2", "late grip"):
                    sc = Scene(Rig(spec), key, **kw)
                    world = sample(sc, None, {})[2]
                    frames += views(sc, world, scene_kit(sc, world), "%s %s" % (spec["name"], label))[:2]
        path = os.path.join(out_dir, "ledge_builds.png")
        render_frames(frames, path, cols=4, **common)
        paths.append(path)
    if named and not strips:
        return paths
    strip = ("upright -> Downed", "Downed -> released", "upright -> HunterPin", "ChargerCarry -> ChargerPummel",
             "Ledge -> pulled up", "upright -> Corpse", "SmokerDrag -> Corpse", "upright -> Slide",
             "Slide -> released")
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
            if row[2] == "Corpse" and row[1] in POSES:
                # The corpse lies in the frame the body died in (A10), not in
                # the Corpse scene's own: watch it from that body's left.
                turn = ry(yaw_of(tr.corpse_after(row[1])[1]))
            row_frames = transition_frames(tr, row, [k / 6 for k in range(1, 7)])
            pts_ = [c for _, world, _, _ in row_frames for n, cf in world.items() if n != ROOT_PART
                    for c in corners(cf, rig.sizes[n])]
            c = tuple((min(p[i] for p in pts_) + max(p[i] for p in pts_)) / 2 for i in range(3))
            span = max(max(p[i] for p in pts_) - min(p[i] for p in pts_) for i in range(3))
            cam = add(c, vrot(turn, (-(span * 1.35 + 4.5), 0.9, 0.01)))
            short = name.replace("Charger", "")
            for frac, world, fy, _ in row_frames:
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


# The options, each with the kind of value it takes (None for a plain switch).
OPTIONS = {"--verbose": None, "-v": None, "--golden": None, "--transitions": None, "--rig": "file",
           "--config": "file", "--compare": "file", "--render": "directory"}


def usage_error(message):
    """Stops on an option or argument this file does not know, with exit 2 and
    the usage. Ignoring it would quietly run the default checks instead, which
    is how a retired flag (--proposed) used to pass for a real run."""
    sys.stderr.write("pose_previz: %s\n\n%s\n" % (message, __doc__.strip().split("\n\nIt ports")[0]))
    sys.exit(2)


def parse_args(args):
    """({option: value, or True for a switch}, the pose names after --render).
    Pose names may follow --render anywhere after it; nothing else may stand
    on its own."""
    opts, names = {}, []
    i, rendering = 0, False
    while i < len(args):
        a = args[i]
        if a in ("-h", "--help"):
            print(__doc__.strip())
            sys.exit(0)
        if a in OPTIONS:
            kind = OPTIONS[a]
            if kind is None:
                opts[a] = True
                i += 1
                continue
            if i + 1 >= len(args) or args[i + 1].startswith("-"):
                usage_error("%s needs a %s" % (a, kind))
            opts[a] = args[i + 1]
            rendering = rendering or a == "--render"
            i += 2
            continue
        if a.startswith("-"):
            usage_error("unknown option %s" % a)
        if not rendering:
            usage_error("unexpected argument %s (pose names go after --render DIR)" % a)
        names.append(a)
        i += 1
    return opts, names


def main(argv):
    started = time.time()
    opts, names = parse_args(argv[1:])
    verbose = "--verbose" in opts or "-v" in opts
    config = opts.get("--config") or CONFIG_FILE
    try:
        bind(read_config(config))
    except (ConfigError, OSError, ValueError) as e:
        print("FAIL config [%s] check 1 (parse): %s" % (os.path.basename(config), e))
        return 1
    rig_file = opts.get("--rig")
    try:
        make_partners()
        if "--compare" in opts:
            return compare(opts["--compare"])
        rigs = [Rig(s) for s in load_rig_file(rig_file)] if rig_file else [Rig(BLOCK_R6), Rig(BLOCK_R15)]
    except (RigError, OSError, KeyError, TypeError, ValueError) as e:
        # A hand-edited or truncated dump: say what is wrong with it, no traceback.
        print("FAIL rig check 1 (parse): %s: %s" % (type(e).__name__, e))
        return 1
    if not rigs:
        print("FAIL rig check 1 (parse): no POSE_RIG line in %s" % rig_file)
        return 1
    if "--golden" in opts:
        for rig in rigs:
            for key in golden_keys():
                print(golden_line(rig, key))
        return 0
    if "--render" in opts:
        unknown = [k for k in names if k not in POSES]
        if unknown:
            sys.exit("no such pose: %s (poses: %s)" % (", ".join(unknown), ", ".join(POSES)))
        for path in render(opts["--render"], names, rigs, "--transitions" in opts):
            print("wrote", path)
        return 0
    rep = check_all(rigs)
    if rep.fails:
        print_fails(rep.fails)
        print("pose previz: %d failure(s) in %d samples" % (len(rep.fails), rep.samples))
        if verbose:
            print_numbers(rep)
        return 1
    print(summary(rep, rigs, time.time() - started))
    if verbose:
        print_numbers(rep)
        # SurvivorPoseSelect steps the recoil spring in fixed 1/240 s slices, so
        # its kick is the 240 Hz figure whatever the frame rate.
        print("  %-60s %.3f (at 60 Hz: %.3f)" % ("Downed recoil impulse for a peak of 1, 1/240 s steps",
                                               recoil_impulse(1 / 240), recoil_impulse(1 / 60)))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
