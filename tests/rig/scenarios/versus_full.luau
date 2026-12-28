--[[
	versus_full — a whole Versus match played by bots: the first half, the change of sides, the second half, a result
	that names a winner by the points, and the menu.
]]

return {
	seconds = 3600,
	run = function(S)
		local bots, checks = S.use("bots"), S.use("checks")
		local clients = S.round({
			mode = "Versus",
			map = S.opt("map", "Zombieville"),
			players = 4,
			difficulty = S.opt("difficulty", nil),
		})
		local books, watch = checks.books(clients), checks.watch(clients)
		local ends = {}
		clients[1].on("RoundEnded", function(payload)
			table.insert(ends, payload)
		end)
		local results = {}
		for _, c in clients do
			c.on("Subtitle", function(payload)
				if type(payload) == "table" and string.find(tostring(payload.text), "^MATCH ") then
					results[c] = payload.text
				end
			end)
		end
		local function sides(): string
			local out = {}
			for i, c in clients do
				out[i] = c.get("Player", "VersusRole") or "?"
			end
			return table.concat(out, " ")
		end
		local first = sides()
		S.log("the sides: %s", first)
		S.expect(string.find(first, "Infected") and string.find(first, "Survivor"), "the sides are %s", first)
		local team = bots.team(clients, { skill = S.opt("skill", 0.5) })
		local took = 0
		-- How often somebody of the infected side was in a body of the horde.
		S.G.core.S.task.spawn(function()
			local versus = S.service("VersusService")
			while team.bots[1].on do
				S.wait(1)
				for _, c in clients do
					if not c.gone and versus:getControlledModel(c.player) then
						took += 1
					end
				end
			end
		end)
		if not S.till(function()
			return #ends >= 1
		end, 1500, "the first half is over") then
			return
		end
		S.log("the first half: %s after %.0f s", ends[1].outcome, ends[1].elapsed)
		S.expect(ends[1].halfTime == true, "the end of the first half is not called half time")
		S.expect(took > 5, "nobody was ever in a body of the infected side")
		if
			not S.till(function()
				return S.attr("FL_RoundState") == "InProgress" and sides() ~= first
			end, 120, "the second half begins with the sides changed")
		then
			return
		end
		S.log("the sides now: %s", sides())
		for i, c in clients do
			S.expect(
				(c.get("Player", "VersusRole") == "Infected") ~= (string.split(first, " ")[i] == "Infected"),
				"%s is on the same side twice",
				c.name
			)
		end
		S.till(function()
			for _, c in clients do
				if c.get("Player", "VersusRole") == "Survivor" and not c.root() then
					return false
				end
			end
			return true
		end, 30, "the new survivors have bodies")
		S.till(function()
			return #ends >= 2
		end, 1500, "the second half is over")
		watch.stop()
		if not ends[2] then
			return
		end
		S.log("the second half: %s after %.0f s", ends[2].outcome, ends[2].elapsed)
		S.expect(not ends[2].halfTime, "the end of the match is called half time")
		S.wait(1)
		local told = { WON = 0, LOST = 0 }
		for _, c in clients do
			S.expect(results[c] ~= nil, "%s was not told how the match ended", c.name)
			S.log("%s reads: %s", c.name, tostring(results[c]))
			local word, mine, theirs = string.match(results[c] or "", "MATCH (%u+)%D+(%d+) to (%d+)")
			word = word or string.match(results[c] or "", "MATCH (%u+)")
			if word == "WON" or word == "LOST" then
				told[word] += 1
				mine, theirs = tonumber(mine), tonumber(theirs)
				S.expect(
					mine and theirs and (mine > theirs) == (word == "WON"),
					"%s is told %s",
					c.name,
					results[c]
				)
			end
		end
		S.expect(
			told.WON == told.LOST
				and (told.WON == 2 or string.find(results[clients[1]] or "", "DRAWN") ~= nil),
			"%d of four players won the match and %d lost it",
			told.WON,
			told.LOST
		)
		for _, c in clients do
			local row = books.rows[c.player]
			S.expect(row.cards == 2, "%s was paid %d times for two halves", c.name, row.cards)
		end
		bots.stop(team)
		checks.menu(clients, ends[2].outcome == "Victory")
	end,
}
