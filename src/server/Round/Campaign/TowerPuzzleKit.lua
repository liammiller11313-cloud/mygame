--!nonstrict
--[[
	TowerPuzzleKit — the small things every file of a light tower's puzzle uses: who can
	be asked what, the sounds and the lines, the props a press can name, the amber
	circles and what is published. Campaign/TowerPuzzles is the puzzle itself,
	TowerPuzzleCarry what is carried to its box and TowerPuzzleKeeper the one with the
	key; all three stand on this, and it on none of them.

	── THE PROPS A PRESS CAN NAME ──────────────────────────────────────────────
	`lookup` has a row for every instance that was ever tagged this round, by the very
	instance that carries the tag, which is the one a press must name as its target.
	A tag goes on in `register` and comes off in `retire`, and nowhere else.

	── CIRCLES ─────────────────────────────────────────────────────────────────
	Each thing to be found has an amber circle of its own, and keeps it: `holder` below
	is a load (TowerPuzzleCarry), a paper, or the puzzle itself for the one at the foot
	of its box and the one the key walks about in. `searchVersion` moves with any of
	them, so the team's arrow moves with it.

	Nothing runs at require time.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local Enums = require(Shared.Enums)
local GameConfig = require(Shared.Config.GameConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)

local TowerPuzzleProps = require(script.Parent.TowerPuzzleProps)
local Types = require(script.Parent.Types)

type Tower = Types.Tower
type TowerPuzzle = Types.TowerPuzzle

--[[ A prop a player can press: whose it is, what it is to its puzzle, and its
     tag. `live` goes false when it is untagged (the puzzle solved, or a thing that
     is carried taken or put back); the row itself stays until the reset, so a press
     that crossed that moment on the wire is still known (TowerPuzzles.onAct): a TAKE
     while somebody else carries it is told so, a code, open, switches or panel press
     after the solve is told ALREADY DONE, and the rest go unanswered: the carrier's
     own second TAKE, a TAKE on an old one while nobody carries it (dropped or sent
     home since), and a TAKE, READ or FIT after the solve. `of` is the load or the
     paper it belongs to. ]]
export type Row = {
	tower: Tower,
	puzzle: TowerPuzzle,
	role: string, -- "load" | "paper" | "plate"
	tag: string,
	live: boolean,
	of: any,
}

local TA = Attributes.LightTower
local STATE = Enums.SurvivorState

-- How long a player's callout holds: the radio's own.
local SAY_SECONDS = 3.2

local TowerPuzzleKit = {}

-- Twice the prompt's interact range, PuzzleService's reach: generous against
-- lag, and still nowhere near from across the map.
TowerPuzzleKit.REACH = GameConfig.Interaction.Range * 2
-- Timers are compared this far short, as Towers' are.
TowerPuzzleKit.EPSILON = 1e-6

-- Not standing at anything, PuzzleService's atMachine rule.
TowerPuzzleKit.UPRIGHT_ONLY = table.freeze({
	[STATE.Incapacitated] = true,
	[STATE.LedgeHanging] = true,
	[STATE.Pinned] = true,
	[STATE.Dead] = true,
	[STATE.Spectating] = true,
})

-- Every prop a player can press, by the instance that carries its tag.
local lookup: { [Instance]: Row } = {}
TowerPuzzleKit.lookup = lookup

local warned: { [string]: boolean } = {}

function TowerPuzzleKit.warnOnce(key: string, message: string)
	if warned[key] then
		return
	end
	warned[key] = true
	warn("[Campaign.Puzzles] " .. message)
end
local warnOnce = TowerPuzzleKit.warnOnce

function TowerPuzzleKit.flat(vector: Vector3): Vector3
	return Vector3.new(vector.X, 0, vector.Z)
end

-- Standing at `at`, looking flat toward `toward`; just standing there when the two meet.
function TowerPuzzleKit.facing(at: Vector3, toward: Vector3): CFrame
	local level = Vector3.new(toward.X, at.Y, toward.Z)
	if (level - at).Magnitude < 1e-3 then
		return CFrame.new(at)
	end
	return CFrame.lookAt(at, level)
end

function TowerPuzzleKit.rootOf(player: Player?): BasePart?
	local character = player and player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

function TowerPuzzleKit.survivorStateOf(player: Player): string?
	local survivors = Registry.find("SurvivorService")
	if not survivors or typeof(survivors.getState) ~= "function" then
		return nil
	end
	local ok, current = pcall(survivors.getState, survivors, player)
	return if ok and typeof(current) == "string" then current else nil
end

function TowerPuzzleKit.setAttribute(instance: Instance, name: string, value: any)
	if instance:GetAttribute(name) ~= value then
		instance:SetAttribute(name, value)
	end
end
local setAttribute = TowerPuzzleKit.setAttribute

--[[ A call into another lane's module whose failure must not undo what has
     already happened: an act whose state has flipped still answers, even if
     the box's lamp could not be changed. Nil when it threw. ]]
function TowerPuzzleKit.guarded(label: string, fn: (...any) -> ...any, ...: any): any
	local ok, result = pcall(fn, ...)
	if not ok then
		warnOnce("call:" .. label, label .. " threw: " .. tostring(result))
		return nil
	end
	return result
end
local guarded = TowerPuzzleKit.guarded

-- The sound, for a loop its owner has to stop; nil when none was played.
function TowerPuzzleKit.playOn(definition: any, part: Instance?): Sound?
	if typeof(part) ~= "Instance" or not part:IsA("BasePart") or not part.Parent then
		return nil
	end
	local audio = Registry.find("AudioService")
	if audio and typeof(audio.playOn) == "function" then
		local ok, sound = pcall(audio.playOn, audio, definition, part)
		return if ok and typeof(sound) == "Instance" then sound else nil
	end
	return nil
end

-- A player's own line, through the radio's queue: their name in capitals, and what they said.
function TowerPuzzleKit.callout(player: Player, text: string)
	local round = Registry.find("RoundService")
	if round and typeof(round.announce) == "function" then
		pcall(round.announce, round, string.upper(player.DisplayName), text, SAY_SECONDS)
	end
end

function TowerPuzzleKit.notice(player: Player, text: string)
	Remotes.Event.Notice:FireClient(player, { text = text, tone = "Warn" })
end

--[[ On their feet and in reach of the prop's pivot (PuzzleService's atMachine,
     measured from the pivot, which the props keep on the part a player aims
     at). No body, no reach: respawning is not a way round it. ]]
function TowerPuzzleKit.atMachine(player: Player, target: Instance, range: number): boolean
	if not target.Parent or not target:IsA("PVInstance") then
		return false
	end
	local current = TowerPuzzleKit.survivorStateOf(player)
	if current and TowerPuzzleKit.UPRIGHT_ONLY[current] then
		return false
	end
	local root = TowerPuzzleKit.rootOf(player)
	if not root then
		return false
	end
	return (root.Position - (target :: PVInstance):GetPivot().Position).Magnitude <= range
end

-- Out of the puzzle's trove and out of the world, whichever holds it.
function TowerPuzzleKit.discard(puzzle: TowerPuzzle, instance: Instance?)
	if typeof(instance) ~= "Instance" then
		return
	end
	if not puzzle.props:remove(instance) then
		instance:Destroy()
	end
end
local discard = TowerPuzzleKit.discard

-- The junction box's plate, the one part of it a player aims at.
function TowerPuzzleKit.plateOf(puzzle: TowerPuzzle): BasePart?
	local box = puzzle.box
	local plate = if typeof(box) == "table" then box.plate else nil
	return if typeof(plate) == "Instance" and plate:IsA("BasePart") then plate else nil
end

-- ── the props a press can name ──────────────────────────────────────────────

function TowerPuzzleKit.register(
	instance: Instance,
	tower: Tower,
	puzzle: TowerPuzzle,
	role: string,
	tag: string,
	of: any
)
	lookup[instance] = { tower = tower, puzzle = puzzle, role = role, tag = tag, live = true, of = of }
	CollectionService:AddTag(instance, tag)
end

-- Untagged, so no prompt offers it any more; its row stays, dead, until the reset.
function TowerPuzzleKit.retire(instance: Instance)
	local row = lookup[instance]
	if row and row.live then
		row.live = false
		CollectionService:RemoveTag(instance, row.tag)
	end
end

function TowerPuzzleKit.retireAll(puzzle: TowerPuzzle)
	for instance, row in lookup do
		if row.puzzle == puzzle then
			TowerPuzzleKit.retire(instance)
		end
	end
	--[[ A note or a tag stays where it stood, as scenery: its invisible hit
	     part stops taking aim, or it would go on swallowing prompts and
	     bullets for the rest of the round. (What is carried is taken away from
	     the floor, never retired in place.) ]]
	for _, paper in puzzle.papers do
		local thing = paper.thing
		if typeof(thing) == "Instance" and thing:IsA("Model") then
			for _, part in thing:GetDescendants() do
				if part:IsA("BasePart") then
					part.CanQuery = false
				end
			end
		end
	end
end

-- An arm that failed: its rows go with its props, and nothing it tagged stays pressable.
function TowerPuzzleKit.forgetAll(puzzle: TowerPuzzle)
	for instance, row in lookup do
		if row.puzzle == puzzle then
			lookup[instance] = nil
			CollectionService:RemoveTag(instance, row.tag)
		end
	end
end

-- The end of the round: every tag off, every row gone.
function TowerPuzzleKit.reset()
	for instance, row in lookup do
		pcall(CollectionService.RemoveTag, CollectionService, instance, row.tag)
	end
	table.clear(lookup)
end

-- ── what every screen reads ─────────────────────────────────────────────────

--[[ The puzzle on the tower model, for every card: its kind, its step, the board's
     name when it is one, how much of it is done where that can be counted (cans in,
     halves read) and, from the first read of the note or the tag on, the code or the
     order as said. Only once it is armed, and only what changed. ]]
function TowerPuzzleKit.publishPuzzle(tower: Tower, puzzle: TowerPuzzle)
	local model = tower.model
	if puzzle.step == "Idle" or not model or not model.Parent then
		return
	end
	setAttribute(model, TA.Puzzle, puzzle.kind)
	setAttribute(model, TA.PuzzleStep, puzzle.step)
	setAttribute(model, TA.PuzzleShown, puzzle.shown)
	setAttribute(model, TA.PuzzleBoard, puzzle.panelKind)
	setAttribute(model, TA.PuzzleHave, puzzle.have)
	setAttribute(model, TA.PuzzleWant, puzzle.want)
	-- On the box as well, where a prompt asks: at Connect it is anybody's to press.
	local plate = TowerPuzzleKit.plateOf(puzzle)
	if plate then
		setAttribute(plate, TA.PuzzleStep, puzzle.step)
	end
end

-- `holder`'s amber circle gone, and the arrow back on the tower at the next tick (arrowFor).
function TowerPuzzleKit.hideSearch(puzzle: TowerPuzzle, holder: any)
	local marker = holder.marker
	holder.marker = nil
	if holder.search then
		holder.search = nil
		puzzle.searchVersion += 1
	end
	discard(puzzle, marker)
end

--[[ `holder`'s amber circle round `centre`. The arrow points at the middle of one
     that shows (arrowFor), keyed by searchVersion so a moved circle moves it. ]]
function TowerPuzzleKit.showSearch(puzzle: TowerPuzzle, holder: any, centre: Vector3, radius: number)
	TowerPuzzleKit.hideSearch(puzzle, holder)
	holder.search = { centre = centre, radius = radius }
	puzzle.searchVersion += 1
	local marker = guarded("TowerPuzzleProps.marker", TowerPuzzleProps.marker, centre, radius, puzzle.props)
	if typeof(marker) == "Instance" then
		holder.marker = marker
	end
end

-- Every circle of this puzzle's.
function TowerPuzzleKit.hideAll(puzzle: TowerPuzzle)
	TowerPuzzleKit.hideSearch(puzzle, puzzle)
	for _, list in { puzzle.loads, puzzle.papers } do
		for _, holder in list do
			TowerPuzzleKit.hideSearch(puzzle, holder)
		end
	end
end

return TowerPuzzleKit
