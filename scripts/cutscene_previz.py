#!/usr/bin/env python3
"""
cutscene_previz: the escape cutscene, checked and storyboarded from the same
numbers the game plays.

    python3 scripts/cutscene_previz.py
        checks the flight and the boarding: no jumps in the helicopter or in
        anybody boarding, the camera never underground, what each shot is about
        in frame, everybody given a place and sat down before the dust-off; the
        climb in (no hop higher than HopMaxRise, the feet over the sill and
        the head under the door's top), nobody faster than a sprint or nearer
        than two studs to anybody, no run through the Boarding camera's lens,
        and nobody walking, turning or sitting into somebody already sat or a
        bench; and the shot design:
        every cut (and under Reduce Motion every dip) keeps the helicopter
        facing the same way on screen and is never a jump cut, the opening cut
        is made under full black, the Sighting stays near enough to read
        through the finale's fog without its lens whipping round, and none of
        the approach, the hover, the descent and the dust-off is watched
        through the mast;
        and the mast: the rotor never passes through it nor lands beside it,
        and a stand-in mast never goes up beside the team or a camera. It
        checks an example frame in each layout the preview plays in (on a map
        with a Finale Beacon, and on one where it puts up a stand-in mast),
        boards every team size at doors 2, 4 and 6 studs up (and a teammate
        moving before their run, and one out past the Boarding camera),
        then sweeps the shot rules over every team bearing, both outbounds,
        two hovers, every inbound a built-up map can force, landing zones
        hemmed in round the team, a team the preview could not move to its
        mast, and masts 40 to 200 studs tall. Needs only Python 3.

    python3 scripts/cutscene_previz.py --animate cutscene.mp4 [--fps 10]
        renders the whole cutscene as a video from the same numbers: every
        frame drawn like the storyboard, with the opening dip and closing fade,
        the letterbox and the pilot's lines typed on as the game types them
        (needs numpy, pillow and ffmpeg; frames render on every core).

    python3 scripts/cutscene_previz.py --render storyboard.png
        also draws a storyboard of the key moments (needs numpy and pillow):
        a radio mast with its red lights, a four-player team boarding, and a lit
        light tower beside them for scale.

    --render and --animate draw both layouts: the Finale Beacon one to the
    path given, the stand-in one beside it with "_standin" added to the name.
    Add --layout beacon or --layout standin for just one.

It ports src/client/Effects/CutsceneTimeline.lua function for function (the
boarding's plan, climb, walk and sit among them), and from
CutsceneController.lua the stand-ins' run (planned again every frame until it
starts) and how it keeps the flight off the radio mast (where the stand-in
mast goes up, the landing zone, the ways in and out beside a Finale Beacon),
and reads CampaignConfig.Cutscene out of src/shared/Config/CampaignConfig.lua,
so what it checks and draws is what the game plays. Keep the port in step with
the Luau.
"""
import importlib.util
import math
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
from modelkit import CF, Kit, ang, at, mat_mul, mat_vec  # noqa: E402

# ── the config, read from the Luau ──────────────────────────────────────────


def read_cutscene():
    text = open(os.path.join(ROOT, "src", "shared", "Config", "CampaignConfig.lua")).read()
    start = text.index("CampaignConfig.Cutscene = table.freeze({")
    end = text.index("\n})", start)
    block = text[start:end]
    cut = {}
    for name, value in re.findall(r"^\t(\w+) = (-?[\d.]+),", block, re.M):
        cut[name] = float(value)
    cut["Shots"] = [
        (n, float(a), float(b))
        for n, a, b in re.findall(r'name = "(\w+)", from = ([\d.]+), to = ([\d.]+)', block)
    ]
    for name, value in re.findall(r'^\t(Pilot\w+) = "([^"]*)",', block, re.M):
        cut[name] = value
    return cut


CUT = read_cutscene()
SHOT = {name: (a, b) for name, a, b in CUT["Shots"]}

# ── vectors ─────────────────────────────────────────────────────────────────


def add(a, b):
    return [a[0] + b[0], a[1] + b[1], a[2] + b[2]]


def sub(a, b):
    return [a[0] - b[0], a[1] - b[1], a[2] - b[2]]


def mul(a, k):
    return [a[0] * k, a[1] * k, a[2] * k]


def dot(a, b):
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


def cross(a, b):
    return [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]]


def length(a):
    return math.sqrt(dot(a, a))


def unit(a):
    n = length(a)
    return [a[0] / n, a[1] / n, a[2] / n]


def lerp(a, b, k):
    return add(a, mul(sub(b, a), k))


UP = [0.0, 1.0, 0.0]


def flat(v):
    h = [v[0], 0.0, v[2]]
    if length(h) < 1e-4:
        return [0.0, 0.0, -1.0]
    return unit(h)


def look_at(pos, target):
    f = unit(sub(target, pos))
    r = unit(cross(f, UP))
    u = cross(r, f)
    return CF([[r[0], u[0], -f[0]], [r[1], u[1], -f[1]], [r[2], u[2], -f[2]]], pos)


def inverse(cf):
    rt = [[cf.R[j][i] for j in range(3)] for i in range(3)]
    p = mat_vec(rt, cf.p)
    return CF(rt, [-p[0], -p[1], -p[2]])


def rotate_y(v, degrees):
    c, s = math.cos(math.radians(degrees)), math.sin(math.radians(degrees))
    return [c * v[0] + s * v[2], v[1], -s * v[0] + c * v[2]]


def yaw_frame(position, yaw):
    """CFrame.new(position) * CFrame.Angles(0, yaw, 0), yaw in radians."""
    return at(*position) * ang(0, math.degrees(yaw), 0)


def yaw_of(direction):
    return math.atan2(-direction[0], -direction[2])


def turn_direction(frm, to, alpha):
    cosine = max(-1.0, min(1.0, dot(frm, to)))
    angle = math.acos(cosine)
    if angle < 1e-3:
        return to
    s = math.sin(angle)
    if s < 1e-3:
        return unit(lerp(frm, to, alpha))
    return add(mul(frm, math.sin((1 - alpha) * angle) / s), mul(to, math.sin(alpha * angle) / s))


# ── the timeline, ported ────────────────────────────────────────────────────


def clamp01(x):
    return max(0.0, min(1.0, x))


def smooth(x):
    x = clamp01(x)
    return x * x * (3 - 2 * x)


def ease_out(x):
    x = clamp01(x)
    return 1 - (1 - x) ** 3


def ease_in_out(x):
    x = clamp01(x)
    return 4 * x ** 3 if x < 0.5 else 1 - (-2 * x + 2) ** 3 / 2


def along(t, a, b):
    return clamp01((t - a) / (b - a))


def turn(frm, to, alpha):
    a = math.atan2(-frm[0], -frm[2])
    b = math.atan2(-to[0], -to[2])
    delta = (b - a + math.pi) % (2 * math.pi) - math.pi
    yaw = a + delta * clamp01(alpha)
    return [-math.sin(yaw), 0.0, -math.cos(yaw)]


def body(position, forward, pitch, roll):
    """CFrame.lookAt(position, position + flat(forward)) * CFrame.Angles(pitch,
    0, 0) * CFrame.Angles(0, 0, roll), degrees, with the product written out:
    the checks fly hundreds of thousands of these, and the general matrix
    product made the run slow. The same matrix as look_at(...) * ang(pitch, 0,
    0) * ang(0, 0, roll) to within 1e-13."""
    f = flat(forward)
    r = unit(cross(f, UP))
    u = cross(r, f)
    cp, sp = math.cos(math.radians(pitch)), math.sin(math.radians(pitch))
    cr, sr = math.cos(math.radians(roll)), math.sin(math.radians(roll))
    # look_at's columns are r, u and -f; times Rx(pitch) * Rz(roll).
    c0 = [r[i] * cr + u[i] * cp * sr - f[i] * sp * sr for i in range(3)]
    c1 = [-r[i] * sr + u[i] * cp * cr - f[i] * sp * cr for i in range(3)]
    c2 = [-u[i] * sp - f[i] * cp for i in range(3)]
    return CF([[c0[i], c1[i], c2[i]] for i in range(3)], position)


def shot_at(t):
    if t < CUT["Shots"][0][1]:
        return "Dip"
    for name, _, b in CUT["Shots"]:
        if t < b:
            return name
    return "Done"


def start_point(fr):
    return add(add(fr["lz"], mul(fr["inbound"], CUT["ApproachDistance"])), mul(UP, CUT["ApproachHeight"]))


def hover_point(fr):
    return add(fr["lz"], mul(UP, CUT["HoverHeight"]))


def parked_point(fr):
    return add(fr["lz"], mul(UP, fr["hover"]))


def lift_point(fr):
    return add(fr["lz"], mul(UP, CUT["LiftHeight"]))


def approach(fr, u):
    p0, p1 = start_point(fr), hover_point(fr)
    side = cross(fr["inbound"], UP)
    e = ease_out(u)
    position = add(lerp(p0, p1, e), mul(side, math.sin(math.pi * e) * CUT["ApproachCurve"]))
    travel = add(sub(p1, p0), mul(side, CUT["ApproachCurve"] * math.pi * math.cos(math.pi * e)))
    return position, flat(travel)


def face_team(fr):
    return flat(sub(fr["board"], hover_point(fr)))


def dust_off_run(fr, t):
    a, b = SHOT["DustOff"]
    accel = a + CUT["LiftSeconds"]
    u = (t - accel) / (b - accel)
    e = 0 if u <= 0 else u ** 3
    goal = add(add(fr["lz"], mul(fr["outbound"], CUT["FlyOutDistance"])), mul(UP, CUT["FlyOutClimb"]))
    return lerp(lift_point(fr), goal, e)


def cruise(fr, t):
    """Before the approach: a straight cruise, then a banking turn toward the
    signal that ends where the approach starts, heading down it."""
    sa, sb = SHOT["Sighting"]
    angle = math.radians(CUT["SightingTurn"])
    radius = CUT["CruiseSpeed"] * (sb - sa) / angle
    finish = start_point(fr)
    _, ahead = approach(fr, 0)
    inward = mul(cross(fr["inbound"], UP), -1)
    inward = sub(inward, mul(ahead, dot(inward, ahead)))
    inward = unit(inward) if length(inward) > 1e-4 else cross(ahead, UP)
    u = along(t, sa, sb)
    phi = angle * (1 - u)
    heading = sub(mul(ahead, math.cos(phi)), mul(inward, math.sin(phi)))
    position = sub(add(finish, mul(inward, radius)), mul(add(mul(inward, math.cos(phi)), mul(ahead, math.sin(phi))), radius))
    if t < sa:
        position = sub(position, mul(heading, CUT["CruiseSpeed"] * (sa - t)))
    # The turn's centre stays on one side of it all the way round.
    roll = (-1 if dot(inward, cross(ahead, UP)) > 0 else 1) * CUT["SightingBank"] * math.sin(math.pi * u)
    return position, heading, roll


def sighting_point(fr):
    side = cross(fr["beaconView"], UP)
    return add(add(add(fr["beacon"], mul(fr["beaconView"], fr.get("beaconIn", CUT["BeaconStandIn"]))),
                   mul(side, fr.get("beaconOffset", CUT["BeaconOffset"]))), [0, 0.5, 0])


def helicopter(t, fr):
    ia, ib = SHOT["Inbound"]
    sa, sb = SHOT["Spotted"]
    ta, tb = SHOT["Touchdown"]
    ba, bb = SHOT["Boarding"]
    da, db = SHOT["DustOff"]
    if t < ia:
        position, heading, roll = cruise(fr, t)
        return body(position, heading, -CUT["CruiseNoseDown"], roll)
    if t < ib:
        u = along(t, ia, ib)
        position, travel = approach(fr, u)
        e = ease_out(u)
        right = cross(flat(travel), UP)
        side = cross(fr["inbound"], UP)
        toward = -1 if dot(mul(side, -1), right) >= 0 else 1
        roll = toward * CUT["MaxBank"] * math.sin(math.pi * e) * (1 - 0.6 * e)
        pitch = -CUT["CruiseNoseDown"] + (CUT["CruiseNoseDown"] + CUT["Flare"]) * smooth((u - 0.65) / 0.35)
        return body(position, travel, pitch, roll)
    if t < sb:
        _, arrival = approach(fr, 1)
        heading = turn(arrival, face_team(fr), smooth(along(t, sa, sa + 1.6)))
        calm = 1 - smooth(along(t, sb - 0.8, sb))
        bob = math.sin((t - sa) * (2 * math.pi / 2.4)) * 0.35 * calm
        settle = CUT["Flare"] * (1 - smooth(along(t, sa, sa + 1.2)))
        return body(add(hover_point(fr), mul(UP, bob)), heading, settle, 0)
    if t < tb:
        u = along(t, ta, tb)
        position = lerp(hover_point(fr), parked_point(fr), ease_in_out(u))
        heading = turn(face_team(fr), fr["facing"], smooth(along(t, ta, ta + 2.5)))
        pitch = 3 * math.sin(math.pi * smooth((u - 0.45) / 0.55))
        return body(position, heading, pitch, 0)
    if t < bb:
        return body(parked_point(fr), fr["facing"], 0, 0)
    lift_end = da + CUT["LiftSeconds"]
    if t < lift_end:
        u = along(t, da, lift_end)
        position = lerp(parked_point(fr), lift_point(fr), ease_in_out(u))
        heading = turn(fr["facing"], fr["outbound"], smooth(u))
        return body(position, heading, -3 * smooth(u), 0)
    u = (t - lift_end) / (db - lift_end)
    pitch = -3 - (CUT["NoseDown"] - 3) * smooth(u / 0.25)
    roll = CUT["PeelBank"] * math.sin(math.pi * clamp01(u / 1.4))
    return body(dust_off_run(fr, t), fr["outbound"], pitch, roll)


def searchlight(t):
    sa, _ = SHOT["Spotted"]
    if t < CUT["Dip"]:
        return False, 0.0, 0.0
    find = smooth(along(t, sa, sa + CUT["SearchFind"]))
    release = 1 - smooth(along(t, CUT["SearchRelease"] - CUT["SearchFind"], CUT["SearchRelease"]))
    hold = sa + CUT["SweepHold"]
    amplitude = CUT["SweepDegrees"] * (1 - smooth(along(t, sa, hold)))
    sweep = amplitude * math.sin((t - sa) * (2 * math.pi / CUT["SweepPeriod"]))
    return True, find * release, sweep


def door_ground(fr):
    """CutsceneTimeline.doorGround: the ground outside the open door (the
    preview's frames stand on open ground, at the landing zone's height)."""
    return [fr["door"][0], fr.get("doorFloor", fr["lz"][1]), fr["door"][2]]


MAST_GAP = 8  # studs the radio mast keeps from a shot's line of sight (CutsceneTimeline's MAST_GAP)
SAMPLES = 12  # moments through a shot the mast test looks at (CutsceneTimeline's SAMPLES)
MAST_SHARE = 0.25  # of them, the most the mast may stand in the way at (CutsceneTimeline's MAST_SHARE)
_SHOT_FIELDS = {}  # a shot's name: the frame's fields helicopter() reads at its SAMPLES moments
_SHOT_PATHS = {}


def shot_path(fr, name):
    """CutsceneTimeline's shotPath: where the helicopter's pivot is at SAMPLES
    even moments through the shot `name`. Kept by the fields helicopter()
    reads at those moments (learnt the first time, as flight_segments learns
    a flight's): the checks ask for it for every camera spot tried."""
    a, b = SHOT[name]
    times = [a + (b - a) * (k + 0.5) / SAMPLES for k in range(SAMPLES)]
    fields = _SHOT_FIELDS.get(name)
    if fields is None:
        noted = set()
        probe = _Noting(fr, noted)
        for t in times:
            helicopter(t, probe)
        fields = _SHOT_FIELDS[name] = tuple(sorted(noted))
    key = (name,) + tuple(tuple(v) if isinstance(v, list) else v for v in (fr[f] for f in fields))
    path = _SHOT_PATHS.get(key)
    if path is None:
        path = _SHOT_PATHS[key] = [helicopter(t, fr).p for t in times]
    return path


def mast_in_the_way(fr, position, path, gap):
    """CutsceneTimeline's mastInTheWay: how much of a shot the radio mast
    stands in the way of a camera at position, 0 to 1: the share of the
    helicopter's places through it (shot_path) at which the mast's foot is
    within gap studs of the line from the camera to the helicopter, seen from
    above, where that line passes the mast below its top light; all of it
    for a camera within gap of the mast's axis, which has it at the lens."""
    foot, top = fr["beaconFoot"], fr["beacon"][1]
    px, py, pz = position
    fx, fz = foot[0] - px, foot[2] - pz
    if math.hypot(fx, fz) < gap:
        return 1.0
    hidden = 0
    for heli in path:
        dx, dz = heli[0] - px, heli[2] - pz
        run = dx * dx + dz * dz
        if run > 1e-6:
            s = (fx * dx + fz * dz) / run
            if 0 < s < 1 and py + (heli[1] - py) * s < top and math.hypot(fx - dx * s, fz - dz * s) < gap:
                hidden += 1
    return hidden / len(path)


# Round the landing zone from the arrival heading, in order of preference
# (CutsceneTimeline's): side-on, toward the nose, toward the tail, and last
# nearly head-on, for a team ruling out two of the first three and the mast
# in front of the helicopter from the third.
INBOUND_ANGLES = (90, 40, 130, 15)
INBOUND_CLEAR = 35  # degrees round the landing zone the Inbound camera keeps from the team


def inbound_point(fr):
    """CutsceneTimeline's inboundPoint: low, 36 studs out from the landing
    zone, on the team's side of the line it arrives along, side-on unless the
    team stands there; of the angles clear of the team, the first the radio
    mast is in the way from for no more than MAST_SHARE of the shot, failing
    them all the one it is in the way least from."""
    _, arrival = approach(fr, 1)
    across = cross(arrival, UP)
    to_team = flat(sub(fr["board"], fr["lz"]))
    side = 1 if dot(to_team, across) >= 0 else -1
    team_angle = math.degrees(math.atan2(dot(to_team, across) * side, dot(to_team, arrival)))

    def spot_at(angle):
        out = add(mul(arrival, math.cos(math.radians(angle))), mul(across, side * math.sin(math.radians(angle))))
        return add(add(fr["lz"], mul(out, 36)), [0, 4, 0])

    path = shot_path(fr, "Inbound")
    best, least = None, math.inf
    for angle in INBOUND_ANGLES:
        if abs(angle - team_angle) >= INBOUND_CLEAR:
            spot = spot_at(angle)
            share = mast_in_the_way(fr, spot, path, MAST_GAP)
            if share <= MAST_SHARE:
                return spot
            if share < least:
                best, least = spot, share
    return best if best is not None else spot_at(INBOUND_ANGLES[0])


