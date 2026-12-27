--!nonstrict
--[[
	RoomMeasure — what a room of somebody else's map is like inside: its floor, its walls and its ceiling,
	by looking at it (Level/LootRoomDressing).

	A plain module, not a service. Nothing runs at require time, and nothing here changes the world.

	── WHY IT LOOKS ────────────────────────────────────────────────────────────
	A loot room is a model its author built, out of blocks, unions or one mesh, turned any way they liked. Its
	box says how big the building is and nothing about the room in it. So somebody walks it, one stud at a
	time, from where the loot lies: a cell of the grid belongs to the room when there is level floor under it
	and nothing between it and the one before.

	── ITS OWN FRAME ───────────────────────────────────────────────────────────
	Everything here is said in the room's frame: on the floor where the walk began, Y up, X and Z along the
	walls. Which way the walls run is what most of the first looks round the room agree on.

	── WHERE IT ENDS ───────────────────────────────────────────────────────────
	At the walls, and at the gate, which is not looked at but walked up to and never through. A room with a
	window in it, or with no gate, has no such end: when the walk goes on past MOST_CELLS it is done again and
	keeps to what has a ceiling over it or lies within the room's own model. If that does not end within
	MOST_INSIDE either, or there is hardly any floor, nothing is known about it and `measure` says so.

	`pause` is called every few looks. The caller stops there when its share of a frame is used up.
]]

local Workspace = game:GetService("Workspace")

local RoomMeasure = {}

local UP = Vector3.yAxis

-- How many cells of one stud a room can have. A hall of 40 by 60 is one.
local MOST_CELLS = 2600
-- And when the walk keeps to what is under a roof, so that it cannot get lost: a whole floor of a building.
local MOST_INSIDE = 5200
-- Less floor than this is a cupboard, or the top of a table.
local LEAST_CELLS = 24

local FLOOR_FROM, FLOOR_DOWN = 2.4, 4.2
-- A step this high is walked over. What stands on the floor and is higher ends the walk there.
local STEP = 1
-- A gate can hang this far before the front of the house. What is beside it there is no room.
local BEFORE = 4
local LOOK_UP = 60

-- A body that goes from one cell to the next: this wide, from KNEE up to HEAD.
local KNEE, HEAD = 0.8, 5
local WIDE = 0.8

-- At these heights a wall is looked for, and this far from the middle of a cell.
local LOW, MIDDLE = 1.2, 4
local WALL_REACH = 1.9
local WALL_STEP = 1
local SQUARE = 0.985
local SAME_PLANE = 0.05

-- More see-through than this, and not solid, it is a trigger or a zone, and one looks past it.
local UNSEEN = 0.9
-- A window is no wall to hang something on.
local GLASS = 0.3
-- A mesh or a union up to this size is as good as its box. A bigger one can be hollow, so the rays answer for it.
local SMALL = 4

-- Which way each wall lies from the room: +X, +Z, -X, -Z.
local WAYS = table.freeze({
	Vector3.new(1, 0, 0),
	Vector3.new(0, 0, 1),
	Vector3.new(-1, 0, 0),
	Vector3.new(0, 0, -1),
})

export type Cell = { ix: number, iz: number, floor: number, ceiling: number?, room: number, foot: number }

--[[ A piece of wall: `way` it lies from the room, `at` how far along that way, and `from`..`to` along the
     other one. `high` is how far up it goes, no higher than the ceiling over it. ]]
export type Wall = { way: number, at: number, from: number, to: number, high: number }

export type Box = { low: Vector3, high: Vector3 }

export type Room = {
	frame: CFrame,
	cells: { [number]: Cell },
	list: { Cell },
	walls: { Wall },
	-- Under the windows, for a room of more than MOST_CELLS.
	sills: { Wall },
	-- How high it is over most of the floor, nil for a room without one.
	ceiling: number?,
	-- What the cells take up.
	low: Vector3,
	high: Vector3,
	-- The way in: a point on its floor line, which way is inward, and how wide it is. All in the frame.
	door: { at: Vector3, inward: Vector3, wide: number }?,
	params: RaycastParams,
	overlap: OverlapParams,
}

export type Ask = {
	-- The map.
	root: Instance,
	-- The room's model.
	room: Instance?,
	gate: Instance?,
	-- What lies in it. It is looked past, and the walk begins there.
	things: { Instance },
	pause: () -> (),
}

