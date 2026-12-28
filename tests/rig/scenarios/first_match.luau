--[[
	first_match — the first match pays, once in a life and never to somebody who has rounds; the first one of a day
	pays a little, won or lost; and the fuller book counts what it says.

	Everything through the whole server, with the profiles looked at as they lie in the store: the $750 and the round
	they are for go out in the same write, whichever of them is looked at.
]]

local STORE = "FL_Profiles_v1"
local NEW = { "wavesSurvived", "longestRound", "bestCampaignWave", "rivalRounds", "rivalWins" }

return {
	seconds = 6000,
	run = function(S)
		local clock = S.G.core.S
		local GA = S.lib("Net/Attributes").Game
		local Economy, Progression = S.lib("Config/EconomyConfig"), S.lib("Config/ProgressionConfig")
		local Boards = S.lib("Config/LeaderboardConfig")
		local checks = S.use("checks")
		local FIRST = Economy.FirstMatchPay
		local BASE, WAVE = Economy.DefeatBonus, Economy.WaveBonus
		S.expect(FIRST == 750, "the first match pays %s", tostring(FIRST))

		local function profiles(): any
			return S.service("ProfileService")
		end
		local function stored(c: any): any
			return S.E.peek(STORE, "player_" .. c.userId) or {}
		end
		local function book(c: any): any
			return profiles():getLifetime(c.player)
		end
		local function ready(c: any, seconds: number?)
			S.till(function()
				return profiles():isReady(c.player)
			end, seconds or 30, c.name .. " has a profile")
			S.wait(1)
		end

		-- What each of them was told of a round's end, and every state their profile was in in the store.
		local pays, cards, torn = {}, {}, {}
		local function listen(c: any)
			c.on("RoundPayout", function(payload)
				pays[c.name] = payload
			end)
			c.on("ProgressionAwarded", function(payload)
				if payload.kind == "Round" then
					cards[c.name] = payload
				end
			end)
		end
		local function bonus(c: any, id: string): number?
			for _, each in cards[c.name] and cards[c.name].bonuses or {} do
				if each.id == id then
					return each.xp
				end
			end
			return nil
		end

		-- A round up to its `wave`th wave, and then the team is gone.
		local function play(options: any, wave: number, outcome: string, during: (() -> ())?)
			table.clear(pays)
			table.clear(cards)
			local clients = S.round(options)
			local stop = checks.help(clients)
			for _, c in clients do
				c.fight({ home = c.root().Position, sway = 1 })
			end
			S.ready(clients)
			S.till(function()
				return S.attr(GA.RoundState) == "InProgress" and (S.attr(GA.WaveIndex) or 0) >= wave
			end, 700, "wave " .. wave)
			if during then
				during()
			end
			S.wait(5)
			local before = {}
			for _, c in clients do
				before[c.name] = profiles():getDollars(c.player)
			end
			S.service("RoundService"):endRound(outcome)
			-- Every frame of the seconds in which it is written down.
			for _ = 1, 60 do
				S.wait(0)
				for _, c in clients do
					local row = stored(c)
					local money = (row.dollars or 0) >= before[c.name] + FIRST
					if
						money
						and ((row.lifetime or {}).rounds or 0) == 0
						and pays[c.name]
						and pays[c.name].first
					then
						torn[c.name] = true
					end
				end
			end
			S.wait(2)
			stop()
			for _, c in clients do
				if not c.gone then
					c.rest()
				end
			end
			return clients
		end

		local function same(options: any, clients: { any }): any
			options.clients = clients
			return options
		end

		-- ── a new player, one with rounds, one of 80a's without the new counters, and one who walks out ──
		local old = Boards.blankLifetime()
		for _, key in NEW do
			old[key] = nil
		end
		old.rounds, old.kills, old.bestWave = 7, 900, 6
		S.E.poke(STORE, "player_7001", { version = 1, dollars = 5000, lifetime = old, tourPaid = true })
		local ana = S.join("Ana")
		local ben = S.join("Ben", { userId = 7001 })
		local cat = S.join("Cat")
		for _, c in { ana, ben, cat } do
			ready(c)
			listen(c)
		end
		for _, key in NEW do
			S.expect(book(ben)[key] == 0, "an 80a profile says %s for %s", tostring(book(ben)[key]), key)
		end
		S.expect(book(ben).rounds == 7 and book(ben).bestWave == 6, "an 80a profile lost something")

		play(same({ map = "Clinton", difficulty = "Medium" }, { ana, ben, cat }), 3, "TeamWipe", function()
			cat.fire("LeaveMatch")
		end)
		S.expect(
			pays.Ana and pays.Ana.first == FIRST,
			"Ana's first match paid %s",
			tostring(pays.Ana and pays.Ana.first)
		)
		-- Whoever got somebody off a friend, or up, has had the reward for that on top.
		local function isPay(got: any, base: number): boolean
			local more = (tonumber(got) or -1) - base
			return more >= 0 and more % Economy.RescueReward == 0
		end
		S.expect(isPay(pays.Ana.bonus, BASE + 3 * WAVE + FIRST), "her bonus is %s", tostring(pays.Ana.bonus))
		S.expect(bonus(ana, "firstmatch") == Progression.FirstMatch.xp, "no FIRST MATCH on her card")
		S.expect(
			#cards.Ana.quests == 0 or not table.find(cards.Ana.quests, "firstmatch"),
			"it is counted as an order too"
		)
		S.expect(
			pays.Ben and pays.Ben.first == nil and isPay(pays.Ben.bonus, BASE + 3 * WAVE),
			"Ben has rounds and got %s",
			tostring(pays.Ben and pays.Ben.bonus)
		)
		S.expect(bonus(ben, "firstmatch") ~= nil, "Ben has no FIRST MATCH of the day")
		S.expect(
			pays.Cat == nil and cards.Cat == nil and book(cat).rounds == 0,
			"Cat walked out and was paid"
		)
		S.expect(
			book(ana).rounds == 1 and stored(ana).lifetime.rounds == 1,
			"Ana's round is not in the store"
		)
		-- (What still burns after the end is paid too, and written down with the next save.)
		S.expect(
			stored(ana).dollars >= Economy.StartingDollars + pays.Ana.total,
			"nor her money: $%s in the store",
			tostring(stored(ana).dollars)
		)
		S.expect(
			book(ana).wavesSurvived == 2,
			"Ana died in wave 3 and has lived through %d",
			book(ana).wavesSurvived
		)
		S.expect(
			math.abs(book(ana).longestRound - S.service("RoundService").lasted) < 1,
			"and was in it %d s of %.1f",
			book(ana).longestRound,
			S.service("RoundService").lasted
		)
		S.expect(
			book(ana).bestCampaignWave == 0 and book(ana).rivalRounds == 0,
			"Classic counted as something else"
		)
		S.expect(
			profiles():getQuests(ana.player).firstmatch == 1,
			"the day's first match is not written down"
		)

		-- The second one the same day pays neither; Cat's first whole one pays both.
		play(same({ difficulty = "Medium" }, { ana, ben, cat }), 1, "Victory")
		S.expect(
			pays.Ana.first == nil and pays.Ana.bonus == Economy.VictoryBonus + WAVE,
			"the second match paid %s",
			tostring(pays.Ana.bonus)
		)
		S.expect(
			bonus(ana, "firstmatch") == nil and bonus(ana, "firstwin") ~= nil,
			"the second match of the day is a first one"
		)
		S.expect(
			pays.Cat.first == FIRST and bonus(cat, "firstmatch") ~= nil and bonus(cat, "firstwin") ~= nil,
			"Cat's first whole match paid %s",
			tostring(pays.Cat.first)
		)
		S.expect(
			cards.Cat.bonuses[1].id == "firstwin" and cards.Cat.bonuses[2].id == "firstmatch",
			"the win is not said first"
		)
		S.expect(
			book(ana).wavesSurvived == 3,
			"a won first wave is lived through: %d",
			book(ana).wavesSurvived
		)

		-- The next day: the little one again, and never the big one.
		clock.epoch += 86400
		play(same({ difficulty = "Medium" }, { ana, cat }), 1, "TeamWipe")
		S.expect(pays.Ana.first == nil and pays.Cat.first == nil, "the $750 came twice")
		S.expect(
			bonus(ana, "firstmatch") ~= nil and bonus(cat, "firstmatch") ~= nil,
			"no first match on the next day"
		)

		-- ── EVERY MAN FOR THEMSELVES: two counts of its own, and nothing else in the book ──
		local dan = S.join("Dan")
		ready(dan)
		listen(dan)
		clock.epoch += 86400
		local before = table.clone(book(ana))
		local calls = #S.E.dataCalls
		play(same({ mode = "EveryMan" }, { ana, cat, dan }), 1, "Victory")
		S.expect(pays.Dan and pays.Dan.first == nil, "EVERY MAN paid a first match")
		S.expect(bonus(dan, "firstmatch") ~= nil, "and none of the day")
		S.expect(book(ana).rivalRounds == 1 and book(dan).rivalRounds == 1, "the matches are not counted")
		local after = table.clone(book(ana))
		after.rivalRounds, after.rivalWins = 0, 0
		for key, value in before do
			S.expect(
				after[key] == value,
				"EVERY MAN moved %s from %d to %s",
				key,
				value,
				tostring(after[key])
			)
		end
		for index = calls + 1, #S.E.dataCalls do
			local call = S.E.dataCalls[index]
			S.expect(
				string.find(call.store, "^" .. Boards.StorePrefix .. "_v") == nil or call.call ~= "SetAsync",
				"a board heard of it: %s",
				call.store
			)
		end
		-- A round that is over before its first wave is on nobody's record, and pays no first match.
		table.clear(pays)
		S.round({ difficulty = "Medium", clients = { dan, ana } })
		S.till(function()
			return S.attr(GA.RoundState) == "Starting" and S.service("SurvivorService"):isAlive(dan.player)
		end, 60, "the round is got ready for")
		S.wait(2)
		S.log("%s, wave %d", tostring(S.attr(GA.RoundState)), S.attr(GA.WaveIndex) or 0)
		S.service("RoundService"):endRound("TeamWipe")
		S.wait(3)
		S.log(
			"a round without a wave: %d of %d waves",
			S.attr(GA.WaveIndex) or 0,
			pays.Dan and pays.Dan.waves or -1
		)
		S.expect(
			not (pays.Dan and pays.Dan.first) and book(dan).rounds == 0,
			"a round without a wave was a first match"
		)
		-- And Dan's first round with a team is still his first.
		play(same({ difficulty = "Medium" }, { dan, ana }), 1, "TeamWipe")
		S.expect(
			pays.Dan.first == FIRST and book(dan).rounds == 1,
			"after EVERY MAN his first match paid %s",
			tostring(pays.Dan.first)
		)

		for name in torn do
			S.expect(false, "%s's money was in the store without the round it is for", name)
		end

		-- ── on another server it is still paid, and a match of two halves pays it once ──
		for _, c in { ben, cat, dan } do
			S.leave(c)
		end
		S.restart()
		clock.epoch += 86400
		local eve, fox, gus
		ana, eve, fox, gus = S.join("Ana"), S.join("Eve"), S.join("Fox"), S.join("Gus")
		for _, c in { ana, eve, fox, gus } do
			ready(c)
			listen(c)
		end
		S.expect(book(ana).rounds == 4, "Ana has %d rounds on the next server", book(ana).rounds)
		local halves = 0
		eve.on("RoundPayout", function(payload)
			halves += if payload.first then 1 else 0
		end)
		local all = same({ mode = "Versus" }, { ana, eve, fox, gus })
		S.round(all)
		local versus, round = S.service("VersusService"), S.service("RoundService")
		for half = 1, 2 do
			S.till(function()
				return round:isRunning() and versus:getHalf() == half
			end, 120, "half " .. half)
			S.ready(all.clients)
			S.till(function()
				return round:getWaveIndex() >= 1 and S.attr(GA.RoundState) == "InProgress"
			end, 200, "the first wave of half " .. half)
			S.wait(3)
			round:endRound("TeamWipe")
			S.wait(2)
			S.expect(pays.Ana and pays.Ana.first == nil, "Ana was paid a first match again")
		end
		S.expect(halves == 1, "a match of two halves paid the first one %d times", halves)
		S.expect(
			book(eve).wavesSurvived == 0 and book(eve).longestRound == 0,
			"VERSUS is in the waves survived"
		)
	end,
}
