--!nonstrict
--[[
	RedCross — finds red crosses in a map and paints them, before anybody sees the map.

	── WHY ─────────────────────────────────────────────────────────────────────
	A red cross on a light ground is not a picture for "medicine". It is the emblem of the Red
	Cross, and the law of nearly every country keeps it for ambulances and field hospitals in a
	war, so that nobody shoots at them. It may not be in a game or in its ads. A white cross on
	green is the sign for first aid, and everybody may use that one.

	So a red cross in a map becomes WHITE where what is behind it is dark, and GREEN where that is
	light. Only in the running game, which plays on a copy: the map in ServerStorage stays as it
	was built.

	── HOW ONE IS KNOWN ────────────────────────────────────────────────────────
	By its shape and by nothing else, because a cross can be two bars, a long one and two short
	ones, five squares, or one union or mesh, and its parts can have any name. What is red, solid
	and flat is laid into the plane it lies in, and what those parts cover together is held against
	a plus: a middle, four arms of about one length and one width, four free corners.

	The arms have to run up and across. A red X on a door is what a zombie game has red paint for,
	and no emblem: it stays. On a floor or a flat roof there is no up, and any way counts.

	A union or a mesh does not say what shape it is. Rays against that one part do, once the map
	is in the Workspace; one whose collision is a plain box or a hull hides it even from them, and is
	only taken for a cross when it is called one.

	A picture nobody can read by script. The ones that are known go into PictureConfig.Emblems,
	and studio-scripts/CheckCrosses.lua lists the ones worth looking at.

		local found, unsure = RedCross.look(root)      -- changes nothing
		local count = RedCross.clear(root, "Clinton")  -- paints them, and says so in the Output
]]

local Workspace = game:GetService("Workspace")

local RedCross = {}

local WHITE = Color3.fromRGB(255, 255, 255)
local GREEN = Color3.fromRGB(0, 128, 76)
RedCross.White, RedCross.Green = WHITE, GREEN

--[[ What red is: bright enough, strong enough, and within twelve degrees of pure red. ]]
local RED_BRIGHT = 0.4
local RED_STRONG = 0.55
local RED_ASIDE = 12 / 60

-- More see-through than this is no paint.
local CLEAR = 0.5
-- From the middle to the end of an arm, in studs. A roof's is some ten.
local LEAST, MOST = 0.1, 60
-- How deep a flat thing may be, for its shorter side. A cube in a row of cubes still counts.
local FLAT = 1.1
-- The same for one union or mesh, for the whole of it.
local FLAT_WHOLE = 0.5
-- How much one arm may be longer than another, and how much broader.
local ARM_RATIO = 1.35
local WIDTH_RATIO = 1.7
-- Half an arm's width, for its length: a thinner plus is two wires, a fatter one a square.
local THIN, FAT = 0.12, 0.6
-- Things this far apart still belong together: signs are built with a hair between their pieces.
local GAP = 0.06
-- More touching red parts than this are a wall, a roof or a lattice.
local CROWD = 24
-- And so many red unions and meshes that are not flat are felt over with rays, some eighty for each.
local MOST_FELT = 150
-- How well the arms have to run with the surface's up (25 degrees), and what is level (15).
local UPRIGHT = math.cos(math.rad(25))
local LEVEL = math.cos(math.rad(15))

local AXES = { Vector3.xAxis, Vector3.yAxis, Vector3.zAxis }
local SHAPED = { UnionOperation = true, IntersectOperation = true, PartOperation = true, MeshPart = true }
-- What a plus is written with, on a sign that is a text.
local PLUSES = { ["+"] = true, ["＋"] = true, ["✚"] = true, ["✙"] = true, ["➕"] = true }

function RedCross.isRed(color: Color3): boolean
	local r, g, b = color.R, color.G, color.B
	local low = math.min(g, b)
	return r >= RED_BRIGHT and low <= r * (1 - RED_STRONG) and math.abs(g - b) <= RED_ASIDE * (r - low)
end
local isRed = RedCross.isRed

-- ── the shape ───────────────────────────────────────────────────────────────

type Covers = (x: number, y: number) -> boolean