local function key(ix: number, iz: number): number
	return (ix + 512) * 4096 + (iz + 512)
end

RoomMeasure.key = key
RoomMeasure.Ways = WAYS

local function flat(vector: Vector3): Vector3?
	local level = Vector3.new(vector.X, 0, vector.Z)
	return if level.Magnitude > 0.05 then level.Unit else nil
end

local function partsOf(instance: Instance?): { BasePart }
	local parts: { BasePart } = {}
	if instance then
		for _, each in instance:GetDescendants() do
			if each:IsA("BasePart") then
				table.insert(parts, each)
			end
		end
		if instance:IsA("BasePart") then
			table.insert(parts, instance)
		end
	end
	return parts
end

--[[ The box round `instance` in `frame`, or nil when there is nothing of it. Part by part: the box Roblox gives for a
     model lies along the world's axes when nobody has said which of its parts is the first, and is far too big
     for whatever stands askew. ]]
function RoomMeasure.boxIn(frame: CFrame, instance: Instance?): Box?
	local low, high = Vector3.one * math.huge, Vector3.one * -math.huge
	local parts = partsOf(instance)
	for _, part in parts do
		local own = frame:ToObjectSpace(part.CFrame)
		local half = part.Size / 2
		local reach = own.XVector:Abs() * half.X + own.YVector:Abs() * half.Y + own.ZVector:Abs() * half.Z
		low, high = low:Min(own.Position - reach), high:Max(own.Position + reach)
	end
	return if #parts > 0 then { low = low, high = high } else nil
end

-- The same along its own biggest part.
local function boundsOf(instance: Instance?): (CFrame?, Vector3)
	local main: BasePart? = nil
	for _, part in partsOf(instance) do
		if not main or part.Size.Magnitude > main.Size.Magnitude then
			main = part
		end
	end
	if not main then
		return nil, Vector3.zero
	end
	local turn = main.CFrame
	local box = RoomMeasure.boxIn(turn, instance) :: Box
	return turn * CFrame.new((box.low + box.high) / 2), box.high - box.low
end

-- ── looks ───────────────────────────────────────────────────────────────────

--[[ A ray that goes on through what is there and cannot be seen: a trigger, a zone, a marker. ]]
local function look(env: any, from: Vector3, way: Vector3): RaycastResult?
	for _ = 1, 6 do
		env.pause()
		local hit = Workspace:Raycast(from, way, env.params)
		if not hit then
			return nil
		end
		local part = hit.Instance
		if part:IsA("Terrain") or part.CanCollide or part.Transparency < UNSEEN then
			return hit
		end
		table.insert(env.past, part)
		env.params.FilterDescendantsInstances = env.past
	end
	return nil
end

-- The same between two places of the room's own frame.
local function lookIn(env: any, from: Vector3, way: Vector3): RaycastResult?
	return look(env, env.frame:PointToWorldSpace(from), env.frame:VectorToWorldSpace(way))
end

--[[ Everything of the workspace that is not the map, and what lies in the room: survivors, the horde, what
     the game itself has put down. Nobody of them is a wall. ]]
local function notTheMap(root: Instance, things: { Instance }): { Instance }
	local past: { Instance } = {}
	for _, child in Workspace:GetChildren() do
		if child ~= root and not root:IsDescendantOf(child) and not child:IsA("Terrain") then
			table.insert(past, child)
		end
	end
	for _, thing in things do
		table.insert(past, thing)
	end
	return past
end

--[[ How the walls run, as an angle in radians: out of 48 looks round `eye`, what most of the length they met
     agrees on. A quarter turn more or less is the same room. ]]
local function turnOf(env: any, eye: Vector3): number?
	local found = {}
	for index = 0, 47 do
		local angle = index * math.pi / 24
		local hit = look(env, eye, Vector3.new(math.cos(angle), 0, math.sin(angle)) * 90)
		local out = hit and math.abs(hit.Normal.Y) < 0.2 and flat(hit.Normal)
		if hit and out then
			table.insert(found, { math.atan2(out.X, out.Z) % (math.pi / 2), math.min(hit.Distance, 20) + 2 })
		end
	end
	local best, most = nil, 0
	for _, one in found do
		local x, y, much = 0, 0, 0
		for _, other in found do
			local off = (other[1] - one[1] + math.pi / 4) % (math.pi / 2) - math.pi / 4
			if math.abs(off) < math.rad(4) then
				much += other[2]
				x += math.cos(other[1] * 4) * other[2]
				y += math.sin(other[1] * 4) * other[2]
			end
		end
		if much > most + 1e-3 then
			best, most = math.atan2(y, x) / 4, much
		end
	end
	return best
