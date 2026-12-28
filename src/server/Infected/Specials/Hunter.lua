--!strict
--[[
	Hunter — crouch, coil, leap, pin.

	Everything here exists to make one moment fair: the leap. A Hunter that
	pounces silently is a random death; a Hunter that growls, crouches for half a
	second and then crosses a room is a mistake the team can see coming and
	answer. AudioConfig.Infected.HunterIdle plays at the START of the crouch,
	never at the launch — a warning that arrives with the attack is not a warning.

	Pounce damage scales with the distance travelled, the way it does in Left 4
	Dead. That is what stops a Hunter camping a doorway and pouncing the instant
	somebody rounds the corner: the distance is measured from the launch point at
	the moment of CONTACT, so a point-blank pounce earns almost nothing and a leap
	across a warehouse genuinely hurts.

	The pin is answerable three ways, and all three run through SurvivorService
	rather than through this file: a teammate's shove (MeleeService calls
	setPinned(player, nil)), killing the Hunter (onDeath), and the survivor going
	down (incapacitate clears the pin itself). This module polls the pin's owner
	every frame and lets go the instant it is no longer the owner — the counter
	must never depend on this module agreeing to release.

	── THE FLOOR PIN ────────────────────────────────────────────────────────────
	With SurvivorPoseConfig.Hunter.FloorPin on, the pin is drawn the way Left 4
	Dead draws it: the survivor flat on their back (every other client poses
	them that way, see SurvivorPoseController) and the Hunter crouched low over
	their chest, facing their head. The server only moves the HUNTER; the
	survivor's own body stays standing on the server, as it always has.

	That puts the Hunter's root inside the survivor's standing body for the whole
	pin, so for that time the Hunter is in the "Pinner" collision group. Pinner
	passes through survivors, so it cannot shove a body its owner's client is
	simulating (a body pushed from inside creeps across the floor), and still
	collides with Default, so rounds still hit it: BallisticsService lets a
	round through only Debris, Gib and Ghost. Every way a pin ends goes through
	backToStalk, and backToStalk puts the group back on a Hunter that lives
	through it. A Hunter KILLED on the chest keeps Pinner: put back to Infected,
	its corpse would collide with the survivor it is lying inside for the whole
	death clip, where GoreConfig.DeathAnimation plays one, and shove them, and
	GoreService makes every corpse Debris as it falls anyway. VersusService's time
	limit, the one exit that skips backToStalk, puts the group back itself.

	The seat stands on the floor every client lays the survivor on: the floor
	is found with the poser's own ray rules (see readPinFloor), and a new
	reading is eased into rather than jumped to.

	A survivor sitting in a seat (a turret gunner) gets the old ride, group and
	all: their camera and body are the turret's.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local Enums = require(Shared.Enums)
local InfectedConfig = require(Shared.Config.InfectedConfig)
local RaycastUtil = require(Shared.Util.RaycastUtil)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local RigUtil = require(Shared.Util.RigUtil)
local SurvivorPoseConfig = require(Shared.Config.SurvivorPoseConfig)
local Types = require(Shared.Types)

local Support = require(script.Parent.Support)

local DEFINITION = InfectedConfig.Definitions[Enums.Infected.Hunter]
local ATTACK = DEFINITION.attack

local PHASE = table.freeze({
	Stalk = "Stalk", -- the brain drives; we only watch for an opening
	Crouch = "Crouch", -- rooted, growling, telegraphing the leap
	Pounce = "Pounce", -- airborne, looking for contact
	Pin = "Pin", -- riding a survivor, clawing on cooldown
})

-- The tell. Deliberately longer than attack.windup (0.1s, which is the claw's
-- tell, not the leap's): this is the only half second the target has to turn
-- around, and shortening it is the fastest way to make the Hunter feel cheap.
local CROUCH_TIME = 0.55

-- A leap has a useful range band. Below the minimum a Hunter should just walk
-- up and claw; above the maximum the arc flattens into a sprint and the target
-- has ten studs of warning, which reads as a bug rather than as a pounce.
local POUNCE_MIN_RANGE = 16
local POUNCE_MAX_RANGE = 85

-- How it flies (Support, A LEAP THAT LANDS): flat and fast from close by, over
-- people's heads from as far as it goes.
local POUNCE_SPEED = 92
local POUNCE_LEAST = 0.4 -- seconds
local POUNCE_MOST = 0.95
local POUNCE_AHEAD = 0.8 -- how much of where somebody is going it reckons with
local POUNCE_BEND = 50

-- Damage multipliers applied to attack.damage at zero distance and at
-- POUNCE_FULL_DISTANCE. 2x -> 8.5x over 75 studs turns attack.damage 4 into an
-- 8-to-34 spread: a blow, or a third of a survivor's health for crossing a room.
local POUNCE_MIN_MULTIPLIER = 2
local POUNCE_MAX_MULTIPLIER = 8.5
local POUNCE_FULL_DISTANCE = 75

-- Contact radius while airborne. attack.range is the claw's reach and is the
-- right number here too: the pounce lands when the Hunter is close enough to
-- start clawing.
local POUNCE_CONTACT_RADIUS = ATTACK.range

-- The arc test raises the sightline to where the arc is highest before checking
-- the far half, and never by less than this. Two rays, not a swept parabola: a
-- Hunter that refuses to leap through a doorway it could clear is a far smaller
-- problem than one that spends a horde's worth of raycasts.
local ARC_LEAST = 4

local MIN_AIR_TIME = 0.25 -- ignore the floor for this long; we start on it
local MAX_AIR_TIME = 2.5 -- a leap that never lands was a leap into geometry
local MISS_RECOVERY = 1.4 -- the punish window after a whiffed pounce
local SPAWN_SETTLE = 1.0 -- never pounce out of the spawn frame
local RELEASE_RECOVERY = 0.9 -- after being shoved off, before trying again
-- How long its body takes over each, until it may claw (Config/InfectedPoses/Hunter.lua, miss and rise).
local MISS_TAKES = 0.34
local RISE_TAKES = 0.5

local SCAN_INTERVAL = 0.3 -- target re-selection; never per frame
local GROWL_INTERVAL = 4.5 -- the approach vocalisation, on its own clock
--[[ And the same clock, faster, once it is on somebody. A pinned survivor cannot
     free themselves — that is the whole design — so the growl is not flavour, it
     is the only thing that tells a teammate which way to turn, and it has to
     keep saying so for as long as the clawing lasts. ]]
local PIN_GROWL_INTERVAL = 1.4

-- How far a survivor has to be from their nearest teammate to count as fully
-- isolated, and how much that discounts their distance when the Hunter chooses.
-- The Hunter is the game's punishment for wandering off; this is where that
-- lives.
local ISOLATION_FULL = 60
local ISOLATION_BIAS = 0.55

local PIN_CAMERA_IMPULSE = table.freeze({
	position = Vector3.new(0, -0.35, 0.9),
	rotation = Vector3.new(-9, 0, 0),
	decay = 5,
})

--[[ The floor pin's numbers: on or off, the blend, how often the floor is
     looked for again, and the collision group and the one it goes back to. ]]
local FLOOR_PIN = SurvivorPoseConfig.Hunter

--[[ How long the seat takes to settle onto a new floor reading, in seconds.
     A survivor shoved across a step edge, or pinned on a lift, used to have
     the Hunter drop the whole step in one frame, with Pinner's Default
     collision then pushing against the CFrame. Smoothstepped, and well under
     Hunter.FloorRecheck, so each ease ends before the next reading. ]]
local PIN_FLOOR_EASE = 0.15

--[[
	The floor ray, cast by the rules the poser casts its own floor ray by
	(Effects/SurvivorPoseFit rebuildParams and floorY), so the seat lands on
	the floor every client lays the survivor on:
	  * as a survivor's body collides (CollisionGroup "Survivor", collidable
	    parts only), so a pickup at their feet or a trigger or puzzle zone is
	    never the floor, as it was through RaycastUtil.groundAt's shared
	    params (CanCollide ignored), and neither is a gib or this Hunter;
	  * through every survivor, the victim included, the horde folder and the
	    Studio pose lineup's folder, as the poser looks through them;
	  * through terrain water, onto the bed a survivor stands on, as the
	    poser's ray now does too;
	  * as long as the poser's: standing height plus Fit.FloorRayExtra times
	    the survivor's scale. With a fixed 3 studs past the feet of its own,
	    the two used to disagree when the floor sat between 2.5 times the
	    survivor's scale and 3 studs under their feet (a pounce in mid-air,
	    mostly): the poser found nothing and laid the body level with the
	    feet, while the Hunter sat up to 1.2 studs lower.
	Cast from the victim's root straight down: a ceiling or a shelf over their
	head is never read as the floor. One params object and one list for every
	Hunter, refilled at each reading (every FloorRecheck of a pin, so the list
	is never stale for long and never allocated per frame).
]]
local pinFloorParams = RaycastParams.new()
pinFloorParams.FilterType = Enum.RaycastFilterType.Exclude
pinFloorParams.CollisionGroup = "Survivor"
pinFloorParams.RespectCanCollide = true
pinFloorParams.IgnoreWater = true
local pinFloorIgnore: { Instance } = {}

