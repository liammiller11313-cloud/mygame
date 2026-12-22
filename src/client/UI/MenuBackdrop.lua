--!nonstrict
--[[
	MenuBackdrop — a bare bulb behind the main menu, and it will not hold steady.

	The menu used to be black. That is a defensible choice and it is the wrong
	one for a game called Fading Light: the one picture the front of the game can
	afford to carry should BE the title, and a filament that keeps almost going
	out is the whole premise in one image.

	── NOTHING HERE EDITS THE PICTURE ──────────────────────────────────────────
	The asset is a clean photograph and stays one. Everything that makes it look
	like this game is stacked on top — see UITheme.Backdrop:

	    tint        multiplied into the image, pulling it into the interface's
	                orange and taking most of its brightness away
	    dim         a black sheet over all of it, and the thing the flicker
	                actually drives
	    title-safe  a black sheet down the left that is gone before the
	                middle, so white headline type stays readable over it
	    vignette    two side gradients; the letterbox's bars and the lips on
	                them (UI/MenuCinema) are the top and bottom edges
	    drift       the image is oversized and never stops moving, except
	                under Reduce Motion (setSteady, below)

	That split is the point. A grade written into the upload is a grade nobody
	can change without re-exporting; a grade written here is a handful of
	numbers in a config next to every other number about how this game looks.

	── THE COLD OPEN'S REGRADE ─────────────────────────────────────────────────
	When the menu became the first shot of a film, the grade changed and the
	picture did not: the photograph is still the user's own bulb, with the same
	tint, still checked by name. What moved is the sheet round it. The dim came
	up in the middle (DimBright 0.48, DimDark 0.20, the same 2.4 apart), so the
	bulb is the brightest thing in the frame, and the title-safe sheet took
	over keeping the title dark: black at TitleSafeEdge from the left edge
	out to TitleSafeHold of its own width (0.17 of the screen), then falling
	off to clear at TitleSafeFalloff of it (0.372), which keeps FADING at
	least 85% darkened at the bulb's brightest on a 16:9 or 4:3 screen and
	on a phone (UITheme.Backdrop.DimBright has the numbers) while the bulb
	comes up beside it, untouched from 0.372 across. The top and bottom
	vignettes went, because the bars cover those edges and their lips do
	that job at the bars' inner edges.

	── THE FLICKER ─────────────────────────────────────────────────────────────
	One number, `level`, from 0 to 1, built from three things that do not agree
	with each other:

	  * a slow breath — two sines on deliberately non-harmonic periods, so the
	    bulb is never quite still and never repeats
	  * a STUTTER — every few seconds, a fast burst of on-off over a fraction of
	    a second. This is the one that reads as a failing bulb rather than a
	    dimmer, because real filaments do not fade, they interrupt
	  * a BROWN-OUT — rarely, a slow sag most of the way down and a slower
	    recovery, which is what makes the stutters feel like symptoms

	Level drives the tint AND the scrim, and it has to be both. Dimming the image
	alone looks like a picture being faded; darkening the sheet over it as well
	makes the whole room go with the bulb, which is what a room lit by one bulb
	actually does.

	It never reaches zero. A backdrop that goes fully black reads as the game
	having crashed, and the interesting thing about a dying filament is that it
	does not quite let go.

	── AND IT SAYS SO WHEN THE PICTURE DOES NOT ARRIVE ─────────────────────────
	If the asset fails to fetch, this degrades to a black menu that looks
	deliberate, which is the worst possible way for it to fail. The id goes
	through ImageCheck, which fetches it once and warns by name.

	── AND IT ONLY RUNS WHILE IT IS ON SCREEN ──────────────────────────────────
	setActive is driven from the menu's own visibility. A RenderStepped
	connection behind a hidden frame is a frame of work per frame for something
	nobody is looking at, and the menu is hidden for the whole seventeen minutes
	of a round.

	── AND THE MENU CAN TELL IT WHAT TO DO ─────────────────────────────────────
	LIGHTS ON switches the title on with this bulb, and LAST TEN puts it out as a
	round starts, so the menu needs to script the light as well as watch it. It
	does that through one more multiplier in the level, driven by a single
	program where the latest call wins:

	    hold(level)            pinned — the splash is still up
	    strike(flicks, on, r)  scripted flicks, then a ramp up to full
	    ignite(seconds)        from wherever it is, up to full
	    powerDown(s, floor)    two dips, then down to the floor, and it stays
	    blink(level, seconds)  one dip laid OVER whatever it is doing

	A strike or an ignite that reaches full hands the bulb back to itself and
	re-arms the stutter and the brown-out exactly as setActive does, so the
	first thing after the lights come on is a steady bulb. While a program is
	running the bulb's own stutters and brown-outs wait: a scripted flick with a
	random one on top of it is two people at the switch.

	setSteady(true) is Reduce Motion: no stutter, no brown-out, and no flicker
	of the scripted kind either — no flicks, no dips, no blink. The level still
	MOVES, because a light coming on is information; it simply moves smoothly.
	The slow breath stays, which is a light rather than a flicker. The drift
	stops: the photograph is put back at rest, centred (PhotoDrop below the
	middle), and stays there until Reduce Motion is switched off, because a
	picture that never stops panning is exactly the motion the setting is
	for.

	getLevel is what the menu's own chrome breathes off — LIGHT, its rule, PLAY's
	bar and brackets, the nav underlines (see UI/MenuIntro and UI/MenuFeel) — so
	a brown-out takes the fixture down with the room rather than leaving it
	burning in a dark one.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Registry = require(Shared.Util.Registry)
local Trove = require(Shared.Util.Trove)
local UITheme = require(Shared.Config.UITheme)

local ImageCheck = require(script.Parent.ImageCheck)
local Widgets = require(script.Parent.Widgets)

local BACKDROP = UITheme.Backdrop
local COLOR = UITheme.Color

--[[ How long between stutters, and how long one lasts. The gap is wide because
     a bulb that fails on a rhythm is a metronome: the whole effect depends on
     not being able to predict the next one. ]]
local STUTTER_GAP_MIN = 3.5
local STUTTER_GAP_MAX = 12.0
local STUTTER_MIN = 0.10
local STUTTER_MAX = 0.42

--[[ How fast a stutter chops, in on-off decisions a second. Fast enough to read
     as electrical rather than as animation. ]]
local STUTTER_HZ = 22

-- And the rarer, slower sag. See the header.
local BROWNOUT_GAP_MIN = 24.0
local BROWNOUT_GAP_MAX = 62.0
local BROWNOUT_FALL = 0.55
local BROWNOUT_HOLD = 0.45
local BROWNOUT_RISE = 1.6
local BROWNOUT_FLOOR = 0.22

--[[ The breath. Two sines whose periods share no small common multiple, so the
     pair never lines back up inside a session anybody will sit through. ]]
local BREATH_SLOW = 6.7
local BREATH_FAST = 2.3
local BREATH_DEPTH = 0.07

-- A level change smaller than this is not worth a property write.
local EPSILON = 0.004

--[[ The lowest the bulb is ever drawn, whatever anything asks of it. A backdrop
     that goes fully black reads as the game having crashed (docs/LOOK.md), and
     the stutter at the bottom of a brown-out used to reach 0.03. ]]
local LEVEL_FLOOR = 0.04

--[[ powerDown's shape. Two dips, each {at, length, depth} as fractions of the
     power-down's own length and of the level it started from, then a sag from
     DOWN_EASE_FROM of the way through to the floor. Never below DOWN_FLOOR,
     whatever floor is asked for: lights going out for a round are a
     transition, not a blackout (UITheme.LastTen.PowerFloor is the same rule). ]]
local DOWN_DIPS = table.freeze({
	table.freeze({ 0, 0.10, 0.35 }),
	table.freeze({ 0.28, 0.08, 0.2 }),
})
local DOWN_EASE_FROM = 0.5
local DOWN_FLOOR = 0.15

local NO_FLICKS = table.freeze({})

--[[ How long the drift takes to come back after Reduce Motion is switched off,
     and on the backdrop's first frame: from the picture at rest to its full
     wander, so it eases in rather than jumping by up to DriftAmount at once. ]]
local DRIFT_EASE = 1

local MenuBackdrop = {}

local trove = Trove.new()
local runTrove = Trove.new()
local random = Random.new()

local root: Frame
local image: ImageLabel
local dim: Frame

local state = {
	attached = false,
	active = false,
	clock = 0,
	level = 1,
	drawn = -1,

	nextStutterAt = 0,
	stutterUntil = 0,

	nextBrownoutAt = 0,
	brownoutAt = 0,

	-- Reduce Motion: see setSteady.
	steady = false,
	-- When the drift last resumed, on `clock`: see DRIFT_EASE.
	driftFrom = 0,
}

--[[ What the menu has asked of the bulb, on top of what it does by itself. One
     program, and the latest call wins: see the header. Times are on
     `state.clock`, which only runs while the backdrop is active. ]]
local program = {
	mode = "free", -- "free" | "hold" | "strike" | "ignite" | "down"
	startedAt = 0,
	--[[ The multiplier the program started from: the dark a strike flicks out
	     of, the level an ignite or a power-down leaves. ]]
	from = 1,
	-- A hold's level, and a power-down's floor.
	level = 1,
	flicks = NO_FLICKS :: { any },
	onAt = 0,
	-- A strike's ramp, an ignite's length, a power-down's length.
	seconds = 0,
	-- The blink, which is an overlay rather than a mode.
	blinkUntil = 0,
	blinkLevel = 1,
}

-- ── build ───────────────────────────────────────────────────────────────────

local function newFrame(parent: Instance, name: string, color: Color3, transparency: number): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BackgroundColor3 = color
	frame.BackgroundTransparency = transparency
	frame.BorderSizePixel = 0
	frame.Size = UDim2.fromScale(1, 1)
	frame.Parent = parent
	return frame
end

--[[
	One side of the vignette: black at the edge, gone by `extent` inward.

	Frames rather than one radial texture, because a radial vignette is an
	image and an image is a second asset to upload, keep and get wrong. Two of
	them now, the left and the right: the top and bottom edges are the
	letterbox's bars, opaque, and a vignette under a bar is darkness nobody
	can see. The lips on the bars' inner edges (UI/MenuCinema) are the falloff
	there instead.
]]
local function vignette(parent: Instance, name: string, rotation: number, size: UDim2, position: UDim2)
	local frame = newFrame(parent, name, Color3.new(), BACKDROP.VignetteStrength)
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Size = size
	frame.Position = position

	local gradient = Instance.new("UIGradient")
	gradient.Rotation = rotation
	--[[ Transparency runs edge-to-inward: fully opaque black where it meets the
	     screen edge, gone at the inner lip. The COLOUR stays black throughout;
	     fading a black gradient by colour would grey it. ]]
	gradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(1, 1),
	})
	gradient.Parent = frame
