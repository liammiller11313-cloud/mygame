--!strict
--[[
	LifelineBeacon — one of LIFELINE's beacons, as Instances: the square, the
	glyph inside it, the bar under it and the caption beside it. All of it with
	round corners and round ends, like the marks of UI/CalloutController.

	LifelineController decides who a beacon is for, what it says, where it goes
	and how it comes and goes; this is only how that looks. It owns no loop and
	no ScreenGui — the controller builds five of these into its own layer at
	init and drives them from its one frame loop — and every setter here writes
	its property only when the value has actually changed, so a beacon holding
	still costs nothing.

	── WHAT ONE IS ─────────────────────────────────────────────────────────────
	A Lifeline.Beacon square on Panel at 0.15, inside a Lifeline.Stroke box in
	the teammate's identity colour. Inside it, one glyph:

	  cross  two CrossLength x CrossThickness bars in TextPrimary — down, or
	         hanging from a ledge, or dead with somebody here who can bring them
	         back. A death takes the upright away.
	  bang   a red "!", drawn as a bar over a dot — pinned.
	  bulb   Wally's: an AccentBright bulb, 12 across, in a halo of 24 at 0.75.

	Under it, a 28 x 4 AccentBright bar on a dark track: a revive's progress,
	or Wally's health. Beside it, the caption: the name at Small, and under it
	what is wrong, or how long until it is put right, and how far, at Tiny — the
	two smallest sizes this interface allows, and at the phone's 0.75 floor still
	nine real pixels.

	── TWO SCALES ──────────────────────────────────────────────────────────────
	The square carries one UIScale, which a UiMotion.Punch owns: the pop it
	arrives with and the breath it holds. The glyph carries its own, so a
	revive can swell the cross alone while the square fades round it. The bar
	and the caption carry neither — text that breathes is text nobody can read.

	── THE CAPTION'S FOUR PLACES ───────────────────────────────────────────────
	Above, below, left or right of the square: the controller picks, from the
	bearing and from how much room there is (see LifelineController's
	sideFor). Four discrete places rather than a continuous anchor, so the
	caption moves when its beacon swings into another quarter and not on every
	frame of a turn. SIDES carries each one's box, which the controller uses to
	keep captions off the TopStack, off the subtitles and off each other.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local InfectedConfig = require(Shared.Config.InfectedConfig)
local UITheme = require(Shared.Config.UITheme)

local RoundBar = require(script.Parent.RoundBar)
local UiMotion = require(script.Parent.UiMotion)
local Widgets = require(script.Parent.Widgets)

local COLOR = UITheme.Color
local FONT = UITheme.Font
local LIFE = UITheme.Lifeline
local TEXT = UITheme.TextSize

local HALF = LIFE.Beacon / 2
--[[ How far under the square the revive bar starts. The square's 2 px stroke
     is drawn OUTSIDE it (Border mode), so this is that stroke plus a visible
     gap of the same again. ]]
local BAR_GAP = LIFE.Stroke * 2
-- How far a beacon's block reaches above its centre: half the square and its stroke.
local BLOCK_ABOVE = HALF + LIFE.Stroke
-- And below it: half the square, the gap past the stroke, the bar.
local BLOCK_BELOW = HALF + BAR_GAP + LIFE.BarHeight
-- Between the block and its caption.
local CAPTION_GAP = 4
--[[ Wide enough for a twenty-character display name at Small in Oswald, which
     is the longest Roblox allows; a longer one is cut with an ellipsis rather
     than run into the next beacon. ]]
local CAPTION_WIDTH = 170
local NAME_HEIGHT = TEXT.Small + 3
local STATUS_HEIGHT = TEXT.Small + 3
local CAPTION_HEIGHT = NAME_HEIGHT + STATUS_HEIGHT

-- "Panel at 0.15": the square's fill. The track the bar fills along is darker.
local BOX_REST = 0.15
local TRACK_REST = 0.35
-- Wally's halo: "a 24 x 24 halo at 0.75" round a 12 x 12 bulb.
local HALO_SIZE = 24
local HALO_REST = 0.75
local BULB_SIZE = 12
-- The pin's "!": a bar over a dot, as wide as the cross's bars, centred in the square.
local BANG_BAR = 10
local BANG_DOT = 4
local BANG_GAP = 2
-- A person: a head and shoulders of one height, and how far each is from the middle.
local HEAD = 7
local HEAD_UP = 4.5
local SHOULDERS = 14
--[[ The captions' outline at full strength. They are read over the whole 3D
     scene — muzzle flash, fire, a white sky — so they carry a dark stroke, the
     way the waypoint's caption does, and it fades with them. ]]
local CAPTION_OUTLINE = 0.4
local SEPARATOR = " · "
local WALLY_NAME = "WALLY"

-- One line, as wide as it likes: GetTextSize wraps at the bound it is given.
local MEASURE_BOUND = Vector2.new(9999, 200)

--[[ One of the caption's places: the four round the square, and over or under it with its
     end on the square's own, for one with the pad right beside it. `position` is in the beacon's own frame
     (its top-left is 0,0 and the square's centre is HALF,HALF); the four
     extents are the caption's box relative to the square's centre, which is
     what the controller tests against the screen and against other captions. ]]
export type Side = {
	anchor: Vector2,
	position: UDim2,
	align: Enum.TextXAlignment,
	left: number,
	right: number,
	top: number,
	bottom: number,
}

local SIDES: { [string]: Side } = table.freeze({
	Above = table.freeze({
		anchor = Vector2.new(0.5, 1),
		position = UDim2.fromOffset(HALF, -CAPTION_GAP),
		align = Enum.TextXAlignment.Center,
		left = -CAPTION_WIDTH / 2,
		right = CAPTION_WIDTH / 2,
		top = -(HALF + CAPTION_GAP + CAPTION_HEIGHT),
		bottom = -(HALF + CAPTION_GAP),
	}),
	Below = table.freeze({
		anchor = Vector2.new(0.5, 0),
		position = UDim2.fromOffset(HALF, HALF + BLOCK_BELOW + CAPTION_GAP),
		align = Enum.TextXAlignment.Center,
		left = -CAPTION_WIDTH / 2,
		right = CAPTION_WIDTH / 2,
		top = BLOCK_BELOW + CAPTION_GAP,
		bottom = BLOCK_BELOW + CAPTION_GAP + CAPTION_HEIGHT,
	}),
	AboveInside = table.freeze({
		anchor = Vector2.new(1, 1),
		position = UDim2.fromOffset(LIFE.Beacon, -CAPTION_GAP),
		align = Enum.TextXAlignment.Right,
		left = HALF - CAPTION_WIDTH,
		right = HALF,
		top = -(HALF + CAPTION_GAP + CAPTION_HEIGHT),
		bottom = -(HALF + CAPTION_GAP),
	}),
	BelowInside = table.freeze({
		anchor = Vector2.new(1, 0),
		position = UDim2.fromOffset(LIFE.Beacon, HALF + BLOCK_BELOW + CAPTION_GAP),
		align = Enum.TextXAlignment.Right,
		left = HALF - CAPTION_WIDTH,
		right = HALF,
		top = BLOCK_BELOW + CAPTION_GAP,
		bottom = BLOCK_BELOW + CAPTION_GAP + CAPTION_HEIGHT,
	}),
	Right = table.freeze({
		anchor = Vector2.new(0, 0.5),
		position = UDim2.fromOffset(LIFE.Beacon + CAPTION_GAP, HALF),
		align = Enum.TextXAlignment.Left,
		left = HALF + CAPTION_GAP,
		right = HALF + CAPTION_GAP + CAPTION_WIDTH,
		top = -CAPTION_HEIGHT / 2,
		bottom = CAPTION_HEIGHT / 2,
	}),
	Left = table.freeze({
		anchor = Vector2.new(1, 0.5),
		position = UDim2.fromOffset(-CAPTION_GAP, HALF),
		align = Enum.TextXAlignment.Right,
		left = -(HALF + CAPTION_GAP + CAPTION_WIDTH),
		right = -(HALF + CAPTION_GAP),
		top = -CAPTION_HEIGHT / 2,
		bottom = CAPTION_HEIGHT / 2,
	}),
})

local LifelineBeacon = {}
LifelineBeacon.__index = LifelineBeacon

LifelineBeacon.SIDES = SIDES
LifelineBeacon.BLOCK_ABOVE = BLOCK_ABOVE
LifelineBeacon.BLOCK_BELOW = BLOCK_BELOW

--[[ A beacon: its Instances, what was last written to them, and the state the
     controller keeps on it. `owner` is the controller's record of the teammate
     it is drawing, nil for Wally's and for a free one; `mode` is what it is
     doing — "idle", "live", "hide", or how it is leaving ("revived", "freed",
     "dead", "gone", and for Wally "struck"). ]]
export type Beacon = typeof(setmetatable(
	{} :: {
		index: number,
		holder: Frame,
		box: Frame,
		boxStroke: UIStroke,
		punch: UiMotion.Punch,
		glyphScale: UIScale,
		crossH: Frame,
		crossV: Frame,
		bang: Frame,
		bangDot: Frame,
		halo: Frame,
		bulb: Frame,
		-- Somebody on their feet: a head over a pair of shoulders.
		head: Frame,
		shoulders: Frame,
		bar: Frame,
		fill: Frame,
		caption: Frame,
		nameLabel: TextLabel,
		statusLabel: TextLabel,
		strike: Frame,
		strikeWidth: number,

		owner: any,
		mode: string,
		t: number,
		alpha: number,
		from: number,
		kick: boolean,
		angle: number,
		drawAngle: number,
		-- "ring" or "body", or "" for one that has not been put anywhere yet.
		place: string,
		-- What is left of the way across from one to the other, in seconds, and where it set out from.
		slide: number,
		fromX: number,
		fromY: number,
		-- Whether it is over the crosshair, and how far it has faded for that: 1 is not at all.
		near: boolean,
		dim: number,
		order: number,
		tone: Color3,
		toneAt: number,
		crossLit: number,

		glyphMode: string,
		crossHeight: number,
		glyphScaleShown: number,
		side: string,
		x: number,
		y: number,
		fillWidth: number,
		statusKind: string,
		statusPin: string,
		statusMetres: number,
		statusSeconds: number,
		nameShown: string,
	},
	LifelineBeacon
))

--[[ Every animated property, written only when it changes — compared against
     what was last WRITTEN, never read back: Roblox keeps these as 32-bit
     floats, so a value read back is not the value written, and a
     read-and-compare would rewrite a beacon holding perfectly still every
     frame. Shared by the five beacons; keyed by the Instance. ]]
local backgroundWritten: { [Instance]: number } = {}
local textWritten: { [Instance]: number } = {}
local strokeWritten: { [Instance]: number } = {}
local colorWritten: { [Instance]: Color3 } = {}

local function fadeFrame(frame: Frame, transparency: number)
	if backgroundWritten[frame] ~= transparency then
		backgroundWritten[frame] = transparency
		frame.BackgroundTransparency = transparency
	end
end

-- The text and its outline together: an outline left behind by a fading word is a ghost of it.
local function fadeText(label: TextLabel, transparency: number)
	if textWritten[label] ~= transparency then
		textWritten[label] = transparency
		label.TextTransparency = transparency
		label.TextStrokeTransparency = 1 - (1 - CAPTION_OUTLINE) * (1 - transparency)
	end
end

local function fadeStroke(stroke: UIStroke, transparency: number)
	if strokeWritten[stroke] ~= transparency then
		strokeWritten[stroke] = transparency
		stroke.Transparency = transparency
	end
end

local function tintFrame(frame: Frame, color: Color3)
	if colorWritten[frame] ~= color then
		colorWritten[frame] = color
		frame.BackgroundColor3 = color
	end
end

local function tintStroke(stroke: UIStroke, color: Color3)
	if colorWritten[stroke] ~= color then
		colorWritten[stroke] = color
		stroke.Color = color
	end
end

local function setShown(object: GuiObject, visible: boolean)
	if object.Visible ~= visible then
		object.Visible = visible
	end
end

local function hex(color: Color3): string
	return string.format(
		"#%02X%02X%02X",
		math.floor(color.R * 255 + 0.5),
		math.floor(color.G * 255 + 0.5),
		math.floor(color.B * 255 + 0.5)
	)
end

-- Danger as a RichText colour, for the pinning special and for DEAD; and the panel's for UP IN 3.
local DANGER_HEX = hex(COLOR.Danger)
local HELP_HEX = hex(COLOR.AccentBright)

local function textWidth(text: string, font: Enum.Font, size: number): number
	local ok, bounds = pcall(function()
		return TextService:GetTextSize(text, size, font, MEASURE_BOUND)
	end)
	if ok and typeof(bounds) == "Vector2" then
		return bounds.X
	end
	return #text * size * 0.6
end

-- "HUNTER" from "Hunter", through the roster's own name for it.
local function pinName(kind: string): string
	if kind == "" then
		return "PINNED"
	end
	local definition = InfectedConfig.get(kind)
	return string.upper(if definition then definition.displayName else kind)
end

-- A bar of the glyph, centred on the square unless placed otherwise.
local function glyphBar(parent: Instance, name: string, color: Color3, width: number, height: number): Frame
	local bar = Widgets.frame(parent, name, color, 1)
	bar.AnchorPoint = Vector2.new(0.5, 0.5)
	bar.Position = UDim2.fromScale(0.5, 0.5)
	bar.Size = UDim2.fromOffset(width, height)
	Widgets.round(bar)
	return bar
end

local function captionLabel(
	parent: Instance,
	name: string,
	size: number,
	color: Color3,
	height: number
): TextLabel
	local label = Widgets.label(parent, name, FONT.Heading, size, color)
	label.Size = UDim2.new(1, 0, 0, height)
	label.TextStrokeColor3 = COLOR.Background
	label.TextStrokeTransparency = 1
	label.TextTransparency = 1
	label.TextTruncate = Enum.TextTruncate.AtEnd
	return label
end

--[[ Builds one beacon, hidden, into `parent` (the controller's scaled layer).
     `wally` makes it Wally's: his name, and a strike sized to it. ]]
function LifelineBeacon.new(parent: Instance, index: number, wally: boolean): Beacon
	local holder = Widgets.frame(parent, "Beacon" .. index, COLOR.Panel, 1)
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Size = UDim2.fromOffset(LIFE.Beacon, LIFE.Beacon)
	holder.Visible = false

	local box = Widgets.frame(holder, "Box", COLOR.Panel, 1)
	--[[ Hung from its centre, on the holder's centre, because a UIScale scales
	     its frame about that frame's own AnchorPoint. Left at the default top
	     corner, the pop and the breath grew the square out of that corner: at
	     Lifeline.Pop its middle landed 8.4 px down and right of the ring point,
	     over its own bar and into a Right caption, and every breath wobbled it
	     diagonally while the bar and the caption held still. At rest the
	     rectangle is the one it always was. ]]
	box.AnchorPoint = Vector2.new(0.5, 0.5)
	box.Position = UDim2.fromScale(0.5, 0.5)
	box.Size = UDim2.fromScale(1, 1)
	Widgets.round(box, UITheme.Shape.Piece)
	-- Not Widgets.edge: how see-through this line is, is paint's to write.
	local boxStroke = Widgets.stroke(box, COLOR.Border, LIFE.Stroke)
	boxStroke.Transparency = 1
	-- The pop and the breath, about the square's centre (its anchor, above).
	local boxScale = Instance.new("UIScale")
	boxScale.Parent = box

	-- The glyph rides its own scale, so a revive can swell the cross alone.
	local glyph = Widgets.frame(box, "Glyph", COLOR.Panel, 1)
	glyph.AnchorPoint = Vector2.new(0.5, 0.5)
	glyph.Position = UDim2.fromScale(0.5, 0.5)
	glyph.Size = UDim2.fromScale(1, 1)
	local glyphScale = Instance.new("UIScale")
	glyphScale.Parent = glyph

	local crossH = glyphBar(glyph, "CrossH", COLOR.TextPrimary, LIFE.CrossLength, LIFE.CrossThickness)
	local crossV = glyphBar(glyph, "CrossV", COLOR.TextPrimary, LIFE.CrossThickness, LIFE.CrossLength)
	local bangTop = (LIFE.Beacon - (BANG_BAR + BANG_GAP + BANG_DOT)) / 2
	local bang = glyphBar(glyph, "Bang", COLOR.Danger, LIFE.CrossThickness, BANG_BAR)
	bang.AnchorPoint = Vector2.new(0.5, 0)
	bang.Position = UDim2.new(0.5, 0, 0, bangTop)
	local bangDot = glyphBar(glyph, "BangDot", COLOR.Danger, LIFE.CrossThickness, BANG_DOT)
	bangDot.AnchorPoint = Vector2.new(0.5, 0)
	bangDot.Position = UDim2.new(0.5, 0, 0, bangTop + BANG_BAR + BANG_GAP)
	local halo = glyphBar(glyph, "Halo", COLOR.AccentBright, HALO_SIZE, HALO_SIZE)
	local bulb = glyphBar(glyph, "Bulb", COLOR.AccentBright, BULB_SIZE, BULB_SIZE)
	local head = glyphBar(glyph, "Head", COLOR.TextPrimary, HEAD, HEAD)
	head.Position = UDim2.new(0.5, 0, 0.5, -HEAD_UP)
	local shoulders = glyphBar(glyph, "Shoulders", COLOR.TextPrimary, SHOULDERS, HEAD)
	shoulders.Position = UDim2.new(0.5, 0, 0.5, HEAD_UP)
	head.Visible = false
	shoulders.Visible = false
	bang.Visible = false
	bangDot.Visible = false
	halo.Visible = false
	bulb.Visible = false

	local bar = Widgets.frame(holder, "Bar", COLOR.Background, 1)
	bar.Position = UDim2.fromOffset(0, LIFE.Beacon + BAR_GAP)
	bar.Size = UDim2.fromOffset(LIFE.Beacon, LIFE.BarHeight)
	bar.Visible = false
	local fill = RoundBar.fill(bar, "Fill", COLOR.AccentBright)
	fill.BackgroundTransparency = 1

	local caption = Widgets.frame(holder, "Caption", COLOR.Panel, 1)
	caption.Size = UDim2.fromOffset(CAPTION_WIDTH, CAPTION_HEIGHT)
	local nameLabel = captionLabel(caption, "Name", TEXT.Small, COLOR.TextPrimary, NAME_HEIGHT)
	local statusLabel = captionLabel(caption, "Status", TEXT.Small, COLOR.TextSecondary, STATUS_HEIGHT)
	statusLabel.Position = UDim2.fromOffset(0, NAME_HEIGHT)
	statusLabel.RichText = true

	-- Only Wally's is ever shown: the line through his name when he breaks.
	local strikeWidth = if wally then textWidth(WALLY_NAME, FONT.Heading, TEXT.Small) else 0
	local strike = Widgets.frame(nameLabel, "Strike", COLOR.Danger, 1)
	strike.AnchorPoint = Vector2.new(0.5, 0.5)
	strike.Position = UDim2.fromScale(0.5, 0.5)
	strike.Size = UDim2.fromOffset(strikeWidth + 4, LIFE.Stroke)
	strike.Visible = false
	Widgets.round(strike)

	local self: Beacon = setmetatable({
		index = index,
		holder = holder,
		box = box,
		boxStroke = boxStroke,
		punch = UiMotion.Punch.new(boxScale),
		glyphScale = glyphScale,
		crossH = crossH,
		crossV = crossV,
		bang = bang,
		bangDot = bangDot,
		halo = halo,
		bulb = bulb,
		head = head,
		shoulders = shoulders,
		bar = bar,
		fill = fill,
		caption = caption,
		nameLabel = nameLabel,
		statusLabel = statusLabel,
		strike = strike,
		strikeWidth = strikeWidth,

		owner = nil,
		mode = "idle",
		t = 0,
		alpha = 0,
		from = 0,
		kick = false,
		angle = 0,
		drawAngle = 0,
		place = "",
		slide = 0,
		fromX = 0,
		fromY = 0,
		near = false,
		dim = 1,
		order = index,
		tone = COLOR.Border,
		toneAt = 0,
		crossLit = 1,

		glyphMode = "cross",
		crossHeight = LIFE.CrossLength,
		glyphScaleShown = 1,
		side = "",
		x = -1,
		y = -1,
		fillWidth = 0,
		statusKind = "",
		statusPin = "",
		statusMetres = -1,
		statusSeconds = 0,
		nameShown = "",
	}, LifelineBeacon) :: any
	LifelineBeacon.setSide(self, "Below")
	if wally then
		LifelineBeacon.setName(self, WALLY_NAME)
	end
	return self
end

-- ── what it says ────────────────────────────────────────────────────────────

function LifelineBeacon.setName(self: Beacon, text: string)
	if self.nameShown ~= text then
		self.nameShown = text
		self.nameLabel.Text = text
	end
end

--[[ The caption's second line, rewritten only when what it says has changed:
     the trouble, the special, the whole number of metres, or the seconds until
     somebody has them up. `kind` is the trouble ("Pinned", "Incapacitated",
     "LedgeHanging", "Dead", "Alone"), or "Wally" and "Friend" for a line that is
     only the distance.
     DEAD on its own is a death that has just happened, which is news and not a
     place to go to. ]]
function LifelineBeacon.writeStatus(self: Beacon, kind: string, pin: string, metres: number, seconds: number?)
	if metres ~= metres then
		metres = 0
	end
	metres = math.clamp(math.floor(metres + 0.5), 0, 9999)
	local left = seconds or 0
	if
		self.statusKind == kind
		and self.statusPin == pin
		and self.statusMetres == metres
		and self.statusSeconds == left
	then
		return
	end
	self.statusKind = kind
	self.statusPin = pin
	self.statusMetres = metres
	self.statusSeconds = left
	local text: string
	if left > 0 then
		text = string.format('<font color="%s">UP IN %d</font>%s%dm', HELP_HEX, left, SEPARATOR, metres)
	elseif kind == "Pinned" then
		text = string.format('<font color="%s">%s</font>%s%dm', DANGER_HEX, pinName(pin), SEPARATOR, metres)
	elseif kind == "Dead" then
		text = string.format('<font color="%s">DEAD</font>', DANGER_HEX)
		if metres > 0 then
			text ..= string.format("%s%dm", SEPARATOR, metres)
		end
	elseif kind == "Wally" or kind == "Friend" then
		text = string.format("%dm", metres)
	else
		local word = if kind == "LedgeHanging" then "HANGING" elseif kind == "Alone" then "ALONE" else "DOWN"
		text = string.format("%s%s%dm", word, SEPARATOR, metres)
	end
	self.statusLabel.Text = text
end

-- Forgets what the caption's second line says, so the next writeStatus writes.
function LifelineBeacon.resetStatus(self: Beacon)
	self.statusKind = ""
end

-- ── what it looks like ──────────────────────────────────────────────────────

-- "cross", "bang", "bulb" or "person": the one glyph that shows.
function LifelineBeacon.setGlyph(self: Beacon, mode: string)
	if self.glyphMode == mode then
		return
	end
	self.glyphMode = mode
	setShown(self.crossH, mode == "cross")
	setShown(self.crossV, mode == "cross")
	setShown(self.bang, mode == "bang")
	setShown(self.bangDot, mode == "bang")
	setShown(self.halo, mode == "bulb")
	setShown(self.bulb, mode == "bulb")
	setShown(self.head, mode == "person")
	setShown(self.shoulders, mode == "person")
end

function LifelineBeacon.setGlyphScale(self: Beacon, value: number)
	if self.glyphScaleShown ~= value then
		self.glyphScaleShown = value
		self.glyphScale.Scale = value
	end
end

-- The cross's upright, which a death takes away.
function LifelineBeacon.setCrossHeight(self: Beacon, height: number)
	if self.crossHeight ~= height then
		self.crossHeight = height
		self.crossV.Size = UDim2.fromOffset(LIFE.CrossThickness, height)
	end
end

-- The colour of what is left of the cross: TextPrimary, or Danger on a death.
function LifelineBeacon.setCrossTone(self: Beacon, color: Color3)
	tintFrame(self.crossH, color)
end

--[[ The bar under the square: a revive's progress for a teammate, Wally's
     health for Wally. A teammate's is only drawn while somebody is actually
     on them — an empty track under every beacon would be four more lines on
     the screen saying nothing. ]]
function LifelineBeacon.setFill(self: Beacon, fraction: number, always: boolean)
	local width = math.floor(math.clamp(fraction, 0, 1) * LIFE.Beacon + 0.5)
	setShown(self.bar, always or width > 0)
	if width ~= self.fillWidth then
		self.fillWidth = width
		self.fill.Size = RoundBar.size(width / LIFE.Beacon, LIFE.Beacon / LIFE.BarHeight)
	end
end

function LifelineBeacon.showStrike(self: Beacon, on: boolean)
	setShown(self.strike, on)
end

function LifelineBeacon.showCaption(self: Beacon, on: boolean)
	setShown(self.caption, on)
end

function LifelineBeacon.setShown(self: Beacon, on: boolean)
	setShown(self.holder, on)
end

--[[ Moves the caption to one of SIDES. The strike through WALLY follows the
     name's alignment, so it always crosses the word rather than the empty
     box beside it. ]]
function LifelineBeacon.setSide(self: Beacon, side: string)
	if self.side == side then
		return
	end
	self.side = side
	local spec = SIDES[side]
	self.caption.AnchorPoint = spec.anchor
	self.caption.Position = spec.position
	self.nameLabel.TextXAlignment = spec.align
	self.statusLabel.TextXAlignment = spec.align
	local half = self.strikeWidth / 2
	if spec.align == Enum.TextXAlignment.Left then
		self.strike.Position = UDim2.new(0, half, 0.5, 0)
	elseif spec.align == Enum.TextXAlignment.Right then
		self.strike.Position = UDim2.new(1, -half, 0.5, 0)
	else
		self.strike.Position = UDim2.fromScale(0.5, 0.5)
	end
end

-- Puts the square's centre at (x, y) in reference pixels.
function LifelineBeacon.moveTo(self: Beacon, x: number, y: number)
	if x ~= self.x or y ~= self.y then
		self.x = x
		self.y = y
		self.holder.Position = UDim2.fromOffset(x, y)
	end
end

--[[ The square's scale for this frame: resting at `rest` (the breath), and the
     pop landing on top of it if one is waiting. The pop is applied after the
     step, so the first frame anybody sees is the whole of Lifeline.Pop rather
     than one frame into its decay. ]]
function LifelineBeacon.stepPunch(self: Beacon, rest: number, dt: number)
	self.punch:setRest(rest)
	self.punch:step(dt)
	if self.kick then
		self.kick = false
		self.punch:kick(LIFE.Pop, LIFE.PopTime)
	end
end

-- Ends any pop and puts the square back at 1.
function LifelineBeacon.settle(self: Beacon)
	self.kick = false
	self.punch:setRest(1)
	self.punch:settle()
end

--[[ Every part at the beacon's current visibility, `alpha`, less whatever it has
     faded for the crosshair, in its current tone. `lit` is how lit Wally's
     bulb is; a teammate's glyph is always fully on, and a cross's upright can
     be dimmed separately (crossLit) for the Reduce Motion version of a
     death. ]]
function LifelineBeacon.paint(self: Beacon, lit: number)
	local alpha = self.alpha * self.dim
	local clear = 1 - alpha
	fadeFrame(self.box, 1 - (1 - BOX_REST) * alpha)
	fadeStroke(self.boxStroke, clear)
	tintStroke(self.boxStroke, self.tone)
	fadeFrame(self.bar, 1 - (1 - TRACK_REST) * alpha)
	fadeFrame(self.fill, clear)
	fadeText(self.nameLabel, clear)
	fadeText(self.statusLabel, clear)
	fadeFrame(self.strike, clear)
	local mode = self.glyphMode
	if mode == "cross" then
		fadeFrame(self.crossH, clear)
		fadeFrame(self.crossV, 1 - alpha * self.crossLit)
	elseif mode == "bang" then
		fadeFrame(self.bang, clear)
		fadeFrame(self.bangDot, clear)
	elseif mode == "bulb" then
		fadeFrame(self.bulb, 1 - alpha * lit)
		fadeFrame(self.halo, 1 - (1 - HALO_REST) * alpha * lit)
	elseif mode == "person" then
		fadeFrame(self.head, clear)
		fadeFrame(self.shoulders, clear)
	end
end

return LifelineBeacon
