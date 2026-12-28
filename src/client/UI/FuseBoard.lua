--!nonstrict
--[[
	FuseBoard — the wires behind a light tower's fuse, and the current in them.

	CONNECT THE FUSE, Campaign's light tower 1: the fuse on the left, the lamp on
	the right, and between them a board of wire tiles, each turned some way: four by
	three of them for a round's first light tower, up to five by four for its last. A
	press turns one a quarter, and when the current gets through to the lamp the
	tower has its power. GeneratorController opens this in its own panel like its
	other boards, steps it from its own loop and sends what it says. The server
	dealt the tiles and judges the answer (Campaign/TowerPuzzles, TowerFuse).

	── IT EXPLAINS ITSELF ──────────────────────────────────────────────────────
	Read in one look, by somebody being chased. The current runs out of the fuse
	and along every wire that really joins on (Util/WireFlow, the same rule the
	server judges by), and where it stops it spits sparks. So the picture says
	what is wrong and where, and until the first turn the tile there stirs, which
	says what can be done about it. Never by color alone: a live wire is thicker,
	filled and has light moving along it, a dead one is a dull, hollow pipe.

	A turn that joins more of it on sends the current running into the new part,
	tile by tile, each a step higher in pitch. The one that reaches the lamp
	sends it down the whole line again from the fuse, and the lamp strikes on.

	── A TURN ──────────────────────────────────────────────────────────────────
	Click, tap or A: a quarter clockwise. Right click, or X on a gamepad: back. A
	finger has one way only, which is why the bonus is measured by it (TowerFuse).
	The tiles are turned in the challenge itself, so whatever draws the board
	again, sends it or hands it back finds it as it stands (`answer`).

	── REDUCE MOTION ───────────────────────────────────────────────────────────
	Nothing moves: a tile is simply turned, the wires are simply lit, a break is a
	star that stands still, and the lamp fades up.

	── ROUND ───────────────────────────────────────────────────────────────────
	Plain Frames, like all of this game's pictures, and no square ends or elbows. A
	wire at rest is drawn as it stands, its bends quarters of a ring cut out by a
	Frame that clips. A turned Frame does not clip, so while a tile is moving its
	bends are rows of discs instead (`_draw`, `_wire`). And the board is laid out in
	real pixels (`new`): an offset is a whole number, so under the scale layer a
	bend and the straight after it could end up a pixel apart.

	Every wire ends in a round end inside its own tile, and only where it meets its
	neighbor's does a straight piece run across the gap between them (`_join`). So
	what is joined looks joined, lit or not.
]]

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AudioConfig = require(Shared.Config.AudioConfig)
local Trove = require(Shared.Util.Trove)
local UITheme = require(Shared.Config.UITheme)
local WireFlow = require(Shared.Util.WireFlow)

local ScaleLayer = require(script.Parent.ScaleLayer)
local UiMotion = require(script.Parent.UiMotion)
local UiSound = require(script.Parent.UiSound)
local Widgets = require(script.Parent.Widgets)

local COLOR = UITheme.Color
local FEEL = UITheme.Feel
local FONT = UITheme.Font
local SHAPE = UITheme.Shape
local TEXT = UITheme.TextSize
local CUE = AudioConfig.Generator

local FuseBoard = {}
FuseBoard.__index = FuseBoard

-- The panel this wants, in reference pixels: wider than the other boards', for the fuse and the lamp beside the tiles.
FuseBoard.Width = 700
FuseBoard.Height = 496

-- Between two tiles, and beside the board for the fuse and for the lamp.
local GAP = 8
local WING = 112

-- Seconds: a quarter turn, the current's way from one tile into the next, a tile's flash as it arrives.
local TURN_TIME = 0.1
local RUN_STEP = 0.045
local FLASH_TIME = 0.3
-- The panel has come up before the current first runs, and the first tile stirs once somebody has had time to look.
local START_DELAY = 0.3
local STIR_AFTER = 1.6
local STIR_EVERY = 2.2
local STIR_TIME = 0.6
local STIR_DEGREES = 7
-- The light along a live wire, in tiles a second, and how often a spark jumps.
local BEAD_SPEED = 1.5
local SPARK_EVERY = 0.07
local BITS = 4

--[[ A wire's layers from the bottom up, as shares of a tile's side: the light round
     a live one, fading in two steps, its dark edge, the jacket and the core. Each
     is solid, so where two pieces meet no layer shows through itself, and every
     wire's lie in one Frame a layer, so no piece lies over the core of the next. The
     light is no wider than a bend can be round on its inside as well (`quarter`). ]]
