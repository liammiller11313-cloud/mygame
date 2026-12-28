--!nonstrict
--[[
	JobPlaces — somewhere for one of the radio's jobs (Events/JobService), on a map nobody has marked anything on.

	Under the sky it is OpenGround's: flat, clear, dry, and a path has got there. Under a roof, or where there is no open
	ground in reach, it is the floor under one of the map's item pads that nobody has claimed, or under one of the places
	the horde comes from, when there is room round it to all sides and a path gets there. With neither there is no place,
	and the caller does without.

	What it keeps off: the workbench, a shut loot room, boards somebody has nailed up, the generator of THE POWER, and
	Last Light's flare.

	`find` yields: it asks the engine for a path or a few of them, never more than TRIES. Rays are cast for at most LOOKS
	places of either kind, once each.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local RaycastUtil = require(Shared.Util.RaycastUtil)
local Registry = require(Shared.Util.Registry)

local OpenGround = require(script.Parent.OpenGround)
local ShutRoom = require(script.Parent.Parent.Level.ShutRoom)
local Support = require(script.Parent.Support)

local ITEM_SPAWN_TAG = "FL_ItemSpawn"

local LOOKS = 8 -- pads looked at with rays, and as many of the others
local TRIES = 3 -- and paths asked for, of those with room
local WAYS = 8 -- to so many sides
local CHEST = 2.5
local HEAD = 7 -- clear over the floor: a survivor and a bit
local DROP = 12 -- a place may hang this far over its floor
local EVEN = 0.8 -- the floor round it is no more than this higher or lower
local FROM_BENCH = 16
local FROM_BOARDS = 16
local FROM_STATION = 24
local FROM_FLARE = 30

local random = Random.new()

local JobPlaces = {}

-- Whether something else has this ground already.
local function isTaken(at: Vector3): boolean
	local bench = Registry.find("GunBench")
	if bench and bench:isNear(at, FROM_BENCH) then
		return true
	end
	local boards = Registry.find("BoardService")
	if boards and typeof(boards.near) == "function" and boards:near(at, FROM_BOARDS) then
		return true
	end
	for _, station in CollectionService:GetTagged(Attributes.JobStationTag) do
		if
			station:IsA("PVInstance")
			and station:IsDescendantOf(Workspace)
			and (station:GetPivot().Position - at).Magnitude < FROM_STATION
		then
			return true
		end
	end
	local flare = Workspace:FindFirstChild("FL_Extraction")
	local circle = flare and flare:FindFirstChild("Circle")
	return circle ~= nil and circle:IsA("BasePart") and (circle.Position - at).Magnitude < FROM_FLARE
end

-- People, the horde and what lies about: none of it is a wall or a floor.
local function loose(): { Instance }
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

--[[ The floor under `pad` when there is `room` studs of it to all sides, as even as a floor is, with nothing standing on
     it at the height of a chest and nothing over it. Nil otherwise: a shelf, a corridor, a corner. ]]
local function floorUnder(pad: BasePart, room: number, ignore: { Instance }): Vector3?
	local floor = RaycastUtil.groundAt(pad.Position, DROP, ignore, 1)
	if not floor then
		return nil
	end
	local params = RaycastUtil.excluding(ignore)
	params.RespectCanCollide = true
	local chest = floor + Vector3.yAxis * CHEST
	if Workspace:Raycast(chest, Vector3.yAxis * (HEAD - CHEST), params) then
		return nil
	end
	for way = 1, WAYS do
		local turn = way / WAYS * math.pi * 2
		local out = Vector3.new(math.cos(turn), 0, math.sin(turn)) * room
		if Workspace:Raycast(chest, out, params) then
			return nil
		end
		if way % 2 == 0 then
			local ground = Workspace:Raycast(chest + out * 0.8, Vector3.yAxis * -(CHEST + EVEN), params)
			if not ground or math.abs(ground.Position.Y - floor.Y) > EVEN then
				return nil
			end
		end
	end
	return floor
end

-- Those of `parts` that are the map's and in reach, in no order.
local function inReach(parts: { any }, centre: Vector3, near: number, far: number): { BasePart }
	local out = {}
	local root = Support.mapRoot()
	for _, part in parts do
		if part:IsA("BasePart") and root and part:IsDescendantOf(root) then
			local away = (part.Position - centre).Magnitude
			if away >= near and away <= far then
				table.insert(out, part)
			end
		end
	end
	for index = #out, 2, -1 do
		local swap = random:NextInteger(1, index)
		out[index], out[swap] = out[swap], out[index]
	end
	return out
end

--[[ One place `near` to `far` studs from the team with `room` studs round it, on the floor, and the pad it lies on when
     it is one of the map's: whoever takes the place reserves that (ItemPlacer:reservePad). Or nil. Yields. ]]
function JobPlaces.find(near: number, far: number, room: number): (Vector3?, BasePart?)
	local root = Support.mapRoot()
	local centre = Support.teamCentre()
	if not root or not centre then
		return nil, nil
	end
	-- Those a path has reached already cost nothing.
	local known = {}
	for _, at in OpenGround.reached(near, far) do
		if not isTaken(at) then
			table.insert(known, at)
		end
	end
	if #known > 0 then
		return known[random:NextInteger(1, #known)], nil
	end
	if OpenGround.count() > 0 then
		local at = OpenGround.find(near, far)
		if Support.mapRoot() ~= root then
			return nil, nil
		end
		if at and not isTaken(at) then
			return at, nil
		end
	end
	local ignore = loose()
	local placer, level = Registry.find("ItemPlacer"), Registry.find("LevelService")
	local tried = 0
	for turn = 1, 2 do
		local pads = turn == 1
		local parts = if pads
			then CollectionService:GetTagged(ITEM_SPAWN_TAG)
			elseif level then level:getSpawnNodes()
			else {}
		local looked = 0
		for _, part in inReach(parts, centre, near, far) do
			if looked >= LOOKS or tried >= TRIES then
				break
			end
			-- A pad with something on it is that thing's.
			if pads and not (placer and placer:isPadFree(part)) then
				continue
			end
			looked += 1
			local floor = floorUnder(part, room, ignore)
			if floor and not isTaken(floor) and not ShutRoom.holds(floor + Vector3.yAxis) then
				tried += 1
				local length = OpenGround.walk(floor)
				if Support.mapRoot() ~= root then
					return nil, nil
				end
				if length and not (pads and not placer:isPadFree(part)) then
					return floor, if pads then part else nil
				end
			end
		end
	end
	return nil, nil
end

return JobPlaces
