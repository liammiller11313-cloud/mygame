--!strict
--[[
	WaveTubes — the wave pips, as a row of lights switched on one wave at a time.

	The pips used to be a progress bar cut into fifteen pieces: the one filling
	was orange, the ones behind it a dimmer orange, and a wave being beaten
	changed one rectangle's colour on whichever frame the attribute happened to
	land. Nothing about it said a wave had been WON. It said a number had gone
	up, in the corner of the screen, while the player was looking somewhere else.

	So each pip is a tube now. When the cleared card's stamp lands, a spark
	leaves it and arcs up into the pip that has just been earned (UI/WaveFx), and
	the tube STRIKES — on .04, off .05, on .03, off .06, on, with a dry tick on
	every flash. That is the motion the title makes, the one the game is named
	for. Then it blooms, cools from white-hot to the accent, and a little current
	runs back down the row through every tube that is already lit. By the last
	breather the player has switched on fourteen lights, and they watched every
	one of them come on.

	── THE FOOTPRINT DOES NOT MOVE ─────────────────────────────────────────────
	Each pip keeps its 13 x 4 track and its 4 px gap, so the row is still 251
	wide and nothing that measures the block — getReservedTopHeight, TopStack,
	the boss bar hanging under it — moves a pixel. A tube has round ends, and what
	makes it read as LIT is a halo inside each track, round as well: taller than
	the track, spilling 3 px above and below it, drawn under the fill. A child of
	the TRACK and never of the row, because the row's UIListLayout would lay a
	child of its own out as a sixteenth pip.

	── WHO WRITES WHAT ─────────────────────────────────────────────────────────
	WaveController still builds the row and still owns the LIVE pip's width,
	which it grows from its frame loop against the phase clock. Everything else
	about a pip — its colour, the dimming of the old ones, the halos, the spark
	on the live one's leading edge and the current that runs down the row — is
	written here, and only here.

	── A TUBE IS OWED ITS STRIKE ───────────────────────────────────────────────
	The attributes say a wave is cleared a moment before the cleared card's
	spark can possibly arrive. So a breather that clears exactly one more pip
	does not light it: that tube goes DARK and waits for strike(). If nothing
	comes — the card was dropped or cut, or this client never heard the breather
	announced — it simply comes on after OWED_TIMEOUT, because a light the player
	earned is not a light a missing remote gets to keep off.

	Anything else is drawn as it stands with nothing replayed: a player joining
	in the ninth wave sees eight lit tubes on their first frame, and a new round
	puts the row out at once.

	── STEPPED BY ITS OWNER ────────────────────────────────────────────────────
	Pure: no ScreenGui, no RenderStepped. WaveController builds this into its
	own block and steps it from the one loop it already has. Every Instance is
	made in build(). A strike, a bloom and a circuit allocate nothing but the
	values they write, and write a property only when it changed.

	── THE LAST WAVE ───────────────────────────────────────────────────────────
	When the Last Light lockup lands (UI/WaveFx), every lit tube re-strikes in
	turn, left to right, a tick on each, and settles DIM: chain(). The fourteen
	waves behind the team stop competing for the eye, because the fifteenth
	tube is not filling any more — it is a fuse. WaveController burns its fill
	down from the right instead of growing it, and the live spark this file
	parks on the fill's edge rides the burn point for free; setFuse() turns it
	red for the last thirty seconds. It does not pulse.

	REDUCE MOTION: the strike is a 0.2 s fade with no ticks (UiMotion's strike
	does that on its own), and there is no bloom, no circuit and no chain — the
	row simply settles dim. The tube still comes on, in the same colour, at the
	same moment — that part is information.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AudioConfig = require(Shared.Config.AudioConfig)
local UITheme = require(Shared.Config.UITheme)

local ScaleLayer = require(script.Parent.ScaleLayer)
local UiMotion = require(script.Parent.UiMotion)
local UiSound = require(script.Parent.UiSound)
local Widgets = require(script.Parent.Widgets)

local COLOR = UITheme.Color
local FEEL = UITheme.Feel
local TUBES = UITheme.Tubes
local WAVE = UITheme.WaveFx

local CUE = AudioConfig.UI
local MIX = AudioConfig.Mix

--[[ The chain's ticks are never asked for closer together than UiSound's
     per-sample retrigger guard, plus a hair for the frame clock and os.clock()
     not agreeing to the microsecond. A tick asked for inside the guard is not
     played at all, and the chain would rather keep the tick for the newest
     tube than spend it on one the guard was always going to swallow. ]]
local CHAIN_TICK_GAP = MIX.MinRetriggerInterval + 0.002

--[[ How long an owed tube waits for its spark before it comes on by itself.
     The spark lands 0.60 s into the cleared card, and the card starts on the
     same frame as the attributes that make the tube owed, give or take a
     packet; this is the margin for a card that never plays at all. ]]
local OWED_TIMEOUT = 1.5

--[[ How long a halo stays brighter after the current has passed it. Short: it
     is a flicker running down a wire, not a row of lights blinking in turn. ]]
local PULSE_TIME = 0.12

--[[ The chain's cooling, white-hot to the dim accent, in this many steps. Built
     once at load, so a tube cooling is a lookup into the ramp rather than a new
     Color3 every frame for every tube in a run of fourteen — and a fill that
     sits on one step for a frame or two is not rewritten. ]]
local COOL_STEPS = 16
local COOL_RAMP: { Color3 } = {}
for step = 0, COOL_STEPS do
	COOL_RAMP[step + 1] = COLOR.TextPrimary:Lerp(COLOR.AccentDim, step / COOL_STEPS)
end

local FULL = UDim2.fromScale(1, 1)
local EMPTY = UDim2.new()

--[[ The halo's own soft edge: clear at the top and the bottom, solid through
     the middle, so a 10 px band over a 4 px tube reads as light falling off
     rather than as a fatter rectangle. Three keypoints, no shared offsets. ]]
local HALO_FADE = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.5, 0),
	NumberSequenceKeypoint.new(1, 1),
})