end

--[[ Where the photograph sits when it is not drifting: centred across, and
     PhotoDrop of the screen below the middle (0 unless the letterbox's top bar
     turns out to cover the bulb; see UITheme.Backdrop). The drift wanders
     round this point, and Reduce Motion leaves the picture on it. ]]
local function restPosition(): UDim2
	return UDim2.fromScale(0.5, 0.5 + BACKDROP.PhotoDrop)
end

--[[ Builds under `parent`. Called once, from the menu's own build(), BEFORE the
     menu's content layer exists — with ZIndexBehavior.Sibling, equal-ZIndex
     siblings draw in creation order, so being built first is the whole of what
     puts this behind the interface. ]]
function MenuBackdrop:attach(parent: Instance)
	if state.attached or typeof(parent) ~= "Instance" then
		return
	end
	state.attached = true

	root = newFrame(parent, "Backdrop", COLOR.Background, 0)
	root.ClipsDescendants = true
	trove:add(root)

	image = Instance.new("ImageLabel")
	image.Name = "Bulb"
	image.BackgroundTransparency = 1
	image.BorderSizePixel = 0
	image.Image = BACKDROP.Image
	image.ImageColor3 = BACKDROP.Tint
	--[[ Crop, so the photograph fills any shape of screen without being
	     stretched. A stretched bulb is the one thing that would make this look
	     cheap on an ultrawide. ]]
	image.ScaleType = Enum.ScaleType.Crop
	image.AnchorPoint = Vector2.new(0.5, 0.5)
	-- At rest: see restPosition.
	image.Position = restPosition()
	image.Size = UDim2.fromScale(BACKDROP.Overscan, BACKDROP.Overscan)
	image.Parent = root

	--[[ The same grime gradient every panel in the game wears, so the backdrop
	     belongs to the interface rather than sitting behind it as a photograph.
	     On an ImageLabel a UIGradient modulates the image's own alpha, so what it
	     actually does here is let the bottom of the frame fall away — the light
	     not reaching the floor, which is the one thing a picture of a bulb should
	     be doing. ]]
	Widgets.grime(image)

	--[[ The sheet the flicker drives, over the image and under everything else.
	     See UITheme.Backdrop.DimBright: at the bulb's brightest it leaves the
	     middle about half lit, where nothing is written, and the title-safe
	     sheet below keeps the left column dark under the headline type. ]]
	dim = newFrame(root, "Dim", Color3.new(), BACKDROP.DimBright)

	--[[ The title-safe sheet: black down the left, TitleSafeEdge transparent
	     from the screen's edge out to TitleSafeHold of its own width, then
	     falling off to clear at TitleSafeFalloff of it, so FADING, LIGHT and
	     PLAY keep their dark while the bulb in the middle comes up. Not driven
	     by the flicker: the title's legibility must not depend on how bright
	     the bulb happens to be this frame. Over the dim and under the side
	     vignettes, whose darkness stacks on it at the left edge. ]]
	local titleSafe = newFrame(root, "TitleSafe", Color3.new(), 0)
	titleSafe.Size = UDim2.fromScale(BACKDROP.TitleSafeWidth, 1)
	local falloff = Instance.new("UIGradient")
	falloff.Rotation = 0
	--[[ The hold's keypoint only where it falls strictly between the edge and
	     the falloff: two keypoints at the same time are an error, and a hold
	     of 0 is the plain ramp from the edge. ]]
	local hold = BACKDROP.TitleSafeHold
	local keys = { NumberSequenceKeypoint.new(0, BACKDROP.TitleSafeEdge) }
	if hold > 0 and hold < BACKDROP.TitleSafeFalloff then
		table.insert(keys, NumberSequenceKeypoint.new(hold, BACKDROP.TitleSafeEdge))
	end
	table.insert(keys, NumberSequenceKeypoint.new(BACKDROP.TitleSafeFalloff, 1))
	table.insert(keys, NumberSequenceKeypoint.new(1, 1))
	falloff.Transparency = NumberSequence.new(keys)
	falloff.Parent = titleSafe

	--[[ The sides only: the letterbox's bars cover the top and bottom edges,
	     and the lips on them are that falloff now (UI/MenuCinema). ]]
	local extent = BACKDROP.VignetteExtent
	vignette(root, "VigLeft", 0, UDim2.fromScale(extent, 1), UDim2.fromScale(extent * 0.5, 0.5))
	vignette(root, "VigRight", 180, UDim2.fromScale(extent, 1), UDim2.fromScale(1 - extent * 0.5, 0.5))

	--[[ Named, so a failure names THIS picture rather than an id. See
	     ImageCheck: the way this breaks is a black menu that looks deliberate,
	     and the id it is fetching was a decal for a day. ]]
	ImageCheck.verify(BACKDROP.Image, "the menu photograph")
