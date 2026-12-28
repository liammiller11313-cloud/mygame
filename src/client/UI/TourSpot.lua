--!nonstrict
--[[
	TourSpot: the dark with a hole in it, and the card that says what is in the hole.

	UI/TourController decides what is shown and when. This draws it: four dark frames round a hole, a
	line round the hole, and a card with Wally on it (UI/TourFace) in whatever free place there is beside
	it.

	── WHY FOUR FRAMES ─────────────────────────────────────────────────────────
	The lit thing is the real one, on its own screen, and gets its press from Roblox as it always
	does: there is simply nothing of this over it. The four round it take every press that comes down on
	them, so nobody turns a page they cannot see. Taking the dark away is switching one ScreenGui off,
	and then the menu is as it was, whatever went wrong here.

	── WHERE THE CARD GOES ─────────────────────────────────────────────────────
	`place` is asked: beside the hole on the side where it fits and has to be pushed along the
	least, never over the hole, and off whatever else it is told to keep off (the way out of the
	screen, the lobby's clock, Roblox's own buttons). It is plain arithmetic, so every screen there is can be
	tried without one.

	Sizes are in reference px, like every layout here; the hole is measured off the screen, because the thing in it
	belongs to somebody else and may move.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local UITheme = require(Shared.Config.UITheme)

local GamepadFocus = require(script.Parent.GamepadFocus)
local LobbyClock = require(script.Parent.LobbyClock)
local PadGlyph = require(script.Parent.PadGlyph)
local SafeArea = require(script.Parent.SafeArea)
local ScaleLayer = require(script.Parent.ScaleLayer)
local TouchLayout = require(script.Parent.TouchLayout)
local TourFace = require(script.Parent.TourFace)
local UiMotion = require(script.Parent.UiMotion)
local Widgets = require(script.Parent.Widgets)

local COLOR = UITheme.Color
local FACE = UITheme.Face
local FONT = UITheme.Font
local SHAPE = UITheme.Shape

export type Rect = { left: number, top: number, right: number, bottom: number }

--[[ What a card says. `go` is the button that leads on and `no` the quiet one; `hint` stands in the
     place of `go` where the lit thing itself is pressed. `soft` is a `go` that is only the way past,
     and must not shout over the thing that is lit. `share` is how far along the way this is. ]]
export type Words = {
	say: string,
	why: string,
	list: { { string } }?,
	ring: { any }?,
	again: string?,
	go: string?,
	no: string?,
	hint: string?,
	soft: boolean?,
	share: number?,
}

-- How dark the rest is: the menu can still be told from the shop, and nobody reads it.
local DARK = 0.24
-- How far round the lit thing the hole goes, and how far the card stands off it.
local AIR = 7
local AIR_SHORT = 4
local GAP = 16
local MARGIN = 14
-- How long it takes to come up, and how fast hole and card travel from one thing to the next.
local IN = 0.22
local TRAVEL = 11
-- The line round the hole swells and rests, in seconds.
local PULSE = 1.5

local PAD = 16
local WALLY = 84
-- How far he hangs over the card's corner.
local OUT_LEFT, OUT_TOP = 20, 16
local WIDE = 420
-- And one that is a word in passing, over a menu somebody is already using again.
local WIDE_PASSING = 340
local WIDE_OFFER = 660
-- The least a card with two buttons can be, about how tall one is with Wally on it, and what a list needs beside him.
local LEAST = 304
local TALL = 210
local LIST_ROOM = 280
local TILE = 108
--[[ The first line, the second, and a button's word, in reference px. Those are two thirds of a pixel on a
     phone, where the card has room to spare and the words are what is small. ]]
local TYPE = table.freeze({
	short = table.freeze({ say = 34, why = 23, press = 25 }),
	touch = table.freeze({ say = 33, why = 21, press = 23 }),
	desk = table.freeze({ say = 31, why = 20, press = 21 }),
})
-- The arrow before TAP IT, which points at what is to be pressed, and how far it goes that way and back.
local ARROW, NOD = 30, 5

local TourSpot = {}
TourSpot.__index = TourSpot

-- ── where the card goes ─────────────────────────────────────────────────────

local function over(a: Rect, b: Rect): number
	local wide = math.min(a.right, b.right) - math.max(a.left, b.left)
	local tall = math.min(a.bottom, b.bottom) - math.max(a.top, b.top)
	return if wide > 0 and tall > 0 then wide * tall else 0
end

--[[ The top left corner for a card `wide` by `tall`, in `room`, beside `hole` and off everything in
     `avoid`. With no hole it stands in the middle. ]]
function TourSpot.place(
	hole: Rect?,
	wide: number,
	tall: number,
	room: Rect,
	avoid: { Rect }
): (number, number)
	local lastX, lastY = math.max(room.right - wide, room.left), math.max(room.bottom - tall, room.top)
	if not hole then
		return (room.left + lastX) / 2, (room.top + lastY) / 2
	end
	local midX, midY = (hole.left + hole.right) / 2 - wide / 2, (hole.top + hole.bottom) / 2 - tall / 2
	local best, bestX, bestY = math.huge, lastX, lastY
	local function try(x: number, y: number, wantX: number, wantY: number)
		x, y = math.clamp(x, room.left, lastX), math.clamp(y, room.top, lastY)
		local card = { left = x, top = y, right = x + wide, bottom = y + tall }
		-- Over the lit thing is the worst there is, over another thing it keeps off is next.
		local cost = over(card, hole) * 1000 + math.abs(x - wantX) + math.abs(y - wantY)
		for _, other in avoid do
			cost += over(card, other) * 10
		end
		if cost < best then
			best, bestX, bestY = cost, x, y
		end
	end
	-- Each side, and along it: in line with the hole, or moved to either end where something is in the way.
	for _, x in { hole.right + GAP, hole.left - GAP - wide } do
		for _, y in { midY, hole.top, hole.bottom - tall, room.top, lastY } do
			try(x, y, x, midY)
		end
		for _, other in avoid do
			try(x, other.bottom + GAP / 2, x, midY)
			try(x, other.top - GAP / 2 - tall, x, midY)
		end
	end
	for _, y in { hole.top - GAP - tall, hole.bottom + GAP } do
		for _, x in { midX, hole.left, hole.right - wide, room.left, lastX } do
			try(x, y, midX, y)
		end
		for _, other in avoid do
			try(other.right + GAP / 2, y, midX, y)
			try(other.left - GAP / 2 - wide, y, midX, y)
		end
	end
	return bestX, bestY
end

-- ── build ───────────────────────────────────────────────────────────────────

local function button(self: any, name: string): any
	local press = Widgets.button(self.card, name)
	press.BackgroundTransparency = 0
	local made: any = { press = press, edge = Widgets.edge(press, SHAPE.Row), loud = false }
	made.label = Widgets.label(press, "Label", FONT.Heading, 19, COLOR.TextPrimary)
	made.label.Size = UDim2.fromScale(1, 1)
	made.label.TextXAlignment = Enum.TextXAlignment.Center
	made.paint = function(lit: boolean)
		local fill = if made.loud then COLOR.Accent else COLOR.PanelRaised
		press.BackgroundColor3 = if lit and made.loud then COLOR.AccentBright else fill
		made.edge.Color = if made.loud
			then COLOR.AccentBright
			elseif lit then COLOR.BorderBright
			else COLOR.Border
		made.label.TextColor3 = if made.loud then COLOR.Background else COLOR.TextPrimary
	end
	press.MouseEnter:Connect(function()
		made.paint(true)
	end)
	press.MouseLeave:Connect(function()
		made.paint(false)
	end)
	return made
end

function TourSpot.new(): any
	local gui = Instance.new("ScreenGui")
	gui.Name = "FL_Tour"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	--[[ On the shop's layer and built after it, which puts it in front (WayBack relies on the same). So
	     the lobby's clock, an invitation and PAUSE are over it. ]]
	gui.DisplayOrder = UITheme.DisplayOrder.Settings
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = false
	gui.Parent = (Players.LocalPlayer :: Player):WaitForChild("PlayerGui")

	local self: any = setmetatable({ gui = gui, dark = {}, shown = 0, clock = 0, air = AIR }, TourSpot)
	local layer = ScaleLayer.new(gui, "Scaled")
	self.layer = layer

	-- The dark goes out to the glass, beside a notch as well.
	local night = Widgets.frame(layer, "Night", COLOR.Background, 1)
	night.Size = UDim2.fromScale(1, 1)
	SafeArea.cover(night)
	self.night = night
	for index = 1, 4 do
		-- A button, because that is what keeps a press from going through to what is under it.
		local side = Widgets.button(night, "Dark" .. index)
		side.BackgroundColor3 = COLOR.Background
		-- Dark already: the lit thing answers for it.
		Widgets.still(side)
		side.Selectable = false
		side.Activated:Connect(function()
			self.nudge = self.clock
		end)
		self.dark[index] = side
	end

	local ring = Widgets.frame(night, "Ring", COLOR.Accent, 1)
	ring.ZIndex = 2
	self.ring = ring
	self.line = Widgets.edge(ring, SHAPE.Row, COLOR.AccentBright, 2)
	local halo = Widgets.frame(ring, "Halo", COLOR.Accent, 1)
	halo.AnchorPoint = Vector2.new(0.5, 0.5)
	halo.Position = UDim2.fromScale(0.5, 0.5)
	self.halo = halo
	self.haloLine = Widgets.edge(halo, SHAPE.Row + 4, COLOR.Accent, 4)

	local card = Widgets.frame(layer, "Card", COLOR.Panel, 0.02)
	card.ZIndex = 3
	-- What is under the card is not to be pressed through it.
	card.Active = true
	Widgets.edge(card, SHAPE.Card, COLOR.Accent)
	self.card = card

	self.say = Widgets.label(card, "Say", FONT.Heading, 25, COLOR.TextPrimary)
	self.say.FontFace = FACE.Label
	self.why = Widgets.label(card, "Why", FONT.Body, 18, COLOR.TextPrimary)
	self.why.TextWrapped = true
	self.why.TextYAlignment = Enum.TextYAlignment.Top
	self.extra = Widgets.frame(card, "Extra", COLOR.Panel, 1)
	--[[ TAP IT, and an arrow that points at what. It reads like a button to some, so it is one: the lit thing
	     answers for it, as it does for a press in the dark. ]]
	self.tap = Widgets.button(card, "Tap")
	self.tap.BackgroundTransparency = 1
	self.tap.Selectable = false
	self.tap.Activated:Connect(function()
		self.nudge = self.clock
	end)
	self.hint = Widgets.label(self.tap, "Hint", FONT.Heading, 20, COLOR.AccentBright)
	self.hint.TextXAlignment = Enum.TextXAlignment.Right
	self.hint.Size = UDim2.fromScale(1, 1)
	self.arrow = Widgets.frame(self.tap, "Arrow", COLOR.Panel, 1)
	self.arrow.AnchorPoint = Vector2.new(0.5, 0.5)
	self.arrow.Size = UDim2.fromOffset(ARROW, ARROW)
	local point = PadGlyph.build(self.arrow, "Next", ARROW)
	if point then
		point:setColor(COLOR.AccentBright)
		point:setVisible(true)
	end
	self.go = button(self, "Go")
	self.no = button(self, "No")
	-- How far along the way this is, along the foot of the card.
	self.track = Widgets.frame(card, "Track", COLOR.Border, 0.7)
	Widgets.round(self.track)
	self.done = Widgets.frame(self.track, "Done", COLOR.Accent, 0)
	Widgets.round(self.done)
	self.wally = TourFace.new(card, WALLY)
	self.wally.frame.ZIndex = 4
	return self
end

-- ── the card ────────────────────────────────────────────────────────────────

--[[ Who a round is fought against: a flat head with one eye bigger than the other and a crooked row of
     teeth. In the color of the pictures beside it, and what is dark on it is the tile's. ]]
local function drawZombie(box: Frame, size: number)
	local function part(x: number, y: number, w: number, h: number, color: Color3, turn: number?): Frame
		local one = Widgets.frame(box, "Part", color, 0)
		one.AnchorPoint = Vector2.new(0.5, 0.5)
		one.Position = UDim2.fromScale(x / 100, y / 100)
		one.Size = UDim2.fromOffset(w * size / 100, h * size / 100)
		one.Rotation = turn or 0
		return one
	end
	local skin, dark = COLOR.AccentBright, COLOR.PanelRaised
	for _, side in { -1, 1 } do
		Widgets.round(part(50 + side * 40, 48, 16, 24, skin))
	end
	Widgets.round(part(50, 40, 76, 72, skin), math.floor(size * 0.24))
	Widgets.round(part(50, 78, 52, 36, skin), math.floor(size * 0.1))
	Widgets.round(part(33, 42, 25, 25, dark))
	Widgets.round(part(67, 44, 17, 17, dark))
	-- A cut over the small eye, with its stitches.
	part(69, 22, 24, 4, dark, 16)
	part(64, 21, 4, 12, dark, 16)
	part(74, 23, 4, 12, dark, 16)
	part(50, 74, 40, 6, dark, -5)
	for index, x in { 37, 50, 63 } do
		part(x, 76 - index, 5, 17, dark, -5)
	end
end

--[[ The three pictures the game goes round in: one after the other, and a line back from the last to
     the first. ]]
local function drawRing(self: any, words: Words, wide: number, size: number): number
	local pictures = words.ring :: { any }
	local step = (wide - TILE * #pictures) / (#pictures - 1)
	local wordTall = size + 6
	for index, one in pictures do
		local x = (index - 1) * (TILE + step)
		local tile = Widgets.frame(self.extra, "Tile" .. index, COLOR.PanelRaised, 0)
		tile.Position = UDim2.fromOffset(x, 0)
		tile.Size = UDim2.fromOffset(TILE, TILE * 0.72)
		Widgets.edge(tile, SHAPE.Tile, COLOR.Border)
		local box = Widgets.frame(tile, "Picture", COLOR.Panel, 1)
		box.AnchorPoint = Vector2.new(0.5, 0.5)
		box.Position = UDim2.fromScale(0.5, 0.5)
		if one.picture == "$" then
			-- A banknote: the money is written with this sign everywhere else.
			box.Size = UDim2.fromOffset(TILE * 0.62, TILE * 0.36)
			box.BackgroundColor3 = COLOR.AccentBright
			box.BackgroundTransparency = 0
			Widgets.round(box, SHAPE.Piece)
			local sign = Widgets.label(box, "Sign", FONT.Display, 32, COLOR.Background)
			sign.FontFace = FACE.Headline
			sign.Size = UDim2.fromScale(1, 1)
			sign.TextXAlignment = Enum.TextXAlignment.Center
			sign.Text = "$"
		elseif one.picture == "Zombie" then
			box.Size = UDim2.fromOffset(TILE * 0.56, TILE * 0.56)
			drawZombie(box, TILE * 0.56)
		else
			local across = TILE * 0.52
			box.Size = UDim2.fromOffset(across, across)
			local glyph = PadGlyph.build(box, one.picture, across)
			if glyph then
				glyph:setColor(COLOR.AccentBright)
				glyph:setVisible(true)
			end
		end
		local word = Widgets.label(self.extra, "Word" .. index, FONT.Heading, size, COLOR.TextPrimary)
		word.AnchorPoint = Vector2.new(0.5, 0)
		word.Position = UDim2.fromOffset(x + TILE / 2, TILE * 0.72 + 5)
		word.Size = UDim2.fromOffset(TILE + step - 8, wordTall)
		word.TextXAlignment = Enum.TextXAlignment.Center
		word.Text = one.word
		if index < #pictures then
			local across = 34
			local arrow = Widgets.frame(self.extra, "Arrow" .. index, COLOR.Panel, 1)
			arrow.AnchorPoint = Vector2.new(0.5, 0.5)
			arrow.Position = UDim2.fromOffset(x + TILE + step / 2, TILE * 0.36)
			arrow.Size = UDim2.fromOffset(across, across)
			local glyph = PadGlyph.build(arrow, "Next", across)
			if glyph then
				glyph:setColor(COLOR.Accent)
				glyph:setVisible(true)
			end
		end
	end

	-- And back: down from the last, along, and up to the first, where its point is.
	local top = TILE * 0.72 + 5 + wordTall + 4
	local down = 16
	local first, last = TILE / 2, wide - TILE / 2
	local function line(name: string, x: number, y: number, w: number, h: number): Frame
		local bar = Widgets.frame(self.extra, name, COLOR.Accent, 0)
		bar.Position = UDim2.fromOffset(x, y)
		bar.Size = UDim2.fromOffset(w, h)
		return bar
	end
	line("Down", last - 1.5, top, 3, down)
	line("Back", first - 1.5, top + down - 3, last - first + 3, 3)
	line("Up", first - 1.5, top + 3, 3, down - 3)
	for _, lean in { -1, 1 } do
		local barb = line("Barb", first + lean * 4, top + 5, 13, 3)
		barb.AnchorPoint = Vector2.new(0.5, 0.5)
		barb.Rotation = lean * 45
	end
	local again = Widgets.label(self.extra, "Again", FONT.Body, size - 2, COLOR.TextSecondary)
	again.AnchorPoint = Vector2.new(0.5, 0.5)
	again.Position = UDim2.fromOffset(wide / 2, top + down - 1.5)
	again.Size =
		UDim2.fromOffset(TouchLayout.textWidth(words.again or "", size - 2, FONT.Body) + 20, size + 2)
	again.BackgroundColor3 = COLOR.Panel
	again.BackgroundTransparency = 0
	again.TextXAlignment = Enum.TextXAlignment.Center
	again.Text = words.again or ""
	return top + down + 10
end

-- How wide the names of a list are, and all of it.
local function listWide(list: { { string } }, size: number): (number, number)
	local names, whats = 0, 0
	for _, row in list do
		names = math.max(names, TouchLayout.textWidth(row[1], size, FONT.Heading))
		whats = math.max(whats, TouchLayout.textWidth(row[2], size, FONT.Body))
	end
	return names, names + 20 + whats
end

local function drawList(self: any, list: { { string } }, wide: number, size: number): number
	-- All of it one size, and small enough for the longest of them.
	local nameWide, all = listWide(list, size)
	while size > 14 and all > wide do
		size -= 1
		nameWide, all = listWide(list, size)
	end
	local tall = size + 6
	for index, row in list do
		local name = Widgets.label(self.extra, "Name" .. index, FONT.Heading, size, COLOR.Accent)
		name.Position = UDim2.fromOffset(0, (index - 1) * tall)
		name.Size = UDim2.fromOffset(nameWide + 4, tall)
		name.Text = row[1]
		local what = Widgets.label(self.extra, "What" .. index, FONT.Body, size, COLOR.TextSecondary)
		what.Position = UDim2.fromOffset(nameWide + 14, (index - 1) * tall)
		what.Size = UDim2.fromOffset(wide - nameWide - 14, tall)
		what.Text = row[2]
	end
	return #list * tall
end

-- As narrow as `text` can be set in as many rows, so that none has a last word to itself.
local function evenly(text: string, size: number, wide: number, rows: number): number
	while rows > 1 and wide > 80 and TouchLayout.textRows(text, size, FONT.Body, wide - 6) == rows do
		wide -= 6
	end
	return wide
end

--[[ How wide a card may be to stand clear of what is lit: anything where it can go over or under that,
     and else what the better side leaves. ]]
function TourSpot.beside(self: any, room: Rect): number
	local lit: Rect? = self:measure(self.lit)
	if not lit then
		return math.huge
	end
	local around = self.air + GAP
	if math.max(lit.top - room.top, room.bottom - lit.bottom) - around >= TALL then
		return math.huge
	end
	return math.max(lit.left - room.left, room.right - lit.right) - around - OUT_LEFT
end

--[[ Writes a card and sizes it for the screen there is. Everything on it is measured: there is no
     TextScaled in here, so what fits is known before it is drawn. ]]
function TourSpot.dress(self: any, words: Words)
	self.words = words
	self.extra:ClearAllChildren()
	local screen = TouchLayout.now()
	local room = self:room()
	local offer = words.ring ~= nil
	local left = WALLY - OUT_LEFT + 14
	local type = if screen.short then TYPE.short elseif screen.touch then TYPE.touch else TYPE.desk
	local whySize = type.why
	self.air = if screen.short then AIR_SHORT else AIR
	local wide = math.min(
		if offer then WIDE_OFFER elseif self.dim then WIDE else WIDE_PASSING,
		room.right - room.left - OUT_LEFT
	)
	if not offer then
		-- No wider than its words, and where the lit thing leaves less than that beside it, no wider than that.
		local words1 = TouchLayout.textWidth(words.say, type.say, FONT.Heading)
		local words2 = TouchLayout.textWidth(words.why, whySize, FONT.Body) + 4
		local words3 = 0
		if words.list then
			local _, all = listWide(words.list, whySize - 1)
			words3 = all + PAD - left
		end
		wide = math.clamp(left + math.max(words1, words2, words3) + PAD, LEAST, wide)
		wide = math.min(wide, math.max(self:beside(room), LEAST))
	end
	local across = wide - left - PAD

	self.say.Text = words.say
	self.say.TextSize =
		TouchLayout.fitText(words.say, FONT.Heading, across, if offer then type.say + 4 else type.say, 18)
	local sayTall = self.say.TextSize + 6
	local rows = TouchLayout.textRows(words.why, whySize, FONT.Body, across)
	-- Two sentences on two rows are one on each, wherever each of them fits.
	local one, two = string.match(words.why, "^(.-%.) (.+)$")
	local split = rows == 2
		and one ~= nil
		and TouchLayout.textWidth(one, whySize, FONT.Body) <= across
		and TouchLayout.textWidth(two, whySize, FONT.Body) <= across
	local whyTall = rows * (whySize + 3)
	local top = PAD - 4
	self.say.Position = UDim2.fromOffset(left, top)
	self.say.Size = UDim2.fromOffset(across, sayTall)
	self.why.Text = if split then one .. "\n" .. two else words.why
	self.why.TextSize = whySize
	self.why.Position = UDim2.fromOffset(left, top + sayTall + 1)
	self.why.Size =
		UDim2.fromOffset(if split then across else evenly(words.why, whySize, across, rows), whyTall)
	-- Wally has the left as far down as he goes.
	local y = math.max(top + sayTall + 1 + whyTall, if offer then WALLY - OUT_TOP + 6 else 0) + 10

	self.extra.Visible = offer or words.list ~= nil
	if offer then
		self.extra.Position = UDim2.fromOffset(PAD + 14, y)
		self.extra.Size = UDim2.fromOffset(wide - PAD * 2 - 28, 10)
		y += drawRing(self, words, wide - PAD * 2 - 28, whySize) + 8
	elseif words.list then
		-- Under Wally where there is no room beside him.
		local from = if across < LIST_ROOM then PAD else left
		y = if from == PAD then math.max(y, WALLY - OUT_TOP + 8) else y
		self.extra.Position = UDim2.fromOffset(from, y - 2)
		self.extra.Size = UDim2.fromOffset(wide - from - PAD, 10)
		y += drawList(self, words.list, wide - from - PAD, whySize - 1) + 6
	end

	-- ── the foot ──
	local tall = if screen.touch or screen.short then UITheme.Panel.RowHeightTouch else 44
	local function button(which: any, text: string?, least: number): number
		which.press.Visible = text ~= nil
		which.press.Selectable = text ~= nil
		if not text then
			return 0
		end
		which.label.Text = text
		which.label.TextSize = type.press
		local w = math.max(TouchLayout.textWidth(text, type.press, FONT.Heading) + 34, least)
		which.press.Size = UDim2.fromOffset(w, tall)
		which.paint(false)
		return w
	end
	self.go.loud = words.soft ~= true
	self.no.loud = false
	local goWide = button(self.go, words.go, if offer then 190 else 116)
	local noWide = button(self.no, words.no, if offer then 150 else 112)
	y = math.max(y, if words.ring then 0 else WALLY - OUT_TOP + 4)
	self.go.press.Position = UDim2.fromOffset(wide - PAD - goWide, y)
	self.no.press.Position = UDim2.fromOffset(PAD, y)
	-- One neighbor of the other, and only of one that is there.
	self.no.press.NextSelectionRight = if words.go then self.go.press else nil
	self.go.press.NextSelectionLeft = if words.no then self.no.press else nil
	self.tap.Visible = words.hint ~= nil and words.go == nil
	self.hint.Text = words.hint or ""
	self.hint.TextSize = type.press + 2
	local tapWide = TouchLayout.textWidth(words.hint or "", type.press + 2, FONT.Heading) + ARROW + NOD + 14
	tapWide = math.min(tapWide, wide - PAD * 2 - noWide - 8)
	self.tap.Position = UDim2.fromOffset(wide - PAD - 4 - tapWide, y)
	self.tap.Size = UDim2.fromOffset(tapWide, tall)
	self.arrowAt = Vector2.new(ARROW / 2 + NOD, tall / 2)
	y += if words.go or words.no or words.hint then tall + PAD else 0

	self.track.Visible = words.share ~= nil
	self.track.Position = UDim2.new(0, PAD, 1, -9)
	self.track.Size = UDim2.new(1, -PAD * 2, 0, 3)
	Widgets.setFill(self.done, words.share or 0, 3)

	self.wide, self.tall = wide, y
	self.card.Size = UDim2.fromOffset(wide, y)
	self.wally.frame.Position = UDim2.fromOffset(-OUT_LEFT, -OUT_TOP)
	self.placed = nil
end

-- ── the screen ──────────────────────────────────────────────────────────────

-- What the card may stand in, in this layer's px.
function TourSpot.room(self: any): Rect
	local wide, tall = SafeArea.usable(self.gui)
	local insets = SafeArea.read()
	local x, y = math.max(MARGIN, insets.titleSafeX), math.max(MARGIN, insets.titleSafeY)
	return { left = x, top = y, right = wide - x, bottom = tall - y }
end

--[[ Where `objects` are together, in this layer's px, or nil with none of them to be seen. Measured on
     the glass: they are on other screens, each with a scale of its own. ]]
function TourSpot.measure(self: any, objects: { GuiObject }?): Rect?
	local factor = ScaleLayer.getFactor()
	local origin = self.layer.AbsolutePosition
	local rect: Rect? = nil
	for _, object in objects or {} do
		local at: Instance? = object
		local seen = object.AbsoluteSize.X > 0 and object.AbsoluteSize.Y > 0
		while seen and at do
			if at:IsA("GuiObject") then
				seen = at.Visible
			elseif at:IsA("ScreenGui") then
				seen = at.Enabled
				break
			end
			at = at.Parent
		end
		if seen and at then
			local corner, size = (object.AbsolutePosition - origin) / factor, object.AbsoluteSize / factor
			if object:IsA("TextLabel") and object.TextBounds.X > 0 then
				-- Its words, and not the box they stand in.
				local ink = math.min(object.TextBounds.X / factor, size.X)
				local free = size.X - ink
				local along = if object.TextXAlignment == Enum.TextXAlignment.Right
					then free
					elseif object.TextXAlignment == Enum.TextXAlignment.Center then free / 2
					else 0
				corner, size = corner + Vector2.new(along, 0), Vector2.new(ink, size.Y)
			end
			local before = rect
			rect = {
				left = math.min(corner.X, if before then before.left else math.huge),
				top = math.min(corner.Y, if before then before.top else math.huge),
				right = math.max(corner.X + size.X, if before then before.right else -math.huge),
				bottom = math.max(corner.Y + size.Y, if before then before.bottom else -math.huge),
			}
		end
	end
	return rect
end

--[[ What is lit, and what else the card keeps off. `first` is the one of them the line goes round,
     where all may be pressed and one is meant. `dim` false leaves the rest as bright as it was and
     as easy to press: that is a word in passing, and not a lesson. ]]
function TourSpot.aim(
	self: any,
	lit: { GuiObject }?,
	way: { GuiObject }?,
	dim: boolean,
	first: { GuiObject }?
)
	self.lit, self.way, self.dim, self.first = lit, way, dim, first
	self.placed = nil
end

local function moved(a: Rect?, b: Rect?): boolean
	if not a or not b then
		return a ~= b
	end
	return math.abs(a.left - b.left)
			+ math.abs(a.top - b.top)
			+ math.abs(a.right - b.right)
			+ math.abs(a.bottom - b.bottom)
		> 0.5
end

function TourSpot.show(self: any)
	if self.gui.Enabled then
		return
	end
	self.shown, self.hole = 0, nil
	self.x = nil
	self.gui.Enabled = true
end

-- All of it, at once and whatever state it was in. Nothing here may fail.
function TourSpot.hide(self: any)
	self.gui.Enabled = false
	self.lit, self.way, self.first = nil, nil, nil
	self.x, self.hole = nil, nil
end

local function toward(from: number, to: number, share: number): number
	local next = from + (to - from) * share
	return if math.abs(to - next) < 0.4 then to else next
end

--[[ One frame of it. Returns whether what is lit can be seen; a card about something that is not there
     is the controller's to go on from. ]]
function TourSpot.step(self: any, dt: number): boolean
	self.clock += dt
	local reduced = UiMotion.isReduced()
	self.shown = if reduced then 1 else math.min(self.shown + dt / IN, 1)

	local target: Rect? = self:measure(self.lit)
	local there = target ~= nil or self.lit == nil
	if target then
		target = {
			left = target.left - self.air,
			top = target.top - self.air,
			right = target.right + self.air,
			bottom = target.bottom + self.air,
		}
	end

	-- ── the card's place ──
	local clock = LobbyClock.isShown()
	if self.placed == nil or moved(self.placed, target) or self.clocked ~= clock then
		self.placed, self.clocked = target or false, clock
		local room = self:room()
		local avoid: { Rect } = {}
		local insets, edges = SafeArea.read(), SafeArea.edges()
		if insets.top > 0 and insets.left > 0 then
			table.insert(avoid, {
				left = 0,
				top = 0,
				right = insets.left - edges.left + 6,
				bottom = insets.top - edges.top + 4,
			})
		end
		local way = self:measure(self.way)
		if way then
			table.insert(avoid, way)
		end
		if clock then
			local chip = LobbyClock.getRect()
			local middle = (room.left + room.right) / 2
			table.insert(avoid, {
				left = middle - chip.width / 2 - 8,
				top = 0,
				right = middle + chip.width / 2 + 8,
				bottom = chip.top + chip.height + 8,
			})
		end
		local x, y = TourSpot.place(target, self.wide + OUT_LEFT, self.tall + OUT_TOP, room, avoid)
		self.wantX, self.wantY = x + OUT_LEFT, y + OUT_TOP
	end
	local share = if reduced or not self.x then 1 else math.min(dt * TRAVEL, 1)
	self.x = toward(self.x or self.wantX, self.wantX, share)
	self.y = toward(if share == 1 then self.wantY else self.y, self.wantY, share)
	self.card.Position = UDim2.fromOffset(self.x, self.y)

	-- ── the hole ──
	local hole: Rect? = nil
	if target then
		local before = self.hole
		local along = if before and not reduced then math.min(dt * TRAVEL, 1) else 1
		before = before or target
		hole = {
			left = toward(before.left, target.left, along),
			top = toward(before.top, target.top, along),
			right = toward(before.right, target.right, along),
			bottom = toward(before.bottom, target.bottom, along),
		}
	end
	self.hole = hole
	-- In the night's own px: it reaches past this layer to the glass.
	local factor = ScaleLayer.getFactor()
	local shift = (self.layer.AbsolutePosition - self.night.AbsolutePosition) / factor
	local clear = 1 - (1 - DARK) * self.shown
	for index, side in self.dark do
		side.Visible = self.dim and (hole ~= nil or index == 1)
		side.BackgroundTransparency = clear
	end
	if hole then
		-- Whole numbers, and the sizes out of those: an offset is one, and four frames that each round their own leave a line of light.
		local x0, y0 = math.floor(hole.left + shift.X), math.floor(hole.top + shift.Y)
		local w = math.ceil(hole.right + shift.X) - x0
		local h = math.ceil(hole.bottom + shift.Y) - y0
		local above, below, left, right = self.dark[1], self.dark[2], self.dark[3], self.dark[4]
		above.Size = UDim2.new(1, 0, 0, math.max(y0, 0))
		below.Position = UDim2.fromOffset(0, y0 + h)
		below.Size = UDim2.new(1, 0, 1, -y0 - h)
		left.Position = UDim2.fromOffset(0, y0)
		left.Size = UDim2.fromOffset(math.max(x0, 0), h)
		right.Position = UDim2.fromOffset(x0 + w, y0)
		right.Size = UDim2.new(1, -x0 - w, 0, h)
		local first = self:measure(self.first)
		if first then
			self.ring.Position = UDim2.fromOffset(first.left + shift.X - 3, first.top + shift.Y - 3)
			self.ring.Size = UDim2.fromOffset(first.right - first.left + 6, first.bottom - first.top + 6)
		else
			self.ring.Position = UDim2.fromOffset(x0, y0)
			self.ring.Size = UDim2.fromOffset(w, h)
		end
		-- A press in the dark is answered here: the thing that can be pressed jumps.
		local jumped = if self.nudge then math.clamp(1 - (self.clock - self.nudge) / 0.4, 0, 1) else 0
		local swell = if reduced then 0.5 else 0.5 + 0.5 * math.sin(self.clock * math.pi * 2 / PULSE)
		local grow = 6 + 5 * swell + 14 * jumped
		self.halo.Size = UDim2.new(1, grow * 2, 1, grow * 2)
		self.haloLine.Transparency = 1 - (0.42 - 0.2 * swell + 0.4 * jumped) * self.shown
		self.line.Transparency = 1 - self.shown
	else
		self.dark[1].Size = UDim2.fromScale(1, 1)
	end
	self.ring.Visible = hole ~= nil

	-- ── the arrow ──
	if self.tap.Visible and target then
		-- At the nearest of it and not its middle: a wall of guns is wide, and any of them will do.
		local corner = Vector2.new(self.x + self.tap.Position.X.Offset, self.y + self.tap.Position.Y.Offset)
		local from = corner + self.arrowAt
		local inX, inY = (target.right - target.left) * 0.3, (target.bottom - target.top) * 0.3
		local at = Vector2.new(
			math.clamp(from.X, target.left + inX, target.right - inX),
			math.clamp(from.Y, target.top + inY, target.bottom - inY)
		)
		local way = at - from
		if way.Magnitude > 1 then
			way = way.Unit
			local nod = if reduced then 0 else NOD * math.sin(self.clock * math.pi * 2 / (PULSE / 2))
			self.arrow.Rotation = math.deg(math.atan2(way.Y, way.X))
			self.arrow.Position = UDim2.fromOffset(self.arrowAt.X + way.X * nod, self.arrowAt.Y + way.Y * nod)
		end
	end

	local look = if target
		then Vector2.new((target.left + target.right) / 2, (target.top + target.bottom) / 2)
		else nil
	self.wally:lookAt(Vector2.new(self.x + WALLY / 2 - OUT_LEFT, self.y + WALLY / 2 - OUT_TOP), look)
	self.wally:step(dt)
	return there
end

-- ── a controller ────────────────────────────────────────────────────────────

-- The card's own button for one: the way on, or with none the way out.
function TourSpot.button(self: any): GuiButton
	return if self.go.press.Visible then self.go.press else self.no.press
end

function TourSpot.release(self: any)
	GamepadFocus.release(self.go.press)
end

function TourSpot.destroy(self: any)
	self.gui:Destroy()
end

return TourSpot
