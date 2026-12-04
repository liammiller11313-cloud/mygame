--!strict
--[[
	LastTen — LAST TEN: the lobby clock's last ten seconds, and the lights going
	out as the round starts.

	The countdown used to be a number that changed colour at ten and otherwise
	went down in silence, and the round arrived as the menu disappearing out
	from under it. The last ten seconds are the only ones anybody actually
	counts, so they are counted out loud now — every player in the lobby hears
	the same tick on the same second — and the game's name becomes the
	transition into every round: the bulb behind the menu goes out on zero.

	── THE SECONDS ─────────────────────────────────────────────────────────────
	Two views of one clock change on ONE whole-second edge: the menu's big
	number (MainMenuController's lobbyBig) and the chip that follows a player
	over the shop and the loadout screen (UI/LobbyClock). MainMenuController's
	updateCountdown works the second out once a frame and hands it to step(),
	which draws the number's beat and passes the same second on to the chip —
	two clocks reading the server time separately can straddle an edge.

	    above 10   nothing new (MENU.COUNTDOWN_URGENT, the menu's own threshold)
	    10 to 4    the number punches TickPunch -> 1 over PunchDecay, growing
	               from its right-middle; UI.ClockTick
	    3, 2, 1    FinalPunch and UI.ClockTickFinal. A BandHeight hazard tape
	               draws in under the number over BandDraw and then crawls; on
	               the chip a ChipBand tape, an AccentBright stroke, and the fill
	               flashes PanelRaised on each tick
	    0          FinalPunch and UI.Slam (no Slam under the map vote's card —
	               see UNDER THE MAP VOTE)

	A tick is a second that went down by exactly ONE while LobbyClock is armed.
	A re-stamp is not a second passing — a player joining a full server pulls
	the clock from fifteen to eight, a change of mode puts it back to twenty —
	so a jump of any other size is drawn and nothing else: no tick and no
	punch. The menu opening on a running clock is not a second passing either.
	The tape is a state rather than an event, so it follows the number however
	the number got there.

	── LIGHTS OUT ──────────────────────────────────────────────────────────────
	PowerDownLead before zero the bulb behind the menu (UI/MenuBackdrop) powers
	down — two dips, then a sag to PowerFloor over PowerDownTime — and UI.Slam
	lands on zero in the dark. RoundState Starting then closes the menu, which
	takes the backdrop off with it; the next open's intro switches the room
	back on.

	If the menu is still open Recover after the lights went, nothing came for
	it — the countdown was cancelled, the server could not start the round, or
	this player is not in it — and the bulb is ignited back to full over
	IgniteTime. A countdown that visibly restarts (the clock re-stamped back up
	past the lead) brings them back at once instead of making anybody wait.

	Nothing here writes LIGHT, its rule, or PLAY's chrome. They follow the bulb
	through the coupling in UI/MenuIntro and UI/MenuFeel, and updateFlicker
	stays the only thing that writes LIGHT.

	The lights are left alone while the title's own intro is playing: that is
	the bulb being scripted ON, and a power-down on top of it would be two
	people at the switch — a skip would then switch it straight back on.

	── UNDER THE MAP VOTE ──────────────────────────────────────────────────────
	On a fresh server, and in every lobby after a wipe, the map vote opens as
	the countdown starts and runs as long as it does, so its card (DisplayOrder
	Vote, over a nearly opaque scrim) is over the menu for the whole of it. The
	chip is the one view of this clock above the card, so the ticks stay: they
	are what it is showing. But nothing of the menu shows through. The zero is
	silent, because RoundService finishes the vote as the round starts and the
	winner beat (UI/VoteWinner) lands a server step and the latency after zero —
	its TubeStrike and its WaveCleared sting on top of a Slam is three cues on
	one beat, and the sting is the one that says what happens next. A card
	still holding a result that landed before zero (a vote settled late in the
	count) gets the same silent zero: its sting has already said what comes
	next, and the chip still flashes the zero. And the lights stay up: a
	power-down under that scrim is a sag nobody sees. A card that closes inside
	the lead lets them go then, so the lights still go out where anybody can
	watch them; one that closes after zero leaves them be.

	── REDUCE MOTION ───────────────────────────────────────────────────────────
	No punch, no draw and no crawl: the tape is simply there. The ticks, the
	Slam, the tape itself, the chip's stroke and flash, and the lights going
	down all stay, because they are what says the round is about to start. The
	bulb is already steady under Reduce Motion (UI/MenuIntro pushes setSteady),
	so its power-down is a smooth sag with no dips.

	── PURE ────────────────────────────────────────────────────────────────────
	No ScreenGui and no loop. MainMenuController steps step() from its one
	RenderStepped while the menu is open; the only instances made here are the
	tape (built hidden, once) and the number's UIScale. A frame outside the
	last seconds is a comparison and nothing else.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AudioConfig = require(Shared.Config.AudioConfig)
local Registry = require(Shared.Util.Registry)
local UITheme = require(Shared.Config.UITheme)

local LobbyClock = require(script.Parent.LobbyClock)
local MENU = require(script.Parent.MainMenuLayout)
local UiMotion = require(script.Parent.UiMotion)
local UiSound = require(script.Parent.UiSound)
local Widgets = require(script.Parent.Widgets)

local COLOR = UITheme.Color
local STRIPE = UITheme.Stripe
local TEN = UITheme.LastTen

local CUE = AudioConfig.UI

local ease = UiMotion.ease
local alpha = UiMotion.alpha

-- ── tuning that is this module's own ────────────────────────────────────────

--[[ How long the tape under the number is: half the title's rule, so it reads
     as a mark under one number rather than as a second rule across the panel.
     Right-aligned, like everything in the lobby stack, so it sits under the
     digit and runs away from it. ]]
local TAPE_WIDTH = 150

--[[ Between the tape and the foot of the number's line, which is where the
     caption starts. The number is vertically centred in its line, so its
     digits stand well clear of the bottom of it. ]]
local TAPE_LIFT = 4

--[[
	One stripe of the tape, as a distance in its gradient's Offset — the same
	derivation as Widgets' shutter crawl.

	The tape is STRIPE.Count bands of alternating light and dark laid along a
	gradient turned STRIPE.Rotation degrees, so one stripe (a light band and the
	dark one after it) is 2 / Count of the gradient's length along that turned
	axis, and Offset.X moves the gradient along the band's own width, which makes
	the same stripe 1 / cos(Rotation) longer measured that way. A crawl that
	wraps at exactly that lands the pattern on itself, so it never jumps.
]]
local TAPE_STRIPE = (2 / STRIPE.Count) / math.max(math.abs(math.cos(math.rad(STRIPE.Rotation))), 0.05)

--[[ How far past the lead the clock has to be put back before the lights come
     back at once. Remaining time only ever falls on a running clock, so any
     rise is a re-stamp; the margin is there so that a correction of the
     synced server clock by a few milliseconds is not mistaken for one. ]]
local RESTAMP_MARGIN = 0.5

-- ── types ───────────────────────────────────────────────────────────────────

export type Refs = {
	--[[ MainMenuController's lobbyBig: right-aligned, and anchored at its
	     right-middle so the punch grows out of the digit. ]]
	number: TextLabel,
	-- The tape, from LastTen.tape, built before the number so it draws under it.
	tape: Frame,
}

local LastTen = {}
LastTen.__index = LastTen

export type LastTen = typeof(setmetatable(
	{} :: {
		number: TextLabel,
		punch: UiMotion.Punch,
		tape: Frame,
		gradient: UIGradient?,

		-- The second last drawn, or -1 while there is no running clock.
		shown: number,
		-- The clock is in its last seconds and the tape is up.
		final: boolean,
		-- Seconds since the tape went up.
		since: number,
		-- What the tape was last drawn at, so nothing is written twice.
		drawnWidth: number,
		drawnCrawl: number,

		-- Seconds of menu, advanced by step: what Recover is measured on.
		clock: number,
		-- The lights are down, and when they went.
		down: boolean,
		downAt: number,
		-- Lights out has already happened for this countdown.
		spent: boolean,
	},
	LastTen
))

-- ── small helpers ───────────────────────────────────────────────────────────

--[[ Calls a method on another controller if it exists, without caring whether
     it does. A client with no backdrop still gets its ticks and its tape; there
     is only no bulb to put out. The house form, so audit check 36 holds every
     method named here to one that was actually written. ]]
local function callController(name: string, method: string, ...: any)
	local controller = Registry.find(name)
	if controller and typeof(controller[method]) == "function" then
		pcall(controller[method], controller, ...)
	end
end

--[[
	Where the crawl is, `seconds` after it started: an Offset.X that walks the
	stripes leftward at BandCrawl and wraps one stripe at a time.

	Leftward, against the spec's +0.25, on purpose. A rotated gradient holds its
	end colours past its ends, so whichever way the stripes move, the end they
	move away from grows a sliver of solid colour until the wrap. Moving left,
	that end is the right one and the colour is the tape's dark half, which
	disappears into the panel behind it; moving right it would be a yellow wedge
	at the far end of the tape, growing and snapping back every stripe.

	0 under Reduce Motion: the tape holds still.
]]
local function crawlAt(seconds: number): number
	if UiMotion.isReduced() or seconds <= 0 then
		return 0
	end
	return -((seconds * TEN.BandCrawl) % TAPE_STRIPE)
end

--[[ The tape, drawn at this frame: how much of it the clip shows (it draws in
     from the right, under the digit) and where its stripes have crawled to.
     Returns the crawl, which the chip's tape follows in step. ]]
local function drawTape(self: LastTen): number
	local width = TAPE_WIDTH
	if not UiMotion.isReduced() then
		width = math.floor(TAPE_WIDTH * ease.outQuad(alpha(self.since, TEN.BandDraw)) + 0.5)
	end
	if self.drawnWidth ~= width then
		self.drawnWidth = width
		self.tape.Size = UDim2.fromOffset(width, TEN.BandHeight)
	end
	-- It crawls once it is all there.
	local crawl = crawlAt(self.since - TEN.BandDraw)
	local gradient = self.gradient
	if gradient and self.drawnCrawl ~= crawl then
		self.drawnCrawl = crawl
		gradient.Offset = Vector2.new(crawl, 0)
	end
	return crawl
end

-- Up, from nothing, or down and put back to its start.
local function showTape(self: LastTen, on: boolean)
	self.final = on
	self.since = 0
	self.tape.Visible = on
	if not on then
		self.drawnWidth = 0
		self.tape.Size = UDim2.fromOffset(0, TEN.BandHeight)
		local gradient = self.gradient
		if gradient and self.drawnCrawl ~= 0 then
			self.drawnCrawl = 0
			gradient.Offset = Vector2.zero
		end
	end
end

--[[ A second went down by one: the punch and the cue for it. Zero is the
     Slam, three to one the heavier tick, the rest the plain one — and a zero
     under the map vote's card has no cue at all (UNDER THE MAP VOTE). ]]
local function tick(self: LastTen, whole: number, voteOpen: boolean)
	if whole > TEN.Final then
		UiSound.play(CUE.ClockTick)
		self.punch:kick(TEN.TickPunch, TEN.PunchDecay)
		return
	end
	if whole > 0 then
		UiSound.play(CUE.ClockTickFinal)
	elseif not voteOpen then
		UiSound.play(CUE.Slam)
	end
	self.punch:kick(TEN.FinalPunch, TEN.PunchDecay)
end

-- ── the API ─────────────────────────────────────────────────────────────────

--[[
	The tape under the number, built hidden. MainMenuController calls this in
	buildLobby BEFORE it makes the number, so the number draws over the tape on
	the frame a punch carries it down across it: the lobby panel is
	Sibling-ordered, and siblings at one ZIndex draw in the order they were made.

	It hangs from the panel's right edge, TAPE_LIFT above `bottom` — the foot of
	the number's line, in the panel's own pixels. It is a clip that draws in
	from that corner, holding a tape of its full length: a gradient stretched as
	its frame widens would squeeze its stripes like an accordion, so the tape
	never changes size, only how much of it shows does.
]]
function LastTen.tape(parent: GuiObject, bottom: number): Frame
	local clip = Widgets.frame(parent, "LastTenTape", COLOR.Background, 1)
	clip.AnchorPoint = Vector2.new(1, 1)
	clip.Position = UDim2.new(1, 0, 0, bottom - TAPE_LIFT)
	clip.Size = UDim2.fromOffset(0, TEN.BandHeight)
	clip.ClipsDescendants = true
	clip.Visible = false

	local band = Widgets.hazardBand(clip, "Tape", TEN.BandHeight)
	band.AnchorPoint = Vector2.new(1, 0)
	band.Position = UDim2.fromScale(1, 0)
	band.Size = UDim2.fromOffset(TAPE_WIDTH, TEN.BandHeight)
	return clip
end

--[[ Takes the number and its tape as MainMenuController built them, and gives
     the number the UIScale its punch drives. Writes nothing else until the
     clock is in its last ten seconds. ]]
function LastTen.new(refs: Refs): LastTen
	local scale = Instance.new("UIScale")
	scale.Name = "Punch"
	scale.Parent = refs.number

	return setmetatable({
		number = refs.number,
		punch = UiMotion.Punch.new(scale),
		tape = refs.tape,
		gradient = refs.tape:FindFirstChildWhichIsA("UIGradient", true),
		shown = -1,
		final = false,
		since = 0,
		drawnWidth = 0,
		drawnCrawl = 0,
		clock = 0,
		down = false,
		downAt = 0,
		spent = false,
	}, LastTen) :: any
end

--[[
	One frame, from the menu's RenderStepped while it is open — every frame,
	counting or not, because the lights' backstop has to run on a clock that
	stopped.

	`whole` is the second both views show, or -1 when the menu is not showing a
	running clock. `remaining` is the unrounded time to zero on the same
	stamp. `introPlaying` is UI/MenuIntro's isPlaying: the lights are not
	touched while the title is being switched on. `voteOpen` is the map vote's
	card being over the menu (MainMenuController's state.voteOpen, which the
	vote pushes as the card shows and goes, its result's hold included): the
	zero is silent and the lights are not touched under it.
]]
function LastTen.step(
	self: LastTen,
	dt: number,
	whole: number,
	remaining: number,
	introPlaying: boolean,
	voteOpen: boolean
)
	self.clock += dt
	local armed = whole >= 0 and LobbyClock.isRunning()

	local ticked = false
	if whole ~= self.shown then
		local fell = self.shown - whole == 1
		self.shown = whole
		if armed and fell and whole <= MENU.COUNTDOWN_URGENT then
			ticked = true
			tick(self, whole, voteOpen)
		end
	end

	local final = armed and whole <= TEN.Final
	if final ~= self.final then
		showTape(self, final)
	elseif final then
		self.since += dt
	end
	local crawl = if final then drawTape(self) else 0

	if armed then
		self.punch:step(dt)
	else
		-- A clock that stopped mid-punch is left at rest, not half-grown.
		self.punch:settle()
	end

	--[[ The chip, from the same second. It is a second view of this clock, so
	     it is told what to show rather than left to work it out. ]]
	if whole >= 0 then
		LobbyClock.update(dt, whole, ticked and whole <= TEN.Final, if final then crawl else nil)
	end

	-- LIGHTS OUT, once a countdown, from the lead to zero.
	local restamped = armed and remaining > TEN.PowerDownLead + RESTAMP_MARGIN
	if restamped then
		self.spent = false
	end
	if
		not self.spent
		and armed
		and not introPlaying
		and not voteOpen
		and remaining > 0
		and remaining <= TEN.PowerDownLead
	then
		self.spent = true
		self.down = true
		self.downAt = self.clock
		callController("MenuBackdrop", "powerDown", TEN.PowerDownTime, TEN.PowerFloor)
	end
	if self.down and (restamped or self.clock - self.downAt >= TEN.Recover) then
		LastTen.relight(self)
	end
end

--[[ The lights back on, if this put them out: over IgniteTime from wherever
     the power-down has got to, after which the bulb is its own again. For a
     player the round started without, whose menu stays up, and for the
     backstop in step. ]]
function LastTen.relight(self: LastTen)
	if not self.down then
		return
	end
	self.down = false
	callController("MenuBackdrop", "ignite", TEN.IgniteTime)
end

--[[ Everything back to the start, as the menu opens and as it closes. The
     lights are not relit here: a closing menu takes the backdrop off with it,
     and an opening one is switched on by its own intro. ]]
function LastTen.reset(self: LastTen)
	self.shown = -1
	self.down = false
	self.spent = false
	if self.final then
		showTape(self, false)
	end
	self.punch:settle()
end

return LastTen
