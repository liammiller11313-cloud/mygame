--[[
	att_rounds_evening — people come, go, walk out and change their minds at every moment of an evening: before anybody has
	picked, in each vote, in the countdown, while the map loads, in the film, the prep, a wave, a break, over the results.
	Rounds are ended early, won or lost, so that there are many of them. Nobody plays.

	  whoever wants a round gets one, whatever the others do, and nobody is put into one they walked out of;
	  no round goes on with nobody in it, and none begins on top of another;
	  no screen is told that a map is loading and never that it is there;
	  everybody in a round has a body, on a floor, and not inside somebody else.

	    players=4 minutes=30 modes=Classic,Campaign map=any seed=1 parties=1
]]

return {
	seconds = 9000,
	run = function(S)
		local GA = S.lib("Net/Attributes").Game
		local seed = S.opt("seed", 1)
		math.randomseed(seed * 104729)
		local function roll(n)
			return math.random(1, n)
		end
		local names = { "Ana", "Ben", "Cat", "Dan", "Eve", "Fay", "Gil", "Hal" }
		local size = S.opt("players", 4)
		local modes = string.split(S.opt("modes", "Classic,Campaign,Versus,EveryMan"), ",")
		local maps = { "Zombieville", "Clinton", "Crossroads", "Backrooms" }
		local people, wants, rounds, wavesSeen = {}, {}, 0, 0
		local round, survivors = S.service("RoundService"), S.service("SurvivorService")

		local trail, told = {}, {}
		local function note(text, ...)
			table.insert(trail, string.format("%.1f " .. text, S.now(), ...))
			if S.opt("list", 0) == 1 then
				S.log("%s", trail[#trail])
			end
			if #trail > 26 then
				table.remove(trail, 1)
			end
		end
		local function bad(key, format, ...)
			if not told[key] then
				told[key] = true
				S.expect(
					false,
					"%s\n      before it: %s",
					string.format(format, ...),
					table.concat(trail, "; ")
				)
			end
		end
		local since = {}
		local function hold(key, is, seconds, format, ...)
			if not is then
				since[key] = nil
				return
			end
			since[key] = since[key] or S.now()
			if S.now() - since[key] > seconds then
				bad(key, format, ...)
			end
		end

		local function join(name)
			local c = S.join(name, { load = roll(8) })
			people[name] = c
			wants[name] = nil
			c.on("MapLoading", function(payload)
				c.map = type(payload) == "table" and payload.phase or nil
			end)
			note("%s joins", name)
			return c
		end
		local function some(fits)
			local list = {}
			for name, c in people do
				if not c.gone and c.loaded and (not fits or fits(c, name)) then
					table.insert(list, c)
				end
			end
			return list[#list > 0 and roll(#list) or 1]
		end
		local function act()
			-- A party that was started has gone to a server of its own.
			for name, c in table.clone(people) do
				if c.gone then
					people[name], wants[name] = nil, nil
				end
			end
			local what = roll(100)
			local running = S.attr(GA.RoundState) == "InProgress"
			if S.opt("parties", 0) == 1 and roll(3) == 1 then
				local c, other = some(), some()
				if not c then
					return
				end
				local which = roll(10)
				if which <= 4 then
					note("%s invites %s", c.name, other.name)
					c.fire("PartyInvite", other.player.UserId, modes[roll(#modes)])
				elseif which <= 7 then
					note("%s says yes", c.name)
					c.fire("PartyRespond", true)
				elseif which == 8 then
					note("%s leaves the party", c.name)
					c.fire("PartyLeave")
				elseif which == 9 then
					c.fire("PartyReady", true)
				else
					note("%s starts the party", c.name)
					c.fire("PartyLaunch")
				end
				return
			end
			if what <= 14 then
				for i = 1, size do
					if not people[names[i]] then
						join(names[i])
						return
					end
				end
			elseif what <= 19 then
				local c = some()
				if c then
					note("%s is gone", c.name)
					people[c.name], wants[c.name] = nil, nil
					S.leave(c)
				end
			elseif what <= (if running then 62 else 60) then
				local c = some(function(_, name)
					return not wants[name] or roll(5) == 1
				end)
				if c then
					local mode = if S.attr(GA.RoundState) == "InProgress"
						then S.attr(GA.Mode)
						else modes[roll(#modes)]
					note("%s picks %s", c.name, mode)
					c.fire("RequestMode", mode)
					wants[c.name] = mode
				end
			elseif what <= 66 then
				local c = some(function(_, name)
					return wants[name] ~= nil
				end)
				if c then
					note("%s walks out", c.name)
					c.fire("LeaveMatch")
					wants[c.name] = nil
				end
			elseif what <= 80 then
				local c = some()
				if c then
					local map = S.opt("map", "any")
					note("%s votes for a map", c.name)
					c.fire("CastMapVote", if map == "any" then maps[roll(4)] else map)
					if S.attr(GA.RoundState) ~= "InProgress" then
						c.votedAt = S.now()
					end
				end
			elseif what <= 92 then
				local c = some()
				if c then
					note("%s votes on how hard", c.name)
					c.fire("CastDifficultyVote", ({ "Easy", "Medium", "Hard", "Devil" })[roll(4)])
				end
			elseif running then
				local how = if roll(2) == 1 then "Victory" else "TeamWipe"
				if S.attr(GA.WavePhase) and roll(3) == 1 then
					note("the round is ended as %s in %s", how, tostring(S.attr(GA.WavePhase)))
					round:endRound(how)
				end
			end
		end

		-- ── what must hold ──────────────────────────────────────────────────
		local over, last = false, S.attr(GA.RoundState)
		local startedAt = nil
		S.G.core.S.task.spawn(function()
			while not over do
				S.G.core.S.sleep(0.25)
				local state = S.attr(GA.RoundState)
				if state ~= last then
					note("(%s)", state)
					if state == "Starting" then
						rounds += 1
					elseif state == "InProgress" then
						startedAt = S.now()
					end
					last = state
				end
				local running = state == "InProgress"
				local inMatch, asking, here = 0, 0, 0
				for name, c in people do
					here += 1
					local out = c.attr("FL_LeftMatch") == true
					inMatch += if out then 0 else 1
					asking += if wants[name] and not out and c.loaded then 1 else 0
					local at = c.state()
					hold(
						name .. " black",
						c.map ~= nil and c.map ~= "Ready" and state ~= "Starting",
						45,
						"%s is told %s about the map and nothing more (%s)",
						name,
						tostring(c.map),
						state
					)
					local asked = c.last.DifficultyVoteState and c.last.DifficultyVoteState[1]
					hold(
						name .. " card",
						(running or state == "Starting") and type(asked) == "table" and asked.open == true,
						2,
						"the round is on and %s still has the card HOW HARD IS TONIGHT",
						name
					)
					hold(
						name .. " in",
						running and c.loaded and out and c.body() ~= nil,
						3,
						"%s has walked out and has a body",
						name
					)
					hold(
						name .. " body",
						running
							and not out
							and c.loaded
							and at ~= "Spectating"
							and at ~= "Dead"
							and c.attr("FL_VersusRole") ~= "Infected"
							and c.body() == nil,
						25,
						"%s is %s in the round and has no body",
						name,
						at
					)
					hold(
						name .. " waits",
						running
							and S.attr(GA.Mode) ~= "Versus"
							and S.attr(GA.Mode) ~= "EveryMan"
							and wants[name] ~= nil
							and not out
							and c.loaded
							and at == "Spectating"
							and S.attr(GA.WavePhase) == "Breather",
						14,
						"%s waits to be let in and it is quiet",
						name
					)
				end
				hold(
					"empty",
					running and here > 0 and inMatch == 0,
					12,
					"a round goes on and everybody has walked out"
				)
				hold(
					"alone",
					state ~= "Lobby" and here == 0,
					40,
					"a round (%s) goes on with nobody on the server",
					state
				)
				-- One who wants Classic or Campaign waits for nobody.
				local alone = 0
				for name, mode in wants do
					alone += if (mode == "Classic" or mode == "Campaign")
							and people[name]
							and people[name].attr("FL_LeftMatch") ~= true
						then 1
						else 0
				end
				local against = false
				for _, mode in wants do
					against = against or mode == "Versus" or mode == "EveryMan"
				end
				hold(
					"start",
					state == "Lobby" and alone > 0 and not against,
					75,
					"somebody wants a round for %d s and there is none",
					75
				)
				hold("starting", state == "Starting", 150, "the round is starting and starting")
				if running and startedAt and S.now() - startedAt > 1 then
					startedAt = nil
					local list = {}
					for name, c in people do
						if
							c.root()
							and c.state() ~= "Spectating"
							and c.attr("FL_VersusRole") ~= "Infected"
						then
							for _, other in list do
								local far = vector.magnitude(
									(c.root().Position - other.root().Position) * vector.create(1, 0.3, 1)
								)
								if far < 1.8 then
									bad(
										"inside",
										"%s and %s stand in each other (%.1f)",
										name,
										other.name,
										far
									)
								end
							end
							table.insert(list, c)
						end
					end
				end
			end
		end)

		join(names[1])
		local ends = S.now() + S.opt("minutes", 30) * 60
		while S.now() < ends do
			act()
			for _, c in people do
				if roll(4) == 1 then
					c.fire("SetReady", true)
				end
			end
			S.wait(roll(20) / 5)
		end
		-- And now it is quiet: they all want the same, and get it.
		note("and now they all want the same")
		if S.attr(GA.RoundState) == "InProgress" then
			round:endRound("TeamWipe")
			S.wait(20)
		end
		for name, c in table.clone(people) do
			people[name] = if c.gone then nil else c
		end
		if next(people) == nil then
			join("Ana")
		end
		S.till(function()
			for _, c in people do
				if not c.loaded then
					return false
				end
			end
			return true
		end, 30, "everybody has loaded")
		for name, c in people do
			c.fire("RequestMode", "Classic")
			wants[name] = "Classic"
		end
		--[[ A Campaign that was being set up takes them all along, and by rule its wipe sends them to the menu: there
		     they pick again, as people do. ]]
		local asked = S.G.core.S.now
		S.till(function()
			if S.attr(GA.RoundState) ~= "InProgress" and S.G.core.S.now - asked > 25 then
				asked = S.G.core.S.now
				for _, c in people do
					if c.root() == nil then
						c.fire("RequestMode", "Classic")
					end
				end
			end
			for _, c in people do
				if c.root() == nil or c.state() ~= "Healthy" then
					return false
				end
			end
			return S.attr(GA.RoundState) == "InProgress"
		end, 900, "a round for everybody at the end: " .. table.concat(trail, "; "))
		over = true
		S.log("%d rounds", rounds)
		S.expect(rounds >= 3, "only %d rounds", rounds)
	end,
}
