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
	passage that is little more than what hangs on the walls, and in a hall it is all of it. The same room gets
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
local VoltShop = require(script.Parent.Parent.Assets.VoltShop)

local LootRoomDressing = {}

local UP = Vector3.yAxis

-- By the word in PuzzleConfig: what the room is called in the Output, and what there is to put into it.
local STYLES = {
	Volt = { name = "VOLT", shop = VoltShop },
}

-- What may be spent of a frame, in seconds.
local SHARE = 0.002

local MOST_PARTS = 160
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
-- How far a thing stands off the wall: in front of its paint.
local OFF_WALL = 0.09
-- From these eyes in the gateway the weapon has to be seen as it was before.
local EYES = { 4.4, 5 }

-- How uneven the floor under a thing can be.
local LEVEL = 0.12
-- Over the high shelves. What hangs higher has nothing before it.
local OVER_SHELVES = 7.6
local EYE_HIGH = 5.4

local PAINT_HIGH = 3.4
-- How far the light of a lamp may fall out of the gate.
local SPILL = 6
local MOST_PAINT = 14

-- ── what goes in, the most important first ──────────────────────────────────

--[[ `flat` hangs on a wall. `near` is what it wants to be close to, `far` what it keeps away from, and the
     numbers are how much each of them counts. ]]
