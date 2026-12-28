--!strict
--[[
	TowerFuse — the wires behind a Campaign light tower's fuse: the board of
	tiles a team turns until the current gets from the fuse to the lamp
	(CampaignConfig.TowerPuzzles: FuseColumns to FuseSlack, and the ladder's rows of
	the same for a harder one: `size`). What a board is,
	and where the current goes on one, is Shared/Util/WireFlow; this deals one
	and reads the turns that come back.

	Server only, like every template here. A board has no secret to keep (it is
	solved by looking at it), but whether the lamp is lit is decided here, from
	the turns and the tiles this dealt, and never taken from a screen.

	── DEALT FROM A WAY THROUGH ────────────────────────────────────────────────
	`lay` starts at the answer, as PhaseAlign does: a way from the fuse to the
	lamp, one of every way across the board that is FuseRoute tiles long, each as
	likely as any other. Its tiles get the wire that way needs (a third arm now
	and then, a tee), the rest any wire at all, and then every one is turned at
	random. So there is no such thing as a dealt board that cannot be finished.
	The first tile always takes the current, so that somebody who has never seen
	the board sees the light come in, stop, and spark.

	── AND MEASURED ────────────────────────────────────────────────────────────
	`fewest` tries every way across, not only the one it was laid from, for the
	fewest quarter turns clockwise that light the lamp. `deal` keeps only a board
	whose fewest lies in FuseTurns: never one that is lit as dealt or that one
	lucky tap would light, never a slog. The bonus is measured against the same
	number, and clockwise alone, because a finger can only turn a tile one way: a
	mouse or a gamepad that turns back does it in no more.

	scripts/campaign_puzzles.py ports every function here line for line, deals
	thousands of boards with it (each solvable, dark as dealt, inside FuseTurns,
	no two alike in a round) and holds each function to the exact Luau it was
	ported from.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CampaignConfig = require(Shared.Config.CampaignConfig)
local WireFlow = require(Shared.Util.WireFlow)

local PUZZLES = CampaignConfig.TowerPuzzles
local SIDES = WireFlow.Sides
local OPPOSITE = WireFlow.Opposite

--[[ Boards laid before a deal is given up on. About one in five passes, so this
     many in a row failing means a config no board can meet, and the fuse then
     does its job without one (TowerPuzzles.onFit). ]]
local TRIES = 400

local TowerFuse = {}

export type Deal = WireFlow.Board & {
	fewest: number, -- the fewest quarter turns clockwise that light the lamp
	budget: number, -- and how many a clean job may take: FuseSlack more
}

-- How big a board is, how long the way across it, and how many turns it may need.
export type Size = { columns: number, rows: number, route: { number }, turns: { number } }

--[[ The board of `level` on the ladder (TowerPuzzles.Ladder), or, with none, the one
     every fuse had before there was a ladder. Its first level is the same one. ]]
function TowerFuse.size(level: number?): Size
	if not level then
		return {
			columns = PUZZLES.FuseColumns,
			rows = PUZZLES.FuseRows,
			route = PUZZLES.FuseRoute,
			turns = PUZZLES.FuseTurns,
		}
	end
	local ladder = PUZZLES.Ladder
	return {
		columns = ladder.FuseColumns[level],
		rows = ladder.FuseRows[level],
		route = { ladder.FuseRouteLeast[level], ladder.FuseRouteMost[level] },
		turns = { ladder.FuseTurnsLeast[level], ladder.FuseTurnsMost[level] },
	}
end

-- What a tile off the way may be, as sides: corners most, straights next, a tee here and there.
local SHAPES = table.freeze({ 3, 3, 3, 5, 5, 7 })

--[[ Every way across `board` from the fuse's tile to the lamp's, each `low` to
     `high` tiles long and none through a tile twice, as lists of tiles. ]]
function TowerFuse.ways(board: WireFlow.Board, low: number, high: number): { { number } }
	local first, last = WireFlow.gates(board)
	local found = {}
	local way = { first }
	local used = { [first] = true }
	local function go(tile: number)
		if tile == last and #way >= low then
			table.insert(found, table.clone(way))
		end
		if #way >= high then
			return
		end
		for _, side in SIDES do
			local next = WireFlow.beside(board, tile, side)
			if next > 0 and not used[next] then
				used[next] = true
				table.insert(way, next)
				go(next)
				table.remove(way)
				used[next] = nil
			end
		end
	end
	go(first)
	return found
end

-- The side of `tile` that `other`, the tile next to it, is on.
local function sideTo(board: WireFlow.Board, tile: number, other: number): number
	for _, side in SIDES do
		if WireFlow.beside(board, tile, side) == other then
			return side
		end
	end
	return 0
end

-- The first or the second of the sides `sides` leaves free, clockwise from the top.
local function otherSide(sides: number, place: number): number
	for _, side in SIDES do
		if not WireFlow.has(sides, side) then
			place -= 1
			if place == 0 then
				return side
			end
		end
	end
	return 0
end

-- The fewest quarter turns clockwise after which `sides` has all of `wanted`; nil when none give it.
local function turnsTo(sides: number, wanted: number): number?
	for turns = 0, 3 do
		if WireFlow.has(WireFlow.turned(sides, turns), wanted) then
			return turns
		end
	end
	return nil
end

--[[ The fewest quarter turns clockwise that light `board`'s lamp as it is
     dealt, over every way across it; nil when no way does. ]]
function TowerFuse.fewest(board: WireFlow.Board): number?
	local first, last = WireFlow.gates(board)
	local best: number? = nil
	local used = { [first] = true }
	local function go(tile: number, from: number, spent: number)
		for _, side in SIDES do
			local turns = if side ~= from then turnsTo(board.tiles[tile], from + side) else nil
			if turns and (best == nil or spent + turns < best) then
				if tile == last and side == 2 then
					best = spent + turns
				else
					local next = WireFlow.beside(board, tile, side)
					if next > 0 and not used[next] then
						used[next] = true
						go(next, OPPOSITE[side], spent + turns)
						used[next] = nil
					end
				end
			end
		end
	end
	go(first, 8, 0)
	return best
end

--[[ One board, laid from a way through it and then turned about: see the
     header. Nil when no way across is as long as `size` asks. ]]
local function lay(random: Random, size: Size): WireFlow.Board?
	local columns, rows = size.columns, size.rows
	local board = {
		columns = columns,
		rows = rows,
		entry = random:NextInteger(1, rows),
		exit = random:NextInteger(1, rows),
		tiles = table.create(columns * rows, 0),
	}
	local ways = TowerFuse.ways(board, size.route[1], size.route[2])
	if #ways == 0 then
		return nil
	end
	local way = ways[random:NextInteger(1, #ways)]
	for place, tile in way do
		local from = if place == 1 then 8 else sideTo(board, tile, way[place - 1])
		local to = if place == #way then 2 else sideTo(board, tile, way[place + 1])
		board.tiles[tile] = from + to
		if random:NextNumber() < PUZZLES.FuseTee then
			board.tiles[tile] += otherSide(from + to, random:NextInteger(1, 2))
		end
	end
	for tile = 1, columns * rows do
		if board.tiles[tile] == 0 then
			board.tiles[tile] = SHAPES[random:NextInteger(1, #SHAPES)]
		end
		board.tiles[tile] = WireFlow.turned(board.tiles[tile], random:NextInteger(0, 3))
	end
	local first = way[1]
	board.tiles[first] = WireFlow.turned(board.tiles[first], turnsTo(board.tiles[first], 8) or 0)
	return board
end

-- A board as one string: the same for two boards only when they are the same board.
function TowerFuse.key(board: WireFlow.Board): string
	return string.format("%d:%d:%s", board.entry, board.exit, table.concat(board.tiles, ","))
end

--[[ A board to play, its fewest turns inside FuseTurns and unlike any whose key
     is in `dealt` (this round's), every choice from the Random handed in. Its
     own key goes into `dealt`. Nil when none was found in TRIES. `level` is how
     hard, on the ladder. ]]
function TowerFuse.deal(random: Random, dealt: { [string]: boolean }, level: number?): Deal?
	local size = TowerFuse.size(level)
	local low, high = size.turns[1], size.turns[2]
	for _ = 1, TRIES do
		local board = lay(random, size)
		if not board then
			return nil
		end
		local fewest = TowerFuse.fewest(board)
		local key = TowerFuse.key(board)
		if fewest and fewest >= low and fewest <= high and not dealt[key] then
			dealt[key] = true
			return {
				columns = board.columns,
				rows = board.rows,
				entry = board.entry,
				exit = board.exit,
				tiles = board.tiles,
				fewest = fewest,
				budget = fewest + PUZZLES.FuseSlack,
			}
		end
	end
	return nil
end

--[[ What came back for `deal`: the quarter turns each tile stands at (0 to 3),
     and last how many turns it took in all. `answer` is Pack.sanitise's, so
     whole numbers; this is the shape and the range, nil when either is wrong.
     The count is held to the least those turns can have taken, so a claim of
     fewer earns nothing. ]]
function TowerFuse.read(deal: Deal, answer: { number }): ({ number }?, number)
	local count = deal.columns * deal.rows
	if #answer ~= count + 1 then
		return nil, 0
	end
	local turns = {}
	local least = 0
	for tile = 1, count do
		local turn = answer[tile]
		if turn < 0 or turn > 3 then
			return nil, 0
		end
		turns[tile] = turn
		least += math.min(turn, 4 - turn)
	end
	return turns, math.max(answer[count + 1], least)
end

-- Whether `turns` (read's) light the lamp.
function TowerFuse.check(deal: Deal, turns: { number }): boolean
	return WireFlow.flow(deal, turns).lit
end

return TowerFuse
