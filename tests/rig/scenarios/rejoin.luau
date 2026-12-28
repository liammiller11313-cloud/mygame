--[[
	rejoin — a connection that drops is no decision: whoever is back on the server while the Campaign round still runs
	is put back into it by itself, at the next break, with the deaths and the falls they had. LEAVE MATCH is one:
	whoever pressed it can only watch the round, now and after joining again.
]]

return {
	seconds = 2400,
	run = function(S)
		local checks = S.use("checks")
		local GA = S.lib("Net/Attributes").Game
		local Classic = S.lib("Config/GameModeConfig").Classic
		local clients = S.round({ mode = "Campaign", map = S.opt("map", "Zombieville"), players = 4 })
		local ana, ben, cat, dan = clients[1], clients[2], clients[3], clients[4]
		S.ready(clients, 100)
		S.till(function()
			return S.attr(GA.WavePhase) == "Active"
		end, 120, "the first wave is on")
		local home = ana.root().Position
		-- They only hold out: a tower would bring the end nearer.
		for _, c in { ana, cat, dan } do
			c.fight({ home = home, sway = 0.6, aim = "Head" })
		end
		local help = checks.help({ ana, dan })
		local survivors = S.service("SurvivorService")

		-- Ben has died once and been down once more when his line goes; Cat walks out.
		S.till(function()
			return S.attr(GA.WavePhase) == "Breather"
		end, 200, "the first break")
		survivors:returnSurvivor(ben.player, nil, 40, 1, 1)
		S.till(function()
			return S.attr(GA.WavePhase) == "Active"
		end, 90, "the second wave is on")
		S.wait(1)
		S.expect(ben.get("Player", "Deaths") == 1, "Ben has %s deaths", tostring(ben.get("Player", "Deaths")))
		S.expect(
			ben.get("Player", "IncapCount") == 1,
			"Ben has %s falls",
			tostring(ben.get("Player", "IncapCount"))
		)
		local id = ben.userId
		S.leave(ben)
		cat.fire("LeaveMatch")
		S.wait(4)
		S.expect(cat.body() == nil, "Cat left the match and stands in it")
		S.expect(cat.attr("FL_LeftMatch") == true, "Cat left the match and is not in the menu")
		S.expect(S.attr(GA.RoundState) == "InProgress", "the round ended with them")

		ben = S.join("Ben")
		S.expect(ben.userId == id, "that is another Ben")
		S.till(function()
			return ben.loaded
		end, 20, "Ben's game has loaded again")
		S.wait(2)
		if S.attr(GA.WavePhase) == "Active" then
			S.expect(ben.body() == nil, "Ben was put into the middle of a wave")
		end
		cat.fire("RequestMode", "Campaign")
		S.till(function()
			return ben.root() ~= nil
		end, 260, "Ben is back in the round without asking for it")
		S.log(
			"Ben is back in the %s of wave %s with %s health, %s deaths, %s falls",
			tostring(S.attr(GA.WavePhase)),
			tostring(S.attr(GA.CampaignWave)),
			tostring(ben.get("Player", "Health")),
			tostring(ben.get("Player", "Deaths")),
			tostring(ben.get("Player", "IncapCount"))
		)
		S.expect(S.attr(GA.WavePhase) == "Breather", "he came in the %s", tostring(S.attr(GA.WavePhase)))
		S.expect(ben.get("Player", "Deaths") == 1, "his deaths are %s", tostring(ben.get("Player", "Deaths")))
		S.expect(
			ben.get("Player", "IncapCount") == 1,
			"his falls are %s",
			tostring(ben.get("Player", "IncapCount"))
		)
		S.expect(
			math.abs((ben.get("Player", "Health") or 0) - Classic.RespawnHealth) <= 1,
			"he came back with %s health",
			tostring(ben.get("Player", "Health"))
		)
		S.wait(3)
		S.expect(cat.body() == nil, "Cat left the match and is back in it")

		-- Cat tries it with another connection.
		S.leave(cat)
		S.wait(3)
		cat = S.join("Cat")
		S.till(function()
			return cat.loaded
		end, 20, "Cat's game has loaded again")
		cat.fire("RequestMode", "Campaign")
		local breaks, was = 0, ""
		local ends = S.now() + 260
		while S.now() < ends and breaks < 2 do
			S.wait(0.5)
			local phase = S.attr(GA.WavePhase)
			if phase ~= was and was == "Breather" then
				breaks += 1
			end
			was = phase
			if cat.body() then
				break
			end
		end
		S.expect(breaks >= 2, "there were only %d breaks", breaks)
		S.expect(cat.body() == nil, "Cat left the match for good and came back into it over a new connection")

		-- Ben again, who lies dead this time as his line goes. The break stands the dead up with a fall against them
		-- (RespawnFalls), and a dropped line must not be the better way: that would be the cheapest medkit in the game.
		S.till(function()
			return S.attr(GA.WavePhase) == "Active"
		end, 120, "another wave is on")
		survivors:kill(ben.player, { kind = "Test" })
		S.wait(1)
		S.expect(ben.get("Player", "Deaths") == 2, "Ben has %s deaths", tostring(ben.get("Player", "Deaths")))
		S.leave(ben)
		S.wait(2)
		ben = S.join("Ben")
		S.till(function()
			return ben.root() ~= nil
		end, 260, "Ben is back a second time")
		S.expect(ben.get("Player", "Deaths") == 2, "his deaths are %s", tostring(ben.get("Player", "Deaths")))
		S.known(
			ben.get("Player", "IncapCount") == Classic.RespawnFalls,
			"RoundService (falls = if fresh or dead then 0): dead when his line went, he comes back with %s falls; the dead who stay get %d",
			tostring(ben.get("Player", "IncapCount")),
			Classic.RespawnFalls
		)

		-- Two at once, the ones who hold the round: it goes on with Ben, and they come back.
		help()
		help = checks.help({ ben })
		S.leave(ana)
		S.leave(dan)
		S.wait(5)
		S.expect(S.attr(GA.RoundState) == "InProgress", "the round ended although Ben is up")
		ben.fight({ home = ben.root().Position, sway = 0.6, aim = "Head" })
		ana, dan = S.join("Ana"), S.join("Dan")
		S.till(function()
			return ana.root() ~= nil and dan.root() ~= nil
		end, 260, "both are back in the round")
		help()
		clients = { ana, ben, cat, dan }
		-- And all give up.
		for _, c in clients do
			c.fire("LeaveMatch")
		end
		checks.menu(clients, "left")
	end,
}
