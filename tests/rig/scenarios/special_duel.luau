--[[
	special_duel — the third measuring: EVERY MAN FOR THEMSELVES, one against one. How long somebody with this gun needs
	for a rival who runs from side to side, at three distances, reloads counted; and what the own blast costs them. Both
	are at 100 health; the hits are added up and nobody is hurt. Whoever has a
	blast fires at the rival's feet, as people do, and everybody misses as the usual player does.

	  guns=UMP45,RPG7    these       times=8     fights at each distance      player=good     a good player
	  check=1            only the two, and it fails when one of them is quicker than its place allows
]]

local USUAL = { hits = 0.45, head = 0.125, clicks = 5.5 }
local GOOD = { hits = 0.65, head = 0.34, clicks = 7 }
-- No quicker than this on average, in seconds, for `check`: see docs/WEAPON_BALANCE.md.
local LEAST = { Lamplighter = 3.2, FourthOfJuly = 3.4 }

local special, five: any
return {
	seconds = 60000,
	cpu = 3000,
	config = { studio = true, hz = 30 },
	before = function(S)
		local folder = S.opt("tree") .. "/tests/rig/scenarios/"
		special = loadchunk(readfile(folder .. "special_lib.luau"), "=special_lib")()(S)
		special.on = true
		five = loadchunk(readfile(folder .. "guns_lib.luau"), "=guns_lib")()(S)
		five.on = true
	end,
	run = function(S)
		local folder = S.opt("tree") .. "/tests/rig/scenarios/"
		local checks = S.use("checks")
		local Weapons = S.lib("Config/WeaponConfig")
		local player = if S.opt("player", "usual") == "good" then GOOD else USUAL
		local dice = S.G.core.T.Random.new(S.opt("seed", 1))
		local clients = S.round({ mode = "EveryMan", map = S.opt("map", "Zombieville"), players = 3 })
		S.ready(clients)
		S.till(function()
			return S.attr("FL_RivalsOpen") == true
		end, 200, "the fight is open")
		S.expect(checks.switch("Calm:on"))
		for path, value in string.gmatch(S.opt("set", ""), "([%w%.]+):([%d%.]+)") do
			local place, last = Weapons.Definitions, nil
			for name in string.gmatch(path, "%w+") do
				place, last = if last then place[last] else place, name
			end
			place[last] = tonumber(value)
		end
		local ana, ben, cat = clients[1], clients[2], clients[3]
		local G = loadchunk(readfile(folder .. "special_ground.luau"), "=special_ground")()(S)(ana)
		local V = G.V
		G.clear()
		S.till(function()
			return ana.get("Player", "Safe") ~= true and ben.get("Player", "Safe") ~= true
		end, 30, "nobody is safe")
		-- The light does not close, and the round does not end.
		for _, step in S.lib("Config/EveryManConfig").Light.Steps do
			step.hurt = 0
		end
		S.service("RoundService")._step = function() end
		G.stand(cat, V(-150, 0, 100))
		local inventory, survivors = S.service("InventoryService"), S.service("SurvivorService")
		--[[ What would have been taken, added up and not taken: nobody falls, and one hit is as good as it is on
		     somebody whole. ]]
		local took, own = 0, 0
		survivors.damage = function(_, who, amount: number, ctx: any)
			if ctx and ctx.attacker == ana.player then
				if who == ben.player then
					took += amount
				elseif who == ana.player then
					own += amount
				end
			end
			return S.lib("Types").blockedResult(100)
		end

		local ids = {}
		for id in string.gmatch(S.opt("guns", "Lamplighter,FourthOfJuly"), "%w+") do
			table.insert(ids, id)
		end
		local times = S.opt("times", 8)
		for _, id in ids do
			local definition = Weapons.get(id)
			local row, sum, cost = { id }, 0, 0
			for _, far in { 10, 25, 45 } do
				local seconds = 0
				for _ = 1, times do
					G.out()
					ana.root().Anchored = false
					G.stand(ana, V(0, 0, 0))
					ana.root().Anchored = true
					inventory:giveWeapon(
						ana.player,
						if definition.slot == "Primary" then "M4A1" else "M1911A1"
					)
					inventory:giveWeapon(ana.player, id)
					ana.switch(definition.slot)
					S.till(function()
						return ana.weapon() and ana.weapon().id == id
					end, 5, id .. " is in the hand")
					S.wait(1.2)
					ana.nextShot, ana.nextReload = 0, 0
					ana.fire("SetAimState", true)
					S.wait(0.4)
					G.stand(ben, V(far, 0, 0))
					took, own = 0, 0
					local side, z, turn, clicked = 1, 0, 0, 0
					local from, last = S.now(), S.now()
					ben.root().Anchored = true
					local blast = (definition.blastRadius or 0) > 0
					while took < 100 and S.now() - from < 30 do
						-- He runs from side to side, sixteen studs a second.
						local now = S.now()
						if now >= turn then
							side, turn = -side, now + dice:NextNumber(0.4, 1.1)
						end
						z = math.clamp(z + side * 16 * (now - last), -10, 10)
						last = now
						ben.body():PivotTo(S.G.core.T.CFrame.new(G.base + V(far, 3.2, z)))
						ana.nextShot = math.min(ana.nextShot, now + 60 / definition.rpm)
						if definition.fireMode == "Auto" or now - clicked >= 1 / player.clicks then
							local flies = definition.projectile
							local eye = ana.eye()
							local chest = ben.body():FindFirstChild("UpperTorso") or ben.root()
							local aim = if blast then G.base + V(far, 0.1, z) else chest.Position
							local spread = (definition.pellets or 1) > 1
							if
								dice:NextNumber()
								< (if spread then math.min(player.hits * 1.6, 1) else player.hits)
							then
								if flies then
									aim += V(0, 0, side * 16 * (far / flies.speed))
								elseif not blast and dice:NextNumber() < player.head then
									aim = ben.body().Head.Position
								end
							else
								aim += V(
									if blast then dice:NextNumber(-3, 3) else 0,
									if blast then 0 else dice:NextNumber(-1.5, 1.5),
									(if dice:NextNumber() < 0.5 then -1 else 1) * dice:NextNumber(2, 4)
								)
							end
							if flies and flies.gravity and definition.flame then
								local takes = (V(aim.X - eye.X, 0, aim.Z - eye.Z).Magnitude - 2.5)
									/ flies.speed
								aim += V(0, 0.5 * 196.2 * (definition.flame.weight or 1) * takes * takes, 0)
							end
							if ana.ammo() <= 0 and not ana.get("Loadout", "IsReloading") then
								ana.reload()
							end
							if ana.shoot(aim) then
								clicked = now
							end
						end
						S.wait(0)
					end
					seconds += S.now() - from
					cost += own
				end
				table.insert(row, string.format("%.1f", seconds / times))
				sum += seconds / times
			end
			table.insert(row, string.format("%.2f", sum / 3))
			table.insert(row, string.format("%.0f", cost / times / 3))
			print("ROW " .. table.concat(row, "\t"))
			if S.opt("check") then
				S.expect(sum / 3 >= LEAST[id], "%s needs only %.1f s", id, sum / 3)
			end
		end
	end,
}
