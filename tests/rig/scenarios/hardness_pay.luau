--[[
	hardness_pay — what a won round pays for how hard it was, to whom, and once: Dollars, XP and Scrip as they arrive in
	the profile, and what the client is told. Rounds are begun as players begin them and ended by RoundService's own end.
]]

return {
	seconds = 6000,
	run = function(S)
		local Hard = S.lib("Config/HardnessConfig")
		local Economy = S.lib("Config/EconomyConfig")
		local XP = S.lib("Config/ProgressionConfig").Xp
		local first = true

		--[[ One round on `id`, ended with `outcome` after `waves` waves. `act(all)` runs in the last of them. Returns what
		     each player got, by name. ]]
		local function night(id, outcome, options)
			options = options or {}
			if not first then
				S.restart()
			end
			first = false
			local director = S.service("DirectorService")
			local all = S.round({
				map = "Crossroads",
				mode = options.mode or "Classic",
				players = options.players or 2,
			})
			director:setDifficulty(id)
			-- Nobody is hurt and nothing dies: what is paid is the round's end alone.
			S.service("DamageService").applyDamage = function()
				return S.lib("Types").blockedResult(100)
			end
			S.ready(all, 120)
			local waves = options.waves or 2
			S.till(function()
				return S.attr("FL_WaveIndex") >= waves and S.attr("FL_WavePhase") == "Active"
			end, 400, "wave " .. waves)
			S.wait(1)
			if options.act then
				options.act(all)
			end
			local profiles = S.service("ProfileService")
			local before = {}
			for _, c in all do
				before[c] =
					{ profiles:getDollars(c.player), profiles:getScrip(c.player), profiles:getXp(c.player) }
				c.last.RoundPayout, c.last.ProgressionAwarded = nil, nil
			end
			S.service("RoundService"):endRound(outcome)
			S.wait(3)
			local got = {}
			for _, c in all do
				local paid, award = c.last.RoundPayout, c.last.ProgressionAwarded
				got[c.name] = {
					dollars = profiles:getDollars(c.player) - before[c][1],
					scrip = profiles:getScrip(c.player) - before[c][2],
					xp = profiles:getXp(c.player) - before[c][3],
					paid = paid and paid[1],
					award = award and award[1],
				}
			end
			-- A second end of the same round pays nobody.
			S.service("RoundService"):endRound(outcome)
			S.wait(1)
			for _, c in all do
				S.expect(
					profiles:getDollars(c.player) - before[c][1] == got[c.name].dollars,
					"%s was paid twice",
					c.name
				)
			end
			return got
		end

		night("Medium", "Victory") -- the first win of the day, which pays more
		local medium = night("Medium", "Victory")
		S.expect(
			medium.Ana.dollars == Economy.VictoryBonus + 2 * Economy.WaveBonus,
			"MEDIUM pays $%d",
			medium.Ana.dollars
		)
		S.expect(
			medium.Ana.paid.night.hardness == "Medium" and medium.Ana.paid.night.extra == 0,
			"and says it has no extra"
		)

		for _, id in { "Easy", "Hard", "Devil" } do
			local row = Hard.get(id)
			local got = night(id, "Victory")
			local dollars = math.floor(Economy.VictoryBonus * row.win + 0.5) - Economy.VictoryBonus
			local xp = math.floor(XP.Victory * row.win + 0.5) - XP.Victory
			for _, name in { "Ana", "Ben" } do
				local one, plain = got[name], medium[name]
				S.expect(
					one.dollars - plain.dollars == dollars,
					"%s: %s has $%+d of it, and not $%+d",
					id,
					name,
					one.dollars - plain.dollars,
					dollars
				)
				S.expect(
					one.xp - plain.xp == xp,
					"%s: %s has %+d XP of it, and not %+d",
					id,
					name,
					one.xp - plain.xp,
					xp
				)
				local levels = one.award.scrip - one.award.night.scrip
				S.expect(
					one.scrip - levels == row.scrip,
					"%s: %s has %d Scrip of it",
					id,
					name,
					one.scrip - levels
				)
				S.expect(
					one.scrip == one.award.scrip,
					"%s: the card says %d Scrip, and %d came",
					id,
					one.award.scrip,
					one.scrip
				)
				S.expect(
					one.paid.night.hardness == id
						and one.paid.night.extra == dollars
						and one.paid.night.scrip == row.scrip,
					"%s: what RoundPayout says",
					id
				)
				S.expect(
					one.award.night.hardness == id and one.award.night.extra == xp,
					"%s: what ProgressionAwarded says",
					id
				)
				S.expect(
					one.paid.total == one.dollars,
					"%s: the total on the card is $%d and $%d came",
					id,
					one.paid.total,
					one.dollars
				)
			end
			S.log("%s: $%+d, %+d XP, %d Scrip", id, dollars, xp, row.scrip)
		end

		-- Lost: nothing for DEVIL.
		local lost, plain = night("Devil", "TeamWipe"), night("Medium", "TeamWipe")
		S.expect(
			lost.Ana.dollars == plain.Ana.dollars
				and lost.Ana.xp == plain.Ana.xp
				and lost.Ana.scrip == plain.Ana.scrip,
			"a lost DEVIL pays $%d, and a lost MEDIUM $%d",
			lost.Ana.dollars,
			plain.Ana.dollars
		)
		S.expect(lost.Ana.paid.night.extra == 0 and lost.Ana.paid.night.scrip == 0, "and says so")

		-- Won, with one of them dead and one on the floor.
		local survivors
		local got = night("Devil", "Victory", {
			act = function(all)
				survivors = S.service("SurvivorService")
				survivors:kill(all[1].player)
				S.wait(1)
				S.expect(all[1].state() == "Dead", "Ana is %s", all[1].state())
			end,
		})
		S.expect(
			got.Ana.dollars == medium.Ana.dollars and got.Ana.paid.night.scrip == 0,
			"whoever is dead has an ordinary win: $%d",
			got.Ana.dollars
		)
		S.expect(
			got.Ben.dollars > medium.Ben.dollars,
			"and whoever is not has all of it: $%d",
			got.Ben.dollars
		)
		got = night("Easy", "Victory", {
			act = function(all)
				S.service("SurvivorService"):kill(all[1].player)
				S.wait(1)
			end,
		})
		S.expect(
			got.Ana.dollars == got.Ben.dollars,
			"on EASY dying pays no more than living: $%d and $%d",
			got.Ana.dollars,
			got.Ben.dollars
		)

		-- Came for the last wave.
		got = night("Devil", "Victory", {
			waves = 5,
			act = function(all)
				local late = S.join("Late")
				S.wait(3)
				late.fire("RequestMode", "Classic")
				S.till(function()
					return late.state() == "Healthy"
				end, 90, "Late is let in at the next break")
				S.till(function()
					return S.attr("FL_WaveIndex") >= 6 and S.attr("FL_WavePhase") == "Active"
				end, 60, "wave 6")
				table.insert(all, late)
			end,
		})
		-- Late is new, and has what a first round ever pays with it.
		S.expect(
			got.Late.dollars - (got.Late.paid.first or 0) == Economy.VictoryBonus + 6 * Economy.WaveBonus,
			"who came for the last wave has today's win and no more: $%d",
			got.Late.dollars
		)
		S.expect(got.Late.paid.night.scrip == 0 and got.Late.award.night.scrip == 0, "and no Scrip")
		S.expect(
			got.Ana.paid.night.extra > 0 and got.Ana.paid.night.scrip == Hard.get("Devil").scrip,
			"and the others have theirs"
		)

		-- EVERY MAN FOR THEMSELVES has no difficulty, even if something had written one.
		got = night("Devil", "Victory", { mode = "EveryMan", waves = 1 })
		S.expect(
			got.Ana.paid.night == nil and got.Ana.award.night == nil,
			"there is no night in EVERY MAN FOR THEMSELVES"
		)
	end,
}
