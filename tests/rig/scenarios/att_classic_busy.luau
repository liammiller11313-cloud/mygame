--[[
	att_classic_busy — a whole Classic round by a team that does everything there is: two in THE SIGNAL's circle, two at the
	generator's cord, the nests shot, and every few seconds somebody nails a doorway of the map shut, in the middle of the
	horde. `players=4 difficulty=Hard map= help=0`: without the helping hand the round may end sooner, and then
	it has to end by itself.
]]

return {
	seconds = 1500,
	config = { studio = true },
	run = function(S)
		local bots, checks = S.use("bots"), S.use("checks")
		local Attributes = S.lib("Net/Attributes")
		local Openings = S.lib("Util/Openings")
		local GA, PA = Attributes.Game, Attributes.Player
		local G, W = S.G, S.world()
		local T = G.core.T
		local Vector3, CFrame, new = T.Vector3, T.CFrame, G.core.I.Instance.new
		local jobs, boards = S.service("JobService"), S.service("BoardService")
		local infected = S.service("InfectedService")
		local tags = G.game:GetService("CollectionService")
		local helps = S.opt("help", 1) == 1
		local places = {}
		local tallied = { Signal = 0, Power = 0, Nest = 0 }
		local nailed, most, on, best = 0, 0, "", 0
		local nailer = nil :: any
		local nextNail, stop, watch = 0, nil :: any, nil :: any

		local function scan(home: any)
			local seen: { [any]: boolean } = {}
			local ray, box = G.W.ray, G.W.overlapBox
			G.W.ray = function(a, b, params, d)
				seen[params] = true
				return ray(a, b, params, d)
			end
			G.W.overlapBox = function(a, b, params, d)
				seen[params] = true
				return box(a, b, params, d)
			end
			G.N.search(home, home + Vector3.new(30, 0, 30))
			G.W.ray, G.W.overlapBox = ray, box
			for params in seen do
				params.FilterDescendantsInstances = { W.FL_Classic.Boards }
			end
			local probe = new("Part")
			probe.Size = Vector3.new(2, 2, 1)
			for x = -200, 200, 8 do
				for z = -200, 200, 8 do
					for turn = 0, 1 do
						probe.CFrame = CFrame.new(home.X + x, home.Y, home.Z + z)
							* CFrame.Angles(0, math.rad(turn * 90), 0)
						if Openings.at(probe, nil) then
							table.insert(places, probe.CFrame)
						end
					end
				end
			end
			S.log("%d places to nail from", #places)
		end

		local function look(clients)
			most = math.max(most, boards:count())
			local id = S.attr(GA.JobId) or ""
			if jobs:isOn() then
				if on == "" then
					on, best = id, 0
				end
				best = math.max(best, S.attr(GA.JobCount) or 0)
				if id == "Signal" then
					local goal = tags:GetTagged(Attributes.JobGoalTag)[1]
					for index = 1, math.min(#clients, 2) do
						local c = clients[index]
						if goal and not c.gone and c.root() then
							c.place(goal.Position + Vector3.new(index * 2 - 3, 0, 0))
						end
					end
				elseif id == "Power" then
					local gen = tags:GetTagged(Attributes.JobStationTag)[1]
					for index, x in { 0, 3 } do
						local c = clients[index]
						if gen and c and not c.gone and c.root() then
							local at = gen.PrimaryPart.CFrame:PointToWorldSpace(Vector3.new(x, 1, 4))
							if (c.root().Position - at).Magnitude > 2 then
								c.place(at)
							end
							c.fire("BeginInteract", gen)
						end
					end
				elseif id == "Nest" then
					for _, body in infected:getAlive() do
						if infected:isDormant(body) then
							infected:damage(
								body,
								9999,
								S.lib("Types").newDamageContext({
									attacker = clients[1].player,
									damageType = "Bullet",
									weaponId = "M9",
								})
							)
							break
						end
					end
				end
			elseif on ~= "" then
				S.log("%s ended at %d", on, best)
				tallied[on] = math.max(tallied[on] or 0, best)
				on = ""
			end
			-- The last of the team is the one with the hammer.
			local c = clients[#clients]
			if nailer then
				if S.now() > nailer.till then
					c.fire("CancelInteract")
					nailed += if boards:count() > nailer.had then 1 else 0
					nailer = nil
				elseif c.root() then
					c.body():PivotTo(nailer.at)
					c.fire("BeginInteract", c.body())
				end
			elseif
				S.now() > nextNail
				and #places > 0
				and c.root()
				and c.state() == "Healthy"
				and S.attr(GA.RoundState) == "InProgress" -- the last look comes when the round is over and the boards are put away
			then
				nextNail = S.now() + 12
				nailer = { at = places[math.random(#places)], till = S.now() + 3.5, had = boards:count() }
				c.player:SetAttribute(PA.Boards, 2)
			end
		end

		local out = bots.playRound({
			map = S.opt("map", "Zombieville"),
			players = S.opt("players", 4),
			difficulty = S.opt("difficulty", nil),
			skill = S.opt("skill", 0.6),
			limit = 1300,
			started = function(team)
				scan(team.clients[1].root().Position)
				watch = checks.watch(team.clients)
				stop = if helps then checks.help(team.clients) else function() end
			end,
			every = look,
		})
		stop()
		watch.stop()
		S.log(
			"%s in wave %d after %.1f min, up to %d infected; %d sets nailed, up to %d at once; signal %d, power %d, nest %d",
			out.outcome,
			out.wave,
			out.minutes,
			out.most,
			nailed,
			most,
			tallied.Signal,
			tallied.Power,
			tallied.Nest
		)
		if helps then
			S.expect(out.won and watch.waves == 15, "the round ended as %s in wave %d", out.outcome, out.wave)
			S.expect(out.minutes > 14.5 and out.minutes < 16, "the round took %.1f minutes", out.minutes)
		end
		S.expect(most <= Openings.most(), "%d sets at once", most)
		S.wait(20)
		S.expect(boards:count() == 0 and #tags:GetTagged(Attributes.BoardsTag) == 0, "boards after the round")
		S.expect(W:FindFirstChild("FL_Jobs") == nil, "a job after the round")
		for _, player in out.clients do
			S.expect((player.get("Player", "Boards") or 0) == 0, "%s still carries boards", player.name)
		end
		bots.stop(out.team)
	end,
}
