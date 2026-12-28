--[[
	hardness_numbers — every number of every row of HardnessConfig, at the place where it is spent.

	Asked of the running services themselves and not of the config: the Director's targets, waits, walls and panics by
	wave and headcount, the health of every special and boss, what a hit costs, how much a restock lays out.

	`list=1` prints them all ("N name value"), for holding two trees side by side: MEDIUM has to be to the last digit
	what it was in alpha 79z, where there was no HardnessConfig. This runs there as well (`Normal` was its name):

	    python3 -I tests/rig/server.py <79z> .../hardness_numbers.luau list=1 | grep "^N" > a
	    python3 -I tests/rig/server.py <tree> .../hardness_numbers.luau list=1 | grep "^N" > b ; diff a b
]]

return {
	seconds = 500,
	config = { maps = "Zombieville" },
	run = function(S)
		local listed = S.opt("list", nil) ~= nil
		local Modes = S.lib("Config/GameModeConfig")
		local Infected = S.lib("Config/InfectedConfig")
		local Types = S.lib("Types")
		local WaveShape = S.module("Director/WaveShape")
		local director, infected = S.service("DirectorService"), S.service("InfectedService")
		local survivors, damage = S.service("SurvivorService"), S.service("DamageService")
		local level, placer = S.service("LevelService"), S.service("ItemPlacer")
		local new = pcall(S.lib, "Config/HardnessConfig") and director:getDifficultyProfile().supplies ~= nil
		local names = if new then { "Easy", "Medium", "Hard", "Devil" } else { "Normal" }

		local clients = S.round({ map = "Zombieville", players = 2 })
		S.ready(clients)
		S.till(function()
			return S.attr("FL_WavePhase") == "Active"
		end, 90, "the first wave")
		S.wait(1)
		-- From here on only this scenario speaks to the Director.
		local round = S.service("RoundService")
		round._step = function() end
		director._tick = function() end
		infected:despawnAll()

		local got: { [string]: number } = {}
		local function say(difficulty: string, name: string, value: number)
			got[difficulty .. " " .. name] = value
			if listed and (difficulty == "Medium" or difficulty == "Normal") then
				print(string.format("N %s %.10g", name, value))
			end
		end

		-- The moods stand still, so that two runs can be compared.
		local moods = S.service("DirectorTemperament")
		function moods:getPopulationScale()
			return 1
		end
		moods.getSpawnRateScale, moods.getSpecialIntervalScale =
			moods.getPopulationScale, moods.getPopulationScale
		function moods:shouldFlank()
			return false
		end
		local form = S.module("Round/TeamForm")
		S.log(
			"the team's form is %s, and of its specials %s",
			tostring(form.now()),
			tostring(form.special("Health"))
		)

		local headcount = 1
		function survivors:getRosterCount()
			return headcount
		end
		local queued = 0
		local enqueue, count = director._enqueue, director._queuedCount
		local survivor = clients[1].player
		local PA = S.lib("Net/Attributes").Player

		local function hit(attacker: any?, own: boolean?): number
			local body = survivor.Character
			local root = body.HumanoidRootPart
			local before = { survivor:GetAttribute(PA.Health), survivor:GetAttribute(PA.TempHealth) or 0 }
			damage:applyDamage(
				body,
				20,
				Types.newDamageContext({
					attacker = if own then survivor else nil,
					attackerModel = attacker,
					damageType = if own then "Explosive" else "Special",
					region = "Torso",
					hitPosition = root.Position,
					hitNormal = vector.create(0, 0, 1),
					direction = vector.create(0, 0, -1),
					distance = 3,
				})
			)
			local lost = before[1]
				+ before[2]
				- survivor:GetAttribute(PA.Health)
				- (survivor:GetAttribute(PA.TempHealth) or 0)
			survivors:heal(survivor, 100)
			return lost
		end

		for _, name in names do
			director:setDifficulty(name)
			S.expect(
				S.attr("FL_Difficulty") == name,
				"the attribute says %s and not %s",
				tostring(S.attr("FL_Difficulty")),
				name
			)
			S.wait(2.1) -- (79z kept what a hit costs for two seconds)

			-- ── the Director ──
			director._enqueue = function()
				queued += 1
				return true
			end
			director._queuedCount = function()
				return queued
			end
			for players = 1, 8 do
				headcount = players
				local crew = Modes.headcountRow(players)
				for _, wave in Modes.Waves do
					director:setActive(true)
					director:setWaveBudget({
						populationScale = wave.populationScale * crew.population,
						spawnRateScale = wave.spawnRateScale * crew.spawnRate,
						maxSpecialsAlive = if wave.maxSpecialsAlive > 0
							then math.max(1, math.floor(wave.maxSpecialsAlive * crew.specials + 0.5))
							else 0,
						specialInterval = wave.specialInterval / crew.specialPace,
						waveIndex = wave.index,
						isBreather = false,
						headcount = players,
					})
					director._pressure = 1
					local at = string.format("%dp w%d", players, wave.index)
					for _, state in { "Relax", "BuildUp", "SustainPeak", "PeakFade" } do
						director._state = state
						say(name, at .. " target " .. state, director:_populationTarget())
					end
					say(name, at .. " specials at once", director:getWaveBudget().maxSpecialsAlive)
					say(
						name,
						at .. " special wait",
						director:_specialIntervalMultiplier() * director:getWaveBudget().specialInterval
					)
					director:beginShape(wave.duration, wave.shape, false, 1)
					local shape = director:getShape()
					say(
						name,
						at .. " special wait in its shape",
						director:_specialIntervalMultiplier() * director:getWaveBudget().specialInterval
					)
					say(name, at .. " walls", shape.walls)
					local now = director:_now()
					shape.step, shape.at = "Warn", now - 100
					WaveShape.step(director, shape, now)
					say(name, at .. " a wall", shape.due)
					-- And how many of it may be up at once: all the queue takes of a wall without an end.
					shape.due, queued = 1000, 0
					for _ = 1, 100 do
						WaveShape.send(director, shape, now)
					end
					say(name, at .. " up at once", queued)
					queued = 0
					director._shape = nil
				end
				local panic = director._panic
				panic.active, panic.wavesLeft, panic.nextWaveAt, panic.endsAt =
					true, 1, 0, director:_now() + 60
				panic.position, panic.toldAt, queued = vector.zero, 1, 0
				director:_updatePanic(director:_now())
				say(name, players .. "p a panic's wave", queued)
				queued, panic.active = 0, false
			end
			director._enqueue, director._queuedCount = enqueue, count

			-- ── health ──
			for players = 1, 8 do
				headcount = players
				for _, kind in
					{
						"Common",
						"Hunter",
						"Jockey",
						"Charger",
						"Tongue",
						"Boomer",
						"Spitter",
						"Witch",
						"Tank",
						"Metallic",
						"BacteriaMonster",
					}
				do
					for _, tier in { "", "Apex", "Harbinger" } do
						if tier ~= "" and kind ~= "Tank" and kind ~= "BacteriaMonster" then
							continue
						end
						local model = infected:spawn(
							kind,
							vector.create(900, 20, 900),
							nil,
							if tier ~= "" then tier else nil
						)
						if not S.expect(model, "no %s", kind) then
							continue
						end
						if kind ~= "Common" then
							say(
								name,
								string.format("%dp %s%s health", players, tier, kind),
								model.Humanoid.MaxHealth
							)
						end
						infected:despawnAll()
					end
				end
			end
			headcount = 2

			-- ── what a hit costs ──
			local hunter = infected:spawn("Hunter", vector.create(900, 20, 900))
			say(name, "a hit of 20 from a Hunter", hit(hunter))
			say(name, "20 from the world", hit(nil))
			say(name, "20 from his own blast", hit(nil, true))
			survivor:SetAttribute(PA.Difficulty, "RELAXED")
			say(name, "a hit of 20 at PERSONAL DIFFICULTY RELAXED", hit(hunter))
			survivor:SetAttribute(PA.Difficulty, "NORMAL")
			infected:despawnAll()

			-- ── what lies about ──
			local laid, least = 0, math.huge
			for _ = 1, 150 do
				placer:clearPlaced()
				local report = {}
				level:restockItems(report)
				local now = 0
				for _, row in report.sections do
					now += row.placed or 0
				end
				laid += now
				least = math.min(least, now)
			end
			placer:clearPlaced()
			got[name .. " supplies"] = laid / 150
			S.log("%s: a restock lays out %.2f on average, and never fewer than %d", name, laid / 150, least)
			S.expect(least >= 1, "%s has a restock with nothing in it", name)
		end
		if not new then
			return
		end

		-- ── each row does what it says ──
		local Hard = S.lib("Config/HardnessConfig")
		local medium = "Medium "
		for _, row in Hard.List do
			local own = row.id .. " "
			local function ratio(name: string): number
				return got[own .. name] / got[medium .. name]
			end
			local function near(name: string, wanted: number, slack: number)
				S.expect(
					math.abs(ratio(name) - wanted) <= slack,
					"%s, %s: %.3f of MEDIUM's, and the row says %.3f",
					row.id,
					name,
					ratio(name),
					wanted
				)
			end
			near("4p w10 target SustainPeak", row.populationScale, 0.03)
			near("4p w10 a wall", row.populationScale, 0.03)
			near("4p a panic's wave", row.populationScale, 0.05)
			near("4p w9 special wait", row.specialInterval, 1e-6)
			near("4p w9 special wait in its shape", row.specialInterval, 1e-6)
			for _, kind in { "Hunter", "Jockey", "Charger", "Tongue", "Boomer", "Spitter" } do
				near("3p " .. kind .. " health", row.specialHealth, 0.01)
			end
			for _, kind in { "Witch", "Tank", "ApexTank", "HarbingerTank", "Metallic", "BacteriaMonster" } do
				near("3p " .. kind .. " health", row.bossHealth, 0.01)
			end
			near("a hit of 20 from a Hunter", row.infectedDamage, 0.03)
			near("20 from the world", row.infectedDamage, 0.03)
			near("20 from his own blast", row.friendlyFire / Hard.get("Medium").friendlyFire, 0.03)
			S.expect(
				math.abs(ratio("supplies") - row.supplies) <= 0.08,
				"%s: supplies %.2f, and the row says %.2f",
				row.id,
				ratio("supplies"),
				row.supplies
			)
			local eased = got[own .. "a hit of 20 at PERSONAL DIFFICULTY RELAXED"]
				/ got[own .. "a hit of 20 from a Hunter"]
			S.expect(
				math.abs(eased - (if Hard.NoPersonal[row.id] then 1 else 0.45)) < 0.03,
				"%s: PERSONAL DIFFICULTY leaves %.2f of a hit",
				row.id,
				eased
			)
			-- Somebody alone: one special at a time in any wave, and at most three more Commons at once than on EASY.
			for _, wave in Modes.Waves do
				S.expect(
					got[own .. "1p w" .. wave.index .. " specials at once"] <= 1,
					"%s: two specials for one player in wave %d",
					row.id,
					wave.index
				)
			end
			S.log(
				"%s alone in wave 10: %d up at once, a wall of %d, a special after %.0f s; a team of four: %d, %d, %.0f s",
				row.id,
				got[own .. "1p w10 up at once"],
				got[own .. "1p w10 a wall"],
				got[own .. "1p w10 special wait in its shape"],
				got[own .. "4p w10 up at once"],
				got[own .. "4p w10 a wall"],
				got[own .. "4p w10 special wait in its shape"]
			)
		end
		S.expect(
			not director:setDifficulty("God") and director:getDifficulty() == "Devil",
			"the Director takes a difficulty that does not exist"
		)
	end,
}
