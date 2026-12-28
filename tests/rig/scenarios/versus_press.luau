--[[
	versus_press — somebody plays a special in VERSUS and presses for its attack, and nothing comes of it: they read why,
	once for each press. Too close to a survivor, nobody in reach, a wall in between, or pressed again too soon. Whoever
	is told that they are too close and steps back in time has the attack all the same. Nobody else reads any of it.
]]

return {
	seconds = 1500,
	config = { studio = true },
	run = function(S)
		local checks = S.use("checks")
		local Attributes = S.lib("Net/Attributes")
		local GA = Attributes.Game
		local I, T = S.G.core.I, S.G.core.T
		local versus = S.service("VersusService")
		local clients = S.round({ mode = "Versus", map = S.opt("map", "Zombieville"), players = 4 })
		S.ready(clients)
		S.till(function()
			return S.attr(GA.WavePhase) == "Active"
		end, 120, "the first wave")
		S.expect(checks.switch("God:on"))
		S.wait(1)

		local WORDS = {
			Near = "TOO CLOSE. STEP BACK FIRST",
			Nobody = "NOBODY TO GRAB FROM HERE",
			Far = "NOBODY IN REACH",
			NoWay = "SOMETHING IS IN THE WAY",
			NotYet = "NOT READY YET",
		}
		local isWord = {}
		for _, text in WORDS do
			isWord[text] = true
		end
		local read = {}
		for _, c in clients do
			read[c] = {}
			c.on("Notice", function(payload)
				if isWord[payload.text] then
					table.insert(read[c], payload.text)
				end
			end)
		end

		local mine, them = nil, {}
		for _, c in clients do
			if c.get("Player", "VersusRole") == "Infected" then
				mine = mine or c
			else
				table.insert(them, c)
			end
		end
		S.expect(mine ~= nil and #them >= 1, "there are two sides")

		-- A floor of its own, high over the map, with nothing on it.
		local floor = I.Instance.new("Part")
		floor.Name = "PressFloor"
		floor.Anchored = true
		floor.Size = T.Vector3.new(600, 4, 600)
		floor.Position = T.Vector3.new(0, 398, 0)
		floor.Parent = S.world()
		local wall = I.Instance.new("Part")
		wall.Name = "PressWall"
		wall.Anchored = true
		wall.Size = T.Vector3.new(60, 60, 2)
		wall.Position = T.Vector3.new(0, 4000, 0)
		wall.Parent = S.world()
		local HERE = vector.create(0, 403, 0)
		-- Where the game itself puts somebody who waits for a body, and where the others were.
		local waits = {}
		for _, c in them do
			waits[c] = c.root().Position
		end
		local function stand(away: number)
			-- One of them in front, the others at the far end: a friend beside them would be in the way, too.
			for i, c in them do
				c.place(if i == 1 then HERE else HERE + vector.create(i * 8, 0, -280))
			end
			mine.place(HERE + vector.create(0, 0, away))
			S.wait(0.2)
		end
		local function speed(): number
			local body = versus:getControlledModel(mine.player)
			local humanoid = body and body:FindFirstChildOfClass("Humanoid")
			return if humanoid then humanoid.WalkSpeed else -1
		end
		local function press()
			for _, c in clients do
				read[c] = {}
			end
			-- With no jump of their own: it would lift them up and out of the reach that this is about.
			local humanoid = mine.humanoid()
			humanoid.JumpPower = 0
			humanoid.Jump = true
			S.wait(0.1)
			humanoid.Jump = false
		end
		-- What was read in the time a press has, by whoever pressed and by the others.
		local function told(want: string?, how: string)
			S.expect(
				table.concat(read[mine], " / ") == (want or ""),
				"%s: they read '%s'",
				how,
				table.concat(read[mine], " / ")
			)
			for _, c in clients do
				S.expect(c == mine or #read[c] == 0, "%s: %s reads it too", how, c.name)
			end
		end

		-- As a friend's shove does it: whoever is held is free, and whoever plays the body has it back (it is
		-- anchored to them then, and loose for as long as it attacks).
		local survivors = S.service("SurvivorService")
		local function free()
			S.till(function()
				if them[1].state() == "Pinned" then
					survivors:clearPinned(them[1].player)
				end
				local body = versus:getControlledModel(mine.player)
				local root = body and body:FindFirstChild("HumanoidRootPart")
				return them[1].state() ~= "Pinned" and root ~= nil and root.Anchored and speed() > 0.01
			end, 10, "the body lets go")
		end
		-- And no body of the game's own comes into it.
		local infected = S.service("InfectedService")
		local over = false
		S.G.core.S.task.spawn(function()
			while not over do
				for _, model in infected:getAlive() do
					if model ~= versus:getControlledModel(mine.player) then
						infected:despawn(model)
					end
				end
				S.wait(0.25)
			end
		end)

		for _, kind in { "Hunter", "Charger", "Jockey" } do
			-- A new body, where the game gives them one: the map's own ground, out of sight.
			local old = versus:getControlledModel(mine.player)
			for c, at in waits do
				c.place(at)
			end
			if old then
				infected:despawn(old)
				S.till(function()
					return versus:getControlledModel(mine.player) == nil
				end, 10, "the old body is gone")
			end
			local got = S.till(function()
				local body = versus:getControlledModel(mine.player)
				if not body then
					mine.fire("RequestInfectedSpawn", kind)
					S.wait(0.5)
				end
				return versus:getControlledModel(mine.player) ~= nil
			end, 120, "a body of a " .. kind)
			if not got then
				continue
			end
			S.log("%s: %s", kind, versus:getControlledModel(mine.player).Name)
			S.wait(3)

			-- Right in front of them.
			stand(5)
			press()
			S.wait(2.4)
			told(WORDS.Near, kind .. ", too close")

			-- Again, and this time they step back while it still counts.
			stand(5)
			press()
			S.wait(0.6)
			told(WORDS.Near, kind .. ", too close again")
			stand(20)
			local went = false
			for _ = 1, 20 do
				S.wait(0.05)
				went = went or speed() <= 0.01
			end
			S.expect(went, "%s: it does not go off after the step back", kind)
			S.expect(#read[mine] == 1, "%s: %d lines for one press", kind, #read[mine])

			-- It has them, a friend shoves it off, and they press again at once.
			S.till(function()
				return them[1].state() == "Pinned"
			end, 6, kind .. " has hold of them")
			S.wait(0.5)
			free()
			stand(20)
			press()
			S.wait(0.5)
			if speed() > 0.01 then
				told(WORDS.NotYet, kind .. ", too soon")
			else
				-- (A Charger's own time is over by when its charge is: it goes again.)
				S.expect(kind == "Charger" and #read[mine] == 0, "%s goes off again at once", kind)
			end

			-- Nobody anywhere near.
			for _ = 1, 8 do
				S.wait(1.5)
				free()
			end
			stand(200)
			press()
			S.wait(2.4)
			told(WORDS.Nobody, kind .. ", nobody in reach")

			-- And a wall.
			wall.Position = T.Vector3.new(0, 420, 10)
			S.wait(0.2)
			stand(20)
			press()
			S.wait(2.4)
			told(WORDS.NoWay, kind .. ", a wall in between")
			wall.Position = T.Vector3.new(0, 4000, 0)
		end
		over = true
	end,
}
