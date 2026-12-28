--!nonstrict
--[[
	NameCard — the card somebody's name is on, for everybody who sees it.

		local card = NameCard.new(parent, 240)     -- 240 wide, 60 high: always four to one
		card:show(NameCard.of(player))             -- or { name, level, card = "CardNeon", color }
		card:resize(180)
		card:live(false)                           -- its screen is not looked at: nothing on it moves
		card:destroy()

	Seventeen of them: the plain one everybody has, and the sixteen of Shared/Config/LookConfig, which says what each
	costs, how it is earned, or that it lies under a lamp of THE LONG NIGHT. What each LOOKS like is here and nowhere
	else. The player list, the inventory and whatever comes after them ask for a card and never draw one.

	── NO PICTURES ─────────────────────────────────────────────────────────────
	Every card is frames, lines and gradients. Nothing has to be uploaded, nothing can come late or be taken down by
	a moderator, and a card is as sharp on a television as on a phone.

	── ONE DRAWING, ANY SIZE ───────────────────────────────────────────────────
	A card is drawn once on a sheet of 320 by 80 (SHEET) and every place on it is kept as a share of the sheet, so it
	follows the root by itself. Only two things have to be written again for another width: the size of type and the
	weight of a line, and resize() does nothing else. Under PRINT of width the small print goes, under FINE the small
	drawings and the word LEVEL, and the name and the number get the room (each card's `narrow`).

	── A NAME IS ALWAYS READ ───────────────────────────────────────────────────
	It stays on one line and gets smaller until it fits: a display name can be twenty letters long. And the color
	somebody wears was chosen for a dark card. On a light one, or on a green one, that same color would be gone, so it
	is moved toward black or toward white until it stands out (`readable`), and stays the color it is.

	── WHAT MOVES ──────────────────────────────────────────────────────────────
	One letter of the neon sign, which has a bad contact, by a tween and with nothing run per frame here. Not under
	Reduce Motion, where it is a dim letter and stays one.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local LookConfig = require(Shared.Config.LookConfig)
local ProgressionConfig = require(Shared.Config.ProgressionConfig)
local UITheme = require(Shared.Config.UITheme)

local TouchLayout = require(script.Parent.TouchLayout)
local UiMotion = require(script.Parent.UiMotion)

local COLOR = UITheme.Color
local PA = Attributes.Player

export type Info = { name: string, level: number, card: string?, color: Color3? }

-- The sheet every card is drawn on.
local SHEET = Vector2.new(320, 80)
-- Under this width there is no room for the small drawings, and under this one nobody could read the small print.
local FINE = 150
local PRINT = 260
-- How much of its room a name may fill: Roblox rounds type to whole px after the scale layer, a little up as well as down.
local FULL = 0.96
-- How far a name has to stand out from what is behind it (WCAG: 4.5 is what is asked of ordinary text).
local CONTRAST = 4.5

local rgb = Color3.fromRGB

-- The three faces, and how much wider each is set than the plain weight, which is all TextService measures.
type Face = { font: Font, plain: Enum.Font, wide: number }
local OSWALD: Face = table.freeze({ font = UITheme.Face.Label, plain = Enum.Font.Oswald, wide = 1.05 })
local OSWALD_THIN: Face =
	table.freeze({ font = Font.fromEnum(Enum.Font.Oswald), plain = Enum.Font.Oswald, wide = 1 })
local OSWALD_BOLD: Face =
	table.freeze({ font = UITheme.Face.Headline, plain = Enum.Font.Oswald, wide = 1.12 })
local ROBOTO: Face = table.freeze({
	font = Font.new("rbxasset://fonts/families/RobotoCondensed.json", Enum.FontWeight.Bold),
	plain = Enum.Font.RobotoCondensed,
	wide = 1.05,
})
local TYPED: Face = table.freeze({ font = UITheme.Face.Typed, plain = Enum.Font.SpecialElite, wide = 1 })

-- ── color ───────────────────────────────────────────────────────────────────

local function channel(value: number): number
	return if value <= 0.03928 then value / 12.92 else ((value + 0.055) / 1.055) ^ 2.4
end

local function luminance(color: Color3): number
	return 0.2126 * channel(color.R) + 0.7152 * channel(color.G) + 0.0722 * channel(color.B)
end

local function contrast(a: Color3, b: Color3): number
	local one, other = luminance(a), luminance(b)
	return (math.max(one, other) + 0.05) / (math.min(one, other) + 0.05)
end

--[[ `color` as it can be read on `ground`: itself, or as much darker or lighter as it takes. Whichever of the two
     has the further to go from the ground is the way it moves, so it never has to cross it. ]]
local function readable(color: Color3, ground: Color3): Color3
	if contrast(color, ground) >= CONTRAST then
		return color
	end
	local black, white = Color3.new(), Color3.new(1, 1, 1)
	local goal = if contrast(white, ground) >= contrast(black, ground) then white else black
	for step = 1, 20 do
		local moved = color:Lerp(goal, step / 20)
		if contrast(moved, ground) >= CONTRAST then
			return moved
		end
	end
	return goal
end

-- ── the pieces a card is drawn with ─────────────────────────────────────────

--[[ What draws one card, and what of it has to be written again for another width. `at` is what the next piece goes
     into: the card itself, or a pane of the sheet's own size that cuts off what hangs over it. ]]
local Kit = {}
Kit.__index = Kit

local function newKit(face: Frame): any
	return setmetatable({
		face = face,
		at = face,
		-- Where the pane in `at` lies on the sheet, and how large it is.
		from = Vector2.zero,
		size = SHEET,
		types = {} :: { { label: TextLabel, size: number } },
		lines = {} :: { { stroke: UIStroke, weight: number } },
		fine = {} :: { GuiObject },
		print = {} :: { GuiObject },
		small = false,
	}, Kit)
end

function Kit:_put(object: GuiObject, x: number, y: number, w: number, h: number)
	object.BorderSizePixel = 0
	object.Position = UDim2.fromScale((x - self.from.X) / self.size.X, (y - self.from.Y) / self.size.Y)
	object.Size = UDim2.fromScale(w / self.size.X, h / self.size.Y)
	object.Parent = self.at
	if self.small then
		table.insert(self.fine, object)
	end
end

-- A corner as a share of the shorter side, so that it is right at every size.
local function round(object: GuiObject, radius: number, w: number, h: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(math.min(radius / math.min(w, h), 0.5), 0)
	corner.Parent = object
end

function Kit:box(
	x: number,
	y: number,
	w: number,
	h: number,
	color: Color3,
	clear: number?,
	radius: number?
): Frame
	local frame = Instance.new("Frame")
	frame.BackgroundColor3 = color
	frame.BackgroundTransparency = clear or 0
	self:_put(frame, x, y, w, h)
	if radius then
		round(frame, radius, w, h)
	end
	return frame
end

-- By its middle: a dot, a screw, the sun.
function Kit:disc(x: number, y: number, across: number, color: Color3, clear: number?): Frame
	return self:box(x - across / 2, y - across / 2, across, across, color, clear, across)
end

-- A thin line from one point to another.
function Kit:stroke(
	x1: number,
	y1: number,
	x2: number,
	y2: number,
	thick: number,
	color: Color3,
	clear: number?
): Frame
	local dx, dy = x2 - x1, y2 - y1
	local long = math.sqrt(dx * dx + dy * dy)
	local line = self:box((x1 + x2 - long) / 2, (y1 + y2 - thick) / 2, long, thick, color, clear)
	line.Rotation = math.deg(math.atan2(dy, dx))
	return line
end

-- The line round something.
function Kit:edge(object: GuiObject, color: Color3, weight: number, clear: number?): UIStroke
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = color
	stroke.Transparency = clear or 0
	stroke.Parent = object
	table.insert(self.lines, { stroke = stroke, weight = weight })
	return stroke
end

--[[ A gradient over something. `stops` is { share, color, how clear } in order; a color here multiplies the one the
     box has, so most boxes that have one are white. ]]
function Kit:blend(object: GuiObject, turn: number, stops: { { any } })
	local colors: { ColorSequenceKeypoint } = {}
	local clears: { NumberSequenceKeypoint } = {}
	for _, stop in stops do
		table.insert(colors, ColorSequenceKeypoint.new(stop[1], stop[2]))
		table.insert(clears, NumberSequenceKeypoint.new(stop[1], stop[3] or 0))
	end
	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new(colors)
	gradient.Transparency = NumberSequence.new(clears)
	gradient.Rotation = turn
	gradient.Parent = object
	return gradient
end

local WHITE = Color3.new(1, 1, 1)
local BLACK = Color3.new()

--[[ Half a square, cut from corner to corner, by a gradient with a hard step in it: a chamfer, a gable, the side of a
     roof. `turn` is the way it fades: 45 keeps the upper left half, 135 the upper right, 225 the lower right, 315
     the lower left. ]]
function Kit:half(x: number, y: number, side: number, turn: number, color: Color3, clear: number?): Frame
	local square = self:box(x, y, side, side, color)
	self:blend(square, turn, {
		{ 0, WHITE, clear or 0 },
		{ 0.497, WHITE, clear or 0 },
		{ 0.503, WHITE, 1 },
		{ 1, WHITE, 1 },
	})
	return square
end

--[[ Slanted stripes with hard edges, `band` wide along the foot. A sequence takes twenty stops and two go into a
     stripe, so a strip can only be ten stripes long: where it is longer it is two, which mirror each other, and meet
     in the middle by themselves whatever a gradient makes of the angle. ]]
function Kit:stripes(x: number, y: number, w: number, h: number, dark: Color3, light: Color3, band: number)
	local half = w / 2
	local count = math.min(math.ceil((half + h) / band), 10)
	local stops = {}
	for index = 0, count - 1 do
		local color = if index % 2 == 0 then dark else light
		table.insert(stops, { if index == 0 then 0 else index / count + 0.002, color })
		table.insert(stops, { if index == count - 1 then 1 else (index + 1) / count - 0.002, color })
	end
	-- Either half is a hair wider than half, so that no light comes through between the two.
	self:blend(self:box(x, y, half + 0.5, h, WHITE), 45, stops)
	self:blend(self:box(x + half, y, half, h, WHITE), 135, stops)
end

function Kit:words(
	text: string,
	x: number,
	y: number,
	w: number,
	h: number,
	size: number,
	face: Face,
	color: Color3,
	align: Enum.TextXAlignment?,
	clear: number?
): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.FontFace = face.font
	label.Text = text
	label.TextColor3 = color
	label.TextTransparency = clear or 0
	label.TextXAlignment = align or Enum.TextXAlignment.Center
	label.TextYAlignment = Enum.TextYAlignment.Center
	label.TextWrapped = false
	self:_put(label, x, y, w, h)
	table.insert(self.types, { label = label, size = size })
	return label
end

-- Everything drawn by `fn` is one of the small drawings, which a small card goes without.
function Kit:details(fn: () -> ())
	local was = self.small
	self.small = true
	fn()
	self.small = was
end

-- Small print, which goes sooner still.
function Kit:printed(label: any): any
	table.insert(self.print, label)
	return label
end

-- Everything drawn by `fn` is cut off at this part of the sheet.
function Kit:pane(x: number, y: number, w: number, h: number, fn: () -> ())
	local pane = self:box(x, y, w, h, BLACK, 1)
	pane.ClipsDescendants = true
	local at, from, size = self.at, self.from, self.size
	self.at, self.from, self.size = pane, Vector2.new(x, y), Vector2.new(w, h)
	local small = self.small
	self.small = false
	fn()
	self.at, self.from, self.size, self.small = at, from, size, small
end

-- ── the thirteen ────────────────────────────────────────────────────────────

--[[ A place for words: where on the sheet, how large at most, and to which side. ]]
type Place = { x: number, y: number, w: number, h: number, size: number, align: Enum.TextXAlignment? }

type Design = {
	draw: (kit: any, info: Info) -> (),
	face: Face,
	-- What the name stands on, as light or as dark as it gets there, and the color it has of its own.
	ground: Color3,
	ink: Color3,
	name: Place,
	number: Place,
	word: Place,
	narrow: { name: Place, number: Place },
	-- The level, where it is not the name's color of its own, and the face it is in.
	count: Color3?,
	countFace: Face?,
	wordInk: Color3?,
	wordFace: Face?,
	-- A dark or a light line round the letters, for a name that stands on a picture.
	halo: { color: Color3, weight: number, clear: number }?,
	-- The same letters again under them, a hair to the side: stamped into the card, or raised out of it.
	shadow: { color: Color3, x: number, y: number, clear: number? }?,
	-- Spelled as the player spells it, where everything else is in capitals.
	asTyped: boolean?,
	-- The word itself, where it is another one than LEVEL.
	say: string?,
	neon: boolean?,
}

local LEFT = Enum.TextXAlignment.Left

local function place(
	x: number,
	y: number,
	w: number,
	h: number,
	size: number,
	align: Enum.TextXAlignment?
): Place
	return { x = x, y = y, w = w, h = h, size = size, align = align }
end

-- A row of lit windows: { x, y } each.
local function windows(kit: any, spots: { { number } }, w: number, h: number, color: Color3)
	for _, spot in spots do
		kit:box(spot[1], spot[2], w, h, color)
	end
end

local DESIGNS: { [string]: Design } = {}

--[[ The one everybody has: the look of the rest of the interface. A dark plate, an orange line down the left, and the
     level in a small frame. ]]
DESIGNS.Plain = {
	face = OSWALD,
	ground = COLOR.PanelRaised,
	ink = COLOR.TextPrimary,
	count = COLOR.AccentBright,
	wordInk = COLOR.TextSecondary,
	name = place(26, 10, 214, 60, 36, LEFT),
	number = place(254, 30, 52, 34, 30),
	word = place(254, 14, 52, 17, 15),
	narrow = { name = place(26, 8, 208, 64, 46, LEFT), number = place(244, 14, 64, 52, 42) },
	draw = function(kit)
		local plate = kit:box(0, 0, 320, 80, WHITE, 0, 10)
		kit:blend(plate, 90, { { 0, rgb(47, 44, 35) }, { 0.12, rgb(38, 36, 28) }, { 1, rgb(20, 19, 15) } })
		kit:edge(plate, COLOR.Border, 1.5, 0.35)
		-- Lamplight from the line, across a third of the plate.
		local glow = kit:box(1, 1, 150, 78, COLOR.Accent, 0, 9)
		kit:blend(glow, 0, { { 0, WHITE, 0.84 }, { 1, WHITE, 1 } })
		kit:box(9, 14, 5, 52, COLOR.Accent, 0, 2.5)
		local frame = kit:box(252, 12, 56, 56, COLOR.Background, 0.35, 7)
		kit:edge(frame, COLOR.AccentDim, 1.5)
	end,
}

--[[ STREET SIGN. Green enamel on steel with a white rim, which has been outside for a long time: rust where the two
     screws let the water in. ]]
DESIGNS.CardStreetSign = {
	face = ROBOTO,
	ground = rgb(6, 100, 72),
	ink = rgb(248, 250, 244),
	name = place(34, 12, 186, 56, 38, LEFT),
	number = place(234, 31, 52, 34, 33),
	word = place(234, 15, 52, 16, 15),
	narrow = { name = place(26, 10, 204, 60, 48, LEFT), number = place(240, 12, 58, 56, 44) },
	draw = function(kit)
		local plate = kit:box(0, 0, 320, 80, WHITE, 0, 11)
		kit:blend(plate, 90, {
			{ 0, rgb(20, 124, 92) },
			{ 0.18, rgb(6, 104, 74) },
			{ 0.8, rgb(2, 88, 62) },
			{ 1, rgb(0, 66, 46) },
		})
		kit:edge(plate, rgb(0, 44, 30), 1)
		-- The light of the sky on it, in two slanted bands.
		local shine = kit:box(6, 6, 308, 68, WHITE)
		kit:blend(shine, 32, {
			{ 0, WHITE, 1 },
			{ 0.3, WHITE, 1 },
			{ 0.31, WHITE, 0.92 },
			{ 0.47, WHITE, 0.95 },
			{ 0.48, WHITE, 1 },
			{ 0.52, WHITE, 1 },
			{ 0.53, WHITE, 0.94 },
			{ 0.57, WHITE, 0.95 },
			{ 0.58, WHITE, 1 },
			{ 1, WHITE, 1 },
		})
		local rim = kit:box(7, 7, 306, 66, WHITE, 1, 8)
		kit:edge(rim, rgb(236, 240, 232), 3)
		kit:details(function()
			local rust, deep = rgb(142, 78, 34), rgb(88, 44, 20)
			for _, x in { 18, 302 } do
				-- What ran down from the screw, and the ring round it.
				local run = kit:box(x - 3, 42, 6, 27, rust)
				kit:blend(run, 90, { { 0, WHITE, 0.25 }, { 0.6, WHITE, 0.6 }, { 1, WHITE, 1 } })
				local thin = kit:box(x + 4, 42, 2, 18, deep)
				kit:blend(thin, 90, { { 0, WHITE, 0.4 }, { 1, WHITE, 1 } })
				kit:disc(x, 40, 19, rust, 0.62)
				kit:disc(x + 1, 41, 14, deep, 0.45)
				local screw = kit:disc(x, 40, 10, rgb(196, 200, 194))
				kit:edge(screw, rgb(70, 58, 44), 1)
				kit:box(x - 4, 39.2, 8, 1.6, rgb(74, 70, 62)).Rotation = if x < 160 then 38 else -64
			end
			-- Where the enamel has come off the rim.
			kit:box(52, 71, 17, 5, rust, 0.1, 2.5)
			kit:box(57, 73, 8, 2.5, deep, 0.1, 1)
			kit:box(251, 4, 12, 4, rust, 0.15, 2)
			kit:box(311, 57, 4.5, 9, rust, 0.15, 2)
			-- And what somebody's keys did.
			kit:stroke(96, 62, 128, 54, 0.9, rgb(206, 230, 216), 0.35)
			kit:stroke(104, 65, 124, 60, 0.7, rgb(206, 230, 216), 0.5)
			kit:stroke(188, 15, 214, 22, 0.8, rgb(206, 230, 216), 0.45)
			kit:box(226, 16, 1.5, 48, rgb(236, 240, 232), 0.35)
		end)
	end,
}

--[[ EVIDENCE TAG. Kraft paper with cut corners, a hole with a ring round it, and the string it hung on. Filled in on a
     typewriter. ]]
DESIGNS.CardEvidenceTag = {
	face = TYPED,
	ground = rgb(204, 166, 112),
	ink = rgb(38, 26, 14),
	asTyped = true,
	name = place(58, 27, 178, 32, 28, LEFT),
	number = place(250, 27, 56, 32, 28),
	word = place(250, 10, 56, 16, 14),
	narrow = { name = place(50, 10, 190, 60, 40, LEFT), number = place(246, 12, 66, 56, 40) },
	draw = function(kit, info)
		local paper, dark = rgb(206, 168, 114), rgb(150, 112, 68)
		kit:details(function()
			-- The string, through the hole and off to the left.
			local cord = rgb(232, 222, 198)
			kit:stroke(0, 25, 27, 40, 2, rgb(120, 96, 66))
			kit:stroke(0, 24, 27, 39, 2, cord)
			kit:stroke(0, 53, 27, 41, 2, rgb(120, 96, 66))
			kit:stroke(0, 52, 27, 40, 2, cord)
		end)
		local cut = 18
		-- The tag: the wide part, and at the left a narrower one with a cut corner over and under it.
		kit:half(12, 0, cut, 225, paper)
		kit:half(12, 80 - cut, cut, 135, paper)
		kit:box(12, cut - 0.5, cut + 1, 81 - cut * 2, paper)
		local body = kit:box(12 + cut, 0, 320 - 12 - cut, 80, WHITE)
		kit:blend(body, 90, {
			{ 0, rgb(216, 180, 126) },
			{ 0.08, rgb(209, 171, 117) },
			{ 0.9, rgb(202, 164, 109) },
			{ 1, rgb(176, 138, 86) },
		})
		-- Where it was folded once.
		local fold = kit:box(228, 0, 16, 80, WHITE)
		kit:blend(fold, 0, {
			{ 0, dark, 1 },
			{ 0.48, dark, 0.72 },
			{ 0.52, rgb(240, 212, 164), 0.4 },
			{ 1, WHITE, 1 },
		})
		local ring = kit:disc(29, 40, 17, rgb(178, 134, 82))
		kit:edge(ring, rgb(140, 100, 58), 1, 0.2)
		kit:disc(29, 40, 8, rgb(26, 20, 14))
		kit:details(function()
			kit:stroke(17, 34.5, 29, 40, 1.8, rgb(232, 222, 198))
			local red = rgb(176, 30, 26)
			kit:words("EVIDENCE", 58, 8, 98, 18, 19, TYPED, red, LEFT)
			-- The same number for the same person, and nothing else about them.
			local sum = 0
			for index = 1, #info.name do
				sum = (sum * 31 + string.byte(info.name, index)) % 9000
			end
			kit:words(
				string.format("NO. %d", 1000 + sum),
				160,
				10,
				74,
				14,
				12,
				TYPED,
				rgb(98, 70, 40),
				Enum.TextXAlignment.Right
			)
			kit:box(58, 60, 178, 1.2, rgb(98, 70, 40), 0.25)
			kit:box(58, 70, 178, 1.2, rgb(98, 70, 40), 0.6)
			kit:box(250, 60, 56, 1.2, rgb(98, 70, 40), 0.25)
			kit:box(243, 6, 1.2, 68, rgb(98, 70, 40), 0.55)
			-- Fibers in the paper, and the ring of a coffee cup.
			kit:stroke(112, 66, 121, 64, 0.8, dark, 0.3)
			kit:stroke(196, 5, 205, 7, 0.8, dark, 0.3)
			kit:stroke(284, 72, 294, 70, 0.8, dark, 0.3)
			kit:pane(238, 0, 82, 80, function()
				local cup = kit:disc(312, 74, 46, dark, 1)
				kit:edge(cup, rgb(140, 94, 48), 2.2, 0.62)
			end)
		end)
		kit:box(30, 0, 290, 1, rgb(232, 204, 156), 0.2)
	end,
}

--[[ LICENSE PLATE. Pale blue into white, an orange evening along the foot, dark blue letters pressed out of the metal,
     and the level on the little sticker. No state has this one. ]]
DESIGNS.CardLicensePlate = {
	face = OSWALD_BOLD,
	ground = rgb(214, 230, 240),
	ink = rgb(22, 38, 92),
	shadow = { color = rgb(255, 255, 255), x = -1.1, y = -1.1 },
	count = rgb(255, 250, 238),
	wordInk = rgb(255, 232, 206),
	name = place(20, 13, 212, 52, 42, LEFT),
	number = place(249, 32, 50, 28, 27),
	word = place(249, 19, 50, 15, 14),
	narrow = { name = place(16, 10, 220, 58, 50, LEFT), number = place(246, 14, 60, 52, 40) },
	draw = function(kit)
		local plate = kit:box(0, 0, 320, 80, WHITE, 0, 13)
		kit:blend(plate, 90, {
			{ 0, rgb(150, 192, 224) },
			{ 0.34, rgb(206, 226, 240) },
			{ 0.66, rgb(246, 248, 246) },
			{ 0.8, rgb(252, 214, 160) },
			{ 0.93, rgb(240, 142, 62) },
			{ 1, rgb(206, 102, 44) },
		})
		kit:edge(plate, rgb(92, 104, 118), 1.5)
		kit:details(function()
			-- Hills along the evening.
			kit:pane(6, 58, 308, 16, function()
				kit:disc(70, 100, 74, rgb(120, 90, 112), 0.35)
				kit:disc(150, 118, 106, rgb(120, 90, 112), 0.35)
				kit:disc(232, 106, 84, rgb(120, 90, 112), 0.35)
				kit:disc(300, 98, 68, rgb(120, 90, 112), 0.35)
			end)
		end)
		-- The rim pressed into it: a light line and a dark one beside it.
		local rim = kit:box(5.5, 5.5, 309, 69, WHITE, 1, 9)
		kit:edge(rim, rgb(44, 66, 122), 1.6, 0.25)
		kit:details(function()
			local lit = kit:box(7.5, 7.5, 305, 65, WHITE, 1, 8)
			kit:edge(lit, WHITE, 1, 0.45)
			for _, x in { 122, 198 } do
				kit:disc(x + 0.8, 9.2, 9, rgb(64, 74, 92), 0.55)
				local bolt = kit:disc(x, 8, 8.5, rgb(202, 206, 208))
				kit:edge(bolt, rgb(96, 102, 110), 1)
				kit:disc(x, 8, 3.6, rgb(112, 118, 124))
			end
		end)
		-- The sticker.
		local sticker = kit:box(246, 16, 56, 48, rgb(190, 66, 24), 0, 5)
		kit:edge(sticker, rgb(255, 244, 226), 1.2, 0.1)
	end,
}

--[[ MOVIE TICKET. Red and cream, torn off a roll at both ends, ADMIT ONE down the stub. ]]
DESIGNS.CardMovieTicket = {
	face = OSWALD_BOLD,
	ground = rgb(240, 222, 184),
	ink = rgb(132, 22, 20),
	count = rgb(248, 232, 198),
	wordInk = rgb(248, 214, 176),
	name = place(66, 20, 164, 40, 34),
	number = place(249, 30, 52, 36, 34),
	word = place(249, 15, 52, 16, 15),
	narrow = { name = place(24, 11, 214, 58, 46), number = place(250, 14, 54, 52, 40) },
	draw = function(kit)
		local red = rgb(172, 34, 30)
		-- The teeth it was torn along: half circles on both ends.
		for index = 0, 7 do
			kit:disc(5, 5 + index * 10, 10, red)
			kit:disc(315, 5 + index * 10, 10, red)
		end
		local body = kit:box(5, 0, 310, 80, WHITE)
		kit:blend(body, 90, {
			{ 0, rgb(192, 44, 38) },
			{ 0.5, red },
			{ 1, rgb(138, 22, 22) },
		})
		local cream =
			kit:box(if kit.narrow then 18 else 58, 8, if kit.narrow then 226 else 180, 64, WHITE, 0, 4)
		kit:blend(cream, 90, { { 0, rgb(250, 236, 204) }, { 1, rgb(234, 214, 172) } })
		kit:details(function()
			local line = kit:box(62, 12, 172, 56, WHITE, 1, 2)
			kit:edge(line, red, 1, 0.3)
			-- What is printed over and under the name.
			kit:printed(
				kit:words("NOW SHOWING  ·  EVERY NIGHT", 66, 13, 164, 9, 9.5, ROBOTO, rgb(150, 60, 44))
			)
			kit:printed(
				kit:words("NO REFUNDS  ·  KEEP THIS HALF", 66, 56, 164, 9, 8.5, ROBOTO, rgb(150, 60, 44))
			)
			local stub = kit:words("ADMIT ONE", -7, 32, 78, 16, 17, OSWALD_BOLD, rgb(248, 226, 188))
			stub.Rotation = -90
			-- The two lines it is torn along by whoever stands at the door.
			for _, x in { 50, 244 } do
				for index = 0, 9 do
					kit:disc(x, 4 + index * 8, 2.6, rgb(84, 10, 12))
				end
			end
			kit:box(14, 8, 1, 64, rgb(248, 226, 188), 0.55)
			kit:box(42.5, 8, 1, 64, rgb(248, 226, 188), 0.55)
			kit:box(306, 8, 1, 64, rgb(248, 226, 188), 0.55)
		end)
	end,
}

--[[ WARNING TAPE. Yellow and black, and what it says is said along the foot of the name. ]]
DESIGNS.CardWarningTape = {
	face = OSWALD_BOLD,
	ground = rgb(24, 22, 18),
	ink = rgb(252, 206, 38),
	count = rgb(24, 20, 12),
	countFace = OSWALD_BOLD,
	wordInk = rgb(48, 38, 14),
	name = place(14, 15, 222, 36, 34, LEFT),
	number = place(250, 26, 56, 26, 28),
	word = place(250, 14, 56, 14, 14),
	narrow = { name = place(14, 16, 226, 48, 46, LEFT), number = place(248, 17, 62, 46, 40) },
	draw = function(kit)
		local yellow, black = rgb(248, 198, 26), rgb(22, 20, 16)
		kit:box(0, 0, 320, 80, black)
		kit:stripes(0, 0, 320, 13, black, yellow, 19)
		kit:stripes(0, 67, 320, 13, black, yellow, 19)
		kit:box(0, 13, 320, 1.4, yellow)
		kit:box(0, 65.6, 320, 1.4, yellow)
		local tab = kit:box(246, 14, 74, 52, WHITE)
		kit:blend(tab, 90, { { 0, rgb(255, 214, 60) }, { 1, rgb(232, 176, 14) } })
		kit:details(function()
			local strip = kit:box(0, 52, 246, 13.6, yellow)
			kit:blend(strip, 90, { { 0, WHITE }, { 1, rgb(226, 220, 210) } })
			local said = "DO NOT CROSS"
			for index = 0, 2 do
				kit:words(said, index * 82, 52, 82, 14, 12.5, OSWALD_BOLD, black)
			end
			kit:box(250, 53.5, 56, 1, black, 0.5)
			kit:printed(kit:words("KEEP OUT", 250, 52, 56, 13, 9.5, OSWALD_BOLD, black))
			-- It has been stretched and stuck down again: two creases, and the light on the plastic.
			kit:stroke(150, 14, 144, 66, 1, rgb(120, 104, 60), 0.55)
			kit:stroke(152, 14, 146, 66, 0.8, WHITE, 0.82)
			local shine = kit:box(0, 0, 320, 80, WHITE)
			kit:blend(shine, 24, {
				{ 0, WHITE, 1 },
				{ 0.6, WHITE, 1 },
				{ 0.66, WHITE, 0.88 },
				{ 0.72, WHITE, 1 },
				{ 1, WHITE, 1 },
			})
		end)
	end,
}

--[[ NEON SIGN. A brick wall at night, a tube bent round it, and the name in glass letters, one of which has a bad
     contact. A worn color is the color of the gas. ]]
DESIGNS.CardNeon = {
	face = OSWALD_THIN,
	ground = rgb(24, 16, 30),
	ink = rgb(255, 96, 170),
	neon = true,
	count = rgb(150, 244, 250),
	wordInk = rgb(110, 214, 226),
	name = place(24, 13, 204, 54, 38, LEFT),
	number = place(244, 30, 54, 34, 31),
	word = place(244, 16, 54, 15, 14),
	narrow = { name = place(20, 10, 210, 60, 46, LEFT), number = place(240, 12, 62, 56, 42) },
	draw = function(kit)
		local wall = kit:box(0, 0, 320, 80, WHITE, 0, 10)
		kit:blend(wall, 0, { { 0, rgb(34, 18, 40) }, { 0.7, rgb(22, 16, 32) }, { 1, rgb(12, 26, 36) } })
		kit:edge(wall, rgb(74, 58, 88), 1.2, 0.2)
		kit:details(function()
			-- The wall it hangs on: five courses of brick.
			local joint = rgb(8, 6, 12)
			for row = 0, 4 do
				if row > 0 then
					kit:box(3, row * 16 - 0.6, 314, 1.2, joint, 0.35)
				end
				for index = 0, 6 do
					local x = index * 48 + (if row % 2 == 0 then 24 else 46)
					if x < 314 then
						kit:box(x, row * 16 + 1, 1.2, 14.5, joint, 0.35)
					end
				end
			end
		end)
		-- The light the tube throws on the wall, then the tube: a wide faint line, a narrower one, and the gas.
		local tube = rgb(64, 214, 232)
		for _, line in { { 9, 0.93 }, { 6.5, 0.88 }, { 4, 0.74 }, { 1.8, 0 } } do
			local frame = kit:box(10, 10, 300, 60, tube, 1, 12)
			kit:edge(frame, if line[2] == 0 then rgb(150, 244, 250) else tube, line[1], line[2])
		end
		kit:details(function()
			for _, line in { { 5, 0.75 }, { 1.8, 0 } } do
				kit:box(236 - line[1] / 2, 20, line[1], 40, tube, line[2], line[1] / 2)
			end
			-- Where the glass is held, and where the wire goes in.
			local iron = rgb(38, 32, 44)
			for _, x in { 70, 160, 262 } do
				kit:edge(kit:box(x, 6, 7, 8, iron, 0, 1.5), rgb(92, 82, 104), 0.8, 0.3)
			end
			for _, x in { 112, 214 } do
				kit:edge(kit:box(x, 66, 7, 8, iron, 0, 1.5), rgb(92, 82, 104), 0.8, 0.3)
			end
			kit:box(168, 66, 22, 8, rgb(22, 16, 30))
			kit:box(166, 67, 5, 6, rgb(16, 14, 20), 0, 1.5)
			kit:box(187, 67, 5, 6, rgb(16, 14, 20), 0, 1.5)
			kit:stroke(169, 72, 172, 80, 1.6, rgb(12, 10, 16))
			kit:stroke(189, 72, 186, 80, 1.6, rgb(12, 10, 16))
		end)
	end,
}

--[[ NEW MORNING. The night is over at the left, and at the right the sun is coming up behind the town, with the level
     in it. The only light card of the game that is about the light. ]]
DESIGNS.CardNewMorning = {
	face = OSWALD,
	ground = rgb(62, 48, 92),
	ink = rgb(255, 238, 208),
	count = rgb(112, 38, 24),
	countFace = OSWALD_BOLD,
	wordInk = rgb(140, 58, 30),
	halo = { color = rgb(20, 18, 48), weight = 1.4, clear = 0.45 },
	name = place(20, 8, 202, 46, 36, LEFT),
	number = place(244, 26, 54, 32, 30),
	word = place(244, 14, 54, 14, 13),
	narrow = { name = place(16, 10, 212, 58, 46, LEFT), number = place(240, 14, 62, 50, 40) },
	draw = function(kit)
		local sky = kit:box(0, 0, 320, 80, WHITE, 0, 10)
		kit:blend(sky, 14, {
			{ 0, rgb(12, 18, 50) },
			{ 0.34, rgb(38, 36, 84) },
			{ 0.56, rgb(96, 58, 104) },
			{ 0.72, rgb(196, 98, 96) },
			{ 0.86, rgb(248, 164, 92) },
			{ 1, rgb(255, 216, 142) },
		})
		kit:edge(sky, rgb(10, 14, 36), 1.2)
		-- The sun and the light round it.
		kit:pane(140, 2, 178, 76, function()
			kit:disc(271, 40, 124, rgb(255, 214, 130), 0.92)
			kit:disc(271, 40, 104, rgb(255, 216, 134), 0.87)
			kit:disc(271, 40, 86, rgb(255, 220, 140), 0.78)
			kit:disc(271, 40, 68, rgb(255, 232, 164), 0)
		end)
		kit:details(function()
			for _, star in
				{
					{ 14, 11, 1.8 },
					{ 38, 7, 1.3 },
					{ 63, 13, 1.2 },
					{ 92, 6, 1.7 },
					{ 121, 10, 1.1 },
					{ 27, 22, 1.1 },
					{ 150, 6, 1.2 },
				}
			do
				kit:disc(star[1], star[2], star[3], rgb(236, 236, 255), 0.15)
			end
			-- Two thin clouds with the light on their undersides.
			kit:box(166, 7, 56, 2.4, rgb(255, 178, 140), 0.45, 1.2)
			kit:box(184, 11, 42, 1.8, rgb(255, 196, 150), 0.5, 0.9)
			kit:box(206, 58, 38, 2, rgb(255, 228, 186), 0.5, 1)
			-- The town under it, still dark, with somebody awake here and there.
			local town = rgb(26, 18, 42)
			for _, house in
				{
					{ 16, 60, 22 },
					{ 36, 65, 26 },
					{ 60, 54, 16 },
					{ 74, 62, 30 },
					{ 102, 57, 18 },
					{ 118, 66, 26 },
					{ 142, 58, 14 },
					{ 154, 63, 34 },
					{ 186, 56, 16 },
					{ 200, 66, 24 },
					{ 222, 61, 18 },
					{ 238, 68, 30 },
					{ 266, 64, 16 },
					{ 280, 69, 24 },
				}
			do
				kit:box(house[1], house[2], house[3], 79 - house[2], town)
			end
			kit:box(8, 72, 304, 7, town)
			kit:box(66.5, 46, 1.4, 9, town)
			kit:box(193, 48, 1.4, 9, town)
			windows(kit, {
				{ 21, 64 },
				{ 29, 69 },
				{ 64, 59 },
				{ 82, 67 },
				{ 107, 62 },
				{ 162, 68 },
				{ 176, 68 },
				{ 190, 61 },
			}, 2.6, 3, rgb(255, 196, 104))
		end)
	end,
}

-- The frame of a card that shows a place, and the picture in it, cut off at the frame.
local function picture(kit: any, border: Color3, line: Color3, sky: { { any } }, turn: number, fn: () -> ())
	local mount = kit:box(0, 0, 320, 80, border, 0, 9)
	kit:edge(mount, line, 1.2, 0.25)
	local scene = kit:box(4, 4, 312, 72, WHITE, 0, 5)
	kit:blend(scene, turn, sky)
	kit:pane(4, 4, 312, 72, fn)
end

-- The level on a dark plate of its own, for a card whose picture is in the way.
local function levelPlate(kit: any, back: Color3, line: Color3)
	local plate = kit:box(250, 11, 56, 48, back, 0.12, 6)
	kit:edge(plate, line, 1.3, 0.1)
end

local PICTURED = {
	name = place(16, 8, 222, 42, 35, LEFT),
	number = place(252, 25, 52, 32, 29),
	word = place(252, 12, 52, 15, 14),
	narrow = { name = place(16, 10, 218, 58, 46, LEFT), number = place(251, 13, 54, 44, 38) },
}

--[[ ZOMBIEVILLE. The simple town of the map: houses out of a few blocks, trees out of three, under a gray evening. ]]
DESIGNS.CardZombieville = {
	face = OSWALD,
	ground = rgb(74, 92, 92),
	ink = rgb(242, 246, 230),
	count = rgb(196, 224, 128),
	wordInk = rgb(200, 210, 190),
	halo = { color = rgb(14, 20, 18), weight = 1.4, clear = 0.35 },
	name = place(16, 8, 200, 42, 35, LEFT),
	number = PICTURED.number,
	word = PICTURED.word,
	narrow = PICTURED.narrow,
	draw = function(kit)
		picture(
			kit,
			rgb(28, 40, 26),
			rgb(98, 124, 74),
			{ { 0, rgb(38, 56, 66) }, { 0.5, rgb(78, 104, 104) }, { 1, rgb(182, 184, 128) } },
			90,
			function()
				kit:box(4, 67, 312, 9, rgb(84, 126, 56))
				kit:box(4, 72, 312, 4, rgb(60, 94, 42))
				kit:details(function()
					-- The moon is up already.
					kit:disc(233, 18, 24, rgb(226, 232, 200), 0.86)
					kit:disc(233, 18, 15, rgb(236, 240, 214), 0.12)
					kit:disc(230, 15.5, 3.6, rgb(196, 204, 176), 0.3)
					kit:disc(236, 21.5, 2.8, rgb(196, 204, 176), 0.3)
					local function tree(x: number, foot: number, k: number)
						kit:box(x - 1.6 * k, foot - 9 * k, 3.2 * k, 9 * k, rgb(86, 62, 38))
						kit:box(x - 6.5 * k, foot - 17 * k, 13 * k, 10 * k, rgb(58, 112, 46))
						kit:box(x - 4.4 * k, foot - 23 * k, 8.8 * k, 7 * k, rgb(88, 150, 62))
					end
					local function house(
						x: number,
						w: number,
						h: number,
						wall: Color3,
						roof: Color3,
						lit: boolean
					)
						local top = 68 - h
						kit:box(x, top, w, h, wall)
						kit:box(x + w * 0.72, top, w * 0.28, h, BLACK, 0.78)
						-- A roof out of three blocks, each narrower than the one under it.
						kit:box(x - 2.5, top - 3, w + 5, 3.4, roof)
						kit:box(x + 1.5, top - 6, w - 3, 3.2, roof)
						kit:box(x + 5.5, top - 9, w - 11, 3.2, roof)
						local glass = if lit then rgb(255, 212, 112) else rgb(42, 50, 52)
						kit:box(x + 3, top + 4, 4.5, 4.5, glass)
						kit:box(x + w - 8, top + 4, 4.5, 4.5, glass)
						kit:box(x + w / 2 - 2.2, 68 - 7.5, 4.4, 7.5, rgb(64, 42, 30))
					end
					-- Hills behind, and what stands in the street.
					kit:box(4, 58, 120, 10, rgb(74, 98, 74), 0.35)
					kit:box(160, 55, 156, 13, rgb(74, 98, 74), 0.35)
					tree(18, 69, 0.95)
					house(30, 27, 15, rgb(178, 84, 60), rgb(86, 82, 82), true)
					tree(70, 70, 0.8)
					house(82, 24, 13, rgb(206, 184, 132), rgb(128, 56, 44), false)
					house(120, 30, 16, rgb(100, 130, 154), rgb(58, 62, 70), true)
					tree(162, 70, 1)
					house(176, 26, 13, rgb(204, 148, 72), rgb(88, 62, 48), false)
					tree(214, 69, 0.75)
					tree(228, 70, 1)
					kit:box(238, 63, 4, 5, rgb(150, 34, 30))
				end)
				levelPlate(kit, rgb(20, 28, 20), rgb(130, 160, 88))
				kit:details(function()
					local mist = kit:box(4, 48, 312, 26, rgb(190, 200, 170))
					kit:blend(mist, 90, { { 0, WHITE, 1 }, { 0.7, WHITE, 0.86 }, { 1, WHITE, 1 } })
				end)
			end
		)
	end,
}

--[[ CLINTON. Main street as the sun goes: the stores with their false fronts, the church, the water tower, and the
     lamps just on. ]]
DESIGNS.CardClinton = {
	face = OSWALD,
	ground = rgb(86, 50, 82),
	ink = rgb(255, 232, 204),
	count = rgb(255, 196, 112),
	wordInk = rgb(232, 184, 160),
	halo = { color = rgb(30, 14, 32), weight = 1.4, clear = 0.35 },
	name = PICTURED.name,
	number = PICTURED.number,
	word = PICTURED.word,
	narrow = PICTURED.narrow,
	draw = function(kit)
		picture(
			kit,
			rgb(238, 224, 196),
			rgb(120, 84, 66),
			{
				{ 0, rgb(44, 32, 68) },
				{ 0.42, rgb(94, 52, 84) },
				{ 0.7, rgb(186, 88, 74) },
				{ 1, rgb(246, 166, 88) },
			},
			90,
			function()
				local night = rgb(34, 20, 36)
				kit:box(4, 70, 312, 6, night)
				kit:details(function()
					local far = rgb(92, 50, 70)
					kit:box(4, 60, 312, 11, far, 0.35)
					-- The water tower: a tank on legs, over the roofs.
					kit:box(209, 40, 20, 12, night, 0, 3)
					kit:half(209, 30.6, 10, 225, night)
					kit:half(219, 30.6, 10, 315, night)
					for _, x in { 211, 218, 225.5 } do
						kit:box(x, 51, 1.6, 20, night)
					end
					kit:stroke(212, 54, 226, 64, 0.8, night)
					kit:stroke(226, 54, 212, 64, 0.8, night)
					-- The church.
					kit:box(26, 58, 24, 13, night)
					kit:half(26, 46.4, 12, 225, night)
					kit:half(38, 46.4, 12, 315, night)
					kit:box(17, 50, 10, 21, night)
					kit:half(17, 45.4, 5, 225, night)
					kit:half(22, 45.4, 5, 315, night)
					kit:box(21.4, 38, 1.2, 9, night)
					-- The stores: { left, top, width, how far the front goes up in the middle }.
					for _, store in
						{
							{ 56, 57, 24, 3 },
							{ 81, 54, 20, 0 },
							{ 102, 58, 26, 4 },
							{ 129, 55, 18, 0 },
							{ 148, 57, 28, 3 },
							{ 177, 53, 22, 0 },
							{ 232, 56, 24, 3 },
							{ 257, 59, 22, 0 },
							{ 280, 55, 30, 4 },
						}
					do
						local x, top, w, up = store[1], store[2], store[3], store[4]
						kit:box(x, top, w, 71 - top, night)
						kit:box(x - 0.8, top, w + 1.6, 1.4, rgb(92, 56, 66))
						if up > 0 then
							kit:box(x + w * 0.25, top - up, w * 0.5, up + 1, night)
						end
						-- The window under the awning.
						kit:box(x + 3, 64, w - 6, 5, rgb(255, 190, 96), if up > 0 then 0 else 0.55)
						kit:box(x + 2, 62, w - 4, 2, rgb(150, 58, 52))
					end
					windows(
						kit,
						{ { 86, 57.5 }, { 93, 57.5 }, { 133, 58 }, { 182, 56.5 }, { 191, 56.5 } },
						3,
						3.4,
						rgb(255, 208, 120)
					)
					kit:box(37, 61, 2.4, 6, rgb(255, 196, 104))
					-- Two lamps, and what they light.
					for _, x in { 90, 168 } do
						kit:disc(x, 60, 15, rgb(255, 206, 120), 0.78)
						kit:disc(x, 60, 4, rgb(255, 238, 190))
						kit:box(x - 0.6, 61, 1.2, 11, rgb(18, 12, 20))
					end
				end)
				levelPlate(kit, rgb(38, 22, 38), rgb(238, 164, 92))
			end
		)
	end,
}

--[[ CROSSROADS. The old level as everybody remembers it: two towers of bright bricks with their battlements, a bridge
     between them, a green ground with studs on it, and a blue sky. ]]
DESIGNS.CardCrossroads = {
	face = ROBOTO,
	ground = rgb(48, 100, 158),
	ink = rgb(255, 255, 255),
	count = rgb(255, 214, 60),
	wordInk = rgb(224, 236, 248),
	halo = { color = rgb(8, 24, 52), weight = 1.6, clear = 0.25 },
	name = PICTURED.name,
	number = PICTURED.number,
	word = PICTURED.word,
	narrow = PICTURED.narrow,
	draw = function(kit)
		picture(
			kit,
			rgb(28, 30, 34),
			rgb(120, 126, 134),
			{ { 0, rgb(28, 74, 134) }, { 0.6, rgb(64, 124, 184) }, { 1, rgb(150, 198, 226) } },
			90,
			function()
				local green = rgb(70, 146, 66)
				kit:box(4, 68, 312, 8, green)
				kit:box(4, 72, 312, 4, rgb(48, 112, 48))
				kit:details(function()
					for index = 0, 25 do
						kit:box(8 + index * 12, 66.4, 6, 1.8, rgb(92, 170, 86))
					end
					local red, yellow, blue = rgb(204, 44, 32), rgb(246, 206, 46), rgb(24, 98, 184)
					local function tower(x: number, top: number, w: number, color: Color3, trim: Color3)
						kit:box(x, top, w, 68 - top, color)
						kit:box(x + w * 0.7, top, w * 0.3, 68 - top, BLACK, 0.8)
						-- Battlements, and the courses of the bricks.
						local tooth = w / 5
						for index = 0, 2 do
							kit:box(x + index * 2 * tooth, top - 4, tooth, 4.4, color)
						end
						kit:box(x - 1, top + 3, w + 2, 2, trim)
						for y = top + 9, 64, 5 do
							kit:box(x, y, w, 0.8, BLACK, 0.72)
						end
						kit:box(x + w / 2 - 2.4, 59, 4.8, 9, rgb(22, 22, 28))
						kit:box(x + w / 2 - 1.4, top + 8, 2.8, 5, rgb(22, 22, 28))
					end
					-- The bridge, on its posts.
					kit:box(58, 54.5, 96, 3, rgb(156, 106, 62))
					kit:box(58, 51.4, 96, 1, rgb(112, 74, 42))
					for x = 66, 150, 14 do
						kit:box(x, 51.4, 1.2, 4, rgb(112, 74, 42))
					end
					kit:box(102, 57, 3, 11, rgb(128, 86, 50))
					tower(32, 48, 28, red, yellow)
					tower(152, 45, 28, blue, rgb(240, 240, 240))
					-- What lies about on it: a ramp, a wall, a block somebody left.
					for index = 0, 4 do
						kit:box(190 + index * 6, 65 - index * 2.6, 6.4, 3 + index * 2.6, yellow)
					end
					kit:box(221, 54.6, 16, 14, yellow)
					kit:box(221, 54.6, 16, 1.6, rgb(255, 232, 130))
					kit:box(10, 60, 12, 8, rgb(240, 126, 32))
					kit:box(12, 58.6, 3.4, 1.6, rgb(255, 162, 76))
					kit:box(17, 58.6, 3.4, 1.6, rgb(255, 162, 76))
					kit:box(76, 62, 10, 6, rgb(164, 168, 172))
					kit:box(262, 62, 13, 6, red)
					kit:box(278, 59, 9, 9, rgb(164, 168, 172))
					kit:box(292, 63, 16, 5, blue)
				end)
				levelPlate(kit, rgb(14, 34, 66), rgb(255, 214, 60))
			end
		)
	end,
}

--[[ THE BACKROOMS. Yellow wallpaper that never ends, a damp carpet, and one of the lights in the ceiling is going. ]]
DESIGNS.CardBackrooms = {
	face = TYPED,
	ground = rgb(196, 176, 92),
	ink = rgb(54, 40, 12),
	asTyped = true,
	count = rgb(250, 236, 168),
	wordInk = rgb(222, 202, 128),
	name = place(18, 21, 214, 40, 33, LEFT),
	number = place(252, 40, 52, 25, 22),
	word = place(252, 25, 52, 13, 11.5),
	narrow = { name = place(16, 14, 220, 54, 44, LEFT), number = place(250, 18, 56, 46, 38) },
	draw = function(kit)
		local mount = kit:box(0, 0, 320, 80, rgb(94, 78, 34), 0, 7)
		kit:edge(mount, rgb(58, 46, 18), 1)
		local wall = kit:box(3, 3, 314, 74, WHITE, 0, 4)
		kit:blend(wall, 0, {
			{ 0, rgb(182, 162, 82) },
			{ 0.42, rgb(202, 182, 98) },
			{ 0.62, rgb(216, 198, 116) },
			{ 1, rgb(176, 154, 76) },
		})
		kit:details(function()
			-- The pattern of the paper: broad stripes, and a small mark in every other one.
			for index = 0, 12 do
				kit:box(14 + index * 24, 15, 9, 54, rgb(172, 150, 70), 0.72)
			end
			for index = 0, 12 do
				for row = 0, 2 do
					local mark = kit:box(17 + index * 24, 22 + row * 17, 3, 3, rgb(140, 118, 48), 0.6)
					mark.Rotation = 45
				end
			end
			-- Where the damp has come up from the floor.
			local damp = kit:box(136, 44, 52, 22, rgb(112, 84, 28), 0, 10)
			kit:blend(damp, 90, { { 0, WHITE, 1 }, { 1, WHITE, 0.62 } })
		end)
		-- The ceiling and the carpet.
		local ceiling = kit:box(3, 3, 314, 13, WHITE)
		kit:blend(ceiling, 0, {
			{ 0, rgb(150, 138, 92) },
			{ 0.55, rgb(212, 204, 164) },
			{ 1, rgb(140, 128, 82) },
		})
		kit:box(3, 15, 314, 1.4, rgb(110, 92, 40), 0.3)
		kit:box(3, 66, 314, 2.4, rgb(150, 128, 58))
		kit:box(3, 68.4, 314, 8.6, rgb(118, 96, 46))
		kit:details(function()
			for index = 0, 10 do
				kit:box(20 + index * 28, 3, 1, 12.5, rgb(120, 106, 62), 0.35)
			end
			kit:box(3, 9, 314, 0.9, rgb(120, 106, 62), 0.5)
			-- Three lights: one dead, one failing, one that throws everything there is.
			kit:box(24, 5, 40, 7, rgb(126, 118, 84), 0, 1)
			local failing = kit:box(104, 5, 40, 7, rgb(214, 206, 158), 0, 1)
			kit:edge(failing, rgb(120, 106, 62), 0.8, 0.4)
			-- Four panes of light, each wider than the one before it: it has no edge that way.
			for index = 0, 3 do
				local beam = kit:box(182 - index * 11, 12.5, 52 + index * 22, 55, rgb(255, 250, 206))
				kit:blend(beam, 90, { { 0, WHITE, 0.72 }, { 1, WHITE, 1 } })
			end
			local lit = kit:box(180, 4.5, 56, 8, rgb(255, 253, 232), 0, 1)
			kit:edge(lit, rgb(255, 248, 200), 2.4, 0.5)
			-- The carpet has been wet.
			for _, spot in { { 40, 70, 34 }, { 120, 72, 46 }, { 214, 70, 30 } } do
				kit:box(spot[1], spot[2], spot[3], 4, rgb(78, 62, 26), 0.6, 2)
			end
		end)
		-- And at the right it goes on: another room, and a darker one behind that.
		kit:box(250, 21, 56, 47.4, rgb(98, 82, 38))
		kit:box(253, 24, 50, 44.4, rgb(66, 54, 24))
		local deep = kit:box(253, 24, 50, 44.4, rgb(24, 18, 8))
		kit:blend(deep, 90, { { 0, WHITE, 0.55 }, { 1, WHITE, 0 } })
	end,
}

--[[ ALPHA. Black steel with an A stamped into it, for whoever was here before it was finished. ]]
DESIGNS.CardAlpha = {
	face = OSWALD_BOLD,
	ground = rgb(50, 53, 59),
	ink = rgb(222, 228, 236),
	shadow = { color = rgb(8, 9, 11), x = 0, y = 1.4, clear = 0.1 },
	count = rgb(255, 160, 72),
	wordInk = rgb(156, 164, 174),
	name = place(82, 11, 160, 44, 35, LEFT),
	number = place(253, 31, 50, 32, 30),
	word = place(253, 16, 50, 15, 14),
	narrow = { name = place(62, 10, 178, 60, 44, LEFT), number = place(246, 14, 62, 52, 40) },
	draw = function(kit)
		local plate = kit:box(0, 0, 320, 80, WHITE, 0, 8)
		-- Brushed from end to end: the light lies on it in bands.
		kit:blend(plate, 8, {
			{ 0, rgb(28, 30, 34) },
			{ 0.16, rgb(52, 55, 61) },
			{ 0.3, rgb(34, 36, 41) },
			{ 0.52, rgb(50, 53, 59) },
			{ 0.7, rgb(32, 34, 39) },
			{ 0.86, rgb(48, 51, 57) },
			{ 1, rgb(24, 26, 30) },
		})
		kit:edge(plate, rgb(12, 13, 15), 1.5)
		local lit = kit:box(2.4, 2.4, 315.2, 75.2, WHITE, 1, 6)
		kit:edge(lit, rgb(120, 126, 136), 1, 0.45)
		kit:details(function()
			-- The marks of the brush.
			for index, y in { 9, 15, 22, 34, 47, 58, 64, 71 } do
				local x = 78 + (index * 47) % 60
				kit:box(x, y, 90 + (index * 31) % 70, 0.7, if index % 2 == 0 then WHITE else BLACK, 0.9)
			end
		end)
		local across = if kit.narrow then 50 else 58
		local x = if kit.narrow then 32 else 41
		-- The stamp: pressed in, so its upper edge is dark and its lower one catches the light.
		kit:disc(x, 41.4, across, rgb(132, 138, 148), 0.35)
		kit:disc(x, 40, across, rgb(18, 19, 22))
		local ring = kit:disc(x, 40, across - 9, rgb(34, 36, 41))
		kit:edge(ring, rgb(255, 140, 48), 1.8, 0.1)
		kit:words("A", x - 25, 17.6, 50, 48, if kit.narrow then 38 else 44, OSWALD_BOLD, rgb(122, 128, 138))
		kit:words("A", x - 25, 16, 50, 48, if kit.narrow then 38 else 44, OSWALD_BOLD, rgb(236, 240, 246))
		kit:details(function()
			for _, spot in { { 8.5, 8.5 }, { 311.5, 8.5 }, { 8.5, 71.5 }, { 311.5, 71.5 } } do
				kit:disc(spot[1], spot[2] + 0.8, 6.4, rgb(8, 9, 11))
				kit:disc(spot[1], spot[2], 5.6, rgb(116, 122, 132))
				kit:disc(spot[1] - 0.8, spot[2] - 0.9, 2, rgb(206, 212, 222))
			end
			kit:box(82, 56, 160, 1, rgb(8, 9, 11), 0.2)
			kit:box(82, 57, 160, 1, rgb(128, 134, 144), 0.6)
			kit:printed(
				kit:words(
					"A L P H A   ·   H E R E   F I R S T",
					82,
					59,
					160,
					12,
					10.5,
					OSWALD,
					rgb(150, 158, 168),
					LEFT
				)
			)
			local frame = kit:box(251, 13, 54, 54, BLACK, 0.55, 5)
			kit:edge(frame, rgb(104, 110, 120), 1.2, 0.2)
		end)
	end,
}

-- ── the four of THE LONG NIGHT ──────────────────────────────────────────────

--[[ A drop that has run down a pane: the wet line it left, the drop at the end of it, and the light in that. ]]
local function ran(kit: any, x: number, from: number, to: number, w: number)
	local trail = kit:box(x - w * 0.3, from, w * 0.6, to - from, rgb(168, 198, 232))
	kit:blend(trail, 90, { { 0, WHITE, 1 }, { 0.35, WHITE, 0.88 }, { 1, WHITE, 0.62 } })
	local drop = kit:box(x - w / 2, to - w * 0.5, w, w * 1.45, WHITE, 0, w)
	kit:blend(
		drop,
		90,
		{ { 0, rgb(70, 98, 138), 0.25 }, { 0.55, rgb(120, 154, 194), 0.1 }, { 1, rgb(226, 240, 255) } }
	)
end

--[[ RAINY WINDOW. Looked out of at night, from a room with the light off: rain on the panes, some of it running, and far
     behind it, soft with the wet, one house where somebody is up. ]]
DESIGNS.CardRainyWindow = {
	face = OSWALD,
	ground = rgb(30, 45, 74),
	ink = rgb(228, 238, 250),
	count = rgb(255, 208, 134),
	wordInk = rgb(178, 196, 222),
	halo = { color = rgb(8, 14, 30), weight = 1.4, clear = 0.4 },
	name = place(20, 9, 214, 42, 35, LEFT),
	number = place(256, 27, 50, 32, 30),
	word = place(256, 13, 50, 15, 14),
	narrow = { name = place(16, 9, 222, 58, 46, LEFT), number = place(253, 13, 56, 50, 40) },
	draw = function(kit)
		local frame = kit:box(0, 0, 320, 80, WHITE, 0, 6)
		kit:blend(frame, 90, { { 0, rgb(52, 44, 40) }, { 0.86, rgb(38, 32, 30) }, { 1, rgb(24, 20, 20) } })
		kit:edge(frame, rgb(18, 15, 15), 1.2)
		-- Two panes, with the bar of the sash between them.
		local night = {
			{ 0, rgb(14, 22, 44) },
			{ 0.55, rgb(26, 42, 72) },
			{ 1, rgb(46, 66, 96) },
		}
		kit:blend(kit:box(7, 5, 236, 66, WHITE, 0, 2), 90, night)
		kit:blend(kit:box(251, 5, 62, 66, WHITE, 0, 2), 90, night)
		kit:details(function()
			kit:pane(7, 5, 236, 66, function()
				-- The street out there. The nearer a light is, the larger the wet makes it.
				kit:disc(116, 58, 15, rgb(120, 170, 214), 0.86)
				kit:disc(137, 54, 9, rgb(236, 120, 92), 0.78)
				kit:disc(70, 60, 21, rgb(255, 196, 116), 0.88)
				kit:disc(70, 60, 11, rgb(255, 210, 140), 0.76)
				-- The house, and who is up in it.
				local dark = rgb(15, 21, 38)
				kit:box(166, 47, 44, 26, dark, 0.1)
				kit:half(162, 34, 13.5, 225, dark, 0.1)
				kit:box(175, 34, 26, 13.5, dark, 0.1)
				kit:half(200.5, 34, 13.5, 315, dark, 0.1)
				kit:box(196, 28, 5, 9, dark, 0.1)
				kit:disc(180, 57, 42, rgb(255, 180, 86), 0.84)
				kit:disc(180, 57, 26, rgb(255, 190, 98), 0.72)
				kit:box(174, 51, 12, 13, rgb(255, 214, 134), 0, 1.5)
				kit:box(179.4, 51, 1.2, 13, rgb(120, 74, 40), 0.35)
				kit:box(174, 56.6, 12, 1.1, rgb(120, 74, 40), 0.35)
				-- The wet on the inside, from the sill up.
				local mist = kit:box(7, 40, 236, 31, rgb(180, 204, 232))
				kit:blend(mist, 90, { { 0, WHITE, 1 }, { 1, WHITE, 0.82 } })
				ran(kit, 38, 5, 57, 4.4)
				ran(kit, 96, 16, 46, 3.6)
				ran(kit, 152, 5, 60, 4.6)
				ran(kit, 222, 8, 44, 4.2)
			end)
			-- What has not run yet.
			for _, bead in
				{
					{ 26, 62, 3 },
					{ 54, 54, 2.4 },
					{ 86, 63, 2.8 },
					{ 126, 63, 2.6 },
					{ 206, 12, 2.6 },
					{ 233, 57, 3.2 },
					{ 257, 60, 2.8 },
					{ 306, 13, 2.8 },
				}
			do
				kit:disc(bead[1], bead[2], bead[3], rgb(196, 218, 244), 0.25)
			end
			ran(kit, 304, 24, 58, 3.6)
			-- The light of the sky across the glass.
			local shine = kit:box(7, 5, 306, 66, WHITE)
			kit:blend(shine, 28, {
				{ 0, WHITE, 1 },
				{ 0.36, WHITE, 1 },
				{ 0.37, WHITE, 0.94 },
				{ 0.46, WHITE, 0.96 },
				{ 0.47, WHITE, 1 },
				{ 1, WHITE, 1 },
			})
		end)
		-- The bar and the sill, with a little of the night on their edges.
		kit:box(243, 5, 8, 66, rgb(46, 39, 36))
		kit:box(243, 5, 1, 66, rgb(112, 122, 142), 0.4)
		kit:box(3, 71, 314, 2, rgb(96, 88, 88), 0.2)
	end,
}

--[[ LAST BUS. A ticket for the night line: green paper, the bus and its number down the left, the hours along the foot,
     and a hole at the one it was good for. ]]
DESIGNS.CardLastBus = {
	face = OSWALD_BOLD,
	ground = rgb(206, 220, 194),
	ink = rgb(20, 52, 58),
	count = rgb(168, 44, 26),
	wordInk = rgb(20, 52, 58),
	name = place(68, 18, 170, 38, 32, LEFT),
	number = place(253, 24, 50, 32, 31),
	word = place(253, 9, 50, 15, 13),
	narrow = { name = place(28, 10, 208, 58, 46, LEFT), number = place(248, 13, 60, 52, 40) },
	draw = function(kit)
		local teal, pale = rgb(24, 62, 68), rgb(214, 228, 202)
		-- Torn off the machine at the right: a row of teeth.
		for index = 0, 7 do
			local tooth = kit:box(309.5, 1.5 + index * 10, 7, 7, rgb(202, 216, 190))
			tooth.Rotation = 45
		end
		local paper = kit:box(0, 0, 314, 80, WHITE)
		kit:blend(paper, 90, {
			{ 0, rgb(224, 236, 212) },
			{ 0.12, pale },
			{ 0.86, rgb(200, 215, 187) },
			{ 1, rgb(176, 192, 164) },
		})
		local band = if kit.narrow then 18 else 56
		local side = kit:box(0, 0, band, 80, WHITE)
		kit:blend(side, 90, { { 0, rgb(34, 78, 84) }, { 1, rgb(18, 48, 54) } })
		kit:details(function()
			-- The bus, as one sees it come: its sign, its glass, its lights.
			local amber = rgb(255, 196, 92)
			for _, x in { 17, 32 } do
				kit:box(x, 34, 6, 6, rgb(8, 20, 24), 0, 1.5)
			end
			kit:box(13, 8, 29, 28, pale, 0, 4)
			kit:box(18, 10.5, 19, 4.5, amber, 0, 1)
			kit:box(15.5, 17, 24, 10.5, teal, 0, 1.5)
			kit:box(27, 17, 1.2, 10.5, pale)
			for _, x in { 18.5, 36.5 } do
				kit:disc(x, 31.5, 8, amber, 0.62)
				kit:disc(x, 31.5, 4, amber)
			end
			kit:words("LINE", 0, 39, 56, 11, 9.5, OSWALD, pale)
			kit:words("30", 0, 47, 56, 30, 27, OSWALD_BOLD, WHITE)
			-- Where the driver tears it.
			local tears = kit:box(55.8, 0, 1.6, 80, WHITE)
			kit:blend(tears, 90, {
				{ 0, teal },
				{ 0.1, teal },
				{ 0.101, teal, 1 },
				{ 0.2, teal, 1 },
				{ 0.201, teal },
				{ 0.3, teal },
				{ 0.301, teal, 1 },
				{ 0.4, teal, 1 },
				{ 0.401, teal },
				{ 0.5, teal },
				{ 0.501, teal, 1 },
				{ 0.6, teal, 1 },
				{ 0.601, teal },
				{ 0.7, teal },
				{ 0.701, teal, 1 },
				{ 0.8, teal, 1 },
				{ 0.801, teal },
				{ 1, teal },
			})
			kit:words("ONE WAY", 68, 6, 60, 14, 12.5, OSWALD_BOLD, rgb(168, 44, 26), LEFT)
			kit:printed(
				kit:words(
					"LAST BUS   12:30 AM",
					128,
					6,
					110,
					14,
					9.5,
					OSWALD,
					teal,
					Enum.TextXAlignment.Right
				)
			)
			kit:box(68, 57, 170, 1, teal, 0.35)
			-- The hours it runs, and the one that was punched.
			for index, hour in { "8", "9", "10", "11", "12", "1", "2", "3" } do
				local x = 68 + (index - 1) * 21.25
				if index > 1 then
					kit:box(x, 58, 0.8, 16, teal, 0.6)
				end
				kit:printed(kit:words(hour, x, 59, 21.25, 14, 10.5, OSWALD, teal))
			end
			kit:box(68, 74, 170, 1, teal, 0.35)
			local hole = kit:disc(163.6, 66, 13, rgb(22, 20, 16))
			kit:edge(hole, rgb(244, 250, 236), 0.9, 0.25)
			-- The stub with the level, in a line of its own.
			local stub = kit:box(249, 7, 58, 66, WHITE, 1, 3)
			kit:edge(stub, teal, 1.2, 0.25)
			kit:printed(kit:words("KEEP THIS TICKET", 250, 59, 56, 11, 8.4, OSWALD, teal))
			-- It was folded once, in a pocket.
			local fold = kit:box(186, 0, 14, 80, WHITE)
			kit:blend(fold, 0, {
				{ 0, teal, 1 },
				{ 0.48, teal, 0.86 },
				{ 0.52, WHITE, 0.66 },
				{ 1, WHITE, 1 },
			})
		end)
	end,
}

--[[ ALL NIGHT DINER. A red sign over a door, bulbs along the top of it, the floor of the place along the foot, and the
     level served on a plate. ]]
DESIGNS.CardDiner = {
	face = OSWALD_BOLD,
	ground = rgb(168, 30, 28),
	ink = rgb(255, 240, 208),
	shadow = { color = rgb(74, 6, 10), x = 1.4, y = 1.8, clear = 0.1 },
	count = rgb(150, 24, 24),
	wordInk = rgb(120, 84, 62),
	name = place(16, 19, 206, 40, 34, LEFT),
	number = place(249, 32, 46, 26, 25),
	word = place(249, 20, 46, 12, 10.5),
	narrow = { name = place(14, 10, 222, 56, 46, LEFT), number = place(247, 16, 54, 46, 36) },
	draw = function(kit)
		local cream = rgb(248, 232, 198)
		local sign = kit:box(0, 0, 320, 80, WHITE, 0, 9)
		kit:blend(sign, 90, {
			{ 0, rgb(206, 48, 40) },
			{ 0.2, rgb(182, 34, 32) },
			{ 0.72, rgb(150, 22, 24) },
			{ 1, rgb(104, 10, 16) },
		})
		kit:edge(sign, rgb(70, 8, 12), 1.4)
		local trim = kit:box(3, 3, 314, 74, WHITE, 1, 7)
		kit:edge(trim, cream, 1.6, 0.05)
		kit:details(function()
			-- Two rows of tiles. Each is drawn by the steps of a gradient, ten tiles to a box.
			for row = 0, 1 do
				for part = 0, 1 do
					local stops = {}
					for index = 0, 9 do
						local tile = if (index + row) % 2 == 0 then rgb(26, 18, 18) else cream
						table.insert(stops, { if index == 0 then 0 else index / 10 + 0.001, tile })
						table.insert(stops, { if index == 9 then 1 else (index + 1) / 10 - 0.001, tile })
					end
					kit:blend(kit:box(10 + part * 120, 62 + row * 6, 120.2, 6.1, WHITE), 0, stops)
				end
			end
			-- The bulbs, and the light they throw on the sign. One has been out for a year.
			local lit = kit:box(4, 4, 312, 22, rgb(255, 190, 90), 0, 6)
			kit:blend(lit, 90, { { 0, WHITE, 0.56 }, { 1, WHITE, 1 } })
			for index = 0, 7 do
				local dead = index == 5
				local glass = if dead then rgb(96, 58, 48) else rgb(255, 244, 206)
				local bulb = kit:disc(17 + index * 17.6, 11, 6.4, glass)
				kit:edge(
					bulb,
					if dead then rgb(60, 20, 18) else rgb(255, 178, 70),
					2,
					if dead then 0.3 else 0.45
				)
			end
			kit:box(10, 58.4, 226, 1, cream, 0.45)
		end)
		-- The plate.
		local across = if kit.narrow then 70 else 64
		kit:disc(272, 41.6, across, rgb(60, 4, 8), 0.45)
		local plate = kit:disc(272, 40, across, rgb(250, 244, 230))
		kit:edge(plate, rgb(206, 190, 160), 1)
		kit:details(function()
			local ring = kit:disc(272, 40, 50, rgb(255, 251, 242))
			kit:edge(ring, rgb(190, 44, 36), 1.3, 0.25)
			-- What lies beside it.
			local steel = rgb(214, 218, 220)
			for _, x in { 229.4, 232, 234.6 } do
				kit:box(x, 26, 1.2, 9, steel)
			end
			kit:box(229.4, 33.6, 6.4, 4, steel, 0, 2)
			kit:box(231.6, 36, 2, 21, steel, 0, 1)
			kit:box(308.6, 24, 3.6, 17, steel, 0, 1.6)
			kit:box(309.4, 39, 2, 18, rgb(170, 176, 180), 0, 1)
			-- And a small sign of its own beside the bulbs, in glass.
			local tube = kit:printed(kit:box(156, 5.4, 70, 12.4, rgb(22, 12, 20), 0, 3))
			kit:edge(tube, rgb(120, 236, 218), 1.1)
			kit:printed(kit:words("OPEN ALL NIGHT", 156, 5.4, 70, 12.4, 9.5, OSWALD, rgb(190, 252, 240)))
		end)
	end,
}

--[[ THE LONG NIGHT. The street itself: five lamps down the length of it, and the last one is lit. Whatever walks there
     keeps out of the light, and Wally sits in it. ]]
DESIGNS.CardLongNight = {
	face = OSWALD,
	ground = rgb(30, 28, 50),
	ink = rgb(255, 230, 184),
	count = rgb(255, 222, 150),
	wordInk = rgb(255, 234, 192),
	halo = { color = rgb(6, 6, 16), weight = 1.4, clear = 0.3 },
	name = place(16, 7, 214, 42, 36, LEFT),
	number = place(245, 27, 50, 31, 30),
	word = place(245, 15, 50, 13, 12.5),
	narrow = { name = place(14, 9, 220, 58, 46, LEFT), number = place(244, 14, 58, 48, 40) },
	draw = function(kit)
		local sky = kit:box(0, 0, 320, 80, WHITE, 0, 9)
		kit:blend(sky, 90, {
			{ 0, rgb(9, 10, 24) },
			{ 0.5, rgb(24, 24, 46) },
			{ 0.62, rgb(38, 36, 62) },
			{ 0.85, rgb(82, 66, 88) },
			{ 1, rgb(22, 18, 26) },
		})
		kit:edge(sky, rgb(196, 134, 62), 1.4, 0.25)
		local amber = rgb(255, 190, 96)
		kit:details(function()
			for _, star in { { 12, 9 }, { 58, 6 }, { 112, 9 }, { 164, 5 }, { 214, 12 }, { 34, 20 } } do
				kit:box(star[1], star[2], 1.2, 1.2, rgb(214, 220, 250), 0.25)
			end
			-- Houses with nobody in them any more: { left, top, width }.
			local house = rgb(24, 22, 38)
			for _, row in
				{
					{ 3, 52, 26 },
					{ 29, 57, 22 },
					{ 51, 49, 20 },
					{ 71, 55, 32 },
					{ 103, 51, 18 },
					{ 121, 56, 30 },
					{ 151, 50, 24 },
					{ 175, 55, 26 },
					{ 201, 52, 22 },
				}
			do
				kit:box(row[1], row[2], row[3], 69 - row[2], house)
			end
			kit:half(51, 39, 10, 225, house)
			kit:half(61, 39, 10, 315, house)
			-- But one.
			kit:box(158, 55, 3, 4, rgb(210, 140, 70), 0.2)
		end)
		-- The street, wet.
		local road = kit:box(1.5, 68, 317, 11, WHITE, 0, 5)
		kit:blend(road, 0, {
			{ 0, rgb(18, 17, 26) },
			{ 0.6, rgb(28, 24, 32) },
			{ 0.86, rgb(120, 84, 48) },
			{ 1, rgb(52, 38, 34) },
		})
		-- The light: three panes of it, brightest down the middle, so that none has an edge.
		for _, beam in { { 34, 0.62, 12 }, { 62, 0.72, 2 }, { 90, 0.8, 2 } } do
			local pane = kit:box(270 - beam[1] / 2, beam[3], beam[1], 70 - beam[3], rgb(255, 196, 104))
			kit:blend(pane, 0, { { 0, WHITE, 1 }, { 0.5, WHITE, beam[2] }, { 1, WHITE, 1 } })
		end
		kit:pane(250, 1, 40, 34, function()
			kit:disc(270, 12, 30, amber, 0.84)
		end)
		kit:details(function()
			kit:box(228, 69, 84, 6, rgb(255, 208, 126), 0.55, 3)
			local iron = rgb(7, 7, 13)
			-- Four that are out, coming nearer.
			for _, lamp in { { 24, 17 }, { 78, 19 }, { 134, 21 }, { 194, 24 } } do
				local x, tall = lamp[1], lamp[2]
				kit:box(x, 71 - tall, 1.3, tall, iron)
				kit:box(x, 71 - tall, 6, 1.2, iron)
				kit:box(x + 3.5, 71.6 - tall, 5, 2.2, rgb(104, 106, 128), 0, 1)
			end
			-- What walks between them.
			for _, x in { 52, 108 } do
				kit:disc(x + 1.4, 57.8, 4.2, iron)
				kit:box(x + 2, 57.2, 1.1, 1.1, rgb(236, 96, 60))
				kit:box(x - 1, 59.6, 3.8, 7, iron)
				kit:box(x + 1.6, 61, 4.4, 1.2, iron)
				kit:box(x - 0.8, 66, 1.3, 5, iron)
				kit:box(x + 1.6, 66, 1.3, 5, iron)
			end
			-- And who sits in the light.
			local hide = rgb(120, 76, 48)
			kit:box(231, 63, 13, 9.4, hide, 0, 4.4)
			kit:disc(241, 62.4, 7.4, hide)
			kit:box(241.6, 64.6, 1, 3.4, rgb(250, 240, 214))
			kit:box(243.4, 64.6, 1, 3.4, rgb(250, 240, 214))
		end)
		-- The last lamp, over all of it.
		local post = rgb(12, 11, 18)
		kit:box(306, 8, 3, 64, post, 0, 1)
		kit:box(272, 7, 37, 2.2, post, 0, 1)
		kit:box(260, 6.6, 20, 4, post, 0, 1.6)
		kit:box(262, 10, 16, 3, rgb(255, 244, 206), 0, 1.4)
	end,
}

-- ── one letter of the neon ──────────────────────────────────────────────────

local SAFE =
	table.freeze({ ["&"] = "&amp;", ["<"] = "&lt;", [">"] = "&gt;", ['"'] = "&quot;", ["'"] = "&apos;" })

local function escaped(text: string): string
	return (string.gsub(text, "[&<>\"']", SAFE))
end

--[[ `text` in three: what is before the bad letter, the letter, and what is after. Only a plain letter is taken: half
     of a sign from another alphabet is no sign at all. Nil for a name that has none, or is too short to spare one. ]]
local function badLetter(text: string): (string?, string?, string?)
	if #text < 3 then
		return nil, nil, nil
	end
	-- About two thirds of the way along, where it is seen and is not the start of the name.
	for index = math.max(math.floor(#text * 0.62), 2), #text do
		if string.match(string.sub(text, index, index), "%a") then
			return string.sub(text, 1, index - 1), string.sub(text, index, index), string.sub(text, index + 1)
		end
	end
	return nil, nil, nil
end

--[[ Bounce comes down in four strikes, each shorter, which is what a tube does that is trying to start. Then it holds
     for a while. ]]
local FLICKER = TweenInfo.new(0.9, Enum.EasingStyle.Bounce, Enum.EasingDirection.Out, -1, true, 2.2)

-- ── a card ──────────────────────────────────────────────────────────────────

local NameCard = {}
NameCard.__index = NameCard

function NameCard.new(parent: Instance, width: number)
	local root = Instance.new("Frame")
	root.Name = "NameCard"
	root.BackgroundTransparency = 1
	root.BorderSizePixel = 0
	root.Parent = parent

	local self = setmetatable({
		root = root,
		width = 0,
		-- The LookConfig id drawn, "Plain" for the plain one, and "" before anything is.
		drawn = "",
		narrow = false,
		awake = true,
		info = nil :: Info?,
		kit = nil :: any,
		name = nil :: TextLabel?,
		parts = {} :: { TextLabel },
		tween = nil :: Tween?,
	}, NameCard) :: any
	self:resize(width)
	return self
end

local function putAt(label: TextLabel, spot: Place, dx: number?, dy: number?)
	label.Position = UDim2.fromScale((spot.x + (dx or 0)) / SHEET.X, (spot.y + (dy or 0)) / SHEET.Y)
	label.Size = UDim2.fromScale(spot.w / SHEET.X, spot.h / SHEET.Y)
	label.TextXAlignment = spot.align or Enum.TextXAlignment.Center
end

-- The largest `most` px may be for `text` to stay inside `room`, both on the sheet.
local function fitted(text: string, face: Face, room: number, most: number): number
	-- Measured once at a size where rounding does not count, and taken in proportion.
	local across = TouchLayout.textWidth(text, 100, face.plain) / 100 * face.wide
	return if across > 0 then math.min(most, room * FULL / across) else most
end

function NameCard:_stop()
	if self.tween then
		self.tween:Cancel()
		self.tween = nil
	end
end

-- Draws the card itself, without what is written on it.
function NameCard:_draw(id: string, info: Info)
	self:_stop()
	if self.kit then
		self.kit.face:Destroy()
	end
	local face = Instance.new("Frame")
	face.Name = "Face"
	face.BackgroundTransparency = 1
	face.BorderSizePixel = 0
	face.Size = UDim2.fromScale(1, 1)
	face.Parent = self.root

	local design = DESIGNS[id]
	local kit = newKit(face)
	kit.narrow = self.narrow
	design.draw(kit, info)
	self.kit = kit
	self.drawn = id
	-- What the name stands on, for whoever puts another word on it.
	self.ground = design.ground
	self.drawnNarrow = self.narrow

	local function label(name: string, over: Face): TextLabel
		local made = Instance.new("TextLabel")
		made.Name = name
		made.BackgroundTransparency = 1
		made.BorderSizePixel = 0
		made.FontFace = over.font
		made.TextYAlignment = Enum.TextYAlignment.Center
		made.TextWrapped = false
		made.Text = ""
		made.Parent = face
		return made
	end
	-- From the back to the front.
	self.shade = if design.shadow then label("NameShade", design.face) else nil
	self.glow = if design.neon then label("NameGlow", design.face) else nil
	self.name = label("Name", design.face)
	self.weak = if design.neon then label("NameWeak", design.face) else nil
	self.word = label("Word", design.wordFace or design.countFace or design.face)
	self.number = label("Level", design.countFace or design.face)
	if design.halo then
		local stroke = kit:edge(self.name, design.halo.color, design.halo.weight, design.halo.clear)
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	end
	if design.neon then
		self.name.RichText = true
		self.weak.RichText = true
		self.glowLine = kit:edge(self.glow, WHITE, 4, 0.84)
		self.nameLine = kit:edge(self.name, WHITE, 1.6, 0.6)
		for _, stroke in { self.glowLine, self.nameLine } do
			stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
			stroke.LineJoinMode = Enum.LineJoinMode.Round
		end
	end
end

--[[ What is written on it, and in what. `info` stays the caller's: nothing of it is changed. ]]
function NameCard:_write()
	local info = self.info :: Info
	local design = DESIGNS[self.drawn]
	local spelled = if design.asTyped then info.name else string.upper(info.name)
	-- One line, whatever somebody has managed to get into their name.
	spelled = string.gsub(spelled, "%c", " ")
	local ink = readable(info.color or design.ink, design.ground)
	self.spelled = spelled

	self.number.Text = tostring(math.max(math.floor(info.level), 0))
	self.number.TextColor3 = design.count or ink
	self.word.Text = "LEVEL"
	self.word.TextColor3 = design.wordInk or design.count or ink
	if self.shade then
		self.shade.Text = spelled
		self.shade.TextColor3 = design.shadow.color
		self.shade.TextTransparency = design.shadow.clear or 0
	end
	if not design.neon then
		self.name.Text = spelled
		self.name.TextColor3 = ink
		return
	end

	-- The gas is the color, and the glass in front of it nearly white.
	local core = ink:Lerp(WHITE, 0.62)
	self.glow.Text = spelled
	self.glow.TextColor3 = ink
	self.glow.TextTransparency = 0.7
	self.glowLine.Color = ink
	self.nameLine.Color = ink
	self.name.TextColor3 = core
	local before, bad, after = badLetter(spelled)
	self.bad = bad ~= nil
	if bad then
		local dim = ink:Lerp(design.ground, 0.28)
		self.name.Text = string.format(
			'%s<font color="#%s">%s</font>%s',
			escaped(before :: string),
			dim:ToHex(),
			escaped(bad),
			escaped(after :: string)
		)
		-- The same name again with only that letter in it, so that it comes on in its own place.
		self.weak.Text = string.format(
			'<font transparency="1">%s</font>%s<font transparency="1">%s</font>',
			escaped(before :: string),
			escaped(bad),
			escaped(after :: string)
		)
		self.weak.TextColor3 = core
	else
		self.name.Text = escaped(spelled)
		self.weak.Text = ""
	end
	self:_flicker()
end

-- Starts what moves on it, or stops it.
function NameCard:_flicker()
	local weak = self.weak
	if not weak then
		return
	end
	local on = self.awake and self.bad == true and not UiMotion.isReduced()
	if not on then
		self:_stop()
		weak.TextTransparency = 1
	elseif not self.tween then
		weak.TextTransparency = 0.9
		self.tween = TweenService:Create(weak, FLICKER, { TextTransparency = 0.12 })
		self.tween:Play()
	end
end

-- Everything on it that is a number of px: the type and the lines.
function NameCard:_scale()
	local kit = self.kit
	if not kit then
		return
	end
	local design = DESIGNS[self.drawn]
	local k = self.width / SHEET.X
	for _, piece in kit.types do
		piece.label.TextSize = math.max(piece.size * k, 1)
	end
	for _, piece in kit.lines do
		piece.stroke.Thickness = math.max(piece.weight * k, 0.5)
	end
	for _, piece in kit.fine do
		piece.Visible = not self.narrow
	end

	for _, piece in kit.print do
		piece.Visible = self.width >= PRINT
	end

	local name = if self.narrow then design.narrow.name else design.name
	local number = if self.narrow then design.narrow.number else design.number
	local size = math.max(math.floor(fitted(self.spelled, design.face, name.w, name.size) * k * 2) / 2, 1)
	for _, label in { self.shade or false, self.glow or false, self.name, self.weak or false } do
		if label then
			putAt(label, name)
			label.TextSize = size
		end
	end
	if self.shade then
		putAt(self.shade, name, design.shadow.x, design.shadow.y)
	end
	local counted = design.countFace or design.face
	putAt(self.number, number)
	self.number.TextSize =
		math.max(math.floor(fitted(self.number.Text, counted, number.w, number.size) * k * 2) / 2, 1)
	putAt(self.word, design.word)
	self.word.TextSize = math.max(design.word.size * k, 1)
	self.word.Visible = not self.narrow
end

--[[ Puts somebody on it. A card this file does not know, from a newer server, is the plain one. ]]
function NameCard:show(info: Info)
	local id = if info.card and DESIGNS[info.card] then info.card else "Plain"
	-- The tag's number goes by the name, so another name is another tag.
	local renamed = id == "CardEvidenceTag" and self.info ~= nil and self.info.name ~= info.name
	self.info = table.clone(info)
	if id ~= self.drawn or renamed or self.drawnNarrow ~= self.narrow then
		self:_draw(id, info)
	end
	self:_write()
	self:_scale()
end

function NameCard:resize(width: number)
	local wide = math.max(math.floor(width + 0.5), 1)
	if wide == self.width then
		return
	end
	self.width = wide
	self.root.Size = UDim2.fromOffset(wide, math.floor(wide * SHEET.Y / SHEET.X + 0.5))
	self.narrow = wide < FINE
	if self.info then
		if self.drawnNarrow ~= self.narrow then
			self:show(self.info)
		else
			self:_scale()
		end
	end
end

--[[ Whether anybody is looking. A screen that stays built while it is closed says so here, or the neon goes on
     flickering for nobody. It is on from the start, so a screen that throws its cards away need not know of it. ]]
function NameCard:live(on: boolean)
	self.awake = on == true
	self:_flicker()
end

function NameCard:destroy()
	self:_stop()
	self.root:Destroy()
	self.kit = nil
	self.info = nil
end

-- ── who somebody is ─────────────────────────────────────────────────────────

local function worn(player: Player, attribute: string, kind: string): any
	if not LookConfig.Enabled then
		return nil
	end
	local look = LookConfig.get(player:GetAttribute(attribute))
	return if look and look.kind == kind then look else nil
end

--[[ What is on `player`'s card: their display name, their level, the card and the color they wear. With no color of
     that kind it is the pass's accent, which was the color of their name everywhere before there were cards. ]]
function NameCard.of(player: Player): Info
	local card = worn(player, PA.WornCard, "Card")
	local color = worn(player, PA.WornColor, "Color")
	local accent = ProgressionConfig.getReward("Accent", tostring(player:GetAttribute(PA.Accent) or ""))
	local level = player:GetAttribute(PA.Level)
	return {
		name = player.DisplayName,
		level = if typeof(level) == "number" then level else 1,
		card = if card then card.id else nil,
		color = if color then color.color elseif accent then accent.color else nil,
	}
end

-- Calls `fn` when anything NameCard.of answers with may have changed. Returns what stops it, for a Trove.
function NameCard.watch(player: Player, fn: () -> ()): () -> ()
	local links = {}
	for _, attribute in { PA.Level, PA.WornCard, PA.WornColor, PA.Accent } do
		table.insert(links, player:GetAttributeChangedSignal(attribute):Connect(fn))
	end
	table.insert(links, player:GetPropertyChangedSignal("DisplayName"):Connect(fn))
	return function()
		for _, link in links do
			link:Disconnect()
		end
		table.clear(links)
	end
end

return NameCard