local WISHES = {
	{ kind = "ShopSign", flat = true, sign = true },
	{ kind = "Coil", near = "weapon", corner = 4, seen = 10 },
	{ kind = "Tape" },
	{ kind = "Shelf", seen = 5, long = 3, front = 2 },
	{ kind = "Cabinet", seen = 6, back = 3 },
	{ kind = "FuseBoard", flat = true, seen = 3, back = 1 },
	{ kind = "Pipes" },
	{ kind = "Shelf", seen = 3, long = 3, apart = 0.35 },
	{ kind = "Bench", seen = 4, long = 2, apart = 0.2 },
	{ kind = "Danger", flat = true, near = "Coil", seen = 3 },
	{ kind = "Stencil", flat = true, seen = 6, front = 8, narrow = true },
	{ kind = "Dark", flat = true, seen = 5, apart = 0.25, front = 8 },
	{ kind = "Clock", flat = true, seen = 5, apart = 0.3 },
	{ kind = "WallShelf", flat = true, seen = 4, front = 8, narrow = true },
	{ kind = "WallShelf", flat = true, seen = 4, front = 6, apart = 0.3, narrow = true },
	{ kind = "Charger", seen = 3, apart = 0.3 },
	{ kind = "Shelf", seen = 2, long = 3, apart = 0.35 },
	{ kind = "Crates", seen = 2, corner = 3, apart = 0.3 },
	{ kind = "Staff", flat = true, seen = 2, apart = 0.5, front = 3 },
	{ kind = "Bites", flat = true, seen = 3, apart = 0.5 },
	{ kind = "Drum", seen = 2, corner = 3, apart = 0.3 },
	{ kind = "Stool" },
	{ kind = "Plan", flat = true, seen = 3, apart = 0.5 },
	{ kind = "Shelf", seen = 1, long = 3, apart = 0.35 },
	{ kind = "Litter" },
	{ kind = "WallShelf", flat = true, seen = 3, apart = 0.5 },
	{ kind = "WallShelf", flat = true, seen = 3, apart = 0.5 },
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
	--[[ And into every other part of the room, or two shelves could shut the passage to the one behind it. Not into
	     its corners: those are what the furniture is for. ]]
	for _ = 1, 4 do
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
		for _, thing in plan.loot do
			if between(box, thing) < CLEAR then
				return false
			end
		end
		for _, at in plan.path do
			if awayFrom(box, at.X, at.Z) < WAY then
				return false
			end
		end
		-- Behind the gate: a strip as wide as it is, and at a gate that stands askew all round it.
		local door = room.door
		local middle = (box.low + box.high) / 2
		local half = (box.high - box.low) / 2
		local side = Vector3.new(door.inward.Z, 0, -door.inward.X)
		local off = middle - door.at
		local deep = off:Dot(door.inward) - half:Dot(door.inward:Abs())
		local beside = math.abs(off:Dot(side)) - half:Dot(side:Abs())
		if deep < DOORWAY and beside < door.wide / 2 + 0.3 then
			return false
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
	if plan.count + thing.count > MOST_PARTS then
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

-- What belongs together and has no place of its own, under one name.
local function take(plan: any, name: string): any
	local group = plan.groups and plan.groups[name]
	if not group then
		plan.groups = plan.groups or {}
		group = plan.shop.group(name)
		plan.groups[name] = group
		table.insert(plan.things, group)
	end
	return group
end

local function within(plan: any, more: number): boolean
	return plan.count + more <= MOST_PARTS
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
		known[at] = RoomMeasure.sees(room, plan.eye, way * (wall.at - 1.2) + side * along + UP * EYE_HIGH)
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
	if wish.sign then
		-- Straight ahead of whoever comes in, and high up.
		local side = Vector3.new(door.inward.Z, 0, -door.inward.X)
		score += facing * 14 + (if known[at] then 14 else 0)
		score -= math.abs((middle - door.at):Dot(side)) * 0.7
	end
	-- Not wherever by chance: of two places as good as each other the one nearer to the gate.
	return score - away * 0.01
end

-- Whether there is another wall across from this one so near that nothing deep can stand here: a passage.
local function narrowAt(plan: any, wall: any): boolean
	for _, other in plan.room.walls do
		local across = (other.way - wall.way) % 4 == 2
		if
			across
			and other.at + wall.at < 11
			and math.min(other.to, wall.to) - math.max(other.from, wall.from) > 5
		then
			return true
		end
	end
	return false
end

-- How high up a wall the middle of a thing that hangs there goes, or nil when the wall is too low for it.
local function hangsAt(wish: any, size: any, wall: any): number?
	local half = size.high / 2
	if wish.sign then
		local over = OVER_SHELVES + 0.2 + half
		-- (And under the pipes.)
		if over + half + 1 <= wall.high then
			return math.min(over + 0.6, wall.high - 1 - half)
		end
		return math.min(EYE_HIGH + 0.6, wall.high - 0.4 - half)
	end
	local high = math.min(size.at or EYE_HIGH + 0.2, wall.high - 0.6 - half)
	return if size.at and high < size.at then nil else high
end

--[[ Finds the best place on all the walls for a thing in any of its sizes, and puts it there. The bigger one, unless
     a smaller one has a place that is a good deal better: at the front of a passage, and not in the dark behind it. ]]
local function hang(plan: any, wish: any, turn: number): boolean
	local room = plan.room
	local best, most: any = nil, -math.huge
	for step, size in plan.shop.Catalog[wish.kind].sizes do
		for _, wall in room.walls do
			local high = if wish.flat then hangsAt(wish, size, wall) else 0
			local low = if high and wish.flat then high - size.high / 2 else 0
			if not high or wall.to - wall.from < size.wide + 0.1 or (wish.flat and low < 3) then
				continue
			end
			if low + size.high > wall.high - 0.1 or (wish.narrow and not narrowAt(plan, wall)) then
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
			size.drop = math.clamp(over - 10.6, if over > 9.5 then 0.6 else 0.05, 8)
			if kind == "DeadTube" then
				size.drop = math.min(size.drop, over - 8)
				if size.drop < 0.3 then
					return nil
				end
			end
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

--[[ A straight pipe under the ceiling between two places, along one axis of the room, where the ceiling goes on
     at the same height all the way. ]]
local function overhead(plan: any, from: Vector3, to: Vector3, ceiling: number): boolean
	local room = plan.room
	local long = flatDistance(from, to)
	if long < 0.6 then
		return true
	elseif not within(plan, 1) then
		return false
	end
	for share = 0, 1, 1 / math.max(math.ceil(long), 1) do
		local at = from:Lerp(to, share)
		local cell = room.cells[RoomMeasure.key(math.round(at.X), math.round(at.Z))]
		if not cell or not cell.ceiling or math.abs(cell.ceiling - ceiling) > 0.15 then
			return false
		end
	end
	local y = UP * (ceiling - 0.11)
	local thick = Vector3.new(0.08, 0.08, 0.08)
	local a, b = from + y, to + y
	if not RoomMeasure.isClear(room, a:Min(b) - thick, a:Max(b) + thick) then
		return false
	end
	local group = take(plan, "Pipes")
	plan.shop.pipe(group, room.frame, a, b, 0.18)
	plan.count += 1
	return true
end

--[[ The pipes: from the cabinet, or else the fuse board, up its wall and from lamp to lamp. And along the longest
     walls a pair of them right under the ceiling, for a shop's walls have such things. ]]
local function pipes(plan: any)
	local room = plan.room
	local source = nil
	for _, kind in { "FuseBoard", "Cabinet" } do
		for _, other in plan.placed do
			source = if other.kind == kind then other else source
		end
	end
	local group = take(plan, "Pipes")
	local longest = table.clone(room.walls)
	table.sort(longest, function(a, b)
		local one, two = a.to - a.from, b.to - b.from
		return if math.abs(one - two) > 0.01 then one > two else a.way < b.way
	end)
	local piped = 0
	for _, wall in longest do
		if piped >= 2 or wall.to - wall.from < 8 or not within(plan, 2) then
			break
		end
		local high = wall.high - 0.5
		local long = wall.to - wall.from - 0.3
		local box = boxAt(wall, (wall.from + wall.to) / 2, long, 0.22, high - 0.4, high + 0.15)
		if mayStand(plan, box, true) and RoomMeasure.isClear(room, box.low, box.high) then
			local a = frameAt(wall, wall.from + 0.15, high) * Vector3.new(0, 0, 0.04)
			local b = frameAt(wall, wall.to - 0.15, high) * Vector3.new(0, 0, 0.04)
			plan.shop.pipe(group, room.frame, a, b, 0.2)
			plan.shop.pipe(group, room.frame, a - UP * 0.26, b - UP * 0.26, 0.15, true)
			plan.count += 2
			piped += 1
			table.insert(plan.placed, { kind = "Pipe", box = box, flat = true })
		end
	end

	local hung = plan.hung
	local last: Vector3? = nil
	if source and hung[1] and hung[1].ceiling and within(plan, 3) then
		local frame: CFrame = source.frame
		local top = source.box.high.Y
		local ceiling =
			RoomMeasure.ceilingAt(room, frame.X + frame.ZVector.X * 0.3, frame.Z + frame.ZVector.Z * 0.3)
		if ceiling and math.abs(ceiling - hung[1].ceiling) < 0.15 and ceiling - top > 0.4 then
			local x = if source.kind == "Cabinet" then source.size.wide * 0.3 else 0
			local foot = frame.Position + frame.XVector * x + frame.ZVector * 0.14
			local a = Vector3.new(foot.X, top, foot.Z)
			local b = Vector3.new(foot.X, ceiling - 0.05, foot.Z)
			local out = Vector3.new(0.09, 0, 0.09)
			local box = { low = a - out, high = b + out }
			local free = RoomMeasure.isClear(room, box.low + UP * 0.05, box.high - UP * 0.1)
			for _, other in plan.placed do
				free = free and (other == source or other.kind == "Pipe" or not overlaps(box, other.box, 0))
			end
			if free then
				plan.shop.pipe(group, room.frame, a, b, 0.18)
				plan.count += 1
				last = Vector3.new(foot.X, 0, foot.Z) + frame.ZVector * 0.5
				overhead(plan, Vector3.new(foot.X, 0, foot.Z), last, ceiling)
			end
		end
	end
	for index, lamp in hung do
		if not lamp.ceiling then
			break
		end
		if last then
			local corner = if index == 1 or plan.along.Z > 0.5
				then Vector3.new(last.X, 0, lamp.at.Z)
				else Vector3.new(lamp.at.X, 0, last.Z)
			local other = Vector3.new(last.X + lamp.at.X, 0, last.Z + lamp.at.Z) - corner
			if
				not (
					overhead(plan, last, corner, lamp.ceiling)
					and overhead(plan, corner, lamp.at, lamp.ceiling)
				)
			then
				local _ = overhead(plan, last, other, lamp.ceiling)
					and overhead(plan, other, lamp.at, lamp.ceiling)
			end
		end
		last = lamp.at
	end
end

-- ── paint, tape and what lies about ─────────────────────────────────────────

local function paint(plan: any)
	local room = plan.room
	local walls = table.clone(room.walls)
	table.sort(walls, function(a, b)
		local one, two = a.to - a.from, b.to - b.from
		return if math.abs(one - two) > 0.01 then one > two else a.at * a.way < b.at * b.way
	end)
	local group = take(plan, "Paint")
	local used = 0
	for _, wall in walls do
		local long = wall.to - wall.from
		if long < 1.2 or used + 2 > MOST_PAINT or not within(plan, 2) then
			break
		end
		if wall.high < PAINT_HIGH + 1 then
			continue
		end
		local way = RoomMeasure.Ways[wall.way]
		local cell = room.cells[RoomMeasure.key(
			math.round(way.X * (wall.at - 0.6) + math.abs(way.Z) * (wall.from + wall.to) / 2),
			math.round(way.Z * (wall.at - 0.6) + math.abs(way.X) * (wall.from + wall.to) / 2)
		)]
		local floor = if cell then cell.floor else 0
		local frame = frameAt(wall, (wall.from + wall.to) / 2, floor) * CFrame.new(0, 0, -OFF_WALL)
		plan.shop.paint(group, room.frame * frame, long, PAINT_HIGH)
		plan.count += 2
		used += 2
	end
end

--[[ Yellow and black round the weapon, off it on every side. In a corner only on the sides that are open. ]]
local function tape(plan: any)
	local room = plan.room
	local weapon: Box? = plan.loot.weapon
	if not weapon then
		return
	end
	local group = take(plan, "Tape")
	local low, high = weapon.low - Vector3.new(1, 0, 1), weapon.high + Vector3.new(1, 0, 1)
	local middle = (weapon.low + weapon.high) / 2
	-- Where a wall is nearer than that, the tape ends at the wall and there is none along it.
	local open = {}
	for index, side in RoomMeasure.Ways do
		local reach = (if side.X + side.Z > 0 then high - middle else middle - low):Dot(side:Abs())
		local eye = Vector3.new(middle.X, 0.6, middle.Z)
		local free = reach + 0.35
		while free > 0.5 and not RoomMeasure.sees(room, eye, eye + side * free) do
			free -= 0.1
		end
		open[index] = free > reach + 0.3
		if not open[index] then
			free -= 0.25
			local cut = Vector3.new(middle.X, 0, middle.Z) + side * free
			if side.X > 0 then
				high = Vector3.new(cut.X, high.Y, high.Z)
			elseif side.X < 0 then
				low = Vector3.new(cut.X, low.Y, low.Z)
			elseif side.Z > 0 then
				high = Vector3.new(high.X, high.Y, cut.Z)
			else
				low = Vector3.new(low.X, low.Y, cut.Z)
			end
		end
	end
	middle = (low + high) / 2
	for index, side in RoomMeasure.Ways do
		if not open[index] then
			continue
		end
		local across = Vector3.new(math.abs(side.Z), 0, math.abs(side.X))
		local reach = (high - low) / 2
		local center = middle + side * reach
		local long = (high - low):Dot(across) + (if side.X ~= 0 then 0.34 else -0.34)
		center = Vector3.new(center.X, 0, center.Z)
		local free = within(plan, 1)
		local floor = nil
		for share = -0.5, 0.5, 0.25 do
			local at = center + across * long * share
			local cell = room.cells[RoomMeasure.key(math.round(at.X), math.round(at.Z))]
			local here = if cell then RoomMeasure.floorAt(room, at.X, at.Z, cell.floor) else nil
			free = free and here ~= nil and math.abs(here - (floor or here)) < 0.02
			floor = floor or here
		end
		if free and floor then
			local half = across * long / 2 + side:Abs() * 0.17
			free = RoomMeasure.isClear(
				room,
				center - half + UP * (floor + 0.05),
				center + half + UP * (floor + 0.3)
			)
		end
		-- And not over the money, which may lie beside it.
		local money: Box? = plan.loot.money
		if free and money then
			local half = across * long / 2 + side:Abs() * 0.17
			free = between({ low = center - half, high = center + half }, money) > 0.1
		end
		if free and floor then
			local out = side
			local frame = CFrame.fromMatrix(center + UP * floor, UP:Cross(out), UP, out)
			plan.shop.tape(group, room.frame * frame, long)
			plan.count += 1
		end
	end
end

local LITTER = {
	{ kind = "Stool", by = "Bench", half = Vector3.new(1.2, 0, 0.7), high = 1.3, parts = 3 },
	{ kind = "Carton", by = "Shelf", half = Vector3.new(1.8, 0, 1), high = 0.95, parts = 4 },
	{ kind = "Paper", by = "Cabinet", half = Vector3.new(0.5, 0, 0.6), high = 0.05, parts = 1 },
	{ kind = "Paper", by = "Charger", half = Vector3.new(0.5, 0, 0.6), high = 0.05, parts = 1 },
	{ kind = "Paper", by = "Bench", half = Vector3.new(0.5, 0, 0.6), high = 0.05, parts = 1 },
}

local function drop(plan: any, index: number)
	local room = plan.room
	local group = take(plan, "Litter")
	do
		local thing = LITTER[index]
		local host = nil
		for _, other in plan.placed do
			host = if other.kind == thing.by then other else host
		end
		if not host or not within(plan, thing.parts) then
			return
		end
		local best, least: any = nil, math.huge
		for _, cell in room.list do
			local at = Vector3.new(cell.ix, cell.floor, cell.iz)
			local far = awayFrom(host.box, cell.ix, cell.iz)
			if far > 7 or far + index * 0.001 >= least then
				continue
			end
			local reach = math.max(thing.half.X, thing.half.Z)
			local out = Vector3.new(reach, 0, reach)
			local box = { low = at - out, high = at + out + UP * thing.high }
			if
				mayStand(plan, box, false)
				and floorUnder(plan, box)
				and RoomMeasure.isClear(room, box.low + UP * 0.1, box.high + UP * 0.1)
			then
				best, least = { at = at, box = box }, far
			end
		end
		if best then
			local turn = CFrame.Angles(0, index * 1.9, 0)
			plan.shop.litter(group, room.frame * CFrame.new(best.at) * turn, thing.kind)
			plan.count += thing.parts
			table.insert(plan.placed, { kind = thing.kind, box = best.box, flat = false })
		end
	end
end

local function stool(plan: any)
	drop(plan, 1)
end

local function litter(plan: any)
	for index = 2, #LITTER do
		drop(plan, index)
	end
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
	local small = 0
	for _, one in plan.placed do
		if names[one.kind] then
			if not counted[one.kind] then
				table.insert(order, one.kind)
			end
			counted[one.kind] = (counted[one.kind] or 0) + 1
		elseif one.flat and one.kind ~= "Tube" and one.kind ~= "WallLamp" and one.kind ~= "Pipe" then
			small += 1
		end
	end
	local out = {}
	for _, kind in order do
		local count = counted[kind]
		table.insert(out, string.format("%d %s", count, names[kind][if count == 1 then 1 else 2]))
	end
	table.insert(out, string.format("%d signs and boards", small))
	table.insert(out, string.format("%d lamp%s", #plan.hung, if #plan.hung == 1 then "" else "s"))
	return table.concat(out, ", ")
end

-- The wishes that are no thing of the catalog but a round through the whole room.
local OWN: { [string]: (any) -> () } = {
	Tape = tape,
	Pipes = pipes,
	Stool = stool,
	Litter = litter,
}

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

	local plan = planFor(room, ask)
	plan.seen = {}
	for _, wall in room.walls do
		plan.seen[wall] = {}
	end
	lamps(plan)
	paint(plan)
	local shelves = 0
	for _, wish in WISHES do
		if wish.kind == "Shelf" or wish.kind == "WallShelf" then
			shelves += 1
		end
		local own = OWN[wish.kind]
		if own then
			own(plan)
		else
			hang(plan, wish, shelves)
		end
	end
	if #plan.hung > 0 and plan.hung[1].ceiling and #room.list > 200 then
		-- Between two lamps, or over a corner of a room that has only one.
		local a = plan.hung[#plan.hung].at
		local b = if #plan.hung > 1 then plan.hung[#plan.hung - 1].at else a + plan.along * 7
		fromCeiling(plan, { at = (a + b) / 2 }, "DeadTube", plan.along)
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
     model, the gate, the weapon and the money as PuzzleService found them, each of which may be missing. ]]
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
