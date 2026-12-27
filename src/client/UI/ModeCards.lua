--!strict
--[[
	ModeCards — the four mode one-sheets on the menu's mode page.

	── WHAT IS WHOSE ───────────────────────────────────────────────────────────
	MainMenuController makes each card's button, places and sizes it, and hears
	its press; it also chooses the words and the colour of the tag in the corner
	(THIS SERVER, SEARCHING, YOU'RE IN) and hands them over to `say`. Everything
	drawn in the button is built here, on a face inside it, and only this writes
	it. The face is what moves: the button never does, so the rectangle a click
	is tested against is live and still from the first frame.

	── A DRAWING, OR A PICTURE ─────────────────────────────────────────────────
	A mode with a photograph of its own (UITheme.ModeCard.Pictures) has it on its
	card. One without draws the one thing its rules come down to, out of plain
	frames and out of the config that owns it:

	    CLASSIC    a tube for every wave there is to survive
	    VERSUS     the survivors and the infected, either side of the tape
	    CAMPAIGN   the light towers, wired to the mast
	    EVERY MAN  one who is still standing, and three who are not

	Each motif is laid out in a MotifWidth x MotifHeight box with a UIScale on
	it and fitted to the room the card leaves; a card too small for one goes
	without. A photograph takes the drawing's place only once it has arrived, so
	a card is never empty and one that will not load is a drawing still. The line
	under the title is the menu's own pitch for the mode, and the one at the foot
	is MapDossier's, so no number on a card is typed here.

	A picture is hardly ever the shape of a card. On a tablet's, which lies down,
	nearly all of it is to be seen: there it fills the card, behind the words, and
	the config says what goes in the middle (pictureRect). An upright card, a
	computer's, would show less than a third of it, with its lower half under the
	words. There it stands over the words, as wide as the config says it must be
	seen, and runs out into the card's own ground behind the title (uprightRect).
	What is left over it is its own sky, drawn out to the top of the card.

	── CURRENT, AND FOCUSED ────────────────────────────────────────────────────
	The mode this server's lobby is on has the Accent edge and a bar down its
	left. The card under a mouse, a pad or a thumb has a BorderBright edge,
	brackets that snap out to just past its corners, a bright title, and its
	motif comes on: the tubes strike one after another, the infected turn up on
	their side of the tape, the towers light and then the mast; a photograph
	comes up to its full light the same way. A card that is both keeps the
	current one's edge, which is the higher rung.

	The bar and the brackets are fixtures: they dim with the bulb behind the
	menu, as PLAY's do.

	── THE CUT-IN ──────────────────────────────────────────────────────────────
	Entering the page, SELECT A MODE types on and the cards arrive one after
	another, each sliding SlideFrom into place as the dark lifts off it. On a
	phone the last card stands so close to tonight's poster that it would come
	out from under it, so there they start SlideFromCompact away instead. Going
	back is instant.

	Under Reduce Motion there is no slide, no type-on and no snap, and a motif
	is lit or not lit: the colours change and nothing travels.

	A plain module, not a controller: the menu makes one and steps it from its
	own loop. At rest a step is a few comparisons.
]]

local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CampaignConfig = require(Shared.Config.CampaignConfig)
local GameModeConfig = require(Shared.Config.GameModeConfig)
local UITheme = require(Shared.Config.UITheme)

local ImageCheck = require(script.Parent.ImageCheck)
local MapDossier = require(script.Parent.MapDossier)
local UiMotion = require(script.Parent.UiMotion)
local Widgets = require(script.Parent.Widgets)

local CARD = UITheme.ModeCard
local COLOR = UITheme.Color
local FACE = UITheme.Face
local FEEL = UITheme.Feel
local FONT = UITheme.Font
local LIGHTS = UITheme.MenuFeel
local STRIPE = UITheme.Stripe

local MODES = GameModeConfig.Modes

--[[ TextService only knows the regular weight of a face. Oswald Bold sets these
     titles between 9 and 11% wider, measured from the font. ]]
local BOLD = 1.11
--[[ How far under the middle of a line of Oswald its capitals stand, as a share
     of TextSize, measured from the font. ]]
local LETTER_FOOT = 0.305
-- One line, as wide as it likes: GetTextSize wraps at the bound it is given.
local UNBOUND = Vector2.new(9999, 200)
-- How much taller than the lines in it a label's box is: see putLine.
local SPARE = 6
-- Between one row of a card and the next.
local GAP = 6
--[[ How far a picture that is moved about goes past its card on every side: the
     engine puts what it draws on whole pixels, and an edge that ends exactly at
     the card's can come out one short of it. ]]
local BLEED = 1
--[[ How far each side of VERSUS stands from the tape, and how long the tape is,
     in the motif's design px. ]]
local SIDES = 38
local TAPE_LENGTH = 90
-- How far out the mast's two legs stand at the foot, in the same px.
local MAST_SPREAD = 12

--[[ One thing in a motif that can be switched on: `write` paints it lit or
     not, it goes `delay` after the card is focused, and `rest` is how it stands
     on a card nobody is looking at. ]]
type Light = {
	write: (lit: boolean) -> (),
	delay: number,
	rest: boolean,
	lit: boolean,
}

type Bracket = { frame: Frame, x: number, y: number, inX: number, inY: number }

-- What UITheme.ModeCard.Pictures says of a mode's photograph.
type Pictured = { image: string, shape: number, x: number, y: number, left: number, right: number }

--[[ `runsOut` is what the picture's foot fades by, `sky` the window over it with the top of the
     same picture in it: both for an upright card only. ]]
type Photo = {
	label: ImageLabel,
	runsOut: UIGradient,
	sky: Frame,
	skyLabel: ImageLabel,
	shade: Frame,
	gradient: UIGradient,
	from: Pictured,
}

export type Card = {
	face: Frame,
	stroke: UIStroke,
	bar: Frame,
	number: TextLabel,
	tag: TextLabel,
	-- What the menu said last, whole: the tag may be showing it cut short.
	words: string,
	-- And in what color.
	tagColor: Color3,
	motif: Frame,
	motifScale: UIScale,
	-- Its photograph with the dark over it, for a mode that has one.
	photo: Photo?,
	-- And it has arrived and is up, so the motif is not.
	pictured: boolean,
	lights: { Light },
	title: TextLabel,
	pitch: TextLabel,
	-- The pitch as the menu has it: the label's may have line breaks in it.
	line: string,
	meta: TextLabel,
	brackets: { Bracket },
	cover: Frame,

	current: boolean,
	focused: boolean,
	-- Seconds since focus landed while anything of it is still to play; -1 at rest.
	focusT: number,
	-- Seconds into its own cut-in, below 0 while it waits its turn; nil at rest.
	cutT: number?,
	-- How far off it starts, on this screen.
	slide: number,
	-- What was last written.
	barShown: number,
	bracketShown: number,
	insetShown: number,
}

local ModeCards = {}
ModeCards.__index = ModeCards

export type ModeCards = typeof(setmetatable(
	{} :: {
		cards: { Card },
		feel: any,
		heading: TextLabel,
		-- The mode page is the one up.
		up: boolean,
		-- Seconds SELECT A MODE has been typing; nil once it is all there.
		typing: number?,
		-- Seconds the hover tick is still held down for; 0 once it is let go.
		hush: number,
	},
	ModeCards
))

-- ── small helpers ───────────────────────────────────────────────────────────

local function faceLabel(parent: Instance, name: string, face: Font, size: number, color: Color3): TextLabel
	local label = Widgets.label(parent, name, FONT.Body, size, color)
	label.FontFace = face
	return label
end

--[[ The biggest size, from `most` down to `least`, at which the label's words fit
     `width`: on one line, or with `height` on as many as fit that. `spread` is
     how much wider its face is than the one TextService can measure. ]]
local function fit(
	label: TextLabel,
	font: Enum.Font,
	width: number,
	height: number?,
	most: number,
	least: number,
	spread: number
)
	local bound = if height then Vector2.new(width, 9999) else UNBOUND
	local size = most
	while size > least do
		local ok, bounds = pcall(TextService.GetTextSize, TextService, label.Text, size, font, bound)
		if not ok or (bounds.X * spread <= width and bounds.Y <= (height or 9999)) then
			break
		end
		size -= 1
	end
	label.TextSize = size
end

--[[ A pitch in its room: the biggest size it fits at, and then a sentence never
     begins at the end of another's line if the room has a line for it. Three
     short sentences are read quicker one under the other. ]]
local function fitPitch(label: TextLabel, words: string, width: number, height: number)
	label.Text = words
	fit(label, FONT.Body, width, height, CARD.PitchSize, CARD.PitchSizeMin, 1)
	local size = label.TextSize
	local function measure(text: string, bound: Vector2): Vector2
		local ok, bounds = pcall(TextService.GetTextSize, TextService, text, size, FONT.Body, bound)
		return if ok then bounds else UNBOUND
	end
	local rows, row = {}, ""
	for sentence in string.gmatch(words, "[^.]+%.") do
		local longer = row .. sentence
		-- Two to spare, as for the tag.
		if row ~= "" and measure(longer, UNBOUND).X > width - 2 then
			table.insert(rows, row)
			longer = (string.gsub(sentence, "^%s+", ""))
		end
		row = longer
	end
	table.insert(rows, row)
	local broken = table.concat(rows, "\n")
	if measure(broken, Vector2.new(width - 2, 9999)).Y <= height then
		label.Text = broken
	end
end

local function put(object: GuiObject, x: number, y: number, width: number, height: number)
	object.Position = UDim2.fromOffset(x, y)
	object.Size = UDim2.fromOffset(width, height)
end

--[[ A line of type, centred on its row, in a box that is always taller than the
     line. The titles are taller than their row, where only the letters have to
     fit, and a label that wraps or is cut short may lose words the moment its
     box is shorter than its lines. Set the TextSize first. ]]
local function putLine(label: TextLabel, x: number, y: number, width: number, row: number)
	local height = math.max(label.TextSize, row) + SPARE
	put(label, x, y + (row - height) / 2, width, height)
end

--[[ The menu's words for the corner, in the room the number leaves them. Its own
     all fit. A player's name may be twenty letters, which on a phone ran over the
     number, so there it is cut short: PLAY, on the page before, has all of it.
     The name is the first word, and on a card with two lines the only thing that
     has to fit in one. ]]
local function fitTag(card: Card)
	local tag = card.tag
	local room = tag.Size.X.Offset
	local name = string.match(card.words, "^%S*") :: string
	local rest = string.sub(card.words, #name + 1)
	local wraps = tag.TextYAlignment == Enum.TextYAlignment.Top
	local shown, cut = name, name
	while room > 0 and #cut > 1 do
		local line = if wraps then shown else shown .. rest
		local ok, bounds = pcall(TextService.GetTextSize, TextService, line, CARD.TagSize, FONT.Body, UNBOUND)
		-- Two to spare: the engine breaks a line by the size it is drawn at, not by this one.
		if not ok or bounds.X <= room - 2 then
			break
		end
		cut = string.sub(cut, 1, (utf8.offset(cut, -1) or #cut) - 1)
		shown = cut .. "…"
	end
	tag.Text = shown .. rest
end

-- A straight wire between two points, `x`, `y` to `toX`, `toY`, in design px.
local function wire(parent: Instance, x: number, y: number, toX: number, toY: number, thickness: number)
	local line = Widgets.frame(parent, "Wire", COLOR.Border, 0)
	line.AnchorPoint = Vector2.new(0.5, 0.5)
	line.Position = UDim2.fromOffset((x + toX) / 2, (y + toY) / 2)
	line.Size = UDim2.fromOffset(Vector2.new(toX - x, toY - y).Magnitude, thickness)
	line.Rotation = math.deg(math.atan2(toY - y, toX - x))
end

-- ── the motifs ──────────────────────────────────────────────────────────────

--[[ A tube a wave, in rows of TubesPerRow, the last row centred if it is short.
     Empty glass at rest, so the row reads as something waiting to be lit. ]]
local function drawTubes(box: Frame): { Light }
	local lights = {}
	local count = GameModeConfig.getWaveCount()
	local perRow = CARD.TubesPerRow
	local rows = math.ceil(count / perRow)
	local top = (CARD.MotifHeight - rows * CARD.TubeHeight - (rows - 1) * CARD.TubeGap) / 2
	for index = 1, count do
		local row = (index - 1) // perRow
		local inRow = math.min(count - row * perRow, perRow)
		local left = (CARD.MotifWidth - inRow * CARD.TubeWidth - (inRow - 1) * CARD.TubeGap) / 2
		local tube = Widgets.frame(box, "Tube", COLOR.Accent, 1)
		put(
			tube,
			left + (index - 1) % perRow * (CARD.TubeWidth + CARD.TubeGap),
			top + row * (CARD.TubeHeight + CARD.TubeGap),
			CARD.TubeWidth,
			CARD.TubeHeight
		)
		local glass = Widgets.stroke(tube, COLOR.Border, 1)
		table.insert(lights, {
			delay = (index - 1) * CARD.TubeCascade,
			rest = false,
			lit = false,
			write = function(lit: boolean)
				tube.BackgroundTransparency = if lit then 0 else 1
				glass.Color = if lit then COLOR.Accent else COLOR.Border
			end,
		})
	end
	return lights
end

--[[ Four a side and the tape between: the survivors in the white of a health
     bar, the infected in the menu's dim orange until the card is looked at. ]]
local function drawSides(box: Frame): { Light }
	local lights = {}
	local middle = CARD.MotifWidth / 2
	local tape = Widgets.hazardBand(box, "Tape", CARD.BandWidth)
	put(tape, middle - CARD.BandWidth / 2, (CARD.MotifHeight - TAPE_LENGTH) / 2, CARD.BandWidth, TAPE_LENGTH)
	--[[ The band is drawn lying down, its stripes laid along its length by a
	     gradient at Stripe.Rotation. Stood on end, the gradient turns with it. ]]
	local stripes = tape:FindFirstChildWhichIsA("UIGradient")
	if stripes then
		stripes.Rotation = 90 - STRIPE.Rotation
	end

	local count = GameModeConfig.Versus.MaxPlayers // 2
	local pitch = CARD.SquareSize + CARD.SquareGap
	local top = (CARD.MotifHeight - count * pitch + CARD.SquareGap) / 2
	for index = 1, count do
		local y = top + (index - 1) * pitch
		local survivor = Widgets.frame(box, "Survivor", COLOR.TextPrimary, 0)
		put(survivor, middle - SIDES - CARD.SquareSize / 2, y, CARD.SquareSize, CARD.SquareSize)
		local infected = Widgets.frame(box, "Infected", COLOR.AccentDim, 0)
		put(infected, middle + SIDES - CARD.SquareSize / 2, y, CARD.SquareSize, CARD.SquareSize)
		table.insert(lights, {
			delay = 0,
			rest = false,
			lit = false,
			write = function(lit: boolean)
				infected.BackgroundColor3 = if lit then COLOR.Accent else COLOR.AccentDim
			end,
		})
	end
	return lights
end

--[[ The towers with a lamp on each, one wire along their lamps, and the wire
     that goes on up to the mast. Its lamp is the one already burning: it is
     where the mode is going. ]]
local function drawTowers(box: Frame): { Light }
	local lights = {}
	local count = CampaignConfig.Towers.Count
	local lamp = CARD.LampSize
	local pitch = CARD.PostWidth + CARD.PostGap
	local ground = (CARD.MotifHeight + CARD.MastHeight + lamp / 2) / 2
	local run = (count - 1) * pitch
	-- The posts from the left, the mast as far again past the last of them.
	local left = (CARD.MotifWidth - run - 2 * pitch) / 2
	local mastX = left + run + 2 * pitch
	local lampY = ground - CARD.PostHeight
	local mastY = ground - CARD.MastHeight

	wire(box, left, lampY, left + run, lampY, CARD.WireThickness)
	wire(box, left + run, lampY, mastX, mastY, CARD.WireThickness)
	for index = 1, count do
		local x = left + (index - 1) * pitch
		local post = Widgets.frame(box, "Post", COLOR.Border, 0)
		put(post, x - CARD.PostWidth / 2, lampY, CARD.PostWidth, CARD.PostHeight)
		local light = Widgets.frame(box, "Lamp", COLOR.AccentDim, 0)
		put(light, x - lamp / 2, lampY - lamp / 2, lamp, lamp)
		table.insert(lights, {
			delay = (index - 1) * CARD.TubeCascade,
			rest = false,
			lit = false,
			write = function(lit: boolean)
				light.BackgroundColor3 = if lit then COLOR.Accent else COLOR.AccentDim
			end,
		})
	end

	wire(box, mastX, mastY, mastX - MAST_SPREAD, ground, CARD.WireThickness)
	wire(box, mastX, mastY, mastX + MAST_SPREAD, ground, CARD.WireThickness)
	local mast = Widgets.frame(box, "Mast", COLOR.Border, 0)
	put(mast, mastX - CARD.PostWidth / 2, mastY, CARD.PostWidth, CARD.MastHeight)
	local top = Widgets.frame(box, "MastLamp", COLOR.AccentBright, 0)
	put(top, mastX - lamp / 2, mastY - lamp / 2, lamp, lamp)
	table.insert(lights, {
		delay = count * CARD.TubeCascade + UiMotion.strikeLength(FEEL.StrikeFast),
		rest = true,
		lit = true,
		write = function(lit: boolean)
			top.BackgroundColor3 = if lit then COLOR.AccentBright else COLOR.AccentDim
		end,
	})
	return lights
end

--[[ Four of them, and only one in white. Looked at, the others go out one after the
     other, and the one who is left stands in the menu's orange. ]]
local function drawLast(box: Frame): { Light }
	local lights = {}
	local head, body = CARD.FigureHead, CARD.FigureBody
	local pitch = body + CARD.FigureGap
	local tall = head + 3 + CARD.FigureHeight
	local left = (CARD.MotifWidth - 4 * pitch + CARD.FigureGap) / 2
	local top = (CARD.MotifHeight - tall) / 2
	for index = 1, 4 do
		local last = index == 2
		local parts = {
			Widgets.frame(box, "Head", if last then COLOR.TextPrimary else COLOR.TextDim, 0),
			Widgets.frame(box, "Body", if last then COLOR.TextPrimary else COLOR.TextDim, 0),
		}
		local x = left + (index - 1) * pitch
		put(parts[1], x + (body - head) / 2, top, head, head)
		put(parts[2], x, top + head + 3, body, CARD.FigureHeight)
		Widgets.round(parts[1], head / 2)
		Widgets.round(parts[2], 6)
		table.insert(lights, {
			delay = if last then 0.18 else (if index == 1 then 0 else (index - 2) * 0.06),
			rest = false,
			lit = false,
			write = function(lit: boolean)
				for _, part in parts do
					part.BackgroundColor3 = if last
						then (if lit then COLOR.Accent else COLOR.TextPrimary)
						else (if lit then COLOR.Border else COLOR.TextDim)
				end
			end,
		})
	end
	return lights
end

local MOTIFS: { [string]: (box: Frame) -> { Light } } = {
	[MODES.Classic] = drawTubes,
	[MODES.Versus] = drawSides,
	[MODES.Campaign] = drawTowers,
	[MODES.EveryMan] = drawLast,
}

-- The corner's color, as the menu gave it. The dimmest would be lost over a photograph.
local function paintTag(card: Card)
	card.tag.TextColor3 = if card.pictured and card.tagColor == COLOR.TextDim
		then COLOR.TextPrimary
		else card.tagColor
end

-- ── drawing ─────────────────────────────────────────────────────────────────

local function paintEdge(card: Card)
	card.stroke.Color = if card.current
		then COLOR.Accent
		elseif card.focused then COLOR.BorderBright
		else COLOR.Border
	card.title.TextColor3 = if card.focused then COLOR.AccentBright else COLOR.TextPrimary
end

local function setLight(light: Light, lit: boolean)
	if light.lit ~= lit then
		light.lit = lit
		light.write(lit)
	end
end

-- The eight focus brackets, `inset` of the card in from its corners.
local function placeBrackets(card: Card, inset: number)
	local shown = math.floor(inset * 1000 + 0.5) / 1000
	if card.insetShown == shown then
		return
	end
	card.insetShown = shown
	for _, bracket in card.brackets do
		bracket.frame.Position =
			UDim2.fromScale(bracket.x + bracket.inX * shown, bracket.y + bracket.inY * shown)
	end
end

--[[ The focus as far as it has got, `t` seconds in. True once all of it has
     played. A strike that has not begun leaves its light as it is at rest. ]]
local function drawFocus(card: Card, t: number): boolean
	local reduced = UiMotion.isReduced()
	local a = if reduced then 1 else UiMotion.alpha(t, CARD.FocusTime)
	placeBrackets(card, LIGHTS.BracketInset * (1 - UiMotion.ease.outCubic(a)))
	local done = a >= 1
	for _, light in card.lights do
		if reduced then
			setLight(light, true)
		elseif t < light.delay then
			done = false
		else
			local lit, struck = UiMotion.strikeAt(t - light.delay, FEEL.StrikeFast)
			setLight(light, lit >= 0.5)
			done = done and struck
		end
	end
	return done
end

-- The card where its cut-in has got to: `t` below 0 is dark and waiting.
local function drawCut(card: Card, t: number): boolean
	local a = UiMotion.alpha(t, CARD.SlideTime)
	local out = UiMotion.ease.outCubic(a)
	card.face.Position = UDim2.fromOffset(math.floor(card.slide * (1 - out) * 10 + 0.5) / 10, 0)
	card.cover.BackgroundTransparency = out
	card.cover.Visible = a < 1
	return a >= 1
end

-- A share out of the config, or the middle for anything that is not one.
local function share(value: any): number
	return if typeof(value) == "number" and value == value then math.clamp(value, 0, 1) else 0.5
end

--[[ Where a picture's label stands on a card `width` by `height`, and how big it
     is: as small as it can be and still cover the card, with the point the config
     names in the middle of the card, or as near to it as leaves no edge empty.

     The label is always set to Crop, which is this with the middle for its point:
     so a picture with nothing else to say has the card's own rectangle, and one
     whose shape in the config is wrong is cut a little differently and never
     squeezed. ]]
function ModeCards.pictureRect(
	width: number,
	height: number,
	from: Pictured
): (number, number, number, number)
	local shape = from.shape
	local pointX, pointY = share(from.x), share(from.y)
	local shaped = typeof(shape) == "number" and shape > 0 and shape < math.huge
	if not shaped or width <= 0 or height <= 0 or (pointX == 0.5 and pointY == 0.5) then
		return 0, 0, width, height
	end
	local overWidth, overHeight = width + 2 * BLEED, height + 2 * BLEED
	local tall = math.max(overHeight, overWidth / shape)
	local wide = math.max(overWidth, tall * shape)
	local x = math.clamp(overWidth / 2 - pointX * wide, overWidth - wide, 0)
	local y = math.clamp(overHeight / 2 - pointY * tall, overHeight - tall, 0)
	return x - BLEED, y - BLEED, wide, tall
end

--[[ The same on an upright card `width` wide, where the picture stands with its foot `foot`
     down: from the config's `left` to its `right` across the card, whatever height that makes. ]]
function ModeCards.uprightRect(width: number, foot: number, from: Pictured): (number, number, number, number)
	local left, right = share(from.left), share(from.right)
	local shape = from.shape
	if typeof(shape) ~= "number" or not (shape > 0 and shape < math.huge) then
		shape = 16 / 9
	end
	if right - left < 0.1 then
		left, right = 0.28, 0.72
	end
	-- A px past the card on both sides, as in pictureRect.
	local wide = (width + 2 * BLEED) / (right - left)
	local tall = wide / shape
	return -BLEED - left * wide, foot - tall, wide, tall
end

local function keypoints(stops: { { number } }): NumberSequence
	local keys = {}
	for _, stop in stops do
		table.insert(keys, NumberSequenceKeypoint.new(stop[1], stop[2]))
	end
	return NumberSequence.new(keys)
end

--[[ The dark over a photograph, on a card whose title begins `top` of its height
     down. What lies over the number and the tag stays where it is; what rises
     under the words goes up with them. ]]
local function shadeFrom(top: number, lying: boolean): NumberSequence
	if lying then
		return keypoints(CARD.PictureShadeLying)
	end
	local stops = {}
	local up = math.min(top - CARD.PictureWordsAt, 0)
	local last = 0
	for index, stop in CARD.PictureShade do
		if index > 2 and index < #CARD.PictureShade then
			-- Never two at one place, nor out of their order: the engine would not have it.
			last = math.max(stop[1] + up, last + 0.01)
		else
			last = stop[1]
		end
		table.insert(stops, NumberSequenceKeypoint.new(last, stop[2]))
	end
	return NumberSequence.new(stops)
end

--[[ The mode's photograph and the dark over it, hidden, right over the card's
     fill so that everything read is drawn over both. In a window the size of the
     card, because the picture may be a good deal wider. Nil for a mode without. ]]
local function buildPicture(face: Frame, definition: any): Photo?
	local from: Pictured? = (CARD.Pictures :: any)[definition.id]
	if not from or typeof(from.image) ~= "string" or from.image == "" then
		return nil
	end
	ImageCheck.verify(from.image, ("the %s mode card"):format(tostring(definition.title)))

	local window = Widgets.frame(face, "Window", COLOR.Background, 1)
	window.Size = UDim2.fromScale(1, 1)
	window.ClipsDescendants = true
	local function hung(name: string, parent: Frame, fit: Enum.ScaleType): ImageLabel
		local label = Instance.new("ImageLabel")
		label.Name = name
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(1, 1)
		label.ScaleType = fit
		label.ImageColor3 = CARD.PictureRest
		label.Image = from.image
		label.Visible = false
		label.Parent = parent
		return label
	end
	local label = hung("Picture", window, Enum.ScaleType.Crop)
	local runsOut = Instance.new("UIGradient")
	runsOut.Rotation = 90
	runsOut.Transparency = keypoints(CARD.PictureRunsOut)
	runsOut.Enabled = false
	runsOut.Parent = label
	local sky = Widgets.frame(face, "Sky", COLOR.Background, 1)
	sky.ClipsDescendants = true
	sky.Visible = false
	local skyLabel = hung("SkyPicture", sky, Enum.ScaleType.Stretch)

	local shade = Widgets.frame(face, "Shade", COLOR.Background, 0)
	shade.Size = UDim2.fromScale(1, 1)
	shade.Visible = false
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 90
	gradient.Parent = shade
	return {
		label = label,
		runsOut = runsOut,
		sky = sky,
		skyLabel = skyLabel,
		shade = shade,
		gradient = gradient,
		from = from,
	}
end

--[[ Words over a photograph: a step brighter than on the plain card, and a dark
     edge round every letter, because nobody knows what will be behind them. ]]
local function overPicture(card: Card)
	card.number.TextColor3 = COLOR.TextPrimary
	card.meta.TextColor3 = COLOR.TextSecondary
	card.pitch.TextColor3 = COLOR.TextPrimary
	for _, label in { card.number, card.tag, card.title, card.pitch, card.meta } do
		Widgets.outlined(label, CARD.PictureEdgeClear)
	end
	paintTag(card)
end

--[[ Puts the photograph up in place of the drawing once the client has it. On a
     thread of its own, because asking waits; a card whose picture never comes
     keeps the drawing it was built with. ]]
local function hangPicture(card: Card, photo: Photo)
	local picture = photo.label
	task.spawn(function()
		local arrived = false
		pcall(function()
			ContentProvider:PreloadAsync({ picture }, function(_id: string, status: Enum.AssetFetchStatus)
				arrived = status == Enum.AssetFetchStatus.Success
			end)
		end)
		if not arrived or not picture.Parent then
			return
		end
		card.pictured = true
		card.motif.Visible = false
		card.lights = {
			{
				delay = 0,
				rest = false,
				lit = false,
				write = function(lit: boolean)
					local light = if lit then Color3.new(1, 1, 1) else CARD.PictureRest
					picture.ImageColor3 = light
					photo.skyLabel.ImageColor3 = light
				end,
			},
		}
		if card.focused then
			card.focusT = 0
		end
		picture.Visible = true
		photo.skyLabel.Visible = true
		photo.shade.Visible = true
		overPicture(card)
	end)
end

-- ── the API ─────────────────────────────────────────────────────────────────

--[[ `feel` is the menu's MenuFeel, which this only ever tells to be quiet (see
     page); `heading` is SELECT A MODE, which page types on. ]]
function ModeCards.new(feel: any, heading: TextLabel): ModeCards
	return setmetatable({
		cards = {},
		feel = feel,
		heading = heading,
		up = false,
		typing = nil,
		hush = 0,
	}, ModeCards) :: any
end

--[[ Builds the card in `button`, once. `tag` is the menu's label for the corner,
     moved in here; `definition` is the menu's own entry for the mode. ]]
function ModeCards.build(
	self: ModeCards,
	button: TextButton,
	tag: TextLabel,
	definition: any,
	index: number
): Card
	local face = Widgets.frame(button, "Face", COLOR.Background, 1)
	face.Size = UDim2.fromScale(1, 1)

	local fill = Widgets.frame(face, "Fill", COLOR.Panel, CARD.Fill)
	fill.Size = UDim2.fromScale(1, 1)
	Widgets.grime(fill)
	local stroke = Widgets.stroke(fill, COLOR.Border, 2)
	local photo = buildPicture(face, definition)

	local bar = Widgets.frame(face, "Current", COLOR.Accent, 0)
	bar.Size = UDim2.new(0, CARD.CurrentBar, 1, 0)
	bar.Visible = false

	local number = faceLabel(face, "Number", FACE.Typed, CARD.NumberSize, COLOR.TextDim)
	number.Text = "0" .. index
	tag.FontFace = FACE.Credit
	tag.TextSize = CARD.TagSize
	tag.TextXAlignment = Enum.TextXAlignment.Right
	tag.TextWrapped = true
	tag.Parent = face

	local motif = Widgets.frame(face, "Motif", COLOR.Background, 1)
	motif.AnchorPoint = Vector2.new(0.5, 0.5)
	motif.Size = UDim2.fromOffset(CARD.MotifWidth, CARD.MotifHeight)
	local motifScale = Instance.new("UIScale")
	motifScale.Parent = motif
	local drawMotif = MOTIFS[definition.id]
	local lights = if drawMotif then drawMotif(motif) else {}

	local title = faceLabel(face, "Title", FACE.Headline, CARD.TitleSize, COLOR.TextPrimary)
	title.TextTruncate = Enum.TextTruncate.AtEnd
	title.Text = definition.title
	local pitch = Widgets.label(face, "Pitch", FONT.Body, CARD.PitchSize, COLOR.TextSecondary)
	pitch.TextWrapped = true
	pitch.TextYAlignment = Enum.TextYAlignment.Top
	pitch.Text = definition.line
	local facts = MapDossier.mode(definition.id)
	local meta = faceLabel(face, "Meta", FACE.Credit, CARD.MetaSize, COLOR.TextDim)
	meta.TextTruncate = Enum.TextTruncate.AtEnd
	meta.Text = if facts then facts.meta else ""

	--[[ Dark over the whole card, its edge included, lifted off it by the cut-in.
	     It goes four past the card all round: the edge is a stroke outside it, and
	     a stroke is not drawn thinner with everything else on a phone. Over
	     everything but the brackets, which only a focused card has. ]]
	local cover = Widgets.frame(face, "Cover", COLOR.Background, 1)
	cover.Position = UDim2.fromOffset(-4, -4)
	cover.Size = UDim2.new(1, 8, 1, 8)
	cover.ZIndex = 5
	cover.Visible = false

	local frame = Widgets.frame(face, "Focus", COLOR.Background, 1)
	frame.Position = UDim2.fromOffset(-CARD.BracketOut, -CARD.BracketOut)
	frame.Size = UDim2.new(1, 2 * CARD.BracketOut, 1, 2 * CARD.BracketOut)
	Widgets.brackets(frame, COLOR.Accent)
	local brackets: { Bracket } = {}
	for _, child in frame:GetChildren() do
		if child:IsA("Frame") then
			local anchor = child.AnchorPoint
			child.Visible = false
			table.insert(brackets, {
				frame = child,
				x = anchor.X,
				y = anchor.Y,
				inX = if anchor.X < 0.5 then 1 else -1,
				inY = if anchor.Y < 0.5 then 1 else -1,
			})
		end
	end

	local card: Card = {
		face = face,
		stroke = stroke,
		bar = bar,
		number = number,
		tag = tag,
		words = "",
		tagColor = COLOR.TextDim,
		motif = motif,
		motifScale = motifScale,
		photo = photo,
		pictured = false,
		lights = lights,
		title = title,
		pitch = pitch,
		line = definition.line,
		meta = meta,
		brackets = brackets,
		cover = cover,
		current = false,
		focused = false,
		focusT = -1,
		cutT = nil,
		slide = CARD.SlideFrom,
		barShown = 0,
		bracketShown = 0,
		insetShown = 0,
	}
	table.insert(self.cards, card)
	if photo then
		hangPicture(card, photo)
	end
	return card
end

--[[ The card's rows for a button this size, in reference px: the number and the
     tag along the top, the title over the pitch and the facts at the foot, and
     the motif in whatever room is left between. The pitch only on a card tall
     enough for it, and on a phone neither it nor the facts.

     A card much wider than it is tall (four modes on a tablet or a phone stand two over
     two) has its motif at the right, over the words that go right across it, and none where
     the title needs the whole width. Its pitch has two lines and not three. A title with a
     line break in it has two rows, the lower one on the line where the other cards' titles
     stand. ]]
function ModeCards.layout(_self: ModeCards, card: Card, width: number, height: number, compact: boolean)
	card.slide = if compact then CARD.SlideFromCompact else CARD.SlideFrom
	-- Two over two in a low window: the rows of a phone's card, and no number where even they are too many.
	compact = compact or height < CARD.FactsAt
	card.number.Visible = height >= CARD.NumberAt
	local pad = if compact then CARD.PadCompact else CARD.Pad
	local inner = width - 2 * pad
	putLine(card.number, pad, pad, inner, CARD.NumberRow)

	-- Past the number, and over two lines where one cannot hold the longest of them.
	local tagLeft = pad + 2 * CARD.NumberSize
	local wraps = width < CARD.TagWrapAt
	if wraps then
		local first = pad + (CARD.NumberRow - CARD.TagSize) / 2
		put(card.tag, tagLeft, first, width - pad - tagLeft, 2 * CARD.TagSize + SPARE)
	else
		putLine(card.tag, tagLeft, pad, width - pad - tagLeft, CARD.NumberRow)
	end
	card.tag.TextYAlignment = if wraps then Enum.TextYAlignment.Top else Enum.TextYAlignment.Center
	fitTag(card)

	local foot = height - pad
	local lying = width > height * CARD.LyingAt
	local pitched = not compact and height >= (if lying then CARD.PitchAtLying else CARD.PitchAt)
	local pitchRow = if lying then CARD.PitchRowLying else CARD.PitchRow
	local pitchGap = if lying then CARD.PitchGapLying else GAP
	card.meta.Visible = not compact
	card.pitch.Visible = pitched
	if not compact then
		foot -= CARD.MetaRow
		fit(card.meta, FONT.Body, inner, nil, CARD.MetaSize, CARD.MetaSizeMin, 1)
		putLine(card.meta, pad, foot, inner, CARD.MetaRow)
		foot -= if pitched then pitchGap else GAP
	end
	if pitched then
		foot -= pitchGap + pitchRow
		fitPitch(card.pitch, card.line, inner, pitchRow)
		put(card.pitch, pad, foot, inner, pitchRow + SPARE)
		foot -= pitchGap
	end
	local titleRow = if compact then CARD.TitleRowCompact else CARD.TitleRow
	local most = if compact then CARD.TitleSizeCompact else CARD.TitleSize
	local roomTop = pad + (if card.number.Visible then CARD.NumberRow + GAP else 0)
	local lines = select(2, string.gsub(card.title.Text, "\n", "")) + 1
	-- Where the words that go right across a card that lies down begin: under the title.
	local across = if pitched then foot else height - pad
	if lying then
		titleRow = math.min(titleRow, (foot - roomTop) / lines)
		most = math.min(most, CARD.TitleSizeLying)
	end
	if lines > 1 then
		fit(card.title, FONT.Display, inner, nil, math.min(most, titleRow), CARD.TitleMin, BOLD)
		-- As tall as its lines are, and its last line where a title of one line has it.
		local size = card.title.TextSize
		local block = lines * size
		local stands = if pitched then CARD.TitleRow else titleRow
		put(
			card.title,
			pad,
			foot - stands / 2 + (most - size) * LETTER_FOOT + size / 2 - block - SPARE / 2,
			inner,
			block + SPARE
		)
		foot -= math.max(block, titleRow)
	else
		foot -= titleRow
		fit(card.title, FONT.Display, inner, nil, most, CARD.TitleMin, BOLD)
		-- One that had to step down stands on the same line as the cards beside it.
		putLine(card.title, pad, foot + (most - card.title.TextSize) * LETTER_FOOT, inner, titleRow)
	end

	local room = foot - GAP - roomTop
	local scale = math.min(inner / CARD.MotifWidth, room / CARD.MotifHeight, CARD.MotifScaleMax)
	local x, y = width / 2, roomTop + room / 2
	if lying then
		local ok, bounds = pcall(
			TextService.GetTextSize,
			TextService,
			card.title.Text,
			card.title.TextSize,
			FONT.Display,
			UNBOUND
		)
		local free = inner - GAP * 2 - (if ok then bounds.X * BOLD else inner)
		local under = across - roomTop
		scale = math.min(free / CARD.MotifWidth, under / CARD.MotifHeight, CARD.MotifScaleMax)
		x, y = width - pad - CARD.MotifWidth * scale / 2, roomTop + under / 2
	end
	card.motif.Visible = not card.pictured and scale >= CARD.MotifScaleMin
	if card.motif.Visible then
		card.motifScale.Scale = scale
		card.motif.Position = UDim2.fromOffset(x, y)
	end

	local photo = card.photo
	if photo then
		local upright = not lying
		photo.runsOut.Enabled = upright
		photo.sky.Visible = false
		if upright then
			local left, top, wide, tall = ModeCards.uprightRect(width, foot + CARD.PictureUnder, photo.from)
			put(photo.label, left, top, wide, tall)
			photo.gradient.Transparency = keypoints(CARD.PictureShadeUpright)
			if top > 0 then
				-- Over the picture's own top, so that the two meet on one line of it.
				local down = top + CARD.PictureSky * tall
				photo.sky.Visible = true
				put(photo.sky, 0, 0, width, down)
				put(photo.skyLabel, left, 0, wide, down / CARD.PictureSky)
			end
		else
			put(photo.label, ModeCards.pictureRect(width, height, photo.from))
			photo.gradient.Transparency = shadeFrom(foot / math.max(height, 1), pitched)
		end
	end
end

-- What the corner says, in the menu's words.
function ModeCards.say(_self: ModeCards, card: Card, words: string, color: Color3)
	card.tagColor = color
	paintTag(card)
	if card.words ~= words then
		card.words = words
		fitTag(card)
	end
end

-- Whether this is the mode the server's lobby is on.
function ModeCards.setCurrent(_self: ModeCards, card: Card, current: boolean)
	if card.current ~= current then
		card.current = current
		card.bar.Visible = current
		paintEdge(card)
	end
end

--[[ A mouse, a pad or a thumb on the card, or gone from it. MenuFeel decides
     which, and plays the hover tick. ]]
function ModeCards.focus(_self: ModeCards, card: Card, on: boolean)
	if card.focused == on then
		return
	end
	card.focused = on
	paintEdge(card)
	for _, bracket in card.brackets do
		bracket.frame.Visible = on
	end
	if on then
		card.focusT = if drawFocus(card, 0) then -1 else 0
	else
		card.focusT = -1
		for _, light in card.lights do
			setLight(light, light.rest)
		end
	end
end

--[[ The mode page coming up, or going. Up: the heading starts typing and each
     card its cut-in, a beat after the one before. The cards' buttons are live
     throughout.

     The page turns with a sound of its own, both ways, and a pad's selection
     lands on the first card or on PLAY in the same frame (as a mouse may already
     be over one), so the hover tick is held down for the length of a slide: one
     press, one cue. Going, only when the player turned `back`. The menu also
     comes back to its first page as it opens, and there the intro is what
     holds the tick, and lets go of it. ]]
function ModeCards.page(self: ModeCards, modes: boolean, back: boolean?)
	local turned = modes or back == true
	self.up = modes
	self.hush = if turned then CARD.SlideTime else 0
	self.feel:setQuiet(turned)
	local moving = modes and not UiMotion.isReduced()
	self.typing = if moving then 0 else nil
	self.heading.MaxVisibleGraphemes = if moving then 0 else -1
	for index, card in self.cards do
		if moving then
			card.cutT = -UiMotion.stagger(index, CARD.Stagger)
			drawCut(card, card.cutT :: number)
		else
			card.cutT = nil
			drawCut(card, CARD.SlideTime)
		end
	end
end

--[[ One frame, from the menu's RenderStepped while it is open. `level` is the
     bulb's, already sampled for the frame. On the root page, where there is no
     card to see, only the hover tick a turn back is holding down. ]]
function ModeCards.step(self: ModeCards, dt: number, level: number)
	if self.hush > 0 then
		self.hush -= dt
		if self.hush <= 0 then
			self.feel:setQuiet(false)
		end
	end
	if not self.up then
		return
	end
	local typing = self.typing
	if typing then
		typing += dt
		self.typing = if UiMotion.typeOn(self.heading, typing, CARD.HeadingRate) then nil else typing
	end

	local lit = LIGHTS.ChromeFloor + (1 - LIGHTS.ChromeFloor) * math.clamp(level, 0, 1)
	local fade = math.floor((1 - lit) * 100 + 0.5) / 100
	for _, card in self.cards do
		local cutT = card.cutT
		if cutT then
			cutT += dt
			card.cutT = if drawCut(card, cutT) then nil else cutT
		end
		if card.focusT >= 0 then
			card.focusT += dt
			if drawFocus(card, card.focusT) then
				card.focusT = -1
			end
		end
		-- Only the fixtures that are showing.
		if card.current and card.barShown ~= fade then
			card.barShown = fade
			card.bar.BackgroundTransparency = fade
		end
		if card.focused and card.bracketShown ~= fade then
			card.bracketShown = fade
			for _, bracket in card.brackets do
				bracket.frame.BackgroundTransparency = fade
			end
		end
	end
end

return ModeCards
