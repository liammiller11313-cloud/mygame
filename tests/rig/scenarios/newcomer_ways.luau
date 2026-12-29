--[[
	newcomer_ways — what strangers do in their first minutes instead of what they were meant to: LEAVE MATCH in the film and
	PLAY again, the app closed in the film and opened again, PLAY pressed three times, QUICK MATCH, dead in the first wave
	without a kill, LEAVE MATCH in the first round and then a whole one, the next round of a Classic night that was won.
	The steps of each as Roblox gets them (Economy/StairsService), that a film is not shown twice, and that the short clock
	of somebody new and alone (GameModeConfig.FirstRound) is theirs again until a round is over. `case=` runs one.
]]

return {
	seconds = 6000,
	run = function(S)
		local GA = S.lib("Net/Attributes").Game
		local Modes = S.lib("Config/GameModeConfig")
		local only, first, count = S.opt("case", nil), true, 0

		local function steps(name: string): string
			local out = {}
			for _, each in S.E.charts do
				if each.call == "Onboarding" and each.name == name then
					table.insert(out, tostring(each[1]))
				end
			end
			return table.concat(out, " ")
		end
		local function state(): string
			return S.attr(GA.RoundState)
		end
		local function join(name: string)
			local c = S.join(name, { keepFilm = true })
			S.till(function()
				return c.loaded and S.service("ProfileService"):isReady(c.player)
			end, 60, name .. " is here")
			c.fire("MenuSeen")
			S.wait(1)
			return c
		end
		local function film(c)
			S.till(function()
				return state() == "Starting" and c.root() ~= nil
			end, 90, "the round is set up")
			S.wait(1.5)
			return c.attr("FL_Intro") == "Round" and (S.attr("FL_IntroAt") or 0) ~= 0
		end
		-- How long the gate is up from now on, and the prep behind it.
		local function clocks(): (number, number)
			local at = S.now()
			S.till(function()
				return S.attr(GA.ReadyHold) ~= true
			end, 120, "the gate opens")
			local opened = S.now()
			S.till(function()
				return state() == "InProgress"
			end, 60, "wave 1")
			return opened - at, S.now() - opened
		end
		local function isShort(gate: number, prep: number, what: string)
			S.expect(gate < Modes.FirstRound.ReadyCap + 1, "%s: a gate of %.1f s", what, gate)
			S.expect(math.abs(prep - Modes.FirstRound.Prep) < 1, "%s: a prep of %.1f s", what, prep)
		end
		local function lobby()
			S.till(function()
				return state() == "Lobby"
			end, 120, "the lobby")
			S.wait(1)
		end
		local function are(name: string, wanted: string, when: string)
			S.expect(steps(name) == wanted, "%s: the steps are %q and not %q", when, steps(name), wanted)
		end
		local function case(name: string, f: (string) -> ())
			if only and not string.find(name, only, 1, true) then
				return
			end
			if not first then
				S.restart()
			end
			first = false
			table.clear(S.E.charts)
			count += 1
			S.log("== %s", name)
			f("New" .. count)
		end

		case("LEAVE MATCH in the film, and PLAY again", function(name)
			local a = join(name)
			a.fire("RequestMode", "Campaign")
			S.expect(film(a), "the film is on")
			are(name, "1 2 3 4", "in the film")
			a.fire("LeaveMatch")
			lobby()
			a.fire("RequestMode", "Campaign")
			S.expect(not film(a), "it is not shown a second time")
			local gate, prep = clocks()
			isShort(gate, prep, "the second try")
			S.wait(2)
			are(name, "1 2 3 4 5", "in the first wave")
			S.service("RoundService"):endRound("TeamWipe")
			S.wait(2)
			are(name, "1 2 3 4 5 7", "dead without a kill")
		end)

		case("the app closed in the film", function(name)
			local a = join(name)
			a.fire("RequestMode", "Campaign")
			S.expect(film(a), "the film is on")
			S.leave(a)
			S.wait(4)
			S.expect(S.E.charts[#S.E.charts] ~= nil, "something was sent")
			lobby()
			table.clear(S.E.charts)
			a = join(name)
			are(name, "1 2", "back in the menu")
			a.fire("RequestMode", "Campaign")
			film(a)
			a.fire("IntroDone")
			S.wait(1)
			local gate, prep = clocks()
			isShort(gate, prep, "back again")
			S.service("RoundService"):endRound("TeamWipe")
			S.wait(2)
			are(name, "1 2 3 4 5 7", "their first round")
		end)

		case("PLAY three times, and QUICK MATCH", function(name)
			local a = join(name)
			for _ = 1, 3 do
				a.fire("RequestMode", "Campaign")
				S.wait(0.1)
			end
			a.fire("QuickMatch", true)
			S.wait(1)
			a.fire("QuickMatch", false)
			S.wait(1)
			are(name, "1 2 3", "in the menu")
		end)

		case("LEAVE MATCH in wave 1, and then a whole round", function(name)
			local a = join(name)
			a.fire("RequestMode", "Classic")
			film(a)
			local gate, prep = clocks()
			isShort(gate, prep, "Classic")
			S.wait(3)
			a.fire("LeaveMatch")
			lobby()
			are(name, "1 2 3 4 5", "left in wave 1")
			a.fire("RequestMode", "Classic")
			film(a)
			gate, prep = clocks()
			isShort(gate, prep, "still nobody's round is over")
			S.wait(2)
			S.service("RoundService"):endRound("Victory")
			S.wait(2)
			are(name, "1 2 3 4 5 7", "won, without a kill")
			-- They stay, and the night goes on to the next map.
			S.till(function()
				return state() == "Starting"
			end, 200, "the next round")
			S.expect(S.attr(GA.ReadyHold) == true, "the gate is up")
			local long = (S.attr(GA.WaveEndsAt) or 0) - S.world():GetServerTimeNow()
			S.expect(long > Modes.Classic.ReadyCap - 3, "a second round has everybody's gate: %.1f s", long)
			a.fire("SetReady", true)
			S.till(function()
				return state() == "InProgress"
			end, 90, "wave 1 of it")
			S.wait(2)
			S.service("RoundService"):endRound("TeamWipe")
			S.wait(2)
			are(name, "1 2 3 4 5 7 9", "the second round is over")
			local sent = 0
			for _, each in S.E.charts do
				sent += if each.call == "Custom" and each[1] == "RoundEnd" then 1 else 0
			end
			S.expect(sent == 3, "three rounds, one of them left: %d were sent", sent)
		end)
	end,
}
