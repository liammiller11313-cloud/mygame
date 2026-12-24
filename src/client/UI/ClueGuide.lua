--!nonstrict
--[[
	ClueGuide — what comes next on the way to the loot room, in a Classic round.

	CampaignGuide's twin, for the side objective: clue 1, clue 2 and so on until the room is
	open. One answer for everybody who shows it: the card on the left (VaultController), the
	sign over the thing (Signpost) and the outline on the thing itself (OutlineController). It
	is the same kind of step, so the sign and the outline draw either without knowing which.

	── WHERE IT COMES FROM ─────────────────────────────────────────────────────
	PuzzleService publishes what the step is and tags the thing it is about, so a late joiner
	has it too. On Crossroads there is nothing to point at in common: four fires have to burn
	at once, and four people running to the same one would lose the other three. There each
	player is given fires of their own, shared out by number.

	── WHEN THERE IS NONE ──────────────────────────────────────────────────────
	Outside Classic, on a map without a loot room, with the setting off, and from the moment
	the flare is up: then the light is the only place to be. And once they have been to the
	open room, because they know where it is.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local Enums = require(Shared.Enums)
local GameModeConfig = require(Shared.Config.GameModeConfig)
local PuzzleConfig = require(Shared.Config.PuzzleConfig)
local Registry = require(Shared.Util.Registry)

local CampaignGuide = require(script.Parent.CampaignGuide)

local GA = Attributes.Game
local PZ = Attributes.Puzzle
local GUIDE = PuzzleConfig.Guide
local STATE = Enums.SurvivorState
local STEP = PuzzleConfig.Step

type Step = CampaignGuide.Step

-- One answer for everybody who asks within this many seconds, as CampaignGuide's.
local KEEP = 0.08
--[[ How near the open room is "there", in studs: its own size, within these two. The boards on
     a door are a small thing in a maze; a loot room can be a building. ]]
local ROOM_LEAST, ROOM_MOST = 10, 26

local ClueGuide = {}

-- They have stood at the room that is open now.
local been = false
-- How near it is "there", worked out once for each.
local measured: Instance? = nil
local reach = ROOM_LEAST

local function setting(): boolean
	local settings = Registry.find("SettingsController")
	return not settings or typeof(settings.get) ~= "function" or settings:get("lootGuide") ~= false
end

-- Whether this is a round the guide is for at all.
local function isOn(): boolean
	return Workspace:GetAttribute(GA.Mode) == GameModeConfig.Modes.Classic and setting()
end

local function wordOf(name: string): string
	local value = Workspace:GetAttribute(name)
	return if typeof(value) == "string" then value else ""
end

-- The thing the server has tagged, unless it is gone with its map.
local function goal(): Instance?
	for _, thing in CollectionService:GetTagged(PuzzleConfig.GoalTag) do
		if thing:IsDescendantOf(Workspace) then
			return thing
		end
	end
	return nil
end

-- ── the fires ───────────────────────────────────────────────────────────────

--[[ `who`'s place among the ones on their feet, and how many they are. Everybody's screen
     counts them the same way, so no two are sent to one fire while there are enough. ]]
local function placeOf(who: Player): (number, number)
	local ids = {}
	for _, other in Players:GetPlayers() do
		local survivor = other:GetAttribute(Attributes.Player.State)
		if survivor == STATE.Healthy or survivor == STATE.Hurt then
			table.insert(ids, other.UserId)
		end
	end
	table.sort(ids)
	return table.find(ids, who.UserId) or 1, math.max(#ids, 1)
end

local function fires(eyes: any): Step?
	local place, crew = placeOf(eyes.who)
	local total, now = 0, Workspace:GetServerTimeNow()
	-- Their own that is out, the lowest number first; else anybody's; and the one that goes out next.
	local mine: any, other: any = nil, nil
	local first, ends = 0, math.huge
	for _, model in CollectionService:GetTagged(PuzzleConfig.BeaconTag) do
		local order = tonumber(model:GetAttribute(PZ.BeaconOrder)) or 0
		if order < 1 or not model:IsDescendantOf(Workspace) then
			continue
		end
		total += 1
		local until_ = tonumber(model:GetAttribute(PZ.BeaconUntil)) or 0
		if model:GetAttribute(PZ.BeaconLit) == true and until_ > now then
			if until_ < ends then
				first, ends = order, until_
			end
		elseif (order - place) % crew == 0 then
			mine = if mine and mine.order < order then mine else { order = order, model = model }
		else
			other = if other and other.order < order then other else { order = order, model = model }
		end
	end
	local next_ = mine or other
	if not next_ then
		return nil
	end
	local sub = if first > 0
		then string.format(GUIDE.FireOut, first, math.max(math.ceil(ends - now), 0))
		else string.format(GUIDE.FireSub, total)
	local step = CampaignGuide.make("loot.fire", string.format(GUIDE.FireLight, next_.order), sub)
	step.goal, step.mark = next_.model, string.format(GUIDE.FireMark, next_.order)
	-- Nearly out: said as a warning, because a circuit is lost with it.
	step.warn = first > 0 and ends - now <= 5
	return step
end

-- ── the room ────────────────────────────────────────────────────────────────

local function reachOf(thing: any): number
	if thing ~= measured then
		measured = thing
		local size = if thing:IsA("Model") then thing:GetExtentsSize() else thing.Size
		reach = math.clamp(math.max(size.X, size.Z) / 2 + 4, ROOM_LEAST, ROOM_MOST)
	end
	return reach
end

local function room(label: string, eyes: any): Step?
	if been then
		return nil
	end
	local thing = goal()
	if not thing or not CampaignGuide.placeOf(thing) then
		return nil
	end
	local step = CampaignGuide.make("loot.room", GUIDE.RoomGo, GUIDE.RoomSub)
	step.goal, step.mark, step.reach = thing, label, reachOf(thing)
	local _, away, far = CampaignGuide.wayTo(step)
	-- There, and on its floor: it has nothing left to say. To whoever is only watching, for now.
	if away <= step.reach and far == "" then
		been = eyes.who == Players.LocalPlayer and eyes.body ~= nil
		return nil
	end
	return step
end

-- ── what comes next ─────────────────────────────────────────────────────────

local function work(): Step?
	local kind = wordOf(GA.ClueStep)
	if kind ~= STEP.Room then
		been = false
	end
	if kind == "" or not isOn() or wordOf(GA.WaypointLabel) == GameModeConfig.Extraction.Label then
		return nil
	end
	local order = math.floor(tonumber(Workspace:GetAttribute(GA.ClueStepOrder)) or 0)
	local word = wordOf(GA.ClueStepWord)
	if kind == STEP.Fire then
		return fires(CampaignGuide.eyes())
	elseif kind == STEP.Room then
		return room(word, CampaignGuide.eyes())
	end

	local step: Step
	if kind == STEP.Clue then
		step = CampaignGuide.make("loot.clue", string.format(GUIDE.ClueFind, order), word)
		step.mark = string.format(GUIDE.ClueMark, order)
	elseif kind == STEP.Code then
		step = CampaignGuide.make("loot.code", string.format(GUIDE.CodeType, word), GUIDE.CodeSub)
		step.mark = GUIDE.CodeMark
	elseif kind == STEP.Machine then
		step = CampaignGuide.make("loot.machine", string.format(GUIDE.MachinePower, order), GUIDE.MachineSub)
		step.mark = string.format(GUIDE.MachineMark, order)
	elseif kind == STEP.Box then
		local box = string.split(word, ", ")[order] or "?"
		if box == "?" then
			-- Nowhere to point at, then.
			return CampaignGuide.make("loot.box", GUIDE.BoxAny, GUIDE.BoxAnySub)
		else
			step = CampaignGuide.make(
				"loot.box",
				string.format(GUIDE.BoxOn, box),
				string.format(GUIDE.BoxSub, word)
			)
			step.mark = string.format(GUIDE.BoxMark, box)
		end
	else
		return nil
	end
	step.goal = goal()
	return step
end

-- ── public ──────────────────────────────────────────────────────────────────

local kept: Step? = nil
local keptAt = -math.huge

--[[ What comes next, or nil. The same table to everybody who asks within KEEP: read it, never
     write to it. ]]
function ClueGuide.read(): Step?
	local now = os.clock()
	if now - keptAt >= KEEP or now < keptAt then
		kept, keptAt = work(), now
	end
	return kept
end

--[[ Whether the team arrow, saying `label`, is about the room the guide leads to or has led
     them to: it is one mark or the other, and never both. ]]
function ClueGuide.owns(label: string): boolean
	return label ~= "" and wordOf(GA.ClueStep) == STEP.Room and label == wordOf(GA.ClueStepWord) and isOn()
end

-- Whether they have been to the open room, and the whole objective is behind them.
function ClueGuide.isDone(): boolean
	ClueGuide.read()
	return been and isOn()
end

return ClueGuide
