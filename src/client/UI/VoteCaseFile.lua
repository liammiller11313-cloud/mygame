--!strict
--[[
	VoteCaseFile — one map on the vote, drawn as a case file.

		local card = VoteCaseFile.build(holder, 1)   -- once, at init, hidden
		VoteCaseFile.fill(card, option, 1, false, "Classic")    -- every vote
		VoteCaseFile.place(card, cell, metrics, compact)
		VoteCaseFile.step(card, dt)                  -- from the vote's one loop

	── PHOTO FIRST ─────────────────────────────────────────────────────────────
	The old card was a panel of words with the map's picture dimmed behind
	them, so every map read as the same grey tile with a different name on it.
	A map is a place, and the quickest way to tell four places apart is to look
	at them, so the picture is now the card: it fills everything but a thin
	border and a strip along the foot, and the words live in the strip where
	they never have to be read over a photograph. The strip carries the name,
	the one line of loot or finale MapDossier gives it, and the tally.

	The case-file dressing is the house's stamped-and-taped paper: a strip of
	masking tape at each top corner of the photo, PLAYED LAST on the map just
	played, YOUR PICK stamped across the seam of the one you chose, and a
	keycap tab on the top edge naming the number key that votes for it.

	── THE USER'S PICTURES, AND WHEN ONE DOES NOT ARRIVE ───────────────────────
	The picture is the map's own card picture from MapConfig, as the server
	copies it into the option (or MapDossier when the option has none), and it
	is handed to ImageCheck by name so a picture that fails says which map it
	was. Nothing here types an id. A picture that never draws must still look
	like a card rather than a hole, so the photo's clip is a dark block with
	four small L-marks in its corners built UNDER the picture: a picture that
	arrives covers them, and one that does not leaves a bracketed blank that
	reads as "no photograph on file" instead of as a bug.

	── HAND-CUT TALLIES ────────────────────────────────────────────────────────
	Votes are anonymous tally marks, scratched in the way survivors count on a
	wall: each upright leans its own few degrees and is its own length on one
	baseline, and the fifth is a real slash across the four. The lean and the
	length come from fixed tables (UITheme.Outbreak) offset by the shell's place
	in the pool, so two files side by side never look stamped from one die, and
	nothing about them is random or changes once built. The slash is long
	enough to overshoot the group by SlashOver at its angle. A card too narrow
	for eight marks beside its name (only five or six maps on a phone) keeps
	the numeral and drops the marks rather than squeeze the name.

	── WHO WRITES WHAT ─────────────────────────────────────────────────────────
	This module writes everything inside a card except four things: the card's
	own UIScale (UI/VoteWinner's alone), and from the result on the photo's
	tint, the photo's push and position, and the YOUR PICK stamp's words,
	colour and punch, which VoteWinner takes over at its 0.10 beat. resolve()
	is where this module lets go of them, and MapVoteController calls it on
	every card before it hands the result to VoteWinner. fill() puts all of
	them back at rest before the next vote, never during one.

	── REDUCE MOTION ───────────────────────────────────────────────────────────
	No rise on the deal (the cover just fades over Feel.ReducedFade), no snap
	on the focus brackets (they appear in the corners), no strike on a new mark
	and no punch on the numeral or the stamp: the marks and the stamp appear
	whole. The focus tint changes at once. The share bar still chases, because
	how far ahead a map is is information.

	── COST ────────────────────────────────────────────────────────────────────
	Built once per shell and pooled, so a vote makes no instances. No loop: the
	vote steps every card from its one RenderStepped, and a card at rest costs a
	handful of comparisons. Colours come off a ramp built once, and a property
	is written only when its value changes.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Registry = require(Shared.Util.Registry)
local SheetConfig = require(Shared.Config.SheetConfig)
local UITheme = require(Shared.Config.UITheme)

local ImageCheck = require(script.Parent.ImageCheck)
local MapDossier = require(script.Parent.MapDossier)
local PicturePatches = require(script.Parent.PicturePatches)
local ShopTag = require(script.Parent.ShopTag)
local UiMotion = require(script.Parent.UiMotion)
local Widgets = require(script.Parent.Widgets)

local BOARD = UITheme.VoteBoard
local BRACKET = UITheme.Bracket
local COLOR = UITheme.Color
local FACE = UITheme.Face
local FEEL = UITheme.Feel
local FONT = UITheme.Font
local OUTBREAK = UITheme.Outbreak
local TEXT = UITheme.TextSize

local ease = UiMotion.ease
local alpha = UiMotion.alpha

--[[ The fallback brackets in the empty photo: L-marks this long and thick,
     this far in from each corner. Small, so they read as a frame for a
     missing picture rather than as the focus brackets. ]]
local FALLBACK_LENGTH = 12
local FALLBACK_THICKNESS = 2
local FALLBACK_INSET = 8

--[[ PLAYED LAST: a tag inside the photo's top-right corner, sized for its two
     words at TextSize.Tiny with a little paper round them. ]]
local PLAYED_WIDTH = 84
local PLAYED_HEIGHT = 18
local PLAYED_INSET = 8

--[[ The NEXT stamp's height over its width: a box for one short word. ]]
local NEXT_ASPECT = 0.34

--[[ The tally: a bundle of four uprights and the slash, then the sixth to
     eighth after a gap of two spacings, so a bundle reads as a bundle. ]]
local GROUP_WIDTH = 4 * BOARD.TallyWidth + 3 * BOARD.TallyGap
local TALLY_GROUP_GAP = 2 * BOARD.TallyGap
local TALLY_WIDTH = GROUP_WIDTH + TALLY_GROUP_GAP + 3 * BOARD.TallyWidth + 2 * BOARD.TallyGap
-- Between the name and the marks, and between the marks and the numeral.
local TALLY_SPACE = 8
--[[ The narrowest the name may be squeezed to make room for the marks. Below
     it the marks go and the numeral alone says the count. ]]
local NAME_ROOM_MIN = 96
-- The loot or finale line under the name.
local OBJECTIVE_ROW = 18
-- The numeral's box, in ems of its own size: room for two digits.
local NUMERAL_EMS = 1.3

--[[ How far in from its corner a focus bracket starts its snap, as a share of
     the card: the menu's own BracketInset, so focus here lands the way it
     does on PLAY. ]]
local BRACKET_INSET = 0.4

local BAR_CHASE = 1 / UITheme.Motion.Normal
-- Within this of its target the share bar is on it.
local SHARE_EPSILON = 0.002

--[[ The focus lift, as a ramp from the photo's resting tint FocusLift of the
     way toward white, built once: a lift written every frame of its fade is a
     table lookup rather than a new Color3. ]]
local TINT_STEPS = 16
local TINT_RAMP = table.freeze((function(): { Color3 }
	local lit = BOARD.PhotoRest:Lerp(Color3.new(1, 1, 1), BOARD.FocusLift)
	local ramp = {}
	for step = 0, TINT_STEPS do
		ramp[step + 1] = BOARD.PhotoRest:Lerp(lit, step / TINT_STEPS)
	end
	return ramp
end)())

-- The four corners as (x, y) in scale, for the fallback marks and the brackets.
local CORNERS = table.freeze({
	table.freeze({ 0, 0 }),
	table.freeze({ 1, 0 }),
	table.freeze({ 0, 1 }),
	table.freeze({ 1, 1 }),
})

export type CaseFile = {
	-- Read by UI/VoteWinner (its Card type).
	id: string,
	-- Centre-anchored; its Position and Size are place()'s.
	frame: Frame,
	name: TextLabel,
	-- The YOUR PICK stamp's words.
	yours: TextLabel,
	-- On `frame`: VoteWinner's alone.
	scale: UIScale,
	-- On the YOUR PICK stamp.
	yoursScale: UIScale,
	-- nil on a map with no picture, and the push with it.
	picture: ImageLabel?,
	push: UIScale?,
	-- Built hidden; VoteWinner shows it at its 0.10 beat.
	nextStamp: Frame?,
	nextStampScale: UIScale?,
	stampStroke: UIStroke?,
	-- The rest is this module's own.
	hit: TextButton,
	[string]: any,
}

local VoteCaseFile = {}

-- ── small helpers ───────────────────────────────────────────────────────────

--[[ A label in one of the cold open's faces. Widgets.label takes an
     Enum.Font, so it is made in the body face and the FontFace laid over it. ]]
local function faceLabel(parent: Instance, name: string, face: Font, size: number, color: Color3): TextLabel
	local label = Widgets.label(parent, name, FONT.Body, size, color)
	label.FontFace = face
	return label
end

--[[ Text scaled into its box, between two sizes: TextScaled alone would grow a
     word to fill a desktop card, which is a different card. ]]
local function bounded(label: TextLabel, low: number, high: number): UITextSizeConstraint
	label.TextScaled = true
	local bounds = Instance.new("UITextSizeConstraint")
	bounds.MinTextSize = low
	bounds.MaxTextSize = high
	bounds.Parent = label
	return bounds
end

--[[ A rubber stamp's box: a rotated outline holding one word. Decoration
     only, so the rotation is allowed (nothing pressable is inside it). ]]
local function newStamp(
	parent: Instance,
	name: string,
	tilt: number,
	color: Color3,
	word: string,
	size: number
)
	local stamp = Widgets.frame(parent, name, COLOR.Background, 1)
	stamp.AnchorPoint = Vector2.new(0.5, 0.5)
	stamp.Rotation = tilt
	stamp.Visible = false
	local stroke = Widgets.stroke(stamp, color, 3)
	local punch = Instance.new("UIScale")
	punch.Parent = stamp
	local label = faceLabel(stamp, "Word", FACE.Typed, size, color)
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, 0.5)
	-- A little paper inside the outline, so the word never touches the ink.
	label.Size = UDim2.new(1, -12, 1, -6)
	label.TextXAlignment = Enum.TextXAlignment.Center
	label.Text = word
	bounded(label, TEXT.Tiny, size)
	return stamp, stroke, punch, label
end

-- What the card's edge should be, from its state: the vote's ladder.
local function paintStroke(card: CaseFile)
	local color, thickness = COLOR.Border, 2
	if card.resolved and card.winner then
		color, thickness = COLOR.AccentBright, 4
	elseif card.mine then
		color, thickness = COLOR.Accent, 3
	elseif card.focused and not card.resolved then
		color = COLOR.BorderBright
	end
	local stroke = card.edge :: UIStroke
	if card.edgeColor ~= color then
		card.edgeColor = color
		stroke.Color = color
	end
	if card.edgeThickness ~= thickness then
		card.edgeThickness = thickness
		stroke.Thickness = thickness
	end
end

--[[ The eight focus brackets `inset` (a share of the card) in from their
     corners: 0 is in the corners. ]]
local function placeBrackets(card: CaseFile, inset: number)
	local shown = math.floor(inset * 1000 + 0.5) / 1000
	if card.bracketInset == shown then
		return
	end
	card.bracketInset = shown
	for _, bracket in card.brackets do
		bracket.frame.Position =
			UDim2.fromScale(bracket.x + bracket.inX * shown, bracket.y + bracket.inY * shown)
	end
end

local function showBrackets(card: CaseFile, visible: boolean)
	if card.bracketsShown == visible then
		return
	end
	card.bracketsShown = visible
	for _, bracket in card.brackets do
		bracket.frame.Visible = visible
	end
end

-- The deal's rise, in px below rest, to a tenth of a pixel.
local function setRise(card: CaseFile, rise: number)
	local shown = math.floor(rise * 10 + 0.5) / 10
	if card.riseShown ~= shown then
		card.riseShown = shown
		card.face.Position = UDim2.new(0.5, 0, 0.5, shown)
	end
end

local function setCover(card: CaseFile, transparency: number)
	local shown = math.floor(transparency * 100 + 0.5) / 100
	if card.coverShown ~= shown then
		card.coverShown = shown
		card.cover.BackgroundTransparency = shown
	end
end

--[[ The keycap tab names a number key, so it is only for a keyboard; and it
     hangs above the card's top edge, outside the deal's cover, so it waits
     until the deal is half done rather than arriving before its card. ]]
local function refreshTab(card: CaseFile)
	local visible = card.scheme == "Desktop" and card.dealtHalf
	if card.tabShown ~= visible then
		card.tabShown = visible
		card.tab.Visible = visible
	end
end

local function setTint(card: CaseFile, index: number)
	if card.tintIndex ~= index then
		card.tintIndex = index
		card.photo.ImageColor3 = TINT_RAMP[index]
	end
end

-- ── the API ─────────────────────────────────────────────────────────────────

--[[
	Builds one shell in `parent`, hidden. `pool` is its place in the vote's
	pool (1 for the first): it offsets the tally's lean so neighbouring files
	differ, and nothing else.
]]
function VoteCaseFile.build(parent: GuiObject, pool: number?): CaseFile
	local index = math.max(math.floor(pool or 1), 1)

	local frame = Widgets.frame(parent, "CaseFile", COLOR.Background, 1)
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Visible = false
	-- First, and VoteWinner's alone: the result's shrink and spring.
	local scale = Instance.new("UIScale")
	scale.Parent = frame

	--[[ Everything drawn sits on this face, which the deal moves; the frame and
	     its hit button stay where place() put them, so a press during the deal
	     still lands. ]]
	local face = Widgets.frame(frame, "Face", COLOR.Background, 1)
	face.AnchorPoint = Vector2.new(0.5, 0.5)
	face.Position = UDim2.fromScale(0.5, 0.5)
	face.Size = UDim2.fromScale(1, 1)

	--[[ Near-opaque, so the vote's film grain (drawn under every card) never
	     shows through a card. ]]
	local body = Widgets.frame(face, "Body", COLOR.Panel, BOARD.Fill)
	body.Size = UDim2.fromScale(1, 1)
	Widgets.grime(body)
	local edge = Widgets.stroke(body, COLOR.Border, 2)

	--[[ The photo's clip. Never rotated and holding nothing rotated, so the
	     clip holds: the winner's push grows the picture past it. ]]
	local clip = Widgets.frame(face, "Photo", COLOR.Background, 0)
	clip.ClipsDescendants = true
	for _, corner in CORNERS do
		local x, y = corner[1], corner[2]
		local inX = if x < 0.5 then FALLBACK_INSET else -FALLBACK_INSET
		local inY = if y < 0.5 then FALLBACK_INSET else -FALLBACK_INSET
		local across = Widgets.frame(clip, "FallbackH", COLOR.Border, 0)
		across.AnchorPoint = Vector2.new(x, y)
		across.Position = UDim2.new(x, inX, y, inY)
		across.Size = UDim2.fromOffset(FALLBACK_LENGTH, FALLBACK_THICKNESS)
		local down = Widgets.frame(clip, "FallbackV", COLOR.Border, 0)
		down.AnchorPoint = Vector2.new(x, y)
		down.Position = UDim2.new(x, inX, y, inY)
		down.Size = UDim2.fromOffset(FALLBACK_THICKNESS, FALLBACK_LENGTH)
	end
	local photo = Instance.new("ImageLabel")
	photo.Name = "Picture"
	photo.BackgroundTransparency = 1
	photo.BorderSizePixel = 0
	-- By its centre, so the winner's push grows it from the middle.
	photo.AnchorPoint = Vector2.new(0.5, 0.5)
	photo.Position = UDim2.fromScale(0.5, 0.5)
	photo.Size = UDim2.fromScale(1, 1)
	--[[ Crop, not Stretch: the photo is held between AspectMin and AspectMax
	     (VoteBoardLayout), and Crop trims only the sides of the 2.2:1 art. ]]
	photo.ScaleType = Enum.ScaleType.Crop
	photo.ImageColor3 = BOARD.PhotoRest
	photo.Parent = clip
	local push = Instance.new("UIScale")
	push.Parent = photo
	PicturePatches.attach(photo, clip.BackgroundColor3)

	-- Masking tape over the photo's two top corners, on the face, not in the clip.
	local tapes = {}
	for side = 1, 2 do
		local tape = Widgets.frame(face, "Tape", COLOR.TextDim, BOARD.TapeTransparency)
		tape.AnchorPoint = Vector2.new(0.5, 0.5)
		tape.Size = UDim2.fromOffset(BOARD.TapeWidth, BOARD.TapeHeight)
		tape.Rotation = if side == 1 then -BOARD.TapeTilt else BOARD.TapeTilt
		tapes[side] = tape
	end

	local played = Widgets.frame(face, "PlayedLast", COLOR.Background, 0.2)
	played.AnchorPoint = Vector2.new(1, 0)
	played.Size = UDim2.fromOffset(PLAYED_WIDTH, PLAYED_HEIGHT)
	played.Visible = false
	Widgets.stroke(played, COLOR.Border, 1)
	local playedLabel = faceLabel(played, "Label", FACE.Credit, TEXT.Tiny, COLOR.TextSecondary)
	playedLabel.Size = UDim2.fromScale(1, 1)
	playedLabel.TextXAlignment = Enum.TextXAlignment.Center
	playedLabel.Text = "PLAYED LAST"

	-- The strip under the photo: the words, the marks and the share.
	local strip = Widgets.frame(face, "Strip", COLOR.Background, 1)
	local name = faceLabel(strip, "Name", FACE.Headline, BOARD.NameMax, COLOR.TextPrimary)
	name.TextTruncate = Enum.TextTruncate.AtEnd
	local nameBounds = bounded(name, BOARD.NameMin, BOARD.NameMax)
	local objective = faceLabel(strip, "Objective", FACE.Credit, BOARD.ObjectiveSize, COLOR.TextDim)
	objective.TextTruncate = Enum.TextTruncate.AtEnd
	objective.Visible = false

	--[[ The marks, by slot. Slot j of the lean tables is offset by the shell's
	     pool index, so the same count looks hand-cut differently on each file. ]]
	local marks = {}
	for slot = 1, BOARD.TallyMarks do
		local mark = Widgets.frame(strip, "Mark", COLOR.BorderBright, 0)
		mark.Visible = false
		local j = ((slot - 1 + index - 1) % #OUTBREAK.TallyTilt) + 1
		if slot == 5 then
			local jitter = OUTBREAK.SlashJitter[((index - 1) % #OUTBREAK.SlashJitter) + 1]
			mark.AnchorPoint = Vector2.new(0.5, 0.5)
			mark.Rotation = OUTBREAK.SlashTilt + jitter
		else
			mark.AnchorPoint = Vector2.new(0.5, 1)
			mark.Rotation = OUTBREAK.TallyTilt[j]
		end
		marks[slot] = {
			frame = mark,
			slot = slot,
			share = OUTBREAK.TallyHeight[j],
			visible = false,
			strikeT = -1,
			shown = 0,
			color = COLOR.BorderBright,
		}
	end

	local numeral = faceLabel(strip, "Numeral", FACE.Headline, 17, COLOR.TextDim)
	numeral.AnchorPoint = Vector2.new(1, 0.5)
	numeral.TextXAlignment = Enum.TextXAlignment.Right
	numeral.Text = "0"
	local numeralScale = Instance.new("UIScale")
	numeralScale.Parent = numeral

	-- Flush on the card's bottom edge, so it reads as the file filling up.
	local track = Widgets.frame(strip, "Share", COLOR.Background, 0.4)
	track.AnchorPoint = Vector2.new(0, 1)
	track.Position = UDim2.fromScale(0, 1)
	track.Size = UDim2.new(1, 0, 0, BOARD.ShareBar)
	local fill = Widgets.frame(track, "Fill", COLOR.BorderBright, 0)
	fill.Size = UDim2.fromScale(0, 1)

	--[[ Focus: eight Accent bars in the corners, hidden at rest. Built here,
	     not with Widgets.brackets, which lifts them over everything: these
	     draw under the stamps and the deal's cover. ]]
	local brackets = {}
	for _, corner in CORNERS do
		local x, y = corner[1], corner[2]
		for _, size in
			{ Vector2.new(BRACKET.Length, BRACKET.Thickness), Vector2.new(BRACKET.Thickness, BRACKET.Length) }
		do
			local bar = Widgets.frame(face, "Bracket", COLOR.Accent, 0)
			bar.AnchorPoint = Vector2.new(x, y)
			bar.Position = UDim2.fromScale(x, y)
			bar.Size = UDim2.fromOffset(size.X, size.Y)
			bar.Visible = false
			table.insert(brackets, {
				frame = bar,
				x = x,
				y = y,
				inX = if x < 0.5 then 1 else -1,
				inY = if y < 0.5 then 1 else -1,
			})
		end
	end

	local stamp, stampStroke, yoursScale, yours =
		newStamp(face, "YourPick", BOARD.StampTilt, COLOR.Accent, "YOUR PICK", BOARD.StampSize)
	local nextStamp, _, nextStampScale =
		newStamp(face, "Next", BOARD.NextStampTilt, COLOR.AccentBright, "NEXT", BOARD.NextStampSize)

	local tab = Widgets.frame(face, "Keycap", COLOR.PanelRaised, 0)
	tab.AnchorPoint = Vector2.new(0, 0.5)
	tab.Visible = false
	Widgets.stroke(tab, COLOR.Border, 1)
	local digit = faceLabel(tab, "Digit", FACE.Typed, TEXT.Small, COLOR.TextDim)
	digit.Size = UDim2.fromScale(1, 1)
	digit.TextXAlignment = Enum.TextXAlignment.Center

	-- Last on the face: opaque until the card is dealt.
	local cover = Widgets.frame(face, "Cover", COLOR.Background, 0)
	cover.Size = UDim2.fromScale(1, 1)

	--[[ Over everything, never clipped and never rotated: GamepadFocus's
	     highlight (Widgets.button styles it for the pad) hangs a few pixels
	     outside it. ]]
	local hit = Widgets.button(frame, "Hit")
	hit.Size = UDim2.fromScale(1, 1)
	hit.ZIndex = 4

	local card: CaseFile = {
		id = "",
		frame = frame,
		name = name,
		yours = yours,
		scale = scale,
		yoursScale = yoursScale,
		picture = nil,
		push = nil,
		nextStamp = nextStamp,
		nextStampScale = nextStampScale,
		stampStroke = stampStroke,
		hit = hit,

		pool = index,
		face = face,
		edge = edge,
		clip = clip,
		photo = photo,
		photoPush = push,
		image = "",
		tapes = tapes,
		played = played,
		strip = strip,
		nameBounds = nameBounds,
		objective = objective,
		marks = marks,
		numeral = numeral,
		numeralPunch = UiMotion.Punch.new(numeralScale),
		track = track,
		fill = fill,
		brackets = brackets,
		stamp = stamp,
		stampPunch = UiMotion.Punch.new(yoursScale),
		tab = tab,
		digit = digit,
		cover = cover,

		-- State, and what is on screen, so nothing is written twice.
		scheme = "Desktop",
		focused = false,
		mine = false,
		resolved = false,
		winner = false,
		count = 0,
		tallyMine = false,
		tallyRoom = true,
		striking = 0,
		share = 0,
		shareTarget = 0,
		lift = 0,
		tintIndex = 1,
		dealing = false,
		dealT = 0,
		dealtHalf = false,
		snapping = false,
		snapT = 0,
		bracketInset = -1,
		bracketsShown = false,
		riseShown = 0,
		coverShown = 0,
		tabShown = false,
		edgeColor = COLOR.Border,
		edgeThickness = 2,
		numeralColor = COLOR.TextDim,
		fillColor = COLOR.BorderBright,
	}
	return card
end

--[[ "3 OF 8 STAMPS": how far somebody's own mission sheet of this map is (SheetConfig), or nil where there is none to
     tell of: another mode than the two they are for, or the server has not said yet. ]]
local function sheetLine(id: string, mode: string): string?
	local progression = Registry.find("ProgressionController")
	if
		not SheetConfig.Enabled
		or not SheetConfig.isMap(id)
		or not progression
		or typeof(progression.getSheets) ~= "function"
		or not progression:isReady()
	then
		return nil
	end
	local count, forMode = 0, mode == ""
	local sheet = progression:getSheets()[id] or {}
	for _, stamp in SheetConfig.Stamps do
		count += if sheet[stamp.id] then 1 else 0
		forMode = forMode or stamp.mode == mode
	end
	return if forMode then string.format("%d OF %d STAMPS", count, #SheetConfig.Stamps) else nil
end

--[[
	Puts a vote's map on the shell: `option` is the server's (id, displayName,
	image), `index` its place on the board (the number key), `played` whether
	it is the map just played, and `mode` the mode it is being voted for (""
	where nobody knows). Everything goes back to rest here,
	including what UI/VoteWinner moved during the last vote's result: the
	photo's tint, push and position, and the stamp's words and colour.
]]
function VoteCaseFile.fill(card: CaseFile, option: any, index: number, played: boolean, mode: string)
	local id = tostring(option.id or "")
	local lines = MapDossier.map(id, mode)
	local displayName = if typeof(option.displayName) == "string" and option.displayName ~= ""
		then option.displayName
		elseif lines then lines.name
		else string.upper(id)

	card.id = id
	card.name.Text = displayName
	card.digit.Text = if index >= 1 and index <= 9 then tostring(index) else ""
	card.played.Visible = played
	local objective = if lines then lines.strip or "" else ""
	card.objective.Text = objective
	card.objectiveText = objective
	card.sheetText = sheetLine(id, mode)

	--[[ The server's copy of MapConfig's picture, or the client's own: the
	     user's card picture either way, never an id typed here. ]]
	local image = if typeof(option.image) == "string" and option.image ~= ""
		then option.image
		elseif lines and lines.image then lines.image
		else ""
	card.image = image
	local photo = card.photo :: ImageLabel
	if image ~= "" then
		ImageCheck.verify(image, string.format("the %s map card", displayName))
		photo.Image = image
		card.picture = photo
		card.push = card.photoPush
	else
		photo.Image = ""
		card.picture = nil
		card.push = nil
	end

	-- What VoteWinner's result moved, back at rest. Written outright: its caches are not ours.
	photo.ImageColor3 = BOARD.PhotoRest
	photo.Position = UDim2.fromScale(0.5, 0.5)
	card.photoPush.Scale = 1
	card.tintIndex = 1
	card.lift = 0
	card.yours.Text = "YOUR PICK"
	card.yours.TextColor3 = COLOR.Accent
	local stroke = card.stampStroke :: UIStroke
	stroke.Color = COLOR.Accent
	card.yoursScale.Scale = 1
	card.stampPunch = UiMotion.Punch.new(card.yoursScale)
	card.stamp.Visible = false
	local nextStamp = card.nextStamp :: Frame
	nextStamp.Visible = false
	card.name.TextColor3 = COLOR.TextPrimary

	card.resolved = false
	card.winner = false
	card.mine = false
	card.focused = false
	card.snapping = false
	showBrackets(card, false)
	paintStroke(card)

	-- An empty tally, and the share bar at zero.
	card.count = 0
	card.tallyMine = false
	card.numeral.Text = "0"
	card.numeralPunch:settle()
	for _, mark in card.marks do
		mark.strikeT = -1
		if mark.visible then
			mark.visible = false
			mark.frame.Visible = false
		end
	end
	card.striking = 0
	card.share = 0
	card.shareTarget = 0
	card.fill.Size = UDim2.fromScale(0, 1)
	VoteCaseFile.setTally(card, 0, 0, false)

	-- Covered until it is dealt.
	card.dealing = false
	card.dealtHalf = false
	card.cover.Visible = true
	setCover(card, 0)
	setRise(card, 0)
	refreshTab(card)
	card.frame.Visible = true
end

--[[
	Lays the shell out in its cell: `cell` and `metrics` are VoteBoardLayout's
	(reference px, the cell the card's own size), `compact` the board's. Run on
	every relayout.
]]
function VoteCaseFile.place(card: CaseFile, cell: any, metrics: any, compact: boolean)
	local w, h = metrics.w, metrics.h
	local border, strip = metrics.border, metrics.strip
	local photoW, photoH = metrics.photoW, metrics.photoH

	card.frame.Position = UDim2.fromOffset(cell.x + cell.w / 2, cell.y + cell.h / 2)
	card.frame.Size = UDim2.fromOffset(cell.w, cell.h)
	card.clip.Position = UDim2.fromOffset(border, border)
	card.clip.Size = UDim2.fromOffset(photoW, photoH)
	card.tapes[1].Position = UDim2.fromOffset(border, border)
	card.tapes[2].Position = UDim2.fromOffset(border + photoW, border)
	card.played.Position = UDim2.fromOffset(border + photoW - PLAYED_INSET, border + PLAYED_INSET)

	-- The strip: the name on the left, the numeral on the right, the marks between.
	card.strip.Position = UDim2.fromOffset(0, border + photoH)
	card.strip.Size = UDim2.fromOffset(w, strip)
	local content = strip - BOARD.ShareBar
	local numeralSize = math.clamp(0.4 * strip, 17, 44)
	local numeralWidth = math.ceil(numeralSize * NUMERAL_EMS)
	card.numeral.TextSize = numeralSize
	card.numeral.Position = UDim2.fromOffset(w - border, content / 2)
	card.numeral.Size = UDim2.fromOffset(numeralWidth, numeralSize + 4)

	local markHeight = math.clamp(0.36 * strip, 14, 30)
	local tallyLeft = w - border - numeralWidth - TALLY_SPACE - TALLY_WIDTH
	local nameRight = tallyLeft - TALLY_SPACE
	local room = nameRight - border >= NAME_ROOM_MIN
	if not room then
		nameRight = w - border - numeralWidth - TALLY_SPACE
	end
	local baseline = content / 2 + markHeight / 2
	local pitch = BOARD.TallyWidth + BOARD.TallyGap
	for _, mark in card.marks do
		local frame = mark.frame
		if mark.slot == 5 then
			--[[ The slash, across the middle of the four: long enough at its
			     angle to overshoot the group by SlashOver either side. ]]
			local length = (GROUP_WIDTH + 2 * OUTBREAK.SlashOver)
				/ math.sin(math.rad(math.abs(frame.Rotation)))
			frame.Position = UDim2.fromOffset(tallyLeft + GROUP_WIDTH / 2, baseline - markHeight / 2)
			frame.Size = UDim2.fromOffset(BOARD.TallyWidth, length)
		else
			local x = if mark.slot < 5
				then (mark.slot - 1) * pitch
				else GROUP_WIDTH + TALLY_GROUP_GAP + (mark.slot - 6) * pitch
			frame.Position = UDim2.fromOffset(tallyLeft + x + BOARD.TallyWidth / 2, baseline)
			frame.Size = UDim2.fromOffset(BOARD.TallyWidth, markHeight * mark.share)
		end
	end

	local showObjective = strip >= BOARD.ObjectiveAt and not compact
	local padY = if compact then 2 else 4
	local nameHeight = content - 2 * padY - (if showObjective then OBJECTIVE_ROW else 0)
	local nameWidth = math.max(nameRight - border, 0)
	card.name.Position = UDim2.fromOffset(border, padY)
	card.name.Size = UDim2.fromOffset(nameWidth, math.max(nameHeight, 0))
	card.nameBounds.MaxTextSize = if compact then BOARD.NameMaxCompact else BOARD.NameMax
	card.objective.Position = UDim2.fromOffset(border, padY + nameHeight)
	card.objective.Size = UDim2.fromOffset(nameWidth, OBJECTIVE_ROW)
	card.objective.Visible = showObjective and card.objectiveText ~= nil and card.objectiveText ~= ""
	-- The mission sheet beside the objective, only where both can be read whole.
	if card.sheetText and card.objective.Visible then
		local both = card.objectiveText .. "  ·  " .. card.sheetText
		-- (A Font cannot be measured at once, an Enum.Font can: the same letters, with a tenth for a heavier cut.)
		local fits = ShopTag.width(both, BOARD.ObjectiveSize, FONT.Body) * 1.1 <= nameWidth
		card.objective.Text = if fits then both else card.objectiveText
	end

	--[[ YOUR PICK across the seam between the photo and the strip, right of
	     centre; NEXT in the middle of the photo. ]]
	local stampWidth = math.min(BOARD.StampWidth, 0.7 * (w - 2 * border))
	card.stamp.Position = UDim2.fromOffset(0.6 * w, border + photoH)
	card.stamp.Size = UDim2.fromOffset(stampWidth, stampWidth * BOARD.StampHeight / BOARD.StampWidth)
	local nextWidth = 0.36 * photoW
	local nextStamp = card.nextStamp :: Frame
	nextStamp.Position = UDim2.fromOffset(border + photoW / 2, border + photoH / 2)
	nextStamp.Size = UDim2.fromOffset(nextWidth, nextWidth * NEXT_ASPECT)

	--[[ The keycap tab straddles the top edge just right of the left tape: at
	     the photo's corner it is opaque and drawn later, and covered half the
	     tape and the focus bracket's top bar. ]]
	local tabHeight = math.clamp(BOARD.TabFrac * h, BOARD.TabHeightMin, BOARD.TabHeightMax)
	card.tab.Position = UDim2.fromOffset(border + BOARD.TapeWidth / 2 + 4, 0)
	card.tab.Size = UDim2.fromOffset(BOARD.TabWidth, tabHeight)

	if card.tallyRoom ~= room then
		card.tallyRoom = room
		VoteCaseFile.setTally(card, card.count, card.shareTarget, card.tallyMine)
	end
end

--[[ "Desktop", "Touch" or "Gamepad": the keycap tab is only for a keyboard. ]]
function VoteCaseFile.setScheme(card: CaseFile, scheme: string)
	card.scheme = scheme
	refreshTab(card)
end

--[[
	The file's votes: `count` marks (the numeral says it too), `share` of all
	the votes cast for the bar, and whether the player's own vote is one of
	them, which colours the marks and the bar. A mark that appears strikes on;
	the numeral punches when the count rises. Writes only Visible and colour:
	the strikes and the bar's chase are step's.
]]
function VoteCaseFile.setTally(card: CaseFile, count: number, share: number, mine: boolean)
	local votes = math.max(math.floor(count), 0)
	local color = if mine then COLOR.Accent else COLOR.BorderBright
	card.tallyMine = mine
	for _, mark in card.marks do
		local visible = card.tallyRoom and mark.slot <= votes
		if mark.visible ~= visible then
			mark.visible = visible
			mark.frame.Visible = visible
			if visible then
				if mark.strikeT < 0 then
					card.striking += 1
				end
				mark.strikeT = 0
			elseif mark.strikeT >= 0 then
				mark.strikeT = -1
				card.striking -= 1
			end
		end
		if mark.color ~= color then
			mark.color = color
			mark.frame.BackgroundColor3 = color
		end
	end

	if votes ~= card.count then
		local rose = votes > card.count
		card.count = votes
		card.numeral.Text = tostring(votes)
		if rose then
			card.numeralPunch:kick(BOARD.TallyPunch)
		end
	end
	local numeralColor = if mine then COLOR.Accent elseif votes > 0 then COLOR.TextPrimary else COLOR.TextDim
	if card.numeralColor ~= numeralColor then
		card.numeralColor = numeralColor
		card.numeral.TextColor3 = numeralColor
	end

	card.shareTarget = math.clamp(share, 0, 1)
	local fillColor = if mine then COLOR.Accent else COLOR.BorderBright
	if card.fillColor ~= fillColor then
		card.fillColor = fillColor
		card.fill.BackgroundColor3 = fillColor
	end
end

--[[ Mouse over it, the pad on it, or a finger down on it (the vote's
     MenuFeel decides which). The edge brightens, the brackets snap out from
     the middle to the corners and the photo lifts toward white. Nothing after
     the result: input is over, and the tint is VoteWinner's. ]]
function VoteCaseFile.setFocus(card: CaseFile, on: boolean)
	if card.focused == on then
		return
	end
	card.focused = on
	if card.resolved then
		return
	end
	if on then
		showBrackets(card, true)
		if UiMotion.isReduced() then
			card.snapping = false
			placeBrackets(card, 0)
		else
			card.snapping = true
			card.snapT = 0
			placeBrackets(card, BRACKET_INSET)
		end
	else
		card.snapping = false
		showBrackets(card, false)
	end
	paintStroke(card)
end

--[[ The player's own pick: YOUR PICK slams onto the seam and the edge goes
     Accent. MapVoteController plays UI.Stamp; this is the picture of it. ]]
function VoteCaseFile.setMine(card: CaseFile, mine: boolean)
	if card.mine == mine or card.resolved then
		return
	end
	card.mine = mine
	card.stamp.Visible = mine
	if mine then
		card.stampPunch:kick(BOARD.StampPunch, BOARD.StampTime)
	else
		card.stampPunch:settle()
	end
	paintStroke(card)
end

--[[ Deals the card in `delay` seconds from now: the cover lifts over DealTime
     while the face rises DealFrom into place. The hit button is live from now:
     a player who knows where they are going can vote before the card lands. ]]
function VoteCaseFile.deal(card: CaseFile, delay: number)
	card.dealing = true
	card.dealT = -math.max(delay, 0)
	card.dealtHalf = false
	card.cover.Visible = true
	setCover(card, 0)
	setRise(card, if UiMotion.isReduced() then 0 else BOARD.DealFrom)
	refreshTab(card)
end

--[[ The result. This module lets go of the photo's tint and the stamp's
     punch here (UI/VoteWinner owns them from its first beat); the winner's
     edge and name go AccentBright, and focus stops showing. ]]
function VoteCaseFile.resolve(card: CaseFile, winner: boolean)
	card.resolved = true
	card.winner = winner
	card.stampPunch:settle()
	card.snapping = false
	showBrackets(card, false)
	paintStroke(card)
	card.name.TextColor3 = if winner then COLOR.AccentBright else COLOR.TextPrimary
end

--[[ One frame, from the vote's RenderStepped: the deal, the bracket snap, the
     focus lift, the punches, the marks' strikes and the share bar's chase.
     A card at rest writes nothing. ]]
function VoteCaseFile.step(card: CaseFile, dt: number)
	local reduced = UiMotion.isReduced()

	if card.dealing then
		card.dealT += dt
		if card.dealT >= 0 then
			local a = alpha(card.dealT, if reduced then FEEL.ReducedFade else BOARD.DealTime)
			setCover(card, a)
			setRise(card, if reduced then 0 else BOARD.DealFrom * (1 - ease.outQuad(a)))
			if a >= 0.5 and not card.dealtHalf then
				card.dealtHalf = true
				refreshTab(card)
			end
			if a >= 1 then
				card.dealing = false
				card.cover.Visible = false
			end
		end
	end

	if card.snapping then
		card.snapT += dt
		local a = if reduced then 1 else alpha(card.snapT, BOARD.FocusTime)
		placeBrackets(card, BRACKET_INSET * (1 - ease.outCubic(a)))
		if a >= 1 then
			card.snapping = false
		end
	end

	if not card.resolved then
		local target = if card.focused then 1 else 0
		if card.lift ~= target then
			if reduced then
				card.lift = target
			else
				local delta = dt / BOARD.FocusTime
				card.lift = if card.lift < target
					then math.min(card.lift + delta, target)
					else math.max(card.lift - delta, target)
			end
			if card.picture then
				setTint(card, math.floor(card.lift * TINT_STEPS + 0.5) + 1)
			end
		end
		card.stampPunch:step(dt)
	end
	card.numeralPunch:step(dt)

	if card.striking > 0 then
		for _, mark in card.marks do
			if mark.strikeT >= 0 then
				mark.strikeT += dt
				local lit, done = 1, true
				if not reduced then
					lit, done = UiMotion.strikeAt(mark.strikeT, FEEL.StrikeFast)
				end
				local transparency = 1 - lit
				if mark.shown ~= transparency then
					mark.shown = transparency
					mark.frame.BackgroundTransparency = transparency
				end
				if done then
					mark.strikeT = -1
					card.striking -= 1
				end
			end
		end
	end

	local gap = card.shareTarget - card.share
	if math.abs(gap) > SHARE_EPSILON then
		card.share += gap * math.min(dt * BAR_CHASE, 1)
		if math.abs(card.shareTarget - card.share) <= SHARE_EPSILON then
			card.share = card.shareTarget
		end
		card.fill.Size = UDim2.fromScale(card.share, 1)
	elseif card.share ~= card.shareTarget then
		card.share = card.shareTarget
		card.fill.Size = UDim2.fromScale(card.share, 1)
	end
end

--[[ Back in the pool: hidden, its NEXT stamp down, focus off, and its id
     forgotten so a stale shell can never answer for a map. ]]
function VoteCaseFile.reset(card: CaseFile)
	card.frame.Visible = false
	local nextStamp = card.nextStamp :: Frame
	nextStamp.Visible = false
	card.id = ""
	card.focused = false
	card.snapping = false
	card.dealing = false
	showBrackets(card, false)
end

return VoteCaseFile