end

-- ── the flicker ─────────────────────────────────────────────────────────────

local function scheduleStutter(now: number)
	state.nextStutterAt = now + random:NextNumber(STUTTER_GAP_MIN, STUTTER_GAP_MAX)
end

local function scheduleBrownout(now: number)
	state.nextBrownoutAt = now + random:NextNumber(BROWNOUT_GAP_MIN, BROWNOUT_GAP_MAX)
end

--[[ Where a brown-out is in its own arc: 1 for "not in one", falling to
     BROWNOUT_FLOOR and back. Returned as a MULTIPLIER so it composes with the
     breath and the stutter rather than overriding them — a bulb sagging and
     stuttering at the same time is the best thing this effect does. ]]
local function brownoutLevel(now: number): number
	if state.brownoutAt <= 0 then
		return 1
	end
	local elapsed = now - state.brownoutAt
	if elapsed < BROWNOUT_FALL then
		return 1 - (1 - BROWNOUT_FLOOR) * (elapsed / BROWNOUT_FALL)
	end
	elapsed -= BROWNOUT_FALL
	if elapsed < BROWNOUT_HOLD then
		return BROWNOUT_FLOOR
	end
	elapsed -= BROWNOUT_HOLD
	if elapsed < BROWNOUT_RISE then
		return BROWNOUT_FLOOR + (1 - BROWNOUT_FLOOR) * (elapsed / BROWNOUT_RISE)
	end
	state.brownoutAt = 0
	scheduleBrownout(now)
	return 1
