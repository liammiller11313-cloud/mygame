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
	player is given fires of their own, shared out by number, and keeps the one they are on
	their way to.

	── WHEN THERE IS NONE ──────────────────────────────────────────────────────
	Outside Classic, on a map without a loot room, with the setting off, and from the moment
	the flare is up: then the light is the only place to be. And once they have been in the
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
--[[ From how near the open room needs no more than a mark, in studs: its own size, within
     these two. The boards on a door are a small thing in a maze; a loot room can be a building. ]]
local ROOM_LEAST, ROOM_MOST = 10, 26
-- And how near a door, where that is all there is to come to, they have found it.
local DOOR = 6

local ClueGuide = {}

-- They have been in the room that is open now.
local been = false
-- How near needs no more than a mark, worked out once for each.
local measured: Instance? = nil
local reach = ROOM_LEAST
-- The fire they are being led to, and who that is: a spectator goes from one player to the next.
local led = 0
local ledWho: Player? = nil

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

--[[ `who`'s place among the ones in the round, and how many they are. Everybody's screen
     counts them the same way, so no two are sent to one fire while there are enough. One who is
     on the ground, pinned or hanging keeps theirs: a few seconds of that would send everybody
     else somewhere new, and back again. ]]
local function placeOf(who: Player): (number, number)
	local ids = {}
	for _, other in Players:GetPlayers() do
		local survivor = other:GetAttribute(Attributes.Player.State)
		if survivor ~= nil and survivor ~= STATE.Dead and survivor ~= STATE.Spectating then
			table.insert(ids, other.UserId)
		end
	end
	table.sort(ids)
	return table.find(ids, who.UserId) or 1, math.max(#ids, 1)
end

--[[ Which of the `dark` ones is theirs, of `total`. The one they are on their way to, for as long
     as it is out: nobody is turned round a step from it because another has burned down. Alone,
     the next one round the ring from `newest`, the one lit last. Among several, their own, the
     lowest number first; and with their own burning they help from the other end, because the
     lowest is the one whoever it belongs to is on. ]]
local function pick(
	dark: { [number]: Instance },
	total: number,
	place: number,
	crew: number,
	newest: number
): number
	if dark[led] then
		return led
	end
	local best, least = 0, math.huge
	for order in dark do
		local cost = if crew == 1
			then (order - newest - 1) % total
			elseif (order - place) % crew == 0 then order
			else total * 2 - order
		if cost < least then
			best, least = order, cost
		end
	end
	return best
end

local function fires(eyes: any): Step?
	if eyes.who ~= ledWho then
		led, ledWho = 0, eyes.who
	end
	local place, crew = placeOf(eyes.who)
	local total, now = 0, Workspace:GetServerTimeNow()
	local dark: { [number]: Instance } = {}
	-- The one that goes out next, and when; and the one that has the longest to burn.
	local first, ends = 0, math.huge
	local newest, latest = 0, 0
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
			if until_ > latest then
				newest, latest = order, until_
			end
		else
			dark[order] = model
		end
	end
	led = pick(dark, total, place, crew, newest)
	if led == 0 then
		return nil
	end
	local sub = if first > 0
		then string.format(GUIDE.FireOut, first, math.max(math.ceil(ends - now), 0))
		else string.format(GUIDE.FireSub, total)
	local step = CampaignGuide.make("loot.fire", string.format(GUIDE.FireLight, led), sub)
	step.goal, step.mark = dark[led], string.format(GUIDE.FireMark, led)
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

--[[ Whether `at` is in the open room, or at its door where the thing is only that. How near its
     middle somebody is says nothing about its walls: one who has run past the back of it has not
     found the way in. ]]
local function within(thing: any, at: Vector3): boolean
	local frame, size
	if thing:IsA("Model") then
		frame, size = thing:GetBoundingBox()
	else
		frame, size = thing.CFrame, thing.Size
	end
	local offset = frame:PointToObjectSpace(at)
	return math.abs(offset.X) <= math.max(size.X / 2, DOOR)
		and math.abs(offset.Z) <= math.max(size.Z / 2, DOOR)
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
	local _, _, far = CampaignGuide.wayTo(step)
	-- In it, and on its floor: there is nothing left to say. To whoever is only watching, for now.
	if far == "" and eyes.body and within(thing, eyes.body) then
		been = eyes.who == Players.LocalPlayer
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
	if kind ~= STEP.Fire then
		led = 0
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
		--[[ WHICH door is the server's to say, in the same words as with the guide off: the card's own
		     line has them, and is not up while this is (VaultController). ]]
		local hint = wordOf(GA.TrackerHint)
		local where = if hint ~= "" then hint else GUIDE.CodeSub
		step = CampaignGuide.make("loot.code", string.format(GUIDE.CodeType, word), where)
		step.alone = where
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
