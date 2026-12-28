--!nonstrict
--[[
	TowerPuzzleCarry — what a light tower's puzzle has somebody bring to its box: the
	spare fuse, a can of fuel, the key. One rule for all three, and it was the fuse's.

	── CARRIED LIKE WALLY ──────────────────────────────────────────────────────
	In no inventory slot: two Player attributes (FL_CarryingFuse, the tower's number,
	and FL_CarryingWhat, which of the three) and the thing at the hip, so nothing else
	about the carrier changes. One to a player. WallyService's exits: going down, pinned,
	dead or watching drops it where they were; a wipe or leaving the server, where they
	were last seen; no floor, or water, sends it home, and so does lying untouched for
	FuseReturnSeconds. Hanging from a ledge keeps it. A carrier who stays put for
	FuseIdleSeconds puts it down.

	── A LOAD ──────────────────────────────────────────────────────────────────
	One of them, from the unlock on: Types.Load. `home` is where it stood first (the
	fuse's case, a can's place, the middle of the circle the one with the key walks
	about in), and it can always be built again there; when it cannot, the step throws
	and the tower is let through. `spent` is a can that has been poured in, and `share`
	how much of one has, which stays with the can when its carrier lets go of it.

	The timers run on the puzzle's tick (`step`), so a solo pause freezes them.

	A plain module its owner, Campaign/TowerPuzzles, requires. Nothing runs at require
	time. The answers to a press are the owner's, handed in as `answer`.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local AudioConfig = require(Shared.Config.AudioConfig)
local CampaignConfig = require(Shared.Config.CampaignConfig)
local Enums = require(Shared.Enums)

local Kit = require(script.Parent.TowerPuzzleKit)
local ModelKit = require(script.Parent.ModelKit)
local TowerPuzzleProps = require(script.Parent.TowerPuzzleProps)
local Types = require(script.Parent.Types)

type Tower = Types.Tower
type TowerPuzzle = Types.TowerPuzzle
type Load = Types.Load

local PUZZLES = CampaignConfig.TowerPuzzles
local COPY = CampaignConfig.Copy
local TA = Attributes.LightTower
local PA = Attributes.Player
local STATE = Enums.SurvivorState

local EPSILON = Kit.EPSILON
local flat, rootOf, setAttribute, guarded, discard =
	Kit.flat, Kit.rootOf, Kit.setAttribute, Kit.guarded, Kit.discard
local register, retire, notice, publishPuzzle = Kit.register, Kit.retire, Kit.notice, Kit.publishPuzzle
local hideSearch, showSearch = Kit.hideSearch, Kit.showSearch

-- How far down a dropped one looks for a floor before it goes home.
local GROUND_PROBE = 60
-- How far over the point it is given ModelKit.groundBelow starts its ray (its GROUND_RISE).
local PROBE_RISE = 3
-- The water probe starts this far over the higher of the floor and the carrier.
local WATER_RISE = 4

--[[ The carrier drops it where they are: WallyService's DROP_STATES. Not
     LedgeHanging, as with Wally: the root hangs out over the drop then, and a
     hang that times out becomes Incapacitated at the lip, which drops it there. ]]
local DROP_STATES = table.freeze({
	[STATE.Incapacitated] = true,
	[STATE.Pinned] = true,
	[STATE.Dead] = true,
	[STATE.Spectating] = true,
})

-- What is said of each, by its name in Copy: what Copy says goes by the map.
local WORDS = table.freeze({
	Fuse = { taken = "ReplyFuseTaken", down = "ReplyPutDown", say = "SayGotFuse" },
	Can = { taken = "ReplyCanTaken", down = "ReplyCanDown", say = "SayGotCan" },
	Key = { taken = "ReplyKeyTaken", down = "ReplyKeyDown", say = "SayGotKey" },
})

local TowerPuzzleCarry = {}

TowerPuzzleCarry.DROP_STATES = DROP_STATES

-- CampaignService's beat, the one CampaignBeat sender, by way of TowerPuzzles.setHooks.
local beat: any = nil
function TowerPuzzleCarry.setBeat(given: any)
	beat = given
end

local function wordsOf(load: Load, which: string): string
	return (COPY :: any)[WORDS[load.what][which]]
end

-- What is said to whoever wanted one that somebody else was quicker to.
function TowerPuzzleCarry.takenLine(load: Load): string
	return wordsOf(load, "taken")
end

-- A load that has not been put anywhere yet.
function TowerPuzzleCarry.new(what: string): Load
	return {
		what = what,
		thing = nil,
		hip = nil,
		marker = nil,
		search = nil,
		home = nil,
		homeSearch = nil,
		atHome = false,
		onGround = 0,
		carrier = nil,
		lastAt = nil,
		idleFrom = nil,
		idle = 0,
		share = 0,
		spent = false,
	}
end

-- What `player` is bringing to this puzzle's box, or nil.
function TowerPuzzleCarry.of(puzzle: TowerPuzzle, player: Player): Load?
	for _, load in puzzle.loads do
		if load.carrier == player then
			return load
		end
	end
	return nil
end

-- Somebody who carries something of this puzzle's: whoever has the first of them.
function TowerPuzzleCarry.holder(puzzle: TowerPuzzle): Player?
	for _, load in puzzle.loads do
		if load.carrier then
			return load.carrier
		end
	end
	return nil
end

--[[ The step for every card: Find while one of them lies anywhere, Carry once each that
     is still wanted is on its way. ]]
local function restep(puzzle: TowerPuzzle)
	for _, load in puzzle.loads do
		if not load.spent and not load.carrier then
			puzzle.step = "Find"
			return
		end
	end
	puzzle.step = "Carry"
end

--[[ Nobody carries it any more: the attributes off the player (only while they
     still name this tower) and the thing off their hip. ]]
function TowerPuzzleCarry.letGo(tower: Tower, puzzle: TowerPuzzle, load: Load)
	local carrier = load.carrier
	load.carrier = nil
	load.idle = 0
	load.idleFrom = nil
	if carrier and carrier:GetAttribute(PA.CarryingFuse) == tower.index then
		carrier:SetAttribute(PA.CarryingFuse, nil)
		carrier:SetAttribute(PA.CarryingWhat, nil)
	end
	local hip = load.hip
	load.hip = nil
	discard(puzzle, hip)
end
local letGo = TowerPuzzleCarry.letGo

--[[ Whether a dropped one would lie under water. ModelKit.groundBelow looks
     through water (RaycastUtil.excluding sets IgnoreWater) and so finds a
     pond's bed; this asks the terrain alone, from above, whether there is
     water between there and that floor. ]]
local function underWater(floor: Vector3, from: Vector3?): boolean
	local top = math.max(floor.Y, if from then from.Y else floor.Y) + WATER_RISE
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { Workspace.Terrain }
	params.IgnoreWater = false
	local origin = Vector3.new(floor.X, top, floor.Z)
	local result = Workspace:Raycast(origin, Vector3.new(0, floor.Y + 0.05 - top, 0), params)
	return result ~= nil and result.Material == Enum.Material.Water
end

-- Taken off the floor, wherever it lies.
function TowerPuzzleCarry.lift(puzzle: TowerPuzzle, load: Load)
	local thing = load.thing
	load.thing = nil
	if thing then
		retire(thing)
		discard(puzzle, thing)
	end
end

--[[ On the floor at `floor`, tagged and registered, in place of itself if it
     already lies somewhere. False when the props built nothing. ]]
local function lay(tower: Tower, puzzle: TowerPuzzle, load: Load, floor: Vector3): boolean
	TowerPuzzleCarry.lift(puzzle, load)
	local model =
		guarded("TowerPuzzleProps.load", TowerPuzzleProps.load, load.what, floor, tower.index, puzzle.props)
	if typeof(model) ~= "Instance" or not model:IsA("PVInstance") then
		return false
	end
	setAttribute(model, TA.Index, tower.index)
	setAttribute(model, TA.Thing, load.what)
	register(model, tower, puzzle, "load", Attributes.TowerFuseTag, load)
	load.thing = model
	return true
end

--[[ Put where it stands first, with the circle that place has (none on the junction
     tier). False when the props built nothing. Nothing is published: at the unlock
     nothing may be until all of it stands. ]]
function TowerPuzzleCarry.place(tower: Tower, puzzle: TowerPuzzle, load: Load): boolean
	local home = load.home
	if not home or not lay(tower, puzzle, load, home.Position) then
		return false
	end
	load.atHome = true
	load.onGround = 0
	local search = load.homeSearch
	if search then
		showSearch(puzzle, load, search.centre, search.radius)
	else
		hideSearch(puzzle, load)
	end
	return true
end

--[[ And back there, for every screen. False when it could not be built again, which `step`
     turns into a throw, so the tower is abandoned rather than sealed for good. ]]
function TowerPuzzleCarry.sendHome(tower: Tower, puzzle: TowerPuzzle, load: Load): boolean
	if not TowerPuzzleCarry.place(tower, puzzle, load) then
		return false
	end
	restep(puzzle)
	publishPuzzle(tower, puzzle)
	return true
end
local sendHome = TowerPuzzleCarry.sendHome

--[[ On the floor under `position`, with a circle of its own and nobody told: a key as it
     falls from whoever had it. Home when there is no floor to lie on, or water over it.
     The probe starts where groundBelow starts it, a little over the root, as Wally's
     does: any higher and a doorframe or a low ceiling over their head would be the
     floor it found. Returns the floor it lies on, nil when it went home. ]]
function TowerPuzzleCarry.fall(tower: Tower, puzzle: TowerPuzzle, load: Load, position: Vector3?): Vector3?
	local floor = if position then ModelKit.groundBelow(position, {}, GROUND_PROBE, { tower.model }) else nil
	if not floor or underWater(floor, position) or not lay(tower, puzzle, load, floor) then
		sendHome(tower, puzzle, load)
		return nil
	end
	load.atHome = false
	load.onGround = 0
	restep(puzzle)
	showSearch(puzzle, load, floor, PUZZLES.DroppedRadius)
	publishPuzzle(tower, puzzle)
	return floor
end

--[[ The carrier lost it at `position` (a root's; for one put down for standing
     about, sometimes PROBE_RISE under it: stepCarried), WallyService's
     putDownAt: on the floor there (the trailer's deck counts) with a
     DroppedRadius circle centred on it and the FuseDropped beat, or home. A slip:
     the clean job of a puzzle that is nothing but carrying. ]]
function TowerPuzzleCarry.drop(tower: Tower, puzzle: TowerPuzzle, load: Load, position: Vector3?)
	letGo(tower, puzzle, load)
	if puzzle.solved then
		return
	end
	puzzle.slips += 1
	local floor = TowerPuzzleCarry.fall(tower, puzzle, load, position)
	if floor and typeof(beat) == "function" then
		pcall(beat, "FuseDropped", { index = tower.index, position = floor, name = load.what })
	end
end
local drop = TowerPuzzleCarry.drop

--[[ TAKE: the first press wins, because the state flips before anything is handed
     over. `answer(ok, reason?)` tells the asker. ]]
function TowerPuzzleCarry.take(
	tower: Tower,
	puzzle: TowerPuzzle,
	load: Load,
	player: Player,
	thing: Instance,
	answer: (ok: boolean, reason: string?) -> ()
)
	local refused = if load.carrier
			or load.spent
			or load.thing ~= thing
		then wordsOf(load, "taken")
		elseif player:GetAttribute(PA.CarryingFuse) ~= nil then COPY.ReplyHandsFull
		else nil
	if refused then
		answer(false, refused)
		notice(player, refused)
		return
	end
	local root = rootOf(player)
	local at = if root then root.Position else nil
	load.carrier = player
	load.atHome = false
	load.onGround = 0
	load.idle = 0
	load.idleFrom = at
	load.lastAt = at
	restep(puzzle)
	setAttribute(player, PA.CarryingWhat, load.what)
	setAttribute(player, PA.CarryingFuse, tower.index)

	TowerPuzzleCarry.lift(puzzle, load)
	hideSearch(puzzle, load)
	local character = player.Character
	if character then
		local hip =
			guarded("TowerPuzzleProps.carried", TowerPuzzleProps.carried, character, puzzle.props, load.what)
		load.hip = if typeof(hip) == "Instance" then hip else nil
	end
	publishPuzzle(tower, puzzle)
	Kit.playOn(AudioConfig.UI.Pickup, root)
	if puzzle.clock - puzzle.saidAt >= PUZZLES.FuseSayGap - EPSILON then
		puzzle.saidAt = puzzle.clock
		Kit.callout(player, wordsOf(load, "say"))
	end
	answer(true, nil)
end

-- In the box for good: off its carrier, and nothing of it left to find.
function TowerPuzzleCarry.spend(tower: Tower, puzzle: TowerPuzzle, load: Load)
	load.spent = true
	letGo(tower, puzzle, load)
	hideSearch(puzzle, load)
	restep(puzzle)
end

--[[ The carrier, checked: gone, down or with no body drops it (onState and
     the rest do this as it happens; this is the backstop). Hanging from a
     ledge holds everything still. Otherwise their position is noted for the
     exits that leave no body, and a carrier who has not moved FuseIdleMove
     across in FuseIdleSeconds puts it down at their feet. Across, because a
     jump lifts the root more than FuseIdleMove: hopping on the spot is not
     moving, or an anti-idle key would hold it all round. ]]
local function stepCarried(tower: Tower, puzzle: TowerPuzzle, load: Load, dt: number)
	local carrier = load.carrier :: Player
	if carrier.Parent ~= Players then
		drop(tower, puzzle, load, load.lastAt)
		return
	end
	local current = Kit.survivorStateOf(carrier)
	local root = rootOf(carrier)
	if not root or (current and DROP_STATES[current]) then
		drop(tower, puzzle, load, if root then root.Position else load.lastAt)
		return
	end
	if current == STATE.LedgeHanging then
		return
	end
	local position = root.Position
	load.lastAt = position
	local from = load.idleFrom
	if from and flat(position - from).Magnitude <= PUZZLES.FuseIdleMove then
		load.idle += dt
		if load.idle >= PUZZLES.FuseIdleSeconds - EPSILON then
			--[[ Where it goes down: at their feet, found as any drop is, from a
			     little over the root. If that finds no floor under the root
			     (nothing, a part nobody may stand on, or a floor over the root
			     itself: a sheet over their head that a hop lifted the probe's
			     start above), it looks again from the root's own height, which a
			     head under that sheet keeps below it. So a hop never puts it on
			     an awning, a carrier on a roof (or up a ladder) is still found
			     standing on it, and the rest goes as any drop does. ]]
			local at = position
			local floor = ModelKit.groundBelow(position, {}, GROUND_PROBE, { tower.model })
			if not floor or floor.Y > position.Y then
				at = position - Vector3.yAxis * PROBE_RISE
			end
			drop(tower, puzzle, load, at)
			notice(carrier, wordsOf(load, "down"))
		end
	else
		load.idleFrom = position
		load.idle = 0
	end
end

-- Lying somewhere: built again at home if it went missing, home if left too long.
local function stepLying(tower: Tower, puzzle: TowerPuzzle, load: Load, dt: number)
	local thing = load.thing
	local missing = not thing or not thing.Parent
	if not missing and not load.atHome then
		load.onGround += dt
	end
	if missing or (not load.atHome and load.onGround >= PUZZLES.FuseReturnSeconds - EPSILON) then
		if not sendHome(tower, puzzle, load) then
			error(
				string.format(
					"light tower %d's %s could not be put back",
					tower.index,
					string.lower(load.what)
				),
				0
			)
		end
	end
end

-- One tick of everything this puzzle has to be brought.
function TowerPuzzleCarry.step(tower: Tower, puzzle: TowerPuzzle, dt: number)
	for _, load in puzzle.loads do
		if load.carrier then
			stepCarried(tower, puzzle, load, dt)
		elseif not load.spent then
			stepLying(tower, puzzle, load, dt)
		end
	end
end

return TowerPuzzleCarry
