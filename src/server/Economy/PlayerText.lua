--!nonstrict
--[[
	PlayerText — what Roblox says of a text a player has typed, and how often somebody may ask.

	Two places take words from players: a gun's name (Economy/GunsmithService) and a line to the owner
	(Economy/FeedbackService). Roblox's own rule for both together is one text a minute from one person, so the clock
	is one as well and lives here. It goes by account and not by Player: leaving and coming back is no way round it.
]]

local TextService = game:GetService("TextService")

local PlayerText = {}

-- Between two texts of one account, in seconds.
local EVERY = 60
-- After each of the first tries the filter did not answer, in seconds.
local WAITS = { 1, 2 }
-- What Roblox puts in the place of a text it wants to be asked about later.
local CLOCK = "⏱"

local askedAt: { [number]: number } = {}

--[[
	What Roblox lets other people read of `text`, by the account of whoever wrote it. Nil when it could not
	be asked, when Roblox wants to be asked later (CLOCK), or when they have left while it was, which makes
	the call throw.

	Yields. For words other people see outside of a chat, so it is the strictest reading, the one anybody at all may
	see. `waits` in the place of WAITS, for whoever has less time than a gun's name has.
]]
function PlayerText.filtered(player: Player, text: string, waits: { number }?): string?
	local pauses = waits or WAITS
	for try = 1, #pauses + 1 do
		if not player.Parent then
			return nil
		end
		local ok, shown = pcall(function()
			return TextService:FilterStringAsync(text, player.UserId):GetNonChatStringForBroadcastAsync()
		end)
		if ok and typeof(shown) == "string" then
			return if string.find(shown, CLOCK, 1, true) then nil else shown
		end
		if pauses[try] then
			task.wait(pauses[try])
		end
	end
	return nil
end

-- How many seconds until this account may have a text looked at again. 0 or less is now.
function PlayerText.wait(player: Player): number
	return (askedAt[player.UserId] or -math.huge) + EVERY - os.clock()
end

--[[ Takes the turn, and gives back what undoes that: a text the filter had no answer for has been read by nobody,
     and that was not the player's fault. ]]
function PlayerText.take(player: Player): () -> ()
	local id = player.UserId
	local before, now = askedAt[id], os.clock()
	askedAt[id] = now
	return function()
		if askedAt[id] == now then
			askedAt[id] = before
		end
	end
end

return table.freeze(PlayerText)
