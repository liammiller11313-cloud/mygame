--!nonstrict
--[[
	ThingPicture — the picture of anything somebody can own in this game that is not a gun: a coat of paint, a charm,
	a name card, a color, a flashlight's light, a name to wear, and Scrip.

		local picture = ThingPicture.new(parent)      -- fills it
		picture.set("Paint", "RainPaint")             -- "Charm", "Look" (any id of LookConfig), "Scrip" (its id is how many)
		picture.resize(180, 120)                      -- only where it has to be right before anything is laid out
		picture.destroy()

	THE STREET hangs these from its lamps and puts the picked one large on its card (UI/Season), and INVENTORY has the
	paints and the charms from here (`coat`, `hang`), so that a thing looks the same wherever it lies.

	── NO PICTURES ─────────────────────────────────────────────────────────────
	Frames, gradients and type, all of it. Nothing has to be uploaded and nothing can come late. A charm is the real
	one, in a small world of its own, and that is dear: so a row of many small ones asks for `flat`, and gets the
	season's as a drawing. A charm nobody has made anything for yet is that drawing at any size.

	── IT IS DRAWN AGAIN WHEN ITS SIZE CHANGES ─────────────────────────────────
	A crack or a streak of rain is a frame turned on its corner, and those cannot be given in shares of a box that is
	wider than it is high. A turned frame is not cut off by what it lies in either, so every one of them is placed
	where it ends inside.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GunsmithConfig = require(Shared.Config.GunsmithConfig)
local LookConfig = require(Shared.Config.LookConfig)
local ProgressionConfig = require(Shared.Config.ProgressionConfig)
local SmithPieces = require(Shared.Util.SmithPieces)
local UITheme = require(Shared.Config.UITheme)

local NameCard = require(script.Parent.NameCard)
local Pieces = require(script.Parent.Gunsmith.Pieces)
local ScaleLayer = require(script.Parent.ScaleLayer)
local ShopTag = require(script.Parent.ShopTag)
local Widgets = require(script.Parent.Widgets)

local FONT = UITheme.Font
local SMITH = UITheme.Gunsmith

local rgb = Color3.fromRGB
local WHITE, BLACK = Color3.new(1, 1, 1), Color3.new()
-- What a name is written on elsewhere in the game: a color is judged on that and not on paper.
local DARK = rgb(30, 28, 24)
local BOARD = rgb(196, 184, 152)
local LENS = 26

local player = Players.LocalPlayer

export type Picture = {
	frame: Frame,
	set: (kind: string, id: any) -> (),
	resize: (wide: number, tall: number) -> (),
	destroy: () -> (),
}

local ThingPicture = {}

-- ── small helpers ───────────────────────────────────────────────────────────

local function band(...: { any }): ColorSequence
	local keys = {}
	for _, key in { ... } do
		table.insert(keys, ColorSequenceKeypoint.new(key[1], key[2]))
	end
	return ColorSequence.new(keys)
end

local function shade(frame: GuiObject, rotation: number, from: Color3, to: Color3)
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = rotation
	gradient.Color = ColorSequence.new(from, to)
	gradient.Parent = frame
end

local function fade(frame: GuiObject, rotation: number, keys: { { number } })
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = rotation
	local points = {}
	for _, key in keys do
		table.insert(points, NumberSequenceKeypoint.new(key[1], key[2]))
	end
	gradient.Transparency = NumberSequence.new(points)
	gradient.Parent = frame
end

local function box(
	parent: Instance,
	name: string,
	color: Color3,
	x: number,
	y: number,
	w: number,
	h: number,
	round: number?
): Frame
	local frame = Widgets.frame(parent, name, color, 0)
	frame.Position = UDim2.fromOffset(x, y)
	frame.Size = UDim2.fromOffset(w, h)
	if round then
		Widgets.round(frame, round)
	end
	return frame
end

-- A straight line from one point to another, as thick as said.
local function line(
	parent: Instance,
	color: Color3,
	x1: number,
	y1: number,
	x2: number,
	y2: number,
	thick: number
)
	local dx, dy = x2 - x1, y2 - y1
	local long = math.sqrt(dx * dx + dy * dy)
	local frame = Widgets.frame(parent, "Line", color, 0)
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromOffset((x1 + x2) * 0.5, (y1 + y2) * 0.5)
	frame.Size = UDim2.fromOffset(long + thick * 0.6, thick)
	frame.Rotation = math.deg(math.atan2(dy, dx))
	return frame
end

-- Always the same number for the same place, so that a paint is known again by its board.
local function chance(seed: number): number
	local value = math.sin(seed * 12.9898 + 4.1414) * 43758.5453
	return value - math.floor(value)
end

-- ── paint ───────────────────────────────────────────────────────────────────

--[[ What only this season's have. Each is drawn on a board that is there already, in its `first` and its `second`. ]]
local PATTERNS: { [string]: (board: Frame, first: Color3, second: Color3, wide: number, tall: number) -> () } =
	{}

function PATTERNS.Rain(board, first, second, wide, tall)
	board.BackgroundColor3 = second
	shade(board, 90, WHITE, rgb(196, 202, 214))
	local lean = 0.32
	for index = 1, 17 do
		local long = tall * (0.2 + chance(index) * 0.34)
		local x = chance(index * 3.7) * (wide - long * lean - 6) + 3
		local y = chance(index * 7.3 + 1) * (tall - long - 6) + 3
		local drop = line(board, first, x + long * lean, y, x, y + long, math.max(tall * 0.022, 1.5))
		drop.BackgroundTransparency = 0.1 + chance(index * 1.9) * 0.45
	end
	for index = 1, 7 do
		local size = tall * (0.07 + chance(index * 11) * 0.06)
		local bead = box(
			board,
			"Bead",
			first,
			chance(index * 5.1) * (wide - size - 6) + 3,
			chance(index * 9.7) * (tall - size - 6) + 3,
			size,
			size * 1.2,
			99
		)
		bead.BackgroundTransparency = 0.15
		box(bead, "Shine", WHITE, size * 0.24, size * 0.2, size * 0.28, size * 0.28, 99).BackgroundTransparency =
			0.35
	end
end

function PATTERNS.Static(board, first, second, wide, tall)
	board.BackgroundColor3 = second
	local rows = math.clamp(math.floor(tall / 7), 8, 16)
	local high = tall / rows
	for row = 0, rows - 1 do
		local keys, at = {}, 0
		local count = 0
		-- (A color sequence may have twenty keys and no more: nine steps of two each.)
		while at < 1 and count < 9 do
			local to = if count == 8
				then 1
				else math.min(at + 0.05 + chance(row * 13 + count * 3.3) * 0.15, 1)
			local color = second:Lerp(first, math.floor(chance(row * 7.7 + count * 5.9) * 3.99) / 3)
			table.insert(keys, ColorSequenceKeypoint.new(at, color))
			table.insert(keys, ColorSequenceKeypoint.new(if to >= 1 then 1 else to - 0.002, color))
			at = to
			count += 1
		end
		local strip = box(board, "Row", WHITE, 0, row * high, wide, high - 0.6)
		local gradient = Instance.new("UIGradient")
		gradient.Color = ColorSequence.new(keys)
		gradient.Parent = strip
	end
	-- The bar that rolls down a set that has lost its picture.
	local bar = box(board, "Bar", WHITE, 0, tall * 0.56, wide, tall * 0.16)
	bar.BackgroundTransparency = 0.5
	fade(bar, 90, { { 0, 1 }, { 0.5, 0.2 }, { 1, 1 } })
end

function PATTERNS.Cracks(board, first, second, wide, tall)
	board.BackgroundColor3 = first
	shade(board, 90, WHITE, rgb(206, 196, 190))
	local thick = math.max(tall * 0.03, 1.5)
	--[[ Out of three places, each crack a little further on in bends, and thinner toward its end. ]]
	for _, from in { { 0.3, 0.42, 0.4 }, { 0.72, 0.6, 2.1 }, { 0.52, 0.16, 5.5 } } do
		for arm = 0, 3 do
			local x, y = from[1] * wide, from[2] * tall
			local way = from[3] + arm * 1.62
			for step = 1, 4 do
				local long = tall * (0.13 + chance(arm * 3 + step * 5 + from[3]) * 0.12)
				way += (chance(step * 7 + arm * 11 + from[3] * 3) - 0.5) * 1.3
				local nx = math.clamp(x + math.cos(way) * long, 3, wide - 3)
				local ny = math.clamp(y + math.sin(way) * long, 3, tall - 3)
				line(board, second, x, y, nx, ny, thick * (1.1 - step * 0.2))
				x, y = nx, ny
			end
		end
	end
end

function PATTERNS.Edition(board, first, second, wide, tall)
	board.BackgroundColor3 = first
	shade(board, 90, WHITE, rgb(222, 214, 200))
	local size = math.max(math.floor(tall * 0.17), 8)
	local headline = "LATE EDITION"
	local ink = ShopTag.width(headline, size, FONT.Stencil)
	size = math.min(size, math.floor(size * (wide - 10) / ink))
	if size >= 12 then
		local word = Widgets.label(board, "Head", FONT.Stencil, size, second)
		word.TextXAlignment = Enum.TextXAlignment.Center
		word.Position = UDim2.fromOffset(4, tall * 0.07)
		word.Size = UDim2.fromOffset(wide - 8, size + 2)
		word.Text = headline
	else
		-- Too small to be read: two words of a headline, as one sees them from across the street.
		box(board, "Head", second, wide * 0.13, tall * 0.1, wide * 0.26, tall * 0.12)
		box(board, "Head", second, wide * 0.44, tall * 0.1, wide * 0.43, tall * 0.12)
	end
	box(board, "Rule", second, wide * 0.05, tall * 0.29, wide * 0.9, math.max(tall * 0.02, 1))
	local columns = if wide > tall * 1.4 then 4 else 3
	local across = wide * 0.9 / columns
	local step = tall * 0.075
	for column = 0, columns - 1 do
		local left = wide * 0.05 + column * across
		local picture = column == 1
		if picture then
			box(board, "Photo", second, left, tall * 0.35, across * 0.9, tall * 0.28).BackgroundTransparency =
				0.35
			box(board, "Moon", first, left + across * 0.55, tall * 0.39, tall * 0.08, tall * 0.08, 99)
		end
		local y = tall * (if picture then 0.69 else 0.37)
		while y < tall * 0.94 do
			local share = 0.62 + chance(column * 17 + y) * 0.28
			box(board, "Print", second, left, y, across * share, math.max(tall * 0.026, 1)).BackgroundTransparency =
				0.3
			y += step
		end
	end
end

function PATTERNS.Drips(board, first, second, wide, tall)
	board.BackgroundColor3 = second
	shade(board, 90, WHITE, rgb(196, 188, 186))
	box(board, "Wax", first, 0, 0, wide, tall * 0.26, 4)
	box(board, "WaxFoot", first, 0, tall * 0.12, wide, tall * 0.14)
	local x, index = wide * 0.02, 1
	while x < wide * 0.94 do
		local across = tall * (0.1 + chance(index * 3.1) * 0.12)
		local long = tall * (0.12 + chance(index * 8.7) * 0.5)
		across = math.min(across, wide * 0.98 - x)
		local drip = box(board, "Drip", first, x, tall * 0.2, across, long, 99)
		shade(drip, 90, WHITE, rgb(240, 226, 206))
		local gleam =
			box(drip, "Gleam", WHITE, across * 0.2, long * 0.35, math.max(across * 0.16, 1), long * 0.45, 99)
		gleam.BackgroundTransparency = 0.45
		x += across + tall * (0.03 + chance(index * 4.9) * 0.13)
		index += 1
	end
end

--[[ Lamplight on something: rings in each other, the outer ones hardly there and each a little stronger than the one
     round it, so that there is no edge. `most` is how much of the light's own color is in the middle. ]]
local function pool(parent: Instance, color: Color3, x: number, y: number, w: number, h: number, most: number)
	local rings = math.clamp(math.floor(math.max(w, h) / 5), 8, 26)
	local sum = rings * (rings + 1) * 0.5
	for ring = 1, rings do
		local share = 1 - (ring - 1) / (rings + 0.4)
		local round =
			box(parent, "Pool", color, x - w * share * 0.5, y - h * share * 0.5, w * share, h * share, 999)
		round.BackgroundTransparency = (1 - most) ^ (ring / sum)
	end
end
ThingPicture.pool = pool

function PATTERNS.Pools(board, first, second, wide, tall)
	board.BackgroundColor3 = second
	shade(board, 90, WHITE, rgb(178, 180, 198))
	local count = math.max(math.floor(wide / tall * 1.7 + 0.5), 2)
	local across = wide / count
	for index = 0, count - 1 do
		local x = (index + 0.5) * across
		local low = index % 2 == 0
		local reach = math.min(across * 0.98, tall * 0.8)
		local foot = tall * (if low then 0.8 else 0.6)
		pool(board, first, x, foot, reach, tall * 0.3, 0.92)
		local thick = math.max(tall * 0.022, 1)
		local head = tall * (if low then 0.2 else 0.1)
		box(board, "Post", first:Lerp(second, 0.45), x - thick * 0.5, head, thick, foot - head)
		box(
			board,
			"Head",
			WHITE:Lerp(first, 0.35),
			x - tall * 0.05,
			head - tall * 0.02,
			tall * 0.1,
			tall * 0.055,
			99
		)
	end
end

--[[ A coat of paint as a small board one has tried it on: each pattern by the way it is laid on (Util/GunPaint). ]]
function ThingPicture.coat(parent: GuiObject, paint: any, wide: number, tall: number)
	local first, second = paint.first, paint.second
	local pattern = paint.pattern
	local board = Widgets.frame(parent, "Coat", if pattern == "Solid" then first else WHITE, 0)
	board.Size = UDim2.fromOffset(wide, tall)
	board.ClipsDescendants = true
	Widgets.round(board, 4)
	local own = PATTERNS[pattern]
	if own then
		own(board, first, second, wide, tall)
		return
	end
	local gradient = Instance.new("UIGradient")
	if pattern == "Tiger" then
		local keys = {}
		-- Stripes that are not all as wide as each other.
		local edges = { 0, 0.09, 0.2, 0.26, 0.4, 0.5, 0.6, 0.67, 0.82, 0.9 }
		for index, at in edges do
			local color = if index % 2 == 1 then first else second
			local to = if edges[index + 1] then edges[index + 1] - 0.012 else 1
			table.insert(keys, ColorSequenceKeypoint.new(at, color))
			table.insert(keys, ColorSequenceKeypoint.new(to, color))
		end
		gradient.Color = ColorSequence.new(keys)
		gradient.Rotation = 24
	elseif pattern == "Gold" then
		gradient.Color = band(
			{ 0, first:Lerp(rgb(80, 46, 10), 0.4) },
			{ 0.35, first },
			{ 0.5, rgb(255, 244, 200) },
			{ 0.65, first },
			{ 1, first:Lerp(rgb(80, 46, 10), 0.5) }
		)
		gradient.Rotation = 20
	elseif pattern == "Solid" then
		-- A little light from above, as on everything here.
		gradient.Color = ColorSequence.new(WHITE, rgb(206, 200, 192))
		gradient.Rotation = 90
	else
		gradient.Color = ColorSequence.new(first)
	end
	gradient.Parent = board
	if pattern ~= "Blotch" and pattern ~= "Wally" then
		return
	end
	--[[ Patches of the other color. Always the same ones, so that a paint is known again by its board. ]]
	for index = 0, 6 do
		local x, y = ((index * 37 + 11) % 100) / 100, ((index * 59 + 23) % 100) / 100
		if pattern == "Blotch" then
			local size = 0.2 + ((index * 31) % 17) / 100
			local spot = Widgets.frame(board, "Spot", second, 0)
			spot.Position = UDim2.fromOffset(x * wide * 0.8, y * tall * 0.72)
			spot.Size = UDim2.fromOffset(wide * size, tall * size * 0.9)
			Widgets.round(spot, 7)
		elseif index < 6 then
			-- A walrus as one would dab him on: a head, and two tusks under it.
			local size = tall * 0.3
			local left = (index % 3 + 0.5) / 3 * wide - size * 0.5
			local top = (if index < 3 then 0.12 else 0.56) * tall
			local head = Widgets.frame(board, "Head", second, 0)
			head.Position = UDim2.fromOffset(left, top)
			head.Size = UDim2.fromOffset(size, size * 0.72)
			Widgets.round(head)
			for side = 0, 1 do
				local tusk = Widgets.frame(board, "Tusk", second, 0)
				tusk.Position = UDim2.fromOffset(left + size * (0.27 + side * 0.32), top + size * 0.7)
				tusk.Size = UDim2.fromOffset(math.max(size * 0.13, 2), size * 0.4)
			end
		end
	end
end

-- ── charms ──────────────────────────────────────────────────────────────────

--[[ A charm, as it hangs on the board of the workbench, in a small world of its own. The second answer is whether it
     is only the lump that stands in for a charm nobody has made. ]]
function ThingPicture.hang(parent: GuiObject, id: string): (ViewportFrame, boolean)
	local window = Instance.new("ViewportFrame")
	window.Name = "Charm"
	window.BackgroundColor3 = BOARD
	window.BackgroundTransparency = 1
	window.BorderSizePixel = 0
	window.Size = UDim2.fromScale(1, 1)
	window.Ambient = rgb(150, 142, 130)
	window.LightColor = rgb(255, 240, 214)
	window.ZIndex = 2
	window.Parent = parent
	local world = Instance.new("WorldModel")
	world.Parent = window
	local camera = Instance.new("Camera")
	camera.FieldOfView = LENS
	camera.Parent = window
	window.CurrentCamera = camera
	local piece = Pieces.take(SmithPieces.Charm .. id, world)
	Pieces.put(piece, CFrame.identity)
	local low, high = Pieces.box(piece)
	local middle, size = (low + high) * 0.5, high - low
	local round = math.max(size.Magnitude * 0.5, 0.05)
	local away = round * 1.12 / math.tan(math.rad(LENS) * 0.5)
	local from = Vector3.new(0.75, 0.3, 0.8).Unit
	local eye = CFrame.lookAt(middle + from * away, middle)
	camera.CFrame = eye
	window.LightDirection = eye:VectorToWorldSpace(Vector3.new(-0.4, -0.8, -0.7)).Unit
	return window, piece:FindFirstChild("Lump") ~= nil
end

--[[ The season's charms as drawings, on a square of 100 by 100. `b` is a box on it: color, left, top, width, height,
     how round. What glows has a pool of light behind it. ]]
type Box = (Color3, number, number, number, number, number?) -> Frame
local BRASS, STEEL, SOOT = rgb(202, 158, 78), rgb(150, 154, 160), rgb(44, 42, 42)
local FLAME, EMBER = rgb(255, 226, 150), rgb(250, 156, 52)

local DRAWN: { [string]: (b: Box, square: Frame, s: number) -> () } = {
	Matchbox = function(b, _square, s)
		b(rgb(226, 208, 170), 27, 26, 46, 24, 2)
		for index = 0, 4 do
			b(rgb(214, 178, 116), 32 + index * 8, 24, 3, 24)
			b(rgb(178, 44, 34), 31 + index * 8, 18, 5.5, 8, 99)
		end
		shade(b(rgb(176, 48, 36), 22, 38, 56, 46, 3), 90, WHITE, rgb(200, 180, 170))
		b(rgb(240, 214, 150), 30, 47, 40, 22, 2)
		b(EMBER, 45, 50, 10, 15, 99)
		b(FLAME, 47.5, 56, 5, 8, 99)
		b(rgb(70, 40, 30), 22, 76, 56, 6).BackgroundTransparency = 0.2 / math.max(s, 1)
	end,
	Candle = function(b, square, s)
		pool(square, FLAME, 50 * s, 34 * s, 64 * s, 64 * s, 0.8)
		b(EMBER, 44, 20, 12, 26, 99)
		b(FLAME, 46.5, 28, 7, 17, 99)
		b(SOOT, 49, 43, 2, 8)
		shade(b(rgb(240, 224, 186), 37, 48, 26, 32, 4), 0, WHITE, rgb(206, 178, 140))
		b(rgb(250, 238, 206), 39, 48, 6, 20, 99)
		shade(b(STEEL, 24, 76, 52, 9, 99), 90, WHITE, rgb(120, 116, 112))
		b(STEEL, 72, 70, 12, 12, 99)
		b(DARK, 75.5, 73.5, 5, 5, 99)
	end,
	Cassette = function(b, _square, _s)
		shade(b(rgb(66, 68, 76), 14, 28, 72, 48, 5), 90, WHITE, rgb(150, 150, 156))
		b(rgb(230, 218, 184), 20, 33, 60, 25, 2)
		b(rgb(196, 80, 44), 20, 33, 60, 5)
		b(rgb(110, 98, 74), 26, 41, 34, 2)
		b(rgb(24, 24, 28), 31, 45, 38, 12, 99)
		for _, x in { 34, 57 } do
			b(rgb(236, 232, 222), x, 46.5, 9, 9, 99)
			b(rgb(24, 24, 28), x + 3, 49.5, 3, 3, 99)
		end
		b(rgb(38, 40, 46), 30, 64, 40, 12, 2)
	end,
	LittleFlashlight = function(b, square, s)
		pool(square, FLAME, 24 * s, 50 * s, 46 * s, 46 * s, 0.8)
		shade(b(rgb(74, 78, 86), 40, 41, 46, 18, 3), 90, rgb(255, 255, 255), rgb(120, 120, 126))
		shade(b(rgb(98, 102, 110), 26, 35, 18, 30, 3), 90, WHITE, rgb(120, 120, 126))
		b(FLAME, 22, 37, 6, 26, 99)
		b(rgb(214, 74, 40), 57, 38, 9, 5, 2)
		for index = 0, 3 do
			b(rgb(40, 42, 48), 68 + index * 4, 42, 1.6, 16)
		end
	end,
	OldKey = function(b, _square, _s)
		b(BRASS, 20, 26, 30, 30, 99)
		b(DARK, 28, 34, 14, 14, 99)
		shade(b(BRASS, 46, 37, 38, 8, 2), 90, WHITE, rgb(176, 150, 110))
		b(BRASS, 70, 43, 5, 14)
		b(BRASS, 78, 43, 5, 10)
		b(UITheme.Shop.String, 34, 54, 1.6, 12)
		b(SMITH.Paper, 22, 64, 28, 20, 3)
		b(SMITH.Ink, 33, 66.5, 4, 4, 99)
		b(SMITH.InkSoft, 28, 74, 16, 2)
		b(SMITH.InkSoft, 28, 78, 11, 2)
	end,
	LittleTv = function(b, square, s)
		line(square, STEEL, 46 * s, 34 * s, 32 * s, 14 * s, 2 * s)
		line(square, STEEL, 54 * s, 34 * s, 70 * s, 16 * s, 2 * s)
		b(rgb(106, 104, 100), 26, 78, 6, 7)
		b(rgb(106, 104, 100), 68, 78, 6, 7)
		shade(b(rgb(134, 128, 118), 18, 33, 64, 46, 6), 90, WHITE, rgb(140, 132, 124))
		b(rgb(28, 30, 34), 23, 38, 42, 36, 6)
		local glass = b(rgb(190, 218, 236), 25.5, 40.5, 37, 31, 5)
		shade(glass, 60, WHITE, rgb(110, 146, 176))
		for index = 0, 4 do
			b(rgb(236, 244, 250), 27, 44 + index * 5.6, 34, 1.4).BackgroundTransparency = 0.45
		end
		b(rgb(40, 38, 36), 69, 42, 8, 8, 99)
		b(rgb(40, 38, 36), 69, 55, 8, 8, 99)
	end,
	StreetLamp = function(b, square, s)
		pool(square, FLAME, 66 * s, 34 * s, 62 * s, 62 * s, 0.8)
		pool(square, FLAME, 62 * s, 86 * s, 62 * s, 12 * s, 0.8)
		b(rgb(74, 80, 84), 34, 18, 5, 66, 2)
		b(rgb(74, 80, 84), 27, 80, 19, 6, 2)
		b(rgb(74, 80, 84), 34, 18, 32, 4.5, 2)
		b(rgb(96, 102, 106), 56, 20, 22, 9, 4)
		b(FLAME, 59, 28, 16, 6, 99)
	end,
	SleepyWally = function(b, _square, _s)
		local HIDE, MUZZLE = rgb(126, 92, 70), rgb(186, 152, 120)
		shade(b(HIDE, 25, 32, 50, 46, 99), 90, WHITE, rgb(186, 172, 162))
		b(rgb(252, 244, 224), 40, 68, 5, 18, 3)
		b(rgb(252, 244, 224), 55, 68, 5, 18, 3)
		b(MUZZLE, 32, 54, 20, 17, 99)
		b(MUZZLE, 48, 54, 20, 17, 99)
		b(rgb(40, 30, 26), 45, 51, 10, 7, 99)
		b(rgb(40, 30, 26), 35, 47, 9, 2.4, 99)
		b(rgb(40, 30, 26), 56, 47, 9, 2.4, 99)
		b(rgb(70, 92, 140), 27, 21, 46, 18, 8)
		b(rgb(70, 92, 140), 60, 16, 22, 12, 6)
		b(rgb(236, 230, 214), 24, 34, 52, 7, 99)
		b(rgb(236, 230, 214), 77, 18, 11, 11, 99)
	end,
}

local function drawCharm(parent: GuiObject, id: string, wide: number, tall: number)
	local side = math.min(wide, tall)
	local s = side / 100
	local square = box(parent, "Square", BOARD, (wide - side) * 0.5, (tall - side) * 0.5, side, side)
	square.BackgroundTransparency = 1
	-- The cord it hangs from.
	box(square, "Cord", rgb(74, 62, 48), 49 * s, 0, math.max(2 * s, 1), 26 * s)
	DRAWN[id](function(color, x, y, w, h, round)
		return box(
			square,
			"Part",
			color,
			x * s,
			y * s,
			w * s,
			h * s,
			if round then math.max(round * s, 1) else nil
		)
	end, square, s)
end

-- ── what goes on a player ───────────────────────────────────────────────────

local function written(
	parent: GuiObject,
	text: string,
	font: Enum.Font,
	color: Color3,
	x: number,
	y: number,
	wide: number,
	tall: number,
	most: number
): TextLabel
	local word = Widgets.label(parent, "Word", font, most, color)
	word.TextXAlignment = Enum.TextXAlignment.Center
	word.Position = UDim2.fromOffset(x, y)
	word.Size = UDim2.fromOffset(wide, tall)
	word.Text = text
	word.TextTruncate = Enum.TextTruncate.AtEnd
	ShopTag.fit(word, wide, math.floor(most), 9)
	return word
end

-- A wall in the dark, brick by brick, for something that is about light.
local function wall(parent: GuiObject, wide: number, tall: number)
	local ground = box(parent, "Wall", rgb(34, 29, 27), 0, 0, wide, tall, 4)
	ground.ClipsDescendants = true
	local high = math.max(tall / 7, 9)
	local row = 0
	while row * high < tall do
		local seam = box(ground, "Seam", rgb(20, 17, 16), 0, row * high, wide, 1)
		seam.BackgroundTransparency = 0.2
		local step = high * 2.2
		local x = if row % 2 == 0 then step * 0.5 else step
		while x < wide do
			box(ground, "Joint", rgb(20, 17, 16), x, row * high, 1, math.min(high, tall - row * high)).BackgroundTransparency =
				0.3
			x += step
		end
		row += 1
	end
	return ground
end

local LOOKS: { [string]: (parent: Frame, look: any, wide: number, tall: number) -> (() -> ())? } = {}

function LOOKS.Color(parent, look, wide, tall)
	local ground = box(parent, "Ground", DARK, 0, 0, wide, tall, 4)
	shade(ground, 90, WHITE, rgb(176, 170, 160))
	local size = math.clamp(tall * 0.36, 14, 46)
	written(
		ground,
		string.upper(player.DisplayName),
		FONT.Heading,
		look.color,
		wide * 0.05,
		tall * 0.12,
		wide * 0.9,
		tall * 0.54,
		size
	)
	-- And the color by itself, as a stroke of it.
	box(ground, "Stroke", look.color, wide * 0.2, tall * 0.74, wide * 0.6, math.max(tall * 0.07, 3), 99)
	return nil
end

function LOOKS.Light(parent, look, wide, tall)
	local ground = wall(parent, wide, tall)
	local size = math.min(wide * 0.86, tall * 0.96)
	pool(ground, look.color, wide * 0.5, tall * 0.5, size, size, 0.96)
	local core = box(ground, "Core", WHITE:Lerp(look.color, 0.5), 0, 0, size * 0.2, size * 0.2, 999)
	core.Position = UDim2.fromOffset(wide * 0.5 - size * 0.1, tall * 0.5 - size * 0.1)
	core.BackgroundTransparency = 0.35
	return nil
end

--[[ A name to wear is a name tape: sewn on, with its stitches. Two words that would be too small in one line stand
     over each other. ]]
function LOOKS.Callsign(parent, look, wide, tall)
	local ground = box(parent, "Ground", DARK, 0, 0, wide, tall, 4)
	shade(ground, 90, WHITE, rgb(176, 170, 160))
	local high = math.min(tall * 0.76, wide * 0.5)
	local patch = box(ground, "Patch", rgb(88, 88, 58), wide * 0.05, (tall - high) * 0.5, wide * 0.9, high, 3)
	shade(patch, 90, WHITE, rgb(196, 192, 176))
	local across = wide * 0.9
	local dash, gap = 5, 4
	for _, y in { 3, high - 4.5 } do
		local x = 4
		while x + dash < across - 3 do
			box(patch, "Stitch", rgb(196, 182, 126), x, y, dash, 1.5)
			x += dash + gap
		end
	end
	local words = string.split(look.name, " ")
	local lines = { look.name }
	local size = math.clamp(high * 0.5, 10, 44)
	if #words > 1 and ShopTag.width(look.name, size, FONT.Stencil) > across * 0.88 then
		local half = math.ceil(#words / 2)
		lines = { table.concat(words, " ", 1, half), table.concat(words, " ", half + 1) }
	end
	local room = (high - 12) / #lines
	for index, text in lines do
		local word = Widgets.label(patch, "Word", FONT.Stencil, 12, rgb(226, 212, 160))
		word.TextXAlignment = Enum.TextXAlignment.Center
		word.Position = UDim2.fromOffset(across * 0.05, 6 + (index - 1) * room)
		word.Size = UDim2.fromOffset(across * 0.9, room)
		word.Text = text
		local most = math.floor(math.min(room * 0.8, size))
		local ink = ShopTag.width(text, most, FONT.Stencil)
		word.TextSize = math.max(math.min(most, math.floor(most * across * 0.88 / ink)), 8)
	end
	return nil
end

function LOOKS.Card(parent, look, wide, tall)
	local across = math.floor(math.min(wide, tall * 4 * 0.94))
	local place =
		box(parent, "Place", DARK, (wide - across) * 0.5, (tall - across / 4) * 0.5, across, across / 4)
	place.BackgroundTransparency = 1
	if across > 200 then
		local under = box(place, "Under", BLACK, 4, 6, across, across / 4, 6)
		under.BackgroundTransparency = 0.6
	end
	local ok, card = pcall(NameCard.new, place, across)
	if not ok then
		return nil
	end
	pcall(function()
		local info = table.clone(NameCard.of(player))
		info.card = look.id
		card:show(info)
		if across < 200 and card.live then
			card:live(false)
		end
	end)
	return function()
		pcall(card.destroy, card)
	end
end

-- ── Scrip ───────────────────────────────────────────────────────────────────

--[[ Ration coupons, a few of them on top of each other, with how many on the one in front. ]]
local function drawScrip(parent: GuiObject, amount: string, wide: number, tall: number)
	local across = math.min(wide * 0.78, tall * 1.18)
	local high = across * 0.56
	local x, y = wide * 0.5, tall * 0.52
	for index, turn in { -11, 7, -2 } do
		local color = if index == 3 then rgb(222, 178, 96) else rgb(168, 126, 62)
		local slip = Widgets.frame(parent, "Slip", color, 0)
		slip.AnchorPoint = Vector2.new(0.5, 0.5)
		slip.Position = UDim2.fromOffset(x + (index - 3) * across * 0.02, y - (3 - index) * high * 0.07)
		slip.Size = UDim2.fromOffset(across, high)
		slip.Rotation = turn
		Widgets.round(slip, 3)
		shade(slip, 90, WHITE, rgb(214, 200, 180))
		if index == 3 then
			local inner = box(slip, "Inner", color, 3, 3, across - 6, high - 6, 2)
			inner.BackgroundTransparency = 1
			Widgets.stroke(inner, rgb(112, 72, 26), if across > 120 then 2 else 1).Transparency = 0.25
			local text = if amount ~= ""
				then ProgressionConfig.CurrencySymbol .. " " .. amount
				else ProgressionConfig.CurrencySymbol
			local word = Widgets.label(slip, "Word", FONT.Stencil, 20, rgb(74, 42, 12))
			word.TextXAlignment = Enum.TextXAlignment.Center
			word.Size = UDim2.new(1, 0, 1, math.floor(high * 0.08))
			word.Text = text
			local most = math.floor(high * 0.56)
			local ink = ShopTag.width(text, most, FONT.Stencil)
			word.TextSize = math.max(math.min(most, math.floor(most * (across - 12) / ink)), 9)
		end
	end
end

-- ── the picture ─────────────────────────────────────────────────────────────

--[[ `flat` draws the season's charms instead of building them: for a row of many small ones. ]]
function ThingPicture.new(parent: GuiObject, options: { flat: boolean? }?): Picture
	local flat = options ~= nil and options.flat == true
	local frame = Widgets.frame(parent, "Picture", DARK, 1)
	frame.Size = UDim2.fromScale(1, 1)
	local shown: { kind: string, id: string }? = nil
	local wide, tall = 0, 0
	local told = false
	local undo: (() -> ())? = nil

	local function clear()
		if undo then
			undo()
			undo = nil
		end
		frame:ClearAllChildren()
	end

	local function draw()
		clear()
		if not shown or wide < 8 or tall < 8 then
			return
		end
		local kind, id = shown.kind, shown.id
		if kind == "Paint" then
			local paint = GunsmithConfig.Paints[id]
			if paint then
				ThingPicture.coat(frame, paint, wide, tall)
			end
		elseif kind == "Charm" then
			if flat and DRAWN[id] then
				drawCharm(frame, id, wide, tall)
				return
			end
			local ok, window, lump = pcall(ThingPicture.hang, frame, id)
			if (not ok or lump) and DRAWN[id] then
				frame:ClearAllChildren()
				drawCharm(frame, id, wide, tall)
			elseif not ok then
				warn("[ThingPicture] the charm " .. id .. " could not be shown: " .. tostring(window))
			end
		elseif kind == "Look" then
			local look = LookConfig.get(id)
			local make = if look then LOOKS[look.kind] else nil
			if look and make then
				undo = make(frame, look, wide, tall)
			end
		elseif kind == "Scrip" then
			drawScrip(frame, id, wide, tall)
		end
	end

	local function measure()
		if told then
			return
		end
		local factor = ScaleLayer.getFactor()
		local size = frame.AbsoluteSize / (if factor > 0 then factor else 1)
		local w, h = math.floor(size.X + 0.5), math.floor(size.Y + 0.5)
		if w ~= wide or h ~= tall then
			wide, tall = w, h
			draw()
		end
	end
	frame:GetPropertyChangedSignal("AbsoluteSize"):Connect(measure)

	local picture = {} :: any
	picture.frame = frame
	-- (Asked with a dot or with a colon: both are how things are called in this folder.)
	function picture.set(...: any)
		local kind, id = ...
		if kind == picture then
			_, kind, id = ...
		end
		local wanted = if id == nil then "" else tostring(id)
		if shown and shown.kind == kind and shown.id == wanted then
			return
		end
		shown = { kind = kind, id = wanted }
		measure()
		draw()
	end
	function picture.resize(...: any)
		local w, h = ...
		if w == picture then
			_, w, h = ...
		end
		told = true
		if w ~= wide or h ~= tall then
			wide, tall = w, h
			draw()
		end
	end
	function picture.destroy()
		shown = nil
		clear()
		frame:Destroy()
	end
	return picture
end

-- For whoever has something to say about a thing: what it is called and what it is for.
local KIND = table.freeze({
	Card = "A NAME CARD",
	Color = "A COLOR FOR YOUR NAME",
	Light = "A COLOR FOR YOUR FLASHLIGHT",
	Callsign = "A NAME TO WEAR",
})

function ThingPicture.words(kind: string, id: string?, amount: number?): (string, string)
	if kind == "Scrip" then
		return string.format("%s %d", ProgressionConfig.CurrencySymbol, amount or 0),
			string.upper(ProgressionConfig.CurrencyName)
	elseif kind == "Paint" then
		local paint = GunsmithConfig.Paints[id or ""]
		return if paint then paint.name else "", "PAINT FOR ALL YOUR GUNS"
	elseif kind == "Charm" then
		local charm = GunsmithConfig.Charms[id or ""]
		return if charm then charm.name else "", "A CHARM FOR ANY GUN"
	end
	local look = LookConfig.get(id)
	return if look then look.name else "", if look then KIND[look.kind] or "" else ""
end

return ThingPicture