DUSTOFF_TURNS = (0, 15, 30, 45, 60)  # degrees further round than 27 off straight back (CutsceneTimeline's)


def dust_off_point(fr):
    """CutsceneTimeline's dustOffPoint: back from the way it leaves and out to
    the side its door was parked toward, whichever way it leaves; where the
    radio mast is in the way of that for more than MAST_SHARE of the shot,
    stepped round the landing zone, 54 studs out, from 27 degrees off
    straight back 15 degrees further at a time, to the nearest spot clearly
    on the team's side that keeps the mast out of the way (of two at one
    step, the further round toward them), failing all the one it is in the
    way least from. Returns where, and whether it stepped round."""
    right = cross(fr["facing"], UP)
    position = add(add(sub(fr["lz"], mul(fr["outbound"], 48)), mul(right, -24)), [0, 5, 0])
    path = shot_path(fr, "DustOff")
    least = mast_in_the_way(fr, position, path, MAST_GAP)
    if least <= MAST_SHARE:
        return position, False
    across = cross(fr["outbound"], UP)
    radius = math.hypot(48, 24)
    stepped = False
    for turn in DUSTOFF_TURNS:
        angle = math.atan2(24, 48) + math.radians(turn)
        spots = []
        for sign in (1, -1):
            each = mul(add(mul(fr["outbound"], -math.cos(angle)), mul(across, sign * math.sin(angle))), radius)
            side = dot(each, mul(right, -1)) / radius
            if side > 0.3:
                spots.append((add(add(fr["lz"], each), [0, 5, 0]), side))
        if len(spots) == 2 and spots[1][1] > spots[0][1] + 0.01:
            spots.reverse()
        for spot, _ in spots:
            share = mast_in_the_way(fr, spot, path, MAST_GAP)
            if share <= MAST_SHARE:
                return spot, True
            if share < least:
                position, least, stepped = spot, share, True
    return position, stepped


# Round the landing zone from the nose toward the team (at 90), where the
# Touchdown camera steps to from a mast in its way (CutsceneTimeline's): further
# round toward the team, nearer the nose, then off the tail; all on the door side.
TOUCHDOWN_ANGLES = (50, 8, 140, 160)


def touchdown_point(fr, reduced=False):
    """CutsceneTimeline's touchdownPoint: off the nose on its door side, low,
    38 studs out (56 out and higher under Reduce Motion); where the radio mast
    is in the way of that for more than MAST_SHARE of the shot, stepped round
    the landing zone, as far out and as high, to the first of TOUCHDOWN_ANGLES
    that keeps it out of the way, failing them all the one it is in the way
    least from."""
    right = cross(fr["facing"], UP)
    ahead, across, up = (50, 26, 10) if reduced else (34, 18, 8)
    position = add(add(add(fr["lz"], mul(fr["facing"], ahead)), mul(right, -across)), mul(UP, up))
    path = shot_path(fr, "Touchdown")
    least = mast_in_the_way(fr, position, path, MAST_GAP)
    if least <= MAST_SHARE:
        return position
    radius = math.hypot(ahead, across)
    for angle in TOUCHDOWN_ANGLES:
        out = sub(mul(fr["facing"], math.cos(math.radians(angle))), mul(right, math.sin(math.radians(angle))))
        spot = add(add(fr["lz"], mul(out, radius)), mul(UP, up))
        share = mast_in_the_way(fr, spot, path, MAST_GAP)
        if share <= MAST_SHARE:
            return spot
        if share < least:
            position, least = spot, share
    return position


def touchdown_point_reduced(fr):
    """touchdown_point under Reduce Motion, as kept() takes it."""
    return touchdown_point(fr, True)


_SPOTS = {}
_SPOT_FIELDS = {}


def kept(spot, fr):
    """spot(fr) (inbound_point, touchdown_point, touchdown_point_reduced or
    dust_off_point), kept by the frame's fields it reads, learnt the first
    time: where a fixed shot's camera stands is worked out once a frame,
    however often the checks look through it."""
    fields = _SPOT_FIELDS.get(spot)
    if fields is None:
        noted = set()
        value = spot(_Noting(fr, noted))
        fields = _SPOT_FIELDS[spot] = tuple(sorted(noted))
    else:
        value = None
    key = (spot,) + tuple(tuple(v) if isinstance(v, list) else v for v in (fr[f] for f in fields))
    if key not in _SPOTS:
        _SPOTS[key] = value if value is not None else spot(fr)
    return _SPOTS[key]


def camera(t, fr, reduced, heli):
    """(position, look, fov, tracks, moves), as CutsceneTimeline.camera."""
    name = shot_at(t)
    right = cross(fr["facing"], UP)
    fov = CUT["Fov"]
    if name in ("Dip", "Beacon"):
        a, b = SHOT["Beacon"]
        u = 0.55 if reduced else ease_in_out(along(t, a, b))
        height = fr["beacon"][1] - fr["beaconFoot"][1]
        near = fr.get("beaconIn", CUT["BeaconStandIn"])
        far = fr.get("beaconOut", CUT["BeaconStandOff"])
        out = far + (near - far) * u
        side = cross(fr["beaconView"], UP)
        position = add(add(add(fr["beaconFoot"], mul(fr["beaconView"], out)),
                           mul(side, fr.get("beaconOffset", CUT["BeaconOffset"]))),
                       [0, 4 + (height + 0.5 - 4) * u, 0])
        return position, fr["beacon"], fov + (CUT["BeaconFov"] - fov) * u, False, True
    if name == "Sighting":
        a, b = SHOT["Sighting"]
        position = sighting_point(fr)
        if reduced:
            far, _, _ = cruise(fr, (a + b) / 2)
            return position, far, CUT["SightingFov"] + 8, False, True
        to_light = unit(sub(fr["beacon"], position))
        to_heli = sub(heli, position)
        swing = smooth(along(t, a + CUT["SightingHold"], a + CUT["SightingPan"]))
        direction = turn_direction(to_light, unit(to_heli), swing) if length(to_heli) > 1e-3 else to_light
        zoom = smooth(along(t, a, a + CUT["SightingZoom"]))
        light_distance = length(sub(fr["beacon"], position))
        reach = light_distance + (length(to_heli) - light_distance) * swing
        return (position, add(position, mul(direction, reach)),
                CUT["BeaconFov"] + (CUT["SightingFov"] - CUT["BeaconFov"]) * zoom, True, True)
    if name == "Inbound":
        position = kept(inbound_point, fr)
        if reduced:
            return position, lerp(hover_point(fr), start_point(fr), 0.15), fov, False, False
        return position, heli, fov, True, False
    if name == "Spotted":
        position = add(add(fr["board"], mul(flat(sub(fr["board"], fr["lz"])), 6)), mul(UP, 2.5))
        if reduced:
            return position, hover_point(fr), fov, False, False
        return position, heli, fov, True, False
    if name == "Touchdown":
        # On the door side, the team's side (touchdown_point).
        if reduced:
            return kept(touchdown_point_reduced, fr), add(fr["lz"], mul(UP, 18)), fov, False, False
        return kept(touchdown_point, fr), lerp(heli, add(fr["lz"], mul(UP, 6)), 0.3), fov, True, False
    if name == "Boarding":
        position, look = boarding_view(fr)
        return position, look, fov, False, False
    # DustOff, Fade and after: back from the way it leaves (dust_off_point);
    # under Reduce Motion, framing where it goes, or from a camera stepped
    # round, halfway between that and the middle of the lift.
    position, stepped = kept(dust_off_point, fr)
    if reduced:
        if stepped:
            return position, add(add(fr["lz"], mul(fr["outbound"], 60)), mul(UP, 40)), fov, False, False
        return position, add(add(fr["lz"], mul(fr["outbound"], 120)), mul(UP, 60)), fov, False, False
    a, b = SHOT["DustOff"]
    zoom = smooth(along(t, a + CUT["LiftSeconds"], b))
    return position, heli, fov + (CUT["FovFar"] - fov) * zoom, True, False


# ── weighing the Sighting before it is flown (CutsceneTimeline's) ───────────

AIRFRAME = [0.0, 7.3, 3.55]  # its AIRFRAME: HelicopterModel's middle over the pivot (main checks it)
READ_STEP = 0.05  # its READ_STEP: as finely as check_sighting
SIDE_NEUTRAL = 0.1  # its SIDE_NEUTRAL: inside NEUTRAL, measured along the nose from the pivot


def facing_on_screen(cf, position):
    """CutsceneTimeline's screenSide: which way the helicopter at cf faces on
    screen from a camera at position looking at it, the sine of the angle
    between its nose and the line of sight (plus with its nose to the right),
    0 head-on or tail-on."""
    across = cross(sub(cf.p, position), UP)
    n = length(across)
    if n < 1e-3:
        return 0.0
    return dot(cf.axis([0.0, 0.0, -1.0]), across) / n


def stand_off(fr):
    """CutsceneTimeline.standOff: the camera's stand-off from the radio mast
    as resolveBeacon takes it on open ground (resolve_beacon here): the
    bearing away from the helicopter halfway through the Sighting, and
    beaconIn, beaconOut and beaconOffset grown with the mast's height."""
    height = max(fr["beacon"][1] - fr["beaconFoot"][1], 8)
    near = max(CUT["BeaconStandIn"], min(50, height * 0.18))
    far = near + max(CUT["BeaconStandOff"] - CUT["BeaconStandIn"], min(40, height * 0.12))
    sa, sb = SHOT["Sighting"]
    mid = helicopter((sa + sb) / 2, fr).p
    return flat(sub(fr["beacon"], mid)), near, far, CUT["BeaconOffset"] * near / CUT["BeaconStandIn"]


_READ_FIELDS = []  # the frame's fields helicopter() reads through the Sighting
_READ_PATHS = {}
_READS_FIELDS = []  # the frame's fields sighting_reads reads
_READS = {}


def _read_path(fr):
    """The airframe's middle (AIRFRAME) every READ_STEP through the Sighting,
    kept by the fields helicopter() reads over it, learnt the first time."""
    a, b = SHOT["Sighting"]
    times = [a + k * READ_STEP for k in range(int(math.floor((b - a) / READ_STEP + 0.5)))]
    if not _READ_FIELDS:
        noted = set()
        probe = _Noting(fr, noted)
        for t in times:
            helicopter(t, probe)
        _READ_FIELDS.append(tuple(sorted(noted)))
    key = tuple(tuple(v) if isinstance(v, list) else v for v in (fr[f] for f in _READ_FIELDS[0]))
    path = _READ_PATHS.get(key)
    if path is None:
        path = _READ_PATHS[key] = [(t, helicopter(t, fr) * AIRFRAME) for t in times]
    return path


def _sighting_reads(fr, early=True):
    # early=False runs it all through, so learning the fields it reads sees
    # every one; it gives the same answer.
    a, b = SHOT["Sighting"]
    line = a + CUT["SightingPan"]
    reads = True
    previous = None
    for t, heli in _read_path(fr):
        pos, look, _, _, _ = camera(t, fr, False, heli)
        if t >= line and length(sub(heli, pos)) > CUT["SightingReach"]:
            if early:
                return False
            reads = False
        direction = unit(sub(look, pos))
        if previous is not None:
            turned = math.degrees(math.acos(max(-1.0, min(1.0, dot(previous, direction)))))
            if turned / READ_STEP > CUT["SightingSwing"]:
                if early:
                    return False
                reads = False
        previous = direction
    cut = SHOT["Inbound"][0]
    cf = helicopter(cut, fr)
    before = facing_on_screen(cf, sighting_point(fr))
    after = facing_on_screen(cf, camera(cut, fr, False, cf.p)[0])
    return reads and (min(abs(before), abs(after)) < SIDE_NEUTRAL or (before > 0) == (after > 0))


def sighting_reads(fr):
    """CutsceneTimeline.sightingReads, for a frame whose mast is resolved (or
    stood off as stand_off has it): whether the Sighting reads, the camera's
    own path through it every READ_STEP on the airframe's middle keeping the
    helicopter within SightingReach once the pilot's line is up and never
    swinging the lens faster than SightingSwing, and the cut into Inbound
    facing it the same way on screen (or neither way from one side). Kept by
    the frame's fields it reads, learnt the first time: previewFrame weighs
    every way in with it."""
    if not _READS_FIELDS:
        noted = set()
        value = _sighting_reads(_Noting(fr, noted), early=False)
        _READS_FIELDS.append(tuple(sorted(noted)))
    else:
        value = None
    key = tuple(tuple(v) if isinstance(v, list) else v for v in (fr[f] for f in _READS_FIELDS[0]))
    if key not in _READS:
        _READS[key] = value if value is not None else _sighting_reads(fr)
    return _READS[key]


def run_plan(distance, at_time):
    seconds = max(CUT["RunMinSeconds"], min(CUT["RunMaxSeconds"], distance / CUT["RunSpeed"]))
    return at_time - seconds, seconds


def board_at(index, count):
    interval = min(CUT["BoardMaxInterval"], CUT["BoardSpread"] / max(count, 1))
    return CUT["BoardStart"] + (index - 1) * interval


def parked(fr):
    return body(parked_point(fr), fr["facing"], 0, 0)


# ── the boarding, ported from CutsceneTimeline ──────────────────────────────

ROOT_HEIGHT = 3.0  # an R15 root above the floor, standing (the boarding is timed for it)
SEAT_HEIGHT = 1.5  # and above a seat, sitting

# CutsceneTimeline's boarding constants.
UP_LEADS = 0.6  # its UP_LEADS: a hop is all the way up this far through it...
IN_LAGS = 0.4  # its IN_LAGS: ...and starts in only this far through
HOP_POSE = 0.65  # its HOP_POSE: a hop in lands on its feet (walking) from here
SIT_POSE = 0.5  # its SIT_POSE: a hop back onto a seat sits from here
SIT_ARC = 0.25  # its SIT_ARC
GROUND_DUCK = (0.1, 0.4)  # its GROUND_DUCK: when a hop from the ground starts leaning in, and over how long
HANG_DUCK = (0.3, 0.2)  # its HANG_DUCK: and a hop in from hanging, once the body is past the door's floor
CLIMB_CLEAR = 0.55  # its CLIMB_CLEAR: a single hop has left its take-off point clear this far through
BOARD_GAP = 0.1  # its BOARD_GAP: and the next one in that way in starts this long after that
BOARD_CLEAR = 2.95  # its BOARD_CLEAR: two turning points nearer than this, the later waits for the earlier sat
PASS_NEAR = 2.2  # its PASS_NEAR: and a way in passing a turning point nearer than this
DOOR_NEAR = 1.5  # its DOOR_NEAR: a door seat this near a way in waits for everybody in by it
WALK_CORNER = 0.5  # its WALK_CORNER: studs either side of a corner a walk turns over
# A sitter's shins in the seat's own frame (the previz figure's, which the
# install verifier measures): x within SHINS[0], z from SHINS[1] to SHINS[2].
SHINS = (0.975, -2.075, -1.125)
EXTRA_ROOM = (2.0, 1.5)  # its EXTRA_ROOM: a standing place this clear of every seat, and of its sitter's knees
STANDING = ((2.4, 1.0), (2.4, 4.05))  # CutsceneController's STANDING: in from the cabin's door side and front
YAW_IN = math.atan2(-1.0, 0.0)  # facing the helicopter's +X: in at the door
YAW_OUT = math.atan2(1.0, 0.0)


def _yaw(position, yaw):
    """yaw_frame, unrolled: the boarding asks for thousands."""
    c, s = math.cos(yaw), math.sin(yaw)
    return CF([[c, 0.0, s], [0.0, 1.0, 0.0], [-s, 0.0, c]], [position[0], position[1], position[2]])


def _times(a, b):
    """a * b for two CFrames, unrolled."""
    A, B = a.R, b.R
    R = [[A[i][0] * B[0][j] + A[i][1] * B[1][j] + A[i][2] * B[2][j] for j in range(3)] for i in range(3)]
    p = b.p
    return CF(R, [A[i][0] * p[0] + A[i][1] * p[1] + A[i][2] * p[2] + a.p[i] for i in range(3)])


def _point(cf, p):
    """cf * p for a point, unrolled."""
    R = cf.R
    return [R[0][0] * p[0] + R[0][1] * p[1] + R[0][2] * p[2] + cf.p[0],
            R[1][0] * p[0] + R[1][1] * p[1] + R[1][2] * p[2] + cf.p[1],
            R[2][0] * p[0] + R[2][1] * p[1] + R[2][2] * p[2] + cf.p[2]]


def _raised(cf, height):
    """cf * CFrame.new(0, height, 0), unrolled."""
    R = cf.R
    return CF(R, [cf.p[0] + R[0][1] * height, cf.p[1] + R[1][1] * height, cf.p[2] + R[2][1] * height])


def climb_reach():
    """CutsceneTimeline.climbReach: how far under the cabin's floor the ground
    at the door can be and still be climbed (CutsceneController keeps the
    ground it finds there within it)."""
    return CUT["HopMaxRise"] + ROOT_HEIGHT + CUT["HangReach"]


def hop_seconds(rise):
    return CUT["HopSeconds"] * max(1.0, math.sqrt(max(rise, 0.0) / CUT["HopRise"]))


def hop(u, duck_from, duck_over):
    """CutsceneTimeline.hop: how far up (0..1), how far in (0..1), how far over
    the line between them the feet pass, and how far leant in (0..1)."""
    up = smooth(u / UP_LEADS)
    inward = smooth((u - IN_LAGS) / (1 - IN_LAGS))
    arc = CUT["HopArc"] * math.sin(math.pi * inward)
    duck = smooth((u - duck_from) / duck_over) * (1 - smooth((inward - 0.45) / 0.55))
    return up, inward, arc, duck


