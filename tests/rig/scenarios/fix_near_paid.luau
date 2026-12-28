--[[
	fix_near_paid — the card at the end says what the round has paid. A kill in the round pays and stands on it; what
	falls while the results are up pays nothing, because the card is out. outcome=win or wipe.
]]

return {
	seconds = 600,
	config = { studio = true },
	run = function(S)
		local checks = S.use("checks")
		local GA = S.lib("Net/Attributes").Game
		local clients = S.round({ map = "Zombieville", players = 2 })
		local ana = clients[1]
		local card
		ana.on("RoundPayout", function(payload)
			card = payload
		end)
		S.ready(clients)
		S.expect(checks.switch("God:on"))
		S.till(function()
			return S.attr(GA.WavePhase) == "Active" and (S.attr(GA.InfectedAlive) or 0) >= 8
		end, 120, "some of them are there")
		local infected = S.service("InfectedService")
		local profiles = S.service("ProfileService")
		local Types = S.lib("Types")
		local function kill(count: number): number
			local before, done = profiles:getDollars(ana.player), 0
			for _, model in infected:getAlive() do
				if done < count and model:GetAttribute("FL_Kind") == "Common" then
					done += 1
					infected:damage(
						model,
						100000,
						Types.newDamageContext({
							attacker = ana.player,
							damageType = "Bullet",
							region = "Torso",
						})
					)
				end
			end
			S.wait(0.3)
			S.expect(done == count, "only %d of %d were there", done, count)
			return profiles:getDollars(ana.player) - before
		end
		local paid = kill(3)
		S.expect(paid > 0, "three kills in the round paid %d", paid)
		S.expect(checks.switch("EndRound:" .. S.opt("outcome", "win")))
		S.till(function()
			return card ~= nil
		end, 10, "the card")
		S.expect(card.balance == profiles:getDollars(ana.player), "the card says another balance")
		S.expect(card.kills >= paid, "the kills are not on the card: %s of %d", tostring(card.kills), paid)
		if #infected:getAlive() > 0 then
			local late = kill(1)
			S.log("in the round $%d, on the card $%d, one more while it is up $%d", paid, card.kills, late)
			S.expect(late == 0, "one that falls while the results are up pays $%d, and is on no card", late)
		else
			S.expect(false, "nothing is left alive to try it with")
		end
	end,
}