end

-- ── the walk ────────────────────────────────────────────────────────────────

--[[ The gate as a plane one does not walk through: where it is, which way it is thin, and how wide. ]]
local function planeOf(gate: Instance?): any?
	local at, size = boundsOf(gate)
	if not at then
		return nil
	end
	local sides = {
		{ way = at.XVector, size = size.X },
		{ way = at.YVector, size = size.Y },
		{ way = at.ZVector, size = size.Z },
	}
	table.sort(sides, function(a, b)
		return math.abs(a.way.Y) > math.abs(b.way.Y)
	end)
	local one, two = sides[2], sides[3]
	if one.size > two.size then
		one, two = two, one
	end
	local thin, wide = flat(one.way), flat(two.way)
	if not thin or not wide then
		return nil
	end
	return { at = at.Position, normal = thin, along = wide, thick = one.size, wide = two.size }
end

local function throughGate(plane: any?, from: Vector3, to: Vector3): boolean
	if not plane then
		return false
	end
	local a, b = (from - plane.at):Dot(plane.normal), (to - plane.at):Dot(plane.normal)
	if (a < 0) == (b < 0) and math.min(math.abs(a), math.abs(b)) > plane.thick / 2 then
		return false
	end
	local beside =
		math.min(math.abs((from - plane.at):Dot(plane.along)), math.abs((to - plane.at):Dot(plane.along)))
	return beside <= plane.wide / 2 + 1
end

--[[ Moves the frame by a stud at the most, so that the cells lie the same way to the walls on both sides: what is
     put on one side of a passage then has as much room as what is put on the other. And so that none of them
     lies right at a wall, where a look along it begins inside. ]]
local function even(env: any, high: number)
	for _, side in { Vector3.xAxis, Vector3.zAxis } do
		local eye = UP * high
		local back, ahead = lookIn(env, eye, -side * 90), lookIn(env, eye, side * 90)
		local one = if back then back else ahead
		if one and not (back and ahead) then
			-- Out through the gate there is nothing to be in the middle of.
			local near = one.Distance % 1
			if near < 0.3 or near > 0.95 then
				env.frame *= CFrame.new(side * (if one == back then 0.5 else -0.5))
			end
		elseif back and ahead then
			local long = back.Distance + ahead.Distance
			local middle = long / 2 + (if long / 2 % 1 < 0.3 then 0.5 else 0)
			local off = back.Distance - middle
			local moved = math.round(off) - off
			local left = back.Distance + moved
			moved += if left < 0.25 then 1 elseif left > long - 0.25 then -1 else 0
			env.frame *= CFrame.new(side * moved)
		end
	end
end

--[[ Every cell one gets to from the middle of the frame, nearest first, and the places where the walk was cut short because
     it went out of the room. Nil when there is no end to it. ]]
