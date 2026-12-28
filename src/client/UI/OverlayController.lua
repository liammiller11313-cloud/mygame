--!nonstrict
--[[
	OverlayController — everything the screen does TO the player.

	Six jobs, all of them full-frame, all of them driven by state the server
	already publishes:

	  1. HEALTH VIGNETTE   the edges redden below UITheme.Vignette.HurtStart and
	                       pulse under it, capped at MaxIntensity
	  2. DOWNED / DEAD     desaturation, a heavy vignette, and the one line that
	                       matters ("WAITING FOR HELP", or who is helping and how
	                       long they still need); a death clears off after a few
	                       seconds for the teammate being watched. Plus the
	                       black-and-white
	                       warning that the next down is the last one — which now
	                       drains the world while the player is still standing in
	                       it, because that is when it is worth knowing. The same
	                       card says what has hold of somebody who is pinned, and
	                       how far off the nearest friend is (UI/PinCard)
	  3. ROUND CARDS       team wipe and victory, from RoundStateChanged
	  4. THE HANDOFF       RoundEnded lands the result card, then gets out of the
	                       way for MainMenuController
	  5. SCREEN EFFECTS    Boomer bile, blood on the lens, the adrenaline shift
	  6. DAMAGE ARROWS     which direction that came from, in screen space
	  7. PERSONAL GAMMA    the brightness setting, as a client-side grade — see
	                       setBrightness, and GameConfig.Flashlight for why a
	                       game that ends in the dark needs one

	── RESTRAINT ───────────────────────────────────────────────────────────────
	A full red wash at the exact moment the player most needs to read the screen
	is a failure, not feedback. The vignette lives at the edges, the bile leaves
	the middle of the frame usable, and the blood stays on the rim of the glass
	(LensBlood). Every ceiling here comes from UITheme.Vignette and
	GoreConfig.ScreenBlood; none of them are decorative.

	── DESATURATION ────────────────────────────────────────────────────────────
	Roblox GUIs cannot desaturate what is behind them, so the grey of being
	downed comes from a ColorCorrectionEffect this controller owns. Nothing else
	in the game touches Lighting (PlaceholderFactory lights the level with
	fixtures on purpose), so the effect is safe to own outright.

	── PERFORMANCE ─────────────────────────────────────────────────────────────
	One RenderStepped. Every droplet, blob and arrow is pooled at init and
	recycled; a horde beating on the team allocates nothing here.
]]

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local Device = require(Shared.Util.Device)
local Enums = require(Shared.Enums)
local GameConfig = require(Shared.Config.GameConfig)
local GameModeConfig = require(Shared.Config.GameModeConfig)
local GoreConfig = require(Shared.Config.GoreConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Rivals = require(Shared.Util.Rivals)
local Trove = require(Shared.Util.Trove)
local UITheme = require(Shared.Config.UITheme)
local WallyConfig = require(Shared.Config.WallyConfig)

local DeathNotice = require(script.Parent.DeathNotice)
local HelpClock = require(script.Parent.HelpClock)
local Identity = require(script.Parent.Identity)
local KilledBy = require(script.Parent.KilledBy)
local LensBlood = require(script.Parent.LensBlood)
local PinCard = require(script.Parent.PinCard)
local RoundBar = require(script.Parent.RoundBar)
local SafeArea = require(script.Parent.SafeArea)
local ScaleLayer = require(script.Parent.ScaleLayer)
local TouchLayout = require(script.Parent.TouchLayout)
local UiMotion = require(script.Parent.UiMotion)
local Widgets = require(script.Parent.Widgets)

local COLOR = UITheme.Color
local FONT = UITheme.Font
local INDICATOR = UITheme.DamageIndicator
local LAYOUT = UITheme.Layout
local MOTION = UITheme.Motion
local TEXT = UITheme.TextSize
local VIGNETTE = UITheme.Vignette

local GA = Attributes.Game
local PA = Attributes.Player
local ROUND = Enums.RoundState
local STATE = Enums.SurvivorState

local SCREEN_BLOOD = GoreConfig.ScreenBlood
local MAX_HEALTH = GameConfig.Survivor.MaxHealth

--[[ Effect names carried by Remotes.Event.ScreenEffect. SurvivorService sends
     two of them: "Adrenaline" from a shot, and "Bile" from applyBile — which is
     what a Boomer's burst and its vomit both go through. "Blood" has no sender
     and is GoreController's, for a kill close by: what a hit throws up is drawn
     locally off the damage event instead, which is a frame earlier
     than a remote could be. Anything else is ignored in silence. ]]
local EFFECT = table.freeze({
	Bile = "Bile",
	Adrenaline = "Adrenaline",
	Blood = "Blood",
	--[[ A dead Tongue's cloud, topped up four times a second for as long as the
	     player is standing in it — so unlike the other three this one arrives as
	     a stream of short effects rather than as one long one, and clears on its
	     own when they walk out. ]]
	Smoke = "Smoke",
})

-- How fast the full-frame values chase their targets. Fast enough to feel like
-- a reaction, slow enough that a stream of small hits does not strobe.
local VIGNETTE_CHASE = 7
local GRADE_CHASE = 3.5
--[[ How fast the grade clears as a cutscene takes the screen: all but gone
     inside the 0.3 s of full black a cutscene opens on (the first half of
     CampaignConfig.Cutscene.Dip), rather than draining off the first shot.
     It comes back at GRADE_CHASE. See updateGrade. ]]
local CUTSCENE_GRADE_CHASE = 12

--[[
	How long a death has the screen to itself, and what is left of it after.

	The black sheet, the black and white and YOU ARE DEAD across the middle used
	to stay until the body was back. The camera has long been on a teammate by
	then (SpectateController), so a dead player watched a whole wave of their
	friend's fight, and all of a finale, through a sheet two thirds black. Nobody
	playing alone could see it: there a death ends the round.

	So a death is told, and then the picture belongs to whoever is being watched.
	A little of the colour stays out of it, which is all the reminder it needs;
	the watch card says the rest. With nobody left to watch, the old look stays.
]]
local DEATH_LOOK = 3
local WATCHING_SATURATION = -0.2

--[[
	The status card's lines: how far each is from the card's top, how tall its
	box is and what it is set in, and the same for the revive bar, which is
	`across` wide.

	A phone has about 60 px between the crosshair's reach and the captions, which
	is where the card is there (TouchLayout.statusRoom), so there it is set smaller
	and closer.
]]
local STATUS_FULL = table.freeze({
	title = table.freeze({ y = 0, tall = 38, size = TEXT.Heading }),
	line = table.freeze({ y = 42, tall = 24, size = TEXT.Body }),
	warning = table.freeze({ y = 70, tall = 24, size = TEXT.Body }),
	bar = table.freeze({ y = 100, tall = 8, across = 240 }),
})
local STATUS_SHORT = table.freeze({
	title = table.freeze({ y = 0, tall = 22, size = TEXT.Large }),
	line = table.freeze({ y = 22, tall = 16, size = TEXT.Small }),
	warning = table.freeze({ y = 38, tall = 16, size = TEXT.Small }),
	bar = table.freeze({ y = 56, tall = 4, across = 160 }),
})

-- A hit punches the vignette briefly on top of whatever the health level says.
local HIT_FLASH = 0.28
local HIT_FLASH_TIME = 0.35

local CARD_HOLD = 2.6
local CARD_SLIDE = 26 -- pixels the card title drifts as it fades in

local BILE_BLOBS = 9

--[[
	How a lungful of smoke reads, and why it is a GRADE rather than a layer.

	Bile is a substance ON the lens: a green wash and nine blobs, drawn over
	everything, and the player is meant to want it off. Smoke is not on you, it
	is between you and the room — so it lifts the blacks, pulls the colour out
	and washes everything a flat grey, which is what air full of particulate
	actually does to a view. Nothing is stuck to the camera and nothing needs
	wiping; the far half of the room has simply stopped being readable.

	Kept well short of bile's strength on purpose. Bile is a punishment you
	survive; this is a few seconds of "back out of it", and a screen you cannot
	fight through would make the answer to a dead Tongue "stand still until it
	clears", which is the worst thing a player can do in a horde.
]]
local SMOKE_FADE = 0.5
local SMOKE_TINT = Color3.fromRGB(188, 194, 190)
local SMOKE_LIFT = 0.05
local SMOKE_DRAIN = 0.4

--[[
	Standing in black and white.

	The whole L4D health model builds toward this moment — two incaps down, the
	next one is fatal, and the player is still on their feet — and until now the
	screen said nothing about it unless you were already on the floor. It does
	now: the colour drains out of the world while you are still walking around in
	it. Short of the -1 that being downed uses, so the two never read as the same
	state. On your feet the world is draining; on the floor it is already gone.
]]
local STANDING_BW_SATURATION = -0.85
local STANDING_BW_BRIGHTNESS = -0.04

--[[
	How long the result card gets before the screen is handed over.

	MainMenuController's scoreboard is already waiting behind this — it takes
	RoundEnded itself and returns everyone to the lobby on
	Matchmaking.PostRoundDuration — so this is a beat, not a screen: long enough
	for the card to land, short enough to leave the scoreboard nearly all of that
	window.
]]
local HANDOFF_DELAY = CARD_HOLD

local OverlayController = {}

local player = Players.LocalPlayer
local trove = Trove.new()
local random = Random.new()

local vignetteGui: ScreenGui
local overlayGui: ScreenGui
--[[ The scaled content layer, on the overlay ScreenGui only. The vignette and
     the fade are full-bleed washes with no pixel offsets in them — there is
     nothing there for a scale to correct, and a fade that has to end on solid
     black is safest as a plain full-screen frame. Full-bleed to the glass: both
     go past a phone's notch (SafeArea.bleed), where the overlay, which has the
     words on it, stays inside it. ]]
local overlayRoot: Frame
local edges: { Frame } = {}
local scrim: Frame
local bileLayer: Frame
local bileBlobs: { Frame } = {}
local tintLayer: Frame
local grade: ColorCorrectionEffect

--[[ The player's own brightness, as a SECOND grade. Separate from `grade` above
     because that one is state — downed, black-and-white, bile — and is switched
     off the moment the state clears; this one is a preference and has to survive
     that. See setBrightness. ]]
local personalGrade: ColorCorrectionEffect

local indicators: { any } = {}
local indicatorCursor = 1

local statusPanel: Frame
local statusTitle: TextLabel
local statusLine: TextLabel
local statusWarning: TextLabel
local statusProgress: Frame
local statusProgressFill: Frame

local cardPanel: Frame
local cardBack: Frame
local cardTitle: TextLabel
local cardSubtitle: TextLabel

local fadeGui: ScreenGui
local fadeLayer: Frame

--[[
	The player's gore setting, as it applies to the lens.

	Blood on the screen is drawn here rather than by GoreController — this owns
	the layer the vignette and the bile wash composite on — so turning gore off
	has to reach this file too, or the setting removes the gibs and leaves the
	player looking through a red smear.

	Only the blood. The damage vignette is not gore, it is the readout that says
	how close to dead you are, and it stays whatever this is set to.
]]
local bloodEnabled = true

--[[ What the player's health was when it was last looked at: a jump up is a medkit or
     pills. Below 0 until there is one to compare with. ]]
local healthBefore = -1

local state = {
	survivorState = STATE.Spectating,
	diedAt = 0,
	watching = false, -- dead, told so, and following a teammate; see DEATH_LOOK
	helpSeconds = nil :: number?, -- what the line last counted, while somebody is helping
	pin = nil :: PinCard.Words?, -- what the card says of whatever has this player, while something has
	statusPlain = "", -- the card's line without its colour tags, which is what is measured
	blackAndWhite = false,
	healthFraction = 1,

	vignette = 0,
	vignetteApplied = -1,
	hitFlashUntil = 0,

	bileUntil = 0,
	bileDuration = SCREEN_BLOOD.BoomerBileFadeTime,
	--[[ Its own pair rather than borrowing bile's. They can overlap — a Boomer
	     and a Tongue dying in the same doorway is a normal Tuesday — and one
	     timer for two effects would have the shorter one cancel the longer. ]]
	smokeUntil = 0,
	smokeDuration = SMOKE_FADE,
	adrenalineUntil = 0,
	adrenalineDuration = 1,

	saturation = 0,
	tint = Color3.new(1, 1, 1),
	brightness = 0,

	card = nil :: any,
	cardPhase = "idle",
	cardClock = 0,
	cardAlpha = 0,
	cinematic = false,
	--[[ A cutscene holds the screen in its own right (setCutscene), apart from
	     the takeover cards: a card that ends during the helicopter's flight must
	     not hand the HUD back over the top of it. ]]
	cutscene = false,

	roundState = ROUND.Lobby,

	fade = 0,
	fadeTarget = 0,
	fadeSpeed = 1 / MOTION.Cinematic,
}

--[[ Bumped on every round-state edge. A handoff scheduled for the round that
     just ended must not fire into the one that already started. ]]
local handoffGeneration = 0

-- ── construction ────────────────────────────────────────────────────────────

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
	label.Font = font
	label.TextSize = size
	label.TextColor3 = color
	label.TextXAlignment = Enum.TextXAlignment.Center
	label.Text = ""
	label.Parent = parent
	return label
end

--[[ One edge of the vignette: a band of Vignette.Color whose gradient runs from
     opaque at the screen edge to nothing a third of the way in. Four bands read
     as a ring and cost four frames; an image would cost an asset upload and a
     texture fetch. ]]
local function buildEdge(name: string, size: UDim2, position: UDim2, anchor: Vector2, rotation: number)
	local frame = newFrame(vignetteGui, name, VIGNETTE.Color, 1)
	frame.Size = size
	frame.Position = position
	frame.AnchorPoint = anchor

	local gradient = Instance.new("UIGradient")
	gradient.Rotation = rotation
	gradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.5, 0.7),
		NumberSequenceKeypoint.new(1, 1),
	})
	gradient.Parent = frame

	table.insert(edges, frame)
