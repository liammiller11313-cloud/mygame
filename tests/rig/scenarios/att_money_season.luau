--[[
	att_money_season — THE LONG NIGHT begins and ends while people play: a start that lies ahead gives nothing, the
	round it begins in is the first that is paid, the round it ends in is not, and what was lit and not taken is theirs
	once, also for somebody who comes a day later.
]]

return {
	seconds = 4000,
	run = function(S)
		local clock = S.G.core.S
		local checks = S.use("checks")
		local GA = S.lib("Net/Attributes").Game
		local Season = S.lib("Config/SeasonConfig")
		local profiles, round = S.service("ProfileService"), S.service("RoundService")
		local starts = math.floor(clock.epoch) + 300
		Season.StartsAt = starts
		local function now(): number
			return clock.epoch + clock.now
		end
		local ana, ben = S.join("Ana"), S.join("Ben")
		local both = { ana, ben }
		S.till(function()
			return profiles:isReady(ana.player) and profiles:isReady(ben.player)
		end, 30, "profiles")
		local cards = { Ana = {}, Ben = {} }
		for _, c in both do
			c.on("ProgressionAwarded", function(payload)
				if payload.kind == "Round" then
					table.insert(cards[c.name], payload)
				end
			end)
		end
		local function play(untilThen: number?)
			S.round({ difficulty = "Medium", clients = both })
			S.ready(both)
			S.till(function()
				return S.attr(GA.RoundState) == "InProgress" and (S.attr(GA.WaveIndex) or 0) >= 1
			end, 300, "wave 1")
			for _, c in both do
				S.service("StatsService"):credit(c.player, "lights", 1)
			end
			local stop = checks.help(both)
			if untilThen then
				S.till(function()
					return now() > untilThen
				end, 400, "the hour")
			end
			S.expect(round:isRunning(), "the round is still on")
			stop()
			round:endRound("Victory")
			S.wait(4)
		end
		local function streets(c: any): any
			return profiles:getSeason(c.player)
		end

		-- Ahead.
		ana.fire("TakeGift", 1)
		S.wait(1)
		S.expect(ana.last.ProgressionSynced[1].season == nil, "a season that is still to come is shown")
		play()
		S.expect(now() < starts, "that took too long: %d", now() - starts)
		S.expect(
			#cards.Ana == 1 and (cards.Ana[1].season or { watts = 0 }).watts == 0,
			"watts before the season"
		)
		S.expect(streets(ana).watts == 0 and streets(ana).taken == 0, "and in the profile")

		-- It begins in this one.
		play(starts + 1)
		S.expect(#cards.Ana == 2 and cards.Ana[2].season ~= nil, "no watts in the round it began in")
		local watts = streets(ana).watts
		S.expect(watts > 0 and cards.Ana[2].season.watts == watts, "%d watts", watts)
		S.expect(ana.last.ProgressionSynced[1].season ~= nil, "nobody told her that it is on")
		ana.fire("TakeGift", 1)
		S.wait(1)
		S.expect(streets(ana).taken == 1, "the first lamp")

		-- And ends in this one.
		local ends = Season.endsAt()
		clock.epoch += ends - now() - 200
		play(ends + 1)
		S.expect(#cards.Ana == 3, "no card")
		S.expect(
			not cards.Ana[3].season or cards.Ana[3].season.watts == 0,
			"watts after the end: %s",
			tostring(cards.Ana[3].season and cards.Ana[3].season.watts)
		)
		S.wait(5)
		S.expect(ana.last.ProgressionSynced[1].season.endsAt == ends, "nobody told her that it is over")
		-- What was lit is theirs, once, however often anybody asks.
		local lit = Season.litBy(watts)
		local scrip = 0
		for lamp = 1, lit do
			local gift = Season.Lamps[lamp].gift
			scrip += if gift.kind == "Scrip" then gift.amount else 0
		end
		S.log("%d watts, %d lamps, %d Scrip under them", watts, lit, scrip)
		for _, c in both do
			local has = profiles:getScrip(c.player)
			for lamp = 1, 3 do
				c.fire("TakeGift", lamp)
				c.fire("BuyGift", lamp)
				S.wait(0.6)
			end
			S.expect(profiles:getScrip(c.player) == has, "%s had something after the end", c.name)
			S.expect(lit < 3 or profiles:hasOnBench(c.player, "Matchbox"), "%s has no matchbox", c.name)
			S.leave(c)
			S.wait(8)
			clock.epoch += 86400
			local again = S.join(c.name)
			S.till(function()
				return profiles:isReady(again.player)
			end, 30, "back")
			S.wait(2)
			S.expect(
				profiles:getScrip(again.player) - has <= 60,
				"%s has %d more a day later",
				c.name,
				profiles:getScrip(again.player) - has
			)
			S.expect(
				lit < 3 or profiles:hasOnBench(again.player, "Matchbox"),
				"%s has no matchbox now",
				c.name
			)
		end
	end,
}
