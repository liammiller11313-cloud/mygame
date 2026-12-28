--[[
	sheets_campaign — the mission sheets in Campaign: what an escape is worth to whoever made it (alone, never down, with
	Wally, on HARD), that a stamp is paid once, that an old escape counts as a profile comes in, and what Wally dares
	them to. The rounds are begun by people who press PLAY and ended by RoundService itself.

	Where ProfileService keeps no sheets yet, a plain book in here does; the same for SeasonService, who asks for them.
]]

local function lend(S)
	local profiles, sheets = S.service("ProfileService"), S.service("SheetService")
	local out = { granted = {}, results = {} }
	if typeof(profiles.stamp) ~= "function" then
		local book = {}
		function profiles:getSheets(player)
			return S.G.core and table.clone(book[player] or {}) or {}
		end
		function profiles:stamp(player, map, id)
			local mine = book[player] or {}
			book[player] = mine
			mine[map] = mine[map] or {}
			if mine[map][id] then
				return false
			end
			mine[map][id] = true
			return true
		end
		sheets:start()
	end
	local season = S.find("SeasonService")
	if not season then
		season = {
			grant = function(_, player, watts)
				out.granted[player] = (out.granted[player] or 0) + watts
			end,
		}
		S.lib("Util/Registry").register("SeasonService", season)
		S.service("RoundService").roundEnded:connect(function(outcome)
			local rows = S.service("StatsService"):snapshot()
			for _, player in S.G.services.Players:GetPlayers() do
				out.results[player] = sheets:settleRound(
					player,
					rows[player.Name],
					S.attr("FL_WaveIndex") or 0,
					outcome == "Victory"
				)
			end
		end)
	end
	return out
end

return {
	seconds = 2400,
	run = function(S)
		local Sheets = S.lib("Config/SheetConfig")
		local GA = S.lib("Net/Attributes").Game
		local registry = S.lib("Util/Registry")
		S.find = function(name)
			return registry.find(name)
		end
		lend(S)
		local profiles, rounds = S.service("ProfileService"), S.service("RoundService")
		local survivors, sheets = S.service("SurvivorService"), S.service("SheetService")

		local said = {}
		local function join(name)
			local c = S.join(name)
			said[c] = {}
			c.on("Subtitle", function(payload)
				if payload.speaker == "Wally" then
					table.insert(said[c], payload.text)
				end
			end)
			S.wait(4)
			return c
		end
		local function has(c, map: string): string
			local sheet, list = profiles:getSheets(c.player)[map] or {}, {}
			for _, stamp in Sheets.Stamps do
				if sheet[stamp.id] then
					table.insert(list, stamp.id)
				end
			end
			return table.concat(list, " ")
		end
		local function is(c, map: string, want: string, when: string)
			S.expect(
				has(c, map) == want,
				"%s, %s: has [%s], should have [%s]",
				when,
				c.name,
				has(c, map),
				want
			)
		end
		local function begin(clients, hardness: string)
			S.till(function()
				return S.attr(GA.RoundState) == "Lobby"
			end, 120, "the lobby")
			S.wait(0.5)
			S.expect((S.attr(GA.Dare) or "") == "", "a dare in the lobby: %s", tostring(S.attr(GA.Dare)))
			S.attr(GA.Difficulty, hardness)
			S.round({ clients = clients, mode = "Campaign", map = "Clinton", difficulty = hardness })
			S.wait(1.5)
			local dare = S.attr(GA.Dare)
			S.ready(clients)
			S.till(function()
				return S.attr(GA.RoundState) == "InProgress"
			end, 120, "the first wave")
			S.attr(GA.Difficulty, hardness)
			S.wait(0.5)
			return dare
		end
		local function scrip(c)
			return profiles:getScrip(c.player)
		end

		-- Alone, on EASY, down once.
		local ana = join("Ana")
		local dare = begin({ ana }, "Easy")
		S.log("dare %s, said: %s", tostring(dare), table.concat(said[ana], " | "))
		S.expect(
			dare == "Clinton:Clean" or dare == "Clinton:Alone" or dare == "Clinton:Wally",
			"the dare is %s",
			tostring(dare)
		)
		S.expect(#said[ana] == 0, "nothing is asked of somebody in their first round")
		S.expect(sheets:wasAlone(ana.player), "she is alone")
		survivors:incapacitate(ana.player, { kind = "Test" })
		S.wait(1)
		survivors:revive(ana.player, nil)
		S.wait(1)
		local before = scrip(ana)
		rounds:endRound("Victory")
		S.wait(2)
		is(ana, "Clinton", "Out Alone", "escaped alone after going down")
		S.log("scrip for the round: %d", scrip(ana) - before)
		S.expect(scrip(ana) - before >= 2 * Sheets.Scrip, "two stamps are paid")

		-- The same again: nothing new, and she hears the dare now.
		dare = begin({ ana }, "Easy")
		S.log("dare %s, said: %s", tostring(dare), table.concat(said[ana], " | "))
		S.expect(dare == "Clinton:Clean" or dare == "Clinton:Wally", "the dare is %s", tostring(dare))
		S.expect(#said[ana] == 1, "said %d times", #said[ana])
		rounds:endRound("Victory")
		S.wait(2)
		is(ana, "Clinton", "Out Clean Alone", "and never down")

		-- Two of them on HARD, with Wally; Ben comes for the end of it.
		dare = begin({ ana }, "Hard")
		S.expect(dare == "Clinton:Wally" or dare == "Clinton:Hard", "the dare is %s", tostring(dare))
		local wally = S.service("WallyService")
		local old = wally.madeIt
		wally.madeIt = function()
			return true
		end
		local ben = join("Ben")
		ben.fire("RequestMode", "Campaign")
		S.wait(8)
		S.expect(#said[ben] == 0, "nothing is said in the middle of a round")
		S.expect(
			not sheets:wasAlone(ana.player) or not survivors:isAlive(ben.player),
			"Ben counts once he is in it"
		)
		rounds:endRound("Victory")
		S.wait(2)
		wally.madeIt = old
		is(ana, "Clinton", "Out Clean Alone Wally Hard", "on HARD with Wally")
		S.log("Ben: [%s]", has(ben, "Clinton"))
		S.expect(not string.find(has(ben, "Clinton"), "Alone"), "Ben was not alone")

		-- Lost: nothing.
		local before2 = has(ben, "Clinton")
		begin({ ana, ben }, "Easy")
		rounds:endRound("TeamWipe")
		S.wait(2)
		is(ben, "Clinton", before2, "lost")

		-- What was done before: her record says so on another evening, in an empty book.
		S.leave(ana)
		S.leave(ben)
		S.wait(5)
		S.restart()
		local out = lend(S)
		profiles = S.service("ProfileService")
		local back = join("Ana")
		S.wait(2)
		S.expect(
			string.find(has(back, "Clinton"), "Out") ~= nil,
			"an old escape is stamped: [%s]",
			has(back, "Clinton")
		)
		if next(out.granted) then
			S.expect(out.granted[back.player] == 30, "%s watts for it", tostring(out.granted[back.player]))
		end
		S.expect(has(back, "Zombieville") == "", "and no other map")
	end,
}
