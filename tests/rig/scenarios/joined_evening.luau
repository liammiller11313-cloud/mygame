--[[
	joined_evening — one evening from the first step to the last, on one server, with everything that came new in alpha
	80a in the order a player meets it: join, PLAY, the vote for the map, HOW HARD IS TONIGHT?, the round, what the
	difficulty paid, the badges for it, the row in RECORDS, a card bought with that Scrip and put on, and the others who
	can see it. Then home, and back on another server. Each part has its own scenario; here they have to fit together.
]]

-- Somebody who has played for a while: high enough for a card, with next to no Scrip.
local PROFILE =
	{ version = 1, xp = 60000, scrip = 110, dollars = 500, tourPaid = true, lifetime = { rounds = 4 } }
local STORE = "FL_Profiles_v1"

return {
	seconds = 1800,
	run = function(S)
		local Hard, Economy = S.lib("Config/HardnessConfig"), S.lib("Config/EconomyConfig")
		local Looks, Badges = S.lib("Config/LookConfig"), S.lib("Config/BadgeConfig")
		local GA = S.lib("Net/Attributes").Game
		local mode, map, night = S.opt("mode", "Classic"), S.opt("map", "Zombieville"), S.opt("night", "Hard")
		local row = Hard.get(night)

		-- What each has been told of badges, in the order it came, and what each says when they are asked how hard.
		local told, says = {}, {}
		-- What was asked, in the order it came to Ana: "map", "hard", and the answer.
		local asked = {}
		local function join(name, userId)
			local c = S.join(name, { userId = userId })
			told[c] = {}
			c.on("BadgeEarned", function(payload)
				for _, id in payload.ids do
					table.insert(told[c], id)
				end
			end)
			--[[ They answer when they are asked, as people do. (After a won round both votes come by themselves and lie
			     over whatever somebody is doing in the meantime.) ]]
			c.on("MapVoteStarted", function()
				if name == "Ana" then
					table.insert(asked, "map")
				end
				S.wait(1)
				c.fire("CastMapVote", map)
			end)
			c.on("DifficultyVoteState", function(state)
				if name == "Ana" and (state.open or state.winner) then
					local word = if state.open then "hard" else state.winner
					if asked[#asked] ~= word then
						table.insert(asked, word)
						if state.open then
							S.expect(
								not S.attr(GA.RoundState) or S.attr(GA.RoundState) ~= "InProgress",
								"the round waits for it"
							)
						end
					end
				end
				if state.open and says[c] then
					local id = says[c]
					says[c] = nil
					S.wait(0.5)
					c.fire("CastDifficultyVote", id)
				end
			end)
			return c
		end
		local function synced(c)
			return c.last.ProfileSynced and c.last.ProfileSynced[1]
		end
		local function vote(c)
			return c.last.DifficultyVoteState and c.last.DifficultyVoteState[1]
		end
		local function ready(...)
			local all = { ... }
			S.till(function()
				for _, c in all do
					if not c.loaded or not S.service("ProfileService"):isReady(c.player) then
						return false
					end
				end
				return true
			end, 40, "everybody has loaded")
			S.wait(2)
		end

		S.E.poke(STORE, "player_6001", PROFILE)
		S.E.poke(STORE, "player_6002", PROFILE)
		local ana, ben = join("Ana", 6001), join("Ben", 6002)
		local all = { ana, ben }
		ready(ana, ben)
		S.expect(#synced(ana).history == 0 and ana.attr("FL_WornCard") == "", "Ana begins with nothing new")
		S.expect(
			vote(ana) == nil or vote(ana).open ~= true,
			"nobody is asked before anybody has pressed PLAY"
		)

		-- Both votes, and the round they are for.
		local function begin(winner: string)
			S.till(function()
				return asked[#asked] == winner
			end, 90, "both votes, and the answer " .. winner)
			S.expect(
				table.concat(asked, " ") == "map hard " .. winner,
				"one question at a time: %s",
				table.concat(asked, " ")
			)
			S.expect(vote(ben).winner == winner, "Ben has heard the same")
			S.till(function()
				return S.attr(GA.RoundState) == "Starting" or S.attr(GA.RoundState) == "InProgress"
			end, 60, "the round")
			S.expect(
				S.attr(GA.Difficulty) == winner,
				"it is %s and not %s",
				tostring(S.attr(GA.Difficulty)),
				winner
			)
			S.expect(S.attr(GA.CurrentMap) == map, "it is on %s", tostring(S.attr(GA.CurrentMap)))
			S.expect(S.attr(GA.Mode) == mode, "it is %s", tostring(S.attr(GA.Mode)))
			table.clear(asked)
		end

		-- ── the first round, won ─────────────────────────────────────────────
		says[ana], says[ben] = night, night
		ana.fire("RequestMode", mode)
		begin(night)
		S.ready(all, 120)
		for _, c in all do
			c.fight({ home = c.root().Position, sway = 1.2 })
		end
		S.till(function()
			return S.attr(GA.WaveIndex) >= 1 and (ana.get("Player", "RoundKills") or 0) > 0
		end, 240, "a wave, and a kill of Ana's")
		local profiles = S.service("ProfileService")
		local dollars, scrip = profiles:getDollars(ana.player), profiles:getScrip(ana.player)
		local kills = ana.get("Player", "RoundKills")
		S.expect(ana.state() ~= "Dead", "Ana is %s", ana.state())
		ana.last.RoundPayout, ana.last.ProgressionAwarded = nil, nil
		-- One voice each the next time, and then it is the easier one.
		says[ana], says[ben] = "Devil", "Easy"
		S.service("RoundService"):endRound("Victory")
		-- (At once: whoever goes on shooting at what is left goes on being paid for it.)
		local came = profiles:getDollars(ana.player) - dollars
		S.wait(3)

		local pay, award =
			ana.last.RoundPayout and ana.last.RoundPayout[1],
			ana.last.ProgressionAwarded and ana.last.ProgressionAwarded[1]
		if S.expect(pay and award, "the results have come") then
			local extra = math.floor(Economy.VictoryBonus * row.win + 0.5) - Economy.VictoryBonus
			S.expect(pay.night and pay.night.hardness == night, "the results know it was %s", night)
			S.expect(
				pay.night.extra == extra and pay.night.scrip == row.scrip,
				"%s paid $%d and %d Scrip, not $%d and %d",
				night,
				pay.night.extra,
				pay.night.scrip,
				extra,
				row.scrip
			)
			S.expect(award.night and award.night.hardness == night, "and so does the card with the XP")
			-- (What the kills are worth has been paid as they were made.)
			S.expect(
				came >= pay.total - pay.kills and came <= pay.total,
				"$%d are on the card, $%d of it for kills, and $%d came",
				pay.total,
				pay.kills,
				came
			)
			S.expect(
				profiles:getScrip(ana.player) - scrip >= row.scrip,
				"%d Scrip came",
				profiles:getScrip(ana.player) - scrip
			)
		end
		local want = { "FirstNight", "FirstLight", "AlphaSurvivor" }
		if Badges.get("Survived" .. night) then
			table.insert(want, "Survived" .. night)
		end
		for _, c in all do
			for _, id in want do
				S.expect(
					table.find(told[c], id),
					"%s has not heard of %s (%s)",
					c.name,
					id,
					table.concat(told[c], " ")
				)
				S.expect(synced(c).badges[id] == true, "%s: %s is not on the page BADGES", c.name, id)
			end
		end
		local first = synced(ana).history[1]
		if S.expect(first, "RECORDS has a row") then
			S.expect(
				first.mode == mode
					and first.map == map
					and first.difficulty == night
					and first.won == true
					and first.kills >= kills
					and first.wave >= 1,
				"the row says %s, %s, %s, %s, %s kills, wave %s",
				tostring(first.mode),
				tostring(first.map),
				tostring(first.difficulty),
				tostring(first.won),
				tostring(first.kills),
				tostring(first.wave)
			)
		end

		-- ── back in the menu: a card, for the Scrip of tonight ───────────────
		-- (After a won round the next vote comes by itself: nobody has to press PLAY again.)
		local card = Looks.get("CardMovieTicket")
		local had = profiles:getScrip(ana.player)
		S.expect(
			had >= card.price,
			"a win on %s and what was there buy a card (%d of %d)",
			night,
			had,
			card.price
		)
		ana.last.PurchaseResult = nil
		ana.fire("BuyLook", card.id)
		S.till(function()
			return ana.last.PurchaseResult
		end, 5, "an answer to BUY")
		S.expect(
			ana.last.PurchaseResult[1].ok == true,
			"it was not sold: %s",
			tostring(ana.last.PurchaseResult[1].reason)
		)
		S.expect(
			had - profiles:getScrip(ana.player) == card.price,
			"it cost %d",
			had - profiles:getScrip(ana.player)
		)
		S.wait(0.5)
		ana.fire("WearLook", "Card", card.id)
		S.wait(0.5)
		ana.fire("WearLook", "Badges", want[#want] .. ",FirstLight")
		S.wait(1)
		-- WHO IS HERE on Ben's screen reads these.
		local seen = nil
		for _, player in S.world().Parent:GetService("Players"):GetPlayers() do
			seen = if player.UserId == 6001 then player else seen
		end
		S.expect(
			seen:GetAttribute("FL_WornCard") == card.id,
			"Ben sees the card %s",
			tostring(seen:GetAttribute("FL_WornCard"))
		)
		S.expect(
			seen:GetAttribute("FL_WornBadges") == want[#want] .. ",FirstLight",
			"and the badges %s",
			tostring(seen:GetAttribute("FL_WornBadges"))
		)

		-- ── a second round, with two answers: the easier one, and lost ────────
		local before = #told[ana]
		begin("Easy")
		S.till(function()
			return S.attr(GA.WaveIndex) >= 1 and S.attr(GA.RoundState) == "InProgress"
		end, 120, "its first wave")
		S.wait(1)
		S.service("RoundService"):endRound("TeamWipe")
		S.wait(3)
		S.expect(
			#told[ana] == before,
			"nothing new for a lost round: %s",
			table.concat(told[ana], " ", before + 1)
		)
		local rows = synced(ana).history
		S.expect(
			#rows == 2
				and rows[1].won == false
				and rows[1].difficulty == "Easy"
				and rows[2].difficulty == night,
			"the newest row is on top"
		)
		S.expect(ana.last.RoundPayout[1].night.extra == 0, "and a lost EASY takes nothing away")

		-- ── home, and another server on another day ──────────────────────────
		for _, c in all do
			S.leave(c)
		end
		S.wait(5)
		S.restart()
		local again = join("Ana", 6001)
		ready(again)
		local mine = synced(again)
		S.expect(
			again.attr("FL_WornCard") == card.id,
			"the card is still on: %s",
			tostring(again.attr("FL_WornCard"))
		)
		S.expect(mine.looks.owned[card.id] == true and mine.looks.worn.Card == card.id, "and hers")
		S.expect(
			#mine.history == 2 and mine.badges[want[#want]] == true,
			"RECORDS and BADGES are as they were"
		)
		S.wait(6)
		S.expect(#told[again] == 0, "and no badge is told twice: %s", table.concat(told[again], " "))
	end,
}
