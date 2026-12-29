--!strict
--[[
	BetaConfig — the day Beta goes out, and what is said before it.

	Until then everybody who plays gets the badge ALPHA SURVIVOR and the name card ALPHA, and the menu says that this
	ends. From then on nobody gets them any more, and whoever has them keeps them.

	── WHAT GOES BY `Out` ──────────────────────────────────────────────────────
	  * GameConfig.Version is `Version`.
	  * BadgeService gives ALPHA SURVIVOR to nobody who comes in, and LookConfig's card ALPHA goes by that badge.
	  * ProfileService writes down of everybody it loads what it found, once and for ever, and gives the badge to whoever
	    had played before there was one. See THE DAY BETA GOES OUT in its header. A mark that is written stays, so
	    this is never published to try it out. In Studio it can be tried: there nobody is marked.
	  * INVENTORY shows badge and card to those who have them. For everybody else there are none.
	  * The strip in the menu (UI/LastCall) is never made.

	── TWO THINGS, AND THEY ARE APART ON PURPOSE ───────────────────────────────
	`Out` is the switch, and a published version: the one that goes out on that day says true here and changes nothing
	else. `At` is only the hour the menu counts down to. If the day has to move, the badge does not end early because a
	clock ran out, and if somebody publishes late, nobody has lost it in between.

	── NO DAY, NO COUNT ────────────────────────────────────────────────────────
	With `At` = nil the menu says that Beta is coming and names no day. A count that is wrong once is believed by
	nobody the second time, so the day is written in here when it is certain and not before.
]]

local BetaConfig = {}

-- THE DAY BETA GOES OUT THIS IS SET TO TRUE. docs/BETA_DAY.md has the whole order of that day.
BetaConfig.Out = false
-- What stands in the corner of the main menu from then on (GameConfig.Version).
BetaConfig.Version = "BETA"

--[[ The hour it goes out, in universal time, or nil while no day is certain. Ten in the morning US Central time is 16
     in winter: os.time({ year = 2027, month = 1, day = 30, hour = 16 }). ]]
BetaConfig.At = nil :: number?

-- The line in the menu. False and it is never there.
BetaConfig.LastCall = true
-- So many days before `At` the line begins to count them. Further away it says what it says without a day.
BetaConfig.CountFrom = 14

--[[ How many days are left, counting the one that has begun: 1 on the last day. Nil without a day, once it is out,
     once the hour is over, and while it is further away than CountFrom. `now` is seconds of universal time. ]]
function BetaConfig.daysLeft(now: number): number?
	local at = BetaConfig.At
	if BetaConfig.Out or at == nil or now >= at then
		return nil
	end
	local days = math.ceil((at - now) / 86400)
	return if days <= BetaConfig.CountFrom then days else nil
end

return BetaConfig
