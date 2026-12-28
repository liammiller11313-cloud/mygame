--!nonstrict
--[[
	THE NEST — some of them are asleep near by; get rid of them before they wake (Events/JobService).

	The nest is one of SleeperService's own, laid for this: out of sight, beside something the map has to offer. How it
	breathes, what wakes it and what it does then are that service's. Here its dead are counted, whether they woke or
	not, and a sign stands over the place for as long as they sleep. Awake they come to the team by themselves.

	When the time is up it is an ordinary nest and gives up waiting like any other.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ClassicConfig = require(Shared.Config.ClassicConfig)
local Registry = require(Shared.Util.Registry)

local NEST = ClassicConfig.Jobs.Nest

-- What it takes to be one: a nest in a tight corner can turn out smaller than it was meant to be.
local LEAST = 3
local FURTHER = 1.5
local BUILDING = 3 -- seconds its bodies may take to stand there, two a frame

local Nest = { id = "Nest" }

local function sizeFor(team: number): number
	return if team <= 1 then NEST.Alone elseif team >= NEST.BigFrom then NEST.Big else NEST.Team
end

local function takeDown(state: any)
	if state.goal then
		state.goal:Destroy()
		state.goal = nil
	end
end

function Nest.supported(context: any): boolean
	local sleepers = Registry.find("SleeperService")
	return sleepers ~= nil
		and typeof(sleepers.layFor) == "function"
		and sleepers:roomFor(sizeFor(context.team)) >= LEAST
end

-- Yields until the bodies stand there: only then is it known how many they are.
function Nest.start(context: any): boolean?
	local state = context.state
	takeDown(state)
	local sleepers = Registry.get("SleeperService")
	local size = sizeFor(context.team)
	-- In the open there may be nowhere out of their sight that near. Then further away.
	local nest = sleepers:layFor(size, NEST.Near, NEST.Far)
		or sleepers:layFor(size, NEST.Far, NEST.Far * FURTHER)
	if not nest then
		return false
	end
	local waited = 0
	while nest.pending and waited < BUILDING do
		waited += task.wait()
		if context.over then
			return false
		end
	end
	if nest.pending or #nest.bodies < LEAST then
		-- Too few to ask for. They stay what they are, and wake like any other.
		return false
	end
	state.nest, state.bodies = nest, table.clone(nest.bodies)
	local goal = Instance.new("Part")
	goal.Name = "Nest"
	goal.Size = Vector3.new(12, 6, 12)
	goal.Transparency = 1
	goal.Anchored = true
	goal.CanCollide = false
	goal.CanQuery = false
	goal.CanTouch = false
	goal.CFrame = CFrame.new(nest.centre + Vector3.yAxis * 3)
	goal.Parent = context.folder
	state.goal = goal
	context.show("NEST", "INFECTED", #state.bodies)
	context.goal(goal)
	context.say("Some of them are asleep near you. Get rid of them before they wake up.", 5)
	return nil
end

function Nest.update(context: any): string
	local state = context.state
	local infected = Registry.find("InfectedService")
	local left = 0
	for _, body in state.bodies do
		if body.Parent and infected and infected:isTracked(body) then
			left += 1
		end
	end
	context.count(#state.bodies - left)
	if left == 0 then
		return "done"
	end
	if state.goal and not Registry.get("SleeperService"):isAsleep(state.nest) then
		context.goal(nil)
		takeDown(state)
	end
	return "going"
end

function Nest.stop(context: any, why: string)
	takeDown(context.state)
	context.state.nest, context.state.bodies = nil, nil
	if why == "done" then
		context.say("That is one nest less. Good work.", 3)
	elseif why == "lost" then
		context.say("Leave them. Just keep your distance.", 3)
	end
end

function Nest.clear(context: any)
	takeDown(context.state)
end

return Nest
