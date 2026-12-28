--[[
	campaign_short — a Campaign round starts with its film, the first light tower's puzzle is done by one player while
	the others keep the horde off, and the tower is lit.
]]

return {
	seconds = 1200,
	run = function(S)
		local clients = S.round({
			map = S.opt("map", "Clinton"),
			mode = "Campaign",
			players = S.opt("players", 3),
			difficulty = S.opt("difficulty", "Easy"),
		})
		S.expect(S.attr("FL_Mode") == "Campaign", "the mode is %s", tostring(S.attr("FL_Mode")))
		local home = clients[1].root().Position
		for _, c in clients do
			c.fight({ home = home, sway = 0.7, aim = "Head" })
		end
		S.till(function()
			return (S.attr("FL_CampaignTowersTotal") or 0) > 0
		end, 60, "the round has light towers")
		S.ready(clients, 120)
		local towers = S.puzzles.towers()
		S.expect(#towers >= 1, "there are %d towers", #towers)
		-- The team cannot lose here: this is about the tower.
		local survivors = S.service("SurvivorService")
		local over = false
		S.G.core.S.task.spawn(function()
			while not over do
				S.wait(0.5)
				for _, c in clients do
					local state = c.state()
					if state == "Incapacitated" then
						survivors:revive(c.player, nil)
					elseif state == "Healthy" or state == "Hurt" then
						survivors:heal(c.player, 30, false, nil)
					end
				end
			end
		end)
		local index = S.till(function()
			local target = S.attr("FL_CampaignTarget")
			return target and target > 0 and target
		end, 120, "a tower is marked as the next one")
		if not index then
			over = true
			return
		end
		local tower = S.puzzles.towers()[index]
		S.till(function()
			return tower:GetAttribute("FL_TowerState") ~= "Locked"
		end, 120, "the tower can be worked on")
		S.log(
			"tower %d is %s: %s",
			index,
			tostring(tower:GetAttribute("FL_TowerState")),
			tostring(tower:GetAttribute("FL_TowerPuzzle"))
		)
		local worker = clients[1]
		worker.home = nil
		local last
		S.expect(
			S.puzzles.solveTower(worker, index, 240, function(format, ...)
				local line = string.format(format, ...)
				if line ~= last then
					last = line
					S.log("%s", line)
				end
			end),
			"the puzzle of tower %d (%s) was not done",
			index,
			tostring(tower:GetAttribute("FL_TowerPuzzle"))
		)
		-- Now it wants somebody in its ring.
		local at = tower:GetPivot().Position
		for i, c in clients do
			c.home = nil
			c.head(at + vector.create(5 * math.cos(i * 2), 0, 5 * math.sin(i * 2)), 3)
		end
		S.till(function()
			return tower:GetAttribute("FL_TowerEverLit") == true
		end, 300, "the tower is lit")
		S.expect(
			(S.attr("FL_CampaignTowersLit") or 0) >= 1,
			"%s towers are lit",
			tostring(S.attr("FL_CampaignTowersLit"))
		)
		over = true
	end,
}
