--[[
	newcomer_friend — somebody in their very first round, alone, and a friend who joins at another second each time: in the
	vote, in the film, at the READY gate, in its last moment, in the prep, in the first wave. Both get a body, nobody is
	sent into the wave with the short clock of somebody alone (GameModeConfig.FirstRound), what is on the clock is what
	happens, and the steps counted for the new one are the right ones (Economy/StairsService). `case=` runs one of them,
	`friend=0` has a friend who is new as well.
]]

return {
	seconds = 12000,
	run = function(S)
		local GA = S.lib("Net/Attributes").Game
		local Modes = S.lib("Config/GameModeConfig")
		local only, first = S.opt("case", nil), true
		local rounds = tonumber(S.opt("friend", 9))
		local count = 0

		local function steps(name: string): string
			local out = {}
			for _, each in S.E.charts do
				if each.call == "Onboarding" and each.name == name then
					table.insert(out, tostring(each[1]))
				end
			end
			return table.concat(out, " ")
		end
		local function left(): number
			return (S.attr(GA.WaveEndsAt) or 0) - S.world():GetServerTimeNow()
		end
		local function film(): boolean
			return (S.attr("FL_IntroAt") or 0) ~= 0
		end
		local function held(): boolean
			return S.attr(GA.ReadyHold) == true
		end
		local function state(): string
			return S.attr(GA.RoundState)
		end
		-- What the friend waits for before they come, and how long after it.
		local MOMENTS = {
			vote = function()
				return state() == "Lobby"
			end,
			film = function()
				return state() == "Starting" and film()
			end,
			gate = function()
				return held() and not film()
			end,
			prep = function()
				return state() == "Starting" and not held()
			end,
			wave = function()
				return state() == "InProgress"
			end,
		}
		local PLAN = {
			-- (Ten seconds, and twenty from the moment they come.)
			{ "vote", 0.5 },
			{ "vote", 5 },
			{ "vote", 8.5 },
			{ "vote", 9.7 },
			{ "film", 0 },
			{ "film", 0.4 },
			{ "film", 3 },
			{ "film", 35 },
			{ "film", 60 },
			{ "film", 63.5 },
			{ "gate", 0.2 },
			{ "gate", 12 },
			{ "gate", 23.5 },
			{ "gate", 24.7 },
			{ "prep", 0.1 },
			{ "prep", 5 },
			{ "prep", 7.7 },
			{ "wave", 0.1 },
			{ "wave", 4 },
		}
		for _, mode in { "Campaign", "Classic" } do
			for _, plan in PLAN do
				local name = string.format("%s, %s and %.1f s", mode, plan[1], plan[2])
				if
					(only and not string.find(name, only, 1, true))
					or (mode == "Classic" and plan[1] == "film")
				then
					continue
				end
				if not first then
					S.restart()
				end
				first = false
				table.clear(S.E.charts)
				-- Somebody else each time: what they did is kept in the store.
				count += 1
				local ana, bea = "Ana" .. count, "Bea" .. count
				S.log("== %s", name)
				local a = S.join(ana, { keepFilm = true })
				S.till(function()
					return a.loaded and S.service("ProfileService"):isReady(a.player)
				end, 60, "Ana is here")
				a.fire("MenuSeen")
				a.fire("RequestMode", mode)
				-- The film is as long as it is for somebody who watches it.
				a.on("RoundStarted", function() end)
				local over, gate = false, nil
				local function watch()
					gate = gate or (held() and not film() and S.now()) or nil
					if film() and not over then
						over = true
						S.G.core.S.task.delay(65, function()
							a.fire("IntroDone")
						end)
					end
				end
				S.till(function()
					watch()
					return MOMENTS[plan[1]]()
				end, 200, plan[1])
				local ends = S.now() + plan[2]
				while S.now() < ends do
					watch()
					S.wait(0.1)
				end
				local b = S.join(bea, { keepFilm = true })
				S.service("ProfileService")
				S.till(function()
					watch()
					return b.loaded and S.service("ProfileService"):isReady(b.player)
				end, 60, "Bea is here")
				S.service("ProfileService"):getLifetime(b.player).rounds = rounds
				b.fire("RequestMode", mode)
				local prep, wave, bodyAt = nil, nil, nil
				local jumps, before = {}, nil
				local seenB = false
				S.till(function()
					watch()
					if b.attr("FL_Intro") == "Round" and not seenB then
						seenB = true
						S.G.core.S.task.delay(65, function()
							b.fire("IntroDone")
						end)
					end
					if b.root() and not bodyAt then
						bodyAt = S.now()
					end
					if held() and not film() then
						local ending = S.now() + left()
						if before and math.abs(ending - before) > 0.5 then
							table.insert(jumps, string.format("%+.1f", ending - before))
						end
						before = ending
					elseif gate and not held() and not prep then
						prep = S.now()
					end
					if state() == "InProgress" and not wave then
						wave = S.now()
					end
					return wave and bodyAt and S.now() > wave + 3
				end, 300, "wave 1 with both of them")
				S.log(
					"Bea's body %s; gate %s, prep %s, jumps %s; steps %s | %s",
					if bodyAt and wave then string.format("%.1f s before the wave", wave - bodyAt) else "-",
					if gate and prep then string.format("%.1f", prep - gate) else "-",
					if prep and wave then string.format("%.1f", wave - prep) else "-",
					table.concat(jumps, " "),
					steps(ana),
					steps(bea)
				)
				S.expect(steps(ana) == "1 2 3 4 5", "%s: Ana's steps are %s", name, steps(ana))
				S.expect(a.root() ~= nil and b.root() ~= nil, "%s: both have a body", name)
				-- There as the gate opens, they have a team's prep; there while it is up, a team's gate.
				if gate and prep and bodyAt and bodyAt < prep - 0.5 then
					S.expect(
						prep - gate > Modes.Classic.ReadyCap - 2,
						"%s: a gate of %.1f s",
						name,
						prep - gate
					)
					S.expect(
						wave - prep > Modes.Classic.PrepDuration - 1,
						"%s: a prep of %.1f s",
						name,
						wave - prep
					)
				end
				S.service("RoundService"):endRound("TeamWipe")
				S.wait(2)
				S.expect(steps(ana) == "1 2 3 4 5 7", "%s: after it Ana's steps are %s", name, steps(ana))
			end
		end
	end,
}
