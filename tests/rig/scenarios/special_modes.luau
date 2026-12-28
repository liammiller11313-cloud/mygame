--[[
	special_modes — the LAMPLIGHTER and the FOURTH OF JULY in the three modes that are not Classic, each on a server of
	its own (only=EveryMan, Versus or Campaign for one of them). EVERY MAN: a flame counts against a rival as another gun's hit does, one that waits on the wall burns
	a rival as weakly as a pool of fire does and its owner not at all, and a rocket is a blast like any other. VERSUS:
	the special somebody plays burns, and a flame does not stick to whoever waits for a body. CAMPAIGN: both do what
	they do in Classic, up to a light tower's own zombies.
]]

local lib: any
return {
	seconds = 3000,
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
		local EveryMan = S.lib("Config/EveryManConfig")
		local GA = Attributes.Game
		local ground = loadchunk(readfile(folder .. "special_ground.luau"), "=special_ground")()(S)
		local clients = {}
		local function health(c): number
			return c.get("Player", "Health") or 0
		end
		local function whole(c)
			S.service("SurvivorService"):heal(c.player, 200, false, nil)
			S.wait(0.1)
		end
		local only = S.opt("only", "")
		local function skipped(mode: string): boolean
			return only ~= "" and only ~= mode
		end
		local function back()
			S.expect(checks.switch("EndRound"), "the round cannot be ended")
			-- (VERSUS has a second half first.)
			if S.attr("FL_Mode") ~= "Versus" then
				S.till(function()
					return S.attr(GA.RoundState) == "Lobby"
				end, 120, "the menu again")
			end
			S.wait(1)
			S.expect(S.service("FlameService"):getCount() == 0, "flames after the round")
			S.wait(2)
		end

		-- ── every man for themselves ────────────────────────────────────────

		if not skipped("EveryMan") then
			clients = S.round({ mode = "EveryMan", map = S.opt("map", "Zombieville"), players = 4 })
			S.ready(clients)
			S.till(function()
				return S.attr(GA.RivalsOpen) == true
			end, 200, "the fight is open")
			checks.switch("Calm:on")
			local ana, ben, cat = clients[1], clients[2], clients[3]
			local G = ground(ana)
			local V = G.V
			G.clear()
			G.part("Wall", V(1, 40, 60), V(30.5, 20, 0))
			-- (Nobody here moves, and the dark that closes in is far below. Safe is who has only just come.)
			S.till(function()
				return ana.get("Player", "Safe") ~= true and ben.get("Player", "Safe") ~= true
			end, 30, "nobody is safe")
			G.stand(ana, V(0, 0, 0))
			G.stand(ben, V(15, 0, 0))
			G.stand(cat, V(0, 0, 90))
			G.stand(clients[4], V(0, 0, 100))
			G.hand(ana, "Lamplighter")
			whole(ben)
			local before = health(ben)
			G.shoot(ana, V(15, 3.6, 0))
			S.wait(0.3)
			local hit = before - health(ben)
			local book = EveryMan.hitDamage(Weapons.get("Lamplighter"))
			S.log("EVERY MAN: a flame takes %.1f of %.0f, %.1f is right", hit, before, book)
			S.expect(math.abs(hit - book) < 1.5, "a flame takes %.1f, %.1f is right", hit, book)
			S.wait(1)
			S.expect(#G.flames() == 0, "it sticks to a rival")
			S.expect(health(ben) >= before - hit - 0.5, "a rival burns on")
			-- Three on the wall beside him are as one, and no worse than a pool of fire.
			whole(ben)
			G.stand(ben, V(15, 0, 8))
			for shot = -1, 1 do
				G.shoot(ana, V(30, 4, shot))
				S.wait(0.45)
			end
			S.expect(#G.flames("wall") == 3, "%d on the wall", #G.flames("wall"))
			before = health(ben)
			G.stand(ben, V(28.6, 0, 0))
			local from = S.now()
			before = health(ben)
			S.wait(1.5)
			local each = (before - health(ben)) / (S.now() - from)
			local pool = 34 * EveryMan.Fire
			S.log("beside three flames: %.1f a second, a pool of fire takes %.1f", each, pool)
			S.expect(each > 3 and each <= pool * 1.35, "%.1f a second beside the flames", each)
			-- Whose they are walks by.
			whole(ana)
			G.stand(ben, V(15, 0, 40))
			G.out()
			G.shoot(ana, V(30, 4, 0))
			S.wait(0.5)
			before = health(ana)
			G.stand(ana, V(28.6, 0, 0))
			S.wait(1.5)
			S.expect(health(ana) >= before, "her own flame burns her: %.0f", before - health(ana))
			G.out()
			-- The rocket.
			G.stand(ana, V(0, 0, 0))
			G.stand(ben, V(20, 0, 0))
			G.hand(ana, "FourthOfJuly")
			whole(ben)
			before = health(ben)
			G.shoot(ana, V(20, 3, 0))
			S.wait(0.6)
			S.log("a rocket takes %.0f of %.0f", before - health(ben), before)
			S.expect(before - health(ben) > 60, "a rocket takes %.0f", before - health(ben))
			S.expect(before - health(ben) <= EveryMan.Blast + 1, "a rocket takes %.0f", before - health(ben))
			G.home:Destroy()
			back()
		end

		-- ── versus ──────────────────────────────────────────────────────────

		if not skipped("Versus") then
			if only == "" then
				S.restart()
			end
			clients = S.round({ mode = "Versus", map = S.opt("map", "Zombieville"), players = 4 })
			S.ready(clients)
			S.till(function()
				return S.attr(GA.WavePhase) == "Active"
			end, 200, "a half of VERSUS")
			S.expect(checks.switch("God:on"))
			local versus = S.service("VersusService")
			local mine, them = nil, {}
			for _, c in clients do
				if c.get("Player", "VersusRole") == "Infected" then
					mine = mine or c
				else
					table.insert(them, c)
				end
			end
			S.expect(mine ~= nil and #them >= 1, "there are two sides")
			if mine and them[1] then
				for _, kind in { "Hunter", "Charger" } do
					S.till(function()
						local body = versus:getControlledModel(mine.player)
						if not body then
							mine.fire("RequestInfectedSpawn", kind)
							S.wait(0.5)
						end
						return versus:getControlledModel(mine.player) ~= nil
					end, 120, "a body to play")
					local shooter = them[1]
					local G = ground(shooter)
					local V = G.V
					G.stand(shooter, V(0, 0, 0))
					S.wait(0.5)
					local body = versus:getControlledModel(mine.player)
					if not body then
						continue
					end
					mine.place(G.base + V(18, 0, 0))
					S.wait(0.4)
					G.hand(shooter, "Lamplighter")
					mine.place(G.base + V(18, 0, 0))
					S.wait(0.2)
					local was = G.health(body)
					local root = body:FindFirstChild("HumanoidRootPart")
					G.shoot(shooter, root.Position - G.base + V(0, 0.6, 0))
					S.wait(0.3)
					S.log(
						"VERSUS: %s, %.0f of %.0f, burning %s",
						body.Name,
						G.health(body),
						was,
						tostring(G.burns(body))
					)
					S.expect(G.burns(body), "the special somebody plays does not burn")
					S.expect(#G.flames("body") == 1, "%d on it", #G.flames("body"))
					S.expect(G.health(body) < was, "it is not hurt")
					-- One flame is not the end of it: its fire goes out again, and the flame with it.
					S.wait(Weapons.get("Lamplighter").flame.lights + 1.5)
					S.expect(body.Parent and not G.burns(body), "it burns on, or is dead of one flame")
					S.expect(#G.flames("body") == 0, "the flame stays on it")
					for _ = 1, 12 do
						if not body.Parent or body:GetAttribute(Attributes.Infected.IsDead) == true then
							break
						end
						local place = body:FindFirstChild("HumanoidRootPart").Position - G.base
						G.shoot(shooter, place + V(0, 0.6, 0))
						S.wait(1)
					end
					S.expect(
						not body.Parent or body:GetAttribute(Attributes.Infected.IsDead) == true,
						"a whole bottle does not bring it down"
					)
					S.wait(3)
					S.expect(#G.flames("body") == 0, "a flame on a body that is gone")
					-- Now they wait for the next one. A flame through where they are meets nobody.
					G.hand(shooter, "FourthOfJuly")
					G.shoot(shooter, V(18, 3, 0))
					S.wait(1)
					G.home:Destroy()
				end
			end
			back()
		end

		-- ── campaign ────────────────────────────────────────────────────────

		if not skipped("Campaign") then
			if only == "" then
				S.restart()
			end
			clients = S.round({ mode = "Campaign", map = S.opt("campaign", "Clinton"), players = 4 })
			S.ready(clients, 120)
			S.expect(checks.switch("God:on"))
			do
				local G = ground(clients[1])
				local V, ana = G.V, clients[1]
				G.stand(ana, V(0, 0, 0))
				for i = 2, 4 do
					G.stand(clients[i], V(0, 0, 40 + i * 5))
				end
				for _, kind in { "Common", "Hunter", "Spitter", "Witch" } do
					G.hand(ana, "Lamplighter")
					local body = G.body(kind, V(16, 0, 0))
					if not body then
						continue
					end
					S.wait(0.3)
					local was = G.health(body)
					local root = body:FindFirstChild("HumanoidRootPart")
					G.shoot(ana, root.Position - G.base + V(0, 0.7, 0))
					S.wait(0.3)
					S.log(
						"CAMPAIGN: %s, %.0f of %.0f, burning %s",
						kind,
						G.health(body),
						was,
						tostring(G.burns(body))
					)
					S.expect(G.health(body) < was or not body.Parent, "the %s is not hurt", kind)
					body:Destroy()
					S.wait(0.3)
					G.out()
					G.hand(ana, "FourthOfJuly")
					body = G.body(kind, V(16, 0, 0))
					if body then
						S.wait(0.3)
						was = G.health(body)
						G.shoot(ana, V(16, 3, 0))
						S.wait(0.4)
						S.expect(
							G.health(body) < was or not body.Parent,
							"a rocket does nothing to the %s",
							kind
						)
						body:Destroy()
					end
				end
				G.home:Destroy()
			end
			back()
		end
	end,
}
