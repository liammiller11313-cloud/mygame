--[[
	lootrooms — the objective of each map, done by one player on foot while a friend keeps the horde off: Clinton's
	code, Zombieville's generators, the Backrooms' fuse boxes, the Crossroads beacons. The room opens, and the pile of
	money in it can be taken.
]]

return {
	seconds = 5000,
	run = function(S)
		local first = true
		local maps = if S.opt("map", nil)
			then { S.opt("map", nil) }
			else { "Clinton", "Zombieville", "Crossroads", "Backrooms" }
		for _, map in maps do
			if not first then
				S.restart()
			end
			first = false
			S.puzzles.watchDeals()
			local clients = S.round({ map = map, players = 2, difficulty = "Easy" })
			local worker, guard = clients[1], clients[2]
			for _, c in clients do
				c.fight({ sway = 0.7, aim = "Head" })
			end
			S.ready(clients)
			local survivors = S.service("SurvivorService")
			local over = false
			S.G.core.S.task.spawn(function()
				while not over do
					S.wait(0.4)
					for _, c in clients do
						local state = c.state()
						if state == "Incapacitated" or state == "LedgeHanging" then
							survivors:revive(c.player, nil)
						elseif state == "Healthy" or state == "Hurt" then
							survivors:heal(c.player, 40, false, nil)
						elseif state == "Pinned" and c == worker then
							survivors:clearPinned(c.player)
						end
						if c == guard and worker.root() and guard.root() and not guard.going then
							if vector.magnitude(worker.root().Position - guard.root().Position) > 25 then
								guard.head(worker.root().Position, 8)
							end
						end
					end
				end
			end)
			local from = S.now()
			S.expect(
				S.puzzles.openLootRoom(worker, 600, function(...)
					S.log(...)
				end),
				"the loot room of %s did not open",
				map
			)
			S.log("%s: open after %.0f s", map, S.now() - from)
			over = true
			S.wait(1)
		end
	end,
}
