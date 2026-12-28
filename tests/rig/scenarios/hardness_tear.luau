--[[
	hardness_tear — somebody alone and held gets free by SHOVE, for GameModeConfig.Alone's TearCost, and can do
	it again TearAgain seconds later; the last one up of a team of two has GameConfig's 25 health and 90 seconds.
]]

return {
	seconds = 900,
	run = function(S)
		local Alone = S.lib("Config/GameModeConfig").Alone
		local Survivor = S.lib("Config/GameConfig").Survivor
		local PA = S.lib("Net/Attributes").Player

		local function held(players, cost, again)
			local clients = S.round({ map = "Zombieville", players = players })
			S.ready(clients)
			S.till(function()
				return S.attr("FL_WavePhase") == "Active"
			end, 90, "the first wave")
			local survivors, infected = S.service("SurvivorService"), S.service("InfectedService")
			S.service("DirectorService"):setActive(false)
			infected:despawnAll()
			local me = clients[1]
			if clients[2] then
				survivors:kill(clients[2].player)
				S.wait(1)
			end
			-- Held by hand, as every special does it, by one who stands still.
			local function pin()
				local hunter = infected:spawn("Hunter", me.root().Position + vector.create(6, -2.8, 0))
				S.expect(
					survivors:setPinned(me.player, hunter) ~= false and me.state() == "Pinned",
					"%s is %s",
					me.name,
					me.state()
				)
				S.wait(0.3)
				return hunter
			end
			local function left(): number
				return me.player:GetAttribute(PA.TearFree) or 0
			end
			local hunter = pin()
			S.expect(left() == Survivor.TearFreeTaps, "%d taps are asked for", left())
			local before = me.player:GetAttribute(PA.Health)
			for _ = 1, Survivor.TearFreeTaps do
				me.nextShove = 0
				me.shove()
				S.wait(0.15)
			end
			S.expect(me.state() == "Healthy", "after six taps %s is %s", me.name, me.state())
			S.log(
				"%d players: torn free for %.0f health",
				players,
				before - me.player:GetAttribute(PA.Health)
			)
			S.expect(
				math.abs(before - me.player:GetAttribute(PA.Health) - cost) < 6,
				"it cost %.0f and not %d",
				before - me.player:GetAttribute(PA.Health),
				cost
			)
			infected:despawnAll()
			local torn = S.now()
			survivors:heal(me.player, 100)
			S.wait(2)
			pin()
			S.expect(left() == 0, "at once again: %d taps are asked for", left())
			S.wait(math.max(math.min(again, 20) - (S.now() - torn) + 0.5, 0))
			S.expect(
				(left() > 0) == (again <= 20),
				"%.0f s later %d taps are asked for",
				S.now() - torn,
				left()
			)
			infected:despawnAll()
			survivors:clearPinned(me.player)
		end

		held(1, Alone.TearCost, Alone.TearAgain)
		S.restart()
		held(2, Survivor.TearFreeCost, Survivor.TearFreeAgain)
	end,
}
