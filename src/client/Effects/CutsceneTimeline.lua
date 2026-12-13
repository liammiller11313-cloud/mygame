--!strict
--[[
	CutsceneTimeline — where the helicopter is, and where the camera looks, at
	any moment of the escape cutscene.

	Pure: Vector3 and CFrame arithmetic on a Frame and a time, and nothing
	else. No instance is read and nothing is written, so CutsceneController
	can sample it every frame and scripts/cutscene_previz.py can port it and
	check every shot without Roblox.

	── THE FRAME ───────────────────────────────────────────────────────────────
	Everything is placed relative to the landing zone and the radio mast, so
	the same thirty seconds play on any map from any direction:

	  lz          the point on the ground the helicopter sets down on
	  facing      the nose's direction once it has landed (horizontal, unit).
	              The open door is on the LEFT, so `facing` is chosen to put
	              the door toward the people boarding
	  inbound     where it comes from: the approach starts out along +inbound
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

	── THE SHOTS (CampaignConfig.Cutscene.Shots) ───────────────────────────────
	  Dip        0.0–0.6   held black, then up on the foot of the mast
	  Beacon     0.6–4.4   the camera climbs the mast to its blazing red lights
	  Sighting   4.4–7.6   over the top light it finds the helicopter out over
	                       the map, banking round toward the signal
	  Inbound    7.6–11.6  it comes in low over the rooftops, banking, and flares
	  Spotted    11.6–15.2 it hovers, turns to the team, the searchlight finds them
	  Touchdown  15.2–19.0 it sets down and turns its door to them
	  Boarding   19.0–23.4 the team climbs in
	  DustOff    23.4–28.4 it lifts, noses over and goes, faster and faster
	  Fade       28.4–30.0 black

	Every cut keeps the helicopter facing the same way on screen: from
	Inbound on, each camera stands on the side of it the team is on, so the
	shots never cross the line between them. scripts/cutscene_previz.py checks
	that at every cut, and that no cut is a small shift of the same picture.

	The helicopter's pivot is on the ground under its rotor with the nose down
	-Z, so every CFrame here is a position and a nose direction, then pitch
	(positive = nose up) and roll (positive = right side up) about the body.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CampaignConfig = require(Shared.Config.CampaignConfig)

local CUT = CampaignConfig.Cutscene
local UP = Vector3.yAxis

export type Frame = {
	lz: Vector3,
	facing: Vector3,
	inbound: Vector3,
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
	return frame.lz + frame.inbound * CUT.ApproachDistance + UP * CUT.ApproachHeight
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

--[[ Where the dust-off run is at time t, extrapolating past its end so the
     helicopter keeps going into the fade. ]]
local function dustOffRun(frame: Frame, t: number): Vector3
	local shot = SHOT.DustOff
	local accelFrom = shot.from + CUT.LiftSeconds
	local u = (t - accelFrom) / (shot.to - accelFrom)
	local e = if u <= 0 then 0 else u * u * u
	local goal = frame.lz + frame.outbound * CUT.FlyOutDistance + UP * CUT.FlyOutClimb
	return liftPoint(frame):Lerp(goal, e)
end

--[[ Before the approach: cruising across the far side of the map, then a
     tight banking turn toward the signal that ends exactly where the approach
     starts, already heading down it. The turn goes the way the approach goes
     on turning, so the two read as one sweep, and it is tight so the whole
     of it stays near enough to the mast to read through fog. Returns the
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

--[[ Where the camera stands for the approach, as angles round the landing
     zone from the heading the helicopter arrives on, in order of preference:
     side-on, then toward its nose, then toward its tail. ]]
local INBOUND_ANGLES = { 90, 40, 130 }
--[[ How far round the landing zone (degrees) the camera stays from the team.
     35 keeps it at least 20 studs from them, and across the cut to the next
     shot, taken from just behind them, moves the camera over 20 studs and
     turns it over 25 degrees (both look up at it hovering, which takes a
     little off the 35): never a jump cut. ]]
local INBOUND_CLEAR = 35

--[[ The approach's camera: low, 36 studs out from the landing zone, on the
     same side of the line it arrives along as the team. The next shot looks
     at it over the team's shoulders, so from here it faces the same way on
     screen as it does there, and the cut does not cross the line. ]]
local function inboundPoint(frame: Frame): Vector3
	local _, arrival = approach(frame, 1)
	local across = arrival:Cross(UP)
	local toTeam = flat(frame.board - frame.lz)
	local side = if toTeam:Dot(across) >= 0 then 1 else -1
	local teamAngle = math.deg(math.atan2(toTeam:Dot(across) * side, toTeam:Dot(arrival)))
	local angle = INBOUND_ANGLES[1]
	for _, candidate in INBOUND_ANGLES do
		if math.abs(candidate - teamAngle) >= INBOUND_CLEAR then
			angle = candidate
			break
		end
	end
	local out = arrival * math.cos(math.rad(angle)) + across * (side * math.sin(math.rad(angle)))
	return frame.lz + out * 36 + UP * 4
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
	local u = (t - liftEnd) / (dustOff.to - liftEnd)
	local pitch = -3 - (CUT.NoseDown - 3) * smooth(u / 0.25)
	local roll = CUT.PeelBank * math.sin(math.pi * clamp01(u / 1.4))
	return body(dustOffRun(frame, t), frame.outbound, pitch, roll)
end

-- ── the searchlight ─────────────────────────────────────────────────────────

--[[ The searchlight at t: whether it is on; how far it is turned from where
     it was built (forward and down, a landing light) onto the team, 0 to 1;
     and the yaw in degrees it hunts by either side of them, wide at first and
     narrowing to nothing by SweepHold, when it has found them and holds.

     On from the first frame, so the far helicopter reads as a light in the sky
     and the departing one as a light going away into the dark. On the team
     from Spotted until SearchRelease, when they are running to it. ]]
function CutsceneTimeline.searchlight(t: number): (boolean, number, number)
	local spotted = SHOT.Spotted
	if t < CUT.Dip then
		return false, 0, 0
	end
	local find = smooth(along(t, spotted.from, spotted.from + CUT.SearchFind))
	local release = 1 - smooth(along(t, CUT.SearchRelease - CUT.SearchFind, CUT.SearchRelease))
	local hold = spotted.from + CUT.SweepHold
	local amplitude = CUT.SweepDegrees * (1 - smooth(along(t, spotted.from, hold)))
	local sweep = amplitude * math.sin((t - spotted.from) * (2 * math.pi / CUT.SweepPeriod))
	return true, find * release, sweep
end

--[[ The red anti-collision lamp: a short flash once a period. ]]
function CutsceneTimeline.antiCollision(t: number): boolean
	if t < CUT.Dip then
		return false
	end
	return (t - CUT.Dip) % CUT.AntiCollisionPeriod < CUT.AntiCollisionOn
end

-- ── the camera ──────────────────────────────────────────────────────────────

--[[ How near the radio mast may stand to a shot's line of sight, in studs. The
     camera's own checks look straight through the mast (a guy wire is no
     reason to drop the camera onto it), so this is the Timeline's to keep:
     nearer than this, the mast stands in front of the middle of an airframe
     some 46 studs long. ]]
local MAST_GAP = 8

--[[ Whether the radio mast stands in the way of a camera at `position`
     looking out over the landing zone: its foot within `gap` studs of the line
     from the camera through the landing zone and on, seen from above. ]]
local function mastInTheWay(frame: Frame, position: Vector3, gap: number): boolean
	local ahead = Vector3.new(frame.lz.X - position.X, 0, frame.lz.Z - position.Z)
	if ahead.Magnitude < 1e-3 then
		return false
	end
	ahead = ahead.Unit
	local toFoot = Vector3.new(frame.beaconFoot.X - position.X, 0, frame.beaconFoot.Z - position.Z)
	local out = toFoot:Dot(ahead)
	return out > 0 and (toFoot - ahead * out).Magnitude < gap
end

--[[ The camera for time t: where it stands, what it looks at, its field of
     view, whether it TRACKS (its look target moves and is worth smoothing),
     and whether it MOVES (where it stands changes through the shot, so it is
     put fresh every frame rather than once). `heli` is the helicopter's
     position this frame.

     Under Reduce Motion every shot is a fixed framing: the helicopter still
     flies through it, but nothing about the camera moves. ]]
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
		return position, heli, fov, true, false
	end

	if name == "Spotted" then
		local position = frame.board + flat(frame.board - frame.lz) * 6 + UP * 2.5
		if reduced then
			return position, hoverPoint(frame), fov, false, false
		end
		return position, heli, fov, true, false
	end

	if name == "Touchdown" then
		--[[ Off the nose on its door side, the team's side (`right` points
		     away from them), where Boarding looks from next: across that cut
		     the nose stays on the same side of the screen. ]]
		if reduced then
			-- Wide enough to hold the whole descent without moving.
			return frame.lz + frame.facing * 50 - right * 26 + UP * 10, frame.lz + UP * 18, fov, false, false
		end
		--[[ Low, tilting down with it as it settles: the look leads from the
		     helicopter toward the spot it lands on, so the ground comes up into
		     the frame as it does. ]]
		local spot = frame.lz + UP * 6
		return frame.lz + frame.facing * 34 - right * 18 + UP * 8, heli:Lerp(spot, 0.3), fov, true, false
	end

	if name == "Boarding" then
		--[[ Out on the team's side and back toward the tail, low: they run past
		     us and away into the open door, and whoever sits in it faces us. ]]
		local door = CutsceneTimeline.doorGround(frame)
		local position = door - right * 13 - frame.facing * 9 + UP * 4.5
		return position, door + right * 0.5 + frame.facing + UP * 4.6, fov, false, false
	end

	--[[ DustOff, Fade and after: low, back from the way it leaves and out to
	     the side its door was parked toward, so whoever is sat in the door is
	     seen as it lifts before it noses over and shrinks away. The side comes
	     from how it stood, not from where it goes: it is still facing that way
	     at the cut, and Boarding looked from that side, so the nose stays on
	     the same side of the screen. That holds for any way out except over
	     the team's heads, so whatever builds the frame should not choose
	     an outbound toward them.
	     A way out nearly straight away from the team puts that spot behind
	     them, looking out along the line through the radio mast, and the
	     helicopter would leave behind the mast. Then the camera stands off to
	     a side of the way out instead: one that keeps the mast out of its view
	     and is still clearly the team's side, over 17 degrees off the line the
	     helicopter stood along (the further round toward them, if both are). ]]
	local back = -frame.outbound * 48
	local position = frame.lz + back - right * 24 + UP * 5
	if mastInTheWay(frame, position, MAST_GAP) then
		local across = frame.outbound:Cross(UP) * 24
		local best = -math.huge
		for _, each in { back + across, back - across } do
			local spot = frame.lz + each + UP * 5
			local side = each:Dot(-right) / each.Magnitude
			if side > 0.3 and side > best + 0.01 and not mastInTheWay(frame, spot, MAST_GAP) then
				position, best = spot, side
			end
		end
	end
	if reduced then
		return position, frame.lz + frame.outbound * 120 + UP * 60, fov, false, false
	end
	local dust = SHOT.DustOff
	local zoom = smooth(along(t, dust.from + CUT.LiftSeconds, dust.to))
	return position, heli, fov + (CUT.FovFar - fov) * zoom, true, false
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

--[[ A small rotor-wash shake, in degrees of pitch and yaw, for the moments the
     helicopter is close to the ground with its blades biting. Zero otherwise. ]]
function CutsceneTimeline.shake(t: number): (number, number)
	local touchdown = SHOT.Touchdown
	local dustOff = SHOT.DustOff
	local strength = 0
	if t >= touchdown.from + 2.0 and t < touchdown.to then
		strength = smooth(along(t, touchdown.from + 2.0, touchdown.from + 3.0))
	elseif t >= dustOff.from and t < dustOff.from + CUT.LiftSeconds then
		strength = 1 - smooth(along(t, dustOff.from + 0.6, dustOff.from + CUT.LiftSeconds))
	end
	if strength <= 0 then
		return 0, 0
	end
	local a = CUT.Shake * strength
	return a * math.sin(t * 37.3) * math.sin(t * 11.1), a * math.sin(t * 29.7 + 1.3) * math.sin(t * 7.9)
end

-- ── the screen ──────────────────────────────────────────────────────────────

--[[ How black the screen is at t, 0 to 1: the opening dip, the closing fade,
     and under Reduce Motion a short dip at every change of shot in place of a
     hard cut. ]]
function CutsceneTimeline.black(t: number, reduced: boolean): number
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
			local edge = CUT.Shots[index].from
			local distance = math.abs(t - edge)
			if distance < half then
				return 1 - distance / half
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
		{ from = SHOT.DustOff.from + 0.3, to = SHOT.DustOff.to - 0.1, text = CUT.PilotDustOff },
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

--[[ The run to the door for a boarder `distance` studs from it who has to
     reach it at `at`: when the run starts, and how long it takes. ]]
function CutsceneTimeline.runPlan(distance: number, at: number): (number, number)
	local seconds = math.clamp(distance / CUT.RunSpeed, CUT.RunMinSeconds, CUT.RunMaxSeconds)
	return at - seconds, seconds
end

--[[ The helicopter's pivot once landed, for placing the door and the cabin. ]]
function CutsceneTimeline.parked(frame: Frame): CFrame
	return body(parkedPoint(frame), frame.facing, 0, 0)
end

--[[ The ground outside the open door, where the people boarding run to. ]]
function CutsceneTimeline.doorGround(frame: Frame): Vector3
	return Vector3.new(frame.door.X, frame.lz.Y + frame.hover, frame.door.Z)
end

return CutsceneTimeline
