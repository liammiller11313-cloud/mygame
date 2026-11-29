--!nonstrict
--[[
	SleeperService — the crowd that waits in the dark.

	Sometimes the zombies are already there. A NEST is a group of Commons laid
	ahead of the team beside something it wants, an ammo crate or an item
	shelf, standing asleep with their heads bowed. They do not see, so a team
	that spots one can sneak past it, crouch in, take what it came for and
	leave. They wake as one group, after a short rise, when:

	  * a survivor fires a gun within HearingRadius of the nest;
	  * a survivor walks into one of them (closer, while crouching);
	  * one of them is hurt or killed;
	  * the power comes back on after a Blackout or a Power Failure, which wakes
	    every nest on the map at once, so the street the team walked through in
	    the dark turns and screams the moment the lights return;
	  * nobody has come near them for GiveUpAfter seconds, and then they walk in
	    as a second front, so no frozen crowd is ever left in the level.

	── WHERE THE WORK IS ─────────────────────────────────────────────────────
	This file decides where nests go and when they wake. A sleeping body is an
	ordinary tracked Common with its brain stood down (InfectedBrain.setDormant),
	counted by InfectedService so the Director can leave sleepers out of the
	horde it paces: a nest never thins the fight the team is already in. The
	maroon reaper skips them, because standing still is their job.

	One wake check per nest per ScanInterval, against the shared survivor
	snapshot the horde already reads: two nests, ten bodies and four survivors
	is eighty distance tests four times a second, and no raycasts at all.

	── WHAT IT DELIBERATELY DOES NOT DO ──────────────────────────────────────
	Sight does not wake a nest, and neither does a flashlight: seeing them first
	is the point. Sprinting does not either, because touch players always
	sprint. A woken nest hunts the TEAM, each sleeper its own nearest survivor,
	not whoever fired. Off in Versus, where the infected side has players.

	The brief this builds is BACKLOG's deleted ambush, and DirectorConfig.Sleepers
	carries its numbers.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local DirectorConfig = require(Shared.Config.DirectorConfig)
local Enums = require(Shared.Enums)
local EventConfig = require(Shared.Config.EventConfig)
local GameModeConfig = require(Shared.Config.GameModeConfig)
local InfectedConfig = require(Shared.Config.InfectedConfig)
local MapConfig = require(Shared.Config.MapConfig)
local ModifierConfig = require(Shared.Config.ModifierConfig)
local RigUtil = require(Shared.Util.RigUtil)
local Registry = require(Shared.Util.Registry)
local Trove = require(Shared.Util.Trove)

local SpawnPlacement = require(script.Parent.SpawnPlacement)

local CONFIG = DirectorConfig.Sleepers
local SPAWNING = DirectorConfig.Spawning
local GA = Attributes.Game

local COMMON = Enums.Infected.Common
local ITEM_SPAWN_TAG = "FL_ItemSpawn"
local AMMO_CRATE_TAG = MapConfig.AmmoCrates.Tag

--[[ The two events that put the lights out. Their ending is the wake-up call. ]]
local DARK_EVENTS = {
	[EventConfig.Id.Blackout] = true,
	[EventConfig.Id.PowerFailure] = true,
}

--[[ Candidate anchors tried per nest before giving up for now. Each try is one
     anchored placement search, so this is the cost ceiling of a placement. ]]
local MAX_ANCHOR_TRIES = 6

--[[ Attempts for the search that clears a nest's centre. Smaller than the
     horde's, because the area is small and the anchors are many. ]]
local CENTRE_ATTEMPTS = 12

--[[ Tries per sleeper at a scattered spot before the body is left out. ]]
local SCATTER_TRIES = 3

local SleeperService = {}

local serviceTrove = Trove.new()
local random = Random.new()

--[[ The nests asleep right now. Each is
     { centre, bodies = { Model }, hurt = { [Model]: number }, laidAt, wakeAt, reason } ]]
local nests: { any } = {}

local scanAccumulator = 0
local lastEventId = ""

local warned: { [string]: boolean } = {}
local function warnOnce(key: string, message: string)
	if warned[key] then
		return
	end
	warned[key] = true
	warn("[SleeperService] " .. message)
end

local function trace(message: string)
	if SPAWNING.Trace then
		print("[Sleepers] " .. message)
	end
end

-- ════════════════════════════════════════════════════════════════════════════
--  What the round is doing
-- ════════════════════════════════════════════════════════════════════════════

--[[ A wave of a running co-op round, from FirstWave on. Not a breather: a nest
     laid during the calm would be the calm's own ambush, and the calm is what
     makes the next wave land. ]]
local function roundAllowsNests(): boolean
	if not CONFIG.Enabled then
		return false
	end
	local round = Registry.find("RoundService")
	if not round or typeof(round.isRunning) ~= "function" or not round:isRunning() then
		return false
	end
	if typeof(round.getMode) == "function" and round:getMode() == GameModeConfig.Modes.Versus then
		return false
	end
	if typeof(round.isBreather) == "function" and round:isBreather() then
		return false
	end
	local wave = if typeof(round.getWaveIndex) == "function" then round:getWaveIndex() else 0
	return wave >= CONFIG.FirstWave
end

local function survivorCharacters(): { Model }
	local survivors = Registry.find("SurvivorService")
	if not survivors or typeof(survivors.getSurvivorCharacters) ~= "function" then
		return {}
	end
	return survivors:getSurvivorCharacters()
end

local function nearestDistance(position: Vector3, characters: { Model }): number
	local best = math.huge
	for _, character in characters do
		local root = RigUtil.getRoot(character)
		if root then
			local distance = (root.Position - position).Magnitude
			if distance < best then
				best = distance
			end
		end
	end
	return best
end

local function nearestCharacter(position: Vector3, characters: { Model }): Model?
	local best, bestDistance = nil, math.huge
	for _, character in characters do
		local root = RigUtil.getRoot(character)
		if root and RigUtil.isAlive(character) then
			local distance = (root.Position - position).Magnitude
			if distance < bestDistance then
				best, bestDistance = character, distance
			end
		end
	end
	return best
end

-- ════════════════════════════════════════════════════════════════════════════
--  Laying a nest
-- ════════════════════════════════════════════════════════════════════════════

local function anchorPosition(instance: Instance): Vector3?
	if instance:IsA("BasePart") then
		return instance.Position
	elseif instance:IsA("Model") then
		return instance:GetPivot().Position
	end
	return nil
end

--[[ Every crate and shelf in the loaded map that a nest could be laid beside:
     inside the distance band, clear of Witches and of other nests. Shuffled,
     so the same map does not hide its nests in the same rooms every round. ]]
local function candidateAnchors(characters: { Model }): { Vector3 }
	local maps = Registry.find("MapService")
	local root = if maps and typeof(maps.getCurrentRoot) == "function" then maps:getCurrentRoot() else nil
	if not root then
		return {}
	end

	local infected = Registry.find("InfectedService")
	local witches: { Vector3 } = {}
	if infected and typeof(infected.getAlive) == "function" then
		for _, model in infected:getAlive(Enums.Infected.Witch) do
			local witchRoot = RigUtil.getRoot(model)
			if witchRoot then
				table.insert(witches, witchRoot.Position)
			end
		end
	end

	local found: { Vector3 } = {}
	for _, tag in { AMMO_CRATE_TAG, ITEM_SPAWN_TAG } do
		for _, tagged in CollectionService:GetTagged(tag) do
			if not tagged:IsDescendantOf(root) then
				continue
			end
			local position = anchorPosition(tagged)
			if not position then
				continue
			end
			local distance = nearestDistance(position, characters)
			if distance < CONFIG.MinDistance or distance > CONFIG.MaxDistance then
				continue
			end
			local clear = true
			for _, witch in witches do
				if (witch - position).Magnitude < CONFIG.WitchClearance then
					clear = false
					break
				end
			end
			for _, nest in nests do
				if clear and (nest.centre - position).Magnitude < CONFIG.NestClearance then
					clear = false
				end
			end
			if clear then
				table.insert(found, position)
			end
		end
	end

	for index = #found, 2, -1 do
		local swap = random:NextInteger(1, index)
		found[index], found[swap] = found[swap], found[index]
	end
	return found
end

--[[ How many sleepers this nest gets: the configured range, scaled by the same
     headcount row the horde uses, floored, and capped by the room the Commons
     ceiling has left once the active horde's headroom is kept back. ]]
local function nestSize(infected: any): number
	local survivors = Registry.find("SurvivorService")
	local roster = if survivors and typeof(survivors.getRosterCount) == "function"
		then survivors:getRosterCount()
		else 4
	local crew = GameModeConfig.headcountRow(roster)
	local wanted = random:NextInteger(CONFIG.NestSizeMin, CONFIG.NestSizeMax)
	local size = math.max(math.floor(wanted * crew.population + 0.5), CONFIG.NestSizeFloor)

	local definition = InfectedConfig.get(COMMON)
	local ceiling = if definition
		then ModifierConfig.maxAliveFor(Workspace, COMMON, definition.maxAlive)
		else 60
	local room = ceiling - infected:getCount(COMMON) - CONFIG.HordeHeadroom
	return math.min(size, room)
end

local function facing(from: Vector3): CFrame
	local yaw = random:NextNumber() * math.pi * 2
	return CFrame.new(from) * CFrame.Angles(0, yaw, 0)
end

--[[ Lays one nest, or returns nil when there is no legal place or no room for
     one right now. `reason` is "wave" or "dark", for the trace line and for
     how long the nest waits before it gives up. ]]
local function layNest(reason: string): any?
	if #nests >= CONFIG.MaxNests then
		return nil
	end
	local infected = Registry.find("InfectedService")
	if not infected or typeof(infected.setDormant) ~= "function" then
		warnOnce("noinfected", "InfectedService cannot hold sleepers; no nests this server")
		return nil
	end

	local size = nestSize(infected)
	if size < CONFIG.NestSizeFloor then
		return nil
	end

	local characters = survivorCharacters()
	if #characters == 0 then
		return nil
	end

	--[[ The centre is cleared by the same search the horde uses, anchored on the
	     crate or shelf: the survivor minimum and the out-of-sight rule still
	     apply, so a nest is never laid where somebody can watch it appear. ]]
	local options = {
		anchor = Vector3.zero,
		ringMin = 0,
		minDistance = SPAWNING.MinDistanceFromSurvivor,
		maxDistance = CONFIG.NestSpread * 2,
		requireOutOfSight = true,
		attempts = CENTRE_ATTEMPTS,
		kind = COMMON,
	}
	local centre: Vector3? = nil
	local tries = 0
	for _, anchor in candidateAnchors(characters) do
		if tries >= MAX_ANCHOR_TRIES then
			break
		end
		tries += 1
		options.anchor = anchor
		local position = SpawnPlacement.find(characters, options)
		if position then
			centre = position
			break
		end
	end
	if not centre then
		return nil
	end

	local nest = {
		centre = centre,
		bodies = {},
		hurt = {},
		laidAt = os.clock(),
		wakeAt = os.clock() + CONFIG.GiveUpAfter,
		reason = reason,
	}

	for index = 1, size do
		local spot: Vector3? = if index == 1 then centre else nil
		for _ = 1, SCATTER_TRIES do
			if spot then
				break
			end
			local bearing = random:NextNumber() * math.pi * 2
			local spread = CONFIG.NestSpread * math.sqrt(random:NextNumber())
			local scattered = centre + Vector3.new(math.cos(bearing) * spread, 0, math.sin(bearing) * spread)
			spot = SpawnPlacement.settle(scattered, COMMON)
		end
		if not spot then
			continue
		end
		local model = infected:spawn(COMMON, spot, facing(spot))
		if model then
			if infected:setDormant(model, true) then
				table.insert(nest.bodies, model)
				local humanoid = model:FindFirstChildOfClass("Humanoid")
				nest.hurt[model] = if humanoid then humanoid.Health else 0
			else
				infected:despawn(model)
			end
		end
	end

	--[[ A nest of one is not a nest; it is a Common standing still. Two is the
	     least that reads as a group waking. ]]
	if #nest.bodies < 2 then
		for _, model in nest.bodies do
			infected:despawn(model)
		end
		return nil
	end

	--[[ A nest laid in the dark waits for the lights. The event's own end stamp
	     is server time, and the timer here is os.clock, so the wait is carried
	     across as a duration. ]]
	if reason == "dark" then
		local endsAt = Attributes.get(Workspace, GA.EventEndsAt, 0)
		local remaining = if typeof(endsAt) == "number" and endsAt > 0
			then endsAt - Workspace:GetServerTimeNow()
			else 0
		nest.wakeAt = os.clock() + math.max(remaining + CONFIG.BlackoutGrace, CONFIG.GiveUpAfter)
	end

	table.insert(nests, nest)
	trace(
		string.format(
			"nest of %d laid (%s), %d studs from the team",
			#nest.bodies,
			reason,
			math.floor(nearestDistance(centre, characters))
		)
	)
	return nest
end

-- ════════════════════════════════════════════════════════════════════════════
--  Waking
-- ════════════════════════════════════════════════════════════════════════════

--[[ The nest rises: one shriek for the group, every sleeper back on its feet
     facing its own nearest survivor, and RiseTime of nothing before it moves.
     The stagger is the telegraph: it holds the body still, refuses the swing
     a rising body would otherwise get for free, and hands back to the chase
     the moment it ends. ]]
local function wake(nest: any, why: string)
	local index = table.find(nests, nest)
	if index then
		table.remove(nests, index)
	end

	local infected = Registry.find("InfectedService")
	if not infected then
		return
	end
	local characters = survivorCharacters()
	local audio = Registry.find("AudioService")
	local shrieked = false
	local woke = 0

	for _, model in nest.bodies do
		if not model.Parent or not infected:isTracked(model) then
			continue
		end
		infected:setDormant(model, false)
		woke += 1
		local brain = infected:getBrain(model)
		local root = RigUtil.getRoot(model)
		if brain and root then
			local target = nearestCharacter(root.Position, characters)
			if target then
				brain:setTarget(target)
			end
			brain:stagger(CONFIG.RiseTime)
			if audio and not shrieked then
				shrieked = true
				audio:play("Infected", "CommonAlert", root)
			end
		end
	end

	trace(
		string.format(
			"nest of %d woke (%s) after %ds asleep",
			woke,
			why,
			math.floor(os.clock() - nest.laidAt)
		)
	)
end

local function wakeAll(why: string)
	for index = #nests, 1, -1 do
		local nest = nests[index]
		if nest then
			wake(nest, why)
		end
	end
end

--[[ Forgets every nest without waking it: the round is over and the bodies are
     the round's to clear. ]]
local function forgetAll()
	table.clear(nests)
end

--[[ Why this nest should wake now, or nil. Hurt first, because it is the
     cheapest and the one that must never be missed: a sleeper being shot at
     while its neighbours doze is the bug this feature would be remembered for. ]]
local function wakeReason(nest: any, now: number, snapshot: any): string?
	local infected = Registry.find("InfectedService")
	local living = 0
	for _, model in nest.bodies do
		if not model.Parent or (infected and not infected:isTracked(model)) then
			return "a sleeper died"
		end
		local humanoid = model:FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid.Health < (nest.hurt[model] or humanoid.MaxHealth) then
			return "a sleeper was hurt"
		end
		living += 1
	end
	if living == 0 then
		return "nobody left"
	end

	if now >= nest.wakeAt then
		return "gave up waiting"
	end

	if not snapshot then
		return nil
	end
	local hearingSquared = CONFIG.HearingRadius * CONFIG.HearingRadius
	for index = 1, snapshot.count do
		local entry = snapshot.entries[index]
		if not entry or not entry.character or not entry.character.Parent then
			continue
		end
		local position = entry.position

		if
			entry.noiseAt > 0
			and now - entry.noiseAt <= CONFIG.ShotMemory
			and (position - nest.centre).Magnitude ^ 2 <= hearingSquared
		then
			return "gunfire"
		end

		local crouching = entry.player ~= nil
			and entry.player:GetAttribute(Attributes.Player.IsCrouching) == true
		local reach = if crouching then CONFIG.CrouchContactRadius else CONFIG.ContactRadius
		local reachSquared = reach * reach
		for _, model in nest.bodies do
			local root = model.PrimaryPart or RigUtil.getRoot(model)
			if root and (root.Position - position).Magnitude ^ 2 <= reachSquared then
				return "contact"
			end
		end
	end
	return nil
end

local function scan()
	if #nests == 0 then
		return
	end
	local infected = Registry.find("InfectedService")
	local snapshot = if infected and typeof(infected.getSurvivorSnapshot) == "function"
		then infected:getSurvivorSnapshot()
		else nil
	local now = os.clock()
	for index = #nests, 1, -1 do
		local nest = nests[index]
		if nest then
			local why = wakeReason(nest, now, snapshot)
			if why then
				wake(nest, why)
			end
		end
	end
end

-- ════════════════════════════════════════════════════════════════════════════
--  Lifecycle
-- ════════════════════════════════════════════════════════════════════════════

--[[ The top of a wave: one roll for one nest. ]]
local function onWave()
	if not roundAllowsNests() then
		return
	end
	if random:NextNumber() < CONFIG.WaveChance then
		layNest("wave")
	end
end

--[[ The lights going out, and coming back. Every Blackout or Power Failure
     rolls each free nest slot, and its END wakes every nest still asleep. ]]
local function onEvent()
	local current = tostring(Workspace:GetAttribute(GA.EventId) or "")
	local previous = lastEventId
	lastEventId = current
	if current == previous then
		return
	end

	if DARK_EVENTS[previous] then
		--[[ Only into a round that is still being played. An event is also
		     cleared when a round ends, and a nest woken onto a scoreboard
		     would chase people who have already won. ]]
		local round = Registry.find("RoundService")
		if round and typeof(round.isRunning) == "function" and round:isRunning() then
			wakeAll("the lights came back on")
		else
			forgetAll()
		end
	end
	if DARK_EVENTS[current] and roundAllowsNests() then
		for _ = 1, CONFIG.MaxNests do
			if random:NextNumber() < CONFIG.BlackoutChance then
				layNest("dark")
			end
		end
	end
end

function SleeperService:getNestCount(): number
	return #nests
end

--[[ Lays a nest now, ignoring the dice but not the rules. For a developer
     testing one, and for nothing else. ]]
function SleeperService:forceNest(): boolean
	if not roundAllowsNests() then
		return false
	end
	return layNest("forced") ~= nil
end

function SleeperService:init()
	table.clear(nests)
	scanAccumulator = 0
	lastEventId = tostring(Workspace:GetAttribute(GA.EventId) or "")
end

function SleeperService:start()
	local round = Registry.find("RoundService")
	if round then
		if round.waveChanged then
			serviceTrove:add(round.waveChanged:connect(function(index: number)
				-- Deferred one step, so the wave's own budget and spawns land
				-- first and the nest is measured against the team that is there.
				if typeof(index) == "number" and index >= CONFIG.FirstWave then
					task.defer(onWave)
				end
			end))
		end
		if round.roundEnded then
			serviceTrove:add(round.roundEnded:connect(forgetAll))
		end
	end

	local maps = Registry.find("MapService")
	if maps and maps.mapChanged then
		serviceTrove:add(maps.mapChanged:connect(forgetAll))
	end

	serviceTrove:connect(Workspace:GetAttributeChangedSignal(GA.EventId), onEvent)

	serviceTrove:connect(RunService.Heartbeat, function(dt: number)
		--[[ A paused game stands the horde down, and its sleepers' patience
		     with it: every give-up timer is pushed back by the time paused, so
		     nothing wakes into a pause or the moment one ends. ]]
		local infected = Registry.find("InfectedService")
		if infected and typeof(infected.isPaused) == "function" and infected:isPaused() then
			for _, nest in nests do
				nest.wakeAt += dt
			end
			return
		end

		scanAccumulator += dt
		if scanAccumulator < CONFIG.ScanInterval then
			return
		end
		scanAccumulator = 0
		scan()
	end)
end

function SleeperService:destroy()
	serviceTrove:destroy()
	forgetAll()
end

Registry.register("SleeperService", SleeperService)

return SleeperService