--[[ The folders that ray looks through, by name: the horde, and the Studio
     pose lineup (absent everywhere but a Studio test that built one). ]]
local PIN_FLOOR_SKIP = table.freeze({ "Infected", SurvivorPoseConfig.Lineup.Folder })

type State = {
	phase: string,
	phaseTime: number,
	readyAt: number,
	nextScan: number,
	nextGrowl: number,
	nextClaw: number,
	target: Player?, -- who this Hunter would pounce, if it gets the chance
	chase: Player?, -- who it walks at meanwhile; not always the same player
	victim: Player?,
	launchFrom: Vector3,
	airTime: number,
	flight: number, -- how long this leap takes
	over: Vector3, -- and the way it goes over the ground
	ignore: { Instance },
	floorPin: boolean, -- this pin is a floor pin (decided once, when it lands)
	pinFloorY: number, -- the floor the seat stands on this frame (eased)
	pinFloorFrom: number, -- where the ease onto the latest reading started
	pinFloorTo: number, -- the latest floor reading under the victim
	pinFloorEaseAt: number, -- when that ease started
	pinFloorAt: number, -- when that floor is looked for again
	pinStand: number, -- the victim's standing height, root over floor
	pinFrom: Vector3, -- where the victim's root was when the pin began
	pinSince: number, -- when the pin began, for the Studio log
	dying: boolean, -- onDeath is letting go: the corpse keeps Pinner (endFloorPin)
	room: Support.Room,
}

