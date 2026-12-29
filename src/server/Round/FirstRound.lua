--!nonstrict
--[[
	FirstRound: who has never finished a round yet, and whether the round that is on is one player's first and
	nobody else's.

	Three things ask. The film before a Campaign round, which a first round can go without (Round/Campaign/Intro,
	IntroConfig.FirstRound); the round's own clock, which waits for somebody new and alone no longer than they
	need (GameModeConfig.FirstRound, RoundService); and the lobby before it, for the same reason (MatchmakingService,
	isFirstAlone, which the vote for the map goes by as well).

	By the finished rounds in their profile, and only where that is known for certain: a profile that is late, or
	that could not be read, is anybody's, and an old player is never treated as a new one by mistake. UI/PlayNow goes
	by the same number on their own screen.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameModeConfig = require(Shared.Config.GameModeConfig)
local Registry = require(Shared.Util.Registry)

local FIRST = GameModeConfig.FirstRound
local MODES = GameModeConfig.Modes

local FirstRound = {}

-- Whether this player has never finished a round, and that is known.
function FirstRound.isNew(player: Player): boolean
	local profiles = Registry.find("ProfileService")
	return profiles ~= nil
		and profiles:isReady(player)
		and not profiles:isDegraded(player)
		and profiles:getLifetime(player).rounds == 0
end

--[[ Whether this round is a first one that nobody else is in, so that its clock can be the short one. Asked again at
     every step of the wait, because a friend may come: from then on everything is a team's. ]]
function FirstRound.isAlone(mode: string): boolean
	if not FIRST.Enabled or (mode ~= MODES.Classic and mode ~= MODES.Campaign) then
		return false
	end
	local survivors = Registry.find("SurvivorService")
	if not survivors then
		return false
	end
	local ok, alone = pcall(function()
		local inIt = survivors:getAliveSurvivors()
		return #inIt == 1 and FirstRound.isNew(inIt[1])
	end)
	return ok and alone
end

return FirstRound
