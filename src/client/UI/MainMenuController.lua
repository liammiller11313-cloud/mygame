--!nonstrict
--[[
	MainMenuController — the poster the game opens on, and the one it closes on.

	This is the first thing anybody sees, so it is not a game UI. It is a worn
	movie poster: a black field, a handful of white words, and exactly one orange
	thing telling you where to look. PLAY, tonight's map with the countdown under
	it, a row of places to go first, and behind PLAY a card for each mode. Every
	box that is not on this screen was left off on purpose.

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
	UI/MenuFeel, LIGHTS ON), the countdown's last ten seconds and the lights
	going out on zero (UI/LastTen, LAST TEN), the letterbox, its gate, the
	film grain and the subtitle line under PLAY (UI/MenuCinema, THE COLD
	OPEN), the poster of tonight's map that the lobby panel becomes
	(UI/MenuTonight, NOW SHOWING) and the faces of the mode cards
	(UI/ModeCards) are all driven from `update` here but live in their own
	modules, and that split is load-bearing rather than tidiness.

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

	── ONE COUNTDOWN ───────────────────────────────────────────────────────────
	The lobby clock has two faces: the number at the foot of the poster here,
	and UI/LobbyClock's chip at the top of the screen, for somebody who is in
	the shop. They are never both up. refreshVisibility and a slow poll in
	`update` tell the chip whether the poster or the map vote is showing the
	time already; it steps aside while one is, and comes back while a panel
	covers it or neither is up. While it is up UI/MenuTonight puts the number
	away, because a panel does not hide what is behind it. HOLD ON has neither,
	and no ticks: the clock is this server's, and the player is leaving it.

	── OUT TO THE GLASS ────────────────────────────────────────────────────────
	On a phone with a notch the picture is wider than the area a phone keeps
	clear for buttons. This ScreenGui covers the picture, so the photograph,
	the letterbox and the grounds behind the results and HOLD ON reach the
	edges of the screen; every layer that holds a word or a button hangs from a
	frame over the safe area instead (UI/SafeArea, inner), and nothing readable
	is ever under the notch. With no notch the two are one rectangle.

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
	  * MASTER VOLUME and SOUND EFFECTS drive a SoundGroup this controller owns,
	    and it adopts into it every ungrouped Sound under SoundService. The other
	    four groups, the music's, the ambience's and the two the server's sounds
	    play through, are Audio/Buses'. The SETTINGS themselves belong to
	    SettingsController, which owns every preference in the game and draws the
	    panel this screen's SETTINGS line opens; only the one group lives here.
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

-- The left margin every headline, rule and mode card lines up against.
local TITLE_LINE = TEXT.Title + 6

--[[
	PLAY, and the page behind it.

	The menu used to open straight onto the mode list, which put a decision in
	front of a player before they had been shown anything: two entries with
	nothing above them but a title, and nothing to suggest that SHOP and LOADOUTS
	were things you might want to do FIRST. The modes are one press deep now,
	behind a single button that says what the game is for.

	Nothing about matchmaking changed — pressing a mode still sends RequestMode
	and the server still decides which server or round you land in. This only
	moved WHEN the question is asked.
]]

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
-- What each mode is, the way the owner says it. The numbers are formatted from
-- GameModeConfig rather than typed, so the pitch on the front screen can never
-- end up promising a wave that is not there. What else there is to know (who can
-- play, how long it takes) is the line at the card's foot, UI/MapDossier's, and
-- neither says what the other does.
local MODE_ENTRIES = {
	{
		id = MODES.Classic,
		title = "CLASSIC",
		line = string.format("Survive all %d waves. Loot the loot rooms.", GameModeConfig.getWaveCount()),
	},
	{
		id = MODES.Versus,
		title = "VERSUS",
		line = string.format(
			"Half of you are the infected. Needs %d players.",
			GameModeConfig.Versus.MinPlayersToStart
		),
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
-- And the fourth. Its title is on two lines everywhere: no card is wide enough for it on one.
table.insert(MODE_ENTRIES, {
	id = MODES.EveryMan,
	title = (string.gsub(GameModeConfig.modeTitle(MODES.EveryMan), "MAN ", "MAN\n")),
	line = "Classic, but survive the other players too. Last one standing wins.",
})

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
     phone layout: what PLAY says goes by both (refreshPlayLine). ]]
local inviteFrom = ""
local compactLayout = false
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
	--[[ Whether this player was in the running round when it was last asked,
	     so yieldToRound acts once, as they come into it. ]]
	inRound = false,
	-- They walked out of it after its first wave had begun, which is final: they can only watch it now.
	walkedOut = false,
	--[[ Which page of the menu is up: "Root" is PLAY, "Modes" is the heading row
	     and the mode cards. One field rather than a pile of booleans, so the
	     menu can never be half way between the two. ]]
	page = "Root",
	teleporting = false,
	roundState = ROUND.Lobby,
	--[[ A map vote is on screen. Pushed in by MapVoteController rather than
	     polled, because the menu has no reason to know when votes happen and
	     every reason to get out of the way when one does. ]]
	voteOpen = false,
	--[[ Which of the two it is, by name: how hard it is to be is asked right after the map
	     (UI/DifficultyPage), and for a moment both are up. And whether that is a question
	     to somebody alone, who is not counted down at. ]]
	votes = {} :: { [string]: boolean },
	voteQuiet = false,
	-- The outcome on the results poster as it was written, and whether that is one to have lived through.
	outcome = "",
	verdict = "",
	survived = false,
	nightPaid = "",
	--[[ And has been for long enough that its ground is solid. From then on the
	     menu is not drawn: it was a whole screen painted for nobody, under
	     another one, on a tablet that has few to spare. `voteOpenedAt` is which
	     showing of the vote that was. ]]
	underVote = false,
	-- Somebody sits at the workbench: the game's own camera looks at it, and this screen would be in front.
	covered = false,
	voteOpenedAt = 0,
	-- When to ask again whether a full panel is over the menu: see the poll in `update`.
	chipCheckAt = 0,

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
	     RoundService sends that team home when the poster's time is up) rather than back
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
	--[[ PLAY's word and its strapline fitted to their room, made with them in
	     buildPlay and run by layoutColumns and refreshPlayLine. Held here for
	     the budget. ]]
	fitPlayLine = nil :: any,
	-- PLAY for somebody's first round, and ALL MODES beside it (UI/PlayNow). Nil with that switched off.
	playNow = nil :: any,
	booted = false,
	-- What updateFlicker last wrote to LIGHT and its rule, so it writes only a change.
	lightShown = -1,
	ruleShown = -1,
	--[[ LIGHT's halation, the orange glow round the tube: a UIStroke made in
	     buildTitle, written only by updateFlicker. Held here rather than in a
	     local of its own, for the budget. ]]
	halo = nil :: any,
	--[[ LAST TEN: the countdown's last ten seconds — the tick, the punch, the
	     tape — and the lights going out on zero (UI/LastTen), made with the
	     lobby panel in buildLobby. Held here for the same reason as the rest. ]]
	lastTen = nil :: any,
	--[[ The mode page, made in buildModes and held here for the budget too: the
	     heading row's pieces ({ row, backLabel, label, party, join, servers }) and
	     the call that lights PARTY for an invitation (invited), and
	     UI/ModeCards, which draws the cards' faces. ]]
	heading = nil :: any,
	cards = nil :: any,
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
	-- Who those are, { UserId, DisplayName } each: in the round, or in the next one.
	starring = {} :: { any },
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
	--[[ Whose pick the server is counting down to, as this screen prints them;
	     "" for nobody's, and for this player's own. ]]
	pickedBy = "",
}

local flicker = TitleFlicker.new(true)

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

--[[ Whether this player is in the round running now: standing, down, or dead
     and waiting for a breather, and in Versus on the infected side, where a
     player's survivor state reads Spectating. Read off the attributes each time.
     A client that was still loading when the round began has been told nothing,
     and what it has been told may be about a round that is over. ]]
local function inRound(): boolean
	local round = Attributes.get(Workspace, GA.RoundState, ROUND.Lobby)
	local running = round == ROUND.Starting or round == ROUND.InProgress
	if not running or player:GetAttribute(PA.LeftMatch) == true then
		return false
	end
	local spectating = Enums.SurvivorState.Spectating
	return Attributes.get(player, PA.State, spectating) ~= spectating
		or (
			Attributes.get(Workspace, GA.Mode, "") == MODES.Versus
			and player:GetAttribute(PA.VersusRole) == Enums.Team.Infected
		)
end

--[[
	THE MENU NEVER COVERS A PLAYER WHO IS IN THE ROUND.

	As they come into it the menu goes, and the map vote's card with it where a
	result is still being shown. A round starting and an answered mode pick have
	always closed the menu; this is for the ways in that say neither: a breather
	dropping somebody in, the server letting them in by itself, a body that lands
	before the message about it or after. Attributes and remotes keep no order
	between them, so it is asked on every change of the three facts inRound is
	made of, and the last one to land is the one that closes it.

	Only on the way in. LEAVE MATCH opens the menu while the body is still
	standing, for as long as the server takes to answer, and a hit that lands in
	that moment must not shut it again.
]]
local function yieldToRound()
	local now = inRound()
	if now and not state.inRound then
		MainMenuController:close()
		callController("MapVoteController", "dismiss")
		callController("DifficultyPage", "close")
	end
	state.inRound = now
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
	-- And the one beside it, with the people on it: the menu has it in another place (refreshVisibility).
	callController("PlayerListController", "setButtonVisible", not value)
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

	WITH THE GAME'S OWN LIST (PlayerListConfig, UI/PlayerListController) Roblox's never comes
	up at all, whatever the three reasons say. What is above about it is for when that is off.
]]
local function applyCoreGui()
	local fading = false
	local cutscene = Registry.find("CutsceneController")
	if cutscene and typeof(cutscene.isFadingUp) == "function" then
		local ok, value = pcall(cutscene.isFadingUp, cutscene)
		fading = ok and value == true
	end
	local cinematic = state.cinematic or fading
	local own = require(Shared.Config.PlayerListConfig).Enabled
	local listDown = own or state.suppressed or cinematic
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

		It is not drawn under the vote, though, once the vote's ground is solid
		(underVote). That is paint saved and nothing else: the menu is still open
		there, and back in the frame the vote goes.
	]]
	local lobbyVisible = state.open

	gui.Enabled = state.teleporting
		or ((state.open or state.results) and not state.underVote and not state.covered)
	--[[ Neither the menu nor the results are left up behind the HOLD ON card,
	     which is opaque over both. A Frame takes no press of its own, so a tap
	     on the card used to go through it and turn the page underneath, or
	     open the shop over the top of it. ]]
	menuRoot.Visible = lobbyVisible and not state.teleporting
	--[[ The backdrop's flicker runs off RenderStepped, so it is told when it is
	     on screen rather than left running: the menu is hidden for the whole
	     fifteen minutes of a round, and a per-frame connection behind a hidden
	     frame is work per frame for nobody. ]]
	callController("MenuBackdrop", "setActive", lobbyVisible and not state.covered)
	--[[ And the sounds of a round going on without this player, whose camera is
	     following it behind this screen (Audio/Buses). ]]
	callController("Buses", "setMenuOpen", lobbyVisible)
	--[[ And the film grain round the picture and what is heard outside
	     (UI/MenuCinema), for the same reason, and not while a map vote or the
	     HOLD ON card is up either: both grounds are opaque and the vote rolls
	     its own grain, so this one re-rolled behind them would be work for
	     nobody. Both come back through here as they go, so it starts again
	     then. ]]
	callController(
		"MenuCinema",
		"setActive",
		lobbyVisible and not state.voteOpen and not state.teleporting and not state.covered
	)
	-- And an invitation's card (UI/MenuParty), which must not lie on the vote's buttons.
	callController("MenuParty", "setActive", lobbyVisible and not state.teleporting, state.voteOpen)
	-- And the button for who is here (UI/PlayerListController), which has no business under any of those either.
	callController(
		"PlayerListController",
		"setMenu",
		lobbyVisible and not state.voteOpen and not state.teleporting and not state.covered
	)
	resultsRoot.Visible = state.results and not state.teleporting
	teleportRoot.Visible = state.teleporting
	setSuppressed(state.open or state.results)

	--[[ A controller has no cursor, so a screen nothing selects is a screen a pad
	     player cannot press a single button on. Selection follows whichever of
	     the three screens is up, and is handed back when none of them is —
	     leaving it on a hidden button eats every D-pad press in the game. ]]
	local landing: TextButton? = nil
	if state.results then
		--[[ On PLAY AGAIN, not on the way out. A pad landing on RETURN TO LOBBY
		     makes leaving the default action of a screen whose whole purpose is
		     to ask whether you want another go.

		     Not while the debrief is still revealing the poster: both buttons are
		     hidden until their beat, and after a skip they take no press for
		     ResultsReveal's SKIP_HOLD, so that an A mashed through the end of a
		     round cannot fire one unseen; the reveal calls back here itself once
		     they take presses and the A that skipped has been let go. Until then
		     a pad is on nothing of this menu's — the lobby's PLAY, or the last
		     poster's PLAY AGAIN — so a press is a skip or nothing. ]]
		local reveal = state.reveal
		if not (reveal and reveal:isRevealing()) then
			local again = if resultAgainButton and resultAgainButton.Visible then resultAgainButton else nil
			landing = again or resultContinueButton
		end
	elseif lobbyVisible then
		--[[ Whichever page is up. Pointing a pad at a mode entry that PLAY has not
		     revealed yet is pointing it at a hidden button, which eats every D-pad
		     press in the menu. ]]
		landing = if state.page == "Modes" then firstModeButton else playButton
	end
	if state.voteOpen or state.teleporting then
		-- The vote takes the pad to its own cards, and HOLD ON has nothing to press.
		landing = nil
	end
	--[[ Never while a full panel is over any of it: the pad is that panel's. Moved
	     to a button under one, the next A, pressed at the shop, turned the page
	     behind it, and the one after that sent RequestMode, neither of them seen.
	     Every panel comes back through here as it closes (reassertSuppression),
	     and the pad lands then. And only ever this menu's own selection is handed
	     back, so that the vote keeps the card a pad is on. ]]
	if not LobbyClock.isCovered() then
		if landing then
			GamepadFocus.capture(landing)
		else
			GamepadFocus.release(playButton)
		end
	end

	-- ONE COUNTDOWN, in the header: whichever of the two is up now, or HOLD ON. (And a phone's results: they have the
	-- outcome where the chip hangs, and a clock of their own at the foot.)
	LobbyClock.follow(
		state.open or state.teleporting or (state.results and state.reveal:isCompact()),
		state.voteOpen
	)
end

--[[
	Shows one page of the menu.

	Root is PLAY; Modes is the heading row and the cards behind it. Everything
	else on the screen — nav row, tonight's poster — belongs to both and is
	untouched here, because those are the things a player should be able to
	reach from either page. The title belongs to both as well, except on a
	phone, where the cards need the room it stands in.

	Called on open as well as on the press, so a menu reopened after a round
	always comes back on Root rather than wherever it was left. `back` is the
	player turning back: BACK, B or BACKSPACE.
]]
local function setPage(page: string, back: boolean?)
	local modes = page == "Modes"
	local entering = modes and state.page ~= "Modes"
	state.page = page
	-- One cue for the page turning, whichever way it goes and however it was asked for.
	if entering then
		UiSound.play(AudioConfig.UI.MenuPage)
	elseif back then
		UiSound.play(AudioConfig.UI.MenuBack)
	end

	if playButton then
		playButton.Visible = not modes
	end
	callController("MenuParty", "setPage", not modes)
	if state.heading then
		state.heading.row.Visible = modes
	end
	for _, entry in modeEntries do
		entry.button.Visible = modes
	end
	--[[ The cards' cut-in, on the way in and only then: asked for the page it is
	     already on, the menu does not deal them again. ]]
	if state.cards and (entering or not modes) then
		state.cards:page(modes, back)
	end
	-- The same expression in layoutColumns, for a phone turned with the page up.
	local titled = not (compactLayout and state.page == "Modes")
	titleFading.Visible = titled
	titleLight.Visible = titled
	titleRule.Visible = titled

	--[[ Up from the nav row is whatever this page put above it. Everything else
	     about how a pad walks the page is the same on both, and layoutColumns'. ]]
	for _, entry in navEntries do
		entry.button.NextSelectionUp = if modes then firstModeButton else playButton
	end

	--[[ No relayout here on purpose: PLAY and the cards are laid out whether or
	     not they are showing, so only what is VISIBLE changes. That is also what
	     makes the swap read as one screen rather than two. ]]

	--[[ Selection has to move with the page for the same reason the buttons do:
	     a pad left pointing at a hidden entry eats every press. refreshVisibility
	     owns which button that is. ]]
	refreshVisibility()
	if state.playNow then
		MainMenuController:refreshPlayLine(inviteFrom)
	end
	-- At once, and not at its next look: on a phone the modes begin where it lies.
	if state.lastCall and modes then
		state.lastCall:step(1)
	end
end

-- ── lobby presentation ──────────────────────────────────────────────────────

--[[ Whether the round being counted down to is against other players and this one has not
     picked it. Then they are not in it, whatever else they did (GameModeConfig.AgainstPlayers). ]]
local function mustPick(): boolean
	return not lobby.inProgress
		and not lobby.awaitingChoice
		and GameModeConfig.AgainstPlayers[lobby.mode] == true
		and player:GetAttribute(PA.Picked) ~= lobby.mode
end

--[[ Whether the count is the others' and not this player's: that, or the last round sent
     them home, or they left it. ]]
local function isLeftOut(): boolean
	return mustPick() or (not state.committed and player:GetAttribute(PA.LeftMatch) == true)
end

local function setMessage(text: string)
	state.message = text
	state.messageUntil = if text == "" then 0 else os.clock() + MENU.MESSAGE_LIFETIME
	lobbyMessage.Text = string.upper(text)
end

--[[ The tag in the corner of a mode card: what would happen if you pressed it,
     or what already did. ]]
local function entryTag(entry: any): (string, Color3)
	if state.pending == entry.id or (state.searching and entry.id == MODES.EveryMan) then
		return "SEARCHING", COLOR.Accent
	end
	if lobby.mode ~= entry.id then
		-- The card's own line says it, but a phone's card has no room for that.
		if compactLayout and entry.id == MODES.Versus then
			return string.format("NEEDS %d PLAYERS", GameModeConfig.Versus.MinPlayersToStart), COLOR.TextDim
		elseif compactLayout and entry.id == MODES.EveryMan then
			return string.format("NEEDS %d PLAYERS", GameModeConfig.EveryMan.MinPlayersToStart), COLOR.TextDim
		end
		return "", COLOR.TextDim
	end
	if state.committed then
		return "YOU'RE IN", COLOR.Accent
	end
	if lobby.pickedBy ~= "" then
		return lobby.pickedBy .. " IS IN", COLOR.Accent
	end
	if lobby.inProgress then
		--[[ A Campaign round past its door is no promise of the next one: its team
		     goes home to the menu when it ends, so the tile says what is true. ]]
		return (if lobby.joinable and (not state.walkedOut or entry.id == MODES.Versus)
			then "JOIN IN PROGRESS"
			elseif lobby.mode == MODES.Campaign or lobby.mode == MODES.EveryMan then "IN PROGRESS"
			else "NEXT ROUND"),
			COLOR.TextSecondary
	end
	return "THIS SERVER", COLOR.TextDim
end

local function refreshEntries()
	for _, entry in modeEntries do
		-- The card draws it all: the Accent edge and the bar on this server's own mode too.
		state.cards:say(entry.card, entryTag(entry))
		state.cards:setCurrent(entry.card, lobby.mode == entry.id)
	end
end

--[[ The big number, and what it means. Three honest states: a lobby counting
     down, a round already running, and a lobby with nobody in it to start one.
     With no number to say there is none, and the line under it says why: a dash
     this big reads as a gray bar, and as something that did not load. ]]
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
	--[[ And how hard, once that is decided or while it is being played (UI/HardnessWord): CLASSIC · HARD. ]]
	lobbyMode.Text =
		require(script.Parent.HardnessWord).tonight(GameModeConfig.modeTitle(lobby.mode, true), lobby)
	-- Nobody in EVERY MAN FOR THEMSELVES is on a team of survivors.
	local who = if lobby.mode == MODES.EveryMan then "PLAYERS" else "SURVIVORS"
	-- A phone's poster has the pips to say what is being counted, and no room for the word.
	lobbyPlayers.Text = string.format("%d / %d", lobby.players, lobby.maxPlayers)
		.. (if compactLayout then "" else " " .. who)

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
		-- It has stages, and no waves to say.
		if lobby.mode == MODES.EveryMan then
			wave = 0
		end
		lobbyBig.Text = if wave > 0 then string.format("%d", wave) else ""
		lobbyBig.TextColor3 = COLOR.TextPrimary
		--[[ And a Campaign round says how far the team has got, for somebody
		     deciding whether to join it: its light towers until the last one is
		     lit, then THE FINALE (the escape is its end). A count of none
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
		--[[ The number itself is written by updateCountdown, which also owns the
		     colour: it is the only thing that knows how little time is left. It
		     says the same of the caption, on the second the number turns; the
		     server sends the lobby again every second, and this has to agree. ]]
		LobbyClock.setLeftOut(isLeftOut())
		lobbyCaption.Text = LobbyClock.words(state.countdownShown)
	elseif lobby.awaitingChoice then
		--[[ Nobody has picked, so there is no clock and the server is not waiting
		     on anyone to arrive — it is waiting on THIS player. Saying WAITING FOR
		     SURVIVORS here was a lie about whose turn it is, and it read as the
		     menu being stuck. ]]
		lobbyBig.Text = ""
		lobbyBig.TextColor3 = COLOR.TextDim
		lobbyCaption.Text = "CHOOSE A MODE TO START"
		state.countdownShown = -1
	else
		lobbyBig.Text = ""
		lobbyBig.TextColor3 = COLOR.TextDim
		lobbyCaption.Text = "WAITING FOR " .. who
		state.countdownShown = -1
	end

	--[[ The clock follows the player out of the menu and over the shop and the
	     loadout screen — see UI/LobbyClock. Being pulled into a round from
	     inside a shop with no warning is the bug that giving people time to
	     browse would otherwise create. ]]
	-- (Between two halves of Versus the server counts on, for the lobby it would be: the results say when the half begins.)
	LobbyClock.set(
		if lobby.inProgress or (state.results and state.halfTime) then 0 else lobby.endsAt,
		state.committed or lobby.canStart
	)
	refreshEntries()
	-- And PLAY, which says so when somebody else has picked.
	MainMenuController:refreshPlayLine(inviteFrom)
	-- The poster round those words: the map, the crew, and what it calls itself.
	callController("MenuTonight", "refresh")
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
	lobby.starring = if typeof(payload.starring) == "table" then payload.starring else {}
	lobby.maxPlayers = tonumber(payload.maxPlayers) or lobby.maxPlayers
	lobby.waveIndex = tonumber(payload.waveIndex) or 0
	lobby.canStart = payload.canStart == true
	lobby.awaitingChoice = payload.awaitingChoice == true
	lobby.inProgress = payload.inProgress == true
	lobby.joinable = payload.joinable ~= false
	-- Sent by username. STARRING, beside these, calls people by the other one.
	local by = Players:FindFirstChild(tostring(payload.pickedBy or ""))
	lobby.pickedBy = if by and by ~= player then string.upper(by.DisplayName) else ""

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

--[[ `everyman` is that mode's verdict, nil after any other: its rows stand in the order they
     finished in and say their place (UI/RivalsPoster). ]]
local function fillRows(scores: any, everyman: any?)
	hideRows()
	if typeof(scores) ~= "table" then
		return
	end

	-- What a row says with no survivor in the round behind it: in Versus that is the infected side.
	local bodiless = if Attributes.get(Workspace, GA.Mode, "") == MODES.Versus then "INFECTED" else "WATCHING"

	local places = require(script.Parent.RivalsPoster).rows(everyman)
	local order = {}
	-- Somebody who went before the end is on no scoreboard any more, but has their place.
	-- (In a copy: the badges are given out from the board as it was sent.)
	scores = if places then table.clone(scores) else scores
	for name, finished in places or {} do
		if scores[name] == nil then
			scores[name] = { kills = finished.kills }
		end
	end
	for name, record in scores do
		if typeof(name) == "string" then
			MainMenuStats.merge(name, record)
			local fate = ResultsReveal.fate(record)
			table.insert(order, {
				name = name,
				fate = if places and places[name] then places[name].word else fate or bodiless,
				place = if places and places[name] then places[name].place else math.huge,
				left = places ~= nil and places[name] ~= nil and places[name].left,
				alive = fate == "STANDING",
				kills = tonumber(MainMenuStats.text(name, "kills")) or -1,
			})
		end
	end

	--[[ Standing first, then by kills, then alphabetically. Sorting a scoreboard
	     by who survived puts the answer to "did we make it" in the same place
	     every time. ]]
	table.sort(order, function(a, b)
		if a.place ~= b.place then
			return a.place < b.place
		end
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

		-- The name everybody else on the screen knows them by. Somebody who has left keeps the one the round had.
		local who = Players:FindFirstChild(entry.name) :: Player?
		local shown = string.upper(if who then who.DisplayName else entry.name)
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

		-- Somebody who has left has no colour to ask for any more.
		local hud = Registry.find("HudController")
		row.stripe.Visible = who ~= nil and hud ~= nil
		if row.stripe.Visible then
			row.stripe.BackgroundColor3 = hud:getSurvivorColor(who)
		end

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

		row.status.Text = entry.fate
		row.status.TextColor3 = if entry.fate == "DOWN" or entry.fate == "DIED"
			then COLOR.Danger
			else COLOR.TextSecondary
		for _, cell in row.cells do
			cell.label.Text = MainMenuStats.text(entry.name, cell.key)
			cell.label.TextColor3 = if isLocal then COLOR.TextPrimary else COLOR.TextSecondary
			if cell.key == "revives" and places and places[entry.name] then
				cell.label.Text = tostring(places[entry.name].beaten)
			end
			if entry.left then
				cell.label.TextColor3 = COLOR.TextDim
			end
		end
		if entry.left then
			row.name.TextColor3 = COLOR.TextDim
			row.status.TextColor3 = COLOR.TextDim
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
	--[[ And where the server says that the round was survived on something else than MEDIUM, the
	     outcome says so too: SURVIVED ON HARD. The word it stands behind is kept, for the next
	     poster and for money that comes twice. ]]
	local hardnessWord = require(script.Parent.HardnessWord)
	local paid = if state.survived then hardnessWord.paid(payload) else nil
	local outcome, verdict = hardnessWord.outcome(state.outcome, paid), state.verdict
	if outcome ~= state.outcome and state.reveal and state.reveal:isCompact() then
		--[[ A phone's headline shares its line with Roblox's buttons and the clock's place, and twice as
		     long it would be half as large. There the line under it begins with it: SURVIVED, and
		     then ON HARD. ]]
		outcome, verdict = state.outcome, hardnessWord.outcome("", paid) .. ". " .. verdict
	end
	if state.outcome ~= "" and (resultOutcome.Text ~= outcome or resultVerdict.Text ~= verdict) then
		resultOutcome.Text = outcome
		resultVerdict.Text = verdict
		-- It is a longer word, and a phone's poster sets it as large as it has room for.
		if state.results and state.reveal then
			state.reveal:refit()
		end
	end
	if typeof(payload) ~= "table" then
		resultPayout.Text = ""
		resultPayoutLine.Text = ""
		state.nightPaid = ""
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

		     The phone poster's box is Small type in a third of the width; at
		     640x360 that is 281 px, and a line of 42 characters takes about
		     220 to 260 of it. So on a phone GoalBook gets 42 less the balance's
		     own share, and drops the estimate, then the roster count, to stay
		     inside it. A desktop gets GoalBook's own 38, with half the screen
		     to put it in. ]]
		local held = "BALANCE " .. EconomyConfig.format(balance)
		local book = Registry.find("GoalBook")
		if book and typeof(book.purchase) == "function" then
			local budget = nil
			if state.reveal and state.reveal:isCompact() then
				local phoneChars = 42
				budget = phoneChars - (utf8.len(held .. " · ") or 0)
			end
			local ok, goal = pcall(book.purchase, balance, budget)
			if ok and typeof(goal) == "string" and goal ~= "" then
				held ..= " · " .. goal
			end
		end
		local first = string.format(
			"%s FROM KILLS · %s FOR THE ROUND",
			EconomyConfig.format(kills),
			EconomyConfig.format(bonus)
		)
		--[[ What the night itself was worth, which is in the round's part. A phone's line has no room
		     for all three (phoneChars), and what the kills paid is the one said there all round. ]]
		local extra = hardnessWord.earned(paid)
		if extra ~= "" then
			first = (
				if state.reveal and state.reveal:isCompact()
					then EconomyConfig.format(bonus) .. " FOR THE ROUND"
					else first
			)
				.. " · "
				.. extra
		end
		state.nightPaid = extra
		resultPayoutLine.Text = first .. "\n" .. held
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
		if survived and not escaped then
			-- They watched the helicopter go; it did not get them out.
			resultVerdict.Text = if towers
				then string.format(copy.PosterVerdictWatched, lit, total)
				else copy.PosterVerdictWatchedNoTowers
		elseif survived and towers then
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
	-- EVERY MAN FOR THEMSELVES has its own words for all of it, and one winner.
	local everyman = if typeof(payload) == "table" then payload.everyman else nil
	local won = require(script.Parent.RivalsPoster).write(everyman, {
		outcome = resultOutcome,
		verdict = resultVerdict,
		wave = resultWave,
		header = resultsLayer:FindFirstChild("Header"),
		tracked = tracked,
		-- The table of a VERSUS half has the infected in it as well.
		sides = Attributes.get(Workspace, GA.Mode, "") == MODES.Versus,
	})
	resultTime.Text = string.format("TIME SURVIVED   %s", clockText(elapsed))
	-- And the infected of VERSUS theirs: a half the survivors lost is one they won.
	local side = require(script.Parent.SidePoster).write(payload, {
		outcome = resultOutcome,
		verdict = resultVerdict,
		time = resultTime,
	}, waveReached, waveCount, clockText(elapsed))
	-- For applyPayout, which says how hard it was behind it. Never between two halves, nor against others.
	state.outcome, state.verdict = resultOutcome.Text, resultVerdict.Text
	state.survived = survived and not everyman and side == nil

	--[[
		The payout, if it has arrived.

		RoundPayout and RoundEnded are two remotes fired a moment apart and there
		is no ordering guarantee between them, so this screen draws whichever it
		has and `onPayout` fills the gap if the money lands second. Left blank
		rather than showing a zero: a zero is a claim, and a blank is honest about
		not knowing yet.
	]]
	applyPayout(payoutShown)

	fillRows(payload and payload.scores, everyman)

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
		victory = if everyman then won elseif side ~= nil then side else survived,
		wipe = if side ~= nil then not side else not survived,
		extracted = extracted,
		halfTime = state.halfTime,
		-- No badges for a team where there is none.
		versus = everyman ~= nil or Attributes.get(Workspace, GA.Mode, "") == MODES.Versus,
		-- Now, while the record is still what it was before this round.
		best = require(script.Parent.BestLine).of(payload),
	})

	--[[ Where this poster goes when its clock runs out, and how long that
	     clock is: what the server will do, said in its own numbers. A wipe in
	     any mode, and a Campaign round won or lost, send the team home to the
	     main menu once the poster has had its time (GameModeConfig.resultsTime,
	     longer after a Campaign); a Classic or Versus win holds the lobby
	     for the vote and the next round, PostRoundDuration in all. Campaign
	     is read off the Workspace's mode, which the server sets as a round
	     starts and leaves alone until the next one, so it is still this
	     round's while the poster is up. Never between Versus halves, which
	     have a clock of their own. ]]
	state.returnHome = not state.halfTime
		and (not survived or Attributes.get(Workspace, GA.Mode, "") == MODES.Campaign)
	state.results = true
	state.open = false
	state.returnAt = os.clock()
		+ (
			if state.returnHome
				then GameModeConfig.resultsTime(Attributes.get(Workspace, GA.Mode, ""), not survived)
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
	-- Not while the lights come on and not beside the bulb's own: three changes in any second are the most there may be.
	if state.intro:isPlaying() or state.intro:level() < 0.8 then
		flicker.nextAt = math.max(flicker.nextAt, now + 1)
		flicker.endsAt = math.min(flicker.endsAt, now)
	end
	local resting = flicker:alphaAt(now)
	-- (Told a little ahead: the bulb may not start one in the very frame this does.)
	if now < flicker.endsAt or now > flicker.nextAt - 0.2 then
		callController("MenuBackdrop", "wait", 1.2)
	end
	local light, rule = state.intro:fixture(resting, now < flicker.endsAt)
	if state.lightShown ~= light then
		state.lightShown = light
		titleLight.TextTransparency = light
		--[[ And the halation with it, written here because nothing else
		     will: a UIStroke's Transparency is its own and does not follow
		     its text's (a stroke at 0 on text at 1 draws hollow letters), so
		     a glow left to itself would burn on through every flicker and
		     brown-out of a tube that had gone out. ]]
		if state.halo then
			state.halo.Transparency = 1 - (1 - light) * (1 - UITheme.Cinema.HalationTransparency)
		end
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
	     mode page would be showing a decision the player has just finished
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
	if state.lastCall then
		state.lastCall:hide()
	end
	state.feel:step(0, state.intro:level())
	updateFlicker(os.clock())
	--[[ And the frame round it, for the same reason: the intro has just
	     written frame 0 into the cinema's handle, the bars open for a cold
	     start and closed for a return, and the grain starts on a clean frame. ]]
	callController("MenuCinema", "reset")
	callController("MenuCinema", "step", 0, state.intro:level(), true, state.page, -1)
	-- And the poster's photograph, which the intro brings up last.
	callController("MenuTonight", "step", 0, state.intro:level())
	callController("MenuParty", "step", state.intro:level(), true)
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
		-- As in open(): the round that begins may be over before its first wave, and that one pays nothing.
		payoutShown = nil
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
	--[[ Whoever is typing a code or a loadout's name as the round starts loses the
	     box with its panel, and no verb answers while a box has the keyboard. ]]
	local typing = UserInputService:GetFocusedTextBox()
	if typing then
		typing:ReleaseFocus()
	end
	-- What SETTINGS had opened over itself. (Not the page at the ready gate, which is the round's own.)
	local brief: any = Registry.find("BriefController")
	if brief and brief:isHowTo() then
		callController("BriefController", "close")
	end
	callController("FeedbackPage", "close")
	callController("BouncerPage", "close")
	--[[ And the PLAY panel, and whatever the row at the foot has up. Left up,
	     they cover the round the menu has just made way for: LOADOUTS and four
	     others stayed over a player's own body while the controls under them
	     were live. ]]
	callController("PlayController", "close")
	for _, entry in navEntries do
		callController(entry.controller, "close")
	end
end

--[[ The mode page, opened from outside. PlayController's QUICK PLAY hands the
     player back here rather than reimplementing mode selection: this page
     already owns the pending state, the refusal messages and the countdown, and
     a second copy of any of them would be a second thing to keep in step. ]]
--[[
	The PLAY line, which is the only place an invitation is visible from outside
	the party panel, and the first place that says a friend has already picked.

	A party invite is same-server and expires when its host leaves or launches, so
	somebody who never opens PLAY would miss it entirely — and the person who sent
	it is standing next to them wondering why. Called by PlayController whenever
	the server describes the party; a one-line change to a label the menu already
	draws is the cheapest honest way to say "somebody is asking".

	After a lost round, and after any Campaign one, everybody is back in this menu
	and picks again on their own. A countdown was all that told one of two friends
	that the other had, and whoever sat it out was left behind. So the line says
	who, what, and what to press.

	On a phone there is no line under PLAY, and PLAY's own word carries both.

	Silently does nothing before the menu is built. It is driven by a remote, and
	a remote can land in the gap between a client connecting and this screen
	existing.
]]
function MainMenuController:refreshPlayLine(invitedBy: string?)
	inviteFrom = if typeof(invitedBy) == "string" then invitedBy else ""
	-- Searched for, not indexed: UI/MenuFeel hangs it on a face inside PLAY.
	local label = if playButton then playButton:FindFirstChild("Label", true) :: TextLabel? else nil
	if not label or not playLine then
		return
	end
	local invited = inviteFrom ~= ""
	--[[ Only for somebody who is not in it: see isLeftOut. Anybody else here goes into the
	     next round without pressing anything. ]]
	local friend = if isLeftOut() then lobby.pickedBy else ""
	-- Once PLAY is pressed the way to an invitation is PARTY, which is lit while somebody is asking.
	if state.heading then
		state.heading.invited(invited)
	end
	--[[ The colour goes through PLAY's MenuFeel handle, which writes every
	     colour on PLAY. Two writers for one line is how a hover would one day
	     paint over an invitation. ]]
	if state.playFeel then
		state.playFeel:setLineColor(
			if invited or friend ~= "" then COLOR.AccentBright else COLOR.TextSecondary
		)
	end
	local line = if invited
		then string.upper(inviteFrom) .. " INVITED YOU TO A PARTY"
		elseif friend ~= "" then string.format(
			"%s PICKED %s  ·  PLAY TO GO TOO",
			friend,
			GameModeConfig.modeTitle(lobby.mode, true)
		)
		else "CHOOSE A MODE AND FIND A ROUND"
	local word = if not compactLayout
		then "PLAY"
		elseif invited then "PLAY · INVITE"
		elseif friend ~= "" then "PLAY · " .. friend .. " IS IN"
		else "PLAY"
	-- One press and a round, for somebody who has never had one. After an invitation and a friend.
	if state.playNow then
		local now, under =
			state.playNow:words(invited or friend ~= "", state.committed or state.pending ~= "")
		word, line = now or word, under or line
		-- And the poster, where nobody has picked and it says what to press.
		if lobby.awaitingChoice and not (lobby.inProgress or lobby.canStart or state.committed) then
			-- (Not over the modes themselves: PLAY NOW is on the other page.)
			lobbyCaption.Text = if state.page == "Modes"
				then "CHOOSE A MODE TO START"
				else state.playNow:caption() or "CHOOSE A MODE TO START"
			lobbyMode.Text = GameModeConfig.modeTitle(self:tonightMode(), true)
		end
	end
	if playLine.Text == line and label.Text == word then
		return
	end
	playLine.Text = line
	label.Text = word
	-- New words, the same room: fitted again so a long name stays inside PLAY.
	if state.fitPlayLine then
		state.fitPlayLine()
	end
end

function MainMenuController:showModes()
	setPage("Modes")
end

function MainMenuController:isOpen(): boolean
	return state.open or state.results
end

--[[ For UI/TourController, which shows somebody new around. The page a player can press things
     on at this moment, "Root" or "Modes", or nil: with the lights still coming on, under the vote,
     the results or HOLD ON, and for somebody who is in the round. The second answer is whether
     they have picked a mode already and are only waiting. ]]
function MainMenuController:page(): (string?, boolean)
	if not state.open or state.teleporting or state.voteOpen or state.inRound or state.intro:isPlaying() then
		return nil, false
	end
	return state.page, state.committed or state.pending ~= ""
end

function MainMenuController:showRoot()
	if state.page ~= "Root" then
		setPage("Root", true)
	end
end

--[[ And one of this screen's own things by name: what of it to light, and the button on it a
     controller goes to. An entry of the row at the foot goes by its id. ]]
function MainMenuController:spot(name: string): ({ GuiObject }, GuiButton?)
	if name == "Play" then
		return { playButton }, playButton
	elseif name == "Back" then
		return { backButton }, backButton
	elseif name == "Modes" then
		local cards = {}
		for _, entry in modeEntries do
			table.insert(cards, entry.button)
		end
		return cards, cards[1]
	end
	for _, entry in modeEntries do
		if entry.id == name then
			return { entry.button }, entry.button
		end
	end
	for _, entry in navEntries do
		if entry.id == name then
			return { entry.button }, entry.button
		end
	end
	return {}, nil
end

--[[
	Tells the menu a map vote is up.

	It hides nothing on the menu — see refreshVisibility — but the menu still
	tracks it so gamepad focus can move to the vote's cards instead of staying
	on a mode button behind them, which would eat every D-pad press the vote
	wanted; and so the lobby clock's chip steps aside for the vote's own clock.
	LAST TEN reads it too, once a frame from updateCountdown: the card is pushed
	here as it shows and as it goes, its result's hold included, so it is current
	for every frame the menu draws.

	A card that comes up over a player who is already in the round is sent away
	again (yieldToRound's rule). It is an old one: a vote held while this client
	was still loading is delivered as its screen connects, and would cover them
	until its result had been held. Deferred, because this is called from the
	middle of the card showing itself.
]]
function MainMenuController:setVoteOpen(value: boolean, who: string?, quiet: boolean?)
	local name = who or "MapVoteController"
	state.votes[name] = if value == true then true else nil
	if name == "DifficultyPage" then
		state.voteQuiet = value == true and quiet == true
	end
	value = next(state.votes) ~= nil
	if state.voteOpen == value then
		return
	end
	state.voteOpen = value
	state.underVote = false
	refreshVisibility()
	if value then
		-- Well past the vote's own fade, the calm one included.
		local opened = os.clock()
		state.voteOpenedAt = opened
		task.delay(0.5, function()
			if state.voteOpen and state.voteOpenedAt == opened then
				state.underVote = true
				refreshVisibility()
			end
		end)
	end
	if value and inRound() then
		task.defer(callController, "MapVoteController", "dismiss")
		task.defer(callController, "DifficultyPage", "close")
	end
end

--[[ The workbench is a real place that is looked at past this screen (UI/GunsmithController). The menu is
     still open meanwhile, only not drawn, and is back in the frame it is told to be. ]]
function MainMenuController:setCovered(value: boolean)
	if state.covered ~= (value == true) then
		state.covered = value == true
		refreshVisibility()
	end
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
	Widgets.heard(AudioConfig.UI.MenuConfirm)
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

--[[ PLAY NOW, from PLAY itself and from Wally's first card (UI/TourController). False where PLAY is not that
     at this moment, and nothing is asked for. ]]
function MainMenuController:playNow(): boolean
	local mode = self:playsNow()
	if mode then
		requestMode(mode)
	end
	return mode ~= nil
end

-- The mode it would ask for, or nil.
function MainMenuController:playsNow(): string?
	return if state.playNow then state.playNow:mode(lobby) else nil
end

-- The mode the poster is about: the one PLAY NOW asks for, as long as nobody here has picked one.
function MainMenuController:tonightMode(): string
	local free = lobby.awaitingChoice and not (lobby.inProgress or lobby.canStart or state.committed)
	return (if free then self:playsNow() else nil) or lobby.mode
end

-- ── round state ─────────────────────────────────────────────────────────────

local function onRoundState(newState: string)
	if newState == state.roundState then
		return
	end
	state.roundState = newState
	state.walkedOut = state.walkedOut and newState == ROUND.InProgress

	if newState == ROUND.Starting or newState == ROUND.InProgress then
		MainMenuStats.reset()
		--[[ Not for a player the round is not for. Somebody who walked out is
		     not spawned, and closing their menu dropped them into the world with
		     no body and the HUD switched back on. A results poster still up for
		     them becomes the menu instead. Nor for somebody who arrived after the
		     round was spawned and has not picked a mode yet, whether it is
		     starting now or its first wave is: the menu is their only way into
		     it, and it used to vanish on them mid-choice. ]]
		if
			player:GetAttribute(PA.LeftMatch) == true
			or (not inRound() and (newState == ROUND.InProgress or player:GetAttribute(PA.LeftMatch) == nil))
		then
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
		--[[ Still in for whoever picked while the round before was ending: a
		     pick sets FL_LeftMatch to false, and being sent home sets it to
		     true. Their card went back to THIS SERVER for the last twenty
		     seconds of the count, so two friends could not tell which of them
		     was in. ]]
		if player:GetAttribute(PA.LeftMatch) ~= false then
			state.committed = false
		end
		-- The result screen owns the screen until it is done; a round that ended
		-- before this client connected has no result screen and gets the menu.
		if not state.results then
			MainMenuController:open()
		end
	end
end

-- ── the one frame loop ──────────────────────────────────────────────────────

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
			local urgent = whole <= MENU.COUNTDOWN_URGENT
			lobbyBig.Text = string.format("%d", whole)
			lobbyBig.TextColor3 = if urgent then COLOR.AccentBright else COLOR.TextPrimary
			-- The chip's own words for the same two halves of the wait.
			lobbyCaption.Text = LobbyClock.words(whole)
		end
	end
	-- Under HOLD ON the menu shows no clock, so there is none to count out loud.
	state.lastTen:step(
		dt,
		if state.teleporting or state.voteQuiet then -1 else whole,
		remaining,
		state.intro:isPlaying(),
		state.voteOpen
	)
	--[[ The same second again, for UI/MenuCinema's step: the subtitle line
	     under PLAY keeps out of LAST TEN's way, so it has to know. ]]
	return whole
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
	end
	--[[ No blur while the menu itself is up: the backdrop is opaque, so the
	     world behind it is not seen at all and blurring it is a full-screen
	     cost for nothing. It still eases the world back in as the menu goes
	     (the ramp down runs with the menu closed), and it still sits under
	     the results poster, which lets a little of the world through. ]]
	local blurOn = state.blur > MENU.BLUR_EPSILON and not state.open
	if blur.Enabled ~= blurOn then
		blur.Enabled = blurOn
	end

	local now = os.clock()
	--[[ ONE COUNTDOWN, in the header. A panel opening over the menu does not say
	     so, and it is the one thing that brings the chip back while the poster
	     is still up, so it is asked about here. Before the return: the chip can
	     be up with the menu shut. ]]
	if now >= state.chipCheckAt then
		state.chipCheckAt = now + MENU.CHIP_POLL
		LobbyClock.follow(
			state.open or state.teleporting or (state.results and state.reveal:isCompact()),
			state.voteOpen
		)
	end

	if not (state.open or state.results) then
		return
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
		local whole = updateCountdown(dt)
		--[[ THE COLD OPEN's frame, after the intro has written this frame's
		     numbers into its handle: the letterbox, the gate, the grain and the
		     subtitles (UI/MenuCinema), then tonight's poster (UI/MenuTonight) and
		     the mode cards, all stepped from this loop rather than ones of their
		     own. Not under a map vote or the HOLD ON card, whose opaque grounds
		     hide all of it (see refreshVisibility); the first step after they go
		     draws whatever the intro has written meanwhile. ]]
		if not (state.voteOpen or state.teleporting) then
			local level = state.intro:level()
			callController("MenuCinema", "step", dt, level, state.intro:isPlaying(), state.page, whole)
			callController("MenuTonight", "step", dt, level)
			callController("MenuParty", "step", level, state.intro:isPlaying())
			state.cards:step(dt, level)
			if state.lastCall then
				state.lastCall:step(dt)
			end
			if
				state.playNow
				and state.playNow:step(level, state.intro:isPlaying(), state.committed or state.pending ~= "")
			then
				MainMenuController:refreshPlayLine(inviteFrom)
			end
		end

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
			-- Right under the money, on a poster where everything else is the team's.
			if state.reveal:isTeam() and payoutShown then
				-- That poster has no second line under the money. On a phone the outcome alone says it.
				local night = if state.reveal:isShort() then "" else state.nightPaid
				resultReturn.Text = "YOURS · "
					.. (if night ~= "" then night .. " · " else "")
					.. resultReturn.Text
			end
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
	-- A film's credit, in the cold open's credit face (UITheme.Face).
	kicker.FontFace = UITheme.Face.Credit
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
	--[[ The halation: the soft orange bloom a lit tube throws round its own
	     letters on film. A stroke on the glyphs (Contextual), round-jointed so
	     it reads as a glow rather than an outline, and built dark: it is
	     updateFlicker's to light, with LIGHT, every time LIGHT changes. FADING
	     and LIGHT keep Font.Stencil, the brand. ]]
	local halo = Instance.new("UIStroke")
	halo.Name = "Halation"
	halo.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	halo.Color = COLOR.Accent
	halo.Thickness = UITheme.Cinema.HalationThickness
	halo.LineJoinMode = Enum.LineJoinMode.Round
	halo.Transparency = 1
	halo.Parent = titleLight
	state.halo = halo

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
	PLAY.

	Deliberately the only thing on the root page below the title: the whole point
	of the change is that a player who has just loaded in sees one obvious verb
	and a row of quiet options, rather than a fork they have no information to
	answer.

	It stands in the same column as the mode cards and in the band they fill, so
	the page swap is a change of content rather than a change of layout.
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

		A Frame with no Size set is 0x0. So this button was invisible, the modes
		were hidden behind it by setPage("Root"), and the main menu came up as a
		title and a nav row with nothing to press. buildModes sets a place and a
		size on its cards for exactly this reason.
	]]
	--[[ Hung from its centre, and layoutColumns places it the same way; the
	     rectangle is exactly where it always was. LIGHTS ON's focus spring and
	     press scale what it draws about that same middle, on a face inside it
	     (UI/MenuFeel), and never the button: a scaled button moves the
	     rectangle a click is tested against. ]]
	button.AnchorPoint = Vector2.new(0.5, 0.5)
	button.Position = UDim2.new(MENU.COLUMN_X + MENU.PLAY_WIDTH * 0.5, 0, 0.52, MENU.PLAY_HEIGHT * 0.5)
	button.Size = UDim2.new(MENU.PLAY_WIDTH, 0, 0, MENU.PLAY_HEIGHT)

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

	local label = Widgets.label(button, "Label", FONT.Display, MENU.PLAY_TEXT, COLOR.TextPrimary)
	-- The cold open's headline weight, the loudest word on the poster (UITheme.Face).
	label.FontFace = UITheme.Face.Headline
	--[[ Hung by its middle, at one place that suits a phone's button as well as
	     the tall one, because the place is for good: MenuFeel takes it as the
	     word's rest and slides it from there. ]]
	label.AnchorPoint = Vector2.new(0, 0.5)
	label.Position = UDim2.new(0, MENU.ENTRY_TEXT_INSET, MENU.PLAY_WORD_AT, LAYOUT.PanelPadding)
	label.Text = "PLAY"

	playLine = Widgets.label(button, "Line", FONT.Body, TEXT.Body, COLOR.TextSecondary)
	playLine.Position = UDim2.fromOffset(MENU.ENTRY_TEXT_INSET + 2, LAYOUT.PanelPadding)
	playLine.Text = "CHOOSE A MODE AND FIND A ROUND"
	playLine.TextTransparency = 0.35
	--[[
		The strapline never runs out of PLAY.

		PLAY is a third of the screen wide off a phone (MainMenuLayout.PLAY_WIDTH),
		and a party invite is somebody's name and five more words: a twenty
		letter name wants about 364 reference px at TEXT.Body, where a small 4:3
		window gives the line about 240. A label prints straight past its box,
		over PLAY's bracket and out into the picture.

		So the line is measured against the room layoutColumns gives it and
		steps down a size at a time until it fits, never under TEXT.Tiny; past
		that the end is cut with an ellipsis rather than printed over the
		bracket. Measured rather than left to TextScaled and a
		UITextSizeConstraint: the line sits under the menu's scale layer, and
		which pixels a constraint counts under a UIScale is the engine detail
		UI/KillRun's header will not trust, while a plain TextSize scales with
		the layer for certain. `room` is in reference px, and nil keeps the
		last one: refreshPlayLine changes the words, not the room.
	]]
	playLine.TextTruncate = Enum.TextTruncate.AtEnd
	local line = playLine
	local lineRoom = 0
	-- GetService here rather than at the top, for the budget: it is a cached lookup.
	local TextService = game:GetService("TextService")
	-- One line, as wide as it likes: GetTextSize wraps at the bound it is given.
	local bound = Vector2.new(9999, 200)
	-- `spread` is how much wider the label's face is than the one TextService can measure.
	local function step(text: TextLabel, font: Enum.Font, spread: number, most: number, least: number)
		local size = most
		while lineRoom > 0 and size > least do
			local ok, bounds = pcall(TextService.GetTextSize, TextService, text.Text, size, font, bound)
			if not ok or bounds.X * spread <= lineRoom then
				break
			end
			size -= 1
		end
		if text.TextSize ~= size then
			text.TextSize = size
		end
	end
	--[[ PLAY's own word goes by the same rule and the same room, for a phone, where
	     it is the one with a name in it. Oswald Bold is up to 11% wider than the
	     regular weight, as in UI/ModeCards. ]]
	state.fitPlayLine = function(room: number?)
		lineRoom = room or lineRoom
		step(line, FONT.Body, 1, TEXT.Body, TEXT.Tiny)
		step(
			label,
			FONT.Display,
			1.11,
			if compactLayout then MENU.PLAY_TEXT_COMPACT else MENU.PLAY_TEXT,
			TEXT.Large
		)
	end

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
		--[[ Activated is still the only way PLAY does anything, and what it does is
		     turn the page to the modes: the pull-chain is the release's look and
		     sound, and setPage has the page's. The ways in that are not a mode, a
		     party, a friend's code, a server picked by hand, are three buttons on
		     that page (see buildModes), so two presses is a round. ]]
		state.playFeel:release()
		-- And for somebody's first round it is one: see UI/PlayNow.
		if not MainMenuController:playNow() then
			setPage("Modes")
		end
	end)
	if require(Shared.Config.TourConfig).PlayNow then
		state.playNow = require(script.Parent.PlayNow).new(button, state.feel, state.fitPlayLine, function()
			setPage("Modes")
		end)
	end
end

--[[
	The mode page: the heading row, and a card for each mode under it.

	The row is BACK, the page's name, and the three ways into a round that are not
	a mode. PARTY, JOIN CODE and SERVERS open the PLAY panel on their own page
	(PlayController:openAt), which is where all three have always lived.

	The cards' buttons are made and pressed here, and so is the tag in each one's
	corner; everything else on a card is UI/ModeCards', drawn on a face inside the
	button. layoutColumns places all of it.
]]
local function buildModes()
	local row = Widgets.frame(menuLayer, "Heading", COLOR.Background, 1)
	-- A place and a size of its own before layoutColumns has run: see buildPlay.
	row.Position = UDim2.new(MENU.COLUMN_X, 0, 0.36, 0)
	row.Size = UDim2.new(MENU.ROW_WIDTH, 0, 0, MENU.BACK_HEIGHT)
	row.Visible = false

	--[[ One of the row's buttons. What is seen is the plate inside it, which can
	     be shorter than what is pressed: on a tablet the row is drawn as it is
	     on a desktop and a finger still gets the height it needs
	     (layoutColumns). With it comes the call that lights the button while
	     something is waiting behind it, which only PARTY has a use for. ]]
	local function headingButton(name: string, text: string, width: number, press: any): (TextButton, any)
		local button = Widgets.button(row, name)
		button.AnchorPoint = Vector2.new(0, 0.5)
		button.Position = UDim2.fromScale(0, 0.5)
		button.Size = UDim2.new(0, width, 1, 0)
		local plate = Widgets.frame(button, "Plate", COLOR.Panel, UITheme.ModeCard.HeadingFill)
		plate.AnchorPoint = Vector2.new(0, 0.5)
		plate.Position = UDim2.fromScale(0, 0.5)
		plate.Size = UDim2.fromScale(1, 1)
		local edge = Widgets.stroke(plate, COLOR.Border, 1)
		local label =
			Widgets.label(button, "Label", FONT.Heading, UITheme.ModeCard.HeadingSize, COLOR.TextSecondary)
		label.FontFace = UITheme.Face.Label
		label.Size = UDim2.fromScale(1, 1)
		label.TextXAlignment = Enum.TextXAlignment.Center
		label.Text = text
		local focused, waiting = false, false
		local function paint()
			edge.Color = if focused then COLOR.BorderBright elseif waiting then COLOR.Accent else COLOR.Border
			label.TextColor3 = if waiting
				then COLOR.AccentBright
				elseif focused then COLOR.TextPrimary
				else COLOR.TextSecondary
		end
		state.feel:track(button, function(on: boolean)
			focused = on
			paint()
		end)
		trove:connect(button.Activated, press)
		return button, function(on: boolean)
			waiting = on
			paint()
		end
	end
	local function opens(action: string): () -> ()
		return function()
			UiSound.play(AudioConfig.UI.MenuConfirm)
			callController("PlayController", "openAt", action)
		end
	end

	backButton = headingButton("Back", "‹  BACK", MENU.BACK_WIDTH, function()
		setPage("Root", true)
	end)
	local heading = Widgets.label(row, "Title", FONT.Body, UITheme.ModeCard.HeadingLabelSize, COLOR.TextDim)
	heading.FontFace = UITheme.Face.Credit
	heading.Position = UDim2.fromOffset(MENU.BACK_WIDTH + MENU.HEADING_GAP, 0)
	heading.Size = UDim2.new(0, MENU.HEADING_LABEL_WIDTH, 1, 0)
	heading.Text = tracked("SELECT A MODE")
	--[[ QUICK MATCH: other people, whatever they play. Lit, because for somebody who is
	     alone it is the shortest way to them. While it looks, the button calls it off
	     again. UI/QuickMatchController is all of it. ]]
	local quick, lightQuick = headingButton("Quick", "QUICK MATCH", MENU.QUICK_WIDTH, function()
		callController("QuickMatchController", "toggle")
	end)
	lightQuick(true)
	local party, invited = headingButton("Party", "PARTY", MENU.PARTY_WIDTH, opens("Create"))
	local join = headingButton("Join", "JOIN CODE", MENU.JOIN_WIDTH, opens("Join"))
	local servers = headingButton("Servers", "SERVERS", MENU.SERVERS_WIDTH, opens("Find"))
	state.heading = {
		row = row,
		backLabel = (backButton :: TextButton):FindFirstChild("Label"),
		label = heading,
		quick = quick,
		party = party,
		join = join,
		servers = servers,
		invited = invited,
	}

	state.cards = require(script.Parent.ModeCards).new(state.feel, heading)
	for index, definition in MODE_ENTRIES do
		local button = Widgets.button(menuLayer, definition.id)
		local share = MENU.ROW_WIDTH / #MODE_ENTRIES
		button.Position = UDim2.new(MENU.COLUMN_X + (index - 1) * share, 0, 0.42, 0)
		button.Size = UDim2.new(share, -MENU.ROW_GAP, 0, MENU.CARD_MAX_HEIGHT)
		if index == 1 then
			firstModeButton = button
		end

		local tag = Widgets.label(button, "Tag", FONT.Body, TEXT.Small, COLOR.TextDim)
		local card = state.cards:build(button, tag, definition, index)
		--[[ Lit by a mouse, a pad's selection or a finger that is down on it —
		     UI/MenuFeel's focus, which also plays the hover tick — so a pad
		     walking along the cards lights them exactly as a mouse does. ]]
		state.feel:track(button, function(focused: boolean)
			state.cards:focus(card, focused)
		end)
		trove:connect(button.Activated, function()
			requestMode(definition.id)
		end)
		table.insert(modeEntries, { id = definition.id, button = button, card = card })
	end
end

--[[
	The lobby: whose turn it is, how long there is, and who is here.

	The words and the clock are this file's; the poster they are printed on is
	UI/MenuTonight's, which takes the panel over at the end of this and from then
	on says where every line of it stands. The places set here are what a client
	without that module would show.
]]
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
	lobbyBig.Text = ""
	state.lastTen = LastTen.new({ number = lobbyBig, tape = tape })
	advance(TITLE_LINE, 0)

	lobbyCaption = Widgets.label(panel, "Caption", FONT.Body, TEXT.Small, COLOR.TextSecondary)
	lobbyCaption.Position = UDim2.fromOffset(0, y)
	lobbyCaption.Size = UDim2.new(1, 0, 0, TEXT.Body)
	lobbyCaption.TextXAlignment = Enum.TextXAlignment.Right
	advance(TEXT.Body)

	lobbyMode = Widgets.label(panel, "Mode", FONT.Heading, TEXT.Large, COLOR.TextSecondary)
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

	callController("MenuTonight", "attach", panel, {
		number = lobbyBig,
		caption = lobbyCaption,
		mode = lobbyMode,
		players = lobbyPlayers,
		map = lobbyMap,
		message = lobbyMessage,
		heading = heading,
		rule = rule,
		tape = tape,
	})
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

	Eight compact entries rather than eight more cards: these are not modes. A
	mode is a thing you commit to; these are places you visit first.

	INVENTORY has the place LOADOUTS had, and the kits are the first page of it.
	With InventoryConfig switched off the row says LOADOUTS again and opens them by
	themselves. GUNSMITH stands behind it, because what one does there is done to
	the guns one has just picked. CAREER's line is the one entry here that changes —
	it carries the level and the Scrip balance, so the number sits on the button
	that opens the screen explaining it rather than in a fifth corner of the menu.
]]
local NAV_ENTRIES = {
	--[[ The line said SPECIALS until that tab became PASSES. A nav row that
	     advertises a tab which no longer exists is the cheapest kind of lie an
	     interface tells, and the hardest to notice from inside. ]]
	{ id = "Shop", title = "SHOP", line = "GUNS  MELEE  PASSES", controller = "ShopController" },
	if require(Shared.Config.InventoryConfig).Enabled
		then {
			id = "Inventory",
			title = "INVENTORY",
			line = "GUNS  CARDS  BADGES",
			controller = "InventoryController",
		}
		else {
			id = "Loadouts",
			title = "LOADOUTS",
			line = "THREE KITS  ONE ACTIVE",
			controller = "LoadoutController",
		},
	{ id = "Gunsmith", title = "GUNSMITH", line = "PARTS  PAINT  CHARMS", controller = "GunsmithController" },
	{
		id = "Abilities",
		title = "ABILITIES",
		line = "UNLOCK  EQUIP  TWO SLOTS",
		controller = "AbilityPanelController",
	},
	{ id = "Career", title = "CAREER", line = "LEVEL  ORDERS  PASS", controller = "CareerController" },
	--[[ RANKS rather than LEADERBOARD, and the short word is doing real work:
	     NAV_WIDTH is solved from the entry count, so an eighth entry narrows all
	     eight, and the longest title in the row is the one that decides whether
	     any of them fit. ]]
	{
		id = "Ranks",
		title = "RANKS",
		line = "GLOBAL  ALL-TIME  TOP 100",
		controller = "LeaderboardController",
	},
	--[[ THE STREET has the place of CODES while a season is on (Shared/Config/SeasonConfig): a ninth word would make
	     all of them too small on a phone. Codes are typed in from there and from SETTINGS then. ]]
	if require(Shared.Config.SeasonConfig).isOn(Workspace:GetServerTimeNow())
		then {
			id = "Season",
			title = "THE STREET",
			line = "30  LAMPS  30  GIFTS",
			controller = "SeasonController",
		}
		else {
			id = "Codes",
			title = "CODES",
			line = "REDEEM  WHILE  THEY  LAST",
			controller = "CodesController",
		},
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
		--[[ A hairline in the middle of the gap before every cell but the
		     first, as tall as the cell's type: the row reads as a strip of
		     credits rather than seven words floating apart. On the row, not
		     the cell, so a press never moves it. Built clear; UI/MenuIntro
		     brings it up to MENU.NAV_SEPARATOR with the row, and layoutColumns
		     sizes it to the type that is showing. ]]
		local separator = nil
		if index > 1 then
			separator = Widgets.frame(row, "Separator", COLOR.Border, 1)
			separator.AnchorPoint = Vector2.new(0.5, 0)
			separator.Position =
				UDim2.new((index - 1) * (NAV_WIDTH + MENU.NAV_GAP) - MENU.NAV_GAP * 0.5, 0, 0, 2)
			separator.Size = UDim2.fromOffset(1, TEXT.Large + 2 + TEXT.Body - 4)
		end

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
		-- The cold open's label weight, a step under PLAY's (UITheme.Face).
		label.FontFace = UITheme.Face.Label
		label.Size = UDim2.new(1, 0, 0, TEXT.Large + 2)
		-- Centred between the hairlines, over the underline that grows from the same middle.
		label.TextXAlignment = Enum.TextXAlignment.Center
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
		line.TextXAlignment = Enum.TextXAlignment.Center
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

		--[[ CAREER's pip: a small Accent square off the word's top-right
		     corner, shown only on a phone, where the sub-line that says DAILY
		     READY, TIER READY or NEW TITLE is hidden (refreshCareerLine owns
		     it) and the word stands in the middle of its cell (layoutColumns).
		     Made before MenuFeel takes the cell over, so it rides the cell's
		     face with the rest of what the cell draws. ]]
		local pip, word = nil, 0
		if definition.id == "Career" or definition.id == "Inventory" or definition.id == "Season" then
			pip = Widgets.frame(holder, "Pip", COLOR.Accent, 0)
			local TextService = game:GetService("TextService")
			local ok, bounds = pcall(
				TextService.GetTextSize,
				TextService,
				definition.title,
				TEXT.Large,
				FONT.Heading,
				Vector2.new(9999, 100)
			)
			-- The label's own weight sets it a little wider than the one measured.
			word = if ok then bounds.X * 1.04 else TEXT.Large * 2
			pip.Size = UDim2.fromOffset(MENU.CAREER_PIP, MENU.CAREER_PIP)
			pip.Visible = false
			--[[ INVENTORY's is the same square and says that something new is in there which has
			     not been looked at, on every screen: its line has no words for that. ]]
			local inventory = if definition.id == "Inventory"
				then Registry.find("InventoryController")
				else nil
			if inventory then
				local mine = pip
				trove:add(inventory.changed:connect(function()
					mine.Visible = inventory:hasNews()
				end))
			end
			-- THE STREET's: a gift hangs there. Its line says how many, or which lamp one is at.
			local street = if definition.id == "Season" then Registry.find("SeasonController") else nil
			if street then
				local mine = pip
				trove:add(street.changed:connect(function()
					mine.Visible = street:hasNews()
					line.Text = street:line()
				end))
			end
		elseif definition.id == "Gunsmith" then
			--[[ And GUNSMITH's: a gun has reached a level and something on the bench is
			     there that was not before. Gone once it has been looked at there. ]]
			local flag = require(script.Parent.Gunsmith.Paper).flag(holder)
			flag.Position = UDim2.new(1, -20, 0, -9)
			flag.Visible = false
			local smith = Registry.find("SmithStore")
			if smith then
				trove:add(smith.changed:connect(function()
					flag.Visible = smith:hasNews()
				end))
			end
		end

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
			-- The panel it opens, so that close can take it down.
			controller = definition.controller,
			-- nil on the first cell, and on every cell but CAREER and INVENTORY.
			separator = separator,
			pip = pip,
			word = word,
		})

		--[[ Reachable without a cursor: PLAY takes selection when the menu opens,
		     and this row is what a pad walks down to from it, or from the cards.
		     Widgets.button has already styled it; only whether it is a legal
		     landing spot is this screen's to say. ]]
		holder.Selectable = not definition.soon

		if not definition.soon then
			-- Its page is built as the word is reached for, by whatever reaches: before the press is over (UI/Later).
			for _, reached in { holder.MouseEnter, holder.MouseButton1Down, holder.SelectionGained } do
				trove:connect(reached, function()
					require(script.Parent.Later).ready(definition.controller)
				end)
			end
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
	--[[ The phone's pip first, before anything below can return: on a phone
	     the sub-line is hidden, so the dot is the only thing that says
	     something is waiting there, a daily reward, a pass tier, a new title
	     or mark (ProgressionController:marker, the same answer the sub-line's
	     words come from). Hidden off a phone, where the sub-line says it, and
	     while progression has not synced. ]]
	if career then
		local gotMarker, marker = pcall(career.marker, career)
		for _, entry in navEntries do
			if entry.pip then
				--[[ The word grows to MaxTextSize, which is in REAL px whatever layer it
				     is in: at a phone's three quarters it is a third wider than it
				     measures, and the dot stood on its last letter. ]]
				entry.pip.Position = UDim2.new(
					0.5,
					math.ceil(entry.word / 2 / layers[1].scale.Scale) + 5,
					-- Off a phone the word has a line under it, and stands at the top of the cell.
					if compactLayout then 0.5 else 0,
					if compactLayout then -MENU.CAREER_PIP * 1.5 else 1
				)
				if entry.id == "Career" then
					entry.pip.Visible = compactLayout and gotMarker and marker ~= nil
				end
			end
		end
	end
	if not career or typeof(career.summaryLine) ~= "function" then
		return
	end
	--[[ The string is built over there rather than here, so this file needs no
	     require of its own (its top-level locals are a budget, see the header)
	     and the currency's name and symbol stay in the one config that owns
	     them. ]]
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
	-- The ground is the root's, out to the glass; the words keep to the safe area.
	teleportLayer = newLayer(require(script.Parent.SafeArea).inner(gui, "Safe", teleportRoot))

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

	-- And one thing to read while it does, another each time.
	local tip = Widgets.label(teleportLayer, "Tip", FONT.Body, TEXT.Body, COLOR.TextPrimary)
	tip.AnchorPoint = Vector2.new(0.5, 0)
	tip.Position = UDim2.new(0.5, 0, 0.5, LAYOUT.PanelPadding * 6 + TEXT.Large)
	tip.Size = UDim2.new(0.8, 0, 0, TEXT.Body * 2 + 8)
	tip.TextXAlignment = Enum.TextXAlignment.Center
	tip.TextYAlignment = Enum.TextYAlignment.Top
	tip.TextWrapped = true
	tip.RichText = true
	tip.ZIndex = 4
	trove:connect(teleportRoot:GetPropertyChangedSignal("Visible"), function()
		if teleportRoot.Visible then
			tip.Text = require(script.Parent.TipLine).forTheWay()
		end
	end)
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

	--[[ Which survivor they were: the stripe off their panel, in the margin beside
	     the row. The name's own colour is the pass's. ]]
	local stripe = Widgets.frame(frame, "Stripe", COLOR.Border)
	stripe.Position = UDim2.fromOffset(-LAYOUT.PanelPadding, 4)
	stripe.Size = UDim2.new(0, LAYOUT.BorderThickness * 2, 1, -8)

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
	return {
		frame = frame,
		name = name,
		status = status,
		cells = cells,
		rule = rule,
		stripe = stripe,
		rank = rank,
		who = nil,
	}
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
	--[[ The poster's ground and its light reach the glass, and so does the
	     confetti below; every word and button keeps to the safe area. ]]
	resultsLayer = newLayer(require(script.Parent.SafeArea).inner(gui, "Safe", resultsRoot))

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
	-- Over the words round them, a corner of which reaches in on a phone: a finger is given to what is on top.
	again.ZIndex = 3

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
	continue.ZIndex = 3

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

	So below MENU.COMPACT_HEIGHT the poster becomes a phone menu:
	  * the title drops from TEXT.Title to TEXT.Display — 84 to 54, which is the
	    difference between two lines taking 180 pixels and taking 120;
	  * PLAY is half as tall and loses its strapline, the nav row its sub-lines,
	    and the subtitle line under PLAY is gone;
	  * on the mode page the title goes altogether, and the heading row and the
	    cards have the room it stood in: a card is a thing to press with a thumb,
	    and under the title there is a third of one;
	  * tonight's poster keeps its picture, its name, the crew and the clock
	    (UI/MenuTonight).

	Everything is measured rather than guessed, down from the title's real bottom
	and up from the nav row's real top, and scripts/campaign_lobby.py runs the
	same statements over every height and shape of screen.
]]
local TITLE_LINE_COMPACT = TEXT.Display + 6

local function layoutColumns(referenceHeight: number, referenceWidth: number)
	if not titleKicker or not navRow then
		return
	end
	local compact = referenceHeight < MENU.COMPACT_HEIGHT
	if compactLayout ~= compact then
		compactLayout = compact
		-- PLAY's word carries a name on a phone, and the head count is two numbers there.
		refreshLobby()
	end
	local titleSize = if compact then TEXT.Display else TEXT.Title
	local titleLine = if compact then TITLE_LINE_COMPACT else TITLE_LINE
	local top = referenceHeight * 0.13
	--[[ Where Roblox's own chrome ends (UI/SafeArea), and how tall the
	     letterbox's top bar is on this screen (UITheme.Cinema): 115 at 900,
	     60 at 480. Required here rather than at the top, for the budget. ]]
	local inset = require(script.Parent.SafeArea).read()
	local topBar = referenceHeight * UITheme.Cinema.TopBarFrac - UITheme.Cinema.TopBarLess

	--[[ The kicker is a film's credit now, centred in the top bar on the
	     title's column, and kept clear of Roblox's buttons on the left and of
	     a television's title-safe margin. Hidden on a phone, where the bar is
	     60 tall and the line sat under those buttons. ]]
	titleKicker.Position = UDim2.fromOffset(
		math.max(MENU.COLUMN_X * referenceWidth, inset.left + 16, inset.titleSafeX),
		math.max((topBar - TEXT.Body) * 0.5, inset.titleSafeY)
	)
	titleKicker.Visible = not compact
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
	-- The same expression as setPage's: a phone's mode page has no title.
	local titled = not (compactLayout and state.page == "Modes")
	titleFading.Visible = titled
	titleLight.Visible = titled
	titleRule.Visible = titled

	--[[ The nav row is anchored to the bottom and does not move; everything else
	     is fitted into the band between the title and it. PLAY is centred in
	     that band, one gap short of the real room so it can never land exactly
	     on the nav row's top edge: two blocks touching read as one block. ]]
	local navTop = referenceHeight - LAYOUT.ScreenMargin * 2 - MENU.NAV_HEIGHT - LAYOUT.PanelPadding * 2
	local bandTop = titleBottom + LAYOUT.ScreenMargin
	local room = navTop - bandTop - LAYOUT.ElementGap
	local playHeight = if compact then MENU.PLAY_HEIGHT_COMPACT else MENU.PLAY_HEIGHT
	local playTop = bandTop + math.max((room - playHeight) * 0.5, 0)
	if playButton then
		local playWidth = if compact then MENU.PLAY_WIDTH_COMPACT else MENU.PLAY_WIDTH
		-- By its centre: see buildPlay. Same rectangle as a top-left placement.
		playButton.Position = UDim2.new(MENU.COLUMN_X + playWidth * 0.5, 0, 0, playTop + playHeight * 0.5)
		playButton.Size = UDim2.new(playWidth, 0, 0, playHeight)
		-- On the face MenuFeel gives PLAY, as in refreshPlayLine.
		local label = playButton:FindFirstChild("Label", true) :: TextLabel?
		if label then
			label.TextSize = if compact then MENU.PLAY_TEXT_COMPACT else MENU.PLAY_TEXT
			label.Size = UDim2.new(1, -MENU.ENTRY_TEXT_INSET, 0, label.TextSize + 6)
		end
		if playLine then
			--[[ The strapline goes on a phone: in a 64-pixel button it is a second
			     line of type sitting on the first. ]]
			playLine.Visible = not compact
			playLine.Position =
				UDim2.fromOffset(MENU.ENTRY_TEXT_INSET + 2, LAYOUT.PanelPadding + TEXT.Title + 8)
			--[[ Stopping ENTRY_TEXT_INSET short of PLAY's right edge, about the
			     margin it starts with on the left, so the line and its ellipsis
			     stay clear of the bracket, whose upright in the bottom-right
			     corner (24 tall) runs down beside the line. Then fitted to that
			     room: see buildPlay. ]]
			playLine.Size = UDim2.new(1, -MENU.ENTRY_TEXT_INSET * 2 - 2, 0, TEXT.Body + 4)
			if state.fitPlayLine then
				state.fitPlayLine(playWidth * referenceWidth - MENU.ENTRY_TEXT_INSET * 2 - 2)
			end
		end
	end

	--[[ TELL SPACECASE201, a strip of tape on the free ground between PLAY and the row of names, over the subtitle's
	     line where there is one (UI/FeedbackController, which draws none where it does not fit). ]]
	callController(
		"FeedbackController",
		"placeStrip",
		navRow.Parent,
		MENU.COLUMN_X * referenceWidth,
		playTop + playHeight + LAYOUT.ElementGap,
		navTop - (if compact then LAYOUT.ElementGap else UITheme.Cinema.SubtitleLift + TEXT.Body)
	)

	--[[
		THE MODE PAGE: the heading row at the top of the same band, and the cards
		under it, side by side down to one gap above the nav row.

		On a phone the band under the title is about 116 reference pixels, which
		is a heading row and half a card, so there the page starts where the
		title did (setPage hides it), and never higher than Roblox's own buttons
		end. scripts/campaign_lobby.py reads the seven statements below and holds
		them to its model of every screen: the cards under the heading, over the
		nav row's rule, short of the poster, and nowhere too small to press.
	]]
	local count = math.max(#modeEntries, 1)
	-- Side by side, or four of them two over two where they would be too narrow to read.
	local slim = (MENU.ROW_WIDTH * referenceWidth) / count - MENU.ROW_GAP < MENU.CARD_LEAST_WIDTH
	local across = if count > 3 and slim then 2 else count
	local down = math.ceil(count / across)
	local backHeight = if compact then MENU.BACK_HEIGHT_COMPACT else MENU.BACK_HEIGHT
	local headingTop = if compact then math.max(top, inset.top + 4) else bandTop
	local rowTop = headingTop + backHeight + MENU.HEADING_GAP
	local rowBottom = navTop - LAYOUT.ElementGap
	local cardGap = if compact then MENU.ROW_GAP_COMPACT * referenceWidth else MENU.ROW_GAP
	local cardWidth =
		math.min((MENU.ROW_WIDTH * referenceWidth - (across - 1) * cardGap) / across, MENU.CARD_MAX_WIDTH)
	local rowGap = math.min(cardGap, MENU.HEADING_GAP)
	local cardHeight = math.min((rowBottom - rowTop - (down - 1) * rowGap) / down, MENU.CARD_MAX_HEIGHT)
	for index, entry in modeEntries do
		entry.button.Position = UDim2.fromOffset(
			MENU.COLUMN_X * referenceWidth + (index - 1) % across * (cardWidth + cardGap),
			rowTop + (index - 1) // across * (cardHeight + rowGap)
		)
		entry.button.Size = UDim2.fromOffset(cardWidth, cardHeight)
		state.cards:layout(entry.card, cardWidth, cardHeight, compact)
	end

	--[[ The heading row is as wide as the cards under it, with BACK at its left and
	     the four buttons at its right, and it is fitted by giving things up in
	     turn: the page's name; then width off the buttons, JOIN CODE down to
	     CODE and QUICK MATCH to QUICK; then BACK's own word; then SERVERS, which
	     PARTY and JOIN CODE open the way to as well. In a window too narrow even
	     for that the buttons go, because a row of modes with a way back is still a
	     menu. QUICK MATCH is not for somebody with a party, who has their people. ]]
	local heading = state.heading
	local rowWidth = across * cardWidth + (across - 1) * cardGap
	local alone = state.company ~= true
	local wide = MENU.PARTY_WIDTH
		+ MENU.JOIN_WIDTH
		+ MENU.SERVERS_WIDTH
		+ 2 * MENU.HEADING_BUTTON_GAP
		+ (if alone then MENU.QUICK_WIDTH + MENU.HEADING_BUTTON_GAP else 0)
	local least = MENU.PARTY_WIDTH_SHORT
		+ MENU.JOIN_WIDTH_SHORT
		+ MENU.HEADING_BUTTON_GAP_SHORT
		+ (if alone then MENU.QUICK_WIDTH_SHORT + MENU.HEADING_BUTTON_GAP_SHORT else 0)
	local all = least + MENU.SERVERS_WIDTH_SHORT + MENU.HEADING_BUTTON_GAP_SHORT
	local listed = MENU.BACK_WIDTH_TINY + MENU.HEADING_BUTTON_GAP + all <= rowWidth
	local narrow = if listed then all else least
	local full = MENU.BACK_WIDTH + MENU.HEADING_GAP + wide <= rowWidth
	local tiny = MENU.BACK_WIDTH + MENU.HEADING_GAP + narrow > rowWidth
	local offered = MENU.BACK_WIDTH_TINY + MENU.HEADING_BUTTON_GAP + narrow <= rowWidth
	--[[ What a finger presses, where there is one: the plates stay as tall as the
	     row, and the room over and under it is spare. ]]
	local pressHeight = if UserInputService.TouchEnabled
		then math.max(backHeight, MENU.ENTRY_TAP_MIN)
		else backHeight
	heading.row.Position = UDim2.fromOffset(MENU.COLUMN_X * referenceWidth, headingTop)
	heading.row.Size = UDim2.fromOffset(rowWidth, backHeight)
	heading.label.Visible = MENU.BACK_WIDTH + 2 * MENU.HEADING_GAP + MENU.HEADING_LABEL_WIDTH + wide
		<= rowWidth
	heading.backLabel.Text = if tiny then "‹" else "‹  BACK"
	local join = heading.join:FindFirstChild("Label") :: TextLabel?
	if join then
		join.Text = if full then "JOIN CODE" else "CODE"
	end
	local quick = heading.quick:FindFirstChild("Label") :: TextLabel?
	if quick then
		quick.Text = if state.searching then "CANCEL" elseif full then "QUICK MATCH" else "QUICK"
	end
	local buttonGap = if full then MENU.HEADING_BUTTON_GAP else MENU.HEADING_BUTTON_GAP_SHORT
	local function place(button: any, left: number, width: number, shown: boolean): number
		button.Position = UDim2.new(0, left, 0.5, 0)
		button.Size = UDim2.fromOffset(width, pressHeight)
		button.Visible = shown
		local plate = button:FindFirstChild("Plate")
		if plate then
			plate.Size = UDim2.new(1, 0, 0, backHeight)
		end
		return left + width + buttonGap
	end
	place(backButton, 0, if tiny then MENU.BACK_WIDTH_TINY else MENU.BACK_WIDTH, true)
	local x = rowWidth - (if full then wide else narrow)
	if alone then
		x = place(heading.quick, x, if full then MENU.QUICK_WIDTH else MENU.QUICK_WIDTH_SHORT, offered)
	end
	heading.quick.Visible = alone and offered
	x = place(heading.party, x, if full then MENU.PARTY_WIDTH else MENU.PARTY_WIDTH_SHORT, offered)
	x = place(heading.join, x, if full then MENU.JOIN_WIDTH else MENU.JOIN_WIDTH_SHORT, offered)
	place(
		heading.servers,
		x,
		if full then MENU.SERVERS_WIDTH else MENU.SERVERS_WIDTH_SHORT,
		offered and (full or listed)
	)

	--[[ How a pad walks this page: along the heading row, down from any of it to
	     the first card, along the cards, up from any of them to BACK, and down to
	     the nav cell under the card it is on. Two over two, up and down go through
	     the other row first. Written out because the engine's
	     own guess goes by distance, and from a tall card the nearest thing up is
	     whichever button happens to be over its middle. Up from the nav row
	     changes with the page, so setPage has it. ]]
	local walk = { backButton }
	for _, button in { heading.quick, heading.party, heading.join, heading.servers } do
		if button.Visible then
			table.insert(walk, button)
		end
	end
	for index, button in walk do
		button.NextSelectionLeft = walk[index - 1]
		button.NextSelectionRight = walk[index + 1] or (if index == 1 then firstModeButton else nil)
		button.NextSelectionDown = firstModeButton
	end
	for index, entry in modeEntries do
		local before, after = modeEntries[index - 1], modeEntries[index + 1]
		entry.button.NextSelectionLeft = if before then before.button else nil
		entry.button.NextSelectionRight = if after then after.button else nil
		local over, below = modeEntries[index - across], modeEntries[index + across]
		entry.button.NextSelectionUp = if over then over.button else backButton
		-- The card's middle, as a share of the nav row's width, and the cell nearest it.
		local middle = ((index - 1) % across * (cardWidth + cardGap) + cardWidth * 0.5)
			/ ((1 - MENU.COLUMN_X * 2) * referenceWidth)
		local cell = math.floor((middle - NAV_WIDTH * 0.5) / (NAV_WIDTH + MENU.NAV_GAP) + 0.5) + 1
		local under = navEntries[math.clamp(cell, 1, #navEntries)]
		entry.button.NextSelectionDown = if below then below.button elseif under then under.button else nil
	end

	--[[ The nav row narrows with the screen: a cell on the smallest phone is about
	     90 reference pixels wide. Its label keeps its size there (buildNav has it
	     step down if it ever does not fit), because a phone draws every size at
	     three quarters and these are the words a thumb is looking for. The
	     sub-line goes: two lines of type in a cell that small is one too many.
	     That leaves one word in a cell two lines tall, and it stands in the
	     middle of it, `drop` lower than it would. ]]
	local typed = TEXT.Large + 2 + (if compact then 0 else TEXT.Body)
	local drop = if compact then (MENU.NAV_HEIGHT - typed) * 0.5 else 0
	for _, entry in navEntries do
		entry.line.Visible = not compact
		--[[ Moved by its box, which it is centred in: the label's own Position is
		     UI/MenuFeel's, which lifts it from there on focus. ]]
		entry.label.Size = UDim2.new(1, 0, 0, TEXT.Large + 2 + 2 * drop)
		--[[ The focus underline sits two pixels under the last line of type
		     showing: the sub-line on a desktop, the title alone on a phone,
		     where the sub-line has gone and an underline at the foot of the
		     cell would belong to nothing. ]]
		entry.underline.Position = UDim2.new(0.5, 0, 0, drop + typed + 2)
		--[[ The hairline before the cell spans the same type, two short at each
		     end; on a phone, most of the cell, so that seven short words still
		     read as seven places to press. ]]
		if entry.separator then
			local short = if compact then 6 else 2
			local across = entry.separator.Position.X
			entry.separator.Position = UDim2.new(across.Scale, across.Offset, 0, short)
			entry.separator.Size = UDim2.fromOffset(1, typed + 2 * (drop - short))
		end
	end

	--[[ THE COLD OPEN's frame (UI/MenuCinema): the letterbox's top bar, and
	     navTop, where the bottom bar's top edge rests, so the bars fill the two
	     margins this layout has just left. The gate goes on a phone. ]]
	callController("MenuCinema", "layout", referenceHeight, referenceWidth, topBar, navTop, compact)

	--[[ The nameplate, top right (UI/MenuNameplate): its own module, laid out
	     from here because this is where the menu learns how tall it is. One
	     row below UITheme.Nameplate.CompactBelow, and that row is centred in
	     the top bar, clear of tonight's poster under it. ]]
	callController("MenuNameplate", "layout", referenceHeight, topBar)
	-- And the strip about Beta in the room that leaves in the bar (UI/LastCall).
	if state.lastCall then
		local nameplate = Registry.find("MenuNameplate")
		state.lastCall:layout(
			referenceWidth,
			topBar,
			if nameplate then nameplate:left(referenceWidth) else (1 - MENU.COLUMN_X) * referenceWidth,
			-- FADING's letters begin about a quarter down their line.
			top
				+ TEXT.Body
				+ LAYOUT.ElementGap
				+ titleLine * 0.25,
			inset,
			not compact
		)
	end

	--[[ Tonight's poster (UI/MenuTonight), in the band between the letterbox's two
	     bars; and between PLAY's column and the poster's left edge the subtitle
	     line (UI/MenuCinema), its middle SubtitleLift above the nav row. Not on a
	     phone, and not in a window so short that PLAY leaves it no air. ]]
	callController("MenuTonight", "layout", referenceHeight, referenceWidth, topBar, navTop, compact)
	local tonight = Registry.find("MenuTonight")
	local sheetLeft = if tonight then tonight:getLeft() else (1 - MENU.COLUMN_X) * referenceWidth
	-- And PLAY NOW, with ALL MODES where there is room for it (UI/PlayNow).
	if state.playNow then
		state.playNow:layout(
			MENU.COLUMN_X * referenceWidth,
			playTop,
			(if compact then MENU.PLAY_WIDTH_COMPACT else MENU.PLAY_WIDTH) * referenceWidth,
			playHeight,
			compact,
			sheetLeft,
			navTop
		)
	end
	-- The party's row, in the room that is left between the title's line and PLAY.
	callController(
		"MenuParty",
		"layout",
		MENU.COLUMN_X * referenceWidth,
		(if compact then MENU.PLAY_WIDTH_COMPACT else MENU.PLAY_WIDTH) * referenceWidth,
		sheetLeft - UITheme.Cinema.SubtitleGap - MENU.COLUMN_X * referenceWidth,
		titleBottom,
		playTop,
		compact
	)
	callController(
		"MenuCinema",
		"placeSubtitle",
		MENU.COLUMN_X * referenceWidth,
		navTop - UITheme.Cinema.SubtitleLift - 12,
		sheetLeft - UITheme.Cinema.SubtitleGap - MENU.COLUMN_X * referenceWidth,
		24,
		not compact and navTop - (playTop + playHeight) >= UITheme.Cinema.SubtitleRoom
	)

	--[[ The results poster has a phone layout of its own now, on the same
	     COMPACT_HEIGHT line. It used to have none: at 520 reference pixels the
	     WAVE line printed over the verdict and the third row of names ran under
	     PLAY AGAIN. See UI/ResultsReveal. ]]
	if state.reveal then
		local wasCompact = state.reveal:isCompact()
		state.reveal:layout(referenceHeight, referenceWidth)
		if state.results and wasCompact ~= state.reveal:isCompact() then
			-- Turned under the poster: what the money's lines say, and the word, are the other plan's.
			applyPayout(payoutShown)
		end
	end
	--[[ The smallest type on both screens goes up a size on a phone, where Tiny is
	     nine real pixels: the version, and the scoreboard's column heads, which
	     the reveal places and leaves at the size they were made. ]]
	local least = if compact then TEXT.Small else TEXT.Tiny
	local version = menuLayer:FindFirstChild("Version") :: TextLabel?
	if version then
		version.TextSize = least
	end
	local header = resultsLayer:FindFirstChild("Header")
	for _, label in if header then header:GetChildren() else {} do
		label.TextSize = least
	end

	--[[ Last: CAREER's pip shows only in the phone layout, and compactLayout
	     was set above. ]]
	refreshCareerLine()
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
	layoutColumns(height / factor, camera.ViewportSize.X / factor)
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

--[[ Whether this player has a party of two or more: QUICK MATCH is for those who have none.
     PlayController's, as the server describes the party. ]]
function MainMenuController:setCompany(on: boolean)
	if (state.company == true) ~= on then
		state.company = on
		refreshScale()
	end
end

--[[ Whether a search is on (UI/QuickMatchController). The card it is for says so, and a pick
     that turned into a search is not waiting for an answer any more. ]]
function MainMenuController:setSearching(on: boolean)
	if on and state.pending == MODES.EveryMan then
		state.pending = ""
	end
	if on then
		state.committed = false
	end
	if (state.searching == true) ~= on then
		state.searching = on
		refreshEntries()
		refreshScale()
	end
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
	     Registry rather than required, because this file's top-level locals are a
	     budget (see the header) and a backdrop is not worth one of them. ]]
	callController("MenuBackdrop", "attach", menuRoot)
	--[[ THE COLD OPEN's frame — the letterbox, the gate and the film grain
	     (UI/MenuCinema) — in a layer of its own between the two, by the same
	     rule: made after the photograph and before the content layer, so the
	     bars cover the picture and every word and button draws over the bars
	     and the grain. Through the Registry, as the backdrop is. ]]
	callController("MenuCinema", "attach", menuRoot)
	--[[ OUT TO THE GLASS, in the header: this sends the ScreenGui out to the edges
	     of the picture, and the root, the photograph and the letterbox with it,
	     and hands back a frame over the safe area for the layer every word and
	     button lives in. Made here, so it draws where that layer always has. ]]
	menuLayer = newLayer(require(script.Parent.SafeArea).inner(gui, "Safe", menuRoot))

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
	buildLobby()
	buildNav()
	-- Who they are playing with, between the title and PLAY: UI/MenuParty.
	callController("MenuParty", "attach", menuLayer, playButton)
	--[[ Who the player is and what they hold, top right, where the balance
	     used to be: UI/MenuNameplate. Reached through the Registry, the way the
	     backdrop is and for the same reason, and placed by layoutColumns. ]]
	callController("MenuNameplate", "attach", menuLayer)
	-- What is said before Beta goes out, or nil: UI/LastCall.
	state.lastCall = require(script.Parent.LastCall).new(menuLayer, gui, titleKicker, trove)
	-- And the subtitle line under PLAY, in this layer because it is a word.
	callController("MenuCinema", "attachOver", menuLayer)
	buildResults()
	buildTeleport()

	--[[ And the intro, after everything it switches on exists. It writes
	     nothing until the first open() plays it. ]]
	local navFeels = {}
	--[[ And the hairlines between the cells and the two dots, CAREER's and
	     INVENTORY's, which come up with the row rather than sitting lit in the
	     dark at boot: each dot with its own cell, the one it rides on, so it is
	     never lit on a cell that has not arrived yet. ]]
	local separators = {}
	local pips = {}
	for _, entry in navEntries do
		table.insert(navFeels, entry.feel)
		if entry.separator then
			table.insert(separators, entry.separator)
		end
		if entry.pip then
			table.insert(pips, { pip = entry.pip, cell = entry.feel })
		end
	end
	--[[ The cinema's handle and the poster's, the tables the intro writes the
	     letterbox's numbers and the photograph's light into. Found here rather
	     than through callController, which drops whatever a method returns. ]]
	local cinema = Registry.find("MenuCinema")
	local tonight = Registry.find("MenuTonight")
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
		cinema = if cinema and typeof(cinema.handle) == "function" then cinema:handle() else nil,
		tonight = if tonight then tonight:handle() else nil,
		navSeparators = separators,
		navSeparatorRest = MENU.NAV_SEPARATOR,
		navPips = pips,
	})

	--[[ The root page is the built state, not just the opened one: the cards are
	     constructed visible and would show through the first frame of the menu
	     otherwise. ]]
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

-- For the map vote's card, which is over this menu and is no way into a round against other players.
function MainMenuController:mustPick(): boolean
	return mustPick()
end

--[[ Shows the result screen by hand. Only for a developer checking the layout
     without dying fifteen waves in. ]]
function MainMenuController:showResults(payload: any)
	showResults(payload)
end

--[[
	When the award card may land on the results poster: (seconds from now,
	whether the poster is in its phone layout, and where it stands on a poster
	whose top is full), or nil with no poster up.

	The menus run on the results clock. The debrief's beats come first, then
	its badges; the award card waits until AwardAfterBadges after the last
	badge and AwardAfterPayout after the money has landed, so a LEVEL stamp
	never lands on the outcome's slam or on somebody's badge — and the vote
	opens at ResultsDuration after all of it. Ask it when the award arrives,
	and again each frame while waiting: the answer moves when the money lands,
	and is 0 once the beat has passed or the poster was skipped. On a phone the
	card docks right, in the column the poster leaves it (Reveal.CompactDockX).
]]
function MainMenuController:awardDelay(): (number?, boolean?, any?)
	local reveal = state.reveal
	if not state.results or not reveal then
		return nil
	end
	local seconds = reveal:awardDelay()
	if seconds == nil then
		return nil
	end
	return seconds, reveal:isCompact(), reveal:awardDock()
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
				-- With the menu up there is no poster to show it on, and the next one is another round's.
				payoutShown = if state.open then nil else payload
				if state.results then
					applyPayout(payload)
				end
			end))
		end
	end
	refreshCareerLine()

	trove:connect(Remotes.Event.LobbyStateChanged.OnClientEvent, onLobbyState)
	--[[ The result, to everybody who was there for it, the ones watching
	     included. Not over this menu: whoever has it open walked out of that
	     round or never joined it, and the poster used to come down over what
	     they were doing and tell them how a round they were not in had gone. ]]
	trove:connect(Remotes.Event.RoundEnded.OnClientEvent, function(payload: any)
		if not state.open then
			showResults(payload)
		end
	end)

	-- How a VERSUS match ended, which the server says right after its last half: the captions are under the poster.
	trove:connect(Remotes.Event.Subtitle.OnClientEvent, function(payload: any)
		local words = if typeof(payload) == "table"
			then require(script.Parent.SidePoster).match(payload.match)
			else nil
		if words and state.results and not state.halfTime then
			state.reveal:setReached(words)
		end
	end)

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
	--[[ Never for a player in a running round, which it is not about: it is
	     sent as the last one's poster ends, and a client that was still
	     loading then is only given it now, as this connects. ]]
	trove:connect(Remotes.Event.ReturnToMenu.OnClientEvent, function()
		if inRound() then
			return
		end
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

	--[[ Walking out drops the "you're in" state with it, and always ends in the
	     menu: LEAVE MATCH opens it at once, but the first wave starting before
	     the server has answered closes it again, as for anybody in the round. ]]
	trove:connect(player:GetAttributeChangedSignal(PA.LeftMatch), function()
		if player:GetAttribute(PA.LeftMatch) == true then
			state.committed = false
			state.walkedOut = state.walkedOut or (state.inRound and state.roundState == ROUND.InProgress)
			refreshLobby()
			if not state.results then
				MainMenuController:open()
			end
		end
		yieldToRound()
	end)

	trove:connect(player:GetAttributeChangedSignal(PA.Picked), refreshLobby)

	trove:connect(Workspace:GetAttributeChangedSignal(GA.CurrentMap), refreshMapLine)
	trove:connect(Remotes.Event.MapLoading.OnClientEvent, refreshMapLine)
	refreshMapLine()
	--[[ The lobby panel's Campaign caption, as a tower is lit or the finale
	     unlocks: LobbyStateChanged is only re-sent when one of its own
	     fields changes, or on its slow repeat. ]]
	for _, key in { GA.CampaignTowersEver, GA.CampaignState } do
		trove:connect(Workspace:GetAttributeChangedSignal(key), refreshLobby)
	end
	-- And how hard the round is, or is going to be, which stands behind its mode.
	trove:connect(Workspace:GetAttributeChangedSignal(GA.Difficulty), refreshLobby)
	local difficulty = Registry.find("DifficultyPage")
	if difficulty then
		trove:add(difficulty.changed:connect(refreshLobby))
	end
	trove:connect(Remotes.Event.HitConfirmed.OnClientEvent, MainMenuStats.onHitConfirmed)

	--[[
		The way back off the mode page without a mouse (UI/WayBack, so the map vote
		and every panel opened from this page go first).

		B and BACKSPACE are what every other screen in this game closes on, and
		the modes are a page rather than a panel, so they step back one instead of
		closing anything. On the root page they do nothing at all — the main menu
		in the lobby is not something a player should be able to dismiss into an
		empty screen.
	]]
	trove:add(require(script.Parent.WayBack).on(gui, function()
		local selected = GuiService.SelectedObject
		if selected == nil or selected:IsDescendantOf(gui) then
			setPage("Root", true)
		end
	end, function(): boolean
		return state.open and state.page == "Modes" and not state.teleporting
	end))
	--[[ LIGHTS ON: any press finishes the title's intro on the frame it
	     happens. Nothing here sinks it, so it still lands on whatever it
	     hit — a tap on PLAY at t 0.2 opens the modes. ]]
	trove:connect(UserInputService.InputBegan, function(input: InputObject)
		if state.open and MenuIntro.isPress(input) then
			state.intro:skip()
		end
	end)
	--[[ And a pad picked up with the menu already on screen, which is nobody's
	     opening: it lands where a pad that opened it would have. Only with nothing
	     selected, so a mouse nudged on the desk does not send a pad that is half
	     way along the nav row back to PLAY. ]]
	local device = Registry.find("InputController")
	if device and device.schemeChanged then
		trove:add(device.schemeChanged:connect(function()
			if (state.open or state.results) and GuiService.SelectedObject == nil then
				refreshVisibility()
			end
		end))
	end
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
		yieldToRound()
	end)

	trove:connect(player:GetAttributeChangedSignal(PA.ReviveProgress), MainMenuStats.noteHelpProgress)
	trove:connect(player:GetAttributeChangedSignal(PA.State), reassertFreeCursor)
	trove:connect(player:GetAttributeChangedSignal(PA.State), yieldToRound)

	--[[ A player can be teleported to another server without being sent anything
	     first, so the engine's own signal is the only warning this screen is
	     sure to get. Without it the player's game simply stops responding.

	     HOLD ON covers everything and has no button, so it must not depend on one
	     word of the engine's to go away again. A failed move is said twice, here
	     and by TeleportInitFailed, and either will do. And a move of which nothing
	     more is heard for MOVE_WAIT seconds has come to nothing: the server lets go
	     of it a little earlier (MatchmakingService, MOVE_LOST), so that the menu
	     that comes back is one that answers. If it was only slow, the player is
	     taken along all the same. ]]
	local MOVE_WAIT = 40
	local move = 0
	local function onMove(teleportState: Enum.TeleportState)
		move += 1
		local this = move
		if teleportState == Enum.TeleportState.Failed then
			state.teleporting = false
			state.pending = ""
			--[[ And no more than that. The server makes a party's move, or a typed
			     code's, once more by itself, and HOLD ON is back a moment later:
			     told to pick a mode meanwhile, a player would be walking away
			     from the friends they are on their way to. Whoever has given up
			     says what to do next, the matchmaker here and a party on its
			     own page. ]]
			setMessage("That server could not be reached.")
		else
			state.teleporting = true
			-- HOLD ON is drawn on this screen, and a bench would be in front of it.
			callController("GunsmithController", "close")
			task.delay(MOVE_WAIT, function()
				if move == this and state.teleporting then
					onMove(Enum.TeleportState.Failed)
				end
			end)
		end
		refreshVisibility()
	end
	trove:connect(player.OnTeleport, onMove)
	trove:connect(game:GetService("TeleportService").TeleportInitFailed, function(who: Player)
		if who == player then
			onMove(Enum.TeleportState.Failed)
		end
	end)

	watchViewport()
	trove:connect(Workspace:GetPropertyChangedSignal("CurrentCamera"), watchViewport)
	--[[ And when Roblox's top bar moves or a resize has settled (UI/SafeArea,
	     at most once a frame): the kicker keeps clear of the bar's buttons, so
	     the layout has to hear about them. ]]
	trove:add(require(script.Parent.SafeArea).changed:connect(refreshScale))

	trove:connect(RunService.RenderStepped, update)

	--[[ The menu is what a player arrives to, whatever this server is doing,
	     unless the server has already let them into its round. A player
	     another server's matchmaker sent here for it is admitted once this
	     client has booted (the bootstrap's RequestInitialState, after every
	     start), so their RoundInProgress closes this a moment after it opens;
	     the test stays for one that lands while this was starting.

	     And unless they are in it already. A round spawns everybody in the
	     server, the ones still loading too, so a phone or a tablet can finish
	     loading into a round its player has been standing in for a minute.
	     They get the round: the menu used to open over their own body, and
	     nothing closed it before the first wave, or at all after it. ]]
	state.inRound = inRound()
	if state.inRound then
		callController("SplashController", "skip")
	elseif not state.committed then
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
