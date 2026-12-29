--[[
	vote_dice — lobbies in which things happen by dice, while the vote for the map is open (GameModeConfig.FirstRound.Vote,
	Round/MatchmakingService, Round/MapVoteService): people come and go, pick other modes, go back to the menu, look for a
	match, vote. Four rules hold in every one of them:

		a vote ends when its clock said so, and the round does not begin before that
		whoever has company has nineteen seconds at least, unless it is decided
		the round begins when the lobby's clock said so
		no lobby has a clock and no round

		python3 -I tests/rig/server.py . vote_dice -q cpu=500 dice=1 many=60

		dice=<number>   other dice
		many=<number>   so many lobbies, each on a server of its own (12)
		show=1          what happened in each, and not only in those that broke a rule

	-- all also runs it with: dice=2 signals=immediate
]]

return {
	seconds = 90000,
	-- Whoever looks for another server stays here: a lobby in which everybody is gone has no clock to look at.
	config = { teleport = "refuse" },
	run = function(S)
		local GA = S.lib("Net/Attributes").Game
		-- Dice of its own: the same lobbies come up again whatever the server does with its own Random.
		local seed = S.opt("dice", 1) * 7919 + 13
		local function chance(): number
			seed = (seed * 48271) % 2147483647
			return seed / 2147483647
		end
		local function roll(from: number, to: number): number
			return from + math.floor(chance() * (to - from + 1))
		end
		local function clock(): number
			return S.world():GetServerTimeNow()
		end
		local function inLobby(): boolean
			return S.attr(GA.RoundState) == "Lobby" and S.service("RoundService"):getState() == "Lobby"
		end
		local MODES = { "Campaign", "Classic", "Campaign", "Classic", "Versus", "EveryMan" }

		for try = 1, S.opt("many", 12) do
			if try > 1 then
				S.restart()
			end
			local from, log, broken = clock(), {}, {}
			local function note(text: string, ...)
				table.insert(log, string.format("%5.1f  ", clock() - from) .. string.format(text, ...))
			end
			local function fault(text: string, ...)
				local said = string.format(text, ...)
				table.insert(broken, said)
				note("<<< %s", said)
			end

			-- What the first one's screen holds: the end of the vote, and of the lobby's count.
			local vote: number?, lobby: number? = nil, nil
			local opened, settled, over = 0, false, false
			local people, count = {}, 0
			local function come(rounds: number, watched: boolean?): any
				count += 1
				local c = S.join(string.format("P%dx%d", count, try))
				if watched then
					c.on("MapVoteStarted", function(said)
						vote, opened, settled = said.endsAt, clock(), false
						note("the vote opens until %.1f", said.endsAt - from)
					end)
					c.on("MapVoteUpdated", function(said)
						if vote and math.abs(said.endsAt - vote) > 0.05 then
							settled = settled or said.endsAt < vote
							vote = said.endsAt
							note("it moves to %.1f", said.endsAt - from)
						end
					end)
					c.on("MapVoteResult", function()
						note("its result")
						if vote and not over then
							if math.abs(clock() - vote) > 0.6 then
								fault("the vote ends %.1f s from what it said", clock() - vote)
							end
							if
								not settled
								and #S.G.game:GetService("Players"):GetPlayers() > 1
								and clock() - opened < 19
							then
								fault("somebody in company had %.1f s", clock() - opened)
							end
						end
						vote = nil
					end)
					c.on("LobbyStateChanged", function(said)
						if said.endsAt == 0 then
							lobby = nil
						elseif math.abs(said.endsAt - (lobby or 0)) > 0.3 then
							lobby = said.endsAt
							note("the lobby counts to %.1f, %s", said.endsAt - from, said.mode)
						end
					end)
				end
				S.till(function()
					return c.loaded and S.service("ProfileService"):isReady(c.player)
				end, 60, "somebody is here")
				S.service("ProfileService"):getLifetime(c.player).rounds = rounds
				table.insert(people, c)
				return c
			end

			local a = come(0, true)
			from = clock()
			note("%s picks Campaign", a.name)
			a.fire("RequestMode", "Campaign")
			local acts, last = roll(0, 6), nil
			while clock() < from + 150 and inLobby() do
				last = lobby or last
				if acts > 0 and chance() < 0.06 then
					acts -= 1
					local what, who = roll(1, 9), people[roll(1, #people)]
					if what <= 2 and #people < 4 then
						note("somebody comes")
						come(if chance() < 0.5 then 0 else 5)
					elseif what == 3 and #people > 1 then
						local gone = roll(2, #people)
						note("%s goes", people[gone].name)
						S.leave(people[gone])
						table.remove(people, gone)
					elseif what <= 5 then
						local mode = MODES[roll(1, #MODES)]
						note("%s picks %s", who.name, mode)
						who.fire("RequestMode", mode)
					elseif what == 6 then
						note("%s goes back to the menu", who.name)
						who.fire("LeaveMatch")
					elseif what == 7 then
						local on = chance() < 0.5
						note("%s: quick match %s", who.name, tostring(on))
						who.fire("QuickMatch", on)
					elseif what == 8 and a.last.MapVoteStarted then
						local options = a.last.MapVoteStarted[1].options
						note("%s votes", who.name)
						who.fire("CastMapVote", options[roll(1, #options)].id)
					else
						note("%s: find another server", who.name)
						who.fire("FindAnotherServer")
					end
				elseif acts == 0 and not lobby and chance() < 0.02 then
					note("%s picks again", a.name)
					a.fire("RequestMode", "Classic")
				end
				S.wait(0.1)
			end
			over = true
			if inLobby() then
				note("no round")
				if lobby then
					fault("a lobby with a clock and no round")
				end
			else
				note("the round begins")
				if vote and vote - clock() > 0.6 then
					fault("the round begins %.1f s before the vote's end", vote - clock())
				end
				if last and math.abs(clock() - last) > 0.9 then
					fault("the round begins %.1f s from what the lobby said", clock() - last)
				end
			end
			S.expect(#broken == 0, "lobby %d: %s", try, table.concat(broken, "; "))
			if #broken > 0 or S.opt("show", nil) then
				for _, line in log do
					S.log("    %s", line)
				end
			end
		end
	end,
}
