--!strict
--[[
	LastLightController — IN THE LIGHT, during the finale.

	Forty seconds from the end of the last wave a flare goes up over a pad
	somewhere on the map, the arrow reads EVAC, and the clock starts asking the
	team to be standing in the light when it reaches zero. The server knows who
	is: ExtractionService asks the same question its bell asks, five times a
	second, and publishes the answer on every survivor as
	Attributes.Player.InLight. This draws it.

	── WHAT YOU SEE ────────────────────────────────────────────────────────────
	Step into the circle and four white brackets snap round the countdown out of
	thirty pixels of nothing, a relay chime closes (UI.InLight), and a pale
	column of light falls from the top of the screen onto the box — the
	searchlight, seen from underneath it. Step out and the brackets drop away,
	and the light cuts off on the spot: a light that faded would say you were
	still half in it. At ten seconds the real searchlight drops onto the pad
	and the column brightens with it.

	Under the countdown, on a desktop, is the team: one pip per survivor still in
	the fight, in the colour the HUD gives them, solid when they are in the light
	and hollow when they are not, with the count beside it. A teammate arriving
	pops their pip. When every one of them is in — downed survivors count, which
	is the whole point of carrying them — the row flashes and the brackets
	thicken: ALL IN. A phone's box has no room under the number for the row, and
	neither has any other with a boss bar and an event's banner over it; there the
	row goes and the countdown's caption carries the 3/4 instead (hasRow).

	── WHO DECIDES WHAT ────────────────────────────────────────────────────────
	Nothing here measures a distance. The server's InLight is the only answer
	there is, so the box cannot light for somebody the bell is about to call
	HELD THE LINE. The countdown and its caption are WaveController's: it asks
	getLightState() which words to use and what colour the number should be, and
	this file asks it where the countdown is (getCountdownCentre) and whether it
	is up.

	── ROUND THE COUNTDOWN, WHEREVER THAT IS ───────────────────────────────────
	The countdown stands clear of the strip under the clock, so a Tank's bar
	arriving in the last forty seconds moves it, and on a phone shrinks it. The
	box, the beam and the row are laid out again whenever it does (`layout`): the
	box is its full size on a desktop, and never reaches past the strip above it
	or the crosshair below it on anything smaller (UI/TouchLayout.lightBox).

	── WHEN ────────────────────────────────────────────────────────────────────
	Only while the finale runs: the last wave under way, extraction switched on,
	the arrow reading EVAC, inside LastLight.FinaleWindow of the end — keyed on
	GameModeConfig.getWaveCount() and Extraction.Label, never on the wave's
	name. Versus has no extraction and never gets here. Both ScreenGuis are
	built at init and are Enabled only while it runs; nothing on either is
	Active or Selectable, so neither ever takes a tap, a click or a D-pad press.

	── TWO LAYERS ──────────────────────────────────────────────────────────────
	FL_LastLight (DisplayOrder.LastLight) holds the brackets and the row, over
	the countdown. FL_LightBeam (DisplayOrder.LightBeam) holds the column, UNDER
	the HUD and the wave block: it is light falling on the scene, not a readout,
	and nothing a player has to read may sit beneath it.

	── ONE TEAMMATE IS NOT A TEAM ──────────────────────────────────────────────
	Alone, there is no row and no ALL IN. A row of one pip reading 1/1 says
	nothing the brackets have not, and ALL IN said to a player on their own is a
	team word for a solo run. Both need two survivors still in the fight.

	── REDUCE MOTION ───────────────────────────────────────────────────────────
	Fades only. The brackets fade in and out where they stand — no snap, no
	scale, no drop — a pip fills without popping, and the row does not flash.
	The beam still fades in and still cuts out, the brackets still thicken for
	ALL IN, and the chime still plays: what the screen is SAYING is unchanged.

	── PERFORMANCE ─────────────────────────────────────────────────────────────
	One RenderStepped, which returns in its first few lines for every second of
	every round except the last forty. Every Instance — eight bracket arms,
	eight pips, one beam — is made at init. While the finale runs it reads two
	attributes off each player in the server, keeps the list of players itself
	rather than asking Players for a new one every frame, and writes a property
	only when its value changes.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local AudioConfig = require(Shared.Config.AudioConfig)
local Enums = require(Shared.Enums)
local GameModeConfig = require(Shared.Config.GameModeConfig)
local Registry = require(Shared.Util.Registry)
local Trove = require(Shared.Util.Trove)
local UITheme = require(Shared.Config.UITheme)

local LastLightBeams = require(script.Parent.Parent.Effects.LastLightBeams)
local SafeArea = require(script.Parent.SafeArea)
local ScaleLayer = require(script.Parent.ScaleLayer)
local Stage = require(script.Parent.Stage)
local TopStack = require(script.Parent.TopStack)
local TouchLayout = require(script.Parent.TouchLayout)
local UiMotion = require(script.Parent.UiMotion)
local UiSound = require(script.Parent.UiSound)
local Widgets = require(script.Parent.Widgets)

local COLOR = UITheme.Color
local FEEL = UITheme.Feel
local FONT = UITheme.Font
local LAST = UITheme.LastLight
local TEXT = UITheme.TextSize

local CUE = AudioConfig.UI
local EXTRACTION = GameModeConfig.Extraction
local GA = Attributes.Game
local PA = Attributes.Player
local SURVIVOR = Enums.SurvivorState

local WAVE_COUNT = GameModeConfig.getWaveCount()

--[[ RoundService's name for a wave that is running. The server's PHASE table
     cannot be required from here; WaveController keeps the same copy. ]]
local ACTIVE_PHASE = "Active"

--[[ The shortest box worth drawing: under this the brackets are a pair of
     equals signs. Only a phone with a boss bar and a banner both up gets here,
     and the countdown itself is not drawn then either. ]]
local BOX_MIN = 36
-- Between the ends of the two side arms on one edge of the box, at their closest.
local ARM_GAP = 4

--[[ How many pips the row can hold. A Classic team is four; the pool is the
     most players a server takes, so no mode can ever draw a row that is short
     of the people in it. ]]
local ROW_POOL = 8

--[[ A pip's outline is a UIStroke, which draws OUTSIDE its frame. The frame is
     made this much smaller on every side, so the outline's outer edge — and the
     solid pip's — is exactly LastLight.PipWidth by PipHeight. ]]
local PIP_STROKE = 2

--[[ The row sits inside the box, under the number: its centre is this far up
     from the box's bottom edge. The countdown's number is a Title-sized label
     whose glyphs stop well short of its own bottom, and the box is 13 px
     taller than the countdown at each end, which is where the row goes. ]]
local ROW_INSET = 9
-- In a box shorter than this the row would be on the number at the top of its punch, so it stays out of it.
local ROW_BOX_MIN = 118
-- From the last pip to the count beside it.
local COUNT_GAP = 8

type Corner = {
	frame: Frame,
	across: Frame, -- the arm along the top or bottom edge
	down: Frame, -- the arm down the side, stopping short of `across`
	ax: number, -- the corner as a fraction of the box: 0 left / 1 right
	ay: number, -- 0 top / 1 bottom
	dx: number, -- which way is outward: -1 or +1
	dy: number,
	offset: number, -- the snap offset last written
}

type Pip = {
	frame: Frame,
	stroke: UIStroke,
	punch: UiMotion.Punch,
	color: Color3?,
	solid: boolean?,
}

local LastLightController = {}

local player = Players.LocalPlayer
local trove = Trove.new()

local markGui: ScreenGui? = nil
local beamGui: ScreenGui? = nil
local boxFrame: Frame
local boxPunch: UiMotion.Punch
local corners: { Corner } = {}
local rowFrame: Frame
local countLabel: TextLabel
local pips: { Pip } = {}
local beam: Frame

--[[ The two controllers this one reads from, each found once: WaveController
     at init, because the box is built round its countdown, and HudController
     at start(). Both are optional: without HudController the pips take the
     theme's colours in row order, and without WaveController the box sits at
     the focal point and goes up on its own. ]]
local hud: any = nil
local wave: any = nil

--[[ Everybody in the server, kept up to date by PlayerAdded and PlayerRemoving
     so the frame loop never asks Players for a fresh table. ]]
local roster: { Player } = {}
--[[ This frame's survivors still in the fight, in the HUD's order, and what
     each one's order is. Refilled in place every frame: nothing here is a new
     table after init. ]]
local row: { Player } = {}
local rank: { [Player]: number } = {}
--[[ Who is in the light this frame, who was last frame, and who has just
     arrived — the last for the pop, consumed the same frame. ]]
local inside: { [Player]: boolean } = {}
local wasIn: { [Player]: boolean } = {}
local arriving: { [Player]: boolean } = {}

local state = {
	visible = true,
	cinematic = false,

	-- Mirrors of Workspace attributes, refreshed only on their changed signals.
	evac = false, -- the arrow reads Extraction.Label
	lastWave = false, -- the last wave is the one running
	versus = false,
	endsAt = 0, -- RoundEndsAt

	-- Whether the finale is running, and whether this screen is a phone, this frame.
	active = false,
	compact = false,

	-- The box as last laid out: its middle from the top of the screen, and its size.
	centre = 0,
	width = 0,
	height = 0,

	-- The answer, as of the last frame the finale ran.
	mine = false, -- this player is in the light
	standing = false, -- this player is a survivor still in the fight
	inCount = 0,
	alive = 0,
	allIn = false,
	-- When the chime may sound again: ReArm after this player last stepped out.
	armedAt = 0,
	flashUntil = 0,

	-- The brackets.
	box = "off", -- "off" | "enter" | "on" | "leave"
	boxClock = 0,
	boxFrom = 1, -- the arms' transparency when the current enter or leave began
	reduced = false, -- the current enter or leave is running under Reduce Motion
	boxAlpha = 1, -- the arms' transparency last written
	boxDrop = 0, -- the drop last written
	thickness = 0, -- the arms' thickness last written

	-- The beam: how far it is faded in, its transparency at the top, and what was last written.
	beamLevel = 0,
	beamTop = LAST.BeamTop,
	beamAlpha = 1,

	-- The row.
	rowShown = false,
	rowCount = -1, -- how many pips the row is laid out for
	countKey = -1, -- in x 100 + alive, as the count beside the row last said it
	countColor = COLOR.TextSecondary,
}

-- ── the attribute mirrors ───────────────────────────────────────────────────

local function refreshRound()
	local index = Attributes.get(Workspace, GA.WaveIndex, 0)
	local phase = Attributes.get(Workspace, GA.WavePhase, "")
	state.lastWave = typeof(index) == "number" and index >= WAVE_COUNT and phase == ACTIVE_PHASE
	local endsAt = Attributes.get(Workspace, GA.RoundEndsAt, 0)
	state.endsAt = if typeof(endsAt) == "number" then endsAt else 0
	state.versus = Attributes.get(Workspace, GA.Mode, "") == GameModeConfig.Modes.Versus
end

local function refreshLabel()
	state.evac = Attributes.get(Workspace, GA.WaypointLabel, "") == EXTRACTION.Label
end

--[[ Seconds left in the round if the finale is running right now, or nil.
     Everything but the clock comes off the mirrors, so a round that is not in
     its finale costs four boolean tests a frame. ]]
local function finaleLeft(): number?
	if not (EXTRACTION.Enabled and state.evac and state.lastWave) or state.versus or state.endsAt <= 0 then
		return nil
	end
	local left = state.endsAt - Workspace:GetServerTimeNow()
	if left <= 0 or left > LAST.FinaleWindow then
		return nil
	end
	return left
end

-- ── writes ──────────────────────────────────────────────────────────────────

local function setArms(alpha: number)
	if state.boxAlpha == alpha then
		return
	end
	state.boxAlpha = alpha
	for _, corner in corners do
		corner.across.BackgroundTransparency = alpha
		corner.down.BackgroundTransparency = alpha
	end
end

-- Every corner `px` outward along its own diagonal.
local function setSnap(px: number)
	for _, corner in corners do
		if corner.offset ~= px then
			corner.offset = px
			corner.frame.Position = UDim2.new(corner.ax, corner.dx * px, corner.ay, corner.dy * px)
		end
	end
end

local function setDrop(px: number)
	if state.boxDrop == px then
		return
	end
	state.boxDrop = px
	boxFrame.Position = UDim2.new(0.5, 0, 0, state.centre + px)
end

--[[ The arms' weight: BracketThickness, or BracketAllIn once the whole team is
     in. The side arm stops where the edge arm starts, so a corner is one L of
     one thickness rather than two strips overlapping — overlapping halves of a
     fading corner would show as a brighter square at the bend. ]]
local function setThickness(thickness: number)
	if state.thickness == thickness then
		return
	end
	state.thickness = thickness
	for _, corner in corners do
		corner.across.Size = UDim2.new(1, 0, 0, thickness)
		corner.down.Size = UDim2.new(0, thickness, 1, -thickness)
		corner.down.Position = UDim2.new(corner.ax, 0, 0, if corner.dy < 0 then thickness else 0)
	end
end

local function applyEnabled()
	local on = state.active and state.visible and not state.cinematic
	local mark = markGui
	if mark and mark.Enabled ~= on then
		mark.Enabled = on
	end
	local light = beamGui
	if light and light.Enabled ~= on then
		light.Enabled = on
	end
end

-- ── layout ──────────────────────────────────────────────────────────────────

--[[ Where the box goes this frame: the countdown's middle, and as large as this
     screen's box is or as the strip, the crosshair and a phone's pad leave it. ]]
local function measure(compact: boolean): (number, number, number)
	local screen = TouchLayout.now()
	local centre = screen.height * TouchLayout.Focus
	if wave and typeof(wave.getCountdownCentre) == "function" then
		local y = wave:getCountdownCentre()
		if typeof(y) == "number" then
			centre = y
		end
	end
	local width, height = TouchLayout.lightBox(
		screen,
		TopStack.bottom(),
		centre,
		if compact then LAST.BoxWidthCompact else LAST.BoxWidth,
		if compact then LAST.BoxHeightCompact else LAST.BoxHeight
	)
	return centre, width, height
end

--[[ Sizes the box, the beam and the row for this screen and this strip: the
     compact box on a phone, side arms no longer than half its height, and the
     beam reaching from the top edge exactly to the box's top. ]]
local function layout(compact: boolean, centre: number, width: number, height: number)
	state.compact = compact
	state.centre = centre
	state.width = width
	state.height = height
	boxFrame.Size = UDim2.fromOffset(width, height)
	boxFrame.Position = UDim2.new(0.5, 0, 0, centre + state.boxDrop)
	local arm = math.max(math.min(LAST.BracketLength, (height - ARM_GAP) / 2), 0)
	for _, corner in corners do
		corner.frame.Size = UDim2.fromOffset(LAST.BracketLength, arm)
	end
	rowFrame.Position = UDim2.new(0.5, 0, 0, centre + height / 2 - ROW_INSET)
	beam.Size = UDim2.fromOffset(
		if compact then LAST.BeamWidthCompact else LAST.BeamWidth,
		-- From the top of the glass (build's Sky), which a cutout in the top edge puts above this screen's own.
		math.max(centre - height / 2, 0) + SafeArea.edges().top
	)
	state.rowCount = -1
end

--[[ The pips for `count` survivors, centred under the number, with the count
     hanging off the right-hand end. Only when the team changes size. ]]
local function layoutRow(count: number)
	state.rowCount = count
	local pitch = LAST.PipWidth + LAST.PipGap
	local shown = math.min(count, ROW_POOL)
	rowFrame.Size = UDim2.fromOffset(math.max(shown * pitch - LAST.PipGap, 0), LAST.PipHeight)
	for index, pip in pips do
		pip.frame.Visible = index <= shown
		pip.frame.Position = UDim2.new(0, (index - 1) * pitch + LAST.PipWidth / 2, 0.5, 0)
	end
end

-- Whether the box has room for the row under the number.
local function rowFits(): boolean
	return not state.compact and state.height >= ROW_BOX_MIN
end

-- ── the brackets ────────────────────────────────────────────────────────────

local function hideBox()
	state.box = "off"
	boxPunch:settle()
	setSnap(0)
	setDrop(0)
	setArms(1)
	boxFrame.Visible = false
end

--[[ Snap in: on at once, thirty pixels outside the box and swollen to
     BracketPunch, and home in BracketTime. Under Reduce Motion a fade from
     wherever the arms are. ]]
local function startEnter()
	state.box = "enter"
	state.boxClock = 0
	state.reduced = UiMotion.isReduced()
	state.boxFrom = state.boxAlpha
	setDrop(0)
	if not state.reduced then
		setSnap(LAST.BracketFrom)
		setArms(0)
		boxPunch:kick(LAST.BracketPunch, LAST.BracketTime)
	end
	boxFrame.Visible = true
end

local function startLeave()
	state.box = "leave"
	state.boxClock = 0
	state.reduced = UiMotion.isReduced()
	state.boxFrom = state.boxAlpha
	boxPunch:settle()
	setSnap(0)
end

local function stepBox(dt: number)
	if state.box == "off" then
		return
	end
	state.boxClock += dt
	local t = state.boxClock
	if state.box == "enter" then
		local a
		if state.reduced then
			a = UiMotion.alpha(t, FEEL.ReducedFade)
			setArms(UiMotion.lerp(state.boxFrom, 0, a))
		else
			a = UiMotion.alpha(t, LAST.BracketTime)
			setSnap(LAST.BracketFrom * (1 - UiMotion.ease.outQuad(a)))
		end
		if a >= 1 then
			state.box = "on"
		end
	elseif state.box == "leave" then
		-- Down LeaveDrop and out, over LeaveTime. Under Reduce Motion it only fades.
		local a = UiMotion.alpha(t, LAST.LeaveTime)
		setArms(UiMotion.lerp(state.boxFrom, 1, a))
		if not state.reduced then
			setDrop(LAST.LeaveDrop * UiMotion.ease.outQuad(a))
		end
		if a >= 1 then
			hideBox()
		end
	end
end

-- ── the team ────────────────────────────────────────────────────────────────

-- Lower first: the HUD's roster position, then arrival order for anybody without a panel.
local function byRank(a: Player, b: Player): boolean
	return rank[a] < rank[b]
end

--[[ Reads the team off the server's attributes: who is still in the fight (the
     same rule as SurvivorService:getAliveSurvivors — anybody not Dead or
     Spectating, so a survivor on the floor counts), who of them is in the
     light, and who has just stepped into it. Fills `row` in the HUD's order. ]]
local function readTeam()
	local count = 0
	local lit = 0
	local mine = false
	local standing = false
	for order, member in roster do
		local status = member:GetAttribute(PA.State)
		local alive = status ~= nil and status ~= SURVIVOR.Dead and status ~= SURVIVOR.Spectating
		local inLight = alive and member:GetAttribute(PA.InLight) == true
		inside[member] = inLight
		if inLight and not wasIn[member] then
			arriving[member] = true
		end
		wasIn[member] = inLight
		if alive then
			count += 1
			row[count] = member
			local index = if hud and typeof(hud.getSurvivorIndex) == "function"
				then hud:getSurvivorIndex(member)
				else nil
			rank[member] = if typeof(index) == "number" then index else 100 + order
			if inLight then
				lit += 1
			end
			if member == player then
				standing = true
				mine = inLight
			end
		end
	end
	-- Trim what last frame's longer list left behind, so the sort sees only this frame's.
	for index = #row, count + 1, -1 do
		row[index] = nil
	end
	table.sort(row, byRank)

	state.inCount = lit
	state.alive = count
	state.standing = standing
	return mine
end

local function survivorColor(member: Player, index: number): Color3
	if hud and typeof(hud.getSurvivorColor) == "function" then
		local color = hud:getSurvivorColor(member)
		if typeof(color) == "Color3" then
			return color
		end
	end
	return UITheme.getSurvivorColor(index)
end

local function setPip(pip: Pip, color: Color3, solid: boolean)
	if pip.color ~= color then
		pip.color = color
		pip.frame.BackgroundColor3 = color
		pip.stroke.Color = color
	end
	if pip.solid ~= solid then
		pip.solid = solid
		pip.frame.BackgroundTransparency = if solid then 0 else 1
	end
end

--[[ Desktop only, and only for a team: see the header. Arrivals pop and an ALL
     IN flashes the whole row AccentBright for AllInFlash. ]]
local function stepRow(dt: number, now: number, wanted: boolean)
	if wanted ~= state.rowShown then
		state.rowShown = wanted
		rowFrame.Visible = wanted
	end
	if not wanted then
		table.clear(arriving)
		return
	end
	if state.alive ~= state.rowCount then
		layoutRow(state.alive)
	end
	local flashing = now < state.flashUntil
	for index, pip in pips do
		-- Stepped before it can be kicked, so an arrival shows its whole pop on the frame it lands.
		pip.punch:step(dt)
		local member = row[index]
		if member then
			local lit = inside[member] == true
			setPip(
				pip,
				if flashing then COLOR.AccentBright else survivorColor(member, index),
				lit or flashing
			)
			if arriving[member] then
				pip.punch:kick(LAST.PipPop, LAST.PipPopTime)
			end
		end
	end
	table.clear(arriving)

	-- Formatted only when one of the two numbers moves.
	local key = state.inCount * 100 + state.alive
	if key ~= state.countKey then
		state.countKey = key
		countLabel.Text = string.format("%d/%d", state.inCount, state.alive)
	end
	local color = if flashing then COLOR.AccentBright else COLOR.TextSecondary
	if color ~= state.countColor then
		state.countColor = color
		countLabel.TextColor3 = color
	end
end

-- ── the beam ────────────────────────────────────────────────────────────────

--[[ In over BeamFade when this player steps into the light, out at once when
     they leave it. Brighter from Extraction.SearchlightAt, when the real
     searchlight drops onto the pad — eased over the same BeamFade, so it
     brightens rather than jumps. ]]
local function stepBeam(dt: number, left: number, wanted: boolean)
	if wanted then
		state.beamLevel = math.min(state.beamLevel + dt / LAST.BeamFade, 1)
	else
		state.beamLevel = 0
	end
	local top = if left <= EXTRACTION.SearchlightAt then LAST.BeamLit else LAST.BeamTop
	if state.beamTop ~= top then
		local rate = math.abs(LAST.BeamTop - LAST.BeamLit) / LAST.BeamFade
		state.beamTop = if state.beamTop > top
			then math.max(state.beamTop - dt * rate, top)
			else math.min(state.beamTop + dt * rate, top)
	end
	local alpha = 1 - (1 - state.beamTop) * state.beamLevel
	if alpha ~= state.beamAlpha then
		state.beamAlpha = alpha
		beam.BackgroundTransparency = alpha
	end
end

-- ── the frame loop ──────────────────────────────────────────────────────────

--[[ Everything back to dark, and the answer back to "nobody": the finale is
     over, or never started. WaveController reading getLightState from here on
     gets nothing in the light and the finale off. ]]
local function deactivate()
	state.active = false
	state.mine = false
	state.standing = false
	state.inCount = 0
	state.alive = 0
	state.allIn = false
	state.flashUntil = 0
	state.armedAt = 0
	hideBox()
	state.beamLevel = 0
	state.beamTop = LAST.BeamTop
	if state.beamAlpha ~= 1 then
		state.beamAlpha = 1
		beam.BackgroundTransparency = 1
	end
	if state.rowShown then
		state.rowShown = false
		rowFrame.Visible = false
	end
	table.clear(row)
	table.clear(inside)
	table.clear(wasIn)
	table.clear(arriving)
	applyEnabled()
end

--[[ Whether the countdown the box frames is on screen. Without a
     WaveController to ask, the box goes up anyway: a box round nothing is a
     smaller fault than an answer the player cannot see. ]]
local function countdownUp(): boolean
	if wave and typeof(wave.isCountdownShown) == "function" then
		return wave:isCountdownShown() == true
	end
	return true
end

local function update(dt: number)
	local left = finaleLeft()
	if not left then
		if state.active then
			deactivate()
		end
		return
	end
	local compact = Stage.isCompact()
	local centre, width, height = measure(compact)
	if
		compact ~= state.compact
		or centre ~= state.centre
		or width ~= state.width
		or height ~= state.height
	then
		layout(compact, centre, width, height)
	end
	if not state.active then
		state.active = true
		applyEnabled()
	end

	local now = os.clock()
	local mine = readTeam()
	local shown = state.visible and not state.cinematic

	-- In, or out. The chime is for stepping in, once per visit: it re-arms only
	-- after ReArm out of the light, so a player on the edge of the circle does
	-- not ring it every time the server's answer flickers.
	if mine ~= state.mine then
		state.mine = mine
		if mine then
			if shown and now >= state.armedAt then
				UiSound.play(CUE.InLight)
			end
		else
			state.armedAt = now + LAST.ReArm
		end
	end

	local allIn = state.alive >= 2 and state.inCount >= state.alive
	if allIn and not state.allIn and not UiMotion.isReduced() then
		state.flashUntil = now + LAST.AllInFlash
	end
	state.allIn = allIn
	setThickness(if allIn then LAST.BracketAllIn else LAST.BracketThickness)

	local framed = shown and countdownUp()
	local boxWanted = framed and mine and state.height >= BOX_MIN
	--[[ What is already moving moves first, and only then can something start:
	     the frame the brackets snap in on shows them a full BracketFrom out at
	     the whole BracketPunch, rather than one frame into both. ]]
	boxPunch:step(dt)
	stepBox(dt)
	if boxWanted and (state.box == "off" or state.box == "leave") then
		startEnter()
	elseif not boxWanted and (state.box == "enter" or state.box == "on") then
		if shown then
			startLeave()
		else
			hideBox()
		end
	end
	stepBeam(dt, left, boxWanted)
	stepRow(dt, now, framed and rowFits() and state.alive >= 2)
end

-- ── construction ────────────────────────────────────────────────────────────

local function newGui(name: string, order: number): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = order
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")
	trove:add(gui)
	return gui
end

local function buildBox(layer: Frame)
	boxFrame = Widgets.frame(layer, "Box", COLOR.Background, 1)
	boxFrame.AnchorPoint = Vector2.new(0.5, 0.5)
	boxFrame.Visible = false

	-- About the box's centre, so the snap swells the four corners outward evenly.
	local scale = Instance.new("UIScale")
	scale.Parent = boxFrame
	boxPunch = UiMotion.Punch.new(scale)

	for _, side in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
		local dx, dy = side[1], side[2]
		local ax, ay = (dx + 1) / 2, (dy + 1) / 2
		local frame = Widgets.frame(boxFrame, "Corner", COLOR.Background, 1)
		frame.AnchorPoint = Vector2.new(ax, ay)
		frame.Position = UDim2.fromScale(ax, ay)
		frame.Size = UDim2.fromOffset(LAST.BracketLength, LAST.BracketLength)

		local across = Widgets.frame(frame, "Across", COLOR.TextPrimary, 1)
		across.AnchorPoint = Vector2.new(0, ay)
		across.Position = UDim2.fromScale(0, ay)

		local down = Widgets.frame(frame, "Down", COLOR.TextPrimary, 1)
		down.AnchorPoint = Vector2.new(ax, 0)

		table.insert(corners, {
			frame = frame,
			across = across,
			down = down,
			ax = ax,
			ay = ay,
			dx = dx,
			dy = dy,
			offset = 0,
		})
	end
	setThickness(LAST.BracketThickness)
end

local function buildRow(layer: Frame)
	rowFrame = Widgets.frame(layer, "Team", COLOR.Background, 1)
	rowFrame.AnchorPoint = Vector2.new(0.5, 0.5)
	rowFrame.Visible = false

	for index = 1, ROW_POOL do
		-- Centred on its slot, so an arrival's pop swells it in place.
		local frame = Widgets.frame(rowFrame, "Pip" .. index, COLOR.TextPrimary, 1)
		frame.AnchorPoint = Vector2.new(0.5, 0.5)
		frame.Size = UDim2.fromOffset(LAST.PipWidth - PIP_STROKE * 2, LAST.PipHeight - PIP_STROKE * 2)
		frame.Visible = false
		local stroke = Widgets.stroke(frame, COLOR.TextPrimary, PIP_STROKE)
		local scale = Instance.new("UIScale")
		scale.Parent = frame
		pips[index] = {
			frame = frame,
			stroke = stroke,
			punch = UiMotion.Punch.new(scale),
			color = nil,
			solid = nil,
		}
	end

	countLabel = Widgets.label(rowFrame, "Count", FONT.Heading, TEXT.Small, COLOR.TextSecondary)
	countLabel.AnchorPoint = Vector2.new(0, 0.5)
	countLabel.Position = UDim2.new(1, COUNT_GAP, 0.5, 0)
	countLabel.Size = UDim2.fromOffset(LAST.PipWidth * 2, TEXT.Small + 4)
end

local function buildBeam(layer: Frame)
	--[[ TextPrimary, its top edge at BeamTop and nothing by the time it reaches
	     the box. The gradient carries the falloff and the frame's own
	     transparency carries the strength: the two multiply, so one write fades
	     the whole column in and one write brightens it at ten seconds. ]]
	beam = Widgets.frame(layer, "Beam", COLOR.TextPrimary, 1)
	beam.AnchorPoint = Vector2.new(0.5, 0)
	beam.Position = UDim2.fromScale(0.5, 0)
	local fall = Instance.new("UIGradient")
	fall.Rotation = 90
	fall.Transparency = NumberSequence.new(0, 1)
	fall.Parent = beam
end

local function build()
	local light = newGui("FL_LightBeam", UITheme.DisplayOrder.LightBeam)
	beamGui = light
	--[[ The column falls from the top of the picture, which on a screen with a
	     cutout in its top edge (a phone held upright, some tablets) is above
	     where this screen starts. Only the top: it stands over the countdown,
	     which is centred on the safe area. Its foot goes up with it, by about
	     the cutout's height at most, where the light has already faded out. ]]
	local sky = Widgets.frame(ScaleLayer.new(light, "Scaled"), "Sky", COLOR.Background, 1)
	sky.Size = UDim2.fromScale(1, 1)
	SafeArea.cover(sky, { top = true })
	buildBeam(sky)

	local mark = newGui("FL_LastLight", UITheme.DisplayOrder.LastLight)
	markGui = mark
	local layer = ScaleLayer.new(mark, "Scaled")
	buildBox(layer)
	buildRow(layer)

	-- Where everything stands until the finale's first frame asks again.
	local compact = Stage.isCompact()
	local centre, width, height = measure(compact)
	layout(compact, centre, width, height)
end

-- ── the roster ──────────────────────────────────────────────────────────────

local function addPlayer(member: Player)
	if not table.find(roster, member) then
		table.insert(roster, member)
	end
end

local function removePlayer(member: Player)
	local index = table.find(roster, member)
	if index then
		table.remove(roster, index)
	end
	rank[member] = nil
	inside[member] = nil
	wasIn[member] = nil
	arriving[member] = nil
end

-- ── public API ──────────────────────────────────────────────────────────────

--[[
	What the finale's countdown should say, for WaveController:

	  mine      this player is in the light
	  inCount   survivors in the light
	  alive     survivors still in the fight, downed included
	  active    the finale is running (the last wave, extraction on, EVAC up)
	  standing  this player is one of `alive` — a spectator is told nothing
	            they could act on
	  allIn     every one of a team of two or more is in

	As of the last frame this ran; all zero and false outside the finale.
]]
function LastLightController:getLightState(): (boolean, number, number, boolean, boolean, boolean)
	return state.mine, state.inCount, state.alive, state.active, state.standing, state.allIn
end

--[[ Whether the team's row is under the number, as last laid out. Where it is
     not, the countdown's caption says the count (WaveController). ]]
function LastLightController:hasRow(): boolean
	return rowFits()
end

--[[ False while the main menu or its results poster is up (MainMenuController's
     pushSuppression): the box and the beam go with the HUD they belong to. The
     answer keeps being worked out underneath, so the countdown's caption is
     right the moment the HUD comes back. ]]
function LastLightController:setVisible(value: boolean)
	state.visible = value ~= false
	applyEnabled()
	-- Built in init; a push that arrives before then has nothing on screen to take down.
	if not state.visible and markGui then
		hideBox()
	end
end

--[[ True while OverlayController shows a full-frame card — and the round's
     result card is one, landing on the finale's last frame. Everything goes at
     once rather than fading under it. ]]
function LastLightController:setCinematic(value: boolean)
	state.cinematic = value == true
	applyEnabled()
	if state.cinematic and markGui then
		hideBox()
	end
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

function LastLightController:init()
	wave = Registry.find("WaveController")
	build()
end

function LastLightController:start()
	hud = Registry.find("HudController")

	for _, member in Players:GetPlayers() do
		addPlayer(member)
	end
	trove:connect(Players.PlayerAdded, addPlayer)
	trove:connect(Players.PlayerRemoving, removePlayer)

	for _, attribute in { GA.WaveIndex, GA.WavePhase, GA.RoundEndsAt, GA.Mode } do
		trove:connect(Workspace:GetAttributeChangedSignal(attribute), refreshRound)
	end
	trove:connect(Workspace:GetAttributeChangedSignal(GA.WaypointLabel), refreshLabel)
	refreshRound()
	refreshLabel()

	trove:connect(RunService.RenderStepped, update)
	--[[ And the flare's pillar and the searchlight's shaft, faded on this
	     screen where its camera stands in or beside them (LastLightBeams):
	     whenever a flare is up, a Studio test run's included, not only in
	     the finale's window this file's own frame keys on. ]]
	LastLightBeams.start(trove)
end

function LastLightController:destroy()
	trove:destroy()
end

Registry.register("LastLightController", LastLightController)

return LastLightController