local function walk(env: any, kept: boolean): ({ [number]: Cell }?, { Cell }, { Vector3 })
	local frame: CFrame = env.frame
	local own = env.model and RoomMeasure.boxIn(frame, env.model)
	local cells: { [number]: Cell }, list: { Cell }, ways: { Vector3 } = {}, {}, {}

	local plane = env.plane
	local mine = if plane then math.sign((frame.Position - plane.at):Dot(plane.normal)) else 0
	--[[ How far behind the gate a place is, less than nothing on the street's side of it, and how far
	     beside its middle. ]]
	local function behind(x: number, z: number): (number, number)
		if mine == 0 then
			return math.huge, 0
		end
		local off = frame:PointToWorldSpace(Vector3.new(x, 0, z)) - plane.at
		return off:Dot(plane.normal) * mine, math.abs(off:Dot(plane.along))
	end

	local function cellAt(ix: number, iz: number, near: number): Cell?
		local over = frame:PointToWorldSpace(Vector3.new(ix, near + FLOOR_FROM, iz))
		local hit = look(env, over, UP * -FLOOR_DOWN)
		if not hit or hit.Normal.Y < 0.9 then
			return nil
		end
		local floor = frame:PointToObjectSpace(hit.Position).Y
		if math.abs(floor - near) > STEP then
			return nil
		end
		local above = look(env, over, UP * LOOK_UP)
		local ceiling = if above then frame:PointToObjectSpace(above.Position).Y else nil
		return { ix = ix, iz = iz, floor = floor, ceiling = ceiling, room = 0, foot = 0 }
	end
	local function within(cell: Cell): boolean
		if not kept or cell.ceiling then
			return true
		end
		return own ~= nil
			and cell.ix > own.low.X
			and cell.ix < own.high.X
			and cell.iz > own.low.Z
			and cell.iz < own.high.Z
	end

	local first = cellAt(0, 0, 0)
	if not first or not within(first) then
		return nil, list, ways
	end
	cells[key(0, 0)] = first
	table.insert(list, first)
	local head = 1
	while head <= #list do
		local cell = list[head]
		head += 1
		local here = Vector3.new(cell.ix, cell.floor, cell.iz)
		for _, way in WAYS do
			local ix, iz = cell.ix + way.X, cell.iz + way.Z
			if cells[key(ix, iz)] then
				continue
			end
			local there = Vector3.new(ix, cell.floor, iz)
			if throughGate(env.plane, frame:PointToWorldSpace(here), frame:PointToWorldSpace(there)) then
				table.insert(ways, (here + there) / 2)
				continue
			end
			local deep, beside = behind(ix, iz)
			if env.round and deep < BEFORE and beside > plane.wide / 2 + 1 then
				continue
			end
			local top = math.min(HEAD, (cell.ceiling or HEAD) - cell.floor - 0.3)
			local tall = math.max(top - KNEE, 1)
			local body = frame * CFrame.lookAt(here - way * 0.3, here + way) + UP * (KNEE + tall / 2)
			env.pause()
			local hit = Workspace:Blockcast(
				body,
				Vector3.new(WIDE, tall, 0.1),
				frame:VectorToWorldSpace(way * 1.3),
				env.params
			)
			-- (What it met may be a trigger. Then the thin looks decide, for they go through one.)
			if hit and (hit.Instance.CanCollide or hit.Instance.Transparency < UNSEEN) then
				continue
			end
			local eye = frame:PointToWorldSpace(here + UP * LOW)
			if hit and look(env, eye, frame:VectorToWorldSpace(way)) then
				continue
			end
			local found = cellAt(ix, iz, cell.floor)
			if not found then
				continue
			elseif deep < 0 then
				--[[ Out on the street, and not through the gate: it hangs before the front, and the walk went
				     round it. Again then, and not into what is beside it. ]]
				env.round = true
				if not kept then
					return nil, list, ways
				end
				continue
			elseif not within(found) then
				table.insert(ways, (here + there) / 2)
				continue
			end
			cells[key(ix, iz)] = found
			table.insert(list, found)
			if #list > (if kept then MOST_INSIDE else MOST_CELLS) then
				return nil, list, ways
			end
		end
	end
	return cells, list, ways
end

--[[ How much room there is round every cell: 1 beside a wall, 2 one further in. By steps, a corner counting
     as beside. ]]
local function roomRound(cells: { [number]: Cell }, list: { Cell })
	local edge: { Cell } = {}
	for _, cell in list do
		for x = -1, 1 do
			for z = -1, 1 do
				if cell.room == 0 and not cells[key(cell.ix + x, cell.iz + z)] then
					cell.room = 1
					table.insert(edge, cell)
				end
			end
		end
	end
	local head = 1
	while head <= #edge do
		local cell = edge[head]
		head += 1
		for x = -1, 1 do
			for z = -1, 1 do
				local next_ = cells[key(cell.ix + x, cell.iz + z)]
				if next_ and next_.room == 0 then
					next_.room = cell.room + 1
					table.insert(edge, next_)
				end
			end
		end
	end
end

-- ── the walls ───────────────────────────────────────────────────────────────

--[[ By how it looks, by what it is made of, or by its name: a pane may be milky and hardly see-through. ]]
local function isWindow(part: BasePart): boolean
	return part.Transparency > GLASS
		or part.Material == Enum.Material.Glass
		or string.find(string.lower(part.Name), "window", 1, true) ~= nil
end

--[[ The wall one cell has on its side `way`: how far off its plane is and how high it goes. Nil for a hole, a
     window, or what is not square to the room. ]]
