--!strict
--[[
	Charger — winds up, commits, and cannot change its mind.

	The charge is a contract with the player: you get a bellow and a visible
	wind-up in which it turns after you, it corrects its course for the first
	STEER_FOR of a second, and from that moment it is a 52 stud/second object
	travelling in a straight line. Dodging it is one of the best things a survivor
	does in this game, and every rule below exists to protect that moment.

	  * It walks heavily and it charges fast. The two used to be the one speed, so it
	    came at a run from wherever it was, was inside the shortest charge before it was
	    allowed one, and clawed: most of them never charged at all.
	  * The tell comes first. ChargerCharge plays at the START of the wind-up, not
	    at the launch — a warning that arrives with the attack is not a warning.
	  * It charges at where somebody will be, not at where they stood. Aimed at the
	    spot and never corrected it hit nobody who was walking, which is everybody:
	    three charges in four went past, and players said it "does nothing". Now
	    only stepping aside late gets out of its way, and that always does: after
	    STEER_FOR the heading is frozen.
	  * A miss is punished. The charge overshoots to the end of its lane and the
	    Charger then stands there, stopped and doing nothing, for MISS_RECOVERY.
	    That window is the reward for reading the tell.

	The first survivor in the lane is carried; everyone else is thrown clear
	rather than collected, because a charge that pins the whole team is a wipe
	rather than a threat. The carry ends against the first wall, which is where
	the damage actually is: the slam, and then a pummel on attack.cooldown until
	somebody answers it.

	The pin runs through SurvivorService like every other pin, so a teammate's
	shove frees the victim and staggers the Charger — stumbleResistance 0.7 makes
	that stagger short, which is the Charger's compensation for being so easy to
	sidestep. This module polls the pin's owner every tick and lets go the instant
	it stops being the owner: the counter never depends on the Charger agreeing.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Enums = require(Shared.Enums)
local InfectedConfig = require(Shared.Config.InfectedConfig)
local RaycastUtil = require(Shared.Util.RaycastUtil)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local RigUtil = require(Shared.Util.RigUtil)

local Support = require(script.Parent.Support)

local DEFINITION = InfectedConfig.Definitions[Enums.Infected.Charger]
local ATTACK = DEFINITION.attack

local PHASE = table.freeze({
	Stalk = "Stalk", -- the brain drives; we only look for a lane
	WindUp = "WindUp", -- rooted, bellowing, turning after them
	Charge = "Charge", -- committed: a short correction, and then straight
	Pummel = "Pummel", -- a victim is on the floor and being hit on cooldown
	Recover = "Recover", -- stopped and vulnerable, whether it hit or missed
})

-- The tell. Long enough to hear, turn, and step out of the lane; it is the
-- single most important number in the file. attack.windup (0.3) is the pummel's
-- tell and is far too short to dodge a charge from.
local WINDUP_TIME = 0.7

-- Range band. Inside the minimum there is no lane to run and the brain's ordinary
-- swing is the right attack; past the maximum the charge expires before it
-- arrives and the team gets a free 500-health target walking in a straight line.
-- A charge covers 120, and whoever it is for walks on during the wind-up.
local CHARGE_MIN_RANGE = 10
local CHARGE_MAX_RANGE = 105
local CHARGE_SPEED = DEFINITION.chargeSpeed or DEFINITION.runSpeed

-- The lane. Time and distance both cap it, so a charge into open ground ends on
-- the clock and a charge downhill ends on the odometer.
local CHARGE_MAX_TIME = 3.0
local CHARGE_MAX_DISTANCE = 120
local CHARGE_LOOKAHEAD = 40 -- how far ahead the move order is re-issued
-- And with somebody in its arms no further than this from where it took them: near enough for a friend to be there in
-- two or three seconds. To the end of its lane it was a hundred studs, and three in four were on the floor before
-- anybody came.
local CARRY_MOST = 42

--[[ The lane, for scoring a charge before committing to one. Half-width is the
     body plus a little, because a survivor clipped at the edge is still thrown;
     the overrun is there because the charge does not stop at the target and
     anybody standing just behind them is in it too. LANE_BONUS is how much each
     extra body discounts the distance — 0.35 makes a two-body lane worth about a
     third further to walk to, which is a preference rather than an obsession. ]]
local LANE_HALF_WIDTH = 7
local LANE_OVERRUN = 30
local LANE_BONUS = 0.35
-- attack.range is the reach of the arm doing the collecting, which is exactly
-- what the lane is: anybody inside it is hit, anybody outside it watched it pass.
local LANE_RADIUS = ATTACK.range
--[[ And not all round it. A charge takes who is before it: as far to either side of its line
     as the arm goes, nobody it has already passed, and nobody a storey up or down. A jump is
     no way out of it. Whoever is left is asked once more whether a wall is in between. ]]
local LANE_SIDE = 5
local LANE_BEHIND = 1
local LANE_HEIGHT = 6

-- Everyone who is not the first survivor hit gets thrown out of the way. Lower
-- than the Tank's swing on purpose — this is a body-check in passing, not the
-- game's biggest melee attack.
local KNOCK_SPEED = 46
local KNOCK_LIFT = 22
-- The server has to own a victim's physics for a throw or a carry to survive
-- their own simulation. Kept as short as it can be: a character that stays
-- server-simulated feels laggy to play.
local OWNERSHIP_RESTORE_TIME = 0.8

-- Where a carried survivor rides: off the ground, in front, in the way. -Z is
-- forward in object space, so this is the arm's length ahead of the chest.
local CARRY_OFFSET = CFrame.new(0, 0.6, -3.4)

--[[
	── WHAT STOPPED IT DECIDES WHAT IT COSTS ───────────────────────────────────
	A charge ends one of two ways, and until now both paid the same.

	`blocked` is a wall: the stall check or the forward probe, a body driven into
	brick at forty-four studs a second. `spent` is the lane running out — three
	seconds or a hundred and twenty studs of open ground, and the Charger simply
	stops running with somebody still in its arms. Charging those identically
	flattens the map, which is the one thing this creature is supposed to make
	you read: a corridor is where a Charger is terrifying and a plaza is where
	you fight it, and that was true of the DODGE and not of the consequence.

	So the wall is the full two times, and running out of lane is well under it —
	a put-down rather than an impact. It changes nothing for a team that dodges
	and everything for a team choosing where to stand.
]]
-- Twice attack.damage against a wall — the
-- carry itself deals nothing, so this is the whole cost of being collected, and
-- it is survivable from full health on purpose.
local SLAM_MULTIPLIER = 2.0
--[[ And what it is worth with nothing to hit. Not a third of the wall's, which
     would make an open-ground carry free and the whole phase a formality: it is
     still being carried off and put on the floor away from the team, and the
     pummel that follows is identical. It is the IMPACT that is missing, so it is
     the impact's share that goes. ]]
local SLAM_OPEN_MULTIPLIER = 1.1

-- Wall detection. The forward probe covers the ground about to be crossed plus a
-- margin, and the stall check catches the walls a ray slides along instead of
-- hitting: a Charger grinding a corner has stopped charging either way.
local WALL_PROBE_MARGIN = 3.5
-- What it runs up is no wall. A second look this much lower meets stairs and a slope sooner
-- than the first one did, and a wall at the same distance.
local SLOPE_RISE = 2
-- From its middle to that of whoever it puts down, in the open and at the least. They lie with
-- their head away from it, and that needs room as well: where there is none before a wall, the
-- wall throws it back by as much, and never do they end up in it or on the far side.
local VICTIM_REACH = 3
local VICTIM_ROOM = 2.4
local VICTIM_LONG = 2.4 -- from their middle to the top of their head
local STALL_SHARE = 0.35 -- of the speed it is charging at
local STALL_TIME = 0.35
-- A Humanoid does not reach 44 studs a second on the frame it is told to. The
-- stall check is blind for this long after the launch, or every charge would
-- diagnose its own acceleration as a wall.
local CHARGE_SPINUP = 0.4

--[[ How it aims. `Ahead` is how much of where somebody is going it reckons with. For STEER_FOR seconds it still turns
     after them, this many degrees a second; a charge from thirty studs is over just after that, one from a hundred
     goes straight for most of its way. ]]
local CHARGE_AHEAD = 0.9
local STEER_FOR = 0.55
local STEER_DEGREES = 60

local MISS_RECOVERY = 2.0 -- the punish window; the reward for dodging
local SHOVED_RECOVERY = 1.5 -- what a shove that ends an attack buys the team
local SLAM_RECOVERY = 0.7 -- after a pummel ends, before it is a threat again
local CHARGE_COOLDOWN = 5.0 -- between charges, so a lane is not a treadmill
local SPAWN_SETTLE = 1.2 -- never charge out of the spawn frame
-- Somebody it cannot see counts as this much further off, so that anybody it could charge comes
-- first. It went for whoever was nearest, stood before the wall they were behind, and left
-- the one in the open alone.
local UNSEEN = CHARGE_MAX_RANGE
-- A survivor who drops out of its arms while it charges on goes on passing through it this
-- long. At once solid again, they lay in its way and stopped it dead.
local DROPPED_TIME = 0.5
-- VersusService writes it on a body a player drives.
local CONTROLLER_ATTRIBUTE = "FL_Controller"

local SCAN_INTERVAL = 0.3 -- target re-selection; never per frame
local BELLOW_INTERVAL = 5.0 -- the approach vocalisation, on its own clock
--[[ And the same clock, faster, while it is pummelling somebody into the floor.
     A pinned survivor cannot free themselves — that is the whole design — so the
     bellow is not flavour, it is the only thing that tells a teammate which way
     to run, and it has to keep saying so until the pummel stops. ]]
local PUMMEL_BELLOW_INTERVAL = 1.5

local IMPACT_CAMERA_IMPULSE = table.freeze({
	position = Vector3.new(0, -0.5, 1.4),
	rotation = Vector3.new(-14, 6, 0),
	decay = 4,
})

local SLAM_CAMERA_IMPULSE = table.freeze({
	position = Vector3.new(0, -1.1, 0.6),
	rotation = Vector3.new(-22, 0, 0),
	decay = 3,
})

type State = {
	phase: string,
	phaseTime: number,
	readyAt: number,
	nextScan: number,
	nextBellow: number,
	nextPummel: number, -- on phaseTime, so that the blows keep their beat
	target: Player?,
	victim: Player?,
	carrying: boolean,
	owned: BasePart?, -- the root whose ownership we took, so we always give it back
	carried: Model?, -- the character whose collisions and pose we changed
	heading: Vector3, -- frozen at launch; never rewritten mid-charge
	launchFrom: Vector3,
	takenAt: Vector3, -- where whoever it carries was picked up
	stallTime: number,
	recoverFor: number,
	hit: { [Player]: boolean }, -- who this charge has already thrown aside
	ignore: { Instance },
	probe: RaycastParams,
	room: Support.Room,
}

-- Weak keys: a Charger despawned rather than killed never reaches onDeath, and a
-- strong table here would hold its model alive forever.
local states = (setmetatable({}, { __mode = "k" }) :: any) :: { [Model]: State }

local function ensure(model: Model): State
	local state = states[model]
	if not state then
		-- The ignore list and its RaycastParams are built once per Charger and
		-- then reused for every cast it ever makes: the wall probe runs every
		-- frame of every charge, and a params object per frame is exactly the
		-- allocation the horde cannot afford.
		local ignore: { Instance } = { model }
		--[[ Searched as the body that is charging, so the probe meets what that
		     body meets. A shot-out window keeps bodies out from the "Shattered"
		     group, which a Default probe never sees: the Charger would grind
		     into the empty frame until the stall check slammed — with its
		     victim, who passes through the pane in the Debris group, already
		     put down on the far side of it. ]]
		local probe = RaycastUtil.excluding(ignore)
		probe.CollisionGroup = "Infected"
		probe.RespectCanCollide = true -- what a body walks through is no wall
		state = {
			phase = PHASE.Stalk,
			phaseTime = 0,
			readyAt = os.clock() + SPAWN_SETTLE,
			nextScan = 0,
			nextBellow = 0,
			nextPummel = 0,
			target = nil,
			victim = nil,
			carrying = false,
			owned = nil,
			carried = nil,
			heading = Vector3.zAxis,
			launchFrom = Vector3.zero,
			takenAt = Vector3.zero,
			stallTime = 0,
			recoverFor = MISS_RECOVERY,
			hit = {},
			ignore = ignore,
			probe = probe,
			room = Support.newRoom(),
		}
		states[model] = state
	end
	return state
end

-- Whether any Charger has this survivor in its arms right now.
local function isCarried(character: Model): boolean
	for _, state in states do
		if state.carrying and state.carried == character then
			return true
		end
	end
	return false
end

-- FilterDescendantsInstances copies the array it is given, so the params have to
-- be re-pointed at the ignore list whenever its contents change.
local function refreshProbe(state: State)
	state.probe.FilterDescendantsInstances = state.ignore
end

local function isCarriable(survivors: any, player: Player): boolean
	local state = survivors:getState(player)
	return state == Enums.SurvivorState.Healthy or state == Enums.SurvivorState.Hurt
end

-- ─── ownership ───────────────────────────────────────────────────────────────

--[[ Takes a survivor's physics off their own machine. Nothing the server does to
     a character's velocity or CFrame survives otherwise, so both the throw and
     the carry need this — and both of them have to give it back. ]]
local function takeOwnership(state: State, root: BasePart)
	state.owned = root
	pcall(function()
		root:SetNetworkOwner(nil)
	end)
end

local function returnOwnership(root: BasePart?)
	if not root or not root.Parent then
		return
	end
	pcall(function()
		root:SetNetworkOwnershipAuto()
	end)
end

local function releaseOwnership(state: State)
	local owned = state.owned
	state.owned = nil
	returnOwnership(owned)
end

--[[
	Picks a survivor up.

	Two things besides ownership have to change or the carry fights itself. The
	victim goes into the Debris collision group, which collides with the level and
	with nothing else, because a body held one arm's length in front of a charging
	Charger is otherwise a body the Charger is walking into — it would brake against
	its own victim and the stall check would read that as a wall. And PlatformStand
	stands their Humanoid down, so its balance controller stops arguing with a
	CFrame that moves 44 studs a second.

	Both are undone in endCarry, which every release path runs through.
]]
local function beginCarry(state: State, character: Model, victimRoot: BasePart)
	state.carrying = true
	state.carried = character
	-- Out of the seat first. Carried off with it, a gunner took the turret's along, and still
	-- sat in it, their gun put away, once they were free.
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local seat = humanoid and humanoid.SeatPart
	if humanoid and seat then
		humanoid.Sit = false
		local weld = seat:FindFirstChild("SeatWeld")
		if weld then
			weld:Destroy()
		end
	end
	takeOwnership(state, victimRoot)

	pcall(RigUtil.setCollisionGroup, character, "Debris")

	if humanoid then
		humanoid.PlatformStand = true
	end
end

local function endCarry(state: State, dropped: boolean?)
	local character = state.carried
	state.carried = nil
	state.carrying = false
	releaseOwnership(state)

	if not character or not character.Parent then
		return
	end

	local function solid()
		pcall(RigUtil.setCollisionGroup, character, "Survivor")
	end
	if dropped then
		task.delay(DROPPED_TIME, function()
			local root = RigUtil.getRoot(character)
			-- Unless another one has them in its arms by now, and does this itself.
			if root and root.CollisionGroup == "Debris" and not isCarried(character) then
				solid()
			end
		end)
	else
		solid()
	end

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.PlatformStand = false
	end
end

--[[ Throws a survivor clear of the lane. Same shape as the Tank's swing: take
     ownership, set the velocity, hand ownership back a beat later. ]]
local function knockAside(state: State, player: Player, root: BasePart, velocity: Vector3)
	if state.owned == root then
		return -- the carried victim is not also thrown
	end
	pcall(function()
		root:SetNetworkOwner(nil)
	end)
	root.AssemblyLinearVelocity = velocity
	local watch = Registry.find("MoveWatch")
	if watch then
		watch:excuse(player, OWNERSHIP_RESTORE_TIME + 1, "knocked aside by a Charger")
	end
	task.delay(OWNERSHIP_RESTORE_TIME, function()
		local survivors: any = Registry.find("SurvivorService")
		if survivors and survivors:getPinnedBy(player) then
			return -- somebody has hold of them by now, and hands them back
		end
		returnOwnership(root)
	end)
end

-- ─── phase transitions ───────────────────────────────────────────────────────

--[[ Hands the body back to the brain. Every exit from a scripted phase goes
     through here so there is exactly one place that can forget to resume. ]]
local function backToStalk(model: Model, brain: any, state: State, delay: number, keepSpeed: boolean?)
	state.phase = PHASE.Stalk
	state.phaseTime = 0
	state.stallTime = 0
	state.carrying = false
	state.victim = nil
	state.readyAt = math.max(state.readyAt, os.clock() + delay)

	if not keepSpeed then
		local humanoid = model:FindFirstChildOfClass("Humanoid")
		if humanoid then
			humanoid.WalkSpeed = DEFINITION.runSpeed
		end
	end
	Support.resumeBrain(brain)
end

--[[ Drops whoever is being held or pummelled and unwinds everything that was
     done to them: the pin, the ignore-list entry, and above all the network
     ownership, which would leave a survivor permanently server-simulated if it
     ever leaked. ]]
local function releaseVictim(model: Model, state: State, dropped: boolean?)
	endCarry(state, dropped)

	local victim = state.victim
	if victim then
		local survivors: any = Registry.find("SurvivorService")
		if survivors and Support.stillPinnedBy(survivors, victim, model) then
			survivors:setPinned(victim, nil)
		end
	end

	state.victim = nil
	state.carrying = false
	if state.ignore[2] ~= nil then
		state.ignore[2] = nil
		refreshProbe(state)
	end
end

--[[ Stopped, empty-handed and doing nothing for `delay`. Every ending uses it: the
     overshoot after a miss, the beat after a pummel, and a shove that ended either.
     Standing still with 500 health in the open IS the vulnerability — there is no damage
     multiplier anywhere in the game and there should not be one here. What it looks like
     is the caller's to say (Support.act): the three have nothing in common. ]]
local function beginRecover(model: Model, brain: any, state: State, delay: number)
	releaseVictim(model, state)

	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.WalkSpeed = 0
	end
	if brain and typeof(brain.stop) == "function" then
		brain:stop()
	end

	state.phase = PHASE.Recover
	state.phaseTime = 0
	state.stallTime = 0
	state.recoverFor = delay
	-- A player says when to charge, and gets no wait of seven seconds that nothing shows.
	local rest = if model:GetAttribute(CONTROLLER_ATTRIBUTE) then 0 else CHARGE_COOLDOWN
	state.readyAt = os.clock() + delay + rest
end

-- ─── target selection ────────────────────────────────────────────────────────

--[[
	How many survivors this lane would actually go through.

	The charge carries the FIRST body it touches and throws every other one
	clear, and the throw is half the value: a team that has been scattered has
	stopped shooting whatever else is in the room. So a lane is worth more the
	more of them are standing in it, and this counts them the way the charge will
	find them — projected onto the heading, inside the width of the body, and out
	past the target, because the charge does not stop where the target is.

	Cheap on purpose. It runs once per candidate on a quarter-second scan with at
	most four survivors on the server, so it is a dozen dot products.
]]
local function laneCount(candidates: { Player }, origin: Vector3, target: Vector3): number
	local flat = Vector3.new(target.X - origin.X, 0, target.Z - origin.Z)
	local length = flat.Magnitude
	if length < 0.05 then
		return 1
	end
	local heading = flat.Unit
	local reach = length + LANE_OVERRUN

	local count = 0
	for _, player in candidates do
		local _, victimRoot = Support.rootOf(player)
		if not victimRoot then
			continue
		end
		local delta = Vector3.new(victimRoot.Position.X - origin.X, 0, victimRoot.Position.Z - origin.Z)
		local along = delta:Dot(heading)
		if along < 0 or along > reach then
			continue
		end
		if (delta - heading * along).Magnitude <= LANE_HALF_WIDTH then
			count += 1
		end
	end
	return count
end

--[[ Whether nothing stands between it and somebody, asked as the body that would charge:
     a shot-out window still stops that. The ignore list is borrowed and given back. ]]
local function sees(state: State, root: BasePart, character: Model?, targetRoot: BasePart): boolean
	state.ignore[2] = character :: any
	local clear = RaycastUtil.hasLineOfSight(root.Position, targetRoot.Position, state.ignore, "Infected")
	state.ignore[2] = nil
	return clear
end

--[[
	Who to charge, which is a question about the LANE and not about the person.

	It used to be whoever was nearest, which is the one read that ignores what a
	charge does. A Charger that picks the closest survivor picks the one standing
	at the front of the group and takes a lane that leaves the other three
	untouched behind it; a Charger that picks a lane THROUGH the group carries
	one of them and throws the rest across the room, which is the same charge
	worth three times as much.

	So distance still decides — a charge has a minimum range and a wind-up, and
	crossing a map to reach a marginally better lane is a charge that never
	happens — but each extra body the lane clips discounts it, and somebody
	another special has already committed to costs extra. See Support.claimBias.
]]
local function pickTarget(model: Model, state: State, root: BasePart): (Player?, Player?)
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
		local _, victimRoot = Support.rootOf(player)
		if not victimRoot then
			continue
		end

		local distance = (victimRoot.Position - origin).Magnitude
		if distance < nearestDistance then
			nearestDistance = distance
			nearest = player
		end

		-- Somebody already down is not worth a charge: they cannot be collected,
		-- and the lane would be spent scattering the people reviving them.
		if not isCarriable(survivors, player) then
			continue
		end
		if distance > DEFINITION.sightRange then
			continue
		end

		local extra = laneCount(candidates, origin, victimRoot.Position) - 1
		local score = distance
			/ (1 + LANE_BONUS * math.max(extra, 0))
			* Support.claimBias(model, player)
			-- And a survivor who cannot see the lane. See Support.blindBias.
			* Support.blindBias(survivors, player)
		if not sees(state, root, player.Character, victimRoot) then
			score += UNSEEN
		end
		if score < bestScore then
			bestScore = score
			best = player
		end
	end

	return best, nearest
end

-- ─── the charge ──────────────────────────────────────────────────────────────

local function beginWindUp(
	model: Model,
	brain: any,
	state: State,
	root: BasePart,
	targetRoot: BasePart,
	dt: number
)
	Support.pauseBrain(brain)
	Support.telegraph(brain, WINDUP_TIME)
	Support.act(brain, "windup", WINDUP_TIME)

	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid then
		-- Rooted for the whole tell. A Charger that keeps closing while it winds
		-- up is a Charger that arrives before the warning has finished playing.
		humanoid.WalkSpeed = 0
	end

	Support.faceTowards(brain, root, targetRoot.Position, dt)
	-- The dodge cue. Priority 8 and a 400-stud rolloff in AudioConfig: this is
	-- meant to cut through a firefight two rooms away.
	Support.playSound("ChargerCharge", root)

	state.phase = PHASE.WindUp
	state.phaseTime = 0
end

-- Where they will be when it gets there.
local function aimAt(root: BasePart, targetRoot: BasePart): Vector3
	return Support.aheadOf(
		targetRoot,
		(targetRoot.Position - root.Position).Magnitude / CHARGE_SPEED,
		CHARGE_AHEAD
	)
end

-- The heading a little further round to whom it is after.
local function steer(state: State, root: BasePart, dt: number)
	local _, targetRoot = Support.rootOf(state.target)
	if not targetRoot then
		return
	end
	local delta = aimAt(root, targetRoot) - root.Position
	local flat = Vector3.new(delta.X, 0, delta.Z)
	-- Past them already: it does not turn round.
	if flat.Magnitude < 1 or flat:Dot(state.heading) <= 0 then
		return
	end
	local apart = math.atan2(state.heading:Cross(flat.Unit).Y, state.heading:Dot(flat.Unit))
	local most = math.rad(STEER_DEGREES) * dt
	state.heading = CFrame.Angles(0, math.clamp(apart, -most, most), 0):VectorToWorldSpace(state.heading)
end

local function launch(model: Model, brain: any, state: State, root: BasePart)
	-- The heading is taken HERE, and corrected for STEER_FOR seconds (stepCharge). The rest of the charge is what the
	-- dodge depends on.
	local facing = root.CFrame.LookVector
	local flat = Vector3.new(facing.X, 0, facing.Z)
	state.heading = if flat.Magnitude > 0.05 then flat.Unit else Vector3.zAxis
	state.launchFrom = root.Position
	state.stallTime = 0
	state.carrying = false
	table.clear(state.hit)

	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.WalkSpeed = CHARGE_SPEED
		-- faceTowards turned AutoRotate off for the wind-up; the charge wants the
		-- body pointed down its own lane, which is where it is walking anyway.
		humanoid.AutoRotate = true
	end

	state.phase = PHASE.Charge
	state.phaseTime = 0
	Support.act(brain, "charge")
end

--[[ Collects the first upright survivor in the lane and throws the rest clear.
     "First" is per charge, not per frame: state.hit remembers who has already
     been dealt with so nobody is body-checked twice by one pass. ]]
local function sweepLane(model: Model, brain: any, state: State, root: BasePart)
	local survivors: any = Registry.find("SurvivorService")
	if not survivors then
		return
	end

	local origin = root.Position
	for _, player in survivors:getAliveSurvivors() do
		if state.hit[player] or player == state.victim then
			continue
		end

		local character, victimRoot = Support.rootOf(player)
		if not character or not victimRoot then
			continue
		end

		local delta = victimRoot.Position - origin
		local flat = Vector3.new(delta.X, 0, delta.Z)
		local along = flat:Dot(state.heading)
		if
			flat.Magnitude > LANE_RADIUS
			or along < -LANE_BEHIND
			or (flat - state.heading * along).Magnitude > LANE_SIDE
			or math.abs(delta.Y) > LANE_HEIGHT
		then
			continue
		end
		-- Through a wall or a floor there is no reaching them.
		local between = Workspace:Raycast(origin, delta, state.probe)
		if between and RigUtil.getCharacterFromPart(between.Instance) == nil then
			continue
		end
		if survivors:getPinnedBy(player) then
			continue -- another one has them, and holds on to them
		end

		state.hit[player] = true

		-- The first one is carried, if they are in a state that can be pinned.
		-- setPinned refusing is not a failure: it means they were already down,
		-- and a pin on somebody who is already crawling has no answer.
		if not state.carrying and isCarriable(survivors, player) then
			if survivors:setPinned(player, model, Enums.Infected.Charger) == true then
				state.victim = player
				state.takenAt = origin
				-- The wall probe must not stop on the body it is carrying.
				state.ignore[2] = character
				refreshProbe(state)
				beginCarry(state, character, victimRoot)
				Support.act(brain, "carry")
				Remotes.Event.CameraImpulse:FireClient(player, IMPACT_CAMERA_IMPULSE)
				continue
			end
		end

		-- Everybody else is knocked out of the lane rather than collected: a
		-- charge that pinned the whole team would be a wipe, not a threat. The
		-- push is the part of their offset that is ACROSS the lane, so they end
		-- up beside the charge rather than punted along it — somebody directly in
		-- front, with no lateral offset to use, goes over whichever shoulder the
		-- lane's perpendicular points at.
		Support.damage(model, character, victimRoot, origin, Support.scaledDamage(model, ATTACK.damage))
		local flatDelta = Vector3.new(delta.X, 0, delta.Z)
		local lateral = flatDelta - state.heading * flatDelta:Dot(state.heading)
		local push = if lateral.Magnitude > 0.5 then lateral.Unit else state.heading:Cross(Vector3.yAxis).Unit
		knockAside(state, player, victimRoot, push * KNOCK_SPEED + Vector3.new(0, KNOCK_LIFT, 0))
		Remotes.Event.CameraImpulse:FireClient(player, IMPACT_CAMERA_IMPULSE)
		Support.also(brain, "knock")
	end
end

--[[ True when the ground about to be crossed ends in a wall. Other bodies are
     not walls: charging through the horde is normal, and a Common in the way must
     never end a charge that was aimed past it.

     Nor is a wall that gives. The charge hits it with what the slam would do to
     a survivor, at DestructionConfig.DamageScale.Crush, and a fence or a crate
     that comes apart under that is no longer in the way — the charge goes on
     through the pieces. A broken window is the exception the part answers for
     itself: it keeps bodies out (DestructionConfig.Glass.KeepsBodiesOut), stays
     CanCollide, and this Charger slams into the empty frame. ]]
local function hitWall(model: Model, state: State, root: BasePart, travel: number): boolean
	local distance = math.max(travel, 0) + WALL_PROBE_MARGIN
	local result = Workspace:Raycast(root.Position, state.heading * distance, state.probe)
	if not result then
		return false
	end
	local character = RigUtil.getCharacterFromPart(result.Instance)
	if character ~= nil then
		return false
	end
	-- Stairs and slopes are nearer the lower one looks. A wall is not. See SLOPE_RISE.
	local lower = Workspace:Raycast(
		root.Position - Vector3.new(0, SLOPE_RISE, 0),
		state.heading * result.Distance,
		state.probe
	)
	if lower and lower.Distance < result.Distance - SLOPE_RISE * 0.6 then
		return false
	end

	-- Boards across a door hold up nobody who comes at a run.
	local barricades: any = Registry.find("BarricadeService")
	if barricades and barricades:smash(result.Instance, root.Position) then
		return false
	end

	local destruction: any = Registry.find("DestructionService")
	if destruction and typeof(destruction.hit) == "function" then
		local part = result.Instance
		local crush = Support.scaledDamage(model, ATTACK.damage) * SLAM_MULTIPLIER
		if destruction:hit(part, result.Position, state.heading, crush, "Crush") and not part.CanCollide then
			return false
		end
	end
	return true
end

--[[ The end of a carry: the victim goes into the wall and then onto the floor,
     and the Charger settles in to pummel. This is where a collected survivor
     actually loses health, so it is loud, it is a camera event, and it is
     survivable from full. ]]
local function slam(model: Model, brain: any, state: State, root: BasePart, intoWall: boolean)
	local victim = state.victim
	local character, victimRoot = Support.rootOf(victim)
	if not victim or not character or not victimRoot then
		state.carrying = false
		return
	end

	-- The charge is over: drop the move order and the speed with it, or the
	-- Humanoid keeps walking its old lane and drags the pummel down the corridor.
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.WalkSpeed = 0
	end
	if brain and typeof(brain.stop) == "function" then
		brain:stop()
	end
	-- A body needs a moment to brake from this speed, and would slide on over whoever it has just put down.
	root.AssemblyLinearVelocity = Vector3.new(0, root.AssemblyLinearVelocity.Y, 0)

	-- Put them on the ground at the Charger's feet before ownership goes back, so
	-- the position their own client wakes up with is the one the server chose.
	-- On this side of whatever stopped it, a railing and a window sill too: the probe that
	-- looks for walls passes over those.
	local reach = VICTIM_REACH
	for _, up in { -2.5, -1, 1 } do
		local wall = Workspace:Raycast(
			root.Position + Vector3.new(0, up, 0),
			state.heading * (VICTIM_REACH + VICTIM_LONG),
			state.probe
		)
		if wall then
			reach = math.min(reach, wall.Distance - VICTIM_LONG)
		end
	end
	if reach < VICTIM_ROOM then
		-- No room for both. The arms land where they always do, and they lie under them.
		root.CFrame -= state.heading * (VICTIM_ROOM - reach)
		reach = VICTIM_ROOM
	end
	local landing = root.CFrame * CFrame.new(0, -1.0, -reach)
	-- On their back before it, looking up at it: the body lies the way its root faces, and so
	-- does the view of whoever is in it (CameraController).
	victimRoot.CFrame = CFrame.lookAt(landing.Position, landing.Position - state.heading)
	victimRoot.AssemblyLinearVelocity = Vector3.zero
	-- The carry is over the moment they touch the floor: they stand back up into
	-- their own collisions and their own physics, and the pin is what holds them
	-- there for the pummel.
	endCarry(state)

	Support.damage(
		model,
		character,
		victimRoot,
		root.Position,
		Support.scaledDamage(model, ATTACK.damage)
			* (if intoWall then SLAM_MULTIPLIER else SLAM_OPEN_MULTIPLIER)
	)
	Remotes.Event.CameraImpulse:FireClient(victim, SLAM_CAMERA_IMPULSE)
	Support.playSound("ChargerSlam", root)
	-- The arm drives them into the wall, or in the open it only throws them down.
	Support.act(brain, if intoWall then "slam" else "putdown")

	state.carrying = false
	state.phase = PHASE.Pummel
	state.phaseTime = 0
	local now = os.clock()
	state.nextPummel = ATTACK.cooldown
	-- The slam counts as the first one; reusing the approach clock keeps one
	-- Charger to one voice, since it can never be stalking and pummelling at once.
	state.nextBellow = now + PUMMEL_BELLOW_INTERVAL
end

-- ─── phases ──────────────────────────────────────────────────────────────────

local function stepStalk(model: Model, brain: any, state: State, root: BasePart, dt: number, now: number)
	if now >= state.nextScan then
		state.nextScan = now + SCAN_INTERVAL
		local chargeable, nearest = pickTarget(model, state, root)
		state.target = chargeable
		local chase = chargeable or nearest
		Support.setBrainTarget(brain, if chase then chase.Character else nil)
		-- Renewed while this Charger is still going for them. See Support.claim.
		Support.claim(model, chargeable)
	end

	local target = state.target
	local _, targetRoot = Support.rootOf(target)
	if not target or not targetRoot then
		Support.deny(brain, if now < state.readyAt then "NotYet" else "Nobody")
		return
	end

	local distance = (targetRoot.Position - root.Position).Magnitude
	if now >= state.nextBellow and distance <= DEFINITION.sightRange then
		state.nextBellow = now + BELLOW_INTERVAL
		Support.playSound("ChargerIdle", root)
	end

	if now < state.readyAt then
		Support.deny(brain, "NotYet")
		return
	end
	if distance > CHARGE_MAX_RANGE then
		Support.deny(brain, "Nobody")
		return
	end

	local character = target.Character
	if not character then
		return
	end

	-- A charge into a wall is a wasted charge, so it needs a real sightline to
	-- the target before it commits to one.
	if not sees(state, root, character, targetRoot) then
		Support.deny(brain, "NoWay")
		return
	end
	if
		(distance < CHARGE_MIN_RANGE or state.room.backing)
		and not Support.makeRoom(
			model,
			brain,
			state.room,
			root,
			targetRoot,
			distance,
			CHARGE_MIN_RANGE,
			DEFINITION.walkSpeed,
			dt
		)
	then
		return
	end

	beginWindUp(model, brain, state, root, targetRoot, dt)
end

local function stepWindUp(model: Model, brain: any, state: State, root: BasePart, dt: number)
	local _, targetRoot = Support.rootOf(state.target)
	if not targetRoot then
		backToStalk(model, brain, state, 0.5)
		return
	end

	Support.faceTowards(brain, root, aimAt(root, targetRoot), dt)

	if state.phaseTime >= WINDUP_TIME then
		launch(model, brain, state, root)
	end
end

local function stepCharge(model: Model, brain: any, state: State, root: BasePart, dt: number)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local speed = CHARGE_SPEED * (if brain then brain.chillScale or 1 else 1)
	if humanoid and humanoid.WalkSpeed ~= speed then
		humanoid.WalkSpeed = speed
	end

	if state.phaseTime < STEER_FOR and not state.carrying then
		steer(state, root, dt)
	end

	-- brain:moveTo is the sanctioned way to drive a paused body: it throttles the
	-- MoveTo re-issue and clears any path the brain had cached. The destination
	-- is always straight down the heading.
	local ahead = root.Position + state.heading * CHARGE_LOOKAHEAD
	if brain and typeof(brain.moveTo) == "function" then
		brain:moveTo(ahead)
	elseif humanoid then
		humanoid:Move(state.heading, false)
	end

	sweepLane(model, brain, state, root)

	if state.carrying then
		local victim = state.victim
		local survivors: any = Registry.find("SurvivorService")
		local _, victimRoot = Support.rootOf(victim)
		if
			not victim
			or not victimRoot
			or not survivors
			or not Support.stillPinnedBy(survivors, victim, model)
		then
			-- Shoved out of its arms mid-charge. The charge itself continues:
			-- the Charger has committed, and that is the whole point of it.
			releaseVictim(model, state, true)
			Support.act(brain, "charge")
		else
			victimRoot.CFrame = root.CFrame * CARRY_OFFSET
			victimRoot.AssemblyLinearVelocity = Vector3.zero
		end
	end

	local velocity = root.AssemblyLinearVelocity
	local planar = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
	if planar < speed * STALL_SHARE and state.phaseTime >= CHARGE_SPINUP then
		state.stallTime += dt
	else
		state.stallTime = 0
	end

	local travelled = (root.Position - state.launchFrom).Magnitude
	local blocked = state.stallTime >= STALL_TIME or hitWall(model, state, root, planar * dt)
	local spent = state.phaseTime >= CHARGE_MAX_TIME
		or travelled >= CHARGE_MAX_DISTANCE
		or (state.carrying and (root.Position - state.takenAt).Magnitude >= CARRY_MOST)

	if not blocked and not spent then
		return
	end

	if state.carrying then
		--[[ Anything that ends the charge with somebody in its arms is a slam;
		     what it COSTS depends on which of the two ended it. `blocked` is a
		     wall and pays the full multiplier; running out of lane in the open is
		     a put-down. See SLAM_MULTIPLIER. ]]
		slam(model, brain, state, root, blocked)
		return
	end

	-- Nothing collected. It overshoots to a stop and stands there, which is the
	-- entire reward for having dodged it.
	beginRecover(model, brain, state, MISS_RECOVERY)
	Support.act(brain, "recover", MISS_RECOVERY)
end

local function stepPummel(model: Model, brain: any, state: State, root: BasePart, now: number)
	local victim = state.victim
	local survivors: any = Registry.find("SurvivorService")
	if not victim or not survivors then
		beginRecover(model, brain, state, SLAM_RECOVERY)
		Support.act(brain, "rise", SLAM_RECOVERY)
		return
	end

	local character, victimRoot = Support.rootOf(victim)
	if not character or not victimRoot or not Support.stillPinnedBy(survivors, victim, model) then
		-- Shoved off, shot off, or the survivor went down. All three are answers,
		-- and all three end here.
		beginRecover(model, brain, state, SLAM_RECOVERY)
		Support.act(brain, "rise", SLAM_RECOVERY)
		return
	end

	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.WalkSpeed ~= 0 then
		humanoid.WalkSpeed = 0
	end

	if now >= state.nextBellow then
		state.nextBellow = now + PUMMEL_BELLOW_INTERVAL
		Support.playSound("ChargerPummel", root)
	end

	--[[ Counted from the slam and not from the last blow: a little late each time, they fell
	     behind the body on the floor, which is thrown up and down on this beat
	     (SurvivorPoseConfig.Charger), and behind the arms, which come down on it. ]]
	if state.phaseTime >= state.nextPummel then
		state.nextPummel += ATTACK.cooldown
		Support.act(brain, "pummel")
		Support.playSound("ChargerHit", root)
		Support.damage(
			model,
			character,
			victimRoot,
			root.Position,
			Support.scaledDamage(model, ATTACK.damage)
		)
		Remotes.Event.CameraImpulse:FireClient(victim, IMPACT_CAMERA_IMPULSE)
	end
end

local function stepRecover(model: Model, brain: any, state: State)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.WalkSpeed ~= 0 then
		humanoid.WalkSpeed = 0
	end

	-- readyAt already carries the charge cooldown, so handing the body back the
	-- moment the daze ends does not let it wind up again immediately.
	if state.phaseTime >= state.recoverFor then
		backToStalk(model, brain, state, 0)
	end
end

-- ─── module surface ──────────────────────────────────────────────────────────

local Charger = {}

function Charger.onSpawn(model: Model, brain: any)
	local state = ensure(model)
	state.ignore[1] = model
	refreshProbe(state)

	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.WalkSpeed = DEFINITION.runSpeed
	end

	local root = RigUtil.getRoot(model)
	if root then
		Support.playSound("ChargerIdle", root)
		-- The spawn bellow counts as this Charger's first; without this the
		-- approach clock fires again on the very next frame.
		state.nextBellow = os.clock() + BELLOW_INTERVAL
	end
	Support.setBrainTarget(brain, nil)
end

function Charger.onUpdate(model: Model, brain: any, dt: number)
	local state = states[model] or ensure(model)
	local root = RigUtil.getRoot(model)
	if not root then
		return
	end

	local now = os.clock()
	state.phaseTime += dt

	-- A shove during a wind-up cancels the charge outright, which is the cheapest
	-- answer in the game to the most expensive attack in it. stumbleResistance
	-- 0.7 makes the stagger itself so brief that a teammate freed by a shove was clawed
	-- again half a second later: it takes this long to come back from having an attack
	-- shoved out of it, and the next charge waits as after any other.
	if state.phase ~= PHASE.Stalk and state.phase ~= PHASE.Recover and Support.isStaggered(brain) then
		beginRecover(model, brain, state, SHOVED_RECOVERY)
		Support.topple(brain, SHOVED_RECOVERY)
		return
	end

	if state.phase == PHASE.Recover and brain.acting == "shove" then
		Support.topple(brain, math.max(state.recoverFor - state.phaseTime, 0.4))
	end

	if state.phase == PHASE.Charge then
		stepCharge(model, brain, state, root, dt)
	elseif state.phase == PHASE.Pummel then
		stepPummel(model, brain, state, root, now)
	elseif state.phase == PHASE.WindUp then
		stepWindUp(model, brain, state, root, dt)
	elseif state.phase == PHASE.Recover then
		stepRecover(model, brain, state)
	else
		stepStalk(model, brain, state, root, dt, now)
		Support.keepRoom(model, brain, state.room, state.phase == PHASE.Stalk, dt)
	end
end

function Charger.onDeath(model: Model, brain: any, _ctx: any)
	local state = states[model]
	if not state then
		return
	end
	-- Ownership is the one thing here that MUST be handed back. A survivor left
	-- server-simulated because the thing carrying them died would stay that way
	-- for the rest of the round.
	releaseVictim(model, state)
	Support.resumeBrain(brain)
	Support.unclaim(model)
	states[model] = nil
end

--[[ A quiet removal releases the victim exactly as a death does. This special's
     onDeath is pure cleanup — let go, unclaim, forget — with nothing about it
     that only a death should do, so the same function serves both. See
     InfectedService:despawn for why the hook exists. ]]
Charger.onDespawn = Charger.onDeath

return Charger
