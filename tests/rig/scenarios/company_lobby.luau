--[[
	company_lobby — whoever goes before there is a round: the host of a party, its guest, somebody asked into it, in the vote
	for the map, in the one on how hard it is to be, in the last second of the countdown, while the map is loading, in the
	search for a match, and as a party is on its way to a server of its own. By closing the game, by REMOVE, by BAN and by
	a BAN Roblox takes long for: the others have to be left with the same, and get their round.
]]

return {
	seconds = 20000,
	run = function(S)
		local GA = S.lib("Net/Attributes").Game
		local W
		local B = S.use("bouncer_lib")
		local function party(c)
			local last = c.last.PartyState and c.last.PartyState[1]
			return if last and last.inParty then #last.members else 0
		end
		local function ask(c, other, mode)
			c.fire("PartyInvite", other.userId, mode or "Classic")
			S.wait(0.6)
			other.fire("PartyRespond", true)
			S.wait(1)
		end
		local function together(mode)
			ask(W.ana, W.ben, mode)
			S.wait(2)
			W.ana.fire("PartyInvite", W.cat.userId, mode or "Classic")
			S.wait(0.6)
			W.cat.fire("PartyRespond", true)
			S.wait(1)
			S.expect(
				party(W.ben) == 3 and party(W.cat) == 3,
				"a party of three: %d, %d",
				party(W.ben),
				party(W.cat)
			)
		end
		local function vote()
			for _, c in W.all do
				c.fire("RequestMode", "Classic")
			end
			S.till(function()
				return W.dan.last.MapVoteStarted ~= nil
			end, 60, "the vote")
		end
		local function tally()
			local last = W.dan.last.MapVoteUpdated and W.dan.last.MapVoteUpdated[1]
			local sum = 0
			for _, votes in last and last.tally or {} do
				sum += votes
			end
			return string.format("%d votes of %s", sum, tostring(last and last.voters))
		end
		local MOMENTS = {
			{ "host", together },
			{
				"guest",
				function()
					together()
					W.ana, W.ben = W.ben, W.ana
				end,
			},
			{
				"asked",
				function()
					W.ben.fire("PartyInvite", W.ana.userId, "Classic")
					S.wait(0.6)
				end,
				function()
					ask(W.ben, W.cat)
					return "Ben asks Cat: " .. party(W.cat)
				end,
			},
			{
				"asks",
				function()
					W.ana.fire("PartyInvite", W.ben.userId, "Classic")
					S.wait(0.6)
				end,
				function()
					-- He says yes to somebody who has gone.
					W.ben.fire("PartyRespond", true)
					S.wait(1)
					local said = "after saying yes: " .. party(W.ben)
					ask(W.cat, W.ben)
					return said .. ", and with Cat: " .. party(W.ben)
				end,
			},
			{
				"on_the_way",
				function()
					together("Campaign")
					for _, c in { W.ana, W.ben, W.cat } do
						c.fire("PartyReady", true)
					end
					S.wait(0.5)
					W.ana.fire("PartyLaunch")
					S.wait(0.3)
				end,
				function()
					S.wait(8)
					return string.format(
						"Ben %s",
						if W.ben.gone
							then "has gone to the party's server"
							else "is here, in a party of " .. party(W.ben)
					)
				end,
			},
			{
				"searching",
				function()
					W.ana.fire("QuickMatch", true)
					S.wait(1.5)
				end,
			},
			{
				"map_vote",
				function()
					vote()
					W.ana.fire("CastMapVote", W.dan.last.MapVoteStarted[1].options[2].id)
					W.ben.fire("CastMapVote", W.dan.last.MapVoteStarted[1].options[1].id)
					S.wait(0.6)
				end,
				tally,
			},
			{
				"hard_vote",
				function()
					vote()
					for _, c in W.all do
						c.fire("CastMapVote", "Clinton")
					end
					S.till(function()
						local last = W.dan.last.DifficultyVoteState and W.dan.last.DifficultyVoteState[1]
						return type(last) == "table" and last.open == true
					end, 40, "the vote on how hard")
					W.ana.fire("CastDifficultyVote", "Devil")
					S.wait(0.5)
				end,
			},
			{
				"loading",
				function()
					vote()
					for _, c in W.all do
						c.fire("CastMapVote", "Clinton")
					end
					S.till(function()
						for _, c in W.all do
							c.fire("CastDifficultyVote", "Easy")
						end
						return S.attr(GA.RoundState) == "Starting"
					end, 90, "the round is set up")
				end,
			},
		}
		local WAYS = { "leaves", "removed", "banned", "slowban" }
		local first = true
		for _, row in MOMENTS do
			if S.opt("only", row[1]) ~= row[1] then
				continue
			end
			local book = {}
			for _, way in WAYS do
				if not first then
					S.restart()
				end
				first = false
				for id in S.E.bans do
					S.E.bans[id] = nil
				end
				S.E.banDelay = if way == "slowban" then 10 else 0.3
				local owner = B.owner()
				W = {
					owner = owner,
					ana = S.join("Ana"),
					ben = S.join("Ben"),
					cat = S.join("Cat"),
					dan = S.join("Dan"),
				}
				W.all = { owner, W.ana, W.ben, W.cat, W.dan }
				S.till(function()
					for _, c in W.all do
						if not c.loaded then
							return false
						end
					end
					return true
				end, 30, "everybody is there")
				S.wait(1)
				row[2]()
				local ana, seen = W.ana, {}
				if way == "leaves" then
					S.leave(ana)
				elseif way == "removed" then
					owner.fire("BouncerAct", { what = "Remove", id = ana.userId })
				else
					owner.fire("BouncerAct", { what = "Ban", id = ana.userId, span = "Week" })
				end
				S.till(function()
					return ana.gone
				end, 6, row[1] .. "/" .. way .. ": out")
				S.wait(2)
				seen.after = if row[3] then row[3]() else ""
				for who, c in { ben = W.ben, cat = W.cat, dan = W.dan } do
					seen["party " .. who] = tostring(party(c))
				end
				-- And there is a round for those who are here.
				local here = {}
				for _, c in { owner, W.ben, W.cat, W.dan } do
					if not c.gone then
						table.insert(here, c)
						if party(c) == 0 or c == W.ben or c == owner then
							c.fire("RequestMode", "Classic")
						end
					end
				end
				local got = S.till(function()
					for _, c in here do
						if S.attr(GA.RoundState) == "Lobby" then
							c.fire("CastMapVote", "Clinton")
							c.fire("CastDifficultyVote", "Easy")
						end
					end
					S.wait(1)
					for _, c in here do
						if not c.root() then
							return false
						end
					end
					return S.attr(GA.RoundState) ~= "Lobby"
				end, 150, row[1] .. "/" .. way .. ": a round for those who are here")
				seen.round = tostring(got ~= nil)
				S.expect(S.errors() == 0, "%s/%s: %d errors", row[1], way, S.errors())
				book[way] = seen
			end
			S.log(
				"== %-12s %s; parties %s %s",
				row[1],
				book.leaves.after,
				book.leaves["party ben"],
				book.leaves["party cat"]
			)
			for way, seen in book do
				for key, value in seen do
					if value ~= book.leaves[key] then
						S.expect(
							way == "slowban",
							"%s/%s %s: %s, and %s after closing the game",
							row[1],
							way,
							key,
							value,
							book.leaves[key]
						)
						S.log(
							"   (%s/%s %s: %s, and %s after closing the game)",
							row[1],
							way,
							key,
							value,
							book.leaves[key]
						)
					end
				end
			end
		end
	end,
}