local function wallOf(env: any, cell: Cell, way: Vector3): (number?, number)
	local frame: CFrame = env.frame
	local out = frame:VectorToWorldSpace(way)
	local top = (cell.ceiling or math.huge) - cell.floor
	local function meets(y: number): number?
		local hit = look(
			env,
			frame:PointToWorldSpace(Vector3.new(cell.ix, cell.floor + y, cell.iz)),
			out * WALL_REACH
		)
		if not hit or hit.Normal:Dot(out) > -SQUARE or isWindow(hit.Instance) then
			return nil
		end
		return hit.Distance
	end
	local low = meets(LOW)
	local middle = low and meets(math.min(MIDDLE, top - 0.4))
	if not low or not middle or math.abs(low - middle) > SAME_PLANE then
		return nil, 0
	end
	local high = math.min(MIDDLE, top - 0.4)
	while high + WALL_STEP < math.min(top, 24) do
		local next_ = meets(high + WALL_STEP)
		if not next_ or math.abs(next_ - low) > SAME_PLANE then
			break
		end
		high += WALL_STEP
	end
	if high + WALL_STEP >= top then
		high = top
	end
	return low, high
end

--[[ What there is of wall under the windows: solid at LOW, a pane at MIDDLE. Something low can stand there and nothing
     hangs. In whole cells, for it only has to be near enough. ]]
local function sillsOf(env: any, cells: { [number]: Cell }, list: { Cell }): { Wall }
	local sills: { Wall } = {}
	local frame: CFrame = env.frame
	for index, way in WAYS do
		local out = frame:VectorToWorldSpace(way)
		local rows: { [number]: { any } } = {}
		for _, cell in list do
			if cells[key(cell.ix + way.X, cell.iz + way.Z)] then
				continue
			end
			local at = Vector3.new(cell.ix, cell.floor, cell.iz)
			local low = look(env, frame:PointToWorldSpace(at + UP * LOW), out * WALL_REACH)
			local high = low and look(env, frame:PointToWorldSpace(at + UP * MIDDLE), out * WALL_REACH)
			if
				low
				and high
				and low.Normal:Dot(out) < -SQUARE
				and not isWindow(low.Instance)
				and isWindow(high.Instance)
			then
				local across = if way.X ~= 0 then cell.ix * way.X else cell.iz * way.Z
				rows[across] = rows[across] or {}
				table.insert(
					rows[across],
					{ along = if way.X ~= 0 then cell.iz else cell.ix, at = across + low.Distance }
				)
			end
		end
		local order = {}
		for across in rows do
			table.insert(order, across)
		end
		table.sort(order)
		for _, across in order do
			local row = rows[across]
			table.sort(row, function(a, b)
				return a.along < b.along
			end)
			local open: Wall? = nil
			for _, piece in row do
				if open and piece.along - open.to < 0.6 and math.abs(piece.at - open.at) <= SAME_PLANE then
					open.to = piece.along + 0.5
				else
					open = {
						way = index,
						at = piece.at,
						from = piece.along - 0.5,
						to = piece.along + 0.5,
						high = MIDDLE + 1,
					}
					table.insert(sills, open)
				end
			end
		end
	end
	return sills
end

