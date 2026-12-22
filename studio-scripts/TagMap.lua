--[[
	TagMap — paste into the Roblox Studio COMMAND BAR and press Enter.

	Your maps are currently untagged, which means the whole level system is
	running on fallbacks: the Director cannot tell what is ahead of the team, so
	it spawns purely by distance from whoever it can see; items scatter instead of
	stocking the route; and survivors spawn in a ring at whatever the fallback
	decides rather than where you want a round to start.

	This works the tags out from the geometry itself. It rasterises the map's
	floor with downward rays, keeps the cells a person could actually stand in,
	finds the largest connected walkable region, and then measures the LONGEST
	route across it. That route is the level's spine — for a street map it lands
	on the street — and everything else is placed relative to it:

	    FL_FlowNode      a chain along that route, numbered with FL_Order
	    FL_SurvivorSpawn four spots at one end of it
	    FL_SpawnNode     cells off to the sides, evenly along it, where a horde
	                     comes from
	    FL_ItemSpawn     four round the survivor spawns, then the rest evenly
	                     along the whole of it, offset from the middle

	Everything goes on the ground that region is made of, so never on a roof or a
	treetop, which have standing room too but nobody can walk to.

	── A MAP UNDER ONE BIG ROOF ────────────────────────────────────────────────
	There the largest open floor of all is the top of the ceiling, and nothing in
	the geometry says otherwise. The names do: whatever the map calls Roof, Ceiling
	or Wall (MapConfig.NeverStandOn, the names nothing is ever spawned on) is looked
	underneath, and down there a wall between two spots keeps them apart. When the
	ground this found is still well over every SpawnLocation in the map it says so
	in yellow: name that part Ceiling, or the model it is in, and run it again.

	Everything it creates goes in one folder called FL_Nodes inside the map, and
	re-running deletes the previous folder first — so it is safe to run twice,
	and deleting that one folder undoes it completely. It does not touch, move or
	modify a single part of your build.

	It is a starting point, not a level designer. Look at where the flow nodes
	landed and drag them; the numbers in FL_Order are what decides the order, not
	the positions, so moving one never breaks the chain.

	── HOW TO USE ──────────────────────────────────────────────────────────────
	Paste and press Enter. It does every map in ServerStorage.Maps (and any of
	them still sitting in Workspace). To do one map only, change MAP_FILTER
	below to its name, e.g. local MAP_FILTER = "Clinton".
]]

local MAP_FILTER = nil -- nil = every map; or a name like "Clinton"

--[[ Which end of the route the round starts at — where the survivor spawns go
     and where FL_Order 1 sits. The script cannot know which end of a street you
     meant to be the beginning, so it picks the corner nearest the world origin
     and prints both endpoints. If the team starts at the wrong end, set this to
     true and run it again. ]]
local REVERSE_ROUTE = false

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local ChangeHistoryService = game:GetService("ChangeHistoryService")
local Workspace = game:GetService("Workspace")

-- ── tuning ──────────────────────────────────────────────────────────────────

-- Grid pitch in studs. Smaller finds narrower alleys and costs more rays; 6 is
-- about a doorway's width, which is the smallest gap worth pathing through.
local CELL = 6

-- Clear space needed above a floor point for it to count as standing room. A
-- character is 5 studs tall, so this also rejects the top of a low wall.
local HEADROOM = 7

-- The biggest height difference two neighbouring cells can have and still be
-- connected. About a staircase step; above this they are a wall or a ledge, and
-- the flood fill must not walk up the side of a building.
local STEP = 4

-- Rays start this far above the map's ceiling and run to this far below its
-- floor, so a map on a hill is covered end to end.
local RAY_PAD = 40

-- Indoors (see underRoof): the knee and the chest of whoever walks from one cell
-- to the next, and how far from a wall an item has to be to be clear of it.
local KNEE, CHEST = 1.5, 3.5
local ELBOW = 3

-- The ground is this far over the map's own spawns, all of them: it is their roof.
local OVERHEAD = 8

-- How many cells the grid may be on its longest side. A cap, not a target: a
-- huge map gets a coarser pitch rather than a hundred thousand raycasts.
local MAX_CELLS = 180

local FLOW_SPACING = 42 -- studs between flow nodes along the route
local FLOW_MIN = 4 -- refuse to write a spline shorter than this
local SURVIVOR_SPAWNS = 4
local SPAWN_NODES = 16 -- infected spawn points
local ITEM_SPAWNS = 18 -- along the route, on top of the ones at the start

