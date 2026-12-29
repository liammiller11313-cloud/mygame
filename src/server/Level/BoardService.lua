--!nonstrict
--[[
	BoardService — boards across an opening, in Classic: taken at the workbench while it is quiet, carried, nailed up,
	torn off again by the infected, and taken down by any survivor.

	Where they can go is Shared/Util/Openings, which the prompt asks as well. What they look like is
	Assets/BoardModel. That USE is held at all is SurvivorService's, which asks this file through Round/WorkHolds. The
	planks themselves are barricades like any map's (Level/BarricadeService): the horde finds them, claws at them and
	breaks them with what it had already.

	── NOBODY IS LOCKED IN, AND NOBODY OUT ─────────────────────────────────────
	That is the one thing boards must never do, so it does not hang on one rule:

	  * any survivor takes any set down from either side, with nothing in their hands but time;
	  * a set comes loose by itself after ClassicConfig.Boards.Lasts seconds;
	  * there are none near the start, the workbench or anything of an objective (`marks` below);
	  * a plank is no wall to a zombie that looks for a way: each has a PathfindingModifier that says one can pass,
	    and the floor round it costs more, so they take another door if it is not far and come through the boards if
	    it is. And because that is the engine's word and not ours, it is asked: once before the first plank whether
	    there was a way through here, and once when the last one is up whether there still is one, through the
	    boards or round them. If there was and is not, this set has shut the only way in. It comes down again, its
	    owner gets it back, and the place is not offered a second time.

	── THE BOARDS BELONG TO THE ROUND ──────────────────────────────────────────
	Everything stands in one folder in Workspace and never in the map, whose parts are counted. It is emptied when a
	round starts, when it ends, and in the lobby. How many somebody carries is Attributes.Player.Boards, written here
	and nowhere else: nothing at the start of a round, nothing after a death.

	── WHAT A CLIENT CAN DO ────────────────────────────────────────────────────
	Say that USE is held, at its own body, at a set or at the stack. Where it stands, which way it looks, how many
	boards it has and how long it has been holding are all the server's.
]]

