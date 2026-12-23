--!strict
--[[
	BarFx — BLEED BARS: what a survivor panel does when the health on it moves.

	The panels were honest and silent. A bar chased its new value at sixteen a
	second and that was the whole of a hit: a Common's swipe, a Charger's slam
	and a Tank's punch all looked like the same short slide, a revive looked
	like nothing at all, and a teammate going down changed one word in the
	corner of a 214-pixel box. Those are the four things a player glances at
	that box FOR. Now each of them says so — on the box, inside it, and nowhere
	else on the screen.

	── HOW LOUD A HIT IS ───────────────────────────────────────────────────────
	Three thresholds in UITheme.BarFx, in HP, measured on a whole frame's change:
	  * MinDrop (1). The slice the hit took stays behind as a CHUNK, drawn under
	    the fills, holding for ChunkDelay and then chasing down at ChunkChase
	    (UiMotion.Trail). A hit that lands after FlashGap of quiet flashes the
	    chunk white for FlashTime; hits inside the gap do not, so a horde
	    chewing on somebody never strobes their panel. The chunk is Danger
	    beside a white fill and pale beside an orange or red one, so it always
	    reads against the colour it sits next to.
	  * FlashMin (8). The border goes Danger at BorderThick and eases home: a
	    Charger's swing, a pounce from range.
	  * JoltMin (20). The panel jolts JoltPx and the identity stripe flashes
	    white: a Tank, a Witch, a Charger slamming somebody into a wall.
	On Normal a Common's swipe (4) is a chunk and nothing more: common hits
	stay flat, and the escalation is kept for the hits that earned it.

	FlashMin and JoltMin are Normal's numbers. Each panel scales them by the
	multiplier its own player is being hit at (hitScale): the round's
	difficulty, never below 1, times that player's comfort setting, worked out
	the way DamageService works out the damage and cached on the panel until
	one of the two attributes moves. They used to be raw HP, on the theory that
	a swipe taking a fifth of the bar is loud because it took a fifth of the
	bar. On Expert every Common's swipe takes a fifth of the bar, so four of
	them chewing on somebody jolted the panel four times a second, on every
	panel in the corner at once, and the one hit worth a jolt was lost among
	the ones that were not. Scaled, a Common is a chunk on every difficulty,
	and the size of the chunk is still the honest size of the hit.
	  * The comfort setting is in it because teammates read your panel. A
	    Charger landing on you and on a friend who asked to be hit half as
	    hard is the same news on both panels, and unscaled theirs said Common.
	  * The difficulty stops at 1 because every panel is in the same round, so
	    they compare with each other whatever it is. On Easy the panels keep
	    Normal's numbers, and a round that hits softer is a quieter corner.
	  * MinDrop is not scaled. A point is the smallest change the bar shows,
	    on any difficulty, and a chunk is information however small it is.

	── ONE FRAME IS ONE HIT ────────────────────────────────────────────────────
	Health and TempHealth are two attributes. A twenty-point hit on somebody
	carrying eight points of pills arrives as TempHealth -8 and Health -12: two
	signals, two refreshPanel calls. Classified as they arrive, that is two
	middling hits and no jolt. So note() only RECORDS — the latest total and the
	state — and step() classifies once per frame, on the sum. SurvivorService
	publishes both in the same server step, so they land here in the same frame.

	Pill decay is the other side of the same rule. TempHealth ticks down a tenth
	at a time, which never adds up to a point inside one frame, so it never sets
	anything off — and it cannot grow a chunk by stealth either, because a
	change too small to count moves the trail WITH the bar instead of leaving it
	behind.

	── WHAT THE STATE DOES ─────────────────────────────────────────────────────
	Checked before the health, because a state change moves the bar for a reason
	that is not damage:
	  * A TEAMMATE going Incapacitated, LedgeHanging or Pinned: their panel
	    jolts through BarFx.DownJolt and the border flashes Danger, and from
	    there the HELP! pulse HudController already had takes over. No sound —
	    that cue is LIFELINE's, and two cues for one event is noise. Your own
	    panel does not jolt for your own fall: the whole screen is saying it.
	  * A REVIVE, off the floor or off a ledge: the border flashes AccentBright,
	    the bar shines, the panel punches and the status reads UP for UpTime.
	  * Going down and getting up switch the bar between its incap face (the
	    time they have left, in HealthIncap) and the truth. The value tracked here switches with it,
	    so falling is never read as a heal, and standing up on thirty is never
	    read as losing seventy.
	  * Dead and Spectating panels do nothing. Whatever was still playing when
	    a panel got there is put back first, once.

	── THE ONLY ANIMATOR OF THE CHROME ─────────────────────────────────────────
	The border, the stripe's flash, the jolt, the chunk, the shine and UP are
	written here and nowhere else; LIFELINE draws beacons and never touches a
	panel. Two writers in HudController share some of the same properties and
	win whenever they run: refreshPanel repaints the stripe and the status on
	EVERY attribute change — with pills in you, every tenth of a point — and
	relayout repaints the stripe and moves the panel. So:
	  * A stripe flash and UP are put back on every frame they last, and at the
	    tail of refreshPanel itself, and each ends on what HudController
	    recorded it meant to show: record.stripeRest, record.statusText and
	    record.statusColor.
	  * The jolt is an OFFSET. relayout stores record.basePosition and the jolt
	    is added to that, so a relayout in the middle of one moves the jolt with
	    the slot instead of parking the panel beside it. The touch lift lives on
	    the holder, so it is never fought either.

	── COST ────────────────────────────────────────────────────────────────────
	Everything is built by attach(), with the panel: the chunk, the shine, a
	UIScale, the trail, shake and punch that drive them, and the two attribute
	watches that keep hitScale current, on the panel's own Trove. step() runs
	for every panel on every frame from HudController's one RenderStepped, and
	a panel with nothing changed and nothing moving returns on its first test.
	Nothing is written unless an effect is live, and nothing live is written
	unless its value moved — apart from the two re-applications above, which
	are the point of them.

	── REDUCE MOTION ───────────────────────────────────────────────────────────
	No jolt, punch or shine; UiMotion's own switches see to all three, and
	SCREEN SHAKE off stops the jolts as it stops the camera's. The chunk and its
	flash, the border, the stripe and UP all stay. How much a hit took and who
	needs picking up are information, not movement.

	── PHONES ──────────────────────────────────────────────────────────────────
	All of it happens inside the panel, a few pixels of jolt aside, whichever size
	the panel is: yours is 214×40 everywhere and a teammate's is 28 tall on a
	phone (UI/TouchLayout). None of it is Active: the panels stand right on top of
	the thumbstick and must never take a touch from it.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local DirectorConfig = require(Shared.Config.DirectorConfig)
local Enums = require(Shared.Enums)
local GameConfig = require(Shared.Config.GameConfig)
local SettingsConfig = require(Shared.Config.SettingsConfig)
local Trove = require(Shared.Util.Trove)
local UITheme = require(Shared.Config.UITheme)

local RoundBar = require(script.Parent.RoundBar)
local UiMotion = require(script.Parent.UiMotion)
local Widgets = require(script.Parent.Widgets)

local BARFX = UITheme.BarFx
local COLOR = UITheme.Color

local STATE = Enums.SurvivorState
local MAX_HEALTH = GameConfig.Survivor.MaxHealth

-- The border at rest: the thickness Widgets.edge draws every panel's at.
local REST_THICKNESS = UITheme.Shape.Edge

--[[ Inside the bar, bottom to top: the chunk, the pills, the health, the revive
     clock, the shine. All of the first three start at the bar's left end (see
     RoundBar), and each covers what is under it but for the piece that reaches
     further: the pills past the health, and past both the slice a hit took. So
     each is one Size write a frame, and there is no seam to come apart. ]]
local CHUNK_Z = 1
local PILLS_Z = 2
local HEALTH_Z = 3
local CLOCK_Z = 4
local SHINE_Z = 5

local UP_TEXT = "UP"

--[[ Health is published to a tenth, so a one-point hit is 59.9 minus 60.9 in
     floating point, which can come out a hair short of -1. A millionth of
     slack lets "at least 1 HP" mean what it says at every threshold. ]]
local SLACK = 1e-6

--[[ How a border flash goes home: held near its colour, then let go late.
     outQuad would spend most of the colour in the first two frames, and the
     point of the flash is to be SEEN, on a 214-pixel box, on a phone. ]]
local borderHome = UiMotion.ease.inQuad

local localPlayer = Players.LocalPlayer

--[[
	One panel's effects. Built by attach() and kept on the record as `fx`.

	`noted` is the latest value note() worked out and `value` is the one the
	last classification left, so a frame with nothing to say is one where they
	agree. `pushed` is the last value the trail was handed. While a chunk is
	chasing, the trail sits above the bar and small changes (pill decay) are
	left to build up underneath it; when the chase arrives, the trail is put
	on the bar.
]]
type Fx = {
	chunk: Frame,
	trail: UiMotion.Trail,
	shine: UiMotion.Sweep,
	punch: UiMotion.Punch,
	shake: UiMotion.Shake,
	-- BorderBright on your own panel, Border on a teammate's, as createPanel drew it.
	borderRest: Color3,
	--[[ What FlashMin and JoltMin are multiplied by on this panel; see
	     hitScale. Refreshed by attach()'s two watches, never per frame. ]]
	hitScale: number,

	primed: boolean,
	state: string,
	noted: number,
	value: number,
	pushed: number,
	-- The fill is orange, red or the black-and-white grey: anything but HealthGood.
	warm: boolean,
	live: boolean,

	chunking: boolean,
	lastDropAt: number,
	flashUntil: number,

	borderFrom: Color3,
	borderAt: number,
	-- 0 while the border is at rest.
	borderUntil: number,

	stripeUntil: number,
	upUntil: number,

	jolting: boolean,
	-- The first frame of a keyframed jolt, which is drawn ON its first keyframe.
	joltFresh: boolean,
	joltUntil: number,
	-- The first frame of a revive punch, which shows its peak before it decays.
	punchFresh: boolean,

	-- What is on screen now, so each write happens only when its value changes.
	drawn: {
		chunkShown: boolean,
		chunkWidth: number,
		chunkColor: Color3,
		chunkAlpha: number,
		borderColor: Color3,
		borderThickness: number,
		jolt: number,
		base: UDim2?,
		baseXScale: number,
		baseXOffset: number,
		baseYScale: number,
		baseYOffset: number,
	},
}

--[[ The fields of HudController's panel record this module reads, plus `fx`.
     The record has more; these are the ones BarFx is allowed to touch. ]]
export type Panel = {
	player: Player,
	frame: Frame,
	border: UIStroke,
	stripe: Frame,
	status: TextLabel,
	bar: Frame,
	perm: Frame,
	temp: Frame,
	-- What the revive clock runs in, along the bar's foot.
	clock: Frame,
	-- How many times as long as it is tall the bar is, for RoundBar.
	aspect: number,
	state: string,
	--[[ What HudController last MEANT to show, written by relayout and
	     refreshPanel beside every write of their own. ]]
	basePosition: UDim2,
	stripeRest: Color3,
	statusText: string,
	statusColor: Color3,
	--[[ The panel's own Trove, destroyed with it in removePlayer. attach()
	     puts its two attribute watches on it, so they end with the panel
	     and this module needs no detach of its own. ]]
	trove: Trove.Trove,
	fx: Fx?,
}

local BarFx = {}

-- ── states ──────────────────────────────────────────────────────────────────

--[[ The two states in which the bar shows its incap face — the time they have
     left, in HealthIncap, with the revive clock along the bottom — and not the
     survivor's health. ]]
local function onFloor(state: string): boolean
	return state == STATE.Incapacitated or state == STATE.LedgeHanging
end

local function upright(state: string): boolean
	return state == STATE.Healthy or state == STATE.Hurt
end

-- A teammate in one of these is waiting for somebody else to get them out.
local function needsHelp(state: string): boolean
	return onFloor(state) or state == STATE.Pinned
end

local function inert(state: string): boolean
	return state == STATE.Dead or state == STATE.Spectating
end

--[[ The value the bar is drawing, in HP: its incap face counts as full, because
     time running out of it is not a hit; a dead or empty slot as nothing, and
     everybody else as health plus temp health, clamped exactly as refreshPanel
     clamps the fill. ]]
local function barValue(state: string, total: number): number
	if onFloor(state) then
		return MAX_HEALTH
	elseif inert(state) then
		return 0
	end
	return math.clamp(total, 0, MAX_HEALTH)
end

-- ── how hard they are hit ───────────────────────────────────────────────────

local function finite(value: any): boolean
	return typeof(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

--[[
	The multiplier `target` takes the infected's hits at, which is what
	FlashMin and JoltMin are scaled by on their panel; see HOW LOUD A HIT IS.

	DamageService's arithmetic, read from the attributes it is published
	through. The round's half is the DirectorConfig.Difficulty entry the
	Workspace names (the Director's choice, which the server mirrors there),
	Normal's when it names none, and that entry's infectedDamage when it is a
	finite number, 1 when it is not; floored at 1 here. The player's half is
	personalDamageScale line for line: their Difficulty attribute through
	SettingsConfig, 1 for a name the table does not have or a value that is
	not a number, clamped to 0..1. Copied rather than shared because both
	halves live in a server module — if either changes there, it changes
	here.
]]
local function hitScale(target: Player): number
	local name = Workspace:GetAttribute(Attributes.Game.Difficulty)
	local profile = if typeof(name) == "string" then DirectorConfig.Difficulty[name] else nil
	profile = profile or DirectorConfig.Difficulty[DirectorConfig.DefaultDifficulty]
	local round = if profile and finite(profile.infectedDamage) then profile.infectedDamage else 1

	local comfort = 1
	local choice = target:GetAttribute(Attributes.Player.Difficulty)
	if typeof(choice) == "string" then
		local setting = SettingsConfig.Difficulty[choice]
		if setting and finite(setting.incomingDamage) then
			comfort = math.clamp(setting.incomingDamage, 0, 1)
		end
	end
	return math.max(round, 1) * comfort
end

-- ── drawing ─────────────────────────────────────────────────────────────────

local function hideChunk(fx: Fx)
	if fx.drawn.chunkShown then
		fx.drawn.chunkShown = false
		fx.chunk.Visible = false
	end
end

--[[ The chunk out to `trailValue`. White and solid for the flash after a quiet
     gap; otherwise Danger beside a white fill, pale beside a warm one. ]]
local function drawChunk(record: Panel, fx: Fx, trailValue: number, now: number)
	local drawn = fx.drawn
	local width = math.clamp(trailValue / MAX_HEALTH, 0, 1)
	if drawn.chunkWidth ~= width then
		drawn.chunkWidth = width
		fx.chunk.Size = RoundBar.size(width, record.aspect)
	end

	local color, alpha = COLOR.Danger, BARFX.ChunkAlpha
	if now < fx.flashUntil then
		color, alpha = COLOR.TextPrimary, 0
	elseif fx.warm then
		color, alpha = COLOR.TextPrimary, BARFX.ChunkAlphaWarm
	end
	if drawn.chunkColor ~= color then
		drawn.chunkColor = color
		fx.chunk.BackgroundColor3 = color
	end
	if drawn.chunkAlpha ~= alpha then
		drawn.chunkAlpha = alpha
		fx.chunk.BackgroundTransparency = alpha
	end

	if not drawn.chunkShown then
		drawn.chunkShown = true
		fx.chunk.Visible = true
	end
end

local function paintBorder(record: Panel, fx: Fx, color: Color3, thickness: number)
	local drawn = fx.drawn
	if drawn.borderColor ~= color then
		drawn.borderColor = color
		record.border.Color = color
	end
	if drawn.borderThickness ~= thickness then
		drawn.borderThickness = thickness
		record.border.Thickness = thickness
	end
end

--[[ Puts the panel on its slot plus `offset` reference pixels across. The slot
     is whatever relayout stored last: a relayout mid-jolt changes the base
     under the jolt, and the next frame draws the jolt round the new slot. ]]
local function place(record: Panel, fx: Fx, offset: number)
	local drawn = fx.drawn
	local base = record.basePosition
	if rawequal(base, drawn.base) then
		if offset == drawn.jolt then
			return
		end
	else
		drawn.base = base
		drawn.baseXScale = base.X.Scale
		drawn.baseXOffset = base.X.Offset
		drawn.baseYScale = base.Y.Scale
		drawn.baseYOffset = base.Y.Offset
	end
	drawn.jolt = offset
	record.frame.Position = if offset == 0
		then base
		else UDim2.new(drawn.baseXScale, drawn.baseXOffset + offset, drawn.baseYScale, drawn.baseYOffset)
end

local function showUp(record: Panel)
	record.status.Text = UP_TEXT
	record.status.TextColor3 = COLOR.Accent
end

local function restoreStatus(record: Panel)
	record.status.Text = record.statusText
	record.status.TextColor3 = record.statusColor
end

-- ── starting things ─────────────────────────────────────────────────────────

--[[ A border flash: `color` at BorderThick now, home over `seconds`. It never
     cuts short a flash that would outlast it — a teammate pounced on is
     flashed for going down and hit on the same frame, and the longer of the
     two is the one that says what happened. ]]
local function flashBorder(fx: Fx, color: Color3, seconds: number, now: number)
	local ends = now + seconds
	if fx.borderUntil > ends then
		return
	end
	fx.borderFrom = color
	fx.borderAt = now
	fx.borderUntil = ends
end

local function startJolt(fx: Fx, seconds: number, now: number, fresh: boolean)
	fx.jolting = true
	fx.joltFresh = fresh
	fx.joltUntil = now + seconds
end

--[[ Takes the bar's current value as the baseline without classifying it, and
     puts the trail on it with no chunk behind. For the first value a panel
     ever sees, and for every state change that moves the bar for a reason
     that is not a hit or a heal. ]]
local function rebase(fx: Fx)
	fx.value = fx.noted
	fx.pushed = fx.noted
	fx.trail:snap(fx.noted)
	fx.flashUntil = 0
	if fx.chunking then
		fx.chunking = false
		hideChunk(fx)
	end
end

--[[ Ends everything at once and puts every property back on what HudController
     meant it to show. For a panel arriving at Dead or Spectating, which does
     nothing from then on. ]]
local function settle(record: Panel, fx: Fx)
	if fx.chunking then
		fx.chunking = false
		hideChunk(fx)
	end
	fx.flashUntil = 0
	if fx.borderUntil > 0 then
		fx.borderUntil = 0
		paintBorder(record, fx, fx.borderRest, REST_THICKNESS)
	end
	if fx.stripeUntil > 0 then
		fx.stripeUntil = 0
		record.stripe.BackgroundColor3 = record.stripeRest
	end
	if fx.upUntil > 0 then
		fx.upUntil = 0
		restoreStatus(record)
	end
	if fx.jolting then
		fx.jolting = false
		fx.joltFresh = false
		fx.shake:settle()
		place(record, fx, 0)
	end
	fx.punchFresh = false
	fx.punch:settle()
	fx.shine:stop()
	fx.live = false
end

--[[
	A state change, before any health is looked at. Returns whether it jolted
	the panel, so a hit landing on the same frame — the pounce that pinned
	them — does not restart the jolt from the wrong keyframes.

	The teammate-down beat is any move INTO a state that needs somebody else,
	including from one of those to another: hanging that runs out into
	incapacitated is the fall that costs a life, and pinned into incapacitated
	is a rescue that came too late. Both are news.
]]
local function transition(record: Panel, fx: Fx, from: string, to: string, now: number): boolean
	--[[ UP says they are on their feet. Pinned or down again inside its
	     second, it would be covering the very word that says they are not. ]]
	if fx.upUntil > 0 and not upright(to) then
		fx.upUntil = 0
		restoreStatus(record)
	end

	local jolted = false
	if needsHelp(to) and record.player ~= localPlayer then
		if UiMotion.shakeAllowed() then
			fx.shake:kickPattern(BARFX.DownJolt, BARFX.DownJoltTime)
			startJolt(fx, BARFX.DownJoltTime, now, true)
			jolted = true
		end
		flashBorder(fx, COLOR.Danger, BARFX.DownFlash, now)
	end

	if onFloor(from) and upright(to) then
		flashBorder(fx, COLOR.AccentBright, BARFX.ReviveBorder, now)
		fx.shine:play(BARFX.ShineTime)
		fx.upUntil = now + BARFX.UpTime
		if not UiMotion.isReduced() then
			fx.punch:kick(BARFX.RevivePunch, BARFX.RevivePunchTime)
			fx.punchFresh = true
		end
	end

	--[[ Onto the floor, off it, or back from nothing: the bar is switching
	     faces (or coming back from a spawn, a defib or a closet), and the
	     jump is not a hit and not a heal. ]]
	if onFloor(from) or onFloor(to) or inert(from) then
		rebase(fx)
	end
	return jolted
end

--[[ The frame's change in the bar, as one number: a drop, a rise, or too small
     to count. ]]
local function classify(fx: Fx, now: number, jolted: boolean)
	local value = fx.noted
	local delta = value - fx.value
	fx.value = value

	if delta <= -(BARFX.MinDrop - SLACK) then
		local drop = -delta
		--[[ The gap is measured from the last drop, not the last flash, so a
		     stream of hits keeps it shut and the chunk never strobes. ]]
		if now - fx.lastDropAt >= BARFX.FlashGap then
			fx.flashUntil = now + BARFX.FlashTime
		end
		fx.lastDropAt = now
		fx.trail:push(now, value)
		fx.pushed = value
		fx.chunking = true

		-- Scaled to what this player is being hit at; see HOW LOUD A HIT IS.
		if drop >= BARFX.FlashMin * fx.hitScale - SLACK then
			flashBorder(fx, COLOR.Danger, BARFX.BorderFlash, now)
		end
		if drop >= BARFX.JoltMin * fx.hitScale - SLACK then
			if not jolted and UiMotion.shakeAllowed() then
				fx.shake:kick(BARFX.JoltPx, BARFX.JoltTime)
				startJolt(fx, BARFX.JoltTime, now, false)
			end
			fx.stripeUntil = now + BARFX.StripeFlash
		end
	elseif delta >= BARFX.MinDrop - SLACK then
		--[[ Pills, a medkit, adrenaline. The trail snaps up with the bar, so
		     a heal never leaves a chunk — unless a chunk is still chasing
		     above where the heal lands, which then simply finishes. ]]
		fx.trail:push(now, value)
		fx.pushed = value
		fx.shine:play(BARFX.ShineTime)
	elseif not fx.chunking then
		-- Pill decay. The trail moves with the bar, so nothing builds up.
		fx.trail:snap(value)
		fx.pushed = value
	end
end

-- ── the frame ───────────────────────────────────────────────────────────────

--[[ Draws every live effect for this frame. Returns whether anything is still
     moving, which is what lets the next frame skip the panel entirely. ]]
local function animate(record: Panel, fx: Fx, dt: number, now: number): boolean
	local live = false

	if fx.chunking then
		local trailValue = fx.trail:step(dt, now)
		if trailValue > fx.pushed then
			drawChunk(record, fx, trailValue, now)
			live = true
		else
			fx.chunking = false
			hideChunk(fx)
			-- Pill decay that ticked on while the chunk was chasing.
			if fx.pushed ~= fx.noted then
				fx.trail:snap(fx.noted)
				fx.pushed = fx.noted
			end
		end
	end

	if fx.borderUntil > 0 then
		local a = UiMotion.alpha(now - fx.borderAt, fx.borderUntil - fx.borderAt)
		if a >= 1 then
			fx.borderUntil = 0
			paintBorder(record, fx, fx.borderRest, REST_THICKNESS)
		else
			local home = borderHome(a)
			paintBorder(
				record,
				fx,
				fx.borderFrom:Lerp(fx.borderRest, home),
				UiMotion.lerp(BARFX.BorderThick, REST_THICKNESS, home)
			)
			live = true
		end
	end

	-- Re-applied every frame: refreshPanel and relayout both repaint the stripe.
	if fx.stripeUntil > 0 then
		if now < fx.stripeUntil then
			record.stripe.BackgroundColor3 = COLOR.TextPrimary
			live = true
		else
			fx.stripeUntil = 0
			record.stripe.BackgroundColor3 = record.stripeRest
		end
	end

	-- And UP, which refreshPanel rewrites on every tenth of pill decay.
	if fx.upUntil > 0 then
		if now < fx.upUntil then
			showUp(record)
			live = true
		else
			fx.upUntil = 0
			restoreStatus(record)
		end
	end

	if fx.jolting then
		local offset = 0
		if now < fx.joltUntil then
			--[[ Whole reference pixels. A UDim offset is an integer, so a
			     fraction would only be thrown away by the engine after costing
			     a write; rounded, a frame that lands on the same pixel writes
			     nothing. ]]
			offset = math.round(fx.shake:step(if fx.joltFresh then 0 else dt))
			live = true
		else
			fx.jolting = false
			fx.shake:settle()
		end
		fx.joltFresh = false
		place(record, fx, offset)
	end

	if fx.punchFresh then
		fx.punchFresh = false
		live = true
	elseif fx.punch:step(dt) then
		live = true
	end

	if fx.shine:step(dt) then
		live = true
	end

	return live
end

-- ── public ──────────────────────────────────────────────────────────────────

--[[
	Builds a panel's effects, at the end of createPanel. The fills are lifted
	over the chunk here because the chunk is the reason they need lifting.
	Nothing is shown and nothing is classified until the first note().
]]
function BarFx.attach(record: Panel)
	record.temp.ZIndex = PILLS_Z
	record.perm.ZIndex = HEALTH_Z
	record.clock.ZIndex = CLOCK_Z

	local chunk = RoundBar.fill(record.bar, "Chunk", COLOR.Danger, CHUNK_Z)
	chunk.BackgroundTransparency = BARFX.ChunkAlpha
	chunk.Visible = false

	-- The bar does not clip it, so the shine is round itself.
	local shine = UiMotion.Sweep.new(record.bar, COLOR.TextPrimary, SHINE_Z)
	Widgets.round(shine.frame)

	-- The revive punch. Punch.new writes its rest (1), which is a UIScale's own default.
	local popScale = Instance.new("UIScale")
	popScale.Parent = record.frame

	local borderRest = record.border.Color
	record.fx = {
		chunk = chunk,
		trail = UiMotion.Trail.new(BARFX.ChunkDelay, BARFX.ChunkChase),
		shine = shine,
		punch = UiMotion.Punch.new(popScale),
		shake = UiMotion.Shake.new(),
		borderRest = borderRest,
		hitScale = hitScale(record.player),

		primed = false,
		state = record.state,
		noted = 0,
		value = 0,
		pushed = 0,
		warm = false,
		live = false,

		chunking = false,
		lastDropAt = -math.huge,
		flashUntil = 0,

		borderFrom = COLOR.Danger,
		borderAt = 0,
		borderUntil = 0,

		stripeUntil = 0,
		upUntil = 0,

		jolting = false,
		joltFresh = false,
		joltUntil = 0,
		punchFresh = false,

		drawn = {
			chunkShown = false,
			chunkWidth = 0,
			chunkColor = COLOR.Danger,
			chunkAlpha = BARFX.ChunkAlpha,
			borderColor = borderRest,
			borderThickness = record.border.Thickness,
			jolt = 0,
			base = nil,
			baseXScale = 0,
			baseXOffset = 0,
			baseYScale = 0,
			baseYOffset = 0,
		},
	}

	--[[ The scale is worked out once here and again only when the round's
	     difficulty or this player's comfort setting changes — each at most a
	     handful of times a round — so classify reads a number rather than two
	     attributes and two config tables on every hit. ]]
	local function rescale()
		local fx = record.fx
		if fx then
			fx.hitScale = hitScale(record.player)
		end
	end
	record.trove:connect(Workspace:GetAttributeChangedSignal(Attributes.Game.Difficulty), rescale)
	record.trove:connect(record.player:GetAttributeChangedSignal(Attributes.Player.Difficulty), rescale)
end

--[[
	Records what the panel now shows, at the tail of refreshPanel: the bar's
	value from `total` (health plus temp health) and the state refreshPanel has
	just read. It does not classify — step() does that once a frame — so a hit
	that arrives as two attributes is still one hit.

	refreshPanel has also just repainted the stripe and the status, so a live
	stripe flash or UP goes straight back on top, in the same call, before
	anything can be drawn in between.
]]
function BarFx.note(record: Panel, total: number)
	local fx = record.fx
	if not fx then
		return
	end
	local state = record.state
	fx.noted = barValue(state, total)
	fx.warm = record.perm.BackgroundColor3 ~= COLOR.HealthGood

	if not fx.primed then
		fx.primed = true
		fx.state = state
		rebase(fx)
		return
	end

	if not inert(state) then
		local now = os.clock()
		if now < fx.stripeUntil then
			record.stripe.BackgroundColor3 = COLOR.TextPrimary
		end
		if now < fx.upUntil and upright(state) then
			showUp(record)
		end
	end
end

--[[
	One frame of one panel, from HudController's per-panel loop. State first,
	then the frame's whole change in health, then whatever is moving.
]]
function BarFx.step(record: Panel, dt: number, now: number)
	local fx = record.fx
	if not fx or not fx.primed then
		return
	end
	local state = record.state

	if inert(state) then
		if fx.live then
			settle(record, fx)
		end
		if fx.state ~= state or fx.value ~= fx.noted then
			fx.state = state
			rebase(fx)
		end
		return
	end

	-- Nothing changed and nothing moving: every panel, nearly every frame.
	if state == fx.state and fx.noted == fx.value and not fx.live then
		return
	end

	local jolted = false
	if state ~= fx.state then
		jolted = transition(record, fx, fx.state, state, now)
		fx.state = state
	end
	if fx.noted ~= fx.value then
		classify(fx, now, jolted)
	end
	fx.live = animate(record, fx, dt, now)
end

return BarFx
