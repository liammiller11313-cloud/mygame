--[[
	boards_horde — boards on a real map (Level/BoardService): where they can go there, how long a Common, twelve
	Commons and a Charger take to come through, that the infected do come through and nobody stays behind them, that
	the map has as many parts after it as before, and what sixty of them cost a server with every set up.

	`map=` takes another map than Zombieville. The engine's ways do not know that one can pass through a plank
	(PathfindingModifier.PassThrough), so its search is told here to look through the boards, as Roblox does.
]]

return {
	seconds = 900,
	config = { studio = true },
	run = function(S)
		local checks = S.use("checks")
		local Attributes = S.lib("Net/Attributes")
		local Config = S.lib("Config/ClassicConfig")
		local Openings = S.lib("Util/Openings")
		local boards, infected = S.service("BoardService"), S.service("InfectedService")
		local clients = S.round({ map = S.opt("map", "Zombieville"), players = 4 })
		S.ready(clients)
		S.expect(checks.switch("Calm:on"))
		local W, G = S.world(), S.G
		local Tags = G.game:GetService("CollectionService")
		local T, new = G.core.T, G.core.I.Instance.new
		local Vector3, CFrame = T.Vector3, T.CFrame
		local ana = clients[1]

		-- The search looks through the boards.
		do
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
			local at = ana.root().Position
			G.N.search(at, at + Vector3.new(30, 0, 30))
			G.W.ray, G.W.overlapBox = ray, box
			for params in seen do
				params.FilterDescendantsInstances = { W.FL_Classic.Boards }
			end
		end

		-- ── where ───────────────────────────────────────────────────────────
		local root = S.service("MapService"):getCurrentRoot()
		local function parts(): number
			local n = 0
			for _, each in root:GetDescendants() do
				n += if each:IsA("BasePart") then 1 else 0
			end
			return n
		end
		local before = parts()
		local level = S.service("LevelService")
		local probe = new("Part")
		probe.Size = Vector3.new(2, 2, 1)
		local spots: { any } = {}
		local reasons: { [string]: number } = {}
		local looks, spent = 0, 0
		local function look(at)
			for step = 0, 5 do
				local yaw = CFrame.Angles(0, math.rad(step * 60), 0)
				probe.CFrame = CFrame.new(at) * yaw
				looks += 1
				local began = os.clock()
				local opening, why = Openings.at(probe, nil)
				spent += os.clock() - began
				if opening then
					local new_ = true
					for _, spot in spots do
						if (spot.opening.frame.Position - opening.frame.Position).Magnitude < 6 then
							new_ = false
							break
						end
					end
					if new_ then
						table.insert(spots, { opening = opening, from = probe.CFrame })
					end
				elseif why then
					reasons[why] = (reasons[why] or 0) + 1
				end
			end
		end
		local home = ana.root().Position
		for x = -160, 160, 8 do
			for z = -160, 160, 8 do
				local down = T.RaycastParams.new()
				down.RespectCanCollide = true
				for _, high in { 4, 40 } do
					local hit = W:Raycast(
						Vector3.new(home.X + x, home.Y + high, home.Z + z),
						Vector3.new(0, -60, 0),
						down
					)
					if hit and hit.Normal.Y > 0.9 and math.abs(hit.Position.Y - home.Y) < 14 then
						look(hit.Position + Vector3.new(0, 3.1, 0))
					end
				end
			end
		end
		S.log("%d openings from %d looks, %.2f ms each", #spots, looks, spent / looks * 1000)
		for why, n in reasons do
			S.log("  %s: %d times", why, n)
		end
		for i = 1, math.min(#spots, 12) do
			local o = spots[i].opening
			S.log(
				"  %.1f wide at %s, %.0f from the start",
				o.width,
				tostring(o.frame.Position),
				(o.frame.Position - home).Magnitude
			)
		end
		if #spots == 0 then
			S.expect(S.opt("map", nil) ~= nil, "nowhere to nail anything up")
			return
		end

		-- ── nailed up ───────────────────────────────────────────────────────
		local function sets(): { any }
			return Tags:GetTagged(Attributes.BoardsTag)
		end
		local tried = 0
		for _, spot in spots do
			if #sets() >= Openings.most() - 1 or tried > 14 then
				break
			end
			tried += 1
			local had = #sets()
			ana.player:SetAttribute(Attributes.Player.Boards, 2)
			ana.body():PivotTo(spot.from)
			ana.root().AssemblyLinearVelocity = Vector3.new(0, 0, 0)
			S.wait(0.3)
			ana.fire("BeginInteract", ana.body())
			S.wait(2.6)
			ana.fire("CancelInteract")
			S.wait(1)
			if #sets() > had then
				spot.set = sets()[#sets()]
				S.wait(4)
				if not spot.set:IsDescendantOf(W) then
					S.log("the set at %s was on the only way", tostring(spot.opening.frame.Position))
				end
			else
				S.log("the server says no at %s", tostring(spot.opening.frame.Position))
			end
		end
		S.log("%d sets are up of %d tried", #sets(), tried)
		S.expect(#sets() > 0, "the server took none of %d places", tried)

		-- Only what is put there on purpose comes from here on.
		checks.switch("Calm:off")
		local spawn, mine = infected.spawn, false
		infected.spawn = function(...)
			return if mine then spawn(...) else nil
		end

		-- ── torn down ───────────────────────────────────────────────────────
		local function attack(who, kind: string, count: number, spot): number?
			local set, opening = spot.set, spot.opening
			local side = opening.frame * CFrame.new(0, 3, 6)
			who.body():PivotTo(side)
			S.wait(0.2)
			mine = true
			for index = 1, count do
				local at = opening.frame * CFrame.new((index % 3 - 1) * 1.6, 3, -6 - index // 3 * 2)
				S.expect(infected:spawn(kind, at.Position, at) ~= nil, "no %s could be made", kind)
			end
			mine = false
			local began = S.now()
			while S.now() - began < 90 do
				S.wait(0.2)
				if S.opt("trace", nil) and (S.now() - began) % 3 < 0.2 then
					local m = W.Infected:FindFirstChildWhichIsA("Model")
					S.log(
						"  %s at %s, %s (%s) at %s",
						m and m.Name or "nobody",
						m and tostring(opening.frame:PointToObjectSpace(m:GetPivot().Position)) or "",
						who.name,
						who.state(),
						tostring(opening.frame:PointToObjectSpace(who.root().Position))
					)
				end
				who.player:SetAttribute(Attributes.Player.Health, 100)
				if Openings.standing(set) < Config.Boards.Planks then
					if not spot.first then
						spot.first = S.now() - began
					end
				end
				for _, one in W.Infected:GetChildren() do
					if opening.frame:PointToObjectSpace(one:GetPivot().Position).Z > 1.5 then
						return S.now() - began
					end
				end
			end
			return nil
		end
		--[[ A room with one door for each of them, above the map: on the map itself there is mostly a way round, and
		     the infected take it, which is what they should do. ]]
		local cases = { { "Common", 1 }, { "Common", 12 }, { "Charger", 1 }, { "Tank", 1 } }
		for index, case in cases do
			local base = home + Vector3.new(index * 90 - 200, 170, 0)
			local made = {}
			local function part(size: any, at: any)
				local one = new("Part")
				one.Name = "Wall"
				one.Size = size
				one.Position = base + at
				one.Anchored = true
				one.Parent = W
				table.insert(made, one)
			end
			part(Vector3.new(70, 1, 70), Vector3.new(0, -0.5, 0))
			part(Vector3.new(13, 12, 1), Vector3.new(-9, 6, 0))
			part(Vector3.new(13, 12, 1), Vector3.new(9, 6, 0))
			part(Vector3.new(1, 12, 20), Vector3.new(-15, 6, 10))
			part(Vector3.new(1, 12, 20), Vector3.new(15, 6, 10))
			part(Vector3.new(30, 12, 1), Vector3.new(0, 6, 20))
			local who = clients[index]
			local at = base + Vector3.new(0, 3.2, 4)
			who.player:SetAttribute(Attributes.Player.Boards, 1)
			who.body():PivotTo(CFrame.lookAt(at, at + Vector3.new(0, 0, -1)))
			who.root().AssemblyLinearVelocity = Vector3.new(0, 0, 0)
			S.wait(0.3)
			local had = boards:count()
			who.fire("BeginInteract", who.body())
			S.wait(2.6)
			who.fire("CancelInteract")
			S.wait(5)
			S.expect(boards:count() == had + 1, "the door of room %d has no boards", index)
			local spot
			for _, set in sets() do
				if (set:GetPivot().Position - base).Magnitude < 8 then
					spot = { set = set, opening = { frame = CFrame.new(base) * CFrame.new(0, 0, 0) } }
				end
			end
			if spot then
				local took = attack(who, case[1], case[2], spot)
				S.log(
					"%d x %s: the first plank after %.1f s, one is through after %s s, %d planks are left",
					case[2],
					case[1],
					spot.first or -1,
					if took then string.format("%.1f", took) else "more than 90",
					(Openings.standing(spot.set))
				)
				S.expect(took ~= nil, "%d x %s never came through", case[2], case[1])
			end
			infected:despawnAll()
			if spot then
				for _, plank in spot.set:GetChildren() do
					if plank.Name == "Plank" then
						boards:smash(plank)
						break
					end
				end
				S.wait(4)
				S.expect(not spot.set.Parent, "a set that was smashed is still there")
			end
			for _, one in made do
				one:Destroy()
			end
			who.place(home)
			S.wait(1)
		end
		S.wait(4)
		S.expect(parts() == before, "the map had %d parts and has %d", before, parts())
		S.log("%d sets are left", #sets())

		-- ── a wave with what is up ──────────────────────────────────────────
		infected.spawn = spawn
		-- However many there are up by now.
		for _, c in clients do
			c.fight({ home = home, sway = 0.6, aim = "Head" })
		end
		local errors = S.errors()
		local highest, clock = 0, os.clock()
		for _ = 1, S.opt("for", 45) do
			S.wait(1)
			highest = math.max(highest, S.attr("FL_InfectedAlive") or 0)
		end
		S.log("%.2f s of processor for it, up to %d infected", os.clock() - clock, highest)
		S.expect(S.errors() == errors, "%d errors in the wave", S.errors() - errors)
		S.log("%d sets after the wave", boards:count())
	end,
}
