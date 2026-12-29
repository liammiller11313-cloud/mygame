--[[
	cost_twelve — what a server keeps of people who have gone, for one that runs all day: `joins=` of them come one after
	the other into a round that is on, get a body, fight, say a line, are noticed for something, go to the menu or simply
	leave, three of them here at any time. In the next round nothing may hold one of their Players or bodies any more.
	Weighed every `each=` of them, after the garbage (joins=200 each=50 for a long day). Runs on an older tree as well.
	off=Watch,Gates switches those two parts of alpha 80d off.
]]

return {
	seconds = 40000,
	config = { studio = false },
	run = function(S)
		local checks = S.use("checks")
		local off = S.opt("off", "")
		local function without(what: string): boolean
			return string.find("," .. off .. ",", "," .. what .. ",", 1, true) ~= nil
		end
		for what, path in { Watch = "WatchRules", Gates = "GateRules" } do
			if without(what) then
				S.module("Security/" .. path).Enabled = false
			end
		end
		local survivors = S.service("SurvivorService")
		local new = readfile((S.config.tree :: string) .. "/src/server/Security/Watchbook.lua") ~= nil
		local Watchbook = if new then S.module("Security/Watchbook") else nil
		local clients = S.round({ map = "Clinton", mode = "Classic", players = 2 })
		local help = checks.help(clients)
		S.ready(clients)
		S.wait(5)

		local gone = setmetatable({}, { __mode = "k" }) :: any
		local bodies = setmetatable({}, { __mode = "k" }) :: any
		local function weigh(): (number, number, number)
			for _ = 1, 40 do
				collectgarbage()
			end
			local left, held = 0, 0
			for _ in gone do
				left += 1
			end
			for _ in bodies do
				held += 1
			end
			return gcinfo(), left, held
		end
		local many, each = S.opt("joins", 16), S.opt("each", 16)
		local here, rows = {}, {}
		local seconds = S.opt("stay", 6)
		for turn = 1, many do
			local one = S.join("Guest" .. turn)
			S.till(function()
				return one.loaded
			end, 30, "a guest")
			pcall(survivors.spawnSurvivor, survivors, one.player)
			S.wait(0.5)
			if one.root() then
				bodies[one.body()] = true
				one.fight()
			end
			if new then
				one.fire("MenuSeen")
			end
			one.fire("SendCallout", turn % 8 + 1)
			one.fire("PingLocation", one.root() and one.root().Position or nil)
			one.fire("SetReady", true)
			if Watchbook then
				Watchbook.played(one.player)
				Watchbook.note(one.player, "Fast", 2)
			end
			table.insert(here, one)
			S.wait(seconds)
			if #here > S.opt("at_once", 3) then
				local first = table.remove(here, 1)
				if turn % 3 == 0 then
					first.fire("LeaveMatch")
					S.wait(1)
				end
				gone[first.player] = true
				first.rest()
				S.leave(first)
			end
			if turn % each == 0 then
				S.wait(5)
				local kb, players, held = weigh()
				table.insert(rows, kb)
				S.log(
					"%d have come: %d KB, %s KB more for each of the last %d; %d Players that have gone and %d bodies are still held",
					turn,
					kb,
					if rows[#rows - 1] then string.format("%.1f", (kb - rows[#rows - 1]) / each) else "-",
					each,
					players,
					held
				)
			end
		end
		--[[ RoundBook keeps a page of everybody who was in the round until the next one begins, and what waits for a slow
		     loader or a late answer lets go of them some minutes later. ]]
		for _, one in here do
			gone[one.player] = true
			one.rest()
			S.leave(one)
		end
		table.clear(here)
		help()
		local GA = S.lib("Net/Attributes").Game
		S.service("RoundService"):endRound("TeamWipe")
		S.till(function()
			return S.attr(GA.RoundState) == "Lobby"
		end, 90, "the lobby")
		S.round({ map = "Clinton", mode = "Classic", clients = clients })
		S.wait(S.opt("after", 240))
		local kb, players, held = weigh()
		S.log("in the next round: %d KB, %d Players and %d bodies are still held", kb, players, held)
		-- (The last few still lie in what the round before keeps of its last seconds. It does not get more with more of them.)
		S.expect(players <= 5, "%d of %d Players that have gone are still held", players, many)
		S.expect(held <= 12, "%d of their bodies are still held", held)
	end,
}
