--!strict
--[[
	DifficultyCard — one of the four sheets on HOW HARD IS TONIGHT? (UI/DifficultyPage).

		local card = DifficultyCard.new(holder, HardnessConfig.List[1], 1)   -- once, hidden
		DifficultyCard.place(card, rect, metrics)
		DifficultyCard.deal(card, 0.06)
		DifficultyCard.setVoters(card, voters)
		DifficultyCard.step(card, dt)                -- from the page's one loop

	── WHAT IT IS ──────────────────────────────────────────────────────────────
	A sheet of old paper that something with claws has been at: once on EASY, four times on
	DEVIL. That is how hard it is, seen from across a room and before a word is read. Under
	the tears stand its name, its line and, where it is not MEDIUM's, what it pays; at the
	foot the faces of whoever voted for it.

	All of it is Frames and gradients. A tear is a row of short pieces along a bent line,
	wide where the claw went in and thin where it came out, each a hair off its neighbour,
	because paper does not tear straight. Every piece is three: the shadow the paper throws
	on one side of the hole, the raw edge on the other, and the hole. On the last sheet a
	fourth lies in the hole and glows, and a soft light round the tear is on the paper.

	── WHY NOTHING IS CUT OFF ──────────────────────────────────────────────────
	Roblox does not clip what is rotated, so a tear or a bite that runs over the edge of the
	paper is really drawn on whatever is behind the sheet. That is why the holes have the
	page's own ground for their color: out there they are not seen, and the edge looks bitten.

	── WHERE THE CHANCE IN IT COMES FROM ───────────────────────────────────────
	A generator with a fixed seed for each sheet, asked again at every layout. So a sheet is
	torn the same way on every screen, for everybody, at every size, and never moves.

	── WHO WRITES WHAT ─────────────────────────────────────────────────────────
	This writes everything inside a card. The page says where it is, who voted, what has the
	focus and who won. The button is never scaled or moved: what moves is the face on it.

	── REDUCE MOTION ───────────────────────────────────────────────────────────
	No fall, no ripping, no slam, no jolt and no breathing in the embers: a cover fades and
	the sheet is there, torn. Focus is a color, and the losers still go dark, because that is
	the answer.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local HardnessConfig = require(Shared.Config.HardnessConfig)
local UITheme = require(Shared.Config.UITheme)

local HardnessWord = require(script.Parent.HardnessWord)
local PartyFace = require(script.Parent.PartyFace)
local TouchLayout = require(script.Parent.TouchLayout)
local UiMotion = require(script.Parent.UiMotion)
local Widgets = require(script.Parent.Widgets)

local BOARD = UITheme.VoteBoard
local COLOR = UITheme.Color
local FACE = UITheme.Face
local FEEL = UITheme.Feel
local FONT = UITheme.Font
local LOOK = UITheme.Difficulty
local TEXT = UITheme.TextSize

local alpha = UiMotion.alpha
local ease = UiMotion.ease
local lerp = UiMotion.lerp

-- The ground of the page, which is what is behind the paper.
local HOLE = COLOR.Background

-- How many pieces one claw's tear is made of, and how many sheets of light lie over one another round it.
local PIECES = 17
local HALOS = 6
-- How far a tear leans off the upright, and how far it bends on its way down, as a share of its length.
local LEAN = 17
local BEND = 0.045
-- The paper stands this far in from the button round it, so its bites have ground to be drawn on.
local MARGIN = 5
-- And the picture this far down from the top of it, under the tape.
local TOP = 14
-- How often the embers are written again, a second.
local BREATHS = 10

export type Voter = { userId: number, name: string, mine: boolean }

--[[ The sizes of the words, the same on all four: how tall each row is comes from whichever sheet
     needs the most, so that four names stand on one line and the eye can go across. ]]
export type Metrics = {
	pad: number,
	name: number,
	line: number,
	lineRows: number,
	pay: number,
	payRows: number,
	face: number,
	compact: boolean,
}

type Piece = { shadow: Frame, lip: Frame, hole: Frame, core: Frame? }
type Claw = { pieces: { Piece }, halos: { Frame }, shown: number }
type Bite = { frame: Frame, along: number, side: number, size: number, long: number, turn: number }

export type Card = {
	id: string,
	hardness: HardnessConfig.Hardness,
	-- The button, where the page put it.
	hit: TextButton,
	frame: Frame,
	[string]: any,
}

local DifficultyCard = {}

-- ── small helpers ───────────────────────────────────────────────────────────

local function faceLabel(parent: Instance, name: string, face: Font, size: number, color: Color3): TextLabel
	local label = Widgets.label(parent, name, FONT.Body, size, color)
	label.FontFace = face
	return label
end

local function sheetOf(hardness: HardnessConfig.Hardness): any
	return LOOK.Sheets[math.clamp(hardness.marks, 1, #LOOK.Sheets)]
end

-- A dark that has come in from one edge of the paper.
local function burn(
	parent: Frame,
	from: number,
	rotation: number,
	size: UDim2,
	position: UDim2,
	anchor: Vector2
)
	local edge = Widgets.frame(parent, "Burn", Color3.new(), 0)
	edge.AnchorPoint = anchor
	edge.Position = position
	edge.Size = size
	local fade = Instance.new("UIGradient")
	fade.Rotation = rotation
	fade.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, from),
		NumberSequenceKeypoint.new(0.35, lerp(from, 1, 0.55)),
		NumberSequenceKeypoint.new(1, 1),
	})
	fade.Parent = edge
end

--[[ The line a claw went down, as a point and a width for a share of the way. It goes in with a
     point, is widest well up and runs out thin. On the last sheet it came from over the top: there
     the paper is open from its edge down, and hangs in strips. ]]
local function tearAt(claw: number, marks: number, t: number, box: any): (number, number, number)
	local sheet = box.sheet
	local off = claw - (marks + 1) / 2
	-- The fingers in the middle are the longest, and reach furthest down.
	local reach = 1 - 0.12 * math.abs(off)
	local lean = math.rad(LEAN)
	local across = math.min(box.w * 0.25, box.w * 0.7 / math.max(marks, 1))
	local length = sheet.Length * box.h * reach
	local start = if sheet.Open
		then -box.over
		else (box.h - length * math.cos(lean)) * 0.42 + 0.03 * box.h * off
	if sheet.Open then
		length = (box.h * sheet.Length * reach + box.over) / math.cos(lean)
	end
	-- In the middle of the picture where it is half way down.
	local x = box.w * (if sheet.Open then 0.465 else 0.5)
		+ off * across
		+ (0.5 - t) * length * math.sin(lean) * 0.8
	x += math.sin(t * math.pi) * length * BEND
	local y = start + t * length * math.cos(lean)
	local wide = sheet.Width * box.scale * (1 - 0.1 * math.abs(off))
	local shape = if sheet.Open
		then (1 - t) ^ 0.7 * (0.75 + 0.25 * math.sin(math.pi * math.min(t * 2, 1)))
		else math.min((t / 0.3) ^ 0.8, 1) * math.min(((1 - t) / 0.7) ^ 0.85, 1)
	return x, y, wide * shape
end

-- ── the API ─────────────────────────────────────────────────────────────────

--[[ How the words on the sheets are set where one of them is `w` by `h`: worked out once for all
     four, by whichever has the most to say. ]]
function DifficultyCard.metrics(w: number, h: number, compact: boolean): Metrics
	local pad = math.floor(math.clamp(w * 0.07, 14, 22))
	local inner = w - 2 * (MARGIN + pad)
	local longest = 1
	for _, hardness in HardnessConfig.List do
		longest = math.max(longest, TouchLayout.textWidth(hardness.name, 100, FONT.Stencil) / 100)
	end
	-- Low and wide, as two by two on a phone held upright: the picture needs the height.
	local flat = h < w * 1.45
	local name = math.floor(math.clamp(inner / longest, 24, if flat then 42 elseif compact then 46 else 64))
	local line = if flat then 16 elseif w >= 280 then 19 else TEXT.Body
	local pay = if w >= 280 then 18 elseif compact then 15 else 16
	local lineRows, payRows = 1, 0
	for _, hardness in HardnessConfig.List do
		lineRows = math.max(lineRows, TouchLayout.textRows(hardness.line, line, FONT.Body, inner - 4))
		local pays = HardnessWord.pays(hardness)
		if pays ~= "" then
			-- The medium weight sets a little wider than the regular one that can be measured.
			local whole = TouchLayout.textWidth(pays, pay, FONT.Heading) * 1.06 <= inner
			payRows = math.max(payRows, if whole then 1 else 2)
		end
	end
	return {
		pad = pad,
		name = name,
		line = line,
		lineRows = lineRows,
		pay = pay,
		payRows = payRows,
		face = math.floor(math.clamp(math.min(h * 0.1, inner * 0.2), 30, 46)),
		compact = compact,
	}
end

function DifficultyCard.new(parent: GuiObject, hardness: HardnessConfig.Hardness, index: number): Card
	local sheet = sheetOf(hardness)
	local marks = math.clamp(hardness.marks, 1, #LOOK.Sheets)

	local frame = Widgets.frame(parent, hardness.id, COLOR.Background, 1)
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Visible = false

	-- What falls, is scaled and is jolted. The button over it is not.
	local face = Widgets.frame(frame, "Face", COLOR.Background, 1)
	face.AnchorPoint = Vector2.new(0.5, 0.5)
	face.Position = UDim2.fromScale(0.5, 0.5)
	face.Size = UDim2.fromScale(1, 1)
	local scale = Instance.new("UIScale")
	scale.Parent = face

	local paper = Widgets.frame(face, "Paper", Color3.new(1, 1, 1), 0)
	paper.Position = UDim2.fromOffset(MARGIN, MARGIN)
	paper.Size = UDim2.new(1, -2 * MARGIN, 1, -2 * MARGIN)
	local tone = Instance.new("UIGradient")
	tone.Rotation = 78
	tone.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, sheet.Paper),
		ColorSequenceKeypoint.new(0.45, sheet.Paper:Lerp(sheet.Shade, 0.3)),
		ColorSequenceKeypoint.new(1, sheet.Shade),
	})
	tone.Parent = paper

	-- Folded twice, once: a crease is a dark line with a light one beside it.
	for _, fold in { { 0, 0.52, 1, 0 }, { 0.5, 0, 0, 1 } } do
		local level = fold[3] == 1
		for side = 0, 1 do
			local crease = Widgets.frame(
				paper,
				"Fold",
				if side == 0 then Color3.new() else sheet.Lip,
				(if side == 0 then 0.82 else 0.8) + (if level then 0 else 0.08)
			)
			crease.Position =
				UDim2.new(fold[1], if level then 0 else side, fold[2], if level then side else 0)
			crease.Size = UDim2.new(fold[3], if level then 0 else 1, fold[4], if level then 1 else 0)
		end
	end
	local across, down = UDim2.new(1, 0, 0.3, 1), UDim2.new(0.24, 1, 1, 0)
	burn(paper, sheet.Burn, 90, across, UDim2.fromScale(0, 0), Vector2.zero)
	burn(paper, sheet.Burn, 270, across, UDim2.fromScale(0, 1), Vector2.new(0, 1))
	burn(paper, sheet.Burn, 0, down, UDim2.fromScale(0, 0), Vector2.zero)
	burn(paper, sheet.Burn, 180, down, UDim2.fromScale(1, 0), Vector2.new(1, 0))

	-- A lamp on it, for the one that has the focus.
	local lit = Widgets.frame(paper, "Lit", sheet.Lip, 1)
	lit.Size = UDim2.fromScale(1, 1)

	local glows = marks == #LOOK.Sheets
	local torn = Widgets.frame(paper, "Torn", COLOR.Background, 1)
	local claws: { Claw } = {}
	for claw = 1, marks do
		local halos = {}
		if glows then
			for part = 1, HALOS do
				local halo = Widgets.frame(torn, "Halo", LOOK.EmberHalo, 0)
				halo.AnchorPoint = Vector2.new(0.5, 0.5)
				halo.ZIndex = 1
				-- Gone at both ends. The falling off to the sides is one narrower than the other.
				local soft = Instance.new("UIGradient")
				soft.Rotation = 90
				soft.Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0.94),
					NumberSequenceKeypoint.new(0.35, 0.915),
					NumberSequenceKeypoint.new(1, 1),
				})
				soft.Parent = halo
				Widgets.round(halo)
				halos[part] = halo
			end
		end
		local pieces: { Piece } = {}
		for part = 1, PIECES do
			local function piece(name: string, color: Color3, transparency: number, layer: number): Frame
				local made = Widgets.frame(torn, name, color, transparency)
				made.AnchorPoint = Vector2.new(0.5, 0.5)
				made.ZIndex = layer
				return made
			end
			local core: Frame? = nil
			if glows then
				local hot = (part - 1) / (PIECES - 1)
				core = piece("Ember", LOOK.EmberHot:Lerp(LOOK.EmberCold, hot ^ 0.8), 0, 5)
			end
			pieces[part] = {
				shadow = piece("Shadow", sheet.Shade:Lerp(Color3.new(), 0.38), 0, 2),
				lip = piece("Lip", sheet.Lip, 0, 3),
				hole = piece("Hole", HOLE, 0, 4),
				core = core,
			}
		end
		claws[claw] = { pieces = pieces, halos = halos, shown = PIECES }
	end

	--[[ The bites out of the edges, and the longer rips that go in from them on the worse sheets.
	     Where along which edge is the seed's; the size is the sheet's. ]]
	local chance = Random.new(7400 + marks * 13)
	local bites: { Bite } = {}
	for number = 1, sheet.Bites do
		local bite = Widgets.frame(paper, "Bite", HOLE, 0)
		bite.AnchorPoint = Vector2.new(0.5, 0.5)
		bite.ZIndex = 2
		-- The foot of a sheet is what hangs loose, so more of them are down there.
		local side = if number % 5 < 2 then 3 else 1 + number % 4
		bites[number] = {
			frame = bite,
			side = side,
			along = chance:NextNumber(0.03, 0.97),
			size = chance:NextNumber(0.5, 1.2),
			long = chance:NextNumber(0.75, 2.1),
			turn = 45 + chance:NextNumber(-24, 24),
		}
	end

	local tape = Widgets.frame(face, "Tape", LOOK.Tape, LOOK.TapeTransparency)
	tape.AnchorPoint = Vector2.new(0.5, 0.5)
	tape.Position = UDim2.new(0.5, 0, 0, MARGIN)
	tape.Rotation = if index % 2 == 0 then 2.5 else -3
	tape.ZIndex = 2

	local words = Widgets.frame(face, "Words", COLOR.Background, 1)
	words.Size = UDim2.fromScale(1, 1)
	words.ZIndex = 3
	local name = faceLabel(words, "Name", FACE.Typed, 40, sheet.Ink)
	name.TextXAlignment = Enum.TextXAlignment.Center
	name.Text = hardness.name
	local rule = Widgets.frame(words, "Rule", sheet.Ink, 0.45)
	local line = faceLabel(words, "Line", FACE.Credit, TEXT.Body, sheet.Quiet)
	line.TextXAlignment = Enum.TextXAlignment.Center
	line.TextWrapped = true
	line.Text = hardness.line
	local pays = HardnessWord.pays(hardness)
	local pay = faceLabel(words, "Pays", FACE.Label, TEXT.Small, sheet.Ink)
	pay.TextXAlignment = Enum.TextXAlignment.Center
	pay.TextWrapped = true
	pay.Text = pays

	local crowd = Widgets.frame(words, "Voters", COLOR.Background, 1)
	local count = faceLabel(crowd, "Count", FACE.Label, TEXT.Body, sheet.Ink)
	count.AnchorPoint = Vector2.new(0, 0.5)
	count.TextTruncate = Enum.TextTruncate.AtEnd

	-- The number key, for a keyboard.
	local tab = Widgets.frame(face, "Keycap", COLOR.PanelRaised, 0)
	tab.AnchorPoint = Vector2.new(0.5, 0.5)
	tab.Position = UDim2.new(1, -MARGIN - 16, 0, MARGIN)
	tab.Size = UDim2.fromOffset(BOARD.TabWidth, BOARD.TabHeightMax)
	tab.ZIndex = 4
	tab.Visible = false
	Widgets.stroke(tab, COLOR.Border, 1)
	local digit = faceLabel(tab, "Digit", FACE.Typed, TEXT.Small, COLOR.TextSecondary)
	digit.Size = UDim2.fromScale(1, 1)
	digit.TextXAlignment = Enum.TextXAlignment.Center
	digit.Text = tostring(index)

	--[[ The stamp: YOUR PICK, and TONIGHT on the one that won. On a dark plate of its own,
	     because the four papers go from pale to black and one ink cannot be read on them all. ]]
	local stamp = Widgets.frame(face, "Stamp", COLOR.Background, 0.08)
	stamp.AnchorPoint = Vector2.new(0.5, 0.5)
	stamp.ZIndex = 5
	stamp.Rotation = BOARD.StampTilt
	stamp.Visible = false
	local stampEdge = Widgets.stroke(stamp, COLOR.Accent, 3)
	local stampScale = Instance.new("UIScale")
	stampScale.Parent = stamp
	local stampWord = faceLabel(stamp, "Word", FACE.Typed, TEXT.Large, COLOR.AccentBright)
	stampWord.Size = UDim2.fromScale(1, 1)
	stampWord.TextXAlignment = Enum.TextXAlignment.Center

	-- The dark a sheet goes into when another has won, and what covers it until it is dealt.
	local dark = Widgets.frame(face, "Dark", COLOR.Background, 1)
	dark.Position = UDim2.fromOffset(-14, -14)
	dark.Size = UDim2.new(1, 28, 1, 28)
	dark.ZIndex = 6
	dark.Visible = false

	-- Over the bites, or they would eat it.
	local border = Widgets.frame(face, "Border", COLOR.Background, 1)
	border.Size = UDim2.fromScale(1, 1)
	border.ZIndex = 7
	local edge = Widgets.stroke(border, COLOR.Border, 2)
	edge.Transparency = 1

	local hit = Widgets.button(frame, "Hit")
	hit.Size = UDim2.fromScale(1, 1)
	hit.ZIndex = 8
	-- The outline a controller sees keeps its line and loses its fill: a wash over the whole sheet takes the dark out of the tears.
	local ring = hit.SelectionImageObject
	if ring and ring:IsA("Frame") then
		ring.BackgroundTransparency = 1
	end

	local card: Card = {
		id = hardness.id,
		hardness = hardness,
		hit = hit,
		frame = frame,

		index = index,
		sheet = sheet,
		marks = marks,
		face = face,
		scale = scale,
		paper = paper,
		lit = lit,
		torn = torn,
		claws = claws,
		bites = bites,
		tape = tape,
		name = name,
		rule = rule,
		line = line,
		pay = pay,
		pays = pays,
		crowd = crowd,
		count = count,
		faces = {},
		voters = {} :: { Voter },
		tab = tab,
		stamp = stamp,
		stampEdge = stampEdge,
		stampWord = stampWord,
		stampPunch = UiMotion.Punch.new(stampScale),
		dark = dark,
		edge = edge,
		shake = UiMotion.Shake.new(),
		metrics = nil,

		focused = false,
		mine = false,
		keyboard = false,
		dealT = nil,
		ripT = nil,
		winner = nil,
		resolveT = 0,
		breathT = 0,
		breath = -1,
		-- What is on the screen, so that nothing is written twice.
		shown = {},
	}
	return card
