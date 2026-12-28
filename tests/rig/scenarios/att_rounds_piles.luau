--[[
	att_rounds_piles — what is left lying about after a round. Six rounds one after the other on one map, with two people
	who stay and two guests who are new every time, one of whom leaves in the middle; the breaks with jobs, boards and
	finds in them are jumped to. After each round, back in the lobby, everything is counted: instances by where they are,
	connections, waiting threads, memory. The first two rounds may add what is made once; after that nothing may grow with
	every round.

	    rounds=6 mode=Classic map=Zombieville list=1
]]

return {
	seconds = 9000,
	run = function(S)
		local GA = S.lib("Net/Attributes").Game
		local mode, map = S.opt("mode", "Classic"), S.opt("map", "Zombieville")
		local round = S.service("RoundService")
		local core = S.G.core
		local Registry = S.lib("Util/Registry")

		local function count()
			local out = {}
			local function add(key, n)
				out[key] = (out[key] or 0) + n
			end
			for _, name in
				{
					"Workspace",
					"ReplicatedStorage",
					"ServerStorage",
					"Lighting",
					"ServerScriptService",
					"Players",
					"SoundService",
					"Debris",
				}
			do
				local service = S.G.services[name]
				for _, child in service:GetChildren() do
					local list = child:GetDescendants()
					add(
						"instances " .. name .. "." .. (if name == "Players" then "(each)" else child.Name),
						#list + 1
					)
				end
			end
			-- Connections of everything that stands anywhere, and of the services themselves.
			local function wires(thing, key)
				for name, value in thing._p do
					if type(value) == "table" and rawget(value, "_list") then
						add("wires " .. key .. "." .. tostring(name), #value._list)
					end
				end
			end
			for name, service in S.G.services do
				if type(service) == "table" and rawget(service, "_p") then
					wires(service, name)
				end
			end
			for _, thing in S.G.services.ReplicatedStorage:GetDescendants() do
				wires(thing, thing.Name)
			end
			for _, thing in S.G.services.Players:GetPlayers() do
				wires(thing, "a player")
			end
			-- What the services show of themselves: how much is in each of their own tables, and who listens.
			local seen = {}
			local function deep(value, key, level)
				if type(value) ~= "table" or seen[value] or rawget(value, "_p") or level > 4 then
					return
				end
				seen[value] = true
				local n = 0
				for k, v in value do
					n += 1
					if type(v) == "table" and (level < 2 or type(k) == "string") then
						deep(v, key .. "." .. tostring(k), level + 1)
					end
				end
				add("table " .. key, n)
			end
			for _, name in S.names do
				local service = Registry.find(name)
				if service then
					deep(service, name, 0)
				end
			end
			for _ = 1, 40 do
				gcstep(100000)
			end
			out["memory KB"] = math.floor(gcinfo())
			return out
		end
		local names = {}
		local source = readfile((S.config.tree :: string) .. "/src/server/init.server.lua") or ""
		for name in string.gmatch(source, '"([%w/]+)"') do
			local short = string.match(name, "([%w]+)$")
			if short then
				table.insert(names, short)
			end
		end
		S.names = names

		local stay = { S.join("Ana"), S.join("Ben") }
		local snaps = {}
		for nr = 1, S.opt("rounds", 6) do
			local guests = { S.join("Guest" .. nr), S.join("Visitor" .. nr) }
			S.wait(3)
			for _, c in { stay[1], stay[2], guests[1], guests[2] } do
				c.fire("RequestMode", mode)
				c.fire("CastMapVote", map)
			end
			S.till(function()
				for _, c in { stay[1], stay[2], guests[1], guests[2] } do
					c.fire("CastMapVote", map)
				end
				S.wait(1)
				return S.attr(GA.RoundState) == "Starting" or S.attr(GA.RoundState) == "InProgress"
			end, 90, "round " .. nr)
			S.till(function()
				stay[1].fire("SetReady", true)
				stay[2].fire("SetReady", true)
				guests[1].fire("SetReady", true)
				guests[2].fire("SetReady", true)
				S.wait(0.5)
				return S.attr(GA.WavePhase) == "Active"
			end, 150, "the first wave of round " .. nr)
			local help = S.use("checks").help(stay)
			local team = S.use("bots").team({ stay[1], stay[2] }, { skill = 0.8 })
			S.wait(25)
			S.leave(guests[1])
			for _, wave in { 3, 7, 9 } do
				if mode == "Classic" and round.skipTo and S.opt("skip", 1) == 1 then
					round:skipTo(wave)
				end
				S.wait(45)
				if wave == 7 then
					guests[2].fire("LeaveMatch")
				end
			end
			help()
			S.use("bots").stop(team)
			S.expect(
				S.attr(GA.RoundState) == "InProgress",
				"round %d ended by itself (%s)",
				nr,
				S.attr(GA.RoundState)
			)
			round:endRound("TeamWipe")
			S.till(function()
				return S.attr(GA.RoundState) == "Lobby"
			end, 60, "the lobby after round " .. nr)
			S.leave(guests[2])
			S.wait(60)
			snaps[nr] = count()
		end

		-- Grown between each two of the last rounds, and by no less at the end than at first: it piles up.
		local keys, last = {}, #snaps
		for _, snap in snaps do
			for key in snap do
				keys[key] = true
			end
		end
		local sorted = {}
		for key in keys do
			table.insert(sorted, key)
		end
		table.sort(sorted)
		for _, key in sorted do
			local row, always = {}, true
			for i = 1, last do
				local n = snaps[i][key] or 0
				table.insert(row, tostring(n))
				if i > 2 and n <= (snaps[i - 1][key] or 0) then
					always = false
				end
			end
			if S.opt("list", 0) == 1 and row[1] ~= row[last] then
				S.log("%s: %s", key, table.concat(row, " "))
			end
			-- (AudioService keeps when each sound was last heard from each place that is still there.)
			if key ~= "memory KB" and not string.find(key, "_retrigger", 1, true) then
				S.expect(not always, "%s grows with every round: %s", key, table.concat(row, " "))
			end
		end
		S.log(
			"memory: %d KB after round 2, %d KB after round %d",
			snaps[2]["memory KB"],
			snaps[last]["memory KB"],
			last
		)
	end,
}