-- Weak keys: a Hunter that is despawned rather than killed never reaches
-- onDeath, and a strong table here would hold its model alive forever.
local states = (setmetatable({}, { __mode = "k" }) :: any) :: { [Model]: State }

local function ensure(model: Model): State
	local state = states[model]
	if not state then
		state = {
			phase = PHASE.Stalk,
			phaseTime = 0,
			readyAt = os.clock() + SPAWN_SETTLE,
			nextScan = 0,
			nextGrowl = 0,
			nextClaw = 0,
			target = nil,
			chase = nil,
			victim = nil,
			launchFrom = Vector3.zero,
			airTime = 0,
			flight = 0,
			over = Vector3.zero,
			-- Reused for every sight test this Hunter ever runs, so the pounce
			-- check costs no allocation at all.
			ignore = { model },
			floorPin = false,
			pinFloorY = 0,
			pinFloorFrom = 0,
			pinFloorTo = 0,
			pinFloorEaseAt = 0,
			pinFloorAt = 0,
			pinStand = 3,
			pinFrom = Vector3.zero,
			pinSince = 0,
			dying = false,
			room = Support.newRoom(),
		}
		states[model] = state
	end
	return state
end

--[[ Studio only, and only while SurvivorPoseConfig.Flags.StudioLog is on: the
     two lines that let a tester check a floor pin without a tape measure. ]]
local function studioLog(message: string)
	if SurvivorPoseConfig.Flags.StudioLog and RunService:IsStudio() then
		print("[Hunter] " .. message)
	end
end

--[[ Where a riding Hunter goes: above the victim's chest, in front of them,
     looking down at their feet. The ride from before the floor pin, kept to the
     stud: it is still what a seated survivor gets, what the floor pin blends
     out of, and what the Studio lineup shows beside it (Round/PoseLineup reads
     it through Hunter.ridePose rather than keeping a copy that could drift). ]]
local function ridePose(victim: CFrame): CFrame
	return CFrame.lookAt(
		victim.Position + Vector3.new(0, 1.1, 0) + victim.LookVector * 1.2,
		victim.Position - Vector3.new(0, 1, 0)
	)
end

--[[
	The floor under a pinned survivor, for the floor seat: pinFloorParams' ray
	(see there) from their root straight down, standing height plus
	Fit.FloorRayExtra times their scale long, exactly the poser's. When nothing
	is found, a standing survivor's feet are where the floor would be. Never
	more than Fit.PitDepth (times their scale) under those feet, the same floor
	over a hole that the poser's SurvivorPoseFit.floorY lays the body on, so
	the Hunter never sits lower than the chest it is meant to be on.
]]
local function readPinFloor(state: State, character: Model, victimRoot: BasePart): number
	table.clear(pinFloorIgnore)
	table.insert(pinFloorIgnore, character)
	for _, player in Players:GetPlayers() do
		local body = player.Character
		if body and body ~= character then
			table.insert(pinFloorIgnore, body)
		end
	end
	for _, name in PIN_FLOOR_SKIP do
		local folder = Workspace:FindFirstChild(name)
		if folder then
			table.insert(pinFloorIgnore, folder)
		end
	end
	pinFloorParams.FilterDescendantsInstances = pinFloorIgnore

	-- A survivor's scale, as PoseRig takes it: standing height over the standard 3.
	local fit = SurvivorPoseConfig.Fit
	local scale = state.pinStand / 3
	local origin = victimRoot.Position
	local hit = Workspace:Raycast(
		origin,
		Vector3.new(0, -(state.pinStand + fit.FloorRayExtra * scale), 0),
		pinFloorParams
	)
	local standing = origin.Y - state.pinStand
	local floorY = if hit then hit.Position.Y else standing
	return math.max(floorY, standing - fit.PitDepth * scale)
end

--[[ Whether a survivor counts as seated, by every sign the game has: the
     server's own SeatPart (authoritative here, though it never replicates),
     Humanoid.Sit, and the turret's FL_ManningTurret. The poser and the low
     camera gate on the last two (Humanoid.SeatPart is nil on every other
     client), so asking all three keeps this file from floor-pinning a body
     the clients still draw standing. ]]
