--[[
	gates_versus — the infected side of VERSUS by a client that has been changed: a body before its time, a kind that is not
	on offer, one more while there is one, from the survivors' side; and a special that runs three times too fast or is in
	another place between two looks, which nobody but its player moves. The first is refused, the second is noticed. A
	special that walks, runs, falls, attacks, and is on a line that hangs for five seconds is not.
]]

return {
	seconds = 3000,
	config = { studio = true },
	run = function(S)
		local checks = S.use("checks")
		local I, T = S.G.core.I, S.G.core.T
		local V = vector.create
		local versus = S.service("VersusService")
		local found, Watchbook = pcall(S.module, "Security/Watchbook")
		local mended, Habits = pcall(S.module, "Security/Habits")
		local clients = S.round({ mode = "Versus", map = S.opt("map", "Zombieville"), players = 4 })
		local mine, them = nil, {}
		for _, c in clients do
			if c.get("Player", "VersusRole") == "Infected" then
				mine = mine or c
			else
				table.insert(them, c)
			end
		end
		S.expect(mine ~= nil and #them >= 1, "there are two sides")
		local KINDS = { "Hunter", "Tank", "Witch", "Metallic", "Common", "Charger", "Jockey", "", "__index" }
		-- Before the first wave, and with nobody ready.
		for _ = 1, 5 do
			for _, kind in KINDS do
				mine.fire("RequestInfectedSpawn", kind)
				them[1].fire("RequestInfectedSpawn", kind)
				S.wait(0.26)
			end
		end
		S.expect(not versus:getControlledModel(mine.player), "a body before the fight")
		S.ready(clients)
		S.till(function()
			return S.attr("FL_WavePhase") == "Active"
		end, 120, "the first wave")
		S.expect(checks.switch("God:on"))
		S.wait(1)
		for _, kind in KINDS do
			them[1].fire("RequestInfectedSpawn", kind)
			S.wait(0.3)
		end
		S.expect(not versus:getControlledModel(them[1].player), "a survivor plays a special")
		for _, kind in { "Tank", "Metallic", "Witch", "Common", "" } do
			mine.fire("RequestInfectedSpawn", kind)
			S.wait(0.3)
		end
		local first = versus:getControlledModel(mine.player)
		S.expect(
			not first
				or first:GetAttribute("FL_Kind") == "Tank" and #versus:getAvailableKinds(mine.player) > 0,
			"a %s that was not on offer",
			tostring(first and first:GetAttribute("FL_Kind"))
		)
		S.till(function()
			local kinds = versus:getAvailableKinds(mine.player)
			mine.fire(
				"RequestInfectedSpawn",
				if table.find(kinds, "Hunter") then "Hunter" else kinds[1] or ""
			)
			return versus:getControlledModel(mine.player)
		end, 90, "a special of one's own")
		local body = versus:getControlledModel(mine.player)
		mine.fire("RequestInfectedSpawn", "Hunter")
		S.wait(0.5)
		S.expect(versus:getControlledModel(mine.player) == body, "two bodies")

		-- A floor of its own, high over the map.
		local floor = I.Instance.new("Part")
		floor.Anchored = true
		floor.Size = T.Vector3.new(2000, 4, 2000)
		floor.Position = T.Vector3.new(0, 398, 0)
		floor.Parent = S.world()
		local HERE = V(0, 403, 0)
		mine.place(HERE)
		S.wait(8)
		local speed = body:FindFirstChildOfClass("Humanoid").WalkSpeed
		S.log("%s, whose legs do %.0f a second", body.Name, speed)
		local function noted(): number
			local page = found and Watchbook.of(mine.player)
			return page and page.Fast and page.Fast.count or 0
		end
		local function fresh()
			if mended then
				Habits.forget(mine.player)
				Watchbook.forget(mine.player)
			end
		end
		--[[ Round and round for `seconds`, `times` as fast as legs are, silent for `hang` seconds of every ten. ]]
		local function run(times: number, seconds: number, hang: number)
			local from, turn = S.now(), 0
			while S.now() - from < seconds do
				S.wait(0.05)
				turn += speed * times * 0.05 / 120
				local root = mine.root()
				if (S.now() - from) % 10 >= hang and root then
					root.CFrame = T.CFrame.new(120 * math.cos(turn), 403, 120 * math.sin(turn))
					root.AssemblyLinearVelocity = V(0, 0, 0)
				end
			end
		end
		mine.place(HERE + V(120, 0, 0))
		S.wait(8)
		fresh()
		run(1, 60, 0)
		S.expect(noted() == 0, "somebody who runs is noticed")
		run(1.1, 60, 5)
		S.expect(noted() == 0, "somebody whose line hangs for five seconds is noticed")
		-- The attack throws them, and that is the server's doing.
		for _ = 1, 6 do
			local humanoid = mine.humanoid()
			them[1].place(mine.root().Position + V(25, 0, 0))
			humanoid.Jump = true
			S.wait(0.2)
			humanoid.Jump = false
			S.wait(4)
		end
		S.expect(noted() == 0, "somebody who attacks is noticed")
		if not versus:getControlledModel(mine.player) then
			S.expect(false, "the body is gone")
			return
		end
		mine.place(HERE + V(120, 0, 0))
		S.wait(8)
		fresh()
		run(3, 30, 0)
		S.log("three times too fast: noticed %d times", noted())
		if mended then
			S.expect(noted() > 0, "three times too fast is not noticed")
		end
		S.wait(8)
		fresh()
		for i = 1, 14 do
			mine.place(HERE + V(if i % 2 == 0 then 700 else -700, 0, 0))
			S.wait(2)
		end
		S.log("across the map and back: noticed %d times", noted())
		if mended then
			S.expect(noted() > 0, "across the map and back is not noticed")
		end
	end,
}
