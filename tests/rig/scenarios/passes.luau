--[[
	passes — the game passes: somebody who owns one before they come has its guns; somebody who has none cannot take
	them, whatever their client asks for; somebody who buys one in the middle of a round has it at once, and again after
	coming back; somebody who closes Roblox's window has nothing; and an answer that Roblox does not give is asked for
	again and is not a no.
]]

return {
	seconds = 900,
	run = function(S)
		local checks = S.use("checks")
		local E = S.E
		local passes, profiles
		local function services()
			passes, profiles = S.service("PassService"), S.service("ProfileService")
		end
		services()
		local pass
		for _, one in S.lib("Config/PassConfig").Passes do
			if #one.grantsWeapons > 0 then
				pass = pass or one
			end
		end
		S.expect(pass ~= nil, "no pass has a gun in it")
		local Weapons = S.lib("Config/WeaponConfig")
		local gun, slot
		for _, id in pass.grantsWeapons do
			local definition = Weapons.get(id)
			S.expect(definition ~= nil, "%s of the pass is no weapon", id)
			if definition and definition.slot == "Primary" then
				gun, slot = gun or id, "Primary"
			end
		end
		S.log("%s, with %s", pass.displayName, tostring(gun))

		-- Ana had it before she came. Ben has nothing. Cat will buy, Dan will not.
		local first = S.join("Ana", { userId = 90001 })
		S.leave(first)
		E.give(90001, pass.gamePassId)
		local clients = { S.join("Ana", { userId = 90001 }), S.join("Ben"), S.join("Cat"), S.join("Dan") }
		local ana, ben, cat, dan = clients[1], clients[2], clients[3], clients[4]
		local function takes(c)
			c.fire("SetLoadout", {
				index = 1,
				slots = { [slot] = gun, Secondary = "M1911A1", Melee = "Knife" },
			})
			c.fire("SetActiveLoadout", 1)
		end
		for _, c in clients do
			S.till(function()
				return profiles:isReady(c.player) and passes:isKnown(c.player, pass.id)
			end, 30, c.name .. "'s passes are known")
		end
		S.expect(passes:owns(ana.player, pass.id), "Ana's pass is not known to be hers")
		S.expect(not passes:owns(ben.player, pass.id), "Ben has a pass he never bought")
		for _, c in clients do
			takes(c)
		end
		S.round({ clients = clients, map = "Zombieville" })
		S.wait(2)
		S.expect(
			ana.get("Loadout", "PrimaryId") == gun,
			"Ana holds %s",
			tostring(ana.get("Loadout", "PrimaryId"))
		)
		for _, c in { ben, cat, dan } do
			S.expect(c.get("Loadout", "PrimaryId") ~= gun, "%s holds a gun out of a pass without it", c.name)
		end
		S.expect(#E.prompts == 0, "somebody was asked to pay who did not ask to")
		S.ready(clients)

		-- In the middle of the round.
		local dollars = profiles:getDollars(cat.player)
		E.buys = true
		cat.fire("RequestPassPurchase", pass.id)
		S.wait(1)
		S.expect(
			#E.prompts == 1 and E.prompts[1].passId == pass.gamePassId,
			"Roblox's window did not open for Cat"
		)
		S.till(function()
			return passes:owns(cat.player, pass.id)
		end, 10, "Cat has what she has bought")
		S.till(function()
			local told = cat.last.PassesSynced and cat.last.PassesSynced[1]
			return told and told[pass.id] and told[pass.id].owns
		end, 5, "Cat's screen knows it")
		S.expect(profiles:getDollars(cat.player) >= dollars, "the pass took Dollars")
		E.buys = false
		dan.fire("RequestPassPurchase", pass.id)
		S.wait(4)
		S.expect(#E.prompts == 2, "Roblox's window did not open for Dan")
		S.expect(not passes:owns(dan.player, pass.id), "Dan closed the window and has the pass")
		ana.fire("RequestPassPurchase", pass.id)
		S.wait(1)
		S.expect(#E.prompts == 2, "Ana is asked to buy what she has")
		takes(cat)
		takes(dan)
		S.wait(2)
		for _, c in clients do
			c.fire("LeaveMatch")
		end
		S.wait(2)
		checks.menu(clients, "left")

		-- The next round: what was bought is in the hand.
		S.round({ clients = clients, map = "Zombieville" })
		S.wait(2)
		S.expect(
			cat.get("Loadout", "PrimaryId") == gun,
			"Cat holds %s",
			tostring(cat.get("Loadout", "PrimaryId"))
		)
		S.expect(dan.get("Loadout", "PrimaryId") ~= gun, "Dan holds a gun he has not bought")

		-- Another server, while Roblox does not answer at first.
		for _, c in clients do
			S.leave(c)
		end
		S.wait(5)
		S.restart()
		services()
		E.marketDown = true
		cat = S.join("Cat")
		S.wait(20)
		S.expect(not passes:owns(cat.player, pass.id), "a pass is taken for owned although nobody said so")
		E.marketDown = false
		S.till(function()
			return passes:owns(cat.player, pass.id)
		end, 120, "the pass is there once Roblox answers again")
		S.leave(cat)
	end,
}
