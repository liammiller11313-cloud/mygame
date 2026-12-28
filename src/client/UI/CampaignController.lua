--!nonstrict
--[[
	CampaignController — the Campaign card, and Campaign's world effects on
	this screen.

	── THE CARD ────────────────────────────────────────────────────────────────
	The one place that always says what to do next, and where. TopStack's
	"Campaign" slot, in the place of the objective line, which steps aside for
	as long as the card is up: two lines about one job were two sets of words. It
	claims its height while it is up and nothing while it is not, so every other
	mode's strip is the one it always was.

	It is up only in a Campaign round (FL_Mode) that is starting or running
	(FL_RoundState), while Campaign itself is in Prep, Towers, Unlocked or
	Finale (FL_CampaignState), while the HUD is (HudController:isVisible, which
	answers for the menus and the cinematic cards alike), and while nobody has
	told it to hide (setCinematic, setVisible). Never in Classic, in Versus, in
	the lobby, under a menu or a card, or through the escape cutscene.

	  the sentence  an arrow that turns toward it, what to do, and how far it
	                is: GO TO LIGHT TOWER 1  68m. In a light tower's circle how
	                much of it is lit instead, and a dot for everybody in it out
	                of the crew there could be.
	  under it      where it is, or why: IT'S IN THE ORANGE CIRCLE. In red
	                while a lit tower is being put out.
	  the route     LIGHT TOWERS, a numbered pip per tower with a road between
	                two that lights once both ends are lit, the radio mast's
	                diamond last, and 1/3.
	  the foot      how much of the circle is lit; and through the finale a
	                segment per finale wave, as long as that wave runs: done ones
	                lit, the one under way filling (red in the last call,
	                Finale.LastCallAt), the rest empty, each striking on as its
	                wave starts. No clock: the wave box's is the finale's one
	                clock.

	The first two are UI/CampaignGuide's answer word for word, and the sign over
	the thing, its outline and the tips are handed the same one. Nothing in here
	decides what comes next.

	On a phone (Stage.isCompact) the route stands at the head of the second line
	and the card is those two lines. Whatever does not fit the strip is set
	smaller, and then the route gives way to the words. With a boss bar over it and
	an event or a warning under it there is not room for both lines, and it is the
	sentence alone.

	A pip says its tower's number: grey (no power yet); the number and an
	outline breathing amber (the one to light next); amber rising behind it
	(being lit); a red outline pulsing over a stalled fill (BLOCKED: enough of
	the horde in the ring to stop it); warm all over (lit); flashing red (a boss
	or a crowd is putting it out); a red X (just went out); a red outline and
	number (out, ready to relight). A number over a fill is drawn in the dark
	Background, so it reads on amber.

	The round's moments (Remotes.CampaignBeat) are STAMPS in the sentence's
	place — LIGHT TOWER 1 LIT, 2 TO GO, LIGHT TOWER 1 WENT OUT, THE FUSE IS DOWN,
	THE RADIO MAST HAS POWER — HUD.StampSeconds each, one after another. The line
	under a stamp is the next thing to do, so that is never off the card. A stamp
	waits for a wave's card to be out of the way, HUD.StampWait at most, and is
	thrown away if what it says stopped being true meanwhile.

	NOTHING COVERS IT. It is drawn over the wave's card, whose slab crosses the
	strip on a phone, and stands under a boss's card for the second and a half
	one is up (MarqueeController:getFoot). When RADIO reminds a team that is
	getting nowhere (the beat Nudge), the card swells twice, and the sign with it.

	The prep's and the breathers' centre countdown stands under this card, not
	over it, on every screen: it is placed from where the strip ends
	(TopStack.bottom, WaveController's placeCallout). So the route and the count
	are up through the whole of a breather, which is when a team looks at them.

	── WHAT IT READS ───────────────────────────────────────────────────────────
	What the server publishes and nothing else: the FL_Campaign* attributes on
	Workspace, each tower's own (Attributes.LightTower), the tags, and the beats
	for the stamps and the power line. TowerThreat's `name` is the boss's, not a
	player's, and nothing here prints it. The state is all attributes, so a
	player who joins late reads it all on their first refresh.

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
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local AudioConfig = require(Shared.Config.AudioConfig)
local CampaignConfig = require(Shared.Config.CampaignConfig)
local EconomyConfig = require(Shared.Config.EconomyConfig)
local Device = require(Shared.Util.Device)
local Enums = require(Shared.Enums)
local GameModeConfig = require(Shared.Config.GameModeConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Trove = require(Shared.Util.Trove)
local UITheme = require(Shared.Config.UITheme)

local Arrow = require(script.Parent.Arrow)
local CampaignGuide = require(script.Parent.CampaignGuide)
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
local SHAPE = UITheme.Shape
local TEXT = UITheme.TextSize

local GA = Attributes.Game
local TA = Attributes.LightTower
local COPY = CampaignConfig.Copy
local FINALE = CampaignConfig.Finale
local HUD = CampaignConfig.Hud
local TOWERS = CampaignConfig.Towers
local CUE = AudioConfig.UI

local CAMPAIGN = GameModeConfig.Modes.Campaign
local ROUND = Enums.RoundState

-- ── the card's numbers ──────────────────────────────────────────────────────

local CARD = table.freeze({
	--[[ Its rows from the top and the type they are set in, on a full screen and
	     on a phone, whose route stands at the head of the second. A phone draws
	     all of this at 0.75, so 24 there is 18 real pixels and 15 is 11. Brief is a
	     phone's with only the sentence. ]]
	Full = table.freeze({ top = 6, say = 31, saySize = 28, sub = 20, subSize = 16, row = 24, foot = 11 }),
	Phone = table.freeze({ top = 3, say = 28, saySize = 24, sub = 19, subSize = 15, row = 0, foot = 10 }),
	Brief = table.freeze({ top = 3, say = 26, saySize = 24, sub = 0, subSize = 15, row = 0, foot = 3 }),
	--[[ As wide as its longer line, between these two. Most is what the objective
	     line may take, whose place this has; on a phone it is what the strip has
	     between the cards (TouchLayout.stripRoom) and between Roblox's own buttons,
	     if either is less. ]]
	Least = 300,
	LeastPhone = 240,
	Most = 560,
	Side = 16, -- from either end to the words, and to the bar at the foot
	Clear = 12, -- from Roblox's buttons
	Step = 8, -- its width goes in steps of this, so a changing figure never moves it
	--[[ No line is set smaller than this to make it fit. How far gives way before
	     the sentence is cut into, and the route before the second line is smaller
	     than anything else a phone has to be read at. ]]
	SayLeast = 17,
	SubLeast = TEXT.Tiny,
	SubBesideRoute = TEXT.Small,
	Needle = 20, -- the arrow beside the sentence
	FarSize = 19, -- how far, or how much of the circle is lit
	FarSizePhone = 17,
	Gap = 10, -- between the arrow, the words, how far and the crew
	Dot = 8, -- one of the crew in the circle
	DotGap = 4,
	--[[ The route. A pip holds its tower's number at TEXT.Tiny, which is 9 real
	     pixels on a phone, the smallest text may go; the road between two is as
	     long as the gap they leave. ]]
	Pip = 18,
	PipGap = 6,
	RouteGap = 10, -- from the route to the words beside it, on a phone
	Road = 2, -- the road's thickness
	Mast = 11, -- the mast's diamond, before its quarter turn
	Cross = 11, -- each stroke of a cross, and how thick it is
	CrossWidth = 3,
	Bar = 5, -- the foot's bar, a ring's progress or the finale's segments
	SegmentGap = 5,
	-- The target's outline breathes over this many seconds; a threatened tower flashes this often.
	TargetPeriod = 1.2,
	ThreatFlashes = 4,
	BlockedPulse = 2, -- a blocked ring's red outline, pulses a second
	StampPeak = 1.12,
	StampKick = 0.3,
	StampFade = 0.3,
	-- Moments queue rather than cut each other off; past this many the oldest goes.
	StampQueue = 3,
	-- What a moment says is held against the round only once the round has had this long to arrive.
	StampTrust = 0.5,
	-- RADIO's reminder: this much larger and back, twice.
	Swell = 1.08,
	SwellTime = 0.45,
	Swells = 2,
	-- Down under a boss's card and up again, in px a second.
	Lower = 800,
	-- A step in and out on a ring's edge chimes once, not once a frame.
	ChimeGap = 1.5,
})

-- The line under the sentence: brighter than the HUD's quiet grey, because it is read at arm's length.
local SUB_INK = COLOR.TextSecondary:Lerp(COLOR.TextPrimary, 0.5)
-- And its red, lifted off Danger the same way: Danger on this card is 3.8:1, and words need 4.5.
local WARN_INK = COLOR.Danger:Lerp(COLOR.TextPrimary, 0.3)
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

--[[ The card's instances, made once in init: gui, card and swell, line (the
     sentence's row) with compass, needle, say, far and crew with its dots, stamp and
     punch, sub, row with title, pips (one per possible tower), mast, mastEdge,
     mastRoad and count, bar and fill, finale and its segments (one per finale
     wave). ]]
local ui: any = { pips = {}, segments = {}, dots = {} }

local state = {
	visible = true,
	cinematic = false,
	shown = false,
	compact = false,
	look = CARD.Full :: any, -- the rows it is drawn in: CARD.Full, Phone or Brief
	width = CARD.Least,
	top = 0, -- where the strip has it
	fitted = "", -- the words the width and the type were last worked out for: see fit
	routed = true, -- whether the route has its place, which on a phone the words can take
	measured = true, -- and whether how far has
	dirty = true,
	refreshAt = 0,
	clock = 0, -- the card's frame clock
	world = 0, -- the world effects' clock
	ring = nil :: Model?, -- the ring this player stands in
	chimedAt = -math.huge,
	stamp = nil :: any,
	swells = 0, -- how many of a reminder's swells are still to come
	under = 0, -- how far a boss's card has put it down, and how far of that it has come
	lowered = 0,
	--[[ The finale wave the segments last drew as under way: 0 before the
	     finale, -1 while unknown (the card has just come on screen), when
	     the wave it finds is taken as it is rather than struck on. ]]
	order = -1,
	cullAt = 0,
	flickerAt = 0,
	flickerSeed = 0,
	line = nil :: any, -- the power line while it runs
}

--[[ The round as the last refresh read it (HUD.Refresh, and at once after any
     attribute or beat): Campaign's state, the count, the target and each tower
     by its index. What to do next is not in here: that is UI/CampaignGuide's. ]]
local view = {
	phase = "",
	total = 0,
	ever = 0,
	target = 0,
	roundEndsAt = 0,
	waveEndsAt = 0,
	towers = {} :: { [number]: any },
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

-- One of a row's words, as wide as it sets.
local function newWord(
	parent: Instance,
	name: string,
	font: Enum.Font,
	size: number,
	color: Color3,
	order: number
)
	local label = Widgets.label(parent, name, font, size, color)
	label.AutomaticSize = Enum.AutomaticSize.X
	label.Size = UDim2.fromScale(0, 1)
	label.LayoutOrder = order
	return label
end

-- A pip's number, in the middle of a pip-sized box.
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

--[[ One tower's pip: a round outline, its number, a fill that rises from the
     bottom and a cross for one that has just been put out; the road in from the
     one before (none before the first). The fill is a whole round pip behind a
     window as tall as what is lit, so its top is level and its foot is round,
     and the window shows a second copy of the number with it, drawn in the dark
     Background: whatever height it has reached the number reads, dark over the
     fill and its own colour above it. All frames, so nothing waits on an
     image. ]]
local function newPip(parent: Instance, order: number): any
	local frame = Widgets.frame(parent, "Pip" .. order, COLOR.Background, 0.35)
	frame.Size = UDim2.fromOffset(CARD.Pip, CARD.Pip)
	frame.LayoutOrder = order
	Widgets.round(frame)
	local outline = Widgets.stroke(frame, COLOR.Border, 1)
	local road = if order > 1 then newRoad(frame) else nil

	local number = newNumber(frame, order, COLOR.TextDim)

	local level = Widgets.frame(frame, "Level", COLOR.Panel, 1)
	level.AnchorPoint = Vector2.new(0, 1)
	level.Position = UDim2.fromScale(0, 1)
	level.Size = UDim2.fromScale(1, 0)
	level.ClipsDescendants = true
	level.Visible = false
	local fill = Widgets.frame(level, "Fill", COLOR.Accent, 0)
	fill.AnchorPoint = Vector2.new(0, 1)
	fill.Position = UDim2.fromScale(0, 1)
	fill.Size = UDim2.fromOffset(CARD.Pip, CARD.Pip)
	Widgets.round(fill)
	newNumber(fill, order, COLOR.Background)

	local cross = Widgets.frame(frame, "Cross", COLOR.Panel, 1)
	cross.Size = UDim2.fromScale(1, 1)
	cross.Visible = false
	for _, angle in { 45, -45 } do
		local slash = Widgets.frame(cross, "Slash", COLOR.Danger, 0)
		slash.AnchorPoint = Vector2.new(0.5, 0.5)
		slash.Position = UDim2.fromScale(0.5, 0.5)
		slash.Size = UDim2.fromOffset(CARD.Cross, CARD.CrossWidth)
		slash.Rotation = angle
		Widgets.round(slash)
	end

	return {
		frame = frame,
		outline = outline,
		road = road,
		number = number,
		level = level,
		fill = fill,
		cross = cross,
	}
end

--[[ The finale's bar: a slot per finale wave, as long as its share of the
     finale, CARD.SegmentGap apart, each with an outline and a fill. A segment's
     strike (t, heard, striking) is its own, since each starts as its own wave
     does. In shares of the box, so the row is as long as the card is wide. ]]
local function newSegments(parent: Instance)
	local box = Widgets.frame(parent, "Finale", COLOR.Panel, 1)
	box.Visible = false
	ui.finale = box
	local count = #CampaignConfig.FinaleWaves
	local before = 0
	for order = 1, count do
		local share = waveSeconds(order) / FINALE_SECONDS
		local track = Widgets.frame(box, "Segment" .. order, COLOR.Background, 0.2)
		track.Position = UDim2.fromScale(before, 0)
		track.Size = UDim2.new(share, if order < count then -CARD.SegmentGap else 0, 1, 0)
		Widgets.round(track)
		local fill = Widgets.frame(track, "Fill", COLOR.Accent, 0)
		fill.Size = UDim2.fromScale(0, 1)
		Widgets.round(fill)
		ui.segments[order] = {
			edge = Widgets.stroke(track, COLOR.Border, 1),
			fill = fill,
			t = 0,
			heard = 0,
			striking = false,
		}
		before += share
	end
end

local function build()
	local gui = Instance.new("ScreenGui")
	gui.Name = "FL_CampaignCard"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	--[[ Over the HUD and over the wave's card, whose slab crosses the strip on a
	     phone (WaveFx, one above the HUD): what to do next was behind it for as
	     long as it was up. The menus and the full-screen cards are above it. ]]
	gui.DisplayOrder = UITheme.DisplayOrder.Hud + 2
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")
	trove:add(gui)
	ui.gui = gui

	local layer = ScaleLayer.new(gui, "Scaled")

	--[[ A plain Frame, not a CanvasGroup: Roblox renders a group's text soft at
	     low graphics quality (most phones), and it would redraw every frame
	     under the breathing pips, all round, for a fade nothing here asks for. ]]
	local card = Widgets.frame(layer, "Campaign", COLOR.Panel, 0.12)
	card.AnchorPoint = Vector2.new(0.5, 0)
	Widgets.edge(card, SHAPE.Card)
	ui.card = card
	local swell = Instance.new("UIScale")
	swell.Parent = card
	ui.swell = UiMotion.Punch.new(swell)

	-- The sentence: which way, what, and how far or how much of it.
	local line = Widgets.frame(card, "Line", COLOR.Panel, 1)
	newList(line, CARD.Gap)
	ui.line = line
	local compass = Widgets.frame(line, "Compass", COLOR.Panel, 1)
	compass.Size = UDim2.fromOffset(CARD.Needle, CARD.Needle)
	compass.LayoutOrder = 1
	ui.compass = compass
	local needle = Arrow.new(compass, "Needle", CARD.Needle, COLOR.AccentBright)
	needle.Position = UDim2.fromScale(0.5, 0.5)
	ui.needle = needle
	ui.say = newWord(line, "Say", FONT.Heading, CARD.Full.saySize, COLOR.TextPrimary, 2)
	ui.say.RichText = true -- for a teammate's name in their colour
	ui.far = newWord(line, "Far", FONT.Numeric, CARD.FarSize, COLOR.AccentBright, 3)
	local crew = Widgets.frame(line, "Crew", COLOR.Panel, 1)
	crew.LayoutOrder = 4
	ui.crew = crew
	for order = 1, TOWERS.MaxWorkers do
		local dot = Widgets.frame(crew, "Dot" .. order, COLOR.AccentBright, 0)
		dot.Position = UDim2.fromOffset((order - 1) * (CARD.Dot + CARD.DotGap), 0)
		dot.Size = UDim2.fromOffset(CARD.Dot, CARD.Dot)
		Widgets.round(dot)
		Widgets.stroke(dot, COLOR.AccentBright, 1)
		ui.dots[order] = dot
	end

	-- A moment, in the sentence's place.
	local stamp = Widgets.label(card, "Stamp", FONT.Heading, CARD.Full.saySize, COLOR.AccentBright)
	stamp.TextXAlignment = Enum.TextXAlignment.Center
	stamp.Visible = false
	local stampScale = Instance.new("UIScale")
	stampScale.Parent = stamp
	ui.stamp = stamp
	ui.punch = UiMotion.Punch.new(stampScale)

	-- The line under it.
	ui.sub = Widgets.label(card, "Sub", FONT.Body, CARD.Full.subSize, SUB_INK)
	ui.sub.RichText = true -- for the order of the switches, each in its colour

	-- The route: what it is, a pip per tower with the mast after them, and the count.
	local row = Widgets.frame(card, "Row", COLOR.Panel, 1)
	newList(row, 8)
	ui.row = row
	ui.title = newWord(row, "Title", FONT.Heading, TEXT.Small, SUB_INK, 1)
	local pipBox = Widgets.frame(row, "Pips", COLOR.Panel, 1)
	pipBox.AutomaticSize = Enum.AutomaticSize.X
	pipBox.Size = UDim2.fromScale(0, 1)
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
	Widgets.round(diamond, CARD.Mast / 4)
	ui.mast = diamond
	ui.mastEdge = Widgets.stroke(diamond, COLOR.Border, 1)
	ui.count = newWord(row, "Count", FONT.Numeric, TEXT.Small, SUB_INK, 3)

	-- The foot: how much of the circle is lit, or the finale's segments.
	local bar = Widgets.frame(card, "Bar", COLOR.Background, 0.2)
	bar.Visible = false
	Widgets.round(bar)
	ui.bar = bar
	ui.fill = Widgets.frame(bar, "Fill", COLOR.Accent, 0)
	Widgets.round(ui.fill)
	newSegments(card)
end

-- ── the card: where it is and whether it is up ──────────────────────────────

-- How wide it is drawn: the strip asks, to know what is behind it and what clears a phone's pad.
local function cardWidth(): number
	return state.width
end

local function heightOf(look: any): number
	return look.top + look.say + look.sub + look.row + look.foot
end

local function cardHeight(): number
	return heightOf(state.look)
end

--[[ Under whatever is above it in the strip right now: a boss bar arriving moves
     it, and a boss's card puts it down. What else is in the strip is also what
     says how much of a phone it may take, so the words are worked out again. ]]
local function place()
	state.top = TopStack.top("Campaign")
	state.fitted = ""
	if ui.card then
		ui.card.Position = UDim2.new(0.5, 0, 0, state.top + state.lowered)
	end
end

--[[ Tells the strip what this takes: the card, and what a boss's card has put it
     down by, so whatever hangs under it goes down with it. ]]
local function claim()
	TopStack.set("Campaign", if state.shown then cardHeight() + state.under else 0, cardWidth())
	place()
end

--[[ Lays the card out in `look`. Where the route and the words begin along a
     phone's second line is fit's, which knows how long they are. ]]
local function wear(look: any)
	state.look = look
	local compact = look ~= CARD.Full
	ui.line.Position = UDim2.fromOffset(0, look.top)
	ui.line.Size = UDim2.new(1, 0, 0, look.say)
	ui.stamp.Position = UDim2.fromOffset(0, look.top)
	ui.stamp.Size = UDim2.new(1, 0, 0, look.say)
	ui.far.TextSize = if compact then CARD.FarSizePhone else CARD.FarSize
	local second = look.top + look.say
	if not compact then
		ui.row.Position = UDim2.fromOffset(0, second + look.sub)
		ui.row.Size = UDim2.new(1, 0, 0, look.row)
	end
	for _, piece in { ui.bar, ui.finale } do
		piece.AnchorPoint = Vector2.new(0.5, 0.5)
		piece.Position = UDim2.new(0.5, 0, 1, -look.foot / 2)
		piece.Size = UDim2.new(1, -CARD.Side * 2, 0, CARD.Bar)
	end
	ui.sub.Visible = look.sub > 0
	ui.card.Size = UDim2.fromOffset(cardWidth(), cardHeight())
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
	state.under, state.lowered = 0, 0
	claim()
	TopStack.stepAside("Objective", "Campaign", shown)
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
		state.swells = 0
		ui.swell:settle()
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

--[[ A boss's card crosses the whole strip for as long as it is up, and this one
     would be behind it. It goes down under it instead, and back up after. ]]
local function stepUnder(dt: number)
	local marquee = Registry.find("MarqueeController")
	local foot = if marquee and typeof(marquee.getFoot) == "function" then marquee:getFoot() else nil
	local under = if foot then math.max(foot + UITheme.Layout.ElementGap - state.top, 0) else 0
	if under ~= state.under then
		state.under = under
		claim()
	end
	if state.lowered ~= under then
		local most = if UiMotion.isReduced() then math.huge else CARD.Lower * dt
		state.lowered += math.clamp(under - state.lowered, -most, most)
		place()
	end
end

-- ── the card: reading the round ─────────────────────────────────────────────

-- The light tower with this number, if its model is here.
local function towerAt(index: number): Model?
	for model in towers do
		if model.Parent and math.floor(tonumber(model:GetAttribute(TA.Index)) or 0) == index then
			return model
		end
	end
	return nil
end

local function readRound()
	view.phase = Attributes.get(Workspace, GA.CampaignState, "")
	view.total = math.max(math.floor(tonumber(Workspace:GetAttribute(GA.CampaignTowersTotal)) or 0), 0)
	view.ever = math.max(math.floor(tonumber(Workspace:GetAttribute(GA.CampaignTowersEver)) or 0), 0)
	view.target = math.floor(tonumber(Workspace:GetAttribute(GA.CampaignTarget)) or 0)
	view.roundEndsAt = tonumber(Workspace:GetAttribute(GA.RoundEndsAt)) or 0
	view.waveEndsAt = tonumber(Workspace:GetAttribute(GA.WaveEndsAt)) or 0
	table.clear(view.towers)
	for model in towers do
		local index = if model.Parent then math.floor(tonumber(model:GetAttribute(TA.Index)) or 0) else 0
		if index >= 1 then
			view.towers[index] = {
				index = index,
				state = Attributes.get(model, TA.State, "Locked"),
				progress = math.clamp(tonumber(model:GetAttribute(TA.Progress)) or 0, 0, 1),
				everLit = model:GetAttribute(TA.EverLit) == true,
				threat = tonumber(model:GetAttribute(TA.Threat)) or 0,
				contested = model:GetAttribute(TA.Contested) == true,
			}
		end
	end
end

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

-- ── the card: drawing it ────────────────────────────────────────────────────

--[[ What a tower's pip should say. See the header. BLOCKED is the server's
     own Contested on a ring being lit, where it has stopped the fill; on a
     ring nobody has started, two of the horde wandering through would blink
     the target's "come here" red and back, so there it is left to the sentence
     of whoever is standing in it. ]]
local function towerKind(info: any, target: number): string
	local towerState = info.state
	if towerState == "Lit" then
		return if info.threat > 0 then "Threat" else "Lit"
	elseif towerState == "Blown" or towerState == "Locked" then
		return towerState
	elseif towerState == "Kindling" then
		return if info.contested then "Blocked" else "Kindling"
	elseif towerState == "Sealed" or info.index == target then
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
	local out = false
	if kind == "Target" then
		-- "Come here", its puzzle still to do or not: the outline breathes, amber like the light over it.
		edge, edgeWidth, ink = COLOR.AccentBright, 1.5, COLOR.AccentBright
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
	put(pip.number, "Visible", not out)
	put(pip.level, "Visible", fillHeight > 0)
	if fillHeight > 0 then
		put(pip.level, "Size", UDim2.fromScale(1, fillHeight))
		put(pip.fill, "BackgroundColor3", fillColor)
	end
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

-- How long a bar's fill is for `share` of it: never shorter than its round ends are.
local function fillSize(share: number): UDim2
	return UDim2.new(share, math.max(CARD.Bar * (1 - share), 0), 1, 0)
end

--[[ The finale's segments. The wave under way is read off the clock as
     WaveController's label reads it; the ones before it are done (AccentBright),
     the ones after it empty slots (Background with a Border outline), and it
     fills in Accent with its outline lit, both Danger in the last call
     (Finale.LastCallAt). A segment strikes on as its wave starts
     (Feel.StrikeFast: a slot 5 pixels tall, well inside the small-light rule),
     from the empty slot's look to its own, with UI.TubeStrike on each on-edge;
     under Reduce Motion the same change is a Feel.ReducedFade fade with no tick
     (UiMotion.strikeAt and strikeTicks). ]]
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
			put(segment.fill, "Size", fillSize(fill))
			put(segment.fill, "BackgroundColor3", fillColor)
			put(segment.fill, "BackgroundTransparency", 1 - lit)
		end
	end
end

-- ── the card: the round's moments ───────────────────────────────────────────

--[[ Puts a moment in line. `still` says whether it is still so, for one that had
     to wait: LIGHT TOWER 1 LIT is not news once a Tank has put it out. ]]
local function pushStamp(text: string, color: Color3, cue: any?, still: (() -> boolean)?)
	if not state.shown or text == "" then
		return
	end
	if #stamps >= CARD.StampQueue then
		table.remove(stamps, 1)
	end
	table.insert(stamps, { text = text, color = color, cue = cue, still = still, since = state.clock })
end

--[[ The next one there is room for, or nil. A wave's card has the whole screen
     for a second or two, and a moment said under it is a moment nobody saw, so
     it waits; HUD.StampWait is where it stops waiting. With no line under it for
     the sentence it waits as well, and then is not said: what to do is. ]]
local function nextStamp(): any
	local wave = Registry.find("WaveController")
	local carded = wave and typeof(wave.getCardBand) == "function" and wave:getCardBand() ~= nil
	local crowded = state.look.sub == 0
	while stamps[1] do
		local first = stamps[1]
		local waited = state.clock - first.since
		if (carded or crowded) and waited < HUD.StampWait then
			return nil
		end
		table.remove(stamps, 1)
		if not crowded and (not first.still or waited <= CARD.StampTrust or first.still()) then
			return first
		end
	end
	return nil
end

local function stepStamp(dt: number)
	local current = state.stamp
	if current and (state.clock >= current.endsAt or state.look.sub == 0) then
		state.stamp = nil
		current = nil
	end
	local label = ui.stamp
	if not current then
		current = nextStamp()
		if current then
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
	end
	if current then
		local left = current.endsAt - state.clock
		put(label, "TextTransparency", if left < CARD.StampFade then 1 - left / CARD.StampFade else 0)
	end
	put(label, "Visible", current ~= nil)
	ui.punch:step(dt)
end

-- RADIO's reminder, on the card: it swells and comes back, once more after the first has settled.
local function stepSwell(dt: number)
	if state.swells > 0 and not ui.swell.moving then
		state.swells -= 1
		ui.swell:kick(CARD.Swell, CARD.SwellTime)
	end
	ui.swell:step(dt)
end

-- ── the card: the words ─────────────────────────────────────────────────────

-- A line as it is measured: without its colours.
local function plain(text: string): string
	return (string.gsub(text, "<[^>]->", ""))
end

--[[ How large the two lines are set in `look` with `room` for them, and how wide
     that makes the card. The sentence is one row with what stands beside it (the
     arrow, `figure` at its widest, a dot for each of the crew), and how far goes
     before the sentence is cut into, since the sign over the thing says it too. On
     a phone the route and the second line are another row, and the words come
     first: they are set down to SubBesideRoute with the route, then it goes. ]]
local function measure(
	look: any,
	room: number,
	first: string,
	second: string,
	pointing: boolean,
	figure: string,
	dots: number
): any
	local compact = look ~= CARD.Full
	local crew = math.max(dots * (CARD.Dot + CARD.DotGap) - CARD.DotGap, 0)
	local beside = (if pointing then CARD.Needle + CARD.Gap else 0)
		+ (if dots > 0 then crew + CARD.Gap else 0)
	local measured = figure ~= ""
	if measured then
		local size = if compact then CARD.FarSizePhone else CARD.FarSize
		local far = CARD.Gap + TouchLayout.textWidth(figure, size, FONT.Numeric)
		local least = TouchLayout.textWidth(first, CARD.SayLeast, FONT.Heading)
		measured = not pointing or least + beside + far <= room
		beside += if measured then far else 0
	end
	local saySize = TouchLayout.fitText(first, FONT.Heading, room - beside, look.saySize, CARD.SayLeast)
	local across = TouchLayout.textWidth(first, saySize, FONT.Heading) + beside

	local route, words, subSize = 0, 0, look.subSize
	if look.sub > 0 then
		if compact then
			route = view.total * (CARD.Pip + CARD.PipGap) + CARD.Pip + CARD.RouteGap
			subSize = TouchLayout.fitText(second, FONT.Body, room - route, look.subSize, CARD.SubBesideRoute)
			if TouchLayout.textWidth(second, subSize, FONT.Body) > room - route then
				route = 0
			end
		end
		subSize = TouchLayout.fitText(second, FONT.Body, room - route, look.subSize, CARD.SubLeast)
		words = TouchLayout.textWidth(second, subSize, FONT.Body)
	end

	local width = math.max(across, route + words) + CARD.Side * 2
	return {
		width = math.max(
			math.ceil(width / CARD.Step) * CARD.Step,
			if compact then CARD.LeastPhone else CARD.Least
		),
		saySize = saySize,
		subSize = subSize,
		crew = crew,
		measured = measured,
		route = route, -- how much of a phone's second line it takes, the gap after it included
		words = words,
	}
end

--[[ Sets the card out round what it says. On a phone that is two lines, for as
     long as everything else in the strip still clears the crosshair and the pad
     with them there (TopStack.fits), and the sentence alone when it would not.
     Worked out only when the words change, or the strip or the screen does
     (place, start). ]]
local function fit(first: string, second: string, pointing: boolean, figure: string, dots: number)
	local key = table.concat({ first, second, tostring(pointing), figure, dots, view.total }, "|")
	if key == state.fitted then
		return
	end
	state.fitted = key
	local look = if state.compact then CARD.Phone else CARD.Full
	local screen = TouchLayout.now()
	-- Wide enough to reach Roblox's buttons it would hang under them, and jump down and up as the words change.
	local clear = if state.compact then screen.width - (screen.chrome + CARD.Clear) * 2 else CARD.Most
	local side = CARD.Side * 2
	local function shaped(foot: number): any
		local room = math.min(TouchLayout.stripRoom(screen, foot, CARD.Most), clear) - side
		return measure(look, room, first, second, pointing, figure, dots)
	end
	local shape = shaped(0)
	if state.compact then
		local floor, shoulder, half = TouchLayout.stripFloor(screen)
		if not TopStack.fits("Campaign", heightOf(look), shape.width, floor, shoulder, half) then
			look = CARD.Brief
			shape = shaped(state.top + heightOf(look))
		end
	end

	local changed = look ~= state.look or shape.width ~= state.width
	if look ~= state.look then
		wear(look)
	end
	ui.crew.Size = UDim2.fromOffset(shape.crew, CARD.Dot)
	ui.say.TextSize = shape.saySize
	ui.stamp.TextSize = shape.saySize
	ui.sub.TextSize = shape.subSize
	state.measured = shape.measured
	state.routed = look == CARD.Full or shape.route > 0
	-- The route and the words beside it are one line, in the middle of the card together.
	local left = math.floor((shape.width - shape.route - shape.words) / 2)
	local down = look.top + look.say
	ui.sub.Position = UDim2.fromOffset(left + shape.route, down)
	-- A little over, so a measure half a pixel short never wraps it.
	ui.sub.Size = UDim2.fromOffset(shape.words + 4, look.sub)
	if look ~= CARD.Full then
		ui.row.Position = UDim2.fromOffset(left, down)
		ui.row.Size = UDim2.fromOffset(math.max(shape.route - CARD.RouteGap, 0), look.sub)
	end
	if changed then
		state.width = shape.width
		ui.card.Size = UDim2.fromOffset(shape.width, cardHeight())
		claim()
	end
end

--[[ The guide's answer, in its own words: what to do, how far, and the line under
     it. A moment takes the sentence's place, and the sentence goes down a line. ]]
local function paintWords(step: any)
	local stamp = state.stamp
	local turn, away, far = CampaignGuide.wayTo(step)
	local progress = step.progress
	local pointing = stamp == nil and far ~= "" and away > step.reach
	-- The widest these figures get, so the card stands still while they count.
	local widest = if away > step.reach then "888m" else far
	if progress then
		far, widest = string.format("%d%%", math.floor(progress * 100 + 0.5)), "100%"
	end
	local dots = if stamp == nil and progress and step.inRing and step.crew > 1 then step.crew else 0

	put(ui.compass, "Visible", pointing)
	if pointing then
		put(ui.needle, "Rotation", turn)
	end
	put(ui.line, "Visible", stamp == nil)
	put(ui.say, "Text", step.say)
	put(ui.say, "TextColor3", step.tone)
	put(ui.far, "Text", far)
	put(ui.crew, "Visible", dots > 0)
	for order, dot in ui.dots do
		put(dot, "Visible", order <= dots)
		put(dot, "BackgroundTransparency", if order <= step.workers then 0 else 1)
	end
	local second = if stamp then step.say else step.sub
	put(ui.sub, "Text", second)
	put(ui.sub, "TextColor3", if stamp then COLOR.TextPrimary elseif step.warn then WARN_INK else SUB_INK)

	if stamp then
		fit(stamp.text, plain(second), false, "", 0)
	else
		fit(plain(step.say), plain(second), pointing, widest, dots)
	end
	put(ui.far, "Visible", far ~= "" and state.measured)

	put(ui.bar, "Visible", progress ~= nil and state.look.sub > 0)
	if progress then
		put(ui.fill, "Size", fillSize(progress))
		put(ui.fill, "BackgroundColor3", if step.id == "ring.clear" then COLOR.Danger else COLOR.AccentBright)
	end
end

-- The route's row: the title and the count are a full screen's, and stand down for the finale.
local function paintRoute(now: number)
	local reduced = UiMotion.isReduced()
	local counted = not state.compact and view.phase ~= "Finale"
	put(ui.title, "Visible", counted)
	put(ui.title, "Text", if view.total > 0 then COPY.HudTowers else COPY.HudNoSites)
	put(ui.count, "Visible", counted and view.total > 0)
	put(ui.count, "Text", string.format("%d/%d", view.ever, view.total))
	put(ui.row, "Visible", state.routed)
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
	paintMast(now, reduced)
end

local function stepCard(dt: number)
	state.clock += dt
	local wanted = cardWanted()

	--[[ The ring is followed whether or not the card is up, so stepping into
	     one under a menu is not chimed when the menu closes. ]]
	local ring = if next(towers) ~= nil then ringAt() else nil
	if ring ~= state.ring then
		state.ring = ring
		if ring and wanted and state.clock - state.chimedAt >= CARD.ChimeGap then
			state.chimedAt = state.clock
			UiSound.play(CUE.InLight)
		end
	end

	-- Asked only while the card is wanted: every other mode pays one attribute read a frame here.
	local step = if wanted then CampaignGuide.read() else nil
	if not step then
		if state.shown then
			setShown(false)
		end
		return
	end
	local compact = Stage.isCompact()
	if compact ~= state.compact then
		state.compact = compact
		wear(if compact then CARD.Phone else CARD.Full)
		claim()
	end
	if not state.shown then
		setShown(true)
	end
	stepUnder(dt)

	if state.dirty or state.clock >= state.refreshAt then
		state.dirty = false
		state.refreshAt = state.clock + HUD.Refresh
		readRound()
	end
	local now = Workspace:GetServerTimeNow()
	paintRoute(now)
	stepStamp(dt)
	paintWords(step)
	put(ui.finale, "Visible", view.phase == "Finale" and state.look.sub > 0)
	if view.phase == "Finale" then
		paintFinale(now, dt)
	else
		state.order = 0
	end
	stepSwell(dt)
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
     and none where the signal tower is the mast (F8). Nor in a maze, where it would go
     through every wall there is: the cable on its floor says it (Campaign/WorkLights). ]]
local function startPowerLine(fallback: Vector3?)
	stopPowerLine()
	if CampaignConfig.wayOut() then
		return
	end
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

local function isLit(index: number): boolean
	local model = towerAt(index)
	return model ~= nil and model:GetAttribute(TA.State) == "Lit"
end

--[[ LIGHT TOWER 1 LIT, 2 TO GO: what is left, counted without this one, whose own
     attributes may still be on their way. One that was lit before and is lit
     again changes no count. ]]
local function litWords(index: number, again: boolean): string
	local total = math.floor(tonumber(Workspace:GetAttribute(GA.CampaignTowersTotal)) or 0)
	local left = 0
	for order = 1, total do
		local model = towerAt(order)
		if order ~= index and not (model and model:GetAttribute(TA.EverLit) == true) then
			left += 1
		end
	end
	if again or total <= 0 then
		return string.format(COPY.StampLit, index)
	elseif left <= 0 then
		return COPY.StampAllLit
	end
	return string.format(COPY.StampToGo, index, left)
end

--[[ A moment of the round (Remotes.CampaignBeat). The state it changed is in
     the attributes, so this only stamps it on the card, and starts the power
     line, which is a moment too. TowerUnlocked, TowerKindled and TowerThreat
     earn no stamp: the pips already say them. TowerReady is a tower's puzzle
     solved, its ring taking workers from now on, and CleanFuse, right after
     it, the bonus for having done it without a wrong try: what everybody gets, and
     what the tower starts with. FuseDropped (`name`: of what is carried, which) goes up with no cue: most drops are a
     carrier going down, which has one of its own. Nudge is RADIO saying again
     what the card says all along, so the card swells. ]]
local function onBeat(payload: any)
	if typeof(payload) ~= "table" then
		return
	end
	state.dirty = true
	local kind = payload.kind
	local index = math.floor(tonumber(payload.index) or 0)
	if (kind == "TowerLit" or kind == "TowerRelit") and index > 0 then
		pushStamp(litWords(index, kind == "TowerRelit"), COLOR.AccentBright, CUE.Stamp, function()
			return isLit(index)
		end)
	elseif kind == "TowerBlown" and index > 0 then
		pushStamp(string.format(COPY.StampLost, index), WARN_INK, CUE.TeammateDown, function()
			return not isLit(index)
		end)
	elseif kind == "TowerReady" and index > 0 then
		pushStamp(string.format(COPY.StampReady, index), COLOR.AccentBright, CUE.Stamp)
	elseif kind == "FuseDropped" then
		local dropped = if payload.name == "Can"
			then COPY.StampCanDropped
			elseif payload.name == "Key" then COPY.StampKeyDropped
			else COPY.StampFuseDropped
		pushStamp(dropped, COLOR.Warning, nil)
	elseif kind == "FuseIn" then
		pushStamp(COPY.StampFuseIn, COLOR.AccentBright, CUE.Stamp)
	elseif kind == "CleanFuse" then
		local charge = math.floor(CampaignConfig.TowerPuzzles.FuseCharge * 100 + 0.5) .. "%"
		pushStamp(
			string.format(COPY.StampCleanFuse, "$" .. EconomyConfig.CleanFuseBonus, charge),
			COLOR.AccentBright,
			CUE.Stamp
		)
	elseif kind == "FinaleUnlocked" then
		startPowerLine(if typeof(payload.position) == "Vector3" then payload.position else nil)
		pushStamp(if isSignal() then COPY.StampPowerSignal else COPY.StampPower, COLOR.AccentBright, nil)
	elseif kind == "PowerOn" then
		pushStamp(if isSignal() then COPY.StampSignal else COPY.StampLive, COLOR.AccentBright, CUE.Saved)
	elseif kind == "ChopperClose" then
		pushStamp(COPY.StampChopper, COLOR.TextPrimary, nil)
	elseif kind == "Nudge" and state.shown then
		state.swells = CARD.Swells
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
	return if target > 0 then towerAt(target) else nil
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

function CampaignController:init()
	build()
	wear(CARD.Full)
end

function CampaignController:start()
	trove:connect(Remotes.Event.CampaignBeat.OnClientEvent, onBeat)
	--[[ The card's attributes refresh it at once; each tower's own are read on
	     the HUD.Refresh tick, which is all a pip needs. ]]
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
			GA.CampaignDoorOpen,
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
	-- A screen of another size has another room for the same words.
	trove:add(TouchLayout.onChanged(function()
		state.fitted = ""
	end))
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
		setShown(false)
	end
	trove:destroy()
end

Registry.register("CampaignController", CampaignController)

return CampaignController
