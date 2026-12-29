--[[
	cost_evening — what an evening of eight costs a server: whole rounds by bots, one after the other on one server, kept
	alive so that each goes to its end. For every round: the processor's time for a second of play, rays and boxes, what
	goes over the wire to the clients and up from them (remotes by number and size, attributes that changed), the most
	infected at once; and back in the menu, after the garbage: memory, instances, connections. Runs on an older tree as
	well, which is what it is for: the same seed, one tree after the other. It fails only when a lobby keeps growing.

	    mode=Classic map=Zombieville players=8 rounds=3 help=1 wire=1 (every remote, by name)
]]

return {
	seconds = 20000,
	run = function(S)
		local bots, checks = S.use("bots"), S.use("checks")
		local core, W, G = S.G.core, S.G.W, S.G
		local GA = S.lib("Net/Attributes").Game
		local V = core.V
		local mode, map = S.opt("mode", "Classic"), S.opt("map", "Zombieville")

		local function cpu(): number
			local fields =
				string.split(string.match(readfile("/proc/self/stat") :: string, "%) (.*)$") :: string, " ")
			return (tonumber(fields[12]) + tonumber(fields[13])) / 100
		end
		local sum = { ray = 0, box = 0, down = 0, bytes = 0, up = 0, attr = 0 }
		local names, attributes = {}, {}
		local ray, box = W.ray, W.overlapBox
		W.ray = function(...)
			sum.ray += 1
			return ray(...)
		end
		W.overlapBox = function(...)
			sum.box += 1
			return box(...)
		end
		local before = G.onSend
		G.onSend = function(client, name, args)
			sum.down += 1
			local size = 0
			for i = 1, args.n do
				size += V.sizeOf(args[i])
			end
			sum.bytes += size
			local row = names[name] or { 0, 0 }
			names[name] = row
			row[1] += 1
			row[2] += size
			if before then
				before(client, name, args)
			end
		end
		local heard = core.I.heardAttribute
		core.I.heardAttribute = function(instance, name, value)
			sum.attr += 1
			attributes[name] = (attributes[name] or 0) + 1
			if heard then
				heard(instance, name, value)
			end
		end
		local function wires(): number
			local n = 0
			local function of(thing)
				for _, value in thing._p do
					if type(value) == "table" and rawget(value, "_list") then
						n += #value._list
					end
				end
			end
			for _, service in G.services do
				if type(service) == "table" and rawget(service, "_p") then
					of(service)
				end
			end
			for _, thing in G.services.ReplicatedStorage:GetDescendants() do
				of(thing)
			end
			for _, thing in G.services.Players:GetPlayers() do
				of(thing)
			end
			return n
		end

		local kept, clients = {}, nil
		for nr = 1, S.opt("rounds", 3) do
			for key in sum do
				sum[key] = 0
			end
			table.clear(names)
			table.clear(attributes)
			local began, from = S.now(), cpu()
			local help
			local out = bots.playRound({
				mode = mode,
				-- (Only for the first: after a round the vote has begun before a bot can say it. The same seed, the same maps.)
				map = if nr == 1 then map else nil,
				players = S.opt("players", 8),
				skill = S.opt("skill", 0.5),
				difficulty = S.opt("difficulty", nil),
				clients = clients,
				started = function(team)
					help = if S.opt("help", 1) == 1
						then checks.help(team.clients or clients or G.clients)
						else nil
				end,
			})
			local seconds, spent = S.now() - began, cpu() - from
			if help then
				help()
			end
			bots.stop(out.team)
			clients = out.clients
			S.log(
				"round %d: %s, wave %d, %.1f min, most %d infected; for a second: %.2f ms, %.0f rays, %.1f boxes, %.1f remotes down (%.2f KB), %.1f attributes",
				nr,
				tostring(out.outcome),
				out.wave,
				seconds / 60,
				out.most,
				spent / seconds * 1000,
				sum.ray / seconds,
				sum.box / seconds,
				sum.down / seconds,
				sum.bytes / seconds / 1024,
				sum.attr / seconds
			)
			if S.opt("wire", 0) == 1 then
				local rows = {}
				for name, row in names do
					table.insert(rows, string.format("%s %d/%.0fKB", name, row[1], row[2] / 1024))
				end
				for name, n in attributes do
					table.insert(rows, string.format("@%s %d", name, n))
				end
				table.sort(rows)
				S.log("wire: %s", table.concat(rows, ", "))
			end
			S.till(function()
				return S.attr(GA.RoundState) == "Lobby"
			end, 90, "the lobby after round " .. nr)
			-- (Nobody asks for the next one yet: a minute in the menu.)
			from = cpu()
			S.wait(60)
			local idle = (cpu() - from) / 60 * 1000
			for _ = 1, 3 do
				collectgarbage()
			end
			local row = { kb = gcinfo(), things = #G.game:GetDescendants(), wires = wires() }
			table.insert(kept, row)
			S.log(
				"  the menu after it: %.2f ms a second, %d KB, %d instances, %d connections",
				idle,
				row.kb,
				row.things,
				row.wires
			)
		end
		local n = #kept
		if n > 2 then
			S.expect(kept[n].wires <= kept[2].wires, "connections: %d, then %d", kept[2].wires, kept[n].wires)
			-- (Each map has a few hundred things of its own.)
			S.expect(
				kept[n].things <= kept[2].things + 1500,
				"instances: %d, then %d",
				kept[2].things,
				kept[n].things
			)
		end
	end,
}
