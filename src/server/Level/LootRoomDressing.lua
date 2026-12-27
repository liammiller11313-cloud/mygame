--!nonstrict
--[[
	LootRoomDressing — furnishes a loot room that its author left bare, and gives it its light when it opens.

	A plain module that PuzzleService owns. A map asks for it with one word in PuzzleConfig (GateSpec.dress),
	and only Zombieville does: its loot room is the stock room of VOLT, a shop for electrical supplies. What
	there is to put into a room is a module of its own (Assets/VoltShop). Another room gets another one and a
	row in STYLES.

	── NOTHING OF THE MAP IS TOUCHED ───────────────────────────────────────────
	No part of the author's is moved, hidden, painted or changed. What is made here stands in one model
	straight in Workspace, beside the map and not in it, as the gunsmith's bench does: nothing that breaks,
	boards up, counts or searches a map's parts ever meets it, and no search by name finds the gate, the
	weapon or the money among it.

	── MEASURED, THEN PLANNED, THEN BUILT ──────────────────────────────────────
	RoomMeasure walks the room and says where its walls are. Then one thing after the other gets the best place
	there is for it, in the order of WISHES, until the room or the budget (MOST_PARTS) is used up. In a narrow
	passage that is little more than the board with the shop's name, and in a hall it is all of it. The same room gets
	the same things in the same places every time.

	What is kept free, and nothing big ever stands there:

	  * CLEAR studs round the weapon and the money
	  * a way 2 x WAY wide from the gate to both, down the middle of the room where it has one, and on into
	    every other part of the room
	  * DOORWAY studs behind the gate
	  * what one sees the weapon along, from the gate

	When the room cannot be understood nothing is built, and one line in the Output says why. When it can, one
	line says how big it is and what stands in it.

	── DARK, AND THEN NOT ──────────────────────────────────────────────────────
	Everything comes without current. `open` is the moment the last generator runs: the switch cabinet's lamps
	first, then the lamps one after another from the gate to the back, each with a flicker or two, and then
	the coil, which goes on sparking. With anybody's REDUCE MOTION on, the lamps come on without a flicker and
	the spark hardly moves. It is the whole server's then, because everybody sees the same lamps.

	── A FEW MILLISECONDS AT A TIME ────────────────────────────────────────────
	A big room takes some thousand looks. So the work is a thread that stops whenever its share of a frame is
	used up. It has the whole of five generators' time to be done, and if the room opens before that, the rest
	is done in one go.

	`clear` takes all of it away again, and does so by itself when the map goes.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AudioConfig = require(Shared.Config.AudioConfig)
local Registry = require(Shared.Util.Registry)
local Trove = require(Shared.Util.Trove)

local RoomMeasure = require(script.Parent.RoomMeasure)
local ShutRoom = require(script.Parent.ShutRoom)
local VoltShop = require(script.Parent.Parent.Assets.VoltShop)

local LootRoomDressing = {}

local UP = Vector3.yAxis

--[[ By the word in PuzzleConfig: what the room is called in the Output, and what there is to put into it.
     `together`: money that lies far from the weapon is laid beside it. ]]
local STYLES = {
	Volt = { name = "VOLT", shop = VoltShop, together = true },
}

-- What may be spent of a frame, in seconds.
local SHARE = 0.002

local MOST_PARTS = 160
-- For a whole floor of a building, which is a room of more than BIG studs of floor.
local BIG, MOST_PARTS_BIG = 2600, 260
-- Lamps that light the room. The coil's is one more.
local MOST_LAMPS = 3

-- ── what is kept free, in studs ─────────────────────────────────────────────

local CLEAR = 4.6
local WAY = 2.6
local DOORWAY = 5.8
-- No part of the room is further than this from a way that is kept free.
local REST = 13
-- Between two things that stand on the floor: side by side, or far enough for somebody to walk between them.
local BESIDE = 0.12
local SLOT, WALKED = 0.35, 2.2
-- How far a thing stands off the wall: not at all for the eye, and its back does not flicker in the wall's face.
local OFF_WALL = 0.02
-- From these eyes in the gateway the weapon has to be seen as it was before.
local EYES = { 4.4, 5 }
local LOOK_ROUND = 6

-- How uneven the floor under a thing can be.
local LEVEL = 0.12
-- Over the high shelves. What hangs higher has nothing before it.
local OVER_SHELVES = 7.6
local EYE_HIGH = 5.4

-- How far the light of a lamp may fall out of the gate.
local SPILL = 6
-- Money further than this from the weapon is laid beside it: so near, and with so much room to walk past it.
local APART, NEAREST, FURTHEST, LANE = 14, 1.6, 9, 5.4

-- ── what goes in, the most important first ──────────────────────────────────

--[[ `flat` hangs on a wall. `near` is what it wants to be close to, `far` what it keeps away from, and the
     numbers are how much each of them counts. `low` may stand under a window. ]]
local WISHES = {
	{ kind = "ShopSign", flat = true, sign = true },
	{ kind = "Coil", near = "weapon", corner = 4, seen = 10 },
	{ kind = "Shelf", seen = 5, long = 3, front = 2 },
	{ kind = "Cabinet", seen = 6, back = 3 },
	{ kind = "Shelf", seen = 3, long = 3, apart = 0.35 },
	{ kind = "Bench", seen = 4, long = 2, apart = 0.2 },
	{ kind = "Crates", seen = 2, corner = 3, apart = 0.3 },
	{ kind = "Shelf", seen = 2, long = 3, apart = 0.35 },
	{ kind = "Drum", seen = 2, corner = 3, apart = 0.3 },
	{ kind = "Shelf", seen = 1, long = 3, apart = 0.35 },
} :: { any }

--[[ What a whole floor gets after that. `mouth` is how much it counts to be near the other doorways: where people
     walk in, and not in the last corner of a side room. ]]
local MORE = {
	{ kind = "Shelf", near = "weapon", seen = 8 },
	{ kind = "Counter", low = true, long = 2, mouth = 0.5 },
	{ kind = "Crates", low = true, seen = 6, apart = 0.3 },
	{ kind = "Shelf", long = 2, mouth = 0.4, apart = 0.3 },
	{ kind = "Drum", low = true, seen = 6, apart = 0.4 },
	{ kind = "Crates", low = true, seen = 6, apart = 0.4 },
	{ kind = "Shelf", long = 2, mouth = 0.4, apart = 0.3 },
	{ kind = "Crates", low = true, mouth = 0.3, apart = 0.5 },
	{ kind = "Drum", low = true, corner = 3, apart = 0.7 },
	{ kind = "Shelf", long = 3, apart = 0.7 },
	{ kind = "Crates", low = true, apart = 0.7 },
} :: { any }

-- ── the spark, in seconds ───────────────────────────────────────────────────

local SPARK_LEAST, SPARK_MOST = 0.18, 0.5
local SPARK_CALM = 1.6
local CRACKLE_LEAST, CRACKLE_MOST = 5, 11

-- When what comes on, counted from the gate. And how long a lamp is lit and dim before it stays.
local SIGNALS_AT = 0.15
local LAMPS_AT, LAMPS_STEP = 0.45, 0.4
local COIL_AT = 1.7
local FLICKERS = {
	-- The first one twice. The others once, or three lamps together would be a strobe.
	{ 0.07, 0.09, 0.05, 0.1 },
	{ 0.06, 0.11 },
}
local DIM = 0.35

type State = {
	root: Instance,
	style: any,
	mapId: string,
	model: Model?,
	thread: thread?,
	done: boolean,
	opened: boolean,
	spent: number,
	lamps: { any },
	signals: { any },
	coil: any?,
	trove: any,
}

local state: State? = nil
local due = math.huge

local function pause()
	if os.clock() >= due then
		coroutine.yield()
	end
end

-- ── small things ────────────────────────────────────────────────────────────

type Box = { low: Vector3, high: Vector3 }

local function overlaps(a: Box, b: Box, beside: number): boolean
	return a.low.X < b.high.X + beside
		and b.low.X < a.high.X + beside
		and a.low.Z < b.high.Z + beside
		and b.low.Z < a.high.Z + beside
		and a.low.Y < b.high.Y
		and b.low.Y < a.high.Y
end

-- How far two boxes are from each other, seen from above.
local function between(a: Box, b: Box): number
	local x = math.max(a.low.X - b.high.X, b.low.X - a.high.X, 0)
	local z = math.max(a.low.Z - b.high.Z, b.low.Z - a.high.Z, 0)
	return math.sqrt(x * x + z * z)
end

local function awayFrom(box: Box, x: number, z: number): number
	local dx = math.max(box.low.X - x, x - box.high.X, 0)
	local dz = math.max(box.low.Z - z, z - box.high.Z, 0)
	return math.sqrt(dx * dx + dz * dz)
end

-- Whether the line from `a` to `b` goes through the box.
local function crosses(box: Box, a: Vector3, b: Vector3): boolean
	local way = b - a
	local first, last = 0, 1
	for _, axis in
		{
			{ a.X, way.X, box.low.X, box.high.X },
			{ a.Y, way.Y, box.low.Y, box.high.Y },
			{ a.Z, way.Z, box.low.Z, box.high.Z },
		}
	do
		local from, along = axis[1], axis[2]
		local low, high = axis[3] - 0.15, axis[4] + 0.15
		if math.abs(along) < 1e-6 then
			if from < low or from > high then
				return false
			end
		else
			local one, two = (low - from) / along, (high - from) / along
			first, last = math.max(first, math.min(one, two)), math.min(last, math.max(one, two))
			if first > last then
				return false
			end
		end
	end
	return true
end

local function flatDistance(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

-- ── the way in ──────────────────────────────────────────────────────────────

--[[ The way from the gate to every cell, down the middle wherever there is one: a step beside a wall costs
     more than one further in. Answers for every cell what it cost and where one came from. ]]
local function ways(room: any): ({ [any]: number }, { [any]: any }, any?)
	local door = room.door
	local first, best = nil, math.huge
	for _, cell in room.list do
		local at = Vector3.new(cell.ix, 0, cell.iz)
		local off = (at - door.at):Dot(door.inward)
		local far = flatDistance(at, door.at) - math.min(cell.room, 3) * 0.3
		if off > 0 and far < best then
			first, best = cell, far
		end
	end
	local cost: { [any]: number }, came: { [any]: any } = {}, {}
	if not first then
		return cost, came, nil
	end
	-- A heap, for a hall has some thousand cells.
	local heap: { any } = { { 0, first } }
	cost[first] = 0
	while #heap > 0 do
		local top = heap[1]
		local last = table.remove(heap) :: any
		if #heap > 0 then
			local index = 1
			while true do
				local child = index * 2
				if child > #heap then
					break
				end
				if child < #heap and heap[child + 1][1] < heap[child][1] then
					child += 1
				end
				if heap[child][1] >= last[1] then
					break
				end
				heap[index] = heap[child]
				index = child
			end
			heap[index] = last
		end
		local cell = top[2]
		if top[1] > cost[cell] then
			continue
		end
		pause()
		for x = -1, 1 do
			for z = -1, 1 do
				local next_ = room.cells[RoomMeasure.key(cell.ix + x, cell.iz + z)]
				if
					not next_
					or next_ == cell
					or (
						x ~= 0
						and z ~= 0
						and not (
							room.cells[RoomMeasure.key(cell.ix + x, cell.iz)]
							and room.cells[RoomMeasure.key(cell.ix, cell.iz + z)]
						)
					)
				then
					continue
				end
				local all = top[1]
					+ (if x ~= 0 and z ~= 0 then 1.42 else 1) * (1 + 3 / (next_.room * next_.room))
				if all < (cost[next_] or math.huge) - 1e-6 then
					cost[next_], came[next_] = all, cell
					local index = #heap + 1
					heap[index] = { all, next_ }
					while index > 1 and heap[index // 2][1] > heap[index][1] do
						heap[index], heap[index // 2] = heap[index // 2], heap[index]
						index //= 2
					end
				end
			end
		end
	end
	return cost, came, first
end

local function cellNear(room: any, at: Vector3, cost: { [any]: number }): any?
	local best, least = nil, math.huge
	for _, cell in room.list do
		local far = flatDistance(Vector3.new(cell.ix, 0, cell.iz), at)
		if cost[cell] and far < least then
			best, least = cell, far
		end
	end
	return best
end

-- ── the plan ────────────────────────────────────────────────────────────────

--[[ Everything the plan is made with: the room, what is kept free, what stands already, and what it cost. ]]
local function planFor(room: any, ask: any): any
	local plan: any = {
		room = room,
		shop = ask.style.shop,
		loot = {},
		path = {},
		lines = {},
		placed = {},
		things = {},
		count = 0,
		dice = Random.new(79),
		wide = 0,
		most = if #room.list > BIG then MOST_PARTS_BIG else MOST_PARTS,
		mouths = {},
		-- Round the money: where it is laid by the weapon people walk past the two in a bend.
		clear = if ask.openings then LANE else CLEAR,
	}
	for name, thing in { weapon = ask.weapon, money = ask.money } do
		local box = RoomMeasure.boxIn(room.frame, thing)
		if box then
			plan.loot[name] = box
		end
	end

	local cost, came, first = ways(room)
	plan.cost = cost
	local held: { [any]: boolean } = {}
	for _, box in plan.loot do
		local cell = cellNear(room, (box.low + box.high) / 2, cost)
		while cell and not held[cell] do
			held[cell] = true
			table.insert(plan.path, Vector3.new(cell.ix, 0, cell.iz))
			cell = came[cell]
		end
	end
	if first then
		table.insert(plan.path, Vector3.new(first.ix, 0, first.iz))
	end
	--[[ From every other doorway to that way, and to the foot of a ramp: people come through there, and go up. ]]
	local function goes(at: Vector3)
		local cell = cellNear(room, at, cost)
		while cell and not held[cell] do
			held[cell] = true
			table.insert(plan.path, Vector3.new(cell.ix, 0, cell.iz))
			cell = came[cell]
		end
	end
	for _, opening in ask.openings or {} do
		local own = room.frame:ToObjectSpace(opening.frame)
		if math.abs(own.Y) < 2 then
			local inward = Vector3.new(-own.ZVector.X, 0, -own.ZVector.Z).Unit
			local at = Vector3.new(own.X, 0, own.Z)
			table.insert(plan.mouths, { at = at, inward = inward, wide = opening.wide })
			goes(at + inward * 1.5)
		end
	end
	if ask.openings then
		for _, cell in room.list do
			for _, way in RoomMeasure.Ways do
				if
					not room.cells[RoomMeasure.key(cell.ix + way.X, cell.iz + way.Z)]
					and RoomMeasure.isRamp(room, cell.ix + way.X, cell.iz + way.Z, cell.floor)
				then
					goes(Vector3.new(cell.ix, 0, cell.iz))
				end
			end
		end
	end
	--[[ And into every other part of the room, or two shelves could shut the passage to the one behind it. Not into
	     its corners: those are what the furniture is for. ]]
	for _ = 1, if #room.list > BIG then 16 else 4 do
		local far, most = nil, REST
		for _, cell in room.list do
			if cost[cell] then
				local least = math.huge
				for _, at in plan.path do
					least = math.min(least, flatDistance(at, Vector3.new(cell.ix, 0, cell.iz)))
				end
				if least > most then
					far, most = cell, least
				end
			end
			pause()
		end
		if not far then
			break
		end
		local ends = Vector3.new(far.ix, 0, far.iz)
		local cell = far
		while cell and not held[cell] do
			local at = Vector3.new(cell.ix, 0, cell.iz)
			if flatDistance(at, ends) >= REST * 0.6 then
				held[cell] = true
				table.insert(plan.path, at)
			end
			cell = came[cell]
		end
	end

	local door = room.door
	local side = Vector3.new(door.inward.Z, 0, -door.inward.X)
	local step = door.at + door.inward * 0.6
	plan.eye = step + UP * EYE_HIGH
	--[[ Where one looks round from. In a building that is every few steps of the way to the weapon as well. ]]
	plan.eyes = { plan.eye }
	if #room.list > BIG and plan.loot.weapon then
		local box = plan.loot.weapon
		local cell, steps = cellNear(room, (box.low + box.high) / 2, cost), 0
		while cell do
			if steps % LOOK_ROUND == LOOK_ROUND - 1 then
				table.insert(plan.eyes, Vector3.new(cell.ix, EYE_HIGH, cell.iz))
			end
			steps += 1
			cell = came[cell]
		end
	end
	local weapon: Box? = plan.loot.weapon
	if weapon then
		local middle = (weapon.low + weapon.high) / 2
		local half = (weapon.high - weapon.low) / 2
		for _, high in EYES do
			for _, aside in { -0.42, -0.2, 0, 0.2, 0.42 } do
				local eye = step + side * door.wide * aside + UP * high
				for _, off in { -0.8, 0, 0.8 } do
					local at = middle
						+ (
							if half.X > half.Z
								then Vector3.new(half.X * off, half.Y, 0)
								else Vector3.new(0, half.Y, half.Z * off)
						)
					if RoomMeasure.sees(room, eye, at) then
						table.insert(plan.lines, { eye, at })
					end
				end
			end
		end
	end
	return plan
end

--[[ Whether it is behind the gate or another doorway: a strip as wide as that is, and where one stands askew
     all round it. ]]
local function shutsIn(door: any, box: Box, flat: boolean?): boolean
	local middle = (box.low + box.high) / 2
	local half = (box.high - box.low) / 2
	local side = Vector3.new(door.inward.Z, 0, -door.inward.X)
	local off = middle - door.at
	local deep = off:Dot(door.inward) - half:Dot(door.inward:Abs())
	local beside = math.abs(off:Dot(side)) - half:Dot(side:Abs())
	-- (What hangs may hang beside it, and on the leaf of an open door. Not in the doorway itself.)
	return deep < (if flat then 1.2 else DOORWAY) and beside < door.wide / 2 + (if flat then 1 else 0.3)
end

--[[ Whether something that takes up `box` may be there. `flat` is what hangs on a wall: it may hang beside the
     weapon and over the way, for it is in nobody's. ]]
local function mayStand(plan: any, box: Box, flat: boolean?, solid: any?): boolean
	local room = plan.room
	for _, other in plan.placed do
		if overlaps(box, other.box, if flat or other.flat then 0.25 else BESIDE) then
			return false
		end
		if solid and other.size and other.size.solid then
			local off = between(box, other.box)
			-- (Corner to corner they would shut off the corner of the room behind them.)
			local x = math.min(box.high.X, other.box.high.X) - math.max(box.low.X, other.box.low.X)
			local z = math.min(box.high.Z, other.box.high.Z) - math.max(box.low.Z, other.box.low.Z)
			if off < WALKED and (off > SLOT or math.max(x, z) < 1) then
				return false
			end
		end
	end
	if not flat then
		for name, thing in plan.loot do
			local clear = if name == "money" then plan.clear else CLEAR
			-- (What stands at the same wall as the money is beside it and not over the way.)
			if name == "money" and plan.laid then
				local way: Vector3, at: number = plan.laid.way, plan.laid.at
				local face = math.max(box.low:Dot(way), box.high:Dot(way))
				clear = if math.abs(face - at) < 0.2 then 0.6 else clear
			end
			if between(box, thing) < clear then
				return false
			end
		end
		for _, at in plan.path do
			if awayFrom(box, at.X, at.Z) < WAY then
				return false
			end
		end
		if shutsIn(room.door, box) then
			return false
		end
		for _, mouth in plan.mouths do
			if shutsIn(mouth, box) then
				return false
			end
		end
	end
	if flat then
		for _, mouth in plan.mouths do
			if shutsIn(mouth, box, true) then
				return false
			end
		end
	end
	for _, line in plan.lines do
		if crosses(box, line[1], line[2]) then
			return false
		end
	end
	return true
end

-- Level floor of the room under all of it. Answers how high it is.
local function floorUnder(plan: any, box: Box): number?
	local room = plan.room
	local least, most = math.huge, -math.huge
	for x = math.ceil(box.low.X), math.floor(box.high.X) do
		for z = math.ceil(box.low.Z), math.floor(box.high.Z) do
			local cell = room.cells[RoomMeasure.key(x, z)]
			-- (The last half stud before a wall has no cell of its own.)
			if cell then
				least, most = math.min(least, cell.floor), math.max(most, cell.floor)
			end
		end
	end
	if least == math.huge then
		return nil
	end
	for _, x in { box.low.X + 0.15, box.high.X - 0.15 } do
		for _, z in { box.low.Z + 0.15, box.high.Z - 0.15 } do
			local floor = RoomMeasure.floorAt(room, x, z, least)
			if not floor then
				return nil
			end
			least, most = math.min(least, floor), math.max(most, floor)
		end
	end
	return if most - least <= LEVEL then least else nil
end

-- What `wide` studs at `along` of a wall take up, `deep` out of it and from `low` to `high`.
local function boxAt(wall: any, along: number, wide: number, deep: number, low: number, high: number): Box
	local way = RoomMeasure.Ways[wall.way]
	local side = Vector3.new(math.abs(way.Z), 0, math.abs(way.X))
	local a = way * (wall.at - OFF_WALL) + side * (along - wide / 2) + UP * low
	local b = way * (wall.at - OFF_WALL - deep) + side * (along + wide / 2) + UP * high
	return { low = a:Min(b), high = a:Max(b) }
end

-- The frame of a thing on that wall, in the room's: +Z out of the wall.
local function frameAt(wall: any, along: number, high: number): CFrame
	local way = RoomMeasure.Ways[wall.way]
	local side = Vector3.new(math.abs(way.Z), 0, math.abs(way.X))
	local out = -way
	return CFrame.fromMatrix(way * (wall.at - OFF_WALL) + side * along + UP * high, UP:Cross(out), UP, out)
end

--[[ Puts one of `kind` there, unless there are too many parts already. ]]
local function put(
	plan: any,
	kind: string,
	size: any,
	frame: CFrame,
	box: Box,
	flat: boolean?,
	turn: number?
): boolean
	local thing = plan.shop.build(kind, size, plan.room.frame * frame, plan.dice, turn)
	if plan.count + thing.count > plan.most then
		thing.model:Destroy()
		return false
	end
	plan.count += thing.count
	table.insert(plan.things, thing)
	table.insert(
		plan.placed,
		{ kind = kind, box = box, flat = flat, frame = frame, size = size, thing = thing }
	)
	return true
end

--[[ How good a place is: seen from the gate, on a long wall, in a corner, near this and away from that. ]]
local function worth(plan: any, wish: any, wall: any, along: number, box: Box): number
	local room = plan.room
	local door = room.door
	local way = RoomMeasure.Ways[wall.way]
	local middle = (box.low + box.high) / 2
	local score = 0

	local known = plan.seen[wall]
	local at = math.round(along)
	if known[at] == nil then
		local side = Vector3.new(math.abs(way.Z), 0, math.abs(way.X))
		known[at] = false
		for _, eye in plan.eyes do
			known[at] = known[at]
				or RoomMeasure.sees(room, eye, way * (wall.at - 1.2) + side * along + UP * EYE_HIGH)
		end
	end
	score += if known[at] then (wish.seen or 0) else 0
	local facing = way:Dot(door.inward)
	-- (On the gate's own wall it is behind whoever comes in.)
	score -= if facing < -0.5 then 2.5 else 0
	score += (wish.back or 0) * math.max(facing, 0)
	score += (wish.long or 0) * math.min((wall.to - wall.from) / 20, 1)
	if wish.corner then
		score += wish.corner * (1 - math.min(math.min(along - wall.from, wall.to - along) / 6, 1))
	end
	local away = (middle - door.at):Dot(door.inward)
	score -= (wish.front or 0) * math.clamp(away / 20, 0, 1)
	if wish.near then
		local target: Box? = plan.loot[wish.near]
		for _, other in plan.placed do
			target = if other.kind == wish.near then other.box else target
		end
		if target then
			score -= between(box, target) * 0.6
		end
	end
	if wish.apart then
		local least = 16
		for _, other in plan.placed do
			if (other.flat == true) == (wish.flat == true) then
				least = math.min(least, between(box, other.box) + (if other.kind == wish.kind then 0 else 3))
			end
		end
		score += wish.apart * math.min(least, 16)
	end
	if wish.mouth then
		-- Near a doorway one sees it from. What stands behind the next wall is not near.
		local nearest = plan.nearest[wall]
		if nearest[at] == nil then
			nearest[at] = 40
			local side = Vector3.new(math.abs(way.Z), 0, math.abs(way.X))
			local spot = way * (wall.at - 1.2) + side * along + UP * EYE_HIGH
			for _, mouth in plan.mouths do
				local from = mouth.at + mouth.inward * 1.5 + UP * EYE_HIGH
				if (spot - from).Magnitude < nearest[at] and RoomMeasure.sees(room, from, spot) then
					nearest[at] = (spot - from).Magnitude
				end
			end
		end
		score -= wish.mouth * nearest[at]
	end
	if wish.sign then
		-- Straight ahead of whoever comes in, and high up.
		local side = Vector3.new(door.inward.Z, 0, -door.inward.X)
		score += facing * 14 + (if known[at] then 14 else 0)
		score -= math.abs((middle - door.at):Dot(side)) * 0.7
	end
	-- Not wherever by chance: of two places as good as each other the one nearer to the gate.
	return score - away * 0.01
end

-- How high up a wall the middle of a thing that hangs there goes: over the shelves where there is room for it.
local function hangsAt(size: any, wall: any): number
	local half = size.high / 2
	local over = OVER_SHELVES + 0.2 + half
	if over + half + 1 <= wall.high then
		return math.min(over + 0.6, wall.high - 1 - half)
	end
	return math.min(EYE_HIGH + 0.6, wall.high - 0.4 - half)
end

--[[ Finds the best place on all the walls for a thing in any of its sizes, and puts it there. The bigger one, unless
     a smaller one has a place that is a good deal better: at the front of a passage, and not in the dark behind it. ]]
local function hang(plan: any, wish: any, turn: number): boolean
	local room = plan.room
	local best, most: any = nil, -math.huge
	for step, size in plan.shop.Catalog[wish.kind].sizes do
		for _, wall in if wish.low then plan.standing else room.walls do
			local high = if wish.flat then hangsAt(size, wall) else 0
			local low = if wish.flat then high - size.high / 2 else 0
			if wall.to - wall.from < size.wide + 0.1 or (wish.flat and low < 3) then
				continue
			end
			if low + size.high > wall.high - 0.1 then
				continue
			end
			local from, to = wall.from + size.wide / 2 + 0.05, wall.to - size.wide / 2 - 0.05
			local stops = { from, to, (from + to) / 2 }
			for along = from + 0.5, to, 0.5 do
				table.insert(stops, along)
			end
			-- And right beside whatever stands there already, on this wall or round the corner.
			local across = RoomMeasure.Ways[wall.way]
			for _, other in if size.solid then plan.placed else {} do
				if other.size and other.size.solid then
					local a = if across.X ~= 0 then other.box.low.Z else other.box.low.X
					local b = if across.X ~= 0 then other.box.high.Z else other.box.high.X
					for _, along in { a - size.wide / 2 - 0.16, b + size.wide / 2 + 0.16 } do
						if along >= from and along <= to then
							table.insert(stops, along)
						end
					end
				end
			end
			for _, along in stops do
				local box = boxAt(wall, along, size.wide, size.deep, low, low + size.high)
				pause()
				if not mayStand(plan, box, wish.flat, size.solid) then
					continue
				end
				local score = worth(plan, wish, wall, along, box) - (step - 1) * 1.5
				if score <= most + 1e-3 then
					continue
				end
				-- The dear questions last: the floor, and whether the map has something there itself.
				local floor = if wish.flat then 0 else floorUnder(plan, box)
				if not floor then
					continue
				end
				local inset = Vector3.new(0.05, 0, 0.05)
				local lift = UP * (floor + (if wish.flat then 0.05 else 0.2))
				if not RoomMeasure.isClear(room, box.low + inset + lift, box.high - inset + UP * floor) then
					continue
				end
				best = { wall = wall, along = along, high = high, box = box, floor = floor, size = size }
				most = score
			end
		end
	end
	if not best then
		return false
	end
	local size = table.clone(best.size)
	if size.solid == "ceiling" then
		local middle = (best.box.low + best.box.high) / 2
		local over = RoomMeasure.ceilingAt(room, middle.X, middle.Z, best.floor + size.high)
		over = if over then over - best.floor else nil
		size.solid = if over and over < 20 then over - 0.1 else math.max(size.high, best.wall.high)
	end
	local lift = UP * best.floor
	local box = { low = best.box.low + lift, high = best.box.high + lift }
	local up = if wish.flat then best.high else best.floor
	return put(plan, wish.kind, size, frameAt(best.wall, best.along, up), box, wish.flat, turn)
end

-- ── the lamps ───────────────────────────────────────────────────────────────

--[[ Where the lamps go: the floor shared out among them, each over the middle of its share. From the gate to
     the back, by the way one walks. ]]
local function lampSpots(plan: any): { any }
	local room = plan.room
	local list = room.list
	local count = math.clamp(math.round(#list / 100), 1, MOST_LAMPS)
	local far, best = list[1], -1
	for _, cell in list do
		if (plan.cost[cell] or 0) > best then
			far, best = cell, plan.cost[cell] or 0
		end
	end
	local spots = { Vector3.new(far.ix, 0, far.iz) }
	while #spots < count do
		local next_, most = list[1], -1
		for _, cell in list do
			local at = Vector3.new(cell.ix, 0, cell.iz)
			local least = math.huge
			for _, spot in spots do
				least = math.min(least, flatDistance(at, spot))
			end
			if least > most then
				next_, most = cell, least
			end
		end
		table.insert(spots, Vector3.new(next_.ix, 0, next_.iz))
	end
	for _ = 1, 12 do
		local sums, much = {}, {}
		for _, cell in list do
			local at = Vector3.new(cell.ix, 0, cell.iz)
			local mine, least = 1, math.huge
			for index, spot in spots do
				local away = flatDistance(at, spot)
				if away < least then
					mine, least = index, away
				end
			end
			sums[mine] = (sums[mine] or Vector3.zero) + at
			much[mine] = (much[mine] or 0) + 1
		end
		for index in spots do
			if much[index] then
				spots[index] = sums[index] / much[index]
			end
		end
		pause()
	end
	local cells = {}
	for _, spot in spots do
		local cell = cellNear(room, spot, plan.cost)
		if cell then
			table.insert(cells, { cell = cell, at = spot })
		end
	end
	table.sort(cells, function(a, b)
		return plan.cost[a.cell] < plan.cost[b.cell]
	end)
	return cells
end

-- One from the ceiling over `cell`, or a little beside it. `along` is which way its tubes lie.
local function fromCeiling(plan: any, spot: any, kind: string, along: Vector3): any?
	local room = plan.room
	local size = table.clone(plan.shop.Catalog[kind].sizes[1])
	for _, off in { 0, 1, -1, 2, -2, 3, -3 } do
		for _, way in { along, Vector3.new(along.Z, 0, along.X) } do
			local cell = room.cells[RoomMeasure.key(
				math.round(spot.at.X + way.X * off),
				math.round(spot.at.Z + way.Z * off)
			)]
			if not cell or not cell.ceiling then
				continue
			end
			-- In the middle where it can be, and not on the grid.
			local x = if off == 0 and math.abs(cell.ix - spot.at.X) <= 0.5 then spot.at.X else cell.ix
			local z = if off == 0 and math.abs(cell.iz - spot.at.Z) <= 0.5 then spot.at.Z else cell.iz
			local ceiling = RoomMeasure.ceilingAt(room, x, z, cell.floor + 3)
			if not ceiling then
				continue
			end
			local over = ceiling - cell.floor
			-- Never lower than one can jump at, and never so high that it lights nothing.
			size.drop = math.clamp(over - 10.6, if over > 9.5 then 0.6 else 0.01, 8)
			local half = along * size.wide / 2 + Vector3.new(along.Z, 0, along.X) * size.deep / 2
			local middle = Vector3.new(x, 0, z)
			local box = {
				low = middle - half + UP * (ceiling - size.drop - size.high),
				high = middle + half + UP * ceiling,
			}
			local inset = Vector3.new(0, 0.06, 0)
			if mayStand(plan, box, true) and RoomMeasure.isClear(room, box.low, box.high - inset) then
				local right = Vector3.new(along.X, 0, along.Z)
				local frame = CFrame.fromMatrix(middle + UP * ceiling, right, UP, right:Cross(UP))
				if put(plan, kind, size, frame, box, true) then
					return { at = middle, ceiling = ceiling, cell = cell }
				end
				return nil
			end
		end
	end
	return nil
end

-- And where there is no ceiling, from the wall that is nearest.
local function fromWall(plan: any, spot: any): any?
	local room = plan.room
	local size = plan.shop.Catalog.WallLamp.sizes[1]
	local best, least = nil, math.huge
	for _, wall in room.walls do
		local high = math.min(8.6, wall.high - 0.8)
		if high < 5 then
			continue
		end
		for along = wall.from + 0.6, wall.to - 0.6, 0.5 do
			local box = boxAt(wall, along, size.wide, size.deep, high - 0.45, high + 0.45)
			local far = awayFrom(box, spot.at.X, spot.at.Z)
			if far < least and mayStand(plan, box, true) then
				best, least = { wall = wall, along = along, high = high, box = box }, far
			end
		end
	end
	if best and put(plan, "WallLamp", size, frameAt(best.wall, best.along, best.high), best.box, true) then
		return { at = (best.box.low + best.box.high) / 2, cell = spot.cell }
	end
	return nil
end

local function lamps(plan: any)
	local room = plan.room
	local spread = room.high - room.low
	local along = if spread.X > spread.Z then Vector3.xAxis else Vector3.zAxis
	local hung = {}
	for _, spot in lampSpots(plan) do
		local lamp = (if spot.cell.ceiling then fromCeiling(plan, spot, "Tube", along) else nil)
			or fromWall(plan, spot)
		if lamp then
			table.insert(hung, lamp)
		end
	end
	plan.hung = hung
	plan.along = along
end

-- ── the whole ───────────────────────────────────────────────────────────────

--[[ How bright the lamps are, for the room they have to light. A lamp in Roblox shines nearly as bright at the
     end of its Range as at its start: so each reaches as far as its share of the room does and a little on,
     and is dimmer the more of them there are for one place. ]]
local function tuneLamps(plan: any, found: { any })
	local room = plan.room
	for index, lamp in found do
		local far = 0
		for _, cell in room.list do
			local here = Vector3.new(cell.ix, 0, cell.iz)
			local mine, least = index, math.huge
			for other, one in plan.hung do
				local away = flatDistance(here, one.at)
				if away < least then
					mine, least = other, away
				end
			end
			if mine == index then
				far = math.max(far, least)
			end
		end
		local light: PointLight = lamp.light
		--[[ On the street before the gate one would see where it ends, as a ring on the ground. So it goes no more
		     than SPILL studs out there, as long as it still lights all that is its own. ]]
		local own = math.sqrt(far * far + 80)
		local out = flatDistance(plan.hung[index].at, room.door.at) + SPILL
		light.Range = math.clamp(math.min(own * 1.4, math.max(own * 1.25, math.sqrt(out * out + 80))), 13, 34)
		light.Brightness = 0.38
	end
end

local function listed(plan: any): string
	local names = plan.shop.Names
	local counted: { [string]: number }, order = {}, {}
	for _, one in plan.placed do
		if names[one.kind] then
			if not counted[one.kind] then
				table.insert(order, one.kind)
			end
			counted[one.kind] = (counted[one.kind] or 0) + 1
		end
	end
	local out = {}
	for _, kind in order do
		local count = counted[kind]
		table.insert(out, string.format("%d %s", count, names[kind][if count == 1 then 1 else 2]))
	end
	table.insert(out, string.format("%d lamp%s", #plan.hung, if #plan.hung == 1 then "" else "s"))
	return table.concat(out, ", ")
end

--[[ Lays the money beside the weapon, when the map has it somewhere else in the building: at a wall, along it, so that
     one sees both from the gate and walks past them with LANE studs to spare. In the copy that is played, and
     once: after that it is near. Answers how far it went, or nil when it stays. ]]
local function together(room: any, ask: any): (number?, any?)
	local weapon, money = RoomMeasure.boxIn(room.frame, ask.weapon), RoomMeasure.boxIn(room.frame, ask.money)
	if not weapon or not money or not ask.money:IsA("PVInstance") or between(weapon, money) <= APART then
		return nil
	end
	local size = money.high - money.low
	local long, deep = math.max(size.X, size.Z), math.min(size.X, size.Z)
	local door = room.door
	local side = Vector3.new(door.inward.Z, 0, -door.inward.X)
	local eye = door.at + door.inward * 0.6 + UP * EYE_HIGH
	local sight = (weapon.low + weapon.high) / 2
	local best: any, most = nil, -math.huge
	for _, wall in room.walls do
		local way = RoomMeasure.Ways[wall.way]
		for along = wall.from + long / 2 + 0.3, wall.to - long / 2 - 0.3, 0.5 do
			local box = boxAt(wall, along, long, deep, 0, size.Y)
			local off = between(box, weapon)
			pause()
			if off < NEAREST or off > FURTHEST or shutsIn(door, box) then
				continue
			end
			local middle = (box.low + box.high) / 2
			-- Room to walk past it, and past the weapon when that lies over the way.
			local lane = math.huge
			for _, aside in { -0.5, 0, 0.5 } do
				local from = middle + Vector3.new(math.abs(way.Z), 0, math.abs(way.X)) * long * aside
				from = Vector3.new(from.X, 1.4, from.Z) - way * (deep / 2)
				if not RoomMeasure.sees(room, from, from - way * LANE) then
					lane = 0
				end
			end
			local over = if way.X ~= 0
				then box.low.Z < weapon.high.Z and weapon.low.Z < box.high.Z
				else box.low.X < weapon.high.X and weapon.low.X < box.high.X
			if lane < LANE or (over and off < LANE) then
				continue
			end
			local hidden = false
			for _, aside in { -0.42, 0, 0.42 } do
				hidden = hidden or crosses(box, eye + side * door.wide * aside, sight)
			end
			local score = -off * 0.4
				+ (if RoomMeasure.sees(room, eye, Vector3.new(middle.X, EYE_HIGH, middle.Z)) then 6 else 0)
				- (if hidden then 8 else 0)
				-- Of two places the one in front: first the money, then the weapon, and then what guards it.
				- (middle - door.at):Dot(door.inward) * 0.1
			if score <= most + 1e-3 then
				continue
			end
			local floor = floorUnder({ room = room }, box)
			local inset = Vector3.new(0.05, 0, 0.05)
			if
				floor
				and RoomMeasure.isClear(
					room,
					box.low + inset + UP * (floor + 0.2),
					box.high - inset + UP * floor
				)
			then
				best, most =
					{
						middle = middle,
						floor = floor,
						turned = (way.X ~= 0) ~= (size.Z > size.X),
						laid = { way = way, at = wall.at },
					}, score
			end
		end
	end
	if not best then
		return nil
	end
	local was = (money.low + money.high) / 2
	local from = room.frame * CFrame.new(was.X, money.low.Y, was.Z)
	local to = room.frame
		* CFrame.new(best.middle.X, best.floor, best.middle.Z)
		* CFrame.Angles(0, if best.turned then math.pi / 2 else 0, 0)
	ask.money:PivotTo(to * from:ToObjectSpace(ask.money:GetPivot()))
	return flatDistance(was, best.middle), best.laid
end

--[[ Measures, plans and builds. Runs in its own thread, see `prepare`. ]]
local function furnish(mine: State, ask: any)
	local began = os.clock()
	local things = {}
	for _, thing in { ask.weapon, ask.money } do
		if thing then
			table.insert(things, thing)
		end
	end
	local room, why = RoomMeasure.measure({
		root = ask.root,
		room = ask.room,
		gate = ask.gate,
		things = things,
		pause = pause,
	})
	if not room then
		print(
			string.format(
				"[LootRoom] %s: the loot room stays as it is, for %s",
				mine.mapId,
				why or "nobody can tell what it is like"
			)
		)
		return
	end

	-- The other doorways, for whoever shuts them has looked for them already.
	local openings = nil
	while ask.shut and not openings do
		openings = ShutRoom.openings(due == math.huge)
		if not openings then
			coroutine.yield()
		end
	end
	ask.openings = openings
	local moved, laid = nil, nil
	if ask.style.together then
		moved, laid = together(room, ask)
	end
	if moved then
		print(
			string.format(
				"[LootRoom] %s: the money lay %.0f studs away, so in this copy it lies beside the weapon",
				mine.mapId,
				moved
			)
		)
	end

	local plan = planFor(room, ask)
	plan.laid = laid
	plan.seen, plan.nearest = {}, {}
	-- What is `low` may stand under a window too.
	plan.standing = table.clone(room.walls)
	table.move(room.sills, 1, #room.sills, #plan.standing + 1, plan.standing)
	for _, wall in plan.standing do
		plan.seen[wall], plan.nearest[wall] = {}, {}
	end
	lamps(plan)
	local shelves = 0
	local wishes = table.clone(WISHES)
	if #room.list > BIG then
		table.move(MORE, 1, #MORE, #wishes + 1, wishes)
	end
	for _, wish in wishes do
		if wish.kind == "Shelf" then
			shelves += 1
		end
		hang(plan, wish, shelves)
	end
	local model = Instance.new("Model")
	model.Name = "Volt Stock Room"
	for _, thing in plan.things do
		thing.model.Parent = model
		table.move(thing.lamps, 1, #thing.lamps, #mine.lamps + 1, mine.lamps)
		table.move(thing.signals, 1, #thing.signals, #mine.signals + 1, mine.signals)
		mine.coil = thing.coil or mine.coil
	end
	tuneLamps(plan, mine.lamps)
	model.Parent = Workspace
	mine.model = model

	local door = room.door
	local size = room.high - room.low
	local deep = size:Dot(door.inward:Abs())
	local wide = size:Dot(Vector3.new(math.abs(door.inward.Z), 0, math.abs(door.inward.X)))
	print(
		string.format(
			"[LootRoom] %s: %s's room is %.0f studs wide, %.0f deep and %s (%d studs of floor, the gate %.0f wide). In it: "
				.. "%s. %d parts, %.0f ms",
			mine.mapId,
			ask.style.name,
			wide,
			deep,
			if room.ceiling then string.format("%.1f high", room.ceiling) else "without a ceiling",
			#room.list,
			door.wide,
			listed(plan),
			plan.count,
			(mine.spent + os.clock() - began) * 1000
		)
	)
end

local function go(mine: State, seconds: number)
	local thread = mine.thread
	if not thread or mine.done then
		return
	end
	local began = os.clock()
	due = began + seconds
	local ok, why = coroutine.resume(thread)
	due = math.huge
	mine.spent += os.clock() - began
	if not ok then
		-- A room without shelves is still a room with a weapon in it.
		warn("[LootRoom] the loot room could not be furnished: " .. tostring(why))
	end
	if coroutine.status(thread) == "dead" then
		mine.done = true
		mine.thread = nil
	end
end

--[[ Begins to furnish the room: `ask` is the map (`root`, `mapId`), PuzzleConfig's word (`dress`), and the room's
     model, the gate, the weapon and the money as PuzzleService found them, each of which may be missing. `shut` when
     ShutRoom keeps the room's other doorways shut: they are kept free then, and the money is laid by the weapon. ]]
function LootRoomDressing.prepare(ask: any)
	LootRoomDressing.clear()
	local style = STYLES[ask.dress]
	if not style then
		warn(
			string.format(
				"[LootRoom] %s: there is nothing called %q to furnish a room with",
				ask.mapId,
				tostring(ask.dress)
			)
		)
		return
	end
	local mine: State = {
		root = ask.root,
		style = style,
		mapId = ask.mapId,
		model = nil,
		thread = nil,
		done = false,
		opened = false,
		spent = 0,
		lamps = {},
		signals = {},
		coil = nil,
		trove = Trove.new(),
	}
	state = mine
	local all = table.clone(ask)
	all.style = style
	mine.thread = coroutine.create(function()
		furnish(mine, all)
	end)
	local step: RBXScriptConnection
	step = mine.trove:connect(RunService.Heartbeat, function()
		go(mine, SHARE)
		if mine.done then
			mine.trove:remove(step)
		end
	end)
	-- It stands beside the map. So when the map goes, somebody has to take it along.
	mine.trove:connect(ask.root.AncestryChanged, function()
		if state == mine and not ask.root:IsDescendantOf(Workspace) then
			LootRoomDressing.clear()
		end
	end)
end

-- ── the current ─────────────────────────────────────────────────────────────

-- Whether anybody here has asked for a calmer screen (Events/LightsWalk asks the same).
local function wantsCalm(): boolean
	local store = Registry.find("SettingsStore")
	local survivors = Registry.find("SurvivorService")
	if not store or typeof(store.choiceOf) ~= "function" or not survivors then
		return false
	end
	for _, player in survivors:getAliveSurvivors() do
		if store:choiceOf(player, "reduceMotion") == true then
			return true
		end
	end
	return false
end

local function play(definition: any, part: BasePart?, keep: any?)
	local audio = Registry.find("AudioService")
	if not audio or typeof(audio.playOn) ~= "function" or not part or not definition then
		return
	end
	local ok, sound = pcall(audio.playOn, audio, definition, part)
	if ok and keep and typeof(sound) == "Instance" then
		keep:add(sound)
	end
end

-- `much` is 0 for out and 1 for lit. In between its light is dim and its glass is not.
local function shine(lamp: any, much: number)
	for _, part in lamp.parts do
		part.Material = if much > 0 then Enum.Material.Neon else Enum.Material.SmoothPlastic
		part.Color = if much > 0 then lamp.on:Lerp(lamp.off, (1 - much) * 0.7) else lamp.off
	end
	local light: Light? = lamp.light
	if light then
		lamp.full = lamp.full or light.Brightness
		light.Brightness = lamp.full * much
		light.Enabled = much > 0
	end
end

local function sparkle(mine: State, calm: boolean)
	local coil = mine.coil
	local dice = Random.new()
	coil.light.Enabled = true
	local full = coil.light.Brightness
	local home = {}
	for index, point in coil.points do
		home[index] = point.Position
	end
	for _, beam in coil.beams do
		beam.Enabled = true
	end
	play(AudioConfig.LootRoom.CoilHum, coil.host, mine.trove)
	local crackle = os.clock() + dice:NextNumber(2, 4)
	mine.trove:add(task.spawn(function()
		while state == mine and coil.host.Parent do
			for index, point in coil.points do
				local reach = coil.reach * (if calm then 0.4 else 1)
				point.Position = home[index]
					+ Vector3.new(dice:NextNumber(-1, 1), dice:NextNumber(-1, 1), dice:NextNumber(-1, 1))
						* reach
			end
			-- Never out, and never much brighter: it is a light one stands beside.
			coil.light.Brightness = full * (if calm then 1 else dice:NextNumber(0.85, 1.1))
			if os.clock() >= crackle then
				crackle = os.clock() + dice:NextNumber(CRACKLE_LEAST, CRACKLE_MOST)
				play(AudioConfig.LootRoom.CoilSpark, coil.host)
			end
			task.wait(if calm then SPARK_CALM else dice:NextNumber(SPARK_LEAST, SPARK_MOST))
		end
	end))
end

--[[ The power is back. Called once, as the gate goes. ]]
function LootRoomDressing.open()
	local mine = state
	if not mine or mine.opened then
		return
	end
	mine.opened = true
	go(mine, math.huge)
	if not mine.model then
		return
	end
	local calm = wantsCalm()
	mine.trove:add(task.spawn(function()
		task.wait(SIGNALS_AT)
		play(AudioConfig.LootRoom.Breaker, mine.signals[1] and mine.signals[1].parts[1])
		for _, signal in mine.signals do
			shine(signal, 1)
		end
	end))
	for index, lamp in mine.lamps do
		mine.trove:add(task.spawn(function()
			task.wait(LAMPS_AT + (index - 1) * LAMPS_STEP)
			play(AudioConfig.LootRoom.TubeStrike, lamp.parts[1])
			if not calm then
				for step, seconds in FLICKERS[math.min(index, #FLICKERS)] do
					shine(lamp, if step % 2 == 1 then 1 else DIM)
					task.wait(seconds)
				end
			end
			shine(lamp, 1)
		end))
	end
	if mine.lamps[1] then
		play(AudioConfig.LootRoom.TubeHum, mine.lamps[math.ceil(#mine.lamps / 2)].parts[1], mine.trove)
	end
	if mine.coil then
		mine.trove:add(task.delay(COIL_AT, function()
			sparkle(mine, calm)
		end))
	end
end

--[[ Takes away whatever there is. A round that ends, one that begins, a map that goes. ]]
function LootRoomDressing.clear()
	local mine = state
	if not mine then
		return
	end
	state = nil
	mine.trove:destroy()
	if mine.model then
		mine.model:Destroy()
	end
	-- What a thread was in the middle of was never in the world.
	mine.thread = nil
	mine.done = true
end

return LootRoomDressing
