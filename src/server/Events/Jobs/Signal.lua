--!nonstrict
--[[
	THE SIGNAL — stand in the circle until the radio hears you (Events/JobService).

	An amber circle somewhere on the map with a field antenna in it. While somebody on their feet stands in it the count
	goes up, half as fast again with two or more, and it never goes down. At the half the horde hears it as well, and the
	wave's next wall comes now (DirectorService:callSurge). When it is through, a supply drop lands right there and stays
	for DROP_STAYS seconds.

	Where somebody stands is the server's own measuring. Nothing is asked of a client.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ClassicConfig = require(Shared.Config.ClassicConfig)
local Registry = require(Shared.Util.Registry)

local AntennaModel = require(script.Parent.Parent.Parent.Assets.AntennaModel)
local LightMarks = require(script.Parent.Parent.Parent.Assets.LightMarks)
local SupplyDrop = require(script.Parent.Parent.Events.SupplyDrop)

local JOBS = ClassicConfig.Jobs
local SIGNAL = JOBS.Signal

local AMBER = Color3.fromRGB(255, 170, 60)
local CLEAR, CLEAR_IN = 0.45, 0.12 -- how see-through the band is, with nobody in it and with somebody
local LOW, HIGH = -1, 9 -- how far over the circle's floor a body in it may be: a jump counts, the floor above does not
local BLINK = 0.6
local DROP_STAYS = 60

local random = Random.new()

local Signal = { id = "Signal" }

local function takeDown(state: any)
	if state.marks then
		state.marks:Destroy()
		state.marks = nil
	end
	state.ring, state.antenna = nil, nil
end

local function takeDrop(state: any)
	local drop = state.drop
	state.drop = nil
	if drop then
		pcall(SupplyDrop.stop, drop)
		drop.marker:Destroy()
	end
end

local function mark(name: string, at: Vector3, size: Vector3, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CFrame = CFrame.new(at)
	part.Parent = parent
	return part
end

function Signal.supported(context: any): boolean
	context.state.at = context.place(JOBS.Near, JOBS.Far, SIGNAL.Radius)
	return context.state.at ~= nil
end

function Signal.start(context: any)
	local state = context.state
	takeDown(state)
	takeDrop(state)
	local at = state.at
	local marks = Instance.new("Folder")
	marks.Name = "Signal"
	marks.Parent = context.folder
	state.marks = marks
	state.ring = LightMarks.ring("Circle", at, Vector3.zAxis, {
		radius = SIGNAL.Radius,
		band = 0.32,
		color = AMBER,
		clear = CLEAR,
		ticks = 24,
	}, marks)
	state.antenna = AntennaModel.build(at, random:NextNumber() * math.pi * 2)
	state.antenna.model.Parent = marks
	-- As wide as the circle, for the sign and for whoever reads from it that they are there (UI/JobGuide).
	local goal =
		mark("Goal", at + Vector3.yAxis * 3, Vector3.new(SIGNAL.Radius * 2, 6, SIGNAL.Radius * 2), marks)

	state.seconds, state.held, state.blink = 0, false, 0
	state.called = false
	state.quarter = 0
	state.needs = if context.team <= 1 then SIGNAL.Alone else SIGNAL.Seconds
	context.show("SIGNAL", "SECONDS", state.needs)
	context.goal(goal)
	context.say("We can barely hear you. Stand at the antenna until the signal is through.", 5)
end

local function inCircle(context: any): number
	local at, count = context.state.at, 0
	for _, entry in context.players() do
		local offset = entry.root.Position - at
		if
			offset.Y >= LOW
			and offset.Y <= HIGH
			and offset.X * offset.X + offset.Z * offset.Z <= SIGNAL.Radius * SIGNAL.Radius
		then
			count += 1
		end
	end
	return count
end

function Signal.update(context: any, dt: number): string
	local state = context.state
	local count = inCircle(context)
	local held = count > 0
	if held ~= state.held then
		state.held = held
		LightMarks.colorRing(state.ring, AMBER, if held then CLEAR_IN else CLEAR)
		state.antenna.light.Enabled = true
	end
	if not held then
		return "going"
	end
	state.blink += dt
	if state.blink >= BLINK then
		state.blink = 0
		state.antenna.light.Enabled = not state.antenna.light.Enabled
	end

	state.seconds += dt * (if count > 1 then SIGNAL.More else 1)
	context.count(state.seconds)
	if state.seconds >= state.needs then
		return "done"
	end
	local quarter = math.floor(state.seconds / state.needs * 4)
	if quarter > state.quarter then
		state.quarter = quarter
		context.play("UI", "Callout", state.at + Vector3.yAxis * 2)
	end
	if not state.called and state.seconds >= state.needs / 2 then
		state.called = true
		context.say("Keep it up. They can hear it too, so watch your backs.", 3)
		local director = Registry.find("DirectorService")
		if director then
			director:callSurge()
		end
	end
	return "going"
end

function Signal.stop(context: any, why: string)
	local state = context.state
	takeDown(state)
	if why == "lost" then
		context.say("We lost you. We will try again later.", 3)
	elseif why == "done" then
		local marker = mark("Drop", state.at - Vector3.yAxis * 0.1, Vector3.new(4, 0.2, 4), context.folder)
		local drop = { state = {}, marker = marker, quiet = true }
		local ok, landed, reason = pcall(SupplyDrop.start, drop)
		state.drop = drop
		state.dropLeft = DROP_STAYS
		if not ok or landed == false then
			warn(
				"[JobService] the signal is through and no drop came: "
					.. tostring(if ok then reason else landed)
			)
			takeDrop(state)
		end
		context.say(
			if state.drop
				then "Loud and clear. Supplies are coming down right where you are."
				else "Loud and clear. Good work.",
			4
		)
	end
end

function Signal.rest(context: any, dt: number): boolean
	local state = context.state
	if not state.drop then
		return false
	end
	state.dropLeft -= dt
	if state.dropLeft <= 0 then
		takeDrop(state)
		return false
	end
	return true
end

function Signal.clear(context: any)
	takeDown(context.state)
	takeDrop(context.state)
end

return Signal
