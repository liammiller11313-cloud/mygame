--[[
	special_buy — the two passes for one weapon, bought at the worst moments, and somebody who has had their Robux back.
	Each pass opens its own window and gives its own weapon; bought while Roblox is still answering an older question,
	bought while dead, bought in the second before the line drops and in the one in which the server closes: it is
	there, here or on the next server. Refunded: the weapon is gone from the hand and out of reach of every remote, the
	rest of the profile is untouched, and buying it again brings back what was chosen and what was done with it.
]]

local lib: any
local LAMP, FIREWORK = "Lamplighter", "FourthOfJuly"
return {
	seconds = 2400,
	-- No Studio: a server that is closed there writes nothing.
	before = function(S)
		local folder = S.opt("tree") .. "/tests/rig/scenarios/"
		lib = loadchunk(readfile(folder .. "special_lib.luau"), "=special_lib")()(S)
		lib.on = true
	end,
	run = function(S)
		local E = S.E
		local passes, profiles, Passes
		local function services()
			passes, profiles = S.service("PassService"), S.service("ProfileService")
			Passes = S.lib("Config/PassConfig")
		end
		services()
		local lamp, firework = Passes.forWeapon(LAMP), Passes.forWeapon(FIREWORK)
		local function known(c)
			S.till(function()
				return profiles:isReady(c.player)
					and passes:isKnown(c.player, lamp.id)
					and passes:isKnown(c.player, firework.id)
			end, 60, c.name .. "'s passes are known")
		end
		local function takes(c, primary: string, secondary: string)
			c.fire(
				"SetLoadout",
				{ index = 1, slots = { Primary = primary, Secondary = secondary, Melee = "Knife" } }
			)
			c.fire("SetActiveLoadout", 1)
			S.wait(0.6)
		end
		local function kit(c): string
			local now = profiles:activeLoadout(c.player)
			return now.Primary .. " " .. now.Secondary
		end
		local function held(c): string
			return tostring(c.get("Loadout", "PrimaryId")) .. " " .. tostring(c.get("Loadout", "SecondaryId"))
		end

		-- ── each its own ────────────────────────────────────────────────────

		E.buys = false
		local eve = S.join("Eve", { userId = 90101 })
		known(eve)
		-- What a changed client may ask for: no window for anything that is no pass of ours.
		for _, odd in
			{
				lamp.gamePassId,
				tostring(lamp.gamePassId),
				"",
				LAMP,
				"lamplighterpass",
				{ lamp.id },
				true,
				0 / 0,
			} :: { any }
		do
			eve.fire("RequestPassPurchase", odd)
			S.wait(1.7)
		end
		S.expect(#E.prompts == 0, "%d windows for what is no pass", #E.prompts)
		for index, pass in { lamp, firework } do
			eve.fire("RequestPassPurchase", pass.id)
			S.wait(2.5)
			S.expect(
				#E.prompts == index and E.prompts[index].passId == pass.gamePassId,
				"%s opens the window of %s",
				pass.displayName,
				tostring(E.prompts[index] and E.prompts[index].passId)
			)
			S.expect(not passes:owns(eve.player, pass.id), "had without buying")
		end
		E.buys = true
		eve.fire("RequestPassPurchase", lamp.id)
		S.wait(2.6)
		S.expect(
			profiles:holds(eve.player, LAMP) and not profiles:holds(eve.player, FIREWORK),
			"the lamp's pass gives something else"
		)
		eve.fire("RequestPassPurchase", firework.id)
		S.wait(2.6)
		S.expect(profiles:holds(eve.player, FIREWORK), "the firework's pass does not give it")
		S.leave(eve)

		-- ── while an older question is on its way ───────────────────────────

		E.passDelay = 9
		local cat = S.join("Cat", { userId = 90102 })
		S.till(function()
			return profiles:isReady(cat.player)
		end, 30, "Cat's profile")
		-- Roblox has been asked and takes nine seconds. The answer will be no, as it was then.
		S.expect(not passes:isKnown(cat.player, lamp.id), "the answer is there already")
		cat.fire("RequestPassPurchase", lamp.id)
		S.wait(2.6)
		S.expect(passes:owns(cat.player, lamp.id), "it is not there at once")
		S.wait(40)
		S.expect(passes:owns(cat.player, lamp.id), "an old answer took a pass away that was paid for")
		S.expect(profiles:holds(cat.player, LAMP), "and its weapon")
		local told = cat.last.PassesSynced and cat.last.PassesSynced[1] or {}
		S.expect(told[lamp.id] and told[lamp.id].owns == true, "and the screen says so")
		E.passDelay = 0.15
		S.leave(cat)
		S.wait(2)

		-- ── dead, and the server that closes ────────────────────────────────

		local clients = S.round({
			clients = {
				S.join("Ana", { userId = 90103 }),
				S.join("Ben", { userId = 90104 }),
				S.join("Dan", { userId = 90105 }),
			},
			map = "Zombieville",
		})
		local ana, ben, dan = clients[1], clients[2], clients[3]
		S.ready(clients)
		S.till(function()
			return S.attr("FL_WavePhase") == "Active"
		end, 300, "the first wave")
		for _ = 1, 8 do
			if ana.state() == "Dead" then
				break
			end
			S.service("SurvivorService"):damage(ana.player, 5000, "Fall")
			S.wait(0.5)
			local body = ana.humanoid()
			if ana.state() ~= "Dead" and body then
				body.Health = 0
			end
			S.wait(0.5)
		end
		S.log("Ana is %s", tostring(ana.state()))
		S.expect(ana.state() == "Dead", "Ana is %s", tostring(ana.state()))
		ana.fire("RequestPassPurchase", firework.id)
		S.wait(2.6)
		S.expect(profiles:holds(ana.player, FIREWORK), "bought while dead, and not there")
		takes(ana, "UMP45", FIREWORK)
		S.expect(kit(ana) == "UMP45 " .. FIREWORK, "Ana's loadout is %s", kit(ana))
		S.service("SurvivorService"):spawnSurvivor(ana.player)
		S.wait(2)
		S.log("back on her feet Ana holds %s", held(ana))
		S.expect(held(ana) == "UMP45 " .. FIREWORK, "back on her feet Ana holds %s", held(ana))
		-- Ben has the window open as his line drops, and Dan as the server closes.
		ben.fire("RequestPassPurchase", lamp.id)
		S.wait(1)
		E.give(90104, lamp.gamePassId)
		S.leave(ben)
		dan.fire("RequestPassPurchase", lamp.id)
		S.wait(2.05)
		takes(dan, LAMP, "M1911A1")
		S.restart()
		services()

		-- ── on the next server ──────────────────────────────────────────────

		ana, ben, dan =
			S.join("Ana", { userId = 90103 }),
			S.join("Ben", { userId = 90104 }),
			S.join("Dan", { userId = 90105 })
		for _, c in { ana, ben, dan } do
			known(c)
		end
		S.expect(kit(ana) == "UMP45 " .. FIREWORK, "Ana comes back with %s", kit(ana))
		S.expect(profiles:holds(ben.player, LAMP), "what Ben paid for as his line dropped is gone")
		S.expect(kit(dan) == LAMP .. " M1911A1", "Dan comes back with %s", kit(dan))

		-- ── refunded ────────────────────────────────────────────────────────

		takes(ben, LAMP, "M1911A1")
		ben.fire(
			"SetLoadout",
			{ index = 2, slots = { Primary = LAMP, Secondary = "M1911A1", Melee = "Knife" } }
		)
		S.wait(0.5)
		profiles:recordWeapons(ben.player, { [LAMP] = 77, UMP45 = 9 })
		profiles:addDollars(ben.player, 1234)
		local dollars = profiles:getDollars(ben.player)
		S.leave(ben)
		S.wait(3)
		E.passes[90104][lamp.gamePassId] = nil
		for turn = 1, 2 do
			S.leave(ana)
			S.leave(dan)
			S.restart()
			services()
			ben = S.join("Ben", { userId = 90104 })
			known(ben)
			S.expect(not profiles:holds(ben.player, LAMP), "%d: refunded, and the lamp is still there", turn)
			S.expect(kit(ben) == "UMP45 M1911A1", "%d: refunded, and the loadout has %s", turn, kit(ben))
			S.expect(profiles:getDollars(ben.player) == dollars, "%d: the refund cost Dollars", turn)
			S.expect(#profiles:getLoadouts(ben.player) >= 2, "%d: a loadout is gone", turn)
			ben.fire(
				"SetLoadout",
				{ index = 3, slots = { Primary = LAMP, Secondary = "M1911A1", Melee = "Knife" } }
			)
			S.wait(0.5)
			ben.fire("SetActiveLoadout", 2)
			S.wait(0.5)
			S.expect(kit(ben) == "UMP45 M1911A1", "%d: by way of the second loadout: %s", turn, kit(ben))
			ben.fire("SetActiveLoadout", 3)
			S.wait(0.5)
			S.expect(kit(ben) == "UMP45 M1911A1", "%d: by way of a new one: %s", turn, kit(ben))
			ben.fire("SetActiveLoadout", 1)
			S.wait(0.5)
			S.round({ clients = { ben }, map = "Zombieville" })
			S.wait(2)
			S.expect(held(ben) == "UMP45 M1911A1", "%d: in the round Ben holds %s", turn, held(ben))
			S.expect(S.service("FlameService"):getCount() == 0, "and flames")
			ben.fire("LeaveMatch")
			S.wait(3)
			S.leave(ben)
			S.wait(3)
		end
		-- And bought once more: everything as it was left.
		ben = S.join("Ben", { userId = 90104 })
		known(ben)
		ben.fire("RequestPassPurchase", lamp.id)
		S.wait(3)
		S.expect(profiles:holds(ben.player, LAMP), "bought a second time, and not there")
		S.expect(kit(ben) == LAMP .. " M1911A1", "bought a second time, the loadout has %s", kit(ben))
		S.expect(
			profiles:get(ben.player).weaponKills[LAMP] == 77,
			"the kills are %s",
			tostring(profiles:get(ben.player).weaponKills[LAMP])
		)
		S.leave(ben)
	end,
}
