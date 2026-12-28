--[[
	att_classic_end — everything of a Classic round on at once, and then it is over: a job, boards in doorways and on
	backs, the golden gun on the floor and in a hand, a random event. Whatever way it ends, nothing of it is left, the
	poster is told how many jobs were done, and the next round begins with none of it.
	`how=win|wipe|leave|quit|down` (quit: the line drops, for both in the same moment; down: both are on the floor, in the
	circle), `done=1` the job is done first and its drop is on the way, `job=Signal|Power|Nest`, `event=` one of EventConfig's ids or none, `map=`, `next=1` for a
	second round after it, `mode=` for one in another mode, which shows and does none of it.
]]

return {
	seconds = 1500,
	config = { studio = true },
	run = function(S)
		local checks = S.use("checks")
		local Attributes = S.lib("Net/Attributes")
		local Openings = S.lib("Util/Openings")
		local GA, PA = Attributes.Game, Attributes.Player
		local W = S.world()
		local game = S.G.game
		local tags = game:GetService("CollectionService")
		local lighting = game:GetService("Lighting")
		local T = S.G.core.T
		local Vector3, CFrame = T.Vector3, T.CFrame
		local jobs, boards = S.service("JobService"), S.service("BoardService")
		local how, job = S.opt("how", "win"), S.opt("job", "Signal")
		local event, map = S.opt("event", ""), S.opt("map", "Zombieville")

		-- ── what there is of a round, in words ──────────────────────────────
		local function look(): { [string]: string }
			local out = {}
			for _, child in W:GetChildren() do
				local name = "Workspace." .. child.Name
				out[name] = tostring((tonumber(out[name]) or 0) + 1 + #child:GetDescendants())
			end
			for name, value in W:GetAttributes() do
				out["@" .. name] = tostring(value)
			end
			for _, tag in
				{
					"BoardsTag",
					"BoardStackTag",
					"NoBoardsTag",
					"JobGoalTag",
					"JobStationTag",
					"GunBenchTag",
					"PickupTag",
				}
			do
				out["#" .. tag] = tostring(#tags:GetTagged(Attributes[tag]))
			end
			out["#wood"] = tostring(#tags:GetTagged(S.lib("Config/BarricadeConfig").Tag))
			for _, name in
				{ "ClockTime", "Brightness", "FogEnd", "ExposureCompensation", "Ambient", "OutdoorAmbient" }
			do
				out["Lighting." .. name] = tostring(lighting[name])
			end
			return out
		end
		local function differs(a, b, skip: { [string]: boolean }): number
			local n = 0
			for name, value in a do
				if b[name] ~= value and not skip[name] then
					n += 1
					S.log("  %s was %s and is %s", name, value, tostring(b[name]))
				end
			end
			for name, value in b do
				if a[name] == nil and not skip[name] then
					n += 1
					S.log("  %s is new: %s", name, value)
				end
			end
			return n
		end

		local clients = S.round({ map = map, players = 2, difficulty = S.opt("difficulty", nil) })
		local ana, ben = clients[1], clients[2]
		S.ready(clients)
		S.till(function()
			return S.attr(GA.WavePhase) == "Active"
		end, 90, "the first wave")
		S.expect(checks.switch("Calm:on"))
		S.expect(checks.switch("God:on"))
		S.wait(2)

		-- ── all of it ───────────────────────────────────────────────────────
		local root = S.service("MapService"):getCurrentRoot()
		local home = ana.root().Position
		local spots = {}
		local new = S.G.core.I.Instance.new
		local probe = new("Part")
		probe.Size = Vector3.new(2, 2, 1)
		for x = -120, 120, 8 do
			for z = -120, 120, 8 do
				if #spots >= 3 then
					break
				end
				local down = T.RaycastParams.new()
				down.RespectCanCollide = true
				local hit =
					W:Raycast(Vector3.new(home.X + x, home.Y + 4, home.Z + z), Vector3.new(0, -20, 0), down)
				if hit and hit.Normal.Y > 0.9 then
					for turn = 0, 3 do
						probe.CFrame = CFrame.new(hit.Position + Vector3.new(0, 3.1, 0))
							* CFrame.Angles(0, math.rad(turn * 90), 0)
						local opening = Openings.at(probe, nil)
						local free = opening ~= nil
						for _, spot in spots do
							if (spot.at.Position - hit.Position).Magnitude < 16 then
								free = false
							end
						end
						if free then
							table.insert(spots, { at = probe.CFrame, opening = opening })
							break
						end
					end
				end
			end
		end
		for _, spot in spots do
			ana.player:SetAttribute(PA.Boards, 2)
			ana.body():PivotTo(spot.at)
			ana.root().AssemblyLinearVelocity = Vector3.new(0, 0, 0)
			S.wait(0.3)
			ana.fire("BeginInteract", ana.body())
			S.wait(2.6)
			ana.fire("CancelInteract")
			S.wait(0.8)
		end
		S.log("%d of %d sets are up", boards:count(), #spots)
		ben.player:SetAttribute(PA.Boards, 3)

		local ok, said = checks.switch("Gold:here")
		S.expect(ok, "Gold:here: %s", tostring(said))
		S.wait(0.5)
		local gun
		for _, pickup in tags:GetTagged(Attributes.PickupTag) do
			if pickup:GetAttribute(Attributes.Pickup.Gold) then
				gun = pickup
			end
		end
		if S.opt("take", 1) == 1 and gun then
			-- Both at once; one has it.
			ana.place(gun:GetPivot().Position + Vector3.new(0, 0, 2))
			ben.place(gun:GetPivot().Position + Vector3.new(0, 0, -2))
			S.wait(0.3)
			ana.fire("BeginInteract", gun)
			ben.fire("BeginInteract", gun)
			S.wait(0.5)
			S.expect(gun.Parent == nil, "the golden gun still lies there")
			S.expect(checks.switch("Gold") ~= nil)
		end

		ok, said = checks.switch("Job:" .. job)
		S.expect(ok, "Job:%s: %s", job, tostring(said))
		S.wait(2)
		if event ~= "" then
			ok, said = checks.event(event)
			S.log("%s: %s", event, tostring(said))
			S.wait(3)
		end
		if job == "Signal" then
			local goal = tags:GetTagged(Attributes.JobGoalTag)[1]
			if goal then
				ana.place(goal.Position)
				S.wait(5)
				if S.opt("done", 0) == 1 then
					S.till(function()
						return not jobs:isOn()
					end, 40, "the signal is through")
					S.wait(S.opt("after", 1))
				end
				S.expect(
					(S.attr(GA.JobCount) or 0) > 2,
					"the count goes up (%s)",
					tostring(S.attr(GA.JobCount))
				)
			end
		elseif job == "Power" then
			local gen = tags:GetTagged(Attributes.JobStationTag)[1]
			if gen then
				ana.place(gen.PrimaryPart.CFrame:PointToWorldSpace(Vector3.new(0, 1, 4)))
				ben.place(gen.PrimaryPart.CFrame:PointToWorldSpace(Vector3.new(2, 1, 4)))
				S.wait(1)
				ana.fire("BeginInteract", gen)
				ben.fire("BeginInteract", gen)
				S.wait(2)
			end
		end
		local asked = jobs:tally().asked
		S.expect(asked == 1, "%d jobs were asked for", asked)

		-- A mapper's own mark, on a wall that belongs to the map.
		local wall = new("Part")
		wall.Name = "Mapper's Wall"
		wall.Anchored = true
		wall.Position = home + Vector3.new(0, 90, 0)
		wall.Parent = root
		wall:AddTag(Attributes.NoBoardsTag)

		-- ── and it is over ──────────────────────────────────────────────────
		if how == "leave" then
			for _, c in clients do
				c.fire("LeaveMatch")
			end
		elseif how == "quit" then
			for _, c in clients do
				S.leave(c)
			end
		elseif how == "down" then
			S.expect(checks.switch("God:off"))
			ben.place(ana.root().Position + Vector3.new(2, 0, 0))
			local count = S.attr(GA.JobCount)
			for _, c in clients do
				S.service("SurvivorService"):damage(c.player, 500, { damageType = "Test" })
			end
			S.wait(3)
			S.expect(
				(S.attr(GA.JobCount) or 0) <= (count or 0) + 1,
				"the count goes up over a team that is down"
			)
		else
			S.expect(checks.switch(if how == "win" then "EndRound:win" else "EndRound:wipe"))
		end
		S.till(function()
			return S.attr(GA.RoundState) ~= "InProgress"
		end, 40, "the round is over")
		S.wait(0.5)
		if how ~= "leave" and how ~= "quit" then
			local poster = ana.last.RoundEnded and ana.last.RoundEnded[1]
			S.expect(
				poster and poster.jobs and poster.jobs.asked == 1,
				"the poster hears of %s jobs",
				tostring(poster and poster.jobs and poster.jobs.asked)
			)
		end
		S.expect(boards:count() == 0 and #tags:GetTagged(Attributes.BoardsTag) == 0, "boards are left")
		S.expect(
			root.Parent == nil or wall.Parent == root,
			"the end of a round took a piece of the map with it"
		)
		S.expect(#tags:GetTagged(Attributes.JobGoalTag) == 0, "a sign is left")
		S.expect(#tags:GetTagged(Attributes.JobStationTag) == 0, "the generator is left")
		local drop = nil
		for _, thing in W:GetDescendants() do
			if thing:IsA("BasePart") and thing.Name == "Drop" then
				drop = thing
			end
		end
		S.expect(drop == nil, "the supply drop outlives its round")
		S.expect(W:FindFirstChild("FL_Jobs") == nil, "the jobs' folder is left")
		S.expect((S.attr(GA.JobId) or "") == "", "the counter still reads %s", tostring(S.attr(GA.JobId)))
		S.expect((S.attr(GA.Stage) or 0) == 0, "it is still part %s", tostring(S.attr(GA.Stage)))
		for _, c in if how == "quit" then {} else clients do
			S.expect((c.get("Player", "Boards") or 0) == 0, "%s still carries boards", c.name)
			S.expect((c.get("Player", "ReviveProgress") or 0) == 0, "%s still holds something", c.name)
		end
		wall:Destroy()
		S.wait(20)
		if how == "win" then
			for _, c in clients do
				c.fire("LeaveMatch")
			end
		end
		S.till(function()
			return S.attr(GA.RoundState) == "Lobby"
		end, 90, "the lobby")
		S.wait(8)
		local after = look()
		for name, value in after do
			if string.find(name, "FL_Job") or string.find(name, "Lighting") or string.find(name, "#") then
				S.log("  %s = %s", name, value)
			end
		end
		for _, tag in { "BoardStackTag", "JobGoalTag", "JobStationTag", "BoardsTag" } do
			S.expect(after["#" .. tag] == "0", "%s of %s in the lobby", after["#" .. tag], tag)
		end
		if S.opt("next", 0) ~= 1 then
			return
		end

		-- ── the next one ────────────────────────────────────────────────────
		checks.switch("Calm:off")
		local mode = S.opt("mode", "Classic")
		if mode == "Versus" and how ~= "quit" then
			clients = { ana, ben, S.join("Cat"), S.join("Dan") }
		end
		clients = S.round({
			-- After a win the vote is on already, and its map is the next one.
			map = if how == "win" then nil else map,
			mode = mode,
			clients = if how == "quit" then nil else clients,
			players = 2,
		})
		S.wait(1)
		S.expect((S.attr(GA.JobId) or "") == "", "a job at the start of the next round")
		S.expect(boards:count() == 0, "boards at the start of the next round")
		S.ready(clients)
		if mode ~= "Classic" then
			S.wait(40)
			S.expect(S.attr(GA.Mode) == mode, "the round is %s and not %s", tostring(S.attr(GA.Mode)), mode)
			local now = look()
			for _, tag in { "BoardStackTag", "JobGoalTag", "JobStationTag", "BoardsTag", "NoBoardsTag" } do
				S.expect(now["#" .. tag] == "0", "%s of %s in %s", now["#" .. tag], tag, mode)
			end
			S.expect(W:FindFirstChild("FL_Jobs") == nil, "%s has a folder for jobs", mode)
			S.expect((S.attr(GA.Stage) or 0) == 0, "%s is in part %s", mode, tostring(S.attr(GA.Stage)))
			S.expect((S.attr(GA.JobId) or "") == "", "%s has a job", mode)
			for _, c in clients do
				c.player:SetAttribute(PA.Boards, 2)
				c.fire("BeginInteract", c.body())
			end
			S.wait(3)
			S.expect(boards:count() == 0, "boards in %s", mode)
			return
		end
		S.till(function()
			return S.attr(GA.WavePhase) == "Active"
		end, 90, "the next round's first wave")
		S.wait(8)
		S.expect(jobs:tally().asked == 0, "the next round counts the last one's jobs")
		differs(after, look(), {})
	end,
}
