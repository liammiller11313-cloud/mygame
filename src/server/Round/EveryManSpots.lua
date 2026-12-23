--!nonstrict
--[[
	EveryManSpots — where people stand in EVERY MAN FOR THEMSELVES: at the start, when they come
	back, the middle of the light, and where a drop may land.

	A plain module EveryManService requires, not a registered service. It moves nobody.

	── WHAT A SPOT IS ──────────────────────────────────────────────────────────
	Floor of the map with room for a body on it, from which somebody can WALK to the map's own
	spawn and back. Both ways, because one is not enough: a roof lets you drop down from it and a
	pit lets you drop into it. Everything here hangs together through that one place, so any spot
	can be walked to from any other, the light's middle can be any of them, and which one is
	rolled again every round without asking for a path.

	Three ways of knowing it, the first that finds enough:
	  1. The map's own places (Campaign/Sites: drop points, item pads, the route, spawn nodes)
	     and Roblox's pathfinder.
	  2. The walk of Campaign/Maze, step by step from the spawn. First on a FIND THE WAY OUT
	     map, whose tagged parts may lie on top of its ceiling.
	  3. The places as they are, said once in the Output.
	And under all of them the map's own survivor spawns.

	Looked for once per loaded map: a few thousand rays, before anybody has a body.
]]

