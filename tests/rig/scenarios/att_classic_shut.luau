--[[
	att_classic_shut — a team that has shut itself in: a house of the scenario's own on the map's open ground, both doors
	boarded and boarded again as often as they give, for some waves on any difficulty. The horde has to come through,
	the waves have to go on by their clock, and what does not come through must not stand there for ever.

	`players=`, `difficulty=`, `waves=`, `map=`, `boards=0` for the same without any. The search of the rig looks through
	the boards, as Roblox does by PathfindingModifier.PassThrough. At the end it says what a second cost: rays, boxes and
	paths, with so many infected up.
]]

return {
	seconds = 2400,
	config = { studio = true },
	run = function(S)
		local checks = S.use("checks")
		local Attributes = S.lib("Net/Attributes")
		local GA, PA = Attributes.Game, Attributes.Player
		local W, G = S.world(), S.G
		local T = G.core.T
		local Vector3, CFrame, new = T.Vector3, T.CFrame, G.core.I.Instance.new
		local infected = S.service("InfectedService")
		local boards = S.service("BoardService")
		local tags = G.game:GetService("CollectionService")
		local clients = S.round({
			map = S.opt("map", "Clinton"),
			players = S.opt("players", 8),
			difficulty = S.opt("difficulty", "Devil"),
		})
		S.ready(clients)
		S.till(function()
			return S.attr(GA.WavePhase) == "Active"
		end, 90, "the first wave")
		local ana, ben = clients[1], clients[2]

		-- ── a way goes through boards ───────────────────────────────────────
		local ray, box = G.W.ray, G.W.overlapBox
		do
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

		-- ── the house ───────────────────────────────────────────────────────
		local at = S.module("Events/JobPlaces").find(30, 200, 17)
		S.expect(at ~= nil, "no room for a house")
		if not at then
			return
		end
		local function part(size: any, off: any)
			local one = new("Part")
			one.Name = "Wall"
			one.Size = size
			one.Position = at + off
			one.Anchored = true
			one.Parent = W
		end
		local R, H = 14, 10
		for _, side in { -1, 1 } do
			part(Vector3.new(1, H, R * 2), Vector3.new(side * R, H / 2, 0))
			for _, half in { -1, 1 } do
				part(Vector3.new(R - 2.5, H, 1), Vector3.new(half * (R + 2.5) / 2, H / 2, side * R))
			end
			part(Vector3.new(5, H - 7, 1), Vector3.new(0, 7 + (H - 7) / 2, side * R))
		end
		part(Vector3.new(R * 2, 1, R * 2), Vector3.new(0, H + 0.5, 0))
		for i, c in clients do
			c.place(at + Vector3.new((i % 4 - 1.5) * 3, 3, if i > 4 then 4 else -4))
			-- The first two do the nailing.
			if i > 2 then
				c.fight({ fetch = false })
			end
		end
		local with = S.opt("boards", 1) == 1

		-- ── who nails ───────────────────────────────────────────────────────
		local nailed, on = 0, true
		local function nailer(c, side: number)
			G.core.S.task.spawn(function()
				while on do
					S.wait(0.5)
					local near = false
					for _, set in tags:GetTagged(Attributes.BoardsTag) do
						if (set:GetPivot().Position - at - Vector3.new(0, 0, side * R)).Magnitude < 6 then
							near = true
						end
					end
					if not near and c.body() and c.root() then
						c.player:SetAttribute(PA.Boards, 2)
						local spot = at + Vector3.new(0, 3.2, side * (R - 4))
						c.body():PivotTo(CFrame.lookAt(spot, spot + Vector3.new(0, 0, side)))
						c.root().AssemblyLinearVelocity = Vector3.new(0, 0, 0)
						S.wait(0.2)
						local had = boards:count()
						if S.opt("trace", nil) then
							local seen, why = S.lib("Util/Openings").at(c.root(), c.player)
							S.log(
								"%s: %s, %s, looks %s",
								c.name,
								tostring(seen and seen.width),
								tostring(why),
								tostring(c.root().CFrame.LookVector)
							)
						end
						c.fire("BeginInteract", c.body())
						S.wait(2.6)
						c.fire("CancelInteract")
						nailed += if boards:count() > had then 1 else 0
						S.wait(1)
					end
				end
			end)
		end
		if with then
			nailer(ana, 1)
			nailer(ben, -1)
		end

		-- ── what it costs ───────────────────────────────────────────────────
		local watch, stop = checks.watch(clients), checks.help(clients)
		local count = { ray = 0, box = 0, path = 0 }
		local overlap, search = G.W.overlapBox, G.N.search
		G.W.ray = function(...)
			count.ray += 1
			return ray(...)
		end
		G.W.overlapBox = function(...)
			count.box += 1
			return overlap(...)
		end
		G.N.search = function(...)
			count.path += 1
			return search(...)
		end
		local kills, waves = 0, S.opt("waves", 6)
		infected.died:connect(function(_, _, ctx)
			kills += if ctx and ctx.attacker then 1 else 0
		end)
		local wave, since, most, hurt = 0, 0, 0, 0
		local up, looks = 0, 0
		while S.attr(GA.RoundState) == "InProgress" and wave <= waves do
			S.wait(0.5)
			local alive = infected:getCount()
			most = math.max(most, alive)
			up, looks = up + alive, looks + 1
			for _, c in clients do
				if (c.get("Player", "Health") or 100) < 75 then
					hurt += 1
				end
			end
			if (S.attr(GA.WaveIndex) or 0) ~= wave then
				S.log(
					"wave %d took %.0f s: %d kills, %.0f up on average, %d at most, %d sets nailed; a second: %.0f rays, %.0f boxes, %.1f ways",
					wave,
					S.now() - since,
					kills,
					up / math.max(looks, 1),
					most,
					nailed,
					count.ray / math.max(S.now() - since, 1),
					count.box / math.max(S.now() - since, 1),
					count.path / math.max(S.now() - since, 1)
				)
				if wave >= 2 then
					S.expect(kills > 0, "in wave %d nobody came", wave)
				end
				wave, since = S.attr(GA.WaveIndex) or 0, S.now()
				kills, nailed, most, up, looks = 0, 0, 0, 0, 0
				count.ray, count.box, count.path = 0, 0, 0
			end
		end
		on = false
		S.log("somebody was hurt %d half seconds", hurt)
		stop()
		watch.stop()
	end,
}
