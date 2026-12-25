--!nonstrict
--[[
	BenchSpot — where on a map the gunsmith's workbench stands (Round/GunBench).

	A plain module, not a service. Nothing runs at require time, and nothing here changes the world.

	── WHO SAYS SO ─────────────────────────────────────────────────────────────
	The map's author, with one part called MapConfig.GunBench.PartName: the bench stands on the floor under it
	and is worked at from the side the part's front face looks to. What the rules below would say to that spot
	is not asked. Only whether a bench can stand there at all: floor within reach, on it and before it, and
	nothing solid where it goes. A part that touches a wall is not a mistake but how one places such a thing,
	so the bench is moved out of the wall as far as it takes, up to NUDGE. Where it will not go the Output says
	why in one line, and the map is searched as if there were no part.

	Otherwise the map is searched. A team goes to the bench between two waves, so it has to be near the start,
	easy to see and in nobody's way:

	  * on the map's own level floor, all of it and FRONT_ROOM studs before it, dry, and under a high enough
	    ceiling. A kerb in the outer half of that is let off, or no sidewalk would do. The walk there is a
	    survivor's (StartPads.feet), so it is never behind a fence or on a roof.
	  * with its back to a wall, most of its width: something one can see, that does not break, and is no
	    door and no gate. Over the bench there may be a window in it, at a price.
	  * with nothing of the map in it or before it, and never in a doorway or beside one, nor before one in
	    the wall round the corner.
	  * not on what the map's author put down for something else (keepOffs): pads, crates, clues, generators,
	    the marks for a light tower. And no nearer than Nearest to a spawn. The pads the game lays itself near
	    a bare start are no argument: they are moved out of its way (LevelService.clearStartPads), or in a
	    small room four of them would leave no wall free.

	What is left is a matter of price (`priceOf`, and what `testWall` adds): how far it is on foot, whether it
	can be seen from the start and which way it looks, how much of a wall it is. The cheapest wins.

	── AND WHERE THERE IS NO SUCH WALL ─────────────────────────────────────────
	PASSES goes on: walls that take a jump to get to, then a bench standing free with its own tool wall at its
	back, turned to the start; and for a team that starts up on something, what is below. The last word is that
	there is none, and `said` then tells what was wrong with the places it looked at. On a map nobody here has
	seen that line is the only way to learn why.

	There is no chance in any of it: the same map gives the same place every time it loads, which is what lets
	a team learn where to go.

	── A FEW MILLISECONDS AT A TIME ────────────────────────────────────────────
	A big map takes some thousand rays. So a search is a thread that stops whenever its share of the frame is
	used up: `step(search, seconds)` goes on with it, and `finish` does the rest in one go, for a round that
	cannot wait.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CampaignConfig = require(Shared.Config.CampaignConfig)
local BarricadeConfig = require(Shared.Config.BarricadeConfig)
local EventConfig = require(Shared.Config.EventConfig)
local MapConfig = require(Shared.Config.MapConfig)
local PuzzleConfig = require(Shared.Config.PuzzleConfig)
local Registry = require(Shared.Util.Registry)

local GunBenchModel = require(script.Parent.Parent.Assets.GunBenchModel)
local StartPads = require(script.Parent.StartPads)

local RULES = MapConfig.GunBench
local MODELS = CampaignConfig.Models

local UP = Vector3.yAxis
local HALF, BACK, FRONT = GunBenchModel.Half, GunBenchModel.Back, GunBenchModel.Front
local HIGH = GunBenchModel.High

-- ── what it asks for, in studs ──────────────────────────────────────────────

-- The walk's pitch: a doorway wide, as the pads' own.
local PITCH = 6
local FALL = 40

-- Floor before it: one who stands at it, and one who gets past behind them.
local FRONT_ROOM = 5
local STAND = FRONT + 2.2 -- where one stands, from the middle of the bench
local LEVEL = 0.4
local KERB = 1.2
local HEAD_ROOM = 7

--[[ The looks at a wall: across the width of the bench, from WALL_LOOK before it, at the height of a knee, a
     chest and a little over a head. The wall may stand out from its own plane by PROUD (a pillar half in it,
     or a skirting board, which is what the look at FOOT is for), and the bench then stands clear of that. ]]
local COLUMNS = { -5.4, -3.6, -1.8, 0, 1.8, 3.6, 5.4 }
local FOOT, KNEE, CHEST, HEAD = 0.35, 1.3, 3.2, 5.6
local WALL_LOOK = 3.4
local PROUD = 0.9
local RECESS = 0.5
local MOST_OF_IT = 0.75

-- How far from its ends a doorway has to be, and how wide a gap in a wall can be to be one.
local BESIDE = { 0.8, 2.4, 4 }
local GAPS = { 2, 4, 6, 8 }

--[[ And the wall round the corner: how far past an end of the bench it is looked for, in steps of how much, and how
     much of an opening in it has to stay free. What is no wider than NARROW nobody goes through anyway. ]]
local CORNER = 2.7
local CORNER_STEP = 0.4
local STAYS_OPEN = 3
local NARROW = 1.6

-- From where on the walk a wall is looked for, and how far.
local EYE = 4
local REACH = 9
local WAYS = 8
-- A place every two studs along a wall, from cells six apart.
local ASIDE = { 0, 2, -2 }

--[[ What is in the way counts when it is solid, or when it can be seen and is more than a tuft of grass. A
     big mesh's box says nothing about where it is, so the rays answer for those (StartPads' own numbers). ]]
local BIG_PART = 30
local INVISIBLE = 0.95
local TUFT = 1.5
-- Lower than this on the floor it is a mat, a grating or a puddle.
local LITTER = 0.5

-- The marker: how far the bench may be moved out of a wall, and how uneven the floor there may be.
local NUDGE = 4
local NUDGES = 8
local MARK_STEP = 1.5

-- Never more places tested than this, whatever the map is like.
local MOST_TESTS = 420
-- So many places of the walk can be lost behind a bench in the open and it is still no gate.
local CUT_MOST = 2

-- ── what each thing costs, in studs of walking ──────────────────────────────

local BEST_NEAR, BEST_FAR = 18, 34
local PER_STUD_NEAR, PER_STUD_FAR = 3, 0.6
local HIDDEN = 18
local TURNED = 6 -- its back half to the start
local LOW = 30 -- a wall that ends under the tool wall's top: a car's side, a fence
local BARE = 1.5 -- for each look at the wall that goes past it
local WINDOW = 8 -- over the bench, behind the tool wall: its glass can be shot out
local TIGHT = 12
local LOOSE = 10 -- held by joints and not anchored
local STEPPED = 4 -- a kerb before it

export type Spot = {
	-- GunBenchModel's: on the floor, -Z toward what is at its back.
	frame: CFrame,
	-- Nothing at its back, or nothing that will still be there after a blast, so its tool wall stands on posts.
	free: boolean,
	-- The map's author has said where.
	marked: boolean,
	-- Studs on foot from the start. 0 for a marked one, which is not walked to.
	walk: number,
}

export type Search = {
	thread: thread,
	done: boolean,
	spot: Spot?,
	-- What there is to tell the map's author, once it is done.
	said: { string },
	-- How long it has taken so far, in seconds.
	spent: number,
}

local BenchSpot = {}

-- ── the frame's share ───────────────────────────────────────────────────────

local due = math.huge

local function pause()
	if os.clock() >= due then
		coroutine.yield()
	end
end

-- ── small things ────────────────────────────────────────────────────────────

local function flat(vector: Vector3): Vector3?
	local level = Vector3.new(vector.X, 0, vector.Z)
	return if level.Magnitude > 0.05 then level.Unit else nil
end

local function flatDistance(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

--[[ On the floor at `foot`, looking to `out` with its front: X to the right of whoever works at it. ]]
local function facing(foot: Vector3, out: Vector3): CFrame
	return CFrame.fromMatrix(foot, UP:Cross(out), UP, out)
end

-- How far `point` is from a box between `low` and `high`, all in the box's own frame.
local function outside(point: Vector3, low: Vector3, high: Vector3): number
	return Vector3.new(
		math.max(low.X - point.X, point.X - high.X, 0),
		math.max(low.Y - point.Y, point.Y - high.Y, 0),
		math.max(low.Z - point.Z, point.Z - high.Z, 0)
	).Magnitude
end

-- A little into the floor: a pad lies flush in it.
local LOW_CORNER = Vector3.new(-HALF, -1, -BACK)
local HIGH_CORNER = Vector3.new(HALF, HIGH, FRONT)
local ROOM_CORNER = Vector3.new(HALF - 0.6, HIGH, FRONT + FRONT_ROOM)

local function heldFast(part: BasePart): boolean
	if part:IsA("Terrain") or part.Anchored then
		return true
	end
	local whole = part.AssemblyRootPart
	return whole ~= nil and whole.Anchored
end

local function ofTheMap(part: BasePart, root: Instance): boolean
	return part:IsA("Terrain") or part:IsDescendantOf(root)
end

--[[ Names of what one goes through, or breaks through. "Outdoor" and "Indoors" are no doors. ]]
local WAYS_THROUGH =
	{ "door", "gate", "entrance", "exit", "garage", "shutter", "elevator", "ladder", "barricade" }
local throughNames: { [string]: boolean } = {}

local function namesAWay(name: string): boolean
	local known = throughNames[name]
	if known == nil then
		local said = string.gsub(string.gsub(string.lower(name), "outdoor", ""), "indoor", "")
		known = false
		for _, word in WAYS_THROUGH do
			known = known or string.find(said, word, 1, true) ~= nil
		end
		throughNames[name] = known
	end
	return known
end

--[[ A door by its own name, by the folder it is filed in, or by the name of the small model it is a part of:
     a building that has a door in it is not one. And anything one climbs. ]]
local function isAWay(part: BasePart, root: Instance): boolean
	if part:IsA("TrussPart") or namesAWay(part.Name) then
		return true
	end
	local over = part.Parent
	return over ~= nil
		and over ~= root
		and namesAWay(over.Name)
		and (over:IsA("Folder") or (over:IsA("Model") and #over:GetChildren() <= 24))
end

-- ── what the bench keeps off ────────────────────────────────────────────────

--[[ One thing it keeps `clear` studs off: a point, or a box as its corners. `room` also keeps it out of the
     floor before the bench, where somebody stands. ]]
type KeepOff = { at: Vector3, points: { Vector3 }, wide: number, clear: number, room: boolean }

-- An item, a pad, a node of the route: a stud and a half of item, and a hand's breadth.
local OFF_ITEM = 2
local OFF_NODE = 2
local OFF_CRATE = 3.5
local OFF_PROP = 4
local OFF_NAMED = 3
local OFF_WAY = 4
local OFF_SWITCH = 4
--[[ A supply drop looks for a place clear of the bench as it does of a light tower (Events/SupplyDrop), and a
     map can have one pad only. ]]
local OFF_DROP = CampaignConfig.Towers.Radius + 3.2 + EventConfig.Drops.TowerMargin + 0.5
-- A tower's ring, and the trailer's length to its side.
local OFF_TOWER = CampaignConfig.Towers.Radius + 2

-- By tag, and whether what carries it is a thing (its box counts) or a mark (its middle).
local TAGGED = {
	{ tag = "FL_ItemSpawn", clear = OFF_ITEM, room = true },
	{ tag = "FL_FlowNode", clear = OFF_NODE },
	{ tag = "FL_SpawnNode", clear = OFF_NODE, room = true },
	{ tag = MapConfig.AmmoCrates.Tag, clear = OFF_CRATE, box = true, room = true },
	{ tag = PuzzleConfig.KeypadTag, clear = OFF_PROP, box = true, room = true },
	{ tag = PuzzleConfig.ClueTag, clear = OFF_PROP, box = true, room = true },
	{ tag = PuzzleConfig.GeneratorTag, clear = OFF_PROP, box = true, room = true },
	{ tag = PuzzleConfig.StockpileTag, clear = OFF_PROP, box = true, room = true },
	{ tag = PuzzleConfig.FuseTag, clear = OFF_PROP, box = true, room = true },
	{ tag = PuzzleConfig.DoorwayTag, clear = OFF_PROP, box = true, room = true },
	{ tag = PuzzleConfig.BeaconTag, clear = OFF_PROP, box = true, room = true },
	{ tag = BarricadeConfig.Tag, clear = OFF_WAY, box = true, room = true },
	{ tag = "FL_RescueCloset", clear = OFF_PROP, box = true, room = true },
} :: { any }
for _, family in MapConfig.MapItems do
	table.insert(TAGGED, { tag = family.tag, clear = OFF_ITEM, room = true })
end

-- By name, numbered or not: what Campaign asks a map's author to put down.
local NAMED = {
	{ name = MODELS.TowerSpot, clear = OFF_TOWER },
	{ name = MODELS.PuzzleSpot, clear = OFF_PROP },
	{ name = MODELS.HelicopterPad, clear = OFF_PROP, box = true },
	{ name = MODELS.PowerSwitch, clear = OFF_SWITCH },
	{ name = MODELS.FinaleBeacon, clear = OFF_SWITCH },
} :: { any }

local function boundsOf(instance: Instance): (CFrame?, Vector3)
	if instance:IsA("BasePart") then
		return instance.CFrame, instance.Size
	elseif instance:IsA("Model") then
		return instance:GetBoundingBox()
	end
	return nil, Vector3.zero
end

local function keep(list: { KeepOff }, frame: CFrame, size: Vector3?, clear: number, room: boolean?)
	local points = { frame.Position }
	local wide = 0
	if size then
		local half = size / 2
		wide = half.Magnitude
		for _, x in { -1, 0, 1 } do
			for _, y in { -1, 0, 1 } do
				for _, z in { -1, 0, 1 } do
					table.insert(points, frame:PointToWorldSpace(Vector3.new(x, y, z) * half))
				end
			end
		end
	end
	table.insert(
		list,
		{ at = frame.Position, points = points, wide = wide, clear = clear, room = room == true }
	)
end

local function foldedName(name: string): string
	local folded = string.gsub(string.lower(name), "[^%a]", "")
	return if #folded > 1 and string.sub(folded, -1) == "s" then string.sub(folded, 1, -2) else folded
end

--[[ Everything of this map it keeps off, near enough to the start to matter. ]]
local function keepOffs(env: any): { KeepOff }
	local list: { KeepOff } = {}
	local root, start = env.root, env.start
	local far = RULES.Far + 40
	local function near(position: Vector3): boolean
		return flatDistance(position, start) <= far
	end

	for _, entry in TAGGED do
		for _, instance in CollectionService:GetTagged(entry.tag) do
			if instance:IsDescendantOf(root) then
				local frame, size = boundsOf(instance)
				if frame and near(frame.Position) then
					keep(list, frame, if entry.box then size else nil, entry.clear, entry.room)
				end
			end
		end
		pause()
	end

	local wanted: { [string]: any } = {}
	for _, entry in NAMED do
		wanted[foldedName(entry.name)] = entry
	end
	local drops = foldedName(EventConfig.MapFolders.SupplyDrops)
	local known: { [string]: any } = {}
	for index, instance in root:GetDescendants() do
		if index % 200 == 0 then
			pause()
		end
		local entry = known[instance.Name]
		if entry == nil then
			local folded = foldedName(instance.Name)
			entry = if folded == drops then "Drops" else wanted[folded] or false
			known[instance.Name] = entry
		end
		if entry == "Drops" then
			for _, pad in instance:GetDescendants() do
				if pad:IsA("BasePart") and near(pad.Position) then
					keep(list, pad.CFrame, nil, OFF_DROP, true)
				end
			end
		elseif entry then
			local frame, size = boundsOf(instance)
			if frame and near(frame.Position) then
				keep(list, frame, if entry.box then size else nil, entry.clear, true)
			end
		end
	end

	--[[ And by what the parts near the start are: whatever the game holds for a puzzle's, the loot room's or
	     the items' own by its name (DestructionService), and every door. Neither has a tag before a round. ]]
	local destruction = Registry.find("DestructionService")
	local named = destruction ~= nil and typeof(destruction.isProtectedByName) == "function"
	local span = Vector3.new(far * 2, 60, far * 2)
	for index, part in Workspace:GetPartBoundsInBox(CFrame.new(start), span, env.overlap) do
		if index % 100 == 0 then
			pause()
		end
		if not part:IsDescendantOf(root) or part:IsA("Terrain") then
			continue
		end
		local size = part.Size
		if math.max(size.X, size.Y, size.Z) > BIG_PART then
			continue
		end
		if isAWay(part, root) then
			keep(list, part.CFrame, size, OFF_WAY, false)
		elseif named and destruction:isProtectedByName(part) then
			keep(list, part.CFrame, size, OFF_NAMED, true)
		end
	end

	-- The route itself, and where Campaign's finale hangs its switch when a map has nowhere for it.
	local level = Registry.find("LevelService")
	if level and typeof(level.getFlowDistance) == "function" and (level:getFlowLength() or 0) > 0 then
		local here = level:getFlowDistance(start)
		for along = -RULES.Far, RULES.Far, 4 do
			local point = level:getPointAtFlow(here + along)
			if typeof(point) == "Vector3" then
				keep(list, CFrame.new(point), nil, OFF_NODE, false)
			end
		end
	end
	for _, point in env.ahead do
		keep(list, CFrame.new(point), nil, OFF_SWITCH, true)
	end
	return list
end

--[[ Whether a bench on `frame` would stand on or too near one of them. ]]
local function crowds(env: any, frame: CFrame): boolean
	local reach = math.max(HALF, FRONT + FRONT_ROOM) + 1
	for _, thing in env.keepOffs do
		if flatDistance(thing.at, frame.Position) > reach + thing.wide + thing.clear + 4 then
			continue
		end
		local high = if thing.room then ROOM_CORNER else HIGH_CORNER
		for _, point in thing.points do
			local own = frame:PointToObjectSpace(point)
			if outside(own, LOW_CORNER, HIGH_CORNER) < thing.clear or outside(own, LOW_CORNER, high) <= 0 then
				return true
			end
		end
	end
	return false
end

-- ── looks at the world ──────────────────────────────────────────────────────

local function look(env: any, from: Vector3, to: Vector3): RaycastResult?
	return Workspace:Raycast(from, to - from, env.params)
end

--[[ The floor under a point given in the bench's frame: from 2.2 studs over the frame's floor down to 1.4
     under it. Nil, and why. ]]
local function floorAt(env: any, frame: CFrame, x: number, z: number): (Vector3?, BasePart?, string?)
	local over = frame:PointToWorldSpace(Vector3.new(x, 2.2, z))
	local hit = Workspace:Raycast(over, UP * -3.6, env.params)
	if not hit then
		return nil, nil, "uneven"
	end
	if not env.any then
		if not ofTheMap(hit.Instance, env.root) then
			return nil, nil, "foreign"
		elseif StartPads.nobodyStands(hit.Instance, env.root) then
			return nil, nil, "uneven"
		end
	end
	if hit.Normal.Y < 0.95 then
		return nil, nil, "uneven"
	end
	return hit.Position, hit.Instance, nil
end

--[[ Level floor under all of it and before it. Answers the frame let down to the lowest of it, so that no leg
     ends in the air, and what the floor costs. ]]
local function levelFloor(env: any, frame: CFrame): (CFrame?, number, string?)
	local lowest = math.huge
	local fast, stepped = true, false
	for _, z in { 0, -BACK + 0.3, FRONT - 0.3, FRONT + FRONT_ROOM / 2, FRONT + FRONT_ROOM } do
		for _, x in { 0, HALF - 0.3, 0.3 - HALF, HALF / 2, -HALF / 2 } do
			local floor, part, why = floorAt(env, frame, x, z)
			if not floor or not part then
				return nil, 0, why
			end
			local off = floor.Y - frame.Position.Y
			if math.abs(off) > (if z > STAND + 0.5 then KERB else LEVEL) then
				return nil, 0, "uneven"
			end
			stepped = stepped or math.abs(off) > LEVEL
			if z <= FRONT then
				lowest = math.min(lowest, off)
			end
			fast = fast and heldFast(part)
		end
	end
	local at = frame.Position + UP * lowest
	if env.feet.depth(at) > 0 or env.feet.depth(frame:PointToWorldSpace(Vector3.new(0, 0, STAND))) > 0 then
		return nil, 0, "wet"
	end
	return frame.Rotation + at, (if fast then 0 else LOOSE) + (if stepped then STEPPED else 0), nil
end

--[[ Whether nothing of the map is in the box between `low` and `high` of the frame. By the boxes round things
     and by rays through it, both ways: a ray does not see what it starts in, and a box says nothing about
     a mesh the size of a house. What is in `past` is not looked at: the wall behind it. ]]
local function emptyBox(
	env: any,
	frame: CFrame,
	low: Vector3,
	high: Vector3,
	past: { [Instance]: boolean }?
): boolean
	local size = high - low
	local box = frame * CFrame.new((low + high) / 2)
	for _, part in Workspace:GetPartBoundsInBox(box, size, env.overlap) do
		if part:IsA("Terrain") or (past and past[part]) then
			continue
		end
		local extent = part.Size
		if not part.CanCollide then
			local middle = extent.X + extent.Y + extent.Z - math.min(extent.X, extent.Y, extent.Z)
			middle -= math.max(extent.X, extent.Y, extent.Z)
			if part.Transparency >= INVISIBLE or middle < TUFT then
				continue
			end
		end
		local block = part:IsA("Part") and (part :: Part).Shape == Enum.PartType.Block
		if block or math.max(extent.X, extent.Y, extent.Z) <= BIG_PART then
			return false
		end
	end
	--[[ A plate through all of it, both ways: a trunk or a lamp post is thinner than what is between two rays,
	     and taller than what its box is taken for. ]]
	local plate = Vector3.new(0.1, size.Y - 0.6, size.Z - 0.1)
	for _, way in { -1, 1 } do
		local from = box * CFrame.new(-way * (size.X / 2 - 0.05), 0, 0)
		if Workspace:Blockcast(from, plate, frame.XVector * way * (size.X - 0.1), env.params) then
			return false
		end
	end
	for _, y in { low.Y + 0.7, (low.Y + high.Y) / 2, high.Y - 0.4 } do
		for _, z in { low.Z + 0.4, high.Z - 0.4 } do
			local left = frame:PointToWorldSpace(Vector3.new(low.X, y, z))
			local right = frame:PointToWorldSpace(Vector3.new(high.X, y, z))
			if look(env, left, right) or look(env, right, left) then
				return false
			end
		end
	end
	return true
end

local BENCH_LOW = Vector3.new(0.1 - HALF, LITTER, 0.12 - BACK)
local BENCH_HIGH = Vector3.new(HALF - 0.1, HIGH - 0.4, FRONT)
local ROOM_LOW = Vector3.new(0.8 - HALF, LITTER + 0.2, FRONT)
local ROOM_HIGH = Vector3.new(HALF - 0.8, 6, FRONT + FRONT_ROOM)

local function headRoom(env: any, frame: CFrame): boolean
	for _, at in
		{ { 0, -BACK + 0.4 }, { HALF - 0.4, -BACK + 0.4 }, { 0.4 - HALF, -BACK + 0.4 }, { -0.3, 0.2 } }
	do
		local from = frame:PointToWorldSpace(Vector3.new(at[1], 0.5, at[2]))
		if Workspace:Raycast(from, UP * (HIGH - 0.4), env.params) then
			return false
		end
	end
	local from = frame:PointToWorldSpace(Vector3.new(0, 0.5, STAND))
	return Workspace:Raycast(from, UP * (HEAD_ROOM - 0.5), env.params) == nil
end

--[[ How far it is on foot to where one stands at it, or nil when nobody gets there: from the places the walk
     reached round it, the nearest three, one more step. ]]
local function walkTo(env: any, walked: any, frame: CFrame, from: any?): number?
	local stand = frame:PointToWorldSpace(Vector3.new(0, 0, STAND))
	local near = {}
	local ix, iz = math.round((stand.X - env.start.X) / PITCH), math.round((stand.Z - env.start.Z) / PITCH)
	for x = ix - 1, ix + 1 do
		for z = iz - 1, iz + 1 do
			local place = walked.grid[x .. "," .. z]
			if place and math.abs(place.floor.Y - frame.Position.Y) <= 3 then
				table.insert(near, { place = place, all = place.foot + flatDistance(place.floor, stand) })
			end
		end
	end
	if from then
		table.insert(near, { place = from, all = from.foot + flatDistance(from.floor, stand) })
	end
	table.sort(near, function(a, b): boolean
		return a.all < b.all
	end)
	for index = 1, math.min(#near, 3) do
		local place = near[index].place
		local floor = env.feet.step(place.floor, Vector3.new(stand.X, place.floor.Y, stand.Z))
		if floor and math.abs(floor.Y - frame.Position.Y) <= 1 then
			return near[index].all
		end
	end
	return nil
end

--[[ What walking there costs, and which way it looks. The least a place can cost, so that a list in this
     order can be left as soon as nothing after it can win. ]]
local function priceOf(env: any, foot: number, at: Vector3, out: Vector3): number
	local cost = 0
	if foot < RULES.Near then
		cost += (RULES.Near - foot) * PER_STUD_NEAR
	end
	if foot < BEST_NEAR then
		cost += (BEST_NEAR - foot) * 0.5
	elseif foot > BEST_FAR then
		cost += (foot - BEST_FAR) * PER_STUD_FAR
	end
	local home = flat(env.start - at)
	return cost + if home then (1 - home:Dot(out)) / 2 * TURNED else 0
end

-- Whether the lamp and the tool wall can be seen from where the team stands.
local function inSight(env: any, frame: CFrame): boolean
	local eye = env.start + UP * 4.6
	for _, x in { 0, HALF - 1, 1 - HALF } do
		if not look(env, eye, frame:PointToWorldSpace(Vector3.new(x, HIGH - 1.6, 0.6 - BACK))) then
			return true
		end
	end
	return false
end

-- ── a wall ──────────────────────────────────────────────────────────────────

-- A window, or one of the unseen walls round the edge of a map.
local function isClear(part: BasePart): boolean
	return part.Transparency >= 0.3 or part.Material == Enum.Material.Glass
end

-- Whether a blast or the horde can take this out of the world (DestructionService). Its glass alone is no matter.
local function canBreak(part: BasePart): boolean
	local destruction = Registry.find("DestructionService")
	return destruction ~= nil
		and typeof(destruction.isBreakable) == "function"
		and not isClear(part)
		and destruction:isBreakable(part) == true
end

--[[ Whether what a ray has met is the kind of thing one puts a bench against: a part of the map that can be
     seen and does not break. ]]
local function isWall(env: any, part: BasePart): boolean
	return not part:IsA("Terrain")
		and part:IsDescendantOf(env.root)
		and not isClear(part)
		and not isAWay(part, env.root)
end

--[[
	The wall behind a bench whose back is on the plane of `frame` (on the floor at the wall, +Z out of it).

	Answers how far the bench has to stand off that plane to clear whatever stands out of the wall, the parts
	the wall is made of, what it costs, and whether it can be gone after a blast; or nil and why not. Two
	columns next to each other that go through at the knee and at the chest are an opening one can walk
	through, and that is a doorway whatever the rest of the wall is like.
]]
local function wallBehind(
	env: any,
	frame: CFrame
): (number?, { [Instance]: boolean }?, number, string?, boolean?)
	local proud = 0
	local wall: { [Instance]: boolean } = {}
	local met, high = 0, 0
	local loose, glazed, breaks = false, false, false
	local opening, openLast = false, false
	for _, x in COLUMNS do
		local through = 0
		for _, y in { FOOT, KNEE, CHEST, HEAD } do
			local from = frame:PointToWorldSpace(Vector3.new(x, y, WALL_LOOK))
			local hit = Workspace:Raycast(from, frame.ZVector * -(WALL_LOOK + PROUD), env.params)
			local z = if hit then WALL_LOOK - hit.Distance else -math.huge
			if hit and z > PROUD then
				return nil, nil, 0, "taken"
			elseif hit and z >= -RECESS then
				if isAWay(hit.Instance, env.root) then
					return nil, nil, 0, "doorway"
				end
				proud = math.max(proud, z)
				wall[hit.Instance] = true
				loose = loose or not heldFast(hit.Instance)
				breaks = breaks or canBreak(hit.Instance)
				if y == HEAD then
					high += 1
					glazed = glazed or isClear(hit.Instance)
				elseif y ~= FOOT and isWall(env, hit.Instance) then
					met += 1
				end
			elseif y == KNEE or y == CHEST then
				through += 1
			end
		end
		local open = through == 2
		opening = opening or (open and openLast)
		openLast = open
	end
	local looks = #COLUMNS * 2
	if met < looks * MOST_OF_IT then
		return nil, nil, 0, if opening and met >= looks / 2 then "doorway" else "short"
	elseif opening then
		return nil, nil, 0, "doorway"
	end
	local cost = (looks - met) * BARE + (if high < #COLUMNS * MOST_OF_IT then LOW else 0)
	cost += (if loose then LOOSE else 0) + (if glazed then WINDOW else 0)
	return proud, wall, cost, nil, loose or breaks
end

--[[ Whether there is an opening in the same wall just beside the bench, or a door. The wall may end there: a
     corner of a house is none. It is one when it goes on again a doorway's width further. ]]
local function besideADoor(env: any, frame: CFrame): boolean
	local function meets(x: number, y: number): (boolean, boolean)
		local from = frame:PointToWorldSpace(Vector3.new(x, y, WALL_LOOK))
		local hit = Workspace:Raycast(from, frame.ZVector * -(WALL_LOOK + 1.2), env.params)
		return hit ~= nil, hit ~= nil and isAWay(hit.Instance, env.root)
	end
	for _, side in { -1, 1 } do
		for _, off in BESIDE do
			local x = side * (HALF + off)
			local low, lowDoor = meets(x, KNEE)
			local high, highDoor = meets(x, CHEST)
			if lowDoor or highDoor then
				return true
			end
			if not low and not high then
				for _, gap in GAPS do
					if meets(x + side * gap, KNEE) then
						return true
					end
				end
				break
			end
		end
	end
	return false
end

--[[ Whether the bench would stand before an opening in the wall round the corner, next to one of its ends. Its body
     is solid, so what is left of the opening is what there is of it past the bench's front edge. With no wall there
     nothing closes the opening again, and one walks round. ]]
local function shutsADoor(env: any, frame: CFrame): boolean
	for _, side in { -1, 1 } do
		-- Where the opening began that the looks are in, nil in a wall.
		local began: number? = nil
		for z = 0.5 - BACK, FRONT + STAYS_OPEN, CORNER_STEP do
			local through = true
			for _, y in { KNEE, CHEST } do
				local eye = frame:PointToWorldSpace(Vector3.new(side * (HALF - 0.7), y, z))
				through = through and look(env, eye, eye + frame.XVector * side * (CORNER + 0.7)) == nil
			end
			if through then
				began = began or z
			else
				if began and began < FRONT and z - began > NARROW then
					return true
				end
				began = nil
			end
		end
	end
	return false
end

--[[ What the places round it are hemmed in by (StartPads.hemmedIn): somebody comes through a door in the wall
     round the corner, too. "Doorway" is no place for a bench and "Corridor" a dear one. ]]
local function hemmed(env: any, frame: CFrame): string?
	local eye = frame:PointToWorldSpace(Vector3.new(0, 3, FRONT + FRONT_ROOM / 2))
	local first = env.feet.hemmed(eye)
	if first == "Doorway" then
		return first
	end
	for _, side in { -1, 1 } do
		local beside = frame:PointToWorldSpace(Vector3.new(side * (HALF + 1.5), 3, FRONT + FRONT_ROOM / 2))
		if not look(env, eye, beside) and env.feet.hemmed(beside) == "Doorway" then
			return "Doorway"
		end
	end
	return first
end

-- ── one place ───────────────────────────────────────────────────────────────

--[[ What every place is asked, with a wall or without: whether the bench can stand on `frame`, which was
     reached from `place`. Answers the frame let down to its floor, what it costs and how far it is on foot;
     or nil, and why it will not do. Cheapest question first. `wall` is what is behind it, nil for nothing. ]]
local function testPlace(
	env: any,
	walked: any,
	place: any,
	frame: CFrame,
	wall: { [Instance]: boolean }?
): (CFrame?, number, number, string?)
	local settled, cost, wrong = levelFloor(env, frame)
	if not settled then
		return nil, 0, 0, wrong
	end
	for _, spawn in env.spawns do
		local own = settled:PointToObjectSpace(Vector3.new(spawn.X, settled.Position.Y, spawn.Z))
		if outside(own, LOW_CORNER, HIGH_CORNER) < RULES.Nearest then
			return nil, 0, 0, "spawn"
		end
	end
	if
		not emptyBox(env, settled, BENCH_LOW, BENCH_HIGH, wall)
		or not emptyBox(env, settled, ROOM_LOW, ROOM_HIGH)
	then
		return nil, 0, 0, "taken"
	end
	if shutsADoor(env, settled) then
		return nil, 0, 0, "doorway"
	end
	local foot = walkTo(env, walked, settled, place)
	if not foot or foot > RULES.Far + 1 then
		return nil, 0, 0, "far"
	elseif not headRoom(env, settled) then
		return nil, 0, 0, "low"
	end
	local narrow = hemmed(env, settled)
	-- Along the wall of a passage it leaves room to get by. In the middle of one it is a barricade.
	if narrow == "Doorway" or (narrow and not wall) then
		return nil, 0, 0, "doorway"
	end
	cost += priceOf(env, foot, settled.Position, settled.ZVector) + (if narrow then TIGHT else 0)
	cost += if inSight(env, settled) then 0 else HIDDEN
	return settled, cost, foot, nil
end

-- One at a wall: `at` is on the wall, and `out` the way out of it.
local function testWall(
	env: any,
	walked: any,
	place: any,
	at: Vector3,
	out: Vector3
): (CFrame?, number, number, string?, boolean?)
	local wall = facing(at, out)
	local frame = wall * CFrame.new(0, 0, BACK)
	if crowds(env, frame) then
		return nil, 0, 0, "kept"
	end
	local floor, _, wrong = floorAt(env, frame, 0, 0)
	if not floor then
		return nil, 0, 0, wrong
	end
	wall = wall.Rotation + Vector3.new(at.X, floor.Y, at.Z)
	local proud, parts, price, why, breaks = wallBehind(env, wall)
	if not proud then
		return nil, 0, 0, why
	elseif besideADoor(env, wall) then
		return nil, 0, 0, "doorway"
	end
	local settled, cost, foot, no =
		testPlace(env, walked, place, wall * CFrame.new(0, 0, BACK + proud + 0.04), parts)
	return settled, cost + price, foot, no, breaks
end

-- One in the open. Round one end of it at least there has to be a way past.
local function testFree(env: any, walked: any, place: any, out: Vector3): (CFrame?, number, number, string?)
	local frame = facing(place.floor, out)
	if crowds(env, frame) then
		return nil, 0, 0, "kept"
	end
	local middle = frame:PointToWorldSpace(Vector3.new(0, 1.5, 0))
	local function open(side: number): boolean
		if look(env, middle, frame:PointToWorldSpace(Vector3.new(side * (HALF + 5), 1.5, 0))) then
			return false
		end
		-- And floor to walk on. Over a drop a ray meets nothing either.
		for _, off in { 1, 2.5, 4 } do
			local floor = floorAt(env, frame, side * (HALF + off), 0)
			if not floor or math.abs(floor.Y - frame.Position.Y) > KERB then
				return false
			end
		end
		return true
	end
	if not open(1) and not open(-1) then
		return nil, 0, 0, "taken"
	end
	return testPlace(env, walked, place, frame, nil)
end

-- ── the walk ────────────────────────────────────────────────────────────────

-- Whether the straight way from one place to the next goes through a bench on `frame`, or too near it to get by.
local function crosses(frame: CFrame, from: Vector3, to: Vector3): boolean
	for part = 0, 1, 0.1 do
		if outside(frame:PointToObjectSpace(from:Lerp(to, part)), LOW_CORNER, HIGH_CORNER) < 1 then
			return true
		end
	end
	return false
end

--[[ Every place a survivor gets to within Far studs on foot, nearest first. "Foot" as they walk, "Legs" with
     a jump up or down, "Fall" down whatever there is. `foot` is the straight way plus every detour. With a
     `bench` nobody goes through that one: it is not in the world yet. And then it goes to the places of `before`
     alone, however far round: by the length of the way, the last ones behind any bench would be lost. ]]
local function walk(env: any, how: string, bench: CFrame?, before: any?): any
	local start = env.start
	local first = { ix = 0, iz = 0, floor = start, foot = 0, steps = 0 }
	local places = { first }
	local grid = { ["0,0"] = first }
	local head = 1
	while head <= #places do
		local from = places[head]
		head += 1
		for _, way in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
			local ix, iz = from.ix + way[1], from.iz + way[2]
			local key = ix .. "," .. iz
			local steps = from.steps + 1
			local foot = Vector3.new(ix, 0, iz).Magnitude * PITCH
				+ (steps - math.abs(ix) - math.abs(iz)) * PITCH
			if grid[key] then
				continue
			elseif if before then not before.grid[key] else foot > RULES.Far + PITCH then
				continue
			end
			local over = Vector3.new(start.X + ix * PITCH, from.floor.Y, start.Z + iz * PITCH)
			if bench and crosses(bench, from.floor, over) then
				continue
			end
			local floor
			if how == "Foot" then
				floor = env.feet.step(from.floor, over)
			else
				floor = env.feet.leap(from.floor, over, if how == "Fall" then FALL else nil)
			end
			if floor then
				local place = { ix = ix, iz = iz, floor = floor, foot = foot, steps = steps }
				grid[key] = place
				table.insert(places, place)
			end
		end
		pause()
	end
	return { places = places, grid = grid }
end

-- ── the choice ──────────────────────────────────────────────────────────────

--[[ Whether a bench in the open would stand across the only way to somewhere: with it there, the same walk gets to
     fewer places. Those right beside it do not count, for the walk goes in steps of PITCH. ]]
local function cutsOff(env: any, walked: any, how: string, frame: CFrame): boolean
	local past = walk(env, how, frame, walked)
	local lost = 0
	for key, place in walked.grid do
		if
			not past.grid[key]
			and outside(frame:PointToObjectSpace(place.floor), LOW_CORNER, HIGH_CORNER) > 3.5
		then
			lost += 1
		end
	end
	return lost > CUT_MOST
end

type Candidate = {
	place: any,
	at: Vector3,
	out: Vector3,
	least: number,
	order: number,
}

--[[ A place at every wall the walk went by. A wall need not stand square to the grid: its own normal says how
     the bench is turned, and the ray only that it is there. ]]
local function wallsAlong(env: any, walked: any): { Candidate }
	local list: { Candidate } = {}
	local seen: { [string]: number } = {}
	for _, place in walked.places do
		if place.foot >= RULES.Nearest - PITCH / 2 then
			for way = 0, WAYS - 1 do
				local angle = way * math.pi * 2 / WAYS
				local toward = Vector3.new(math.cos(angle), 0, math.sin(angle))
				local hit = Workspace:Raycast(place.floor + UP * EYE, toward * REACH, env.params)
				local out = if hit and math.abs(hit.Normal.Y) < 0.1 then flat(hit.Normal) else nil
				if not hit or not out or out:Dot(toward) > -0.35 or not isWall(env, hit.Instance) then
					continue
				end
				local along = UP:Cross(out)
				for _, aside in ASIDE do
					local at = hit.Position + along * aside
					at = Vector3.new(at.X, place.floor.Y, at.Z)
					local key = string.format(
						"%d,%d,%d,%d,%d",
						math.round(at.X),
						math.round(at.Z),
						math.round(at.Y / 2),
						math.round(out.X * 8),
						math.round(out.Z * 8)
					)
					local foot = place.foot + math.max(flatDistance(place.floor, at) - STAND, 0)
					local least = priceOf(env, foot, at, out)
					local before = seen[key]
					if not before then
						table.insert(
							list,
							{ place = place, at = at, out = out, least = least, order = #list }
						)
						seen[key] = #list
					elseif least < list[before].least then
						list[before] =
							{ place = place, at = at, out = out, least = least, order = list[before].order }
					end
				end
			end
		end
		pause()
	end
	return list
end

--[[ In the open, turned to the start: by an eighth of a circle, as things on a map stand. ]]
local function openPlaces(env: any, walked: any): { Candidate }
	local list: { Candidate } = {}
	for _, place in walked.places do
		local home = flat(env.start - place.floor)
		if home and place.foot >= RULES.Nearest then
			local eighth = math.round(math.atan2(home.Z, home.X) / (math.pi / 4)) * math.pi / 4
			local out = Vector3.new(math.cos(eighth), 0, math.sin(eighth))
			table.insert(list, {
				place = place,
				at = place.floor,
				out = out,
				least = priceOf(env, place.foot, place.floor, out),
				order = #list,
			})
		end
	end
	return list
end

-- What there is, best first: how the team gets there, and whether there is a wall behind it.
local PASSES = table.freeze({
	{ how = "Foot", free = false },
	{ how = "Legs", free = false },
	{ how = "Foot", free = true },
	{ how = "Fall", free = false },
	{ how = "Legs", free = true },
	{ how = "Fall", free = true },
})

local function best(
	env: any,
	walked: any,
	how: string,
	free: boolean,
	refused: { [string]: number }
): (CFrame?, number, boolean)
	local list = if free then openPlaces(env, walked) else wallsAlong(env, walked)
	table.sort(list, function(a, b): boolean
		if a.least ~= b.least then
			return a.least < b.least
		end
		return a.order < b.order
	end)
	local found: CFrame? = nil
	local foundCost, foundFoot, foundPosts = math.huge, 0, free
	for index, candidate in list do
		-- In the order of the least they can cost: nothing after this can win.
		if candidate.least >= foundCost or index > MOST_TESTS then
			break
		end
		local frame, cost, foot, why, breaks
		if free then
			frame, cost, foot, why = testFree(env, walked, candidate.place, candidate.out)
		else
			frame, cost, foot, why, breaks =
				testWall(env, walked, candidate.place, candidate.at, candidate.out)
		end
		if free and frame and cost < foundCost and cutsOff(env, walked, how, frame) then
			frame, why = nil, "across"
		end
		if frame and cost < foundCost then
			found, foundCost, foundFoot, foundPosts = frame, cost, foot, free or breaks == true
		elseif not frame then
			refused[why or "taken"] = (refused[why or "taken"] or 0) + 1
		end
		pause()
	end
	return found, foundFoot, foundPosts
end

-- ── the author's part ───────────────────────────────────────────────────────

-- Over the bench's top, where a look for a ceiling begins.
local TOP_OVER = 3.2

-- Its middle, turned as it is, and how far its top is over that.
export type Mark = { frame: CFrame, high: number }

--[[ Where the bench stands for a part at `mark`, or nil and why it cannot, as the end of a sentence. The
     floor is looked for from the part's middle, which is under any ceiling it is under, and only then from
     over its top: it may be a plate that somebody has let into the floor. ]]
local function atMark(env: any, mark: Mark): (CFrame?, string?)
	local out = flat(mark.frame.LookVector) or flat(mark.frame.UpVector) or Vector3.zAxis
	local from = mark.frame.Position
	local function down(rise: number): RaycastResult?
		return Workspace:Raycast(from + UP * rise, UP * -(RULES.FloorReach + rise), env.params)
	end
	local hit = down(0.5) or down(mark.high + 2)
	if not hit then
		return nil, string.format("there is no floor within %d studs under it", RULES.FloorReach)
	end
	local whole = facing(hit.Position, out)
	local why = "something solid is where the bench would stand"
	for step = 0, NUDGES do
		local frame = whole * CFrame.new(0, 0, step * NUDGE / NUDGES)
		local over = frame.Position + UP * 2.2
		local floor = Workspace:Raycast(over, UP * -(2.2 + MARK_STEP), env.params)
		local before = Workspace:Raycast(over + out * STAND, UP * -(2.2 + MARK_STEP), env.params)
		if not floor or not before then
			why = "there is no floor to stand on in front of it"
			continue
		end
		frame = frame.Rotation + floor.Position
		--[[ Solid things only: what else the author has put there is their own business. Nor is all of its
		     width asked for, for the tool wall is wider than what one bumps into. ]]
		local low = Vector3.new(0.7 - HALF, LITTER + 0.3, 0.2 - BACK)
		local clear = true
		for _, y in { low.Y, 2, 3.4 } do
			for _, z in { low.Z, 0, FRONT - 0.1 } do
				local left = frame:PointToWorldSpace(Vector3.new(low.X, y, z))
				local right = frame:PointToWorldSpace(Vector3.new(-low.X, y, z))
				clear = clear and not look(env, left, right) and not look(env, right, left)
			end
		end
		for _, x in { low.X, 0, -low.X } do
			local back = frame:PointToWorldSpace(Vector3.new(x, 2, low.Z))
			local front = frame:PointToWorldSpace(Vector3.new(x, 2, STAND + 0.8))
			clear = clear and not look(env, back, front) and not look(env, front, back)
		end
		if clear then
			local overlap = OverlapParams.new()
			overlap.FilterType = Enum.RaycastFilterType.Exclude
			overlap.FilterDescendantsInstances = env.overlap.FilterDescendantsInstances
			overlap.RespectCanCollide = true
			local box = frame * CFrame.new(0, 2, (FRONT - BACK) / 2)
			for _, part in Workspace:GetPartBoundsInBox(box, Vector3.new(2, 2, 2), overlap) do
				-- Rays go past the inside of a solid block they start and end in.
				local own = part.CFrame:PointToObjectSpace(box.Position)
				local half = part.Size / 2
				if math.abs(own.X) < half.X and math.abs(own.Y) < half.Y and math.abs(own.Z) < half.Z then
					clear = clear and part:IsA("MeshPart")
				end
			end
		end
		if clear then
			return frame, nil
		end
		why = "something solid is where the bench would stand"
	end
	return nil, why
end

-- Whether there is nothing at the back of a bench the author has placed: its tool wall then needs its posts.
local function standsFree(env: any, frame: CFrame): boolean
	local met = 0
	for _, x in { -3.6, 0, 3.6 } do
		local from = frame:PointToWorldSpace(Vector3.new(x, HEAD, 0.5 - BACK))
		met += if look(env, from, from - frame.ZVector * 2) then 1 else 0
	end
	return met < 2
end

--[[ What there is to say about a place its author chose, for them alone: it is taken all the same. As the ends of the
     line that says where the bench stands. ]]
local function doubts(env: any, frame: CFrame): string
	local said = ""
	for _, at in
		{
			{ HALF - 0.4, 0.4 - BACK },
			{ 0.4 - HALF, 0.4 - BACK },
			{ HALF - 0.4, FRONT },
			{ 0.4 - HALF, FRONT },
		}
	do
		local from = frame:PointToWorldSpace(Vector3.new(at[1], TOP_OVER, at[2]))
		if Workspace:Raycast(from, UP * (HIGH - 0.2 - TOP_OVER), env.params) then
			said ..= string.format(
				" The ceiling there is lower than its tool wall, which is %d studs high.",
				math.ceil(HIGH)
			)
			break
		end
	end
	if env.feet then
		local walked = walk(env, "Legs")
		local stand = frame:PointToWorldSpace(Vector3.new(0, 0, STAND))
		-- Further off than the walk goes nothing can be told.
		if flatDistance(stand, env.start) < RULES.Far - PITCH and not walkTo(env, walked, frame) then
			said ..= " Nobody can walk there from the start."
		end
	end
	return said
end

-- ── the search ──────────────────────────────────────────────────────────────

-- Why a place would not do, as `said` puts it: "12 " and one of these.
local REFUSED = table.freeze({
	kept = "on or beside something the map needs",
	uneven = "on uneven floor or over an edge",
	foreign = "not part of the map",
	taken = "with something in the way",
	doorway = "in or beside a doorway",
	across = "across the only way",
	short = "with too little wall behind",
	spawn = "too near a spawn",
	far = "nobody can walk to",
	low = "too low",
	wet = "under water",
})

local function reasons(refused: { [string]: number }): string
	local list = {}
	local all = 0
	for why, count in refused do
		table.insert(list, { why = why, count = count })
		all += count
	end
	table.sort(list, function(a, b): boolean
		if a.count ~= b.count then
			return a.count > b.count
		end
		return a.why < b.why
	end)
	if all == 0 then
		return "no places to look at"
	end
	local words = {}
	for index = 1, math.min(#list, 4) do
		table.insert(
			words,
			string.format("%d %s", list[index].count, REFUSED[list[index].why] or list[index].why)
		)
	end
	return string.format("%d places looked at: %s", all, table.concat(words, ", "))
end

local function spoken(position: Vector3): string
	return string.format(
		"(%d, %d, %d)",
		math.round(position.X),
		math.round(position.Y),
		math.round(position.Z)
	)
end

local function run(search: Search, map: string, root: Instance, spawns: { Vector3 }, own: boolean, given: any)
	local feet = StartPads.feet(root, spawns, true, own)
	local env: any = {
		root = root,
		spawns = spawns,
		ahead = given.ahead,
	}
	local byHand = string.format(
		'To choose the place yourself, put one part called "%s" there, inside the map\'s model: its front face says '
			.. "where one stands to work.",
		RULES.PartName
	)

	local marks = given.marks
	if #marks > 0 then
		local eyes = feet
			or StartPads.feet(root, { marks[1].frame.Position + UP * (marks[1].high + 0.5) }, true, true)
		if eyes then
			env.params, env.overlap = eyes.params, eyes.overlap
			env.feet, env.start = feet, if feet then feet.start else nil
			local from = if feet then feet.start else spawns[1]
			local order = {}
			for index, mark in marks do
				local away = if from then (mark.frame.Position - from).Magnitude else 0
				table.insert(order, { mark = mark, away = away, index = index })
			end
			table.sort(order, function(a, b): boolean
				if a.away ~= b.away then
					return a.away < b.away
				end
				return a.index < b.index
			end)
			for index, entry in order do
				local frame, why = atMark(env, entry.mark)
				if frame then
					search.spot = { frame = frame, free = standsFree(env, frame), marked = true, walk = 0 }
					local more = if #marks > 1
						then string.format(
							" There are %d of them and a map has one workbench: this is %s.",
							#marks,
							if index == 1 then "the one nearest to the start" else "the nearest that will do"
						)
						else ""
					table.insert(
						search.said,
						string.format(
							'%s: in Classic and Campaign the workbench stands at the map\'s part "%s", at %s.%s%s',
							map,
							RULES.PartName,
							spoken(frame.Position),
							more,
							doubts(env, frame)
						)
					)
					return
				end
				table.insert(
					search.said,
					string.format(
						'%s: the workbench cannot stand at the map\'s part "%s" at %s: %s. The game looks for a place itself.',
						map,
						RULES.PartName,
						spoken(entry.mark.frame.Position),
						tostring(why)
					)
				)
			end
		end
	end

	if not feet then
		table.insert(
			search.said,
			string.format(
				"%s: no workbench, because there is no floor under any spawn to look from. %s",
				map,
				byHand
			)
		)
		return
	end
	env.feet, env.params, env.overlap = feet, feet.params, feet.overlap
	env.start, env.any = feet.start, feet.any
	env.keepOffs = keepOffs(env)

	local walks: { [string]: any } = {}
	local refused: { [string]: number } = {}
	for _, pass in PASSES do
		walks[pass.how] = walks[pass.how] or walk(env, pass.how)
		local frame, foot, posts = best(env, walks[pass.how], pass.how, pass.free, refused)
		if frame then
			search.spot = { frame = frame, free = posts, marked = false, walk = foot }
			table.insert(
				search.said,
				string.format(
					"%s: in Classic and Campaign the workbench stands %s at %s, %d studs on foot from the start%s. %s",
					map,
					if pass.free then "free" else "against a wall",
					spoken(frame.Position),
					math.round(foot),
					if pass.free
						then string.format(", for no wall there would do (%s)", reasons(refused))
						else "",
					byHand
				)
			)
			return
		end
	end
	table.insert(
		search.said,
		string.format(
			"%s: no workbench, because there is no place for one within %d studs of the start (%s). %s",
			map,
			RULES.Far,
			reasons(refused),
			byHand
		)
	)
end

--[[ A search on the map `root`, not begun yet. `spawns` is where every survivor of a team starts, `own` when
     those are the map's own; `marks` where the author's parts were; `ahead` points nothing may stand on
     that no part of the map says. ]]
function BenchSpot.search(
	map: string,
	root: Instance,
	spawns: { Vector3 },
	own: boolean,
	marks: { Mark },
	ahead: { Vector3 }
): Search
	local search: any = { done = false, spot = nil, said = {}, spent = 0 }
	search.thread = coroutine.create(function()
		run(search, map, root, spawns, own, { marks = marks, ahead = ahead })
	end)
	return search
end

--[[ Goes on with it for about so many seconds. True once it is done; then `spot` is the place, or nil. ]]
function BenchSpot.step(search: Search, seconds: number): boolean
	if search.done then
		return true
	end
	local began = os.clock()
	due = began + seconds
	local ok, why = coroutine.resume(search.thread)
	due = math.huge
	search.spent += os.clock() - began
	if not ok then
		search.done = true
		search.spot = nil
		table.insert(
			search.said,
			"the search for the workbench's place failed, so there is none: " .. tostring(why)
		)
	elseif coroutine.status(search.thread) == "dead" then
		search.done = true
	end
	return search.done
end

function BenchSpot.finish(search: Search)
	BenchSpot.step(search, math.huge)
end

--[[ How far `point` is from a bench standing on `frame`, 0 inside it. ]]
function BenchSpot.distance(frame: CFrame, point: Vector3): number
	return outside(frame:PointToObjectSpace(point), LOW_CORNER, HIGH_CORNER)
end

--[[ Whether an item lying at `point` would be in it, against it, or under the feet of whoever works at it. ]]
function BenchSpot.isInWay(frame: CFrame, point: Vector3): boolean
	return BenchSpot.distance(frame, point) < OFF_ITEM
		or outside(frame:PointToObjectSpace(point), LOW_CORNER, ROOM_CORNER) <= 0
end

return BenchSpot
