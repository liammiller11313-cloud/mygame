--[[
	stairs_film — who has the film before a Campaign round, by IntroConfig.FirstRound: with "Film" and "BigSkip" everybody
	who has not had it on this server; with "Later" nobody whose first round it is, and they have it with the next one.
	A team in which somebody else has it still to see has it together. `case=` runs one of them.
]]

return {
	seconds = 5000,
	run = function(S)
		local GA = S.lib("Net/Attributes").Game
		local only = S.opt("case", nil)

		local function case(word: string, name: string, f: () -> ())
			name = word .. ": " .. name
			if only and not string.find(name, only, 1, true) then
				return
			end
			S.G.core.E.patch = function(path, source)
				return if string.find(path, "IntroConfig.lua", 1, true)
					then (string.gsub(
						source,
						'IntroConfig%.FirstRound = "%a+"',
						`IntroConfig.FirstRound = "{word}"`
					))
					else nil
			end
			S.restart()
			S.expect(S.lib("Config/IntroConfig").FirstRound == word, "the word is %s", word)
			S.log("== %s", name)
			f()
			S.G.core.E.patch = nil
		end
		local function join(name: string, rounds: number)
			local c = S.join(name, { keepFilm = true })
			c.films = 0
			S.till(function()
				return c.loaded and S.service("ProfileService"):isReady(c.player)
			end, 60, name .. " is here")
			S.service("ProfileService"):getLifetime(c.player).rounds = rounds
			return c
		end
		-- A round up to its gate; who has the film, as a word of names; and then to its end.
		local function play(clients: { any }, finish: boolean): string
			S.round({ mode = "Campaign", map = "Clinton", clients = clients })
			S.till(function()
				return S.attr(GA.RoundState) == "Starting"
			end, 60, "the prep")
			S.wait(0.5)
			local names = {}
			for _, c in clients do
				if c.attr("FL_Intro") == "Round" then
					table.insert(names, c.name)
				end
			end
			S.expect(((S.attr("FL_IntroAt") or 0) ~= 0) == (#names > 0), "the time of it goes with it")
			local left = S.attr(GA.WaveEndsAt) - S.world():GetServerTimeNow()
			S.expect(if #names > 0 then left > 90 else left < 50, "the gate waits %.0f s", left)
			for _, c in clients do
				c.fire("IntroDone")
			end
			S.wait(0.5)
			S.ready(clients)
			S.till(function()
				return S.attr(GA.RoundState) == "InProgress"
			end, 90, "wave 1")
			if not finish then
				for _, c in clients do
					c.fire("LeaveMatch")
				end
			else
				S.wait(1)
				S.service("RoundService"):endRound("TeamWipe")
			end
			S.till(function()
				return S.attr(GA.RoundState) == "Lobby"
			end, 90, "the lobby")
			S.wait(1)
			return table.concat(names, " ")
		end
		local function has(clients: { any }, wanted: string, when: string, finish: boolean?)
			local who = play(clients, finish ~= false)
			S.expect(who == wanted, "%s: %q has the film and not %q", when, who, wanted)
		end

		for _, word in { "Film", "BigSkip" } do
			case(word, "a first round, and the next", function()
				local a = join("Ana", 0)
				has({ a }, "Ana", "her first")
				has({ a }, "", "she has had it here")
			end)
		end
		case("Later", "a first round, and the next", function()
			local a = join("Ana", 0)
			has({ a }, "", "her first")
			S.expect(S.service("ProfileService"):getLifetime(a.player).rounds == 1, "it is written down")
			has({ a }, "Ana", "her second")
			has({ a }, "", "she has had it here")
		end)
		case("Later", "a first round she left", function()
			local a = join("Ana", 0)
			has({ a }, "", "her first", false)
			has({ a }, "", "which is still her first")
			has({ a }, "Ana", "after one she finished")
		end)
		case("Later", "somebody with rounds", function()
			local b = join("Ben", 8)
			has({ b }, "Ben", "as ever")
		end)
		case("Later", "in company", function()
			local a, b = join("Ana", 0), join("Ben", 8)
			has({ a, b }, "Ana Ben", "Ben has it to see, and Ana with him")
			local c = join("Cat", 0)
			has({ a, b, c }, "", "only Cat has not had it, and it is her first")
			has({ a, b, c }, "Cat", "and now she has")
		end)
	end,
}
