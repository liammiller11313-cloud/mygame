--[[
	first_book — the waves lived through and the longest time held out, for everybody a round has: who was there from the
	start, who came late, who lost the connection and came back, who was out for good before the end, and who walked out.
	Then the furthest wave of a Campaign, counted by the waves that were fought.
]]

return {
	seconds = 4000,
	run = function(S)
		local GA = S.lib("Net/Attributes").Game
		local checks = S.use("checks")
		local survivors, round = S.service("SurvivorService"), S.service("RoundService")
		local profiles = S.service("ProfileService")
		local function comes(name: string, id: number?): any
			local c = S.join(name, { userId = id })
			S.till(function()
				return profiles:isReady(c.player)
			end, 30, name .. " has a profile")
			return c
		end
		local function wave(index: number)
			S.till(function()
				return S.attr(GA.RoundState) == "InProgress" and (S.attr(GA.WaveIndex) or 0) >= index
			end, 300, "wave " .. index)
			S.wait(10)
		end
		local function near(c: any, seconds: number, what: string)
			local kept = profiles:getLifetime(c.player).longestRound
			S.expect(
				math.abs(kept - seconds) <= 2,
				"%s: %d s in the book, and it was %.1f",
				what,
				kept,
				seconds
			)
		end
		local function waves(c: any, count: number, what: string)
			local kept = profiles:getLifetime(c.player).wavesSurvived
			S.expect(kept == count, "%s: %d waves in the book, and it was %d", what, kept, count)
		end

		local ana, ben, cat, dan = comes("Ana"), comes("Ben", 8101), comes("Cat"), comes("Dan")
		local team = { ana, ben, dan }
		local clients = S.round({ map = "Clinton", clients = { ana, ben, cat, dan }, difficulty = "Easy" })
		for _, c in clients do
			c.fight({ home = c.root().Position, sway = 1 })
		end
		local stop = checks.help(team)
		S.ready(clients)

		-- Cat is out for good in wave 2: one wave, and the seconds until then.
		wave(2)
		local spent = 0
		for _ = 1, 6 do
			if survivors:isEliminated(cat.player) then
				break
			end
			if not survivors:isAlive(cat.player) then
				survivors:defibrillate(cat.player, ana.player)
				S.wait(1)
			end
			survivors:kill(cat.player, {})
			spent = round:getElapsed()
			S.wait(1)
		end
		S.expect(survivors:isEliminated(cat.player), "Cat is still in it")

		-- Ben's connection drops in wave 2 and he is back in wave 3; Dan walks out.
		local before = round:getElapsed()
		S.leave(ben)
		wave(3)
		dan.fire("LeaveMatch")
		local back = round:getElapsed()
		ben = comes("Ben", 8101)
		if not survivors:isAlive(ben.player) then
			survivors:spawnSurvivor(ben.player)
		end
		S.wait(3)
		table.insert(team, ben)

		-- Eve is new in wave 4.
		wave(4)
		local eve = comes("Eve")
		if not survivors:isAlive(eve.player) then
			survivors:spawnSurvivor(eve.player)
		end
		S.wait(2)
		local since = round:getElapsed()
		table.insert(team, eve)
		wave(5)
		round:endRound("TeamWipe")
		local all = round.lasted
		S.wait(3)
		stop()

		waves(ana, 4, "Ana, from the start to wave 5")
		near(ana, all, "Ana")
		waves(cat, 1, "Cat, out in wave 2")
		near(cat, spent, "Cat")
		-- One before he fell out, and the third and the fourth after it.
		waves(ben, 3, "Ben, gone for the end of wave 2")
		near(ben, before + (all - back), "Ben")
		waves(eve, 1, "Eve, from wave 4 on")
		near(eve, all - since, "Eve")
		waves(dan, 0, "Dan, who walked out")
		S.expect(profiles:getLifetime(dan.player).longestRound == 0, "Dan's time is in the book")
		S.expect(profiles:getLifetime(ana.player).bestCampaignWave == 0, "Classic is in the Campaign's row")
		local held = profiles:getLifetime(ana.player).longestRound

		-- ── a Campaign, and a shorter one than what is in the book ──
		for _, c in { ben, cat, dan, eve } do
			S.leave(c)
		end
		clients = S.round({ mode = "Campaign", clients = { ana }, difficulty = "Easy" })
		stop = checks.help(clients)
		S.ready(clients)
		S.till(function()
			return S.attr(GA.RoundState) == "InProgress" and round:getCampaignWave() >= 2
		end, 400, "the second wave of the Campaign")
		S.wait(2)
		local reached = round:getCampaignWave()
		round:endRound("TeamWipe")
		S.wait(3)
		stop()
		S.log("the Campaign's wave %d after %.0f s", reached, round.lasted)
		S.expect(
			profiles:getLifetime(ana.player).bestCampaignWave == reached,
			"the furthest Campaign wave is %d",
			profiles:getLifetime(ana.player).bestCampaignWave
		)
		waves(ana, 4 + reached - 1, "Ana after the Campaign")
		S.expect(
			profiles:getLifetime(ana.player).longestRound == math.max(held, math.floor(round.lasted)),
			"a shorter round took the place of the longest"
		)
	end,
}
