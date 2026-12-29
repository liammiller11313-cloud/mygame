--[[
	alone_first — somebody's very first round, alone: the map is asked for, how hard it is to be is not, and it is EASY
	(TourConfig.PlayNow, Round/DifficultyVoteService). And everybody who is not that is asked as ever. Each case has a
	server of its own; `case=<part of its name>` runs one of them, `off=1` is a tree with the switch off.
]]

return {
	seconds = 3000,
	run = function(S)
		local Hard = S.lib("Config/HardnessConfig")
		local only, off = S.opt("case", nil), S.opt("off", 0) == 1
		local first = true

		local function started()
			local state = S.attr("FL_RoundState")
			return state == "Starting" or state == "InProgress"
		end
		local function open(c)
			local last = c.last.DifficultyVoteState
			return last ~= nil and last[1].open
		end
		local function join(name, rounds)
			local c = S.join(name)
			S.till(function()
				return c.loaded
			end, 20, "somebody has loaded")
			S.wait(1)
			S.service("ProfileService"):getLifetime(c.player).rounds = rounds
			return c
		end
		local function pick(c)
			c.fire("RequestMode", "Campaign")
			S.till(function()
				return (c.count.MapVoteStarted or 0) > 0
			end, 5, "the vote for the map")
			S.wait(0.5)
		end
		local function said()
			return S.service("MatchmakingService"):getLobbyState().endsAt - S.world():GetServerTimeNow()
		end
		local function case(name, f)
			if only and not string.find(name, only, 1, true) then
				return
			end
			if not first then
				S.restart()
			end
			first = false
			S.log("== %s", name)
			f()
		end

		if off then
			case("the switch is off", function()
				local a = join("Ana", 0)
				pick(a)
				a.fire("CastMapVote", "Crossroads")
				S.till(function()
					return open(a)
				end, 5, "the vote on the difficulty")
			end)
			return
		end

		case("a first round", function()
			local a = join("Ana", 0)
			local from = S.now()
			pick(a)
			local clock = said()
			-- Ten for whoever is new and alone, since alpha 80d (GameModeConfig.FirstRound).
			local whole = (S.lib("Config/GameModeConfig").FirstRound or {}).Vote or 20
			S.expect(math.abs(clock - (whole - (S.now() - from))) < 1.5, "the clock says %.1f s", clock)
			a.fire("CastMapVote", "Crossroads")
			S.wait(3.5)
			S.expect(not S.service("MapVoteService"):isActive(), "one press settles the map")
			S.till(started, 40, "the round starts")
			-- Once the only one here has picked, there are five seconds left (LobbyCountdownAlone) and not twenty.
			local wait = 3.5 + S.lib("Config/GameModeConfig").Matchmaking.LobbyCountdownAlone
			S.expect(
				S.now() - from > wait - 1 and S.now() - from < wait + 3,
				"it started after %.1f s",
				S.now() - from
			)
			S.expect(
				(a.count.DifficultyVoteState or 0) == 0,
				"nothing was said of a difficulty (%d)",
				a.count.DifficultyVoteState or 0
			)
			S.expect(S.attr("FL_Difficulty") == "Easy", "it is %s", tostring(S.attr("FL_Difficulty")))
			S.expect(S.attr("FL_CurrentMap") == "Crossroads", "on %s", tostring(S.attr("FL_CurrentMap")))
		end)

		case("nobody presses anything", function()
			local a = join("Ana", 0)
			local from = S.now()
			pick(a)
			S.till(started, 40, "the round starts")
			S.expect(S.now() - from < 22, "it started after %.1f s", S.now() - from)
			S.expect(S.attr("FL_Difficulty") == "Easy", "it is %s", tostring(S.attr("FL_Difficulty")))
		end)

		case("one round behind them", function()
			local a = join("Ana", 1)
			pick(a)
			a.fire("CastMapVote", "Crossroads")
			S.till(function()
				return open(a)
			end, 5, "the vote on the difficulty")
			a.fire("CastDifficultyVote", "Hard")
			S.till(started, 40, "the round starts")
			S.expect(S.attr("FL_Difficulty") == "Hard", "it is %s", tostring(S.attr("FL_Difficulty")))
		end)

		case("a profile that could not be read", function()
			local a = join("Ana", 0)
			local profiles = S.service("ProfileService")
			local real = profiles.isDegraded
			profiles.isDegraded = function()
				return true
			end
			pick(a)
			a.fire("CastMapVote", "Crossroads")
			S.till(function()
				return open(a)
			end, 5, "the vote on the difficulty")
			profiles.isDegraded = real
		end)

		case("two on their first", function()
			local a, b = join("Ana", 0), join("Bea", 0)
			pick(a)
			a.fire("CastMapVote", "Crossroads")
			b.fire("CastMapVote", "Crossroads")
			S.till(function()
				return open(a) and open(b)
			end, 25, "the vote on the difficulty")
		end)

		case("a friend comes before it starts", function()
			local a = join("Ana", 0)
			pick(a)
			a.fire("CastMapVote", "Crossroads")
			S.wait(3)
			S.expect(not open(a), "alone, nothing was asked")
			local b = join("Bea", 40)
			S.till(function()
				return open(a) and open(b)
			end, 5, "both are asked")
			b.fire("CastDifficultyVote", "Medium")
			S.wait(0.4)
			a.fire("CastDifficultyVote", "Medium")
			S.till(started, 60, "the round starts")
			S.expect(S.attr("FL_Difficulty") == "Medium", "it is %s", tostring(S.attr("FL_Difficulty")))
		end)

		case("changes their mind", function()
			-- VERSUS has no difficulty, and Campaign again is a first round again.
			local a = join("Ana", 0)
			pick(a)
			a.fire("CastMapVote", "Crossroads")
			S.wait(1.5)
			a.fire("RequestMode", "Classic")
			S.wait(2)
			S.till(started, 60, "the round starts")
			S.expect(
				S.attr("FL_Mode") == "Classic" and S.attr("FL_Difficulty") == "Easy",
				"it is %s on %s",
				tostring(S.attr("FL_Mode")),
				tostring(S.attr("FL_Difficulty"))
			)
			S.expect((a.count.DifficultyVoteState or 0) == 0, "and nobody asked")
			S.expect(Hard.get("Easy") ~= nil, "there is an EASY")
		end)
	end,
}
