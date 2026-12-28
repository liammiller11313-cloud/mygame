--[[
	att_money_ledger — an evening of rounds in every mode, with a season on, and one book: what a profile holds after a
	round, less what it held before, has to be what the cards of that round said. Dollars against RoundPayout, XP and
	Scrip against ProgressionAwarded (its stamps and SmithLevel's Scrip with it), watts against the season's lines.
	Rounds that are lost, won, won while dead, joined late, left early, over before a wave, ended twice.
]]

return {
	seconds = 9000,
	run = function(S)
		local clock = S.G.core.S
		local GA = S.lib("Net/Attributes").Game
		local checks = S.use("checks")
		local Season = S.lib("Config/SeasonConfig")
		Season.StartsAt = math.floor(clock.epoch) - 2 * 86400
		local profiles = S.service("ProfileService")
		local round = S.service("RoundService")

		local cards: { [string]: any } = {}
		local function listen(c: any)
			cards[c.name] = { pays = {}, awards = {}, smith = 0 }
			c.on("RoundPayout", function(payload)
				table.insert(cards[c.name].pays, payload)
			end)
			c.on("ProgressionAwarded", function(payload)
				if payload.kind == "Round" then
					table.insert(cards[c.name].awards, payload)
				end
			end)
			c.on("SmithLevel", function(payload)
				cards[c.name].smith += payload.scrip or 0
			end)
		end
		local function holds(c: any): any
			return {
				dollars = profiles:getDollars(c.player),
				xp = profiles:getXp(c.player),
				scrip = profiles:getScrip(c.player),
				watts = profiles:getSeason(c.player).watts,
			}
		end
		local books = {}
		local function open(clients: any)
			for _, c in clients do
				cards[c.name].pays, cards[c.name].awards, cards[c.name].smith = {}, {}, 0
				books[c.name] = holds(c)
			end
		end
		--[[ `paid`: how many cards of each kind this one should have had. ]]
		local function close(what: string, c: any, paid: number)
			local before, after, said = books[c.name], holds(c), cards[c.name]
			S.expect(#said.pays == paid, "%s: %s had %d payouts, not %d", what, c.name, #said.pays, paid)
			S.expect(#said.awards == paid, "%s: %s had %d awards, not %d", what, c.name, #said.awards, paid)
			local dollars, xp, scrip, watts, bonuses = 0, 0, said.smith, 0, {}
			for _, card in said.pays do
				dollars += card.total
			end
			for _, card in said.awards do
				xp += card.xp
				scrip += card.scrip
				if card.season then
					scrip += card.season.scrip
					watts += card.season.watts
				end
				for _, bonus in card.bonuses do
					table.insert(bonuses, bonus.id)
				end
			end
			S.log(
				"%s, %s: $%d, %d XP, %d Scrip, %d watts (%s)",
				what,
				c.name,
				dollars,
				xp,
				scrip,
				watts,
				table.concat(bonuses, " ")
			)
			for name, value in { dollars = dollars, xp = xp, scrip = scrip, watts = watts } do
				S.expect(
					after[name] - before[name] == value,
					"%s: %s has %d %s more, and the cards said %d",
					what,
					c.name,
					after[name] - before[name],
					name,
					value
				)
			end
		end
		local function wave(index: number)
			S.till(function()
				return S.attr(GA.RoundState) == "InProgress" and (S.attr(GA.WaveIndex) or 0) >= index
			end, 700, "wave " .. index)
		end
		local function fight(clients: any): () -> ()
			local stop = checks.help(clients)
			for _, c in clients do
				c.fight({ home = c.root().Position, sway = 1 })
			end
			return function()
				stop()
				for _, c in clients do
					if not c.gone then
						c.rest()
					end
				end
			end
		end
		local function finish(outcome: string)
			round:endRound(outcome)
			round:endRound(outcome)
			S.wait(4)
		end

		local ana, ben, cat = S.join("Ana"), S.join("Ben"), S.join("Cat")
		for _, c in { ana, ben, cat } do
			S.till(function()
				return profiles:isReady(c.player)
			end, 30, c.name .. " has a profile")
			listen(c)
		end
		S.wait(1)

		-- The first of all, lost.
		local three = { ana, ben, cat }
		open(three)
		S.round({ map = "Clinton", difficulty = "Medium", clients = three })
		local stop = fight(three)
		S.ready(three)
		wave(3)
		S.wait(20)
		cat.fire("LeaveMatch")
		S.wait(1)
		stop()
		finish("TeamWipe")
		close("first, lost", ana, 1)
		close("first, lost", ben, 1)
		for name, value in { xp = 0, scrip = cards.Cat.smith, watts = 0 } do
			S.expect(
				holds(cat)[name] - books.Cat[name] == value,
				"Cat walked out and has %s %s",
				tostring(holds(cat)[name] - books.Cat[name]),
				name
			)
		end

		-- Won on HARD. Ben lies dead at the end of it, Dan has come in its second wave.
		local dan = S.join("Dan")
		S.till(function()
			return profiles:isReady(dan.player)
		end, 30, "Dan has a profile")
		listen(dan)
		open({ ana, ben, cat })
		S.round({ difficulty = "Hard", clients = { ana, ben, cat } })
		stop = fight({ ana, ben, cat })
		S.ready({ ana, ben, cat })
		wave(2)
		open({ dan })
		S.wait(10)
		stop()
		S.wait(2)
		S.service("SurvivorService"):kill(ben.player)
		S.expect(not S.service("SurvivorService"):isAlive(ben.player), "Ben is not dead")
		finish("Victory")
		close("won on HARD", ana, 1)
		close("won on HARD, dead", ben, 1)
		close("won on HARD", cat, 1)
		close("came late", dan, #cards.Dan.pays)

		-- Over before its first wave, right after one that paid.
		local four = { ana, ben, cat, dan }
		open(four)
		S.round({ difficulty = "Medium", clients = four })
		S.till(function()
			return S.attr(GA.RoundState) == "Starting" and S.service("SurvivorService"):isAlive(ana.player)
		end, 60, "it is got ready for")
		-- Somebody new comes while it is.
		local eve = S.join("Eve")
		S.till(function()
			return profiles:isReady(eve.player)
		end, 20, "Eve has a profile")
		listen(eve)
		S.wait(1)
		S.log("%s, wave %d", tostring(S.attr(GA.RoundState)), S.attr(GA.WaveIndex) or 0)
		finish("TeamWipe")
		S.expect(
			profiles:getLifetime(eve.player).rounds == 0 and #cards.Eve.pays == 0,
			"Eve's first match is used up by a round without a wave, and was not paid"
		)
		S.leave(eve)
		for _, c in four do
			close("no wave", c, 0)
		end

		-- A new day, EVERY MAN: two go out, one of them walks off early.
		clock.epoch += 86400
		open(four)
		S.round({ mode = "EveryMan", clients = four })
		stop = fight({ ana, ben })
		S.till(function()
			return S.attr(GA.RoundState) == "InProgress"
		end, 200, "EVERY MAN is on")
		S.wait(200)
		stop()
		S.log("wave %d", S.attr(GA.WaveIndex) or 0)
		finish("Victory")
		for _, c in four do
			close("EVERY MAN", c, 1)
		end

		-- Another one, over before its first wave: no card has the money of the one before on it again.
		open(four)
		S.round({ mode = "EveryMan", clients = four })
		S.till(function()
			return S.attr(GA.RoundState) == "Starting" and (S.attr(GA.WaveIndex) or 0) == 0
		end, 100, "EVERY MAN is got ready for")
		S.wait(2)
		S.log("%s, wave %d", tostring(S.attr(GA.RoundState)), S.attr(GA.WaveIndex) or 0)
		finish("Victory")
		for _, c in four do
			local card = cards[c.name].pays[1]
			local more = holds(c).dollars - books[c.name].dollars
			S.expect(
				(if card then card.total else 0) == more and more < 10,
				"EVERY MAN, no wave: $%d on the card of %s, and $%d in the profile",
				if card then card.total else 0,
				c.name,
				more
			)
		end

		-- And a match with two halves.
		clock.epoch += 86400
		open(four)
		S.round({ mode = "Versus", clients = four })
		local versus = S.service("VersusService")
		for half = 1, 2 do
			S.till(function()
				return round:isRunning() and versus:getHalf() == half
			end, 120, "half " .. half)
			S.ready(four)
			S.till(function()
				return round:getWaveIndex() >= 1 and S.attr(GA.RoundState) == "InProgress"
			end, 200, "the first wave of half " .. half)
			S.wait(30)
			finish("TeamWipe")
		end
		for _, c in four do
			close("VERSUS", c, 2)
		end

		-- What they all have is what is written.
		for _, c in four do
			local has = holds(c)
			S.leave(c)
			S.wait(3)
			local record = S.E.peek("FL_Profiles_v1", "player_" .. c.userId)
			S.expect(
				record.dollars == has.dollars
					and record.xp == has.xp
					and record.scrip == has.scrip
					and record.season.watts == has.watts,
				"%s: the store has something else",
				c.name
			)
		end
	end,
}
