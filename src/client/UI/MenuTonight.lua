--!strict
--[[
	MenuTonight — NOW SHOWING: the one-sheet beside PLAY. Tonight's map as a film
	poster, with who is in it and the countdown at its foot.

	── WHAT IT TAKES OVER ──────────────────────────────────────────────────────
	MainMenuController's buildLobby makes the lobby panel and its labels, as it
	always has, and hands them over (attach). The words stay the menu's: it
	writes the countdown, the caption, the mode, the head count and the server's
	message, and their colours, and this never touches either. From attach on,
	where each of them stands, how big it is and whether it shows is this
	module's, along with everything it builds round them: the paper, the
	photograph, the map's name and lines, STARRING and the pips.

	Three of the panel's own pieces are hidden for good, because the poster says
	them better: the LOBBY heading and its rule, and the MAP line.

	── WHICH MAP ───────────────────────────────────────────────────────────────
	The word at the top says what the picture is:

	    NOW SHOWING   a round is running, on the map that is loaded
	    NEXT          a vote has decided on a map that is not loaded yet
	    TONIGHT       otherwise: the map that is loaded

	The loaded map is the Workspace's CurrentMap attribute and the decided one is
	MapVoteController:getDecided(). Neither tells the menu when it changes, so
	both are asked every DecidedPoll. With no map at all the picture and the name
	fold away and the rows under them move up.

	Every word about a map comes from UI/MapDossier, and so does its picture:
	the map's own card art from MapConfig, the same one the vote shows. No id is
	typed here. ImageCheck is told about it under the name the vote uses, so a
	picture that will not load is reported once. Until it has loaded, and if it
	never does, the dark block and corner marks behind it are what shows.

	The words are asked for in the lobby's mode, because a loot room can stay shut
	in one (see MapDossier).

	── THE ROWS ────────────────────────────────────────────────────────────────
	From the top: the header, the still, the name, and the pips under them. From
	the foot: the caption, the number over it, and on a full-height sheet three
	lines kept clear over that for the server's message, so that nothing jumps
	when one arrives. What is left between the two goes to the optional rows
	while they fit, in this order of claim: STARRING, the loot room, the finale,
	the blurb. scripts/campaign_lobby.py holds the statements in layout to its
	model and checks the fixed rows fit every screen; the optional ones can never
	overlap anything, because they are only ever given room that is there.

	Under ShortBelow the number drops a size and the message, instead of rows of
	its own, takes the caption's line and whatever room there is beside the
	digits.

	── THE PIPS ────────────────────────────────────────────────────────────────
	One square a place in the lobby, lit for each survivor in it. In Versus a
	tick stands under the last one it takes to start.

	The pips, the count beside them and the names in STARRING are one list, the
	server's (MatchmakingService's `starring`): who is in the round, or in the next
	one while none runs. A client cannot tell for itself: who is let into a round
	that runs already is on no attribute. Whoever reads this and is not in it does
	not find their own name here, and with nobody in it says NOBODY YET.

	── WHAT MOVES ──────────────────────────────────────────────────────────────
	The photograph pushes in and back out over PushPeriod, too slowly to catch at
	it. The corner brackets breathe with the bulb, as the rest of the menu's
	chrome does. The number has a halation, the orange glow a lit tube throws on
	film, for as long as the menu has it in AccentBright: the last ten seconds.
	LAST TEN keeps its own punch and tape on that number (UI/LastTen); this only
	says where the tape hangs. On a cold open the photograph comes up last: it is
	drawn at whatever UI/MenuIntro has written into handle().intro.art.

	Under Reduce Motion the push stops. The rest is light and colour.

	── ONE COUNTDOWN, UNDER A PANEL ────────────────────────────────────────────
	Over a full panel the lobby clock's chip has the time (UI/LobbyClock), and a
	panel's scrim does not hide what is behind it. So while the chip is up the
	number, its caption and its tape are not: they stand in a frame of their own,
	which is switched off as one. The clock itself never stops.

	── CLAWED, AND TAPED BACK UP ───────────────────────────────────────────────
	Three faint gouges rake across the sheet's empty bottom-left corner, and a
	strip of the case files' masking tape holds it up. Damage rather than an
	effect: nothing about it moves. The claws are drawn right after the paper and
	at its ZIndex, under every word, and are scaled to stay under the countdown's
	row and left of its tape on every screen; where they cannot, they go.

	No loop of its own: the menu steps it from its one RenderStepped while it is
	open. At rest a step is a handful of comparisons.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local GameModeConfig = require(Shared.Config.GameModeConfig)
local Registry = require(Shared.Util.Registry)
local UITheme = require(Shared.Config.UITheme)

local ImageCheck = require(script.Parent.ImageCheck)
local LobbyClock = require(script.Parent.LobbyClock)
local MENU = require(script.Parent.MainMenuLayout)
local MapDossier = require(script.Parent.MapDossier)
local PicturePatches = require(script.Parent.PicturePatches)
local ScaleLayer = require(script.Parent.ScaleLayer)
local UiMotion = require(script.Parent.UiMotion)
local Widgets = require(script.Parent.Widgets)

local BOARD = UITheme.VoteBoard
local CINEMA = UITheme.Cinema
local COLOR = UITheme.Color
local FACE = UITheme.Face
local FEEL = UITheme.MenuFeel
local FONT = UITheme.Font
local OUTBREAK = UITheme.Outbreak
local SHEET = UITheme.Tonight
local TEN = UITheme.LastTen

--[[ Letter-spaced, which Roblox has no property for: a space after every
     letter. For the few short words that want it, built once. ]]
local function tracked(text: string): string
	return (string.gsub(string.gsub(text, "(.)", "%1 "), "%s+$", ""))
end

local NOW_SHOWING = tracked("NOW SHOWING")
local NEXT = tracked("NEXT")
local TONIGHT = tracked("TONIGHT")
local STARRING = tracked("STARRING")
local NOBODY = "NOBODY YET"
-- Between two names, or two facts: a middle dot (U+00B7), spaced.
local DOT = " · "

-- RichText for the dim half of a line, up to its first dot.
local DIM_TAG = string.format(
	'<font color="rgb(%d,%d,%d)">',
	math.round(COLOR.TextDim.R * 255),
	math.round(COLOR.TextDim.G * 255),
	math.round(COLOR.TextDim.B * 255)
)

--[[ How many places the lobby can have, for the pips: whichever mode takes the
     most, and never fewer than eight. ]]
local PIPS = math.max(
	8,
	GameModeConfig.Classic.MaxPlayers,
	GameModeConfig.Versus.MaxPlayers,
	GameModeConfig.Campaign.MaxPlayers
)

--[[ TextService only knows the regular weight of a face. Oswald Bold sets the
     map names between 9 and 11% wider, measured from the font. ]]
local BOLD = 1.11
--[[ How far over and under the middle of a line of Oswald its digits reach, as a
     share of TextSize: they stand from 0.26 to 0.805 of the way down the line,
     measured from the font. ]]
local DIGIT_HEAD = 0.24
local DIGIT_FOOT = 0.305
-- Between the digits and LAST TEN's tape.
local TAPE_GAP = 4
-- The corner marks on the dark block behind the photograph.
local MARK_INSET = 10
local MARK_LENGTH = 14
local MARK_THICKNESS = 2
-- One line, as wide as it likes: GetTextSize wraps at the bound it is given.
local UNBOUND = Vector2.new(9999, 200)
-- How much taller than the lines in it a label's box is: see putLine.
local SPARE = 6

export type Handle = { intro: { art: number } }

export type Labels = {
	number: TextLabel,
	caption: TextLabel,
	mode: TextLabel,
	players: TextLabel,
	map: TextLabel,
	message: TextLabel,
	heading: TextLabel,
	rule: Frame,
	tape: Frame,
}

type Pip = { frame: Frame, stroke: UIStroke, state: string }

-- One of a claw's two strokes, with its thickness before scaling.
type Gouge = { frame: Frame, length: number, thickness: number, floor: number }

-- Everything attach builds: nil before it, and again after destroy.
type Built = {
	panel: Frame,
	labels: Labels,
	fill: Frame,
	claws: Frame,
	clawScale: UIScale,
	gouges: { Gouge },
	tape: Frame,
	marks: Frame,
	brackets: { Frame },
	-- The number, its caption and its tape, shown and hidden as one.
	clock: Frame,
	header: TextLabel,
	still: Frame,
	photo: ImageLabel,
	push: UIScale,
	name: TextLabel,
	blurb: TextLabel,
	loot: TextLabel,
	finale: TextLabel,
	starring: TextLabel,
	pipRow: Frame,
	pips: { Pip },
	tick: Frame,
	lines: { Frame },
	halo: UIStroke,
}

local MenuTonight = {}

-- The table UI/MenuIntro writes and step reads.
local handle: Handle = { intro = { art = 1 } }

local built: Built? = nil

local state = {
	-- What layout was last asked for, so refresh can lay the rows out again.
	height = 0,
	width = 0,
	topBar = 0,
	navTop = 0,
	compact = false,
	-- From that layout: the sheet's left edge, its inner width, and whether it is a short one.
	left = 0,
	inner = 0,
	short = false,

	-- What the sheet says, and the lobby's mode when it was worked out.
	mapId = "",
	mode = "",
	current = "",
	decided = nil :: string?,
	mapName = "",
	blurb = "",
	loot = "",
	finale = "",
	-- Who is in it, by the server's word, and whether they or their room changed since STARRING was written.
	starring = {} :: { any },
	starringKey = "",
	rosterStale = true,
	-- Which rows have anything in them, as last laid out.
	rows = "",

	-- Seconds of menu, which the poll and the push are measured on.
	clock = 0,
	pollAt = 0,
	-- The server's sentence as last placed, and where its last line ends: see placeMessage.
	message = "",
	messageRight = 0,
	messageFoot = 0,
	-- The bottom of LAST TEN's tape, under the digits and over them.
	tapeUnder = 0,
	tapeOver = 0,
	-- What step last wrote.
	pushShown = 0,
	artShown = 0,
	bracketShown = -1,
}

-- ── small helpers ───────────────────────────────────────────────────────────

--[[ A label in one of the cold open's faces. Widgets.label takes an Enum.Font,
     so it is made in the body face and the FontFace laid over it. ]]
local function faceLabel(parent: Instance, name: string, face: Font, color: Color3): TextLabel
	local label = Widgets.label(parent, name, FONT.Body, UITheme.TextSize.Small, color)
	label.FontFace = face
	return label
end

-- How wide one line of `text` is, in reference px.
local function measure(text: string, size: number, font: Enum.Font): number
	local ok, bounds = pcall(TextService.GetTextSize, TextService, text, size, font, UNBOUND)
	return if ok then bounds.X else (utf8.len(text) or #text) * size * 0.45
end

local function put(object: GuiObject, x: number, y: number, width: number, height: number)
	object.Position = UDim2.fromOffset(x, y)
	object.Size = UDim2.fromOffset(width, height)
end

--[[ A line of type, centred on its row, in a box that is always taller than the
     line. The big sizes are taller than their rows, where only the letters have
     to fit, and a label that wraps or is cut short may lose words the moment its
     box is shorter than its lines. Set the TextSize first. ]]
local function putLine(label: TextLabel, x: number, y: number, width: number, row: number)
	local height = math.max(label.TextSize, row) + SPARE
	put(label, x, y + (row - height) / 2, width, height)
end

local function setText(label: TextLabel, text: string)
	if label.Text ~= text then
		label.Text = text
	end
end

-- Safe to set as RichText: a player's name must not become a tag.
local function escaped(text: string): string
	return (string.gsub(string.gsub(string.gsub(text, "&", "&amp;"), "<", "&lt;"), ">", "&gt;"))
end

-- A line of facts with everything up to its first dot dim. "" stays "".
local function dimmed(text: string?): string
	if not text or text == "" then
		return ""
	end
	local _, stop = string.find(text, DOT, 1, true)
	local cut = stop or 0
	return DIM_TAG .. escaped(string.sub(text, 1, cut)) .. "</font>" .. escaped(string.sub(text, cut + 1))
end

-- The map the last vote chose and nobody has loaded yet, or nil.
local function decidedMap(): string?
	local vote = Registry.find("MapVoteController")
	if vote and typeof(vote.getDecided) == "function" then
		local ok, id = pcall(vote.getDecided, vote)
		if ok and typeof(id) == "string" and id ~= "" then
			return id
		end
	end
	return nil
end

--[[ STARRING, and as many names as the line has room for, up to StarringMax: the
     player reading it first if they are in it, the others in the server's order,
     and how many more there are. A name too long for the line on its own gives up
     its end, so that the count after it is still read. ]]
local function drawStarring(parts: Built)
	state.rosterStale = false
	local names = {}
	local me = Players.LocalPlayer
	for _, one in state.starring do
		if typeof(one) == "table" and typeof(one[2]) == "string" then
			table.insert(names, if me and one[1] == me.UserId then 1 else #names + 1, string.upper(one[2]))
		end
	end

	local label = parts.starring
	local shown = math.min(#names, SHEET.StarringMax)
	local text = ""
	-- Whether `who` and the count of the others fit; either way, that is the text.
	local function fits(who: string): boolean
		text = who .. (if #names > shown then " +" .. (#names - shown) else "")
		return measure(STARRING .. "  " .. text, label.TextSize, FONT.Body) <= state.inner
	end
	while shown > 0 and not fits(table.concat(names, DOT, 1, shown)) do
		if shown == 1 then
			local first = names[1]
			for length = (utf8.len(first) or 1) - 1, 1, -1 do
				if fits(string.sub(first, 1, utf8.offset(first, length + 1) - 1) .. "…") then
					break
				end
			end
			break
		end
		shown -= 1
	end
	setText(
		label,
		DIM_TAG
			.. STARRING
			.. (if text == "" then "  " .. NOBODY .. "</font>" else "</font>  " .. escaped(text))
	)
end

--[[ The server's sentence, set from its last line up so that a long one grows
     away from what is under it. A full-height sheet keeps it rows of its own
     over the number. A short one gives it the caption's line; and one too long
     for that, as most are, goes in the room to the left of the digits instead,
     which is as deep as they and the caption are together. LAST TEN's tape
     hangs across the foot of that room, so for as long as there is a sentence
     in it the tape goes over the digits instead of under them. ]]
local function placeMessage(parts: Built)
	local message = parts.labels.message
	local size, width, right = SHEET.MessageLine, state.inner, state.messageRight
	local height = SHEET.MessageRows * size
	local tapeFoot = state.tapeUnder
	if state.short then
		size = SHEET.MessageSizeShort
		height = SHEET.CaptionRow
		if message.Text ~= "" and measure(message.Text, size, FONT.Body) > width then
			local digits = measure("88", SHEET.NumberSizeShort, FONT.Display) * BOLD + SHEET.RowGap
			width -= digits
			right -= digits
			height += SHEET.NumberRowCompact
			tapeFoot = state.tapeOver
		end
	end
	message.TextSize = size
	message.Position = UDim2.fromOffset(right, state.messageFoot)
	message.Size = UDim2.fromOffset(width, height + SPARE)
	parts.labels.tape.Position = UDim2.fromOffset(state.messageRight, tapeFoot)
end

-- ── the build ───────────────────────────────────────────────────────────────

--[[ Three gouges in the paper, each a groove with a torn lip on its upper side,
     toward the bulb. Laid out in Outbreak's design box and scaled as one. The
     gradients taper the ends: bitten in at the top, dragged out at the foot. ]]
local function buildClaws(panel: Frame, zIndex: number): (Frame, UIScale, { Gouge })
	local box = Widgets.frame(panel, "Claws", COLOR.Background, 1)
	box.AnchorPoint = Vector2.new(0, 1)
	box.Size = UDim2.fromOffset(OUTBREAK.ClawBoxWidth, OUTBREAK.ClawBoxHeight)
	box.ZIndex = zIndex
	local scale = Instance.new("UIScale")
	scale.Parent = box

	local gouges: { Gouge } = {}
	local function gouge(
		name: string,
		color: Color3,
		transparency: number,
		x: number,
		y: number,
		length: number,
		thickness: number,
		floor: number,
		tilt: number,
		keys: { NumberSequenceKeypoint }
	)
		local frame = Widgets.frame(box, name, color, transparency)
		frame.AnchorPoint = Vector2.new(0.5, 0.5)
		frame.Position = UDim2.fromOffset(x, y)
		frame.Rotation = tilt
		frame.ZIndex = zIndex
		local taper = Instance.new("UIGradient")
		taper.Transparency = NumberSequence.new(keys)
		taper.Parent = frame
		table.insert(gouges, { frame = frame, length = length, thickness = thickness, floor = floor })
	end

	for _, claw in OUTBREAK.Claws do
		local x, y, length, thickness, tilt = claw[1], claw[2], claw[3], claw[4], claw[5]
		gouge(
			"Groove",
			OUTBREAK.DriedBlood,
			OUTBREAK.ClawGroove,
			x,
			y,
			length,
			thickness,
			OUTBREAK.ClawFloor,
			tilt,
			{
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.12, 0.25),
				NumberSequenceKeypoint.new(0.55, 0.1),
				NumberSequenceKeypoint.new(0.9, 0.35),
				NumberSequenceKeypoint.new(1, 1),
			}
		)
		local lean = math.rad(tilt)
		gouge(
			"Lip",
			COLOR.TextDim,
			OUTBREAK.ClawLip,
			x + OUTBREAK.ClawLipOffset * math.sin(lean),
			y - OUTBREAK.ClawLipOffset * math.cos(lean),
			OUTBREAK.ClawLipLength * length,
			OUTBREAK.ClawLipThickness,
			OUTBREAK.ClawLipFloor,
			tilt,
			{
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.2, 0.55),
				NumberSequenceKeypoint.new(0.8, 0.6),
				NumberSequenceKeypoint.new(1, 1),
			}
		)
	end
	return box, scale, gouges
end

--[[ The dark block and its corner marks, and the photograph over them, hung from
     its centre so the push grows it out of the middle. The block clips it and
     holds nothing rotated, so the clip holds. ]]
local function buildStill(panel: Frame): (Frame, ImageLabel, UIScale)
	local still = Widgets.frame(panel, "Still", COLOR.Background, 0)
	still.ClipsDescendants = true
	for corner = 0, 3 do
		local x, y = corner % 2, corner // 2
		for arm = 1, 2 do
			local mark = Widgets.frame(still, "Mark", COLOR.Border, 0)
			mark.AnchorPoint = Vector2.new(x, y)
			mark.Position = UDim2.new(
				x,
				if x == 0 then MARK_INSET else -MARK_INSET,
				y,
				if y == 0 then MARK_INSET else -MARK_INSET
			)
			mark.Size = if arm == 1
				then UDim2.fromOffset(MARK_LENGTH, MARK_THICKNESS)
				else UDim2.fromOffset(MARK_THICKNESS, MARK_LENGTH)
		end
	end

	local photo = Instance.new("ImageLabel")
	photo.Name = "Picture"
	photo.BackgroundTransparency = 1
	photo.BorderSizePixel = 0
	photo.AnchorPoint = Vector2.new(0.5, 0.5)
	photo.Position = UDim2.fromScale(0.5, 0.5)
	photo.Size = UDim2.fromScale(1, 1)
	photo.ScaleType = Enum.ScaleType.Crop
	photo.ImageColor3 = BOARD.PhotoRest
	photo.Parent = still
	local push = Instance.new("UIScale")
	push.Parent = photo
	PicturePatches.attach(photo, still.BackgroundColor3)
	return still, photo, push
end

local function buildPips(panel: Frame): (Frame, { Pip }, Frame)
	local row = Widgets.frame(panel, "Pips", COLOR.Background, 1)
	local pips: { Pip } = {}
	for index = 1, PIPS do
		local pip = Widgets.frame(row, "Pip" .. index, COLOR.Accent, 1)
		local stroke = Widgets.stroke(pip, COLOR.Border, 1)
		table.insert(pips, { frame = pip, stroke = stroke, state = "" })
	end
	--[[ Under the last pip Versus needs before it can start. ]]
	local at = GameModeConfig.Versus.MinPlayersToStart
	local tick = Widgets.frame(row, "Tick", COLOR.Accent, 0)
	tick.Position = UDim2.fromOffset((at - 1) * (SHEET.PipSize + SHEET.PipGap), SHEET.PipSize + 2)
	tick.Size = UDim2.fromOffset(SHEET.PipSize, 1)
	tick.Visible = false
	return row, pips, tick
end

-- ── the API ─────────────────────────────────────────────────────────────────

--[[
	Takes the lobby panel and its labels, once, and builds the poster in it.

	The paper and the claws are at ZIndex 0 and everything else at 1 or above: the
	labels were made before this was called, and siblings at one ZIndex draw in
	the order they were made, so a paper at their own ZIndex would cover them.
]]
function MenuTonight:attach(panel: Frame, labels: Labels)
	if built or typeof(panel) ~= "Instance" then
		return
	end
	labels.heading.Visible = false
	labels.rule.Visible = false
	labels.map.Visible = false

	labels.number.FontFace = FACE.Headline
	labels.mode.FontFace = FACE.Label
	labels.caption.FontFace = FACE.Credit
	labels.players.FontFace = FACE.Credit
	labels.message.FontFace = FACE.Credit
	labels.mode.AnchorPoint = Vector2.new(1, 0)
	labels.caption.AnchorPoint = Vector2.new(1, 0)
	labels.message.AnchorPoint = Vector2.new(1, 1)
	labels.message.TextYAlignment = Enum.TextYAlignment.Bottom
	labels.message.TextTruncate = Enum.TextTruncate.AtEnd

	local fill = Widgets.frame(panel, "Paper", COLOR.Panel, SHEET.Fill)
	fill.Size = UDim2.fromScale(1, 1)
	fill.ZIndex = 0
	Widgets.grime(fill)
	Widgets.stroke(fill, COLOR.Border, 2)
	-- Next, so they lie on the paper and under every word.
	local claws, clawScale, gouges = buildClaws(panel, 0)

	-- As big as the sheet, so nothing in it stands anywhere else for being in it.
	local clock = Widgets.frame(panel, "Clock", COLOR.Background, 1)
	clock.Size = UDim2.fromScale(1, 1)
	-- In the order they were made in, which is the order they are drawn in.
	for _, piece in { labels.tape :: GuiObject, labels.number, labels.caption } do
		piece.Parent = clock
	end

	local still, photo, push = buildStill(panel)
	local header = faceLabel(panel, "Header", FACE.Credit, COLOR.TextDim)
	local name = faceLabel(panel, "Name", FACE.Headline, COLOR.TextPrimary)
	name.TextTruncate = Enum.TextTruncate.AtEnd
	local blurb = faceLabel(panel, "Blurb", FACE.Quote, COLOR.TextSecondary)
	blurb.TextSize = SHEET.BlurbLine
	blurb.TextWrapped = true
	blurb.TextYAlignment = Enum.TextYAlignment.Top
	blurb.TextTruncate = Enum.TextTruncate.AtEnd
	local loot = faceLabel(panel, "Loot", FACE.Credit, COLOR.TextSecondary)
	local finale = faceLabel(panel, "Finale", FACE.Credit, COLOR.TextSecondary)
	local starring = faceLabel(panel, "Starring", FACE.Credit, COLOR.TextPrimary)
	for _, line in { loot, finale, starring } do
		line.RichText = true
		line.TextTruncate = Enum.TextTruncate.AtEnd
	end
	local pipRow, pips, tick = buildPips(panel)

	--[[ The poster's own hairlines: under the header, over the names and under the
	     pips. On a full-height sheet only. ]]
	local lines = {}
	for index = 1, 3 do
		lines[index] = Widgets.frame(panel, "Line" .. index, COLOR.Border, 0.5)
	end

	local marks = Widgets.frame(panel, "Marks", COLOR.Background, 1)
	marks.Position = UDim2.fromOffset(SHEET.BracketInset, SHEET.BracketInset)
	marks.Size = UDim2.new(1, -2 * SHEET.BracketInset, 1, -2 * SHEET.BracketInset)
	Widgets.brackets(marks, COLOR.Border)
	local brackets = {}
	for _, child in marks:GetChildren() do
		if child:IsA("Frame") then
			table.insert(brackets, child)
		end
	end

	--[[ The strip of tape over the middle of the top edge, half on the wall.
	     Rotated, so on the panel, which does not clip. ]]
	local tape = Widgets.frame(panel, "Tape", COLOR.TextDim, BOARD.TapeTransparency)
	tape.AnchorPoint = Vector2.new(0.5, 0.5)
	tape.Position = UDim2.fromScale(0.5, 0)
	tape.Rotation = OUTBREAK.PosterTapeTilt

	local halo = Instance.new("UIStroke")
	halo.Name = "Halation"
	halo.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	halo.Color = COLOR.Accent
	halo.Thickness = CINEMA.HalationThickness
	halo.LineJoinMode = Enum.LineJoinMode.Round
	halo.Transparency = CINEMA.HalationTransparency
	halo.Enabled = false
	halo.Parent = labels.number

	local parts: Built = {
		panel = panel,
		labels = labels,
		fill = fill,
		claws = claws,
		clawScale = clawScale,
		gouges = gouges,
		tape = tape,
		marks = marks,
		brackets = brackets,
		clock = clock,
		header = header,
		still = still,
		photo = photo,
		push = push,
		name = name,
		blurb = blurb,
		loot = loot,
		finale = finale,
		starring = starring,
		pipRow = pipRow,
		pips = pips,
		tick = tick,
		lines = lines,
		halo = halo,
	}
	built = parts
end

-- The one table UI/MenuIntro writes: the photograph's light, 0 to 1.
function MenuTonight:handle(): Handle
	return handle
end

--[[
	The sheet and every row in it, for this screen, in reference px: from
	layoutColumns whenever the menu is laid out, and from refresh when a row has
	come or gone. See THE ROWS in the header.
]]
function MenuTonight:layout(
	referenceHeight: number,
	referenceWidth: number,
	topBar: number,
	navTop: number,
	compact: boolean
)
	state.height, state.width = referenceHeight, referenceWidth
	state.topBar, state.navTop, state.compact = topBar, navTop, compact

	local width = if compact
		then SHEET.WidthCompact * referenceWidth
		else math.min(
			math.clamp(SHEET.Width * referenceWidth, SHEET.WidthMin, SHEET.WidthMax),
			SHEET.WidthCap * referenceWidth
		)
	local top = topBar + (if compact then SHEET.GapCompact else SHEET.Gap)
	local height = navTop - SHEET.BottomGap - top
	local capped = not compact and height > SHEET.HeightCap * width
	local pad = if compact then SHEET.PadCompact else SHEET.Pad
	local stillHeight = math.min(
		(width - 2 * pad) / SHEET.StillAspect,
		if compact
			then SHEET.StillMaxCompact
			else SHEET.StillMaxFrac * math.min(height, SHEET.HeightCap * width)
	)
	local short = compact or math.min(height, SHEET.HeightCap * width) < SHEET.ShortBelow

	local right = (1 - MENU.COLUMN_X) * referenceWidth
	state.left = right - width
	local parts = built
	if not parts then
		return
	end
	local labels = parts.labels
	local tall = if capped then SHEET.HeightCap * width else height
	local gap = if compact then SHEET.RowGapCompact else SHEET.RowGap
	local inner = width - 2 * pad
	parts.panel.AnchorPoint = Vector2.new(1, 0)
	parts.panel.Position = UDim2.fromOffset(right, top + (height - tall) / 2)
	parts.panel.Size = UDim2.fromOffset(width, tall)
	parts.marks.Visible = not compact

	-- The header: what the picture is on the left, the lobby's mode on the right.
	local headerRow = if compact then SHEET.HeaderRowCompact else SHEET.HeaderRow
	parts.header.TextSize = if compact then SHEET.HeaderSizeCompact else SHEET.HeaderSize
	putLine(parts.header, pad, pad, inner, headerRow)
	labels.mode.TextSize = if compact then SHEET.ModeSizeCompact else SHEET.ModeSize
	putLine(labels.mode, width - pad, pad, inner, headerRow)
	local y = pad + headerRow + gap

	-- The picture and the name, folded away with no map to show.
	local hasMap = state.mapId ~= ""
	parts.still.Visible = hasMap
	parts.name.Visible = hasMap
	if hasMap then
		put(parts.still, pad, y, inner, stillHeight)
		y += stillHeight + gap
		local nameRow = if compact then SHEET.NameRowCompact else SHEET.NameRow
		local size = if compact then SHEET.NameSizeCompact else SHEET.NameSize
		while size > SHEET.NameSizeMin and measure(state.mapName, size, FONT.Display) * BOLD > inner do
			size -= 1
		end
		parts.name.TextSize = size
		putLine(parts.name, pad, y, inner, nameRow)
		y += nameRow + gap
	end

	-- The countdown block, from the foot up.
	local captionRow = if compact then SHEET.CaptionRowCompact else SHEET.CaptionRow
	local numberRow = if compact
		then SHEET.NumberRowCompact
		elseif short then SHEET.NumberRowShort
		else SHEET.NumberRow
	local foot = tall - pad
	local numberTop = foot - captionRow - SHEET.CaptionGap - numberRow
	local messageTop = if short then numberTop else numberTop - gap - SHEET.MessageRows * SHEET.MessageLine
	local middle = numberTop + numberRow / 2
	local numberSize = if short then SHEET.NumberSizeShort else SHEET.NumberSize
	labels.number.TextSize = numberSize
	labels.number.Position = UDim2.fromOffset(width - pad, middle)
	labels.number.Size = UDim2.fromOffset(inner, math.max(numberSize, numberRow) + SPARE)
	state.tapeUnder = middle + DIGIT_FOOT * numberSize + TAPE_GAP + TEN.BandHeight
	state.tapeOver = middle - DIGIT_HEAD * numberSize - TAPE_GAP
	labels.caption.TextSize = if compact then SHEET.CaptionSizeCompact else SHEET.CaptionSize
	putLine(labels.caption, width - pad, foot - captionRow, inner, captionRow)
	state.messageRight = width - pad
	state.messageFoot = if short then foot else numberTop - gap

	--[[ What is left goes to the optional rows, in their order of claim, and the
	     rows that got in are then set in reading order. ]]
	if state.inner ~= inner then
		state.inner = inner
		state.rosterStale = true
	end
	parts.starring.TextSize = if compact then SHEET.StarringSizeCompact else SHEET.StarringSize
	if state.rosterStale then
		drawStarring(parts)
	end
	local free = messageTop - (y + SHEET.PipRow + gap)
	local function claim(label: TextLabel, rows: number, wanted: boolean): boolean
		local fits = wanted and rows + gap <= free
		if fits then
			free -= rows + gap
		end
		label.Visible = fits
		return fits
	end
	local blurbLines = if measure(state.blurb, SHEET.BlurbLine, FONT.Body) > inner then SHEET.BlurbRows else 1
	local starring = claim(parts.starring, SHEET.StarringRow, true)
	local loot = claim(parts.loot, SHEET.DossierRow, state.loot ~= "")
	local finale = claim(parts.finale, SHEET.DossierRow, state.finale ~= "")
	local blurb = claim(parts.blurb, blurbLines * SHEET.BlurbLine, state.blurb ~= "")

	if blurb then
		put(parts.blurb, pad, y, inner, blurbLines * SHEET.BlurbLine + SPARE)
		y += blurbLines * SHEET.BlurbLine + gap
	end
	for _, line in { parts.loot, parts.finale } do
		if line.Visible then
			line.TextSize = SHEET.LineSize
			putLine(line, pad, y, inner, SHEET.DossierRow)
			y += SHEET.DossierRow + gap
		end
	end
	--[[ Room to spare goes round the two lower hairlines, which stand in the
	     middle of the gap they divide. ]]
	local air = if short then 0 else math.clamp(free / 4, 0, gap)
	local facts = blurb or loot or finale
	local crewLine = y - gap / 2 + air
	if facts then
		y += 2 * air
	end
	if starring then
		putLine(parts.starring, pad, y, inner, SHEET.StarringRow)
		y += SHEET.StarringRow + gap
	end
	put(parts.pipRow, pad, y, inner, SHEET.PipRow)
	--[[ The count beside the pips, or on a phone, where it is two numbers, out at
	     the right with the rest of that side. ]]
	local countLeft = if compact then pad else pad + PIPS * (SHEET.PipSize + SHEET.PipGap) + gap
	labels.players.TextSize = SHEET.PlayersSize
	labels.players.TextXAlignment = if compact then Enum.TextXAlignment.Right else Enum.TextXAlignment.Left
	putLine(labels.players, countLeft, y, width - pad - countLeft, SHEET.PipSize)
	y += SHEET.PipRow

	local ruled = not short
	put(parts.lines[1], pad, pad + headerRow + gap / 2, inner, 1)
	put(parts.lines[2], pad, crewLine, inner, 1)
	put(parts.lines[3], pad, y + gap / 2 + air, inner, 1)
	parts.lines[1].Visible = ruled
	parts.lines[2].Visible = ruled and facts
	parts.lines[3].Visible = ruled

	--[[ The claws: as big as the sheet's width asks for, held under the number's
	     row and clear of LAST TEN's tape, and gone where that leaves scratches
	     too small to read as anything. ]]
	local floorLine = tall - pad - (if compact then OUTBREAK.ClawLiftCompact else OUTBREAK.ClawLift)
	local scale = math.min(
		width / OUTBREAK.ClawDesignWidth,
		if compact then OUTBREAK.ClawScaleCompact else 1,
		(floorLine - (numberTop + OUTBREAK.ClawGap)) / OUTBREAK.ClawReach,
		(width - pad - OUTBREAK.ClawReserve - OUTBREAK.ClawClear) / OUTBREAK.ClawSpan
	)
	parts.claws.Visible = scale >= OUTBREAK.ClawScaleMin
	if parts.claws.Visible then
		parts.claws.Position = UDim2.fromOffset(0, floorLine)
		parts.clawScale.Scale = scale
		local pixel = scale * ScaleLayer.getFactor()
		for _, gouge in parts.gouges do
			gouge.frame.Size = UDim2.fromOffset(gouge.length, math.max(gouge.thickness, gouge.floor / pixel))
		end
	end
	parts.tape.Size = if compact
		then UDim2.fromOffset(OUTBREAK.PosterTapeWidthCompact, OUTBREAK.PosterTapeHeightCompact)
		else UDim2.fromOffset(OUTBREAK.PosterTapeWidth, OUTBREAK.PosterTapeHeight)

	-- Which decides where the server's sentence goes, and whether the caption gives way to it.
	state.short = short
	placeMessage(parts)
end

--[[ The sheet's left edge from the last layout, in reference px: what the
     subtitle line has to stop short of. ]]
function MenuTonight:getLeft(): number
	return state.left
end

--[[ The map, the crew and the word at the top, read again. From the menu's own
     refreshLobby on every change of the lobby, and from step's poll. ]]
function MenuTonight:refresh()
	local parts = built
	if not parts then
		return
	end
	local lobby: any = {}
	local menu = Registry.find("MainMenuController")
	if menu and typeof(menu.getLobbyState) == "function" then
		local ok, answer = pcall(menu.getLobbyState, menu)
		if ok and typeof(answer) == "table" then
			lobby = answer
		end
	end

	local current = tostring(Attributes.get(Workspace, Attributes.Game.CurrentMap, ""))
	local decided = decidedMap()
	state.current, state.decided = current, decided
	local word, mapId = TONIGHT, current
	if lobby.inProgress == true then
		word = NOW_SHOWING
	elseif decided and decided ~= current then
		word, mapId = NEXT, decided
	end
	setText(parts.header, word)

	local mode = tostring(if menu and menu.tonightMode then menu:tonightMode() else lobby.mode)
	if state.mapId ~= mapId or state.mode ~= mode then
		state.mapId, state.mode = mapId, mode
		local map = MapDossier.map(mapId, mode)
		state.mapName = if map then map.name else ""
		state.blurb = if map then map.blurb else ""
		state.loot = dimmed(if map then map.lootLine else nil)
		state.finale = dimmed(if map then map.finaleLine else nil)
		setText(parts.name, state.mapName)
		setText(parts.blurb, state.blurb)
		setText(parts.loot, state.loot)
		setText(parts.finale, state.finale)
		local picture = if map then map.image else nil
		parts.photo.Image = picture or ""
		if map and picture then
			ImageCheck.verify(picture, ("the %s map card"):format(map.name))
		end
	end

	-- One pip a place, lit for each survivor here.
	local here = math.floor(tonumber(lobby.players) or 0)
	local places = math.clamp(math.floor(tonumber(lobby.maxPlayers) or PIPS), 1, PIPS)
	for index, pip in parts.pips do
		local wanted = if index > places then "gone" elseif index <= here then "lit" else "empty"
		if pip.state ~= wanted then
			pip.state = wanted
			local lit = wanted == "lit"
			-- An empty one is drawn by its outline, which stands outside it: a px smaller all round.
			local edge = if lit then 0 else 1
			pip.frame.Visible = wanted ~= "gone"
			pip.frame.BackgroundTransparency = if lit then 0 else 1
			pip.frame.Position = UDim2.fromOffset((index - 1) * (SHEET.PipSize + SHEET.PipGap) + edge, edge)
			pip.frame.Size = UDim2.fromOffset(SHEET.PipSize - 2 * edge, SHEET.PipSize - 2 * edge)
			pip.stroke.Enabled = not lit
		end
	end
	local versus = mode == GameModeConfig.Modes.Versus
	if parts.tick.Visible ~= versus then
		parts.tick.Visible = versus
	end

	-- The names came with the number, and are written with it.
	state.starring = if typeof(lobby.starring) == "table" then lobby.starring else {}
	local key = ""
	for _, one in state.starring do
		key ..= tostring(one[1]) .. " "
	end
	if state.rosterStale or state.starringKey ~= key then
		state.starringKey = key
		drawStarring(parts)
	end
	-- Laid out again only when a row has something to say that had not, or the reverse.
	local rows = table.concat({ state.mapId, state.loot }, "|")
	if state.rows ~= rows then
		state.rows = rows
		if state.width > 0 then
			self:layout(state.height, state.width, state.topBar, state.navTop, state.compact)
		end
	end
end

--[[ One frame, from the menu's RenderStepped while it is open. `level` is the
     bulb's, already sampled for the frame. ]]
function MenuTonight:step(dt: number, level: number)
	local parts = built
	if not parts then
		return
	end
	state.clock += dt
	if state.clock >= state.pollAt then
		state.pollAt = state.clock + SHEET.DecidedPoll
		local current = tostring(Attributes.get(Workspace, Attributes.Game.CurrentMap, ""))
		if current ~= state.current or decidedMap() ~= state.decided then
			self:refresh()
		end
	end

	--[[ The push: out to PushScale and back, in PushSteps steps over the whole of
	     it, so it is written about eight times a second rather than every frame. ]]
	local push = 1
	if not UiMotion.isReduced() then
		local at = math.floor(state.clock % SHEET.PushPeriod / SHEET.PushPeriod * SHEET.PushSteps)
			/ SHEET.PushSteps
		push = 1 + (SHEET.PushScale - 1) * (1 - math.abs(2 * at - 1))
	end
	if state.pushShown ~= push then
		state.pushShown = push
		parts.push.Scale = push
	end

	local art = 1 - math.clamp(handle.intro.art, 0, 1)
	if state.artShown ~= art then
		state.artShown = art
		parts.photo.ImageTransparency = art
	end

	local lit = FEEL.ChromeFloor + (1 - FEEL.ChromeFloor) * math.clamp(level, 0, 1)
	local bracket = math.floor((1 - lit) * 100 + 0.5) / 100
	if state.bracketShown ~= bracket then
		state.bracketShown = bracket
		for _, arm in parts.brackets do
			arm.BackgroundTransparency = bracket
		end
	end

	-- ONE COUNTDOWN, UNDER A PANEL, in the header.
	local ours = not LobbyClock.isShown()
	if parts.clock.Visible ~= ours then
		parts.clock.Visible = ours
	end

	local labels = parts.labels
	-- The menu turns the number AccentBright for its last ten seconds; the glow goes with it.
	local glowing = labels.number.TextColor3 == COLOR.AccentBright
	if parts.halo.Enabled ~= glowing then
		parts.halo.Enabled = glowing
	end

	-- On a short sheet the message ends on the caption's line, and the caption gives way.
	local text = labels.message.Text
	if state.message ~= text then
		state.message = text
		placeMessage(parts)
	end
	local speaking = text ~= ""
	local captioned = not (state.short and speaking)
	if labels.message.Visible ~= speaking then
		labels.message.Visible = speaking
	end
	if labels.caption.Visible ~= captioned then
		labels.caption.Visible = captioned
	end
end

function MenuTonight:destroy()
	built = nil
	state.rosterStale = true
	state.rows = ""
	state.mapId, state.mode = "", ""
	state.pushShown, state.artShown, state.bracketShown = 0, 0, -1
end

Registry.register("MenuTonight", MenuTonight)

return MenuTonight
