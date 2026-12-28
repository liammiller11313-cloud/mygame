--!nonstrict
--[[
	StationSpot — where THE POWER's generator can stand on a map nobody has marked anything on (Events/Jobs/Power).

	A plain module: nothing runs at require time and nothing here changes the world.

	── TWO WAYS TO A PLACE ─────────────────────────────────────────────────────
	`on(floor, toward, ignore)`   for a floor somebody else has found (JobService's `context.place`): turned toward the
	                              team when it fits like that, else another way, or nil.
	`search(near, far)`           for a map where nobody finds one: a maze under a roof, a street without open ground.
	                              A few dozen floors round the team are tried, on their own storey, first with the
	                              generator's back to a wall and then standing free. Then a path has to get there.
	                              Yields: one floor a frame, and at most PATHS paths.

	── WHAT A PLACE HAS TO BE ──────────────────────────────────────────────────
	Level under all four corners and high enough for the mast. Nothing in it, and room to walk past: FRONT studs before
	it and SIDE studs at both ends, so it shuts no way and stands in front of no door. Behind it either as much room or
	a wall, close, whole and nothing hung on it: no door, no gate, no clue and no switch is ever put behind a generator.
	Not at the workbench, not in a shut loot room, on nothing that lies there to be picked up, and on nobody.
]]

local CollectionService = game:GetService("CollectionService")
local PathfindingService = game:GetService("PathfindingService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local Registry = require(Shared.Util.Registry)
local RigUtil = require(Shared.Util.RigUtil)

local ShutRoom = require(script.Parent.ShutRoom)
local StartPads = require(script.Parent.StartPads)
local StationModel = require(script.Parent.Parent.Assets.StationModel)
local Support = require(script.Parent.Parent.Events.Support)

local HALF, DEEP = StationModel.HalfWide, StationModel.HalfDeep
local UP = Vector3.yAxis

local FRONT = 5.5
local SIDE = 3.2
local BEHIND = 3.2 -- free, or a wall within CLOSE
local CLOSE = 1
local OFF_WALL = 0.35 -- between its back and the wall
local EVEN = 0.35 -- how much higher or lower the floor may be at its corners
local LEVEL = 0.93 -- how upright a floor's normal is
local FROM_BENCH = 16
local FROM_ITEM = 5
local FROM_BODY = 8
-- A mesh bigger than this has a box that says nothing about where it is: the rays answer for it (Level/BenchSpot).
local BIG = 30
-- What is smaller than this on the wall behind it is something somebody put there to be seen or used.
local HUNG = 5

local FLOORS = 28 -- tried in one search
local WALLS = 3 -- of the walls round one floor
local PATHS = 4
local STOREY = 8 -- up or down from the team
local WALK = 400 -- studs on foot
local ARRIVED = 8
local AGENT = { AgentRadius = 2, AgentHeight = 5, AgentCanJump = true }

local NO_WALL = { "door", "gate", "shutter", "glass", "window", "ladder", "elevator" }

local random = Random.new()

local StationSpot = {}

--[[ What none of this looks at: people, the horde, and what lies about. Items are asked for by their distance. ]]
function StationSpot.loose(): { Instance }
	local out: { Instance } = CollectionService:GetTagged(Attributes.PickupTag)
	for _, name in { "Infected", "FL_Gore" } do
		local folder = Workspace:FindFirstChild(name)
		if folder then
			table.insert(out, folder)
		end
	end
	local survivors = Registry.find("SurvivorService")
	for _, character in if survivors then survivors:getSurvivorCharacters() else {} do
		table.insert(out, character)
	end
	return out
end

local function solid(ignore: { Instance }): RaycastParams
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	params.IgnoreWater = false
	params.RespectCanCollide = true
	return params
end

local function flat(vector: Vector3): Vector3?
	local level = Vector3.new(vector.X, 0, vector.Z)
	return if level.Magnitude > 0.05 then level.Unit else nil
end

-- On the floor, its front looking to `out`.
local function facing(floor: Vector3, out: Vector3): CFrame
	return CFrame.fromMatrix(floor, UP:Cross(out), UP, out)
end

local function namesNoWall(name: string): boolean
	local said = string.lower(name)
	for _, word in NO_WALL do
		if string.find(said, word, 1, true) then
			return true
		end
	end
	return false
end

-- Whether somebody else has this ground: the bench, a shut room, an item, somebody who stands there.
local function isTaken(floor: Vector3): boolean
	local bench = Registry.find("GunBench")
	if (bench and bench:isNear(floor, FROM_BENCH)) or ShutRoom.holds(floor + UP) then
		return true
	end
	for _, item in CollectionService:GetTagged(Attributes.PickupTag) do
		if
			item:IsA("PVInstance")
			and item:IsDescendantOf(Workspace)
			and (item:GetPivot().Position - floor).Magnitude < FROM_ITEM
		then
			return true
		end
	end
	local survivors = Registry.find("SurvivorService")
	for _, character in if survivors then survivors:getSurvivorCharacters() else {} do
		local root = RigUtil.getRoot(character)
		if root and (root.Position - floor).Magnitude < FROM_BODY then
			return true
		end
	end
	return false
end

-- Whether anything one can bump into or see is in this box. A big mesh is left to the rays.
local function isEmpty(frame: CFrame, size: Vector3, overlap: OverlapParams): boolean
	for _, part in Workspace:GetPartBoundsInBox(frame, size, overlap) do
		if part.CanCollide or part.Transparency < 0.9 then
			local most = math.max(part.Size.X, part.Size.Y, part.Size.Z)
			if part:IsA("Part") or most <= BIG then
				return false
			end
		end
	end
	return true
end

--[[ How it could stand at `frame`: "tall", "low" under a ceiling, or nil. Two dozen rays at most, the cheap and the
     likely ones first. ]]
local function fits(frame: CFrame, ignore: { Instance }): string?
	local params = solid(ignore)
	local function look(from: Vector3, way: Vector3): RaycastResult?
		return Workspace:Raycast(frame:PointToWorldSpace(from), frame:VectorToWorldSpace(way), params)
	end

	-- Room before it and at its ends, at the height of a knee.
	for _, x in { -HALF + 0.3, 0, HALF - 0.3 } do
		if look(Vector3.new(x, 1.4, 0), Vector3.new(0, 0, DEEP + FRONT)) then
			return nil
		end
	end
	for _, side in { -1, 1 } do
		if look(Vector3.new(0, 1.4, 0), Vector3.new(side * (HALF + SIDE), 0, 0)) then
			return nil
		end
		if look(Vector3.new(0, 3, 0), Vector3.new(side * (HALF + 0.5), 0, 0)) then
			return nil
		end
	end

	-- Behind it: as free, or a whole wall.
	local walls, close = 0, 0
	for _, x in { -HALF, 0, HALF } do
		for _, y in { 1.2, 4.6 } do
			local hit = look(Vector3.new(x, y, 0), Vector3.new(0, 0, -(DEEP + BEHIND)))
			if hit then
				walls += 1
				if
					hit.Distance <= DEEP + CLOSE
					and hit.Distance > DEEP
					and not namesNoWall(hit.Instance.Name)
				then
					close += 1
				end
			end
		end
	end
	if walls > 0 and close < 6 then
		return nil
	end

	for _, x in { -HALF, HALF } do
		for _, z in { -DEEP, DEEP } do
			local hit = look(Vector3.new(x, 2, z), Vector3.new(0, -2 - EVEN * 2, 0))
			if
				not hit
				or hit.Material == Enum.Material.Water
				or hit.Normal.Y < LEVEL
				or math.abs(hit.Position.Y - frame.Position.Y) > EVEN
			then
				return nil
			end
		end
	end

	-- Over it: over the tank, and at both ends of the mast's cross bar.
	local over = math.huge
	for _, from in { Vector3.new(0, 1, 0), Vector3.new(-1.4, 1, -1.36), Vector3.new(2, 1, -1.36) } do
		local hit = look(from, UP * (StationModel.Tall + 1))
		if hit then
			over = math.min(over, hit.Distance + 1)
		end
	end
	if over < StationModel.TallLow + 0.4 then
		return nil
	end
	local low = over < StationModel.Tall + 0.4

	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	overlap.FilterDescendantsInstances = ignore
	local tall = (if low then StationModel.TallLow else StationModel.Tall) - 0.2
	if
		not isEmpty(frame * CFrame.new(0, 2.2, 0), Vector3.new(HALF * 2 + 0.4, 3.4, DEEP * 2), overlap)
		or not isEmpty(
			frame * CFrame.new(0.3, tall / 2 + 2, -1.3),
			Vector3.new(3.4, tall - 4.2, 0.6),
			overlap
		)
	then
		return nil
	end
	if close == 6 then
		-- Whatever hangs on the wall behind it, or is let into it.
		local strip = frame * CFrame.new(0, 3.6, -DEEP - 0.5)
		for _, part in Workspace:GetPartBoundsInBox(strip, Vector3.new(HALF * 2 + 0.6, 6, 1.2), overlap) do
			if math.max(part.Size.X, part.Size.Y, part.Size.Z) < HUNG or namesNoWall(part.Name) then
				return nil
			end
		end
	end
	return if low then "low" else "tall"
end

--[[ How it stands on `floor`, its front toward `toward` if it can: the frame for StationModel.build, and whether it
     needs the short mast. Nil where it does not fit any way round. ]]
function StationSpot.on(floor: Vector3, toward: Vector3, ignore: { Instance }): (CFrame?, boolean)
	if isTaken(floor) then
		return nil, false
	end
	local out = flat(toward - floor) or Vector3.zAxis
	for _, turn in { 0, 45, -45, 90, -90, 180 } do
		local frame = facing(floor, CFrame.Angles(0, math.rad(turn), 0):VectorToWorldSpace(out))
		local how = fits(frame, ignore)
		if how then
			return frame, how == "low"
		end
	end
	return nil, false
end

-- The one on their feet nearest the middle of the team: whose floor is looked round, and whose way there is asked for.
local function walker(): Vector3?
	local survivors, centre = Registry.find("SurvivorService"), Support.teamCentre()
	if not survivors or not centre then
		return nil
	end
	local best, gap = nil, math.huge
	for _, player in survivors:getAliveSurvivors() do
		local root = player.Character and RigUtil.getRoot(player.Character)
		local away = if root then (root.Position - centre).Magnitude else math.huge
		if root and away < gap then
			best, gap = root.Position, away
		end
	end
	return best
end

-- Whether somebody can walk from `from` to it. Yields.
local function canWalk(from: Vector3, to: Vector3): boolean
	local path = PathfindingService:CreatePath(AGENT)
	local ok = pcall(function()
		path:ComputeAsync(from, to)
	end)
	if not ok or path.Status ~= Enum.PathStatus.Success then
		return false
	end
	local last, length = from, 0
	for _, point in path:GetWaypoints() do
		length += (point.Position - last).Magnitude
		last = point.Position
	end
	return length <= WALK and (last - to).Magnitude <= ARRIVED
end

-- The walls round a floor, nearest first: where its foot is and which way it looks.
local function wallsRound(
	floor: Vector3,
	params: RaycastParams
): { { foot: Vector3, out: Vector3, away: number } }
	local out = {}
	local first = random:NextNumber(0, math.pi / 4)
	for index = 0, 7 do
		local turn = first + index * math.pi / 4
		local hit =
			Workspace:Raycast(floor + UP * 2.5, Vector3.new(math.cos(turn), 0, math.sin(turn)) * 14, params)
		local normal = if hit and math.abs(hit.Normal.Y) < 0.1 then flat(hit.Normal) else nil
		if hit and normal and hit.Instance.Anchored and not namesNoWall(hit.Instance.Name) then
			table.insert(out, {
				foot = Vector3.new(hit.Position.X, floor.Y, hit.Position.Z),
				out = normal,
				away = hit.Distance,
			})
		end
	end
	table.sort(out, function(a, b): boolean
		return a.away < b.away
	end)
	return out
end

--[[ A place of its own finding, `near` to `far` studs from the team, or nil. Yields. ]]
function StationSpot.search(near: number, far: number): (CFrame?, boolean)
	local root, from = Support.mapRoot(), walker()
	if not root or not from then
		return nil, false
	end
	local asked = 0
	for index = 1, FLOORS do
		if index > 1 then
			task.wait()
		end
		if Support.mapRoot() ~= root then
			return nil, false
		end
		-- Looked up again each time: they walk while this goes on.
		local ignore = StationSpot.loose()
		local params = solid(ignore)
		local turn, away = random:NextNumber(0, math.pi * 2), random:NextNumber(near, far)
		local point = from + Vector3.new(math.cos(turn) * away, 1, math.sin(turn) * away)
		local hit = Workspace:Raycast(point, -UP * (STOREY + 5), params)
		if
			not hit
			or hit.Material == Enum.Material.Water
			or hit.Normal.Y < LEVEL
			or not (hit.Instance:IsA("Terrain") or hit.Instance:IsDescendantOf(root))
			or StartPads.nobodyStands(hit.Instance, root)
		then
			continue
		end
		local frame: CFrame?, low = nil, false
		for place, wall in wallsRound(hit.Position, params) do
			if place > WALLS then
				break
			end
			local floor = wall.foot + wall.out * (DEEP + OFF_WALL)
			local stands = facing(floor, wall.out)
			local how = if isTaken(floor) then nil else fits(stands, ignore)
			if how then
				frame, low = stands, how == "low"
				break
			end
		end
		if not frame then
			frame, low = StationSpot.on(hit.Position, from, ignore)
		end
		if frame then
			asked += 1
			if canWalk(from, frame:PointToWorldSpace(Vector3.new(0, 2, DEEP + 2.5))) then
				return frame, low
			elseif asked >= PATHS then
				return nil, false
			end
		end
	end
	return nil, false
end

return StationSpot
