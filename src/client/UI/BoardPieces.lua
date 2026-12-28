--!strict
--[[
	BoardPieces — what the boards of the generators, the light towers and the vault
	are drawn with: the bed they stand on, keys that go down, lamps, wires, a dial.

		local sheet = BoardPieces.sheet(body, width, height)
		sheet:bed()
		local key = sheet:key(trove, "Stop", 0, 0, sheet.width, sheet:px(62))

	── ROUND, AND NEVER SLANTED ────────────────────────────────────────────────
	Roblox gives the round corner of a Frame a smooth edge and the straight side of a
	turned one none: a slanted bar is a flight of stairs. So a wire here is upright
	pieces and quarters of a ring, and the one thing that has to stand at an angle, a
	needle, is a row of discs, which look the same whichever way they are turned.

	── WHOLE PIXELS ────────────────────────────────────────────────────────────
	The scale layer draws a reference pixel at 0.75 to 1.35 of its size, and Roblox puts
	an upright Frame on whole pixels: a dot 9 across is 7 by 6 on a phone, and four gaps
	of 6 are 4, 5, 4 and 5. So a sheet takes that scale off again and is drawn in the
	screen's own pixels. Places and sizes on it are whole numbers of those (`px` and
	`even` turn a reference length into one), dots are round and gaps are equal.

	Everything is made when a board is drawn, or for good; a frame only moves it.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local UITheme = require(Shared.Config.UITheme)

local ScaleLayer = require(script.Parent.ScaleLayer)
local UiMotion = require(script.Parent.UiMotion)
local Widgets = require(script.Parent.Widgets)

local COLOR = UITheme.Color
local FONT = UITheme.Font
local SHAPE = UITheme.Shape
local TEXT = UITheme.TextSize

local BoardPieces = {}

-- Between two things on a board, and from the outermost of them to the edge of its bed. Reference pixels.
BoardPieces.Gap = 6

-- The machines' own metal, and what is cut into them: a slot, a socket, a window.
BoardPieces.Metal = Color3.fromRGB(168, 164, 154)
BoardPieces.MetalDark = Color3.fromRGB(104, 101, 94)
BoardPieces.Hollow = Color3.fromRGB(14, 13, 10)

local COPPER = Color3.fromRGB(190, 116, 62)
-- What a lit thing is at its middle.
local HOT = Color3.fromRGB(255, 250, 236)
local GLASS_OFF = Color3.fromRGB(44, 42, 36)
-- The dark side of whatever stands up off the board.
local SIDE = Color3.fromRGB(17, 16, 12)
local FACE = COLOR.PanelRaised
-- How far a key stands up, and goes down.
local DEPTH = 3
local CENTER = Vector2.new(0.5, 0.5)

local Sheet = {}
Sheet.__index = Sheet

type SheetData = {
	frame: Frame,
	width: number,
	height: number,
	-- Pixels of this sheet to a reference pixel.
	unit: number,
}
export type Sheet = typeof(setmetatable({} :: SheetData, Sheet))

--[[ A sheet over `parent` from its top left, `width` by `height` reference pixels, in
     the screen's own pixels. For what is drawn again when the screen changes. ]]
function BoardPieces.sheet(parent: Instance, width: number, height: number): Sheet
	local unit = ScaleLayer.getFactor()
	local frame = Widgets.frame(parent, "Sheet", COLOR.Panel, 1)
	local back = Instance.new("UIScale")
	back.Scale = 1 / unit
	back.Parent = frame
	local data: SheetData = {
		frame = frame,
		width = math.round(width * unit),
		height = math.round(height * unit),
		unit = unit,
	}
	frame.Size = UDim2.fromOffset(data.width, data.height)
	return setmetatable(data, Sheet)
end

--[[ The same pieces straight on `frame`, in reference pixels: for what is made once and
     is there for good. ]]
function BoardPieces.on(frame: Frame): Sheet
	local data: SheetData = {
		frame = frame,
		width = frame.Size.X.Offset,
		height = frame.Size.Y.Offset,
		unit = 1,
	}
	return setmetatable(data, Sheet)
end

-- ── sizes ───────────────────────────────────────────────────────────────────

-- The whole number of pixels nearest to a reference length, and never none.
function Sheet.px(self: Sheet, length: number): number
	return math.max(math.round(length * self.unit), 1)
end

-- The even one: for what has something standing exactly in its middle, or stands there itself.
function Sheet.even(self: Sheet, length: number): number
	return math.max(math.round(length * self.unit / 2), 1) * 2
end

export type Cell = { at: number, size: number }

--[[ Shares `length` out between `count` tiles, a gap apart: where each one starts and
     how long it is. The first starts at nothing and the last ends at `length`; what
     does not divide goes to the tiles, a pixel each, and never to a gap. ]]
function Sheet.cells(self: Sheet, length: number, count: number): { Cell }
	local gap = self:px(BoardPieces.Gap)
	local full = length + gap
	local cells = {}
	for index = 1, count do
		local from = math.round(full * (index - 1) / count)
		local to = math.round(full * index / count) - gap
		cells[index] = { at = from, size = to - from }
	end
	return cells
end

-- ── plain shapes ────────────────────────────────────────────────────────────

--[[ A box, round at the corners by `radius` reference pixels, or with none all the way.
     `parent` is something on this sheet, or left out the sheet itself. ]]
function Sheet.box(
	self: Sheet,
	name: string,
	x: number,
	y: number,
	w: number,
	h: number,
	color: Color3,
	radius: number?,
	parent: Instance?
): Frame
	local box = Widgets.frame(parent or self.frame, name, color, 0)
	box.Position = UDim2.fromOffset(x, y)
	box.Size = UDim2.fromOffset(w, h)
	Widgets.round(box, if radius then self:px(radius) else nil)
	return box
end

-- A disc about `x`, `y`.
function Sheet.disc(
	self: Sheet,
	name: string,
	x: number,
	y: number,
	across: number,
	color: Color3,
	parent: Instance?
): Frame
	return self:box(name, x - across // 2, y - across // 2, across, across, color, nil, parent)
end

-- A line round about `x`, `y`, `wide` of it, `across` from the middle of the line to the middle of it.
function Sheet.ring(
	self: Sheet,
	name: string,
	x: number,
	y: number,
	across: number,
	wide: number,
	color: Color3,
	parent: Instance?
): Frame
	local ring = self:disc(name, x, y, across - wide, color, parent)
	ring.BackgroundTransparency = 1
	Widgets.stroke(ring, color, wide)
	return ring
end

-- The quiet line round a box that is already round (Widgets.edge, at this sheet's scale).
function Sheet.edge(self: Sheet, box: GuiObject, radius: number?, color: Color3?): UIStroke
	return Widgets.edge(box, if radius then self:px(radius) else nil, color, SHAPE.Edge * self.unit)
end

function Sheet.label(
	self: Sheet,
	parent: Instance,
	name: string,
	font: Enum.Font,
	size: number,
	color: Color3
): TextLabel
	local label = Widgets.label(parent, name, font, size * self.unit, color)
	label.Size = UDim2.fromScale(1, 1)
	label.TextXAlignment = Enum.TextXAlignment.Center
	return label
end

--[[ The dark bed a board's tiles lie in: as far out past them on every side as they
     are from each other, and round with them. ]]
function Sheet.bed(self: Sheet)
	local out = self:px(BoardPieces.Gap)
	local bed = Widgets.frame(self.frame, "Bed", COLOR.Background, 0.2)
	bed.Position = UDim2.fromOffset(-out, -out)
	bed.Size = UDim2.fromOffset(self.width + out * 2, self.height + out * 2)
	Widgets.round(bed, self:px(SHAPE.Tile) + out)
end

-- ── buttons ─────────────────────────────────────────────────────────────────

--[[ The line round a button, answering what is done to it: brighter under the mouse,
     bright while it is held down. `pressed` is told too, and moves what is on it.
     Returns what gives the line another color for the rest of the time. ]]
local function answering(
	trove: any,
	button: GuiButton,
	line: UIStroke,
	pressed: ((down: boolean) -> ())?
): (rest: Color3) -> ()
	local rest = COLOR.Border
	local over, down = false, false
	local function show()
		line.Color = if down
			then COLOR.AccentBright
			elseif over and rest == COLOR.Border then COLOR.BorderBright
			else rest
	end
	trove:connect(button.MouseEnter, function()
		over = true
		show()
	end)
	trove:connect(button.MouseLeave, function()
		over = false
		show()
	end)
	Widgets.press(trove, button, function(held: boolean)
		down = held
		show()
		if pressed then
			pressed(held)
		end
	end)
	return function(color: Color3)
		rest = color
		show()
	end
end

export type Key = {
	button: TextButton,
	face: Frame, -- everything that is on the key goes on this: it is what goes down
	label: TextLabel,
	-- The color of its line while the mouse is not on it.
	paint: (line: Color3) -> (),
}

--[[
	A key: a face that stands up off the board on a dark side, and goes down onto it
	while it is held. The button is the whole of it and does not move.
]]
function Sheet.key(
	self: Sheet,
	trove: any,
	name: string,
	x: number,
	y: number,
	w: number,
	h: number,
	radius: number?
): Key
	local round = radius or SHAPE.Tile
	local depth = self:px(DEPTH)
	local button = Widgets.button(self.frame, name)
	button.Position = UDim2.fromOffset(x, y)
	button.Size = UDim2.fromOffset(w, h)
	button.BackgroundColor3 = SIDE
	button.BackgroundTransparency = 0
	local line = self:edge(button, round)

	local face = Widgets.frame(button, "Face", FACE, 0)
	face.Size = UDim2.new(1, 0, 1, -depth)
	Widgets.round(face, self:px(round))
	local label = self:label(face, "Label", FONT.Heading, TEXT.Body, COLOR.TextPrimary)

	local paint = answering(trove, button, line, function(down: boolean)
		face.Position = UDim2.fromOffset(0, if down then depth else 0)
		face.BackgroundColor3 = if down then FACE:Lerp(SIDE, 0.45) else FACE
	end)
	return { button = button, face = face, label = label, paint = paint }
end

--[[ A tall button with something on it to throw or to turn. That is what moves, and is
     told when the button is held (`pressed`); the plate it is on stays as it is. ]]
export type Plate = { button: TextButton, paint: (line: Color3) -> () }

function Sheet.plate(
	self: Sheet,
	trove: any,
	name: string,
	x: number,
	y: number,
	w: number,
	h: number,
	pressed: ((down: boolean) -> ())?
): Plate
	local button = Widgets.button(self.frame, name)
	button.Position = UDim2.fromOffset(x, y)
	button.Size = UDim2.fromOffset(w, h)
	button.BackgroundColor3 = FACE
	button.BackgroundTransparency = 0
	return { button = button, paint = answering(trove, button, self:edge(button, SHAPE.Tile), pressed) }
end

-- ── lamps ───────────────────────────────────────────────────────────────────

-- The light round something lit, about `x`, `y`: two discs, so that it thins out toward its edge. Returns the switch.
function Sheet.light(
	self: Sheet,
	x: number,
	y: number,
	across: number,
	tone: Color3,
	parent: Instance?
): (on: boolean) -> ()
	local far = self:disc("Far", x, y, self:even(across), tone, parent)
	far.BackgroundTransparency = 0.88
	local near = self:disc("Near", x, y, self:even(across * 0.68), tone, parent)
	near.BackgroundTransparency = 0.76
	return function(on: boolean)
		far.Visible = on
		near.Visible = on
	end
end

--[[ A lamp about `x`, `y`: dark glass in a metal rim, and lit, a bright middle with its
     light round it. Returns the switch. ]]
function Sheet.lamp(
	self: Sheet,
	name: string,
	x: number,
	y: number,
	across: number,
	tone: Color3,
	parent: Instance?
): (on: boolean) -> ()
	local shine = self:light(x, y, across * 2.4, tone, parent)
	-- A disc under the glass and not a line round it: between those two a hair of what is behind would show.
	local glass = self:even(across)
	local rim = self:disc(name, x, y, glass + self:px(SHAPE.Edge) * 2, BoardPieces.MetalDark, parent)
	local middle = self:disc(name, x, y, glass, GLASS_OFF, parent)

	local function set(on: boolean)
		shine(on)
		middle.BackgroundColor3 = if on then tone:Lerp(HOT, 0.4) else GLASS_OFF
		rim.BackgroundColor3 = if on then tone else BoardPieces.MetalDark
	end
	set(false)
	return set
end

--[[ A round place for a number: the turn something was pressed in. Empty it is a quiet
     ring, so that it is plain a number belongs there. ]]
function Sheet.badge(
	self: Sheet,
	name: string,
	x: number,
	y: number,
	across: number,
	parent: Instance?
): (text: string) -> ()
	local disc = self:disc(name, x, y, self:even(across), BoardPieces.Hollow, parent)
	local line = self:edge(disc)
	local label = self:label(disc, "Label", FONT.Numeric, TEXT.Body, COLOR.AccentBright)
	return function(text: string)
		label.Text = text
		line.Color = if text == "" then COLOR.Border else COLOR.Accent
	end
end

-- ── what is thrown ──────────────────────────────────────────────────────────

-- Seconds for a handle to go from one end of its slot to the other, and how far it gives while it is only held.
local THROW_TIME = 0.08
local GIVE = 4
local HANDLE_INSET = 4
local HANDLE_SIDE = Color3.fromRGB(28, 26, 20)

export type Throw = {
	-- Up. A board that is dealt again is drawn again, with them down.
	up: () -> (),
	hold: (pressed: boolean) -> (),
}

--[[
	A slot, its top edge about `x` at `y`, with a handle in it `grip` long that lies at
	the bottom until it is thrown and then at the top, the slot lit under it.

	`color` is what it is lit in. A breaker's handle is metal with ridges across it and
	takes the color as it goes up; a switch's (`knob`) is a round knob in it all along.
]]
function Sheet.throw(
	self: Sheet,
	x: number,
	y: number,
	w: number,
	h: number,
	grip: number,
	color: Color3,
	knob: boolean,
	parent: Instance
): Throw
	local inset = self:px(HANDLE_INSET)
	local round = if knob then nil else SHAPE.Tile
	local slot = self:box("Slot", x - w // 2, y, w, h, BoardPieces.Hollow, round, parent)
	local line = self:edge(slot, round)

	local low = h - inset - grip
	local handle: Frame
	local face: Frame
	if knob then
		handle = self:box("Handle", inset, low, grip, grip, color, nil, slot)
		face = self:disc("Face", grip // 2, grip // 2, self:even(grip / self.unit * 0.62), color, handle)
		handle.BackgroundColor3 = color:Lerp(COLOR.Background, 0.35)
	else
		local inner = SHAPE.Tile - HANDLE_INSET
		handle = self:box("Handle", inset, low, w - inset * 2, grip, HANDLE_SIDE, inner, slot)
		face = Widgets.frame(handle, "Face", BoardPieces.MetalDark, 0)
		face.Size = UDim2.new(1, 0, 1, -self:px(DEPTH))
		Widgets.round(face, self:px(inner))
		local wide = self:even((w - inset * 2) / self.unit / 2)
		local thick = self:px(2)
		for index = -1, 1 do
			local ridge = self:box(
				"Ridge",
				(w - inset * 2 - wide) // 2,
				(grip - self:px(DEPTH) - thick) // 2 + index * self:px(7),
				wide,
				thick,
				HANDLE_SIDE,
				nil,
				face
			)
			ridge.BackgroundTransparency = 0.4
		end
	end

	local thrown = false
	return {
		up = function()
			thrown = true
			local goal = UDim2.fromOffset(inset, inset)
			if UiMotion.isReduced() then
				handle.Position = goal
			else
				TweenService
					:Create(handle, TweenInfo.new(THROW_TIME, Enum.EasingStyle.Quad), { Position = goal })
					:Play()
			end
			slot.BackgroundColor3 = color:Lerp(BoardPieces.Hollow, 0.72)
			line.Color = color
			face.BackgroundColor3 = if knob then color:Lerp(HOT, 0.35) else color
			if knob then
				handle.BackgroundColor3 = color
			end
		end,
		hold = function(pressed: boolean)
			if not thrown then
				handle.Position = UDim2.fromOffset(inset, if pressed then low - self:px(GIVE) else low)
			end
		end,
	}
end

-- ── wires ───────────────────────────────────────────────────────────────────

--[[ A wire's layers, from the bottom up: a dark edge, so that one lying over another
     reads as two, its jacket, and the light along the middle of it. ]]
local WIRE = table.freeze({ Edge = 20, Jacket = 14, Shine = 4 })
local LAYERS = table.freeze({ "Edge", "Jacket", "Shine" })
-- The middle of a wire turns a corner this wide.
BoardPieces.Bend = 18
-- Seconds from one end to the other, as it is laid.
local LAY_TIME = 0.14
-- The bare copper at a cut end, and how much of the wire lies out of sight under what it comes from.
local BARE = 10
local HIDDEN = 12

local function wireColors(color: Color3, stripe: Color3?): { [string]: Color3 }
	return { Edge = COLOR.Background, Jacket = color, Shine = stripe or color:Lerp(HOT, 0.45) }
end

-- A wire with a stripe is told from its plain twin by it: half as wide again as the light along that.
local function wideOf(layer: string, stripe: Color3?): number
	return if stripe and layer == "Shine" then 6 else WIRE[layer]
end

--[[ The cut end of a wire that comes out from under something at `x`, `y`: `length`
     along to its copper tip, to the right or (`back`) to the left. ]]
function Sheet.cutEnd(
	self: Sheet,
	x: number,
	y: number,
	length: number,
	back: boolean,
	color: Color3,
	stripe: Color3?
)
	local paint = wireColors(color, stripe)
	local bare = self:px(BARE)
	local function piece(name: string, to: number, wide: number, tone: Color3)
		local from = -self:px(HIDDEN)
		self:box(name, if back then x - to else x + from, y - wide // 2, to - from, wide, tone)
	end
	piece("Copper", length, self:even(6), COPPER)
	for _, layer in LAYERS do
		local wide = self:even(wideOf(layer, stripe))
		piece(layer, length - bare - (if layer == "Shine" then wide else 0), wide, paint[layer])
	end
end

--[[
	One bend of a wire or a pipe, with what runs into it on either side: it fills the
	box from `x`, `y`, `w` by `h`. Its level part runs along the top of that (`upper`)
	or the foot, its upright part down the left side (`left`) or the right.

	It is one corner of a big round box seen through a clip. The line along that box's
	top, round its corner and down its side is one line round one Frame, so there is no
	joint in it to see.
]]
local function corner(
	parent: Instance,
	x: number,
	y: number,
	w: number,
	h: number,
	left: boolean,
	upper: boolean,
	bend: number,
	layers: { { wide: number, color: Color3 } }
)
	local clip = Widgets.frame(parent, "Bend", COLOR.Panel, 1)
	clip.Position = UDim2.fromOffset(x, y)
	clip.Size = UDim2.fromOffset(w, h)
	clip.ClipsDescendants = true
	-- The first is the widest, and is all in.
	local half = layers[1].wide // 2
	-- Past this the box's other corners are out of sight.
	local far = bend + half * 2
	for _, layer in layers do
		local inset = half + layer.wide // 2
		local box = Widgets.frame(clip, "Line", layer.color, 1)
		box.Position = UDim2.fromOffset(if left then inset else -far, if upper then inset else -far)
		box.Size = UDim2.fromOffset(w - inset + far, h - inset + far)
		Widgets.round(box, bend - layer.wide // 2)
		Widgets.stroke(box, layer.color, layer.wide)
	end
end

--[[ A pipe out of the side of something at `x`, `y`, along to `turn` and down from there
     to `foot`. ]]
function Sheet.pipe(self: Sheet, x: number, y: number, turn: number, foot: number)
	local layers = {
		{ wide = self:even(34), color = COLOR.Background },
		{ wide = self:even(28), color = BoardPieces.MetalDark },
		{ wide = self:even(6), color = BoardPieces.MetalDark:Lerp(BoardPieces.Metal, 0.6) },
	}
	local half = layers[1].wide // 2
	local left = turn < x
	local from = if left then turn - half else x
	corner(
		self.frame,
		from,
		y - half,
		math.abs(turn - x) + half,
		foot - y + half,
		left,
		true,
		self:px(30),
		layers
	)
end

--[[
	Lays a wire from `from`, out to the right, to `to`, in from the left, with its
	upright part at `lane`. It is there from the left end to the right in LAY_TIME, or
	at once with REDUCE MOTION. It is two bends, and they meet half way up.
]]
function Sheet.wire(
	self: Sheet,
	from: Vector2,
	to: Vector2,
	lane: number,
	color: Color3,
	stripe: Color3?
): Frame
	local paint = wireColors(color, stripe)
	local layers = {}
	for _, layer in LAYERS do
		table.insert(layers, { wide = self:even(wideOf(layer, stripe)), color = paint[layer] })
	end
	local half = layers[1].wide // 2
	local high = math.abs(to.Y - from.Y) + half * 2
	local long = to.X - from.X

	local wire = Widgets.frame(self.frame, "Laid", color, 1)
	wire.Position = UDim2.fromOffset(from.X, math.min(from.Y, to.Y) - half)
	wire.ClipsDescendants = true

	if from.Y == to.Y then
		for _, layer in layers do
			local line = Widgets.frame(wire, "Line", layer.color, 0)
			line.Position = UDim2.fromOffset(0, half - layer.wide // 2)
			line.Size = UDim2.fromOffset(long, layer.wide)
		end
	else
		local turn = lane - from.X
		local down = to.Y > from.Y
		local middle = high // 2
		local bend = self:px(BoardPieces.Bend)
		-- The bend at `from`, with the upright on its right, and the one into `to`, with it on its left.
		for _, first in { true, false } do
			local upper = first == down
			corner(
				wire,
				if first then 0 else turn - half,
				if upper then 0 else middle,
				if first then turn + half else long - turn + half,
				if upper then middle else high - middle,
				not first,
				upper,
				bend,
				layers
			)
		end
	end

	local laid = UDim2.fromOffset(long, high)
	if UiMotion.isReduced() then
		wire.Size = laid
	else
		wire.Size = UDim2.fromOffset(0, high)
		TweenService:Create(wire, TweenInfo.new(LAY_TIME, Enum.EasingStyle.Quad), { Size = laid }):Play()
	end
	return wire
end

-- ── dials ───────────────────────────────────────────────────────────────────

--[[ How far a line made of discs may be off a straight one, in pixels: two discs a
     step apart meet that far under the line along them both. ]]
local ROUGH = 0.35

--[[
	A needle about `x`, `y`, from `from` to `to` out from there, `wide` across. Returns
	what turns it: degrees, 0 straight up, clockwise.
]]
function Sheet.needle(
	self: Sheet,
	x: number,
	y: number,
	from: number,
	to: number,
	wide: number,
	color: Color3,
	parent: Instance
): (degrees: number) -> ()
	local holder = Widgets.frame(parent, "Needle", color, 1)
	holder.AnchorPoint = CENTER
	holder.Position = UDim2.fromOffset(x, y)
	holder.Size = UDim2.fromOffset(to * 2, to * 2)
	-- The last of them ends where the needle does, and the others follow it in.
	local step = math.max(math.floor(math.sqrt(4 * ROUGH * wide)), 1)
	for out = to - wide // 2, from, -step do
		self:disc("Bit", to, to - out, wide, color, holder)
	end
	return function(degrees: number)
		holder.Rotation = degrees
	end
end

-- Seconds for a knob to go one step round.
local TURN_TIME = 0.1
local STUDS = 12

--[[
	A knob about `x`, `y`, with `steps` places round it to point at, the first straight
	up, and a small lamp at each: the one it is at is lit, and `target`'s has a ring
	round it. Returns what turns it to a place, clockwise.
]]
function Sheet.knob(
	self: Sheet,
	x: number,
	y: number,
	across: number,
	steps: number,
	target: number,
	parent: Instance
): (step: number, still: boolean?) -> ()
	local size = self:even(across)
	local out = size // 2 + self:px(14)
	local lamps = {}
	for step = 0, steps - 1 do
		local angle = math.rad(step * 360 / steps)
		local lx, ly = math.round(x + math.sin(angle) * out), math.round(y - math.cos(angle) * out)
		lamps[step] = self:lamp("At" .. step, lx, ly, 8, COLOR.AccentBright, parent)
		if step == target then
			self:ring("Mark", lx, ly, self:even(18), SHAPE.Edge * self.unit, COLOR.Accent, parent)
		end
	end

	self:disc("Shade", x, y + self:px(DEPTH), size, SIDE, parent)
	local knob = self:disc("Knob", x, y, size, BoardPieces.MetalDark:Lerp(FACE, 0.55), parent)
	Widgets.stroke(knob, BoardPieces.MetalDark, SHAPE.Edge * self.unit)
	-- Turned, so what is on it is round: studs to hold it by, and what it points with.
	local turned = Widgets.frame(knob, "Turned", COLOR.Panel, 1)
	turned.Size = UDim2.fromScale(1, 1)
	local middle = size // 2
	local rim = middle - self:px(8)
	for stud = 1, STUDS - 1 do
		local angle = math.rad(stud * 360 / STUDS)
		self:disc(
			"Stud",
			math.round(middle + math.sin(angle) * rim),
			math.round(middle - math.cos(angle) * rim),
			self:even(4),
			HANDLE_SIDE,
			turned
		)
	end
	self:disc("Points", middle, middle - rim, self:even(9), COLOR.TextPrimary, turned)

	local degrees = 0
	return function(step: number, still: boolean?)
		for place, lit in lamps do
			lit(place == step)
		end
		local goal = step * 360 / steps
		if still or UiMotion.isReduced() then
			degrees = goal
			turned.Rotation = degrees
			return
		end
		degrees += (goal - degrees) % 360
		TweenService:Create(turned, TweenInfo.new(TURN_TIME, Enum.EasingStyle.Quad), { Rotation = degrees })
			:Play()
	end
end

--[[
	A colored stretch of a round track about `x`, `y`: `radius` to the middle of the
	track, `wide` of it. Returns what puts it somewhere, from one angle to another, in
	degrees, 0 straight up; `most` is the longest it will ever be.

	A row of discs, a little wider than the track. Two rings in the color of what the
	track lies on (`ground`) go over it and cut both its sides to a clean curve. Its two
	ends are discs as wide as the track, and stop exactly at the angles asked for.
]]
function Sheet.arc(
	self: Sheet,
	x: number,
	y: number,
	radius: number,
	wide: number,
	most: number,
	color: Color3,
	ground: Color3,
	parent: Instance
): (from: number, to: number) -> ()
	local spare = self:px(3)
	local across = wide + spare * 2
	-- From the middle of an end to the first of the wide ones: any nearer, and that would show round it.
	local clear = math.sqrt(spare * (wide + spare))
	local step = math.sqrt(4 * spare * across) * 0.8
	local discs: { Frame } = {}
	for index = 1, math.ceil(math.rad(most) * radius / step) + 1 do
		discs[index] = self:disc("Bit", x, y, across, color, parent)
	end
	local ends = { self:disc("End", x, y, wide, color, parent), self:disc("End", x, y, wide, color, parent) }
	local cover = spare + 2
	self:ring("Outside", x, y, radius * 2 + wide + cover, cover, ground, parent)
	self:ring("Inside", x, y, radius * 2 - wide - cover, cover, ground, parent)

	-- Puts a disc `along` the track, in pixels from straight up.
	local function place(disc: Frame, along: number)
		local half = disc.Size.X.Offset // 2
		local angle = along / radius
		disc.Position = UDim2.fromOffset(
			math.round(x + math.sin(angle) * radius) - half,
			math.round(y - math.cos(angle) * radius) - half
		)
	end
	return function(from: number, to: number)
		local first, last = math.rad(from) * radius + wide / 2, math.rad(to) * radius - wide / 2
		local middle = (first + last) / 2
		place(ends[1], math.min(first, middle))
		place(ends[2], math.max(last, middle))
		first, last = math.min(first + clear, middle), math.max(last - clear, middle)
		local needed = math.min(math.ceil((last - first) / step) + 1, #discs)
		for index, disc in discs do
			disc.Visible = index <= needed
			if index <= needed then
				place(disc, first + (last - first) * (if needed > 1 then (index - 1) / (needed - 1) else 0))
			end
		end
	end
end

--[[ A hand wheel about `x`, `y`, as a valve is turned with: a rim, two spokes across it
     and the nut they meet in. ]]
function Sheet.wheel(self: Sheet, x: number, y: number, across: number, color: Color3, parent: Instance)
	local size, wide = self:even(across), self:even(4)
	self:ring("Wheel", x, y, size, wide, color, parent)
	self:box("Spoke", x - size // 2, y - wide // 2, size, wide, color, nil, parent)
	self:box("Spoke", x - wide // 2, y - size // 2, wide, size, color, nil, parent)
	self:disc("Nut", x, y, self:even(10), color, parent)
end

return BoardPieces
