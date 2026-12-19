--!nonstrict
--[[
	CampaignController — the Campaign card, and Campaign's world effects on
	this screen.

	── THE CARD ────────────────────────────────────────────────────────────────
	TopStack's "Campaign" slot, under the objective line it explains and above
	the event banner. It claims its height while it is up and nothing while it
	is not, so every other mode's strip is the one it always was.

	It is up only in a Campaign round (FL_Mode) that is starting or running
	(FL_RoundState), while Campaign itself is in Prep, Towers, Unlocked or
	Finale (FL_CampaignState), while the HUD is (HudController:isVisible, which
	answers for the menus and the cinematic cards alike), and while nobody has
	told it to hide (setCinematic, setVisible). Never in Classic, in Versus, in
	the lobby, under a menu or a card, or through the escape cutscene.

	  Prep, Towers  LIGHT TOWERS  1/3 and the ROUTE: a numbered pip per tower,
	                a road between two that lights once both ends are lit, and
	                the radio mast's diamond last. The target's bar under it
	                once it has started. Under it the STEP LINE (below).
	  Unlocked      POWER UP THE RADIO MAST (SEND THE SIGNAL without one), the
	                mast's pip pulsing with the red lights' own standby pulse.
	                HOLD POWER ON AT THE SWITCH.
	  Finale        CHOPPER and the route, the mast's pip red and pulsing with
	                the lights, and no clock: the wave box's is the finale's
	                one clock. The bar is a segment per finale wave, as long as
	                that wave runs: done ones lit, the one under way filling
	                (red in the last call, Finale.LastCallAt), the rest empty
	                slots, each striking on as its wave starts. HOLD OUT.

	A pip says its tower's number: grey (not unlocked yet); the number and an
	outline breathing amber (the one to light next); the same in white, with
	a bar across its foot, while its puzzle comes first (Sealed); amber
	rising behind it (being lit); a red outline pulsing over a stalled fill
	(BLOCKED: enough of the horde in the ring to stop it); warm all over
	(lit); flashing red (a boss or a crowd is putting it out); a red cross
	(just went out); a red outline and number (out, ready to relight). A
	number over a fill is drawn in the dark Background, so it reads on amber.

	THE STEP LINE, the bottom row when nobody is standing in a ring, says the
	one next step the objective, the arrow and the pips do not already say,
	the first of: the target's puzzle (FIND THE FUSE FOR LIGHT TOWER 1, ENTER
	4 1 7 AT LIGHT TOWER 2...), LIGHT TOWER 3 UNDER ATTACK, the phase's own
	line (HOLD POWER ON AT THE SWITCH, HOLD OUT), LIGHT TOWER 1 IS OUT —
	RELIGHT IT while the target is not being lit, GET TO LIGHT TOWER 2.

	Standing in a light tower's ring, the bottom line becomes the RING READOUT:
	STAND HERE TO LIGHT IT, LIGHTING 63% ●●○○ (a dot per worker, out of the
	crew the roster can bring), BLOCKED — CLEAR THE RING, LIT — YOUR
	CHECKPOINT or STAND HERE TO RELIGHT IT, or a sealed tower's puzzle (FIT
	THE FUSE AT THE JUNCTION BOX...), worked out here from this player's own
	root against the tower's pivot (its ring's centre) and its attributes,
	with UI.InLight once on the way in.

	The round's moments (Remotes.CampaignBeat) are STAMPS inside the card —
	LIGHT TOWER 2 LIT, LIGHT TOWER 1 LOST, LIGHT TOWER 1 READY (its puzzle
	solved), THE FUSE IS DOWN, POWER AT THE RADIO MAST, RADIO MAST LIVE,
	CHOPPER ONE MINUTE OUT — HUD.StampSeconds each, one after another, so
	none of them ever argues with the wave poster or the boss card for a lane
	in UI/Stage.

	On a phone (Stage.isCompact) the card is one row, the route and 1/3 (or
	CHOPPER and the route, the finale's segments a thin strip under it), and
	the ring readout, a stamp, or the step line's two urgent steps (a puzzle,
	UNDER ATTACK) take the row's place; the others would hide the route for
	minutes, and a red number already says a tower is out.

	The prep's and the breathers' centre countdown is printed over this card
	on a phone under about 410 pixels tall, in a window under about 480, and
	under about 600 wherever a boss bar or the spectate card pushes the card
	down onto it (the prep and the breathers always come before POWER ON, so
	the wave block over it is its label alone: WaveController's short block).
	While it is, the card steps aside, unless it is stamping or reading out
	a ring you are lighting (stepCover).

	── WHAT IT READS ───────────────────────────────────────────────────────────
	What the server publishes and nothing else: the FL_Campaign* attributes on
	Workspace, each tower's own (Attributes.LightTower, its puzzle's steps
	among them), who carries a tower's fuse (Attributes.Player.CarryingFuse),
	the tags, and the beats for the stamps and the power line. A tower's
	state is read before its workers, which are 0 while it is Blown.
	TowerThreat's `name` is the boss's, not a player's, and nothing here
	prints it. The state is all attributes, so a player who joins late reads
	it all on their first refresh.

	── THE WORLD EFFECTS ───────────────────────────────────────────────────────
	All local, so none of it replicates, and none of it hides with the card:
	setCinematic and setVisible are the card's alone, because the escape
	cutscene opens by climbing the radio mast to its lights, and they are
	blazing and pulsing when it gets there.

	  the red lights   every FL_CampaignRedLight's LENS, by the lens rule
	                   Campaign/Finale lights it by and the cutscene preview
	                   copies (its visible Neon or Glass parts, else its one
	                   largest visible part, never one at LENS.Invisible or
	                   more): once powered, the aviation pulse (§16.4: 40 a
	                   minute, never under PulseFloor) on the lens's
	                   Transparency and its FL_CampaignRedGlow's Brightness; on
	                   standby the slower breath, Transparency only. Every
	                   client in phase, from the server's clock. Steady under
	                   Reduce Motion. 20 times a second within LENS.Near studs,
	                   5 beyond, and on a handheld at most LENS.Cap parts a
	                   light, largest first.
	  the strobes      each tower's FL_TowerStrobe: a slow amber breath on the
	                   target (sealed or not), fast amber while it is lit,
	                   steady amber once it is, red flashes for three seconds
	                   after it goes out. Steady amber (red for those three)
	                   under Reduce Motion.
	  the kindling     a filling tower's FL_TowerLamp lenses within
	                   FLICKER.Range flicker faintly, more as its bar fills.
	                   None under Reduce Motion.
	  phone culling    on a handheld, once a second, only the lights of the
	                   Towers.MobileLitLights nearest lit towers inside
	                   Towers.LightCullDistance stay on; the rest are switched
	                   off here, the lenses left blazing. Only ever a lit
	                   tower's lights, which the server has on.
	  the power line   on FinaleUnlocked, a beam from the last tower's crown to
	                   FL_CampaignMast for Finale.PowerFlowSeconds, warm at the
	                   tower and red at the mast, with bands of light running
	                   down it (steady under Reduce Motion), between two
	                   invisible parts of this client's own.

	── PUTTING BACK WHAT IT WROTE ──────────────────────────────────────────────
	A property written here stays written until the server writes a DIFFERENT
	value: an unchanged server write does not replicate. So a lens the pulse
	left at 0.37 would stay at 0.37 through the next Classic round when its
	authored look is the 0 the server already held. Every lens write is
	therefore remembered with the server's value beside it (the value the
	part had when this first touched it, and whatever the server sends after:
	a value moved by anything but this file is the server's, and the pulse
	writes only values nobody would type, LENS.Offset off the round numbers,
	so the server's can never pass for one of its own). When a light
	loses its tag or Campaign goes neutral (not powered and not on standby),
	a lens still holding this file's last value gets the server's back; one
	the server has already rewritten is left alone. The lamps' flicker obeys
	the same rule, and hands Material and Color to the server the moment the
	tower is lit, since that is the server's own write. The strobe is never
	written by the server at all, so its authored look is simply put back.
	The red lights' PointLights are the server's journal's, gone with it.

	── WHY THE CONSTANTS ARE TABLES ────────────────────────────────────────────
	A module's top level is one Luau scope, with room for 200 locals
	(scripts/audit.py fails a file at 185). A card and five world effects
	carry a lot of numbers, so they live in a frozen table each, and the
	card's instances in one: the file stays far from the limit with room for
	whatever the polish wave adds.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextService = game:GetService("TextService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local AudioConfig = require(Shared.Config.AudioConfig)
local CampaignConfig = require(Shared.Config.CampaignConfig)
local Device = require(Shared.Util.Device)
local Enums = require(Shared.Enums)
local GameModeConfig = require(Shared.Config.GameModeConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Trove = require(Shared.Util.Trove)
local UITheme = require(Shared.Config.UITheme)

local ScaleLayer = require(script.Parent.ScaleLayer)
local Stage = require(script.Parent.Stage)
local TopStack = require(script.Parent.TopStack)
local UiMotion = require(script.Parent.UiMotion)
local UiSound = require(script.Parent.UiSound)
local Widgets = require(script.Parent.Widgets)

local COLOR = UITheme.Color
local FEEL = UITheme.Feel
local FONT = UITheme.Font
local TEXT = UITheme.TextSize

local GA = Attributes.Game
local PA = Attributes.Player
local TA = Attributes.LightTower
local COPY = CampaignConfig.Copy
local FINALE = CampaignConfig.Finale
local HUD = CampaignConfig.Hud
local TOWERS = CampaignConfig.Towers
local CUE = AudioConfig.UI

local CAMPAIGN = GameModeConfig.Modes.Campaign
local ROUND = Enums.RoundState
local SURVIVOR = Enums.SurvivorState

-- ── the card's numbers ──────────────────────────────────────────────────────

local CARD = table.freeze({
	-- The spectate card's width and look, the card it sits under when both are up.
	Width = 320,
	CompactWidth = 236,
	Pad = 6,
	Gap = 4,
	Row = TEXT.Small + 6, -- row A: the title, the pips, the count
	BarWidth = 220,
	BarHeight = 3,
	Hint = TEXT.Small + 4, -- row C: the step line, the readout, a stamp
	--[[ Only a net, for text the copy cannot foresee (a name in another
	     alphabet). Every line the card prints is written to fit its row at
	     TEXT.Tiny or more, the phone's one row of 224 included (12 there is
	     the 9 real pixels of the 0.75 floor). ]]
	HintMin = 9,
	--[[ A cap, on a phone, for a display name longer than this whose line
	     would not fit the 224 at TEXT.Tiny (measured: carrierOf), or any
	     name longer than this when the measure fails: it is cut to this many
	     characters, the last an ellipsis. Eighteen W's (the widest capital)
	     and HAS THE FUSE are 259 px at TEXT.Small, so even that line stays at
	     TEXT.Tiny in the 224. A name whose line fits is shown whole, up to
	     the 20 characters a display name can have. ]]
	NameChars = 18,
	--[[ The route. A pip holds its tower's number at TEXT.Tiny, which is 9
	     real pixels at the phone's 0.75 floor, the smallest text may go; the
	     road between two pips is as long as the gap they leave. Five towers
	     and the mast take 5 x 16 + 5 x 6 + 16 = 126, beside the longest title
	     in the desktop row and the count in the phone's. ]]
	Pip = 16,
	PipGap = 6,
	Road = 2, -- the road's thickness
	Mast = 11, -- the mast's diamond, before its quarter turn
	Seal = 3, -- the bar across a sealed tower's pip, at its foot
	-- The target's outline breathes over this many seconds; a threatened tower flashes this often.
	TargetPeriod = 1.2,
	ThreatFlashes = 4,
	BlockedPulse = 2, -- a blocked ring's red outline, pulses a second
	--[[ The finale's bar: a segment per finale wave, this far apart, as long as
	     its wave runs (40, 50 and 60 seconds: 57, 71 and 86 of the 220). On a
	     phone they are a strip this thin in the card's bottom padding. ]]
	SegmentGap = 3,
	Strip = 2,
	StampPeak = 1.18,
	StampKick = 0.3,
	StampFade = 0.3,
	-- Moments queue rather than cut each other off; past this many the oldest goes.
	StampQueue = 3,
	-- A step in and out on a ring's edge chimes once, not once a frame.
	ChimeGap = 1.5,
	Filled = "●",
	Empty = "○",
	--[[ How long the round's centre countdown has to be printed over the card
	     before it steps aside, and gone from it before the card comes back
	     (stepCover), so nothing momentary blinks it. A second's punch never
	     moves the answer at all (the countdown is measured at its kick's
	     size), and the number growing for the last ten moves it once. ]]
	CoverIn = 0.12,
	CoverOut = 0.3,
})

--[[ Fixed while it is up, bar or no bar, like the objective line over it:
     TopStack hands the event banner the strip under this, and a card that
     changed height as a tower started would shuffle the banner with it. ]]
local CARD_HEIGHT = CARD.Pad + CARD.Row + CARD.Gap + CARD.BarHeight + CARD.Gap + CARD.Hint + CARD.Pad
local COMPACT_HEIGHT = CARD.Pad + CARD.Row + CARD.Pad
local MAX_PIPS = TOWERS.MaxTowers

-- ── the world's numbers ─────────────────────────────────────────────────────

-- The red lights' lenses (§16.4).
local LENS = table.freeze({
	-- The lens rule's invisible helper part (Campaign/Finale's INVISIBLE).
	Invisible = 0.95,
	-- The one PointLight POWER ON puts in each red light's largest lens part.
	Glow = "FL_CampaignRedGlow",
	Near = 400,
	NearStep = 1 / 20,
	FarStep = 1 / 5,
	Cap = 12, -- on a handheld, per light, largest first
	--[[ The pulse writes on a grid of Quantum steps set Offset off the round
	     numbers, so no write of its own can ever equal a value an author
	     typed (0.3, 0.25, 0.74...) or one the server writes (0, 0.5): seeing
	     such a value on a lens means the server put it there. Epsilon is how
	     far a lens may be off this file's last write and still be that write
	     (Transparency comes back as a float): far over a float's error, far
	     under the Offset. ]]
	Quantum = 1 / 500,
	Offset = 0.0007,
	Epsilon = 1e-4,
	-- Powered, Transparency (1 - v) × PoweredSpan; standby, StandbyTransparency + (1 - v) × StandbySpan.
	PoweredSpan = 0.6,
	StandbySpan = 0.3,
})

local STROBE = table.freeze({
	-- The placeholder's amber dome, glowing.
	Amber = Color3.fromRGB(255, 150, 40),
	Steady = 0.1,
	Dim = 0.75,
	Breath = 1.6, -- seconds a breath, on the target
	Fast = 5, -- flashes a second while it is being lit
	RedFlashes = 4, -- a second, once it is out
	Blown = 3, -- seconds of them
	FarStep = 1 / 4,
})

local FLICKER = table.freeze({
	Range = 150,
	Step = 1 / 20,
	Speed = 9,
	-- A lamp catches when its noise clears Gate less Growth of the bar...
	Gate = 0.32,
	Growth = 0.5,
	-- ...and burns at Dim less Gain of it: faint, then less so.
	Dim = 0.82,
	Gain = 0.4,
})

local LINE = table.freeze({
	-- A signal tower is its own mast (F8): a line shorter than this is not drawn.
	Min = 20,
	Width = 0.7,
	Segments = 48,
	Bands = 3,
	Band = 0.07, -- half a band's length, as a share of the line
	Speed = 0.6, -- line lengths a second
	Base = 0.55,
	Steady = 0.3,
	FadeIn = 0.3,
	FadeOut = 0.8,
})

-- LightTowerModel.LightColor, the lit lamps' warm white (a server module the client cannot require).
local LAMP_WARM = Color3.fromRGB(255, 224, 172)
local CULL_EVERY = 1

local CampaignController = {}

local player = Players.LocalPlayer
local trove = Trove.new()

--[[ The card's instances, made once in init: gui, card, row, title, pips (one
     per possible tower), mast, mastEdge and mastRoad, count, bar and fill,
     finale and its segments (one per finale wave), hint, stamp and punch. ]]
local ui: any = { pips = {}, segments = {} }

local state = {
	visible = true,
	cinematic = false,
	shown = false,
	compact = false,
	dirty = true,
	refreshAt = 0,
	clock = 0, -- the card's frame clock
	world = 0, -- the world effects' clock
	ring = nil :: Model?, -- the ring this player stands in
	chimedAt = -math.huge,
	readout = "",
	readoutColor = COLOR.TextPrimary,
	stamp = nil :: any,
	--[[ The finale wave the segments last drew as under way: 0 before the
	     finale, -1 while unknown (the card has just come on screen), when
	     the wave it finds is taken as it is rather than struck on. ]]
	order = -1,
	cullAt = 0,
	flickerAt = 0,
	flickerSeed = 0,
	line = nil :: any, -- the power line while it runs
	--[[ Whether the card has stepped aside for the countdown, how long the
	     answer has wanted to change, and when it last came on screen: a card
	     that has only just come back takes the answer at once. See stepCover. ]]
	coverHidden = false,
	coverWait = 0,
	coverSince = nil :: number?,
}

--[[ The round as the last refresh read it (HUD.Refresh, and at once after any
     attribute or beat): Campaign's state, the count, the target, the mast's
     label, each tower by its index, and the words that follow from them. ]]
local view = {
	phase = "",
	total = 0,
	ever = 0,
	target = 0,
	label = "",
	roundEndsAt = 0,
	waveEndsAt = 0,
	roster = 1,
	towers = {} :: { [number]: any },
	title = nil :: string?,
	count = nil :: string?,
	-- The step line (stepFor), and whether it is one of the two that take a phone's row.
	hint = "",
	hintColor = COLOR.TextSecondary,
	hintFont = FONT.Body,
	urgent = false,
}

-- What the tags say is in the world right now.
local towers: { [Model]: boolean } = {}
local lamps: { [BasePart]: Model | false } = {}
local strobes: { [BasePart]: any } = {}
local redLights: { [Instance]: any } = {}

local stamps: { any } = {}
local lensWritten: { [BasePart]: number } = {}
local lensShadow: { [BasePart]: number } = {}
local flickers: { [BasePart]: any } = {}
local culled: { [Light]: Model } = {}

-- ── small helpers ───────────────────────────────────────────────────────────

-- Writes a property only when it changes: most of what this draws is the same from one frame to the next.
local function put(object: any, property: string, value: any)
	if object[property] ~= value then
		object[property] = value
	end
end

local function cameraPosition(): Vector3?
	local camera = Workspace.CurrentCamera
	return if camera then camera.CFrame.Position else nil
end

--[[ §16.4's aviation pulse: 1 through the flash, then falling to `floor` and
     never below it. `t` is the server's clock, so every screen is in phase. ]]
local function pulse(t: number, period: number, on: number, floor: number): number
	local phase = t % period
	if phase < on then
		return 1
	end
	local fall = (phase - on) / (period - on)
	return floor + (1 - floor) * (1 - fall) ^ 2
end

local function volumeOf(part: BasePart): number
	local size = part.Size
	return size.X * size.Y * size.Z
end

-- The light tower an instance is part of: its nearest ancestor tagged as one.
local function towerOf(instance: Instance): Model?
	local node = instance.Parent
	while node and node ~= Workspace do
		if node:IsA("Model") and CollectionService:HasTag(node, Attributes.LightTowerTag) then
			return node
		end
		node = node.Parent
	end
	return nil
end

--[[ HudController's answer: false while a menu has the screen or a cinematic
     card is up. Asked every frame, so the card goes with the HUD on the same
     frame rather than a refresh later. ]]
local function hudShown(): boolean
	local hud = Registry.find("HudController")
	if hud and typeof(hud.isVisible) == "function" then
		local ok, shown = pcall(hud.isVisible, hud)
		return not ok or shown ~= false
	end
	return true
end

-- Whether a cutscene has the camera (the real escape, or a preview).
local function cutsceneRunning(): boolean
	local cutscene = Registry.find("CutsceneController")
	if cutscene and typeof(cutscene.isRunning) == "function" then
		local ok, running = pcall(cutscene.isRunning, cutscene)
		return ok and running == true
	end
	return false
end

--[[ SurvivorService:getRosterCount as the client can see it: everybody with
     a survivor state who is not just watching. The crew the readout's dots
     count out of is this, up to Towers.MaxWorkers. ]]
local function rosterCount(): number
	local count = 0
	for _, other in Players:GetPlayers() do
		local survivor = other:GetAttribute(PA.State)
		if survivor ~= nil and survivor ~= SURVIVOR.Spectating then
			count += 1
		end
	end
	return math.max(count, 1)
end

-- How long the finale's `order`th wave runs: its row's duration, or QuickTest's short one.
local function waveSeconds(order: number): number
	local row = CampaignConfig.FinaleWaves[order]
	if CampaignConfig.Debug.QuickTest then
		return FINALE.QuickWaveSeconds
	end
	return if row then row.duration else 0
end

--[[ Which of the finale's three waves is under way, from how much of the
     finale is still to come after it (FL_RoundEndsAt less FL_WaveEndsAt, as
     WaveController's label reads it). Never from the stage: a POWER ON in
     rung 14 or later publishes 14 for the first two (Campaign/Ladder.finale). ]]
local function finaleOrder(after: number): number
	local tail = 0
	for order = #CampaignConfig.FinaleWaves, 1, -1 do
		if after <= tail + 1 then
			return order
		end
		tail += waveSeconds(order)
	end
	return 1
end

-- The finale's whole length, which its segments share out: its rows, or QuickTest's short ones.
local function finaleSeconds(): number
	local total = 0
	for order = 1, #CampaignConfig.FinaleWaves do
		total += waveSeconds(order)
	end
	return math.max(total, 1)
end

local FINALE_SECONDS = finaleSeconds()

-- No radio mast in the map: the finale is a signal (F8 or F9), and the card says so.
local function isSignal(): boolean
	return Workspace:GetAttribute(GA.CampaignMastLabel) == COPY.PromptSignal
end

-- ── the card: building it ───────────────────────────────────────────────────

local function newList(parent: Instance, padding: number): UIListLayout
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, padding)
	layout.Parent = parent
	return layout
end

-- A pip's number, centred in a pip-sized box.
local function newNumber(parent: Instance, order: number, color: Color3): TextLabel
	local label = Widgets.label(parent, "Number", FONT.Numeric, TEXT.Tiny, color)
	label.Size = UDim2.fromOffset(CARD.Pip, CARD.Pip)
	label.TextXAlignment = Enum.TextXAlignment.Center
	label.Text = tostring(order)
	return label
end

-- The road in from the pip before, in the gap the row leaves on this one's left.
local function newRoad(parent: Instance): Frame
	local road = Widgets.frame(parent, "Road", COLOR.Border, 0.4)
	road.AnchorPoint = Vector2.new(1, 0.5)
	road.Position = UDim2.fromScale(0, 0.5)
	road.Size = UDim2.fromOffset(CARD.PipGap, CARD.Road)
	return road
end

--[[ One tower's pip: an outline, its number, a fill that rises from the
     bottom, a bar across its foot while its puzzle comes first, and a cross
     for one that has been put out; the road in from the one before (none
     before the first). The fill clips a second copy of the number, drawn in
     the dark Background, so whatever height it has reached the number reads:
     dark over the fill, its own colour above it. All drawn from frames, so
     nothing waits on an image. ]]
local function newPip(parent: Instance, order: number): any
	local frame = Widgets.frame(parent, "Pip" .. order, COLOR.Background, 0.35)
	frame.Size = UDim2.fromOffset(CARD.Pip, CARD.Pip)
	frame.LayoutOrder = order
	local outline = Widgets.stroke(frame, COLOR.Border, 1)
	local road = if order > 1 then newRoad(frame) else nil

	local number = newNumber(frame, order, COLOR.TextDim)

	local fill = Widgets.frame(frame, "Fill", COLOR.Accent, 0)
	fill.AnchorPoint = Vector2.new(0, 1)
	fill.Position = UDim2.fromScale(0, 1)
	fill.Size = UDim2.fromScale(1, 0)
	fill.ClipsDescendants = true
	fill.Visible = false
	local inked = newNumber(fill, order, COLOR.Background)
	inked.AnchorPoint = Vector2.new(0, 1)
	inked.Position = UDim2.fromScale(0, 1)

	local seal = Widgets.frame(frame, "Seal", COLOR.TextSecondary, 0)
	seal.AnchorPoint = Vector2.new(0, 1)
	seal.Position = UDim2.fromScale(0, 1)
	seal.Size = UDim2.new(1, 0, 0, CARD.Seal)
	seal.Visible = false

	local cross = Widgets.frame(frame, "Cross", COLOR.Panel, 1)
	cross.Size = UDim2.fromScale(1, 1)
	cross.Visible = false
	for _, angle in { 45, -45 } do
		local slash = Widgets.frame(cross, "Slash", COLOR.Danger, 0)
		slash.AnchorPoint = Vector2.new(0.5, 0.5)
		slash.Position = UDim2.fromScale(0.5, 0.5)
		slash.Size = UDim2.new(1, 0, 0, 2)
		slash.Rotation = angle
	end

	return {
		frame = frame,
		outline = outline,
		road = road,
		number = number,
		fill = fill,
		seal = seal,
		cross = cross,
	}
end

--[[ The finale's bar: a slot per finale wave, as long as its share of the
     finale, CARD.SegmentGap apart, each with an outline and a fill. A
     segment's strike (t, heard, striking) is its own, since each starts as
     its own wave does. The last takes whatever rounding left, so the row is
     exactly BarWidth long. ]]
local function newSegments(parent: Instance)
	local box = Widgets.frame(parent, "Finale", COLOR.Panel, 1)
	box.AnchorPoint = Vector2.new(0.5, 0)
	box.Visible = false
	ui.finale = box
	local count = #CampaignConfig.FinaleWaves
	local room = CARD.BarWidth - CARD.SegmentGap * (count - 1)
	local x = 0
	for order = 1, count do
		local width = if order == count
			then CARD.BarWidth - x
			else math.floor(room * waveSeconds(order) / FINALE_SECONDS + 0.5)
		local track = Widgets.frame(box, "Segment" .. order, COLOR.Background, 0.2)
		track.Position = UDim2.fromOffset(x, 0)
		track.Size = UDim2.new(0, width, 1, 0)
		local fill = Widgets.frame(track, "Fill", COLOR.Accent, 0)
		fill.Size = UDim2.fromScale(0, 1)
		ui.segments[order] = {
			edge = Widgets.stroke(track, COLOR.Border, 1),
			fill = fill,
			t = 0,
			heard = 0,
			striking = false,
		}
		x += width + CARD.SegmentGap
	end
end

-- Row C's two labels: the step line (or the readout) and the stamp over it. Shrunk to fit, never past HintMin.
local function newLine(name: string, font: Enum.Font, color: Color3): TextLabel
	local label = Widgets.label(ui.card, name, font, TEXT.Small, color)
	label.AnchorPoint = Vector2.new(0.5, 0)
	label.TextXAlignment = Enum.TextXAlignment.Center
	label.TextScaled = true
	local fit = Instance.new("UITextSizeConstraint")
	fit.MaxTextSize = TEXT.Small
	fit.MinTextSize = CARD.HintMin
	fit.Parent = label
	return label
end

local function build()
	local gui = Instance.new("ScreenGui")
	gui.Name = "FL_CampaignCard"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	--[[ The HUD's layer, beside the objective line it sits under; the menus
	     and the cards are above it. ]]
	gui.DisplayOrder = UITheme.DisplayOrder.Hud
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")
	trove:add(gui)
	ui.gui = gui

	local layer = ScaleLayer.new(gui, "Scaled")

	--[[ A plain Frame. It steps aside for the countdown by hiding (stepCover)
	     rather than fading: a fade would make it a CanvasGroup, whose text
	     Roblox renders soft at low graphics quality (most phones) and which
	     would redraw every frame under the breathing pips, all round, for a
	     moment that only comes in the prep and the breathers. ]]
	local card = Widgets.frame(layer, "Campaign", COLOR.Panel, 0.25)
	card.AnchorPoint = Vector2.new(0.5, 0)
	card.Position = UDim2.new(0.5, 0, 0, TopStack.top("Campaign"))
	card.Size = UDim2.fromOffset(CARD.Width, CARD_HEIGHT)
	Widgets.stroke(card, COLOR.Border)
	ui.card = card

	-- Row A: what the round is about now, the route, and the count.
	local row = Widgets.frame(card, "Row", COLOR.Panel, 1)
	row.Position = UDim2.fromOffset(0, CARD.Pad)
	row.Size = UDim2.new(1, 0, 0, CARD.Row)
	newList(row, 8)
	ui.row = row

	local title = Widgets.label(row, "Title", FONT.Heading, TEXT.Small, COLOR.TextPrimary)
	title.AutomaticSize = Enum.AutomaticSize.X
	title.Size = UDim2.fromOffset(0, CARD.Row)
	title.LayoutOrder = 1
	ui.title = title

	local pipBox = Widgets.frame(row, "Pips", COLOR.Panel, 1)
	pipBox.AutomaticSize = Enum.AutomaticSize.X
	pipBox.Size = UDim2.fromOffset(0, CARD.Row)
	pipBox.LayoutOrder = 2
	newList(pipBox, CARD.PipGap)
	for order = 1, MAX_PIPS do
		ui.pips[order] = newPip(pipBox, order)
	end

	--[[ The radio mast's pip: a diamond after the towers, the one thing they
	     all lead to, on the end of the road. It pulses with the red lights'
	     own pulse once there is power at the mast. ]]
	local mast = Widgets.frame(pipBox, "Mast", COLOR.Panel, 1)
	mast.Size = UDim2.fromOffset(CARD.Pip, CARD.Pip)
	mast.LayoutOrder = MAX_PIPS + 1
	ui.mastRoad = newRoad(mast)
	local diamond = Widgets.frame(mast, "Diamond", FINALE.RedColor, 1)
	diamond.AnchorPoint = Vector2.new(0.5, 0.5)
	diamond.Position = UDim2.fromScale(0.5, 0.5)
	diamond.Size = UDim2.fromOffset(CARD.Mast, CARD.Mast)
	diamond.Rotation = 45
	ui.mast = diamond
	ui.mastEdge = Widgets.stroke(diamond, COLOR.Border, 1)

	local count = Widgets.label(row, "Count", FONT.Numeric, TEXT.Small, COLOR.TextSecondary)
	count.AutomaticSize = Enum.AutomaticSize.X
	count.Size = UDim2.fromOffset(0, CARD.Row)
	count.LayoutOrder = 3
	ui.count = count

	-- Row B: the target's progress, or the finale's segments (placed by applyLayout).
	local bar = Widgets.frame(card, "Bar", COLOR.Background, 0.2)
	bar.AnchorPoint = Vector2.new(0.5, 0)
	bar.Position = UDim2.new(0.5, 0, 0, CARD.Pad + CARD.Row + CARD.Gap)
	bar.Size = UDim2.fromOffset(CARD.BarWidth, CARD.BarHeight)
	bar.Visible = false
	ui.bar = bar
	local fill = Widgets.frame(bar, "Fill", COLOR.Accent, 0)
	fill.Size = UDim2.fromScale(0, 1)
	ui.fill = fill
	newSegments(card)

	-- Row C: the step line, or the ring readout; and the stamp over both.
	ui.hint = newLine("Hint", FONT.Body, COLOR.TextSecondary)
	local stamp = newLine("Stamp", FONT.Heading, COLOR.AccentBright)
	stamp.Visible = false
	local stampScale = Instance.new("UIScale")
	stampScale.Parent = stamp
	ui.stamp = stamp
	ui.punch = UiMotion.Punch.new(stampScale)
end

-- ── the card: where it is and whether it is up ──────────────────────────────

local function cardHeight(): number
	return if state.compact then COMPACT_HEIGHT else CARD_HEIGHT
end

-- Under whatever is above it in the strip right now: a boss bar arriving moves it.
local function place()
	if ui.card then
		ui.card.Position = UDim2.new(0.5, 0, 0, TopStack.top("Campaign"))
	end
end

--[[ The desktop card, or the phone's one row: on a phone the bar goes, the
     finale's segments become a strip in the bottom padding, and the readout,
     the stamps and the urgent steps take the row's place. ]]
local function applyLayout(compact: boolean)
	state.compact = compact
	-- The puzzle lines' words depend on it (carrierOf, puzzleWords): rebuilt this frame, not a refresh later.
	state.dirty = true
	ui.card.Size = UDim2.fromOffset(if compact then CARD.CompactWidth else CARD.Width, cardHeight())
	local y = if compact then CARD.Pad else CARD.Pad + CARD.Row + CARD.Gap + CARD.BarHeight + CARD.Gap
	local height = if compact then CARD.Row else CARD.Hint
	for _, label in { ui.hint, ui.stamp } do
		label.Position = UDim2.new(0.5, 0, 0, y)
		label.Size = UDim2.new(1, -CARD.Pad * 2, 0, height)
	end
	ui.finale.Position = UDim2.new(
		0.5,
		0,
		0,
		CARD.Pad + CARD.Row + (if compact then (CARD.Pad - CARD.Strip) / 2 else CARD.Gap)
	)
	ui.finale.Size = UDim2.fromOffset(CARD.BarWidth, if compact then CARD.Strip else CARD.BarHeight)
	if state.shown then
		TopStack.set("Campaign", cardHeight())
		place()
	end
end

local function clearStamps()
	table.clear(stamps)
	state.stamp = nil
	if ui.stamp then
		ui.stamp.Visible = false
	end
	if ui.punch then
		ui.punch:settle()
	end
end

local function setShown(shown: boolean)
	state.shown = shown
	ui.gui.Enabled = shown
	TopStack.set("Campaign", if shown then cardHeight() else 0)
	place()
	if shown then
		state.dirty = true
		-- Nor is a wave that started meanwhile struck on now: the segments take the finale as they find it.
		state.order = -1
		for _, segment in ui.segments do
			segment.striking = false
		end
	else
		-- A moment that happened while nobody could see the card is not owed later.
		clearStamps()
		state.coverSince = nil
	end
end

-- Every condition at the top of this file, asked every frame.
local function cardWanted(): boolean
	if not state.visible or state.cinematic then
		return false
	end
	if Workspace:GetAttribute(GA.Mode) ~= CAMPAIGN then
		return false
	end
	local round = Workspace:GetAttribute(GA.RoundState)
	if round ~= ROUND.Starting and round ~= ROUND.InProgress then
		return false
	end
	local phase = Workspace:GetAttribute(GA.CampaignState)
	if phase ~= "Prep" and phase ~= "Towers" and phase ~= "Unlocked" and phase ~= "Finale" then
		return false
	end
	return hudShown()
end

-- ── the card: reading the round ─────────────────────────────────────────────

-- A string attribute, or "" when it is missing or something else.
local function wordsOf(instance: Instance, name: string): string
	local value = instance:GetAttribute(name)
	return if typeof(value) == "string" then value else ""
end

local function readRound()
	view.phase = Attributes.get(Workspace, GA.CampaignState, "")
	view.total = math.max(math.floor(tonumber(Workspace:GetAttribute(GA.CampaignTowersTotal)) or 0), 0)
	view.ever = math.max(math.floor(tonumber(Workspace:GetAttribute(GA.CampaignTowersEver)) or 0), 0)
	view.target = math.floor(tonumber(Workspace:GetAttribute(GA.CampaignTarget)) or 0)
	view.label = Attributes.get(Workspace, GA.CampaignMastLabel, "")
	view.roundEndsAt = tonumber(Workspace:GetAttribute(GA.RoundEndsAt)) or 0
	view.waveEndsAt = tonumber(Workspace:GetAttribute(GA.WaveEndsAt)) or 0
	view.roster = rosterCount()
	table.clear(view.towers)
	for model in towers do
		local index = if model.Parent then math.floor(tonumber(model:GetAttribute(TA.Index)) or 0) else 0
		if index >= 1 then
			-- The state first: a Blown tower's workers read 0, and none are read here.
			view.towers[index] = {
				model = model,
				index = index,
				state = Attributes.get(model, TA.State, "Locked"),
				progress = math.clamp(tonumber(model:GetAttribute(TA.Progress)) or 0, 0, 1),
				everLit = model:GetAttribute(TA.EverLit) == true,
				threat = tonumber(model:GetAttribute(TA.Threat)) or 0,
				contested = model:GetAttribute(TA.Contested) == true,
				puzzle = wordsOf(model, TA.Puzzle),
				step = wordsOf(model, TA.PuzzleStep),
				shown = wordsOf(model, TA.PuzzleShown),
			}
		end
	end
end

--[[ Who is carrying light tower `index`'s fuse back to its junction box
     (Attributes.Player.CarryingFuse), by the name the card gives them in
     `line` (HintFuseHeld or RingFuseHeld, its one %s the name): in capitals,
     and on a phone cut to CARD.NameChars only when it is longer and the
     whole line would not fit the one row at TEXT.Tiny; nil while nobody is. ]]
local function carrierOf(index: number, line: string): string?
	for _, other in Players:GetPlayers() do
		if tonumber(other:GetAttribute(PA.CarryingFuse)) == index then
			local name = string.upper(other.DisplayName)
			if state.compact and (utf8.len(name) or 0) > CARD.NameChars then
				--[[ Measured by Roblox in what the line is drawn in, FONT.Heading
				     (stepFor's puzzle line and the readout alike), at the label's
				     TextSize, TEXT.Small, against the row widened by Small over
				     Tiny: text scales with its size, so a line within that still
				     reads at TEXT.Tiny once shrunk to fit. GetTextSize never
				     yields; a measure that fails cuts, as the cap alone did. ]]
				local ok, size = pcall(function()
					return TextService:GetTextSize(
						string.format(line, name),
						TEXT.Small,
						FONT.Heading,
						Vector2.new(9999, 100)
					)
				end)
				local room = (CARD.CompactWidth - CARD.Pad * 2) * TEXT.Small / TEXT.Tiny
				if not ok or typeof(size) ~= "Vector2" or size.X > room then
					name = string.sub(name, 1, (utf8.offset(name, CARD.NameChars) or 1) - 1) .. "…"
				end
			end
			return name
		end
	end
	return nil
end

--[[ What a sealed tower's puzzle asks of the team next: on the step line,
     naming the tower (`inRing` false), or as the readout of its own ring,
     where the junction box is right there (true). The steps are the tower's
     own attributes (Attributes.LightTower Puzzle, PuzzleStep, PuzzleShown),
     and the code or the switch order is shown once anybody has read the note
     or the tag. On a phone the order goes without its tower, as in the ring:
     with it the line is too long for the phone's one row, and the objective
     line over the card names the tower. A fuse on its way back is yours to
     fit, or a teammate's to cover. Done is the moment between a solve and
     the next tick, which turns the tower Dark and stamps LIGHT TOWER n
     READY: it says that already. A kind or a step this does not know, or
     one that has not replicated yet, says only that the tower needs fixing
     first. ]]
local function puzzleWords(
	index: number,
	puzzle: string,
	step: string,
	shown: string,
	inRing: boolean
): (string, Color3)
	local text = COPY.RingSealed
	local color = COLOR.TextPrimary
	if step == "Done" then
		text, color = string.format(COPY.StampReady, index), COLOR.AccentBright
	elseif puzzle == "Fuse" and step == "Find" then
		text = if inRing then COPY.RingFuse else string.format(COPY.HintFuse, index)
	elseif puzzle == "Fuse" and step == "Carry" then
		if tonumber(player:GetAttribute(PA.CarryingFuse)) == index then
			text = if inRing then COPY.RingFuseCarry else string.format(COPY.HintFuseCarry, index)
		else
			local held = if inRing then COPY.RingFuseHeld else COPY.HintFuseHeld
			local carrier = carrierOf(index, held)
			if carrier then
				text = string.format(held, carrier)
				color = COLOR.TextSecondary
			end
		end
	elseif puzzle == "Code" and step == "Enter" and shown ~= "" then
		text = if inRing
			then string.format(COPY.RingCodeKnown, shown)
			else string.format(COPY.HintCodeKnown, shown, index)
	elseif puzzle == "Code" and (step == "Find" or step == "Enter") then
		text = if inRing then COPY.RingCode else string.format(COPY.HintCode, index)
	elseif puzzle == "Switches" and step == "Throw" and shown ~= "" then
		text = if inRing or state.compact
			then string.format(COPY.RingSwitchesKnown, shown)
			else string.format(COPY.HintSwitchesKnown, shown, index)
	elseif puzzle == "Switches" and (step == "Find" or step == "Throw") then
		text = if inRing then COPY.RingSwitches else string.format(COPY.HintSwitches, index)
	elseif puzzle == "Panel" then
		text = if inRing then COPY.RingPanel else string.format(COPY.HintPanel, index)
	end
	return text, color
end

--[[ THE STEP LINE: row C when nobody is standing in a ring. The one next
     step the objective, the arrow and the pips do not already say, the first
     of:
       1. the target's puzzle while it is sealed, the job in hand;
       2. LIGHT TOWER n UNDER ATTACK: a boss or a crowd is putting a lit tower
          out (its pip flashes red, and this says which);
       3. the phase's own line: HOLD POWER ON, HOLD OUT (the wave box says
          which finale wave), or why there are no towers at all;
       4. a tower that is out, named only while the target is not being lit,
          so the line never pulls the team off the job in hand;
       5. the next tower never lit.
     The first two are urgent: set in Oswald, and they take a phone's one row
     (the fourth return). The rest stay off a phone, where they would hide the
     route for minutes on end, and a red pip number already says a tower is
     out. ]]
local function stepFor(): (string, Color3, Enum.Font, boolean)
	local phase = view.phase
	local target = view.towers[view.target]
	if (phase == "Prep" or phase == "Towers") and target and target.state == "Sealed" then
		local text, color = puzzleWords(target.index, target.puzzle, target.step, target.shown, false)
		return text, color, FONT.Heading, true
	end
	for index = 1, view.total do
		local info = view.towers[index]
		if info and info.state == "Lit" and info.threat > 0 then
			return string.format(COPY.HintThreat, index), COLOR.Danger, FONT.Heading, true
		end
	end
	if phase == "Unlocked" then
		if view.label == COPY.PromptSignal and view.total > 0 then
			return string.format(COPY.HintPowerOnTower, view.total), COLOR.TextSecondary, FONT.Body, false
		end
		return COPY.HintPowerOn, COLOR.TextSecondary, FONT.Body, false
	elseif phase == "Finale" then
		--[[ Formatted with the wave all the same, so a HintHoldOut that still
		     says FINALE %d/3 reads whole; HOLD OUT alone ignores it. ]]
		return string.format(COPY.HintHoldOut, finaleOrder(view.roundEndsAt - view.waveEndsAt)),
			COLOR.TextSecondary,
			FONT.Body,
			false
	elseif view.total <= 0 then
		return string.format(COPY.HintNoSites, FINALE.UnlockFallbackStage),
			COLOR.TextSecondary,
			FONT.Body,
			false
	end
	if not (target and target.state == "Kindling") then
		for index = 1, view.total do
			local info = view.towers[index]
			if info and info.everLit and info.state ~= "Lit" then
				return string.format(COPY.HintOut, index), COLOR.Warning, FONT.Body, false
			end
		end
	end
	-- The next tower never lit: the target, or in the moment before it unlocks, the one about to.
	for index = 1, view.total do
		local info = view.towers[index]
		if info and not info.everLit then
			return string.format(COPY.HintGetTo, index), COLOR.TextSecondary, FONT.Body, false
		end
	end
	return "", COLOR.TextSecondary, FONT.Body, false
end

local function refreshView()
	readRound()
	local phase = view.phase
	if phase == "Finale" then
		view.title, view.count = COPY.HudChopper, nil
	elseif phase == "Unlocked" then
		view.title = if view.label == COPY.PromptSignal then COPY.HudSignal else COPY.HudMast
		-- With no room for a tower (F9) there is no count to give, on a phone either: never 0/0.
		view.count = if view.total > 0 then string.format("%d/%d", view.ever, view.total) else nil
	elseif view.total <= 0 then
		view.title, view.count = COPY.HudNoSites, nil
	else
		view.title = COPY.HudTowers
		view.count = string.format("%d/%d", view.ever, view.total)
	end
	view.hint, view.hintColor, view.hintFont, view.urgent = stepFor()
end

-- ── the card: the ring readout ──────────────────────────────────────────────

--[[ The ring this player is standing in, if any: the nearest unlocked tower
     whose ring holds their root, the server's own test (FL_TowerRadius
     across, Towers.RadiusHeight up or down). A tower's pivot is its ring's
     centre. ]]
local function ringAt(): Model?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return nil
	end
	local position = root.Position
	local best, bestFlat = nil, math.huge
	for model in towers do
		local towerState = if model.Parent then model:GetAttribute(TA.State) else nil
		if towerState ~= nil and towerState ~= "Locked" then
			local offset = position - model:GetPivot().Position
			local radius = tonumber(model:GetAttribute(TA.Radius)) or TOWERS.Radius
			local flat = offset.X * offset.X + offset.Z * offset.Z
			if math.abs(offset.Y) <= TOWERS.RadiusHeight and flat <= radius * radius and flat < bestFlat then
				best, bestFlat = model, flat
			end
		end
	end
	return best
end

local function readoutFor(model: Model): (string, Color3)
	local towerState = model:GetAttribute(TA.State)
	if towerState == "Sealed" then
		-- Its puzzle first: the ring takes no workers until the junction box says READY.
		return puzzleWords(
			math.floor(tonumber(model:GetAttribute(TA.Index)) or 0),
			wordsOf(model, TA.Puzzle),
			wordsOf(model, TA.PuzzleStep),
			wordsOf(model, TA.PuzzleShown),
			true
		)
	elseif towerState == "Lit" then
		return COPY.RingLit, COLOR.AccentBright
	elseif towerState == "Blown" then
		-- Out, and on its cooldown: it can be relit in a moment, from right here.
		return COPY.RingRelight, COLOR.TextSecondary
	elseif model:GetAttribute(TA.Contested) == true then
		return COPY.RingBlocked, COLOR.Danger
	end
	--[[ Kindling is progress off 0, though the attribute's first 0.02 step can
	     still read 0: it is LIGHTING 0% then, never back to STAND HERE. ]]
	if towerState == "Kindling" then
		local progress = math.clamp(tonumber(model:GetAttribute(TA.Progress)) or 0, 0, 1)
		local workers =
			math.clamp(math.floor(tonumber(model:GetAttribute(TA.Workers)) or 0), 0, TOWERS.MaxWorkers)
		local crew = math.max(math.min(view.roster, TOWERS.MaxWorkers), workers)
		local dots = string.rep(CARD.Filled, workers) .. string.rep(CARD.Empty, crew - workers)
		return string.format(COPY.RingLighting, math.floor(progress * 100 + 0.5)) .. " " .. dots,
			COLOR.AccentBright
	end
	local words = if model:GetAttribute(TA.Relight) == true then COPY.RingRelight else COPY.RingIdle
	return words, COLOR.TextPrimary
end

-- ── the card: drawing it ────────────────────────────────────────────────────

--[[ What a tower's pip should say. See the header. BLOCKED is the server's
     own Contested on a ring being lit, where it has stopped the fill; on a
     ring nobody has started, two of the horde wandering through would blink
     the target's "come here" red and back, so there it is left to the
     readout. A sealed tower's ring takes no workers at all. ]]
local function towerKind(info: any, target: number): string
	local towerState = info.state
	if towerState == "Lit" then
		return if info.threat > 0 then "Threat" else "Lit"
	elseif towerState == "Blown" or towerState == "Locked" or towerState == "Sealed" then
		return towerState
	elseif towerState == "Kindling" then
		return if info.contested then "Blocked" else "Kindling"
	elseif info.index == target then
		return "Target"
	elseif info.everLit then
		return "Out"
	end
	return "Dark"
end

-- The road's look: lit warm once power runs along it, a quiet line until then.
local function paintRoad(road: Frame, lit: boolean)
	put(road, "BackgroundColor3", if lit then COLOR.AccentBright else COLOR.Border)
	put(road, "BackgroundTransparency", if lit then 0 else 0.4)
end

--[[ One pip, every frame it is drawn. `ink` is the number's colour where the
     fill is not under it; under the fill the number is always Background,
     8:1 on Accent and 10.9:1 on AccentBright. The red ones are weaker:
     Background on a threatened pip's Danger fill (steady under Reduce
     Motion) is about 3.8:1, and a Danger number on the pip's own ground
     (out, blocked) about 3.8:1 over a dark scene and nearer 3.1:1 over a
     bright one (the pip's ground is see-through). Both pass the 3:1 a part
     of the interface needs but not the 4.5:1 that text this small does.
     Red stays, as the HUD's one colour for something going wrong, and a
     pip's place on the route says which tower it is as well as its number.
     The road in lights once this tower and the one before it are both lit
     (`roadLit`). ]]
local function paintPip(pip: any, info: any, reduced: boolean, roadLit: boolean)
	local kind = towerKind(info, view.target)
	local edge, edgeAlpha, edgeWidth = COLOR.Border, 0.5, 1
	local fillColor, fillHeight = COLOR.Accent, 0
	local ink = COLOR.TextDim
	local sealed, out = false, false
	if kind == "Target" or kind == "Sealed" then
		-- "Come here": the outline breathes. Sealed, in the white of the Locator beam over it, with a bar across its foot.
		sealed = kind == "Sealed"
		edge = if sealed then COLOR.TextPrimary else COLOR.AccentBright
		ink, edgeWidth = edge, 1.5
		edgeAlpha = if reduced
			then 0
			else 0.55 * (0.5 + 0.5 * math.cos(state.clock * math.pi * 2 / CARD.TargetPeriod))
	elseif kind == "Kindling" then
		-- A relight (a tower that has been lit before) keeps the red edge of a tower that is out.
		edge, edgeAlpha = if info.everLit then COLOR.Danger else COLOR.Accent, 0
		fillColor, fillHeight = COLOR.Accent, math.max(info.progress, 0.08)
		ink = COLOR.TextPrimary
	elseif kind == "Blocked" then
		-- The fill stalls where the horde stopped it; the red outline pulses, steady under Reduce Motion.
		edge, edgeWidth, ink = COLOR.Danger, 1.5, COLOR.Danger
		edgeAlpha = if reduced
			then 0
			else 0.6 * (0.5 - 0.5 * math.cos(state.clock * math.pi * 2 * CARD.BlockedPulse))
		fillHeight = math.max(info.progress, 0.08)
	elseif kind == "Lit" then
		edge, edgeAlpha = COLOR.AccentBright, 0
		fillColor, fillHeight = COLOR.AccentBright, 1
	elseif kind == "Threat" then
		local flash = reduced or (state.clock * CARD.ThreatFlashes) % 1 < 0.5
		edge, edgeAlpha = COLOR.Danger, 0
		fillColor, fillHeight = if flash then COLOR.Danger else COLOR.AccentBright, 1
	elseif kind == "Blown" then
		out = true
		edge, edgeAlpha = COLOR.Danger, 0.45
	elseif kind == "Out" then
		edge, edgeAlpha, ink = COLOR.Danger, 0, COLOR.Danger
	elseif kind == "Dark" then
		edge, edgeAlpha, ink = COLOR.TextSecondary, 0.2, COLOR.TextSecondary
	end
	put(pip.outline, "Color", edge)
	put(pip.outline, "Transparency", edgeAlpha)
	put(pip.outline, "Thickness", edgeWidth)
	put(pip.number, "TextColor3", ink)
	put(pip.fill, "Visible", fillHeight > 0)
	if fillHeight > 0 then
		put(pip.fill, "Size", UDim2.fromScale(1, fillHeight))
		put(pip.fill, "BackgroundColor3", fillColor)
	end
	put(pip.seal, "Visible", sealed)
	put(pip.cross, "Visible", out)
	if pip.road then
		paintRoad(pip.road, roadLit)
	end
end

--[[ The mast's pip: hollow until every tower has been lit, then the red
     lights' own standby breath, then their aviation pulse once powered, on
     the same clock as the lights themselves. The road into it lights once
     power is on its way to the mast (every tower lit), and is not drawn
     with no tower to come from (F9). ]]
local function paintMast(now: number, reduced: boolean)
	local phase = view.phase
	local fillAlpha, edge, edgeAlpha = 1, COLOR.Border, 0.5
	if phase == "Finale" then
		local v = if reduced then 1 else pulse(now, FINALE.PulsePeriod, FINALE.PulseOn, FINALE.PulseFloor)
		fillAlpha, edge, edgeAlpha = 1 - v, COLOR.Danger, 0
	elseif phase == "Unlocked" then
		local v = if reduced
			then 1
			else pulse(now, FINALE.StandbyPeriod, FINALE.StandbyOn, FINALE.StandbyFloor)
		fillAlpha, edge, edgeAlpha = 0.35 + (1 - v) * 0.5, COLOR.Danger, 0.3
	end
	put(ui.mast, "BackgroundTransparency", fillAlpha)
	put(ui.mastEdge, "Color", edge)
	put(ui.mastEdge, "Transparency", edgeAlpha)
	put(ui.mastRoad, "Visible", view.total > 0)
	paintRoad(ui.mastRoad, phase == "Unlocked" or phase == "Finale")
end

--[[ The finale's segments. The wave under way is read off the clock as the
     step line reads it; the ones before it are done (AccentBright), the ones
     after it empty slots (Background with a Border outline), and it fills in
     Accent with its outline lit, both Danger in the last call
     (Finale.LastCallAt). A segment strikes on as its wave starts
     (Feel.StrikeFast: a slot 3 pixels tall and under 90 long, well inside
     the small-light rule), from the empty slot's look to its own, with
     UI.TubeStrike on each on-edge; under Reduce Motion the same change is a
     Feel.ReducedFade fade with no tick (UiMotion.strikeAt and strikeTicks). ]]
local function paintFinale(now: number, dt: number)
	local order = finaleOrder(view.roundEndsAt - view.waveEndsAt)
	if order ~= state.order then
		local segment = ui.segments[order]
		if state.order >= 0 and segment then
			segment.t, segment.heard, segment.striking = 0, 0, true
		end
		state.order = order
	end
	local lastCall = view.roundEndsAt - now <= FINALE.LastCallAt
	local seconds = waveSeconds(order)
	local share = if seconds > 0
		then math.clamp(1 - math.max(view.waveEndsAt - now, 0) / seconds, 0, 1)
		else 1
	for index, segment in ui.segments do
		local lit = 1
		if segment.striking then
			segment.t += dt
			local done
			lit, done = UiMotion.strikeAt(segment.t, FEEL.StrikeFast)
			segment.heard = UiMotion.strikeTicks(segment.t, FEEL.StrikeFast, CUE.TubeStrike, segment.heard)
			segment.striking = not done
		end
		local fill, fillColor, edge, edgeAlpha = 0, COLOR.Accent, COLOR.Border, 0
		if index < order then
			fill, fillColor, edgeAlpha = 1, COLOR.AccentBright, 1
		elseif index == order then
			fill = share
			fillColor = if lastCall then COLOR.Danger else COLOR.Accent
			edge = if lit >= 1 then fillColor else COLOR.Border:Lerp(fillColor, lit)
		end
		put(segment.edge, "Color", edge)
		put(segment.edge, "Transparency", edgeAlpha)
		put(segment.fill, "Visible", fill > 0)
		if fill > 0 then
			put(segment.fill, "Size", UDim2.fromScale(fill, 1))
			put(segment.fill, "BackgroundColor3", fillColor)
			put(segment.fill, "BackgroundTransparency", 1 - lit)
		end
	end
end

local function pushStamp(text: string, color: Color3, cue: any?)
	if not state.shown or text == "" then
		return
	end
	if #stamps >= CARD.StampQueue then
		table.remove(stamps, 1)
	end
	table.insert(stamps, { text = text, color = color, cue = cue })
end

local function stepStamp(dt: number)
	local current = state.stamp
	if current and state.clock >= current.endsAt then
		state.stamp = nil
		current = nil
	end
	local label = ui.stamp
	if not current and #stamps > 0 then
		current = table.remove(stamps, 1)
		current.endsAt = state.clock + HUD.StampSeconds
		state.stamp = current
		label.Text = current.text
		label.TextColor3 = current.color
		label.TextTransparency = 0
		ui.punch:kick(CARD.StampPeak, CARD.StampKick)
		if current.cue then
			UiSound.play(current.cue)
		end
	end
	if current then
		local left = current.endsAt - state.clock
		put(label, "TextTransparency", if left < CARD.StampFade then 1 - left / CARD.StampFade else 0)
	end
	put(label, "Visible", current ~= nil)
	ui.punch:step(dt)
end

local function paintRows(now: number, dt: number)
	local phase = view.phase
	local compact = state.compact

	--[[ Row A. On a phone the title shows only in the finale, or with no towers
	     to count (F9). No clock in the finale, on either: the wave box's is
	     the one. ]]
	local title = view.title
	put(ui.title, "Visible", title ~= nil and (not compact or phase == "Finale" or view.total <= 0))
	if title then
		put(ui.title, "Text", title)
	end
	local count = if phase == "Unlocked" and not compact then nil else view.count
	put(ui.count, "Visible", count ~= nil)
	if count then
		put(ui.count, "Text", count)
	end

	-- Row B: the target's progress once it has started (not on a phone), or the finale's segments.
	local fill: number? = nil
	if not compact and (phase == "Prep" or phase == "Towers") then
		local target = view.towers[view.target]
		if target and target.progress > 0 then
			fill = target.progress
		end
	end
	put(ui.bar, "Visible", fill ~= nil)
	if fill then
		put(ui.fill, "Size", UDim2.fromScale(fill, 1))
	end
	put(ui.finale, "Visible", phase == "Finale")
	if phase == "Finale" then
		paintFinale(now, dt)
	else
		state.order = 0
	end

	--[[ Row C: a stamp over everything, else the readout in a ring, else the
	     step line. On a phone it takes the one row from the route, and only
	     for a stamp, the readout or an urgent step. ]]
	local stamped = state.stamp ~= nil
	local inRing = state.ring ~= nil
	local text, color, font = "", COLOR.TextSecondary, FONT.Body
	local takesRow = inRing
	if inRing then
		text, color, font = state.readout, state.readoutColor, FONT.Heading
	elseif not compact or view.urgent then
		text, color, font = view.hint, view.hintColor, view.hintFont
		takesRow = view.urgent
	end
	local showLine = not stamped and text ~= ""
	put(ui.hint, "Visible", showLine)
	if showLine then
		put(ui.hint, "Text", text)
		put(ui.hint, "TextColor3", color)
		put(ui.hint, "Font", font)
	end
	put(ui.row, "Visible", not compact or not (stamped or (showLine and takesRow)))
end

--[[ Off the countdown. WaveController's centre countdown, the prep's and
     every breather's, stands at the focal point, 0.3 of the screen down.
     The prep and the breathers come before POWER ON, so the wave block is
     its label alone and the card sits 66 reference pixels higher than it
     will in the finale. On a phone under about 410 pixels tall (546
     reference pixels) the countdown's caption is printed over the card's
     one row; in a window under about 480 (643 reference pixels, 666 for a
     tense second) it reaches the card's lower rows; above that it clears
     the card, until a boss bar or the spectate card above pushes the card
     down onto it (under about 600). So while the countdown's ink
     (getCountdownInk) crosses the card,
     the card steps aside, CARD.CoverIn after it first does, and comes back
     CARD.CoverOut after it last did. Not while the card has something to
     say this moment, a stamp or the readout of a ring this player is
     working in (one that is not lit: LIT — YOUR CHECKPOINT is where a team
     stands through a breather, and says nothing the countdown has to wait
     for): that is the card speaking, at once, and the countdown will still
     be there when it has finished. The countdown is measured at the size
     each second's punch kicks it to, and the card where it stands, hidden
     or not: a card on the edge stays as it is through every tick rather
     than blinking with each one. ]]
local function stepCover(dt: number)
	local covered = false
	local ring = state.ring
	local working = ring ~= nil and ring.Parent ~= nil and ring:GetAttribute(TA.State) ~= "Lit"
	if state.stamp == nil and not working then
		local wave = Registry.find("WaveController")
		if wave and typeof(wave.getCountdownInk) == "function" then
			local ok, left, top, right, bottom = pcall(wave.getCountdownInk, wave)
			local card = ui.card
			local layer = card.Parent
			if ok and typeof(left) == "number" and layer and layer:IsA("GuiObject") then
				--[[ Where the card stands, in the same terms (reference pixels
				     from the middle of the screen), worked out from its own
				     Position and Size on the scaled layer (the size applyLayout
				     gives it, the place TopStack leaves it) rather than read off
				     AbsolutePosition, which need not follow a card that is
				     hidden. ]]
				local extent = layer.AbsoluteSize / ScaleLayer.getFactor()
				local size = Vector2.new(card.Size.X.Offset, card.Size.Y.Offset)
				local corner = Vector2.new(
					card.Position.X.Scale * extent.X + card.Position.X.Offset - card.AnchorPoint.X * size.X,
					card.Position.Y.Scale * extent.Y + card.Position.Y.Offset - card.AnchorPoint.Y * size.Y
				) - extent / 2
				covered = corner.X + size.X > left
					and corner.X < right
					and corner.Y + size.Y > top
					and corner.Y < bottom
			end
		end
	end
	--[[ Just come on screen: the countdown it came on with may be a frame
	     behind it (WaveController steps on its own RenderStepped, in no set
	     order with this one), so for CARD.CoverIn it takes the answer at once. ]]
	local since = state.coverSince or state.clock
	state.coverSince = since
	if state.clock - since < CARD.CoverIn or state.stamp ~= nil or working then
		state.coverHidden = covered
		state.coverWait = 0
	elseif covered ~= state.coverHidden then
		state.coverWait += dt
		if state.coverWait >= (if covered then CARD.CoverIn else CARD.CoverOut) then
			state.coverHidden = covered
			state.coverWait = 0
		end
	else
		state.coverWait = 0
	end
	put(ui.card, "Visible", not state.coverHidden)
end

local function stepCard(dt: number)
	state.clock += dt
	local wanted = cardWanted()

	--[[ The ring is followed whether or not the card is up, so stepping into
	     one under a menu is not chimed when the menu closes. ]]
	local ring = if next(towers) ~= nil then ringAt() else nil
	local entered = ring ~= state.ring
	if entered then
		state.ring = ring
		if ring and wanted and state.clock - state.chimedAt >= CARD.ChimeGap then
			state.chimedAt = state.clock
			UiSound.play(CUE.InLight)
		end
	end

	if not wanted then
		if state.shown then
			setShown(false)
		end
		return
	end
	-- Asked only while the card is wanted: every other mode pays one attribute read a frame here.
	local compact = Stage.isCompact()
	if compact ~= state.compact then
		applyLayout(compact)
	end
	if not state.shown then
		setShown(true)
	end

	local refreshed = false
	if state.dirty or state.clock >= state.refreshAt then
		state.dirty = false
		state.refreshAt = state.clock + HUD.Refresh
		refreshView()
		refreshed = true
	end
	if ring and (refreshed or entered) then
		state.readout, state.readoutColor = readoutFor(ring)
	end

	local reduced = UiMotion.isReduced()
	local litBefore = false
	for order = 1, MAX_PIPS do
		local pip = ui.pips[order]
		local drawn = order <= view.total
		put(pip.frame, "Visible", drawn)
		if drawn then
			-- A tower the total counts that has not replicated yet is drawn locked.
			local info = view.towers[order] or { index = order, state = "Locked", progress = 0, threat = 0 }
			local lit = info.state == "Lit"
			paintPip(pip, info, reduced, litBefore and lit)
			litBefore = lit
		end
	end
	local now = Workspace:GetServerTimeNow()
	paintMast(now, reduced)
	stepStamp(dt)
	paintRows(now, dt)
	stepCover(dt)
end

-- ── the world: the red lights ───────────────────────────────────────────────

--[[ The lens rule (Campaign/Finale's lensOf, the cutscene preview's
     lightRedLights): the visible Neon or Glass parts of the light, else its
     one largest visible part. A housing, a cage or an invisible helper stays
     as the server has it. `cap` keeps the largest that many. Nothing this
     file writes makes a lens invisible or a housing a lens, so the answer is
     the same before standby, through it and once powered. ]]
local function lensOf(light: Instance, cap: number?): { BasePart }
	local parts = {}
	if light:IsA("BasePart") then
		table.insert(parts, light)
	end
	for _, descendant in light:GetDescendants() do
		if descendant:IsA("BasePart") then
			table.insert(parts, descendant)
		end
	end
	local lens, largest = {}, nil
	for _, part in parts do
		if part.Transparency < LENS.Invisible then
			if part.Material == Enum.Material.Neon or part.Material == Enum.Material.Glass then
				table.insert(lens, part)
			end
			if not largest or volumeOf(part) > volumeOf(largest) then
				largest = part
			end
		end
	end
	if #lens == 0 and largest then
		lens = { largest }
	end
	if cap and #lens > cap then
		table.sort(lens, function(a, b)
			return volumeOf(a) > volumeOf(b)
		end)
		for index = #lens, cap + 1, -1 do
			table.remove(lens, index)
		end
	end
	return lens
end

--[[ One lens to `value`, locally. Before it, the server's value is brought
     up to date: what the part held when first touched, and afterwards any
     value moved by something other than this file's last write. ]]
local function writeLens(part: BasePart, value: number)
	local current = part.Transparency
	local mine = lensWritten[part]
	if mine == nil or math.abs(current - mine) > LENS.Epsilon then
		lensShadow[part] = current
	end
	if math.abs(current - value) > LENS.Epsilon then
		part.Transparency = value
	end
	lensWritten[part] = value
end

--[[ The lens back to the server's value, if it still holds this file's last
     write. If the server has written it since (its restore, a new look),
     what it shows is already the server's and is left alone. ]]
local function restoreLens(part: BasePart)
	local mine, shadow = lensWritten[part], lensShadow[part]
	lensWritten[part] = nil
	lensShadow[part] = nil
	if mine == nil or shadow == nil or part.Parent == nil then
		return
	end
	if math.abs(part.Transparency - mine) <= LENS.Epsilon then
		part.Transparency = shadow
	end
end

local function restoreLight(record: any)
	if record.parts then
		for _, part in record.parts do
			restoreLens(part)
		end
		record.parts = nil
	end
	local glow = record.glow
	record.glow = nil
	if glow and glow.Parent then
		put(glow, "Brightness", FINALE.RedBrightness)
	end
end

-- Every lens back: the lights still tagged, and any a light left behind as it went.
local function restoreAllLenses()
	for _, record in redLights do
		restoreLight(record)
	end
	local left = {}
	for part in lensWritten do
		table.insert(left, part)
	end
	for _, part in left do
		restoreLens(part)
	end
end

local function partsGone(parts: { BasePart }): boolean
	for _, part in parts do
		if part.Parent == nil then
			return true
		end
	end
	return false
end

local function stepRedLights(now: number)
	local powered = Workspace:GetAttribute(GA.CampaignPowered) == true
	local standby = not powered and Workspace:GetAttribute(GA.CampaignState) == "Unlocked"
	if next(redLights) == nil or not (powered or standby) then
		-- Campaign went neutral: every lens this file touched gets the server's look back.
		if next(lensWritten) ~= nil then
			restoreAllLenses()
		end
		return
	end
	--[[ A cutscene preview on standby lights and pulses the lights itself
	     (CutsceneController, §16.7), and puts them back as it found them, so
	     this waits for it. Once powered the preview leaves them to this, and
	     the real escape films this pulse. ]]
	if not powered and cutsceneRunning() then
		return
	end

	local v = 1
	if not UiMotion.isReduced() then
		if powered then
			v = pulse(now, FINALE.PulsePeriod, FINALE.PulseOn, FINALE.PulseFloor)
		else
			v = pulse(now, FINALE.StandbyPeriod, FINALE.StandbyOn, FINALE.StandbyFloor)
		end
	end
	local value = if powered
		then (1 - v) * LENS.PoweredSpan
		else FINALE.StandbyTransparency + (1 - v) * LENS.StandbySpan
	value = math.floor(value / LENS.Quantum + 0.5) * LENS.Quantum + LENS.Offset

	local handheld = Device.isHandheld()
	local eye = cameraPosition()
	for light, record in redLights do
		if state.world >= record.nextAt then
			if not record.parts or record.handheld ~= handheld or partsGone(record.parts) then
				if record.parts then
					for _, part in record.parts do
						restoreLens(part)
					end
				end
				record.parts = lensOf(light, if handheld then LENS.Cap else nil)
				record.handheld = handheld
			end
			local anchor = record.parts[1]
			local near = eye == nil or anchor == nil or (anchor.Position - eye).Magnitude <= LENS.Near
			record.nextAt = state.world + (if near then LENS.NearStep else LENS.FarStep)
			for _, part in record.parts do
				writeLens(part, value)
			end
			if powered then
				local glow = record.glow
				if not glow or glow.Parent == nil then
					local found = light:FindFirstChild(LENS.Glow, true)
					glow = if found and found:IsA("Light") then found else nil
					record.glow = glow
				end
				if glow then
					put(glow, "Brightness", FINALE.RedBrightness * v)
				end
			end
		end
	end
end

-- ── the world: the strobes ──────────────────────────────────────────────────

-- A strobe glowing in `color` at `transparency`, or as it was built when either is nil.
local function paintStrobe(part: BasePart, record: any, color: Color3?, transparency: number?)
	if color and transparency then
		put(part, "Material", Enum.Material.Neon)
		put(part, "Color", color)
		put(part, "Transparency", transparency)
	else
		put(part, "Material", record.material)
		put(part, "Color", record.color)
		put(part, "Transparency", record.transparency)
	end
end

local function stepStrobes(now: number)
	local target = math.floor(tonumber(Workspace:GetAttribute(GA.CampaignTarget)) or 0)
	local reduced = UiMotion.isReduced()
	local eye = cameraPosition()
	for part, record in strobes do
		if part.Parent and state.world >= record.nextAt then
			local near = eye == nil or (part.Position - eye).Magnitude <= LENS.Near
			record.nextAt = state.world + (if near then LENS.NearStep else STROBE.FarStep)
			local tower = record.tower or towerOf(part)
			record.tower = tower
			local towerState = if tower then tower:GetAttribute(TA.State) else nil
			if towerState == "Blown" and record.lastState ~= "Blown" then
				record.blownAt = state.world
			end
			record.lastState = towerState

			local color, transparency = nil, nil
			if towerState == "Blown" and state.world - record.blownAt < STROBE.Blown then
				local on = reduced or ((state.world - record.blownAt) * STROBE.RedFlashes) % 1 < 0.5
				color, transparency = FINALE.RedColor, if on then 0 else nil
			elseif towerState == "Lit" then
				color, transparency = STROBE.Amber, STROBE.Steady
			elseif towerState == "Kindling" then
				local on = reduced or (now * STROBE.Fast) % 1 < 0.5
				color, transparency = STROBE.Amber, if on then 0 else nil
			elseif
				(towerState == "Dark" or towerState == "Sealed")
				and tower
				and tower:GetAttribute(TA.Index) == target
			then
				-- "Come here": the target breathes, slowly, its puzzle first or not.
				local breath = 0.5 + 0.5 * math.sin(now * math.pi * 2 / STROBE.Breath)
				color = STROBE.Amber
				transparency = if reduced
					then STROBE.Steady
					else STROBE.Dim - (STROBE.Dim - STROBE.Steady) * breath
			end
			paintStrobe(part, record, color, transparency)
		end
	end
end

-- ── the world: the kindling flicker ─────────────────────────────────────────

--[[ A lamp's flicker over. Once the tower is lit, Material and Color are the
     server's own (it just wrote them, Neon and its warm white), so only
     Transparency, which the server never writes on a lamp, goes back. ]]
local function endFlicker(lamp: BasePart, nowLit: boolean)
	local record = flickers[lamp]
	flickers[lamp] = nil
	if not record or lamp.Parent == nil then
		return
	end
	if not nowLit then
		put(lamp, "Material", record.material)
		put(lamp, "Color", record.color)
	end
	put(lamp, "Transparency", record.transparency)
end

local function endAllFlicker()
	local lit = {}
	for lamp in flickers do
		local tower = lamps[lamp]
		lit[lamp] = tower ~= nil and tower ~= false and tower:GetAttribute(TA.State) == "Lit"
	end
	for lamp, nowLit in lit do
		endFlicker(lamp, nowLit)
	end
end

local function stepFlicker(now: number)
	if state.world < state.flickerAt then
		return
	end
	state.flickerAt = state.world + FLICKER.Step
	local reduced = UiMotion.isReduced()
	local eye = cameraPosition()
	for lamp, known in lamps do
		local tower = if known then known else towerOf(lamp)
		lamps[lamp] = tower or false
		local towerState = if tower then tower:GetAttribute(TA.State) else nil
		local kindling = not reduced
			and towerState == "Kindling"
			and lamp.Parent ~= nil
			and eye ~= nil
			and (lamp.Position - eye).Magnitude <= FLICKER.Range
		if kindling and tower then
			local record = flickers[lamp]
			if not record then
				state.flickerSeed += 1
				record = {
					material = lamp.Material,
					color = lamp.Color,
					transparency = lamp.Transparency,
					seed = state.flickerSeed * 7.31,
				}
				flickers[lamp] = record
			end
			local progress = math.clamp(tonumber(tower:GetAttribute(TA.Progress)) or 0, 0, 1)
			local noise = math.noise(now * FLICKER.Speed, record.seed, 0.37)
			if noise > FLICKER.Gate - FLICKER.Growth * progress then
				put(lamp, "Material", Enum.Material.Neon)
				put(lamp, "Color", LAMP_WARM)
				put(lamp, "Transparency", FLICKER.Dim - FLICKER.Gain * progress)
			else
				put(lamp, "Material", record.material)
				put(lamp, "Color", record.color)
				put(lamp, "Transparency", record.transparency)
			end
		elseif flickers[lamp] then
			endFlicker(lamp, towerState == "Lit")
		end
	end
end

-- ── the world: phone light culling ──────────────────────────────────────────

-- Every light this switched off goes back on, if its tower is still lit (the server has it on).
local function uncullAll()
	for light, tower in culled do
		if light.Parent and tower.Parent and tower:GetAttribute(TA.State) == "Lit" then
			light.Enabled = true
		end
	end
	table.clear(culled)
end

local function stepCulling()
	if not Device.isHandheld() then
		if next(culled) ~= nil then
			uncullAll()
		end
		return
	end
	local eye = cameraPosition()
	local lit = {}
	for model in towers do
		if model.Parent and model:GetAttribute(TA.State) == "Lit" then
			local distance = if eye then (model:GetPivot().Position - eye).Magnitude else 0
			table.insert(lit, { model = model, distance = distance })
		end
	end
	table.sort(lit, function(a, b)
		return a.distance < b.distance
	end)
	for rank, entry in lit do
		local keep = rank <= TOWERS.MobileLitLights and entry.distance <= TOWERS.LightCullDistance
		for _, descendant in entry.model:GetDescendants() do
			if descendant:IsA("Light") then
				if keep then
					if culled[descendant] then
						culled[descendant] = nil
						descendant.Enabled = true
					end
				elseif descendant.Enabled then
					descendant.Enabled = false
					culled[descendant] = entry.model
				end
			end
		end
	end
	-- A tower no longer lit has its lights off on the server too: nothing of it is this file's any more.
	for light, tower in culled do
		if light.Parent == nil or tower.Parent == nil or tower:GetAttribute(TA.State) ~= "Lit" then
			culled[light] = nil
		end
	end
end

-- ── the world: the power line ───────────────────────────────────────────────

--[[ Where a tower's beam rises from: the Crown attachment on its ring holder,
     FL Light Tower n Ring, beside it in Workspace.FL_Campaign.Towers; else the
     top of the model. ]]
local function crownOf(model: Model): Vector3
	local folder = model.Parent
	local holder = folder and folder:FindFirstChild(model.Name .. " Ring")
	local crown = holder and holder:FindFirstChild("Crown")
	if crown and crown:IsA("Attachment") then
		return crown.WorldPosition
	end
	local box, size = model:GetBoundingBox()
	return box.Position + Vector3.yAxis * (size.Y / 2)
end

local function anchorPart(name: string, position: Vector3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = Vector3.new(0.2, 0.2, 0.2)
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.CFrame = CFrame.new(position)
	return part
end

--[[ The line's transparency along its length at `age`: LINE.Bands bands of
     light running from the tower (0) to the mast (1) over a dim line, the
     whole of it faded by `envelope`. Steady, with no bands, under Reduce
     Motion. ]]
local function lineSequence(age: number, envelope: number, steady: boolean): NumberSequence
	local base = 1 - envelope * (1 - (if steady then LINE.Steady else LINE.Base))
	if steady then
		return NumberSequence.new(base)
	end
	local peak = 1 - envelope
	local centres = {}
	for band = 0, LINE.Bands - 1 do
		table.insert(centres, (age * LINE.Speed + band / LINE.Bands) % 1)
	end
	local times = { 0, 1 }
	for _, centre in centres do
		for _, at in { centre - LINE.Band, centre, centre + LINE.Band } do
			if at > 0 and at < 1 then
				table.insert(times, at)
			end
		end
	end
	table.sort(times)
	local keypoints = {}
	local last = -1
	-- Strictly rising, 0 first and 1 last, as a NumberSequence must be; a time crowding another is dropped.
	for _, at in times do
		if at - last >= 1e-3 and (at == 1 or at <= 1 - 2e-3) then
			last = at
			local strength = 0
			for _, centre in centres do
				local reach = math.abs(at - centre)
				if reach < LINE.Band then
					strength = math.max(strength, 1 - reach / LINE.Band)
				end
			end
			table.insert(keypoints, NumberSequenceKeypoint.new(at, base + (peak - base) * strength))
		end
	end
	return NumberSequence.new(keypoints)
end

local function stopPowerLine()
	local current = state.line
	state.line = nil
	if current then
		for _, part in current.parts do
			part:Destroy()
		end
	end
end

--[[ §16.8: power flows from the last tower to the mast. The last tower is the
     highest-numbered (the one that just lit: each unlocks only once the one
     before it has); the mast end is the POWER ON target, FL_CampaignMast,
     or the beat's own position until it arrives. None with no tower (F9),
     and none where the signal tower is the mast (F8). ]]
local function startPowerLine(fallback: Vector3?)
	stopPowerLine()
	local last, lastIndex = nil, 0
	for model in towers do
		local index = if model.Parent then tonumber(model:GetAttribute(TA.Index)) or 0 else 0
		if index > lastIndex then
			last, lastIndex = model, index
		end
	end
	local mast = Workspace:GetAttribute(GA.CampaignMast)
	local finish = if typeof(mast) == "Vector3" then mast else fallback
	local camera = Workspace.CurrentCamera
	if not last or typeof(finish) ~= "Vector3" or not camera then
		return
	end
	local start = crownOf(last)
	if (finish - start).Magnitude < LINE.Min then
		return
	end

	local from = anchorPart("FL_PowerLineFrom", start)
	local to = anchorPart("FL_PowerLineTo", finish)
	local a0 = Instance.new("Attachment")
	a0.Parent = from
	local a1 = Instance.new("Attachment")
	a1.Parent = to
	local beam = Instance.new("Beam")
	beam.Name = "PowerLine"
	beam.Attachment0 = a0
	beam.Attachment1 = a1
	beam.FaceCamera = true
	beam.Segments = LINE.Segments
	beam.Width0 = LINE.Width
	beam.Width1 = LINE.Width
	beam.LightEmission = 1
	beam.LightInfluence = 0
	beam.Color = ColorSequence.new(LAMP_WARM, FINALE.RedColor)
	beam.Transparency = NumberSequence.new(1)
	beam.Parent = from
	from.Parent = camera
	to.Parent = camera
	state.line = { parts = { from, to }, beam = beam, startedAt = state.world }
end

local function stepPowerLine()
	local current = state.line
	if not current then
		return
	end
	local age = state.world - current.startedAt
	if
		age >= FINALE.PowerFlowSeconds
		or current.beam.Parent == nil
		or Attributes.get(Workspace, GA.CampaignState, "") == ""
	then
		stopPowerLine()
		return
	end
	local envelope =
		math.clamp(math.min(age / LINE.FadeIn, (FINALE.PowerFlowSeconds - age) / LINE.FadeOut), 0, 1)
	current.beam.Transparency = lineSequence(age, envelope, UiMotion.isReduced())
end

-- ── the world: every frame ──────────────────────────────────────────────────

local function stepWorld(dt: number)
	state.world += dt
	local now = Workspace:GetServerTimeNow()
	if next(redLights) ~= nil or next(lensWritten) ~= nil then
		stepRedLights(now)
	end
	if next(strobes) ~= nil then
		stepStrobes(now)
	end
	if next(lamps) ~= nil then
		stepFlicker(now)
	end
	if state.world >= state.cullAt then
		state.cullAt = state.world + CULL_EVERY
		stepCulling()
	end
	if state.line then
		stepPowerLine()
	end
end

-- ── the beats ───────────────────────────────────────────────────────────────

--[[ A moment of the round (Remotes.CampaignBeat). The state it changed is in
     the attributes, so this only stamps it on the card, and starts the power
     line, which is a moment too. TowerUnlocked, TowerKindled and TowerThreat
     earn no stamp: the pips already say them. TowerReady is a tower's puzzle
     solved, its ring taking workers from now on. FuseDropped goes up with no
     cue: most drops are a carrier going down, which has one of its own. ]]
local function onBeat(payload: any)
	if typeof(payload) ~= "table" then
		return
	end
	state.dirty = true
	local kind = payload.kind
	local index = math.floor(tonumber(payload.index) or 0)
	if (kind == "TowerLit" or kind == "TowerRelit") and index > 0 then
		pushStamp(string.format(COPY.StampLit, index), COLOR.AccentBright, CUE.Stamp)
	elseif kind == "TowerBlown" and index > 0 then
		pushStamp(string.format(COPY.StampLost, index), COLOR.Danger, CUE.TeammateDown)
	elseif kind == "TowerReady" and index > 0 then
		pushStamp(string.format(COPY.StampReady, index), COLOR.AccentBright, CUE.Stamp)
	elseif kind == "FuseDropped" then
		pushStamp(COPY.StampFuseDropped, COLOR.Warning, nil)
	elseif kind == "FinaleUnlocked" then
		startPowerLine(if typeof(payload.position) == "Vector3" then payload.position else nil)
		pushStamp(if isSignal() then COPY.HudSignal else COPY.StampPower, COLOR.AccentBright, nil)
	elseif kind == "PowerOn" then
		pushStamp(if isSignal() then COPY.StampSignal else COPY.StampLive, FINALE.RedColor, CUE.Saved)
	elseif kind == "ChopperClose" then
		pushStamp(COPY.StampChopper, COLOR.TextPrimary, nil)
	end
end

local function markDirty()
	state.dirty = true
end

local function watchTag(tag: string, added: (Instance) -> (), removed: (Instance) -> ())
	trove:connect(CollectionService:GetInstanceAddedSignal(tag), added)
	trove:connect(CollectionService:GetInstanceRemovedSignal(tag), removed)
	for _, instance in CollectionService:GetTagged(tag) do
		added(instance)
	end
end

-- ── public ──────────────────────────────────────────────────────────────────

--[[ The card hides under a cinematic, like the rest of the HUD
     (OverlayController pushes this, for its cards and the escape cutscene).
     The world effects keep running: the cutscene films the pulse. ]]
function CampaignController:setCinematic(value: boolean)
	state.cinematic = value == true
end

-- Hidden while something that owns the screen says so. The world effects carry on here too.
function CampaignController:setVisible(value: boolean)
	state.visible = value ~= false
end

-- The light tower the card is pointing the team at (FL_CampaignTarget), or nil.
function CampaignController:getTarget(): Model?
	local target = math.floor(tonumber(Workspace:GetAttribute(GA.CampaignTarget)) or 0)
	if target <= 0 then
		return nil
	end
	for model in towers do
		if model.Parent and model:GetAttribute(TA.Index) == target then
			return model
		end
	end
	return nil
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

function CampaignController:init()
	build()
	applyLayout(false)
end

function CampaignController:start()
	trove:connect(Remotes.Event.CampaignBeat.OnClientEvent, onBeat)
	--[[ The card's attributes refresh it at once; each tower's own are read on
	     the HUD.Refresh tick, which is all a pip or a readout needs. ]]
	for _, name in
		{
			GA.Mode,
			GA.RoundState,
			GA.WaveIndex,
			GA.RoundEndsAt,
			GA.WaveEndsAt,
			GA.CampaignState,
			GA.CampaignTowersEver,
			GA.CampaignTowersTotal,
			GA.CampaignTarget,
			GA.CampaignMastLabel,
			GA.CampaignPowered,
		}
	do
		trove:connect(Workspace:GetAttributeChangedSignal(name), markDirty)
	end

	-- What the tags say, as it comes and goes.
	watchTag(Attributes.LightTowerTag, function(instance: Instance)
		if instance:IsA("Model") then
			towers[instance] = true
			state.dirty = true
		end
	end, function(instance: Instance)
		towers[instance :: any] = nil
		state.dirty = true
	end)
	--[[ A lamp leaving with its tower takes its flicker with it: there is
	     nothing left to put back. ]]
	watchTag(Attributes.TowerLampTag, function(instance: Instance)
		if instance:IsA("BasePart") and lamps[instance] == nil then
			lamps[instance] = false
		end
	end, function(instance: Instance)
		lamps[instance :: any] = nil
		flickers[instance :: any] = nil
	end)
	--[[ A strobe's look as it was built: the server never writes a strobe,
	     so this is what it is put back to. ]]
	watchTag(Attributes.TowerStrobeTag, function(instance: Instance)
		if instance:IsA("BasePart") and not strobes[instance] then
			strobes[instance] = {
				tower = nil,
				material = instance.Material,
				color = instance.Color,
				transparency = instance.Transparency,
				lastState = nil,
				blownAt = -math.huge,
				nextAt = 0,
			}
		end
	end, function(instance: Instance)
		strobes[instance :: any] = nil
	end)
	-- A light losing its tag (or the world) gets the server's look back at once.
	watchTag(Attributes.CampaignRedLightTag, function(instance: Instance)
		if (instance:IsA("Model") or instance:IsA("BasePart")) and not redLights[instance] then
			redLights[instance] = { parts = nil, handheld = false, nextAt = 0, glow = nil }
		end
	end, function(instance: Instance)
		local record = redLights[instance]
		redLights[instance] = nil
		if record then
			restoreLight(record)
		end
	end)

	trove:add(TopStack.onChanged(place))
	trove:connect(RunService.RenderStepped, stepCard)
	trove:connect(RunService.Heartbeat, stepWorld)
end

-- A player joining mid-round reads the whole card off the attributes on the way in.
function CampaignController:onInitialState(_payload: any)
	state.dirty = true
end

function CampaignController:destroy()
	restoreAllLenses()
	endAllFlicker()
	for part, record in strobes do
		if part.Parent then
			paintStrobe(part, record, nil, nil)
		end
	end
	uncullAll()
	stopPowerLine()
	if state.shown then
		TopStack.set("Campaign", 0)
	end
	trove:destroy()
end

Registry.register("CampaignController", CampaignController)

return CampaignController
