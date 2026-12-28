--[[
	hardness_alone — one player through a whole Classic round (GameModeConfig.Alone), who is kept up by the server so that
	every wave is seen. What comes at him is written down as it is put into the world, and held against what he was
	promised: one special at a time, never one who holds people within HolderGap of another, his first three waves
	each from one side and from in front, and a medkit within reach when none lies about.

	`players=2` and an older tree run as well and only say what they saw. `difficulty=Devil`, `map=Crossroads`.
]]

return {
	seconds = 1500,
	run = function(S)
		local players = S.opt("players", 1)
		local Modes = S.lib("Config/GameModeConfig")
		local rules = (Modes :: any).Alone
		local holds = { Hunter = true, Jockey = true, Charger = true, Tongue = true }
		local clients = S.round({ map = S.opt("map", "Zombieville"), players = players })
		local director, infected = S.service("DirectorService"), S.service("InfectedService")
		local survivors = S.service("SurvivorService")
		if S.opt("difficulty", nil) then
			director:setDifficulty(S.opt("difficulty", nil))
		end
		local me = clients[1]
		local promised = rules ~= nil and players == 1

		local wave = 0
		local sides: { [number]: { vector } } = {}
		local specials, holders, close, most, together = 0, 0, 0, 0, 0
		local lastHolder = -math.huge -- when one was last up
		local spawn = infected.spawn
		function infected:spawn(kind, position, ...)
			local model = spawn(self, kind, position, ...)
			local root = me.root()
			if model and root and S.attr("FL_WavePhase") == "Active" then
				if kind == "Common" then
					sides[wave] = sides[wave] or {}
					local way = (position - root.Position) * vector.create(1, 0, 1)
					table.insert(sides[wave], vector.normalize(way))
				elseif not S.lib("Config/InfectedConfig").get(kind).isBoss then
					specials += 1
					if holds[kind] then
						holders += 1
						if S.now() - lastHolder < 20 then
							close += 1
						end
						if promised then
							S.expect(
								S.now() - lastHolder >= rules.HolderGap - 1,
								"wave %d: a %s %.0f s after the last one who holds",
								wave,
								kind,
								S.now() - lastHolder
							)
							S.expect(wave >= Modes.headcountRow(1).holdersFrom, "a %s in wave %d", kind, wave)
						end
					end
				end
			end
			return model
		end

		for _, c in clients do
			c.fight({ home = c.root().Position, sway = 1.5 })
		end
		S.ready(clients)
		local ended
		me.on("RoundEnded", function()
			ended = true
		end)
		local up, looks = 0, 0
		while not ended and S.now() < 1450 do
			S.wait(0.25)
			wave = S.attr("FL_WaveIndex")
			local now, held = 0, 0
			for kind in { Hunter = 1, Jockey = 1, Charger = 1, Tongue = 1, Boomer = 1, Spitter = 1 } do
				local n = infected:getCount(kind)
				now += n
				if holds[kind] then
					held += n
				end
			end
			if held > 0 then
				lastHolder = S.now()
			end
			most, together = math.max(most, now), math.max(together, held)
			if S.attr("FL_WavePhase") == "Active" then
				up, looks = up + infected:getCount("Common"), looks + 1
			end
			for _, c in clients do
				local state = c.state()
				if state == "Incapacitated" or state == "LedgeHanging" then
					survivors:revive(c.player, nil)
				elseif state == "Healthy" or state == "Hurt" then
					survivors:heal(c.player, 25, false, nil)
				elseif state == "Dead" then
					survivors:spawnSurvivor(c.player)
				end
			end
		end
		S.expect(ended, "the round is not over")

		for number = 1, 3 do
			local list = sides[number] or {}
			local furthest = 0
			for _, a in list do
				for _, b in list do
					furthest = math.max(furthest, math.deg(math.acos(math.clamp(vector.dot(a, b), -1, 1))))
				end
			end
			S.log("wave %d: %d Commons, %.0f degrees between the two furthest apart", number, #list, furthest)
			if promised then
				S.expect(#list >= 3, "wave %d has %d Commons", number, #list)
				S.expect(furthest < 90, "wave %d comes from two sides, %.0f degrees apart", number, furthest)
			end
		end
		if promised then
			S.expect(most <= 1, "%d specials at once", most)
		end

		-- A restock with nothing lying about puts a medkit out first, every time.
		if promised then
			local placer, level = S.service("ItemPlacer"), S.service("LevelService")
			local without = 0
			survivors:spawnSurvivor(me.player)
			S.wait(2)
			for _ = 1, 40 do
				placer:clearPlaced()
				level:restockItems()
				local found = 0
				for _, model in S.world():GetChildren() do
					if model:GetAttribute("FL_Slot") == "Health" then
						found += 1
					end
				end
				without += if found == 0 then 1 else 0
			end
			S.expect(without == 0, "%d of 40 restocks had no medkit", without)
		end
		S.log(
			"%d players: %d specials in the round, %d of them hold (%d within 20 s of another), up to %d at once and %d holding; %.1f Commons up on average; %d kills",
			players,
			specials,
			holders,
			close,
			most,
			together,
			up / math.max(looks, 1),
			me.get("Player", "RoundKills") or 0
		)
	end,
}
