--[[
	everyman_full — a whole round of EVERY MAN FOR THEMSELVES played by bots: they hold their corners, the light closes
	in, they meet, one is left, every one has a place, and all go back to the menu.
]]

return {
	seconds = 3600,
	run = function(S)
		local bots, checks = S.use("bots"), S.use("checks")
		local books, watch
		local places = {}
		local out = bots.playRound({
			mode = "EveryMan",
			map = S.opt("map", "Zombieville"),
			players = S.opt("players", 4),
			skill = S.opt("skill", 0.5),
			limit = 2400,
			started = function(team)
				books = checks.books(team.clients)
				watch = checks.watch(team.clients)
			end,
			every = function(clients)
				for _, c in clients do
					places[c.name] = c.get("Player", "Place") or places[c.name]
				end
			end,
		})
		watch.stop()
		S.log("%s after %.1f min", out.outcome, out.minutes)
		S.expect(out.won, "the round ended as %s", out.outcome)
		local verdict = out.payload and out.payload.everyman
		S.expect(type(verdict) == "table", "the results name no winner")
		if verdict then
			S.log("the winner is %s", tostring(verdict.winnerName))
			local known = false
			for _, c in out.clients do
				known = known or c.name == verdict.winnerName
			end
			S.expect(known, "the winner is %s, who does not play", tostring(verdict.winnerName))
		end
		local taken = {}
		for _, c in out.clients do
			local place = c.get("Player", "Place") or places[c.name]
			S.expect(
				place and place >= 1 and place <= #out.clients,
				"%s has the place %s",
				c.name,
				tostring(place)
			)
			S.expect(place == nil or not taken[place], "two have the place %s", tostring(place))
			if place then
				taken[place] = true
			end
		end
		books.check(true, true)
		bots.stop(out.team)
		checks.menu(out.clients, true)
	end,
}
