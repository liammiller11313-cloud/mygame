--[[
	att_wire_evening — evenings for the tape (server.py … tape=<file> of=<player>, then scenes/replay.luau): whole rounds
	with what people do in them, from the menu and back into it. `case=`

		new      somebody who has never played, alone: PLAY NOW, Classic, the results, the menu, a second round (of=Ana)
		four     four friends in Classic on MEDIUM: boards, jobs, a power cut, falls and revives, to the results (of=Ana)
		late     three play, and Eve comes in wave 6 (of=Eve)
		death    three play; Ana goes down, dies, watches, and is back after the break (of=Ana)

	`waves=` ends a round early, by the end of the team.
]]

return {
	seconds = 3600,
	config = { studio = true },
	run = function(S)
		local bots, checks = S.use("bots"), S.use("checks")
		local case, map = S.opt("case", "new"), S.opt("map", "Zombieville")
		local GA = S.lib("Net/Attributes").Game
		local vector = vector
		local survivors = S.service("SurvivorService")
		local spawn = S.G.core.S.task.spawn

		--[[ Nobody helps them but at the last moment: the round goes on, and people fall and are helped up in it. ]]
		local function hold(clients)
			local on = true
			spawn(function()
				while on do
					S.wait(0.5)
					local up, down = 0, nil
					for _, c in clients do
						if not c.gone then
							if c.state() == "Healthy" then
								up += 1
							elseif c.state() == "Incapacitated" then
								down = c
							end
						end
					end
					if S.attr(GA.RoundState) == "InProgress" and up <= 1 and down then
						survivors:revive(down.player, nil)
						survivors:heal(down.player, 60, false, nil)
					elseif up == 1 then
						for _, c in clients do
							if c.state() == "Healthy" and (c.get("Player", "Health") or 100) < 50 then
								survivors:heal(c.player, 50, false, nil)
							end
						end
					end
				end
			end)
			return function()
				on = false
			end
		end
		local function play(options)
			local stop
			options.map = map
			options.limit = S.opt("limit", 1300)
			local during = options.during
			options.started = function(team)
				stop = (options.help or hold)(team.clients)
				if during then
					spawn(during, team)
				end
			end
			local out = bots.playRound(options)
			stop()
			S.log("%s in wave %d after %.1f min", out.outcome, out.wave, out.minutes)
			for _, row in out.players do
				S.log(
					"%s: %d kills, %d downs, %d deaths, $%s, %s XP",
					row.name,
					row.kills,
					row.downs,
					row.deaths,
					tostring(row.dollars),
					tostring(row.xp)
				)
			end
			bots.stop(out.team)
			return out
		end
		local function wave(index, phase)
			return S.till(function()
				return S.attr(GA.WaveIndex) == index and S.attr(GA.WavePhase) == (phase or "Active")
					or (S.attr(GA.WaveIndex) or 0) > index
			end, 1200, "wave " .. index)
		end
		local function finish(index)
			spawn(function()
				wave(index)
				S.wait(10)
				S.service("RoundService"):endRound("TeamWipe")
			end)
		end

		if case == "new" then
			local ana = S.join("Ana")
			S.till(function()
				return ana.loaded
			end, 20, "Ana has loaded")
			S.wait(12)
			play({ clients = { ana }, mode = "Classic", skill = 0.7, help = checks.help })
			S.log("the first round is over: %s", tostring(S.attr(GA.Difficulty)))
			checks.menu({ ana }, true)
			S.wait(8)
			if S.opt("waves", nil) then
				finish(S.opt("waves", 3))
			end
			ana.hardness = "Easy"
			play({ clients = { ana }, mode = "Classic", skill = 0.3 })
			-- (A round of Classic that is won goes on to the vote for the next one: she leaves.)
			S.wait(2)
			checks.menu({ ana }, true)
			S.wait(10)
		elseif case == "four" then
			local T = S.G.core.T
			play({
				players = 4,
				mode = "Classic",
				difficulty = S.opt("difficulty", "Medium"),
				skill = 0.6,
				during = function(team)
					local ana, ben = team.clients[1], team.clients[2]
					-- Two walls with a gap in them beside the place the team holds, for the boards.
					local at = ana.root().Position + vector.create(0, 0, -9)
					for _, side in { -1, 1 } do
						local wall = S.G.core.I.Instance.new("Part")
						wall.Name = "Wall"
						wall.Size = vector.create(6, 9, 1)
						wall.Position = at + vector.create(side * 5.5, 1.5, 0)
						wall.Anchored = true
						wall.Parent = S.world()
					end
					wave(1, "Breather")
					ana.player:SetAttribute(S.lib("Net/Attributes").Player.Boards, 2)
					for _ = 1, 4 do
						ana.body():PivotTo(
							T.CFrame.lookAt(at + vector.create(0, 0.3, 3), at + vector.create(0, 0.3, 0))
						)
						ana.stand()
						ana.fire("BeginInteract", ana.body())
						S.wait(3.5)
						ana.fire("CancelInteract")
					end
					S.log("Ana has %s boards left", tostring(ana.get("Player", "Boards")))
					wave(4)
					S.wait(15)
					S.log("the power cut: %s", tostring(checks.event("Blackout")))
					-- Ben is a careless one: down in wave 6, helped up or not.
					wave(6)
					S.wait(12)
					survivors:damage(ben.player, 500)
				end,
			})
			S.wait(25)
			checks.menu(S.G.clients, true)
			S.wait(5)
		elseif case == "late" then
			play({
				players = { "Ana", "Ben", "Cat" },
				mode = "Classic",
				difficulty = "Medium",
				skill = 0.7,
				help = checks.help,
				during = function(team)
					wave(6)
					S.wait(8)
					local eve = S.join("Eve")
					S.till(function()
						return eve.loaded
					end, 20, "Eve has loaded")
					S.wait(6)
					eve.fire("RequestMode", "Classic")
					S.till(function()
						return eve.root() ~= nil
					end, 200, "Eve is in")
					S.log("Eve is in, wave %s", tostring(S.attr(GA.WaveIndex)))
					bots.add(team, eve, 0.5)
					finish(S.opt("waves", 10))
				end,
			})
			S.wait(20)
			checks.menu(S.G.clients)
		elseif case == "death" then
			play({
				players = { "Ana", "Ben", "Cat" },
				mode = "Classic",
				difficulty = "Medium",
				skill = 0.7,
				help = function(clients)
					return checks.help({ clients[2], clients[3] })
				end,
				during = function(team)
					local ana = team.clients[1]
					wave(2)
					S.wait(8)
					team.bots[2].on, team.bots[3].on = false, false -- nobody comes
					for _ = 1, 40 do
						if ana.state() == "Dead" then
							break
						end
						survivors:damage(ana.player, 40)
						S.wait(2)
					end
					S.log("Ana: %s", ana.state())
					for index = 2, 3 do
						local bot = team.bots[index]
						bot.on = true
					end
					S.till(function()
						return ana.state() == "Healthy"
					end, 200, "Ana is back")
					S.log("Ana is back in wave %s", tostring(S.attr(GA.WaveIndex)))
					finish(S.opt("waves", 5))
				end,
			})
			S.wait(20)
			checks.menu(S.G.clients)
		end
	end,
}
