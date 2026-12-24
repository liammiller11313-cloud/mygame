--!nonstrict
--[[
	SurvivorPoseFit — where a posed survivor goes: the pose frame and the fits.

	A pose in SurvivorPoseConfig is a shape. This module decides WHERE that shape
	is drawn for one body on this client, which is the difference between a
	teammate lying on the floor and one lying a stud above it or half through
	a wall. SurvivorPoseController asks it once per body per frame; nothing here
	writes a joint.

	── THE POSE FRAME ──────────────────────────────────────────────────────────
	Every pose is placed in a frame F (spec A5):
	  * floor: on the floor under the root, turned the way the root faces (or
	    toward a partner), then fitted so the lowest corner of the torso or head
	    sits just on the floor whatever the avatar's proportions;
	  * root: the same frame with no fit, only a clamp that stops a limb sinking
	    (a slide's is turned toward where the body is going and laid along the
	    ground: travelTurn and slope);
	  * ledge: an edge frame on the wall face at the lip (see ledgeFit);
	  * carry: hung off the Charger's own rendered root, because the victim and
	    the Charger replicate separately at 44 studs/s and anything placed
	    relative to the victim would visibly jitter against the Charger's arm;
	  * corpse: frozen in the world at the moment of death (the controller).

	── RAYS ────────────────────────────────────────────────────────────────────
	Floor and wall probes ignore every character, every infected and the Studio
	lineup's bodies, and use the Survivor collision group with CanCollide
	respected, so debris, gibs and ghosts never count as floor; they also look
	through terrain water, onto the bed. The Hunter's floor seat on the server
	casts by the same rules and the same length (Hunter.lua readPinFloor). The
	ledge rays alone keep the lineup's test walls. Probes run a few times a
	second, not every frame: a floor does not move.

	The geometry the offline checker must agree with lives in PoseRig as pure
	functions (wallFold, ledgeHang, ledgeTargets, shoulders); this module only
	casts the rays, smooths, and caches.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local InfectedPose = require(Shared.Util.InfectedPose)
local MapConfig = require(Shared.Config.MapConfig)
local PoseRig = require(Shared.Util.PoseRig)
local SurvivorPoseConfig = require(Shared.Config.SurvivorPoseConfig)

local FIT = SurvivorPoseConfig.Fit
local LEDGE = SurvivorPoseConfig.Ledge
local CHARGER = SurvivorPoseConfig.Charger
local SLIDE = SurvivorPoseConfig.Slide
local LINEUP = SurvivorPoseConfig.Lineup
local HANG_DROP = MapConfig.Ledges.HangDrop

local SurvivorPoseFit = {}

--[[ How often the floor-shape probes (ground pitch and wall fold) are cast. A
     floor does not move; six a second is plenty to follow a body that does. ]]
local PROBE_INTERVAL = 1 / 6
--[[ How long a filter list is trusted before it is rebuilt. Characters come
     and go; a body that spawned a moment ago must not be taken for floor. ]]
local PARAMS_REFRESH = 0.5
--[[ How far the root may move before the ledge fit is redone. The server
     anchors a hanging root, so this only fires when the hang itself moves. ]]
local LEDGE_REFIT_MOVE = 0.2
-- Below this the floor under the head and feet is too close to measure a tilt.
local PITCH_MIN_SPAN = 0.5
-- A body slower than this, in studs a second, is not going anywhere (travelTurn).
local TRAVEL_MIN_SPEED = 4
--[[ The angles and pelvis offsets the wall fold changes (PoseRig.wallFold), kept
     as differences from the pose at rest so motion still rides on top. ]]
local FOLD_FIELDS = table.freeze({ "kneeR", "kneeL", "hipR", "hipL", "neck", "pelvisY", "pelvisZ" })
local GRIP_BOTH = table.freeze({ "R", "L" })
local GRIP_RIGHT = table.freeze({ "R" })

local CARRY_PELVIS = Vector3.new(CHARGER.CarryPelvis[1], CHARGER.CarryPelvis[2], CHARGER.CarryPelvis[3])
local VICTIM_OFFSET = Vector3.new(CHARGER.VictimOffset[1], CHARGER.VictimOffset[2], CHARGER.VictimOffset[3])

local floorParams: RaycastParams? = nil
local ledgeParams: RaycastParams? = nil
local paramsAt = -math.huge

-- ── ray parameters ──────────────────────────────────────────────────────────

local function rebuildParams()
	local exclude = {}
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(exclude, player.Character)
		end
	end
	local infected = Workspace:FindFirstChild("Infected")
	if infected then
		table.insert(exclude, infected)
	end
	local ledgeExclude = table.clone(exclude)
	local lineup = Workspace:FindFirstChild(LINEUP.Folder)
	if lineup then
		table.insert(exclude, lineup)
		for _, name in { LINEUP.Bodies, LINEUP.Partners } do
			local folder = lineup:FindFirstChild(name)
			if folder then
				table.insert(ledgeExclude, folder)
			end
		end
	end

	local floor = RaycastParams.new()
	floor.FilterType = Enum.RaycastFilterType.Exclude
	floor.FilterDescendantsInstances = exclude
	floor.CollisionGroup = "Survivor"
	floor.RespectCanCollide = true
	--[[ Through terrain water onto the bed, where a survivor's feet actually
	     stand, as the server's ground rays look (RaycastUtil's ground params,
	     LedgeService). The Hunter's floor seat (Hunter.lua readPinFloor)
	     casts by these same rules, as long as floorY's ray, so a pinned body
	     and the Hunter on its chest agree in shallow water too, instead of
	     the body lying on the surface while the Hunter sits on the bed. ]]
	floor.IgnoreWater = true
	floorParams = floor

	local ledge = RaycastParams.new()
	ledge.FilterType = Enum.RaycastFilterType.Exclude
	ledge.FilterDescendantsInstances = ledgeExclude
	ledge.CollisionGroup = "Survivor"
	ledge.RespectCanCollide = true
	ledgeParams = ledge

	paramsAt = os.clock()
end

local function paramsFresh()
	if os.clock() - paramsAt > PARAMS_REFRESH or not floorParams then
		rebuildParams()
	end
end

local function castFloor(origin: Vector3, direction: Vector3): RaycastResult?
	paramsFresh()
	return Workspace:Raycast(origin, direction, floorParams)
end

local function castLedge(origin: Vector3, direction: Vector3): RaycastResult?
	paramsFresh()
	return Workspace:Raycast(origin, direction, ledgeParams)
end

-- ── small helpers ───────────────────────────────────────────────────────────

local function flatLook(cf: CFrame): Vector3
	local look = cf.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude < 1e-3 then
		-- Facing straight up or down (a toppled corpse): fall back to its up.
		local up = cf.UpVector
		flat = Vector3.new(-up.X, 0, -up.Z)
		if flat.Magnitude < 1e-3 then
			return Vector3.new(0, 0, -1)
		end
	end
	return flat.Unit
end

local function wrapAngle(a: number): number
	return (a + math.pi) % (2 * math.pi) - math.pi
end

--[[ The smoothing used for every followed value: move a fraction of the way
     to the target that depends on the frame time, so it settles at the same
     speed at 30 and 240 frames a second. ]]
local function approach(current: number, target: number, rate: number, dt: number): number
	return current + (target - current) * (1 - math.exp(-rate * dt))
end

local function smoothBump(u: number): number
	if u <= 0 or u >= 1 then
		return 0
	end
	return (1 - math.cos(2 * math.pi * u)) / 2
end

local function newFold()
	local fold = {}
	for _, field in FOLD_FIELDS do
		fold[field] = 0
	end
	return fold
end

local function clearFold(fold)
	for _, field in FOLD_FIELDS do
		fold[field] = 0
	end
end

-- ── state ───────────────────────────────────────────────────────────────────

--[[ A fresh fit record for one body. `seed` keeps each body's random scrabble
     its own and the same every time the body is posed. ]]
function SurvivorPoseFit.newState(seed: number)
	return {
		floorY = 0,
		floorAt = -math.huge,
		floorPos = nil,
		fits = {},
		yaw = nil,
		travel = nil,
		probeAt = -math.huge,
		fresh = true,
		pitch = 0,
		pitchTarget = 0,
		fold = newFold(),
		foldTarget = newFold(),
		ledge = nil,
		rng = Random.new(seed),
		scrabbleNext = 0,
		scrabbleStart = -math.huge,
		scrabbleSide = "R",
		scrabbleSign = 1,
	}
end

--[[ Forgets everything tied to one pose. Called on a key change, so a refit
     happens on entry to every pose (A5: "redo it on a key change"), and the
     ground pitch and wall fold of the last pose do not leak into the next one
     (a knee folded against one wall stayed bent after a revive in the open).
     The first probe of the new pose then takes its answers straight away
     rather than easing in from nothing: the entry blend is already easing. ]]
function SurvivorPoseFit.resetPose(fit)
	table.clear(fit.fits)
	fit.ledge = nil
	fit.yaw = nil
	fit.travel = nil
	fit.probeAt = -math.huge
	fit.fresh = true
	fit.pitch = 0
	fit.pitchTarget = 0
	clearFold(fit.fold)
	clearFold(fit.foldTarget)
end

-- ── the floor ───────────────────────────────────────────────────────────────

--[[
	The floor height under the root. A ray straight down, standHeight plus
	FloorRayExtra (times scale) long; on a miss, where the floor would be under
	a standing body; never lower than PitDepth (times scale) below that, so a
	body over a hole does not fall into it. Hunter.lua readPinFloor reads the
	floor by this same rule for its seat: change one, change both. Re-measured
	every RefitTime, and at once if the root has moved RefitMove (times scale)
	since.
]]
function SurvivorPoseFit.floorY(fit, root: BasePart, standHeight: number, scale: number, now: number): number
	local position = root.Position
	local last = fit.floorPos
	if last and now - fit.floorAt < FIT.RefitTime and (position - last).Magnitude < FIT.RefitMove * scale then
		return fit.floorY
	end
	local hit = castFloor(position, Vector3.new(0, -(standHeight + FIT.FloorRayExtra * scale), 0))
	local y = if hit then hit.Position.Y else position.Y - standHeight
	y = math.max(y, position.Y - standHeight - FIT.PitDepth * scale)
	fit.floorY = y
	fit.floorAt = now
	fit.floorPos = position
	return y
end

--[[ The floor of a sliding body: where a standing one's is, below its own root.
     A slide crosses a whole step of a staircase between two frames, and a ray
     would throw the body up and down by it each time, while the root rides the
     same stairs smoothly. It goes on record as the floor reading, so the blend's
     lift, which asks floorY, works from it too. ]]
function SurvivorPoseFit.standingFloor(fit, root: BasePart, standHeight: number, now: number): number
	local position = root.Position
	fit.floorY = position.Y - standHeight
	fit.floorAt = now
	fit.floorPos = position
	return fit.floorY
end

--[[ A root's heading as a yaw angle, the way CFrame.Angles(0, yaw, 0) reads
     it: atan2(-look.X, -look.Z) of the flattened LookVector. ]]
function SurvivorPoseFit.yawOf(cf: CFrame): number
	local look = flatLook(cf)
	return math.atan2(-look.X, -look.Z)
end

--[[ The flat bearing from one point to another, as a yaw; nil when they
     stand on top of each other. ]]
function SurvivorPoseFit.bearing(from: Vector3, to: Vector3): number?
	local d = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
	if d.Magnitude < 1e-3 then
		return nil
	end
	return math.atan2(-d.X, -d.Z)
end

--[[ Turns this body's yaw toward `target` at no more than Fit.YawRate. The
     first call after a key change snaps straight to the target (A5: the
     bearing starts at the target, then turns at most 360 degrees a second). ]]
function SurvivorPoseFit.turnToward(fit, target: number, dt: number): number
	if fit.yaw == nil then
		fit.yaw = target
		return target
	end
	local step = math.rad(FIT.YawRate) * dt
	fit.yaw = wrapAngle(fit.yaw + math.clamp(wrapAngle(target - fit.yaw), -step, step))
	return fit.yaw
end

--[[
	How far a sliding body's legs are turned from where it faces, in radians:
	toward the way it is going, so somebody sliding to one side has the foot out
	to that side and the gun still on what they shoot at. No further than
	TravelYaw. From TravelBack on it comes back to nothing, so that a body going
	straight backward has its legs in front of it like anybody's. A body too
	slow to tell keeps the turn it had. The first answer of a pose is taken as
	it is: the entry blend is already easing.
]]
function SurvivorPoseFit.travelTurn(fit, facing: number, velocity: Vector3, dt: number): number
	local limit = math.rad(SLIDE.TravelYaw)
	if Vector3.new(velocity.X, 0, velocity.Z).Magnitude >= TRAVEL_MIN_SPEED then
		local off = wrapAngle(math.atan2(-velocity.X, -velocity.Z) - facing)
		local size = math.min(math.abs(off), limit)
		local back = math.rad(SLIDE.TravelBack)
		if math.abs(off) > back then
			size *= (math.pi - math.abs(off)) / (math.pi - back)
		end
		local target = math.sign(off) * size
		fit.travel = if fit.travel then approach(fit.travel, target, SLIDE.TravelRate, dt) else target
	end
	return fit.travel or 0
end

--[[
	How the ground slopes under a sliding body, in radians, positive where it
	rises ahead: from a ray down on either side of the root along `frame`'s own
	Z, so the leg in front lies along a ramp or a flight of stairs instead of
	through it. Cast every frame, since the body crosses a new stud of floor
	every other one. Either ray missing (over an edge) means flat, and so does
	anything steeper than a floor can be.
]]
function SurvivorPoseFit.slope(fit, frame: CFrame, floorY: number, scale: number, dt: number): number
	local reach = SLIDE.SlopeReach * scale
	local top = floorY + FIT.PitchRise * scale
	local down = Vector3.new(0, -2 * FIT.PitchRise * scale, 0)
	local back = frame.ZVector * reach
	local ahead = castFloor(Vector3.new(frame.X - back.X, top, frame.Z - back.Z), down)
	local behind = castFloor(Vector3.new(frame.X + back.X, top, frame.Z + back.Z), down)
	local target = 0
	if ahead and behind then
		local limit = math.rad(SLIDE.SlopeMax)
		local pitch = math.atan2(ahead.Position.Y - behind.Position.Y, 2 * reach)
		target = if math.abs(pitch) <= limit * 1.5 then math.clamp(pitch, -limit, limit) else 0
	end
	fit.pitch = if fit.fresh then target else approach(fit.pitch, target, SLIDE.SlopeRate, dt)
	fit.fresh = false
	return fit.pitch
end

-- The floor and root anchors' frame: on the floor under the root, yawed.
function SurvivorPoseFit.floorFrame(rootPosition: Vector3, floorY: number, yaw: number): CFrame
	return CFrame.new(rootPosition.X, floorY, rootPosition.Z) * CFrame.Angles(0, yaw, 0)
end

--[[
	The fitted pelvis height for one pose, cached per key (A5 step 4): redone
	on a key change (resetPose), when the floor moves more than RefitFloor, or
	when the rig's rest data has been rebuilt. Motion never refits; this is
	always the pose at rest. raiseOnly is the root anchors' limb clamp.
]]
function SurvivorPoseFit.fitted(
	fit,
	rig,
	key: string,
	pose,
	frame: CFrame,
	rootCFrame: CFrame,
	floorY: number,
	raiseOnly: boolean
): number
	local revision = PoseRig.revision(rig)
	local cached = fit.fits[key]
	if cached and cached.revision == revision and math.abs(cached.floor - floorY) <= FIT.RefitFloor then
		return cached.y
	end
	local y = PoseRig.floorFit(rig, pose, frame, rootCFrame, floorY, raiseOnly)
	fit.fits[key] = { y = y, floor = floorY, revision = revision }
	return y
end

-- ── wall fold and ground pitch ──────────────────────────────────────────────

--[[ Whether this frame casts the floor-shape probes, so the caller knows to
     hand the pitch probe a posed body. ]]
function SurvivorPoseFit.probeDue(fit, now: number): boolean
	return now - fit.probeAt >= PROBE_INTERVAL
end

--[[
	Casts the wall rays for a lying body and works out where the fold wants it
	(spec delta D4). Both rays leave the hip centre of the pose at rest, so the
	slide they cause never moves the next probe's origin and the answer cannot
	walk back and forth. They reach SlideMax past the overlap they measure,
	which is what lets PoseRig.wallFold keep the slide out of a wall on the
	other side. The folded pose is refitted to the floor, and the result kept
	as differences from the rest pose.
]]
local function probeFold(fit, rig, rest, frame: CFrame, rootCFrame: CFrame, floorY: number, scale: number)
	local target = fit.foldTarget
	clearFold(target)
	if not SurvivorPoseConfig.Flags.WallFold then
		return
	end
	local measure = PoseRig.measure(rig)
	local reach = (FIT.FoldMargin + FIT.SlideMax) * scale
	local hip = frame * (rest.pelvis * scale)
	local ahead = flatLook(frame)
	local feetHit =
		castFloor(Vector3.new(hip.X, floorY + 0.5 * scale, hip.Z), ahead * (measure.legLen + reach))
	local headHit =
		castFloor(Vector3.new(hip.X, floorY + 0.8 * scale, hip.Z), -ahead * (measure.torsoLen + reach))
	if not feetHit and not headHit then
		return
	end
	local folded, shift =
		PoseRig.wallFold(rig, rest, feetHit and feetHit.Distance, headHit and headHit.Distance, scale)
	local pelvis = rest.pelvis
	folded.pelvis = Vector3.new(pelvis.X, pelvis.Y, pelvis.Z + shift)
	local y = PoseRig.floorFit(rig, folded, frame, rootCFrame, floorY, false)
	target.kneeR = folded.kneeR - rest.kneeR
	target.kneeL = folded.kneeL - rest.kneeL
	target.hipR = folded.hipR.X - rest.hipR.X
	target.hipL = folded.hipL.X - rest.hipL.X
	target.neck = folded.neck.X - rest.neck.X
	target.pelvisY = y - pelvis.Y
	target.pelvisZ = shift
end

--[[
	The wall fold for a lying pose (Downed, and the corpse once at its freeze):
	re-probed six times a second when `due`, smoothed at FoldRate between
	probes, taken at once on the first probe of a pose (resetPose). `rest` is
	the key's pose at rest with its pelvis fitted, `frame` the unpitched floor
	frame. Returns the fold as differences to add with applyFold.
]]
function SurvivorPoseFit.fold(
	fit,
	rig,
	rest,
	frame: CFrame,
	rootCFrame: CFrame,
	floorY: number,
	scale: number,
	due: boolean,
	dt: number
)
	if due then
		probeFold(fit, rig, rest, frame, rootCFrame, floorY, scale)
	end
	local fold, target = fit.fold, fit.foldTarget
	for _, field in FOLD_FIELDS do
		fold[field] = if fit.fresh
			then target[field]
			else approach(fold[field], target[field], FIT.FoldRate, dt)
	end
	return fold
end

--[[ The wall fold added to this frame's pose: the slide and the refit on the
     pelvis, the fold on the knees, hips and neck. ]]
function SurvivorPoseFit.applyFold(pose, fold)
	if fold.kneeR ~= 0 or fold.kneeL ~= 0 then
		pose.kneeR += fold.kneeR
		pose.kneeL += fold.kneeL
	end
	if fold.hipR ~= 0 or fold.hipL ~= 0 then
		pose.hipR += Vector3.new(fold.hipR, 0, 0)
		pose.hipL += Vector3.new(fold.hipL, 0, 0)
	end
	if fold.neck ~= 0 then
		pose.neck += Vector3.new(fold.neck, 0, 0)
	end
	if fold.pelvisY ~= 0 or fold.pelvisZ ~= 0 then
		pose.pelvis += Vector3.new(0, fold.pelvisY, fold.pelvisZ)
	end
end

--[[
	The ground pitch for a lying pose: one ray down at the head and one at the
	mean of the two foot ends of `frames` (the posed body, fold included, in
	the unpitched frame; nil on a frame when no probe is due). Whichever end
	is over higher floor rises, about the hip centre, up to PitchMax; either
	ray missing means flat. Smoothed at PitchRate, taken at once on the first
	probe of a pose. Returns radians, and ends the frame's probe.
]]
function SurvivorPoseFit.pitch(
	fit,
	rig,
	frames,
	frame: CFrame,
	floorY: number,
	scale: number,
	now: number,
	dt: number
): number
	if frames then
		fit.probeAt = now
		local target = 0
		if SurvivorPoseConfig.Flags.GroundPitch then
			local head = frames.Head
			local footR = PoseRig.limbEnd(rig, frames, "R", "leg")
			local footL = PoseRig.limbEnd(rig, frames, "L", "leg")
			if head and footR and footL then
				local feet = (footR + footL) / 2
				local top = floorY + FIT.PitchRise * scale
				local down = Vector3.new(0, -2 * FIT.PitchRise * scale, 0)
				local headHit = castFloor(Vector3.new(head.X, top, head.Z), down)
				local feetHit = castFloor(Vector3.new(feet.X, top, feet.Z), down)
				local back = frame.ZVector
				local flatBack = Vector3.new(back.X, 0, back.Z)
				local span = if flatBack.Magnitude > 1e-3
					then Vector3.new(head.X - feet.X, 0, head.Z - feet.Z):Dot(flatBack.Unit)
					else 0
				if headHit and feetHit and math.abs(span) >= PITCH_MIN_SPAN then
					local rise = headHit.Position.Y - feetHit.Position.Y
					local limit = math.rad(FIT.PitchMax)
					target = math.clamp(-math.atan2(rise, span), -limit, limit)
				end
			end
		end
		fit.pitchTarget = target
	end
	if fit.fresh then
		fit.pitch = fit.pitchTarget
	else
		fit.pitch = approach(fit.pitch, fit.pitchTarget, FIT.PitchRate, dt)
	end
	if frames then
		fit.fresh = false
	end
	return fit.pitch
end

--[[ F turned about its own X axis through the hip centre (`hipLocal`, in F)
     by `pitch` radians: the ground pitch. ]]
function SurvivorPoseFit.pitched(frame: CFrame, hipLocal: Vector3, pitch: number): CFrame
	if pitch == 0 then
		return frame
	end
	return frame * CFrame.new(hipLocal) * CFrame.Angles(pitch, 0, 0) * CFrame.new(-hipLocal)
end

-- ── the Charger carry ───────────────────────────────────────────────────────

-- On which side of it a Charger carries: 1 on its right, -1 on its left. Its arm does not change.
local carrySides: { [BasePart]: number } = setmetatable({}, { __mode = "k" }) :: any

local function carrySide(chargerRoot: BasePart): number
	local side = carrySides[chargerRoot]
	if not side then
		local model = chargerRoot:FindFirstAncestorWhichIsA("Model")
		side = if model and InfectedPose.bigSide(model) == "L" then -1 else 1
		carrySides[chargerRoot] = side
	end
	return side
end

--[[ The carry frame (A5): the Charger's rendered root, its heading, then
     CarryPelvis scaled by how big this Charger's root is, on the side its big
     arm is on. With no Charger in
     sight, it is worked back from the victim's own root by the inverse of the
     server's carry offset (Charger.lua CARRY_OFFSET). ]]
function SurvivorPoseFit.carryFrame(chargerRoot: BasePart?, root: BasePart): CFrame
	local carrier: CFrame
	local k = 1
	local side = 1
	if chargerRoot then
		side = carrySide(chargerRoot)
		carrier = chargerRoot.CFrame
		k = chargerRoot.Size.Y / CHARGER.CarryRootHeight
	else
		carrier = root.CFrame * CFrame.new(-VICTIM_OFFSET)
	end
	return CFrame.new(carrier.Position)
		* CFrame.Angles(0, SurvivorPoseFit.yawOf(carrier), 0)
		* CFrame.new(CARRY_PELVIS * Vector3.new(side, 1, 1) * k)
end

-- ── the ledge ───────────────────────────────────────────────────────────────

--[[
	The edge frame and the grip (A5 "Ledge fit"), worked out on entry and again
	only if the root moves: the server anchors a hanging root at lip - HangDrop
	facing inland, so this is normally computed once per hang.

	Three rays along the root's facing find the wall. The top one gives the
	wall normal (the body faces it, within FaceYawMax of where the root
	faces) and, with a short probe down onto the top, the true lip height. The
	edge frame sits on the wall face at the lip: -Z inland, +Z the drop.

	Then the trunk is posed at the frame's origin and measured, and
	PoseRig.ledgeHang works out from that and the rig's own arms where the body
	hangs and where its hands go: the chest against the wall, the hands on the
	lip, and the body exactly as low as the arms are long, whatever the build.
]]
local function ledgeFit(fit, rig, root: BasePart, base, late: boolean)
	local scale = PoseRig.scale(rig)
	local rootCFrame = root.CFrame
	local position = rootCFrame.Position
	local look = flatLook(rootCFrame)
	local lip0 = position.Y + HANG_DROP

	local top = castLedge(Vector3.new(position.X, lip0 - LEDGE.RayTop, position.Z), look * LEDGE.Ray)
	local frame, free, lowerPush = nil, true, 0
	if top and top.Distance <= LEDGE.ShiftMax then
		free = false
		local normal = Vector3.new(-top.Normal.X, 0, -top.Normal.Z)
		local facing = look
		if normal.Magnitude > 1e-3 and normal.Unit:Dot(look) >= math.cos(math.rad(LEDGE.FaceYawMax)) then
			facing = normal.Unit
		end
		local lipY = lip0
		local probeOrigin = top.Position + facing * LEDGE.LipProbeIn + Vector3.new(0, LEDGE.LipProbeUp, 0)
		local lipHit = castLedge(probeOrigin, Vector3.new(0, -3, 0))
		if lipHit and math.abs(lipHit.Position.Y - lip0) <= LEDGE.LipSearch then
			lipY = lipHit.Position.Y
		end
		local edge = Vector3.new(top.Position.X, lipY, top.Position.Z)
		frame = CFrame.lookAt(edge, edge + facing)
		-- A wall that juts out lower down pushes the body back off it.
		for _, drop in { LEDGE.RayMid, LEDGE.RayLow } do
			local lower = castLedge(Vector3.new(position.X, lip0 - drop, position.Z), look * LEDGE.Ray)
			if lower and lower.Distance < top.Distance then
				lowerPush = math.max(lowerPush, (top.Distance - lower.Distance) * look:Dot(facing))
			end
		end
	else
		local edge = Vector3.new(position.X, lip0, position.Z) + look * LEDGE.FreeAhead
		frame = CFrame.lookAt(edge, edge + look)
	end

	-- The trunk with the hip centre on the frame's origin.
	local trunk = table.clone(base)
	trunk.pelvis = Vector3.zero
	local frames = PoseRig.fk(rig, PoseRig.solve(rig, trunk, frame, rootCFrame), rootCFrame)
	local shoulders = {
		R = frame:PointToObjectSpace(PoseRig.shoulder(rig, frames, "R") or frame.Position),
		L = frame:PointToObjectSpace(PoseRig.shoulder(rig, frames, "L") or frame.Position),
	}
	local back = frame.ZVector
	local nearest = PoseRig.lowest(rig, frames, PoseRig.coreNames(rig), back) - frame.Position:Dot(back)
	local hips, targets = PoseRig.ledgeHang(rig, shoulders, nearest, lowerPush, free, late)

	fit.ledge = {
		frame = frame,
		h = hips,
		w = targets,
		free = free,
		rootPosition = position,
		late = late,
		revision = PoseRig.revision(rig),
		scale = scale,
	}
	return fit.ledge
end

--[[ The scrabble (A5 step 12): every 2 to 3.5 s one gripping hand lifts and
     shifts along the edge in a quick smooth bump, as if feeling for purchase.
     The timing is this body's own random sequence. ]]
local function scrabble(fit, side: string, sides, now: number, gain: number): Vector3
	if now >= fit.scrabbleNext then
		fit.scrabbleSide = sides[fit.rng:NextInteger(1, #sides)]
		fit.scrabbleSign = if fit.rng:NextNumber() < 0.5 then -1 else 1
		fit.scrabbleStart = now
		fit.scrabbleNext = now + fit.rng:NextNumber(LEDGE.ScrabbleMin, LEDGE.ScrabbleMax)
	end
	if side ~= fit.scrabbleSide then
		return Vector3.zero
	end
	local bump = smoothBump((now - fit.scrabbleStart) / LEDGE.ScrabbleTime) * gain
	return Vector3.new(fit.scrabbleSign * LEDGE.ScrabbleShift * bump, LEDGE.ScrabbleLift * bump, 0)
end

--[[
	The ledge, every frame (A5 steps 9-13). `pose` already carries this
	frame's angles (sway, kicks, the pull-up bend, the late trunk); `base` is
	the key's pose at rest, which the fit is measured on; `progress` is the
	pull-up as the pose shows it (eased, see SurvivorPoseSelect). Writes the
	pelvis into `pose` and returns the edge frame and the arm IK overrides.

	The hands stay locked to their edge targets while the trunk moves under
	them: the shoulders are read off this frame's trunk (PoseRig.shoulders,
	the trunk chain only), PoseRig.ledgeTargets moves an R6 hand outward along
	the lip when the rigid arm is pulled up past it, and each gripping arm is
	reached to its target by two-bone IK (R15) or aimed (R6). `tremble` is the
	final-seconds shake (0 or its amplitude scale) and `gain` the scrabble's
	(halved under Reduce Motion).
]]
function SurvivorPoseFit.ledgePose(
	fit,
	rig,
	root: BasePart,
	key: string,
	base,
	pose,
	progress: number,
	now: number,
	tremble: number,
	gain: number
)
	local late = key == "LedgeLate"
	local cache = fit.ledge
	if
		not cache
		or cache.late ~= late
		or cache.revision ~= PoseRig.revision(rig)
		or (root.Position - cache.rootPosition).Magnitude > LEDGE_REFIT_MOVE
	then
		if not cache then
			fit.scrabbleNext = now + fit.rng:NextNumber(LEDGE.ScrabbleMin, LEDGE.ScrabbleMax)
		end
		cache = ledgeFit(fit, rig, root, base, late)
	end
	local scale = cache.scale
	local frame = cache.frame
	local rootCFrame = root.CFrame
	pose.pelvis = (cache.h + Vector3.new(0, LEDGE.PullLift * scale * progress, 0)) / scale

	local world = PoseRig.shoulders(rig, pose, frame, rootCFrame)
	local sides = if late and progress <= 0 then GRIP_RIGHT else GRIP_BOTH
	local shoulders, targets = {}, {}
	for _, side in sides do
		local shoulder = world[side]
		if not shoulder then
			continue
		end
		shoulders[side] = frame:PointToObjectSpace(shoulder)
		local target = cache.w[side] + scrabble(fit, side, sides, now, gain)
		if tremble > 0 then
			local phase = if side == "R" then 0 else 1.7
			target += Vector3.new(
				0,
				0.03 * tremble * math.sin(2 * math.pi * LEDGE.TrembleHz * now + phase),
				0
			)
		end
		targets[side] = target
	end

	local overrides = {}
	for side, target in PoseRig.ledgeTargets(rig, shoulders, targets, scale) do
		local result
		if rig.kind == "R6" then
			result = PoseRig.aim(rig, side, world[side], frame * target, frame)
		else
			local out = if side == "R" then LEDGE.PoleOut else -LEDGE.PoleOut
			local pole = frame:VectorToWorldSpace(Vector3.new(out, 0, LEDGE.PoleBack))
			result = PoseRig.twoBone(rig, side, world[side], frame * target, pole, frame)
		end
		for name, rotation in result do
			overrides[name] = rotation
		end
	end
	return frame, overrides
end

return SurvivorPoseFit