end

--[[ The stutter: a square wave rather than anything smooth. A filament failing
     does not fade, it interrupts, and an eased flicker reads as a dimmer being
     turned by hand. Sampled off the clock so the chop is frame-rate independent
     — on a 144Hz screen an every-frame toggle would be inaudibly fast and on a
     30Hz one it would be a strobe. ]]
local function stutterLevel(now: number): number
	if now >= state.stutterUntil then
		return 1
	end
	local step = math.floor((state.stutterUntil - now) * STUTTER_HZ)
	return if step % 2 == 0 then 1 else 0.14
end

--[[ Both timers from `now`, and nothing of either in flight: a steady bulb
     first, whatever it was doing before. setActive does this on every open, and
     a scripted light does it when it hands the bulb back. ]]
local function rearm(now: number)
	state.brownoutAt = 0
	state.stutterUntil = 0
	scheduleStutter(now)
	scheduleBrownout(now)
end

local function outQuad(t: number): number
	return 1 - (1 - t) * (1 - t)
end

local function inOutQuad(t: number): number
	if t < 0.5 then
		return 2 * t * t
	end
	local u = 2 - 2 * t
	return 1 - u * u / 2
end

local function progress(elapsed: number, duration: number): number
	if duration <= 0 then
		return 1
	end
	return math.clamp(elapsed / duration, 0, 1)