local CollectionService = game:GetService("CollectionService")
local PathfindingService = game:GetService("PathfindingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local BarricadeConfig = require(Shared.Config.BarricadeConfig)
local BenchRoom = require(Shared.Util.BenchRoom)
local ClassicConfig = require(Shared.Config.ClassicConfig)
local Enums = require(Shared.Enums)
local GameConfig = require(Shared.Config.GameConfig)
local Openings = require(Shared.Util.Openings)
local PuzzleConfig = require(Shared.Config.PuzzleConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Trove = require(Shared.Util.Trove)

local BoardModel = require(script.Parent.Parent.Assets.BoardModel)
local SpawnVolume = require(script.Parent.Parent.Director.SpawnVolume)
local WorkHolds = require(script.Parent.Parent.Round.WorkHolds)

local RULES = ClassicConfig.Boards
local BA = Attributes.Barricade
local BOARDS = Attributes.Boards
local GA = Attributes.Game
local PA = Attributes.Player
local WHY = Openings.Why

local FOLDER = "FL_Classic"
-- And the sets within it, which an explosion looks for by that name (Level/DestructionService).
local INNER = "Boards"
-- What the ways of the horde know the floor round a set by (Costs in InfectedBrain and WaveShape).
local LABEL = "FL_Boards"

local STEP_INTERVAL = 0.1
-- Looks at the marks and the benches, which change once in a while.
local MARK_INTERVAL = 1
-- The planks that fly are the clients', and they read the part they fly from. So it stays a moment.
local GONE_AFTER = 3
-- Further than this from what they are nailing at, somebody has walked off.
local LEASH = 3
-- How much of a gap has to be free for a plank in a set that is there already.
local SLIT = 0.5
-- Two openings nearer to each other than this are the same one.
local JOINS = 1.5
-- After a hold has come to its end the next one waits: a finger that is still down must not undo what it has done.
local AGAIN = 0.7
-- The stack is within reach of an arm, and not from the other end of the bench.
local STACK_REACH = 11
-- When the last plank is up: how long until the engine has made its map of the floor anew, and how often it is asked.
local SETTLES = 1.5
local ASKED = 2
-- One plank every so often when a set comes loose by itself.
local LOOSE_EVERY = 1.2

local COPY = table.freeze({
	OnlyWay = "THAT WAS THE ONLY WAY. KEEP ONE OPEN",
})

type Set = {
	model: Model,
	opening: Openings.Opening,
	pieces: { Openings.Piece },
	seed: number,
	planks: { [number]: BasePart },
	floor: BasePart,
	-- How much of the nailing is done, 0 to 1, and whether somebody has paid for it.
	share: number,
	paid: boolean,
	done: boolean,
	-- Who nailed it up, for the boards to go back to.
	by: Player?,
	left: number,
	-- Whether the horde had a way through here before. Nil until that is known.
	wasOpen: boolean?,
	askAt: number?,
	asked: number,
	goneAt: number?,
	blown: boolean,
}
type Hold = {
	task: string,
	set: Set?,
	opening: Openings.Opening?,
	wasOpen: boolean?,
	-- How far it is before there is a set, and how many blows of the hammer there have been.
	begun: number,
	blows: number,
}

local BoardService = {}

local serviceTrove = Trove.new()

local folder: Folder? = nil
local sets: { Set } = {}
local setOf: { [Instance]: Set } = {}
local holds: { [Player]: Hold } = {}
-- What `can` last answered yes to, for `share`, which is where a hold really begins.
local offered: { [Player]: Hold } = {}
local restUntil: { [Player]: number } = {}
local wayMark: BasePart? = nil
local round = 0
local startsMarked = -1
local stepAt, markAt = 0, 0
-- Its own clock, which stands still while a round is paused.
local clock = 0
local random = Random.new()

-- ── small things ────────────────────────────────────────────────────────────

local function isOn(): boolean
	return ClassicConfig.isOn("Boards") and BarricadeConfig.Enabled == true
end

local function isPlaying(): boolean
	return isOn()
		and Workspace:GetAttribute(GA.RoundState) == Enums.RoundState.InProgress
		and Workspace:GetAttribute(GA.Paused) ~= true
end

local function folderIn(parent: Instance, name: string): Folder
	local found = parent:FindFirstChild(name)
	if found and found:IsA("Folder") then
		return found
	end
	local made = Instance.new("Folder")
	made.Name = name
	made.Parent = parent
	return made
end

local function home(): Folder
	local at = folder
	if not at or not at:IsDescendantOf(Workspace) then
		at = folderIn(folderIn(Workspace, FOLDER), INNER)
		folder = at
	end
	return at :: Folder
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") and root:IsDescendantOf(Workspace) then root else nil
end

local function levelAway(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

local function carried(player: Player): number
	local count = player:GetAttribute(PA.Boards)
	return if typeof(count) == "number" then math.clamp(math.floor(count), 0, RULES.Most) else 0
end

local function carry(player: Player, count: number)
	count = math.clamp(count, 0, RULES.Most)
	if player:GetAttribute(PA.Boards) ~= count then
		player:SetAttribute(PA.Boards, count)
	end
	BoardModel.wear(player.Character, count)
end

local function sound(key: string, at: Vector3)
	local audio = Registry.find("AudioService")
	if audio then
		audio:play("Boards", key, at)
	end
end

local function barricades(): any?
	local service = Registry.find("BarricadeService")
	return if service and typeof(service.add) == "function" then service else nil
end

local function isUp(plank: BasePart?): boolean
	return plank ~= nil and plank.Parent ~= nil and (plank:GetAttribute(BA.Health) or 0) > 0
end

local function standing(set: Set): number
	local up = 0
	for _, plank in set.planks do
		up += if isUp(plank) then 1 else 0
	end
	return up
end

-- ── where none may go ───────────────────────────────────────────────────────

--[[ A place both sides keep off from now on. Nobody sees it, walks into it or shoots it. ]]
local function mark(at: Vector3, reach: number, why: string): BasePart
	local part = Instance.new("Part")
	part.Name = "No Boards"
	part.Size = Vector3.one
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Position = at
	part:SetAttribute(BOARDS.Reach, reach)
	part:SetAttribute(BOARDS.Why, why)
	part.Parent = home()
	CollectionService:AddTag(part, Attributes.NoBoardsTag)
	return part
end

local function placeOf(instance: Instance): Vector3?
	if instance:IsA("BasePart") then
		return instance.Position
	elseif instance:IsA("Model") then
		return instance:GetPivot().Position
	end
	return nil
end

-- What each mark is there for, so that it goes with a thing that is carried off or taken away.
local markOf: { [Instance]: BasePart } = {}

local function markThing(thing: Instance, reach: number, why: string)
	local at = if thing:IsDescendantOf(Workspace) then placeOf(thing) else nil
	local part = markOf[thing]
	if at and part and part.Parent then
		if (part.Position - at).Magnitude > 0.5 then
			part.Position = at
		end
	elseif at then
		markOf[thing] = mark(at, reach, why)
	end
end

local OBJECTIVE = {
	PuzzleConfig.KeypadTag,
	PuzzleConfig.ClueTag,
	PuzzleConfig.GeneratorTag,
	PuzzleConfig.StockpileTag,
	PuzzleConfig.FuseTag,
	PuzzleConfig.BeaconTag,
}

--[[ The start, whatever belongs to the objective, and the workbench. Looked at again once a second, for a puzzle is
     armed and a bench is put up in their own time, and some of it is carried off. ]]
local function markPlaces()
	local level = Registry.find("LevelService")
	if level and startsMarked ~= round then
		for _, spot in (level:getStarts()) do
			startsMarked = round
			mark(spot, RULES.FromStart, WHY.Start)
		end
	end
	for thing, part in markOf do
		if not thing:IsDescendantOf(Workspace) then
			part:Destroy()
			markOf[thing] = nil
		end
	end
	for _, tag in OBJECTIVE do
		for _, thing in CollectionService:GetTagged(tag) do
			markThing(thing, RULES.FromGoal, WHY.Goal)
		end
	end
	for _, door in CollectionService:GetTagged(PuzzleConfig.DoorwayTag) do
		markThing(door, RULES.FromGate, WHY.Goal)
	end
	for _, bench in CollectionService:GetTagged(Attributes.GunBenchTag) do
		markThing(bench, RULES.FromBench + BoardModel.End / 2, WHY.Bench)
	end
	-- And wherever the team's arrow points: the loot room's gate, and the way out at the end.
	local way = Workspace:GetAttribute(GA.WaypointPosition)
	if typeof(way) == "Vector3" then
		if not wayMark or not wayMark.Parent then
			wayMark = mark(way, RULES.FromGate, WHY.Goal)
		elseif (wayMark.Position - way).Magnitude > 0.5 then
			wayMark.Position = way
		end
	elseif wayMark then
		wayMark:Destroy()
		wayMark = nil
	end
end

-- ── the horde's way ─────────────────────────────────────────────────────────

local function pass(part: BasePart)
	local way = Instance.new("PathfindingModifier")
	way.Label = LABEL
	way.PassThrough = true
	way.Parent = part
end

--[[ Whether a Common gets from one side of it to the other, through it or round it. Yields; nil when nobody can say. ]]
local function hasWay(opening: Openings.Opening): boolean?
	local body = SpawnVolume.sizeFor("Common")
	local path = PathfindingService:CreatePath({
		AgentRadius = body.X * 0.5,
		AgentHeight = body.Y,
		AgentCanJump = true,
	})
	local ok = pcall(function()
		path:ComputeAsync(
			(opening.frame * CFrame.new(0, 1, -4)).Position,
			(opening.frame * CFrame.new(0, 1, 4)).Position
		)
	end)
	local answer: boolean? = nil
	if ok then
		answer = path.Status == Enum.PathStatus.Success
	end
	path:Destroy()
	return answer
end

-- ── one set ─────────────────────────────────────────────────────────────────

local function takeOff(set: Set, index: number)
	local plank = set.planks[index]
	set.planks[index] = nil
	if plank then
		local wood = barricades()
		if wood then
			wood:remove(plank)
		end
		plank:Destroy()
	end
end

--[[ The whole of it away, at once and without a sound. ]]
local function clearAway(set: Set)
	for index in table.clone(set.planks) do
		takeOff(set, index)
	end
	setOf[set.model] = nil
	local at = table.find(sets, set)
	if at then
		table.remove(sets, at)
	end
	set.model:Destroy()
	-- Whoever is holding USE at it holds on to nothing: `can` says so within a tenth of a second.
end

--[[ A plank has come off. What the nailing had is as much as still stands; and one blow that was too much for a
     single plank was too much for all of them. ]]
local function lost(set: Set, from: number, health: number)
	if from - health >= RULES.Blow and not set.blown then
		set.blown = true
		local wood = barricades()
		if wood then
			for _, plank in table.clone(set.planks) do
				if isUp(plank) then
					wood:damage(plank, RULES.Health * 2)
				end
			end
		end
		set.blown = false
	end
	if not set.done then
		set.share = math.min(set.share, standing(set) / #set.pieces)
	end
end

local function putUp(set: Set, index: number)
	takeOff(set, index)
	local wood = barricades()
	if not wood then
		return
	end
	local plank = BoardModel.plank(set.pieces[index], index, set.seed)
	pass(plank)
	plank.Parent = set.model
	set.planks[index] = plank
	wood:add(plank, RULES.Health)
	local had = RULES.Health
	plank:GetAttributeChangedSignal(BA.Health):Connect(function()
		local health = plank:GetAttribute(BA.Health) or 0
		local before = had
		had = health
		if health < before and set.planks[index] == plank and setOf[set.model] == set then
			lost(set, before, health)
		end
	end)
end

local function newSet(opening: Openings.Opening, by: Player): Set
	local model = BoardModel.set(opening)
	-- The floor round it, which is what makes the way through it a longer one than it looks.
	local floor = Instance.new("Part")
	floor.Name = "Way"
	floor.Size = Vector3.new(opening.width, 5.5, Openings.Deep)
	floor.CFrame = opening.frame * CFrame.new(0, 2.75, 0)
	floor.Transparency = 1
	floor.Anchored = true
	floor.CanCollide = false
	floor.CanQuery = false
	floor.CanTouch = false
	floor.CastShadow = false
	pass(floor)
	floor.Parent = model
	model:SetAttribute(BOARDS.Done, false)
	model.Parent = home()
	CollectionService:AddTag(model, Attributes.BoardsTag)
	local seed = random:NextInteger(1, 1e6)
	local set: Set = {
		model = model,
		opening = opening,
		pieces = Openings.planks(opening, seed),
		seed = seed,
		planks = {},
		floor = floor,
		share = 0,
		paid = false,
		done = false,
		by = by,
		left = RULES.Lasts,
		wasOpen = nil,
		askAt = nil,
		asked = 0,
		goneAt = nil,
		blown = false,
	}
	table.insert(sets, set)
	setOf[model] = set
	return set
end

--[[ All of it is up. ]]
local function finish(set: Set)
	for index = 1, #set.pieces do
		local plank = set.planks[index]
		if isUp(plank) then
			plank:SetAttribute(BA.Health, RULES.Health)
		else
			putUp(set, index)
		end
	end
	set.share, set.paid, set.done = 0, false, true
	set.left = RULES.Lasts
	set.askAt, set.asked = clock + SETTLES, 0
	set.model:SetAttribute(BOARDS.Done, true)
end

--[[ This set has turned out to stand on the only way there is. ]]
local function giveBack(set: Set)
	local at = set.opening.frame.Position
	local by = set.by
	clearAway(set)
	mark(at, RULES.Between, WHY.OnlyWay)
	sound("Down", at + Vector3.new(0, 3, 0))
	if by and by.Parent then
		if carried(by) < RULES.Most and by:GetAttribute(PA.State) ~= Enums.SurvivorState.Dead then
			carry(by, carried(by) + 1)
		end
		Remotes.Event.Notice:FireClient(by, { text = COPY.OnlyWay, tone = "Warn" })
	end
end

local function askTheWay(set: Set)
	set.askAt = nil
	if set.wasOpen ~= true then
		-- Nobody came through here before either, or nobody knows: the boards have not changed that.
		return
	end
	local mine = round
	task.spawn(function()
		local answer = hasWay(set.opening)
		if round ~= mine or setOf[set.model] ~= set or not set.done or answer ~= false then
			return
		end
		set.asked += 1
		if set.asked < ASKED then
			-- The floor may have been in the middle of being made anew.
			set.askAt = clock + SETTLES
			return
		end
		giveBack(set)
	end)
end

-- ── nailing, and the rest of what USE does ──────────────────────────────────

--[[ Whether `player` could begin now: what it would be, and at what. ]]
local function whatAt(player: Player, target: Instance): Hold?
	local root = rootOf(player)
	if not root or clock < (restUntil[player] or 0) then
		return nil
	end
	local set = setOf[target]
	if set then
		local task = Openings.task(set.model, carried(player))
		if set.goneAt or not Openings.reaches(set.model, root.Position, task) then
			return nil
		end
		if task ~= "Down" and not Openings.isClear(set.opening, nil, SLIT) then
			return nil
		end
		return { task = task, set = set, opening = nil, wasOpen = nil, begun = 0, blows = 0 }
	end
	if target ~= player.Character or carried(player) <= 0 then
		return nil
	end
	local opening, _, sides = Openings.at(root, player)
	if not opening then
		return nil
	end
	--[[ What only the server knows of the two sides: whose they are, and whether they break. The place is marked, so
	     that the prompt knows as well from now on. ]]
	local destruction = Registry.find("DestructionService")
	for _, side in sides or {} do
		if destruction and destruction:isProtectedByName(side) then
			mark(opening.frame.Position, RULES.Between, WHY.Goal)
			return nil
		elseif destruction and destruction:isBreakable(side) then
			mark(opening.frame.Position, RULES.Between, WHY.Breaks)
			return nil
		end
	end
	return { task = "Nail", set = nil, opening = opening, wasOpen = nil, begun = 0, blows = 0 }
end

-- And whether they can go on with what they are at.
local function goesOn(player: Player, hold: Hold): boolean
	local root = rootOf(player)
	local set = hold.set
	local opening = if set then set.opening else hold.opening
	if not root or not opening then
		return false
	end
	if set and (setOf[set.model] ~= set or set.goneAt ~= nil) then
		return false
	end
	local reach = if hold.set and hold.task == "Down"
		then GameConfig.Interaction.Range
		else RULES.Reach + LEASH
	if levelAway(opening.frame.Position, root.Position) > reach then
		return false
	end
	if hold.task == "Down" then
		return true
	end
	if set and set.done and hold.task == "Nail" then
		return false -- somebody else has finished it
	end
	return Openings.isClear(opening, nil, if set then SLIT else nil)
end

local function secondsFor(task: string): number
	return if task == "Down" then RULES.DownSeconds else RULES.NailSeconds
end

--[[ What holding USE at a set is called while it lasts. SurvivorService reads it right after `can`. ]]
local setWork: WorkHolds.Work
local WORDS = table.freeze({
	Nail = table.freeze({ verb = "NAIL", subject = "BOARDS UP" }),
	Mend = table.freeze({ verb = "MEND", subject = "THE BOARDS" }),
	Down = table.freeze({ verb = "TAKE DOWN", subject = "THE BOARDS" }),
})

local function can(player: Player, target: Instance): number?
	if not isPlaying() or not barricades() then
		return nil
	end
	local hold = holds[player]
	if hold then
		if goesOn(player, hold) then
			return secondsFor(hold.task)
		end
		return nil
	end
	local new = whatAt(player, target)
	offered[player] = new
	if new and target ~= player.Character then
		setWork.verb, setWork.subject = WORDS[new.task].verb, WORDS[new.task].subject
	end
	return if new then secondsFor(new.task) else nil
end

--[[ How far the nailing of this set is when somebody takes it up. ]]
local function shareOf(hold: Hold): number
	local set = hold.set
	if not set or hold.task == "Down" then
		return 0
	end
	local up = standing(set) / #set.pieces
	-- All of them there and only worn: the new nails are half of the work.
	return if up >= 1 then 0.5 else math.max(up, if set.done then 0 else math.min(set.share, up + 0.2))
end

local function share(player: Player, _target: Instance): number
	local hold = offered[player]
	offered[player] = nil
	if not hold then
		return 0
	end
	holds[player] = hold
	local set = hold.set
	if set and hold.task ~= "Down" then
		set.share = shareOf(hold)
		return set.share
	end
	local opening = hold.opening
	if opening then
		-- Before there is a board in it: whether they had a way through here at all.
		task.spawn(function()
			local answer = hasWay(opening)
			hold.wasOpen = answer
			if hold.set and hold.set.wasOpen == nil then
				hold.set.wasOpen = answer
			end
		end)
	end
	return 0
end

--[[ Somebody's boards for this set, once. Whether they had any. ]]
local function pay(player: Player, set: Set): boolean
	if set.paid then
		return true
	end
	if carried(player) <= 0 then
		return false
	end
	carry(player, carried(player) - 1)
	set.paid = true
	return true
end

--[[ The set somebody else has begun across the same opening since this hold began, if there is one. ]]
local function begunAt(opening: Openings.Opening): Set?
	for _, set in sets do
		if not set.goneAt and (set.opening.frame.Position - opening.frame.Position).Magnitude < JOINS then
			return set
		end
	end
	return nil
end

--[[ The planks as far as `set.share` has got, each when its turn comes, and two blows of the hammer for each. ]]
local function nail(player: Player, hold: Hold, dt: number): number
	local set = hold.set
	if not set then
		local opening = hold.opening :: Openings.Opening
		-- Nothing is in the world before the first plank is, and nothing is paid.
		hold.begun += dt / RULES.NailSeconds
		if hold.begun < 0.5 / RULES.Planks then
			return hold.begun
		end
		-- Two who begin at one doorway in the same moment nail one set, and not one each into the same place.
		set = begunAt(opening)
		if not set then
			if Openings.keptOff(opening.frame.Position) then
				hold.opening = nil -- so `can` lets go of it
				return hold.begun
			end
			set = newSet(opening, player)
			set.share = hold.begun
			set.wasOpen = hold.wasOpen
		end
		hold.set = set
	else
		set.share = math.min(set.share + dt / RULES.NailSeconds, 1)
	end
	local most = #set.pieces
	local up = standing(set)
	if up < most and set.share >= (up + 0.5) / most then
		if not Openings.isClear(set.opening, nil, SLIT) or not pay(player, set) then
			set.share = up / most
			return set.share
		end
		for index = 1, most do
			if not isUp(set.planks[index]) then
				putUp(set, index)
				break
			end
		end
	end
	-- Two blows a plank, by how far along the whole is.
	local blow = math.floor(set.share * most * 2)
	if blow ~= hold.blows then
		hold.blows = blow
		local at = (set.opening.frame * CFrame.new(
			(if blow % 2 == 0 then 0.5 else -0.5) * (set.opening.width - 0.6),
			math.clamp(set.share, 0, 1) * 5,
			0
		)).Position
		sound("Hammer", at)
		sound("Nail", at)
	end
	return set.share
end

local function step(player: Player, _target: Instance, dt: number): number?
	local hold = holds[player]
	if not hold or hold.task == "Down" then
		return nil
	end
	return nail(player, hold, dt)
end

local function letGo(player: Player)
	local hold = holds[player]
	holds[player], offered[player] = nil, nil
	local set = hold and hold.set
	if set and not set.done and hold.task ~= "Down" then
		set.share = standing(set) / #set.pieces
	end
end

local function done(player: Player, _target: Instance)
	local hold = holds[player]
	holds[player] = nil
	restUntil[player] = clock + AGAIN
	local set = hold and hold.set
	if not hold or not set or setOf[set.model] ~= set then
		return
	end
	local at = (set.opening.frame * CFrame.new(0, 3, 0)).Position
	if hold.task == "Down" then
		-- What is as good as whole goes back on their back. The rest is firewood.
		local whole = standing(set) >= #set.pieces - 1
		clearAway(set)
		sound("Down", at)
		if whole and carried(player) < RULES.Most then
			carry(player, carried(player) + 1)
		end
		return
	end
	if (hold.task == "Mend") == set.done and pay(player, set) then
		set.by = player
		finish(set)
	end
end

-- ── at the workbench ────────────────────────────────────────────────────────

local function benchOf(stack: Instance): Model?
	local bench = stack.Parent
	return if bench
			and bench:IsA("Model")
			and CollectionService:HasTag(bench, Attributes.GunBenchTag)
		then bench
		else nil
end

local function canTake(player: Player, stack: Instance): number?
	if not isPlaying() or carried(player) >= RULES.Most then
		return nil
	end
	local bench, root = benchOf(stack), rootOf(player)
	local gun = Registry.find("GunBench")
	if not bench or not root or not gun or not gun:isOpen() then
		return nil
	end
	local at = placeOf(stack)
	if
		not at
		or levelAway(at, root.Position) > STACK_REACH
		or not BenchRoom.isOpenTo(bench, root.Position)
	then
		return nil
	end
	return RULES.TakeSeconds
end

local sawAt: { [Player]: number } = {}

local function saw(player: Player, stack: Instance): number?
	local at = placeOf(stack)
	if at and clock >= (sawAt[player] or 0) then
		sawAt[player] = clock + 0.45
		sound("Saw", at)
	end
	return nil
end

local function take(player: Player, stack: Instance)
	carry(player, carried(player) + RULES.Take)
	local at = placeOf(stack)
	if at then
		sound("Down", at)
	end
end

--[[ Planks at the end of the bench that has more room before it. ]]
local function lean(bench: Model)
	local body = bench.PrimaryPart
	if not body or bench:FindFirstChild("Boards") then
		return
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { bench }
	params.RespectCanCollide = true
	local free = { [1] = 0, [-1] = 0 }
	for _, side in { 1, -1 } do
		local from = body.CFrame * CFrame.new(side * (BoardModel.End - 1), 1, body.Size.Z / 2 + 0.5)
		local out = Workspace:Raycast(from.Position, body.CFrame.RightVector * side * 6, params)
		free[side] = if out then out.Distance else 6
	end
	local stack = BoardModel.stack(bench, if free[-1] > free[1] + 1 then -1 else 1)
	if stack then
		stack.Parent = bench
		CollectionService:AddTag(stack, Attributes.BoardStackTag)
	end
end

local function lookAtBenches()
	for _, bench in CollectionService:GetTagged(Attributes.GunBenchTag) do
		if bench:IsA("Model") and bench:IsDescendantOf(Workspace) then
			lean(bench)
		end
	end
end

-- ── the round ───────────────────────────────────────────────────────────────

local function clear()
	round += 1
	for _, set in table.clone(sets) do
		clearAway(set)
	end
	for _, part in CollectionService:GetTagged(Attributes.NoBoardsTag) do
		-- Ours alone: one a mapper has tagged by hand is a piece of the map.
		if part:IsDescendantOf(home()) then
			part:Destroy()
		end
	end
	wayMark = nil
	table.clear(markOf)
	for _, stack in CollectionService:GetTagged(Attributes.BoardStackTag) do
		stack:Destroy()
	end
	table.clear(offered)
	table.clear(restUntil)
	table.clear(sawAt)
	for _, player in Players:GetPlayers() do
		carry(player, 0)
	end
	markAt = 0
end

local function stepSet(set: Set, dt: number)
	if set.goneAt then
		if clock >= set.goneAt then
			clearAway(set)
		end
		return
	end
	if standing(set) == 0 and (set.done or set.share <= 0) then
		set.goneAt = clock + GONE_AFTER
		-- And nothing is left on the floor that would make a hole look like a detour.
		set.floor:Destroy()
		CollectionService:RemoveTag(set.model, Attributes.BoardsTag)
		return
	end
	if set.askAt and clock >= set.askAt then
		askTheWay(set)
	end
	set.left -= dt
	if set.left <= 0 then
		set.left = LOOSE_EVERY
		local wood = barricades()
		for index = #set.pieces, 1, -1 do
			local plank = set.planks[index]
			if wood and isUp(plank) then
				wood:damage(plank, RULES.Health, nil)
				break
			end
		end
	end
end

local function heartbeat(dt: number)
	if Workspace:GetAttribute(GA.Paused) == true then
		return
	end
	clock += dt
	if clock < stepAt then
		return
	end
	local since = STEP_INTERVAL + (clock - stepAt)
	stepAt = clock + STEP_INTERVAL
	if Workspace:GetAttribute(GA.RoundState) ~= Enums.RoundState.InProgress then
		return
	end
	if not isOn() then
		if #sets > 0 then
			clear()
		end
		return
	end
	if clock >= markAt then
		markAt = clock + MARK_INTERVAL
		markPlaces()
		lookAtBenches()
	end
	for _, set in table.clone(sets) do
		stepSet(set, since)
	end
end

-- ── what others may ask ─────────────────────────────────────────────────────

--[[ Whether there is a set of boards within `range` of `position`. ]]
function BoardService:near(position: Vector3, range: number): boolean
	for _, set in sets do
		if
			not set.goneAt
			and (set.opening.frame.Position + Vector3.new(0, 3, 0) - position).Magnitude <= range
		then
			return true
		end
	end
	return false
end

function BoardService:count(): number
	local up = 0
	for _, set in sets do
		up += if set.goneAt then 0 else 1
	end
	return up
end

--[[ The whole set a plank belongs to, in one blow from `from`. For whoever is too big to be held up by a plank.
     Whether it was one of ours. ]]
function BoardService:smash(plank: Instance, from: Vector3?): boolean
	local set = plank.Parent and setOf[plank.Parent]
	local wood = barricades()
	if not set or not wood then
		return false
	end
	for _, each in table.clone(set.planks) do
		if isUp(each) then
			wood:damage(each, RULES.Health * 2, from)
		end
	end
	return true
end

--[[ FL_DebugTest "Boards:<n>": that many on everybody's back (Round/TestSwitches). ]]
function BoardService:test(_key: string, argument: string?): (string, string)
	if not isOn() then
		return "refused", "there are boards in Classic only, with ClassicConfig.Boards on"
	end
	local count = math.clamp(math.floor(tonumber(argument) or RULES.Most), 0, RULES.Most)
	for _, player in Players:GetPlayers() do
		carry(player, count)
	end
	return "done",
		string.format("%d on every back; hold USE in a doorway (%d sets are up)", count, self:count())
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

function BoardService:start()
	home()
	WorkHolds.offerSelf({
		verb = WORDS.Nail.verb,
		subject = WORDS.Nail.subject,
		can = can,
		share = share,
		step = step,
		done = done,
		stopped = letGo,
	})
	setWork = {
		verb = WORDS.Down.verb,
		subject = WORDS.Down.subject,
		can = can,
		share = share,
		step = step,
		done = done,
		stopped = letGo,
	}
	WorkHolds.offer(Attributes.BoardsTag, setWork)
	WorkHolds.offer(Attributes.BoardStackTag, {
		verb = "TAKE",
		subject = "BOARDS",
		can = canTake,
		step = saw,
		done = take,
	})

	serviceTrove:connect(Workspace:GetAttributeChangedSignal(GA.RoundState), function()
		if Workspace:GetAttribute(GA.RoundState) ~= Enums.RoundState.InProgress then
			clear()
		end
	end)

	local survivors = Registry.find("SurvivorService")
	if survivors and survivors.stateChanged then
		serviceTrove:add(survivors.stateChanged:connect(function(player: Player, state: string)
			if state == Enums.SurvivorState.Dead or state == Enums.SurvivorState.Spectating then
				carry(player, 0)
			end
		end))
	end

	-- What listens to each player, cut as they go: a server that runs all day would keep everybody who was ever on it.
	local wires: { [Player]: any } = {}
	local function meet(player: Player)
		local mine = serviceTrove:add(Trove.new())
		wires[player] = mine
		carry(player, 0)
		-- Another body can be another life, or only the same one looking different; which of the two, the state says.
		mine:connect(player.CharacterAdded, function()
			task.defer(carry, player, carried(player))
		end)
	end
	for _, player in Players:GetPlayers() do
		meet(player)
	end
	serviceTrove:connect(Players.PlayerAdded, meet)
	serviceTrove:connect(Players.PlayerRemoving, function(player: Player)
		serviceTrove:remove(wires[player])
		wires[player] = nil
		holds[player], offered[player], restUntil[player], sawAt[player] = nil, nil, nil, nil
	end)

	serviceTrove:connect(RunService.Heartbeat, heartbeat)
end

function BoardService:destroy()
	serviceTrove:destroy()
	clear()
end

Registry.register("BoardService", BoardService)

return BoardService
