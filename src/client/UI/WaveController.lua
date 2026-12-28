--!nonstrict
--[[
	WaveController — the round clock, the wave pips, and the wave announcements.

	Classic is fifteen minutes long and the only question it asks is whether
	the team is still standing at the end of them. That makes the clock the score,
	not decoration, so it sits top centre above everything else the HUD says.

	── WHERE THE TIME COMES FROM ───────────────────────────────────────────────
	FL_WaveEndsAt and FL_RoundEndsAt are absolute workspace:GetServerTimeNow()
	stamps. The client subtracts its own synchronised clock every frame and gets
	a countdown that is smooth at any framerate, costs nothing while it runs, and
	cannot drift — the attributes only change when a phase does. Nothing here
	polls the server and nothing here ticks a number over a remote.

	── QUIET, THEN LOUD ────────────────────────────────────────────────────────
	During a wave the block is reference information: one small line, one clock,
	row of pips. The player is busy and the clock is not what is about to kill
	them, so it stays out of the way and lets the pips carry progress.

	The breather is the opposite, and it is the only moment in a round where the
	interface is allowed to be the loudest thing on screen. The WAVE CLEARED beat
	lands first, alone; then — once it has left — the countdown to the next wave
	takes the same spot and grows as it approaches zero, so nothing ever arrives
	as a surprise. The last ten seconds are unmistakable, and the last thirty
	seconds of the last wave are red, because surviving them is the whole mode.

	── THE BEATS LIVE NEXT DOOR ────────────────────────────────────────────────
	The two cards at the focal point are UI/WaveFx — TAPE SLAM as a wave starts,
	CLEAR STAMP and the tally when it is beaten — and the pips are UI/WaveTubes,
	a row of lights the cleared card's spark switches on one wave at a time.
	Both are pure modules built into this file's layer and stepped from its
	loop. They are separate files because this one is already most of the way
	to Luau's limit on top-level locals, and because a poster's twenty-odd
	moving parts were never the clock's business.

	This file still decides WHEN: which card a WaveChanged calls for, that the
	countdown waits for the card (state.card), and that the countdown holds the
	Focus band in UI/Stage while it is up — which below Moment.ShareHeight,
	where the boss card's strip IS that band, makes a boss card wait for it
	too. It is also the door MarqueeController knocks on before showing a boss
	card: a boss wave's poster takes the card's line instead (foldBossLine), so
	the wave's first boss is announced once rather than twice.

	── LAST LIGHT ──────────────────────────────────────────────────────────────
	The last wave is not slammed like the others. It gets the menu's own logo:
	LAST in white and LIGHT in the accent, the second word striking on like the
	title's tube, while the fourteen lit pips re-strike left to right behind it
	and settle dim (WaveFx.lockup, WaveTubes.chain). From then on the fifteenth
	pip is a FUSE — it burns down from full rather than filling, with its spark
	at the burn point going red for the last thirty seconds — and the line over
	the clock reads LAST LIGHT, flickering on TitleFlicker the way the menu's
	LIGHT does. In Versus only the lockup happens: the rest is the extraction's,
	and Versus has none.

	When the flare goes up and the arrow reads EVAC, the finale's countdown
	starts at forty seconds instead of thirty, and its caption stops saying HOLD
	and starts saying what to do: GET TO THE FLARE, GET IN THE LIGHT, IN THE
	LIGHT, ALL IN. Whether you are in it is the server's answer, read through
	LastLightController:getLightState() — which also draws the box, the beam and
	the team row round this countdown. Without an extraction it is HOLD at
	thirty, as it always was. The arrow that points at the flare keeps off the
	seconds: WaypointController asks getCountdownRect where they are, and fades
	while it crosses them.

	── WHERE THE COUNTDOWN STANDS ──────────────────────────────────────────────
	At the focal point, 0.3 of the way down, when there is room for it there,
	which is every desktop. What hangs under the clock (UI/TopStack) can reach
	that far down: a boss bar and Campaign's card on a desktop, the objective line
	alone on a phone, where the tester photographed BRACE printed through REGROUP.
	So its place is worked out from where the strip ends (placeCallout, by
	UI/TouchLayout's rule), every time the strip moves, and it never comes down
	onto the crosshair: it moves out of the strip's way, then it shrinks, and with
	no room left at all the block's own line says the seconds instead. On a
	phone the objective line, which spends a breather saying what this number
	says, steps aside while the number or a card has the middle of the screen,
	and comes back after it.

	── CAMPAIGN ────────────────────────────────────────────────────────────────
	A Campaign round (FL_Mode) has no fifteen minutes and no fifteen waves:
	the ladder climbs until the team gets out. So in Campaign the label is the
	true count of waves fought (FL_CampaignWave: WAVE 23, never "/ 15"), the
	finale's three waves read FINALE 1/3 to 3/3, and the pip row is gone. The
	clock is hidden until POWER ON, because until then FL_RoundEndsAt is a
	far-future stamp that would read 1440:00; through the finale it is the real
	end of the last wave, the chopper's arrival, and shows: the finale's one
	clock, red for the chopper's last call (Finale.LastCallAt). There is no LAST
	LIGHT and no lockup: FL_WaveIndex is the STAGE there, and the finale's
	last wave publishing 15 is not Classic's last wave. Every Campaign line is
	behind a mode check (isCampaign, or the payload's own `campaign`), so
	Classic and Versus draw exactly what they always did.

	── EVERY MAN FOR THEMSELVES ────────────────────────────────────────────────
	No waves there, so nothing on the block says WAVE: the clock counts to the next
	thing the light does and the line over it says what (UI/RivalsKit), and how many
	are still in stands where a modifier's name would. No pips, no poster, no
	number in the middle. In the calm before the fight the block is away
	altogether: RivalsController's card has its place, and the seconds are on it.

	── PERFORMANCE ─────────────────────────────────────────────────────────────
	One RenderStepped. The clock and the countdown reformat their text only when
	the whole second they are showing actually changes, so a countdown running
	for fifteen minutes allocates about nine hundred short strings rather than
	fifty-four thousand.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextService = game:GetService("TextService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local CampaignConfig = require(Shared.Config.CampaignConfig)
local Enums = require(Shared.Enums)
local GameModeConfig = require(Shared.Config.GameModeConfig)
local ModifierConfig = require(Shared.Config.ModifierConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Rivals = require(Shared.Util.Rivals)
local Trove = require(Shared.Util.Trove)
local UITheme = require(Shared.Config.UITheme)

local HardnessWord = require(script.Parent.HardnessWord)
local RivalsKit = require(script.Parent.RivalsKit)
local RoundBar = require(script.Parent.RoundBar)
local ScaleLayer = require(script.Parent.ScaleLayer)
local Stage = require(script.Parent.Stage)
local TitleFlicker = require(script.Parent.TitleFlicker)
local TopStack = require(script.Parent.TopStack)
local TouchLayout = require(script.Parent.TouchLayout)
local UiMotion = require(script.Parent.UiMotion)
local WaveFx = require(script.Parent.WaveFx)
local WaveTubes = require(script.Parent.WaveTubes)
local Widgets = require(script.Parent.Widgets)

local COLOR = UITheme.Color
local FONT = UITheme.Font
local LAST = UITheme.LastLight
local LAYOUT = UITheme.Layout
local MOTION = UITheme.Motion
local TEXT = UITheme.TextSize

local GA = Attributes.Game

-- Campaign's words for the label and the posters: WAVE n and FINALE k/3.
local CAMPAIGN_COPY = CampaignConfig.Copy

-- The values RoundService writes to Attributes.Game.WavePhase.
local PHASE = table.freeze({
	Prep = "Prep",
	Active = "Active",
	Breather = "Breather",
	Over = "Over",
})

local WAVE_COUNT = GameModeConfig.getWaveCount()
local PREP_DURATION = GameModeConfig.Classic.PrepDuration
local READY_CAP = GameModeConfig.Classic.ReadyCap

local BLOCK_WIDTH = 300
local PIP_HEIGHT = 4

--[[
	The pip row is DERIVED from the wave count, not sized for one.

	It used to be a flat 26 pixels each with a comment saying seven of them came
	to 218 and fitted. Then the round went to fifteen waves and fifteen of them
	came to 474 inside a 300-pixel block — the row simply ran off both ends of
	the HUD, and nothing in the toolchain could have caught it because 26 is a
	perfectly good number on its own.

	So the pitch is solved for instead. The row is given the block minus a margin
	and divides it up; the gap tightens once there are more than eight, because
	at fifteen the gaps were eating more width than the pips. The floor of 8 is
	the point below which a pip stops reading as a pip, and if a wave count ever
	needs narrower than that the answer is two rows, not thinner slivers.
]]
local PIP_ROW_MAX = BLOCK_WIDTH - 36
local PIP_GAP = if WAVE_COUNT > 8 then 4 else LAYOUT.ElementGap
local PIP_WIDTH = math.clamp(math.floor((PIP_ROW_MAX - (WAVE_COUNT - 1) * PIP_GAP) / WAVE_COUNT), 8, 26)

--[[ The one focal point. The wave cards and the countdown share it and are
     never on screen together — the beat lands, then the clock takes over. The
     cards stand on it whatever is there, with a slab behind them; the countdown
     has nothing behind it, so it stands on it only while it is clear (see the
     header). TouchLayout has the number, and WaveFx is handed it: one
     definition, three readers. ]]
local FOCUS_Y = TouchLayout.Focus

--[[ Inside this many seconds the countdown stops being information and starts
     being pressure: bigger type, hotter colour, a harder tick. ]]
local TENSION_WINDOW = 10

--[[ Matches RoundService's own finale warning, so the screen turning red and
     the "30 seconds! Hold on!" callout land together rather than a beat apart.
     With an extraction under way the countdown starts earlier, at
     LastLight.FinaleWindow, as the flare goes up — but red still means the
     last thirty. ]]
local FINALE_WINDOW = 30

--[[ Campaign's finale clock goes red later, for the chopper's last call: the
     same seconds RADIO's "Chopper's here" lands on (Campaign/Finale). ]]
local LAST_CALL_AT = CampaignConfig.Finale.LastCallAt

--[[
	Every caption the countdown can show, and the colour each is in.

	The caption is drawn from a KEY rather than whenever the whole second
	changes, because in the finale it answers to things that move between
	seconds: you step into the light, a teammate does, the last one does. `code`
	is the key; on a phone the IN THE LIGHT count is folded into it as well, so
	"3/4" turning to "4/4" is a new caption too. Nothing is formatted until the
	key moves.
]]
local CAPTION = table.freeze({
	Hold = table.freeze({ code = 1, text = "HOLD", color = COLOR.Danger }),
	Brace = table.freeze({ code = 2, text = "BRACE", color = COLOR.TextSecondary }),
	StartsIn = table.freeze({ code = 3, text = "STARTS IN", color = COLOR.TextSecondary }),
	FirstWave = table.freeze({ code = 4, text = "FIRST WAVE IN", color = COLOR.TextSecondary }),
	NextWave = table.freeze({ code = 5, text = "NEXT WAVE IN", color = COLOR.TextSecondary }),
	GetToFlare = table.freeze({ code = 6, text = "GET TO THE FLARE", color = COLOR.Accent }),
	GetInLight = table.freeze({ code = 7, text = "GET IN THE LIGHT", color = COLOR.Danger }),
	InLight = table.freeze({ code = 8, text = "IN THE LIGHT", color = COLOR.TextPrimary }),
	AllIn = table.freeze({ code = 9, text = "ALL IN", color = COLOR.TextPrimary }),
})

--[[ How far the countdown number kicks on each tick, and how long the kick
     lasts. Played through UiMotion.Punch, so under Reduce Motion the number
     changes and does not kick. ]]
local PUNCH_CALM = 0.06
local PUNCH_TENSE = 0.2
local PUNCH_DECAY = 0.28

-- A pip fill under this much movement is not worth a UDim2 write.
local PIP_EPSILON = 0.002

local WaveController = {}

local player = Players.LocalPlayer
local trove = Trove.new()

local gui: ScreenGui
--[[ The scaled content layer. It has to be the same one the HUD uses, because
     getReservedTopHeight hands the HUD a pixel inset and both sides only agree
     on what a pixel is while both are drawing in reference space. ]]
local root: Frame
local block: Frame
local waveLabel: TextLabel
local clockLabel: TextLabel
local modifierLabel: TextLabel
local pips: { { track: Frame, fill: Frame } } = {}

local callout: Frame
local calloutCaption: TextLabel
local calloutNumber: TextLabel
local calloutPunch: UiMotion.Punch

--[[ The fixture behind LAST LIGHT on the block: the same failing tube as the
     menu's LIGHT, its own instance so the two never share a dip. ]]
local labelFlicker = TitleFlicker.new()

--[[ LastLightController, found at start(). Optional: without it there is no
     IN THE LIGHT, and the finale is HOLD at thirty seconds as it always was. ]]
local lightController: any = nil

local state = {
	visible = true,
	cinematic = false,

	-- Mirrors of Attributes.Game, refreshed on their changed signals only.
	waveIndex = 0,
	phase = PHASE.Over,
	waveEndsAt = 0,
	roundEndsAt = 0,

	active = false, -- a round is running and the block belongs on screen
	short = false, -- Campaign before POWER ON: the block is its label alone (getReservedTopHeight)
	clockOnly = false, -- Campaign's finale: its label and clock, never a pip row or a modifier under them
	rivals = false, -- EVERY MAN FOR THEMSELVES: the light's clock, and who is still in
	calm = false, -- and the seconds before its fight, when its own card stands here
	holding = false, -- wave 1 is waiting on the team to ready up (GA.ReadyHold)
	phaseDuration = 0,
	activeFill = nil :: Frame?,
	pipFill = -1,

	clockWhole = -1,
	calloutWhole = -1,
	calloutAlpha = 0,
	-- The caption's key and the number's colour, as last written. See CAPTION.
	captionKey = -1,
	numberColor = nil :: Color3?,
	--[[ Where the countdown stands and how large its number may be there, by
	     TouchLayout.countdown; the size the second asks for; and the size it
	     was last set to, the smaller of the two. See placeCallout. ]]
	place = nil :: TouchLayout.Countdown?,
	wantedSize = 0,
	calloutSize = 0,
	-- Whether the countdown is holding the Focus band in UI/Stage right now.
	occupying = false,
	-- Where the block's top edge is: closer to the screen's on a phone (TouchLayout.blockTop).
	blockTop = LAYOUT.ScreenMargin,
	-- The countdown's ink width, and the number, size and caption it was measured for. See inkWidth.
	inkWidth = 0,
	inkWhole = -1,
	inkSize = -1,
	inkKey = -1,

	--[[ The last wave of a round that has an extraction to run to — anything
	     but Versus. The fuse, the LAST LIGHT line and the red spark are its. ]]
	lastLight = false,
	labelAlpha = 0, -- the LAST LIGHT line's transparency, as last written
	--[[ The block's line as refresh wrote it, and a key for what it says in the
	     countdown's place instead, or -1. See update. ]]
	label = "",
	labelColor = COLOR.TextSecondary,
	told = -1,

	-- Whether the pip row is drawn: always, but in Campaign. See showPips.
	pipsShown = true,

	-- Non-nil while a wave card is up. The countdown waits for it to clear.
	card = nil :: any,
}

-- ── construction helpers ────────────────────────────────────────────────────

local function newFrame(parent: Instance, name: string, color: Color3, transparency: number): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BackgroundColor3 = color
	frame.BackgroundTransparency = transparency
	frame.BorderSizePixel = 0
	frame.Parent = parent
	return frame
end

local function newLabel(
	parent: Instance,
	name: string,
	font: Enum.Font,
	size: number,
	color: Color3
): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.BorderSizePixel = 0
	label.Font = font
	label.TextSize = size
	label.TextColor3 = color
	label.TextXAlignment = Enum.TextXAlignment.Center
	label.TextYAlignment = Enum.TextYAlignment.Center
	label.Text = ""
	label.Parent = parent
	-- Everything this file writes sits on the world with no plate under it.
	return Widgets.outlined(label)
end

-- ── the top block ───────────────────────────────────────────────────────────

local LABEL_HEIGHT = TEXT.Small + 4
local CLOCK_HEIGHT = TEXT.Heading + 4
--[[ The round's modifier, under the pips. Reserved whether or not there IS one
     so the block is a fixed height: getReservedTopHeight feeds the HUD's
     objective line and the boss bar's position, and a block that changed size
     when a round happened to roll a modifier would shuffle both. ]]
local MODIFIER_HEIGHT = TEXT.Tiny + 4
-- In EVERY MAN FOR THEMSELVES: the label, the clock, and how many are still in right under it.
local RIVALS_COUNT = TEXT.Body
local RIVALS_HEIGHT = LABEL_HEIGHT + LAYOUT.ElementGap + CLOCK_HEIGHT + RIVALS_COUNT + 2
local BLOCK_HEIGHT = LABEL_HEIGHT + CLOCK_HEIGHT + PIP_HEIGHT + MODIFIER_HEIGHT + LAYOUT.ElementGap * 2

local function buildBlock()
	block = newFrame(root, "Round", COLOR.Panel, 1)
	block.AnchorPoint = Vector2.new(0.5, 0)
	block.Position = UDim2.new(0.5, 0, 0, state.blockTop)
	block.Size = UDim2.fromOffset(BLOCK_WIDTH, BLOCK_HEIGHT)
	block.Visible = false

	waveLabel = newLabel(block, "Wave", FONT.Heading, TEXT.Small, COLOR.TextSecondary)
	waveLabel.Position = UDim2.fromOffset(0, 0)
	waveLabel.Size = UDim2.new(1, 0, 0, LABEL_HEIGHT)

	clockLabel = newLabel(block, "Clock", FONT.Numeric, TEXT.Heading, COLOR.TextPrimary)
	clockLabel.Position = UDim2.new(0, 0, 0, LABEL_HEIGHT + LAYOUT.ElementGap)
	clockLabel.Size = UDim2.new(1, 0, 0, CLOCK_HEIGHT)

	--[[ What is different about this round, permanently on screen. The prep
	     callout says it once and a player who joined at wave 6 never heard it —
	     and "why are they so fast" is a question the interface should never
	     leave anybody asking. ]]
	modifierLabel = newLabel(block, "Modifier", FONT.Heading, TEXT.Tiny, COLOR.Warning)
	modifierLabel.AnchorPoint = Vector2.new(0.5, 1)
	modifierLabel.Position = UDim2.new(0.5, 0, 1, 0)
	modifierLabel.Size = UDim2.new(1, 0, 0, MODIFIER_HEIGHT)
	modifierLabel.TextXAlignment = Enum.TextXAlignment.Center
	modifierLabel.Text = ""

	--[[ On a dark rail, which only shows in front of something pale: there the pips
	     still to come were the sky's own grey, and the row was as long as the round
	     had got. Its ends are the first pip's and the last one's. ]]
	local row = newFrame(block, "Pips", COLOR.Background, 0.45)
	Widgets.round(row)
	row.AnchorPoint = Vector2.new(0.5, 1)
	row.Position = UDim2.new(0.5, 0, 1, -MODIFIER_HEIGHT)
	row.Size = UDim2.fromOffset(WAVE_COUNT * PIP_WIDTH + (WAVE_COUNT - 1) * PIP_GAP, PIP_HEIGHT)

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, PIP_GAP)
	layout.Parent = row

	for index = 1, WAVE_COUNT do
		local track = newFrame(row, "Pip" .. index, COLOR.Border, 0.3)
		track.LayoutOrder = index
		track.Size = UDim2.fromOffset(PIP_WIDTH, PIP_HEIGHT)

		pips[index] = { track = track, fill = RoundBar.fill(track, "Fill", COLOR.Accent) }
	end

	--[[ The pips become tubes: a halo inside each track and a spark on the live
	     one's edge, none of which changes a single size above. The block, not
	     the row, is where the current runs: the row's UIListLayout would lay
	     out anything parented to it as one more pip. ]]
	WaveTubes.build(pips, block)
end

-- ── the countdown ───────────────────────────────────────────────────────────

-- The countdown's height with room to spare: its caption line and the number under it. See placeCallout.
local CALLOUT_HEIGHT = TEXT.Title + TEXT.Small + LAYOUT.ElementGap

local function buildCallout()
	callout = newFrame(root, "Countdown", COLOR.Panel, 1)
	callout.AnchorPoint = Vector2.new(0.5, 0.5)
	callout.Position = UDim2.fromScale(0.5, FOCUS_Y)
	callout.Size = UDim2.new(1, 0, 0, CALLOUT_HEIGHT)
	callout.Visible = false

	local calloutScale = Instance.new("UIScale")
	calloutScale.Parent = callout
	calloutPunch = UiMotion.Punch.new(calloutScale)

	calloutCaption = newLabel(callout, "Caption", FONT.Heading, TEXT.Small, COLOR.TextSecondary)
	calloutCaption.Position = UDim2.fromOffset(0, 0)
	calloutCaption.Size = UDim2.new(1, 0, 0, TEXT.Small + LAYOUT.ElementGap)

	calloutNumber = newLabel(callout, "Seconds", FONT.Numeric, TEXT.Display, COLOR.Accent)
	calloutNumber.AnchorPoint = Vector2.new(0.5, 0.5)
	calloutNumber.Position = UDim2.new(0.5, 0, 1, -TEXT.Title / 2)
	calloutNumber.Size = UDim2.new(1, 0, 0, TEXT.Title)
end

-- The number at the size this second wants, or the largest its place has room for.
local function sizeNumber()
	local place = state.place
	local size = if place then math.min(state.wantedSize, place.largest) else state.wantedSize
	if size > 0 and size ~= state.calloutSize then
		state.calloutSize = size
		calloutNumber.TextSize = size
	end
end

--[[ Whether this player is watching a teammate: there is no crosshair then, and
     the countdown may have the middle of the screen as well. ]]
local function watching(): boolean
	local spectate = Registry.find("SpectateController")
	if not spectate or typeof(spectate.isWatching) ~= "function" then
		return false
	end
	local ok, on = pcall(spectate.isWatching, spectate)
	return ok and on == true
end

--[[
	Puts the countdown where the strip above it leaves it room: at the focal
	point on every screen with an ordinary strip, further down or smaller where
	there is not that much (UI/TouchLayout.countdown has the rule). Called from
	inside the strip's own move, so a boss bar arriving mid-count pushes the
	number down in the frame it is drawn in and is never drawn through it.
]]
local function placeCallout()
	if not callout then
		return
	end
	local place = TouchLayout.countdown(TouchLayout.now().height, TopStack.bottom(), not watching())
	state.place = place
	callout.Position = UDim2.new(0.5, 0, 0, place.centre)
	callout.Size = UDim2.new(1, 0, 0, place.height)
	calloutCaption.Position = UDim2.fromOffset(0, place.caption)
	calloutCaption.Visible = place.captioned
	calloutNumber.Position = UDim2.new(0.5, 0, 0, place.number)
	calloutNumber.Visible = place.largest > 0
	sizeNumber()
end

--[[ On a phone, the objective line out of the way while the countdown or a card
     has the middle of the screen: it is on the same pixels, and through a
     breather it says REGROUP, WAVE 2 IN 10 SECONDS over a number that says 10.
     Everywhere else the line stays, and the countdown stands clear of it. Asked
     every frame; TopStack only moves when the answer does. ]]
local function holdObjective(held: boolean)
	TopStack.stepAside("Objective", "Focus", held and TouchLayout.now().short)
end

local function build()
	gui = Instance.new("ScreenGui")
	gui.Name = "FL_Wave"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	--[[ One step above the HUD: the wave poster has to cover a HUD panel rather
	     than argue with it for the same layer, and the Overlay layer still wins
	     so an end-of-round card is never drawn under a wave poster. ]]
	gui.DisplayOrder = UITheme.DisplayOrder.Hud + 1
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = player:WaitForChild("PlayerGui")
	trove:add(gui)

	root = ScaleLayer.new(gui, "Scaled")

	buildBlock()
	buildCallout()
	--[[ Last, so the cards draw over the block: on a phone the poster's top
	     tape crosses the block's bottom line. ]]
	WaveFx.build(root, FOCUS_Y)
end

--[[ The block's top edge and the modifier's type, for the screen this is now,
     and the countdown after them. The strip hangs from the block and is laid out
     to the same screen, so everything in it is told whether the block moved or
     not. ]]
local function relayout()
	local screen = TouchLayout.now()
	modifierLabel.TextSize = if state.rivals then RIVALS_COUNT else TouchLayout.smallText(screen)
	state.blockTop = TouchLayout.blockTop(screen)
	block.Position = UDim2.new(0.5, 0, 0, state.blockTop)
	TopStack.baseChanged()
	placeCallout()
end

-- ── state ───────────────────────────────────────────────────────────────────

--[[ How long the phase now running lasts, straight out of the schedule. The
     client knows the whole wave table, so the fraction of a phase already spent
     is arithmetic rather than another attribute. ]]
--[[ Whether wave 1 is still waiting on the team to ready up. RoundService owns
     the answer and publishes it; this file only draws differently while it is
     true. See GameModeConfig.ReadyCap. ]]
local function holding(): boolean
	return Workspace:GetAttribute(GA.ReadyHold) == true
end

local function phaseDuration(): number
	if state.phase == PHASE.Prep then
		--[[ The cap, not the prep clock, while the round is holding — because the
		     stamp the bar is measured against is the cap during the hold, and a
		     fraction computed from the wrong denominator draws a bar that is
		     already most of the way full the moment it appears. ]]
		return if holding() then READY_CAP else PREP_DURATION
	end
	local wave = GameModeConfig.getWave(state.waveIndex)
	local seconds = if state.phase == PHASE.Active
		then wave.duration
		elseif state.phase == PHASE.Breather then wave.breather
		else 0
	-- The same waves last longer in Campaign.
	return if Attributes.get(Workspace, GA.Mode, "") == GameModeConfig.Modes.Campaign
		then CampaignConfig.waveSeconds(seconds)
		else seconds
end

--[[
	Which pip is filling right now.

	During a wave it is that wave's own pip. During prep and during a breather it
	is the pip of the wave that is COMING, so the bar the player watches drain is
	always the one that ends with something walking through the door.
]]
local function activePipIndex(): number
	if state.phase == PHASE.Active then
		return math.clamp(state.waveIndex, 1, WAVE_COUNT)
	end
	return math.clamp(state.waveIndex + 1, 1, WAVE_COUNT)
end

--[[ What every pip should show is WaveTubes' to draw: the cleared ones lit, the
     newest brightest, the rest dimmed out of the way of the one that is
     running, and the one a breather has just earned left dark for the cleared
     card's spark to strike on. This side only works out the numbers, and keeps
     the live pip's fill to grow from the frame loop — reset here, so a phase
     always starts its pip from zero rather than inheriting the last one's
     progress. ]]
local function refreshPips()
	local current = activePipIndex()
	local cleared = if state.phase == PHASE.Active then state.waveIndex - 1 else state.waveIndex

	WaveTubes.paint(cleared, current, state.active, state.phase == PHASE.Breather)

	state.activeFill = if state.active and current > cleared then pips[current].fill else nil
	state.pipFill = -1
end

-- ── Campaign ────────────────────────────────────────────────────────────────

--[[ Whether this round is Campaign. Read off Workspace on every refresh, like
     the Versus check under it: RoundService writes FL_Mode at the top of the
     round, in the same step as the FL_RoundEndsAt that refreshes this. ]]
local function isCampaign(): boolean
	return Attributes.get(Workspace, GA.Mode, "") == GameModeConfig.Modes.Campaign
end

--[[ Which of the finale's three waves is under way, from how much of the
     finale is still to come after it: FL_RoundEndsAt less FL_WaveEndsAt,
     which a pause moves together. 110 seconds of rows after it is the first
     (40 with QuickTest), 60 the second, none the third. Never from the
     stage: a POWER ON in rung 14 or later holds FL_WaveIndex at 14 through
     the first two (Campaign/Ladder.finale), and a stage lookup read the
     first as FINALE 2/3. ]]
local function campaignFinaleOrder(after: number): number
	local rows = CampaignConfig.FinaleWaves
	local tail = 0
	for order = #rows, 1, -1 do
		if after <= tail + 1 then
			return order
		end
		tail += if CampaignConfig.Debug.QuickTest
			then CampaignConfig.Finale.QuickWaveSeconds
			else rows[order].duration
	end
	return 1
end

--[[ The pip row on or off: off in Campaign, where there are no fifteen waves
     to light. Hiding the row is not enough on its own: a hidden pip still has
     a centre, and the cleared card's spark (WaveFx) and the tubes' current
     (WaveTubes) would fly to a pip nobody can see, the current on a wire
     parented to the block rather than the row. So the tracks go to nothing
     as well, which WaveTubes.pipCentre reads as no pip at all, and come back
     to their size with the row. Found by name rather than held, so the
     block's build is exactly what it was. The tubes are not stepped while the
     row is off (update): the cleared card still strikes its rung's tube, and
     a strike nobody can see would still tick UI.TubeStrike. Whatever they
     had under way is settled, silently, each way the row goes. ]]
local function showPips(shown: boolean)
	if state.pipsShown == shown then
		return
	end
	state.pipsShown = shown
	WaveTubes.settle()
	local row = block:FindFirstChild("Pips")
	if row and row:IsA("GuiObject") then
		row.Visible = shown
	end
	local size = if shown then UDim2.fromOffset(PIP_WIDTH, PIP_HEIGHT) else UDim2.fromOffset(0, 0)
	for _, pip in pips do
		pip.track.Size = size
	end
end

local function refresh()
	state.waveIndex = Attributes.get(Workspace, GA.WaveIndex, 0)
	state.phase = Attributes.get(Workspace, GA.WavePhase, PHASE.Over)
	state.waveEndsAt = Attributes.get(Workspace, GA.WaveEndsAt, 0)
	state.roundEndsAt = Attributes.get(Workspace, GA.RoundEndsAt, 0)
	--[[ Campaign (see the header), and whether its finale is running: POWER ON
	     sets FL_CampaignPowered one step after the finale's first wave is
	     published, and its own changed signal refreshes this again. ]]
	local campaign = isCampaign()
	local powered = campaign and Attributes.get(Workspace, GA.CampaignPowered, false) == true
	--[[ Until POWER ON a Campaign block draws its label and nothing under it
	     (no clock, no pips, no modifier), so the strip below starts under the
	     label and moves down once, as the clock comes in for the finale. ]]
	local short = campaign and not powered
	local clockOnly = campaign and powered
	local rivals = Rivals.isOn()
	local calm = rivals and state.phase == PHASE.Prep
	if
		short ~= state.short
		or clockOnly ~= state.clockOnly
		or rivals ~= state.rivals
		or calm ~= state.calm
	then
		state.short = short
		state.clockOnly = clockOnly
		state.rivals = rivals
		state.calm = calm
		-- Right under the clock there, where the pips are in Classic.
		modifierLabel.Position = if rivals
			then UDim2.new(0.5, 0, 0, RIVALS_HEIGHT)
			else UDim2.new(0.5, 0, 1, 0)
		modifierLabel.TextColor3 = if rivals then COLOR.TextPrimary else COLOR.Warning
		modifierLabel.TextSize = if rivals then RIVALS_COUNT else TouchLayout.smallText(TouchLayout.now())
		TopStack.baseChanged()
	end

	-- A zero stamp is the lobby, not a round that ended a moment ago: everything
	-- here counts down to an absolute time, and there is nothing to count to.
	state.active = state.phase ~= PHASE.Over and state.roundEndsAt > 0
	state.holding = holding()
	state.phaseDuration = phaseDuration()
	--[[ Keyed on the wave COUNT and the mode, never on the wave's name: a
	     renamed or reordered finale is still the last wave. Never Campaign's,
	     whose finale publishes the stage 15 with no extraction to run to. ]]
	state.lastLight = state.active
		and state.phase == PHASE.Active
		and state.waveIndex >= WAVE_COUNT
		and Attributes.get(Workspace, GA.Mode, "") ~= GameModeConfig.Modes.Versus
		and not campaign
		and not rivals

	block.Visible = state.active and not calm
	--[[ Campaign's clock shows only once the finale gives it a real end: until
	     POWER ON, FL_RoundEndsAt is a stamp a day away. Always on otherwise. ]]
	clockLabel.Visible = not campaign or powered

	--[[ Read off Workspace rather than tracked, so a player who joined mid-round
	     is correct on their first frame. RoundService writes it once at the top
	     of the round and never again. ]]
	local modifier = ModifierConfig.active(Workspace)
	modifierLabel.Text = if rivals then RivalsKit.stillIn() elseif modifier then modifier.displayName else ""

	state.clockWhole = -1

	if rivals then
		-- The frame loop's: it moves with the light, and not with the phase.
		waveLabel.Text = ""
	elseif state.phase == PHASE.Prep then
		waveLabel.Text = if holding() then "READY UP" else "PREPARE"
		waveLabel.TextColor3 = COLOR.TextSecondary
	elseif campaign then
		--[[ The true count, never "of fifteen" (FL_WaveIndex stops at the
		     stage); FL_CampaignWave lands after the wave's other three, and its
		     own changed signal refreshes this. ]]
		local rung = math.floor(tonumber(Attributes.get(Workspace, GA.CampaignWave, 0)) or 0)
		if rung <= 0 then
			rung = state.waveIndex
		end
		if state.phase == PHASE.Breather then
			waveLabel.Text = string.format("WAVE %d CLEARED", rung)
			waveLabel.TextColor3 = COLOR.Accent
		elseif powered then
			waveLabel.Text = string.format(
				CAMPAIGN_COPY.FinaleLabel,
				campaignFinaleOrder(state.roundEndsAt - state.waveEndsAt)
			)
			waveLabel.TextColor3 = COLOR.Accent
		else
			waveLabel.Text = string.format(CAMPAIGN_COPY.WaveLabel, rung)
			waveLabel.TextColor3 = COLOR.TextSecondary
		end
	elseif state.phase == PHASE.Breather then
		waveLabel.Text = string.format("WAVE %d CLEARED", state.waveIndex)
		waveLabel.TextColor3 = COLOR.Accent
	elseif state.lastLight then
		-- The whole wave, flickering on labelFlicker from the frame loop.
		waveLabel.Text = "LAST LIGHT"
		waveLabel.TextColor3 = COLOR.Accent
	else
		waveLabel.Text = string.format("WAVE %d / %d", state.waveIndex, WAVE_COUNT)
		waveLabel.TextColor3 = COLOR.TextSecondary
	end
	-- And how hard it is going to be, while there is time to read it: PREPARE · HARD. Not on MEDIUM.
	if state.phase == PHASE.Prep and not rivals then
		waveLabel.Text = HardnessWord.after(waveLabel.Text)
	end
	state.label = waveLabel.Text
	state.labelColor = waveLabel.TextColor3
	state.told = -1

	showPips(not campaign and not rivals)
	refreshPips()
end

--[[ Shows or hides the countdown, and keeps its claim on the Focus band in step
     with what is on screen. It holds the band with no priority and no end of
     its own (Stage.occupy). On a desktop that holds back no boss card: the
     card's strip is above this band, and a card only waits for Focus TICKETS
     (Stage's rule that an occupant never blocks a request merely waiting for
     its lane), which is what lets a Tank in the finale's last forty seconds
     still get its card. Below UITheme.Moment.ShareHeight (Stage.sharesTop:
     every phone, and the short tablets and windows above one), where the boss
     card's strip and this band are the same pixels, it is what makes the card
     wait instead of drawing through it. A wave card cuts straight through it,
     and hides it below. ]]
local function setCalloutShown(shown: boolean)
	callout.Visible = shown
	if state.occupying ~= shown then
		state.occupying = shown
		Stage.occupy("Focus", "Countdown", shown)
		if shown then
			-- The line first, so the number is placed in the strip as it will be.
			holdObjective(true)
			placeCallout()
		end
	end
end

--[[ Cuts the countdown dead rather than fading it. Used when a card takes the
     focal point: a breather countdown reaching zero and the poster it was
     counting to are the same beat, and two things dissolving through each other
     in the middle of the frame is not a beat. ]]
local function hideCallout()
	state.calloutAlpha = 0
	state.calloutWhole = -1
	calloutPunch:settle()
	setCalloutShown(false)
end

--[[ How wide the countdown's ink is, in reference pixels: the wider of its two
     lines as they read now. The callout is the width of the screen so that
     both lines can centre in it, which makes its own box no use to anything
     that wants to stay off the words — at forty seconds they are about a
     hundred pixels of it. Measured only when getCountdownRect is asked and the
     number, its size or the caption has moved since, so a countdown nobody's
     arrow comes near measures nothing. A measure the service refuses is
     counted at 0.6 em a glyph, wider than either face sets. ]]
local function inkWidth(): number
	if
		state.calloutWhole ~= state.inkWhole
		or state.calloutSize ~= state.inkSize
		or state.captionKey ~= state.inkKey
	then
		state.inkWhole = state.calloutWhole
		state.inkSize = state.calloutSize
		state.inkKey = state.captionKey
		local widest = 0
		for _, label in { calloutNumber, calloutCaption } do
			local ok, bounds = pcall(function()
				return TextService:GetTextSize(label.Text, label.TextSize, label.Font, Vector2.new(9999, 999))
			end)
			local width = if ok and typeof(bounds) == "Vector2"
				then bounds.X
				else #label.Text * label.TextSize * 0.6
			widest = math.max(widest, width)
		end
		state.inkWidth = widest
	end
	return state.inkWidth
end

-- ── announcements ───────────────────────────────────────────────────────────

--[[ Whether a Campaign wave brings a boss, for the poster's red tape. Read off
     the same rows the round fights: the finale's own (CampaignConfig), the
     ladder's up to its last Classic row, and past that the overtime row,
     whose Tank waves are exactly the ones announced as such (Campaign/Ladder
     gives the row its Tank and that announcement together). ]]
local function campaignBosses(rung: number, finale: number?, announcement: string): boolean
	if finale then
		local row = CampaignConfig.FinaleWaves[finale]
		return row ~= nil and #row.bosses > 0
	end
	local ladder = CampaignConfig.Ladder
	if rung <= ladder.Rows then
		return #GameModeConfig.getWave(rung).bosses > 0
	end
	return announcement == ladder.OvertimeTankAnnouncement
end

--[[
	A Campaign wave or breather (the payload says `campaign`). Its `index` is
	the STAGE, so the poster and the books are told the true count, `rung`,
	instead: WAVE 23 and its tally, never "of fifteen". The finale's three are
	FINALE 1/3 to 3/3. Never the lockup: the finale publishing the stage 15 is
	not Classic's last wave. Every Campaign player is a survivor, with no
	Versus side to sit out the books.
]]
local function campaignWaveChanged(payload: any, index: number)
	local rung = math.max(math.floor(tonumber(payload.rung) or index), 1)
	if payload.isBreather == true then
		holdObjective(true) -- see onWaveChanged
		-- An overtime rung reaches no new stage, so the round pays it no WaveReached.
		if WaveFx.cleared(rung, WaveFx.isFullClear(rung), true, rung <= CampaignConfig.Ladder.StageCap) then
			hideCallout()
		end
		return
	end

	WaveFx.beginWave(rung)
	local finale = tonumber(payload.finale)
	local order = if finale then math.floor(finale) else nil
	local name = tostring(payload.name or "")
	local announcement = tostring(payload.announcement or "")
	--[[ With no radio mast (a light tower or the start sent the signal) there
	     is no mast to hold: a finale row's signal words, where it has them. ]]
	local rows: { any } = if CampaignConfig.wayOut()
		then CampaignConfig.Door.Waves
		else CampaignConfig.FinaleWaves
	local row = if order then rows[order] else nil
	if
		row
		and row.signalName
		and Workspace:GetAttribute(GA.CampaignMastLabel) == CAMPAIGN_COPY.PromptSignal
	then
		name, announcement = row.signalName, row.signalAnnouncement or ""
	end
	if announcement == "" then
		announcement = string.upper(name)
	end
	local heading = if order
		then string.format(CAMPAIGN_COPY.FinaleLabel, order)
		else string.format(CAMPAIGN_COPY.WaveLabel, rung)
	local shown = WaveFx.slam(
		announcement,
		heading .. " — " .. name,
		if campaignBosses(rung, order, announcement) then "boss" else "normal"
	)
	if shown then
		hideCallout()
	end
end

--[[
	The wave that just started, or the breather that just began.

	Only the presentation is taken from this remote — the phase, the index and
	the deadline all come off the attributes, which are the authority. A boss
	wave announces in red because "TANK INBOUND" is the one wave announcement
	that is a warning rather than a title card, and GameModeConfig already knows
	which waves those are.

	A wave START opens WaveFx's books on it before anything is drawn, poster or
	no poster, because the tally at its breather is measured from here.
]]
local function onWaveChanged(payload: any)
	if typeof(payload) ~= "table" then
		return
	end
	-- Whole, because it is printed with %d, which will not print 7.5.
	local index = math.floor(tonumber(payload.index) or 0)
	if index <= 0 then
		return
	end
	-- Campaign's waves are told by their true count (campaignWaveChanged).
	if payload.campaign == true then
		campaignWaveChanged(payload, index)
		return
	end
	-- Its stages are RivalsController's to tell.
	if Rivals.isOn() then
		return
	end

	if payload.isBreather == true then
		--[[ In Versus the cleared card's books are the survivors' report: their
		     kills, their money, whether they all stayed up. A player on the
		     infected side this half gets the wave, the stamp and the tube, and
		     none of the books — "0 KILLS  +$0" is not a ghost's wave, and NO ONE
		     DOWN is their own side failing, stamped in the accent. Read off the
		     Player as the card is built rather than remembered from
		     VersusTeamChanged: the attribute is the server's word on the side
		     for a player who joined mid-match as much as for one who was there,
		     and a half-time swap is answered by the very next breather. The
		     mode is asked first: the role outlives a match (the sides are kept
		     for the next one), and a Classic round played in between is
		     everybody's books. ]]
		local personal = Attributes.get(Workspace, GA.Mode, "") ~= GameModeConfig.Modes.Versus
			or player:GetAttribute(Attributes.Player.VersusRole) ~= Enums.Team.Infected
		--[[ Before the card is built: it asks where the strip ends to decide
		     whether it needs its slab, and on a phone the line is leaving. The
		     next frame puts the line back if no card came of it. ]]
		holdObjective(true)
		if WaveFx.cleared(index, WaveFx.isFullClear(index), personal) then
			hideCallout()
		end
		return
	end

	WaveFx.beginWave(index)
	local wave = GameModeConfig.getWave(index)
	local announcement = tostring(payload.announcement or wave.announcement)
	local shown
	if index >= WAVE_COUNT then
		--[[ The last wave is not a poster. It is the menu's own logo — LAST
		     LIGHT, with the wave's announcement under it — told to stay clear
		     of this block's bottom edge, which on a phone is right above it. In
		     Versus too: the lockup is the last wave's, and only the extraction
		     that follows it is not. ]]
		shown = WaveFx.lockup(announcement, state.blockTop + BLOCK_HEIGHT)
	else
		--[[ A part of the round begins with this wave (StageService): its name stands before the
		     count, and the wave's own gives way, or the line is too long for a phone. ]]
		local stage = payload.stage
		local under = if typeof(stage) == "string" and stage ~= ""
			then string.format("%s · WAVE %d OF %d", stage, index, WAVE_COUNT)
			else string.format(
				"WAVE %d OF %d — %s",
				index,
				WAVE_COUNT,
				tostring(payload.name or wave.name)
			)
		shown = WaveFx.slam(announcement, under, if #wave.bosses > 0 then "boss" else "normal")
	end
	if shown then
		hideCallout()
	end
end

-- ── frame loop ──────────────────────────────────────────────────────────────

--[[ LastLightController's answer, as (evac, mine, inCount, alive, standing,
     allIn, rowed): whether the extraction finale is running at all, and if so
     whether this player is in the light, how many of the team are, how many
     are still in the fight, whether this player is one of them, whether
     every one of them is in, and whether the row that says all that is on the
     screen. All false and zero when it is not running, or when the controller
     is not there to ask. ]]
local function readLight(): (boolean, boolean, number, number, boolean, boolean, boolean)
	local light = lightController
	if light and typeof(light.getLightState) == "function" then
		local mine, inCount, alive, active, standing, allIn = light:getLightState()
		if active == true then
			return true,
				mine == true,
				tonumber(inCount) or 0,
				tonumber(alive) or 0,
				standing == true,
				allIn == true,
				light:hasRow() == true
		end
	end
	return false, false, 0, 0, false, false, false
end

-- The block's line back to what refresh made of it.
local function ownLine()
	state.told = -1
	waveLabel.Text = state.label
	waveLabel.TextColor3 = state.labelColor
end

local function update(dt: number)
	--[[ The cards and the tubes first. A card that ends on this frame frees the
	     focal point for the countdown below on the same frame, and the spark a
	     cleared card lands this frame strikes its tube this frame. ]]
	state.card = if WaveFx.step(dt) then true else nil
	holdObjective(state.card ~= nil or state.occupying)
	-- Only while the pip row is drawn: always, but in Campaign (see showPips).
	if state.pipsShown then
		WaveTubes.step(dt)
	end

	local now = Workspace:GetServerTimeNow()
	local roundLeft = if state.active then math.max(state.roundEndsAt - now, 0) else 0
	local phaseLeft = if state.active then math.max(state.waveEndsAt - now, 0) else 0
	--[[ Never in Campaign, where stage 15 is finale wave 3 and there is no
	     extraction to run to: Classic's centre HOLD would count the chopper
	     down a second time under this clock, and would read 0 through the
	     cutscene's hold before the flight takes the screen. Campaign's clock
	     goes red by its own rule instead (lastCall, below). ]]
	local lastWave = state.active
		and state.phase == PHASE.Active
		and state.waveIndex >= WAVE_COUNT
		and not isCampaign()
		and not state.rivals
	--[[ Campaign's finale (state.clockOnly: powered): this clock is the
	     chopper's, the finale's one clock, and it turns red for the last call,
	     the chopper's last CampaignConfig.Finale.LastCallAt seconds, when RADIO
	     says it is here. Classic's red is `red` below and never reads this. ]]
	local lastCall = state.active and state.clockOnly and roundLeft <= LAST_CALL_AT

	--[[ The extraction, if there is one: LastLightController's answer, asked
	     only in the last wave. `evac` is the finale proper — the flare up, the
	     arrow on EVAC — and with it the countdown starts at forty. ]]
	local evac, mine, inCount, alive, standing, allIn, rowed = false, false, 0, 0, false, false, false
	if lastWave then
		evac, mine, inCount, alive, standing, allIn, rowed = readLight()
	end
	local red = lastWave and roundLeft <= FINALE_WINDOW
	local finale = lastWave and roundLeft <= (if evac then LAST.FinaleWindow else FINALE_WINDOW)

	if state.active then
		-- Ceil, so "0:01" means there is still time on the clock and 0:00 only
		-- ever shows at the moment the phase is genuinely over.
		local whole = math.ceil(roundLeft)
		if state.rivals then
			local words, seconds, tone = RivalsKit.clock(now, state.roundEndsAt)
			whole = math.ceil(seconds)
			if waveLabel.Text ~= words then
				waveLabel.Text = words
				waveLabel.TextColor3 = tone
			end
		end
		if whole ~= state.clockWhole then
			state.clockWhole = whole
			clockLabel.Text = string.format("%d:%02d", whole // 60, whole % 60)
			clockLabel.TextColor3 = if red or lastCall then COLOR.Danger else COLOR.TextPrimary
		end

		--[[ The live pip grows as its phase is spent — except the last wave's,
		     which is a fuse: full at the start and burning down from the right,
		     with the live spark riding the burn point. ]]
		local fill = state.activeFill
		if fill and state.phaseDuration > 0 then
			local spent = math.clamp(1 - phaseLeft / state.phaseDuration, 0, 1)
			local width = if state.lastLight then 1 - spent else spent
			if math.abs(width - state.pipFill) > PIP_EPSILON then
				state.pipFill = width
				fill.Size = RoundBar.size(width, PIP_WIDTH / PIP_HEIGHT)
			end
		end
	end
	-- The fuse's spark goes red with the clock, for the last thirty seconds. Written on change only.
	WaveTubes.setFuse(state.lastLight and red)

	--[[ LAST LIGHT over the clock, on the menu title's failing tube — rounded to
	     a hundredth, so the slow breath under the dips is a handful of writes a
	     second rather than one every frame. Steady under Reduce Motion. ]]
	local labelAlpha = 0
	if state.lastLight and state.told < 0 and not UiMotion.isReduced() then
		labelAlpha = math.floor(labelFlicker:alphaAt(os.clock()) * 100 + 0.5) / 100
	end
	if labelAlpha ~= state.labelAlpha then
		state.labelAlpha = labelAlpha
		waveLabel.TextTransparency = labelAlpha
	end

	--[[ The countdown owns the focal point, and it waits its turn: while the
	     WAVE CLEARED beat is still on screen there is nothing else in the middle
	     of the frame. ]]
	local wanted = state.active
		and state.card == nil
		and not state.rivals
		and (state.phase == PHASE.Prep or state.phase == PHASE.Breather or finale)

	local target = if wanted then 1 else 0
	if state.calloutAlpha ~= target then
		local step = dt / MOTION.Normal
		state.calloutAlpha = if target > state.calloutAlpha
			then math.min(state.calloutAlpha + step, 1)
			else math.max(state.calloutAlpha - step, 0)
		local fade = 1 - state.calloutAlpha
		calloutNumber.TextTransparency = fade
		calloutCaption.TextTransparency = math.min(fade * 1.4, 1)
		setCalloutShown(state.calloutAlpha > 0)
		if not callout.Visible then
			-- Nothing is left mid-punch: the next countdown starts at rest.
			hideCallout()
		end
	end

	if not callout.Visible then
		if state.told >= 0 then
			ownLine()
		end
		return
	end

	local seconds = if finale then roundLeft else phaseLeft
	local whole = math.ceil(seconds)
	local tense = whole <= TENSION_WINDOW

	if whole ~= state.calloutWhole then
		state.calloutWhole = whole
		calloutNumber.Text = tostring(whole)
		-- Every tick lands, and lands harder once the window is closing. The
		-- number moving is what a player catches out of the corner of an eye
		-- while they are looking at a doorway.
		-- As hard as it may: on a phone the swell would carry it into the strip.
		local place = state.place
		local kick = if tense or finale then PUNCH_TENSE else PUNCH_CALM
		calloutPunch:kick(1 + (if place then math.clamp(place.swell, 0, kick) else kick), PUNCH_DECAY)

		state.wantedSize = if finale or tense then TEXT.Title else TEXT.Display
		sizeNumber()
	end

	--[[ The number's colour and the caption have write paths of their own,
	     checked every frame rather than on the second: in the finale they
	     answer to the light, and stepping into it should turn the number white
	     on the frame the server says so, not up to a second later. The finale
	     number is the accent from forty to thirty-one, red from thirty, and
	     white while you are in the light. ]]
	local numberColor = if finale and mine
		then COLOR.TextPrimary
		elseif finale and red then COLOR.Danger
		elseif finale then COLOR.Accent
		elseif tense then COLOR.AccentBright
		else COLOR.Accent
	if numberColor ~= state.numberColor then
		state.numberColor = numberColor
		calloutNumber.TextColor3 = numberColor
	end

	local caption
	if finale then
		if not evac then
			caption = CAPTION.Hold
		elseif allIn then
			caption = CAPTION.AllIn
		elseif mine then
			caption = CAPTION.InLight
		elseif not standing then
			-- A survivor already out of the fight has no flare to run to.
			caption = CAPTION.Hold
		elseif red then
			caption = CAPTION.GetInLight
		else
			caption = CAPTION.GetToFlare
		end
	elseif state.phase == PHASE.Prep then
		--[[ "STARTS IN" rather than "FIRST WAVE IN" during the hold: the number
		     underneath is when the round STOPS WAITING, and the team can end it
		     sooner by readying. ]]
		caption = if state.holding then CAPTION.StartsIn else CAPTION.FirstWave
	else
		caption = CAPTION.NextWave
	end
	local waitingFor = caption.text
	if tense and not finale then
		caption = CAPTION.Brace
	end
	--[[ Where there is no room for the team's row under the number, which is on
	     every phone and under a boss bar and an event's banner anywhere, its count
	     rides the caption instead: IN THE LIGHT 3/4. A team of one has no count,
	     and ALL IN needs none. ]]
	local counted = evac and finale and alive >= 2 and caption ~= CAPTION.AllIn and not rowed
	local key = caption.code * 10000 + (if counted then inCount * 100 + alive else 0)
	if key ~= state.captionKey then
		state.captionKey = key
		calloutCaption.Text = if counted
			then string.format("%s %d/%d", caption.text, inCount, alive)
			else caption.text
		calloutCaption.TextColor3 = caption.color
	end

	--[[ Where the strip has left the countdown no room at all, which a boss bar
	     and an event's banner do on a small phone, the block's own line says it:
	     NEXT WAVE IN 10. Nothing else on the screen would. The clock under that
	     line is the whole round's, and Campaign has none before POWER ON. In the
	     finale it is the same clock, so there the line has only the words, and has
	     them as soon as there is no room for the caption: they are what to do. ]]
	local place = state.place
	local cut = place ~= nil and (place.largest <= 0 or finale and not place.captioned)
	local told = if cut then key * 1000 + whole else -1
	if told ~= state.told then
		if told < 0 then
			ownLine()
		else
			state.told = told
			waveLabel.Text = if finale then calloutCaption.Text else string.format("%s %d", waitingFor, whole)
			waveLabel.TextColor3 = if finale then caption.color else numberColor
		end
	end

	calloutPunch:step(dt)
end

-- ── public API ──────────────────────────────────────────────────────────────

--[[ How much room the block takes off the top of the screen. HudController
     drops its objective line below whatever this returns, so the two never
     stack on top of each other at the same margin. ]]
function WaveController:getReservedTopHeight(): number
	if state.short then
		return state.blockTop + LABEL_HEIGHT
	end
	-- Campaign's finale draws no pips and has no modifier: the strip starts under the clock.
	if state.clockOnly then
		return state.blockTop + LABEL_HEIGHT + LAYOUT.ElementGap + CLOCK_HEIGHT
	end
	if state.calm then
		return state.blockTop + RivalsKit.CardHeight
	elseif state.rivals then
		return state.blockTop + RIVALS_HEIGHT
	end
	return state.blockTop + BLOCK_HEIGHT
end

--[[ Whether the round block is on screen: TopStack asks before it tells a
     nametag that it is behind the clock. ]]
function WaveController:isBlockShown(): boolean
	return gui ~= nil and gui.Enabled and state.active and not state.calm
end

--[[ How far down the screen the middle of the countdown stands, in reference
     pixels: the focal point, or wherever the strip has pushed it (placeCallout).
     LastLightController draws the IN THE LIGHT box round the countdown and asks
     every frame it is up, because a boss bar arriving moves both. ]]
function WaveController:getCountdownCentre(): number
	local place = state.place
	return if place then place.centre else TouchLayout.now().height * FOCUS_Y
end

function WaveController:getWaveIndex(): number
	return state.waveIndex
end

function WaveController:getPhase(): string
	return state.phase
end

function WaveController:isBreather(): boolean
	return state.phase == PHASE.Breather
end

--[[
	MARQUEE asks this before it shows a boss card. A boss wave releases its
	first boss on the frame its poster goes up, so instead of a card landing on
	the poster, the poster's subtitle is re-typed as the card's line — `text`,
	"TANK · BURN IT AND KEEP SHOOTING.", in `color`, the tier's — and no card shows.

	True only when a boss poster went up inside UITheme.Marquee.FoldWindow and
	has not yet taken a line (WaveFx.foldBossLine has the rest of the rule). A
	hidden clock folds nothing: a line typed into a poster nobody can see is a
	boss nobody was told about, and the card can still tell them.
]]
function WaveController:foldBossLine(text: string, color: Color3): boolean
	if not state.visible or state.cinematic then
		return false
	end
	return WaveFx.foldBossLine(text, color)
end

--[[ Whether the countdown is on screen. MarqueeController asks it wherever the
     boss card and the countdown are the same pixels (Stage.sharesTop, below
     UITheme.Moment.ShareHeight, not only on a phone), before it puts a card up
     as well as while one is up: the countdown holds its band without asking
     anybody (Stage.occupy), so a boss card that is already up when it
     appears — the finale's countdown, at forty seconds with an extraction and
     thirty without — is the one that gives way.
     LastLightController asks it too: the IN THE LIGHT box frames the
     countdown, and goes up only while there is one to frame. ]]
function WaveController:isCountdownShown(): boolean
	return state.occupying
end

--[[
	Where the countdown's ink is while it is on screen: left, top, right and
	bottom, in reference pixels from the middle of the screen, which every
	ScaleLayer shares. Nothing at all while it is not.

	WaypointController asks every frame its arrow is drawn, and fades the arrow
	and its caption while either one crosses this box. At forty seconds the
	arrow points at the flare, the flare is where everybody turns to look, and
	on a desktop that put the chevron and EVAC on the seconds themselves for the
	whole run to the light. The box is the words and the number as they read
	now (inkWidth), round the callout's centre as it is laid out now, at the
	size every finale tick swells it to — so it does not breathe once a second
	with the punch, and nothing fading against it flickers at its edge.
	Nothing either in the moments a phone's strip leaves no room to draw it.
]]
function WaveController:getCountdownRect(): (number?, number?, number?, number?)
	local place = state.place
	if not (callout and gui.Enabled and state.occupying) or not place or place.largest <= 0 then
		return nil, nil, nil, nil
	end
	local factor = ScaleLayer.getFactor()
	local centre = (
		callout.AbsolutePosition
		+ callout.AbsoluteSize / 2
		- root.AbsolutePosition
		- root.AbsoluteSize / 2
	) / factor
	local swell = 1 + math.clamp(place.swell, 0, PUNCH_TENSE)
	local halfWidth = inkWidth() / 2 * swell
	local halfHeight = place.height / 2 * swell
	return centre.X - halfWidth, centre.Y - halfHeight, centre.X + halfWidth, centre.Y + halfHeight
end

--[[ Where a wave's card stands while one is up (THEY'RE COMING, WAVE 3
     CLEARED): its top and its foot, in reference pixels from the middle of the
     screen. It is as wide as the screen. Nothing while there is none. For the
     objective's arrow, which keeps off it as it keeps off the countdown. ]]
function WaveController:getCardBand(): (number?, number?)
	local card = if gui and gui.Enabled then WaveFx.getCard() else nil
	if not card then
		return nil, nil
	end
	local factor = ScaleLayer.getFactor()
	local top = (card.AbsolutePosition.Y - root.AbsolutePosition.Y - root.AbsoluteSize.Y / 2) / factor
	return top, top + card.AbsoluteSize.Y / factor
end

--[[ Seconds left in the whole round, and in the phase running right now. Both
     are derived from the same absolute stamps the block renders, so anything
     asking gets exactly what the player is looking at. ]]
function WaveController:getTimeRemaining(): number
	if not state.active then
		return 0
	end
	return math.max(state.roundEndsAt - Workspace:GetServerTimeNow(), 0)
end

function WaveController:getWaveTimeRemaining(): number
	if not state.active then
		return 0
	end
	return math.max(state.waveEndsAt - Workspace:GetServerTimeNow(), 0)
end

--[[ The main menu says this, and nothing else does. A card behind it would only be
     heard, stamps and all, with nothing on the screen they belong to: so what is up
     ends here, and none goes up until the menu has gone (start). ]]
function WaveController:setVisible(value: boolean)
	state.visible = value
	if gui then
		gui.Enabled = value and not state.cinematic
	end
	if not value then
		WaveFx.clear()
		WaveTubes.settle()
	end
end

--[[ The end-of-round cards take the whole frame; a wave clock counting down
     under one reads as a bug. OverlayController pushes this.

     Everything in flight ends on this frame rather than fading: a card, a
     spark, a tube halfway through striking — the tube comes on rather than
     going out, because the wave was still won. And the middle of the screen is
     handed back to nobody: Stage.clear cuts every moment queued or showing on
     it, the boss card included, since none of them belongs over a result. ]]
function WaveController:setCinematic(value: boolean)
	state.cinematic = value
	if gui then
		gui.Enabled = state.visible and not value
	end
	if value then
		WaveFx.clear()
		WaveTubes.settle()
		-- Built in init; a cinematic pushed before then has no countdown to cut.
		if callout then
			hideCallout()
		end
		Stage.clear()
	end
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

function WaveController:init()
	build()
	relayout()
	-- The countdown stands under the strip, so it moves whenever anything in the strip does.
	trove:add(TopStack.onChanged(placeCallout))
	refresh()

	for _, attribute in { GA.WaveIndex, GA.WavePhase, GA.WaveEndsAt, GA.RoundEndsAt } do
		trove:connect(Workspace:GetAttributeChangedSignal(attribute), refresh)
	end
end

function WaveController:start()
	trove:add(TouchLayout.onChanged(relayout))
	relayout()
	trove:connect(Remotes.Event.WaveChanged.OnClientEvent, function(payload: any)
		onWaveChanged(payload)
		-- The books are kept under the menu as well; only the card is not shown. See setVisible.
		if not state.visible then
			WaveFx.clear()
		end
	end)
	--[[ The cleared card's books: kills from StatsService's snapshots (it sends
	     one on every phase edge, right behind the WaveChanged it belongs to),
	     downs from the survivor state changes the server already broadcasts,
	     and money from the same balance-moved signal the HUD's "+$" pops off.
	     WaveFx keeps the tally; this only forwards. ]]
	trove:connect(Remotes.Event.StatsUpdated.OnClientEvent, WaveFx.noteStats)
	trove:connect(Remotes.Event.SurvivorStateChanged.OnClientEvent, WaveFx.noteSurvivorState)
	local profile = Registry.find("ProfileController")
	if profile and profile.earned then
		trove:add(profile.earned:connect(WaveFx.noteEarned))
	end
	-- Asked every frame of the finale for the countdown's words; see readLight.
	lightController = Registry.find("LastLightController")
	--[[ The modifier is written once at the top of a round, which for a client
	     already in the lobby is BEFORE the first WaveChanged and for one joining
	     mid-round is before they arrive. Both cases are covered — the changed
	     signal for the first, onInitialState's refresh for the second — and
	     neither on its own is. ]]
	trove:connect(Workspace:GetAttributeChangedSignal(GA.Modifier), refresh)
	--[[ The gate lifting changes the caption, the label and the bar's
	     denominator all at once. Without this the banner sits on "READY UP"
	     through the whole of prep. ]]
	trove:connect(Workspace:GetAttributeChangedSignal(GA.ReadyHold), refresh)
	--[[ Campaign's two, written only in a Campaign round: the true count,
	     which lands after the wave's other three attributes, and POWER ON,
	     which lands a step after the finale's first wave. Without them the
	     label would read the previous wave, and the finale would wait for
	     its next phase edge to say FINALE and show its clock. ]]
	trove:connect(Workspace:GetAttributeChangedSignal(GA.CampaignWave), refresh)
	-- EVERY MAN FOR THEMSELVES: somebody is out, and the mode itself, whichever of it lands last.
	trove:connect(Workspace:GetAttributeChangedSignal(GA.RivalsLeft), refresh)
	trove:connect(Workspace:GetAttributeChangedSignal(GA.Mode), refresh)
	trove:connect(Workspace:GetAttributeChangedSignal(GA.CampaignPowered), refresh)
	trove:connect(RunService.RenderStepped, update)
end

--[[ Attributes only fire their changed signal on the NEXT write, so a player
     dropping into wave 5 has to read them once on the way in or they see a
     blank block until the breather. ]]
function WaveController:onInitialState(_payload: any)
	refresh()
end

function WaveController:destroy()
	trove:destroy()
end

Registry.register("WaveController", WaveController)

return WaveController