end

local function buildVignette()
	buildEdge("Top", UDim2.fromScale(1, 0.34), UDim2.fromScale(0, 0), Vector2.new(0, 0), 90)
	buildEdge("Bottom", UDim2.fromScale(1, 0.34), UDim2.fromScale(0, 1), Vector2.new(0, 1), 270)
	buildEdge("Left", UDim2.fromScale(0.26, 1), UDim2.fromScale(0, 0), Vector2.new(0, 0), 0)
	buildEdge("Right", UDim2.fromScale(0.26, 1), UDim2.fromScale(1, 0), Vector2.new(1, 0), 180)
end

--[[
	GRIT — the permanent, always-on layer that makes the game feel like a horror
	game rather than a shooting range with zombies in it.

	Two things, both deliberately almost invisible:

	  A DARK VIGNETTE at the corners, separate from the red damage one above. It
	  is on at all times at a level you cannot consciously see, and it does the
	  same job a camera lens does — it pulls the eye to the centre of the frame
	  and makes the edges of the screen feel like the edges of what you can see,
	  rather than where the monitor stops.

	  A SLOW BREATHE on that vignette, a few percent over several seconds. Static
	  darkness reads as a UI element; darkness that moves reads as the room.

	Both are capped low on purpose. The moment a player notices this layer, it has
	stopped being atmosphere and started being something between them and the
	horde — and the whole design rule here is that readability beats mood.
]]
local GRIT_BASE = 0.30 -- resting opacity of the corner darkening
local GRIT_BREATHE = 0.05 -- how far it drifts either side of that
local GRIT_BREATHE_RATE = 0.22 -- cycles per second: slow enough to feel like breath
local GRIT_COLOR = Color3.fromRGB(4, 3, 3)

local gritEdges: { Frame } = {}

local function buildGritEdge(name: string, size: UDim2, position: UDim2, anchor: Vector2, rotation: number)
	local frame = newFrame(vignetteGui, name, GRIT_COLOR, 1 - GRIT_BASE)
	frame.Size = size
	frame.Position = position
	frame.AnchorPoint = anchor
	-- Under the damage vignette and everything else: this is the floor of the
	-- stack, not a thing that ever covers information.
	frame.ZIndex = 0

	local gradient = Instance.new("UIGradient")
	gradient.Rotation = rotation
	gradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.55, 0.82),
		NumberSequenceKeypoint.new(1, 1),
	})
	gradient.Parent = frame

	table.insert(gritEdges, frame)
end

local function buildGrit()
	buildGritEdge("GritTop", UDim2.fromScale(1, 0.30), UDim2.fromScale(0, 0), Vector2.new(0, 0), 90)
	buildGritEdge("GritBottom", UDim2.fromScale(1, 0.34), UDim2.fromScale(0, 1), Vector2.new(0, 1), 270)
	buildGritEdge("GritLeft", UDim2.fromScale(0.30, 1), UDim2.fromScale(0, 0), Vector2.new(0, 0), 0)
	buildGritEdge("GritRight", UDim2.fromScale(0.30, 1), UDim2.fromScale(1, 0), Vector2.new(1, 0), 180)
end

--[[ One sine, four writes, and only when the value actually moved enough to be
     worth the property assignment. ]]
local gritApplied = -1

