--[[
	badges_modes — the two modes in which not everybody wins: a Versus half and EVERY MAN FOR THEMSELVES, as they are
	played. Needs ProfileService's badges. With datastore=down nobody has a profile, and everything is earned for the
	evening all the same, but for the card of ALPHA SURVIVOR, which is news to nobody then.
]]

return {
	seconds = 1800,
	run = function(S)
		local profiles, rounds = S.service("ProfileService"), S.service("RoundService")
		local GA = S.lib("Net/Attributes").Game
		local unread = S.opt("datastore", "") == "down"
		local function has(c, id: string): boolean
			return profiles:getBadges(c.player)[id] == true
		end
		local told = {}
		local clients = {}
		for index, name in { "Ana", "Ben", "Cat", "Dan" } do
			local c = S.join(name)
			told[c] = {}
			c.on("BadgeEarned", function(payload)
				for _, id in payload.ids do
					told[c][id] = (told[c][id] or 0) + 1
				end
			end)
			clients[index] = c
		end
		S.till(function()
			return profiles:isReady(clients[4].player)
		end, 130, "the profiles")
		S.wait(2)
		for _, c in clients do
			S.expect(
				profiles:isDegraded(c.player) == unread,
				"a profile was %s",
				if unread then "read" else "not read"
			)
			S.expect(has(c, "AlphaSurvivor"), "%s plays before Beta", c.name)
			S.expect(
				(told[c].AlphaSurvivor == nil) == unread,
				"%s was told of it %s times",
				c.name,
				tostring(told[c].AlphaSurvivor)
			)
		end

		-- One half of Versus, and the survivors are beaten.
		S.attr(GA.Difficulty, "Devil")
		S.round({ clients = clients, mode = "Versus" })
		S.ready(clients)
		S.till(function()
			return S.attr(GA.RoundState) == "InProgress"
		end, 90, "the half begins")
		S.wait(2)
		local versus = S.service("VersusService")
		S.attr(GA.Difficulty, "Devil")
		rounds:endRound("TeamWipe")
		S.wait(2)
		local won, lost = 0, 0
		for _, c in clients do
			S.expect(has(c, "FirstNight"), "%s was there to the end", c.name)
			local mine = versus:wonLastRound(c.player)
			won += if mine == true then 1 else 0
			lost += if mine == false then 1 else 0
			S.expect(
				has(c, "FirstLight") == (mine == true),
				"%s: won is %s, FIRST LIGHT is %s",
				c.name,
				tostring(mine),
				tostring(has(c, "FirstLight"))
			)
			S.expect(
				not has(c, "SurvivedDevil") and not has(c, "AllAlone"),
				"%s has nothing that Versus does not give",
				c.name
			)
		end
		S.expect(won > 0 and lost > 0, "somebody won (%d) and somebody lost (%d)", won, lost)

		-- EVERY MAN FOR THEMSELVES, long enough to count.
		for index = 3, 4 do
			S.leave(clients[index])
		end
		local pair = { clients[1], clients[2] }
		for _, c in pair do
			c.fire("LeaveMatch")
		end
		S.till(function()
			return S.attr(GA.RoundState) == "Lobby"
		end, 200, "the lobby after Versus")
		S.round({ clients = pair, mode = "EveryMan" })
		S.till(function()
			return S.attr(GA.RoundState) == "InProgress"
		end, 90, "EVERY MAN begins")
		local rivals = S.service("EveryManService")
		-- Kept on their feet, for nobody here fights.
		for _ = 1, 400 do
			for _, c in pair do
				S.service("SurvivorService"):heal(c.player, 100, false)
			end
			S.wait(0.5)
		end
		S.expect(S.attr(GA.RoundState) == "InProgress", "it lasted long enough to count")
		if S.attr(GA.RoundState) == "InProgress" then
			rounds:endRound("Victory")
		end
		S.wait(2)
		local winners = 0
		for _, c in pair do
			local mine = rivals:wonLastRound(c.player) == true
			winners += if mine then 1 else 0
			S.expect(has(c, "LastOneStanding") == mine, "%s: won is %s", c.name, tostring(mine))
			S.expect(not mine or has(c, "FirstLight"), "%s has won a round", c.name)
			S.expect(not has(c, "AllAlone"), "%s was not alone", c.name)
		end
		S.expect(winners == 1, "%d have won it", winners)
		for _, c in pair do
			for id, times in told[c] do
				S.expect(times == 1, "%s was told of %s %d times", c.name, id, times)
			end
		end
		if unread then
			S.expect(#S.E.awarded == 0, "nothing goes to Roblox for a profile that was not read")
		end
	end,
}