--[[ Item spawns round the survivor spawns, so a team has something to pick up
     where it starts and a survivor who comes back there has something too: no
     nearer than NEAREST to any spot a survivor stands on, no further than
     FURTHEST from the first of them, and APART from each other. The numbers are
     DirectorConfig.ItemPlacement.SpawnPads', by which the game lays some of its
     own, every time it loads, on a map with too few near there. ]]
local START_ITEM_SPAWNS = 4
local START_ITEM_NEAREST = 12
local START_ITEM_FURTHEST = 45
local START_ITEM_WALK = 90 -- and on foot, going round whatever is in the way
local START_ITEM_APART = 16

-- An infected spawn node belongs off the route, but still in the same place.
local SPAWN_MIN_OFF_ROUTE = 22
local SPAWN_MAX_OFF_ROUTE = 110
local SPAWN_APART = 40

-- Items sit near the route without being on top of it.
local ITEM_MIN_OFF_ROUTE = 6
local ITEM_MAX_OFF_ROUTE = 55
local ITEM_APART = 34

--[[ How far off the route each one in turn would like to be, so the ones along a
     street are not a row down one kerb. Alternate ones take alternate sides. ]]
local ITEM_OFFSETS = { 14, 38, 24, 50 }
local SPAWN_OFFSETS = { 36, 90, 62 }

local NODE_FOLDER = "FL_Nodes"

-- ── helpers ─────────────────────────────────────────────────────────────────

local function collectMaps()
	local found = {}
	local storage = ServerStorage:FindFirstChild("Maps")
	if storage then
		for _, child in storage:GetChildren() do
			if child:IsA("Model") then
				table.insert(found, child)
			end
		end
	end
	--[[ Only fall back to Workspace if the storage folder is not set up yet.
	     Tagging both a map in storage AND a stale copy of it in the world would
	     print the same name twice and tag a model that gets destroyed the next
	     time a round loads. Run OrganizeAssets first and this branch never
	     applies. ]]
	if #found == 0 then
		for _, child in Workspace:GetChildren() do
			if child:IsA("Model") and (child.Name == "Zombieville" or child.Name == "Clinton") then
				table.insert(found, child)
			end
		end
	end
	if MAP_FILTER then
		local filtered = {}
		for _, model in found do
			if model.Name == MAP_FILTER then
				table.insert(filtered, model)
			end
		end
		return filtered
	end
	return found
end

--[[ The game's own list of names nobody stands on (MapConfig.NeverStandOn), read
     from the synced config so that a ceiling spelled the map's way ("Celing") is
     one here as well. Without Rojo connected there is no list, and a roof is a
     floor like any other: right for a street map, and said out loud. ]]
local MapConfig = nil
do
	local shared = ReplicatedStorage:FindFirstChild("Shared")
	local configs = shared and shared:FindFirstChild("Config")
	local module = configs and configs:FindFirstChild("MapConfig")
	if module and module:IsA("ModuleScript") then
		local loaded, result = pcall(require, module)
		MapConfig = if loaded then result else nil
	end
	if not MapConfig then
		warn(
			"[TagMap] cannot read Shared.Config.MapConfig, so a roof cannot be told from a floor by its name. "
				.. "Start Rojo and connect it in Studio first if a map here is under one big ceiling."
		)
	end
end

--[[ Whether a part is named as somewhere nobody stands: itself, or a model it sits
     inside. Except a Folder or Model called Walls straight inside the map, which
     is how an author files a level and not what every part in it is: the Backrooms
     keeps its geometry in one. ]]
local function nobodyStands(part: Instance, model: Model): boolean
	local node = part
	while MapConfig and node and node ~= model do
		if MapConfig.isNeverStandOn(node.Name) then
			local filing = node.Parent == model and not node:IsA("BasePart")
			return not (filing and MapConfig.folderMatches(node.Name, "Wall"))
		end
		node = node.Parent
	end
	return false
end

local function newNode(name: string, position: Vector3, parent: Instance, tag: string): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = Vector3.new(2, 2, 2)
	part.Position = position
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	CollectionService:AddTag(part, tag)
	return part
end

-- ── the walkable grid ───────────────────────────────────────────────────────