local function wallsOf(env: any, cells: { [number]: Cell }, list: { Cell }): { Wall }
	local walls: { Wall } = {}
	for index, way in WAYS do
		local rows: { [number]: { any } } = {}
		for _, cell in list do
			if cells[key(cell.ix + way.X, cell.iz + way.Z)] then
				continue
			end
			local off, high = wallOf(env, cell, way)
			if off then
				local across = if way.X ~= 0 then cell.ix * way.X else cell.iz * way.Z
				local along = if way.X ~= 0 then cell.iz else cell.ix
				rows[across] = rows[across] or {}
				table.insert(rows[across], { along = along, at = across + off, high = high })
			end
		end
		local order = {}
		for across in rows do
			table.insert(order, across)
		end
		table.sort(order)
		for _, across in order do
			local row = rows[across]
			table.sort(row, function(a, b)
				return a.along < b.along
			end)
			local open: Wall? = nil
			for _, piece in row do
				if
					open
					and piece.along - open.to < 0.6
					and math.abs(piece.at - open.at) <= SAME_PLANE
					and math.abs(piece.high - open.high) < 1.5
				then
					open.to = piece.along + 0.5
					open.at = math.min(open.at, piece.at)
					open.high = math.min(open.high, piece.high)
				else
					open = {
						way = index,
						at = piece.at,
						from = piece.along - 0.5,
						to = piece.along + 0.5,
						high = piece.high,
					}
					table.insert(walls, open)
				end
			end
		end
	end
	--[[ And from the middle of its last cell to where it really ends: at the next wall, or where there is no
	     more of it behind. ]]
	for _, wall in walls do
		local way = WAYS[wall.way]
		local side = Vector3.new(math.abs(way.Z), 0, math.abs(way.X))
		for _, sign in { -1, 1 } do
			local last = if sign < 0 then wall.from + 0.5 else wall.to - 0.5
			local free = 0
			-- (Not into the next piece of the same wall, which is one because it is not as high.)
			local most = 1.4
			for _, other in walls do
				if other ~= wall and other.way == wall.way and math.abs(other.at - wall.at) < 0.3 then
					local ends = if sign < 0 then last - other.to else other.from - last
					most = if ends > 0 and ends < most then ends else most
				end
			end
			for off = 0.2, most + 1e-3, 0.2 do
				local spot = way * wall.at + side * (last + sign * (off - 0.2)) + UP * LOW
				-- (Twice: right at the wall there may be the edge of a jamb that is no thicker than a board.)
				local aside = lookIn(env, spot - way * 0.03, side * sign * 0.2)
					or lookIn(env, spot - way * 0.25, side * sign * 0.2)
				if aside then
					free = off - 0.2 + aside.Distance
					break
				end
				local behind =
					lookIn(env, way * (wall.at - 0.25) + side * (last + sign * off) + UP * LOW, way * 0.45)
				if not behind then
					break
				end
				free = off
			end
			if sign < 0 then
				wall.from = last - free
			else
				wall.to = last + free
			end
		end
	end
	return walls
end

--[[ And no further than the gate: a wall that goes on past it, as that of a passage does, belongs to the
     street from there. ]]
local function inFrontOf(walls: { Wall }, door: any, off: number, round: boolean?)
	for index = #walls, 1, -1 do
		local wall = walls[index]
		local way = WAYS[wall.way]
		local side = Vector3.new(math.abs(way.Z), 0, math.abs(way.X))
		local function out(along: number): boolean
			return (way * wall.at + side * along - door.at):Dot(door.inward) < off
		end
		-- And not the front of the house, seen from between it and a gate that hangs before it.
		if round and way:Dot(door.inward) > 0.7 and (way * wall.at - door.at):Dot(door.inward) < BEFORE then
			table.remove(walls, index)
			continue
		end
		while wall.to > wall.from and out(wall.from) do
			wall.from += 0.1
		end
		while wall.to > wall.from and out(wall.to) do
			wall.to -= 0.1
		end
		if wall.to - wall.from < 0.5 then
			table.remove(walls, index)
		end
	end
end

-- ── the whole ───────────────────────────────────────────────────────────────

