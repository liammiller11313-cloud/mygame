--[[
	stages_parts — the six parts of a Classic round (Round/StageService), with waves of a few seconds: each part's name
	on the card of its first wave and on no other, each break's line once, five payments for everybody who is not dead
	and none for whoever is, supplies for certain at the end of a part, the XP in the round's pay, the team's line of
	jobs, and none of all that in Versus, in Campaign or with the switch off.
]]

return {
	seconds = 1200,
	run = function(S)
		local GameModeConfig = S.lib("Config/GameModeConfig")
		local ClassicConfig = S.lib("Config/ClassicConfig")
		local Progression = S.lib("Config/ProgressionConfig")
		local Attributes = S.lib("Net/Attributes")
		local GA = Attributes.Game
		for _, wave in GameModeConfig.Waves do
			wave.duration = 5
			wave.breather = if wave.breather > 0 then 7 else 0
			wave.itemDropChance = 0
			wave.bosses = {}
			wave.witchChance = 0
		end
		local survivors = S.service("SurvivorService")
		survivors.damage = function() end
		-- A third job of the radio's, whose service is somebody else's.
		local jobs = S.service("JobService")
		jobs.tally = function()
			return { done = 2, asked = 3 }
		end
		local level = S.service("LevelService")
		local restocks, restock = 0, level.restockItems
		level.restockItems = function(self)
			restocks += 1
			return restock(self)
		end

		local clients = S.round({ map = "Zombieville", players = 2 })
		local ana, ben = clients[1], clients[2]
		local cards, breaks, said = {}, {}, {}
		ana.on("WaveChanged", function(payload)
			if payload.isBreather then
				breaks[payload.index] = true
				S.expect(payload.stage == nil, "a break carries no part")
			else
				cards[payload.index] = payload.stage or ""
			end
		end)
		ana.on("Subtitle", function(payload)
			said[payload.text] = (said[payload.text] or 0) + 1
		end)
		S.expect(S.attr(GA.Stage) == 1, "the preparation is part 1 (%s)", tostring(S.attr(GA.Stage)))
		S.ready(clients)
		restocks = 0
		local stats = S.service("StatsService")
		local function stages(c)
			local row = stats:snapshot()[c.name]
			return row and row.stages or 0
		end

		-- Ben is dead as the second part ends, and is paid for the four others.
		S.till(function()
			return S.attr(GA.WaveIndex) == 6 and S.attr(GA.WavePhase) == "Active"
		end, 120, "wave 6")
		S.expect(stages(ben) == 1, "one part is behind them (%d)", stages(ben))
		S.expect(S.attr(GA.Stage) == 2, "wave 6 is part 2 (%s)", tostring(S.attr(GA.Stage)))
		local getState = survivors.getState
		survivors.getState = function(self, player)
			return if player == ben.player then "Dead" else getState(self, player)
		end
		S.till(function()
			return S.attr(GA.WavePhase) == "Breather"
		end, 20, "the break after wave 6")
		S.wait(0.2)
		survivors.getState = getState
		S.expect(stages(ana) == 2 and stages(ben) == 1, "paid %d and %d", stages(ana), stages(ben))
		S.expect(S.attr(GA.Stage) == 2, "the break still belongs to it (%s)", tostring(S.attr(GA.Stage)))
		S.wait(1)
		S.expect(restocks == 2, "two parts, two restocks (%d)", restocks)

		S.till(function()
			return ana.last.RoundEnded ~= nil
		end, 260, "the round ends")
		local ended = ana.last.RoundEnded[1]
		S.expect(ended.outcome == "Victory", "it ended as %s", tostring(ended.outcome))
		S.expect(restocks == 5, "five parts, five restocks (%d)", restocks)
		S.expect(
			ended.scores[ana.name].stages == 5 and ended.scores[ben.name].stages == 4,
			"%s and %s parts",
			tostring(ended.scores[ana.name].stages),
			tostring(ended.scores[ben.name].stages)
		)
		S.expect(ended.jobs and ended.jobs.done == 2 and ended.jobs.asked == 3, "the jobs go with it")
		for wave = 1, 15 do
			local stage = ClassicConfig.Stages.List[ClassicConfig.stageOf(wave)]
			local wanted = if stage.from == wave then stage.name else ""
			S.expect(cards[wave] == wanted, "wave %d's card says %q", wave, tostring(cards[wave]))
			if wave < 15 then
				S.expect(breaks[wave] == true, "there is a break after wave %d", wave)
				local tease, found = ClassicConfig.Stages.Tease[wave + 1], 0
				for text, count in said do
					if string.find(text, tease, 1, true) then
						found += count
						S.expect(
							(string.find(text, "is over. +30 XP.", 1, true) ~= nil) == (stage.to == wave),
							"after wave %d: %s",
							wave,
							text
						)
					end
				end
				S.expect(found == 1, "%q was said %d times", tease, found)
			end
		end
		S.expect(
			said["Final stretch is over. +30 XP. This is the last one. Hold on."] == 1,
			"the last break's line"
		)

		-- In the pay, and as much of it as was promised.
		local row = table.clone(ended.scores[ana.name])
		local with = Progression.fieldXp(row, 15)
		row.stages = nil
		S.expect(with - Progression.fieldXp(row, 15) == 150, "five parts are 150 XP")
		S.till(function()
			return ana.last.ProgressionAwarded ~= nil
		end, 10, "the award")
		S.expect(
			ana.last.ProgressionAwarded[1].xp >= with + Progression.Xp.Victory,
			"it is paid with the round"
		)
		S.wait(1)
		S.expect(S.attr(GA.Stage) == 0, "no part after the round (%s)", tostring(S.attr(GA.Stage)))
		S.till(function()
			return S.attr(GA.RoundState) == "Lobby"
		end, 90, "the lobby")

		-- Elsewhere, and switched off: not a word.
		local service = S.service("StageService")
		for _, mode in { "Versus", "Campaign", "EveryMan" } do
			S.attr("FL_Mode", mode)
			S.expect(service:starts(4) == nil and not service:isEnd(3), "%s has no parts", mode)
			S.expect(service:finish(3, 8) == nil, "%s says nothing of them", mode)
		end
		S.attr("FL_Mode", "Classic")
		S.expect(service:starts(4) == "ESCALATION" and service:isEnd(3), "Classic has")
		ClassicConfig.Enabled = false
		S.expect(service:starts(4) == nil and not service:isEnd(3), "and not with the switch off")
		S.expect(service:finish(3, 8) == nil, "nothing is said with the switch off")
		ClassicConfig.Enabled = true
	end,
}
