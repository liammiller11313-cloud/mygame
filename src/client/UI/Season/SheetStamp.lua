--!nonstrict
--[[
	SheetStamp: one place on a mission sheet (UI/Season/SheetBoard): a rubber stamp's print in ink, or the ring somebody
	has drawn in pencil where it will go.

		SheetStamp.draw(parent, stamp, 96, true, paper, 3)   --> its holder, a square of 96, held by the middle

	── WHY IT IS DRAWN AND NOT A PICTURE ───────────────────────────────────────
	Thirty-two pictures would have to be uploaded, and a picture that has not come yet is an empty ring that says nothing.
	So each is a dozen flat pieces in one color, the way a real stamp is cut: everything is ink or it is paper, and what is
	light on a dark ground is the paper seen through it (`paper` is its color at that place).

	── WHY IT LOOKS PRINTED ────────────────────────────────────────────────────
	Nobody stamps straight, no pad gives ink evenly, and paper has a grain: each lies askew by a few degrees of its own, the
	band thins out toward one end, and a few specks of paper stay bare, though never in a letter. All out of fixed tables, by its place on the sheet
	and the sheet's own number, so that nothing changes between two looks at it and no two sheets are the same print.

	Two pads: red for the Campaign, blue for Classic. The words over each row say the same, so nobody needs the color.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local UITheme = require(Shared.Config.UITheme)

local ShopTag = require(script.Parent.Parent.ShopTag)
local Widgets = require(script.Parent.Parent.Widgets)

local FONT = UITheme.Font
local SMITH = UITheme.Gunsmith

local SheetStamp = {}

SheetStamp.Inks = table.freeze({
	Campaign = Color3.fromRGB(150, 34, 26),
	Classic = Color3.fromRGB(34, 54, 104),
})

-- How far each lies from straight, in degrees, and where the bare specks are, as shares of the print.
local ASKEW = { -7, 5, -4, 8, -9, 6, -5, 9, 4, -8, 7 }
local SPECKS = {
	{ 0.21, 0.24, 0.035 },
	{ 0.74, 0.17, 0.026 },
	{ 0.87, 0.42, 0.03 },
	{ 0.36, 0.86, 0.024 },
	{ 0.63, 0.44, 0.03 },
	{ 0.10, 0.45, 0.03 },
	{ 0.52, 0.95, 0.034 },
	{ 0.80, 0.86, 0.028 },
	{ 0.45, 0.33, 0.022 },
	{ 0.58, 0.04, 0.03 },
}
local SPECKS_EACH = 6

-- Where the band with the name lies, and how tall it is, as shares of the ring.
local BAND_AT = 0.69
local BAND_TALL = 0.25
-- A pencil ring is so many strokes with a gap after each.
local DASHES = 18
local DASH_SHARE = 0.58

type Pen = {
	ink: Color3,
	clear: number,
	box: (x: number, y: number, w: number, h: number, turn: number?, round: number?, bare: boolean?) -> Frame,
	disc: (x: number, y: number, size: number, bare: boolean?) -> Frame,
	ring: (x: number, y: number, size: number, line: number) -> (),
}

-- What draws on a square of 100 by 100, whatever its size on the glass.
local function penOn(parent: Frame, size: number, ink: Color3, clear: number, paper: Color3): Pen
	local unit = size / 100
	local function box(x, y, w, h, turn, round, bare)
		local piece = Widgets.frame(parent, "Cut", if bare then paper else ink, if bare then 0 else clear)
		piece.AnchorPoint = Vector2.new(0.5, 0.5)
		piece.Position = UDim2.fromOffset(x * unit, y * unit)
		piece.Size = UDim2.fromOffset(math.max(w * unit, 1), math.max(h * unit, 1))
		piece.Rotation = turn or 0
		if round then
			Widgets.round(piece, math.max(math.floor(round * unit + 0.5), 1))
		end
		return piece
	end
	return {
		ink = ink,
		clear = clear,
		box = box,
		disc = function(x, y, across, bare)
			local piece = box(x, y, across, across, 0, nil, bare)
			Widgets.round(piece)
			return piece
		end,
		ring = function(x, y, across, line)
			local piece = box(x, y, across - line, across - line)
			piece.BackgroundTransparency = 1
			Widgets.round(piece)
			Widgets.stroke(piece, ink, math.max(line * unit, 1)).Transparency = clear
		end,
	}
end

--[[ What each says without a word. A pencil sketch is the same cut, only fainter: `bare` parts of it are paper, too. ]]
local CUTS: { [string]: (pen: Pen) -> () } = {
	-- A door that stands open, and the way through it.
	Out = function(pen)
		pen.box(66, 50, 52, 92, 0, 3)
		pen.box(66, 53, 36, 78, 0, 2, true)
		pen.box(32, 54, 54, 11)
		pen.box(48, 45, 28, 11, 45)
		pen.box(48, 63, 28, 11, -45)
	end,
	-- A heart that never stopped.
	Clean = function(pen)
		pen.disc(33, 36, 46)
		pen.disc(67, 36, 46)
		pen.box(50, 52, 49, 49, 45, 3)
		pen.disc(29, 30, 13, true)
	end,
	-- One of four.
	Alone = function(pen)
		pen.disc(50, 22, 34)
		pen.box(50, 72, 50, 56, 0, 18)
		pen.box(50, 94, 60, 16, 0, nil, true)
		for _, x in { 9, 91 } do
			pen.ring(x, 40, 18, 5)
			pen.box(x, 72, 22, 34, 0, 9)
			pen.box(x, 74, 13, 30, 0, 6, true)
		end
	end,
	-- His face: two eyes, the muzzle with its bristles, and the teeth he is known by.
	Wally = function(pen)
		pen.disc(50, 40, 78)
		pen.disc(33, 27, 11, true)
		pen.disc(67, 27, 11, true)
		pen.box(41, 80, 13, 40, 4, 5)
		pen.box(59, 80, 13, 40, -4, 5)
		pen.box(41, 81, 7, 32, 4, 3, true)
		pen.box(59, 81, 7, 32, -4, 3, true)
		pen.box(50, 53, 66, 30, 0, 15, true)
		pen.box(50, 41, 20, 13, 0, 6)
		pen.box(50, 54, 3, 18)
		for _, x in { 27, 37, 63, 73 } do
			pen.disc(x, 51, 5)
			pen.disc(x + 3, 60, 5)
		end
	end,
	-- A skull, with horns for the one or the other.
	Hard = function(pen)
		pen.box(17, 16, 11, 34, -24, 5)
		pen.box(83, 16, 11, 34, 24, 5)
		pen.disc(50, 44, 70)
		pen.box(50, 78, 40, 30, 0, 5)
		pen.disc(35, 45, 21, true)
		pen.disc(65, 45, 21, true)
		pen.box(50, 62, 8, 8, 45, nil, true)
		for _, x in { 41, 50, 59 } do
			pen.box(x, 85, 3, 16, 0, nil, true)
		end
	end,
	-- Fifteen nights scratched into a wall.
	Held = function(pen)
		for bundle = 0, 2 do
			local x = 6 + bundle * 33
			for stroke = 0, 3 do
				pen.box(x + stroke * 7, 50, 3.6, 62 + (stroke * 5) % 9, (stroke * 3) % 5 - 2)
			end
			pen.box(x + 10.5, 50, 4, 58, 40)
		end
	end,
	-- What opens it.
	Room = function(pen)
		pen.ring(26, 50, 46, 12)
		pen.box(66, 50, 56, 11)
		pen.box(76, 63, 9, 20)
		pen.box(90, 65, 9, 25)
	end,
	-- A pistol, and a knife under it.
	Quiet = function(pen)
		pen.box(48, 22, 76, 19, 0, 3)
		pen.box(80, 10, 6, 7)
		pen.box(23, 44, 21, 40, 13, 4)
		pen.ring(44, 38, 22, 5)
		pen.box(27, 84, 34, 13, 0, 5)
		pen.box(46, 84, 6, 24, 0, 2)
		pen.box(68, 81, 40, 7)
		pen.box(65, 86, 34, 7)
		pen.box(86, 82.5, 9, 9, 45)
	end,
}

local function centred(
	parent: Instance,
	name: string,
	font: Enum.Font,
	size: number,
	color: Color3
): TextLabel
	local label = Widgets.label(parent, name, font, size, color)
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.TextXAlignment = Enum.TextXAlignment.Center
	return label
end

--[[ The largest whole size at which a word is no wider than `width`. Measured in its own face: the typewriter is a good
     deal wider than the signs are. ]]
function SheetStamp.sizeFor(text: string, font: Enum.Font, width: number, most: number, least: number): number
	local ink = ShopTag.width(text, most, font)
	return math.clamp(if ink > width then math.floor(most * width / ink) else most, least, most)
end

local function printed(holder: Frame, stamp: any, size: number, paper: Color3, place: number)
	local ink = SheetStamp.Inks[stamp.mode] or SMITH.Ink
	holder.Rotation = ASKEW[(place - 1) % #ASKEW + 1]

	local line = math.max(size * 0.04, 2)
	local pen = penOn(holder, size, ink, 0, paper)
	pen.ring(50, 50, 100, line / size * 100)
	pen.ring(50, 50, 86, 1.4)

	local small = Widgets.frame(holder, "Picture", ink, 1)
	small.AnchorPoint = Vector2.new(0.5, 0.5)
	small.Position = UDim2.fromOffset(size / 2, size * 0.335)
	local across = math.floor(size * 0.42)
	small.Size = UDim2.fromOffset(across, across)
	CUTS[stamp.id](penOn(small, across, ink, 0, paper))

	-- The band with its name, and a line of bare paper round it where it cuts the ring.
	local tall = math.floor(size * BAND_TALL + 0.5)
	local wide = math.floor(size * 1.16)
	local text = SheetStamp.sizeFor(stamp.name, FONT.Heading, (wide - 10) / 1.06, math.floor(tall * 0.76), 9)
	local bare = Widgets.frame(holder, "Bare", paper, 0)
	bare.AnchorPoint = Vector2.new(0.5, 0.5)
	bare.Position = UDim2.fromOffset(size / 2, size * BAND_AT)
	bare.Size = UDim2.fromOffset(wide + 4, tall + 5)
	local band = Widgets.frame(holder, "Band", ink, 0.04)
	band.AnchorPoint = Vector2.new(0.5, 0.5)
	band.Position = bare.Position
	band.Size = UDim2.fromOffset(wide, tall)
	Widgets.round(band, 2)
	local worn = Instance.new("UIGradient")
	worn.Rotation = if place % 2 == 0 then 12 else 168
	worn.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.55, 0.03),
		NumberSequenceKeypoint.new(0.8, 0.12),
		NumberSequenceKeypoint.new(1, 0.3),
	})
	worn.Parent = band
	local name = centred(holder, "Name", FONT.Heading, text, paper)
	name.Position = band.Position
	name.Size = band.Size
	name.Text = stamp.name
	-- And three short lines under it, as every office's stamp has.
	for index, share in { 0.36, 0.2 } do
		pen.box(50, BAND_AT * 100 + 14.5 + index * 4.5, share * 100, 1.6)
	end

	for index = 1, SPECKS_EACH do
		local speck = SPECKS[(place * 3 + index * 7) % #SPECKS + 1]
		local grain = pen.disc(speck[1] * 100, speck[2] * 100, speck[3] * 100, true)
		grain.BackgroundTransparency = 0.15
		grain.ZIndex = 2
	end
end

local function sketched(holder: Frame, stamp: any, size: number, paper: Color3, room: number)
	local small = Widgets.frame(holder, "Picture", SMITH.Pencil, 1)
	small.AnchorPoint = Vector2.new(0.5, 0.5)
	small.Position = UDim2.fromOffset(size / 2, size * 0.34)
	local across = math.floor(size * 0.41)
	small.Size = UDim2.fromOffset(across, across)
	-- One flat gray, not a clear one: pieces that lie over one another would show where.
	CUTS[stamp.id](penOn(small, across, paper:Lerp(SMITH.Pencil, 0.36), 0, paper))

	local most = math.clamp(math.floor(size * 0.17), 13, 18)
	local wide = math.max(size + 2, room)
	local text = SheetStamp.sizeFor(stamp.name, FONT.Stencil, wide - 8, most, 10)
	local ink = ShopTag.width(stamp.name, text, FONT.Stencil)
	--[[ Drawn stroke by stroke, and none where the name stands: nothing has to be covered up again, and paper that is laid
	     over paper can always be seen. ]]
	local pen = penOn(holder, size, SMITH.Pencil, 0.2, paper)
	local long = math.pi * 100 / DASHES * DASH_SHARE
	for index = 1, DASHES do
		local angle = (index - 0.5) / DASHES * math.pi * 2
		local x, y = math.sin(angle) * 49, -math.cos(angle) * 49
		local beside = math.abs(y + 50 - BAND_AT * 100) * size / 100 > text * 0.5 + 2
		if beside or math.abs(x) * size / 100 > ink / 2 + 5 then
			pen.box(50 + x, 50 + y, long, 2.3, math.deg(angle), 1)
		end
	end
	local name = centred(holder, "Name", FONT.Stencil, text, SMITH.Ink)
	-- (The typewriter sits high in its line.)
	name.Position = UDim2.fromOffset(size / 2, size * BAND_AT + math.floor(text * 0.1))
	name.Size = UDim2.fromOffset(ink + 8, text + 3)
	name.Text = stamp.name
end

--[[ Draws `stamp` (SheetConfig) in `parent`, `size` across: in ink, or in pencil while it is still to be had. `paper` is the
     color of the sheet there, `place` which of the prints it is, `room` how wide its name may be written in pencil. ]]
function SheetStamp.draw(
	parent: GuiObject,
	stamp: any,
	size: number,
	inked: boolean,
	paper: Color3,
	place: number,
	room: number
): Frame
	local holder = Widgets.frame(parent, stamp.id, paper, 1)
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Size = UDim2.fromOffset(size, size)
	if inked then
		printed(holder, stamp, size, paper, place)
	else
		sketched(holder, stamp, size, paper, room)
	end
	return holder
end

return table.freeze(SheetStamp)