--[[ How far the red goes on from a point, along a line. Past `most` it is no arm any more. ]]
local function walk(covers: Covers, x: number, y: number, dx: number, dy: number, most: number): number
	local step = most / 40
	local far = 0
	while covers(x + dx * (far + step), y + dy * (far + step)) do
		far += step
		if far >= most then
			return math.huge
		end
	end
	local low, high = far, far + step
	for _ = 1, 5 do
		local middle = (low + high) / 2
		if covers(x + dx * middle, y + dy * middle) then
			low = middle
		else
			high = middle
		end
	end
	return low
end

--[[
	Whether what is red round (x, y) is a plus whose arms run along (ax, ay) and across it. Answers
	its middle, an arm's length and half its width.

	The arms first, which is quick and turns nearly everything away: a bar has two, a T three, and a
	lattice's go on. Then all of the square round it, against a plus drawn with those numbers.
]]
local function plus(covers: Covers, x: number, y: number, ax: number, ay: number, most: number): { number }?
	if not covers(x, y) then
		return nil
	end
	local bx, by = -ay, ax
	local east, west = walk(covers, x, y, ax, ay, most), walk(covers, x, y, -ax, -ay, most)
	local north, south = walk(covers, x, y, bx, by, most), walk(covers, x, y, -bx, -by, most)
	local long, tall = (east + west) / 2, (north + south) / 2
	local short = math.min(long, tall)
	if short < LEAST or math.max(long, tall) > MOST or math.max(long, tall) > short * ARM_RATIO then
		return nil
	end
	-- The middle of what was found, and not of the part the search began at.
	local aside, up = (east - west) / 2, (north - south) / 2
	x, y = x + ax * aside + bx * up, y + ay * aside + by * up

	local least, broadest, sum = math.huge, 0, 0
	for arm = 1, 4 do
		local dx, dy = if arm <= 2 then ax else bx, if arm <= 2 then ay else by
		local out = (if arm <= 2 then long else tall) * (if arm % 2 == 1 then 0.75 else -0.75)
		local px, py = x + dx * out, y + dy * out
		if not covers(px, py) then
			return nil
		end
		for side = -1, 1, 2 do
			local half = walk(covers, px, py, -dy * side, dx * side, most)
			least, broadest, sum = math.min(least, half), math.max(broadest, half), sum + half
		end
	end
	local half = sum / 8
	if half < THIN * short or half > FAT * short or broadest > least * WIDTH_RATIO then
		return nil
	end

	local wrong, seen = 0, 0
	for row = -7, 7 do
		for column = -7, 7 do
			local p, q = column / 7.5 * long, row / 7.5 * tall
			local off, over = math.abs(p) - half, math.abs(q) - half
			local wanted = off <= 0 or over <= 0
			-- Right on an edge it may be either.
			if math.abs(math.min(off, over)) < 0.05 * short then
				continue
			end
			seen += 1
			if covers(x + ax * p + bx * q, y + ay * p + by * q) ~= wanted then
				wrong += 1
			end
		end
	end
	if wrong > 0.05 * seen then
		return nil
	end
	return { x, y, (long + tall) / 2, half }
end

--[[ Whether arms along `along` and `across` stand upright on a surface that looks along `normal`. ]]
local function upright(normal: Vector3, along: Vector3, across: Vector3): boolean
	if math.abs(normal.Y) >= LEVEL then
		return true
	end
	local up = (Vector3.yAxis - normal * normal.Y).Unit
	return math.max(math.abs(along:Dot(up)), math.abs(across:Dot(up))) >= UPRIGHT
end

-- ── what is flat and red ────────────────────────────────────────────────────

export type Cross = {
	parts: { BasePart },
	-- Its middle, the way it looks, an arm's way, and the arm's length and half width.
	at: Vector3,
	normal: Vector3,
	along: Vector3,
	reach: number,
	half: number,
	-- Half of how deep it is.
	deep: number,
}

--[[ A block's size and middle as they are drawn: a mesh in it can make it larger or move it. Nil
     when the mesh is a shape of its own. ]]
