--[[
	fix_results_versus — what the posters of a VERSUS match are told, while people leave it at the worst moment: whose
	row says `infected` is who played them in the half that ended, also for somebody whose match ends with the other
	side gone; who won comes after the poster and once, with the points of the side it is sent to; that poster stays up
	for as long as MatchResultsDuration says and then the team goes home; and a Classic round on the same server
	afterwards says neither and has its own eight seconds.
]]

return {
	seconds = 1800,
	config = { studio = true },
	run = function(S)
		local GA = S.lib("Net/Attributes").Game
		local MM = S.lib("Config/GameModeConfig").Matchmaking
		local clock = S.G.core.S
		-- How long after `from` this player is sent home to the menu.
		local function home(c, from: number, seconds: number, tag: string)
			S.till(function()
				return c.gone or c.get("Player", "LeftMatch") == true
			end, 40, tag .. ": everybody goes home")
			local took = clock.now - from
			S.log("%s: %s is sent home after %.1f s", tag, c.name, took)
			S.expect(math.abs(took - seconds) <= 1, "%s: sent home after %.1f s, not %d", tag, took, seconds)
		end
		for _, case in { "all stay", "one leaves the match", "one is gone at half time", "a side is gone" } do
			local clients = S.round({ mode = "Versus", map = "Clinton", players = 4 })
			local told = {}
			for _, c in clients do
				told[c] = {}
				c.on("RoundEnded", function(payload)
					table.insert(told[c], { ended = payload })
				end)
				c.on("Subtitle", function(payload)
					if type(payload) == "table" and payload.match ~= nil then
						table.insert(told[c], { match = payload.match })
					end
				end)
			end
			local function running()
				return S.till(function()
					return S.attr(GA.RoundState) == "InProgress"
				end, 120, case .. ": the half runs")
			end
			local function roles()
				local out = {}
				for _, c in clients do
					if not c.gone then
						out[c] = c.get("Player", "VersusRole")
					end
				end
				return out
			end
			local function board(c, was, tag)
				local last = nil
				for _, each in told[c] do
					last = each.ended or last
				end
				if not S.expect(last ~= nil, "%s: %s has a poster", tag, c.name) then
					return
				end
				for other, role in was do
					local row = last.scores[other.name]
					if row then
						S.expect(
							(row.infected == true) == (role == "Infected"),
							"%s: %s played as %s and infected says %s",
							tag,
							other.name,
							tostring(role),
							tostring(row.infected)
						)
					end
				end
			end
			S.ready(clients)
			if not running() then
				return
			end
			S.wait(6)
			local was = roles()
			S.service("RoundService"):endRound("TeamWipe")
			S.wait(1)
			for _, c in clients do
				board(c, was, case .. ", first half")
				for _, each in told[c] do
					S.expect(each.match == nil, "%s: no match has ended at half time", case)
				end
			end
			if case == "one is gone at half time" then
				S.leave(clients[4])
			end
			S.till(function()
				return S.attr(GA.RoundState) ~= "TeamWipe"
			end, 90, case .. ": half time is over")
			if not running() then
				return
			end
			S.wait(8)
			was = roles()
			if case == "one leaves the match" then
				clients[4].fire("LeaveMatch")
				S.wait(1)
				was[clients[4]] = nil
			elseif case == "a side is gone" then
				for _, c in clients do
					if was[c] == "Infected" then
						c.fire("LeaveMatch")
						was[c] = nil
					end
				end
				S.wait(1)
				-- One of those who are left is taken over to the empty side.
				for c, role in roles() do
					was[c] = if was[c] then role else nil
				end
			end
			for _, c in clients do
				table.clear(told[c])
			end
			local ended = clock.now
			local whole = S.attr(GA.RoundState) == "InProgress"
			if whole then
				S.service("RoundService"):endRound("TeamWipe")
			end
			S.wait(1)
			local pairs_ = {}
			for c in was do
				board(c, was, case .. ", second half")
				local count, at, poster = 0, nil, nil
				for index, each in told[c] do
					if each.match then
						count += 1
						at = index
						table.insert(pairs_, each.match)
					else
						poster = index
					end
				end
				S.expect(count == 1, "%s: %s hears who won %d times", case, c.name, count)
				S.expect(at and poster and at > poster, "%s: after the poster is up", case)
				local match = if at then told[c][at].match else nil
				if match then
					S.log(
						"%s: %s (%s) %s %s to %s",
						case,
						c.name,
						tostring(was[c]),
						tostring(match.won),
						tostring(match.mine),
						tostring(match.theirs)
					)
					S.expect(
						match.won == nil and match.mine == match.theirs
							or match.won == (match.mine > match.theirs),
						"%s: won and the points agree",
						case
					)
				end
			end
			if whole then
				for c in was do
					home(c, ended, MM.MatchResultsDuration, case)
				end
			end
			S.restart()
		end

		local clients = S.round({ mode = "Classic", map = "Clinton", players = 2 })
		local last = nil
		clients[1].on("RoundEnded", function(payload)
			last = payload
		end)
		S.ready(clients)
		S.till(function()
			return S.attr(GA.RoundState) == "InProgress"
		end, 60, "Classic runs")
		S.wait(5)
		local ended = clock.now
		S.service("RoundService"):endRound("TeamWipe")
		S.wait(1)
		for name, row in last and last.scores or {} do
			S.expect(row.infected == nil, "Classic: nobody is infected (%s)", name)
		end
		S.expect(last ~= nil, "Classic: there is a poster")
		home(clients[1], ended, MM.ResultsDuration, "Classic")
	end,
}