def lean_root(feet, yaw, lean, height):
    """CutsceneTimeline.leanRoot: CFrame.new(feet + UP * pivot) *
    CFrame.Angles(0, yaw, 0) * CFrame.Angles(-lean, 0, 0) * CFrame.new(0,
    height - pivot, 0), lean in degrees, unrolled."""
    pivot = CUT["HopDuckPivot"]
    c, s = math.cos(yaw), math.sin(yaw)
    a = math.radians(-lean)
    ca, sa = math.cos(a), math.sin(a)
    R = [[c, s * sa, s * ca], [0.0, ca, -sa], [-s, c * sa, c * ca]]
    up = height - pivot
    return CF(R, [feet[0] + R[0][1] * up, feet[1] + pivot + R[1][1] * up, feet[2] + R[2][1] * up])


def turn_yaw(a, b, alpha):
    delta = (b - a + math.pi) % (2 * math.pi) - math.pi
    return a + delta * clamp01(alpha)


def path_length(points):
    return sum(math.hypot(points[i + 1][0] - points[i][0], points[i + 1][2] - points[i][2])
               for i in range(len(points) - 1))


def along_path(points, f):
    goal = clamp01(f) * path_length(points)
    for i in range(len(points) - 1):
        a, b = points[i], points[i + 1]
        leg = [b[0] - a[0], 0.0, b[2] - a[2]]
        size = math.hypot(leg[0], leg[2])
        if goal <= size or i == len(points) - 2:
            return lerp(a, b, 0.0 if size < 1e-9 else min(goal / size, 1.0)), leg
        goal -= size
    return points[-1], [0.0, 0.0, -1.0]


def walk_yaw(points, f, start_yaw):
    yaws, sizes = [], []
    for i in range(len(points) - 1):
        leg = [points[i + 1][0] - points[i][0], 0.0, points[i + 1][2] - points[i][2]]
        sizes.append(math.hypot(leg[0], leg[2]))
        yaws.append(yaw_of(leg))
    goal = clamp01(f) * sum(sizes)
    if goal < WALK_CORNER:
        return turn_yaw(start_yaw, yaws[0], smooth(goal / WALK_CORNER))
    done = 0.0
    for i, size in enumerate(sizes):
        if goal <= done + size or i == len(sizes) - 1:
            yaw = yaws[i]
            if i + 1 < len(yaws) and goal > done + size - WALK_CORNER:
                yaw = turn_yaw(yaws[i], yaws[i + 1], smooth((goal - (done + size - WALK_CORNER)) / (2 * WALK_CORNER)))
            if i > 0 and goal < done + WALK_CORNER:
                yaw = turn_yaw(yaws[i - 1], yaws[i], smooth(0.5 + (goal - done) / (2 * WALK_CORNER)))
            return yaw
        done += size
    return yaws[-1]


def flat_gap(points, spot):
    """How near, flat across, a path passes a point."""
    best = math.inf
    for i in range(len(points) - 1):
        a, b = points[i], points[i + 1]
        leg = [b[0] - a[0], b[2] - a[2]]
        size2 = leg[0] ** 2 + leg[1] ** 2
        s = 0.0 if size2 < 1e-9 else clamp01(((spot[0] - a[0]) * leg[0] + (spot[2] - a[2]) * leg[1]) / size2)
        best = min(best, math.hypot(a[0] + leg[0] * s - spot[0], a[2] + leg[1] * s - spot[2]))
    return best


def corners_past(a, b, spots, clear, push):
    """CutsceneTimeline's cornersPast: the corners for one leg. Each run of
    spots it passes too near, taken together, gets a stretch `push` past the
    furthest of them, from `clear` before the first to `clear` after the
    last, all on whichever side of the leg is shorter."""
    leg = [b[0] - a[0], b[2] - a[2]]
    size = math.hypot(leg[0], leg[1])
    if size < 1e-6:
        return []
    d = [leg[0] / size, leg[1] / size]
    n = [-d[1], d[0]]
    best = None
    for side in (1.0, -1.0):
        blocking = {}
        corners = []
        for _ in range(3):
            path = [a] + corners + [b]
            added = False
            for k, s in enumerate(spots):
                if k in blocking or flat_gap(path, s) >= clear:
                    continue
                rel = [s[0] - a[0], s[2] - a[2]]
                along_leg = rel[0] * d[0] + rel[1] * d[1]
                if 0.0 < along_leg < size:
                    blocking[k] = (along_leg, rel[0] * n[0] + rel[1] * n[1])
                    added = True
            if not added:
                break
            stretches = []
            for along_leg, off in sorted(blocking.values()):
                lo, hi, o = max(along_leg - clear, 0.0), min(along_leg + clear, size), off + side * push
                if stretches and lo <= stretches[-1][1]:
                    last = stretches[-1]
                    last[1] = max(last[1], hi)
                    last[2] = max(last[2], o) if side > 0 else min(last[2], o)
                else:
                    stretches.append([lo, hi, o])
            corners = [[a[0] + d[0] * s + n[0] * o, a[1], a[2] + d[1] * s + n[1] * o]
                       for lo, hi, o in stretches for s in (lo, hi)]
        path = [a] + corners + [b]
        key = (sum(1 for s in spots if flat_gap(path, s) < clear), path_length(path))
        if best is None or key < best[0]:
            best = (key, corners)
    return best[1]


def bend_past(points, spots, clear, push, keep):
    """CutsceneTimeline.bendPast: corners put into each leg but the last
    `keep`, so the path passes every spot at least `clear` off, flat across
    (cornersPast)."""
    out = [points[0]]
    for i in range(len(points) - 1):
        if i < len(points) - 1 - keep:
            out += corners_past(points[i], points[i + 1], spots, clear, push)
        out.append(points[i + 1])
    return out


def sit_back(frm, to, yaw, u):
    """CutsceneTimeline.sitBack: from standing at frm (a root) back and down
    onto to (the root sat), facing yaw; any step sideways into line with the
    seat comes last."""
    back = [math.sin(yaw), 0.0, math.cos(yaw)]
    d = sub(to, frm)
    behind = d[0] * back[0] + d[2] * back[2]
    side = [d[0] - back[0] * behind, 0.0, d[2] - back[2] * behind]
    k = smooth(u)
    s = smooth((u - 0.7) / 0.3)
    return [frm[0] + back[0] * behind * k + side[0] * s, frm[1] + d[1] * k, frm[2] + back[2] * behind * k + side[2] * s]


def boarding_view(fr):
    """CutsceneTimeline.boardingView: the Boarding camera and where it looks.
    Out on the team's side and back toward the tail, low over the ground at
    the door; the look raised by half what the door stands over that ground,
    so a high door's climb stays in the frame."""
    right = cross(fr["facing"], UP)
    door = door_ground(fr)
    over = max(fr["door"][1] + 0.1 - door[1] - 3.5, 0.0)
    position = add(add(add(door, mul(right, -13)), mul(fr["facing"], -9)), mul(UP, 4.5))
    look = add(add(add(door, mul(right, 0.5)), fr["facing"]), mul(UP, 4.6 + 0.5 * over))
    return position, look


def run_path(fr, frm, take_off):
    """CutsceneTimeline.runPath: the run's way along the ground from frm to
    the take-off point: square to the door for its last ApproachRun studs,
    and bent round the Boarding lens."""
    outward = flat(parked(fr).axis([-1.0, 0.0, 0.0]))
    approach = add(take_off, mul(outward, CUT["ApproachRun"]))
    points = [frm, [approach[0], frm[1], approach[2]], take_off]
    return bend_past(points, [boarding_view(fr)[0]], CUT["LensClear"], CUT["LensBend"], 1)


def clear_of_knees(stand, seats, own):
    """A turning point eased out of the reach of any other seat's sitter's
    shins (KneeRoom round them)."""
    for seat in seats:
        if seat is own:
            continue
        loc = inverse(seat) * stand
        lo_x, hi_x = -SHINS[0] - CUT["KneeRoom"], SHINS[0] + CUT["KneeRoom"]
        lo_z, hi_z = SHINS[1] - CUT["KneeRoom"], SHINS[2] + CUT["KneeRoom"]
        if lo_x < loc[0] < hi_x and lo_z < loc[2] < hi_z:
            outs = [(loc[0] - lo_x, 0, lo_x), (hi_x - loc[0], 0, hi_x), (loc[2] - lo_z, 2, lo_z),
                    (hi_z - loc[2], 2, hi_z)]
            _, axis, value = min(outs, key=lambda o: o[0])
            loc[axis] = value
            stand = seat * loc
    return stand


def route_gap(route, point):
    return flat_gap(route, point)


def fill_places(spec, land, k):
    """The k places inside: the seats past the door's two nearest the landing
    (by where each turns round), then the standing places with room; boarded
    the seats facing along the cabin first (the far end first), then those
    facing across it front to back, then the standing places."""
    seats = spec["seats"]
    cands = []
    for i in range(2, len(seats)):
        front = seats[i] * at(0, 0, -CUT["StandOff"])
        x = front.p[0]
        if spec.get("cabin") is not None:
            x = min(spec["cabin"].p[0] + spec["cabin_size"][0] / 2 - CUT["TurnRoom"], x)
        cands.append((math.hypot(x - land[0], front.p[2] - land[2]), i))
    cands.sort()
    along, across = [], []
    for _, i in cands[:k]:
        look = [-seats[i].R[0][2], -seats[i].R[2][2]]
        (along if abs(look[1]) > abs(look[0]) else across).append(i)
    along.sort(key=lambda i: (-(seats[i].p[0] - land[0]), i))
    across.sort(key=lambda i: (seats[i].p[2], i))
    places = [{"kind": "seat", "cframe": seats[i], "number": i + 1} for i in along + across]
    for extra in spec["extras"]:
        if len(places) >= k:
            break
        room = True
        for seat in seats:
            knee = seat * [0.0, 0.0, -1.6]
            if (math.hypot(extra.p[0] - seat.p[0], extra.p[2] - seat.p[2]) < EXTRA_ROOM[0]
                    or math.hypot(extra.p[0] - knee[0], extra.p[2] - knee[2]) < EXTRA_ROOM[1]):
                room = False
        if room:
            places.append({"kind": "stand", "cframe": extra, "number": None})
    return places


def climb_stages(plan, seat, floor, floor_y):
    """The climb from the ground at the door, timed from 0 (CutsceneTimeline's
    climbStages): turning round and hopping back onto a door seat, or hopping
    in; from hanging off the door's floor when that is too high for one
    hop."""
    take, land = plan["take_off"], plan["land"]
    stages = []
    clock = [0.0]

    def push(kind, seconds, **data):
        stages.append(dict(kind=kind, t0=clock[0], t1=clock[0] + seconds, **data))
        clock[0] += seconds

    ground = [take[0], floor, take[2]]
    hang = [take[0] + CUT["HangIn"], floor_y - (ROOT_HEIGHT + CUT["HangReach"]), take[2]]
    if seat is not None:
        push("turn", CUT["TurnSeconds"], at=ground, yaw0=YAW_IN, yaw1=YAW_OUT)
        start = ground
        top = seat.p[1] + SEAT_HEIGHT
        if top - (floor + ROOT_HEIGHT) > CUT["HopMaxRise"]:
            push("hop", hop_seconds(hang[1] - floor), frm=ground, to=hang, yaw=YAW_OUT, duck=None, pose=None)
            push("pause", CUT["HopPause"], at=hang, yaw=YAW_OUT)
            start = hang
        push("sithop", hop_seconds(top - (start[1] + ROOT_HEIGHT)), frm=start, seat=seat)
        return stages
    frm, duck = ground, GROUND_DUCK
    if floor_y - floor > CUT["HopMaxRise"]:
        push("hop", hop_seconds(hang[1] - floor), frm=ground, to=hang, yaw=YAW_IN, duck=None, pose=None)
        push("pause", CUT["HopPause"], at=hang, yaw=YAW_IN)
        frm, duck = hang, HANG_DUCK
    push("hop", hop_seconds(land[1] - frm[1]), frm=frm, to=land, yaw=YAW_IN, duck=duck, pose=HOP_POSE)
    return stages


def clear_time(stages):
    """When a climb has left its take-off point clear for the next one in by
    its way: CLIMB_CLEAR through a single hop, or as the second of two
    starts."""
    hops = [s for s in stages if s["kind"] in ("hop", "sithop")]
    if len(hops) > 1:
        return hops[-1]["t0"]
    return hops[0]["t0"] + (hops[0]["t1"] - hops[0]["t0"]) * CLIMB_CLEAR


def boarding_plan(spec):
    """CutsceneTimeline.boardingPlan: where each of `count` boarders goes, the
    way there and when, relative to the helicopter's pivot. Inside first,
    the door's two seats last; each reaches the door on time, or a little
    later if the cabin is not yet clear for it, rather than waiting inside."""
    door_rest, seats = spec["door_rest"], spec["seats"]
    floor, count = spec["floor"], spec["count"]
    floor_y = door_rest[1] + 0.1
    land_x = door_rest[0] + CUT["HopLandIn"]
    door_count = min(count, 2, len(seats))
    inside_count = count - door_count
    places = fill_places(spec, [land_x, floor_y, door_rest[2]], inside_count)
    plans = []
    for index in range(1, count + 1):
        seat = None
        lane = None
        if index > inside_count:
            if door_count == 2:
                first = 0 if inside_count % 2 == 0 else 1
                number = (first + index - inside_count - 1) % 2 + 1
            else:
                number = min(2, len(seats))
            seat = seats[number - 1]
            place = {"kind": "door", "cframe": seat, "number": number}
            lane = seat.p[2]
        else:
            place = places[index - 1] if index <= len(places) else None
        plan = {"index": index, "nominal": board_at(index, count), "place": place}
        if place is not None and place["kind"] != "door":
            target = place["cframe"]
            spot = (target * at(0, 0, -CUT["StandOff"])).p if place["kind"] == "seat" else target.p
            stand = [spot[0], floor_y, spot[2]]
            if spec.get("cabin") is not None:
                stand[0] = min(spec["cabin"].p[0] + spec["cabin_size"][0] / 2 - CUT["TurnRoom"], stand[0])
            earlier = [q["place"]["cframe"] for q in plans if q["place"] is not None and q["place"]["kind"] == "seat"]
            stand = clear_of_knees(stand, earlier, target)
            stand = [stand[0], floor_y, stand[2]]
            look = [-target.R[0][2], 0.0, -target.R[2][2]]
            lane = door_rest[2] + (-CUT["DoorLane"] if stand[2] < door_rest[2] else CUT["DoorLane"])
            route = [[land_x, floor_y, lane]]
            if abs(look[2]) > abs(look[0]):
                route.append([stand[0], floor_y, lane])
            route.append(stand)
            plan.update(route=route, stand=stand, settle_yaw=yaw_of(look),
                        walk=max(path_length(route) / CUT["StepSpeed"], 0.15),
                        sit=CUT["SitSeconds"] if place["kind"] == "seat" else 0.0)
        if lane is None:
            lane = door_rest[2] + (-CUT["DoorLane"] if index % 2 == 1 else CUT["DoorLane"])
        plan["lane"] = lane
        plan["take_off"] = [door_rest[0] - CUT["HopTakeOff"], floor, lane]
        plan["land"] = [land_x, floor_y, lane]
        plan["climb"] = climb_stages(plan, seat, floor, floor_y)
        plan["climb_time"] = plan["climb"][-1]["t1"]
        plan["clear"] = clear_time(plan["climb"])
        plans.append(plan)
    inside = [p for p in plans if p["place"] is not None and p["place"]["kind"] != "door"]
    # A high door: everybody there earlier by what its longer climb takes,
    # and by what the queue in each way in grows by.
    lead = 0.0
    if inside:
        rest = [p for p in plans if p["place"] is None or p["place"]["kind"] != "door"]
        longest = max(p["climb_time"] for p in rest)
        widest = max(p["clear"] for p in rest)
        lead = (max(0.0, longest - CUT["HopSeconds"])
                + max(0.0, widest - CUT["HopSeconds"] * CLIMB_CLEAR) * (math.ceil(len(inside) / 2) - 1))
    for p in plans:
        t = max(p["nominal"] - lead, SHOT["Boarding"][0] + 0.1)
        if p in inside:
            for q in inside[:inside.index(p)]:
                if abs(q["lane"] - p["lane"]) < 0.5:
                    t = max(t, q["at"] + q["clear"] + BOARD_GAP)
                if abs(t - q["at"]) < CUT["HopStagger"]:
                    t = q["at"] + CUT["HopStagger"]
                if (math.hypot(p["stand"][0] - q["stand"][0], p["stand"][2] - q["stand"][2]) < BOARD_CLEAR
                        or route_gap(p["route"], q["stand"]) < PASS_NEAR
                        or route_gap(q["route"], p["stand"]) < PASS_NEAR):
                    t = max(t, q["sit_end"] - p["climb_time"] - p["walk"])
        elif p["place"] is not None and p["place"]["kind"] == "door":
            seat_at = p["place"]["cframe"].p
            for q in inside:
                if abs(q["lane"] - p["lane"]) < DOOR_NEAR:
                    t = max(t, q["at"] + q["clear"] + BOARD_GAP)
                elif abs(t - q["at"]) < CUT["HopStagger"]:
                    t = q["at"] + CUT["HopStagger"]
                if math.hypot(q["stand"][0] - seat_at[0], q["stand"][2] - seat_at[2]) < BOARD_CLEAR:
                    t = max(t, q["sit_end"] - p["climb_time"])
        p["at"] = t
        for stage in p["climb"]:
            stage["t0"] += t
            stage["t1"] += t
        p["climb_end"] = t + p["climb_time"]
        p["sit_end"] = p["climb_end"]
        if p.get("route") is not None:
            p["walk_end"] = p["climb_end"] + p["walk"]
            p["turn_end"] = p["walk_end"] + CUT["TurnSeconds"]
            p["sit_end"] = p["turn_end"] + p["sit"]
    return plans


