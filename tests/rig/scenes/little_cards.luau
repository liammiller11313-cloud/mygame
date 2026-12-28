--[[
	little_cards — the four name cards of THE LONG NIGHT, looked at closely: at 500, 320, 160 and 90, with the longest and
	the shortest name, in the palest and the darkest color anybody can wear, and beside three of the others.

	    only=CardDiner    one card, at 1000 wide, to see what is wrong with it
]]

local NameCard = require(moduleAt("client/UI/NameCard"))
local Look = require(moduleAt("shared/Config/LookConfig"))
local screen = newInstance("ScreenGui", "Cards", playerGui)
screen.IgnoreGuiInset = true
screen.DisplayOrder = 500
local back = newInstance("Frame", "Back", screen)
back.Size = UDim2.fromScale(1, 1)
back.BackgroundColor3 = Color3.fromRGB(30, 28, 24)

local MINE = { "CardRainyWindow", "CardLastBus", "CardDiner", "CardLongNight" }
local OTHERS = { "CardNeon", "CardNewMorning", "CardMovieTicket" }
local LONG, SHORT = "xX_SurvivorKing_99Xx", "Zoe"

local function light(c: Color3): number
	return 0.2126 * c.R + 0.7152 * c.G + 0.0722 * c.B
end
local palest, darkest = nil, nil
for _, look in Look.byKind("Color") do
	if not palest or light(look.color) > light(palest.color) then
		palest = look
	end
	if not darkest or light(look.color) < light(darkest.color) then
		darkest = look
	end
end

local function put(
	id: string,
	name: string,
	level: number,
	width: number,
	x: number,
	y: number,
	color: Color3?
)
	local card = NameCard.new(back, width)
	card.root.Position = UDim2.fromOffset(x, y)
	card:show({ name = name, level = level, card = id, color = color })
	return card
end

local function glass(w: number, h: number)
	setDevice({
		w = w,
		h = h,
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
end

-- None of them is heavier than the neon sign, which is what a card may weigh.
local function weight(id: string): number
	local card = put(id, SHORT, 1, 320, 0, 0)
	local count = #card.root:GetDescendants()
	card:destroy()
	return count
end
local most = weight("CardClinton")
print(
	"neon",
	weight("CardNeon"),
	"clinton",
	most,
	"crossroads",
	weight("CardCrossroads"),
	"zombieville",
	weight("CardZombieville")
)
for _, id in MINE do
	print(id, weight(id))
	expect(weight(id) <= most, "%s has %d pieces and the fullest of the others has %d", id, weight(id), most)
	-- A small card leaves the small drawings out, and says no word nobody could read.
	local card = put(id, LONG, 47, 90, 0, 0)
	run(0.1)
	expect(card.word.Visible == false, "%s at 90 has no small word on it", id)
	for _, thing in card.kit.fine do
		expect(not thing.Visible, "%s at 90 leaves its small drawings out", id)
	end
	card:destroy()
end

if CFG.extra.only then
	glass(1040, 350)
	put(CFG.extra.only, CFG.extra.name or "Marcus", 24, 1000, 20, 70)
	run(0.3)
	SHOT("only")
	return
end

glass(1640, 1190)
for at, id in MINE do
	local x, y = 20 + (at - 1) % 2 * 820, 66 + (at - 1) // 2 * 410
	put(id, "Marcus", 24, 500, x, y)
	put(id, LONG, 100, 320, x, y + 140)
	put(id, SHORT, 7, 320, x + 340, y + 140, palest.color)
	put(id, "NightOwl", 61, 320, x, y + 230, darkest.color)
	put(id, "WWWWWWWWWWWWWWWWWWWW", 100, 320, x + 340, y + 230)
	put(id, LONG, 47, 160, x, y + 322)
	put(id, SHORT, 5, 160, x + 170, y + 322, palest.color)
	put(id, LONG, 100, 90, x + 340, y + 322)
	put(id, SHORT, 5, 90, x + 440, y + 322, darkest.color)
	put(id, "Marcus", 24, 90, x + 540, y + 322)
end
for at, id in OTHERS do
	put(id, "Marcus", 24, 500, 20 + (at - 1) * 530, 910)
	put(id, LONG, 47, 320, 20 + (at - 1) * 530, 1050)
end
run(0.4)
SHOT("close")