end

local function changed(card: Card, key: string, value: any): boolean
	if card.shown[key] == value then
		return false
	end
	card.shown[key] = value
	return true
end

--[[ How many pieces of each claw's tear are there: `t` seconds into the ripping, or all of them. One
     claw after the other, each from where it went in. ]]
local function drawRip(card: Card, t: number?)
	for number, claw in card.claws do
		local since = if t then t - (number - 1) * LOOK.RipGap else LOOK.RipTime
		local shown = math.floor(PIECES * alpha(since, LOOK.RipTime) + 0.5)
		if claw.shown ~= shown then
			claw.shown = shown
			for part, piece in claw.pieces do
				local on = part <= shown
				piece.shadow.Visible = on
				piece.lip.Visible = on
				piece.hole.Visible = on
				if piece.core then
					piece.core.Visible = on
				end
			end
			for _, halo in claw.halos do
				halo.Visible = shown == PIECES
			end
		end
	end
end

-- The tears, for a picture `w` by `h`.
local function layTears(card: Card, w: number, h: number)
	local box = {
		w = w,
		h = h,
		sheet = card.sheet,
		scale = math.clamp(math.min(w / 250, h / 200), 0.55, 1.5),
		-- From the edge of the paper down to where the picture begins, and a little past it.
		over = TOP + 3,
	}
	local lip = math.max(1.5, 2.4 * box.scale)
	local chance = Random.new(310 + card.marks)
	for number, claw in card.claws do
		for part, piece in claw.pieces do
			local from, to = (part - 1) / PIECES, part / PIECES
			local x1, y1 = tearAt(number, card.marks, from, box)
			local x2, y2 = tearAt(number, card.marks, to, box)
			local _, _, width = tearAt(number, card.marks, (from + to) / 2, box)
			width = math.max(width * chance:NextNumber(0.95, 1.05), 1)
			local dx, dy = x2 - x1, y2 - y1
			local length = math.sqrt(dx * dx + dy * dy)
			-- Along the tear, and across it to the right.
			local ax, ay = dx / length, dy / length
			local rx, ry = ay, -ax
			local slip = width * chance:NextNumber(-0.03, 0.03)
			local x, y = (x1 + x2) / 2 + rx * slip, (y1 + y2) / 2 + ry * slip
			local turn = math.deg(math.atan2(dy, dx)) - 90
			-- Each runs a little into the next, or there is paper in the joints.
			local long = length + math.max(width * 0.22, 1.5)
			-- The raw edge is as ragged as the paper is thick.
			local raw = lip * chance:NextNumber(0.75, 1.3)
			local function lay(piece_: Frame, off: number, wide: number, tall: number)
				--[[ By share and not by px: an offset is a whole number, and a line of pieces each
				     rounded to its own is a flight of stairs. ]]
				piece_.Position = UDim2.fromScale((x + rx * off) / w, (y + ry * off) / h)
				piece_.Size = UDim2.fromScale(wide / w, tall / h)
				piece_.Rotation = turn
			end
			lay(piece.hole, 0, width, long)
			lay(piece.lip, raw * 0.5, width + raw, long)
			lay(piece.shadow, -lip * 0.45, width + lip * 0.9, long)
			local core = piece.core
			if core then
				lay(core, width * 0.06, math.max(width * 0.5, 1), long)
			end
		end
		local x1, y1 = tearAt(number, card.marks, 0, box)
		local x2, y2 = tearAt(number, card.marks, 1, box)
		local _, _, width = tearAt(number, card.marks, 0.35, box)
		local dx, dy = x2 - x1, y2 - y1
		local length = math.sqrt(dx * dx + dy * dy)
		for part, halo in claw.halos do
			-- The tear is bent, and this is straight: it lies half way out to the bow of it.
			halo.Position = UDim2.fromOffset((x1 + x2) / 2 + length * BEND * 0.6, (y1 + y2) / 2)
			halo.Size = UDim2.fromOffset(width * (0.8 + part * 0.6), length)
			halo.Rotation = math.deg(math.atan2(dy, dx)) - 90
		end
	end