end

--[[
	What the program multiplies the bulb by at `now`, and whether it has run to
	its end. No side effects, so it can be asked about the moment a new call
	replaces it — which is where that call's `from` comes from, and why a strike
	that interrupts a power-down starts in the dark the power-down had reached.

	Steady skips every flick and dip and keeps the smooth parts: a strike under
	Reduce Motion is its dark, then its ramp.
]]
local function programAt(now: number): (number, boolean)
	local mode = program.mode
	local t = now - program.startedAt
	if mode == "hold" then
		return program.level, false
	elseif mode == "strike" then
		if not state.steady then
			for _, flick in program.flicks do
				local at = flick[1]
				if t >= at and t < at + flick[2] then
					return flick[3], false
				end
			end
		end
		if t < program.onAt then
			return program.from, false
		end
		local a = progress(t - program.onAt, program.seconds)
		return program.from + (1 - program.from) * outQuad(a), a >= 1
	elseif mode == "ignite" then
		local a = progress(t, program.seconds)
		return program.from + (1 - program.from) * outQuad(a), a >= 1
	elseif mode == "down" then
		local seconds = program.seconds
		if not state.steady then
			for _, dip in DOWN_DIPS do
				local at = dip[1] * seconds
				if t >= at and t < at + dip[2] * seconds then
					return program.from * dip[3], false
				end
			end
		end
		local a = progress(t - seconds * DOWN_EASE_FROM, seconds * (1 - DOWN_EASE_FROM))
		return program.from + (program.level - program.from) * inOutQuad(a), false
	end
	return 1, false
end

--[[ The level at `now`, with the program, the bulb's own flicker and the blink
     all in it. A program that has run to its end is retired here, which is the
     one place the bulb is handed back to itself. ]]