-- One pip as WaveController builds it.
export type Pip = { track: Frame, fill: Frame }

type Tube = {
	track: Frame,
	fill: Frame,
	halo: Frame,
	haloScale: UIScale,
	--[[ What was last written, so nothing is written twice. `full` is nil
	     while the tube is live: its width belongs to WaveController then, and
	     whatever this file last wrote is no longer what is on screen. ]]
	fillColor: Color3?,
	fillAlpha: number,
	full: boolean?,
	haloShown: boolean,
	haloAlpha: number,
	haloSize: number,
}

local WaveTubes = {}

local tubes: { Tube } = {}
local layer: GuiObject? = nil
local liveSpark: Frame? = nil
local circuitSpark: Frame? = nil

-- How many tubes are lit, counting from the left.
local lit = 0
--[[ Which lit tube is the newest, and so the brightest. It is not always
     `lit`: while a tube is striking, the one before it keeps the title until
     the strike is done. ]]
local newest = 0
-- The tube that is earned and dark, waiting for its spark. 0 for none.
local owed = 0
local owedSince = 0
--[[ The first paint draws the row as it stands. Only paints after it can owe a
     strike — a player who joins mid-breather has nothing to watch come on. ]]
local armed = false

-- What the last paint drew from, so a refresh that changes nothing draws nothing.
local painted = { cleared = -1, live = -1, breather = false }

local strike = {
	index = 0, -- the tube striking or blooming, 0 for none
	blooming = false,
	clock = 0,
	heard = 0, -- on-edges already ticked, for UiMotion.strikeTicks
}

-- The current running back down the row after a strike.
local circuit = {
	running = false,
	from = 0,
	clock = 0,
	x0 = 0,
	x1 = 0,
	y = 0,
}

--[[ The Last Light chain: the lit tubes re-striking left to right. `count` is
     how many it runs over — the lit ones, never the last tube, which is the
     fuse — and `heard` how many have ticked. ]]
local chain = {
	running = false,
	fresh = false, -- started this frame, and not yet stepped
	clock = 0,
	count = 0,
	heard = 0,
	--[[ The chain clock of the last tick. It starts at 0, the frame chain() is
	     called on, because that is the frame the lockup's LIGHT ticked on the
	     same sample. ]]
	tickAt = 0,
}
--[[ The row in the last wave's look: every lit tube dim, none of them the
     newest. Set by chain() and kept until the live tube is anything but the
     last one — which is to say, until the next round. ]]
local dimmed = false
-- Whether the live spark is in the fuse's red, as last written.
local fuseHot = false

