--[[
	votes — the vote on the map: four players of whom one says nothing, one changes his mind and one leaves with his
	vote; a clear winner is played and ends the waiting; a tie is broken among those who are in it and away from the map
	that was just played; and a vote for something that is not on the card counts for nothing.
]]

return {
	seconds = 1500,
	config = { studio = true },
	run = function(S)
		local checks = S.use("checks")
		local GA = S.lib("Net/Attributes").Game
		local clients = { S.join("Ana"), S.join("Ben"), S.join("Cat"), S.join("Dan") }
		local ana, ben, cat, dan = clients[1], clients[2], clients[3], clients[4]
		S.till(function()
			for _, c in clients do
				if not c.loaded then
					return false
				end
			end
			return true
		end, 20, "everybody has loaded")
		S.expect(
			(ana.count.MapVoteStarted or 0) == 0,
			"a vote came up over the menu before anybody had picked a mode"
		)

		-- A vote opens for everybody who picks, and gives back what is on its cards.
		local function open(who: { any }): { string }
			local before = {}
			for _, c in who do
				before[c] = c.count.MapVoteStarted or 0
				c.fire("RequestMode", "Classic")
			end
			S.till(function()
				for _, c in who do
					if (c.count.MapVoteStarted or 0) <= before[c] then
						return false
					end
				end
				return true
			end, 40, "the vote is on every screen")
			local ids = {}
			for _, card in who[1].last.MapVoteStarted[1].options do
				table.insert(ids, card.id)
			end
			S.expect(#ids >= 4, "there are only %d maps to vote for", #ids)
			return ids
		end
		local function tally(): any
			return ana.last.MapVoteUpdated[1]
		end
		local function over(): string
			local before = ana.count.MapVoteResult or 0
			S.till(function()
				return (ana.count.MapVoteResult or 0) > before
			end, 40, "the vote is over")
			return ana.last.MapVoteResult[1].winner
		end
		local function round(): string
			S.till(function()
				return S.attr(GA.RoundState) ~= "Lobby"
			end, 90, "the round begins")
			S.till(function()
				return ana.root() ~= nil
			end, 40, "Ana has a body")
			return S.attr(GA.CurrentMap)
		end
		local function home(who: { any })
			S.ready(who)
			S.till(function()
				return S.attr(GA.RoundState) == "InProgress"
			end, 60, "the round runs")
			for _, c in who do
				c.fire("LeaveMatch")
			end
			checks.menu(who, "left")
		end

		-- ── a clear winner ──────────────────────────────────────────────────

		local ids = open(clients)
		ana.fire("CastMapVote", "Clinton")
		ben.fire("CastMapVote", "Crossroads")
		S.wait(0.5)
		S.expect(
			tally().tally.Clinton == 1 and tally().tally.Crossroads == 1,
			"two votes are not counted as two"
		)
		-- Said twice is said once, and what is not on the card is nothing.
		ana.fire("CastMapVote", "Clinton")
		cat.fire("CastMapVote", "Atlantis")
		S.wait(0.5)
		S.expect(
			tally().tally.Clinton == 1,
			"a vote given twice counts %s times",
			tostring(tally().tally.Clinton)
		)
		S.expect(tally().voters == 2, "%s have voted, and it were two", tostring(tally().voters))
		ben.fire("CastMapVote", "Clinton") -- changes his mind
		cat.fire("CastMapVote", "Clinton")
		S.wait(0.5)
		S.expect(
			tally().tally.Clinton == 3 and tally().tally.Crossroads == 0,
			"after a change of mind it is %s to %s",
			tostring(tally().tally.Clinton),
			tostring(tally().tally.Crossroads)
		)
		local from = S.now()
		S.expect(over() == "Clinton", "the winner is %s", tostring(ana.last.MapVoteResult[1].winner))
		S.expect(S.now() - from < 8, "a vote nobody can change any more took another %.0f s", S.now() - from)
		S.expect(round() == "Clinton", "the round is on %s", tostring(S.attr(GA.CurrentMap)))
		S.expect(dan.root() ~= nil, "Dan did not vote and is not in the round")
		home(clients)

		-- ── a tie, and one who leaves ───────────────────────────────────────

		ids = open(clients)
		S.expect(table.find(ids, "Clinton") ~= nil, "the last map is not on the card")
		ana.fire("CastMapVote", "Clinton")
		ben.fire("CastMapVote", "Crossroads")
		cat.fire("CastMapVote", "Backrooms")
		dan.fire("CastMapVote", "Backrooms")
		S.wait(0.5)
		S.expect(tally().tally.Backrooms == 2, "Backrooms has %s votes", tostring(tally().tally.Backrooms))
		S.leave(dan)
		S.wait(0.5)
		S.leave(cat)
		S.wait(0.5)
		clients = { ana, ben }
		local winner = over()
		S.log("a tie between Clinton, just played, and Crossroads: %s", winner)
		S.expect(winner == "Crossroads", "a tie between the last map and Crossroads goes to %s", winner)
		S.expect(round() == winner, "the round is on %s", tostring(S.attr(GA.CurrentMap)))
		home(clients)

		-- ── nobody says anything ────────────────────────────────────────────

		ids = open(clients)
		winner = over()
		S.log("nobody voted: %s", winner)
		S.expect(table.find(ids, winner) ~= nil, "nobody voted, and the winner is %s", winner)
		S.expect(winner ~= "Crossroads", "nobody voted, and it is the same map again")
		S.expect(round() == winner, "the round is on %s", tostring(S.attr(GA.CurrentMap)))

		-- ── after a won round, with one who goes in the middle of it ─────────

		S.till(function()
			return S.attr(GA.RoundState) == "InProgress"
		end, 60, "the round runs")
		S.ready(clients)
		local seen = ana.count.MapVoteStarted
		S.expect(checks.switch("EndRound:win"))
		S.till(function()
			return ana.count.MapVoteStarted > seen
		end, 30, "a won round is followed by a vote")
		ben.fire("CastMapVote", "Zombieville")
		S.wait(0.5)
		S.leave(ben)
		S.wait(0.5)
		ana.fire("CastMapVote", "Clinton")
		winner = over()
		S.expect(winner == "Clinton", "the vote of somebody who has left counts: %s", winner)
		S.till(function()
			return S.attr(GA.RoundState) == "Starting" and S.attr(GA.CurrentMap) == "Clinton"
		end, 60, "the next round is on the map that won")
		home({ ana })
	end,
}
