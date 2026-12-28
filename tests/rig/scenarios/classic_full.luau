--[[
	classic_full — a whole Classic round played by bots: fifteen waves with the bosses in them, the win, the vote on the
	next map that comes after a win, and then the menu. The server keeps the team going (checks.help), so that every wave
	is reached whatever the balance is; how hard the game is, bench.py says. It is also the measure of the engine's speed.
]]

return {
	seconds = 1500,
	run = function(S)
		local bots, checks = S.use("bots"), S.use("checks")
		local books, watch, stop
		local out = bots.playRound({
			map = S.opt("map", "Zombieville"),
			players = S.opt("players", 3),
			difficulty = S.opt("difficulty", nil),
			skill = S.opt("skill", 0.6),
			limit = 1300,
			started = function(team)
				books = checks.books(team.clients)
				watch = checks.watch(team.clients)
				stop = checks.help(team.clients)
			end,
		})
		stop()
		watch.stop()
		S.log("%s in wave %d after %.1f min, up to %d infected", out.outcome, out.wave, out.minutes, out.most)
		S.expect(out.won, "the round ended as %s in wave %d", out.outcome, out.wave)
		S.expect(watch.waves == 15, "the round got to wave %d", watch.waves)
		S.expect(out.minutes > 14.5 and out.minutes < 16, "the round took %.1f minutes", out.minutes)
		local kills = 0
		for _, row in out.players do
			kills += row.kills
		end
		S.log("%d kills", kills)
		S.expect(kills > 150, "only %d kills", kills)
		books.check(true)
		local first = out.clients[1]
		S.till(function()
			return (first.at.MapVoteStarted or 0) > S.now() - 5
		end, 40, "a won round ends with the vote on the next map")
		bots.stop(out.team)
		checks.menu(out.clients, true)
	end,
}
