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
	    the dark turns and screams the moment the lights return (but not when
	    Campaign's POWER ON is what stopped the event: see onEvent);
	  * nobody has come near them for GiveUpAfter seconds, and then they walk in
	    as a second front, so no frozen crowd is ever left in the level.

	── WHERE THE WORK IS ─────────────────────────────────────────────────────
	This file decides where nests go and when they wake. A sleeping body is an
	ordinary tracked Common with its brain stood down (InfectedBrain.setDormant),
	counted by InfectedService so the Director can leave sleepers out of the
	horde it paces: a nest never thins the fight the team is already in. The
	maroon reaper skips them, because standing still is their job.

	── HEARD FIRST ───────────────────────────────────────────────────────────
	One of them breathes, slow and loud enough for a room, so that a team hears a
	nest before it sees it; whoever plays without sound reads it once. They wake with
	a shriek of their own. Both used to be the horde's cry, or nothing.

	In Campaign the nests lie by the next light tower, where the team is going, and
	never within TowerClear of what opens it. Laid anywhere, two in three were never
	met and only gave up waiting.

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
local AudioConfig = require(Shared.Config.AudioConfig)
local CampaignConfig = require(Shared.Config.CampaignConfig)
local DirectorConfig = require(Shared.Config.DirectorConfig)
local Enums = require(Shared.Enums)
local EventConfig = require(Shared.Config.EventConfig)
local GameModeConfig = require(Shared.Config.GameModeConfig)
local HardnessConfig = require(Shared.Config.HardnessConfig)
local InfectedConfig = require(Shared.Config.InfectedConfig)
local MapConfig = require(Shared.Config.MapConfig)
local ModifierConfig = require(Shared.Config.ModifierConfig)
local RigUtil = require(Shared.Util.RigUtil)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Trove = require(Shared.Util.Trove)

local SpawnPlacement = require(script.Parent.SpawnPlacement)

local CONFIG = DirectorConfig.Sleepers
local SPAWNING = DirectorConfig.Spawning
local GA = Attributes.Game

local COMMON = Enums.Infected.Common
-- Their two sounds, by their rows in AudioConfig.Infected.
local BREATH = "SleeperBreath"
local SHRIEK = "SleeperWake"
local ITEM_SPAWN_TAG = "FL_ItemSpawn"
local AMMO_CRATE_TAG = MapConfig.AmmoCrates.Tag

--[[ The two events that put the lights out (EventConfig's list, which the
     director also reads to keep them out of Classic's final wave). Their
     ending is the wake-up call. ]]
local DARK_EVENTS = EventConfig.DarkEvents

--[[ Campaign states in which the lights coming back are POWER ON, not a
     blackout ending: onPowerOn moves to Finale and then resets the director,
     which stops any event that is running. ]]
local POWERED_STATES = table.freeze({ Finale = true, Cutscene = true, Ended = true })

--[[ Candidate anchors tried per nest before giving up for now. Each try is one
     anchored placement search, so this is the cost ceiling of a placement. ]]
local MAX_ANCHOR_TRIES = 6
local JOB_ANCHOR_TRIES = 8 -- for the radio's job, three times a round at most

--[[ Attempts for the search that clears a nest's centre. Smaller than the
     horde's, because the area is small and the anchors are many. ]]
local CENTRE_ATTEMPTS = 12

--[[ Tries per sleeper at a scattered spot before the body is left out. ]]
local SCATTER_TRIES = 3

--[[ Sleepers built per frame, across every nest being laid: the ceiling the
     Director's spawn queue keeps, MAX_SPAWNS_PER_TICK, for the same reason. ]]
local SPAWNS_PER_FRAME = 2

local SleeperService = {}

local serviceTrove = Trove.new()
local random = Random.new()

--[[ The nests asleep right now, or still being built. Each is
     { centre, bodies = { Model }, hurt = { [Model]: number }, pending = { Vector3 }?,
       reason, laidAt, wakeAt, darkUntil? } ]]
local nests: { any } = {}

--[[ Woken sleepers still on their way to the team: model -> when to stop
     re-forcing its target. See wake. ]]
local hunters: { [Model]: number } = {}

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

--[[ Where Campaign's team is going next: what the next tower's puzzle wants found, or the tower itself. Nil in any
     other mode, and once there is no tower left to light. ]]
local function nextPlace(campaign: any): Vector3?
	for _, tower in campaign:getContext().towers do
		if tower.isTarget and not tower.everLit then
			local puzzle = tower.puzzle
			local home = if puzzle and not puzzle.solved then puzzle.home else nil
			return if home then home.Position else tower.site.position
		end
	end
	return nil
end

--[[ Every crate and shelf in the loaded map that a nest could be laid beside:
     inside the distance band, clear of Witches and of other nests. Shuffled,
     so the same map does not hide its nests in the same rooms every round; in
     Campaign the nearest to where the team is going first. ]]
local function candidateAnchors(characters: { Model }, near: number?, far: number?): { Vector3 }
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

	local going: Vector3? = nil

	--[[ Campaign's lit light towers are the team's ground: no nest is laid
	     within Towers.NestClearance of one. Empty in every other mode, so the
	     clearance below is exactly the one it always was. ]]
	local lit: { Vector3 } = {}
	local round = Registry.find("RoundService")
	if round and typeof(round.getMode) == "function" and round:getMode() == GameModeConfig.Modes.Campaign then
		local campaign = Registry.find("CampaignService")
		if campaign and typeof(campaign.getLitPositions) == "function" then
			local ok, positions = pcall(campaign.getLitPositions, campaign)
			lit = if ok and typeof(positions) == "table" then positions else {}
			going = nextPlace(campaign)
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
			if distance < (near or CONFIG.MinDistance) or distance > (far or CONFIG.MaxDistance) then
				continue
			end
			local clear = not going or (going - position).Magnitude >= CONFIG.TowerClear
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
			for _, light in lit do
				if
					clear
					and typeof(light) == "Vector3"
					and (light - position).Magnitude < CampaignConfig.Towers.NestClearance
				then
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
	if going then
		table.sort(found, function(a, b)
			return (a - going).Magnitude < (b - going).Magnitude
		end)
	end
	return found
end

--[[ How many sleepers this nest gets: the configured range, scaled by the same
     headcount row the horde uses, floored, and capped by the room the Commons
     ceiling has left once the active horde's headroom is kept back. ]]
local function nestSize(infected: any, asked: number?): number
	local survivors = Registry.find("SurvivorService")
	local roster = if survivors and typeof(survivors.getRosterCount) == "function"
		then survivors:getRosterCount()
		else 4
	local crew = GameModeConfig.headcountRow(roster)
	local wanted = random:NextInteger(CONFIG.NestSizeMin, CONFIG.NestSizeMax)
	local size = asked
		or math.max(
			math.floor(wanted * crew.population * HardnessConfig.current().populationScale + 0.5),
			CONFIG.NestSizeFloor
		)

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
     one right now. `reason` is "wave", "dark" or "forced", for the trace line;
     `darkFor` is how long the lights will be out, for a nest laid in the dark, and `asked` is what the radio's job
     wants of it (layFor).

     Only the SEARCH happens here. The bodies are built from `pending` a couple
     per frame (see buildPending), the same ceiling the Director's spawn queue
     keeps, so a Blackout that lays two nests is not twenty rigs in one frame. ]]
local function layNest(
	reason: string,
	darkFor: number?,
	asked: { size: number, near: number, far: number }?
): any?
	if #nests >= CONFIG.MaxNests then
		return nil
	end
	local infected = Registry.find("InfectedService")
	if not infected or typeof(infected.setDormant) ~= "function" then
		warnOnce("noinfected", "InfectedService cannot hold sleepers; no nests this server")
		return nil
	end

	local size = nestSize(infected, if asked then asked.size else nil)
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
	for _, anchor in
		candidateAnchors(characters, if asked then asked.near else nil, if asked then asked.far else nil)
	do
		if tries >= (if asked then JOB_ANCHOR_TRIES else MAX_ANCHOR_TRIES) then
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

	--[[ Every spot decided now, while the survey the centre's search built is
	     still the team's current view: each scattered spot is settled onto the
	     centre's floor and must be hidden too. A spot that fails all its tries
	     is left out, so a nest in a tight corner is simply a smaller nest. ]]
	local spots: { Vector3 } = { centre }
	for _ = 2, size do
		for _ = 1, SCATTER_TRIES do
			local bearing = random:NextNumber() * math.pi * 2
			local spread = CONFIG.NestSpread * math.sqrt(random:NextNumber())
			local scattered = centre + Vector3.new(math.cos(bearing) * spread, 0, math.sin(bearing) * spread)
			local spot = SpawnPlacement.settle(scattered, COMMON)
			if spot and not SpawnPlacement.wouldBeSeen(spot, COMMON) then
				table.insert(spots, spot)
				break
			end
		end
	end

	--[[ A nest of one is not a nest; it is a Common standing still. Two is the
	     least that reads as a group waking. ]]
	if #spots < 2 then
		return nil
	end

	local nest = {
		centre = centre,
		bodies = {},
		hurt = {},
		pending = spots,
		reason = reason,
		laidAt = os.clock(),
		wakeAt = math.huge, -- set when the last body stands; see buildPending
		--[[ A nest laid in the dark waits for the lights. The length comes from
		     the event's own definition rather than its published end stamp,
		     which is written after the id this was reacting to. ]]
		darkUntil = if darkFor then os.clock() + darkFor else nil,
	}
	table.insert(nests, nest)
	return nest
end

--[[ Builds the bodies of every nest still being laid, at most SPAWNS_PER_FRAME
     a frame across all of them. A nest is scanned for waking only once it is
     whole, and its give-up timer starts then. ]]
local function buildPending()
	local infected = Registry.find("InfectedService")
	if not infected then
		return
	end
	local budget = SPAWNS_PER_FRAME
	for index = #nests, 1, -1 do
		local nest = nests[index]
		local pending = nest and nest.pending
		if not pending then
			continue
		end
		while budget > 0 and #pending > 0 do
			budget -= 1
			local spot = table.remove(pending, 1)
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
		if #pending > 0 then
			return
		end

		nest.pending = nil
		if #nest.bodies < 2 then
			for _, model in nest.bodies do
				infected:despawn(model)
			end
			table.remove(nests, index)
			continue
		end
		local now = os.clock()
		nest.laidAt = now
		nest.wakeAt = now + CONFIG.GiveUpAfter
		local audio = Registry.find("AudioService")
		local sleeper = RigUtil.getRoot(nest.bodies[1])
		nest.breath = if audio and sleeper then audio:play("Infected", BREATH, sleeper) else nil
		if nest.darkUntil then
			nest.wakeAt = math.max(nest.darkUntil + CONFIG.BlackoutGrace, nest.wakeAt)
		end
		trace(
			string.format(
				"nest of %d laid (%s), %d studs from the team",
				#nest.bodies,
				nest.reason,
				math.floor(nearestDistance(nest.centre, survivorCharacters()))
			)
		)
	end
end

-- ════════════════════════════════════════════════════════════════════════════
--  Waking
-- ════════════════════════════════════════════════════════════════════════════

local function tellNear(key: string, position: Vector3, reach: number)
	Remotes.fireInRange("InfectedCue", position, reach, { key = key, position = position })
end

-- The breathing stops. AudioService takes back the voice of a sound that is gone.
local function hold(nest: any)
	if nest.breath then
		nest.breath:Destroy()
		nest.breath = nil
	end
end

--[[ The nest rises: one shriek for the group, every sleeper back on its feet
     facing its own nearest survivor, and RiseTime of nothing before it moves.
     The stagger is the telegraph: it holds the body still, refuses the swing
     a rising body would otherwise get for free, and hands back to the chase
     the moment it ends.

     Then it HUNTS. A forced target lasts one loseInterestTime (six seconds for
     a Common), and a nest is laid out of sight and up to 220 studs away, so a
     nest that woke on its timer or on the lights used to lose interest a third
     of the way there and stand idle where it was, counted as horde. Each woken
     body is re-forced onto its target every scan until it is within
     HuntRelease of a survivor, where the brain's own senses take over, or
     HuntFor runs out. ]]
local function wake(nest: any, why: string)
	local index = table.find(nests, nest)
	if index then
		table.remove(nests, index)
	end
	hold(nest)
	-- Anything not yet built stays unbuilt: the nest is up.
	nest.pending = nil

	local infected = Registry.find("InfectedService")
	if not infected then
		return
	end
	local characters = survivorCharacters()
	local audio = Registry.find("AudioService")
	local shrieked = false
	local woke = 0
	local huntUntil = os.clock() + CONFIG.HuntFor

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
			hunters[model] = huntUntil
			if audio and not shrieked then
				shrieked = true
				local cue = AudioConfig.Infected[SHRIEK]
				if audio:playOn(cue, root) then
					tellNear(SHRIEK, root.Position, cue.rollOffMax * AudioConfig.CaptionReach)
				end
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
	for _, nest in nests do
		hold(nest)
	end
	table.clear(nests)
	table.clear(hunters)
end

--[[ Keeps every recently woken sleeper on a survivor until it is close enough
     to see or hear one for itself. Its current target is kept while it is
     still in the fight, so a body is never flipped between two survivors. ]]
local function refreshHunters(now: number)
	if next(hunters) == nil then
		return
	end
	local infected = Registry.find("InfectedService")
	if not infected then
		table.clear(hunters)
		return
	end
	local characters = survivorCharacters()
	local releaseSquared = CONFIG.HuntRelease * CONFIG.HuntRelease
	for model, untilAt in hunters do
		local brain = if model.Parent and infected:isTracked(model) then infected:getBrain(model) else nil
		local root = RigUtil.getRoot(model)
		if not brain or not root or now >= untilAt then
			hunters[model] = nil
			continue
		end
		local target = brain:getTarget()
		local targetRoot = if target
				and target.Parent
				and RigUtil.isAlive(target)
			then RigUtil.getRoot(target)
			else nil
		if not targetRoot or not table.find(characters, target) then
			target = nearestCharacter(root.Position, characters)
			targetRoot = if target then RigUtil.getRoot(target) else nil
		end
		if not target or not targetRoot then
			hunters[model] = nil
			continue
		end
		local delta = targetRoot.Position - root.Position
		if delta:Dot(delta) <= releaseSquared then
			hunters[model] = nil
			continue
		end
		brain:setTarget(target)
	end
end

--[[ The words for the breathing, once a nest, as somebody comes near enough to hear it well. ]]
local function sayBreathing(nest: any, snapshot: any)
	for index = 1, snapshot.count do
		local entry = snapshot.entries[index]
		if (entry.position - nest.centre).Magnitude <= CONFIG.BreathSaid then
			nest.said = true
			tellNear(BREATH, nest.centre, CONFIG.BreathSaid)
			return
		end
	end
end

--[[ Why this nest should wake now, or nil. Hurt first, because it is the
     cheapest and the one that must never be missed: a sleeper being shot at
     while its neighbours doze is the bug this feature would be remembered for.
     Gunfire is not here: it wakes a nest the moment the shot lands, in onShot. ]]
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
	for index = 1, snapshot.count do
		local entry = snapshot.entries[index]
		if not entry or not entry.character or not entry.character.Parent then
			continue
		end
		local position = entry.position
		-- With the key held down a slide is a crouch as well, and nobody sneaks at that speed.
		local crouching = entry.player ~= nil
			and entry.player:GetAttribute(Attributes.Player.IsCrouching) == true
			and entry.player:GetAttribute(Attributes.Player.IsSliding) ~= true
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
	local now = os.clock()
	refreshHunters(now)
	if #nests == 0 then
		return
	end
	local infected = Registry.find("InfectedService")
	local snapshot = if infected and typeof(infected.getSurvivorSnapshot) == "function"
		then infected:getSurvivorSnapshot()
		else nil
	for index = #nests, 1, -1 do
		local nest = nests[index]
		if nest and not nest.pending then
			local why = wakeReason(nest, now, snapshot)
			if why then
				wake(nest, why)
			elseif snapshot and not nest.said then
				sayBreathing(nest, snapshot)
			end
		end
	end
end

--[[ A shot the server accepted, from BallisticsService.fired. The real shot
     rather than the horde's noise ping, which is an ammo count going DOWN and
     so also fires for a weapon swap: picking up the shotgun on the very shelf
     a nest guards would have woken it. Melee is quiet, which is the other half
     of sneaking, and a suppressor is quieter than a gun: it is heard as much
     nearer as the horde hears it. ]]
local function onShot(shooter: Player, _weaponId: string, definition: any)
	if #nests == 0 or typeof(shooter) ~= "Instance" then
		return
	end
	if typeof(definition) == "table" and definition.fireMode == "Melee" then
		return
	end
	local root = shooter.Character and RigUtil.getRoot(shooter.Character)
	if not root then
		return
	end
	local hearing = CONFIG.HearingRadius
		* (if typeof(definition) == "table" then definition.quiet or 1 else 1)
	local hearingSquared = hearing * hearing
	for index = #nests, 1, -1 do
		local nest = nests[index]
		if nest and not nest.pending then
			local delta = root.Position - nest.centre
			if delta:Dot(delta) <= hearingSquared then
				wake(nest, "gunfire")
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
			--[[ Not when POWER ON is what ended it. Campaign's finale state is
			     written before onPowerOn resets the director, so it is already
			     there whichever way this signal is delivered. Every nest waking
			     at once on top of POWER ON's own horde is a spike nobody
			     configured, so they sleep on and wake on their own terms:
			     gunfire, a touch, a hurt sleeper, or GiveUpAfter. Forgetting
			     them (forgetAll) would be worse mid-round: the bodies would
			     stand frozen for the rest of it, still counted against the
			     horde's ceiling, deaf to shots because only a nest on the list
			     is ever checked. ]]
			if POWERED_STATES[tostring(Workspace:GetAttribute(GA.CampaignState) or "")] then
				trace("POWER ON stopped the dark; the nests sleep on")
			else
				wakeAll("the lights came back on")
			end
		else
			forgetAll()
		end
	end
	if DARK_EVENTS[current] and roundAllowsNests() then
		local definition = EventConfig.get(current)
		local darkFor = if definition and typeof(definition.duration) == "number"
			then definition.duration
			else 0
		--[[ One search per frame: each is up to six anchored placement
		     searches, and two in the same frame is a hitch nobody needs. ]]
		for slot = 1, CONFIG.MaxNests do
			if random:NextNumber() < CONFIG.BlackoutChance then
				task.delay((slot - 1) * 0.1, function()
					if lastEventId == current and roundAllowsNests() then
						layNest("dark", darkFor)
					end
				end)
			end
		end
	end
end

--[[ Sends one body at whoever is nearest, and keeps it on somebody until it can see them for itself: what a woken
     sleeper gets, for a wall of the wave's that sets out from as far away (Director/WaveShape). ]]
function SleeperService:hunt(model: Model)
	local infected = Registry.find("InfectedService")
	if infected and infected:isTracked(model) then
		hunters[model] = os.clock() + CONFIG.HuntFor -- and refreshHunters gives it somebody within a scan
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

--[[ For the radio's job (Events/Jobs/Nest), which comes in a break and before the first wave the dice have one for.
     How many of `size` there is room for now, 0 when that is too few for a nest, ... ]]
function SleeperService:roomFor(size: number): number
	local infected = Registry.find("InfectedService")
	if not (CONFIG.Enabled and infected and typeof(infected.setDormant) == "function") then
		return 0
	elseif #nests >= CONFIG.MaxNests then
		return 0
	end
	local room = nestSize(infected, size)
	return if room >= CONFIG.NestSizeFloor then room else 0
end

--[[ ... one laid now, `near` to `far` studs from the nearest survivor, or nil when there is no place. The nest itself, to
     be read: `centre`, `bodies`, and `pending` until they all stand there. ... ]]
function SleeperService:layFor(size: number, near: number, far: number): any?
	if self:roomFor(size) == 0 then
		return nil
	end
	return layNest("job", nil, { size = size, near = near, far = far })
end

-- ... and whether it is still asleep.
function SleeperService:isAsleep(nest: any): boolean
	return table.find(nests, nest) ~= nil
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

	local ballistics = Registry.find("BallisticsService")
	if ballistics and ballistics.fired then
		serviceTrove:add(ballistics.fired:connect(onShot))
	else
		warnOnce("noballistics", "BallisticsService.fired is missing; gunfire will not wake nests")
	end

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

		buildPending()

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
