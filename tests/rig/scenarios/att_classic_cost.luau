--[[
	att_classic_cost — what a second costs the server with sixty Commons alive and four survivors on the map: rays, casts,
	boxes and paths, and how many instances there are. `boards=1` puts a set into as many doorways as the team may have,
	`job=Power` or `Signal` has one on. Runs on an older tree as well (without both), to compare. `again=3` measures so
	many times, with the horde made anew each time: it must not grow.
]]

return {
	seconds = 1200,
	config = { studio = true },
	run = function(S)
		local checks = S.use("checks")
		local Attributes = S.lib("Net/Attributes")
		local W, G = S.world(), S.G
		local T = G.core.T
		local Vector3, CFrame, new = T.Vector3, T.CFrame, G.core.I.Instance.new
		local infected = S.service("InfectedService")
		local clients = S.round({ map = S.opt("map", "Zombieville"), players = 4 })
		S.ready(clients)
		S.till(function()
			return S.attr(Attributes.Game.WavePhase) == "Active"
		end, 90, "the first wave")
		S.expect(checks.switch("Calm:on"))
		S.expect(checks.switch("God:on"))
		S.wait(1)
		local ana = clients[1]
		local home = ana.root().Position

		if S.opt("boards", 0) == 1 then
			local Openings = S.lib("Util/Openings")
			local boards = S.service("BoardService")
			local ray, box = G.W.ray, G.W.overlapBox
			local seen: { [any]: boolean } = {}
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
			for x = -120, 120, 8 do
				for z = -120, 120, 8 do
					for turn = 0, 1 do
						if boards:count() >= Openings.most() then
							break
						end
						probe.CFrame = CFrame.new(home.X + x, home.Y, home.Z + z)
							* CFrame.Angles(0, math.rad(turn * 90), 0)
						if Openings.at(probe, nil) then
							ana.player:SetAttribute(Attributes.Player.Boards, 2)
							ana.body():PivotTo(probe.CFrame)
							ana.root().AssemblyLinearVelocity = Vector3.new(0, 0, 0)
							S.wait(0.3)
							ana.fire("BeginInteract", ana.body())
							S.wait(2.6)
							ana.fire("CancelInteract")
							S.wait(0.8)
						end
					end
				end
			end
			S.log("%d sets are up", boards:count())
			ana.place(home)
		end
		local job = S.opt("job", nil)
		if job then
			S.expect(checks.switch("Job:" .. job))
			S.wait(2)
		end

		local count = { ray = 0, box = 0, path = 0 }
		local ray, box = G.W.ray, G.W.overlapBox
		G.W.ray = function(...)
			count.ray += 1
			return ray(...)
		end
		G.W.overlapBox = function(...)
			count.box += 1
			return box(...)
		end
		local methods = G.core.A and G.core.A.methods or G.A and G.A.methods
		local compute = methods and methods.Path.ComputeAsync
		if compute then
			methods.Path.ComputeAsync = function(...)
				count.path += 1
				return compute(...)
			end
		end
		checks.switch("Calm:off")
		local spawn, mine = infected.spawn, false
		infected.spawn = function(...)
			return if mine then spawn(...) else nil
		end
		for _ = 1, S.opt("again", 1) do
			mine = true
			for index = 1, 60 do
				local far = 40 + index % 5 * 8
				local at = home
					+ Vector3.new(
						math.cos(index / 60 * 2 * math.pi) * far,
						1,
						math.sin(index / 60 * 2 * math.pi) * far
					)
				local body = infected:spawn("Common", at, CFrame.new(at))
				local brain = body and infected:getBrain(body)
				if brain then
					brain:setTarget(clients[index % 4 + 1].body())
				end
			end
			mine = false
			local up = infected:getCount()
			S.wait(2)
			count.ray, count.box, count.path = 0, 0, 0
			S.wait(20)
			S.log(
				"%d, then %d infected: %.0f rays, %.0f boxes, %.1f paths a second, %d instances in Workspace",
				up,
				infected:getCount(),
				count.ray / 20,
				count.box / 20,
				count.path / 20,
				#W:GetDescendants()
			)
			infected:despawnAll()
			S.wait(5)
			S.log("  and %d instances without them", #W:GetDescendants())
		end
	end,
}
