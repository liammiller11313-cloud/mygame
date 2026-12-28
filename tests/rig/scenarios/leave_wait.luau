--[[
	leave_wait — how long the next round is waited for (MatchmakingService's nothingOpen): shorter once everything is
	voted for and everybody has picked, alone and with others, on a fresh server and after a round that was won or lost;
	and never shorter while somebody has not picked, a vote is open, a party is on its way or somebody is searching.
	What the clock says never goes up by itself. Each case has a server of its own, `case=<part of its name>` runs one.
	On a copy of the tree with both numbers at 20 every case waits its twenty seconds.
]]

return {
	seconds = 6000,
	run = function(S)
		local MM = S.lib("Config/GameModeConfig").Matchmaking
		local on = MM.LobbyCountdownAlone < MM.LobbyCountdown
		local only = S.opt("case", nil)
		local first = true

		local W = {}
		function W.started()
			local state = S.attr("FL_RoundState")
			return state == "Starting" or state == "InProgress"
		end
		function W.ends()
			return S.service("MatchmakingService"):getLobbyState().endsAt
		end
		function W.join(names)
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
			-- Whoever is here for the first time and alone plays on EASY and is not asked (alone_first): these have played.
			for _, c in out do
				S.service("ProfileService"):getLifetime(c.player).rounds = 5
			end
			S.wait(1)
			return out
		end
		function W.pick(all, mode)
			for _, c in all do
				c.fire("RequestMode", mode or "Classic")
			end
			S.till(function()
				return (all[1].count.MapVoteStarted or 0) > 0
			end, 5, "the vote for the map")
			S.wait(0.5)
		end
		function W.map(all)
			for _, c in all do
				c.fire("CastMapVote", "Crossroads")
			end
		end
		function W.open(c)
			local last = c.last.DifficultyVoteState
			return last ~= nil and last[1].open
		end
		-- Both votes, by everybody. Says when the last of it was over.
		function W.votes(all)
			W.map(all)
			S.till(function()
				return W.open(all[1])
			end, 25, "the vote for the difficulty")
			for _, c in all do
				c.fire("CastDifficultyVote", "Medium")
			end
			S.till(function()
				return not W.open(all[1])
			end, 10, "it is over")
			return S.now()
		end
		--[[ To the start of the round, and what the clock said on the way: once nothing is open it never goes up. ]]
		function W.start(tag)
			local from, last = S.now(), W.ends()
			while not W.started() and S.now() - from < 90 do
				S.wait(0.25)
				local now = if W.started() then last else W.ends()
				S.expect(now <= last + 0.3, "%s: the clock went up by %.1f s", tag, now - last)
				last = now
			end
			S.expect(W.started(), "%s: the round starts", tag)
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
		local show = S.lib("Config/HardnessConfig").Vote.Show

		case("alone", function()
			local all = W.join({ "Ana" })
			local from = S.now()
			W.pick(all)
			W.votes(all)
			local took = W.start("alone")
			S.log("%.1f s after the last vote, %.1f s after the pick", took, S.now() - from)
			if on then
				S.expect(math.abs(took - show - MM.LobbyCountdownAlone) < 1, "it is %.1f s", took)
				S.expect(S.now() - from < 14, "and no twenty seconds: %.1f", S.now() - from)
			else
				S.expect(
					math.abs(S.now() - from - 20) < 1.5,
					"twenty seconds, as it was: %.1f",
					S.now() - from
				)
			end
		end)

		case("two", function()
			local all = W.join({ "Ana", "Ben" })
			local from = S.now()
			W.pick(all)
			W.votes(all)
			local took = W.start("two")
			S.log("%.1f s after the last vote, %.1f s after the pick", took, S.now() - from)
			S.expect(S.now() - from < 20.5 + show, "never later than before: %.1f", S.now() - from)
			if on then
				S.expect(took < MM.LobbyCountdownDecided + show + 1, "it is %.1f s", took)
			end
		end)

		case("nobody votes", function()
			local all = W.join({ "Ana", "Ben" })
			local from = S.now()
			W.pick(all, "EveryMan")
			W.start("no votes")
			S.log("%.1f s after the pick", S.now() - from)
			S.expect(S.now() - from < 21.5, "it is no longer than it was: %.1f", S.now() - from)
			S.expect(S.now() - from > 18.5, "nor cut short under an open vote: %.1f", S.now() - from)
		end)

		case("one has not picked", function()
			local all = W.join({ "Ana", "Ben" })
			local from = S.now()
			W.pick({ all[1] })
			W.map({ all[1] })
			W.start("the other reads the menu")
			S.expect(S.now() - from > 18.5, "somebody in the menu keeps the time: %.1f s", S.now() - from)
		end)

		case("a vote is a pick", function()
			local all = W.join({ "Ana", "Ben" })
			local from = S.now()
			W.pick({ all[1] })
			W.votes(all)
			W.start("Ben only votes")
			S.log("%.1f s after the pick", S.now() - from)
			if on then
				S.expect(S.now() - from < 18, "who votes has picked: %.1f s", S.now() - from)
			end
		end)

		case("joins at second 6", function()
			local all = W.join({ "Ana" })
			W.pick(all)
			W.votes(all)
			S.wait(show + 1)
			local before = W.ends()
			local late = S.join("Ben")
			S.wait(0.5)
			S.expect(W.ends() <= before + 0.1, "somebody coming in does not make it longer")
			W.start("a late one")
			S.till(function()
				return late.loaded
			end, 20, "Ben has loaded")
			late.fire("RequestMode", "Classic")
			S.wait(6)
			S.expect(late.player:GetAttribute("FL_LeftMatch") ~= true, "and he is in the round")
		end)

		case("a party on its way", function()
			local all = W.join({ "Ana", "Ben" })
			local lobbies = S.service("LobbyService")
			local real = lobbies.isSending
			lobbies.isSending = function()
				return true
			end
			local from = S.now()
			W.pick(all)
			W.votes(all)
			W.start("a party")
			lobbies.isSending = real
			S.expect(S.now() - from > 18.5, "it keeps its time: %.1f s", S.now() - from)
			S.expect(lobbies:isSending() == false, "and with no party on its way it says no")
		end)

		for _, outcome in { "Victory", "TeamWipe" } do
			for _, names in { { "Ana" }, { "Ana", "Ben" }, { "A", "B", "C", "D", "E", "F", "G", "H" } } do
				case(string.format("after %s, %d", outcome, #names), function()
					local all = W.join(names)
					W.pick(all)
					W.votes(all)
					W.start("the first")
					S.ready(all)
					S.till(function()
						return S.attr("FL_WavePhase") == "Active"
					end, 120, "the first wave")
					local maps = all[1].count.MapVoteStarted
					local from = S.now()
					S.service("RoundService"):endRound(outcome)
					if outcome == "TeamWipe" then
						-- Everybody is sent to the menu, and picks again there.
						S.till(function()
							return S.attr("FL_RoundState") == "Lobby"
						end, 60, "the lobby")
						S.log("the lobby after %.1f s", S.now() - from)
						for _, c in all do
							c.fire("RequestMode", "Classic")
						end
					end
					S.till(function()
						return (all[1].count.MapVoteStarted or 0) > maps
					end, 60, "the vote for the map")
					S.log("the vote for the map after %.1f s", S.now() - from)
					S.wait(0.5)
					if S.service("MapVoteService"):isActive() then
						W.map(all)
					end
					S.till(function()
						return W.open(all[1])
					end, 40, "the vote for the difficulty")
					for _, c in all do
						c.fire("CastDifficultyVote", "Medium")
					end
					S.till(W.started, 90, "the next round")
					S.log("the next round after %.1f s", S.now() - from)
					S.expect(S.now() - from < 53, "never later than before: %.1f", S.now() - from)
				end)
			end
		end
	end,
}