def climb_root(stage, u, height, seat_height):
    """CutsceneTimeline.climbRoot: the root (in the helicopter's frame) and
    the pose u of the way through a stage of a climb."""
    kind = stage["kind"]
    if kind == "hop":
        frm, to = stage["frm"], stage["to"]
        duck_from, duck_over = stage["duck"] or (1.0, 1.0)
        up, inward, arc, duck = hop(u, duck_from, duck_over)
        feet = [frm[0] + (to[0] - frm[0]) * inward, frm[1] + (to[1] - frm[1]) * up + arc,
                frm[2] + (to[2] - frm[2]) * inward]
        lean = CUT["HopDuck"] * duck if stage["duck"] else 0.0
        pose = "walk" if stage["pose"] is not None and u >= stage["pose"] else "jump"
        return lean_root(feet, stage["yaw"], lean, height), pose
    if kind == "pause":
        return _yaw(add(stage["at"], [0, height, 0]), stage["yaw"]), "jump"
    if kind == "turn":
        return _yaw(add(stage["at"], [0, height, 0]), turn_yaw(stage["yaw0"], stage["yaw1"], smooth(u))), "walk"
    # sithop: back up onto a seat
    seated = _raised(stage["seat"], seat_height)
    start = add(stage["frm"], [0, height, 0])
    up, inward, _, _ = hop(u, 1.0, 1.0)
    position = [start[0] + (seated.p[0] - start[0]) * inward,
                start[1] + (seated.p[1] - start[1]) * up + SIT_ARC * math.sin(math.pi * inward),
                start[2] + (seated.p[2] - start[2]) * inward]
    return CF(seated.R, position), ("jump" if u < SIT_POSE else "sit")


def boarder_root(plan, t, height, seat_height):
    """CutsceneTimeline.boarderRoot: from reaching the door on, the root in the
    helicopter's frame, the pose, and how faded (1 gone)."""
    for stage in plan["climb"]:
        if t < stage["t1"]:
            u = clamp01((t - stage["t0"]) / (stage["t1"] - stage["t0"])) if stage["t1"] > stage["t0"] else 1.0
            root, pose = climb_root(stage, u, height, seat_height)
            return root, pose, 0.0
    place = plan["place"]
    if place is None:
        # Nowhere to go: on in and out of sight, the last resort.
        fade = clamp01((t - plan["climb_end"]) / CUT["SitSeconds"])
        return _yaw(add(plan["land"], [0, height, 0]), YAW_IN), "walk", fade
    if place["kind"] == "door":
        return _raised(place["cframe"], seat_height), "sit", 0.0
    route = plan["route"]
    if t < plan["walk_end"]:
        u = clamp01((t - plan["climb_end"]) / (plan["walk_end"] - plan["climb_end"]))
        spot, _ = along_path(route, u)
        return _yaw(add(spot, [0, height, 0]), walk_yaw(route, u, YAW_IN)), "walk", 0.0
    stand = add(plan["stand"], [0, height, 0])
    if t < plan["turn_end"]:
        u = smooth((t - plan["walk_end"]) / CUT["TurnSeconds"])
        return _yaw(stand, turn_yaw(walk_yaw(route, 1.0, YAW_IN), plan["settle_yaw"], u)), "stand", 0.0
    if place["kind"] == "stand":
        # Where the turn ended: the place, or the nearest point to it clear of
        # an earlier sitter's shins (clear_of_knees).
        return _yaw(stand, plan["settle_yaw"]), "stand", 0.0
    seated = _raised(place["cframe"], seat_height)
    if t < plan["sit_end"]:
        u = clamp01((t - plan["turn_end"]) / CUT["SitSeconds"])
        return CF(seated.R, sit_back(stand, seated.p, plan["settle_yaw"], u)), "sit", 0.0
    return seated, "sit", 0.0


# ── the stand-ins, ported from CutsceneController ───────────────────────────


def extra_places(door_rest, cabin_cf, cabin_size):
    """CutsceneController's extraPlaces: two standing places on the cabin's
    door side, facing the door, on its floor (level with the door's)."""
    if cabin_cf is None:
        return []
    floor_y = door_rest[1] + 0.1
    places = []
    for inward, back in STANDING:
        spot = cabin_cf * [-cabin_size[0] / 2 + inward, 0.0, -cabin_size[2] / 2 + back]
        places.append(at(spot[0], floor_y, spot[2]) * ang(0, 90, 0))
    return places


def clamp_start(frm, take_off):
    """Where a run starts from: where the boarder is, no further than
    RunFromMax from the take-off point."""
    away = [frm[0] - take_off[0], 0.0, frm[2] - take_off[2]]
    d = math.hypot(away[0], away[2])
    if d > CUT["RunFromMax"]:
        frm = [take_off[0] + away[0] / d * CUT["RunFromMax"], frm[1], take_off[2] + away[2] / d * CUT["RunFromMax"]]
    return list(frm)


RUN_STEP = 1 / 60  # the frames the run is planned again on until it starts


def waiting_spots(plans, plan, t):
    """CutsceneController's waitingSpots: where everybody but `plan` whose
    run has not started by t stands (their real body, waiting)."""
    return [other["live"](t) for other in plans if other is not plan and other["run_from"] > t]


def plan_run(plan, fr, cf, t, spots):
    """CutsceneController's planRun at t: from where the boarder is now, no
    further than RunFromMax from the take-off point, the way there bent round
    `spots` (teammates still standing where they were), and when the run has
    to start to get there at `at`."""
    take = cf * plan["take_off"]
    take = [take[0], door_ground(fr)[1], take[2]]
    frm = clamp_start(plan["live"](t), take)
    path = bend_past(run_path(fr, frm, take), spots, CUT["PassClear"], CUT["PassBend"], 1)
    plan["run_from"] = run_plan(path_length(path), plan["at"])[0]
    plan["path"], plan["from"] = path, frm


def plan_boarders(fr, starts, heli_kit):
    """starts: each boarder's place on the ground, in boarding order, or a
    function of t for one who moves before their run."""
    rows = {r["name"]: r for r in heli_kit.parts}
    door_rest = rows["Door"]["cf"].p
    seats = []
    for number in range(1, int(CUT["PassengerCap"]) + 1):
        row = rows.get("Seat %d" % number)
        if not row:
            break
        seats.append(row["cf"] * at(0, row["size"][1] / 2, 0))
    cabin = rows.get("Cabin")
    cabin_cf, cabin_size = (cabin["cf"], cabin["size"]) if cabin else (None, None)
    cf = parked(fr)
    plans = boarding_plan({
        "door_rest": door_rest, "seats": seats, "extras": extra_places(door_rest, cabin_cf, cabin_size),
        "cabin": cabin_cf, "cabin_size": cabin_size, "floor": door_ground(fr)[1] - cf.p[1], "count": len(starts),
    })
    for plan in plans:
        start = starts[plan["index"] - 1]
        plan["still"] = not callable(start)
        plan["live"] = start if callable(start) else (lambda t, s=start: s)
        plan["door"] = door_ground(fr)
        plan["take_world"] = cf * plan["take_off"]
        plan["run_from"] = math.inf
    # Frame by frame, as the game: whoever's time has come starts, planned
    # once more from where they are (driveBoarding, startRun); then everybody
    # still waiting is planned again (the Heartbeat's planRun).
    t = min([p["at"] for p in plans] or [0.0]) - CUT["RunMaxSeconds"] - 0.5
    waiting = list(plans)
    while waiting:
        for plan in [p for p in waiting if t >= p["run_from"]]:
            plan_run(plan, fr, cf, t, waiting_spots(plans, plan, t))
            plan["run_from"], plan["run_time"] = t, max(plan["at"] - t, 1e-3)
            waiting.remove(plan)
        for plan in waiting:
            # No run starts sooner than RunMaxSeconds before its time.
            if t >= plan["at"] - CUT["RunMaxSeconds"] - RUN_STEP:
                plan_run(plan, fr, cf, t, waiting_spots(plans, plan, t))
        t += RUN_STEP
    return plans


def stand_in_at(plan, t, cf):
    """Where a boarder's root is at t, its pose, and how faded it is: the real
    character before its run, the stand-in after."""
    if t < plan["run_from"]:
        frm = plan["live"](t)
        return _yaw(add(frm, [0, ROOT_HEIGHT, 0]), yaw_of(flat(sub(plan["take_world"], frm)))), "stand", 0.0
    if t < plan["at"]:
        # Along the ground (flat here), its height easing onto the door's
        # ground over the last fifth.
        u = clamp01((t - plan["run_from"]) / plan["run_time"])
        spot, heading = along_path(plan["path"], u * 0.7 + smooth(u) * 0.3)
        floor = plan["from"][1] + (plan["door"][1] - plan["from"][1]) * smooth((u - 0.8) / 0.2)
        return _yaw([spot[0], floor + ROOT_HEIGHT, spot[2]], yaw_of(flat(heading))), "run", 0.0
    root, pose, fade = boarder_root(plan, t, ROOT_HEIGHT, SEAT_HEIGHT)
    return _times(cf, root), pose, fade


# ── a frame like the preview picks ──────────────────────────────────────────

# The two layouts the preview plays in. "beacon": a map with a Finale Beacon,
# as the game's own maps have. standNearMast puts you STAND studs from the
# mast's foot, facing it, and previewFrame lands the helicopter 32 studs on
# your far side, so you stand between the mast and the landing zone.
# "standin": a map with none, where the preview puts up its own mast
# StandInMastDistance beyond the landing zone from you.
LAYOUTS = ("beacon", "standin")
STAND = 12.0  # standNearMast tries 10, 13, 16 and 20 studs, nearest first
EXAMPLE_TEAM = 160.0  # the example's bearing from the landing zone to you
EXAMPLE_MAST = 70.0  # and its Finale Beacon's height to the top light


def bearing(degrees):
    """A horizontal direction `degrees` clockwise from -Z, seen from above."""
    r = math.radians(degrees)
    return [math.sin(r), 0.0, -math.cos(r)]


def compass(step):
    """previewFrame's candidate bearings: CFrame.Angles(0, step * 45 degrees,
    0) * Vector3.xAxis."""
    return rotate_y([1.0, 0.0, 0.0], step * 45)


def flat_distance(a, b):
    return math.hypot(a[0] - b[0], a[2] - b[2])


# ── the flight past the mast, ported from CutsceneController ────────────────

ROTOR_HUB = [0.0, 13.6, 0.4]  # its ROTOR_HUB: HelicopterModel's main rotor, over the pivot
MAST_STEP = 0.05  # its MAST_STEP
# buildStandInMast's: straight on, then out either way 15 degrees at a time.
STAND_IN_BEARINGS = (0,) + tuple(a for step in range(1, 12) for a in (step * 15, -step * 15)) + (180,)
FIXED_SHOTS = ("Inbound", "Spotted", "Touchdown", "Boarding", "DustOff")  # the shots whose camera stands still
LANDING_DISTANCES = (32, 40, 26, 48)  # pickLanding's
# pickLanding candidates (distance, compass step from straight ahead) a
# built-up map can hem in, for the sweep: the far half (a flank wins), and the
# far half and both flanks (only the side back toward the mast is left).
FAR_WALLED = frozenset((d, s) for d in LANDING_DISTANCES for s in (0, 1, 2, 10, 11))
ALL_BUT_MAST_SIDE = frozenset((d, s) for d in LANDING_DISTANCES for s in (0, 1, 2, 3, 9, 10, 11))


class _Noting(dict):
    """A frame that notes which of its fields are read."""

    def __init__(self, fr, noted):
        super().__init__(fr)
        self.noted = noted

    def __getitem__(self, key):
        self.noted.add(key)
        return dict.__getitem__(self, key)

    def get(self, key, default=None):
        self.noted.add(key)
        return dict.get(self, key, default)


_SEGMENTS = {}  # (t0, t1): that flight's samples split where the shot changes, with what each stretch reads
_PIECES = {}


def flight_segments(fr, t0, t1):
    """The samples of a flight from t0 to t1, every MAST_STEP, split where the
    shot changes: (first, last + 1, the frame's fields helicopter() reads over
    them), learnt the first time that flight is flown. helicopter() reads by
    the time alone, so a field it starts reading splits the stretches by
    itself."""
    segments = _SEGMENTS.get((t0, t1))
    if segments is None:
        steps = int(math.floor((t1 - t0) / MAST_STEP + 0.5))
        segments, first = [], 0
        for k in range(1, steps + 2):
            if k > steps or shot_at(t0 + k * MAST_STEP) != shot_at(t0 + first * MAST_STEP):
                noted = set()
                probe = _Noting(fr, noted)
                for j in range(first, k):
                    helicopter(t0 + j * MAST_STEP, probe)
                segments.append((first, k, tuple(sorted(noted))))
                first = k
        _SEGMENTS[(t0, t1)] = segments
    return segments


def flight_path(fr, t0, t1):
    """CutsceneController.flightPath: the helicopter's pivot height and its
    rotor hub (ROTOR_HUB) every MAST_STEP from t0 to t1, as (y, x, z). Each
    shot's stretch of it is kept by what that stretch is made of
    (flight_segments), so the frames, layouts and masts the sweep tries fly
    each stretch once: a hover or a way out changes only the stretches it is
    part of."""
    path = []
    for first, last, fields in flight_segments(fr, t0, t1):
        key = (t0, first, last) + tuple(tuple(v) if isinstance(v, list) else v for v in (fr[f] for f in fields))
        piece = _PIECES.get(key)
        if piece is None:
            piece = []
            for k in range(first, last):
                cf = helicopter(t0 + k * MAST_STEP, fr)
                hub = cf * ROTOR_HUB
                piece.append((cf.p[1], hub[0], hub[2]))
            _PIECES[key] = piece
        path.extend(piece)
    return path


def whole_flight(fr):
    """The flight every mast is tested against: the Sighting to the end."""
    return flight_path(fr, SHOT["Sighting"][0], CUT["Duration"])


def mast_clearance(path, axis, top):
    """CutsceneController.mastClearance: how near, flat across, the hub passes
    the axis of a mast standing at `axis` while the helicopter is lower than
    its top light `top` (a stud of margin for the light); math.inf if never."""
    nearest = math.inf
    ax, az, limit = axis[0], axis[2], top + 1
    for y, x, z in path:
        if y < limit:
            gap = math.hypot(x - ax, z - az)
            if gap < nearest:
                nearest = gap
    return nearest


def fixed_cameras(fr, base, crown):
    """Where every fixed shot's camera stands (FIXED_SHOTS, Reduce Motion off
    and on) with the radio mast at `base`, its top light `crown` over it: the
    Inbound, Touchdown and DustOff cameras step round a mast in their way, so
    where they stand depends on where it goes up."""
    trial = dict(fr, beaconFoot=base, beacon=add(base, [0, crown, 0]))
    cameras = []
    for name in FIXED_SHOTS:
        a, b = SHOT[name]
        for reduced in (False, True):
            cameras.append(camera((a + b) / 2, trial, reduced, trial["lz"])[0])
    return cameras


def stand_in_room(fr, base, crown):
    """buildStandInMast's roomAt: a mast at `base` leaves the team at least
    MastFromTeam and every fixed camera at least MastFromCamera, flat."""
    return flat_distance(base, fr["board"]) >= CUT["MastFromTeam"] and all(
        flat_distance(base, spot) >= CUT["MastFromCamera"] for spot in fixed_cameras(fr, base, crown))


def stand_in_foot(fr):
    """CutsceneController.buildStandInMast's spot on level open ground:
    StandInMastDistance from the landing zone on the first of
    STAND_IN_BEARINGS (straight on beyond it from the team, then out either
    way) that the whole flight passes clear, the hub at least MastClearance
    from it, with room round it for the team and every fixed camera
    (stand_in_room); failing every one, the clearest, those with that room
    first."""
    away = mul(flat(sub(fr["board"], fr["lz"])), -1)
    path = whole_flight(fr)
    crown = CUT["StandInMastHeight"] + 0.9  # the top light's centre
    best, best_score = None, -math.inf
    for angle in STAND_IN_BEARINGS:
        base = add(fr["lz"], mul(rotate_y(away, angle), CUT["StandInMastDistance"]))
        clear = mast_clearance(path, base, base[1] + crown)
        roomy = stand_in_room(fr, base, crown)
        if clear >= CUT["MastClearance"] and roomy:
            return base
        score = clear + (1e6 if roomy else 0.0)
        if score > best_score:
            best, best_score = base, score
    return best


LANDING_REACH = 48  # previewFrame's: pickLanding looks no further out (LANDING_DISTANCES)
LANDING_WIDE = 12  # previewFrame's: how far off the line ahead the mast's foot must stand


def landing_forward(forward, board, foot):
    """previewFrame's line ahead for pickLanding, turned off a mast standing
    on it: a foot ahead of the team nearer than LANDING_REACH and within
    LANDING_WIDE of the line turns it just far enough that the foot is
    LANDING_WIDE off it (away from the side the foot was on), or the landing
    zone could go straight past the mast, and Spotted, from just behind the
    team, watch the helicopter hover through it."""
    if foot is None:
        return forward
    to_foot = [foot[0] - board[0], 0.0, foot[2] - board[2]]
    along = dot(to_foot, forward)
    beside = dot(to_foot, cross(forward, UP))
    if along <= 0 or along >= LANDING_REACH or abs(beside) >= LANDING_WIDE:
        return forward
    turn = math.degrees(math.asin(min(1.0, LANDING_WIDE / length(to_foot))))
    return rotate_y(unit(to_foot), turn if beside >= 0 else -turn)


def landing(board, forward, foot=None, walled=frozenset()):
    """CutsceneController.pickLanding on level ground under open sky, with the
    candidates in `walled` hemmed in (half the rotor's rays blocked, no sky
    overhead), and never within LandingFromMast of the mast's foot."""
    def near_mast(point):
        return foot is not None and flat_distance(point, foot) < CUT["LandingFromMast"]

    best, best_score = None, -math.inf
    for distance in LANDING_DISTANCES:
        for step in range(12):
            ground = add(board, mul(rotate_y(forward, step * 30), distance))
            if near_mast(ground):
                continue
            room = 4 * 3 if (distance, step) in walled else 8 * 3 + 8
            score = room + math.cos(math.radians(step * 30)) * 1.5
            if score > best_score:
                best, best_score = ground, score
    if best is None:
        best = add(board, mul(forward, 32))
        if near_mast(best):
            best = add(board, mul(flat(sub(board, foot)), 32))
    return best


