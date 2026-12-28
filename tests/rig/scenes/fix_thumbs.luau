--[[
	fix_thumbs — what a thumb presses in a round, and what Roblox's own bar leaves free, on phones and tablets.

	The pause button is as large as a thumb and its picture is not; it lies clear of the people's button and of Roblox's.
	Where Roblox's bar ends is the same whether it counts from the glass or from inside the notch (`topbar=safe` is the
	second; a scene runs with one of them, so the numbers are written down here). In the list of PAUSE nothing of the
	round shows through the words. A press on a loadout that is not picked picks it and asks for no keys.
	The sizes on the pages of the menu are the scene `touch`.
]]

local DISK = 30 -- how large the pause button is drawn on a phone, in points
guns()
menu()
local Safe = require(moduleAt("client/UI/SafeArea"))
local Scale = require(moduleAt("client/UI/ScaleLayer"))
if DEVICE.touch then
	-- Roblox's two buttons end 154 points from the corner inside the notch, and that is what the pages begin after.
	local left = Safe.read().left * Scale.getFactor()
	expect(
		math.abs(left - 154) < 2,
		"Roblox's buttons end at 154, and its bar is read as if they did at %d",
		left
	)

	local inv = Registry.find("InventoryController")
	inv:open("Loadout")
	run(1.5)
	local cards = playerGui.FL_Inventory.Scaled.Front.Board.Paper.Page.Loadout.Body.Cards
	local box, picked = nil, nil
	for index = 1, 3 do
		local card = cards["Card" .. index]
		local title = card:FindFirstChild("Title", true)
		if title.Visible then
			picked = index
		elseif not box then
			box = card
		end
	end
	expect(picked == 1 and box ~= nil, "the name can be written on the card that is picked, and on no other")
	if box then
		tap(box)
		run(0.4)
		local typed = game:GetService("UserInputService"):GetFocusedTextBox()
		expect(typed == nil, "a press on another loadout asks for no keys")
		expect(box:FindFirstChild("Title", true).Visible, "and picks it")
		tap(box)
		run(0.4)
		expect(
			game:GetService("UserInputService"):GetFocusedTextBox() == nil,
			"nor does a press in the middle of the one that is picked"
		)
		tap(box:FindFirstChild("Title", true))
		run(0.4)
		expect(box:FindFirstChild("Title", true):IsFocused(), "a press on its name does")
	end
	inv:close()
	run(1)
end

round({ wave = 6, throwable = "Molotov", health = "Medkit", pills = "PainPills" })
run(3)
if DEVICE.touch then
	local press = buttons(playerGui.FL_PauseButton)[1]
	local r = press.rect
	expect(
		r[3] - r[1] >= 44 and r[4] - r[2] >= 44,
		"PAUSE takes a press on %d x %d points",
		r[3] - r[1],
		r[4] - r[2]
	)
	checkFingers(playerGui.FL_PauseButton, "pause button")
	for _, other in buttons(playerGui.FL_PeopleButton) do
		local o = other.rect
		expect(
			o[3] <= r[1] or o[1] >= r[3] or o[4] <= r[2] or o[2] >= r[4],
			"and lies clear of the people's button"
		)
	end
	if DEVICE.h < 500 then
		local face = press.object:FindFirstChild("Face")
		local _, _, w = absolute(face or press.object)
		expect(math.abs(w - DISK) < 1, "it is drawn as small as before: %d", w)
	end
end
SHOT("round")
local pause = Registry.find("PauseController")
pause:open()
run(1)
checkFingers(playerGui.FL_Pause, "pause")
SHOT("pause")
if DEVICE.touch then
	for _, entry in buttons(playerGui.FL_Pause) do
		if
			entry.object.Name ~= "Close"
			and entry.object.Name ~= "Resume"
			and entry.object.BackgroundTransparency < 1
		then
			expect(
				entry.object.BackgroundTransparency < 0.05,
				"%s lets %d%% of the round through",
				entry.object.Name,
				entry.object.BackgroundTransparency * 100
			)
		end
	end
end
pause:close()
run(0.5)
