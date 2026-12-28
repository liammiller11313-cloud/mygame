--!strict
--[[
	SpawnApart — nobody comes back inside somebody else.

	Everybody has a pad of their own, or a place on a ring round it, when a round starts. But whoever comes back later
	(in a break, by a defibrillator, out of a closet) or joins late is put where that place is, whoever stands there by
	now, and a defibrillator puts its owner down right where the helper kneels. Players do not collide, so nobody was
	ever thrown by it. They stood in each other, which looks broken.

	Asked by SurvivorService for every body it places, except in EVERY MAN FOR THEMSELVES, which keeps people apart by
	rules of its own, and in Campaign's escape, whose places are the film's.

	If there is nothing better than the place that was asked for, that is the answer: somebody in somebody is still
	better than somebody in a wall.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local Enums = require(Shared.Enums)
local GameConfig = require(Shared.Config.GameConfig)

local SpawnApart = {}

-- Of two on different floors, neither stands in the other.
local LEVEL = 5
-- The ring that is looked at, and in how many places.
local RING, PLACES = 4, 8
-- A step up or down is a place beside somebody. A roof and the foot of a wall are not.
local STEP = 3
-- What a body needs over its floor, a little clear of it, and how high its middle stands at the least.
local BODY, OFF_FLOOR, STANDS = Vector3.new(2.6, 4.4, 2.6), 0.4, 3
--[[ How long a place that was given out is taken, whoever has a body there by now: a whole team is put down in one
     moment, and none of them has arrived when the next one is asked about. ]]
local TAKEN_FOR = 3

type Place = { who: Player, at: Vector3, given: number }
local given: { Place } = {}

local function apart(a: Vector3, b: Vector3, least: number): boolean
	return math.abs(a.Y - b.Y) >= LEVEL or Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude >= least
end

local function placesOfOthers(player: Player): { Vector3 }
	local now = os.clock()
	local places = {}
	for index = #given, 1, -1 do
		local place = given[index]
		if now - place.given > TAKEN_FOR or place.who == player or place.who.Parent ~= Players then
			table.remove(given, index)
		else
			table.insert(places, place.at)
		end
	end
	for _, other in Players:GetPlayers() do
		local root = other ~= player
			and other.Character
			and other.Character:FindFirstChild("HumanoidRootPart")
		-- The dead lie where they fell, and one can stand over them.
		if
			root
			and root:IsA("BasePart")
			and other:GetAttribute(Attributes.Player.State) ~= Enums.SurvivorState.Dead
		then
			table.insert(places, root.Position)
		end
	end
	return places
end

local function bodies(): { Instance }
	local list: { Instance } = {}
	for _, name in { "Infected", "FL_Gore" } do
		local folder = Workspace:FindFirstChild(name)
		if folder then
			table.insert(list, folder)
		end
	end
	for _, other in Players:GetPlayers() do
		if other.Character then
			table.insert(list, other.Character)
		end
	end
	return list
end

-- The middle of a body beside `at`, along `way`, or nil when nobody could stand there.
local function standBeside(at: Vector3, way: Vector3, ray: RaycastParams, room: OverlapParams): Vector3?
	local there = at + way * RING
	-- Not through a wall, nor through an unseen one: those are the edge of a map.
	if Workspace:Raycast(at, there - at, ray) then
		return nil
	end
	local floor = Workspace:Raycast(there, Vector3.new(0, -(STANDS + STEP), 0), ray)
	if not floor then
		return nil
	end
	local stands = floor.Position + Vector3.yAxis * STANDS
	if math.abs(stands.Y - at.Y) > STEP then
		return nil
	end
	local middle = floor.Position + Vector3.yAxis * (OFF_FLOOR + BODY.Y / 2)
	if #Workspace:GetPartBoundsInBox(CFrame.new(middle), BODY, room) > 0 then
		return nil
	end
	return stands
end

--[[ Where to put `player` down, who was to come to `frame`: there, or beside whoever is there already. It looks the
     same way as before. The place is taken from then on, for whoever is asked about next. ]]
function SpawnApart.beside(frame: CFrame, player: Player): CFrame
	local least = GameConfig.Survivor.SpawnApart
	if least <= 0 then
		return frame
	end
	local others = placesOfOthers(player)
	local function free(at: Vector3): boolean
		for _, other in others do
			if not apart(at, other, least) then
				return false
			end
		end
		return true
	end

	local at = frame.Position
	if not free(at) then
		local list = bodies()
		local ray = RaycastParams.new()
		ray.FilterType = Enum.RaycastFilterType.Exclude
		ray.FilterDescendantsInstances = list
		ray.IgnoreWater = true
		ray.RespectCanCollide = true
		local room = OverlapParams.new()
		room.FilterType = Enum.RaycastFilterType.Exclude
		room.FilterDescendantsInstances = list
		room.RespectCanCollide = true
		room.MaxParts = 1

		--[[ From as high as somebody stands there. A body that lies on the floor would look along it, into every
		     doorstep, and a pad puts people down from a little higher than they end up. ]]
		local under = Workspace:Raycast(at, Vector3.new(0, -(STANDS + STEP * 2), 0), ray)
		local from = if under then Vector3.new(at.X, under.Position.Y + STANDS, at.Z) else at
		-- The two sides first, then behind, then in front, where a helper kneels.
		local right = Vector3.new(frame.RightVector.X, 0, frame.RightVector.Z)
		right = if right.Magnitude > 0.1 then right.Unit else Vector3.xAxis
		for _, eighth in { 0, 4, 7, 5, 1, 3, 6, 2 } do
			local turn = CFrame.Angles(0, eighth * math.pi * 2 / PLACES, 0)
			local spot = standBeside(from, turn:VectorToWorldSpace(right), ray, room)
			if spot and free(spot) then
				frame = frame.Rotation + spot
				break
			end
		end
	end
	table.insert(given, { who = player, at = frame.Position, given = os.clock() })
	return frame
end

return table.freeze(SpawnApart)