local function drawn(part: BasePart): (Vector3?, CFrame?)
	local mesh = part:FindFirstChildWhichIsA("DataModelMesh")
	if not mesh then
		return part.Size, part.CFrame
	end
	if
		mesh:IsA("BlockMesh")
		or (
			mesh:IsA("SpecialMesh")
			and (mesh.MeshType == Enum.MeshType.Brick or mesh.MeshType == Enum.MeshType.Torso)
		)
	then
		return part.Size * mesh.Scale, part.CFrame * CFrame.new(mesh.Offset)
	end
	return nil, nil
end

local function isShaped(part: BasePart): boolean
	return SHAPED[part.ClassName] == true
end

--[[ Rays onto one part and nothing else, through its flat side: whether there is any of it at a
     point of that side. `frame` has the side's two ways as X and Y, and looks out along Z. ]]
local function rays(part: BasePart, frame: CFrame, deep: number): Covers
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { part }
	local way = frame.ZVector * -(2 * deep + 0.4)
	return function(x: number, y: number): boolean
		return Workspace:Raycast(frame * Vector3.new(x, y, deep + 0.2), way, params) ~= nil
	end
end

--[[ `look` with the part open to rays: a decoration often has that switched off. One that cannot be
     felt over is none, so that it does not keep the rest of the map from being looked at. ]]
local function opened(part: BasePart, look: () -> any): any
	local shut = not part.CanQuery
	if shut then
		part.CanQuery = true
	end
	local ok, answer = pcall(look)
	if shut then
		part.CanQuery = false
	end
	return if ok then answer else nil
end

--[[ Whether rays can see this one's shape at all. ]]
local function hidesShape(part: BasePart): boolean
	local ok, fidelity = pcall(function()
		return (part :: any).CollisionFidelity
	end)
	return ok and (fidelity == Enum.CollisionFidelity.Box or fidelity == Enum.CollisionFidelity.Hull)
end

--[[ "Cross", "RedCross", "cross 2", and not a crosswalk, a crossbar or the Crossroads. ]]
local function calledCross(part: Instance): boolean
	for _, name in { part.Name, if part.Parent then part.Parent.Name else "" } do
		local lower = string.lower(name)
		if string.find(lower, "cross%A") or string.find(lower, "cross$") then
			return true
		end
	end
	return false
end

--[[ One union or mesh that may be a cross by itself: about as wide as high, and flat. Answers its
     flat side's frame, half of its two sides, and half its depth. ]]
local function flatSide(part: BasePart): (CFrame?, number, number, number)
	local size, frame = part.Size, part.CFrame
	local thin = if size.X <= size.Y and size.X <= size.Z then 1 elseif size.Y <= size.Z then 2 else 3
	local first, second = AXES[thin % 3 + 1], AXES[(thin + 1) % 3 + 1]
	local wide, high, deep =
		math.abs(size:Dot(first)), math.abs(size:Dot(second)), math.abs(size:Dot(AXES[thin]))
	local short = math.min(wide, high)
	if deep > FLAT_WHOLE * short or math.max(wide, high) > ARM_RATIO * short or short < 2 * LEAST then
		return nil, 0, 0, 0
	end
	return frame * CFrame.fromMatrix(Vector3.zero, first, second, AXES[thin]), wide / 2, high / 2, deep / 2
end

--[[ One union or mesh, by rays: its arms along its own sides, or from corner to corner of them. ]]
local function shapeOf(part: BasePart, frame: CFrame, wide: number, high: number, deep: number): Cross?
	local covers = rays(part, frame, deep)
	if not covers(0, 0) then
		return nil
	end
	-- Eight rays say whether it is worth the rest: a plus along the sides has no corners.
	local corners, sides = 0, 0
	for _, way in { 1, -1 } do
		corners += (if covers(wide * 0.88 * way, high * 0.88 * way) then 1 else 0) + (if covers(
				wide * 0.88 * way,
				high * -0.88 * way
			)
			then 1
			else 0)
		sides += (if covers(wide * 0.88 * way, 0) then 1 else 0) + (if covers(0, high * 0.88 * way)
			then 1
			else 0)
	end
	local ax, ay = 1, 0
	if sides == 0 then
		-- Corner to corner, for a cross that was drawn as an X and then turned.
		ax, ay = math.sqrt(0.5), math.sqrt(0.5)
	elseif sides < 4 or corners > 0 then
		return nil
	end
	local found = plus(covers, 0, 0, ax, ay, 1.6 * math.max(wide, high))
	if not found then
		return nil
	end
	local along = frame.XVector * ax + frame.YVector * ay
	local normal = frame.ZVector
	if not upright(normal, along, normal:Cross(along)) then
		return nil
	end
	return {
		parts = { part },
		at = frame * Vector3.new(found[1], found[2], 0),
		normal = normal,
		along = along,
		reach = found[3],
		half = found[4],
		deep = deep,
	}
end

--[[
	One union or mesh that is not flat, and may have crosses all the same: the ones on both slopes of
	a tent, or on both sides of a van, made one piece. Rays from three sides say which ways it looks
	and where; each of those faces is then felt over like a flat one. It has to be crosses for the
	most part, because the paint goes on all of it.
]]
local function bentShape(part: BasePart): { Cross }?
	local size, frame = part.Size, part.CFrame
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { part }

	local function hitsFrom(index: number, count: number): { RaycastResult }
		local way, first, second = AXES[index], AXES[index % 3 + 1], AXES[(index + 1) % 3 + 1]
		local deep, wide, high = size:Dot(way), size:Dot(first), size:Dot(second)
		local hits = {}
		for i = 1, count do
			for j = 1, count do
				local at = way * (deep / 2 + 0.2)
					+ first * (((i - 0.5) / count - 0.5) * wide)
					+ second * (((j - 0.5) / count - 0.5) * high)
				local hit =
					Workspace:Raycast(frame * at, frame:VectorToWorldSpace(way) * -(deep + 0.4), params)
				if hit then
					table.insert(hits, hit)
				end
			end
		end
		return hits
	end

	for index = 1, 3 do
		-- Five by five first. A cross has much of nothing round it, and a car or a roof has not.
		local few = #hitsFrom(index, 5)
		if few < 3 or few > 17 then
			continue
		end
		local hits = hitsFrom(index, 16)
		local faces: { { normal: Vector3, sum: Vector3, count: number } } = {}
		for _, hit in hits do
			local mine = nil
			for _, face in faces do
				if face.normal:Dot(hit.Normal) > 0.98 then
					mine = face
					break
				end
			end
			if not mine then
				mine = { normal = hit.Normal, sum = Vector3.zero, count = 0 }
				table.insert(faces, mine)
			end
			mine.sum += hit.Position
			mine.count += 1
		end

		local crosses: { Cross } = {}
		local covered = 0
		for _, face in faces do
			if face.count < 12 then
				continue
			end
			local normal, at = face.normal, face.sum / face.count
			for _, way in { Vector3.yAxis, frame.XVector, frame.YVector, frame.ZVector } do
				local along = way - normal * way:Dot(normal)
				if along.Magnitude < 0.3 then
					continue
				end
				along = along.Unit
				local across = normal:Cross(along)
				if not upright(normal, along, across) then
					continue
				end
				local found = plus(function(x, y)
					local from = at + along * x + across * y + normal * 0.1
					return Workspace:Raycast(from, normal * -0.2, params) ~= nil
				end, 0, 0, 1, 0, size.Magnitude)
				if found then
					covered += face.count
					table.insert(crosses, {
						parts = { part },
						at = at + along * found[1] + across * found[2],
						normal = normal,
						along = along,
						reach = found[3],
						half = found[4],
						deep = 0.05,
					})
					break
				end
			end
		end
		if #crosses > 0 and covered >= 0.8 * #hits then
			return crosses
		end
	end
	return nil
end

--[[ A flat side of a red part, in the plane of everything that looks the same way: where along the
     normal, its middle in the plane, which way its first side runs, and half of each side. ]]
type Side = {
	part: BasePart,
	depth: number,
	deep: number,
	x: number,
	y: number,
	ax: number,
	ay: number,
	wide: number,
	high: number,
	-- How far it reaches from its middle along the plane's own two ways.
	overX: number,
	overY: number,
	cluster: number,
}
type Plane = { normal: Vector3, first: Vector3, second: Vector3, sides: { Side } }

--[[ The same number for two normals that are the same but for the last digits. The odd bit added keeps
     the usual ones (0, 1, a half, the root of a half) away from where the rounding turns over. ]]
local function planeKey(normal: Vector3): number
	return (math.floor(normal.X * 97 + 0.87) * 1000 + math.floor(normal.Y * 97 + 0.87)) * 1000
		+ math.floor(normal.Z * 97 + 0.87)
end

local function addSides(planes: { [number]: Plane }, part: BasePart)
	local size, frame = drawn(part)
	if not size or not frame then
		return
	end
	for index = 1, 3 do
		local thin, first, second = AXES[index], AXES[index % 3 + 1], AXES[(index + 1) % 3 + 1]
		local deep, wide, high = size:Dot(thin), size:Dot(first), size:Dot(second)
		if deep > FLAT * math.min(wide, high) or math.max(wide, high) > 2 * MOST then
			continue
		end
		local normal = frame:VectorToWorldSpace(thin)
		-- One way for both sides of a sheet.
		if
			normal.Y < -0.01 or (normal.Y < 0.01 and (normal.X < -0.01 or (normal.X < 0.01 and normal.Z < 0)))
		then
			normal = -normal
		end
		local key = planeKey(normal)
		local along = frame:VectorToWorldSpace(first)
		local plane = planes[key]
		if not plane then
			plane = { normal = normal, first = along, second = normal:Cross(along), sides = {} }
			planes[key] = plane
		end
		local at = frame.Position
		local ax, ay = along:Dot(plane.first), along:Dot(plane.second)
		table.insert(plane.sides, {
			part = part,
			depth = at:Dot(plane.normal),
			deep = deep / 2,
			x = at:Dot(plane.first),
			y = at:Dot(plane.second),
			ax = ax,
			ay = ay,
			wide = wide / 2,
			high = high / 2,
			overX = math.abs(ax) * wide / 2 + math.abs(ay) * high / 2,
			overY = math.abs(ay) * wide / 2 + math.abs(ax) * high / 2,
			cluster = 0,
		})
	end
end

--[[ The red parts of one plane that touch each other, as lists. ]]
local function clustersOf(sides: { Side }): { { Side } }
	table.sort(sides, function(a, b)
		return a.depth - a.deep < b.depth - b.deep
	end)
	local clusters: { { Side } } = {}

	local function layer(from: number, to: number)
		if from == to then
			return
		end
		local flat = table.move(sides, from, to, 1, {})
		table.sort(flat, function(a, b)
			return a.x - a.overX < b.x - b.overX
		end)
		for index, side in flat do
			side.cluster = index
		end
		local function rootOf(index: number): number
			while flat[index].cluster ~= index do
				flat[index].cluster = flat[flat[index].cluster].cluster
				index = flat[index].cluster
			end
			return index
		end
		--[[ In strips as high as two of them are, so that a wall of three thousand red bricks does not
		     hold every one against every other. A long bar is in each strip it goes through. ]]
		local sum = 0
		for _, side in flat do
			sum += side.overY
		end
		local strip = math.max(4 * sum / #flat, 0.5)
		local strips: { [number]: { number } } = {}
		for index, side in flat do
			local first = math.floor((side.y - side.overY - GAP) / strip)
			for at = first, math.floor((side.y + side.overY) / strip) do
				local list = strips[at]
				if not list then
					list = {}
					strips[at] = list
				end
				table.insert(list, index)
			end
		end
		for _, list in strips do
			for place, i in list do
				local a = flat[i]
				local last = a.x + a.overX + GAP
				for other = place + 1, #list do
					local j = list[other]
					local b = flat[j]
					if b.x - b.overX > last then
						break
					end
					if
						math.abs(a.y - b.y) <= a.overY + b.overY + GAP
						and math.abs(a.depth - b.depth) <= a.deep + b.deep + GAP
					then
						flat[rootOf(j)].cluster = rootOf(i)
					end
				end
			end
		end
		local lists: { [number]: { Side } } = {}
		for index, side in flat do
			local root = rootOf(index)
			local list = lists[root]
			if not list then
				list = {}
				lists[root] = list
				table.insert(clusters, list)
			end
			table.insert(list, side)
		end
	end

	local from, reach = 1, -math.huge
	for index, side in sides do
		if side.depth - side.deep > reach + GAP and index > 1 then
			layer(from, index - 1)
			from = index
		end
		reach = math.max(reach, side.depth + side.deep)
	end
	if #sides > 0 then
		layer(from, #sides)
	end
	return clusters
end

--[[ Whether a handful of touching red parts are a cross together. ]]
local function crossOf(plane: Plane, cluster: { Side }, live: boolean): Cross?
	if #cluster < 2 or #cluster > CROWD then
		return nil
	end
	local left, right, low, high = math.huge, -math.huge, math.huge, -math.huge
	for _, side in cluster do
		left, right = math.min(left, side.x - side.overX), math.max(right, side.x + side.overX)
		low, high = math.min(low, side.y - side.overY), math.max(high, side.y + side.overY)
	end
	local most = math.max(right - left, high - low) * 0.75
	if most < LEAST or most > 3 * MOST then
		return nil
	end
	-- A hair more than each covers, so that the gaps between them close.
	local more = math.min(GAP / 2, most * 0.02)

	local shapes: { [Side]: Covers } = {}
	local function reds(x: number, y: number): boolean
		for _, side in cluster do
			local dx, dy = x - side.x, y - side.y
			local p, q = dx * side.ax + dy * side.ay, dy * side.ax - dx * side.ay
			if math.abs(p) <= side.wide + more and math.abs(q) <= side.high + more then
				local shape = shapes[side]
				if not shape or shape(p, q) then
					return true
				end
			end
		end
		return false
	end

	local function try(x: number, y: number, ax: number, ay: number): { number }?
		local along = plane.first * ax + plane.second * ay
		return if upright(plane.normal, along, plane.normal:Cross(along))
			then plus(reds, x, y, ax, ay, most)
			else nil
	end

	local function search(): ({ number }?, Side?)
		-- From the middle of each: the long bar of a cross, or the middle one of five squares.
		for _, side in cluster do
			local found = try(side.x, side.y, side.ax, side.ay)
			if found then
				return found, side
			end
		end
		-- And from where two of them cross, when neither lies in the middle of the other.
		for i, a in cluster do
			for j = i + 1, #cluster do
				local b = cluster[j]
				local dx, dy = b.x - a.x, b.y - a.y
				local p, q = dx * a.ax + dy * a.ay, dy * a.ax - dx * a.ay
				for _, at in { { p, 0 }, { 0, q } } do
					local x, y = a.x + at[1] * a.ax - at[2] * a.ay, a.y + at[1] * a.ay + at[2] * a.ax
					local found = try(x, y, a.ax, a.ay)
					if found then
						return found, a
					end
				end
			end
		end
		return nil, nil
	end

	local found, side = search()
	if not found or not side then
		return nil
	end

	--[[ So far a mesh counted as its box. Now that they would be a cross, ask what those are. ]]
	if live then
		local hidden: { BasePart } = {}
		for _, one in cluster do
			if isShaped(one.part) and not hidesShape(one.part) then
				local along = plane.first * one.ax + plane.second * one.ay
				local frame =
					CFrame.fromMatrix(one.part.Position, along, plane.normal:Cross(along), plane.normal)
				shapes[one] = rays(one.part, frame, one.deep)
				if not one.part.CanQuery then
					one.part.CanQuery = true
					table.insert(hidden, one.part)
				end
			end
		end
		if next(shapes) then
			local ok, again = pcall(plus, reds, found[1], found[2], side.ax, side.ay, most)
			found = if ok then again else nil
		end
		for _, part in hidden do
			part.CanQuery = false
		end
		if not found then
			return nil
		end
	end

	local x, y, reach, half = found[1], found[2], found[3], found[4]
	local parts, listed = {}, {}
	local depth, deep = 0, 0
	for _, one in cluster do
		-- All of them lie in it: its corners are free, and its arms end where the red does.
		if
			math.abs(one.x - x) <= reach * 1.1
			and math.abs(one.y - y) <= reach * 1.1
			and not listed[one.part]
		then
			listed[one.part] = true
			table.insert(parts, one.part)
			depth += one.depth
			deep = math.max(deep, one.deep)
		end
	end
	return {
		parts = parts,
		at = plane.first * x + plane.second * y + plane.normal * (depth / math.max(#parts, 1)),
		normal = plane.normal,
		along = plane.first * side.ax + plane.second * side.ay,
		reach = reach,
		half = half,
		deep = deep,
	}
end

-- ── the search ──────────────────────────────────────────────────────────────

--[[
	Every red cross under `root` out of parts, every one that is a text, and what may be one and
	cannot be told by script: a flat red union or mesh whose shape does not show. Changes nothing.

	Rays only meet what is in the Workspace, so anywhere else every flat red union and mesh about as
	wide as high is one of the unsure ones.
]]
function RedCross.look(root: Instance): ({ Cross }, { BasePart }, { TextLabel })
	local live = root:IsDescendantOf(Workspace)
	local crosses: { Cross } = {}
	local unsure: { BasePart } = {}
	local texts: { TextLabel } = {}
	local planes: { [number]: Plane } = {}
	local taken: { [BasePart]: boolean } = {}
	local felt = 0

	for _, thing in root:GetDescendants() do
		if thing:IsA("BasePart") then
			if not isRed(thing.Color) or thing.Transparency > CLEAR then
				continue
			end
			if isShaped(thing) then
				-- A picture lies over its color, and says nothing here.
				if
					thing:IsA("MeshPart")
					and (thing.TextureID ~= "" or thing:FindFirstChildOfClass("SurfaceAppearance"))
				then
					continue
				end
				local frame, wide, high, deep = flatSide(thing)
				if frame then
					if live and not hidesShape(thing) then
						local cross = opened(thing, function()
							return shapeOf(thing, frame, wide, high, deep)
						end)
						if cross then
							table.insert(crosses, cross)
							taken[thing] = true
							continue
						end
					elseif calledCross(thing) then
						table.insert(crosses, {
							parts = { thing },
							at = frame.Position,
							normal = frame.ZVector,
							along = frame.XVector,
							reach = math.min(wide, high),
							half = math.min(wide, high) / 3,
							deep = deep,
						})
						taken[thing] = true
						continue
					else
						table.insert(unsure, thing)
					end
				elseif not live or hidesShape(thing) then
					if calledCross(thing) then
						table.insert(unsure, thing)
					end
				elseif felt < MOST_FELT then
					felt += 1
					local bent = opened(thing, function()
						return bentShape(thing)
					end)
					if bent then
						table.move(bent, 1, #bent, #crosses + 1, crosses)
						taken[thing] = true
						continue
					end
				end
				addSides(planes, thing)
			elseif thing.ClassName == "Part" and (thing :: Part).Shape == Enum.PartType.Block then
				addSides(planes, thing)
			end
		elseif thing.ClassName == "TextLabel" then
			local label = thing :: TextLabel
			if PLUSES[string.match(label.Text, "^%s*(.-)%s*$") or ""] and isRed(label.TextColor3) then
				table.insert(texts, label)
			end
		end
	end

	for _, plane in planes do
		for _, cluster in clustersOf(plane.sides) do
			local cross = crossOf(plane, cluster, live)
			if cross then
				-- Five cubes lie in one plane only; but no part is painted twice.
				local fresh = false
				for _, part in cross.parts do
					fresh = fresh or not taken[part]
					taken[part] = true
				end
				if fresh then
					table.insert(crosses, cross)
				end
			end
		end
	end
	return crosses, unsure, texts
end

-- ── the paint ───────────────────────────────────────────────────────────────

local function luminance(color: Color3): number
	local function linear(value: number): number
		return if value <= 0.04045 then value / 12.92 else ((value + 0.055) / 1.055) ^ 2.4
	end
	return 0.2126 * linear(color.R) + 0.7152 * linear(color.G) + 0.0722 * linear(color.B)
end

--[[ Whichever of the two stands out more. A white cross on red is the arms of Switzerland, and no
     better than what was there, so anything reddish gets the green one as well. ]]
function RedCross.paintFor(behind: { Color3 }): Color3
	if #behind == 0 then
		return GREEN
	end
	local light = 0
	for _, color in behind do
		local hue, strong = color:ToHSV()
		if strong > 0.4 and (hue < 0.06 or hue > 0.92) then
			return GREEN
		end
		light += luminance(color)
	end
	light = light / #behind + 0.05
	return if 1.05 / light >= light / (luminance(GREEN) + 0.05) then WHITE else GREEN
end

--[[ What is behind a cross, seen through its four free corners: rays from just off either side of it,
     and the nearer thing is what it was put on. What nobody can see is looked through: a map is
     full of clear parts that keep the players in. ]]
local function behind(cross: Cross): { Color3 }
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = cross.parts
	params.IgnoreWater = true
	local across = cross.normal:Cross(cross.along)
	local off = (cross.reach + cross.half) / 2
	local far = math.max(2, cross.reach / 2)

	local function meet(from: Vector3, way: Vector3): RaycastResult?
		for _ = 1, 6 do
			local hit = Workspace:Raycast(from, way, params)
			if not hit or hit.Instance:IsA("Terrain") or hit.Instance.Transparency <= CLEAR then
				return hit
			end
			params:AddToFilter(hit.Instance)
		end
		return nil
	end

	local colors = {}
	for _, corner in { { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } } do
		local at = cross.at + cross.along * (corner[1] * off) + across * (corner[2] * off)
		local nearest: RaycastResult? = nil
		for side = -1, 1, 2 do
			local way = cross.normal * side
			local hit = meet(at + way * (cross.deep + 0.1), way * -(2 * cross.deep + 0.1 + far))
			if hit and (not nearest or hit.Distance < nearest.Distance) then
				nearest = hit
			end
		end
		if nearest then
			local thing = nearest.Instance
			table.insert(
				colors,
				if thing:IsA("Terrain") then thing:GetMaterialColor(nearest.Material) else thing.Color
			)
		end
	end
	return colors
end

--[[ What a sign's text stands on: its own ground, or the first solid one round it, or the part. ]]
local function groundOf(label: Instance): { Color3 }
	local at: Instance? = label
	while at do
		if at:IsA("GuiObject") and at.BackgroundTransparency < CLEAR then
			return { at.BackgroundColor3 }
		elseif at:IsA("BasePart") then
			return { at.Color }
		end
		at = at.Parent
	end
	return {}
end

--[[
	Paints every red cross under `root` and says so in one line. Answers how many there were.

	For a map that is in the Workspace and that nobody has seen yet (MapService.load), and before
	anything is copied out of it: the medkits on a back, on an item pad and in a hand are copies of
	the ones in the map (MapItemService), so they have been looked over with it.
]]
function RedCross.clear(root: Instance, mapId: string): number
	local crosses, _, texts = RedCross.look(root)
	local said: { string } = {}
	local count = 0

	local function note(name: string, more: number, color: Color3)
		count += 1
		if #said < 6 then
			table.insert(
				said,
				string.format(
					"%s%s (%s)",
					name,
					if more > 0 then string.format(" and %d more part(s)", more) else "",
					if color == WHITE then "white" else "green"
				)
			)
		end
	end

	for _, cross in crosses do
		local ground = behind(cross)
		local covered = 0
		for _, color in ground do
			covered += if isRed(color) then 1 else 0
		end
		if covered > 0 and covered == #ground then
			-- Red on red: nobody can make one out, and paint would.
			continue
		end
		local color = RedCross.paintFor(ground)
		for _, part in cross.parts do
			if part:IsA("PartOperation") then
				part.UsePartColor = true
			end
			part.Color = color
		end
		note(cross.parts[1]:GetFullName(), #cross.parts - 1, color)
	end
	for _, label in texts do
		local color = RedCross.paintFor(groundOf(label))
		label.TextColor3 = color
		note(label:GetFullName(), 0, color)
	end

	if count > 0 then
		print(
			string.format(
				"[RedCross] %d red cross(es) in %s painted over, for this game only: %s%s",
				count,
				mapId,
				table.concat(said, ", "),
				if count > #said then string.format(", and %d more", count - #said) else ""
			)
		)
	end
	return count
end

return RedCross
