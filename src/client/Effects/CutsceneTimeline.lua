--!strict
--[[
	CutsceneTimeline — where the helicopter is, and where the camera looks, at
	any moment of the escape cutscene.

	Pure: Vector3 and CFrame arithmetic on a Frame and a time, and nothing
	else. No instance is read and nothing is written (but spottedKept, a
	weak-keyed memo of spottedPoint's answer for each frame table, which
	never changes an answer), so CutsceneController can sample it every
	frame and scripts/cutscene_previz.py can port it and check every shot
	without Roblox.

	── THE FRAME ───────────────────────────────────────────────────────────────
	Everything is placed relative to the landing zone and the radio mast, so
	the same thirty seconds play on any map from any direction:

	  lz          the point on the ground the helicopter sets down on
	  facing      the nose's direction once it has landed (horizontal, unit).
	              The open door is on the LEFT, so `facing` is chosen to put
	              the door toward the people boarding
	  inbound     where it comes from: the approach starts out along +inbound
	  approachHeight
	              how high over lz the approach starts, and the Sighting cruises
	              (optional; the config's ApproachHeight when absent): raised
	              for a team far out from a very tall mast (previewFrame)
	  cruiseHeight
	              how high over lz it cruises before the Sighting, coming down
	              through the Sighting's turn onto the approach's start
	              (optional; level with that when absent): over a raised
	              approach, for a top light more than ApproachRaiseMax +
	              ApproachBelowTop over lz (previewFrame), at most
	              CruiseDropMax over the approach's start
	  outbound    where it leaves along
	  hover       skid height above lz when "landed" (0 = skids on the ground;
	              a little more where the ground under it is not flat)
	  board       the centre of the people boarding
	  door        where the open door is once it has landed
	  beacon      the radio mast's top red light: the signal it comes for
	  beaconFoot  the ground straight below that light
	  beaconView  which way the camera stands off the mast (horizontal, unit):
	              away from where the helicopter turns toward it, so the light
	              and the helicopter line up in one shot
	  beaconIn, beaconOut, beaconOffset
	              how far from the mast the climb ends and starts, and how far
	              to one side it sits: grown with the mast's height (optional;
	              the config's BeaconStand* numbers when absent)
	  doorFloor   the height of the ground outside the open door (optional;
	              lz's when absent)
	  rideEye, rideLook
	              where the Away shot's camera rides and the point it looks at,
	              both over the helicopter's pivot (optional: rideView's, set
	              for a model with door seats to ride beside where the cut
	              into it keeps the line, rideKeepsLine; without them the
	              dust-off's distant shot holds to the end)
	  spotted     where Spotted's camera stands and whose heads its look keeps
	              in the picture, settled just before the shot from what is
	              really round the team (optional: CutsceneSpotted's; without
	              it the camera stands where spottedPoint has it and looks
	              straight at the helicopter)

	── THE SHOTS (CampaignConfig.Cutscene.Shots) ───────────────────────────────
	  Dip        0.0–0.6   held black, then up on the foot of the mast
	  Beacon     0.6–4.4   the camera climbs the mast to its blazing red lights
	  Sighting   4.4–7.6   over the top light it finds the helicopter out over
	                       the map, banking round toward the signal, its
	                       searchlight hunting the ground ahead
	  Inbound    7.6–11.6  it comes in low over the rooftops, banking, and flares,
	                       the searchlight still hunting
	  Spotted    11.6–15.2 it hovers, turns to the team, the searchlight finds them
	  Touchdown  15.2–19.0 it sets down and turns its door to them
	  Boarding   19.0–23.4 the team climbs in
	  DustOff    23.4–25.9 it lifts off the landing zone in its rotor wash
	  Away       25.9–28.4 riding with it just outside the open door, the team
	                       sat in it, legs over the side, the ground falling
	                       away below them as it noses over and goes
	  Fade       28.4–30.0 to black on that

	Every cut keeps the helicopter facing the same way on screen: from
	Inbound on, each camera stands on the side of it the team is on, so the
	shots never cross the line between them. The ride out sees it from
	beside its open door, facing left on screen as it does from the
	dust-off's camera on that side while it leaves ahead; one that turned
	round to leave often shows the dust-off its other side, and the cut
	would cross the line, so a frame rides only where the cut into it keeps
	the line (rideKeepsLine), and elsewhere the dust-off's shot holds to
	the end. scripts/cutscene_previz.py checks that at every cut, and that no
	cut is a small shift of the same picture.

	The helicopter's pivot is on the ground under its rotor with the nose down
	-Z, so every CFrame here is a position and a nose direction, then pitch
	(positive = nose up) and roll (positive = right side up) about the body.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CampaignConfig = require(Shared.Config.CampaignConfig)

local CUT = CampaignConfig.Cutscene
local UP = Vector3.yAxis

--[[ Spotted's camera as CutsceneSpotted settles it: where it stands (`eye`);
     the points its look keeps in the picture, the bottom and the top of each
     head it shows (`heads`); what it looks at where it films the survivors
     alone, with the helicopter out of the picture (`at`: nil where it looks
     past them at the helicopter); the longest its lens closes to, in
     degrees, or some of that would be cut off (`lens`, SpottedFovEnd where
     nothing is, and wider than Fov where that alone holds them all); and
     where the searchlight comes to rest, among those it shows (`light`). ]]
export type Spotted = {
	eye: Vector3,
	heads: { Vector3 },
	at: Vector3?,
	lens: number,
	light: Vector3,
}

export type Frame = {
	lz: Vector3,
	facing: Vector3,
	inbound: Vector3,
	approachHeight: number?,
	cruiseHeight: number?,
	outbound: Vector3,
	hover: number,
	board: Vector3,
	door: Vector3,
	beacon: Vector3,
	beaconFoot: Vector3,
	beaconView: Vector3,
	beaconIn: number?,
	beaconOut: number?,
	beaconOffset: number?,
	doorFloor: number?,
	rideEye: Vector3?,
	rideLook: Vector3?,
	spotted: Spotted?,
}

local CutsceneTimeline = {}

-- ── easing ──────────────────────────────────────────────────────────────────

local function clamp01(x: number): number
	return math.clamp(x, 0, 1)
end

local function smooth(x: number): number
	x = clamp01(x)
	return x * x * (3 - 2 * x)
end

local function easeOut(x: number): number
	x = clamp01(x)
	return 1 - (1 - x) ^ 3
end

local function easeInOut(x: number): number
	x = clamp01(x)
	if x < 0.5 then
		return 4 * x * x * x
	end
	return 1 - (-2 * x + 2) ^ 3 / 2
end

--[[ How far through [from, to] t is, 0 to 1. ]]
local function along(t: number, from: number, to: number): number
	return clamp01((t - from) / (to - from))
end

local function flat(v: Vector3): Vector3
	local h = Vector3.new(v.X, 0, v.Z)
	if h.Magnitude < 1e-4 then
		return -Vector3.zAxis
	end
	return h.Unit
end

--[[ The heading between two horizontal directions, turned the short way. ]]
local function turn(from: Vector3, to: Vector3, alpha: number): Vector3
	local a = math.atan2(-from.X, -from.Z)
	local b = math.atan2(-to.X, -to.Z)
	local delta = (b - a + math.pi) % (2 * math.pi) - math.pi
	local yaw = a + delta * clamp01(alpha)
	return Vector3.new(-math.sin(yaw), 0, -math.cos(yaw))
end

--[[ A body at `position` with its nose along the horizontal `forward`, then
     pitched and rolled in degrees. ]]
local function body(position: Vector3, forward: Vector3, pitch: number, roll: number): CFrame
	return CFrame.lookAt(position, position + flat(forward))
		* CFrame.Angles(math.rad(pitch), 0, 0)
		* CFrame.Angles(0, 0, math.rad(roll))
end

--[[ Part of the way from one direction to another, along the arc between. ]]
local function turnDirection(from: Vector3, to: Vector3, alpha: number): Vector3
	local cosine = math.clamp(from:Dot(to), -1, 1)
	local angle = math.acos(cosine)
	if angle < 1e-3 then
		return to
	end
	local sine = math.sin(angle)
	if sine < 1e-3 then
		local mixed = from:Lerp(to, alpha)
		return if mixed.Magnitude > 1e-3 then mixed.Unit else from
	end
	return (from * math.sin((1 - alpha) * angle) + to * math.sin(alpha * angle)) / sine
end

-- ── the shots ───────────────────────────────────────────────────────────────

local SHOT: { [string]: any } = {}
for _, shot in CUT.Shots do
	SHOT[shot.name] = shot
end

--[[ The dust-off's flight keeps a window of its own, whichever shots film
     it: from DustOff's start, FlyOutSeconds long, over which it noses over
     and peels away and the dust-off's lens closes in on it. It flies on
     through the fade at FlyOutSpeed (dustOffRun). ]]
local FLIGHT_OUT = { from = SHOT.DustOff.from, to = SHOT.DustOff.from + CUT.FlyOutSeconds }

--[[ The name of the shot at t: "Dip" before the first, "Done" after the last. ]]
function CutsceneTimeline.shotAt(t: number): string
	if t < CUT.Shots[1].from then
		return "Dip"
	end
	for _, shot in CUT.Shots do
		if t < shot.to then
			return shot.name
		end
	end
	return "Done"
end

-- ── the helicopter ──────────────────────────────────────────────────────────

local function startPoint(frame: Frame): Vector3
	return frame.lz + frame.inbound * CUT.ApproachDistance + UP * (frame.approachHeight or CUT.ApproachHeight)
end

local function hoverPoint(frame: Frame): Vector3
	return frame.lz + UP * CUT.HoverHeight
end

local function parkedPoint(frame: Frame): Vector3
	return frame.lz + UP * frame.hover
end

local function liftPoint(frame: Frame): Vector3
	return frame.lz + UP * CUT.LiftHeight
end

--[[ The approach: an ease-out run from far and high down to the hover point,
     bowed to one side so it arrives in a gentle banking arc rather than down
     a ruler line. Returns the position and the direction of travel. ]]
local function approach(frame: Frame, u: number): (Vector3, Vector3)
	local p0 = startPoint(frame)
	local p1 = hoverPoint(frame)
	local side = frame.inbound:Cross(UP)
	local e = easeOut(u)
	local position = p0:Lerp(p1, e) + side * (math.sin(math.pi * e) * CUT.ApproachCurve)
	local travel = (p1 - p0) + side * (CUT.ApproachCurve * math.pi * math.cos(math.pi * e))
	return position, flat(travel)
end

local function faceTeam(frame: Frame): Vector3
	return flat(frame.board - hoverPoint(frame))
end

--[[ Where the run out from the top of the lift is at time t: toward the
     point FlyOutDistance out along the way out and FlyOutClimb up, which
     only sets its direction, speeding up from a standstill to FlyOutSpeed
     over FlyOutRamp seconds (the speed eased in and out, so it leaves the
     lift as gently as it settles at full speed) and holding that through
     the fade. ]]
local function dustOffRun(frame: Frame, t: number): Vector3
	local after = math.max(t - (FLIGHT_OUT.from + CUT.LiftSeconds), 0)
	local ramp, speed = CUT.FlyOutRamp, CUT.FlyOutSpeed
	local x = math.min(after / ramp, 1)
	local run = speed * ramp * (x ^ 3 - x ^ 4 / 2)
	if after > ramp then
		run = speed * ramp / 2 + speed * (after - ramp)
	end
	local lift = liftPoint(frame)
	local goal = frame.lz + frame.outbound * CUT.FlyOutDistance + UP * CUT.FlyOutClimb
	return lift + (goal - lift).Unit * run
end

--[[ Before the approach: cruising across the far side of the map, then a
     tight banking turn toward the signal that ends exactly where the approach
     starts, already heading down it. The turn goes the way the approach goes
     on turning, so the two read as one sweep, and it is tight so the whole
     of it stays near enough to the mast to read through fog. Where the frame
     sets a cruiseHeight (a raised approach under a top light very high over
     the landing zone, previewFrame), it cruises that high and comes down
     through the turn onto the approach's start, smoothly from level and
     onto it, so the first half of the Sighting's swing, which keeps the
     light in the frame, finds it not far below the light. Returns the
     position, the heading, and the roll in degrees. ]]
local function cruise(frame: Frame, t: number): (Vector3, Vector3, number)
	local sighting = SHOT.Sighting
	local angle = math.rad(CUT.SightingTurn)
	local radius = CUT.CruiseSpeed * (sighting.to - sighting.from) / angle
	local finish = startPoint(frame)
	local _, ahead = approach(frame, 0)
	local inward = -frame.inbound:Cross(UP)
	inward -= ahead * inward:Dot(ahead)
	inward = if inward.Magnitude > 1e-4 then inward.Unit else ahead:Cross(UP)
	local u = along(t, sighting.from, sighting.to)
	local phi = angle * (1 - u)
	local heading = ahead * math.cos(phi) - inward * math.sin(phi)
	local position = finish + inward * radius - (inward * math.cos(phi) + ahead * math.sin(phi)) * radius
	if t < sighting.from then
		position -= heading * (CUT.CruiseSpeed * (sighting.from - t))
	end
	-- At most CruiseDropMax down, at its steepest under 40 degrees.
	local high = frame.cruiseHeight
	if high then
		position += UP * ((high - (frame.approachHeight or CUT.ApproachHeight)) * (1 - smooth(u)))
	end
	--[[ Banked into the turn: level before it, and level again as it lines up.
	     The turn's centre stays on one side of it all the way round (the side
	     `inward` is of the heading it ends on), so the bank does too. ]]
	local roll = (if inward:Dot(ahead:Cross(UP)) > 0 then -1 else 1)
		* CUT.SightingBank
		* math.sin(math.pi * u)
	return position, heading, roll
end

--[[ Where the camera hangs for the sighting: beside the mast's top light, on
     the side away from the helicopter, a little off the line through it. ]]
local function sightingPoint(frame: Frame): Vector3
	return frame.beacon
		+ frame.beaconView * (frame.beaconIn or CUT.BeaconStandIn)
		+ frame.beaconView:Cross(UP) * (frame.beaconOffset or CUT.BeaconOffset)
		+ UP * 0.5
end

--[[ The helicopter's pivot CFrame at time t. ]]
function CutsceneTimeline.helicopter(t: number, frame: Frame): CFrame
	local inbound = SHOT.Inbound
	local spotted = SHOT.Spotted
	local touchdown = SHOT.Touchdown
	local boarding = SHOT.Boarding
	local dustOff = SHOT.DustOff

	if t < inbound.from then
		local position, heading, roll = cruise(frame, t)
		return body(position, heading, -CUT.CruiseNoseDown, roll)
	end

	if t < inbound.to then
		local u = along(t, inbound.from, inbound.to)
		local position, travel = approach(frame, u)
		local e = easeOut(u)
		--[[ Banked into the arc: hardest while it is fast, level by the time it
		     flares. The arc always curves back toward -side, so the bank is
		     always to that side. ]]
		local right = flat(travel):Cross(UP)
		local side = frame.inbound:Cross(UP)
		local toward = if (-side):Dot(right) >= 0 then -1 else 1
		local roll = toward * CUT.MaxBank * math.sin(math.pi * e) * (1 - 0.6 * e)
		local pitch = -CUT.CruiseNoseDown + (CUT.CruiseNoseDown + CUT.Flare) * smooth((u - 0.65) / 0.35)
		return body(position, travel, pitch, roll)
	end

	if t < spotted.to then
		local _, arrival = approach(frame, 1)
		local heading = turn(arrival, faceTeam(frame), smooth(along(t, spotted.from, spotted.from + 1.6)))
		-- A slow bob while it hangs there, calmed to nothing for the descent.
		local calm = 1 - smooth(along(t, spotted.to - 0.8, spotted.to))
		local bob = math.sin((t - spotted.from) * (2 * math.pi / 2.4)) * 0.35 * calm
		local settle = CUT.Flare * (1 - smooth(along(t, spotted.from, spotted.from + 1.2)))
		return body(hoverPoint(frame) + UP * bob, heading, settle, 0)
	end

	if t < touchdown.to then
		local u = along(t, touchdown.from, touchdown.to)
		local position = hoverPoint(frame):Lerp(parkedPoint(frame), easeInOut(u))
		local heading =
			turn(faceTeam(frame), frame.facing, smooth(along(t, touchdown.from, touchdown.from + 2.5)))
		-- A small flare as it slows over the spot, level for the skids.
		local pitch = 3 * math.sin(math.pi * smooth((u - 0.45) / 0.55))
		return body(position, heading, pitch, 0)
	end

	if t < boarding.to then
		return body(parkedPoint(frame), frame.facing, 0, 0)
	end

	-- Dust off, and on through the fade.
	local liftEnd = dustOff.from + CUT.LiftSeconds
	if t < liftEnd then
		local u = along(t, dustOff.from, liftEnd)
		local position = parkedPoint(frame):Lerp(liftPoint(frame), easeInOut(u))
		local heading = turn(frame.facing, frame.outbound, smooth(u))
		return body(position, heading, -3 * smooth(u), 0)
	end
	local u = (t - liftEnd) / (FLIGHT_OUT.to - liftEnd)
	--[[ Nosed over to NoseDown as it speeds up, and back up to ClimbNoseDown
	     over the second after it reaches FlyOutSpeed (dustOffRun): the
	     attitude of a helicopter holding its speed, not gaining it. ]]
	local holding = smooth(along(t, liftEnd + CUT.FlyOutRamp, liftEnd + CUT.FlyOutRamp + 1))
	local pitch = -3 - (CUT.NoseDown - 3) * smooth(u / 0.25) + (CUT.NoseDown - CUT.ClimbNoseDown) * holding
	local roll = CUT.PeelBank * math.sin(math.pi * clamp01(u / 1.4))
	return body(dustOffRun(frame, t), frame.outbound, pitch, roll)
end

-- ── the searchlight ─────────────────────────────────────────────────────────

--[[ The searchlight at t: whether it is on; how far it is turned onto the
     team, 0 to 1; the yaw in degrees it hunts by either side of them, wide at
     first and narrowing to nothing by SweepHold, when it has found them and
     holds; and the yaw and the dip in degrees it hunts the ground by on the
     way in, either side of where it was built (forward and down, a landing
     light): the yaw about the airframe's own up axis, the dip (down is
     positive) about the light's own level axis.

     On from the first frame, so the departing helicopter reads as a light
     going away into the dark. From the Sighting on it hunts the ground ahead
     and to either side, eased in over HuntEase, HuntDegrees either way over
     HuntPeriod and dipping HuntDip twice a swing, so far out over the map it
     reads as a beam sweeping through the fog. At Spotted it turns onto the
     team from wherever that hunt has it, the hunt easing out over the same
     SearchFind the turn takes, so it never snaps; on the team until
     SearchRelease, when they are running to it, and back where it was built
     after that. ]]
function CutsceneTimeline.searchlight(t: number): (boolean, number, number, number, number)
	local spotted = SHOT.Spotted
	if t < CUT.Dip then
		return false, 0, 0, 0, 0
	end
	local find = smooth(along(t, spotted.from, spotted.from + CUT.SearchFind))
	local release = 1 - smooth(along(t, CUT.SearchRelease - CUT.SearchFind, CUT.SearchRelease))
	local hold = spotted.from + CUT.SweepHold
	local amplitude = CUT.SweepDegrees * (1 - smooth(along(t, spotted.from, hold)))
	local sweep = amplitude * math.sin((t - spotted.from) * (2 * math.pi / CUT.SweepPeriod))
	local from = SHOT.Sighting.from
	local hunting = smooth(along(t, from, from + CUT.HuntEase)) * (1 - find)
	local phase = (t - from) * (2 * math.pi / CUT.HuntPeriod)
	return true,
		find * release,
		sweep,
		CUT.HuntDegrees * hunting * math.sin(phase),
		CUT.HuntDip * hunting * math.sin(2 * phase)
end

--[[ How far the searchlight's beam reaches at t, in studs, and how wide its
     far end is: BeamReach and BeamWidth while it hunts on the way in, eased
     to BeamReachNear and BeamWidthNear over the turn onto the team, and held
     there for the rest (the team, then the way out). ]]
function CutsceneTimeline.beam(t: number): (number, number)
	local spotted = SHOT.Spotted
	local near = smooth(along(t, spotted.from, spotted.from + CUT.SearchFind))
	return CUT.BeamReach + (CUT.BeamReachNear - CUT.BeamReach) * near,
		CUT.BeamWidth + (CUT.BeamWidthNear - CUT.BeamWidth) * near
end

--[[ The red anti-collision lamp: a short flash once a period. ]]
function CutsceneTimeline.antiCollision(t: number): boolean
	if t < CUT.Dip then
		return false
	end
	return (t - CUT.Dip) % CUT.AntiCollisionPeriod < CUT.AntiCollisionOn
end

-- ── the camera ──────────────────────────────────────────────────────────────

--[[ How near the radio mast may stand to a shot's line of sight, in studs:
     nearer than this, it stands in front of the middle of an airframe some
     46 studs long. Keeping it out of that line is the Timeline's, because the
     camera's own checks cannot: they only look from what a shot must see out
     to where its camera stands (CutsceneTimeline.cameraAnchor), never along
     the line to the helicopter as it flies, and even there they stop a fixed
     shot's camera in front of a Finale Beacon's huts, legs and columns (a
     stud or more across) but see through its thin and invisible parts, a
     lattice's struts or a guy wire, and through all of a stand-in mast. ]]
local MAST_GAP = 8

--[[ mastInTheWay looks at SAMPLES even moments through a shot, and the mast
     may stand in the way at no more than MAST_SHARE of them: a quarter, as
     scripts/cutscene_previz.py holds each shot it checks for the mast to. ]]
local SAMPLES = 12
local MAST_SHARE = 0.25

--[[ Where the helicopter's pivot is at SAMPLES even moments through `shot`. ]]
local function shotPath(frame: Frame, shot: { from: number, to: number }): { Vector3 }
	local path: { Vector3 } = {}
	for k = 0, SAMPLES - 1 do
		local t = shot.from + (shot.to - shot.from) * (k + 0.5) / SAMPLES
		table.insert(path, CutsceneTimeline.helicopter(t, frame).Position)
	end
	return path
end

--[[ How much of a shot the radio mast stands in the way of a camera at
     `position`, 0 to 1: the share of the helicopter's places through it
     (shotPath) at which the mast's foot is within `gap` studs of the line
     from the camera to the helicopter, seen from above, where that line
     passes the mast below its top light. A camera within `gap` of the mast's
     axis has it at the lens, in front of all of the shot whichever way it
     looks (or inside a lattice's legs): the test along the line cannot see
     a mast level with the camera or just behind it, so that counts as all. ]]
local function mastInTheWay(frame: Frame, position: Vector3, path: { Vector3 }, gap: number): number
	local toFoot = Vector3.new(frame.beaconFoot.X - position.X, 0, frame.beaconFoot.Z - position.Z)
	if toFoot.Magnitude < gap then
		return 1
	end
	local hidden = 0
	for _, heli in path do
		local line = Vector3.new(heli.X - position.X, 0, heli.Z - position.Z)
		local run = line:Dot(line)
		if run > 1e-6 then
			local s = toFoot:Dot(line) / run
			if
				s > 0
				and s < 1
				and position.Y + (heli.Y - position.Y) * s < frame.beacon.Y
				and (toFoot - line * s).Magnitude < gap
			then
				hidden += 1
			end
		end
	end
	return hidden / #path
end

--[[ Where the camera stands for the approach, as angles round the landing
     zone from the heading the helicopter arrives on, in order of preference:
     side-on, then toward its nose, then toward its tail; and last, nearly
     ahead of it, where it comes in almost head-on. That one is for a team
     standing where it rules out two of the first three and a radio mast in
     front of the helicopter from the third: a way in a built-up map forces
     past a mast the preview could not move you to. ]]
local INBOUND_ANGLES = { 90, 40, 130, 15 }
--[[ How far round the landing zone (degrees) the camera stays from the team.
     35 keeps it at least 20 studs from them, and across the cut to the next
     shot, taken from just behind them, moves the camera over 20 studs and
     turns it over 25 degrees (both look up at it hovering, which takes a
     little off the 35): never a jump cut. ]]
local INBOUND_CLEAR = 35

--[[ The approach's camera: low, 36 studs out from the landing zone, on the
     same side of the line it arrives along as the team. The next shot looks
     at it over the team's shoulders, so from here it faces the same way on
     screen as it does there, and the cut does not cross the line.
     Of the angles that keep clear of the team, the first from which the
     radio mast is in the way for no more than MAST_SHARE of the shot: a way
     in from beyond the mast, or a mast close beside the landing zone, can
     put it in front of the helicopter seen side-on. Failing all of them, the
     one it is in the way least from. Every angle is on the team's side, so
     either way the cuts into and out of the shot keep the helicopter facing
     the same way. ]]
local function inboundPoint(frame: Frame): Vector3
	local _, arrival = approach(frame, 1)
	local across = arrival:Cross(UP)
	local toTeam = flat(frame.board - frame.lz)
	local side = if toTeam:Dot(across) >= 0 then 1 else -1
	local teamAngle = math.deg(math.atan2(toTeam:Dot(across) * side, toTeam:Dot(arrival)))
	local function spotAt(angle: number): Vector3
		local out = arrival * math.cos(math.rad(angle)) + across * (side * math.sin(math.rad(angle)))
		return frame.lz + out * 36 + UP * 4
	end
	local path = shotPath(frame, SHOT.Inbound)
	local best: Vector3?, least = nil, math.huge
	for _, angle in INBOUND_ANGLES do
		if math.abs(angle - teamAngle) >= INBOUND_CLEAR then
			local spot = spotAt(angle)
			local share = mastInTheWay(frame, spot, path, MAST_GAP)
			if share <= MAST_SHARE then
				return spot
			end
			if share < least then
				best, least = spot, share
			end
		end
	end
	return best or spotAt(INBOUND_ANGLES[1])
end

--[[ How much further round the landing zone than 27 degrees either side of
     straight back the dust-off's camera may step to keep the radio mast out
     of its view, nearest first. ]]
local DUSTOFF_TURNS = { 0, 15, 30, 45, 60 }

--[[ The dust-off's camera: low, back from the way it leaves and out to the
     side its door was parked toward, so whoever is sat in the door is seen
     as it lifts before it noses over (and, with no ride beside the door
     to cut to, shrinks away). The side comes from
     how it stood, not from where it goes: it is still facing that way at the
     cut, and Boarding looked from that side, so the nose stays on the same
     side of the screen. That holds for any way out except over the team's
     heads, so whatever builds the frame should not choose an outbound toward
     them.
     Where the radio mast would be in the way of that spot for more than
     MAST_SHARE of the flight out (FLIGHT_OUT, the whole of it, which the
     shot films to the end where there is no riding beside the door; a way
     out straight away from the team puts it
     behind them, looking out along the line through the mast; a mast close
     beside the landing zone can be anywhere), the camera steps round the
     landing zone instead, 54 studs out: to a side of the way out, 27 degrees
     off straight back, then 15 degrees further round at a time, to the
     nearest spot that keeps the mast out of the way and is still clearly the
     team's side, over 17 degrees off the line the helicopter stood along (of
     two at one step, the further round toward them). If none does, the one
     the mast is in the way least from. Returns where, and whether it stepped
     round. ]]
local function dustOffPoint(frame: Frame): (Vector3, boolean)
	local right = frame.facing:Cross(UP)
	local position = frame.lz - frame.outbound * 48 - right * 24 + UP * 5
	local path = shotPath(frame, FLIGHT_OUT)
	local least = mastInTheWay(frame, position, path, MAST_GAP)
	if least <= MAST_SHARE then
		return position, false
	end
	local across = frame.outbound:Cross(UP)
	local radius = math.sqrt(48 * 48 + 24 * 24)
	local stepped = false
	for _, turn in DUSTOFF_TURNS do
		local angle = math.atan2(24, 48) + math.rad(turn)
		local spots: { { at: Vector3, side: number } } = {}
		for _, sign in { 1, -1 } do
			local each = (-frame.outbound * math.cos(angle) + across * (sign * math.sin(angle))) * radius
			local side = each:Dot(-right) / radius
			if side > 0.3 then
				table.insert(spots, { at = frame.lz + each + UP * 5, side = side })
			end
		end
		if #spots == 2 and spots[2].side > spots[1].side + 0.01 then
			spots[1], spots[2] = spots[2], spots[1]
		end
		for _, spot in spots do
			local share = mastInTheWay(frame, spot.at, path, MAST_GAP)
			if share <= MAST_SHARE then
				return spot.at, true
			end
			if share < least then
				position, least, stepped = spot.at, share, true
			end
		end
	end
	return position, stepped
end

--[[ Where the touchdown's camera may step to when the radio mast is in its
     way, as angles round the landing zone from the helicopter's nose toward
     the team (who stand at 90), in order of preference; its own spot is about
     28 degrees round. Further round toward the team first (50, still 40 from
     them, so the cut in from just behind them moves the camera over 20
     studs), then nearer the nose (8: it ends nearly nose-on, which sets no
     screen direction for the cut out), then off the tail (140, 160). All on
     the door side, the side Boarding looks from next. ]]
local TOUCHDOWN_ANGLES = { 50, 8, 140, 160 }

--[[ The touchdown's camera: off the nose on its door side, the team's side
     (`right` points away from them), low, 38 studs out from the landing zone
     (56 out and higher under Reduce Motion, wide enough to hold the whole
     descent without moving). Boarding looks from the same side next, so
     across that cut the nose stays on the same side of the screen.
     Where the radio mast would be in the way of that spot for more than
     MAST_SHARE of the shot (a team left where it stood, away from the mast,
     can have it beside the landing zone on just that side), the camera steps
     round the landing zone, as far out and as high, to the first of
     TOUCHDOWN_ANGLES that keeps it out of the way; failing all of them, the
     one it is in the way least from. ]]
local function touchdownPoint(frame: Frame, reduced: boolean): Vector3
	local right = frame.facing:Cross(UP)
	local ahead, across, up = 34, 18, 8
	if reduced then
		ahead, across, up = 50, 26, 10
	end
	local position = frame.lz + frame.facing * ahead - right * across + UP * up
	local path = shotPath(frame, SHOT.Touchdown)
	local least = mastInTheWay(frame, position, path, MAST_GAP)
	if least <= MAST_SHARE then
		return position
	end
	local radius = math.sqrt(ahead * ahead + across * across)
	for _, angle in TOUCHDOWN_ANGLES do
		local out = frame.facing * math.cos(math.rad(angle)) - right * math.sin(math.rad(angle))
		local spot = frame.lz + out * radius + UP * up
		local share = mastInTheWay(frame, spot, path, MAST_GAP)
		if share <= MAST_SHARE then
			return spot
		end
		if share < least then
			position, least = spot, share
		end
	end
	return position
end

--[[ With the Sighting's weighing, below: the airframe's middle, which the
     camera follows, and whether a point is in a camera's frame. spottedPoint
     frames the team's heads with them. ]]
local AIRFRAME: Vector3
local inFrame: (position: Vector3, look: Vector3, fov: number, point: Vector3, margin: number?) -> boolean
--[[ And the still framing a Reduce Motion dust-off holds the whole airframe
     in (camera's), below with inFrame; and the look that keeps the survivors'
     heads in Spotted's picture with the helicopter (heldLook). ]]
local stillFraming: (position: Vector3, points: { Vector3 }) -> (Vector3, number)
local heldLook: (position: Vector3, subject: Vector3, fov: number, points: { Vector3 }) -> (Vector3, boolean)

--[[ Where the Spotted camera may step to round the team when the radio mast
     is in its way, in order of preference: how far out from the team, and
     how many degrees round from straight behind them. Each is tried on the
     side away from the mast first. Out to 40 degrees round it is still
     behind them, looking past them at the helicopter: further round, the
     team falls out of the frame. The two 7.5-stud steps, between the others,
     are for a team hugging a thin pole, which can leave only the 9-stud
     steps clear of it, and from 9 studs their heads, just over the lens,
     drop below the frame as it looks steeply up at the hover. The last,
     further back, is for a landing zone straight through the mast from the
     team (pickLanding takes one only where every other place is much
     worse): from a mast 13 to 18 studs out, between the team and a landing
     zone 48 out, every nearer step still has it in the way, and 12 studs
     out 40 degrees round leaves it 4 studs off the line, their heads well
     in the frame. ]]
local SPOTTED_STEPS = { { 6, 20 }, { 6, 40 }, { 9, 20 }, { 9, 40 }, { 7.5, 20 }, { 7.5, 40 }, { 12, 40 } }
--[[ The team's heads over the point they board from (about five studs over
     the ground), which the Spotted camera looks up past at the helicopter:
     a step keeps them in the frame (inFrame, through the lens the shot has
     then) as long as the spot straight behind them would, as
     scripts/cutscene_previz.py checks. ]]
local TEAM_HEADS = 4.5
--[[ How near the radio mast may stand to Spotted's line of sight. Its camera
     stands among a team that can be gathered at the mast's foot, where
     MAST_GAP would rule out every spot round them, and where a mast a few
     studs off the line of sight is already well off the helicopter on
     screen: so the 3 studs scripts/cutscene_previz.py holds the line to the
     airframe's middle to, and half a stud for that middle standing off the
     pivot mastInTheWay measures to, which this near the camera moves the
     line by less. Not 4: a team the preview moves 10 studs from the mast
     has this camera 4 studs from its axis, right behind it, and would step
     or not on rounding alone. ]]
local SPOTTED_GAP = 3.5

--[[ Spotted's lens at t with Reduce Motion off: from Fov creeping in to
     SpottedFovEnd over the shot, as the light finds the team. ]]
local function spottedFov(t: number): number
	return CUT.Fov + (CUT.SpottedFovEnd - CUT.Fov) * smooth(along(t, SHOT.Spotted.from, SHOT.Spotted.to))
end

--[[ The Spotted camera: low, six studs behind the team from the landing zone,
     looking up past them at the helicopter as it hovers, turns to them and
     its searchlight comes down onto them. Where the radio mast would be in
     the way of that spot for more than MAST_SHARE of the shot, the camera
     steps round the team, as low, to the first of SPOTTED_STEPS that keeps
     it out of the way (SPOTTED_GAP) and the team's heads (TEAM_HEADS) in the
     frame at as many of the shot's SAMPLES moments as the spot straight
     behind them would, looking at the helicopter's middle through the lens
     the shot has at each (spottedFov), and under Reduce Motion at the
     hover through Fov; failing that, the step out of the way that loses
     them least, and failing all of them, the one it is in the way least
     from. That is a team gathered within a few studs of the mast's foot,
     which the real finale can leave anywhere: no landing zone helps there,
     since the camera stands among them; or a landing zone straight through
     the mast from them, which pickLanding takes where every other place is
     much worse. Every step keeps the camera behind the team, within 12
     studs of them, so the team stays in the frame as the light finds them,
     and the cuts in from the approach and out to the touchdown keep the
     helicopter's direction on screen and are never jump cuts. Its answer
     hangs on the frame alone, so camera() works it out once a frame table
     (spottedKept), not every frame of the shot. ]]
local function spottedPoint(frame: Frame): Vector3
	local back = flat(frame.board - frame.lz)
	local position = frame.board + back * 6 + UP * 2.5
	local path = shotPath(frame, SHOT.Spotted)
	local least = mastInTheWay(frame, position, path, SPOTTED_GAP)
	if least <= MAST_SHARE then
		return position
	end
	local shot = SHOT.Spotted
	local heads = frame.board + UP * TEAM_HEADS
	local hover = hoverPoint(frame)
	local middles: { Vector3 }, lenses: { number } = {}, {}
	for k = 0, SAMPLES - 1 do
		local t = shot.from + (shot.to - shot.from) * (k + 0.5) / SAMPLES
		table.insert(middles, CutsceneTimeline.helicopter(t, frame):PointToWorldSpace(AIRFRAME))
		table.insert(lenses, spottedFov(t))
	end
	-- How many of the moments lose the heads from a camera at `spot`:
	-- looking at the helicopter, and under Reduce Motion at the hover.
	local function lost(spot: Vector3): (number, number)
		local plain = 0
		for k, middle in middles do
			if not inFrame(spot, middle, lenses[k], heads) then
				plain += 1
			end
		end
		return plain, if inFrame(spot, hover, CUT.Fov, heads) then 0 else SAMPLES
	end
	local straightPlain, straightStill = lost(position)
	local kept: Vector3?, over = nil, math.huge
	-- Turning by a positive angle swings the camera toward -back:Cross(UP).
	local away = if (frame.beaconFoot - frame.board):Dot(back:Cross(UP)) > 0 then 1 else -1
	for _, step in SPOTTED_STEPS do
		for _, sign in { away, -away } do
			local out = CFrame.Angles(0, math.rad(sign * step[2]), 0) * back
			local spot = frame.board + out * step[1] + UP * 2.5
			local share = mastInTheWay(frame, spot, path, SPOTTED_GAP)
			if share <= MAST_SHARE then
				local plain, still = lost(spot)
				local more = math.max(plain - straightPlain, 0) + math.max(still - straightStill, 0)
				if more == 0 then
					return spot
				end
				if more < over then
					kept, over = spot, more
				end
			elseif share < least then
				position, least = spot, share
			end
		end
	end
	return kept or position
end

--[[ spottedPoint's answer for each frame table camera() has asked about,
     kept with the fields it hangs on: lz, board, inbound and approachHeight
     (the hover and the helicopter's turn to the team), and the mast's foot
     and top light. camera() asks for it every frame of Spotted, and play()
     flies its own copy of the frame, so it is worked out once a play (when
     the stepping places the airframe at every moment and weighs the team's
     heads, that is a fraction of a millisecond), and again only if one of
     those fields has changed. Weak keys: a frame nothing holds any more is
     let go with its answer. ]]
local spottedKept: { [Frame]: { any } } = setmetatable({}, { __mode = "k" }) :: any

local function keptSpottedPoint(frame: Frame): Vector3
	local kept = spottedKept[frame]
	if
		kept
		and kept[1] == frame.lz
		and kept[2] == frame.board
		and kept[3] == frame.inbound
		and kept[4] == frame.approachHeight
		and kept[5] == frame.beaconFoot
		and kept[6] == frame.beacon
	then
		return kept[7]
	end
	local position = spottedPoint(frame)
	spottedKept[frame] = {
		frame.lz,
		frame.board,
		frame.inbound,
		frame.approachHeight,
		frame.beaconFoot,
		frame.beacon,
		position,
	}
	return position
end

--[[ The two ends of the built-in helicopter that stand lowest and highest
     in the dust-off's picture, seen from behind it as it lifts, over its
     pivot: the back of its skids, between them (HelicopterModel's Skid
     Caps), and the top of its fin (its Fin Cap), as
     scripts/cutscene_previz.py checks. A Reduce Motion dust-off frames the
     whole airframe by them (camera's stillFraming). A helicopter of your
     own is framed by them too, as if it were the built-in's size. ]]
local SKIDS = Vector3.new(0, 0, 6.425)
local FIN = Vector3.new(0, 13.76, 25.75)

--[[ The camera for time t: where it stands, what it looks at, its field of
     view, whether it TRACKS (its look target moves and is worth smoothing:
     placeCamera chases it with LookSmoothing), and whether it MOVES (where
     it stands changes through the shot, so it is put fresh every frame
     rather than once). `heli` is the helicopter's position this frame.

     Under Reduce Motion every shot is a fixed framing: the helicopter still
     flies through it, but nothing about the camera moves (the Away shot's
     rides with the helicopter, held still on it, without its float), and
     each keeps the lens it was sized for (Fov for most, Spotted's wider
     where CutsceneSpotted settled on that, and the dust-off's wide enough
     to hold all of it: stillFraming), where with it off
     Inbound, Spotted, Touchdown and the dust-off each have their own
     (InboundFov, SpottedFovEnd, TouchdownFov, DustOffFov to FovFar). ]]
function CutsceneTimeline.camera(
	t: number,
	frame: Frame,
	reduced: boolean,
	heli: Vector3
): (Vector3, Vector3, number, boolean, boolean)
	local name = CutsceneTimeline.shotAt(t)
	local right = frame.facing:Cross(UP)
	local fov = CUT.Fov

	if name == "Dip" or name == "Beacon" then
		--[[ The climb: from low beside the mast's foot up to its top light,
		     closing in as it rises and narrowing the lens, looking up at the
		     light the whole way. ]]
		local u = if reduced then 0.55 else easeInOut(along(t, SHOT.Beacon.from, SHOT.Beacon.to))
		local height = frame.beacon.Y - frame.beaconFoot.Y
		local near = frame.beaconIn or CUT.BeaconStandIn
		local far = frame.beaconOut or CUT.BeaconStandOff
		local out = far + (near - far) * u
		local position = frame.beaconFoot
			+ frame.beaconView * out
			+ frame.beaconView:Cross(UP) * (frame.beaconOffset or CUT.BeaconOffset)
			+ UP * (4 + (height + 0.5 - 4) * u)
		--[[ "Moves": put exactly here every frame. Its line of sight to the light
		     was cleared when the cutscene started; the usual pull toward the
		     subject would start inside the light's own housing and drop the
		     camera onto the mast. ]]
		return position, frame.beacon, fov + (CUT.BeaconFov - fov) * u, false, true
	end

	if name == "Sighting" then
		--[[ Hanging beside the top light, the lens swings off it onto the
		     helicopter out over the map and closes in as it banks round toward
		     the signal: the light, and then what it brought. ]]
		local shot = SHOT.Sighting
		local position = sightingPoint(frame)
		if reduced then
			local far = cruise(frame, (shot.from + shot.to) / 2)
			return position, far, CUT.SightingFov + 8, false, true
		end
		local toLight = (frame.beacon - position).Unit
		local toHeli = heli - position
		-- A beat on the light the climb arrived at, then the swing.
		local swing = smooth(along(t, shot.from + CUT.SightingHold, shot.from + CUT.SightingPan))
		local direction = if toHeli.Magnitude > 1e-3
			then turnDirection(toLight, toHeli.Unit, swing)
			else toLight
		local zoom = smooth(along(t, shot.from, shot.from + CUT.SightingZoom))
		-- The look point travels out with the swing, so focus follows from the
		-- light to the helicopter.
		local lightDistance = (frame.beacon - position).Magnitude
		local reach = lightDistance + (toHeli.Magnitude - lightDistance) * swing
		return position,
			position + direction * reach,
			CUT.BeaconFov + (CUT.SightingFov - CUT.BeaconFov) * zoom,
			true,
			true
	end

	if name == "Inbound" then
		--[[ Low beside the landing zone on the team's side (inboundPoint): it
		     comes in nearly head-on with its light toward us, banks round, and
		     flares beside us. ]]
		local position = inboundPoint(frame)
		if reduced then
			-- Just out along the approach from where it hovers: it flies into
			-- the frame and settles there.
			return position, hoverPoint(frame):Lerp(startPoint(frame), 0.15), fov, false, false
		end
		-- On a long lens: it comes in big and fills the frame as it flares.
		return position, heli, CUT.InboundFov, true, false
	end

	if name == "Spotted" then
		--[[ Just behind the team, looking past them at the hover: where
		     CutsceneSpotted settled it, from what is really round them, or
		     without that where spottedPoint has it, stepped round them from a
		     mast in the way (once a play). The lens creeps in as the light
		     finds them (spottedFov), or as far as that settled on, which may
		     be wider than Fov throughout, Reduce Motion or not. ]]
		local lens = if reduced then fov else spottedFov(t)
		local subject = if reduced then hoverPoint(frame) else heli
		local chosen = frame.spotted
		if not chosen then
			return keptSpottedPoint(frame), subject, lens, not reduced, false
		end
		--[[ Straight at the helicopter wherever that keeps the heads it shows
		     whole in the picture, else tilted down to them by what it takes
		     (heldLook); or, where it films them alone with the helicopter out
		     of the picture, at the survivors themselves. ]]
		subject = chosen.at or subject
		lens = math.max(lens, chosen.lens)
		return chosen.eye, heldLook(chosen.eye, subject, lens, chosen.heads), lens, not reduced, false
	end

	if name == "Touchdown" then
		--[[ Off the nose on its door side, the team's side, where Boarding
		     looks from next (touchdownPoint): across that cut the nose stays on
		     the same side of the screen. ]]
		if reduced then
			-- Wide enough to hold the whole descent without moving.
			return touchdownPoint(frame, true), frame.lz + UP * 18, fov, false, false
		end
		--[[ Low, tilting down with it as it settles: the look leads from the
		     helicopter toward the spot it lands on, so the ground comes up into
		     the frame as it does. ]]
		local spot = frame.lz + UP * 6
		return touchdownPoint(frame, false), heli:Lerp(spot, 0.3), CUT.TouchdownFov, true, false
	end

	if name == "Boarding" then
		--[[ Out on the team's side and back toward the tail, low: they run past
		     us and away into the open door, and whoever sits in it faces us.
		     Low over the ground at the door, a hover or not, and looking up
		     by half what the door stands over it, so a high door's climb
		     stays in the frame (boardingView, the same for the runs). ]]
		local door = CutsceneTimeline.doorGround(frame)
		local over = math.max(frame.door.Y + 0.1 - door.Y - 3.5, 0)
		local position = door - right * 13 - frame.facing * 9 + UP * 4.5
		return position, door + right * 0.5 + frame.facing + UP * (4.6 + 0.5 * over), fov, false, false
	end

	local rideEye, rideLook = frame.rideEye, frame.rideLook
	if rideEye and rideLook and CutsceneTimeline.rides(t, frame) then
		--[[ Away, and the Fade ends on it: riding with the helicopter just
		     outside its open door, aft of it and a little above, looking
		     forward and down across the door's sitters as the ground falls
		     away below them (rideView), for a frame whose cut in from the
		     dust-off keeps the line (rideKeepsLine: play() sets rideEye only
		     then). Put on the airframe's own frame every frame, so it is as
		     steady as the airframe at any frame rate, and looked along with
		     the world's up, so its horizon stays level as the helicopter
		     banks. A slow float of a tenth of a stud or so for life, never
		     under Reduce Motion, where it is the same shot held still on the
		     airframe. ]]
		local cf = CutsceneTimeline.helicopter(t, frame)
		local eye = rideEye
		if not reduced then
			local float = CUT.RideFloat
			eye += Vector3.new(
				float * math.sin(t * 1.7),
				0.8 * float * math.sin(t * 2.2 + 1.3),
				0.5 * float * math.sin(t * 1.3 + 2.1)
			)
		end
		return cf:PointToWorldSpace(eye), cf:PointToWorldSpace(rideLook), CUT.RideFov, false, true
	end

	-- DustOff (and with no ride beside the door, Away, the Fade and after):
	-- back from the way it leaves (dustOffPoint).
	local position = dustOffPoint(frame)
	if reduced then
		--[[ One still framing that holds the whole airframe (stillFraming):
		     the back of its skids where it sits, and the top of its fin at
		     five moments from halfway up the lift to where it hangs nosing
		     over off the top of it, half ReduceMotionCut before Away's
		     start, where the dip into the ride begins (SKIDS and FIN: from
		     back here the lowest and the highest of it on screen; turning
		     round on the way up, its fin can stand highest before the top).
		     Riding beside the door from Away's start, that is all this shot
		     holds. Held to the end, with no ride beside the door, it holds
		     the run out as well, to where the helicopter is as the fade is
		     half over, however far round the camera stepped: the run is
		     straight, so on screen it runs straight between the two. Framed
		     on the middle of the lift, or on where it goes, the fin, the
		     part of it nearest the camera, rose out over the top bar in
		     every lift, for up to a second and a half (two and a half held
		     to the end). ]]
		local cut = if SHOT.Away then SHOT.Away.from else SHOT.DustOff.to
		local dip = cut - CUT.ReduceMotionCut / 2
		local halfway = SHOT.DustOff.from + CUT.LiftSeconds / 2
		local points = { CutsceneTimeline.helicopter(SHOT.DustOff.from, frame):PointToWorldSpace(SKIDS) }
		for k = 0, 4 do
			local at = halfway + (dip - halfway) * k / 4
			table.insert(points, CutsceneTimeline.helicopter(at, frame):PointToWorldSpace(FIN))
		end
		if not (rideEye and rideLook and SHOT.Away) then
			local fading = (SHOT.Fade.from + SHOT.Fade.to) / 2
			table.insert(points, CutsceneTimeline.helicopter(fading, frame):PointToWorldSpace(AIRFRAME))
		end
		local look, lens = stillFraming(position, points)
		return position, look, lens, false, false
	end
	--[[ Opening on DustOffFov, whoever sits in the door readable as it lifts,
	     and closing to FovFar as it leaves: all the way only for a shot held
	     to the end, with no ride beside the door to cut to. Looking
	     DustOffLookUp over the airframe's middle, which leaves it room to
	     rise into: from back here its tail, the part nearest the camera,
	     stands tallest on screen once it is up. And looking there every
	     frame, not smoothed (the fourth return): placeCamera's LookSmoothing
	     trails the climb, which let the tail ride up out over the top bar. ]]
	local zoom = smooth(along(t, FLIGHT_OUT.from + CUT.LiftSeconds, FLIGHT_OUT.to))
	return position,
		heli + UP * CUT.DustOffLookUp,
		CUT.DustOffFov + (CUT.FovFar - CUT.DustOffFov) * zoom,
		false,
		false
end

--[[ Whether the camera at t rides with the helicopter (camera's Away): from
     the Away shot's start on, for a frame with a ride beside the door
     (rideEye: its model has door seats, and the cut to them keeps the
     line). ]]
function CutsceneTimeline.rides(t: number, frame: Frame): boolean
	local away = SHOT.Away
	return away ~= nil and t >= away.from and frame.rideEye ~= nil and frame.rideLook ~= nil
end

--[[ Where the Away shot's camera rides and the point it looks at, both over
     the helicopter's pivot, for a model whose door seats are `first` and
     `second` (Seat 1 and 2: each a CFrame on the seat's top, its front the
     way its sitter faces, over the pivot) beside its Door marker `door`:
     RideOut studs out from the seats' middle the way their sitters face,
     RideUp over it and RideAft back toward the tail, looking toward the point
     RideLookOut out, RideLookUp up and RideLookAhead toward the nose (down
     the pivot's -Z) from that middle. Nil, nil where they are no door seats
     to ride beside: either further than RideDoorReach across from the Door
     marker, or the two facing nowhere out of the side of the airframe (a
     door at the back). ]]
function CutsceneTimeline.rideView(door: Vector3, first: CFrame, second: CFrame): (Vector3?, Vector3?)
	for _, seat in { first, second } do
		local gap = seat.Position - door
		if Vector3.new(gap.X, 0, gap.Z).Magnitude > CUT.RideDoorReach then
			return nil, nil
		end
	end
	local middle = (first.Position + second.Position) / 2
	local facing = first.LookVector + second.LookVector
	local out = Vector3.new(facing.X, 0, facing.Z)
	if out.Magnitude < 1e-3 then
		return nil, nil
	end
	out = out.Unit
	local nose = -Vector3.zAxis
	local ahead = nose - out * nose:Dot(out)
	if ahead.Magnitude < 0.5 then
		return nil, nil
	end
	ahead = ahead.Unit
	local eye = middle + out * CUT.RideOut + UP * CUT.RideUp - ahead * CUT.RideAft
	local aim = middle + out * CUT.RideLookOut + UP * CUT.RideLookUp + ahead * CUT.RideLookAhead
	-- Looked at that way from as far off as the sitters' chests, two studs over
	-- the seats, so the focus (where it looks) falls on them.
	local chest = middle + UP * 2
	return eye, eye + (aim - eye).Unit * (chest - eye).Magnitude
end

-- ── weighing the Sighting before it is flown ────────────────────────────────

--[[ About the middle of the airframe over its pivot, where the camera
     follows it (the model's bounding box): HelicopterModel's, which
     scripts/cutscene_previz.py checks. previewFrame weighs a Sighting before
     the model is built (sightingReads), and spottedPoint frames the team's
     heads with it (declared above). ]]
AIRFRAME = Vector3.new(0, 7.3, 3.55)
--[[ sightingReads steps through the Sighting this often, as finely as
     scripts/cutscene_previz.py checks it. ]]
local READ_STEP = 0.05
--[[ How far toward side-on (a share of it) the helicopter must face either
     way on screen to set a direction across the cut into Inbound: a tenth,
     inside the fifth scripts/cutscene_previz.py lets go as neither way, as
     this measures along the nose from the pivot and the previz where the
     nose lands on the screen. ]]
local SIDE_NEUTRAL = 0.1
--[[ The screen sightingReads frames the Sighting on, as
     scripts/cutscene_previz.py checks it: 16:9, the letterbox over its top
     and bottom, and nothing nearer an edge than FRAME_MARGIN of the way out. ]]
local ASPECT = 16 / 9
local FRAME_MARGIN = 0.92
--[[ The nose over the pivot: HelicopterModel's Nose marker, which
     scripts/cutscene_previz.py checks and measures which way the helicopter
     faces on screen by at a cut. sightingReads weighs the Reduce Motion dips
     into and out of the Sighting by it (facingOnScreen), as the previz does,
     and rideKeepsLine the cut into the ride and its dip, with DIP_NEUTRAL
     the share of side-on it lets go as neither way (the previz's NEUTRAL). ]]
local NOSE = Vector3.new(0, 5.8, -8.3)
local DIP_NEUTRAL = 0.2

--[[ Whether `point` is in the frame of a camera at `position` looking at
     `look` with a vertical field of view of `fov` degrees. ]]
function inFrame(position: Vector3, look: Vector3, fov: number, point: Vector3, margin: number?): boolean
	local forward = (look - position).Unit
	local right = forward:Cross(UP).Unit
	local up = right:Cross(forward)
	local offset = point - position
	local depth = offset:Dot(forward)
	if depth <= 0.5 then
		return false
	end
	local spread = math.tan(math.rad(fov) / 2)
	local share = margin or FRAME_MARGIN
	return math.abs(offset:Dot(right) / depth / spread / ASPECT) <= share
		and math.abs(offset:Dot(up) / depth / spread) <= (1 - 2 * CUT.Letterbox) * share
end

--[[ A still framing from `position` that holds every one of `points`
     (camera's Reduce Motion dust-off): looking at the middle of their
     spread, in heading and in height as seen from there, through the
     narrowest lens that keeps each of them FRAME_MARGIN of the way out from
     the middle of the picture at most, between the bars and inside its
     sides, and never a narrower one than Fov. Returns the point it looks at
     (as far out as the points are on average, for the focus) and the lens. ]]
function stillFraming(position: Vector3, points: { Vector3 }): (Vector3, number)
	local first = flat(points[1] - position)
	local side = first:Cross(UP)
	local lowYaw, highYaw, lowPitch, highPitch, reach = math.huge, -math.huge, math.huge, -math.huge, 0
	for _, point in points do
		local offset = point - position
		local level = flat(offset)
		local yaw = math.atan2(level:Dot(side), level:Dot(first))
		local pitch = math.atan2(offset.Y, Vector3.new(offset.X, 0, offset.Z).Magnitude)
		lowYaw, highYaw = math.min(lowYaw, yaw), math.max(highYaw, yaw)
		lowPitch, highPitch = math.min(lowPitch, pitch), math.max(highPitch, pitch)
		reach += offset.Magnitude / #points
	end
	local yaw, pitch = (lowYaw + highYaw) / 2, (lowPitch + highPitch) / 2
	local forward = (first * math.cos(yaw) + side * math.sin(yaw)) * math.cos(pitch) + UP * math.sin(pitch)
	local right = forward:Cross(UP).Unit
	local up = right:Cross(forward)
	local spread = 0
	for _, point in points do
		local offset = point - position
		local depth = math.max(offset:Dot(forward), 0.5)
		spread = math.max(
			spread,
			math.abs(offset:Dot(up)) / depth / (1 - 2 * CUT.Letterbox),
			math.abs(offset:Dot(right)) / depth / ASPECT
		)
	end
	return position + forward * reach, math.max(CUT.Fov, 2 * math.deg(math.atan(spread / FRAME_MARGIN)))
end

--[[ The look nearest straight at `subject` from a camera at `position` that
     keeps every one of `points` in the picture with it, through a lens of
     `fov`. Spotted's: the hover is high over the team, and looked at straight
     from just behind them their heads sit on the bottom bar or under it, and
     those further forward lower still; and looked at from beside them they
     are off the side. So the look is tilted down by no more than keeps them
     over the bar; and panned to a side by no more than brings them HEADS_IN
     of the way out from the middle, stopping where that would push the
     subject further than SUBJECT_IN out on the other side. Returns the point
     looked at, as far out as the subject (for the focus), and whether all of
     them fit.
     Panned by `pan`, a point stands in the picture no lower than its bottom
     edge with the look tilted up to the point's own height plus half the
     picture's; and within its sides while the pan is no further than `wide`
     from it, which hangs on the tilt. So the two are worked out in turn: each
     settles the other in a couple of rounds. ]]
local HEADS_IN = 0.75
local SUBJECT_IN = 0.65
function heldLook(position: Vector3, subject: Vector3, fov: number, points: { Vector3 }): (Vector3, boolean)
	-- A hair inside the frame inFrame checks, so what is kept at its edge is in it.
	local spread = math.tan(math.rad(fov) / 2) * FRAME_MARGIN * 0.998
	local across, tall = spread * ASPECT, spread * (1 - 2 * CUT.Letterbox)
	local to = subject - position
	local ahead = flat(to)
	local side = ahead:Cross(UP)
	local out = math.max(Vector3.new(to.X, 0, to.Z).Magnitude, 1e-3)
	-- The points round from the subject, how far out over the ground and how high.
	local spots: { Vector3 } = {}
	for _, point in points do
		local offset = point - position
		local level = math.max(Vector3.new(offset.X, 0, offset.Z).Magnitude, 1e-3)
		table.insert(spots, Vector3.new(math.atan2(offset:Dot(side), offset:Dot(ahead)), level, offset.Y))
	end
	local pan, tilt = 0, 0
	for _ = 1, 4 do
		tilt = math.atan2(to.Y, out * math.cos(pan))
		for _, spot in spots do
			tilt = math.min(tilt, math.atan2(spot.Z, spot.Y * math.cos(spot.X - pan)) + math.atan(tall))
		end
		-- How far round from the middle a point may be and stand within `share` of the way to the sides.
		local function wide(level: number, up: number, share: number): number
			local reach = across * share * math.cos(tilt)
			local more = across * share * (up / level) * math.sin(tilt) / math.sqrt(1 + reach * reach)
			return math.atan(reach) + math.asin(math.clamp(more, -1, 1))
		end
		-- The pan nearest `from` that has every spot within `share`, and the subject within the whole picture.
		local function panned(from: number, share: number): number
			local low, high = -math.huge, math.huge
			for _, spot in spots do
				local room = wide(spot.Y, spot.Z, share)
				low, high = math.max(low, spot.X - room), math.min(high, spot.X + room)
			end
			if share == 1 then
				local room = wide(out, to.Y, 1)
				low, high = math.max(low, -room), math.min(high, room)
			end
			return if low <= high then math.clamp(from, low, high) else (low + high) / 2
		end
		local held = math.max(wide(out, to.Y, SUBJECT_IN), 0)
		pan = panned(math.clamp(panned(0, HEADS_IN), -held, held), 1)
	end
	local level = ahead * math.cos(pan) + side * math.sin(pan)
	local look = position + (level * math.cos(tilt) + UP * math.sin(tilt)) * to.Magnitude
	local fits = inFrame(position, look, fov, subject)
	for _, point in points do
		fits = fits and inFrame(position, look, fov, point)
	end
	return look, fits
end

--[[ Which way the helicopter (at `cf`) faces on screen from a camera at
     `position` looking at it: plus with its nose to the right, minus to the
     left, the sine of the angle between the nose and the line of sight; 0
     head-on or tail-on. ]]
local function screenSide(cf: CFrame, position: Vector3): number
	local across = (cf.Position - position):Cross(UP)
	if across.Magnitude < 1e-3 then
		return 0
	end
	return cf.LookVector:Dot(across.Unit)
end

--[[ Which way the helicopter (at `cf`) faces on the screen of a camera at
     `position` looking at `look` (vertical field of view `fov`), as
     scripts/cutscene_previz.py measures it at a cut: how far right of its
     middle (AIRFRAME, or `from` over the pivot) its nose (NOSE) lands on the
     screen, as a share of how far it would land side-on; nil with its
     middle out of the frame (letterbox and all), or the nose and the point
     a quarter of the way to it both behind the lens. ]]
local function facingOnScreen(
	cf: CFrame,
	position: Vector3,
	look: Vector3,
	fov: number,
	from: Vector3?
): number?
	local forward = (look - position).Unit
	local right = forward:Cross(UP).Unit
	local up = right:Cross(forward)
	local spread = math.tan(math.rad(fov) / 2)
	local function across(point: Vector3): (number?, number)
		local offset = point - position
		local depth = offset:Dot(forward)
		if depth <= 0.5 then
			return nil, 0
		end
		return offset:Dot(right) / depth / spread / ASPECT, offset:Dot(up) / depth / spread
	end
	local middle = cf:PointToWorldSpace(from or AIRFRAME)
	local x, y = across(middle)
	if not x or math.abs(x) > 1 or math.abs(y) > 1 - 2 * CUT.Letterbox then
		return nil
	end
	local tip = cf:PointToWorldSpace(NOSE)
	local tipX = across(tip)
	if not tipX then
		-- The nose is behind the lens: any point toward it lies the same way.
		tip = middle:Lerp(tip, 0.25)
		tipX = across(tip)
	end
	-- (Out here, not inside the branch above, so strict mode knows tipX is a
	-- number below under either Luau type solver.)
	if not tipX then
		return nil
	end
	local sideOn = (tip - middle).Magnitude / (middle - position):Dot(forward) / spread / ASPECT
	return (tipX - x) / sideOn
end

-- What CutsceneSpotted weighs each place Spotted's camera may stand by.
CutsceneTimeline.inFrame = inFrame
CutsceneTimeline.heldLook = heldLook
CutsceneTimeline.facingOnScreen = facingOnScreen

--[[ The camera's stand-off from the radio mast as resolveBeacon takes it on
     open ground: the bearing away from where the helicopter is halfway
     through the Sighting, and the distances grown with the mast's height (a
     lattice tower framed whole, its climb not a blur). Returns beaconView,
     beaconIn, beaconOut and beaconOffset, for a frame whose beacon and
     beaconFoot are set. CutsceneController's climbStandOff starts from it,
     turning the bearing round anything in the way of the climb, both when
     previewFrame weighs each way in and when resolveBeacon flies one. ]]
function CutsceneTimeline.standOff(frame: Frame): (Vector3, number, number, number)
	local height = math.max(frame.beacon.Y - frame.beaconFoot.Y, 8)
	local near = math.clamp(height * 0.18, CUT.BeaconStandIn, 50)
	local far = near + math.clamp(height * 0.12, CUT.BeaconStandOff - CUT.BeaconStandIn, 40)
	local sighting = SHOT.Sighting
	local heliMid = CutsceneTimeline.helicopter((sighting.from + sighting.to) / 2, frame).Position
	return flat(frame.beacon - heliMid), near, far, CUT.BeaconOffset * near / CUT.BeaconStandIn
end

--[[ Whether the Sighting reads, for a frame whose radio mast is resolved, or
     stood off as standOff has it. The camera's own path through the shot
     (CutsceneTimeline.camera, every READ_STEP seconds, on the airframe's
     middle) keeps the helicopter within CUT.SightingReach studs once the
     pilot's line is up, for the finale's fog, never swings the lens faster
     than CUT.SightingSwing degrees a second, and keeps the light the climb
     arrived at in the frame until the lens is halfway onto the helicopter,
     and the helicopter from then on (inFrame); and across the cut into
     Inbound the helicopter faces the same way on screen, or neither way from
     one side of it. Under Reduce Motion, where each cut is a short dip to
     black between two fixed framings, across the dips into and out of the
     Sighting it faces the same way, or neither way, or is out of one of the
     frames (facingOnScreen): a far team's way in that passes close by the
     mast's top shows it nearly head on from the climb's framing and from
     the Sighting's, a little to either side. It stops at the first sign it
     does not. previewFrame
     flies in along a way it reads for whenever one does: a way in from far
     round the mast can carry the helicopter out of the fog, whip the lens
     round onto it, or show it from the other side of the line, and one
     close below a very tall mast puts the light and the helicopter too far
     apart for the swing to keep either in the frame. ]]
function CutsceneTimeline.sightingReads(frame: Frame): boolean
	local shot = SHOT.Sighting
	local line = shot.from + CUT.SightingPan
	local half = shot.from + CUT.SightingPan * 0.5
	local previous: Vector3? = nil
	for k = 0, math.floor((shot.to - shot.from) / READ_STEP + 0.5) - 1 do
		local t = shot.from + k * READ_STEP
		local heli = CutsceneTimeline.helicopter(t, frame):PointToWorldSpace(AIRFRAME)
		local position, look, fov = CutsceneTimeline.camera(t, frame, false, heli)
		if t >= line and (heli - position).Magnitude > CUT.SightingReach then
			return false
		end
		if not inFrame(position, look, fov, if t < half then frame.beacon else heli) then
			return false
		end
		local direction = (look - position).Unit
		if previous then
			local turned = math.deg(math.acos(math.clamp(previous:Dot(direction), -1, 1)))
			if turned / READ_STEP > CUT.SightingSwing then
				return false
			end
		end
		previous = direction
	end
	local cut = SHOT.Inbound.from
	local cf = CutsceneTimeline.helicopter(cut, frame)
	local before = screenSide(cf, sightingPoint(frame))
	local after = screenSide(cf, (CutsceneTimeline.camera(cut, frame, false, cf.Position)))
	if math.min(math.abs(before), math.abs(after)) >= SIDE_NEUTRAL and (before > 0) ~= (after > 0) then
		return false
	end
	local dip = CUT.ReduceMotionCut / 2
	for _, edge in { shot.from, cut } do
		local sides: { number? } = {}
		for index, t in { edge - dip, edge + dip } do
			local at = CutsceneTimeline.helicopter(t, frame)
			local position, look, fov =
				CutsceneTimeline.camera(t, frame, true, at:PointToWorldSpace(AIRFRAME))
			sides[index] = facingOnScreen(at, position, look, fov)
		end
		local a, b = sides[1], sides[2]
		if a and b and math.min(math.abs(a), math.abs(b)) >= DIP_NEUTRAL and (a > 0) ~= (b > 0) then
			return false
		end
	end
	return true
end

-- ── weighing the cut into the ride ──────────────────────────────────────────

--[[ Whether the cut into the Away shot keeps the line, for a frame with a
     ride beside the door (rideEye, rideLook): the helicopter faces the same
     way on screen in the dust-off a millisecond before Away starts as in the
     ride as it starts, or neither way in one of them (less than DIP_NEUTRAL
     of side-on, near head-on or tail-on); and likewise under Reduce Motion,
     across the dip from the dust-off's framing half ReduceMotionCut before
     Away's start to the ride's half after it. The dust-off's way is
     facingOnScreen's, from the airframe's middle (AIRFRAME) to its nose;
     the ride's is from `middle` to the nose, `middle` a point over the
     pivot on the airframe's centreline for the riding camera to see (play()
     passes the Cabin's middle, else the model's): AIRFRAME sits beside its
     lens, out of its frame, and the Door marker it rides beside is off the
     centreline, near enough in line with the nose from back there to read
     as neither way.
     Reduce Motion on and off are both weighed, whichever the player has,
     so a frame rides or not on every screen alike, and
     scripts/cutscene_previz.py checks the one frame both ways, as it
     checks every other shot.
     A side that cannot be measured (facingOnScreen's nil: its middle out
     of the frame, or its nose and the point a quarter of the way to it
     both behind the lens) counts against the ride: going straight on with
     the dust-off's shot never crosses the line, and a cut to a ride whose
     screen direction was not weighed might. The built-in helicopter's
     Cabin is in the ride's frame, and the dust-off frames its airframe, so
     that falls to a supplied model: one without a Cabin, whose middle sits
     where the built-in's does, beside the lens, never rides.
     scripts/cutscene_previz.py's check_cuts holds every cut to this rule,
     measured the same way, wherever both sides can be measured, and its
     frames ride through this same test (ride_keeps_line). ]]
function CutsceneTimeline.rideKeepsLine(frame: Frame, middle: Vector3): boolean
	local away = SHOT.Away
	if not (away and frame.rideEye and frame.rideLook) then
		return false
	end
	local half = CUT.ReduceMotionCut / 2
	for _, reduced in { false, true } do
		local times = if reduced
			then { away.from - half, away.from + half }
			else { away.from - 0.001, away.from }
		local sides: { number? } = {}
		for index, t in times do
			local cf = CutsceneTimeline.helicopter(t, frame)
			local position, look, fov =
				CutsceneTimeline.camera(t, frame, reduced, cf:PointToWorldSpace(AIRFRAME))
			local from = if CutsceneTimeline.rides(t, frame) then middle else nil
			sides[index] = facingOnScreen(cf, position, look, fov, from)
		end
		local a, b = sides[1], sides[2]
		if not a or not b then
			return false
		end
		if math.min(math.abs(a), math.abs(b)) >= DIP_NEUTRAL and (a > 0) ~= (b > 0) then
			return false
		end
	end
	return true
end

--[[ What the camera must be able to see from where it stands. The camera is
     put once per shot, and pulled in front of anything between this point and
     where the shot wants it: the mast's light for the opening, the landing zone
     for the wide shots, the team for the shot over their shoulders, the door
     for the boarding. ]]
function CutsceneTimeline.cameraAnchor(t: number, frame: Frame): Vector3
	local name = CutsceneTimeline.shotAt(t)
	if name == "Dip" or name == "Beacon" or name == "Sighting" then
		return frame.beacon
	end
	if name == "Spotted" then
		return frame.board + UP * 3
	end
	if name == "Boarding" then
		return CutsceneTimeline.doorGround(frame) + UP * 3
	end
	return frame.lz + UP * 6
end

--[[ The seconds before Away's start over which shake's sway eases out. ]]
local SWAY_EASE = 0.6

--[[ Handheld life, in degrees of pitch and yaw. From Inbound's start, a slow
     sway, as from an operator breathing: two slow sines each way (from
     about a tenth to a fifth of a cycle a second), never more than Drift,
     eased out over the dust-off's last SWAY_EASE so that it is still by
     Away's start, where the ride floats on its own and a dust-off shot held
     to the end, with no ride beside the door to cut to, goes straight on
     without a jolt. While the helicopter is close to the ground with its
     blades biting (the end of the descent, and the lift), the rotor wash
     buffets it as well: gusts of two to three a second whose size itself
     breathes, up to Shake. Nothing on the climb and the Sighting, whose
     long lenses would magnify it. The controller adds none of it under
     Reduce Motion or with SCREEN SHAKE off (UiMotion.shakeAllowed). ]]
function CutsceneTimeline.shake(t: number): (number, number)
	local touchdown = SHOT.Touchdown
	local dustOff = SHOT.DustOff
	local stop = if SHOT.Away then SHOT.Away.from else dustOff.to
	if t < SHOT.Inbound.from or t >= stop then
		return 0, 0
	end
	local drift = CUT.Drift * (1 - smooth(along(t, stop - SWAY_EASE, stop)))
	local pitch = drift * (0.6 * math.sin(t * 0.83 + 0.4) + 0.4 * math.sin(t * 1.37 + 2.1))
	local yaw = drift * (0.6 * math.sin(t * 0.61 + 1.7) + 0.4 * math.sin(t * 1.19 + 0.3))
	local strength = 0
	if t >= touchdown.from + 2.0 and t < touchdown.to then
		strength = smooth(along(t, touchdown.from + 2.0, touchdown.from + 3.0))
	elseif t >= dustOff.from and t < dustOff.from + CUT.LiftSeconds then
		strength = 1 - smooth(along(t, dustOff.from + 0.6, dustOff.from + CUT.LiftSeconds))
	end
	if strength > 0 then
		-- Gusts: no two seconds alike, the size swelling and easing.
		local gust = CUT.Shake * strength * (0.65 + 0.35 * math.sin(t * 2.3 + 0.7))
		pitch += gust * (0.7 * math.sin(t * 13.1) + 0.3 * math.sin(t * 19.7 + 1.1))
		yaw += gust * (0.7 * math.sin(t * 14.6 + 2.0) + 0.3 * math.sin(t * 18.2))
	end
	return pitch, yaw
end

-- ── the screen ──────────────────────────────────────────────────────────────

--[[ How black the screen is at t, 0 to 1: the opening dip, the closing fade,
     and under Reduce Motion a short dip at every change of shot in place of a
     hard cut, but where the camera goes straight on through it: into Away
     for a frame with no ride beside the door (rides), whose dust-off shot
     holds to the end. ]]
function CutsceneTimeline.black(t: number, reduced: boolean, frame: Frame?): number
	local dip = CUT.Dip
	if t < dip then
		--[[ Fully black from the first frame and held there for half the dip,
		     so the cut from play to the mast happens out of sight, and the
		     real finale's horde, cleared under it by the server, has a moment
		     to vanish on every screen (the server's word arrives a little
		     late) before the picture comes up on the foot of the mast. ]]
		return 1 - smooth(along(t, dip / 2, dip))
	end
	local fade = SHOT.Fade
	if t >= fade.from then
		return smooth(along(t, fade.from, fade.to))
	end
	if reduced then
		local half = CUT.ReduceMotionCut / 2
		for index = 2, #CUT.Shots - 1 do
			local shot = CUT.Shots[index]
			if shot.name ~= "Away" or (frame ~= nil and CutsceneTimeline.rides(shot.from, frame)) then
				local distance = math.abs(t - shot.from)
				if distance < half then
					return 1 - distance / half
				end
			end
		end
	end
	return 0
end

--[[ The pilot's line on screen at t, or nil. ]]
function CutsceneTimeline.line(t: number): (string?, number)
	local windows: { { from: number, to: number, text: string } } = {
		-- As it banks round toward the signal, carried over the cut.
		{
			from = SHOT.Sighting.from + CUT.SightingPan,
			to = SHOT.Sighting.to + 0.6,
			text = CUT.PilotSighting,
		},
		-- The moment the searchlight settles on them, held into the descent.
		{
			from = SHOT.Spotted.from + CUT.SweepHold - 0.1,
			to = SHOT.Touchdown.from + 1.2,
			text = CUT.PilotSpotted,
		},
		{ from = CUT.BoardStart - 0.4, to = SHOT.Boarding.to - 0.2, text = CUT.PilotBoarding },
		-- Over the lift and the ride out, carried over the cut, gone before the fade.
		{ from = SHOT.DustOff.from + 0.3, to = SHOT.Fade.from - 0.1, text = CUT.PilotDustOff },
	}
	for _, window in windows do
		if t >= window.from and t < window.to then
			return window.text, t - window.from
		end
	end
	return nil, 0
end

--[[ When boarder `index` of `count` reaches the door, in seconds from T0. ]]
function CutsceneTimeline.boardAt(index: number, count: number): number
	local interval = math.min(CUT.BoardMaxInterval, CUT.BoardSpread / math.max(count, 1))
	return CUT.BoardStart + (index - 1) * interval
end

-- A run is this much quicker than its average at its quickest (runEase's
-- slope halfway through: 0.7 + 0.3 * 1.5).
local RUN_PEAK = 1.15

--[[ The run to the door for a boarder `distance` studs from it who has to
     reach it at `at`: when the run starts, and how long it takes. RunSpeed,
     between RunMinSeconds and RunMaxSeconds; and never quicker at its
     quickest than RunSprint, however long the way round, up to RunLongest. ]]
function CutsceneTimeline.runPlan(distance: number, at: number): (number, number)
	local seconds = math.clamp(distance / CUT.RunSpeed, CUT.RunMinSeconds, CUT.RunMaxSeconds)
	seconds = math.min(math.max(seconds, distance * RUN_PEAK / CUT.RunSprint), CUT.RunLongest)
	return at - seconds, seconds
end

--[[ The helicopter's pivot once landed, for placing the door and the cabin. ]]
function CutsceneTimeline.parked(frame: Frame): CFrame
	return body(parkedPoint(frame), frame.facing, 0, 0)
end

--[[ The ground outside the open door, where the people boarding run to: the
     ground's own height there, which a hover leaves below the door. ]]
function CutsceneTimeline.doorGround(frame: Frame): Vector3
	return Vector3.new(frame.door.X, frame.doorFloor or frame.lz.Y, frame.door.Z)
end

--[[ The Boarding shot's camera and where it looks, as camera() has them:
     out on the team's side and back toward the tail, low over the ground at
     the door, the look raised by half what the door stands over that ground,
     so a high door's climb stays in the frame. ]]
function CutsceneTimeline.boardingView(frame: Frame): (Vector3, Vector3)
	local right = frame.facing:Cross(UP)
	local door = CutsceneTimeline.doorGround(frame)
	local over = math.max(frame.door.Y + 0.1 - door.Y - 3.5, 0)
	local position = door - right * 13 - frame.facing * 9 + UP * 4.5
	return position, door + right * 0.5 + frame.facing + UP * (4.6 + 0.5 * over)
end

-- ── the boarding ────────────────────────────────────────────────────────────
--[[ Where each of the people boarding goes, the way there and when, and where
     their stand-in is from reaching the door until it is sat, all relative to
     the helicopter's pivot, which stands parked through it. Pure, like the
     rest: CutsceneController walks the runs over the real ground and drives
     the stand-ins from these, and scripts/cutscene_previz.py ports them and
     checks every team size at every door height up to DoorRiseMax, in full
     3D against the airframe and each other. ]]

local ROOT_HEIGHT = 3 -- an R15 root over its feet standing: what the plan is timed for
local SEAT_HEIGHT = 1.5 -- and over a seat sitting; each stand-in places its own
local UP_LEADS = 0.6 -- a hop is all the way up this far through it...
local IN_LAGS = 0.4 -- ...and only starts in this far through, so the feet are over the sill first
local HOP_POSE = 0.65 -- a hop in lands on its feet, walking, from here
local SIT_POSE = 0.5 -- a hop back up onto a seat sits from here
local SIT_ARC = 0.25 -- studs that hop's root passes over the straight line
local SIT_SIDE = 0.76 -- a sit's step sideways into line with the seat starts this far through
local GROUND_DUCK = { 0.25, 0.3 } -- when a hop from the ground starts leaning in, and over how long
local HANG_DUCK = { 0.3, 0.2 } -- and a hop in from hanging: once the body is past the door's floor
local CLIMB_CLEAR = 0.55 -- a single hop has left its take-off point clear this far through
local CLEAR_ROOM = 2.05 -- and not before its root stays this far from where it stood there
local CLEAR_SAMPLES = 40 -- through each stage, to find when
local BOARD_GAP = 0.1 -- and the next one in by that way in starts this long after
local PASS_NEAR = 2.2 -- a way passing a turning point nearer than this waits for its sitter to sit
local DOOR_NEAR = 1.5 -- a door seat this near a way in waits for whoever climbs there to rise
local WALK_CORNER = 0.5 -- studs either side of a corner a walk turns over
local ARC_ENDS = 0.85 -- a hop's feet are back on the line up this far in, under the roof's edge
local ACROSS_LEADS = 0.25 -- a hop is across onto the way in inside this far through
local TURN_STEP = 0.6 -- a door sitter's turn steps back to the take-off point from this far through
local REACH_UP = 0.5 -- a jump to hang has its arms up at its sides this far through, then leans them in
local REACH_DOWN = 0.4 -- and the hop on from the hang has them down at its sides this far through
local REACH_FRONT = 90 -- a door sitter (facing out) raises its arms this far round toward its front
local ENTER_AT = 0.45 -- a climb is in past the hull this far through its last hop
local LEAVE_RISE = 2 -- and has left the ground at the door once it stands this far up
local ENTER_CLEAR = 1.65 -- in only once the last one in has walked this far on
local ENTRY_REACH = 2.9 -- and only once sat, where it turns this near where the next lands
local PASS_GAP = 0.1 -- a turning point an earlier walk passes, turned at this long after
local DOOR_LEAD = 0.12 -- a door sitter arrives this long after the climber beside it has left the ground
local DOOR_CLEAR = 0.2 -- and after the other door sitter has (at a high door, if one at a time there), and
-- at a door one hop up after every climber has
--[[ At a door high enough to hang from, each climb waits for every earlier
     one's root to be this far in from where it left the ground (outTime:
     out of the door's way), the furthest of these that leaves everybody sat
     in time (boardingPlan). ]]
local HANG_ROOMS = { 1.5, 1.2, 0.9, 0.6 }
local DOOR_SIT_GAP = 0.1 -- and is sat this long after the last one in has walked off the door
local DOOR_REACH = 3 -- and after anybody sitting this near its seat has sat
local HURRY_MIN = 0.6 -- walks, turns and sits as quick as this share of their time, at the last
local HURRY_STEPS = 8 -- tried in this many steps
--[[ A sitter's shins in the seat's own frame (forward is -Z): x within
     SHINS[1] either side, z from SHINS[2] to SHINS[3]. ]]
local SHINS = { 0.975, -2.075, -1.125 }
--[[ A stander's and a sitter's body seen from above, in their own frames (x
     across, z along, forward is -Z): {x0, x1, z0, z1} boxes. A standing place
     is kept only where its stander clears every seat's sitter, and every
     other stander, by ROOM_GAP. ]]
local STANDER = { { -1.925, 1.925, -0.5, 0.5 } }
local SITTER = {
	{ -1, 1, -0.625, 0.625 },
	{ -0.975, 0.975, SHINS[2], 0.2 },
	{ -1.925, -0.975, -1.55, 0.35 },
	{ 0.975, 1.925, -1.55, 0.35 },
}
local ROOM_GAP = 0.05
local YAW_IN = -math.pi / 2 -- facing the helicopter's +X: in at the door
local YAW_OUT = math.pi / 2
local FOOT_PAD = 0.01 -- a way round a keep-out passes its corners this far out
local RUN_SAMPLE = 0.05 -- seconds between the moments a run is weighed against one under way
local RUN_TRIES = 3 -- bends tried round runs under way
local START_SLACK = 0.1 -- a spot a leg starts within its clear of counts once it comes this much nearer
local ROUND_MARKS = 2 -- times the way round the keep-outs is found again round the marks it passes
local EXIT_TURNS = { 30, -30, 60, -60, 90, -90 } -- degrees off its first leg a run may leave its start by...
local EXIT_REACH = { 3, 4.5 } -- ...to a corner this far out (cornersRound's exits)
local MARK_LEAST = 0.5 -- a mark is kept out of no less than this round (else left to the bends)

local function turnYaw(a: number, b: number, alpha: number): number
	local delta = (b - a + math.pi) % (2 * math.pi) - math.pi
	return a + delta * clamp01(alpha)
end

local function yawOf(direction: Vector3): number
	return math.atan2(-direction.X, -direction.Z)
end

--[[ How far under the cabin's floor the ground at the door can be and still
     be climbed: a jump to hang by the hands from the floor, then the hop in. ]]
function CutsceneTimeline.climbReach(): number
	return CUT.HopMaxRise + ROOT_HEIGHT + CUT.HangReach
end

--[[ How long a hop up `rise` studs takes: HopSeconds for HopRise, longer for
     a higher one, by the square root, as a jump does. ]]
function CutsceneTimeline.hopSeconds(rise: number): number
	return CUT.HopSeconds * math.max(1, math.sqrt(math.max(rise, 0) / CUT.HopRise))
end

--[[ A hop, u of the way through: how far up (0 to 1, leading), how far in (0
     to 1, lagging), how far over the line between the two the feet pass
     (studs, back on it ARC_ENDS of the way in, so the head passes under the
     roof's edge inside the door), and how far leant in (0 to 1 of HopDuck):
     from `duckFrom` through it over `duckOver`, and upright again as it
     lands. ]]
function CutsceneTimeline.hop(u: number, duckFrom: number, duckOver: number): (number, number, number, number)
	local up = smooth(u / UP_LEADS)
	local inward = smooth((u - IN_LAGS) / (1 - IN_LAGS))
	local arc = CUT.HopArc * math.sin(math.pi * clamp01(inward / ARC_ENDS))
	local duck = smooth((u - duckFrom) / duckOver) * (1 - smooth((inward - 0.45) / 0.55))
	return up, inward, arc, duck
end

--[[ The root of a body with its feet at `feet`, facing `yaw`, leant in by
     `lean` degrees about a point HopDuckPivot over the feet (the hips), the
     root `height` over the feet standing. ]]
function CutsceneTimeline.leanRoot(feet: Vector3, yaw: number, lean: number, height: number): CFrame
	local pivot = CUT.HopDuckPivot
	return CFrame.new(feet + UP * pivot)
		* CFrame.Angles(0, yaw, 0)
		* CFrame.Angles(-math.rad(lean), 0, 0)
		* CFrame.new(0, height - pivot, 0)
end

--[[ The length of a path along the ground, flat across. ]]
function CutsceneTimeline.pathLength(points: { Vector3 }): number
	local total = 0
	for index = 1, #points - 1 do
		local leg = points[index + 1] - points[index]
		total += math.sqrt(leg.X * leg.X + leg.Z * leg.Z)
	end
	return total
end

--[[ Where a body is `f` (0 to 1) of the way along a path, flat across, and
     the way that leg of it heads. ]]
function CutsceneTimeline.alongPath(points: { Vector3 }, f: number): (Vector3, Vector3)
	local goal = clamp01(f) * CutsceneTimeline.pathLength(points)
	for index = 1, #points - 1 do
		local a, b = points[index], points[index + 1]
		local leg = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
		local size = leg.Magnitude
		if goal <= size or index == #points - 1 then
			return a:Lerp(b, if size < 1e-9 then 0 else math.min(goal / size, 1)), leg
		end
		goal -= size
	end
	return points[#points], -Vector3.zAxis
end

--[[ The way a body walking a path faces `f` of the way along it: turning
     over WALK_CORNER studs either side of each corner, and over the first
     WALK_CORNER from `startYaw`, the way it came in. ]]
function CutsceneTimeline.walkYaw(points: { Vector3 }, f: number, startYaw: number): number
	local yaws: { number }, sizes: { number } = {}, {}
	local total = 0
	for index = 1, #points - 1 do
		local leg = points[index + 1] - points[index]
		local size = math.sqrt(leg.X * leg.X + leg.Z * leg.Z)
		sizes[index] = size
		yaws[index] = yawOf(Vector3.new(leg.X, 0, leg.Z))
		total += size
	end
	local goal = clamp01(f) * total
	if goal < WALK_CORNER then
		return turnYaw(startYaw, yaws[1], smooth(goal / WALK_CORNER))
	end
	local done = 0
	for index = 1, #sizes do
		local size = sizes[index]
		if goal <= done + size or index == #sizes then
			local yaw = yaws[index]
			if index < #yaws and goal > done + size - WALK_CORNER then
				yaw = turnYaw(
					yaws[index],
					yaws[index + 1],
					smooth((goal - (done + size - WALK_CORNER)) / (2 * WALK_CORNER))
				)
			end
			if index > 1 and goal < done + WALK_CORNER then
				yaw = turnYaw(yaws[index - 1], yaws[index], smooth(0.5 + (goal - done) / (2 * WALK_CORNER)))
			end
			return yaw
		end
		done += size
	end
	return yaws[#yaws]
end

--[[ How near, flat across, a path passes a point. ]]
local function flatGap(points: { Vector3 }, spot: Vector3): number
	local best = math.huge
	for index = 1, #points - 1 do
		local a, b = points[index], points[index + 1]
		local legX, legZ = b.X - a.X, b.Z - a.Z
		local size2 = legX * legX + legZ * legZ
		local s = if size2 < 1e-9 then 0 else clamp01(((spot.X - a.X) * legX + (spot.Z - a.Z) * legZ) / size2)
		local dx, dz = a.X + legX * s - spot.X, a.Z + legZ * s - spot.Z
		best = math.min(best, math.sqrt(dx * dx + dz * dz))
	end
	return best
end

--[[ How near, flat across, a path passes a point, and how far along it (0 to
     1 of its length) it is nearest. ]]
local function nearestAlong(points: { Vector3 }, spot: Vector3): (number, number)
	local best, bestAt, done = math.huge, 0, 0
	local total = CutsceneTimeline.pathLength(points)
	for index = 1, #points - 1 do
		local a, b = points[index], points[index + 1]
		local legX, legZ = b.X - a.X, b.Z - a.Z
		local size2 = legX * legX + legZ * legZ
		local s = if size2 < 1e-9 then 0 else clamp01(((spot.X - a.X) * legX + (spot.Z - a.Z) * legZ) / size2)
		local dx, dz = a.X + legX * s - spot.X, a.Z + legZ * s - spot.Z
		local gap = math.sqrt(dx * dx + dz * dz)
		if gap < best then
			best = gap
			bestAt = if total > 1e-9 then (done + math.sqrt(size2) * s) / total else 1
		end
		done += math.sqrt(size2)
	end
	return best, bestAt
end

local function joined(a: Vector3, corners: { Vector3 }, b: Vector3): { Vector3 }
	local path = { a }
	for _, corner in corners do
		table.insert(path, corner)
	end
	table.insert(path, b)
	return path
end

--[[ A keep-out: a rectangle `core` ({x0, x1, z0, z1}) seen from above, in a
     frame `cf` turned about the vertical only, kept `clear` round; `round`
     cuts its corners on that clear's circle (an octagon), else they are
     square (keepShape). And one as a convex polygon in the world, flat
     across: its corners in order, and each side's outward normal. ]]
type KeepOut = { cf: CFrame, core: { number }, clear: number, round: boolean }
type Shape = { corners: { Vector3 }, normals: { Vector3 } }

--[[ What a run to the door from `from` keeps out of: the airframe's
     footprint ({x0, x1, z0, z1} about the parked pivot: the controller's
     footprintOf), FootClear round it, its corners square (the way the runs
     have always gone round it); and the radio mast's foot, MastRunClear
     round it, its corners cut (no nearer than that to any part of it):
     `mast` ({cf, rect}, the parts of the mast a running body would meet: the
     controller's planBoarding, its mastFootprint), or, where those are not
     known, a square MastRunRadius either side of frame.beaconFoot, square to
     the airframe.
     A run that starts within the mast's clear, outside its core, keeps out
     of it only as far out as it starts (by START_SLACK), so it never steps
     sideways first; one that starts within the airframe's steps out of it
     by the nearest side (roundAirframe), as the runs always have.
     And the props on the way (`props`, {cf, rect} each: the box of a part
     the run would have run into, seen from above, the controller's
     planRun), ObstacleClear round each, their corners cut, kept out of as
     the mast is; one that also takes in where the square approach starts
     (`goal`) only as far out as that; one the run starts on or in, or that
     covers that start, not at all: there is no way round it. ]]
local function keepOuts(
	frame: Frame,
	footprint: { number }?,
	mast: { cf: CFrame, rect: { number } }?,
	from: Vector3,
	props: { { cf: CFrame, rect: { number } } }?,
	goal: Vector3?
): { KeepOut }
	local parked = CutsceneTimeline.parked(frame)
	local outs: { KeepOut } = {}
	if footprint then
		table.insert(outs, { cf = parked, core = footprint, clear = CUT.FootClear, round = false })
	end
	if mast then
		table.insert(outs, { cf = mast.cf, core = mast.rect, clear = CUT.MastRunClear, round = true })
	elseif frame.beaconFoot then
		local r = CUT.MastRunRadius
		table.insert(outs, {
			cf = CFrame.new(frame.beaconFoot) * parked.Rotation,
			core = { -r, r, -r, r },
			clear = CUT.MastRunClear,
			round = true,
		})
	end
	for _, prop in props or {} do
		local clear, covered = CUT.ObstacleClear, false
		for _, point in { from, goal or from } do
			local at = prop.cf:PointToObjectSpace(point)
			local r = prop.rect
			local dx = math.max(r[1] - at.X, 0, at.X - r[2])
			local dz = math.max(r[3] - at.Z, 0, at.Z - r[4])
			local reach = math.sqrt(dx * dx + dz * dz)
			covered = covered or reach <= 0
			clear = math.min(clear, math.max(reach - START_SLACK, 0))
		end
		if not covered then
			table.insert(outs, { cf = prop.cf, core = prop.rect, clear = clear, round = true })
		end
	end
	for _, keep in outs do
		local at = keep.cf:PointToObjectSpace(from)
		local r = keep.core
		local dx = math.max(r[1] - at.X, 0, at.X - r[2])
		local dz = math.max(r[3] - at.Z, 0, at.Z - r[4])
		if keep.round and (dx > 0 or dz > 0) then
			local reach = math.sqrt(dx * dx + dz * dz)
			if reach - START_SLACK < keep.clear then
				keep.clear = math.max(reach - START_SLACK, 0)
			end
		end
	end
	return outs
end

--[[ A keep-out `more` beyond its clear, as a convex polygon in the world. ]]
local function keepShape(keep: KeepOut, more: number): Shape
	local r, c = keep.core, keep.clear + more
	local x0, x1, z0, z1 = r[1], r[2], r[3], r[4]
	local outline: { { number } }
	if keep.round then
		local k = c * (math.sqrt(2) - 1)
		outline = {
			{ x0 - k, z0 - c },
			{ x1 + k, z0 - c },
			{ x1 + c, z0 - k },
			{ x1 + c, z1 + k },
			{ x1 + k, z1 + c },
			{ x0 - k, z1 + c },
			{ x0 - c, z1 + k },
			{ x0 - c, z0 - k },
		}
	else
		outline = { { x0 - c, z0 - c }, { x1 + c, z0 - c }, { x1 + c, z1 + c }, { x0 - c, z1 + c } }
	end
	-- (A corner cut to nothing, at no clear, is one corner.)
	local corners: { Vector3 } = {}
	for _, p in outline do
		local corner = keep.cf:PointToWorldSpace(Vector3.new(p[1], 0, p[2]))
		local last = corners[#corners]
		if not last or math.sqrt((corner.X - last.X) ^ 2 + (corner.Z - last.Z) ^ 2) > 1e-6 then
			table.insert(corners, corner)
		end
	end
	if #corners > 1 then
		local first, last = corners[1], corners[#corners]
		if math.sqrt((first.X - last.X) ^ 2 + (first.Z - last.Z) ^ 2) <= 1e-6 then
			table.remove(corners)
		end
	end
	local mx, mz = 0, 0
	for _, corner in corners do
		mx += corner.X / #corners
		mz += corner.Z / #corners
	end
	local normals: { Vector3 } = {}
	for i, a in corners do
		local b = corners[i % #corners + 1]
		local nx, nz = b.Z - a.Z, a.X - b.X
		local size = math.sqrt(nx * nx + nz * nz)
		nx, nz = nx / size, nz / size
		if nx * (a.X - mx) + nz * (a.Z - mz) < 0 then
			nx, nz = -nx, -nz
		end
		table.insert(normals, Vector3.new(nx, 0, nz))
	end
	return { corners = corners, normals = normals }
end

--[[ Whether the segment from a to b passes through the inside of a convex
     polygon (keepShape), flat across. ]]
local function cutsShape(a: Vector3, b: Vector3, shape: Shape): boolean
	local lo, hi = 0, 1
	local dx, dz = b.X - a.X, b.Z - a.Z
	for i, v in shape.corners do
		local n = shape.normals[i]
		local num = n.X * (v.X - a.X) + n.Z * (v.Z - a.Z)
		local den = n.X * dx + n.Z * dz
		if math.abs(den) < 1e-12 then
			if num <= 0 then
				return false
			end
		else
			local s = num / den
			if den < 0 then
				lo = math.max(lo, s)
			else
				hi = math.min(hi, s)
			end
			if lo >= hi then
				return false
			end
		end
	end
	return hi - lo > 1e-9
end

local function cutsAny(shapes: { Shape }, a: Vector3, b: Vector3): boolean
	for _, shape in shapes do
		if cutsShape(a, b, shape) then
			return true
		end
	end
	return false
end

--[[ The corners of the shortest way from a to goal round `shapes`, by the
     corners of `nodesOf` (each a polygon a little beyond its shape):
     Dijkstra over a, every one of those corners and the goal, flat across. ]]
local function shortest(a: Vector3, goal: Vector3, shapes: { Shape }, nodesOf: { Shape }): { Vector3 }
	local nodes: { Vector3 } = { a }
	for _, shape in nodesOf do
		for _, corner in shape.corners do
			table.insert(nodes, corner)
		end
	end
	table.insert(nodes, goal)
	local best: { number }, prev: { [number]: number }, done: { boolean } = {}, {}, {}
	for k = 1, #nodes do
		best[k] = math.huge
		done[k] = false
		-- A corner well inside another keep-out is never reached (every way to
		-- it cuts in): left out from the start, the same answer, sooner.
		if k > 1 and k < #nodes then
			local p = nodes[k]
			for _, shape in shapes do
				local depth = math.huge
				for i, v in shape.corners do
					local n = shape.normals[i]
					depth = math.min(depth, n.X * (v.X - p.X) + n.Z * (v.Z - p.Z))
				end
				if depth > 1e-4 then
					done[k] = true
					break
				end
			end
		end
	end
	best[1] = 0
	for _ = 1, #nodes do
		local i = 0
		for k = 1, #nodes do
			if not done[k] and (i == 0 or best[k] < best[i]) then
				i = k
			end
		end
		if i == 0 then
			break -- (never: the goal is always there to settle last)
		end
		done[i] = true
		if i == #nodes then
			break -- the goal's way is settled
		end
		for j = 1, #nodes do
			if not done[j] then
				-- (Whether the leg is clear is asked only of one that would be shorter.)
				local d = best[i] + math.sqrt((nodes[j].X - nodes[i].X) ^ 2 + (nodes[j].Z - nodes[i].Z) ^ 2)
				if d < best[j] - 1e-12 and not cutsAny(shapes, nodes[i], nodes[j]) then
					best[j], prev[j] = d, i
				end
			end
		end
	end
	local chain: { Vector3 } = {}
	local k = prev[#nodes]
	while k ~= nil and k ~= 1 do
		table.insert(chain, 1, nodes[k])
		k = prev[k]
	end
	return chain
end

--[[ The corners a way from `from` to `goal` takes round the keep-outs
     (keepOuts): none where the straight way is clear of them, else the
     shortest way by their corners, FOOT_PAD out; from inside one, out by its
     nearest side first. And where that way passes one of `marks` ({point,
     clear, push}: a teammate still waiting, the Boarding lens) nearer than
     its clear, or than the way starts or ends, a square that far round it,
     square to the airframe, is kept out of too, and the way found again
     (ROUND_MARKS times at most): a corner no bend can move is never by
     anybody. World points, at from's height. ]]
local function roundAirframe(
	frame: Frame,
	outs: { KeepOut },
	from: Vector3,
	goal: Vector3,
	marks: { { any } }
): { Vector3 }
	local out: { Vector3 } = {}
	local a = from
	local shapes: { Shape } = {}
	for _, keep in outs do
		table.insert(shapes, keepShape(keep, 0))
	end
	for _, shape in shapes do
		local nearest, depth, inside = 0, math.huge, true
		for i, v in shape.corners do
			local n = shape.normals[i]
			local d = n.X * (v.X - a.X) + n.Z * (v.Z - a.Z)
			if d <= 0 then
				inside = false
				break
			end
			if d < depth then
				nearest, depth = i, d
			end
		end
		if inside then
			local n = shape.normals[nearest]
			a = Vector3.new(a.X + n.X * (depth + FOOT_PAD), a.Y, a.Z + n.Z * (depth + FOOT_PAD))
			table.insert(out, a)
			break
		end
	end
	if not cutsAny(shapes, a, goal) then
		return out
	end
	local nodesOf: { Shape } = {}
	for _, keep in outs do
		table.insert(nodesOf, keepShape(keep, FOOT_PAD))
	end
	local chain = shortest(a, goal, shapes, nodesOf)
	local cf = CutsceneTimeline.parked(frame)
	local la, lg = cf:PointToObjectSpace(a), cf:PointToObjectSpace(goal)
	local kept: { [number]: boolean } = {}
	for _ = 1, ROUND_MARKS do
		local way = joined(a, chain, goal)
		local added = false
		for k, mark in marks do
			local spot: Vector3, clear: number = mark[1], mark[2]
			local ls = cf:PointToObjectSpace(spot)
			local near = math.min(
				clear,
				math.sqrt((ls.X - la.X) ^ 2 + (ls.Z - la.Z) ^ 2) - START_SLACK,
				math.sqrt((ls.X - lg.X) ^ 2 + (ls.Z - lg.Z) ^ 2) - START_SLACK
			)
			if not kept[k] and flatGap(way, spot) < near then
				local half = math.min(
					near,
					math.max(math.abs(ls.X - la.X), math.abs(ls.Z - la.Z)) - START_SLACK,
					math.max(math.abs(ls.X - lg.X), math.abs(ls.Z - lg.Z)) - START_SLACK
				)
				if half >= MARK_LEAST then
					kept[k] = true
					local square: KeepOut = {
						cf = CFrame.new(spot) * cf.Rotation,
						core = { 0, 0, 0, 0 },
						clear = half,
						round = false,
					}
					table.insert(shapes, keepShape(square, 0))
					table.insert(nodesOf, keepShape(square, FOOT_PAD))
					added = true
				end
			end
		end
		if not added then
			break
		end
		chain = shortest(a, goal, shapes, nodesOf)
	end
	for _, node in chain do
		table.insert(out, Vector3.new(node.X, from.Y, node.Z))
	end
	return out
end

--[[ The corners for one leg of a path, from a to b, so it passes each spot
     ({point, clear, push}) at least its `clear` off, or, one the leg starts
     or ends nearer than that, no nearer than it starts or ends (by
     START_SLACK: a teammate standing beside where a run starts, or by the
     corner it has to turn, is not run into to get round another). Each run
     of spots it passes too near, taken together, gets a stretch past the
     furthest of them by its `push`, from `clear` before the first to `clear`
     after the last, all on whichever side of the leg leaves the way least
     short of the clearance it misses most (one run straight through a
     teammate is worse than two near passes), then of those clearances all
     told (a way that cuts into a keep-out, `shapes`, counted worse than
     any), then is shorter; or no corners at all, where neither side does
     better than the leg as it is (a bend that only trades one teammate run
     past for another is no help). In order along the leg, so the way never
     turns back on itself. ]]
local function cornersRound(
	a: Vector3,
	b: Vector3,
	spots: { { any } },
	shapes: { Shape },
	exits: boolean?
): { Vector3 }
	local legX, legZ = b.X - a.X, b.Z - a.Z
	local size = math.sqrt(legX * legX + legZ * legZ)
	if size < 1e-6 then
		return {}
	end
	local dx, dz = legX / size, legZ / size
	local nx, nz = -dz, dx
	-- How near the way may pass each spot: its clear, or where it starts or ends.
	local near: { number } = {}
	for k, mark in spots do
		local spot: Vector3 = mark[1]
		near[k] = math.min(
			mark[2],
			math.sqrt((spot.X - a.X) ^ 2 + (spot.Z - a.Z) ^ 2) - START_SLACK,
			math.sqrt((spot.X - b.X) ^ 2 + (spot.Z - b.Z) ^ 2) - START_SLACK
		)
	end
	-- A way for the leg, weighed: its legs that cut into a keep-out, how far
	-- short of its clearance it passes the spot it passes nearest that (one
	-- run straight through somebody is worse than two near passes), how short
	-- of theirs it passes them all, all told, and its length.
	local function worth(path: { Vector3 }): (number, number, number, number)
		local cuts, worst, short = 0, 0, 0
		for index = 1, #path - 1 do
			if cutsAny(shapes, path[index], path[index + 1]) then
				cuts += 1
			end
		end
		for k, mark in spots do
			local miss = math.max(near[k] - flatGap(path, mark[1]), 0)
			worst = math.max(worst, miss)
			short += miss
		end
		return cuts, worst, short, CutsceneTimeline.pathLength(path)
	end
	local best: { Vector3 } = {}
	local bestCuts, bestWorst, bestShort, bestLength = worth({ a, b })
	if bestCuts == 0 and bestShort == 0 then
		return best -- nobody too near: no side could do better
	end
	for _, side in { 1, -1 } do
		local blocking: { [number]: { number } } = {}
		local corners: { Vector3 } = {}
		for _ = 1, 3 do
			local path = joined(a, corners, b)
			local added = false
			for k, mark in spots do
				local spot: Vector3, clear: number = mark[1], mark[2]
				if not blocking[k] and flatGap(path, spot) < near[k] then
					local rx, rz = spot.X - a.X, spot.Z - a.Z
					local alongLeg = rx * dx + rz * dz
					if alongLeg > 0 and alongLeg < size then
						blocking[k] = { alongLeg, rx * nx + rz * nz, clear, mark[3] }
						added = true
					end
				end
			end
			if not added then
				break
			end
			local sorted: { { number } } = {}
			for _, entry in blocking do
				table.insert(sorted, entry)
			end
			table.sort(sorted, function(p, q)
				for i = 1, 4 do
					if p[i] ~= q[i] then
						return p[i] < q[i]
					end
				end
				return false
			end)
			local stretches: { { number } } = {}
			for _, entry in sorted do
				local lo, hi = math.max(entry[1] - entry[3], 0), math.min(entry[1] + entry[3], size)
				local offset = entry[2] + side * entry[4]
				local last = stretches[#stretches]
				if last and lo <= last[2] then
					last[2] = math.max(last[2], hi)
					last[3] = if side > 0 then math.max(last[3], offset) else math.min(last[3], offset)
				else
					table.insert(stretches, { lo, hi, offset })
				end
			end
			corners = {}
			for _, stretch in stretches do
				for _, s in { stretch[1], stretch[2] } do
					table.insert(
						corners,
						Vector3.new(a.X + dx * s + nx * stretch[3], a.Y, a.Z + dz * s + nz * stretch[3])
					)
				end
			end
		end
		local cuts, worst, short, length = worth(joined(a, corners, b))
		if
			cuts < bestCuts
			or (
				cuts == bestCuts
				and (
					worst < bestWorst
					or (
						worst == bestWorst
						and (short < bestShort or (short == bestShort and length < bestLength))
					)
				)
			)
		then
			best, bestCuts, bestWorst, bestShort, bestLength = corners, cuts, worst, short, length
		end
	end
	--[[ And for the leg a run starts on (`exits`), one corner EXIT_REACH out
	     from where it starts, EXIT_TURNS off the leg, weighed the same way:
	     one starting hemmed in by teammates (a cluster, a huddle) leaves
	     between two of them, where bending round one side only takes it
	     through the next. Never one the way would turn back through by more
	     than bendRound's 120 degrees (only on a short leg): bendRound cuts
	     such a corner, but not where the run starts inside a keep-out, by
	     the door, and there the run would double back. ]]
	if exits then
		for _, turn in EXIT_TURNS do
			local c, s = math.cos(math.rad(turn)), math.sin(math.rad(turn))
			local ex, ez = dx * c - dz * s, dx * s + dz * c
			for _, reach in EXIT_REACH do
				local w = Vector3.new(a.X + ex * reach, a.Y, a.Z + ez * reach)
				local vx, vz = b.X - w.X, b.Z - w.Z
				local lv = math.sqrt(vx * vx + vz * vz)
				if lv > 1e-6 and (ex * vx + ez * vz) / lv < -0.5 then
					continue
				end
				local cuts, worst, short, length = worth({ a, w, b })
				if
					cuts < bestCuts
					or (
						cuts == bestCuts
						and (
							worst < bestWorst
							or (
								worst == bestWorst
								and (short < bestShort or (short == bestShort and length < bestLength))
							)
						)
					)
				then
					best, bestCuts, bestWorst, bestShort, bestLength = { w }, cuts, worst, short, length
				end
			end
		end
	end
	return best
end

--[[ `points` with corners put into each of its legs but the last `keep`, so
     it passes each of `spots` ({point, clear, push}) at least its `clear`
     off, flat across, and stays out of the keep-outs, `outs` (cornersRound;
     its first leg, from where the run starts, with its exits too). ]]
local function bendRound(
	outs: { KeepOut },
	points: { Vector3 },
	spots: { { any } },
	keep: number
): { Vector3 }
	local shapes: { Shape } = {}
	for _, keepOut in outs do
		table.insert(shapes, keepShape(keepOut, 0))
	end
	local out = { points[1] }
	for index = 1, #points - 1 do
		if index <= #points - 1 - keep then
			for _, corner in cornersRound(points[index], points[index + 1], spots, shapes, index == 1) do
				table.insert(out, corner)
			end
		end
		table.insert(out, points[index + 1])
	end
	--[[ A corner the way turns back through (sharper than 120 degrees) is cut
	     across, where that cuts into no keep-out: two legs bent round the
	     same spot beside a corner of the way would otherwise dip back to the
	     corner and out again. Never the start, the end, or the corner the
	     square approach starts from. ]]
	local k = 2
	while k < #out - 1 do
		local a, v, b = out[k - 1], out[k], out[k + 1]
		local ux, uz, wx, wz = v.X - a.X, v.Z - a.Z, b.X - v.X, b.Z - v.Z
		local lu, lw = math.sqrt(ux * ux + uz * uz), math.sqrt(wx * wx + wz * wz)
		if
			lu > 1e-6
			and lw > 1e-6
			and (ux * wx + uz * wz) / (lu * lw) < -0.5
			and not cutsAny(shapes, a, b)
		then
			table.remove(out, k)
			k = math.max(2, k - 1)
		else
			k += 1
		end
	end
	return out
end

--[[ Sitting back from standing, the root at `from`, onto a seat, the root at
     `to`, the body facing `yaw`: back and down together, and any step
     sideways into line with the seat at the end. ]]
function CutsceneTimeline.sitBack(from: Vector3, to: Vector3, yaw: number, u: number): Vector3
	local back = Vector3.new(math.sin(yaw), 0, math.cos(yaw))
	local d = to - from
	local behind = d.X * back.X + d.Z * back.Z
	local side = Vector3.new(d.X - back.X * behind, 0, d.Z - back.Z * behind)
	local k = smooth(u)
	return from + back * (behind * k) + side * smooth((u - SIT_SIDE) / (1 - SIT_SIDE)) + UP * (d.Y * k)
end

--[[ How far along its way a run is, `u` of the way through its time: quickest
     in the middle. ]]
function CutsceneTimeline.runEase(u: number): number
	return u * 0.7 + smooth(u) * 0.3
end

--[[ Where a run along `path`, at the door at `at`, would come within RunRoom
     of a run already under way (`runners`: {path, from, seconds} each), the
     nearest: that run's point then, and how near; nil if nowhere. Timed as
     it would run: from when runPlan starts it, or from `now`, the moment it
     is planned at, if that is later (startRun runs it in the time left). ]]
local function runConflict(
	path: { Vector3 },
	at: number,
	runners: { { any } },
	now: number?
): (Vector3?, number)
	local start = CutsceneTimeline.runPlan(CutsceneTimeline.pathLength(path), at)
	if now and now > start then
		start = now
	end
	local seconds = math.max(at - start, 1e-3)
	local worst, spot = math.huge, nil
	for _, runner in runners do
		local other: { Vector3 }, otherFrom: number, otherTime: number = runner[1], runner[2], runner[3]
		local t0, t1 = math.max(start, otherFrom), math.min(at, otherFrom + otherTime)
		local k = 0
		while t0 + k * RUN_SAMPLE <= t1 do
			local t = t0 + k * RUN_SAMPLE
			local mine =
				CutsceneTimeline.alongPath(path, CutsceneTimeline.runEase(clamp01((t - start) / seconds)))
			local theirs = CutsceneTimeline.alongPath(
				other,
				CutsceneTimeline.runEase(clamp01((t - otherFrom) / otherTime))
			)
			local gap = math.sqrt((mine.X - theirs.X) ^ 2 + (mine.Z - theirs.Z) ^ 2)
			if gap < CUT.RunRoom and gap < worst then
				worst, spot = gap, theirs
			end
			k += 1
		end
	end
	return spot, worst
end

--[[ A whole way weighed as cornersRound weighs a leg's: its legs that cut
     into a keep-out (`shapes`), how far short of its clearance it passes the
     mark ({point, clear, push}) it misses most (no nearer than its start or
     end, by START_SLACK), how short of theirs all told, and its length. ]]
local function wayWorth(
	path: { Vector3 },
	marks: { { any } },
	shapes: { Shape }
): (number, number, number, number)
	local cuts, worst, short = 0, 0, 0
	for index = 1, #path - 1 do
		if cutsAny(shapes, path[index], path[index + 1]) then
			cuts += 1
		end
	end
	local a, b = path[1], path[#path]
	for _, mark in marks do
		local spot: Vector3, clear: number = mark[1], mark[2]
		local near = math.min(
			clear,
			math.sqrt((spot.X - a.X) ^ 2 + (spot.Z - a.Z) ^ 2) - START_SLACK,
			math.sqrt((spot.X - b.X) ^ 2 + (spot.Z - b.Z) ^ 2) - START_SLACK
		)
		local miss = math.max(near - flatGap(path, spot), 0)
		worst = math.max(worst, miss)
		short += miss
	end
	return cuts, worst, short, CutsceneTimeline.pathLength(path)
end

--[[ How far out from the take-off point a run comes in square to the door:
     ApproachRun, or less, down to ApproachMin, where a teammate still
     waiting (`spots`) stands within PassClear of that, so the run can bend
     round them to it, or a prop on the way (`props`, keepOuts) comes within
     ObstacleClear of it, so the run comes in clear of it. ]]
local function approachRoom(
	takeOff: Vector3,
	outward: Vector3,
	spots: { Vector3 },
	props: { { cf: CFrame, rect: { number } } }?
): number
	local length = CUT.ApproachRun
	local c = CUT.PassClear
	for _, spot in spots do
		local rx, rz = spot.X - takeOff.X, spot.Z - takeOff.Z
		local along = rx * outward.X + rz * outward.Z
		local side = math.abs(rx * outward.Z - rz * outward.X)
		if side < c and along > 0 then
			length = math.min(length, along - math.sqrt(c * c - side * side))
		end
	end
	for _, prop in props or {} do
		-- Where the approach, out from the take-off point, comes into its clear.
		local shape =
			keepShape({ cf = prop.cf, core = prop.rect, clear = CUT.ObstacleClear, round = true }, 0)
		local lo, hi = 0, 1
		for i, v in shape.corners do
			local n = shape.normals[i]
			local num = n.X * (v.X - takeOff.X) + n.Z * (v.Z - takeOff.Z)
			local den = (n.X * outward.X + n.Z * outward.Z) * CUT.ApproachRun
			if math.abs(den) < 1e-12 then
				if num <= 0 then
					lo = 1
				end
			elseif den < 0 then
				lo = math.max(lo, num / den)
			else
				hi = math.min(hi, num / den)
			end
		end
		if hi - lo > 1e-9 then
			length = math.min(length, lo * CUT.ApproachRun)
		end
	end
	return math.max(length, CUT.ApproachMin)
end

--[[ The run's one way along the ground from `from` to the take-off point:
     round the keep-outs (keepOuts: the airframe's footprint FootClear round
     it, the radio mast's foot MastRunClear round it, the props on the way
     ObstacleClear round each) by their corners where they are in the way
     (roundAirframe, with squares round the marks by its corners, or without
     them where the way round the keep-outs alone, bent, passes the marks
     better: wayWorth); its last ApproachRun studs square to the door, or
     fewer where a teammate waits by them or a prop comes near (approachRoom);
     and bent to pass each of `spots` (teammates still standing where they
     were) PassBend off where it would pass nearer than PassClear, the
     Boarding camera LensBend off where nearer than LensClear, and, on its way
     to the door at `at`, wherever it would come within RunRoom of a run
     under way (`runners`, runConflict), that run's point then RunBend off
     (RunClear), by the keep-outs' corners too: every bend weighed together,
     so no later one undoes an earlier. Of the ways tried round runs under
     way (RUN_TRIES more), the first clear of them that can still be run in
     the time left from `now` (no quicker than RunSprint at its quickest: the
     stand-in starts from the body itself, never from an older way), else, of
     those that can, the one that comes least near them (else the shortest).
     `footprint` is the airframe's (the controller's footprintOf), `mast` the
     radio mast's (planBoarding's mastFootprint), `props` the props found on
     the way (keepOuts: the controller's planRun). ]]
function CutsceneTimeline.routeRun(
	frame: Frame,
	footprint: { number }?,
	mast: { cf: CFrame, rect: { number } }?,
	from: Vector3,
	takeOff: Vector3,
	spots: { Vector3 },
	runners: { { any } }?,
	at: number?,
	now: number?,
	props: { { cf: CFrame, rect: { number } } }?
): { Vector3 }
	local outward = flat(-CutsceneTimeline.parked(frame).RightVector)
	local approach = takeOff + outward * approachRoom(takeOff, outward, spots, props)
	local goal = Vector3.new(approach.X, from.Y, approach.Z)
	local outs = keepOuts(frame, footprint, mast, from, props, goal)
	-- {point, clear, push} each: typed, since a point and two numbers in one
	-- table is no array strict mode can infer.
	local marks: { { any } } = {}
	for _, spot in spots do
		local mark: { any } = { spot, CUT.PassClear, CUT.PassBend }
		table.insert(marks, mark)
	end
	local lens: { any } = { (CutsceneTimeline.boardingView(frame)), CUT.LensClear, CUT.LensBend }
	table.insert(marks, lens)
	local base = joined(from, roundAirframe(frame, outs, from, goal, marks), goal)
	table.insert(base, takeOff)
	local path = bendRound(outs, base, marks, 1)
	--[[ And the way round the keep-outs alone (no squares round the marks),
	     bent the same: where that passes the marks better (wayWorth), it.
	     Squares round a crowd by the mast can make a maze, longer and nearer
	     them than the bends would pass. ]]
	local plain = joined(from, roundAirframe(frame, outs, from, goal, {}), goal)
	table.insert(plain, takeOff)
	local same = #plain == #base
	for index = 1, #plain do
		same = same and plain[index].X == base[index].X and plain[index].Z == base[index].Z
	end
	if not same then
		local shapes: { Shape } = {}
		for _, keep in outs do
			table.insert(shapes, keepShape(keep, 0))
		end
		local other = bendRound(outs, plain, marks, 1)
		local c0, w0, s0, l0 = wayWorth(path, marks, shapes)
		local c1, w1, s1, l1 = wayWorth(other, marks, shapes)
		if c1 < c0 or (c1 == c0 and (w1 < w0 or (w1 == w0 and (s1 < s0 or (s1 == s0 and l1 < l0))))) then
			base, path = plain, other
		end
	end
	if not (at and runners and #runners > 0) then
		return path
	end
	local room = if now then (at - now) * CUT.RunSprint / RUN_PEAK else math.huge
	local best: { Vector3 }? = nil
	local bestFits, bestGap, bestLength = false, -math.huge, math.huge
	for attempt = 0, RUN_TRIES do
		local spot, gap = runConflict(path, at, runners, now)
		local length = CutsceneTimeline.pathLength(path)
		local fits = length <= room
		if not spot and fits then
			return path
		end
		if
			best == nil
			or (fits and not bestFits)
			or (fits == bestFits and (gap > bestGap or (gap == bestGap and length < bestLength)))
		then
			best, bestFits, bestGap, bestLength = path, fits, gap, length
		end
		if attempt == RUN_TRIES or not spot then
			break
		end
		local around: { any } = { spot, CUT.RunClear, CUT.RunBend }
		table.insert(marks, around)
		-- Round it by the keep-outs' corners too (roundAirframe's marks), not
		-- only by bends: two runs timed to the door together otherwise meet
		-- on the same corner of the mast or the airframe.
		base = joined(from, roundAirframe(frame, outs, from, goal, marks), goal)
		table.insert(base, takeOff)
		path = bendRound(outs, base, marks, 1)
	end
	return best or path
end

--[[ A turning point eased out of the reach of an earlier seat's sitter's
     shins (KneeRoom round them), out by the nearest side. ]]
local function clearOfKnees(stand: Vector3, seats: { CFrame }, own: CFrame): Vector3
	for _, seat in seats do
		if seat ~= own then
			local loc = seat:PointToObjectSpace(stand)
			local loX, hiX = -SHINS[1] - CUT.KneeRoom, SHINS[1] + CUT.KneeRoom
			local loZ, hiZ = SHINS[2] - CUT.KneeRoom, SHINS[3] + CUT.KneeRoom
			if loc.X > loX and loc.X < hiX and loc.Z > loZ and loc.Z < hiZ then
				-- How far out each side is, and the point there.
				local outs: { { gap: number, at: Vector3 } } = {
					{ gap = loc.X - loX, at = Vector3.new(loX, loc.Y, loc.Z) },
					{ gap = hiX - loc.X, at = Vector3.new(hiX, loc.Y, loc.Z) },
					{ gap = loc.Z - loZ, at = Vector3.new(loc.X, loc.Y, loZ) },
					{ gap = hiZ - loc.Z, at = Vector3.new(loc.X, loc.Y, hiZ) },
				}
				local nearest = outs[1]
				for _, out in outs do
					if out.gap < nearest.gap then
						nearest = out
					end
				end
				stand = seat:PointToWorldSpace(nearest.at)
			end
		end
	end
	return stand
end

--[[ Whether any of `rectsA` ({x0, x1, z0, z1} in a's frame) comes within
     `gap` of any of `rectsB` (in b's), seen from above: the separating-axis
     test on the four sides' directions. ]]
local function boxesMeet(
	a: CFrame,
	rectsA: { { number } },
	b: CFrame,
	rectsB: { { number } },
	gap: number
): boolean
	local function corners(cf: CFrame, r: { number }): { Vector3 }
		return {
			cf:PointToWorldSpace(Vector3.new(r[1], 0, r[3])),
			cf:PointToWorldSpace(Vector3.new(r[1], 0, r[4])),
			cf:PointToWorldSpace(Vector3.new(r[2], 0, r[3])),
			cf:PointToWorldSpace(Vector3.new(r[2], 0, r[4])),
		}
	end
	local axes = { flat(a.RightVector), flat(a.LookVector), flat(b.RightVector), flat(b.LookVector) }
	for _, ra in rectsA do
		local pa = corners(a, ra)
		for _, rb in rectsB do
			local pb = corners(b, rb)
			local apart = false
			for _, axis in axes do
				local loA, hiA, loB, hiB = math.huge, -math.huge, math.huge, -math.huge
				for _, p in pa do
					local d = p.X * axis.X + p.Z * axis.Z
					loA, hiA = math.min(loA, d), math.max(hiA, d)
				end
				for _, p in pb do
					local d = p.X * axis.X + p.Z * axis.Z
					loB, hiB = math.min(loB, d), math.max(hiB, d)
				end
				if loA - hiB >= gap or loB - hiA >= gap then
					apart = true
					break
				end
			end
			if not apart then
				return true
			end
		end
	end
	return false
end

--[[ The `k` places inside: the seats past the door's two nearest the landing
     (by where each sitter turns round), then the standing places with room;
     boarded the seats facing along the cabin first, its far end first, then
     those facing across it, front to back, then the standing places. ]]
local function fillPlaces(spec: { [string]: any }, land: Vector3, k: number): { { [string]: any } }
	local seats: { CFrame } = spec.seats
	local candidates: { { number } } = {}
	for index = 3, #seats do
		local front = seats[index] * CFrame.new(0, 0, -CUT.StandOff)
		local x = front.X
		if spec.cabin then
			x = math.min(spec.cabin.X + spec.cabinSize.X / 2 - CUT.TurnRoom, x)
		end
		local dx, dz = x - land.X, front.Z - land.Z
		table.insert(candidates, { math.sqrt(dx * dx + dz * dz), index })
	end
	table.sort(candidates, function(p, q)
		if p[1] ~= q[1] then
			return p[1] < q[1]
		end
		return p[2] < q[2]
	end)
	local alongs: { number }, acrosses: { number } = {}, {}
	for n = 1, math.min(k, #candidates) do
		local index = candidates[n][2]
		local look = seats[index].LookVector
		table.insert(if math.abs(look.Z) > math.abs(look.X) then alongs else acrosses, index)
	end
	table.sort(alongs, function(p, q)
		local a, b = -(seats[p].X - land.X), -(seats[q].X - land.X)
		if a ~= b then
			return a < b
		end
		return p < q
	end)
	table.sort(acrosses, function(p, q)
		if seats[p].Z ~= seats[q].Z then
			return seats[p].Z < seats[q].Z
		end
		return p < q
	end)
	local places: { { [string]: any } } = {}
	for _, list in { alongs, acrosses } do
		for _, index in list do
			table.insert(places, { kind = "seat", cframe = seats[index], number = index })
		end
	end
	for _, extra: CFrame in spec.extras do
		if #places >= k then
			break
		end
		local room = true
		for _, seat in seats do
			if boxesMeet(extra, STANDER, seat, SITTER, ROOM_GAP) then
				room = false
			end
		end
		for _, other in places do
			if other.kind == "stand" and boxesMeet(extra, STANDER, other.cframe, STANDER, ROOM_GAP) then
				room = false
			end
		end
		if room then
			table.insert(places, { kind = "stand", cframe = extra })
		end
	end
	return places
end

--[[ A climb from the ground at the door, timed from 0: the door seats'
     sitters turn round on the ground DoorTurnOut out from the take-off point
     (plan.takeOff, where their run ends), where their arms swing clear of
     the hull, stepping back to it (plan.hopFrom) as the turn ends, and hop
     back up onto their seat; everybody else hops in; from hanging by the
     hands off the door's floor when that is more than HopMaxRise up, the
     arms reaching up through the jump there, the hang and the start of the
     hop on (each stage's `reach`, toward the hull by `toward`, in the plane
     `plane`: see reachAngle; a door sitter, facing out, raises them in front
     of it). Feet positions, in the helicopter's frame. ]]
local function climbStages(
	plan: { [string]: any },
	seat: CFrame?,
	floor: number,
	floorY: number
): { { [string]: any } }
	local take, land = plan.hopFrom, plan.land
	local stages: { { [string]: any } } = {}
	local clock = 0
	local function push(stage: { [string]: any })
		stage.t0 = clock
		clock += stage.seconds
		stage.t1 = clock
		table.insert(stages, stage)
	end
	local ground = Vector3.new(take.X, floor, take.Z)
	local hang = Vector3.new(take.X + CUT.HangIn, floorY - (ROOT_HEIGHT + CUT.HangReach), take.Z)
	if seat then
		local out: Vector3 = plan.takeOff
		push({
			kind = "turn",
			seconds = (CUT.TurnSeconds + CUT.DoorTurnOut / CUT.StepSpeed) * plan.hurry,
			at = Vector3.new(out.X, floor, out.Z),
			to = ground,
			yaw0 = YAW_IN,
			yaw1 = YAW_OUT,
		})
		local start = ground
		local top = seat.Y + SEAT_HEIGHT
		local reach: string? = nil
		if top - (floor + ROOT_HEIGHT) > CUT.HopMaxRise then
			local up = CutsceneTimeline.hopSeconds(hang.Y - floor)
			push({
				kind = "hop",
				seconds = up,
				from = ground,
				to = hang,
				yaw = YAW_OUT,
				reach = "up",
				toward = -1,
				plane = REACH_FRONT,
			})
			push({
				kind = "pause",
				seconds = CUT.HopPause,
				at = hang,
				yaw = YAW_OUT,
				reach = "hold",
				toward = -1,
				plane = REACH_FRONT,
			})
			start, reach = hang, "down"
		end
		local seconds = CutsceneTimeline.hopSeconds(top - (start.Y + ROOT_HEIGHT))
		push({
			kind = "sithop",
			seconds = seconds,
			from = start,
			seat = seat,
			number = plan.place.number,
			reach = reach,
			toward = -1,
			plane = REACH_FRONT,
		})
		return stages
	end
	local from, duck = ground, GROUND_DUCK
	local reach: string? = nil
	if floorY - floor > CUT.HopMaxRise then
		local up = CutsceneTimeline.hopSeconds(hang.Y - floor)
		push({ kind = "hop", seconds = up, from = ground, to = hang, yaw = YAW_IN, reach = "up", toward = 1 })
		push({ kind = "pause", seconds = CUT.HopPause, at = hang, yaw = YAW_IN, reach = "hold", toward = 1 })
		from, duck, reach = hang, HANG_DUCK, "down"
	end
	local seconds = CutsceneTimeline.hopSeconds(land.Y - from.Y)
	push({
		kind = "hop",
		seconds = seconds,
		from = from,
		to = land,
		yaw = YAW_IN,
		duck = duck,
		pose = HOP_POSE,
		reach = reach,
		toward = 1,
	})
	return stages
end

--[[ How a stage of a climb holds the arms, u of the way through it: the way
     along the path they take (degrees: 180 straight up, then leant over
     toward the hull, forward for a body facing in, back for a door sitter
     facing out: `toward`, 1 or -1), and the plane they swing up in (degrees
     round from out at the sides toward the front: `plane`), or nil where
     they hang down. Through a jump to hang (stage.reach "up") they swing up
     at the sides, clear of the skid and the hull's edge in front (a door
     sitter, facing out, swings them up in front of it, REACH_FRONT, where
     they cannot reach the other door seat), and lean ReachTilt in as the
     body arrives, the hands reaching for the floor's edge; they hold that
     through the hang ("hold"), and come back down the way they went up
     through the start of the hop on from there ("down"), before it moves
     in. ]]
function CutsceneTimeline.reachAngle(stage: { [string]: any }, u: number): (number?, number, number)
	local reach: string? = stage.reach
	local path: number
	if reach == "up" then
		path = 180 * smooth(u / REACH_UP) + CUT.ReachTilt * smooth((u - REACH_UP) / (1 - REACH_UP))
	elseif reach == "hold" then
		path = 180 + CUT.ReachTilt
	elseif reach == "down" and u < REACH_DOWN then
		path = (180 + CUT.ReachTilt) * (1 - smooth(u / REACH_DOWN))
	else
		return nil, 1, 0
	end
	return path, stage.toward or 1, stage.plane or 0
end

--[[ How long into a climb its feet first stand `rise` over where they left
     the ground (its whole time, if never). ]]
local function riseTime(stages: { { [string]: any } }, rise: number): number
	local first = stages[1]
	local base: number = (first.from or first.at).Y
	for _, stage in stages do
		if stage.kind == "hop" or stage.kind == "sithop" then
			local from: Vector3 = stage.from
			local top: number = if stage.kind == "hop"
				then stage.to.Y
				else stage.seat.Y + SEAT_HEIGHT - ROOT_HEIGHT
			if top - base >= rise then
				local lo, hi = 0, 1
				for _ = 1, 20 do
					local mid = (lo + hi) / 2
					if from.Y + (top - from.Y) * smooth(mid / UP_LEADS) - base >= rise then
						hi = mid
					else
						lo = mid
					end
				end
				return stage.t0 + (stage.t1 - stage.t0) * hi
			end
		end
	end
	return stages[#stages].t1
end

-- climbRoot, below: clearTime weighs a climb by where it takes the root.
local climbRoot: (stage: { [string]: any }, u: number, height: number, seatHeight: number) -> (CFrame, string)

--[[ When a climb has left its take-off point clear for the next one in by
     its way: CLIMB_CLEAR through a single hop, or as the second of two
     starts, and not before its root stays CLEAR_ROOM from where it stood
     there (sampled CLEAR_SAMPLES times a stage). ]]
local function clearTime(stages: { { [string]: any } }): number
	local hops: { { [string]: any } } = {}
	for _, stage in stages do
		if stage.kind == "hop" or stage.kind == "sithop" then
			table.insert(hops, stage)
		end
	end
	local base = if #hops > 1 then hops[#hops].t0 else hops[1].t0 + (hops[1].t1 - hops[1].t0) * CLIMB_CLEAR
	local first = stages[1]
	local start: Vector3 = (first.from or first.at) + Vector3.new(0, ROOT_HEIGHT, 0)
	local last = first.t0
	for _, stage in stages do
		for k = 0, CLEAR_SAMPLES do
			local u = k / CLEAR_SAMPLES
			local root = climbRoot(stage, u, ROOT_HEIGHT, SEAT_HEIGHT)
			if (root.Position - start).Magnitude < CLEAR_ROOM then
				last = stage.t0 + (stage.t1 - stage.t0) * u
			end
		end
	end
	return math.max(base, last)
end

--[[ When a climb is out of the door's way for the next one there: the last
     moment its root is nearer than `room`, flat across, to where it leaves
     the ground (sampled CLEAR_SAMPLES times a stage); 0 if never. ]]
local function outTime(stages: { { [string]: any } }, room: number): number
	local base: Vector3? = nil
	for _, stage in stages do
		if base == nil and (stage.kind == "hop" or stage.kind == "sithop") then
			base = stage.from
		end
	end
	local from = base :: Vector3
	local last = 0
	for _, stage in stages do
		for k = 0, CLEAR_SAMPLES do
			local u = k / CLEAR_SAMPLES
			local root = climbRoot(stage, u, ROOT_HEIGHT, SEAT_HEIGHT)
			local dx, dz = root.X - from.X, root.Z - from.Z
			if math.sqrt(dx * dx + dz * dz) < room then
				last = stage.t0 + (stage.t1 - stage.t0) * u
			end
		end
	end
	return last
end

--[[ Where each of `spec.count` boarders goes and the way there, timed from 0
     (boardTimes sets the times), its walks, turns and sits taking `hurry`
     of their usual time. See boardingPlan. ]]
local function boardLayout(spec: { [string]: any }, hurry: number): { { [string]: any } }
	local doorRest: Vector3, seats: { CFrame } = spec.doorRest, spec.seats
	local floor: number, count: number = spec.floor, spec.count
	local floorY = doorRest.Y + 0.1
	local landX = doorRest.X + CUT.HopLandIn
	local doorCount = math.min(count, 2, #seats)
	local insideCount = count - doorCount
	local places = fillPlaces(spec, Vector3.new(landX, floorY, doorRest.Z), insideCount)
	local stepSpeed = CUT.StepSpeed / hurry
	local plans: { { [string]: any } } = {}
	for index = 1, count do
		local seat: CFrame? = nil
		local lane = doorRest.Z + (if index % 2 == 1 then -CUT.DoorLane else CUT.DoorLane)
		local place: { [string]: any }? = nil
		if index > insideCount then
			local number = math.min(2, #seats)
			if doorCount == 2 then
				local first = if insideCount % 2 == 0 then 0 else 1
				if spec.doorFirst ~= nil then
					-- boardOrder's: the door seat on the side its sitter stands.
					first = spec.doorFirst - 1
				end
				number = (first + index - insideCount - 1) % 2 + 1
			end
			seat = seats[number]
			place = { kind = "door", cframe = seats[number], number = number }
			lane = seats[number].Z
		else
			place = places[index]
		end
		local plan: { [string]: any } =
			{ index = index, nominal = CutsceneTimeline.boardAt(index, count), place = place, hurry = hurry }
		if place and place.kind ~= "door" then
			local target: CFrame = place.cframe
			local spot = if place.kind == "seat"
				then (target * CFrame.new(0, 0, -CUT.StandOff)).Position
				else target.Position
			local stand = Vector3.new(spot.X, floorY, spot.Z)
			local look = target.LookVector
			local route: { Vector3 }
			if place.kind == "seat" then
				if spec.cabin then
					local cabin: CFrame, size: Vector3 = spec.cabin, spec.cabinSize
					local x = math.min(cabin.X + size.X / 2 - CUT.TurnRoom, stand.X)
					x = math.max(cabin.X - size.X / 2 + CUT.SideRoom, x)
					stand = Vector3.new(x, floorY, math.max(cabin.Z - size.Z / 2 + CUT.FrontRoom, stand.Z))
				end
				local earlier: { CFrame } = {}
				for _, q in plans do
					if q.place and q.place.kind == "seat" then
						table.insert(earlier, q.place.cframe)
					end
				end
				stand = clearOfKnees(stand, earlier, target)
				stand = Vector3.new(stand.X, floorY, stand.Z)
				lane = doorRest.Z + (if stand.Z < doorRest.Z then -CUT.DoorLaneIn else CUT.DoorLaneIn)
				route = { Vector3.new(landX, floorY, lane) }
				if math.abs(look.Z) > math.abs(look.X) then
					-- Down the cabin first, then off to the seat.
					table.insert(route, Vector3.new(stand.X, floorY, lane))
				end
				table.insert(route, stand)
			else
				-- A standing place: walked straight in along its own way in,
				-- facing the way it stands, so there is no turn.
				lane = stand.Z
				route = { Vector3.new(landX, floorY, lane), stand }
			end
			plan.route = route
			plan.stand = stand
			plan.settleYaw = yawOf(Vector3.new(look.X, 0, look.Z))
			plan.walk = math.max(CutsceneTimeline.pathLength(route) / stepSpeed, 0.15)
			plan.turn = if place.kind == "seat" then CUT.TurnSeconds * hurry else 0
			plan.sit = if place.kind == "seat" then CUT.SitSeconds * hurry else 0
		end
		-- The way in outside: DoorLane either side of the door's middle, or a
		-- door seat's own line; inside, where the hop lands, DoorLaneIn.
		local outLane = lane
		if seat == nil then
			outLane = doorRest.Z + (if lane > doorRest.Z then CUT.DoorLane else -CUT.DoorLane)
		end
		plan.lane = outLane
		plan.hopFrom = Vector3.new(doorRest.X - CUT.HopTakeOff, floor, outLane)
		-- Where the run ends: a door sitter's further out, where it turns round.
		local out = if seat then CUT.DoorTurnOut else 0
		plan.takeOff = Vector3.new(doorRest.X - CUT.HopTakeOff - out, floor, outLane)
		plan.land = Vector3.new(landX, floorY, lane)
		plan.climb = climbStages(plan, seat, floor, floorY)
		plan.climbTime = plan.climb[#plan.climb].t1
		plan.clear = clearTime(plan.climb)
		-- When the climb takes it in past the hull at the door, and when it has
		-- risen LEAVE_RISE off the ground there.
		local last = plan.climb[#plan.climb]
		plan.enter = last.t0 + (last.t1 - last.t0) * ENTER_AT
		plan.leave = riseTime(plan.climb, LEAVE_RISE)
		table.insert(plans, plan)
	end
	return plans
end

--[[ When each of the laid-out boarders reaches the door, and from that the
     rest of their times, relative to each one's own (boardingPlan sets the
     climbs' stages by them); at a door high enough to hang from with a
     `room`, each climb once every earlier one is that far in (outTime), the
     door sitters as at a door one hop up. See boardingPlan. ]]
local function boardTimes(plans: { { [string]: any } }, room: number?): { { [string]: any } }
	local inside: { { [string]: any } } = {}
	local seated: { [{ [string]: any }]: boolean } = {}
	for _, p in plans do
		if p.place and p.place.kind ~= "door" then
			table.insert(inside, p)
			if p.place.kind == "seat" then
				seated[p] = true
			end
		end
	end
	-- A high door: everybody there earlier by what its longer climb takes, and
	-- by what the queue in each way in grows by.
	local lead = 0
	if #inside > 0 then
		local longest, widest = 0, 0
		for _, p in plans do
			if p.place == nil or p.place.kind ~= "door" then
				longest = math.max(longest, p.climbTime)
				widest = math.max(widest, p.clear)
			end
		end
		lead = math.max(0, longest - CUT.HopSeconds)
			+ math.max(0, widest - CUT.HopSeconds * CLIMB_CLEAR) * (math.ceil(#inside / 2) - 1)
	end
	local first = SHOT.Boarding.from + 0.1
	local shift = 0
	-- A door one hop up (nobody hangs from it): the door sitters keep clear of
	-- everybody at the door, not only of whoever climbs beside them.
	local oneHop = true
	for _, p in plans do
		for _, stage in p.climb do
			if stage.kind == "pause" then
				oneHop = false
			end
		end
	end
	-- A door high enough to hang from, with a room: one at the door at a time,
	-- each out of the door's way once that far in (outTime).
	local outs: { [number]: number }? = nil
	if room and not oneHop then
		local found: { [number]: number } = {}
		for _, p in plans do
			found[p.index] = outTime(p.climb, room)
		end
		outs = found
	end
	for attempt = 1, 2 do
		for _, p in plans do
			local t = math.max(p.nominal - lead - shift, first)
			local mine = table.find(inside, p)
			if mine then
				for m = 1, mine - 1 do
					local q = inside[m]
					if math.abs(q.lane - p.lane) < 0.5 then
						t = math.max(t, q.at + q.clear + BOARD_GAP)
					end
					if math.abs(t - q.at) < CUT.HopStagger then
						t = q.at + CUT.HopStagger
					end
					-- In through the door once q has walked ENTER_CLEAR on (or all
					-- the way, if less), and in only once q is sat if it turns
					-- within ENTRY_REACH of where p lands.
					local walked = math.max(CutsceneTimeline.pathLength(q.route), 1e-6)
					t = math.max(t, q.climbEnd + q.walk * math.min(1, ENTER_CLEAR / walked) - p.enter)
					if seated[q] then
						if
							Vector3.new(p.land.X - q.stand.X, 0, p.land.Z - q.stand.Z).Magnitude < ENTRY_REACH
						then
							t = math.max(t, q.sitEnd - p.enter)
						end
						local gap, f = nearestAlong(p.route, q.stand)
						if gap < PASS_NEAR then
							-- Walking past where q turns: once q is sat.
							t = math.max(t, q.sitEnd - p.climbTime - p.walk * f)
						end
					end
					if seated[p] then
						local gap, f = nearestAlong(q.route, p.stand)
						if gap < PASS_NEAR then
							-- Turning where q walks past: once q has passed.
							t = math.max(t, q.climbEnd + q.walk * f + PASS_GAP - p.climbTime - p.walk)
						end
					end
					if outs then
						-- One at a high door at a time: once q is out of its way.
						t = math.max(t, q.at + outs[q.index])
					end
				end
			elseif p.place and p.place.kind == "door" then
				local seatAt = p.place.cframe.Position
				for _, q in plans do
					-- Once the other door sitter is up off the ground: their arms
					-- would cross, turning side by side.
					if
						(oneHop or outs ~= nil)
						and q.index < p.index
						and q.place
						and q.place.kind == "door"
					then
						t = math.max(t, q.at + q.leave + DOOR_CLEAR)
					end
				end
				for _, q in inside do
					-- At the door once q is up off the ground there (at a door one
					-- hop up, whichever way in q takes: a turn there reaches
					-- across both), sat once q has walked in off the door, and
					-- once q is sat if it turns within reach.
					if math.abs(q.lane - p.lane) < DOOR_NEAR then
						t = math.max(t, q.at + q.leave + DOOR_LEAD)
					end
					if oneHop then
						t = math.max(t, q.at + q.leave + DOOR_CLEAR)
					elseif outs then
						t = math.max(t, q.at + outs[q.index])
					end
					t = math.max(t, q.climbEnd + q.walk + DOOR_SIT_GAP - p.climbTime)
					if Vector3.new(q.stand.X - seatAt.X, 0, q.stand.Z - seatAt.Z).Magnitude < DOOR_REACH then
						t = math.max(t, q.sitEnd - p.climbTime)
					end
				end
			end
			p.at = t
			p.climbEnd = t + p.climbTime
			p.sitEnd = p.climbEnd
			if p.route then
				p.walkEnd = p.climbEnd + p.walk
				p.turnEnd = p.walkEnd + p.turn
				p.sitEnd = p.turnEnd + p.sit
			end
		end
		local late, early = -math.huge, math.huge
		for _, p in plans do
			late = math.max(late, p.sitEnd - (SHOT.DustOff.from - CUT.SitMargin))
			early = math.min(early, p.at - first)
		end
		if attempt == 2 or late <= 0 or early <= 1e-9 then
			break
		end
		-- Everybody earlier, as far as the helicopter having landed allows.
		shift = math.min(late, early)
	end
	return plans
end

--[[
	Where each of `spec.count` boarders goes, the way there and when, in the
	helicopter's frame. spec: doorRest (the Door marker's middle), seats (the
	seats' tops, 1 and 2 in the door), extras (standing places on the cabin's
	floor, facing the way to stand), cabin and cabinSize (the Cabin marker,
	or nil), floor (the ground at the door's height in that frame).

	Boarding order: everybody inside first (fillPlaces), the door's two seats
	last. Each takes the way in on their place's side of the door's middle
	(DoorLane outside, DoorLaneIn where the hop lands; the door seats', in
	line with the seat), and reaches the door at boardAt, earlier at a high
	door by what the longer climb and the queue it makes take, or a little
	later where the cabin is not yet clear for them: after the last one in by
	the same way has left the take-off point clear (CLIMB_CLEAR, BOARD_GAP),
	HopStagger from anybody else's hop in, in past the hull only once the one
	before has walked on (ENTER_CLEAR, ENTRY_REACH), and not walking past
	where another turns before it has sat, nor turning where another walks
	past before it has passed (PASS_NEAR, PASS_GAP). The door sitters come
	once whoever climbs beside them is up off the ground (LEAVE_RISE,
	DOOR_LEAD), once the other door sitter is (DOOR_CLEAR; at a high door,
	only one at a time, below), at a door one hop up once everybody climbing
	is too, and are sat once the last one in has walked off the door
	(DOOR_SIT_GAP, DOOR_REACH). At a door high enough to hang from, where
	each climber hangs over the ground the next one would stand on, one at
	the door at a time: each climb, a door sitter's turn on the ground
	included, waits until every earlier climber is out of the door's way
	(outTime: the first of HANG_ROOMS that leaves everybody sat in time),
	else (most teams of six or more) not: the climbs overlap there, each
	door sitter waiting only for whoever climbs beside it.
	Where the last would still not be sat SitMargin before the dust-off,
	everybody comes earlier, as early as the helicopter having landed
	allows; then everybody is quicker on their feet inside, walks, turns and
	sits, down to HURRY_MIN of their usual time. A boarder with no place left
	(none fits) climbs in and fades, the last resort.
]]
function CutsceneTimeline.boardingPlan(spec: { [string]: any }): { { [string]: any } }
	local hurries: { number } = { 1 }
	for _ = 1, HURRY_STEPS do
		table.insert(hurries, math.max(HURRY_MIN, hurries[#hurries] - (1 - HURRY_MIN) / HURRY_STEPS))
	end
	local last = #hurries
	-- Laid out once a hurry: boardTimes sets only the times.
	local layouts: { [number]: { { [string]: any } } } = { [1] = boardLayout(spec, hurries[1]) }
	local function times(k: number, room: number?): ({ { [string]: any } }, boolean)
		local layout = layouts[k]
		if not layout then
			layout = boardLayout(spec, hurries[k])
			layouts[k] = layout
		end
		local timed = boardTimes(layout, room)
		local finish = 0
		for _, p in timed do
			finish = math.max(finish, p.sitEnd)
		end
		return timed, finish <= SHOT.DustOff.from - CUT.SitMargin
	end
	local hang = false
	for _, p in layouts[1] do
		for _, stage in p.climb do
			if stage.kind == "pause" then
				hang = true
			end
		end
	end
	local plans: { { [string]: any } } = layouts[1]
	-- Each room (the last, past the end of HANG_ROOMS, none: not one at a
	-- time), at the least hurry in time.
	for n = if hang then 1 else #HANG_ROOMS + 1, #HANG_ROOMS + 1 do
		local room: number? = HANG_ROOMS[n]
		local timed, fits = times(1, room)
		plans = timed
		local search = not fits
		if search and room ~= nil then
			-- A room not in time even at the quickest is passed over.
			local _, quickest = times(last, room)
			search = quickest
		end
		if search then
			for k = 2, last do
				timed, fits = times(k, room)
				plans = timed
				if fits then
					break
				end
			end
		end
		if fits or room == nil then
			break
		end
	end
	for _, p in plans do
		for _, stage in p.climb do
			stage.t0 += p.at
			stage.t1 += p.at
		end
	end
	return plans
end

--[[ Who boards at which place, you last (the last of `spots`, where each of
     the team stands): the places inside on the door's forward side go to
     those standing furthest forward (in the helicopter's frame, cf), those
     aft to those furthest aft, nearest the door first on each side, and
     whoever is left sits in the door beside you, on the side of you they
     stand; so the runs to the door cross as little as they can. Sets
     spec.doorFirst (which of the door's two seats is taken first) and
     returns, for each place in turn, the index in `spots` of who takes it. ]]
function CutsceneTimeline.boardOrder(spec: { [string]: any }, cf: CFrame, spots: { Vector3 }): { number }
	local count = #spots
	local order: { number } = {}
	if count < 2 then
		for k = 1, count do
			order[k] = k
		end
		return order
	end
	local door: Vector3 = spec.doorRest
	local here: { Vector3 } = {}
	for k, spot in spots do
		here[k] = cf:PointToObjectSpace(spot)
	end
	local doorCount = math.min(count, 2, #spec.seats)
	local inside = count - doorCount
	local layout = table.clone(spec)
	layout.doorFirst = nil
	local laid = boardLayout(layout, 1)
	-- The places inside the others take: with no seat in the door (a
	-- helicopter with none marked and no Cabin), the last of them is yours.
	local front: { number }, aft: { number } = {}, {}
	for i = 1, math.min(inside, count - 1) do
		table.insert(if laid[i].lane < door.Z then front else aft, i)
	end
	local byZ: { number } = {}
	for k = 1, count - 1 do
		table.insert(byZ, k)
	end
	table.sort(byZ, function(p, q)
		if here[p].Z ~= here[q].Z then
			return here[p].Z < here[q].Z
		end
		return p < q
	end)
	local pools: { { number } } = { {}, {} }
	for n = 1, #front do
		table.insert(pools[1], byZ[n])
	end
	for n = #byZ - #aft + 1, #byZ do
		table.insert(pools[2], byZ[n])
	end
	local function doorGap(k: number): number
		return math.sqrt((here[k].X - door.X) ^ 2 + (here[k].Z - door.Z) ^ 2)
	end
	local used: { [number]: boolean } = {}
	for g, group in { front, aft } do
		local ranked = table.clone(pools[g])
		table.sort(ranked, function(p, q)
			local dp, dq = doorGap(p), doorGap(q)
			if dp ~= dq then
				return dp < dq
			end
			return p < q
		end)
		for n, i in group do
			local k = ranked[n]
			if k then
				order[i] = k
				used[k] = true
			end
		end
	end
	local left: { number } = {}
	for k = 1, count - 1 do
		if not used[k] then
			table.insert(left, k)
		end
	end
	for i = 1, count - 1 do
		if order[i] == nil then
			order[i] = table.remove(left, 1) :: number
		end
	end
	if doorCount == 2 then
		spec.doorFirst = if here[order[count - 1]].Z <= here[count].Z then 1 else 2
	end
	order[count] = count
	return order
end

--[[ Who of a team boards: `others` (everybody else, in order) and you
     (`mine`, or nil), you last, no more than `cap` of them; those the cap
     leaves out are always others, never you. Returns who boards and who is
     left out. ]]
function CutsceneTimeline.boardingTeam(others: { any }, mine: any?, cap: number): ({ any }, { any })
	local room = math.max(cap - (if mine ~= nil then 1 else 0), 0)
	local team, left = {}, {}
	for k, entry in others do
		table.insert(if k <= room then team else left, entry)
	end
	if mine ~= nil then
		table.insert(team, mine)
	end
	return team, left
end

--[[ A sitter's root on seat number `seatNumber` (the seat's top, `seat`),
     `seatHeight` over it, and a few hundredths of a stud higher, and on
     the even seats further back, by number: two sitters side by side with
     the same rig and the same sit then never share a face, which would
     flicker between the two (z-fighting). Seats 1 to 6 sit 0, 0.03 and
     0.06 up in turn, and the even ones 0.02 back into the seat, so every
     pair side by side (1 and 2, 3 and 4, 5 and 6) and 4 and 6, at right
     angles, differ both ways, and nothing in front of a sitter comes
     nearer. Only where a sitter ends up moves (the sit back and the hop
     back up onto a seat land there): never a stand point, a way or a
     time. ]]
local function seatedRoot(seat: CFrame, seatNumber: number, seatHeight: number): CFrame
	local n = seatNumber - 1
	return seat * CFrame.new(0, seatHeight + 0.03 * (n % 3), 0.02 * (n % 2))
end

--[[ The root (in the helicopter's frame) and the pose u of the way through
     one stage of a climb, for a body `height` over its feet standing and
     `seatHeight` over a seat sitting: "jump" for a hop (no clip: the arms
     down), "reach" while the arms are up (reachAngle), then "walk" or
     "sit" as it lands. ]]
function climbRoot(stage: { [string]: any }, u: number, height: number, seatHeight: number): (CFrame, string)
	local reaching = CutsceneTimeline.reachAngle(stage, u) ~= nil
	if stage.kind == "hop" then
		local duck = stage.duck
		local up, inward, arc, lean =
			CutsceneTimeline.hop(u, if duck then duck[1] else 1, if duck then duck[2] else 1)
		local from, to = stage.from, stage.to
		-- Across onto the way in inside as it rises, before it moves in.
		local feet = Vector3.new(
			from.X + (to.X - from.X) * inward,
			from.Y + (to.Y - from.Y) * up + arc,
			from.Z + (to.Z - from.Z) * smooth(u / ACROSS_LEADS)
		)
		local pose = if reaching then "reach" elseif stage.pose and u >= stage.pose then "walk" else "jump"
		return CutsceneTimeline.leanRoot(feet, stage.yaw, if duck then CUT.HopDuck * lean else 0, height),
			pose
	elseif stage.kind == "pause" then
		return CFrame.new(stage.at + UP * height) * CFrame.Angles(0, stage.yaw, 0), "reach"
	elseif stage.kind == "turn" then
		-- Round where the arms clear the hull, stepping back as it ends.
		local spot = stage.at:Lerp(stage.to, smooth((u - TURN_STEP) / (1 - TURN_STEP)))
		local yaw = turnYaw(stage.yaw0, stage.yaw1, smooth(u))
		return CFrame.new(spot + UP * height) * CFrame.Angles(0, yaw, 0), "walk"
	end
	-- Back up onto a seat.
	local seated = seatedRoot(stage.seat, stage.number, seatHeight)
	local start = stage.from + UP * height
	local up, inward = CutsceneTimeline.hop(u, 1, 1)
	local position = Vector3.new(
		start.X + (seated.X - start.X) * inward,
		start.Y + (seated.Y - start.Y) * up + SIT_ARC * math.sin(math.pi * inward),
		start.Z + (seated.Z - start.Z) * inward
	)
	return seated.Rotation + position, if reaching then "reach" elseif u < SIT_POSE then "jump" else "sit"
end

--[[ A boarder from reaching the door on (boardingPlan's `plan`): the root in
     the helicopter's frame, the pose ("jump" (a hop, the arms down),
     "reach" (the arms up: reachAt), "walk", "turn" (a step round, the walk
     slowed), "stand" or "sit"), and how faded (1 gone), for a body `height`
     over its feet standing and `seatHeight` over a seat sitting. ]]
function CutsceneTimeline.boarderRoot(
	plan: { [string]: any },
	t: number,
	height: number,
	seatHeight: number
): (CFrame, string, number)
	for _, stage in plan.climb do
		if t < stage.t1 then
			local u = if stage.t1 > stage.t0 then clamp01((t - stage.t0) / (stage.t1 - stage.t0)) else 1
			local root, pose = climbRoot(stage, u, height, seatHeight)
			return root, pose, 0
		end
	end
	local place = plan.place
	if place == nil then
		-- Nowhere to go: on in and out of sight, the last resort.
		local fade = clamp01((t - plan.climbEnd) / CUT.SitSeconds)
		return CFrame.new(plan.land + UP * height) * CFrame.Angles(0, YAW_IN, 0), "walk", fade
	end
	if place.kind == "door" then
		return seatedRoot(place.cframe, place.number, seatHeight), "sit", 0
	end
	local route = plan.route
	if t < plan.walkEnd then
		local u = clamp01((t - plan.climbEnd) / (plan.walkEnd - plan.climbEnd))
		local spot = CutsceneTimeline.alongPath(route, u)
		local yaw = CutsceneTimeline.walkYaw(route, u, YAW_IN)
		return CFrame.new(spot + UP * height) * CFrame.Angles(0, yaw, 0), "walk", 0
	end
	local stand = plan.stand + UP * height
	if t < plan.turnEnd then
		local u = smooth((t - plan.walkEnd) / plan.turn)
		local yaw = turnYaw(CutsceneTimeline.walkYaw(route, 1, YAW_IN), plan.settleYaw, u)
		return CFrame.new(stand) * CFrame.Angles(0, yaw, 0), "turn", 0
	end
	if place.kind == "stand" then
		-- Where the turn ended: the place, or the nearest point to it clear of
		-- an earlier sitter's shins (clearOfKnees).
		return CFrame.new(stand) * CFrame.Angles(0, plan.settleYaw, 0), "stand", 0
	end
	local seated = seatedRoot(place.cframe, place.number, seatHeight)
	if t < plan.sitEnd then
		local u = clamp01((t - plan.turnEnd) / plan.sit)
		return seated.Rotation + CutsceneTimeline.sitBack(stand, seated.Position, plan.settleYaw, u), "sit", 0
	end
	return seated, "sit", 0
end

--[[ A boarder's arms at `t` (boardingPlan's `plan`): how far along the way
     up they are, toward which side and in which plane, as reachAngle has
     them; 0 (down) outside a high door's climb. ]]
function CutsceneTimeline.reachAt(plan: { [string]: any }, t: number): (number, number, number)
	for _, stage in plan.climb do
		if t < stage.t1 then
			local u = if stage.t1 > stage.t0 then clamp01((t - stage.t0) / (stage.t1 - stage.t0)) else 1
			local path, toward, plane = CutsceneTimeline.reachAngle(stage, u)
			return path or 0, toward, plane
		end
	end
	return 0, 1, 0
end

-- ── the gun held up on the run ──────────────────────────────────────────────
--[[ The held gun seen from above, for when it goes (the controller's stow:
     gunMeets): its line `line[1]` out to the right of the root, from
     `line[2]` behind it to `line[3]` ahead, `line[4]` either side (the
     previz figure's gun box: the biggest gun); and anybody else's body from
     above: standing or running, the box round it in its own frame
     (`stander`, {x0, x1, z0, z1}, forward is -Z; with its gun up, its arm
     out ahead is within the gun's line either side of it); at the door on,
     how far out from its root it reaches, by pose (`body`, else `bodyElse`:
     a hop's lean, a sitter's shins and the raised arms included). ]]
local GUN = table.freeze({
	line = { 1.45, 0.55, 6.55, 0.25 },
	stander = { -1.925, 1.925, -0.5, 0.5 },
	body = table.freeze({ reach = 3.95, sit = 2.5 }) :: { [string]: number },
	bodyElse = 2.2,
})

-- How near, flat across, `p` comes to the segment a-b.
local function segmentGap(p: Vector3, a: Vector3, b: Vector3): number
	local dx, dz = b.X - a.X, b.Z - a.Z
	local size2 = dx * dx + dz * dz
	local f = if size2 < 1e-12 then 0 else math.clamp(((p.X - a.X) * dx + (p.Z - a.Z) * dz) / size2, 0, 1)
	local ex, ez = p.X - a.X - dx * f, p.Z - a.Z - dz * f
	return math.sqrt(ex * ex + ez * ez)
end

-- Whether the segment a-b comes within `pad` of `box` ({x0, x1, z0, z1} in
-- cf's own frame, cf turned about the vertical only), flat across: the box
-- `pad` bigger every way.
local function segmentInBox(a: Vector3, b: Vector3, cf: CFrame, box: { number }, pad: number): boolean
	local ra, rb = cf:PointToObjectSpace(a), cf:PointToObjectSpace(b)
	local lo, hi = 0, 1
	for axis = 1, 2 do
		local p0 = if axis == 1 then ra.X else ra.Z
		local d = (if axis == 1 then rb.X else rb.Z) - p0
		local low, high = box[2 * axis - 1] - pad, box[2 * axis] + pad
		if math.abs(d) < 1e-12 then
			if p0 < low or p0 > high then
				return false
			end
		else
			local t0, t1 = (low - p0) / d, (high - p0) / d
			if t0 > t1 then
				t0, t1 = t1, t0
			end
			lo, hi = math.max(lo, t0), math.min(hi, t1)
			if lo > hi then
				return false
			end
		end
	end
	return true
end

-- Whether the segments a-b and c-d cross, flat across.
local function crosses(a: Vector3, b: Vector3, c: Vector3, d: Vector3): boolean
	local function side(p: Vector3, q: Vector3, r: Vector3): number
		return (q.X - p.X) * (r.Z - p.Z) - (q.Z - p.Z) * (r.X - p.X)
	end
	return side(a, b, c) * side(a, b, d) < 0 and side(c, d, a) * side(c, d, b) < 0
end

--[[ The held gun's line from above for a body at `cf` (turned about the
     vertical only): its two ends. ]]
function CutsceneTimeline.gunLine(cf: CFrame): (Vector3, Vector3)
	local line = GUN.line
	local middle = cf.Position + cf.RightVector * line[1]
	return middle - cf.LookVector * line[2], middle + cf.LookVector * line[3]
end

--[[ Whether a held gun whose line is a-b (gunLine) meets any of `bodies`
     ({cf, pose, holds} each, the root turned about the vertical only):
     standing or running ("stand", "run"), its box, else how far its pose
     reaches; and where it `holds` its gun up, that gun (its arm out ahead
     within the gun's line either side of it); or the airframe's footprint
     (`foot`, {x0, x1, z0, z1} in `cf`, the parked frame), wherever it is
     open; or any of `props` ({cf, rect} each, a prop's box seen from above
     as routeRun keeps out of it: the runs pass ObstacleClear off one, and
     the gun reaches further out to the side than that). ]]
function CutsceneTimeline.gunMeets(
	a: Vector3,
	b: Vector3,
	bodies: { { cf: CFrame, pose: string, holds: boolean } },
	foot: { number }?,
	cf: CFrame?,
	props: { { cf: CFrame, rect: { number } } }?
): boolean
	local pad = GUN.line[4]
	if foot and cf and segmentInBox(a, b, cf, foot, pad) then
		return true
	end
	for _, prop in props or {} do
		if segmentInBox(a, b, prop.cf, prop.rect, pad) then
			return true
		end
	end
	for _, body in bodies do
		local cf, pose = body.cf, body.pose
		if pose == "stand" or pose == "run" then
			if segmentInBox(a, b, cf, GUN.stander, pad) then
				return true
			end
		elseif segmentGap(cf.Position, a, b) < pad + (GUN.body[pose] or GUN.bodyElse) then
			return true
		end
		if body.holds then
			local c, d = CutsceneTimeline.gunLine(cf)
			local gap =
				math.min(segmentGap(c, a, b), segmentGap(d, a, b), segmentGap(a, c, d), segmentGap(b, c, d))
			if gap < 2 * pad or crosses(a, b, c, d) then
				return true
			end
		end
	end
	return false
end

return CutsceneTimeline
