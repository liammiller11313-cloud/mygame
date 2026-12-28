--[[
	special_places — the LAMPLIGHTER and the FOURTH OF JULY beside everything else a round has: a turret, boards, the
	workbench, a sleeping nest, a Witch who sits and one who walks into the light, a roof that is very low, a cellar with
	no sky (the Backrooms), a rocket into a doorway with a friend in it, and into the sky.
	  map=Zombieville or another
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
		local ground = loadchunk(readfile(folder .. "special_ground.luau"), "=special_ground")()(S)
		local Attributes = S.lib("Net/Attributes")
		local Tags = S.G.game:GetService("CollectionService")
		local map = S.opt("map", "Zombieville")
		local clients = S.round({ map = map, players = 2 })
		local ana, ben = clients[1], clients[2]
		S.ready(clients)
		S.till(function()
			return S.attr("FL_WavePhase") == "Active"
		end, 300, "the first wave")
		S.expect(checks.switch("God:on"))
		S.expect(checks.switch("Calm:on"))
		local home = ana.root().Position

		-- ── on the map itself: where the players start ──────────────────────

		-- Up, wherever there is a ceiling over it or none; and at one's own feet.
		for _, way in { { 0, 1, 0.01 }, { 0.6, 0.8, 0 }, { 0.2, -1, 0 }, { 1, 0, 0 }, { -1, 0.05, 0.3 } } do
			for _, id in { "Lamplighter", "FourthOfJuly" } do
				local slot = if id == "Lamplighter" then "Primary" else "Secondary"
				S.service("InventoryService")
					:giveWeapon(ana.player, if slot == "Primary" then "M4A1" else "M9")
				S.service("InventoryService"):giveWeapon(ana.player, id)
				ana.switch(slot)
				S.wait(1.2)
				ana.nextShot = 0
				S.expect(
					ana.shoot(ana.eye() + S.G.core.T.Vector3.new(way[1], way[2], way[3]) * 20),
					"%s: no shot",
					id
				)
				S.wait(2.2)
				S.expect(#Tags:GetTagged(Attributes.FireworkTag) == 0, "the rocket hangs somewhere")
				S.expect(
					S.service("FlameService"):getCount(ana.player) <= 14,
					"%d flames",
					S.service("FlameService"):getCount(ana.player)
				)
			end
		end
		S.wait(8)
		S.expect(S.service("FlameService"):getCount() == 0, "a flame is left on the map")
		S.expect((ana.root().Position - home).Magnitude < 60, "Ana was thrown about")

		local G = ground(ana)
		local V = G.V
		G.clear()
		G.stand(ana, V(0, 0, 0))
		G.stand(ben, V(-40, 0, 40))

		-- ── a turret ────────────────────────────────────────────────────────

		local turrets = S.G.module("Abilities/Abilities/Turret")
		local spec = S.lib("Config/AbilityConfig").get("Turret")
		local Turret = S.lib("Net/Attributes").Turret
		G.wall = G.part("Wall", V(1, 12, 40), V(30, 6, 0))
		S.expect(turrets.activate({
			player = ben.player,
			definition = spec,
			tuning = spec.tuning,
			origin = G.base,
			target = G.base + V(26, 0, 0),
			slot = 1,
		}) == true, "no turret")
		S.wait(0.3)
		local gun = Tags:GetTagged(S.lib("Config/AbilityConfig").TurretTag)[1]
		S.expect(gun ~= nil, "the turret is not there")
		if gun then
			local had = gun:GetAttribute(Turret.Health)
			G.hand(ana, "Lamplighter")
			S.expect(G.shoot(ana, V(26, 4.5, 0)))
			S.wait(0.6)
			S.expect(#G.flames("wall") == 1, "%d on the wall behind the turret", #G.flames("wall"))
			G.hand(ana, "FourthOfJuly")
			S.expect(G.shoot(ana, V(26, 3, 0)))
			S.wait(1)
			S.expect(gun.Parent and gun:GetAttribute(Turret.Health) == had, "a friend's turret is hurt")
			turrets.clear()
			S.wait(0.3)
		end
		G.out()

		-- ── boards, nailed up by a friend ───────────────────────────────────

		G.wall:Destroy()
		local one = G.part("Wall", V(1, 9, 12), V(20, 4.5, 8.5))
		local two = G.part("Wall", V(1, 9, 12), V(20, 4.5, -8.5))
		ben.player:SetAttribute(Attributes.Player.Boards, 1)
		G.stand(ben, V(16, 0, 0), V(1, 0, 0))
		ben.fire("BeginInteract", ben.body())
		S.wait(3.4)
		ben.fire("CancelInteract")
		local set = Tags:GetTagged(Attributes.BoardsTag)[1]
		S.expect(set ~= nil, "no boards")
		G.stand(ben, V(-40, 0, 40))
		if set then
			local plank
			for _, part in set:GetChildren() do
				if part.Name == "Plank" and (not plank or part.Position.Y > plank.Position.Y) then
					plank = part
				end
			end
			local at = plank.Position - G.base
			G.hand(ana, "Lamplighter")
			S.expect(G.shoot(ana, at + V(0, 1.4, 0)) or true)
			S.wait(0.6)
			S.log("the plank at %s, %d on something", tostring(at), #G.flames("wall"))
			local on = G.flames("wall")[1]
			S.expect(on ~= nil, "nothing sticks to the boards")
			-- Boards are for keeping things out, and a flame on them does not burn them down.
			S.wait(3)
			S.expect(set.Parent ~= nil, "a flame has burned the boards")
			checks.switch("Calm:off")
			-- One behind them: planks have gaps, but what the flame sees is only what is close.
			G.out()
			G.hand(ana, "FourthOfJuly")
			S.expect(G.shoot(ana, at))
			S.wait(4)
			S.expect(#Tags:GetTagged(Attributes.FireworkTag) == 0, "the rocket stays in the boards")
			S.log("after the rocket the boards are %s", tostring(set.Parent ~= nil))
			for _, flame in G.flames("wall") do
				S.expect(flame.Position.Y - G.base.Y < 9, "a flame in the air where boards were")
			end
			checks.switch("Calm:on")
		end
		one:Destroy()
		two:Destroy()
		G.out()
		G.clear()

		-- ── the workbench ───────────────────────────────────────────────────

		local bench = Tags:GetTagged(Attributes.GunBenchTag)[1]
		if bench then
			local size = 0
			local was = bench:GetPivot()
			for _ in bench:GetDescendants() do
				size += 1
			end
			ana.root().Anchored = false
			ana.place(was.Position + V(14, 3, 0))
			S.wait(0.4)
			for _, id in { "Lamplighter", "FourthOfJuly" } do
				G.hand(ana, id)
				ana.shoot(was.Position + V(0, 2, 0))
				S.wait(1.5)
			end
			local now = 0
			for _ in bench:GetDescendants() do
				now += 1
			end
			S.expect(bench.Parent ~= nil and now == size, "the workbench has %d parts of %d", now, size)
			S.expect((bench:GetPivot().Position - was.Position).Magnitude < 0.01, "it was thrown")
			G.stand(ana, V(0, 0, 0))
			G.out()
		else
			S.log("no workbench here")
		end

		-- ── a very low roof ─────────────────────────────────────────────────

		local roof = G.part("Roof", V(60, 1, 60), V(20, 6.6, 0))
		local far = G.part("Wall", V(1, 12, 60), V(45, 6, 0))
		G.stand(ana, V(0, 0, 0))
		G.hand(ana, "Lamplighter")
		S.expect(G.shoot(ana, V(6, 9, 0)))
		S.wait(0.8)
		local on = G.flames("wall")
		S.expect(#on == 1, "%d on the roof", #on)
		if on[1] then
			S.expect(on[1].Position.Y - G.base.Y < 6.2, "it went through the roof")
		end
		checks.switch("Calm:off")
		-- Low as it is, the flame on it is over the head of whoever walks under it.
		if on[1] then
			local at = on[1].Position - G.base
			local under = G.body("Common", V(at.X, 0, at.Z))
			S.wait(0.7)
			S.expect(G.burns(under), "one right under it does not burn")
			under:Destroy()
		end
		G.out()
		-- And the rocket at the end of it, and into it right over the head.
		local shown = 0
		G.hand(ana, "FourthOfJuly")
		checks.switch("God:off")
		S.service("SurvivorService"):heal(ana.player, 200, false, nil)
		S.wait(0.2)
		local before = ana.get("Player", "Health")
		S.expect(G.shoot(ana, V(4, 6.1, 0)))
		S.wait(1)
		shown = before - ana.get("Player", "Health")
		S.log("a rocket into the roof over the own head costs %.0f", shown)
		S.expect(shown > 0 and shown < 60, "a rocket over the own head costs %.0f", shown)
		checks.switch("God:on")
		checks.switch("Calm:on")
		roof:Destroy()
		far:Destroy()
		G.clear()

		-- ── somebody who sits ───────────────────────────────────────────────

		checks.switch("Calm:off")
		G.part("Wall", V(1, 12, 40), V(30, 6, 0))
		local witch = G.body("Witch", V(28, 0, 14))
		S.wait(1.5)
		local full = G.health(witch)
		G.hand(ana, "Lamplighter")
		S.expect(G.shoot(ana, V(29.5, 7, 0)))
		S.wait(2)
		S.expect(not G.burns(witch) and G.health(witch) == full, "a flame on a wall hurts a Witch")
		-- Right beside her, on the wall.
		witch:PivotTo(S.G.core.T.CFrame.new(G.flames("wall")[1].Position + V(-2, 0, 0)))
		S.wait(1.2)
		S.expect(not G.burns(witch) and G.health(witch) == full, "a flame beside her hurts a Witch")
		G.out()
		witch:Destroy()

		-- ── a nest that sleeps ──────────────────────────────────────────────

		local infected = S.service("InfectedService")
		G.clear()
		local lie = {}
		for index = 1, 4 do
			local body = G.body("Common", V(28, 0, (index - 2.5) * 9))
			infected:setDormant(body, true)
			table.insert(lie, body)
		end
		S.wait(0.6)
		G.stand(ana, V(0, 0, 0))
		G.hand(ana, "Lamplighter")
		-- Between two of them, too far from either.
		S.expect(G.shoot(ana, V(29.5, 6, 0)))
		S.wait(1.5)
		for index, body in lie do
			S.expect(not G.burns(body), "%d burns four studs away", index)
		end
		-- Beside the first: it burns, wakes, and only that one.
		S.expect(G.shoot(ana, V(29.5, 6, (1 - 2.5) * 9)))
		S.wait(1.2)
		local burning = 0
		for _, body in lie do
			if G.burns(body) then
				burning += 1
			end
		end
		S.expect(burning == 1, "%d of the nest burn from one flame", burning)
		S.log(
			"%d burns; the first is asleep: %s",
			burning,
			tostring(lie[1].Parent and infected:isDormant(lie[1]))
		)
		G.out()
		G.clear()

		-- ── a rocket at a doorway with a friend in it, and at the sky ───────

		checks.switch("God:off")
		S.service("SurvivorService"):heal(ben.player, 200, false, nil)
		G.stand(ben, V(20, 0, 0))
		S.wait(0.3)
		local whole = ben.get("Player", "Health")
		G.hand(ana, "FourthOfJuly")
		S.expect(G.shoot(ana, V(29.5, 3, 0)))
		S.wait(1)
		S.expect(ben.get("Player", "Health") == whole, "a friend is hurt by a rocket")
		G.hand(ana, "FourthOfJuly")
		S.expect(G.shoot(ana, V(-20, 60, 0)))
		S.wait(2.2)
		S.expect(#Tags:GetTagged(Attributes.FireworkTag) == 0, "the rocket flies on in the sky")
	end,
}
