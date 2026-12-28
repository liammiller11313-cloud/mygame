--!strict
--[[
	MarqueeController — the card a boss arrives on.

	A Tank walking in is the loudest thing that happens in a wave, and the
	interface used to say so with a line of subtitle and a health bar that
	popped into the top strip on the frame the body landed. The music knew a
	boss had arrived; the HUD barely did. Now the boss gets a card. A dark band
	slides in across the strip the bar is about to take, the boss's name types
	on in stencil with an underline drawn under it in the tier's colour, one
	line underneath says how to fight it, and the band slides away — and the
	boss bar strikes on in the same place as it goes.

	── WHICH BOSSES ────────────────────────────────────────────────────────────
	The ones InfectedConfig.PeakBosses lists: the fights. Never the Witch. She is
	a hazard the team is meant to walk around, and the whole tension of one is
	not knowing she is there; a card naming her the moment she spawns would
	give that away. The boss bar refuses her for the same reason.

	── WHO IT IS ───────────────────────────────────────────────────────────────
	DirectorEvent says "a Tank, here" and nothing about its tier, and an Apex
	Tank announced as TANK is a team bringing wave 5's plan to the finale. So the
	card looks for itself. For up to Marquee.ResolveWindow it searches
	Workspace.Infected for a living body of that kind within ResolveRadius of
	where the Director put it, and reads FL_Elite off it: the title is the tier's
	prefix and the kind's name, the colour is the tier's outline. The remote and
	the replicated model arrive within a frame or two of each other, in no
	promised order, and that window is what covers it. Nothing found: the plain
	name, in Danger. This is BossBarController's titleFor/accentFor rule, kept
	here as a copy on purpose: the card and the bar meet only through Stage and
	never call each other, so a change to how a boss is named or coloured has to
	be made in both files.

	── ONE ANNOUNCEMENT PER BOSS ───────────────────────────────────────────────
	A boss wave releases its first boss on the very frame its poster goes up
	(RoundService's _enterWave), and a card on top of a poster that is already
	shouting about the same Tank is the same news twice. So the poster is asked
	first, through WaveController:foldBossLine. If a boss poster went up inside
	Marquee.FoldWindow, its subtitle is re-typed as this boss's name and line, in
	its colour, and no card shows. The Last Light lockup never takes one.

	A second boss of the same name inside PackWindow is not a second card
	either. It is a ×2 stamped beside the name on the card that is up, which
	then stays up at least PackHold so the ×2 is read rather than glimpsed. If
	that card has gone, or the first boss was folded into a poster, it is a
	short re-card instead — TANK ×2, with no line, held for PackHold.

	── TAKING ITS TURN ─────────────────────────────────────────────────────────
	The strip is asked for through UI/Stage: lane Top, Boss priority, waiting up
	to MaxWait for anything on the Focus band — a poster, the cleared card, the
	Last Light lockup — and giving up if it cannot get the strip by then. A Focus
	moment that starts while the card is up cuts it, and the card slides out.
	Where the strip runs into the Focus band (Stage.sharesTop: every phone, and
	the short tablets and windows above one) Top IS Focus, so the card waits for
	the countdown as well, and gives way to it at once if the countdown appears
	while the card is up: the poster, the countdown and the card never share
	their pixels there. A card that would only be put up for the countdown to
	take back on its next frame is not put up at all.

	The boss bar waits for the same lane, unlit, and strikes on when this card
	gives its ticket back as it leaves. That is the whole hand-over. The two
	modules never call each other; Stage is the only thing they share.

	── REDUCE MOTION ───────────────────────────────────────────────────────────
	The card fades in and out over Feel.ReducedFade, with the whole name, the
	whole underline and its line. No slide, no typing, no edge pulse, no camera
	kick. The sounds still play: they are how a player looking the other way
	learns what just walked in.

	── PERFORMANCE ─────────────────────────────────────────────────────────────
	Everything is built in init, and every card reuses the same Instances: one
	band, one name, one tape per tier colour, four edges. The queue is a pool of
	four entries made once. The frame loop is one RenderStepped that returns on
	its first line while nothing is being looked for, queued or shown, and a
	card writes a property only when its value has changed.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextService = game:GetService("TextService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local AudioConfig = require(Shared.Config.AudioConfig)
local Enums = require(Shared.Enums)
local GameModeConfig = require(Shared.Config.GameModeConfig)
local InfectedConfig = require(Shared.Config.InfectedConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Trove = require(Shared.Util.Trove)
local UITheme = require(Shared.Config.UITheme)

local SafeArea = require(script.Parent.SafeArea)
local ScaleLayer = require(script.Parent.ScaleLayer)
local Stage = require(script.Parent.Stage)
local TopStack = require(script.Parent.TopStack)
local UiMotion = require(script.Parent.UiMotion)
local UiSound = require(script.Parent.UiSound)
local Widgets = require(script.Parent.Widgets)

local COLOR = UITheme.Color
local FEEL = UITheme.Feel
local FONT = UITheme.Font
local LAYOUT = UITheme.Layout
local MARQUEE = UITheme.Marquee
local MOMENT = UITheme.Moment
local MOTION = UITheme.Motion
local STRIPE = UITheme.Stripe
local TEXT = UITheme.TextSize

local CUE = AudioConfig.UI
local IA = Attributes.Infected

--[[ DirectorService's EVENT.Boss. The vocabulary lives on the server, and a
     client cannot require a server module, so this keeps its own copy of the
     one word the way MusicController keeps its copy of the rest. ]]
local BOSS_EVENT = "Boss"

--[[ The ticket's length past the hold: the slide in, the slide out and a hair
     more, so the card always gives the strip back itself rather than having
     Stage take it after Grace. ]]
local TICKET_EXTRA = 0.4

-- Characters a second, from Marquee.TypeInterval's seconds a character.
local TYPE_RATE = 1 / MARQUEE.TypeInterval

-- Between the name and its ×N, and between the name and its underline.
local PACK_GAP = 12
local UNDERLINE_GAP = 2

--[[ A little width past the measured name, so the last glyph of a typewriter
     face whose ink runs past its advance is never shaved off. ]]
local NAME_SLACK = 4

--[[ The ×N the name's line is laid out around, before anybody knows whether a
     second boss is coming. A pack is three at most (GameModeConfig.Headcount);
     an 8 is as wide as any digit gets. ]]
local PACK_SAMPLE = "×8"

--[[ The tape a boss with no tier gets: Danger, the colour of a plain Tank's
     outline and of everything else on this HUD that can kill you. Each tier
     gets its own tape, keyed by its id. ]]
local PLAIN = "Plain"

--[[ How many bosses can be in the pipeline at once: being looked for, queued,
     or on screen. A wave releases three at most, three seconds apart, and a
     card is gone in under two; a fifth arriving while four were still waiting
     would wait past MaxWait anyway. ]]
local POOL_SIZE = 4

-- One line, as wide as it likes: GetTextSize wraps at the bound it is given.
local MEASURE_BOUND = Vector2.new(9999, 200)

local CARD_REQUEST: Stage.RequestOptions = table.freeze({
	maxWait = MARQUEE.MaxWait,
	waitFor = table.freeze({ "Focus" }),
})

--[[
	The line under the name: how to fight it, in as few words as a player can
	take in mid-horde. Every one is the counter InfectedConfig's own notes give
	for that boss — fire and bullets for a Tank and for a Bacteria Monster, the overheat
	window after a Metallic's charge — so the card never teaches anything the
	creature does not actually do.

	A tier's line takes the place of its kind's. An Apex is the same fight with
	several times the bar, and a Harbinger is the boss most teams never see. The
	Apex line names the Tank because the Tank is what it was written about: an
	Apex of anything else keeps its own kind's counter, which is still true of
	it. ANY_KIND marks a tier line that fits whatever the tier is riding.
]]
local ANY_KIND = "*"

local KIND_LINES: { [string]: string } = table.freeze({
	[Enums.Infected.Tank] = "BURN IT AND KEEP SHOOTING.",
	[Enums.Infected.Metallic] = "FIRE WON'T WORK. HIT IT AFTER IT CHARGES.",
	[Enums.Infected.BacteriaMonster] = "DON'T STAND STILL. BURN IT.",
})

local TIER_LINES: { [string]: { [string]: string } } = table.freeze({
	Apex = table.freeze({ [Enums.Infected.Tank] = "SAME TANK. SEVERAL TIMES THE HEALTH." }),
	Harbinger = table.freeze({ [ANY_KIND] = "THE RARE ONE. BRING EVERYTHING." }),
})

--[[ The four edges an arrival darkens: a strip of Background along each side
     of the screen, fading inward from the edge it hugs (the gradient's 0 end is
     the screen edge). `thumbs` marks the strips a touch screen leaves out,
     because its thumbstick and its buttons live under them and a pulse across
     them is a pulse across the player's thumbs. That is the left and right
     strips, and the bottom one too: it runs the full width, EdgeDepth deep, and
     Roblox's thumbstick sits in its left end while TouchController's pad
     stands ScreenMargin off its right. On touch an arrival darkens the top edge
     alone. ]]
local EDGES = table.freeze({
	table.freeze({ name = "Top", rotation = 90, thumbs = false }),
	table.freeze({ name = "Bottom", rotation = 270, thumbs = true }),
	table.freeze({ name = "Left", rotation = 0, thumbs = true }),
	table.freeze({ name = "Right", rotation = 180, thumbs = true }),
})

--[[ One boss, from the remote that announced it to the card it got, if any.
     The pool below is all of them there will ever be. ]]
type Entry = {
	phase: string, -- "free" | "resolving" | "waiting" | "showing"
	seq: number,
	kind: string,
	position: Vector3?,
	since: number, -- os.clock() when the remote arrived, for ResolveWindow
	title: string,
	tone: Color3,
	tape: string, -- the key into `tapes`
	line: string,
	count: number, -- how many of this boss the card is announcing
	rare: boolean,
	recard: boolean,
	ticket: Stage.Ticket?,
}

-- Arrivals of one boss, by title, for PackWindow.
type Pack = { count: number, lastAt: number }

local MarqueeController = {}

local player = Players.LocalPlayer
local trove = Trove.new()

local gui: ScreenGui
local root: Frame
-- The band and the line strip under it, slid and faded as one.
local card: Frame
local band: Frame
local nameLabel: TextLabel
local packLabel: TextLabel
local packPunch: UiMotion.Punch
local underline: Frame
local strip: Frame
local lineLabel: TextLabel
local edges: { Frame } = {}
local tapes: { [string]: Frame } = {}

local state = {
	visible = true,
	cinematic = false,
	seq = 0,
}

local entries: { Entry } = {}
for _ = 1, POOL_SIZE do
	local entry: Entry = {
		phase = "free",
		seq = 0,
		kind = "",
		position = nil,
		since = 0,
		title = "",
		tone = COLOR.Danger,
		tape = PLAIN,
		line = "",
		count = 1,
		rare = false,
		recard = false,
		ticket = nil,
	}
	table.insert(entries, entry)
end

local packs: { [string]: Pack } = {}

--[[ The card on screen. One at a time: every card asks for the same lane at the
     same priority, so Stage only ever lets one of them go. ]]
local show = {
	entry = nil :: Entry?,
	clock = 0,
	-- On the Focus band's pixels (Stage.sharesTop), as of when the card went up.
	shares = false,
	top = 0,
	-- How far home the card is, 0 to 1: slid in, or under Reduce Motion faded in.
	level = 0,
	inTime = 0,
	outAt = 0,
	outTime = 0,
	endAt = 0,
	leaving = false,
	outFrom = 1, -- the level it started leaving from
	edges = false, -- the arrival pulse is still running
	tape = nil :: Frame?,
	nameWidth = 0,
	typed = 0, -- graphemes in the name, for the typewriter
	nameDone = 0, -- when the name is out, which is when a ×N may land
	packShown = 1, -- the count the ×N says; 1 shows nothing
	packAt = -1, -- when the ×N first appeared, -1 for not yet
	line = false, -- whether this card has its line strip
	x = -1,
	-- How far the band hangs over the screen's two ends together, on a phone with a notch.
	past = 0,
	underlineWidth = -1,
}

--[[ Every animated transparency, written only when it changes — and compared
     against what was last WRITTEN, never read back: Roblox keeps these as
     32-bit floats, so 0.1 reads back as 0.100000001 and a read-and-compare
     would rewrite a band holding perfectly still on every frame of its hold.
     One animated transparency per Instance. Cleared when a card starts,
     because a card starts by writing all of them directly. ]]
local written: { [Instance]: number } = {}

-- ── small pieces ────────────────────────────────────────────────────────────

local function setFrameAlpha(frame: Frame, transparency: number)
	if written[frame] ~= transparency then
		written[frame] = transparency
		frame.BackgroundTransparency = transparency
	end
end

local function setTextAlpha(label: TextLabel, transparency: number)
	if written[label] ~= transparency then
		written[label] = transparency
		label.TextTransparency = transparency
	end
end

--[[ A line's width at a size, in the reference pixels the layer is drawn in. A
     conservative estimate if the service refuses: every face this measures
     runs under 0.6 em a glyph. ]]
local function textWidth(text: string, font: Enum.Font, size: number): number
	local ok, bounds = pcall(function()
		return TextService:GetTextSize(text, size, font, MEASURE_BOUND)
	end)
	if ok and typeof(bounds) == "Vector2" then
		return bounds.X
	end
	return #text * size * 0.6
end

--[[ The screen's width in reference pixels. Huge before the camera has a size,
     so a card asked for in the first frame of a client is laid out at its full
     size rather than squeezed for a screen that does not exist yet. ]]
local function screenWidth(): number
	local camera = Workspace.CurrentCamera
	if not camera or camera.ViewportSize.X <= 0 then
		return math.huge
	end
	return camera.ViewportSize.X / ScaleLayer.getFactor()
end

--[[ A method on another controller, if it is registered and has it. Every one
     this file talks to is optional — a missing camera costs the kick, a
     missing wave clock costs the fold — so nothing here may throw because one
     of them is absent. Returns whether the call happened, and its answer. ]]
local function callController(name: string, method: string, ...: any): (boolean, any)
	local controller = Registry.find(name)
	if controller and typeof(controller[method]) == "function" then
		local ok, result = pcall(controller[method], controller, ...)
		if ok then
			return true, result
		end
		warn(string.format("[MarqueeController] %s:%s failed: %s", name, method, tostring(result)))
	end
	return false, nil
end

--[[ Whether the player is on the touch scheme, which is the one that puts a
     thumbstick and a pad on the screen (see EDGES). Asked of InputController,
     which follows the player's last deliberate press; without it, a screen
     with touch and no mouse is a phone. ]]
local function onTouch(): boolean
	local ok, touch = callController("InputController", "isTouchScheme")
	if ok then
		return touch == true
	end
	return UserInputService.TouchEnabled and not UserInputService.MouseEnabled
end

local function lineFor(kind: string, tier: string?): string
	if tier then
		local byKind = TIER_LINES[tier]
		local line = if byKind then byKind[kind] or byKind[ANY_KIND] else nil
		if line then
			return line
		end
	end
	return KIND_LINES[kind] or ""
end

--[[ The living body of `kind` nearest `position`, within ResolveRadius, or nil.
     Walks the folder rather than listening to it: this runs only for the few
     frames after a boss arrives, and usually finds it on the first. ]]
local function findBoss(kind: string, position: Vector3): Model?
	local folder = Workspace:FindFirstChild("Infected")
	if not folder then
		return nil
	end
	local best: Model? = nil
	local nearest = MARQUEE.ResolveRadius
	for _, child in folder:GetChildren() do
		if
			child:IsA("Model")
			and child:GetAttribute(IA.Kind) == kind
			and child:GetAttribute(IA.IsDead) ~= true
		then
			local distance = (child:GetPivot().Position - position).Magnitude
			if distance <= nearest then
				best = child
				nearest = distance
			end
		end
	end
	return best
end

local function claimEntry(): Entry?
	for _, entry in entries do
		if entry.phase == "free" then
			return entry
		end
	end
	return nil
end

local function freeEntry(entry: Entry)
	entry.phase = "free"
	entry.ticket = nil
	entry.title = ""
	entry.position = nil
end

-- Anything being looked for, queued or shown. The frame loop's first question.
local function anyLive(): boolean
	for _, entry in entries do
		if entry.phase ~= "free" then
			return true
		end
	end
	return false
end

-- ── the card ────────────────────────────────────────────────────────────────

--[[ Takes the card down at once, wherever it had got to, and gives the strip
     back — which is the moment the boss bar waiting under it strikes on. ]]
local function finishCard()
	local entry = show.entry
	if not entry then
		return
	end
	show.entry = nil
	Stage.release(entry.ticket)
	freeEntry(entry)
	card.Visible = false
	show.edges = false
	for _, edge in edges do
		edge.Visible = false
	end
	packPunch:settle()
end

--[[ Starts the card leaving from wherever it has got to: at `at` on the card's
     clock, over `seconds`. A natural exit passes the time it was due rather
     than the frame that noticed, so the exit is measured from the schedule and
     a low frame rate cannot add a frame at each end of it. Once only: a cut
     arriving during a natural exit changes nothing. ]]
local function leave(at: number, seconds: number)
	if show.leaving then
		return
	end
	show.leaving = true
	show.outFrom = show.level
	show.outAt = at
	show.outTime = seconds
	show.endAt = at + seconds
end

--[[ Puts `entry`'s card up, at t = 0. Everything is laid out here, once — the
     sizes from whether this is a phone, the name's line from its measured
     width — and the frame loop only moves what moves. ]]
local function startCard(entry: Entry)
	local reduced = UiMotion.isReduced()
	local compact = Stage.isCompact()
	table.clear(written)

	show.entry = entry
	entry.phase = "showing"
	show.clock = 0
	show.shares = Stage.sharesTop()
	show.top = TopStack.top("Boss")
	show.level = 0
	show.leaving = false
	show.outFrom = 1
	show.inTime = if reduced then FEEL.ReducedFade else MARQUEE.SlideIn
	local hold = if entry.recard
		then MARQUEE.PackHold
		else MARQUEE.Hold + (if entry.rare then MARQUEE.RareExtra else 0)
	show.outAt = show.inTime + hold
	show.outTime = if reduced then FEEL.ReducedFade else MARQUEE.SlideOut
	show.endAt = show.outAt + show.outTime
	show.x = if reduced then 0 else 1

	--[[ The name at Display on a desktop and Heading on a phone — one step
	     smaller again only if it and the room its ×N needs would not fit across
	     the screen. The ×N hangs off the right of a CENTRED name, so its room is
	     reserved on both sides. HARBINGER BACTERIA MONSTER, the longest name the
	     game can make, fits at the first size on any screen the scale factor
	     allows; the step is for a window somebody has dragged narrow. ]]
	local room = screenWidth() - LAYOUT.ScreenMargin * 2
	local size = if compact then TEXT.Heading else TEXT.Display
	local nameWidth = textWidth(entry.title, FONT.Stencil, size)
	local packWidth = textWidth(PACK_SAMPLE, FONT.Stencil, size)
	if nameWidth + (packWidth + PACK_GAP) * 2 > room then
		size = if compact then TEXT.Large else TEXT.Heading
		nameWidth = textWidth(entry.title, FONT.Stencil, size)
		packWidth = textWidth(PACK_SAMPLE, FONT.Stencil, size)
	end
	show.nameWidth = nameWidth

	-- The name and its underline, centred together in the band above the tape.
	local bandHeight = if compact then MARQUEE.BandCompact else MARQUEE.BandHeight
	local stripHeight = if compact then MARQUEE.LineStripCompact else MARQUEE.LineStrip
	local block = size + UNDERLINE_GAP + MARQUEE.UnderlineHeight
	local nameTop = math.floor((bandHeight - MARQUEE.TapeHeight - block) / 2)

	--[[ Off the screen is the screen's width and what the band hangs over by as
	     well, or its end would still be standing in the notch's strip. ]]
	local margins = SafeArea.edges()
	show.past = margins.left + margins.right
	card.Size = UDim2.new(1, 0, 0, bandHeight + stripHeight)
	card.Position = UDim2.new(show.x, show.x * show.past, 0, show.top)
	band.Size = UDim2.new(1, 0, 0, bandHeight)
	band.BackgroundTransparency = 1

	nameLabel.Text = entry.title
	nameLabel.TextSize = size
	nameLabel.Size = UDim2.fromOffset(nameWidth + NAME_SLACK, size)
	nameLabel.Position = UDim2.new(0.5, 0, 0, nameTop)
	nameLabel.TextTransparency = 1
	nameLabel.MaxVisibleGraphemes = if reduced then -1 else 0
	show.typed = utf8.len(entry.title) or #entry.title
	show.nameDone = if reduced then 0 else MARQUEE.NameAt + show.typed * MARQUEE.TypeInterval

	underline.BackgroundColor3 = entry.tone
	underline.Position = UDim2.new(0.5, -nameWidth / 2, 0, nameTop + size + UNDERLINE_GAP)
	show.underlineWidth = if reduced then math.floor(nameWidth + 0.5) else 0
	underline.Size = UDim2.fromOffset(show.underlineWidth, MARQUEE.UnderlineHeight)
	underline.BackgroundTransparency = 1

	-- Its width was reserved above; it is only ever filled in.
	packLabel.Text = ""
	packLabel.TextSize = size
	packLabel.Size = UDim2.fromOffset(packWidth, size)
	packLabel.Position = UDim2.new(0.5, nameWidth / 2 + PACK_GAP + packWidth / 2, 0, nameTop + size / 2)
	packLabel.TextTransparency = 1
	packPunch:settle()
	show.packShown = 1
	show.packAt = -1

	local tape = tapes[entry.tape] or tapes[PLAIN]
	for _, other in tapes do
		other.Visible = other == tape
	end
	tape.BackgroundTransparency = 1
	show.tape = tape

	-- A re-card has no line: the first card already said how to fight it.
	show.line = entry.line ~= "" and not entry.recard
	strip.Position = UDim2.fromOffset(0, bandHeight)
	strip.Size = UDim2.new(1, 0, 0, stripHeight)
	strip.BackgroundTransparency = 1
	strip.Visible = show.line
	lineLabel.Position = UDim2.new(0.5, 0, 0, bandHeight + stripHeight / 2)
	lineLabel.Size = UDim2.new(1, -LAYOUT.ScreenMargin * 2, 0, stripHeight)
	lineLabel.Text = if show.line then entry.line else ""
	lineLabel.TextSize = if compact then TEXT.Small else TEXT.Body
	lineLabel.TextTransparency = 1

	--[[ t 0.00: the arrival. The sound always; the dark edge pulse and the
	     camera kick only with motion — the camera checks the screen shake
	     setting itself. ]]
	show.edges = not reduced
	local touch = onTouch()
	for index, edge in edges do
		edge.BackgroundTransparency = 1
		edge.Visible = show.edges and not (touch and EDGES[index].thumbs)
	end
	card.Visible = true

	UiSound.play(CUE.BossArrive)
	if not reduced then
		callController("CameraController", "addTrauma", MARQUEE.Trauma)
	end
end

--[[ One frame of the card on screen. Its ticket is asked first: a cut slides it
     out (where the strip shares the Focus band it simply goes, because what
     cut it is landing on these same pixels), and a ticket Stage has taken
     back ends it now. ]]
local function stepCard(dt: number)
	local entry = show.entry
	if not entry then
		return
	end
	local answer = Stage.state(entry.ticket)
	if answer ~= "go" and answer ~= "cut" then
		finishCard()
		return
	end
	--[[ Where the strip shares the Focus band the countdown is the same pixels
	     as this card, and it takes its band without asking anybody
	     (Stage.occupy) — the finale's countdown appearing (at forty seconds with
	     an extraction, thirty without) is the one way it can arrive over a card
	     that is already up. The card yields to it. Asked by sharesTop, not by
	     the phone layout: a 540-pixel tablet draws the desktop card, and the
	     desktop card lands squarely on the countdown's caption there. ]]
	local displaced = show.shares and select(2, callController("WaveController", "isCountdownShown")) == true
	if answer == "cut" or displaced then
		if show.shares then
			finishCard()
			return
		end
		leave(show.clock, MOTION.FastOut)
	end

	show.clock += dt
	local t = show.clock
	if not show.leaving and t >= show.outAt then
		leave(show.outAt, show.outTime)
	end

	local reduced = UiMotion.isReduced()
	local level
	if show.leaving then
		local a = UiMotion.alpha(t - show.outAt, show.outTime)
		level = show.outFrom * (1 - (if reduced then a else UiMotion.ease.inQuad(a)))
	else
		local a = UiMotion.alpha(t, show.inTime)
		level = if reduced then a else UiMotion.ease.outQuad(a)
	end
	show.level = level
	--[[ Slid in from the right, or under Reduce Motion standing still and faded:
	     `presence` is how much of the card can be seen wherever it is. ]]
	local x = if reduced then 0 else 1 - level
	local presence = if reduced then level else 1
	if x ~= show.x then
		show.x = x
		card.Position = UDim2.new(x, x * show.past, 0, show.top)
	end

	setFrameAlpha(band, 1 - (1 - MARQUEE.BandAlpha) * presence)
	local tape = show.tape
	if tape then
		setFrameAlpha(tape, 1 - (1 - STRIPE.Transparency) * presence)
	end

	--[[ 0.00-0.45: the edges darken and come back. Background, never red — red
	     on this screen is damage, and an edge flushing red reads as being hit. ]]
	if show.edges then
		local a = UiMotion.alpha(t, MARQUEE.EdgeTime)
		if a >= 1 or reduced then
			show.edges = false
			for _, edge in edges do
				edge.Visible = false
			end
		else
			local pulse = 1 - (1 - MARQUEE.EdgePeak) * math.sin(math.pi * a)
			for _, edge in edges do
				setFrameAlpha(edge, pulse)
			end
		end
	end

	-- 0.10: the name types on, and its underline draws left to right under it.
	setTextAlpha(nameLabel, 1 - presence)
	if reduced or t >= MARQUEE.NameAt then
		UiMotion.typeOn(nameLabel, t - MARQUEE.NameAt, TYPE_RATE, show.typed)
	end
	local drawn = if reduced
		then 1
		else UiMotion.ease.outQuad(UiMotion.alpha(t - MARQUEE.NameAt, MARQUEE.UnderlineTime))
	local width = math.floor(show.nameWidth * drawn + 0.5)
	if width ~= show.underlineWidth then
		show.underlineWidth = width
		underline.Size = UDim2.fromOffset(width, MARQUEE.UnderlineHeight)
	end
	setFrameAlpha(underline, 1 - presence)

	--[[ The pack: a ×N stamped beside the name once the name is out — at once
	     when a second boss walks in while this card is up, or as the re-card's
	     own beat. It always gets PackHold on screen before the card goes, so a
	     second Tank arriving late in the hold is read rather than glimpsed. ]]
	if entry.count > show.packShown and t >= show.nameDone and not show.leaving then
		show.packShown = entry.count
		packLabel.Text = "×" .. tostring(entry.count)
		if show.packAt < 0 then
			show.packAt = t
		end
		packPunch:kick(MARQUEE.PackPunch, MARQUEE.PackPunchTime)
		UiSound.play(CUE.Stamp)
		local wanted = t + MARQUEE.PackHold
		if wanted > show.outAt then
			Stage.extend(entry.ticket, wanted - show.outAt)
			show.outAt = wanted
			show.endAt = wanted + show.outTime
		end
	end
	packPunch:step(dt)
	if show.packAt >= 0 then
		setTextAlpha(packLabel, 1 - presence * UiMotion.alpha(t - show.packAt, MOTION.FastIn))
	end

	-- 0.45: the line fades in on its strip under the band.
	if show.line then
		local shown = presence * UiMotion.alpha(t - MARQUEE.LineAt, MOTION.Normal)
		setFrameAlpha(strip, 1 - (1 - MARQUEE.LineStripAlpha) * shown)
		setTextAlpha(lineLabel, 1 - shown)
	end

	if t >= show.endAt then
		finishCard()
	end
end

-- ── the queue ───────────────────────────────────────────────────────────────

--[[
	A boss whose name is known: decide what it gets.

	  1. Its own wave's poster, if one is up and young enough (the fold).
	  2. A ×N on the card for the same boss, if that card is up and not leaving.
	  3. A higher count on the card for the same boss that is still queued.
	  4. Its own card — the whole thing for a first arrival, the short re-card
	     for the second and third of a pack — which waits its turn on Stage.
]]
local function dispatch(entry: Entry, model: Model?)
	local definition = InfectedConfig.get(entry.kind)
	local tier = if model then InfectedConfig.elite(model:GetAttribute(IA.Elite) :: any) else nil
	local name = if definition then definition.displayName else entry.kind
	if tier then
		name = tier.titlePrefix .. " " .. name
	end
	local title = string.upper(name)
	entry.title = title
	entry.tone = if tier then tier.outlineColor else COLOR.Danger
	entry.tape = if tier and tapes[tier.id] then tier.id else PLAIN
	entry.rare = tier ~= nil and tier.id == GameModeConfig.RareFinale.Tier
	entry.line = lineFor(entry.kind, if tier then tier.id else nil)
	entry.recard = false

	--[[ Keyed by the whole title, not the kind: an Apex Tank and a plain one are
	     two different announcements, and APEX TANK ×2 for one of each would be
	     a lie about the harder of the two. ]]
	local now = os.clock()
	local pack = packs[title]
	if not pack then
		pack = { count = 0, lastAt = -math.huge }
		packs[title] = pack
	end
	if now - pack.lastAt <= MARQUEE.PackWindow then
		pack.count += 1
	else
		pack.count = 1
	end
	pack.lastAt = now
	entry.count = pack.count

	local text = if entry.line ~= "" then title .. " · " .. entry.line else title
	local asked, folded = callController("WaveController", "foldBossLine", text, entry.tone)
	if asked and folded == true then
		freeEntry(entry)
		return
	end

	local current = show.entry
	if current and current.title == title and not show.leaving then
		current.count = pack.count
		freeEntry(entry)
		return
	end
	for _, other in entries do
		if other ~= entry and other.phase == "waiting" and other.title == title then
			other.count = pack.count
			freeEntry(entry)
			return
		end
	end

	entry.recard = pack.count > 1
	local hold = if entry.recard
		then MARQUEE.PackHold
		else MARQUEE.Hold + (if entry.rare then MARQUEE.RareExtra else 0)
	local ticket = Stage.request("Top", MOMENT.Priority.Boss, hold + TICKET_EXTRA, CARD_REQUEST)
	if Stage.state(ticket) == "drop" then
		Stage.release(ticket)
		freeEntry(entry)
		return
	end
	state.seq += 1
	entry.seq = state.seq
	entry.ticket = ticket
	entry.phase = "waiting"
end

-- Bosses still being looked for: found, or out of time to look.
local function stepResolving()
	local now = os.clock()
	for _, entry in entries do
		if entry.phase == "resolving" then
			local position = entry.position
			local model = if position then findBoss(entry.kind, position) else nil
			if model or not position or now - entry.since >= MARQUEE.ResolveWindow then
				dispatch(entry, model)
			end
		end
	end
end

--[[ The queued cards. One that Stage dropped (it waited past MaxWait), cut (a
     Focus moment took the band first) or forgot never shows. With no card up,
     the oldest one that has been let go is put up. ]]
local function stepQueue()
	local ready: Entry? = nil
	for _, entry in entries do
		if entry.phase == "waiting" then
			local answer = Stage.state(entry.ticket)
			if answer == "go" then
				if ready == nil or entry.seq < ready.seq then
					ready = entry
				end
			elseif answer ~= "wait" then
				Stage.release(entry.ticket)
				freeEntry(entry)
			end
		end
	end
	if not ready or show.entry then
		return
	end
	--[[ stepCard's yield, asked before the card goes up rather than on its
	     first frame. Where the strip shares the Focus band, a card queued
	     behind the cleared card is let go the moment that card gives the band
	     back — and the breather's countdown takes it a few lines later in the
	     same WaveController frame, as an occupant, which never takes back a
	     ticket that has already gone. Put up, the card would be displaced on
	     its next frame without a pixel of it on screen: the BossArrive sting
	     and the camera kick for nothing. So it goes quietly instead, with no
	     sound, edges or kick: the ticket back, the entry free. The boss bar
	     waiting on the strip strikes on under its own cap, as it does for any
	     card the countdown kept out. ]]
	if Stage.sharesTop() and select(2, callController("WaveController", "isCountdownShown")) == true then
		Stage.release(ready.ticket)
		freeEntry(ready)
		return
	end
	startCard(ready)
end

--[[ Everything, at once: the card on screen, every card queued behind it and
     every boss still being looked for. Each ticket goes back to Stage. ]]
local function clearAll()
	finishCard()
	for _, entry in entries do
		if entry.phase == "waiting" then
			Stage.release(entry.ticket)
		end
		freeEntry(entry)
	end
end

local function applyEnabled()
	if gui then
		gui.Enabled = state.visible and not state.cinematic
	end
end

-- ── remotes and the frame loop ──────────────────────────────────────────────

local function onDirectorEvent(message: any)
	if typeof(message) ~= "table" or message.kind ~= BOSS_EVENT then
		return
	end
	-- Under the menu or a chapter card there is nobody to show a card to.
	if not state.visible or state.cinematic then
		return
	end
	--[[ Nor on the infected side of a Versus match. DirectorEvent goes to every
	     client, and Versus keeps its boss waves, so a ghost picking a class
	     would get the survivors' card for the Tank fighting on its own side:
	     how to kill it, the sting, the edges and the kick. No card at all, then,
	     not a quieter one. VersusRole is the server's word on the side, on the
	     Player, so a player who joined mid-match reads it as surely as one who
	     was there for the assignment. It outlives a match, though — the sides
	     are kept for the next one on the same server, and a Classic round in
	     between still has them — so the mode is asked first, or the half that
	     finished a match infected would face every Tank of the co-op rounds
	     after it with no card. Asked as each boss arrives, so a half-time swap
	     is answered by the next one. ]]
	if
		Workspace:GetAttribute(Attributes.Game.Mode) == GameModeConfig.Modes.Versus
		and player:GetAttribute(Attributes.Player.VersusRole) == Enums.Team.Infected
	then
		return
	end
	local payload = message.payload
	if typeof(payload) ~= "table" then
		return
	end
	local kind = payload.kind
	if typeof(kind) ~= "string" or InfectedConfig.PeakBosses[kind] ~= true then
		return
	end
	local entry = claimEntry()
	if not entry then
		return
	end
	entry.kind = kind
	entry.since = os.clock()
	entry.phase = "resolving"
	local position = payload.position
	if typeof(position) ~= "Vector3" then
		-- Nowhere to look: the plain name, now.
		dispatch(entry, nil)
		return
	end
	entry.position = position
	local model = findBoss(kind, position)
	if model then
		dispatch(entry, model)
	end
end

local function update(dt: number)
	if not show.entry and not anyLive() then
		return
	end
	stepResolving()
	stepCard(dt)
	stepQueue()
end

-- ── construction ────────────────────────────────────────────────────────────

-- One length of tape in `tone`, along the band's bottom edge, hidden until a card wants it.
local function buildTape(key: string, tone: Color3): Frame
	local tape = Widgets.hazardBand(band, "Tape" .. key, MARQUEE.TapeHeight, tone)
	tape.AnchorPoint = Vector2.new(0, 1)
	tape.Position = UDim2.fromScale(0, 1)
	tape.BackgroundTransparency = 1
	tape.Visible = false
	return tape
end

local function build()
	local screen = Instance.new("ScreenGui")
	screen.Name = "FL_Marquee"
	screen.ResetOnSpawn = false
	screen.IgnoreGuiInset = true
	--[[ Over the HUD, the wave poster and the touch pad, under the crosshair:
	     see UITheme.DisplayOrder.Marquee. Nothing on it is Active, and nothing
	     on it can be selected, so it never takes a tap, a click or a D-pad
	     press from anything beneath it. ]]
	screen.DisplayOrder = UITheme.DisplayOrder.Marquee
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screen.Parent = player:WaitForChild("PlayerGui")
	trove:add(screen)
	gui = screen
	applyEnabled()

	root = ScaleLayer.new(screen, "Scaled")

	-- ── the edges: darkest at the screen's edge, clear by the inner end ──
	--[[ The screen's edge is the glass's, which on a phone with a notch is past
	     where this screen stops, so the four hang in a frame that reaches it. ]]
	local rim = Widgets.frame(root, "Rim", COLOR.Background, 1)
	rim.Size = UDim2.fromScale(1, 1)
	SafeArea.cover(rim)
	local fade = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.5, 0.7),
		NumberSequenceKeypoint.new(1, 1),
	})
	for index, side in EDGES do
		local edge = Widgets.frame(rim, "Edge" .. side.name, COLOR.Background, 1)
		if side.name == "Top" then
			edge.Size = UDim2.new(1, 0, 0, MARQUEE.EdgeDepth)
		elseif side.name == "Bottom" then
			edge.AnchorPoint = Vector2.new(0, 1)
			edge.Position = UDim2.fromScale(0, 1)
			edge.Size = UDim2.new(1, 0, 0, MARQUEE.EdgeDepth)
		elseif side.name == "Left" then
			edge.Size = UDim2.new(0, MARQUEE.EdgeSide, 1, 0)
		else
			edge.AnchorPoint = Vector2.new(1, 0)
			edge.Position = UDim2.fromScale(1, 0)
			edge.Size = UDim2.new(0, MARQUEE.EdgeSide, 1, 0)
		end
		edge.Visible = false
		local gradient = Instance.new("UIGradient")
		gradient.Rotation = side.rotation
		gradient.Transparency = fade
		gradient.Parent = edge
		edges[index] = edge
	end

	-- ── the card ──
	card = Widgets.frame(root, "Card", COLOR.Background, 1)
	card.Position = UDim2.fromScale(1, 0)
	card.Size = UDim2.new(1, 0, 0, MARQUEE.BandHeight + MARQUEE.LineStrip)
	-- Over the edges, which run under its two ends.
	card.ZIndex = 2
	card.Visible = false

	--[[ What the band, its tape and the line's strip are drawn on: the card's
	     box, and on past both its ends to the glass. The words are the card's
	     own instead, so they stay centred on the safe area, under the clock,
	     where a notch at one end only puts the middle of the glass elsewhere. ]]
	local ground = Widgets.frame(card, "Ground", COLOR.Background, 1)
	ground.Size = UDim2.fromScale(1, 1)
	SafeArea.cover(ground, { left = true, right = true })

	band = Widgets.frame(ground, "Band", COLOR.Background, 1)
	band.Size = UDim2.new(1, 0, 0, MARQUEE.BandHeight)

	--[[ One tape per colour a card can be, built once: the hazard band bakes
	     its colour into its stripe sequence, so re-tinting one would mean
	     rebuilding the sequence every card. Every tier there is gets its own,
	     so a tier added to InfectedConfig arrives with its tape. ]]
	tapes[PLAIN] = buildTape(PLAIN, COLOR.Danger)
	for id, tier in InfectedConfig.EliteTiers do
		tapes[id] = buildTape(id, tier.outlineColor)
	end

	underline = Widgets.frame(card, "Underline", COLOR.Danger, 1)
	Widgets.round(underline)

	nameLabel = Widgets.label(card, "Name", FONT.Stencil, TEXT.Display, COLOR.TextPrimary)
	nameLabel.AnchorPoint = Vector2.new(0.5, 0)
	nameLabel.TextXAlignment = Enum.TextXAlignment.Center
	nameLabel.TextTransparency = 1

	--[[ Centred on its own box, so the punch swells it from its middle rather
	     than from a corner. ]]
	packLabel = Widgets.label(card, "Pack", FONT.Stencil, TEXT.Display, COLOR.Danger)
	packLabel.AnchorPoint = Vector2.new(0.5, 0.5)
	packLabel.TextXAlignment = Enum.TextXAlignment.Center
	packLabel.TextTransparency = 1
	local packScale = Instance.new("UIScale")
	packScale.Parent = packLabel
	packPunch = UiMotion.Punch.new(packScale)

	strip = Widgets.frame(ground, "LineStrip", COLOR.Background, 1)
	-- Placed over the strip by startCard, which knows how tall the band is.
	lineLabel = Widgets.label(card, "Line", FONT.Body, TEXT.Body, COLOR.TextSecondary)
	lineLabel.AnchorPoint = Vector2.new(0.5, 0.5)
	lineLabel.TextXAlignment = Enum.TextXAlignment.Center
	lineLabel.TextTransparency = 1
end

-- ── public API ──────────────────────────────────────────────────────────────

--[[ False while the main menu or its results poster is up (MainMenuController's
     pushSuppression). The card goes with the HUD it belongs to: a boss card
     means nothing over a scoreboard. Whatever was showing or queued is dropped
     and its ticket given back, rather than played to nobody. ]]
function MarqueeController:setVisible(value: boolean)
	state.visible = value ~= false
	applyEnabled()
	if not state.visible then
		clearAll()
	end
end

--[[ True while OverlayController shows a full-frame card. Everything goes at
     once and gives its ticket back; WaveController's Stage.clear will have cut
     them all anyway, and this does not wait a frame to notice. ]]
function MarqueeController:setCinematic(value: boolean)
	state.cinematic = value == true
	applyEnabled()
	if state.cinematic then
		clearAll()
	end
end

--[[ Where the card that is up ends, in px from the top of the screen, or nil while none is.
     For the Campaign's own card, which says what to do next and goes down under this one for
     as long as it stands (UI/CampaignController). ]]
function MarqueeController:getFoot(): number?
	return if show.entry then show.top + card.Size.Y.Offset else nil
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

function MarqueeController:init()
	build()
end

function MarqueeController:start()
	trove:connect(Remotes.Event.DirectorEvent.OnClientEvent, onDirectorEvent)
	--[[ A round ending takes every card with it, and its packs: the first Tank
	     of the next round is never a ×2 of the last one of this. ]]
	trove:connect(Remotes.Event.RoundEnded.OnClientEvent, function()
		clearAll()
		table.clear(packs)
	end)
	trove:connect(RunService.RenderStepped, update)
end

function MarqueeController:destroy()
	clearAll()
	trove:destroy()
end

Registry.register("MarqueeController", MarqueeController)

return MarqueeController
