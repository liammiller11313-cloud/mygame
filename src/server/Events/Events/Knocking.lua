--!nonstrict
--[[
	Knocking: three heavy blows from somewhere close, a pause, three more, faster. Then it gives, and
	a few come out of there.

	Nothing on any screen says so but the caption, which has the side it comes from. The team has eight
	seconds to face it or to leave. The maps are built by hand and have no door that could be held shut
	from inside, so there is no door: the place is one that nobody has a line to, 45 to 80 studs off, and
	the sound is the whole of it. Under a roof it is metal, out in the street it is wood. A place nobody
	can see is easily one with no way out, so a path from it is asked for before the first blow.

	It comes in the quiet at the top of a wave with time left in it (Moment), and holds the wave's own
	wall back until it is over (DirectorService:hush). At most once a round.
]]

local PathfindingService = game:GetService("PathfindingService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Enums = require(Shared.Enums)
local EventConfig = require(Shared.Config.EventConfig)
local MapConfig = require(Shared.Config.MapConfig)
local Registry = require(Shared.Util.Registry)

local Moment = require(script.Parent.Parent.Moment)
local Support = require(script.Parent.Parent.Support)
local SpawnPlacement = require(script.Parent.Parent.Parent.Director.SpawnPlacement)
local SpawnVolume = require(script.Parent.Parent.Parent.Director.SpawnVolume)

local COMMON = Enums.Infected.Common

local BLOWS = { 0, 0.7, 1.4, 4.5, 5, 5.5 }
local GIVES = 8 -- and then it breaks
local SURE = 1.5 -- after that somebody has to be there
local OUT = 12 -- studs round the place they come out of
local ROUND_THE_CORNER = 60 -- when somebody has walked up to it: from near there, and still out of sight
-- How many, by headcount.
local COME = table.freeze({ 3, 4, 5, 5, 6, 6, 7, 7 })

local CLOSEST = 45 -- DirectorConfig.Spawning's least for anything that appears
local FURTHEST = 85
local PLACE = {
	minDistance = 47, -- two over the least anything may appear at, for a team that takes a step toward it
	maxDistance = 80,
	requireOutOfSight = true,
	unseen = true,
	minFlowAhead = -math.huge, -- on any side of them, not only the way they are going
	maxFlowAhead = math.huge,
	attempts = 48,
	kind = COMMON,
}

local MOMENT: Moment.Needs = { step = "Stalk", into = 5, left = 25 }

local Knocking = {}

Knocking.claims = { EventConfig.Id.Knocking }

local function characters(): { Model }
	local survivors = Registry.find("SurvivorService")
	return if survivors then survivors:getSurvivorCharacters() else {}
end

Knocking.supported = Moment.isForATeam

function Knocking.explain(): string
	return "it knocks in Classic and Campaign only"
end

-- Still far enough from everybody for a body to appear, near enough to be heard, and out of their view.
local function isStillGood(at: Vector3): boolean
	local director = Registry.find("DirectorService")
	local near = director and director:getNearest(at)
	if not near then
		return false
	end
	local far = (near - at).Magnitude
	return far >= CLOSEST and far <= FURTHEST and not SpawnPlacement.seenNow(characters(), at, COMMON)
end

local function comeOut(at: Vector3)
	local director = Registry.find("DirectorService")
	if not director then
		return
	end
	local audio = Registry.find("AudioService")
	if audio then
		audio:play("Destruction", "Wood", at + Vector3.new(0, 3, 0))
	end
	local people = characters()
	local open = isStillGood(at)
	director:sendFrom(at, COMMON, COME[math.clamp(#people, 1, #COME)], if open then OUT else ROUND_THE_CORNER)
end

--[[ There was no room for a single one of them in there after all, once in eighty: then from round about, still
     out of sight. A door that gives and nobody behind it is no fright. ]]
local function makeSure(at: Vector3)
	local infected, director = Registry.find("InfectedService"), Registry.find("DirectorService")
	if not infected or not director then
		return
	end
	for _, model in infected:getAlive(COMMON) do
		if (model:GetPivot().Position - at).Magnitude < ROUND_THE_CORNER then
			return
		end
	end
	director:sendFrom(at, COMMON, COME[math.clamp(#characters(), 1, #COME)], ROUND_THE_CORNER)
end

--[[ A place, and then whether anybody can walk from it to the team, as a Common's own brain would ask. The answer
     takes a moment (ComputeAsync yields), and this is asked again twice a second, so it says no until it is there. ]]
local function placeFor(context: any): Vector3?
	local state = context.state
	if state.place and state.way then
		if isStillGood(state.place) then
			return state.place
		end
		state.place, state.way = nil, false
	end
	if state.asking then
		return nil
	end
	local at = SpawnPlacement.find(characters(), PLACE)
	local director = Registry.find("DirectorService")
	local target = at and director and director:getNearest(at)
	if not at or not target or not isStillGood(at) then
		return nil
	end
	state.place, state.way, state.asking = at, false, true
	task.spawn(function()
		local body = SpawnVolume.sizeFor(COMMON)
		local path = PathfindingService:CreatePath({
			AgentRadius = body.X * 0.5,
			AgentHeight = body.Y,
			AgentCanJump = true,
		})
		local ok = pcall(function()
			path:ComputeAsync(at + Vector3.yAxis * 2, target)
		end)
		state.asking = false
		state.way = ok and path.Status == Enum.PathStatus.Success
		if not state.way then
			state.place = nil
		end
	end)
	return nil
end

local function begin(context: any): boolean
	local director = Registry.find("DirectorService")
	local at = placeFor(context)
	if not director or not at then
		return false
	end
	local map = MapConfig.get(Support.mapId())
	local key = if map and map.indoors then "KnockMetal" else "KnockWood"
	local beats = {}
	for _, second in BLOWS do
		table.insert(beats, {
			at = second,
			act = function()
				Moment.sound(key, at + Vector3.new(0, 4, 0))
			end,
		})
	end
	table.insert(beats, {
		at = GIVES,
		act = function()
			comeOut(at)
		end,
	})
	table.insert(beats, {
		at = GIVES + SURE,
		act = function()
			makeSure(at)
		end,
	})
	director:hush(GIVES)
	Moment.play(context, beats)
	return true
end

Knocking.soon = Moment.isSoon

function Knocking.start(context: any)
	Moment.await(context, MOMENT, begin)
end

function Knocking.update(context: any, now: number)
	Moment.waiting(context, now)
end

function Knocking.stop(context: any)
	Moment.stop(context)
end

return Knocking
