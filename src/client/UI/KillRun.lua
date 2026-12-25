--!strict
--[[
	KillRun — THE RUN: a kill count that rides beside the crosshair while a
	streak is alive.

	The streak used to be a flat red "%d KILLS" centred under the crosshair at
	0.62 of the screen. It was a text swap and nothing else — no punch, no
	sound, the same red at three kills as at sixty — and it sat on top of the
	interact prompt at 0.63, which is the one line a player in a fight actually
	has to read. The run says the same thing (how many kills in a row, each one
	inside KillFeedback.StreakWindow of the last) from somewhere it collides
	with nothing, and it says it with weight.

	── WHERE IT LIVES ──────────────────────────────────────────────────────────
	A rail from KillRun.RailOffset to RailOffset + RailWidth reference pixels
	right of centre — 64 to 120 — and ±35 down the crosshair's own line. That is
	the one strip of the middle of the screen nothing else claims: the crosshair
	reaches 53 at full spread and the kill diamond 59, the damage arrows start at
	124, and the waypoint ring sits at 156. On a phone (factor 0.75) it is 48-90
	real pixels right of centre with the count at 22.5. Nothing in it is Active,
	so a thumb dragging across it aims exactly as it would anywhere else.

	It draws on FL_Hitmarkers (layer 16), inside HitmarkerController's scale
	layer. HitmarkerController builds it and steps it from the one frame loop it
	already has. Top to bottom: the count, the word KILLS, the fuse, the money.

	── WHEN IT STAYS DOWN ──────────────────────────────────────────────────────
	Whenever the player cannot fight from the crosshair: down, hanging,
	pinned, dead, or with no body at all. Those are the states
	CrosshairController hides the reticle in, and HitmarkerController watches
	the local State and passes them on through setSuppressed. A rail that
	rides beside the crosshair has nothing to ride beside once the crosshair
	is gone, and in three of those states something else has taken the middle
	of a desktop's screen: OverlayController's status card, just under the
	middle and on a layer above this one, whose stencil title runs through the
	fuse and the money. The strip above was cleared of everything that draws
	while you are fighting, and the card is the one thing that draws while you
	are not.

	Kills keep coming in those states — a pistol on the floor still fires
	(WeaponConfig.firesWhileDowned), and a molotov thrown before the fall keeps
	burning — so going down ends the run at once, the way a takeover card
	does, and the money goes back to its popups. Kills after that still climb
	the pitch ladder, because the run is heard before it is seen, but nothing
	rises while the card is up. Getting up never brings the old run back. A
	run built from the floor is still a run, though, so if it is alive when
	the player stands, their next kill raises the rail on its count.

	── HOW A RUN READS ─────────────────────────────────────────────────────────
	  * Kills one and two draw nothing: two kills is Tuesday. The kill cue is
	    already climbing (below), so the run is heard before it is seen.
	  * The third slides the rail in from SlideFrom and punches the count.
	  * Every kill after that swaps the number and punches it, and three bodies
	    inside MultiWindow punch harder. The number just jumps — never a word,
	    never a "×6".
	  * The colour climbs at the tiers: white, then Accent at 10, AccentBright at
	    25, and from 50 a bright rule under the number that strikes on like
	    every other light in this game. Never the headshot gold, which means one
	    thing, and never red, which means another.
	  * The fuse is the time left before the run ends, drawn as a length. Every
	    kill refills it, and it greys for its last FuseWarn seconds. It never
	    turns Danger: a streak running out is not something that hurts you.
	  * When it does run out the count dims, the money punches once, and the
	    whole rail fades where it stands. Nothing flies to the wallet.

	── THE MONEY ───────────────────────────────────────────────────────────────
	While the rail is live, the "+$" popups that would otherwise climb out of
	the middle of the screen at 0.565 are collected here as one running total
	(absorbEarned, from HudController's earned handler). The wallet still moves
	on every payment and always shows the real balance; only the popup is
	folded in. The kill that RAISES the rail keeps its own popup: the server
	pays inside the infected death signal and sends HitConfirmed after it
	(EconomyService before DamageService's feedback step), so that kill's money
	has already been drawn by the time the rail exists. Everything after it is
	collected.

	── THE PITCH LADDER ────────────────────────────────────────────────────────
	onKill returns a pitch for the kill cue: PitchStep higher for every kill in
	the run, the first two included, capped at PitchCap, with PitchJitter of
	wobble either side so a long run never sounds like a scale being practised.
	HitmarkerController plays the cue with pitchAlpha 0.5, the middle of its
	band, because the band's own random spread is wider than one step and would
	bury the climb. A new run starts back at the bottom. The laddered range,
	about 0.99-1.33 across the two kill cues, stays clear of what stands
	behind Slam and ClockTickFinal, on the same samples; see AudioConfig.UI.

	── ONE INSTANCE, STEPPED BY ITS OWNER ──────────────────────────────────────
	Module-level state and one rail, so HitmarkerController (the kills) and
	HudController (the money) are talking about the same run without either
	knowing the other exists. No RenderStepped here, no Instance.new after
	build, and a frame with no rail on screen returns on its first line.

	── REDUCE MOTION ───────────────────────────────────────────────────────────
	No slide and no punches, and the rule fades on instead of striking. The
	count, the colour ladder, the fuse, the money and the pitch ladder all
	stay, because they are information, and the end still fades, because a
	fade is what Reduce Motion leaves everything.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local EconomyConfig = require(Shared.Config.EconomyConfig)
local UITheme = require(Shared.Config.UITheme)

local UiMotion = require(script.Parent.UiMotion)
local Widgets = require(script.Parent.Widgets)

local COLOR = UITheme.Color
local FEEL = UITheme.Feel
local FONT = UITheme.Font
local KILL = UITheme.KillFeedback
local RUN = UITheme.KillRun
local TEXT = UITheme.TextSize

--[[ The rows, top to bottom, in reference pixels from the top of the rail.
     They add up to RAIL_HEIGHT, which is 70: the ±35 the screen contract gives
     the rail. The money keeps its slot while it is hidden, so the count never
     moves when the first payment lands. ]]
local COUNT_HEIGHT = TEXT.Heading + 2
local RULE_HEIGHT = 2
local UNIT_TOP = COUNT_HEIGHT + RULE_HEIGHT + 1
local UNIT_HEIGHT = TEXT.Tiny + 1
local FUSE_TOP = UNIT_TOP + UNIT_HEIGHT + 3
local MONEY_TOP = FUSE_TOP + RUN.FuseHeight + 2
local MONEY_HEIGHT = TEXT.Small
local RAIL_HEIGHT = MONEY_TOP + MONEY_HEIGHT

--[[ Text strokes against the scene, the way everything that floats in the
     middle of this screen has one: a count over a lit sky or a wall of fire
     still has to read. ]]
local COUNT_STROKE = 0.35
local UNIT_STROKE = 0.5
local MONEY_STROKE = 0.4

--[[
	The count's size for each number of digits, worked out once at build:
	Heading for as long as the number fits the rail, shrinking toward Large
	past that, so three digits always fit in RailWidth.

	Measured here rather than left to TextScaled and a UITextSizeConstraint.
	The count carries a punching UIScale, and whether a size constraint caps
	the size the text is LAID OUT at or the size it is DRAWN at under a UIScale
	is the kind of engine detail that changes quietly. If it is the drawn size,
	a count already at its cap would never visibly punch at all. A plain
	TextSize scales with every UIScale above it — the scale layer depends on
	exactly that — so the punch is guaranteed whatever the constraint does.

	A digit is measured rather than a number, and the widest digit at that, so
	one table covers every count with that many digits.
]]
local COUNT_ROOM = RUN.RailWidth - 2 -- a hair inside the rail, for the stroke
local MAX_DIGITS = 6
-- One line, as wide as it likes. GetTextSize wraps at the bound it is given.
local MEASURE_BOUND = Vector2.new(9999, 100)
--[[ A digit's width in ems if TextService will not answer. Oswald runs well
     under this, so the guess errs small rather than overflowing the rail. ]]
local DIGIT_GUESS = 0.6

--[[ The fuse's length is rounded to whole reference pixels before it is
     written. It drains about 22 of them a second, so this is one write each
     time it visibly moves instead of one every frame. ]]
local FUSE_STEP = 1

-- The tiers, by what each one does to the count. KillRun.Tiers is {10, 25, 50}.
local TIER_ACCENT = RUN.Tiers[1]
local TIER_BRIGHT = RUN.Tiers[2]
local TIER_RULE = RUN.Tiers[3]

type Rail = {
	holder: Frame,
	count: TextLabel,
	rule: Frame,
	unit: TextLabel,
	fuse: Frame,
	money: TextLabel,
	countPunch: UiMotion.Punch,
	moneyPunch: UiMotion.Punch,
}

local KillRun = {}

local random = Random.new()
local rail: Rail? = nil
local countSizes: { number } = {}
--[[ The player cannot fight from the crosshair, so nothing rises and nothing
     is collected; see WHEN IT STAYS DOWN. Written only by setSuppressed. ]]
local suppressed = false

--[[
	The run.

	`count` is every kill in it, the first two included, because the pitch
	ladder counts them; `shownCount` is the number on the rail. The two part
	company when a run ends: the rail fading out keeps saying what the run it
	counted came to, while the next run is already counting underneath it.

	`kickPeak` and `kickTime` are the punch this frame's kills asked for. Kills
	do not punch the count themselves. Each says what it is worth, the
	strongest claim wins, and step lands it once — so six bodies in one frame
	are one hard beat rather than six restarts, and a tier crossed in the
	middle of a burst still gets its long punch.
]]
local run = {
	count = 0,
	-- When the run ends unless another kill lands first.
	endsAt = 0,
	shown = false,
	ended = false,
	endedAt = 0,
	risenAt = 0,
	shownCount = 0,
	money = 0,
	-- When the rule under the count started striking on.
	ruleAt = -math.huge,
	kickPeak = 0,
	kickTime = 0,
	moneyKick = 0,
	moneyKickTime = 0,
}

--[[ When each of the last MultiMin kills landed, round a ring: three bodies
     inside MultiWindow of each other is a multi-kill. The window is a tenth of
     StreakWindow, so a kill old enough to belong to an earlier run can never
     be inside it. ]]
local recent: { number } = table.create(RUN.MultiMin, -math.huge)
local recentCursor = 0

--[[ What is on screen now, so that every write below happens only when its
     value changes. build() writes exactly these values. ]]
local drawn = {
	x = 0,
	count = -1,
	size = 0,
	color = COLOR.TextPrimary,
	fuseWidth = 0,
	fuseColor = COLOR.Accent,
	fuseShown = true,
	fade = 0,
	rule = 1,
	money = -1,
	moneyShown = false,
}

-- ── construction ────────────────────────────────────────────────────────────

local function newLabel(
	parent: Instance,
	name: string,
	font: Enum.Font,
	size: number,
	color: Color3,
	stroke: number
): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	--[[ Pinned by its left edge, half-way down its row. The punches scale
	     about this point, so a count swelling to 1.6 grows AWAY from the
	     crosshair rather than back over the kill diamond. ]]
	label.AnchorPoint = Vector2.new(0, 0.5)
	label.BackgroundTransparency = 1
	label.BorderSizePixel = 0
	label.Font = font
	label.TextSize = size
	label.TextColor3 = color
	label.TextStrokeColor3 = COLOR.Background
	label.TextStrokeTransparency = stroke
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextYAlignment = Enum.TextYAlignment.Center
	label.Text = ""
	label.Parent = parent
	return label
end

local function newBar(parent: Instance, name: string, color: Color3, top: number, height: number): Frame
	local bar = Instance.new("Frame")
	bar.Name = name
	bar.Position = UDim2.fromOffset(0, top)
	bar.Size = UDim2.fromOffset(RUN.RailWidth, height)
	Widgets.round(bar)
	bar.BackgroundColor3 = color
	bar.BorderSizePixel = 0
	bar.Parent = parent
	return bar
end

local function measureCountSizes()
	local widest = 0
	for digit = 0, 9 do
		local ok, bounds = pcall(function()
			return TextService:GetTextSize(tostring(digit), TEXT.Heading, FONT.Display, MEASURE_BOUND)
		end)
		if ok and typeof(bounds) == "Vector2" then
			widest = math.max(widest, bounds.X)
		end
	end
	if widest <= 0 then
		widest = TEXT.Heading * DIGIT_GUESS
	end
	for digits = 1, MAX_DIGITS do
		countSizes[digits] =
			math.clamp(math.floor(TEXT.Heading * COUNT_ROOM / (digits * widest)), TEXT.Large, TEXT.Heading)
	end
end

-- ── drawing ─────────────────────────────────────────────────────────────────

--[[ The rail's distance right of centre. The rail owns its own Position: this
     is the only thing that writes it. ]]
local function setX(r: Rail, x: number)
	if drawn.x ~= x then
		drawn.x = x
		r.holder.Position = UDim2.new(0.5, x, 0.5, 0)
	end
end

local function setFuseShown(r: Rail, on: boolean)
	if drawn.fuseShown ~= on then
		drawn.fuseShown = on
		r.fuse.Visible = on
	end
end

local function setMoneyShown(r: Rail, on: boolean)
	if drawn.moneyShown ~= on then
		drawn.moneyShown = on
		r.money.Visible = on
	end
end

--[[ The number, its size and its colour. The colour IS the tier: there is no
     word for one, so the ladder has to be legible on its own — white, then the
     accent, then the bright accent — and a run that has ended is grey. ]]
local function drawCount(r: Rail)
	local value = run.shownCount
	if drawn.count ~= value then
		drawn.count = value
		local text = tostring(value)
		r.count.Text = text
		local size = countSizes[math.min(#text, MAX_DIGITS)] or TEXT.Heading
		if drawn.size ~= size then
			drawn.size = size
			r.count.TextSize = size
		end
	end

	local color = COLOR.TextPrimary
	if run.ended then
		color = COLOR.TextSecondary
	elseif value >= TIER_BRIGHT then
		color = COLOR.AccentBright
	elseif value >= TIER_ACCENT then
		color = COLOR.Accent
	end
	if drawn.color ~= color then
		drawn.color = color
		r.count.TextColor3 = color
		-- The rule under a fifty is part of the number, and dims with it.
		r.rule.BackgroundColor3 = if run.ended then COLOR.TextSecondary else COLOR.AccentBright
	end
end

--[[ RailWidth x the share of StreakWindow still left. Accent while there is
     time, TextSecondary for the last FuseWarn seconds — a warning, and
     deliberately not Danger. ]]
local function drawFuse(r: Rail, now: number)
	local remaining = math.max(run.endsAt - now, 0)
	local width = math.floor(RUN.RailWidth * remaining / KILL.StreakWindow / FUSE_STEP + 0.5) * FUSE_STEP
	if drawn.fuseWidth ~= width then
		drawn.fuseWidth = width
		r.fuse.Size = UDim2.fromOffset(width, RUN.FuseHeight)
	end
	local color = if remaining < RUN.FuseWarn then COLOR.TextSecondary else COLOR.Accent
	if drawn.fuseColor ~= color then
		drawn.fuseColor = color
		r.fuse.BackgroundColor3 = color
	end
end

--[[ The run's takings, hidden until the first payment lands. "+$" like the
     popups it replaces, so it reads as the same thing collected in one place. ]]
local function drawMoney(r: Rail)
	if run.money <= 0 then
		return
	end
	setMoneyShown(r, true)
	if drawn.money ~= run.money then
		drawn.money = run.money
		r.money.Text = "+" .. EconomyConfig.format(run.money)
	end
end

--[[ The bright rule under a count of fifty or more. It STRIKES on when the
     fiftieth kill lands — StrikeFast, since it is 56 by 2 — the same failing-
     tube flicker every light in the game makes, and under Reduce Motion it
     fades on instead (UiMotion.strikeAt). `fade` is the end-of-run fade. ]]
local function drawRule(r: Rail, now: number, fade: number)
	local transparency = 1
	if run.shownCount >= TIER_RULE then
		local lit = UiMotion.strikeAt(now - run.ruleAt, FEEL.StrikeFast)
		transparency = math.max(1 - lit, fade)
	end
	if drawn.rule ~= transparency then
		drawn.rule = transparency
		r.rule.BackgroundTransparency = transparency
		local visible = transparency < 1
		if r.rule.Visible ~= visible then
			r.rule.Visible = visible
		end
	end
end

--[[ The end-of-run fade, 0 to 1, over the whole rail. The fuse is already gone
     by then and the rule takes the fade through drawRule. ]]
local function paintFade(r: Rail, fade: number)
	if drawn.fade == fade then
		return
	end
	drawn.fade = fade
	r.count.TextTransparency = fade
	r.count.TextStrokeTransparency = UiMotion.lerp(COUNT_STROKE, 1, fade)
	r.unit.TextTransparency = fade
	r.unit.TextStrokeTransparency = UiMotion.lerp(UNIT_STROKE, 1, fade)
	r.money.TextTransparency = fade
	r.money.TextStrokeTransparency = UiMotion.lerp(MONEY_STROKE, 1, fade)
end

-- ── the run ─────────────────────────────────────────────────────────────────

-- Keeps the strongest punch any kill this frame has asked for.
local function want(peak: number, seconds: number)
	if peak > run.kickPeak or (peak == run.kickPeak and seconds > run.kickTime) then
		run.kickPeak = peak
		run.kickTime = seconds
	end
end

--[[ The third kill: the rail comes up, empty of money, from SlideFrom — or
     straight onto RailOffset under Reduce Motion. Also what a new run does if
     the last one's rail is still fading: it takes the rail back, whole. ]]
local function rise(now: number)
	run.shown = true
	run.ended = false
	run.risenAt = now
	run.shownCount = run.count
	run.money = 0
	run.moneyKick = 0
	run.ruleAt = -math.huge
	local r = rail
	if not r then
		return
	end
	r.countPunch:settle()
	r.moneyPunch:settle()
	paintFade(r, 0)
	setMoneyShown(r, false)
	setFuseShown(r, true)
	setX(r, if UiMotion.isReduced() then RUN.RailOffset else RUN.SlideFrom)
	drawCount(r)
	drawFuse(r, now)
	drawRule(r, now, 0)
	if not r.holder.Visible then
		r.holder.Visible = true
	end
end

--[[ The fuse has run out. The count dims, the money punches once where it
     stands, and step fades the rail from FadeDelay later. Called by step when
     it sees the time pass, or by onKill if a kill gets there first. ]]
local function endRun()
	run.ended = true
	run.endedAt = run.endsAt
	local r = rail
	if not r then
		return
	end
	setFuseShown(r, false)
	drawCount(r)
	if drawn.moneyShown then
		r.moneyPunch:kick(RUN.EndPunch, RUN.PunchTime)
	end
end

local function hide()
	run.shown = false
	run.ended = false
	run.kickPeak = 0
	run.kickTime = 0
	run.moneyKick = 0
	local r = rail
	if not r then
		return
	end
	r.countPunch:settle()
	r.moneyPunch:settle()
	if r.holder.Visible then
		r.holder.Visible = false
	end
end

-- ── the API ─────────────────────────────────────────────────────────────────

--[[ Builds the rail, hidden, inside `parent`: HitmarkerController's scale layer
     on FL_Hitmarkers. Once, at init; nothing here is created again. ]]
function KillRun.build(parent: Instance)
	measureCountSizes()

	local holder = Instance.new("Frame")
	holder.Name = "KillRun"
	--[[ Vertically centred on the crosshair, left edge at RailOffset. Never
	     Active: nothing here may take a touch from the thumb that is aiming. ]]
	holder.AnchorPoint = Vector2.new(0, 0.5)
	holder.Position = UDim2.new(0.5, RUN.RailOffset, 0.5, 0)
	holder.Size = UDim2.fromOffset(RUN.RailWidth, RAIL_HEIGHT)
	holder.BackgroundTransparency = 1
	holder.BorderSizePixel = 0
	holder.Visible = false

	local count = newLabel(holder, "Count", FONT.Display, TEXT.Heading, COLOR.TextPrimary, COUNT_STROKE)
	count.Position = UDim2.fromOffset(0, COUNT_HEIGHT / 2)
	count.Size = UDim2.fromOffset(RUN.RailWidth, COUNT_HEIGHT)
	local countScale = Instance.new("UIScale")
	countScale.Parent = count

	local rule = newBar(holder, "Rule", COLOR.AccentBright, COUNT_HEIGHT, RULE_HEIGHT)
	rule.BackgroundTransparency = 1
	rule.Visible = false

	local unit = newLabel(holder, "Unit", FONT.Body, TEXT.Tiny, COLOR.TextSecondary, UNIT_STROKE)
	unit.Position = UDim2.fromOffset(0, UNIT_TOP + UNIT_HEIGHT / 2)
	unit.Size = UDim2.fromOffset(RUN.RailWidth, UNIT_HEIGHT)
	unit.Text = "KILLS"

	local fuse = newBar(holder, "Fuse", COLOR.Accent, FUSE_TOP, RUN.FuseHeight)

	local money = newLabel(holder, "Money", FONT.Numeric, TEXT.Small, COLOR.Accent, MONEY_STROKE)
	money.Position = UDim2.fromOffset(0, MONEY_TOP + MONEY_HEIGHT / 2)
	money.Size = UDim2.fromOffset(RUN.RailWidth, MONEY_HEIGHT)
	money.Visible = false
	local moneyScale = Instance.new("UIScale")
	moneyScale.Parent = money

	holder.Parent = parent

	rail = {
		holder = holder,
		count = count,
		rule = rule,
		unit = unit,
		fuse = fuse,
		money = money,
		countPunch = UiMotion.Punch.new(countScale),
		moneyPunch = UiMotion.Punch.new(moneyScale),
	}
	drawn.x = RUN.RailOffset
	drawn.count = -1
	drawn.size = TEXT.Heading
	drawn.color = COLOR.TextPrimary
	drawn.fuseWidth = RUN.RailWidth
	drawn.fuseColor = COLOR.Accent
	drawn.fuseShown = true
	drawn.fade = 0
	drawn.rule = 1
	drawn.money = -1
	drawn.moneyShown = false
	hide()
end

--[[
	A kill, at `now` (os.clock()). Extends the run or starts a new one, raises
	the rail on the third kill, and asks for the punch this kill has earned.

	Returns the kill cue's pitch for this place in the run, to be played with
	pitchAlpha 0.5. Works whether or not the rail was built: the ladder is
	worth having even if the layer it draws on failed.
]]
function KillRun.onKill(now: number): number
	--[[ Measured from the LAST kill, so a run lasts for as long as the player
	     keeps killing and ends the moment they stop. ]]
	if now > run.endsAt then
		if run.shown and not run.ended then
			-- Over before the frame loop noticed; it still ends properly.
			endRun()
		end
		run.count = 0
	end
	run.count += 1
	run.endsAt = now + KILL.StreakWindow
	local count = run.count

	recentCursor = recentCursor % RUN.MultiMin + 1
	recent[recentCursor] = now
	local multi = now - recent[recentCursor % RUN.MultiMin + 1] <= RUN.MultiWindow

	--[[ Suppressed, the kill still counts and still climbs the ladder below,
	     but it asks for nothing on screen: no rise, no punch, no rule. A punch
	     asked for now would sit in kickPeak until the next rail and land on it
	     as the wrong beat. ]]
	if count >= KILL.StreakMin and not suppressed then
		if count == KILL.StreakMin or not run.shown or run.ended then
			rise(now)
			want(RUN.FirstPunch, RUN.PunchTime)
		else
			run.shownCount = count
			want(RUN.StepPunch, RUN.PunchTime)
		end
		if multi then
			want(RUN.MultiPunch, RUN.PunchTime)
		end
		for _, tier in RUN.Tiers do
			if count == tier then
				want(RUN.TierPunch, RUN.TierPunchTime)
			end
		end
		if count == TIER_RULE then
			run.ruleAt = now
		end
	end

	local pitch = math.min(1 + RUN.PitchStep * (count - 1), RUN.PitchCap)
	return pitch * (1 + random:NextNumber(-RUN.PitchJitter, RUN.PitchJitter))
end

--[[
	Money arrived (HudController's earned handler, before it draws a "+$").
	Returns true when the rail took it — the run is live and on screen — and the
	popup should not be drawn. False in every other case, including no rail at
	all and the player down or dead (setSuppressed), and the HUD then behaves
	exactly as it did before there was a run. A suppressed rail is never shown,
	so `suppressed` is already covered by `run.shown`; it is named anyway, so
	this answer does not hang on that staying true.
]]
function KillRun.absorbEarned(amount: number): boolean
	if rail == nil or suppressed or not run.shown or run.ended then
		return false
	end
	if typeof(amount) ~= "number" or amount <= 0 or os.clock() > run.endsAt then
		return false
	end
	run.money += amount
	run.moneyKick = RUN.MoneyPunch
	run.moneyKickTime = RUN.MoneyPunchTime
	return true
end

--[[ One frame, from HitmarkerController's loop, with the same clock onKill is
     given. Returns on its first line while no rail is on screen. ]]
function KillRun.step(dt: number, now: number)
	local r = rail
	if not r or not run.shown then
		return
	end

	--[[ Punches already moving advance first, so one kicked below is drawn at
	     its full peak on the frame it lands rather than a step into its decay. ]]
	r.countPunch:step(dt)
	r.moneyPunch:step(dt)

	if not run.ended and now > run.endsAt then
		endRun()
	end
	if run.kickPeak > 0 then
		r.countPunch:kick(run.kickPeak, run.kickTime)
		run.kickPeak = 0
		run.kickTime = 0
	end
	if run.moneyKick > 0 then
		r.moneyPunch:kick(run.moneyKick, run.moneyKickTime)
		run.moneyKick = 0
	end

	drawCount(r)
	drawMoney(r)
	if not run.ended then
		drawFuse(r, now)
	end

	local slide = if UiMotion.isReduced() then 1 else UiMotion.alpha(now - run.risenAt, RUN.SlideTime)
	setX(r, UiMotion.lerp(RUN.SlideFrom, RUN.RailOffset, UiMotion.ease.outQuad(slide)))

	local fade = if run.ended then UiMotion.alpha(now - run.endedAt - RUN.FadeDelay, RUN.FadeTime) else 0
	paintFade(r, fade)
	drawRule(r, now, fade)
	if fade >= 1 then
		hide()
	end
end

--[[ Everything off, at once, and the run forgotten: the next kill starts a new
     one at the bottom of the ladder. For the end of a round, for a takeover
     card — a count still on screen under YOU HELD OUT is a count nobody is
     reading — and for going down (setSuppressed). ]]
function KillRun.flush()
	run.count = 0
	run.endsAt = 0
	run.money = 0
	for index = 1, RUN.MultiMin do
		recent[index] = -math.huge
	end
	recentCursor = 0
	hide()
end

--[[
	True while the local player cannot fight from the crosshair; see WHEN IT
	STAYS DOWN. HitmarkerController calls it on every change of the local
	State, and once at start.

	Turning it on flushes the run, exactly as a takeover card does, so the
	rail goes at once rather than fading out under the status card's title,
	and the money is a popup again from the next payment. Turning it off only
	lifts the flag: the old run is gone already, and nothing comes back until
	a kill asks for it. A repeat of the current answer does nothing, so being
	pinned and then going down is one flush, not two.
]]
function KillRun.setSuppressed(on: boolean)
	local value = on == true
	if suppressed == value then
		return
	end
	suppressed = value
	if value then
		KillRun.flush()
	end
end

return KillRun