-- ── writes ──────────────────────────────────────────────────────────────────

local function setFill(tube: Tube, color: Color3, transparency: number)
	if tube.fillColor ~= color then
		tube.fillColor = color
		tube.fill.BackgroundColor3 = color
	end
	if tube.fillAlpha ~= transparency then
		tube.fillAlpha = transparency
		tube.fill.BackgroundTransparency = transparency
	end
end

local function setFull(tube: Tube, full: boolean)
	if tube.full ~= full then
		tube.full = full
		tube.fill.Size = if full then FULL else EMPTY
	end
end

--[[ The halo at `transparency` and `size`. Nil, or fully clear, hides it: a
     tube that is not lit has no halo, and a hidden one costs nothing to draw. ]]
local function setHalo(tube: Tube, transparency: number?, size: number?)
	local shown = transparency ~= nil and transparency < 1
	if tube.haloShown ~= shown then
		tube.haloShown = shown
		tube.halo.Visible = shown
	end
	if transparency ~= nil and shown and tube.haloAlpha ~= transparency then
		tube.haloAlpha = transparency
		tube.halo.BackgroundTransparency = transparency
	end
	local scale = size or 1
	if tube.haloSize ~= scale then
		tube.haloSize = scale
		tube.haloScale.Scale = scale
	end
end

-- ── the look of a tube ──────────────────────────────────────────────────────

--[[ A lit tube's halo at rest: Tubes.HaloNewest on the newest, HaloOld on the
     rest. Nil for anything that is not lit — live, owed or dead — which has
     no halo at all. ]]
local function haloRest(index: number): number?
	if index > lit or index == owed or index == painted.live then
		return nil
	end
	return if index == newest and not dimmed then TUBES.HaloNewest else TUBES.HaloOld
end

--[[ One tube in the look its state calls for. The tube being struck belongs to
     the strike until the strike is done, and the tubes in a running chain to
     the chain, so those are left alone. ]]
local function paintTube(index: number)
	local tube = tubes[index]
	if not tube or index == strike.index or (chain.running and index <= chain.count) then
		return
	end
	if index == painted.live then
		-- Filling, in the accent, at whatever width WaveController gives it.
		setFill(tube, COLOR.Accent, 0)
		setHalo(tube, nil)
	elseif index == owed then
		-- Earned, and dark until its spark arrives.
		setFull(tube, true)
		setFill(tube, COLOR.Accent, 1)
		setHalo(tube, nil)
	elseif index <= lit then
		--[[ Lit. Still lit, because seeing the waves behind you is most of what
		     makes the next one mean anything — but every one except the newest
		     dimmed out of the way of the pip that is running, which is the rule
		     the row always had. In the last wave, the newest too. ]]
		setFull(tube, true)
		setFill(tube, if index == newest and not dimmed then COLOR.Accent else COLOR.AccentDim, 0)
		setHalo(tube, haloRest(index))
	else
		-- Dead: the bare track, Border at 0.3, with nothing in it.
		setFull(tube, false)
		setFill(tube, COLOR.Accent, 0)
		setHalo(tube, nil)
	end
end

local function paintAll()
	for index = 1, #tubes do
		paintTube(index)
	end
end

-- ── the circuit ─────────────────────────────────────────────────────────────