--[[ The room, or nil and why there is none. ]]
function RoomMeasure.measure(ask: Ask): (Room?, string?)
	local plane = planeOf(ask.gate)
	local past = notTheMap(ask.root, ask.things)
	if ask.gate then
		table.insert(past, ask.gate)
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.IgnoreWater = true
	params.FilterDescendantsInstances = past
	local env: any = {
		params = params,
		past = past,
		plane = plane,
		pause = ask.pause,
		model = ask.room,
		frame = CFrame.identity,
	}

	--[[ Where to begin: where the loot lies, and a few steps behind the gate on both of its sides, for what
	     may stand on a table or not be there. ]]
	local begins: { Vector3 } = {}
	for _, thing in ask.things do
		local at = boundsOf(thing)
		if at then
			table.insert(begins, at.Position)
		end
	end
	if plane then
		local middle = boundsOf(ask.room)
		local toward = if begins[1] then begins[1] elseif middle then middle.Position else plane.at
		local side = if (toward - plane.at):Dot(plane.normal) < 0 then -1 else 1
		for _, off in { 4, 8, -4 } do
			table.insert(begins, plane.at + plane.normal * side * off)
		end
	end
	if #begins == 0 then
		return nil, "there is neither a gate nor anything lying in it"
	end

	local why = "there is no level floor in it"
	for _, begin in begins do
		local down = look(env, begin + UP * 1.5, UP * -14)
		if not down or down.Normal.Y < 0.9 then
			continue
		end
		local over = look(env, down.Position + UP * 0.3, UP * 5)
		local eye = down.Position + UP * (if over then over.Distance * 0.6 + 0.3 else 3.5)
		local turn = turnOf(env, eye)
		if not turn then
			why = "there are no walls round it"
			continue
		end
		env.frame = CFrame.new(down.Position) * CFrame.Angles(0, turn, 0)
		even(env, eye.Y - down.Position.Y)
		env.round = false
		local cells, list, ways = walk(env, plane == nil)
		if not cells and plane ~= nil then
			cells, list, ways = walk(env, true)
		end
		if not cells then
			why = if #list > MOST_CELLS
				then string.format(
					"it has no end, or is bigger than the %d studs of floor that can be measured under one roof",
					MOST_INSIDE
				)
				else why
			continue
		elseif #list < LEAST_CELLS then
			why = string.format("there are only %d studs of floor to stand on", #list)
			continue
		end
		roomRound(cells, list)

		local low, high = Vector3.one * math.huge, Vector3.one * -math.huge
		local heights: { number } = {}
		for _, cell in list do
			local at = Vector3.new(cell.ix, cell.floor, cell.iz)
			low, high = low:Min(at), high:Max(at)
			table.insert(heights, if cell.ceiling then cell.ceiling - cell.floor else math.huge)
		end
		table.sort(heights)
		local ceiling = heights[math.ceil(#heights / 2)]

		local door = nil
		if plane then
			local at = env.frame:PointToObjectSpace(plane.at)
			local inward = flat(env.frame:VectorToObjectSpace(plane.normal)) :: Vector3
			local middle = (low + high) / 2
			-- Inward is where the walk came from, when it came to the gate at all. Else where the room is.
			local from = Vector3.zero
			for _, way in ways do
				from += way / #ways
			end
			local near = cells[key(math.round(at.X + inward.X * 2), math.round(at.Z + inward.Z * 2))]
			local far = cells[key(math.round(at.X - inward.X * 2), math.round(at.Z - inward.Z * 2))]
			if (far and not near) or ((far == nil) == (near == nil) and (middle - at):Dot(inward) < 0) then
				inward = -inward
			end
			door = { at = Vector3.new(at.X, 0, at.Z), inward = inward, wide = plane.wide, met = #ways > 0 }
		elseif #ways > 0 then
			local at = Vector3.zero
			for _, way in ways do
				at += way / #ways
			end
			local inward, best = WAYS[1], -math.huge
			local middle = (low + high) / 2
			for _, way in WAYS do
				local much = (middle - at):Dot(way) / math.max((high - low):Dot(way:Abs()), 1)
				if much > best then
					inward, best = way, much
				end
			end
			local wide = 1
			for _, way in ways do
				local off = way - at
				wide = math.max(wide, math.abs(off:Dot(Vector3.new(inward.Z, 0, inward.X))) * 2 + 1)
			end
			door = { at = Vector3.new(at.X, 0, at.Z), inward = inward, wide = wide, met = true }
		end
		if not door or not door.met then
			why = "one does not get from the loot to its gate"
			continue
		end

		local walls = wallsOf(env, cells, list)
		inFrontOf(walls, door, if plane then plane.thick / 2 + 0.15 else 0.2, env.round)
		low -= Vector3.new(0.5, 0, 0.5)
		high += Vector3.new(0.5, 0, 0.5)
		for _, wall in walls do
			local at = WAYS[wall.way] * wall.at
			low, high = low:Min(at + UP * low.Y), high:Max(at + UP * low.Y)
		end

		local overlap = OverlapParams.new()
		overlap.FilterType = Enum.RaycastFilterType.Exclude
		overlap.FilterDescendantsInstances = past
		return {
			frame = env.frame,
			cells = cells,
			list = list,
			walls = walls,
			sills = if #list > MOST_CELLS then sillsOf(env, cells, list) else {},
			ceiling = if ceiling < math.huge then ceiling else nil,
			low = low,
			high = high,
			door = door,
			params = params,
			overlap = overlap,
			pause = ask.pause,
			past = past,
		} :: any,
			nil
	end
	return nil, why
end

-- ── whether something is in the way ─────────────────────────────────────────

--[[ Whether the block `part` and the box between `low` and `high` of `frame` really meet: both are asked
     along each other's sides. ]]
local function meet(frame: CFrame, low: Vector3, high: Vector3, part: BasePart): boolean
	local own = frame:ToObjectSpace(part.CFrame)
	local half, other = (high - low) / 2, part.Size / 2
	local off = own.Position - (low + high) / 2
	local a, b, c = own.XVector, own.YVector, own.ZVector
	local reach = a:Abs() * other.X + b:Abs() * other.Y + c:Abs() * other.Z
	if
		math.abs(off.X) >= half.X + reach.X
		or math.abs(off.Y) >= half.Y + reach.Y
		or math.abs(off.Z) >= half.Z + reach.Z
	then
		return false
	end
	for index, axis in { a, b, c } do
		local mine = if index == 1 then other.X elseif index == 2 then other.Y else other.Z
		if math.abs(off:Dot(axis)) >= mine + half:Dot(axis:Abs()) then
			return false
		end
	end
	return true
end

--[[ Whether nothing of the map is between `low` and `high`, in the room's frame. By the boxes of its parts, and
     for what is a mesh or a union the size of a house by looks through it, both ways: its box says nothing
     about where it is. ]]
function RoomMeasure.isClear(room: any, low: Vector3, high: Vector3): boolean
	local frame: CFrame = room.frame
	local size = high - low
	local doubt = false
	-- (What is flat, a sign, comes with no thickness or with less than none: nobody knows what the engine says to that.)
	local asked = size:Max(Vector3.one * 0.05)
	room.pause()
	for _, part in Workspace:GetPartBoundsInBox(frame * CFrame.new((low + high) / 2), asked, room.overlap) do
		if part:IsA("Terrain") then
			doubt = true
			continue
		elseif not part.CanCollide and part.Transparency >= UNSEEN then
			continue
		end
		local most = math.max(part.Size.X, part.Size.Y, part.Size.Z)
		local block = part:IsA("Part") and (part :: Part).Shape == Enum.PartType.Block
		if block or most <= SMALL then
			if meet(frame, low, high, part) then
				return false
			end
		else
			doubt = true
		end
	end
	if not doubt then
		return true
	end
	local y = { low.Y + size.Y * 0.1, low.Y + size.Y * 0.5, low.Y + size.Y * 0.9 }
	for _, share in { 0.08, 0.36, 0.64, 0.92 } do
		for _, up in y do
			for _, line in
				{
					{ Vector3.new(low.X, up, low.Z + size.Z * share), Vector3.new(size.X, 0, 0) },
					{ Vector3.new(low.X + size.X * share, up, low.Z), Vector3.new(0, 0, size.Z) },
				}
			do
				local from, way = frame:PointToWorldSpace(line[1]), frame:VectorToWorldSpace(line[2])
				if look(room, from, way) or look(room, from + way, -way) then
					return false
				end
			end
		end
	end
	return true
end

--[[ How high the floor is at a place of the room, or nil where there is none. ]]
function RoomMeasure.floorAt(room: any, x: number, z: number, near: number?): number?
	local over = Vector3.new(x, (near or 0) + FLOOR_FROM, z)
	local hit = look(room, room.frame:PointToWorldSpace(over), UP * -FLOOR_DOWN)
	return if hit and hit.Normal.Y > 0.9 then room.frame:PointToObjectSpace(hit.Position).Y else nil
end

--[[ Whether a ramp begins at a place: floor one can walk up, and nothing can stand on. ]]
function RoomMeasure.isRamp(room: any, x: number, z: number, near: number): boolean
	local hit =
		look(room, room.frame:PointToWorldSpace(Vector3.new(x, near + FLOOR_FROM, z)), UP * -FLOOR_DOWN)
	return hit ~= nil and hit.Normal.Y <= 0.9 and hit.Normal.Y > 0.3 and hit.Instance.CanCollide
end

--[[ And the ceiling over it, or nil. ]]
function RoomMeasure.ceilingAt(room: any, x: number, z: number, from: number?): number?
	local under = Vector3.new(x, from or 3, z)
	local hit = look(room, room.frame:PointToWorldSpace(under), UP * LOOK_UP)
	return if hit then room.frame:PointToObjectSpace(hit.Position).Y else nil
end

--[[ Whether one sees from `a` to `b`, both in the room's frame, past what the map has there. ]]
function RoomMeasure.sees(room: any, a: Vector3, b: Vector3): boolean
	local from = room.frame:PointToWorldSpace(a)
	return look(room, from, room.frame:PointToWorldSpace(b) - from) == nil
end

return RoomMeasure
