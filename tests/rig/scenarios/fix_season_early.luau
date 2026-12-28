--[[
	fix_season_early — a gift pressed before THE LONG NIGHT begins is answered with IT HAS NOT BEGUN YET, one after it
	with THE LONG NIGHT IS OVER, and one while it is on is given. What is moved is the day the season begins.
]]
return {
	seconds = 200,
	config = { season = 3 },
	run = function(S)
		local Season = S.lib("Config/SeasonConfig")
		local ana = S.round({ map = "Crossroads", mode = "Classic", players = 1 })[1]
		S.wait(2)
		local today, DAY = Season.StartsAt + 3 * 86400, 86400
		local function press(startsAt: number): any
			Season.StartsAt = startsAt
			ana.fire("TakeGift", 1)
			S.wait(0.6)
			return ana.last.GiftTaken and ana.last.GiftTaken[1] or {}
		end
		local early = press(today + DAY)
		S.expect(
			early.ok == false and early.reason == "IT HAS NOT BEGUN YET",
			"before: %s",
			tostring(early.reason)
		)
		local over = press(today - 200 * DAY)
		S.expect(
			over.ok == false and over.reason == "THE LONG NIGHT IS OVER",
			"after: %s",
			tostring(over.reason)
		)
		local on = press(today - 3 * DAY)
		S.expect(on.ok == true, "while it is on: %s", tostring(on.reason))
	end,
}
