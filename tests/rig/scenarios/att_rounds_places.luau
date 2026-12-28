--[[
	att_rounds_places — where eight people are put down, on every map and in both of the modes for a team: at the start,
	coming late, back in a break after a death, back after a dropped line, and got up by a defibrillator. Nobody inside
	somebody, in a wall, in the air or under the floor.

	    maps=Zombieville,Clinton,Crossroads,Backrooms modes=Classic,Campaign players=7
]]

return {
	seconds = 6000,
	run = function(S)
		local GA = S.lib("Net/Attributes").Game
		local FLAT = vector.create(1, 0, 1)
		local survivors = nil
		local names = { "Ana", "Ben", "Cat", "Dan", "Eve", "Fay", "Gil", "Hal" }
		local function look(clients, when)
			local list = {}
			for _, c in clients do
				local root = c.root()
				if root and not c.gone and c.state() ~= "Dead" then
					local at = root.Position
					if S.opt("list", 0) == 1 then
						S.log("%s: %s at %.1f %.1f %.1f", when, c.name, at.x, at.y, at.z)
					end
					for _, other in list do
						local gap = at - other.root().Position
						S.expect(
							vector.magnitude(gap * FLAT) > 1.9 or math.abs(gap.y) > 4,
							"%s: %s and %s stand in each other (%.1f)",
							when,
							c.name,
							other.name,
							vector.magnitude(gap * FLAT)
						)
					end
					table.insert(list, c)
					local bodies = {}
					for _, each in S.G.clients do
						table.insert(bodies, each.body())
					end
					table.insert(bodies, S.world():FindFirstChild("Infected"))
					local ray = S.G.core.T.RaycastParams.new()
					ray.FilterDescendantsInstances = bodies
					ray.RespectCanCollide = true
					local floor = S.world():Raycast(at, vector.create(0, -7, 0), ray)
					S.expect(
						floor ~= nil,
						"%s: %s has no floor (%.0f, %.0f, %.0f)",
						when,
						c.name,
						at.x,
						at.y,
						at.z
					)
					local room = S.G.core.T.OverlapParams.new()
					room.FilterDescendantsInstances = bodies
					room.RespectCanCollide = true
					local hit = S.world():GetPartBoundsInBox(
						S.G.core.T.CFrame.new(at.x, at.y + 0.6, at.z),
						vector.create(1.2, 2.4, 1.2),
						room
					)
					S.expect(
						#hit == 0,
						"%s: %s stands in %s",
						when,
						c.name,
						hit[1] and hit[1]:GetFullName() or ""
					)
				end
			end
			return #list
		end
		local clients
		for _, mode in string.split(S.opt("modes", "Classic,Campaign"), ",") do
			for _, map in string.split(S.opt("maps", "Zombieville,Clinton,Crossroads,Backrooms"), ",") do
				local list = {}
				for i = 1, S.opt("players", 7) do
					list[i] = names[i]
				end
				clients = S.round({ map = map, mode = mode, players = list })
				survivors = S.service("SurvivorService")
				local tag = mode .. " on " .. map
				S.till(function()
					for _, c in clients do
						if not c.root() then
							return false
						end
					end
					return true
				end, 40, tag .. ": a body for everybody")
				S.wait(0.6)
				look(clients, tag .. ", the start")
				S.service("DirectorService"):setPaused(true)
				local late = S.join("Hal")
				S.till(function()
					return late.loaded
				end, 20, "the late one has loaded")
				late.fire("RequestMode", mode)
				S.ready(clients, 100)
				S.till(function()
					return S.attr(GA.WavePhase) == "Active"
				end, 90, tag .. ": wave 1")
				S.wait(2)
				-- Two die, one drops out; the next break brings them back, all at the place where the others stand.
				survivors:kill(clients[2].player, nil)
				survivors:kill(clients[3].player, nil)
				S.leave(clients[4])
				clients[4] = S.join(names[4])
				S.till(function()
					return clients[4].loaded
				end, 20, "the one who dropped out is back")
				clients[4].fire("RequestMode", mode)
				S.wait(1)
				local all = table.clone(clients)
				table.insert(all, late)
				-- A defibrillator: where the helper kneels.
				local at = clients[5].root().Position
				survivors:kill(clients[6].player, nil)
				clients[1].place(at + vector.create(0, -2.5, 3))
				S.wait(0.3)
				survivors:defibrillate(clients[6].player, clients[1].player)
				S.wait(0.5)
				if clients[6].root() then
					look(all, tag .. ", after a defibrillator")
				end
				S.till(function()
					S.service("InfectedService"):despawnAll()
					S.wait(0.5)
					return S.attr(GA.WavePhase) == "Breather"
				end, 300, tag .. ": the break")
				S.till(function()
					for _, c in all do
						if not c.root() or c.state() == "Dead" then
							return false
						end
					end
					return true
				end, 20, tag .. ": everybody is back in the break")
				S.wait(0.2)
				local count = look(all, tag .. ", the break")
				S.log("%s: %d looked at", tag, count)
				for _, c in table.clone(S.G.clients) do
					S.leave(c)
				end
				S.wait(5)
			end
		end
	end,
}