local function compute(now: number): number
	local multiplier, finished = programAt(now)
	if finished then
		program.mode = "free"
		rearm(now)
		multiplier = 1
	end

	-- The bulb's own failures run only when nothing is scripted and Reduce Motion is off.
	local wild = program.mode == "free" and not state.steady
	if wild then
		if now >= state.nextStutterAt then
			state.stutterUntil = now + random:NextNumber(STUTTER_MIN, STUTTER_MAX)
			scheduleStutter(now)
		end
		if state.brownoutAt <= 0 and now >= state.nextBrownoutAt then
			state.brownoutAt = now
		end
	end

	local level
	if program.mode == "hold" then
		-- Pinned: not even the breath moves a hold.
		level = multiplier
	else
		--[[ Two sines that do not share a period, so the resting bulb never
		     settles into a rhythm a viewer can follow. ]]
		local breath = 1
			- BREATH_DEPTH
				* (0.6 + 0.4 * math.sin(now / BREATH_FAST))
				* (0.5 + 0.5 * math.sin(now / BREATH_SLOW))
		level = breath * multiplier
		if wild then
			level *= brownoutLevel(now) * stutterLevel(now)
		end
	end
	if now < program.blinkUntil and not state.steady then
		level *= program.blinkLevel
	end
	return math.clamp(level, LEVEL_FLOOR, 1)
end

local function draw(level: number)
	state.level = level
	if not image or math.abs(level - state.drawn) < EPSILON then
		return
	end
	state.drawn = level

	--[[ Both, and it has to be both. The image dims because the bulb is dimmer;
	     the sheet over it darkens because a room lit by one bulb goes dark with
	     it. Either alone reads as a picture being faded. ]]
	image.ImageColor3 = BACKDROP.Tint:Lerp(Color3.new(), (1 - level) * BACKDROP.FlickerDepth)
	dim.BackgroundTransparency = BACKDROP.DimDark + (BACKDROP.DimBright - BACKDROP.DimDark) * level
end

--[[ Draws a new program on the frame it was asked for, rather than on the next
     step: the menu reads getLevel in the same frame it makes the call, and a
     hold asked for as the menu opens has to be dark the first time it renders. ]]
local function refresh()
	draw(compute(state.clock))
end

--[[ Starts a program from wherever the current one has got to. ]]
local function begin(mode: string)
	local now = state.clock
	program.from = programAt(now)
	program.mode = mode
	program.startedAt = now
	--[[ A brown-out or a stutter caught mid-way is dropped, not resumed: the
	     program owns the light now, and setActive's rule applies — what comes
	     after a scripted light is a steady bulb. ]]
	state.brownoutAt = 0
	state.stutterUntil = 0
end

local function step(dt: number)
	state.clock += dt
	local now = state.clock
	local level = compute(now)

	--[[ The drift, which is not part of the flicker and deliberately does not
	     react to it: a bulb that lurched every time it stuttered would read as a
	     camera being knocked rather than a light going. None under Reduce
	     Motion, where setSteady has put the picture at rest. ]]
	if not state.steady then
		local amount = BACKDROP.DriftAmount * math.clamp((now - state.driftFrom) / DRIFT_EASE, 0, 1)
		image.Position = UDim2.fromScale(
			0.5 + math.sin(now / BACKDROP.DriftPeriodX) * amount,
			0.5 + BACKDROP.PhotoDrop + math.cos(now / BACKDROP.DriftPeriodY) * amount
		)
	end

	draw(level)
end

-- ── public API ──────────────────────────────────────────────────────────────

--[[ Runs the flicker, or stops it. Driven by the menu's own visibility: the
     menu is hidden for the whole of a round, and a RenderStepped connection
     behind a hidden frame is work per frame for nobody. ]]
function MenuBackdrop:setActive(on: boolean)
	if not state.attached or state.active == (on == true) then
		return
	end
	state.active = on == true

	if not state.active then
		runTrove:clean()
		return
	end

	--[[ Both timers are re-armed on every open rather than left running, so a
	     menu that has been closed for seventeen minutes does not come back
	     mid-brown-out — and so the first thing a player sees on opening it is a
	     steady bulb rather than the tail of an event they did not witness. ]]
	rearm(state.clock)
	runTrove:connect(RunService.RenderStepped, step)
