--[[
	att_wire_boards — two boards in hand, and somebody says something: the count of the boards must not lie on the
	words, on no screen.
]]
local W = game:GetService("Workspace")

menu()
round({ wave = 3 })
W:SetAttribute(Attributes.Game.Mode, "Classic")
W:SetAttribute(Attributes.Game.WavePhase, "Breather")
me:SetAttribute(Attributes.Player.Boards or "FL_Boards", 2)
run(1)
for _, text in
	{
		"Supplies are out there. Grab what you need.",
		"Wave 9 down. It will be quiet first. Do not trust it. 12 seconds.",
	}
do
	hear("Subtitle", { speaker = "", text = text, duration = 3 })
	run(0.8)
	SHOT("said" .. #text)
	local chip = playerGui.FL_BoardsHud.Scaled.Boards
	expect(playerGui.FL_BoardsHud.Enabled, "the count is there")
	local at, size = chip.AbsolutePosition, chip.AbsoluteSize
	expect(at.X >= 0 and at.X + size.X <= DEVICE.w and at.Y + size.Y <= DEVICE.h, "and on the glass")
	for _, screen in playerGui:GetChildren() do
		for _, word in
			if screen:IsA("ScreenGui")
					and screen.Enabled
					and screen.Name ~= "FL_BoardsHud"
				then words(screen)
				else {}
		do
			local label = word.object
			local wide = label.TextBounds.X
			local x = label.AbsolutePosition.X
			if label.TextXAlignment == Enum.TextXAlignment.Right then
				x += label.AbsoluteSize.X - wide
			elseif label.TextXAlignment == Enum.TextXAlignment.Center then
				x += (label.AbsoluteSize.X - wide) / 2
			end
			local y, tall = label.AbsolutePosition.Y, label.AbsoluteSize.Y
			if x + wide > at.X and x < at.X + size.X and y + tall > at.Y and y < at.Y + size.Y then
				expect(false, 'the count of the boards lies on "%s"', word.text)
			end
		end
	end
	run(3)
end
