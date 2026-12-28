--[[
	events — every random event of EventConfig once, started by the tester's switch (FL_DebugEvent) in a round that runs.
	Each has to start, be told to the players, last no longer than it says, end by itself and leave the lamps as they
	were. An event that a map cannot have is tried on the next map; one that no map can have is a fault.
]]

return {
	seconds = 6000,
	config = { studio = true },
	run = function(S)
		local checks = S.use("checks")
		local EventConfig = S.lib("Config/EventConfig")
		local left = {}
		for _, definition in EventConfig.Definitions do
			if S.opt("event", definition.id) == definition.id then
				table.insert(left, definition)
			end
		end
		S.expect(S.opt("event", nil) or #left >= 10, "there are only %d events", #left)
		local why = {}

		local function lamps(): (number, number)
			local n, on = 0, 0
			for _, thing in S.world():GetDescendants() do
				if thing:IsA("Light") then
					n += 1
					if thing.Enabled then
						on += 1
					end
				end
			end
			return n, on
		end

		local clients
		for index, map in { "Zombieville", "Clinton", "Crossroads", "Backrooms" } do
			if #left == 0 then
				break
			end
			if index > 1 then
				S.restart()
			end
			clients = S.round({ map = map, mode = S.opt("mode", "Campaign"), players = 2 })
			S.ready(clients, 100)
			S.till(function()
				return S.attr("FL_RoundState") == "InProgress" and S.attr("FL_WavePhase") ~= "Prep"
			end, 120, "the round runs")
			S.expect(checks.switch("God:on"))
			local home = clients[1].root().Position
			for _, c in clients do
				c.fight({ home = home, sway = 1, aim = "Head" })
			end
			for i = #left, 1, -1 do
				local definition = left[i]
				-- Another one may be on by itself: it is waited for.
				S.till(function()
					return (S.attr("FL_EventId") or "") == ""
				end, 200, "the last event is over")
				if S.attr("FL_RoundState") ~= "InProgress" then
					break
				end
				-- The few that are about the horde need one; the others are quicker without.
				checks.switch(if definition.id == "ZombieSurge" then "Calm:off" else "Calm:on")
				local told = clients[1].count.RandomEvent or 0
				local had, lit = lamps()
				local took, line
				for _ = 1, 12 do
					took, line = checks.event(definition.id)
					if took then
						break
					end
					S.wait(3)
				end
				if not took then
					why[definition.id] = map .. ": " .. line
					continue
				end
				table.remove(left, i)
				local from = S.now()
				local seen = S.attr("FL_EventId") == definition.id
				local most = 0
				while S.now() < from + definition.duration + 60 do
					S.wait(0.5)
					local id = S.attr("FL_EventId") or ""
					seen = seen or id == definition.id
					most = math.max(most, S.attr("FL_InfectedAlive") or 0)
					-- Some begin with a howl or a silence, and have their name on the round only after it.
					if id ~= definition.id and (seen or S.now() > from + 15) then
						break
					end
				end
				local lasted = S.now() - from
				S.log("%s on %s: %.0f s of %d", definition.id, map, lasted, definition.duration)
				S.expect(seen, "%s never had its name on the round", definition.id)
				S.expect(lasted < definition.duration + 50, "%s does not end", definition.id)
				S.expect(
					(clients[1].count.RandomEvent or 0) > told,
					"the players were told nothing of %s",
					definition.id
				)
				S.wait(8)
				local has, on = lamps()
				if has == had then
					S.expect(
						math.abs(on - lit) <= 2,
						"%s: %d of %d lamps were on, now %d",
						definition.id,
						lit,
						had,
						on
					)
				end
			end
			checks.switch("God:off")
			checks.switch("Calm:off")
			if S.attr("FL_RoundState") == "InProgress" then
				S.expect(checks.switch("EndRound:wipe"))
			end
			checks.menu(clients)
		end
		for _, definition in left do
			S.expect(false, "%s never started: %s", definition.id, tostring(why[definition.id]))
		end
	end,
}