--[[
	The floor under a roof or a ceiling, straight down at (x, z), or nil.

	Not simply the next thing a ray from underneath would meet: a ray that starts
	inside a part never sees it, and a wall that goes up to the ceiling has its top
	inside it, so the ray would come down through the wall and find a floor with
	twelve studs of room in the middle of it. So every solid part over or under the
	spot is measured by itself, its top by a ray from above that sees nothing else
	and its underside by one from below, and they are read as a stack, from the top:
	the first surface with room to stand between it and all that is over it, and
	that is not named as a roof itself. A lamp hung from the ceiling has no room
	over it and is looked past; a wall comes down to the floor and leaves none.
]]
local function underRoof(model: Model, x: number, z: number, top: number, bottom: number): (Vector3?, number)
	local near = OverlapParams.new()
	near.FilterType = Enum.RaycastFilterType.Include
	near.FilterDescendantsInstances = { model }
	near.RespectCanCollide = true
	local only = RaycastParams.new()
	only.FilterType = Enum.RaycastFilterType.Include
	only.RespectCanCollide = true

	local column = Vector3.new(0.1, top - bottom, 0.1)
	local stack = {}
	local rays = 0
	for _, part in Workspace:GetPartBoundsInBox(CFrame.new(x, (top + bottom) / 2, z), column, near) do
		only.FilterDescendantsInstances = { part }
		local down = Workspace:Raycast(Vector3.new(x, top, z), Vector3.new(0, bottom - top, 0), only)
		local up = Workspace:Raycast(Vector3.new(x, bottom, z), Vector3.new(0, top - bottom, 0), only)
		rays += 2
		if down and up then
			table.insert(stack, { part = part, top = down.Position, under = up.Position.Y })
		end
	end
	table.sort(stack, function(a, b)
		return a.top.Y > b.top.Y
	end)

	local lid = math.huge
	for _, layer in stack do
		if lid - layer.top.Y >= HEADROOM and not nobodyStands(layer.part, model) then
			return layer.top, rays
		end
		lid = math.min(lid, layer.under)
	end
	return nil, rays
end

--[[
	Casts one ray down per cell and keeps the ones with standing room.

	The filter is the map model itself, so nothing outside it — the baseplate,
	another map, the nodes from a previous run — can register as floor. The
	second ray is the headroom test: a floor point with a ceiling three studs
	over it is the underside of a staircase, not somewhere to stand.

	A cell whose ray meets something named as a roof, a ceiling or a wall is
	looked for underneath it, and marked `inside`: walls count between two of
	those (neighboursOf), and so does how many of the eight ways round it have
	one within an item's reach (`walls`).
]]
local function buildGrid(model: Model)
	local cframe, size = model:GetBoundingBox()
	local centre = cframe.Position
	local half = size * 0.5

	local minX, maxX = centre.X - half.X, centre.X + half.X
	local minZ, maxZ = centre.Z - half.Z, centre.Z + half.Z
	local top = centre.Y + half.Y + RAY_PAD
	local reach = size.Y + RAY_PAD * 2

	-- Widen the pitch rather than the ray budget on a very large map.
	local pitch = CELL
	local spanX, spanZ = maxX - minX, maxZ - minZ
	local longest = math.max(spanX, spanZ)
	if longest / pitch > MAX_CELLS then
		pitch = longest / MAX_CELLS
	end

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { model }
	params.IgnoreWater = true
	-- And what a body bumps into, for the cells found indoors.
	local solid = RaycastParams.new()
	solid.FilterType = Enum.RaycastFilterType.Include
	solid.FilterDescendantsInstances = { model }
	solid.IgnoreWater = true
	solid.RespectCanCollide = true

	local columns = math.max(math.floor(spanX / pitch), 1)
	local rows = math.max(math.floor(spanZ / pitch), 1)

	local cells = {} -- key "x,z" -> { x, z, position }
	local rays = 0
	local inside = 0

	for ix = 0, columns do
		for iz = 0, rows do
			local x = minX + ix * pitch
			local z = minZ + iz * pitch
			rays += 1
			local hit = Workspace:Raycast(Vector3.new(x, top, z), Vector3.new(0, -reach, 0), params)
			if hit and nobodyStands(hit.Instance, model) then
				local floor, cast = underRoof(model, x, z, top, top - reach)
				rays += cast
				if floor then
					local walls = 0
					for way = 0, 7 do
						local bearing = way * math.pi / 4
						local toward = Vector3.new(math.cos(bearing), 0, math.sin(bearing)) * ELBOW
						if Workspace:Raycast(floor + Vector3.new(0, CHEST, 0), toward, solid) then
							walls += 1
						end
					end
					rays += 8
					inside += 1
					cells[ix .. "," .. iz] =
						{ ix = ix, iz = iz, position = floor, inside = true, walls = walls }
				end
			elseif hit then
				local above = Workspace:Raycast(
					hit.Position + Vector3.new(0, 0.5, 0),
					Vector3.new(0, HEADROOM, 0),
					params
				)
				if not above then
					cells[ix .. "," .. iz] = { ix = ix, iz = iz, position = hit.Position }
				end
			end
		end
	end

	return {
		cells = cells,
		pitch = pitch,
		columns = columns,
		rows = rows,
		rays = rays,
		inside = inside,
		solid = solid,
	}
