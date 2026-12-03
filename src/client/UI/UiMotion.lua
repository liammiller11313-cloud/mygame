--!strict
--[[
	UiMotion — how this interface moves, from one implementation.

	Most of this game's screens used to arrive in a single frame, and what did
	move had grown three private punches that disagreed about how long a punch
	is: the hitmarker's, the wave countdown's and the wave card's. The motion
	pass adds a great deal more movement than that, across three lanes of work
	at once, and the moment a fourth and a fifth private copy were written the
	interface would stop moving like one thing. So it moves from here.

	── THE SIGNATURE ───────────────────────────────────────────────────────────
	Anything that switches on STRIKES, like a failing fluorescent tube: on .04,
	off .05, on .03, off .06, on — UITheme.Feel.StrikeFast. strikeAt plays it,
	strikeEdges says where its on-edges are so UI.TubeStrike can tick on each,
	and StrikeSafe is the same gesture slowed to three flashes a second for
	anything over 200 reference pixels across or down. A large area flashing
	faster than that is a photosensitivity hazard, which is why which pattern
	an element gets is a rule and not a matter of taste.

	── PURE, AND STEPPED BY ITS OWNER ──────────────────────────────────────────
	Nothing in here owns a ScreenGui, a RenderStepped or a tween. A controller
	that wants a punch makes one at build time and calls step(dt) from the one
	frame loop it already has: ARCHITECTURE.md allows one RenderStepped per
	controller, and a toolkit that connected its own would quietly make that
	rule false in every file that used it. Everything allocates when it is
	constructed. A step with nothing moving returns at once and writes nothing,
	and a step that is moving writes a property only when its value changed.

	── REDUCE MOTION, AND SCREEN SHAKE ─────────────────────────────────────────
	Two switches, both set by SettingsController.applySetting and by nothing
	else, both read everywhere else through isReduced() and shakeAllowed().

	Under REDUCE MOTION a strike is one plain fade of Feel.ReducedFade, a punch
	or a sweep does nothing, a spring arrives without travelling, a count-up
	writes its last number, and a typewriter shows the whole line. A UI jolt
	needs screen shake on AND Reduce Motion off: it is the same complaint as a
	camera kick, from the same players, and it is answered by the same switch.

	What Reduce Motion never takes away is INFORMATION. A fill still fills, a
	colour still changes, a number still lands, and a damage chunk still shows
	how much a hit took — which is why Trail, below, ignores it entirely.

	docs/UI_MOTION.md is the guide to all of this, with the screen contract
	that says where each moment is allowed to draw.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Spring = require(Shared.Util.Spring)
local UITheme = require(Shared.Config.UITheme)

local UiSound = require(script.Parent.UiSound)

local FEEL = UITheme.Feel

--[[ outBack's overshoot when the caller does not name one: the textbook
     constant, which carries a value about ten percent past its end before it
     settles. ]]
local BACK_OVERSHOOT = 1.70158

--[[ How many changes a Trail remembers. It needs only the ones younger than its
     delay, and sixteen changes inside half a second is a bar being hosed; past
     that the oldest is folded into the baseline, so the trail lags slightly
     less rather than forgetting what it was chasing. ]]
local TRAIL_SAMPLES = 16

--[[ Within this fraction of its target a Trail is AT its target. An exponential
     chase only ever approaches, and a chunk a ten-thousandth of a bar wide is a
     chunk an owner would otherwise keep redrawing forever. Relative, because
     one trail counts a boss bar in fractions of 1 and another a survivor in HP. ]]
local TRAIL_EPSILON = 1e-4

local SWEEP_START = Vector2.new(-1, 0)

local UiMotion = {}

local reduced = false
local shakeOn = true

-- ── the two switches ────────────────────────────────────────────────────────

--[[ REDUCE MOTION. SettingsController.applySetting is the only caller. Every
     live Punch, Shake, Sweep and CountUp notices on its next step and settles,
     so turning it on mid-effect never leaves anything halfway. ]]
function UiMotion.setReduced(on: boolean)
	reduced = on == true
end

function UiMotion.isReduced(): boolean
	return reduced
end

--[[ The SCREEN SHAKE setting, which until now reached only the camera. Pushed
     here by the same branch of applySetting that hands it to CameraController,
     so one switch stills the camera and the interface together. ]]
function UiMotion.setShake(on: boolean)
	shakeOn = on == true
end

--[[ True when a UI jolt may play: screen shake on, Reduce Motion off. ]]
local function shakeAllowed(): boolean
	return shakeOn and not reduced
end
UiMotion.shakeAllowed = shakeAllowed

-- ── easing ──────────────────────────────────────────────────────────────────

--[[ A curve from 0 to 1 over 0 to 1. Every one of these is exact at both ends,
     so an animation that stops on alpha 1 always lands on its final value. ]]
export type Easing = (t: number) -> number

local function linear(t: number): number
	return t
end

local function outQuad(t: number): number
	local u = 1 - t
	return 1 - u * u
end

local function inQuad(t: number): number
	return t * t
end

local function inOutQuad(t: number): number
	if t < 0.5 then
		return 2 * t * t
	end
	local u = 2 - 2 * t
	return 1 - u * u / 2
end

local function outCubic(t: number): number
	local u = 1 - t
	return 1 - u * u * u
end

--[[ Past the end and back, once. `s` is how far: the default is about ten
     percent, which is what the wave poster's title stamp is specified with. ]]
local function outBack(t: number, s: number?): number
	--[[ The polynomial is 0 at t = 0 only on paper: in floating point it comes
	     out a hair either side, and the start of a stamp is exactly where an
	     owner checks for "not started yet". ]]
	if t <= 0 then
		return 0
	end
	local k = s or BACK_OVERSHOOT
	local u = t - 1
	return 1 + (k + 1) * u * u * u + k * u * u
end

UiMotion.ease = table.freeze({
	linear = linear,
	outQuad = outQuad,
	inQuad = inQuad,
	inOutQuad = inOutQuad,
	outCubic = outCubic,
	outBack = outBack,
})

--[[ How far through a beat we are, clamped to 0-1. A beat of no length is
     already over, which is what lets every "jump to the end" path — skip,
     Reduce Motion, a zero duration — share the code that draws the end. ]]
local function alpha(elapsed: number, duration: number): number
	if duration <= 0 then
		return 1
	end
	return math.clamp(elapsed / duration, 0, 1)
end
UiMotion.alpha = alpha

--[[ from -> to by t. Here so the thirteen features built on this do not grow
     thirteen copies of the one line. ]]
local function lerp(from: number, to: number, t: number): number
	return from + (to - from) * t
end
UiMotion.lerp = lerp

-- ── the strike ──────────────────────────────────────────────────────────────

--[[ On/off durations, starting ON and ending ON for good. UITheme.Feel holds the
     two the game uses. ]]
export type Pattern = { number }

local NO_EDGES: { number } = table.freeze({})
--[[ Edge lists by pattern, built once each. Weak-keyed, so a pattern somebody
     builds on the fly is not kept alive by having been asked about. ]]
local edgeCache: { [Pattern]: { number } } = setmetatable({}, { __mode = "k" }) :: any

--[[ The pattern's whole length, from the first on to the last off. Reduce
     Motion does not change this answer — it is a fact about the pattern. Under
     Reduce Motion the strike itself is done after Feel.ReducedFade, so wait for
     strikeAt's `done` rather than for this when the next beat must follow the
     light. ]]
local function strikeLength(pattern: Pattern): number
	local total = 0
	for _, seconds in pattern do
		total += seconds
	end
	return total
end
UiMotion.strikeLength = strikeLength

-- 1 when `t` falls in an ON segment of the pattern, 0 in an OFF one.
local function litAt(t: number, pattern: Pattern): number
	local edge = 0
	for index, seconds in pattern do
		edge += seconds
		if t < edge then
			return if index % 2 == 1 then 1 else 0
		end
	end
	return 1
end

--[[
	Where a strike is at time `t` (seconds since it began).

	Returns (lit, done). `lit` is 1 or 0: the owner maps it onto whatever it is
	lighting — a fill's transparency, a stroke's, an ImageColor3 — so the same
	pattern can strike a pip fully on and a poster's top light to 0.88. `done` is
	true from the moment the pattern has finished and the light holds.

	With `out` the pattern runs BACKWARDS and ends dark, for a light that dies:
	it is lit before t = 0, gutters through the pattern in reverse, and is dark
	for good once it is done.

	Under Reduce Motion this is a linear fade over Feel.ReducedFade instead, and
	`lit` passes through every value between 0 and 1 on the way.
]]
function UiMotion.strikeAt(t: number, pattern: Pattern, out: boolean?): (number, boolean)
	if reduced then
		local a = alpha(t, FEEL.ReducedFade)
		local lit = if out then 1 - a else a
		return lit, a >= 1
	end
	local total = strikeLength(pattern)
	if t >= total then
		return if out then 0 else 1, true
	end
	if t < 0 then
		return if out then 1 else 0, false
	end
	return litAt(if out then total - t else t, pattern), false
end

--[[
	The start time of every ON segment, including the final one that holds: for
	StrikeFast that is {0, 0.09, 0.18}, the three moments a tube goes bright and
	the three moments UI.TubeStrike ticks. Empty under Reduce Motion, because
	there is no flicker to put a sound to.

	Built once per pattern and frozen, so asking every time a strike starts
	costs nothing.
]]
function UiMotion.strikeEdges(pattern: Pattern): { number }
	if reduced then
		return NO_EDGES
	end
	local cached = edgeCache[pattern]
	if cached then
		return cached
	end
	local edges = {}
	local at = 0
	for index, seconds in pattern do
		if index % 2 == 1 then
			table.insert(edges, at)
		end
		at += seconds
	end
	--[[ A pattern of on/off PAIRS ends on an off, so the light coming on for good
	     at the end is an edge of its own. An odd-length one ends lit, and its
	     last on simply continues. ]]
	if #pattern % 2 == 0 then
		table.insert(edges, at)
	end
	local frozen = table.freeze(edges)
	edgeCache[pattern] = frozen
	return frozen
end

--[[
	Plays `definition` once for each on-edge of `pattern` that `t` has reached,
	and returns how many have now been heard. Keep the count with the strike:
	start it at 0 and hand back what this returns, every frame —

		strike.heard = UiMotion.strikeTicks(t, FEEL.StrikeFast, UI.TubeStrike, strike.heard)

	— which hears each edge exactly once, including the one at t = 0 on the first
	frame, whatever the frame rate. Silent under Reduce Motion, with strikeEdges.
]]
function UiMotion.strikeTicks(t: number, pattern: Pattern, definition: any, heard: number): number
	local edges = UiMotion.strikeEdges(pattern)
	local count = heard
	while count < #edges and t >= edges[count + 1] do
		count += 1
		UiSound.play(definition)
	end
	return count
end

-- ── Punch: a scale pop ──────────────────────────────────────────────────────

--[[
	A UIScale that jumps and settles: kick(1.5) puts it at rest x 1.5 at once,
	and it decays back to rest on outQuad over Feel.PunchTime, or `seconds`.

	The Punch is the only thing that may write its UIScale. An owner that wants
	the element to REST somewhere else — a chip that sits at 1.08, a stamp that
	shrinks into a corner — says so through setRest, and a kick on top of that
	is relative to the new rest.
]]
local Punch = {}
Punch.__index = Punch

export type Punch = typeof(setmetatable(
	{} :: {
		scale: UIScale,
		rest: number,
		peak: number,
		duration: number,
		elapsed: number,
		moving: boolean,
		shown: number,
	},
	Punch
))

local function writeScale(punch: Punch, value: number)
	if punch.shown ~= value then
		punch.shown = value
		punch.scale.Scale = value
	end
end

--[[ Writes `rest` to the scale straight away, so an element that rests at 1.08
     is at 1.08 from its first frame. ]]
function Punch.new(scale: UIScale, rest: number?): Punch
	local self = setmetatable({
		scale = scale,
		rest = rest or 1,
		peak = 1,
		duration = 0,
		elapsed = 0,
		moving = false,
		shown = scale.Scale,
	}, Punch) :: any
	writeScale(self, self.rest)
	return self
end

--[[ To rest x peak now, then back to rest over `seconds`. A kick during a kick
     starts again from the new peak rather than adding to the old one, which is
     what makes a burst of kills read as a beat rather than a balloon. Nothing
     at all under Reduce Motion. ]]
function Punch.kick(self: Punch, peak: number, seconds: number?)
	if reduced then
		return
	end
	self.peak = peak
	self.duration = seconds or FEEL.PunchTime
	self.elapsed = 0
	self.moving = true
	writeScale(self, self.rest * peak)
end

--[[ Moves the resting scale. Written at once when nothing is playing; during a
     kick, the decay simply heads for the new rest. ]]
function Punch.setRest(self: Punch, rest: number)
	self.rest = rest
	if not self.moving then
		writeScale(self, rest)
	end
end

--[[ Ends any kick and puts the scale on its rest. For a skip, a cinematic, a
     clear — anything that has to look finished on this frame. ]]
function Punch.settle(self: Punch)
	self.moving = false
	writeScale(self, self.rest)
end

--[[ Advances a kick. Returns whether it is still moving; false costs nothing. ]]
function Punch.step(self: Punch, dt: number): boolean
	if not self.moving then
		return false
	end
	if reduced then
		Punch.settle(self)
		return false
	end
	self.elapsed += dt
	local a = alpha(self.elapsed, self.duration)
	if a >= 1 then
		Punch.settle(self)
		return false
	end
	writeScale(self, self.rest * lerp(self.peak, 1, outQuad(a)))
	return true
end

UiMotion.Punch = Punch

-- ── CountUp: a rolling number ───────────────────────────────────────────────

--[[ How a value becomes text. A format string gets the whole number
     (string.format(format, n)); a function gets it too and returns the text,
     which is what a thousands separator or RichText needs — "+1,240 XP" is not
     something string.format can say. ]]
export type Format = string | ((value: number) -> string)

export type CountUpOptions = {
	--[[ The cue to tick with, normally AudioConfig.UI.CountTick. Nil counts
	     silently, which is what the short clears and the table cells want. ]]
	tick: any?,
	-- Ticks a second, at most. Feel.TickRate when left out.
	tickRate: number?,
	-- The curve the number travels. outQuad when left out: fast, slowing into its value.
	ease: Easing?,
}

local NO_OPTIONS: CountUpOptions = table.freeze({})

local CountUp = {}
CountUp.__index = CountUp

export type CountUp = typeof(setmetatable(
	{} :: {
		label: TextLabel | TextButton,
		format: Format,
		tick: any?,
		tickGap: number,
		ease: Easing,
		from: number,
		to: number,
		duration: number,
		elapsed: number,
		running: boolean,
		current: number,
		shown: number?,
		lastTickAt: number,
	},
	CountUp
))

--[[ Writes the label for `value` if its whole number changed. Returns whether it
     wrote, because a write is what a tick is for. ]]
local function writeCount(count: CountUp, value: number): boolean
	local whole = math.floor(value)
	if count.shown == whole then
		return false
	end
	count.shown = whole
	local format = count.format
	if typeof(format) == "function" then
		count.label.Text = format(whole)
	else
		count.label.Text = string.format(format :: string, whole)
	end
	return true
end

--[[ Nothing is written until run, retarget or finish: a CountUp made at build
     time leaves its label exactly as it found it. ]]
function CountUp.new(label: TextLabel | TextButton, format: Format, opts: CountUpOptions?): CountUp
	local options = opts or NO_OPTIONS
	local rate = options.tickRate or FEEL.TickRate
	return setmetatable({
		label = label,
		format = format,
		tick = options.tick,
		tickGap = if rate > 0 then 1 / rate else math.huge,
		ease = options.ease or outQuad,
		from = 0,
		to = 0,
		duration = 0,
		elapsed = 0,
		running = false,
		current = 0,
		shown = nil,
		lastTickAt = -math.huge,
	}, CountUp) :: any
end

--[[ Writes the final number and stops, with no tick. A skip, a cinematic, and
     Reduce Motion all arrive here, so the value a player is owed is always on
     the label whatever cut the roll short — written even if it looks already
     written, because an owner may have blanked the label since. It runs once
     per roll, so that costs one write. ]]
function CountUp.finish(self: CountUp)
	self.running = false
	self.elapsed = self.duration
	self.current = self.to
	self.shown = nil
	writeCount(self, self.to)
end

--[[ Rolls from `from` to `to` over `seconds`, starting on this frame with `from`
     on the label. The same as finish under Reduce Motion, or with no time to
     roll in. ]]
function CountUp.run(self: CountUp, from: number, to: number, seconds: number)
	self.from = from
	self.to = to
	self.duration = seconds
	self.elapsed = 0
	self.lastTickAt = -math.huge
	--[[ Forgotten so the opening value is written whatever the label was last
	     left showing: an owner may have blanked it between two runs. ]]
	self.shown = nil
	if reduced or seconds <= 0 then
		CountUp.finish(self)
		return
	end
	self.running = true
	self.current = from
	writeCount(self, from)
end

--[[ A new destination for a roll already under way — money that landed while
     the tally was counting. The elapsed time and the duration are kept, so the
     roll does not restart; it bends toward the new value. Not running, it simply
     shows the new final number. ]]
function CountUp.retarget(self: CountUp, to: number)
	self.to = to
	if not self.running then
		CountUp.finish(self)
	end
end

--[[ Advances the roll and returns whether it is still running. The label is
     written only when the whole number changes, and a change ticks — at most
     tickRate times a second, with the tick's pitch climbing its band as the
     number climbs toward its end (UiSound's pitchAlpha). ]]
function CountUp.step(self: CountUp, dt: number): boolean
	if not self.running then
		return false
	end
	if reduced then
		CountUp.finish(self)
		return false
	end
	self.elapsed += dt
	local a = alpha(self.elapsed, self.duration)
	local eased = if a >= 1 then 1 else self.ease(a)
	self.current = if a >= 1 then self.to else lerp(self.from, self.to, eased)
	if
		writeCount(self, self.current)
		and self.tick ~= nil
		and self.elapsed - self.lastTickAt >= self.tickGap
	then
		self.lastTickAt = self.elapsed
		UiSound.play(self.tick, nil, math.clamp(eased, 0, 1))
	end
	if a >= 1 then
		self.running = false
		return false
	end
	return true
end

function CountUp.isRunning(self: CountUp): boolean
	return self.running
end

--[[ The value the roll is at, unrounded: what a bar filling on the same clock
     as the number should be drawn from. ]]
function CountUp.value(self: CountUp): number
	return self.current
end

UiMotion.CountUp = CountUp

-- ── Shake: a jolt in screen space ───────────────────────────────────────────

--[[
	An offset in reference pixels that kicks and dies away. It never touches an
	Instance: step(dt) returns the offset and the OWNER adds it to a base
	position it stores itself, on whichever axis it means. Nothing animates a
	Position it does not own, so a relayout in the middle of a jolt can never
	leave something parked off its spot.

	Does nothing at all unless shakeAllowed().
]]
local Shake = {}
Shake.__index = Shake

export type Shake = typeof(setmetatable(
	{} :: {
		px: number,
		offsets: { number }?,
		duration: number,
		elapsed: number,
		active: boolean,
	},
	Shake
))

--[[ The offset partway through a keyframed jolt. The keyframes are spread
     evenly across the jolt and joined by straight lines, and a list that does
     not end on 0 gets one, so a jolt always lands back on its base. ]]
local function joltAt(offsets: { number }, a: number): number
	local count = #offsets
	local keys = if offsets[count] == 0 then count else count + 1
	if keys < 2 then
		return 0
	end
	local position = a * (keys - 1)
	local index = math.floor(position)
	local from = offsets[index + 1] or 0
	local to = offsets[index + 2] or 0
	return lerp(from, to, position - index)
end

function Shake.new(): Shake
	return setmetatable({
		px = 0,
		offsets = nil,
		duration = 0,
		elapsed = 0,
		active = false,
	}, Shake) :: any
end

--[[ A decaying wobble: px x (1 - a) x sin(2pi x Feel.ShakeCycles x a). It starts
     and ends on the base, so it reads as an impact rather than a displacement. ]]
function Shake.kick(self: Shake, px: number, seconds: number)
	if not shakeAllowed() then
		return
	end
	self.px = px
	self.offsets = nil
	self.duration = seconds
	self.elapsed = 0
	self.active = true
end

--[[ A jolt through hand-placed keyframes, such as BarFx.DownJolt {6, -5, 3, -2,
     0}: it starts ON the first one, so the hit lands on the frame it happens.
     The list is read, never copied or changed — a frozen theme table is the
     intended argument. ]]
function Shake.kickPattern(self: Shake, offsets: { number }, seconds: number)
	if not shakeAllowed() or #offsets == 0 then
		return
	end
	self.offsets = offsets
	self.duration = seconds
	self.elapsed = 0
	self.active = true
end

-- Stops any jolt; the next step returns 0.
function Shake.settle(self: Shake)
	self.active = false
end

--[[ The offset for this frame, in reference pixels, and 0 whenever nothing is
     shaking — including the frame screen shake is switched off mid-jolt. ]]
function Shake.step(self: Shake, dt: number): number
	if not self.active then
		return 0
	end
	if not shakeAllowed() then
		self.active = false
		return 0
	end
	self.elapsed += dt
	local a = alpha(self.elapsed, self.duration)
	if a >= 1 then
		self.active = false
		return 0
	end
	local offsets = self.offsets
	if offsets then
		return joltAt(offsets, a)
	end
	return self.px * (1 - a) * math.sin(2 * math.pi * FEEL.ShakeCycles * a)
end

UiMotion.Shake = Shake

-- ── Trail: the damage chunk ─────────────────────────────────────────────────

--[[
	A value that lags another: where a bar WAS a moment ago, so the slice a hit
	took off it can be drawn after the fill has already moved.

	push every change as it happens. The trail holds at the value from `delay`
	seconds ago and then chases down to the present at `chase` a second, the
	same exponential approach the HUD's own bars use. It never sits below the
	present: a heal is not damage, so a rise snaps it straight up.

	Not touched by Reduce Motion. How much a hit took is information.
]]
local Trail = {}
Trail.__index = Trail

export type Trail = typeof(setmetatable(
	{} :: {
		delay: number,
		chase: number,
		times: { number },
		values: { number },
		first: number,
		count: number,
		base: number,
		current: number,
		latest: number,
	},
	Trail
))

--[[ Both rings are allocated here, at their full size, and only ever written
     into afterwards. Starts at 0: snap it to the real value when the bar it
     follows is first drawn. ]]
function Trail.new(delay: number, chase: number): Trail
	return setmetatable({
		delay = delay,
		chase = chase,
		times = table.create(TRAIL_SAMPLES, 0),
		values = table.create(TRAIL_SAMPLES, 0),
		first = 1,
		count = 0,
		base = 0,
		current = 0,
		latest = 0,
	}, Trail) :: any
end

--[[ Puts the trail on `value` with no history behind it. For the first draw,
     for a bar that changed WHO it follows, and for anything that should not
     leave a chunk — every rise comes through here. ]]
function Trail.snap(self: Trail, value: number)
	self.current = value
	self.latest = value
	self.base = value
	self.first = 1
	self.count = 0
end

--[[ Records the bar's new value, stamped with the owner's clock. Meant for every
     CHANGE; a repeat of the value it already has is ignored, so an owner that
     pushes every frame cannot fill the ring with copies and age the real
     history out of it early. ]]
function Trail.push(self: Trail, now: number, value: number)
	if value == self.latest then
		return
	end
	if value >= self.current then
		Trail.snap(self, value)
		return
	end
	self.latest = value
	if self.count == TRAIL_SAMPLES then
		-- Full: the oldest change becomes the baseline it already stood for.
		self.base = self.values[self.first]
		self.first = self.first % TRAIL_SAMPLES + 1
		self.count -= 1
	end
	local slot = (self.first + self.count - 1) % TRAIL_SAMPLES + 1
	self.times[slot] = now
	self.values[slot] = value
	self.count += 1
end

--[[ Advances the chase and returns the trail's value, which is never below the
     bar's own. `now` must be the same clock push was given. ]]
function Trail.step(self: Trail, dt: number, now: number): number
	--[[ Every change at least `delay` old has become visible to the trail: fold
	     them into the baseline in order, which leaves it holding the value as it
	     stood exactly `delay` ago. ]]
	local cutoff = now - self.delay
	while self.count > 0 and self.times[self.first] <= cutoff do
		self.base = self.values[self.first]
		self.first = self.first % TRAIL_SAMPLES + 1
		self.count -= 1
	end
	local target = self.base
	local current = self.current
	if current ~= target then
		current += (target - current) * math.min(dt * self.chase, 1)
		if math.abs(target - current) <= TRAIL_EPSILON * math.max(1, math.abs(target)) then
			current = target
		end
	end
	if current < self.latest then
		current = self.latest
	end
	self.current = current
	return current
end

function Trail.value(self: Trail): number
	return self.current
end

UiMotion.Trail = Trail

-- ── Sweep: the one shine ────────────────────────────────────────────────────

--[[
	A bright band that crosses a rectangle once — a heal landing on a survivor's
	bar. BarFx is its only user, and that is the rule rather than an accident:
	there are no glints on titles anywhere in this game.

	It is one hidden Frame the size of its parent, in `color`, shaped by a
	UIGradient whose transparency is clear everywhere except a band around the
	middle. play slides the gradient's Offset from -1 to +1, which moves the
	band from fully off the left edge to fully off the right without the Frame
	ever leaving its parent, so nothing needs clipping. Five keypoints, none at
	the same offset — Roblox rejects a duplicate outright.
]]
local Sweep = {}
Sweep.__index = Sweep

export type Sweep = typeof(setmetatable(
	{} :: {
		frame: Frame,
		gradient: UIGradient,
		duration: number,
		elapsed: number,
		playing: boolean,
	},
	Sweep
))

-- The highest ZIndex among `parent`'s children, so a shine can sit over all of them.
local function topZIndex(parent: Instance): number
	local top = 1
	for _, child in parent:GetChildren() do
		if child:IsA("GuiObject") and child.ZIndex > top then
			top = child.ZIndex
		end
	end
	return top
end

--[[ Built hidden. It draws over everything its parent holds when it is made —
     one ZIndex above the highest child — unless `zIndex` says otherwise; a
     child added later with a higher ZIndex will draw over the shine. ]]
function Sweep.new(parent: GuiObject, color: Color3, zIndex: number?): Sweep
	local frame = Instance.new("Frame")
	frame.Name = "Sweep"
	frame.BackgroundColor3 = color
	frame.BackgroundTransparency = 0
	frame.BorderSizePixel = 0
	frame.Size = UDim2.fromScale(1, 1)
	frame.ZIndex = zIndex or topZIndex(parent) + 1
	frame.Visible = false

	local gradient = Instance.new("UIGradient")
	gradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.5 - FEEL.SweepBand, 1),
		NumberSequenceKeypoint.new(0.5, FEEL.SweepPeak),
		NumberSequenceKeypoint.new(0.5 + FEEL.SweepBand, 1),
		NumberSequenceKeypoint.new(1, 1),
	})
	gradient.Offset = SWEEP_START
	gradient.Parent = frame
	frame.Parent = parent

	return setmetatable({
		frame = frame,
		gradient = gradient,
		duration = 0,
		elapsed = 0,
		playing = false,
	}, Sweep) :: any
end

-- Hides the shine at once.
function Sweep.stop(self: Sweep)
	self.playing = false
	if self.frame.Visible then
		self.frame.Visible = false
	end
end

--[[ One pass, left to right, over `seconds`. A play during a play starts the
     pass again. Nothing at all under Reduce Motion. ]]
function Sweep.play(self: Sweep, seconds: number)
	if reduced then
		return
	end
	self.duration = seconds
	self.elapsed = 0
	self.playing = true
	self.gradient.Offset = SWEEP_START
	self.frame.Visible = true
end

-- Advances the pass; returns whether it is still crossing.
function Sweep.step(self: Sweep, dt: number): boolean
	if not self.playing then
		return false
	end
	if reduced then
		Sweep.stop(self)
		return false
	end
	self.elapsed += dt
	local a = alpha(self.elapsed, self.duration)
	if a >= 1 then
		Sweep.stop(self)
		return false
	end
	self.gradient.Offset = Vector2.new(-1 + 2 * a, 0)
	return true
end

UiMotion.Sweep = Sweep

-- ── small helpers ───────────────────────────────────────────────────────────

--[[ When the index-th thing in a cascade starts: start + (index - 1) x gap.
     One-based, like the lists it is used on. ]]
function UiMotion.stagger(index: number, gap: number, start: number?): number
	return (start or 0) + (index - 1) * gap
end

--[[
	A typewriter, by MaxVisibleGraphemes: floor(elapsed x rate) characters of the
	label's text, then -1 (all of it, the property's own "no limit") once the
	whole line is out. Returns whether it is. Written only when the count
	changes.

	It counts the RENDERED text (ContentText), so a RichText label types its
	words and not its tags. `length` can be passed by an owner that already
	knows it, to skip reading the text back every frame. The whole line at once
	under Reduce Motion.
]]
function UiMotion.typeOn(
	label: TextLabel | TextButton,
	elapsed: number,
	rate: number,
	length: number?
): boolean
	local shown = -1
	if not reduced and rate > 0 then
		local total = length or utf8.len(label.ContentText) or #label.ContentText
		local typed = math.max(math.floor(elapsed * rate), 0)
		if typed < total then
			shown = typed
		end
	end
	if label.MaxVisibleGraphemes ~= shown then
		label.MaxVisibleGraphemes = shown
	end
	return shown == -1
end

--[[ A Shared/Util/Spring, made here so a menu that springs does not need to know
     where springs live. Set its `target` and step it with springStep. ]]
function UiMotion.spring<T>(initial: T, speed: number?, damping: number?): Spring.Spring<T>
	return Spring.new(initial, speed, damping)
end

--[[ Advances a spring and returns its position — or, under Reduce Motion, puts
     it on its target with no travel and returns that, so a sprung element still
     ends up exactly where it was going. ]]
function UiMotion.springStep<T>(spring: Spring.Spring<T>, dt: number): T
	if reduced then
		spring:reset(spring.target)
		return spring.position
	end
	return spring:update(dt)
end

return UiMotion
