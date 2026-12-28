--[[
	watts_round — THE LONG NIGHT on the whole server: a round lights what SeasonConfig says it does, the first of a day
	pays more and only once, whoever did nothing has nothing, the gifts are taken over the real remotes, and a server that
	restarts knows all of it. Then the modes against each other, and the switch that tries it out.
]]

local STORE = "FL_Profiles_v1"

return {
	seconds = 6000,
	run = function(S)
		-- The season as its owner would begin it, two days ago. After a restart the config is a new one.
		local clock = S.G.core.S
		local function begin()
			S.lib("Config/SeasonConfig").StartsAt = math.floor(clock.epoch + clock.now) - 2 * 86400
		end

		--[[ One round, ended with `outcome` in its wave `waves`. `act(all)` runs in the last of them. Returns what each
		     player was told and what their profile says, by name. ]]
		local function night(options: any): any
			local Season = S.lib("Config/SeasonConfig")
			local profiles = S.service("ProfileService")
			local all = S.round({
				map = options.map or "Crossroads",
				mode = options.mode or "Classic",
				clients = options.clients,
				players = if options.clients then nil else options.players or 2,
			})
			if options.hardness then
				S.service("DirectorService"):setDifficulty(options.hardness)
			end
			-- Nobody is hurt and nothing dies: what somebody did is what `act` says they did.
			S.service("DamageService").applyDamage = function()
				return S.lib("Types").blockedResult(100)
			end
			S.ready(all, 120)
			S.till(function()
				return S.attr("FL_WaveIndex") >= options.waves and S.attr("FL_WavePhase") == "Active"
			end, 600, "wave " .. options.waves)
			S.wait(1)
			local before = {}
			for _, c in all do
				before[c] = profiles:getSeason(c.player)
				c.last.ProgressionAwarded = nil
			end
			options.act(all, S.service("StatsService"))
			S.service("RoundService"):endRound(options.outcome)
			S.wait(2)
			local out = {}
			for _, c in all do
				local award = c.last.ProgressionAwarded and c.last.ProgressionAwarded[1]
				local street = profiles:getSeason(c.player)
				local lit = award and award.season
				out[c.name] = { client = c, award = award, lit = lit, before = before[c], street = street }
				S.expect(
					street.watts - before[c].watts == (if lit then lit.watts else 0),
					"%s was told of %s watts, and %d came",
					c.name,
					tostring(lit and lit.watts),
					street.watts - before[c].watts
				)
				if lit then
					local sum = 0
					for _, line in lit.lines do
						sum += line.watts
					end
					S.expect(
						sum == lit.watts and lit.after - lit.before == lit.watts,
						"%s: the lines come to %d",
						c.name,
						sum
					)
					S.expect(
						c.last.ProgressionSynced[1].season.watts == lit.after,
						"%s: the page is told",
						c.name
					)
					S.expect(
						Season.litBy(lit.after) >= Season.litBy(lit.before),
						"%s: a lamp went out",
						c.name
					)
				end
			end
			-- A second end of the same round lights nothing.
			S.service("RoundService"):endRound(options.outcome)
			S.wait(1)
			for _, c in all do
				S.expect(
					profiles:getSeason(c.player).watts == out[c.name].street.watts,
					"%s was paid twice",
					c.name
				)
			end
			return out
		end
		local function did(all: any, stats: any)
			for _, c in all do
				stats:credit(c.player, "lights", 1)
			end
		end
		-- Twelve hits on a rival, which no part of the server can be asked to count.
		local function hitting(client: any, stats: any)
			local real = stats.snapshot
			stats.snapshot = function(...)
				local rows = real(...)
				rows[client.name] = rows[client.name] or {}
				rows[client.name].hits = 12
				return rows
			end
		end
		local function line(lit: any, id: string): number
			for _, one in lit and lit.lines or {} do
				if one.id == id then
					return one.watts
				end
			end
			return 0
		end

		-- No season, as it is before its day.
		S.expect(S.lib("Config/SeasonConfig").StartsAt == 0, "SeasonConfig.StartsAt is not 0 in this tree")
		local got = night({ waves = 1, outcome = "TeamWipe", act = did })
		S.expect(
			got.Ana.award ~= nil and (got.Ana.lit == nil or got.Ana.lit.watts == 0),
			"something was lit without a season"
		)
		S.expect(got.Ana.client.last.ProgressionSynced[1].season == nil, "a client was told of a season")
		local ana, ben = got.Ana.client, got.Ben.client
		S.leave(ana)
		S.leave(ben)
		S.wait(4)
		local record = S.E.peek(STORE, "player_" .. ana.userId)
		S.expect(record and record.season == nil and record.told == nil, "something of it was written")

		-- A first round, lost in wave five: three lamps. Ben stood in a corner.
		S.restart()
		begin()
		local Season = S.lib("Config/SeasonConfig")
		got = night({
			waves = 5,
			outcome = "TeamWipe",
			act = function(all, stats)
				stats:credit(all[1].player, "lights", 1)
			end,
		})
		local expected = Season.wattsFor({
			mode = "Classic",
			waves = 5,
			won = false,
			winScale = 1,
			did = true,
			seconds = 0,
			first = true,
			orders = 0,
			weekly = 0,
			stamps = 0,
			dare = false,
		})
		local lit = got.Ana.lit
		S.expect(
			lit and line(lit, "Waves") == 10 and line(lit, "First") == 50,
			"wave five and the first round: %s",
			tostring(lit and lit.watts)
		)
		S.expect(
			lit and lit.watts - line(lit, "Orders") - line(lit, "Stamps") - line(lit, "Dare") == expected,
			"and that is wattsFor"
		)
		S.expect(lit and Season.litBy(lit.after) >= 3, "three lamps are lit")
		S.expect(
			line(got.Ben.lit, "Waves") == 0 and line(got.Ben.lit, "First") == 0,
			"Ben did nothing and has watts for it"
		)

		-- What lies under them, two hundred times in a second.
		ana, ben = got.Ana.client, got.Ben.client
		local profiles = S.service("ProfileService")
		local scrip = profiles:getScrip(ana.player)
		local many = (ana.count.GiftTaken or 0)
		for index = 1, 200 do
			ana.fire("TakeGift", 1)
			if index % 10 == 0 then
				S.wait(0.05)
			end
		end
		S.wait(1)
		S.expect(
			profiles:getScrip(ana.player) - scrip == Season.Lamps[1].gift.amount,
			"lamp 1 gave %d Scrip",
			profiles:getScrip(ana.player) - scrip
		)
		S.expect((ana.count.GiftTaken or 0) - many <= 15, "%d answers", (ana.count.GiftTaken or 0) - many)
		for lamp = 2, 3 do
			ana.fire("TakeGift", lamp)
			S.wait(0.5)
			local answer = ana.last.GiftTaken[1]
			S.expect(
				answer.ok and answer.lamp == lamp and answer.gift.id == Season.Lamps[lamp].gift.id,
				"lamp %d: %s",
				lamp,
				tostring(answer.reason)
			)
		end
		ana.fire("TakeGift", 20)
		S.wait(0.5)
		S.expect(
			ana.last.GiftTaken[1].reason == "LIGHT THIS LAMP FIRST",
			"a dark one: %s",
			tostring(ana.last.GiftTaken[1].reason)
		)
		S.expect(
			ana.last.ProgressionSynced[1].season.taken == 7,
			"the page has %s",
			tostring(ana.last.ProgressionSynced[1].season.taken)
		)
		S.expect(ana.last.ProfileSynced[1].looks.owned.NameNightOwl == true, "NIGHT OWL is not there")
		-- And worn, where a callsign is.
		ana.fire("SetWornReward", "Callsign", "NameNightOwl")
		S.wait(1)
		S.expect(ana.attr("FL_Callsign") == "NameNightOwl", "worn is %s", tostring(ana.attr("FL_Callsign")))

		-- A new server, the same day: no fifty again, and MEDIUM won.
		local before = profiles:getSeason(ana.player)
		S.restart()
		begin()
		got = night({ waves = 2, outcome = "Victory", hardness = "Hard", act = did })
		lit = got.Ana.lit
		S.expect(
			got.Ana.before.watts == before.watts and got.Ana.before.taken == 7,
			"after a restart there are %d watts",
			got.Ana.before.watts
		)
		S.expect(line(lit, "First") == 0, "the first round of the day was paid twice")
		S.expect(
			line(lit, "Win") == math.floor(25 * S.lib("Config/HardnessConfig").get("Hard").win + 0.5),
			"a win on HARD is %d",
			line(lit, "Win")
		)
		S.expect(
			line(got.Ben.lit, "First") == 50,
			"Ben's first round is this one: %d",
			line(got.Ben.lit, "First")
		)

		-- Against each other: nobody who only stood there, and not for half a minute.
		S.restart()
		begin()
		got = night({
			mode = "EveryMan",
			waves = 1,
			outcome = "TeamWipe",
			act = function(all, stats)
				hitting(all[1], stats)
			end,
		})
		S.expect(line(got.Ana.lit, "Rivals") == 0, "a short EVERY MAN paid")
		S.restart()
		begin()
		got = night({
			mode = "EveryMan",
			waves = 1,
			outcome = "TeamWipe",
			act = function(all, stats)
				S.wait(Season.Watts.RivalsLeast)
				if S.service("RoundService"):isRunning() then
					hitting(all[1], stats)
				end
			end,
		})
		S.expect(
			line(got.Ana.lit, "Rivals") == 20,
			"an EVERY MAN to its end is %d",
			line(got.Ana.lit, "Rivals")
		)
		S.expect(
			line(got.Ben.lit, "Rivals") == 0,
			"and Ben, who did nothing, has %d",
			line(got.Ben.lit, "Rivals")
		)

		-- A Versus match is one night: nothing for it at half time, and then once. Two of the four hit somebody in the
		-- first half, and whoever had a body among the infected has played as well.
		S.restart()
		begin()
		local clients = S.round({ mode = "Versus", players = 4, map = "Clinton" })
		local versus, round = S.service("VersusService"), S.service("RoundService")
		S.service("DamageService").applyDamage = function()
			return S.lib("Types").blockedResult(100)
		end
		local rounds, bodies = {}, {}
		-- One of the others has had a body to play with, which is all that can be known of an infected.
		local hunter
		local controlled = versus.getControlledModel
		versus.getControlledModel = function(self, player)
			return if hunter
					and player == hunter.player
					and versus:getHalf() == 1
				then player.Character or S.world()
				else controlled(self, player)
		end
		for half = 1, 2 do
			S.till(function()
				return round:isRunning() and versus:getHalf() == half
			end, 120, "half " .. half)
			S.ready(clients)
			S.till(function()
				return round:getWaveIndex() >= 1 and S.attr("FL_RoundState") == "InProgress"
			end, 200, "the first wave of half " .. half)
			if half == 1 then
				for _, c in clients do
					if versus:getSide(c.player) == versus:getSide(clients[1].player) then
						bodies[c] = true
						hitting(c, S.service("StatsService"))
					else
						hunter = hunter or c
					end
				end
			end
			S.wait(100)
			S.expect(round:isRunning(), "half %d has ended by itself", half)
			for _, c in clients do
				c.last.ProgressionAwarded = nil
			end
			round:endRound("TeamWipe")
			S.wait(2)
			for _, c in clients do
				local award = c.last.ProgressionAwarded and c.last.ProgressionAwarded[1]
				rounds[c] = rounds[c] or {}
				rounds[c][half] = award and award.season
			end
		end
		for _, c in clients do
			S.expect(line(rounds[c][1], "Rivals") == 0, "%s was paid for half a match", c.name)
			if not bodies[c] and c ~= hunter then
				S.expect(
					line(rounds[c][2], "Rivals") == 0,
					"%s only stood there, and has %d",
					c.name,
					line(rounds[c][2], "Rivals")
				)
			else
				S.expect(
					line(rounds[c][2], "Rivals") == 20,
					"%s: the match is %d",
					c.name,
					line(rounds[c][2], "Rivals")
				)
				S.expect(
					(line(rounds[c][2], "Win") == 15) == versus:wonLastMatch(c.player),
					"%s: won, and %d",
					c.name,
					line(rounds[c][2], "Win")
				)
			end
		end
	end,
}