end

--[[ The first of two cells on the grid. Every tie below is settled by it, and
     the search for the route starts from it, because going through a table of
     cells is in no order worth the name: a map that has not changed gets the same
     tags however often this is run. ]]
local function before(a, b): boolean
	if a.ix ~= b.ix then
		return a.ix < b.ix
	end
	return a.iz < b.iz
end

local NEIGHBOURS = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }

--[[ Whether something solid stands between two cells side by side, at knee or
     chest height. Asked indoors only, where rooms are a wall a stud thick apart and
     one step of the grid goes clean over it. Outside, what keeps two cells apart is
     nearly always a building or a ledge, which the grid sees for itself. ]]
local function wallBetween(grid, cell, other): boolean
	for _, height in { KNEE, CHEST } do
		local from = cell.position + Vector3.new(0, height, 0)
		if Workspace:Raycast(from, other.position - cell.position, grid.solid) then
			return true
		end
	end
	return false
end

-- The cells beside one that somebody could step to. Kept on the cell: every flood
-- below asks again, and indoors the answer is a handful of rays.
local function neighboursOf(grid, cell)
	if cell.beside then
		return cell.beside
	end
	local out = {}
	for _, offset in NEIGHBOURS do
		local other = grid.cells[(cell.ix + offset[1]) .. "," .. (cell.iz + offset[2])]
		if
			other
			and math.abs(other.position.Y - cell.position.Y) <= STEP
			and not ((cell.inside or other.inside) and wallBetween(grid, cell, other))
		then
			table.insert(out, other)
		end
	end
	cell.beside = out
	return out
end

--[[ Breadth-first from one cell. Returns the visited set, the cell furthest
     from the start, and the parent map needed to walk a path back. ]]
local function flood(grid, start)
	local seen = { [start] = true }
	local parent = {}
	local queue = { start }
	local head = 1
	local last = start

	while head <= #queue do
		local cell = queue[head]
		head += 1
		last = cell
		for _, other in neighboursOf(grid, cell) do
			if not seen[other] then
				seen[other] = true
				parent[other] = cell
				table.insert(queue, other)
			end
		end
	end

	return seen, last, parent
end

