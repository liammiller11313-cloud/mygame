--[[
	cards_names — the seventeen name cards at 90, 180, 300 and 500, with a short and a long name, in every color: the name
	stands on one line inside its place and can be read, and so does the level.

	    sheet=1   the owner's picture: all of them at 500, 1600 wide (scenes are run on pc1080)
]]

local NameCard = require(moduleAt("client/UI/NameCard"))
local Look = require(moduleAt("shared/Config/LookConfig"))
local screen = newInstance("ScreenGui", "Cards", playerGui)
screen.IgnoreGuiInset = true
screen.DisplayOrder = 500
local back = newInstance("Frame", "Back", screen)
back.Size = UDim2.fromScale(1, 1)
back.BackgroundColor3 = Color3.fromRGB(30, 28, 24)

local ids = { "" }
for _, look in Look.byKind("Card") do
	table.insert(ids, look.id)
end
expect(#ids == 17, "there are seventeen cards (%d)", #ids)
local colors = { false }
for _, look in Look.byKind("Color") do
	table.insert(colors, look.color)
end

local function channel(v: number): number
	return if v <= 0.03928 then v / 12.92 else ((v + 0.055) / 1.055) ^ 2.4
end
local function light(c: Color3): number
	return 0.2126 * channel(c.R) + 0.7152 * channel(c.G) + 0.0722 * channel(c.B)
end
local function contrast(a: Color3, b: Color3): number
	local x, y = light(a), light(b)
	return (math.max(x, y) + 0.05) / (math.min(x, y) + 0.05)
end

local LONG, SHORT = "xX_SurvivorKing_99Xx", "Max"
local WIDEST = "WWWWWWWWWWWWWWWWWWWW"
local least = math.huge
for _, width in { 500, 300, 180, 90 } do
	local shown = {}
	for at, id in ids do
		for turn, color in colors do
			for _, name in { SHORT, LONG, WIDEST } do
				local card = NameCard.new(back, width)
				card:show({
					name = name,
					level = ({ 1, 47, 100 })[turn % 3 + 1],
					card = id,
					color = color or nil,
				})
				card.root.Visible = false
				table.insert(shown, { card = card, id = id, name = name, color = turn })
			end
		end
		for _, each in shown do
			each.card.root.Visible = true
		end
		run(0.1)
		for _, item in words(screen) do
			local object, set, box = item.object, item.set, item.item.box
			if object.Name == "Name" or object.Name == "Level" then
				expect(#set.lines == 1, "%s at %d: '%s' stands on %d lines", id, width, item.text, #set.lines)
				expect(
					set.width <= box.inW + 0.5,
					"%s at %d: '%s' is %.1f wide in %.1f",
					id,
					width,
					item.text,
					set.width,
					box.inW
				)
			end
		end
		for _, each in shown do
			local seen = contrast(each.card.name.TextColor3, each.card.ground)
			least = math.min(least, seen)
			expect(seen >= 4.4, "%s in color %d reads %.1f to 1", id, each.color, seen)
			expect(each.card.root.AbsoluteSize.X == width, "%s is %d wide", id, width)
			each.card:destroy()
		end
		table.clear(shown)
	end
end
print(string.format("least contrast of a name: %.1f to 1", least))

-- The neon's bad letter: a tween that runs, stops with its screen, and is not there with Reduce Motion on.
do
	local Motion = require(moduleAt("client/UI/UiMotion"))
	local card = NameCard.new(back, 300)
	card:show({ name = "Marcus", level = 9, card = "CardNeon" })
	expect(card.tween ~= nil, "the bad letter flickers")
	card:live(false)
	expect(card.tween == nil, "and stops when nobody looks")
	Motion.setReduced(true)
	card:live(true)
	expect(card.tween == nil, "and does not under Reduce Motion")
	Motion.setReduced(false)
	-- One card, another look, another width: nothing of the one before stays.
	card:show({ name = "Marcus", level = 9, card = "CardAlpha" })
	card:resize(90)
	card:resize(300)
	card:show({ name = "Marcus", level = 9, card = "NoSuchCard" })
	expect(card.drawn == "Plain", "a card nobody knows is the plain one")
	expect(#card.root:GetChildren() == 1, "one face on a card (%d)", #card.root:GetChildren())
	card:show({ name = '<b>&"x', level = 9, card = "CardNeon" })
	run(0.1)
	card:destroy()
end

local NAMES = {
	"Marcus",
	"Zoe",
	"xX_SurvivorKing_99Xx",
	"NightOwl",
	"LampLighter",
	"Francis_the_Second",
	"Rochelle",
	"TheLastBulb",
	"Bill",
	"Ellis",
	"BaconHair2014",
	"Mia_Plays",
	"Tester",
	"Harper",
	"Nightshift_Nora",
	"Otis",
	"LastOneAwake",
}
local LEVELS = { 1, 12, 47, 23, 61, 35, 26, 58, 9, 72, 84, 100, 33, 18, 41, 7, 66 }
if CFG.extra.sheet then
	setDevice({
		w = 1600,
		h = 960,
		left = 0,
		top = 0,
		right = 0,
		bottom = 0,
		touch = false,
		pad = false,
		mouse = true,
		keyboard = true,
		topbar = 58,
		dsf = 1,
	})
	run(0.3)
	for at, id in ids do
		local column, line = (at - 1) % 3, (at - 1) // 3
		-- The last line is not a full one, and stands in the middle.
		local short = if line == (#ids - 1) // 3 then 2 - (#ids - 1) % 3 else 0
		local card = NameCard.new(back, 500)
		card.root.Position = UDim2.fromOffset(25 + column * 525 + short * 262, 24 + line * 156)
		card:show({ name = NAMES[at], level = LEVELS[at], card = id })
		local caption = newInstance("TextLabel", "Caption", back)
		caption.BackgroundTransparency = 1
		caption.Font = Enum.Font.RobotoCondensed
		caption.TextSize = 14
		caption.TextColor3 = Color3.fromRGB(150, 144, 130)
		caption.Text = if id == "" then "EVERYBODY HAS THIS ONE" else Look.get(id).name
		caption.Position = card.root.Position + UDim2.fromOffset(0, 128)
		caption.Size = UDim2.fromOffset(500, 18)
	end
	run(0.4)
	SHOT("sheet")
else
	setDevice({
		w = 1920,
		h = 1390,
		left = 0,
		top = 0,
		right = 0,
		bottom = 0,
		touch = false,
		pad = false,
		mouse = true,
		keyboard = true,
		topbar = 58,
		dsf = 1,
	})
	run(0.3)
	local y = 14
	for at, id in ids do
		local x = 14
		for turn, width in { 500, 300, 300, 180, 180, 90, 90 } do
			local card = NameCard.new(back, width)
			card.root.Position = UDim2.fromOffset(x, y)
			card:show({
				name = if turn % 2 == 1 then LONG else SHORT,
				level = LEVELS[(at + turn) % #LEVELS + 1],
				card = id,
				color = colors[(at + turn * 2) % #colors + 1] or nil,
			})
			x += width + 14
		end
		y += 80
	end
	run(0.4)
	SHOT("widths")
end
