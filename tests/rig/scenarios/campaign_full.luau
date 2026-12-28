--[[
	campaign_full — a whole Campaign round played by bots: the film, every light tower with its puzzle, the last wave, the
	helicopter, the results and the menu. The server keeps the team going (checks.help), so that the escape is seen every
	time; that a round can be lost is `solo`'s.
]]

return {
	seconds = 1500,
	run = function(S)
		local bots, checks = S.use("bots"), S.use("checks")
		local books, watch, stop
		local seen = {}
		local out = bots.playRound({
			mode = "Campaign",
			map = S.opt("map", "Zombieville"),
			players = S.opt("players", 3),
			difficulty = S.opt("difficulty", nil),
			skill = S.opt("skill", 0.6),
			limit = 1000, -- the usual one takes six minutes: a round without an end is not worth more of the machine
			started = function(team)
				books = checks.books(team.clients)
				watch = checks.watch(team.clients)
				stop = checks.help(team.clients)
			end,
			every = function()
				local state = S.attr("FL_CampaignState")
				if state and not seen[state] then
					seen[state] = true
					S.log("the round is in %s", state)
				end
			end,
		})
		stop()
		watch.stop()
		S.log("%s: %d of %d towers, %.1f min", out.outcome, out.towers, out.towersTotal, out.minutes)
		S.expect(out.won, "the round ended as %s with %d towers lit", out.outcome, out.towers)
		S.expect(out.towers == out.towersTotal, "%d of %d towers were lit", out.towers, out.towersTotal)
		S.expect(out.powered, "the mast never had its power")
		local verdict = out.payload and out.payload.campaign
		S.expect(type(verdict) == "table", "the results say nothing about the Campaign")
		books.check(true)
		bots.stop(out.team)
		checks.menu(out.clients)
		for _, c in out.clients do
			S.expect(
				c.count.ReturnToMenu == 1,
				"%s was sent to the menu %d times",
				c.name,
				c.count.ReturnToMenu or 0
			)
		end
	end,
}
