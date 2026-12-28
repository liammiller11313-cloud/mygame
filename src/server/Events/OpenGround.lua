--!nonstrict
--[[
	OpenGround — somewhere in the open the team can really walk to, on a map whose author placed nothing.

	Last Light and the supply drop were written for parts in Events/SupplyDrops, and no map in the
	place has that folder. So on such a map the ground is looked for: Campaign's own finder
	(Round/Campaign/Sites) tests a few dozen places against the world, the way it does for a light
	tower, and Roblox's pathfinder says which of them can be reached on foot.

	A plain module, not a service. ExtractionService starts it at a round's prep and asks it to look
	about at every wave; the supply drop reads what it knows. Support.dropPoints is untouched and
	still wins: a map with pads of its own never gets this far. Campaign's towers read dropPoints
	and must not see what is found here.

	── WHAT IS GOOD GROUND ─────────────────────────────────────────────────────
	Flat enough and clear enough for a trailer, room round it, open sky over it, and dry. Never on a
	map under one roof (MapConfig's `indoors`, or a FIND THE WAY OUT map such as the Backrooms).

	── AND WHY A PATH AS WELL ──────────────────────────────────────────────────
	The finder looks at a place and not at the way there: the far side of a fence, a yard nobody can
	enter and the street under a bridge all pass. `find` asks for a path from where the team is and
	keeps a place only when one gets there in WALK studs or less. No path, no place, and the caller
	does without, as it always did. A path takes the engine a moment, so `find` and `look` yield, and
	at most TRIES are asked for at a time.

	The list is made once per loaded map, and its longest frame is Campaign's own finder, no more.
]]

local CollectionService = game:GetService("CollectionService")
local PathfindingService = game:GetService("PathfindingService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local MapConfig = require(Shared.Config.MapConfig)
local Registry = require(Shared.Util.Registry)
local RigUtil = require(Shared.Util.RigUtil)

local Support = require(script.Parent.Support)
local Sites = require(script.Parent.Parent.Round.Campaign.Sites)

-- A survivor's legs, as every other path in the game asks for them (InfectedBrain, EveryManSpots).
local AGENT = { AgentRadius = 2, AgentHeight = 5, AgentCanJump = true }
local WALK = 500 -- studs on foot, at the most: 28 seconds at a run
local TRIES = 5 -- paths asked for in one go
local SECONDS = 7 -- and no new one after this long
local ARRIVED = 8 -- a path that ends further than this from the place does not get there
local LEVEL = 0.93 -- how upright the floor's normal is: a slope of about 21 degrees
local WET = 14 -- how far over the floor water is looked for
-- What `look` keeps in hand, and how far from the team it looks: a drop's walk (Events/SupplyDrop).
local ENOUGH = 3
-- How far from the workbench (Round/GunBench): the circle of Last Light's flare, and a step round it.
local FROM_BENCH = 16
-- And from the generator of a Classic round (Jobs/Power): a flare or a crate must not land in it.
local FROM_STATION = 24

export type Spot = {
	at: Vector3, -- on the floor
	walked: boolean, -- a path has got here from where the team was
	refused: number, -- how often none did: the least refused are asked about first
}

local OpenGround = {}

local kept: { root: Instance, spots: { Spot } }? = nil
local looking = false
local random = Random.new()

local function warnQuietly(message: string)
	warn("[OpenGround] " .. message)
end

local function underRoof(): boolean
	local id = Support.mapId()
	for _, map: any in MapConfig.Maps do
		if map.id == id then
			return map.indoors == true or map.wayOut == true
		end
	end
	return false
end

--[[ Level enough for a circle of light sticks and a crate. The finder allows a tower's trailer more slope
     than that: it only asks for floor under its corners. ]]
local function isLevel(floor: Vector3): boolean
	local params = RaycastParams.new()
	params.RespectCanCollide = true
	local hit = Workspace:Raycast(floor + Vector3.yAxis * 2, -Vector3.yAxis * 4, params)
	return hit == nil or hit.Normal.Y >= LEVEL
end

--[[ Nothing wet over it. The finder's rays go through water, so the bed of a lake looks like a
     lovely flat field to it. Terrain's water, and a part somebody called Water. ]]
local function isDry(floor: Vector3): boolean
	local params = RaycastParams.new()
	params.IgnoreWater = false
	params.RespectCanCollide = false
	local hit = Workspace:Raycast(floor + Vector3.yAxis * WET, -Vector3.yAxis * (WET - 0.2), params)
	if not hit then
		return true
	end
	return hit.Material ~= Enum.Material.Water
		and not string.find(string.lower(hit.Instance.Name), "water", 1, true)
end

--[[ The places on the live map, found now if they have not been. Does nothing on a map with pads
     of its own, under a roof, or with no map loaded. One long frame, once per map, and a short one:
     yields between the two. ]]
function OpenGround.warm()
	local root = Support.mapRoot()
	if not root or (kept and kept.root == root) then
		return
	end
	local spots: { Spot } = {}
	kept = { root = root, spots = spots }
	if underRoof() or #Support.dropPoints() > 0 then
		return
	end
	local began = os.clock()
	local ok, input = pcall(Sites.gather, root, nil, true)
	if not ok then
		warnQuietly("the finder failed, so no flare and no supply drop here: " .. tostring(input))
		return
	end
	-- The finder has had its frame; the rest is the next one's.
	task.wait()
	for _, candidate in input.candidates do
		if
			candidate.footprint
			and candidate.headroom
			and not candidate.covered
			and candidate.open ~= "Any"
			and isLevel(candidate.position)
			and isDry(candidate.position)
		then
			table.insert(spots, { at = candidate.position, walked = false, refused = 0 })
		end
	end
	print(
		string.format(
			"[OpenGround] %s has no Events/SupplyDrops; the game found %d open place(s) of %d itself (%.0f ms), "
				.. "for Last Light's flare and supply drops",
			root.Name,
			#spots,
			#input.candidates,
			(os.clock() - began) * 1000
		)
	)
end

function OpenGround.forget()
	kept = nil
end

local function spotsNow(): { Spot }
	return if kept and kept.root == Support.mapRoot() then kept.spots else {}
end

-- How many places this map has, whether or not anybody can walk to them.
function OpenGround.count(): number
	return #spotsNow()
end

--[[ Where a path starts: the survivor on their feet who is nearest the middle of the team. The
     middle itself can be inside a wall, or in the air between two roofs. ]]
local function whoWalks(centre: Vector3): Vector3?
	local survivors = Registry.find("SurvivorService")
	if not survivors or typeof(survivors.getAliveSurvivors) ~= "function" then
		return nil
	end
	local best, bestScore = nil, math.huge
	for _, player in survivors:getAliveSurvivors() do
		local root = player.Character and RigUtil.getRoot(player.Character)
		if root then
			local score = (root.Position - centre).Magnitude
			if typeof(survivors.isIncapacitated) == "function" and survivors:isIncapacitated(player) then
				score += 1000
			end
			if score < bestScore then
				best, bestScore = root.Position, score
			end
		end
	end
	return best
end

-- How far it is on foot, or nil when there is no way. Yields.
local function walk(from: Vector3, to: Vector3): number?
	local path = PathfindingService:CreatePath(AGENT)
	local ok = pcall(function()
		path:ComputeAsync(from, to + Vector3.yAxis * 2)
	end)
	if not ok or path.Status ~= Enum.PathStatus.Success then
		return nil
	end
	local points = path:GetWaypoints()
	local last, length = from, 0
	for _, point in points do
		length += (point.Position - last).Magnitude
		last = point.Position
	end
	return if (last - to).Magnitude <= ARRIVED then length else nil
end

-- How far it is on foot to `to` from where the team is, or nil when there is no way, or none of WALK studs. Yields.
function OpenGround.walk(to: Vector3): number?
	local centre = Support.teamCentre()
	local from = centre and whoWalks(centre)
	local length = if from then walk(from, to) else nil
	return if length and length <= WALK then length else nil
end

--[[ Those between `near` and `far` studs of `centre` and not within `clear` studs of anything in
     `keepOff`, in a random order, the ones no path has reached yet after the rest. ]]
local function within(
	centre: Vector3,
	near: number,
	far: number,
	keepOff: { Vector3 }?,
	clear: number?
): { Spot }
	local out = {}
	-- Asked every time: the places are found once a map, and the bench stands in some of its rounds.
	local bench = Registry.find("GunBench")
	local stations = CollectionService:GetTagged(Attributes.JobStationTag)
	for _, spot in spotsNow() do
		local distance = (spot.at - centre).Magnitude
		local free = distance >= near and distance <= far
		free = free and not (bench and bench:isNear(spot.at, FROM_BENCH))
		for _, station in stations do
			free = free and (station:GetPivot().Position - spot.at).Magnitude >= FROM_STATION
		end
		for _, other in keepOff or {} do
			free = free and (spot.at - other).Magnitude >= (clear or 0)
		end
		if free then
			table.insert(out, { spot = spot, distance = distance, roll = random:NextNumber() })
		end
	end
	table.sort(out, function(a, b): boolean
		if a.spot.refused ~= b.spot.refused then
			return a.spot.refused < b.spot.refused
		end
		return a.roll < b.roll
	end)
	--[[ The last two tries go to the nearest there are: in a maze of corridors a far one is
	     nearly always too long a walk, and five of those in a row would be no flare at all. ]]
	for place = TRIES - 1, math.min(TRIES, #out) do
		local nearest = place
		for index = place + 1, #out do
			if
				out[index].spot.refused <= out[nearest].spot.refused
				and out[index].distance < out[nearest].distance
			then
				nearest = index
			end
		end
		out[place], out[nearest] = out[nearest], out[place]
	end
	local spots = {}
	for _, entry in out do
		table.insert(spots, entry.spot)
	end
	return spots
end

--[[ One place `near` to `far` studs from the team that a path of WALK studs or less gets to, or nil,
     and in words why. Asks for at most TRIES paths, one after the other. Yields. ]]
function OpenGround.find(near: number, far: number, keepOff: { Vector3 }?, clear: number?): (Vector3?, string)
	local centre = Support.teamCentre()
	local from = centre and whoWalks(centre)
	if not centre or not from then
		return nil, "nobody is up to walk there"
	end
	local spots = within(centre, near, far, keepOff, clear)
	if #spots == 0 then
		return nil, string.format("no open ground %d to %d studs from the team", near, far)
	end
	local root = Support.mapRoot()
	local giveUp = os.clock() + SECONDS
	local tried = 0
	for index = 1, math.min(TRIES, #spots) do
		if os.clock() >= giveUp then
			break
		end
		tried += 1
		local spot = spots[index]
		local length = walk(from, spot.at)
		if Support.mapRoot() ~= root then
			return nil, "the map changed"
		end
		if length and length <= WALK then
			spot.walked = true
			return spot.at, string.format("%d studs on foot, path %d of %d", math.floor(length), tried, TRIES)
		end
		spot.refused += 1
	end
	return nil, string.format("%d path(s) asked for, and none gets there in %d studs", tried, WALK)
end

--[[ The places a path has reached this map, `near` to `far` studs from the team now. Never yields:
     an event is drawn and started in one tick. A place reached once can still be reached; how long
     the walk is from here is only guessed at, by the straight line. ]]
function OpenGround.reached(near: number, far: number): { Vector3 }
	local out = {}
	local centre = Support.teamCentre()
	if centre then
		for _, spot in within(centre, near, far) do
			if spot.walked then
				table.insert(out, spot.at)
			end
		end
	end
	return out
end

--[[ Has a few places ready for `reached`: asks for paths, at most TRIES, until ENOUGH in this band
     have been got to. Called as a wave starts; costs nothing once they are. Never two at once. ]]
function OpenGround.look(near: number, far: number)
	if looking or #spotsNow() == 0 then
		return
	end
	looking = true
	task.spawn(function()
		local ok, err = pcall(function()
			local centre = Support.teamCentre()
			local from = centre and whoWalks(centre)
			if not centre or not from then
				return
			end
			local root = Support.mapRoot()
			local have, tried = #OpenGround.reached(near, far), 0
			for _, spot in within(centre, near, far) do
				if have >= ENOUGH or tried >= TRIES or Support.mapRoot() ~= root then
					break
				end
				if not spot.walked then
					tried += 1
					local length = walk(from, spot.at)
					if length and length <= WALK then
						spot.walked = true
						have += 1
					else
						spot.refused += 1
					end
				end
			end
		end)
		looking = false
		if not ok then
			warnQuietly("could not look for a way: " .. tostring(err))
		end
	end)
end

return OpenGround
