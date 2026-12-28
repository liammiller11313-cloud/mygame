--[[
	special_rocket — the FOURTH OF JULY's rocket (Combat/ProjectileService): it flies flat, bursts on what it meets or in
	the sky when its time is up, breaks a window, hurts whoever sent it and no friend, looks different every time and is
	told to everybody once.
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
		local ID = "FourthOfJuly"
		local gun = Weapons.get(ID)
		G.clear()
		G.stand(ana, V(0, 0, 0))
		G.stand(ben, V(0, 0, 60))
		local bursts, sent = {}, 0
		for _, c in clients do
			c.on("FireworkBurst", function(burst)
				if c == ana then
					table.insert(bursts, burst)
				else
					sent += 1
				end
			end)
		end
		local Tags = S.G.game:GetService("CollectionService")

		-- ── at a wall ───────────────────────────────────────────────────────

		local wall = G.part("Wall", V(1, 40, 60), V(60.5, 20, 0))
		G.hand(ana, ID)
		local eye = ana.eye() - G.base
		S.expect(G.shoot(ana, V(60, eye.Y, 0)), "no shot")
		local rounds = Tags:GetTagged(Attributes.FireworkTag)
		S.expect(#rounds == 1, "%d rockets are in the air", #rounds)
		if rounds[1] then
			S.expect(rounds[1]:GetAttribute(Attributes.Firework.Look) == 1, "the first look")
			S.expect(rounds[1]:GetAttribute(Attributes.Firework.By) == ana.player.UserId, "nobody's")
		end
		S.wait(0.6)
		S.expect(#bursts == 1 and sent == 1, "told %d and %d times", #bursts, sent)
		if bursts[1] then
			local burst = bursts[1]
			local at = burst.position - G.base
			S.log("it burst at %s, from %s", tostring(at), tostring(eye))
			S.expect(math.abs(at.X - 60) < 1.5 and math.abs(at.Y - eye.Y) < 0.5, "at %s", tostring(at))
			S.expect(burst.look == 1 and burst.inAir == false, "look %s", tostring(burst.look))
			S.expect(burst.normal and (burst.normal - V(-1, 0, 0)).Magnitude < 0.01, "with no wall")
		end
		S.expect(#Tags:GetTagged(Attributes.FireworkTag) == 0, "the rocket is still there")

		-- ── at the sky ──────────────────────────────────────────────────────

		table.clear(bursts)
		G.hand(ana, ID)
		G.shoot(ana, V(0.5, 300, 0))
		S.wait(gun.projectile.lifetime + 0.4)
		S.expect(#bursts == 1, "%d bursts in the sky", #bursts)
		if bursts[1] then
			local high = bursts[1].position.Y - G.base.Y
			S.log("in the sky at %.0f studs", high)
			S.expect(bursts[1].inAir == true and bursts[1].look == 2, "look %s", tostring(bursts[1].look))
			S.expect(
				math.abs(high - gun.projectile.speed * gun.projectile.lifetime) < 25,
				"%.0f studs high",
				high
			)
		end

		-- ── every one of them looks different, and then it begins again ─────

		table.clear(bursts)
		for _ = 1, 5 do
			G.hand(ana, ID)
			G.shoot(ana, V(60, 10, 0))
			S.wait(0.6)
		end
		local looks = {}
		for _, burst in bursts do
			table.insert(looks, tostring(burst.look))
		end
		S.expect(table.concat(looks) == "34512", "the looks are %s", table.concat(looks))

		-- ── a crowd, a friend, one's own feet ───────────────────────────────

		checks.switch("Calm:off")
		-- (What the bodies beside him do to him is another matter.)
		local harm = 0
		S.service("DamageService").damageDealt:connect(function(target, result, ctx)
			if target == ben.body() and ctx.attacker == ana.player then
				harm += result.dealt
			end
		end)
		local bodies = {}
		for i = -2, 2 do
			table.insert(bodies, G.body("Common", V(40, 0, i * 3)))
		end
		S.wait(0.3)
		checks.switch("God:off")
		ben.humanoid().Health, ana.humanoid().Health = 100, 100
		G.stand(ben, V(40, 0, 9))
		G.stand(ana, V(0, 0, 0))
		G.hand(ana, ID)
		G.shoot(ana, V(40, 3, 0))
		S.wait(0.7)
		local fell = 0
		for _, body in bodies do
			if not body.Parent or body:GetAttribute(Attributes.Infected.IsDead) then
				fell += 1
			end
		end
		S.log("%d of five fell", fell)
		S.expect(fell >= 3, "%d of five fell", fell)
		S.expect(harm == 0, "a friend was hurt: %.0f", harm)
		S.expect(ana.humanoid().Health >= 100, "forty studs away: %.0f", ana.humanoid().Health)
		G.clear()
		G.hand(ana, ID)
		local before = ana.get("Player", "Health")
		G.shoot(ana, V(3, 0, 0))
		S.wait(0.4)
		S.log("at one's own feet: %s of %s", tostring(ana.get("Player", "Health")), tostring(before))
		S.expect(ana.get("Player", "Health") < before, "one's own feet do not feel it")
		-- Straight at a friend: he stops it, and is not hurt.
		checks.switch("God:on")
		checks.switch("God:off")
		S.service("SurvivorService"):heal(ana.player, 100, false, nil)
		table.clear(bursts)
		G.stand(ben, V(30, 0, 0))
		G.hand(ana, ID)
		local whole = ben.get("Player", "Health")
		G.shoot(ana, V(30, 3, 0))
		S.wait(0.7)
		S.expect(#bursts == 1, "%d bursts at a friend", #bursts)
		S.expect(
			ben.get("Player", "Health") == whole,
			"a friend was hit: %s",
			tostring(ben.get("Player", "Health"))
		)
		G.stand(ben, V(0, 0, 60))
		checks.switch("God:on")
		checks.switch("Calm:on")

		-- ── through a window ────────────────────────────────────────────────

		local Material = S.G.core.A.enums.Material
		local pane = G.part("Window", V(0.2, 10, 10), V(20, 5, 0), Material.Glass)
		pane.Transparency = 0.5
		table.clear(bursts)
		G.hand(ana, ID)
		G.shoot(ana, V(20, 5, 0))
		S.wait(0.8)
		S.expect(S.service("DestructionService"):isBroken(pane), "the pane is whole")
		S.log(
			"with a window in the way it burst at %.0f studs",
			bursts[1] and bursts[1].position.X - G.base.X or 0
		)
		S.expect(#bursts == 1, "%d bursts at a window", #bursts)
		wall:Destroy()

		-- ── loading, and somebody who leaves with one in the air ────────────

		G.hand(ana, ID)
		G.shoot(ana, V(60, 60, 0))
		S.expect(ana.ammo() == 0, "%d are in", ana.ammo())
		local _, had = ana.ammo()
		ana.nextReload = 0
		ana.reload()
		S.till(function()
			return ana.ammo() == 1
		end, 4, "the next one is in")
		local _, left = ana.ammo()
		S.expect(left == had - 1, "%d spare are %d", had, left)
		G.hand(ben, ID)
		sent = 0
		table.clear(bursts)
		G.shoot(ben, V(0, 300, 60))
		S.leave(ben)
		S.wait(2)
		S.log("%d bursts of somebody who is gone", #bursts)
		S.expect(#bursts <= 1, "%d bursts of one rocket", #bursts)
		S.expect(#Tags:GetTagged(Attributes.FireworkTag) == 0, "his rocket hangs in the air")
		G.hand(ana, ID)
		G.shoot(ana, V(0.5, 300, 0))
		checks.switch("EndRound")
		S.wait(3)
		S.expect(#Tags:GetTagged(Attributes.FireworkTag) == 0, "a rocket flies on after the round")
	end,
}
