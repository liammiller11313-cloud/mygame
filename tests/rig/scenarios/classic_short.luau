--[[
	classic_short — a Classic round through its first three waves, with bots that shoot through the real remotes:
	kills are counted, Dollars and XP are paid, and the wave counter goes on.
]]

return {
	seconds = 900,
	run = function(S)
		local players = S.opt("players", 4)
		local waves = S.opt("waves", 3)
		local clients = S.round({
			map = S.opt("map", "Zombieville"),
			players = players,
			difficulty = S.opt("difficulty", nil),
		})
		local before = {}
		for _, c in clients do
			before[c] = c.get("Player", "Dollars") or 0
			c.fight({ home = c.root().Position, sway = 1.2 })
		end
		S.ready(clients)
		S.till(function()
			return S.attr("FL_WaveIndex") >= 1
		end, 60, "the first wave")
		local seen, most = 0, 0
		local GA = S.lib("Net/Attributes").Game
		local over = S.till(function()
			local wave = S.attr(GA.WaveIndex)
			most = math.max(most, S.attr(GA.InfectedAlive) or 0)
			if wave > seen then
				S.log("wave %d, %d infected at once so far", wave, most)
				S.expect(wave == seen + 1, "the counter went from %d to %d", seen, wave)
				seen = wave
			end
			return wave > waves or S.attr(GA.RoundState) ~= "InProgress" and wave == 0
		end, 700, string.format("wave %d is over", waves))
		S.expect(over and seen >= waves, "the round ended in wave %d", seen)
		S.expect(most > 3, "never more than %d infected at once", most)
		local kills = 0
		for _, c in clients do
			local own = c.get("Player", "RoundKills") or 0
			kills += own
			S.log(
				"%s: %d kills, %d shots, $%d, %s",
				c.name,
				own,
				c.shots,
				(c.get("Player", "Dollars") or 0) - before[c],
				c.state()
			)
		end
		S.expect(kills > 20, "only %d kills in %d waves", kills, waves)
		local paid = 0
		for _, c in clients do
			paid += (c.get("Player", "Dollars") or 0) - before[c]
		end
		S.expect(paid > 0, "nobody was paid a Dollar")
		local progression = S.service("ProgressionService")
		local level = clients[1].get("Player", "Level")
		S.expect(type(level) == "number" and progression ~= nil, "no level on %s", clients[1].name)
		S.expect(
			(clients[1].count.HitConfirmed or 0) > 5,
			"hits were confirmed %d times",
			clients[1].count.HitConfirmed or 0
		)
	end,
}
