--[[
	breather — what the quiet time after a wave gives back, and what it does not: everybody's ammunition is full again,
	the dead stand up with little health and one fall against them, whoever is down stays down, supplies are laid out,
	and nothing new comes until the next wave. Classic, and it really is the round's own first break.
]]

return {
	seconds = 900,
	config = { studio = true },
	run = function(S)
		local checks = S.use("checks")
		local Classic = S.lib("Config/GameModeConfig").Classic
		local survivors = S.service("SurvivorService")
		local clients = S.round({ map = S.opt("map", "Zombieville"), players = 4 })
		S.ready(clients)
		local dead, down, empty, well = clients[1], clients[2], clients[3], clients[4]
		S.till(function()
			return S.attr("FL_WavePhase") == "Active"
		end, 60, "the first wave is on")
		-- What this is about comes after the wave: nothing walks about before it.
		S.expect(checks.switch("Calm:on"))
		local function reserve(c): number
			return c.get("Loadout", "PrimaryReserve") or 0
		end
		S.wait(2)
		local full = reserve(empty)
		S.expect(full > 0, "a new player has no spare ammunition")
		empty.fire("SwitchSlot", "Primary")
		S.wait(1)
		-- Shot away for real, some hundred rounds of them.
		S.till(function()
			local root = empty.root()
			empty.shoot(root.Position + vector.create(40, 30, 0))
			return reserve(empty) < full - 100
		end, 120, "a hundred rounds are shot away")
		local left = S.attr("FL_WaveEndsAt") - S.world():GetServerTimeNow()
		S.log("%.0f s of the wave are left; %d of %d in reserve", left, reserve(empty), full)
		if left > 20 then
			S.wait(left - 15)
		end
		survivors:incapacitate(down.player, { kind = "Test" })
		survivors:kill(dead.player, { kind = "Test" })
		S.wait(1)
		S.expect(down.state() == "Incapacitated", "%s is %s", down.name, down.state())
		S.expect(dead.state() == "Dead", "%s is %s", dead.name, dead.state())

		S.till(function()
			return S.attr("FL_WavePhase") == "Breather"
		end, 60, "the wave is over and the quiet time begins")
		checks.switch("Calm:off")
		local from, wave = S.now(), S.attr("FL_WaveIndex")
		local long = S.attr("FL_WaveEndsAt") - S.world():GetServerTimeNow()
		S.expect(long > 5 and long < 60, "the quiet time is %.0f s long", long)
		S.till(function()
			return reserve(empty) >= full
		end, 3, "the ammunition is full again")
		S.till(function()
			return dead.body() ~= nil and dead.state() ~= "Dead"
		end, 6, "the dead stand up again")
		S.wait(1)
		S.log("%s is %s with %s health", dead.name, dead.state(), tostring(dead.get("Player", "Health")))
		S.expect(
			math.abs((dead.get("Player", "Health") or 0) - Classic.RespawnHealth) <= 1,
			"the dead come back with %s health, not %d",
			tostring(dead.get("Player", "Health")),
			Classic.RespawnHealth
		)
		S.expect(
			dead.get("Player", "IncapCount") == Classic.RespawnFalls,
			"the dead come back with %s falls",
			tostring(dead.get("Player", "IncapCount"))
		)
		S.expect(
			dead.get("Player", "Deaths") == 1,
			"one death counts as %s",
			tostring(dead.get("Player", "Deaths"))
		)
		S.expect(down.state() == "Incapacitated", "the break helped %s up", down.name)
		S.expect(well.get("Player", "Health") == 100, "%s was well and is not", well.name)
		-- A friend helps the one on the floor up: the whole hold, through the remotes.
		well.place(down.root().Position + vector.create(3, -3, 0))
		S.wait(0.3)
		well.fire("BeginInteract", down.body())
		S.till(function()
			return down.state() == "Healthy" or down.state() == "Hurt"
		end, 12, "a friend helps somebody up in the quiet time")
		well.fire("CancelInteract")
		local alive = S.attr("FL_InfectedAlive") or 0
		S.till(function()
			alive = math.max(alive, 0)
			local now = S.attr("FL_InfectedAlive") or 0
			S.expect(now <= alive + 1, "%d infected came in the quiet time", now - alive)
			alive = math.min(alive, now)
			S.wait(1)
			return S.attr("FL_WavePhase") == "Active"
		end, long + 20, "the next wave begins")
		S.log("wave %s after %.0f s of quiet", tostring(S.attr("FL_WaveIndex")), S.now() - from)
		S.expect(S.attr("FL_WaveIndex") == wave + 1, "the next wave is %s", tostring(S.attr("FL_WaveIndex")))
		S.expect(math.abs(S.now() - from - long) < 4, "it took %.0f s and said %.0f", S.now() - from, long)
		S.till(function()
			return (S.attr("FL_InfectedAlive") or 0) > 3
		end, 60, "the next wave comes")

		-- And the restock itself: every section says what it laid out.
		local floor = #S.G.services.CollectionService:GetTagged("FL_Pickup")
		for _, thing in S.G.services.CollectionService:GetTagged("FL_Pickup") do
			if thing:IsDescendantOf(S.world()) and thing:GetAttribute("FL_Slot") == "Health" then
				thing:Destroy()
			end
		end
		S.expect(checks.switch("Restock"))
		S.wait(2)
		S.log("%d things lay about, now %d", floor, #S.G.services.CollectionService:GetTagged("FL_Pickup"))
		S.expect(#S.G.services.CollectionService:GetTagged("FL_Pickup") > 0, "nothing lies about")
		checks.switch("EndRound:wipe")
		checks.menu(clients)
	end,
}
