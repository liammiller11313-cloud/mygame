--[[
	att_classic_kinds — a room above the map with one door, boards across it, somebody in there, and one infected of
	every kind outside: each must come through or do its harm in there, or the boards would be a wall. `kinds=Hunter,Boomer`,
	`seconds=`, `trace=1`.

	In the rig a way does not know that one can pass through a plank, so the paths are searched as if they were not there
	(as in boards_horde).
]]

return {
	seconds = 3000,
	config = { studio = true },
	run = function(S)
		local checks = S.use("checks")
		local Attributes = S.lib("Net/Attributes")
		local Openings = S.lib("Util/Openings")
		local Enums = S.lib("Enums")
		local boards, infected = S.service("BoardService"), S.service("InfectedService")
		local PA = Attributes.Player
		local W, G = S.world(), S.G
		local T = G.core.T
		local Vector3, CFrame, new = T.Vector3, T.CFrame, G.core.I.Instance.new
		local clients = S.round({ map = S.opt("map", "Zombieville"), players = 2 })
		local ana, ben = clients[1], clients[2]
		S.ready(clients)
		S.till(function()
			return S.attr(Attributes.Game.WavePhase) == "Active"
		end, 90, "the first wave")
		S.expect(checks.switch("Calm:on"))
		S.wait(1)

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
		local start = ana.root().Position
		G.N.search(start, start + Vector3.new(30, 0, 30))
		G.W.ray, G.W.overlapBox = ray, box
		for params in seen do
			params.FilterDescendantsInstances = { W.FL_Classic.Boards }
		end

		checks.switch("Calm:off")
		local spawn, mine = infected.spawn, false
		infected.spawn = function(...)
			return if mine then spawn(...) else nil
		end
		local base = start + Vector3.new(0, 170, 0)
		local function part(size: any, at: any)
			local one = new("Part")
			one.Name = "Wall"
			one.Size = size
			one.Position = base + at
			one.Anchored = true
			one.Parent = W
		end
		local wide = S.opt("wide", 6)
		part(Vector3.new(90, 1, 90), Vector3.new(0, -0.5, 0))
		part(Vector3.new(15 - wide / 2, 12, 1), Vector3.new(-(15 + wide / 2) / 2, 6, 0))
		part(Vector3.new(15 - wide / 2, 12, 1), Vector3.new((15 + wide / 2) / 2, 6, 0))
		part(Vector3.new(1, 12, 20), Vector3.new(-15, 6, 10))
		part(Vector3.new(1, 12, 20), Vector3.new(15, 6, 10))
		part(Vector3.new(30, 12, 1), Vector3.new(0, 6, 20))
		part(Vector3.new(30, 1, 20), Vector3.new(0, 12.5, 10))
		-- The lintel: over the boards there is a gap as in any door, and none to jump through.
		part(Vector3.new(wide, 12 - S.opt("high", 7), 1), Vector3.new(0, (12 + S.opt("high", 7)) / 2, 0))
		for _, side in { -1, 1 } do
			part(Vector3.new(1, 12, 90), Vector3.new(side * 45, 6, 0))
			part(Vector3.new(90, 12, 1), Vector3.new(0, 6, side * 45))
		end
		ben.place(base + Vector3.new(-8, 3, 14))

		local kinds = {}
		local only = S.opt("kinds", nil)
		for _, kind in Enums.Infected do
			if not only or string.find("," .. tostring(only) .. ",", "," .. kind .. ",", 1, true) then
				table.insert(kinds, kind)
			end
		end
		table.sort(kinds)
		local seconds = S.opt("seconds", 100)
		for _, kind in kinds do
			ana.player:SetAttribute(PA.Boards, 1)
			local at = base + Vector3.new(0, 3.2, 4)
			ana.body():PivotTo(CFrame.lookAt(at, at + Vector3.new(0, 0, -1)))
			ana.root().AssemblyLinearVelocity = Vector3.new(0, 0, 0)
			S.wait(0.4)
			ana.fire("BeginInteract", ana.body())
			S.wait(2.7)
			ana.fire("CancelInteract")
			S.wait(4)
			S.expect(boards:count() == 1, "%s: the door has %d sets of boards", kind, boards:count())
			local set = G.game:GetService("CollectionService"):GetTagged(Attributes.BoardsTag)[1]
			ana.place(base + Vector3.new(S.opt("x", 0), 3, 9))
			S.wait(0.3)
			for _, c in clients do
				c.player:SetAttribute(PA.Health, 100)
			end
			mine = true
			local frame = CFrame.new(base + Vector3.new(1, 3.5, -14))
			local ok, body = pcall(infected.spawn, infected, kind, frame.Position, frame)
			mine = false
			local brain = body and infected:getBrain(body)
			if brain and brain.setTarget then
				brain:setTarget(ana.body())
			end
			S.expect(ok and body ~= nil, "no %s could be made: %s", kind, tostring(body))
			local began, first, what = S.now(), nil, nil
			while ok and body and S.now() - began < seconds and not what do
				S.wait(0.2)
				if set and Openings.standing(set) < 4 and not first then
					first = S.now() - began
				end
				for _, c in clients do
					if (c.get("Player", "Health") or 100) < 100 or c.state() ~= "Healthy" then
						what = "it has hurt " .. c.name
					end
				end
				local root = body.Parent and body.PrimaryPart
				if not root then
					what = what or "it is dead"
				elseif
					root.Position.Z - base.Z > 1.5
					and root.Position.Z - base.Z < 19
					and math.abs(root.Position.X - base.X) < 14
				then
					what = what or "it is through"
				end
				if S.opt("trace", nil) and (S.now() - began) % S.opt("trace", 5) < 0.2 and root then
					S.log("   %s at %s", kind, tostring(root.Position - base))
				end
			end
			S.log(
				"%-16s %-20s after %5.1f s; first plank after %s, %s planks left",
				kind,
				what or "NOTHING",
				S.now() - began,
				if first then string.format("%.1f", first) else "-",
				set and set.Parent and tostring((Openings.standing(set))) or "0"
			)
			-- A Spitter's place is outside, and two of them are too big for any door.
			local stays = kind == "Spitter" or kind == "Metallic" or kind == "BacteriaMonster"
			S.expect(what ~= nil or stays, "a %s is kept out for good by one set of boards", kind)
			infected:despawnAll()
			for _, c in clients do
				if c.state() == "Dead" then
					S.service("SurvivorService"):spawnSurvivor(c.player)
				elseif c.state() ~= "Healthy" then
					S.service("SurvivorService"):revive(c.player, nil)
				end
				S.wait(0.2)
				S.service("SurvivorService"):heal(c.player, 100, false, nil)
			end
			ben.place(base + Vector3.new(-8, 3, 14))
			if set and set.Parent then
				for _, plank in set:GetChildren() do
					if plank.Name == "Plank" then
						boards:smash(plank)
						break
					end
				end
			end
			S.wait(6)
		end
	end,
}