local function isSeated(victim: Player, humanoid: Humanoid): boolean
	return humanoid.SeatPart ~= nil
		or humanoid.Sit
		or Attributes.get(victim, Attributes.Player.ManningTurret, false) == true
end

--[[
	Starts a floor pin, when this pin should be one: the switch is on and the
	survivor is not sitting in anything. Decided once, here, and kept for the
	whole pin, so the Hunter never swaps between the floor and the ride halfway
	through one.

	The group goes on last and only if it took. A floor pin without it would be
	worse than the old ride, not better: the Hunter's one colliding part would
	sit inside the survivor's chest and push on it every frame. So if Roblox
	refuses the group (it is registered at boot, so it should not), this pin is
	the old ride instead, and the Studio log says why.

	The first floor reading is taken as it is (the 0.3 s blend out of the ride
	is the arrival); only later readings are eased into.
]]
local function beginFloorPin(
	model: Model,
	state: State,
	victim: Player,
	character: Model,
	victimRoot: BasePart
)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	state.floorPin = false
	if not FLOOR_PIN.FloorPin or not humanoid then
		return
	end
	if isSeated(victim, humanoid) then
		studioLog(
			string.format("pin on %s rides as before: they are seated, so there is no floor pin", victim.Name)
		)
		return
	end

	state.pinStand = SurvivorPoseConfig.standHeight(character)
	state.pinFloorAt = os.clock() + FLOOR_PIN.FloorRecheck
	local floorY = readPinFloor(state, character, victimRoot)
	state.pinFloorY = floorY
	state.pinFloorFrom = floorY
	state.pinFloorTo = floorY
	state.pinFloorEaseAt = 0
	state.pinFrom = victimRoot.Position
	state.pinSince = os.clock()

	local ok, err = pcall(RigUtil.setCollisionGroup, model, FLOOR_PIN.Group)
	if not ok then
		studioLog(
			string.format(
				"floor pin on %s skipped: the %q collision group was refused (%s), so this pin rides as before",
				character.Name,
				FLOOR_PIN.Group,
				tostring(err)
			)
		)
		return
	end
	state.floorPin = true
	studioLog(
		string.format(
			"floor pin on %s: floor at Y %.2f, standing height %.2f, the Hunter is in %q",
			character.Name,
			state.pinFloorY,
			state.pinStand,
			FLOOR_PIN.Group
		)
	)
end

--[[
	Puts the Hunter's collision group back, if a floor pin changed it. Called by
	backToStalk, which every way out of a pin goes through: shoved off, shot
	off, staggered, the survivor going down, the Hunter despawned, and the
	round's reset despawning the board.

	Except when the Hunter is DYING (onDeath sets state.dying before it lets
	go). Its corpse is still lying inside the survivor's standing body, and
	where the death clip is switched on GoreService holds it for that, up to
	GoreConfig's MaxHold of 1.1 s, before it ragdolls it and makes it Debris. Put
	back to Infected for that hold, it collided with the freed survivor and
	shoved them (the review measured 0.43 studs of overlap with the HRP).
	Left in Pinner it passes through survivors and every other body, is still
	stopped by the floor, and still stops a round, as an Infected corpse does
	during the hold; and Debris replaces it on every corpse GoreService takes.

	Asked of the root's group rather than of the pin's own flag, so it only ever
	undoes its own change and never stamps "Infected" over a group something
	else has since given the body.

	The Studio log says how far the survivor's root moved while it was pinned:
	the drift the group exists to stop, measured across the floor.
]]
local function endFloorPin(model: Model, state: State)
	local wasFloorPin = state.floorPin
	state.floorPin = false
	local root = RigUtil.getRoot(model)
	if not root or root.CollisionGroup ~= FLOOR_PIN.Group then
		return
	end
	local ok: boolean, err: any = true, nil
	if not state.dying then
		ok, err = pcall(RigUtil.setCollisionGroup, model, FLOOR_PIN.RestoreGroup)
	end

	if not wasFloorPin then
		return
	end
	local where
	if state.dying then
		where = string.format(
			"dead, and its corpse stays in %q until GoreService makes it Debris",
			FLOOR_PIN.Group
		)
	elseif ok then
		where = string.format("back in %q", FLOOR_PIN.RestoreGroup)
	else
		where = string.format("STILL in %q (%s)", FLOOR_PIN.Group, tostring(err))
	end
	local victim = state.victim
	local character = if victim then victim.Character else nil
	local victimRoot = if character then RigUtil.getRoot(character) else nil
	local moved = "has no body any more"
	if victimRoot then
		local delta = victimRoot.Position - state.pinFrom
		moved = string.format("moved %.2f studs across the floor", Vector3.new(delta.X, 0, delta.Z).Magnitude)
	end
	studioLog(
		string.format(
			"floor pin on %s over after %.1f s: the survivor %s; the Hunter is %s",
			if victim then victim.Name else "its victim",
			os.clock() - state.pinSince,
			moved,
			where
		)
	)
end

