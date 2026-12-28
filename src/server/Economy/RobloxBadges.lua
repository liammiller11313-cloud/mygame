--!nonstrict
--[[
	RobloxBadges — gives a player one of the badges the owner has made on Roblox.

	A plain module and not a service: it is told whom and which, and decides nothing about who has earned what. Two
	ask it, the titles of the service record (LeaderboardService) and the game's own badges (BadgeService), and every
	trap there is in giving one is in here once.

	Never from Studio, where a test would hand out the real thing: a badge is public and for ever. Never for a profile
	that could not be read, which knows nothing of what its player has done, nor for one that is only lent for a test.
	Every call can fail, and none of them matters to a round.
]]

local BadgeService = game:GetService("BadgeService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local EngineCompat = require(Shared.Util.EngineCompat)
local Registry = require(Shared.Util.Registry)

local RobloxBadges = {}

local warned: { [number]: boolean } = {}

-- Whether anything may be given to this player at all, as things are at this moment.
function RobloxBadges.mayGive(player: Player): boolean
	local profiles = Registry.find("ProfileService")
	return not RunService:IsStudio()
		and player.Parent ~= nil
		-- The players of a test in Studio have ids below 1.
		and player.UserId > 0
		and profiles ~= nil
		and profiles:isReady(player)
		and not profiles:isDegraded(player)
		and not profiles:isLent(player)
end

--[[
	Gives them the badge, if they have not got it. True when they have it now, by this or from before; false when it
	is to be asked again later, for most failures are a busy minute. Yields for one or two web calls.

	`what` is what the badge is for, for the warning. A plain "no" is usually an id from another experience, or a
	badge that is switched off, which is worth saying where the id was pasted: nothing else would show that no badge
	ever came. It is said once for each id.
]]
function RobloxBadges.give(player: Player, badgeId: number, what: string): boolean
	local known, has = pcall(function()
		return BadgeService:UserHasBadgeAsync(player.UserId, badgeId)
	end)
	if known and has == true then
		return true
	end
	-- Whoever has left meanwhile has nothing to be asked for, or warned about.
	if not player.Parent then
		return false
	end
	local awarded, answer = pcall(function()
		return EngineCompat.method(BadgeService, "AwardBadgeAsync", "AwardBadge")(
			BadgeService,
			player.UserId,
			badgeId
		)
	end)
	if awarded and answer == true then
		return true
	end
	if player.Parent and not warned[badgeId] then
		warned[badgeId] = true
		warn(
			string.format(
				"[RobloxBadges] could not award badge %d for %s: %s",
				badgeId,
				what,
				if awarded
					then "Roblox said no. Is it a badge of this experience, and is it enabled?"
					else tostring(answer)
			)
		)
	end
	return false
end

return RobloxBadges
