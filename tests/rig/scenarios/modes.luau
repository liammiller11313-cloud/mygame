--[[
	modes — every mode on every map: Classic, Campaign, Versus and EVERY MAN FOR THEMSELVES each start on Zombieville,
	Clinton, Crossroads and the Backrooms and run for a while with bots that fight, each on a server of its own. Then
	Classic and Campaign on maps that have nothing in them (`bare`), where every fallback of the game has to do.

	`map=` and `mode=` take one of each only; `for=` is how many seconds of each round are played.
]]

return {
	seconds = 9000,
	run = function(S)
		local MapConfig = S.lib("Config/MapConfig")
		local maps, modes = {}, { "Classic", "Campaign", "Versus", "EveryMan" }
		for _, map in MapConfig.Maps do
			table.insert(maps, map.id)
		end
		if S.opt("map", nil) then
			maps = { S.opt("map", nil) }
		end
		if S.opt("mode", nil) then
			modes = { S.opt("mode", nil) }
		end
		local GA = S.lib("Net/Attributes").Game
		local first = true
		local function play(map, mode)
			if not first then
				S.restart()
			end
			first = false
			local errors = S.errors()
			local clients = S.round({ map = map, mode = mode, players = 4 })
			for i, c in clients do
				c.fight({ home = c.root() and c.root().Position, sway = 0.8, aim = "Head" })
				if mode == "Versus" and c.get("Player", "VersusRole") == "Infected" then
					S.G.core.S.task.spawn(function()
						while not c.gone do
							c.fire("RequestInfectedSpawn", ({ "Hunter", "Boomer", "Charger", "Tongue" })[i])
							S.wait(3)
						end
					end)
				end
			end
			S.ready(clients, 40)
			local most = 0
			local ends = S.now() + S.opt("for", 60)
			while S.now() < ends do
				S.wait(1)
				most = math.max(most, S.attr(GA.InfectedAlive) or 0)
			end
			S.log(
				"%s on %s: wave %s, up to %d infected, %d new errors",
				mode,
				map,
				tostring(S.attr(GA.WaveIndex)),
				most,
				S.errors() - errors
			)
			S.expect(S.attr(GA.Mode) == mode, "%s on %s became %s", mode, map, tostring(S.attr(GA.Mode)))
			S.expect(most > 0, "no infected in %s on %s", mode, map)
		end
		for _, map in maps do
			for _, mode in modes do
				play(map, mode)
			end
		end
		if not S.opt("map", nil) and not S.opt("mode", nil) then
			S.config.maps = "bare"
			play("Clinton", "Classic")
			play("Zombieville", "Campaign")
		end
	end,
}
