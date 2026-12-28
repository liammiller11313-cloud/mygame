--[[
	award_light — the color of a flashlight, as everybody else sees it: the lamp on the gun in Ana's hands is hers, the
	wall it falls on is as bright as under the plain one, and it changes without the gun being built again. Nobody can
	put on one they do not have, and a flood of asking costs nothing.
]]

return {
	seconds = 500,
	run = function(S)
		local Torch = S.lib("Util/TorchColor")
		local Game = S.lib("Config/GameConfig")
		local PLAIN = Game.Flashlight
		local PA = S.lib("Net/Attributes").Player
		local Look = S.lib("Config/LookConfig")

		-- Every color of the game first: never brighter than the plain one, and as bright where a lamp may be.
		local plain = Torch.seen(PLAIN.Color)
		for _, look in Look.byKind("Light") do
			local color, times = Torch.of(look.id)
			S.expect(color == look.color, "%s is its color", look.id)
			local seen = Torch.seen(color) * times / plain
			S.expect(seen <= 1.0001 and seen > 0.97, "%s lights a wall %.3f times as much", look.id, seen)
			S.expect(times <= 2, "%s is turned up %.2f times", look.id, times)
		end
		local color, times = Torch.of("LightNobodyHas")
		S.expect(color == PLAIN.Color and times == 1, "an unknown one is the plain light")

		local ana, ben = S.join("Ana", { userId = 5101 }), S.join("Ben", { userId = 5102 })
		S.wait(4)
		local profiles = S.service("ProfileService")
		local wear, puts = profiles.getWorn, profiles.wearLook
		S.round({ map = "Zombieville", clients = { ana, ben } })
		S.ready({ ana, ben })
		S.till(function()
			return S.attr("FL_RoundState") == "InProgress"
		end, 90, "the round")
		S.wait(2)

		local function lampOf(c)
			for _, each in c.player.Character:GetDescendants() do
				if each.Name == "FL_Torch" and each:IsA("SpotLight") then
					return each
				end
			end
			return nil
		end
		local lamp = lampOf(ana)
		S.expect(lamp ~= nil, "Ana has a lamp on her gun")
		if not lamp then
			return
		end
		local gun, was = lamp.Parent.Parent, lamp.Brightness
		S.expect(lamp.Color == PLAIN.Color, "it is the plain one")

		-- Not hers: nothing happens.
		ana.fire("WearLook", "Light", "LightDarkroom")
		S.wait(1)
		S.expect(
			ana.attr(PA.WornLight) == "" or ana.attr(PA.WornLight) == nil,
			"one she does not have is not put on"
		)
		S.expect(lamp.Color == PLAIN.Color, "and her lamp stays as it is")

		-- Hers from now on.
		local had = { LightDarkroom = true, LightMoon = true }
		local worn = nil
		profiles.wearLook = function(_, player, kind, id)
			if player == ana.player and kind == "Light" and (id == "" or had[id]) then
				worn = if id ~= "" then id else nil
				profiles.changed:fire(player)
				return true
			end
			return false
		end
		profiles.getWorn = function(self, player)
			local all = wear(self, player)
			if player == ana.player then
				all = table.clone(all)
				all.Light = worn
			end
			return all
		end
		ana.fire("WearLook", "Light", "LightDarkroom")
		S.wait(1)
		S.expect(
			ana.attr(PA.WornLight) == "LightDarkroom",
			"she wears it: %s",
			tostring(ana.attr(PA.WornLight))
		)
		local now = lampOf(ana)
		S.expect(now == lamp and lamp.Parent.Parent == gun, "her gun was not built again for it")
		S.expect(lamp.Color == Look.get("LightDarkroom").color, "the lamp has the color")
		local same = Torch.seen(lamp.Color) * lamp.Brightness / (plain * was)
		S.expect(math.abs(same - 1) < 0.03, "a wall is %.3f times as bright", same)
		S.expect(lampOf(ben).Color == PLAIN.Color, "Ben's is his own")

		-- A thousand times in ten seconds: what is written stays few.
		local writes = 0
		local link = ana.player:GetAttributeChangedSignal(PA.WornLight):Connect(function()
			writes += 1
		end)
		for _ = 1, 50 do
			for turn = 1, 20 do
				ana.fire("WearLook", "Light", if turn % 2 == 0 then "LightMoon" else "LightDarkroom")
			end
			S.wait(0.2)
		end
		link:Disconnect()
		S.expect(writes <= 45, "%d writes in ten seconds", writes)
		for _, odd in { 5, true, {}, "", string.rep("x", 5000), "CardNeon", "__index" } do
			ana.fire("WearLook", "Light", odd)
		end
		S.wait(1)

		-- Another gun in hand has it from the start; and off again, it is the plain light.
		ana.fire("WearLook", "Light", "LightMoon")
		S.wait(1)
		S.expect(lampOf(ana).Color == Look.get("LightMoon").color, "the moon now")
		ana.fire("WearLook", "Light", "")
		S.wait(1)
		lamp = lampOf(ana)
		S.expect(
			lamp.Color == PLAIN.Color and math.abs(lamp.Brightness - was) < 0.01,
			"taken off, it is the plain light again"
		)
		profiles.wearLook, profiles.getWorn = puts, wear
	end,
}
