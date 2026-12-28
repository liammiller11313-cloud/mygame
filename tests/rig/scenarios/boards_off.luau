--[[
	boards_off — boards are Classic's own (Config/ClassicConfig.isOn): in Campaign, Versus and EVERY MAN FOR THEMSELVES
	there is no stack at the workbench, nothing goes up for somebody who says they have some, and no mark is laid out.
]]

return {
	seconds = 900,
	config = { studio = true },
	run = function(S)
		for index, mode in { "Campaign", "EveryMan", "Versus" } do
			if index > 1 then
				S.restart()
			end
			local checks = S.use("checks")
			local Attributes = S.lib("Net/Attributes")
			local clients = S.round({ map = "Zombieville", mode = mode, players = 4 })
			S.ready(clients, 40)
			S.expect(S.attr("FL_Mode") == mode, "%s became %s", mode, tostring(S.attr("FL_Mode")))
			checks.switch("Calm:on")
			local T, new = S.G.core.T, S.G.core.I.Instance.new
			local Vector3, CFrame = T.Vector3, T.CFrame
			local Tags = S.G.game:GetService("CollectionService")
			local ana
			for _, c in clients do
				if c.root() and c.get("Player", "VersusRole") ~= "Infected" then
					ana = c
					break
				end
			end
			S.expect(ana ~= nil, "nobody stands in %s", mode)
			if ana then
				local base = ana.root().Position + Vector3.new(0, 150, 0)
				for _, row in
					{
						{ Vector3.new(60, 1, 60), Vector3.new(0, -0.5, 0) },
						{ Vector3.new(12, 9, 1), Vector3.new(-8.5, 4.5, 0) },
						{ Vector3.new(12, 9, 1), Vector3.new(8.5, 4.5, 0) },
					}
				do
					local one = new("Part")
					one.Size, one.Position, one.Anchored = row[1], base + row[2], true
					one.Parent = S.world()
				end
				local at = base + Vector3.new(0, 3.2, 4)
				ana.body():PivotTo(CFrame.lookAt(at, at + Vector3.new(0, 0, -1)))
				ana.player:SetAttribute(Attributes.Player.Boards, 3)
				S.wait(1)
				S.expect(S.lib("Util/Openings").at(ana.root(), ana.player) ~= nil, "no opening to try it at")
				ana.fire("BeginInteract", ana.body())
				S.wait(3)
				ana.fire("CancelInteract")
				S.wait(8)
				S.expect(#Tags:GetTagged(Attributes.BoardsTag) == 0, "boards in %s", mode)
				S.expect(#Tags:GetTagged(Attributes.BoardStackTag) == 0, "a stack in %s", mode)
				S.expect(#Tags:GetTagged(Attributes.NoBoardsTag) == 0, "marks in %s", mode)
			end
		end
	end,
}
