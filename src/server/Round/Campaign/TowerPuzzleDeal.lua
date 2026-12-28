--!strict
--[[
	TowerPuzzleDeal — the ladder: which puzzle each light tower of a round asks for,
	and how hard a level makes it (CampaignConfig.TowerPuzzles.Ladder).

	── THE DEAL (`round`) ──────────────────────────────────────────────────────
	At prep, for every tower of the round at once. The first is one of First, the
	three that explain themselves, and never the one the round before it on this
	server began with. After it each tower takes the sort there have been fewer of so
	far, walking (Walks) or a board at the box (PanelKinds), and a toss where they are
	even. So nobody walks three times running, no round is all boards, and none ever
	has the same puzzle twice.

	── THE LEVEL ───────────────────────────────────────────────────────────────
	One more than the light towers lit before this one unlocks, 1 to 5 (`levelOf`),
	and the column to read in every row of the ladder (`at`). Nothing here knows what a
	level does to a board: that is the board's own (Level/Generators, by Pack.deal).

	── WITH THE LADDER OFF ─────────────────────────────────────────────────────
	Kinds in their order, and OldPanels on the Panel towers (TowerPuzzleSpots.kindFor
	and dealPanels), at no level, which is how every puzzle was before.

	Pure: it reads its arguments and the config. scripts/campaign_puzzles.py ports
	`round`, `at` and `levelOf` line for line and holds each to the exact Luau.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CampaignConfig = require(Shared.Config.CampaignConfig)
local GeneratorConfig = require(Shared.Config.GeneratorConfig)

local TowerPuzzleSpots = require(script.Parent.TowerPuzzleSpots)

local PUZZLES = CampaignConfig.TowerPuzzles
local LADDER = PUZZLES.Ladder

-- What one tower is dealt: its kind (Types.PuzzleKind) and, for a Panel, which board.
export type Pick = { kind: string, panel: string? }

local TowerPuzzleDeal = {}

-- How many rungs the ladder has: the length of its rows.
TowerPuzzleDeal.Levels = #LADDER.Cans

-- `list` in another order, every one as likely as any other.
local function shuffled(list: { string }, random: Random): { string }
	local out = table.clone(list)
	for index = #out, 2, -1 do
		local swap = random:NextInteger(1, index)
		out[index], out[swap] = out[swap], out[index]
	end
	return out
end

-- The first of `list` that is not `but`, taken out of it; its last one when there is no other.
local function take(list: { string }, but: string?): string?
	for index, name in list do
		if name ~= but then
			table.remove(list, index)
			return name
		end
	end
	return table.remove(list)
end

-- The boards a tower can be dealt: PanelKinds, but for any this build has no board of.
function TowerPuzzleDeal.boards(): { string }
	local out = {}
	for _, name in PUZZLES.PanelKinds do
		if (GeneratorConfig.Kind :: any)[name] ~= nil then
			table.insert(out, name)
		end
	end
	return out
end

-- The pick that puzzle `name` is: one you walk for by its own name, any other a board.
function TowerPuzzleDeal.pick(name: string): Pick
	if table.find(LADDER.Walks, name) then
		return { kind = name }
	end
	return { kind = "Panel", panel = name }
end

--[[ `count` towers' puzzles, in tower order: see the header. `last` is what the round
     before began with (its puzzle's name), if there was one. Fewer than `count` only
     when there are not that many different ones. ]]
function TowerPuzzleDeal.round(count: number, random: Random, last: string?): { Pick }
	local walks = shuffled(LADDER.Walks, random)
	local boards = shuffled(TowerPuzzleDeal.boards(), random)
	local starts = {}
	for _, name in shuffled(LADDER.First, random) do
		if table.find(walks, name) or table.find(boards, name) then
			table.insert(starts, name)
		end
	end
	local picks = {}
	local lead = 0 -- how many more were walked for than were boards
	for tower = 1, count do
		local name: string? = nil
		if tower == 1 then
			name = take(starts, last)
		end
		if not name then
			local walk = lead < 0 or (lead == 0 and random:NextInteger(1, 2) == 1)
			name = if walk then take(walks) or take(boards) else take(boards) or take(walks)
		end
		if not name then
			break
		end
		for _, list in { walks, boards } do
			local at = table.find(list, name)
			if at then
				table.remove(list, at)
			end
		end
		local pick = TowerPuzzleDeal.pick(name)
		lead += if pick.panel then -1 else 1
		table.insert(picks, pick)
	end
	return picks
end

-- The same with the ladder off.
function TowerPuzzleDeal.asBefore(count: number, random: Random): { Pick }
	local picks = {}
	local panels = 0
	for tower = 1, count do
		local kind = TowerPuzzleSpots.kindFor(tower)
		if kind == "Panel" then
			panels += 1
		end
		picks[tower] = { kind = kind }
	end
	local dealt = TowerPuzzleSpots.dealPanels(panels, random)
	local given = 0
	for _, pick in picks do
		if pick.kind == "Panel" then
			given += 1
			pick.panel = dealt[given]
		end
	end
	return picks
end

-- The level of a light tower that unlocks with `lit` of them lit before it.
function TowerPuzzleDeal.levelOf(lit: number): number
	return math.clamp(math.floor(lit) + 1, 1, TowerPuzzleDeal.Levels)
end

-- A row of the ladder at `level`: its last column for any level past it.
function TowerPuzzleDeal.at(row: { number }, level: number): number
	return row[math.clamp(level, 1, #row)]
end

-- The name a pick goes by, in the test switch and in the round after it: the board's, or the kind's.
function TowerPuzzleDeal.nameOf(pick: Pick): string
	return pick.panel or pick.kind
end

--[[ The puzzle somebody means by `name`, in any case, or nil: every one of Walks and
     every board of this build. ]]
function TowerPuzzleDeal.named(name: string): string?
	local wanted = string.lower(name)
	for _, list in { LADDER.Walks, TowerPuzzleDeal.boards() } do
		for _, known in list do
			if string.lower(known) == wanted then
				return known
			end
		end
	end
	return nil
end

return TowerPuzzleDeal
