--[[
	badges_rounds — real rounds, begun by people who press PLAY and ended by RoundService itself: which badge each end
	is worth, to whom, and that nobody gets one a step before. Needs ProfileService's badges.

	How hard a round is, they vote for as anybody does: a word written over it later would earn nobody a badge.
]]

return {
	seconds = 2400,
	run = function(S)
		local Badges = S.lib("Config/BadgeConfig")
		local profiles, rounds = S.service("ProfileService"), S.service("RoundService")
		local survivors = S.service("SurvivorService")
		local GA = S.lib("Net/Attributes").Game

		-- What each has been told, one after the other.
		local told = {}
		local function follow(c)
			told[c] = {}
			c.on("BadgeEarned", function(payload)
				for _, id in payload.ids do
					S.expect(Badges.get(id) ~= nil, "%s was told of %s", c.name, tostring(id))
					S.expect(not table.find(told[c], id), "%s was told of %s twice", c.name, tostring(id))
					table.insert(told[c], id)
				end
			end)
			return c
		end
		-- All of them, as one line, in the order of the page.
		local function has(c): string
			local got = profiles:getBadges(c.player)
			local list = {}
			for _, id in Badges.Order do
				if got[id] then
					table.insert(list, id)
				end
			end
			return table.concat(list, " ")
		end
		local function is(c, want: string, when: string)
			local got = has(c)
			S.expect(got == want, "%s, %s: has [%s], should have [%s]", when, c.name, got, want)
			local line = {}
			for _, id in Badges.Order do
				if table.find(told[c], id) then
					table.insert(line, id)
				end
			end
			S.expect(
				table.concat(line, " ") == want,
				"%s, %s: was told [%s]",
				when,
				c.name,
				table.concat(line, " ")
			)
		end

		local function begin(clients, mode: string, hardness: string)
			S.till(function()
				return S.attr(GA.RoundState) == "Lobby"
			end, 120, "the lobby")
			S.round({ clients = clients, mode = mode, difficulty = hardness })
			S.ready(clients)
			S.till(function()
				return S.attr(GA.RoundState) == "InProgress"
			end, 90, "the first wave of " .. mode)
			S.expect(S.attr(GA.Difficulty) == hardness, "it is on %s", tostring(S.attr(GA.Difficulty)))
			S.wait(0.5)
			for _, c in clients do
				S.expect(survivors:isAlive(c.player), "%s is in it", c.name)
			end
		end
		-- `after` is what Ana says to the next vote: after a won round that comes by itself.
		local ana
		local function finish(outcome: string, after: string?)
			ana.hardness = after or ana.hardness
			rounds:endRound(outcome)
			S.wait(2)
		end

		ana = follow(S.join("Ana"))
		S.wait(4)
		is(ana, "AlphaSurvivor", "just joined")

		-- Lost, alone; Ben comes in the middle and reads the menu. Her first round alone would be on EASY without a
		-- question (alone_first): one is written down for her, which is no badge by itself.
		profiles:getLifetime(ana.player).rounds = 1
		begin({ ana }, "Classic", "Devil")
		is(ana, "AlphaSurvivor", "a round has begun")
		local ben = follow(S.join("Ben"))
		S.wait(4)
		is(ben, "AlphaSurvivor", "just joined")
		finish("TeamWipe")
		is(ana, "FirstNight AlphaSurvivor", "lost alone")
		is(ben, "AlphaSurvivor", "watched from the menu")

		-- Won on HARD, the two of them, and Ben dies.
		begin({ ana, ben }, "Classic", "Hard")
		survivors:kill(ben.player, { kind = "Test" })
		S.wait(0.5)
		S.expect(not survivors:isAlive(ben.player), "Ben is dead")
		finish("Victory", "Devil")
		is(ana, "FirstNight FirstLight AlphaSurvivor SurvivedHard", "won on HARD")
		is(ben, "FirstNight FirstLight AlphaSurvivor", "won on HARD, and dead")

		-- Alone on DEVIL.
		S.leave(ben)
		begin({ ana }, "Classic", "Devil")
		finish("Victory")
		is(
			ana,
			"FirstNight FirstLight AlphaSurvivor AllAlone SurvivedHard SurvivedDevil",
			"won alone on DEVIL"
		)

		-- A Campaign: whoever got on the helicopter.
		S.leave(ana)
		local cat = follow(S.join("Cat"))
		S.wait(4)
		begin({ cat }, "Campaign", "Easy")
		finish("Victory")
		local campaign = S.service("CampaignService")
		S.expect(campaign:hasEscaped(cat.player), "Cat got out")
		local map = S.attr(GA.CurrentMap)
		is(cat, "FirstNight FirstLight Escaped" .. map .. " AlphaSurvivor AllAlone", "escaped from " .. map)

		-- And all of it is there on another evening, and is not told again.
		S.leave(cat)
		S.wait(5)
		S.restart()
		profiles = S.service("ProfileService")
		local back = follow(S.join("Ana"))
		S.wait(5)
		S.expect(#told[back] == 0, "told again: %s", table.concat(told[back], " "))
		S.expect(
			has(back) == "FirstNight FirstLight AlphaSurvivor AllAlone SurvivedHard SurvivedDevil",
			"kept: %s",
			has(back)
		)
		-- Those with an id are on Roblox, once.
		S.wait(20)
		local ids = {}
		for _, each in S.E.awarded do
			local key = each.userId .. ":" .. each.badgeId
			S.expect(not ids[key], "%s was given twice", key)
			ids[key] = true
		end
		for _, id in { "FirstNight", "AlphaSurvivor" } do
			S.expect(ids[back.userId .. ":" .. Badges.get(id).badgeId], "%s is on Roblox", id)
		end
	end,
}
