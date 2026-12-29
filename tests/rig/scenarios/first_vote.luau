--[[
	first_vote — for how long the vote for the map is open and the lobby counts: ten seconds for somebody who has never
	finished a round and is alone on the server (GameModeConfig.FirstRound.Vote), twenty for everybody else. Whoever comes
	while it runs brings the twenty back, counted from when it was opened, on every screen and in the round's own start.
	And in every case a vote ends when its clock said it would: the lobby's count may not be over before it.
	`case=` runs one of them, `mode=` in Classic or Campaign.
]]

return {
	seconds = 6000,
	run = function(S)
		local GA = S.lib("Net/Attributes").Game
		local Modes = S.lib("Config/GameModeConfig")
		local only, first = S.opt("case", nil), true
		local MODE = S.opt("mode", "Campaign")
		local SHORT, WHOLE = Modes.FirstRound.Vote, S.lib("Config/MapConfig").Vote.DurationSeconds
		local function case(name: string, f: () -> ())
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
		local function clock(): number
			return S.world():GetServerTimeNow()
		end
		local function join(name: string, rounds: number?): any
			local c = S.join(name)
			c.ends, c.lobby, c.opened = {}, {}, 0
			c.on("MapVoteStarted", function(said)
				c.opened += 1
				table.insert(c.ends, said.endsAt)
			end)
			c.on("MapVoteUpdated", function(said)
				if said.endsAt ~= c.ends[#c.ends] then
					if #c.ends > 0 and said.endsAt > c.ends[#c.ends] then
						c.voteGrew = c.voteGrew or clock()
					end
					table.insert(c.ends, said.endsAt)
				end
			end)
			c.on("MapVoteResult", function()
				local left = (c.ends[#c.ends] or 0) - clock()
				S.expect(left < 0.7, "%s: the vote is cut off %.1f s before its end", name, left)
			end)
			c.on("LobbyStateChanged", function(said)
				if said.endsAt > 0 and math.abs(said.endsAt - (c.lobby[#c.lobby] or 0)) > 0.3 then
					if #c.lobby > 0 and said.endsAt > c.lobby[#c.lobby] then
						c.lobbyGrew = c.lobbyGrew or clock()
					end
					table.insert(c.lobby, said.endsAt)
				end
			end)
			if rounds then
				S.till(function()
					return c.loaded and S.service("ProfileService"):isReady(c.player)
				end, 60, name .. " is here")
				S.service("ProfileService"):getLifetime(c.player).rounds = rounds
			end
			return c
		end
		-- They pick, and the vote opens: when that was.
		local function pick(c: any, mode: string?): number
			local votes = c.opened
			c.fire("RequestMode", mode or MODE)
			S.till(function()
				return c.opened > votes
			end, 5, "the vote opens")
			return clock()
		end
		-- What a screen holds for the end of the vote and of the lobby's count, from `at` on.
		local function told(c: any, at: number, vote: number, lobby: number?)
			local ends = (c.ends[#c.ends] or 0) - at
			S.expect(
				math.abs(ends - vote) < 0.6,
				"%s: the vote ends after %.1f s and not %.1f",
				c.name,
				ends,
				vote
			)
			if lobby then
				local count = (c.lobby[#c.lobby] or 0) - at
				S.expect(
					math.abs(count - lobby) < 0.9,
					"%s: the lobby counts %.1f s and not %.1f",
					c.name,
					count,
					lobby
				)
			end
		end
		-- And when the round really begins.
		local function begins(at: number, after: number, most: number?)
			S.till(function()
				return S.attr(GA.RoundState) ~= "Lobby"
			end, 60, "the round begins")
			local took = clock() - at
			S.expect(
				took > after - 0.6 and took < (most or after + 1.2),
				"the round begins after %.1f s and not %.1f",
				took,
				after
			)
		end
		-- With somebody who is not new the difficulty is voted for as well: only that nobody is robbed of time counts.
		local LATER = 60

		for _, mode in { MODE, if MODE == "Campaign" then "Classic" else "Campaign" } do
			case("new and alone, " .. mode, function()
				local a = join("Ana", 0)
				local at = pick(a, mode)
				S.wait(1)
				told(a, at, SHORT, SHORT)
				begins(at, SHORT)
				S.expect(a.opened == 1 and #a.ends == 1, "the clock was moved: %d ends", #a.ends)
			end)
		end
		case("somebody with rounds behind them", function()
			local a = join("Ana", 3)
			local at = pick(a)
			S.wait(1)
			told(a, at, WHOLE)
			begins(at, WHOLE, LATER)
		end)
		case("new and alone, and picks one", function()
			local a = join("Ana", 0)
			local at = pick(a)
			S.wait(2)
			a.fire("CastMapVote", a.last.MapVoteStarted[1].options[2].id)
			S.wait(1)
			told(a, at, 5)
			begins(at, SHORT, SHORT + 1)
			S.expect(S.attr(GA.CurrentMap) ~= nil, "a map")
		end)
		for _, after in { 0.3, 4, 9.4 } do
			for _, rounds in { 9, 0 } do
				case(
					string.format("a friend %s after %.1f s", if rounds == 0 then "who is new" else "", after),
					function()
						local a = join("Ana", 0)
						local at = pick(a)
						while clock() < at + after do
							S.wait(0.05)
						end
						local b = join("Bea")
						S.wait(0.6)
						told(a, at, WHOLE)
						told(b, at, WHOLE)
						-- The fuse is drawn by both ends: apart, it would dip for a moment and jump.
						S.expect(
							math.abs((a.voteGrew or 0) - (a.lobbyGrew or 99)) < 0.02,
							"the two clocks grew apart: %s and %s",
							tostring(a.voteGrew),
							tostring(a.lobbyGrew)
						)
						S.expect(
							#b.lobby > 0 and b.lobby[1] - at > WHOLE - 0.9 and b.ends[1] - at > WHOLE - 0.9,
							"Bea's first look at the clock: %.1f and %.1f s",
							(b.lobby[1] or 0) - at,
							(b.ends[1] or 0) - at
						)
						S.till(function()
							return b.loaded and S.service("ProfileService"):isReady(b.player)
						end, 30, "Bea is here")
						S.service("ProfileService"):getLifetime(b.player).rounds = rounds
						if S.attr(GA.RoundState) == "Lobby" then
							b.fire("RequestMode", MODE)
						end
						begins(at, WHOLE, LATER)
						S.expect(a.opened == 1 and b.opened == 1, "the vote was opened again")
					end
				)
			end
		end
		case("a friend after it is decided", function()
			local a = join("Ana", 0)
			local at = pick(a)
			S.wait(2)
			a.fire("CastMapVote", a.last.MapVoteStarted[1].options[1].id)
			S.wait(1)
			local b = join("Bea")
			S.wait(0.6)
			-- What she picked stands, as in every vote that is settled; and there is time for the other one to get ready.
			told(a, at, 5)
			begins(at, WHOLE, LATER)
			S.expect(b.player.Parent ~= nil, "Bea is here")
		end)
		case("two who are new", function()
			local a, b = join("Ana", 0), join("Bea", 0)
			local at = pick(a)
			S.wait(1)
			told(a, at, WHOLE)
			told(b, at, WHOLE)
			-- One goes: what is on the clock stays.
			S.wait(3)
			S.leave(b)
			S.wait(2)
			told(a, at, WHOLE)
			begins(at, WHOLE)
		end)
		case("another mode in the middle of it", function()
			local a = join("Ana", 0)
			local at = pick(a, "Campaign")
			S.wait(4)
			at = pick(a, "Classic")
			S.wait(1)
			told(a, at, SHORT, SHORT)
			begins(at, SHORT)
		end)
		case("back to the menu and in again", function()
			local a = join("Ana", 0)
			local at = pick(a)
			S.wait(3)
			a.fire("LeaveMatch")
			S.wait(1.5)
			a.fire("RequestMode", MODE)
			S.wait(1)
			told(a, at, SHORT)
			begins(at, SHORT, SHORT + 7)
		end)
		case("back to the menu, a friend comes and goes, and in again", function()
			local a = join("Ana", 0)
			local at = pick(a)
			S.wait(2)
			a.fire("LeaveMatch")
			S.wait(1)
			local b = join("Bea", 0)
			S.leave(b)
			S.wait(1)
			a.fire("RequestMode", MODE)
			S.wait(1)
			told(a, at, WHOLE)
			begins(at, WHOLE, WHOLE + 12)
		end)
		case("into the vote of somebody who has gone", function()
			local b, a = join("Bea", 9), join("Ana", 0)
			local at = pick(b)
			S.wait(3)
			S.leave(b)
			S.wait(1)
			a.fire("RequestMode", MODE)
			S.wait(1)
			told(a, at, WHOLE)
			begins(at, WHOLE, WHOLE + 12)
		end)
		case("another mode, and then a friend", function()
			local a = join("Ana", 0)
			pick(a, "Campaign")
			S.wait(4)
			local at = pick(a, "Classic")
			S.wait(2)
			local b = join("Bea")
			S.wait(0.6)
			told(a, at, WHOLE)
			told(b, at, WHOLE)
			begins(at, WHOLE, LATER)
		end)
		case("a friend comes and goes, and then another mode", function()
			local a = join("Ana", 0)
			pick(a, "Campaign")
			S.wait(1)
			local b = join("Bea", 0)
			S.leave(b)
			S.wait(1)
			local at = pick(a, "Classic")
			S.wait(1)
			told(a, at, WHOLE, WHOLE)
			begins(at, WHOLE)
		end)
		case("every man first, and then " .. MODE, function()
			-- They were waited for there, so it goes on as it was: both clocks are whole.
			local a = join("Ana", 0)
			a.fire("RequestMode", "EveryMan")
			S.wait(4)
			local at = pick(a)
			S.wait(1)
			told(a, at, WHOLE, WHOLE)
			begins(at, WHOLE)
		end)
		case("a party that is not sent after all", function()
			local a = join("Ana", 0)
			local at = pick(a)
			S.wait(3)
			local lobbies = S.service("LobbyService")
			local real = lobbies.isSending
			lobbies.isSending = function()
				return true
			end
			S.wait(2)
			lobbies.isSending = real
			S.wait(1)
			told(a, at, WHOLE, WHOLE)
			begins(at, WHOLE)
		end)
		case("a round that does not begin", function()
			S.allow("startRound threw")
			local a = join("Ana", 0)
			local rounds = S.service("RoundService")
			local real, tried = rounds.startRound, 0
			rounds.startRound = function(self, ...)
				tried += 1
				if tried > 1 then
					return real(self, ...)
				end
				S.service("MapVoteService"):consumeDecision()
				S.service("DifficultyVoteService"):consume()
				error("no round this time")
			end
			pick(a)
			S.till(function()
				return a.opened == 2
			end, SHORT + 3, "the vote opens again")
			local at = clock()
			S.wait(1)
			told(a, at, SHORT, SHORT)
			begins(at, SHORT)
			rounds.startRound = real
		end)
		case("versus with one, which is Classic then", function()
			local a = join("Ana", 0)
			local at = pick(a, "Versus")
			S.wait(1)
			told(a, at, SHORT, SHORT)
			begins(at, SHORT)
		end)
		case("every man with one", function()
			-- Held at whole until there are two, and it does not begin.
			local a = join("Ana", 0)
			a.fire("RequestMode", "EveryMan")
			S.wait(32)
			S.expect(S.attr(GA.RoundState) == "Lobby", "a round for two began with one")
			local vote = a.ends[1]
			S.expect(vote == nil or a.lobby[1] == nil or vote - a.lobby[1] > -1, "the vote is the short one")
		end)
		case("a party's own server", function()
			S.config.private = "party"
			S.restart()
			local a = join("Ana", 0)
			local at = pick(a)
			S.wait(1)
			told(a, at, WHOLE)
			while clock() < at + 13 do
				S.wait(0.1)
			end
			S.expect(S.attr(GA.RoundState) == "Lobby", "it began while her friends were still on their way")
			local b = join("Bea", 0)
			begins(at, WHOLE, LATER)
			S.expect(b.player.Parent ~= nil, "Bea is here")
			S.config.private = nil
		end)
		case("a profile that cannot be read", function()
			S.allow("could not load a profile")
			S.E.dataDown = true
			local a = join("Ana")
			S.till(function()
				return S.service("ProfileService"):isDegraded(a.player)
			end, 200, "it is a makeshift one")
			local at = pick(a)
			S.wait(1)
			told(a, at, WHOLE)
			S.E.dataDown = false
		end)
		case("the round after it", function()
			local a = join("Ana", 0)
			local clients = S.round({ mode = "Classic", map = "Clinton", clients = { a } })
			S.ready(clients)
			S.till(function()
				return S.attr("FL_WavePhase") == "Active"
			end, 120, "the first wave")
			S.service("RoundService"):endRound("TeamWipe")
			S.till(function()
				return S.attr(GA.RoundState) == "Lobby"
			end, 120, "the menu")
			S.wait(3)
			S.expect(
				S.service("ProfileService"):getLifetime(a.player).rounds == 1,
				"it was a round (%s)",
				tostring(S.service("ProfileService"):getLifetime(a.player).rounds)
			)
			local at = pick(a, "Classic")
			S.wait(1)
			told(a, at, WHOLE)
		end)
		case("switched off", function()
			S.G.core.E.patch = function(path, source)
				return if string.find(path, "GameModeConfig.lua", 1, true)
					then (string.gsub(source, "(FirstRound = table%.freeze%({%s+Enabled = )true", "%1false"))
					else nil
			end
			S.restart()
			S.expect(S.lib("Config/GameModeConfig").FirstRound.Enabled == false, "it is off")
			local a = join("Ana", 0)
			local at = pick(a)
			S.wait(1)
			told(a, at, WHOLE)
			begins(at, WHOLE)
			S.G.core.E.patch = nil
		end)
	end,
}
