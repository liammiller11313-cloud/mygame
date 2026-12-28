--[[
	street_things — a picture of everything that lies under a lamp of THE LONG NIGHT, small as it hangs there and large as
	the card shows it, all of it on one sheet (UI/ThingPicture).
]]
local Season = require(moduleAt("shared/Config/SeasonConfig"))
local Thing = require(moduleAt("client/UI/ThingPicture"))
menu()
local gui = newInstance("ScreenGui")
gui.Name = "Things"
gui.IgnoreGuiInset = true
gui.DisplayOrder = 5000
gui.Parent = playerGui
local sheet = newInstance("Frame")
sheet.Size = UDim2.fromScale(1, 1)
sheet.BackgroundColor3 = Color3.fromRGB(150, 140, 118)
sheet.Parent = gui
local kinds, count = {}, 0
local function put(gift)
	if not gift or (gift.kind == "Scrip" and kinds.Scrip) then
		return
	end
	kinds[gift.kind] = true
	local column, row = count % 8, count // 8
	count += 1
	for pass, box in { { 4, 4, 88, 46 }, { 4, 54, 180, 116 } } do
		local place = newInstance("Frame")
		place.BackgroundColor3 = Color3.fromRGB(196, 184, 152)
		place.BorderSizePixel = 0
		place.Position = UDim2.fromOffset(10 + column * 190 + box[1], 6 + row * 176 + box[2])
		place.Size = UDim2.fromOffset(box[3], box[4])
		place.Parent = sheet
		local picture = Thing.new(place, { flat = pass == 1 or CFG.extra.flat ~= nil })
		picture.resize(box[3], box[4])
		picture.set(gift.kind, gift.id or gift.amount)
		expect(#picture.frame:GetChildren() > 0, "%s has a picture", tostring(gift.id or gift.kind))
		local name, what = Thing.words(gift.kind, gift.id, gift.amount)
		expect(name ~= "" and what ~= "", "%s has words", tostring(gift.id or gift.kind))
	end
end
for _, lamp in Season.Lamps do
	put(lamp.gift)
	put(lamp.also)
	put(lamp.more)
end
run(0.4)
SHOT("sheet")