local CollectionService = game:GetService("CollectionService")
local PathfindingService = game:GetService("PathfindingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CampaignConfig = require(Shared.Config.CampaignConfig)
local EveryManConfig = require(Shared.Config.EveryManConfig)
local RaycastUtil = require(Shared.Util.RaycastUtil)
local Registry = require(Shared.Util.Registry)

local Support = require(script.Parent.Parent.Events.Support)
local Maze = require(script.Parent.Campaign.Maze)
local ModelKit = require(script.Parent.Campaign.ModelKit)
local Sites = require(script.Parent.Campaign.Sites)

local LIGHT = EveryManConfig.Light

-- A survivor's legs, as the infected's paths ask for them (InfectedBrain).
local AGENT = { AgentRadius = 2, AgentHeight = 5, AgentCanJump = true }
local PATH_SECONDS = 3.5 -- for all the paths of a map together
local MOST_SPOTS = 28
local APART = 12 -- closer than this two spots are one
local ENOUGH = 12 -- places with open air over them; with fewer the covered ones count as well
local FLOOR_DROP = 12

-- A body: how wide and tall, and what may lie on the floor under it.
local BODY = Vector3.new(3.5, 4.6, 3.5)
local KERB = 0.9
-- Over the floor, as LevelService puts survivors down; lower under a low ceiling.
local STAND, STAND_LEAST = 6, 3.4
local HEAD = 2 -- a root under what stops a head

-- Round the middle of the light, for whoever comes back when it is small.
local RINGS = { 12, 22, 34, 50 }
local BEARINGS = 8
local STOREY = 10
local INNER_WALK = 80 -- a maze's: studs on foot from the middle
local INNER_APART = 8

export type Spot = { at: Vector3, wide: boolean }
export type Found = {
	root: Instance,
	hub: Vector3,
	spots: { Spot },
	drops: { Vector3 },
	walk: any, -- Campaign/Maze's survey, on a map that needed it
	how: string,
}

local EveryManSpots = {}

local kept: Found? = nil

local function flat(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end
EveryManSpots.flat = flat

-- ── pure: tested without a map ──────────────────────────────────────────────

--[[ Up to `count` of `points`, as far from each other as they go: `first`, then always the one
     furthest from all that are taken. Never one twice, and never two closer than `apart`. ]]
function EveryManSpots.spread(points: { Vector3 }, count: number, first: number, apart: number?): { Vector3 }
	if #points == 0 or count < 1 then
		return {}
	end
	local least = apart or 0.5
	local from = math.clamp(first, 1, #points)
	local taken = { points[from] }
	local gap = table.create(#points, math.huge)
	while #taken < count do
		local last = taken[#taken]
		local best, bestGap = nil, least
		for index, point in points do
			gap[index] = math.min(gap[index], (point - last).Magnitude)
			if gap[index] >= bestGap then
				best, bestGap = index, gap[index]
			end
		end
		if not best then
			break
		end
		table.insert(taken, points[best])
	end
	return taken
end

--[[ The middle of the light: one of the third of the spots nearest to all the others, one with
     room round it if there is one. ]]
function EveryManSpots.middle(spots: { Spot }, rng: Random): Vector3?
	local ranked = {}
	for index, spot in spots do
		local total = 0
		for _, other in spots do
			total += flat(spot.at, other.at)
		end
		table.insert(ranked, { spot = spot, total = total, index = index })
	end
	table.sort(ranked, function(a, b)
		return if a.total ~= b.total then a.total < b.total else a.index < b.index
	end)
	local wide, any = {}, {}
	for order = 1, math.min(math.max(math.ceil(#ranked / 3), 1), #ranked) do
		local spot = ranked[order].spot
		table.insert(any, spot.at)
		if spot.wide then
			table.insert(wide, spot.at)
		end
	end
	local pool = if #wide > 0 then wide else any
	return if #pool > 0 then pool[rng:NextInteger(1, #pool)] else nil
end

--[[ Where somebody comes back: of `points`, only those within `radius` of `centre` when there is
     one; the furthest from the nearest of `living`; and one a rival within FarSight can see
     (`seen`) only when every one is seen. One of the best three, so that nobody can wait there.
     nil when the light holds none of them. ]]
function EveryManSpots.choose(
	points: { Vector3 },
	living: { Vector3 },
	centre: Vector3?,
	radius: number?,
	seen: (Vector3, Vector3) -> boolean,
	rng: Random
): Vector3?
	local ranked = {}
	for index, point in points do
		if centre and radius and flat(point, centre) > radius then
			continue
		end
		local nearest = math.huge
		for _, rival in living do
			nearest = math.min(nearest, (rival - point).Magnitude)
		end
		table.insert(ranked, { at = point, nearest = nearest, index = index })
	end
	table.sort(ranked, function(a, b)
		return if a.nearest ~= b.nearest then a.nearest > b.nearest else a.index < b.index
	end)
	-- The furthest first, and no more rays than it takes to have three to choose from.
	local hidden = {}
	for _, entry in ranked do
		local watched = false
		for _, rival in living do
			if (rival - entry.at).Magnitude <= EveryManConfig.Back.FarSight and seen(rival, entry.at) then
				watched = true
				break
			end
		end
		-- Right beside somebody is no place either, round the corner or not, while there is a better one.
		if not watched and (#hidden == 0 or entry.nearest >= hidden[1].nearest * 0.5) then
			table.insert(hidden, entry)
			if #hidden == 3 then
				break
			end
		end
	end
	if #hidden > 0 then
		return hidden[rng:NextInteger(1, #hidden)].at
	end
	return if ranked[1] then ranked[1].at else nil
end

--[[ Where a drop is fairest: the point whose nearest and furthest living player are the least
     apart, and not within 40 studs of anybody if there is one. ]]
function EveryManSpots.fairest(points: { Vector3 }, living: { Vector3 }): Vector3?
	local best, bestScore = nil, math.huge
	for _, point in points do
		local near, far = math.huge, 0
		for _, one in living do
			local gap = flat(one, point)
			near, far = math.min(near, gap), math.max(far, gap)
		end
		local score = if #living == 0 then 0 else far - near + (if near < 40 then 10000 else 0)
		if score < bestScore then
			best, bestScore = point, score
		end
	end
	return best
end

-- ── the map ─────────────────────────────────────────────────────────────────

-- What is no part of the map: bodies, the horde and what is left of it.
local function notMap(): { Instance }
	local out: { Instance } = {}
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(out, player.Character)
		end
	end
	for _, name in { "Infected", "FL_Gore" } do
		local folder = Workspace:FindFirstChild(name)
		if folder then
			table.insert(out, folder)
		end
	end
	return out
end

-- Whether a body fits on `floor`: nothing solid in its box, but for what a foot steps over.
local function fits(floor: Vector3, ignore: { Instance }): boolean
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	overlap.FilterDescendantsInstances = ignore
	overlap.RespectCanCollide = true
	local box = CFrame.new(floor + Vector3.yAxis * (KERB + BODY.Y / 2))
	return #Workspace:GetPartBoundsInBox(box, BODY, overlap) == 0
end

local function sees(from: Vector3, floor: Vector3, ignore: { Instance }): boolean
	return RaycastUtil.hasLineOfSight(from + Vector3.yAxis * 1.5, floor + Vector3.yAxis * 4.5, ignore)
end

-- One path. nil when the pathfinder has no answer at all, which is not the same as no way.
local function canWalk(from: Vector3, to: Vector3): boolean?
	local path = PathfindingService:CreatePath(AGENT)
	local ok = pcall(function()
		path:ComputeAsync(from + Vector3.yAxis * 2, to + Vector3.yAxis * 2)
	end)
	if not ok then
		return nil
	end
	return path.Status == Enum.PathStatus.Success
end

-- Which of `points` have a way to `hub` and back, by their place in the list. All at once: each path waits for the engine.
local function connected(points: { Vector3 }, hub: Vector3): { [number]: boolean }
	local good: { [number]: boolean } = {}
	local open = #points
	for index, point in points do
		task.spawn(function()
			local ok, both = pcall(function()
				return flat(point, hub) < 2 or (canWalk(point, hub) == true and canWalk(hub, point) == true)
			end)
			good[index] = ok and both == true
			open -= 1
		end)
	end
	local giveUp = os.clock() + PATH_SECONDS
	while open > 0 and os.clock() < giveUp do
		task.wait(0.1)
	end
	return table.clone(good)
end

local function spawnFloors(): { Vector3 }
	local level = Registry.find("LevelService")
	local out = {}
	if level then
		for slot = 1, 8 do
			local ok, frame = pcall(level.getSurvivorSpawnCFrame, level, slot)
			if ok and typeof(frame) == "CFrame" then
				local floor = ModelKit.groundBelow(frame.Position, {}, FLOOR_DROP)
					or frame.Position - Vector3.yAxis * STAND
				table.insert(out, floor)
			end
		end
	end
	return out
end

-- The map's own places with room for a body, those under open air first and alone when they are enough.
local function places(root: Instance, ignore: { Instance }): { Spot }
	local airy: { Spot }, covered: { Spot } = {}, {}
	local function offer(floor: Vector3, wide: boolean, open: boolean)
		if fits(floor, ignore) then
			table.insert(if open then airy else covered, { at = floor, wide = wide })
		end
	end
	local ok, input = pcall(Sites.gather, root, 1)
	if ok then
		for _, candidate in input.candidates do
			offer(candidate.position, candidate.footprint == true, candidate.headroom == true)
		end
	end
	if #airy + #covered < ENOUGH then
		-- A map with places of its own for Campaign's towers gives those alone.
		for _, pad in CollectionService:GetTagged("FL_ItemSpawn") do
			if pad:IsA("BasePart") and pad:IsDescendantOf(root) then
				local floor = ModelKit.groundBelow(pad.Position, { pad }, FLOOR_DROP)
				if floor then
					offer(floor, false, false)
				end
			end
		end
	end
	if #airy < ENOUGH then
		table.move(covered, 1, #covered, #airy + 1, airy)
	end
	return airy
end

-- The walker's floor, a place every APART studs or so, each tried for room.
local function walked(root: Instance, ignore: { Instance }): (any, { Spot })
	local ok, survey = pcall(Maze.survey, root)
	if not ok or not survey then
		return nil, {}
	end
	local floors = {}
	for _, cell in survey.cells do
		table.insert(floors, cell.floor)
	end
	local out: { Spot } = {}
	local byFloor = {}
	for _, cell in survey.cells do
		byFloor[cell.floor] = cell
	end
	-- Twice as many as are wanted: some are corners and doorways.
	for _, floor in EveryManSpots.spread(floors, MOST_SPOTS * 2, #floors, APART) do
		local cost = survey.spot(byFloor[floor])
		if cost and fits(floor, ignore) then
			table.insert(out, { at = floor, wide = cost == 0 })
		end
	end
	return survey, out
end

local function thinned(spots: { Spot }): { Spot }
	local points = {}
	for _, spot in spots do
		table.insert(points, spot.at)
	end
	local out = {}
	for _, point in EveryManSpots.spread(points, MOST_SPOTS, 1, APART) do
		table.insert(out, spots[table.find(points, point) :: number])
	end
	return out
end

--[[ The spots of the live map, for a round of `players`. Kept until another map is loaded. May take
     PATH_SECONDS twice, the first time. ]]
function EveryManSpots.find(root: Instance, players: number): Found
	if kept and kept.root == root and #kept.spots >= players then
		return kept
	end
	kept = nil
	local ignore = notMap()
	local floors = spawnFloors()
	local need = players + 2
	local found: Found = {
		root = root,
		hub = floors[1] or root:GetPivot().Position,
		spots = {},
		drops = {},
		walk = nil,
		how = "walked",
	}

	local raw: { Spot } = {}
	if CampaignConfig.wayOut() then
		found.walk, found.spots = walked(root, ignore)
	end
	if #found.spots < need then
		raw = thinned(places(root, ignore))
		local points = {}
		for _, spot in raw do
			table.insert(points, spot.at)
		end
		-- And the drop points themselves, whatever the thinning kept.
		local first = #points
		for _, part in Support.dropPoints() do
			local floor = ModelKit.groundBelow(part.Position, { part }, FLOOR_DROP)
			if floor and #points - first < MOST_SPOTS then
				table.insert(points, floor)
			end
		end
		local good = connected(points, found.hub)
		local count = 0
		for index = 1, first do
			count += if good[index] then 1 else 0
		end
		--[[ The spawn may be shut in (a door the team has to open). Then nearly nothing has a way
		     there, and the map hangs together through its middle instead. ]]
		if count < need and count * 3 < first and first >= need then
			local hub = EveryManSpots.middle(raw, Random.new(1)) :: Vector3
			local again = connected(points, hub)
			local better = 0
			for index = 1, first do
				better += if again[index] then 1 else 0
			end
			if better > count then
				good, count, found.hub = again, better, hub
			end
		end
		if count >= need or count > #found.spots then
			found.spots, found.how = {}, "paths"
			for index, spot in raw do
				if good[index] then
					table.insert(found.spots, spot)
				end
			end
		end
		for index = first + 1, #points do
			if good[index] then
				table.insert(found.drops, points[index])
			end
		end
	else
		-- A drop point of a maze counts where the walker stood beside it, on its own storey.
		for _, part in Support.dropPoints() do
			local cell = Maze.nearest(found.walk, part.Position, 8)
			if cell then
				table.insert(found.drops, cell.floor)
			end
		end
	end
	if #found.spots < need and not found.walk then
		local survey, steps = walked(root, ignore)
		if #steps > #found.spots then
			found.walk, found.spots, found.how = survey, steps, "walked"
		end
	end
	if #found.spots < need and #raw > #found.spots then
		found.spots, found.how = raw, "UNTESTED"
	end
	found.spots = thinned(found.spots)
	for _, floor in floors do
		if #found.spots >= need then
			break
		end
		table.insert(found.spots, { at = floor, wide = false })
		found.how ..= " +spawn"
	end

	kept = found
	print(
		string.format(
			"[EveryMan] %s: %d spots, %d drop points (%s)",
			root.Name,
			#found.spots,
			#found.drops,
			found.how
		)
	)
	if string.find(found.how, "UNTESTED") then
		warn("[EveryMan] nothing says which spots of this map can be walked to; all of them are used")
	end
	return found
end

--[[ A round on these spots: where each player starts, the middle of the light, and how wide it is
     at first: out to the furthest spot and a little more. ]]
function EveryManSpots.open(found: Found, players: number, rng: Random): ({ Vector3 }, Vector3, number)
	local points = {}
	for _, spot in found.spots do
		table.insert(points, spot.at)
	end
	local starts = EveryManSpots.spread(points, players, rng:NextInteger(1, math.max(#points, 1)))
	-- Whoever comes first in the list is not always put down first.
	rng:Shuffle(starts)
	local middle = EveryManSpots.middle(found.spots, rng) or found.hub
	local reach = 0
	for _, point in points do
		reach = math.max(reach, flat(point, middle))
	end
	return starts, middle, math.clamp(reach + LIGHT.FirstSpare, LIGHT.FirstMin, LIGHT.FirstMax)
end

--[[ Spots close round the middle, for the last minutes, when the light holds none of the others.
     Asks for paths, so it is run beside the round and not in front of it. ]]
function EveryManSpots.inner(found: Found, middle: Vector3): { Vector3 }
	local ignore = notMap()
	local out = {}
	if found.walk then
		local cell = Maze.nearest(found.walk, middle, found.walk.pitch * 2)
		if cell then
			local onFoot = Maze.walkFrom(found.walk, cell)
			local floors = {}
			for _, other in found.walk.cells do
				if onFoot[other] and onFoot[other] <= INNER_WALK and fits(other.floor, ignore) then
					table.insert(floors, other.floor)
				end
			end
			return EveryManSpots.spread(floors, #RINGS * BEARINGS, 1, INNER_APART)
		end
	end
	local points = {}
	for _, radius in RINGS do
		for bearing = 0, BEARINGS - 1 do
			-- Each ring turned a little on from the one inside it.
			local angle = bearing * math.pi * 2 / BEARINGS + radius
			local over = middle + Vector3.new(math.cos(angle), 0, math.sin(angle)) * radius
			local floor = ModelKit.groundBelow(over, {}, STOREY)
			if floor and fits(floor, ignore) then
				table.insert(points, floor)
			end
		end
	end
	for index, good in connected(points, middle) do
		if good then
			table.insert(out, points[index])
		end
	end
	return out
end

-- Whether a rival whose body is at `from` has a clear line to somebody standing on `floor`.
function EveryManSpots.watcher(): (Vector3, Vector3) -> boolean
	local ignore = notMap()
	return function(from: Vector3, floor: Vector3): boolean
		return sees(from, floor, ignore)
	end
end

-- The frame a body is put down on: over `floor`, as LevelService does it, looking toward `middle`.
function EveryManSpots.frameAt(floor: Vector3, middle: Vector3): CFrame
	local params = RaycastUtil.excluding(notMap())
	params.RespectCanCollide = true
	local over = Workspace:Raycast(floor + Vector3.yAxis, Vector3.yAxis * (STAND + HEAD), params)
	local height = if over then math.clamp(over.Position.Y - floor.Y - HEAD, STAND_LEAST, STAND) else STAND
	local at = floor + Vector3.yAxis * height
	local look = Vector3.new(middle.X - floor.X, 0, middle.Z - floor.Z)
	return if look.Magnitude > 1 then CFrame.lookAt(at, at + look) else CFrame.new(at)
end

return EveryManSpots
