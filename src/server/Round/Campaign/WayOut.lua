--!nonstrict
--[[
	WayOut — the exit door of a FIND THE WAY OUT map, and the way through it.

	What the radio mast, the landing zone and the escape film are on the other
	maps, on a map with MapConfig.wayOut: a door that gets power once every light
	has been on, opens with Door.OpenAt seconds left on the finale's clock, and
	takes the team out. Finale arms, powers, steps and resets it; CampaignService
	calls leave and asks ended. A plain module, not a registered service, and
	nothing runs at require time.

	── THERE IS ALWAYS A DOOR ──────────────────────────────────────────────────
	`arm` tries three things, in this order, all on floor the walk from the spawn
	reached (Campaign/Maze), so whatever it takes can be walked to:
	  1. the map's own exit door, when a place beside it can see it (a map may keep
	     another door of the kind in a room no feet get to) and no light took it;
	  2. a door of the game's own, flat against a wall a good walk from the last
	     light;
	  3. the same door standing free in the room furthest away.
	With no walk at all, or when something here throws, it says false and leaves
	nothing behind, and the finale is what it is on a map with no mast.

	── HOW IT ENDS ─────────────────────────────────────────────────────────────
	Everybody on their feet at the open door for Door.Together seconds, or the
	finale's clock: RoundService has one end for both. The downed and the dead are
	carried: they hold nobody up, and they are out too. Then `leave`: every screen
	black, the horde gone, everybody off the floor, a seat for each (which is what
	"got out" is read from), and FL_CampaignExitAt, by which each screen plays the
	last shot (the client's ExitController). FL_CampaignCutsceneAt stays 0 here:
	that is what keeps the helicopter film from starting.

	── THE MAP'S OWN PARTS ─────────────────────────────────────────────────────
	Changed only through ctx.journal, which CampaignService restores after reset:
	the boards over its door, and nothing else. All that is built is ctx.trove's.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local CampaignConfig = require(Shared.Config.CampaignConfig)
local Enums = require(Shared.Enums)
local PuzzleConfig = require(Shared.Config.PuzzleConfig)
local RaycastUtil = require(Shared.Util.RaycastUtil)
local Registry = require(Shared.Util.Registry)

local ExitDoorModel = require(script.Parent.Parent.Parent.Assets.ExitDoorModel)

local Cutscene = require(script.Parent.Cutscene)
local Maze = require(script.Parent.Maze)
local ModelKit = require(script.Parent.ModelKit)
local Types = require(script.Parent.Types)

type Ctx = Types.Ctx

local DOOR = CampaignConfig.Door
local COPY = CampaignConfig.Copy
local GA = Attributes.Game
local PA = Attributes.Player
local STATE = Enums.SurvivorState
local UP = Vector3.yAxis

-- The puzzle whose doors and boards the map's own way out is made of.
local MAP_DOOR = "BackroomsFuses"
-- The map's own door: how near on foot, how many places beside it are asked, how far off its boards may be,
-- and how squarely a place has to stand before it (a cosine).
local NEAR_DOOR = 9
local SAME_STOREY = 6
local DOOR_PLACES = 8
local BOARDS_NEAR = 8
local BEFORE_IT = 0.35
local MAP_FROM_LIGHT = 12
-- What of the map's is a door at all, across and up: a handle or a whole wall by that name is not.
local DOOR_LEAST = Vector3.new(2, 4, 0)
local DOOR_MOST = Vector3.new(16, 16, 0)
-- Where the team stands to it, out from the door.
local FRONT = 4
-- The eye the walls are looked at from, how far, and how flat what it meets must be.
local EYE = 4
local LOOK = 8
local PLUMB = 0.05
local FLAT = 0.3
-- The wall is tried where the look met it and this far to either side.
local SHIFTS = { 0, 2, -2 }
-- From another light, and from the start when there is little walking on the map.
local FROM_LIGHT = 24
local WALK_LITTLE = 12
-- The places furthest on foot a door may stand free in, and how far the looks for its open side go.
local FREE_PLACES = 60
local FREE_FROM_LIGHT = 14
local FREE_LOOK = 14
-- The sign over the door, and the ceiling it needs over it.
local SIGN_LIFT = 0.6
local SIGN_ROOM = 1.4
-- A ceiling lower than the door and this much makes a smaller door, down to LEAST of its size.
local HEAD_GAP = 0.3
local LEAST = 0.7
-- The white in the doorway.
local GLOW_MOST = Vector3.new(7, 9, 0)
local GLOW_OUT = 0.12
local GLOW_RANGE = 34
local GLOW_BRIGHTNESS = 3
-- The switch box: past the door's edge, out from the wall, and the room it needs.
local BOX_PAST = { 3.2, 5 }
local BOX_OUT = 1.8
local BOX_STEP = 1.5
local BOX_ROOM = Vector3.new(2, 3.6, 2)
local BOX_ASIDE = 3
-- The last shot: out from `front`, over the floor, and what it looks at. Over the heads of a team standing there.
local SHOT_OUT = 5
local SHOT_UP = 6.4
local SHOT_AT = 5
-- At the door: this far over or under the middle of it still counts.
local REACH_UP = 8
local SETTLE_STEP = 0.05

local WHITE = Color3.new(1, 1, 1)
local UNSEEN = 0.95

local WayOut = {}

local warned: { [string]: boolean } = {}

local function warnOnce(key: string, message: string)
	if warned[key] then
		return
	end
	warned[key] = true
	warn("[Campaign.WayOut] " .. message)
end

local function serverNow(): number
	return Workspace:GetServerTimeNow()
end

local function publish(name: string, value: any)
	if Workspace:GetAttribute(name) ~= value then
		Workspace:SetAttribute(name, value)
	end
end

-- Back to neutral, but only an attribute that was written: a round on another map creates none.
local function clear(name: string, neutral: any)
	local value = Workspace:GetAttribute(name)
	if value ~= nil and value ~= neutral then
		Workspace:SetAttribute(name, neutral)
	end
end

local function call(name: string, method: string, ...: any): (boolean, any)
	local service = Registry.find(name)
	if not service or typeof(service[method]) ~= "function" then
		return false, nil
	end
	local ok, result = pcall(service[method], service, ...)
	if not ok then
		warnOnce(name .. method, name .. ":" .. method .. " threw: " .. tostring(result))
	end
	return ok, result
end

local function flat(vector: Vector3): Vector3
	return Vector3.new(vector.X, 0, vector.Z)
end

local function flatUnit(vector: Vector3): Vector3?
	local across = flat(vector)
	return if across.Magnitude > 1e-3 then across.Unit else nil
end

-- ── the ground round a door ─────────────────────────────────────────────────

local function floorAt(point: Vector3, params: RaycastParams): Vector3?
	local hit = Workspace:Raycast(point + UP * 2, UP * -5, params)
	return if hit then hit.Position else nil
end

-- How high the ceiling is over a floor point; far away when there is none.
local function ceilingOver(floor: Vector3, params: RaycastParams): number
	local hit = Workspace:Raycast(floor + UP, UP * 40, params)
	return if hit then hit.Position.Y - floor.Y else math.huge
end

--[[ Whether nothing stands in a box of the world: a body would bump into it, or it can be seen (a picture on the wall
     answers no ray here). A zone or a marker, which is neither, is not in the way of anything. ]]
local function empty(frame: CFrame, size: Vector3, params: RaycastParams): boolean
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	overlap.FilterDescendantsInstances = params.FilterDescendantsInstances
	for _, part in Workspace:GetPartBoundsInBox(frame, size, overlap) do
		if part.CanCollide or part.Transparency < UNSEEN then
			return false
		end
	end
	return true
end

local function lightsOf(ctx: Ctx): { Vector3 }
	local points = {}
	for _, tower in ctx.towers do
		table.insert(points, tower.site.position)
	end
	return points
end

local function clearOf(point: Vector3, others: { Vector3 }, gap: number): boolean
	for _, other in others do
		if flat(point - other).Magnitude < gap then
			return false
		end
	end
	return true
end

--[[ A door, as the three ways of finding one hand it on: the middle of it, out of the wall, how wide and how high it is, the
     floor before it, how far out its own face is, and its foot when it is still to be built there. ]]
type Found = {
	middle: Vector3,
	facing: Vector3,
	wide: number,
	high: number,
	face: number, -- from `middle` out to its front
	front: Vector3,
	boards: { Instance },
	foot: Vector3?,
	scale: number,
	said: string,
}

-- ── 1. the map's own ────────────────────────────────────────────────────────

local function mapNames(): (string?, string?)
	for _, row in PuzzleConfig.Puzzles do
		if row.id == MAP_DOOR then
			local way = row.doorways and row.doorways[1]
			return way and way.door, row.gate and row.gate.door
		end
	end
	return nil, nil
end

local function mapDoor(ctx: Ctx, survey: any): Found?
	local doorName, boardName = mapNames()
	local door = if doorName then ModelKit.findFirst(ctx.root :: any, doorName) else nil
	if not door or #ModelKit.partsOf(door) == 0 then
		return nil
	end
	local frame, size = ModelKit.bounds(door)
	local middle = frame.Position
	-- The door's own three sides, whichever way its parts were turned when it was made: up, across and through.
	local sides = {
		{ way = frame.RightVector, long = size.X },
		{ way = frame.UpVector, long = size.Y },
		{ way = frame.LookVector, long = size.Z },
	}
	table.sort(sides, function(a, b)
		return math.abs(a.way.Y) > math.abs(b.way.Y)
	end)
	local up = sides[1]
	local through, across = sides[2], sides[3]
	if through.long > across.long then
		through, across = across, through
	end
	local out = flatUnit(through.way)
	if not out or math.abs(up.way.Y) < 0.9 then
		return nil
	end
	if
		across.long < DOOR_LEAST.X
		or up.long < DOOR_LEAST.Y
		or across.long > DOOR_MOST.X
		or up.long > DOOR_MOST.Y
	then
		return nil
	end

	local boards = {}
	if boardName then
		for _, found in ModelKit.findAll(ctx.root :: any, boardName) do
			local at = ModelKit.bounds(found.instance)
			if (at.Position - middle).Magnitude <= BOARDS_NEAR then
				table.insert(boards, found.instance)
			end
		end
	end

	-- A place on the walk that stands before it and sees it: the door in a room nobody can walk to has none.
	local foot = middle - UP * (up.long / 2)
	local places = {}
	for _, cell in survey.cells do
		local gap = flat(cell.floor - middle).Magnitude
		if gap <= NEAR_DOOR and math.abs(cell.floor.Y - foot.Y) <= SAME_STOREY then
			table.insert(places, { cell = cell, gap = gap })
		end
	end
	table.sort(places, function(a, b)
		return a.gap < b.gap
	end)
	local lights = lightsOf(ctx)
	for index = 1, math.min(#places, DOOR_PLACES) do
		local floor = places[index].cell.floor
		local toward = flatUnit(floor - middle)
		local square = if toward then toward:Dot(out) else 0
		if math.abs(square) < BEFORE_IT then
			continue
		end
		local eye = floor + UP * EYE
		local hit = Workspace:Raycast(eye, middle - eye, survey.params)
		local sees = not hit or hit.Instance == door or hit.Instance:IsDescendantOf(door)
		for _, board in boards do
			sees = sees or (hit :: any).Instance == board or (hit :: any).Instance:IsDescendantOf(board)
		end
		if sees then
			local facing = if square > 0 then out else -out
			local face = through.long / 2
			local before =
				floorAt(Vector3.new(middle.X, floor.Y, middle.Z) + facing * (face + FRONT), survey.params)
			-- A light took the place before it: then this one stays shut, and another is built where there is room.
			if not clearOf(before or floor, lights, MAP_FROM_LIGHT) then
				return nil
			end
			return {
				middle = middle,
				facing = facing,
				wide = across.long,
				high = up.long,
				face = face,
				front = before or floor,
				boards = boards,
				foot = nil,
				scale = 1,
				said = "the map's own " .. door.Name,
			}
		end
	end
	return nil
end

-- ── 2. flat against a wall ──────────────────────────────────────────────────

local function built(foot: Vector3, facing: Vector3, front: Vector3, scale: number, said: string): Found
	return {
		middle = foot + UP * (ExitDoorModel.High * scale / 2),
		facing = facing,
		wide = ExitDoorModel.Wide * scale,
		high = ExitDoorModel.High * scale,
		face = 0.5 * scale,
		front = front,
		boards = {},
		foot = foot,
		scale = scale,
		said = said,
	}
end

local function scaleUnder(ceiling: number): number
	return math.clamp((ceiling - HEAD_GAP) / ExitDoorModel.High, LEAST, 1)
end

--[[ Whether a door goes on the wall `facing` looks out of, `aside` along it from the cell: nine looks square at it that all
     meet it at one depth, nothing before it, and floor to stand on. ]]
local function wallAt(
	cell: any,
	facing: Vector3,
	aside: number,
	params: RaycastParams
): (Vector3?, Vector3?, number)
	local across = facing:Cross(UP)
	local from = cell.floor + across * aside
	local ceiling = ceilingOver(from, params)
	local scale = scaleUnder(ceiling)
	if ceiling < ExitDoorModel.High * LEAST + HEAD_GAP then
		return nil, nil, 1
	end
	local top = math.min(DOOR.High, ceiling - HEAD_GAP)
	local least, most = math.huge, -math.huge
	for _, height in { 1.2, 4.5, top } do
		for _, side in { 0, DOOR.Wide / 2, -DOOR.Wide / 2 } do
			local hit = Workspace:Raycast(from + across * side + UP * height, facing * -(LOOK + 1), params)
			if not hit or not hit.Instance.Anchored or hit.Instance:IsA("Terrain") then
				return nil, nil, 1
			end
			least, most = math.min(least, hit.Distance), math.max(most, hit.Distance)
			if most - least > FLAT then
				return nil, nil, 1
			end
		end
	end
	local foot = from - facing * least
	-- Open floor before it. A picture or a box hung there answers no ray a body would not: hence the volume as well.
	for _, height in { 2, 4.5 } do
		for _, side in { 0, 3, -3 } do
			local start = foot + across * side + UP * height + facing * 0.2
			if Workspace:Raycast(start, facing * DOOR.Clear, params) then
				return nil, nil, 1
			end
		end
	end
	local volume =
		CFrame.lookAt(foot + facing * 1 + UP * (top / 2 + 0.2), foot + facing * 2 + UP * (top / 2 + 0.2))
	if not empty(volume, Vector3.new(DOOR.Wide, top - 0.4, 1.4), params) then
		return nil, nil, 1
	end
	local front = floorAt(foot + facing * FRONT, params)
	if not front or math.abs(front.Y - cell.floor.Y) > 1 then
		return nil, nil, 1
	end
	return Vector3.new(foot.X, front.Y, foot.Z), front, scale
end

local function wallDoor(ctx: Ctx, survey: any, walked: { [any]: number }): Found?
	local lights = lightsOf(ctx)
	local params = survey.params
	for _, least in { DOOR.WalkMin, WALK_LITTLE } do
		local cells = {}
		for _, cell in survey.cells do
			local walk = walked[cell]
			if walk and walk >= least and clearOf(cell.floor, lights, FROM_LIGHT) then
				table.insert(cells, { cell = cell, off = math.abs(walk - DOOR.WalkBest) })
			end
		end
		table.sort(cells, function(a, b)
			return a.off < b.off
		end)
		for index = 1, math.min(#cells, DOOR.Cells) do
			local cell = cells[index].cell
			for turn = 0, 7 do
				local angle = turn * math.pi / 4
				local way = Vector3.new(math.cos(angle), 0, math.sin(angle))
				local hit = Workspace:Raycast(cell.floor + UP * EYE, way * LOOK, params)
				local facing = if hit and math.abs(hit.Normal.Y) < PLUMB then flatUnit(hit.Normal) else nil
				if not hit or not facing or facing:Dot(way) > -0.5 then
					continue
				end
				for _, aside in SHIFTS do
					local foot, front, scale = wallAt(cell, facing, aside, params)
					if foot and front then
						return built(foot, facing, front, scale, "a door built against a wall")
					end
				end
			end
		end
	end
	return nil
end

-- ── 3. standing free ────────────────────────────────────────────────────────

local function freeDoor(ctx: Ctx, survey: any, walked: { [any]: number }): Found
	local lights = lightsOf(ctx)
	local params = survey.params
	local cells = {}
	for _, cell in survey.cells do
		if walked[cell] and clearOf(cell.floor, lights, FREE_FROM_LIGHT) then
			table.insert(cells, cell)
		end
	end
	table.sort(cells, function(a, b)
		return walked[a] > walked[b]
	end)
	local best, bestCost = nil, math.huge
	for index = 1, math.min(#cells, FREE_PLACES) do
		local cell = cells[index]
		local ok, cost = pcall(survey.spot, cell)
		if ok and typeof(cost) == "number" then
			local all = cost + (walked[cells[1]] - walked[cell])
			if all < bestCost then
				best, bestCost = cell, all
			end
		end
	end
	-- Nowhere good: the furthest place there is. A door in the way is better than a round with none.
	local cell = best or cells[1] or survey.cells[#survey.cells]
	local facing, ahead = Vector3.zAxis, -1
	for turn = 0, 7 do
		local angle = turn * math.pi / 4
		local way = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local hit = Workspace:Raycast(cell.floor + UP * 3, way * FREE_LOOK, params)
		local far = if hit then hit.Distance else FREE_LOOK
		if far > ahead + 0.5 then
			facing, ahead = way, far
		end
	end
	local front = floorAt(cell.floor + facing * math.min(FRONT, math.max(ahead - 1, 1)), params) or cell.floor
	return built(
		cell.floor,
		facing,
		front,
		scaleUnder(ceilingOver(cell.floor, params)),
		"a door standing free"
	)
end

-- ── what is put up ──────────────────────────────────────────────────────────

local function put(ctx: Ctx, instance: Instance)
	instance.Parent = ctx.folder:FindFirstChild("Props") or ctx.folder
	ctx.trove:add(instance)
	CollectionService:AddTag(instance, Attributes.CampaignPropTag)
end

--[[ The floor for the switch box: beside the door, clear, and with nothing between it and who stands before the door. Never
     none: the last one is taken as it is, as far from the wall there as it has to be. ]]
local function boxSpot(found: Found, params: RaycastParams): Vector3
	local across = found.facing:Cross(UP)
	local wall = found.middle + found.facing * (if found.foot then 0 else found.face)
	local eye = found.front + UP * 3
	for _, past in BOX_PAST do
		for _, side in { 1, -1 } do
			local over = Vector3.new(wall.X, found.front.Y, wall.Z)
				+ across * side * (found.wide / 2 + past)
				+ found.facing * BOX_OUT
			local floor = floorAt(over, params)
			if
				floor
				and math.abs(floor.Y - found.front.Y) <= BOX_STEP
				and empty(
					CFrame.lookAt(floor, floor + found.facing) + UP * (0.3 + BOX_ROOM.Y / 2),
					BOX_ROOM,
					params
				)
				and not Workspace:Raycast(eye, floor + UP * 2 - eye, params)
			then
				return floor
			end
		end
	end
	local best, room = found.front, -1
	for _, side in { 1, -1 } do
		local way = across * side
		local hit = Workspace:Raycast(eye, way * (BOX_ASIDE + 1.2), params)
		local far = if hit then math.max(hit.Distance - 1.2, 0) else BOX_ASIDE
		if far > room then
			room = far
			best = floorAt(found.front + way * far, params) or found.front + way * far
		end
	end
	return best
end

local function putUp(ctx: Ctx, found: Found, params: RaycastParams): any
	local facing = found.facing
	local model: Model? = nil
	if found.foot then
		model = ExitDoorModel.build(CFrame.lookAt(found.foot, found.foot + facing), found.scale)
		put(ctx, model :: Model)
	end

	-- The sign over the door, on whatever is there; on the door's own upper part under a low ceiling.
	local top = found.middle.Y + found.high / 2
	local ceiling = found.front.Y + ceilingOver(found.front, params)
	local signY = if ceiling - top >= SIGN_ROOM then top + SIGN_LIFT else math.min(top, ceiling) - 0.7
	local face = found.middle + facing * found.face
	local from = Vector3.new(found.front.X, signY, found.front.Z)
	local back = Vector3.new(face.X, signY, face.Z) - from
	local wall = Workspace:Raycast(from, back, params)
	local depth = ExitDoorModel.SignSize.Z / 2
	local at = (if wall then wall.Position else from + back) + facing * (depth + 0.05)
	-- Along the door's middle and not along the ray, which starts where the floor was found.
	local sign = ExitDoorModel.sign(CFrame.lookAt(at, at + facing))
	put(ctx, sign)

	local wide, high = math.min(found.wide, GLOW_MOST.X), math.min(found.high, GLOW_MOST.Y)
	local glow = Instance.new("Part")
	glow.Name = "Way Out"
	-- Inside a built door's frame; over the map's own door, just before it.
	if found.foot then
		wide, high = found.wide - 0.7 * found.scale, found.high - 0.4 * found.scale
	end
	glow.Size = Vector3.new(wide, high, 0.05)
	local bottom = found.middle.Y - found.high / 2
	local glowAt = Vector3.new(found.middle.X, bottom + high / 2, found.middle.Z)
		+ facing * (if found.foot then 0.2 * found.scale else found.face + GLOW_OUT)
	glow.CFrame = CFrame.lookAt(glowAt, glowAt + facing)
	glow.Color = WHITE
	glow.Material = Enum.Material.Neon
	glow.Transparency = 1
	glow.Anchored = true
	glow.CanCollide = false
	glow.CanTouch = false
	glow.CanQuery = false
	glow.CastShadow = false
	put(ctx, glow)

	local lamp = Instance.new("Attachment")
	lamp.Name = "Way Out Light"
	lamp.Position = Vector3.new(0, 0, -2.5)
	lamp.Parent = glow
	local light = Instance.new("PointLight")
	light.Color = WHITE
	light.Range = GLOW_RANGE
	light.Brightness = GLOW_BRIGHTNESS
	light.Shadows = false
	light.Enabled = false
	light.Parent = lamp

	return {
		front = found.front,
		middle = found.middle,
		facing = facing,
		sign = sign,
		glow = glow,
		light = light,
		leaves = model and model:FindFirstChild("Leaves"),
		boards = found.boards,
		open = false,
		together = 0, -- what was left on the clock when everybody was at it, 0 while somebody is not
		said = found.said,
	}
end

-- ── the round ───────────────────────────────────────────────────────────────

local function armDoor(ctx: Ctx, switchBox: (Ctx, Vector3, Vector3) -> Model)
	local survey = ctx.maze
	local params = survey.params
	local found = mapDoor(ctx, survey)
	if not found then
		local last = ctx.towers[#ctx.towers]
		local from = last and Maze.nearest(survey, last.site.position, NEAR_DOOR * 2) or survey.start
		local walked = Maze.walkFrom(survey, from)
		found = wallDoor(ctx, survey, walked) or freeDoor(ctx, survey, walked)
	end
	local sure = found :: Found
	-- The floor for the box is looked for before the door is up, which would be in the way of it.
	local floor = boxSpot(sure, params)
	local door = putUp(ctx, sure, params)
	local finale = ctx.finale
	finale.switch = switchBox(ctx, floor, sure.facing)
	finale.site = sure.front
	finale.label = COPY.PromptMast
	finale.beacon = nil
	finale.redLights = {}
	finale.signalTower = 0
	finale.door = door
	local where = door.middle
	print(
		string.format(
			"[WayOut] The way out: %s at (%.0f, %.0f, %.0f), looking toward (%.1f, %.1f).",
			door.said,
			where.X,
			where.Y,
			where.Z,
			door.facing.X,
			door.facing.Z
		)
	)
end

--[[ Prep, from Finale.arm: the door found or built, its sign and its switch box. False with nothing left behind when there is no
     walk to go by, or when anything here fails: the finale then goes as on a map with no mast. ]]
function WayOut.arm(ctx: Ctx, switchBox: (Ctx, Vector3, Vector3) -> Model): boolean
	if not ctx.maze or not ctx.root then
		return false
	end
	local props = ctx.folder:FindFirstChild("Props") or ctx.folder
	local before = {}
	for _, child in props:GetChildren() do
		before[child] = true
	end
	local ok, why = pcall(armDoor, ctx, switchBox)
	if ok then
		return true
	end
	warnOnce("arm", "the exit door could not be put up, so a light sends the signal: " .. tostring(why))
	for _, child in props:GetChildren() do
		if not before[child] then
			child:Destroy()
		end
	end
	local finale = ctx.finale
	finale.door, finale.switch, finale.site = nil, nil, nil
	return false
end

-- Every light has been on (Finale.unlock): the sign over the door comes on.
function WayOut.power(ctx: Ctx)
	local door = ctx.finale.door
	if door and door.sign then
		pcall(ExitDoorModel.light, door.sign, "Red")
	end
end

local function open(ctx: Ctx, door: any)
	door.open = true
	-- Said first: the card, and with it where everybody goes, must not hang on a look.
	publish(GA.CampaignDoorOpen, true)
	local ok, why = pcall(function()
		if door.leaves then
			door.leaves:Destroy()
		end
		for _, board in door.boards do
			local all = board:GetDescendants()
			table.insert(all, board)
			for _, each in all do
				if each:IsA("BasePart") then
					ctx.journal:set(each, "Transparency", 1)
					ctx.journal:set(each, "CanCollide", false)
				elseif each:IsA("Decal") then
					ctx.journal:set(each, "Transparency", 1)
				elseif each:IsA("LayerCollector") then
					ctx.journal:set(each, "Enabled", false)
				end
			end
		end
		door.glow.Transparency = 0
		door.light.Enabled = true
		ExitDoorModel.light(door.sign, "Green")
	end)
	if not ok then
		warnOnce("open", "the exit door does not look open: " .. tostring(why))
	end
	call("AudioService", "play", "Campaign", "TowerLit", door.glow, ctx.folder)
end

-- Everybody on their feet, and at least somebody, is at it. Down, hanging, pinned, dead and watching count neither way.
local function everybodyThere(door: any): boolean
	local there = 0
	for _, player in Players:GetPlayers() do
		local _, state = call("SurvivorService", "getState", player)
		if player:GetAttribute(PA.LeftMatch) ~= true and (state == STATE.Healthy or state == STATE.Hurt) then
			local body = player.Character
			local root = body and body:FindFirstChild("HumanoidRootPart")
			if not root then
				return false
			end
			local gap = (root :: BasePart).Position - door.middle
			if flat(gap).Magnitude > DOOR.Reach or math.abs(gap.Y) > REACH_UP then
				return false
			end
			there += 1
		end
	end
	return there > 0
end

--[[ Through the finale, on CampaignService's tick (which stands still in a pause, as the clock does): `left` seconds of it. ]]
function WayOut.step(ctx: Ctx, left: number?)
	local door = ctx.finale.door
	if not door or not left then
		return
	end
	if not door.open then
		if left > DOOR.OpenAt then
			return
		end
		open(ctx, door)
	end
	if not everybodyThere(door) then
		door.together = 0
	elseif door.together == 0 then
		door.together = left
	elseif door.together - left >= DOOR.Together then
		call("RoundService", "finishCampaignFinale")
	end
end

-- ── the way through it ──────────────────────────────────────────────────────

-- The round's one way out, from leave until reset.
local leaving = nil

-- Where the last shot starts: before the door and over the team, never in a wall or a ceiling.
local function shotFrame(ctx: Ctx, door: any): CFrame
	local ignore: { Instance } = { ctx.folder }
	for _, name in { "Infected", "FL_Gore" } do
		local folder = Workspace:FindFirstChild(name)
		if folder then
			table.insert(ignore, folder)
		end
	end
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(ignore, player.Character)
		end
	end
	local params = RaycastUtil.excluding(ignore)
	local floor = door.front
	local up = math.min(SHOT_UP, ceilingOver(floor, params) - 0.8)
	local at = Vector3.new(door.middle.X, floor.Y + math.min(SHOT_AT, up), door.middle.Z)
	-- Looked for from before the door, whose own parts are not in the way of a shot of it.
	local near = Vector3.new(floor.X, floor.Y + up, floor.Z)
	local out = door.facing * SHOT_OUT
	local hit = Workspace:Raycast(near, out + door.facing * 0.8, params)
	local eye = near + (if hit then door.facing * math.max(hit.Distance - 0.8, 0) else out)
	return CFrame.lookAt(eye, at)
end

local function go(run: any)
	local ctx, door = run.ctx, run.door
	-- 1. Every screen in the round black, or BlackWait: a screen that never answers is not waited for.
	local blackBy = os.clock() + DOOR.BlackWait
	while not run.cancelled and os.clock() < blackBy do
		local waiting = false
		for _, player in Players:GetPlayers() do
			local _, state = call("SurvivorService", "getState", player)
			if
				not run.black[player]
				and player:GetAttribute(PA.LeftMatch) ~= true
				and typeof(state) == "string"
				and state ~= STATE.Spectating
			then
				waiting = true
				break
			end
		end
		if not waiting then
			break
		end
		task.wait(SETTLE_STEP)
	end
	if run.cancelled then
		return
	end

	-- 2. The horde gone and every pin with it, and nobody left lying on the ground for the results.
	call("InfectedService", "despawnAll")
	for _, player in Players:GetPlayers() do
		local _, state = call("SurvivorService", "getState", player)
		if
			player:GetAttribute(PA.LeftMatch) ~= true
			and typeof(state) == "string"
			and state ~= STATE.Dead
			and state ~= STATE.Spectating
		then
			call("SurvivorService", "clearPinned", player)
			_, state = call("SurvivorService", "getState", player)
			if state == STATE.Incapacitated or state == STATE.LedgeHanging then
				call("SurvivorService", "revive", player, nil)
			end
		end
	end
	if run.cancelled then
		return
	end

	-- 3. Who is out, on their feet or not. Nobody is brought back for it: the film shows a door.
	local seats, count = {}, 0
	for _, player in Players:GetPlayers() do
		local seat = 0
		if Cutscene.boards(player) then
			count += 1
			seat = count
			seats[player] = seat
		end
		if (player:GetAttribute(PA.CampaignSeat) or 0) ~= seat then
			player:SetAttribute(PA.CampaignSeat, seat)
		end
	end
	ctx.cutscene.seats = seats

	-- 4. The shot, then its time: in that order, in one frame.
	publish(GA.CampaignExit, shotFrame(ctx, door))
	run.at = serverNow()
	publish(GA.CampaignExitAt, run.at)
end

--[[ The finale survived (CampaignService:onFinaleSurvived, with the state already "Cutscene"). Returns at once, true when it
     is under way; `ended` says when the round is to be. ]]
function WayOut.leave(ctx: Ctx): boolean
	local door = ctx.finale.door
	if not door then
		return false
	end
	if leaving and leaving.ctx == ctx and not leaving.cancelled then
		return true
	end
	-- By the clock with the door still shut (a hitch over its last seconds): the film is through an open one.
	if not door.open then
		open(ctx, door)
	end
	local run = { ctx = ctx, door = door, cancelled = false, failed = false, at = 0, black = {} }
	leaving = run
	task.spawn(function()
		local ok, why = pcall(go, run)
		if not ok then
			run.failed = true
			warnOnce("leave", "the way out stopped on an error: " .. tostring(why))
		end
	end)
	return true
end

-- A screen in the round has gone black (CampaignBlack, through CampaignService). A row in a table, whatever a client sends.
function WayOut.noteBlack(ctx: Ctx, player: Player)
	local run = leaving
	if run and run.ctx == ctx and not run.cancelled and run.at <= 0 and typeof(player) == "Instance" then
		run.black[player] = true
	end
end

-- Whether the round is to end: the film is over, or there will be none.
function WayOut.ended(ctx: Ctx, now: number): boolean
	local run = leaving
	if not run or run.ctx ~= ctx or run.cancelled or run.failed then
		return true
	end
	return run.at > 0 and now >= run.at + DOOR.Film
end

--[[ Round over, from Finale.reset: the way out called off and what it published cleared. The seats are Cutscene.reset's, the
     map's parts the journal's, and what was built ctx.trove's. ]]
function WayOut.reset(_ctx: Ctx)
	local run = leaving
	leaving = nil
	if run then
		run.cancelled = true
	end
	clear(GA.CampaignDoorOpen, false)
	clear(GA.CampaignExit, nil)
	clear(GA.CampaignExitAt, 0)
end

return WayOut
