--[[
	engine — the test of the test engine: what Roblox is known to do, asked of the engine itself. If this fails, what the
	other scenarios say is worth nothing.
]]

return {
	seconds = 300,
	run = function(S)
		local core = S.G.core
		local I, T, Sch, X = core.I, core.T, core.S, S.E
		local new, V3, CF = I.Instance.new, T.Vector3.new, T.CFrame
		local world, services = S.world(), S.G.services
		local Enum = core.A.enums
		S.wait(1)
		local function throws(what: string, f, pattern: string?)
			local ok, message = pcall(f)
			S.expect(not ok, "%s does not throw", what)
			if not ok and pattern then
				S.expect(
					string.find(tostring(message), pattern) ~= nil,
					"%s throws: %s",
					what,
					tostring(message)
				)
			end
		end
		local function near(a: number, b: number, by: number): boolean
			return math.abs(a - b) <= by
		end
		-- Far from the maps' own ground, so that nothing else is in the way.
		local far = V3(4000, 0, 4000)
		local floor = new("Part")
		floor.Name, floor.Anchored, floor.Size = "Test Floor", true, V3(200, 4, 200)
		floor.Position = far - V3(0, 2, 0)
		floor.Parent = world

		-- ── instances ───────────────────────────────────────────────────────
		local part = new("Part")
		throws("reading a member a Part does not have", function()
			return part.Fooo
		end, "is not a valid member of Part")
		throws("writing one", function()
			part.Fooo = 1
		end, "is not a valid member")
		throws("a string for a number", function()
			part.Transparency = "clear"
		end, "Unable to assign property Transparency")
		throws("nil for a boolean", function()
			part.Anchored = nil
		end)
		throws("a read-only property", function()
			part.AssemblyMass = 3
		end, "read only")
		throws("math.clamp with min over max", function()
			return math.clamp(1, 3, 2)
		end)
		throws("an enum item that is not there", function()
			return Enum.KeyCode.PrintScreen
		end, "is not a valid member")
		part.Material = "Wood"
		S.expect(part.Material == Enum.Material.Wood, "an enum by its name")
		local model = new("Model")
		part.Parent = model
		model.PrimaryPart = part
		local weld = new("WeldConstraint")
		local other = new("Part")
		other.Position = V3(0, 5, 0)
		other.Parent = model
		weld.Part0, weld.Part1, weld.Parent = part, other, part
		local copy = model:Clone()
		S.expect(
			copy.PrimaryPart ~= part and copy.PrimaryPart.Parent == copy,
			"a copy points at its own parts"
		)
		local events = 0
		part:GetPropertyChangedSignal("Size"):Connect(function()
			events += 1
		end)
		part.Size = part.Size
		part.Size = V3(3, 3, 3)
		S.wait()
		S.expect(events == 1, "Size changed once and was told %d times", events)
		local destroying = 0
		part.Destroying:Connect(function()
			destroying += 1
		end)
		part:Destroy()
		S.wait()
		S.expect(destroying == 1 and part.Parent == nil, "Destroying was told %d times", destroying)
		throws("giving a destroyed instance a parent", function()
			part.Parent = world
		end, "Parent property of .* is locked")
		throws("an instance as an attribute", function()
			model:SetAttribute("x", model)
		end, "not a supported attribute type")
		S.expect(model:WaitForChild("Never", 0.5) == nil, "WaitForChild comes back with nothing in time")

		-- ── what a remote does ──────────────────────────────────────────────
		local kept, sent = services.ServerStorage, nil
		local hidden = new("Folder", kept)
		local class = setmetatable({ a = 1 }, { __index = { b = 2 } })
		local shared_ = { 1 }
		local _, a, b, c, d, e, f = (function()
			return nil,
				core.V.wire(
					S.G.seen,
					class,
					hidden,
					{ 1, 2, key = 3 },
					{ [5] = "x" },
					{ shared_, shared_ },
					function() end
				)
		end)()
		sent = { a, b, c, d, e, f }
		S.expect(a.a == 1 and a.b == nil and getmetatable(a) == nil, "a metatable went over a remote")
		S.expect(b == nil, "an instance of ServerStorage went to a client")
		S.expect(c[2] == 2 and c.key == nil, "mixed keys were kept")
		S.expect(d["5"] == "x", "a number as a key")
		S.expect(e[1] ~= e[2], "a shared table stayed one")
		S.expect(f == nil and #sent >= 1, "a function went over a remote")

		-- ── space ───────────────────────────────────────────────────────────
		local wall = new("Part")
		wall.Anchored, wall.Size, wall.Position, wall.Parent = true, V3(20, 12, 1), far + V3(0, 6, 20), world
		local hit = world:Raycast(far + V3(0, 3, 0), V3(0, 0, 50))
		S.expect(
			hit and hit.Instance == wall and near(hit.Distance, 19.5, 0.01) and hit.Normal == V3(0, 0, -1),
			"a ray at a wall"
		)
		S.expect(world:Raycast(far + V3(0, 3, 20), V3(0, 0, 5)) == nil, "a ray saw the part it starts in")
		local params = T.RaycastParams.new()
		local list = { wall }
		params.FilterDescendantsInstances = list
		S.expect(world:Raycast(far + V3(0, 3, 0), V3(0, 0, 50), params) == nil, "an excluded wall was hit")
		table.clear(list)
		S.expect(
			world:Raycast(far + V3(0, 3, 0), V3(0, 0, 50), params) == nil,
			"the filter follows a table that is changed later"
		)
		wall.CanQuery = false
		S.expect(
			world:Raycast(far + V3(0, 3, 0), V3(0, 0, 50)) ~= nil,
			"CanQuery counts although the part is solid"
		)
		wall.CanCollide = false
		S.expect(world:Raycast(far + V3(0, 3, 0), V3(0, 0, 50)) == nil, "CanQuery does not count")
		wall.CanCollide, wall.CanQuery = true, true
		wall.CFrame = CF.new(far + V3(0, 6, 20)) * CF.Angles(0, math.rad(45), 0)
		hit = world:Raycast(far + V3(0, 3, 0), V3(0, 0, 50))
		S.expect(
			hit and near(hit.Normal:Dot(V3(0, 0, -1)), math.cos(math.rad(45)), 0.01),
			"the normal of a turned wall"
		)
		local block = world:Blockcast(CF.new(far + V3(0, 3, -20)), V3(4, 4, 4), V3(0, 0, 60))
		S.expect(block and block.Instance == wall and block.Distance < 38, "a block at a turned wall")
		S.expect(#world:GetPartBoundsInBox(CF.new(far + V3(0, 6, 20)), V3(2, 2, 2)) == 1, "a box in the wall")
		S.expect(#world:GetPartBoundsInRadius(far + V3(0, 6, 0), 5) == 0, "a ball in the air")
		wall:Destroy()

		-- ── bodies ──────────────────────────────────────────────────────────
		-- A body of nobody's: what a player's own does, the game has a say in.
		local body = S.G.game:GetService("Players"):CreateHumanoidModelFromUserId(1)
		body.Parent = world
		local humanoid, root = body:FindFirstChildOfClass("Humanoid"), body.HumanoidRootPart
		S.expect(body:FindFirstChild("RightGripAttachment", true) ~= nil, "a character is no R15 body")
		body:PivotTo(CF.new(far + V3(0, 4.5, 0)))
		S.wait(0.5)
		S.expect(
			near(root.Position.Y, 3, 0.05),
			"a character stands %.2f over the floor, not 3",
			root.Position.Y
		)
		S.expect(
			root.AssemblyRootPart == root and body.LeftFoot.AssemblyRootPart == root,
			"its limbs are not one with it"
		)
		S.expect(near(body.Head.Position.Y - root.Position.Y, 1.5, 0.4), "its head is where it should not be")
		humanoid.WalkSpeed = 16
		humanoid:MoveTo(far + V3(32, 0, 0))
		local reached
		humanoid.MoveToFinished:Connect(function(ok)
			reached = ok
		end)
		local from = S.now()
		S.till(function()
			return reached ~= nil
		end, 9, "MoveTo ends")
		S.expect(
			reached == true and near(S.now() - from, 2, 0.3),
			"32 studs at 16 a second took %.2f s",
			S.now() - from
		)
		humanoid.JumpPower = 50
		local top = 0
		humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
		local jumped = S.now()
		S.till(function()
			top = math.max(top, root.Position.Y - 3)
			return S.now() > jumped + 0.2 and humanoid.FloorMaterial ~= Enum.Material.Air
		end, 3, "it comes down again")
		S.expect(near(top, 50 * 50 / (2 * 196.2), 0.7), "a jump with a power of 50 went %.2f high", top)
		-- A leap of T seconds goes g*T*T/8 high.
		local flight = 0.8
		local climb = 196.2 * flight / 2
		humanoid.JumpPower = climb
		humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
		top, jumped = 0, S.now()
		S.till(function()
			top = math.max(top, root.Position.Y - 3)
			return S.now() > jumped + 0.2 and humanoid.FloorMaterial ~= Enum.Material.Air
		end, 3, "the leap ends")
		S.expect(near(S.now() - jumped, flight, 0.15), "a leap of %.1f s took %.2f", flight, S.now() - jumped)
		S.expect(
			near(top, 196.2 * flight * flight / 8, 1.5),
			"it went %.1f high, not %.1f",
			top,
			196.2 * flight * flight / 8
		)
		--[[ A press is heard, also where nobody can jump, and is over once the jump is taken or the key let go. (What is
		     counted is every change: with deferred signals the jump is taken before anybody hears of the press.) ]]
		local heard = 0
		local listens = humanoid:GetPropertyChangedSignal("Jump"):Connect(function()
			heard += 1
		end)
		humanoid.JumpPower = 0
		humanoid.Jump = true
		S.wait(0.1)
		S.expect(heard == 1 and humanoid.Jump == true, "a press with no power: %d changes", heard)
		humanoid.Jump = true
		humanoid.Jump = false
		humanoid.JumpPower = 50
		humanoid.Jump = true
		S.wait(0.1)
		S.expect(
			heard == 4 and humanoid.Jump == false and humanoid.FloorMaterial == Enum.Material.Air,
			"let go, pressed with power and taken: %d changes, it is in the air: %s",
			heard,
			tostring(humanoid.FloorMaterial)
		)
		listens:Disconnect()
		S.till(function()
			return humanoid.FloorMaterial ~= Enum.Material.Air
		end, 3, "it lands")
		-- Damage, a shield, and death.
		local shield = new("ForceField", body)
		humanoid:TakeDamage(30)
		S.expect(humanoid.Health == 100, "a ForceField lets damage through")
		shield:Destroy()
		humanoid:TakeDamage(30)
		S.expect(humanoid.Health == 70, "TakeDamage(30) left %.0f", humanoid.Health)
		local died = 0
		humanoid.Died:Connect(function()
			died += 1
		end)
		humanoid.Health = 0
		humanoid.Health = 0
		S.wait(0.2)
		S.expect(died == 1, "it died %d times", died)

		-- ── loose parts, welds, movers ──────────────────────────────────────
		local crate = new("Part")
		crate.Size, crate.Position, crate.Parent = V3(2, 2, 2), far + V3(-20, 20, 0), world
		local lid = new("Part")
		lid.Size, lid.Position, lid.Parent = V3(2, 0.5, 2), far + V3(-20, 21.25, 0), world
		local hold = new("WeldConstraint")
		hold.Part0, hold.Part1, hold.Parent = crate, lid, crate
		S.wait(2.5)
		S.expect(
			near(crate.Position.Y, 1, 0.1),
			"a crate fell to %.2f and not to the floor",
			crate.Position.Y
		)
		S.expect(near(lid.Position.Y - crate.Position.Y, 1.25, 0.01), "its lid did not come with it")
		crate.CFrame = CF.new(far + V3(-20, 10, 10))
		S.expect(near(lid.Position.Z - far.Z, 10, 0.01), "a weld does not carry its other part")
		-- A model moved from its own pivot in every frame stays what it is, however long that goes on.
		local fan = new("Model", world)
		local hub, wing = new("Part"), new("Part")
		hub.Anchored, wing.Anchored = true, true
		hub.CFrame, wing.CFrame = CF.new(far + V3(0, 60, 0)), CF.new(far + V3(3, 60, 0))
		hub.Parent, wing.Parent = fan, fan
		fan.PrimaryPart = hub
		for _ = 1, 900 do
			fan:PivotTo(fan:GetPivot() * CF.Angles(0.01, 0.02, 0) + V3(0.01, 0, 0))
		end
		S.expect(
			near(hub.CFrame.RightVector.Magnitude, 1, 1e-4)
				and near((wing.Position - hub.Position).Magnitude, 3, 0.01),
			"after 900 steps its axis is %.3g long and its wing %.3g away",
			hub.CFrame.RightVector.Magnitude,
			(wing.Position - hub.Position).Magnitude
		)
		fan:Destroy()
		-- What is not a number is named where it is given, and the clock goes on.
		local log, none = Sch.errors, 0 / 0
		local had = #log
		local woke = false
		Sch.task.delay(none, function()
			woke = true
		end)
		wing.Transparency = none
		hub.CFrame = CF.new(none, 0, 0)
		S.wait(0.2)
		S.expect(#log == had + 3 and woke, "of three such values %d were named", #log - had)
		while #log > had do
			table.remove(log)
		end

		-- ── time ────────────────────────────────────────────────────────────
		local order = {}
		Sch.task.defer(function()
			table.insert(order, "deferred")
		end)
		Sch.task.spawn(function()
			table.insert(order, "spawned")
		end)
		table.insert(order, "after")
		local cancelled = Sch.task.delay(0.1, function()
			table.insert(order, "cancelled")
		end)
		Sch.task.cancel(cancelled)
		S.wait(0.2)
		S.expect(
			table.concat(order, " ") == "spawned after deferred",
			"the order was %s",
			table.concat(order, " ")
		)
		local lamp = new("PointLight", floor)
		lamp.Brightness = 0
		local tween = services.TweenService or S.G.game:GetService("TweenService")
		local play = tween:Create(lamp, T.TweenInfo.new(1, Enum.EasingStyle.Linear), { Brightness = 4 })
		play:Play()
		S.wait(0.5)
		S.expect(near(lamp.Brightness, 2, 0.3), "half way a tween is at %.2f", lamp.Brightness)
		S.wait(0.7)
		S.expect(
			lamp.Brightness == 4 and play.PlaybackState == Enum.PlaybackState.Completed,
			"a tween ends at its goal"
		)

		-- ── the stores ──────────────────────────────────────────────────────
		local wasDown = X.dataDown
		X.dataDown = false
		local store = S.G.game:GetService("DataStoreService"):GetDataStore("EngineTest")
		store:SetAsync("k", { n = 1 })
		local back = store:GetAsync("k")
		back.n = 5
		S.expect(store:GetAsync("k").n == 1, "a store gives out its own table")
		S.expect(store:UpdateAsync("k", function()
			return nil
		end) == nil and store:GetAsync("k").n == 1, "UpdateAsync wrote although it was given nothing")
		throws("a Vector3 in a store", function()
			store:SetAsync("k", { at = V3(1, 2, 3) })
		end, "Cannot store")
		throws("a table with numbers and names for keys", function()
			store:SetAsync("k", { 1, 2, x = 3 })
		end, "Cannot store")
		X.dataDown = true
		throws("a store that is down", function()
			store:GetAsync("k")
		end, "502")
		X.dataDown = wasDown

		-- ── a way round something ───────────────────────────────────────────
		local long = new("Part")
		long.Anchored, long.Size, long.Position, long.Parent = true, V3(60, 12, 2), far + V3(0, 6, -30), world
		local path = S.G.game:GetService("PathfindingService"):CreatePath({ AgentRadius = 2 })
		path:ComputeAsync(far + V3(0, 1, -10), far + V3(0, 1, -50))
		S.expect(path.Status == Enum.PathStatus.Success, "no way round a wall: %s", path.Status.Name)
		local widest = 0
		for _, point in path:GetWaypoints() do
			widest = math.max(widest, math.abs(point.Position.X - far.X))
		end
		S.expect(widest > 29, "the way goes through the wall")
	end,
}
