--[[
	tank — the fight with a Tank as a round has it (the switch `Tank` goes through the Director's own releaseBoss): four
	bots, who are not kept alive, against him with all his health. He finds them, hurts them, throws his rock at whoever
	stands far off, and falls to their guns in the end; the round knows of him while he is there and forgets him after.
]]

return {
	seconds = 1200,
	config = { studio = true },
	run = function(S)
		local bots, checks = S.use("bots"), S.use("checks")
		local infected = S.service("InfectedService")
		local clients = S.round({ map = S.opt("map", "Zombieville"), players = 4 })
		S.ready(clients)
		S.till(function()
			return S.attr("FL_WavePhase") == "Active"
		end, 60, "the first wave is on")
		S.expect(checks.switch("Calm:on"))
		local tank
		-- He is put where nobody looks, which can take a moment.
		local took, line = checks.switch("Tank")
		S.expect(took, "no Tank: %s", line)
		tank = S.till(function()
			return infected:getAlive("Tank")[1]
		end, 40, "the Tank is there")
		if not tank then
			return
		end
		S.expect(S.till(function()
			return S.attr("FL_TankActive") == true
		end, 5, "the round knows that a Tank is on") ~= nil)
		local full = tank:GetAttribute("FL_MaxHealth") or 0
		S.log("a Tank with %d health", full)
		S.expect(full > 1000, "a Tank with %s health", tostring(full))

		-- First they only run about, out of his reach: that is what his rock is for.
		local rocks = 0
		S.world().DescendantAdded:connect(function(thing)
			if thing.Name == "FL_TankRock" then
				rocks += 1
			end
		end)
		local start = {}
		for _, c in clients do
			start[c] = c.get("Player", "Health")
		end
		local from = S.now()
		local team = bots.team(clients, { skill = S.opt("skill", 0.6) })
		local help = checks.help(clients)
		local hurt, low = nil, full
		while S.now() < from + 300 and tank.Parent and not tank:GetAttribute("FL_IsDead") do
			S.wait(0.2)
			low = math.min(low, tank:GetAttribute("FL_Health") or low)
			for _, c in clients do
				if not hurt and c.get("Player", "Health") < start[c] - 3 then
					hurt = S.now() - from
				end
			end
		end
		help()
		local dead = not tank.Parent or tank:GetAttribute("FL_IsDead") == true
		S.log(
			"first harm after %s s; %d rocks; %s after %.0f s",
			if hurt then string.format("%.0f", hurt) else "-",
			rocks,
			if dead then "dead" else "alive with " .. tostring(math.floor(low)),
			S.now() - from
		)
		S.expect(hurt ~= nil, "the Tank hurt nobody")
		S.expect(dead, "four guns could not kill a Tank in five minutes (%d of %d health left)", low, full)
		S.expect(S.now() - from > 8, "the Tank fell in %.0f s", S.now() - from)
		S.till(function()
			return not S.attr("FL_TankActive")
		end, 10, "the round knows that the Tank is dead")
		local kills = 0
		for _, c in clients do
			kills += c.get("Player", "RoundKills") or 0
		end
		S.expect(kills >= 1, "nobody has the kill")
		bots.stop(team)
		checks.switch("EndRound:wipe")
		checks.menu(clients)
	end,
}
