--!strict
--[[
	MenuCinema — the main menu framed as the first shot of a film: the
	letterbox, the lips on its bars, the gate marks in the picture's corners,
	the film grain over all of it, and the subtitle line under PLAY.

	── THE BARS FILL MARGINS THE LAYOUT ALREADY LEAVES ─────────────────────────
	Nothing on the menu moved to make room for them. The top bar is
	UITheme.Cinema.TopBarFrac of the height less TopBarLess (115 reference px
	at 900, 60 at 480), and the poster's first row of type has always started
	at 0.13 of the height, so the bar ends where the poster already began: it
	takes the strip Roblox's buttons, the nameplate and the kicker share,
	which was empty photograph before. The bottom bar runs from navTop, the
	top of the nav row's band, to the foot: 120 tall at every height, which is
	exactly the room the nav row, its rule and the version line already live
	in. So the letterbox is the menu's own margins made visible, and every
	word in them still reads, because the menu's content layer is made after
	this one and draws over the bars.

	── THE PICTURE IS WIDER THAN THE LAYOUT ────────────────────────────────────
	FL_MainMenu goes to the true edges of the glass, notch and all, and this
	layer covers the whole of it, while everything the menu lays out stands in
	the device's safe area (UI/SafeArea, inner). The heights layoutColumns
	passes are measured in that safe area, so a bar is its height plus however
	far the glass runs past it (SafeArea.edges): grown outward, off the edge,
	with its inner edge still exactly on the menu's own row. The gate's marks
	are something to look at, so they stand GateInset inside the safe area and
	never under the notch; the grain crosses the whole glass. On a screen with
	no notch the edges are all 0 and none of this moves anything.

	Each bar hangs from its own edge and only its height is written.

	── THE COLD OPEN ───────────────────────────────────────────────────────────
	On the session's first LIGHTS ON the bars start open, at no height, and
	close in from the edges from UITheme.MenuFeel.BarsAt over BarsTime while
	the bulb gives its two flicks, the gate fading in with them. On a return
	from a round, and under Reduce Motion, they are closed from the first
	frame. UI/MenuIntro keeps that time and never touches anything here: it
	writes numbers into the one table handle() returns —

	    intro.bars       how far the letterbox has closed, 0 to 1
	    intro.gate       how far the gate has faded in, 0 to 1
	    intro.generator  0, and 1 for good once the cold start's generator is
	                     due: the first frame step reads it, the generator is
	                     heard (UI/MenuOutside) and captioned

	— and step() turns them into sizes and transparencies. So this module is
	the one writer of the bars' Size, the lips' Position and the gate's
	Position, Visible and BackgroundTransparency.

	── THE GRAIN DRAWS UNDER EVERY WORD ────────────────────────────────────────
	The user asked for scratches "a balance": clearly there on a desktop and a
	phone, never distracting, never over text. UI/FilmGrain is made last in
	this layer, so it crosses the photograph, the bars, their lips and the
	gate; and the whole layer is made before the menu's content layer, so
	every line of type and every button draws over it. Nothing has to steer a
	scratch round a word, and nothing here is Active or Selectable, so it never
	takes a tap or the pad's selection. Under Reduce Motion FilmGrain draws
	none of it, and reset() starts it on a clean frame on every open.

	── THE SUBTITLES ───────────────────────────────────────────────────────────
	One line under PLAY, on the root page of a screen with room for it: the
	five survival rules the old briefing column listed, taking turns with
	today's orders and the daily reward. Each types on, holds SubtitleHold and
	gives way to the next; the first waits SubtitleFirst after the lights come
	on, and the count stands still while the intro is held under the splash.
	Where it goes and whether there is room is layoutColumns' answer
	(placeSubtitle); a phone has none. It steps aside for LAST TEN, and off the
	root page, holding its place, so coming back does not start it over.

	It is a label in the menu's content layer rather than this one
	(attachOver), because it is a word, and words draw over the grain. Its
	black outline is a UIStroke, whose transparency is its own and does not
	follow the text's, so the two are written together.

	Under Reduce Motion a line is there whole, and fades out and in over
	SubtitleFade as it changes.

	── OUTSIDE ─────────────────────────────────────────────────────────────────
	The layer's first child is a transparent frame, Outside (built.outside):
	what is in it draws over the photograph and under the bars, the lips, the
	gate and the grain. UI/MenuOutside drops the dust shaken loose from the
	ceiling into it, so it falls out from under the top bar and past the bulb.

	MenuOutside is the far-off sounds, about one a minute, and this module
	builds it, steps it and answers its one question: may anything be heard
	now. Not during the intro, off the root page, with the countdown at
	OutsideQuietBelow or less, or under the map vote or a full panel. Those
	last two are asked of their owners, which costs a dozen pcalls, so only
	while an event is waiting or a sound is in the air, and at most every
	OutsidePoll. A sound in the air when one of them starts is let go of.

	With a subtitle line showing, an event waits for the line's next change
	and its caption is that line, so the two arrive together. The generator's
	caption is the first line of the open it is heard in.

	── NO LOOP OF ITS OWN ──────────────────────────────────────────────────────
	MainMenuController attaches it in its build(), right after the backdrop and
	before its own content layer; lays it out from layoutColumns; switches it
	with the menu's own visibility (setActive); and steps it from its one
	RenderStepped while the menu is open, after the intro has written the
	frame's numbers. At rest a step is a few comparisons and the grain's tick.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Registry = require(Shared.Util.Registry)
local UITheme = require(Shared.Config.UITheme)

local FilmGrain = require(script.Parent.FilmGrain)
local LobbyClock = require(script.Parent.LobbyClock)
local MENU = require(script.Parent.MainMenuLayout)
local MenuOutside = require(script.Parent.MenuOutside)
local SafeArea = require(script.Parent.SafeArea)
local ScaleLayer = require(script.Parent.ScaleLayer)
local UiMotion = require(script.Parent.UiMotion)

local BACKDROP = UITheme.Backdrop
local CINEMA = UITheme.Cinema
local COLOR = UITheme.Color
local OUTBREAK = UITheme.Outbreak

--[[ The things a new player loses to without ever being told, none of which a
     list of keys would teach them. They were a column down the right of the
     menu; they are the subtitles' standing half now, one at a time. ]]
local RULES = table.freeze({
	"HEADSHOTS KILL ANYTHING COMMON, WITH ANY GUN.",
	"GRAY HEALTH DRAINS. THE REST DOES NOT.",
	"GO DOWN THREE TIMES AND YOU STAY DOWN.",
	"AMMO CRATES ARE ONE USE AND COME BACK SLOWLY.",
	"NOBODY SURVIVES ALONE.",
})

-- Between a line's prefix and the rest of it: a middle dot (U+00B7), spaced.
local DOT = " · "

--[[ TextDim as RichText wants it, for a line's prefix and for a caption. ]]
local DIM_TAG = string.format(
	'<font color="rgb(%d,%d,%d)">',
	math.round(COLOR.TextDim.R * 255),
	math.round(COLOR.TextDim.G * 255),
	math.round(COLOR.TextDim.B * 255)
)

-- ── types ───────────────────────────────────────────────────────────────────

export type Handle = {
	intro: {
		bars: number,
		gate: number,
		generator: number,
	},
}

-- One arm of a gate mark, and which corner of the picture it hangs from.
type Mark = {
	frame: Frame,
	right: boolean,
	bottom: boolean,
}

-- Everything attach builds: nil before it, and again after destroy.
type Built = {
	layer: Frame,
	outside: Frame,
	topBar: Frame,
	bottomBar: Frame,
	topLip: Frame,
	bottomLip: Frame,
	gate: { Mark },
	grain: FilmGrain.FilmGrain,
	-- What is heard from out there, and the dust in `outside`.
	outdoors: MenuOutside.MenuOutside,
}

--[[ The subtitle line: its label and outline, made by attachOver, and where
     its clock has got to. ]]
type Subtitle = {
	label: TextLabel,
	stroke: UIStroke,
	-- layoutColumns found room for it (placeSubtitle).
	room: boolean,
	--[[ Seconds into the line showing, and how long it has. Below 0 is the wait
	     before the first, with no line showing and nothing to hold. ]]
	since: number,
	lasts: number,
	-- How many characters of it there are to type.
	length: number,
	-- The line is a caption: gone with its sound, never picked up again.
	caption: boolean,
	-- What was last written.
	shown: boolean,
	ink: number,
}

local MenuCinema = {}

--[[ The table UI/MenuIntro writes and step reads. At rest until the first
     intro says otherwise: a menu that opens with no intro at all still has
     its frame. ]]
local handle: Handle = { intro = { bars = 1, gate = 1, generator = 0 } }

local built: Built? = nil
local subtitle: Subtitle? = nil

local state = {
	-- The bars' full heights from the last layout, in reference px, out to the glass.
	topBar = 0,
	bottomBar = 0,
	--[[ What draw last wrote: the bars to a tenth of a px, the gate's ink to
	     a hundredth. -1 is "nothing yet", so the first draw writes. ]]
	topShown = -1,
	bottomShown = -1,
	gateShown = -1,

	-- On screen, with nothing opaque over it (setActive).
	active = false,
	--[[ The cold start's generator has been started, once a session, and its
	     caption, "" once its turn has come: the first line of that open, or
	     never, if the engine is no longer running by then. ]]
	generated = false,
	generatorLine = "",
	--[[ Where the subtitles have got to: the last rule and the last order shown,
	     and whether an order is due next. Kept from one open to the next, so a
	     player back for thirty seconds between rounds is not read rule one
	     every time. ]]
	rule = 0,
	order = 0,
	orderNext = false,
	--[[ Whether the vote or a full panel was over the poster when last asked,
	     and how long ago that was, in seconds of menu. ]]
	covered = false,
	askedAgo = math.huge,
}

-- ── small helpers ───────────────────────────────────────────────────────────

-- A tenth of a px: a bar moving by less than that is a write nobody sees.
local function tenth(value: number): number
	return math.floor(value * 10 + 0.5) / 10
end

-- A hundredth: the finest a transparency is worth writing.
local function hundredth(value: number): number
	return math.floor(value * 100 + 0.5) / 100
end

local function newFrame(parent: Instance, name: string, color: Color3, transparency: number): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BackgroundColor3 = color
	frame.BackgroundTransparency = transparency
	frame.BorderSizePixel = 0
	frame.Parent = parent
	return frame
end

--[[ A lip: the bar's own black, fading to nothing over MatteLip px. `edge`
     is the transparency at the top of the strip and `inner` at its bottom,
     so the top lip runs MatteLipStrength to clear and the bottom one clear to
     MatteLipStrength, each strongest against its bar. The colour stays black
     the whole way; fading black by colour would grey it. ]]
local function newLip(parent: Instance, name: string, edge: number, inner: number): Frame
	local lip = newFrame(parent, name, COLOR.Background, 0)
	lip.Size = UDim2.new(1, 0, 0, BACKDROP.MatteLip)
	local fade = Instance.new("UIGradient")
	fade.Rotation = 90
	fade.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, edge),
		NumberSequenceKeypoint.new(1, inner),
	})
	fade.Parent = lip
	return lip
end

--[[ The bars, the lips and the gate's ink, from the handle and the last
     layout. Every frame the menu is open, so it writes only what moved. The
     lips ride the bars' inner edges, which is where a bar that is still
     closing has got to; with the bars open they sit on the screen's own top
     and bottom edges, where the old vignettes were. ]]
local function draw(parts: Built)
	local intro = handle.intro
	local closed = math.clamp(intro.bars, 0, 1)

	local top = tenth(state.topBar * closed)
	if top ~= state.topShown then
		state.topShown = top
		parts.topBar.Size = UDim2.new(1, 0, 0, top)
		parts.topLip.Position = UDim2.fromOffset(0, top)
	end
	local bottom = tenth(state.bottomBar * closed)
	if bottom ~= state.bottomShown then
		state.bottomShown = bottom
		parts.bottomBar.Size = UDim2.new(1, 0, 0, bottom)
		parts.bottomLip.Position = UDim2.new(0, 0, 1, -bottom)
	end

	local ink = hundredth(1 - (1 - CINEMA.GateTransparency) * math.clamp(intro.gate, 0, 1))
	if ink ~= state.gateShown then
		state.gateShown = ink
		for _, mark in parts.gate do
			mark.frame.BackgroundTransparency = ink
		end
	end
end

--[[ The gate's corners, GateInset inside the safe area: from its left and
     right sides across, and from the bars' full inner edges down and up, so
     a closing bar slides in to meet a mark already standing where it will
     stop. Not on a phone: in a 480-tall picture four corner marks are clutter
     round a title that needs every pixel. ]]
local function placeGate(parts: Built, compact: boolean, edges: SafeArea.Edges)
	local inset = CINEMA.GateInset
	for _, mark in parts.gate do
		local frame = mark.frame
		frame.Visible = not compact
		frame.Position = UDim2.new(
			if mark.right then 1 else 0,
			if mark.right then -(edges.right + inset) else edges.left + inset,
			if mark.bottom then 1 else 0,
			if mark.bottom then -(state.bottomBar + inset) else state.topBar + inset
		)
	end
end

-- ── the subtitles ───────────────────────────────────────────────────────────

--[[ Safe to set as RichText: a quest's words come out of config, and one with a
     "<" in it must not become a tag. ]]
local function escaped(text: string): string
	return (string.gsub(string.gsub(string.gsub(text, "&", "&amp;"), "<", "&lt;"), ">", "&gt;"))
end

--[[ Today's orders as subtitle lines, the daily reward first: asked of
     ProgressionController as a line comes up, never per frame, and inside a
     pcall, so a client whose progression failed still has its rules. ]]
local function ordersNow(): { string }
	local lines = {}
	local progression = Registry.find("ProgressionController")
	if not progression then
		return lines
	end
	local gotReward, ready = pcall(progression.canClaimLogin, progression)
	if gotReward and ready == true then
		table.insert(lines, "DAILY REWARD READY" .. DOT .. "CAREER")
	end
	local gotViews, views = pcall(progression.questView, progression)
	if gotViews and typeof(views) == "table" then
		for _, view in views do
			local done = if view.complete
				then "DONE"
				else string.format("%d/%d", view.progress, view.quest.target)
			table.insert(lines, "ORDERS" .. DOT .. string.upper(view.quest.text) .. DOT .. done)
		end
	end
	return lines
end

--[[ The next line of the stream: a rule, then an order, then the next rule. With
     no orders to show, the rules alone. ]]
local function nextLine(): string
	if state.orderNext then
		state.orderNext = false
		local orders = ordersNow()
		if #orders > 0 then
			state.order = state.order % #orders + 1
			return orders[state.order]
		end
	end
	state.orderNext = true
	state.rule = state.rule % #RULES + 1
	return "RULE " .. state.rule .. DOT .. RULES[state.rule]
end

--[[ Puts a line up: from its first character, with its time counted by how many
     it has. A caption is dim and in italics throughout; anything else is dim up
     to its first dot. ]]
local function setLine(line: Subtitle, text: string, caption: boolean)
	local rich
	if caption then
		rich = DIM_TAG .. "<i>" .. escaped(text) .. "</i></font>"
	else
		local _, stop = string.find(text, DOT, 1, true)
		local cut = stop or 0
		rich = DIM_TAG .. escaped(string.sub(text, 1, cut)) .. "</font>" .. escaped(string.sub(text, cut + 1))
	end
	line.length = utf8.len(text) or #text
	line.since = 0
	line.lasts = CINEMA.SubtitleHold
		+ (if UiMotion.isReduced() then CINEMA.SubtitleFade else line.length / CINEMA.SubtitleRate)
	line.caption = caption
	line.label.MaxVisibleGraphemes = 0
	line.label.Text = rich
end

--[[ A caption goes with its sound, which has been let go of: by the time anybody
     is back to read the line there is nothing left to hear, so the next one
     takes its place. Any other line only waits. ]]
local function dropCaption(line: Subtitle)
	if line.caption then
		line.since = line.lasts
	end
end

--[[ The line, this frame. `on` is whether it may be seen, `mayHear` whether a
     waiting event may take this change of line for its caption. ]]
local function stepSubtitle(line: Subtitle, dt: number, on: boolean, outdoors: any, mayHear: boolean)
	if on then
		line.since += dt
		if line.since >= line.lasts then
			local generator = state.generatorLine
			state.generatorLine = ""
			if generator ~= "" and outdoors:isBooting() then
				setLine(line, generator, true)
			elseif mayHear and outdoors:isDue() then
				setLine(line, outdoors:fire(), true)
			else
				setLine(line, nextLine(), false)
			end
		end
	else
		dropCaption(line)
	end

	local shown = on and line.lasts > 0
	if line.shown ~= shown then
		line.shown = shown
		line.label.Visible = shown
	end
	if not shown then
		return
	end
	UiMotion.typeOn(line.label, line.since, CINEMA.SubtitleRate, line.length)
	--[[ Solid, unless Reduce Motion is on, when a line comes and goes in half of
	     SubtitleFade at each end. The outline is written with it: see THE
	     SUBTITLES in the header. ]]
	local lit = 1
	if UiMotion.isReduced() then
		local half = CINEMA.SubtitleFade * 0.5
		lit = math.min(UiMotion.alpha(line.since, half), UiMotion.alpha(line.lasts - line.since, half))
	end
	local ink = hundredth(1 - lit)
	if line.ink ~= ink then
		line.ink = ink
		line.label.TextTransparency = ink
		line.stroke.Transparency = 1 - (1 - ink) * (1 - CINEMA.SubtitleStroke)
	end
end

--[[ Whether the map vote or a full panel is over the poster. The vote is asked
     through the Registry; the panels are LobbyClock's question, so that no
     second list of them has to be kept. ]]
local function askCovered(): boolean
	local vote = Registry.find("MapVoteController")
	if vote and typeof(vote.isOpen) == "function" then
		local ok, open = pcall(vote.isOpen, vote)
		if ok and open == true then
			return true
		end
	end
	return LobbyClock.isCovered()
end

-- ── the API ─────────────────────────────────────────────────────────────────

--[[
	Builds the frame under `root`, once: the menu's root, right after the
	backdrop and before the menu's content layer. With ZIndexBehavior.Sibling
	equal-ZIndex siblings draw in the order they were made, so being made
	there is the whole of what puts this over the photograph and under every
	word.

	Its own ScaleLayer, so every offset inside is a reference px; in it, in
	this order: Outside, the two bars, the two lips, the gate's eight arms,
	and the grain last of all.
]]
function MenuCinema:attach(root: GuiObject)
	if built or typeof(root) ~= "Instance" then
		return
	end
	local layer = ScaleLayer.new(root, "Cinema")

	-- See OUTSIDE in the header.
	local outside = newFrame(layer, "Outside", COLOR.Background, 1)
	outside.Size = UDim2.fromScale(1, 1)
	outside.ClipsDescendants = false

	-- Hung from the top and stood on the foot: only their heights move.
	local topBar = newFrame(layer, "TopBar", COLOR.Background, 0)
	topBar.Size = UDim2.new(1, 0, 0, 0)
	local bottomBar = newFrame(layer, "BottomBar", COLOR.Background, 0)
	bottomBar.AnchorPoint = Vector2.new(0, 1)
	bottomBar.Position = UDim2.fromScale(0, 1)
	bottomBar.Size = UDim2.new(1, 0, 0, 0)

	local topLip = newLip(layer, "TopLip", BACKDROP.MatteLipStrength, 1)
	local bottomLip = newLip(layer, "BottomLip", 1, BACKDROP.MatteLipStrength)
	bottomLip.AnchorPoint = Vector2.new(0, 1)
	bottomLip.Position = UDim2.fromScale(0, 1)

	--[[ Four L-shaped marks, two arms each, every arm hung from its own
	     corner of the picture by its AnchorPoint so it grows inward from the
	     corner point. Built clear; draw gives them their ink. ]]
	local gate: { Mark } = {}
	for corner = 0, 3 do
		local right = corner % 2 == 1
		local bottom = corner >= 2
		for arm = 1, 2 do
			local frame = newFrame(layer, "Gate" .. (#gate + 1), COLOR.Border, 1)
			frame.AnchorPoint = Vector2.new(if right then 1 else 0, if bottom then 1 else 0)
			frame.Size = if arm == 1
				then UDim2.fromOffset(CINEMA.GateLength, CINEMA.GateThickness)
				else UDim2.fromOffset(CINEMA.GateThickness, CINEMA.GateLength)
			table.insert(gate, { frame = frame, right = right, bottom = bottom })
		end
	end

	-- Last, so it draws over everything above. See THE GRAIN in the header.
	local grain = FilmGrain.new(layer, { zIndex = 1 })

	local parts: Built = {
		layer = layer,
		outside = outside,
		topBar = topBar,
		bottomBar = bottomBar,
		topLip = topLip,
		bottomLip = bottomLip,
		gate = gate,
		grain = grain,
		outdoors = MenuOutside.new(outside),
	}
	built = parts
	state.topShown, state.bottomShown, state.gateShown = -1, -1, -1
	placeGate(parts, false, SafeArea.edges())
	draw(parts)
end

--[[ Builds the subtitle line in the menu's content layer, once, after the
     nameplate: hidden, and placed by placeSubtitle. ]]
function MenuCinema:attachOver(layer: GuiObject)
	if subtitle or typeof(layer) ~= "Instance" then
		return
	end
	local label = Instance.new("TextLabel")
	label.Name = "Subtitle"
	label.BackgroundTransparency = 1
	label.BorderSizePixel = 0
	label.FontFace = UITheme.Face.Credit
	label.TextSize = CINEMA.SubtitleSize
	label.TextColor3 = COLOR.TextPrimary
	label.RichText = true
	label.Text = ""
	label.TextTruncate = Enum.TextTruncate.AtEnd
	label.Visible = false
	label.Parent = layer
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	stroke.Color = COLOR.Background
	stroke.Thickness = CINEMA.SubtitleStrokeThickness
	stroke.Transparency = CINEMA.SubtitleStroke
	stroke.Parent = label
	subtitle = {
		label = label,
		stroke = stroke,
		room = false,
		since = -CINEMA.SubtitleFirst,
		lasts = 0,
		length = 0,
		caption = false,
		shown = false,
		ink = 0,
	}
end

--[[ Where the line goes and whether it may show at all, from layoutColumns: in
     reference px, between the title's column and the NOW SHOWING sheet. Not
     `shown` on a phone, nor where PLAY leaves it too little room. ]]
function MenuCinema:placeSubtitle(x: number, y: number, width: number, height: number, shown: boolean)
	local line = subtitle
	if not line then
		return
	end
	line.room = shown == true
	line.label.Position = UDim2.fromOffset(x, y)
	line.label.Size = UDim2.fromOffset(math.max(width, 0), height)
end

--[[ The one table UI/MenuIntro writes: see THE COLD OPEN in the header. The
     same table every call, so the intro can hold on to it from its build. ]]
function MenuCinema:handle(): Handle
	return handle
end

--[[ The frame for this screen, from layoutColumns whenever the menu is laid
     out: the top bar's full height, and navTop, where the bottom bar's top
     edge rests (referenceHeight - navTop is its height, 120 at every
     height). Both are measured in the safe area; each bar is grown by however
     far the glass runs past it. The reference width is not needed: the
     right-hand marks are placed from the right edge. ]]
function MenuCinema:layout(
	referenceHeight: number,
	_referenceWidth: number,
	topBar: number,
	navTop: number,
	compact: boolean
)
	local parts = built
	if not parts then
		return
	end
	local edges = SafeArea.edges()
	state.topBar = math.max(topBar, 0) + edges.top
	state.bottomBar = math.max(referenceHeight - navTop, 0) + edges.bottom
	placeGate(parts, compact == true, edges)
	parts.outdoors:layout(state.topBar)
	draw(parts)
end

--[[ Driven by the menu's own visibility, as the backdrop is: nothing rolls
     the grain behind a hidden menu, for the whole of a round, or behind the
     vote or the teleport card, and nothing outside is heard through them. ]]
function MenuCinema:setActive(on: boolean)
	local parts = built
	if not parts then
		return
	end
	local active = on == true
	if state.active ~= active then
		state.active = active
		if not active then
			parts.outdoors:hush()
			-- Here, because nothing steps the line again until the menu is back.
			if subtitle then
				dropCaption(subtitle)
			end
		end
	end
	parts.grain:setActive(active)
end

--[[ On every open: the grain starts again on a clean frame with a fresh
     random sequence, rather than picking up the last menu's film where it
     left off, the first subtitle is SubtitleFirst away, and the first thing
     heard outside a good while after that. ]]
function MenuCinema:reset()
	local parts = built
	if parts then
		parts.grain:reseed()
		parts.outdoors:reset()
	end
	local line = subtitle
	if line then
		line.since = -CINEMA.SubtitleFirst
		line.lasts = 0
		line.caption = false
	end
end

--[[
	One frame, from the menu's RenderStepped while it is open, after
	UI/MenuIntro has written this frame's numbers into the handle. `page` is
	the menu's page and `whole` the countdown's second, -1 while there is none.

	The order matters to what is outside. The vote and the panels are asked about
	first, which is only while something is waiting on the answer; then
	MenuOutside's own clock is stepped; and only then can a change of line play an
	event, and only one that was waiting already. One that has come due on this
	very frame has had nobody asked about it, and waits for the next change.
]]
function MenuCinema:step(dt: number, _level: number, introPlaying: boolean, page: string, whole: number)
	local parts = built
	if not parts then
		return
	end
	draw(parts)
	parts.grain:step(dt)

	local outdoors = parts.outdoors
	local generating = handle.intro.generator >= 1
	if generating and not state.generated then
		state.generated = true
		state.generatorLine = outdoors:boot()
	end

	local counting = whole >= 0
	local root = page == "Root"
	state.askedAgo += dt
	local asking = outdoors:wantsGates()
	if state.askedAgo >= OUTBREAK.OutsidePoll then
		state.askedAgo = 0
		state.covered = askCovered()
	end
	local quiet = introPlaying
		or not root
		or not state.active
		or state.covered
		or (counting and whole <= OUTBREAK.OutsideQuietBelow)
	--[[ What is in the air goes when one of those starts, the countdown a little
	     later than it would stop a new one. The generator plays on through the
	     press that skips the intro, whatever page that press opens. ]]
	if
		asking
		and (
			state.covered
			or (counting and whole <= OUTBREAK.OutsideHushBelow)
			or (not root and not outdoors:isBooting())
		)
	then
		outdoors:hush()
	end

	local line = subtitle
	local on = line ~= nil
		and line.room
		and root
		and state.active
		-- A panel's foot is see-through enough for the line to type itself through its last row.
		and not state.covered
		and not (counting and whole <= MENU.COUNTDOWN_URGENT)
	local waiting = outdoors:isDue()
	outdoors:step(dt, quiet, on)
	if line then
		--[[ The count stands still while the intro is held. Only a cold start is
		     ever held with this running (the vote, which holds a return, stops
		     the menu stepping this at all), and a cold start raises the
		     generator the moment its hold is over. ]]
		local held = introPlaying and not generating
		stepSubtitle(line, if held then 0 else dt, on, outdoors, waiting and not quiet)
	end
end

function MenuCinema:destroy()
	local parts = built
	built = nil
	if parts then
		parts.outdoors:destroy()
		parts.grain:destroy()
		parts.layer:Destroy()
	end
	local line = subtitle
	subtitle = nil
	if line then
		line.label:Destroy()
	end
	state.topShown, state.bottomShown, state.gateShown = -1, -1, -1
	state.active = false
end

Registry.register("MenuCinema", MenuCinema)

return MenuCinema
