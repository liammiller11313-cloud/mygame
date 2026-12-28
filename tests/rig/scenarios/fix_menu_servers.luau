--[[
	fix_menu_servers — the list of servers is the best of all there are. A busy evening: seventy servers of CLASSIC with
	more people on each than on the nine that play VERSUS, which come last in what Roblox keeps. Whoever asks for VERSUS
	sees those nine, first the ones that have not begun, then the fuller ones, and can go to each of them. Of CLASSIC they
	see the two dozen best, each once, in the same order; and with nobody else about, nothing.
]]

return {
	seconds = 300,
	run = function(S)
		local GameModes = S.lib("Config/GameModeConfig")
		local MM = GameModes.Matchmaking
		local c = S.join("Ana")
		S.till(function()
			return c.loaded
		end, 30, "loaded")
		local kept = {}
		S.E.memory[MM.MemoryStoreMapName] = kept
		local function server(id: string, mode: string, state: string, players: number, wave: number?)
			kept[id] = {
				value = { jobId = id, mode = mode, state = state, players = players, waveIndex = wave or 0 },
				sortKey = players,
				ends = math.huge,
			}
		end
		local function list(mode: string): { any }
			local before = c.count.ServerListUpdated or 0
			S.wait(3)
			c.fire("RequestServerList", mode)
			S.till(function()
				return (c.count.ServerListUpdated or 0) > before
			end, 10, "the list comes")
			return c.last.ServerListUpdated[1].servers
		end
		local function ids(rows: { any }): string
			local out = {}
			for _, row in rows do
				table.insert(out, row.jobId)
			end
			return table.concat(out, " ")
		end

		S.expect(#list("Classic") == 0, "servers where there are none")

		for index = 1, 70 do
			-- One in ten has not begun.
			local waits = index % 10 == 0
			server(
				string.format("classic%02d", index),
				"Classic",
				if waits then "Lobby" else "InProgress",
				2 + index % 6,
				if waits then 0 else index % 5 + 1
			)
		end
		server("versus-a", "Versus", "InProgress", 1, 1)
		server("versus-b", "Versus", "Lobby", 1)
		for index = 1, 6 do
			server("versus-" .. index, "Versus", "InProgress", 1, 1)
		end
		server("versus-late", "Versus", "InProgress", 1, 14)
		server("versus-full", "Versus", "Lobby", GameModes.Versus.MaxPlayers)

		local rows = list("Versus")
		S.log("VERSUS: %s", ids(rows))
		S.expect(#rows == 8, "%d of 8 servers with VERSUS are on the list", #rows)
		S.expect(rows[1] and rows[1].jobId == "versus-b", "first the one that has not begun")

		rows = list("Classic")
		S.log("CLASSIC: %s", ids(rows))
		S.expect(#rows == MM.ListShown, "%d servers with CLASSIC are shown", #rows)
		local seen, begun, last = {}, false, math.huge
		for _, row in rows do
			S.expect(not seen[row.jobId], "%s is on it twice", row.jobId)
			seen[row.jobId] = true
			if row.state ~= "Lobby" and not begun then
				begun, last = true, math.huge
			end
			S.expect(
				row.state ~= "Lobby" or not begun,
				"%s waits and comes after one that has begun",
				row.jobId
			)
			S.expect(row.players <= last, "%s is fuller than the one before it", row.jobId)
			last = row.players
		end
		local waiting = 0
		for index = 10, 70, 10 do
			waiting += if seen["classic" .. index] then 1 else 0
		end
		S.expect(waiting == 7, "%d of the 7 that have not begun are shown", waiting)

		-- A store that says nothing is an empty list, and no error.
		S.E.memoryDown = true
		S.expect(#list("Versus") == 0, "a list out of a store that is down")
		S.E.memoryDown = false

		-- And the last of them can be gone to.
		list("Versus")
		c.fire("RequestMode", "Versus", "versus-6")
		S.wait(2)
		local went = S.E.teleports[#S.E.teleports]
		S.expect(went ~= nil, "nobody was sent anywhere")
	end,
}
