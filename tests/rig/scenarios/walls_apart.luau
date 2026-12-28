--[[
	walls_apart — nobody is put down inside anybody (Survivors/SpawnApart): eight at the start, whoever comes back by a
	defibrillator where the helper kneels, two onto one place that is taken, one who joins late, a place at the edge of a
	roof, and one in a closet with no room beside it, where the old place is the only one there is.
]]

return {
	seconds = 900,
	config = { studio = true, maps = "Zombieville" },
	run = function(S)
		local V3, CF, new = S.G.core.T.Vector3.new, S.G.core.T.CFrame, S.G.core.I.Instance.new
		local survivors = S.service("SurvivorService")
		local least = S.lib("Config/GameConfig").Survivor.SpawnApart
		local on = least > 0
		local clients = S.round({ map = "Zombieville", mode = "Classic", players = 7 })
		local W = S.world()

		local function flat(a, b): number
			local gap = a.root().Position - b.root().Position
			return if math.abs(gap.Y) > 5 then 99 else V3(gap.X, 0, gap.Z).Magnitude
		end
		local function closest(): number
			local nearest = 99
			for i, a in clients do
				for j = i + 1, #clients do
					if a.root() and clients[j].root() then
						nearest = math.min(nearest, flat(a, clients[j]))
					end
				end
			end
			return nearest
		end
		S.wait(1)
		if on then
			S.expect(closest() >= 3, "seven at the start, %.1f apart", closest())
		end
		S.ready(clients)
		S.attr("FL_DebugTest", "Calm:on")
		S.wait(1)

		local late = S.join("Late")
		table.insert(clients, late)
		S.till(function()
			return late.loaded
		end, 20, "the one who comes late has loaded")
		if late.root() == nil then
			late.fire("RequestMode", "Classic")
			S.till(function()
				return late.root() ~= nil
			end, 200, "the one who came late has a body")
		end
		S.wait(1)
		if on then
			S.expect(closest() >= 3, "with one who came late, %.1f apart", closest())
		end

		local ana, ben, cat = clients[1], clients[2], clients[3]
		local base = ana.root().Position
		local ground = base.Y - 3
		-- A flat of its own, high over the map, with its own floor.
		local high = V3(base.X, ground + 200, base.Z)
		local function box(size, offset)
			local part = new("Part")
			part.Size = size
			part.Anchored = true
			part.Position = high + offset
			part.Parent = W
			return part
		end
		box(V3(60, 2, 60), V3(0, -1, 0))
		local function put(c, offset)
			c.place(high + V3(0, 3, 0) + offset)
			S.wait(0.4)
		end
		local function stands(c, what: string)
			local under = c.root().Position.Y - high.Y
			S.expect(math.abs(under - 3) < 1.2, "%s stands on the floor (%.1f)", what, under)
		end
		local function back(c, at)
			survivors:_releaseBody(c.player)
			-- With no deaths on the book: the third one would be the last.
			survivors:returnSurvivor(c.player, CF.new(at) * CF.Angles(0, 0.7, 0), 50, 0, 0)
		end
		local function fall(c)
			survivors:kill(c.player, S.lib("Types").newDamageContext({ damageType = "Environment" }))
			S.wait(0.6)
		end

		-- A defibrillator, held by whoever kneels on the spot.
		put(ben, V3(0, 0, 0))
		put(cat, V3(20, 0, 20))
		put(ana, V3(1, 0, 0))
		fall(ben)
		S.expect(survivors:defibrillate(ben.player, ana.player), "Ben is brought back")
		S.wait(1.5)
		if on then
			S.expect(flat(ana, ben) >= 3, "beside the one who did it (%.1f)", flat(ana, ben))
			S.expect(flat(ana, ben) <= 9, "and not far off (%.1f)", flat(ana, ben))
		else
			S.expect(flat(ana, ben) < 2.5, "with it off, in the one who did it (%.1f)", flat(ana, ben))
		end
		stands(ben, "Ben")

		if on then
			-- Two in the same moment onto a place somebody stands on.
			put(ana, V3(-15, 0, 0))
			fall(ben)
			fall(cat)
			local pad = high + V3(-15, 3, 0)
			back(ben, pad)
			back(cat, pad)
			S.wait(1.5)
			S.expect(
				math.min(flat(ana, ben), flat(ana, cat), flat(ben, cat)) >= 3,
				"three on one pad: %.1f, %.1f, %.1f",
				flat(ana, ben),
				flat(ana, cat),
				flat(ben, cat)
			)
			stands(ben, "Ben")
			stands(cat, "Cat")
			local look = ben.root().CFrame.LookVector
			local want = (CF.Angles(0, 0.7, 0)).LookVector
			S.expect(look:Dot(want) > 0.95, "looking the way the place does (%.2f)", look:Dot(want))

			-- At the very edge, with a wall along one side: only the inside is left.
			local rail = box(V3(30, 10, 1), V3(28, 5, 3))
			put(cat, V3(20, 0, -20))
			put(ana, V3(28.5, 0, 0))
			fall(ben)
			back(ben, high + V3(28.5, 3, 0))
			S.wait(1.5)
			stands(ben, "at the edge, Ben")
			S.expect(flat(ana, ben) >= 3, "beside her (%.1f)", flat(ana, ben))
			S.expect(ben.root().Position.Z < high.Z + 2.5, "and on her side of the wall")
			rail:Destroy()

			-- In a closet there is no room beside anybody: the old place, and not the wall.
			local cell = {}
			for i, side in { V3(2.5, 5, 0), V3(-2.5, 5, 0), V3(0, 5, 2.5), V3(0, 5, -2.5) } do
				cell[i] = box(if i <= 2 then V3(1, 10, 6) else V3(6, 10, 1), side)
			end
			put(ana, V3(0, 0, 0))
			fall(ben)
			back(ben, high + V3(0, 3, 0))
			S.wait(1.5)
			S.expect(flat(ana, ben) < 1.5, "in a closet they share it (%.1f)", flat(ana, ben))
			for _, side in cell do
				side:Destroy()
			end

			-- Three seconds on, a place that was given out and left is free again, and is given as it is.
			put(ana, V3(10, 0, -10))
			S.wait(3)
			fall(ben)
			back(ben, high + V3(-20, 3, -20))
			S.wait(1.5)
			S.expect(
				(ben.root().Position - (high + V3(-20, 3, -20))).Magnitude < 1.5,
				"with nobody there it is the place itself"
			)
		end
	end,
}
