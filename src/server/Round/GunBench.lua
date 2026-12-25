--!nonstrict
--[[
	GunBench — the gunsmith's workbench as a thing in the world: one on every map, in Classic and Campaign.

	In the quiet between two waves a team goes there, and whoever uses it gets the bench on their own screen
	(UI/Gunsmith, opened by Economy/GunsmithService). This file is the bench itself: where it stands, whether
	it can be used, who is at it, and that everybody at it is on their feet again before anything comes.

	── WHERE IT COMES FROM AND WHERE IT GOES ───────────────────────────────────
	Its place belongs to the map. MapService hands every map it loads over here (`adopt`) before anybody
	counts its parts, and the author's marker, if there is one, is read and taken out. The search for a place
	(Level/BenchSpot) then runs a little a frame, once, and what it found is good for as long as that map is
	up: a map that is voted for again is not loaded again.

	The bench belongs to the round. LevelService puts it up with the survivors' places (`place`), so it stands
	before Wally, the light towers and the shelves' items are put down, and all of those can keep off it. When
	the round ends it goes. It is no part of the map: nothing that breaks, paints or counts a map's parts ever
	meets it.

	── OPEN AND SHUT ───────────────────────────────────────────────────────────
	Open is in the quiet: the preparation and the breathers, until UP_AT seconds before a wave. Its lamp says
	so, and the prompt of every screen (Attributes.GunBench.Open). Campaign's finale has no breathers, so from
	POWER ON to the end it is shut.

	── WHO IS AT IT ────────────────────────────────────────────────────────────
	Any number of them at once, each with a screen of their own. They are got up by the clock, by a wave that
	begins, by any hit, when they are no longer on their feet, when they are LEASH studs away from it, when
	they leave and when the round does. A screen can also be closed on its owner's side, and nothing comes up
	for that: they stand at the bench until they walk away, which harms nobody. `isAt` is what GunsmithService
	asks before it changes a gun in somebody's hands.

	── AND NOBODY IS EVER HELD THERE ───────────────────────────────────────────
	The server never anchors or slows whoever sits down. What holds their body still is their own screen, and
	that lets go by itself when it closes. All this file has to be sure of is that the word to close is sent,
	whatever goes wrong; so every step for one player is guarded and a step that fails gets them up.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local Enums = require(Shared.Enums)
local GameModeConfig = require(Shared.Config.GameModeConfig)
local MapConfig = require(Shared.Config.MapConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Trove = require(Shared.Util.Trove)

local BenchRoom = require(Shared.Util.BenchRoom)
local BenchSpot = require(script.Parent.Parent.Level.BenchSpot)
local GunBenchModel = require(script.Parent.Parent.Assets.GunBenchModel)
local Intro = require(script.Parent.Campaign.Intro)

local RULES = MapConfig.GunBench
local GA = Attributes.Game
local PA = Attributes.Player
local STATE = Enums.SurvivorState

local MODES = {
	[GameModeConfig.Modes.Classic] = true,
	[GameModeConfig.Modes.Campaign] = true,
}
local QUIET = { Prep = true, Breather = true }

-- On their feet and nobody's: SurvivorService's own two (_isUpright).
local UPRIGHT = { [STATE.Healthy] = true, [STATE.Hurt] = true }

local STEP_INTERVAL = 0.1
-- What a search may take of one frame, in seconds.
local SHARE = 0.002

--[[ Seconds before a wave: when somebody at the bench is told, and when they are got up. Three is what it
     takes to turn round and have the gun up. The breathers are 10 to 15 seconds long, so an earlier word than
     this would be there before one has sat down. ]]
local WARN_AT = 6
local UP_AT = 3
-- How far from the bench's own box somebody can be before they are no longer at it.
local LEASH = 8
-- Presses closer together than this are one.
local AGAIN = 0.6
--[[ Whoever is got up by the clock still has a last word on the way: the part they had in their hands as the
     screen closed. It is taken for this long, while everything else about them still holds. ]]
local LAST_WORD = 1.5

local COPY = table.freeze({
	Warn = "THE WAVE COMES IN %d SECONDS",
	Near = "There is a workbench near the start. Change your guns there before wave 1, or be quick between waves.",
	Somewhere = "There is a workbench on this map. Change your guns there before wave 1, or be quick between waves.",
})
local TELL_SECONDS = 6
-- Not told any more with less than this of the preparation left.
local TELL_LEAST = 7
-- Further off than this, where its author has put it, it is not "near the start".
local TELL_NEAR = 80

--[[ Why somebody was got up, as it goes to their screen. ]]
local WHY = table.freeze({
	Wave = "Wave",
	Hit = "Hit",
	Away = "Away",
	Over = "Over",
})

type Place = {
	map: string,
	root: Instance,
	marks: { BenchSpot.Mark },
	search: any?,
	told: boolean,
	-- Searched a second time already, because the floor was gone.
	again: boolean,
}
type Seat = { since: number, warned: boolean }

local GunBench = {}

local serviceTrove = Trove.new()

local place: Place? = nil
-- A round that is to have one has begun, and the search is not done yet.
local wanted = false
local bench: { model: Model, frame: CFrame, open: boolean }? = nil

local sitting: { [Player]: Seat } = {}
-- Until when a last word of theirs is still taken.
local lastWord: { [Player]: number } = {}
-- Who has been told that there is one, by account: once an evening, whatever they do meanwhile.
local toldOf: { [number]: boolean } = {}

local stepAt = 0

local warned: { [string]: boolean } = {}

local function warnOnce(key: string, message: string)
	if not warned[key] then
		warned[key] = true
		warn("[GunBench] " .. message)
	end
end

-- ── what the round says ─────────────────────────────────────────────────────

local function roundService(): any?
	return Registry.find("RoundService")
end

local function hasBench(): boolean
	local round = roundService()
	return round ~= nil and round:isRunning() and MODES[round:getMode()] == true
end

--[[ Seconds of quiet left, or nil in a wave, in a film and between rounds. ]]
local function quietLeft(): number?
	local round = roundService()
	if not round or not hasBench() or not QUIET[round:getPhase()] then
		return nil
	end
	if typeof(round.isCampaignCutscene) == "function" and round:isCampaignCutscene() then
		return nil
	end
	return round:getWaveTimeRemaining()
end

-- ── who can be at it ────────────────────────────────────────────────────────

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local root = character and (character.PrimaryPart or character:FindFirstChild("HumanoidRootPart"))
	return if root and root:IsA("BasePart") and root.Parent then root else nil
end

local function isUpright(player: Player): boolean
	local survivors = Registry.find("SurvivorService")
	return survivors ~= nil
		and UPRIGHT[survivors:getState(player)] == true
		and player:GetAttribute(PA.LeftMatch) ~= true
		and player:GetAttribute(PA.ManningTurret) ~= true
end

local function awayFrom(player: Player): number
	local root = rootOf(player)
	return if root and bench then BenchSpot.distance(bench.frame, root.Position) else math.huge
end

--[[ Calls GunsmithService, which may not be there and may fail. Whether it went through. ]]
local function smith(method: string, player: Player, ...): boolean
	local service = Registry.find("GunsmithService")
	if not service or typeof(service[method]) ~= "function" then
		return false
	end
	local ok, why = pcall(service[method], service, player, ...)
	if not ok then
		warnOnce(method, "GunsmithService:" .. method .. " failed: " .. tostring(why))
	end
	return ok
end

local function getUp(player: Player, why: string)
	if not sitting[player] then
		return
	end
	sitting[player] = nil
	lastWord[player] = if why == WHY.Wave then os.clock() + LAST_WORD else nil
	if not smith("standUp", player, why) and player.Parent then
		-- The one thing that must not be missed: their screen holds them until it hears this.
		pcall(function()
			Remotes.Event.SmithBench:FireClient(player, { open = false, reason = why })
		end)
	end
end

local function everybodyUp(why: string)
	for player in table.clone(sitting) do
		getUp(player, why)
	end
end

--[[ Turned to the bench, where the others see them working. Their own screen keeps them there; the server
     only turns them, and never moves them. ]]
local function turnTo(player: Player)
	local root = rootOf(player)
	if not root or not bench then
		return
	end
	local own = bench.frame:PointToObjectSpace(root.Position)
	-- From before it straight at it, from its side or from behind at its middle.
	local toward = if own.Z > 0 and math.abs(own.X) < GunBenchModel.Half
		then bench.frame.LookVector
		else bench.frame.Position - root.Position
	local level = Vector3.new(toward.X, 0, toward.Z)
	if level.Magnitude > 0.1 then
		root.CFrame = CFrame.lookAt(root.Position, root.Position + level)
	end
end

-- ── the bench ───────────────────────────────────────────────────────────────

local function setOpen(open: boolean)
	if bench and bench.open ~= open then
		bench.open = open
		bench.model:SetAttribute(Attributes.GunBench.Open, open)
		GunBenchModel.light(bench.model, open)
	end
end

local function takeAway(why: string)
	everybodyUp(why)
	table.clear(lastWord)
	wanted = false
	if bench then
		bench.model:Destroy()
		bench = nil
	end
end

local function putUp(spot: any)
	local ok, model = pcall(GunBenchModel.build, spot.frame, spot.free)
	if not ok then
		warnOnce("build", "the workbench could not be built, so there is none: " .. tostring(model))
		return
	end
	model:SetAttribute(Attributes.GunBench.Open, false)
	CollectionService:AddTag(model, Attributes.GunBenchTag)
	--[[ Straight in Workspace. In the map its parts would be counted, painted, broken and bled on, and a
	     player who joins would wait for parts that come and go with the rounds. ]]
	model.Parent = Workspace
	bench = { model = model, frame = spot.frame, open = false }
	local left = quietLeft()
	setOpen(left ~= nil and left > UP_AT)
end

--[[ The place as the floor is now. A map's floor can be a slab that nothing holds: it lies a little lower a
     round later, or not there any more. Nil then, and the bench would hang in the air. ]]
local FLOOR_LOOK = 1.5

local function onFloor(spot: any): any?
	local params = RaycastParams.new()
	params.RespectCanCollide = true
	params.FilterType = Enum.RaycastFilterType.Exclude
	local bodies: { Instance } = {}
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(bodies, player.Character)
		end
	end
	params.FilterDescendantsInstances = bodies
	local frame: CFrame = spot.frame
	local hit = Workspace:Raycast(
		frame.Position + Vector3.yAxis * FLOOR_LOOK,
		Vector3.yAxis * -2 * FLOOR_LOOK,
		params
	)
	if not hit then
		return nil
	end
	-- Within what its legs hide it stays where it was found: the lowest of its floor, and not the middle.
	if math.abs(hit.Position.Y - frame.Position.Y) > 0.45 then
		frame = frame.Rotation + Vector3.new(frame.Position.X, hit.Position.Y, frame.Position.Z)
	end
	return { frame = frame, free = spot.free, marked = spot.marked, walk = spot.walk }
end

--[[ Where the team starts, as the search wants it: every spot there is, whether they are the map's own, and
     a place in front of the first, where Campaign's finale may hang a switch (Campaign/Finale). ]]
local function starts(): ({ Vector3 }, boolean, { Vector3 })
	local level = Registry.find("LevelService")
	if not level then
		return {}, false, {}
	end
	local spawns, own = level:getStarts()
	local first = level:getSurvivorSpawnCFrame(1)
	return spawns, own, { (first * CFrame.new(0, 0, -8)).Position }
end

--[[ Goes on with the search for this map's place, for `seconds` or to its end. Once it is done the author is
     told, and a round that has been waiting gets its bench. ]]
local function search(seconds: number)
	local at = place
	if not at or not at.root.Parent then
		return
	end
	if not at.search then
		local spawns, own, ahead = starts()
		at.search = BenchSpot.search(at.map, at.root, spawns, own, at.marks, ahead)
	end
	if not BenchSpot.step(at.search, seconds) then
		return
	end
	if not at.told then
		at.told = true
		for index, line in at.search.said do
			local took = if index == #at.search.said
				then string.format(" (%.0f ms)", at.search.spent * 1000)
				else ""
			print("[GunBench] " .. line .. took)
		end
		local spot = at.search.spot
		local level = Registry.find("LevelService")
		if spot and level then
			-- The pads of the game's own were laid with the map, before anybody knew where this goes.
			level:clearStartPads(function(point: Vector3): boolean
				return BenchSpot.isInWay(spot.frame, point)
			end)
		end
	end
	if not wanted then
		return
	end
	local found = at.search.spot
	local spot = if found then onFloor(found) else nil
	if found and not spot and not at.again then
		at.again, at.told, at.search = true, false, nil
		return
	end
	wanted = false
	if spot then
		putUp(spot)
	elseif found then
		print("[GunBench] " .. at.map .. ": no workbench this round, because the floor of its place is gone")
	end
end

--[[ This round's bench, for whoever wants to know now: a search that is still running is brought to its end. ]]
local function standing(): any?
	-- Twice, for a place that turns out to have no floor any more is looked for anew.
	for _ = 1, 2 do
		if wanted then
			search(math.huge)
		end
	end
	return bench
end

--[[
	A map on its way into the world, handed over by MapService before it counts the parts and before anybody
	has read it. The author's marker comes out here: a part that says where the bench goes is nothing to look
	at, and one that went later would be a part every joining player waits for in vain.
]]
function GunBench:adopt(map: string, root: Instance)
	takeAway(WHY.Over)
	local marks: { BenchSpot.Mark } = {}
	local found: { Instance } = {}
	-- What was meant for one and is none, for the author to be told: a folder, or a part with a number.
	local nearly: Instance? = nil
	for _, instance in root:GetDescendants() do
		local named = MapConfig.folderMatches(instance.Name, RULES.PartName)
		if named and (instance:IsA("BasePart") or instance:IsA("Model")) then
			table.insert(found, instance)
		elseif
			named or MapConfig.folderMatches(string.gsub(instance.Name, "%d+%W*$", ""), RULES.PartName)
		then
			nearly = nearly or instance
		end
	end
	if nearly and #found == 0 then
		print(
			string.format(
				'[GunBench] %s: "%s" in the map (a %s) does not place the workbench. That takes ONE part, and its name '
					.. 'has to be exactly "%s".',
				map,
				nearly.Name,
				nearly.ClassName,
				RULES.PartName
			)
		)
	end
	for _, instance in found do
		-- One inside another is the same one twice, and went with it.
		if instance:IsDescendantOf(root) then
			local frame, size
			if instance:IsA("BasePart") then
				frame, size = instance.CFrame, instance.Size
			else
				-- A whole bench of the author's own by that name: as it is turned, and from its middle.
				local box, extent = (instance :: Model):GetBoundingBox()
				frame, size = (instance :: Model):GetPivot().Rotation + box.Position, extent
			end
			local high = math.abs(frame.RightVector.Y) * size.X
				+ math.abs(frame.UpVector.Y) * size.Y
				+ math.abs(frame.LookVector.Y) * size.Z
			table.insert(marks, { frame = frame, high = high / 2 })
			instance:Destroy()
		end
	end
	place = { map = map, root = root, marks = marks, search = nil, told = false, again = false }
end

--[[ The bench for the round that is starting, or none. Called with the survivors' places, before anybody
     stands on one and before anything else is put on the floor. ]]
function GunBench:place()
	takeAway(WHY.Over)
	if hasBench() then
		wanted = true
		search(SHARE)
	end
end

--[[ Somebody presses the interact key on it. SurvivorService has seen to it that they are on their feet. A
     press on a shut bench does nothing: the prompt has said why. ]]
function GunBench:use(player: Player, target: Instance)
	if not bench or not (target == bench.model or target:IsDescendantOf(bench.model)) or not bench.open then
		return
	end
	local seat = sitting[player]
	if seat and os.clock() - seat.since < AGAIN then
		return
	end
	if not isUpright(player) or awayFrom(player) > RULES.Reach then
		return
	end
	-- As the prompt has it, which a wall between them hides.
	local root = rootOf(player)
	if not root or not BenchRoom.isOpenTo(bench.model, root.Position) then
		return
	end
	turnTo(player)
	sitting[player] = { since = os.clock(), warned = if seat then seat.warned else false }
	lastWord[player] = nil
	if not smith("sitDown", player) then
		getUp(player, WHY.Over)
	end
end

--[[ Whether this player is at the bench, and all of what that takes holds at this moment: it is quiet, they
     are on their feet, and near it. ]]
function GunBench:isAt(player: Player): boolean
	if not sitting[player] and (lastWord[player] or 0) < os.clock() then
		return false
	end
	return bench ~= nil and (quietLeft() or 0) > 0 and isUpright(player) and awayFrom(player) <= LEASH
end

--[[ Has this round's bench in its place now, if there is to be one: a search that is still running is brought
     to its end. For whoever is about to put things on the pads. ]]
function GunBench:settle()
	standing()
end

--[[ Whether something at `point`, that wants `clear` studs of room, would stand in this round's workbench or
     too near it. For everybody who looks for floor to put a thing on. Never in a mode that has none. ]]
function GunBench:isNear(point: Vector3, clear: number): boolean
	local now = standing()
	return now ~= nil and BenchSpot.distance(now.frame, point) < clear
end

function GunBench:isOpen(): boolean
	return bench ~= nil and bench.open
end

-- ── every tenth of a second ─────────────────────────────────────────────────

local function check(player: Player, seat: Seat, left: number?)
	if not player.Parent or not isUpright(player) then
		getUp(player, WHY.Hit)
	elseif not left or left <= UP_AT then
		getUp(player, WHY.Wave)
	elseif awayFrom(player) > LEASH then
		getUp(player, WHY.Away)
	elseif left <= WARN_AT and not seat.warned then
		seat.warned = true
		Remotes.Event.Notice:FireClient(player, {
			text = string.format(COPY.Warn, math.ceil(left)),
			tone = "Warn",
		})
	end
end

--[[ One quiet line in the preparation, once a player and evening. After everything the round has to say
     first, and not under Campaign's film. ]]
local function tell(left: number)
	local round = roundService()
	if not bench or not round or round:getPhase() ~= "Prep" or left < TELL_LEAST then
		return
	end
	if typeof(round.captionLeft) == "function" and round:captionLeft() > 0 then
		return
	end
	local spot = place and place.search and place.search.spot
	local near = true
	if spot and spot.marked then
		local level = Registry.find("LevelService")
		local first = level and level:getSurvivorSpawnCFrame(1)
		near = first ~= nil and (first.Position - bench.frame.Position).Magnitude <= TELL_NEAR
	end
	for _, player in Players:GetPlayers() do
		if
			not toldOf[player.UserId]
			and isUpright(player)
			and rootOf(player)
			and not Intro.isWatching(player)
		then
			toldOf[player.UserId] = true
			Remotes.Event.Subtitle:FireClient(player, {
				speaker = "",
				text = if near then COPY.Near else COPY.Somewhere,
				duration = TELL_SECONDS,
			})
		end
	end
end

local function step()
	if place and not (place.search and place.search.done) then
		search(SHARE)
	end
	local now = os.clock()
	if not bench or now < stepAt then
		return
	end
	stepAt = now + STEP_INTERVAL
	local left = quietLeft()
	setOpen(left ~= nil and left > UP_AT)
	for player, seat in table.clone(sitting) do
		local ok, why = pcall(check, player, seat, left)
		if not ok then
			warnOnce(
				"check",
				"could not see to somebody at the workbench, so they are got up: " .. tostring(why)
			)
			getUp(player, WHY.Over)
		end
	end
	if left then
		tell(left)
	end
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

function GunBench:init() end

function GunBench:start()
	local survivors = Registry.find("SurvivorService")
	if survivors and survivors.stateChanged then
		serviceTrove:add(survivors.stateChanged:connect(function(player: Player, newState: string)
			if not UPRIGHT[newState] then
				getUp(player, WHY.Hit)
			end
		end))
	end
	if survivors and survivors.damaged then
		serviceTrove:add(survivors.damaged:connect(function(player: Player, amount: number?)
			if (amount or 1) > 0 then
				getUp(player, WHY.Hit)
			end
		end))
	end

	local round = roundService()
	if round and round.phaseChanged then
		-- POWER ON ends a breather with half a minute still on its clock.
		serviceTrove:add(round.phaseChanged:connect(function(breather: boolean)
			if not breather then
				everybodyUp(WHY.Wave)
				setOpen(false)
			end
		end))
	end
	if round and round.roundEnded then
		serviceTrove:add(round.roundEnded:connect(function()
			takeAway(WHY.Over)
		end))
	end
	-- An emptied server goes back to the lobby without a roundEnded.
	serviceTrove:connect(Workspace:GetAttributeChangedSignal(GA.RoundState), function()
		if Workspace:GetAttribute(GA.RoundState) == Enums.RoundState.Lobby then
			takeAway(WHY.Over)
		end
	end)

	serviceTrove:connect(Players.PlayerRemoving, function(player: Player)
		getUp(player, WHY.Over)
		lastWord[player] = nil
	end)

	serviceTrove:connect(RunService.Heartbeat, step)
end

function GunBench:destroy()
	serviceTrove:destroy()
	takeAway(WHY.Over)
	place = nil
end

Registry.register("GunBench", GunBench)

return GunBench
