--[[
	badges_plate — every badge at every size, earned and not, with its letter and with Roblox's picture; and the letter
	that stays when the picture does not come.
]]

local BadgePlate = require(moduleAt("client/UI/BadgePlate"))
local Badges = require(moduleAt("shared/Config/BadgeConfig"))

local screen = Instance.new("ScreenGui")
screen.Name = "BadgeSheet"
screen.IgnoreGuiInset = true
screen.DisplayOrder = 500
screen.Parent = playerGui
local ground = Instance.new("Frame")
ground.Size = UDim2.fromScale(1, 1)
ground.BackgroundColor3 = Color3.fromRGB(21, 20, 15)
ground.BorderSizePixel = 0
ground.Parent = screen

local plates = {}
local function put(id, earned, size, x, y)
	local plate = BadgePlate.new(ground)
	plate:resize(size)
	plate:set(id, earned)
	plate.frame.Position = UDim2.fromOffset(x, y)
	table.insert(plates, plate)
	return plate
end

local wide = DEVICE.w
local small = DEVICE.h < 500
local x, y = 60, 20
local size = if small then 44 else 84
for _, earned in { true, false } do
	x = 60
	for _, badge in Badges.List do
		put(badge.id, earned, size, x, y)
		x += size + 12
		if x + size > wide - 60 then
			x, y = 60, y + size + 12
		end
	end
	y += size + 16
end
x = 60
for _, each in if small then { 28, 36, 64, 90 } else { 28, 36, 44, 64, 96, 160 } do
	put("SurvivedDevil", true, each, x, y)
	x += each + 14
	put("Lifeline", false, each, x, y)
	x += each + 14
end
run(1)

for _, plate in plates do
	local box = plate.frame
	expect(math.abs(box.AbsoluteSize.X - plate.size) < 0.6, "%s is %d across", plate.id, plate.size)
	for _, rivet in plate.rivets do
		expect(rivet.AbsoluteSize.X >= 1.5, "a rivet of a plate of %d can be seen", plate.size)
	end
end
--[[ The picture is there as soon as it has come, and the letter goes for it. With assets=fail none ever comes, and
     every badge keeps its letter. ]]
local first = plates[1]
expect(first.id == "FirstNight" and first.picture.Image ~= "", "FIRST NIGHT has a picture")
if CFG.extra.assets == "fail" then
	run(20)
	expect(first.letter.Visible and first.letter.Text == "1", "no picture came, and its letter stands")
else
	expect(not first.letter.Visible, "its picture came, and the letter has gone")
end
expect(
	plates[2].picture.Image == "" and plates[2].letter.Visible,
	"FIRST LIGHT has none and shows its letter"
)
SHOT("plates")

-- One this build does not know is a blank.
local blank = put("Nonsense", true, 64, 0, 0)
expect(blank.earned == false and blank.letter.Text == "", "an unknown one is a blank")
-- And one that changes its mind keeps nothing of the last.
blank:set("BigGame", true)
expect(blank.letter.Text == "G" and blank.gloss.Visible, "set again, it is another one")
blank:set("BigGame", false)
expect(not blank.gloss.Visible, "not earned, it is flat")
blank:destroy()
run(1)
