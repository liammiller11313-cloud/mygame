--[[
	classic_full — a whole Classic round: fifteen waves, the bosses in them, and the end. The team is kept on its
	feet by the server's own heal and revive, so that every wave is reached whatever the balance is; how hard the game
	is, this one does not say. It is also the measure of the engine's speed.
]]

return {
	seconds = 1500,
	run = function(S)
		local clients = S.round({
			map = S.opt("map", "Zombieville"),
			players = S.opt("players", 4),
			difficulty = S.opt("difficulty", nil),
		})
		for _, c in clients do
			c.fight({ home = c.root().Position, sway = 0.7, aim = "Head" })
		end
		S.ready(clients)
		local survivors = S.service("SurvivorService")
		local GA = S.lib("Net/Attributes").Game
		local wave, most, sum, counted = 0, 0, 0, 0
		local ended
		clients[1].on("RoundEnded", function(payload)
			ended = payload
		end)
		while not ended and S.now() < 1450 do
			S.wait(0.5)
			local alive = S.attr(GA.InfectedAlive) or 0
			most, sum, counted = math.max(most, alive), sum + alive, counted + 1
			if (S.attr(GA.WaveIndex) or 0) > wave then
				wave = S.attr(GA.WaveIndex)
				S.log("wave %d; up to %d infected, %.0f on average", wave, most, sum / counted)
			end
			for _, c in clients do
				local state = c.state()
				if state == "Incapacitated" or state == "LedgeHanging" then
					survivors:revive(c.player, nil)
				elseif state == "Healthy" or state == "Hurt" then
					survivors:heal(c.player, 25, false, nil)
				elseif state == "Dead" then
					survivors:spawnSurvivor(c.player)
				end
			end
		end
		S.expect(ended ~= nil, "nobody was told that the round is over")
		S.expect(wave >= 15, "the round got to wave %d", wave)
		if ended then
			S.log(
				"the end: %s after %s s, wave %s",
				tostring(ended.outcome),
				tostring(ended.elapsed),
				tostring(ended.waveReached)
			)
		end
		local kills = 0
		for _, c in clients do
			kills += c.get("Player", "RoundKills") or 0
		end
		S.log("%d kills", kills)
		S.expect(kills > 150, "only %d kills", kills)
		S.till(function()
			return S.attr(GA.RoundState) == "Lobby" or S.attr(GA.WaveIndex) == 0
		end, 90, "the server goes on after the round")
	end,
}
