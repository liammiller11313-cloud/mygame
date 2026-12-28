--[[
	special_whole — a whole round played by bots who all carry the LAMPLIGHTER and the FOURTH OF JULY, the passes bought
	and both in the loadout: that it is played to its end, that there are never more flames than there may be, that none
	and no rocket is left when it is over, and that the books are right. And what it costs: the last line says how much of
	the machine a second of the round took, to be held against the same round with `guns=plain` (the M4A1 and the M9).
	  mode=Classic or Campaign      map=      players=4      guns=both or plain      signals=
	`guns=plain` runs on a tree without the two as well: server.py <tree> <this file> guns=plain
]]

local LAMP, FIREWORK = "Lamplighter", "FourthOfJuly"
return {
	seconds = 2600,
	cpu = 1500,
	before = function(S)
		if S.opt("guns", "both") == "both" then
			local folder = S.opt("tree") .. "/tests/rig/scenarios/"
			loadchunk(readfile(folder .. "special_lib.luau"), "=special_lib")()(S).on = true
		end
	end,
	run = function(S)
		local bots, checks = S.use("bots"), S.use("checks")
		local both = S.opt("guns", "both") == "both"
		local mode = S.opt("mode", "Classic")
		local profiles = S.service("ProfileService")
		local clients = {}
		local Passes = S.lib("Config/PassConfig")
		local Tags = S.G.game:GetService("CollectionService")
		local Attributes = S.lib("Net/Attributes")
		for index = 1, S.opt("players", 4) do
			local id = 90300 + index
			if both then
				S.E.give(id, Passes.forWeapon(LAMP).gamePassId)
				S.E.give(id, Passes.forWeapon(FIREWORK).gamePassId)
			end
			clients[index] = S.join(({ "Ana", "Ben", "Cat", "Dan" })[index] or "P" .. index, { userId = id })
		end
		for _, c in clients do
			S.till(function()
				return profiles:isReady(c.player)
					and (not both or profiles:holds(c.player, LAMP) and profiles:holds(c.player, FIREWORK))
			end, 60, c.name .. " has what was bought")
			if not both then
				for _, id in { "M4A1", "M9" } do
					profiles:grantWeapon(c.player, id)
				end
			end
			c.fire("SetLoadout", {
				index = 1,
				slots = {
					Primary = if both then LAMP else "M4A1",
					Secondary = if both then FIREWORK else "M9",
					Melee = "Knife",
				},
			})
			c.fire("SetActiveLoadout", 1)
		end
		S.wait(1)
		local flames = if both then S.service("FlameService") else nil
		local books, watch, stop
		local most, rockets, shots = 0, 0, {}
		S.service("BallisticsService").fired:connect(function(_, id)
			if type(id) == "string" then
				shots[id] = (shots[id] or 0) + 1
			end
		end)
		local kept = 0
		local out = bots.playRound({
			clients = clients,
			mode = mode,
			map = S.opt("map", "Zombieville"),
			skill = S.opt("skill", 0.6),
			limit = 1300,
			started = function(team)
				books = checks.books(team.clients)
				watch = checks.watch(team.clients)
				stop = checks.help(team.clients)
			end,
			every = function()
				if flames then
					most = math.max(most, flames:getCount())
					rockets = math.max(rockets, #Tags:GetTagged(Attributes.FireworkTag))
				end
				if clients[1].get("Loadout", "PrimaryId") == (if both then LAMP else "M4A1") then
					kept += 1
				end
			end,
		})
		stop()
		watch.stop()
		S.expect(out.won, "the round ended as %s in wave %d", out.outcome, out.wave)
		S.expect(kept > 100, "Ana had her gun for %d half seconds", kept)
		local kills, words = 0, {}
		for _, row in out.players do
			kills += row.kills
		end
		for id, count in shots do
			table.insert(words, count .. " " .. id)
		end
		S.log(
			"%s %.1f min, %d kills, at the most %d flames and %d rockets; shots: %s",
			out.outcome,
			out.minutes,
			kills,
			most,
			rockets,
			table.concat(words, ", ")
		)
		if flames then
			S.expect(most > 0 and most <= 30, "%d flames at once", most)
			S.expect(rockets <= #clients, "%d rockets at once", rockets)
			-- (Whoever is left may shoot over the poster. That burns down by itself.)
			bots.stop(out.team)
			S.wait(9)
			S.expect(flames:getCount() == 0, "%d flames after the round", flames:getCount())
			S.expect(#Tags:GetTagged(Attributes.FlameTag) == 0, "and their parts")
			S.expect(#Tags:GetTagged(Attributes.FireworkTag) == 0, "a rocket after the round")
		end
		books.check(true)
		if not flames then
			bots.stop(out.team)
		end
		if both then
			for _, c in clients do
				if not c.gone then
					S.expect(
						profiles:holds(c.player, LAMP) and profiles:holds(c.player, FIREWORK),
						"a pass is gone"
					)
				end
			end
		end
	end,
}
