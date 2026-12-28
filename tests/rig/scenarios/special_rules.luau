--[[
	special_rules — the LAMPLIGHTER and the FOURTH OF JULY against somebody whose client has been changed: neither is had
	without its pass, by any remote; no more flames than the bottle holds and no faster than it says; nothing from far
	away; nobody else's; and what is asked of a gun that is no blade, no part and no paint of theirs is refused.
	And where the two never are: on the floor, in the shop for Dollars, among what is drawn by lot.
]]

local lib: any
return {
	seconds = 1500,
	config = { studio = true },
	before = function(S)
		local folder = S.opt("tree") .. "/tests/rig/scenarios/"
		lib = loadchunk(readfile(folder .. "special_lib.luau"), "=special_lib")()(S)
		lib.on = true
	end,
	run = function(S)
		local folder = S.opt("tree") .. "/tests/rig/scenarios/"
		local checks = S.use("checks")
		local Weapons = S.lib("Config/WeaponConfig")
		local Economy, Smith = S.lib("Config/EconomyConfig"), S.lib("Config/GunsmithConfig")
		local Passes = S.lib("Config/PassConfig")
		local profiles = S.service("ProfileService")

		-- ── in the menu ─────────────────────────────────────────────────────

		local eve = S.join("Eve")
		S.till(function()
			return eve.loaded and profiles:isReady(eve.player)
		end, 30, "a profile")
		profiles:addDollars(eve.player, 90000)
		S.wait(0.5)
		local rich = profiles:getDollars(eve.player)
		local function kit(): string
			local now = profiles:activeLoadout(eve.player)
			return now.Primary .. " " .. now.Secondary
		end
		local plain = kit()
		for _, id in lib.IDS do
			eve.fire("PurchaseItem", id)
			S.wait(0.4)
			eve.fire("SetPurchaseGoal", id)
			S.wait(0.4)
			eve.fire("SetLoadout", { index = 1, slots = { Primary = id, Secondary = id, Melee = id } })
			S.wait(0.4)
			eve.fire("SmithFit", { weaponId = id, build = { parts = {}, paint = "Rust" } })
			eve.fire("SmithName", { weaponId = id, text = "MINE" })
			S.wait(0.6)
			S.expect(not profiles:holds(eve.player, id), "%s is had without its pass", id)
			S.expect(kit() == plain, "%s asked for, and there is %s", id, kit())
			S.expect(Economy.get(id) == nil, "%s has a price in Dollars", id)
			S.expect(not Smith.takes(id), "%s is at the gunsmith's", id)
			S.expect(Weapons.get(id).passOnly == true, "%s is not for a pass alone", id)
			local pass = Passes.forWeapon(id)
			S.expect(pass ~= nil and pass.robux == nil, "%s has a price of ours", id)
		end
		S.expect(profiles:getDollars(eve.player) == rich, "something was paid for")
		S.leave(eve)
		S.wait(1)

		-- ── in a round ──────────────────────────────────────────────────────

		local clients = S.round({ map = S.opt("map", "Zombieville"), players = 2 })
		local ana, ben = clients[1], clients[2]
		S.ready(clients)
		S.till(function()
			return S.attr("FL_WavePhase") == "Active"
		end, 300, "the first wave")
		S.expect(checks.switch("God:on"))
		S.expect(checks.switch("Calm:on"))
		local G = loadchunk(readfile(folder .. "special_ground.luau"), "=special_ground")()(S)(ana)
		local V = G.V
		G.clear()
		G.stand(ana, V(0, 0, 0))
		G.stand(ben, V(0, 0, 60))
		G.part("Wall", V(1, 60, 80), V(60.5, 30, 0))
		local flames = S.service("FlameService")
		local up = V(0, 1, 0)

		-- Without it in the hand, and with it in the other one.
		for _, id in lib.IDS do
			G.send(ana, id, V(1, 0, 0))
			S.wait(0.5)
		end
		S.expect(#G.flames() == 0, "a flame out of nothing")
		G.hand(ana, "Lamplighter")
		G.hand(ben, "FourthOfJuly")
		G.send(ben, "Lamplighter", V(1, 0, 0))
		ana.switch("Secondary")
		S.wait(1)
		G.send(ana, "Lamplighter", V(1, 0, 0))
		S.wait(0.5)
		S.expect(#G.flames() == 0, "a flame out of a gun that is not in the hand")

		-- Faster than it is, for ten seconds, and loaded in between whenever it is asked for.
		local spent = 0
		S.service("BallisticsService").fired:connect(function(who)
			if who == ana.player then
				spent += 1
			end
		end)
		for _, id in lib.IDS do
			G.hand(ana, id)
			local gun = Weapons.get(id)
			spent = 0
			local at = S.now()
			while S.now() - at < 10 do
				G.send(ana, id, up)
				ana.fire("ReloadWeapon", id)
				S.wait(0.05)
			end
			local pace = Weapons.getFireDelay(gun)
			local round = (gun.magSize - 1) * pace + math.max(gun.reloadTime - 0.25, pace) - 0.3
			local whole = math.floor(10 / round)
			local most = whole * gun.magSize + math.min((10 - whole * round + 0.3) / pace + 1, gun.magSize)
			S.log("%s: %d in 10 s, %.1f at the most", id, spent, most)
			S.expect(spent <= most and spent > most * 0.5, "%s: %d in 10 s, %.1f are right", id, spent, most)
			S.expect(flames:getCount(ana.player) <= 14, "%d flames", flames:getCount(ana.player))
			S.wait(2)
		end
		-- An empty bottle tosses nothing.
		G.hand(ana, "Lamplighter", 2, 0)
		spent = 0
		for _ = 1, 40 do
			G.send(ana, "Lamplighter", up)
			ana.fire("ReloadWeapon", "Lamplighter")
			S.wait(0.1)
		end
		S.expect(spent == 2, "two in the bottle are %d", spent)

		-- From somewhere else, and with no way or no place at all.
		G.hand(ana, "Lamplighter")
		G.out()
		spent = 0
		local bad = 0 / 0
		for _, one in
			{
				{ V(1, 0, 0), ana.eye() + V(50, 0, 0) },
				{ V(1, 0, 0), ana.eye() + V(0, 400, 0) },
				{ V(0, 0, 0), nil },
				{ V(bad, bad, bad), nil },
				{ V(1, 0, 0), V(bad, 0, 0) },
				{ V(1e9, 0, 0), nil },
			} :: { any }
		do
			local ok = pcall(G.send, ana, "Lamplighter", one[1], one[2])
			S.wait(0.45)
			local far = 0
			for _, flame in G.flames() do
				far = math.max(far, (flame.Position - ana.root().Position).Magnitude)
			end
			if ok then
				S.expect(far < 62, "a flame %.0f studs away", far)
			end
			G.out()
		end
		-- What nobody can fake: the server's own marks on a flame, and the word of a burst.
		for _, name in { "FireworkBurst" } do
			S.expect(table.find(S.G.listeners(), name) == nil, "%s is listened to", name)
		end

		-- ── where they never are ────────────────────────────────────────────

		local placer = S.service("ItemPlacer")
		local seen = {}
		for _ = 1, 1500 do
			for _, slot in { "Primary", "Secondary" } do
				local id = placer:_rollItem(slot)
				if id then
					seen[id] = true
				end
			end
		end
		for _, id in lib.IDS do
			S.expect(not seen[id], "%s lies about", id)
			S.expect(Weapons.get(id).placeable == false, "%s may be laid out", id)
		end
		-- And dropped or handed on, it stays what it is.
		G.hand(ana, "Lamplighter", 5, 20)
		local inventory = S.service("InventoryService")
		local lies = inventory:dropWeapon(ana.player, "Primary")
		S.log("it can be dropped: %s", tostring(lies ~= nil))
		if lies then
			S.wait(0.3)
			ben.place(lies:GetPivot().Position + V(2, 0, 0))
			S.wait(0.4)
			inventory:pickup(ben.player, lies)
			S.expect(not profiles:holds(ben.player, "Lamplighter"), "a gun picked up is owned")
		end
		checks.switch("EndRound")
		S.wait(2)
	end,
}
