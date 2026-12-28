--[[
	alone_orders — the orders that ask for teammates to be got back on their feet, played by somebody who has none:
	every two waves alone count as one (ProgressionConfig.deltaAlone), and with a friend beside them no wave does.

	The day is put on to one that has REVIVE 4 and whose week has its bigger sister. `players=2` plays it with a friend
	from the start, `late=5` lets one in in that wave. `leave=6` ends it in that wave.
]]

return {
	seconds = 1500,
	run = function(S)
		local Progression = S.lib("Config/ProgressionConfig")
		local clock = S.G.core.S
		local function has(set, id)
			for _, quest in set do
				if quest.id == id then
					return quest
				end
			end
			return nil
		end
		local daily, weekly
		for _ = 1, 400 do
			daily = has(
				Progression.questsForDay(math.floor((clock.epoch + clock.now) / Progression.QuestPeriod)),
				"revive4"
			)
			weekly =
				has(Progression.questsForWeek(Progression.weekOf((clock.epoch + clock.now))), "weekrevive10")
			if daily and weekly then
				break
			end
			clock.epoch += Progression.QuestPeriod
		end
		S.expect(daily ~= nil and weekly ~= nil, "no day has both of them")

		local players, late, leave = S.opt("players", 1), S.opt("late", 99), S.opt("leave", 99)
		local clients = S.round({ map = S.opt("map", "Zombieville"), players = players })
		local me = clients[1]
		local survivors, profiles = S.service("SurvivorService"), S.service("ProfileService")
		local round = S.service("RoundService")
		local before = profiles:getScrip(me.player)
		local paid
		me.on("ProgressionAwarded", function(award)
			paid = award
		end)
		S.ready(clients)
		S.till(function()
			return S.attr("FL_WavePhase") == "Active"
		end, 90, "wave 1")

		local bea
		local last = 0
		while S.attr("FL_WaveIndex") < 9 or S.attr("FL_WavePhase") ~= "Active" do
			S.wait(0.25)
			local wave = S.attr("FL_WaveIndex")
			if wave >= late and not bea then
				bea = S.join("Bea")
				survivors:setSpawnCFrame(bea.player, me.root().CFrame)
				survivors:spawnSurvivor(bea.player)
				table.insert(clients, bea)
			end
			for _, c in clients do
				local state = c.state()
				if state == "Incapacitated" or state == "LedgeHanging" then
					survivors:revive(c.player, nil)
				elseif state == "Healthy" or state == "Hurt" then
					survivors:heal(c.player, 60, false, nil)
				elseif state == "Dead" then
					survivors:spawnSurvivor(c.player)
				end
			end
			if wave ~= last then
				last = wave
				local alone = if players > 1 then 0 else math.min(wave, late)
				S.wait(0.1)
				if wave ~= late then
					S.expect(
						me.get("Player", "AloneWave") == alone,
						"wave %d: %s alone",
						wave,
						tostring(me.get("Player", "AloneWave"))
					)
				end
			end
			if wave >= leave then
				break
			end
		end
		S.expect(
			profiles:getQuests(me.player).revive4 == nil or profiles:getQuests(me.player).revive4 == 0,
			"it is paid before the end"
		)
		round:endRound("TeamWipe")
		S.wait(3)

		local alone = if players > 1 then 0 else math.min(last, late)
		local daysDone, weeksDone = profiles:getQuests(me.player), profiles:getWeekly(me.player)
		S.log(
			"%d waves alone: the day's says %s, the week's %s",
			alone,
			tostring(daysDone.revive4),
			tostring(weeksDone.weekrevive10)
		)
		S.expect(
			(daysDone.revive4 or 0) == math.min(alone // 2, 4),
			"the day's order is at %s",
			tostring(daysDone.revive4)
		)
		S.expect(
			(weeksDone.weekrevive10 or 0) == math.min(alone // 2, 10),
			"the week's order is at %s",
			tostring(weeksDone.weekrevive10)
		)
		local named = 0
		for _, id in if paid then paid.quests or paid.finished or {} else {} do
			named += if id == "revive4" or (type(id) == "table" and id.id == "revive4") then 1 else 0
		end
		S.expect(named == if alone >= 8 then 1 else 0, "the award names it %d times", named)
		local got = profiles:getScrip(me.player) - before
		S.log("%d Scrip for the round, %d of them for this order", got, if alone >= 8 then daily.scrip else 0)

		-- The next round begins at nothing, and a finished order is not paid again.
		if players == 1 and late == 99 and leave == 99 then
			local after = profiles:getQuests(me.player).revive4
			S.till(function()
				local state = S.attr("FL_RoundState")
				return state ~= "Starting" and state ~= "InProgress" and state ~= "TeamWipe"
			end, 90, "the lobby")
			S.round({ clients = clients, map = "Clinton" })
			S.wait(1)
			S.expect(
				me.get("Player", "AloneWave") == 0,
				"the next round begins with %s waves",
				tostring(me.get("Player", "AloneWave"))
			)
			S.expect(profiles:getQuests(me.player).revive4 == after, "the order moved between two rounds")
		end
	end,
}
