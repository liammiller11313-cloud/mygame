--[[
	fix_near_spitter — a Spitter who has backed off and stares, with something low between her and them and nobody making
	a noise. As her acid is ready she goes on with whoever she has been staring at, and it lands. Not with somebody who
	is down by then or far away, and not after a shove.
]]

return {
	seconds = 900,
	config = { studio = true, maps = "bare" },
	run = function(S)
		local checks = S.use("checks")
		local core = S.G.core
		local T, new = core.T, core.I.Instance.new
		local V3, CF, at = T.Vector3, T.CFrame, vector.create
		local clients = S.round({ map = "Clinton", players = 1, difficulty = "Easy" })
		local ana = clients[1]
		S.ready(clients)
		local infected, survivors = S.service("InfectedService"), S.service("SurvivorService")
		S.expect(checks.switch("God:on"))
		local spawn = infected.spawn
		infected.spawn = function()
			return nil
		end
		local root = S.service("MapService"):getCurrentRoot()
		local X, Z = -90, -90
		local function box(size, position)
			local p = new("Part")
			p.Name, p.Size, p.Position, p.Anchored, p.Material = "TestWall", size, position, true, "Concrete"
			p.Parent = root
		end
		box(V3.new(400, 2, 400), V3.new(X, -0.99, Z))
		box(V3.new(60, 4.2, 1), V3.new(X, 2.1, Z + 8))

		local function try(case)
			infected:despawnAll()
			survivors:spawnSurvivor(ana.player)
			S.wait(0.5)
			ana.place(at(X, 0.2, Z))
			S.wait(0.4)
			local from = V3.new(X, 3, Z + 34)
			local body = spawn(infected, "Spitter", from, CF.lookAt(from, V3.new(X, 3, Z)))
			local brain = infected:getBrain(body)
			local began, stared, ready, target, spat, had = S.now(), false, nil, nil, nil, nil
			while S.now() < began + 30 do
				S.wait(0.05)
				local word = brain.acting
				if word == "stare" and not stared then
					stared = true
					had = brain.target -- what the brain had found by itself before she stood off
					if case == "far" then
						ana.place(at(X, 0.2, Z - 40))
					end
				elseif stared and not ready then
					if case == "shoved" and S.now() > began + 3.5 then
						infected:stagger(body, V3.new(0, 0, 1), 2.5)
						case = "shoved "
					end
					if not brain.paused and not (word == "stare" or word == "retreat") then
						ready = S.now() - began
						target = brain.target
					end
				end
				if word == "spit" then
					spat = S.now() - began
					break
				end
			end
			S.log(
				"%s: she stares %s, ready after %s s with %s, spits after %s s",
				case,
				tostring(stared),
				tostring(ready),
				tostring(target),
				tostring(spat)
			)
			return stared, target, spat, had
		end
		-- Three times: now and then the brain found them by itself. And now and then the engine's way round the wall
		-- ends at its corner, so two that land are enough.
		local spits = 0
		for _ = 1, 3 do
			local stared, target, spat = try("stands")
			S.expect(stared, "she never stared")
			S.expect(target == ana.player.Character, "her acid is ready and she has nobody")
			spits += if spat and spat < 15 then 1 else 0
		end
		S.expect(spits >= 2, "she spat at somebody %d times out of three", spits)
		for _, case in { "far", "shoved" } do
			local _, whom, _, had = try(case)
			S.expect(whom == nil or whom == had, "%s: she has a target all the same", case)
		end
	end,
}