def preview_picks(to_team, clear_in=None, clear_out=None, open_=None, reads_in=None):
    """previewFrame's inbound and outbound. Under open sky, where every
    bearing is equally open, the inbound is the compass bearing nearest the
    far side (-toTeam), the first of a tie; the outbound, never over the
    team's heads, is one of the two at right angles to it, the one leaning
    further from the team (the first of a tie). Where walls make some
    bearings less open, open_ is each compass step's openness, 0 to 1 (None:
    all open), and is scored as previewFrame scores it. With a mast known
    beforehand, clear_in(step) and clear_out(step) are how near the rotor
    passes it flying in or out along a compass step: a bearing passing under
    MastClearance is not flown unless every one does, and then the clearest
    is. Of the ways in that pass it, one whose Sighting reads (reads_in(step),
    sighting_reads) is flown before any that does not, however open.
    Returns the compass step of the inbound, the outbound picked, and the
    two at right angles to the inbound."""
    away = mul(to_team, -1)

    def sky(step):
        return 4.0 if open_ is None else open_[step] * 4

    def first_clear(scores, clear, reads=None):
        # The best score passing the mast, the first of a tie as previewFrame
        # takes it (one that reads(step) before any that does not); if none
        # passes, the clearest, the first of a tie.
        ranked = sorted(scores, key=lambda pair: (-pair[1], pair[0]))
        if clear is None:
            return ranked[0][0]
        first = None
        for step, _ in ranked:
            if clear(step) >= CUT["MastClearance"]:
                if reads is None or reads(step):
                    return step
                if first is None:
                    first = step
        if first is not None:
            return first
        return max((step for step, _ in scores), key=clear)

    k_in = first_clear([(step, sky(step) + dot(compass(step), away) * 1.5) for step in range(8)], clear_in, reads_in)
    inbound = compass(k_in)
    outs = [step for step in range(8) if dot(compass(step), to_team) <= 0.01]
    k_out = first_clear([(step, sky(step) + dot(compass(step), away) * 0.8 - max(dot(compass(step), inbound), 0) * 3)
                         for step in outs], clear_out)
    return k_in, compass(k_out), [compass((k_in + 2) % 8), compass((k_in + 6) % 8)]


def resolve_beacon(fr, top, foot):
    """CutsceneController.resolveBeacon with nothing in the way: the camera
    stands off the mast away from the helicopter halfway through the
    Sighting, its distances grown with the mast's height."""
    fr["beacon"] = top
    fr["beaconFoot"] = foot
    sa, sb = SHOT["Sighting"]
    far = helicopter((sa + sb) / 2, fr).p
    fr["beaconView"] = flat(sub(top, far))
    height = max(top[1] - foot[1], 8)
    near = max(CUT["BeaconStandIn"], min(50, height * 0.18))
    fr["beaconIn"] = near
    fr["beaconOut"] = near + max(CUT["BeaconStandOff"] - CUT["BeaconStandIn"], min(40, height * 0.12))
    fr["beaconOffset"] = CUT["BeaconOffset"] * near / CUT["BeaconStandIn"]


def window(path, t0, t1):
    """The part of a whole_flight path from t0 to t1."""
    start = SHOT["Sighting"][0]
    return path[int(round((t0 - start) / MAST_STEP)):int(round((t1 - start) / MAST_STEP)) + 1]


def example_frame(door_rest, layout="beacon", team=EXAMPLE_TEAM, out_choice=None, hover=0.0,
                  height=EXAMPLE_MAST, stand=STAND, inbound_step=0, walled=frozenset(), open_=None, look=None):
    """A frame as the preview builds one on open ground, in `layout`.

    team: the bearing from the landing zone to you, in degrees. out_choice:
    None for previewFrame's own outbound, or 0 or 1 for either of the two at
    right angles to its inbound. height: the Finale Beacon's top light above
    its foot (the stand-in mast is always StandInMastHeight). inbound_step: 0
    for previewFrame's open-ground inbound; any other step round the compass
    from it is the pick a built-up map can force, where a bearing nearer the
    far side is walled in. walled: pickLanding's candidates hemmed in round
    you (FAR_WALLED, ALL_BUT_MAST_SIDE), which move the landing zone off your
    far side from a Finale Beacon; `team` is then your bearing from where it
    would have been. open_: how open each compass step's sky is (see
    preview_picks), None for open ground. look: None when standNearMast moved
    you `stand` studs from the Finale Beacon's foot (previewFrame prefers your
    far side from it); degrees when it found no room and left you `stand`
    studs off it, previewFrame looking ahead of where your camera looks, that
    many degrees round from straight away from the mast.

    Beside a Finale Beacon previewFrame knows the mast first: the landing zone
    keeps LandingFromMast from its foot and is not looked for straight past it
    (landing_forward), the ways in and out pass it clear, and of the ways in,
    one whose Sighting reads is flown first (preview_picks). fr["past_mast"]
    is False for an inbound or outbound forced on it here that passes the
    mast, and fr["flown"] for any frame previewFrame would never fly: one
    passing the mast, or a forced inbound whose Sighting does not read while
    another way in clear of the mast reads. With none, the stand-in mast goes
    up where the flight passes it clear, with room round it for the team and
    every fixed camera (stand_in_foot)."""
    to_team = bearing(team)
    board = mul(to_team, 32)
    lz = [0.0, 0.0, 0.0]
    foot = top = None
    if layout == "beacon":
        foot = add(board, mul(to_team, stand))
        top = add(foot, [0, height, 0])
        if walled or look is not None:
            forward = mul(to_team, -1) if look is None else rotate_y(mul(to_team, -1), look)
            lz = landing(board, landing_forward(forward, board, foot), foot, walled)
            to_team = flat(sub(board, lz))
    fr = {"lz": lz, "facing": unit(cross(to_team, UP)), "hover": float(hover), "board": board}
    clear_in = clear_out = reads_in = None
    if foot is not None:
        def trial(step):
            return dict(fr, inbound=compass(step), outbound=compass(step))

        def clear_in(step):
            return mast_clearance(flight_path(trial(step), SHOT["Sighting"][0], SHOT["Inbound"][1]), foot, top[1])

        def clear_out(step):
            return mast_clearance(flight_path(trial(step), SHOT["DustOff"][0], CUT["Duration"]), foot, top[1])

        def reads_in(step):
            sight = dict(trial(step), beacon=top, beaconFoot=foot)
            sight["beaconView"], sight["beaconIn"], sight["beaconOut"], sight["beaconOffset"] = stand_off(sight)
            return sighting_reads(sight)

    k_in, picked, outbounds = preview_picks(to_team, clear_in, clear_out, open_, reads_in)
    if inbound_step:
        k_in = (k_in + inbound_step) % 8
        outbounds = [compass((k_in + 2) % 8), compass((k_in + 6) % 8)]
        # Off open ground the outbound depends on the walls; never over the
        # team's heads (see CutsceneTimeline.camera's DustOff).
        picked = min(outbounds, key=lambda d: dot(d, to_team))
    fr["inbound"] = compass(k_in)
    fr["outbound"] = picked if out_choice is None else outbounds[out_choice]
    fr["door"] = parked(fr) * door_rest
    fr["layout"] = layout
    fr["past_mast"] = True
    if foot is not None and (inbound_step or out_choice is not None):
        path = whole_flight(fr)
        flown_in = mast_clearance(window(path, SHOT["Sighting"][0], SHOT["Inbound"][1]), foot, top[1])
        flown_out = mast_clearance(window(path, SHOT["DustOff"][0], CUT["Duration"]), foot, top[1])
        fr["past_mast"] = min(flown_in, flown_out) >= CUT["MastClearance"]
    fr["flown"] = fr["past_mast"]
    if fr["flown"] and inbound_step and reads_in is not None and not reads_in(k_in):
        fr["flown"] = not any(clear_in(step) >= CUT["MastClearance"] and reads_in(step) for step in range(8))
    if layout == "standin":
        foot = stand_in_foot(fr)
        top = add(foot, [0, CUT["StandInMastHeight"] + 0.9, 0])
    resolve_beacon(fr, top, foot)
    return fr


def team_starts(fr):
    """A full team: three teammates spread round you, then you; you board last."""
    return [
        add(fr["board"], [-3.5, 0.0, 1.5]),
        add(fr["board"], [4.0, 0.0, 3.0]),
        add(fr["board"], [-1.0, 0.0, 7.5]),
        list(fr["board"]),
    ]


# ── checks ──────────────────────────────────────────────────────────────────

ASPECT = 16 / 9


def on_screen(pos, look, fov, point):
    """Where point lands in the camera's frame, -1..1 each way (Roblox's
    FieldOfView is vertical), or None when it is behind the camera."""
    f = unit(sub(look, pos))
    r = unit(cross(f, UP))
    u = cross(r, f)
    d = sub(point, pos)
    z = dot(d, f)
    if z <= 0.5:
        return None
    k = math.tan(math.radians(fov) / 2)
    return dot(d, r) / z / k / ASPECT, dot(d, u) / z / k


def in_frame(pos, look, fov, point, margin=0.92):
    xy = on_screen(pos, look, fov, point)
    if xy is None:
        return False
    # The letterbox covers the top and bottom CUT.Letterbox of the screen.
    limit_y = (1 - 2 * CUT["Letterbox"]) * margin
    return abs(xy[0]) <= margin and abs(xy[1]) <= limit_y


def rotation_between(a, b):
    m = mat_mul([[a.R[j][i] for j in range(3)] for i in range(3)], b.R)
    c = (m[0][0] + m[1][1] + m[2][2] - 1) / 2
    return math.degrees(math.acos(max(-1.0, min(1.0, c))))


def pops(series, floor):
    """Indexes where a step is far bigger than the steps either side of it:
    a jump, at any speed."""
    return [i for i in range(1, len(series) - 1) if series[i] > 3 * max(series[i - 1], series[i + 1]) + floor]


# The boarding's own rules, and why these numbers.
#
# SPRINT_MAX: no stand-in is moved faster than half again RunSpeed, a sprint.
# ROOM: no two roots nearer than this while both can be seen and one of them
# is boarding (the real bodies waiting stand where their players left them).
# The body boxes are the figure's (figure()): a walk, a turn round or a sit
# may brush a body already sat by up to BRUSH (a hand on a shoulder, a sleeve
# past a knee, as the install verifier allows sitters' arms to touch), and a
# leg or the torso may graze a bench's pan by up to GRAZE; nothing more.
SPRINT_MAX = 1.5 * CUT["RunSpeed"]
ROOM = 2.0
BRUSH = 0.3
GRAZE = 0.1
BOARD_STEP = 0.025  # seconds between the samples the boarding's rules look at
CLIMB_SAMPLES = 16  # through each stage of a climb, for the feet and the head at the door
FOOT = 0.475  # half a foot's length: the leg boxes' depth
HEAD_TOP = (-0.625, -0.3125, 0.0, 0.3125, 0.625)  # across the top of the figure's head
BOARD_HOVERS = (2.0, 4.0, 6.0)
BOARD_TEAMS = tuple(range(1, int(CUT["PassengerCap"]) + 1))


def board_starts(fr, count, scenario=None):
    """Where a team of `count` stands, you last on the board point: three
    teammates round you (team_starts), then four more, each 3 to 5 studs off
    the others. scenario "lens": the first teammate stands out beyond the
    Boarding camera, so their run would pass through its lens. "moving": the
    first walks away from the helicopter at a walk until just before their
    run would have started, and the second toward it."""
    base = team_starts(fr)[:3]
    more = [add(fr["board"], [3.5, 0.0, -2.5]), add(base[0], [-3.0, 0.0, 1.0]), add(base[1], [3.0, 0.0, 1.0]),
            add(base[2], [0.0, 0.0, 3.0])]
    starts = (base + more)[:count - 1] + [list(fr["board"])]
    if scenario == "lens" and count > 1:
        lens = boarding_view(fr)[0]
        out = flat(sub(lens, door_ground(fr)))
        starts[0] = add([lens[0], fr["board"][1], lens[2]], mul(out, 6))
    if scenario == "moving" and count > 2:
        first, second = starts[0], starts[1]
        away = flat(sub(first, fr["lz"]))
        toward = flat(sub(fr["lz"], second))

        def walking(t, s=first, d=away):
            return add(s, mul(d, 8 * clamp01((t - 16.0) / 2.5) * 2.5))

        def coming(t, s=second, d=toward):
            return add(s, mul(d, 8 * clamp01((t - 16.0) / 1.5) * 1.5))

        starts[0], starts[1] = walking, coming
    return starts


def pose_boxes(root, pose, floor=None):
    """The figure's boxes in `pose` at `root` (turned about the vertical only):
    (centre, x axis and z axis flat, half sizes, what)."""
    if pose == "sit":
        rows = [("Torso", (0.0, 0.0, 0.0), (1.0, 1.0, 0.5)), ("Head", (0.0, 1.75, 0.0), (0.625, 0.625, 0.625))]
        for x in (-0.5, 0.5):
            rows += [("Thigh", (x, -1.0, -0.8), (0.475, 0.475, 1.0)), ("Shin", (x, -2.2, -1.6), (0.475, 1.0, 0.475))]
        rows += [("Arm", (x, -0.2, -0.6), (0.475, 0.475, 0.95)) for x in (-1.45, 1.45)]
    else:
        swing = math.radians(12 if pose == "walk" else 0)
        rows = [("Torso", (0.0, 0.0, 0.0), (1.0, 1.0, 0.5)), ("Head", (0.0, 1.75, 0.0), (0.625, 0.625, 0.625))]
        for x, a, top, what in ((-0.5, swing, -1.0, "Leg"), (0.5, -swing, -1.0, "Leg"), (-1.45, -swing, 0.9, "Arm"),
                                (1.45, swing, 0.9, "Arm")):
            c, s = math.cos(a), math.sin(a)
            rows.append((what, (x, top - c, -s), (0.475, abs(c) + 0.475 * abs(s), abs(s) + 0.475 * abs(c))))
    out = []
    ax = unit([root.R[0][0], 0.0, root.R[2][0]])
    az = unit([root.R[0][2], 0.0, root.R[2][2]])
    for what, offset, half in rows:
        centre = _point(root, offset)
        if what == "Shin" and floor is not None and centre[1] - half[1] < floor:
            # A sitter's shins stop at the floor (the figure's are a little long).
            bottom, top = floor, centre[1] + half[1]
            centre = [centre[0], (bottom + top) / 2, centre[2]]
            half = (half[0], max((top - bottom) / 2, 0.01), half[2])
        out.append((centre, ax, az, half, what))
    return out


def part_box(row):
    """A model part as a box turned about the vertical only, or None."""
    R = row["cf"].R
    if abs(R[1][1] - 1) > 1e-6:
        return None
    sx, sy, sz = row["size"]
    half = (sx / 2, sy / 2, sz / 2)
    if row.get("shape") == "Cylinder":
        q = min(sy, sz) / 2
        half = (sx / 2, q, q)
    return (list(row["cf"].p), unit([R[0][0], 0.0, R[2][0]]), unit([R[0][2], 0.0, R[2][2]]), half, row["name"])


def box_depth(a, b):
    """How deep two boxes turned about the vertical only overlap: the least
    overlap along each of their axes and the vertical; 0 apart."""
    (ca, xa, za, ha, _), (cb, xb, zb, hb, _) = a, b
    depth = min(ca[1] + ha[1], cb[1] + hb[1]) - max(ca[1] - ha[1], cb[1] - hb[1])
    if depth <= 0:
        return 0.0
    d = [cb[0] - ca[0], cb[2] - ca[2]]
    for axis in (xa, za, xb, zb):
        n = [axis[0], axis[2]]
        ra = ha[0] * abs(xa[0] * n[0] + xa[2] * n[1]) + ha[2] * abs(za[0] * n[0] + za[2] * n[1])
        rb = hb[0] * abs(xb[0] * n[0] + xb[2] * n[1]) + hb[2] * abs(zb[0] * n[0] + zb[2] * n[1])
        depth = min(depth, ra + rb - abs(d[0] * n[0] + d[1] * n[1]))
        if depth <= 0:
            return 0.0
    return depth


def door_geometry(heli_kit):
    """From the model: the hull's band at the door (x), the sill's top, the
    door's top (the lintel's underside) and its band, and the benches' pans,
    all in the helicopter's frame."""
    rows = {}
    for row in heli_kit.parts:
        rows.setdefault(row["name"], []).append(row)
    door_rest = rows["Door"][0]["cf"].p
    sill = rows["Door Sill"][0]
    sill_x = (sill["cf"].p[0] - sill["size"][0] / 2, sill["cf"].p[0] + sill["size"][0] / 2)
    hull_x = sill_x
    for rail in rows.get("Door Rail", []):
        if rail["cf"].p[1] < door_rest[1] + 0.1:
            hull_x = (min(hull_x[0], rail["cf"].p[0] - rail["size"][0] / 2), hull_x[1])
    lintel = None
    for wall in rows.get("Left Wall", []):
        p, s = wall["cf"].p, wall["size"]
        if p[2] - s[2] / 2 <= door_rest[2] <= p[2] + s[2] / 2 and p[1] - s[1] / 2 > door_rest[1] + 2:
            if lintel is None or p[1] - s[1] / 2 < lintel[0]:
                lintel = (p[1] - s[1] / 2, (p[0] - s[0] / 2, p[0] + s[0] / 2))
    pans = [box for box in (part_box(row) for row in rows.get("Bench", [])) if box is not None]
    return {"hull_x": hull_x, "sill_top": door_rest[1] + 0.1, "lintel": lintel, "pans": pans}


