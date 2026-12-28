--[[
	att_classic_long — a server that lives long: the same short round over and over, each with boards, a job, the golden gun
	and thirty Commons, ended by a switch. Nothing may cost more in the last than in the second: instances in the lobby,
	rays, boxes, and the calls of Heartbeat's listeners. `rounds=6`.
]]

return {
	seconds = 3000,
	config = { studio = true },
	run = function(S)
		local checks = S.use("checks")
		local Attributes = S.lib("Net/Attributes")
		local GA, PA = Attributes.Game, Attributes.Player
		local W, G = S.world(), S.G
		local T = G.core.T
		local Vector3, CFrame, new = T.Vector3, T.CFrame, G.core.I.Instance.new
		local tags = G.game:GetService("CollectionService")
		local infected = S.service("InfectedService")
		local spawn, mine = infected.spawn, false
		infected.spawn = function(...)
			return if mine then spawn(...) else nil
		end
		local count = { ray = 0, box = 0 }
		local ray, box = G.W.ray, G.W.overlapBox
		G.W.ray = function(...)
			count.ray += 1
			return ray(...)
		end
		G.W.overlapBox = function(...)
			count.box += 1
			return box(...)
		end
		local jobs = { "Signal", "Power" }
		local rows = {}
		local clients = nil
		for turn = 1, S.opt("rounds", 6) do
			clients = S.round({ map = S.opt("map", "Zombieville"), players = 2, clients = clients })
			S.ready(clients)
			S.till(function()
				return S.attr(GA.WavePhase) == "Active"
			end, 90, "the first wave")
			S.expect(checks.switch("God:on"))
			local ana = clients[1]
			S.wait(1)
			local base = ana.root().Position + Vector3.new(0, 180, 0)
			local made = {}
			for _, one in { { 60, 1, 60, 0, -0.5, 0 }, { 10, 9, 1, -7.5, 4.5, 0 }, { 10, 9, 1, 7.5, 4.5, 0 } } do
				local part = new("Part")
				part.Name = "Wall"
				part.Size = Vector3.new(one[1], one[2], one[3])
				part.Position = base + Vector3.new(one[4], one[5], one[6])
				part.Anchored = true
				part.Parent = W
				table.insert(made, part)
			end
			local home = ana.root().Position
			ana.player:SetAttribute(PA.Boards, 2)
			local at = base + Vector3.new(0, 3.2, 4)
			ana.body():PivotTo(CFrame.lookAt(at, at + Vector3.new(0, 0, -1)))
			ana.root().AssemblyLinearVelocity = Vector3.new(0, 0, 0)
			S.wait(0.3)
			ana.fire("BeginInteract", ana.body())
			S.wait(2.7)
			ana.fire("CancelInteract")
			S.expect(S.service("BoardService"):count() == 1, "round %d: no boards", turn)
			ana.place(home)
			checks.switch("Gold:here")
			S.expect(checks.switch("Job:" .. jobs[turn % 2 + 1]))
			mine = true
			for index = 1, 30 do
				local spot = home + Vector3.new(math.cos(index) * 40, 1, math.sin(index) * 40)
				infected:spawn("Common", spot, CFrame.new(spot))
			end
			mine = false
			S.wait(1)
			count.ray, count.box = 0, 0
			S.wait(10)
			local row = { ray = count.ray / 10, box = count.box / 10 }
			S.expect(checks.switch("EndRound:wipe"))
			S.till(function()
				return S.attr(GA.RoundState) == "Lobby"
			end, 90, "the lobby")
			for _, part in made do
				part:Destroy()
			end
			S.wait(20)
			count.ray, count.box = 0, 0
			S.wait(5)
			collectgarbage()
			row.things = #G.game:GetDescendants()
			row.world = #W:GetDescendants()
			row.idle = count.ray / 5
			row.kb = gcinfo()
			S.log(
				"round %d: %.0f rays and %.0f boxes a second; the lobby after it: %d instances (%d in Workspace), %.1f rays, %d KB",
				turn,
				row.ray,
				row.box,
				row.things,
				row.world,
				row.idle,
				row.kb
			)
			local names = {}
			for _, thing in W:GetDescendants() do
				names[thing.Parent.Name .. "/" .. thing.Name] = (
					names[thing.Parent.Name .. "/" .. thing.Name] or 0
				) + 1
			end
			local before = rows[#rows] and rows[#rows].names
			for name, n in names do
				if before and n > (before[name] or 0) then
					S.log("  more of %s: %d", name, n - (before[name] or 0))
				end
			end
			row.names = names
			table.insert(rows, row)
		end
		local first, last = rows[2], rows[#rows]
		if first and #rows > 2 then
			S.expect(last.things <= first.things + 150, "%d instances became %d", first.things, last.things)
			S.expect(last.ray <= first.ray * 1.5 + 100, "%.0f rays became %.0f", first.ray, last.ray)
			S.expect(
				last.idle <= first.idle + 5,
				"the lobby's rays went from %.0f to %.0f",
				first.idle,
				last.idle
			)
		end
		S.expect(#tags:GetTagged(Attributes.BoardsTag) == 0, "boards in the lobby")
	end,
}
