--[[
	att_classic_doors — doorways of every kind on a floor above the map, and boards in each that takes them: narrow and
	wide, low and high, with a sill, on a slope, with stairs behind it, with a door in it, two side by side, with somebody
	in it. Whatever takes boards has to give them back to a pair of empty hands on either side: nobody is ever locked in.
	What must not take any is said to: with `no = true`.
]]

return {
	seconds = 2400,
	config = { studio = true },
	run = function(S)
		local checks = S.use("checks")
		local Attributes = S.lib("Net/Attributes")
		local Openings = S.lib("Util/Openings")
		local PA = Attributes.Player
		local boards = S.service("BoardService")
		local W = S.world()
		local tags = S.G.game:GetService("CollectionService")
		local T = S.G.core.T
		local Vector3, CFrame, new = T.Vector3, T.CFrame, S.G.core.I.Instance.new
		local clients = S.round({ map = S.opt("map", "Zombieville"), players = 2 })
		local ana, ben = clients[1], clients[2]
		S.ready(clients)
		S.till(function()
			return S.attr(Attributes.Game.WavePhase) == "Active"
		end, 90, "the first wave")
		S.expect(checks.switch("Calm:on"))
		S.expect(checks.switch("God:on"))
		S.wait(1)
		local base = ana.root().Position + Vector3.new(0, 180, 0)
		local made = {}
		local function part(size: any, at: any, turn: any?): any
			local one = new("Part")
			one.Name = "Wall"
			one.Size = size
			one.CFrame = CFrame.new(base + at) * (turn or CFrame.new(0, 0, 0))
			one.Anchored = true
			one.Parent = W
			table.insert(made, one)
			return one
		end
		-- Two walls with `wide` between them, and a lintel `high` over the floor.
		local function door(wide: number, high: number, x: number?, long: number?)
			local at, side = x or 0, long or 20
			part(Vector3.new(side, 14, 1), Vector3.new(at - wide / 2 - side / 2, 7, 0))
			part(Vector3.new(side, 14, 1), Vector3.new(at + wide / 2 + side / 2, 7, 0))
			part(Vector3.new(wide, 14 - high, 1), Vector3.new(at, (14 + high) / 2, 0))
		end
		local function floor()
			part(Vector3.new(90, 1, 60), Vector3.new(0, -0.5, 0))
		end
		local kinds: { any } = {
			{
				"2.5 wide",
				no = true,
				build = function()
					floor()
					door(2.5, 8)
				end,
			},
			{
				"3 wide",
				build = function()
					floor()
					door(3.2, 8)
				end,
			},
			{
				"4 wide, 7 high",
				build = function()
					floor()
					door(4, 7)
				end,
			},
			{
				"10 wide",
				build = function()
					floor()
					door(9.9, 9)
				end,
			},
			{
				"12 wide",
				no = true,
				build = function()
					floor()
					door(12, 9)
				end,
			},
			{
				"5 high",
				no = true,
				build = function()
					floor()
					door(5, 5)
				end,
			},
			{
				"a sill",
				build = function()
					floor()
					door(5, 8)
					part(Vector3.new(5, 0.6, 1), Vector3.new(0, 0.3, 0))
				end,
			},
			{
				"a step up behind it",
				build = function()
					part(Vector3.new(90, 1, 30), Vector3.new(0, -0.5, 15))
					part(Vector3.new(90, 1, 31), Vector3.new(0, 0.5, -15))
					door(5, 8)
				end,
			},
			{
				"a drop of three behind it",
				build = function()
					part(Vector3.new(90, 1, 31), Vector3.new(0, -0.5, 15))
					part(Vector3.new(90, 1, 30), Vector3.new(0, -3.5, -15.5))
					door(5, 8)
				end,
			},
			{
				"a slope",
				build = function()
					part(Vector3.new(90, 1, 60), Vector3.new(0, -0.5, 0), CFrame.Angles(math.rad(14), 0, 0))
					door(5, 9)
				end,
			},
			{
				"a door in it",
				no = true,
				build = function()
					floor()
					door(5, 8)
					part(Vector3.new(5, 8, 0.4), Vector3.new(0, 4, 0))
				end,
			},
			{
				"a door that stands open",
				build = function()
					floor()
					door(5, 8)
					part(Vector3.new(0.4, 8, 5), Vector3.new(-2.2, 4, -3.2))
				end,
			},
			{
				"two side by side",
				build = function()
					floor()
					door(4, 8, -2.5, 20)
					made[#made - 1]:Destroy()
					part(Vector3.new(1, 14, 1), Vector3.new(0, 7, 0))
					part(Vector3.new(4, 6, 1), Vector3.new(2.5, 11, 0))
					part(Vector3.new(20, 14, 1), Vector3.new(14.5, 7, 0))
				end,
				x = -2.5,
			},
			{
				"somebody in it",
				no = true,
				build = function()
					floor()
					door(5, 8)
				end,
				body = true,
			},
		}
		local function sets(): { any }
			return tags:GetTagged(Attributes.BoardsTag)
		end
		local function stand(c, x: number, z: number)
			local down = W:Raycast(base + Vector3.new(x, 5, z), Vector3.new(0, -20, 0))
			local y = if down then down.Position.Y - base.Y + 3.1 else 3.2
			local at = base + Vector3.new(x, y, z)
			c.body():PivotTo(CFrame.lookAt(at, at + Vector3.new(0, 0, if z > 0 then -1 else 1)))
			c.root().AssemblyLinearVelocity = Vector3.new(0, 0, 0)
			S.wait(0.35)
		end
		for _, kind in kinds do
			local name, x = kind[1], kind.x or 0
			kind.build()
			ana.player:SetAttribute(PA.Boards, 3)
			ben.player:SetAttribute(PA.Boards, 0)
			for _, side in { 1, -1 } do
				if #sets() > 0 then
					break
				end
				stand(ben, 30, 20)
				if kind.body then
					ben.place(base + Vector3.new(0, 3, 0))
				end
				stand(ana, x, side * 4)
				local seen, why = Openings.at(ana.root(), ana.player)
				ana.fire("BeginInteract", ana.body())
				S.wait(2.7)
				ana.fire("CancelInteract")
				S.wait(0.3)
				S.log(
					"%-26s from %+d: %s %s, %d sets",
					name,
					side,
					if seen then string.format("%.1f wide", seen.width) else "none",
					tostring(why or ""),
					#sets()
				)
				S.expect((#sets() > 0) == (seen ~= nil), "%s: the prompt and the server do not agree", name)
				if kind.no then
					S.expect(#sets() == 0, "%s takes boards", name)
				end
				local set = sets()[1]
				if set then
					for _, plank in set:GetChildren() do
						if plank.Name == "Plank" then
							local off = plank.Position - base
							S.expect(
								math.abs(off.Z) < 1
									and math.abs(off.X - x) < 0.4
									and off.Y > -0.2
									and off.Y < 7,
								"%s: a plank hangs at %s",
								name,
								tostring(off)
							)
						end
					end
					-- Empty hands, from both sides, near and an arm further. Each has to be offered it.
					for _, z in { 2.2, 5, -2.2, -5 } do
						stand(ben, x, z)
						S.expect(
							Openings.reaches(set, ben.root().Position, "Down"),
							"%s: it cannot be taken down from %.1f",
							name,
							z
						)
					end
					stand(ben, x, -side * 4)
					ben.fire("BeginInteract", set)
					S.wait(1.4)
					ben.fire("CancelInteract")
					S.wait(0.2)
					S.expect(set.Parent == nil, "%s: whoever is behind it is locked in", name)
				end
			end
			if not kind.no then
				S.expect((ben.get("Player", "Boards") or 0) >= 1, "%s: nobody could nail anything up", name)
			end
			for _, set in sets() do
				boards:smash(set:FindFirstChild("Plank"))
			end
			if #sets() > 0 then
				S.wait(4)
			end
			for _, one in made do
				one:Destroy()
			end
			table.clear(made)
			S.wait(0.2)
		end
	end,
}
