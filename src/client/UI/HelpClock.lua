--!strict
--[[
	HelpClock — how long until a survivor somebody is helping is back on their
	feet, and whose hands are on them.

	Three places say it: the card of the person on the floor (OverlayController),
	their panel on everybody's screen (TeamPanel) and the marker over them
	(LifelineController). All three count down to the one stamp the server wrote
	when the hold began (Attributes.Player.HelpEndsAt), by the server's own clock,
	so every machine says the same number at the same moment. Whoever is doing the
	helping has PromptController's hold bar instead, which goes by the same stamp.

	A Common's claw makes a revive stand still for a moment. The server moves the
	stamp on by that long and says until when it stands (HelpHeldUntil), and until
	then the clock shows what was left when the claw landed. It never goes back: the
	word of a claw is on its way for a tenth of a second, in which this machine has
	counted on, and a 2 that turned into a 3 again would read as time taken away.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local WallyConfig = require(Shared.Config.WallyConfig)

local PA = Attributes.Player

local HelpClock = {}

-- The least there was left of each hold that is running, so that no clock goes back.
local least: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any
-- Further back than this is another hold, begun before anybody saw that the last one had ended.
local ANOTHER_HOLD = 1

--[[ How much of the hold on them is left, in seconds, or nil while nobody is
     helping them. ]]
function HelpClock.left(target: Player): number?
	local endsAt = tonumber(target:GetAttribute(PA.HelpEndsAt)) or 0
	if endsAt <= 0 then
		least[target] = nil
		return nil
	end
	local heldUntil = tonumber(target:GetAttribute(PA.HelpHeldUntil)) or 0
	local left = math.max(endsAt - math.max(Workspace:GetServerTimeNow(), heldUntil), 0)
	local before = least[target]
	if before and left > before and left - before < ANOTHER_HOLD then
		left = before
	end
	least[target] = left
	return left
end

-- Whether a claw has it standing still just now.
function HelpClock.isHeldUp(target: Player): boolean
	return (tonumber(target:GetAttribute(PA.HelpHeldUntil)) or 0) > Workspace:GetServerTimeNow()
end

--[[ The whole seconds left, or nil while nobody is helping them. Never 0: the
     last second stays up until the server says it is done, which on a slow
     connection is a moment after the clock ran out. ]]
function HelpClock.seconds(target: Player): number?
	local left = HelpClock.left(target)
	return if left then math.max(math.ceil(left), 1) else nil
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

-- Whether it is Wally who has them, for somebody who is alone.
function HelpClock.isWally(target: Player): boolean
	return target:GetAttribute(PA.HelpedBy) == WallyConfig.Alone.HelperId
end

return HelpClock