local function updateGrit(now: number)
	local level = GRIT_BASE + math.sin(now * math.pi * 2 * GRIT_BREATHE_RATE) * GRIT_BREATHE
	if math.abs(level - gritApplied) < 0.004 then
		return
	end
	gritApplied = level
	local transparency = 1 - level
	for _, edge in gritEdges do
		edge.BackgroundTransparency = transparency
	end
end

local function buildBile()
	bileLayer = newFrame(vignetteGui, "Bile", COLOR.Bile, 1)
	bileLayer.Size = UDim2.fromScale(1, 1)
	bileLayer.Visible = false

	for index = 1, BILE_BLOBS do
		local blob = newFrame(bileLayer, "Blob" .. index, COLOR.Bile, 0.1)
		blob.AnchorPoint = Vector2.new(0.5, 0.5)
		local size = random:NextNumber(0.18, 0.42)
		blob.Size = UDim2.fromScale(size, size * random:NextNumber(0.6, 1.2))
		blob.Position = UDim2.fromScale(random:NextNumber(0.05, 0.95), random:NextNumber(0.05, 0.95))
		blob.Rotation = random:NextNumber(0, 180)

		local shape = Instance.new("UICorner")
		shape.CornerRadius = UDim.new(1, 0)
		shape.Parent = blob

		bileBlobs[index] = blob
	end
end

local function buildIndicators()
	for index = 1, INDICATOR.MaxSimultaneous do
		local arrow = newFrame(overlayRoot, "Damage" .. index, INDICATOR.Color, 1)
		arrow.AnchorPoint = Vector2.new(0.5, 0.5)
		arrow.Size = UDim2.fromOffset(INDICATOR.Width, INDICATOR.Height)
		arrow.Visible = false

		-- Faded at both ends so the bar reads as an arc of the damage ring
		-- rather than as a floating rectangle.
		local gradient = Instance.new("UIGradient")
		gradient.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.5, 0),
			NumberSequenceKeypoint.new(1, 1),
		})
		gradient.Parent = arrow
		-- It is turned to any angle, and only a frame with a corner has smooth edges then.
		Widgets.round(arrow)

		indicators[index] = { frame = arrow, position = Vector3.zero, age = math.huge }
	end
end

local function buildStatus()
	statusPanel = newFrame(overlayRoot, "Status", COLOR.Background, 1)
	statusPanel.AnchorPoint = Vector2.new(0.5, 0)
	statusPanel.Visible = false

	--[[ The stencil face, scoped to the one line that says what has happened.
	     YOU ARE DEAD is the most dramatic thing this interface ever says and it
	     was set in the same grotesque as a settings row. ]]
	statusTitle = newLabel(statusPanel, "Title", FONT.Sign, TEXT.Heading, COLOR.TextPrimary)

	statusLine = newLabel(statusPanel, "Line", FONT.Body, TEXT.Body, COLOR.TextSecondary)
	statusLine.RichText = true -- for the helper's name in their colour

	statusWarning = newLabel(statusPanel, "Warning", FONT.Heading, TEXT.Body, COLOR.Danger)
	-- Nothing is behind any of the three but the street, and it may be noon.
	for _, label in { statusTitle, statusLine, statusWarning } do
		Widgets.outlined(label)
	end

	--[[ Somebody is picking you up. This is the single most important thing a
	     downed player can know, and it is the difference between holding still
	     and crawling away from the person helping. ]]
	statusProgress = newFrame(statusPanel, "Revive", COLOR.Background, 0.3)
	statusProgress.AnchorPoint = Vector2.new(0.5, 0)
	statusProgress.Visible = false

	statusProgressFill = RoundBar.fill(statusProgress, "Fill", COLOR.AccentBright)
end

--[[ Puts the card where this screen has the room for it (TouchLayout.statusRoom),
     as wide as its words, so that on the narrowest phones it is as near the
     middle as the pad lets it be. ]]
local function placeStatus()
	local screen = TouchLayout.now()
	local shape = if screen.short then STATUS_SHORT else STATUS_FULL
	local left, right, top = TouchLayout.statusRoom(screen)
	local width = shape.bar.across
	for _, entry in
		{
			{ statusTitle, shape.title, statusTitle.Text },
			{ statusLine, shape.line, state.statusPlain },
			{ statusWarning, shape.warning, statusWarning.Text },
		}
	do
		local label, row, words = entry[1], entry[2], entry[3]
		-- A helper with a very long name is set smaller, never cut.
		label.TextSize = TouchLayout.fitText(words, label.Font, right - left, row.size, TEXT.Tiny)
		label.Position = UDim2.fromOffset(0, row.y)
		label.Size = UDim2.new(1, 0, 0, row.tall)
		width = math.max(width, 2 * math.ceil(TouchLayout.textWidth(words, label.TextSize, label.Font) / 2))
	end
	statusProgress.Position = UDim2.new(0.5, 0, 0, shape.bar.y)
	statusProgress.Size = UDim2.fromOffset(shape.bar.across, shape.bar.tall)

	width = math.min(width, right - left)
	statusPanel.Position = UDim2.fromOffset(TouchLayout.middle(screen, left, right, width), top)
	statusPanel.Size = UDim2.fromOffset(width, shape.bar.y + shape.bar.tall)
end

local function buildCard()
	cardPanel = newFrame(overlayRoot, "Card", COLOR.Background, 1)
	cardPanel.Size = UDim2.fromScale(1, 1)
	cardPanel.Visible = false

	cardBack = newFrame(cardPanel, "Scrim", COLOR.Background, 1)
	cardBack.Size = UDim2.fromScale(1, 1)
	-- The dark behind the words goes to the glass; the words stay in the safe area.
	SafeArea.cover(cardBack)

	-- showCard sets the font per card; this is only the resting state.
	cardTitle = newLabel(cardPanel, "Title", FONT.Display, TEXT.Title, COLOR.TextPrimary)
	cardTitle.AnchorPoint = Vector2.new(0.5, 1)
	cardTitle.Position = UDim2.fromScale(0.5, 0.5)
	cardTitle.Size = UDim2.new(0, 1100, 0, TEXT.Title + 12)
	cardTitle.TextTransparency = 1

	cardSubtitle = newLabel(cardPanel, "Subtitle", FONT.Heading, TEXT.Large, COLOR.TextSecondary)
	cardSubtitle.AnchorPoint = Vector2.new(0.5, 0)
	cardSubtitle.Position = UDim2.new(0.5, 0, 0.5, LAYOUT.ElementGap * 2)
	cardSubtitle.Size = UDim2.new(0, 900, 0, 32)
	cardSubtitle.TextTransparency = 1
end

local function build()
	vignetteGui = Instance.new("ScreenGui")
	vignetteGui.Name = "FL_Vignette"
	vignetteGui.ResetOnSpawn = false
	vignetteGui.IgnoreGuiInset = true
	vignetteGui.DisplayOrder = UITheme.DisplayOrder.Vignette
	vignetteGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	SafeArea.bleed(vignetteGui)
	vignetteGui.Parent = player:WaitForChild("PlayerGui")
	trove:add(vignetteGui)

	overlayGui = Instance.new("ScreenGui")
	overlayGui.Name = "FL_Overlay"
	overlayGui.ResetOnSpawn = false
	overlayGui.IgnoreGuiInset = true
	overlayGui.DisplayOrder = UITheme.DisplayOrder.Overlay
	overlayGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	overlayGui.Parent = player:WaitForChild("PlayerGui")
	trove:add(overlayGui)

	overlayRoot = ScaleLayer.new(overlayGui, "Scaled")

	--[[ The fade owns its own layer above everything, including whatever the main
	     menu draws: it is the seam between the round and the menu, and a seam
	     something else can appear through is not a seam. ]]
	fadeGui = Instance.new("ScreenGui")
	fadeGui.Name = "FL_Fade"
	fadeGui.ResetOnSpawn = false
	fadeGui.IgnoreGuiInset = true
	fadeGui.DisplayOrder = UITheme.DisplayOrder.Fade
	fadeGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	SafeArea.bleed(fadeGui)
	fadeGui.Parent = player:WaitForChild("PlayerGui")
	trove:add(fadeGui)

	fadeLayer = newFrame(fadeGui, "Black", COLOR.Background, 1)
	fadeLayer.Size = UDim2.fromScale(1, 1)
	fadeLayer.Visible = false

	-- Behind the edges: the flat darkening that being downed or dead adds.
	scrim = newFrame(vignetteGui, "Scrim", COLOR.Background, 1)
	scrim.Size = UDim2.fromScale(1, 1)

	--[[ Not on a handheld, where UI/Dread's bands are drawn strong enough to do both
	     jobs (UITheme.Dread.MobileScale): four big see-through layers fewer, all round. ]]
	if not Device.isHandheld() then
		buildGrit()
	end
	buildVignette()
	LensBlood.build(vignetteGui)
	buildBile()

	tintLayer = newFrame(vignetteGui, "Tint", COLOR.Accent, 1)
	tintLayer.Size = UDim2.fromScale(1, 1)
	tintLayer.Visible = false

	buildIndicators()
	buildStatus()
	buildCard()

	grade = Instance.new("ColorCorrectionEffect")
	grade.Name = "FL_Overlay"
	grade.Enabled = false
	grade.Saturation = 0
	grade.TintColor = Color3.new(1, 1, 1)
	grade.Parent = Lighting
	trove:add(grade)

	personalGrade = Instance.new("ColorCorrectionEffect")
	personalGrade.Name = "FL_PlayerBrightness"
	personalGrade.Enabled = false
	personalGrade.Parent = Lighting
	trove:add(personalGrade)
