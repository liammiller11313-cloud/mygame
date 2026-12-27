--!nonstrict
--[[
	HitmarkerController — the proof that the server agreed with you.

	Three marks, and the whole point is that they are distinguishable from
	PERIPHERAL VISION, without reading anything:

	  hit       a small cross,  UITheme.Hitmarker.NormalColor
	  headshot  a larger cross, gold, with the arms pushed outward
	  kill      an X — the same cross rotated by RotationOnKill — in red

	Shape, size and colour all differ, so a player who is looking at the next
	target still knows what happened to the last one. That is worth more than any
	number on screen, which is why the damage numbers are optional and the marks
	are not.

	── WHY ONE MARK PER KIND ───────────────────────────────────────────────────
	A shotgun blast resolves as up to ten separate HitConfirmed events inside one
	frame. Ten stacked hitmarkers is visual noise and ten instances is garbage;
	instead each kind owns exactly one mark that re-punches when it is hit again,
	so a blast lands as a single hard punch. Damage numbers aggregate for the
	same reason: one "112" reads, ten "11"s do not.

	── THE RUN ─────────────────────────────────────────────────────────────────
	A run of kills is counted on a rail beside the crosshair — UI/KillRun, which
	this file builds into its own layer and steps from its own loop. It
	replaced the "%d KILLS" line that used to sit under the crosshair at 0.62,
	on top of the interact prompt. Every kill is also a step up the kill cue's
	pitch, which is why the kill branch of mark() asks KillRun for the pitch
	before it plays anything. The rail stays down whenever the crosshair does
	for the player's own state — down, hanging, pinned, dead — because this
	file watches the local State and tells KillRun; see RUN_HIDDEN_STATES.

	── CRIT & CONFIRM ──────────────────────────────────────────────────────────
	The damage numbers say what KIND of hit it was, not only how much.

	  * A headshot's number is the headshot gold, whatever it hit — and for a
	    Common that is ALL it gets: the same Body size, the same life, the same
	    drift, no pop. Commons die three hundred times a round and the numbers
	    are on by default, so the floor stays flat here as everywhere.
	  * A number that earned weight — a special's kill, a boss's hit — is drawn
	    Large and pops.
	  * A boss gets ONE number. Fifty rounds into a Tank used to scatter fifty
	    numbers across the pool, which said nothing anybody could read and
	    evicted every Common's number on the way. Its hits now add up on a label
	    of their own that rides just above the latest hit point and lets go into
	    the ordinary drift once the shooting stops. A Common shot in the middle
	    of that still gets its own number from the pool. One number per BODY:
	    HitConfirmed names the boss, so a second Tank, or a Witch shot during a
	    Tank fight, is never added to the first one's total.

	A special's kill also gets a diamond out of the crosshair and its name,
	crossed out — UI/KillConfirm, built into this layer and stepped from this
	loop like the run. The crosshair flashes the gold for a headshot kill too
	(CrosshairController.flash), so one kill is one colour everywhere it shows.
	A kill made in a slide says SLIDE KILL in the same place, whatever it was.

	── PERFORMANCE ─────────────────────────────────────────────────────────────
	Every instance is built once at init and recycled. One RenderStepped, no
	allocation per hit, no tweens.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local AudioConfig = require(Shared.Config.AudioConfig)
local Enums = require(Shared.Enums)
local GoreConfig = require(Shared.Config.GoreConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Trove = require(Shared.Util.Trove)
local UITheme = require(Shared.Config.UITheme)
local InfectedConfig = require(Shared.Config.InfectedConfig)

local KillConfirm = require(script.Parent.KillConfirm)
local KillRun = require(script.Parent.KillRun)
local ScaleLayer = require(script.Parent.ScaleLayer)
local UiMotion = require(script.Parent.UiMotion)
local UiSound = require(script.Parent.UiSound)
local Widgets = require(script.Parent.Widgets)

local COLOR = UITheme.Color
local CONFIRM = UITheme.KillConfirm
local FONT = UITheme.Font
local KILL = UITheme.KillFeedback
local HITSTOP = GoreConfig.HitStop
local MARK = UITheme.Hitmarker
local STATE = Enums.SurvivorState
local TEXT = UITheme.TextSize

-- The punch is over well before the mark is: it snaps to size in the first
-- fifth of its life and spends the rest fading, which is what makes it read as
-- an impact rather than as an animation.
local PUNCH_FRACTION = 0.2

--[[ Hits inside this window are one event as far as the player is concerned —
     a shotgun blast, a burst — and their numbers add together. ]]
local AGGREGATE_WINDOW = 0.14

local NUMBER_POOL = 8
local NUMBER_LIFETIME = 0.85
local NUMBER_DRIFT = 34 -- pixels travelled upward over that lifetime
local NUMBER_SPREAD = 26 -- pixels of scatter, so two numbers never sit exactly on each other
--[[ Every pooled number is sized for the biggest thing it can be asked to show:
     a heavy number at TextSize.Large, five digits and a comma. The box is
     transparent, so it costs nothing when the number in it is a Common's
     "12". ]]
local NUMBER_WIDTH = 110
local NUMBER_HEIGHT = 26
local NUMBER_STROKE = 0.4

--[[ How far above its hit point the boss stack rides, which is how far a
     number has drifted by the end of its life.

     Not ON the hit point, which is where the stack's own spec would put it
     and where every other number starts. Those leave at once; the stack does
     not. It stays for as long as somebody is shooting the boss, and a gun's
     hit point is the reticle, so a stack on the hit point is a number parked
     over the crosshair for the whole of a Tank fight. Above it, it still
     follows every hit and the reticle stays clear. ]]
local STACK_LIFT = NUMBER_DRIFT
-- The stack's chase stops writing its Position once it is this close.
local STACK_EPSILON = 0.25

--[[ Where the kill cue sits inside its own pitch band while THE RUN ladders it:
     the middle. The band's random spread is wider than one step of the ladder,
     so a random draw would bury the climb. See KillRun's header. ]]
local LADDER_PITCH_ALPHA = 0.5

--[[ The local states THE RUN's rail stays down in: CrosshairController's
     HIDDEN_STATES, entry for entry, because the rail is the thing that rides
     beside the crosshair and has no business on screen once the crosshair
     has gone. Three of them also put OverlayController's status card up, whose
     title lands on the rail's rows on a desktop, so this is not only tidiness; see
     KillRun's WHEN IT STAYS DOWN. A copy rather than a shared table because
     CrosshairController keeps its list private, and a state added there has
     to be added here too. ]]
local RUN_HIDDEN_STATES: { [string]: boolean } = {
	[STATE.Incapacitated] = true,
	[STATE.LedgeHanging] = true,
	[STATE.Dead] = true,
	[STATE.Spectating] = true,
	[STATE.Pinned] = true,
}

local HitmarkerController = {}

local player = Players.LocalPlayer
local trove = Trove.new()
--[[ Scatter for the damage numbers, so two that land in the same frame do not
     sit exactly on top of each other. Lost once already: it lived next to the
     private playUi this file used to have and went with it, which made every
     damage number a nil-index error on the first shot that hit. ]]
local random = Random.new()

local gui: ScreenGui
--[[ The scaled content layer. A hitmarker is sized in reference pixels like
     everything else, so a 4K player does not get a speck. ]]
local root: Frame
local marks: { [string]: any } = {}
local numbers: { any } = {}
local numberCursor = 1

local state = {
	damageNumbers = true,
	lastNumber = nil :: any,
	lastNumberAt = 0,
	--[[ Two owners of the layer's Enabled, each with a flag of its own: the
	     main menu (setVisible) and OverlayController's takeover cards
	     (setCinematic). The layer shows only while neither is up. ]]
	visible = true,
	cinematic = false,
}

--[[
	The boss stack: one label of its own, so a boss's hits neither scatter
	across the pool nor ever become state.lastNumber — which is what keeps a
	Common's hit from being added to a Tank's running total, or the other way
	round.

	It adds while each hit lands within BossStackWindow of the last, chasing
	the newest hit point (less STACK_LIFT) at BossStackChase a second, so it
	follows the shooting without jittering between pellets. When the window
	passes with no hit it LETS GO: what it was showing is handed to a pool
	label at the spot it reached, which takes it through the same drift and
	fade as any other number, and this label is free for the next burst at
	once. A pump shotgun's next shell does not have to wait for the last
	one's number to finish leaving.

	`kick` and `kickTime` are the pop its hits asked for since the last frame;
	see wantPop.

	It counts ONE body. `boss` is the model it is counting, from HitConfirmed;
	a hit on any other boss is never added to it. See pushBossHit for where
	such a hit goes instead, and `side` for the label that takes it.
]]
local stack = {
	label = nil :: any,
	punch = nil :: any,
	active = false,
	total = 0,
	lastHitAt = 0,
	--[[ The body, or nil when no hit has named one. HitConfirmed's model
	     resolves only if this client has it, so one that never reached us
	     or is already gone arrives as nothing. A nil on either side counts
	     as the stack always has, by the window alone, and the first body
	     named after it is adopted. ]]
	boss = nil :: Instance?,
	--[[ The stack has counted the kill: its body is dead, and the next hit
	     on another one moves it at once (see pushBossHit). Cleared whenever
	     a stack lets go or opens. ]]
	finished = false,
	--[[ A pool label counting a SECOND boss that is under the same fire, and
	     the body it belongs to. Cleared by takeNumber when the ring takes the
	     label back; see pushSideHit. ]]
	side = nil :: any,
	sideBoss = nil :: Instance?,
	-- Where it is, where it is heading, and where it was last drawn.
	x = 0,
	y = 0,
	targetX = 0,
	targetY = 0,
	shownX = 0,
	shownY = 0,
	kick = 0,
	kickTime = 0,
}

-- ── construction ────────────────────────────────────────────────────────────

--[[ One mark: four bars radiating from centre inside a container that carries
     the rotation and the punch scale. Rotating the container rather than each
     bar is what makes the kill X land as one shape. ]]
local function buildMark(name: string, size: number, color: Color3, rotation: number)
	local holder = Instance.new("Frame")
	holder.Name = name
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.fromScale(0.5, 0.5)
	holder.Size = UDim2.fromOffset(size * 2, size * 2)
	holder.BackgroundTransparency = 1
	holder.Rotation = rotation
	holder.Visible = false
	holder.Parent = root

	local scale = Instance.new("UIScale")
	scale.Scale = 1
	scale.Parent = holder

	-- The inner gap keeps the target visible through the middle of the mark.
	local gap = size * 0.35
	local length = size - gap
	--[[ Round ends, and a pixel more for the X. A bar that is turned has a stair
	     down either side unless it has a corner, and a corner does nothing to one
	     two pixels wide. ]]
	local thickness = MARK.Thickness + (if rotation ~= 0 then 1 else 0)

	local bars: { Frame } = {}
	for index = 1, 4 do
		local bar = Instance.new("Frame")
		bar.Name = "Bar" .. index
		bar.AnchorPoint = Vector2.new(0.5, 0.5)
		bar.BackgroundColor3 = color
		bar.BorderSizePixel = 0
		local vertical = index <= 2
		bar.Size = if vertical
			then UDim2.fromOffset(thickness, length)
			else UDim2.fromOffset(length, thickness)
		Widgets.round(bar)
		local offset = gap + length * 0.5
		if index == 1 then
			bar.Position = UDim2.new(0.5, 0, 0.5, -offset)
		elseif index == 2 then
			bar.Position = UDim2.new(0.5, 0, 0.5, offset)
		elseif index == 3 then
			bar.Position = UDim2.new(0.5, -offset, 0.5, 0)
		else
			bar.Position = UDim2.new(0.5, offset, 0.5, 0)
		end
		bar.Parent = holder
		bars[index] = bar
	end

	return {
		holder = holder,
		scale = scale,
		bars = bars,
		--[[ `baseDuration` is what this mark is worth unweighted; `duration` is
		     what the strike in progress is using. A heavy kill raises the second
		     and leaves the first alone, so the next Common is short again. ]]
		baseDuration = MARK.Duration,
		duration = MARK.Duration,
		rest = 1,
		elapsed = math.huge,
	}
end

--[[ One damage-number label, centred on its position so a pop swells it in
     place. The UIScale is the pop's, and UiMotion.Punch is the only thing
     that writes it. ]]
local function newNumberLabel(name: string): (TextLabel, UIScale)
	local label = Instance.new("TextLabel")
	label.Name = name
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.BackgroundTransparency = 1
	label.Font = FONT.Numeric
	label.TextSize = TEXT.Body
	label.TextColor3 = COLOR.TextPrimary
	label.TextStrokeTransparency = NUMBER_STROKE
	label.TextStrokeColor3 = COLOR.Background
	label.Size = UDim2.fromOffset(NUMBER_WIDTH, NUMBER_HEIGHT)
	label.Visible = false
	label.Text = ""
	label.Parent = root

	local scale = Instance.new("UIScale")
	scale.Parent = label
	return label, scale
end

local function buildNumbers()
	for index = 1, NUMBER_POOL do
		local label, scale = newNumberLabel("Damage" .. index)
		numbers[index] = {
			label = label,
			punch = UiMotion.Punch.new(scale),
			elapsed = math.huge,
			total = 0,
			originX = 0,
			originY = 0,
			--[[ What the number's hits have earned: Large and a pop for weight,
			     and its colour — the gold if any of them was a headshot. ]]
			heavy = false,
			color = COLOR.TextPrimary,
			-- What the label is showing, so each is written only when it changes.
			shownSize = TEXT.Body,
			shownColor = COLOR.TextPrimary,
			-- The pop asked for since the last frame; see wantPop.
			kick = 0,
			kickTime = 0,
		}
	end

	--[[ The boss stack's own label, built last so it draws over the pool: it
	     is the one number on screen that is still counting. Always Large, and
	     always the accent, which is this HUD's "read this first" colour: it
	     cannot be mistaken for a body hit's white or a headshot's gold, and it
	     is not the red that means something is hurting YOU. ]]
	local label, scale = newNumberLabel("BossStack")
	label.TextSize = TEXT.Large
	label.TextColor3 = COLOR.Accent
	stack.label = label
	stack.punch = UiMotion.Punch.new(scale)
end

local function build()
	gui = Instance.new("ScreenGui")
	gui.Name = "FL_Hitmarkers"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = UITheme.DisplayOrder.Hitmarker
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = player:WaitForChild("PlayerGui")
	trove:add(gui)

	root = ScaleLayer.new(gui, "Scaled")

	--[[ CRIT & CONFIRM's diamonds and kill tags. First, so the diamonds draw
	     under the marks: the X is the fact and the ring is its echo. The tags
	     sit on a ZIndex of their own above everything on this layer, because
	     a name is the one thing here that has to be read. See KillConfirm. ]]
	KillConfirm.build(root)

	marks.Hit = buildMark("Hit", MARK.Size, MARK.NormalColor, 0)
	marks.Headshot = buildMark("Headshot", MARK.HeadshotSize, MARK.HeadshotColor, 0)
	marks.Kill = buildMark("Kill", MARK.KillSize, MARK.KillColor, MARK.RotationOnKill)
	marks.Kill.baseDuration = MARK.KillDuration
	marks.Kill.duration = MARK.KillDuration

	--[[ Same X, same size, same duration as a kill — it IS a kill. Only the
	     colour says which kind. See UITheme.Hitmarker.HeadshotKillColor. ]]
	marks.HeadshotKill = buildMark("HeadshotKill", MARK.KillSize, MARK.HeadshotKillColor, MARK.RotationOnKill)
	marks.HeadshotKill.baseDuration = MARK.KillDuration
	marks.HeadshotKill.duration = MARK.KillDuration

	--[[ THE RUN's rail, right of the crosshair at +64 to +120 — clear of the
	     kill X, the damage arrows and the waypoint ring. It is a reward rather
	     than a readout, so it never appears for the first two kills and never
	     survives a lull; see KillRun. Built before the damage numbers, so a
	     number drifting across it draws on top. ]]
	KillRun.build(root)

	buildNumbers()
end

-- ── kills ───────────────────────────────────────────────────────────────────

--[[ How much of the heavy treatment this kill earns, 0-1. An unknown class —
     an environmental kill, a class added later and not yet weighted — reads as
     a Common, which is the safe direction to be wrong in: it under-rewards
     rather than shaking the screen for something trivial. ]]
local function killWeight(kind: string?): number
	if typeof(kind) ~= "string" then
		return 0
	end
	local weight = KILL.Weight[kind]
	if weight then
		return weight
	end
	--[[ A kind the table does not name yet weighs what its definition says it
	     is, so the next boss added does not land as a Common. ]]
	local definition = InfectedConfig.get(kind)
	if definition then
		return if definition.isBoss then 1 elseif definition.isSpecial then 0.4 else 0
	end
	return 0
end

-- ── audio ───────────────────────────────────────────────────────────────────

-- ── marks ───────────────────────────────────────────────────────────────────

--[[
	Strikes a mark, optionally weighted by what died.

	`weight` grows the mark and holds it longer, so a Tank's X is visibly bigger
	and lasts twice as long as a Common's. The resting scale is stored on the
	mark rather than assumed to be 1, because the punch decays TOWARD it: without
	that, a heavy kill would snap back to Common size a fifth of the way through
	its own animation, which looks like a glitch rather than a reward.
]]
local function punch(mark: any, weight: number?)
	local heft = math.clamp(weight or 0, 0, 1)
	mark.rest = 1 + heft * (KILL.SizeGain - 1)
	mark.duration = mark.baseDuration * (1 + heft * (KILL.DurationGain - 1))
	mark.elapsed = 0
	mark.holder.Visible = true
	mark.scale.Scale = MARK.ScalePunch * mark.rest
	for _, bar in mark.bars do
		bar.BackgroundTransparency = 0
	end
end

--[[ Where a damage number starts: on the target if it is on screen, at the
     crosshair if the camera cannot see the hit (a pierced body, a hit behind a
     corner). Never off-screen, where it would silently cost the player their
     only readout of what the shot did. ]]
--[[ Where a damage number goes, in LAYER pixels rather than screen pixels.

     WorldToViewportPoint answers in real hardware pixels, and the numbers are
     drawn inside the scale layer, where an offset is multiplied by the layer's
     factor before it reaches the screen. Handing the layer a raw viewport point
     would put the number at 1.35x its position on a 4K display — off the bottom
     right of the screen for anything near the edge. Dividing here converts once,
     at the boundary, so everything downstream stays in one coordinate space. ]]
local function screenPointFor(position: Vector3?): (number, number)
	local camera = Workspace.CurrentCamera
	local factor = ScaleLayer.getFactor()

	if position and camera then
		local point, onScreen = camera:WorldToViewportPoint(position)
		if onScreen then
			return point.X / factor, point.Y / factor
		end
	end
	local viewport = camera and camera.ViewportSize or Vector2.new(1920, 1080)
	return viewport.X * 0.5 / factor, viewport.Y * 0.5 / factor
end

-- ── damage numbers ──────────────────────────────────────────────────────────

--[[ A damage figure as text, thousands grouped. A boss stack runs to four and
     five digits, and "12450" has to be counted where "12,450" is read. ]]
local function digits(value: number): string
	local text = tostring(math.floor(value + 0.5))
	if #text <= 3 then
		return text
	end
	local count = 1
	while count > 0 do
		text, count = string.gsub(text, "^(%-?%d+)(%d%d%d)", "%1,%2")
	end
	return text
end

--[[ Writes the size and colour a pooled number's hits have earned, each only
     when it changed. ]]
local function styleNumber(entry: any)
	local size = if entry.heavy then TEXT.Large else TEXT.Body
	if entry.shownSize ~= size then
		entry.shownSize = size
		entry.label.TextSize = size
	end
	if entry.shownColor ~= entry.color then
		entry.shownColor = entry.color
		entry.label.TextColor3 = entry.color
	end
end

--[[
	Asks for a pop on a number (a pool entry or the stack), keeping the
	strongest any hit has asked for since the last frame; update lands it.

	Not kicked here, because here is a remote handler, and a frame's
	RenderStepped always runs between a remote and the next draw. A pop kicked
	now would be stepped once before anyone saw it — at 60 fps that is a third
	of a 0.06 s pop gone, and the 1.4 never on screen. Landed by update after
	the punches already moving have stepped, it is drawn at its full peak on
	the frame it belongs to. Ten pellets in one frame are one pop, the
	strongest, rather than ten restarts. (THE RUN lands its punches the same
	way, for the same reason; see KillRun.)
]]
local function wantPop(holder: any, peak: number, seconds: number)
	if peak > holder.kick or (peak == holder.kick and seconds > holder.kickTime) then
		holder.kick = peak
		holder.kickTime = seconds
	end
end

-- Advances a number's pop, then lands the one asked for since the last frame.
local function stepPop(holder: any, dt: number)
	holder.punch:step(dt)
	if holder.kick > 0 then
		holder.punch:kick(holder.kick, holder.kickTime)
		holder.kick = 0
		holder.kickTime = 0
	end
end

--[[ The next pool label, round the ring: the oldest, which is the number a
     player has finished reading. It is never left as the burst a later hit
     could add itself to; the caller decides whether it becomes one. ]]
local function takeNumber(): any
	local entry = numbers[numberCursor]
	numberCursor = (numberCursor % NUMBER_POOL) + 1
	if state.lastNumber == entry then
		state.lastNumber = nil
	end
	if stack.side == entry then
		stack.side = nil
		stack.sideBoss = nil
	end
	entry.kick = 0
	entry.kickTime = 0
	entry.punch:settle()
	return entry
end

--[[ The stack lets go: what it shows is handed to a pool label at the spot it
     reached, which drifts and fades it like any other number, and the stack's
     own label is free for the next burst on this frame. ]]
local function releaseStack()
	--[[ A pop asked for this frame and not yet played goes with the number.
	     A round that kills one boss and pierces into the next lets go of the
	     stack before the frame loop has played the kill's pop. ]]
	local kick, kickTime = stack.kick, stack.kickTime
	stack.active = false
	stack.boss = nil
	stack.finished = false
	stack.kick = 0
	stack.kickTime = 0
	stack.punch:settle()
	stack.label.Visible = false

	local entry = takeNumber()
	entry.total = stack.total
	entry.elapsed = 0
	entry.originX = stack.x
	entry.originY = stack.y
	entry.heavy = true
	entry.color = COLOR.Accent
	entry.label.Text = stack.label.Text
	styleNumber(entry)
	entry.label.Visible = true
	if kick > 0 then
		wantPop(entry, kick, kickTime)
	end
end

--[[ The stack off at once, with nothing handed on: damage numbers switched
     off, the round over, a takeover card. ]]
local function dropStack()
	stack.active = false
	stack.boss = nil
	stack.finished = false
	--[[ The side label is a pool label and finishes like one, but it is no
	     longer the side: a stack opened after this must not take it back. ]]
	stack.side = nil
	stack.sideBoss = nil
	stack.kick = 0
	stack.kickTime = 0
	if stack.punch then
		stack.punch:settle()
	end
	if stack.label then
		stack.label.Visible = false
	end
end

-- The side label, if it is still counting `boss` and still on screen.
local function sideFor(boss: Instance?): any
	local entry = stack.side
	if boss ~= nil and entry ~= nil and stack.sideBoss == boss and entry.elapsed < NUMBER_LIFETIME then
		return entry
	end
	return nil
end

--[[
	A hit on a second boss while the stack is busy with the first.

	Its own pool label, keyed to its body, opened with the stack's heavy pop
	and re-punched like the stack on every hit after that. Unlike the stack it
	does not stay: a hit adds to it without restarting its life, so it drifts
	and fades like any other number, and the next hit on that body after it
	has gone opens another. A body behind the one being shot gets one number
	a second or so, rather than a label parked over it for the whole fight.
]]
local function pushSideHit(damage: number, x: number, y: number, heavy: boolean, boss: Instance)
	local entry = sideFor(boss)
	if entry then
		entry.total += damage
		entry.label.Text = digits(entry.total)
		wantPop(entry, CONFIRM.BossPunch, CONFIRM.BossPunchTime)
	else
		entry = takeNumber()
		entry.total = damage
		entry.elapsed = 0
		entry.originX = x
		entry.originY = y
		entry.heavy = true
		entry.color = COLOR.Accent
		entry.label.Text = digits(damage)
		styleNumber(entry)
		entry.label.Visible = true
		stack.side = entry
		stack.sideBoss = boss
		wantPop(entry, CONFIRM.HeavyPop, CONFIRM.HeavyPopTime)
	end
	if heavy then
		wantPop(entry, CONFIRM.HeavyPop, CONFIRM.HeavyPopTime)
	end
end

--[[ The stack is about to count `boss`. If that body still has a side label,
     the label's hits are the start of the stack: they join its total and the
     label goes, so a body that spent a moment on the side does not finish
     the fight with two numbers. Returns what the label had counted. ]]
local function takeSide(boss: Instance?): number
	local carried = sideFor(boss)
	if not carried then
		return 0
	end
	stack.side = nil
	stack.sideBoss = nil
	carried.elapsed = math.huge
	carried.kick = 0
	carried.kickTime = 0
	carried.punch:settle()
	carried.label.Visible = false
	return carried.total
end

--[[
	A hit on a boss. Adds to the stack if the last hit was inside the window
	— opening a new one otherwise — and points it at this hit. A stack opens
	with the heavy pop and re-punches more gently on every hit after that;
	the kill that finishes the boss pops at full strength again.

	`boss` is the body, and the stack only ever counts one. A Tank pack is two
	or three Tanks at once, and a Witch can be shot in the middle of a Tank
	fight; summing them made one number that belonged to nobody. So a hit on
	another body goes one of two ways:

	  * The player has MOVED ON to it — the stack's own body has not been hit
	    for AGGREGATE_WINDOW, and this one has no side label — and the stack
	    goes with them: it lets go, and a new one opens on this body.
	  * Both bodies are under the SAME fire — the stack's body was hit inside
	    AGGREGATE_WINDOW, or this body already has a side label — and this hit
	    goes to the side label instead (pushSideHit). One round through two
	    Tanks standing in line is two hits in one frame, because infected are
	    pierceable and every pierced body is its own applyDamage, and a
	    shotgun blast across two of them interleaves its pellets. Moving the
	    stack on every one of those would hand a number to the pool twice a
	    round, every round — the scatter the stack exists to prevent, at twice
	    the rate. The side label's body takes it over once the stack lets go
	    (takeSide).

	Unless the stack's body is DEAD. The kill leaves its number up and popped
	for BossStackWindow, and nothing is under the same fire as a corpse, so
	once the stack has counted a kill (`finished`) the next hit on another
	body moves it at once. That is where most switches happen — the first
	Tank of a pack goes down and the gun swings to the next — and with an
	automatic it was the slow case: the new body's first round lands inside
	AGGREGATE_WINDOW of the kill, and every round after it fed a side label
	until the dead body's stack timed out, half a second of a frozen total
	beside a drifting, fading one.

	Between two LIVING bodies that half second stands. A clean switch and the
	first pass of a sweep across two Tanks look the same when the first round
	lands on the new body, and nothing says whether the player is coming
	back. A shorter hold on the side label's claim was tried: it moved the
	stack on half the blasts of a semi-auto shotgun straddling two Tanks,
	whose cycle outlasted the hold, and restarted both totals on every pass
	of a sweep.

	With no body on either side (`boss` nil, or a stack that has not been
	told one) it counts exactly as it always has, by the window alone.
]]
local function pushBossHit(damage: number, position: Vector3?, heavy: boolean, now: number, boss: Instance?)
	local x, y = screenPointFor(position)
	y -= STACK_LIFT

	if stack.active and now - stack.lastHitAt > CONFIRM.BossStackWindow then
		-- Over, and the frame loop has not got round to saying so yet.
		releaseStack()
	end
	if stack.active and boss ~= nil and stack.boss ~= nil and boss ~= stack.boss then
		if not stack.finished and (now - stack.lastHitAt < AGGREGATE_WINDOW or sideFor(boss) ~= nil) then
			pushSideHit(damage, x, y, heavy, boss)
			return
		end
		releaseStack()
	end
	if stack.active then
		stack.total += damage
		if stack.boss == nil and boss ~= nil then
			stack.boss = boss
			stack.total += takeSide(boss)
		end
		wantPop(stack, CONFIRM.BossPunch, CONFIRM.BossPunchTime)
	else
		stack.active = true
		stack.boss = boss
		stack.finished = false
		stack.total = damage + takeSide(boss)
		stack.x, stack.y = x, y
		stack.shownX, stack.shownY = x, y
		stack.label.Position = UDim2.fromOffset(x, y)
		stack.label.Visible = true
		wantPop(stack, CONFIRM.HeavyPop, CONFIRM.HeavyPopTime)
	end
	if heavy then
		wantPop(stack, CONFIRM.HeavyPop, CONFIRM.HeavyPopTime)
		--[[ The kill: this body takes nothing more (a dead one is dealt 0).
		     Only a kill that names its body — any that reaches this line is
		     then the stack's own. One with no body could have been anybody's,
		     and the stack goes on counting by the window, as it always has. ]]
		if boss ~= nil then
			stack.finished = true
		end
	end
	stack.targetX, stack.targetY = x, y
	stack.lastHitAt = now
	stack.label.Text = digits(stack.total)
end

--[[ The stack's frame: let go once the window has passed, otherwise pop and
     chase. The chase is the HUD's own exponential approach, written only once
     it has moved a visible amount. Under Reduce Motion the stack stays where
     it opened — still counting, still the accent, just not travelling. ]]
local function stepStack(dt: number, now: number)
	if not stack.active then
		return
	end
	if now - stack.lastHitAt > CONFIRM.BossStackWindow then
		releaseStack()
		return
	end
	stepPop(stack, dt)
	if UiMotion.isReduced() then
		return
	end
	local follow = math.min(dt * CONFIRM.BossStackChase, 1)
	stack.x += (stack.targetX - stack.x) * follow
	stack.y += (stack.targetY - stack.y) * follow
	if
		math.abs(stack.x - stack.shownX) > STACK_EPSILON
		or math.abs(stack.y - stack.shownY) > STACK_EPSILON
	then
		stack.shownX, stack.shownY = stack.x, stack.y
		stack.label.Position = UDim2.fromOffset(stack.x, stack.y)
	end
end

--[[
	A damage number for one hit.

	`isHeadshot` makes it the headshot gold. `heavy` — a kill KillFeedback
	weighs above zero — makes it Large, and pops it HeavyPop over HeavyPopTime.
	`isBoss` sends it to the stack instead of the pool, and `boss` says which
	body's stack (see pushBossHit).

	A hit that lands inside AGGREGATE_WINDOW of the last joins that number, and
	can only RAISE it: a headshot pellet turns the burst orange, one that kills
	turns it gold, a special's death in it makes it heavy. Never the other way, so the pellet that missed the head
	does not take the gold back off the one that found it.
]]
local function pushNumber(
	damage: number,
	position: Vector3?,
	isHeadshot: boolean,
	isBoss: boolean,
	heavy: boolean,
	boss: Instance?,
	killed: boolean
)
	if not state.damageNumbers or damage <= 0 then
		return
	end

	local now = os.clock()
	if isBoss then
		pushBossHit(damage, position, heavy, now, boss)
		return
	end

	local recent = state.lastNumber
	if recent and now - state.lastNumberAt < AGGREGATE_WINDOW and recent.elapsed < NUMBER_LIFETIME then
		-- Same burst: add to the number already on screen.
		recent.total += damage
		recent.elapsed = 0
		recent.label.Text = digits(recent.total)
		if isHeadshot and killed then
			recent.color = MARK.HeadshotKillColor
		elseif isHeadshot and recent.color ~= MARK.HeadshotKillColor then
			recent.color = MARK.HeadshotColor
		end
		if heavy then
			recent.heavy = true
			wantPop(recent, CONFIRM.HeavyPop, CONFIRM.HeavyPopTime)
		end
		styleNumber(recent)
		state.lastNumberAt = now
		return
	end

	local entry = takeNumber()
	local x, y = screenPointFor(position)
	entry.total = damage
	entry.elapsed = 0
	entry.originX = x + random:NextNumber(-NUMBER_SPREAD, NUMBER_SPREAD)
	entry.originY = y + random:NextNumber(-NUMBER_SPREAD * 0.5, NUMBER_SPREAD * 0.5)
	entry.label.Text = digits(damage)
	--[[ Orange for a head that was hit and lives, as the mark beside it. Gold,
	     the kill X's and the crosshair's, for the one that killed: with a small gun
	     the first of two has to be told from the second. ]]
	entry.color = if not isHeadshot
		then COLOR.TextPrimary
		elseif killed then MARK.HeadshotKillColor
		else MARK.HeadshotColor
	entry.heavy = heavy
	if heavy then
		wantPop(entry, CONFIRM.HeavyPop, CONFIRM.HeavyPopTime)
	end
	styleNumber(entry)
	entry.label.Visible = true

	state.lastNumber = entry
	state.lastNumberAt = now
end

local function update(dt: number)
	local now = os.clock()
	KillRun.step(dt, now)
	KillConfirm.step(now)
	--[[ Before the pool: a stack that lets go this frame hands its number to a
	     pool label, and the loop below has to draw that label on this same
	     frame or the number blinks out for one. ]]
	stepStack(dt, now)

	for _, mark in marks do
		if mark.elapsed < mark.duration then
			mark.elapsed += dt
			local alpha = math.clamp(mark.elapsed / mark.duration, 0, 1)

			-- Scale collapses over the first fifth, transparency runs the whole
			-- way: the mark is at full size and already fading by the time the
			-- eye finds it, which is what makes it feel like a strike.
			local punchAlpha = math.min(alpha / PUNCH_FRACTION, 1)
			local rest = mark.rest or 1
			mark.scale.Scale = rest * (MARK.ScalePunch + (1 - MARK.ScalePunch) * punchAlpha)
			for _, bar in mark.bars do
				bar.BackgroundTransparency = alpha
			end

			if alpha >= 1 then
				mark.holder.Visible = false
			end
		end
	end

	for _, entry in numbers do
		if entry.elapsed < NUMBER_LIFETIME then
			stepPop(entry, dt)
			entry.elapsed += dt
			local alpha = math.clamp(entry.elapsed / NUMBER_LIFETIME, 0, 1)
			entry.label.Position = UDim2.fromOffset(entry.originX, entry.originY - NUMBER_DRIFT * alpha)
			entry.label.TextTransparency = alpha * alpha
			entry.label.TextStrokeTransparency = NUMBER_STROKE + alpha * (1 - NUMBER_STROKE)
			if alpha >= 1 then
				entry.label.Visible = false
				if state.lastNumber == entry then
					state.lastNumber = nil
				end
			end
		end
	end
end

-- ── public API ──────────────────────────────────────────────────────────────

--[[ Shows the mark that fits what happened. A kill outranks a headshot, because
     the kill is the fact the player needs; the headshot sound still carries the
     region.

     `isBoss` is HitConfirmed's own flag, on every hit and not only a kill: it
     is what sends a boss's damage to the stack rather than the pool. `boss`
     is HitConfirmed's model for that boss, which keeps two bosses out of one
     total. Both optional, so a call written before the stack existed still
     marks exactly as it did, and a boss hit with no body counts as it always
     has. ]]
function HitmarkerController:mark(
	killed: boolean,
	isHeadshot: boolean,
	damage: number?,
	position: Vector3?,
	kind: string?,
	isBoss: boolean?,
	boss: Instance?,
	inSlide: boolean?,
	finisher: string?,
	rival: string?
)
	local now = os.clock()
	local weight = 0
	if killed and rival then
		--[[ Another player, in EVERY MAN FOR THEMSELVES: the mark, the sound and their name, once.
		     No part of THE RUN and no number, which are the zombies'. ]]
		punch(if isHeadshot then marks.HeadshotKill else marks.Kill, 1)
		if isHeadshot then
			UiSound.play(AudioConfig.UI.HeadshotMarker)
		end
		UiSound.play(AudioConfig.UI.KillMarker)
		local x, y = screenPointFor(position)
		KillConfirm.onRival(rival, isHeadshot, x, y, now)
	elseif killed then
		weight = killWeight(kind)
		--[[ isHeadshot was passed all the way down here and then read only in the
		     branch for hits that DID NOT kill — so the one outcome worth marking
		     most was the one outcome with no mark of its own. ]]
		punch(if isHeadshot then marks.HeadshotKill else marks.Kill, weight)
		--[[ THE RUN. Every kill extends it (or starts a new one), and every kill
		     in it is one step up the kill cue's pitch — the first two included,
		     so the run is heard climbing before its rail appears on the third. ]]
		local pitch = KillRun.onKill(now)
		--[[ A kill sounds like a kill. It used to sound exactly like a hit, which
		     meant the single most important fact in the game — did that thing die
		     — had to be READ off the crosshair, and in a horde the crosshair is
		     covered in bodies. The boss cue is a separate, lower band again: a
		     Tank going down is the loudest thing that happens in a round. ]]
		--[[ And it sounds like one. The boss cue still outranks everything — a Tank
		     going down is the loudest thing in a round however it died — but below
		     that a headshot kill gets the headshot cue on top of the plain one,
		     which is the sound the player has been trained to want.

		     The boss cue is the one kill sound the ladder leaves alone. It is a
		     sting rather than a tick, it lands once a fight rather than three
		     hundred times a round, and a Tank's death pitched up because the
		     player happened to be mid-run would sound like a smaller thing. ]]
		if weight >= 1 then
			UiSound.play(AudioConfig.UI.BossKillMarker)
		else
			--[[ A head that was only hurt has the tick alone. The one that killed has the
			     thump under it, or the first of two would sound like the second. ]]
			if isHeadshot then
				UiSound.play(AudioConfig.UI.HeadshotMarker, pitch, LADDER_PITCH_ALPHA)
			end
			UiSound.play(AudioConfig.UI.KillMarker, pitch, LADDER_PITCH_ALPHA)
		end
		--[[ And the camera. A Common kill is deliberately zero trauma — they die
		     three hundred times a round and anything that moves the screen for
		     them is motion sickness by wave four. ]]
		if weight > 0 then
			local camera = Registry.find("CameraController")
			if camera and typeof(camera.addTrauma) == "function" then
				pcall(camera.addTrauma, camera, weight * KILL.MaxTrauma)
			end
		end
		--[[ CRIT & CONFIRM: the diamond and the crossed-out name, for a kill
		     that earned them. Asked first, so the body's screen point is only
		     worked out for the handful of kills a round that get a tag. ]]
		if KillConfirm.earns(kind, weight) then
			local x, y = screenPointFor(position)
			KillConfirm.onKill(kind, isHeadshot, x, y, now)
		end
		if inSlide then
			KillConfirm.onSlideKill(now)
		end
		if finisher then
			KillConfirm.onFinisher(finisher, now)
		end
	else
		punch(if isHeadshot then marks.Headshot else marks.Hit)
		UiSound.play(if isHeadshot then AudioConfig.UI.HeadshotMarker else AudioConfig.UI.Hitmarker)
	end

	if damage then
		pushNumber(
			damage,
			position,
			isHeadshot == true,
			isBoss == true,
			killed == true and weight > 0,
			boss,
			killed == true
		)
	end
end

--[[ The DAMAGE NUMBERS setting. Off takes every number with it, the boss stack
     included; the diamond and the kill tag are not numbers and stay. ]]
function HitmarkerController:setDamageNumbersEnabled(value: boolean)
	state.damageNumbers = value
	if not value then
		for _, entry in numbers do
			entry.elapsed = math.huge
			entry.kick = 0
			entry.kickTime = 0
			entry.punch:settle()
			entry.label.Visible = false
		end
		state.lastNumber = nil
		dropStack()
	end
end

function HitmarkerController:areDamageNumbersEnabled(): boolean
	return state.damageNumbers
end

--[[ OverlayController's takeover cards (its cinematic broadcast). The kill run
     goes at once rather than fading — a count still on screen under YOU HELD
     OUT is a count nobody is reading — and the run is forgotten with it, so
     the next kill starts at the bottom of the ladder. The diamonds, the kill
     tags and the boss stack go with it, so the card does not end on the tail
     of a moment from before it. Then the whole layer goes, marks and damage
     numbers included, for as long as the card is up. ]]
function HitmarkerController:setCinematic(value: boolean)
	state.cinematic = value == true
	if state.cinematic then
		KillRun.flush()
		KillConfirm.flush()
		dropStack()
	end
	if gui then
		gui.Enabled = state.visible and not state.cinematic
	end
end

--[[ False while the main menu is up (MainMenuController's pushSuppression).
     The same clear-out as a takeover card, for the same reason: the menu
     comes up at the end of a round, and a run, a crossed-out name or a boss
     stack from before it must not be sitting there, half-finished, when the
     next round's HUD comes back. ]]
function HitmarkerController:setVisible(value: boolean)
	state.visible = value ~= false
	if not state.visible then
		KillRun.flush()
		KillConfirm.flush()
		dropStack()
	end
	if gui then
		gui.Enabled = state.visible and not state.cinematic
	end
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

function HitmarkerController:init()
	build()
end

function HitmarkerController:start()
	trove:connect(Remotes.Event.HitConfirmed.OnClientEvent, function(payload: any)
		if typeof(payload) ~= "table" then
			return
		end
		HitmarkerController:mark(
			payload.killed == true,
			payload.isHeadshot == true,
			if typeof(payload.damage) == "number" then payload.damage else nil,
			if typeof(payload.position) == "Vector3" then payload.position else nil,
			if typeof(payload.kind) == "string" then payload.kind else nil,
			payload.isBoss == true,
			if typeof(payload.boss) == "Instance" then payload.boss else nil,
			payload.inSlide == true,
			if typeof(payload.finisher) == "string" then payload.finisher else nil,
			if typeof(payload.rival) == "string" then payload.rival else nil
		)

		--[[
			A melee blow that connects gets a short freeze. See
			GoreConfig.HitStop.MeleeHitSeconds for why melee needs one and gunfire
			does not.

			Not on a kill: GoreService already emits the bigger freeze for that, and
			two would only extend the longer one. A cleave through three bodies
			sends three of these, and CameraController.hitStop takes the LATER
			finish rather than adding them up — so the freeze covers the whole arc
			instead of compounding into a stall.
		]]
		--[[
			And a hit on a BOSS gets one too, whatever it was made with.

			The reason is the opposite of melee's. Melee needs a freeze because a
			swing has nothing that distinguishes hitting from missing; a Tank
			needs one because fifty rounds into something that barely flinches
			feels like shooting a wall. Shorter than the melee freeze — this fires
			on every round of an automatic weapon, and a melee-length hold at 750
			RPM is not weight, it is a stutter.

			Taken as the LARGER of the two rather than fired twice, so a machete
			into a Tank is one freeze of the right length. CameraController.hitStop
			would survive both calls — it takes the later finish rather than
			adding them — but asking for one freeze is clearer than relying on
			that.
		]]
		if HITSTOP.Enabled and payload.killed ~= true then
			local seconds = 0
			if payload.damageType == Enums.DamageType.Melee then
				seconds = HITSTOP.MeleeHitSeconds
			end
			if payload.isBoss == true then
				seconds = math.max(seconds, HITSTOP.BossHitSeconds)
			end
			if seconds > 0 then
				local camera = Registry.find("CameraController")
				if camera and typeof(camera.hitStop) == "function" then
					pcall(camera.hitStop, camera, seconds, HITSTOP.TimeScale)
				end
			end
		end
	end)

	--[[ A round that ends mid-run takes the run with it, at once. The results
	     are about to take the middle of the screen, and the next round must not
	     open on the last one's count, or on its pitch. The same goes for a
	     name still being crossed out and a boss stack still counting. ]]
	trove:connect(Remotes.Event.RoundEnded.OnClientEvent, function()
		KillRun.flush()
		KillConfirm.flush()
		dropStack()
	end)

	--[[ THE RUN follows the player's own State: down for as long as the
	     crosshair is down for it, and asked once now for whatever State is
	     already there. No State reads as Spectating, as it does everywhere else
	     on this HUD, so the rail starts down until the server says otherwise —
	     a player with no body has no kills to show. Only the rail: the marks,
	     the kill cue and its ladder, the diamond and the damage numbers carry
	     on, because a kill from the floor is still a kill. ]]
	local function refreshRunState()
		local current = Attributes.get(player, Attributes.Player.State, STATE.Spectating)
		KillRun.setSuppressed(RUN_HIDDEN_STATES[current] == true)
	end
	trove:connect(player:GetAttributeChangedSignal(Attributes.Player.State), refreshRunState)
	refreshRunState()

	trove:connect(RunService.RenderStepped, update)
end

function HitmarkerController:destroy()
	trove:destroy()
end

Registry.register("HitmarkerController", HitmarkerController)

return HitmarkerController
