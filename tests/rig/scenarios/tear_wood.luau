--[[
	tear_wood — boards in a doorway and the horde outside (Infected/Tearing): one Common whose victim is round the
	corner finds the boards on its way, tears them off plank by plank and comes in; it takes an open door that is not
	far; a crowd gives out its places, five at a set and three at a plank, and nobody stands in anybody; a shove, a death
	and a new victim give a place back; what hangs on a plank goes with it and comes back; a Tank goes through in one
	blow; and with the switch off, or in another mode, it is the claw of before.

	The boards are made here (four planks in a folder with Attributes.BoardsTag, in a Barricades folder of the map), so
	that this needs nothing of Level/BoardService. The engine's paths know no PathfindingModifier.PassThrough: what the
	game asks of it is done here, for the rays of its path search only.
]]

return {
	seconds = 2400,
	config = { studio = true, maps = "bare" },
	run = function(S)
		local checks = S.use("checks")
		local core = S.G.core
		local T, new = core.T, core.I.Instance.new
		local at, V3, CF = vector.create, T.Vector3, T.CFrame
		local Attributes, Classic = S.lib("Net/Attributes"), S.lib("Config/ClassicConfig")
		local tags = S.G.game:GetService("CollectionService")
		local clients = S.round({ map = "Clinton", players = 1, difficulty = "Easy" })
		S.ready(clients)
		local ana = clients[1]
		local infected, barricades = S.service("InfectedService"), S.service("BarricadeService")
		S.expect(checks.switch("God:on"))
		-- Nobody comes but who is put down here. (The switch Calm keeps these out as well.)
		local spawn = infected.spawn
		infected.spawn = function()
			return nil
		end
		infected:despawnAll()

		-- ── the place: a room of 30 by 30 with a door of 5 in its south wall, and one of 5 in the west ──────
		local root = S.service("MapService"):getCurrentRoot()
		local wood = new("Folder")
		wood.Name = "Barricades"
		wood.Parent = root
		local function wall(size, position)
			local p = new("Part")
			p.Name, p.Size, p.Position, p.Anchored = "TestWall", size, position, true
			p.Material = "Concrete"
			p.Parent = root
			return p
		end
		local X, Z = -90, -90 -- its middle
		local function side(z0, z1)
			return (z0 + z1) / 2, math.abs(z1 - z0)
		end
		wall(V3.new(30, 12, 1), V3.new(X, 6, Z + 15)) -- north
		wall(V3.new(1, 12, 30), V3.new(X + 15, 6, Z)) -- east
		wall(V3.new(12.5, 12, 1), V3.new(X - 8.75, 6, Z - 15)) -- south, on both sides of the door
		wall(V3.new(12.5, 12, 1), V3.new(X + 8.75, 6, Z - 15))
		wall(V3.new(5, 5, 1), V3.new(X, 9.5, Z - 15))
		local mid, long = side(Z - 15, Z + 7.5)
		wall(V3.new(1, 12, long), V3.new(X - 15, 6, mid)) -- west, with its door at the north end
		wall(V3.new(1, 12, 2.5), V3.new(X - 15, 6, Z + 13.75))
		local shut = wall(V3.new(1, 12, 5), V3.new(X - 15, 6, Z + 10))

		local planks = {}
		local set
		local function boards()
			for _, old in wood:GetChildren() do
				old:Destroy()
			end
			table.clear(planks)
			set = new("Folder")
			set.Name = "Set"
			set.Parent = wood
			for i = 1, 4 do
				local p = new("Part")
				p.Name = "Plank" .. i
				p.Size = V3.new(6, 0.9, 0.35)
				p.CFrame = CF.new(X, 0.6 + 0.45 + (i - 1) * 1.35, Z - 15) * CF.Angles(0, 0, math.rad(i - 2.5))
				p.Anchored = true
				p.Material = "WoodPlanks"
				p.Parent = set
				planks[i] = p
			end
			tags:AddTag(set, Attributes.BoardsTag)
			local sign = new("Decal")
			sign.Name, sign.Transparency = "Sign", 0.25
			sign.Parent = planks[2]
			barricades:arm()
			for _, p in planks do
				p:SetAttribute(Attributes.Barricade.Health, 100)
			end
		end
		local function standing()
			local n = 0
			for _, p in planks do
				n += if p.CanCollide then 1 else 0
			end
			return n
		end

		-- ── what PassThrough does ───────────────────────────────────────────────────────────────────────────
		local W = S.G.W
		local ray, through = W.ray, T.RaycastParams.new()
		through.RespectCanCollide = true
		through.FilterType = "Exclude"
		W.ray = function(from, way, params, ...)
			if
				params
				and params.RespectCanCollide
				and params.CollisionGroup == "Default"
				and #params.FilterDescendantsInstances == 0
			then
				through.FilterDescendantsInstances = planks
				params = through
			end
			return ray(from, way, params, ...)
		end
		local members = core.A.class("Path").members
		local compute = members.ComputeAsync
		local openDoor = nil
		local function measure(points)
			local sum, crosses = 0, false
			for i = 2, #points do
				local a, b = points[i - 1].Position, points[i].Position
				sum += (b - a).Magnitude
				if standing() > 0 and (a.Z - (Z - 15)) * (b.Z - (Z - 15)) < 0 and math.abs(a.X - X) < 4 then
					crosses = true
				end
			end
			return sum, crosses
		end
		members.ComputeAsync = function(self, from, to)
			compute(self, from, to)
			local points = self:GetWaypoints()
			local length, crosses = measure(points)
			if not crosses or not openDoor then
				return
			end
			-- Eight studs deep and Boards.Cost for each of them (Level/BoardService).
			length += 8 * (Classic.Boards.Cost - 1)
			compute(self, from, openDoor)
			local first = self:GetWaypoints()
			compute(self, openDoor, to)
			local second = self:GetWaypoints()
			table.remove(second, 1)
			for _, point in second do
				table.insert(first, point)
			end
			self._b.points = if #second > 0 and measure(first) < length then first else points
		end

		local function common(x, z)
			local body = spawn(infected, "Common", V3.new(x, 0, z))
			assert(body, "no Common")
			-- One that runs, and lives.
			local brain = infected:getBrain(body)
			brain:setTarget(ana.body())
			return body, brain
		end
		local function clear()
			infected:despawnAll()
			S.wait(0.5)
		end
		local function tears(body)
			return body:GetAttribute(Attributes.Infected.Tear) or 0
		end

		-- ── one of them, and somebody round the corner ──────────────────────────────────────────────────────
		boards()
		S.expect(barricades:getArmedCount() == 4, "%d planks armed", barricades:getArmedCount())
		ana.place(at(X + 11, 0.2, Z + 11))
		S.wait(1)
		local one, brain = common(X - 24, Z - 40)
		local from = S.now()
		local first = S.till(function()
			return tears(one) > 0 and S.now()
		end, 25, "one Common begins to tear at the boards round the corner")
		S.expect((one:GetAttribute(Attributes.Infected.Claw) or 0) == 0, "it claws at the air as well")
		local fell = {}
		local last = 4
		local deadline = S.now() + 90
		while S.now() < deadline and standing() > 0 do
			S.wait(0.1)
			local n = standing()
			if n < last then
				last = n
				table.insert(fell, string.format("%.1f", S.now() - (first or from)))
			end
			local place = brain.tearing
			if place and place.there then
				local here = brain.root.Position
				S.expect(math.abs(here.Z - (Z - 15)) > 1.2, "it stands in the wood")
			end
		end
		S.log(
			"alone: at the boards after %.1f s, planks off after %s s",
			(first or 0) - from,
			table.concat(fell, ", ")
		)
		S.expect(standing() == 0, "%d planks still stand", standing())
		S.expect(#fell == 4, "they came off one by one (%d times)", #fell)
		local took = S.now() - (first or from)
		S.expect(took > 30 and took < 48, "one Common takes %.1f s for a set of 400", took)
		local sign = planks[2]:FindFirstChild("Sign")
		S.expect(sign and sign.Transparency == 1, "what hung on the plank still hangs there")
		S.till(function()
			return (brain.root.Position - ana.root().Position).Magnitude < 5
		end, 15, "it comes in")
		clear()
		barricades:restore()
		S.expect(sign.Transparency == 0.25, "the sign is back as it was (%.2f)", sign.Transparency)
		S.expect(planks[2].CanCollide and planks[2].Transparency == 0, "and so is the plank")

		-- ── a door that is open, twenty five studs further ──────────────────────────────────────────────────
		boards()
		shut.CanCollide, shut.CanQuery = false, false
		openDoor = V3.new(X - 15, 0, Z + 10)
		ana.place(at(X - 8, 0.2, Z + 10))
		S.wait(9)
		one, brain = common(X - 34, Z - 24)
		S.till(function()
			return (brain.root.Position - ana.root().Position).Magnitude < 5
		end, 15, "it takes the open door")
		S.expect(
			tears(one) == 0 and standing() == 4,
			"it stopped at the boards on its way (%d hauls)",
			tears(one)
		)
		shut.CanCollide, shut.CanQuery = true, true
		openDoor = nil
		clear()

		-- ── a crowd ─────────────────────────────────────────────────────────────────────────────────────────
		boards()
		ana.place(at(X, 0.2, Z - 5))
		S.wait(1)
		local crowd = {}
		for i = 1, 14 do
			local body, mind = common(X - 26 + i * 4, Z - 44 - (i % 3) * 4)
			table.insert(crowd, { body = body, brain = mind })
		end
		from = S.now()
		local most, atOne, near, worst, clawed = 0, 0, 0, math.huge, false
		local begun
		while S.now() < from + 60 and standing() > 0 do
			S.wait(0.1)
			local n, by = 0, {}
			local there = {}
			for _, each in crowd do
				local place = each.brain.tearing
				if place then
					n += 1
					by[place.part] = (by[place.part] or 0) + 1
					atOne = math.max(atOne, by[place.part])
					if place.there then
						table.insert(there, each.brain.root.Position)
					end
				end
				if each.brain.waitsAt and each.brain.standing then
					near = math.max(near, 1)
				end
			end
			if n > 0 and not begun then
				begun = S.now()
			end
			most = math.max(most, n)
			for i, a in there do
				for j = i + 1, #there do
					worst = math.min(worst, (a - there[j]).Magnitude)
				end
			end
			clawed = clawed or ana.get("Player", "Health") < 100
		end
		S.log(
			"fourteen: %d tear at once, %d at one plank, the nearest two %.1f studs apart; through in %.1f s",
			most,
			atOne,
			worst,
			S.now() - (begun or from)
		)
		S.expect(most == 5 and atOne <= 3, "%d at the set, %d at one plank", most, atOne)
		S.expect(worst > 1.3, "two of them stand %.2f studs apart", worst)
		S.expect(near > 0, "nobody waited")
		S.expect(standing() == 0, "%d planks still stand", standing())
		S.till(function()
			local n = 0
			for _, each in crowd do
				n += if each.brain.root.Position.Z > Z - 14 then 1 else 0
			end
			return n >= 12
		end, 15, "and then they all come in")
		clear()

		-- ── what gives a place back ─────────────────────────────────────────────────────────────────────────
		boards()
		one, brain = common(X, Z - 26)
		S.till(function()
			return tears(one) >= 2
		end, 15, "it tears again")
		local before = tears(one)
		infected:stagger(one, V3.new(0, 0, -1), 1.2)
		S.expect(brain.tearing == nil and not brain.swinging, "a shove leaves it its place")
		S.wait(0.8)
		S.expect(tears(one) == before, "it tears while it stumbles")
		S.till(function()
			return tears(one) > before
		end, 6, "and it comes back to it")
		local health = 0
		for _, p in planks do
			health += p:GetAttribute(Attributes.Barricade.Health)
		end
		S.expect(health < 400, "nothing has come off it")
		infected:despawn(one)
		local wishes = {}
		for i = 1, 8 do
			wishes[i] = i
		end
		local bodies = {}
		for i = 1, 6 do
			bodies[i] = new("Model")
			bodies[i].Parent = S.world()
		end
		local got = 0
		for i = 1, 6 do
			got += if barricades:claimPlace(planks[1], bodies[i], wishes) then 1 else 0
		end
		S.expect(got == 5, "%d of six have a place, the dead one has given its back", got)
		barricades:freePlace(planks[1], bodies[1])
		S.expect(
			barricades:claimPlace(planks[1], bodies[6], wishes) == true,
			"a place that is free is had again"
		)
		S.wait(3.5)
		S.expect(
			barricades:claimPlace(planks[1], bodies[1], wishes) == true,
			"a place nobody asks for any more is free"
		)
		for _, body in bodies do
			body:Destroy()
		end
		clear()

		-- ── a lure behind the boards ────────────────────────────────────────────────────────────────────────
		boards()
		one, brain = common(X, Z - 34)
		brain:lureTo(V3.new(X, 3, Z), 8)
		S.till(function()
			return tears(one) > 0
		end, 8, "one that is called through the boards tears at them")
		clear()

		-- ── somebody comes round behind it ──────────────────────────────────────────────────────────────────
		boards()
		ana.place(at(X, 0.2, Z - 5))
		one, brain = common(X, Z - 26)
		S.till(function()
			return tears(one) >= 1
		end, 15, "it tears a third time")
		checks.switch("God:off")
		ana.place(at(X + 5, 0.2, Z - 20))
		S.till(function()
			return ana.get("Player", "Health") < 100
		end, 6, "somebody beside it is clawed, and not the wood")
		checks.switch("God:on")
		clear()

		-- ── a Tank ──────────────────────────────────────────────────────────────────────────────────────────
		boards()
		ana.place(at(X, 0.2, Z + 8))
		local broken = ana.count.WorldBroken or 0
		local tank = spawn(infected, "Tank", V3.new(X, 0, Z - 34))
		infected:getBrain(tank):setTarget(ana.body())
		local all = S.till(function()
			return standing() < 4 and standing()
		end, 20, "a Tank hits the boards")
		S.expect(all == 0, "a Tank leaves %s planks", tostring(all))
		S.wait(0.3)
		S.expect((ana.count.WorldBroken or 0) == broken + 1, "one blow is one event")
		clear()

		-- ── switched off, and in another mode ───────────────────────────────────────────────────────────────
		for _, how in { "switch", "mode" } do
			boards()
			ana.place(at(X, 0.2, Z - 5))
			local mode = S.attr("FL_Mode")
			local real = Classic.isOn
			if how == "mode" then
				S.attr("FL_Mode", "Versus")
			else
				Classic.isOn = function(part)
					return part ~= "Tear" and real(part)
				end
			end
			one, brain = common(X, Z - 26)
			S.till(function()
				local left = 0
				for _, p in planks do
					left += p:GetAttribute(Attributes.Barricade.Health)
				end
				return left < 380
			end, 15, "it claws at the wood as before (" .. how .. ")")
			S.expect(tears(one) == 0 and brain.tearing == nil, "it tears with the %s off", how)
			S.till(function()
				return standing() < 4
			end, 25, "and the wood gives (" .. how .. ")")
			Classic.isOn = real
			S.attr("FL_Mode", mode)
			clear()
		end

		members.ComputeAsync, W.ray = compute, ray
	end,
}
