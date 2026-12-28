--[[
	live — the game's real server and one real client in one run, talking to each other: what tape.luau writes down goes
	straight to play.luau, and what the client sends goes to the server. For scenes that press something and want to know
	what comes of it. A scene of it has boot=0.

		local live = loadchunk(readfile(CFG.rig .. "/wire/live.luau"), "=live")()(E, CFG, { map=, studio=, season= })
		live.start()                 -- the server; what the scene has to change in it before anybody comes, between here
		live.join("Ana", profile?)   -- and here: she is on her way; now E.boot()
		live.server.service("RoundService"), .lib(path), .attr(name, value?), .join(name) for others, .use("bots")
		live.ana                     -- her body and hands on the server (server/client.luau): walkTo, place, get
		live.behind(f)               -- runs f in the server's own time and waits for it
		live.errors()                -- what the server threw or warned about, as a list
]]

return function(E: any, CFG: any, options: any)
	local rig = CFG.rig
	local load = part -- the engine's own way, without the names a scene has
	local function part(path: string, ...)
		return load(rig .. "/" .. path .. ".luau")(...)
	end
	local config = { tree = CFG.tree, seed = options.seed or 1, assets = true, sink = nil :: any }
	for name, value in options do
		config[name] = value
	end
	local lines = {}
	config.sink = function(line)
		table.insert(lines, line)
	end
	config.of = options.of or "Ana"

	local back = keepVectors()
	local core = part("core/init", rig)
	back()
	local S, I = core.S, core.I
	local G = part("server/engine", core, rig, config)
	local maps = part("server/maps", core)
	local K = part("server/client", core, G)
	local Z = part("server/puzzles", core, G)
	G.K, G.maps, G.Z = K, maps, Z
	K.random = core.T.Random.new(4711)
	G.furnish = function()
		local folder = I.make("Folder", G.services.ServerStorage, "Maps")
		for _, id in maps.IDS do
			I.setParent(maps[id](), folder)
		end
	end
	local newBody = part("server/avatar", core)
	G.beforeBoot = function()
		if options.season then
			G.lib("Config/SeasonConfig").StartsAt = math.floor(S.epoch) - options.season * 86400
		end
		S.task.spawn(function()
			maps.assets(G, newBody)
		end)
	end

	local said = {}
	core.E.onWarn = function(text)
		if string.find(text, "src/%a+/[%w_/%.]+%.lua:%d+:") or string.find(text, "FAILED", 1, true) then
			table.insert(said, text)
		end
	end
	local L: any = { G = G }

	-- What a scenario has (server/main.luau), as far as bots and checks ask for it.
	local X: any = { E = G.X, G = G, config = config, K = K, puzzles = Z }
	L.server = X
	function X.expect(ok, format, ...)
		if not ok then
			table.insert(said, "EXPECT " .. string.format(format or "?", ...))
		end
		return ok
	end
	function X.till(f, seconds, what)
		local ends = S.now + seconds
		while S.now < ends do
			local value = f()
			if value then
				return value
			end
			S.sleep(0)
		end
		table.insert(said, "after " .. seconds .. " s still not: " .. tostring(what))
		return nil
	end
	X.wait = function(seconds)
		S.sleep(seconds)
	end
	X.now = function()
		return S.now
	end
	X.lib, X.module = G.lib, G.module
	X.service = function(name)
		return G.lib("Util/Registry").get(name)
	end
	X.opt = function(name, default)
		return if config[name] == nil then default else config[name]
	end
	X.attr = function(name, ...)
		if select("#", ...) > 0 then
			G.services.Workspace:SetAttribute(name, (...))
		end
		return G.services.Workspace:GetAttribute(name)
	end
	X.world = function()
		return G.services.Workspace
	end
	X.log = function(format, ...)
		print(string.format("[server %.1fs] ", S.now) .. string.format(format, ...))
	end
	X.printed = function()
		return nil
	end
	X.join = function(name, given)
		local client = G.join(name, given)
		K.equip(client)
		K.boot(client, given)
		return client
	end
	local used = {}
	X.use = function(name)
		used[name] = used[name] or part("scenarios/" .. name, X)
		return used[name]
	end

	local tape = part("wire/tape", core, G, rig, config)
	local wire
	local offset = 0
	function L.start()
		G.start()
		for _ = 1, 5 * S.hz do
			G.step()
		end
	end
	--[[ The real client's player joins. `profile`: what lies in the store for them. ]]
	function L.join(profile: any?)
		local userId = options.userId or 1001
		if profile then
			G.X.poke("FL_Profiles_v1", "player_" .. userId, profile)
		end
		-- Quiet: the first question is asked by the real client.
		L.ana = G.join(config.of, { quiet = true, userId = userId })
		K.equip(L.ana)
		wire = part("wire/play", E, lines)
		L.wire = wire
		offset = S.now
		wire.ahead = function(now)
			while S.now < now - 1e-6 do
				G.step()
			end
		end
		wire.start()
		E.onSend = function(name, ...)
			local count = select("#", ...)
			local args = { ... }
			for i = 1, count do
				args[i] = tape.unpack(wire.pack(args[i]))
			end
			L.ana.fire(name, table.unpack(args, 1, count))
			if L.onSend then
				L.onSend(name, ...)
			end
		end
		E.answers.RequestInitialState = function()
			local answer
			S.task.spawn(function()
				answer = tape.pack(L.ana.invoke("RequestInitialState"))
			end)
			while answer == nil do
				E.S.sleep(0.05)
			end
			return wire.unpack(answer)
		end
		L.ana.loaded = true
	end
	function L.behind(f)
		local done, value = false, nil
		S.task.spawn(function()
			value = f()
			done = true
		end)
		while not done do
			E.S.sleep(0.03)
		end
		return value
	end
	function L.errors(): { string }
		local out = table.clone(said)
		for _, each in S.errors do
			table.insert(out, each.message .. "\n" .. each.trace)
		end
		return out
	end
	return L
end
