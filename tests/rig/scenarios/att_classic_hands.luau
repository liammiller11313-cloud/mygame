--[[
	att_classic_hands — several hands at one thing, on a floor above the map: two who nail the same doorway in the same
	moment, one who takes down what the other nails up, one who leaves with the hammer in his hand, a Tank's blow in the
	middle of it, a hold spread over two sets, somebody who goes down at it; and four at the generator's cord, of whom
	one leaves and one walks off.
]]

return {
	seconds = 1200,
	config = { studio = true },
	run = function(S)
		local checks = S.use("checks")
		local Attributes = S.lib("Net/Attributes")
		local Openings = S.lib("Util/Openings")
		local PA, WORK = Attributes.Player, Attributes.Work
		local boards = S.service("BoardService")
		local W = S.world()
		local tags = S.G.game:GetService("CollectionService")
		local T = S.G.core.T
		local Vector3, CFrame, new = T.Vector3, T.CFrame, S.G.core.I.Instance.new
		local clients = S.round({ map = S.opt("map", "Clinton"), players = 5 })
		local ana, ben, cat, dan, eve = clients[1], clients[2], clients[3], clients[4], clients[5]
		S.ready(clients)
		S.till(function()
			return S.attr(Attributes.Game.WavePhase) == "Active"
		end, 90, "the first wave")
		S.expect(checks.switch("Calm:on"))
		S.expect(checks.switch("God:on"))
		S.wait(1)
		local base = ana.root().Position + Vector3.new(0, 180, 0)
		local function part(size: any, at: any): any
			local made = new("Part")
			made.Name = "Wall"
			made.Size = size
			made.Position = base + at
			made.Anchored = true
			made.Parent = W
			return made
		end
		part(Vector3.new(200, 1, 80), Vector3.new(0, -0.5, 0))
		for _, x in { -40, 0, 40 } do
			part(Vector3.new(10, 9, 1), Vector3.new(x - 8, 4.5, 0))
			part(Vector3.new(10, 9, 1), Vector3.new(x + 8, 4.5, 0))
		end
		local function stand(c, x: number, z: number)
			local at = base + Vector3.new(x, 3.2, z)
			c.body():PivotTo(CFrame.lookAt(at, at + Vector3.new(0, 0, if z > 0 then -1 else 1)))
			c.root().AssemblyLinearVelocity = Vector3.new(0, 0, 0)
		end
		local function has(c): number
			return c.get("Player", "Boards") or 0
		end
		local function sets(): { any }
			return tags:GetTagged(Attributes.BoardsTag)
		end
		local function holding(c): number
			return c.get("Player", "ReviveProgress") or 0
		end
		local function clean()
			for _, set in sets() do
				for _, plank in set:GetChildren() do
					if plank.Name == "Plank" then
						boards:smash(plank)
						break
					end
				end
			end
			S.wait(4)
			for _, c in clients do
				if not c.gone then
					c.player:SetAttribute(PA.Boards, 0)
				end
			end
			S.expect(#sets() == 0, "%d sets are left after cleaning", #sets())
		end

		-- ── two hammers, one doorway ────────────────────────────────────────
		ana.player:SetAttribute(PA.Boards, 2)
		ben.player:SetAttribute(PA.Boards, 2)
		stand(ana, 0, 3)
		stand(ben, 0, -3)
		S.wait(0.4)
		ana.fire("BeginInteract", ana.body())
		ben.fire("BeginInteract", ben.body())
		S.wait(3)
		ana.fire("CancelInteract")
		ben.fire("CancelInteract")
		S.wait(0.5)
		S.expect(#sets() == 1, "two who nail one doorway put %d sets into it", #sets())
		S.expect(has(ana) + has(ben) == 3, "and pay %d for it", 4 - has(ana) - has(ben))
		local set = sets()[1]
		S.expect(set and Openings.standing(set) == 4, "it is whole")
		S.expect(holding(ana) == 0 and holding(ben) == 0, "somebody still holds")
		clean()

		-- ── one nails, one takes down ───────────────────────────────────────
		ana.player:SetAttribute(PA.Boards, 1)
		stand(ana, 0, 3)
		S.wait(0.4)
		ana.fire("BeginInteract", ana.body())
		S.wait(2.7)
		ana.fire("CancelInteract")
		S.wait(1)
		set = sets()[1]
		S.expect(set ~= nil, "a set")
		if set then
			-- Ben takes it down; ana, with a new pack on her back, mends it at the same time.
			S.service("BarricadeService"):damage(set:FindFirstChild("Plank"), 1000)
			ana.player:SetAttribute(PA.Boards, 1)
			stand(ben, 0, -3)
			S.wait(0.3)
			ana.fire("BeginInteract", set)
			ben.fire("BeginInteract", set)
			S.wait(4)
			ana.fire("CancelInteract")
			ben.fire("CancelInteract")
			S.wait(0.5)
			S.expect(holding(ana) == 0 and holding(ben) == 0, "somebody holds on to what is gone")
			S.expect(
				has(ana) + has(ben) + #sets() <= 2,
				"boards out of nothing: %d, %d and %d up",
				has(ana),
				has(ben),
				#sets()
			)
		end
		clean()

		-- ── the Tank in the middle of it, and somebody who leaves at it ─────
		ana.player:SetAttribute(PA.Boards, 3)
		stand(ana, -40, 3)
		S.wait(0.4)
		ana.fire("BeginInteract", ana.body())
		S.wait(1.5)
		set = sets()[1]
		S.expect(set ~= nil, "a set in the making")
		if set then
			boards:smash(set:FindFirstChild("Plank"))
		end
		S.wait(6)
		S.log(
			"after the blow: %d sets, %d planks, %d on the back",
			#sets(),
			sets()[1] and (Openings.standing(sets()[1])) or 0,
			has(ana)
		)
		ana.fire("CancelInteract")
		S.wait(1)
		S.expect(holding(ana) == 0, "ana holds on")
		clean()
		eve.player:SetAttribute(PA.Boards, 3)
		stand(eve, 40, 3)
		S.wait(0.4)
		eve.fire("BeginInteract", eve.body())
		S.wait(1.5)
		S.leave(eve)
		S.wait(1)
		S.expect(#sets() == 1, "what she had up stays up")
		stand(ben, 40, 3)
		S.wait(0.3)
		ben.fire("BeginInteract", sets()[1])
		S.wait(3)
		ben.fire("CancelInteract")
		S.expect(sets()[1] and Openings.standing(sets()[1]) == 4, "and somebody else finishes it")
		clean()

		-- ── somebody goes down with the hammer in his hand ──────────────────
		ben.player:SetAttribute(PA.Boards, 2)
		stand(ben, 0, 3)
		S.wait(0.4)
		ben.fire("BeginInteract", ben.body())
		S.wait(1)
		S.expect(checks.switch("God:off"))
		S.service("SurvivorService"):damage(ben.player, 500, { damageType = "Test" })
		S.wait(0.6)
		S.log("ben is %s with %d", ben.state(), has(ben))
		S.expect(holding(ben) == 0, "he nails lying down")
		S.expect(checks.switch("God:on"))
		S.service("SurvivorService"):revive(ben.player, nil)
		S.wait(1)
		clean()

		-- ── four at the cord ────────────────────────────────────────────────
		local gen = tags:GetTagged(Attributes.JobStationTag)[1]
		S.expect(gen ~= nil, "no generator")
		if not gen then
			return
		end
		local places = { { 0, 4 }, { 1.5, 4 }, { -1.5, 4 }, { 3, 4 } }
		for i, c in { ana, ben, cat, dan } do
			c.place(gen.PrimaryPart.CFrame:PointToWorldSpace(Vector3.new(places[i][1], 1, places[i][2])))
		end
		S.wait(0.5)
		local ok, said = checks.switch("Job:Power")
		S.expect(ok, "Job:Power: %s", tostring(said))
		S.till(function()
			return gen:GetAttribute(WORK.Verb) ~= nil
		end, 5, "it dies")
		for _, c in { ana, ben, cat, dan } do
			c.fire("BeginInteract", gen)
		end
		S.wait(1.2)
		S.leave(dan)
		cat.place(gen.PrimaryPart.CFrame:PointToWorldSpace(Vector3.new(0, 1, 40)))
		local from = S.now()
		S.till(function()
			return gen:GetAttribute(WORK.Verb) == nil
		end, 9, "the two that are left start it")
		S.log("it runs after %.1f s more", S.now() - from)
		S.wait(1)
		for _, c in { ana, ben, cat } do
			S.expect(holding(c) == 0, "%s still pulls", c.name)
			c.fire("CancelInteract")
		end
		S.wait(3)
		S.expect(S.attr(Attributes.Game.JobId) == "", "the job is off the counter")
	end,
}