local LAYERS = table.freeze({ Halo = 0.54, Glow = 0.46, Edge = 0.385, Jacket = 0.308, Core = 0.154 })
local ORDER = table.freeze({ "Halo", "Glow", "Edge", "Jacket", "Core" })
-- The light is built when a wire first lights: most of the board is dark when it opens.
local CABLE = table.freeze({ "Edge", "Jacket", "Core" })
local LIGHT = table.freeze({ "Halo", "Glow" })
-- How far the edge of a bend made of discs may be off a true curve, and how much more than the bend its clip takes in.
local ROUGH = 0.5
local SLACK = 2
local BEAD = 0.16
--[[ What lies on what: a tile, the wires' layers over all of them, the light along
     them, the fuse and the lamp it runs between, a gamepad's focus, the sparks. ]]
local Z =
	table.freeze({ Plate = 1, Tile = 2, Wire = 2, Bead = 8, Ends = 9, Focus = 10, Spark = 11, Over = 12 })

local HOT = Color3.fromRGB(255, 250, 236)
local DEAD = table.freeze({
	Tile = COLOR.PanelRaised,
	Line = COLOR.Border,
	Edge = COLOR.Background,
	Jacket = Color3.fromRGB(92, 85, 74),
	Core = Color3.fromRGB(27, 25, 20),
})
local LIVE = table.freeze({
	Tile = Color3.fromRGB(46, 37, 21),
	Line = COLOR.Accent,
	Halo = Color3.fromRGB(66, 49, 23),
	Glow = Color3.fromRGB(98, 68, 26),
	Edge = Color3.fromRGB(48, 28, 8),
	Jacket = COLOR.Accent,
	Core = Color3.fromRGB(255, 214, 138),
})
local METAL = Color3.fromRGB(168, 164, 154)
local METAL_DARK = Color3.fromRGB(104, 101, 94)
local COPPER = Color3.fromRGB(190, 116, 62)
local PAPER = Color3.fromRGB(226, 216, 194)
local GLASS_OFF = Color3.fromRGB(44, 42, 36)
local GLASS_ON = Color3.fromRGB(255, 226, 158)
-- The fuse's and the lamp's middles, from the outer edge of their wings; the lamp's glass, and its rays from there on out.
local END_IN = 48
local GLASS = 48
local RAY_IN, RAY_OUT = 31, 41

local WAY = table.freeze({
	[WireFlow.Up] = Vector2.new(0, -1),
	[WireFlow.Right] = Vector2.new(1, 0),
	[WireFlow.Down] = Vector2.new(0, 1),
	[WireFlow.Left] = Vector2.new(-1, 0),
})
local CENTRE = Vector2.new(0.5, 0.5)

-- ── pieces ──────────────────────────────────────────────────────────────────

-- A bar, or a disc, `x`, `y` from the middle of `parent`.
local function bar(
	parent: Instance,
	name: string,
	x: number,
	y: number,
	w: number,
	h: number,
	color: Color3
): Frame
	local frame = Widgets.frame(parent, name, color, 0)
	frame.AnchorPoint = CENTRE
	frame.Position = UDim2.new(0.5, math.round(x), 0.5, math.round(y))
	frame.Size = UDim2.fromOffset(w, h)
	return frame
end

local function disc(
	parent: Instance,
	name: string,
	x: number,
	y: number,
	across: number,
	color: Color3
): Frame
	local frame = bar(parent, name, x, y, across, across, color)
	Widgets.round(frame)
	return frame
end

--[[ How many steps a bend of radius `bend` is walked in, so that discs of radius
     `half` along it stay within ROUGH of a curve: two circles a step apart meet
     that far under the line round them both. ]]
local function discsFor(bend: number, half: number): number
	local step = math.sqrt(8 * ROUGH / (1 / bend + 1 / half))
	return math.ceil(bend * math.pi / 2 / step)
end

--[[ A point on the way through a tile, from its middle: in at side `from`, out at
     side `to`, `share` (0 to 1) of the way. `reach` is how far off the edge of the
     tile is, and `bend` where a wire that turns begins to. ]]
local function through(from: number, to: number, share: number, bend: number, reach: number): Vector2
	local back, out = WAY[from], WAY[to]
	if to == WireFlow.Opposite[from] then
		return out * reach * (share * 2 - 1)
	end
	local arc = bend * math.pi / 2
	local far = share * ((reach - bend) * 2 + arc) - (reach - bend)
	if far <= 0 then
		return back * (bend - far)
	elseif far >= arc then
		return out * (bend + far - arc)
	end
	local turn = far / bend
	return (back + out - out * math.cos(turn) - back * math.sin(turn)) * bend
end

--[[ A bend at rest: the quarter of a ring that lies toward `corner`, the way from the
     tile's middle to the corner it bends round. Returns what carries its color. ]]
local function quarter(parent: Instance, corner: Vector2, radius: number, wide: number): Instance
	local across = radius + wide / 2 + SLACK
	local far = Vector2.new((1 + corner.X) / 2, (1 + corner.Y) / 2)
	local clip = bar(parent, "Bend", corner.X * radius, corner.Y * radius, across, across, COLOR.Background)
	clip.AnchorPoint = far
	clip.BackgroundTransparency = 1
	clip.ClipsDescendants = true
	local function round(size: number): Frame
		local frame = disc(clip, "Round", 0, 0, size, COLOR.Background)
		frame.Position = UDim2.fromScale(far.X, far.Y)
		return frame
	end
	if radius <= wide / 2 then
		-- So wide that it fills the corner it bends round.
		return round(radius * 2 + wide)
	end
	local ring = round(radius * 2 - wide)
	ring.BackgroundTransparency = 1
	return Widgets.stroke(ring, COLOR.Background, wide)
end

-- What a wire is made of, a layer at a time: Frames, and the UIStrokes that are its bends.
type Layers = { [string]: { any } }

--[[ A wire's color: dead or live, and `flash` (0 to 1) of the way to white; the light
     round it goes to a brighter orange, for brown on its way to white is gray. ]]
local function paintWire(layers: Layers, on: boolean, flash: number)
	local look = if on then LIVE else DEAD
	for name, pieces in layers do
		-- A dead wire has no light round it, and a dark edge stays dark through a flash.
		local color = look[name]
		local lit = color
		if name == "Halo" or name == "Glow" then
			lit = color and color:Lerp(COLOR.AccentBright, flash * 0.6)
		elseif name ~= "Edge" then
			lit = color:Lerp(HOT, flash)
		end
		for _, piece in pieces do
			if piece:IsA("UIStroke") then
				piece.Enabled = color ~= nil
				piece.Color = lit or COLOR.Background
			else
				piece.Visible = color ~= nil
				piece.BackgroundColor3 = lit or COLOR.Background
			end
		end
	end
end

-- Takes a Frame of the board's, which is in real pixels, back to the reference pixels everything else here is in.
local function toReference(frame: Frame, factor: number)
	local scale = Instance.new("UIScale")
	scale.Scale = factor
	scale.Parent = frame
end

--[[ The fuse, as the one in the box looks: glass with its element alight between
     two metal caps, its paper band, and a terminal on the far end. ]]
local function drawFuse(parent: Instance)
	disc(parent, "Terminal", -39, 0, 18, COPPER)
	local glass = bar(parent, "Glass", 0, 0, 60, 36, LIVE.Glow)
	Widgets.round(bar(glass, "Element", 0, 0, 56, 14, COLOR.AccentBright))
	Widgets.round(bar(glass, "Core", 0, 0, 52, 5, HOT))
	bar(parent, "Band", -6, 0, 14, 36, PAPER)
	bar(parent, "Stripe", -6, 0, 5, 36, COLOR.Danger)
	for _, side in { -1, 1 } do
		Widgets.round(bar(parent, "Cap", side * 30, 0, 20, 46, METAL), SHAPE.Piece)
		Widgets.round(bar(parent, "Rim", side * 24, 0, 4, 46, METAL_DARK))
	end
end

type Tile = {
	button: TextButton,
	line: UIStroke,
	holders: { Frame }, -- the wire, a Frame a layer, turned as one
	layers: Layers,
	moves: boolean, -- drawn to be turned (`_draw`)
	angle: number, -- where the wire is drawn, in degrees
	from: number,
	goal: number,
	spin: number, -- 0 to 1 through a turn; 1 at rest
	at: number?, -- when the current gets here; nil while it does not
	again: number?, -- when the last of it runs through here on its way to the lamp
	on: boolean,
	flash: number,
	aimed: boolean, -- the mouse is on it
}

-- The straight piece across a gap, between two tiles or between one and the fuse or the lamp (0).
type Join = {
	tile: number,
	side: number,
	next: number,
	layers: Layers,
	shown: boolean,
	on: boolean,
	flash: number,
}

local function turnWire(tile: Tile, degrees: number)
	for _, holder in tile.holders do
		holder.Rotation = degrees
	end
end

-- What a tile looks like now: dead or live, and how much of its flash is left.
local function paintTile(tile: Tile)
	local look = if tile.on then LIVE else DEAD
	tile.button.BackgroundColor3 = look.Tile:Lerp(COLOR.AccentBright, tile.flash * 0.25)
	tile.line.Color = if tile.aimed then COLOR.TextPrimary else look.Line:Lerp(HOT, tile.flash)
	paintWire(tile.layers, tile.on, tile.flash)
end

-- ── the board ───────────────────────────────────────────────────────────────

--[[ The answer a board gives: the quarter turns each tile stands at, row by row,
     and last how many turns were made in all (TowerFuse.read). ]]
function FuseBoard.answer(challenge: any): { number }
	local answer = table.clone(challenge.turns)
	table.insert(answer, challenge.used)
	return answer
end

export type Options = {
	challenge: any, -- the server's deal, and the turns it is standing at
	width: number, -- of `parent`, in reference pixels
	height: number,
	touch: boolean, -- a finger: nothing lights up under it
	bonus: string, -- "BONUS $50"
	fuse: string,
	lamp: string,
	close: GuiButton?, -- the panel's CLOSE, up from the top row
	accepting: () -> boolean, -- whether a turn counts right now
}

function FuseBoard.new(parent: Instance, footer: Instance, options: Options)
	local board = options.challenge
	local columns, rows = board.columns, board.rows
	--[[ In real pixels from here on, the scale layer's factor taken back out of the
	     board's own Frame below: every one a whole number, and even, so that what is
	     centered on a wire's middle has its edges on whole ones too. ]]
	local factor = ScaleLayer.getFactor()
	local function even(length: number): number
		return math.max(math.round(length * factor / 2), 1) * 2
	end
	local gap, wing = even(GAP), even(WING)
	local tall = (options.height * factor - gap * (rows - 1)) / rows
	local across = (options.width * factor - wing * 2 - gap * (columns + 1)) / columns
	local size = math.min(tall, across) // 2 * 2
	local pitch = size + gap
	local wide = pitch * columns - gap
	local widths = {}
	for name, share in LAYERS do
		widths[name] = math.round(size * share / 2) * 2
	end

	local self = setmetatable({
		board = board,
		accepting = options.accepting,
		touch = options.touch,
		factor = factor,
		size = size,
		wide = widths,
		trove = Trove.new(),
		tiles = {} :: { Tile },
		joins = {} :: { Join },
		layers = {} :: { [string]: Frame },
		-- Where a wire's round end is, from the middle of its tile: its edge just touches the tile's.
		bend = (size - widths.Edge) / 2,
		reach = pitch / 2,
		beads = {} :: { Frame },
		lead = {} :: Layers, -- the fuse's own wire
		ring = nil :: Frame?,
		sparks = {},
		pips = {},
		clock = 0,
		flow = nil :: any,
		lampAt = nil :: number?, -- when the lamp comes on
		heard = 0,
		struck = false,
		stirAt = START_DELAY + STIR_AFTER,
		stirring = nil :: number?, -- the tile that is asking to be turned, until one has been
		touched = false,
	}, FuseBoard)

	local root = Widgets.frame(parent, "Fuse", COLOR.Background, 1)
	root.AnchorPoint = CENTRE
	root.Position = UDim2.fromScale(0.5, 0.5)
	root.Size = UDim2.fromOffset(wide + (wing + gap) * 2, pitch * rows - gap)
	toReference(root, 1 / factor)
	self.trove:add(root)
	self.root = root

	local function middle(tile: number): Vector2
		local column, row = (tile - 1) % columns, (tile - 1) // columns
		return Vector2.new(wing + gap + column * pitch + size / 2, row * pitch + size / 2)
	end
	self.middle = middle
	-- The fuse's wire and the lamp's lie as the next tile's would, off either side of the board.
	local first, last = WireFlow.gates(board)
	self.fuseAt = middle(first) + WAY[WireFlow.Left] * pitch
	self.lampOff = middle(last) + WAY[WireFlow.Right] * pitch

	local plate = Widgets.frame(root, "Plate", COLOR.Background, 0.2)
	plate.Position = UDim2.fromOffset(wing, -gap)
	plate.Size = UDim2.fromOffset(wide + gap * 2, pitch * rows + gap)
	plate.ZIndex = Z.Plate
	Widgets.round(plate, math.round(SHAPE.Tile * factor) + gap)
	for place, name in ORDER do
		local layer = Widgets.frame(root, name, COLOR.Background, 1)
		layer.Size = UDim2.fromScale(1, 1)
		layer.ZIndex = Z.Wire + place
		self.layers[name] = layer
	end

	self:_wings(options)
	for index = 1, columns * rows do
		self:_tile(index)
	end
	self:_joins()
	self:_neighbors(options.close)
	self:_bonus(footer, options.bonus)
	self:_run(START_DELAY)
	self:_join()
	return self
end

-- Whether the screen has kept the size this was drawn for; if not, it wants drawing again.
function FuseBoard.fits(self: any): boolean
	return self.factor == ScaleLayer.getFactor()
end

--[[ A wire's pieces in the layers `names`, round `at`, for the `sides` it comes out of:
     one long piece between two that face each other, a bend between two that do not,
     and a round end wherever that leaves none. One that `moves` may be turned.
     Added to `layers`; returns the Frame of each layer, which turn together. ]]
function FuseBoard._wire(
	self: any,
	at: Vector2,
	sides: number,
	names: { string },
	layers: Layers,
	moves: boolean
): { Frame }
	local radius = self.bend
	local holders = {}
	for _, name in names do
		local wide = self.wide[name]
		local holder = Widgets.frame(self.layers[name], "Wire", COLOR.Background, 1)
		holder.AnchorPoint = CENTRE
		holder.Position = UDim2.fromOffset(at.X, at.Y)
		holder.Size = UDim2.fromOffset(self.size, self.size)
		table.insert(holders, holder)
		local pieces, ended = {}, 0
		for place, side in WireFlow.Sides do
			for later = place + 1, #WireFlow.Sides do
				local other = WireFlow.Sides[later]
				if not WireFlow.has(sides, side + other) then
					continue
				end
				if other == WireFlow.Opposite[side] then
					local long = radius * 2 + wide
					local level = WAY[side].X ~= 0
					local piece = bar(
						holder,
						"Straight",
						0,
						0,
						if level then long else wide,
						if level then wide else long,
						COLOR.Background
					)
					Widgets.round(piece)
					table.insert(pieces, piece)
					ended += side + other
				elseif moves then
					local steps = discsFor(radius, wide / 2)
					for step = 1, steps - 1 do
						local on = through(side, other, step / steps, radius, radius)
						table.insert(pieces, disc(holder, "Bend", on.X, on.Y, wide, COLOR.Background))
					end
				else
					table.insert(pieces, quarter(holder, WAY[side] + WAY[other], radius, wide))
				end
			end
		end
		for _, side in WireFlow.Sides do
			if WireFlow.has(sides, side) and not WireFlow.has(ended, side) then
				local tip = WAY[side] * radius
				table.insert(pieces, disc(holder, "End", tip.X, tip.Y, wide, COLOR.Background))
			end
		end
		layers[name] = pieces
	end
	return holders
end

--[[ A tile's wire, drawn again: at rest as it stands, or, to be turned, as it was
     dealt and then turned to where it is. ]]
function FuseBoard._draw(self: any, index: number, moves: boolean)
	local board, tile = self.board, self.tiles[index]
	for _, holder in tile.holders do
		holder:Destroy()
	end
	local sides = if moves
		then board.tiles[index]
		else WireFlow.turned(board.tiles[index], board.turns[index])
	tile.layers = {}
	tile.holders = self:_wire(self.middle(index), sides, if tile.on then ORDER else CABLE, tile.layers, moves)
	tile.moves = moves
	if moves then
		turnWire(tile, tile.angle)
	end
	paintTile(tile)
end

-- The light round a tile's wire, the first time there is any.
function FuseBoard._light(self: any, index: number)
	local board, tile = self.board, self.tiles[index]
	local sides = if tile.moves
		then board.tiles[index]
		else WireFlow.turned(board.tiles[index], board.turns[index])
	for _, holder in self:_wire(self.middle(index), sides, LIGHT, tile.layers, tile.moves) do
		holder.Rotation = if tile.moves then tile.angle else 0
		table.insert(tile.holders, holder)
	end
end

--[[ A straight wire, level with `y`, that runs in under the fuse or the lamp. ]]
function FuseBoard._lead(self: any, y: number, from: number, to: number): Layers
	local layers: Layers = {}
	for _, name in ORDER do
		local wide = self.wide[name]
		local piece = bar(self.layers[name], "Lead", 0, 0, to - from + wide, wide, COLOR.Background)
		piece.Position = UDim2.fromOffset((from + to) / 2, y)
		Widgets.round(piece)
		layers[name] = { piece }
	end
	return layers
end

-- Whether the wire of tile `index`, as it stands, comes out at `side`. The fuse and the lamp (0) always have one there.
function FuseBoard._has(self: any, index: number, side: number): boolean
	local board = self.board
	return index == 0 or WireFlow.has(WireFlow.turned(board.tiles[index], board.turns[index]), side)
end

--[[ The straight pieces across the gaps: every pair of tiles side by side has one,
     and so have the fuse and the first tile, and the last and the lamp. Seen only
     while the two wires really meet (`_join`). ]]
function FuseBoard._joins(self: any)
	local board = self.board
	local long = (self.reach - self.bend) * 2
	local function add(tile: number, side: number, next: number, at: Vector2)
		local join: Join =
			{ tile = tile, side = side, next = next, layers = {}, shown = false, on = false, flash = 0 }
		for _, name in ORDER do
			local wide = self.wide[name]
			local level = WAY[side].X ~= 0
			local piece = bar(
				self.layers[name],
				"Join",
				0,
				0,
				if level then long else wide,
				if level then wide else long,
				COLOR.Background
			)
			piece.Position = UDim2.fromOffset(at.X, at.Y)
			join.layers[name] = { piece }
			piece.Visible = false
		end
		table.insert(self.joins, join)
	end
	for tile in self.tiles do
		for _, side in { WireFlow.Right, WireFlow.Down } do
			local next = WireFlow.beside(board, tile, side)
			if next > 0 then
				add(tile, side, next, self.middle(tile) + WAY[side] * self.reach)
			end
		end
	end
	local first, last = WireFlow.gates(board)
	add(0, WireFlow.Right, first, self.fuseAt + WAY[WireFlow.Right] * self.reach)
	add(last, WireFlow.Right, 0, self.middle(last) + WAY[WireFlow.Right] * self.reach)
end

-- The fuse's place on the left, level with the row its wire comes in at, and the lamp's on the right.
function FuseBoard._wings(self: any, options: Options)
	local across, inset = self.root.Size.X.Offset, math.round(END_IN * self.factor)
	local function wing(name: string, x: number, y: number, word: string, under: number): (Frame, TextLabel)
		local frame = Widgets.frame(self.root, name, COLOR.Background, 1)
		frame.AnchorPoint = CENTRE
		frame.Position = UDim2.fromOffset(x, y)
		frame.Size = UDim2.fromOffset(END_IN * 2, END_IN * 2)
		frame.ZIndex = Z.Ends
		toReference(frame, self.factor)
		local label = Widgets.label(frame, "Word", FONT.Heading, TEXT.Body, COLOR.TextSecondary)
		label.AnchorPoint = CENTRE
		label.Position = UDim2.new(0.5, 0, 0.5, under)
		label.Size = UDim2.fromOffset(END_IN * 2, TEXT.Body + 4)
		label.TextXAlignment = Enum.TextXAlignment.Center
		label.ZIndex = 5
		label.Text = word
		return frame, label
	end
	-- Its light starts where the fuse does, and so goes all round it.
	self.lead = self:_lead(self.fuseAt.Y, self.wide.Halo / 2, self.fuseAt.X + self.bend)
	paintWire(self.lead, true, 0)
	drawFuse(wing("FuseEnd", inset, self.fuseAt.Y, options.fuse, 40))

	-- The word stands clear of the rays, which are there only once it is lit.
	local lamp, word =
		wing("LampEnd", across - inset, self.lampOff.Y, options.lamp, RAY_OUT + 5 + TEXT.Body / 2)
	local parts = {
		word = word,
		lead = self:_lead(self.lampOff.Y, self.lampOff.X - self.bend, across - inset),
		halo = {},
		rays = {},
		filament = {},
	}
	for index, wide in { 64, 84, 104 } do
		parts.halo[index] = disc(lamp, "Halo", 0, 0, wide, GLASS_ON)
	end
	-- All round the glass, but for the side its socket is on.
	for index = -3, 3 do
		local turn = math.rad(index * 40)
		local middle = (RAY_IN + RAY_OUT) / 2
		local ray =
			bar(lamp, "Ray", math.cos(turn) * middle, math.sin(turn) * middle, RAY_OUT - RAY_IN, 4, GLASS_ON)
		ray.Rotation = math.deg(turn)
		Widgets.round(ray)
		table.insert(parts.rays, ray)
	end
	Widgets.round(bar(lamp, "Socket", -30, 0, 20, 30, METAL_DARK), SHAPE.Piece)
	for thread = 0, 2 do
		Widgets.round(bar(lamp, "Thread", -36 + thread * 6, 0, 3, 32, METAL))
	end
	parts.glass = disc(lamp, "Glass", 0, 0, GLASS, GLASS_OFF)
	parts.rim = Widgets.edge(parts.glass, nil, COLOR.TextDim, 2)
	for _, y in { -6, 6 } do
		local leg = bar(parts.glass, "Filament", -11, y, 20, 3, METAL)
		Widgets.round(leg)
		table.insert(parts.filament, leg)
	end
	parts.loop = disc(parts.glass, "Loop", 3, 0, 12, METAL)
	parts.loop.BackgroundTransparency = 1
	parts.loopLine = Widgets.edge(parts.loop, nil, METAL, 3)
	self.lamp = parts
	self:_paintLamp(0)
end

function FuseBoard._tile(self: any, index: number)
	local size = self.size
	local at = self.middle(index)
	local button = Widgets.button(self.root, "Tile" .. index)
	button.Position = UDim2.fromOffset(at.X - size / 2, at.Y - size / 2)
	button.Size = UDim2.fromOffset(size, size)
	button.BackgroundTransparency = 0
	button.ZIndex = Z.Tile
	-- The board's own ring (`_focus`): this one would lie under the wires.
	button.SelectionImageObject = Widgets.frame(nil :: any, "NoFocus", COLOR.Background, 1)
	local radius = math.round(SHAPE.Tile * self.factor)

	local angle = self.board.turns[index] * 90
	local tile: Tile = {
		button = button,
		line = Widgets.edge(button, radius, nil, SHAPE.Edge * self.factor),
		holders = {},
		layers = {},
		moves = false,
		angle = angle,
		from = angle,
		goal = angle,
		spin = 1,
		at = nil,
		again = nil,
		on = false,
		flash = 0,
		aimed = false,
	}
	self.tiles[index] = tile
	self:_draw(index, false)

	self.trove:connect(button.Activated, function()
		self:turn(index, false)
	end)
	self.trove:connect(button.MouseButton2Click, function()
		self:turn(index, true)
	end)
	if self.touch then
		--[[ The wires lie over the tiles, and a finger is given to what lies on top (docs/LOOK.md): so what it
		     presses lies over the wires. The tile itself stays what a controller goes to. ]]
		local over = Widgets.button(self.root, "Over" .. index)
		over.Position = button.Position
		over.Size = button.Size
		over.ZIndex = Z.Over
		over.Selectable = false
		Widgets.round(over, radius)
		self.trove:connect(over.Activated, function()
			self:turn(index, false)
		end)
	end
	if not self.touch then
		self.trove:connect(button.MouseEnter, function()
			tile.aimed = true
			paintTile(tile)
		end)
		self.trove:connect(button.MouseLeave, function()
			tile.aimed = false
			paintTile(tile)
		end)
	end
end

--[[ Where a stick or the D-pad goes from each tile: the one beside it, and never
     off the board by accident. Only the top row leads out of it, to CLOSE. ]]
function FuseBoard._neighbors(self: any, close: GuiButton?)
	for index, tile in self.tiles do
		local button = tile.button
		local function beside(side: number): GuiButton
			local next = self.tiles[WireFlow.beside(self.board, index, side)]
			return if next then next.button else button
		end
		button.NextSelectionUp = if index <= self.board.columns and close then close else beside(WireFlow.Up)
		button.NextSelectionRight = beside(WireFlow.Right)
		button.NextSelectionDown = beside(WireFlow.Down)
		button.NextSelectionLeft = beside(WireFlow.Left)
	end
	if close then
		close.NextSelectionDown = self.tiles[self.board.columns].button
		self.trove:add(function()
			close.NextSelectionDown = nil
		end)
	end
end

-- The bonus: its word, and a light for every turn a clean job still has. Each turn puts one out.
function FuseBoard._bonus(self: any, footer: Instance, word: string)
	local row = Widgets.frame(footer, "Bonus", COLOR.Background, 1)
	row.Size = UDim2.new(0, 340, 1, 0)
	self.trove:add(row)
	local label = Widgets.label(row, "Word", FONT.Heading, TEXT.Body, COLOR.AccentBright)
	label.Size = UDim2.new(0, 80, 1, 0)
	label.Text = word
	self.bonusWord = label
	-- A board of twenty tiles has more of them than one of twelve, and no more room.
	local apart = math.min(11, (row.Size.X.Offset - 84) / self.board.budget)
	for index = 1, self.board.budget do
		local pip = Widgets.frame(row, "Pip", COLOR.AccentBright, 0)
		pip.AnchorPoint = Vector2.new(0, 0.5)
		pip.Position = UDim2.new(0, 84 + (index - 1) * apart, 0.5, 0)
		pip.Size = UDim2.fromOffset(math.min(7, apart - 3), 16)
		Widgets.round(pip)
		self.pips[index] = pip
	end
	self:_paintBonus()
end

-- ── what it looks like now ──────────────────────────────────────────────────

function FuseBoard._paintBonus(self: any)
	local left = math.max(self.board.budget - self.board.used, 0)
	for index, pip in self.pips do
		pip.BackgroundColor3 = if index <= left then COLOR.AccentBright else COLOR.PanelRaised
	end
	self.bonusWord.TextColor3 = if self.board.used <= self.board.budget
		then COLOR.AccentBright
		else COLOR.TextDim
end

-- The lamp, `lit` from 0 to 1, and the wire that runs to it.
function FuseBoard._paintLamp(self: any, lit: number)
	local parts = self.lamp
	paintWire(parts.lead, lit > 0, 0)
	parts.glass.BackgroundColor3 = GLASS_OFF:Lerp(GLASS_ON, lit)
	parts.rim.Color = COLOR.TextDim:Lerp(HOT, lit)
	local filament = METAL_DARK:Lerp(HOT, lit)
	for _, piece in parts.filament do
		piece.BackgroundColor3 = filament
	end
	parts.loopLine.Color = filament
	for index, halo in parts.halo do
		halo.BackgroundTransparency = 1 - lit * (0.34 - index * 0.08)
	end
	for _, ray in parts.rays do
		ray.BackgroundTransparency = 1 - lit
	end
	parts.word.TextColor3 = COLOR.TextSecondary:Lerp(GLASS_ON, lit)
	self.lampOn = lit > 0
end

--[[ Which of the pieces across the gaps are there: those between two wires that
     meet, once both tiles are at rest. ]]
function FuseBoard._join(self: any)
	for _, join in self.joins do
		local a, b = self.tiles[join.tile], self.tiles[join.next]
		local meets = self:_has(join.tile, join.side)
			and self:_has(join.next, WireFlow.Opposite[join.side])
			and (a == nil or a.spin == 1)
			and (b == nil or b.spin == 1)
		join.shown = meets
		if not meets then
			for _, pieces in join.layers do
				pieces[1].Visible = false
			end
			if not a then
				paintWire(self.lead, true, 0)
			end
		end
	end
	self:_paintJoins(true)
end

-- A piece across a gap is lit when both its ends are, and flashes with them. Painted `anew`, or when that changed.
function FuseBoard._paintJoins(self: any, anew: boolean)
	for _, join in self.joins do
		if not join.shown then
			continue
		end
		local a, b = self.tiles[join.tile], self.tiles[join.next]
		local on = (if a then a.on else true) and (if b then b.on elseif a then self.lampOn else true)
		local flash = if on then math.max(if a then a.flash else 0, if b then b.flash else 0) else 0
		if anew or on ~= join.on or flash ~= join.flash then
			join.on, join.flash = on, flash
			paintWire(join.layers, on, flash)
			if not a then
				-- The fuse's own wire flashes with the first tile, or the flash would end in a straight line there.
				paintWire(self.lead, true, flash)
			end
		end
	end
end

-- ── the current ─────────────────────────────────────────────────────────────

--[[ Where the current goes with the tiles as they stand. What is lit stays lit, what
     is cut off is dark at once, and what is new lights from `from` on, one tile
     after another. ]]
function FuseBoard._run(self: any, from: number)
	local board, tiles = self.board, self.tiles
	local flow = WireFlow.flow(board, board.turns)
	self.flow = flow
	local pace = if UiMotion.isReduced() then 0 else RUN_STEP
	local nearest = math.huge
	for index, tile in tiles do
		if flow.depth[index] > 0 and not tile.at then
			nearest = math.min(nearest, flow.depth[index])
		end
	end
	for index, tile in tiles do
		local depth = flow.depth[index]
		if depth == 0 then
			tile.at = nil
		elseif not tile.at then
			tile.at = from + (depth - nearest) * pace
		end
	end
	if not flow.lit then
		return
	end
	-- And once more from the fuse, down the way to the lamp, which comes on when it gets there.
	local _, last = WireFlow.gates(board)
	local line = {}
	local tile = last
	while tile > 0 do
		table.insert(line, 1, tile)
		tile = WireFlow.beside(board, tile, flow.from[tile])
	end
	for place, index in line do
		local passes = from + place * pace
		tiles[index].again = passes
		tiles[index].at = math.min(tiles[index].at, passes)
	end
	self.lampAt = from + (#line + 1) * pace
end

--[[ A tile that is being turned joins nothing: it goes dark with all that had the
     current through it, to light again as the current runs back in (`_run`). ]]
function FuseBoard._cut(self: any, index: number)
	local without = table.clone(self.board)
	without.tiles = table.clone(self.board.tiles)
	without.tiles[index] = 0
	local flow = WireFlow.flow(without, self.board.turns)
	for other, tile in self.tiles do
		if flow.depth[other] == 0 then
			tile.at = nil
			tile.on = false
			tile.flash = 0
			paintTile(tile)
		end
	end
end

--[[ Turns a tile a quarter, back when `back`. Not once the lamp is lit: there is
     nothing left to turn. ]]
function FuseBoard.turn(self: any, index: number, back: boolean)
	local board, tile = self.board, self.tiles[index]
	if not tile or self.flow.lit or not self.accepting() then
		return
	end
	board.turns[index] = (board.turns[index] + (if back then 3 else 1)) % 4
	board.used += 1
	board.focus = index
	self.touched = true
	tile.from = tile.angle
	tile.goal += if back then -90 else 90
	tile.spin = if UiMotion.isReduced() then 1 else 0
	tile.angle = if tile.spin == 1 then tile.goal else tile.angle
	if tile.spin < 1 then
		self:_cut(index)
	end
	self:_draw(index, tile.spin < 1)
	self:_join()
	UiSound.play(CUE.Press)
	self:_run(self.clock + (if tile.spin == 1 then 0 else TURN_TIME))
	self:_paintBonus()
end

-- The tile a gamepad is on, nil when it is on none of them.
function FuseBoard._selected(self: any): number?
	local selected = GuiService.SelectedObject
	if selected then
		for index, tile in self.tiles do
			if tile.button == selected then
				return index
			end
		end
	end
	return nil
end

-- That tile, turned back: X.
function FuseBoard.turnFocused(self: any)
	local on = self:_selected()
	if on then
		self:turn(on, true)
	end
end

-- The tile a gamepad starts on: the last one turned, else the one the current stops at.
function FuseBoard.first(self: any): GuiButton
	return self.tiles[self.board.focus or self:_break()].button
end

-- The current reaches the lamp.
function FuseBoard.lit(self: any): boolean
	return self.flow.lit
end

-- It does, and the lamp is still to come on for good: good news waits for it.
function FuseBoard.striking(self: any): boolean
	return self.flow.lit and not self.struck
end

-- The tile the current stops at: the one it cannot get into, or the one it cannot get out of.
function FuseBoard._break(self: any): number
	local flow = self.flow
	local deepest, found = -1, WireFlow.gates(self.board)
	for _, stop in flow.ends do
		local depth = if stop.tile > 0 then flow.depth[stop.tile] else 0
		if depth > deepest then
			deepest = depth
			found = if stop.next > 0 then stop.next else stop.tile
		end
	end
	return found
end

-- ── each frame ──────────────────────────────────────────────────────────────

function FuseBoard.step(self: any, dt: number)
	self.clock += dt
	local clock, still = self.clock, UiMotion.isReduced()

	self:_stir(clock, still)
	local reached, rested = 0, false
	for index, tile in self.tiles do
		if tile.spin < 1 then
			tile.spin = math.min(tile.spin + dt / TURN_TIME, 1)
			tile.angle = UiMotion.lerp(tile.from, tile.goal, UiMotion.ease.outQuad(tile.spin))
			if tile.spin == 1 then
				self:_draw(index, false)
				rested = true
			else
				turnWire(tile, tile.angle)
			end
		end

		local on = tile.at ~= nil and clock >= tile.at
		local arrives = on and (not tile.on or (tile.again ~= nil and clock >= tile.again))
		if arrives then
			tile.again = nil
			reached = math.max(reached, self.flow.depth[index])
		end
		if arrives or on ~= tile.on or tile.flash > 0 then
			tile.on = on
			if on and not tile.layers.Halo then
				self:_light(index)
			end
			tile.flash = if still or not on
				then 0
				elseif arrives then 1
				else math.max(tile.flash - dt / FLASH_TIME, 0)
			paintTile(tile)
		end
	end
	if rested then
		self:_join()
	else
		self:_paintJoins(false)
	end
	if reached > 0 then
		UiSound.play(CUE.Current, nil, reached / #self.tiles)
	end

	self:_focus()
	self:_flowAlong(still)
	self:_spark(dt, still)

	if self.lampAt and not self.struck and clock >= self.lampAt then
		local age = clock - self.lampAt
		local lit, done = UiMotion.strikeAt(age, FEEL.StrikeFast)
		self.heard = UiMotion.strikeTicks(age, FEEL.StrikeFast, AudioConfig.UI.TubeStrike, self.heard)
		self:_paintLamp(lit)
		self.struck = done
	end
end

--[[ A gamepad's focus: a ring round the tile it is on, over the wires that cross its
     edge, and white, so that it is never taken for a live tile's orange line. ]]
function FuseBoard._focus(self: any)
	local on = self:_selected()
	local ring = self.ring
	if on and not ring then
		ring = bar(self.root, "Focus", 0, 0, self.size + 8, self.size + 8, COLOR.TextPrimary)
		ring.BackgroundTransparency = 1
		ring.ZIndex = Z.Focus
		Widgets.edge(ring, math.round(SHAPE.Tile * self.factor) + 4, COLOR.TextPrimary, 3 * self.factor)
		self.ring = ring
	end
	if ring then
		ring.Visible = on ~= nil
		if on then
			local at = self.middle(on)
			ring.Position = UDim2.fromOffset(at.X, at.Y)
		end
	end
end

--[[ The light along the live wires: beads half a tile apart, out of the fuse, round
     every bend and down every branch, so that together they run on to the lamp. One
     that comes to an open end stops there, where the sparks are. ]]
function FuseBoard._flowAlong(self: any, still: boolean)
	local board, shown = self.board, 0
	local bend, reach = self.bend, self.reach
	local run = self.clock * BEAD_SPEED % 0.5
	-- `low` and `high`: seen only so far off the middle, toward `to`.
	local function along(middle: Vector2, from: number, to: number, low: number, high: number)
		for half = 0, 1 do
			local at = through(from, to, run + half / 2, bend, reach)
			local off = at:Dot(WAY[to])
			if off < low or off > high then
				continue
			end
			shown += 1
			local bead = self.beads[shown]
			if not bead then
				bead = disc(self.root, "Bead", 0, 0, math.round(self.size * BEAD / 2) * 2, HOT)
				bead.ZIndex = Z.Bead
				self.beads[shown] = bead
			end
			bead.Position = UDim2.fromOffset(middle.X + at.X, middle.Y + at.Y)
			bead.Visible = true
		end
	end
	if not still then
		local first, last = WireFlow.gates(board)
		along(self.fuseAt, WireFlow.Left, WireFlow.Right, 0, if self.tiles[first].on then reach else bend)
		if self.lampOn then
			along(self.lampOff, WireFlow.Left, WireFlow.Right, -reach, 0)
		end
		for index, tile in self.tiles do
			if not tile.on or tile.spin < 1 then
				continue
			end
			for _, side in WireFlow.Sides do
				if side ~= self.flow.from[index] and self:_has(index, side) then
					local next = WireFlow.beside(board, index, side)
					local goes = if index == last and side == WireFlow.Right
						then self.lampOn
						else next > 0 and self.tiles[next].on and self:_has(
							next,
							WireFlow.Opposite[side]
						)
					along(
						self.middle(index),
						self.flow.from[index],
						side,
						-reach,
						if goes then reach else bend
					)
				end
			end
		end
	end
	for index = shown + 1, #self.beads do
		self.beads[index].Visible = false
	end
end

--[[ Until somebody has turned one, the tile the current stops at shakes its wire
     now and then: it can be turned. ]]
function FuseBoard._stir(self: any, clock: number, still: boolean)
	local was = self.stirring
	local age = (clock - self.stirAt) / STIR_TIME
	if age >= 1 then
		self.stirAt += STIR_EVERY
	end
	local now = if self.touched or self.flow.lit or still or age < 0 or age >= 1 then nil else self:_break()
	self.stirring = now
	-- One that is being turned by now draws itself when it is done.
	if was and was ~= now and self.tiles[was].spin == 1 then
		self:_draw(was, false)
	end
	if now then
		local tile = self.tiles[now]
		if not tile.moves then
			self:_draw(now, true)
		end
		turnWire(tile, tile.angle + math.sin(age * math.pi * 4) * STIR_DEGREES * (1 - age))
	end
end

-- One spark's next moment. Standing still, it is an eight-pointed star.
local function jump(spark: any, way: Vector2, dt: number, still: boolean)
	if still then
		for index, point in spark.points do
			point.Rotation = index * 45
			point.Size = UDim2.fromOffset(if index % 2 == 0 then 44 else 28, 4)
		end
		for _, bit in spark.bits do
			bit.frame.Visible = false
		end
		return
	end
	spark.next -= dt
	if spark.next <= 0 then
		spark.next = SPARK_EVERY
		for index, point in spark.points do
			point.Rotation = index * 45 + math.random(-20, 20)
			point.Size = UDim2.fromOffset(math.random(16, 54), math.random(3, 4))
		end
	end
	for _, bit in spark.bits do
		bit.age += dt
		if bit.age >= bit.life then
			-- Thrown on the way the current was going, and to the sides of it.
			local side = math.random(-100, 100) / 100
			bit.age, bit.life = 0, math.random(18, 42) / 100
			bit.way = (way + Vector2.new(-way.Y, way.X) * side) * math.random(50, 120)
			bit.frame.Visible = true
		end
		local fallen = 260 * bit.age * bit.age
		bit.frame.Position = UDim2.new(0.5, bit.way.X * bit.age, 0.5, bit.way.Y * bit.age + fallen)
		bit.frame.BackgroundTransparency = bit.age / bit.life * 0.7
	end
end

--[[ Sparks where the current stops: one star for each end of it that has been
     reached, jumping about, with a few bits thrown off it. ]]
function FuseBoard._spark(self: any, dt: number, still: boolean)
	local shown = 0
	if not self.flow.lit then
		for _, stop in self.flow.ends do
			-- On the tip of the wire it cannot get out of: a tile's, or the fuse's own.
			local tile = self.tiles[stop.tile]
			if not tile or (tile.on and tile.spin == 1) then
				shown += 1
				local spark = self.sparks[shown] or self:_newSpark(shown)
				local middle = if tile then self.middle(stop.tile) else self.fuseAt
				local at = middle + WAY[stop.side] * (self.bend + self.wide.Jacket / 2)
				spark.root.Position = UDim2.fromOffset(at.X, at.Y)
				spark.root.Visible = true
				jump(spark, WAY[stop.side], dt, still)
			end
		end
	end
	for index = shown + 1, #self.sparks do
		self.sparks[index].root.Visible = false
	end
end

function FuseBoard._newSpark(self: any, index: number)
	local root = Widgets.frame(self.root, "Spark", COLOR.Background, 1)
	root.Size = UDim2.fromOffset(0, 0)
	root.ZIndex = Z.Spark
	toReference(root, self.factor)
	local spark = { root = root, next = 0, points = {}, bits = {} }
	disc(root, "Glow", 0, 0, 46, COLOR.AccentBright).BackgroundTransparency = 0.72
	for bit = 1, BITS do
		local frame = disc(root, "Bit", 0, 0, 5, COLOR.AccentBright)
		frame.Visible = false
		spark.bits[bit] = { frame = frame, age = 0, life = 0, way = Vector2.zero }
	end
	for point = 1, 4 do
		spark.points[point] = bar(root, "Point", 0, 0, 30, 3, HOT)
		spark.points[point].Rotation = point * 45
		Widgets.round(spark.points[point])
	end
	disc(root, "Core", 0, 0, 13, HOT)
	self.sparks[index] = spark
	return spark
end

function FuseBoard.destroy(self: any)
	self.trove:destroy()
end

return FuseBoard