def check_boarding(fr, centre, plans, geometry):
    """The boarding's rules for one frame: everybody placed, no hop higher
    than HopMaxRise, feet over the sill and the head under the door's top
    while crossing the hull, nobody faster than SPRINT_MAX, no two roots
    nearer than ROOM, no run within LensClear of the Boarding camera, each
    boarder in frame from the end of their run until sat, walks, turns and
    sits clear of everybody already sat (BRUSH) and of the benches' pans
    (GRAZE), and everybody sat before the dust-off."""
    problems = []
    a, b = SHOT["Boarding"]
    for plan in plans:
        who = "boarder %d" % plan["index"]
        if plan["place"] is None:
            problems.append("%s has nowhere to go and fades out in the door" % who)
        if plan["sit_end"] > SHOT["DustOff"][0]:
            problems.append("%s is still boarding when the dust-off starts (sat at %.2f)" % (who, plan["sit_end"]))
        for stage in plan["climb"]:
            if stage["kind"] == "hop":
                rise = stage["to"][1] - stage["frm"][1]
            elif stage["kind"] == "sithop":
                rise = stage["seat"].p[1] + SEAT_HEIGHT - (stage["frm"][1] + ROOT_HEIGHT)
            else:
                continue
            if rise > CUT["HopMaxRise"] + 1e-6:
                problems.append("%s hops %.2f studs up at t=%.2f (HopMaxRise %.1f)"
                                % (who, rise, stage["t0"], CUT["HopMaxRise"]))
            for k in range(CLIMB_SAMPLES + 1):
                u = k / CLIMB_SAMPLES
                root, pose = climb_root(stage, u, ROOT_HEIGHT, SEAT_HEIGHT)
                if stage["kind"] == "hop":
                    up, inward, arc, _ = hop(u, 1.0, 1.0)
                    frm, to = stage["frm"], stage["to"]
                    feet = [frm[0] + (to[0] - frm[0]) * inward, frm[1] + (to[1] - frm[1]) * up + arc]
                elif pose == "jump":
                    feet = [root.p[0], root.p[1] - ROOT_HEIGHT]
                else:
                    feet = None
                hull = geometry["hull_x"]
                if (feet is not None and feet[0] + FOOT > hull[0] and feet[0] - FOOT < hull[1]
                        and feet[1] < geometry["sill_top"] - 0.02):
                    problems.append("%s's feet cross the hull %.2f below the sill at t=%.2f"
                                    % (who, geometry["sill_top"] - feet[1], stage["t0"] + (stage["t1"] - stage["t0"]) * u))
                    break
                low, band = geometry["lintel"] or (math.inf, (0.0, 0.0))
                if abs(root.p[0] - (band[0] + band[1]) / 2) < 1.5 and root.p[1] + 3.3 > low:
                    # The top of the head (the figure's, 1.25 across) under the door's top.
                    over = max([0.0] + [p[1] - low for p in (_point(root, (x, 2.375, z)) for x in HEAD_TOP
                                                             for z in HEAD_TOP) if band[0] < p[0] < band[1]])
                    if over > 0.03:
                        problems.append("%s's head passes %.2f into the top of the door at t=%.2f"
                                        % (who, over, stage["t0"] + (stage["t1"] - stage["t0"]) * u))
                        break
    lens = boarding_view(fr)[0]
    t0 = min(p["run_from"] for p in plans) - BOARD_STEP
    t1 = max(p["sit_end"] for p in plans) + 0.3
    last = {}
    seated = {}
    worst = {}
    steps = int((t1 - t0) / BOARD_STEP) + 1
    still = parked(fr)
    inv_still = inverse(still)
    for k in range(steps):
        t = t0 + k * BOARD_STEP
        # Parked through the Boarding shot (helicopter() then is parked()).
        landed = a <= t < SHOT["DustOff"][0]
        cf = still if landed else helicopter(t, fr)
        inv = inv_still if landed else inverse(cf)
        now = []
        for plan in plans:
            root, pose, fade = stand_in_at(plan, t, cf)
            waiting = t < plan["run_from"]
            # A teammate beyond RunFromMax is hidden as their stand-in appears
            # RunFromMax out: no move.
            appears = t - BOARD_STEP < plan["run_from"] and flat_distance(plan["from"], plan["live"](plan["run_from"])) > 1e-6
            if not waiting and not appears and plan["index"] in last:
                speed = length(sub(root.p, last[plan["index"]])) / BOARD_STEP
                if speed > SPRINT_MAX:
                    worst.setdefault(("speed", plan["index"]), "boarder %d moves at %.1f studs/s at t=%.2f (the most"
                                     " is %.1f)" % (plan["index"], speed, t, SPRINT_MAX))
            last[plan["index"]] = root.p
            if plan["run_from"] <= t < plan["at"]:
                gap = math.hypot(root.p[0] - lens[0], root.p[2] - lens[2])
                if gap < CUT["LensClear"] - 0.05:
                    worst.setdefault(("lens", plan["index"]), "boarder %d runs %.2f studs from the Boarding camera at"
                                     " t=%.2f (LensClear %.1f)" % (plan["index"], gap, t, CUT["LensClear"]))
            if fade < 1:
                now.append((plan, root, pose, waiting))
        for i in range(len(now)):
            for j in range(i + 1, len(now)):
                (p, rp, _, wp), (q, rq, _, wq) = now[i], now[j]
                if wp and wq:
                    continue
                gap = length(sub(rp.p, rq.p))
                if gap < ROOM:
                    worst.setdefault(("room", p["index"], q["index"]), "boarders %d and %d come %.2f studs apart at"
                                     " t=%.2f" % (p["index"], q["index"], gap, t))
        # Inside: walks, turns and sits against everybody sat, and the pans.
        floor = geometry["sill_top"]
        for plan, root, pose, _ in now:
            if plan["place"] is None or t < plan["climb_end"]:
                continue
            index = plan["index"]
            local = _times(inv, root)
            if t >= plan["sit_end"]:
                if index not in seated:
                    seated[index] = pose_boxes(local, pose, floor if pose == "sit" else None)
                continue
            mine = pose_boxes(local, pose, floor if pose == "sit" else None)
            for other, boxes in seated.items():
                if length(sub(boxes[0][0], local.p)) > 4.5:
                    continue
                for box in mine:
                    for theirs in boxes:
                        if box[4] == "Arm" and theirs[4] not in ("Torso", "Head"):
                            continue
                        if theirs[4] == "Arm" and box[4] not in ("Torso", "Head"):
                            continue
                        depth = box_depth(box, theirs)
                        if depth > BRUSH:
                            worst.setdefault(("brush", index, other), "boarder %d's %s goes %.2f into boarder %d's %s,"
                                             " sat, at t=%.2f" % (index, box[4].lower(), depth, other,
                                                                  theirs[4].lower(), t))
            for box in mine:
                if box[4] == "Arm":
                    continue
                for pan in geometry["pans"]:
                    depth = box_depth(box, pan)
                    if depth > GRAZE:
                        worst.setdefault(("pan", index), "boarder %d's %s goes %.2f into a bench at t=%.2f"
                                         % (index, box[4].lower(), depth, t))
    problems += list(worst.values())
    # In frame through the Boarding shot from the end of the run until sat.
    for plan in plans:
        for k in range(40):
            t = plan["at"] - 0.3 + (plan["sit_end"] + 0.8 - plan["at"]) * k / 39
            if t < a or t >= b:
                continue
            cf = still
            root, _, fade = stand_in_at(plan, t, cf)
            if fade >= 1:
                continue
            pos, look, fov, _, _ = camera(t, fr, False, cf * centre)
            for point, what in ((root.p, "body"), (add(root.p, [0, 1.8, 0]), "head")):
                if not in_frame(pos, look, fov, point):
                    xy = on_screen(pos, look, fov, point)
                    problems.append(
                        "Boarding: boarder %d's %s is out of frame at t=%.2f (%s)"
                        % (plan["index"], what, t, "behind the camera" if xy is None else "at %.2f, %.2f" % xy))
                    break
    return problems


# The shot-design rules, and why these numbers.
#
# Screen direction. The 180-degree rule: across a cut the helicopter keeps
# facing the same way on screen, or the audience reads it as turned round.
# screen_side() measures which way it faces as the nose's offset from the
# airframe's centre across the screen, over what that offset would be seen
# side-on. Under NEUTRAL (a fifth: within about 12 degrees of head-on or
# tail-on) the view sets no direction, and a neutral shot may be cut to from
# either side, as the rule allows.
NEUTRAL = 0.2
# Jump cuts. The 30-degree rule: two shots of the same subject cut together
# read as a jump unless the angle on it changes by about 30 degrees, or the
# framing changes clearly. JUMP_ANGLE is 30 less a margin for the look
# target not sitting exactly on the subject; JUMP_MOVE is 15 studs, which
# from the 30 to 40 studs these cameras stand off their subjects swings the
# angle on it by 20 to 27 degrees, or, along the line of sight, changes its
# size on screen by a quarter or more.
JUMP_ANGLE = 25.0
JUMP_MOVE = 15.0
# The Sighting through the finale's night fog (FogEnd about 500): the
# helicopter within SIGHTING_FAR studs of the camera before the pilot's line
# and SIGHTING_NEAR from it on, and the lens swinging onto it no faster
# than PAN_LIMIT degrees a second, a pan the eye follows, never a whip.
SIGHTING_FAR = 380.0
SIGHTING_NEAR = 300.0
PAN_LIMIT = 45.0
# The radio mast in front of the helicopter. The camera's own checks only
# look from what a shot must see out to where its camera stands, never along
# the line to the helicopter as it flies; and even there they stop a fixed
# shot's camera in front of a Finale Beacon's huts, legs and columns (a stud
# or more across) but see through its thin and invisible parts, a lattice's
# struts or a guy wire, and through all of a stand-in mast. So it is the
# Timeline's to keep the shots that follow the helicopter from watching it
# through the mast (mastInTheWay): the mast's axis within MAST_CLEAR studs of
# the line to the airframe's centre cuts through the middle of it on screen,
# and over a quarter of a shot like that hides it. MAST_SHOTS are held to it:
# the approach, the hover over the team, the descent, the dust-off; Reduce
# Motion on or off where its camera stands somewhere else (Touchdown's).
MAST_CLEAR = 3.0
MAST_SHOTS = ("Inbound", "Spotted", "Touchdown", "DustOff")


_AT_FIELDS = {}  # a moment: the frame's fields helicopter() reads at it
_AT = {}


def view(t, fr, centre, reduced=False):
    """The helicopter's CFrame and centre at t, and the camera on it. The
    helicopter is kept by the fields helicopter() reads at t, learnt the
    first time t is flown: the checks look at the same moments in every
    frame, and the frames the sweep tries share most of their flight."""
    fields = _AT_FIELDS.get(t)
    if fields is None:
        noted = set()
        helicopter(t, _Noting(fr, noted))
        fields = _AT_FIELDS[t] = tuple(sorted(noted))
    key = (t, tuple(centre)) + tuple(tuple(v) if isinstance(v, list) else v for v in (fr[f] for f in fields))
    flown = _AT.get(key)
    if flown is None:
        cf = helicopter(t, fr)
        flown = _AT[key] = (cf, cf * centre)
    cf, heli = flown
    pos, look, fov, _, _ = camera(t, fr, reduced, heli)
    return cf, heli, pos, look, fov


def angle_between(a, b):
    return math.degrees(math.acos(max(-1.0, min(1.0, dot(unit(a), unit(b))))))


def screen_side(cf, heli, pos, look, fov, nose):
    """Which way the helicopter faces on screen: +1 nose right, -1 nose left,
    near 0 head-on or tail-on (see NEUTRAL). None when its centre is out of
    frame."""
    if not in_frame(pos, look, fov, heli, 1.0):
        return None
    a = on_screen(pos, look, fov, heli)
    tip = cf * nose
    b = on_screen(pos, look, fov, tip)
    if b is None:
        # The nose is behind the lens: any point toward it lies the same way.
        tip = lerp(heli, tip, 0.25)
        b = on_screen(pos, look, fov, tip)
        if b is None:
            return None
    depth = dot(sub(heli, pos), unit(sub(look, pos)))
    side_on = length(sub(tip, heli)) / depth / math.tan(math.radians(fov) / 2) / ASPECT
    return (b[0] - a[0]) / side_on


def mast_between(fr, pos, point):
    """How far the radio mast's axis passes from the line from pos to point,
    seen from above, where that line passes the mast below its top light;
    None where it does not."""
    foot = fr["beaconFoot"]
    dx, dz = point[0] - pos[0], point[2] - pos[2]
    run = dx * dx + dz * dz
    if run < 1e-9:
        return None
    s = ((foot[0] - pos[0]) * dx + (foot[2] - pos[2]) * dz) / run
    if not 0.0 < s < 1.0 or pos[1] + (point[1] - pos[1]) * s > fr["beacon"][1]:
        return None
    return math.hypot(pos[0] + dx * s - foot[0], pos[2] + dz * s - foot[2])


def check_flight(times, frames):
    """No jumps or snaps in the helicopter or its searchlight, and the
    opening cut made under full black. Returns the problems and the
    helicopter's step and turn between frames (None when it goes NaN)."""
    problems = []
    if any(math.isnan(v) for cf in frames for v in cf.p):
        return ["the helicopter's position goes NaN"], None, None
    moves = [length(sub(frames[i + 1].p, frames[i].p)) for i in range(len(frames) - 1)]
    turns = [rotation_between(frames[i], frames[i + 1]) for i in range(len(frames) - 1)]
    for i in pops(moves, 0.05):
        problems.append("the helicopter jumps %.2f studs at t=%.3f" % (moves[i], times[i]))
    for i in pops(turns, 0.5):
        problems.append("the helicopter snaps %.1f degrees at t=%.3f" % (turns[i], times[i]))

    aims = [searchlight(t)[1] for t in times]
    for i in pops([abs(aims[i + 1] - aims[i]) for i in range(len(aims) - 1)], 0.02):
        problems.append("the searchlight snaps between the team and rest at t=%.3f" % times[i])

    # The cut from play to the mast happens under full black, held for a
    # moment (the real finale clears its horde under it), and the picture is
    # up by the time the climb starts.
    dip = CUT["Dip"]
    if min(black(t) for t in times if t <= dip / 2) < 0.999:
        problems.append("the opening dip is not fully black for its first %.2f s" % (dip / 2))
    if black(SHOT["Beacon"][0]) > 0.001:
        problems.append("the opening dip is still dark when the climb starts")
    return problems, moves, turns


def check_framing(fr, centre):
    """Each shot's subject in frame and its camera above ground, under
    Reduce Motion each fixed framing holding its subject at least half the
    shot, and none of MAST_SHOTS watching the helicopter through the mast
    (MAST_CLEAR) for over a quarter of it, Reduce Motion off, or on where its
    camera stands somewhere else."""
    problems = []
    for name, a, b in CUT["Shots"]:
        if name == "Fade":
            continue
        samples = [a + (b - a) * (k + 0.5) / 12 for k in range(12)]
        plain = {}
        for reduced in (False, True):
            shown = hidden = 0
            for t in samples:
                if name == "Boarding":
                    # About the people (check() frames them): here only the
                    # camera, which never looks for the helicopter.
                    if camera(t, fr, reduced, None)[0][1] < fr["lz"][1] + 1.5:
                        problems.append("%s camera underground at t=%.2f" % (name, t))
                    continue
                cf, heli, pos, look, fov = view(t, fr, centre, reduced)
                if pos[1] < fr["lz"][1] + 1.5:
                    problems.append("%s camera underground at t=%.2f" % (name, t))
                if not reduced:
                    plain[t] = pos
                if name in MAST_SHOTS and (not reduced or pos != plain[t]):
                    gap = mast_between(fr, pos, heli)
                    if gap is not None and gap < MAST_CLEAR:
                        hidden += 1
                subject, what = heli, "helicopter"
                if name == "Beacon" or (name == "Sighting" and t < a + CUT["SightingPan"] * 0.5 and not reduced):
                    subject, what = fr["beacon"], "mast's light"
                if in_frame(pos, look, fov, subject):
                    shown += 1
                elif not reduced:
                    xy = on_screen(pos, look, fov, subject)
                    problems.append(
                        "%s: the %s is out of frame at t=%.2f (%s)"
                        % (name, what, t, "behind the camera" if xy is None else "at %.2f, %.2f" % xy)
                    )
            if reduced and name != "Boarding" and shown < len(samples) // 2:
                problems.append(
                    "%s (Reduce Motion): the subject is in frame for only %d of %d samples"
                    % (name, shown, len(samples))
                )
            if hidden > len(samples) // 4:
                problems.append(
                    "%s%s: the mast stands in front of the helicopter for %d of %d samples"
                    % (name, " (Reduce Motion)" if reduced else "", hidden, len(samples))
                )
            elif hidden and name == "DustOff" and fr.get("layout") == "standin":
                # A stand-in mast goes up where the whole flight passes it
                # clear (stand_in_foot), so the helicopter never leaves behind
                # it at all; one standing straight on beyond the landing zone
                # did, for a sample or two.
                problems.append(
                    "DustOff: the stand-in mast stands in front of the helicopter leaving for %d of %d samples"
                    % (hidden, len(samples))
                )
    return problems


def check_cuts(fr, centre, nose):
    """At every cut: the helicopter facing the same way on screen either
    side of it whenever it is in frame on both, and the camera moved or
    turned enough that the cut is not a jump. A change of shot the camera
    flows straight through (the climb into the Sighting, the dust-off into
    the fade) is not a cut; the climb must flow into the Sighting. Under
    Reduce Motion each change of shot is a short dip to black between two
    fixed framings, and the helicopter keeps facing the same way across that
    too."""
    problems = []
    shots = CUT["Shots"]
    for index in range(1, len(shots)):
        before, name, t = shots[index - 1][0], shots[index][0], shots[index][1]
        cf0, heli0, p0, l0, f0 = view(t - 1e-3, fr, centre)
        cf1, heli1, p1, l1, f1 = view(t, fr, centre)
        moved = length(sub(p1, p0))
        turned = angle_between(sub(l0, p0), sub(l1, p1))
        if moved < 0.5 and turned < 1.0 and abs(f1 - f0) < 0.5:
            continue
        if name == "Sighting":
            problems.append(
                "Beacon to Sighting is a cut (%.1f studs, %.1f degrees): the climb should flow into the Sighting"
                % (moved, turned)
            )
            continue
        if moved < JUMP_MOVE and turned < JUMP_ANGLE:
            problems.append(
                "%s to %s is a jump cut at t=%.2f: the camera moves %.1f studs and turns %.1f degrees"
                % (before, name, t, moved, turned)
            )
        a = screen_side(cf0, heli0, p0, l0, f0, nose)
        b = screen_side(cf1, heli1, p1, l1, f1, nose)
        if a is not None and b is not None and min(abs(a), abs(b)) >= NEUTRAL and (a > 0) != (b > 0):
            problems.append(
                "%s to %s crosses the line at t=%.2f: the nose goes from screen %s to screen %s"
                % (before, name, t, "right" if a > 0 else "left", "right" if b > 0 else "left")
            )
    # Reduce Motion: the last clear frame before each dip (CutsceneTimeline.black
    # dips at every shot's start but the first and the fade) and the first after.
    half = CUT["ReduceMotionCut"] / 2
    for index in range(1, len(shots) - 1):
        before, name, t = shots[index - 1][0], shots[index][0], shots[index][1]
        a = screen_side(*view(t - half, fr, centre, True), nose)
        b = screen_side(*view(t + half, fr, centre, True), nose)
        if a is not None and b is not None and min(abs(a), abs(b)) >= NEUTRAL and (a > 0) != (b > 0):
            problems.append(
                "%s to %s (Reduce Motion) crosses the line at t=%.2f: the nose goes from screen %s to screen %s"
                % (before, name, t, "right" if a > 0 else "left", "right" if b > 0 else "left")
            )
    return problems


