--[[
	stairs_count — the first steps of somebody new as Roblox's own page gets them (Economy/StairsService): each once, only
	upwards, and only when it is true; nothing for an old player and nothing for a profile that could not be read; the
	second round on another day; and one event for everybody at the end of each of their rounds, whichever way it ends.
	`case=<part of its name>` runs one of them.
]]

local STORE = "FL_Profiles_v1"

return {
	seconds = 6000,
	run = function(S)
		local GA = S.lib("Net/Attributes").Game
		local Stairs = S.lib("Config/StairsConfig")
		local only, first = S.opt("case", nil), true
		local checks = S.use("checks")

		-- What was sent for somebody: the numbers of the steps, and the rounds.
		local function steps(name: string): string
			local out = {}
			for _, each in S.E.charts do
				if each.call == "Onboarding" and each.name == name then
					S.expect(each[2] == Stairs.Steps[each[1]], "step %d is called %s", each[1], each[2])
					table.insert(out, tostring(each[1]))
				end
			end
			return table.concat(out, " ")
		end
		local function rounds(name: string): { any }
			local out = {}
			for _, each in S.E.charts do
				if each.call == "Custom" and each[1] == Stairs.RoundEvent and each.name == name then
					table.insert(out, { wave = each[2], fields = each[3] })
				end
			end
			return out
		end
		local function are(c, wanted: string, when: string)
			S.expect(
				steps(c.name) == wanted,
				"%s: %s has the steps %q and not %q",
				when,
				c.name,
				steps(c.name),
				wanted
			)
		end
		local function join(name: string, options: any?)
			local c = S.join(name, options)
			S.till(function()
				return c.loaded
			end, 20, name .. " has loaded")
			S.till(function()
				return S.service("ProfileService"):isReady(c.player)
			end, 60, name .. "'s profile")
			c.fire("MenuSeen")
			S.wait(1)
			return c
		end
		local function poke(id: number, rounds_: number, history: any?, rivals: number?)
			local life = S.lib("Config/LeaderboardConfig").blankLifetime()
			life.rounds, life.kills, life.rivalRounds = rounds_, rounds_ * 40, rivals or 0
			S.E.poke(
				STORE,
				"player_" .. id,
				{ version = 1, dollars = 900, lifetime = life, history = history, tourPaid = true }
			)
		end
		local function wave(n: number)
			S.till(function()
				return S.attr(GA.RoundState) == "InProgress" and (S.attr(GA.WaveIndex) or 0) >= n
			end, 400, "wave " .. n)
		end
		local function over(outcome: string)
			S.service("RoundService"):endRound(outcome)
			S.wait(1.5)
		end
		local function lobby()
			S.till(function()
				return S.attr(GA.RoundState) == "Lobby"
			end, 90, "the lobby")
			S.wait(1)
		end
		local function case(name: string, f: () -> ())
			if only and not string.find(name, only, 1, true) then
				return
			end
			if not first then
				S.restart()
			end
			first = false
			table.clear(S.E.charts)
			S.log("== %s", name)
			f()
		end

		case("two rounds from the door", function()
			local a = join("Ana")
			are(a, "1 2", "in the menu")
			a.fire("MenuSeen")
			a.fire("RequestMode", "Nonsense")
			a.fire("RequestMode", 4)
			a.fire("QuickMatch", "yes")
			S.wait(1)
			are(a, "1 2", "after nonsense")
			local clients = S.round({ mode = "Campaign", map = "Clinton", clients = { a } })
			are(a, "1 2 3", "as the round is set up")
			S.wait(1.5)
			are(a, "1 2 3 4", "at the gate")
			S.ready(clients)
			wave(1)
			S.wait(1.5)
			are(a, "1 2 3 4 5", "in the first wave")
			local stop = checks.help(clients)
			a.fight({ home = a.root().Position, sway = 1 })
			S.till(function()
				return (a.get("Player", "RoundKills") or 0) > 0
			end, 90, "a kill")
			S.wait(1.5)
			are(a, "1 2 3 4 5 6", "after a kill")
			stop()
			a.rest()
			over("TeamWipe")
			are(a, "1 2 3 4 5 6 7", "the round is over")
			S.expect(#rounds("Ana") == 1, "%d rounds were sent", #rounds("Ana"))
			local r = rounds("Ana")[1]
			S.expect(
				r
					and r.wave == 1
					and r.fields.CustomField01 == "Campaign"
					and r.fields.CustomField02 == "Clinton"
					and r.fields.CustomField03 == "Easy",
				"the round is wave %s, %s, %s, %s",
				tostring(r and r.wave),
				tostring(r and r.fields.CustomField01),
				tostring(r and r.fields.CustomField02),
				tostring(r and r.fields.CustomField03)
			)
			lobby()
			are(a, "1 2 3 4 5 6 7", "back in the menu")
			S.round({ mode = "Classic", map = "Zombieville", clients = { a } })
			are(a, "1 2 3 4 5 6 7 8", "PLAY again")
			S.ready(clients)
			wave(1)
			S.wait(3)
			over("Victory")
			are(a, "1 2 3 4 5 6 7 8 9", "the second round")
			lobby()
			S.round({ mode = "Classic", clients = { a } })
			S.ready(clients)
			wave(1)
			over("TeamWipe")
			are(a, "1 2 3 4 5 6 7 8 9", "and nothing after it")
			S.expect(#rounds("Ana") == 3, "%d of three rounds were sent", #rounds("Ana"))
		end)

		case("who is not new", function()
			poke(7001, 12)
			local b = join("Ben", { userId = 7001 })
			local clients = S.round({ mode = "Classic", map = "Clinton", clients = { b } })
			S.ready(clients)
			wave(1)
			over("TeamWipe")
			are(b, "", "twelve rounds behind him")
			S.expect(#rounds("Ben") == 1, "his round was sent %d times", #rounds("Ben"))
		end)

		case("a profile that cannot be read", function()
			-- For as long as it is asked for, and then it is a makeshift one.
			S.allow("could not load a profile")
			S.E.dataDown = function(store)
				return store == STORE
			end
			local c = S.join("Cat")
			S.till(function()
				return S.service("ProfileService"):isDegraded(c.player)
			end, 200, "it is a makeshift one")
			c.fire("MenuSeen")
			local clients = S.round({ mode = "Classic", map = "Clinton", clients = { c } })
			S.ready(clients)
			wave(1)
			over("TeamWipe")
			are(c, "", "nobody knows whether she is new")
			S.E.dataDown = false
		end)

		case("a profile that comes late", function()
			local held = true
			S.E.dataDown = function(store)
				return held and store == STORE
			end
			local d = S.join("Dan")
			S.till(function()
				return d.loaded
			end, 20, "loaded")
			d.fire("MenuSeen")
			S.wait(1)
			d.fire("RequestMode", "Classic")
			S.wait(3)
			are(d, "", "it is not there")
			held = false
			S.till(function()
				return S.service("ProfileService"):isReady(d.player)
			end, 60, "it is there")
			S.wait(0.5)
			are(d, "1 2 3", "what was done meanwhile counts")
		end)

		case("away in the middle", function()
			local e = join("Eve")
			local clients =
				S.round({ mode = "Classic", map = "Clinton", clients = { e, join("Fox"), join("Hal") } })
			local stop = checks.help({ clients[3] })
			S.ready(clients)
			wave(2)
			e.fire("LeaveMatch")
			S.wait(1.5)
			S.expect(
				string.find(steps("Eve"), "7", 1, true) == nil,
				"she left and it is over: %s",
				steps("Eve")
			)
			S.expect(#rounds("Eve") == 1 and rounds("Eve")[1].wave == 2, "her round went to wave 2")
			-- Fox's line drops and he is back: it is one round.
			S.leave(clients[2])
			S.wait(2)
			local f = join("Fox")
			S.till(function()
				return f.root() ~= nil
			end, 200, "he is back in it")
			stop()
			over("TeamWipe")
			S.expect(#rounds("Fox") == 1, "Fox's one round was sent %d times", #rounds("Fox"))
			S.expect(string.find(steps("Fox"), "7", 1, true) ~= nil, "and it is his first: %s", steps("Fox"))
			lobby()
			S.round({ mode = "Classic", map = "Clinton", clients = { e } })
			S.ready({ e })
			wave(1)
			over("TeamWipe")
			S.expect(
				string.sub(steps("Eve"), -1) == "7",
				"her first whole round is the first: %s",
				steps("Eve")
			)
		end)

		case("on another day", function()
			local row = { mode = "Classic", map = "Clinton", wave = 3, won = false, kills = 4, revives = 0 }
			local new, old = table.clone(row), table.clone(row)
			new.when, old.when = Stairs.Since + 60, Stairs.Since - 60
			S.G.core.S.epoch = math.max(S.G.core.S.epoch, Stairs.Since + 90000)
			poke(7002, 1, { new })
			poke(7003, 1, { old })
			poke(7004, 0, { new }, 1)
			local g, h = join("Gus", { userId = 7002 }), join("Hal", { userId = 7003 })
			local i = join("Ida", { userId = 7004 })
			are(g, "", "his first round is over since long")
			local clients = { g, h, i }
			S.round({ mode = "Classic", map = "Clinton", clients = clients })
			S.wait(1)
			are(g, "8", "he pressed PLAY again")
			S.ready(clients)
			wave(1)
			over("TeamWipe")
			are(g, "8 9", "and that was his second")
			are(h, "", "of a round from before nobody knows the steps")
			are(i, "8 9", "a round of EVERY MAN is one")
		end)

		case("nobody at the match", function()
			-- VERSUS has two halves and is one round.
			local names = { "Jan", "Kim", "Lea", "Max" }
			local clients = {}
			for _, name in names do
				table.insert(clients, join(name))
			end
			S.round({ mode = "Versus", clients = clients })
			local versus, round = S.service("VersusService"), S.service("RoundService")
			for half = 1, 2 do
				S.till(function()
					return round:isRunning() and versus:getHalf() == half
				end, 120, "half " .. half)
				S.ready(clients)
				wave(1)
				S.wait(2)
				round:endRound("TeamWipe")
				S.wait(2)
				for _, name in names do
					S.expect(
						#rounds(name) == half - 1,
						"%s: %d events after half %d",
						name,
						#rounds(name),
						half
					)
					local done = string.find(steps(name), "7", 1, true) ~= nil
					S.expect(done == (half == 2), "%s after half %d: %s", name, half, steps(name))
				end
			end
		end)

		case("switched off", function()
			S.G.core.E.patch = function(path, source)
				return if string.find(path, "StairsConfig.lua", 1, true)
					then (string.gsub(source, "StairsConfig%.Enabled = true", "StairsConfig.Enabled = false"))
					else nil
			end
			S.restart()
			local n = join("Nia")
			S.round({ mode = "Classic", map = "Clinton", clients = { n } })
			S.ready({ n })
			wave(1)
			over("TeamWipe")
			are(n, "", "it is off")
			S.expect(#rounds("Nia") == 0, "and no round is sent")
			S.G.core.E.patch = nil
		end)
	end,
}
