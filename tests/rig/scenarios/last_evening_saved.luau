--[[
	last_evening_saved — a friend who is got up while the results are up. In the round that is worth money and XP, and both
	stand on its card. Once the card is out it is worth neither, and the stamp says neither: as with a kill
	(fix_near_paid). outcome=win or wipe.
]]

return {
	seconds = 600,
	config = { studio = true },
	run = function(S)
		local checks = S.use("checks")
		local GA = S.lib("Net/Attributes").Game
		local clients = S.round({ map = "Zombieville", players = 3 })
		local ana = clients[1]
		local card, stamp
		ana.on("RoundPayout", function(payload)
			card = payload
		end)
		ana.on("Rescued", function(payload)
			stamp = payload
		end)
		S.ready(clients)
		S.till(function()
			return S.attr(GA.WavePhase) == "Active"
		end, 120, "the first wave")
		checks.switch("Calm:on")
		local survivors, profiles = S.service("SurvivorService"), S.service("ProfileService")
		local function down(c)
			survivors:incapacitate(c.player, { kind = "Test" })
			S.wait(0.3)
			ana.place(c.root().Position + vector.create(3, 0, 0))
			S.wait(0.5)
			ana.fire("BeginInteract", c.body())
		end
		local function up(c)
			S.till(function()
				return survivors:getState(c.player) ~= "Incapacitated"
			end, 8, c.name .. " is up")
			S.wait(0.3)
		end
		local before = profiles:getDollars(ana.player)
		down(clients[2])
		up(clients[2])
		local paid = profiles:getDollars(ana.player) - before
		S.expect(
			paid > 0 and stamp and stamp.dollars == paid and stamp.xp > 0,
			"in the round it paid $%d",
			paid
		)
		-- And one that is begun in the round and done when it is over.
		stamp = nil
		down(clients[3])
		S.wait(2)
		S.expect(checks.switch("EndRound:" .. S.opt("outcome", "win")))
		S.till(function()
			return card ~= nil
		end, 10, "the card")
		S.wait(0.3)
		local balance = profiles:getDollars(ana.player)
		S.expect(card.balance == balance, "the card says $%d and there are $%d", card.balance, balance)
		up(clients[3])
		local late = profiles:getDollars(ana.player) - balance
		S.log(
			"in the round $%d, while the card is up $%d; the stamp says $%s and %s XP",
			paid,
			late,
			tostring(stamp and stamp.dollars),
			tostring(stamp and stamp.xp)
		)
		S.expect(
			late == 0,
			"a friend who gets up while the results are up pays $%d, and that is on no card",
			late
		)
		S.expect(
			stamp and stamp.dollars == 0 and stamp.xp == 0,
			"and the stamp says that it was worth something"
		)
	end,
}
