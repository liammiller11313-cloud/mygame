--!strict
--[[
	Openings — where boards can be nailed up (Classic: Level/BoardService, UI/BoardsController).

	One set of rules for both sides. The prompt asks from the player's own body, ten times a second, and the server
	asks from its own copy of that body when USE is held; both call the same function here, so a prompt never offers
	what the server would refuse. Nothing here changes the world.

	── WHAT AN OPENING IS ──────────────────────────────────────────────────────
	A gap one can walk through between two things that stand fast: a doorway, an alley, the space between a wall and
	the next. It is looked for ahead of the body, in steps of half a stud, with a ray to each side. The first side that
	is hit says how the opening lies, and the other is looked for straight across from there and not across the body:
	somebody who stands a little askew before a doorway is still before a doorway. The narrowest wins, so a door at
	the end of a passage goes before the passage.

	It has to be somewhere boards can be nailed TO: both sides solid, held fast, visible and no glass, at knee, chest
	and head height, or the topmost plank would hang in the air. The floor is level and as high as the player's, there
	is nothing in the gap, and it goes on behind. Where any of that is missing there is simply no offer, and no word
	about it: on most of a map there is no opening.

	── AND WHERE NONE MAY GO ───────────────────────────────────────────────────
	Near the start, the workbench and whatever belongs to an objective. The server puts an unseen mark at each
	(Attributes.NoBoardsTag) and both sides keep off those. A mark is also how the server says no later: where boards
	turned out to be on the only way there is, or on something that breaks.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local BarricadeConfig = require(Shared.Config.BarricadeConfig)
local ClassicConfig = require(Shared.Config.ClassicConfig)

local RULES = ClassicConfig.Boards
local BA = Attributes.Barricade
local BOARDS = Attributes.Boards

local UP = Vector3.yAxis

--[[ On the floor in the middle of it: X runs across, -Z is the way through, away from whoever stands before it. ]]
export type Opening = { frame: CFrame, width: number }

local Openings = {}

-- Why there can be none where there is an opening.
Openings.Why = table.freeze({
	Body = "Body",
	Start = "Start",
	Goal = "Goal",
	Bench = "Bench",
	OnlyWay = "OnlyWay",
	Breaks = "Breaks",
	Most = "Most",
	-- There are boards here already: those have a prompt of their own.
	Boards = "Boards",
})

-- ── what it looks for, in studs ─────────────────────────────────────────────

local STEP = 0.5
local FROM = 1.5
-- Whoever nails stands this far off at the least, or they would be in it themselves.
local STAND = 1.9
-- One look never takes more rays than this, whatever there is around.
local MOST_RAYS = 30
local CHEST = 3
-- Heights over the floor at which both sides have to be there.
local HELD_AT = { 1, 4.9 }
local KERB = 1.2
local UNEVEN = 0.6
local EDGE = 0.6 -- how far the two sides may stand in or out from where they were at the chest
local BEYOND = 3
-- What is in the gap itself: so high, and so deep.
local HIGH = 5.4
local DEEP = 1

-- The sides look at each other, and across the player's way more than along it.
local FACING = -0.94
local ACROSS = 0.6
local SHEER = 0.25

-- ── the planks, which the ghost and the real ones share ─────────────────────

local PLANK_HIGH = 0.9
local PLANK_GAP = 0.45
local PLANK_FOOT = 0.6
local PLANK_THICK = 0.35
local TILT = math.rad(3)
Openings.Thick = PLANK_THICK
-- How deep the floor is round a set that costs a zombie something to cross (PathfindingModifier).
Openings.Deep = 8
Openings.High = PLANK_FOOT + RULES.Planks * PLANK_HIGH + (RULES.Planks - 1) * PLANK_GAP

export type Piece = { frame: CFrame, size: Vector3 }

--[[ Where each plank of a set goes, from the floor up. `seed` turns each a little its own way: nobody nails straight
     in the dark. They reach a hair into both sides, and no more. ]]
function Openings.planks(opening: Opening, seed: number): { Piece }
	local random = Random.new(seed)
	local pieces: { Piece } = {}
	for index = 1, RULES.Planks do
		local y = PLANK_FOOT + PLANK_HIGH / 2 + (index - 1) * (PLANK_HIGH + PLANK_GAP)
		table.insert(pieces, {
			frame = opening.frame
				* CFrame.new(0, y, 0)
				* CFrame.Angles(0, 0, random:NextNumber(-TILT, TILT) * math.min(1, 5 / opening.width)),
			size = Vector3.new(opening.width + 0.1, PLANK_HIGH, PLANK_THICK),
		})
	end
	return pieces
end

-- The two posts the planks are nailed to, one at each side, toward whoever nailed them.
function Openings.posts(opening: Opening): { Piece }
	local pieces: { Piece } = {}
	for _, side in { -1, 1 } do
		table.insert(pieces, {
			frame = opening.frame
				* CFrame.new(side * (opening.width / 2 - 0.2), Openings.High / 2, PLANK_THICK / 2 + 0.12),
			size = Vector3.new(0.4, Openings.High, 0.24),
		})
	end
	return pieces
end

-- ── who is in the way ───────────────────────────────────────────────────────

local function bodies(but: Player?): { Instance }
	local list: { Instance } = {}
	local horde = Workspace:FindFirstChild("Infected")
	if horde then
		table.insert(list, horde)
	end
	for _, player in Players:GetPlayers() do
		if player ~= but and player.Character then
			table.insert(list, player.Character)
		end
	end
	return list
end

local bodyParams = OverlapParams.new()
bodyParams.FilterType = Enum.RaycastFilterType.Include
bodyParams.RespectCanCollide = true
bodyParams.MaxParts = 1

--[[ Whether nobody, living or infected, stands in the gap. `deep` is how much of it is asked about: who claws at
     planks from behind is right behind them, and must not keep anybody from mending those. ]]
function Openings.isClear(opening: Opening, but: Player?, deep: number?): boolean
	bodyParams.FilterDescendantsInstances = bodies(but)
	local found = Workspace:GetPartBoundsInBox(
		opening.frame * CFrame.new(0, HIGH / 2, 0),
		Vector3.new(opening.width, HIGH, deep or DEEP),
		bodyParams
	)
	return #found == 0
end

-- ── where none may go ───────────────────────────────────────────────────────

local function levelAway(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

local function placeOf(instance: Instance): Vector3?
	if instance:IsA("BasePart") then
		return instance.Position
	elseif instance:IsA("Model") then
		return instance:GetPivot().Position
	end
	return nil
end

-- Another floor is another place.
local STOREY = 9

local function isNear(instance: Instance, at: Vector3, reach: number): boolean
	local place = placeOf(instance)
	return place ~= nil and math.abs(place.Y - at.Y) < STOREY and levelAway(place, at) < reach
end

--[[ How many sets the team may have up at once. ]]
function Openings.most(): number
	return RULES.Standing + math.max(#Players:GetPlayers() - 4, 0) * RULES.StandingEach
end

--[[ Why there may be no boards at `at`, which is on the floor, or nil. ]]
function Openings.keptOff(at: Vector3): string?
	local sets = CollectionService:GetTagged(Attributes.BoardsTag)
	for _, set in sets do
		if isNear(set, at, RULES.Between) then
			return Openings.Why.Boards
		end
	end
	for _, mark in CollectionService:GetTagged(Attributes.NoBoardsTag) do
		local reach = mark:GetAttribute(BOARDS.Reach)
		if isNear(mark, at, if typeof(reach) == "number" then reach else RULES.FromGoal) then
			return tostring(mark:GetAttribute(BOARDS.Why) or Openings.Why.Goal)
		end
	end
	for _, tag in { Attributes.JobGoalTag, Attributes.JobStationTag } do
		for _, goal in CollectionService:GetTagged(tag) do
			if isNear(goal, at, if tag == Attributes.JobGoalTag then RULES.FromJob else RULES.FromGoal) then
				return Openings.Why.Goal
			end
		end
	end
	if #sets >= Openings.most() then
		return Openings.Why.Most
	end
	return nil
end

-- ── the search ──────────────────────────────────────────────────────────────

local function flat(vector: Vector3): Vector3?
	local level = Vector3.new(vector.X, 0, vector.Z)
	return if level.Magnitude > 0.05 then level.Unit else nil
end

-- Whether a plank can be nailed to it.
local function holds(part: Instance): boolean
	return part:IsA("BasePart")
		and not part:IsA("Terrain")
		and part.Anchored
		and part.Transparency < 0.9
		and part.Material ~= Enum.Material.Glass
		and part.Material ~= Enum.Material.ForceField
		and not CollectionService:HasTag(part, BarricadeConfig.Tag)
end

type Found = { middle: Vector3, right: Vector3, width: number, sides: { BasePart } }

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.RespectCanCollide = true
rayParams.IgnoreWater = true

local solidParams = OverlapParams.new()
solidParams.FilterType = Enum.RaycastFilterType.Exclude
solidParams.RespectCanCollide = true
solidParams.MaxParts = 2

--[[ The whole of what has to be true of a gap that has been found, dearest last. ]]
local function isGood(found: Found, from: Vector3, foot: number): Opening?
	local width, right = found.width, found.right
	local middle = found.middle
	-- Whoever would nail stands before it, not in it, and sees it.
	if levelAway(middle, from) > RULES.Reach or Workspace:Raycast(from, middle - from, rayParams) then
		return nil
	end
	local floor = Workspace:Raycast(middle, UP * -(CHEST + KERB + 0.5), rayParams)
	if not floor or floor.Normal.Y < 0.85 or math.abs(floor.Position.Y - foot) > KERB then
		return nil
	end
	local base = Vector3.new(middle.X, floor.Position.Y, middle.Z)
	for _, side in { -1, 1 } do
		local at = base + right * (side * (width / 2 - 0.4)) + UP * 1.5
		local under = Workspace:Raycast(at, UP * -(1.5 + UNEVEN), rayParams)
		if not under or under.Position.Y - base.Y > UNEVEN then
			return nil
		end
		for _, height in HELD_AT do
			local hit = Workspace:Raycast(base + UP * height, right * (side * (width / 2 + EDGE)), rayParams)
			if not hit or hit.Distance < width / 2 - EDGE or not holds(hit.Instance) then
				return nil
			end
		end
	end
	local through = UP:Cross(right).Unit
	if through:Dot(middle - from) < 0 then
		through = -through
	end
	if Workspace:Raycast(middle, through * BEYOND, rayParams) then
		return nil
	end
	local frame = CFrame.fromMatrix(base, through:Cross(UP), UP, -through)
	local solid = Workspace:GetPartBoundsInBox(
		frame * CFrame.new(0, 0.3 + HIGH / 2, 0),
		Vector3.new(math.max(width - 0.4, 1), HIGH - 0.3, DEEP * 0.6),
		solidParams
	)
	for _, part in solid do
		-- Not the ground: that is in every box by its bounds, and what of it stands in the way the rays have met.
		if not part:IsA("Terrain") then
			return nil
		end
	end
	return { frame = frame, width = width }
end

--[[
	The opening ahead of `root`, or nil; and, where there is one that must not be boarded up, nil and Openings.Why.
	The third value is what its two sides are made of, for the server, which knows more about them.
]]
function Openings.at(root: BasePart, who: Player?): (Opening?, string?, { BasePart }?)
	local ahead = flat(root.CFrame.LookVector)
	if not ahead then
		return nil, nil, nil
	end
	local out = bodies(nil)
	local gore = Workspace:FindFirstChild("FL_Gore")
	if gore then
		table.insert(out, gore)
	end
	rayParams.FilterDescendantsInstances = out
	solidParams.FilterDescendantsInstances = out

	local ground = Workspace:Raycast(root.Position, UP * -7, rayParams)
	if not ground then
		return nil, nil, nil
	end
	local foot = ground.Position.Y
	local from = Vector3.new(root.Position.X, foot + CHEST, root.Position.Z)
	local far = RULES.Reach
	local wall = Workspace:Raycast(from, ahead * far, rayParams)
	if wall then
		far = wall.Distance - 0.2
	end

	local across = ahead:Cross(UP)
	local best: Found? = nil
	local run = 0
	local rays = 2
	for away = FROM, far, STEP do
		if rays >= MOST_RAYS then
			break
		end
		local at = from + ahead * away
		for _, side in { 1, -1 } do
			local hit = Workspace:Raycast(at, across * (side * RULES.Widest), rayParams)
			rays += 1
			local face = if hit
					and math.abs(hit.Normal.Y) < SHEER
					and holds(hit.Instance)
				then flat(hit.Normal)
				else nil
			if hit and face and face:Dot(across * -side) > ACROSS then
				local over = Workspace:Raycast(hit.Position + face * 0.05, face * RULES.Widest, rayParams)
				rays += 1
				local other = if over and holds(over.Instance) then flat(over.Normal) else nil
				if over and other and other:Dot(face) < FACING then
					local width = over.Distance + 0.05
					local middle = hit.Position + face * (width / 2)
					if width >= RULES.Narrowest and levelAway(middle, from) >= STAND then
						if not best or width < best.width - 0.25 then
							best = {
								middle = middle,
								right = face * -side,
								width = width,
								sides = { hit.Instance :: BasePart, over.Instance :: BasePart },
							}
							run = 1
						elseif run > 0 and run < 3 and math.abs(width - best.width) <= 0.25 then
							-- The same one, half a stud further in: a wall has a thickness, and boards go in its middle.
							best.middle = (best.middle * run + middle) / (run + 1)
							run += 1
						else
							run = 0
						end
					end
					break
				end
			end
		end
	end
	if not best then
		return nil, nil, nil
	end
	local opening = isGood(best, from, foot)
	if not opening then
		return nil, nil, nil
	end
	local why = Openings.keptOff(opening.frame.Position)
	if not why and not Openings.isClear(opening, who) then
		why = Openings.Why.Body
	end
	if why then
		return nil, why, best.sides
	end
	return opening, nil, best.sides
end

-- ── a set that stands ───────────────────────────────────────────────────────

--[[ How many of its planks are still up, and what is left of them, 0 to 1. ]]
function Openings.standing(set: Instance): (number, number)
	local up, left, whole = 0, 0, 0
	for _, plank in set:GetChildren() do
		local most = plank:GetAttribute(BA.MaxHealth)
		local health = plank:GetAttribute(BA.Health)
		if typeof(most) == "number" and typeof(health) == "number" and health > 0 then
			up += 1
			left += health
			whole += most
		end
	end
	return up, if whole > 0 then left / whole else 0
end

-- Under this much of what it had, a set with all its planks is worth a new one.
local WORN = 0.6

export type Task = "Nail" | "Mend" | "Down"

--[[ What holding USE at a set does for somebody with so many boards on them: go on nailing one that was never
     finished, put back what is missing, or take it down. ]]
function Openings.task(set: Instance, carried: number): Task
	if set:GetAttribute(BOARDS.Done) ~= true then
		return "Nail"
	end
	local up, left = Openings.standing(set)
	if carried > 0 and (up < RULES.Planks or left < WORN) then
		return "Mend"
	end
	return "Down"
end

-- How far from the middle of a set one can still do something to it. Nailing takes a hammer, not a long arm.
local ARM = table.freeze({ Nail = RULES.Reach + 1, Mend = RULES.Reach + 1, Down = 10 })

--[[ Whether somebody at `from` can get at a set for that: near enough, and with nothing solid between, for its other
     side is as near and so is the room behind the next wall. ]]
function Openings.reaches(set: Model, from: Vector3, task: Task): boolean
	local middle = set:GetPivot().Position
	if levelAway(middle, from) > ARM[task] or math.abs(middle.Y - from.Y) > STOREY / 2 then
		return false
	end
	local out = bodies(nil)
	table.insert(out, set)
	local gore = Workspace:FindFirstChild("FL_Gore")
	if gore then
		table.insert(out, gore)
	end
	rayParams.FilterDescendantsInstances = out
	return Workspace:Raycast(from, middle - from, rayParams) == nil
end

return table.freeze(Openings)
