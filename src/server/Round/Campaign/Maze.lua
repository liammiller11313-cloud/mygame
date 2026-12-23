--!nonstrict
--[[
	Maze — the way through a FIND THE WAY OUT map, walked on foot by the server,
	and where the work lights and what their puzzles ask for go in it.

	A plain module CampaignService requires, not a registered service. It builds
	nothing, changes nothing and never yields.

	── WHY IT WALKS ────────────────────────────────────────────────────────────
	In a maze a straight line says nothing about how far a place is or whether
	anybody can get there, and this map's tagged nodes and pads may lie on top of
	its ceiling (docs/MAPS_AND_CRATES.md). What can be trusted is where the team
	spawns. So `survey` sets out from there by the steps a survivor's feet take
	(StartPads.feet), and everything is put on floor it reached: that is what
	"reachable" means on this map.

	── WHAT IT COSTS ───────────────────────────────────────────────────────────
	A few thousand rays, once per loaded map: the survey is kept until another map
	is asked about. Nearest on foot is walked first, so one that is cut short is
	smaller and never wrong.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CampaignConfig = require(Shared.Config.CampaignConfig)
local DirectorConfig = require(Shared.Config.DirectorConfig)
local Registry = require(Shared.Util.Registry)
local StartPads = require(script.Parent.Parent.Parent.Level.StartPads)
local Types = require(script.Parent.Types)

local MAZE = CampaignConfig.Maze

local UP = Vector3.yAxis
local TAG_PADS = { "FL_ItemSpawn", DirectorConfig.ItemPlacement.SpawnPads.Tag }

-- Every spawn is asked for: one of them may stand over nothing.
local SLOTS = 8
-- In this order always, so a map gives the same walk every time.
local WAYS = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }
-- Two floors of one place this close in height are one floor.
local SAME_FLOOR = 1.5
-- And `nearest` takes no floor further over or under a point than this.
local SAME_STOREY = 6
-- Fewer than this is not a maze anybody can be sent through.
local TOO_FEW = 12

-- A light: how far on foot from another one at least, how far from an item pad, how much the dice may move it,
-- and how many places that pass are enough to choose from.
local ON_FOOT = 24
local PAD_CLEAR = 4
local JITTER = 18
local ENOUGH = 12
-- On a map with less walking than this the first light may stand nearer than FirstMin.
local SMALL = 120
local SMALL_FIRST = 0.3
-- What a place with walls close on most sides costs, once nothing better is left.
local BOXED = 60
-- How far the eight looks for a light's open side go, and at what height.
local LOOK = 14
local EYE = 3
-- A thing: how many places are kept and measured, and how far outside the circle it lies.
local THINGS = 6
local THING_TESTS = 40
local THING_CLEAR = 4
local THING_NEARER = 10
local ROOM_APART = 12

export type Cell = {
	floor: Vector3,
	part: BasePart,
	ix: number,
	iz: number,
	links: { Cell },
	walked: number, -- studs on foot from the start
}
export type Survey = {
	root: Instance,
	start: Cell,
	cells: { Cell }, -- nearest on foot first
	params: RaycastParams,
	spot: (Cell) -> (number?, string?), -- StartPads' testSpot: what the place costs, or nil and why not
	pitch: number,
	seconds: number, -- what the walk took
	longest: number,
}

local Maze = {}

local kept: Survey? = nil
local warned: { [string]: boolean } = {}

local function warnOnce(key: string, message: string)
	if warned[key] then
		return
	end
	warned[key] = true
	warn("[Maze] " .. message)
end

local function flatDistance(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

-- ── the walk ────────────────────────────────────────────────────────────────

local function spawnPoints(): { Vector3 }
	local level = Registry.find("LevelService")
	local points = {}
	if level and typeof(level.getSurvivorSpawnCFrame) == "function" then
		for slot = 1, SLOTS do
			local ok, frame = pcall(level.getSurvivorSpawnCFrame, level, slot)
			if ok and typeof(frame) == "CFrame" then
				table.insert(points, frame.Position)
			end
		end
	end
	return points
end

-- Every place the feet get to from their start, `pitch` apart, until there are MostCells or `deadline` (os.clock) is past.
local function walk(feet: any, pitch: number, deadline: number): { Cell }
	local start: Cell = { floor = feet.start, part = feet.part, ix = 0, iz = 0, links = {}, walked = 0 }
	local cells = { start }
	-- By place on the grid, and there by height: one floor may lie over another.
	local at: { [string]: { Cell } } = { ["0,0"] = { start } }
	local head = 1
	while head <= #cells and #cells < MAZE.MostCells and os.clock() < deadline do
		local from = cells[head]
		head += 1
		for _, way in WAYS do
			local ix, iz = from.ix + way[1], from.iz + way[2]
			local linked = false
			for _, other in from.links do
				linked = linked or (other.ix == ix and other.iz == iz)
			end
			if linked then
				continue
			end
			local over = Vector3.new(start.floor.X + ix * pitch, from.floor.Y, start.floor.Z + iz * pitch)
			-- A step that fails is not marked: the place may be reached from another side.
			local floor, part = feet.step(from.floor, over)
			if not floor or not part then
				continue
			end
			local key = ix .. "," .. iz
			local here = at[key]
			if not here then
				here = {}
				at[key] = here
			end
			local cell: Cell? = nil
			for _, other in here do
				if math.abs(other.floor.Y - floor.Y) <= SAME_FLOOR then
					cell = other
				end
			end
			if not cell then
				cell =
					{ floor = floor, part = part, ix = ix, iz = iz, links = {}, walked = from.walked + pitch }
				table.insert(here, cell)
				table.insert(cells, cell)
			end
			table.insert(from.links, cell)
			table.insert((cell :: Cell).links, from)
		end
	end
	return cells
end

--[[ The live map walked from the spawn, or nil when there is no floor to walk on. Kept for the next round on the same map,
     with what a ray sees past looked up again: the bodies standing about are others by then. ]]
function Maze.survey(root: Instance): Survey?
	local feet = StartPads.feet(root, spawnPoints())
	if not feet then
		warnOnce(
			"nofloor",
			"there is no floor of the map's own under any survivor spawn, so there is no way to walk from it"
		)
		return nil
	end
	if kept and kept.root == root then
		kept.params, kept.spot = feet.params, feet.spot
		return kept
	end
	kept = nil

	local began = os.clock()
	local pitch = MAZE.Pitch
	local cells = walk(feet, pitch, began + MAZE.MostSeconds)
	-- Over sooner than the lights need: a small map, or doors too narrow for this pitch. Once more at half of it.
	if cells[#cells].walked < MAZE.LongWalk and #cells < MAZE.MostCells then
		local finer = walk(feet, pitch / 2, os.clock() + MAZE.MostSeconds)
		if #finer * (pitch / 2) ^ 2 > #cells * pitch ^ 2 then
			cells, pitch = finer, pitch / 2
		end
	end
	if #cells < TOO_FEW then
		warnOnce(
			"few",
			string.format(
				"only %d places can be walked to from the spawn, which stands on %s",
				#cells,
				feet.part:GetFullName()
			)
		)
		return nil
	end
	local survey: Survey = {
		root = root,
		start = cells[1],
		cells = cells,
		params = feet.params,
		spot = feet.spot,
		pitch = pitch,
		seconds = os.clock() - began,
		longest = cells[#cells].walked,
	}
	kept = survey
	return survey
end

-- Studs on foot from `cell` to every place, and the place before each on the way there.
function Maze.walkFrom(survey: Survey, cell: Cell): ({ [Cell]: number }, { [Cell]: Cell })
	local walked: { [Cell]: number } = { [cell] = 0 }
	local before: { [Cell]: Cell } = {}
	local queue = { cell }
	local head = 1
	while head <= #queue do
		local from = queue[head]
		head += 1
		for _, other in from.links do
			if not walked[other] then
				walked[other] = walked[from] + survey.pitch
				before[other] = from
				table.insert(queue, other)
			end
		end
	end
	return walked, before
end

-- The place nearest `point` across the floor, on its own storey and within `reach`.
function Maze.nearest(survey: Survey, point: Vector3, reach: number): Cell?
	local best, bestGap = nil, reach
	for _, cell in survey.cells do
		if math.abs(cell.floor.Y - point.Y) <= SAME_STOREY then
			local gap = flatDistance(cell.floor, point)
			if gap <= bestGap then
				best, bestGap = cell, gap
			end
		end
	end
	return best
end

--[[ The floor points of the shortest way on foot, the two given ones first and last; {} when there is none. Of the many ways
     as short as each other it takes one with few bends, which is what a cable on the floor should look like. ]]
function Maze.path(survey: Survey, from: Vector3, to: Vector3): { Vector3 }
	local reach = survey.pitch * 2
	local first, last = Maze.nearest(survey, from, reach), Maze.nearest(survey, to, reach)
	if not first or not last then
		return {}
	end
	local walked = Maze.walkFrom(survey, first)
	if not walked[last] then
		return {}
	end
	local points = { to }
	local cell, wayX, wayZ = last, 0, 0
	while cell ~= first do
		if flatDistance(cell.floor, points[#points]) > 0.5 then
			table.insert(points, cell.floor)
		end
		local on: Cell? = nil
		for _, other in cell.links do
			if
				walked[other] < walked[cell]
				and (not on or (other.ix - cell.ix == wayX and other.iz - cell.iz == wayZ))
			then
				on = other
			end
		end
		local following = on :: Cell
		wayX, wayZ = following.ix - cell.ix, following.iz - cell.iz
		cell = following
	end
	if flatDistance(first.floor, points[#points]) > 0.5 and flatDistance(first.floor, from) > 0.5 then
		table.insert(points, first.floor)
	end
	table.insert(points, from)
	-- Built from the far end.
	local out = table.create(#points)
	for index = #points, 1, -1 do
		table.insert(out, points[index])
	end
	return out
end

-- ── the lights ──────────────────────────────────────────────────────────────

local function padPoints(root: Instance): { Vector3 }
	local points = {}
	for _, tag in TAG_PADS do
		for _, pad in CollectionService:GetTagged(tag) do
			if pad:IsA("BasePart") and pad:IsDescendantOf(root) then
				table.insert(points, pad.Position)
			end
		end
	end
	return points
end

local function clearOf(point: Vector3, points: { Vector3 }, gap: number): boolean
	for _, other in points do
		if flatDistance(point, other) < gap and math.abs(point.Y - other.Y) <= SAME_STOREY then
			return false
		end
	end
	return true
end

--[[ Which way the back of the light goes: the box on it looks the other way, to the most open side, and of two as open to the
     one the team comes from. ]]
local function headingAt(survey: Survey, cell: Cell): Vector3
	local approach = Vector3.zero
	for _, other in cell.links do
		if other.walked < cell.walked then
			approach = Vector3.new(other.floor.X - cell.floor.X, 0, other.floor.Z - cell.floor.Z).Unit
			break
		end
	end
	local best, bestScore = Vector3.zAxis, -math.huge
	for way = 0, 7 do
		local bearing = way * math.pi / 4
		local out = Vector3.new(math.cos(bearing), 0, math.sin(bearing))
		local hit = Workspace:Raycast(cell.floor + UP * EYE, out * LOOK, survey.params)
		local score = (if hit then hit.Distance else LOOK) + 2 * out:Dot(approach)
		if score > bestScore then
			best, bestScore = out, score
		end
	end
	return -best
end

-- Where the light's fuse, note or tag may lie, best first: a corner or two away, sooner back toward the spawn than further in.
local function thingsFor(
	survey: Survey,
	light: Cell,
	lights: { Cell },
	taken: { Vector3 },
	measure: (Cell, boolean) -> number?,
	random: Random
): { Vector3 }
	local walked = Maze.walkFrom(survey, light)
	local options = {}
	for _, cell in survey.cells do
		local far = walked[cell]
		if
			far
			and far >= MAZE.Thing[1]
			and far <= MAZE.Thing[2]
			and flatDistance(cell.floor, light.floor) > MAZE.Radius + THING_CLEAR
		then
			local nearer = if cell.walked < light.walked then THING_NEARER else 0
			table.insert(options, { cell = cell, order = random:NextNumber(0, THING_NEARER) - nearer })
		end
	end
	table.sort(options, function(a, b): boolean
		return a.order < b.order
	end)
	local measured = {}
	for index = 1, math.min(#options, THING_TESTS) do
		local option = options[index]
		local cost = measure(option.cell, false)
		if cost then
			table.insert(measured, { cell = option.cell, order = option.order + cost })
		end
	end
	table.sort(measured, function(a, b): boolean
		return a.order < b.order
	end)
	local out = {}
	for _, option in measured do
		local floor = option.cell.floor
		local clear = clearOf(floor, taken, MAZE.ThingApart)
		for _, other in lights do
			clear = clear and flatDistance(floor, other.floor) >= MAZE.ThingApart
		end
		if clear then
			table.insert(out, floor)
			table.insert(taken, floor)
			if #out == THINGS then
				break
			end
		end
	end
	return out
end

-- The light's own place, then the ones spread furthest round it: whose ceilings get a lamp.
local function roomsFor(survey: Survey, light: Cell): { Vector3 }
	local walked = Maze.walkFrom(survey, light)
	local rooms = { light.floor }
	local near = {}
	for _, cell in survey.cells do
		if walked[cell] and walked[cell] <= MAZE.RoomReach then
			table.insert(near, cell)
		end
	end
	while #rooms < MAZE.Rooms do
		local best, bestGap = nil, ROOM_APART
		for _, cell in near do
			local gap = math.huge
			for _, room in rooms do
				gap = math.min(gap, flatDistance(cell.floor, room))
			end
			if gap > bestGap then
				best, bestGap = cell, gap
			end
		end
		if not best then
			break
		end
		table.insert(rooms, best.floor)
	end
	return rooms
end

--[[ Up to `count` places for the work lights, in the order they are lit: each about as far along the longest walk as At says,
     well apart, on level floor with room over it, never in a doorway. One that finds no place is left out. ]]
function Maze.sites(survey: Survey, count: number, random: Random): { Types.Site }
	local costs: { [Cell]: number | false } = {}
	local whyNot: { [Cell]: string } = {}
	-- `boxed`: a place with walls close on most sides will do, at a price.
	local function spot(cell: Cell, boxed: boolean): number?
		if costs[cell] == nil then
			local cost, why = survey.spot(cell)
			costs[cell] = cost or false
			whyNot[cell] = why or ""
		end
		return costs[cell] or (if boxed and whyNot[cell] == "boxed" then BOXED else nil)
	end

	local pads = padPoints(survey.root)
	local long = math.min(survey.longest, MAZE.LongWalk)
	local firstMin = if long < SMALL then SMALL_FIRST * long else MAZE.FirstMin
	local lights: { Cell } = {}
	local walks: { { [Cell]: number } } = {}
	for index = 1, count do
		local aim = math.max((MAZE.At[index] or MAZE.At[#MAZE.At]) * long, firstMin)
		local order = {}
		for _, cell in survey.cells do
			if cell.walked >= firstMin and clearOf(cell.floor, pads, PAD_CLEAR) then
				table.insert(
					order,
					{ cell = cell, off = math.abs(cell.walked - aim) + random:NextNumber(0, JITTER) }
				)
			end
		end
		table.sort(order, function(a, b): boolean
			return a.off < b.off
		end)

		local chosen: Cell? = nil
		local refused: { [string]: number } = {}
		for pass, apart in MAZE.Apart do
			local tested, passed, least = 0, 0, math.huge
			for _, option in order do
				local cell = option.cell
				local clear = true
				for other, light in lights do
					clear = clear
						and flatDistance(cell.floor, light.floor) >= apart
						and (walks[other][cell] or math.huge) >= ON_FOOT
				end
				if not clear then
					continue
				end
				if tested >= MAZE.Tests or passed >= ENOUGH then
					break
				end
				tested += 1
				local cost = spot(cell, pass == #MAZE.Apart)
				local why = whyNot[cell]
				if cost and Workspace:Raycast(cell.floor + UP * 0.5, UP * MAZE.HeadRoom, survey.params) then
					cost, why = nil, "low"
				end
				if cost then
					passed += 1
					local total = math.abs(cell.walked - aim) + cost
					if total < least then
						chosen, least = cell, total
					end
				else
					refused[why] = (refused[why] or 0) + 1
				end
			end
			if chosen then
				break
			end
		end
		if chosen then
			table.insert(lights, chosen)
			table.insert(walks, (Maze.walkFrom(survey, chosen)))
		else
			local reasons = {}
			for why, times in refused do
				table.insert(reasons, string.format("%d %s", times, why))
			end
			table.sort(reasons)
			warnOnce(
				"light" .. index,
				string.format(
					"no place was found for light %d (%s), so there is one fewer",
					index,
					if #reasons > 0 then table.concat(reasons, ", ") else "all too near another one"
				)
			)
		end
	end
	-- In the order the team walks past them, also where a small map moved one.
	table.sort(lights, function(a, b): boolean
		return a.walked < b.walked
	end)

	local sites = {}
	local taken: { Vector3 } = {}
	for _, light in lights do
		table.insert(sites, {
			position = light.floor,
			heading = headingAt(survey, light),
			source = "Maze",
			pad = nil,
			along = light.walked,
			open = "Relaxed",
			indoors = true,
			things = thingsFor(survey, light, lights, taken, spot, random),
			rooms = roomsFor(survey, light),
		})
	end
	return sites
end

-- What the walk found and where the lights went, in words, for the Output.
function Maze.told(survey: Survey, sites: { Types.Site }): string
	local places = {}
	for _, site in sites do
		local at = site.position
		table.insert(
			places,
			string.format("(%d, %d, %d)", math.round(at.X), math.round(at.Y), math.round(at.Z))
		)
	end
	return string.format(
		"[Maze] %d places on foot from the start in %.2f s, the longest walk %d studs. Lights at %s.",
		#survey.cells,
		survey.seconds,
		survey.longest,
		if #places > 0 then table.concat(places, ", ") else "none"
	)
end

return Maze
