--!strict
--[[
	WireFlow — which wires on a board of turned tiles carry the current.

	The one rule of CONNECT THE FUSE (Campaign's light tower 1), written once.
	The server deals a board and checks a finished one by it
	(Level/Puzzles/TowerFuse); the screen draws the current by it
	(UI/FuseBoard). So a lamp that lights in front of a player is a lamp the
	server calls lit, and no edit to one side can make the other wrong.

	── THE BOARD ───────────────────────────────────────────────────────────────
	`columns` by `rows` tiles, numbered row by row from the top left. A tile is
	the sides its wire comes out of, added up: Up 1, Right 2, Down 4, Left 8.
	`turns` is how many quarter turns clockwise each has been given since it was
	dealt, and a turn moves every side on by one, Left back round to Up. The
	fuse's wire reaches the left side of the first column in row `entry`; the
	lamp's leaves the right side of the last in row `exit`.

	Two tiles join where both have a wire on the side they share. The current
	goes everywhere it can: down every branch, round every loop.

	Pure: numbers in, numbers out. Nothing on it is secret, which is why it may
	live where every client can read it. scripts/campaign_puzzles.py ports each
	function here line for line.
]]

local WireFlow = {}

WireFlow.Up = 1
WireFlow.Right = 2
WireFlow.Down = 4
WireFlow.Left = 8

export type Board = {
	columns: number,
	rows: number,
	entry: number, -- the row the fuse's wire comes in at, on the left
	exit: number, -- the row the lamp's wire goes out at, on the right
	tiles: { number }, -- each tile's sides as dealt, row by row
}

-- Somewhere the current stops: at `side` of `tile`, facing `next`.
export type End = {
	tile: number, -- 0: the fuse's own wire, which the first tile does not take
	side: number, -- the side of `tile` it stops at (Right for the fuse's own)
	next: number, -- the tile across that side, 0 off the board
}

export type Flow = {
	depth: { number }, -- by tile: 1 for the first the current reaches, 2 for the next; 0 for none
	from: { number }, -- by tile: the side it came in by; 0 for none
	ends: { End },
	lit: boolean, -- it reaches the lamp
}

-- Clockwise from the top: the order everything here looks in.
local SIDES = table.freeze({ 1, 2, 4, 8 })
local OPPOSITE = table.freeze({ [1] = 4, [2] = 8, [4] = 1, [8] = 2 })
WireFlow.Sides = SIDES
WireFlow.Opposite = OPPOSITE

-- A tile's sides after `turns` quarter turns clockwise (any whole number, back is less than none).
function WireFlow.turned(sides: number, turns: number): number
	for _ = 1, turns % 4 do
		sides = if sides >= 8 then (sides - 8) * 2 + 1 else sides * 2
	end
	return sides
end

-- Whether `sides` has every side in `wanted`.
function WireFlow.has(sides: number, wanted: number): boolean
	return bit32.band(sides, wanted) == wanted
end

-- The tile across `side` of `tile`, 0 off the board.
function WireFlow.beside(board: Board, tile: number, side: number): number
	local columns = board.columns
	local column = (tile - 1) % columns + 1
	if side == 1 then
		return if tile > columns then tile - columns else 0
	elseif side == 2 then
		return if column < columns then tile + 1 else 0
	elseif side == 4 then
		return if tile <= columns * (board.rows - 1) then tile + columns else 0
	end
	return if column > 1 then tile - 1 else 0
end

-- The tile the fuse's wire comes in at, and the one the lamp's goes out at.
function WireFlow.gates(board: Board): (number, number)
	return (board.entry - 1) * board.columns + 1, board.exit * board.columns
end

--[[ Where the current goes with the tiles turned so: outward from the fuse,
     nearest first, so `depth` is the shortest way to each tile. ]]
function WireFlow.flow(board: Board, turns: { number }): Flow
	local count = board.columns * board.rows
	local first, last = WireFlow.gates(board)
	local depth, from = table.create(count, 0), table.create(count, 0)
	local ends: { End } = {}
	local flow = { depth = depth, from = from, ends = ends, lit = false }
	if not WireFlow.has(WireFlow.turned(board.tiles[first], turns[first]), 8) then
		table.insert(ends, { tile = 0, side = 2, next = first })
		return flow
	end
	depth[first], from[first] = 1, 8
	local queue = { first }
	local head = 1
	while head <= #queue do
		local tile = queue[head]
		head += 1
		local sides = WireFlow.turned(board.tiles[tile], turns[tile])
		for _, side in SIDES do
			if side == from[tile] or not WireFlow.has(sides, side) then
				continue
			end
			if tile == last and side == 2 then
				flow.lit = true
				continue
			end
			local next = WireFlow.beside(board, tile, side)
			local joined = next > 0
				and WireFlow.has(WireFlow.turned(board.tiles[next], turns[next]), OPPOSITE[side])
			if not joined then
				table.insert(ends, { tile = tile, side = side, next = next })
			elseif depth[next] == 0 then
				depth[next], from[next] = depth[tile] + 1, OPPOSITE[side]
				table.insert(queue, next)
			end
		end
	end
	return flow
end

return table.freeze(WireFlow)