def check_sighting(fr, centre):
    """The Sighting reads through fog (SIGHTING_FAR, SIGHTING_NEAR) and its
    lens never whips (PAN_LIMIT). Returns the problems, and the farthest the
    helicopter is before the pilot's line and from it on, and the fastest the
    lens turns."""
    a, b = SHOT["Sighting"]
    line = a + CUT["SightingPan"]
    dt = 0.05
    far = near = pan = 0.0
    previous = None
    for k in range(int(round((b - a) / dt))):
        t = a + k * dt
        _, heli, pos, look, _ = view(t, fr, centre)
        distance = length(sub(heli, pos))
        if t < line:
            far = max(far, distance)
        else:
            near = max(near, distance)
        direction = sub(look, pos)
        if previous is not None:
            pan = max(pan, angle_between(previous, direction) / dt)
        previous = direction
    problems = []
    if far > SIGHTING_FAR:
        problems.append("Sighting: the helicopter is %.0f studs out before the pilot's line (fog: at most %.0f)"
                        % (far, SIGHTING_FAR))
    if near > SIGHTING_NEAR:
        problems.append("Sighting: the helicopter is %.0f studs out once the pilot sees it (fog: at most %.0f)"
                        % (near, SIGHTING_NEAR))
    if pan > PAN_LIMIT:
        problems.append("Sighting: the lens whips round at %.0f degrees a second (at most %.0f)" % (pan, PAN_LIMIT))
    return problems, far, near, pan


def check_mast(fr):
    """The flight past the radio mast. The rotor's hub never within
    MastClearance of the mast's axis while the helicopter is lower than its
    top light, from the Sighting to the end (CutsceneController's
    mastClearance), in every frame the preview flies: previewFrame drops a way
    in or out that would, past a mast it knows of, so a frame forced on it
    here that does (fr["past_mast"] False) is never flown. Beside a Finale
    Beacon, the landing zone at least LandingFromMast from its foot. And a
    stand-in mast at least MastFromTeam from the team and MastFromCamera from
    every place a fixed shot's camera stands, Reduce Motion on or off.
    Returns the problems, the hub's clearance (None for a frame never flown),
    the landing zone's distance from the foot, and a stand-in mast's from the
    nearest fixed camera (None beside a Finale Beacon)."""
    problems = []
    foot = fr["beaconFoot"]
    gap = flat_distance(fr["lz"], foot)
    clear = room = None
    if fr.get("past_mast", True):
        clear = mast_clearance(whole_flight(fr), foot, fr["beacon"][1])
        if clear < CUT["MastClearance"]:
            problems.append("the rotor's hub passes %.1f studs from the radio mast's axis below its top (at least %.0f)"
                            % (clear, CUT["MastClearance"]))
    if fr.get("layout") == "beacon" and gap < CUT["LandingFromMast"]:
        problems.append("the landing zone is %.1f studs from the Finale Beacon's foot (at least %.0f)"
                        % (gap, CUT["LandingFromMast"]))
    if fr.get("layout") == "standin":
        team = flat_distance(foot, fr["board"])
        if team < CUT["MastFromTeam"]:
            problems.append("the stand-in mast stands %.1f studs from the team (at least %.0f)"
                            % (team, CUT["MastFromTeam"]))
        names = ["%s%s" % (name, " (Reduce Motion)" if reduced else "") for name in FIXED_SHOTS
                 for reduced in (False, True)]
        spots = fixed_cameras(fr, foot, fr["beacon"][1] - foot[1])
        room, nearest = min(zip((flat_distance(foot, spot) for spot in spots), names))
        if room < CUT["MastFromCamera"]:
            problems.append("the stand-in mast stands %.1f studs from the %s camera (at least %.0f)"
                            % (room, nearest, CUT["MastFromCamera"]))
    return problems, clear, gap, room


def check(fr, centre, plans, nose=(0.0, 6.0, -13.0), door=None):
    """Every problem found in one frame, and the flight's numbers for the
    report. door: the model's door_geometry, for the boarding's rules."""
    dt = 0.005
    times = [i * dt for i in range(int(CUT["Duration"] / dt) + 1)]
    frames = [helicopter(t, fr) for t in times]
    problems, moves, turns = check_flight(times, frames)
    if moves is None:
        return problems, {}

    # Each boarder: a smooth path from the moment the stand-in appears, and
    # the boarding's rules (check_boarding), the Boarding shot framing each.
    for plan in plans:
        path = [(t, stand_in_at(plan, t, cf)[0]) for t, cf in zip(times, frames) if t >= plan["run_from"]]
        steps = [length(sub(path[i + 1][1].p, path[i][1].p)) for i in range(len(path) - 1)]
        for i in pops(steps, 0.08):
            problems.append("boarder %d jumps %.2f studs at t=%.3f" % (plan["index"], steps[i], path[i][0]))
    if door is not None:
        problems += check_boarding(fr, centre, plans, door)

    problems += check_framing(fr, centre)

    problems += check_cuts(fr, centre, nose)
    sighting, far, near, pan = check_sighting(fr, centre)
    problems += sighting
    passing, clear, gap, room = check_mast(fr)
    problems += passing
    return problems, {"fastest": max(moves) / dt, "hardest": max(turns) / dt, "far": far, "near": near, "pan": pan,
                      "mast": clear, "lz_foot": gap, "room": room}


SWEEP_TEAMS = [k * 15.0 for k in range(24)]
SWEEP_MASTS = (40.0, 70.0, 120.0, 160.0, 200.0)


# The sweep tries team bearings 15 degrees apart and one stand-off from a
# Finale Beacon; a finer sweep finds the Sighting's lens up to 2 degrees a
# second faster than this one does. So the fastest this one finds is held a
# tenth inside PAN_LIMIT, which also keeps a small change elsewhere from
# tipping a frame it does not try over the limit.
PAN_SWEPT = PAN_LIMIT * 0.9


# You not moved to the mast (no standing room near it), as the real finale
# finds the team wherever it fought: (what, how far off the mast, where you
# look in degrees round from straight away from it, the way in forced round
# that many steps, the mast's height or None for the bearing's, and whether
# every bearing is tried or every other one, 30 degrees apart, for a frame
# there for one rule). Facing it close up, the landing zone would go
# straight past it (landing_forward). Looking back past it, it can stand
# beside the landing zone in front of the touchdown. Far off a tall mast,
# looking to its side, only ways in from the team's side keep the Sighting
# in the fog, and of those some whip the lens round past the helicopter and
# some cross the line into Inbound (sighting_reads).
# Built up, the way in forced round: the Inbound camera may have only its
# last angle clear of team and mast, and the dust-off's own spot can stand
# on the mast's axis.
NOT_MOVED = (
    ("you not moved, 15 studs off the mast, facing it", 15.0, 180.0, 0, None, 2),
    ("you not moved, 25 studs off the mast, looking back past it", 25.0, 135.0, 0, None, 1),
    ("you not moved, 40 studs off the mast, looking back past it", 40.0, 135.0, 0, None, 1),
    ("you not moved, 40 studs off the mast, looking back past its other side", 40.0, 225.0, 0, None, 1),
    ("you not moved, 60 studs off the mast, facing it", 60.0, 180.0, 0, None, 1),
    ("you not moved, 80 studs off the mast, looking off to its side", 80.0, 270.0, 0, 200.0, 2),
    ("you not moved, 40 studs off the mast, looking back past it, inbound 6 steps round", 40.0, 135.0, 6, None, 1),
    ("you not moved, 40 studs off the mast, looking away from it, inbound 2 steps round", 40.0, 0.0, 2, 70.0, 2),
)


def sweep(door_rest, centre, nose):
    """The shot rules over the frames the preview can play, not only the
    example: every team bearing (15 degrees apart), for both layouts. On open
    ground, with either outbound previewFrame chooses between and hovering 0
    and 6 studs: every cut and every shot's framing. With each other inbound
    a built-up map can force: the same, and the Sighting. And the Sighting
    for every Finale Beacon from 40 to 200 studs tall. In all of them, the
    flight past the mast and a stand-in mast's room (check_mast). And beside
    a Finale Beacon with the landing zone hemmed in round the team
    (FAR_WALLED, ALL_BUT_MAST_SIDE), which moves it to a flank or back toward
    the mast: the cuts, the framing and the mast. And with you not moved to
    the mast (NOT_MOVED), the landing zone wherever you were looking: the
    cuts, the framing, the Sighting and the mast. And where walls leave only
    the way in over the team open, so previewFrame's mast rule picks it: the
    mast. A forced frame previewFrame would never fly (fr["flown"]) is only
    counted. Only the times each rule needs are flown, so this stays quick.
    Returns the problems (each kind of problem once per layout, with how
    often), the frame count, the Sighting's worst distances and pan, and the
    mast's numbers: the nearest the hub passes it in each layout, the nearest
    a landing zone is to a Finale Beacon's foot, the nearest a stand-in mast
    is to a fixed camera, and how many forced frames previewFrame would not
    fly."""
    found = {}
    count = 0
    worst = {"far": 0.0, "near": 0.0, "pan": 0.0, "fastest": None}
    masts = {"clear": {}, "gap": math.inf, "room": math.inf, "unflown": 0}

    def note(label, problems):
        for problem in problems:
            kind = re.sub(r"-?\d+(\.\d+)?", "#", problem)
            entry = found.setdefault((label[0], kind), [0, problem, label])
            entry[0] += 1

    def flies(fr):
        if fr["flown"]:
            return True
        masts["unflown"] += 1
        return False

    def past_mast(fr):
        problems, clear, gap, room = check_mast(fr)
        if clear is not None:
            masts["clear"][fr["layout"]] = min(masts["clear"].get(fr["layout"], math.inf), clear)
        if fr["layout"] == "beacon":
            masts["gap"] = min(masts["gap"], gap)
        if room is not None:
            masts["room"] = min(masts["room"], room)
        return problems

    def sighting(fr, label):
        problems, far, near, pan = check_sighting(fr, centre)
        worst["far"], worst["near"] = max(worst["far"], far), max(worst["near"], near)
        if pan > worst["pan"]:
            worst["pan"], worst["fastest"] = pan, label
        return problems

    def shots(fr):
        return check_cuts(fr, centre, nose) + check_framing(fr, centre)

    for k, team in enumerate(SWEEP_TEAMS):
        for layout in LAYOUTS:
            height = SWEEP_MASTS[k % len(SWEEP_MASTS)]
            for out_choice in (0, 1):
                for hover in (0.0, 6.0):
                    fr = example_frame(door_rest, layout, team, out_choice, hover, height)
                    note((layout, team, "outbound %d" % out_choice, "hover %g" % hover), shots(fr) + past_mast(fr))
                    count += 1
            for step in range(1, 8):
                fr = example_frame(door_rest, layout, team, None, 0.0, height, inbound_step=step)
                label = (layout, team, "inbound %d steps round" % step, "mast %g" % height)
                if flies(fr):
                    note(label, shots(fr) + sighting(fr, label) + past_mast(fr))
                count += 1
            for mast in (SWEEP_MASTS if layout == "beacon" else (None,)):
                fr = example_frame(door_rest, layout, team, None, 0.0, mast or EXAMPLE_MAST)
                label = (layout, team, "mast %s" % (mast or "stand-in"))
                note(label, sighting(fr, label) + past_mast(fr))
                count += 1
            if layout == "beacon":
                for walled, where in ((FAR_WALLED, "far side"), (ALL_BUT_MAST_SIDE, "all but the mast side")):
                    fr = example_frame(door_rest, layout, team, None, 0.0, height, walled=walled)
                    note((layout, team, "landing zone hemmed in on the %s" % where), shots(fr) + past_mast(fr))
                    count += 1
                # You not moved to the mast (no standing room near it): the
                # landing zone goes where you were looking, so it can sit
                # beside the mast with any shot looking past it.
                for where, stand, look, step, tall, every in NOT_MOVED:
                    if k % every:
                        continue
                    fr = example_frame(door_rest, layout, team, None, 0.0, tall or height, stand=stand, look=look,
                                       inbound_step=step)
                    label = (layout, team, where, "mast %g" % (tall or height))
                    if flies(fr):
                        note(label, shots(fr) + sighting(fr, label) + past_mast(fr))
                    count += 1
                # Walls leaving only the way in over the team (and the mast)
                # open, so a port of previewFrame's mast rule that forgot the
                # mast would fly past it. The flight past the mast only:
                # walled like that the picks are the open-ground ones checked
                # above.
                over = max(range(8), key=lambda step: dot(compass(step), bearing(team)))
                fr = example_frame(door_rest, layout, team, None, 0.0, height,
                                   open_=tuple(1.0 if step == over else 0.0 for step in range(8)))
                note((layout, team, "only the way in over the team open"), past_mast(fr))
                count += 1
    problems = []
    for (layout, _), (times, example, label) in sorted(found.items()):
        problems.append("%s (%s; %d frame%s like it)" % (example, ", ".join(str(x) for x in label), times,
                                                        "" if times == 1 else "s"))
    if worst["pan"] > PAN_SWEPT:
        problems.append("the Sighting's lens turns at %.1f degrees a second (%s): the sweep keeps it under %.1f, a"
                        " tenth inside %.0f, for the frames it does not try"
                        % (worst["pan"], ", ".join(str(x) for x in worst["fastest"]), PAN_SWEPT, PAN_LIMIT))
    return problems, count, worst["far"], worst["near"], worst["pan"], masts


# ── the storyboard ──────────────────────────────────────────────────────────

SKIN = (205, 168, 140)
TROUSERS = (52, 54, 58)


def figure(kit, root, pose, colour, fade):
    """A block survivor at `root` (an R15 root's CFrame) in `pose`."""
    if fade >= 1:
        return
    rows = [
        ("Torso", (2.0, 2.0, 1.0), at(0, 0.0, 0), colour),
        ("Head", (1.25, 1.25, 1.25), at(0, 1.75, 0), SKIN),
    ]
    if pose == "sit":
        rows += [
            ("Thigh", (0.95, 0.95, 2.0), at(-0.5, -1.0, -0.8), TROUSERS),
            ("Thigh", (0.95, 0.95, 2.0), at(0.5, -1.0, -0.8), TROUSERS),
            ("Shin", (0.95, 2.0, 0.95), at(-0.5, -2.2, -1.6), TROUSERS),
            ("Shin", (0.95, 2.0, 0.95), at(0.5, -2.2, -1.6), TROUSERS),
            ("Arm", (0.95, 0.95, 1.9), at(-1.45, -0.2, -0.6), colour),
            ("Arm", (0.95, 0.95, 1.9), at(1.45, -0.2, -0.6), colour),
        ]
    else:
        swing = 28 if pose == "run" else (12 if pose == "walk" else 0)
        hip = at(0, -1.0, 0)
        shoulder = at(0, 0.9, 0)
        arm_swing = 150 if pose == "jump" else swing
        rows += [
            ("Leg", (0.95, 2.0, 0.95), hip * at(-0.5, 0, 0) * ang(swing, 0, 0) * at(0, -1.0, 0), TROUSERS),
            ("Leg", (0.95, 2.0, 0.95), hip * at(0.5, 0, 0) * ang(-swing, 0, 0) * at(0, -1.0, 0), TROUSERS),
            ("Arm", (0.95, 2.0, 0.95), shoulder * at(-1.45, 0, 0) * ang(-arm_swing, 0, 0) * at(0, -1.0, 0), colour),
            ("Arm", (0.95, 2.0, 0.95), shoulder * at(1.45, 0, 0) * ang(arm_swing if pose != "jump" else -arm_swing, 0, 0)
             * at(0, -1.0, 0), colour),
        ]
        if pose == "run":
            root = root * ang(-10, 0, 0)
    for name, size, offset, col in rows:
        kit.parts.append(
            dict(name=name, size=size, cf=root * offset, color=col, material="SmoothPlastic", shape="Block", group="")
        )


RED = (255, 34, 24)