local function isPinnable(survivors: any, player: Player): boolean
	local state = survivors:getState(player)
	return state == Enums.SurvivorState.Healthy or state == Enums.SurvivorState.Hurt
end

--[[
	Picks two survivors: the one worth pouncing, and the one to walk at.

	They differ when everybody who could be pinned is already down or already
	held — a Hunter with no pounce target still has to go and claw somebody,
	rather than standing in a corridor doing nothing while the team bleeds out.

	The pounce choice is the nearest pinnable survivor DISCOUNTED by how far they
	have strayed from the rest of the team: the Hunter is the game's punishment
	for walking alone, and this is where that lives. Runs on SCAN_INTERVAL.
]]
local function pickTarget(model: Model, root: BasePart): (Player?, Player?)
	local survivors: any = Registry.find("SurvivorService")
	if not survivors then
		return nil, nil
	end

	local candidates = survivors:getAliveSurvivors()
	local origin = root.Position
	local best: Player? = nil
	local bestScore = math.huge
	local nearest: Player? = nil
	local nearestDistance = math.huge

	for _, player in candidates do
		local character = player.Character
		local victimRoot = if character then RigUtil.getRoot(character) else nil
		if not victimRoot then
			continue
		end

		local range = (victimRoot.Position - origin).Magnitude
		if range < nearestDistance then
			nearestDistance = range
			nearest = player
		end

		if not isPinnable(survivors, player) then
			continue
		end

		local distance = range
		if distance > DEFINITION.sightRange then
			continue
		end

		-- Distance to their nearest teammate, which is the whole isolation read.
		-- Shared with the Jockey and the Tongue: see Support.isolationOf.
		local isolation = Support.isolationOf(candidates, player, victimRoot.Position, ISOLATION_FULL)

		local lonely = math.clamp(isolation / ISOLATION_FULL, 0, 1)
		--[[ And a penalty for somebody another special has already committed to.
		     Two Hunters on one survivor is one pin and one wasted Hunter; the
		     bias is what sends the second one at the person nobody is covering.
		     See Support.claimBias. ]]
		local score = distance
			* (1 - ISOLATION_BIAS * lonely)
			* Support.claimBias(model, player)
			-- And a survivor who cannot see the crouch. See Support.blindBias.
			* Support.blindBias(survivors, player)
		if score < bestScore then
			bestScore = score
			best = player
		end
	end

	return best, nearest
end

local function targetRootOf(player: Player?): BasePart?
	if not player then
		return nil
	end
	local character = player.Character
	if not character or not character.Parent then
		return nil
	end
	return RigUtil.getRoot(character)
end

--[[ Hands the Hunter back to the brain. Every exit from a scripted phase goes
     through here so there is exactly one place that can forget to resume, and
     so it is also the one place a floor pin's collision group is put back
     (before the victim is forgotten: the Studio log names them). ]]
local function backToStalk(model: Model, brain: any, state: State, delay: number, keepSpeed: boolean?)
	endFloorPin(model, state)
	state.phase = PHASE.Stalk
	state.phaseTime = 0
	state.airTime = 0
	state.victim = nil
	state.readyAt = os.clock() + delay
	-- Whatever this Hunter was going for, it is not going for it now.
	Support.unclaim(model)

	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.JumpPower = DEFINITION.jumpPower -- a leap has its own (Support.leap)
		if not keepSpeed then
			humanoid.WalkSpeed = DEFINITION.runSpeed
		end
	end
	Support.resumeBrain(brain)
end

local function releaseVictim(model: Model, brain: any, state: State, delay: number, keepSpeed: boolean?)
	local victim = state.victim
	if victim then
		local survivors: any = Registry.find("SurvivorService")
		if survivors and Support.stillPinnedBy(survivors, victim, model) then
			survivors:setPinned(victim, nil)
		end
	end
	backToStalk(model, brain, state, delay, keepSpeed)
end

local function pounceDamage(model: Model, travelled: number): number
	local reach = math.clamp(travelled / POUNCE_FULL_DISTANCE, 0, 1)
	local multiplier = POUNCE_MIN_MULTIPLIER + (POUNCE_MAX_MULTIPLIER - POUNCE_MIN_MULTIPLIER) * reach
	--[[ Scaled for an elite body, on top of the distance ramp. A special's
	     scripted attacks do not go through the brain's claw, which is the only
	     place the multiplier is applied automatically — so every one of them has
	     to ask. See Support.eliteOf. ]]
	return Support.scaledDamage(model, ATTACK.damage) * multiplier
end

local function claw(
	model: Model,
	root: BasePart,
	victimCharacter: Model,
	victimRoot: BasePart,
	amount: number
)
	local damageService: any = Registry.find("DamageService")
	if not damageService then
		return
	end

	local delta = victimRoot.Position - root.Position
	local distance = delta.Magnitude
	local direction = if distance > 0.05 then delta.Unit else Vector3.yAxis

	damageService:applyDamage(
		victimCharacter,
		amount,
		Types.newDamageContext({
			attackerModel = model,
			damageType = Enums.DamageType.Special,
			region = Enums.HitRegion.Torso,
			hitPosition = victimRoot.Position,
			hitNormal = -direction,
			direction = direction,
			distance = distance,
		})
	)
