--[[
	fix_name_keys — NAME at the workbench under a finger: the first press brings the keys, on phones and tablets, and a
	thumb that presses twice does not take them away again. A press beside the tape a moment later does, as everywhere.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
-- What the server lays out when no file is there.
local folder = ReplicatedStorage:FindFirstChild("FL_Gunsmith")
	or newInstance("Folder", "FL_Gunsmith", ReplicatedStorage)
for _, names in { require(moduleAt("shared/Util/PartBlocks")), require(moduleAt("shared/Util/BenchBlocks")) } do
	for _, name in names.names do
		if not folder:FindFirstChild(name) then
			names.build(name).Parent = folder
		end
	end
end

menu({ level = 30, owned = { M4A1 = true } })
if not DEVICE.touch then
	return
end
local Bench = Registry.find("GunsmithController")
Bench:open("M4A1")
run(3)
local front = playerGui.FL_Gunsmith.Scaled.Front
local tape = front:FindFirstChild("Name")
local box = front.Label:FindFirstChild("Name", true)

-- A quick press on that place of the glass, whatever lies there by then.
local function press(x: number, y: number)
	drag({ x, y }, 0, 0, 0.05)
end
local x, y, w, h = absolute(tape)
x, y = x + w / 2, y + h / 2

for turn = 1, 2 do
	tap(tape)
	run(0.1)
	expect(box:IsFocused(), "the first press on NAME brings the keys (%d)", turn)
	press(x, y)
	run(0.7)
	expect(Bench:isOpen() and front.Label.Visible, "a second press leaves the tape there (%d)", turn)
	expect(box:IsFocused(), "and the keys as well (%d)", turn)
	expect(UserInputService.OnScreenKeyboardVisible, "which are on the glass (%d)", turn)
	local _, top, _, tall = absolute(front.Label)
	expect(
		top + tall <= DEVICE.h - UserInputService.OnScreenKeyboardSize.Y,
		"with the tape over them (%d)",
		turn
	)
	if turn == 1 then
		SHOT("keys")
	end
	press(x, y)
	run(0.7)
	expect(not box:IsFocused(), "a press beside it a moment later puts them away (%d)", turn)
	tap(front.Back)
	run(1.5)
	expect(Bench:isOpen() and not front.Label.Visible, "and < BACK leads to the bench (%d)", turn)
end

-- Straight back again: nobody is asked to type on a bench they have left.
tap(tape)
run(0.1)
tap(front.Back)
run(1)
expect(not box:IsFocused() and not front.Label.Visible, "< BACK right after NAME takes the keys along")
Bench:close()
run(1)