def mast(kit, fr):
    """The stand-in radio mast the preview puts up (CutsceneController's
    buildStandInMast): orange and white bands, a hut, red lights up it."""
    foot = fr["beaconFoot"]
    height = fr["beacon"][1] - foot[1] - 0.9
    bands = max(int(height // 10), 1)
    tall = height / bands
    # Its hut toward the landing zone and its lights on the far side, as seen
    # from there, whichever bearing it went up on.
    away = flat(sub(foot, fr["lz"]))
    for band in range(bands):
        kit.parts.append(dict(name="Mast", size=(1.4, tall, 1.4), cf=at(foot[0], foot[1] + tall * (band + 0.5), foot[2]),
                              color=(214, 74, 40) if band % 2 == 0 else (226, 226, 222), material="Metal",
                              shape="Block", group=""))
    hut = add(add(foot, [0, 2.5, 0]), mul(away, -4))
    kit.parts.append(dict(name="Hut", size=(6, 5, 5), cf=at(*hut), color=(226, 226, 222), material="Concrete",
                          shape="Block", group=""))
    kit.lights["redbeacon"] = {"cls": "PointLight", "props": {"Color": RED, "Range": 40, "Brightness": 6}}
    for fraction, size in ((0.5, 1.4), (0.75, 1.4)):
        spot = add(add(foot, [0, height * fraction, 0]), mul(away, 0.9))
        kit.parts.append(dict(name="Red Beacon Light", size=(size, size, size), cf=at(*spot), color=RED,
                              material="Neon", shape="Ball", group="", lights=["redbeacon"]))
    kit.parts.append(dict(name="Red Beacon Light", size=(1.8, 1.8, 1.8), cf=at(*fr["beacon"]), color=RED,
                          material="Neon", shape="Ball", group="", lights=["redbeacon"]))


# Fine asphalt round the landing zone, coarse out to where the fog takes it.
GROUND = [
    (-60, 60, -60, 60, 2.0),
    (-200, 200, -200, -60, 20.0),
    (-200, 200, 60, 200, 20.0),
    (-200, -60, -60, 60, 20.0),
    (60, 200, -60, 60, 20.0),
]


def make_scene(fr, heli_kit, tower_kit, plans):
    """A function of t giving (kit, helicopter CFrame): the whole world at t."""
    main_pivot = next(p for n, p, _ in heli_kit.submodels if n == "Main Rotor")
    tail_pivot = next(p for n, p, _ in heli_kit.submodels if n == "Tail Rotor")
    rows = {r["name"]: r for r in heli_kit.parts}
    housing_rest = rows["Searchlight Housing"]["cf"]
    lens_rest = rows["Searchlight"]["cf"]
    lens_on_housing = inverse(housing_rest) * lens_rest
    tower_at = at(fr["board"][0] - 22, 0, fr["board"][2] - 4) * ang(0, 160, 0)
    colours = [(60, 110, 170), (70, 150, 80), (140, 80, 170), (214, 128, 40)]

    def scene_kit(t):
        cf = helicopter(t, fr)
        kit = Kit()
        kit.lights = dict(heli_kit.lights)
        kit.lights.update(tower_kit.lights)
        main_spin = main_pivot * ang(0, (t * CUT["RotorDegreesPerSecond"]) % 360, 0) * inverse(main_pivot)
        tail_spin = tail_pivot * ang(0, (t * CUT["TailDegreesPerSecond"]) % 360, 0) * inverse(tail_pivot)
        on, aim, sweep = searchlight(t)
        aimed = None
        if aim > 0.001:
            mount = (cf * housing_rest).p
            rest = (cf * lens_rest).axis([1, 0, 0])
            to_team = rotate_y(sub(add(fr["board"], [0, 1.5, 0]), mount), sweep)
            direction = turn_direction(rest, unit(to_team), aim)
            aimed = look_at(mount, add(mount, direction)) * ang(0, 90, 0)
        for row in heli_kit.parts:
            if row.get("base") or row["name"] == "Rotor Blur" or (row.get("transparency") or 0) >= 0.999:
                continue
            copy = dict(row)
            if row.get("parent") == "Main Rotor":
                copy["cf"] = cf * main_spin * row["cf"]
            elif row.get("parent") == "Tail Rotor":
                copy["cf"] = cf * tail_spin * row["cf"]
            elif aimed and row["name"] == "Searchlight Housing":
                copy["cf"] = aimed
            elif aimed and row["name"] == "Searchlight":
                copy["cf"] = aimed * lens_on_housing
            else:
                copy["cf"] = cf * row["cf"]
            if row["name"] == "Searchlight":
                copy["lamp"] = on
                copy["lights"] = ["search"] if on else []
            kit.parts.append(copy)
        for row in tower_kit.parts:
            if row.get("base"):
                continue
            copy = dict(row)
            copy["cf"] = tower_at * row["cf"]
            kit.parts.append(copy)
        mast(kit, fr)
        for plan, colour in zip(plans, colours):
            root, pose, fade = stand_in_at(plan, t, cf)
            figure(kit, root, pose, colour, fade)
        return kit, cf

    return scene_kit


LAYOUT_NAMES = {"beacon": "Finale Beacon", "standin": "stand-in mast"}


def storyboard(path, fr, heli_kit, tower_kit, plans, centre, layout="beacon"):
    from modelkit import render_frames

    scene_kit = make_scene(fr, heli_kit, tower_kit, plans)
    moments = [
        (1.3, "BEACON  -  up the radio mast (%s)" % LAYOUT_NAMES[layout]),
        (3.9, "BEACON  -  the red lights"),
        (5.6, "SIGHTING  -  out over the map"),
        (7.3, "SIGHTING  -  it sees the signal"),
        (9.2, "INBOUND  -  banking in"),
        (11.2, "INBOUND  -  the flare"),
        (13.6, "SPOTTED  -  it finds you"),
        (16.6, "TOUCHDOWN  -  setting down"),
        (19.5, "BOARDING  -  run for it"),
        (20.8, "BOARDING  -  climbing in"),
        (22.9, "BOARDING  -  the whole team in"),
        (25.0, "DUST OFF  -  lifting away"),
    ]
    frames = []
    for t, label in moments:
        kit, cf = scene_kit(t)
        pos, look, fov, _, _ = camera(t, fr, False, cf * centre)
        frames.append((kit, True, tuple(pos), tuple(look), fov, "%.1fs  %s" % (t, label)))
    render_frames(
        frames,
        path,
        lit_color=(255, 224, 172),
        tile=(800, 450),
        cols=3,
        ground=GROUND,
        letterbox=CUT["Letterbox"],
        fog=0.008,
    )


# ── the animated preview ────────────────────────────────────────────────────


def black(t):
    """CutsceneTimeline.black without Reduce Motion: the opening dip, held
    black for its first half and then up on the mast, and the closing fade."""
    dip = CUT["Dip"]
    if t < dip:
        return 1 - smooth(along(t, dip / 2, dip))
    a, b = SHOT["Fade"]
    if t >= a:
        return smooth(along(t, a, b))
    return 0.0


def pilot_line(t):
    """CutsceneTimeline.line: the pilot's line on screen at t, and how long it
    has been up."""
    windows = [
        (SHOT["Sighting"][0] + CUT["SightingPan"], SHOT["Sighting"][1] + 0.6, CUT["PilotSighting"]),
        (SHOT["Spotted"][0] + CUT["SweepHold"] - 0.1, SHOT["Touchdown"][0] + 1.2, CUT["PilotSpotted"]),
        (CUT["BoardStart"] - 0.4, SHOT["Boarding"][1] - 0.2, CUT["PilotBoarding"]),
        (SHOT["DustOff"][0] + 0.3, SHOT["DustOff"][1] - 0.1, CUT["PilotDustOff"]),
    ]
    for a, b, text in windows:
        if a <= t < b:
            return text, t - a
    return None, 0.0


TYPE_RATE = 42  # characters a second, as CutsceneController types the pilot


_ANIMATION = {}


def _render_frame(job):
    from PIL import Image, ImageDraw, ImageFont
    from modelkit import render_frames

    index, t, pos, look, fov, bars = job
    a = _ANIMATION
    kit, _ = a["scene"](t)
    path = os.path.join(a["dir"], "f%04d.png" % index)
    render_frames([(kit, True, tuple(pos), tuple(look), fov, "")], path, lit_color=(255, 224, 172),
                  tile=a["tile"], cols=1, ground=GROUND, letterbox=bars, fog=0.008, labels=False)
    im = Image.open(path).convert("RGB")
    W, H = im.size
    text, elapsed = pilot_line(t)
    if text and bars > 0:
        d = ImageDraw.Draw(im)
        size = max(int(H * bars * 0.42), 9)
        try:
            bold = ImageFont.truetype("DejaVuSans-Bold.ttf", size)
        except Exception:
            bold = ImageFont.load_default()
        shown = text[: int(elapsed * TYPE_RATE)]
        tag = "PILOT   "
        width = d.textlength(tag + text, font=bold)
        x = (W - width) / 2
        y = H - H * bars / 2 - size / 2 - 1
        d.text((x, y), tag, fill=(255, 176, 66), font=bold)
        d.text((x + d.textlength(tag, font=bold), y), shown, fill=(236, 236, 236), font=bold)
    shade = black(t)
    if shade > 0:
        im = Image.blend(im, Image.new("RGB", im.size, (0, 0, 0)), min(shade, 1.0))
    im.save(path)
    return index


def animate(path, fr, heli_kit, tower_kit, plans, centre, fps=10, tile=(640, 360)):
    import multiprocessing
    import shutil
    import subprocess
    import tempfile

    scene = make_scene(fr, heli_kit, tower_kit, plans)
    # The camera is worked out in order, with the game's lag on the tracking
    # shots' look target (CutsceneController.placeCamera), then every frame is
    # drawn on its own.
    jobs = []
    look_state, shot_state = None, None
    count = int(CUT["Duration"] * fps)
    for index in range(count):
        t = index / fps
        cf = helicopter(t, fr)
        pos, target, fov, tracks, _ = camera(t, fr, False, cf * centre)
        shot = shot_at(t)
        if shot != shot_state or look_state is None or not tracks:
            look_state = target
        else:
            alpha = 1 - math.exp(-(1 / fps) / max(CUT["LookSmoothing"], 1e-3))
            look_state = lerp(look_state, target, alpha)
        shot_state = shot
        bars = CUT["Letterbox"] * clamp01((t - 0.2) / 0.6)
        jobs.append((index, t, pos, look_state, fov, bars))

    work = tempfile.mkdtemp(prefix="cutscene_frames_")
    _ANIMATION.update(scene=scene, dir=work, tile=tile)
    done = 0
    with multiprocessing.get_context("fork").Pool(os.cpu_count() or 1) as pool:
        for _ in pool.imap_unordered(_render_frame, jobs):
            done += 1
            if done % 25 == 0 or done == count:
                print("  frame %d / %d" % (done, count), flush=True)
    subprocess.run(
        ["ffmpeg", "-y", "-loglevel", "error", "-framerate", str(fps), "-i", os.path.join(work, "f%04d.png"),
         "-c:v", "libx264", "-pix_fmt", "yuv420p", "-crf", "20", "-movflags", "+faststart", path],
        check=True,
    )
    shutil.rmtree(work, ignore_errors=True)
    print("rendered", path)


def load(name):
    spec = importlib.util.spec_from_file_location(name, os.path.join(HERE, name + ".py"))
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def airframe_centre(kit):
    """The middle of the model's bounding box at rest, every part counted, as
    Model:GetBoundingBox() sees it: what the camera follows."""
    x0, x1, y0, y1, z0, z1 = kit.bounds(include_base=True)
    return [(x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2]


def output_path(path, layout, layouts):
    """Where `layout` renders when `path` was asked for: the path itself for
    the first layout, and the path with the layout's name added for another."""
    if layout == layouts[0]:
        return path
    stem, extension = os.path.splitext(path)
    return "%s_%s%s" % (stem, layout, extension)


def main():
    heli = load("helicopter_model")
    rows = {r["name"]: r for r in heli.kit.parts}
    door_rest = rows["Door"]["cf"].p
    nose = rows["Nose"]["cf"].p
    centre = airframe_centre(heli.kit)
    layouts = list(LAYOUTS)
    if "--layout" in sys.argv:
        layouts = [sys.argv[sys.argv.index("--layout") + 1]]
        if layouts[0] not in LAYOUTS:
            sys.exit("--layout is one of: %s" % ", ".join(LAYOUTS))

    print("cutscene: %.1f s, %d shots" % (CUT["Duration"], len(CUT["Shots"])))
    problems = []
    # The rotor hub the mast is kept from is CutsceneController's ROTOR_HUB.
    hub = next(p for n, p, _ in heli.kit.submodels if n == "Main Rotor").p
    if max(abs(hub[i] - ROTOR_HUB[i]) for i in range(3)) > 1e-6:
        problems.append("the model's main rotor is at %s, but ROTOR_HUB here and in CutsceneController is %s"
                        % (hub, ROTOR_HUB))
    # And the airframe's middle previewFrame weighs a Sighting on, CutsceneTimeline's AIRFRAME.
    if max(abs(centre[i] - AIRFRAME[i]) for i in range(3)) > 1e-6:
        problems.append("the model's middle is at %s, but AIRFRAME here and in CutsceneTimeline is %s"
                        % (centre, AIRFRAME))
    examples = {}
    door = door_geometry(heli.kit)
    for layout in LAYOUTS:
        fr = example_frame(door_rest, layout)
        plans = plan_boarders(fr, team_starts(fr), heli.kit)
        examples[layout] = (fr, plans)
        found, stats = check(fr, centre, plans, nose, door)
        problems += ["%s layout: %s" % (layout, p) for p in found]
        print("  %s layout, %d boarding:" % (LAYOUT_NAMES[layout], len(plans)))
        for plan in plans:
            print(
                "    boarder %d: runs from %.2f, at the door %.2f, sat by %.2f"
                % (plan["index"], plan["run_from"], plan["at"], plan["sit_end"])
            )
        if stats:
            print("    top speed %.0f studs/s, fastest turn %.0f deg/s; in the Sighting at most %.0f studs out, "
                  "%.0f once the pilot sees it, the lens at most %.0f deg/s"
                  % (stats["fastest"], stats["hardest"], stats["far"], stats["near"], stats["pan"]))
            print("    the rotor's hub at least %.1f studs from the mast's axis below its top; the landing zone %.1f"
                  " from its foot" % (stats["mast"], stats["lz_foot"])
                  + ("" if stats["room"] is None else "; the nearest fixed camera %.1f from it" % stats["room"]))

    # The boarding at a door 2, 4 and 6 studs up, every team size, and on open
    # ground a teammate walking off and another coming in before their runs,
    # and one standing out past the Boarding camera.
    latest, boarded = 0.0, 0
    for hover in BOARD_HOVERS:
        fr = example_frame(door_rest, "beacon", hover=hover)
        for count in BOARD_TEAMS:
            plans = plan_boarders(fr, board_starts(fr, count), heli.kit)
            problems += ["boarding, hover %g, %d boarding: %s" % (hover, count, p)
                         for p in check_boarding(fr, centre, plans, door)]
            latest = max([latest] + [p["sit_end"] for p in plans])
            boarded += 1
    # And the highest door the controller lets the boarding see: DoorRiseMax
    # over the ground outside it (hover 6, that ground half a stud down).
    fr = example_frame(door_rest, "beacon", hover=6.0)
    fr["doorFloor"] = fr["door"][1] + 0.1 - CUT["DoorRiseMax"]
    for count in BOARD_TEAMS:
        plans = plan_boarders(fr, board_starts(fr, count), heli.kit)
        problems += ["boarding, the door %g over its ground, %d boarding: %s" % (CUT["DoorRiseMax"], count, p)
                     for p in check_boarding(fr, centre, plans, door)]
        latest = max([latest] + [p["sit_end"] for p in plans])
        boarded += 1
    fr = examples["beacon"][0]
    for scenario in ("moving", "lens"):
        plans = plan_boarders(fr, board_starts(fr, len(BOARD_TEAMS), scenario), heli.kit)
        problems += ["boarding, %s: %s" % (scenario, p) for p in check_boarding(fr, centre, plans, door)]
        latest = max([latest] + [p["sit_end"] for p in plans])
        boarded += 1
    print("  boarded %d more frames: doors 2, 4 and 6 studs up, teams of 1 to %d, a teammate moving before their"
          % (boarded, BOARD_TEAMS[-1]))
    print("    run and one out past the Boarding camera; all sat by %.2f (the dust-off at %.1f)"
          % (latest, SHOT["DustOff"][0]))

    found, count, far, near, pan, masts = sweep(door_rest, centre, nose)
    problems += ["sweep: " + p for p in found]
    print("  swept %d frames: %d team bearings, both layouts, both outbounds, hover 0 and 6, every inbound a"
          % (count, len(SWEEP_TEAMS)))
    print("    built-up map can force, you not moved to the mast, Finale Beacons %.0f-%.0f studs tall; in the"
          % (SWEEP_MASTS[0], SWEEP_MASTS[-1]))
    print("    Sighting at most %.0f studs out, %.0f once the pilot sees it (limits %.0f and %.0f), the lens at"
          % (far, near, SIGHTING_FAR, SIGHTING_NEAR))
    print("    most %.0f deg/s (held under %.1f); the rotor's hub at least %.1f studs from a Finale Beacon's axis"
          % (pan, PAN_SWEPT, masts["clear"].get("beacon", math.inf)))
    print("    below its top and %.1f from the stand-in mast's (limit %.0f); the stand-in mast at least %.1f from"
          % (masts["clear"].get("standin", math.inf), CUT["MastClearance"], masts["room"]))
    print("    every fixed camera (limit %.0f); landing zones, hemmed in too, at least %.1f from the Finale"
          % (CUT["MastFromCamera"], masts["gap"]))
    print("    Beacon's foot (limit %.0f); %d forced frame%s previewFrame would not fly (past the mast, or a"
          % (CUT["LandingFromMast"], masts["unflown"], "" if masts["unflown"] == 1 else "s"))
    print("    Sighting that does not read where another way in's does)")
    if problems:
        for p in problems[:30]:
            print("  PROBLEM:", p)
        if len(problems) > 30:
            print("  ... and %d more" % (len(problems) - 30))
        sys.exit(1)
    print("  no jumps; the camera stays above ground; each shot's subject is in frame; all sat before the dust-off;")
    print("  every cut keeps the helicopter facing the same way and moves the camera enough not to jump; the")
    print("  opening cut is made under full black; the Sighting reads through fog and never whips; the approach,")
    print("  the hover, the descent and the dust-off are not watched through the mast; the rotor never passes")
    print("  through the mast, nor lands beside it; a stand-in mast leaves the team and every camera their room;")
    print("  every boarder has a place, hops no higher than HopMaxRise with the feet over the sill and the head")
    print("  under the door's top, never moves faster than %.0f studs/s, keeps %.0f studs from everybody, runs"
          % (SPRINT_MAX, ROOM))
    print("  clear of the Boarding camera, and walks, turns and sits clear of the seated and the benches")

    if "--render" in sys.argv or "--animate" in sys.argv:
        tower = load("light_tower_model")
    if "--render" in sys.argv:
        path = sys.argv[sys.argv.index("--render") + 1]
        for layout in layouts:
            fr, plans = examples[layout]
            storyboard(output_path(path, layout, layouts), fr, heli.kit, tower.kit, plans, centre, layout)
    if "--animate" in sys.argv:
        path = sys.argv[sys.argv.index("--animate") + 1]
        fps = int(sys.argv[sys.argv.index("--fps") + 1]) if "--fps" in sys.argv else 10
        for layout in layouts:
            fr, plans = examples[layout]
            animate(output_path(path, layout, layouts), fr, heli.kit, tower.kit, plans, centre, fps=fps)


if __name__ == "__main__":
    main()