end

-- ─── phases ──────────────────────────────────────────────────────────────────

local function beginCrouch(
	model: Model,
	brain: any,
	state: State,
	root: BasePart,
	targetRoot: BasePart,
	dt: number
)
	Support.pauseBrain(brain)
	Support.telegraph(brain, CROUCH_TIME)
	Support.act(brain, "crouch", CROUCH_TIME)

	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid then
		-- Rooted for the whole tell. A Hunter that keeps closing while it growls
		-- gives the target a warning it cannot act on.
		humanoid.WalkSpeed = 0
	end

	Support.faceTowards(brain, root, targetRoot.Position, dt)
	Support.playSound("HunterIdle", root)

	state.phase = PHASE.Crouch
	state.phaseTime = 0
end

local function flightTo(root: BasePart, at: Vector3): number
	return Support.flightOver(root.Position, at, POUNCE_SPEED, POUNCE_LEAST, POUNCE_MOST)
end

local function launch(
	model: Model,
	brain: any,
	state: State,
	root: BasePart,
	targetRoot: BasePart,
	dt: number
)
	local at = Support.aheadOf(targetRoot, flightTo(root, targetRoot.Position), POUNCE_AHEAD)
	local flight = flightTo(root, at)

	Support.faceTowards(brain, root, at, dt)
	state.over = Support.leap(model:FindFirstChildOfClass("Humanoid"), root, at, flight)
	state.flight = flight
	Support.playSound("HunterPounce", root)
	-- Still up in the air, reaching: landing on somebody or on the floor lowers them.
	Support.telegraph(brain, MAX_AIR_TIME)
	Support.act(brain, "leap", string.format("%.2f", flight))

	state.phase = PHASE.Pounce
	state.phaseTime = 0
	state.airTime = 0
	state.launchFrom = root.Position
end

local function land(model: Model, brain: any, state: State, root: BasePart, player: Player, travelled: number)
	local survivors: any = Registry.find("SurvivorService")
	local character = player.Character
	local victimRoot = targetRootOf(player)
	if not survivors or not character or not victimRoot then
		backToStalk(model, brain, state, MISS_RECOVERY)
		return
	end

	local damage = pounceDamage(model, travelled)

	-- setPinned refuses anyone who is not upright. Somebody who went down while
	-- the Hunter was in the air still eats the landing; they just are not pinned,
	-- which is correct — a pin on a downed survivor is unanswerable.
	local pinned = survivors:setPinned(player, model, Enums.Infected.Hunter) == true
	claw(model, root, character, victimRoot, damage)

	if not pinned then
		backToStalk(model, brain, state, MISS_RECOVERY)
		Support.act(brain, "miss")
		Support.rest(brain, MISS_TAKES)
		return
	end

	Remotes.Event.CameraImpulse:FireClient(player, PIN_CAMERA_IMPULSE)
	Support.telegraph(brain, 0)
	Support.act(brain, "pin")

	state.phase = PHASE.Pin
	state.phaseTime = 0
	state.victim = player
	local now = os.clock()
	state.nextClaw = now + ATTACK.cooldown
	-- The pounce shriek counts as the first one; reusing the approach clock keeps
	-- one Hunter to one voice, since it can never be stalking and pinning at once.
	state.nextGrowl = now + PIN_GROWL_INTERVAL
	beginFloorPin(model, state, player, character, victimRoot)
end

local function stepStalk(model: Model, brain: any, state: State, root: BasePart, dt: number, now: number)
	if now >= state.nextScan then
		state.nextScan = now + SCAN_INTERVAL
		local pounceable, nearest = pickTarget(model, root)
		state.target = pounceable
		state.chase = pounceable or nearest
		local chase = state.chase
		Support.setBrainTarget(brain, if chase then chase.Character else nil)
		--[[ Renewed on every scan while this Hunter is still going for them, so
		     the claim tracks the truth rather than a decision made once. A Hunter
		     that loses its target claims nobody, which is what frees the survivor
		     for whichever special is actually in a position to reach them. ]]
		Support.claim(model, pounceable)
	end

	local target = state.target
	local targetRoot = targetRootOf(target)
	if not target or not targetRoot then
		Support.deny(brain, if now < state.readyAt then "NotYet" else "Nobody")
		return
	end

	local distance = (targetRoot.Position - root.Position).Magnitude

	-- The approach growl. It is on its own clock rather than tied to the crouch
	-- so a Hunter circling the team is audible before it ever commits.
	if now >= state.nextGrowl and distance <= DEFINITION.sightRange then
		state.nextGrowl = now + GROWL_INTERVAL
		Support.playSound("HunterIdle", root)
	end

	if now < state.readyAt then
		Support.deny(brain, "NotYet")
		return
	end
	if distance > POUNCE_MAX_RANGE then
		Support.deny(brain, "Nobody")
		return
	end

	local character = target.Character
	if not character then
		return
	end

	-- Both asked as the body that will be in the air, which a shot-out window
	-- still stops: see RaycastUtil.hasLineOfSight.
	state.ignore[2] = character
	local visible = RaycastUtil.hasLineOfSight(root.Position, targetRoot.Position, state.ignore, "Infected")
	state.ignore[2] = nil
	if
		not visible
		or not Support.hasClearArc(
			state.ignore,
			root.Position,
			targetRoot.Position,
			character,
			math.max(Support.apexOf(flightTo(root, targetRoot.Position)), ARC_LEAST),
			"Infected"
		)
	then
		Support.deny(brain, "NoWay")
		return
	end

	if
		(distance < POUNCE_MIN_RANGE or state.room.backing)
		and not Support.makeRoom(
			model,
			brain,
			state.room,
			root,
			targetRoot,
			distance,
			POUNCE_MIN_RANGE,
			DEFINITION.walkSpeed,
			dt
		)
	then
		return
	end

	beginCrouch(model, brain, state, root, targetRoot, dt)