local function stopCircuit()
	if not circuit.running then
		return
	end
	circuit.running = false
	local spark = circuitSpark
	if spark and spark.Visible then
		spark.Visible = false
	end
	-- Every halo it was pulsing goes back to rest.
	for index = 1, math.min(circuit.from - 1, #tubes) do
		if index ~= strike.index then
			setHalo(tubes[index], haloRest(index))
		end
	end
end

--[[ The current that runs from the tube that has just come on back to the first
     one, brightening each lit halo as it passes: the row is one circuit, and
     the new light has just been wired into it. Nothing to run along for the
     first tube, and nothing at all under Reduce Motion. ]]
local function startCircuit(from: number)
	local space = layer
	local spark = circuitSpark
	if from < 2 or not space or not spark or UiMotion.isReduced() then
		return
	end
	local head = WaveTubes.pipCentre(from, space)
	local tail = WaveTubes.pipCentre(1, space)
	if not head or not tail then
		return
	end
	circuit.running = true
	circuit.from = from
	circuit.clock = 0
	circuit.x0 = head.X
	circuit.x1 = tail.X
	circuit.y = head.Y
	spark.Position = UDim2.fromOffset(head.X, head.Y)
	spark.Visible = true
end

local function stepCircuit(dt: number)
	if not circuit.running then
		return
	end
	if UiMotion.isReduced() then
		stopCircuit()
		return
	end
	circuit.clock += dt
	local t = circuit.clock
	local spark = circuitSpark
	local travelled = UiMotion.alpha(t, TUBES.CircuitTime)
	if spark then
		if travelled < 1 then
			spark.Position = UDim2.fromOffset(UiMotion.lerp(circuit.x0, circuit.x1, travelled), circuit.y)
		elseif spark.Visible then
			spark.Visible = false
		end
	end
	--[[ Each lit tube is passed at an even share of the run — the pips are evenly
	     spaced, so that is exactly when the spark crosses its centre — and its
	     halo is CircuitPulse brighter for a moment after. ]]
	local span = circuit.from - 1
	for index = 1, span do
		local rest = haloRest(index)
		if rest ~= nil and index ~= strike.index then
			local since = t - TUBES.CircuitTime * (circuit.from - index) / span
			local pulse = if since >= 0 then TUBES.CircuitPulse * math.max(1 - since / PULSE_TIME, 0) else 0
			setHalo(tubes[index], rest - pulse)
		end
	end
	if t >= TUBES.CircuitTime + PULSE_TIME then
		stopCircuit()
	end
end

-- ── the strike ──────────────────────────────────────────────────────────────

--[[ Ends a strike, a bloom and any circuit on the spot, and leaves the tube in
     the look it was going to settle into: lit, and the newest. ]]
local function endStrike()
	stopCircuit()
	local index = strike.index
	if index == 0 then
		return
	end
	strike.index = 0
	strike.blooming = false
	if index <= lit and index ~= owed and index > newest then
		local previous = newest
		newest = index
		paintTube(previous)
	end
	paintTube(index)
end

local function stepStrike(dt: number)
	local index = strike.index
	local tube = tubes[index]
	if not tube then
		strike.index = 0
		return
	end
	strike.clock += dt

	if not strike.blooming then
		local on, done = UiMotion.strikeAt(strike.clock, FEEL.StrikeFast)
		strike.heard = UiMotion.strikeTicks(strike.clock, FEEL.StrikeFast, CUE.TubeStrike, strike.heard)
		setFill(tube, tube.fillColor or COLOR.TextPrimary, 1 - on)
		if UiMotion.isReduced() then
			-- A plain fade, and the halo comes up with it rather than blooming after.
			setHalo(tube, UiMotion.lerp(1, TUBES.HaloNewest, on))
		end
		if not done then
			return
		end

		-- On for good. It is the newest light in the row, and the one before it steps back.
		local previous = newest
		newest = math.max(newest, index)
		if previous ~= newest then
			paintTube(previous)
		end
		if UiMotion.isReduced() then
			strike.index = 0
			paintTube(index)
			return
		end
		strike.blooming = true
		strike.clock = 0
		setFill(tube, COLOR.TextPrimary, 0)
		setHalo(tube, TUBES.HaloBloomFrom, 1)
		startCircuit(index)
		return
	end

	--[[ The bloom: the halo swells to BloomScale and back while it settles from
	     HaloBloomFrom to the newest tube's resting glow, and the fill cools from
	     white-hot to the accent. A tube that has just caught is brighter than
	     one that has been burning for a while; this is that, for a third of a
	     second. ]]
	if UiMotion.isReduced() then
		strike.index = 0
		strike.blooming = false
		paintTube(index)
		return
	end
	local bloom = UiMotion.alpha(strike.clock, TUBES.BloomTime)
	local cool = UiMotion.alpha(strike.clock, TUBES.CoolTime)
	setHalo(
		tube,
		UiMotion.lerp(TUBES.HaloBloomFrom, TUBES.HaloNewest, bloom),
		1 + (TUBES.BloomScale - 1) * math.sin(math.pi * bloom)
	)
	setFill(tube, COLOR.TextPrimary:Lerp(COLOR.Accent, cool), 0)
	if bloom >= 1 and cool >= 1 then
		strike.index = 0
		strike.blooming = false
		-- The exact resting look, rather than wherever the last frame's arithmetic left it.
		paintTube(index)
	end
end

-- ── the chain ───────────────────────────────────────────────────────────────

--[[ Ends a chain on the spot and hands every tube in it back to paintTube,
     which draws the dim row the chain was settling into. ]]
local function endChain()
	if not chain.running then
		return
	end
	chain.running = false
	paintAll()
end

--[[
	One frame of the chain. Tube i's turn comes ChainStep after tube i - 1's:
	it goes dark for one step — the off of a re-strike — then catches white-hot
	with a tick, and cools over CoolTime to the dim accent with its halo
	settling from HaloBloomFrom to HaloOld. A tube whose turn has not come keeps
	whatever it showed. The ticks climb TubeStrike's own pitch band from the
	first tube to the last, so the run sounds like a row of tubes catching down
	a corridor rather than one tube struck fourteen times.

	One tick a frame at most, for the newest tube that has caught, and never
	inside CHAIN_TICK_GAP of the last. ChainStep is only a hair over UiSound's
	per-sample retrigger guard, so on a real frame clock two tubes very often
	land closer together than the guard allows: those two share a tick rather
	than the second being swallowed, the ticks stay on the light instead of
	queueing up behind it, and the last tube always gets the top of the pitch
	band — a frame late if it has to.
]]
local function stepChain(dt: number)
	if not chain.running then
		return
	end
	if UiMotion.isReduced() then
		endChain()
		return
	end
	--[[ Not on the frame chain() was called, which is the frame the lockup's
	     LIGHT made its own last tick on the same sample: counting from here
	     keeps the first tube's tick a full ChainStep clear of it, past the
	     retrigger guard, rather than a frame short of it. ]]
	if chain.fresh then
		chain.fresh = false
	else
		chain.clock += dt
	end
	local t = chain.clock
	local step = WAVE.ChainStep
	for index = 1, chain.count do
		local tube = tubes[index]
		local on = index * step
		if t >= on then
			local cool = UiMotion.alpha(t - on, TUBES.CoolTime)
			setFill(tube, COOL_RAMP[math.floor(cool * COOL_STEPS + 0.5) + 1], 0)
			setHalo(tube, UiMotion.lerp(TUBES.HaloBloomFrom, TUBES.HaloOld, cool))
		elseif t >= on - step then
			setFill(tube, tube.fillColor or COLOR.AccentDim, 1)
			setHalo(tube, nil)
		end
	end
	local caught = math.min(math.floor(t / step), chain.count)
	if caught > chain.heard and t - chain.tickAt >= CHAIN_TICK_GAP then
		chain.heard = caught
		chain.tickAt = t
		UiSound.play(CUE.TubeStrike, nil, (caught - 1) / math.max(chain.count - 1, 1))
	end
	if t >= chain.count * step + TUBES.CoolTime then
		endChain()
	end
end

-- ── public ──────────────────────────────────────────────────────────────────

--[[ Fits the halos and the two sparks into WaveController's pips. `space` is the
     frame the pip row sits in, which the current runs across: it has to be the
     row's parent rather than the row, for the same UIListLayout reason as the
     halos. Called once, from WaveController's build. ]]
function WaveTubes.build(pips: { Pip }, space: GuiObject)
	table.clear(tubes)
	for index, pip in pips do
		local halo = Instance.new("Frame")
		halo.Name = "Halo"
		halo.AnchorPoint = Vector2.new(0.5, 0.5)
		halo.Position = UDim2.fromScale(0.5, 0.5)
		halo.Size = UDim2.new(1, 0, 0, TUBES.HaloHeight)
		halo.BackgroundColor3 = COLOR.Accent
		halo.BackgroundTransparency = TUBES.HaloOld
		halo.BorderSizePixel = 0
		Widgets.round(halo)
		-- Under the fill: a glow behind the tube, never a film over it.
		halo.ZIndex = 1
		halo.Visible = false

		local fade = Instance.new("UIGradient")
		fade.Rotation = 90
		fade.Transparency = HALO_FADE
		fade.Parent = halo

		local bloom = Instance.new("UIScale")
		bloom.Parent = halo

		halo.Parent = pip.track
		pip.fill.ZIndex = 2

		tubes[index] = {
			track = pip.track,
			fill = pip.fill,
			halo = halo,
			haloScale = bloom,
			fillColor = nil,
			fillAlpha = pip.fill.BackgroundTransparency,
			full = nil,
			haloShown = false,
			haloAlpha = TUBES.HaloOld,
			haloSize = 1,
		}
	end

	--[[ The live pip's leading edge: one steady bead of light where the fill has
	     got to. A child of the live fill, anchored on its right edge, so it rides
	     the fill as WaveController grows it without a single write from here.
	     It does not flicker. A flickering light on the edge of the screen for
	     seventeen minutes is a nuisance, not a signature. ]]
	local spark = Instance.new("Frame")
	spark.Name = "Spark"
	spark.AnchorPoint = Vector2.new(0.5, 0.5)
	spark.Position = UDim2.fromScale(1, 0.5)
	spark.Size = UDim2.fromOffset(TUBES.SparkWidth, TUBES.SparkHeight)
	spark.BackgroundColor3 = COLOR.AccentBright
	spark.BackgroundTransparency = 0
	spark.BorderSizePixel = 0
	Widgets.round(spark)
	spark.ZIndex = 3
	spark.Visible = false
	if pips[1] then
		spark.Parent = pips[1].fill
	end
	liveSpark = spark

	local wire = Instance.new("Frame")
	wire.Name = "Circuit"
	wire.AnchorPoint = Vector2.new(0.5, 0.5)
	wire.Size = UDim2.fromOffset(TUBES.CircuitWidth, TUBES.CircuitHeight)
	wire.BackgroundColor3 = COLOR.AccentBright
	wire.BackgroundTransparency = 0
	wire.BorderSizePixel = 0
	Widgets.round(wire)
	-- Over the row, which is the block's only other child at this height.
	wire.ZIndex = 3
	wire.Visible = false
	wire.Parent = space
	circuitSpark = wire
	layer = space

	lit = 0
	newest = 0
	owed = 0
	armed = false
	painted.cleared = -1
	painted.live = -1
	painted.breather = false
	strike.index = 0
	strike.blooming = false
	circuit.running = false
	chain.running = false
	dimmed = false
	fuseHot = false
end

--[[
	Draws the row for the phase WaveController is showing: `cleared` tubes lit,
	`current` filling while `active`. `breather` says this is a breather, which
	is the only time a newly cleared tube is OWED a strike rather than lit on
	the spot (see the header). WaveController's refreshPips calls this on every
	attribute change, so it returns at once when nothing it draws from moved.
]]
function WaveTubes.paint(cleared: number, current: number, active: boolean, breather: boolean?)
	local count = #tubes
	if count == 0 then
		return
	end
	local done = math.clamp(math.floor(cleared), 0, count)
	local live = if active and current > done and current <= count then current else 0
	local edge = breather == true
	if done == painted.cleared and live == painted.live and edge == painted.breather then
		return
	end
	local wasLive = painted.live
	painted.cleared = done
	painted.live = live
	painted.breather = edge

	--[[ The last wave's dim row lasts exactly as long as the last tube is the
	     live one. Anything else — the next round's prep, a round over — is the
	     ordinary row again, and a chain still running under it stops. ]]
	if live ~= count then
		dimmed = false
		chain.running = false
	end
	-- A strike on a tube that is no longer earned — a new round started under it — stops here.
	if strike.index > done then
		endStrike()
	end
	if owed ~= 0 and owed ~= done then
		owed = 0
	end
	if armed and edge and owed == 0 and done == lit + 1 then
		owed = done
		owedSince = os.clock()
	elseif owed == 0 then
		lit = done
		if strike.index == 0 then
			newest = lit
		end
	end
	armed = true

	--[[ A pip that has just started filling starts from nothing rather than
	     inheriting whatever it last showed. Its width is WaveController's from
	     here, so what this file last wrote is forgotten. ]]
	if live ~= wasLive and live > 0 then
		local tube = tubes[live]
		tube.fill.Size = EMPTY
		tube.full = nil
	end
	paintAll()

	local spark = liveSpark
	if spark then
		if live > 0 and spark.Parent ~= tubes[live].fill then
			spark.Parent = tubes[live].fill
		end
		local shown = live > 0
		if spark.Visible ~= shown then
			spark.Visible = shown
		end
	end
end

--[[ Strikes tube `index` on: the cleared card's spark has just landed in it.
     The strike is UI.TubeStrike's three ticks, 0.09 s apart, which is
     comfortably over UiSound's per-sample throttle. ]]
function WaveTubes.strike(index: number)
	local count = #tubes
	local target = math.floor(index)
	if count == 0 or target < 1 or target > count then
		return
	end
	endChain()
	endStrike()
	if owed == target then
		owed = 0
	end
	--[[ Normally the owed tube, one past the lit ones. A strike further along —
	     the card arriving with no attribute behind it, as a command-bar test
	     does — lights the tubes it skipped as it stands, and only this one
	     strikes. ]]
	lit = math.max(lit, target)
	strike.index = target
	strike.blooming = false
	strike.clock = 0
	strike.heard = 0
	local tube = tubes[target]
	setFull(tube, true)
	-- White-hot as it catches. Under Reduce Motion it fades straight up in its resting colour.
	setFill(tube, if UiMotion.isReduced() then COLOR.Accent else COLOR.TextPrimary, 1)
	setHalo(tube, nil)
	paintAll()
end

--[[ Advances the strike, the bloom and the circuit, and lights an owed tube
     whose spark never came. From WaveController's frame loop, every frame;
     with nothing running it is three comparisons. ]]
function WaveTubes.step(dt: number)
	if owed ~= 0 and os.clock() - owedSince >= OWED_TIMEOUT then
		lit = math.max(lit, owed)
		owed = 0
		if strike.index == 0 then
			newest = lit
		end
		paintAll()
	end
	if strike.index ~= 0 then
		stepStrike(dt)
	end
	stepCircuit(dt)
	stepChain(dt)
end

--[[ Everything to where it was going, now: an owed tube comes on, a strike or a
     bloom finishes, the current stops, a chain lands dim. For a cinematic, the
     main menu, and a cleared card that ends before its spark could land. ]]
function WaveTubes.settle()
	if #tubes == 0 then
		return
	end
	chain.running = false
	endStrike()
	if owed ~= 0 then
		lit = math.max(lit, owed)
		owed = 0
	end
	newest = lit
	paintAll()
end

--[[
	The Last Light chain, from UI/WaveFx's lockup: every lit tube but the last
	re-strikes left to right, WaveFx.ChainStep apart, a tick each, and the row
	settles dim with no newest tube — the last one is the fuse now, and the eye
	belongs to it. `instant` (or Reduce Motion) skips straight to the dim row,
	for a lockup that ended before its chain could run.

	Lights only what is lit: a test that fires the last wave's lockup over an
	early round re-strikes the tubes that were earned and leaves the rest dark.
]]
function WaveTubes.chain(instant: boolean?)
	local count = #tubes
	if count == 0 then
		return
	end
	endChain()
	endStrike()
	if owed ~= 0 then
		lit = math.max(lit, owed)
		owed = 0
	end
	dimmed = true
	local span = math.min(lit, count - 1)
	if instant or span <= 0 or UiMotion.isReduced() then
		paintAll()
		return
	end
	chain.running = true
	chain.fresh = true
	chain.clock = 0
	chain.count = span
	chain.heard = 0
	chain.tickAt = 0
end

--[[ The fuse's spark: AccentBright, or Danger once the last thirty seconds have
     started. WaveController calls this every frame with what it should be;
     the colour is written only when that changes. It is the live spark, so it
     rides the burn point with no help from here. ]]
function WaveTubes.setFuse(hot: boolean)
	if hot == fuseHot then
		return
	end
	fuseHot = hot
	local spark = liveSpark
	if spark then
		spark.BackgroundColor3 = if hot then COLOR.Danger else COLOR.AccentBright
	end
end

--[[ The centre of pip `index`, in `space`'s reference pixels: where a spark
     aimed at it should land. Read off the laid-out screen rather than worked
     out from the row's constants, so it is right on whatever the layout does
     — divided by the scale factor, because AbsolutePosition is real pixels and
     everything here is drawn in reference ones. Nil before the row has been
     laid out. ]]
function WaveTubes.pipCentre(index: number, space: GuiObject): Vector2?
	local tube = tubes[index]
	if not tube then
		return nil
	end
	local size = tube.track.AbsoluteSize
	if size.X <= 0 or size.Y <= 0 then
		return nil
	end
	local centre = tube.track.AbsolutePosition + size / 2 - space.AbsolutePosition
	return centre / ScaleLayer.getFactor()
end

return WaveTubes
