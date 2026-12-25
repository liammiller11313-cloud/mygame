--!nonstrict
--[[
	Caller: the one that does not turn.

	One infected stands alone in the open with its back to the team, its head up, and does nothing: not
	for a light, not for a voice. Nothing on any screen says what it is.

	  Come within TOUCH studs of it, or fire within HEARS, or hurt it and leave it standing, and it turns
	  round and screams for SCREAM seconds. When it has finished, a crowd comes to that place.

	  Kill it in one go, or before the scream is out, and nothing comes: "Nobody heard it.", and a little
	  XP for everybody alive. Or walk round it. After a while it wanders off as an ordinary one.

	It comes into the calm after a wave's last wall, so that it stands there through the breather, which
	is the longest quiet there is. The next howl calls it along with the others: nobody has to watch where
	they shoot in the middle of a wall. For one player alone as well: the crowd is already smaller for
	him (DirectorService's panic).

	The body is an ordinary tracked Common, asleep the way a nest's are (InfectedService:setDormant) but
	with its head up, so nothing else in the game takes any notice of it, and it never holds up a wave.
	A shot is heard a moment late on purpose: the shot that kills it is heard before it dies.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local Enums = require(Shared.Enums)
local EventConfig = require(Shared.Config.EventConfig)
local ProgressionConfig = require(Shared.Config.ProgressionConfig)
local RaycastUtil = require(Shared.Util.RaycastUtil)
local Registry = require(Shared.Util.Registry)
local RigUtil = require(Shared.Util.RigUtil)

local Moment = require(script.Parent.Parent.Moment)
local Support = require(script.Parent.Parent.Support)
local SpawnPlacement = require(script.Parent.Parent.Parent.Director.SpawnPlacement)

local COMMON = Enums.Infected.Common
local PA = Attributes.Player

local HEARS = 60
local HEARS_AFTER = 0.2 -- seconds: whether the shot was its death is known by then
local TOUCH = 14
local TOUCH_CROUCHED = 6
local SCREAM = 1.5
local CROWDS = 1 -- waves of a panic
local LOOK_EVERY = 0.1

-- Where it may stand: near enough to be seen, put down out of sight, and in the open air when the team is.
local PLACE = {
	minDistance = 45,
	maxDistance = 110,
	requireOutOfSight = true,
	minFlowAhead = -math.huge, -- on any side of them, not only the way they are going
	maxFlowAhead = math.huge,
	attempts = 24,
	kind = COMMON,
	openAir = true,
}
local PLACES = 10 -- that are looked at for one the team could see it in

--[[ `last`: with no wall to come, so that it has the rest of the wave and the breather. `left` keeps it from being
     put down as the horn goes. Or in the break itself, while there is enough of it to be noticed in. ]]
local MOMENT: Moment.Needs = { step = "Lull", last = true, left = 3, breather = 7 }

local Caller = {}

Caller.claims = { EventConfig.Id.Caller }

local function survivorsAlive(): { Player }
	local survivors = Registry.find("SurvivorService")
	return if survivors then survivors:getAliveSurvivors() else {}
end

Caller.supported = Moment.isForATeam

function Caller.explain(): string
	return "there is one in Classic and Campaign only"
end

--[[ A place they will see it in when they turn round: with a line to one of them. Not every map has one just now, and
     then any legal place will do. ]]
local function chooseSpot(characters: { Model }): Vector3?
	local spare: Vector3? = nil
	local ignore: { Instance } = { workspace:FindFirstChild("Infected") }
	for _, character in characters do
		table.insert(ignore, character)
	end
	for _ = 1, PLACES do
		local spot = SpawnPlacement.find(characters, PLACE)
		if spot then
			spare = spare or spot
			for _, character in characters do
				local root = RigUtil.getRoot(character)
				if
					root and RaycastUtil.hasLineOfSight(root.Position, spot + Vector3.new(0, 4, 0), ignore)
				then
					return spot
				end
			end
		end
	end
	return spare
end

local function nearest(position: Vector3): (Model?, number)
	local best, far = nil, math.huge
	for _, player in survivorsAlive() do
		local root = player.Character and RigUtil.getRoot(player.Character)
		if root then
			local distance = (root.Position - position).Magnitude
			if distance < far then
				best, far = player.Character, distance
			end
		end
	end
	return best, far
end

-- ── what it does ────────────────────────────────────────────────────────────

local function letGo(state: any)
	if state.connection then
		state.connection:Disconnect()
		state.connection = nil
	end
	if state.shots then
		state.shots:disconnect()
		state.shots = nil
	end
end

-- It is over, and the event with it.
local function over(context: any)
	letGo(context.state)
	context.state.model = nil
	context.endsAt = 0
end

local function killedInTime(context: any)
	local stats = Registry.find("StatsService")
	for _, player in survivorsAlive() do
		if stats then
			stats:credit(player, "hushes", 1)
		end
	end
	Support.say("", string.format("Nobody heard it. %d XP each.", ProgressionConfig.Xp.Hush))
	over(context)
end

local function scream(context: any, root: BasePart, brain: any)
	local state = context.state
	state.screaming = 0
	local infected = Registry.find("InfectedService")
	infected:setDormant(state.model, false)
	brain:pause() -- it is not the brain's yet: it stands and turns
	Moment.sound("CallerShriek", root.Position + Vector3.new(0, 3, 0))
end

-- Awake as any other: at the end of the scream, when the horde howls, or when nobody came.
local function wake(context: any, brain: any, target: Model?)
	local infected = Registry.find("InfectedService")
	infected:setDormant(context.state.model, false)
	brain:resume()
	if target then
		brain:setTarget(target)
	end
end

local function step(context: any, dt: number)
	local state = context.state
	local model = state.model
	local infected = Registry.find("InfectedService")
	if not infected or infected:isPaused() then
		return
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = RigUtil.getRoot(model)
	if not infected:isTracked(model) or not humanoid or not root or humanoid.Health <= 0 then
		-- Killed, or cleared away by the round, and then there is nothing to say.
		if humanoid and humanoid.Health <= 0 then
			killedInTime(context)
		else
			over(context)
		end
		return
	end
	local brain = infected:getBrain(model)
	local target = nearest(root.Position)
	state.clock += dt

	if state.screaming then
		state.screaming += dt
		if target then
			brain:faceTowards((RigUtil.getRoot(target) :: BasePart).Position, dt)
		end
		if state.screaming >= SCREAM then
			local director = Registry.find("DirectorService")
			wake(context, brain, target)
			if director then
				director:triggerPanicEvent(root.Position, CROWDS)
				director:huntWithPanic()
			end
			over(context)
		end
		return
	end

	if state.clock < state.lookAt then
		return
	end
	state.lookAt = state.clock + LOOK_EVERY
	if not context.asked and Moment.isFighting() then
		wake(context, brain, nil)
		over(context)
		return
	end
	local woken = humanoid.Health < state.health or (state.heard and state.clock >= state.heard)
	for _, player in survivorsAlive() do
		local other = player.Character and RigUtil.getRoot(player.Character)
		-- A slide is a crouch as well, and nobody sneaks at that speed (SleeperService).
		local low = player:GetAttribute(PA.IsCrouching) == true and player:GetAttribute(PA.IsSliding) ~= true
		if
			other
			and (other.Position - root.Position).Magnitude <= (if low then TOUCH_CROUCHED else TOUCH)
		then
			woken = true
		end
	end
	if woken then
		scream(context, root, brain)
	end
end

local function begin(context: any): boolean
	local infected = Registry.find("InfectedService")
	local survivors = Registry.find("SurvivorService")
	if not infected or not survivors then
		return false
	end
	local spot = chooseSpot(survivors:getSurvivorCharacters())
	local target = if spot then nearest(spot) else nil
	if not spot or not target then
		return false
	end
	local away = (spot - (RigUtil.getRoot(target) :: BasePart).Position) * Vector3.new(1, 0, 1)
	local model = infected:spawn(COMMON, spot, CFrame.lookAt(spot, spot + away.Unit))
	if not model then
		return false -- as many are up as may be
	end
	infected:setDormant(model, true, true)

	local state = context.state
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	state.model = model
	state.health = humanoid.Health
	state.clock, state.lookAt = 0, 0
	local ballistics = Registry.find("BallisticsService")
	if ballistics then
		state.shots = ballistics.fired:connect(function(shooter: Player, _weapon: string, definition: any)
			local from = shooter.Character and RigUtil.getRoot(shooter.Character)
			local root = RigUtil.getRoot(model)
			-- A blade is quiet, and a suppressor nearly so.
			if
				from
				and root
				and not state.heard
				and definition.fireMode ~= "Melee"
				and (from.Position - root.Position).Magnitude <= HEARS * (definition.quiet or 1)
			then
				state.heard = state.clock + HEARS_AFTER
			end
		end)
	end
	state.connection = RunService.Heartbeat:Connect(function(dt: number)
		step(context, dt)
	end)
	return true
end

-- ── the event ───────────────────────────────────────────────────────────────

function Caller.start(context: any)
	Moment.await(context, MOMENT, begin)
end

function Caller.update(context: any, now: number)
	Moment.waiting(context, now)
end

--[[ Its minute is over and nobody came near: it wakes as any other. When the round is over it goes, or it would stand
     with its back to the results until the next one. ]]
function Caller.stop(context: any)
	local state = context.state
	local model = state.model
	letGo(state)
	local round = Registry.find("RoundService")
	local infected = Registry.find("InfectedService")
	if model and infected and infected:isTracked(model) then
		if round and round:isRunning() then
			wake(context, infected:getBrain(model), nil)
		else
			infected:despawn(model)
		end
	end
	state.model = nil
end

return Caller