end

--[[ How lit the bulb is this frame, 0 to 1. The menu's chrome breathes off it —
     LIGHT and its rule through MainMenuController's updateFlicker, PLAY's bar
     and brackets and the nav underlines through UI/MenuFeel — rather than off a
     second clock that would drift against this one. ]]
function MenuBackdrop:getLevel(): number
	return state.level
end

--[[ Pins the bulb at `level` — not even the breath moves it — until the next
     call. The menu holds it nearly dark while the splash is up, so the title has
     something to switch on. ]]
function MenuBackdrop:hold(level: number)
	begin("hold")
	program.level = math.clamp(tonumber(level) or LEVEL_FLOOR, LEVEL_FLOOR, 1)
	refresh()
end

--[[
	Switches the bulb on like a tube that will not quite catch.

	`flicks` is a list of {at, length, level}: from the start of the strike, how
	long each flick holds and how bright it goes. Between them the bulb sits at
	whatever it was at when this was called — a hold's dark, normally — and from
	`onAt` it ramps to full over `ramp` seconds on outQuad. Then the bulb is its
	own again, with the stutter and the brown-out re-armed from that moment.

	Under setSteady the flicks are skipped: dark, then the ramp.
]]
function MenuBackdrop:strike(flicks: { any }, onAt: number, ramp: number)
	begin("strike")
	program.flicks = if typeof(flicks) == "table" then flicks else NO_FLICKS
	program.onAt = math.max(tonumber(onAt) or 0, 0)
	program.seconds = math.max(tonumber(ramp) or 0, 0)
	refresh()
end

--[[ From wherever the bulb is up to full over `seconds`, smoothly, and then it
     is its own again — re-armed as a strike leaves it. 0 is at once. ]]
function MenuBackdrop:ignite(seconds: number)
	begin("ignite")
	program.seconds = math.max(tonumber(seconds) or 0, 0)
	refresh()
end

--[[ The lights going out: two discrete dips, then a sag over the rest of
     `seconds` to max(floor, DOWN_FLOOR), and it stays there until something
     else is asked — an ignite to bring it back, normally. ]]
function MenuBackdrop:powerDown(seconds: number, floor: number)
	begin("down")
	program.seconds = math.max(tonumber(seconds) or 0, 0)
	program.level = math.clamp(math.max(tonumber(floor) or DOWN_FLOOR, DOWN_FLOOR), LEVEL_FLOOR, 1)
	refresh()
end

--[[
	One dip, for `seconds`, to `level` times whatever the bulb is doing: the
	pull-chain under PLAY.

	The one call that does not replace the program. A blink is a jolt of the
	same light, not a new way of lighting it — so a pull during a power-down
	dips the dark rather than switching the room back on. Nothing under
	setSteady.
]]
function MenuBackdrop:blink(level: number, seconds: number)
	if state.steady then
		return
	end
	program.blinkLevel = math.clamp(tonumber(level) or 1, 0, 1)
	program.blinkUntil = state.clock + math.max(tonumber(seconds) or 0, 0)
	refresh()
end

--[[ Reduce Motion, pushed in by the menu (UI/MenuIntro reads UiMotion.isReduced
     every frame and forwards a change). On: no stutter, no brown-out, no
     scripted flicker, and no drift — the picture is put at rest once, here,
     and step leaves it there. Off again: both timers re-armed from now, so the
     first stutter is a proper gap away rather than overdue, and the drift
     eases back in from rest over DRIFT_EASE. ]]
function MenuBackdrop:setSteady(on: boolean)
	local steady = on == true
	if state.steady == steady then
		return
	end
	state.steady = steady
	state.brownoutAt = 0
	state.stutterUntil = 0
	if steady then
		if image then
			image.Position = restPosition()
		end
	else
		rearm(state.clock)
		state.driftFrom = state.clock
	end
	refresh()
end

function MenuBackdrop:destroy()
	runTrove:destroy()
	trove:destroy()
	state.attached = false
	state.active = false
end

Registry.register("MenuBackdrop", MenuBackdrop)

return MenuBackdrop
