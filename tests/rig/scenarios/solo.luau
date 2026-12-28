--[[
	solo — somebody who plays alone: a Classic round and a Campaign round, from the menu to whatever end they come to,
	and back. Nobody helps, so most of them are lost, which is the other way a round can end.
]]

return {
	seconds = 4000,
	run = function(S)
		local bots, checks = S.use("bots"), S.use("checks")
		local clients
		for _, mode in { "Classic", "Campaign" } do
			if S.opt("mode", mode) ~= mode then
				continue
			end
			local books, watch
			local out = bots.playRound({
				mode = mode,
				map = S.opt("map", if mode == "Classic" then "Clinton" else "Zombieville"),
				players = 1,
				clients = clients,
				difficulty = S.opt("difficulty", nil),
				skill = S.opt("skill", 0.5),
				limit = 1800,
				started = function(team)
					books = checks.books(team.clients)
					watch = checks.watch(team.clients)
				end,
			})
			watch.stop()
			clients = out.clients
			local row = out.players[1]
			S.log(
				"%s: %s in wave %d, %.1f min, %d kills",
				mode,
				out.outcome,
				out.wave,
				out.minutes,
				row.kills
			)
			S.expect(out.payload ~= nil, "the %s round never ended", mode)
			S.expect(row.kills > 0, "nothing was killed in the %s round", mode)
			books.check(out.won)
			bots.stop(out.team)
			checks.menu(clients, out.won and mode == "Classic")
		end
	end,
}
