--[[
	killer_hold: the tip under MOVING YOU TO ANOTHER SERVER. Start it with boot=0: the scene puts its own hand on the
	signal that Roblox gives on the way, before anything of the client has run.
]]

local way = Instance.new("BindableEvent")
rawset(me._p, "OnTeleport", way.Event)
boot()
Registry = require(moduleAt("shared/Util/Registry"))
PA = require(moduleAt("shared/Net/Attributes")).Player
menu()

local TipConfig = require(moduleAt("shared/Config/TipConfig"))
local root = playerGui:FindFirstChild("Teleport", true)
local tip = root:FindFirstChild("Tip", true)
expect(not root.Visible, "nobody is on the way yet")

local seen, names = {}, 0
for index = 1, 12 do
	way:Fire(Enum.TeleportState.RequestedFromServer)
	run(0.4)
	expect(root.Visible, "HOLD ON is up")
	if not TipConfig.Waiting.HoldOn then
		expect(tip.Text == "", "switched off: %s", tip.Text)
	else
		expect(string.find(tip.Text, "TIP") ~= nil and #tip.Text > 40, "a tip: %s", tip.Text)
		if not seen[tip.Text] then
			seen[tip.Text] = true
			names += 1
		end
		local _, y, _, h = absolute(tip)
		expect(y + h < DEVICE.h - 8, "over the lower edge of the glass (%.0f of %d)", y + h, DEVICE.h)
		for _, each in root:GetDescendants() do
			if each:IsA("TextLabel") and each ~= tip and each.Text ~= "" then
				local _, oy, _, oh = absolute(each)
				expect(oy + oh <= y + 1 or y + h <= oy + 1, "clear of '%s'", each.Text)
			end
		end
		for _, each in spills(root:FindFirstAncestorWhichIsA("ScreenGui")) do
			expect(each.object ~= tip, "it runs over its box: %s", tip.Text)
		end
	end
	if index <= 2 then
		SHOT("hold " .. index)
	end
	way:Fire(Enum.TeleportState.Failed)
	run(0.4)
	expect(not root.Visible, "and away again when it did not work")
end
expect(names > 4 or not TipConfig.Waiting.HoldOn, "another one each time (%d)", names)
