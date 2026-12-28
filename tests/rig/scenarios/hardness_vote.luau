--[[
	hardness_vote — the vote on the difficulty (Round/DifficultyVoteService), through the remotes a client has, in all its
	cases. Each case has a server of its own. `case=<part of its name>` runs one of them.
]]

return {
	seconds = 6000,
	run = function(S)
		local Hard = S.lib("Config/HardnessConfig")
		local only = S.opt("case", nil)
		local first = true

		local W = {}
		function W.state()
			return S.attr("FL_RoundState")
		end
		function W.started()
			return W.state() == "Starting" or W.state() == "InProgress"
		end
		function W.told(c)
			local last = c.last.DifficultyVoteState
			return last and last[1]
		end
		function W.open(c)
			local now = W.told(c)
			return now ~= nil and now.open
		end
		function W.left(c)
			return W.told(c).endsAt - S.world():GetServerTimeNow()
		end
		function W.lobby()
			return S.service("MatchmakingService"):getLobbyState()
		end
		function W.join(names, level)
			local out = {}
			for i, name in names do
				out[i] = S.join(name)
			end
			S.till(function()
				for _, c in out do
					if not c.loaded then
						return false
					end
				end
				return true
			end, 20, "everybody has loaded")
			S.wait(1)
			for _, c in out do
				c.player:SetAttribute("FL_Level", level or 10)
				-- Not their first round: whoever is alone at that is not asked (alone_first).
				S.service("ProfileService"):getLifetime(c.player).rounds = 3
			end
			return out
		end
		-- The mode is picked, the map is voted for by everybody, and the difficulty is asked for.
		function W.ask(all, mode)
			for _, c in all do
				c.fire("RequestMode", mode or "Classic")
			end
			S.till(function()
				return (all[1].count.MapVoteStarted or 0) > 0
			end, 5, "the vote for the map")
			S.wait(0.5)
			for _, c in all do
				c.fire("CastMapVote", "Crossroads")
			end
			S.till(function()
				return W.open(all[1])
			end, 25, "the vote for the difficulty")
		end
		function W.vote(c, id)
			c.fire("CastDifficultyVote", id)
			S.wait(0.4)
		end
		function W.start(seconds)
			local from = S.now()
			S.till(W.started, seconds or 80, "the round starts")
			return S.now() - from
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

		case("alone", function()
			local a = W.join({ "Ana" })[1]
			local from = S.now()
			W.ask({ a })
			local now = W.told(a)
			S.expect(
				now.alone and now.voters == 1 and #now.votes == 0 and now.winner == nil,
				"what is told as it opens"
			)
			S.expect(math.abs(W.left(a) - Hard.Vote.Seconds) < 0.6, "it is open for %.1f s", W.left(a))
			W.vote(a, "Devil")
			now = W.told(a)
			S.expect(not now.open and now.winner == "Devil", "the first press settles it")
			S.expect(
				#now.votes == 1 and now.votes[1].id == "Devil" and now.votes[1].userId == a.userId,
				"and says whose it was"
			)
			W.start()
			S.expect(S.now() - from < 22, "it started after %.1f s", S.now() - from)
			S.expect(S.attr("FL_Difficulty") == "Devil", "the round is %s", tostring(S.attr("FL_Difficulty")))
			S.wait(20)
			local late = S.join("Ben")
			S.wait(3)
			S.expect(
				S.attr("FL_Difficulty") == "Devil" and W.told(late) == nil,
				"somebody who comes late meets the same, and is not asked"
			)
		end)

		case("nobody votes", function()
			local all = W.join({ "Ana", "Ben" })
			all[1].fire("RequestMode", "Campaign")
			S.wait(1)
			local said = W.lobby().endsAt
			W.start()
			S.expect(
				math.abs(S.world():GetServerTimeNow() - said) < 1.5,
				"the clock was off by %.1f s",
				S.world():GetServerTimeNow() - said
			)
			S.expect(S.attr("FL_Difficulty") == "Medium", "it is %s", tostring(S.attr("FL_Difficulty")))
		end)

		case("nobody votes, all of them new", function()
			local all = W.join({ "Ana", "Ben" }, Hard.Newcomers)
			all[1].fire("RequestMode", "Classic")
			W.start()
			S.expect(S.attr("FL_Difficulty") == "Easy", "it is %s", tostring(S.attr("FL_Difficulty")))
		end)

		case("two agree", function()
			local all = W.join({ "Ana", "Ben" })
			W.ask(all)
			W.vote(all[1], "Hard")
			S.expect(W.open(all[2]) and W.left(all[2]) > 9, "one of two does not shorten it")
			local from = S.now()
			W.vote(all[2], "Hard")
			S.till(function()
				return not W.open(all[1])
			end, 5, "it closes")
			S.expect(
				S.now() - from > 1.8 and S.now() - from < 2.8,
				"both have voted, and it closed %.1f s later",
				S.now() - from
			)
			W.start()
			S.expect(S.attr("FL_Difficulty") == "Hard", "it is %s", tostring(S.attr("FL_Difficulty")))
		end)

		case("a tie, and a change of mind", function()
			local all = W.join({ "Ana", "Ben" })
			W.ask(all)
			W.vote(all[1], "Devil")
			W.vote(all[2], "Devil")
			S.wait(1)
			W.vote(all[2], "Medium")
			S.till(function()
				return not W.open(all[1])
			end, 5, "it closes")
			S.expect(
				W.told(all[1]).winner == "Medium",
				"a tie of DEVIL and MEDIUM is %s",
				tostring(W.told(all[1]).winner)
			)
		end)

		case("one joins and one leaves", function()
			local all = W.join({ "Ana", "Ben", "Cat" })
			W.ask(all)
			W.vote(all[1], "Hard")
			W.vote(all[2], "Hard")
			S.expect(W.left(all[1]) < 2.1, "two of three for one of them settle it")
			local d = S.join("Dan")
			S.wait(0.6)
			S.expect(W.open(d) and W.told(d).voters == 4, "Dan sees it")
			S.expect(W.left(all[1]) > 7, "and it has its time back: %.1f s", W.left(all[1]))
			S.leave(d)
			S.leave(all[2])
			S.wait(0.6)
			S.expect(
				W.told(all[1]).voters == 2 and #W.told(all[1]).votes == 1,
				"both are gone, and Ben's vote with him"
			)
			W.start()
			S.expect(S.attr("FL_Difficulty") == "Hard", "it is %s", tostring(S.attr("FL_Difficulty")))
		end)

		case("a flip to VERSUS", function()
			local all = W.join({ "Ana", "Ben", "Cat", "Dan" })
			W.ask(all)
			W.vote(all[1], "Devil")
			S.wait(1)
			for _, c in all do
				c.fire("RequestMode", "Versus")
			end
			S.wait(1.2)
			local now = W.told(all[1])
			S.expect(
				W.lobby().mode == "Versus" and not now.open and now.winner == nil,
				"it closed with no winner"
			)
			local from = S.now()
			W.start()
			S.expect(S.now() - from < 21, "VERSUS waited %.1f s", S.now() - from)
			S.expect(
				S.attr("FL_Mode") == "Versus" and S.attr("FL_Difficulty") == "Medium",
				"%s on %s",
				S.attr("FL_Mode"),
				S.attr("FL_Difficulty")
			)
		end)

		case("EVERY MAN asks nothing", function()
			local all = W.join({ "Ana", "Ben" })
			for _, c in all do
				c.fire("RequestMode", "EveryMan")
			end
			local took = W.start()
			S.expect(took < 22, "it started after %.1f s", took)
			S.expect(
				W.told(all[1]) == nil and S.attr("FL_Difficulty") == "Medium",
				"nobody was asked, and it is MEDIUM"
			)
		end)

		case("a forced start", function()
			local all = W.join({ "Ana", "Ben" })
			W.ask(all)
			W.vote(all[2], "Devil")
			S.service("RoundService"):startRound("Classic")
			S.expect(S.attr("FL_Difficulty") == "Devil", "it is %s", tostring(S.attr("FL_Difficulty")))
			S.wait(2)
			S.expect(not W.open(all[1]) and W.told(all[1]).winner == "Devil", "and the vote is closed")
		end)

		case("after a won round", function()
			local all = W.join({ "Ana", "Ben" })
			W.ask(all)
			W.vote(all[1], "Hard")
			W.vote(all[2], "Hard")
			W.start()
			S.ready(all)
			S.till(function()
				return S.attr("FL_WavePhase") == "Active"
			end, 90, "the first wave")
			local from, maps, asked = S.now(), all[1].count.MapVoteStarted, all[1].count.DifficultyVoteState
			S.service("RoundService"):endRound("Victory")
			S.till(function()
				return (all[1].count.MapVoteStarted or 0) > maps
			end, 15, "the map vote over the results")
			S.expect((all[1].count.DifficultyVoteState or 0) == asked, "not before the map is known")
			S.till(function()
				return W.open(all[1])
			end, 25, "the difficulty after it")
			S.log("the map vote opened, and the difficulty %.1f s after the round", S.now() - from)
			W.vote(all[2], "Easy")
			S.till(function()
				return not W.open(all[1])
			end, 15, "it closes")
			S.log("and was over after %.1f s", S.now() - from)
			W.start()
			S.expect(
				S.now() - from < 52,
				"the next round began %.1f s after the last, and it was 50",
				S.now() - from
			)
			S.expect(S.attr("FL_Difficulty") == "Easy", "it is %s", tostring(S.attr("FL_Difficulty")))
		end)

		case("rubbish", function()
			local all = W.join({ "Ana", "Ben" })
			all[1].fire("CastDifficultyVote", "Devil")
			S.wait(0.5)
			S.expect(W.told(all[1]) == nil, "a vote while there is none does nothing")
			W.ask(all)
			for _, bad in
				{ "God", "", "devil", 5, 0 / 0, true, { "Devil" }, string.rep("x", 50000), "__index" }
			do
				W.vote(all[1], bad)
			end
			all[1].fire("CastDifficultyVote")
			S.wait(0.4)
			S.expect(W.open(all[1]) and #W.told(all[1]).votes == 0, "none of it is a vote")
			local before = all[2].count.DifficultyVoteState
			for i = 1, 300 do
				all[1].fire("CastDifficultyVote", if i % 2 == 0 then "Hard" else "Devil")
			end
			S.wait(0.3)
			S.expect(
				all[2].count.DifficultyVoteState - before <= 1,
				"300 votes at once were sent on %d times",
				all[2].count.DifficultyVoteState - before
			)
			S.service("RoundService"):startRound("Classic")
			all[1].fire("CastDifficultyVote", "Easy")
			S.wait(1)
			S.expect(
				S.attr("FL_Difficulty") == "Devil",
				"a vote in the round changes nothing: %s",
				tostring(S.attr("FL_Difficulty"))
			)
		end)
	end,
}
