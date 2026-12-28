--!strict
--[[
	TeamPoster: how a Campaign ends for a team: one screen with everybody on it, made to be
	photographed.

	A table of kills says who shot the most. A Campaign is won by people who picked each other
	up, so after one with two or more on the board the results screen is this instead: the word
	and its line, the team's five numbers, and a card for each player with their face, a title
	that is true of them, one line that says why, and KILLS, SAVES and HEALED. When nobody was
	dead as the finale was survived, NOBODY LEFT BEHIND is stamped over it with what it paid.
	Alone, and after every other mode, the table stays (UI/ResultsReveal).

	── WHOSE IT IS ─────────────────────────────────────────────────────────────
	UI/ResultsReveal runs this as it runs the table: its clock, its light, the outcome, the
	verdict, the money, the two buttons and the skip are the same pieces, and only stand
	somewhere else. This file has what is new (the numbers, the cards and the stamp), and
	`plan` says where everything goes, theirs as well as its own, so there is one place to look.
	The titles and their lines are worked out there too, from the server's scores alone, so
	every screen in the room says the same of the same person.

	── THE BEATS ───────────────────────────────────────────────────────────────
	Seconds after the outcome starts to land. `apply` is handed that time and draws what is on
	the screen at it, so a skip is only a very late time and nothing can be left half way.

	    1.00      the team's numbers count up, all five together
	    1.10      the cards rise, CARD_GAP apart, and count their own
	    after     a title stamped on each card, a badge's gap apart
	    last      NOBODY LEFT BEHIND comes down on its corner, with UI.Slam

	Under Reduce Motion nothing moves and nothing counts: `ink` is how far the one fade has got.

	── WHAT IT NEVER SAYS ──────────────────────────────────────────────────────
	Who cost the team the stamp. Somebody who was dead when the finale was survived reads
	CARRIED OUT, on their own card and in the quiet grey, and nothing else is different for them.
	After a lost round nobody's card says who was down and who was dead.

	── FACES ───────────────────────────────────────────────────────────────────
	UI/PartyFace, on a plate of the color that player had all round. A picture that is late, or
	never comes, leaves the first letter of their name on it.

	The cards are made the first time a team finishes a Campaign, before the first frame of its
	poster, and kept: most sessions never need them, and nobody needs eight.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AudioConfig = require(Shared.Config.AudioConfig)
local EconomyConfig = require(Shared.Config.EconomyConfig)
local ProgressionConfig = require(Shared.Config.ProgressionConfig)
local Registry = require(Shared.Util.Registry)
local UITheme = require(Shared.Config.UITheme)

local LobbyClock = require(script.Parent.LobbyClock)
local MENU = require(script.Parent.MainMenuLayout)
local PartyFace = require(script.Parent.PartyFace)
local SafeArea = require(script.Parent.SafeArea)
local TouchLayout = require(script.Parent.TouchLayout)
local UiMotion = require(script.Parent.UiMotion)
local UiSound = require(script.Parent.UiSound)
local Widgets = require(script.Parent.Widgets)

local COLOR = UITheme.Color
local FONT = UITheme.Font
local REVEAL = UITheme.Reveal
local SHAPE = UITheme.Shape

local CUE = AudioConfig.UI

local alpha = UiMotion.alpha
local ease = UiMotion.ease
local lerp = UiMotion.lerp

local player = Players.LocalPlayer

-- As many as a round has players; and how many stand beside each other at the most, each a quarter of the row.
local MOST_CARDS = 8
local ACROSS = 4
-- How much larger the face and the words of a card get at the most, when fewer than that share the row.
local MOST_GROWN = 1.3

--[[ Under this many reference pixels the screen is a phone's (or a window as low) and has the
     phone's plan. From here to TALL the other one is squeezed: everything over the cards
     moves up, and the cards take what is left. ]]
local LOW = 760
local TALL = 900

-- Narrower than this, a card has no room for all of its words beside the face.
local NARROW = 280
local VERY_NARROW = 190

-- A tall screen under this width has the large plan, cut down to it: a phone held upright, half a tablet's window.
local SLENDER = 860

-- Clear of Roblox's own buttons, and of the lobby's countdown in the middle of the same line.
local BUTTONS_GAP = 14
local CLOCK_GAP = 8
-- The outcome is never cut down further than this for the countdown.
local LEAST_OUTCOME = 20

-- The width the two ways on and +$14,100 have beside each other at their full size.
local FOOT_ROOM = 690

-- Narrower than this, a card row has no room for the stamp beside the word.
local STAMP_BESIDE = 440

-- Beats, in seconds; the ones that are the table's are read from UITheme.Reveal.
local COUNT_TIME = 0.9
local CARDS_AT = 1.1
local CARD_GAP = 0.12
local CARD_TIME = 0.2
local CARD_RISE = 34
local TITLE_AFTER = 0.1
local TITLE_FROM = 1.6
local STAMP_AFTER = 0.3
local STAMP_FROM = 2
local STAMP_TIME = 0.12
local STAMP_TURN = -4

-- The names a player can see over the five numbers and the three.
local TEAM_LINES = table.freeze({ "ZOMBIES KILLED", "SAVES", "HEALTH GIVEN", "FRIENDS COVERED", "SURVIVED" })
-- The same over five narrow columns.
local TEAM_SHORT = table.freeze({ "KILLS", "SAVES", "HEALED", "COVERED", "TIME" })
local CARD_LINES = table.freeze({ "KILLS", "SAVES", "HEALED" })
local TIME_LINE = 5

--[[ The heights of a card's lines, in reference pixels: with the face over them (one row of
     cards) and beside them (two), each for a full screen and for a phone. `gap` is under the
     face, `air` under the name, `foot` under the three numbers. None of a phone's is under 15,
     which is eleven of its own. ]]
local OVER = table.freeze({
	gap = 10,
	name = 34,
	air = 5,
	title = 32,
	why = 21,
	note = 19,
	number = 42,
	label = 18,
	foot = 14,
})
local OVER_LOW = table.freeze({
	gap = 4,
	name = 25,
	air = 4,
	title = 21,
	why = 18,
	note = 16,
	number = 30,
	label = 16,
	foot = 5,
})
local BESIDE = table.freeze({
	name = 31,
	air = 3,
	title = 26,
	why = 20,
	note = 18,
	number = 36,
	label = 17,
	foot = 9,
})
local BESIDE_LOW = table.freeze({
	name = 22,
	air = 3,
	title = 18,
	why = 17,
	note = 16,
	number = 25,
	label = 15,
	foot = 3,
})

-- What a card is told about a player. `note` is CARRIED OUT, or nothing.
export type Entry = {
	name: string,
	title: string,
	why: string,
	note: string,
	kills: number,
	saves: number,
	healed: number,
	covers: number,
}

--[[ Where the pieces go that this file only borrows, in reference pixels from the top left of
     the safe area. ResultsReveal puts them there; `dock` is the free ground at the foot, for
     the card with the round's XP. ]]
export type Plan = {
	compact: boolean,
	-- Whether the lobby's countdown was up when this was made: a phone's plan makes room for it.
	clockUp: boolean,
	x: number,
	width: number,
	outcomeX: number,
	outcomeY: number,
	outcomeSize: number,
	verdictX: number,
	verdictY: number,
	verdictWidth: number,
	verdictSize: number,
	ruleY: number,
	footY: number,
	footHeight: number,
	buttonSize: number,
	buttonWidth: number,
	secondX: number,
	moneyY: number,
	moneySize: number,
	clockY: number,
	clockSize: number,
	dock: { x: number, y: number, top: number, width: number }?,
}

type Fading = { object: GuiObject | UIStroke, property: string, rest: number }

type Card = {
	frame: Frame,
	stripe: Frame,
	edge: UIStroke,
	face: any,
	name: TextLabel,
	title: TextLabel,
	titleScale: UIScale,
	why: TextLabel,
	note: TextLabel,
	numbers: { TextLabel },
	labels: { TextLabel },
	fading: { Fading },
	values: { number },
	entry: Entry?,
	x: number,
	y: number,
	heard: boolean,
}

local TeamPoster = {}
TeamPoster.__index = TeamPoster

type State = {
	layer: Frame,
	-- The five numbers, and what they come to.
	numbers: { TextLabel },
	labels: { TextLabel },
	totals: { number },
	cards: { Card },
	count: number,
	stamp: Frame,
	stampEdge: UIStroke,
	stampLine: TextLabel,
	stampWorth: TextLabel,
	stampScale: UIScale,
	stampRest: number,
	stampTurn: number,
	together: boolean,
	stampHeard: boolean,
	titlesAt: number,
	stampAt: number,
	-- What each property was last written as.
	shown: { [Instance]: { [string]: any } },
}

export type View = typeof(setmetatable({} :: State, TeamPoster))

-- ── small helpers ───────────────────────────────────────────────────────────

local function write(self: View, object: Instance, property: string, value: any)
	local record = self.shown[object]
	if not record then
		record = {}
		self.shown[object] = record
	end
	if record[property] ~= value then
		record[property] = value;
		(object :: any)[property] = value
	end
end

local function centered(parent: Instance, name: string, font: Enum.Font, color: Color3): TextLabel
	local label = Widgets.label(parent, name, font, 14, color)
	label.TextXAlignment = Enum.TextXAlignment.Center
	return label
end

--[[ `label` in a box, its words as large as `size` or as much smaller as they need. Names can be
     twenty letters long: the last ones are cut where even the smallest does not fit. ]]
local function set(
	label: TextLabel,
	x: number,
	y: number,
	width: number,
	size: number,
	least: number,
	left: boolean?
)
	local wide = TouchLayout.textWidth(label.Text, size, label.Font)
	label.TextSize = if wide > width then math.max(math.floor(size * width / wide), least) else size
	label.TextTruncate = Enum.TextTruncate.AtEnd
	label.Position = UDim2.fromOffset(x, y)
	label.Size = UDim2.fromOffset(width, size)
	label.TextXAlignment = if left then Enum.TextXAlignment.Left else Enum.TextXAlignment.Center
end

local function clock(seconds: number): string
	local whole = math.max(math.floor(seconds), 0)
	return string.format("%d:%02d", whole // 60, whole % 60)
end

-- The survivor's color and the name everybody knew them by, as on every other screen.
local function who(name: string): (number, string, Color3)
	local other = Players:FindFirstChild(name)
	if not (other and other:IsA("Player")) then
		return 0, name, COLOR.TextPrimary
	end
	local color, mark = COLOR.TextPrimary, ""
	local hud = Registry.find("HudController")
	if hud and typeof(hud.getSurvivorColor) == "function" then
		color = hud:getSurvivorColor(other)
		mark = hud:getSurvivorMark(other)
	end
	return other.UserId, mark .. other.DisplayName, color
end

-- ── what it is for ──────────────────────────────────────────────────────────

--[[ Whether a round that ended with `payload` (RoundEnded) gets this screen: a Campaign with two
     or more on the board. ]]
function TeamPoster.wants(payload: any): boolean
	if typeof(payload) ~= "table" or typeof(payload.campaign) ~= "table" or payload.halfTime == true then
		return false
	end
	if typeof(payload.scores) ~= "table" then
		return false
	end
	local names = 0
	for name in payload.scores do
		if typeof(name) == "string" then
			names += 1
		end
	end
	return names >= 2
end

-- ── building ────────────────────────────────────────────────────────────────

local function buildCard(layer: Frame, index: number): Card
	local frame = Widgets.frame(layer, "Card" .. index, COLOR.Panel, 0)
	frame.ZIndex = 2
	frame.Visible = false
	local edge = Widgets.edge(frame, SHAPE.Piece)
	-- Whose it is, along the top: a round bar clear of both corners.
	local stripe = Widgets.frame(frame, "Stripe", COLOR.Accent, 0)
	Widgets.round(stripe)
	local face = PartyFace.new(frame, "Face", 84)
	local name = centered(frame, "Name", FONT.Heading, COLOR.TextPrimary)
	local title = centered(frame, "Title", FONT.Stencil, COLOR.AccentBright)
	local titleScale = Instance.new("UIScale")
	titleScale.Parent = title
	local why = centered(frame, "Why", FONT.Body, COLOR.TextPrimary)
	local note = centered(frame, "Note", FONT.Body, COLOR.TextSecondary)
	local numbers, labels = {}, {}
	for column, line in CARD_LINES do
		local number = centered(frame, "Number" .. column, FONT.Numeric, COLOR.TextPrimary)
		local label = centered(frame, "Label" .. column, FONT.Body, COLOR.TextSecondary)
		label.Text = line
		numbers[column] = number
		labels[column] = label
	end

	local fading: { Fading } = {
		{ object = frame, property = "BackgroundTransparency", rest = 0 },
		{ object = stripe, property = "BackgroundTransparency", rest = 0 },
		{ object = edge, property = "Transparency", rest = 0 },
		{ object = face.plate, property = "BackgroundTransparency", rest = 0 },
		{ object = face.letter, property = "TextTransparency", rest = 0 },
		{ object = face.picture, property = "ImageTransparency", rest = 0 },
		{ object = face.ring, property = "Transparency", rest = 0 },
		{ object = name, property = "TextTransparency", rest = 0 },
	}
	for column = 1, #CARD_LINES do
		table.insert(fading, { object = numbers[column], property = "TextTransparency", rest = 0 })
		table.insert(fading, { object = labels[column], property = "TextTransparency", rest = 0 })
	end
	return {
		frame = frame,
		stripe = stripe,
		edge = edge,
		face = face,
		name = name,
		title = title,
		titleScale = titleScale,
		why = why,
		note = note,
		numbers = numbers,
		labels = labels,
		fading = fading,
		values = { 0, 0, 0 },
		entry = nil,
		x = 0,
		y = 0,
		heard = false,
	}
end

-- Everything but the cards, on the results poster's own layer, hidden until `fill`.
function TeamPoster.new(layer: Frame): View
	local numbers, labels = {}, {}
	for index, line in TEAM_LINES do
		local number = Widgets.label(layer, "Team" .. index, FONT.Numeric, 54, COLOR.TextPrimary)
		local label = Widgets.label(layer, "TeamLine" .. index, FONT.Body, 16, COLOR.TextSecondary)
		label.Text = line
		number.ZIndex, label.ZIndex = 2, 2
		number.Visible, label.Visible = false, false
		numbers[index] = number
		labels[index] = label
	end

	local stamp = Widgets.frame(layer, "Together", COLOR.Background, 0)
	stamp.AnchorPoint = Vector2.new(0.5, 0.5)
	stamp.ZIndex = 3
	stamp.Visible = false
	local stampEdge = Widgets.edge(stamp, SHAPE.Piece, COLOR.AccentBright, 3)
	local stampLine = centered(stamp, "Line", FONT.Stencil, COLOR.AccentBright)
	local bonus = ProgressionConfig.Bonuses.together
	stampLine.Text = if bonus then bonus.label else "NOBODY LEFT BEHIND"
	local stampWorth = centered(stamp, "Worth", FONT.Heading, COLOR.TextPrimary)
	stampWorth.Text = string.format(
		"+%s AND +%d XP FOR EVERYBODY",
		EconomyConfig.format(EconomyConfig.TeamBonus),
		ProgressionConfig.Xp.Together
	)
	local stampScale = Instance.new("UIScale")
	stampScale.Parent = stamp

	return setmetatable({
		layer = layer,
		numbers = numbers,
		labels = labels,
		totals = { 0, 0, 0, 0, 0 },
		cards = {},
		count = 0,
		stamp = stamp,
		stampEdge = stampEdge,
		stampLine = stampLine,
		stampWorth = stampWorth,
		stampScale = stampScale,
		stampRest = 1,
		stampTurn = 0,
		together = false,
		stampHeard = false,
		titlesAt = 0,
		stampAt = 0,
		shown = {},
	}, TeamPoster) :: any
end

--[[ Who is on it, in the order the cards stand in; how long the round took; and whether nobody
     was left behind. Call `plan` after it: how large a name is set depends on the name. ]]
function TeamPoster.fill(self: View, entries: { Entry }, seconds: number, together: boolean)
	table.clear(self.shown)
	local count = math.min(#entries, MOST_CARDS)
	self.count = count
	self.together = together
	self.stampHeard = false
	local totals = { 0, 0, 0, 0, seconds }
	for index = 1, count do
		local entry = entries[index]
		local card = self.cards[index]
		if not card then
			card = buildCard(self.layer, index)
			self.cards[index] = card
		end
		card.entry = entry
		card.heard = false
		card.values = { entry.kills, entry.saves, entry.healed }
		totals[1] += entry.kills
		totals[2] += entry.saves
		totals[3] += entry.healed
		totals[4] += entry.covers

		local userId, name, color = who(entry.name)
		card.face:set(userId, name)
		-- The color they had all round, and a dark letter: every one of the four is bright.
		card.face.plate.BackgroundColor3 = color
		card.face.letter.TextColor3 = COLOR.Background
		card.name.Text = string.upper(name)
		card.name.TextColor3 = color
		card.stripe.BackgroundColor3 = color
		card.title.Text = entry.title
		card.why.Text = entry.why
		card.note.Text = entry.note
		-- Yours is the one with the bright line round it.
		local mine = entry.name == player.Name
		card.edge.Color = if mine then COLOR.Accent else COLOR.Border
		card.fading[3].rest = if mine then 0 else SHAPE.EdgeRest
	end
	self.totals = totals

	self.titlesAt =
		math.max(REVEAL.BadgesAt, CARDS_AT + CARD_GAP * math.max(count - 1, 0) + CARD_TIME + TITLE_AFTER)
	self.stampAt = self.titlesAt
		+ REVEAL.BadgeGap * math.max(count - 1, 0)
		+ REVEAL.BadgeTime
		+ (if together then STAMP_AFTER else 0)
end

-- When the last of it has landed, in the time `apply` is handed.
function TeamPoster.landedAt(self: View): number
	return self.stampAt + (if self.together then STAMP_TIME else 0)
end

-- ── where everything goes ───────────────────────────────────────────────────

-- The face, and its letter larger than a party's row has it: here it may be all there is to see.
local function sizeFace(card: Card, size: number)
	card.face:resize(size)
	card.face.letter.TextSize = math.min(math.floor(size * 0.72), 100)
end

--[[ A card with its face over its words: one row of them, up to four players. `wider` is how much
     wider it is than one of four: then all that is on it is larger too, as far as its height goes. ]]
local function layTall(card: Card, width: number, height: number, compact: boolean, wider: number)
	local pad = if compact then 10 else 22
	local rest = if compact then OVER_LOW else OVER
	local face = if compact then 84 else 150
	local all = face
	for _, tall in rest do
		all += tall
	end
	local grown = math.clamp((height - pad - 4) / all, 1, math.min(wider, MOST_GROWN))
	local words = {}
	for line, tall in rest do
		words[line] = math.floor(tall * grown)
	end
	local under = words.gap + words.name + words.air + words.title + words.why + words.note
	local foot = words.number + words.label + words.foot
	local size = math.floor(math.clamp(height - pad - under - foot - 4, 44, face * grown))
	sizeFace(card, size)
	card.face.frame.Position = UDim2.fromOffset(math.floor((width - size) / 2), pad)
	local x, room = 8, width - 16
	local y = pad + size + words.gap
	set(card.name, x, y, room, words.name, 14)
	y += words.name + words.air
	card.title.AnchorPoint = Vector2.new(0.5, 0.5)
	set(card.title, x + room / 2, y + words.title / 2, room, words.title, 12)
	y += words.title
	set(card.why, x, y, room, words.why, 12)
	y += words.why
	set(card.note, x, y, room, words.note, 12)
	card.note.Visible = card.note.Text ~= ""

	local third = width / #CARD_LINES
	for column = 1, #CARD_LINES do
		local left = (column - 1) * third
		set(card.numbers[column], left, height - foot, third, words.number, 14)
		set(card.labels[column], left, height - words.foot - words.label, third, words.label, 12)
	end
end

--[[ A card with its face beside its words: two rows of them, five players and more. On a narrow
     one, a tablet's or a phone's, only the first words stand beside the face and the rest have
     the whole width under it: squeezed in beside it, they were too small to read. ]]
local function layWide(card: Card, width: number, height: number, compact: boolean)
	local pad = if compact then 8 else 14
	local words = if compact then BESIDE_LOW else BESIDE
	local foot = words.number + words.label + words.foot
	local narrow = width < NARROW
	-- Whether the title goes under the face as well, and only the name is beside it.
	local under = narrow and (not compact or width < VERY_NARROW)
	local below = if not narrow
		then 0
		elseif under then words.title + words.why + words.air + (if compact then 0 else words.note)
		else words.why
	local most = if compact then 44 elseif narrow then 60 else 84
	local size = math.floor(math.clamp(height - pad * 2 - foot - below, 32, most))
	sizeFace(card, size)
	card.face.frame.Position = UDim2.fromOffset(pad, pad)
	local x = pad * 2 + size - (if compact then 2 else 0)
	local room = width - x - 6
	card.title.AnchorPoint = Vector2.new(0, 0.5)
	local y = pad - 2
	if under then
		set(card.name, x, pad + (size - words.name) / 2, room, words.name, 13, true)
		x, y, room = pad, pad + size + words.air, width - pad - 6
	else
		set(card.name, x, y, room, words.name, 13, true)
		y += words.name + words.air
	end
	set(card.title, x, y + words.title / 2, room, words.title, 12, true)
	y += words.title
	if narrow and not under then
		x, y, room = pad, pad + size + 1, width - pad - 6
	end
	set(card.why, x, y, room, words.why, 13, true)
	y += words.why
	set(card.note, x, y, room, words.note, 13, true)
	--[[ Where there is no room for both, CARRIED OUT has the line: why a title is theirs can be
	     read off the numbers, and that cannot. ]]
	local fits = y + words.note <= height - foot + 2
	card.note.Visible = fits and card.note.Text ~= ""
	if not fits and card.note.Text ~= "" then
		card.why.Text = card.note.Text
	end

	local third = width / #CARD_LINES
	for column = 1, #CARD_LINES do
		local left = (column - 1) * third
		set(card.numbers[column], left, height - foot, third, words.number, 14)
		set(card.labels[column], left, height - words.foot - words.label, third, words.label, 12)
	end
end

--[[ Lays out what is this file's, and says where the rest goes. `outcome` is the word at the top,
     which is what decides how much room there is beside it. ]]
function TeamPoster.plan(self: View, height: number, width: number, outcome: string): Plan
	table.clear(self.shown)
	local inset = SafeArea.read()
	local compact = height < LOW
	local slender = not compact and width < SLENDER
	-- 0 for the lowest screen that still has the large plan, 1 for a full one.
	local tall = math.clamp((height - LOW) / (TALL - LOW), 0, 1)
	local x = math.floor(math.max(MENU.COLUMN_X * width, inset.titleSafeX))
	local room = width - x * 2
	local chip = LobbyClock.getRect()

	-- The word, clear of Roblox's own buttons on a phone.
	local outcomeX = if compact then math.max(x, math.ceil(inset.left) + BUTTONS_GAP) else x
	local outcomeSize = if compact then 54 else math.floor(lerp(78, 90, tall))
	local wide = TouchLayout.textWidth(outcome, outcomeSize, FONT.Stencil)
	--[[ On a phone the lobby's countdown hangs over the middle of this line. It is only there once
	     somebody has pressed PLAY AGAIN, so the word is cut down for it then and not before:
	     until then this is a picture people are taking. ]]
	local clockUp = LobbyClock.isRunning()
	local free = (width - chip.width) / 2 - CLOCK_GAP - outcomeX
	if compact and clockUp and wide > free then
		outcomeSize = math.max(math.floor(outcomeSize * free / wide), LEAST_OUTCOME)
	end

	local ruleY = if compact then 82 else math.floor(lerp(166, 196, tall))
	local outcomeY = if compact then 37 else math.floor(lerp(88, 106, tall))
	local verdictSize = if compact then 19 else 26
	local verdictY = if compact then 61 else ruleY - math.floor(lerp(36, 46, tall))
	-- A narrow screen's stamp stands beside the word at half its size, or has a line of its own under the verdict.
	local ownLine = false
	if slender then
		local stamped = math.max(
			TouchLayout.textWidth(self.stampLine.Text, 38, FONT.Stencil),
			TouchLayout.textWidth(self.stampWorth.Text, 25, FONT.Heading)
		) + 44
		ownLine = self.together and room < STAMP_BESIDE and self.count <= ACROSS
		local beside = if self.together and not ownLine then stamped / 2 + 24 else 0
		-- And the word under the countdown.
		outcomeSize = math.floor(math.min(outcomeSize * math.min((width * 0.8 - beside) / wide, 1), 66))
		outcomeY, verdictY, ruleY = 104, 138, if ownLine then 232 else 176
	elseif not compact then
		-- In a low window Roblox's own buttons hang down into the word: it goes between them and the verdict.
		outcomeSize = math.min(outcomeSize, math.floor((verdictY - inset.top) * 1.25))
		outcomeY = math.max(outcomeY, math.ceil(inset.top + outcomeSize * 0.42))
	end

	-- The team's five numbers, each at the left of its fifth.
	local numberSize = if compact then 42 else math.floor(lerp(58, 70, tall))
	local lineSize = if compact then 16 else 19
	local stripY = ruleY + (if compact then 2 else math.floor(lerp(2, 6, tall)))
	local fifth = room / #TEAM_LINES
	if slender then
		local widest = 1
		for index, total in self.totals do
			local text = if index == TIME_LINE then clock(total) else tostring(total)
			widest = math.max(widest, TouchLayout.textWidth(text, numberSize, FONT.Numeric))
		end
		numberSize = math.floor(numberSize * math.min((fifth - 8) / widest, 1))
	end
	for index = 1, #TEAM_LINES do
		local number, label = self.numbers[index], self.labels[index]
		label.Text = (if slender then TEAM_SHORT else TEAM_LINES)[index]
		number.TextSize = numberSize
		number.Position = UDim2.fromOffset(x + (index - 1) * fifth, stripY)
		number.Size = UDim2.fromOffset(fifth, numberSize)
		label.Position =
			UDim2.fromOffset(x + (index - 1) * fifth, stripY + numberSize - (if compact then 3 else 4))
		label.Size = UDim2.fromOffset(fifth, lineSize)
		label.TextSize = lineSize
		number.Visible, label.Visible = true, true
	end

	-- The stamp, over the right end of the rule, and never on the word.
	local stampSize = if compact then 23 else 38
	local worthSize = if compact then 18 else 25
	local stampWidth = math.max(
		TouchLayout.textWidth(self.stampLine.Text, stampSize, FONT.Stencil),
		TouchLayout.textWidth(self.stampWorth.Text, worthSize, FONT.Heading)
	) + (if compact then 24 else 44)
	local stampHeight = stampSize + worthSize + (if compact then 10 else 22)
	self.stamp.Size = UDim2.fromOffset(stampWidth, stampHeight)
	self.stampLine.TextSize = stampSize
	self.stampLine.Position = UDim2.fromOffset(0, if compact then 5 else 12)
	self.stampLine.Size = UDim2.new(1, 0, 0, stampSize)
	self.stampWorth.TextSize = worthSize
	self.stampWorth.Position = UDim2.fromOffset(0, stampSize + (if compact then 5 else 12))
	self.stampWorth.Size = UDim2.new(1, 0, 0, worthSize)
	if self.together and not ownLine then
		-- ESCAPED ON DEVIL ran under it on a tablet: the word leaves it half its size at least.
		local most = room - (outcomeX - x) - 24 - stampWidth * 0.5
		local long = TouchLayout.textWidth(outcome, outcomeSize, FONT.Stencil)
		outcomeSize = math.floor(outcomeSize * math.min(most / math.max(long, 1), 1))
	end
	local spare = room - TouchLayout.textWidth(outcome, outcomeSize, FONT.Stencil) - (outcomeX - x) - 24
	self.stampRest = if ownLine then 0.6 else math.clamp(spare / stampWidth, 0.5, 1)
	self.stampTurn = if compact then 0 else STAMP_TURN
	self.stamp.Position = UDim2.fromOffset(
		x + room - stampWidth * self.stampRest / 2,
		if compact
			then 42
			elseif ownLine then 198
			elseif slender then outcomeY
			else math.floor(lerp(78, 111, tall))
	)

	-- The foot: the two ways on at the left, your own money at the right.
	local footHeight = if compact then REVEAL.CompactButtonHeight else 70
	local footY = height - (if compact then footHeight + 12 else footHeight + math.floor(lerp(20, 50, tall)))
	local buttonSize = if compact then 42 else 66
	-- What of their size the two ways on and the money can have side by side.
	local part = if slender then math.min(room / FOOT_ROOM, 1) else 1
	buttonSize = math.floor(buttonSize * part)
	local buttonWidth = math.clamp(
		room * 0.22,
		TouchLayout.textWidth("PLAY AGAIN", buttonSize, FONT.Display) + 12,
		if compact then 176 else 300
	)
	local secondX = x + buttonWidth + (if compact then 14 else math.floor(30 * part))
	local moneySize = if compact then 46 else math.floor(76 * part)
	local clockSize = if compact then 16 else 18
	local moneyY = footY + (footHeight - moneySize - clockSize) / 2 + (if compact then 0 else 8)

	--[[ What is free between them, for the card with the round's XP. Over the top, where it
	     stands on the table's poster, it would lie on the numbers or on somebody's face. ]]
	local cardTop = stripY + numberSize + lineSize + (if compact then 2 else math.floor(lerp(4, 16, tall)))
	local cardFoot = footY - (if compact then 6 else math.floor(lerp(8, 18, tall)))
	local air = if compact then 10 else 16
	local left = secondX + TouchLayout.textWidth("MAIN MENU", buttonSize, FONT.Display) + air
	local right = x
		+ room
		- math.max(
			TouchLayout.textWidth("+$8,000", moneySize, FONT.Numeric),
			TouchLayout.textWidth("YOURS · BACK TO THE MENU IN 20", clockSize, FONT.Body)
		)
		- air
	local dock = if right - left >= 220
		then { x = (left + right) / 2, y = footY + footHeight / 2, top = cardFoot + 5, width = right - left }
		elseif slender then { x = width / 2, y = footY - 70, top = 0, width = room }
		else nil

	--[[ The cards. However many there are, they share the row that four have: at the size of four, two
	     or three left half of the screen empty. ]]
	local gap = if compact then 10 else 18
	local count = self.count
	local rows = if slender then math.ceil(count / 2) elseif count > ACROSS then 2 else 1
	-- Four rows are as low as a phone's.
	local low = compact or rows > 2
	if low and slender then
		gap = 8
		cardFoot = footY - 6
	end
	local columns = if slender then 2 else math.clamp(math.ceil(count / rows), 2, ACROSS)
	local quarter = math.floor(math.min((room - gap * (ACROSS - 1)) / ACROSS, 400))
	local cardWidth = math.floor((quarter * ACROSS + gap * (ACROSS - columns)) / columns)
	local most = if low
		then (if rows == 1 then 250 else 136)
		else (if rows == 1 and not slender then 430 else 250)
	local cardHeight = math.floor(math.min((cardFoot - cardTop - gap * (rows - 1)) / rows, most))
	for index, card in self.cards do
		local entry = card.entry
		if index > count or not entry then
			card.frame.Visible = false
			continue
		end
		card.why.Text = entry.why
		card.x = x + (index - 1) % columns * (cardWidth + gap)
		card.y = cardTop + (index - 1) // columns * (cardHeight + gap)
		card.frame.Size = UDim2.fromOffset(cardWidth, cardHeight)
		card.stripe.Position = UDim2.fromOffset(SHAPE.Piece, 0)
		card.stripe.Size = UDim2.new(1, -SHAPE.Piece * 2, 0, if compact then 3 else 4)
		if rows == 1 and not slender then
			layTall(card, cardWidth, cardHeight, compact, cardWidth / quarter)
		else
			layWide(card, cardWidth, cardHeight, low)
		end
	end

	return {
		compact = compact,
		clockUp = clockUp,
		x = x,
		width = room,
		outcomeX = outcomeX,
		outcomeY = outcomeY,
		outcomeSize = outcomeSize,
		verdictX = outcomeX,
		verdictY = verdictY,
		verdictWidth = x + room - outcomeX - (if self.together and not slender
			then stampWidth * self.stampRest + 20
			else 0),
		verdictSize = verdictSize,
		ruleY = ruleY,
		footY = footY,
		footHeight = footHeight,
		buttonSize = buttonSize,
		buttonWidth = buttonWidth,
		secondX = secondX,
		moneyY = moneyY,
		moneySize = moneySize,
		clockY = if slender then footY + footHeight - 8 else moneyY + moneySize - (if compact then 2 else 6),
		clockSize = clockSize,
		dock = dock,
	}
end

-- ── what is on screen at a time ─────────────────────────────────────────────

--[[ Everything as it is `t` seconds after the outcome started to land. `ink`, on a poster that
     does not move, is how far its one fade has got, and then `t` is not looked at. Returns
     whether the stamp came down on this very frame, for the jolt. ]]
function TeamPoster.apply(self: View, t: number, ink: number?): boolean
	local calm = ink ~= nil
	local counted = if calm then 1 else ease.outQuad(alpha(t - REVEAL.RowsAt, COUNT_TIME))
	local lit = if ink then ink else alpha(t - REVEAL.RowsAt, REVEAL.LineTime)
	for index, number in self.numbers do
		local value = math.floor(self.totals[index] * counted + 0.5)
		write(self, number, "Text", if index == TIME_LINE then clock(value) else tostring(value))
		write(self, number, "TextTransparency", 1 - lit)
		write(self, self.labels[index], "TextTransparency", 1 - lit)
	end

	for index = 1, self.count do
		local card = self.cards[index]
		local since = t - UiMotion.stagger(index, CARD_GAP, CARDS_AT)
		local up = if ink then ink else alpha(since, CARD_TIME)
		local rise = if calm then 0 else CARD_RISE * (1 - ease.outQuad(up))
		write(self, card.frame, "Visible", up > 0)
		write(self, card.frame, "Position", UDim2.fromOffset(card.x, card.y + rise))
		for _, part in card.fading do
			write(self, part.object, part.property, 1 - up * (1 - part.rest))
		end
		local own = if calm then 1 else ease.outQuad(alpha(since - CARD_TIME, REVEAL.CellCount))
		for column, value in card.values do
			write(self, card.numbers[column], "Text", tostring(math.floor(value * own + 0.5)))
		end

		-- The title comes down on the card, and what it is for is there with it.
		local at = UiMotion.stagger(index, REVEAL.BadgeGap, self.titlesAt)
		local down = if calm then 1 else ease.inQuad(alpha(t - at, REVEAL.BadgeTime))
		local titled = if ink then ink elseif t >= at then 1 else 0
		write(self, card.title, "TextTransparency", 1 - titled)
		write(self, card.titleScale, "Scale", lerp(TITLE_FROM, 1, down))
		local said = if calm then titled elseif down >= 1 then 1 else 0
		write(self, card.why, "TextTransparency", 1 - said)
		write(self, card.note, "TextTransparency", 1 - said)
		if not calm and down >= 1 and not card.heard then
			card.heard = true
			if card.title.Text ~= "" then
				UiSound.play(CUE.Stamp)
			end
		end
	end

	local here = if ink then ink elseif t >= self.stampAt then 1 else 0
	write(self, self.stamp, "Visible", self.together and here > 0)
	if not self.together then
		return false
	end
	local slam = if calm then 1 else ease.inQuad(alpha(t - self.stampAt, STAMP_TIME))
	write(self, self.stampScale, "Scale", self.stampRest * lerp(STAMP_FROM, 1, slam))
	write(self, self.stamp, "Rotation", self.stampTurn)
	write(self, self.stamp, "BackgroundTransparency", 1 - here)
	write(self, self.stampEdge, "Transparency", 1 - here)
	write(self, self.stampLine, "TextTransparency", 1 - here)
	write(self, self.stampWorth, "TextTransparency", 1 - here)
	if not calm and slam >= 1 and not self.stampHeard then
		self.stampHeard = true
		UiSound.play(CUE.Slam)
		return true
	end
	return false
end

-- A skip: what has not been heard by now is not, all at once.
function TeamPoster.hush(self: View)
	self.stampHeard = true
	for _, card in self.cards do
		card.heard = true
	end
end

function TeamPoster.hide(self: View)
	table.clear(self.shown)
	self.count = 0
	self.stamp.Visible = false
	for index, number in self.numbers do
		number.Visible = false
		self.labels[index].Visible = false
	end
	for _, card in self.cards do
		card.frame.Visible = false
		card.entry = nil
	end
end

return TeamPoster
