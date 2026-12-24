--!nonstrict
--[[
	Car Alarm — a car near the team gets an alarm, and nobody is told.

	All this does is ask Level/AlarmService to arm one: a small red light starts blinking on its dash,
	and from then on, for the rest of the round, a shot that hits the car sets it off. What happens
	then is the player's doing and not the draw's, so it is not this event's either: this one is over
	in a few seconds, with nothing to stop and no banner (`quiet` in EventConfig).

	A map with no car and no window that breaks is never offered it, and never more than two are armed
	in a round. Not in Versus, whose two halves have to meet the same things.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local EventConfig = require(Shared.Config.EventConfig)
local GameModeConfig = require(Shared.Config.GameModeConfig)
local Registry = require(Shared.Util.Registry)

local Support = require(script.Parent.Parent.Support)

local CarAlarm = {}

CarAlarm.claims = { EventConfig.Id.CarAlarm }

function CarAlarm.supported(): boolean
	local alarms = Registry.find("AlarmService")
	local centre = Support.teamCentre()
	return alarms ~= nil
		and centre ~= nil
		and Workspace:GetAttribute(Attributes.Game.Mode) ~= GameModeConfig.Modes.Versus
		and alarms:canArm(centre)
end

-- Why supported() says no, for the Studio test trigger (RandomEventDirector).
function CarAlarm.explain(): string
	return "no car (or, on a map without cars, no window that breaks) 30 to 180 studs from the team, two are armed "
		.. "already, or this is Versus; the [AlarmService] line in the Output says what the map has"
end

function CarAlarm.start()
	local alarms = Registry.find("AlarmService")
	local centre = Support.teamCentre()
	if not alarms or not centre or not alarms:arm(centre) then
		return false, "no car near the team that a body could stand beside"
	end
	return
end

-- Nothing: AlarmService owns the alarm, and takes it down with the round.
function CarAlarm.stop() end

return CarAlarm
