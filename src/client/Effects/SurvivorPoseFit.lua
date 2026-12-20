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
	  * root: the same frame with no fit, only a clamp that stops a limb sinking;
	  * ledge: an edge frame on the wall face at the lip (see ledgeFit);
	  * carry: hung off the Charger's own rendered root, because the victim and
	    the Charger replicate separately at 44 studs/s and anything placed
	    relative to the victim would visibly jitter against the Charger's arm;
	  * corpse: frozen in the world at the moment of death (the controller).

	── RAYS ────────────────────────────────────────────────────────────────────
	Floor and wall probes ignore every character, every infected and the Studio
	lineup's bodies, and use the Survivor collision group with CanCollide
	respected, so debris, gibs and ghosts never count as floor. The ledge rays
	alone keep the lineup's test walls. Probes run a few times a second, not
	every frame: a floor does not move.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MapConfig = require(Shared.Config.MapConfig)
local PoseRig = require(Shared.Util.PoseRig)
local SurvivorPoseConfig = require(Shared.Config.SurvivorPoseConfig)

local FIT = SurvivorPoseConfig.Fit
local LEDGE = SurvivorPoseConfig.Ledge
local CHARGER = SurvivorPoseConfig.Charger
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
--[[ How far out from the shoulder, in studs times scale, an R6 hand may slide
     along the lip while a rigid arm is pulled up past it (see ledgePose). The
     spec's own bound on the slide, 1.5, kept for the new direction. ]]
local R6_SPREAD_LIMIT = 1.5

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
		probeAt = -math.huge,
		pitch = 0,
		pitchTarget = 0,
		fold = 0,
		foldTarget = 0,
		headFold = 0,
		headFoldTarget = 0,
		ledge = nil,
		rng = Random.new(seed),
		scrabbleNext = 0,
		scrabbleStart = -math.huge,
		scrabbleSide = "R",
		scrabbleSign = 1,
	}
end

--[[ Forgets everything tied to one pose. Called on a key change, so a refit
     happens on entry to every pose (A5: "redo it on a key change"). ]]
function SurvivorPoseFit.resetPose(fit)
	table.clear(fit.fits)
	fit.ledge = nil
	fit.yaw = nil
	fit.probeAt = -math.huge
end

-- ── the floor ───────────────────────────────────────────────────────────────

--[[
	The floor height under the root. A ray straight down, standHeight plus a
	margin long; on a miss, where the floor would be under a standing body;
	never lower than PitDepth below that, so a body over a hole does not fall
	into it. Re-measured every RefitTime, and at once if the root has moved
	RefitMove (times scale) since.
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

-- ── ground pitch and wall fold ──────────────────────────────────────────────

--[[
	Casts the floor-shape probes for a lying body and sets their targets:

	  * pitch: one ray down at the head and one at the mean of the two foot
	    ends. Whichever end is over higher floor rises, about the hip centre,
	    up to PitchMax. Either ray missing means flat.
	  * feet fold: a ray from the hip forward along the legs; a wall closer
	    than the legs are long bends the knees and hips up out of it.
	  * head fold: a ray from the hip back past the head; a wall there sits
	    the trunk up toward FoldTrunkTo and tips the chin down.
]]
local function probe(fit, rig, frames, frame: CFrame, hip: Vector3, floorY: number, scale: number)
	local pitchTarget = 0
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
				pitchTarget = math.clamp(-math.atan2(rise, span), -limit, limit)
			end
		end
	end
	fit.pitchTarget = pitchTarget

	local feetFold, headFold = 0, 0
	if SurvivorPoseConfig.Flags.WallFold then
		local measure = PoseRig.measure(rig)
		local margin = FIT.FoldMargin * scale
		local ahead = flatLook(frame)
		local feetRay =
			castFloor(Vector3.new(hip.X, floorY + 0.5 * scale, hip.Z), ahead * (measure.legLen + margin))
		if feetRay then
			local d = (feetRay.Position - Vector3.new(hip.X, floorY + 0.5 * scale, hip.Z)).Magnitude
			feetFold = math.clamp((measure.legLen + margin - d) / measure.legLen, 0, 1)
		end
		local headRay =
			castFloor(Vector3.new(hip.X, floorY + 0.8 * scale, hip.Z), -ahead * (measure.torsoLen + margin))
		if headRay then
			local d = (headRay.Position - Vector3.new(hip.X, floorY + 0.8 * scale, hip.Z)).Magnitude
			headFold = math.clamp((measure.torsoLen + margin - d) / measure.torsoLen, 0, 1)
		end
	end
	fit.foldTarget = feetFold
	fit.headFoldTarget = headFold
end

--[[
	Ground pitch and wall fold for a lying pose (Downed and Corpse), at six
	probes a second and smoothed between them at PitchRate and FoldRate.
	`frames` is the posed body (FK) in the unpitched frame, or nil on a frame
	when no probe is due (probeDue), so the caller only pays for the FK six
	times a second; `hip` is its world hip centre. `instant` (the corpse
	freeze) probes now and takes the targets as they are. Returns pitch
	(radians), feet fold and head fold.
]]
function SurvivorPoseFit.ground(
	fit,
	rig,
	frames,
	frame: CFrame,
	hip: Vector3,
	floorY: number,
	scale: number,
	now: number,
	dt: number,
	instant: boolean
): (number, number, number)
	if frames and (instant or now - fit.probeAt >= PROBE_INTERVAL) then
		fit.probeAt = now
		probe(fit, rig, frames, frame, hip, floorY, scale)
	end
	if instant then
		fit.pitch, fit.fold, fit.headFold = fit.pitchTarget, fit.foldTarget, fit.headFoldTarget
	else
		fit.pitch = approach(fit.pitch, fit.pitchTarget, FIT.PitchRate, dt)
		fit.fold = approach(fit.fold, fit.foldTarget, FIT.FoldRate, dt)
		fit.headFold = approach(fit.headFold, fit.headFoldTarget, FIT.FoldRate, dt)
	end
	return fit.pitch, fit.fold, fit.headFold
end

--[[ Whether ground() will probe this frame, so the caller knows to hand it a
     posed body. ]]
function SurvivorPoseFit.probeDue(fit, now: number): boolean
	return now - fit.probeAt >= PROBE_INTERVAL
end

--[[ The wall fold applied to a pose's angles (A5): knees and hips come up
     out of a wall at the feet, the trunk sits up from one behind the head. ]]
function SurvivorPoseFit.applyFold(pose, feet: number, head: number)
	if feet > 0 then
		pose.kneeR += FIT.FoldKnee * feet
		pose.kneeL += FIT.FoldKnee * feet
		pose.hipR += Vector3.new(FIT.FoldHip * feet, 0, 0)
		pose.hipL += Vector3.new(FIT.FoldHip * feet, 0, 0)
	end
	if head > 0 then
		local trunk = pose.trunk
		pose.trunk = Vector3.new(trunk.X + (FIT.FoldTrunkTo - trunk.X) * head, trunk.Y, trunk.Z)
		pose.neck += Vector3.new(FIT.FoldNeck * head, 0, 0)
	end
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

--[[ The carry frame (A5): the Charger's rendered root, its heading, then
     CarryPelvis scaled by how big this Charger's root is. With no Charger in
     sight, it is worked back from the victim's own root by the inverse of the
     server's carry offset (Charger.lua CARRY_OFFSET). ]]
function SurvivorPoseFit.carryFrame(chargerRoot: BasePart?, root: BasePart): CFrame
	local carrier: CFrame
	local k = 1
	if chargerRoot then
		carrier = chargerRoot.CFrame
		k = chargerRoot.Size.Y / CHARGER.CarryRootHeight
	else
		carrier = root.CFrame * CFrame.new(-VICTIM_OFFSET)
	end
	return CFrame.new(carrier.Position)
		* CFrame.Angles(0, SurvivorPoseFit.yawOf(carrier), 0)
		* CFrame.new(CARRY_PELVIS * k)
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

	Then, with the trunk posed at the frame's origin, the chest is pushed back
	until its nearest corner is ChestGap off the face, the hand targets go on
	the edge (GripUp above the lip, HandGap plus half a hand off the face, a
	little outside the shoulders), and the height comes from the arm's own
	reach: the body hangs exactly as low as the arms are long.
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
	local shoulderR = frame:PointToObjectSpace(PoseRig.shoulder(rig, frames, "R") or frame.Position)
	local shoulderL = frame:PointToObjectSpace(PoseRig.shoulder(rig, frames, "L") or frame.Position)
	local back = frame.ZVector
	local nearest = PoseRig.lowest(rig, frames, PoseRig.coreNames(rig), back) - frame.Position:Dot(back)

	local hz = 0
	if not free then
		hz = LEDGE.ChestGap - nearest + lowerPush
	end
	if late then
		hz += LEDGE.LateSwing * scale
	end

	local measure = PoseRig.measure(rig)
	local depth = LEDGE.HandGap + measure.handDepth / 2
	local wR = Vector3.new(
		math.abs(shoulderR.X) + LEDGE.GripOut * scale,
		LEDGE.GripUp,
		if free then shoulderR.Z + hz else depth
	)
	local wL = Vector3.new(
		-(math.abs(shoulderL.X) + LEDGE.GripOut * scale),
		LEDGE.GripUp,
		if free then shoulderL.Z + hz else depth
	)
	-- Height from the reach, on the gripping (right) side.
	local arm = measure.arms.R
	local reach = if arm then arm.reach else 1.5 * scale
	local dx = wR.X - shoulderR.X
	local dz = wR.Z - (shoulderR.Z + hz)
	local hy = wR.Y - shoulderR.Y - math.sqrt(math.max(0, reach * reach - dx * dx - dz * dz))

	fit.ledge = {
		frame = frame,
		h = Vector3.new(0, hy, hz),
		w = { R = wR, L = wL },
		free = free,
		rootPosition = position,
		late = late,
		revision = PoseRig.revision(rig),
		scale = scale,
		reach = reach,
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
	the key's pose at rest, which the fit is measured on. Writes the pelvis
	into `pose` and returns the edge frame and the arm IK overrides.

	The hands stay locked to their edge targets while the trunk moves under
	them: the trunk is solved first, the shoulders read off it, and each
	gripping arm is reached to its target by two-bone IK (R15) or aimed (R6).
	`tremble` is the final-seconds shake (0 or its amplitude scale) and
	`gain` the scrabble's (halved under Reduce Motion).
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

	local frames = PoseRig.fk(rig, PoseRig.solve(rig, pose, frame, rootCFrame), rootCFrame)
	local sides = if late and progress <= 0 then { "R" } else { "R", "L" }
	local overrides = {}
	for _, side in sides do
		local shoulder = PoseRig.shoulder(rig, frames, side)
		if not shoulder then
			continue
		end
		local target = cache.w[side] + scrabble(fit, side, sides, now, gain)
		if tremble > 0 then
			local phase = if side == "R" then 0 else 1.7
			target += Vector3.new(
				0,
				0.03 * tremble * math.sin(2 * math.pi * LEDGE.TrembleHz * now + phase),
				0
			)
		end
		local result
		if rig.kind == "R6" then
			--[[
				A rigid arm cannot shorten, so once the pull-up brings the
				shoulder closer to the target than the arm is long, the hand has
				to go somewhere else along the edge.

				The spec slides it inland over the top. Measured on the block R6
				rig that sends the straight arm through the lip's corner, 0.67
				studs deep halfway up and 0.82 at the top, because the shoulder is
				still below the lip and a straight line from there to a point on
				top crosses the corner. So the hand slides OUTWARD along the edge
				instead, by the same rule (the arm's full length from shoulder to
				hand), which keeps it on the lip and out of the wall the whole
				way up: the arms spread as the body rises between them.
			]]
			local shoulderLocal = frame:PointToObjectSpace(shoulder)
			local reach = cache.reach
			if (target - shoulderLocal).Magnitude < reach then
				local dy, dz = target.Y - shoulderLocal.Y, target.Z - shoulderLocal.Z
				local spread = math.sqrt(math.max(0, reach * reach - dy * dy - dz * dz))
				local outward = if side == "R" then 1 else -1
				local x = shoulderLocal.X + outward * math.min(spread, R6_SPREAD_LIMIT * scale)
				target = Vector3.new(x, target.Y, target.Z)
			end
			result = PoseRig.aim(rig, side, shoulder, frame * target, frame)
		else
			local out = if side == "R" then LEDGE.PoleOut else -LEDGE.PoleOut
			local pole = frame:VectorToWorldSpace(Vector3.new(out, 0, LEDGE.PoleBack))
			result = PoseRig.twoBone(rig, side, shoulder, frame * target, pole, frame)
		end
		for name, rotation in result do
			overrides[name] = rotation
		end
	end
	return frame, overrides
end

return SurvivorPoseFit
