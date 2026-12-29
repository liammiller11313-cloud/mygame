--[[
	special_pass — the passes of the LAMPLIGHTER and the FOURTH OF JULY, on the server: whoever has one has its weapon as
	soon as the weapon is in the game; whoever buys one in a round has it in their loadouts at once and in their hand on
	the next spawn; it counts for their records; the owner of the game has both; and with the file not in the place
	nobody is offered, sold, given or told anything, and whoever has the pass loses nothing by that.
]]

local lib: any
local LAMP, FIREWORK = "Lamplighter", "FourthOfJuly"
return {
	seconds = 2400,
	config = { studio = true },
	before = function(S)
		local folder = S.opt("tree") .. "/tests/rig/scenarios/"
		lib = loadchunk(readfile(folder .. "special_lib.luau"), "=special_lib")()(S)
		lib.on = true
	end,
	run = function(S)
		local checks = S.use("checks")
		local E = S.E
		local passes, profiles, Passes
		local function services()
			passes, profiles = S.service("PassService"), S.service("ProfileService")
			Passes = S.lib("Config/PassConfig")
		end
		services()
		local lamp, firework = Passes.forWeapon(LAMP), Passes.forWeapon(FIREWORK)
		S.expect(lamp ~= nil and lamp.gamePassId == 2133763900, "the lamplighter's pass")
		S.expect(firework ~= nil and firework.gamePassId == 2134233526, "the firework's pass")
		S.expect(#Passes.all() == #Passes.Passes, "%d of %d passes", #Passes.all(), #Passes.Passes)
		local function takes(c)
			c.fire("SetLoadout", {
				index = 1,
				slots = { Primary = LAMP, Secondary = FIREWORK, Melee = "Knife" },
			})
			c.fire("SetActiveLoadout", 1)
			S.wait(0.5)
		end
		local function held(c): string
			return tostring(c.get("Loadout", "PrimaryId")) .. " " .. tostring(c.get("Loadout", "SecondaryId"))
		end
		local function told(c): any
			return c.last.PassesSynced and c.last.PassesSynced[1] or {}
		end
		local function known(c)
			S.till(function()
				return profiles:isReady(c.player)
					and passes:isKnown(c.player, lamp.id)
					and passes:isKnown(c.player, firework.id)
			end, 40, c.name .. "'s passes are known")
		end

		-- Ana had one before she came, Ben has none, and the place is the owner's.
		local first = S.join("Ana", { userId = 90001 })
		S.leave(first)
		E.give(90001, lamp.gamePassId)
		local owner = S.lib("Config/GameConfig").Owners[1]
		local clients = {
			S.join("Ana", { userId = 90001 }),
			S.join("Ben", { userId = 90002 }),
			S.join("Owner", { userId = owner }),
		}
		local ana, ben, boss = clients[1], clients[2], clients[3]
		for _, c in clients do
			known(c)
			takes(c)
		end
		S.expect(
			profiles:holds(ana.player, LAMP) and not profiles:holds(ana.player, FIREWORK),
			"Ana has another set"
		)
		S.expect(not profiles:holds(ben.player, LAMP), "Ben has what he never bought")
		S.expect(
			profiles:holds(boss.player, LAMP) and profiles:holds(boss.player, FIREWORK),
			"the owner has not both"
		)
		S.expect(told(boss)[firework.id].owns == true, "the owner's screen does not know it")
		S.expect(#E.prompts == 0, "somebody was asked to pay")

		S.round({ clients = clients, map = "Zombieville" })
		S.wait(2)
		S.log("Ana %s, Ben %s, the owner %s", held(ana), held(ben), held(boss))
		S.expect(held(ana) == LAMP .. " M1911A1", "Ana holds %s", held(ana))
		S.expect(held(ben) == "UMP45 M1911A1", "Ben holds %s", held(ben))
		S.expect(held(boss) == LAMP .. " " .. FIREWORK, "the owner holds %s", held(boss))
		S.ready(clients)

		-- ── bought in the middle of the round ───────────────────────────────

		local dollars = profiles:getDollars(ben.player)
		E.buys = true
		ben.fire("RequestPassPurchase", firework.id)
		S.wait(1)
		S.expect(
			#E.prompts == 1 and E.prompts[1].passId == firework.gamePassId,
			"Roblox's window did not open"
		)
		S.till(function()
			local now = told(ben)[firework.id]
			return now and now.owns
		end, 10, "Ben's screen knows it")
		S.till(function()
			local now = ben.last.ProfileSynced and ben.last.ProfileSynced[1]
			return now and now.owned and now.owned[FIREWORK]
		end, 5, "and it is among his weapons")
		E.buys = false
		ben.fire("RequestPassPurchase", lamp.id)
		S.wait(4)
		S.expect(not passes:owns(ben.player, lamp.id), "Ben closed the window and has the pass")
		S.expect(profiles:getDollars(ben.player) >= dollars, "the pass took Dollars")
		takes(ben)
		local kit = profiles:activeLoadout(ben.player)
		S.expect(kit.Secondary == FIREWORK and kit.Primary ~= LAMP, "%s %s", kit.Primary, kit.Secondary)

		-- ── it counts ───────────────────────────────────────────────────────

		S.till(function()
			return S.attr("FL_WavePhase") == "Active"
		end, 300, "the first wave")
		S.expect(checks.switch("God:on"))
		local G = loadchunk(
			readfile(S.opt("tree") .. "/tests/rig/scenarios/special_ground.luau"),
			"=special_ground"
		)()(S)(boss)
		local V = G.V
		G.clear()
		G.stand(boss, V(0, 0, 0))
		local had = table.clone(profiles:get(boss.player).weaponKills)
		local lampHad, fireHad = had[LAMP] or 0, had[FIREWORK] or 0
		G.hand(boss, LAMP)
		local body = G.body("Common", V(14, 0, 0))
		G.shoot(boss, V(14, 3.6, 0))
		S.till(function()
			return not body.Parent or body:GetAttribute("FL_IsDead")
		end, 15, "one burns down")
		G.hand(boss, FIREWORK)
		-- (Another way than before: the one that has burned down may still be falling there, and a body stops a rocket.)
		body = G.body("Common", V(30, 0, 24))
		G.shoot(boss, V(30, 3, 24))
		S.till(function()
			return not body.Parent or body:GetAttribute("FL_IsDead")
		end, 5, "one is blown up")
		checks.switch("EndRound")
		S.till(function()
			return S.attr("FL_RoundState") == "Lobby"
		end, 120, "the menu")
		S.wait(3)
		had = table.clone(profiles:get(boss.player).weaponKills)
		S.log("kills: lamp %d, rocket %d", had[LAMP] or 0, had[FIREWORK] or 0)
		S.expect((had[LAMP] or 0) > lampHad, "a kill by the flame counts for nothing")
		S.expect((had[FIREWORK] or 0) > fireHad, "a kill by the rocket counts for nothing")

		-- ── the file is not there ───────────────────────────────────────────

		for _, c in clients do
			S.leave(c)
		end
		S.wait(5)
		lib.on = false
		S.restart()
		services()
		S.expect(
			Passes.forWeapon(LAMP) == nil and Passes.get(lamp.id) == nil,
			"a pass for a weapon that is not there"
		)
		for _, pass in Passes.all() do
			S.expect(pass.weapon == nil, "%s is listed", pass.displayName)
		end
		ana, ben = S.join("Ana", { userId = 90001 }), S.join("Ben", { userId = 90002 })
		S.till(function()
			return profiles:isReady(ana.player)
				and profiles:isReady(ben.player)
				and ana.last.PassesSynced ~= nil
		end, 40, "both are back")
		S.wait(2)
		local before = #E.prompts
		for _, id in { lamp.id, firework.id } do
			ben.fire("RequestPassPurchase", id)
			S.wait(2)
			S.expect(told(ana)[id] == nil, "Ana is told of %s", id)
		end
		S.expect(#E.prompts == before, "a pass is sold whose weapon is not there")
		S.expect(not profiles:holds(ana.player, LAMP), "a weapon that is not there is owned")
		S.expect(
			profiles:activeLoadout(ana.player).Primary == "UMP45",
			"%s",
			profiles:activeLoadout(ana.player).Primary
		)
		S.leave(ana)
		S.leave(ben)
		S.wait(5)

		-- ── and there again, while Roblox does not answer at first ──────────

		lib.on = true
		S.restart()
		services()
		E.marketDown = true
		ana = S.join("Ana", { userId = 90001 })
		ben = S.join("Ben", { userId = 90002 })
		S.wait(20)
		S.expect(not passes:owns(ana.player, lamp.id), "owned although nobody said so")
		S.expect(profiles:getLoadouts(ana.player)[1].Primary == LAMP, "what she had chosen is gone")
		-- What she changes meanwhile does not cost her the lamp.
		ana.fire(
			"SetLoadout",
			{ index = 1, slots = { Primary = LAMP, Secondary = "M1911A1", Melee = "Knife" } }
		)
		S.wait(1)
		E.marketDown = false
		S.till(function()
			return passes:owns(ana.player, lamp.id) and passes:owns(ben.player, firework.id)
		end, 150, "the passes are there once Roblox answers again")
		S.wait(1)
		S.expect(
			profiles:activeLoadout(ana.player).Primary == LAMP,
			"Ana's loadout has %s",
			profiles:activeLoadout(ana.player).Primary
		)
		S.expect(
			profiles:activeLoadout(ben.player).Secondary == FIREWORK,
			"Ben's has %s",
			profiles:activeLoadout(ben.player).Secondary
		)
	end,
}
