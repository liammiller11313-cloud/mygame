--[[
	special_flames — what the LAMPLIGHTER tosses (Combat/FlameService): it flies in an arc and sticks to a wall, a
	limb, a door that moves; it lights whoever comes near and no friend; it falls out of a broken window and burns on;
	so many of them and no more; and none is left when the round is over or whoever tossed them is gone. And the flare
	that the flare gun leaves.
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
		local Attributes, Weapons = S.lib("Net/Attributes"), S.lib("Config/WeaponConfig")
		local FA = Attributes.Flame
		local flames = S.service("FlameService")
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
		local lamp = Weapons.get("Lamplighter")
		local profile = lamp.flame
		G.clear()
		G.stand(ana, V(0, 0, 0))
		G.stand(ben, V(0, 0, 60))

		-- ── a wall ──────────────────────────────────────────────────────────

		local wall = G.part("Wall", V(1, 20, 30), V(30.5, 10, 0))
		G.hand(ana, "Lamplighter")
		S.expect(G.shoot(ana, V(30, 6, 0)), "no shot")
		S.expect(#G.flames("air") == 1, "%d in the air", #G.flames("air"))
		S.wait(0.6)
		local on = G.flames("wall")
		S.expect(#on == 1, "%d on the wall", #on)
		if on[1] then
			local at = on[1].Position - G.base
			S.log("it stuck at %s", tostring(at))
			S.expect(math.abs(at.X - 30) < 0.1 and at.Y > 2.5 and at.Y < 5, "at %s", tostring(at))
			S.expect(
				on[1]:GetAttribute(FA.Kind) == "lamp",
				"of kind %s",
				tostring(on[1]:GetAttribute(FA.Kind))
			)
			S.expect(on[1]:GetAttribute(FA.By) == ana.player.UserId, "nobody's")
			S.expect(
				(on[1]:GetAttribute(FA.Normal) - V(-1, 0, 0)).Magnitude < 0.01,
				"it stands the wrong way"
			)
			local left = on[1]:GetAttribute(FA.Ends) - S.world():GetServerTimeNow()
			S.expect(left < profile.burns and left > profile.burns - 1, "%.1f s are left", left)
			S.expect(not on[1].Anchored, "a flame that is nailed to the air")
		end
		S.wait(profile.burns - 1.2)
		S.expect(#G.flames() == 1, "out too soon")
		S.wait(1.5)
		S.expect(#G.flames() == 0, "it burns on")

		-- ── one that comes too near, and three at the most ──────────────────

		checks.switch("Calm:off")
		G.shoot(ana, V(30, 4, 0))
		S.wait(0.6)
		local first = G.body("Common", V(28.5, 0, 0))
		S.wait(0.6)
		S.expect(G.burns(first), "one beside the flame does not burn")
		S.expect(#G.flames("wall") == 1, "the flame went with the first of them")
		local far = G.body("Common", V(24, 0, 0))
		S.wait(0.6)
		S.expect(not G.burns(far), "one six studs away burns")
		G.body("Common", V(28.5, 0, 1))
		S.wait(0.5)
		S.expect(#G.flames("wall") == 1, "the flame went with the second")
		G.body("Common", V(28.5, 0, -1))
		S.wait(0.5)
		S.expect(#G.flames("wall") == 0, "the flame lights more than three")
		local fourth = G.body("Common", V(28.5, 0, 0.5))
		S.wait(0.5)
		S.expect(not G.burns(fourth), "the fourth burns")
		G.clear()
		-- And what a friend does beside it, and she herself: nothing.
		G.shoot(ana, V(30, 4, 0))
		S.wait(0.6)
		checks.switch("God:off")
		ben.humanoid().Health = 100
		ana.humanoid().Health = 100
		G.stand(ben, V(28.5, 0, 0))
		G.stand(ana, V(28.5, 0, 2))
		S.wait(2)
		S.expect(ben.humanoid().Health >= 100 and ana.humanoid().Health >= 100, "a flame hurts friends")
		S.expect(#G.flames("wall") == 1, "a friend puts it out")
		checks.switch("God:on")
		G.out()

		-- ── a limb ──────────────────────────────────────────────────────────

		G.stand(ana, V(0, 0, 0))
		G.stand(ben, V(6, 0, 0)) -- in the way, and it goes through
		local hurt = 0
		S.service("DamageService").damageDealt:connect(function(target, _, ctx)
			if ctx.attacker == ana.player and target == ben.body() then
				hurt += 1
			end
		end)
		local body = G.body("Common", V(16, 0, 0))
		S.wait(0.4)
		local was = G.health(body)
		G.shoot(ana, V(16, 3.4, 0))
		S.wait(0.35)
		S.expect(G.burns(body), "whom it meets does not burn")
		S.expect(#G.flames("body") == 1, "%d on the body", #G.flames("body"))
		S.expect(G.health(body) < was, "and is not hurt")
		local limb = G.flames("body")[1]
		if limb then
			-- It goes along.
			local before = limb.Position
			body:PivotTo(body:GetPivot() + V(0, 0, 5))
			S.wait(0.1)
			S.expect((limb.Position - before - V(0, 0, 5)).Magnitude < 0.3, "it stays behind")
		end
		S.till(function()
			return body:GetAttribute(Attributes.Infected.IsDead) == true or not body.Parent
		end, 12, "the Common burns down")
		S.wait(3)
		S.expect(#G.flames() == 0, "%d flames on the dead", #G.flames())
		S.expect(hurt == 0, "Ben was hurt")
		G.clear()

		-- ── a small fire ────────────────────────────────────────────────────

		-- A big one outlives the fire of one flame, and is out again; the flame on it goes out with it.
		do
			local large = G.body("Charger", V(16, 0, 0))
			local chest = large:FindFirstChild("UpperTorso")
			G.shoot(ana, chest.Position - G.base + V(0, 0.8, 0))
			S.wait(0.4)
			S.expect(G.burns(large), "it does not catch fire")
			S.wait(profile.lights - 1)
			S.expect(G.burns(large), "the fire is out too soon")
			S.wait(1.6)
			S.expect(not G.burns(large), "it burns longer than %.1f s", profile.lights)
			S.expect(large:FindFirstChildWhichIsA("Fire", true) == nil, "and the fire is still seen")
			S.wait(1.2)
			S.expect(#G.flames() == 0, "a flame hangs on somebody whose fire is out")
			-- The second begins the time again.
			local infected = S.service("InfectedService")
			infected:ignite(large, ana.player, "Lamplighter", profile.lights)
			S.wait(profile.lights - 0.6)
			infected:ignite(large, ana.player, "Lamplighter", profile.lights)
			S.wait(profile.lights - 0.6)
			S.expect(G.burns(large), "the second flame gives it no more time")
			-- And whoever burns from a molotov burns on.
			infected:ignite(large, ana.player)
			infected:ignite(large, ana.player, "Lamplighter", profile.lights)
			S.wait(profile.lights + 1)
			S.expect(
				G.burns(large) or large:GetAttribute(Attributes.Infected.IsDead),
				"a flame puts a molotov's fire out"
			)
			G.clear()
			G.out()
		end

		-- ── one that is falling ─────────────────────────────────────────────

		G.stand(ana, V(0, 0, 0))
		local caught = 0
		for try = 1, 8 do
			G.hand(ana, "Lamplighter")
			local faller = G.body("Common", V(16, 24, 0), true)
			S.wait(0.25)
			-- Where it will be when the flame is there.
			local here = faller:GetPivot().Position - G.base
			local speed = faller:FindFirstChild("HumanoidRootPart").AssemblyLinearVelocity.Y
			G.shoot(ana, here + V(0, speed * 0.2 - 5.2 + try * 0.5, 0))
			S.wait(0.2)
			local onto = G.flames("body")[1]
			if onto then
				caught += 1
				local root = faller:FindFirstChild("HumanoidRootPart")
				local off = (onto.Position - root.Position).Magnitude
				S.wait(0.15)
				S.expect(
					not onto.Parent or (onto.Position - root.Position).Magnitude < off + 0.5,
					"it did not fall along"
				)
				S.expect(G.burns(faller), "the one that falls does not burn")
			end
			G.clear()
			S.wait(0.3)
			S.expect(#G.flames("body") == 0, "a flame on somebody who is not there any more")
			G.out()
		end
		S.log("caught in the air: %d of 8", caught)
		S.expect(caught >= 1, "nobody was hit falling")

		-- ── a boss ──────────────────────────────────────────────────────────

		local tank = G.body("Tank", V(16, 0, 0))
		S.wait(0.4)
		was = G.health(tank)
		G.shoot(ana, V(16, 4, 0))
		S.wait(0.4)
		local after = G.health(tank)
		S.expect(#G.flames("body") == 1, "%d on the Tank", #G.flames("body"))
		S.expect(not G.burns(tank), "a Tank catches fire from one flame")
		S.wait(profile.burns + 0.5)
		S.log("a flame does %.0f to a Tank, and %.0f more in its time", was - after, after - G.health(tank))
		S.expect(
			after - G.health(tank) > 10 and after - G.health(tank) < 80,
			"%.0f by burning",
			after - G.health(tank)
		)
		S.expect(#G.flames() == 0, "it burns on, on the Tank")
		G.clear()

		-- ── a window, and what falls out of one ─────────────────────────────

		checks.switch("Calm:on")
		local Material = S.G.core.A.enums.Material
		local pane = G.part("Window", V(0.2, 8, 8), V(14, 4, 0), Material.Glass)
		pane.Transparency = 0.5
		S.expect(S.service("DestructionService"):isBreakable(pane), "the pane is no pane")
		G.shoot(ana, V(14, 4, 0))
		S.wait(0.8)
		S.expect(S.service("DestructionService"):isBroken(pane), "the pane is whole")
		on = G.flames("wall")
		S.expect(#on == 1 and on[1].Position.X - G.base.X > 29, "it did not fly on through the window")
		G.out()
		-- Something it is stuck to, that breaks under it.
		local loose = S.G.core.I.Instance.new("Folder")
		loose.Name = "Destructibles"
		loose.Parent = G.home
		local crate = G.part("Crate", V(4, 4, 4), V(14, 6, 0), Material.WoodPlanks)
		crate.Parent = loose
		G.shoot(ana, V(12, 7, 0))
		S.wait(0.5)
		on = G.flames("wall")
		local world = S.service("DestructionService")
		S.expect(world:isBreakable(crate), "the crate cannot be broken")
		S.expect(#on == 1 and on[1].Position.X - G.base.X < 13, "%d on the crate", #on)
		if on[1] then
			world:hit(crate, crate.Position, V(1, 0, 0), 5000, "Bullet")
			S.expect(world:isBroken(crate), "the crate is whole")
			S.wait(0.05)
			S.expect(#G.flames("air") == 1, "it hangs on in the air")
			S.wait(1.2)
			on = G.flames("wall")
			S.expect(#on == 1 and on[1].Position.Y - G.base.Y < 0.2, "it did not fall to the floor")
		end
		-- And one that is simply gone, as a lift is when the map takes it away.
		G.out()
		local shelf = G.part("Shelf", V(4, 4, 4), V(14, 6, 0))
		G.shoot(ana, V(12, 7, 0))
		S.wait(0.5)
		shelf:Destroy()
		S.wait(1.2)
		on = G.flames("wall")
		S.expect(#on == 1 and on[1].Position.Y - G.base.Y < 0.2, "it did not fall when the shelf was gone")
		G.out()

		-- ── a door that moves ───────────────────────────────────────────────

		local door = G.part("Panel", V(1, 10, 10), V(14, 5, 0))
		G.shoot(ana, V(13.5, 5, 0))
		S.wait(0.5)
		on = G.flames("wall")
		S.expect(#on == 1, "%d on the door", #on)
		if on[1] then
			local before = door.CFrame:PointToObjectSpace(on[1].Position)
			for step = 1, 20 do
				door.CFrame = S.G.core.T.CFrame.new(G.base + V(14, 5 + step * 0.4, 0))
					* S.G.core.T.CFrame.Angles(0, step * 0.05, 0)
				S.wait(0.05)
			end
			S.wait(0.1)
			local now = door.CFrame:PointToObjectSpace(on[1].Position)
			S.expect((now - before).Magnitude < 0.05, "it slid %.2f on the door", (now - before).Magnitude)
		end
		door:Destroy()
		G.out()

		-- ── how many ────────────────────────────────────────────────────────

		for _ = 1, 2 do
			G.hand(ana, "Lamplighter")
			for shot = 1, lamp.magSize do
				S.expect(G.shoot(ana, V(30, 4 + shot, shot - 6)), "shot %d", shot)
				S.wait(0.42)
			end
		end
		S.expect(flames:getCount(ana.player) <= profile.most, "%d of Ana's", flames:getCount(ana.player))
		S.expect(
			flames:getCount(ana.player) >= profile.most - 2,
			"only %d of Ana's",
			flames:getCount(ana.player)
		)
		S.wait(0.7)
		-- Into the sky: it comes down, or is gone.
		G.out()
		G.hand(ana, "Lamplighter")
		G.shoot(ana, V(3, 200, 0))
		S.wait(lamp.projectile.lifetime + profile.burns + 2)
		S.expect(#G.flames() == 0, "one that was shot at the sky is still there")

		-- ── somebody who falls, somebody who leaves, and the pause ──────────

		G.hand(ana, "Lamplighter")
		G.shoot(ana, V(30, 4, 0))
		S.wait(0.5)
		checks.switch("God:off")
		S.service("SurvivorService"):damage(ana.player, 1000, "Fall")
		S.wait(0.5)
		S.log("Ana is %s", ana.state())
		checks.switch("Calm:off")
		local late = G.body("Common", V(28.5, 0, 0))
		S.wait(0.6)
		S.expect(G.burns(late), "the flame of somebody on the floor lights nobody")
		G.clear()
		checks.switch("Calm:on")
		checks.switch("God:on")
		S.service("SurvivorService"):revive(ana.player, nil)
		S.wait(0.5)
		G.out()

		G.stand(ben, V(10, 0, 20))
		G.hand(ben, "Lamplighter")
		G.shoot(ben, V(30, 6, 5))
		S.wait(0.5)
		S.expect(flames:getCount(ben.player) == 1, "Ben has %d", flames:getCount(ben.player))
		S.leave(ben)
		S.wait(0.5)
		S.expect(#G.flames("wall") == 1, "his flame is gone with him")
		checks.switch("Calm:off")
		local walker = G.body("Common", V(28.5, 0, 5))
		S.wait(0.6)
		S.expect(not G.burns(walker), "nobody's flame lights somebody")
		G.clear()
		checks.switch("Calm:on")
		G.out()
		-- Alone now, she can stop the clock, and nothing burns down in the meantime.
		G.hand(ana, "Lamplighter")
		G.shoot(ana, V(30, 6, 0))
		S.wait(0.5)
		ana.fire("SetPause", true)
		S.till(function()
			return S.attr("FL_Paused") == true
		end, 3, "the pause")
		S.wait(30)
		S.expect(#G.flames("wall") == 1, "it burned down in the pause")
		ana.fire("SetPause", false)
		S.wait(profile.burns - 2)
		S.expect(#G.flames("wall") == 1, "it burned on in the pause")
		S.wait(2.5)
		S.expect(#G.flames() == 0, "it burns on after the pause")

		-- ── the flare gun ───────────────────────────────────────────────────

		G.hand(ana, "FlareGun")
		G.shoot(ana, V(30, 5, 0))
		S.wait(0.3)
		on = G.flames("wall")
		S.expect(#on == 1, "the flare gun leaves %d", #on)
		if on[1] then
			S.expect(
				on[1]:GetAttribute(FA.Kind) == "flare",
				"a flare of kind %s",
				tostring(on[1]:GetAttribute(FA.Kind))
			)
			checks.switch("Calm:off")
			local near = G.body("Common", V(28.5, 0, 0))
			S.wait(0.8)
			S.expect(not G.burns(near), "the flare on the wall lights somebody")
			G.clear()
			checks.switch("Calm:on")
			S.wait(Weapons.get("FlareGun").flame.burns)
			S.expect(#G.flames() == 0, "the flare burns on")
		end

		-- ── the end of the round ────────────────────────────────────────────

		G.hand(ana, "Lamplighter")
		G.shoot(ana, V(30, 6, 0))
		S.wait(0.5)
		S.expect(#G.flames() == 1, "one for the end")
		S.expect(checks.switch("EndRound"), "the round cannot be ended")
		S.wait(1)
		S.expect(#G.flames() == 0, "%d flames after the round", #G.flames())
	end,
}