end

local function stepCrouch(model: Model, brain: any, state: State, root: BasePart, dt: number)
	local targetRoot = targetRootOf(state.target)
	if not targetRoot then
		backToStalk(model, brain, state, 0.4)
		return
	end

	-- Tracking during the crouch is what makes strafing away a real answer: the
	-- Hunter can turn, but turnSpeed decides how much of the dodge it keeps up
	-- with, and the leap itself commits to whatever it is facing.
	Support.faceTowards(brain, root, targetRoot.Position, dt)

	if state.phaseTime >= CROUCH_TIME then
		launch(model, brain, state, root, targetRoot, dt)
	end
end

local function stepFlight(model: Model, brain: any, state: State, root: BasePart, dt: number)
	state.airTime += dt
	local left = state.flight - state.airTime
	state.over = Support.bendLeap(root, targetRootOf(state.target), state.over, left, POUNCE_BEND, dt)

	local survivors: any = Registry.find("SurvivorService")
	if survivors then
		local position = root.Position
		for _, player in survivors:getAliveSurvivors() do
			local victimRoot = targetRootOf(player)
			if victimRoot and (victimRoot.Position - position).Magnitude <= POUNCE_CONTACT_RADIUS then
				land(model, brain, state, root, player, (position - state.launchFrom).Magnitude)
				return
			end
		end
	end

	if state.airTime < MIN_AIR_TIME then
		return
	end

	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local landed = humanoid ~= nil and humanoid.FloorMaterial ~= Enum.Material.Air
	if landed or state.airTime >= MAX_AIR_TIME then
		-- A missed pounce is the whole reason the tell exists. The recovery is
		-- long enough to shoot a Hunter that guessed wrong.
		backToStalk(model, brain, state, MISS_RECOVERY)
		Support.act(brain, "miss")
		Support.rest(brain, MISS_TAKES)
	end
end

