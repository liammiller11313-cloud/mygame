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
        than two studs to anybody outside the hull (two who stood nearer as
        the first set off, no nearer than they stood until two studs apart;
        a stand-in put down RunFromMax out from its body is no excuse), no
        run through the Boarding camera's lens or within FootClear of the
        airframe's footprint, MastRunClear of the radio mast's foot or
        PROP_ROOM of a prop it could not step onto (a run that starts nearer,
        no nearer than it starts), none going round a step it could take nor
        turning back on itself, no stand-in appearing anywhere but on its
        body, nobody shown with that lens in them (as faded as the
        controller shows them), you always among those who board, and, in
        full 3D (check_bodies), no gun held up into anybody or the airframe
        on the run (but one put away as its run starts, already in somebody
        or meeting somebody before it could fade, not weighed while it
        fades) and every gun put away before the door, no body into the
        airframe (the arms raised at a high door's hang, a hand resting on
        the floor's edge as a grip) or into anybody else inside the hull or
        near the door (a door high enough to hang from taken one at a time,
        but by a team of six or more), from the end of its run until it is
        placed, a sit's knees coming up as its clip comes in, nor anybody
        sat at rest, nor a door seat's sitter hopping back onto its seat,
        into the hull's skin (its outer arm folded in, and left off while
        its hop back has it hidden, as CutsceneController has it on the
        built-in helicopter);
        and the shot design:
        every cut (and under Reduce Motion every dip) keeps the helicopter
        facing the same way on screen and is never a jump cut, the opening cut
        is made under full black, the Sighting stays near enough to read
        through the finale's fog without its lens whipping round (from a
        climb view moved for it only where no other way in reads from its
        own), none of the approach, the hover, the descent and the dust-off
        is watched through the mast, and Spotted, stepped round the team
        from the mast, keeps them in the frame as long as from straight
        behind them; Spotted as the game settles it just before the shot
        (CutsceneSpotted, ported: settle_spotted) shows one to four survivors,
        bare-headed or in big helmets, their heads in the picture with no
        mast, map or teammate in front of them, and the helicopter that finds
        them with nobody's own head in front of it, wherever a place shows
        both (one of them may be left out of it for that, and the output says
        so); and none of the searchlight's Beam is drawn from a lamp at the
        lens's side or behind it (check_spotted),
        in the open and where the authored camera is blocked (SPOTTED_SCENES:
        a lattice mast right behind them, its hut or a building beside it, two
        studs between the one and the other, a wall, a corner, a passage and
        a niche two studs wide, low cover, a post), and
        shows you in every frame the sweep flies; at night the helicopter
        reads however far out the Sighting and the start of Inbound have it,
        with nothing drawn through a mast, no light but the airframe's own
        two, and nothing changed by day or once it is close (check_night);
        an approach raised for the Sighting dives no steeper
        than a helicopter flies, nor its cruise comes down onto it steeper
        or further; the searchlight's hunt and its sweep either side of the
        team never snap, nor the camera's handheld sway, which is still
        until Inbound and from Away's start, and no bigger than a hand-held
        camera's (nor the rotor wash's buffet); each lens within a range for
        what it films, and through Touchdown and the dust-off the whole
        airframe (its rotors' blades aside) between the bars, the look
        smoothed and shaken as placeCamera does it, and under Reduce Motion
        each still framing as it stands; the helicopter no faster
        than TOP_SPEED nor, from the dust-off on, speeding up harder than
        TOP_ACCEL; the ride out beside the door
        (Away and the Fade), which a frame takes only where the cut into it
        keeps the line (ride_keeps_line, as play() does), stands clear of
        the airframe and both rotors' sweep, keeps the door's two sitters
        whole in its frame, in focus and never faded by the lens, and never
        looks up into the main rotor's disc, the Reduce Motion dust-off
        before it holding the helicopter in its frame from the ground to
        the dip, and a frame without it (a model without door seats, or a
        cut that would cross the line) keeps the dust-off's shot to the
        end, every rule holding for it too;
        and the mast: the rotor never passes through it nor lands beside it,
        nor straight past it unless every place off that line is worse by
        LandingPast, and a stand-in mast never goes up beside the team
        or a camera. It checks an example frame in each layout the preview
        plays in (on a map with a Finale Beacon, and on one where it puts up a
        stand-in mast),
        boards every team size at doors 2, 4, 6 and DoorRiseMax studs up (and
        a teammate moving before their run, one out past the Boarding camera
        and one where it stands, and the team in a cluster, spread wide, near
        the door and on the helicopter's far side, left where it fought round
        the radio mast's foot (rings round masts whose parts are known and
        not, and round you by one) or huddled by it with the helicopter
        landed past it, by the nose and the tail, with one walking as their
        run starts and one walking off on the far side before it, with a
        car, a crate stack and a kerb on the way, and you alone in cover by a
        car; --wide adds door heights, every team in full 3D, the team every
        way round, the ground dropped away at the door, random props, a pen
        of walls round the team, a ring round a wide lattice tower and more
        landings past the mast),
        then sweeps the shot rules over every team bearing, both outbounds,
        two hovers, every inbound a built-up map can force, landing zones
        hemmed in round the team, the climb hemmed in by the mast's clutter,
        a team the preview could not move to its mast (gathered at its foot,
        far out from it, below it on a hill, and with the landing zone
        straight through it), and masts 40 to 200 studs tall. Needs only
        Python 3.

    python3 scripts/cutscene_previz.py --wide
        the same, with every not-moved frame at every bearing and wide sets
        of the hardest cases (see WIDE), and every frame the sweep flies held
        to the whole airframe in the picture too, which the default run
        weighs on open ground and in the examples (check_airframe): about
        twenty minutes rather than seconds, for the numbers a batch reports.
        Neither check.sh nor the default run passes it.

    python3 scripts/cutscene_previz.py --animate cutscene.mp4 [--fps 10]
        renders the whole cutscene as a video from the same numbers: every
        frame drawn like the storyboard, with the opening dip and closing fade,
        the letterbox and the pilot's lines typed on as the game types them
        (needs numpy, pillow and ffmpeg; frames render on every core).

    python3 scripts/cutscene_previz.py --render storyboard.png
        also draws a storyboard of the key moments (needs numpy and pillow):
        a radio mast with its red lights, a four-player team boarding, and a lit
        light tower beside them for scale. The searchlight's Beam is drawn over
        each picture as CutsceneController makes it (draw_beam), beside the
        SpotLight's own shaft, which the renderer draws out to its range.

    --render and --animate draw both layouts: the Finale Beacon one to the
    path given, the stand-in one beside it with "_standin" added to the name.
    Add --layout beacon or --layout standin for just one.

It ports src/client/Effects/CutsceneTimeline.lua function for function (the
boarding's order, plan, runs, climb, walk and sit among them), and
CutsceneSpotted.lua's choice of where Spotted stands, over boxes for the map
and the mast (its numbers read from it), and from
CutsceneController.lua the searchlight's aim and Beam, the ride out's door
seats, its clearance of the airframe and play()'s test of the cut into it,
the stand-ins' run (planned again
every frame from RunLongest before its time until it starts, its way swept
for props: the Blockcasts and rays as boxes and points against boxes), who
boards past the cap, the lens fade,
and how it keeps the flight
off the radio mast (where the stand-in mast goes up, the landing zone, the
ways in and out beside a Finale Beacon, and the climb's stand-off from it),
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
    # approachHeight: raised by previewFrame for a team far out from a very tall mast.
    height = fr.get("approachHeight", CUT["ApproachHeight"])
    return add(add(fr["lz"], mul(fr["inbound"], CUT["ApproachDistance"])), mul(UP, height))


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


# CutsceneTimeline's FLIGHT_OUT: the dust-off's flight keeps a window of its own,
# whichever shots film it, FlyOutSeconds from DustOff's start, over which it
# noses over and peels away and the dust-off's lens closes in; it flies on
# through the fade at FlyOutSpeed (dust_off_run).
FLIGHT_OUT = (SHOT["DustOff"][0], SHOT["DustOff"][0] + CUT["FlyOutSeconds"])


def dust_off_run(fr, t):
    """CutsceneTimeline's dustOffRun: from the top of the lift toward the
    point FlyOutDistance out and FlyOutClimb up (only its direction), the
    speed eased up from nothing to FlyOutSpeed over FlyOutRamp and held."""
    a, _ = FLIGHT_OUT
    after = max(t - (a + CUT["LiftSeconds"]), 0.0)
    ramp, speed = CUT["FlyOutRamp"], CUT["FlyOutSpeed"]
    x = min(after / ramp, 1.0)
    run = speed * ramp * (x ** 3 - x ** 4 / 2)
    if after > ramp:
        run = speed * ramp / 2 + speed * (after - ramp)
    goal = add(add(fr["lz"], mul(fr["outbound"], CUT["FlyOutDistance"])), mul(UP, CUT["FlyOutClimb"]))
    lift = lift_point(fr)
    return add(lift, mul(unit(sub(goal, lift)), run))


def cruise(fr, t):
    """Before the approach: a straight cruise, then a banking turn toward the
    signal that ends where the approach starts, heading down it; from
    cruiseHeight, where previewFrame sets one (over a raised approach under a
    very high top light), coming down through the turn onto the approach's
    start, smoothly from level and onto it."""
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
    high = fr.get("cruiseHeight")
    if high is not None:
        # At most CruiseDropMax down, at its steepest under 40 degrees (check_raise).
        position = add(position, [0.0, (high - fr.get("approachHeight", CUT["ApproachHeight"])) * (1 - smooth(u)), 0.0])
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
    da = SHOT["DustOff"][0]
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
    u = (t - lift_end) / (FLIGHT_OUT[1] - lift_end)
    # Nosed over to NoseDown as it speeds up, back up to ClimbNoseDown over the
    # second after it reaches FlyOutSpeed (dust_off_run), holding its speed.
    holding = smooth(along(t, lift_end + CUT["FlyOutRamp"], lift_end + CUT["FlyOutRamp"] + 1))
    pitch = -3 - (CUT["NoseDown"] - 3) * smooth(u / 0.25) + (CUT["NoseDown"] - CUT["ClimbNoseDown"]) * holding
    roll = CUT["PeelBank"] * math.sin(math.pi * clamp01(u / 1.4))
    return body(dust_off_run(fr, t), fr["outbound"], pitch, roll)


def searchlight(t):
    """CutsceneTimeline.searchlight: (on, aim, sweep, hunt yaw, hunt dip). On
    the way in it hunts the ground either side of where it was built, from
    the Sighting's start, the hunt easing out over the turn onto the team."""
    sa, _ = SHOT["Spotted"]
    if t < CUT["Dip"]:
        return False, 0.0, 0.0, 0.0, 0.0
    find = smooth(along(t, sa, sa + CUT["SearchFind"]))
    release = 1 - smooth(along(t, CUT["SearchRelease"] - CUT["SearchFind"], CUT["SearchRelease"]))
    hold = sa + CUT["SweepHold"]
    amplitude = CUT["SweepDegrees"] * (1 - smooth(along(t, sa, hold)))
    sweep = amplitude * math.sin((t - sa) * (2 * math.pi / CUT["SweepPeriod"]))
    start = SHOT["Sighting"][0]
    hunting = smooth(along(t, start, start + CUT["HuntEase"])) * (1 - find)
    phase = (t - start) * (2 * math.pi / CUT["HuntPeriod"])
    return (True, find * release, sweep, CUT["HuntDegrees"] * hunting * math.sin(phase),
            CUT["HuntDip"] * hunting * math.sin(2 * phase))


def beam(t):
    """CutsceneTimeline.beam: how far the searchlight's Beam reaches at t, and
    how wide its far end is (long and wide while it hunts, then as before)."""
    sa, _ = SHOT["Spotted"]
    near = smooth(along(t, sa, sa + CUT["SearchFind"]))
    return (CUT["BeamReach"] + (CUT["BeamReachNear"] - CUT["BeamReach"]) * near,
            CUT["BeamWidth"] + (CUT["BeamWidthNear"] - CUT["BeamWidth"]) * near)


SWAY_EASE = 0.6  # its SWAY_EASE: the seconds before Away's start the sway eases out over


def shake(t):
    """CutsceneTimeline.shake: the camera's handheld sway at t, from
    Inbound's start, eased out to nothing by Away's, and the rotor wash's
    buffet near the ground, in degrees of pitch and yaw (check_shake)."""
    ta, tb = SHOT["Touchdown"]
    da, db = SHOT["DustOff"]
    stop = SHOT["Away"][0] if "Away" in SHOT else db
    if t < SHOT["Inbound"][0] or t >= stop:
        return 0.0, 0.0
    drift = CUT["Drift"] * (1 - smooth(along(t, stop - SWAY_EASE, stop)))
    pitch = drift * (0.6 * math.sin(t * 0.83 + 0.4) + 0.4 * math.sin(t * 1.37 + 2.1))
    yaw = drift * (0.6 * math.sin(t * 0.61 + 1.7) + 0.4 * math.sin(t * 1.19 + 0.3))
    strength = 0.0
    if ta + 2.0 <= t < tb:
        strength = smooth(along(t, ta + 2.0, ta + 3.0))
    elif da <= t < da + CUT["LiftSeconds"]:
        strength = 1 - smooth(along(t, da + 0.6, da + CUT["LiftSeconds"]))
    if strength > 0:
        gust = CUT["Shake"] * strength * (0.65 + 0.35 * math.sin(t * 2.3 + 0.7))
        pitch += gust * (0.7 * math.sin(t * 13.1) + 0.3 * math.sin(t * 19.7 + 1.1))
        yaw += gust * (0.7 * math.sin(t * 14.6 + 2.0) + 0.3 * math.sin(t * 18.2))
    return pitch, yaw


def rotate_about(v, axis, degrees):
    """v turned `degrees` about the unit `axis`, right-handed, as
    CFrame.fromAxisAngle(axis, math.rad(degrees)) * v turns it."""
    c, s = math.cos(math.radians(degrees)), math.sin(math.radians(degrees))
    k = cross(axis, v)
    return add(add(mul(v, c), mul(k, s)), mul(axis, dot(axis, v) * (1 - c)))


def light_direction(cf, rest, mount, fr, t):
    """Which way the searchlight points at t, as driveHelicopter turns it:
    its rest direction (the lens's Right face, with the helicopter at cf)
    tipped down by the hunt's dip about its own level axis and turned by its
    yaw about the airframe's up, then turned onto the team by the aim, from
    the housing's mount. None while it is where it was built."""
    _, aim, sweep, hunt_yaw, hunt_dip = searchlight(t)
    if aim <= 0.001 and hunt_yaw == 0 and hunt_dip == 0:
        return None
    up = cf.axis([0.0, 1.0, 0.0])
    level = cross(rest, up)
    hunt = rotate_about(rest, unit(level), -hunt_dip) if length(level) > 1e-3 else rest
    hunt = rotate_about(hunt, up, hunt_yaw)
    if aim > 0.001:
        # At the team: at those Spotted shows, once it is settled.
        chosen = fr.get("spotted")
        to_team = rotate_y(sub(chosen["light"] if chosen else add(fr["board"], [0, 1.5, 0]), mount), sweep)
        if length(to_team) > 0.01:
            return turn_direction(hunt, unit(to_team), aim)
    return hunt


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
    even moments through the shot `name` (or "FlightOut", the dust-off's
    flight, FLIGHT_OUT). Kept by the fields helicopter() reads at those
    moments (learnt the first time, as flight_segments learns a flight's): the
    checks ask for it for every camera spot tried."""
    a, b = FLIGHT_OUT if name == "FlightOut" else SHOT[name]
    times = [a + (b - a) * (k + 0.5) / SAMPLES for k in range(SAMPLES)]
    fields = _SHOT_FIELDS.get(name)
    if fields is None:
        noted = set()
        probe = _Noting(fr, noted)
        for t in times:
            helicopter(t, probe)
        fields = _SHOT_FIELDS[name] = tuple(sorted(noted))
    key = (name,) + tuple(tuple(v) if isinstance(v, list) else v for v in (fr.get(f) for f in fields))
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
    radio mast is in the way of that for more than MAST_SHARE of the flight
    out (FLIGHT_OUT, all of it, which the shot films to the end with no ride
    beside the door),
    stepped round the landing zone, 54 studs out, from 27 degrees off
    straight back 15 degrees further at a time, to the nearest spot clearly
    on the team's side that keeps the mast out of the way (of two at one
    step, the further round toward them), failing all the one it is in the
    way least from. Returns where, and whether it stepped round."""
    right = cross(fr["facing"], UP)
    position = add(add(sub(fr["lz"], mul(fr["outbound"], 48)), mul(right, -24)), [0, 5, 0])
    path = shot_path(fr, "FlightOut")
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


# Round the team from straight behind them, where the Spotted camera steps to
# from a mast in its way (CutsceneTimeline's): (studs out, degrees round),
# each tried on the side away from the mast first; and how near the mast may
# stand to its line of sight (MAST_CLEAR and half a stud for the airframe's
# middle standing off its pivot; not 4, which a team moved 10 studs from the
# mast has this camera at exactly). The two 7.5-stud steps come next: for a
# team hugging a thin pole, which can leave only the 9-stud steps clear, from
# where their heads drop below the frame as it looks steeply up at the hover.
# The 12-stud step is last: for a landing zone straight through the mast from
# the team (48 out, the mast 13 to 18 studs out), where every nearer step
# still has the mast in the way.
SPOTTED_STEPS = ((6, 20), (6, 40), (9, 20), (9, 40), (7.5, 20), (7.5, 40), (12, 40))
SPOTTED_GAP = 3.5
SPOTTED_HEADS = 4.5  # its TEAM_HEADS: the team's heads over the boarding point, which a step keeps in the frame


def spotted_fov(t):
    """CutsceneTimeline's spottedFov: Spotted's lens at t with Reduce Motion
    off, from Fov creeping in to SpottedFovEnd over the shot."""
    sa, sb = SHOT["Spotted"]
    return CUT["Fov"] + (CUT["SpottedFovEnd"] - CUT["Fov"]) * smooth(along(t, sa, sb))


def spotted_point(fr):
    """CutsceneTimeline's spottedPoint: low, six studs behind the team from the
    landing zone; where the radio mast is in the way of that for more than
    MAST_SHARE of the shot (SPOTTED_GAP), stepped round the team, as low, to
    the first of SPOTTED_STEPS, the side away from the mast first, that keeps
    it out of the way and the team's heads (SPOTTED_HEADS) in the frame at
    as many of the shot's SAMPLES moments as the spot straight behind them
    would (looking at the helicopter's middle through the lens the shot has
    then, spotted_fov, and under Reduce Motion at the hover through Fov);
    failing that, the step out of the way that loses them least; failing
    them all, the one it is in the way least from."""
    back = flat(sub(fr["board"], fr["lz"]))
    position = add(add(fr["board"], mul(back, 6)), [0, 2.5, 0])
    path = shot_path(fr, "Spotted")
    least = mast_in_the_way(fr, position, path, SPOTTED_GAP)
    if least <= MAST_SHARE:
        return position
    a, b = SHOT["Spotted"]
    heads = add(fr["board"], [0, SPOTTED_HEADS, 0])
    hover = hover_point(fr)
    moments = [a + (b - a) * (k + 0.5) / SAMPLES for k in range(SAMPLES)]
    middles = [(helicopter(t, fr) * AIRFRAME, spotted_fov(t)) for t in moments]

    def lost(spot):
        # The moments that lose the heads: looking at the helicopter, and under Reduce Motion at the hover.
        plain = sum(not in_frame(spot, middle, lens, heads) for middle, lens in middles)
        return plain, 0 if in_frame(spot, hover, CUT["Fov"], heads) else SAMPLES

    straight_plain, straight_still = lost(position)
    kept_spot, over = None, math.inf
    # rotate_y by a positive angle swings the camera toward -cross(back, UP).
    away = 1 if dot(sub(fr["beaconFoot"], fr["board"]), cross(back, UP)) > 0 else -1
    for radius, turn in SPOTTED_STEPS:
        for sign in (away, -away):
            spot = add(add(fr["board"], mul(rotate_y(back, sign * turn), radius)), [0, 2.5, 0])
            share = mast_in_the_way(fr, spot, path, SPOTTED_GAP)
            if share <= MAST_SHARE:
                plain, still = lost(spot)
                more = max(plain - straight_plain, 0) + max(still - straight_still, 0)
                if more == 0:
                    return spot
                if more < over:
                    kept_spot, over = spot, more
            elif share < least:
                position, least = spot, share
    return kept_spot if kept_spot is not None else position


_SPOTS = {}
_SPOT_FIELDS = {}


def kept(spot, fr):
    """spot(fr) (inbound_point, spotted_point, touchdown_point,
    touchdown_point_reduced or dust_off_point), kept by the frame's fields it
    reads, learnt the first time: where a fixed shot's camera stands is
    worked out once a frame, however often the checks look through it."""
    fields = _SPOT_FIELDS.get(spot)
    if fields is None:
        noted = set()
        value = spot(_Noting(fr, noted))
        fields = _SPOT_FIELDS[spot] = tuple(sorted(noted))
    else:
        value = None
    key = (spot,) + tuple(tuple(v) if isinstance(v, list) else v for v in (fr.get(f) for f in fields))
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
        return position, heli, CUT["InboundFov"], True, False
    if name == "Spotted":
        # Just behind the team: where CutsceneSpotted settled it (settle_spotted), its look
        # held low enough for the heads it shows (held_look), or without that stepped round
        # them from a mast in the way (spotted_point), straight at the helicopter. The lens
        # creeps in from Fov to SpottedFovEnd as the light finds them, or as far as it settled,
        # which may be wider than Fov (and then is under Reduce Motion too).
        lens = fov if reduced else spotted_fov(t)
        subject = hover_point(fr) if reduced else heli
        chosen = fr.get("spotted")
        if chosen is None:
            return kept(spotted_point, fr), subject, lens, not reduced, False
        subject = chosen["at"] or subject
        lens = max(lens, chosen["lens"])
        return chosen["eye"], held_look(chosen["eye"], subject, lens, chosen["heads"])[0], lens, not reduced, False
    if name == "Touchdown":
        # On the door side, the team's side (touchdown_point).
        if reduced:
            return kept(touchdown_point_reduced, fr), add(fr["lz"], mul(UP, 18)), fov, False, False
        return kept(touchdown_point, fr), lerp(heli, add(fr["lz"], mul(UP, 6)), 0.3), CUT["TouchdownFov"], True, False
    if name == "Boarding":
        position, look = boarding_view(fr)
        return position, look, fov, False, False
    if rides(t, fr):
        # Away and the Fade: riding beside the door seats (ride_view), put on
        # the airframe every frame, floating RideFloat for life but under
        # Reduce Motion.
        cf = helicopter(t, fr)
        eye = fr["rideEye"]
        if not reduced:
            k = CUT["RideFloat"]
            eye = add(eye, [k * math.sin(t * 1.7), 0.8 * k * math.sin(t * 2.2 + 1.3), 0.5 * k * math.sin(t * 1.3 + 2.1)])
        return cf * eye, cf * fr["rideLook"], CUT["RideFov"], False, True
    # DustOff (and with no ride beside the door, Away, the Fade and after):
    # back from the way it leaves (dust_off_point); under Reduce Motion one
    # still framing holding the whole airframe (dust_off_still).
    position = kept(dust_off_point, fr)[0]
    if reduced:
        look, lens = kept(dust_off_still, fr)
        return position, look, lens, False, False
    # From DustOffFov closing to FovFar, all the way only for a shot held to the
    # end; looking DustOffLookUp over the airframe's middle, and not smoothed
    # (tracks False): LookSmoothing trailed the climb, the tail riding up out
    # over the top bar (check_airframe).
    a, b = FLIGHT_OUT
    zoom = smooth(along(t, a + CUT["LiftSeconds"], b))
    return (position, add(heli, [0.0, CUT["DustOffLookUp"], 0.0]),
            CUT["DustOffFov"] + (CUT["FovFar"] - CUT["DustOffFov"]) * zoom, False, False)


def mean_of(points):
    return [sum(p[i] for p in points) / max(len(points), 1) for i in range(3)]


HEADS_IN = 0.75  # its HEADS_IN: how far out toward the sides held_look lets a head stand
SUBJECT_IN = 0.65  # its SUBJECT_IN: and the helicopter on the other side, to bring one in


def held_look(position, subject, fov, points):
    """CutsceneTimeline's heldLook: the look nearest straight at subject from
    position that keeps every one of points in the picture with it, tilted
    down by no more than that takes, and panned to a side by no more than
    brings them HEADS_IN of the way out from its middle, subject no further
    than SUBJECT_IN out on the other. (the point looked at, whether all of
    them fit)."""
    spread = math.tan(math.radians(fov) / 2) * FRAME_MARGIN * 0.998
    across, tall = spread * ASPECT, spread * (1 - 2 * CUT["Letterbox"])
    to = sub(subject, position)
    ahead = flat(to)
    side = cross(ahead, UP)
    out = max(math.hypot(to[0], to[2]), 1e-3)
    spots = []
    for point in points:
        offset = sub(point, position)
        spots.append((math.atan2(dot(offset, side), dot(offset, ahead)), max(math.hypot(offset[0], offset[2]), 1e-3),
                      offset[1]))
    pan = tilt = 0.0
    for _ in range(4):
        tilt = math.atan2(to[1], out * math.cos(pan))
        for yaw, level, up in spots:
            tilt = min(tilt, math.atan2(up, level * math.cos(yaw - pan)) + math.atan(tall))

        def wide(level, up, share):
            reach = across * share * math.cos(tilt)
            more = across * share * (up / level) * math.sin(tilt) / math.sqrt(1 + reach * reach)
            return math.atan(reach) + math.asin(max(-1.0, min(1.0, more)))

        def panned(start, share):
            low, high = -math.inf, math.inf
            for yaw, level, up in spots:
                room = wide(level, up, share)
                low, high = max(low, yaw - room), min(high, yaw + room)
            if share == 1:
                room = wide(out, to[1], 1)
                low, high = max(low, -room), min(high, room)
            return max(low, min(high, start)) if low <= high else (low + high) / 2

        held = max(wide(out, to[1], SUBJECT_IN), 0.0)
        pan = panned(max(-held, min(held, panned(0.0, HEADS_IN))), 1)
    level = add(mul(ahead, math.cos(pan)), mul(side, math.sin(pan)))
    look = add(position, mul(add(mul(level, math.cos(tilt)), mul(UP, math.sin(tilt))), length(to)))
    return look, all(in_frame(position, look, fov, point) for point in [subject] + list(points))


def rides(t, fr):
    """CutsceneTimeline.rides: whether the camera at t rides with the
    helicopter, from Away's start on, for a frame with a ride beside the
    door (rideEye: door seats, where the cut to them keeps the line)."""
    return "Away" in SHOT and t >= SHOT["Away"][0] and fr.get("rideEye") is not None and fr.get("rideLook") is not None


def ride_view(door, first, second):
    """CutsceneTimeline.rideView: the Away shot's camera and the point it
    looks at, over the pivot, for door seats `first` and `second` (CFrames on
    the seats' tops, their fronts the way the sitters face) beside the Door
    marker `door`; (None, None) where they are no door seats to ride beside."""
    for seat in (first, second):
        if math.hypot(seat.p[0] - door[0], seat.p[2] - door[2]) > CUT["RideDoorReach"]:
            return None, None
    middle = mul(add(first.p, second.p), 0.5)
    facing = add(first.axis([0.0, 0.0, -1.0]), second.axis([0.0, 0.0, -1.0]))
    out = [facing[0], 0.0, facing[2]]
    if length(out) < 1e-3:
        return None, None
    out = unit(out)
    nose = [0.0, 0.0, -1.0]
    ahead = sub(nose, mul(out, dot(nose, out)))
    if length(ahead) < 0.5:
        return None, None
    ahead = unit(ahead)
    eye = add(add(add(middle, mul(out, CUT["RideOut"])), [0.0, CUT["RideUp"], 0.0]), mul(ahead, -CUT["RideAft"]))
    aim = add(add(add(middle, mul(out, CUT["RideLookOut"])), [0.0, CUT["RideLookUp"], 0.0]),
              mul(ahead, CUT["RideLookAhead"]))
    # Looked at that way from as far off as the sitters' chests, so the focus falls on them.
    chest = add(middle, [0.0, 2.0, 0.0])
    return eye, add(eye, mul(unit(sub(aim, eye)), length(sub(chest, eye))))


# The built-in helicopter's ride beside its door seats, those seats' tops over
# the pivot, and the point its facing on screen is weighed from, as
# resolveParts finds them (ride_from_kit): set by main(), and taken by every
# frame example_frame builds whose cut into it keeps the line
# (ride_keeps_line), unless it is told the model has none (ride=False), as a
# supplied one without door seats would.
RIDE = {}


def ride_from_kit(kit):
    """The ride view for a model kit, from its Door marker and its Seat 1 and
    2 (each seat's top, as resolveParts takes it), with those tops, and
    resolveParts' rideMiddle, the point on the airframe's centreline the
    ride's side is measured from: the Cabin's middle, else the model's."""
    rows = {r["name"]: r for r in kit.parts}
    seats = [rows[name]["cf"] * at(0, rows[name]["size"][1] / 2, 0) for name in ("Seat 1", "Seat 2")]
    eye, look = ride_view(rows["Door"]["cf"].p, seats[0], seats[1])
    middle = list(rows["Cabin"]["cf"].p) if "Cabin" in rows else airframe_centre(kit)
    return {"eye": eye, "look": look, "seats": [seat.p for seat in seats], "middle": middle}


# ── weighing the Sighting before it is flown (CutsceneTimeline's) ───────────

AIRFRAME = [0.0, 7.3, 3.55]  # its AIRFRAME: HelicopterModel's middle over the pivot (main checks it)
READ_STEP = 0.05  # its READ_STEP: as finely as check_sighting
SIDE_NEUTRAL = 0.1  # its SIDE_NEUTRAL: inside NEUTRAL, measured along the nose from the pivot
FRAME_MARGIN = 0.92  # its FRAME_MARGIN (and ASPECT, the letterbox): the frame in_frame checks
NOSE = [0.0, 5.8, -8.3]  # its NOSE: HelicopterModel's Nose marker over the pivot (main checks it)
SKIDS = [0.0, 0.0, 6.425]  # its SKIDS: the back of the built-in's skids, between them, over the pivot (main checks it)
FIN = [0.0, 13.76, 25.75]  # its FIN: the top of the built-in's fin over the pivot (main checks it)
DIP_NEUTRAL = 0.2  # its DIP_NEUTRAL: NEUTRAL, as check_cuts weighs a Reduce Motion dip (and the cut into the ride)


def still_framing(position, points):
    """CutsceneTimeline's stillFraming: from position, the middle of the
    points' spread in heading and in height, through the narrowest lens
    (never under Fov) that keeps each FRAME_MARGIN of the way out at most,
    between the bars and inside the sides. (look, fov)."""
    first = flat(sub(points[0], position))
    side = cross(first, UP)
    yaws, pitches, reach = [], [], 0.0
    for point in points:
        offset = sub(point, position)
        level = flat(offset)
        yaws.append(math.atan2(dot(level, side), dot(level, first)))
        pitches.append(math.atan2(offset[1], math.hypot(offset[0], offset[2])))
        reach += length(offset) / len(points)
    yaw, pitch = (min(yaws) + max(yaws)) / 2, (min(pitches) + max(pitches)) / 2
    heading = add(mul(first, math.cos(yaw)), mul(side, math.sin(yaw)))
    forward = add(mul(heading, math.cos(pitch)), mul(UP, math.sin(pitch)))
    right = unit(cross(forward, UP))
    up = cross(right, forward)
    spread = 0.0
    for point in points:
        offset = sub(point, position)
        depth = max(dot(offset, forward), 0.5)
        spread = max(spread, abs(dot(offset, up)) / depth / (1 - 2 * CUT["Letterbox"]),
                     abs(dot(offset, right)) / depth / ASPECT)
    return add(position, mul(forward, reach)), max(CUT["Fov"], 2 * math.degrees(math.atan(spread / FRAME_MARGIN)))


def dust_off_still(fr):
    """camera's Reduce Motion dust-off, as kept() takes it: one still
    framing (still_framing) holding the back of the skids where it sits and
    the top of the fin at five moments from halfway up the lift to half
    ReduceMotionCut before Away's start, and with no ride beside the door
    its middle as the fade is half over. (look, fov)."""
    position = dust_off_point(fr)[0]
    cut = SHOT["Away"][0] if "Away" in SHOT else SHOT["DustOff"][1]
    dip = cut - CUT["ReduceMotionCut"] / 2
    halfway = SHOT["DustOff"][0] + CUT["LiftSeconds"] / 2
    points = [helicopter(SHOT["DustOff"][0], fr) * SKIDS]
    points += [helicopter(halfway + (dip - halfway) * k / 4, fr) * FIN for k in range(5)]
    if not (fr.get("rideEye") is not None and fr.get("rideLook") is not None and "Away" in SHOT):
        a, b = SHOT["Fade"]
        points.append(helicopter((a + b) / 2, fr) * AIRFRAME)
    return still_framing(position, points)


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
    key = tuple(tuple(v) if isinstance(v, list) else v for v in (fr.get(f) for f in _READ_FIELDS[0]))
    path = _READ_PATHS.get(key)
    if path is None:
        path = _READ_PATHS[key] = [(t, helicopter(t, fr) * AIRFRAME) for t in times]
    return path


def _sighting_reads(fr, early=True):
    # early=False runs it all through, so learning the fields it reads sees
    # every one; it gives the same answer.
    a, b = SHOT["Sighting"]
    line = a + CUT["SightingPan"]
    half = a + CUT["SightingPan"] * 0.5
    beacon = fr["beacon"]
    limit_x, limit_y = FRAME_MARGIN * ASPECT, (1 - 2 * CUT["Letterbox"]) * FRAME_MARGIN
    reads = True
    previous = None
    # camera()'s Sighting branch, written out with what stays the same through
    # the shot (where it hangs, the light's way and distance) worked out once:
    # the same numbers, but it runs for every way in.
    pos = sighting_point(fr)
    to_light = unit(sub(beacon, pos))
    light_distance = length(sub(beacon, pos))
    swing_from, swing_to, zoom_to = a + CUT["SightingHold"], a + CUT["SightingPan"], a + CUT["SightingZoom"]
    for t, heli in _read_path(fr):
        to_heli = sub(heli, pos)
        swing = smooth(along(t, swing_from, swing_to))
        aim = turn_direction(to_light, unit(to_heli), swing) if length(to_heli) > 1e-3 else to_light
        look = add(pos, mul(aim, light_distance + (length(to_heli) - light_distance) * swing))
        fov = CUT["BeaconFov"] + (CUT["SightingFov"] - CUT["BeaconFov"]) * smooth(along(t, a, zoom_to))
        if t >= line and length(sub(heli, pos)) > CUT["SightingReach"]:
            if early:
                return False
            reads = False
        direction = unit(sub(look, pos))
        # The light in the frame until the lens is halfway onto the helicopter,
        # then the helicopter: in_frame, written out (it runs for every way in).
        fx, fy, fz = direction
        across = math.hypot(fx, fz)
        rx, rz = -fz / across, fx / across
        ux, uy, uz = -fy * rz, rz * fx - rx * fz, fy * rx
        subject = beacon if t < half else heli
        dx, dy, dz = subject[0] - pos[0], subject[1] - pos[1], subject[2] - pos[2]
        depth = dx * fx + dy * fy + dz * fz
        spread = math.tan(math.radians(fov) / 2)
        if (depth <= 0.5 or abs((dx * rx + dz * rz) / depth / spread) > limit_x
                or abs((dx * ux + dy * uy + dz * uz) / depth / spread) > limit_y):
            if early:
                return False
            reads = False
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
    if min(abs(before), abs(after)) >= SIDE_NEUTRAL and (before > 0) != (after > 0):
        if early:
            return False
        reads = False
    if not reads and early:
        return False
    # Under Reduce Motion each cut is a dip to black between two fixed
    # framings: across the dips into and out of the Sighting the helicopter
    # faces the same way, or neither way, or is out of one of the frames.
    half = CUT["ReduceMotionCut"] / 2
    for edge in (a, cut):
        sides = []
        for t in (edge - half, edge + half):
            cf = helicopter(t, fr)
            middle = cf * AIRFRAME
            pos, look, fov, _, _ = camera(t, fr, True, middle)
            sides.append(_facing_on_screen(cf, middle, pos, look, fov))
        if None not in sides and min(abs(sides[0]), abs(sides[1])) >= DIP_NEUTRAL and \
                (sides[0] > 0) != (sides[1] > 0):
            if early:
                return False
            reads = False
    return reads


def _facing_on_screen(cf, middle, pos, look, fov):
    """CutsceneTimeline's facingOnScreen: which way the helicopter at cf faces
    on screen from a camera at pos looking at look, as check_cuts measures it
    (screen_side): how far its nose (NOSE) lands right of its middle, as a
    share of how far it would side-on; None with its middle out of the
    frame."""
    ab = on_screen(pos, look, fov, middle)
    if ab is None or abs(ab[0]) > 1 or abs(ab[1]) > 1 - 2 * CUT["Letterbox"]:
        return None
    tip = cf * NOSE
    b = on_screen(pos, look, fov, tip)
    if b is None:
        # The nose is behind the lens: any point toward it lies the same way.
        tip = lerp(middle, tip, 0.25)
        b = on_screen(pos, look, fov, tip)
        if b is None:
            return None
    depth = dot(sub(middle, pos), unit(sub(look, pos)))
    side_on = length(sub(tip, middle)) / depth / math.tan(math.radians(fov) / 2) / ASPECT
    return (b[0] - ab[0]) / side_on


def sighting_reads(fr):
    """CutsceneTimeline.sightingReads, for a frame whose mast is resolved (or
    stood off as stand_off has it): whether the Sighting reads, the camera's
    own path through it every READ_STEP on the airframe's middle keeping the
    helicopter within SightingReach once the pilot's line is up, never
    swinging the lens faster than SightingSwing, and keeping the light in
    frame until the lens is halfway onto the helicopter and the helicopter
    after (FRAME_MARGIN), and the cut into Inbound facing it the same way on
    screen (or neither way from one side), and under Reduce Motion the dips
    into and out of the Sighting likewise, or with it out of one of the
    frames (_facing_on_screen, as check_cuts measures). Kept by
    the frame's fields it reads, learnt the first time: previewFrame weighs
    every way in with it."""
    if not _READS_FIELDS:
        noted = set()
        value = _sighting_reads(_Noting(fr, noted), early=False)
        _READS_FIELDS.append(tuple(sorted(noted)))
    else:
        value = None
    key = tuple(tuple(v) if isinstance(v, list) else v for v in (fr.get(f) for f in _READS_FIELDS[0]))
    if key not in _READS:
        _READS[key] = value if value is not None else _sighting_reads(fr)
    return _READS[key]


# ── weighing the cut into the ride (CutsceneTimeline's) ─────────────────────


def ride_keeps_line(fr, middle):
    """CutsceneTimeline.rideKeepsLine, which play() sets the ride by: for a
    frame with a ride beside the door, whether the helicopter faces the same
    way on screen a millisecond before Away starts (the dust-off) as when it
    starts (the ride), or neither way in one of them (DIP_NEUTRAL, check_cuts'
    NEUTRAL), and likewise under Reduce Motion across the dip, from half
    ReduceMotionCut before Away's start to half after, each with that mode's
    framing (_facing_on_screen: the dust-off's from AIRFRAME, the ride's from
    `middle`, a point over the pivot on the airframe's centreline for its
    camera to see, RIDE's). Both settings, so a frame rides or not whatever
    the player's. A side that cannot be measured (None: its middle out of
    the frame, or its nose and the point a quarter of the way to it both
    behind the lens) counts against the ride, as there: the dust-off's shot
    going straight on never crosses the line."""
    if "Away" not in SHOT or fr.get("rideEye") is None or fr.get("rideLook") is None:
        return False
    a = SHOT["Away"][0]
    half = CUT["ReduceMotionCut"] / 2
    for reduced in (False, True):
        sides = []
        for t in ((a - half, a + half) if reduced else (a - 0.001, a)):
            cf = helicopter(t, fr)
            pos, look, fov, _, _ = camera(t, fr, reduced, cf * AIRFRAME)
            sides.append(_facing_on_screen(cf, cf * (middle if rides(t, fr) else AIRFRAME), pos, look, fov))
        if None in sides:
            return False
        if min(abs(sides[0]), abs(sides[1])) >= DIP_NEUTRAL and (sides[0] > 0) != (sides[1] > 0):
            return False
    return True


# ── where Spotted's camera stands among what is round the team (CutsceneSpotted's) ──


def read_module(name):
    """A client film module's own numbers, `local NAME = 1.5` at its top
    level, and its text: read, not copied, so they cannot drift."""
    text = open(os.path.join(ROOT, "src", "client", "Effects", name + ".lua")).read()
    return {k: float(v) for k, v in re.findall(r"^local ([A-Z][A-Z_]*) = (-?[\d.]+)", text, re.M)}, text


SPOT, _SPOT_TEXT = read_module("CutsceneSpotted")


def spot_list(name):
    """One of CutsceneSpotted's lists at its top level: numbers, or points on
    the helicopter (SHAPE takes some of HULL's)."""
    body = re.search(r"^local %s = \{(.*?)\}$" % name, _SPOT_TEXT, re.M | re.S).group(1)
    if "Vector3" not in body:
        return [float(v) for v in re.findall(r"-?[\d.]+", body)]
    points = []
    for hull, point in re.findall(r"HULL\[(\d+)\]|Vector3\.new\(([^)]*)\)", body):
        points.append(SPOT_HULL[int(hull) - 1] if hull else [float(v) for v in point.split(",")])
    return points


SPOT_HULL = spot_list("HULL")
SPOT_SHAPE = spot_list("SHAPE")
SPOT_FACES = spot_list("FACES")
SPOT_WIDER = spot_list("WIDER")
# Its STAGES: the places of each (degrees round from straight behind them, studs
# off, studs up, cost), the nearest the authored place first.
SPOT_STAGES = []
for _every, _to, _outs, _ups, _rings in re.findall(
        r"every = (\d+),\s+to = (\d+),\s+outs = \{([^}]*)\},\s+ups = \{([^}]*)\},\s+rings = \{((?:\s*\{[^}]*\},?)*)\s*\}",
        _SPOT_TEXT):
    _outs, _ups = ([float(v) for v in re.findall(r"-?[\d.]+", way)] for way in (_outs, _ups))
    _rings = [[float(v) for v in ring.split(",")] for ring in re.findall(r"\{([^}]*)\}", _rings)]
    SPOT_STAGES.append(sorted(
        ((turn * sign, out, up, turn / 20 + abs(out - 6) / 2.5 + abs(up) / 2 + (0.1 if sign < 0 else 0.0))
         for turn in range(0, int(_to) + 1, int(_every)) for out, up in _rings + [[out, up] for out in _outs for up in _ups]
         for sign in ((1, -1) if turn % 180 else (1,))),
        key=lambda place: (round(place[3], 6), abs(place[0]), place[2])))
if len(SPOT_STAGES) != len(re.findall(r"\bevery = \d", _SPOT_TEXT)):
    raise SystemExit("cutscene_previz: not all of CutsceneSpotted's STAGES could be read")
# The ways round a lens that room() casts: against everything, and its ROUND, against the mast.
SPOT_LENS_WAYS = [UP] + [[math.cos(math.radians(turn)), 0.0, math.sin(math.radians(turn))] for turn in range(0, 360, 45)]
SPOT_ROUND = [way for turn in range(0, 360, 45)
              for way in (rotate_y([1.0, 0.0, 0.0], turn), unit(add(rotate_y([1.0, 0.0, 0.0], turn + 22.5), [0, 0.8, 0])),
                          unit(sub(rotate_y([1.0, 0.0, 0.0], turn + 22.5), [0, 0.8, 0])))]


class Boxes:
    """Boxes a line is weighed against: (CFrame, size) each, kept with the
    upright box round it, which most lines are nowhere near, and that round
    them all."""

    def __init__(self, boxes=()):
        self.rows, self.bounds = [], []
        for cf, size in boxes:
            half = [s / 2 for s in size]
            # The box's axes, each as its own row, and its middle along them.
            axes = [[cf.R[j][i] for j in range(3)] for i in range(3)]
            self.rows.append((axes, [dot(axis, cf.p) for axis in axes], half))
            reach = [sum(abs(axes[k][i]) * half[k] for k in range(3)) for i in range(3)]
            self.bounds.append((sub(cf.p, reach), add(cf.p, reach)))
        self.low = [min([low[i] for low, _ in self.bounds] or [math.inf]) for i in range(3)]
        self.high = [max([high[i] for _, high in self.bounds] or [-math.inf]) for i in range(3)]

    def hit(self, a, b, pad=0.0):
        """Whether the line from a to b passes within pad of any of them
        (CutsceneSpotted's crosses, each way of a box widened by pad)."""
        # A turned box widened by pad each way reaches up to root three of it further along the world's own ways.
        wide = pad * 1.7321
        lx, hx = (a[0], b[0]) if a[0] < b[0] else (b[0], a[0])
        ly, hy = (a[1], b[1]) if a[1] < b[1] else (b[1], a[1])
        lz, hz = (a[2], b[2]) if a[2] < b[2] else (b[2], a[2])
        lx, ly, lz, hx, hy, hz = lx - wide, ly - wide, lz - wide, hx + wide, hy + wide, hz + wide
        low, high = self.low, self.high
        if lx > high[0] or hx < low[0] or lz > high[2] or hz < low[2] or ly > high[1] or hy < low[1]:
            return False
        for (axes, middle, half), (low, high) in zip(self.rows, self.bounds):
            if ly > high[1] or hy < low[1] or lx > high[0] or hx < low[0] or lz > high[2] or hz < low[2]:
                continue
            low, high = 0.0, 1.0
            for axis, m, h in zip(axes, middle, half):
                start = axis[0] * a[0] + axis[1] * a[1] + axis[2] * a[2] - m
                step = axis[0] * (b[0] - a[0]) + axis[1] * (b[1] - a[1]) + axis[2] * (b[2] - a[2])
                reach = h + pad
                if abs(step) < 1e-9:
                    if abs(start) > reach:
                        break
                else:
                    t0, t1 = (-reach - start) / step, (reach - start) / step
                    if t0 > t1:
                        t0, t1 = t1, t0
                    low, high = max(low, t0), min(high, t1)
                    if low > high:
                        break
            else:
                return True
        return False


    def off(self, p):
        """How far p is from the nearest of them."""
        return min([math.sqrt(sum(max(abs(dot(axis, p) - m) - h, 0.0) ** 2 for axis, m, h in zip(axes, middle, half)))
                    for axes, middle, half in self.rows] or [math.inf])

    def first(self, a, b):
        """How far along the line from a to b it first enters any of them, as
        a share of it, or None: what a ray from a meets, which is nothing of
        what it starts in."""
        found = None
        for axes, middle, half in self.rows:
            low, high = 0.0, 1.0
            for axis, m, h in zip(axes, middle, half):
                start, step = dot(axis, a) - m, dot(axis, sub(b, a))
                if abs(step) < 1e-9:
                    if abs(start) > h:
                        break
                else:
                    t0, t1 = sorted(((-h - start) / step, (h - start) / step))
                    low, high = max(low, t0), min(high, t1)
                    if low > high:
                        break
            else:
                if low > 0 and (found is None or low < found):
                    found = low
        return found


class Surroundings:
    """What is round the team, as CutsceneSpotted's World asks it of the live
    map: here the ground at `floor` and boxes, `solid` for the map's (a wall,
    a building) and `mast` for the radio mast's own parts (a lattice's struts,
    its hut). `boxed` is the boxes of what of the mast is not shaped like its
    own: a cast meets the shape, which is among `mast`, but the engine's
    bounds query goes by the box."""

    def __init__(self, solid=(), mast=(), floor=0.0, boxed=()):
        self.solid, self.mast, self.floor, self.boxed = Boxes(solid), Boxes(mast), floor, Boxes(boxed)

    def masted(self, eye, point, short, pad):
        far = length(sub(point, eye))
        return far > short and self.mast.hit(eye, lerp(eye, point, (far - short) / far), pad)

    def sees(self, eye, point, short):
        far = length(sub(point, eye))
        if far <= short:
            return True
        end = lerp(eye, point, (far - short) / far)
        return not (self.solid.hit(eye, end) or self.mast.hit(eye, end))

    def met(self, a, b):
        found = [share for share in (self.solid.first(a, b), self.mast.first(a, b)) if share is not None]
        return min(found) if found else None

    def lift(self, spot):
        """CutsceneController's aboveGround, over the floor and the boxes; and
        no place, lifted further than LIFT_MOST."""
        top = add(spot, [0, 0.5 if self.met(spot, add(spot, [0, 8, 0])) is not None else 8.0, 0])
        low = [spot[0], spot[1] - 22, spot[2]]
        share = self.met(top, low)
        below = max(self.floor, top[1] + (low[1] - top[1]) * share if share is not None else -math.inf)
        up = max(spot[1], below + 2.0)
        return [spot[0], up, spot[2]] if up - spot[1] <= SPOT["LIFT_MOST"] else None

    def room(self, eye, berth):
        def meets(boxes, way, reach):
            return boxes.hit(eye, add(eye, mul(way, reach)))

        if any(meets(self.solid, way, berth["lens"]) or meets(self.mast, way, berth["lens"]) for way in SPOT_LENS_WAYS):
            return False
        # The bounds query says only that nothing of the mast is near; what it does find, the short casts look for.
        if not (self.mast.hit(eye, eye, berth["mast"]) or self.boxed.hit(eye, eye, berth["mast"])):
            return True
        return not any(meets(self.mast, way, berth["mast"]) for way in SPOT_ROUND)


def survivor(root, facing=(0.0, 0.0, -1.0), helmet=False):
    """A survivor as the shot weighs them (CutsceneSpotted's Body), looking the
    way `facing`: the figure's, a head 1.2 studs across, its middle 1.5 over
    the root; or (`helmet`) one in a ball of a helmet 2.4 studs across, a rocket
    on their back, as big as such an avatar comes."""
    own = yaw_frame(root, yaw_of(facing))
    middle, wide, tall = (2.24, 1.18, 1.34) if helmet else (1.5, SPOT["FACE"], 0.6)
    head = add(root, [0, middle, 0])
    bulk = [(head, wide, tall)] if helmet else [(head, wide * SPOT["DRUM"], tall * SPOT["DRUM"])]
    if helmet:
        bulk.append((own * [0.0, 0.2, 0.975], 0.5, 1.6))
    return {"root": list(root), "head": head, "chin": sub(head, [0, tall, 0]), "crown": add(head, [0, tall, 0]),
            "wide": wide, "chest": add(root, [0, 0.3, 0]), "trunk": Boxes([(own, (4.0, 2.0, 1.0))]),
            "trunkAt": list(root), "bulk": bulk}


def covered(eggs, eye, point):
    """CutsceneSpotted's: whether any of `eggs` (middle, half how wide, half
    how tall) stands on the line from eye to point."""
    for middle, wide, tall in eggs:
        squash = wide / tall
        fx, fy, fz = eye[0] - middle[0], (eye[1] - middle[1]) * squash, eye[2] - middle[2]
        wx, wy, wz = point[0] - eye[0], (point[1] - eye[1]) * squash, point[2] - eye[2]
        s = min(max(-(fx * wx + fy * wy + fz * wz) / max(wx * wx + wy * wy + wz * wz, 1e-6), 0.0), 1.0)
        if math.sqrt((fx + wx * s) ** 2 + (fy + wy * s) ** 2 + (fz + wz * s) ** 2) < wide:
            return True
    return False


def pick_spotted(fr, centre, bodies, mine, world):
    """CutsceneSpotted.pick, function for function: where Spotted's camera
    stands for `bodies` in the `world` round them, or None where no place
    shows anybody; and what it shows (`shown` and `half`: which of them)."""
    a, b = SHOT["Spotted"]
    bare = {k: v for k, v in fr.items() if k != "spotted"}
    halfway, ending = (a + b) / 2, b - 0.01
    watched = int(SPOT["WATCHED"])
    # Each: what the shot looks at, through what lens, and where HULL and SHAPE are by then.
    moments = []
    for k in range(watched + 1):
        reduced = k == watched
        t = halfway if reduced else a + (ending - a) * k / (watched - 1)
        cf = helicopter(t, fr)
        subject, fov = camera(t, bare, reduced, cf * centre)[1:3]
        moments.append((subject, fov, [cf * point for point in SPOT_HULL], [cf * point for point in SPOT_SHAPE]))
    last = moments[watched - 1]
    cuts = []
    for reduced in (False, True):
        gap = CUT["ReduceMotionCut"] / 2 if reduced else 0.001
        for edge, other in ((a, -gap), (b, gap)):
            there = helicopter(edge + other, fr)
            pos, look, fov, _, _ = camera(edge + other, bare, reduced, there * centre)
            t = edge - other
            cf = helicopter(t, fr)
            cuts.append((t, reduced, cf, cf * centre, pos, unit(sub(look, pos)),
                         _facing_on_screen(there, there * centre, pos, look, fov)))

    def uncovered(eye, fine):
        to = sub(last[0], eye)
        far = length(to)

        def near(middle, reach):
            gap = sub(middle, eye)
            along_ = dot(gap, to) / far
            return along_ > 0 and length(sub(gap, mul(to, along_ / far))) - reach < SPOT["HULL_REACH"] * along_ / far

        eggs = [(middle, wide * SPOT["AIR"], tall * SPOT["AIR"]) for body in bodies for middle, wide, tall in body["bulk"]]
        eggs = [egg for egg in eggs if near(egg[0], max(egg[1], egg[2]))]
        trunks = [body["trunk"] for body in bodies if near(body["trunkAt"], math.sqrt(2.0 ** 2 + 1.0 + 0.25))]
        rows = [[not covered(eggs, eye, point) and not any(trunk.hit(eye, point) for trunk in trunks)
                 for point in moment[3 if fine else 2]] for moment in moments]
        return rows, sum(map(sum, rows)) / (len(rows) * len(rows[0]))

    def unwalled(eye, rows, fine):
        for i, there in enumerate(last[3 if fine else 2]):
            clears, was = False, None
            for k, moment in enumerate(moments):
                point = moment[3][i] if fine else moment[2][0] if i == 0 else there
                if was is None or length(sub(point, was)) > 2:
                    was = point
                    clears = world.sees(eye, point, 0) and not (fine and world.masted(eye, point, 0, SPOT["TIGHT_PAD"]))
                rows[k][i] = rows[k][i] and clears
        return sum(map(sum, rows)) / (len(rows) * len(rows[0]))

    def apart_from(index, other):
        return other != index and length(sub(bodies[other]["head"], bodies[index]["head"])) >= bodies[index]["wide"]

    def mate_hides(eye, index, point):
        return any(apart_from(index, k) and (other["trunk"].hit(eye, point) or covered(other["bulk"], eye, point))
                   for k, other in enumerate(bodies))

    def behind_another(eye, index):
        body = bodies[index]
        for face in (body["head"], body["chin"]):
            to = sub(face, eye)
            run = to[0] * to[0] + to[2] * to[2]
            for k, other in enumerate(bodies):
                if run > 1e-6 and apart_from(index, k):
                    offset = sub(other["root"], eye)
                    s = (offset[0] * to[0] + offset[2] * to[2]) / run
                    if 0 < s < 0.95:
                        miss = math.hypot(offset[0] - to[0] * s, offset[2] - to[2] * s) - body["wide"] * s
                        across = SPOT["DEEP"] / math.sqrt(run)
                        height = eye[1] + min(to[1] * (s - across), to[1] * (s + across))
                        if (miss < max(SPOT["BODY"], other["wide"]) and height < other["crown"][1]) \
                                or (miss < SPOT["ARMS"] and height < other["root"][1] + SPOT["SHOULDERS"]):
                            return True
        return False

    def heads_of(shown):
        chins = [bodies[index]["chin"] for index in shown]
        return chins + [bodies[index]["crown"] for index in shown], mean_of(chins)

    def holds(eye, shown, heads, looked_at, lens, rows):
        sides, tops = [], []
        if mine is not None and mine in shown:
            body = bodies[mine]
            along_ = flat(sub(body["head"], eye))
            across = mul(cross(along_, UP), body["wide"])
            sides = [add(body["head"], across), sub(body["head"], across)]
            tops = [add(body["crown"], mul(along_, SPOT["FACE"])), sub(body["crown"], mul(along_, SPOT["FACE"]))]
        before, through, look, seen, light = None, 0, None, 0, 0
        for k, (subject, fov, hull, _) in enumerate(moments):
            subject, fov = looked_at or subject, max(fov, lens)
            if before is None or fov != through or length(sub(subject, before)) > 1:
                before, through = subject, fov
                look, fits = held_look(eye, subject, fov, heads)
                if not fits or not all(in_frame(eye, look, fov, side) for side in sides) \
                        or not all(in_frame(eye, look, fov, top, 1.0) for top in tops):
                    return False, 0.0, 0.0
            for i, point in enumerate(hull if rows else ()):
                if rows[k][i] and in_frame(eye, look, fov, point, 1.0):
                    seen += 1
                    light += i == 0
        return True, seen / (len(moments) * len(SPOT_HULL)), light / len(moments)

    def closely(eye, shown, heads, looked_at, lens):
        views = []
        for subject, fov, _, _ in moments:
            fov = max(fov, lens)
            views.append((held_look(eye, looked_at or subject, fov, heads)[0], fov))
        seen = light = 0
        if looked_at is None:
            rows = uncovered(eye, True)[0]
            unwalled(eye, rows, True)
            for k, moment in enumerate(moments):
                for i, point in enumerate(moment[3]):
                    if rows[k][i] and in_frame(eye, *views[k], point, 1.0):
                        seen += 1
                        light += i == 0
        hidden = []
        for index in shown:
            body = bodies[index]
            out = mul(cross(flat(sub(body["head"], eye)), UP), body["wide"])
            up = mul(sub(body["crown"], body["chin"]), 0.5)
            gone = 0
            for turn in range(30, 361, 30):
                far = 0.85 if turn % 60 == 0 else 0.45
                point = add(body["head"], mul(add(mul(out, math.cos(math.radians(turn))),
                                                  mul(up, math.sin(math.radians(turn)))), far))
                neck = [0, SPOT["NECK"], 0]
                gone += any(not in_frame(eye, *view_, point, 1.0) for view_ in (views[0], views[watched - 1])) \
                    or body["trunk"].hit(add(eye, neck), add(point, neck)) \
                    or mate_hides(eye, index, point) or not world.sees(eye, point, 0)
            hidden.append(gone)
        return seen / (len(moments) * len(SPOT_SHAPE)), light / len(moments), hidden

    def cuts_well(chosen):
        trial = dict(fr, spotted=chosen)
        for t, reduced, cf, middle, was, direction, facing in cuts:
            pos, look, fov, _, _ = camera(t, trial, reduced, middle)
            here = _facing_on_screen(cf, middle, pos, look, fov)
            if facing is not None and here is not None and min(abs(facing), abs(here)) >= SPOT["NEUTRAL"] \
                    and (facing > 0) != (here > 0):
                return False
            if not reduced and length(sub(pos, was)) < SPOT["JUMP_MOVE"] \
                    and angle_between(sub(look, pos), direction) < SPOT["JUMP_ANGLE"]:
                return False
        return True

    def worth(you, faces, with_them, chests, airy):
        return 2000 * you + faces + with_them + 2 * chests / len(bodies) + airy / 2

    def view_of(seen, light):
        if seen >= SPOT["HELI_SHARE"] - 1e-6:
            return 50 + 30 * seen + 20 * light
        return 20 + 30 * seen + 20 * light if light >= SPOT["HELI_SHARE"] - 1e-6 else -math.inf

    roots = [body["root"] for body in bodies]
    team = mean_of(roots)
    roomy_berth = {"mast": SPOT["MAST_ROOM"], "lens": SPOT["LENS_ROOM"]}
    tight_berth = {"mast": SPOT["TIGHT_MAST"], "lens": SPOT["TIGHT_LENS"]}
    taken = [None, -math.inf, None]
    tried = [0]
    everybody_whole = SPOT_FACES[2] * len(bodies)
    fov_plain = CUT["Fov"]

    def hopeful(cost):
        return worth(2, everybody_whole, view_of(1, 1), len(bodies), 2) - cost > taken[1] + SPOT["LEAST"]

    def weigh(eye, place, cost, high):
        authored = tried[0] == 1
        if any(length(sub(body["root"], eye)) < SPOT["NEAREST"]
               or length(sub(body["head"], eye)) < body["wide"] + SPOT["FADED"] for body in bodies):
            return
        you = roots[mine] if mine is not None else team
        distance = length(sub(you, eye))
        shade = SPOT["SHADE"] * (1 - dot(flat(sub(eye, you)), flat(sub(fr["lz"], you)))) / 2

        def viewed(solo, seen, light, lens):
            wide = max(math.tan(math.radians(lens) / 2) / math.tan(math.radians(fov_plain) / 2), 1)
            return (SPOT["ALONE"] - shade if solo else view_of(seen, light)) \
                - SPOT["FAR_COST" if solo else "FAR_COST_WITH"] * max(distance * wide - SPOT["FAR_FROM"], 0) \
                - (SPOT["WIDE_COST"] if lens > fov_plain else 0)

        rows, most = uncovered(eye, False)
        apart = [0.0]

        def beaten(level, faces):
            with_them = max(viewed(False, most, 1 if most > 0 else 0, fov_plain) - apart[0], viewed(True, 0, 0, fov_plain))
            return worth(level, faces, with_them, len(bodies), 2) - cost <= taken[1] + SPOT["LEAST"]

        if beaten(2, everybody_whole):
            return
        roomy = [True]
        crowded = [behind_another(eye, index) for index in range(len(bodies))]
        sight = [3] * len(bodies)

        def graded(index):
            body = bodies[index]
            way = cross(flat(sub(body["head"], eye)), UP)
            out = mul(way, SPOT["CHEEK"] * body["wide"] / SPOT["FACE"])
            seen, hidden = [], 0
            for k, point in enumerate((body["head"], body["crown"], body["chin"], add(body["head"], out),
                                       sub(body["head"], out))):
                if crowded[index] and mate_hides(eye, index, point) or k > 0 and not world.sees(eye, point, 0):
                    hidden += 1
                    if hidden > 2:
                        return 0
                else:
                    seen.append(point)
            tall = max(length(sub(body["crown"], body["chin"])) / 2, length(out))
            if world.masted(eye, body["head"], SPOT["REACHED"], tall + SPOT["TIGHT_PAD"]):
                roomy[0] = False
                for point in seen:
                    if world.masted(eye, point, SPOT["REACHED"], SPOT["TIGHT_PAD"]):
                        hidden += 1
                        if hidden > 2:
                            return 0
            if roomy[0]:
                room = SPOT["SHOULDER"] + SPOT["MAST_PAD"]
                roomy[0] = not world.masted(eye, body["head"], room, room) and all(
                    world.sees(eye, add(body["head"], mul(way, side * SPOT["SHOULDER"])), SPOT["BESIDE"]) for side in (-1, 1))
            return 3 - hidden

        def pressed(index):
            return 0 if not crowded[index] else SPOT["PRESSED"] if index == mine else SPOT["CROWDED"]

        def face_of(index):
            return SPOT_FACES[sight[index] - 1] - pressed(index) if sight[index] > 0 else 0

        def level():
            return 0 if mine is not None and sight[mine] == 0 else 2

        def faces_of(indices):
            return sum(face_of(index) for index in indices)

        all_of = range(len(bodies))
        if beaten(2, faces_of(all_of)):
            return
        order_of = ([mine] if mine is not None else []) + [index for index in all_of if index != mine]
        for index in order_of:
            if not world.sees(bodies[index]["head"], eye, 0):
                sight[index] = 0
            if beaten(level(), faces_of(all_of)):
                return
        in_sight = [index for index in all_of if sight[index] > 0]
        if most > 0 and in_sight and not held_look(eye, last[0], SPOT_WIDER[-1], heads_of(in_sight)[0])[1]:
            apart[0] = min([math.inf] + [face_of(index) for index in in_sight if index != mine])
            if beaten(level(), faces_of(all_of)):
                return
        if mine is not None and sight[mine] > 0:
            sight[mine] = graded(mine)
            if beaten(level(), faces_of(all_of)):
                return
        if high:
            lifted = world.lift(eye)
            if lifted is None or length(sub(lifted, eye)) > 0.01:
                if lifted is not None:
                    weigh(lifted, place, cost, False)
                return
        if most > 0:
            most = unwalled(eye, rows, False)
            if beaten(level(), faces_of(all_of)):
                return
        order = []
        for index in all_of:
            if index != mine and sight[index] > 0:
                sight[index] = graded(index)
                if beaten(level(), faces_of(all_of)):
                    return
            if sight[index] > 0:
                order.append(index)
        if not order:
            return
        order.sort(key=lambda index: (index != mine, length(sub(bodies[index]["head"], eye)), index))

        lenses = [fov_plain] if authored else [fov_plain] + SPOT_WIDER
        pictures = []
        for solo in (True,) if most == 0 else (False,) if authored else (False, True):
            if solo and pictures and worth(level(), faces_of(all_of), viewed(True, 0, 0, fov_plain), 0, 0) <= pictures[0][0]:
                break
            best = [None]

            def kept_picture(held, lens):
                heads, middle = heads_of(held)
                fits, share, lit = holds(eye, held, heads, middle if solo else None, lens, None if solo else rows)
                if fits:
                    first = level() if (mine if mine is not None else held[0]) in held else 0
                    value = worth(first, faces_of(held), viewed(solo, share, lit, lens), 0, 0)
                    if value > (best[0][0] if best[0] else -math.inf):
                        best[0] = (value, solo, list(held), share, lit, lens)
                return fits

            def through_lenses(held):
                fits = False
                for lens in lenses:
                    fits = kept_picture(held, lens) or fits
                    if fits and (solo or best[0] and best[0][3] >= SPOT["HELI_WHOLE"] - 1e-6):
                        break
                return fits

            if (apart[0] > 0 and not solo or not through_lenses(order)) and len(order) > 1:
                held = []
                for index in order:
                    held.append(index)
                    if not kept_picture(held, lenses[-1]):
                        held.pop()
                if held and len(lenses) > 1:
                    through_lenses(held)
            if best[0]:
                pictures.append(best[0])
        if len(pictures) > 1 and pictures[1][0] > pictures[0][0]:
            pictures.reverse()
        if not pictures or pictures[0][0] + 3 - cost <= taken[1] + SPOT["LEAST"]:
            return
        if not world.room(eye, roomy_berth):
            roomy[0] = False
            if not world.room(eye, tight_berth):
                return
        cost += 0 if roomy[0] else SPOT["TIGHT_COST"]
        for value, solo, held, seen, light, lens in pictures:
            heads, middle = heads_of(held)
            looked_at = middle if solo else None
            if lens == fov_plain and value + 3 - cost > taken[1]:
                for longest in (CUT["SpottedFovEnd"], (CUT["SpottedFovEnd"] + fov_plain) / 2, fov_plain):  # its LENSES
                    fits, share, lit = holds(eye, held, heads, looked_at, longest, None if solo else rows)
                    if fits and (solo or share >= min(SPOT["HELI_WHOLE"], seen) - 1e-6):
                        lens, seen, light = longest, share, lit
                        break
            chests = sum(world.sees(eye, bodies[index]["chest"], 0) for index in held)
            first = bodies[held[0]]["head"]
            beside = mul(cross(flat(sub(first, eye)), UP), SPOT["AROUND"])
            airy = sum(not world.masted(eye, point, SPOT["BESIDE"], SPOT["MAST_PAD"])
                       for point in (add(first, beside), sub(first, beside)))
            faces = faces_of(held)
            whole = level() if (mine if mine is not None else held[0]) in held else 0
            if worth(whole, faces, viewed(solo, seen, light, lens), chests, airy) - cost <= taken[1]:
                continue
            seen, light, hidden = closely(eye, held, heads, looked_at, lens)
            faces, shown, half, yours = 0, [], [], 2 if mine is None else 0
            for index, lost in zip(held, hidden):
                own = index == (mine if mine is not None else held[0])
                if lost <= SPOT["MOST_LOST"]:
                    faces += SPOT_FACES[2] - pressed(index) - SPOT["FACE_LOST"] * (2 * lost if own else max(lost - 1, 0))
                if lost <= SPOT["NONE_LOST"]:
                    shown.append(index)
                    if lost > 1:
                        half.append(index)
                if own:
                    whole = 0 if lost > SPOT["MOST_LOST"] else 1 if lost > SPOT["HALF_LOST"] else 2
                if index == mine:
                    yours = 0 if lost > SPOT["NONE_LOST"] else 1 if lost > 1 else 2
            score = worth(whole, faces, viewed(solo, seen, light, lens), chests, airy) - cost
            chosen = {"eye": list(eye), "heads": heads, "at": looked_at, "lens": lens,
                      "light": sub(mean_of([roots[index] for index in held]), UP)}
            if score > taken[1] and cuts_well(chosen):
                taken[:] = [chosen, score, {
                    "shown": shown, "half": half, "of": len(bodies), "you": yours,
                    "heli": 0 if solo else 2 if seen >= SPOT["HELI_SHARE"] - 1e-6 else 1,
                    "place": place + (", a %d-degree lens" % lens if lens > fov_plain else "")
                    + (", without the helicopter" if solo else "")}]
                if roomy[0] and faces == everybody_whole and chests == len(bodies) and airy == 2 \
                        and seen >= SPOT["HELI_CLEAR"] and distance <= SPOT["FAR_FROM"]:
                    taken[1] = math.inf
                return

    def attempt(spot, place, cost):
        tried[0] += 1
        high = spot[1] - (roots[mine] if mine is not None else team)[1] >= 1.5
        eye = spot if high else world.lift(spot)
        if eye is not None:
            weigh(eye, place, cost, high)

    if bodies:
        attempt(camera(halfway, bare, False, helicopter(halfway, fr) * centre)[0], "the authored place", 0)
        anchors = [team] + ([roots[mine]] if mine is not None and len(bodies) > 1 else [])
        for number, places in enumerate(SPOT_STAGES, 1):
            for index, anchor in enumerate(anchors, 1):
                if number == len(SPOT_STAGES) and index < len(anchors):
                    continue  # that one is round you alone
                back = flat(sub(anchor, fr["lz"]))
                for turn, out, up, cost in places:
                    cost += (index - 1) / 2
                    if not hopeful(cost):
                        break
                    way = rotate_y(back, turn)
                    past = roots if index == 1 and (number < len(SPOT_STAGES) or len(anchors) == 1) else ()
                    behind = max([0.0] + [dot(sub(root, anchor), way) for root in past])
                    attempt(add(add(anchor, mul(way, out + behind)), [0, up, 0]),
                            "%d degrees round, %.1f studs off, %g up" % (turn, out + behind, up), cost)
    report = taken[2] or {"shown": [], "half": [], "of": len(bodies), "you": 0, "heli": 0, "place": "the authored place"}
    return taken[0], dict(report, tried=tried[0])


def settle_spotted(fr, bodies=None, mine=0, world=None):
    """fr with Spotted settled as CutsceneController settles it just before
    the shot (CutsceneSpotted.watch), for `bodies` (you alone where the team
    boards from, by default) and what is round them (the radio mast alone,
    mast_of); and what the shot shows."""
    if bodies is None:
        bodies = [survivor(add(fr["board"], [0, 2.5, 0]))]
    settled, report = pick_spotted(fr, AIRFRAME, bodies, mine, world or Surroundings(mast=mast_of(fr)))
    fr = {k: v for k, v in fr.items() if k != "spotted"}
    if settled is not None:
        fr["spotted"] = settled
    return fr, report


# The radio mast as boxes (CFrame, size), for what Spotted's camera is weighed
# against. A Finale Beacon is the map's own, so here a square lattice: four
# legs, a bar across each face every LATTICE_STEP studs and a brace between
# them, up to where the lines to the hover have left it.
LATTICE_STEP = 2.8
LATTICE_TALL = 36.0


def lattice(base, half, tall=LATTICE_TALL):
    corners = ((-half, -half), (half, -half), (half, half), (-half, half))
    boxes = [(base * at(x, tall / 2, z), (0.5, tall, 0.5)) for x, z in corners]
    for step in range(int(tall / LATTICE_STEP)):
        for side in range(4):
            (x0, z0), (x1, z1) = corners[side], corners[(side + 1) % 4]
            face = base * at((x0 + x1) / 2, step * LATTICE_STEP, (z0 + z1) / 2) \
                * ang(0, math.degrees(math.atan2(x1 - x0, z1 - z0)), 0)
            slope = math.degrees(math.atan2(LATTICE_STEP, 2 * half)) * (1 if step % 2 else -1)
            boxes.append((face, (0.2, 0.45, 2 * half)))
            boxes.append((face * at(0, LATTICE_STEP / 2, 0) * ang(slope, 0, 0),
                          (0.15, 0.4, math.hypot(LATTICE_STEP, 2 * half))))
    return boxes


def hut(cf, wide=13.0, deep=9.0, tall=9.0):
    """An equipment hut, its floor's middle at cf: brick walls, and a roof
    that hangs two studs out over them."""
    return [(cf * at(0, tall / 2, 0), (wide, tall, deep)), (cf * at(0, tall + 0.4, 0), (wide + 4, 0.8, deep + 4)),
            (cf * at(0, tall + 1.6, 0), (wide - 1, 1.6, deep - 1))]


def mast_of(fr, drawn=False):
    """The mast of a frame the preview could play, for settle_spotted: the
    stand-in's pole and hut as buildStandInMast puts them up (`drawn`, whatever
    the layout, as the storyboard draws one: mast), or a Finale Beacon as a
    solid column, four studs wide where the team leaves it room."""
    foot, top = fr["beaconFoot"], fr["beacon"]
    if drawn or fr.get("layout") == "standin":
        tall = top[1] - foot[1] - 0.9
        away = flat(sub(foot, fr["lz"]))
        return [(at(foot[0], foot[1] + tall / 2, foot[2]), (1.4, tall, 1.4)),
                (at(*add(add(foot, [0, 2.5, 0]), mul(away, -4))), (6, 5, 5))]
    wide = 2 * max(min(2.0, flat_distance(foot, fr["board"]) - 1.6), 0.4)
    tall = top[1] - foot[1]
    return [(at(foot[0], foot[1] + tall / 2, foot[2]), (wide, tall, wide))]


RUN_PEAK = 1.15  # CutsceneTimeline's RUN_PEAK: a run is this much quicker than its average at its quickest (run_ease)


def run_plan(distance, at_time):
    """CutsceneTimeline.runPlan: the run to the door for a boarder `distance`
    studs from it who has to reach it at at_time: when it starts, and how
    long it takes. RunSpeed, between RunMinSeconds and RunMaxSeconds; and no
    quicker at its quickest than RunSprint, however long the way round, up
    to RunLongest."""
    seconds = max(CUT["RunMinSeconds"], min(CUT["RunMaxSeconds"], distance / CUT["RunSpeed"]))
    seconds = min(max(seconds, distance * RUN_PEAK / CUT["RunSprint"]), CUT["RunLongest"])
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
SIT_SIDE = 0.76  # its SIT_SIDE: a sit's step sideways into line with the seat starts this far through
GROUND_DUCK = (0.25, 0.3)  # its GROUND_DUCK: when a hop from the ground starts leaning in, and over how long
HANG_DUCK = (0.3, 0.2)  # its HANG_DUCK: and a hop in from hanging, once the body is past the door's floor
CLIMB_CLEAR = 0.55  # its CLIMB_CLEAR: a single hop has left its take-off point clear this far through
CLEAR_ROOM = 2.05  # its CLEAR_ROOM: and not before its root stays this far from where it stood there
CLEAR_SAMPLES = 40  # its CLEAR_SAMPLES: through each stage, to find when
BOARD_GAP = 0.1  # its BOARD_GAP: and the next one in that way in starts this long after that
PASS_NEAR = 2.2  # its PASS_NEAR: a way passing a turning point nearer than this waits for its sitter to sit
DOOR_NEAR = 1.5  # its DOOR_NEAR: a door seat this near a way in waits for whoever climbs there to rise
WALK_CORNER = 0.5  # its WALK_CORNER: studs either side of a corner a walk turns over
ARC_ENDS = 0.85  # its ARC_ENDS: a hop's feet are back on the line up this far in, under the roof's edge
ACROSS_LEADS = 0.25  # its ACROSS_LEADS: a hop is across onto the way in inside this far through
TURN_STEP = 0.6  # its TURN_STEP: a door sitter's turn steps back to the take-off point from this far through
REACH_UP = 0.5  # its REACH_UP: a jump to hang has its arms up at its sides this far through, then leans them in
REACH_DOWN = 0.4  # its REACH_DOWN: and the hop on from the hang has them down at its sides this far through
REACH_FRONT = 90.0  # its REACH_FRONT: a door sitter (facing out) raises its arms this far round toward its front
ENTER_AT = 0.45  # its ENTER_AT: a climb is in past the hull this far through its last hop
LEAVE_RISE = 2.0  # its LEAVE_RISE: and has left the ground at the door once it stands this far up
ENTER_CLEAR = 1.65  # its ENTER_CLEAR: in only once the last one in has walked this far on
ENTRY_REACH = 2.9  # its ENTRY_REACH: and only once sat, where it turns this near where the next lands
PASS_GAP = 0.1  # its PASS_GAP: a turning point an earlier walk passes, turned at this long after
DOOR_LEAD = 0.12  # its DOOR_LEAD: a door sitter arrives this long after the climber beside it has left the ground
DOOR_CLEAR = 0.2  # its DOOR_CLEAR: and after the other door sitter has (at a high door, if one at a time there),
#   and at a door one hop up after every climber has
HANG_ROOMS = (1.5, 1.2, 0.9, 0.6)  # its HANG_ROOMS: at a hang door, each climb waits for every earlier one's
#   root to be this far in from where it left the ground (out of the door's way), the furthest that fits
DOOR_SIT_GAP = 0.1  # its DOOR_SIT_GAP: and is sat this long after the last one in has walked off the door
DOOR_REACH = 3.0  # its DOOR_REACH: and after anybody sitting this near its seat has sat
HURRY_MIN = 0.6  # its HURRY_MIN: walks, turns and sits as quick as this share of their time, at the last
HURRY_STEPS = 8  # its HURRY_STEPS: tried in this many steps
# A sitter's shins in the seat's own frame (the previz figure's, which the
# install verifier measures): x within SHINS[0], z from SHINS[1] to SHINS[2].
SHINS = (0.975, -2.075, -1.125)
# Its STANDER and SITTER: a stander's and a sitter's body seen from above, in
# their own frames (x across, z along, forward is -z): (x0, x1, z0, z1) boxes,
# what a standing place must clear by ROOM_GAP.
STANDER = ((-1.925, 1.925, -0.5, 0.5),)
SITTER = ((-1.0, 1.0, -0.625, 0.625), (-0.975, 0.975, SHINS[1], 0.2), (-1.925, -0.975, -1.55, 0.35),
          (0.975, 1.925, -1.55, 0.35))
ROOM_GAP = 0.05
STANDING = ((1.65, 1), (0.55, -1))  # CutsceneController's STANDING: in from where the hop lands, on which way in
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


def seated_root(seat, number, seat_height):
    """CutsceneTimeline's seatedRoot: a sitter's root on seat `number` (its
    top, `seat`), seat_height over it, and 0, 0.03 or 0.06 higher in turn
    by number and on the even seats 0.02 back into the seat, so no two
    sitters side by side share a face (z-fighting)."""
    n = number - 1
    up, back = seat_height + 0.03 * (n % 3), 0.02 * (n % 2)
    R = seat.R
    return CF(R, [seat.p[k] + R[k][1] * up + R[k][2] * back for k in range(3)])


def door_outer(seat, door):
    """Which arm of a door seat's sitter is its outer one, out by the door's
    post: 1 its right, -1 its left, as its seat (a CFrame on the seat's top,
    facing the way its sitter does) lies to its own right or left of the
    Door marker `door` (Seat 1 right, Seat 2 left). CutsceneController
    folds that arm in on the built-in helicopter as its sitter sits,
    hiding it while the hop back carries it in through the hull, and the
    previz weighs it so from then (fold_at, body_obbs' doorsit body,
    figure)."""
    right = [seat.R[0][0], seat.R[1][0], seat.R[2][0]]
    return 1 if dot(sub(seat.p, door), right) > 0 else -1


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
    arc = CUT["HopArc"] * math.sin(math.pi * clamp01(inward / ARC_ENDS))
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
    """How near, flat across, a path passes a point. (clamp01 and min written
    out: the same arithmetic, called tens of thousands of times a run.)"""
    best = math.inf
    sx, sz = spot[0], spot[2]
    for i in range(len(points) - 1):
        a, b = points[i], points[i + 1]
        ax, az = a[0], a[2]
        lx, lz = b[0] - ax, b[2] - az
        size2 = lx ** 2 + lz ** 2
        if size2 < 1e-9:
            s = 0.0
        else:
            s = ((sx - ax) * lx + (sz - az) * lz) / size2
            s = 0.0 if s < 0.0 else (s if s < 1.0 else 1.0)
        gap = math.hypot(ax + lx * s - sx, az + lz * s - sz)
        if gap < best:
            best = gap
    return best


def sit_back(frm, to, yaw, u):
    """CutsceneTimeline.sitBack: from standing at frm (a root) back and down
    onto to (the root sat), facing yaw; any step sideways into line with the
    seat comes last."""
    back = [math.sin(yaw), 0.0, math.cos(yaw)]
    d = sub(to, frm)
    behind = d[0] * back[0] + d[2] * back[2]
    side = [d[0] - back[0] * behind, 0.0, d[2] - back[2] * behind]
    k = smooth(u)
    s = smooth((u - SIT_SIDE) / (1 - SIT_SIDE))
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


FOOT_PAD = 0.01  # its FOOT_PAD: a way round a keep-out passes its corners this far out
RUN_SAMPLE = 0.05  # its RUN_SAMPLE: seconds between the moments a run is weighed against another under way
RUN_TRIES = 3  # its RUN_TRIES: bends tried round runs under way
START_SLACK = 0.1  # its START_SLACK: a spot a leg starts within its clear of counts once it comes this much nearer
ROUND_MARKS = 2  # its ROUND_MARKS: times the way round the keep-outs is found again round the marks it passes
MARK_LEAST = 0.5  # its MARK_LEAST: a mark kept out of no less than this round (else left to the bends)
EXIT_TURNS = (30.0, -30.0, 60.0, -60.0, 90.0, -90.0)  # its EXIT_TURNS: degrees off its first leg a run may leave by...
EXIT_REACH = (3.0, 4.5)  # its EXIT_REACH: ...to a corner this far out (corners_round's exits)


def footprint_of(heli_kit):
    """CutsceneController's footprintOf: the airframe seen from above, in its
    own frame (x0, x1, z0, z1): every part that can be seen, the rotors left
    out (the Base and the Rotor Blur are clear)."""
    x0 = z0 = math.inf
    x1 = z1 = -math.inf
    for row in heli_kit.parts:
        if (row.get("transparency") or 0) >= 0.99 or row.get("parent") in ("Main Rotor", "Tail Rotor"):
            continue
        sx, sy, sz = row["size"]
        R, p = row["cf"].R, row["cf"].p
        ex = abs(R[0][0]) * sx / 2 + abs(R[0][1]) * sy / 2 + abs(R[0][2]) * sz / 2
        ez = abs(R[2][0]) * sx / 2 + abs(R[2][1]) * sy / 2 + abs(R[2][2]) * sz / 2
        x0, x1, z0, z1 = min(x0, p[0] - ex), max(x1, p[0] + ex), min(z0, p[2] - ez), max(z1, p[2] + ez)
    return x0, x1, z0, z1


def foot_gap(foot, point):
    """How far a point (in the helicopter's frame) is from the airframe's
    footprint, flat across; 0 inside it."""
    x0, x1, z0, z1 = foot
    dx = max(x0 - point[0], 0.0, point[0] - x1)
    dz = max(z0 - point[2], 0.0, point[2] - z1)
    return math.hypot(dx, dz)


def keep_outs(fr, foot, mast=None, frm=None, props=None, goal=None):
    """CutsceneTimeline's keepOuts: what a run to the door keeps out of, each
    (cf, core, clear, round): a rectangle core (x0, x1, z0, z1) seen from
    above in a frame cf turned about the vertical only, kept `clear` round;
    `round` cuts its corners on that clear's circle (an octagon), else they
    are square (keep_shape). The airframe's footprint, FootClear round it
    (square: the corners the runs have always gone round), in the parked
    frame; the radio mast's foot, MastRunClear round `mast` ((cf, rect):
    mast_footprint, the parts of the mast a running body would meet), or,
    where that is not known, round a square MastRunRadius either side of the
    frame's beaconFoot, square to the airframe; and the props found on the
    way (`props`, (cf, rect) each: props_on), ObstacleClear round each, as
    the mast, and only as far out as `goal` (where the square approach
    starts) where that is nearer; none that frm or goal is on or in."""
    outs = []
    if foot is not None:
        outs.append((parked(fr), foot, CUT["FootClear"], False))
    core = mast_core(fr, mast)
    if core is not None:
        outs.append((core[0], core[1], CUT["MastRunClear"], True))
    for cf, rect in props or ():
        clear, covered = CUT["ObstacleClear"], False
        for point in (frm, goal if goal is not None else frm):
            local = _point(inverse(cf), point)
            reach = math.hypot(max(rect[0] - local[0], 0.0, local[0] - rect[1]),
                               max(rect[2] - local[2], 0.0, local[2] - rect[3]))
            covered = covered or reach <= 0
            clear = min(clear, max(reach - START_SLACK, 0.0))
        if not covered:
            outs.append((cf, rect, clear, True))
    if frm is None:
        return outs
    # A run that starts within the mast's clear, outside its core, keeps out
    # of it only as far out as it starts (by START_SLACK), so it never steps
    # sideways first; one within the airframe's steps out of it by the
    # nearest side (round_airframe), as the runs always have.
    for k, (cf, rect, clear, rounded) in enumerate(outs):
        local = _point(inverse(cf), frm)
        dx = max(rect[0] - local[0], 0.0, local[0] - rect[1])
        dz = max(rect[2] - local[2], 0.0, local[2] - rect[3])
        if rounded and (dx > 0 or dz > 0):
            reach = math.hypot(dx, dz)
            if reach - START_SLACK < clear:
                outs[k] = (cf, rect, max(reach - START_SLACK, 0.0), rounded)
    return outs


_KEEP_SHAPES = {}  # keep_shape's polygons by their keep-outs: the previz's own shortcut, the same answers


def keep_shape(keep, more=0.0):
    """CutsceneTimeline's keepShape: a keep-out (keep_outs) `more` beyond its
    clear, as a convex polygon in the world, flat across: its corners, in
    order, and each side's outward normal (x, z)."""
    cf, rect, clear, rounded = keep
    key = (tuple(map(tuple, cf.R)), tuple(cf.p), tuple(rect), clear, rounded, more)
    shape = _KEEP_SHAPES.get(key)
    if shape is None:
        if len(_KEEP_SHAPES) > 20000:
            _KEEP_SHAPES.clear()
        shape = _KEEP_SHAPES[key] = _keep_shape(cf, rect, clear, rounded, more)
    return shape


def _keep_shape(cf, rect, clear, rounded, more):
    """keep_shape's polygon, worked out."""
    x0, x1, z0, z1 = rect
    c = clear + more
    if rounded:
        k = c * (math.sqrt(2.0) - 1.0)
        local = ((x0 - k, z0 - c), (x1 + k, z0 - c), (x1 + c, z0 - k), (x1 + c, z1 + k), (x1 + k, z1 + c),
                 (x0 - k, z1 + c), (x0 - c, z1 + k), (x0 - c, z0 - k))
    else:
        local = ((x0 - c, z0 - c), (x1 + c, z0 - c), (x1 + c, z1 + c), (x0 - c, z1 + c))
    corners = []
    for x, z in local:
        q = _point(cf, [x, 0.0, z])
        if not corners or math.hypot(q[0] - corners[-1][0], q[2] - corners[-1][2]) > 1e-6:
            corners.append(q)
    if len(corners) > 1 and math.hypot(corners[0][0] - corners[-1][0], corners[0][2] - corners[-1][2]) <= 1e-6:
        corners.pop()
    mx = sum(q[0] for q in corners) / len(corners)
    mz = sum(q[2] for q in corners) / len(corners)
    normals = []
    for i in range(len(corners)):
        a, b = corners[i], corners[(i + 1) % len(corners)]
        nx, nz = b[2] - a[2], a[0] - b[0]
        size = math.hypot(nx, nz)
        nx, nz = nx / size, nz / size
        if nx * (a[0] - mx) + nz * (a[2] - mz) < 0:
            nx, nz = -nx, -nz
        normals.append((nx, nz))
    shape = _Shape((corners, normals))
    shape.box = (min(q[0] for q in corners) - 1e-6, max(q[0] for q in corners) + 1e-6,
                 min(q[2] for q in corners) - 1e-6, max(q[2] for q in corners) + 1e-6)
    return shape


class _Shape(tuple):
    """keep_shape's polygon, (corners, normals), and its box flat across,
    (x0, x1, z0, z1) a hair out: the previz's own shortcut in _cuts_shape (a
    segment wholly to one side of the box is clear of the polygon), the same
    answers."""


def mast_core(fr, mast):
    """The radio mast's foot keep_outs keeps MastRunClear round, (cf, rect):
    `mast` (mast_footprint), or where its parts are not known a square
    MastRunRadius either side of the frame's beaconFoot, square to the
    airframe; None for a frame with no mast."""
    if mast is not None:
        return mast
    if fr.get("beaconFoot") is None:
        return None
    r = CUT["MastRunRadius"]
    return CF(parked(fr).R, list(fr["beaconFoot"])), (-r, r, -r, r)


def _cuts_shape(a, b, shape):
    """CutsceneTimeline's cutsShape: whether the segment a-b passes through
    the inside of a convex polygon (keep_shape), flat across."""
    box = getattr(shape, "box", None)
    if box is not None and ((a[0] < box[0] and b[0] < box[0]) or (a[0] > box[1] and b[0] > box[1])
                            or (a[2] < box[2] and b[2] < box[2]) or (a[2] > box[3] and b[2] > box[3])):
        return False
    corners, normals = shape
    lo, hi = 0.0, 1.0
    ax, az = a[0], a[2]
    dx, dz = b[0] - ax, b[2] - az
    for v, (nx, nz) in zip(corners, normals):
        num = nx * (v[0] - ax) + nz * (v[2] - az)
        den = nx * dx + nz * dz
        if -1e-12 < den < 1e-12:
            if num <= 0:
                return False
            continue
        s = num / den
        if den < 0:
            if s > lo:  # (max and min written out: the same answers, sooner)
                lo = s
        elif s < hi:
            hi = s
        if lo >= hi:
            return False
    return hi - lo > 1e-9


def cuts_any(shapes, a, b):
    """CutsceneTimeline's cutsAny: whether the way from a to b, flat across,
    cuts into any of `shapes` (keep_shape)."""
    for shape in shapes:
        if _cuts_shape(a, b, shape):
            return True
    return False


def _shortest(a, goal, shapes, nodes_of):
    """The corners of the shortest way from a to goal round `shapes` (convex
    polygons, keep_shape), by the corners of `nodes_of` (each a polygon a
    little beyond its shape): Dijkstra over a, every one of those corners and
    the goal, flat across."""
    nodes = [a]
    for corners, _ in nodes_of:
        nodes += corners
    nodes.append(goal)
    best = [math.inf] * len(nodes)
    prev = [None] * len(nodes)
    best[0] = 0.0
    done = [False] * len(nodes)
    # A corner well inside another keep-out is never reached (every way to it
    # cuts in): left out from the start, the same answer.
    for k in range(1, len(nodes) - 1):
        p = nodes[k]
        for shape in shapes:
            box = getattr(shape, "box", None)
            if box is not None and not (box[0] < p[0] < box[1] and box[2] < p[2] < box[3]):
                continue
            corners, normals = shape
            if min(nx * (v[0] - p[0]) + nz * (v[2] - p[2]) for v, (nx, nz) in zip(corners, normals)) > 1e-4:
                done[k] = True
                break
    for _ in range(len(nodes)):
        i = min((k for k in range(len(nodes)) if not done[k]), key=lambda k: best[k], default=None)
        if i is None:
            break  # (never: the goal is always there to settle last)
        done[i] = True
        if i == len(nodes) - 1:
            break  # the goal's way is settled
        for j in range(len(nodes)):
            if done[j]:
                continue
            # (Whether the leg is clear is asked only of one that would be shorter.)
            d = best[i] + math.hypot(nodes[j][0] - nodes[i][0], nodes[j][2] - nodes[i][2])
            if d < best[j] - 1e-12 and not cuts_any(shapes, nodes[i], nodes[j]):
                best[j], prev[j] = d, i
    chain = []
    k = prev[len(nodes) - 1]
    while k is not None and k != 0:
        chain.append(nodes[k])
        k = prev[k]
    chain.reverse()
    return chain


def round_airframe(fr, outs, frm, goal, marks=()):
    """CutsceneTimeline's roundAirframe: the corners a way from frm to goal
    takes round the keep-outs (keep_outs): none where the straight way is
    clear of them, else the shortest way by their corners, FOOT_PAD out;
    from inside one, out by its nearest side first. And where that way
    passes one of `marks` ((point, clear, push): a teammate still waiting,
    the Boarding lens) nearer than its clear, or than the way starts or
    ends, a square that far round it, square to the airframe, is kept out of
    too, and the way found again (ROUND_MARKS times at most), so a corner
    no bend can move is never by anybody. World points, at frm's height."""
    out = []
    a = list(frm)
    shapes = [keep_shape(keep) for keep in outs]
    for corners, normals in shapes:
        depths = [nx * (v[0] - a[0]) + nz * (v[2] - a[2]) for v, (nx, nz) in zip(corners, normals)]
        if min(depths) > 0:
            k = depths.index(min(depths))
            nx, nz = normals[k]
            a = [a[0] + nx * (depths[k] + FOOT_PAD), a[1], a[2] + nz * (depths[k] + FOOT_PAD)]
            out.append(a)
            break
    if not cuts_any(shapes, a, goal):
        return out
    nodes_of = [keep_shape(keep, FOOT_PAD) for keep in outs]
    chain = _shortest(a, goal, shapes, nodes_of)
    cf = parked(fr)
    inv = inverse(cf)
    la, lg = _point(inv, a), _point(inv, goal)
    kept = set()
    for _ in range(ROUND_MARKS):
        way = [a] + chain + [goal]
        added = False
        for k, (spot, clear, _) in enumerate(marks):
            if k in kept:
                continue
            ls = _point(inv, spot)
            near = min(clear, math.hypot(ls[0] - la[0], ls[2] - la[2]) - START_SLACK,
                       math.hypot(ls[0] - lg[0], ls[2] - lg[2]) - START_SLACK)
            if flat_gap(way, spot) >= near:
                continue
            half = min(near, max(abs(ls[0] - la[0]), abs(ls[2] - la[2])) - START_SLACK,
                       max(abs(ls[0] - lg[0]), abs(ls[2] - lg[2])) - START_SLACK)
            if half < MARK_LEAST:
                continue
            kept.add(k)
            square = (CF(cf.R, list(spot)), (0.0, 0.0, 0.0, 0.0), half, False)
            shapes.append(keep_shape(square))
            nodes_of.append(keep_shape(square, FOOT_PAD))
            added = True
        if not added:
            break
        chain = _shortest(a, goal, shapes, nodes_of)
    return out + [[n[0], frm[1], n[2]] for n in chain]


def corners_round(a, b, spots, shapes, exits=False):
    """CutsceneTimeline's cornersRound: the corners for one leg, a to b, so it
    passes each spot ((point, clear, push)) its clear off, or, one the leg
    starts or ends nearer than that, no nearer than it starts or ends (by
    START_SLACK); each run of spots it passes too near, taken together, a
    stretch past the furthest by its push, from clear before the first to
    clear after the last, on whichever side leaves the way least short of
    the clearance it misses most, then of those clearances all told (a way
    that cuts into a keep-out, keep_outs, counted worse than any), then is
    shorter; or no corners at all, where neither side does better than the
    leg as it is."""
    leg = [b[0] - a[0], b[2] - a[2]]
    size = math.hypot(leg[0], leg[1])
    if size < 1e-6:
        return []
    d = [leg[0] / size, leg[1] / size]
    n = [-d[1], d[0]]
    # How near the way may pass each spot: its clear, or where it starts or ends.
    near = [min(clear, math.hypot(spot[0] - a[0], spot[2] - a[2]) - START_SLACK,
                math.hypot(spot[0] - b[0], spot[2] - b[2]) - START_SLACK) for spot, clear, _ in spots]

    def worth(path, bound=None):
        # Its legs cutting into a keep-out, how far short of its clearance it
        # passes the spot it passes nearest that (one run straight through
        # somebody is worse than two near passes), all told, and its length.
        # Given `bound`, None for one no better than that: the previz's own
        # shortcut (it stops at the first count that settles it), the same
        # answers.
        cuts = sum(1 for i in range(len(path) - 1) if cuts_any(shapes, path[i], path[i + 1]))
        if bound is not None and cuts > bound[0]:
            return None
        misses = []
        for k, (spot, _, _) in enumerate(spots):
            miss = max(near[k] - flat_gap(path, spot), 0.0)
            if bound is not None and cuts == bound[0] and miss > bound[1]:
                return None
            misses.append(miss)
        key = cuts, max(misses, default=0.0), sum(misses), path_length(path)
        return key if bound is None or key < bound else None

    best = (worth([a, b]), [])
    if best[0][0] == 0 and best[0][2] == 0.0:
        return []  # nobody too near: no side could do better
    for side in (1.0, -1.0):
        blocking = {}
        corners = []
        for _ in range(3):
            path = [a] + corners + [b]
            added = False
            for k, (spot, clear, push) in enumerate(spots):
                if k in blocking or flat_gap(path, spot) >= near[k]:
                    continue
                rel = [spot[0] - a[0], spot[2] - a[2]]
                along_leg = rel[0] * d[0] + rel[1] * d[1]
                if 0.0 < along_leg < size:
                    blocking[k] = (along_leg, rel[0] * n[0] + rel[1] * n[1], clear, push)
                    added = True
            if not added:
                break
            stretches = []
            for along_leg, off, clear, push in sorted(blocking.values()):
                lo, hi, o = max(along_leg - clear, 0.0), min(along_leg + clear, size), off + side * push
                if stretches and lo <= stretches[-1][1]:
                    last = stretches[-1]
                    last[1] = max(last[1], hi)
                    last[2] = max(last[2], o) if side > 0 else min(last[2], o)
                else:
                    stretches.append([lo, hi, o])
            corners = [[a[0] + d[0] * s_ + n[0] * o, a[1], a[2] + d[1] * s_ + n[1] * o]
                       for lo, hi, o in stretches for s_ in (lo, hi)]
        key = worth([a] + corners + [b], best[0])
        if key is not None:
            best = (key, corners)
    # And for the leg a run starts on (`exits`), one corner EXIT_REACH out from
    # where it starts, EXIT_TURNS off the leg, weighed the same way: one
    # hemmed in by teammates leaves between two of them. Never one the way
    # would turn back through by more than bend_round's 120 degrees (only on
    # a short leg): bend_round cuts such a corner, but not where the run
    # starts inside a keep-out, by the door, and there it would double back.
    if exits:
        for turn in EXIT_TURNS:
            c, s_ = math.cos(math.radians(turn)), math.sin(math.radians(turn))
            ex, ez = d[0] * c - d[1] * s_, d[0] * s_ + d[1] * c
            for reach in EXIT_REACH:
                w = [a[0] + ex * reach, a[1], a[2] + ez * reach]
                vx, vz = b[0] - w[0], b[2] - w[2]
                lv = math.sqrt(vx * vx + vz * vz)
                if lv > 1e-6 and (ex * vx + ez * vz) / lv < -0.5:
                    continue
                key = worth([a, w, b], best[0])
                if key is not None:
                    best = (key, [w])
    return best[1]


def bend_round(outs, points, spots, keep, shapes=None):
    """CutsceneTimeline's bendRound: corners put into each leg but the last
    `keep` (corners_round: a clearance and a bend for each spot, the
    keep-outs kept out of). `shapes`: the keep-outs' keep_shape, where the
    caller has them already (the previz's own shortcut)."""
    shapes = shapes or [keep_shape(o) for o in outs]
    out = [points[0]]
    for i in range(len(points) - 1):
        if i < len(points) - 1 - keep:
            out += corners_round(points[i], points[i + 1], spots, shapes, i == 0)
        out.append(points[i + 1])
    # A corner the way turns back through (sharper than 120 degrees) is cut
    # across, where that cuts into no keep-out; never the start, the end or
    # the corner the square approach starts from.
    k = 1
    while k < len(out) - 2:
        a, v, b = out[k - 1], out[k], out[k + 1]
        ux, uz, wx, wz = v[0] - a[0], v[2] - a[2], b[0] - v[0], b[2] - v[2]
        lu, lw = math.hypot(ux, uz), math.hypot(wx, wz)
        if lu > 1e-6 and lw > 1e-6 and (ux * wx + uz * wz) / (lu * lw) < -0.5 and not cuts_any(shapes, a, b):
            del out[k]
            k = max(1, k - 1)
        else:
            k += 1
    return out


def run_ease(u):
    """CutsceneTimeline.runEase: how far along its way a run is u of the way
    through its time (quickest in the middle)."""
    return u * 0.7 + smooth(u) * 0.3


def _legs(points):
    """path_length's legs and their sum, worked out once for _along (the
    previz's own shortcut in run_conflict: the same sums, the same answer)."""
    sizes = [math.hypot(points[i + 1][0] - points[i][0], points[i + 1][2] - points[i][2])
             for i in range(len(points) - 1)]
    return sizes, sum(sizes)


def _along(points, legs, f):
    """along_path's point, f of the way along points, from their _legs."""
    sizes, total = legs
    goal = clamp01(f) * total
    last = len(points) - 2
    for i, size in enumerate(sizes):
        if goal <= size or i == last:
            return lerp(points[i], points[i + 1], 0.0 if size < 1e-9 else min(goal / size, 1.0))
        goal -= size
    return points[-1]


def run_conflict(path, at_time, runners, now=None):
    """CutsceneTimeline's runConflict: where a run along `path` reaching the
    door at at_time comes within RunRoom of a run already under way ((path,
    run_from, run_time) each), the nearest, as that run's point then, and how
    near; (None, inf) if nowhere. Timed as it would run: from when runPlan
    starts it, or from `now`, the moment it is planned at, if that is later
    (startRun runs it in the time left)."""
    legs = _legs(path)
    start = run_plan(legs[1], at_time)[0]
    if now is not None and now > start:
        start = now
    seconds = max(at_time - start, 1e-3)
    worst, spot = math.inf, None
    room = CUT["RunRoom"]
    lox, hix = min(q[0] for q in path) - room, max(q[0] for q in path) + room
    loz, hiz = min(q[2] for q in path) - room, max(q[2] for q in path) + room
    for other, other_from, other_time in runners:
        t0, t1 = max(start, other_from), min(at_time, other_from + other_time)
        if t0 > t1 or (max(q[0] for q in other) <= lox or min(q[0] for q in other) >= hix
                       or max(q[2] for q in other) <= loz or min(q[2] for q in other) >= hiz):
            continue  # (never within RunRoom: the previz's own shortcut, the same answer)
        other_legs = _legs(other)
        k = 0
        while True:
            t = t0 + k * RUN_SAMPLE
            if t > t1:
                break
            mine = _along(path, legs, run_ease(clamp01((t - start) / seconds)))
            theirs = _along(other, other_legs, run_ease(clamp01((t - other_from) / other_time)))
            dx, dz = mine[0] - theirs[0], mine[2] - theirs[2]
            if abs(dx) < room and abs(dz) < room:  # (else never nearer than RunRoom: the same answer)
                gap = math.hypot(dx, dz)
                if gap < room and gap < worst:
                    worst, spot = gap, theirs
            k += 1
    return spot, worst


def approach_room(take_off, outward, spots, props=None):
    """CutsceneTimeline's approachRoom: how far out from the take-off point a
    run comes in square to the door: ApproachRun, or less, down to
    ApproachMin, where a teammate still waiting stands within PassClear of
    that, so the run can bend round them to it, or a prop on the way
    ((cf, rect) each) comes within ObstacleClear of it, so the run comes in
    clear of it."""
    length = CUT["ApproachRun"]
    c = CUT["PassClear"]
    for spot in spots:
        rx, rz = spot[0] - take_off[0], spot[2] - take_off[2]
        along = rx * outward[0] + rz * outward[2]
        side = abs(rx * outward[2] - rz * outward[0])
        if side < c and along > 0:
            length = min(length, along - math.sqrt(c * c - side * side))
    for cf, rect in props or ():
        # Where the approach, out from the take-off point, comes into its clear.
        corners, normals = keep_shape((cf, rect, CUT["ObstacleClear"], True))
        lo, hi = 0.0, 1.0
        for v, (nx, nz) in zip(corners, normals):
            num = nx * (v[0] - take_off[0]) + nz * (v[2] - take_off[2])
            den = (nx * outward[0] + nz * outward[2]) * CUT["ApproachRun"]
            if abs(den) < 1e-12:
                if num <= 0:
                    lo = 1.0
            elif den < 0:
                lo = max(lo, num / den)
            else:
                hi = min(hi, num / den)
        if hi - lo > 1e-9:
            length = min(length, lo * CUT["ApproachRun"])
    return max(length, CUT["ApproachMin"])


def way_worth(path, marks, shapes):
    """CutsceneTimeline's wayWorth: a whole way weighed as corners_round
    weighs a leg's: its legs cutting into a keep-out, how far short of its
    clearance it passes the mark it misses most (no nearer than its start or
    end, by START_SLACK), all told, and its length."""
    cuts = sum(1 for i in range(len(path) - 1) if cuts_any(shapes, path[i], path[i + 1]))
    a, b = path[0], path[-1]
    misses = [max(min(clear, math.hypot(spot[0] - a[0], spot[2] - a[2]) - START_SLACK,
                      math.hypot(spot[0] - b[0], spot[2] - b[2]) - START_SLACK) - flat_gap(path, spot), 0.0)
              for spot, clear, _ in marks]
    return cuts, max(misses, default=0.0), sum(misses), path_length(path)


_BASES = {}  # route_run's ways before the runs under way (see there)


def route_run(fr, foot, frm, take_off, spots, runners=(), at_time=None, mast=None, now=None, props=None):
    """CutsceneTimeline.routeRun: the run's one way along the ground from frm
    to the take-off point: round the keep-outs (keep_outs: the airframe's
    footprint FootClear round it, the radio mast's foot MastRunClear round
    it) by their corners where they are in the way, its last ApproachRun
    studs square to the door, and bent to pass each teammate still standing
    where they were PassBend off where it would pass nearer than PassClear,
    the Boarding camera LensBend off where nearer than LensClear, and where
    it would come within RunRoom of a run already under way, that run's
    point then RunBend off; so no later bend undoes an earlier one. Of the
    ways tried round runs under way (RUN_TRIES more), the first clear of
    them that can still be run in the time left from `now` (no quicker than
    RunSprint at its quickest: the stand-in starts from the body itself,
    never from an older way), else, of those that can, the one that comes
    least near them (else the shortest). `foot` is the airframe's footprint
    (footprint_of), `mast` the radio mast's (mast_footprint), `props` the
    props found on the way ((cf, rect) each: plan_run's props_on)."""
    cf = parked(fr)
    lens = boarding_view(fr)[0]
    marks = [(spot, CUT["PassClear"], CUT["PassBend"]) for spot in spots]
    marks.append((lens, CUT["LensClear"], CUT["LensBend"]))
    # The way before the runs under way, by everything it is worked out from:
    # the previz's own shortcut (a plan made again only because the runs
    # under way changed has the same), the same answers.
    key = (tuple(map(tuple, cf.R)), tuple(cf.p), tuple(fr.get("beaconFoot") or ()), foot,
           None if mast is None else (tuple(map(tuple, mast[0].R)), tuple(mast[0].p), tuple(mast[1])),
           tuple((tuple(map(tuple, c.R)), tuple(c.p), tuple(r)) for c, r in props or ()),
           tuple(frm), tuple(take_off), tuple(tuple(q) for q in spots), tuple(lens))
    known = _BASES.get(key)
    if known is None:
        outward = flat(cf.axis([-1.0, 0.0, 0.0]))
        approach = add(take_off, mul(outward, approach_room(take_off, outward, spots, props)))
        goal = [approach[0], frm[1], approach[2]]
        outs = keep_outs(fr, foot, mast, frm, props, goal)
        base = [frm] + round_airframe(fr, outs, frm, goal, marks) + [goal, take_off]
        shapes = [keep_shape(o) for o in outs]
        bent = bend_round(outs, base, marks, 1, shapes)
        # And the way round the keep-outs alone (no squares round the marks),
        # bent the same: where that passes the marks better (way_worth), it.
        plain = [frm] + round_airframe(fr, outs, frm, goal) + [goal, take_off]
        if plain != base:
            other = bend_round(outs, plain, marks, 1, shapes)
            if way_worth(other, marks, shapes) < way_worth(bent, marks, shapes):
                base, bent = plain, other
        if len(_BASES) > 20000:
            _BASES.clear()
        known = _BASES[key] = (outs, base, shapes, bent)
    outs, base, shapes, path = known
    if at_time is None or not runners:
        return path
    room = math.inf if now is None else (at_time - now) * CUT["RunSprint"] / RUN_PEAK
    best = None
    for attempt in range(RUN_TRIES + 1):
        spot, gap = run_conflict(path, at_time, runners, now)
        length = path_length(path)
        fits = length <= room
        if spot is None and fits:
            return path
        key = (not fits, -gap, length)
        if best is None or key < best[0]:
            best = (key, path)
        if attempt == RUN_TRIES or spot is None:
            break
        marks.append((spot, CUT["RunClear"], CUT["RunBend"]))
        # Round it by the keep-outs' corners too (round_airframe's marks), not
        # only by bends: two runs timed to the door together otherwise meet on
        # the same corner of the mast or the airframe.
        frm_, goal, take = base[0], base[-2], base[-1]
        base = [frm_] + round_airframe(fr, outs, frm_, goal, marks) + [goal, take]
        path = bend_round(outs, base, marks, 1, shapes)
    return best[1]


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


def nearest_along(points, spot):
    """How near, flat across, a path passes a point, and how far along it
    (0 to 1 of its length) it is nearest."""
    best, best_at, done = math.inf, 0.0, 0.0
    total = path_length(points)
    for i in range(len(points) - 1):
        a, b = points[i], points[i + 1]
        leg = [b[0] - a[0], b[2] - a[2]]
        size2 = leg[0] ** 2 + leg[1] ** 2
        s = 0.0 if size2 < 1e-9 else clamp01(((spot[0] - a[0]) * leg[0] + (spot[2] - a[2]) * leg[1]) / size2)
        gap = math.hypot(a[0] + leg[0] * s - spot[0], a[2] + leg[1] * s - spot[2])
        if gap < best:
            best, best_at = gap, (done + math.sqrt(size2) * s) / total if total > 1e-9 else 1.0
        done += math.sqrt(size2)
    return best, best_at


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
        room = all(not boxes_meet(extra, STANDER, seat, SITTER, ROOM_GAP) for seat in seats)
        for other in places:
            if other["kind"] == "stand" and boxes_meet(extra, STANDER, other["cframe"], STANDER, ROOM_GAP):
                room = False
        if room:
            places.append({"kind": "stand", "cframe": extra, "number": None})
    return places


def boxes_meet(a, rects_a, b, rects_b, gap):
    """CutsceneTimeline's boxesMeet: whether any of rects_a (x0, x1, z0, z1 in
    a's frame) comes within gap of any of rects_b (in b's), seen from above."""
    def corners(cf, r):
        return [cf * [x, 0.0, z] for x in (r[0], r[1]) for z in (r[2], r[3])]

    def axes(cf):
        return [(cf.R[0][0], cf.R[2][0]), (cf.R[0][2], cf.R[2][2])]

    for ra in rects_a:
        pa = corners(a, ra)
        for rb in rects_b:
            pb = corners(b, rb)
            apart = False
            for ax in axes(a) + axes(b):
                n = math.hypot(ax[0], ax[1])
                ax = (ax[0] / n, ax[1] / n)
                da = [q[0] * ax[0] + q[2] * ax[1] for q in pa]
                db = [q[0] * ax[0] + q[2] * ax[1] for q in pb]
                if min(da) - max(db) >= gap or min(db) - max(da) >= gap:
                    apart = True
                    break
            if not apart:
                return True
    return False


def climb_stages(plan, seat, floor, floor_y):
    """The climb from the ground at the door, timed from 0 (CutsceneTimeline's
    climbStages): turning round and hopping back onto a door seat, or hopping
    in; from hanging off the door's floor when that is too high for one hop,
    the arms reaching up through the jump there, the hang and the start of
    the hop on (each stage's reach, toward and plane: reach_angle); a door
    sitter, facing out, raises them in front of it (REACH_FRONT)."""
    take, land = plan["hop_from"], plan["land"]
    stages = []
    clock = [0.0]

    def push(kind, seconds, **data):
        stages.append(dict(kind=kind, t0=clock[0], t1=clock[0] + seconds, **data))
        clock[0] += seconds

    ground = [take[0], floor, take[2]]
    hang = [take[0] + CUT["HangIn"], floor_y - (ROOT_HEIGHT + CUT["HangReach"]), take[2]]
    if seat is not None:
        out = plan["take_off"]
        push("turn", (CUT["TurnSeconds"] + CUT["DoorTurnOut"] / CUT["StepSpeed"]) * plan["hurry"],
             at=[out[0], floor, out[2]], to=ground, yaw0=YAW_IN, yaw1=YAW_OUT)
        start, reach = ground, None
        top = seat.p[1] + SEAT_HEIGHT
        if top - (floor + ROOT_HEIGHT) > CUT["HopMaxRise"]:
            push("hop", hop_seconds(hang[1] - floor), frm=ground, to=hang, yaw=YAW_OUT, duck=None, pose=None,
                 reach="up", toward=-1, plane=REACH_FRONT)
            push("pause", CUT["HopPause"], at=hang, yaw=YAW_OUT, reach="hold", toward=-1, plane=REACH_FRONT)
            start, reach = hang, "down"
        push("sithop", hop_seconds(top - (start[1] + ROOT_HEIGHT)), frm=start, seat=seat,
             number=plan["place"]["number"], reach=reach, toward=-1, plane=REACH_FRONT)
        return stages
    frm, duck, reach = ground, GROUND_DUCK, None
    if floor_y - floor > CUT["HopMaxRise"]:
        push("hop", hop_seconds(hang[1] - floor), frm=ground, to=hang, yaw=YAW_IN, duck=None, pose=None,
             reach="up", toward=1)
        push("pause", CUT["HopPause"], at=hang, yaw=YAW_IN, reach="hold", toward=1)
        frm, duck, reach = hang, HANG_DUCK, "down"
    push("hop", hop_seconds(land[1] - frm[1]), frm=frm, to=land, yaw=YAW_IN, duck=duck, pose=HOP_POSE, reach=reach,
         toward=1)
    return stages


def reach_angle(stage, u):
    """CutsceneTimeline.reachAngle: how far along their way up the arms are
    (degrees: up to 180, then leant over toward the hull), toward which side
    (1 forward, -1 back), and in which plane (degrees round from out at the
    sides toward the front: 0, or a door sitter's REACH_FRONT); None where
    they hang down."""
    reach = stage.get("reach")
    if reach == "up":
        path = 180 * smooth(u / REACH_UP) + CUT["ReachTilt"] * smooth((u - REACH_UP) / (1 - REACH_UP))
    elif reach == "hold":
        path = 180 + CUT["ReachTilt"]
    elif reach == "down" and u < REACH_DOWN:
        path = (180 + CUT["ReachTilt"]) * (1 - smooth(u / REACH_DOWN))
    else:
        return None, 1, 0.0
    return path, stage.get("toward") or 1, stage.get("plane") or 0.0


def rise_time(stages, rise):
    """CutsceneTimeline's riseTime: how long into a climb its feet first
    stand `rise` over where they left the ground (its whole time, if never)."""
    base = stages[0].get("frm", stages[0].get("at"))[1]
    for stage in stages:
        if stage["kind"] not in ("hop", "sithop"):
            continue
        frm = stage["frm"]
        top = stage["to"][1] if stage["kind"] == "hop" else stage["seat"].p[1] + SEAT_HEIGHT - ROOT_HEIGHT
        if top - base >= rise:
            lo, hi = 0.0, 1.0
            for _ in range(20):
                mid = (lo + hi) / 2
                if frm[1] + (top - frm[1]) * smooth(mid / UP_LEADS) - base >= rise:
                    hi = mid
                else:
                    lo = mid
            return stage["t0"] + (stage["t1"] - stage["t0"]) * hi
    return stages[-1]["t1"]


def clear_time(stages):
    """CutsceneTimeline's clearTime: when a climb has left its take-off point
    clear for the next one in by its way: CLIMB_CLEAR through a single hop,
    or as the second of two starts, and not before its root stays CLEAR_ROOM
    from where it stood there (climb_root, CLEAR_SAMPLES times a stage)."""
    key = tuple((s["kind"], tuple(s.get("frm") or s.get("at")), tuple(s.get("to") or ()), s.get("yaw"),
                 s.get("duck"), s.get("pose"), id(s.get("seat")), s.get("number")) for s in stages)
    if key not in _CLEAR:
        _CLEAR[key] = _clear_marks(stages)
    (bi, bu), (li, lu) = _CLEAR[key]
    base = stages[bi]["t0"] + (stages[bi]["t1"] - stages[bi]["t0"]) * bu
    last = stages[li]["t0"] + (stages[li]["t1"] - stages[li]["t0"]) * lu
    return max(base, last)


_CLEAR = {}  # clear_time's two moments, by the climb's ways (where it goes does not hang on its times)


def _clear_marks(stages):
    """clear_time's two moments as (stage, u of the way through it): the
    hop's share, and the last sample within CLEAR_ROOM of the start."""
    hops = [i for i, s in enumerate(stages) if s["kind"] in ("hop", "sithop")]
    base = (hops[-1], 0.0) if len(hops) > 1 else (hops[0], CLIMB_CLEAR)
    start = stages[0].get("frm", stages[0].get("at"))
    start = [start[0], start[1] + ROOT_HEIGHT, start[2]]
    last = (0, 0.0)
    for i, stage in enumerate(stages):
        for k in range(CLEAR_SAMPLES + 1):
            u = k / CLEAR_SAMPLES
            root, _ = climb_root(stage, u, ROOT_HEIGHT, SEAT_HEIGHT)
            if length(sub(root.p, start)) < CLEAR_ROOM:
                last = (i, u)
    return base, last


def out_time(stages, room):
    """CutsceneTimeline's outTime: when a climb is out of the door's way for
    the next one there: the last moment its root is nearer than `room`, flat
    across, to where it leaves the ground (climb_root, CLEAR_SAMPLES times a
    stage); 0 if never."""
    key = tuple((s["kind"], tuple(s.get("frm") or s.get("at")), tuple(s.get("to") or ()), s.get("yaw"),
                 s.get("duck"), s.get("pose"), id(s.get("seat")), s.get("number")) for s in stages)
    marks = _OUT.get(key)
    if marks is None:
        base = next(s for s in stages if s["kind"] in ("hop", "sithop"))["frm"]
        marks = []
        for i, stage in enumerate(stages):
            for k in range(CLEAR_SAMPLES + 1):
                u = k / CLEAR_SAMPLES
                root, _ = climb_root(stage, u, ROOT_HEIGHT, SEAT_HEIGHT)
                dx, dz = root.p[0] - base[0], root.p[2] - base[2]
                marks.append((i, u, math.sqrt(dx * dx + dz * dz)))
        _OUT[key] = marks
    last = 0.0
    for i, u, gap in marks:
        if gap < room:
            last = stages[i]["t0"] + (stages[i]["t1"] - stages[i]["t0"]) * u
    return last


_OUT = {}  # out_time's samples, by the climb's ways (as _CLEAR)


def boarding_plan(spec):
    """CutsceneTimeline.boardingPlan: where each of `count` boarders goes, the
    way there and when, relative to the helicopter's pivot. Inside first,
    the door's two seats last; each reaches the door on time, or a little
    later if the cabin is not yet clear for it, rather than waiting inside;
    everybody earlier, and at the last quicker on their feet, where the last
    would not otherwise be sat SitMargin before the dust-off. At a door high
    enough to hang from, one at the door at a time (board_times' `room`):
    the first of HANG_ROOMS that leaves everybody sat in time, at the least
    hurry that does, else not (the climbs overlapping, each door sitter
    waiting only for whoever climbs beside it)."""
    hurries = [1.0]
    for _ in range(HURRY_STEPS):
        hurries.append(max(HURRY_MIN, hurries[-1] - (1 - HURRY_MIN) / HURRY_STEPS))
    last = len(hurries) - 1
    layouts = {0: board_layout(spec, hurries[0])}

    def times(k, room):
        # (Laid out once a hurry: board_times sets only the times.)
        if k not in layouts:
            layouts[k] = board_layout(spec, hurries[k])
        plans = board_times(layouts[k], hurries[k], room)
        return plans, max([p["sit_end"] for p in plans] or [0.0]) <= SHOT["DustOff"][0] - CUT["SitMargin"]

    hang = any(stage["kind"] == "pause" for p in layouts[0] for stage in p["climb"])
    for room in (HANG_ROOMS if hang else ()) + (None,):
        plans, fits = times(0, room)
        # (A room not in time even at the quickest is passed over.)
        if not fits and (room is None or times(last, room)[1]):
            for k in range(1, last + 1):
                plans, fits = times(k, room)
                if fits:
                    break
        if fits or room is None:
            break
    for p in plans:
        p["room"] = room  # (for the harnesses: the room it was planned with, None for not one at a time)
        for stage in p["climb"]:
            stage["t0"] += p["at"]
            stage["t1"] += p["at"]
    return plans


def board_layout(spec, hurry):
    """Where each boarder goes and the way there, timed from 0 (no times yet)."""
    door_rest, seats = spec["door_rest"], spec["seats"]
    floor, count = spec["floor"], spec["count"]
    floor_y = door_rest[1] + 0.1
    land_x = door_rest[0] + CUT["HopLandIn"]
    door_count = min(count, 2, len(seats))
    inside_count = count - door_count
    places = fill_places(spec, [land_x, floor_y, door_rest[2]], inside_count)
    plans = []
    step_speed = CUT["StepSpeed"] / hurry
    for index in range(1, count + 1):
        seat = None
        lane = None
        if index > inside_count:
            if door_count == 2:
                first = 0 if inside_count % 2 == 0 else 1
                if spec.get("door_first") is not None:
                    first = spec["door_first"] - 1
                number = (first + index - inside_count - 1) % 2 + 1
            else:
                number = min(2, len(seats))
            seat = seats[number - 1]
            place = {"kind": "door", "cframe": seat, "number": number}
            lane = seat.p[2]
        else:
            place = places[index - 1] if index <= len(places) else None
        plan = {"index": index, "nominal": board_at(index, count), "place": place, "hurry": hurry}
        if place is not None and place["kind"] != "door":
            target = place["cframe"]
            spot = (target * at(0, 0, -CUT["StandOff"])).p if place["kind"] == "seat" else target.p
            stand = [spot[0], floor_y, spot[2]]
            look = [-target.R[0][2], 0.0, -target.R[2][2]]
            if place["kind"] == "seat":
                if spec.get("cabin") is not None:
                    cabin, size = spec["cabin"].p, spec["cabin_size"]
                    stand[0] = min(cabin[0] + size[0] / 2 - CUT["TurnRoom"], stand[0])
                    stand[0] = max(cabin[0] - size[0] / 2 + CUT["SideRoom"], stand[0])
                    stand[2] = max(cabin[2] - size[2] / 2 + CUT["FrontRoom"], stand[2])
                earlier = [q["place"]["cframe"] for q in plans if q["place"] is not None and q["place"]["kind"] == "seat"]
                stand = clear_of_knees(stand, earlier, target)
                stand = [stand[0], floor_y, stand[2]]
                lane = door_rest[2] + (-CUT["DoorLaneIn"] if stand[2] < door_rest[2] else CUT["DoorLaneIn"])
                route = [[land_x, floor_y, lane]]
                if abs(look[2]) > abs(look[0]):
                    route.append([stand[0], floor_y, lane])
                route.append(stand)
            else:
                # A standing place: walked straight in along its own way in,
                # facing the way it stands, so there is no turn.
                lane = stand[2]
                route = [[land_x, floor_y, lane], stand]
            plan.update(route=route, stand=stand, settle_yaw=yaw_of(look),
                        walk=max(path_length(route) / step_speed, 0.15),
                        turn=CUT["TurnSeconds"] * hurry if place["kind"] == "seat" else 0.0,
                        sit=CUT["SitSeconds"] * hurry if place["kind"] == "seat" else 0.0)
        if lane is None:
            lane = door_rest[2] + (-CUT["DoorLane"] if index % 2 == 1 else CUT["DoorLane"])
        # The way in outside: DoorLane either side of the door's middle, or a
        # door seat's own line; inside, where the hop lands, DoorLaneIn.
        out_lane = lane
        if seat is None:
            out_lane = door_rest[2] + (CUT["DoorLane"] if lane > door_rest[2] else -CUT["DoorLane"])
        plan["lane"] = out_lane
        plan["hop_from"] = [door_rest[0] - CUT["HopTakeOff"], floor, out_lane]
        # Where the run ends: a door sitter's further out, where it turns round.
        plan["take_off"] = [door_rest[0] - CUT["HopTakeOff"] - (CUT["DoorTurnOut"] if seat is not None else 0.0), floor,
                            out_lane]
        plan["land"] = [land_x, floor_y, lane]
        plan["climb"] = climb_stages(plan, seat, floor, floor_y)
        plan["climb_time"] = plan["climb"][-1]["t1"]
        plan["clear"] = clear_time(plan["climb"])
        # When the climb takes it in past the hull at the door, and when it
        # has risen LEAVE_RISE off the ground there.
        last = plan["climb"][-1]
        plan["enter"] = last["t0"] + (last["t1"] - last["t0"]) * ENTER_AT
        plan["leave"] = rise_time(plan["climb"], LEAVE_RISE)
        plans.append(plan)
    return plans


def board_times(plans, hurry, room=None):
    """When each of the laid-out boarders reaches the door, and from that the
    rest of their times (see boarding_plan), relative to each one's own
    (boarding_plan sets the climbs' stages by them); at a door high enough
    to hang from with a `room`, each climb (a door sitter's turn on the
    ground included) once every earlier one is that far in (out_time), and
    a door sitter once the other is up off the ground (DOOR_CLEAR)."""
    inside = [p for p in plans if p["place"] is not None and p["place"]["kind"] != "door"]
    seats_in = [p for p in inside if p["place"]["kind"] == "seat"]
    # A high door: everybody there earlier by what its longer climb takes,
    # and by what the queue in each way in grows by.
    lead = 0.0
    if inside:
        rest = [p for p in plans if p["place"] is None or p["place"]["kind"] != "door"]
        longest = max(p["climb_time"] for p in rest)
        widest = max(p["clear"] for p in rest)
        lead = (max(0.0, longest - CUT["HopSeconds"])
                + max(0.0, widest - CUT["HopSeconds"] * CLIMB_CLEAR) * (math.ceil(len(inside) / 2) - 1))
    first = SHOT["Boarding"][0] + 0.1
    shift = 0.0
    # A door one hop up (nobody hangs from it): the door sitters keep clear of
    # everybody at the door, not only of whoever climbs beside them.
    one_hop = not any(stage["kind"] == "pause" for p in plans for stage in p["climb"])
    # A door high enough to hang from, with a room: one at the door at a
    # time, each out of the door's way once that far in (out_time).
    outs = {p["index"]: out_time(p["climb"], room) for p in plans} if room is not None and not one_hop else None
    for attempt in range(2):
        for p in plans:
            t = max(p["nominal"] - lead - shift, first)
            if p in inside:
                for q in inside[:inside.index(p)]:
                    if abs(q["lane"] - p["lane"]) < 0.5:
                        t = max(t, q["at"] + q["clear"] + BOARD_GAP)
                    if abs(t - q["at"]) < CUT["HopStagger"]:
                        t = q["at"] + CUT["HopStagger"]
                    # In through the door once q has walked ENTER_CLEAR on (or
                    # all the way, if less), and once q is sat if it turns
                    # within ENTRY_REACH of where p lands.
                    walked = max(path_length(q["route"]), 1e-6)
                    t = max(t, q["climb_end"] + q["walk"] * min(1.0, ENTER_CLEAR / walked) - p["enter"])
                    if q in seats_in and math.hypot(p["land"][0] - q["stand"][0], p["land"][2] - q["stand"][2]) < ENTRY_REACH:
                        t = max(t, q["sit_end"] - p["enter"])
                    if q in seats_in:
                        gap, f = nearest_along(p["route"], q["stand"])
                        if gap < PASS_NEAR:
                            # Walking past where q turns: once q is sat.
                            t = max(t, q["sit_end"] - p["climb_time"] - p["walk"] * f)
                    if p in seats_in:
                        gap, f = nearest_along(q["route"], p["stand"])
                        if gap < PASS_NEAR:
                            # Turning where q walks past: once q has passed.
                            t = max(t, q["climb_end"] + q["walk"] * f + PASS_GAP - p["climb_time"] - p["walk"])
                    if outs is not None:
                        # One at a high door at a time: once q is out of its way.
                        t = max(t, q["at"] + outs[q["index"]])
            elif p["place"] is not None and p["place"]["kind"] == "door":
                seat_at = p["place"]["cframe"].p
                for q in plans:
                    # Once the other door sitter is up off the ground: their arms
                    # would cross, turning side by side.
                    if ((one_hop or outs is not None) and q["index"] < p["index"] and q["place"] is not None
                            and q["place"]["kind"] == "door"):
                        t = max(t, q["at"] + q["leave"] + DOOR_CLEAR)
                for q in inside:
                    # At the door once q is up off the ground there (at a door one
                    # hop up, whichever way in q takes: a turn there reaches across
                    # both), and sat once q has walked in off the door, and has sat
                    # if it turns within reach.
                    if abs(q["lane"] - p["lane"]) < DOOR_NEAR:
                        t = max(t, q["at"] + q["leave"] + DOOR_LEAD)
                    if one_hop:
                        t = max(t, q["at"] + q["leave"] + DOOR_CLEAR)
                    elif outs is not None:
                        t = max(t, q["at"] + outs[q["index"]])
                    t = max(t, q["climb_end"] + q["walk"] + DOOR_SIT_GAP - p["climb_time"])
                    if math.hypot(q["stand"][0] - seat_at[0], q["stand"][2] - seat_at[2]) < DOOR_REACH:
                        t = max(t, q["sit_end"] - p["climb_time"])
            p["at"] = t
            p["climb_end"] = t + p["climb_time"]
            p["sit_end"] = p["climb_end"]
            if p.get("route") is not None:
                p["walk_end"] = p["climb_end"] + p["walk"]
                p["turn_end"] = p["walk_end"] + p["turn"]
                p["sit_end"] = p["turn_end"] + p["sit"]
        late = max([p["sit_end"] for p in plans] or [0.0]) - (SHOT["DustOff"][0] - CUT["SitMargin"])
        early = min([p["at"] for p in plans] or [first]) - first
        if attempt == 1 or late <= 0 or early <= 1e-9:
            break
        # Everybody earlier, as far as the helicopter having landed allows.
        shift = min(late, early)
    return plans


def climb_root(stage, u, height, seat_height):
    """CutsceneTimeline.climbRoot: the root (in the helicopter's frame) and
    the pose u of the way through a stage of a climb: "jump" for a hop (the
    arms down), "reach" while the arms are up (reach_angle)."""
    kind = stage["kind"]
    reaching = reach_angle(stage, u)[0] is not None
    if kind == "hop":
        frm, to = stage["frm"], stage["to"]
        duck_from, duck_over = stage["duck"] or (1.0, 1.0)
        up, inward, arc, duck = hop(u, duck_from, duck_over)
        # Across to the way in inside as it rises, before it moves in.
        feet = [frm[0] + (to[0] - frm[0]) * inward, frm[1] + (to[1] - frm[1]) * up + arc,
                frm[2] + (to[2] - frm[2]) * smooth(u / ACROSS_LEADS)]
        lean = CUT["HopDuck"] * duck if stage["duck"] else 0.0
        pose = "reach" if reaching else "walk" if stage["pose"] is not None and u >= stage["pose"] else "jump"
        return lean_root(feet, stage["yaw"], lean, height), pose
    if kind == "pause":
        return _yaw(add(stage["at"], [0, height, 0]), stage["yaw"]), "reach"
    if kind == "turn":
        spot = lerp(stage["at"], stage["to"], smooth((u - TURN_STEP) / (1 - TURN_STEP)))
        return _yaw(add(spot, [0, height, 0]), turn_yaw(stage["yaw0"], stage["yaw1"], smooth(u))), "walk"
    # sithop: back up onto a seat
    seated = seated_root(stage["seat"], stage["number"], seat_height)
    start = add(stage["frm"], [0, height, 0])
    up, inward, _, _ = hop(u, 1.0, 1.0)
    position = [start[0] + (seated.p[0] - start[0]) * inward,
                start[1] + (seated.p[1] - start[1]) * up + SIT_ARC * math.sin(math.pi * inward),
                start[2] + (seated.p[2] - start[2]) * inward]
    return CF(seated.R, position), ("reach" if reaching else "jump" if u < SIT_POSE else "sit")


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
        return seated_root(place["cframe"], place["number"], seat_height), "sit", 0.0
    route = plan["route"]
    if t < plan["walk_end"]:
        u = clamp01((t - plan["climb_end"]) / (plan["walk_end"] - plan["climb_end"]))
        spot, _ = along_path(route, u)
        return _yaw(add(spot, [0, height, 0]), walk_yaw(route, u, YAW_IN)), "walk", 0.0
    stand = add(plan["stand"], [0, height, 0])
    if t < plan["turn_end"]:
        u = smooth((t - plan["walk_end"]) / plan["turn"])
        return _yaw(stand, turn_yaw(walk_yaw(route, 1.0, YAW_IN), plan["settle_yaw"], u)), "turn", 0.0
    if place["kind"] == "stand":
        # Where the turn ended: the place, or the nearest point to it clear of
        # an earlier sitter's shins (clear_of_knees).
        return _yaw(stand, plan["settle_yaw"]), "stand", 0.0
    seated = seated_root(place["cframe"], place["number"], seat_height)
    if t < plan["sit_end"]:
        u = clamp01((t - plan["turn_end"]) / plan["sit"])
        return CF(seated.R, sit_back(stand, seated.p, plan["settle_yaw"], u)), "sit", 0.0
    return seated, "sit", 0.0


def reach_at(plan, t):
    """CutsceneTimeline.reachAt: a boarder's arms at t, as reach_angle has
    them (0, down, outside a high door's climb), toward which side and in
    which plane."""
    for stage in plan["climb"]:
        if t < stage["t1"]:
            u = clamp01((t - stage["t0"]) / (stage["t1"] - stage["t0"])) if stage["t1"] > stage["t0"] else 1.0
            path, toward, plane = reach_angle(stage, u)
            return path or 0.0, toward, plane
    return 0.0, 1, 0.0


# ── the stand-ins, ported from CutsceneController ───────────────────────────


def extra_places(door_rest, cabin_cf, cabin_size):
    """CutsceneController's extraPlaces: two standing places in the aisle, one
    behind the other on the two ways in, facing in (the way they walk)."""
    if cabin_cf is None:
        return []
    floor_y = door_rest[1] + 0.1
    places = []
    for inward, side in STANDING:
        places.append(at(door_rest[0] + CUT["HopLandIn"] + inward, floor_y, door_rest[2] + side * CUT["DoorLaneIn"])
                      * ang(0, -90, 0))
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
RUN_KEY = 0.01  # CutsceneController's RUN_KEY: studs the ins of a run's plan are told apart to
RUN_AHEAD = 0.1  # CutsceneController's RUN_AHEAD: from this long before the soonest it could start


def waiting_spots(plans, plan, t):
    """CutsceneController's waitingSpots: where everybody but `plan` whose
    run has not started by t stands (their real body, waiting)."""
    return [other["live"](t) for other in plans if other is not plan and other["run_from"] > t]


def running(plans, plan, t):
    """CutsceneController's runsUnderWay: the runs under way at t, (path,
    run_from, run_time, whose) each."""
    return [(o["path"], o["run_from"], o["run_time"], o["index"]) for o in plans
            if o is not plan and o["run_from"] <= t < o["at"] and "run_time" in o]


PROP_BLOCK = (1.5, 1.0)  # CutsceneController's planRun (sweep): its Blockcast this tall and this deep, ObstacleWidth across
PROP_BACK = 1.0  # and from this far short of each leg's start (it sees nothing it starts in)
PROP_PASSES = 3  # and the way swept this many times a frame, found again round what each sweep but the last met
PROP_CASTS = 3  # and each leg's cast at each height made again past what it met, this many times at most


def _sweep_entry(a, ux, uz, size, cf, rect, ray=False):
    """How far along a leg from a (heading (ux, uz), `size` long) a block
    ObstacleWidth across and PROP_BLOCK[1] deep, square to it (or, `ray`, a
    point: the ray along its middle), first meets a box (cf, rect) seen from
    above; None where it never does, or where it is in the box as it starts
    (neither a Blockcast nor a ray sees what it starts in). The separating
    axes, the block's two and the box's two."""
    hw, hd = (0.0, 0.0) if ray else (CUT["ObstacleWidth"] / 2, PROP_BLOCK[1] / 2)
    ex, ez = cf.axis([1.0, 0.0, 0.0]), cf.axis([0.0, 0.0, 1.0])
    hx, hz = (rect[1] - rect[0]) / 2, (rect[3] - rect[2]) / 2
    middle = cf * [(rect[0] + rect[1]) / 2, 0.0, (rect[2] + rect[3]) / 2]
    rx, rz = a[0] - middle[0], a[2] - middle[2]
    lo, hi = -math.inf, math.inf
    for kx, kz in ((ux, uz), (-uz, ux), (ex[0], ex[2]), (ez[0], ez[2])):
        reach = (hd * abs(ux * kx + uz * kz) + hw * abs(-uz * kx + ux * kz)
                 + hx * abs(ex[0] * kx + ex[2] * kz) + hz * abs(ez[0] * kx + ez[2] * kz))
        off, rate = rx * kx + rz * kz, ux * kx + uz * kz
        if abs(rate) < 1e-12:
            if abs(off) > reach:
                return None
            continue
        s0, s1 = (-reach - off) / rate, (reach - off) / rate
        lo, hi = max(lo, min(s0, s1)), min(hi, max(s0, s1))
    if lo > hi or hi < 0 or lo > size or lo <= 0:
        return None
    return lo


def props_on(path, props, known, ground):
    """CutsceneController's planRun's sweep: the props (the frame's
    "obstacles", (cf, rect, height) each, a box standing on the ground at
    cf's height) that each leg of `path` but the last would run into and
    could not step onto, not yet among `known`: as its Blockcasts, the first
    box a block (_sweep_entry) meets along the leg at ObstacleKnee and at
    ObstacleChest over `ground`, PROP_BLOCK[0] tall, and then as its rays the
    first a ray along the block's middle meets at that height (it sees what
    the block starts in: a prop right beside where the run starts), counting
    where its top stands more than ObstacleStep over the floor short of it
    (here the ground: the previz has no stairs or slopes). The casts look
    past what is known already and past a step (PROP_CASTS casts at most
    each way, block and ray each); one wider than ObstacleSpan (the ground,
    a building) ends the look."""
    found = []
    past = list(known)
    for i in range(len(path) - 2):
        a, b = path[i], path[i + 1]
        lx, lz = b[0] - a[0], b[2] - a[2]
        size = math.hypot(lx, lz)
        if size <= 0.05:
            continue
        ux, uz = lx / size, lz / size
        back = [a[0] - ux * PROP_BACK, a[1], a[2] - uz * PROP_BACK]
        for height in (CUT["ObstacleKnee"], CUT["ObstacleChest"]):
            low, high = ground + height - PROP_BLOCK[0] / 2, ground + height + PROP_BLOCK[0] / 2
            for ray in (False, True):
                for _ in range(PROP_CASTS):
                    hit, first = None, math.inf
                    for box in props:
                        cf, rect, tall = box
                        if ray:
                            if not cf.p[1] < ground + height < cf.p[1] + tall:
                                continue
                        elif cf.p[1] + tall <= low or cf.p[1] >= high:
                            continue
                        if any(box is k for k in past):
                            continue
                        s = _sweep_entry(back, ux, uz, size + PROP_BACK, cf, rect, ray)
                        if s is not None and s < first:
                            hit, first = box, s
                    if hit is None or max(hit[1][1] - hit[1][0], hit[1][3] - hit[1][2]) > CUT["ObstacleSpan"]:
                        break
                    past.append(hit)
                    if hit[0].p[1] + hit[2] - ground > CUT["ObstacleStep"]:
                        found.append(hit)
                        break
    return found


def plan_run(plan, fr, cf, foot, t, spots, runners=(), cache=None, mast=None):
    """CutsceneController's planRun at t: from where the boarder is now, no
    further than RunFromMax from the take-off point, the one way there
    (route_run: round the airframe and the radio mast's foot, the teammates
    still standing where they were, the Boarding lens and the runs under
    way, in the time left from t), and when the run has to start to get
    there at `at`. And round the props on the way (the frame's "obstacles"):
    each way swept (props_on), what it meets kept out of (plan["blockers"],
    ObstacleMax at most, kept for the run's later plans) and the way found
    again, twice at most a frame; what the last sweep meets is gone round
    the next frame (the plan is left unsettled)."""
    take = cf * plan["take_off"]
    take = [take[0], door_ground(fr)[1], take[2]]
    frm = clamp_start(plan["live"](t), take)
    blockers = plan.setdefault("blockers", [])
    # Swept for props only from the soonest the run could start on.
    sweeping = t >= plan["at"] - CUT["RunLongest"] - RUN_AHEAD
    # The same ins (to RUN_KEY of a stud) give the same way, so it is worked
    # out again only when they change from the last.
    key = (tuple(math.floor(x / RUN_KEY + 0.5) for x in frm),
           tuple(tuple(math.floor(x / RUN_KEY + 0.5) for x in s) for s in spots), tuple(r[3] for r in runners),
           sweeping)
    if plan.get("run_key") != key + (len(blockers),):
        def route():
            return route_run(fr, foot, frm, take, spots, [r[:3] for r in runners], plan["at"], mast, t,
                             [box[:2] for box in blockers])

        path = route()
        settled = True
        props = fr.get("obstacles")
        if props and sweeping:
            for passes in range(PROP_PASSES):
                added = False
                for box in props_on(path, props, blockers, frm[1]):
                    if len(blockers) < CUT["ObstacleMax"]:
                        blockers.append(box)
                        added = True
                if not added:
                    break
                if passes == PROP_PASSES - 1:
                    settled = False  # met, not yet gone round: the next frame's plan does
                    break
                path = route()
        plan["run_key"] = key + (len(blockers),) if settled else None
        plan["run_from"] = run_plan(path_length(path), plan["at"])[0]
        plan["path"], plan["from"] = path, frm
        plan["planned_live"] = plan["live"](t)  # where the body stood for it (the Heartbeat's watch)


def board_order(spec, cf, spots):
    """CutsceneTimeline.boardOrder: who boards at which place, you last (the
    last of `spots`, where each stands). The places inside on the door's
    forward side go to those standing furthest forward (in the helicopter's
    frame, cf), those aft to those furthest aft, nearest the door first on
    each side; whoever is left sits in the door with you, on the side of you
    they stand. So the runs in cross as little as they can. Sets
    spec["door_first"] (the seat number of the first of the door's two) and
    returns, for each place in turn, the index into spots of who takes it."""
    count = len(spots)
    if count < 2:
        return list(range(count))
    inv = inverse(cf)
    door = spec["door_rest"]
    local = [_point(inv, spot) for spot in spots]
    door_count = min(count, 2, len(spec["seats"]))
    inside = count - door_count
    # The places inside the others take: with no seat in the door, the last is yours.
    others = min(inside, count - 1)
    lanes = [plan["lane"] for plan in board_layout(dict(spec, door_first=None), 1.0)[:others]]
    front = [i for i in range(others) if lanes[i] < door[2]]
    aft = [i for i in range(others) if lanes[i] >= door[2]]
    by_z = sorted(range(count - 1), key=lambda k: (local[k][2], k))
    pools = (by_z[:len(front)], by_z[len(by_z) - len(aft):] if aft else [])
    order = [None] * (count - 1)
    used = set()
    for group, pool in zip((front, aft), pools):
        ranked = sorted(pool, key=lambda k: (math.hypot(local[k][0] - door[0], local[k][2] - door[2]), k))
        for i, k in zip(group, ranked):
            order[i] = k
            used.add(k)
    left = [k for k in range(count - 1) if k not in used]
    for i in range(count - 1):
        if order[i] is None:
            order[i] = left.pop(0)
    if door_count == 2:
        spec["door_first"] = 1 if local[order[count - 2]][2] <= local[count - 1][2] else 2
    return order + [count - 1]


def boarding_team(others, mine, cap):
    """CutsceneTimeline.boardingTeam: who of a team boards, others (in order)
    and you (mine, or None) last, no more than cap; those the cap leaves out
    are always others, never you. (team, left)."""
    room = max(cap - (1 if mine is not None else 0), 0)
    team, left = list(others[:room]), list(others[room:])
    if mine is not None:
        team.append(mine)
    return team, left


def board_frames(door_rest, example, wide=False):
    """The boarding's own frames: (label, frame, starts, check_bodies' step or
    None) each. By default the doors BOARD_HOVERS and DoorRiseMax up, every
    team size (in full 3D: BODY_TEAMS); the example frame with a teammate
    moving (in full 3D), one past the Boarding camera and one where it
    stands; BOARD_LAYOUTS; RUN_FRAMES; PROP_FRAMES (in full 3D, for the held
    gun against the props); PAST_FRAMES; and BOARD_GUARDS. --wide adds
    WIDE_RUN_FRAMES, WIDE_PROP_FRAMES and WIDE_PAST_FRAMES to those, then
    WIDE_BOARD_HOVERS, every team in full 3D at WIDE_BODY_STEP (the guards
    among them), WIDE_SCENARIOS at WIDE_BEARINGS, and WIDE_DROPS."""
    def rise(fr):
        fr["doorFloor"] = fr["door"][1] + 0.1 - CUT["DoorRiseMax"]
        return fr

    heights = [("hover %g" % h, example_frame(door_rest, "beacon", hover=h)) for h in BOARD_HOVERS]
    heights.append(("the door %g over its ground" % CUT["DoorRiseMax"],
                    rise(example_frame(door_rest, "beacon", hover=6.0))))
    for label, fr in heights:
        for count in BOARD_TEAMS:
            step = WIDE_BODY_STEP if wide else BODY_STEP if count in BODY_TEAMS else None
            yield "%s, %d boarding" % (label, count), fr, board_starts(fr, count), step
    count = len(BOARD_TEAMS)
    yield "moving", example, board_starts(example, count, "moving"), BODY_STEP
    for scenario in ("lens", "in_lens"):
        yield scenario, example, board_starts(example, count, scenario), None
    for team, hover, layout in BOARD_LAYOUTS:
        fr = example_frame(door_rest, "beacon", team=team, hover=hover)
        yield "%s, team %g, hover %g" % (layout or "round you", team, hover), fr, board_starts(fr, count, layout), \
            BODY_STEP if layout == "far" else None
    for what, team, where, layout, shape, n in RUN_FRAMES + (WIDE_RUN_FRAMES if wide else ()):
        if where is not None:
            fr = example_frame(door_rest, "beacon", team, None, 0.0, EXAMPLE_MAST, stand=where[0], look=where[1])
            what = "you not moved %g studs off the mast, the team %s" % (where[0], what)
        else:
            fr = example_frame(door_rest, "standin" if shape == "standin" else "beacon", team)
            what = "the team " + what
        fr["mastShape"] = shape
        yield "%s, team %g, %d boarding" % (what, team, n), fr, board_starts(fr, n, layout), None
    for what, team, hover, rows, layout, n in PROP_FRAMES + (WIDE_PROP_FRAMES if wide else ()):
        fr = dict(example) if (team, hover) == (EXAMPLE_TEAM, 0.0) else example_frame(door_rest, "beacon", team,
                                                                                         hover=hover)
        fr["obstacles"] = prop_boxes(fr, rows)
        yield "the team with %s, team %g, %d boarding" % (what, team, n), fr, board_starts(fr, n, layout), BODY_STEP
    for team, stand, look, hover, shape, layout, n in PAST_FRAMES + (WIDE_PAST_FRAMES if wide else ()):
        fr = past_mast_frame(door_rest, team, stand, look, hover)
        if fr is not None:
            fr["mastShape"] = shape
            yield ("you not moved %g studs off the mast, landed past it, the team %s, team %g, look %g, hover %g, %d"
                   " boarding" % (stand, layout or "round you", team, look, hover, n)), fr, board_starts(fr, n, layout), \
                None
    if not wide:
        for hover, n, step in BOARD_GUARDS:
            fr = example_frame(door_rest, "beacon", hover=hover)
            yield "hover %g, %d boarding" % (hover, n), fr, board_starts(fr, n), step
        return
    for hover in WIDE_BOARD_HOVERS:
        fr = example_frame(door_rest, "beacon", hover=hover)
        for n in BOARD_TEAMS:
            yield "hover %g, %d boarding" % (hover, n), fr, board_starts(fr, n), WIDE_BODY_STEP
    for team in WIDE_BEARINGS:
        for hover in WIDE_BEARING_HOVERS:
            fr = example_frame(door_rest, "beacon", team=team, hover=hover)
            for scenario in WIDE_SCENARIOS:
                yield "team %g, hover %g, %s" % (team, hover, scenario or "round you"), fr, \
                    board_starts(fr, count, scenario), BODY_STEP
    for hover, drops in WIDE_DROPS:
        for drop in drops:
            fr = example_frame(door_rest, "beacon", hover=hover)
            # The controller's doorFloorOf: no deeper than DoorRiseMax under the cabin's floor.
            top = parked(fr).p[1] + door_rest[1] + 0.1
            fr["doorFloor"] = max(top - min(CUT["DoorRiseMax"], climb_reach()), min(top - 0.5, fr["lz"][1] - drop))
            for n in (4, count):
                yield "hover %g, the ground %g down at the door, %d boarding" % (hover, drop, n), fr, \
                    board_starts(fr, n), BODY_STEP
    for team in WIDE_BEARINGS:
        for hover in WIDE_BEARING_HOVERS:
            fr0 = example_frame(door_rest, "beacon", team=team, hover=hover)
            for seed in WIDE_PROP_SEEDS:
                fr = dict(fr0)
                starts, rows = wide_props(fr, int(team * 10 + hover * 100) + seed)
                fr["obstacles"] = prop_boxes(fr, rows)
                yield "team %g, hover %g, %d props (seed %d)" % (team, hover, len(rows), seed), fr, starts, None


def past_mast_frame(door_rest, team, stand, look, hover):
    """A frame the preview could not move you into: you `stand` studs off a
    Finale Beacon EXAMPLE_MAST tall, looking `look` degrees round from away
    from it, with every place for the landing zone off the mast's line
    hemmed in, so pickLanding lands straight past the mast (scored down by
    LandingPast, landing) and every run goes round the mast's foot; None
    where no place lies past it."""
    to_team = bearing(team)
    board = mul(to_team, 32)
    foot = add(board, [to_team[0] * stand, 0.0, to_team[2] * stand])
    forward = landing_forward(rotate_y(mul(to_team, -1), look), board, foot)
    walled, past = set(), False
    for distance in LANDING_DISTANCES:
        for step in range(12):
            ground = add(board, mul(rotate_y(forward, step * 30), distance))
            if flat_distance(ground, foot) < CUT["LandingFromMast"]:
                continue
            if past_the_mast(board, ground, foot):
                past = True
            else:
                walled.add((distance, step))
    if not past:
        return None
    fr = example_frame(door_rest, "beacon", team, None, hover, EXAMPLE_MAST, stand=stand, look=look,
                       walled=frozenset(walled))
    return fr if past_the_mast(fr["board"], fr["lz"], foot) else None


def prop_boxes(fr, rows):
    """The frame's props ("obstacles": props_on) from rows of (x, z, across,
    along, height, yaw) in the parked helicopter's frame: boxes standing on
    the team's ground, turned yaw degrees off the helicopter."""
    cf = parked(fr)
    out = []
    for x, z, across, along_, tall, yaw in rows:
        p = cf * [x, 0.0, z]
        out.append((CF(cf.R, [p[0], fr["board"][1], p[2]]) * ang(0, yaw, 0),
                    (-across / 2, across / 2, -along_ / 2, along_ / 2), tall))
    return out


def wide_props(fr, seed):
    """--wide's props, by `seed`: a team of WIDE_PROP_TEAM (you on the board
    point) scattered 24 to 42 studs out from the door, and three to five
    boxes between them and it, 1 to 8 across, 1 to 14 along, half a stud to
    8 tall (some a step a run takes), turned anyhow, none on anybody's feet
    nor within ObstacleClear of the door's square approach (DOOR_WAYS: a prop
    there is the landing zone's to keep clear). (starts, rows), as
    board_starts and prop_boxes take them."""
    import random
    rng = random.Random(seed)
    cf = parked(fr)
    you = list(fr["board"])
    spots = [_point(inverse(cf), you)]
    while len(spots) < WIDE_PROP_TEAM:
        spot = [rng.uniform(-42.0, -24.0), 0.0, rng.uniform(-14.0, 14.0)]
        if all(math.hypot(spot[0] - s[0], spot[2] - s[2]) >= 2.2 for s in spots):
            spots.append(spot)
    rows = []
    want = rng.randint(3, 5)
    while len(rows) < want:
        row = (rng.uniform(-28.0, -11.0), rng.uniform(-13.0, 13.0), rng.uniform(1.0, 8.0), rng.uniform(1.0, 14.0),
               rng.choice((0.5, 1.5, 3.0, 5.0, 8.0)), rng.uniform(0.0, 180.0))
        box = prop_boxes(fr, [row])[0]
        inv = inverse(box[0])
        if all(foot_gap(box[1], _point(inv, cf * s)) >= 0.6 for s in spots) and all(
                foot_gap(box[1], _point(inv, cf * [x, 0.0, z])) >= CUT["ObstacleClear"] for x, z in DOOR_WAYS):
            rows.append(row)
    starts = [[p[0], you[1], p[2]] for p in (cf * s for s in spots[1:])]
    return starts + [you], rows


def check_team():
    """Problems with who boards past PassengerCap: you always board, and the
    team is as big as the cap allows."""
    problems = []
    cap = int(CUT["PassengerCap"])
    for count in range(1, cap + 4):
        for mine in (None, "you"):
            others = ["other %d" % k for k in range(count - (1 if mine else 0))]
            team, left = boarding_team(others, mine, cap)
            if mine is not None and (not team or team[-1] != mine):
                problems.append("a team of %d past the cap of %d leaves you out" % (count, cap))
            if len(team) != min(count, cap) or len(team) + len(left) != count:
                problems.append("a team of %d boards %d (the cap is %d)" % (count, len(team), cap))
    return problems


def check_order(fr, heli_kit):
    """Problems with who takes which place (board_order): each of the team
    takes one, you the last, however many seats the helicopter has marked;
    with none (and no Cabin, so no standing places either) nobody has a place
    inside, and still each boards once."""
    problems = []
    rows = {r["name"]: r for r in heli_kit.parts}
    door_rest = rows["Door"]["cf"].p
    seats = []
    for number in range(1, int(CUT["PassengerCap"]) + 1):
        row = rows.get("Seat %d" % number)
        if not row:
            break
        seats.append(row["cf"] * at(0, row["size"][1] / 2, 0))
    cabin, cf = rows.get("Cabin"), parked(fr)
    for marked in range(len(seats) + 1):
        cabin_cf, cabin_size = (cabin["cf"], cabin["size"]) if cabin and marked else (None, None)
        for count in BOARD_TEAMS:
            spec = {"door_rest": door_rest, "seats": seats[:marked],
                    "extras": extra_places(door_rest, cabin_cf, cabin_size), "cabin": cabin_cf,
                    "cabin_size": cabin_size, "floor": door_ground(fr)[1] - cf.p[1], "count": count}
            try:
                order = board_order(spec, cf, board_starts(fr, count))
            except Exception as error:  # an index past the team's
                order = "an error (%r)" % error
            if not isinstance(order, list) or sorted(order) != list(range(count)) or order[-1] != count - 1:
                problems.append("with %d seats marked, a team of %d is given its places as %s, not each once and"
                                " you last" % (marked, count, order))
    return problems


# CutsceneController's planBoarding (its mastFootprint): the parts of the radio mast
# a running body meets, between MAST_BAND[0] and MAST_BAND[1] over the ground
# at its foot and within MAST_BAND[2] of its axis either way, or MAST_BAND[3]
# for a part that stands on the ground (every part the previz models does).
MAST_BAND = (1.5, 6.0, 8.0, 16.0)
# The masts the previz models, by the frame's "mastShape": "lattice", a typical
# lattice tower, four legs a stud thick, their middles MAST_LEGS either way of
# its axis, turned MAST_TURN degrees off the compass; "wide", a wide one, its
# legs MAST_WIDE either way (beyond MAST_BAND[2]); "standin",
# buildStandInMast's, the mast 1.4 across and its hut, 6 by 5, 4 studs toward
# the landing zone, square to the compass (a stand-in layout's frame has it
# unless told otherwise); None, a Finale Beacon's frame unless told otherwise,
# a mast whose parts are not known (keep_outs' radius).
MAST_LEGS = 2.0
MAST_WIDE = 11.0
MAST_TURN = 30.0


def mast_footprint(fr, reach=None):
    """CutsceneController's planBoarding (its mastFootprint), for the masts the
    previz models (MAST_LEGS, MAST_WIDE, buildStandInMast's): the radio mast's
    foot seen from above as (cf, rect), rect (x0, x1, z0, z1) in the frame cf
    at the foot turned as the mast is, its parts' boxes no further out than
    `reach` (MAST_BAND[3] by default: they all stand on the ground; math.inf
    for the parts as they are, which the checks weigh); None where its parts
    are not known."""
    foot = fr.get("beaconFoot")
    shape = fr.get("mastShape", "standin" if fr.get("layout") == "standin" else None)
    if foot is None or shape is None:
        return None
    reach = MAST_BAND[3] if reach is None else reach
    if shape == "standin":
        out = flat(sub(foot, fr["lz"]))
        hut = sub(foot, mul(out, 4))
        boxes = ((-0.7, 0.7, -0.7, 0.7),
                 (hut[0] - foot[0] - 3, hut[0] - foot[0] + 3, hut[2] - foot[2] - 2.5, hut[2] - foot[2] + 2.5))
        rect = (max(-reach, min(b[0] for b in boxes)), min(reach, max(b[1] for b in boxes)),
                max(-reach, min(b[2] for b in boxes)), min(reach, max(b[3] for b in boxes)))
        return at(foot[0], foot[1], foot[2]), rect
    half = min((MAST_WIDE if shape == "wide" else MAST_LEGS) + 0.5, reach)
    return at(foot[0], foot[1], foot[2]) * ang(0, MAST_TURN, 0), (-half, half, -half, half)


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
    foot = footprint_of(heli_kit)
    mast = mast_footprint(fr)
    spec = {
        "door_rest": door_rest, "seats": seats, "extras": extra_places(door_rest, cabin_cf, cabin_size),
        "cabin": cabin_cf, "cabin_size": cabin_size, "floor": door_ground(fr)[1] - cf.p[1], "count": len(starts),
    }
    order = board_order(spec, cf, [start(0.0) if callable(start) else start for start in starts])
    starts = [starts[k] for k in order]
    plans = boarding_plan(spec)
    for plan in plans:
        start = starts[plan["index"] - 1]
        plan["still"] = not callable(start)
        plan["live"] = start if callable(start) else (lambda t, s=start: s)
        plan["door"] = door_ground(fr)
        plan["take_world"] = cf * plan["take_off"]
        plan["yaw_in"] = yaw_of(flat(cf.axis([1.0, 0.0, 0.0])))  # the climb's first yaw: in at the door
        plan["run_from"] = math.inf
        place = plan["place"]
        plan["outer"] = door_outer(place["cframe"], door_rest) if place and place["kind"] == "door" else None
    # Frame by frame, as the game: whoever's time has come starts, planned
    # once more from where they are (driveBoarding, startRun); then everybody
    # still waiting is planned again (the Heartbeat's planRun). The same ins
    # give the same way (planRun is pure), so a way is worked out once for
    # each.
    cache = {}
    t = min([p["at"] for p in plans] or [0.0]) - CUT["RunLongest"] - 0.5

    def replan(plan, runs):
        # The previz's own shortcut, with the same answer: one standing
        # still, with the same teammates still waiting (each standing still)
        # and the same runs under way as when it was last planned, has the
        # same ins, so plan_run would work nothing out again. (Those still
        # waiting are among `waiting`, in the same order as in plans: those
        # gone from it have started, so are not.)
        others = [o for o in waiting if o is not plan and o["run_from"] > t]
        sig = (tuple(o["index"] for o in others), tuple(r[3] for r in runs))
        if (plan["still"] and plan.get("sig") == sig and plan.get("run_key") is not None
                and all(o["still"] for o in others)):
            return
        plan_run(plan, fr, cf, foot, t, [o["live"](t) for o in others], runs, cache, mast)
        plan["sig"] = sig

    waiting = list(plans)
    while waiting:
        for plan in [p for p in waiting if t >= p["run_from"]]:
            replan(plan, running(plans, plan, t))
            plan["run_from"], plan["run_time"] = t, max(plan["at"] - t, 1e-3)
            waiting.remove(plan)
        # From RunMaxSeconds before its time (and RUN_AHEAD) on, every frame;
        # and from RunLongest before it (the soonest a run could start: a
        # long way round, run_plan), once, and on every frame while that plan
        # starts sooner than RunWatch after the usual window or the body
        # itself moves: one who walks off meanwhile is planned on from where
        # they are, and starts as soon as their longer way needs. (No waiting
        # plan is among the runs under way, so they are the same for each:
        # worked out once.)
        runs = None
        for plan in waiting:
            normal = plan["at"] - CUT["RunMaxSeconds"] - RUN_AHEAD
            soon = t >= normal
            if not soon and t >= plan["at"] - CUT["RunLongest"] - RUN_AHEAD:
                was = plan.get("planned_live")
                soon = (not plan.get("probed") or plan["run_from"] < normal + CUT["RunWatch"]
                        or was is None or length(sub(plan["live"](t), was)) > RUN_KEY)
            if soon:
                if runs is None:
                    runs = running(plans, None, t)
                replan(plan, runs)
                plan["probed"] = True
        t += RUN_STEP
    return plans


LENS_FADE_NEAR = 0.5  # CutsceneController's LENS_FADE_NEAR: a body this near the lens is wholly faded
LENS_FADE_FAR = 1.5  # its LENS_FADE_FAR: and fades out from this near
LENS_REACH = 5.0  # its LENS_REACH: a body whose root is further off is not looked at part by part


def lens_fade(body, eye):
    """CutsceneController's lensFade: how far a body (body_obbs, in the world)
    is faded for the camera being at `eye`, by how near its nearest box comes
    to it; and that gap."""
    gap = math.inf
    for _, boxes, _, _ in body:
        c, u, h, _ = boxes[0]
        d = (eye[0] - c[0], eye[1] - c[1], eye[2] - c[2])
        out = 0.0
        for i in range(3):
            o = abs(d[0] * u[i][0] + d[1] * u[i][1] + d[2] * u[i][2]) - h[i]
            if o > 0:
                out += o * o
        gap = min(gap, math.sqrt(out))
    return clamp01((LENS_FADE_FAR - gap) / (LENS_FADE_FAR - LENS_FADE_NEAR)), gap


def shown_alpha(plan, t, body, root, fade, eye):
    """CutsceneController's driveBoarding and showStandIn: how faded a boarder
    is shown at t (1 gone) with the camera at `eye`, `body` (body_obbs) at
    `root` where it is shown and `fade` its plan's: waiting, the real body,
    yours as well, by the lens (lensFade); then its stand-in by its plan's
    fade or the lens, whichever is more; your own avatar boarding as itself
    (plan "real"), by the lens; and with no stand-in at all (plan "standin"
    False), fading out where it stands over BoardFade from its time, or by
    the lens, whichever is more. lensFade looks at no body whose root is
    further than LENS_REACH from the camera."""
    lens = lens_fade(body, eye)[0] if length(sub(root, eye)) <= LENS_REACH else 0.0
    if plan.get("standin") is False:
        return max(clamp01((t - plan["at"]) / CUT["BoardFade"]), lens) if t >= plan["at"] else lens
    if t < plan["run_from"] or plan.get("real"):
        return lens
    return max(fade, lens)


def check_lens():
    """Problems with shown_alpha in each of its cases: a body with the lens
    inside it is wholly faded, waiting, as a stand-in, as your own avatar
    boarding as itself, and with no stand-in before and after its time."""
    problems = []
    eye = [0.0, 0.0, 0.0]
    body = body_obbs(_yaw([0.0, 0.0, 0.0], 0.0), "stand")
    cases = (("waiting", {"run_from": 21.0, "at": 22.0}, 20.0, 0.0),
             ("running as a stand-in", {"run_from": 19.0, "at": 21.0}, 20.0, 0.0),
             ("boarding as your own avatar", {"run_from": 19.0, "at": 21.0, "real": True}, 20.0, 0.0),
             ("with no stand-in, before its time", {"run_from": math.inf, "at": 21.0, "standin": False}, 20.0, 0.0),
             ("with no stand-in, past its time", {"run_from": math.inf, "at": 21.0, "standin": False}, 21.05, 0.0))
    for what, plan, t, fade in cases:
        alpha = shown_alpha(plan, t, body, [0.0, 0.0, 0.0], fade, eye)
        if alpha < 1:
            problems.append("a body with the lens inside it, %s, is shown %.2f faded, not wholly" % (what, alpha))
    return problems


def gun_out(plan, t):
    """CutsceneController's stow (driveStandInNow): whether a boarder still
    holds its gun up at t, as every teammate does: waiting, and running until
    the hold clip has blended out and the gun faded away, StowFade after the
    stow starts: StowAhead before its run ends, or sooner where the gun
    would meet somebody (set_stows; until that has run, the latest). (Everybody
    here carries one.)"""
    return t < plan.get("stow_from", plan["at"] - CUT["StowAhead"]) + CUT["StowFade"]


# The held gun, seen from above for the stow (gun_meets): its line out GUN_LINE[0] to the right of the root,
# from GUN_LINE[1] behind it to GUN_LINE[2] ahead, GUN_LINE[3] either side (the "gun" figure's gun box); and
# anybody else's body from above: standing or running, the box round the figure in its own frame (GUN_STANDER,
# x across, z along, forward -z; with its gun up, its arm out ahead is within the gun's line either side of it);
# at the door on, how far out from its root it reaches, by pose (round every box of the figure in that pose: a
# hop's lean, a sitter's shins and the raised arms included).
GUN_LINE = (1.45, 0.55, 6.55, 0.25)
GUN_STANDER = (-1.925, 1.925, -0.5, 0.5)
GUN_BODY = {"reach": 3.95, "sit": 2.5}
GUN_BODY_ELSE = 2.2


def _segment_gap(p, a, b):
    """How near, flat across, point p comes to the segment a-b ((x, z) each)."""
    dx, dz = b[0] - a[0], b[1] - a[1]
    size2 = dx * dx + dz * dz
    f = 0.0 if size2 < 1e-12 else max(0.0, min(1.0, ((p[0] - a[0]) * dx + (p[1] - a[1]) * dz) / size2))
    ex, ez = p[0] - a[0] - dx * f, p[1] - a[1] - dz * f
    return math.sqrt(ex * ex + ez * ez)


def _gun_line(root):
    """The held gun's line from above for a body at `root` (a CF): its two ends, (x, z) each."""
    rx, rz, fx, fz = root.R[0][0], root.R[2][0], -root.R[0][2], -root.R[2][2]
    x, z = root.p[0] + rx * GUN_LINE[0], root.p[2] + rz * GUN_LINE[0]
    return (x - fx * GUN_LINE[1], z - fz * GUN_LINE[1]), (x + fx * GUN_LINE[2], z + fz * GUN_LINE[2])


def _segment_in_box(a, b, root, box, pad):
    """Whether the segment a-b ((x, z) each, flat across) comes within `pad`
    of `box` ((x0, x1, z0, z1) in root's own frame, a CF turned about the
    vertical only), as a box `pad` bigger every way."""
    rx, rz, zx, zz = root.R[0][0], root.R[2][0], root.R[0][2], root.R[2][2]
    ox, oz = root.p[0], root.p[2]
    ax, az = (a[0] - ox) * rx + (a[1] - oz) * rz, (a[0] - ox) * zx + (a[1] - oz) * zz
    bx, bz = (b[0] - ox) * rx + (b[1] - oz) * rz, (b[0] - ox) * zx + (b[1] - oz) * zz
    lo, hi = 0.0, 1.0
    for p0, d, low, high in ((ax, bx - ax, box[0] - pad, box[1] + pad), (az, bz - az, box[2] - pad, box[3] + pad)):
        if abs(d) < 1e-12:
            if p0 < low or p0 > high:
                return False
            continue
        t0, t1 = (low - p0) / d, (high - p0) / d
        if t0 > t1:
            t0, t1 = t1, t0
        lo, hi = max(lo, t0), min(hi, t1)
        if lo > hi:
            return False
    return True


def gun_hits(a, b, bodies, foot=None, cf=None, props=()):
    """CutsceneTimeline.gunMeets: whether a held gun whose line is a-b
    (_gun_line) meets any of `bodies` ((root, pose, holds) each): standing
    or running, its box (GUN_STANDER), else how far its pose reaches
    (GUN_BODY); and where it holds its gun up, that gun (its arm out ahead
    within the gun's line either side of it); or the airframe's footprint
    (`foot`, in `cf`, the parked frame), wherever it is open; or any of
    `props` ((cf, rect) each, a prop's box from above as route_run keeps out
    of it: the runs pass ObstacleClear off one, the gun reaches further)."""
    pad = GUN_LINE[3]
    if foot is not None and _segment_in_box(a, b, cf, foot, pad):
        return True
    for pcf, rect in props:
        if _segment_in_box(a, b, pcf, rect, pad):
            return True
    for root, pose, holds in bodies:
        if pose in ("stand", "run"):
            if _segment_in_box(a, b, root, GUN_STANDER, pad):
                return True
        elif _segment_gap((root.p[0], root.p[2]), a, b) < pad + GUN_BODY.get(pose, GUN_BODY_ELSE):
            return True
        if holds:
            c, d = _gun_line(root)
            gap = min(_segment_gap(c, a, b), _segment_gap(d, a, b), _segment_gap(a, c, d), _segment_gap(b, c, d))
            if gap < 2 * pad or _crosses(a, b, c, d):
                return True
    return False


def gun_meets(plans, plan, now, ahead, cf, foot=None):
    """CutsceneController's stow test (driveStandInNow): whether a runner's
    held gun would meet anybody else `ahead` (its run along its way then),
    or the airframe's footprint `foot`: gun_hits, with anybody whose run has
    not started by `now` nor will by `ahead` where they stand then, carried
    on at the speed they move then (the real body's velocity; here, over the
    frame before), their gun held toward the door; a run under way by then
    along its way (planned, if not yet started; its gun held until its
    latest stow); anybody at the door on as boarder_root has them; and the
    props any run has met on its way (plan["blockers"], planRun's boxes)."""
    a, b = _gun_line(stand_in_at(plan, ahead, cf)[0])
    bodies = []
    for other in plans:
        if other is plan or other["place"] is None:
            continue
        if ahead < other["run_from"]:
            here, before = other["live"](now), other["live"](now - RUN_STEP)
            k = (ahead - now) / RUN_STEP
            spot = [here[0] + (here[0] - before[0]) * k, here[1], here[2] + (here[2] - before[2]) * k]
            bodies.append((_yaw(spot, yaw_of(flat(sub(other["take_world"], spot)))), "stand", True))
            continue
        root, pose, fade = stand_in_at(other, ahead, cf)
        if fade < 1:
            bodies.append((root, pose, pose == "run" and ahead < other["at"] - CUT["StowAhead"] + CUT["StowFade"]))
    return gun_hits(a, b, bodies, foot, cf, [box[:2] for o in plans for box in o.get("blockers", ())])


def _crosses(a, b, c, d):
    """Whether the segments a-b and c-d cross, flat across."""
    def side(p, q, r):
        return (q[0] - p[0]) * (r[1] - p[1]) - (q[1] - p[1]) * (r[0] - p[0])
    return side(a, b, c) * side(a, b, d) < 0 and side(c, d, a) * side(c, d, b) < 0


def set_stows(fr, plans, foot=None):
    """CutsceneController's stow time for each boarder (driveStandInNow):
    from its run's start, every StowStep until StowAhead before its run
    ends, the first moment its held gun would meet anybody StowLook later
    (gun_meets), or at its start already, or in between (looked at every
    StowStep); else StowAhead before its run ends. Each is its own: a
    teammate's gun counts as held until its latest stow. Set once a frame
    (plan "stow_from")."""
    if not plans or "stow_from" in plans[0]:
        return
    cf = parked(fr)
    step = CUT["StowStep"]
    ahead = [k * step for k in range(int(CUT["StowLook"] / step + 1e-9) + 1)]
    for plan in plans:
        latest = plan["at"] - CUT["StowAhead"]
        stow = latest
        if plan["place"] is not None and math.isfinite(plan["run_from"]):
            k = 0
            while plan["run_from"] + k * step < latest:
                now = plan["run_from"] + k * step
                if any(gun_meets(plans, plan, now, now + dt, cf, foot) for dt in (ahead if k == 0 else ahead[-1:])):
                    stow = now
                    break
                k += 1
        plan["stow_from"] = stow


def _run_spot(plan, f):
    """along_path(plan["path"], f), from the path's _legs worked out once a
    path (the same sums, the same answer): stand_in_at is asked for it a
    hundred thousand times a run."""
    path = plan["path"]
    legs = plan.get("_path_legs")
    if legs is None or legs[0] is not path:
        legs = plan["_path_legs"] = (path, _legs(path))
    sizes, total = legs[1]
    goal = clamp01(f) * total
    last = len(path) - 2
    for i, size in enumerate(sizes):
        if goal <= size or i == last:
            a, b = path[i], path[i + 1]
            return lerp(a, b, 0.0 if size < 1e-9 else min(goal / size, 1.0)), [b[0] - a[0], 0.0, b[2] - a[2]]
        goal -= size
    return path[-1], [0.0, 0.0, -1.0]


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
        spot, heading = _run_spot(plan, run_ease(u))
        floor = plan["from"][1] + (plan["door"][1] - plan["from"][1]) * smooth((u - 0.8) / 0.2)
        # Its facing eased onto in at the door over the run's last RunFaceIn
        # (driveStandInNow), so the climb takes over without a snap.
        yaw = yaw_of(flat(heading))
        yaw += ((plan["yaw_in"] - yaw + math.pi) % (2 * math.pi) - math.pi) * smooth(
            1 - (plan["at"] - t) / CUT["RunFaceIn"])
        return _yaw([spot[0], floor + ROOT_HEIGHT, spot[2]], yaw), "run", 0.0
    root, pose, fade = boarder_root(plan, t, ROOT_HEIGHT, SEAT_HEIGHT)
    return _times(cf, root), pose, fade


RUN_TURN = 0.08  # CutsceneController's turnToward on the run (driveStandInNow): seconds its facing lags its heading by
RUN_FPS = 60  # the frames run_facing steps the run's facing through
RUN_SNAP = 3.0  # degrees: the most that facing, shown, may be off the climb's first at the last frame before it


def run_facing(plan, cf):
    """The run's facing as driveStandInNow shows it, frame by frame at
    RUN_FPS from the start of the run (stand_in_at turns it straight to the
    heading): from where the body faced (the real body's own; here, as the
    previz stands it, toward where it hops in), turned toward the heading of
    its way with turnToward's lag (RUN_TURN; not along a leg shorter than
    0.2), and eased onto facing in at the door over the last RunFaceIn. How
    far off the climb's own first yaw (boarder_root as the run ends, in the
    parked frame `cf`) that is at the last frame before the climb, in
    degrees, and when."""
    dt = 1.0 / RUN_FPS
    frm = plan["live"](plan["run_from"])
    yaw = yaw_of(flat(sub(plan["take_world"], frm)))
    keep = 1 - math.exp(-dt / RUN_TURN)
    t, shown, last = plan["run_from"], yaw, plan["run_from"]
    while t < plan["at"]:
        _, heading = _run_spot(plan, run_ease(clamp01((t - plan["run_from"]) / plan["run_time"])))
        if math.hypot(heading[0], heading[2]) > 0.2:
            yaw += ((yaw_of(heading) - yaw + math.pi) % (2 * math.pi) - math.pi) * keep
        shown = yaw + ((plan["yaw_in"] - yaw + math.pi) % (2 * math.pi) - math.pi) * smooth(
            1 - (plan["at"] - t) / CUT["RunFaceIn"])
        last = t
        t += dt
    first = _times(cf, boarder_root(plan, plan["at"], ROOT_HEIGHT, SEAT_HEIGHT)[0])
    goal = math.atan2(first.R[0][2], first.R[2][2])  # (yaw_of's convention: _yaw's sin and cos)
    return math.degrees(abs((shown - goal + math.pi) % (2 * math.pi) - math.pi)), last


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
        key = (t0, first, last) + tuple(tuple(v) if isinstance(v, list) else v for v in (fr.get(f) for f in fields))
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
    LANDING_WIDE off it (away from the side the foot was on; a foot dead
    ahead, to a thousandth of a stud, always the same way, not as rounding
    has it), or the landing zone could go straight past the mast, and
    Spotted, from just behind the team, watch the helicopter hover through
    it."""
    if foot is None:
        return forward
    to_foot = [foot[0] - board[0], 0.0, foot[2] - board[2]]
    along = dot(to_foot, forward)
    beside = dot(to_foot, cross(forward, UP))
    if along <= 0 or along >= LANDING_REACH or abs(beside) >= LANDING_WIDE:
        return forward
    turn = math.degrees(math.asin(min(1.0, LANDING_WIDE / length(to_foot))))
    return rotate_y(unit(to_foot), turn if beside > -1e-3 else -turn)


def past_the_mast(board, point, foot):
    """pickLanding's pastMast: whether the line from the team at `board` to
    `point` passes within LANDING_WIDE of the mast's foot before reaching it.
    Beside the team (s about 0) is not on the way there, and a line
    landing_forward leaves LANDING_WIDE off the foot is not too near it."""
    if foot is None:
        return False
    dx, dz = point[0] - board[0], point[2] - board[2]
    fx, fz = foot[0] - board[0], foot[2] - board[2]
    run = dx * dx + dz * dz
    if run < 1e-6:
        return False
    s = (fx * dx + fz * dz) / run
    return 1e-3 < s < 1 and math.hypot(fx - dx * s, fz - dz * s) < LANDING_WIDE - 1e-3


def landing(board, forward, foot=None, walled=frozenset()):
    """CutsceneController.pickLanding on level ground under open sky, with the
    candidates in `walled` hemmed in (half the rotor's rays blocked, no sky
    overhead), never within LandingFromMast of the mast's foot, and a place
    past it (past_the_mast) scored down by LandingPast. Returns the landing
    zone, and every candidate pickLanding weighs, in its order: (where, its
    score before LandingPast), for check_mast's landing rule."""
    def near_mast(point):
        return foot is not None and flat_distance(point, foot) < CUT["LandingFromMast"]

    best, best_score = None, -math.inf
    weighed = []
    for distance in LANDING_DISTANCES:
        for step in range(12):
            ground = add(board, mul(rotate_y(forward, step * 30), distance))
            if near_mast(ground):
                continue
            room = 4 * 3 if (distance, step) in walled else 8 * 3 + 8
            score = room + math.cos(math.radians(step * 30)) * 1.5
            weighed.append((ground, score))
            if past_the_mast(board, ground, foot):
                score -= CUT["LandingPast"]
            if score > best_score:
                best, best_score = ground, score
    if best is None:
        best = add(board, mul(forward, 32))
        if near_mast(best):
            best = add(board, mul(flat(sub(board, foot)), 32))
    return best, tuple(weighed)


# previewFrame's bearings halfway between the compass's eight, as steps round
# it (45 degrees each): tried only where none of the eight reads.
HALF_STEPS = tuple(k + 0.5 for k in range(8))


def preview_picks(to_team, clear_in=None, clear_out=None, open_=None, reads_in=None, facing=None):
    """previewFrame's inbound and outbound. Under open sky, where every
    bearing is equally open, the inbound is the compass bearing nearest the
    far side (-toTeam), the first of a tie; the outbound, never over the
    team's heads, is the one along the nose at right angles to it, or where
    that leans toward the team, the next one round, 45 degrees off the way
    in, so it leaves ahead rather than turning round (each of the most open
    ways out that may be flown scored up to OutboundNose more the further
    along the nose it lies, OutboundNose times its cosine with the nose,
    nothing for one over the tail, and a less open one nothing either way;
    `facing` is the nose the helicopter lands with, None for previewFrame's
    own, toTeam x up). Where walls make some
    bearings less open, open_ is each compass step's openness, 0 to 1 (None:
    all open), and is scored as previewFrame scores it. With a mast known
    beforehand, clear_in(step) and clear_out(step) are how near the rotor
    passes it flying in or out along a compass step: a bearing passing under
    MastClearance is not flown unless every one does, and then the clearest
    is. Of the ways in that pass it, the Sighting's reading (reads_in(step),
    climb_stand_off: 2 from the climb's own view, 1 only from a view turned
    or stood back for it, 0 from none) ranks first, however open. Where no
    compass bearing clear of the mast reads at all (a team far out from a
    tall mast), the eight halfway between them (HALF_STEPS) are tried, and
    the best of those that reads is flown; one of them is as open as the
    less open compass bearing beside it. Returns the step of the inbound
    (half of one for a bearing between), the outbound picked, and the two
    at right angles to the inbound."""
    away = mul(to_team, -1)

    def sky(step):
        if open_ is None:
            return 4.0
        if step == int(step):
            return open_[int(step)] * 4
        return min(open_[int(step) % 8], open_[(int(step) + 1) % 8]) * 4

    def first_clear(scores, clear, reads=None):
        # The best score passing the mast, the first of a tie as previewFrame
        # takes it (of those, the best reads(step) first); if none passes,
        # the clearest, the first of a tie. Reading from the climb's own view
        # (2) beats anything, and takes one weighing to tell (quick), so the
        # whole weighing waits until no bearing passing the mast has it.
        ranked = sorted(scores, key=lambda pair: (-pair[1], pair[0]))
        if clear is None:
            return ranked[0][0]
        passing = []
        for step, _ in ranked:
            if clear(step) >= CUT["MastClearance"]:
                if reads is None or reads(step, True) == 2:
                    return step
                passing.append(step)
        if passing:
            # None reads from its own view: the best that reads from a moved
            # one, else the best of those passing.
            return next((step for step in passing if reads(step) > 0), passing[0])
        return max((step for step, _ in scores), key=clear)

    k_in = first_clear([(step, sky(step) + dot(compass(step), away) * 1.5) for step in range(8)], clear_in, reads_in)
    if reads_in is not None and clear_in(k_in) >= CUT["MastClearance"] and reads_in(k_in) == 0:
        # The best of the half-steps that reads, the first of a tie: one
        # reading from the climb's own view if any does (quick), else one
        # reading only from a view moved for it.
        halves = sorted(((step, sky(step) + dot(compass(step), away) * 1.5) for step in HALF_STEPS
                         if clear_in(step) >= CUT["MastClearance"]), key=lambda pair: -pair[1])
        k_in = next((step for step, _ in halves if reads_in(step, True) == 2),
                    next((step for step, _ in halves if reads_in(step) > 0), k_in))
    inbound = compass(k_in)
    nose = unit(cross(to_team, UP)) if facing is None else facing
    outs = [step for step in range(8) if dot(compass(step), to_team) <= 0.01]
    # previewFrame's bestOpen: the most open sky of the ways out that may be
    # flown; only those lean along the nose, so it never trades sky for it.
    best_open = max((sky(step) for step in outs if clear_out is None or clear_out(step) >= CUT["MastClearance"]),
                    default=-math.inf)

    def along_nose(step):
        return max(dot(compass(step), nose), 0) if sky(step) >= best_open else 0

    k_out = first_clear([(step, sky(step) + dot(compass(step), away) * 0.8 - max(dot(compass(step), inbound), 0) * 3
                          + along_nose(step) * CUT["OutboundNose"]) for step in outs], clear_out)
    return k_in, compass(k_out), [compass((k_in + 2) % 8), compass((k_in + 6) % 8)]


VIEW_SCALES = (1.0, 1.5, 2.2)  # chooseBeaconView's: how much further back the climb may stand
VIEW_ANGLES = (0, 15, -15, 30, -30, 45, -45, 60, -60, 90, -90, 120, -120, 150, -150, 180)  # and how far round
READ_TURN = 45  # its READ_TURN: a view turned further round is never weighed for the Sighting
_VIEW_FIELDS = ("beaconView", "beaconIn", "beaconOut", "beaconOffset")
_CLIMBS = {}


def climb_stand_off(fr, blocked=frozenset(), quick=False):
    """CutsceneController.climbStandOff: stand_off's bearing and distances,
    and of chooseBeaconView's views (VIEW_SCALES further back, each
    VIEW_ANGLES round, in that order) those clear of whatever stands in the
    way of the climb (all but `blocked`, (scale, angle) pairs; none on open
    ground), the first the Sighting reads from (sighting_reads) of those
    turned no further than READ_TURN. Fills in beaconView, beaconIn,
    beaconOut and beaconOffset, and returns how the Sighting reads from
    there: 2 from the first clear view, 1 only from a later one, 0 from none
    (the first clear view is flown, or with none clear the ideal). Kept by
    the fields sighting_reads reads but the four it fills in, and `blocked`:
    previewFrame weighs every way in with it. quick: whether it reads from
    the first clear view (2), else 0 without weighing the rest, which is all
    a choice needs while some other way in reads from its own."""
    ideal, near, far, offset = stand_off(fr)

    def trial(view, scale):
        return dict(fr, beaconView=view, beaconIn=near * scale, beaconOut=far * scale, beaconOffset=offset * scale)

    def keyed():
        # fr.get: a field a hand-built frame leaves out keys as None (a miss, never a wrong answer).
        return (blocked,) + tuple(tuple(v) if isinstance(v, list) else v
                                  for v in (fr.get(f) for f in _READS_FIELDS[0] if f not in _VIEW_FIELDS))

    key = keyed() if _READS_FIELDS else None
    found = _CLIMBS.get(key) if key is not None else None
    if found is None:
        # No view reads if, once the pilot's line is up, the helicopter is
        # further from the top light than SightingReach and the furthest
        # any view stands from it: the fog rules every one out, unweighed.
        # (A shortcut of the previz's alone: the answer is the same.)
        line = SHOT["Sighting"][0] + CUT["SightingPan"]
        beacon = fr["beacon"]
        out = max(length(sub(heli, beacon)) for t, heli in _read_path(fr) if t >= line)
        if out - math.sqrt((max(VIEW_SCALES) * near) ** 2 + (max(VIEW_SCALES) * offset) ** 2 + 0.25) \
                > CUT["SightingReach"]:
            first = next(((unit(rotate_y(ideal, angle)), scale) for scale in VIEW_SCALES for angle in VIEW_ANGLES
                          if (scale, angle) not in blocked), (ideal, 1.0))
            found = first + (0,)
            if key is not None:
                _CLIMBS[key] = found
    if found is None and quick:
        for scale in VIEW_SCALES:
            for angle in VIEW_ANGLES:
                if (scale, angle) not in blocked:
                    view = unit(rotate_y(ideal, angle))
                    reads = abs(angle) <= READ_TURN and sighting_reads(trial(view, scale))
                    fr["beaconView"], fr["beaconIn"], fr["beaconOut"], fr["beaconOffset"] = (
                        view, near * scale, far * scale, offset * scale)
                    return 2 if reads else 0
        quick = False
    if found is None:
        first = None
        for scale in VIEW_SCALES:
            for angle in VIEW_ANGLES:
                # chooseBeaconView casts no rays for a view turned past
                # READ_TURN once the first clear one is found: it can no
                # longer be returned.
                if (first is not None and abs(angle) > READ_TURN) or (scale, angle) in blocked:
                    continue
                view = unit(rotate_y(ideal, angle))
                if abs(angle) <= READ_TURN and sighting_reads(trial(view, scale)):
                    found = (view, scale, 1 if first else 2)
                    break
                if first is None:
                    first = (view, scale)
            if found is not None:
                break
        if found is None:
            if first is not None:
                found = first + (0,)
            else:
                found = (ideal, 1.0, 2 if sighting_reads(trial(ideal, 1.0)) else 0)
        _CLIMBS[key if key is not None else keyed()] = found
    view, scale, reading = found
    fr["beaconView"], fr["beaconIn"], fr["beaconOut"], fr["beaconOffset"] = (
        view, near * scale, far * scale, offset * scale)
    return 2 if reading == 2 else (0 if quick else reading)


def resolve_beacon(fr, top, foot, blocked=frozenset()):
    """CutsceneController.resolveBeacon: the climb's stand-off from the mast
    (climb_stand_off), away from the helicopter halfway through the
    Sighting, its distances grown with the mast's height, turned or stood
    back round what is in the way of the climb (`blocked`, none on open
    ground), and for the Sighting's sake."""
    fr["beacon"] = top
    fr["beaconFoot"] = foot
    climb_stand_off(fr, blocked)


def window(path, t0, t1):
    """The part of a whole_flight path from t0 to t1."""
    start = SHOT["Sighting"][0]
    return path[int(round((t0 - start) / MAST_STEP)):int(round((t1 - start) / MAST_STEP)) + 1]


def example_frame(door_rest, layout="beacon", team=EXAMPLE_TEAM, out_choice=None, hover=0.0,
                  height=EXAMPLE_MAST, stand=STAND, inbound_step=0, walled=frozenset(), open_=None, look=None,
                  blocked=frozenset(), rise=0.0, ride=True):
    """A frame as the preview builds one on open ground, in `layout`.

    team: the bearing from the landing zone to you, in degrees. out_choice:
    None for previewFrame's own outbound, or 0 or 1 for either of the two at
    right angles to its inbound. height: the Finale Beacon's top light above
    its foot (the stand-in mast is always StandInMastHeight). inbound_step: 0
    for previewFrame's open-ground inbound; any other step round the compass
    from it is the pick a built-up map can force, where a bearing nearer the
    far side is walled in, forced through preview_picks' own ranking as the
    only way in whose Sighting reads (passing the mast or not: whether it is
    flown is weighed after), so the way out is previewFrame's own pick for
    it, along the nose where it can, and clear of the mast. walled:
    pickLanding's candidates hemmed in round you (FAR_WALLED,
    ALL_BUT_MAST_SIDE), which move the landing zone off your far side from
    a Finale Beacon; `team` is then your bearing from where it would have
    been. open_: how open each compass step's sky is (see
    preview_picks), None for open ground. look: None when standNearMast moved
    you `stand` studs from the Finale Beacon's foot (previewFrame prefers your
    far side from it); degrees when it found no room and left you `stand`
    studs off it, previewFrame looking ahead of where your camera looks, that
    many degrees round from straight away from the mast. blocked: the
    climb's views (VIEW_SCALES, VIEW_ANGLES) something near the mast stands
    in the way of (climb_stand_off), none on open ground. rise: how far the
    Finale Beacon's foot stands above the landing zone and you (a mast on a
    hill, a team left in a valley below it), 0 on level ground. ride: whether
    the model has door seats the Away shot rides beside (RIDE, the built-in's;
    False for a model without them, whose dust-off shot holds to the end),
    taken only where the cut into it keeps the line (ride_keeps_line), as
    play() takes it, once the mast is known.

    Beside a Finale Beacon previewFrame knows the mast first: the landing zone
    keeps LandingFromMast from its foot and is not looked for straight past it
    (landing_forward; a place past it is scored down, landing, which leaves
    every candidate it weighed in fr["landing"] for check_mast), the ways in
    and out pass it clear, and of the ways in,
    one whose Sighting reads from the climb's own view is flown first, then
    one it reads for only from a view turned or stood back for it
    (preview_picks, climb_stand_off); where none reads, the approach is raised
    to ApproachBelowTop under the top light, no higher than ApproachRaiseMax
    (fr["approachHeight"]), over a light higher still the cruise coming down
    to it from ApproachBelowTop under the light, CruiseDropMax at most
    (fr["cruiseHeight"]), if a way in then reads. fr["past_mast"] is False for an inbound
    or outbound forced on it here that passes the mast, and fr["flown"] for
    any frame previewFrame would never fly: one passing the mast, or a forced
    inbound whose Sighting reads less well than another way in clear of the
    mast reads (that one ranks first). With none, the stand-in mast goes
    up where the flight passes it clear, with room round it for the team and
    every fixed camera (stand_in_foot)."""
    to_team = bearing(team)
    board = mul(to_team, 32)
    lz = [0.0, 0.0, 0.0]
    foot = top = None
    weighed = ()
    if layout == "beacon":
        foot = add(board, [to_team[0] * stand, rise, to_team[2] * stand])
        top = add(foot, [0, height, 0])
        if walled or look is not None:
            forward = mul(to_team, -1) if look is None else rotate_y(mul(to_team, -1), look)
            lz, weighed = landing(board, landing_forward(forward, board, foot), foot, walled)
            to_team = flat(sub(board, lz))
    fr = {"lz": lz, "facing": unit(cross(to_team, UP)), "hover": float(hover), "board": board,
          "approachHeight": CUT["ApproachHeight"], "landing": weighed}
    clear_in = clear_out = reads_in = None
    if foot is not None:
        def trial(step):
            return dict(fr, inbound=compass(step), outbound=compass(step))

        def clear_in(step):
            return mast_clearance(flight_path(trial(step), SHOT["Sighting"][0], SHOT["Inbound"][1]), foot, top[1])

        def clear_out(step):
            return mast_clearance(flight_path(trial(step), SHOT["DustOff"][0], CUT["Duration"]), foot, top[1])

        def reads_in(step, quick=False):
            return climb_stand_off(dict(trial(step), beacon=top, beaconFoot=foot), blocked, quick)

    k_in, picked, outbounds = preview_picks(to_team, clear_in, clear_out, open_, reads_in, fr["facing"])
    if reads_in is not None and clear_in(k_in) >= CUT["MastClearance"] and reads_in(k_in) == 0:
        # None reads: the approach raised to ApproachBelowTop under the top light, if one then does;
        # never higher than ApproachRaiseMax over the landing zone (a mast on a hill over the team).
        # Over a top higher than that leaves, the cruise alone stays at ApproachBelowTop under the
        # light, coming down through the Sighting onto the approach's start, CruiseDropMax at most.
        wanted = top[1] - lz[1] - CUT["ApproachBelowTop"]
        raised = min(wanted, CUT["ApproachRaiseMax"])
        if raised > CUT["ApproachHeight"]:
            fr["approachHeight"] = raised
            if wanted > raised:
                fr["cruiseHeight"] = min(wanted, raised + CUT["CruiseDropMax"])
            higher = preview_picks(to_team, clear_in, clear_out, open_, reads_in, fr["facing"])
            if clear_in(higher[0]) >= CUT["MastClearance"] and reads_in(higher[0]) > 0:
                k_in, picked, outbounds = higher
            else:
                fr["approachHeight"] = CUT["ApproachHeight"]
                fr.pop("cruiseHeight", None)
    if inbound_step:
        forced = (k_in + inbound_step) % 8

        def reads_forced(step, quick=False):
            return 2 if step == forced else 0

        k_in, picked, outbounds = preview_picks(to_team, lambda step: math.inf, clear_out, open_, reads_forced,
                                                fr["facing"])
    fr["inbound"] = compass(k_in)
    fr["outbound"] = picked if out_choice is None else outbounds[out_choice]
    fr["door"] = parked(fr) * door_rest
    fr["layout"] = layout
    # For check_ranking: the climb's blocked views, and whether the way in was forced here.
    fr["blocked"], fr["forced_in"] = blocked, bool(inbound_step)
    fr["past_mast"] = True
    if foot is not None and (inbound_step or out_choice is not None):
        path = whole_flight(fr)
        flown_in = mast_clearance(window(path, SHOT["Sighting"][0], SHOT["Inbound"][1]), foot, top[1])
        flown_out = mast_clearance(window(path, SHOT["DustOff"][0], CUT["Duration"]), foot, top[1])
        fr["past_mast"] = min(flown_in, flown_out) >= CUT["MastClearance"]
    fr["flown"] = fr["past_mast"]
    if fr["flown"] and inbound_step and reads_in is not None and reads_in(k_in, True) < 2:
        # Against every way in previewFrame weighs: the compass's eight, and
        # the half-steps too where no compass bearing clear of the mast reads
        # (a forced half-step pick is flown only if no other half-step reads
        # better).
        weighed = list(range(8))
        if not any(clear_in(step) >= CUT["MastClearance"] and reads_in(step) > 0 for step in range(8)):
            weighed += HALF_STEPS
        weighed = [step for step in weighed if step != k_in and clear_in(step) >= CUT["MastClearance"]]
        if any(reads_in(step, True) == 2 for step in weighed):
            fr["flown"] = False
        else:
            forced = reads_in(k_in)
            fr["flown"] = not any(reads_in(step) > forced for step in weighed)
    if layout == "standin":
        foot = stand_in_foot(fr)
        top = add(foot, [0, CUT["StandInMastHeight"] + 0.9, 0])
    resolve_beacon(fr, top, foot, blocked)
    if ride and RIDE.get("eye") is not None:
        fr["rideEye"], fr["rideLook"] = RIDE["eye"], RIDE["look"]
        # As play(): only where the cut into it keeps the line, now the mast
        # is known; else the dust-off's shot to the end.
        if not ride_keeps_line(fr, RIDE["middle"]):
            del fr["rideEye"], fr["rideLook"]
    return fr


def no_ride(fr):
    """fr for a model with no door seats to ride beside: the dust-off's shot
    holds to the end."""
    bare = dict(fr)
    bare.pop("rideEye", None)
    bare.pop("rideLook", None)
    return bare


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
#
# In full 3D (check_bodies): the figure's boxes placed by the whole root (a
# lean's pitch too) against every part of the airframe that can be seen
# near the door and the cabin, and against each other, by the separating-axis
# test (the depth is the least move that parts two boxes; a cylinder is two
# boxes crossed, an octagon, and the head two boxes crossed about the
# vertical, rounded: the lesser depth counts). Nobody still holds a gun up
# (gun_out) when the window opens, RUN_END before its run ends. A body may
# touch the airframe by TOL (a foot on a floor by FOOT_SINK: a stiff leg
# box's toe, tipped; a hand reaching up from a high door's hang the floor's
# EDGE by GRIP, a grip on it); settling onto its seat (the last SETTLE_WALK
# of the walk there, the turn and the sit, or a door seat's hop back), by
# TOL more than its resting pose there does (a sitter's arm on the door's
# edge, the bench under it); and standing at rest, by TOL. Two bodies inside
# the hull, or at a door one hop up both within DOOR_PAIR of the Door
# marker, inside or out, may brush by BRUSH, two arms (or hands) passing by
# ARM_BRUSH, and two settling onto neighbouring seats by SETTLE_PAIR more
# than they do sat (their arms slide past each other into place); two at
# rest, one of them standing, by TOL; sitters at rest are as the seats
# place them (seated_root's few hundredths apart), but none deeper than TOL
# into the hull's skin (HULL_SKIN), nor a door seat's sitter hopping back
# onto its seat (no settling allowance there): from the moment it sits it
# is weighed with its outer arm folded in as the controller folds it, and
# without it while the controller has it hidden (the doorsit body,
# fold_at). Elsewhere outside the hull ROOM keeps their
# roots apart; so it does at a door high enough to hang from, whose queue
# (each climber below the one hanging over it) the Boarding shot has no
# time to space out for a big team.
SPRINT_MAX = 1.5 * CUT["RunSpeed"]
TEAM_LAYOUTS_NAMES = ("cluster", "spread", "near", "far")  # board_starts' spread teams (team_layout)
ROOM = 2.0
PROP_ROOM = 1.0  # studs: no running root nearer a prop's box, a torso's half width (planRun keeps ObstacleClear)
TURN_BACK = 120.0  # degrees: no corner of a run sharper than this (bendRound cuts those across)...
TURN_LEG = 0.5  # ...between legs this long or longer
BRUSH = 0.3
GRAZE = 0.1
TOL = 0.05
FOOT_SINK = 0.1
# The hull's skin round the cabin and the door: a sitter at rest goes no
# deeper than TOL into any of these (check_bodies), as nothing of it may be
# seen through the side of the helicopter.
HULL_SKIN = frozenset(("Cockpit Side", "Left Wall", "Right Wall", "Sliding Door", "Door Seam", "Stripe",
                       "Life Ring Plate"))
FLOORS = frozenset(("Floor", "Belly Edge", "Door Sill", "Cockpit Floor"))
GRIP = 0.1  # a hand reaching up from the hang may rest on the floor's edge at the door (EDGE) by this
EDGE = frozenset(("Floor", "Door Sill", "Door Rail", "Belly Edge"))
DOOR_PAIR = 3.0  # studs, flat across, from the Door marker: two bodies both this near it are weighed in 3D
# At a door high enough to hang from, every climb of a team of up to five comes one at a time, out of the
# others' way (board_times' room); a team of HANG_QUEUE or more has no time for that at every height (the room
# shrinks, or, mostly, it is not planned one at a time), and is left to ROOM there: its queue overlaps
# (one hanging and hopping in over whoever comes next, the raised arms into the other way in), as it always has.
HANG_QUEUE = 6
ARM_BRUSH = 0.6
SETTLE_PAIR = 0.1
SETTLE_WALK = 0.15
RUN_END = 0.3  # check_bodies looks from this long before a run ends
BODY_STEP = 0.05  # seconds between the samples check_bodies looks at (--wide: WIDE_BODY_STEP)
BODY_REGION = ((-14.0, 5.0), (-16.0, 11.0), (-7.0, 7.0))  # the airframe's parts it weighs (x, y, z)
BOARD_STEP = 0.025  # seconds between the samples the boarding's rules look at
SIT_STEP = 0.005  # and through each sit, where a step sideways into line with the seat is quick
CLIMB_SAMPLES = 16  # through each stage of a climb, for the feet and the head at the door
FOOT = 0.475  # half a foot's length: the leg boxes' depth
HEAD_TOP = (-0.625, -0.3125, 0.0, 0.3125, 0.625)  # across the top of the figure's head
BOARD_HOVERS = (2.0, 4.0, 6.0)
BOARD_TEAMS = tuple(range(1, int(CUT["PassengerCap"]) + 1))
BODY_TEAMS = (6, 8)  # the team sizes check_bodies weighs at each door height, by default
BOARD_LAYOUTS = ((45.0, 0.0, "cluster"), (45.0, 0.0, "spread"), (270.0, 4.0, "near"), (270.0, 4.0, "far"),
                 (270.0, 0.0, None))  # (team bearing, hover, layout): the last, runs that would cross
# The runs' own frames, in the default run and --wide: (what, team bearing, how far off the mast you stand and
# where you look, None for the frame the preview moves you into, the team's layout, the mast's shape, team
# size). You not moved, the team where it fought round the radio mast's foot (the real finale's common case):
# in a ring 3 studs round a mast whose parts are not known (keep_outs' radius), a ring 6 round a lattice tower
# (MAST_LEGS) and round you by one; and in a ring 8 round the stand-in mast and its hut. Without the mast
# kept out of, runs pass inside MastRunClear of it in each (1.31, 1.71, 1.39 and 1.73 studs at the nearest);
# kept out of only as a radius round its foot, in the last three (1.73, 1.39 and 1.64). Then teammates by the
# nose and the tail (CORNERS), one waiting on the corner the way round the nose would take: without the
# marks roundAirframe keeps out of, a run passes 1.81 studs from them. And one teammate on the far side,
# beyond RunFromMax, walking off as their run starts (WALKERS): had startRun still fallen back on the way
# planned before they moved, its stand-in would appear 0.75 studs from where it should (RunFromMax out toward
# them), and without runPlan's RunSprint their long way round would be run quicker than SPRINT_MAX.
RUN_FRAMES = (("in a ring 3 round the mast's foot", 300.0, (8.0, 315.0), "ring3", None, 8),
              ("in a ring 6 round a lattice tower", 60.0, (8.0, 45.0), "ring6", "lattice", 8),
              ("round you by a lattice tower", 300.0, (8.0, 90.0), "huddle", "lattice", 8),
              ("in a ring 8 round the stand-in mast", 180.0, None, "ring8", "standin", 8),
              ("by the nose and the tail", 45.0, None, "corners", None, 5),
              ("with one walking as its run starts", 45.0, None, "walkers", None, 8),
              ("with one walking off on the far side before its run", 180.0, None, "probe", None, 2))
# --wide: a ring 17 round a wide lattice tower (MAST_WIDE: its legs beyond MAST_BAND[2]), you 20 studs off it. Its
# legs stand on the ground, so planBoarding keeps them out (MAST_BAND[3]); kept out of only within MAST_BAND[2],
# runs pass through them.
WIDE_RUN_FRAMES = (("in a ring 17 round a wide lattice tower", 0.0, (20.0, 90.0), "ring17", "wide", 8),)
# The runs round the props on the way (planRun's sweep), in the default run and --wide: (what, team bearing,
# hover, the props as prop_boxes takes them, the team's layout, team size). At the example's bearing, a car
# (6 by 13, 5 tall) square across everybody's straight way to the door, a stack of crates (4 by 4, 8 tall)
# turned 15 degrees with a teammate starting beside it (PROPS_TEAM), and a kerb a stud high (a step,
# ObstacleStep) that the runs pass over. With nothing swept every run goes through the car; with every prop met
# counted, kerb and all, the runs go round the kerb too. And you alone in cover by a car (5 by 12, 3 tall) lying
# along your way, 0.58 studs off you and angled across it ahead: the Blockcast starts in it and never sees it, so
# without the ray along its middle your run goes through the car's front. --wide adds a pen of three walls 5 tall
# round a team of five (you on the board point), open away from the door: without bendRound's cut a run out of it
# turns back 157 degrees (the turn-back rule).
PROPS = ((-20.0, 0.0, 6.0, 13.0, 5.0, 0.0), (-27.0, -7.0, 4.0, 4.0, 8.0, 15.0), (-13.0, -2.0, 2.0, 10.0, 1.0, 0.0))
COVER = ((-32.771, -3.336, 5.0, 12.0, 3.0, -103.012),)
PEN = ((-24.094, 1.4, 0.8, 12.8, 5.0, 0.0), (-30.094, -4.6, 12.0, 0.8, 5.0, 0.0), (-30.094, 7.4, 12.0, 0.8, 5.0, 0.0))
PROP_FRAMES = (("a car, a stack of crates and a kerb on the way", EXAMPLE_TEAM, 0.0, PROPS, "props", 4),
               ("a car you take cover by", 0.0, 0.0, COVER, None, 1))
WIDE_PROP_FRAMES = (("a pen round it, open away from the door", 315.0, 4.5, PEN, "pen", 5),)
# Past the mast (past_mast_frame), in the default run and --wide: (team bearing, stand, look, hover, the mast's
# shape, the team's layout, team size). By default five huddled round you by a lattice tower, the helicopter
# landed past it: without cornersRound's exits (EXIT_TURNS) a run leaves the huddle 1.18 studs from a teammate.
# --wide adds a small set of review-fidelity's pastboard2 frames (the soft landing filter's hardest case for the
# runs) and three more by a lattice tower (where, before routeRun weighed the plain way round, a run turned back
# round the tower without bendRound's cut; none does now, so the turn-back rule's frame is WIDE_PROP_FRAMES' pen).
PAST_FRAMES = ((120.0, 12.0, 165.0, 4.5, "lattice", "huddle", 5),)
WIDE_PAST_FRAMES = tuple((team, stand, look, hover, shape, layout, n) for team in (0.0, 120.0, 240.0)
                         for stand in (12.0, 18.0) for look in (165.0, 195.0) for hover in (0.0, 4.5)
                         for shape, layout, n in (("lattice", "huddle", 8), (None, "cluster", 8), (None, None, 8))) + (
    (90.0, 18.0, 195.0, 0.0, "lattice", "huddle", 8), (240.0, 15.0, 180.0, 0.0, "lattice", "ring6", 8),
    (300.0, 18.0, 195.0, 0.0, "lattice", "huddle", 8))
WIDE_PROP_SEEDS = (1, 2, 3)  # --wide: wide_props' frames at each of WIDE_BEARINGS and WIDE_BEARING_HOVERS
WIDE_PROP_TEAM = 6
# Round the door's square approaches, (x, z) in the parked helicopter's frame: wide_props keeps its props
# ObstacleClear from these.
DOOR_WAYS = tuple((x, z) for x in (-9.5, -8.85, -7.5, -6.0, -5.1) for z in (-2.45, -1.0, 0.75))
# (hover, team size, check_bodies' step or None) at the example's bearing, by default only (--wide weighs all
# four in full 3D, at WIDE_BODY_STEP): they catch a door seat's sitter sitting before whoever turns within
# DOOR_REACH of its seat is sat, and a climb leaving the take-off point before it is CLEAR_ROOM clear of it;
# and, in full 3D, a walk in past where an earlier sitter turns before that sitter has sat (ENTRY_REACH: an arm
# into a thigh), a sit stepping sideways into line with its seat too soon (SIT_SIDE at 0.7: a shin into the
# Seat Tube), and five at a door hung from, both door sitters too: without one at a time there (HANG_ROOMS)
# a hop leg into an arm, a door sitter not waiting for the climbers or for the other door sitter an arm or a
# leg into an arm, door sitters raising their arms at their sides a hand into the other's leg (0.67-0.88).
BOARD_GUARDS = ((3.01, 3, None), (3.01, 8, None), (0.0, 7, 0.02), (4.0, 7, BODY_STEP), (6.0, 5, BODY_STEP))
# --wide: every team size in full 3D at these door heights too, finer; the
# team every way round at two of them, every layout; and the ground at the
# door dropped away under hovers, kept as the controller's doorFloorOf keeps it.
WIDE_BOARD_HOVERS = (0.0, 1.0, 3.01, 4.51, 5.0)
WIDE_BODY_STEP = 0.02
WIDE_BEARINGS = tuple(k * 45.0 for k in range(8))
WIDE_BEARING_HOVERS = (0.0, 4.5)
WIDE_SCENARIOS = (None, "lens", "in_lens", "moving") + TEAM_LAYOUTS_NAMES
# (Landed with the ground 5 or more studs down right at the door, the run's
# last fifth drops onto it faster than a sprint, as it always has: not here.)
WIDE_DROPS = ((0.0, (1.0, 3.0)), (3.5, (1.0, 3.0, 5.1)), (6.0, (0.5, 1.5, 2.6)))


def board_starts(fr, count, scenario=None):
    """Where a team of `count` stands, you last on the board point: three
    teammates round you (team_starts), then four more, each 3 to 5 studs off
    the others. scenario "lens": the first teammate stands out beyond the
    Boarding camera, so their run would pass through its lens. "in_lens":
    the first stands where the Boarding camera is, so it looks out from
    inside them until they run, and the rest near the door ("near"), so
    they board first. "moving": the first walks away from the
    helicopter at a walk until just before their run would have started, and
    the second toward it. And the team spread other ways, you still on the
    board point: "cluster", 2.8 studs apart round you; "spread", 12 to
    70 studs out across the team's side of the landing zone; "near", 4 to 12
    studs out from the door; "far", on the helicopter's far side from the
    door, so their runs go round its nose or its tail."""
    if scenario in TEAM_LAYOUTS or scenario in RUN_LAYOUTS or str(scenario).startswith("ring"):
        return team_layout(fr, count, scenario)
    if scenario in ("walkers", "probe"):
        cf = parked(fr)
        starts = []
        for row in (WALKERS if scenario == "walkers" else PROBE)[:count - 1]:
            spot = cf * [row[0], 0.0, row[1]]
            spot = [spot[0], fr["board"][1], spot[2]]
            if len(row) == 2:
                starts.append(spot)
                continue
            way = cf.axis([row[2], 0.0, row[3]])

            def walking(t, s=spot, d=way, t0=row[4], spell=row[5], pace=row[6]):
                return add(s, mul(d, pace * min(max(t - t0, 0.0), spell)))

            starts.append(walking)
        return starts + [list(fr["board"])]
    base = team_starts(fr)[:3]
    more = [add(fr["board"], [3.5, 0.0, -2.5]), add(base[0], [-3.0, 0.0, 1.0]), add(base[1], [3.0, 0.0, 1.0]),
            add(base[2], [0.0, 0.0, 3.0])]
    starts = (base + more)[:count - 1] + [list(fr["board"])]
    if scenario == "lens" and count > 1:
        lens = boarding_view(fr)[0]
        out = flat(sub(lens, door_ground(fr)))
        starts[0] = add([lens[0], fr["board"][1], lens[2]], mul(out, 6))
    if scenario == "in_lens" and count > 1:
        # The rest near the door, so this one boards late, the camera in them.
        starts = team_layout(fr, count, "near")
        lens = boarding_view(fr)[0]
        starts[0] = add([lens[0], fr["board"][1], lens[2]], mul(flat(sub(lens, door_ground(fr))), 0.3))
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


# The figure: an R15 block avatar, its root 3 over its feet (ROOT_HEIGHT): a
# torso 2 x 2 x 1, a head 1.25 across, limbs 0.95 thick and 2 long, the arms
# hung from shoulders 0.9 over the root and 1.45 out, x across, -z forward.
# Standing, running and in a hop ("jump": no clip, the arms down) the limbs
# hang straight; walking and turning they swing 12 degrees (the walk clip's
# swing is not read here: Studio should confirm it; at 25 degrees the
# default frames do not pass). "sit": thighs level, shins plumb, the arms
# forward, its knees coming up as the clip comes in (SIT_FADE). "gun":
# standing or running with its gun held up (body_of), the hold clip's right
# arm out level and in its hand the biggest gun, GUN_AHEAD past the hand and
# GUN_BACK behind it, until its stow ends (gun_out: StowFade after the
# moment set_stows finds, sooner where the gun would meet anybody). "reach":
# a hop's figure with the avatars' arms as reach_at has them, weighed
# anywhere within REACH_SLACK of that every REACH_SAMPLE (body_obbs), each
# split into an arm and the HAND at its end.
GUN_AHEAD = 4.7  # studs the biggest gun (the marksman rifle) reaches past the hand, its barrel...
GUN_BACK = 2.4  # ...and its stock behind it
HAND = 0.3  # the end of an arm that is its hand
# The reaching arms are the avatars', not the figure's: each turned about the top of the arm (the controller's
# shoulder pivot), out and up from the root, for an R6 avatar (exact: its shoulders' C0 * C1:Inverse() and its
# 2-stud arms) and an R15 block one (0.954 up), each arm 2 long and REACH_HALF either side of its line; weighed
# as the box round both rigs' arms (reach_arms). REACH_SLACK is what is left for proportions neither has
# (about a third of a stud at the hand): at 15 the R6 hand goes 0.06 into the Sliding Door as the arms come
# down at a door just hung from (past TOL), and with ReachTilt at 15 as well, 0.15 into the Door Rail as a
# door seat's sitter hangs (past GRIP). (The box round both rigs is a little bigger than either: at ReachTilt
# 15, within 10 degrees, each rig's own hand stays inside TOL, 0.04 into the Sliding Door, and the box's 0.06.)
REACH_TOPS = ((1.5, 1.0), (1.5, 0.954))
REACH_HALF = 0.5
REACH_SLACK = 10.0  # degrees either side of where the shoulders are set that the arms are weighed at
REACH_SAMPLE = 7.5  # degrees between the arms weighed across that
# A sit's clip comes in over setPose's fade, the clip before it going out over the same, so its knees come up
# over that rather than at once (rising_legs). Weighed raised at once, a sitter's thigh went 0.30 into a passer's
# swinging arm (past BRUSH) in the hundredth of a second after it started to sit back, the clip a fifteenth in.
SIT_FADE = 0.15


def figure_rows(pose):
    """The figure's boxes in `pose` (see above), in the root's own frame:
    (what, centre, half sizes) each; walking and turning, the limbs swung 12
    degrees; "reach", a hop's figure but its arms (body_obbs adds them)."""
    if pose == "sit":
        rows = [("Torso", (0.0, 0.0, 0.0), (1.0, 1.0, 0.5)), ("Head", (0.0, 1.75, 0.0), (0.625, 0.625, 0.625))]
        for x in (-0.5, 0.5):
            rows += [("Thigh", (x, -1.0, -0.8), (0.475, 0.475, 1.0)), ("Shin", (x, -2.2, -1.6), (0.475, 1.0, 0.475))]
        rows += [("Arm", (x, -0.2, -0.6), (0.475, 0.475, 0.95)) for x in (-1.45, 1.45)]
        return rows
    if pose == "gun":
        rows = [row for row in figure_rows("run") if not (row[0] == "Arm" and row[1][0] > 0)]
        rows.append(("Arm", (1.45, 0.9, -1.0), (0.475, 0.475, 1.0)))
        grip = -2.0 + HAND / 2
        rows.append(("Gun", (1.45, 0.875, grip + (GUN_BACK - GUN_AHEAD) / 2), (0.25, 0.475, (GUN_AHEAD + GUN_BACK) / 2)))
        return rows
    if pose == "reach":
        return [row for row in figure_rows("jump") if row[0] != "Arm"]
    swing = math.radians(12 if pose in ("walk", "turn") else 0)
    rows = [("Torso", (0.0, 0.0, 0.0), (1.0, 1.0, 0.5)), ("Head", (0.0, 1.75, 0.0), (0.625, 0.625, 0.625))]
    for x, a, top, what in ((-0.5, swing, -1.0, "Leg"), (0.5, -swing, -1.0, "Leg"), (-1.45, -swing, 0.9, "Arm"),
                            (1.45, swing, 0.9, "Arm")):
        c, s = math.cos(a), math.sin(a)
        rows.append((what, (x, top - c, -s), (0.475, abs(c) + 0.475 * abs(s), abs(s) + 0.475 * abs(c))))
    return rows


FIGURE = {pose: figure_rows(pose) for pose in ("sit", "walk", "turn", "stand", "run", "jump", "gun", "reach")}


def rising_legs(w):
    """The sit's legs w of the way through its clip's fade in (SIT_FADE), in
    the root's own frame, as reach_arms has the arms: each thigh hinged at
    the hip, raised 90 w degrees from hanging, give or take what is left of
    the walk's swing ((1 - w) 12 degrees, each leg its own way), the shin
    hanging plumb from the knee (rows, for the floor to stop). Raised all
    the way, the sit's figure's."""
    limbs, rows = [], []
    for x, sign in ((-0.5, 1), (0.5, -1)):
        phi = math.radians(90 * w + sign * 12 * (1 - w))
        c, s = math.cos(phi), math.sin(phi)
        limbs.append(("Thigh", (x, -1.0 - 0.8 * c, -0.8 * s), ((1.0, 0.0, 0.0), (0.0, s, -c), (0.0, c, s)),
                      (0.475, 0.475, 1.0)))
        rows.append(("Shin", (x, -2.2 - 1.6 * c, -1.6 * s), (0.475, 1.0, 0.475)))
    return limbs, rows


def sit_from(plan):
    """When a boarder's sit clip comes in: SIT_POSE through a door sitter's
    hop back onto its seat, as a seat sitter's turn ends."""
    for stage in plan["climb"]:
        if stage["kind"] == "sithop":
            return stage["t0"] + (stage["t1"] - stage["t0"]) * SIT_POSE
    return plan["turn_end"]


def reach_arms(path, toward, plane=0.0, slack=None):
    """The arms of the "reach" figure in the root's own frame, as the
    controller sets the shoulders for reach_at's (path, toward, plane):
    raised min(path, 180) degrees in a plane turned `plane` round from out
    at the sides toward the front, then leant max(path - 180, 0) toward the
    hull (forward for toward 1), about the top of each arm (REACH_TOPS: the
    box round an R6 avatar's and an R15 one's); every REACH_SAMPLE within
    `slack` (REACH_SLACK unless told: the storyboard draws them at 0, as
    set) of path. (what, centre, axes, half sizes) each, an arm and its
    hand."""
    out = []
    slack = REACH_SLACK if slack is None else slack
    (x0, y0), (x1, y1) = REACH_TOPS
    tx, ty, gx, gy = (x0 + x1) / 2, (y0 + y1) / 2, x0 - x1, y0 - y1
    top = 180.0 + CUT["ReachTilt"] + slack
    lo, hi = max(0.0, path - slack), min(top, path + slack)
    k = 0
    while True:
        a = min(hi, lo + k * REACH_SAMPLE)
        raise_, lean = math.radians(min(a, 180.0)), math.radians(max(a - 180.0, 0.0)) * toward
        cl, sl = math.cos(-lean), math.sin(-lean)
        for side in (-1, 1):
            cr, sr = math.cos(side * raise_), math.sin(side * raise_)
            cp, sp = math.cos(side * math.radians(plane)), math.sin(side * math.radians(plane))
            # Raised about the root's z turned round its y toward the front, then leant about its x:
            # Rx(-lean) * Ry(side * plane) * Rz(side * raise) * Ry(-side * plane), its rows n0, n1, n2 before
            # the lean.
            n0 = (cp * cp * cr + sp * sp, -cp * sr, cp * sp * (1 - cr))
            n1 = (sr * cp, cr, -sr * sp)
            n2 = (cp * sp * (1 - cr), sp * sr, sp * sp * cr + cp * cp)
            m1 = tuple(cl * n1[j] - sl * n2[j] for j in range(3))
            m2 = tuple(sl * n1[j] + cl * n2[j] for j in range(3))
            axes = ((n0[0], m1[0], m2[0]), (n0[1], m1[1], m2[1]), (n0[2], m1[2], m2[2]))
            down = (-n0[1], -m1[1], -m2[1])
            # The box round both rigs' arms: the one from between their tops, grown along each of its axes by
            # half how far apart the tops lie along it.
            grow = [abs(gx * side * axes[j][0] + gy * axes[j][1]) / 2 for j in range(3)]
            for what, mid, half in (("Arm", (2.0 - HAND) / 2, (2.0 - HAND) / 2), ("Hand", 2.0 - HAND / 2, HAND / 2)):
                centre = (side * tx + down[0] * mid, ty + down[1] * mid, down[2] * mid)
                out.append((what, centre, axes, (REACH_HALF + grow[0], half + grow[1], REACH_HALF + grow[2])))
        if a >= hi:
            return out
        k += 1


# A door seat's sitter's outer arm on the built-in helicopter, folded in as it sits (CutsceneController): the sit
# figure's arm turned in about the forward axis through the shoulder joint's own origin (FOLD_JOINT, an R15 block
# avatar's: its UpperTorso 0.2 up from the root, the joint 0.563 up that, at its side), until the figure's forearm
# lies on its thigh (FoldDegrees; a real R15 arm's elbow and most of its forearm end inside the torso), eased in
# over FoldSeconds from the moment it sits (sit_from), as the controller turns that joint (StandInJoints) on
# top of the sit clip. Folded, it keeps more than a tenth of a stud clear of the hull's skin, at rest and through the hop back. An
# R6 avatar, whose sit holds its arms out level, lowers that arm to hang at its side instead, behind the door's
# post, which the figure does not draw. What stays beside the body either way (the R6 arm, or the R15 upper arm's
# shoulder, which the fold swings out past the torso's side) would slide into the door's post from outside while
# the hop back carries the sitter in, so the controller hides the arm then: out over FoldSeconds from the sit, and
# back over FoldSeconds once the hop has landed (its sithop's t1). Wholly hidden in between, the figure leaves it
# off there (fold_at).
FOLD_JOINT = (1.0, 0.763)


def fold_arm(side, frac):
    """The sit figure's outer arm (`side`, door_outer's) folded `frac` of
    the way in (FOLD_JOINT, FoldDegrees), in the root's own frame: (what,
    centre, axes, half sizes), as reach_arms gives the reaching arms."""
    _, (x, y, z), half = next(row for row in FIGURE["sit"] if row[0] == "Arm" and row[1][0] * side > 0)
    a = -side * math.radians(CUT["FoldDegrees"]) * frac
    c, s = math.cos(a), math.sin(a)
    jx, jy = side * FOLD_JOINT[0], FOLD_JOINT[1]
    dx, dy = x - jx, y - jy
    return "Arm", (jx + c * dx - s * dy, jy + s * dx + c * dy, z), ((c, s, 0.0), (-s, c, 0.0), (0.0, 0.0, 1.0)), half


def fold_at(plan, t):
    """How far a door seat's sitter's outer arm is folded in at t (fold_arm):
    (door_outer's side, 0 to 1), or None for anybody else; (side, None)
    while the controller has that arm wholly hidden, from FoldSeconds into
    the sit until its hop back lands (FOLD_JOINT)."""
    side = plan.get("outer")
    if not side:
        return None
    since = t - sit_from(plan)
    landed = next(stage["t1"] for stage in plan["climb"] if stage["kind"] == "sithop")
    if since >= CUT["FoldSeconds"] and t <= landed:
        return side, None
    return side, smooth(since / CUT["FoldSeconds"])


TEAM_LAYOUTS = TEAM_LAYOUTS_NAMES
# team_layout's teams for the runs' own frames (RUN_FRAMES): in a ring that many studs round the radio mast's
# foot, round you 3.5 studs out ("huddle"), and by the airframe's nose and tail (CORNERS: (x, z) in the
# helicopter's frame); and PROP_FRAMES' team ("props", PROPS_TEAM likewise), one beside the crates, and
# WIDE_PROP_FRAMES' ("pen", PEN_TEAM likewise), in the pen with you.
RUN_LAYOUTS = ("ring3", "ring6", "ring8", "huddle", "corners", "props", "pen")
CORNERS = ((-5.68, 22.72), (5.18, 19.22), (2.54, -18.36), (-5.96, -16.46))
PROPS_TEAM = ((-36.19, 2.73), (-29.5, -5.0), (-38.71, -3.5))
PEN_TEAM = ((-26.675, -1.095), (-33.308, 1.912), (-30.475, 3.997), (-27.933, 2.923))
# board_starts' "walkers": (x, z) in the helicopter's frame, and for one who walks, the way (x, z), from when,
# for how long and how fast.
WALKERS = ((12.867, -2.506), (31.481, -21.365), (23.603, -23.794), (12.194, 24.666), (-24.103, 8.813),
           (57.939, 11.108, 0.9573, 0.289, 17.0, 1.081, 10.028), (10.669, -2.959))
# board_starts' "probe" (as WALKERS): one on the far side whose way is short enough at the soonest a run could
# start (RunLongest before its time) to start within the usual window, who then walks off (R-verify's
# probe_edge.py, its worst): planned only once there and again from the usual window on (not on while they move,
# RunWatch), their run would be quicker than SPRINT_MAX (27.1 studs/s here; 27.6 at 1/240 s).
PROBE = ((30.987, 25.085, 0.8679, -0.4968, 15.170, 1.0873, 12.717),)
CLUSTER = ((2.8, 0.0), (-2.8, 0.0), (0.0, 2.8), (0.0, -2.8), (2.8, 2.8), (-2.8, 2.8), (2.8, -2.8))
SPREAD = ((12, -80), (20, 55), (30, -35), (42, 10), (52, 80), (62, -60), (70, 30))  # (studs out, degrees round)
NEAR = ((4, -40), (6, 30), (8, -75), (10, 60), (5, 85), (12, 0), (7, -10))  # off the door, (studs, degrees)
FAR = ((9, -8), (12, 2), (9, 14), (15, -14), (11, 22), (18, 6), (14, -20))  # off the far side, (studs, z)


def team_layout(fr, count, layout):
    """board_starts' spread teams (TEAM_LAYOUTS): count - 1 teammates, then
    you on the board point."""
    lz, cf = fr["lz"], parked(fr)
    ground = fr["board"][1]
    out = flat(sub(fr["board"], lz))
    door = door_ground(fr)
    side = flat(cf.axis([-1.0, 0.0, 0.0]))
    starts = []
    for k in range(count - 1):
        if layout == "cluster":
            dx, dz = CLUSTER[k]
            spot = add(fr["board"], [dx, 0.0, dz])
        elif layout == "spread":
            r, a = SPREAD[k]
            spot = add(lz, mul(rotate_y(out, a), r))
        elif layout == "near":
            r, a = NEAR[k]
            spot = add(door, mul(rotate_y(side, a), r))
        elif layout.startswith("ring"):
            r, a = float(layout[4:]), math.radians(k * 360 / 7 + 13)
            spot = [fr["beaconFoot"][0] + r * math.cos(a), 0.0, fr["beaconFoot"][2] + r * math.sin(a)]
        elif layout == "huddle":
            a = math.radians(k * 360 / 7)
            spot = [fr["board"][0] + 3.5 * math.cos(a), 0.0, fr["board"][2] + 3.5 * math.sin(a)]
        elif layout == "corners":
            spot = cf * [CORNERS[k][0], 0.0, CORNERS[k][1]]
        elif layout == "props":
            spot = cf * [PROPS_TEAM[k][0], 0.0, PROPS_TEAM[k][1]]
        elif layout == "pen":
            spot = cf * [PEN_TEAM[k][0], 0.0, PEN_TEAM[k][1]]
        else:
            r, z = FAR[k]
            spot = cf * [CUT["FootClear"] + 4.0 + r, 0.0, z]
        starts.append([spot[0], ground, spot[2]])
    return starts + [list(fr["board"])]


def pose_boxes(root, pose, floor=None):
    """The figure's boxes in `pose` at `root` (turned about the vertical only):
    (centre, x axis and z axis flat, half sizes, what)."""
    rows = FIGURE[pose]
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


def obb(centre, axes, half):
    """A box for the 3D rules: its centre, its three axes, its half sizes and
    the half sizes of the upright box round it."""
    (a0, a1, a2), (h0, h1, h2) = axes, half
    ext = (abs(a0[0]) * h0 + abs(a1[0]) * h1 + abs(a2[0]) * h2, abs(a0[1]) * h0 + abs(a1[1]) * h1 + abs(a2[1]) * h2,
           abs(a0[2]) * h0 + abs(a1[2]) * h1 + abs(a2[2]) * h2)
    return tuple(centre), (tuple(a0), tuple(a1), tuple(a2)), tuple(half), ext


def obb_depth(a, b, allowed=0.0):
    """How deep two boxes overlap (the least move that parts them, over the
    separating axes), if deeper than `allowed`; else 0. Each world axis's
    overlap bounds it, so most pairs stop there."""
    ca, ua, ea, xa = a
    cb, ub, eb, xb = b
    d = (cb[0] - ca[0], cb[1] - ca[1], cb[2] - ca[2])
    best = math.inf
    for i in range(3):
        o = xa[i] + xb[i] - abs(d[i])
        if o <= allowed:
            return 0.0
        best = min(best, o)
    r = [[ua[i][0] * ub[j][0] + ua[i][1] * ub[j][1] + ua[i][2] * ub[j][2] for j in range(3)] for i in range(3)]
    q = [[abs(r[i][j]) for j in range(3)] for i in range(3)]
    t = [d[0] * ua[i][0] + d[1] * ua[i][1] + d[2] * ua[i][2] for i in range(3)]
    for i in range(3):
        o = ea[i] + eb[0] * q[i][0] + eb[1] * q[i][1] + eb[2] * q[i][2] - abs(t[i])
        if o <= allowed:
            return 0.0
        best = min(best, o)
    for j in range(3):
        o = ea[0] * q[0][j] + ea[1] * q[1][j] + ea[2] * q[2][j] + eb[j] - abs(t[0] * r[0][j] + t[1] * r[1][j]
                                                                            + t[2] * r[2][j])
        if o <= allowed:
            return 0.0
        best = min(best, o)
    for i in range(3):
        i1, i2 = (i + 1) % 3, (i + 2) % 3
        for j in range(3):
            n = 1.0 - r[i][j] * r[i][j]
            if n < 1e-10:
                continue
            j1, j2 = (j + 1) % 3, (j + 2) % 3
            o = (ea[i1] * q[i2][j] + ea[i2] * q[i1][j] + eb[j1] * q[i][j2] + eb[j2] * q[i][j1]
                 - abs(t[i2] * r[i1][j] - t[i1] * r[i2][j])) / math.sqrt(n)
            if o <= allowed:
                return 0.0
            best = min(best, o)
    return best


def shape_depth(a, b, allowed=0.0):
    """obb_depth between two shapes of one or two boxes each (an octagon, a
    rounded head): the lesser depth over their boxes."""
    best = math.inf
    for x in a:
        for y in b:
            dep = obb_depth(x, y, allowed)
            if dep <= 0.0:
                return 0.0
            best = min(best, dep)
    return best


def _upright(box):
    """The upright box round an obb(): (low corner, high corner)."""
    c, x = box[0], box[3]
    return (c[0] - x[0], c[1] - x[1], c[2] - x[2]), (c[0] + x[0], c[1] + x[1], c[2] + x[2])


def air_parts(heli_kit, region=BODY_REGION):
    """The airframe's parts the 3D rules weigh: every one that can be seen
    within `region` (in the helicopter's frame), as (name, boxes, low, high):
    a cylinder two boxes crossed about its length, a ball a cube."""
    out = []
    c45 = math.cos(math.pi / 4)
    for row in heli_kit.parts:
        if (row.get("transparency") or 0) >= 0.99:
            continue
        cf = row["cf"]
        sx, sy, sz = row["size"]
        axes = tuple((cf.R[0][j], cf.R[1][j], cf.R[2][j]) for j in range(3))
        shape = row.get("shape")
        if shape == "Cylinder":
            r = min(sy, sz) / 2
            y2 = tuple((axes[1][k] + axes[2][k]) * c45 for k in range(3))
            z2 = tuple((axes[2][k] - axes[1][k]) * c45 for k in range(3))
            boxes = [obb(cf.p, axes, (sx / 2, r, r)), obb(cf.p, (axes[0], y2, z2), (sx / 2, r, r))]
        elif shape == "Ball":
            r = min(sx, sy, sz) / 2
            boxes = [obb(cf.p, axes, (r, r, r))]
        else:
            boxes = [obb(cf.p, axes, (sx / 2, sy / 2, sz / 2))]
        lo, hi = _upright(boxes[0])
        if any(hi[k] < region[k][0] or lo[k] > region[k][1] for k in range(3)):
            continue
        out.append((row["name"], boxes, lo, hi))
    return out


def body_obbs(root, pose, floor=None, reach=None, rising=None, fold=None):
    """The figure in full 3D at `root` (its whole rotation, a lean's pitch
    too): (what, boxes, low, high) each. Legs standing, walking or running
    stop at the soles; a sitter's shins at `floor`; the head is two boxes
    crossed about the vertical (rounded); "reach", the arms reach_arms has
    for reach_at's `reach` (path, toward); a sit `rising` of the way into
    its clip, the legs rising_legs has; and with `fold` (fold_at's side
    and how far) that arm folded in as fold_arm has it, or left off where
    how far is None, the doorsit body of a door seat's sitter, whose outer
    arm the controller folds, and hides through its hop back."""
    R, p = root.R, root.p
    axes = ((R[0][0], R[1][0], R[2][0]), (R[0][1], R[1][1], R[2][1]), (R[0][2], R[1][2], R[2][2]))
    out = []
    limbs, rows = rising_legs(rising) if rising is not None else ((), ())
    if pose == "reach":
        limbs = reach_arms(*reach)
    if fold and fold[1] is not None:
        limbs = list(limbs) + [fold_arm(*fold)]
    # The transforms and obb() unrolled (the same sums in the same order, the same answer).
    (r00, r01, r02), (r10, r11, r12), (r20, r21, r22) = R
    p0, p1, p2 = p
    for what, c, a, half in limbs:
        c0, c1, c2 = c
        centre = [r00 * c0 + r01 * c1 + r02 * c2 + p0, r10 * c0 + r11 * c1 + r12 * c2 + p1,
                  r20 * c0 + r21 * c1 + r22 * c2 + p2]
        box = obb(centre, tuple((r00 * v0 + r01 * v1 + r02 * v2, r10 * v0 + r11 * v1 + r12 * v2,
                                 r20 * v0 + r21 * v1 + r22 * v2) for v0, v1, v2 in a), half)
        lo, hi = _upright(box)
        out.append((what, [box], lo, hi))
    c45 = math.cos(math.pi / 4)
    figure = _figure_rows(pose)
    if rows:
        figure = [row for row in figure if row[0] not in ("Thigh", "Shin")] + [
            (what, c[0], c[1], c[2], h) for what, c, h in rows]
    if fold:
        figure = [row for row in figure if not (row[0] == "Arm" and row[1] * fold[0] > 0)]
    e00, e01, e02, e10, e11, e12, e20, e21, e22 = (abs(r00), abs(r01), abs(r02), abs(r10), abs(r11), abs(r12),
                                                   abs(r20), abs(r21), abs(r22))
    for what, x, cy, z, half in figure:
        centre = [r00 * x + r01 * cy + r02 * z + p0, r10 * x + r11 * cy + r12 * z + p1, r20 * x + r21 * cy + r22 * z + p2]
        if what == "Shin" and floor is not None and centre[1] - half[1] < floor:
            bottom, top = floor, centre[1] + half[1]
            centre[1] = (bottom + top) / 2
            half = (half[0], max((top - bottom) / 2, 0.01), half[2])
        h0, h1, h2 = half
        c = (centre[0], centre[1], centre[2])
        ext = (e00 * h0 + e01 * h1 + e02 * h2, e10 * h0 + e11 * h1 + e12 * h2, e20 * h0 + e21 * h1 + e22 * h2)
        boxes = [(c, axes, half, ext)]
        if what == "Head":
            x2 = tuple((axes[0][k] + axes[2][k]) * c45 for k in range(3))
            z2 = tuple((axes[2][k] - axes[0][k]) * c45 for k in range(3))
            boxes.append(obb(centre, (x2, axes[1], z2), half))
        out.append((what, boxes, (c[0] - ext[0], c[1] - ext[1], c[2] - ext[2]),
                    (c[0] + ext[0], c[1] + ext[1], c[2] + ext[2])))
    return out


_FIGURE_ROWS = {}


def _figure_rows(pose):
    """FIGURE[pose] as body_obbs weighs it, worked out once a pose: (what,
    x, y, z, half sizes) each, legs standing, walking or running stopped at
    the soles."""
    rows = _FIGURE_ROWS.get(pose)
    if rows is None:
        rows = []
        for what, c, h in FIGURE[pose]:
            cy, hy = c[1], h[1]
            if what == "Leg" and pose not in ("jump", "reach"):
                bottom, top = max(cy - hy, -ROOT_HEIGHT), cy + hy
                cy, hy = (bottom + top) / 2, (top - bottom) / 2
            rows.append((what, c[0], cy, c[2], (h[0], hy, h[2])))
        _FIGURE_ROWS[pose] = rows
    return rows


def body_of(plan, t, root, pose, floor=None):
    """A boarder's figure at t in full 3D (body_obbs): holding its gun up
    until its stow is done (gun_out), its arms reaching up through a high
    door's climb (reach_at), its knees coming up as it starts to sit
    (rising_legs, through SIT_FADE), and a door seat's sitter's outer arm
    folding in from the moment it sits, left off while its hop back has it
    hidden (the doorsit body: fold_at)."""
    if pose in ("stand", "run") and gun_out(plan, t):
        return body_obbs(root, "gun", floor)
    if pose == "reach":
        return body_obbs(root, pose, floor, reach_at(plan, t))
    if pose == "sit":
        fold = fold_at(plan, t)
        since = t - sit_from(plan)
        if 0.0 <= since < SIT_FADE:
            return body_obbs(root, pose, floor, rising=since / SIT_FADE, fold=fold)
        return body_obbs(root, pose, floor, fold=fold)
    return body_obbs(root, pose, floor)


def _meets(lo_a, hi_a, lo_b, hi_b, allowed=0.0):
    """Whether two upright boxes overlap by more than `allowed` every way."""
    for i in (0, 1, 2):
        h = hi_a[i] if hi_a[i] < hi_b[i] else hi_b[i]
        lo = lo_a[i] if lo_a[i] > lo_b[i] else lo_b[i]
        if h - lo <= allowed:
            return False
    return True


AIR_CELL = 2.0  # studs: the plan-view grid the airframe's parts are found by


def air_grid(parts):
    """The airframe's parts by the AIR_CELL squares (x, z) their upright
    boxes cover: {(i, k): [part, ...]}."""
    grid = {}
    for part in parts:
        lo, hi = part[2], part[3]
        for i in range(math.floor(lo[0] / AIR_CELL), math.floor(hi[0] / AIR_CELL) + 1):
            for k in range(math.floor(lo[2] / AIR_CELL), math.floor(hi[2] / AIR_CELL) + 1):
                grid.setdefault((i, k), []).append(part)
    return grid


def against_air(body, grid, allowance):
    """{part name: (depth, what)} for each part a body goes into by more than
    allowance(what, name) allows (the deepest of its boxes); the parts found
    by air_grid's squares."""
    lo, hi = body[0][2], body[0][3]
    blo, bhi = [lo[0], lo[1], lo[2]], [hi[0], hi[1], hi[2]]
    for e in body:
        lo, hi = e[2], e[3]
        for i in (0, 1, 2):
            if lo[i] < blo[i]:
                blo[i] = lo[i]
            if hi[i] > bhi[i]:
                bhi[i] = hi[i]
    near = {}
    for i in range(math.floor(blo[0] / AIR_CELL), math.floor(bhi[0] / AIR_CELL) + 1):
        for k in range(math.floor(blo[2] / AIR_CELL), math.floor(bhi[2] / AIR_CELL) + 1):
            for part in grid.get((i, k), ()):
                near[id(part)] = part
    hits = {}
    for name, pboxes, plo, phi in near.values():
        if not _meets(blo, bhi, plo, phi):
            continue
        for what, boxes, lo, hi in body:
            # (Every allowance is 0 or more: a box not reaching the part's at all is passed over first.)
            if (lo[0] >= phi[0] or plo[0] >= hi[0] or lo[1] >= phi[1] or plo[1] >= hi[1] or lo[2] >= phi[2]
                    or plo[2] >= hi[2]):
                continue
            allowed = allowance(what, name)
            if not _meets(lo, hi, plo, phi, allowed):
                continue
            dep = shape_depth(boxes, pboxes, allowed)
            if dep > 0.0 and (name not in hits or dep > hits[name][0]):
                hits[name] = (dep, what)
    return hits


def between_bodies(a, b, allowance):
    """The deepest overlap of two bodies past what allowance(what a, what b)
    allows: (depth, what a, what b, depth over); (0, None, None, 0) if none."""
    best = (0.0, None, None, 0.0)
    for wa, xa, loa, hia in a:
        for wb, xb, lob, hib in b:
            allowed = allowance(wa, wb)
            if not _meets(loa, hia, lob, hib, allowed):
                continue
            dep = shape_depth(xa, xb, allowed)
            if dep > 0.0 and dep - allowed > best[3]:
                best = (dep, wa, wb, dep - allowed)
    return best


def door_geometry(heli_kit):
    """From the model: the hull's band at the door (x), the sill's top, the
    door's top (the lintel's underside) and its band, the benches' pans, and
    the airframe's parts near the door and the cabin for the 3D rules
    (air_parts), all in the helicopter's frame."""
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
    return {"hull_x": hull_x, "sill_top": door_rest[1] + 0.1, "lintel": lintel, "pans": pans,
            "air": air_grid(air_parts(heli_kit)), "foot": footprint_of(heli_kit)}


def check_boarding(fr, centre, plans, geometry):
    """The boarding's rules for one frame: everybody placed, no hop higher
    than HopMaxRise, feet over the sill and the head under the door's top
    while crossing the hull, nobody faster than SPRINT_MAX (but where a
    stand-in appears RunFromMax off its body), no two roots nearer than ROOM
    outside the hull (two whose bodies stood nearer than that as the first of
    them set off, no nearer than they stood, by START_SLACK, until they are
    ROOM apart), no run within LensClear
    of the Boarding camera nor within FootClear of the airframe's footprint
    before its last ApproachRun nor within MastRunClear of the radio mast's
    foot (its parts as they are, however far out) nor within PROP_ROOM of a
    prop too tall to step onto (one that starts nearer, no nearer than it
    starts), no run going round a step it could take (ObstacleStep) nor
    turning back on itself (TURN_BACK), each stand-in appearing on its body
    (clamp_start), nobody shown with the Boarding camera's lens in them
    (lens_fade), each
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
                elif pose in ("jump", "reach"):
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
    # Each stand-in appears where its body stands as its run starts (or, for
    # a body beyond RunFromMax, that far out toward it): never on a way
    # planned from where it stood earlier.
    for plan in plans:
        if math.isfinite(plan["run_from"]):
            body = clamp_start(plan["live"](plan["run_from"]), plan["take_world"])
            off = flat_distance(plan["path"][0], body)
            if off > 0.05:
                problems.append("boarder %d's stand-in appears %.2f studs from its body at t=%.2f"
                                % (plan["index"], off, plan["run_from"]))
    lens = boarding_view(fr)[0]
    eye = camera(a, fr, False, parked(fr) * centre)[0]  # the Boarding camera stands still
    core = mast_core(fr, mast_footprint(fr, math.inf))  # the mast's parts as they are, however far out
    if core is not None:
        core = (inverse(core[0]), core[1])
    mast_least = {}  # how near each run may come to the mast's foot, worked out once
    props = [(inverse(cf), rect) for cf, rect, tall in fr.get("obstacles", ()) if tall > CUT["ObstacleStep"]]
    prop_least = {}  # and to each prop it could not step onto
    for plan in plans:
        # A step a run could take is run over, never gone round.
        for cf, rect, tall in plan.get("blockers", ()):
            if tall <= CUT["ObstacleStep"]:
                problems.append("boarder %d goes round a step %.2f studs high it could take"
                                % (plan["index"], tall))
        # No run turns back on itself: no corner sharper than TURN_BACK
        # between legs of TURN_LEG or more (but the one into the square
        # approach, where one waiting by the door steps out to it).
        path = plan.get("path") or ()
        for i in range(1, len(path) - 2):
            ux, uz = path[i][0] - path[i - 1][0], path[i][2] - path[i - 1][2]
            wx, wz = path[i + 1][0] - path[i][0], path[i + 1][2] - path[i][2]
            lu, lw = math.hypot(ux, uz), math.hypot(wx, wz)
            if lu >= TURN_LEG and lw >= TURN_LEG:
                turn = math.degrees(math.acos(max(-1.0, min(1.0, (ux * wx + uz * wz) / (lu * lw)))))
                if turn > TURN_BACK:
                    problems.append("boarder %d's run turns back %.0f degrees at (%.2f, %.2f)"
                                    % (plan["index"], turn, path[i][0], path[i][2]))
                    break
    out_of_lens, out_of_foot = set(), set()
    room_least = {}  # how near each pair may come outside the hull, worked out once
    room_low = {}  # the nearest each pair comes past that: the one reported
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
            # RunFromMax out: no move. Anybody nearer starts where they stand.
            appears = t - BOARD_STEP < plan["run_from"] and flat_distance(
                plan["live"](plan["run_from"]), plan["take_world"]) > CUT["RunFromMax"]
            if not waiting and not appears and plan["index"] in last:
                was = last[plan["index"]]
                dx, dy, dz = root.p[0] - was[0], root.p[1] - was[1], root.p[2] - was[2]
                speed = math.sqrt(dx * dx + dy * dy + dz * dz) / BOARD_STEP
                if speed > SPRINT_MAX:
                    worst.setdefault(("speed", plan["index"]), "boarder %d moves at %.1f studs/s at t=%.2f (the most"
                                     " is %.1f)" % (plan["index"], speed, t, SPRINT_MAX))
            last[plan["index"]] = root.p
            if plan["run_from"] <= t < plan["at"]:
                gap = math.hypot(root.p[0] - lens[0], root.p[2] - lens[2])
                started_in = flat_distance(plan["from"], lens) < CUT["LensClear"] - 0.05
                if gap >= CUT["LensClear"] - 0.05:
                    out_of_lens.add(plan["index"])
                elif not started_in or plan["index"] in out_of_lens:
                    # (A run that starts where the camera stands is let get out of its way.)
                    worst.setdefault(("lens", plan["index"]), "boarder %d runs %.2f studs from the Boarding camera at"
                                     " t=%.2f (LensClear %.1f)" % (plan["index"], gap, t, CUT["LensClear"]))
                # FootClear round the airframe's footprint, but for the last
                # ApproachRun in at the door (and out of it, from a start in it).
                gap = foot_gap(geometry["foot"], _point(inv_still, root.p))
                if gap >= CUT["FootClear"] - 0.05:
                    out_of_foot.add(plan["index"])
                elif (1 - run_ease(clamp01((t - plan["run_from"]) / plan["run_time"]))) * path_length(plan["path"]) \
                        > CUT["ApproachRun"] + 0.05 and (
                        plan["index"] in out_of_foot
                        or foot_gap(geometry["foot"], _point(inv_still, plan["from"])) >= CUT["FootClear"] - 0.05):
                    worst.setdefault(("foot", plan["index"]), "boarder %d runs %.2f studs from the helicopter's"
                                     " footprint at t=%.2f (FootClear %g)" % (plan["index"], gap, t, CUT["FootClear"]))
                # MastRunClear round the radio mast's foot, or, for a run that
                # starts nearer, no nearer than it starts (by START_SLACK).
                if core is not None:
                    gap = foot_gap(core[1], _point(core[0], root.p))
                    if plan["index"] not in mast_least:
                        start = foot_gap(core[1], _point(core[0], plan["from"]))
                        mast_least[plan["index"]] = min(CUT["MastRunClear"], start - START_SLACK)
                    if gap < mast_least[plan["index"]] - 0.01:
                        worst.setdefault(("mast", plan["index"]), "boarder %d runs %.2f studs from the radio mast's"
                                         " foot at t=%.2f (MastRunClear %g)" % (plan["index"], gap, t,
                                                                                CUT["MastRunClear"]))
                # PROP_ROOM round every prop too tall to step onto, or, for a
                # run that starts nearer, no nearer than it starts.
                for k, (inv_prop, rect) in enumerate(props):
                    gap = foot_gap(rect, _point(inv_prop, root.p))
                    if (plan["index"], k) not in prop_least:
                        start = foot_gap(rect, _point(inv_prop, plan["from"]))
                        prop_least[(plan["index"], k)] = min(PROP_ROOM, start - START_SLACK)
                    if gap < prop_least[(plan["index"], k)] - 0.01:
                        worst.setdefault(("prop", plan["index"]), "boarder %d runs %.2f studs from a prop at t=%.2f"
                                         " (PROP_ROOM %g)" % (plan["index"], gap, t, PROP_ROOM))
            if a <= t < b and fade < 1 and length(sub(root.p, eye)) <= LENS_REACH:
                # Nobody shown with the lens inside them, or nearly: as faded as
                # the controller shows them (shown_alpha).
                body = body_of(plan, t, root, pose)
                gap = lens_fade(body, eye)[1]
                if gap < LENS_FADE_NEAR and shown_alpha(plan, t, body, root.p, fade, eye) < 1:
                    worst.setdefault(("in lens", plan["index"]), "boarder %d is %.2f studs from the Boarding camera's"
                                     " lens at t=%.2f, and not faded" % (plan["index"], gap, t))
            if fade < 1:
                now.append((plan, root, pose, waiting))
        hull, floor_top = geometry["hull_x"][0], geometry["sill_top"]
        # Two bodies inside the hull: the body rules below look after them.
        # Inside: in past the hull's side at the door and up over the cabin's
        # floor (one on the ground by the nose or the tail is not). Worked out
        # once a body, not once a pair.
        inside = []
        for _, r, _, _ in now:
            local = _point(inv, r.p)
            inside.append(local[0] > hull and local[1] > floor_top)
        for i in range(len(now)):
            for j in range(i + 1, len(now)):
                (p, rp, _, wp), (q, rq, _, wq) = now[i], now[j]
                if wp and wq:
                    continue
                if inside[i] and inside[j]:
                    continue
                # ROOM, or for two whose bodies stood nearer than that as the
                # first of them set off (one walked up beside the other), no
                # nearer than they stood then (by START_SLACK, as the runs
                # keep), until they are ROOM apart. Their bodies, not where a
                # stand-in appears: one put down RunFromMax out from a body
                # beyond that, beside somebody, is no excuse.
                key = (p["index"], q["index"])
                if key not in room_least:
                    first = min(p["run_from"], q["run_from"])
                    a_, b_ = p["live"](first), q["live"](first)
                    stood = math.sqrt((a_[0] - b_[0]) ** 2 + (a_[1] - b_[1]) ** 2 + (a_[2] - b_[2]) ** 2)
                    room_least[key] = ROOM if stood >= ROOM else stood - START_SLACK
                least = room_least[key]
                dx, dy, dz = rp.p[0] - rq.p[0], rp.p[1] - rq.p[1], rp.p[2] - rq.p[2]
                if abs(dx) >= ROOM or abs(dz) >= ROOM or abs(dy) >= ROOM:
                    room_least[key] = ROOM
                    continue  # (never nearer than that: the previz's own shortcut)
                gap = math.sqrt(dx * dx + dy * dy + dz * dz)
                if gap >= ROOM:
                    room_least[key] = ROOM
                if gap < least and gap < room_low.get(key, math.inf):
                    room_low[key] = gap
                    worst[("room",) + key] = "boarders %d and %d come %.2f studs apart at t=%.2f" % (key + (gap, t))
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
    # No sit slides faster than a sprint (its step sideways comes late and
    # quick, the quicker the hurry): looked at finely.
    for plan in plans:
        if plan["place"] is None or plan["place"]["kind"] != "seat":
            continue
        last = None
        for k in range(int((plan["sit_end"] - plan["turn_end"]) / SIT_STEP) + 2):
            t = min(plan["turn_end"] + k * SIT_STEP, plan["sit_end"])
            root, _, _ = boarder_root(plan, t, ROOT_HEIGHT, SEAT_HEIGHT)
            if last is not None and length(sub(root.p, last)) / SIT_STEP > SPRINT_MAX:
                worst.setdefault(("sit", plan["index"]), "boarder %d slides at %.1f studs/s as it sits at t=%.2f (the"
                                 " most is %.1f)" % (plan["index"], length(sub(root.p, last)) / SIT_STEP, t,
                                                     SPRINT_MAX))
            last = root.p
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


def body_phase(plan, t):
    """Where a boarder is at t: "run" (not yet at the door), its climb's
    stage ("turn", "hop", "pause", "sithop"), "walk", "turn", "sit", or
    "placed" (sat, standing in its place, or gone)."""
    if t < plan["at"]:
        return "run"
    for stage in plan["climb"]:
        if t < stage["t1"]:
            return stage["kind"]
    if plan["place"] is None or plan["place"]["kind"] == "door" or t >= plan["sit_end"]:
        return "placed"
    if t < plan["walk_end"]:
        return "walk"
    if t < plan["turn_end"]:
        return "turn"
    return "sit"


def settling(plan, phase, t):
    """Whether a boarder is settling onto its seat at t: the last SETTLE_WALK
    of its walk there, its turn and its sit, or a door seat's hop back."""
    kind = plan["place"]["kind"] if plan["place"] else None
    if kind == "door":
        return phase == "sithop"
    if kind == "seat":
        return phase in ("turn", "sit") or (phase == "walk" and t >= plan["walk_end"] - SETTLE_WALK)
    return False


def check_bodies(fr, plans, geometry, step=BODY_STEP):
    """The boarding's 3D body rules for one frame (see TOL above): from the
    last RUN_END of each run until placed, every body against the airframe
    and against everybody else inside the hull or, at any door height,
    inside or out near the door (DOOR_PAIR), everybody standing at rest
    against both, and everybody sat at rest against the hull's skin
    (HULL_SKIN)."""
    parts, floor, hull = geometry["air"], geometry["sill_top"], geometry["hull_x"][0]
    cf = parked(fr)
    inv = inverse(cf)
    door = _point(inv, fr["door"])  # the Door marker
    kinds = {p["index"]: p["place"]["kind"] if p["place"] else None for p in plans}
    worst = {}
    # Every pair near the door, but for a team of HANG_QUEUE or more at a door
    # high enough to hang from, which ROOM alone keeps apart (see HANG_QUEUE).
    queued = len(plans) >= HANG_QUEUE and any(stage["kind"] == "pause" for p in plans for stage in p["climb"])

    def near_door(root):
        return not queued and (root[0] - door[0]) ** 2 + (root[2] - door[2]) ** 2 < DOOR_PAIR * DOOR_PAIR

    def span(body):
        """A body's upright bounds: (low corner, high corner) round all its boxes."""
        lo, hi = list(body[0][2]), list(body[0][3])
        for e in body:
            elo, ehi = e[2], e[3]
            for k in (0, 1, 2):
                if elo[k] < lo[k]:
                    lo[k] = elo[k]
                if ehi[k] > hi[k]:
                    hi[k] = ehi[k]
        return lo, hi

    def note(key, over, text):
        if over > 0 and (key not in worst or over > worst[key][0]):
            worst[key] = (over, text)

    def ground(what, name):
        if what == "Hand" and name in EDGE:
            return GRIP
        return FOOT_SINK if what == "Leg" and name in FLOORS else TOL

    # The run's facing hands over to the climb's without a snap (run_facing).
    for plan in plans:
        if plan["place"] is not None and math.isfinite(plan["run_from"]):
            off, t = run_facing(plan, cf)
            if off > RUN_SNAP:
                note(("facing", plan["index"]), off, "boarder %d's run faces %.1f degrees off the climb's way in at"
                     " t=%.3f, its last frame before the climb (RunFaceIn %.2f)" % (plan["index"], off, t,
                                                                                   CUT["RunFaceIn"]))
    # Nobody holds a gun up into the 3D window: the stow is done before it.
    set_stows(fr, plans, geometry["foot"])
    for plan in plans:
        if plan["place"] is not None and gun_out(plan, plan["at"] - RUN_END):
            note(("gun", plan["index"]), 1.0, "boarder %d still holds its gun up %.2f s before it reaches the door"
                 " (stowed from %.2f s before, over %.2f s)" % (plan["index"], RUN_END, CUT["StowAhead"],
                                                               CUT["StowFade"]))
    # And before it, through every run until its stow is done, nobody's gun
    # into anybody else, the airframe or a prop the runs go round (the
    # frame's "obstacles", each a box from the ground up its height, here in
    # the parked frame): but a gun put away as its run starts is not weighed
    # while it fades out over StowFade, being already in somebody (from play:
    # the real body held it so the frame before) or meeting somebody sooner
    # than a stow could put it away.
    prop_obbs = []
    for pcf, rect, tall in fr.get("obstacles") or ():
        pm = _point(inv, pcf * [(rect[0] + rect[1]) / 2, tall / 2, (rect[2] + rect[3]) / 2])
        Rm = _times(inv, pcf).R
        pb = obb(pm, ((Rm[0][0], Rm[1][0], Rm[2][0]), (Rm[0][1], Rm[1][1], Rm[2][1]), (Rm[0][2], Rm[1][2], Rm[2][2])),
                 ((rect[1] - rect[0]) / 2, tall / 2, (rect[3] - rect[2]) / 2))
        prop_obbs.append(("Prop", [pb], tuple(pb[0][i] - pb[3][i] for i in range(3)),
                          tuple(pb[0][i] + pb[3][i] for i in range(3))))
    for plan in plans:
        if plan["place"] is None or not math.isfinite(plan["run_from"]):
            continue
        end = min(plan["stow_from"] + CUT["StowFade"], plan["at"] - RUN_END)
        start_stow = plan["stow_from"] <= plan["run_from"] + 1e-9
        for k in range(int(max(end - plan["run_from"], 0.0) / step) + 1):
            t = plan["run_from"] + k * step
            if not gun_out(plan, t):
                break
            if start_stow and t < plan["run_from"] + CUT["StowFade"] + 1e-6:
                continue
            world, pose, _ = stand_in_at(plan, t, cf)
            gun = [e for e in body_of(plan, t, _times(inv, world), pose) if e[0] == "Gun"]
            if not gun:
                break
            gx, gz = gun[0][1][0][0][0], gun[0][1][0][0][2]  # the gun's middle
            for name, (dep, _) in against_air(gun, parts, lambda w, n: TOL).items():
                note(("gun air", plan["index"], name), dep - TOL, "boarder %d's gun goes %.2f into the %s at t=%.2f,"
                     " running" % (plan["index"], dep, name, t))
            for j, prop in enumerate(prop_obbs):
                dep, _, _, over = between_bodies(gun, [prop], lambda a, b: TOL)
                note(("gun prop", plan["index"], j), over, "boarder %d's gun goes %.2f into a prop at t=%.2f, running"
                     % (plan["index"], dep, t))
            for other in plans:
                if other is plan or other["place"] is None:
                    continue
                if t < other["at"]:
                    ow, opose, ofade = stand_in_at(other, t, cf)
                    oroot = _times(inv, ow)
                else:
                    oroot, opose, ofade = boarder_root(other, t, ROOT_HEIGHT, SEAT_HEIGHT)
                if ofade >= 1 or (oroot.p[0] - gx) ** 2 + (oroot.p[2] - gz) ** 2 > 49:
                    continue  # (half the gun, 3.55, and as far as any body reaches, are less than 7)
                dep, _, wb, over = between_bodies(gun, body_of(other, t, oroot, opose, floor if opose == "sit"
                                                                else None), lambda a, b: BRUSH)
                note(("gun", plan["index"], other["index"]), over, "boarder %d's gun goes %.2f into boarder %d's %s"
                     " at t=%.2f, running" % (plan["index"], dep, other["index"], wb and wb.lower(), t))
    # Everybody at rest, and what each resting pose touches.
    placed, rest_air = {}, {}
    for plan in plans:
        if plan["place"] is None:
            continue
        root, pose, _ = boarder_root(plan, plan["sit_end"] + 0.05, ROOT_HEIGHT, SEAT_HEIGHT)
        sat = pose == "sit"
        fold = fold_at(plan, plan["sit_end"] + 0.05) if sat else None
        body = body_obbs(root, pose, floor if sat else None, fold=fold)
        placed[plan["index"]] = (root.p, body)
        rest_air[plan["index"]] = {n: d for n, (d, _) in against_air(body, parts, lambda w, n: 0.0).items()}
    rest_pair = {}
    seated = sorted(i for i in placed if kinds[i] in ("seat", "door"))
    for i in seated:
        for j in seated:
            if i < j and length(sub(placed[i][0], placed[j][0])) < 6:
                rest_pair[(i, j)] = rest_pair[(j, i)] = between_bodies(placed[i][1], placed[j][1],
                                                                       lambda a, b: 0.0)[0]
    for index, (rp, body) in placed.items():
        if kinds[index] != "stand":
            continue
        for name, (dep, what) in against_air(body, parts, ground).items():
            note(("rest air", index, name), dep - ground(what, name), "boarder %d's %s goes %.2f into the %s,"
                 " standing at rest" % (index, what.lower(), dep, name))
        for other, (rq, theirs) in placed.items():
            if other == index or (kinds[other] == "stand" and other < index) or length(sub(rp, rq)) > 6:
                continue
            dep, wa, wb, over = between_bodies(body, theirs, lambda a, b: TOL)
            note(("rest", index, other), over, "boarder %d's %s goes %.2f into boarder %d's %s, both at rest"
                 % (index, wa and wa.lower(), dep, other, wb and wb.lower()))
    # Everybody sat, at rest, no deeper than TOL into the hull's skin
    # (HULL_SKIN), a door seat's sitter with its outer arm folded in
    # (doorsit); and so through its hop back, below (without it while hidden).
    for index, (_, body) in placed.items():
        if kinds[index] not in ("seat", "door"):
            continue
        for name, (dep, what) in against_air(body, parts, lambda w, n: TOL).items():
            if name in HULL_SKIN:
                note(("rest skin", index, name), dep - TOL, "boarder %d's %s goes %.2f into the %s, sat at rest"
                     % (index, what.lower(), dep, name))
    t0 = min([p["at"] for p in plans if p["place"] is not None] or [0.0]) - RUN_END
    t1 = max([p["sit_end"] for p in plans if p["place"] is not None] or [0.0])
    for k in range(int((t1 - t0) / step) + 2):
        t = min(t0 + k * step, t1)
        now = []
        for plan in plans:
            index = plan["index"]
            if plan["place"] is None or t < plan["at"] - RUN_END:
                continue
            phase = body_phase(plan, t)
            if phase == "placed":
                now.append((plan, phase, placed[index][0], placed[index][1], True))
                continue
            if phase == "run":
                world, pose, _ = stand_in_at(plan, t, cf)
                root = _times(inv, world)
            else:
                root, pose, _ = boarder_root(plan, t, ROOT_HEIGHT, SEAT_HEIGHT)
            body = body_of(plan, t, root, pose, floor if pose == "sit" else None)
            settle = settling(plan, phase, t)
            rest = rest_air[index]
            # A door seat's sitter hopping back weighed against the hull's skin
            # as at rest: by TOL, whatever its resting pose touches.
            hop = phase == "sithop" and kinds[index] == "door"

            def allowance(what, name, settle=settle, rest=rest, hop=hop):
                allowed = ground(what, name)
                if hop and name in HULL_SKIN:
                    return allowed
                return max(allowed, rest.get(name, 0.0) + TOL) if settle else allowed

            for name, (dep, what) in against_air(body, parts, allowance).items():
                note(("air", index, name), dep - allowance(what, name), "boarder %d's %s goes %.2f into the %s"
                     " (%s) at t=%.2f" % (index, what.lower(), dep, name, phase, t))
            now.append((plan, phase, root.p, body, False))
        for i in range(len(now)):
            for j in range(i + 1, len(now)):
                (p, fp, rp, bp, pp), (q, fq, rq, bq, pq) = now[i], now[j]
                if pp and pq:
                    continue
                if not ((rp[0] > hull and rq[0] > hull) or (near_door(rp) and near_door(rq))):
                    continue  # away from the door, outside the hull, ROOM keeps their roots apart
                if (rp[0] - rq[0]) ** 2 + (rp[1] - rq[1]) ** 2 + (rp[2] - rq[2]) ** 2 > 36:
                    continue
                # Bodies whose upright bounds overlap no more than BRUSH, the least
                # allowance, cannot go into each other past it: not weighed box by box.
                sp, sq = span(bp), span(bq)
                if not _meets(sp[0], sp[1], sq[0], sq[1], BRUSH):
                    continue
                pi, qi = p["index"], q["index"]
                both = (pp or settling(p, fp, t)) and (pq or settling(q, fq, t))
                neighbours = rest_pair.get((pi, qi), 0.0) + SETTLE_PAIR if both else 0.0

                def allowance(wa, wb, neighbours=neighbours):
                    arms = wa in ("Arm", "Hand") and wb in ("Arm", "Hand")
                    return max(ARM_BRUSH if arms else BRUSH, neighbours)

                dep, wa, wb, over = between_bodies(bp, bq, allowance)
                note(("bodies", pi, qi), over, "boarder %d's %s (%s) goes %.2f into boarder %d's %s (%s) at t=%.2f"
                     % (pi, wa and wa.lower(), fp, dep, qi, wb and wb.lower(), fq, t))
    return [text for _, text in worst.values()]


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
# Motion on or off where its camera stands somewhere else (Touchdown's), and
# the ride out (Away, from beside the door, or from the dust-off's spot with
# no ride beside the door).
MAST_CLEAR = 3.0
MAST_SHOTS = ("Inbound", "Spotted", "Touchdown", "DustOff", "Away")
# The searchlight finding the team in Spotted: their heads (about five studs
# over the ground, TEAM_HEADS over the boarding point, itself half a stud up),
# over whose shoulders the shot looks up at the helicopter, kept in the frame
# by a camera stepped round them from the mast as much as from straight
# behind them (spotted_point), where a steep look up at a hover close by
# already drops them below the frame for a moment or two.
TEAM_HEADS = 4.5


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
    key = (t, tuple(centre)) + tuple(tuple(v) if isinstance(v, list) else v for v in (fr.get(f) for f in fields))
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

    lights = [searchlight(t) for t in times]
    aims = [light[1] for light in lights]
    for i in pops([abs(aims[i + 1] - aims[i]) for i in range(len(aims) - 1)], 0.02):
        problems.append("the searchlight snaps between the team and rest at t=%.3f" % times[i])
    # Its hunt on the way in, and its sweep either side of the team as far as
    # it is turned onto them, in degrees: eased in and out, so no step stands
    # out from those either side of it.
    for index, what in ((2, "sweep either side of the team"), (3, "hunt's swing"), (4, "hunt's dip")):
        angles = [light[index] * (light[1] if index == 2 else 1.0) for light in lights]
        for i in pops([abs(angles[i + 1] - angles[i]) for i in range(len(angles) - 1)], 0.5):
            problems.append("the searchlight's %s snaps at t=%.3f" % (what, times[i]))

    # The cut from play to the mast happens under full black, held for a
    # moment (the real finale clears its horde under it), and the picture is
    # up by the time the climb starts.
    dip = CUT["Dip"]
    if min(black(t) for t in times if t <= dip / 2) < 0.999:
        problems.append("the opening dip is not fully black for its first %.2f s" % (dip / 2))
    if black(SHOT["Beacon"][0]) > 0.001:
        problems.append("the opening dip is still dark when the climb starts")
    return problems, moves, turns


# A helicopter's pace, not a rocket's (check_pace): never faster than
# TOP_SPEED studs a second (the climb-out's FlyOutSpeed, 140, with room), and
# from the dust-off on never speeding up, slowing or turning its way harder
# than TOP_ACCEL studs a second per second (the lift's 120 at its sharpest off
# the ground, the climb-out's 105 as FlyOutRamp eases it up to speed). Not
# before the dust-off: the cut into Inbound hides the change from the
# Sighting's cruise to the approach's own speed.
TOP_SPEED = 160.0
TOP_ACCEL = 160.0


def check_pace(times, frames):
    """The helicopter's top speed over the whole flight, and its top
    acceleration from DustOff's start, against TOP_SPEED and TOP_ACCEL.
    Returns the problems and that acceleration."""
    problems = []
    dt = times[1] - times[0]
    velocity = [mul(sub(frames[i + 1].p, frames[i].p), 1 / dt) for i in range(len(frames) - 1)]
    speed, at = max((length(v), times[i]) for i, v in enumerate(velocity))
    if speed > TOP_SPEED:
        problems.append("the helicopter flies %.0f studs/s at t=%.2f, more than TOP_SPEED (%g)"
                        % (speed, at, TOP_SPEED))
    start = SHOT["DustOff"][0]
    accel, at = max((length(mul(sub(velocity[i + 1], velocity[i]), 1 / dt)), times[i + 1])
                    for i in range(len(velocity) - 1) if times[i + 1] >= start)
    if accel > TOP_ACCEL:
        problems.append("the helicopter speeds up or turns at %.0f studs/s/s at t=%.2f on the way out, more than"
                        " TOP_ACCEL (%g)" % (accel, at, TOP_ACCEL))
    return problems, accel


# A camera held by hand, not one shaking (check_shake): its slow sway (Drift)
# at most SWAY_MOST degrees, and the rotor wash's buffet (Shake) at most
# BUFFET_MOST, whatever else they are tuned to.
SWAY_MOST = 0.5
BUFFET_MOST = 0.75


def check_shake():
    """The camera's handheld sway and the rotor wash's buffet (shake), which
    placeCamera adds with Reduce Motion off: nothing before Inbound starts
    nor from Away's (the ride floats on its own, and a dust-off shot held
    to the end goes straight on through that change of shot, so the sway
    has eased out by then), never more than Drift and Shake together either
    way, those within SWAY_MOST and BUFFET_MOST, and never a snap but at a
    cut every frame makes (Inbound's, Spotted's, Touchdown's, Boarding's and
    the dust-off's starts)."""
    problems = []
    if CUT["Drift"] > SWAY_MOST:
        problems.append("the camera's handheld sway (Drift) is %g degrees, more than SWAY_MOST (%g)"
                        % (CUT["Drift"], SWAY_MOST))
    if CUT["Shake"] > BUFFET_MOST:
        problems.append("the rotor wash's buffet (Shake) is %g degrees, more than BUFFET_MOST (%g)"
                        % (CUT["Shake"], BUFFET_MOST))
    dt = 0.005
    times = [i * dt for i in range(int(CUT["Duration"] / dt) + 1)]
    sway = [shake(t) for t in times]
    first, last = SHOT["Inbound"][0], SHOT["Away"][0]
    loud = CUT["Drift"] + CUT["Shake"]
    for t, (pitch, yaw) in zip(times, sway):
        if (t < first or t >= last) and (pitch or yaw):
            problems.append("the camera sways at t=%.3f, outside Inbound's start to Away's" % t)
            break
        if max(abs(pitch), abs(yaw)) > loud + 1e-9:
            problems.append("the camera sways %.2f degrees at t=%.3f, more than Drift and Shake (%.2f)"
                            % (max(abs(pitch), abs(yaw)), t, loud))
            break
    cuts = [SHOT[name][0] for name in ("Inbound", "Spotted", "Touchdown", "Boarding", "DustOff")]
    for k, what in ((0, "pitch"), (1, "yaw")):
        steps = [abs(sway[i + 1][k] - sway[i][k]) for i in range(len(sway) - 1)]
        for i in pops(steps, 0.01):
            if not any(times[i] < cut <= times[i + 1] for cut in cuts):
                problems.append("the camera's sway snaps %.2f degrees of %s at t=%.3f" % (steps[i], what, times[i]))
    return problems


# The night light (check_night: CutsceneNight's, its numbers read from it). Far
# out over a tall mast the Sighting found the helicopter a faint outline: from
# the moment the lens has it, and into Inbound, it has to be drawn at least
# NIGHT_EDGE opaque round its edge and NIGHT_FILL over its body, where it is
# further out than NIGHT_FAR (nearer, the moonlight on it reads), and its
# navigation lights at least NIGHT_LAMP pixels across on a 1080-line screen.
# And what must not change with it: nothing by day; nothing of it left once the
# approach is close (every later shot as it was); nothing drawn through a mast
# or a building; and no light in it but the two PointLights that ride the
# airframe, no further-reaching nor brighter than NIGHT_LIGHTS, which slid over
# no roof and nobody.
NIGHT_FAR = 180.0
NIGHT_EDGE = 0.6
NIGHT_FILL = 0.28
NIGHT_LAMP = 3.0
NIGHT_LIGHTS = {"FILL_RANGE": 52.0, "FILL_BRIGHTNESS": 2.2, "RIM_RANGE": 46.0, "RIM_BRIGHTNESS": 1.6}
NIGHT_MAST = 380.0  # a Finale Beacon this tall has the Sighting's helicopter 400 studs out
NIGHT, _NIGHT_TEXT = read_module("CutsceneNight")


def night_ramp(value, low, high):
    return smooth((value - low) / (high - low))


def night_of(hour):
    """CutsceneNight.nightOf."""
    hour %= 24
    if hour >= 12:
        return night_ramp(hour, NIGHT["DUSK_FROM"], NIGHT["DUSK_TO"])
    return smooth((NIGHT["DAWN_TO"] - hour) / (NIGHT["DAWN_TO"] - NIGHT["DAWN_FROM"]))


def night_far(t):
    """CutsceneNight.far."""
    inbound = SHOT["Inbound"][0]
    if t < SHOT["Sighting"][0] - NIGHT["SIGHTING_RAMP"] or t >= inbound + NIGHT["FAR_GONE"]:
        return 0.0
    return 1 - night_ramp(t - inbound, NIGHT["FAR_HOLD"], NIGHT["FAR_GONE"])


def night_far_look(distance, amount, far):
    """CutsceneNight.farLook: the sheen's fill and edge, the Beam, the lamps."""
    glow = amount * night_ramp(distance, NIGHT["SHEEN_NEAR"], NIGHT["SHEEN_FAR"])
    fill, edge, beamed = (far * night_ramp(distance, NIGHT["FAR_%s_FROM" % part], NIGHT["FAR_%s_TO" % part])
                          for part in ("FILL", "EDGE", "BEAM"))
    return (glow * (NIGHT["SHEEN_FILL_MAX"] + (NIGHT["FAR_FILL"] - NIGHT["SHEEN_FILL_MAX"]) * fill),
            glow * (NIGHT["SHEEN_EDGE_MAX"] + (NIGHT["FAR_EDGE"] - NIGHT["SHEEN_EDGE_MAX"]) * edge),
            1 + (NIGHT["FAR_BEAM"] - 1) * amount * beamed, amount * edge)


def night_shaft(eye, look, lamp):
    """CutsceneNight.shaft: how much of the searchlight's Beam is drawn in
    Spotted for a lens at eye looking at look, its lamp at lamp."""
    if length(sub(lamp, eye)) < 1e-3:
        return 1.0
    ahead = dot(unit(sub(lamp, eye)), unit(sub(look, eye)))
    return smooth((ahead - NIGHT["SHAFT_NONE"]) / (NIGHT["SHAFT_ALL"] - NIGHT["SHAFT_NONE"]))


def check_night(frames, centre):
    """The night light in `frames`, Reduce Motion off and on: see NIGHT_FAR.
    Returns the problems and the furthest out it had to make the helicopter
    read."""
    problems, furthest = [], 0.0
    if max(night_of(hour) for hour in (6.5, 9.0, 12.0, 15.0, 18.0)) > 0 \
            or not re.search(r"if night < 0\.01 then\s+return nil", _NIGHT_TEXT):
        problems.append("the night light is built by day")
    for name, most in NIGHT_LIGHTS.items():
        if NIGHT[name] > most:
            problems.append("the night's %s is %g, more than the %g that lit no roof and nobody as it passed"
                            % (name, NIGHT[name], most))
    lights = [len(re.findall(r'Instance\.new\("%s"' % kind, _NIGHT_TEXT))
              for kind in ("PointLight", "SpotLight", "SurfaceLight")]
    if lights != [1, 0, 0]:
        problems.append("the night light makes lights besides the airframe's two PointLights %s" % lights)
    glows = len(re.findall(r'Instance\.new\("Highlight"\)', _NIGHT_TEXT))
    hidden = len(re.findall(r"DepthMode = Enum\.HighlightDepthMode\.Occluded", _NIGHT_TEXT))
    if glows != hidden or "HighlightDepthMode.AlwaysOnTop" in _NIGHT_TEXT or "AlwaysOnTop = true" in _NIGHT_TEXT:
        problems.append("the night light draws through what is in front of it: %d of its %d Highlights are Occluded"
                        % (hidden, glows))
    step = 1 / 60
    gone = SHOT["Inbound"][0] + NIGHT["FAR_GONE"]
    looks = [(k * step, night_far(k * step)) for k in range(int(CUT["Duration"] / step))]
    for (t0, a), (t1, b) in zip(looks, looks[1:]):
        if abs(b - a) > 0.05 and t0 >= SHOT["Sighting"][0]:
            problems.append("the far look snaps from %.2f to %.2f at t=%.2f" % (a, b, t1))
        if b and t1 >= SHOT["Inbound"][0] + 1.5:
            problems.append("the far look is still on at t=%.2f, in a shot that reads without it" % t1)
            break
    for label, fr in frames:
        for reduced in (False, True):
            # From when the lens has turned onto it, to when Inbound has it coming in.
            for k in range(60):
                t = SHOT["Sighting"][0] + CUT["SightingPan"] * 0.5 + k * 0.05
                if t > SHOT["Inbound"][0] + NIGHT["FAR_HOLD"]:
                    break
                _, heli, pos, look, fov = view(t, fr, centre, reduced)
                distance = length(sub(heli, pos))
                if distance < NIGHT_FAR or not in_frame(pos, look, fov, heli):
                    continue
                furthest = max(furthest, distance)
                fill, edge, _, lamps = night_far_look(distance, 1.0, night_far(t))
                across = NIGHT["LAMP_NAV"] * 540 / math.tan(math.radians(fov) / 2) * (lamps > 0.9)
                if edge < NIGHT_EDGE or fill < NIGHT_FILL or across < NIGHT_LAMP:
                    problems.append("%s%s: at night the helicopter does not read %.0f studs out at t=%.2f: its edge %.2f"
                                    " opaque (%g), its body %.2f (%g), its lamps %.1f pixels (%g)"
                                    % (label, " (Reduce Motion)" if reduced else "", distance, t, edge, NIGHT_EDGE,
                                       fill, NIGHT_FILL, across, NIGHT_LAMP))
                    break
    if gone > SHOT["Spotted"][0]:
        problems.append("the far look runs on into Spotted")
    return problems, furthest


def check_framing(fr, centre):
    """Each shot's subject in frame and its camera above ground, under
    Reduce Motion each fixed framing holding its subject at least half the
    shot, none of MAST_SHOTS watching the helicopter through the mast
    (MAST_CLEAR) for over a quarter of it, Reduce Motion off, or on where its
    camera stands somewhere else, and in Spotted the team the searchlight
    finds in frame (TEAM_HEADS) for as much of the shot from a camera
    stepped round them as from straight behind them, Reduce Motion off and
    on; or, settled in front of them (settle_spotted), the survivors
    themselves its subject. Away's, riding beside the door, is the door's
    two sitters (RIDE's seats, a sitter's chest over each), both of them;
    with no ride beside the door, the helicopter, as the dust-off's."""
    problems = []
    for name, a, b in CUT["Shots"]:
        if name == "Fade":
            continue
        samples = [a + (b - a) * (k + 0.5) / 12 for k in range(12)]
        plain = {}
        heads = add(fr["board"], [0, TEAM_HEADS, 0])
        straight = add(add(fr["board"], mul(flat(sub(fr["board"], fr["lz"])), 6)), [0, 2.5, 0])
        for reduced in (False, True):
            shown = hidden = lost = lost_straight = 0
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
                if rides(t, fr):
                    sitters = [cf * add(seat, [0.0, SEAT_HEIGHT + 0.5, 0.0]) for seat in RIDE["seats"]]
                    outside = [k for k, sitter in enumerate(sitters) if not in_frame(pos, look, fov, sitter)]
                    subject, what = (sitters[outside[0]] if outside else sitters[0]), "door's sitters"
                if name == "Spotted" and fr.get("spotted", {}).get("at"):
                    # From in front of the survivors, the helicopter behind the lens.
                    subject, what = fr["spotted"]["at"], "survivors"
                if name == "Spotted" and pos != straight and "spotted" not in fr:
                    # Only a camera that has stepped can lose them more; and once
                    # settled it is held to a good deal more (check_spotted).
                    lost += not in_frame(pos, look, fov, heads)
                    lost_straight += not in_frame(straight, look, fov, heads)
                if in_frame(pos, look, fov, subject):
                    shown += 1
                elif not reduced:
                    xy = on_screen(pos, look, fov, subject)
                    problems.append(
                        "%s: the %s is out of frame at t=%.2f (%s)"
                        % (name, what, t, "behind the camera" if xy is None else "at %.2f, %.2f" % xy)
                    )
            if lost > lost_straight:
                problems.append(
                    "Spotted%s: stepped round the team, the camera loses them from the frame for %d of %d samples"
                    " (%d from straight behind them)" % (" (Reduce Motion)" if reduced else "", lost, len(samples),
                                                          lost_straight))
            if reduced and name != "Boarding" and shown < len(samples) // 2:
                problems.append(
                    "%s (Reduce Motion): the subject is in frame for only %d of %d samples"
                    % (name, shown, len(samples))
                )
            if reduced and name == "DustOff" and rides(b, fr) and shown < len(samples):
                # Cut to the ride at its end, this fixed framing holds the whole
                # lift (camera's): never the helicopter risen off the top of the
                # frame in its last moments before the dip.
                problems.append(
                    "DustOff (Reduce Motion): before the ride the helicopter is out of frame for %d of %d samples"
                    % (len(samples) - shown, len(samples))
                )
            if hidden > len(samples) // 4:
                problems.append(
                    "%s%s: the mast stands in front of the helicopter for %d of %d samples"
                    % (name, " (Reduce Motion)" if reduced else "", hidden, len(samples))
                )
            elif hidden and name in ("DustOff", "Away") and fr.get("layout") == "standin":
                # A stand-in mast goes up where the whole flight passes it
                # clear (stand_in_foot), so the helicopter never leaves behind
                # it at all; one standing straight on beyond the landing zone
                # did, for a sample or two.
                problems.append(
                    "%s: the stand-in mast stands in front of the helicopter leaving for %d of %d samples"
                    % (name, hidden, len(samples))
                )
    return problems


# Each lens (vertical degrees) within what a camera operator would fit for what
# it films (check_lenses): the still framings and the ride beside the door wide;
# the climb to the mast's light and the shots of the helicopter near the
# landing zone middling; the Sighting and the dust-off's close-in on a
# helicopter far out long. check_airframe holds Touchdown's and the dust-off's
# more closely.
LENSES = (
    (("Fov", "RideFov"), 50.0, 75.0),
    (("BeaconFov", "InboundFov", "SpottedFovEnd", "TouchdownFov", "DustOffFov"), 36.0, 60.0),
    (("SightingFov", "FovFar"), 20.0, 40.0),
)


def check_lenses():
    problems = []
    for names, least, most in LENSES:
        for name in names:
            if not least <= CUT[name] <= most:
                problems.append("%s is %g degrees, outside the %g to %g its shot is held to (LENSES)"
                                % (name, CUT[name], least, most))
    return problems


# The whole airframe in the picture (check_airframe): through Touchdown and the
# dust-off (to the end where it holds, with no ride beside the door), Reduce
# Motion off and on, every corner of every part you can see but what spins
# round a rotor (AIRFRAME_CORNERS: the blades and the disc they sweep may cross
# the bars) stays between the bars and inside the picture's sides, as
# placeCamera frames it at AIRFRAME_FPS: the look put on its target at the cut
# and, while the shot tracks, chased by LookSmoothing, the camera then turned by
# the shake (SCREEN SHAKE on, and held still with it off). With the dust-off's
# look chasing the lift that way, the tail rode up out over the top bar for up
# to two seconds of every lift. Under Reduce Motion each still framing as it
# stands, at every moment the screen is less than half black (reduced_black):
# framed on the lift's middle, the dust-off's lost the fin over the top bar in
# every lift, for up to a second and a half (two and a half held to the end, no
# ride). On open ground (airframe_frames: the team every AIRFRAME_BEARING
# degrees round, both layouts, hovering AIRFRAME_HOVERS studs, the way out
# previewFrame picks; with Reduce Motion on, their no-ride twins too), and in
# the examples; with --wide, in every frame the sweep flies as well (sweep's
# framed).
AIRFRAME_SHOTS = ("Touchdown", "DustOff")
AIRFRAME_FPS = 30
AIRFRAME_BEARING = 15
AIRFRAME_HOVERS = (0.0, 6.0)
# Of all the corners, AIRFRAME_CORNERS keeps those furthest out along one or
# more of CORNER_DIRECTIONS directions spread over the sphere: the corners of
# the airframe's hull, which is where the top, the bottom and the sides of its
# picture fall (400 directions miss nothing measurable in these shots: checked
# against every corner).
CORNER_DIRECTIONS = 400
AIRFRAME_CORNERS = []  # (x, y, z, part) over the pivot, the built-in model's: set by main() (airframe_corners)


def airframe_corners(kit):
    """The corners check_airframe weighs, over the pivot, with the part each is
    a corner of: every box of the model but the markers and the see-through
    (as check_ride counts them), of a rotor's only those centred on its axis
    (the hub and what is stacked on it: not the blades, the grips, horns and
    links round it, nor the disc), cut down to the hull's (CORNER_DIRECTIONS)."""
    pivots = {name: pivot for name, pivot, _ in kit.submodels}
    corners = []
    for row in kit.parts:
        if row.get("base") or (row.get("transparency") or 0) >= 0.99:
            continue
        if row.get("parent") in pivots:
            on_rotor = inverse(pivots[row["parent"]]) * row["cf"].p
            if math.hypot(on_rotor[0], on_rotor[2]) > 0.05:
                continue
        half = [s / 2 for s in row["size"]]
        for k in range(8):
            corners.append(row["cf"] * [half[i] * (1 if k >> i & 1 else -1) for i in range(3)] + [row["name"]])
    golden = math.pi * (3 - math.sqrt(5))
    kept = set()
    for k in range(CORNER_DIRECTIONS):
        y = 1 - 2 * (k + 0.5) / CORNER_DIRECTIONS
        ring = math.sqrt(1 - y * y)
        dx, dz = math.cos(golden * k) * ring, math.sin(golden * k) * ring
        kept.add(max(range(len(corners)), key=lambda i: corners[i][0] * dx + corners[i][1] * y + corners[i][2] * dz))
    return [tuple(corners[i]) for i in sorted(kept)]


def airframe_frames(door_rest):
    """check_airframe's frames on open ground, each with its label."""
    return [((layout, team, "hover %g" % hover), example_frame(door_rest, layout, float(team), None, hover))
            for layout in LAYOUTS for hover in AIRFRAME_HOVERS for team in range(0, 360, AIRFRAME_BEARING)]


def _airframe_reach(cf, eye, fov):
    """How far toward the top bar, the bottom bar (1 at either) and the sides of
    the picture (1 at them) AIRFRAME_CORNERS reach, placed by cf and seen from
    eye, and the part each reach is a corner of."""
    R = cf.R
    # The camera's right, up and forward, turned into the airframe's own frame.
    axes = [[eye.R[0][c] * s, eye.R[1][c] * s, eye.R[2][c] * s] for c, s in ((0, 1), (1, 1), (2, -1))]
    (rx, ry, rz), (ux, uy, uz), (fx, fy, fz) = [
        [R[0][i] * a[0] + R[1][i] * a[1] + R[2][i] * a[2] for i in range(3)] for a in axes]
    gap = sub(cf.p, eye.p)
    ro, uo, fo = dot(gap, axes[0]), dot(gap, axes[1]), dot(gap, axes[2])
    k = math.tan(math.radians(fov) / 2)
    top = bottom = side = (-math.inf, None)
    for x, y, z, part in AIRFRAME_CORNERS:
        depth = fx * x + fy * y + fz * z + fo
        if depth <= 0.5:
            return (math.inf, part), (math.inf, part), (math.inf, part)
        up = (ux * x + uy * y + uz * z + uo) / depth
        across = abs(rx * x + ry * y + rz * z + ro) / depth
        top, bottom, side = max(top, (up, part)), max(bottom, (-up, part)), max(side, (across, part))
    bar = (1 - 2 * CUT["Letterbox"]) * k
    return (top[0] / bar, top[1]), (bottom[0] / bar, bottom[1]), (side[0] / (k * ASPECT), side[1])


def reduced_black(t, fr):
    """CutsceneTimeline.black under Reduce Motion: the opening dip and the
    fade (black), and a short dip at every change of shot but the fade's,
    and Away's where the camera goes straight on (no ride beside the door)."""
    if t < CUT["Dip"] or t >= SHOT["Fade"][0]:
        return black(t)
    half = CUT["ReduceMotionCut"] / 2
    for name, a, _ in CUT["Shots"][1:-1]:
        if (name != "Away" or rides(a, fr)) and abs(t - a) < half:
            return 1 - abs(t - a) / half
    return 0.0


def check_airframe(fr, centre, shots=AIRFRAME_SHOTS, reduced=False):
    """AIRFRAME_CORNERS between the bars and inside the picture's sides
    through the shots (AIRFRAME_SHOTS: see there), Reduce Motion off, or on:
    each still framing as it stands, at every moment the screen is less than
    half black (reduced_black). Returns the problems and how far toward the
    bars and the sides (1 at them) the airframe reaches at most."""
    problems = []
    most = [0.0, 0.0]
    step = 1 / AIRFRAME_FPS
    chase = 1 - math.exp(-step / max(CUT["LookSmoothing"], 1e-3))
    for name in shots:
        a, b = SHOT[name]
        if name == "DustOff" and not rides(b, fr):
            b = CUT["Duration"]
        look, worst = None, (0.0, None, None, None)
        for k in range(int(round((b - a) / step))):
            t = a + k * step
            if reduced and reduced_black(t, fr) >= 0.5:
                continue
            cf, heli, pos, target, fov = view(t, fr, centre, reduced)
            tracks = not reduced and camera(t, fr, False, heli)[3]
            look = lerp(look, target, chase) if tracks and look is not None else target
            still = look_at(pos, look)
            pitch, yaw = (0.0, 0.0) if reduced else shake(t)
            for eye in ((still, still * ang(pitch, yaw, 0)) if pitch or yaw else (still,)):
                for (reach, part), where in zip(_airframe_reach(cf, eye, fov), ("top bar", "bottom bar", "side")):
                    if reach > worst[0]:
                        worst = (reach, part, where, t)
                    most[where == "side"] = max(most[where == "side"], reach)
        if worst[0] > 1:
            problems.append("%s%s: the %s goes past the %s at t=%.2f (%.2f, where the %s is 1)"
                            % (name, " (Reduce Motion)" if reduced else "", worst[1], worst[2], worst[3], worst[0],
                               worst[2]))
    return problems, most


def check_cuts(fr, centre, nose):
    """At every cut: the helicopter facing the same way on screen either
    side of it whenever it is in frame on both, and the camera moved or
    turned enough that the cut is not a jump. A change of shot the camera
    flows straight through (the climb into the Sighting, the ride out into
    the fade, or the dust-off into both with no ride beside the door)
    is not a cut; the climb must flow into the Sighting. Under Reduce Motion
    each change of shot is a short dip to black between two fixed framings
    (but where the camera goes straight on, CutsceneTimeline.black), and the
    helicopter keeps facing the same way across that too.

    Two of these rules are measured differently for a camera riding its
    subject (rides), as Away's does beside the door: it moves with the
    helicopter, nearly a stud in the millisecond before the fade at the
    speed it is going by then, so whether it flows straight through a change
    of shot is measured on the helicopter's own frame, where it holds still;
    and the airframe's middle, beside its lens, is out of its frame, so the
    way the helicopter faces on its screen is taken from a point on the
    airframe's centreline that it sees (RIDE's middle: the Cabin's middle,
    HelicopterModel's Cabin part) to the nose. Not from the Door marker it
    rides beside: that is off the centreline, near enough in line with the
    nose from back there to read as facing neither way, when from the
    centreline it plainly faces left. A frame rides only where
    ride_keeps_line, the game's own test, finds the cut into Away keeping
    the line by this same measure."""
    problems = []
    if max(abs(nose[i] - NOSE[i]) for i in range(3)) > 1e-6:
        # The nose sightingReads weighs the Reduce Motion dips by: CutsceneTimeline's NOSE.
        problems.append("the model's nose is at %s, but NOSE here and in CutsceneTimeline is %s" % (list(nose), NOSE))
    shots = CUT["Shots"]

    def side(t, reduced=False):
        """screen_side at t, from RIDE's middle for a riding camera."""
        cf, heli, pos, look, fov = view(t, fr, centre, reduced)
        return screen_side(cf, cf * RIDE["middle"] if rides(t, fr) else heli, pos, look, fov, nose)

    for index in range(1, len(shots)):
        before, name, t = shots[index - 1][0], shots[index][0], shots[index][1]
        cf0, heli0, p0, l0, f0 = view(t - 1e-3, fr, centre)
        cf1, heli1, p1, l1, f1 = view(t, fr, centre)
        moved = length(sub(p1, p0))
        turned = angle_between(sub(l0, p0), sub(l1, p1))
        if rides(t - 1e-3, fr) and rides(t, fr):
            on0, on1 = inverse(cf0), inverse(cf1)
            moved = length(sub(on1 * p1, on0 * p0))
            turned = angle_between(sub(on0 * l0, on0 * p0), sub(on1 * l1, on1 * p1))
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
        a = side(t - 1e-3)
        b = side(t)
        if a is not None and b is not None and min(abs(a), abs(b)) >= NEUTRAL and (a > 0) != (b > 0):
            problems.append(
                "%s to %s crosses the line at t=%.2f: the nose goes from screen %s to screen %s"
                % (before, name, t, "right" if a > 0 else "left", "right" if b > 0 else "left")
            )
    # Reduce Motion: the last clear frame before each dip (CutsceneTimeline.black
    # dips at every shot's start but the first and the fade, and Away's with no
    # ride beside the door) and the first after.
    half = CUT["ReduceMotionCut"] / 2
    for index in range(1, len(shots) - 1):
        before, name, t = shots[index - 1][0], shots[index][0], shots[index][1]
        if name == "Away" and not rides(t, fr):
            continue
        a = side(t - half, True)
        b = side(t + half, True)
        if a is not None and b is not None and min(abs(a), abs(b)) >= NEUTRAL and (a > 0) != (b > 0):
            problems.append(
                "%s to %s (Reduce Motion) crosses the line at t=%.2f: the nose goes from screen %s to screen %s"
                % (before, name, t, "right" if a > 0 else "left", "right" if b > 0 else "left")
            )
    return problems


# Spotted's survivors (check_spotted). What the shot is for is seeing yourself
# found, and what finds you, so as the game plays it (settled: CutsceneSpotted,
# settle_spotted) it is held to showing both, measured here and not as
# CutsceneSpotted weighs it. Of HEAD_POINTS all over the head of each survivor it
# shows, with the helmet it is in, the map, the mast and the others (each as
# wide as they are, facing the way they do) hide no more than HIDDEN_MOST from
# where the lens stands, or HIDDEN_HALF of somebody's it says is half hidden;
# every head is in the picture at every sample, yours from side to side and to
# the edges of its top; the lens is in nothing, on nobody and above ground; and both
# cuts keep the line and are no jumps, Reduce Motion off and on. The helicopter is
# in the picture too wherever a place shows it with them: at least HELI_SEEN of
# eight points on it in the open and inside the picture, over the shot, with
# nobody's own head in front of it either; and its searchlight inside the bars
# for LAMP_SEEN of it at least.
HEAD_POINTS = tuple((x, y) for y in (-0.8, 0.0, 0.8) for x in (-0.85, -0.45, 0.0, 0.45, 0.85))
HIDDEN_MOST = 5
HIDDEN_HALF = 11
OWN_MOST = 8  # and their own shoulders, from low down and close by, no more than these of them (from behind: the lowest five)
HELI_SEEN = 0.4
LAMP_SEEN = 0.2
IN_THE_MAST = 2.0  # studs from its axis: a team "there" is stood in it (the sweep's guard a stud off a thin one)
AGAINST_THE_MAST = 4.5  # and here right against it: only from in front of them may there be a clear view

# Where the shot used to be blocked, or could be: (what, whether the authored
# camera is blocked there, the radio mast's lattice as its foot (studs behind you,
# to your right, as you face the landing zone) and half its width, its hut or None
# (behind, right, degrees turned, wide, deep, tall), the map's boxes (behind,
# right, how high its middle, degrees turned, size), the team (behind, right; you
# first; one to four of them, or as many as are there), and the most of them the
# helicopter has to be in the shot with: as many as any place shows with it). The
# lattices right behind you are the tester's Crossroads, one with its hut beside
# it. With no lattice of its own a scene keeps the frame's mast, 12 studs straight
# behind you, where F8 has it. Then where there is room for a head and no more:
# the mast's lattice at your back and its hut or a building in your face, two to
# three studs from one to the other (`between`), where the owner's tester filmed
# real finales, alone and with a friend; or a passage two studs wide, or one
# closed ahead of you (`passage`), that points between two of the places a search
# looks from first. HELMETS: everybody in a ball of a helmet, wider than a bare
# head, a rocket on their back; and with the landing zone FAR_OFF studs from the team
# yours hides the helicopter from straight behind you. GUYED: the mast's four
# guy wires are one mesh, whose box holds the whole site.
HUDDLE = ((0.0, 0.0), (-3.0, -3.0), (1.5, 3.2), (-4.5, 2.5))
IN_FRONT = ((0.0, 0.0), (-1.5, -3.4), (-3.5, 2.8), (-5.0, -1.5))
HEMMED = ((0.0, 0.0), (0.0, -4.5), (3.5, -5.0))
BESIDE_YOU = ((0.0, 0.0), (0.4, -3.4))
GUYED, HELMETS, FAR_OFF = "guyed", "helmets", 56.0


def between(apart):
    """A lattice's foot behind you and a hut's middle in front of you, their
    nearest faces `apart` studs from each other and you halfway."""
    return (2.4 + 0.25 + apart / 2, 0.0, 2.4), (-(apart / 2 + 4.5), 0.0, 0.0, 13.0, 9.0, 9.0)


def passage(wide, turned, ahead=None):
    """Two walls `wide` studs apart with you midway between them, running
    `turned` degrees across the way to the landing zone; and a third that
    closes it `ahead` studs in front of you."""
    s, c, out = math.sin(math.radians(turned)), math.cos(math.radians(turned)), wide / 2 + 0.5
    walls = [(-side * out * s, side * out * c, 7.0, turned, (1.0, 14.0, 40.0)) for side in (1, -1)]
    if ahead is not None:
        walls.append((-(ahead + 0.5) * c, -(ahead + 0.5) * s, 7.0, turned, (wide + 2.0, 14.0, 1.0)))
    return tuple(walls)


SPOTTED_SCENES = (
    ("in the open", False, None, None, (), HUDDLE, 4),
    ("in the open, everybody in a helmet", False, None, None, (), HUDDLE, 4, HELMETS),
    ("in the open, everybody in a helmet, the landing zone far off", False, None, None, (), HUDDLE, 4, HELMETS, FAR_OFF),
    ("a lattice mast right behind you", True, (4.5, 1.0, 2.4), None, (), IN_FRONT, 4),
    ("a lattice mast right behind you, everybody in a helmet", True, (4.5, 1.0, 2.4), None, (), IN_FRONT, 3, HELMETS),
    ("a lattice mast right behind you, its hut beside it", True, (4.5, 1.0, 2.4), (3.0, -9.0, 90.0, 13.0, 9.0, 9.0), (),
     IN_FRONT, 2),
    ("a wide lattice mast right behind you", True, (6.0, -1.0, 3.2), None, (), IN_FRONT, 4),
    ("a lattice mast right behind you, a building beside it", True, (4.5, -1.0, 2.4), None,
     ((2.0, 9.0, 8.0, 0.0, (9.0, 16.0, 14.0)),), IN_FRONT, 4),
    ("in the lee of the mast's hut", True, (9.0, -9.0, 2.2), (7.8, 0.5, 0.0, 13.0, 9.0, 9.0), (), IN_FRONT, 4),
    ("either side of a lattice mast", None, (0.5, 5.4, 2.0), None, (), ((0.0, 0.0), (0.5, 10.8), (-6.0, 6.0), (-7.5, 2.0)),
     4),
    ("backs to a wall", True, None, None, ((2.3, 0.0, 7.0, 0.0, (40.0, 14.0, 1.0)),), IN_FRONT, 4),
    ("in a corner", True, None, None, ((2.3, 0.0, 7.0, 0.0, (40.0, 14.0, 1.0)), (0.0, 3.4, 7.0, 90.0, (40.0, 14.0, 1.0))),
     ((0.0, 0.0), (-1.0, -3.5), (-4.5, 0.5), (-5.0, -4.0)), 4),
    ("in an alley", None, None, None, ((0.0, 5.0, 10.0, 90.0, (40.0, 20.0, 1.0)), (0.0, -5.0, 10.0, 90.0, (40.0, 20.0, 1.0))),
     ((0.0, 0.0), (-3.0, -2.5), (1.5, 2.8), (-5.0, 1.5)), 4),
    ("under a roof", None, None, None, ((0.0, 0.0, 9.5, 0.0, (24.0, 1.0, 24.0)),), HUDDLE, 0),
    ("between a lattice mast and its hut, 2 studs apart", True, *between(2.0), (), HEMMED, 4),
    ("between a lattice mast and its hut, 2.4 studs apart", True, *between(2.4), (), HEMMED, 4),
    ("between a lattice mast and its hut, 2.8 studs apart", True, *between(2.8), (), HEMMED, 4),
    ("side by side between a lattice mast and its hut", True, *between(2.6), (), BESIDE_YOU, 1),
    ("side by side between a lattice mast and its hut, both in helmets", True, *between(2.8), (), BESIDE_YOU, 1, HELMETS),
    ("between a lattice mast and a building, 2.2 studs apart", True, between(2.2)[0], None,
     ((-(1.1 + 4.5), 0.0, 4.5, 0.0, (13.0, 9.0, 9.0)),), HEMMED, 2),
    ("in a passage 2 studs wide", True, None, None, passage(2.0, 12.0), HUDDLE[:1], 0),
    ("in a niche 2 studs wide, open only behind you", True, None, None, passage(2.0, 12.0, 1.5), HUDDLE[:1], 0),
    ("a wall chin-high at your back", True, None, None, ((2.0, 0.0, 2.0, 0.0, (60.0, 4.0, 1.0)),), IN_FRONT, 4),
    ("a thin post at your back", True, None, None, ((1.8, 0.28, 6.0, 0.0, (0.5, 12.0, 0.5)),), IN_FRONT, 4),
    ("a guyed lattice mast right behind you", True, (4.5, 1.0, 2.4), None, (), IN_FRONT, 4, GUYED),
    ("a teammate where the camera belongs", None, None, None, (), ((0.0, 0.0), (6.0, 0.3), (-3.0, -3.0), (1.5, 3.2)), 4),
)


def spotted_scene(row, door_rest, team, count):
    """A frame with SPOTTED_SCENES' row round its team, `count` of them: the
    frame, the survivors and the Surroundings."""
    _, _, tower, shed, walls, spots, _, *more = row
    fr = example_frame(door_rest, "beacon", team, None, 0.0, 120.0)
    if FAR_OFF in more:
        back = mul(flat(sub(fr["board"], fr["lz"])), FAR_OFF - flat_distance(fr["board"], fr["lz"]))
        fr = dict(fr, **{name: add(fr[name], back) for name in ("board", "beaconFoot", "beacon")})
    facing = yaw_frame([fr["board"][0], fr["lz"][1], fr["board"][2]], yaw_of(sub(fr["lz"], fr["board"])))

    def ground(behind, right, turned=0.0, up=0.0):
        return facing * at(right, up, behind) * ang(0, turned, 0)

    masts = mast_of(fr)
    if tower is not None:
        foot = ground(tower[0], tower[1])
        fr = dict(fr, beaconFoot=foot.p, beacon=add(foot.p, [0, 120.0, 0]))
        masts = lattice(foot, tower[2])
        if shed is not None:
            masts += hut(ground(*shed[:3]), *shed[3:])
    boxed = []
    if GUYED in more:
        for out in (45.0, 135.0, 225.0, 315.0):
            top, anchor = add(foot.p, [0, 45.0, 0]), (foot * ang(0, out, 0) * at(0, 0, -40.0)).p
            masts.append((look_at(lerp(top, anchor, 0.5), anchor), (0.15, 0.15, length(sub(anchor, top)))))
        boxed.append((foot * at(0, 22.5, 0), (57.0, 45.0, 57.0)))
    solid = [(ground(behind, right, turned, up), size) for behind, right, up, turned, size in walls]
    # Each facing a way of their own: you at the hover, the others a third of the way round from the one before.
    ahead = sub(fr["lz"], fr["board"])
    bodies = [survivor(add(ground(behind, right).p, [0, 2.5, 0]), rotate_y(ahead, 120.0 * k), HELMETS in more)
              for k, (behind, right) in enumerate(spots[:count])]
    return fr, bodies, Surroundings(solid, masts, boxed=boxed)


def blocked_by(world, eye, point):
    return world.solid.hit(eye, point) or world.mast.hit(eye, point)


def in_the_way(body, eye, point):
    """Whether any of a survivor stands on the line from eye to point: their
    trunk with its arms, their head (a bare one a drum, as wide from every
    side), and what is on their back."""
    if body["trunk"].hit(eye, point):
        return True
    if body["wide"] > SPOT["FACE"]:
        return covered(body["bulk"], eye, point)
    drum = yaw_frame(body["head"], yaw_of(sub(eye, body["head"])))
    return Boxes([(drum, (1.2, 1.2, 1.2))]).hit(eye, point) or covered(body["bulk"][1:], eye, point)


def head_points(body, eye):
    """HEAD_POINTS of a survivor's head as shares of half its width and height, square to the lens."""
    across = mul(cross(flat(sub(body["head"], eye)), UP), body["wide"])
    up = mul(sub(body["crown"], body["chin"]), 0.5)
    return [add(add(body["head"], mul(up, y)), mul(across, x)) for x, y in HEAD_POINTS]


def spotted_eye(fr, centre):
    halfway = sum(SHOT["Spotted"]) / 2
    return camera(halfway, fr, False, helicopter(halfway, fr) * centre)[0]


def check_spotted(fr, centre, nose, bodies=None, world=None, with_heli=True):
    """The survivors in Spotted, settled as the game settles it for `bodies`
    (you first; you alone by default) in `world` (the frame's own mast by
    default): see HEAD_POINTS. You must be in it, and everybody it says is in
    it as well as it says. with_heli: whether the helicopter must be in the
    shot with them. Returns the problems and what settle_spotted reports."""
    bodies = bodies or [survivor(add(fr["board"], [0, 2.5, 0]))]
    world = world or Surroundings(mast=mast_of(fr))
    settled, report = settle_spotted(fr, bodies, 0, world)
    if "spotted" not in settled:
        return ["Spotted: no place found that shows anybody"], report
    problems = []
    a, b = SHOT["Spotted"]
    times = [a + (b - a) * (k + 0.5) / 12 for k in range(12)]
    eye = spotted_eye(settled, centre)
    from_where = " (from %s)" % report["place"]
    if eye[1] < fr["lz"][1] + 1.5:
        problems.append("Spotted: the camera is underground" + from_where)
    if min(world.solid.off(eye), world.mast.off(eye)) < 0.5:
        problems.append("Spotted: the camera stands in or against something" + from_where)
    views = [(reduced, t) + view(t, settled, centre, reduced) for reduced in (False, True) for t in times]
    if 0 not in report["shown"]:
        problems.append("Spotted: you are not in it" + from_where)
    for k, body in enumerate(bodies):
        who = "you" if k == 0 else "teammate %d" % k
        if length(sub(body["root"], eye)) < 2.4:
            problems.append("Spotted: the camera stands on %s" % who + from_where)
        if k not in report["shown"]:
            continue  # left out, and it says so
        others = [other for j, other in enumerate(bodies) if j != k]
        hidden = sum(blocked_by(world, eye, point) or any(in_the_way(other, eye, point) for other in others)
                     for point in head_points(body, eye))
        if hidden > (HIDDEN_HALF if k in report["half"] else HIDDEN_MOST):
            problems.append("Spotted: %d of %d points on %s's head are hidden, and it says %s"
                            % (hidden, len(HEAD_POINTS), who, "half" if k in report["half"] else "none") + from_where)
        own = sum(body["trunk"].hit(eye, point) for point in head_points(body, eye))
        if own > OWN_MOST and k not in report["half"]:
            problems.append("Spotted: %s own shoulders hide %d of %d points on their head, and it says none"
                            % ("your" if k == 0 else who + "'s", own, len(HEAD_POINTS)) + from_where)
        # Yours from side to side as well, and to the edges of its top, near and far, up to the bar.
        along = flat(sub(body["head"], eye))
        across = mul(cross(along, UP), body["wide"])
        along = mul(along, SPOT["FACE"])
        whole = [body["chin"], body["crown"]] + ([add(body["head"], across), sub(body["head"], across)] if k == 0 else [])
        tops = [add(body["crown"], along), sub(body["crown"], along)] if k == 0 else []
        out = [(reduced, t) for reduced, t, _, _, pos, look, fov in views
               if not all(in_frame(pos, look, fov, point) for point in whole)
               or not all(in_frame(pos, look, fov, point, 1.0) for point in tops)]
        if out:
            problems.append("Spotted%s: %s out of the frame for %d of %d samples, first at t=%.2f"
                            % (" (Reduce Motion)" if out[0][0] else "", "your head is" if k == 0 else who + "'s head is",
                               len(out), len(views), out[0][1]) + from_where)
    # The searchlight's Beam: whole with its lamp in the picture, and none of it drawn from a lamp at the lens's side or behind.
    for reduced, t, cf, _, pos, look, fov in views:
        lamp = cf * SPOT_HULL[0]
        drawn, off = night_shaft(pos, look, lamp), angle_between(sub(lamp, pos), sub(look, pos))
        if in_frame(pos, look, fov, lamp, 1.0) and drawn < 1 or off > 80 and drawn > 0:
            problems.append("Spotted%s: %.2f of the searchlight's Beam is drawn at t=%.2f with its lamp %.0f degrees off the look"
                            % (" (Reduce Motion)" if reduced else "", drawn, t, off) + from_where)
            break
    if with_heli and report["heli"] < 2:
        problems.append("Spotted: the helicopter is not in it" + from_where)
    if report["heli"] == 2:
        # As much of it as it says, past everybody and everything; and the light that finds them.
        seen = lamp = 0
        points = [centre, nose, ROTOR_HUB, SKIDS, [3.5, 6.0, -3.0], [-3.5, 6.0, -3.0], [0.0, 3.0, -9.0], [0.0, 6.0, 3.0]]
        for _, _, cf, _, pos, look, fov in views:
            seen += sum(in_frame(pos, look, fov, cf * point, 1.0) and not blocked_by(world, eye, cf * point)
                        and not any(in_the_way(body, eye, cf * point) for body in bodies) for point in points)
            lamp += in_frame(pos, look, fov, cf * SPOT_HULL[0], 1.0)
        if seen < HELI_SEEN * len(points) * len(views):
            problems.append("Spotted: it says the helicopter is in the shot, and %.0f%% of it is"
                            % (100 * seen / len(points) / len(views)) + from_where)
        if lamp < LAMP_SEEN * len(views):
            problems.append("Spotted: the searchlight itself is over the bar or out at the side for %d of %d samples"
                            % (len(views) - lamp, len(views)) + from_where)
    problems += [p for p in check_cuts(settled, centre, nose) if "Spotted" in p]
    return problems, report


def check_spotted_scenes(door_rest, centre, nose):
    """check_spotted on SPOTTED_SCENES, every one with the team at eight
    bearings and one to four of them; that nobody is left out of it, but one of
    them for the helicopter, and you never are; that in the open, bare-headed
    and alone, the shot stands where it is authored; and that the authored
    camera is blocked where a scene is there for that (more than HIDDEN_MOST of
    you hidden from it), or the scene would test nothing. Returns the problems,
    how many were settled, and how many of them without the helicopter."""
    problems, count, turned = [], 0, 0
    for index, row in enumerate(SPOTTED_SCENES):
        what, blocked, _, _, _, spots, with_heli, *more = row
        for k in range(8):
            many = min(1 + (index + k) % 4, len(spots))
            fr, bodies, world = spotted_scene(row, door_rest, k * 45.0, many)
            label = " [%s, %d of them, bearing %d]" % (what, many, k * 45)
            found, report = check_spotted(fr, centre, nose, bodies, world, many <= with_heli)
            problems += [p + label for p in found]
            if len(report["shown"]) < many - (report["heli"] == 2) or report["you"] < 1:
                problems.append("Spotted: it settles for %d of %d survivors, you %s"
                                % (len(report["shown"]), many, ("not", "half hidden", "whole")[report["you"]])
                                + label)
            if blocked is False and many == 1 and HELMETS not in more and report["place"] != "the authored place":
                problems.append("Spotted: moved from where it is authored to %s, with nothing in its way"
                                % report["place"] + label)
            eye = spotted_eye(fr, centre)
            hidden = sum(blocked_by(world, eye, point) for point in head_points(bodies[0], eye))
            if blocked and hidden <= HIDDEN_MOST:
                problems.append("the authored camera already sees you (%d of %d points hidden): the scene tests nothing"
                                % (hidden, len(HEAD_POINTS)) + label)
            count += 1
            turned += report["heli"] < 2
    return problems, count, turned


def check_sighting(fr, centre):
    """The Sighting reads through fog (SIGHTING_FAR, SIGHTING_NEAR), its
    lens never whips (PAN_LIMIT), and between check_framing's samples too
    the light stays in the frame until the lens is halfway onto the
    helicopter and the helicopter from then on (in_frame, every dt, as
    finely as sighting_reads weighs it); and an approach raised for it is
    flown only where it reads (check_raise). Returns the problems, and the
    farthest the helicopter is before the pilot's line and from it on, and
    the fastest the lens turns."""
    a, b = SHOT["Sighting"]
    line = a + CUT["SightingPan"]
    half = a + CUT["SightingPan"] * 0.5
    dt = 0.05
    far = near = pan = 0.0
    previous = None
    framed = []
    for k in range(int(round((b - a) / dt))):
        t = a + k * dt
        _, heli, pos, look, fov = view(t, fr, centre)
        if not in_frame(pos, look, fov, fr["beacon"] if t < half else heli):
            framed.append(t)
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
    if framed:
        problems.append("Sighting: the %s leaves the frame at t=%.2f, between check_framing's samples"
                        % ("mast's light" if framed[0] < half else "helicopter", framed[0]))
    return problems + check_raise(fr), far, near, pan


RAISED_DIVE = 45.0  # degrees: the steepest a raised approach may descend through Inbound (ApproachRaiseMax's 44)
CRUISE_DIVE = 40.0  # degrees: the steepest the cruise may come down through the Sighting's turn (CruiseDropMax's 38)


def check_raise(fr):
    """previewFrame's raised approach: flown only where its Sighting then
    reads (sighting_reads), never higher than ApproachRaiseMax over the
    landing zone, and never diving in steeper than RAISED_DIVE (a 160-stud
    raise dives at 48 degrees, a 280 at 65, at up to 215 studs a second);
    and the cruise over it (cruiseHeight, for a top light higher over the
    landing zone than the raise and ApproachBelowTop leave) only over a
    raised approach, never higher than ApproachBelowTop under the light nor
    more than CruiseDropMax over the approach's start, and never coming down
    through the Sighting's turn steeper than CRUISE_DIVE (a 140-stud drop
    would be 48 degrees). A frame where no way in reads at all flies the
    most open at ApproachHeight, its cruise level with it, and says so."""
    height = fr.get("approachHeight", CUT["ApproachHeight"])
    high = fr.get("cruiseHeight")
    if height <= CUT["ApproachHeight"]:
        if high is not None:
            return ["the cruise flies at %.0f over the landing zone over an approach not raised (at %.0f)"
                    % (high, height)]
        return []
    problems = []
    if high is not None:
        if high > fr["beacon"][1] - fr["lz"][1] - CUT["ApproachBelowTop"] + 1e-9:
            problems.append("the cruise flies at %.0f over the landing zone, nearer the top light than"
                            " ApproachBelowTop %.0f" % (high, CUT["ApproachBelowTop"]))
        if high > height + CUT["CruiseDropMax"] + 1e-9:
            problems.append("the cruise comes down %.0f studs onto the approach's start (at most CruiseDropMax %.0f)"
                            % (high - height, CUT["CruiseDropMax"]))
        a, b = SHOT["Sighting"]
        steps = int(round((b - a) / 0.05))
        path = [helicopter(a + k * (b - a) / steps, fr).p for k in range(steps + 1)]
        descent = max(math.degrees(math.atan2(p[1] - q[1], math.hypot(q[0] - p[0], q[2] - p[2])))
                      for p, q in zip(path, path[1:]))
        if descent > CRUISE_DIVE:
            problems.append("the cruise comes down from %.0f through the Sighting at %.0f degrees (at most %.0f)"
                            % (high, descent, CRUISE_DIVE))
    if height > CUT["ApproachRaiseMax"] + 1e-9:
        problems.append("the approach is raised to %.0f over the landing zone (at most ApproachRaiseMax %.0f)"
                        % (height, CUT["ApproachRaiseMax"]))
    if not sighting_reads(fr):
        problems.append("the approach is raised to %.0f, but its Sighting does not read from there" % height)
    a, b = SHOT["Inbound"]
    steps = int(round((b - a) / 0.05))
    path = [helicopter(a + k * (b - a) / steps, fr).p for k in range(steps + 1)]
    dive = max(math.degrees(math.atan2(p[1] - q[1], math.hypot(q[0] - p[0], q[2] - p[2])))
               for p, q in zip(path, path[1:]))
    if dive > RAISED_DIVE:
        problems.append("the approach raised to %.0f dives in at %.0f degrees (at most %.0f)"
                        % (height, dive, RAISED_DIVE))
    return problems


def check_ranking(fr):
    """previewFrame's ranking of the ways in, re-derived from the frame as it
    flies, without climb_stand_off's own labels: a climb view turned or stood
    back for the Sighting (not the first view clear of the climb's clutter)
    only where no other way in it weighs, clear of the mast and at the height
    flown, reads from its own first clear view (sighting_reads), which ranks
    first however open (the compass's eight; the half-steps too for a
    half-step pick). For a frame beside a Finale Beacon whose way in
    previewFrame chose (not forced)."""
    blocked = fr.get("blocked")
    if fr.get("layout") != "beacon" or fr.get("forced_in") or blocked is None:
        return []
    order = [(scale, angle) for scale in VIEW_SCALES for angle in VIEW_ANGLES if (scale, angle) not in blocked]
    if not order or abs(order[0][1]) > READ_TURN:
        # No view clear, or the first clear one too far round to be weighed: no way in reads from its own.
        return []
    scale, angle = order[0]
    ideal, near, _, _ = stand_off(fr)
    if abs(fr["beaconIn"] - near * scale) < 1e-6 and length(sub(fr["beaconView"], unit(rotate_y(ideal, angle)))) < 1e-6:
        return []
    foot, top = fr["beaconFoot"], fr["beacon"]
    steps = list(range(8))
    if all(length(sub(compass(step), fr["inbound"])) > 1e-6 for step in steps):
        steps = list(HALF_STEPS)
    for step in steps:
        way = compass(step)
        if length(sub(way, fr["inbound"])) < 1e-6:
            continue
        trial = dict(fr, inbound=way, outbound=way)
        if mast_clearance(flight_path(trial, SHOT["Sighting"][0], SHOT["Inbound"][1]), foot, top[1]) \
                < CUT["MastClearance"]:
            continue
        ideal, near, far, offset = stand_off(trial)
        if sighting_reads(dict(trial, beaconView=unit(rotate_y(ideal, angle)), beaconIn=near * scale,
                               beaconOut=far * scale, beaconOffset=offset * scale)):
            return ["the way in flown reads only from a climb view turned or stood back for it, where the way in %g"
                    " steps round reads from its own (previewFrame ranks that first)" % step]
    return []


def check_mast(fr):
    """The flight past the radio mast. The rotor's hub never within
    MastClearance of the mast's axis while the helicopter is lower than its
    top light, from the Sighting to the end (CutsceneController's
    mastClearance), in every frame the preview flies: previewFrame drops a way
    in or out that would, past a mast it knows of, so a frame forced on it
    here that does (fr["past_mast"] False) is never flown. Beside a Finale
    Beacon, the landing zone at least LandingFromMast from its foot, and,
    where pickLanding weighed places (fr["landing"]: where, and the score
    before LandingPast), its mark on a place straight past the mast
    (past_the_mast) held both ways: a landing zone past it only where every
    place off that line scores at least LandingPast less, and one off it
    only where no place past it scores more than LandingPast more (so never
    a place hemmed in under something over an open one past the mast). And
    a stand-in mast at least MastFromTeam from the team and MastFromCamera
    from every place a fixed shot's camera stands, Reduce Motion on or off.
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
    landed = [score for where, score in fr.get("landing", ()) if flat_distance(where, fr["lz"]) < 1e-6]
    if fr.get("layout") == "beacon" and landed:
        past = past_the_mast(fr["board"], fr["lz"], foot)
        others = [score for where, score in fr["landing"] if past_the_mast(fr["board"], where, foot) != past]
        if past and others and max(others) > landed[0] - CUT["LandingPast"] + 1e-6:
            problems.append("the landing zone lies straight past the Finale Beacon (the line to it from the team"
                            " passes within %.0f studs of its foot) though a place off that line scores only %.1f"
                            " less (LandingPast %g)" % (LANDING_WIDE, landed[0] - max(others), CUT["LandingPast"]))
        if not past and others and max(others) - CUT["LandingPast"] > landed[0] + 1e-6:
            problems.append("the landing zone scores %.1f less than a place straight past the Finale Beacon, more"
                            " than LandingPast %g: it is kept off the mast's line at too high a price (hemmed in"
                            " where that one is open)" % (max(others) - landed[0], CUT["LandingPast"]))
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


# The ride out (Away and the Fade), beside the built-in's door seats: its
# camera at least RIDE_ROOM from the box of every part of the airframe it can
# see and RIDE_SWEEP from the disc each rotor sweeps (out to the furthest
# corner of its parts round its own axis, as deep as they go either side),
# under the main rotor's, as resolveParts asks of any model before it rides; the two door sitters whole
# in its frame (a sitter's head, a hat on it, RIDE_HEAD over the root; the
# feet hanging over the side and the hands either side), Reduce Motion off
# and on, through the whole ride and the fade; their roots LENS_REACH or more
# from it, so the lens never fades them; its look point, where the focus
# falls (placeCamera), within RIDE_FOCUS of the sitters' own distance; and
# the top of its frame never reaching up into the main rotor's disc, where a
# blade would cross the lens.
RIDE_ROOM = 1.0
RIDE_SWEEP = 1.5
RIDE_FOCUS = 2.0
RIDE_HEAD = 3.0
RIDE_STEP = 0.05


def sitter_points(seat, out):
    """A door sitter's head (a hat on it), hands and feet over the pivot, for
    a seat's top `seat` and the way it faces `out` (figure's "sit" pose)."""
    root = add(seat, [0.0, SEAT_HEIGHT, 0.0])
    across = cross(out, UP)
    return {
        "head": add(root, [0.0, RIDE_HEAD, 0.0]),
        "hands": [add(add(root, mul(across, side * 1.45)), add(mul(out, 0.6), [0.0, -0.2, 0.0])) for side in (-1, 1)],
        "feet": add(add(root, mul(out, 1.6)), [0.0, -3.2, 0.0]),
        "root": root,
        "chest": add(root, [0.0, 0.5, 0.0]),
    }


def check_ride(fr, kit):
    problems = []
    if RIDE.get("eye") is None:
        return ["the built-in helicopter's door seats give the ride out nowhere to stand (rideView)"]
    if not rides(SHOT["Away"][0], fr):
        return ["Away: the example keeps the dust-off's shot to the end (its cut into the ride would cross the line,"
                " ride_keeps_line), so the ride out goes unchecked"]
    eye, look = RIDE["eye"], RIDE["look"]
    for row in kit.parts:
        if row.get("base") or (row.get("transparency") or 0) >= 0.99:
            continue
        inside = inverse(row["cf"]) * eye
        if all(abs(inside[i]) <= row["size"][i] / 2 + RIDE_ROOM for i in range(3)):
            problems.append("Away: the ride's camera is within %g of the %s" % (RIDE_ROOM, row["name"]))
    sweeps = {}
    for name, pivot, _ in kit.submodels:
        on_rotor = inverse(pivot)
        reach, low, high = 0.0, math.inf, -math.inf
        for row in kit.parts:
            if row.get("parent") != name:
                continue
            for corner in range(8):
                local = [row["size"][i] * (0.5 if corner >> i & 1 else -0.5) for i in range(3)]
                at_ = on_rotor * (row["cf"] * local)
                reach = max(reach, math.hypot(at_[0], at_[2]))
                low, high = min(low, at_[1]), max(high, at_[1])
        sweeps[name] = (pivot, reach, low, high)
        mine = on_rotor * eye
        if name == "Main Rotor":
            # Under the main rotor's disc, however far round (resolveParts): over
            # a low one the shot would look down through its blades.
            if mine[1] >= low - RIDE_SWEEP:
                problems.append("Away: the ride's camera is not %g under the Main Rotor's disc" % RIDE_SWEEP)
        elif math.hypot(mine[0], mine[2]) <= reach + RIDE_SWEEP and low - RIDE_SWEEP <= mine[1] <= high + RIDE_SWEEP:
            problems.append("Away: the ride's camera is within %g of the %s's sweep" % (RIDE_SWEEP, name))
    rows = {r["name"]: r for r in kit.parts}
    outs = [rows[name]["cf"].axis([0.0, 0.0, -1.0]) for name in ("Seat 1", "Seat 2")]
    sitters = [sitter_points(seat, out) for seat, out in zip(RIDE["seats"], outs)]
    near = min(length(sub(sitter["root"], eye)) for sitter in sitters)
    if near < LENS_REACH:
        problems.append("Away: a door sitter is %.1f studs from the ride's camera, inside LENS_REACH (%g): the lens"
                        " may fade them" % (near, LENS_REACH))
    chests = [length(sub(sitter["chest"], eye)) for sitter in sitters]
    focus = length(sub(look, eye))
    if not min(chests) - RIDE_FOCUS <= focus <= max(chests) + RIDE_FOCUS:
        problems.append("Away: the ride looks at a point %.1f studs off, the sitters %.1f to %.1f: the focus misses"
                        " them" % (focus, min(chests), max(chests)))
    pivot, reach, _, _ = sweeps["Main Rotor"]
    lost, blade = [], []
    for reduced in (False, True):
        t = SHOT["Away"][0]
        while t < CUT["Duration"]:
            cf = helicopter(t, fr)
            pos, aim, fov, _, _ = camera(t, fr, reduced, cf * AIRFRAME)
            for sitter in sitters:
                for what in ("head", "feet", "hands"):
                    for point in (sitter[what] if what == "hands" else [sitter[what]]):
                        if not in_frame(pos, aim, fov, cf * point):
                            lost.append((t, what, reduced))
            f = unit(sub(aim, pos))
            r = unit(cross(f, UP))
            u = cross(r, f)
            k = math.tan(math.radians(fov) / 2)
            hub = cf * pivot.p
            axis = sub(cf * pivot * [0.0, 1.0, 0.0], hub)
            for x in (-1.0, 0.0, 1.0):
                ray = add(add(f, mul(r, x * k * ASPECT)), mul(u, (1 - 2 * CUT["Letterbox"]) * k))
                facing = dot(ray, axis)
                if abs(facing) > 1e-6:
                    d = dot(sub(hub, pos), axis) / facing
                    if d > 0 and length(sub(add(pos, mul(ray, d)), hub)) < reach:
                        blade.append(t)
            t += RIDE_STEP
    if lost:
        t, what, reduced = lost[0]
        problems.append("Away%s: a door sitter's %s leaves the ride's frame at t=%.2f (%d moments)"
                        % (" (Reduce Motion)" if reduced else "", what, t, len(lost)))
    if blade:
        problems.append("Away: the top of the ride's frame reaches into the main rotor's disc at t=%.2f" % blade[0])
    return problems


def check(fr, centre, plans, nose=(0.0, 6.0, -13.0), door=None):
    """Every problem found in one frame, and the flight's numbers for the
    report. door: the model's door_geometry, for the boarding's rules."""
    dt = 0.005
    times = [i * dt for i in range(int(CUT["Duration"] / dt) + 1)]
    frames = [helicopter(t, fr) for t in times]
    problems, moves, turns = check_flight(times, frames)
    if moves is None:
        return problems, {}
    pace, accel = check_pace(times, frames)
    problems += pace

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
    problems += check_airframe(fr, centre)[0] + check_airframe(fr, centre, reduced=True)[0]

    problems += check_cuts(fr, centre, nose)
    # A helicopter with no door seats to ride beside: the dust-off's shot to the end.
    bare = no_ride(fr)
    problems += ["no door seats: " + p for p in check_framing(bare, centre) + check_cuts(bare, centre, nose)
                 + check_airframe(bare, centre, ("DustOff",))[0]
                 + check_airframe(bare, centre, ("DustOff",), reduced=True)[0]]
    sighting, far, near, pan = check_sighting(fr, centre)
    problems += sighting
    passing, clear, gap, room = check_mast(fr)
    problems += passing
    return problems, {"fastest": max(moves) / dt, "hardest": max(turns) / dt, "far": far, "near": near, "pan": pan,
                      "mast": clear, "lz_foot": gap, "room": room, "accel": accel}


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
# that many steps, the mast's height or None for the bearing's, and every
# how many bearings it is tried at: every one, or every other one, 30
# degrees apart, or fewer still, for a frame there for one rule). Facing it
# close up, the landing zone would go straight past it (landing_forward).
# Looking back past it, it can stand beside the landing zone in front of the
# touchdown. Far off a tall mast, looking to its side, only ways in from the
# team's side keep the Sighting in the fog, and of those some whip the lens
# round past the helicopter and some cross the line into Inbound
# (sighting_reads).
# Built up, the way in forced round: the Inbound camera may have only its
# last angle clear of team and mast, and the dust-off's own spot can stand
# on the mast's axis. Gathered within a few studs of its foot, whichever way
# you look, Spotted's camera just behind you stands by the mast or has it in
# the way, and steps round you (spotted_point). Facing it, hemmed in but for
# the spots straight past it, the landing zone goes past it, open, rather
# than under the walls, and Spotted steps round you (facing it exactly, the
# line ahead turns off it the same way at every bearing, landing_forward);
# looking 15 degrees off it, hemmed in ahead and on the side away from it, it
# keeps off the mast's line for an open place a little further round
# (landing: LandingPast both ways, check_mast). And 200 studs off a 200-stud
# mast no way in reads from the compass's eight at ApproachHeight: the
# halfway bearings and the raised approach do (preview_picks, example_frame).
# On a hill 120 studs over you, a 120-stud mast 100 studs off would raise the
# approach to 160, from where Inbound's Reduce Motion framing, looking up from
# beside the landing zone, catches the helicopter nearly head on and crosses
# the line: it is raised no higher than ApproachRaiseMax, its cruise coming
# down to it from 160 through the Sighting, and reads from there. An optional
# seventh field is pickLanding's candidates hemmed in (see example_frame's
# walled), an eighth how far the mast's foot stands over the landing zone
# (rise), and a ninth where the row is there for the landing zone to lie,
# "past" the mast (past_the_mast) or "off" its line: the sweep says so at any
# bearing it does not, where the row would test nothing.
NOT_MOVED = (
    ("you not moved, 15 studs off the mast, facing it", 15.0, 180.0, 0, None, 2),
    ("you not moved, 25 studs off the mast, looking back past it", 25.0, 135.0, 0, None, 2),
    ("you not moved, 40 studs off the mast, looking back past it", 40.0, 135.0, 0, None, 2),
    ("you not moved, 40 studs off the mast, looking back past its other side", 40.0, 225.0, 0, None, 2),
    ("you not moved, 60 studs off the mast, facing it", 60.0, 180.0, 0, None, 2),
    ("you not moved, 80 studs off the mast, looking off to its side", 80.0, 270.0, 0, 200.0, 2),
    ("you not moved, 40 studs off the mast, looking back past it, inbound 6 steps round", 40.0, 135.0, 6, None, 2),
    ("you not moved, 40 studs off the mast, looking away from it, inbound 2 steps round", 40.0, 0.0, 2, 70.0, 2),
    ("you not moved, 3 studs off the mast, looking away from it", 3.0, 0.0, 0, None, 2),
    ("you not moved, 4 studs off the mast, looking off past its side", 4.0, 45.0, 0, None, 2),
    ("you not moved, 5 studs off the mast, looking off past its other side", 5.0, 330.0, 0, None, 2),
    ("you not moved, 15 studs off the mast, facing it, hemmed in but for the spots past it", 15.0, 180.0, 0, None, 2,
     frozenset((d, s) for d in LANDING_DISTANCES for s in range(12) if s != 10), 0.0, "past"),
    ("you not moved, 15 studs off the mast, looking 15 degrees off it, hemmed in ahead and away from it", 15.0, 165.0,
     0, None, 24, frozenset((d, s) for d in LANDING_DISTANCES for s in (0, 11)), 0.0, "off"),
    ("you not moved, 200 studs off a 200-stud mast, looking away from it", 200.0, 0.0, 0, 200.0, 4),
    ("you not moved, 100 studs off a 120-stud mast on a hill 120 studs over you, looking back past its side", 100.0,
     120.0, 0, 120.0, 24, frozenset(), 120.0),
)
# The climb's views blocked close in to the mast (guy wires, a hut): every one
# within 45 degrees of the ideal at its own distances, so the first clear one
# is turned 60 degrees, a Sighting that whips the lens round; the climb
# previewFrame weighs and flies is one stood back that reads (climb_stand_off).
CLIMB_HEMMED = frozenset((1.0, a) for a in VIEW_ANGLES if abs(a) <= 45)
# Single frames, each there for one rule a sweep row would cost too much to
# reach (one bearing, checked once like the rows: the cuts, the framing, the
# Sighting and the mast): (what, your bearing from the landing zone,
# example_frame's other arguments, and optionally only check_raise for a
# frame where no way in reads at all, the case the preview flies the most
# open way in for and says so). 200 studs off a 100-stud mast, the way in
# that reads at first passes close by the top, nearly head on to both the
# climb's and the Sighting's Reduce Motion framings, and shows the nose on
# either side of the screen across the dip between them (sighting_reads).
# A stud off a thin pole's axis, looking away from it, with the way in forced
# 6 steps round, only the 9-stud and 7.5-stud steps of Spotted's camera are
# clear of the pole, and from 9 studs the team's heads drop below the frame
# (spotted_point). A 120-stud mast on a hill 200 studs over you, 100 studs
# off: only a cruise coming down nearly all of CruiseDropMax (90 studs or
# more; 38 degrees at the steepest for the 100 it takes) reads (cruise). On a
# hill 240 over you, 40 off: no way in reads at ApproachHeight nor raised to
# ApproachRaiseMax, its cruise coming down CruiseDropMax, so none is raised,
# cruise and all, and only a cruise coming down further than that would read
# (105 studs or more; from 110, steeper than CRUISE_DIVE: check_raise). 18
# studs off, looking away, hemmed in but for the place 48 out straight
# through the mast: every Spotted step but the 12-stud one has the mast in
# the way (spotted_point). 10 studs off, looking 15 off away from
# it, hemmed in but for one place off to the side: the dust-off camera steps
# nearly beside the way out, from where the old Reduce Motion framing (the
# point halfway between the lift and the run) lost the lift. 200 studs off a
# 200-stud mast, facing it, the way in forced a step round: no compass
# bearing reads, a half-step does, so previewFrame would never fly the forced
# one, whose Sighting does not read (example_frame's flown, which weighs the
# half-steps there too).
RULE_GUARDS = (
    ("you not moved, 200 studs off a 100-stud mast, looking back past it: the Reduce Motion dip into the Sighting",
     30.0, {"stand": 200.0, "look": 165.0, "height": 100.0}),
    ("you not moved, a stud off a thin 40-stud mast, looking away from it, inbound 6 steps round: Spotted's step",
     0.0, {"stand": 1.0, "look": 0.0, "height": 40.0, "inbound_step": 6}),
    ("you not moved, 100 studs off a 120-stud mast on a hill 200 studs over you: the cruise coming down to the approach",
     0.0, {"stand": 100.0, "look": 0.0, "height": 120.0, "rise": 200.0}),
    ("you not moved, 40 studs off a 120-stud mast on a hill 240 studs over you: no way in reads, none raised, and no"
     " cruise steeper than CruiseDropMax", 0.0, {"stand": 40.0, "look": 180.0, "height": 120.0, "rise": 240.0},
     "raise only"),
    ("you not moved, 18 studs off the mast, looking away from it, hemmed in but for the place straight through it:"
     " Spotted's furthest step", 0.0, {"stand": 18.0, "look": 0.0, "height": 40.0,
                                       "walled": frozenset((d, s) for d in LANDING_DISTANCES for s in range(12)
                                                           if (d, s) != (48, 6))}),
    ("you not moved, 10 studs off the mast, looking 15 off away from it, hemmed in but for one place to the side:"
     " the dust-off stepped nearly beside the way out, under Reduce Motion", 0.0,
     {"stand": 10.0, "look": 15.0, "height": 70.0,
      "walled": frozenset((d, s) for d in LANDING_DISTANCES for s in range(12) if (d, s) != (26, 9))}),
    ("you not moved, 200 studs off a 200-stud mast, facing it, inbound 1 step round: not flown, a half-step reads",
     0.0, {"stand": 200.0, "look": 180.0, "height": 200.0, "inbound_step": 1}),
)
# --wide, which neither the default run nor check.sh passes: every NOT_MOVED
# frame at every bearing, and wide sets of the cases above for the numbers a
# batch reports (minutes, not seconds). Teams 30 degrees apart in each:
# gathered at the mast's foot, WIDE_HUG studs off it, looking every 15
# degrees round; far out from it, WIDE_FAR_STANDS off masts WIDE_FAR_MASTS
# tall, looking every 30; facing it at WIDE_PAST_STANDS, hemmed in but for
# each set of WIDE_PAST_OPEN spots past it; WIDE_FORCED_PAST studs off it,
# looking every 30, every place pickLanding weighs straight past it forced as
# the landing zone (all the others hemmed in), as a real map's graded scores
# can leave one, and WIDE_FORCED_ALL off it every place it weighs, teams 90
# degrees apart; on a hill under each of WIDE_RISES, WIDE_RISE_STANDS off,
# looking every 45, teams 60 degrees apart (a frame no way in reads for
# held to all but the Sighting's own rules, which sighting_reads weighs: its
# fog, its frame and the cuts into and out of it, so a warned frame crossing
# the line at the hard cut into Inbound is not reported; the case the
# preview flies the most open way in for, and says so); and the climb
# hemmed in by each of WIDE_CLIMBS, moved and not. And every frame the sweep
# flies, these and the default run's, held to the whole airframe in the
# picture through Touchdown and the dust-off (check_airframe), which the
# default run weighs only on open ground and in the examples: some 17,700
# frames, a quarter of an hour of the run.
WIDE = "--wide" in sys.argv
WIDE_HUG = (2.0, 3.0, 4.0, 5.0, 6.0, 8.0)
WIDE_FAR_STANDS = (60.0, 100.0, 140.0, 180.0, 200.0)
WIDE_FAR_MASTS = (70.0, 100.0, 120.0, 160.0, 200.0)
WIDE_PAST_STANDS = (12.0, 15.0, 18.0, 24.0)
WIDE_PAST_OPEN = ((9,), (10,), (11,), (9, 10), (10, 11))
WIDE_FORCED_PAST = (10.0, 13.0, 15.0, 16.0, 18.0)
WIDE_FORCED_ALL = (10.0, 15.0, 22.0)
WIDE_RISES = ((120.0, (160.0, 200.0, 240.0)), (200.0, (80.0, 120.0, 160.0)))  # (mast, hills): tops 280-360 over you
WIDE_RISE_STANDS = (40.0, 100.0, 160.0)
WIDE_CLIMBS = (CLIMB_HEMMED, frozenset((s, a) for s in (1.0, 1.5) for a in VIEW_ANGLES),
               frozenset((s, a) for s in VIEW_SCALES for a in VIEW_ANGLES if abs(a) <= 30))


def sweep(door_rest, centre, nose):
    """The shot rules over the frames the preview can play, not only the
    example: every team bearing (15 degrees apart), for both layouts. On open
    ground, with either outbound previewFrame chooses between and hovering 0
    and 6 studs: every cut and every shot's framing. With each other inbound
    a built-up map can force (through previewFrame's own ranking, so it
    leaves the way previewFrame picks for it, along the nose where it can:
    example_frame's inbound_step): the same, and the Sighting. And the Sighting
    for every Finale Beacon from 40 to 200 studs tall. Wherever the Sighting
    is held and previewFrame chose the way in beside a Finale Beacon, its
    ranking too, re-derived (check_ranking). In all of them, the
    flight past the mast and a stand-in mast's room (check_mast). And beside
    a Finale Beacon with the landing zone hemmed in round the team
    (FAR_WALLED, ALL_BUT_MAST_SIDE), which moves it to a flank (or, with
    every open place on the mast's side straight past it, to one of those,
    scored down but open, rather than in front under the walls): the cuts,
    the framing and the mast. And, every other bearing,
    with the climb's near views blocked (CLIMB_HEMMED): the Sighting, the
    cuts and the framing. And with you not moved to the mast (NOT_MOVED),
    the landing zone wherever you were looking (one of them on a hill over
    you): the cuts, the framing, the Sighting and the mast, and for a row
    there for a landing zone past the mast or off its line, that it lies
    there. And where walls
    leave only the way in over the team open, so previewFrame's mast rule
    picks it: the mast. And once each, the frames there for one rule
    (RULE_GUARDS): the same, or check_raise alone for one no way in reads
    for. A forced
    frame previewFrame would never fly (fr["flown"]) is only counted. Only
    the times each rule needs are flown, so this stays quick; --wide (WIDE)
    adds every NOT_MOVED frame at every bearing and the wide sets, and holds
    every frame it flies to the whole airframe in the picture as well
    (framed: check_airframe, Reduce Motion off and on, and where the frame
    rides beside the door, its no-ride twin's dust-off).
    Returns the problems (each kind of problem once per layout, with how
    often), the frame count, the Sighting's worst distances and pan, and the
    mast's numbers: the nearest the hub passes it in each layout, the nearest
    a landing zone is to a Finale Beacon's foot, the nearest a stand-in mast
    is to a fixed camera, and how many forced frames previewFrame would not
    fly."""
    found = {}
    count = 0
    worst = {"far": 0.0, "near": 0.0, "pan": 0.0, "fastest": None}
    masts = {"clear": {}, "gap": math.inf, "room": math.inf, "unflown": 0, "found": 0}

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
        return problems + check_ranking(fr)

    def framed(fr):
        # --wide: the whole airframe in the picture through Touchdown and the
        # dust-off (check_airframe), Reduce Motion off and on, and where the
        # frame rides beside the door, its no-ride twin's dust-off, held to the
        # end, as check() holds the examples.
        if not WIDE or not fr["flown"]:
            return []
        problems = check_airframe(fr, centre)[0] + check_airframe(fr, centre, reduced=True)[0]
        if fr.get("rideEye") is not None:
            bare = no_ride(fr)
            problems += ["no door seats: " + p for p in check_airframe(bare, centre, ("DustOff",))[0]
                         + check_airframe(bare, centre, ("DustOff",), reduced=True)[0]]
        return problems

    def found_you(fr):
        # Spotted as the game settles it, with you alone where the team boards
        # from and the frame's own mast (but for a guard with you inside it):
        # the helicopter in it too, unless you stand right against the mast.
        off = flat_distance(fr["board"], fr["beaconFoot"])
        if off < IN_THE_MAST:
            return []
        masts["found"] += 1
        return check_spotted(fr, centre, nose, with_heli=off > AGAINST_THE_MAST)[0]

    def shots(fr):
        return check_cuts(fr, centre, nose) + check_framing(fr, centre) + framed(fr) + found_you(fr)

    for k, team in enumerate(SWEEP_TEAMS):
        for layout in LAYOUTS:
            height = SWEEP_MASTS[k % len(SWEEP_MASTS)]
            for out_choice in (0, 1):
                for hover in (0.0, 6.0):
                    fr = example_frame(door_rest, layout, team, out_choice, hover, height)
                    note((layout, team, "outbound %d" % out_choice, "hover %g" % hover), shots(fr) + past_mast(fr))
                    count += 1
                # And a model with no door seats to ride beside: the dust-off's shot to the end.
                note((layout, team, "outbound %d" % out_choice, "no door seats"), shots(no_ride(fr)))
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
                note(label, sighting(fr, label) + past_mast(fr) + framed(fr))
                count += 1
            if layout == "beacon":
                for walled, where in ((FAR_WALLED, "far side"), (ALL_BUT_MAST_SIDE, "all but the mast side")):
                    fr = example_frame(door_rest, layout, team, None, 0.0, height, walled=walled)
                    note((layout, team, "landing zone hemmed in on the %s" % where), shots(fr) + past_mast(fr))
                    count += 1
                # The climb's near views blocked (CLIMB_HEMMED), every other
                # bearing: the Sighting and the shots either side of it.
                if k % 2 == 0:
                    fr = example_frame(door_rest, layout, team, None, 0.0, height, blocked=CLIMB_HEMMED)
                    label = (layout, team, "the climb's near views blocked", "mast %g" % height)
                    note(label, sighting(fr, label) + shots(fr))
                    count += 1
                # You not moved to the mast (no standing room near it): the
                # landing zone goes where you were looking, so it can sit
                # beside the mast with any shot looking past it.
                for where, stand, look, step, tall, every, *extra in NOT_MOVED:
                    if k % (1 if WIDE else every):
                        continue
                    fr = example_frame(door_rest, layout, team, None, 0.0, tall or height, stand=stand, look=look,
                                       inbound_step=step, walled=extra[0] if extra else frozenset(),
                                       rise=extra[1] if len(extra) > 1 else 0.0)
                    label = (layout, team, where, "mast %g" % (tall or height))
                    if flies(fr):
                        note(label, shots(fr) + sighting(fr, label) + past_mast(fr))
                    if len(extra) > 2 and past_the_mast(fr["board"], fr["lz"], fr["beaconFoot"]) != (extra[2] == "past"):
                        note(label, ["the landing zone lies %s the mast's line, where the row is there for one %s it"
                                     % ("on" if extra[2] == "off" else "off", extra[2])])
                    count += 1
                # Walls leaving only the way in over the team (and the mast)
                # open, so a port of previewFrame's mast rule that forgot the
                # mast would fly past it. The flight past the mast only:
                # walled like that the picks are the open-ground ones checked
                # above.
                over = max(range(8), key=lambda step: dot(compass(step), bearing(team)))
                fr = example_frame(door_rest, layout, team, None, 0.0, height,
                                   open_=tuple(1.0 if step == over else 0.0 for step in range(8)))
                note((layout, team, "only the way in over the team open"), past_mast(fr) + framed(fr))
                count += 1
    # The single frames there for one rule each (RULE_GUARDS).
    for where, team, args, *only in RULE_GUARDS:
        fr = example_frame(door_rest, "beacon", team, None, 0.0, **args)
        label = ("beacon", team, where)
        if only:
            note(label, check_raise(fr) + framed(fr))
        elif flies(fr):
            note(label, shots(fr) + sighting(fr, label) + past_mast(fr))
        count += 1
    for k, team in enumerate(SWEEP_TEAMS if WIDE else ()):
        if k % 2:
            continue
        for stand in WIDE_HUG:
            for look in range(0, 360, 15):
                for tall in (40.0, 200.0):
                    fr = example_frame(door_rest, "beacon", team, None, 0.0, tall, stand=stand, look=float(look))
                    label = ("beacon", team, "wide: %g studs off the mast, looking %d" % (stand, look), "mast %g" % tall)
                    if flies(fr):
                        note(label, shots(fr) + past_mast(fr))
                    count += 1
        for stand in WIDE_FAR_STANDS:
            for tall in WIDE_FAR_MASTS:
                for look in range(0, 360, 30):
                    fr = example_frame(door_rest, "beacon", team, None, 0.0, tall, stand=stand, look=float(look))
                    label = ("beacon", team, "wide: %g studs off the mast, looking %d" % (stand, look), "mast %g" % tall)
                    if flies(fr):
                        note(label, shots(fr) + sighting(fr, label) + past_mast(fr))
                    count += 1
        for stand in WIDE_PAST_STANDS:
            for opens in WIDE_PAST_OPEN:
                walled = frozenset((d, s) for d in LANDING_DISTANCES for s in range(12) if s not in opens)
                fr = example_frame(door_rest, "beacon", team, None, 0.0, SWEEP_MASTS[k % len(SWEEP_MASTS)],
                                   stand=stand, look=180.0, walled=walled)
                label = ("beacon", team, "wide: %g studs off the mast, facing it, open only %s" % (stand, opens))
                if flies(fr):
                    note(label, shots(fr) + past_mast(fr))
                count += 1
        # Every place pickLanding weighs forced as the landing zone, all the
        # others hemmed in: straight past the mast at WIDE_FORCED_PAST, and
        # every one at WIDE_FORCED_ALL, teams 90 degrees apart.
        tall = SWEEP_MASTS[k % len(SWEEP_MASTS)]
        for stand in sorted(set(WIDE_FORCED_PAST + WIDE_FORCED_ALL)):
            board = mul(bearing(team), 32)
            foot = add(board, mul(bearing(team), stand))
            for look in range(0, 360, 30):
                ahead = landing_forward(rotate_y(mul(bearing(team), -1), look), board, foot)
                for d in LANDING_DISTANCES:
                    for s in range(12):
                        spot = add(board, mul(rotate_y(ahead, s * 30), d))
                        past = past_the_mast(board, spot, foot)
                        if flat_distance(spot, foot) < CUT["LandingFromMast"] or not (
                                (past and stand in WIDE_FORCED_PAST) or (stand in WIDE_FORCED_ALL and k % 6 == 0)):
                            continue
                        fr = example_frame(door_rest, "beacon", team, None, 0.0, tall, stand=stand, look=float(look),
                                           walled=frozenset((d2, s2) for d2 in LANDING_DISTANCES for s2 in range(12)
                                                            if (d2, s2) != (d, s)))
                        label = ("beacon", team, "wide: %g studs off the mast, looking %d, landing %d out, step %d%s"
                                 % (stand, look, d, s, " (past it)" if past else ""), "mast %g" % tall)
                        if flies(fr):
                            note(label, shots(fr) + past_mast(fr))
                        count += 1
        # On a hill under a mast, its top 280-360 studs over you.
        for tall, rises in (WIDE_RISES if k % 4 == 0 else ()):
            for rise in rises:
                for stand in WIDE_RISE_STANDS:
                    for look in range(0, 360, 45):
                        fr = example_frame(door_rest, "beacon", team, None, 0.0, tall, stand=stand, look=float(look),
                                           rise=rise)
                        label = ("beacon", team, "wide: %g studs off a mast on a hill %g over you, looking %d"
                                 % (stand, rise, look), "mast %g" % tall)
                        if flies(fr) and sighting_reads(fr):
                            note(label, shots(fr) + sighting(fr, label) + past_mast(fr))
                        elif fr["flown"]:
                            # The warned case: all but the Sighting's own rules, the cuts into and out of
                            # it among them (nor its numbers in the report).
                            note(label, [p for p in shots(fr) + check_raise(fr) + past_mast(fr)
                                         if not p.startswith(("Sighting", "Beacon to Sighting"))])
                        count += 1
        for blocked in WIDE_CLIMBS:
            for stand, look in ((STAND, None), (40.0, 135.0), (80.0, 270.0), (160.0, 0.0)):
                for tall in (40.0, 120.0, 200.0):
                    fr = example_frame(door_rest, "beacon", team, None, 0.0, tall, stand=stand, look=look,
                                       blocked=blocked)
                    label = ("beacon", team, "wide: the climb hemmed in, %g studs off, looking %s" % (stand, look),
                             "mast %g" % tall)
                    if flies(fr):
                        note(label, shots(fr) + sighting(fr, label))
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


def figure(kit, root, pose, colour, fade, reach=None, gun=False, fold=None):
    """A block survivor at `root` (an R15 root's CFrame) in `pose`: in a hop
    its arms down (no clip), reaching as reach_at has them (`reach`),
    holding its gun up while it has it out (`gun`, gun_out), and sat in a
    door seat with its outer arm folding in (`fold`, fold_at's side and how
    far), as the controller folds it, and none while it is hidden."""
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
        ]
        rows += [("Arm", (0.95, 0.95, 1.9), at(x, -0.2, -0.6), colour) for x in (-1.45, 1.45)
                 if not (fold and x * fold[0] > 0)]
        if fold and fold[1] is not None:
            what, c, a, half = fold_arm(*fold)
            rows.append((what, tuple(2 * h for h in half), CF([[a[j][i] for j in range(3)] for i in range(3)], c),
                         colour))
    else:
        swing = 28 if pose == "run" else (12 if pose == "walk" else 0)
        hip = at(0, -1.0, 0)
        shoulder = at(0, 0.9, 0)
        rows += [
            ("Leg", (0.95, 2.0, 0.95), hip * at(-0.5, 0, 0) * ang(swing, 0, 0) * at(0, -1.0, 0), TROUSERS),
            ("Leg", (0.95, 2.0, 0.95), hip * at(0.5, 0, 0) * ang(-swing, 0, 0) * at(0, -1.0, 0), TROUSERS),
        ]
        if pose == "reach" and reach is not None:
            for what, c, a, half in reach_arms(*reach, slack=0.0):
                rows.append((what, tuple(2 * h for h in half), CF([[a[j][i] for j in range(3)] for i in range(3)], c),
                             SKIN if what == "Hand" else colour))
        else:
            rows.append(("Arm", (0.95, 2.0, 0.95), shoulder * at(-1.45, 0, 0) * ang(-swing, 0, 0) * at(0, -1.0, 0),
                         colour))
            if gun:
                # The hold clip's right arm out level, the biggest gun in its hand (FIGURE's "gun").
                rows += [("Arm", (0.95, 0.95, 2.0), at(1.45, 0.9, -1.0), colour),
                         ("Gun", (0.5, 0.95, GUN_AHEAD + GUN_BACK),
                          at(1.45, 0.875, -2.0 + HAND / 2 + (GUN_BACK - GUN_AHEAD) / 2), (40, 40, 44))]
            else:
                rows.append(("Arm", (0.95, 2.0, 0.95), shoulder * at(1.45, 0, 0) * ang(swing, 0, 0) * at(0, -1.0, 0),
                             colour))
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
    # One for each place a stand-in can take (PassengerCap, eight).
    colours = [(60, 110, 170), (70, 150, 80), (140, 80, 170), (214, 128, 40),
               (190, 60, 60), (50, 160, 160), (200, 180, 60), (150, 150, 150)]
    set_stows(fr, plans, footprint_of(heli_kit))  # each gun put away when the controller would (gun_out)

    def scene_kit(t):
        cf = helicopter(t, fr)
        kit = Kit()
        kit.lights = dict(heli_kit.lights)
        kit.lights.update(tower_kit.lights)
        main_spin = main_pivot * ang(0, (t * CUT["RotorDegreesPerSecond"]) % 360, 0) * inverse(main_pivot)
        tail_spin = tail_pivot * ang(0, (t * CUT["TailDegreesPerSecond"]) % 360, 0) * inverse(tail_pivot)
        on = searchlight(t)[0]
        aimed = None
        mount = (cf * housing_rest).p
        direction = light_direction(cf, (cf * lens_rest).axis([1, 0, 0]), mount, fr, t)
        if direction is not None:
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
            figure(kit, root, pose, colour, fade, reach_at(plan, t) if pose == "reach" else None,
                   pose in ("stand", "run") and gun_out(plan, t), fold_at(plan, t) if pose == "sit" else None)
        return kit, cf

    return scene_kit


LAYOUT_NAMES = {"beacon": "Finale Beacon", "standin": "stand-in mast"}


def storyboard(path, fr, heli_kit, tower_kit, plans, centre, layout="beacon"):
    from modelkit import render_frames

    scene_kit = make_scene(fr, heli_kit, tower_kit, plans)
    moments = [
        (1.3, "BEACON  -  up the radio mast (%s)" % LAYOUT_NAMES[layout]),
        (3.9, "BEACON  -  the red lights"),
        (5.6, "SIGHTING  -  its light hunting the ground"),
        (7.3, "SIGHTING  -  it sees the signal"),
        (9.2, "INBOUND  -  banking in"),
        (11.2, "INBOUND  -  the flare"),
        (13.6, "SPOTTED  -  it finds you"),
        (16.6, "TOUCHDOWN  -  setting down"),
        (19.5, "BOARDING  -  run for it"),
        (20.8, "BOARDING  -  climbing in"),
        (22.9, "BOARDING  -  the whole team in"),
        (25.0, "DUST OFF  -  lifting away"),
        (26.1, "AWAY  -  riding out in the door"),
        (27.4, "AWAY  -  the ground falling away"),
        (29.0, "FADE  -  what it fades out on"),
    ]
    import tempfile

    from PIL import Image, ImageDraw, ImageFont

    # Each panel drawn on its own, so the searchlight's Beam can go over it
    # (draw_beam), then captioned and laid out as render_frames lays a sheet.
    W, H, cols = 800, 450, 3
    sheet = Image.new("RGB", (W * cols, H * ((len(moments) + cols - 1) // cols)), (11, 10, 8))
    try:
        font = ImageFont.truetype("DejaVuSans-Bold.ttf", 26)
    except Exception:
        font = ImageFont.load_default()
    work = tempfile.mkdtemp(prefix="cutscene_board_")
    for index, (t, label) in enumerate(moments):
        kit, cf = scene_kit(t)
        pos, look, fov, _, _ = camera(t, fr, False, cf * centre)
        tile = os.path.join(work, "panel.png")
        render_frames([(kit, True, tuple(pos), tuple(look), fov, "")], tile, lit_color=(255, 224, 172),
                      tile=(W, H), cols=1, ground=GROUND, letterbox=CUT["Letterbox"], fog=0.008, labels=False)
        im = draw_beam(Image.open(tile).convert("RGB"), kit, fr, t, pos, look, fov, CUT["Letterbox"])
        d = ImageDraw.Draw(im)
        d.rectangle([0, H - 46, W, H], fill=(11, 10, 8))
        d.text((18, H - 40), "%.1fs  %s" % (t, label), fill=(255, 176, 66), font=font)
        sheet.paste(im, ((index % cols) * W, (index // cols) * H))
    os.remove(os.path.join(work, "panel.png"))
    os.rmdir(work)
    sheet.save(path)
    print("rendered", path)


# CutsceneController's Beam, which the renderer does not draw (it draws the
# SpotLight's own shaft, out to its 60-stud range): from the lens to where a
# ray from it lands (here only the ground) or out to its reach, BEAM_WIDTH0
# studs wide there and as wide as CutsceneTimeline.beam has it at the far end,
# facing the camera, its transparency BEAM_TRANSPARENCY along it, added over
# the picture (LightEmission 1) and fogged as the picture is.
BEAM_COLOR = (235, 242, 255)
BEAM_WIDTH0 = 0.9
BEAM_TRANSPARENCY = ((0.0, 0.55), (0.7, 0.85), (1.0, 1.0))
BEAM_FOG = 0.008  # the storyboard's night fog, per stud


def beam_ends(kit, fr, t):
    """Where the Beam runs at t, and its far end's width; None while it is off."""
    lens = next((row for row in kit.parts if row["name"] == "Searchlight"), None)
    if lens is None or not lens.get("lamp"):
        return None
    origin, direction = lens["cf"].p, lens["cf"].axis([1.0, 0.0, 0.0])
    reach, width = beam(t)
    if direction[1] < -1e-6:
        reach = min(reach, (origin[1] - fr["lz"][1]) / -direction[1])
    return origin, add(origin, mul(direction, reach)), width


def draw_beam(im, kit, fr, t, pos, look, fov, letterbox):
    """im with the searchlight's Beam added over it, seen from the camera."""
    import numpy as np
    from PIL import Image, ImageDraw

    ends = beam_ends(kit, fr, t)
    if ends is None:
        return im
    a, b, width1 = ends
    drawn = night_shaft(pos, look, a) if shot_at(t) == "Spotted" else 1.0
    W, H = im.size
    f = unit(sub(look, pos))
    r = unit(cross(f, UP))
    u = cross(r, f)
    k = 1 / math.tan(math.radians(fov) / 2)

    def screen(p):
        d = sub(p, pos)
        z = dot(d, f)
        if z < 0.3:
            return None
        return ((dot(d, r) / z * k / (W / H) * 0.5 + 0.5) * W, (0.5 - dot(d, u) / z * k * 0.5) * H)

    def opacity(x):
        for (x0, v0), (x1, v1) in zip(BEAM_TRANSPARENCY, BEAM_TRANSPARENCY[1:]):
            if x <= x1:
                return 1 - (v0 + (v1 - v0) * (x - x0) / (x1 - x0))
        return 0.0

    axis = sub(b, a)
    layer = np.zeros((H, W))
    pieces = 32
    for i in range(pieces):
        x0, x1 = i / pieces, (i + 1) / pieces
        alpha = drawn * opacity((x0 + x1) / 2) * math.exp(-BEAM_FOG * max(dot(sub(lerp(a, b, (x0 + x1) / 2), pos), f) - 6, 0))
        corners = []
        for x in (x0, x1):
            p = lerp(a, b, x)
            across = cross(axis, sub(p, pos))
            if length(across) < 1e-9:
                break
            across = mul(unit(across), (BEAM_WIDTH0 + (width1 - BEAM_WIDTH0) * x) / 2)
            corners.append((add(p, across), sub(p, across)))
        if len(corners) < 2 or alpha <= 0.002:
            continue
        quad = [screen(corners[0][0]), screen(corners[1][0]), screen(corners[1][1]), screen(corners[0][1])]
        if None in quad:
            continue
        mask = Image.new("L", (W, H), 0)
        ImageDraw.Draw(mask).polygon(quad, fill=int(round(255 * alpha)))
        layer = np.maximum(layer, np.asarray(mask, float) / 255)
    bar = int(round(H * letterbox))
    if bar:
        layer[:bar] = 0
        layer[H - bar:] = 0
    picture = np.asarray(im, float) + layer[..., None] * np.array(BEAM_COLOR, float)[None, None, :]
    return Image.fromarray(np.clip(picture, 0, 255).astype(np.uint8))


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
        (SHOT["DustOff"][0] + 0.3, SHOT["Fade"][0] - 0.1, CUT["PilotDustOff"]),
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
    im = draw_beam(Image.open(path).convert("RGB"), kit, a["frame"], t, pos, look, fov, bars)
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
    look_state, shot_state, shot_from = None, None, None
    count = int(CUT["Duration"] * fps)
    for index in range(count):
        t = index / fps
        cf = helicopter(t, fr)
        pos, target, fov, tracks, moves = camera(t, fr, False, cf * centre)
        shot = shot_at(t)
        cut = shot != shot_state
        if cut and not moves and shot_from is not None and length(sub(pos, shot_from)) < 0.01:
            # The camera goes straight on through this change of shot, standing
            # where it stood (the dust-off into Away and the fade with no door
            # seats to ride beside): no cut, and its look keeps easing.
            cut = False
        shot_from = None if moves else pos
        if cut or look_state is None or not tracks:
            look_state = target
        else:
            alpha = 1 - math.exp(-(1 / fps) / max(CUT["LookSmoothing"], 1e-3))
            look_state = lerp(look_state, target, alpha)
        shot_state = shot
        # The bars whole from the first frame, under the opening black, as
        # CutsceneController's driveScreen draws them: the picture comes up
        # already framed.
        bars = CUT["Letterbox"]
        jobs.append((index, t, pos, look_state, fov, bars))

    work = tempfile.mkdtemp(prefix="cutscene_frames_")
    _ANIMATION.update(scene=scene, dir=work, tile=tile, frame=fr)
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
    RIDE.update(ride_from_kit(heli.kit))
    AIRFRAME_CORNERS[:] = airframe_corners(heli.kit)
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
    # And the ends of it a Reduce Motion dust-off frames by, CutsceneTimeline's SKIDS and FIN.
    for part, point in (("Skid Cap", SKIDS), ("Fin Cap", FIN)):
        if min(math.hypot(c[1] - point[1], c[2] - point[2]) for c in AIRFRAME_CORNERS if c[3] == part) > 1e-3:
            problems.append("the model's %s is not at %s, SKIDS or FIN here and in CutsceneTimeline" % (part, point))
    problems += check_shake()
    problems += check_lenses()
    examples = {}
    door = door_geometry(heli.kit)
    for layout in LAYOUTS:
        fr = example_frame(door_rest, layout)
        plans = plan_boarders(fr, team_starts(fr), heli.kit)
        # Its Spotted as the game settles it for that team (you first), and as it
        # plays with nothing settled; and from here on settled among what the
        # storyboard draws round them, so what is drawn is what is checked.
        team = [survivor(add(start, [0, 2.5, 0])) for start in reversed(team_starts(fr))]
        problems += ["%s layout: %s" % (layout, p) for p in check_spotted(fr, centre, nose, team, with_heli=False)[0]
                     + check_framing(fr, centre) + check_cuts(fr, centre, nose)]
        fr = settle_spotted(fr, team, 0, Surroundings(mast=mast_of(fr, drawn=True)))[0]
        examples[layout] = (fr, plans)
        found, stats = check(fr, centre, plans, nose, door)
        found += check_ride(fr, heli.kit)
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
            print("    from the dust-off on, speeding up or turning at most %.0f studs/s/s (limits %g studs/s and %g"
                  " studs/s/s)" % (stats["accel"], TOP_SPEED, TOP_ACCEL))
            print("    the rotor's hub at least %.1f studs from the mast's axis below its top; the landing zone %.1f"
                  " from its foot" % (stats["mast"], stats["lz_foot"])
                  + ("" if stats["room"] is None else "; the nearest fixed camera %.1f from it" % stats["room"]))

    # The night light, in the examples and by a mast tall enough to have the
    # Sighting's helicopter 400 studs out (check_night).
    tall = [("a %g-stud mast, team at %g" % (NIGHT_MAST, team), example_frame(door_rest, "beacon", team, None, 0.0, NIGHT_MAST))
            for team in (0.0, 90.0, EXAMPLE_TEAM)]
    found, furthest = check_night([(LAYOUT_NAMES[k], examples[k][0]) for k in LAYOUTS] + tall, centre)
    problems += ["night: " + p for p in found]
    print("  at night the helicopter reads up to %.0f studs out in the Sighting and into Inbound, by an edge, a body and"
          % furthest)
    print("    lamps nothing in front of it shows through, and no light but the airframe's own two; nothing by day")

    # The whole airframe in the picture through Touchdown and the dust-off, on
    # open ground every AIRFRAME_BEARING degrees round (check_airframe).
    framed, reach, sides, reach_rm = {}, 0.0, 0.0, [0.0, 0.0]
    frames = airframe_frames(door_rest)
    for label, fr in frames:
        found, (most, side) = check_airframe(fr, centre)
        reach, sides = max(reach, most), max(sides, side)
        for twin in (fr, no_ride(fr)):
            still, (most, side) = check_airframe(twin, centre, ("DustOff",) if twin is not fr else AIRFRAME_SHOTS,
                                                 reduced=True)
            found += ["no door seats: " + p for p in still] if twin is not fr else still
            reach_rm[0], reach_rm[1] = max(reach_rm[0], most), max(reach_rm[1], side)
        for p in found:
            entry = framed.setdefault(re.sub(r"-?\d+(\.\d+)?", "#", p), [0, p, label])
            entry[0] += 1
    problems += ["airframe: %s (%s; %d of %d frames like it)" % (p, ", ".join(str(x) for x in label), n, len(frames))
                 for n, p, label in framed.values()]
    print("  the whole airframe in the picture through Touchdown and the dust-off, on open ground (%d frames: the"
          % len(frames))
    print("    team every %d degrees round, both layouts, hover %s): at most %.2f of the way to the bars, %.2f to"
          % (AIRFRAME_BEARING, " and ".join("%g" % h for h in AIRFRAME_HOVERS), reach, sides))
    print("    the sides; with Reduce Motion on, and without door seats too, at most %.2f and %.2f" % tuple(reach_rm))

    # The boarding at a door 2, 4 and 6 studs up and DoorRiseMax up, every
    # team size; on open ground a teammate walking off and another coming in
    # before their runs, one out past the Boarding camera and one where it
    # stands; the team spread other ways at two more bearings; and, in full
    # 3D, the biggest teams (board_frames).
    latest, boarded, solid = 0.0, 0, 0
    for label, fr, starts, step in board_frames(door_rest, examples["beacon"][0], "--wide" in sys.argv):
        plans = plan_boarders(fr, starts, heli.kit)
        problems += ["boarding, %s: %s" % (label, p) for p in check_boarding(fr, centre, plans, door)]
        if step is not None:
            problems += ["boarding, %s: %s" % (label, p) for p in check_bodies(fr, plans, door, step)]
            solid += 1
        latest = max([latest] + [p["sit_end"] for p in plans])
        boarded += 1
    problems += ["boarding: " + p for p in check_team()]
    problems += ["boarding: " + p for p in check_order(examples["beacon"][0], heli.kit)]
    problems += ["boarding: " + p for p in check_lens()]
    print("  boarded %d more frames (%d in full 3D): doors 2, 4, 6 and %g studs up, teams of 1 to %d, a"
          % (boarded, solid, CUT["DoorRiseMax"], BOARD_TEAMS[-1]))
    print("    teammate moving before their run, one past the Boarding camera and one where it stands, the team")
    print("    in a cluster, spread wide, near the door and on the far side; all sat by %.2f (the dust-off at %.1f)"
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

    found, settled, turned = check_spotted_scenes(door_rest, centre, nose)
    problems += found
    print("  Spotted settled in %d of those frames, you alone, and in %d with one to four survivors round a lattice"
          % (masts["found"], settled))
    print("    mast, its hut, a building, walls, low cover and a roof, with two studs between two of those, and in")
    print("    helmets: %d of those shots without the helicopter in it" % turned)
    if problems:
        for p in problems[:30]:
            print("  PROBLEM:", p)
        if len(problems) > 30:
            print("  ... and %d more" % (len(problems) - 30))
        sys.exit(1)
    print("  no jumps; the camera stays above ground; each shot's subject is in frame; all sat before the dust-off;")
    print("  every cut keeps the helicopter facing the same way and moves the camera enough not to jump; the")
    print("  opening cut is made under full black; the Sighting reads through fog and never whips; the approach,")
    print("  the hover, the descent and the dust-off are not watched through the mast; Spotted shows you and the")
    print("  others, no mast, wall, teammate or shoulder of your own in front of your face nor anybody's head in")
    print("  front of the helicopter;")
    print("  the searchlight and the camera's sway never snap; the ride out stands clear of the airframe and the")
    print("  rotors, the door's sitters whole and in focus in its frame (and without door seats, or where the")
    print("  cut into it would cross the line, the dust-off's shot to the end); the rotor never passes through the")
    print("  mast, nor lands beside it; a stand-in mast leaves the team and every camera their room; the whole")
    print("  airframe stays")
    print("  between the bars through Touchdown and the dust-off; the lenses, the sway, the buffet and the")
    print("  flight's pace stay within their limits;")
    print("  every boarder has a place (you always), hops no higher than HopMaxRise with the feet over the sill")
    print("  and the head under the door's top, never moves faster than %.0f studs/s, keeps %.0f studs from"
          % (SPRINT_MAX, ROOM))
    print("  everybody outside the hull, runs clear of the Boarding camera and %g studs clear of the airframe's"
          % CUT["FootClear"])
    print("  footprint (%g of the radio mast's foot), its stand-in appearing on its body; is faded with the lens"
          % CUT["MastRunClear"])
    print("  in it, and in full 3D never goes into the airframe (by more than")
    print("  %.2f) or anybody else (%.1f, arms passing %.1f)" % (TOL, BRUSH, ARM_BRUSH))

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
