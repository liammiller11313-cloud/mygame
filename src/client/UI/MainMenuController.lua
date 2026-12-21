--!nonstrict
--[[
	MainMenuController — the poster the game opens on, and the one it closes on.

	This is the first thing anybody sees, so it is not a game UI. It is a worn
	movie poster: a black field, a handful of white words, and exactly one orange
	thing telling you where to look. Three mode entries, a countdown, one line
	into the settings, and nothing else. Every box that is not on this screen was
	left off on purpose.

	── THE TITLE ───────────────────────────────────────────────────────────────
	FADING in white, LIGHT in orange underneath it, both in UITheme.Font.Stencil
	— the battered typewriter face — and the word LIGHT flickers like a tube
	about to go. It is on the nose, and a zombie game title screen is the one
	place where on the nose is the correct choice.

	The flicker is a handful of scalars driven off the single RenderStepped this
	controller owns: no tween objects, no per-element connections, and nothing
	allocated per frame anywhere in the loop. Every property written in `update`
	is a number.

	── WHAT IS DELIBERATELY NOT IN THIS FILE ───────────────────────────────────
	The title flicker (UI/TitleFlicker), the victory confetti (UI/Confetti), the
	results poster's reveal and layout (UI/ResultsReveal, THE DEBRIEF), the
	title switching on and the feel of PLAY and the nav row (UI/MenuIntro and
	UI/MenuFeel, LIGHTS ON), and the countdown's last ten seconds and the lights
	going out on zero (UI/LastTen, LAST TEN) are all driven from `update` here
	but live in their own modules, and that split is load-bearing rather than
	tidiness.

	Luau allows 200 locals per FUNCTION SCOPE and a module's top level is one
	scope. This file once carried both subsystems' tuning constants alongside its
	own, reached 205, and stopped compiling — the main menu simply never appeared
	and the error was one line in the client's require log:

	    MainMenuController:1930: Out of local registers when trying to allocate
	    layoutColumns: exceeded limit 200

	It is invisible to stylua and selene because the source is entirely valid; it
	just cannot be turned into bytecode. `scripts/audit.py` now counts top-level
	locals and fails well before 200, so the next screen this grows says so in
	CI rather than at the player. If this file needs a new subsystem, give it a
	module — do not shave two constants to fit.

	── WHAT DRIVES IT ──────────────────────────────────────────────────────────
	  * `LobbyStateChanged`  mode, players, countdown, whether a round is running
	                         and how far in. `endsAt` is an absolute server-time
	                         stamp, so the countdown is rendered locally and the
	                         server sends nothing per second.
	  * `RoundEnded`         the result screen: outcome, wave reached, time.
	  * `Player.OnTeleport`  the matchmaker moves players between servers without
	                         telling the client, so the engine's own teleport
	                         signal is what puts "MOVING YOU TO ANOTHER SERVER"
	                         on screen. A player who blinks out mid-menu with no
	                         explanation assumes the game crashed.
	  * `RequestMode`        the only thing this screen sends. The server decides
	                         where the player ends up; the menu just asks.

	── LAYERING ────────────────────────────────────────────────────────────────
	One ScreenGui holds both the menu and the result screen. While either is up
	the world behind it is blurred, the HUD, crosshair and interact prompts are
	hidden, and gameplay input is suspended — a menu that lets you shoot through
	it is a bug. The camera is dropped to Classic for exactly as long as the menu
	is open, because LockFirstPerson pins the mouse to the middle of the screen
	and nothing here would be clickable.

	── KNOWN GAPS (deliberate, not oversights) ─────────────────────────────────
	  * This screen reads `StatsUpdated` and `RoundEnded.scores` first and falls
	    back to what the client can honestly observe about ITSELF; anything it
	    cannot know renders as a dash rather than as a zero, because a fabricated
	    zero is worse than an admitted blank. The fallback is no longer the usual
	    path — Round/StatsService tallies kills, headshots, damage and revives and
	    broadcasts them — but it is kept, because a client that joined mid-round
	    has still seen only its own half of one.
	  * Master volume drives a SoundGroup this controller owns and adopts every
	    client-side Sound under SoundService. World sounds are created by the
	    server on parts in Workspace and are out of its reach until AudioService
	    assigns them a group. The SETTING itself belongs to SettingsController,
	    which owns every preference in the game and draws the panel this screen's
	    SETTINGS line opens; only the bus lives here.
]]

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local AudioConfig = require(Shared.Config.AudioConfig)
local CampaignConfig = require(Shared.Config.CampaignConfig)
local EconomyConfig = require(Shared.Config.EconomyConfig)
local Enums = require(Shared.Enums)
local GameConfig = require(Shared.Config.GameConfig)
local GameModeConfig = require(Shared.Config.GameModeConfig)
local MapConfig = require(Shared.Config.MapConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Trove = require(Shared.Util.Trove)
local UITheme = require(Shared.Config.UITheme)

local GamepadFocus = require(script.Parent.GamepadFocus)
local Widgets = require(script.Parent.Widgets)
local UiSound = require(script.Parent.UiSound)
local FreeCursor = require(script.Parent.FreeCursor)
local LobbyClock = require(script.Parent.LobbyClock)
local Confetti = require(script.Parent.Confetti)
local TitleFlicker = require(script.Parent.TitleFlicker)
local MainMenuStats = require(script.Parent.MainMenuStats)
local ResultsReveal = require(script.Parent.ResultsReveal)
local MenuFeel = require(script.Parent.MenuFeel)
local MenuIntro = require(script.Parent.MenuIntro)
local LastTen = require(script.Parent.LastTen)
local MENU = require(script.Parent.MainMenuLayout)

local COLOR = UITheme.Color
local FONT = UITheme.Font
local LAYOUT = UITheme.Layout
local MOTION = UITheme.Motion
local TEXT = UITheme.TextSize

local GA = Attributes.Game
local PA = Attributes.Player
local MODES = GameModeConfig.Modes
local ROUND = Enums.RoundState

--[[ The menu covers everything the game draws — including OverlayController's
     end-of-round card at Overlay — and is in turn covered by the map vote and
     by the fade that ends a teleport. ]]
local MENU_ORDER = UITheme.DisplayOrder.Menu

--[[ The layout is drawn against a 900px-tall viewport and scaled from there, so
     the poster keeps its proportions on a phone and on a 4K monitor instead of
     turning into a wall of type or a stamp in the corner. The menu keeps its own
     layer list — it has several, and they fade independently — but the FACTOR
     comes from UITheme so the menu and the HUD are never drawn at two different
     sizes across the same transition. ]]

--[[ Not fully opaque: the blurred world stays faintly visible behind the black,
     which is the difference between a menu that sits in front of the game and a
     menu that replaced it. ]]

-- UITheme's durations, expressed as the chase rates the frame loop wants.
local BLUR_SPEED = 1 / MOTION.Normal

-- The left margin every headline, rule and mode entry lines up against.
local TITLE_LINE = TEXT.Title + 6

--[[
	PLAY, and the page behind it.

	The menu used to open straight onto the mode list, which put a decision in
	front of a player before they had been shown anything: two entries with
	nothing above them but a title, and nothing to suggest that SHOP and LOADOUTS
	were things you might want to do FIRST. The mode list is one press deep now,
	behind a single button that says what the game is for.

	Nothing about matchmaking changed — pressing a mode still sends RequestMode
	and the server still decides which server or round you land in. This only
	moved WHEN the question is asked.
]]
--[[ Under LAYOUT.ScreenMargin, because that gap is where it lives — see where it
     is positioned. Wide to stay tappable at the height that leaves it. ]]

local HOVER_SPEED = 1 / MOTION.FastOut

--[[ How long the menu waits for the server to answer a mode request before it
     stops saying SEARCHING. The only slow path is a MemoryStore browse plus a
     teleport attempt; past this something went wrong and silence is the worst
     possible answer. ]]

-- The countdown turns orange here. The last ten seconds are the only ones
-- anybody actually counts, and that is when the number should start shouting.

local MAX_ROWS = math.max(
	GameModeConfig.Classic.MaxPlayers,
	GameModeConfig.Versus.MaxPlayers,
	GameModeConfig.Campaign.MaxPlayers
)

local MainMenuController = {}

local player = Players.LocalPlayer
local trove = Trove.new()

-- ── mode copy ───────────────────────────────────────────────────────────────
-- The numbers are formatted from GameModeConfig rather than typed, so the pitch
-- on the front screen can never end up describing a round length that changed.
local MODE_ENTRIES = {
	{
		id = MODES.Classic,
		title = "CLASSIC",
		line = string.format(
			"%d minutes. %d waves. Survive.",
			GameModeConfig.Classic.TotalDuration // 60,
			GameModeConfig.getWaveCount()
		),
	},
	{
		id = MODES.Versus,
		title = "VERSUS",
		line = "Half of you are the infected.",
	},
}
--[[ Campaign, only while CampaignConfig.Enabled (on since alpha52). Switched
     off, this list is the two entries above and nothing on the page moves.
     Pressing it sends RequestMode("Campaign") like the others. ]]
if CampaignConfig.Enabled then
	table.insert(MODE_ENTRIES, {
		id = MODES.Campaign,
		title = CampaignConfig.Copy.ModeTitle,
		line = CampaignConfig.Copy.ModeLine,
	})
end

--[[ The scoreboard's columns, in order. Where they go — and which one a phone
     drops — is UI/ResultsReveal's layout, which lays the poster out. ]]
local STAT_COLUMNS = {
	{ key = "kills", title = "KILLS" },
	{ key = "headshots", title = "HEADSHOTS" },
	{ key = "damageTaken", title = "DAMAGE TAKEN" },
	{ key = "revives", title = "REVIVES" },
}

-- ── instances ───────────────────────────────────────────────────────────────

local gui: ScreenGui
local blur: BlurEffect
local menuRoot: Frame
local menuLayer: Frame
local resultsRoot: Frame
local resultsLayer: Frame
--[[ The victory burst, built with the results screen. See UI/Confetti.

     Non-nil from `build()` in init() onward, and the frame loop that steps it is
     only connected in start() — Registry runs every init() before any start(),
     so there is no window where `update` can reach this before it exists. Move
     the RenderStepped connection into init() and that stops being true. ]]
local confetti
local teleportRoot: Frame
local teleportLayer: Frame

--[[ Every scaled content layer, and the UIScale driving it. See `newLayer`. ]]
local layers: { { frame: Frame, scale: UIScale } } = {}

local titleKicker: TextLabel
local titleFading: TextLabel
local titleLight: TextLabel
local titleRule: Frame
local briefingColumn: Frame
local navRow: Frame
local navEntries: { any } = {}

local modeEntries: { any } = {}

local lobbyBig: TextLabel
local lobbyCaption: TextLabel
local lobbyMode: TextLabel
local lobbyMap: TextLabel
local lobbyPlayers: TextLabel
local lobbyMessage: TextLabel

local resultOutcome: TextLabel
local resultVerdict: TextLabel
local resultWave: TextLabel
local resultTime: TextLabel
local resultPayout: TextLabel
local resultPayoutLine: TextLabel
local payoutShown: any = nil
local resultRows: { any } = {}
local resultContinue: TextLabel
--[[ The buttons a controller lands on when each screen opens. Held rather than
     looked up, because "the first mode entry" and "the continue button" are the
     only two answers and searching the tree for them every time would be a
     lookup that can silently start returning the wrong thing. ]]
local firstModeButton: TextButton? = nil
local playButton: TextButton? = nil
--[[ Who has a party invite out to this player, and whether the menu is in its
     phone layout. The strapline that carries the invite is hidden on a phone,
     so there it rides on the PLAY label instead or nobody on a phone ever saw
     they had been invited. ]]
local inviteFrom = ""
local compactLayout = false

local function applyPlayLabel()
	-- Searched for, not indexed: UI/MenuFeel hangs it on a face inside PLAY.
	local label = if playButton then playButton:FindFirstChild("Label", true) :: TextLabel? else nil
	if label then
		label.Text = if compactLayout and inviteFrom ~= "" then "PLAY · INVITE" else "PLAY"
	end
end
local playLine: TextLabel? = nil
local backButton: TextButton? = nil
local resultContinueButton: TextButton? = nil
local resultAgainButton: TextButton? = nil
local resultAgain: TextLabel
local resultReturn: TextLabel

local masterGroup: SoundGroup

-- Defined down with the build helpers; declared here so `start` can reach it.
local watchViewport: () -> ()

-- ── state ───────────────────────────────────────────────────────────────────

local state = {
	open = false,
	results = false,
	suppressed = false,
	--[[ A cutscene or an end-of-round card has the screen (setCinematic). Only
	     Roblox's CoreGui reads it: see applyCoreGui. ]]
	cinematic = false,
	--[[ The emote menu is down for a cinematic and was on before it went:
	     the one case applyCoreGui ever switches it back on. ]]
	emotesHeld = false,
	committed = false, -- the server has admitted this player to the round
	--[[ Which page of the menu is up: "Root" is PLAY plus the nav row, "Modes"
	     is the mode list. One field rather than a pile of booleans, so the menu
	     can never be half way between the two. ]]
	page = "Root",
	teleporting = false,
	roundState = ROUND.Lobby,
	--[[ A map vote is on screen. Pushed in by MapVoteController rather than
	     polled, because the menu has no reason to know when votes happen and
	     every reason to get out of the way when one does. ]]
	voteOpen = false,

	pending = "", -- the mode we asked for and have not been answered about
	pendingUntil = 0,
	lastRequestAt = -math.huge,
	message = "",
	messageUntil = 0,

	blur = 0,
	blurTarget = 0,
	countdownShown = -1,
	returnShown = -1,
	returnAt = 0,
	--[[ Whether this poster ends in the main menu (a wipe, or any Campaign round:
	     RoundService sends that team home at ResultsDuration) rather than back
	     to the lobby at PostRoundDuration, so the footer counts the right clock
	     and names where it goes. ]]
	returnHome = false,
	--[[ The poster up is the scoreboard between two Versus halves. Set by every
	     showResults from the server's own say-so, so it is never stale while
	     the poster is up, which is the only time it is read. ]]
	halfTime = false,
	--[[ THE DEBRIEF: the results poster's reveal (UI/ResultsReveal), made with
	     the poster in buildResults. Held here rather than in a local of its
	     own because this file's top level is a budget — see the header. ]]
	reveal = nil :: any,
	--[[ LIGHTS ON, held here for the same reason: the title's intro
	     (UI/MenuIntro), the feel of PLAY and the nav row (UI/MenuFeel), and
	     PLAY's own handle on it, all made in build(). `booted` is whether the
	     menu has opened once — the first open is a cold start, every one after
	     is a return from a round, unless the cold start never got out from
	     under the splash or the map vote, which MenuIntro plays then instead. ]]
	intro = nil :: any,
	feel = nil :: any,
	playFeel = nil :: any,
	booted = false,
	-- What updateFlicker last wrote to LIGHT and its rule, so it writes only a change.
	lightShown = -1,
	ruleShown = -1,
	--[[ LAST TEN: the countdown's last ten seconds — the tick, the punch, the
	     tape — and the lights going out on zero (UI/LastTen), made with the
	     lobby panel in buildLobby. Held here for the same reason as the rest. ]]
	lastTen = nil :: any,
}

--[[ How long past its countdown a half-time poster waits for the next half to
     start before deciding it is not coming and leaving the normal way. The
     server starts the half at the end of the same countdown, so this is a
     backstop against a match that broke at half time, not a wait anybody sees. ]]
local HALF_TIME_GRACE = 30

local lobby = {
	mode = GameModeConfig.DefaultMode,
	countdown = 0,
	endsAt = 0,
	players = 0,
	maxPlayers = GameModeConfig.Classic.MaxPlayers,
	canStart = false,
	--[[ The lobby is deliberately not counting down because nobody in this
	     server has picked a mode yet. Starts true so a menu built before the
	     first LobbyStateChanged says CHOOSE A MODE rather than flashing a
	     countdown state it has no numbers for. ]]
	awaitingChoice = true,
	inProgress = false,
	waveIndex = 0,
	joinable = true,
}

local flicker = TitleFlicker.new()

local restore = {
	--[[ Owned here, written by FreeCursor — these screens nest, so a shared slot
	     would have the inner one hand back the outer one's camera. ]]
	cameraMode = nil :: any,
	cameraZoom = nil :: any,
	cameraMinZoom = nil :: any,
	mouseIcon = nil :: any,
}

-- ── small helpers ───────────────────────────────────────────────────────────

--[[ Calls a method on another controller if it exists, without caring whether it
     does. Every one of these is presentation polish: a client missing its gore
     controller must still get a menu. ]]
local function callController(name: string, method: string, ...: any)
	local controller = Registry.find(name)
	if controller and typeof(controller[method]) == "function" then
		pcall(controller[method], controller, ...)
	end
end

--[[ Roblox has no letter-spacing. The kicker line above the title is the one
     place the poster needs it, so the spaces are baked in once at build. ]]
local function tracked(text: string): string
	local spread = string.gsub(text, "(.)", "%1 ")
	return (string.gsub(spread, "%s+$", ""))
end

local function clockText(seconds: number): string
	local whole = math.max(math.floor(seconds), 0)
	return string.format("%d:%02d", whole // 60, whole % 60)
end

--[[ A hairline. Every division on this screen is one pixel of border or accent —
     never a panel, never a card, and never a drop shadow. ]]
--[[
	A content layer that keeps its layout at any resolution.

	The poster is drawn against a 900px-tall viewport: pixel offsets are chosen
	for that height and would be a wall of type on a phone. A UIScale fixes the
	offsets but would also shrink the layer away from the screen edges, so the
	layer's size is set to 1/scale — after the UIScale multiplies it back up it
	covers the viewport exactly, scale-based positions still resolve against the
	full screen, and every offset inside it scales with the display.
]]
local function newLayer(parent: Instance): Frame
	local frame = Widgets.frame(parent, "Layer", COLOR.Background, 1)
	frame.Size = UDim2.fromScale(1, 1)

	local scale = Instance.new("UIScale")
	scale.Parent = frame

	table.insert(layers, { frame = frame, scale = scale })
	return frame
end

-- ── the master bus ──────────────────────────────────────────────────────────

--[[
	The mixer bus, and the one piece of the options that lives here.

	SettingsController owns every preference in the game — see its header — but
	the SoundGroup every client sound is adopted into is built and held by this
	controller, because adoption happens the moment a sound appears and the menu
	is what is on screen when the first ones do. So the volume setting is pushed
	in here rather than the group being handed out.
]]
function MainMenuController:setMasterVolume(value: number)
	if not masterGroup then
		return
	end
	--[[ The setting times the trim. `value` is the player's fraction and
	     AudioConfig.Mix.MasterVolume is what it is a fraction of -- see there.
	     Multiplied rather than either one winning, so lowering the game's output
	     reaches a player who has already moved the slider. ]]
	local wanted = if typeof(value) == "number" and value == value then math.clamp(value, 0, 1) else 1
	masterGroup.Volume = wanted * AudioConfig.Mix.MasterVolume
end

-- ── suppression: what the menu does to the rest of the client ───────────────

--[[
	CameraController re-applies LockFirstPerson every time the survivor state
	changes, and LockFirstPerson pins the cursor to the centre of the screen —
	which, landing while the menu is up, made everything on it unclickable.

	This used to be a deferred re-take that raced CameraController's own handler
	and hoped to land after it. It no longer has to: CameraController asks
	FreeCursor whether a screen is holding the mouse and stands down while one
	is, so the camera is never taken back from underneath this menu in the first
	place. Kept as a call site because the menu still wants a hook here, and
	because a no-op with a reason beats deleting the connection and rediscovering
	why it existed.
]]
local function reassertFreeCursor()
	if not state.suppressed then
		return
	end
	--[[ Idempotent: FreeCursor counts a screen once however many times it takes,
	     and the properties it writes are the ones already in force. ]]
	FreeCursor.take(restore)
end

--[[ Everything the menu takes over while it is on screen, in one place so it can
     never be half-applied. The HUD is hidden through setVisible rather than
     setCinematic: OverlayController owns the cinematic flag for its end-of-round
     card, and two owners for one boolean is how a HUD ends up stuck off. ]]
--[[ What the menu takes away from the rest of the client, as one call. Split out
     of setSuppressed so it can be re-asserted: the settings panel suppresses the
     same things when it opens over a live round, and handing them back when it
     closes would hand them back over a menu that is still up. ]]
local function pushSuppression(value: boolean)
	callController("HudController", "setVisible", not value)
	callController("CrosshairController", "setVisible", not value)
	callController("PromptController", "setEnabled", not value)
	callController("InputController", "setEnabled", not value)
	-- The touch pad goes with the HUD. Leaving fire buttons live under a menu is
	-- how a phone player shoots the scoreboard.
	callController("TouchController", "setVisible", not value)
	--[[ Same reasoning as the pad: a pause button floating over the scoreboard
	     belongs to neither screen. It has to be told rather than working it out —
	     this menu's backdrop is a plain Frame, and a Frame does not block input
	     in Roblox, so an untold button would sit invisible behind the menu and
	     still be pressable. ]]
	callController("PauseController", "setButtonVisible", not value)
	--[[ The round's moments go with the HUD they belong to: a boss card, an IN
	     THE LIGHT box or a beacon pointing at a teammate means nothing over a
	     scoreboard, and every one of them draws on its own ScreenGui, so hiding
	     the HUD does not hide them. ]]
	callController("MarqueeController", "setVisible", not value)
	callController("LastLightController", "setVisible", not value)
	callController("LifelineController", "setVisible", not value)
	--[[ And the three HUD layers that hiding HudController never reached,
	     because each draws on a ScreenGui of its own: the boss bar (which also
	     gives back its slot in the strip, and lets go of any shards in the
	     air), the wave block with its posters and countdown, and the hitmarks
	     with THE RUN, the kill tags and the damage numbers. This menu's layer
	     covers all three, but "covered" is a scrim's opacity away from
	     "showing through", and a run or a boss stack still counting under the
	     scoreboard is one nobody is reading. ]]
	callController("BossBarController", "setVisible", not value)
	callController("WaveController", "setVisible", not value)
	callController("HitmarkerController", "setVisible", not value)
end

--[[
	Roblox's own CoreGui over this game's screens: the player list and the
	emote menu. This is the one place in the game that writes either, and it
	reads every reason afresh each time, so no two reasons can fight over one.
	pcall'd because SetCoreGuiEnabled throws if the CoreGui is not up yet, and
	a player list that stayed visible is not worth failing a menu open over.
	GetService inline rather than as a file-level local: this file has run
	short of Luau's 200 top-level locals before (audit.py counts them), and
	GetService is a cached lookup.

	THE PLAYER LIST goes away while any of three things has the screen:
	  1. This menu (setSuppressed). The list draws in the top-right corner of
	     the real screen, which is where the Dollars readout is, and it is not
	     a small element: StatsService puts four columns in it — Level, Kills,
	     Wipeouts, Dollars — so it reaches a long way in from the edge. Two
	     things claiming that corner is not a layout that can be tuned; one of
	     them has to go. This one, because the menu already answers what it
	     would tell you: the lobby panel says how many survivors are here and
	     the results screen names every one of them with their numbers, so the
	     platform list on top of that is a second, worse copy. It comes
	     straight back for the round, which is where it is actually read.
	  2. A cutscene or an end-of-round card (setCinematic). It is CoreGui, so
	     the escape lifting this game's own screens never reaches it, and it
	     would sit over the letterbox for the whole flight.
	  3. The cutscene's fade back up (CutsceneController:isFadingUp): the half
	     second its last black takes to lift once it has handed back the
	     screen and the cinematic switch. The list used to come back at once,
	     over a screen still black. The cutscene starts that fade before it
	     lets go of the switch, so setCinematic(false) already finds it here,
	     and it says when the fade has gone (cutsceneFadeEnded).

	THE EMOTE MENU (the "." wheel and its topbar entry) goes for the last two,
	which it draws over just as the list does, and never for this menu. It
	comes back exactly as it was: switched on again only if it was on when it
	went, so anything else in the game that has turned emotes off keeps them
	off. (A switch-off made while a cinematic holds them cannot be told from
	this file's own, so anything that ever turns emotes off belongs here too.)
	Chat is left alone: the team keeps talking through the escape.
]]
local function applyCoreGui()
	local fading = false
	local cutscene = Registry.find("CutsceneController")
	if cutscene and typeof(cutscene.isFadingUp) == "function" then
		local ok, value = pcall(cutscene.isFadingUp, cutscene)
		fading = ok and value == true
	end
	local cinematic = state.cinematic or fading
	local listDown = state.suppressed or cinematic
	local starterGui = game:GetService("StarterGui")
	pcall(starterGui.SetCoreGuiEnabled, starterGui, Enum.CoreGuiType.PlayerList, not listDown)
	local emotes = Enum.CoreGuiType.EmotesMenu
	if cinematic and not state.emotesHeld then
		local ok, on = pcall(starterGui.GetCoreGuiEnabled, starterGui, emotes)
		if ok and on == true then
			-- Held only if the switch-off took; a later write tries again.
			state.emotesHeld = pcall(starterGui.SetCoreGuiEnabled, starterGui, emotes, false)
		end
	elseif not cinematic and state.emotesHeld then
		state.emotesHeld = false
		pcall(starterGui.SetCoreGuiEnabled, starterGui, emotes, true)
	end
end

local function setSuppressed(value: boolean)
	if state.suppressed == value then
		return
	end
	state.suppressed = value

	pushSuppression(value)

	-- Roblox's own player list goes away while this screen is up: see applyCoreGui.
	applyCoreGui()

	state.blurTarget = if value then MENU.BLUR_SIZE else 0

	if value then
		FreeCursor.take(restore)
	else
		FreeCursor.giveBack(restore)
	end
end

local function refreshVisibility()
	--[[
		The menu is never hidden by a map vote. The vote draws OVER it, which is
		what its display order is for.

		This briefly worked the other way and it was wrong, for a reason worth
		recording: the lobby countdown is not a signal that anybody chose
		anything. MatchmakingService counts a player who has picked nothing as a
		vote for the default mode, so the countdown starts within a second of the
		first join — meaning "the countdown is running" and "the player is sitting
		in the menu reading the mode list" are the same twenty seconds. Hiding the
		lobby for the one hid it for the other, and the main menu simply never
		appeared.
	]]
	local lobbyVisible = state.open

	gui.Enabled = state.open or state.results or state.teleporting
	menuRoot.Visible = lobbyVisible
	--[[ The backdrop's flicker runs off RenderStepped, so it is told when it is
	     on screen rather than left running: the menu is hidden for the whole
	     seventeen minutes of a round, and a per-frame connection behind a hidden
	     frame is work per frame for nobody. ]]
	callController("MenuBackdrop", "setActive", lobbyVisible)
	resultsRoot.Visible = state.results
	teleportRoot.Visible = state.teleporting
	setSuppressed(state.open or state.results)

	--[[ A controller has no cursor, so a screen nothing selects is a screen a pad
	     player cannot press a single button on. Selection follows whichever of
	     the three screens is up, and is handed back when none of them is —
	     leaving it on a hidden button eats every D-pad press in the game. ]]
	--[[ Selection follows whatever is actually on screen. With the lobby hidden
	     behind a vote the mode buttons are invisible, and leaving a controller
	     pointed at one would eat every D-pad press the vote wanted. ]]
	if state.voteOpen then
		-- The vote captures its own cards; the menu must not fight it for
		-- selection while it is up.
		GamepadFocus.release(nil)
	elseif state.results then
		--[[ On PLAY AGAIN, not on the way out. A pad landing on RETURN TO LOBBY
		     makes leaving the default action of a screen whose whole purpose is
		     to ask whether you want another go.

		     Not while the debrief is still revealing the poster: both buttons are
		     hidden until their beat, and after a skip they take no press for
		     ResultsReveal's SKIP_HOLD, so that an A mashed through the end of a
		     round cannot fire one unseen; the reveal calls back here itself once
		     they take presses and the A that skipped has been let go. Until then
		     a pad is on nothing of this menu's — the lobby's PLAY, or the last
		     poster's PLAY AGAIN — so a press is a skip or nothing. Only this
		     menu's own selection is handed back:
		     a panel open over the poster keeps its own. ]]
		local reveal = state.reveal
		if reveal and reveal:isRevealing() then
			GamepadFocus.release(resultContinueButton)
		else
			local again = if resultAgainButton and resultAgainButton.Visible then resultAgainButton else nil
			GamepadFocus.capture(again or resultContinueButton)
		end
	elseif lobbyVisible then
		--[[ Whichever page is up. Pointing a pad at a mode entry that PLAY has not
		     revealed yet is pointing it at a hidden button, which eats every D-pad
		     press in the menu. ]]
		GamepadFocus.capture(if state.page == "Modes" then firstModeButton else playButton)
	else
		GamepadFocus.release(nil)
	end
end

--[[
	Shows one page of the menu.

	Root is PLAY; Modes is the list behind it. Everything else on the screen —
	title, nav row, lobby panel, briefing — belongs to both and is untouched
	here, because those are the things a player should be able to reach from
	either page.

	Called on open as well as on the press, so a menu reopened after a round
	always comes back on Root rather than wherever it was left.
]]
local function setPage(page: string)
	state.page = page
	local modes = page == "Modes"

	if playButton then
		playButton.Visible = not modes
	end
	if backButton then
		backButton.Visible = modes
	end
	for _, entry in modeEntries do
		entry.button.Visible = modes
	end

	--[[ No relayout here on purpose: PLAY and the mode stack are both centred in
	     the same band and BACK lives outside it, so the geometry is identical on
	     both pages and only what is VISIBLE changes. That is also what makes the
	     swap read as one screen rather than two. ]]

	--[[ Selection has to move with the page for the same reason the buttons do:
	     a pad left pointing at a hidden entry eats every press. refreshVisibility
	     owns which button that is. ]]
	refreshVisibility()
end

-- ── lobby presentation ──────────────────────────────────────────────────────

local function setMessage(text: string)
	state.message = text
	state.messageUntil = if text == "" then 0 else os.clock() + MENU.MESSAGE_LIFETIME
	lobbyMessage.Text = string.upper(text)
end

--[[ The tag on the right of a mode entry: what would happen if you pressed it,
     or what already did. ]]
local function entryTag(entry: any): (string, Color3)
	if state.pending == entry.id then
		return "SEARCHING", COLOR.Accent
	end
	if lobby.mode ~= entry.id then
		return "", COLOR.TextDim
	end
	if state.committed then
		return "YOU'RE IN", COLOR.Accent
	end
	if lobby.inProgress then
		--[[ A Campaign round past its door is no promise of the next one: its team
		     goes home to the menu when it ends, so the tile says what is true. ]]
		return (if lobby.joinable
			then "JOIN IN PROGRESS"
			elseif lobby.mode == MODES.Campaign then "IN PROGRESS"
			else "NEXT ROUND"),
			COLOR.TextSecondary
	end
	return "THIS SERVER", COLOR.TextDim
end

local applyEntryVisual: (entry: any) -> ()

local function refreshEntries()
	for _, entry in modeEntries do
		local text, color = entryTag(entry)
		entry.tag.Text = text
		entry.tag.TextColor3 = color
		entry.current = lobby.mode == entry.id
		-- Redrawn here too: otherwise the lobby's mode only showed its marker
		-- once hovered, which on a pad or a phone is never.
		applyEntryVisual(entry)
	end
end

--[[ The big number, and what it means. Three honest states: a lobby counting
     down, a round already running, and a lobby with nobody in it to start one. ]]
--[[ Reads the map straight off the Workspace attribute MapService writes, so it
     is correct the instant a swap lands with no extra remote. ]]
local function refreshMapLine()
	if not lobbyMap then
		return
	end
	local id = Attributes.get(Workspace, GA.CurrentMap, "")
	if id == "" then
		lobbyMap.Text = ""
		return
	end
	local definition = MapConfig.get(id)
	lobbyMap.Text = "MAP  " .. (if definition then definition.displayName else string.upper(id))
end

local function refreshLobby()
	lobbyMode.Text = string.upper(lobby.mode)
	lobbyPlayers.Text = string.format("%d / %d SURVIVORS", lobby.players, lobby.maxPlayers)

	if lobby.inProgress then
		local wave = math.max(lobby.waveIndex, 0)
		--[[ A Campaign round's wave index is its stage, which holds at 14
		     through overtime and reads 13 to 15 in the finale, so the count of
		     waves fought is read off its own attribute, as the spectate card a
		     joiner lands on reads it. Only in a Campaign round: the count is
		     not zeroed until the lobby. ]]
		local fought = if Attributes.get(Workspace, GA.Mode, "") == MODES.Campaign
			then math.floor(tonumber(Workspace:GetAttribute(GA.CampaignWave)) or 0)
			else 0
		if fought > 0 then
			wave = fought
		end
		lobbyBig.Text = if wave > 0 then string.format("%d", wave) else "—"
		lobbyBig.TextColor3 = COLOR.TextPrimary
		--[[ And a Campaign round says how far the team has got, for somebody
		     deciding whether to join it: its light towers while it still takes
		     joiners, then THE FINALE from the moment every tower is lit (the
		     door shuts then; the escape is the finale's end). A count of none
		     (no room for a tower) says nothing. start() redraws on both
		     attributes, which LobbyStateChanged is not re-sent for. ]]
		local caption = "WAVE, IN PROGRESS"
		if fought > 0 then
			local stage = Attributes.get(Workspace, GA.CampaignState, "")
			local total = math.floor(tonumber(Workspace:GetAttribute(GA.CampaignTowersTotal)) or 0)
			if stage == "Unlocked" or stage == "Finale" or stage == "Cutscene" then
				caption = CampaignConfig.Copy.LobbyFinale
			elseif lobby.joinable and total > 0 then
				local ever = math.floor(tonumber(Workspace:GetAttribute(GA.CampaignTowersEver)) or 0)
				caption = string.format(CampaignConfig.Copy.LobbyTowers, math.clamp(ever, 0, total), total)
			end
		end
		lobbyCaption.Text = if wave > 0 then caption else "ROUND IN PROGRESS"
		state.countdownShown = -1
	elseif state.committed or lobby.canStart then
		-- The number itself is written by updateCountdown, which also owns the
		-- colour: it is the only thing that knows how little time is left.
		lobbyCaption.Text = "UNTIL IT STARTS"
	elseif lobby.awaitingChoice then
		--[[ Nobody has picked, so there is no clock and the server is not waiting
		     on anyone to arrive — it is waiting on THIS player. Saying WAITING FOR
		     SURVIVORS here was a lie about whose turn it is, and it read as the
		     menu being stuck. ]]
		lobbyBig.Text = "—"
		lobbyBig.TextColor3 = COLOR.TextDim
		lobbyCaption.Text = "CHOOSE A MODE TO START"
		state.countdownShown = -1
	else
		lobbyBig.Text = "—"
		lobbyBig.TextColor3 = COLOR.TextDim
		lobbyCaption.Text = "WAITING FOR SURVIVORS"
		state.countdownShown = -1
	end

	--[[ The clock follows the player out of the menu and over the shop and the
	     loadout screen — see UI/LobbyClock. Being pulled into a round from
	     inside a shop with no warning is the bug that giving people time to
	     browse would otherwise create. ]]
	LobbyClock.set(if lobby.inProgress then 0 else lobby.endsAt, state.committed or lobby.canStart)
	refreshEntries()
end

local function onLobbyState(payload: any)
	if typeof(payload) ~= "table" then
		return
	end

	if typeof(payload.mode) == "string" then
		lobby.mode = payload.mode
	end
	lobby.countdown = tonumber(payload.countdown) or 0
	lobby.endsAt = tonumber(payload.endsAt) or 0
	lobby.players = tonumber(payload.players) or 0
	lobby.maxPlayers = tonumber(payload.maxPlayers) or lobby.maxPlayers
	lobby.waveIndex = tonumber(payload.waveIndex) or 0
	lobby.canStart = payload.canStart == true
	lobby.awaitingChoice = payload.awaitingChoice == true
	lobby.inProgress = payload.inProgress == true
	lobby.joinable = payload.joinable ~= false

	-- Every answer to a RequestMode carries a sentence. Whatever it says, the
	-- request is over and the entry stops claiming to be searching.
	if typeof(payload.message) == "string" and payload.message ~= "" then
		state.pending = ""
		setMessage(payload.message)
	end

	if payload.joined == true then
		state.committed = true
		state.pending = ""
		-- Dropped straight into a live round: there is nothing left to decide,
		-- so the menu gets out of the way instead of waiting for a state change
		-- that already happened.
		if lobby.inProgress then
			MainMenuController:close()
			return
		end
	end

	refreshLobby()
end

-- ── stats ───────────────────────────────────────────────────────────────────
--[[ Counted in UI/MainMenuStats. The result screen below reads the numbers and
     does not produce them, which is the line that split follows. ]]

-- ── result screen ───────────────────────────────────────────────────────────

local function hideRows()
	for _, row in resultRows do
		row.frame.Visible = false
		row.who = nil
	end
end

local function fillRows(scores: any)
	hideRows()
	if typeof(scores) ~= "table" then
		return
	end

	local order = {}
	for name, record in scores do
		if typeof(name) == "string" then
			MainMenuStats.merge(name, record)
			table.insert(order, {
				name = name,
				alive = typeof(record) == "table" and record.alive == true,
				kills = tonumber(MainMenuStats.text(name, "kills")) or -1,
			})
		end
	end

	--[[ Standing first, then by kills, then alphabetically. Sorting a scoreboard
	     by who survived puts the answer to "did we make it" in the same place
	     every time. ]]
	table.sort(order, function(a, b)
		if a.alive ~= b.alive then
			return a.alive
		end
		if a.kills ~= b.kills then
			return a.kills > b.kills
		end
		return a.name < b.name
	end)

	for index, entry in order do
		local row = resultRows[index]
		if not row then
			break
		end
		local isLocal = entry.name == player.Name
		row.frame.Visible = true
		-- Whose row this is, which is how the debrief finds the row a badge belongs on.
		row.who = entry.name

		--[[
			The pass, worn where other people can see it.

			A cosmetic only its owner can look at is not a reward, and until this
			line the accent and the callsign were visible on exactly one screen:
			the CAREER panel belonging to the person who bought them. This is the
			screen every player reads at the end of every round.

			The accent takes over the name's colour, which used to be how "you"
			was marked — so the row's own hairline carries that instead. A cue
			that does not depend on colour is the right one anyway: it still says
			which row is yours when your accent happens to be the same orange.
		]]
		local career = Registry.find("ProgressionController")
		local accent, callsign = nil, ""
		if career and typeof(career.describe) == "function" then
			local ok = nil
			ok, accent, callsign = pcall(career.describe, career, entry.name)
			if not ok then
				accent, callsign = nil, ""
			end
		end

		row.rule.BackgroundColor3 = if isLocal then COLOR.BorderBright else COLOR.Border
		row.rule.BackgroundTransparency = if isLocal then 0.2 else 0.55

		local shown = string.upper(entry.name)
		if callsign ~= "" then
			shown ..= string.format(
				'  <font size="%d" color="rgb(%d,%d,%d)">%s</font>',
				TEXT.Small,
				math.round(COLOR.TextDim.R * 255),
				math.round(COLOR.TextDim.G * 255),
				math.round(COLOR.TextDim.B * 255),
				callsign
			)
		end
		row.name.Text = shown
		row.name.TextColor3 = accent or (if isLocal then COLOR.Accent else COLOR.TextPrimary)

		--[[ The service tag (UI/ServiceTag): the level each player brought into
		     the round, read here once and never again while this poster is up.
		     The award card stamps the new level, and a chip that moved under it
		     would say it first. Nobody who has left gets one — there is no
		     attribute left to read — and ResultsReveal gives the name back the
		     room. Through the Registry, like the callsign, for this file's
		     budget of top-level locals. ]]
		local rank = row.rank
		if rank then
			local serviceTag = Registry.find("ServiceTag")
			local other = Players:FindFirstChild(entry.name)
			local tag = nil
			if serviceTag and other then
				local ok, read = pcall(serviceTag.read, other)
				tag = if ok then read else nil
			end
			rank.frame.Visible = tag ~= nil
			if tag then
				rank.set(tag.level)
			end
		end

		row.status.Text = if entry.alive then "STANDING" else "DIED"
		row.status.TextColor3 = if entry.alive then COLOR.TextSecondary else COLOR.Danger
		for _, cell in row.cells do
			cell.label.Text = MainMenuStats.text(entry.name, cell.key)
			cell.label.TextColor3 = if isLocal then COLOR.TextPrimary else COLOR.TextSecondary
		end
	end
end

--[[ The result screen. SURVIVED is white and quiet; WIPED OUT is the one place
     on this screen red belongs, and it gets the poster voice — the team did not
     lose a match, the light went out on them. ]]
--[[ Draws an itemised payout, or clears the two lines when there is not one.

     The text is always the final figure. WHEN it shows — hidden until its
     beat, counted up from $0, or simply there — is the debrief's to decide,
     so it is told after every write, whether the money landed before the
     poster, during its reveal or after it. ]]
local function applyPayout(payload: any)
	if not resultPayout then
		return
	end
	if typeof(payload) ~= "table" then
		resultPayout.Text = ""
		resultPayoutLine.Text = ""
	else
		local total = math.max(tonumber(payload.total) or 0, 0)
		local kills = math.max(tonumber(payload.kills) or 0, 0)
		local bonus = math.max(tonumber(payload.bonus) or 0, 0)
		local balance = math.max(tonumber(payload.balance) or 0, 0)

		resultPayout.Text = "+" .. EconomyConfig.format(total)

		--[[ The second line says what the money is for: the balance, then
		     GoalBook's line about the next thing to buy, worked out against
		     this payout's own balance so the two halves cannot disagree.
		     GoalBook has already counted this payout into its estimate — it
		     hears `paid` first. Through the Registry: no local of its own.

		     The phone poster's box is Tiny type in a third of the width; at
		     640x360 that is 281 px, which every line of 50 characters or fewer
		     fits (measured from the font, the widest at 278). So on a phone
		     GoalBook gets 50 less the balance's own share, and drops the
		     estimate, then the roster count, to stay inside it. A desktop gets
		     GoalBook's own 38, with half the screen to put it in. ]]
		local held = "BALANCE " .. EconomyConfig.format(balance)
		local book = Registry.find("GoalBook")
		if book and typeof(book.purchase) == "function" then
			local budget = nil
			if state.reveal and state.reveal:isCompact() then
				local phoneChars = 50
				budget = phoneChars - (utf8.len(held .. " · ") or 0)
			end
			local ok, goal = pcall(book.purchase, balance, budget)
			if ok and typeof(goal) == "string" and goal ~= "" then
				held ..= " · " .. goal
			end
		end
		resultPayoutLine.Text = string.format(
			"%s FROM KILLS · %s FOR THE ROUND\n%s",
			EconomyConfig.format(kills),
			EconomyConfig.format(bonus),
			held
		)
	end
	if state.reveal then
		state.reveal:payout(payload)
	end
end

local function showResults(payload: any)
	--[[ Whatever the last poster left behind goes first — confetti still in the
	     air, a reveal half played, its money — so nothing of it can show
	     through this one. ]]
	confetti:clear()
	state.reveal:clear()

	local outcome = if typeof(payload) == "table" then tostring(payload.outcome) else ROUND.TeamWipe
	local survived = outcome == ROUND.Victory
	local waveCount = GameModeConfig.getWaveCount()
	local waveReached = math.clamp(tonumber(payload and payload.waveReached) or 0, 0, waveCount)
	local elapsed = math.max(tonumber(payload and payload.elapsed) or 0, 0)

	resultOutcome.Text = if survived then "SURVIVED" else "WIPED OUT"
	--[[ Last Light. When a flare went up, a victory is one of two things: in the
	     searchlight at zero, or holding the line somewhere else. Both won. ]]
	local extracted = false
	if survived and typeof(payload) == "table" and payload.extraction == true then
		local mine = typeof(payload.extracted) == "table"
			and table.find(payload.extracted, player.Name) ~= nil
		extracted = mine
		resultOutcome.Text = if mine then "EXTRACTED" else "HELD THE LINE"
	end
	resultOutcome.TextColor3 = if survived then COLOR.TextPrimary else COLOR.Danger

	--[[ Wally the Night-Light made it: the verdict's last beat is his. On the
	     verdict line rather than a new one, because on a phone the results
	     column has no row to spare above the scoreboard. Set on every call,
	     like everything here — the poster is built once and reused. ]]
	local wallyMadeIt = survived and typeof(payload) == "table" and payload.wally == true
	resultVerdict.TextColor3 = if wallyMadeIt then COLOR.AccentBright else COLOR.TextSecondary
	if survived then
		resultVerdict.Text = string.format(
			"%d MINUTES. %d WAVES. %s",
			GameModeConfig.Classic.TotalDuration // 60,
			waveCount,
			if wallyMadeIt then "LIGHTS ON, WALLY MADE IT." else "STILL BREATHING."
		)
	elseif waveReached <= 0 then
		resultVerdict.Text = "IT WAS OVER BEFORE THE FIRST WAVE LANDED."
	else
		resultVerdict.Text = string.format("THE LIGHT WENT OUT ON WAVE %d.", waveReached)
	end

	if waveReached <= 0 then
		resultWave.Text = "REACHED   NO WAVES"
	else
		resultWave.Text = string.format(
			"REACHED   WAVE %d OF %d · %s",
			waveReached,
			waveCount,
			string.upper(GameModeConfig.getWave(waveReached).name)
		)
	end

	--[[ Campaign's poster, from the verdict the server froze as the round ended
	     (RoundEnded.campaign, which Classic and Versus never carry). It has no
	     clock and no fifteenth wave: the verdict counts the light towers, and
	     the wave is the true count of waves fought, which passes fifteen in
	     overtime, so it is never "OF 15" and never a Classic wave's name.
	     ESCAPED is for the players who boarded, matched by Name as `extracted`
	     is. A wipe before the first wave keeps the two no-wave lines above. ]]
	if typeof(payload) == "table" and typeof(payload.campaign) == "table" then
		local campaign = payload.campaign
		local copy = CampaignConfig.Copy
		local lit = math.max(math.floor(tonumber(campaign.towersLit) or 0), 0)
		local total = math.max(math.floor(tonumber(campaign.towersTotal) or 0), 0)
		local wave = math.max(math.floor(tonumber(campaign.wave) or 0), 0)
		local escaped = typeof(campaign.escaped) == "table"
			and table.find(campaign.escaped, player.Name) ~= nil

		resultOutcome.Text = if survived and escaped
			then copy.PosterEscaped
			elseif survived then "SURVIVED"
			else "WIPED OUT"
		-- A map with no room for light towers (F9) has no count to give: never "LIGHT TOWERS 0/0".
		local towers = total > 0
		if survived and towers then
			resultVerdict.Text = string.format(
				if wallyMadeIt then copy.PosterVerdictWally else copy.PosterVerdictWin,
				lit,
				total
			)
		elseif survived then
			resultVerdict.Text = if wallyMadeIt
				then copy.PosterVerdictWallyNoTowers
				else copy.PosterVerdictWinNoTowers
		elseif (tonumber(campaign.finaleWave) or 0) > 0 then
			-- With no radio mast (a light tower or the start sent the signal), never AT THE MAST.
			local signal = campaign.signal == true
			local finale = if signal then copy.PosterVerdictFinaleSignal else copy.PosterVerdictFinale
			resultVerdict.Text = if towers
				then string.format(finale, lit, total)
				elseif signal then copy.PosterVerdictFinaleSignalNoTowers
				else copy.PosterVerdictFinaleNoTowers
		elseif wave > 0 then
			resultVerdict.Text = if towers
				then string.format(copy.PosterVerdictLoss, wave, lit, total)
				else string.format(copy.PosterVerdictLossNoTowers, wave)
		end
		if wave > 0 then
			resultWave.Text = string.format(copy.PosterReached, wave)
		end
	end
	resultTime.Text = string.format("TIME SURVIVED   %s", clockText(elapsed))

	--[[
		The payout, if it has arrived.

		RoundPayout and RoundEnded are two remotes fired a moment apart and there
		is no ordering guarantee between them, so this screen draws whichever it
		has and `onPayout` fills the gap if the money lands second. Left blank
		rather than showing a zero: a zero is a claim, and a blank is honest about
		not knowing yet.
	]]
	applyPayout(payoutShown)

	fillRows(payload and payload.scores)

	--[[ Between Versus halves this is a scoreboard, not the end of anything. The
	     server starts the next half itself, and the round state closing this
	     poster is the way out. Its clock used to walk every player out of the
	     match on the stroke of the second half, and PLAY AGAIN has nothing to
	     offer a match that is still going — so the debrief never puts it up. ]]
	state.halfTime = typeof(payload) == "table" and payload.halfTime == true

	--[[
		THE DEBRIEF: everything above is written, and none of it is shown yet.

		UI/ResultsReveal brings the poster up in beats under its light — the
		outcome, the verdict, the money counting up, the rows, a badge on every
		row, and only then the buttons. Confetti is still the one flourish this
		game gets, and it is still earned: surviving all fifteen waves is meant
		to be uncommon. It goes up on the outcome's impact now, which the reveal
		times, rather than on the frame the poster appears.
	]]
	state.reveal:play(payload, {
		victory = survived,
		wipe = not survived,
		extracted = extracted,
		halfTime = state.halfTime,
	})

	state.results = true
	state.open = false
	state.returnHome = not state.halfTime
		and (not survived or Attributes.get(Workspace, GA.Mode, "") == MODES.Campaign)
	state.returnAt = os.clock()
		+ (
			if state.returnHome
				then GameModeConfig.Matchmaking.ResultsDuration
				else GameModeConfig.Matchmaking.PostRoundDuration
		)
	state.returnShown = -1
	refreshVisibility()
end

--[[
	LIGHT and the rule under it: one tube, and this is the only thing that
	writes either one's transparency.

	It used to be TitleFlicker's alpha and nothing else. Now that is one of
	three things UI/MenuIntro folds together — the intro while it plays, the
	flicker after it, and the bulb behind the menu, so a brown-out takes the
	fixture down with the room (LIGHTS ON). The flicker is asked every frame
	whether its value is used or not, so its schedule never stalls; its dip is
	read off it after that call, which is what moves it.
]]
local function updateFlicker(now: number)
	local resting = flicker:alphaAt(now)
	local light, rule = state.intro:fixture(resting, now < flicker.endsAt)
	if state.lightShown ~= light then
		state.lightShown = light
		titleLight.TextTransparency = light
	end
	if state.ruleShown ~= rule then
		state.ruleShown = rule
		titleRule.BackgroundTransparency = rule
	end
end

-- ── open / close ────────────────────────────────────────────────────────────

function MainMenuController:open()
	if state.open then
		return
	end
	state.open = true
	state.results = false
	--[[ Dropped on the way back to the menu, so the NEXT scoreboard cannot open
	     showing what the LAST round paid while it waits for its own remote. ]]
	payoutShown = nil
	state.countdownShown = -1
	--[[ And LAST TEN with it: a menu opening on a running clock has not seen a
	     second pass, so the first one it draws is not a tick. ]]
	state.lastTen:reset()
	--[[ Always back on PLAY. A menu reopened after a round that resumed on the
	     mode list would be showing a decision the player has just finished
	     making. ]]
	setPage("Root")
	refreshLobby()
	refreshVisibility()

	--[[
		LIGHTS ON. The first open is the cold start under the splash; every one
		after it is a return from a round, which is one flick and the lights.
		Never a modal closing or the pause menu going away: this returns at the
		top while the menu is already open, so none of those ever reach here.

		After refreshVisibility, which is what wakes the bulb — the intro's
		hold has to be the last thing it is told. Frame 0 is then drawn on this
		call, PLAY and the nav row and LIGHT included, because open() can run
		from inside the frame loop (the results clock running out) and a menu
		drawn at rest for one frame and then dark is a flash.
	]]
	state.intro:play(if state.booted then "return" else "boot")
	state.booted = true
	state.feel:step(0, state.intro:level())
	updateFlicker(os.clock())
end

--[[
	Closes whichever of the two screens is showing. The result screen counts: it
	sets `open = false` while it is up, so a version of this that only checked
	`open` did nothing when a new round started underneath the scoreboard — and
	the client's own return timer then reopened the menu on top of a live round
	with input and the HUD still suppressed.
]]
function MainMenuController:close()
	if not state.open and not state.results then
		return
	end
	if state.results then
		state.results = false
		confetti:clear()
		state.reveal:clear()
	end
	state.open = false
	--[[ The chip outlives the menu's own ScreenGui by design — it draws above the
	     shop and the loadout screen — so closing the menu has to take it down
	     explicitly. Nothing else is watching. ]]
	LobbyClock.set(0, false)
	--[[ LAST TEN's lights stay down as the menu goes: the backdrop goes off
	     with it, in the dark, and the next open's intro switches the room
	     back on. Only its backstop is dropped, with the rest of its state. ]]
	state.lastTen:reset()
	refreshVisibility()
end

--[[ The mode page, opened from outside. PlayController's QUICK PLAY hands the
     player back here rather than reimplementing mode selection: this page
     already owns the pending state, the refusal messages and the countdown, and
     a second copy of any of them would be a second thing to keep in step. ]]
--[[
	The PLAY line, which is the only place an invitation is visible from outside
	the party panel.

	A party invite is same-server and expires when its host leaves or launches, so
	somebody who never opens PLAY would miss it entirely — and the person who sent
	it is standing next to them wondering why. Called by PlayController whenever
	the server describes the party; a one-line change to a label the menu already
	draws is the cheapest honest way to say "somebody is asking".

	Silently does nothing before the menu is built. It is driven by a remote, and
	a remote can land in the gap between a client connecting and this screen
	existing.
]]
function MainMenuController:refreshPlayLine(invitedBy: string?)
	inviteFrom = if typeof(invitedBy) == "string" then invitedBy else ""
	applyPlayLabel()
	if not playLine then
		return
	end
	--[[ The colour goes through PLAY's MenuFeel handle, which writes every
	     colour on PLAY. Two writers for one line is how a hover would one day
	     paint over an invitation. ]]
	local invited = typeof(invitedBy) == "string" and invitedBy ~= ""
	if state.playFeel then
		state.playFeel:setLineColor(if invited then COLOR.AccentBright else COLOR.TextSecondary)
	end
	if invited then
		playLine.Text = string.upper(invitedBy :: string) .. " INVITED YOU TO A PARTY"
		return
	end
	playLine.Text = "CHOOSE A MODE AND FIND A ROUND"
end

function MainMenuController:showModes()
	setPage("Modes")
end

function MainMenuController:isOpen(): boolean
	return state.open or state.results
end

--[[
	Tells the menu a map vote is up.

	It no longer changes what is drawn — see refreshVisibility — but the menu
	still tracks it so gamepad focus can move to the vote's cards instead of
	staying on a mode button behind them, which would eat every D-pad press the
	vote wanted. LAST TEN reads it too, once a frame from updateCountdown: the
	card is pushed here as it shows and as it goes, its result's hold
	included, so it is current for every frame the menu draws.
]]
function MainMenuController:setVoteOpen(value: boolean)
	value = value == true
	if state.voteOpen == value then
		return
	end
	state.voteOpen = value
	refreshVisibility()
end

--[[ A cutscene or an end-of-round card has the screen: OverlayController's
     cinematic switch, pushed here as it is to the HUD. Its one effect is on
     Roblox's CoreGui, which the escape lifting this game's own screens never
     reaches: the player list's second reason to stay down, and the emote
     menu's reason to go (see applyCoreGui). ]]
function MainMenuController:setCinematic(value: boolean)
	value = value == true
	if state.cinematic == value then
		return
	end
	state.cinematic = value
	applyCoreGui()
end

--[[ The cutscene's fade back up has gone: lifted all the way, or cut short
     by a replay taking the screen from it. Said by CutsceneController, whose
     isFadingUp is the list's third reason to stay down and can be the last
     thing holding the emote menu; this only asks for them to be read again
     (see applyCoreGui). ]]
function MainMenuController:cutsceneFadeEnded()
	applyCoreGui()
end

local function dismissResults(explicit: boolean?)
	if not state.results then
		return
	end
	--[[
		A real exit, the same one the pause menu's LEAVE MATCH sends.

		Almost always a no-op: the round that produced this screen has already
		ended, and the server ignores the ask when nothing is running. It matters
		in the case the results screen is up while a NEW round has already
		started underneath it — a wipe on a busy server can put the next prep
		window behind this poster — where dismissing it used to drop the player
		straight into a match they never chose to join, mid-prep, with a menu
		fading off their screen.
	]]
	--[[ ONLY when the player chose it, or a round is already running under the
	     poster. The server marks a LeaveMatch as walking out in every state,
	     and the poster's own 30-second clock used to send one: after every
	     victory every client that simply waited flagged itself as gone, the
	     next round's countdown vanished, and the team that had earned the next
	     map was dropped back to CHOOSE A MODE. ]]
	if explicit == true or state.roundState == ROUND.Starting or state.roundState == ROUND.InProgress then
		Remotes.Event.LeaveMatch:FireServer()
	end
	state.results = false
	confetti:clear()
	state.reveal:clear()
	UiSound.play(AudioConfig.UI.MenuBack)
	MainMenuController:open()
end

--[[ The server drops a second RequestMode inside a second without answering,
     so a double tap armed SEARCHING for a request nobody would reply to and
     ended on "no answer from the server" after the first had already worked. ]]
local REQUEST_DEBOUNCE = 1.1

local function requestMode(mode: string)
	if state.teleporting then
		return
	end
	local now = os.clock()
	if now - state.lastRequestAt < REQUEST_DEBOUNCE then
		return
	end
	state.lastRequestAt = now
	state.pending = mode
	state.pendingUntil = os.clock() + MENU.PENDING_TIMEOUT
	setMessage("")
	refreshEntries()
	Remotes.Event.RequestMode:FireServer(mode)
end

--[[
	PLAY AGAIN. The results screen's other way out, and the one people want.

	Dismissing this poster put you in the main menu, where the next thing every
	single player did was press the mode they had just played. That is a click to
	confirm something they had already decided by pressing a button called PLAY
	AGAIN, which is a click for nothing.

	── IT ASKS FOR THE MODE THE ROUND WAS ──────────────────────────────────────
	Read off the game attribute rather than remembered, because "the mode that
	just ended" is a fact about the server and this screen is not the only thing
	that can change it — a player who left a Versus round and came back to a
	Classic server should get the round they are actually in. An unrecognised
	value falls back to the default, which is the same thing an unknown mode does
	everywhere else in this file.

	── AND IT LEAVES FIRST, FOR THE REASON dismissResults DOES ─────────────────
	Same LeaveMatch, same case: a wipe on a busy server can put the next prep
	window behind this poster, and asking for a mode without leaving first is how
	somebody ends up queued for one round while standing in another.
]]
local function playAgain()
	if not state.results then
		return
	end
	local mode = tostring(Attributes.get(Workspace, Attributes.Game.Mode, MODES.Classic))
	--[[ Modes is keyed name -> the same string, so an unknown value indexes to
	     nil and this one line is the whole validation. ]]
	if not GameModeConfig.Modes[mode] then
		mode = GameModeConfig.DefaultMode
	end

	Remotes.Event.LeaveMatch:FireServer()
	state.results = false
	confetti:clear()
	state.reveal:clear()
	UiSound.play(AudioConfig.UI.MenuConfirm)
	MainMenuController:open()
	requestMode(mode)
end

-- ── round state ─────────────────────────────────────────────────────────────

local function onRoundState(newState: string)
	if newState == state.roundState then
		return
	end
	state.roundState = newState

	if newState == ROUND.Starting or newState == ROUND.InProgress then
		MainMenuStats.reset()
		--[[ Not for a player the round is not for. Somebody who walked out is
		     not spawned, and closing their menu dropped them into the world with
		     no body and the HUD switched back on. A results poster still up for
		     them becomes the menu instead. ]]
		if player:GetAttribute(PA.LeftMatch) == true then
			if state.results then
				state.results = false
				confetti:clear()
				state.reveal:clear()
				MainMenuController:open()
			elseif state.open then
				--[[ LAST TEN put the lights out for a round this player is not
				     in, and the menu is staying up: on again now, rather than
				     at its backstop. ]]
				state.lastTen:relight()
			end
			return
		end
		MainMenuController:close()
	elseif newState == ROUND.Lobby then
		state.committed = false
		-- The result screen owns the screen until it is done; a round that ended
		-- before this client connected has no result screen and gets the menu.
		if not state.results then
			MainMenuController:open()
		end
	end
end

-- ── the one frame loop ──────────────────────────────────────────────────────

function applyEntryVisual(entry: any)
	local emphasis = math.max(entry.alpha, if entry.current then 0.35 else 0)
	entry.bar.BackgroundTransparency = 1 - emphasis
	entry.rule.BackgroundTransparency = 1 - (0.35 + 0.65 * emphasis)
	entry.line.TextTransparency = 0.35 - 0.35 * entry.alpha
end

--[[ The countdown is rendered from an absolute server-time stamp, so it stays
     smooth and correct with the server sending nothing per second. The text is
     only written when the whole number moves — otherwise this allocates a string
     sixty times a second to say the same thing.

     The second is worked out HERE, once a frame, and handed to LAST TEN
     (UI/LastTen), which draws the number's last ten seconds and passes the
     same second on to the chip over the shop — so the two views change on one
     edge. It is told every frame, counting or not (-1 when not), because the
     lights it puts out on zero have a backstop that runs on a clock that
     stopped. And whether the map vote's card is over all of this: under it
     the zero is silent and the lights stay up, so the Slam does not land on
     the vote's own winner beat (UNDER THE MAP VOTE, in UI/LastTen). ]]
local function updateCountdown(dt: number)
	local whole, remaining = -1, math.huge
	if not lobby.inProgress and (state.committed or lobby.canStart) then
		remaining = lobby.countdown
		if lobby.endsAt > 0 then
			remaining = lobby.endsAt - Workspace:GetServerTimeNow()
		end
		whole = math.max(math.ceil(remaining), 0)
		if whole ~= state.countdownShown then
			state.countdownShown = whole
			lobbyBig.Text = string.format("%d", whole)
			lobbyBig.TextColor3 = if whole <= MENU.COUNTDOWN_URGENT
				then COLOR.AccentBright
				else COLOR.TextPrimary
		end
	end
	state.lastTen:step(dt, whole, remaining, state.intro:isPlaying(), state.voteOpen)
end

local function update(dt: number)
	if state.blur ~= state.blurTarget then
		local delta = state.blurTarget - state.blur
		if math.abs(delta) <= MENU.BLUR_EPSILON then
			state.blur = state.blurTarget
		else
			state.blur += delta * math.min(dt * BLUR_SPEED, 1)
		end
		blur.Size = state.blur
		blur.Enabled = state.blur > MENU.BLUR_EPSILON
	end

	if not (state.open or state.results) then
		return
	end

	local now = os.clock()

	for _, entry in modeEntries do
		local target = if entry.hovered then 1 else 0
		if entry.alpha ~= target then
			local delta = target - entry.alpha
			if math.abs(delta) <= MENU.HOVER_EPSILON then
				entry.alpha = target
			else
				entry.alpha += delta * math.min(dt * HOVER_SPEED, 1)
			end
			applyEntryVisual(entry)
		end
	end

	if state.open then
		--[[ LIGHTS ON: the intro first, because it samples the bulb for the
		     frame and sets where PLAY and the nav row are; then their feel,
		     which writes them; then the fixture. ]]
		state.intro:step(dt)
		state.feel:step(dt, state.intro:level())
		updateFlicker(now)
		--[[ The number, and through LAST TEN the chip over the shop: driven from
		     here rather than from a loop of their own, like Confetti and
		     TitleFlicker, because the menu already owns exactly one RenderStepped
		     and the chip is a second view of the number this writes. ]]
		updateCountdown(dt)

		if state.pending ~= "" and now >= state.pendingUntil then
			state.pending = ""
			setMessage("No answer from the server. Try again.")
			refreshEntries()
		end
		if state.messageUntil > 0 and now >= state.messageUntil then
			setMessage("")
		end
		return
	end

	-- Result screen: the clock back to the menu, any confetti still in the air,
	-- and the debrief's beats.
	confetti:update(dt)
	state.reveal:update(dt)

	local remaining = math.max(math.ceil(state.returnAt - now), 0)
	if remaining ~= state.returnShown then
		state.returnShown = remaining
		if not state.halfTime then
			resultReturn.Text = string.format(
				if state.returnHome then "BACK TO THE MENU IN %d" else "BACK TO THE LOBBY IN %d",
				remaining
			)
		elseif remaining > 0 then
			resultReturn.Text = string.format("SECOND HALF IN %d", remaining)
		else
			resultReturn.Text = "SECOND HALF STARTING"
		end
	end
	if remaining <= 0 and (not state.halfTime or now >= state.returnAt + HALF_TIME_GRACE) then
		dismissResults()
	end
end

-- ── build ───────────────────────────────────────────────────────────────────

local function buildTitle()
	titleKicker = Widgets.label(menuLayer, "Kicker", FONT.Body, TEXT.Tiny, COLOR.TextDim)
	local kicker = titleKicker
	kicker.Position = UDim2.new(MENU.COLUMN_X, 0, 0.13, 0)
	kicker.Size = UDim2.new(0.5, 0, 0, TEXT.Body)
	kicker.Text = tracked("A CO-OP SURVIVAL SHOOTER")

	titleFading = Widgets.label(menuLayer, "Fading", FONT.Stencil, TEXT.Title, COLOR.TextPrimary)
	local fading = titleFading
	--[[ Hung from its left-middle, so LIGHTS ON's slam grows the word out of
	     its own line — UIScale scales about the AnchorPoint — rather than
	     down and to the right of its top corner. layoutColumns places it the
	     same way; the rectangle is exactly where it always was. ]]
	fading.AnchorPoint = Vector2.new(0, 0.5)
	fading.Position = UDim2.new(MENU.COLUMN_X, 0, 0.13, TEXT.Body + LAYOUT.ElementGap + TITLE_LINE * 0.5)
	fading.Size = UDim2.new(0.8, 0, 0, TITLE_LINE)
	fading.Text = "FADING"
	-- FADING's slam, written only by UI/MenuIntro.
	local slam = Instance.new("UIScale")
	slam.Name = "Slam"
	slam.Parent = fading

	titleLight = Widgets.label(menuLayer, "Light", FONT.Stencil, TEXT.Title, COLOR.Accent)
	titleLight.Position = UDim2.new(MENU.COLUMN_X, 0, 0.13, TEXT.Body + LAYOUT.ElementGap + TITLE_LINE)
	titleLight.Size = UDim2.new(0.8, 0, 0, TITLE_LINE)
	titleLight.Text = "LIGHT"

	--[[
		The version, bottom-right, dim.

		Down there rather than under the title because it is a footnote, not part
		of the identity. On the RIGHT because the nav row already occupies the
		bottom of this column and its rule is drawn at the left edge of it — a
		left-aligned version label lands in a six-pixel band under that rule and
		reads as something that fell off it.

		Right-aligned to 1 - MENU.COLUMN_X rather than to the screen edge, so it lines
		up with the end of the nav row instead of hanging past the content column
		into the margin.

		Dim enough to ignore and legible enough to quote in a bug report, which is
		the only two things it has to be. The text comes from GameConfig so this
		and anything else that ever shows a version cannot drift apart.
	]]
	local version = Widgets.label(menuLayer, "Version", FONT.Body, TEXT.Tiny, COLOR.TextDim)
	version.AnchorPoint = Vector2.new(1, 1)
	version.Position = UDim2.new(1 - MENU.COLUMN_X, 0, 1, -LAYOUT.ScreenMargin)
	version.Size = UDim2.new(0.5, 0, 0, TEXT.Body)
	version.TextXAlignment = Enum.TextXAlignment.Right
	version.Text = GameConfig.Version

	titleRule = Widgets.rule(menuLayer, "TitleRule", COLOR.Accent)
	titleRule.Position = UDim2.new(
		MENU.COLUMN_X,
		0,
		0.13,
		TEXT.Body + LAYOUT.ElementGap + TITLE_LINE * 2 + LAYOUT.PanelPadding
	)
	titleRule.Size = UDim2.new(0, MENU.TITLE_RULE_WIDTH, 0, LAYOUT.BorderThickness)
end

--[[
	PLAY, and the way back from what it opens.

	Deliberately the only thing on the root page below the title: the whole point
	of the change is that a player who has just loaded in sees one obvious verb
	and four quiet options, rather than a fork they have no information to answer.

	Both sit in the same column and the same vertical band as the mode stack, so
	the page swap is a change of content rather than a change of layout — nothing
	jumps.
]]
local function buildPlay()
	local button = Widgets.button(menuLayer, "Play")
	playButton = button

	--[[
		A size and a position before layoutColumns has ever run.

		Not belt and braces — load-bearing. layoutColumns owns the real geometry,
		but it is only reached through refreshScale, which returns early while the
		camera reports a ViewportSize of zero. That happens for the first frame or
		two of a fresh client (see ScaleLayer's header), and if nothing resizes the
		window afterwards it never runs at all.

		A Frame with no Size set is 0x0. So this button was invisible, the mode
		entries were hidden behind it by setPage("Root"), and the main menu came up
		as a title and a nav row with nothing to press. buildModes has always set
		exactly these two lines for exactly this reason; buildPlay was written
		without them.
	]]
	--[[ Hung from its centre, and layoutColumns places it the same way; the
	     rectangle is exactly where it always was. LIGHTS ON's focus spring and
	     press scale what it draws about that same middle, on a face inside it
	     (UI/MenuFeel), and never the button: a scaled button moves the
	     rectangle a click is tested against. ]]
	button.AnchorPoint = Vector2.new(0.5, 0.5)
	button.Position = UDim2.new(MENU.COLUMN_X + MENU.ENTRY_WIDTH * 0.5, 0, 0.52, MENU.PLAY_HEIGHT * 0.5)
	button.Size = UDim2.new(MENU.ENTRY_WIDTH, 0, 0, MENU.PLAY_HEIGHT)

	local rule = Widgets.rule(button, "Rule", COLOR.Accent)

	local bar = Widgets.frame(button, "Bar", COLOR.Accent, 0)
	bar.Position = UDim2.fromOffset(0, LAYOUT.BorderThickness)
	bar.Size = UDim2.new(0, MENU.ENTRY_BAR_WIDTH, 1, -LAYOUT.BorderThickness)

	--[[ Braced corners. PLAY is the largest single element in the game and it was
	     a rule, a bar and a word — the same shape as a row in a list. ]]
	Widgets.brackets(button, COLOR.Accent)
	local brackets = {}
	for index = 1, 4 do
		table.insert(brackets, button:FindFirstChild("BracketH" .. index))
		table.insert(brackets, button:FindFirstChild("BracketV" .. index))
	end

	local label = Widgets.label(button, "Label", FONT.Display, TEXT.Title, COLOR.TextPrimary)
	label.Position = UDim2.fromOffset(MENU.ENTRY_TEXT_INSET, LAYOUT.PanelPadding)
	label.Text = "PLAY"

	playLine = Widgets.label(button, "Line", FONT.Body, TEXT.Body, COLOR.TextSecondary)
	playLine.Position = UDim2.fromOffset(MENU.ENTRY_TEXT_INSET + 2, LAYOUT.PanelPadding)
	playLine.Text = "CHOOSE A MODE AND FIND A ROUND"
	playLine.TextTransparency = 0.35

	--[[ LIGHTS ON. From here UI/MenuFeel writes every colour, scale and
	     transparency on PLAY — focus from a mouse, a pad or a thumb alike, the
	     press, the pull-chain, the idle surge up the bar, and the bar and
	     brackets breathing with the bulb. The hover colour swap this used to
	     have is gone into it. ]]
	state.playFeel = state.feel:attach(button, {
		label = label,
		line = playLine,
		bar = bar,
		rule = rule,
		brackets = brackets,
	}, { kind = "Play" })

	trove:connect(button.Activated, function()
		--[[ Activated is still the only way PLAY does anything. The pull-chain
		     is the release's look and sound; MenuConfirm is the same cue it
		     always was, beside it. ]]
		state.playFeel:release()
		UiSound.play(AudioConfig.UI.MenuConfirm)
		--[[ PLAY now asks HOW rather than assuming. The mode page is still one
		     press away — PlayController's QUICK PLAY calls showModes below, which
		     is this exact line — but "with these four people" and "with whoever
		     the matchmaker finds" are different questions and only one of them
		     used to have an answer. See UI/PlayController. ]]
		callController("PlayController", "open")
	end)

	backButton = Widgets.button(menuLayer, "Back")
	-- Same fallback, same reason.
	backButton.Position = UDim2.new(MENU.COLUMN_X, 0, 0.46, 0)
	backButton.Size = UDim2.new(MENU.BACK_WIDTH, 0, 0, MENU.BACK_HEIGHT)
	local backLabel = Widgets.label(backButton, "Label", FONT.Heading, TEXT.Body, COLOR.TextDim)
	backLabel.Size = UDim2.fromScale(1, 1)
	backLabel.Text = "‹  BACK"
	Widgets.hover(trove, backButton, backLabel)
	trove:connect(backButton.Activated, function()
		UiSound.play(AudioConfig.UI.MenuBack)
		setPage("Root")
	end)
	backButton.Visible = false
end

local function buildModes()
	for index, definition in MODE_ENTRIES do
		local button = Widgets.button(menuLayer, definition.id)
		button.Position =
			UDim2.new(MENU.COLUMN_X, 0, 0.52, (index - 1) * (MENU.ENTRY_HEIGHT + MENU.ENTRY_GAP))
		button.Size = UDim2.new(MENU.ENTRY_WIDTH, 0, 0, MENU.ENTRY_HEIGHT)
		if index == 1 then
			firstModeButton = button
		end

		local rule = Widgets.rule(button, "Rule", COLOR.Border)

		local bar = Widgets.frame(button, "Bar", COLOR.Accent, 1)
		bar.Position = UDim2.fromOffset(0, LAYOUT.BorderThickness)
		bar.Size = UDim2.new(0, MENU.ENTRY_BAR_WIDTH, 1, -LAYOUT.BorderThickness)

		local title = Widgets.label(button, "Title", FONT.Display, TEXT.Display, COLOR.TextPrimary)
		title.Position = UDim2.fromOffset(MENU.ENTRY_TEXT_INSET, LAYOUT.PanelPadding)
		title.Size = UDim2.new(1, -MENU.ENTRY_TEXT_INSET, 0, TEXT.Display + 6)
		title.Text = definition.title
		--[[ The side-by-side row's fit: on the title only while the entry is in
		     the row (layoutColumns), where the title is scaled to fit, never past
		     TEXT.Large. ]]
		local fit = Instance.new("UITextSizeConstraint")
		fit.MaxTextSize = TEXT.Large
		fit.MinTextSize = TEXT.Small

		local line = Widgets.label(button, "Line", FONT.Body, TEXT.Body, COLOR.TextSecondary)
		line.Position = UDim2.fromOffset(MENU.ENTRY_TEXT_INSET + 2, LAYOUT.PanelPadding + TEXT.Display + 8)
		line.Size = UDim2.new(1, -MENU.ENTRY_TEXT_INSET, 0, TEXT.Body + 4)
		line.Text = definition.line
		line.TextTransparency = 0.35

		local tag = Widgets.label(button, "Tag", FONT.Body, TEXT.Tiny, COLOR.TextDim)
		tag.AnchorPoint = Vector2.new(1, 0)
		tag.Position = UDim2.new(1, 0, 0, LAYOUT.PanelPadding + 6)
		tag.Size = UDim2.new(0.5, 0, 0, TEXT.Body)
		tag.TextXAlignment = Enum.TextXAlignment.Right

		local entry = {
			id = definition.id,
			button = button,
			bar = bar,
			rule = rule,
			title = title,
			fit = fit,
			line = line,
			tag = tag,
			hovered = false,
			current = false,
			alpha = 0,
		}

		--[[ Hovered by a mouse, a pad's selection or a finger that is down on
		     it — UI/MenuFeel's focus, which also plays the hover tick. It used
		     to be the mouse alone, so a pad walking down the list lit nothing
		     but GamepadFocus's outline, and a tap on a phone left the entry lit
		     until something else was touched. ]]
		state.feel:track(button, function(focused: boolean)
			entry.hovered = focused
			title.TextColor3 = if focused then COLOR.AccentBright else COLOR.TextPrimary
		end)
		trove:connect(button.Activated, function()
			requestMode(entry.id)
		end)

		applyEntryVisual(entry)
		table.insert(modeEntries, entry)
	end
end

--[[
	The briefing panel: what the game is, and how to play it.

	Every zombie shooter on Roblox drops a new player straight into a horde with
	no idea that shove exists, and shove is the single verb that most often
	decides whether they survive their first wave. A controls list on the menu is
	the cheapest possible fix, and putting the survival rules next to it means the
	one screen everybody sees before their first round is also the one that
	explains the game.

	Deliberately quiet: dim text down the right-hand column, no border, no
	heading bar. It is reference material, not an advertisement, and the mode
	buttons must stay the loudest thing on the screen.
]]
--[[
	The controls card, resolved from the REAL bindings rather than typed out.

	It used to be a hand-written list and it had drifted into teaching keys that
	do nothing: it promised "F — Shove" when shove is middle-mouse and F is bound
	to nothing anywhere in the game, so the first time a teammate got pinned the
	rescuer hammered a dead key. It also promised "SHIFT — Sprint", and sprint is
	not a key at all — a survivor sprints automatically whenever they have wind.

	Both of those are the same failure: a list of controls maintained separately
	from the controls. `action` rows now ask InputController what the verb is
	actually bound to, so the card cannot say a key the keymap does not have.

	Rows without an `action` are structural — a movement stick has no binding to
	look up — and carry their own text per scheme.
]]
--[[
	What the column says now that the keys have gone.

	It used to lead with a CONTROLS legend — every verb and the key it sits on,
	re-derived per input scheme. That was worth having before there was a
	controls screen; there is one now, in SETTINGS, where it can be rebound
	rather than only read. Two copies of the same list is one that goes stale,
	and the one that goes stale is always the one that cannot be edited.

	These five are not controls. They are the things a new player loses to
	without ever being told, and none of them is discoverable by looking at a
	keymap.
]]
local RULES = {
	"HEADSHOTS KILL ANYTHING COMMON, WITH ANY GUN.",
	"WHITE HEALTH DRAINS. PERMANENT HEALTH DOES NOT.",
	"GO DOWN THREE TIMES AND YOU STAY DOWN.",
	"AMMO CRATES ARE ONE USE AND COME BACK SLOWLY.",
	"NOBODY SURVIVES ALONE.",
}

--[[ Two lines of room per rule. They wrap, and at 300 pixels the longer ones
     do — the old single-line height clipped them and nobody noticed because the
     keybind list above was carrying the column. ]]
local RULE_HEIGHT = (TEXT.Tiny + 2) * 2 + 4

local function buildBriefing()
	briefingColumn = Widgets.frame(menuLayer, "Briefing", COLOR.Background, 1)
	local column = briefingColumn
	column.AnchorPoint = Vector2.new(1, 0.5)
	column.Position = UDim2.new(1 - MENU.COLUMN_X, 0, 0.52, 0)
	--[[ Sized to what is in it rather than to a number. The column lost its
	     keybind half and 420 pixels of frame around 150 of content is a hole in
	     the layout that only shows up as the rules floating in the middle of
	     nothing. ]]
	column.Size = UDim2.fromOffset(300, TEXT.Body + 8 + #RULES * (RULE_HEIGHT + 4))

	local heading = Widgets.label(column, "Heading", FONT.Body, TEXT.Tiny, COLOR.TextDim)
	heading.Size = UDim2.new(1, 0, 0, TEXT.Body)
	heading.TextXAlignment = Enum.TextXAlignment.Right
	heading.Text = tracked("BRIEFING")

	local y = TEXT.Body + 8
	for index, line in RULES do
		local label = Widgets.label(column, "Rule" .. index, FONT.Body, TEXT.Tiny, COLOR.TextDim)
		label.Position = UDim2.fromOffset(0, y)
		label.Size = UDim2.new(1, 0, 0, RULE_HEIGHT)
		label.TextXAlignment = Enum.TextXAlignment.Right
		label.TextYAlignment = Enum.TextYAlignment.Top
		label.TextWrapped = true
		label.Text = line
		y += RULE_HEIGHT + 4
	end
end

local function buildLobby()
	local panel = Widgets.frame(menuLayer, "Lobby", COLOR.Background, 1)
	panel.AnchorPoint = Vector2.new(1, 0)
	panel.Position = UDim2.new(1 - MENU.COLUMN_X, 0, 0.15, 0)
	panel.Size = UDim2.new(0.3, 0, 0, 260)

	--[[
		A running cursor, not seven hand-summed offsets.

		Every row here used to carry its own copy of the sum of every row above it
		— "TEXT.Body + ElementGap * 3 + TITLE_LINE + TEXT.Body + TEXT.Large + 8" —
		and the map line, added last, was given that same sum with an 8 where the
		players line has a 6. Two pixels apart, same size, same right alignment: the
		map name and the survivor count were printed on top of each other, which is
		what "MAP ⟨garbage⟩ SURVIVORS" on screen actually was.

		A cursor cannot make that mistake. Each row advances it by its own height,
		so inserting or reordering a line is one statement rather than a rewrite of
		every constant below it.
	]]
	local y = 0
	local function advance(height: number, gap: number?)
		y += height + (gap or LAYOUT.ElementGap)
	end

	local heading = Widgets.label(panel, "Heading", FONT.Body, TEXT.Tiny, COLOR.TextDim)
	heading.Position = UDim2.fromOffset(0, y)
	heading.Size = UDim2.new(1, 0, 0, TEXT.Body)
	heading.TextXAlignment = Enum.TextXAlignment.Right
	heading.Text = tracked("LOBBY")
	advance(TEXT.Body)

	local rule = Widgets.rule(panel, "Rule", COLOR.Border)
	rule.Position = UDim2.fromOffset(0, y)
	advance(1)

	--[[ LAST TEN's tape, which draws in under the number for the last three
	     seconds. Made before the number, so the number draws over it on the
	     frame a punch carries it down across the tape. ]]
	local tape = LastTen.tape(panel, y + TITLE_LINE)

	lobbyBig = Widgets.label(panel, "Countdown", FONT.Display, TEXT.Title, COLOR.Accent)
	--[[ By its right-middle — the same rectangle as a top-left placement — so
	     LAST TEN's punch grows the right-aligned number out of the digit
	     rather than out of the panel's far corner. ]]
	lobbyBig.AnchorPoint = Vector2.new(1, 0.5)
	lobbyBig.Position = UDim2.new(1, 0, 0, y + TITLE_LINE * 0.5)
	lobbyBig.Size = UDim2.new(1, 0, 0, TITLE_LINE)
	lobbyBig.TextXAlignment = Enum.TextXAlignment.Right
	lobbyBig.Text = "—"
	state.lastTen = LastTen.new({ number = lobbyBig, tape = tape })
	advance(TITLE_LINE, 0)

	lobbyCaption = Widgets.label(panel, "Caption", FONT.Body, TEXT.Small, COLOR.TextSecondary)
	lobbyCaption.Position = UDim2.fromOffset(0, y)
	lobbyCaption.Size = UDim2.new(1, 0, 0, TEXT.Body)
	lobbyCaption.TextXAlignment = Enum.TextXAlignment.Right
	advance(TEXT.Body)

	lobbyMode = Widgets.label(panel, "Mode", FONT.Heading, TEXT.Large, COLOR.TextPrimary)
	lobbyMode.Position = UDim2.fromOffset(0, y)
	lobbyMode.Size = UDim2.new(1, 0, 0, TEXT.Large + 4)
	lobbyMode.TextXAlignment = Enum.TextXAlignment.Right
	advance(TEXT.Large + 4)

	lobbyPlayers = Widgets.label(panel, "Players", FONT.Body, TEXT.Small, COLOR.TextSecondary)
	lobbyPlayers.Position = UDim2.fromOffset(0, y)
	lobbyPlayers.Size = UDim2.new(1, 0, 0, TEXT.Body)
	lobbyPlayers.TextXAlignment = Enum.TextXAlignment.Right
	advance(TEXT.Body)

	--[[ Which map is actually loaded. Worth a line of its own: with a map vote
	     between rounds, "what am I about to play" stops being obvious, and a
	     player deciding whether to join a round in progress wants to know. ]]
	lobbyMap = Widgets.label(panel, "Map", FONT.Body, TEXT.Small, COLOR.TextDim)
	lobbyMap.Position = UDim2.fromOffset(0, y)
	lobbyMap.Size = UDim2.new(1, 0, 0, TEXT.Body)
	lobbyMap.TextXAlignment = Enum.TextXAlignment.Right
	lobbyMap.Text = ""
	advance(TEXT.Body)

	lobbyMessage = Widgets.label(panel, "Message", FONT.Body, TEXT.Small, COLOR.Accent)
	lobbyMessage.AnchorPoint = Vector2.new(1, 0)
	lobbyMessage.Position = UDim2.new(1, 0, 1, LAYOUT.ElementGap)
	lobbyMessage.Size = UDim2.new(1.6, 0, 0, TEXT.Body * 3)
	lobbyMessage.TextXAlignment = Enum.TextXAlignment.Right
	lobbyMessage.TextYAlignment = Enum.TextYAlignment.Top
	lobbyMessage.TextWrapped = true
end

--[[
	The way into the options, and nothing else.

	This used to be four inline cells — volume, sensitivity, gore, damage
	numbers — which meant the menu owned a settings store that the game itself
	had no way to open. Everything moved to SettingsController, which draws the
	same panel here and over a live round, so there is one store and one set of
	rows rather than a menu version and an in-game version drifting apart.
]]
--[[
	The row along the bottom: everything that is not a mode.

	Seven compact entries rather than seven more of the big mode blocks: the
	band between the title and this row is the mode stack's, fitted to its three
	entries (stacked, or side by side on a phone, see the layout), and has no
	room for seven more — and these are not modes anyway. A mode is a thing you
	commit to; these are places you visit first.

	CAREER took the slot GUNSMITH was holding. A coming-soon entry reads as a
	plan and was worth drawing while there were four things and only three of
	them existed; it is not worth a seventh of this row now that there is a real
	panel to put there. Its line is the one entry here that changes — it carries
	the level and the Scrip balance, so the number sits on the button that opens
	the screen explaining it rather than in a fifth corner of the menu.
]]
local NAV_ENTRIES = {
	--[[ The line said SPECIALS until that tab became PASSES. A nav row that
	     advertises a tab which no longer exists is the cheapest kind of lie an
	     interface tells, and the hardest to notice from inside. ]]
	{ id = "Shop", title = "SHOP", line = "GUNS  MELEE  PASSES", controller = "ShopController" },
	{
		id = "Loadouts",
		title = "LOADOUTS",
		line = "THREE KITS  ONE ACTIVE",
		controller = "LoadoutController",
	},
	{
		id = "Abilities",
		title = "ABILITIES",
		line = "UNLOCK  EQUIP  TWO SLOTS",
		controller = "AbilityPanelController",
	},
	{ id = "Career", title = "CAREER", line = "LEVEL  QUESTS  PASS", controller = "CareerController" },
	--[[ RANKS rather than LEADERBOARD, and the short word is doing real work:
	     NAV_WIDTH is solved from the entry count, so a seventh entry narrows all
	     seven, and the longest title in the row is the one that decides whether
	     any of them fit. ]]
	{
		id = "Ranks",
		title = "RANKS",
		line = "GLOBAL  ALL-TIME  TOP 100",
		controller = "LeaderboardController",
	},
	{ id = "Codes", title = "CODES", line = "REDEEM  WHILE  THEY  LAST", controller = "CodesController" },
	{
		id = "Settings",
		title = "SETTINGS",
		line = "GRAPHICS  AUDIO  CONTROLS",
		controller = "SettingsController",
	},
}

--[[ 56, up from 46. These are tap targets and a phone draws the whole menu at
     ScaleLayer's 0.75 floor, so 46 reference pixels was 34.5 real ones against
     the project's 42-pixel standard — the five things a player has to press to
     get anywhere were all under it. Unconditional rather than input-dependent:
     ten pixels is invisible on a desktop and the row would otherwise have to be
     re-laid-out every time somebody picked up a controller. ]]
--[[ Derived from the entry count rather than fixed, and it had to be: four
     entries at a flat 0.21 sat inside the row with a tenth of it spare, and a
     fifth would have run 11% off the end of it. Solved for instead, so the row
     always fills exactly and adding a sixth is one line above rather than two
     numbers here that have to be re-tuned together. ]]
local NAV_WIDTH = (1 - MENU.NAV_GAP * (#NAV_ENTRIES - 1)) / #NAV_ENTRIES

local function buildNav()
	navRow = Widgets.frame(menuLayer, "Nav", COLOR.Background, 1)
	local row = navRow
	row.AnchorPoint = Vector2.new(0, 1)
	row.Position = UDim2.new(MENU.COLUMN_X, 0, 1, -LAYOUT.ScreenMargin * 2)
	row.Size = UDim2.new(1 - MENU.COLUMN_X * 2, 0, 0, MENU.NAV_HEIGHT)

	local rule = Widgets.rule(row, "Rule", COLOR.Border)
	rule.Position = UDim2.fromOffset(0, -LAYOUT.PanelPadding)
	rule.Size = UDim2.new(0, MENU.TITLE_RULE_WIDTH, 0, LAYOUT.BorderThickness)

	for index, definition in NAV_ENTRIES do
		local holder = Widgets.button(row, definition.id)
		--[[ Hung from its centre. The same rectangle as ever: a press and a
		     release scale what the cell draws about its middle, on a face
		     inside it, never the cell itself (LIGHTS ON, UI/MenuFeel). ]]
		holder.AnchorPoint = Vector2.new(0.5, 0.5)
		holder.Position = UDim2.new((index - 1) * (NAV_WIDTH + MENU.NAV_GAP) + NAV_WIDTH * 0.5, 0, 0.5, 0)
		holder.Size = UDim2.new(NAV_WIDTH, 0, 1, 0)

		--[[
			── THE NAV ROW HAS TO SURVIVE A PHONE ───────────────────────────────
			NAV_WIDTH is solved from the entry count, so every entry added narrows
			all of them — and nothing here had ever been told what to do when the
			text stopped fitting. It does not wrap and it does not clip: a
			TextLabel simply draws past its frame, so on a handset the longest
			title ran under its neighbour.

			The arithmetic, because it is not obvious from looking at it in
			Studio. The interface is authored in reference pixels and scaled by
			viewportHeight / 900, floored at 0.75. A phone in landscape is around
			390 tall, so it is pinned to that floor and a 667-wide screen is 889
			REFERENCE pixels across. The nav row is 82% of that, and at seven
			entries each cell is about 95 reference pixels — while "ABILITIES" at
			TextSize 22 wants roughly 120. It was already over at six.

			So both labels scale down to fit and stop at a floor rather than
			overflowing. The floors are legibility numbers, not layout ones: 15 on
			the title and 9 on the line, which at the 0.75 scale render as 11 and
			7 real pixels — the same reasoning UITheme.Scale.Min is written
			against.
		]]
		--[[ Built in its resting colour — dim for an entry that is not open yet —
		     because from here UI/MenuFeel is the only writer of it, and reads
		     the rest it returns to off the label as built. ]]
		local label = Widgets.label(
			holder,
			"Label",
			FONT.Heading,
			TEXT.Large,
			if definition.soon then COLOR.TextDim else COLOR.TextPrimary
		)
		label.Size = UDim2.new(1, 0, 0, TEXT.Large + 2)
		label.Text = definition.title
		label.TextScaled = true
		local labelBounds = Instance.new("UITextSizeConstraint")
		labelBounds.MinTextSize = 15
		labelBounds.MaxTextSize = TEXT.Large
		labelBounds.Parent = label

		--[[ NOT `tracked`, and that is the other half of the fix. Letter-spacing
		     costs this string about eighty per cent more width, and it is the
		     smallest type in the interface sitting in the tightest space there
		     is. The tracking on the titles above is what carries the look; on the
		     sub-line it was buying a flourish with the only room left.

		     Measured: a tracked 25-character line wants about 248 reference
		     pixels, which does not fit a nav cell on ANY device — 171 on a 1080p
		     desktop at seven entries, 138 on an iPad. This was overflowing
		     everywhere, not only on phones, and it is why it went unnoticed:
		     everywhere is the same as nowhere when nothing draws a boundary.
		     Untracked it is 138 and scales down from there. ]]
		local line = Widgets.label(holder, "Line", FONT.Body, TEXT.Tiny, COLOR.TextDim)
		line.Position = UDim2.fromOffset(0, TEXT.Large + 2)
		line.Size = UDim2.new(1, 0, 0, TEXT.Body)
		line.Text = definition.line
		line.TextScaled = true
		local lineBounds = Instance.new("UITextSizeConstraint")
		lineBounds.MinTextSize = 9
		lineBounds.MaxTextSize = TEXT.Tiny
		lineBounds.Parent = line

		--[[ The focus underline: two pixels of Accent that grow from the
		     centre of the cell when it is focused. Built here so layoutColumns
		     can put it under whichever line of type is the last one showing;
		     UI/MenuFeel owns its width and its transparency. ]]
		local underline = Widgets.frame(holder, "Underline", COLOR.Accent, 1)
		underline.AnchorPoint = Vector2.new(0.5, 0)
		underline.Position = UDim2.new(0.5, 0, 0, TEXT.Large + 2 + TEXT.Body + 2)
		underline.Size = UDim2.new(0, 0, 0, LAYOUT.BorderThickness)
		underline.Visible = false

		--[[ LIGHTS ON: UI/MenuFeel writes every colour, position, scale and
		     transparency on the cell from here — focus from a mouse, a pad or a
		     thumb, the press, the pop on release and the rise on the intro. The
		     hover colour swap this used to have is gone into it. ]]
		local feel = state.feel:attach(
			holder,
			{ label = label, line = line, underline = underline },
			{ kind = "Nav", inert = definition.soon == true }
		)

		--[[ The id rides along so `refreshCareerLine` can find the one entry
		     whose line is live without a second top-level local — this file's
		     top level is a budget, which audit.py calls out. ]]
		table.insert(navEntries, {
			button = holder,
			label = label,
			line = line,
			underline = underline,
			feel = feel,
			id = definition.id,
		})

		--[[ Reachable without a cursor: the mode entries take selection when the
		     menu opens, and this row is what a pad walks down to from them.
		     Widgets.button has already styled it; only whether it is a legal
		     landing spot is this screen's to say. ]]
		holder.Selectable = not definition.soon

		if not definition.soon then
			trove:connect(holder.Activated, function()
				feel:release()
				UiSound.play(AudioConfig.UI.MenuConfirm)
				callController(definition.controller, "open")
			end)
		end
	end
end

--[[ The CAREER entry's second line, which is the only one on this row that is
     not a fixed string. Silently left as its built default if progression has
     not synced yet: "LEVEL 0" for the second before a profile lands would be a
     worse first impression than the words it replaces.

     The balance this function was once named for moved into the nameplate in
     the same corner (UI/MenuNameplate), which draws the Dollars beside the
     level, the callsign and what they are being saved for. ]]
local function refreshCareerLine()
	local career = Registry.find("ProgressionController")
	if not career or typeof(career.summaryLine) ~= "function" then
		return
	end
	--[[ The string is built over there rather than here, so this file needs no
	     require of its own: it is at 182 of Luau's 200 top-level locals and
	     audit.py already flags it. It also keeps the currency's name and symbol
	     in the one config that owns them. ]]
	local gotLine, summary = pcall(career.summaryLine, career)
	if not gotLine or summary == "" then
		return
	end
	for _, entry in navEntries do
		if entry.id == "Career" then
			-- Untracked, matching the line it replaces. See buildNav.
			entry.line.Text = summary
			break
		end
	end
end

local function buildTeleport()
	teleportRoot = Widgets.frame(gui, "Teleport", COLOR.Background, 0)
	teleportRoot.Size = UDim2.fromScale(1, 1)
	teleportRoot.ZIndex = 4
	teleportRoot.Visible = false
	teleportLayer = newLayer(teleportRoot)

	local title = Widgets.label(teleportLayer, "Title", FONT.Stencil, TEXT.Display, COLOR.TextPrimary)
	title.AnchorPoint = Vector2.new(0.5, 1)
	title.Position = UDim2.fromScale(0.5, 0.5)
	title.Size = UDim2.new(0.8, 0, 0, TEXT.Display + 10)
	title.TextXAlignment = Enum.TextXAlignment.Center
	title.ZIndex = 4
	title.Text = "HOLD ON"

	local rule = Widgets.rule(teleportLayer, "Rule", COLOR.Accent)
	rule.AnchorPoint = Vector2.new(0.5, 0)
	rule.Position = UDim2.new(0.5, 0, 0.5, LAYOUT.PanelPadding)
	rule.Size = UDim2.new(0, MENU.TITLE_RULE_WIDTH, 0, LAYOUT.BorderThickness)
	rule.ZIndex = 4

	local line = Widgets.label(teleportLayer, "Line", FONT.Body, TEXT.Large, COLOR.TextSecondary)
	line.AnchorPoint = Vector2.new(0.5, 0)
	line.Position = UDim2.new(0.5, 0, 0.5, LAYOUT.PanelPadding * 3)
	line.Size = UDim2.new(0.8, 0, 0, TEXT.Large + 6)
	line.TextXAlignment = Enum.TextXAlignment.Center
	line.ZIndex = 4
	line.Text = "MOVING YOU TO ANOTHER SERVER"
end

--[[ One scoreboard row. Built hidden and unplaced: where it sits, how wide its
     columns are and which of them a phone drops is UI/ResultsReveal's layout,
     the one writer of this poster's geometry. ]]
local function buildResultRow(index: number): any
	local frame = Widgets.frame(resultsLayer, "Row" .. index, COLOR.Background, 1)
	frame.Visible = false

	local name = Widgets.label(frame, "Name", FONT.Heading, TEXT.Large, COLOR.TextPrimary)
	--[[ So a callsign can be set smaller and dimmer on the same line as the name,
	     in one label. A second label would have to be positioned after text whose
	     width Roblox will not tell you until it has drawn it. Safe here because
	     the key is a Roblox username — letters, digits and underscores — and
	     never anything RichText would try to parse. ]]
	name.RichText = true

	local cells = {}
	for _, definition in STAT_COLUMNS do
		local label = Widgets.label(frame, definition.key, FONT.Numeric, TEXT.Body, COLOR.TextSecondary)
		label.TextXAlignment = Enum.TextXAlignment.Right
		table.insert(cells, { key = definition.key, label = label })
	end

	local status = Widgets.label(frame, "Status", FONT.Body, TEXT.Small, COLOR.TextSecondary)
	status.TextXAlignment = Enum.TextXAlignment.Right

	local rule = Widgets.rule(frame, "Rule", COLOR.Border)
	rule.Position = UDim2.new(0, 0, 1, -LAYOUT.BorderThickness)
	rule.BackgroundTransparency = 0.55

	--[[ The service tag before the name: the player's level as a graded chip
	     (UI/ServiceTag), set by fillRows and placed by ResultsReveal. Found
	     through the Registry, for this file's local budget, and guarded: a
	     chip that cannot be made costs the row its chip, never the poster. ]]
	local rank = nil
	local serviceTag = Registry.find("ServiceTag")
	if serviceTag and typeof(serviceTag.chip) == "function" then
		local ok, made = pcall(serviceTag.chip, frame, UITheme.ServiceTag.Height)
		if ok and made then
			rank = made
			rank.frame.Visible = false
		end
	end

	-- `who` is filled in by fillRows: the name of the player the row is showing.
	return { frame = frame, name = name, status = status, cells = cells, rule = rule, rank = rank, who = nil }
end

--[[ The results poster. Every piece is made here and none of them is placed:
     UI/ResultsReveal's layout is the one writer of this screen's geometry, on
     a desktop and on a phone, and lays it out the moment it is handed the
     pieces at the bottom of this function. ]]
local function buildResults()
	resultsRoot = Widgets.frame(gui, "Results", COLOR.Background, MENU.RESULTS_SCRIM)
	resultsRoot.Size = UDim2.fromScale(1, 1)
	resultsRoot.ZIndex = 2
	resultsRoot.Visible = false
	--[[ The light the poster is lit by, from above. Made BEFORE the content
	     layer, and that ordering is the whole of what puts it behind every line
	     of the poster: ZIndexBehavior is Sibling, so equal-ZIndex siblings draw
	     in creation order. On the unscaled root, because it is a fraction of the
	     real screen rather than of the poster's layout. ]]
	local light = Widgets.frame(resultsRoot, "Light", COLOR.AccentDim, 1)
	resultsLayer = newLayer(resultsRoot)

	--[[ Confetti sits in its own unscaled layer directly on the results root, not
	     inside the scaled poster layout: a burst should fill the actual screen at
	     any resolution rather than being shrunk along with the type. ]]
	confetti = Confetti.new(resultsRoot)

	resultOutcome = Widgets.label(resultsLayer, "Outcome", FONT.Stencil, TEXT.Title, COLOR.TextPrimary)
	resultOutcome.ZIndex = 2

	resultVerdict = Widgets.label(resultsLayer, "Verdict", FONT.Body, TEXT.Large, COLOR.TextSecondary)
	resultVerdict.ZIndex = 2

	local rule = Widgets.rule(resultsLayer, "Rule", COLOR.Accent)
	rule.ZIndex = 2

	resultWave = Widgets.label(resultsLayer, "Wave", FONT.Heading, TEXT.Heading, COLOR.TextPrimary)
	resultWave.ZIndex = 2

	resultTime = Widgets.label(resultsLayer, "Time", FONT.Heading, TEXT.Heading, COLOR.TextPrimary)
	resultTime.ZIndex = 2

	--[[ What the round paid, on the right, itemised.

	     Sent by the server rather than accumulated here: the client can watch its
	     own balance move and could total the kills, but it cannot see the bonus
	     arithmetic and should not be inventing it. The one number a player checks
	     after a round is how much they made, so it is the same size as the
	     outcome rather than a footnote under it. ]]
	resultPayout = Widgets.label(resultsLayer, "Payout", FONT.Numeric, TEXT.Display, COLOR.Accent)
	resultPayout.TextXAlignment = Enum.TextXAlignment.Right
	resultPayout.ZIndex = 2
	resultPayout.Text = ""

	resultPayoutLine = Widgets.label(resultsLayer, "PayoutLine", FONT.Body, TEXT.Small, COLOR.TextDim)
	resultPayoutLine.TextXAlignment = Enum.TextXAlignment.Right
	resultPayoutLine.TextYAlignment = Enum.TextYAlignment.Top
	resultPayoutLine.ZIndex = 2
	resultPayoutLine.Text = ""

	-- Column headings, one row above the first player.
	local header = Widgets.frame(resultsLayer, "Header", COLOR.Background, 1)
	header.ZIndex = 2

	local headerName = Widgets.label(header, "Name", FONT.Body, TEXT.Tiny, COLOR.TextDim)
	headerName.Text = tracked("SURVIVORS")

	for _, definition in STAT_COLUMNS do
		local label = Widgets.label(header, definition.key, FONT.Body, TEXT.Tiny, COLOR.TextDim)
		label.TextXAlignment = Enum.TextXAlignment.Right
		label.Text = definition.title
	end

	for index = 1, MAX_ROWS do
		table.insert(resultRows, buildResultRow(index))
	end

	--[[
		Two ways out: stacked on a desktop, side by side along the bottom on a
		phone, where stacked they took the rows the scoreboard needs.

		Side by side was once ruled out everywhere, because the countdown label
		opposite reaches to 0.4 of the width from the right and a second button
		ran under it. On a phone the debrief narrows that label and the two
		buttons to fit one line between them; on a desktop they stay stacked.

		PLAY AGAIN sits ON TOP, or first, because it is the one people want.
	]]
	local again = Widgets.button(resultsLayer, "PlayAgain")
	resultAgainButton = again
	again.ZIndex = 2

	local againRule = Widgets.rule(again, "Rule", COLOR.Accent)
	againRule.ZIndex = 2

	resultAgain = Widgets.label(again, "Label", FONT.Display, TEXT.Display, COLOR.AccentBright)
	resultAgain.ZIndex = 2
	resultAgain.Text = "PLAY AGAIN"

	trove:connect(again.MouseEnter, function()
		resultAgain.TextColor3 = COLOR.TextPrimary
	end)
	trove:connect(again.MouseLeave, function()
		resultAgain.TextColor3 = COLOR.AccentBright
	end)
	trove:connect(again.Activated, playAgain)

	local continue = Widgets.button(resultsLayer, "Continue")
	resultContinueButton = continue
	continue.ZIndex = 2

	local continueRule = Widgets.rule(continue, "Rule", COLOR.Border)
	continueRule.ZIndex = 2

	resultContinue = Widgets.label(continue, "Label", FONT.Display, TEXT.Display, COLOR.TextPrimary)
	resultContinue.ZIndex = 2
	--[[ Named for what it does rather than where it goes. The player is being
	     put back in the lobby, and the round — if one is somehow still running —
	     is being left. ]]
	resultContinue.Text = "RETURN TO LOBBY"

	trove:connect(continue.MouseEnter, function()
		resultContinue.TextColor3 = COLOR.AccentBright
	end)
	trove:connect(continue.MouseLeave, function()
		resultContinue.TextColor3 = COLOR.TextPrimary
	end)
	trove:connect(continue.Activated, function()
		dismissResults(true)
	end)

	resultReturn = Widgets.label(resultsLayer, "Return", FONT.Body, TEXT.Small, COLOR.TextDim)
	resultReturn.TextXAlignment = Enum.TextXAlignment.Right
	resultReturn.ZIndex = 2

	--[[
		THE DEBRIEF. The reveal takes the whole poster: it lays it out, lights it,
		and brings it up in beats on every showResults, then hands the pad's
		focus back through refreshVisibility once the buttons are up. In the
		trove, so its one input connection goes with the menu.
	]]
	state.reveal = trove:add(ResultsReveal.new({
		root = resultsRoot,
		layer = resultsLayer,
		light = light,
		outcome = resultOutcome,
		verdict = resultVerdict,
		rule = rule,
		wave = resultWave,
		time = resultTime,
		payout = resultPayout,
		payoutLine = resultPayoutLine,
		header = header,
		rows = resultRows,
		again = again,
		againLabel = resultAgain,
		againRule = againRule,
		continue = continue,
		continueLabel = resultContinue,
		continueRule = continueRule,
		returnLabel = resultReturn,
		confetti = confetti,
		onButtons = refreshVisibility,
	}))
end

--[[ Bound to the viewport's changed signal rather than sampled per frame: a
     window is resized about as often as it is created. ]]
--[[
	COMPACT LAYOUT — what this poster does on a screen it does not fit on.

	Every offset on this screen was chosen against a 900-pixel-tall viewport, and
	ScaleLayer's floor means a phone in landscape reports about 500 REFERENCE
	pixels rather than 900 — the scale is clamped at 0.75 so the type stays
	legible, which is right, and the consequence is that the layout has 55% of
	the vertical room it was drawn for.

	It did not fit, and had not for a while: at 500 reference pixels the two mode
	entries ran from 260 to 456, the title block ended at 275, and the row along
	the bottom started at 400. All three overlapped. It was invisible on every
	desktop and on every tablet, which is exactly the shape of bug that ships.

	So below MENU.COMPACT_HEIGHT the poster becomes a phone menu:
	  * the title drops from TEXT.Title to TEXT.Display — 84 to 54, which is the
	    difference between two lines taking 180 pixels and taking 120;
	  * the mode entries lose their sub-line and shorten to fit what is left;
	  * the briefing column goes. It is the control list, and a phone player is
	    not reading a keyboard reference.

	Everything is measured rather than guessed: the stack is laid out from the
	title's real bottom down to the nav row's real top, so the three blocks
	cannot overlap at any height.
]]
--[[ The shortest a mode entry is allowed to get. Its title is TEXT.Heading in
     compact, so this has to clear 30 plus its padding — and a 640x360 phone,
     which is 480 reference pixels, needs every one of the studs between. ]]
local TITLE_LINE_COMPACT = TEXT.Display + 6

local function layoutColumns(referenceHeight: number)
	if not titleKicker or not navRow then
		return
	end
	local compact = referenceHeight < MENU.COMPACT_HEIGHT
	local titleSize = if compact then TEXT.Display else TEXT.Title
	local titleLine = if compact then TITLE_LINE_COMPACT else TITLE_LINE
	local top = referenceHeight * 0.13

	titleKicker.Position = UDim2.new(MENU.COLUMN_X, 0, 0, top)
	titleFading.TextSize = titleSize
	-- By its left-middle: see buildTitle. Same rectangle as a top-left placement.
	titleFading.Position =
		UDim2.new(MENU.COLUMN_X, 0, 0, top + TEXT.Body + LAYOUT.ElementGap + titleLine * 0.5)
	titleFading.Size = UDim2.new(0.8, 0, 0, titleLine)
	titleLight.TextSize = titleSize
	titleLight.Position = UDim2.new(MENU.COLUMN_X, 0, 0, top + TEXT.Body + LAYOUT.ElementGap + titleLine)
	titleLight.Size = UDim2.new(0.8, 0, 0, titleLine)

	local titleBottom = top + TEXT.Body + LAYOUT.ElementGap + titleLine * 2 + LAYOUT.PanelPadding
	titleRule.Position = UDim2.new(MENU.COLUMN_X, 0, 0, titleBottom)

	--[[ The nav row is anchored to the bottom and does not move; the mode stack
	     is fitted into whatever is left between the title and it. ]]
	local navTop = referenceHeight - LAYOUT.ScreenMargin * 2 - MENU.NAV_HEIGHT - LAYOUT.PanelPadding * 2
	local count = math.max(#modeEntries, 1)
	--[[ One gap short of the real room, so the bottom entry never lands exactly
	     on the nav row's top edge. Two blocks touching reads as one block. ]]
	local room = navTop - (titleBottom + LAYOUT.ScreenMargin) - LAYOUT.ElementGap
	local height = math.clamp(
		(room - (count - 1) * MENU.ENTRY_GAP) / count,
		MENU.ENTRY_HEIGHT_COMPACT,
		MENU.ENTRY_HEIGHT
	)
	local stack = count * height + (count - 1) * MENU.ENTRY_GAP
	--[[ An entry too short for its pitch line drops it and takes the phone's
	     smaller title, phone or not. Off a phone only a third entry gets that
	     short: in a small window (620 to 726 reference pixels) three come out
	     under 77. The line ends 93 below an entry's top, so under 73 it would
	     print over the entry beneath; and the bottom entry, with the stack
	     filling the band, ends ElementGap above navTop. navTop is two
	     PanelPaddings above the nav row and the row's rule hangs one above it
	     (buildNav), so the rule is PanelPadding under navTop, and under 77 the
	     bottom entry's line would run into it. Two entries are 79 or taller at
	     every height that is not compact, so for them this is exactly
	     `compact`. ]]
	local tight = compact
		or height + MENU.ENTRY_GAP < LAYOUT.PanelPadding + TEXT.Display + 8 + TEXT.Body + 4
		or height + LAYOUT.ElementGap + LAYOUT.PanelPadding
			< LAYOUT.PanelPadding + TEXT.Display + 8 + TEXT.Body + 4
	--[[ And entries that cannot stack at a thumb's height lay out side by side
	     instead: Campaign's third entry on a phone, where the band holds two
	     (2 x 48 + 20 = 116 of 116.6 at 480 reference pixels) and three need
	     208 (3 x MENU.ENTRY_TAP_MIN + 2 x 20). Never with two entries: below
	     480 (a viewport under 360 tall) two do not fit either, and they keep the stack they always had, so the
	     menu without Campaign is the one it always was at every height. The
	     row is one entry tall, as tall as the band allows up to a desktop
	     entry, and is centred in it the same way; its width is
	     MENU.ROW_WIDTH_COMPACT, which stops short of the lobby panel. ]]
	local row = count > 2 and tight and count * MENU.ENTRY_TAP_MIN + (count - 1) * MENU.ENTRY_GAP > room
	if row then
		height = math.clamp(room, MENU.ENTRY_HEIGHT_COMPACT, MENU.ENTRY_HEIGHT)
		stack = height
	end
	--[[ Centred in the room rather than pinned to the top of it, so a desktop
	     keeps the deliberate gap under the title that the 0.52 anchor gave it. ]]
	local bandTop = titleBottom + LAYOUT.ScreenMargin
	local entryTop = bandTop + math.max((room - stack) * 0.5, 0)

	--[[ PLAY is centred in the same band the mode stack fills, so the page swap
	     is a change of content rather than a change of layout. A button that
	     jumps when you press it reads as two different screens. ]]
	if playButton then
		local playHeight = if compact then MENU.PLAY_HEIGHT_COMPACT else MENU.PLAY_HEIGHT
		local playTop = bandTop + math.max((room - playHeight) * 0.5, 0)
		-- By its centre: see buildPlay. Same rectangle as a top-left placement.
		playButton.Position =
			UDim2.new(MENU.COLUMN_X + MENU.ENTRY_WIDTH * 0.5, 0, 0, playTop + playHeight * 0.5)
		playButton.Size = UDim2.new(MENU.ENTRY_WIDTH, 0, 0, playHeight)
		-- On the face MenuFeel gives PLAY, as in applyPlayLabel.
		local label = playButton:FindFirstChild("Label", true) :: TextLabel?
		if label then
			label.TextSize = if compact then TEXT.Display else TEXT.Title
			label.Size = UDim2.new(1, -MENU.ENTRY_TEXT_INSET, 0, label.TextSize + 6)
		end
		if playLine then
			--[[ The strapline goes on a phone for the same reason a mode entry's
			     does: in a 64-pixel button it is a second line of type sitting on
			     the first. ]]
			playLine.Visible = not compact
			compactLayout = compact
			applyPlayLabel()
			playLine.Position = UDim2.fromOffset(
				MENU.ENTRY_TEXT_INSET + 2,
				LAYOUT.PanelPadding + (if label then label.TextSize else TEXT.Title) + 8
			)
			playLine.Size = UDim2.new(1, -MENU.ENTRY_TEXT_INSET, 0, TEXT.Body + 4)
		end
	end

	--[[
		BACK goes in the margin between the title rule and the band, not in the
		band itself.

		It wanted a row of its own and it cannot have one. On the smallest phone
		this game supports — 480 reference pixels tall — the whole band between
		the title and the nav row is about 116 pixels (116.6), and the mode
		entries already need every one of them (two stacked with 30-pixel titles
		take 116; three lie side by side there). Taking MENU.BACK_HEIGHT plus a
		gap out of that pushed the second entry straight through the nav row,
		which is what verify_menu caught.

		The margin gap is exactly ScreenMargin on every viewport, so a MENU.BACK_HEIGHT
		under that always fits with room either side. It is wide rather than tall
		to stay tappable, and Escape and B do the same job for the two schemes
		that have them.
	]]
	if backButton then
		backButton.Position =
			UDim2.new(MENU.COLUMN_X, 0, 0, titleBottom + (LAYOUT.ScreenMargin - MENU.BACK_HEIGHT) * 0.5)
		backButton.Size = UDim2.new(MENU.BACK_WIDTH, 0, 0, MENU.BACK_HEIGHT)
	end

	for index, entry in modeEntries do
		if row then
			--[[ Across the row, a gap apart. The title is TEXT.Large here: at
			     640x360 an entry is 135 reference pixels wide, and CAMPAIGN at
			     TEXT.Heading measures 118 against the 115 the inset leaves. The
			     tag moves under the title into the pitch line's place, because
			     in the top-right corner of an entry this narrow it ran into the
			     title. ]]
			local width = (MENU.ROW_WIDTH_COMPACT - (count - 1) * MENU.ROW_GAP_COMPACT) / count
			entry.button.Position =
				UDim2.new(MENU.COLUMN_X + (index - 1) * (width + MENU.ROW_GAP_COMPACT), 0, 0, entryTop)
			entry.button.Size = UDim2.new(width, 0, 0, height)
			entry.title.TextSize = TEXT.Large
			entry.title.Size = UDim2.new(1, -MENU.ENTRY_TEXT_INSET, 0, entry.title.TextSize + 6)
			--[[ Scaled to fit, never past TEXT.Large (entry.fit): in a 4:3 window
			     360 to 377 pixels tall (a 5:4 one up to 402) an entry leaves 75
			     to 86 reference pixels inside the inset, and CAMPAIGN at
			     TEXT.Large is about 86.5. Everywhere else it is TEXT.Large. ]]
			entry.title.TextScaled = true
			entry.fit.Parent = entry.title
			entry.line.Visible = false
			entry.inRow = true
			entry.tag.AnchorPoint = Vector2.zero
			entry.tag.Position =
				UDim2.fromOffset(MENU.ENTRY_TEXT_INSET + 2, LAYOUT.PanelPadding + entry.title.TextSize + 8)
			-- Two lines of room: JOIN IN PROGRESS is wider than a narrow entry, and wraps.
			entry.tag.Size = UDim2.new(1, -MENU.ENTRY_TEXT_INSET, 0, TEXT.Body * 2)
			entry.tag.TextWrapped = true
			entry.tag.TextYAlignment = Enum.TextYAlignment.Top
			entry.tag.TextXAlignment = Enum.TextXAlignment.Left
			continue
		end
		if entry.inRow then
			-- Back from the row (a window resized, a phone turned): the tag goes
			-- back to the top-right corner buildModes gave it.
			entry.inRow = false
			entry.title.TextScaled = false
			entry.fit.Parent = nil
			entry.tag.AnchorPoint = Vector2.new(1, 0)
			entry.tag.Position = UDim2.new(1, 0, 0, LAYOUT.PanelPadding + 6)
			entry.tag.Size = UDim2.new(0.5, 0, 0, TEXT.Body)
			entry.tag.TextWrapped = false
			entry.tag.TextYAlignment = Enum.TextYAlignment.Center
			entry.tag.TextXAlignment = Enum.TextXAlignment.Right
		end
		entry.button.Position =
			UDim2.new(MENU.COLUMN_X, 0, 0, entryTop + (index - 1) * (height + MENU.ENTRY_GAP))
		entry.button.Size = UDim2.new(MENU.ENTRY_WIDTH, 0, 0, height)
		entry.title.TextSize = if tight then TEXT.Heading else TEXT.Display
		entry.title.Size = UDim2.new(1, -MENU.ENTRY_TEXT_INSET, 0, entry.title.TextSize + 6)
		--[[ The pitch line is the first thing to go: it is flavour, and on a
		     phone it is flavour sitting on top of the next entry's title. ]]
		entry.line.Visible = not tight
		entry.line.Position =
			UDim2.fromOffset(MENU.ENTRY_TEXT_INSET + 2, LAYOUT.PanelPadding + entry.title.TextSize + 8)
	end

	if briefingColumn then
		-- Nor beside the row: just off a phone (620 to 654 reference pixels)
		-- its third entry reaches the column in a window narrower than 16:10.
		briefingColumn.Visible = not compact and not row
		briefingColumn.Position = UDim2.new(1 - MENU.COLUMN_X, 0, 0, entryTop + stack * 0.5)
	end

	--[[ The nav row narrows with the screen — four entries across 82% of a phone
	     held upright is about 86 reference pixels each, and "LOADOUTS" at
	     TEXT.Large does not fit in that. The sub-line goes with it: two lines of
	     type in a 46-pixel row that has shrunk is one line too many. ]]
	for _, entry in navEntries do
		entry.label.TextSize = if compact then TEXT.Body else TEXT.Large
		entry.label.Size = UDim2.new(1, 0, 0, entry.label.TextSize + 2)
		entry.line.Visible = not compact
		entry.line.Position = UDim2.fromOffset(0, entry.label.TextSize + 2)
		--[[ The focus underline sits two pixels under the last line of type
		     showing: the sub-line on a desktop, the title alone on a phone,
		     where the sub-line has gone and an underline at the foot of the
		     cell would belong to nothing. ]]
		entry.underline.Position =
			UDim2.new(0.5, 0, 0, entry.label.TextSize + 2 + (if compact then 0 else TEXT.Body) + 2)
	end

	--[[ The nameplate, top right (UI/MenuNameplate): its own module, laid out
	     from here because this is where the menu learns how tall it is. One
	     row below UITheme.Nameplate.CompactBelow, so it ends above the lobby
	     panel on the smallest phone. ]]
	callController("MenuNameplate", "layout", referenceHeight)

	--[[ The results poster has a phone layout of its own now, on the same
	     COMPACT_HEIGHT line. It used to have none: at 520 reference pixels the
	     WAVE line printed over the verdict and the third row of names ran under
	     PLAY AGAIN. See UI/ResultsReveal. ]]
	if state.reveal then
		state.reveal:layout(referenceHeight)
	end
end

local function refreshScale()
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local height = camera.ViewportSize.Y
	--[[ A viewport of zero is a camera that has not resolved yet, which happens
	     for the first frame or two of a fresh client. Returning was correct —
	     laying out against zero would be worse — but returning and never coming
	     back is what left the menu unpositioned when nothing resized the window
	     afterwards. One deferred retry costs nothing and closes it. ]]
	if height <= 0 then
		task.defer(function()
			local later = Workspace.CurrentCamera
			if later and later.ViewportSize.Y > 0 then
				refreshScale()
			end
		end)
		return
	end

	local factor = UITheme.scaleFor(height)
	local inverse = UDim2.fromScale(1 / factor, 1 / factor)
	for _, layer in layers do
		layer.scale.Scale = factor
		layer.frame.Size = inverse
	end

	--[[ The layout follows the scale, because the two are the same question:
	     how much room this screen actually has in the units everything below is
	     written in. See layoutColumns. ]]
	layoutColumns(height / factor)
end

--[[ The viewport signal belongs to the camera, and the camera is replaced on
     death, on spectate and on a rejoin. One connection, re-pointed each time,
     rather than one more every time the camera changes. ]]
local viewportConnection: RBXScriptConnection? = nil

function watchViewport()
	if viewportConnection then
		viewportConnection:Disconnect()
		viewportConnection = nil
	end
	local camera = Workspace.CurrentCamera
	if camera then
		viewportConnection = camera:GetPropertyChangedSignal("ViewportSize"):Connect(refreshScale)
	end
	refreshScale()
end

local function build()
	gui = Instance.new("ScreenGui")
	gui.Name = "FL_MainMenu"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = MENU_ORDER
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")
	trove:add(gui)

	menuRoot = Widgets.frame(gui, "Menu", COLOR.Background, MENU.MENU_SCRIM)
	menuRoot.Size = UDim2.fromScale(1, 1)
	menuRoot.Visible = false
	--[[ Between the root and the content layer, and that ordering is the whole
	     of what puts it behind the interface: ZIndexBehavior is Sibling, so
	     equal-ZIndex siblings draw in creation order. Reached through the
	     Registry rather than required, because this file is 182 top-level locals
	     against audit.py's ceiling of 185 and a backdrop is not worth one of the
	     three that are left. ]]
	callController("MenuBackdrop", "attach", menuRoot)
	menuLayer = newLayer(menuRoot)

	trove:add(function()
		if viewportConnection then
			viewportConnection:Disconnect()
			viewportConnection = nil
		end
	end)

	blur = Instance.new("BlurEffect")
	blur.Name = "FL_MainMenu"
	blur.Size = 0
	blur.Enabled = false
	blur.Parent = Lighting
	trove:add(blur)

	--[[ The mixer bus. Everything the client plays under SoundService is adopted
	     into it, which is what makes the volume slider mean something without
	     every controller having to know it exists. ]]
	masterGroup = Instance.new("SoundGroup")
	masterGroup.Name = "FL_Master"
	masterGroup.Volume = AudioConfig.Mix.MasterVolume
	masterGroup.Parent = SoundService
	trove:add(masterGroup)
	--[[ Handed to UiSound so every cue in the interface routes through it. Only
	     the menu's own sounds used to, which meant the master volume setting
	     silently did not apply to the hitmarker, the shop, the pause menu or any
	     of the other five — they each made their own ungrouped Sound. ]]
	UiSound.setGroup(masterGroup)

	--[[ LIGHTS ON's feel, before the buttons it takes over are built: buildPlay,
	     buildModes and buildNav hand their pieces to it as they make them. ]]
	state.feel = MenuFeel.new(trove)

	buildTitle()
	buildPlay()
	buildModes()
	buildBriefing()
	buildLobby()
	buildNav()
	--[[ Who the player is and what they hold, top right, where the balance
	     used to be: UI/MenuNameplate. Reached through the Registry, the way the
	     backdrop is and for the same reason, and placed by layoutColumns. ]]
	callController("MenuNameplate", "attach", menuLayer)
	buildResults()
	buildTeleport()

	--[[ And the intro, after everything it switches on exists. It writes
	     nothing until the first open() plays it. ]]
	local navFeels = {}
	for _, entry in navEntries do
		table.insert(navFeels, entry.feel)
	end
	state.intro = MenuIntro.new({
		kicker = titleKicker,
		fading = titleFading,
		fadingScale = titleFading:FindFirstChildOfClass("UIScale"),
		rule = titleRule,
		ruleWidth = MENU.TITLE_RULE_WIDTH,
		navRule = navRow:FindFirstChild("Rule"),
		feel = state.feel,
		play = state.playFeel,
		nav = navFeels,
	})

	--[[ The root page is the built state, not just the opened one: the mode
	     entries are constructed visible and would show through the first frame
	     of the menu otherwise. ]]
	setPage("Root")
	refreshScale()
end

local function adopt(instance: Instance)
	if instance:IsA("Sound") and instance.SoundGroup == nil then
		instance.SoundGroup = masterGroup
	end
end

-- ── public API ──────────────────────────────────────────────────────────────

--[[
	Puts the menu back the way it should be, without touching the saved camera.

	For one case, and it has two halves. The settings panel opens over a live
	round and suppresses the same things this menu does; while it is up the round
	ends and this menu opens behind it; closing the panel then hands input and
	the HUD back over a menu that is still on screen, and hands gamepad selection
	back to nothing at all — which on a console is a screen where no button can
	be pressed. So both are re-asserted here.

	Only the pushes are repeated. The camera and cursor the menu saved on the way
	in are left exactly as they are, because they are what it still has to hand
	back later — which is why this is not simply `setSuppressed(true)` again.
]]
function MainMenuController:reassertSuppression()
	if not state.suppressed then
		return
	end
	pushSuppression(true)
	-- Idempotent: setSuppressed inside sees no change and returns, and the
	-- selection block at the end is the half this call is really after.
	refreshVisibility()
end

--[[ Kept as a courtesy for anything that used to ask the menu for a preference.
     SettingsController is the store; this is a forward, not a second copy. ]]
function MainMenuController:getSetting(key: string): any
	local settings = Registry.find("SettingsController")
	if not settings or typeof(settings.get) ~= "function" then
		return nil
	end
	local ok, value = pcall(settings.get, settings, key)
	return if ok then value else nil
end

function MainMenuController:setSetting(key: string, value: any): boolean
	local settings = Registry.find("SettingsController")
	if not settings or typeof(settings.set) ~= "function" then
		return false
	end
	local ok, changed = pcall(settings.set, settings, key, value)
	return ok and changed == true
end

function MainMenuController:getLobbyState(): any
	return table.clone(lobby)
end

--[[ Shows the result screen by hand. Only for a developer checking the layout
     without dying fifteen waves in. ]]
function MainMenuController:showResults(payload: any)
	showResults(payload)
end

--[[
	When the award card may land on the results poster: (seconds from now,
	whether the poster is in its phone layout), or nil with no poster up.

	The menus run on the results clock. The debrief's beats come first, then
	its badges; the award card waits until AwardAfterBadges after the last
	badge and AwardAfterPayout after the money has landed, so a LEVEL stamp
	never lands on the outcome's slam or on somebody's badge — and the vote
	opens at ResultsDuration after all of it. Ask it when the award arrives,
	and again each frame while waiting: the answer moves when the money lands,
	and is 0 once the beat has passed or the poster was skipped. On a phone the
	card docks right, in the column the poster leaves it (Reveal.CompactDockX).
]]
function MainMenuController:awardDelay(): (number?, boolean?)
	local reveal = state.reveal
	if not state.results or not reveal then
		return nil
	end
	local seconds = reveal:awardDelay()
	if seconds == nil then
		return nil
	end
	return seconds, reveal:isCompact()
end

--[[ Whether the player skipped the results poster's reveal. A card counting
     over the poster jumps to its end when this turns true, so one press means
     "show me everything now" for the whole screen. ]]
function MainMenuController:revealSkipped(): boolean
	local reveal = state.reveal
	return state.results and reveal ~= nil and reveal:wasSkipped()
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

function MainMenuController:init()
	build()

	-- The round may already be running when this client arrives; read it quietly
	-- so the first real transition is the first thing that moves the menu.
	state.roundState = Attributes.get(Workspace, GA.RoundState, ROUND.Lobby)
	refreshLobby()
end

function MainMenuController:start()
	for _, instance in SoundService:GetDescendants() do
		adopt(instance)
	end
	trove:connect(SoundService.DescendantAdded, adopt)

	--[[ The CAREER line, and progression does NOT move on ProfileController's
	     signal — XP and Scrip ride their own remote and their own attributes.
	     Without this the level under CAREER would be right only until the round
	     that changed it. ProfileController's own signal fed the balance, which
	     the nameplate now draws and listens for itself. ]]
	local career = Registry.find("ProgressionController")
	if career and career.changed then
		trove:add(career.changed:connect(refreshCareerLine))
	end

	local store = Registry.find("ProfileController")
	if store then
		--[[ RoundPayout and RoundEnded are fired a moment apart with no ordering
		     guarantee between them. Whichever lands first draws what it has; this
		     is the case where the money arrives after the scoreboard is already
		     up, and it has to fill in rather than wait for the next round. ]]
		if store.paid then
			trove:add(store.paid:connect(function(payload: any)
				payoutShown = payload
				if state.results then
					applyPayout(payload)
				end
			end))
		end
	end
	refreshCareerLine()

	trove:connect(Remotes.Event.LobbyStateChanged.OnClientEvent, onLobbyState)
	trove:connect(Remotes.Event.RoundEnded.OnClientEvent, showResults)

	--[[
		The server sending everybody home after a wipe.

		Through dismissResults rather than open(), so it is the SAME exit the
		player would have taken themselves: the results poster comes down, the
		confetti is cleared, the back sound plays, and the LeaveMatch that path
		already sends is a harmless second copy of the flag the server has
		written. One way back to the menu rather than two that have to agree.
	]]
	--[[ isOpen() counts the results poster, so the old test skipped exactly the
	     case this remote is for: the wipe poster stayed up for its whole 30
	     seconds instead of the server's 8. ]]
	trove:connect(Remotes.Event.ReturnToMenu.OnClientEvent, function()
		if state.results then
			dismissResults()
		elseif not state.open then
			MainMenuController:open()
		end
	end)

	--[[ A join into a round already running is answered with RoundInProgress,
	     not a lobby message, so the menu used to sit on SEARCHING and then say
	     the server never answered, covering the spectate screen it had put the
	     player in. ]]
	trove:connect(Remotes.Event.RoundInProgress.OnClientEvent, function()
		state.pending = ""
		state.committed = true
		refreshEntries()
		MainMenuController:close()
	end)

	-- Walking out drops the "you're in" state with it.
	trove:connect(player:GetAttributeChangedSignal(PA.LeftMatch), function()
		if player:GetAttribute(PA.LeftMatch) == true then
			state.committed = false
			refreshLobby()
		end
	end)

	trove:connect(Workspace:GetAttributeChangedSignal(GA.CurrentMap), refreshMapLine)
	trove:connect(Remotes.Event.MapLoading.OnClientEvent, refreshMapLine)
	refreshMapLine()
	--[[ The lobby panel's Campaign caption, as a tower is lit or the door
	     shuts mid-round: LobbyStateChanged is only re-sent when one of its own
	     fields changes, or on its slow repeat. ]]
	for _, key in { GA.CampaignTowersEver, GA.CampaignState } do
		trove:connect(Workspace:GetAttributeChangedSignal(key), refreshLobby)
	end
	trove:connect(Remotes.Event.HitConfirmed.OnClientEvent, MainMenuStats.onHitConfirmed)

	--[[
		The way back off the mode page without a mouse.

		Escape and B are what every other screen in this game closes on, and the
		mode list is a page rather than a panel, so they step back one instead of
		closing anything. On the root page they do nothing at all — the main menu
		in the lobby is not something a player should be able to dismiss into an
		empty screen.

		`processed` is respected for Escape so going to the Roblox menu is not
		also a page change. Not for B: with a mode button selected the engine
		marks B processed, which is every press on this page.
	]]
	trove:connect(UserInputService.InputBegan, function(input: InputObject, processed: boolean)
		--[[ LIGHTS ON: any press finishes the title's intro on the frame it
		     happens. Nothing here sinks it, so it still lands on whatever it
		     hit — a tap on PLAY at t 0.2 opens PLAY. ]]
		if state.open and MenuIntro.isPress(input) then
			state.intro:skip()
		end
		if not state.open or state.page ~= "Modes" then
			return
		end
		local key = input.KeyCode
		if key == Enum.KeyCode.ButtonB then
			--[[ Only when the press is the menu's: B is also how every panel
			     opened over this page closes, and the map vote sits over it
			     through the countdown. Taking B there reset the page and
			     cleared the vote's pad selection. ]]
			if state.voteOpen then
				return
			end
			local selected = GuiService.SelectedObject
			if selected ~= nil and not selected:IsDescendantOf(gui) then
				return
			end
			UiSound.play(AudioConfig.UI.MenuBack)
			setPage("Root")
		elseif key == Enum.KeyCode.Escape and not processed then
			UiSound.play(AudioConfig.UI.MenuBack)
			setPage("Root")
		end
	end)
	trove:connect(Remotes.Event.DamageTaken.OnClientEvent, MainMenuStats.onDamageTaken)
	trove:connect(Remotes.Event.SurvivorStateChanged.OnClientEvent, MainMenuStats.onSurvivorStateChanged)

	trove:connect(Remotes.Event.StatsUpdated.OnClientEvent, function(payload: any)
		if typeof(payload) ~= "table" then
			return
		end
		-- StatsService:snapshot is keyed by player name, one record each.
		for name, record in payload do
			if typeof(name) == "string" and typeof(record) == "table" then
				MainMenuStats.merge(name, record)
			end
		end
	end)

	--[[ Both the remote and the Workspace attribute report the same transition;
	     whichever lands first moves the menu and the other is a no-op. ]]
	trove:connect(Remotes.Event.RoundStateChanged.OnClientEvent, function(payload: any)
		if typeof(payload) == "table" and typeof(payload.state) == "string" then
			onRoundState(payload.state)
		end
	end)
	trove:connect(Workspace:GetAttributeChangedSignal(GA.RoundState), function()
		onRoundState(Attributes.get(Workspace, GA.RoundState, ROUND.Lobby))
	end)

	trove:connect(player:GetAttributeChangedSignal(PA.ReviveProgress), MainMenuStats.noteHelpProgress)
	trove:connect(player:GetAttributeChangedSignal(PA.State), reassertFreeCursor)

	--[[ MatchmakingService teleports a player to another server without sending
	     them anything first, so the engine's own signal is the only warning this
	     screen gets. Without it the player's game simply stops responding. ]]
	trove:connect(player.OnTeleport, function(teleportState: Enum.TeleportState)
		if teleportState == Enum.TeleportState.Failed then
			state.teleporting = false
			state.pending = ""
			setMessage("That server could not be reached. Pick a mode to play here.")
		else
			state.teleporting = true
		end
		refreshVisibility()
	end)

	watchViewport()
	trove:connect(Workspace:GetPropertyChangedSignal("CurrentCamera"), watchViewport)

	trove:connect(RunService.RenderStepped, update)

	--[[ The menu is what a player arrives to, whatever this server is doing,
	     unless the server has already let them into its round. A player
	     another server's matchmaker sent here for it is admitted once this
	     client has booted (the bootstrap's RequestInitialState, after every
	     start), so their RoundInProgress closes this a moment after it opens;
	     the test stays for one that lands while this was starting. ]]
	if not state.committed then
		self:open()
	end
end

--[[ The join-time snapshot. A player who loaded into a server that is already
     mid-round gets a menu that says so, rather than one that claims the lobby is
     empty until the next broadcast. ]]
function MainMenuController:onInitialState(payload: any)
	if typeof(payload) ~= "table" then
		return
	end
	if typeof(payload.lobby) == "table" then
		onLobbyState(payload.lobby)
	end
	if typeof(payload.roundState) == "string" then
		state.roundState = payload.roundState
		lobby.inProgress = payload.roundState == ROUND.InProgress or payload.roundState == ROUND.Starting
	end
	refreshLobby()
end

function MainMenuController:destroy()
	setSuppressed(false)
	-- Its own ScreenGui, so the menu's trove does not take it with it.
	LobbyClock.destroy()
	table.clear(modeEntries)
	table.clear(navEntries)
	table.clear(resultRows)
	trove:destroy()
end

Registry.register("MainMenuController", MainMenuController)

return MainMenuController