local function stepPin(model: Model, brain: any, state: State, root: BasePart, now: number)
	local victim = state.victim
	local survivors: any = Registry.find("SurvivorService")
	if not victim or not survivors then
		releaseVictim(model, brain, state, RELEASE_RECOVERY)
		Support.act(brain, "rise")
		Support.rest(brain, RISE_TAKES)
		return
	end

	local character = victim.Character
	local victimRoot = targetRootOf(victim)
	if not character or not victimRoot or not Support.stillPinnedBy(survivors, victim, model) then
		-- Shoved off, shot off, or the survivor went down. All three are
		-- answers, and all three end here.
		releaseVictim(model, brain, state, RELEASE_RECOVERY)
		Support.act(brain, "rise")
		Support.rest(brain, RISE_TAKES)
		return
	end

	--[[ A floor pin never runs without its group. Something put the group back
	     under it: VersusService's _disarm does at the ability's time limit, and
	     a player who re-arms that body resumes this same pin. The Hunter's root
	     would then sit inside the survivor's chest colliding with it, which is
	     worse than the old ride, so the rest of this pin rides, exactly as a
	     pin whose group was refused at the start does. ]]
	if state.floorPin and root.CollisionGroup ~= FLOOR_PIN.Group then
		state.floorPin = false
		studioLog(
			string.format(
				"floor pin on %s rides from here: the Hunter was put back in %q mid-pin",
				victim.Name,
				root.CollisionGroup
			)
		)
	end

	-- Ride the victim. Driving the Hunter's CFrame rather than the survivor's
	-- keeps every position the client sees for its own character honest.
	local riding = ridePose(victimRoot.CFrame)
	if state.floorPin then
		--[[ Down onto the chest of a survivor every other client draws lying on
		     their back, out of the ride over Hunter.Blend: the same 0.3 s the
		     poser takes to lay them down, so the two arrive together. The
		     floor is looked for again every FloorRecheck, for a pin on a slope
		     or a step that the survivor shuffles along, and the seat eases
		     onto a new reading over PIN_FLOOR_EASE instead of dropping onto
		     it in one frame. ]]
		if now >= state.pinFloorAt then
			state.pinFloorAt = now + FLOOR_PIN.FloorRecheck
			state.pinStand = SurvivorPoseConfig.standHeight(character)
			local reading = readPinFloor(state, character, victimRoot)
			if reading ~= state.pinFloorTo then
				--[[ Said only when the poser would lay the body down again
				     too (it refits on a floor change over RefitFloor). ]]
				if math.abs(reading - state.pinFloorTo) > SurvivorPoseConfig.Fit.RefitFloor then
					studioLog(
						string.format(
							"floor pin on %s: the floor moved from Y %.2f to %.2f; the seat eases onto it over %g s",
							victim.Name,
							state.pinFloorTo,
							reading,
							PIN_FLOOR_EASE
						)
					)
				end
				state.pinFloorFrom = state.pinFloorY
				state.pinFloorTo = reading
				state.pinFloorEaseAt = now
			end
		end
		local e = math.clamp((now - state.pinFloorEaseAt) / PIN_FLOOR_EASE, 0, 1)
		state.pinFloorY = state.pinFloorFrom + (state.pinFloorTo - state.pinFloorFrom) * e * e * (3 - 2 * e)
		local seat = SurvivorPoseConfig.hunterSeat(victimRoot.CFrame, state.pinFloorY, state.pinStand / 3)
		local a = math.clamp(state.phaseTime / FLOOR_PIN.Blend, 0, 1)
		root.CFrame = riding:Lerp(seat, a * a * (3 - 2 * a))
	else
		root.CFrame = riding
	end
	root.AssemblyLinearVelocity = Vector3.zero
	Support.ride(brain)

	if now >= state.nextGrowl then
		state.nextGrowl = now + PIN_GROWL_INTERVAL
		Support.playSound("HunterClaw", root)
	end

	if now >= state.nextClaw then
		state.nextClaw = now + ATTACK.cooldown
		-- Said again at every blow: that is the beat its claws come down on.
		Support.act(brain, "pin")
		claw(model, root, character, victimRoot, Support.scaledDamage(model, ATTACK.damage))
	end
end

-- ─── module surface ──────────────────────────────────────────────────────────

local Hunter = {}

function Hunter.onSpawn(model: Model, brain: any)
	local state = ensure(model)
	state.ignore[1] = model

	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.WalkSpeed = DEFINITION.runSpeed
	end

	local root = RigUtil.getRoot(model)
	if root then
		Support.playSound("HunterIdle", root)
		-- The spawn growl counts as this Hunter's first one; without this the
		-- approach clock fires again on the very next frame.
		state.nextGrowl = os.clock() + GROWL_INTERVAL
	end
	Support.setBrainTarget(brain, nil)
end

function Hunter.onUpdate(model: Model, brain: any, dt: number)
	local state = states[model] or ensure(model)
	local root = RigUtil.getRoot(model)
	if not root then
		return
	end

	local now = os.clock()
	state.phaseTime += dt

	if state.phase ~= PHASE.Stalk and Support.isStaggered(brain) then
		releaseVictim(model, brain, state, RELEASE_RECOVERY, true)
		return
	end

	if state.phase == PHASE.Pin then
		stepPin(model, brain, state, root, now)
	elseif state.phase == PHASE.Pounce then
		stepFlight(model, brain, state, root, dt)
	elseif state.phase == PHASE.Crouch then
		stepCrouch(model, brain, state, root, dt)
	else
		stepStalk(model, brain, state, root, dt, now)
		Support.keepRoom(model, brain, state.room, state.phase == PHASE.Stalk, dt)
	end
end

--[[ Let go, unclaim, forget: what a death and a quiet removal both do.
     `dying` is the one difference, and it only reaches a floor pin's group:
     a corpse keeps Pinner until GoreService makes it Debris (see
     endFloorPin), and a despawned body, destroyed straight after, is put back
     to Infected like any other way out. ]]
local function letGo(model: Model, brain: any, dying: boolean)
	local state = states[model]
	if not state then
		return
	end
	state.dying = dying
	-- Releasing here is belt-and-braces: SurvivorService drops a pin whose owner
	-- stops being alive on its own heartbeat. Doing it now means the survivor is
	-- free on the frame the Hunter dies rather than on the next one.
	releaseVictim(model, brain, state, 0)
	Support.unclaim(model)
	states[model] = nil
end

function Hunter.onDeath(model: Model, brain: any, _ctx: any)
	letGo(model, brain, true)
end

--[[ A quiet removal releases the victim exactly as a death does, with no
     corpse to leave behind. See InfectedService:despawn for why the hook
     exists. ]]
function Hunter.onDespawn(model: Model, brain: any)
	letGo(model, brain, false)
end

--[[ The ride's CFrame for a victim's root CFrame, for the Studio lineup
     (Round/PoseLineup), which stands a Hunter exactly where this file would. ]]
Hunter.ridePose = ridePose

return Hunter
