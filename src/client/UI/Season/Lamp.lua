--!nonstrict
--[[
	Lamp — one street lamp of THE LONG NIGHT with everything that is about it: the house behind it, the post, the light it
	throws on the wet road, and what hangs from it on a string.

	── LIGHT WITHOUT A PICTURE ─────────────────────────────────────────────────
	A frame can fade one way only. So the cone is a pile of thin bands, each a little wider and a little weaker than the
	one above it, and each fading out to both sides: seen together they have no edge anywhere. What the road gives back
	is the same upside down and broken into pieces, because the road is wet. Bands that lie on each other have to meet to
	the pixel, or a bright or a dark line stands between them, so every height here goes through `snap`.

	── HOW BRIGHT ──────────────────────────────────────────────────────────────
	One number, `level`, and everything goes by it: the bulb, the cone, the road, the windows somebody has a light on
	behind, the paper on the string. 0 is a gray post in the rain, and then the cone is not drawn at all.

	── THREE LAYERS ────────────────────────────────────────────────────────────
	The house, the lamp and the paper go into layers of their own (UI/Season/Street has them), so that the light of one
	lamp falls on its neighbor's house and never on a gift, and the rain falls behind the paper that one reads.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ProgressionConfig = require(Shared.Config.ProgressionConfig)
local UITheme = require(Shared.Config.UITheme)

local GamepadFocus = require(script.Parent.Parent.GamepadFocus)
local ShopTag = require(script.Parent.Parent.ShopTag)
local ThingPicture = require(script.Parent.Parent.ThingPicture)
local Widgets = require(script.Parent.Parent.Widgets)

local FONT = UITheme.Font
local SHOP = UITheme.Shop
local SMITH = UITheme.Gunsmith

local rgb = Color3.fromRGB
local WHITE, BLACK = Color3.new(1, 1, 1), Color3.new()

local LIGHT = rgb(255, 190, 104)
local GLASS, GLASS_OFF = rgb(255, 238, 196), rgb(58, 62, 68)
local IRON, IRON_LIT, IRON_OFF = rgb(40, 43, 46), rgb(96, 84, 64), rgb(62, 67, 73)
local PANE, PANE_LIT = rgb(23, 27, 35), rgb(246, 178, 86)
-- Round the paper that lies on the card.
local PICKED = rgb(255, 240, 200)
local PAPER_OFF = rgb(118, 117, 113)
local KRAFT, KRAFT_OFF = rgb(196, 158, 104), rgb(104, 99, 92)
-- Four kinds of house, none of them a color one would name by day.
local HOUSES = { rgb(36, 32, 36), rgb(43, 35, 34), rgb(31, 34, 39), rgb(40, 38, 33) }

export type Spec = {
	cell: number, -- how far it is from one lamp to the next
	tall: number, -- all of the street, from the top of the glass to its foot
	head: number, -- the arm, from the top
	ground: number, -- where the post stands
	kerb: number, -- where the road begins
	tagWide: number,
	tagTall: number,
	moreTall: number,
	string: number, -- from the arm to the first paper
	gap: number, -- between the two
	compact: boolean,
	snap: (number) -> number,
	lead: number, -- before the first of them
}

export type State = "dark" | "waiting" | "yours" | "price" | "far"

local Lamp = {}
Lamp.__index = Lamp

-- ── small helpers ───────────────────────────────────────────────────────────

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

local function shade(frame: GuiObject, rotation: number, from: Color3, to: Color3)
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = rotation
	gradient.Color = ColorSequence.new(from, to)
	gradient.Parent = frame
end

--[[ Out to nothing at both ends, most in the middle. One sequence for all of them. ]]
local SIDES = (function(): NumberSequence
	local keys = {}
	for at = 0, 12 do
		local out = math.abs(at / 12 - 0.5) * 2
		table.insert(keys, NumberSequenceKeypoint.new(at / 12, 1 - (1 - out * out) ^ 2))
	end
	return NumberSequence.new(keys)
end)()

local function soft(frame: GuiObject)
	local gradient = Instance.new("UIGradient")
	gradient.Transparency = SIDES
	gradient.Parent = frame
end

-- Always the same street: the same number for the same house and the same question.
local function chance(index: number, question: number): number
	local value = math.sin(index * 12.9898 + question * 78.233) * 43758.5453
	return value - math.floor(value)
end

-- ── the house ───────────────────────────────────────────────────────────────

--[[ Drawn by its number, so that the street is the same street every time. What is lit in it when its lamp is goes
     into `lit`: a pane, and the color it has then. ]]
local function house(layer: Instance, index: number, x: number, spec: Spec, lit: { any })
	local cell, ground = spec.cell, spec.ground
	local floors = 3 + math.floor(chance(index, 1) * 2.99)
	local storey = (ground - spec.head * 0.55) / 5.4
	local tall = storey * floors + storey * 0.62
	local wide = cell * (if chance(index, 2) > 0.8 then 0.9 else 1)
	local top = ground - tall
	local color = HOUSES[1 + math.floor(chance(index, 3) * 3.99)]
	local body = Widgets.frame(layer, "House", color, 1)
	body.Position = UDim2.fromOffset(x, top)
	body.Size = UDim2.fromOffset(cell, tall)

	-- What stands on the roof goes first, so that the wall is in front of it.
	local roof = math.floor(chance(index, 4) * 5)
	if roof == 0 then
		for _, at in { 0.18, 0.66 } do
			box(
				body,
				"Chimney",
				color:Lerp(BLACK, 0.25),
				wide * at,
				-storey * 0.34,
				wide * 0.13,
				storey * 0.5
			)
			box(body, "Cap", color:Lerp(BLACK, 0.45), wide * at - 2, -storey * 0.36, wide * 0.13 + 4, 4)
		end
	elseif roof == 1 then
		-- A tank on its legs.
		local dark = color:Lerp(BLACK, 0.4)
		box(body, "Leg", dark, wide * 0.52, -storey * 0.4, 3, storey * 0.5)
		box(body, "Leg", dark, wide * 0.8, -storey * 0.4, 3, storey * 0.5)
		box(body, "Tank", dark, wide * 0.46, -storey * 0.95, wide * 0.44, storey * 0.62, 4)
		box(body, "Lid", dark:Lerp(BLACK, 0.3), wide * 0.43, -storey * 1.02, wide * 0.5, storey * 0.12, 3)
	elseif roof == 2 then
		-- An aerial, for television nobody sends any more.
		local dark = color:Lerp(BLACK, 0.35)
		box(body, "Mast", dark, wide * 0.3, -storey * 0.9, 2, storey)
		for bar = 0, 3 do
			local across = wide * (0.3 - bar * 0.05)
			box(body, "Bar", dark, wide * 0.3 - across * 0.5, -storey * (0.86 - bar * 0.13), across, 1.5)
		end
	elseif roof == 3 then
		-- A gable: a square on its corner, the lower half of it behind the wall.
		local side = wide * 0.62
		local gable =
			box(body, "Gable", color:Lerp(BLACK, 0.12), wide * 0.5 - side * 0.5, -side * 0.5, side, side)
		gable.Rotation = 45
	end

	local wall = box(body, "Wall", color, 0, 0, wide, tall)
	shade(wall, 90, rgb(206, 208, 224), WHITE)
	box(wall, "Cornice", color:Lerp(BLACK, 0.4), -2, 0, wide + 4, 5)
	box(wall, "CorniceEdge", color:Lerp(WHITE, 0.12), -2, 0, wide + 4, 1)
	if wide < cell then
		-- The alley between it and the next one.
		box(body, "Alley", rgb(12, 12, 16), wide, storey * 0.4, cell - wide, tall - storey * 0.4)
	end

	-- ── its windows ──
	local columns = if spec.compact or cell < 140 then 2 else 3
	local paneWide = wide / (columns * 1.75)
	local paneTall = storey * 0.5
	--[[ One or two of them have a light on when the lamp has. The papers hang before the middle of the wall, so
	     they are looked for where one can see them: at its edges, and high up. ]]
	local first = math.floor(chance(index, 5) * 2)
	local on = { [first * (columns - 1) + 1] = true }
	if chance(index, 6) > 0.35 then
		on[(floors - 2) * columns + (if first == 0 then columns else 1)] = true
	end
	local at = 0
	for floor = 0, floors - 2 do
		for column = 0, columns - 1 do
			at += 1
			local left = wide * (column + 0.5) / columns - paneWide * 0.5
			local up = storey * (floor + 0.42)
			local pane = box(wall, "Window", PANE, left, up, paneWide, paneTall)
			local sill =
				box(wall, "Sill", color:Lerp(WHITE, 0.09), left - 3, up + paneTall, paneWide + 6, 2.5)
			local cross = color:Lerp(BLACK, 0.35)
			if on[at] then
				local warm = PANE_LIT:Lerp(rgb(255, 214, 150), chance(index, at + 20) * 0.7)
				table.insert(lit, { pane, PANE, warm })
				table.insert(lit, { sill, sill.BackgroundColor3, warm:Lerp(BLACK, 0.45) })
				-- A curtain, half drawn, or somebody standing there.
				if chance(index, at + 40) > 0.5 then
					local curtain = box(pane, "Curtain", rgb(120, 62, 30), 0, 0, paneWide * 0.34, paneTall)
					curtain.BackgroundTransparency = 0.45
				else
					local shoulders = box(
						pane,
						"Somebody",
						rgb(30, 18, 12),
						paneWide * 0.26,
						paneTall * 0.68,
						paneWide * 0.5,
						paneTall * 0.32,
						4
					)
					shoulders.BackgroundTransparency = 0.25
					local face = box(
						pane,
						"SomebodyHead",
						rgb(30, 18, 12),
						paneWide * 0.39,
						paneTall * 0.42,
						paneWide * 0.24,
						paneWide * 0.28,
						99
					)
					face.BackgroundTransparency = 0.25
				end
			elseif chance(index, at + 60) > 0.72 then
				-- Boarded up.
				for plank = 0, 1 do
					box(
						wall,
						"Board",
						color:Lerp(rgb(92, 70, 48), 0.4),
						left - 3,
						up + paneTall * (0.2 + plank * 0.42),
						paneWide + 6,
						paneTall * 0.17
					)
				end
			else
				-- What is left of the sky in the glass.
				box(pane, "Sky", rgb(66, 76, 94), 1, 1, paneWide - 2, paneTall * 0.3).BackgroundTransparency =
					0.72
			end
			box(wall, "Cross", cross, left + paneWide * 0.5 - 0.75, up, 1.5, paneTall)
			box(wall, "Cross", cross, left, up + paneTall * 0.46, paneWide, 1.5)
		end
	end

	-- ── and its ground floor: a door, or a shop that is shut ──
	local low = storey * 0.94
	local dark = color:Lerp(BLACK, 0.5)
	if chance(index, 7) > 0.5 then
		local shutter =
			box(wall, "Shutter", rgb(48, 50, 54), wide * 0.1, tall - low * 0.82, wide * 0.56, low * 0.68)
		for slat = 1, 5 do
			box(shutter, "Slat", rgb(30, 32, 36), 0, low * 0.68 * slat / 6, wide * 0.56, 1.5)
		end
		local awning = box(
			wall,
			"Awning",
			color:Lerp(rgb(110, 40, 30), 0.35),
			wide * 0.06,
			tall - low,
			wide * 0.64,
			low * 0.16
		)
		shade(awning, 90, WHITE, rgb(150, 146, 146))
		box(wall, "Door", dark, wide * 0.76, tall - low * 0.8, wide * 0.17, low * 0.8)
	else
		local left = if chance(index, 8) > 0.5 then 0.14 else 0.6
		box(
			wall,
			"Frame",
			color:Lerp(WHITE, 0.07),
			wide * left - 4,
			tall - low * 0.9,
			wide * 0.24 + 8,
			low * 0.9
		)
		local door = box(wall, "Door", dark, wide * left, tall - low * 0.82, wide * 0.24, low * 0.82)
		box(door, "Light", PANE, wide * 0.05, low * 0.1, wide * 0.14, low * 0.2)
		box(door, "Knob", SHOP.Plate, wide * 0.18, low * 0.46, 3, 3, 2)
		local other = if left < 0.4 then 0.52 else 0.12
		box(wall, "Window", PANE, wide * other, tall - low * 0.78, wide * 0.3, low * 0.4)
		box(wall, "Sill", color:Lerp(WHITE, 0.09), wide * other - 3, tall - low * 0.38, wide * 0.3 + 6, 2.5)
	end
	-- Darker toward the street, where no light from above gets to.
	local foot = box(wall, "Foot", BLACK, 0, tall - storey * 1.6, wide, storey * 1.6)
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 90
	gradient.Transparency = NumberSequence.new(1, 0.45)
	gradient.Parent = foot
	return body
end

-- ── a paper on the string ───────────────────────────────────────────────────

--[[ The size a paper's words are set in, and whether they take two lines: a name that fits on one only in type too small
     to be read, as on a phone. ]]
local LEAST = 10
local TWO_LINES = 9

local function fit(text: string, wide: number, compact: boolean): (number, boolean)
	local most = if compact then 14 else 16
	local size = math.min(most, math.floor(most * (wide - 8) / ShopTag.width(text, most, FONT.Stencil)))
	if size >= LEAST then
		return size, false
	end
	return LEAST + 1, true
end

local function nameOf(gift: any): string
	return (ThingPicture.words(gift.kind, gift.id, gift.amount))
end

local function paper(self: any, gift: any, more: boolean, y: number, wide: number, tall: number)
	local spec = self.spec
	local button = Widgets.button(self.pivot, if more then "More" else "Gift")
	button.AnchorPoint = Vector2.new(0.5, 0)
	button.Position = UDim2.new(0.5, 0, 0.5, y)
	button.Size = UDim2.fromOffset(wide, tall)
	button.ZIndex = 3
	local under = box(button, "Shadow", SMITH.Shadow, 3, 4, wide, tall, 4)
	under.BackgroundTransparency = 0.55
	local sheet = box(button, "Paper", if more then KRAFT else SMITH.Paper, 0, 0, wide, tall, 4)
	shade(sheet, 90, WHITE, SMITH.PaperFoot)
	local edge = Widgets.stroke(sheet, PICKED, 3.5)
	edge.Enabled = false
	local hole = box(sheet, "Hole", SMITH.Ink, wide * 0.5 - 3, 3.5, 6, 6, 99)
	hole.BackgroundTransparency = 0.15

	local pad = if spec.compact then 5 else 7
	local line = if spec.compact then 17 else 20
	if gift.kind ~= "Scrip" and select(2, fit(nameOf(gift), wide, spec.compact)) then
		line += TWO_LINES
	end
	local high = tall - 12 - line
	local window = box(sheet, "Window", SMITH.Rule, pad, 12, wide - pad * 2, high, 3)
	window.BackgroundTransparency = if gift.kind == "Charm" or gift.kind == "Scrip" then 0.45 else 1
	local picture = ThingPicture.new(window, { flat = true })
	picture.resize(wide - pad * 2, high)
	picture.set(gift.kind, gift.id or gift.amount)
	local veil = box(sheet, "Veil", rgb(96, 97, 98), pad, 12, wide - pad * 2, high, 3)
	veil.BackgroundTransparency = 1
	veil.ZIndex = 4

	-- The strip along its foot says the one thing there is to know: the price, or that it is there to be taken.
	local strip = box(sheet, "Strip", SMITH.TapeOpen, 0, tall - line - 1, wide, line + 1, 4)
	strip.BackgroundTransparency = 1
	local word = Widgets.label(sheet, "Word", FONT.Stencil, if spec.compact then 14 else 16, SMITH.Ink)
	word.TextXAlignment = Enum.TextXAlignment.Center
	word.Position = UDim2.fromOffset(2, tall - line + (if spec.compact then 1 else 1.5))
	word.Size = UDim2.fromOffset(wide - 4, line - 1)
	word.ZIndex = 5

	local stamp = ShopTag.Stamp.new(sheet, if spec.compact then 14 else 17, true)
	stamp.label.Position = UDim2.fromOffset(wide * 0.5, 12 + high * 0.5)
	stamp.label.ZIndex = 6
	stamp.label.BackgroundColor3 = SMITH.Paper
	stamp.label.BackgroundTransparency = 0.12
	stamp:set("YOURS", true)
	stamp.label.TextColor3 = SMITH.Label
	stamp.edge.Color = SMITH.Label
	stamp:show(false)

	return {
		button = button,
		sheet = sheet,
		edge = edge,
		veil = veil,
		strip = strip,
		word = word,
		stamp = stamp,
		picture = picture,
		gift = gift,
		more = more,
		wide = wide,
		state = "",
	}
end

-- ── the lamp ────────────────────────────────────────────────────────────────

--[[ `layers` has `houses`, `lamps` and `papers`. ]]
function Lamp.new(
	layers: any,
	index: number,
	definition: any,
	spec: Spec,
	onPress: (index: number, more: boolean) -> ()
)
	local cell, snap = spec.cell, spec.snap
	local x = spec.lead + (index - 1) * cell
	local self = setmetatable({
		index = index,
		spec = spec,
		level = -1,
		angle = 0,
		x = x,
		-- What the level is written to: { frame, how much of it there is with all of the light }.
		glow = {} :: { any },
		-- What only changes its color: { frame, dark, lit }.
		lit = {} :: { any },
		roots = {} :: { GuiObject },
	}, Lamp) :: any

	table.insert(self.roots, house(layers.houses, index, x, spec, self.lit))

	local place = Widgets.frame(layers.lamps, "Lamp", BLACK, 1)
	place.Position = UDim2.fromOffset(x, 0)
	place.Size = UDim2.fromOffset(cell, spec.tall)
	table.insert(self.roots, place)

	-- Where the light comes out, and where it falls.
	local bulbX = cell * 0.57
	local head = spec.head
	local bulbY = snap(head + (if spec.compact then 15 else 20))
	self.bulbX = bulbX

	--[[ Ninety pieces, and most lamps are out: they are made when the light first comes on, and not before. The post
	     stands before them whenever that is. ]]
	self.kindle = function()
		local beam = Widgets.frame(place, "Beam", BLACK, 1)
		beam.Size = UDim2.fromScale(1, 1)
		self.beam = beam
		--[[ An offset is a whole number, and at any scale but 1 that leaves a line between two bands. So these are placed by
		     share of the whole height, which may be any number. ]]
		local function light(
			name: string,
			w: number,
			y: number,
			h: number,
			most: number,
			color: Color3?
		): Frame
			local frame = Widgets.frame(beam, name, color or LIGHT, 1)
			frame.Position = UDim2.new(0, bulbX - w * 0.5, y / spec.tall, 0)
			frame.Size = UDim2.new(0, w, h / spec.tall, 0)
			soft(frame)
			table.insert(self.glow, { frame, most })
			return frame
		end
		-- Round the bulb: the air is full of water.
		for ring = 1, 11 do
			local size = cell * (1.2 - ring * 0.1)
			local halo = box(beam, "Halo", LIGHT, bulbX - size * 0.5, bulbY + 3 - size * 0.5, size, size, 999)
			halo.BackgroundTransparency = 1
			table.insert(self.glow, { halo, 0.008 + ring * 0.0052 })
		end
		--[[ The cone: a wide one that is hardly there, and a narrow bright one in it. It stays off the neighbor's, so that
		     one sees every lamp's own. ]]
		local bands = if spec.compact then 10 else 14
		local from = bulbY
		for number = 1, bands do
			local share = number / bands
			local to = if number == bands then snap(spec.kerb) else snap(bulbY + (spec.kerb - bulbY) * share)
			light("Cone", cell * (0.26 + 1.12 * share), from, to - from, 0.5 - 0.24 * share ^ 0.7)
			if share > 0.1 then
				light("Core", cell * (0.1 + 0.62 * share), from, to - from, 0.2 - 0.09 * share)
			end
			from = to
		end
		-- Where it falls on the pavement, and what the road gives back of it, in pieces.
		light("Pavement", cell * 1.5, snap(spec.ground), snap(spec.kerb) - snap(spec.ground), 0.5)
		light("Kerb", cell * 1.45, snap(spec.kerb), snap(3), 0.75, GLASS)
		local deep = spec.tall - spec.kerb
		-- All of it lies on a wet shine that has no gaps, or the pieces would be boards.
		local parts = 6
		from = snap(spec.kerb)
		for number = 1, parts do
			local to = snap(spec.kerb + deep * 0.8 * number / parts)
			light("Shine", cell * (1.3 - number * 0.11), from, to - from, 0.24 * (1 - (number - 1) / parts))
			from = to
		end
		local pieces = if spec.compact then 7 else 13
		local at = snap(spec.kerb) + snap(4)
		for number = 1, pieces do
			local share = number / pieces
			local high = snap(math.max(deep * 0.02, 3) * (0.6 + chance(index, number) * 0.7) + number * 0.75)
			local w = cell * (1.12 - 0.62 * share) * (0.6 + chance(index, number + 9) * 0.55)
			light("Wet", w, at, high, 0.42 * (1 - share) ^ 0.8 + 0.06)
			at += high + snap(1.5 + number * 0.4 + chance(index, number + 19) * 2.5)
		end
		-- The bulb itself, in the road.
		light("Glint", cell * 0.2, snap(spec.kerb) + snap(5), math.min(deep * 0.42, 90), 0.36, GLASS)
	end

	-- ── the post ──
	local thick = if spec.compact then 5 else 7
	local postX = cell * 0.1
	local iron = Widgets.frame(place, "Post", BLACK, 1)
	iron.Size = UDim2.fromScale(1, 1)
	iron.ZIndex = 2
	local function part(
		name: string,
		px: number,
		py: number,
		w: number,
		h: number,
		round: number?,
		lighter: number?
	)
		local off, on = IRON_OFF, if lighter then IRON_LIT:Lerp(LIGHT, lighter) else IRON
		local frame = box(iron, name, off, px, py, w, h, round)
		table.insert(self.lit, { frame, off, on })
		return frame
	end
	part("Shaft", postX, head + thick, thick, spec.ground - head - thick)
	-- The side of it that the light is on.
	local shine = part("Edge", postX + thick - 1.5, head + 20, 1.5, spec.ground - head - 34, nil, 0.4)
	soft(shine)
	shine:FindFirstChildOfClass("UIGradient").Rotation = 90
	part("Collar", postX - 2, spec.ground - (spec.ground - head) * 0.3, thick + 4, 5, 2)
	part("Base", postX - 4, spec.ground - 20, thick + 8, 14, 2)
	part("Foot", postX - 7, spec.ground - 7, thick + 14, 9, 3)
	part("Arm", postX, head, bulbX - postX + 3, thick - 1, 3)
	local brace = part("Brace", 0, 0, cell * 0.2, thick - 3)
	brace.AnchorPoint = Vector2.new(0.5, 0.5)
	brace.Position = UDim2.fromOffset(postX + cell * 0.095, head + cell * 0.095)
	brace.Rotation = -45
	local shadeWide = cell * 0.3
	part("Neck", bulbX - 4, head, 8, bulbY - head - 5, 2)
	part("ShadeTop", bulbX - shadeWide * 0.3, bulbY - 11, shadeWide * 0.6, 8, 4)
	part("Shade", bulbX - shadeWide * 0.5, bulbY - 6, shadeWide, 7, 3)
	local bulb = box(
		iron,
		"Bulb",
		GLASS_OFF,
		bulbX - shadeWide * 0.36,
		bulbY,
		shadeWide * 0.72,
		if spec.compact then 5 else 7,
		4
	)
	table.insert(self.lit, { bulb, GLASS_OFF, GLASS })
	self.bulb = bulb

	-- Its number, on enamel.
	local size = if spec.compact then 22 else 28
	local plate = box(
		iron,
		"Number",
		rgb(222, 216, 198),
		postX + thick * 0.5 - size * 0.62,
		-- (On a phone it hangs right over the foot, or the lower paper would lie on it.)
		if spec.compact then spec.ground - 22 - size else spec.ground - (spec.ground - head) * 0.23,
		size * 1.24,
		size,
		3
	)
	table.insert(self.lit, { plate, rgb(128, 130, 130), rgb(236, 222, 184) })
	local rim = box(plate, "Rim", BLACK, 2, 2, size * 1.24 - 4, size - 4, 2)
	rim.BackgroundTransparency = 1
	Widgets.stroke(rim, rgb(40, 52, 66), 1.5)
	local digits = Widgets.label(plate, "Digits", FONT.Heading, math.floor(size * 0.62), rgb(30, 40, 54))
	digits.TextXAlignment = Enum.TextXAlignment.Center
	digits.Size = UDim2.fromScale(1, 1)
	digits.Text = tostring(index)

	-- ── what hangs from it ──
	--[[ The string is held at the lamp, and what turns is this small frame there: what is in a turned frame turns
	     with it about its middle. ]]
	local pivot = Widgets.frame(layers.papers, "Hanging", BLACK, 1)
	pivot.AnchorPoint = Vector2.new(0.5, 0.5)
	pivot.Position = UDim2.fromOffset(x + bulbX, bulbY + 4)
	pivot.Size = UDim2.fromOffset(2, 2)
	self.pivot = pivot
	table.insert(self.roots, pivot)
	local function thread(y: number, h: number)
		local string_ = box(pivot, "String", SHOP.String, 0, y, 1.5, h)
		string_.AnchorPoint = Vector2.new(0.5, 0)
		string_.Position = UDim2.new(0.5, 0, 0.5, y)
		string_.ZIndex = 2
	end
	local y = spec.string
	thread(0, y + 8)
	self.gift = paper(self, definition.gift, false, y, spec.tagWide, spec.tagTall)
	if definition.also then
		-- Two things under one lamp: the second behind the first, a corner of it showing.
		local second = box(self.gift.button, "Second", SMITH.Paper, 5, -5, spec.tagWide, spec.tagTall, 4)
		second.ZIndex = 0
		second.Rotation = 4
		table.insert(self.lit, { second, PAPER_OFF, SMITH.Paper:Lerp(BLACK, 0.12) })
	end
	if definition.more then
		local low = y + spec.tagTall
		thread(low - 4, spec.gap + 12)
		self.more = paper(self, definition.more, true, low + spec.gap, spec.tagWide, spec.moreTall)
	end
	for _, each in { self.gift, self.more } do
		each.button.Activated:Connect(function()
			onPress(index, each.more)
		end)
		GamepadFocus.style(each.button)
	end
	self:light(0)
	return self
end

-- ── how bright ──────────────────────────────────────────────────────────────

function Lamp.light(self: any, level: number)
	if self.level == level or (math.abs(level - self.level) < 0.012 and level > 0 and level < 1) then
		return
	end
	self.level = level
	if level > 0 and not self.beam then
		self.kindle()
	end
	if self.beam then
		self.beam.Visible = level > 0
	end
	if level > 0 then
		for _, each in self.glow do
			each[1].BackgroundTransparency = 1 - each[2] * level
		end
	end
	for _, each in self.lit do
		each[1].BackgroundColor3 = each[2]:Lerp(each[3], level)
	end
	self:tint(self.gift)
	self:tint(self.more)
end

-- The paper goes by the light that falls on it: gray under a lamp that is out.
function Lamp.tint(self: any, tag: any)
	if not tag then
		return
	end
	local off, on = if tag.more then KRAFT_OFF else PAPER_OFF, if tag.more then KRAFT else SMITH.Paper
	tag.sheet.BackgroundColor3 = off:Lerp(on, self.level)
	local veil = 0.52 - 0.52 * self.level
	if tag.state == "yours" then
		veil = math.max(veil, 0.45)
	end
	tag.veil.BackgroundTransparency = 1 - veil
end

-- ── what the papers say ─────────────────────────────────────────────────────

--[[ "dark": the lamp is out. "waiting": it is there to be taken. "yours": it has been. "price": it can be paid for,
     and "far": not with what is in the purse. ]]
function Lamp.say(self: any, tag: any, state: State)
	if not tag or tag.state == state then
		return
	end
	tag.state = state
	local gift = tag.gift
	local text
	if state == "waiting" then
		text = "TAKE IT"
	elseif tag.more and state ~= "yours" then
		text = ProgressionConfig.CurrencySymbol .. " " .. gift.price
	elseif gift.kind == "Scrip" then
		-- The picture says how many. Said again down here it would look like a price.
		text = "SCRIP"
	else
		text = nameOf(gift)
	end
	tag.word.Text = text
	tag.word.TextSize, tag.word.TextWrapped = fit(text, tag.wide, self.spec.compact)
	tag.word.TextTruncate = Enum.TextTruncate.AtEnd
	tag.strip.BackgroundTransparency = if state == "waiting" then 0 else 1
	tag.word.TextColor3 = if state == "yours" then SMITH.InkSoft else SMITH.Ink
	tag.stamp:show(state == "yours")
	self:tint(tag)
end

function Lamp.tag(self: any, more: boolean): any
	return if more then self.more else self.gift
end

function Lamp.pick(_self: any, tag: any, on: boolean)
	if tag then
		tag.edge.Enabled = on
	end
end

-- ── in the wind ─────────────────────────────────────────────────────────────

function Lamp.swing(self: any, angle: number)
	if self.angle ~= angle then
		self.angle = angle
		self.pivot.Rotation = angle
	end
end

function Lamp.show(self: any, shown: boolean)
	if self.shown == shown then
		return
	end
	self.shown = shown
	for _, root in self.roots do
		root.Visible = shown
	end
end

function Lamp.destroy(self: any)
	self.gift.picture.destroy()
	if self.more then
		self.more.picture.destroy()
	end
	for _, root in self.roots do
		root:Destroy()
	end
end

return Lamp
