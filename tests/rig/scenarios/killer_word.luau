--[[
	killer_word: what the server says of a death, and when: the kill feed names what it was, by a kind this game has,
	in the same second as the state; and the record a poster compares with is still the old one when the round is over.
]]

return {
	seconds = 1500,
	run = function(S)
		local clients = S.round({ map = "Zombieville", mode = "Classic", players = 2 })
		local Infected = S.lib("Config/InfectedConfig")
		local Death = S.lib("Config/UITheme").Death
		local deaths, named = 0, 0
		local ended = {}
		local looks: { () -> () } = {}
		for _, client in clients do
			local fed, killer = -math.huge, nil
			client.on("KillFeed", function(payload)
				if payload.victim == client.player.Name then
					fed, killer = S.now(), payload.killer
					S.expect(type(killer) == "string", "the killer is a word: %s", tostring(killer))
					S.expect(
						killer == "" or Infected.Definitions[killer] ~= nil,
						"and a kind there is, or nobody: %s",
						tostring(killer)
					)
					named += if killer ~= "" then 1 else 0
				end
			end)
			client.on("RoundEnded", function(payload)
				local synced = client.last.ProgressionSynced
				ended[client] = {
					wave = payload.waveReached,
					best = synced and synced[1].lifetime and synced[1].lifetime.bestWave,
				}
			end)
			local was, died = client.state(), nil
			table.insert(looks, function()
				local now = client.state()
				if now == "Dead" and was ~= "Dead" then
					deaths += 1
					died = S.now()
				end
				was = now
				-- The word may come a moment after the state.
				if died and S.now() - died > 0.2 then
					S.expect(
						math.abs(died - fed) < Death.Within,
						"the word comes with the death (%.2f s apart)",
						died - fed
					)
					S.log("%s: got by '%s'", client.player.Name, tostring(killer))
					died = nil
				end
			end)
		end
		S.ready(clients)
		--[[ Nobody lifts a hand. The round is over when nobody stands, and two who go down in the same second end it with
		     nobody dead: so the second is kept on their feet until the first has been got. And somebody who bleeds out was
		     got by nobody: so the last blow on the first is a zombie's. ]]
		local survivors, first, second = S.service("SurvivorService"), clients[1], clients[2]
		S.till(function()
			for _, look in looks do
				look()
			end
			if deaths == 0 then
				if second.state() == "Incapacitated" then
					survivors:revive(second.player)
				end
				survivors:heal(second.player, 100, false)
				local zombie = S.service("InfectedService"):getAlive()[1]
				if zombie and first.state() == "Incapacitated" then
					local ctx = S.lib("Types")
						.newDamageContext({ damageType = "Melee", attackerModel = zombie })
					survivors:damage(first.player, 1000, ctx)
				end
			end
			return ended[clients[1]] and ended[clients[2]]
		end, 1200, "the round is over")
		S.wait(5)
		S.expect(deaths >= 1, "somebody was got (%d)", deaths)
		S.expect(named > 0, "and at least one by something with a name (%d)", named)
		for _, client in clients do
			local before = ended[client]
			local after = client.last.ProgressionSynced[1].lifetime.bestWave
			S.expect(
				before.best == 0,
				"at the end of the round the record is the old one (%s)",
				tostring(before.best)
			)
			S.expect(after == before.wave, "and then the new one (%s of %d)", tostring(after), before.wave)
		end
	end,
}
