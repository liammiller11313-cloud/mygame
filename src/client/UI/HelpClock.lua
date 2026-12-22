--!strict
--[[
	HelpClock — how long until a survivor somebody is helping is back on their
	feet, and whose hands are on them.

	Three places say it: the card of the person on the floor (OverlayController),
	their panel on everybody's screen (TeamPanel) and the marker over them
	(LifelineController). All three count down to the one stamp the server wrote
	when the hold began (Attributes.Player.HelpEndsAt), by the server's own clock,
	so every machine says the same number at the same moment.

	Whoever is doing the helping has PromptController's hold bar instead, which got
	the same length in the server's answer to their key.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)

local PA = Attributes.Player

local HelpClock = {}

--[[ The whole seconds left, or nil while nobody is helping them. Never 0: the
     last second stays up until the server says it is done, which on a slow
     connection is a moment after the clock ran out. ]]
function HelpClock.seconds(target: Player): number?
	local endsAt = tonumber(target:GetAttribute(PA.HelpEndsAt)) or 0
	if endsAt <= 0 then
		return nil
	end
	return math.max(math.ceil(endsAt - Workspace:GetServerTimeNow()), 1)
end

-- Who is helping them, or nil: nobody, or somebody who has just left.
function HelpClock.helper(target: Player): Player?
	local userId = tonumber(target:GetAttribute(PA.HelpedBy)) or 0
	for _, other in Players:GetPlayers() do
		if userId ~= 0 and other.UserId == userId then
			return other
		end
	end
	return nil
end

return HelpClock