--[[
	The longest route across the walkable space, the size of the region it runs
	through, and that region: every cell a body can walk to from the route, which
	is the only ground anything below may go on.

	Two floods: one from anywhere to find a genuine extremity, then one from that
	extremity to find the far end. It is the standard way to measure the long
	axis of a connected space, and on a street map it lands on the street rather
	than cutting through the buildings, because the buildings were never walkable
	cells to begin with.
]]
local function longestRoute(grid)
	-- Start from the largest connected region, not from an arbitrary cell: a map
	-- with a rooftop or a sealed interior has more than one, and the biggest is
	-- always the one the round is played in.
	local unvisited = {}
	for _, cell in grid.cells do
		unvisited[cell] = true
	end

	local best, bestSize = nil, 0
	while next(unvisited) do
		local first = next(unvisited)
		local region = flood(grid, first)
		local size = 0
		for cell in region do
			size += 1
			unvisited[cell] = nil
			if before(cell, first) then
				first = cell
			end
		end
		if size > bestSize or (size == bestSize and before(first, best)) then
			best, bestSize = first, size
		end
	end
	if not best then
		return nil, 0, {}
	end

	local _, farA = flood(grid, best)
	local region, farB, parent = flood(grid, farA)

	local path = {}
	local node = farB
	while node do
		table.insert(path, 1, node)
		node = parent[node]
	end

	--[[ Which end is the START is not something the geometry can answer, and
	     leaving it to whichever extremity the flood reached first would move the
	     team's spawn to the other side of the map on an unrelated edit. So it is
	     pinned to something stable: the end nearer the world origin. Wrong half
	     the time by construction, which is what REVERSE_ROUTE is for — but wrong
	     the SAME way every run, which is the part that matters. ]]
	local head, tail = path[1].position, path[#path].position
	local flip = (head.X + head.Z) > (tail.X + tail.Z)
	if REVERSE_ROUTE then
		flip = not flip
	end
	if flip then
		local reversed = {}
		for index = #path, 1, -1 do
			table.insert(reversed, path[index])
		end
		path = reversed
	end

	return path, bestSize, region
end

--[[ Thins a cell-by-cell path down to nodes roughly SPACING apart, always
     keeping both ends. Walking distance, not straight-line: a route that doubles
     back around a block should get nodes on both legs. ]]
local function thin(path, spacing)
	local out = { path[1] }
	local travelled = 0
	for index = 2, #path do
		travelled += (path[index].position - path[index - 1].position).Magnitude
		if travelled >= spacing then
			travelled = 0
			table.insert(out, path[index])
		end
	end
	if out[#out] ~= path[#path] then
		table.insert(out, path[#path])
	end
	return out
end

--[[
	Works out where a cell sits against the route and keeps it on the cell: how far
	`along` it, how far `off` it, and on which `side`. Measured to the line between
	the nodes, which is how the game measures it (LevelService:getFlowDistance over
	these same nodes), so "item spawns evenly along the route" is what its
	restock sees. To the nearest node alone, a spot in the middle of the street
	halfway between two of them read as 21 studs off it.
]]
local function placeOnRoute(cell, route)
	local position = cell.position
	local best, along, side = math.huge, 0, 1
	local travelled = 0
	for index = 1, #route - 1 do
		local a = route[index].position
		local segment = route[index + 1].position - a
		local squared = segment:Dot(segment)
		local t = if squared > 1e-6 then math.clamp((position - a):Dot(segment) / squared, 0, 1) else 0
		local offset = position - (a + segment * t)
		local length = math.sqrt(squared)
		if offset.Magnitude < best then
			best = offset.Magnitude
			along = travelled + length * t
			side = if segment.X * offset.Z - segment.Z * offset.X >= 0 then 1 else -1
		end
		travelled += length
	end
	cell.along, cell.off, cell.side = along, best, side
end

local function clearOf(position: Vector3, taken, apart: number): boolean
	for _, other in taken do
		if (other.position - position).Magnitude < apart then
			return false
		end
	end
	return true
end

--[[
	Up to `count` cells, evenly along the route from `from` studs to its end: one
	for each equal piece of it, the best cell for that piece's middle. Best is the
	nearest to it along the route, then the nearest to the offset and the side
	whose turn it is (`offsets`), and always at least `apart` from everything in
	`taken`, which the choices are added to. Where a piece has no such cell the
	distance is relaxed rather than the piece skipped, and a cell nearer the route
	than `least` is only taken where the route runs down a passage with no room
	beside it.

	── WHY NOT THE FIRST ONES THAT FIT ─────────────────────────────────────────
	That is what this used to do: go through the cells in the order the table
	handed them over and keep each one far enough from the last. A table keyed by
	"x,z" is handed over in the order of its keys' hashes, which has nothing to do
	with where the cells are, and once enough of them fitted it stopped. So the
	item spawns came out in clumps, with long stretches of the route between them
	that had none: on one made-up street map in four the first was more than 160
	studs from the start, and Zombieville's was 468.
]]
local function spreadAlong(
	cells,
	from: number,
	to: number,
	count: number,
	apart: number,
	offsets,
	least: number,
	taken
)
	local chosen = {}
	for index = 1, count do
		local middle = from + (index - 0.5) * (to - from) / count
		local offset = offsets[(index - 1) % #offsets + 1]
		local side = if index % 2 == 1 then 1 else -1
		local gap = apart
		local best = nil
		while not best and gap > 4 do
			local bestCost = math.huge
			for _, cell in cells do
				local cost = math.abs(cell.along - middle)
					+ math.abs(cell.off - offset) * 0.3
					+ (if cell.side == side then 0 else 10)
					+ (if cell.off >= least then 0 else 20)
					+ (cell.walls or 0) * 5
				local better = cost < bestCost or (cost == bestCost and best ~= nil and before(cell, best))
				if better and clearOf(cell.position, taken, gap) then
					best, bestCost = cell, cost
				end
			end
			gap *= 0.6
		end
		if best then
			table.insert(taken, best)
			table.insert(chosen, best)
		end
	end
	return chosen
end

--[[ How many of the eight cells round one are also walkable ground on the same
     level: all of them in the open, five against a wall, two or so in a doorway. ]]
local function openness(grid, region, cell): number
	local open = 0
	for dx = -1, 1 do
		for dz = -1, 1 do
			local other = grid.cells[(cell.ix + dx) .. "," .. (cell.iz + dz)]
			if
				other
				and other ~= cell
				and region[other]
				and math.abs(other.position.Y - cell.position.Y) <= STEP
			then
				open += 1
			end
		end
	end
	return open
end

-- How many cells it is on foot from `start` to every cell somebody can walk to from it.
local function stepsFrom(grid, start)
	local steps = { [start] = 0 }
	local queue = { start }
	local head = 1
	while head <= #queue do
		local cell = queue[head]
		head += 1
		for _, other in neighboursOf(grid, cell) do
			if not steps[other] then
				steps[other] = steps[cell] + 1
				table.insert(queue, other)
			end
		end
	end
	return steps
end

--[[ The item spawns round the survivor spawns: `count` open cells between the
     two distances, as near a middling one as they come and away from each
     other. On foot, too: the far side of the wall behind the team is ten studs
     off and a street away, so every stud of going round something counts against
     a cell, and START_ITEM_WALK of walking is too far. Closer together before
     fewer, as above, and fewer when the start of the route has no room for them. ]]
local function spreadAtStart(grid, region, survivorCells, count: number)
	local chosen, near = {}, {}
	local start = survivorCells[1]
	if not start then
		return chosen
	end
	local middle = (START_ITEM_NEAREST + START_ITEM_FURTHEST) * 0.5
	for cell, steps in stepsFrom(grid, start) do
		local d = (cell.position - start.position).Magnitude
		if
			d <= START_ITEM_FURTHEST
			and steps * grid.pitch <= START_ITEM_WALK
			and clearOf(cell.position, survivorCells, START_ITEM_NEAREST)
		then
			local round = steps - math.abs(cell.ix - start.ix) - math.abs(cell.iz - start.iz)
			local cost = math.abs(d - middle)
				+ (8 - openness(grid, region, cell) + (cell.walls or 0)) * 5
				+ round * grid.pitch
			table.insert(near, { cell = cell, cost = cost })
		end
	end
	for _ = 1, count do
		local gap = START_ITEM_APART
		local best = nil
		while not best and gap > 8 do
			local bestCost = math.huge
			for _, entry in near do
				local cell, cost = entry.cell, entry.cost
				for _, other in chosen do
					cost += math.max(36 - (other.position - cell.position).Magnitude, 0)
				end
				local better = cost < bestCost or (cost == bestCost and best ~= nil and before(cell, best))
				if better and clearOf(cell.position, chosen, gap) then
					best, bestCost = cell, cost
				end
			end
			gap *= 0.75
		end
		if not best then
			break
		end
		table.insert(chosen, best)
	end
	return chosen
end

--[[ Picks `count` of `candidates`, in the order given, spread out rather than
     clustered: each pick has to be at least `apart` studs from every pick before
     it. Falls back to relaxing that distance rather than returning too few. The
     order decides everything, so only for a list that has been sorted. ]]
local function spread(candidates, count, apart)
	local chosen = {}
	local gap = apart

	while #chosen < count and gap > 4 do
		for _, cell in candidates do
			if #chosen >= count then
				break
			end
			if clearOf(cell.position, chosen, gap) then
				table.insert(chosen, cell)
			end
		end
		gap *= 0.6
	end

	return chosen
end

--[[ How far the ground of `region` is over the map's own SpawnLocations: over the
     one it is the least above, each against the cell nearest it on the plan. Nil
     when the map has none, which most do not. ]]
local function overSpawns(model: Model, region): number?
	local least = nil
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("SpawnLocation") then
			local at = descendant.Position
			local beside, off = nil, math.huge
			for cell in region do
				local across = Vector3.new(cell.position.X - at.X, 0, cell.position.Z - at.Z).Magnitude
				if across < off then
					beside, off = cell, across
				end
			end
			if beside then
				local rise = beside.position.Y - (at.Y + descendant.Size.Y / 2)
				least = math.min(least or rise, rise)
			end
		end
	end
	return least
end

-- ── per map ─────────────────────────────────────────────────────────────────

local function tagMap(model: Model)
	print(
		string.format(
			"\n── %s ──────────────────────────────",
			model.Name
		)
	)

	local existing = model:FindFirstChild(NODE_FOLDER)
	if existing then
		existing:Destroy()
		print("  removed the previous " .. NODE_FOLDER .. " folder")
	end

	--[[ Raycasts only see Workspace, so a map in ServerStorage is brought into
	     the world for the duration and put back afterwards. Wrapped so an error
	     halfway through cannot leave it stranded in Workspace. ]]
	local originalParent = model.Parent
	local moved = not model:IsDescendantOf(Workspace)
	if moved then
		model.Parent = Workspace
	end

	local ok, err = pcall(function()
		local grid = buildGrid(model)
		local walkable = 0
		for _ in grid.cells do
			walkable += 1
		end
		print(
			string.format(
				"  %d rays at %.1f-stud pitch, %d walkable cell(s)%s",
				grid.rays,
				grid.pitch,
				walkable,
				if grid.inside > 0 then string.format(", %d of them under a roof", grid.inside) else ""
			)
		)

		if walkable < FLOW_MIN * 4 then
			warn(
				string.format(
					"  [%s] only %d walkable cells — the map may be mostly sealed, or its parts may be "
						.. "CanCollide off. Nothing tagged.",
					model.Name,
					walkable
				)
			)
			return
		end

		local path, regionSize, region = longestRoute(grid)
		if not path or #path < FLOW_MIN then
			warn(string.format("  [%s] could not find a route across the map. Nothing tagged.", model.Name))
			return
		end

		local route = thin(path, FLOW_SPACING)
		local routeLength = 0
		for index = 2, #route do
			routeLength += (route[index].position - route[index - 1].position).Magnitude
		end

		local folder = Instance.new("Folder")
		folder.Name = NODE_FOLDER
		folder.Parent = model

		-- ── flow ──────────────────────────────────────────────────────────
		local flowFolder = Instance.new("Folder")
		flowFolder.Name = "Flow"
		flowFolder.Parent = folder
		for index, cell in route do
			local node = newNode(
				string.format("Flow%02d", index),
				cell.position + Vector3.new(0, 3, 0),
				flowFolder,
				"FL_FlowNode"
			)
			node:SetAttribute("FL_Order", index)
		end

		-- ── survivor spawns, at the start of the route ────────────────────
		local start = route[1].position
		local nearStart = {}
		for cell in region do
			local d = (cell.position - start).Magnitude
			if d <= 26 then
				table.insert(nearStart, cell)
			end
		end
		table.sort(nearStart, function(a, b)
			-- Clear of the walls first, indoors: nobody wants to arrive in one.
			local hemmed, other = (a.walls or 0) > 0, (b.walls or 0) > 0
			if hemmed ~= other then
				return other
			end
			local left, right = (a.position - start).Magnitude, (b.position - start).Magnitude
			if left == right then
				return before(a, b)
			end
			return left < right
		end)

		local spawnFolder = Instance.new("Folder")
		spawnFolder.Name = "SurvivorSpawns"
		spawnFolder.Parent = folder
		local survivorCells = spread(nearStart, SURVIVOR_SPAWNS, 7)
		for index, cell in survivorCells do
			newNode(
				string.format("SurvivorSpawn%d", index),
				cell.position + Vector3.new(0, 3, 0),
				spawnFolder,
				"FL_SurvivorSpawn"
			):SetAttribute("FL_Order", index)
		end

		-- ── infected spawn nodes, off the route ───────────────────────────
		local offRoute = {}
		local nearRoute = {}
		for cell in region do
			placeOnRoute(cell, route)
			if cell.off >= SPAWN_MIN_OFF_ROUTE and cell.off <= SPAWN_MAX_OFF_ROUTE then
				table.insert(offRoute, cell)
			end
			if cell.off <= ITEM_MAX_OFF_ROUTE then
				table.insert(nearRoute, cell)
			end
		end

		local hordeFolder = Instance.new("Folder")
		hordeFolder.Name = "InfectedSpawns"
		hordeFolder.Parent = folder
		local hordeCells = spreadAlong(
			offRoute,
			0,
			routeLength,
			SPAWN_NODES,
			SPAWN_APART,
			SPAWN_OFFSETS,
			SPAWN_MIN_OFF_ROUTE,
			{}
		)
		for index, cell in hordeCells do
			newNode(
				string.format("SpawnNode%02d", index),
				cell.position + Vector3.new(0, 3, 0),
				hordeFolder,
				"FL_SpawnNode"
			)
		end

		-- ── item spawns, at the start and then along the route ────────────
		local itemFolder = Instance.new("Folder")
		itemFolder.Name = "ItemSpawns"
		itemFolder.Parent = folder
		local itemCells = spreadAtStart(grid, region, survivorCells, START_ITEM_SPAWNS)
		local atStart = #itemCells
		-- The ones along the route begin where the ones at the start leave off,
		-- when there are any.
		local from = if atStart > 0 then math.min(START_ITEM_FURTHEST, routeLength * 0.5) else 0
		-- A copy, because spreadAlong adds each one it chooses to the list it is given.
		local taken = table.clone(itemCells)
		local alongRoute = spreadAlong(
			nearRoute,
			from,
			routeLength,
			ITEM_SPAWNS,
			ITEM_APART,
			ITEM_OFFSETS,
			ITEM_MIN_OFF_ROUTE,
			taken
		)
		for _, cell in alongRoute do
			table.insert(itemCells, cell)
		end
		for index, cell in itemCells do
			--[[ Its TOP flush with the floor, unlike the other node kinds, so the
			     part itself is all under it. ItemPlacer puts the pickup on the pad's
			     top surface so that a medkit on a shelf sits on the shelf, which
			     means a pad standing a stud up floats the medkit with it. ]]
			newNode(
				string.format("ItemSpawn%02d", index),
				cell.position - Vector3.new(0, 1, 0),
				itemFolder,
				"FL_ItemSpawn"
			)
		end

		-- What the restock will make of them: how far the first is from the start,
		-- and the longest run of route with none.
		local alongs = {}
		for _, cell in itemCells do
			table.insert(alongs, cell.along)
		end
		table.sort(alongs)
		table.insert(alongs, routeLength)
		local longestRun = alongs[1]
		for index = 2, #alongs do
			longestRun = math.max(longestRun, alongs[index] - alongs[index - 1])
		end

		local finish = route[#route].position
		print(
			string.format(
				"  region %d cells · route %.0f studs\n"
					.. "  tagged  %d flow · %d survivor spawn · %d infected spawn · %d item spawn\n"
					.. "  items   %d within %d studs of the start, and never more than %.0f studs of route without one\n"
					.. "  starts at (%.0f, %.0f, %.0f) and ends at (%.0f, %.0f, %.0f)\n"
					.. "  — if the team should start at the OTHER end, set REVERSE_ROUTE = true and re-run",
				regionSize,
				routeLength,
				#route,
				#survivorCells,
				#hordeCells,
				#itemCells,
				atStart,
				START_ITEM_FURTHEST,
				longestRun,
				start.X,
				start.Y,
				start.Z,
				finish.X,
				finish.Y,
				finish.Z
			)
		)

		local rise = overSpawns(model, region)
		if rise and rise > OVERHEAD then
			warn(
				string.format(
					"  [%s] all of this is %.0f studs over the map's own SpawnLocations, so it is on top of the roof "
						.. "over them. Name the part (or the model it is in) Ceiling or Roof, and run this again: it "
						.. "then looks underneath. Do not leave it like this: delete %s if you stop here.",
					model.Name,
					rise,
					NODE_FOLDER
				)
			)
		end
		if #survivorCells < SURVIVOR_SPAWNS then
			warn(
				string.format(
					"  [%s] only %d survivor spawn(s) fitted at the start of the route. Drag a few more "
						.. "into %s/SurvivorSpawns if the team starts on top of each other.",
					model.Name,
					#survivorCells,
					NODE_FOLDER
				)
			)
		end
		if #hordeCells < 6 then
			warn(
				string.format(
					"  [%s] only %d infected spawn node(s). The Director will fall back to sampling "
						.. "around the survivors, which works but ignores your alleys.",
					model.Name,
					#hordeCells
				)
			)
		end
	end)

	if moved then
		model.Parent = originalParent
	end
	if not ok then
		warn(string.format("  [%s] failed: %s", model.Name, tostring(err)))
	end
end

-- ── run ─────────────────────────────────────────────────────────────────────

local maps = collectMaps()
if #maps == 0 then
	warn(
		"[TagMap] no maps found. Expected model(s) in ServerStorage.Maps "
			.. "(or a Zombieville / Clinton model in Workspace). Run OrganizeAssets first."
	)
	return
end

ChangeHistoryService:SetWaypoint("TagMap: before")
print(string.rep("=", 68))
print(string.format("[TagMap] %d map(s)", #maps))
for _, model in maps do
	tagMap(model)
	-- Studio stops a script that runs too long without letting go.
	task.wait()
end
print("\n" .. string.rep("=", 68))
print("[TagMap] done. Everything created is in the FL_Nodes folder inside each map;")
print("delete that folder to undo, or re-run this to rebuild it.")
print("The nodes are invisible and non-collidable — turn on transparency in the")
print("Explorer's property view, or just select the folder, to see where they went.")
print(string.rep("=", 68))
ChangeHistoryService:SetWaypoint("TagMap: after")