end

-- ── vignette and grade ──────────────────────────────────────────────────────

local function refreshHealth()
	local health = math.max(Attributes.get(player, PA.Health, MAX_HEALTH), 0)
	local temp = math.max(Attributes.get(player, PA.TempHealth, 0), 0)
	state.healthFraction = math.clamp((health + temp) / MAX_HEALTH, 0, 1)

	--[[ A medkit or pills, and getting up again: a hand goes over the visor. A little at a
	     time (a weapon that heals as it hits) wipes nothing, and what somebody on the
	     floor has instead of health is no medkit. ]]
	local standing = Attributes.get(player, PA.State, STATE.Spectating)
	if
		healthBefore >= 0
		and health + temp - healthBefore >= SCREEN_BLOOD.WipeHealth
		and (standing == STATE.Healthy or standing == STATE.Hurt)
	then
		LensBlood.wipe()
	end
	healthBefore = health + temp
end

--[[ What a teammate's hold on this player is, by the state it gets them out of.
     In any other state there is nothing to be helped with. ]]
local HELPING: { [string]: string } = table.freeze({
	[STATE.Incapacitated] = "REVIVING YOU",
	[STATE.LedgeHanging] = "PULLING YOU UP",
	[STATE.Dead] = "BRINGING YOU BACK",
})

--[[ The revive clock, as seen by the person it is for. ]]
local function refreshReviveProgress()
	local progress = if HELPING[state.survivorState] then Attributes.get(player, PA.ReviveProgress, 0) else 0
	if state.pin then
		-- The taps that tear them free, out of the ones it takes.
		progress = state.pin.share
	end
	local bar = (if TouchLayout.now().short then STATUS_SHORT else STATUS_FULL).bar
	statusProgress.Visible = progress > 0
	statusProgressFill.Size = RoundBar.size(math.clamp(progress, 0, 1), bar.across / bar.tall)
end

-- The seconds until that is done, or nil while nobody is at it.
local function readHelp(): number?
	return if HELPING[state.survivorState] then HelpClock.seconds(player) else nil
end

--[[ "NICK IS REVIVING YOU · 3". Who, because that is somebody to cover; how long,
     because the bar under it says only that it is going well. As it is drawn, with
     the name in its colour, and as plain words, which are what is measured. ]]
local function helpLine(seconds: number): (string, string)
	if HelpClock.isWally(player) then
		local rest = if state.survivorState == STATE.LedgeHanging then "PULLING" else "GETTING"
		rest = string.format(" IS %s YOU UP \194\183 %d", rest, seconds)
		return Identity.tint("WALLY", WallyConfig.GlowColor) .. rest, "WALLY" .. rest
	end
	local helper = HelpClock.helper(player)
	local rest = string.format(" IS %s \194\183 %d", HELPING[state.survivorState], seconds)
	return (if helper then Identity.rich(helper) else "SOMEBODY") .. rest,
		(if helper then Identity.name(helper) else "SOMEBODY") .. rest
end