end

--[[ Lays the sheet out in `rect` (reference px, the button's own). ]]
function DifficultyCard.place(card: Card, rect: any, metrics: Metrics)
	card.metrics = metrics
	local w, h = rect.w, rect.h
	card.frame.Position = UDim2.fromOffset(rect.x + w / 2, rect.y + h / 2)
	card.frame.Size = UDim2.fromOffset(w, h)
	local pad = metrics.pad
	local left, inner = MARGIN + pad, w - 2 * (MARGIN + pad)

	-- From the foot up, and the tears get what is left.
	local foot = h - MARGIN - math.max(pad, LOOK.Sheets[#LOOK.Sheets].Ragged * 0.6 + 6)
	local air = if metrics.compact then 6 else 9
	local crowdHeight = metrics.face + 4
	local y = foot - crowdHeight
	card.crowd.Position = UDim2.fromOffset(left, y)
	card.crowd.Size = UDim2.fromOffset(inner, crowdHeight)
	local payHeight = metrics.payRows * math.ceil(metrics.pay * 1.25)
	y -= air + payHeight
	card.pay.TextSize = metrics.pay
	-- Too long for one line, it is broken where it says so and not in the middle of a number.
	card.pay.Text = if TouchLayout.textWidth(card.pays, metrics.pay, FONT.Heading) * 1.06 > inner
		then (string.gsub(card.pays, ", ", ",\n"))
		else card.pays
	card.pay.Position = UDim2.fromOffset(left, y)
	card.pay.Size = UDim2.fromOffset(inner, payHeight)
	local lineHeight = metrics.lineRows * math.ceil(metrics.line * 1.2)
	y -= air + lineHeight
	card.line.TextSize = metrics.line
	card.line.Position = UDim2.fromOffset(left, y)
	card.line.Size = UDim2.fromOffset(inner, lineHeight)
	y -= air
	card.rule.Position = UDim2.fromOffset(left + inner * 0.12, y)
	card.rule.Size = UDim2.fromOffset(inner * 0.76, 1)
	y -= metrics.name + 2
	card.name.TextSize = metrics.name
	card.name.Position = UDim2.fromOffset(MARGIN, y)
	card.name.Size = UDim2.fromOffset(w - 2 * MARGIN, metrics.name + 4)

	local tall = math.max(y - MARGIN - TOP - 4, 40)
	card.torn.Position = UDim2.fromOffset(0, TOP)
	card.torn.Size = UDim2.fromOffset(w - 2 * MARGIN, tall)
	layTears(card, w - 2 * MARGIN, tall)

	local wide, high = w - 2 * MARGIN, h - 2 * MARGIN
	local deep = card.sheet.Ragged * math.clamp(w / 260, 0.8, 1.3)
	for _, bite in card.bites do
		local size = deep * bite.size * 1.41
		local at = bite.along
		bite.frame.Position = if bite.side == 1
			then UDim2.fromOffset(at * wide, 0)
			elseif bite.side == 2 then UDim2.fromOffset(wide, at * high)
			elseif bite.side == 3 then UDim2.fromOffset(at * wide, high)
			else UDim2.fromOffset(0, at * high)
		bite.frame.Size = UDim2.fromOffset(size, size * bite.long)
		bite.frame.Rotation = bite.turn
	end

	card.tape.Size = UDim2.fromOffset(math.min(w * 0.36, 96), if metrics.compact then 16 else 20)

	card.picture = { y = MARGIN + TOP + tall / 2, w = w - 2 * MARGIN, h = tall }
	DifficultyCard.setVoters(card, card.voters)
	DifficultyCard._placeStamp(card)
end

function DifficultyCard._placeStamp(card: Card)
	local picture = card.picture
	if not picture then
		return
	end
	local won = card.winner == true
	local size = TouchLayout.fitText(
		card.stampWord.Text,
		FONT.Stencil,
		picture.w * (if won then 0.72 else 0.56),
		-- Not over the name, on a sheet with a low picture.
		math.floor(math.clamp(picture.h * 0.36, 16, if won then 44 else 28)),
		14
	)
	card.stampWord.TextSize = size
	local ink = TouchLayout.textWidth(card.stampWord.Text, size, FONT.Stencil)
	card.stamp.Size = UDim2.fromOffset(math.ceil(ink) + size, math.ceil(size * 1.5))
	card.stamp.Position =
		UDim2.new(0.5, 0, 0, if won then picture.y else picture.y + picture.h * 0.5 - size * 1.15)
end

local function paintEdge(card: Card)
	local color, thickness, see = COLOR.Border, 2, 1
	if card.winner == true then
		color, thickness, see = COLOR.AccentBright, 4, 0
	elseif card.winner == false then
		see = 1
	elseif card.mine then
		color, thickness, see = COLOR.Accent, 3, 0
	end
	if card.focused and card.winner == nil then
		color, thickness, see = COLOR.AccentBright, 3, 0
	end
	card.edge.Color = color
	card.edge.Thickness = thickness
	card.edge.Transparency = see
end

--[[ Who voted for it. The player's own face first and ringed; beside them how many, or for a single
     one the name. ]]
function DifficultyCard.setVoters(card: Card, voters: { Voter })
	card.voters = voters
	local metrics = card.metrics
	if not metrics then
		return
	end
	local inner = card.crowd.Size.X.Offset
	local size = metrics.face
	local total = #voters
	local mine = total > 0 and voters[1].mine

	local text = ""
	if total == 1 then
		text = if mine then "YOU" else string.upper(voters[1].name)
	elseif total > 1 then
		text = if mine then string.format("YOU +%d", total - 1) else string.format("%d VOTES", total)
	end
	local textSize = if metrics.compact then 15 else TEXT.Body
	local ink = if text ~= "" then TouchLayout.textWidth(text, textSize, FONT.Heading) * 1.08 + 2 else 0

	-- Side by side while there is room, and over one another when there is not.
	local gap = 8
	local room = inner - (if total > 0 then math.min(ink, inner - size - gap) + gap else 0)
	local pitch = if total > 1 then math.min(size + 4, (room - size) / (total - 1)) else 0
	-- Too many for that: then the faces have the row, and the words go.
	if total > 1 and pitch < size * 0.36 then
		text, ink = "", 0
		pitch = math.min(size + 4, (inner - size) / (total - 1))
	end
	local used = if total > 0 then size + pitch * (total - 1) else 0
	local said = if text ~= "" then math.min(ink, inner - used - gap) else 0
	local left = (inner - used - (if said > 0 then gap + said else 0)) / 2

	for number = 1, math.max(total, #card.faces) do
		local face = card.faces[number]
		local voter = voters[number]
		if voter and not face then
			face = PartyFace.new(card.crowd, "Voter" .. number, size)
			face.frame.AnchorPoint = Vector2.new(0, 0.5)
			card.faces[number] = face
		end
		if face then
			face.frame.Visible = voter ~= nil
			if voter then
				local new = face.who ~= voter.userId
				face:resize(size)
				face:set(voter.userId, voter.name)
				face.ring.Color = if voter.mine then COLOR.AccentBright else COLOR.Background
				face.ring.Thickness = if voter.mine then 3 else 2
				face.ring.Transparency = 0
				face.frame.Position = UDim2.new(0, left + (number - 1) * pitch, 0.5, 0)
				-- The first is the one in front.
				face.frame.ZIndex = 20 - number
				if new then
					face:arrive()
				end
			else
				face:clear(true)
			end
		end
	end
	card.count.Text = text
	card.count.TextSize = textSize
	card.count.Visible = text ~= ""
	card.count.Position = UDim2.new(0, left + used + gap, 0.5, 0)
	card.count.Size = UDim2.fromOffset(math.ceil(said), textSize + 6)
end

--[[ This player's own pick: stamped, and its edge lit. `slam` is a press; without it the stamp is
     simply there, as for a vote that came with the server's word. ]]
function DifficultyCard.setMine(card: Card, mine: boolean, slam: boolean)
	if card.mine == mine or card.winner ~= nil then
		return
	end
	card.mine = mine
	card.stamp.Visible = mine
	if mine then
		card.stampWord.Text = "YOUR PICK"
		card.stampEdge.Color = COLOR.Accent
		card.stampWord.TextColor3 = COLOR.AccentBright
		DifficultyCard._placeStamp(card)
		if slam then
			card.stampPunch:kick(LOOK.StampPunch, LOOK.StampTime)
		end
	else
		card.stampPunch:settle()
	end
	paintEdge(card)
end

function DifficultyCard.setFocus(card: Card, on: boolean)
	if card.focused == on then
		return
	end
	card.focused = on
	card.lit.BackgroundTransparency = if on and card.winner == nil then 0.86 else 1
	paintEdge(card)
end

function DifficultyCard.setKeyboard(card: Card, on: boolean)
	card.keyboard = on
	card.tab.Visible = on
end

--[[ Puts the sheet down, `delay` seconds from now. The button is there from the first frame. ]]
function DifficultyCard.deal(card: Card, delay: number)
	card.frame.Visible = true
	card.dealT = -math.max(delay, 0)
	card.ripT = nil
	card.dark.Visible = true
	card.dark.BackgroundTransparency = 0
	drawRip(card, if UiMotion.isReduced() then nil else 0)
end

--[[ The answer. TONIGHT comes down on the winner, and the others go into the dark. ]]
function DifficultyCard.resolve(card: Card, won: boolean)
	card.winner = won
	card.resolveT = 0
	card.dealT = nil
	card.ripT = nil
	drawRip(card, nil)
	card.lit.BackgroundTransparency = 1
	card.stampPunch:settle()
	card.stamp.Visible = won
	card.dark.Visible = not won
	card.dark.BackgroundTransparency = 1
	card.shown.dark = nil
	-- It grows, over what is beside it.
	card.frame.ZIndex = if won then 2 else 1
	if won then
		card.stampWord.Text = "TONIGHT"
		card.stampEdge.Color = COLOR.AccentBright
		card.stampWord.TextColor3 = COLOR.AccentBright
		DifficultyCard._placeStamp(card)
		card.stampPunch:kick(LOOK.StampPunch, LOOK.StampTime)
		card.shake:kick(LOOK.Jolt, LOOK.JoltTime)
	end
	paintEdge(card)
end

-- Back as it was made, for the next vote.
function DifficultyCard.reset(card: Card)
	card.frame.Visible = false
	card.frame.ZIndex = 1
	card.winner = nil
	card.mine = false
	card.focused = false
	card.dealT = nil
	card.ripT = nil
	card.stamp.Visible = false
	card.stampPunch:settle()
	card.shake:settle()
	card.dark.Visible = false
	card.lit.BackgroundTransparency = 1
	card.scale.Scale = 1
	card.face.Position = UDim2.fromScale(0.5, 0.5)
	table.clear(card.shown)
	DifficultyCard.setVoters(card, {})
	drawRip(card, nil)
	paintEdge(card)
end

-- The embers, brighter and duller like coals somebody breathes on; every claw a little behind the last.
local function breathe(card: Card, dt: number)
	if card.marks < #LOOK.Sheets then
		return
	end
	card.breathT += dt
	local beat = if UiMotion.isReduced() then 0 else math.floor(card.breathT * BREATHS)
	if card.breath == beat then
		return
	end
	card.breath = beat
	local still = UiMotion.isReduced()
	for number, claw in card.claws do
		local wave = if still then 0.6 else 0.5 + 0.5 * math.sin(beat / BREATHS * 2.1 - number * 0.9)
		for part, piece in claw.pieces do
			local core = piece.core
			if core then
				local flick = if still then 0 else 0.13 * math.sin(beat * 1.7 + part * 2.3 + number)
				-- By color: see-through pieces that run into one another would show as rungs.
				local down = (part - 1) / (PIECES - 1)
				local glow = LOOK.EmberHot:Lerp(LOOK.EmberCold, down ^ 0.8)
				core.BackgroundColor3 = glow:Lerp(HOLE, math.clamp(0.42 - 0.36 * wave + flick, 0, 0.7))
			end
		end
		for _, halo in claw.halos do
			halo.BackgroundTransparency = 0.45 * (1 - wave)
		end
	end
end

--[[ One frame, from the page's loop. A sheet at rest that does not glow writes nothing. ]]
function DifficultyCard.step(card: Card, dt: number)
	local reduced = UiMotion.isReduced()

	local dealt = card.dealT
	if dealt then
		dealt += dt
		card.dealT = dealt
		if dealt >= 0 then
			local a = alpha(dealt, if reduced then FEEL.ReducedFade else BOARD.DealTime)
			local cover = math.floor(a * 100 + 0.5) / 100
			if changed(card, "dark", cover) then
				card.dark.BackgroundTransparency = cover
			end
			local rise = if reduced
				then 0
				else math.floor(BOARD.DealFrom * (1 - ease.outQuad(a)) * 10 + 0.5) / 10
			if changed(card, "rise", rise) then
				card.face.Position = UDim2.new(0.5, 0, 0.5, rise)
			end
			if a >= 1 then
				card.dealT = nil
				card.dark.Visible = false
				-- It lies there whole for a moment, and then something goes through it.
				card.ripT = if reduced then nil else 0
			end
		end
	end

	local rip = card.ripT
	if rip then
		rip += dt
		card.ripT = rip
		drawRip(card, rip)
		if rip >= LOOK.RipTime + LOOK.RipGap * card.marks then
			card.ripT = nil
			drawRip(card, nil)
		end
	end

	if card.winner ~= nil then
		card.resolveT += dt
		local a = alpha(card.resolveT, if reduced then FEEL.ReducedFade else 0.22)
		if card.winner then
			local grown = if reduced
				then 1
				else math.floor(lerp(1, LOOK.WinnerScale, ease.outQuad(a)) * 1000 + 0.5) / 1000
			if changed(card, "scale", grown) then
				card.scale.Scale = grown
			end
			local off = math.floor(card.shake:step(dt) * 10 + 0.5) / 10
			if changed(card, "off", off) then
				card.face.Position = UDim2.new(0.5, off, 0.5, 0)
			end
		else
			local cover = math.floor(lerp(1, LOOK.Lost, a) * 100 + 0.5) / 100
			if changed(card, "dark", cover) then
				card.dark.BackgroundTransparency = cover
			end
		end
	end
	card.stampPunch:step(dt)
	breathe(card, dt)
end

return table.freeze(DifficultyCard)