local function refreshState()
	local before = state.survivorState
	state.survivorState = Attributes.get(player, PA.State, STATE.Spectating)
	state.blackAndWhite = Attributes.get(player, PA.IsBlackAndWhite, false)

	local downed = state.survivorState == STATE.Incapacitated or state.survivorState == STATE.LedgeHanging
	local dead = state.survivorState == STATE.Dead
	if dead and before ~= STATE.Dead then
		state.diedAt = os.clock()
		state.watching = false
	end
	local seconds = readHelp()
	state.helpSeconds = seconds
	local pin = PinCard.read()
	state.pin = pin

	-- A death that has cleared off comes back for somebody bringing this player back: it is news again.
	statusPanel.Visible = downed or pin ~= nil or (dead and (seconds ~= nil or not state.watching))
	statusWarning.TextColor3 = if pin then COLOR.AccentBright else COLOR.Danger
	local line, plain = "WAITING FOR HELP", "WAITING FOR HELP"
	if seconds then
		line, plain = helpLine(seconds)
	end
	if dead then
		--[[
			A death that is the last one says so, in as many words.

			Three deaths ends a survivor's round — see GameConfig's DeathsPerRound
			— and a promise to be back under a body that will not be would be the
			cruellest possible thing to leave on screen. Nor is the last life
			something to find out by dying on it: the count is on the card for
			every death before that too, so a player who is one away knows it while
			they still have a say in the matter.
		]]
		local eliminated = Attributes.get(player, PA.Eliminated, false) == true
		--[[ In EVERY MAN FOR THEMSELVES out is out, and there is a card for it (RivalsController),
		     which takes this one's place in a moment. ]]
		local rivals = Rivals.isOn()
		statusTitle.Text = if eliminated
			then if rivals then "YOU ARE OUT" else "OUT FOR THE ROUND"
			else KilledBy.title(state.diedAt) or "YOU ARE DEAD"
		statusTitle.TextColor3 = COLOR.Danger
		if eliminated or not seconds then
			line = if eliminated and not rivals
				then "SPECTATING UNTIL THE NEXT ROUND"
				else DeathNotice.wayBack(player)
			plain = line
		end
		statusWarning.Text = DeathNotice.lives(player)
	elseif downed then
		statusTitle.Text = if state.survivorState == STATE.LedgeHanging then "HANGING ON" else "YOU ARE DOWN"
		-- The words' red, as on the team's panels: the bar's is too dark to read letters in.
		statusTitle.TextColor3 = COLOR.Danger
		-- Black and white is the difference between "get me up" and "get me up
		-- or that is the campaign", so it says so in as many words.
		statusWarning.Text = if state.blackAndWhite then "BLACK AND WHITE — THE NEXT DOWN IS FATAL" else ""
	elseif pin then
		statusTitle.Text = pin.title
		statusTitle.TextColor3 = COLOR.Danger
		line, plain = pin.line, pin.plain
		statusWarning.Text = pin.warning
	end
	if downed or dead or pin then
		statusLine.Text = line
		state.statusPlain = plain
		placeStatus()
	end
	refreshReviveProgress()
end

--[[ Whether the death has been told and there is a teammate to give the screen
     to. Asked every frame because nothing announces either: the camera can lose
     its teammate, and find another, at any moment of the wait. ]]
local function updateWatching(now: number)
	local watching = false
	-- Once somebody has won EVERY MAN FOR THEMSELVES a death says nothing: it would stand behind the map vote.
	local won = Rivals.isOn() and Attributes.get(Workspace, GA.WavePhase, "") == "Over"
	if state.survivorState == STATE.Dead and (won or now - state.diedAt >= DEATH_LOOK) then
		local spectate = Registry.find("SpectateController")
		watching = spectate ~= nil
			and typeof(spectate.hasTarget) == "function"
			and spectate:hasTarget() == true
		-- Out of EVERY MAN FOR THEMSELVES: its card is up, or was, whoever is left to watch.
		watching = watching or won or (Rivals.isOn() and Attributes.get(player, PA.Eliminated, false) == true)
	end
	--[[ Or the last of the others has gone down while the card was up, and what it
	     promises is over (DeathNotice). ]]
	local broken = statusPanel.Visible
		and state.survivorState == STATE.Dead
		and (
			statusWarning.Text ~= DeathNotice.lives(player)
			-- BACK IN 4, 3, 2: a second nearer.
			or (
				Rivals.isOn()
				and state.helpSeconds == nil
				and state.statusPlain ~= DeathNotice.wayBack(player)
			)
		)
	if watching ~= state.watching or broken then
		state.watching = watching
		refreshState()
	end
end

--[[ Somebody's help beginning, ending, or a second nearer. Asked every frame as
     well: the server says when it will be done, and nothing after that. One
     attribute, and only while there is something to be helped with. A pin's card is
     asked the same way, for the friend who is running. ]]
local function updateHelp()
	if readHelp() ~= state.helpSeconds or not PinCard.same(PinCard.read(), state.pin) then
		refreshState()
	end
end

--[[ Where the heart is in its beat, 0 to 1: two quick knocks and a rest, which is what a
     heart does and a sine is not. REDUCE MOTION has it at rest halfway. ]]
local function heartAt(now: number): number
	if UiMotion.isReduced() then
		return 0.5
	end
	local t = (now * VIGNETTE.PulseSpeed * 0.75) % 1
	return math.max(math.exp(-((t - 0.12) / 0.075) ^ 2), 0.7 * math.exp(-((t - 0.36) / 0.1) ^ 2))
end

local function updateVignette(dt: number, now: number)
	local target = 0
	local downed = state.survivorState == STATE.Incapacitated or state.survivorState == STATE.LedgeHanging

	if downed then
		target = VIGNETTE.IncapIntensity
	elseif state.survivorState == STATE.Dead or state.survivorState == STATE.Spectating then
		target = 0
	elseif state.healthFraction < VIGNETTE.HurtStart then
		local hurt = 1 - state.healthFraction / VIGNETTE.HurtStart
		target = VIGNETTE.MaxIntensity * hurt
		-- Under the hurt line the edges breathe. It is the visual half of the
		-- heartbeat the audio plays, and it is what makes low health feel like
		-- a condition rather than a number.
		-- Harder the nearer the end is.
		target *= 1 - (0.2 + 0.25 * hurt * hurt) * (1 - heartAt(now))
	end

	if now < state.hitFlashUntil then
		target = math.min(target + HIT_FLASH, VIGNETTE.IncapIntensity)
	end

	state.vignette += (target - state.vignette) * math.min(dt * VIGNETTE_CHASE, 1)
	if math.abs(state.vignette - state.vignetteApplied) > 0.004 then
		state.vignetteApplied = state.vignette
		local transparency = 1 - state.vignette
		for _, edge in edges do
			edge.BackgroundTransparency = transparency
		end
	end

	local scrimTarget = if state.watching
		then 1
		elseif state.survivorState == STATE.Dead then 0.35
		elseif downed then 0.82
		else 1
	if math.abs(scrim.BackgroundTransparency - scrimTarget) > 0.004 then
		scrim.BackgroundTransparency += (scrimTarget - scrim.BackgroundTransparency) * math.min(
			dt * VIGNETTE_CHASE,
			1
		)
	end
end

local function updateGrade(dt: number, now: number)
	local saturation = 0
	local tint = Color3.new(1, 1, 1)
	local brightness = 0

	if state.watching then
		saturation = WATCHING_SATURATION
	elseif state.survivorState == STATE.Dead then
		saturation = -1
		brightness = -0.05
	elseif state.survivorState == STATE.Incapacitated or state.survivorState == STATE.LedgeHanging then
		-- Downed drains the colour out of the world; black and white takes the
		-- last of it, so the two states are never confusable.
		saturation = if state.blackAndWhite then -1 else -0.75
	elseif state.blackAndWhite then
		-- Standing, and one down from dead. The health model spends the whole
		-- round building to this and the screen has to say so while the player is
		-- still upright, not only once they are on the floor.
		saturation = STANDING_BW_SATURATION
		brightness = STANDING_BW_BRIGHTNESS
	end

	local bile = if now < state.bileUntil
		then math.clamp((state.bileUntil - now) / state.bileDuration, 0, 1)
		else 0
	if bile > 0 then
		tint = tint:Lerp(COLOR.Bile, 0.45 * bile)
		saturation -= 0.25 * bile
	end

	--[[ Under the adrenaline read below rather than over it, so a shot survivor
	     running through a cloud still gets the warm sharpening the item promises
	     — half of what adrenaline is for is being able to see. ]]
	local smoke = if now < state.smokeUntil
		then math.clamp((state.smokeUntil - now) / state.smokeDuration, 0, 1)
		else 0
	if smoke > 0 then
		tint = tint:Lerp(SMOKE_TINT, 0.5 * smoke)
		saturation -= SMOKE_DRAIN * smoke
		brightness += SMOKE_LIFT * smoke
	end

	local adrenaline = if now < state.adrenalineUntil
		then math.clamp((state.adrenalineUntil - now) / state.adrenalineDuration, 0, 1)
		else 0
	if adrenaline > 0 then
		-- Adrenaline warms and sharpens rather than washing: the point of the
		-- item is that everything gets easier to read, not harder.
		tint = tint:Lerp(COLOR.AccentBright, 0.2 * adrenaline)
		saturation += 0.35 * adrenaline
		brightness += 0.03 * adrenaline
	end

	--[[ Neutral while a cutscene holds the screen (setCutscene). This grade is
	     this player's own state, and the cutscene grades its shots already
	     (CutsceneController's FL_CutsceneGrade): stacked on that, being down or
	     black and white, bile, smoke or adrenaline would tint every shot of an
	     escape the whole team is watching. It clears under the opening black
	     and eases back afterwards to whatever the state is by then; the
	     effects' clocks run on meanwhile, so one the flight outlasted stays
	     gone. The wash, the tint and the edges need nothing here: they draw on
	     FL_Vignette, which the cutscene lifts out of PlayerGui with every
	     other screen. The brightness setting (personalGrade) stays on, being a
	     preference about this screen rather than a state, and a night flight
	     needs it as much as the round does. ]]
	local chase = GRADE_CHASE
	if state.cutscene then
		saturation = 0
		tint = Color3.new(1, 1, 1)
		brightness = 0
		chase = CUTSCENE_GRADE_CHASE
	end

	local alpha = math.min(dt * chase, 1)
	state.saturation += (saturation - state.saturation) * alpha
	state.brightness += (brightness - state.brightness) * alpha
	state.tint = state.tint:Lerp(tint, alpha)

	local active = math.abs(state.saturation) > 0.01 or math.abs(state.brightness) > 0.005
	if active then
		grade.Enabled = true
		grade.Saturation = state.saturation
		grade.Brightness = state.brightness
		grade.TintColor = state.tint
	elseif grade.Enabled then
		grade.Enabled = false
		grade.Saturation = 0
		grade.Brightness = 0
		grade.TintColor = Color3.new(1, 1, 1)
	end

	-- The bile layer itself: green on the lens, thickest at the edges, always
	-- leaving the middle of the frame usable.
	if bile > 0 then
		bileLayer.Visible = true
		bileLayer.BackgroundTransparency = 1 - 0.35 * bile
		for _, blob in bileBlobs do
			blob.BackgroundTransparency = 1 - 0.75 * bile
		end
	elseif bileLayer.Visible then
		bileLayer.Visible = false
	end

	if adrenaline > 0 then
		tintLayer.Visible = true
		tintLayer.BackgroundTransparency = 1 - 0.06 * adrenaline
	elseif tintLayer.Visible then
		tintLayer.Visible = false
	end
end

-- ── blood on the lens ───────────────────────────────────────────────────────

--[[ Which side of the screen a place in the world is on, X right and Y down, or nil when
     there is none to tell. Behind is down. ]]
local function sideOf(position: any): Vector2?
	local camera = Workspace.CurrentCamera
	if not camera or typeof(position) ~= "Vector3" then
		return nil
	end
	local at = camera.CFrame:PointToObjectSpace(position)
	local flat = Vector2.new(at.X, at.Z)
	if flat.Magnitude < 0.5 then
		return nil
	end
	-- From straight ahead it is on neither side: that is LensBlood's to pick.
	if at.Z < 0 and math.abs(at.X) < -at.Z * 0.25 then
		return nil
	end
	return Vector2.new(at.X, math.max(at.Z, 0)).Unit
end

--[[ What the glass shows between hits: the blood on it, drying, and the veins of somebody
     nearly dead, in time with the red edge. ]]
local function updateLens(dt: number, now: number)
	local hurt = 0
	local standing = state.survivorState == STATE.Healthy or state.survivorState == STATE.Hurt
	if standing and bloodEnabled then
		hurt = (SCREEN_BLOOD.VeinsFrom - state.healthFraction)
			/ (SCREEN_BLOOD.VeinsFrom - SCREEN_BLOOD.VeinsAll)
	end
	LensBlood.step(dt, hurt, heartAt(now))
end

-- ── damage indicators ───────────────────────────────────────────────────────

local function addIndicator(position: Vector3)
	local entry = indicators[indicatorCursor]
	indicatorCursor = (indicatorCursor % #indicators) + 1
	entry.position = position
	entry.age = 0
	entry.frame.Visible = true
end

local function updateIndicators(dt: number)
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	--[[ Yaw only. The full camera frame tilts with the view, which skewed the
	     bearing of every hit as the player looked up or down — the same flaw
	     the waypoint ring had. ]]
	local cframe = camera.CFrame
	local look = cframe.LookVector
	local forward = Vector3.new(look.X, 0, look.Z)
	if forward.Magnitude < 1e-3 then
		local up = cframe.UpVector
		forward = Vector3.new(up.X, 0, up.Z) * (if look.Y < 0 then 1 else -1)
	end
	if forward.Magnitude >= 1e-3 then
		cframe = CFrame.lookAt(cframe.Position, cframe.Position + forward.Unit)
	end

	for _, entry in indicators do
		if entry.age < INDICATOR.Duration then
			entry.age += dt
			local alpha = math.clamp(entry.age / INDICATOR.Duration, 0, 1)
			if alpha >= 1 then
				entry.frame.Visible = false
			else
				--[[ Recomputed every frame against the live camera: an arrow
				     that stays where it was drawn while the player spins to face
				     the thing hitting them is worse than no arrow. ]]
				local relative = cframe:PointToObjectSpace(entry.position)
				--[[
					A source that is effectively AT the camera has no direction.

					atan2(0, 0) is zero, and zero is straight ahead — so damage
					from something standing on top of you drew a confident arrow
					at the horizon in front of you. That is not a missing arrow,
					it is a wrong one, and a player turns to face it.

					Hidden instead. The horizontal magnitude is what matters:
					vertical distance is not a direction anything on this ring can
					express, so a Spitter's pool directly underfoot should say
					nothing rather than point north.
				]]
				local flat = Vector2.new(relative.X, relative.Z)
				if flat.Magnitude < INDICATOR.MinDistance then
					entry.frame.Visible = false
					continue
				end
				entry.frame.Visible = true
				local angle = math.atan2(relative.X, -relative.Z)
				entry.frame.Position = UDim2.new(
					0.5,
					math.sin(angle) * INDICATOR.Radius,
					0.5,
					-math.cos(angle) * INDICATOR.Radius
				)
				entry.frame.Rotation = math.deg(angle)
				entry.frame.BackgroundTransparency = alpha * alpha
			end
		end
	end
end

-- ── cards ───────────────────────────────────────────────────────────────────

local function broadcastCinematic(value: boolean)
	value = value or state.cutscene
	if state.cinematic == value then
		return
	end
	state.cinematic = value
	for _, name in
		{
			"HudController",
			"CrosshairController",
			--[[ The hitmarks, the damage numbers and the kill run beside the
			     crosshair, which goes at once rather than fading: a count still
			     on screen under YOU HELD OUT is a count nobody is reading. ]]
			"HitmarkerController",
			"PromptController",
			"SubtitleController",
			"WaveController",
			"TouchController",
			--[[ A placement in progress, which ends at once and cannot start
			     again until the screen comes back. Its ghost stands in the world
			     where the camera's centre ray lands, which in a cutscene is
			     wherever the lens points, and its confirm is bound above
			     InputController, which a cutscene holding input off never
			     reaches. The cards themselves follow the HUD. ]]
			"AbilityController",
			--[[ The loot-room arrow. A chevron over a chapter card is a chevron
			     over the one moment the game is not asking the player to do
			     anything. ]]
			"WaypointController",
			"LessonController",
			--[[ The boss bar and its shards, on their own two ScreenGuis, so
			     hiding the HUD's never hid them: a Tank's bar hanging over YOU
			     HELD OUT, still claiming its slot in the strip, and a kill's
			     slices flying across the card. It gives the slot back while the
			     card is up and comes back lit. ]]
			"BossBarController",
			--[[ The motion pass's moments: the boss card, the finale's IN THE
			     LIGHT box and beam, and the rescue beacons. Every one of them is
			     a moment in the round, and a card that takes the screen ends the
			     round's moments with it. ]]
			"MarqueeController",
			"LastLightController",
			"LifelineController",
			-- Teammates' pings and messages, and the wheel, let go of with nothing said.
			"CalloutController",
			-- Campaign's card in the top strip, when there is one.
			"CampaignController",
			--[[ The teammates' name tags and the turrets' health bars:
			     BillboardGuis in the world, under every ScreenGui, so a cutscene
			     lifting the screens out of PlayerGui never reaches them. A name
			     over a teammate (or over the body a cutscene hides while its
			     stand-in runs) and a bar over a turret, in a shot or through a
			     card. The tags followed the HUD a tick late; the bars never did. ]]
			"NametagController",
			"TurretController",
			--[[ The torch on the camera and the outlines drawn through walls,
			     both measured from the camera: in a cutscene that is a lens on a
			     mast or beside a helicopter, so the torch would light every shot
			     and teammates would show as silhouettes through the mast. Under
			     the end-of-round card the outlines went on drawing through walls.
			     Switched here rather than by CutsceneController itself, so that
			     whichever of the cutscene and the card lets go last is the one
			     that hands them back. ]]
			"FlashlightController",
			"OutlineController",
			--[[ Only for Roblox's player list and emote menu: CoreGui, drawn
			     over every card and over the cutscene's letterbox. The menu is
			     the only writer of both (it already takes the list down while
			     it is up), and brings them back only once a cutscene's fade
			     back up has lifted. ]]
			"MainMenuController",
		}
	do
		local controller = Registry.find(name)
		if controller and typeof(controller.setCinematic) == "function" then
			pcall(controller.setCinematic, controller, value)
		end
	end
end

--[[
	Shows a full-frame card.

	`persist` cards (the end of a round) stay until something replaces them;
	everything else holds for `hold` seconds and leaves. `takeover` cards hide
	the HUD, because a card the HUD shows through reads as a bug — a wave
	announcement does NOT, since the game is still being played underneath it,
	and WaveController draws those on its own layer for exactly that reason.
]]
local function showCard(config: any)
	state.card = config
	state.cardPhase = "in"
	state.cardClock = 0

	cardTitle.Text = string.upper(config.title or "")
	cardTitle.Font = config.font or FONT.Display
	cardTitle.TextSize = config.titleSize or TEXT.Display
	cardTitle.TextColor3 = config.color or COLOR.TextPrimary
	cardSubtitle.Text = string.upper(config.subtitle or "")
	cardSubtitle.Visible = (config.subtitle or "") ~= ""
	cardPanel.Visible = true

	if config.takeover then
		broadcastCinematic(true)
	end
end

local function hideCard()
	state.card = nil
	state.cardPhase = "idle"
	cardPanel.Visible = false
	broadcastCinematic(false)
end

local function updateCard(dt: number)
	local card = state.card
	if not card then
		return
	end

	state.cardClock += dt
	local fadeIn = card.fadeIn or MOTION.Normal
	local fadeOut = card.fadeOut or MOTION.Slow

	if state.cardPhase == "in" then
		state.cardAlpha = math.clamp(state.cardClock / fadeIn, 0, 1)
		if state.cardAlpha >= 1 then
			state.cardPhase = "hold"
			state.cardClock = 0
		end
	elseif state.cardPhase == "hold" then
		state.cardAlpha = 1
		if not card.persist and state.cardClock >= (card.hold or CARD_HOLD) then
			state.cardPhase = "out"
			state.cardClock = 0
		end
	elseif state.cardPhase == "out" then
		state.cardAlpha = 1 - math.clamp(state.cardClock / fadeOut, 0, 1)
		if state.cardAlpha <= 0 then
			hideCard()
			return
		end
	end

	local fade = 1 - state.cardAlpha
	cardTitle.TextTransparency = fade
	cardSubtitle.TextTransparency = math.min(fade * 1.4, 1)
	cardBack.BackgroundTransparency = 1 - (card.scrim or 0.5) * state.cardAlpha
	-- The title settles into place as it arrives. Small, and the only motion on
	-- a card that is otherwise deliberately still.
	cardTitle.Position = UDim2.new(0.5, 0, 0.5, CARD_SLIDE * fade)
end

-- ── event handling ──────────────────────────────────────────────────────────

local function onDamageTaken(payload: any)
	if typeof(payload) ~= "table" then
		return
	end
	state.hitFlashUntil = os.clock() + HIT_FLASH_TIME

	if typeof(payload.sourcePosition) == "Vector3" then
		addIndicator(payload.sourcePosition)
	end
	--[[ Where bodies stay whole, a bad hit only: every scratch of a Common would keep the rim
	     red, and the edge and the arrow say those already. ]]
	local bad = SCREEN_BLOOD.Whole
	if
		GoreConfig.staysWhole()
		and (tonumber(payload.amount) or 0) < bad.BadHit
		and state.healthFraction > bad.BadHealth
	then
		return
	end
	if SCREEN_BLOOD.Enabled and bloodEnabled then
		LensBlood.hit(sideOf(payload.sourcePosition), SCREEN_BLOOD.SplatsPerHit, COLOR.Blood)
	end
end

local function onScreenEffect(payload: any)
	if typeof(payload) ~= "table" then
		return
	end
	local effect = tostring(payload.effect or "")
	local duration = if typeof(payload.duration) == "number" and payload.duration > 0
		then payload.duration
		else nil

	if effect == EFFECT.Bile then
		state.bileDuration = duration or SCREEN_BLOOD.BoomerBileFadeTime
		state.bileUntil = os.clock() + state.bileDuration
	elseif effect == EFFECT.Adrenaline then
		state.adrenalineDuration = duration or GameConfig.Survivor.AdrenalineDuration
		state.adrenalineUntil = os.clock() + state.adrenalineDuration
	elseif effect == EFFECT.Smoke then
		--[[ Extended rather than replaced, and the fade is a constant rather than
		     the payload's duration. Each refresh is worth under half a second, so
		     driving the fade off it would make the wash flicker at the tick rate;
		     what the payload decides is how long it stays UP, and SMOKE_FADE
		     decides how long it takes to go once the refreshes stop. ]]
		state.smokeDuration = SMOKE_FADE
		state.smokeUntil = math.max(state.smokeUntil, os.clock() + (duration or SMOKE_FADE))
	elseif effect == EFFECT.Blood then
		if SCREEN_BLOOD.Enabled and bloodEnabled then
			LensBlood.fan(
				payload.side,
				payload.count or SCREEN_BLOOD.OtherSplats,
				payload.color or COLOR.Blood
			)
		end
	end
end

--[[
	How the round ended, in one line under the title.

	"WAVE 5 OF 7 — 11:42" is the number a team argues about afterwards and the
	one they come back to beat, so it is worth more than a word like "DEFEAT".
]]
local function resultSubtitle(payload: any): string
	if typeof(payload) ~= "table" then
		return ""
	end
	local waves = GameModeConfig.getWaveCount()
	local elapsed = math.max(tonumber(payload.elapsed) or 0, 0)
	local clock = string.format("%d:%02d", elapsed // 60, math.floor(elapsed % 60))

	--[[ Campaign has no fifteenth wave and no clock to beat (RoundEnded.campaign,
	     which only a Campaign round carries): a win counts the light towers,
	     a loss the true count of waves fought, which passes fifteen in
	     overtime. A map with no room for a tower (towersTotal 0) never says
	     "LIGHT TOWERS 0/0": its win counts the waves too. ]]
	local campaign = payload.campaign
	if typeof(campaign) == "table" then
		local wave = math.max(math.floor(tonumber(campaign.wave) or 0), 0)
		local total = math.max(math.floor(tonumber(campaign.towersTotal) or 0), 0)
		if payload.outcome == ROUND.Victory and total > 0 then
			local lit = math.clamp(math.floor(tonumber(campaign.towersLit) or 0), 0, total)
			-- LIGHT TOWERS, or LIGHTS in the Backrooms.
			return string.format(require(Shared.Config.CampaignConfig).Copy.ResultTowers, lit, total, clock)
		end
		return string.format("WAVE %d — %s", wave, clock)
	end

	if payload.everyman ~= nil then
		return "THE LAST ONE STANDING \226\128\148 " .. clock
	end
	if payload.outcome == ROUND.Victory then
		return string.format("ALL %d WAVES — %s", waves, clock)
	end
	local reached = math.clamp(tonumber(payload.waveReached) or 0, 0, waves)
	return string.format("WAVE %d OF %d — %s", reached, waves, clock)
end

--[[
	The result card.

	RoundStateChanged and RoundEnded describe the same moment — the state arrives
	first, the detail a frame behind it — so the card is drawn once and the second
	message fills the subtitle in rather than restarting the fade under the
	player's eye.
]]
-- This player's Versus side, from VersusTeamChanged. Nil outside Versus.
local localTeam: string? = nil

local function showResult(outcome: string, subtitle: string)
	if state.card and state.card.outcome == outcome then
		cardSubtitle.Text = string.upper(subtitle)
		cardSubtitle.Visible = subtitle ~= ""
		return
	end

	local victory = outcome == ROUND.Victory
	--[[ The outcome is the SURVIVORS' half. An infected player in Versus was
	     told "YOU HELD OUT" in green on the round their side lost, so the card
	     is read from whichever side this player was on. ]]
	local infectedSide = localTeam == Enums.Team.Infected
		and Attributes.get(Workspace, GA.Mode, "") == "Versus"
	local won = victory ~= infectedSide
	local title
	if infectedSide then
		title = if victory then "THE SURVIVORS HELD OUT" else "THE HORDE TOOK THEM"
	else
		-- Fifteen minutes and fifteen waves. There is no door to reach and
		-- nowhere to have got to: holding out IS the win condition.
		title = if victory then "YOU HELD OUT" else "THE SURVIVORS DIDN'T MAKE IT"
		--[[ Campaign's win is the other way round: a helicopter, not a clock.
		     Required here, the one place this file speaks Campaign. ]]
		if victory and Attributes.get(Workspace, GA.Mode, "") == GameModeConfig.Modes.Campaign then
			title = require(Shared.Config.CampaignConfig).Copy.ResultTitle
		elseif Rivals.isOn() then
			-- One of them won, and the others did not.
			local winner = tonumber(Workspace:GetAttribute(GA.RivalsWinner)) or 0
			local who = Players:GetPlayerByUserId(winner)
			won = winner == player.UserId
			title = if won
				then "YOU WON"
				else string.upper(if who then who.DisplayName else "SOMEBODY") .. " WINS"
		end
	end
	showCard({
		outcome = outcome,
		title = title,
		subtitle = subtitle,
		color = if won then COLOR.Success else COLOR.Danger,
		titleSize = TEXT.Display,
		persist = true,
		takeover = true,
		scrim = if victory then 0.8 else 0.85,
		fadeIn = MOTION.Cinematic,
	})
end

--[[ Drives the black. Everything else on screen chases its target in the frame
     loop; this is the one full-frame value that has an explicit destination and
     a duration, because a handoff has to finish before the menu appears. ]]
local function fadeTo(value: number, duration: number)
	state.fadeTarget = math.clamp(value, 0, 1)
	state.fadeSpeed = 1 / math.max(duration, 0.01)
	if state.fadeTarget > 0 then
		fadeLayer.Visible = true
	end
end

--[[
	Hands the screen to the main menu.

	MainMenuController belongs to another module that may simply not be there — a
	developer running half a client must still get a readable end to their round —
	so nothing here assumes it. If nothing takes over, the card stays up and the
	server's own post-round timer returns everyone to the lobby.

	It also listens to RoundEnded itself and draws above this layer, so by the time
	the card's beat is over it is normally already showing its scoreboard. Handing
	over then means getting out of the way: no fade, because there is nothing left
	to hide, and above all no second result screen replacing the one the player has
	already started reading. The fade is for the other case — a menu that has not
	reacted — where the black is the seam between the round and the menu.
]]
local MENU_ENTRY_POINTS = { "showResults", "open" }

local function menuIsShowing(menu: any): boolean
	if typeof(menu.isOpen) ~= "function" then
		return false
	end
	local ok, result = pcall(menu.isOpen, menu)
	return ok and result == true
end

local function handOffToMenu(payload: any)
	local menu = Registry.find("MainMenuController")
	if not menu then
		return
	end

	if menuIsShowing(menu) then
		hideCard()
		return
	end

	local entry: string? = nil
	for _, name in MENU_ENTRY_POINTS do
		if typeof(menu[name]) == "function" then
			entry = name
			break
		end
	end
	if not entry then
		return
	end

	local mine = handoffGeneration
	fadeTo(1, MOTION.Cinematic)
	task.delay(MOTION.Cinematic, function()
		if mine ~= handoffGeneration then
			return
		end
		-- The card goes with the round it belonged to, and the takeover with it:
		-- from here the menu owns the screen and covers what it wants covered.
		hideCard()

		local ok, err = pcall(menu[entry], menu, payload)
		if not ok then
			warn(
				string.format("[OverlayController] MainMenuController:%s failed — %s", entry, tostring(err))
			)
		end
		fadeTo(0, MOTION.Cinematic)
	end)
end

--[[ Both the remote and the Workspace attribute report the same transition, so
     this deduplicates on the state itself: whichever arrives first draws the
     card and the other is a no-op. ]]
local function onRoundState(newState: string, payload: any)
	if newState == state.roundState then
		return
	end
	state.roundState = newState
	handoffGeneration += 1

	if newState == ROUND.TeamWipe or newState == ROUND.Victory then
		showResult(newState, (typeof(payload) == "table" and tostring(payload.subtitle or "")) or "")
		return
	end

	-- Anything else means another round is on its way in: clear whatever the last
	-- one left on screen, including a takeover that was handed to the menu.
	if state.card and state.card.persist then
		hideCard()
	elseif state.cinematic then
		broadcastCinematic(false)
	end
	fadeTo(0, MOTION.Cinematic)
end

--[[ The end of the round, with the detail the state change did not carry. This
     is also the one place the client hands the screen over, because RoundEnded
     is the only message that means "this round is finished", as opposed to
     "somebody joined a lobby". ]]
local function onRoundEnded(payload: any)
	if typeof(payload) ~= "table" then
		return
	end
	local outcome = tostring(payload.outcome or "")
	if outcome ~= ROUND.Victory and outcome ~= ROUND.TeamWipe then
		return
	end

	onRoundState(outcome, payload)
	showResult(outcome, resultSubtitle(payload))

	local mine = handoffGeneration
	task.delay(HANDOFF_DELAY, function()
		if mine == handoffGeneration then
			handOffToMenu(payload)
		end
	end)
end

-- ── frame loop ──────────────────────────────────────────────────────────────

local function updateFade(dt: number)
	if state.fade == state.fadeTarget then
		return
	end
	local step = dt * state.fadeSpeed
	state.fade = if state.fadeTarget > state.fade
		then math.min(state.fade + step, state.fadeTarget)
		else math.max(state.fade - step, state.fadeTarget)
	fadeLayer.BackgroundTransparency = 1 - state.fade
	if state.fade <= 0 then
		fadeLayer.Visible = false
	end
end

local function update(dt: number)
	local now = os.clock()
	updateGrit(now)
	updateWatching(now)
	updateHelp()
	updateVignette(dt, now)
	updateGrade(dt, now)
	updateLens(dt, now)
	updateIndicators(dt)
	updateCard(dt)
	updateFade(dt)
end

-- ── public API ──────────────────────────────────────────────────────────────

function OverlayController:showCard(title: string, subtitle: string?, color: Color3?)
	showCard({
		title = title,
		subtitle = subtitle or "",
		color = color or COLOR.TextPrimary,
		titleSize = TEXT.Display,
		hold = CARD_HOLD,
		scrim = 0.5,
	})
end

function OverlayController:clearCard()
	if state.card then
		hideCard()
	end
end

function OverlayController:isCinematic(): boolean
	return state.cinematic
end

--[[ Where the card of a player who is held, down or dead is, in reference px, for whoever has to
     keep off it: left, top, right and bottom, or nothing while it is not up. ]]
function OverlayController:getCardBox(): (number?, number?, number?, number?)
	if not statusPanel.Visible then
		return nil, nil, nil, nil
	end
	local at, size = statusPanel.Position, statusPanel.Size
	local half = size.X.Offset / 2
	return at.X.Offset - half, at.Y.Offset, at.X.Offset + half, at.Y.Offset + size.Y.Offset
end

--[[ What got a player who is dead (KilledBy.kind), for the tip that is about it. Nil while they
     are not, or when nobody can say. ]]
function OverlayController:getKiller(): string?
	return if state.survivorState == STATE.Dead then KilledBy.kind(state.diedAt) else nil
end

--[[ The helicopter cutscene's hold on the screen: everything the takeover
     cards hide, hidden for as long as it runs. Kept apart from the cards so
     that whichever of the two lets go last is the one that gives the HUD back.
     Pushed to every controller in broadcastCinematic's list before this
     returns, so whatever the cutscene does next is already off screen. The
     grade goes neutral for it too: see updateGrade. ]]
function OverlayController:setCutscene(value: boolean)
	state.cutscene = value == true
	local card = state.card
	broadcastCinematic(card ~= nil and card.takeover == true)
end

--[[ Points an arrow at a world position for UITheme.DamageIndicator.Duration.
     Public so a future melee or special-attack path can flag a direction the
     damage remote does not describe. ]]
function OverlayController:addDamageIndicator(position: Vector3)
	if typeof(position) == "Vector3" then
		addIndicator(position)
	end
end

--[[ Whether blood may be drawn on the lens. Pushed by SettingsController from
     the gore setting; see `bloodEnabled`. `less` is LOW. ]]
function OverlayController:setBloodEnabled(value: boolean, less: boolean?)
	bloodEnabled = value ~= false
	LensBlood.setShare(if not bloodEnabled then 0 elseif less then SCREEN_BLOOD.LowShare else 1)
end

--[[
	The player's own brightness, for a game that ends in the dark.

	AtmosphereService takes the map from a low orange sun to pitch black over
	fifteen waves, and that ramp is tuned against one screen in one room. A phone
	in daylight, a cheap panel, or somebody who simply cannot see into the gloom
	all end up playing a different game. This is the lever for that, and it is
	deliberately a CLIENT-side grade: it changes nothing for anybody else, and
	the server's own look — which is where the atmosphere lives — is untouched.

	`scale` is 1.0 for the game as designed. It drives Brightness rather than
	Exposure because exposure lifts the whole image including the fog, which
	turns the dark into grey soup; brightness lifts the mid-tones and leaves the
	fog where the artist put it. The matching contrast trim keeps the blacks from
	going flat as it opens up.

	Disabled outright at 1.0 rather than left running at zero: a ColorCorrection
	that is enabled costs a full-frame pass whatever its values are, and most
	players will never move this.
]]
local BRIGHTNESS_GAIN = 0.30
local BRIGHTNESS_CONTRAST = 0.16

function OverlayController:setBrightness(scale: number)
	if not personalGrade then
		return
	end
	local wanted = if typeof(scale) == "number" and scale == scale then math.clamp(scale, 0.5, 2) else 1
	if math.abs(wanted - 1) < 0.01 then
		personalGrade.Enabled = false
		return
	end
	personalGrade.Brightness = (wanted - 1) * BRIGHTNESS_GAIN
	personalGrade.Contrast = (wanted - 1) * BRIGHTNESS_CONTRAST
	personalGrade.Enabled = true
end

--[[ `color`, `count` and `side` are for "Blood" and come from GoreController, on a kill:
     whose blood it is, how many splats, and the side of the screen it was thrown to. ]]
function OverlayController:screenEffect(
	effect: string,
	duration: number?,
	intensity: number?,
	color: Color3?,
	count: number?,
	side: Vector2?
)
	onScreenEffect({
		effect = effect,
		duration = duration,
		intensity = intensity,
		color = color,
		count = count,
		side = side,
	})
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

function OverlayController:init()
	build()
	refreshHealth()
	refreshState()

	for _, attribute in { PA.Health, PA.TempHealth } do
		trove:connect(player:GetAttributeChangedSignal(attribute), refreshHealth)
	end
	-- Deaths and Eliminated too: the death card reads both, and they can land a
	-- frame after the state that put it up.
	for _, attribute in { PA.State, PA.IsBlackAndWhite, PA.Deaths, PA.Eliminated } do
		trove:connect(player:GetAttributeChangedSignal(attribute), refreshState)
	end
	trove:connect(player:GetAttributeChangedSignal(PA.ReviveProgress), refreshReviveProgress)
end

function OverlayController:start()
	trove:connect(Remotes.Event.DamageTaken.OnClientEvent, onDamageTaken)
	trove:connect(Remotes.Event.ScreenEffect.OnClientEvent, onScreenEffect)
	-- The death can be on the card before the word who did it.
	KilledBy.listen(trove, refreshState)

	trove:connect(Remotes.Event.RoundStateChanged.OnClientEvent, function(payload: any)
		if typeof(payload) ~= "table" or typeof(payload.state) ~= "string" then
			return
		end
		local body = if typeof(payload.payload) == "table" then payload.payload else payload
		onRoundState(payload.state, body)
	end)

	trove:connect(Remotes.Event.RoundEnded.OnClientEvent, onRoundEnded)
	trove:connect(Remotes.Event.VersusTeamChanged.OnClientEvent, function(payload: any)
		if typeof(payload) == "table" and payload.player == player and typeof(payload.team) == "string" then
			localTeam = payload.team
		end
	end)

	--[[ The round state is also an attribute, which is the only thing a player
	     joining into a finished round will ever see. ]]
	trove:connect(Workspace:GetAttributeChangedSignal(GA.RoundState), function()
		onRoundState(Attributes.get(Workspace, GA.RoundState, ROUND.Lobby), nil)
	end)

	-- The card stands somewhere else under a thumb, and is smaller on a phone.
	trove:add(TouchLayout.onChanged(placeStatus))
	placeStatus()

	trove:connect(RunService.RenderStepped, update)
end

function OverlayController:onInitialState(payload: any)
	refreshHealth()
	refreshState()
	-- Routed through the normal path rather than assigned: somebody joining into
	-- a finished round has to see the card everyone else is already looking at.
	if typeof(payload) == "table" and typeof(payload.roundState) == "string" then
		onRoundState(payload.roundState, nil)
	end
end

function OverlayController:destroy()
	broadcastCinematic(false)
	trove:destroy()
end

Registry.register("OverlayController", OverlayController)

return OverlayController
