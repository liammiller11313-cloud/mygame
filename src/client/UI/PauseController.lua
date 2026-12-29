--!nonstrict
--[[
	PauseController — the button in the corner, and what is behind it.

	Eight entries: RESUME, HOW TO PLAY, BACKPACK, REQUISITIONS, CAREER, RANKS, SETTINGS
	and LEAVE MATCH. It is the one place a
	player can reliably get out of whatever they are in, on every platform, and
	that is the whole reason it exists — a keyboard has Escape (which belongs to
	Roblox), a pad has a menu button (which also belongs to Roblox), and a phone
	has nothing at all.

	── IT ABSORBED THE SETTINGS BUTTON ──────────────────────────────────────────
	SettingsController used to draw its own gear in this corner, on phones only,
	and the kill feed already steps aside for it. Two buttons fighting for one
	corner is worse than one button that leads to both, so this is that button on
	EVERY platform and settings is one press deeper. `O` still opens settings
	directly, because a shortcut that already worked should keep working.

	── ALONE IT PAUSES. IN COMPANY IT SAYS SO ───────────────────────────────────
	Roblox has no pause in a multiplayer game and pretending otherwise would be a
	lie told to one player while three others fight. That was the whole of it for
	a long time, and it quietly assumed a case that Classic does not require:
	MinPlayersToStart is 1, so the player can be the only person in the server,
	and a pause told to nobody is not a lie.

	So this asks, every time it opens, and the SERVER decides — see PauseService,
	which counts the players itself and grants it only to somebody who is alone,
	or with nobody but people whose game is still loading. Granted, the horde
	stops, the Director stops and the round's clock stops, and the overlay says
	PAUSED. Refused, the attribute simply never changes and the overlay says the
	round is still running, which it is.

	There is no reply remote and there does not need to be one: the answer is
	Attributes.Game.Paused, which every client watches anyway. A refusal is the
	attribute not changing.

	Either way the menu still does what every other menu here does — suppress
	input, free the cursor, dim the world.

	── AND WHAT IT LEADS TO KEEPS IT ────────────────────────────────────────────
	SETTINGS, HOW TO PLAY, BACKPACK, CAREER, RANKS and REQUISITIONS each take the place of
	this list, and putting one away brings the list back. The pause used to end with
	the list, so the horde came while somebody alone was reading SETTINGS. It is held
	now for as long as anything of this is up (setHold), HOW TO PLAY opened over
	SETTINGS included, and only RESUME, LEAVE MATCH or the round itself ends it. In
	company the list comes back just the same and says the round is running.

	── LEAVE MATCH ──────────────────────────────────────────────────────────────
	Takes the player OUT of the round and back to the lobby. It used to open the
	main menu over a round the player was still very much in — which meant a
	survivor standing in a doorway with a menu on their screen, still shootable,
	still counted by the wipe check, still expected to revive somebody. A menu
	that looks like leaving and is not is worse than no exit at all.

	It does not leave the SERVER. Leaving is what the Roblox menu is for, and the
	mode entries on the main menu are how a player moves servers here; this is
	the smaller thing — stop playing this round, stay for the next one. The round
	carries on behind it, stated on the button rather than hidden.

	The server decides what leaving means to a body: see SurvivorService.
	leaveRound. It is deliberately not a death — a player who quits must not be
	able to fake a team wipe.

	── AND IT ASKS FIRST ────────────────────────────────────────────────────────
	It is the last entry of a list one hurries through, and it costs the round's XP
	and bonus and the way back in. So its row turns into two, STAY and LEAVE, with
	what it costs written over them (UITheme.Pause). Nothing else opens: the list
	stays what it is, B, BACKSPACE and a press beside it are STAY, and so is doing
	nothing for a few seconds, because the round is still running behind this.

	Only where leaving costs something (`leaving`). What it says has to be true of
	the round as it is that moment, so it is worked out again while it is up.
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AudioConfig = require(Shared.Config.AudioConfig)
local FeedbackConfig = require(Shared.Config.FeedbackConfig)
local Attributes = require(Shared.Net.Attributes)
local Enums = require(Shared.Enums)
local GameConfig = require(Shared.Config.GameConfig)
local GameModeConfig = require(Shared.Config.GameModeConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Trove = require(Shared.Util.Trove)
local UITheme = require(Shared.Config.UITheme)

local Covering = require(script.Parent.Covering)
local DeathNotice = require(script.Parent.DeathNotice)
local GamepadFocus = require(script.Parent.GamepadFocus)
local HardnessWord = require(script.Parent.HardnessWord)
local ScaleLayer = require(script.Parent.ScaleLayer)
local UiSound = require(script.Parent.UiSound)
local WayBack = require(script.Parent.WayBack)
local Widgets = require(script.Parent.Widgets)
local FreeCursor = require(script.Parent.FreeCursor)

local COLOR = UITheme.Color
local FONT = UITheme.Font
local LAYOUT = UITheme.Layout
local PANEL = UITheme.Panel
local PAUSE = UITheme.Pause
local SHAPE = UITheme.Shape
local TEXT = UITheme.TextSize
local PA = Attributes.Player
local GA = Attributes.Game
local STATE = Enums.SurvivorState
local MODES = GameModeConfig.Modes

local player = Players.LocalPlayer

-- ── layout, in reference pixels ─────────────────────────────────────────────
local BUTTON_SIZE = LAYOUT.PauseButtonSize
--[[ What a finger has of it: 45 points on the smallest phone, where the disk is 30. It reaches into the corner,
     where nothing else is, and not to the button with the people on it at its left. ]]
local BUTTON_REACH = 20

--[[ Drawn as two bars rather than set as a pause character: the display faces
     this interface uses are Latin text faces, and a glyph one of them happens
     not to carry renders as an empty box. ]]
local BAR_WIDTH = 4
local BAR_HEIGHT = 16
local BAR_GAP = 6

--[[ Deliberately NOT the header-and-CLOSE panel the shop, the settings screen
     and the loadout screen share. This one is not a dialog laid over a screen —
     it IS the screen, three choices centred on black, and giving it a title bar
     with a CLOSE in the corner would make the way out of every other panel look
     like the way out of the game. What it does share is the scrim: a modal in
     this game dims the world by exactly one amount. ]]
local PANEL_WIDTH = 340
--[[ 56 rather than 54, which is not a taste change: the interface is drawn at
     ScaleLayer's 0.75 floor on a phone, so 54 is 40.5 REAL pixels against this
     project's 42-pixel touch standard. Two pixels nobody can see on a desktop,
     and the difference between a target that meets the standard and one that
     misses it on the screen a player pauses from most. ]]
local ENTRY_HEIGHT = PANEL.RowHeightTouch
local ENTRY_GAP = 8
-- How see-through the question is.
local ASK_FILL = 0.08
--[[ And how much of the world is seen through a row of the list. On a phone the list is as tall as the glass: the
     round's clock is behind RESUME and the item slots are behind LEAVE MATCH, and both came through the words. ]]
local ENTRY_FILL = if UserInputService.TouchEnabled then 0.03 else PANEL.RaisedFill

local ENTRIES = {
	{ id = "Resume", title = "RESUME", line = "Back to it." },
	-- Where somebody who is lost looks: the first thing there that is not the way out.
	{ id = "HowTo", title = "HOW TO PLAY", line = "What to do, and your buttons." },
	--[[ Under those two, above everything about the account. It is the one
	     entry here that is about the next thirty seconds — what is left in the
	     sidearm you have not drawn, and which teammate is holding the medkit —
	     and a player who paused to find that out should not have to read past
	     the battle pass to get to it. ]]
	{ id = "Backpack", title = "BACKPACK", line = "Your kit, and what the squad is carrying." },
	--[[ Next to BACKPACK because it is the other thing that is about the round
	     you are standing in rather than the account you are building. ]]
	{ id = "Requisitions", title = "REQUISITIONS", line = "Spend Scrip on something the whole team gets." },
	--[[ Above SETTINGS because it is about the round you are in the middle of.
	     Today's orders are things you do DURING a round — "revive four teammates"
	     is a decision you make at wave three, not one you plan in a menu — and
	     making a player leave the round to find out how close they are is how a
	     quest system stops being part of the game. ]]
	{ id = "Career", title = "CAREER", line = "Level, orders, the pass.", side = "Left" },
	--[[ On one row with CAREER: an eighth row does not fit on a phone held sideways. It opens
	     on THIS SERVER, which is a question about the round and not about the account. ]]
	{ id = "Ranks", title = "RANKS", line = "Who has the most kills.", side = "Right" },
	--[[ On one row for the same reason as CAREER and RANKS. Without UI/FeedbackController SETTINGS has it to
	     itself again. ]]
	{ id = "Settings", title = "SETTINGS", line = "Graphics, audio, controls.", side = "Left" },
	{ id = "Tell", title = "TELL SPACECASE201", line = "The maker of this game.", side = "Right" },
	--[[ A real exit, and the line says the part that matters: this ends YOUR
	     round, not the server's. See the header. ]]
	{ id = "Menu", title = "LEAVE MATCH", line = "You drop out. The round goes on without you." },
}
if not FeedbackConfig.Enabled then
	for index = #ENTRIES, 1, -1 do
		local entry = ENTRIES[index]
		if entry.id == "Tell" then
			table.remove(ENTRIES, index)
		elseif entry.id == "Settings" then
			entry.side, entry.line = nil, "Graphics, audio, controls, difficulty."
		end
	end
end

--[[ The entries that open a panel in the place of this list: whose it is, how it opens,
     how it is asked whether it is up, and how it is put away. HOW TO PLAY shares its
     screen with the ready gate's page, which comes back after it. ]]
local LEADS = {
	HowTo = { name = "BriefController", open = "openHowTo", up = "isHowTo", close = "dismiss" },
	Backpack = { name = "BackpackController", open = "open", up = "isOpen", close = "close" },
	Requisitions = { name = "RequisitionController", open = "open", up = "isOpen", close = "close" },
	Career = { name = "CareerController", open = "open", up = "isOpen", close = "close" },
	Ranks = { name = "LeaderboardController", open = "open", up = "isOpen", close = "close" },
	Settings = { name = "SettingsController", open = "open", up = "isOpen", close = "close" },
	Tell = { name = "FeedbackController", open = "tell", up = "isOpen", close = "close" },
}

--[[ The ScreenGui of each panel this can open over. It is not drawn while the list is up:
     this one's scrim lets the world through, and a panel under it is read through the list. ]]
local BEHIND = {
	ShopController = "FL_Shop",
	BackpackController = "FL_Backpack",
	RequisitionController = "FL_Requisitions",
	CareerController = "FL_Career",
	LeaderboardController = "FL_Leaderboard",
	AbilityPanelController = "FL_Abilities_Panel",
	PlayController = "FL_Play",
	VaultController = "FL_Vault",
	GeneratorController = "FL_Generator",
	LoadoutController = "FL_Loadouts",
	InventoryController = "FL_Inventory",
	BriefController = "FL_Brief",
	GunsmithController = "FL_Gunsmith",
	PlayerListController = "FL_PlayerList",
	BouncerPage = "FL_BouncerPage",
	FeedbackController = "FL_Feedback",
	FeedbackPage = "FL_FeedbackPage",
}

-- An ask that was not answered is made again this often, in seconds, while there is nobody else.
local ASK_AGAIN = 1

local PauseController = {}

local trove = Trove.new()

local gui: ScreenGui
local panel: Frame
local title: TextLabel
local subtitle: TextLabel
local entries: { any } = {}

-- What LEAVE MATCH turns its row into, and what is written over that. See buildAsk.
local ask = {
	up = false,
	since = 0,
	-- When the press that is down on LEAVE came down, by os.clock().
	pressedAt = nil :: number?,
	card = nil :: any,
	words = nil :: any,
	stay = nil :: any,
	leave = nil :: any,
	-- How far down its row is, and the entries that make way for it.
	row = 0,
	under = { Career = true, Ranks = true, Settings = true, Tell = true, Menu = true } :: { [string]: boolean },
}

local buttonGui: ScreenGui
local pauseButton: TextButton

local state = {
	open = false,
	--[[ Whether the interface underneath wants a button in the corner at all.
	     The main menu turns this off with everything else it suppresses. ]]
	allowed = true,
	suppressed = false,
	-- The entry whose panel is up in the place of the list, a key of LEADS.
	visit = nil :: string?,
	askedAt = 0,
	--[[ Whether the pause is being held in a round, and by somebody still in it: what the
	     round ending or their death then puts an end to. ]]
	live = false,
	standing = false,
	-- Somebody's game came up and ended it, behind whatever of this was up.
	lifted = false,
}

-- Who wants the round to stand still: this list and what it leads to, and HOW TO PLAY.
local holds: { [string]: boolean } = {}
-- The panels that are up under the list and not drawn for now, by their controller's name.
local hidden: { [string]: ScreenGui } = {}

local restore = {
	--[[ Owned here, written by FreeCursor. These screens nest — this one can open
	     over a live round and the settings panel opens over this one — so a shared
	     slot would have the inner screen hand back the outer screen's camera. ]]
	cameraMode = nil :: any,
	cameraZoom = nil :: any,
	cameraMinZoom = nil :: any,
	mouseIcon = nil :: any,
}

-- ── small helpers ───────────────────────────────────────────────────────────

local function callController(name: string, method: string, ...: any)
	local controller = Registry.find(name)
	if controller and typeof(controller[method]) == "function" then
		pcall(controller[method], controller, ...)
	end
end

local function menuIsOpen(): boolean
	local menu = Registry.find("MainMenuController")
	if not menu or typeof(menu.isOpen) ~= "function" then
		return false
	end
	local ok, open = pcall(menu.isOpen, menu)
	return ok and open == true
end

--[[ Whether the escape cutscene has the screen. This menu does not open over
     one: a preview holds the solo pause itself for the length of the flight,
     and close() releases a pause unconditionally, so a menu opened and shut
     halfway through would hand the horde back to a player who cannot move,
     and close() would hand gameplay input back behind the camera too. Nor
     over its black (isFadingUp): Campaign's escape holds the screen black
     before the flight starts, the server pauses nothing then, and the flight
     would shut the menu a moment later, LEAVE MATCH and all. ]]
local function cutsceneRunning(): boolean
	local cutscene = Registry.find("CutsceneController")
	if not cutscene or typeof(cutscene.isRunning) ~= "function" then
		return false
	end
	local ok, running = pcall(cutscene.isRunning, cutscene)
	if ok and running == true then
		return true
	end
	if typeof(cutscene.isFadingUp) ~= "function" then
		return false
	end
	local asked, fading = pcall(cutscene.isFadingUp, cutscene)
	return asked and fading == true
end

local function says(name: string, method: string): boolean
	local other = Registry.find(name)
	if not other or typeof(other[method]) ~= "function" then
		return false
	end
	local ok, answer = pcall(other[method], other)
	return ok and answer == true
end

local function panelIsOpen(name: string): boolean
	return says(name, "isOpen")
end

local function visitIsUp(): boolean
	local lead = state.visit and LEADS[state.visit]
	return lead ~= nil and says(lead.name, lead.up)
end

--[[ Whether this is over another full panel. It opens over BACKPACK and the rest
     and leaves them where they are, and then the controls are that panel's to give
     back: closing this one used to hand the gun to a player still looking at the
     other, whose keys played the round behind it. Not REQUISITIONS before wave 1:
     that one takes only the trigger, and leaves the player the rest. ]]
local function holdsControls(name: string): boolean
	local other = Registry.find(name)
	local soft = other and typeof(other.leavesControls) == "function" and other:leavesControls()
	return name ~= "PauseController" and not soft and panelIsOpen(name)
end

local function sharesScreen(): boolean
	for _, name in Covering.Screens do
		if holdsControls(name) then
			return true
		end
	end
	return false
end

--[[
	Whether the corner button is drawn.

	It does NOT need to know about the shop, the loadout screen or the settings
	panel. All three draw a full-screen scrim on a higher DisplayOrder, and a
	scrim is a TextButton — so the pause button is both hidden behind it and
	unclickable through it, for free.

	The main menu is the exception and the reason `allowed` exists: its backdrop
	is a plain Frame, and a Frame does not block input in Roblox. Without being
	told, this button would sit invisible behind the menu and still be pressable.
]]
local function refreshButton()
	if not buttonGui then
		return
	end
	buttonGui.Enabled = state.allowed and not state.open and not menuIsOpen()
end

-- ── the pause ───────────────────────────────────────────────────────────────

local function roundIsOn(): boolean
	local round = Workspace:GetAttribute(GA.RoundState)
	return round == Enums.RoundState.InProgress or round == Enums.RoundState.Starting
end

local function isStanding(): boolean
	local mine = Attributes.get(player, PA.State, STATE.Spectating)
	return mine ~= STATE.Dead and mine ~= STATE.Spectating
end

local function markLive()
	state.live = roundIsOn() and not menuIsOpen()
	state.standing = state.live and isStanding()
end

--[[
	What leaving now means. The first is whether the round goes on without this player, the second what it
	costs them, or nil where it costs nothing and is not asked about: with no round, before the first wave
	with nothing spent (they are let straight back in), without a body in it yet, and in EVERY MAN FOR
	THEMSELVES in the calm before the fight and once they are out, when their share is paid as they go
	(EveryManService). RoundService's hasSpent and SurvivorService's canTeamRecover are the server's side
	of this; nothing here decides anything.
]]
local function leaving(): (boolean, string?)
	if not roundIsOn() or player:GetAttribute(PA.LeftMatch) == true then
		return false, nil
	end
	local mode = Attributes.get(Workspace, GA.Mode, GameModeConfig.DefaultMode)
	local mine = Attributes.get(player, PA.State, STATE.Spectating)
	local prep = Workspace:GetAttribute(GA.RoundState) == Enums.RoundState.Starting
		or Workspace:GetAttribute(GA.WavePhase) == "Prep"
	local goesOn, costs, first, last = false, true, "THE OTHERS GO ON.", ""

	if mode == MODES.EveryMan then
		local left = Attributes.get(Workspace, GA.RivalsLeft, 0)
		goesOn = left > 2
		first = if goesOn then first else "THE ONE WHO STAYS WINS."
		last = ", AND CANNOT COME BACK IN"
		costs = Attributes.get(Workspace, GA.RivalsOpen, false) == true
			and Attributes.get(player, PA.Place, 0) == 0
			and Attributes.get(player, PA.Eliminated, false) ~= true
			and (mine ~= STATE.Spectating or Attributes.get(player, PA.BackAt, 0) > 0)
	elseif mode == MODES.Versus then
		-- On either side one can come back into it, so that is not said.
		for _, other in Players:GetPlayers() do
			goesOn = goesOn or (other ~= player and other:GetAttribute(PA.LeftMatch) ~= true)
		end
		local side = Attributes.get(player, PA.VersusRole, "")
		costs = not prep and (side ~= "" or mine ~= STATE.Spectating)
	else
		goesOn = DeathNotice.othersStand(player)
		local out = Attributes.get(player, PA.Eliminated, false) == true
		last = if out then "" else ", AND CANNOT COME BACK IN"
		if out then
			costs = PAUSE.AskWhenOut
		elseif prep then
			costs = Attributes.get(player, PA.Health, 0) < GameConfig.Survivor.StartHealth
				or Attributes.get(player, PA.IncapCount, 0) > 0
				or Attributes.get(player, PA.Deaths, 0) > 0
		end
		costs = costs and mine ~= STATE.Spectating
	end
	if not costs then
		return goesOn, nil
	end
	local price = if goesOn or mode == MODES.EveryMan
		then string.format("%s YOU GET NO XP AND NO BONUS FOR THIS ROUND%s.", first, last)
		else "THE ROUND ENDS. NO XP AND NO BONUS FOR IT."
	return goesOn, price .. "\nTHE MONEY FROM YOUR KILLS IS YOURS."
end

local function sendPause(wanted: boolean)
	state.askedAt = os.clock()
	Remotes.Event.SetPause:FireServer(wanted)
end

--[[ The one place that asks for the pause and lets it go. Asked for with the first who
     wants it and let go with the last, so a page put away over SETTINGS does not start
     the round under SETTINGS. A release goes out whether or not the pause was ever
     granted: it is a no-op there, and only releasing what this client believes in is how
     the two end up disagreeing about whether the horde may move. ]]
local function setHold(who: string, wanted: boolean)
	local was = next(holds) ~= nil
	holds[who] = if wanted then true else nil
	local now = next(holds) ~= nil
	if now and not was then
		markLive()
	end
	if now ~= was then
		sendPause(now)
	end
end

-- ── what is under it ────────────────────────────────────────────────────────

local function hideBehind()
	for name, screen in BEHIND do
		if panelIsOpen(name) then
			local other = player.PlayerGui:FindFirstChild(screen)
			if other and other.Enabled then
				-- One that opened under this (REQUISITIONS at the ready gate) has taken the controller with it.
				local at = GuiService.SelectedObject
				local taken = at ~= nil and at:IsDescendantOf(other)
				other.Enabled = false
				hidden[name] = other
				if taken then
					state.stood = at
					GamepadFocus.capture(entries[1] and entries[1].button)
				end
			end
		end
	end
end

-- One of them, or all. Not one that was closed while it could not be seen.
local function showBehind(only: string?)
	for name, screen in table.clone(hidden) do
		if only == nil or only == name then
			hidden[name] = nil
			if panelIsOpen(name) then
				screen.Enabled = true
			end
		end
	end
end

-- ── suppression ─────────────────────────────────────────────────────────────

--[[
	Takes the trigger away. CONDITIONAL, because these four are plain booleans
	with no idea how many screens are up: when the main menu is already open it
	has switched all of them off itself, and a second owner switching them back
	on when it closes would hand input and the HUD back over a menu still on
	screen.
]]
local function setSuppressed(value: boolean)
	if state.suppressed == value then
		return
	end
	state.suppressed = value
	if not value and sharesScreen() then
		return
	end

	callController("InputController", "setEnabled", not value)
	callController("CrosshairController", "setVisible", not value)
	callController("PromptController", "setEnabled", not value)
	callController("TouchController", "setVisible", not value)
end

--[[
	The cursor, and UNCONDITIONALLY — which is the opposite of the rule above and
	deliberately so.

	This used to ride along inside setSuppressed and inherit its condition, so a
	pause menu opened over the main menu never claimed the mouse at all: the menu
	had it, and that was judged to be enough. It is not, because the menu can go
	away first. Open the pause menu in the lobby, let the round start — RETURN TO
	MAIN MENU does the same thing in reverse — and the menu closing hands the
	camera back to a live survivor while this screen is still up, pinning the
	cursor to the middle of it. Resume becomes unclickable and only the P key
	gets the player out.

	Claiming it is safe precisely where switching the HUD back on is not, because
	FreeCursor COUNTS its holders. Two screens can both hold the mouse and the
	camera only comes back when the second of them lets go, whichever order that
	happens in.
]]
--[[
	The one line under the title, and the only place this interface makes a claim
	about what is happening behind it.

	Three answers, in the order they matter. A paused round says so, because that
	is now sometimes true and a player who cannot tell a real pause from a menu
	over a live game gets no benefit from the real one. A downed player is told
	the floor does not wait — the most expensive misunderstanding available here,
	and worth its own line above the general case. Everything else is the honest
	default this menu has always shown.

	Read from the attribute rather than from anything this client decided, so it
	says PAUSED when and only when the server has actually stopped the world.
]]
local function refreshSubtitle()
	if not subtitle then
		return
	end
	--[[ How hard the round is, MEDIUM too: this is where somebody looks who wants to know. Under
	     RESUME, which is there on every screen; the line over the list is not on a phone. ]]
	local resume = entries[1]
	local hardness = if roundIsOn() then HardnessWord.round() else nil
	if resume then
		resume.line.Text = resume.words .. (if hardness then " Tonight is " .. hardness.name .. "." else "")
		resume.line.TextColor3 = COLOR.TextDim
		if state.lifted and roundIsOn() then
			resume.line.Text = "Somebody is here now. The round goes on!"
			resume.line.TextColor3 = COLOR.Danger
		end
	end
	-- And what LEAVE MATCH does, which is not the same for somebody alone.
	local way = if PAUSE.AskBeforeLeaving then entries[#entries] else nil
	if way then
		way.line.Text = if not roundIsOn()
			then "Back to the main menu."
			elseif leaving() then way.words
			else "The round ends with you."
	end
	--[[ And the party's code, while there is one: somebody whose game closed needs
	     it to come back to a party's own server, and the page that shows it
	     cannot be opened without leaving the round. ]]
	local play = Registry.find("PlayController")
	local code = if play and typeof(play.code) == "function" then play:code() else ""
	local wayIn = if code ~= "" then " PARTY CODE " .. code .. "." else ""
	if Workspace:GetAttribute(GA.Paused) == true then
		--[[ Or not alone any more, but with nobody whose game has loaded yet: mostly a
		     friend who dropped out and is on the way back. The pause ends when
		     they are in, which is what the player waiting for them has to know. ]]
		local others = {}
		for _, other in Players:GetPlayers() do
			if other ~= player then
				table.insert(others, string.upper(other.DisplayName))
			end
		end
		subtitle.Text = (
			if #others == 0
				then "PAUSED. YOU ARE ALONE IN THIS SERVER."
				elseif #others == 1 then string.format("PAUSED WHILE %s LOADS IN.", others[1])
				else "PAUSED WHILE THE OTHERS LOAD IN."
		) .. wayIn
		return
	end

	--[[ Between rounds this menu opens over a lobby, and the line it used to show
	     there said the round was still running when there was no round at all.
	     Nobody was ever misled into danger by it, which is why it survived — but
	     a pause menu whose one job is to be honest about what is happening behind
	     it should not be wrong in the one state where nothing is. ]]
	if not roundIsOn() then
		subtitle.Text = "NO ROUND IS RUNNING."
		return
	end

	local downed = Attributes.get(player, PA.State, STATE.Spectating) == STATE.Incapacitated
	subtitle.Text = if downed
		then "YOU ARE STILL ON THE FLOOR. THIS DOES NOT STOP ANYTHING."
		else "THE ROUND IS STILL RUNNING." .. wayIn
end

local function claimCursor(value: boolean)
	if value then
		FreeCursor.take(restore)
	else
		FreeCursor.giveBack(restore)
	end
end

-- ── the entries ─────────────────────────────────────────────────────────────

--[[ The list again, with LEAVE MATCH in its row. `at` is the entry a controller goes to, or nil to leave it
     where it is: whoever puts the list away does that themselves. ]]
local function endAsk(at: string?)
	if not ask.up then
		return
	end
	ask.up = false
	ask.card.Visible = false
	ask.stay.button.Visible = false
	ask.leave.button.Visible = false
	local lit = nil
	for index, definition in ENTRIES do
		local entry = entries[index]
		entry.button.Visible = true
		lit = if definition.id == at then entry.button else lit
	end
	if lit then
		GamepadFocus.capture(lit)
	end
end

-- LEAVE MATCH was pressed. Whether it asks, which it does not where it costs nothing.
local function beginAsk(): boolean
	if not PAUSE.AskBeforeLeaving or ask.up then
		return ask.up
	end
	local _, price = leaving()
	if not price then
		return false
	end
	ask.up = true
	ask.since = os.clock()
	ask.pressedAt = nil
	ask.words.Text = price
	for index, definition in ENTRIES do
		if ask.under[definition.id] then
			entries[index].button.Visible = false
		end
	end
	ask.card.Visible = true
	ask.stay.button.Visible = true
	ask.leave.button.Visible = true
	ask.leave.show(false)
	GamepadFocus.capture(ask.stay.button)
	return true
end

--[[ A press on LEAVE that began before it had been there for a moment is not an answer. For a controller there is
     no beginning to go by, and there the press itself has to come late enough. ]]
local function leaveIsMeant(): boolean
	local began = ask.pressedAt or os.clock()
	return ask.up and began - ask.since >= PAUSE.LeaveAfter
end

-- While it is up: what it says stays true, and it does not wait for ever.
local function stepAsk()
	if not ask.up then
		return
	end
	local gone = os.clock() - ask.since
	if gone >= PAUSE.AskSeconds then
		endAsk("Menu")
		return
	end
	ask.leave.show(gone >= PAUSE.LeaveAfter)
	local _, price = leaving()
	if price and ask.words.Text ~= price then
		ask.words.Text = price
	end
end

-- Off the screen, and nothing else: what comes next has the pause and what is under this.
local function putAway()
	endAsk(nil)
	state.open = false
	gui.Enabled = false
	GamepadFocus.release(entries[1] and entries[1].button)
	setSuppressed(false)
	claimCursor(false)
	--[[ The menu can have opened underneath while this was up — RETURN TO MAIN
	     MENU does exactly that — in which case the restore above has just handed
	     input and gamepad selection back over a menu that is still on screen. ]]
	if menuIsOpen() then
		callController("MainMenuController", "reassertSuppression")
	end
	refreshButton()
end

-- `id` is the entry a controller starts on: the one somebody is coming back from.
local function putUp(id: string?)
	-- What a controller stood on, on the screen this goes over: letGo puts it back there.
	state.stood = state.stood or GuiService.SelectedObject
	state.visit = nil
	state.open = true
	gui.Enabled = true
	hideBehind()
	--[[ Asked before the line is written, so a granted pause is already true by
	     the time the first frame of the menu is drawn rather than correcting
	     itself a moment later. The server refuses in company and the line below
	     stays honest on its own. ]]
	setHold("Pause", true)
	refreshSubtitle()

	setSuppressed(not menuIsOpen())
	claimCursor(true)
	refreshButton()
	local at = 1
	for index, definition in ENTRIES do
		at = if definition.id == id then index else at
	end
	GamepadFocus.capture(entries[at] and entries[at].button)
end

-- Nothing of it is left: no list, no pause, no way back to either.
local function letGo()
	state.visit = nil
	state.lifted = false
	if state.open then
		putAway()
	end
	showBehind()
	setHold("Pause", false)
	--[[ With nothing selected the stick and the D-pad are dead on the panel that is back. Not in
	     a round with no panel up: nothing was selected there before either. ]]
	local stood = state.stood
	state.stood = nil
	if stood and stood:IsA("GuiObject") and GuiService.SelectedObject == nil then
		local screen = stood:FindFirstAncestorWhichIsA("ScreenGui")
		if screen and screen ~= gui and screen.Enabled and stood:IsDescendantOf(player) then
			GamepadFocus.capture(stood)
		end
	end
end

local function activate(id: string)
	--[[ One full panel at a time. Whatever this was over goes too, or the CLOSE of the
	     one opened here would hand the controls back under it. ]]
	for _, name in if id == "Resume" then {} else Covering.Screens do
		if holdsControls(name) then
			callController(name, "close")
		end
	end
	local lead = LEADS[id]
	if lead then
		--[[ The list goes first. Each of these does its own suppression and its own
		     gamepad capture, and two overlays holding both at once is how a player ends
		     up unable to close either. Over the main menu, or with no round, there is
		     nothing to hold and nothing to come back to: there it leads on for good. ]]
		-- And not for one that was up under the list all along: that is RESUME, and it goes with the gate.
		if roundIsOn() and not menuIsOpen() and not says(lead.name, lead.up) then
			putAway()
			state.visit = id
		else
			letGo()
		end
		-- REQUISITIONS can have been under the list all along, at the ready gate.
		showBehind(lead.name)
		callController(lead.name, lead.open)
		if state.visit and not visitIsUp() then
			letGo()
		end
	elseif id == "Resume" then
		PauseController:close()
	elseif id == "Menu" then
		--[[ Asked before the menu opens, so the round has already let go by the
		     time the player is looking at the lobby. The server ignores it when
		     no round is running, which is what makes it safe to send from a pause
		     menu that can be opened between rounds. ]]
		Remotes.Event.LeaveMatch:FireServer()
		PauseController:close()
		callController("MainMenuController", "open")
	end
end

-- An entry of the list, pressed. LEAVE MATCH asks first, and any other one is an answer to that as well.
local function press(id: string)
	if id == "Menu" and beginAsk() then
		return
	end
	endAsk(nil)
	activate(id)
end

--[[ B, BACKSPACE, or a press beside the list: one step back, out of the question or out of the list. ]]
local function stepBack()
	if ask.up then
		UiSound.play(AudioConfig.UI.MenuBack)
		endAsk("Menu")
	else
		PauseController:close()
	end
end

--[[ Looked at every frame there is something to look after. The panel the list led to can be
     put away by its CLOSE, its key, B or whatever comes next, and each of those ends here.
     And what ends it all does not say so to this file: the round over, a death, the main
     menu, a film. Then neither the pause nor the list is left, whatever was up. ]]
local function look()
	if next(holds) == nil then
		return
	end
	if not state.live then
		-- Opened in the lobby, and the round has started under it.
		markLive()
	elseif not roundIsOn() or menuIsOpen() or cutsceneRunning() or (state.standing and not isStanding()) then
		letGo()
		table.clear(holds)
		sendPause(false)
		return
	end
	if state.open then
		hideBehind()
	elseif state.visit and not visitIsUp() then
		if panelIsOpen("SettingsController") then
			letGo()
		else
			putUp(state.visit)
		end
	end
	--[[ The server drops an ask that comes right after another, and gives no answer to one it
	     refuses. Only with nobody else there: in company the answer is no. ]]
	if
		next(holds) ~= nil
		and state.live
		and Workspace:GetAttribute(GA.Paused) ~= true
		and #Players:GetPlayers() == 1
		and os.clock() - state.askedAt >= ASK_AGAIN
	then
		sendPause(true)
	end
end

-- ── build ───────────────────────────────────────────────────────────────────

local function buildButton()
	buttonGui = Instance.new("ScreenGui")
	buttonGui.Name = "FL_PauseButton"
	buttonGui.ResetOnSpawn = false
	buttonGui.IgnoreGuiInset = true
	--[[ On the HUD's layer: it is part of the interface being played through and
	     has to sit under anything that covers the screen. ]]
	buttonGui.DisplayOrder = UITheme.DisplayOrder.Hud
	buttonGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	buttonGui.Enabled = false
	buttonGui.Parent = player:WaitForChild("PlayerGui")
	trove:add(buttonGui)

	local layer = ScaleLayer.new(buttonGui, "Scaled")
	pauseButton = Widgets.button(layer, "Pause")
	pauseButton.AnchorPoint = Vector2.new(1, 0)
	pauseButton.Position = UDim2.new(1, -LAYOUT.ScreenMargin, 0, LAYOUT.ScreenMargin)
	pauseButton.Size = UDim2.fromOffset(BUTTON_SIZE, BUTTON_SIZE)
	Widgets.round(pauseButton)
	local disk = Widgets.face(pauseButton)
	disk.BackgroundColor3 = COLOR.Panel
	disk.BackgroundTransparency = 0.25
	Widgets.edge(disk)
	Widgets.reach(pauseButton, BUTTON_REACH, 0, 0, BUTTON_REACH)

	for index = 1, 2 do
		local bar = Widgets.frame(pauseButton, "Bar" .. index, COLOR.TextSecondary, 0)
		bar.AnchorPoint = Vector2.new(0.5, 0.5)
		bar.Position = UDim2.new(0.5, (if index == 1 then -1 else 1) * BAR_GAP * 0.5, 0.5, 0)
		bar.Size = UDim2.fromOffset(BAR_WIDTH, BAR_HEIGHT)
		Widgets.round(bar)
	end

	trove:connect(pauseButton.Activated, function()
		PauseController:open()
	end)
end

local function buildEntry(index: number, definition: any, row: number)
	local button = Widgets.button(panel, definition.id)
	local right = definition.side == "Right"
	button.Position = UDim2.new(
		if right then 0.5 else 0,
		if right then ENTRY_GAP * 0.5 else 0,
		0,
		(row - 1) * (ENTRY_HEIGHT + ENTRY_GAP)
	)
	button.Size = if definition.side
		then UDim2.new(0.5, -ENTRY_GAP * 0.5, 0, ENTRY_HEIGHT)
		else UDim2.new(1, 0, 0, ENTRY_HEIGHT)
	button.BackgroundColor3 = COLOR.PanelRaised
	button.BackgroundTransparency = ENTRY_FILL
	local stroke = Widgets.edge(button, SHAPE.Row)

	local bar = Widgets.stripe(button, "Bar", COLOR.Accent)
	bar.BackgroundTransparency = 1

	local title = Widgets.label(button, "Title", FONT.Heading, TEXT.Large, COLOR.TextPrimary)
	title.Position = UDim2.fromOffset(Widgets.StripeText, 4)
	title.Size = UDim2.new(1, -LAYOUT.PanelPadding, 0, TEXT.Large + 2)
	title.Text = definition.title

	local line = Widgets.label(button, "Line", FONT.Body, TEXT.Tiny, COLOR.TextDim)
	line.Position = UDim2.fromOffset(Widgets.StripeText, TEXT.Large + 6)
	line.Size = UDim2.new(1, -LAYOUT.PanelPadding, 0, TEXT.Body)
	line.Text = definition.line

	if definition.id == "Menu" then
		ask.row = button.Position.Y.Offset
	end
	entries[index] =
		{ button = button, stroke = stroke, bar = bar, title = title, line = line, words = definition.line }

	Widgets.outlineHover(trove, button, stroke)
	trove:connect(button.MouseEnter, function()
		bar.BackgroundTransparency = 0
		title.TextColor3 = COLOR.AccentBright
	end)
	trove:connect(button.MouseLeave, function()
		bar.BackgroundTransparency = 1
		title.TextColor3 = COLOR.TextPrimary
	end)
	trove:connect(button.Activated, function()
		UiSound.play(AudioConfig.UI.MenuConfirm)
		press(definition.id)
	end)
end

--[[ One of the two that LEAVE MATCH turns into. `from` and `share` are parts of the row's width. ]]
local function buildAnswer(
	name: string,
	says: string,
	line: string,
	tone: Color3,
	from: number,
	share: number
): any
	local button = Widgets.button(panel, name)
	button.Position = UDim2.new(from, if from > 0 then ENTRY_GAP * 0.5 else 0, 0, ask.row)
	button.Size = UDim2.new(share, -ENTRY_GAP * 0.5, 0, ENTRY_HEIGHT)
	-- Denser than the entries: behind these two is the hotbar, on a phone, and its words are not to be read in them.
	button.BackgroundColor3 = COLOR.PanelRaised
	button.BackgroundTransparency = ASK_FILL
	button.Visible = false
	local stroke = Widgets.edge(button, SHAPE.Row)
	Widgets.stripe(button, "Bar", tone)

	local title = Widgets.label(button, "Title", FONT.Heading, TEXT.Large, tone)
	title.Position = UDim2.fromOffset(Widgets.StripeText, 4)
	title.Size = UDim2.new(1, -LAYOUT.PanelPadding, 0, TEXT.Large + 2)
	title.Text = says
	local under = Widgets.label(button, "Line", FONT.Body, TEXT.Tiny, COLOR.TextDim)
	under.Position = UDim2.fromOffset(Widgets.StripeText, TEXT.Large + 6)
	under.Size = UDim2.new(1, -LAYOUT.PanelPadding, 0, TEXT.Body)
	under.Text = line

	Widgets.outlineHover(trove, button, stroke)
	local lit = true
	return {
		button = button,
		show = function(on: boolean)
			if lit ~= on then
				lit = on
				title.TextTransparency = if on then 0 else 0.6
			end
		end,
	}
end

--[[ What LEAVE MATCH asks: two answers in its own row, and over them, in the place of the two rows there, what it
     costs. Everything is inside the list, so it is as tall as it was and fits wherever the list does. ]]
local function buildAsk()
	local step = ENTRY_HEIGHT + ENTRY_GAP
	local card = Widgets.frame(panel, "Ask", COLOR.PanelRaised, ASK_FILL)
	card.Position = UDim2.fromOffset(0, ask.row - step * 2)
	card.Size = UDim2.new(1, 0, 0, step * 2 - ENTRY_GAP)
	card.Visible = false
	Widgets.edge(card, SHAPE.Row)

	local head = Widgets.label(card, "Head", FONT.Heading, TEXT.Large, COLOR.TextPrimary)
	head.Position = UDim2.fromOffset(Widgets.StripeText, 6)
	head.Size = UDim2.new(1, -Widgets.StripeText * 2, 0, TEXT.Large + 4)
	head.Text = "LEAVE THE MATCH?"
	local words = Widgets.label(card, "Words", FONT.Body, TEXT.Small, COLOR.TextSecondary)
	words.Position = UDim2.fromOffset(Widgets.StripeText, TEXT.Large + 14)
	words.Size = UDim2.new(1, -Widgets.StripeText * 2, 1, -(TEXT.Large + 20))
	words.TextWrapped = true
	words.TextYAlignment = Enum.TextYAlignment.Top
	ask.card, ask.words = card, words

	ask.stay = buildAnswer("Stay", "STAY", "Back to the list.", COLOR.AccentBright, 0, PAUSE.StayShare)
	ask.leave =
		buildAnswer("Leave", "LEAVE", "To the menu.", COLOR.Danger, PAUSE.StayShare, 1 - PAUSE.StayShare)
	trove:connect(ask.stay.button.Activated, function()
		UiSound.play(AudioConfig.UI.MenuBack)
		endAsk("Resume")
	end)
	trove:connect(ask.leave.button.InputBegan, function(input: InputObject)
		local kind = input.UserInputType
		if kind == Enum.UserInputType.Touch or kind == Enum.UserInputType.MouseButton1 then
			ask.pressedAt = os.clock()
		end
	end)
	trove:connect(ask.leave.button.Activated, function()
		local meant = leaveIsMeant()
		ask.pressedAt = nil
		if meant then
			UiSound.play(AudioConfig.UI.MenuConfirm)
			activate("Menu")
		end
	end)
end

local function build()
	gui = Instance.new("ScreenGui")
	gui.Name = "FL_Pause"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	--[[ Above the shop and the loadout screen, which are on the settings layer:
	     the pause menu is what a player reaches for to get OUT of one of those,
	     so it must never end up behind one. ]]
	gui.DisplayOrder = UITheme.DisplayOrder.Pause
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")
	trove:add(gui)

	local layer = ScaleLayer.new(gui, "Scaled")
	local scrim = Widgets.scrim(layer, PANEL.Scrim)
	trove:connect(scrim.Activated, stepBack)

	panel = Widgets.frame(layer, "Panel", COLOR.Background, 1)
	--[[ Top-anchored, and placed by layoutStack below rather than pinned to the
	     middle. The panel is not the only thing on this screen — PAUSED and its
	     line sit above it — and centring the panel alone is what pushed those two
	     into the top of it on anything short. ]]
	panel.AnchorPoint = Vector2.new(0.5, 0)
	panel.Position = UDim2.fromScale(0.5, 0)
	local rows = 0
	for _, definition in ENTRIES do
		rows += if definition.side == "Right" then 0 else 1
	end
	panel.Size = UDim2.fromOffset(PANEL_WIDTH, rows * (ENTRY_HEIGHT + ENTRY_GAP) - ENTRY_GAP)

	--[[
		Above the panel, stacked, and measured in the units this layer is drawn in.

		── THE BUG THIS REPLACES ───────────────────────────────────────────────
		The title's Y was computed from `camera.ViewportSize.Y` — REAL pixels —
		while every other number in a ScaleLayer is a REFERENCE pixel. The two
		agree at exactly one scale, 1.0, which is a 900-tall window: the size the
		layout was authored against and the size it was checked at.

		Everywhere else they diverge. On a 1080p desktop the scale is 1.2, so the
		reference viewport is 900 and the code used 1080 — putting the title's
		bottom edge at 338 when the panel's top edge is at 268. The word PAUSED
		was drawn seventy pixels INSIDE the panel, over the RESUME row.

		Dividing by the scale is the whole fix: `ScaleLayer.getFactor()` is the
		number that converts one to the other, and it is the same call the panels
		already use to size themselves against a viewport.

		── AND THEY ARE STACKED RATHER THAN BOTH ANCHORED TO THE PANEL ─────────
		The subtitle was anchored by its TOP, one margin above the panel — which
		put a seventeen-pixel line of text seven pixels inside it. Both are
		anchored by their bottom edge now and each sits above the one below it, so
		the gap between them is a gap rather than an accident of two independent
		sums.

		── RE-RUN ON RESIZE ────────────────────────────────────────────────────
		It used to be resolved once, at build. A window that changed size — or a
		phone that rotated — kept a position computed for the old one, which on
		the one screen whose entire job is to be reachable is the wrong thing to
		get lazy about.
	]]
	--[[ Behind PAUSED and its line, as wide as the menu under them. A break's
	     countdown has this very place on the HUD, and its number stood in the
	     middle of THE ROUND IS STILL RUNNING. ]]
	local plate = Widgets.frame(layer, "Plate", COLOR.Background, 0.08)
	plate.AnchorPoint = Vector2.new(0.5, 0)
	Widgets.round(plate, SHAPE.Tile)

	local function layoutStack()
		local camera = Workspace.CurrentCamera
		local factor = ScaleLayer.getFactor()
		local referenceY = if camera and factor > 0 then camera.ViewportSize.Y / factor else 0

		local titleHeight = TEXT.Display + 6
		local subtitleHeight = TEXT.Body
		local gap = LAYOUT.ElementGap
		local margin = LAYOUT.ScreenMargin
		local panelHeight = panel.Size.Y.Offset

		--[[
			What fits, dropped in order of how little it says.

			The clamp this replaces pushed each label DOWN to a floor of its own
			height plus the margin, which is right about the top of the screen and
			says nothing about the panel: on a phone held sideways the menu is 376
			tall in a 520-tall reference viewport, leaving 72 above it, and PAUSED
			needs 82. So both labels were floored into the top of the menu they
			label, and the screenshot is the title printed through RESUME.

			The subtitle goes first because it is a mood line. PAUSED is what the
			screen IS, and it is the last thing to go — after which the menu is
			still a menu with RESUME at the top of it, which is legible on its
			own.
		]]
		local showSubtitle = true
		local showTitle = true
		local stack = titleHeight + gap + subtitleHeight + margin + panelHeight
		if referenceY > 0 and stack + margin * 2 > referenceY then
			showSubtitle = false
			stack = titleHeight + margin + panelHeight
		end
		if referenceY > 0 and stack + margin * 2 > referenceY then
			showTitle = false
			stack = panelHeight
		end

		--[[ The whole stack is centred, not the panel. Two things that are drawn
		     as one composition should be balanced as one — and it is also what
		     makes the arithmetic above true, because a panel centred on its own
		     leaves less room above it than the stack needs and no way to say so. ]]
		local y = math.max((referenceY - stack) * 0.5, margin)

		local top = y

		title.Visible = showTitle
		subtitle.Visible = showSubtitle

		if showTitle then
			--[[ The anchor is the BOTTOM edge of each label, which is why every
			     position here is the running total AFTER its own height. ]]
			title.Position = UDim2.new(0.5, 0, 0, y + titleHeight)
			y += titleHeight
		end
		if showSubtitle then
			y += gap
			subtitle.Position = UDim2.new(0.5, 0, 0, y + subtitleHeight)
			y += subtitleHeight
		end
		if showTitle or showSubtitle then
			y += margin
		end
		panel.Position = UDim2.new(0.5, 0, 0, y)
		plate.Visible = y > top
		plate.Position = UDim2.new(0.5, 0, 0, top - margin)
		-- As far from the first of the entries as they are from each other.
		plate.Size = UDim2.fromOffset(PANEL_WIDTH, y - top + margin - ENTRY_GAP)
	end

	title = Widgets.label(layer, "Title", FONT.Stencil, TEXT.Display, COLOR.TextPrimary)
	title.AnchorPoint = Vector2.new(0.5, 1)
	title.Size = UDim2.new(0.8, 0, 0, TEXT.Display + 6)
	title.TextXAlignment = Enum.TextXAlignment.Center
	title.Text = "PAUSED"

	subtitle = Widgets.label(layer, "Subtitle", FONT.Body, TEXT.Small, COLOR.TextDim)
	subtitle.AnchorPoint = Vector2.new(0.5, 1)
	subtitle.Size = UDim2.new(0.8, 0, 0, TEXT.Body)
	subtitle.TextXAlignment = Enum.TextXAlignment.Center

	layoutStack()
	--[[ A window is resized about as often as it is created, so this is a signal
	     rather than a frame loop. ]]
	local camera = Workspace.CurrentCamera
	if camera then
		trove:connect(camera:GetPropertyChangedSignal("ViewportSize"), layoutStack)
	end

	local row = 0
	for index, definition in ENTRIES do
		row += if definition.side == "Right" then 0 else 1
		buildEntry(index, definition, row)
	end
	buildAsk()

	buildButton()
end

-- ── public API ──────────────────────────────────────────────────────────────

function PauseController:isOpen(): boolean
	return state.open
end

--[[ Whether the corner button may be drawn. Called by whatever is suppressing
     the HUD, on the same footing as it hides the touch pad. ]]
function PauseController:setButtonVisible(value: boolean)
	state.allowed = value ~= false
	--[[ The main menu handing input back while THIS screen is still up (a round
	     starting under it) re-enabled the gun, the crosshair, prompts and the
	     touch pad behind the pause menu. Take the suppression over until it
	     closes. ]]
	if state.open and state.allowed then
		state.suppressed = false
		setSuppressed(true)
	end
	refreshButton()
end

--[[ Not over SETTINGS, whoever asks. A row there may be waiting for a key, and P
     and a pad's View button are both keys: the one that was meant for the row
     opened this on top of it. Over any other panel it led to, it is the way back
     to the list. That one goes, unless it is REQUISITIONS at the ready gate,
     which is not this one's to put away. ]]
function PauseController:open()
	if state.open or cutsceneRunning() or panelIsOpen("SettingsController") then
		return
	end
	local visit = state.visit
	state.visit = nil
	local lead = visit and LEADS[visit]
	if lead and says(lead.name, lead.up) and not says(lead.name, "leavesControls") then
		callController(lead.name, lead.close)
	end
	putUp(visit)
	UiSound.play(AudioConfig.UI.MenuConfirm)
end

function PauseController:close()
	if not state.open then
		return
	end
	letGo()
	UiSound.play(AudioConfig.UI.MenuBack)
end

--[[ One of its entries, as if it had been pressed. For a key that opens the same panel
     while the list is up. ]]
function PauseController:choose(id: string)
	if state.open then
		press(id)
	end
end

--[[ The solo pause for somebody else's screen: HOW TO PLAY has it from SETTINGS too, with no
     list behind it. ]]
function PauseController:holdRound(who: string, wanted: boolean)
	setHold(who, wanted)
end

function PauseController:toggle()
	if state.open then
		self:close()
	else
		self:open()
	end
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

function PauseController:init()
	build()
end

function PauseController:start()
	--[[ The grant lands a round trip after the ask, so the line is rewritten when
	     it arrives rather than guessed at when the menu opened. It also catches
	     the pause being lifted OUT from under an open menu — a second player
	     whose game has loaded does exactly that — where the overlay would
	     otherwise go on claiming the game was stopped while the horde moved
	     behind it. That one is heard as well, over SETTINGS and the rest too: they are being
	     eaten behind a page they took for a pause, and on a phone the line is not there. ]]
	trove:connect(Workspace:GetAttributeChangedSignal(GA.Paused), function()
		state.lifted = Workspace:GetAttribute(GA.Paused) ~= true
			and next(holds) ~= nil
			and roundIsOn()
			and #Players:GetPlayers() > 1
		if state.lifted then
			UiSound.play(AudioConfig.UI.ObjectiveChange)
		end
		if state.open then
			refreshSubtitle()
		end
	end)
	--[[ And who the pause is waiting for. Asked for again too: somebody else going
	     is when it can first be had, and this may have been open since their screen
	     stood still. Deferred, because somebody leaving is still in the list. ]]
	for _, signal in { Players.PlayerAdded, Players.PlayerRemoving } do
		trove:connect(signal, function()
			task.defer(function()
				if next(holds) ~= nil then
					sendPause(true)
				end
				if state.open then
					refreshSubtitle()
				end
			end)
		end)
	end

	trove:connect(UserInputService.InputBegan, function(input: InputObject, processed: boolean)
		--[[ P closes it before the processed guard: the overlay is focused while it
		     is up, so its own presses arrive marked processed. ]]
		if state.open then
			if input.KeyCode == Enum.KeyCode.P then
				PauseController:close()
			end
			return
		end
		if processed then
			return
		end
		--[[ P, and only P, on the press. Not Escape and not Start: both open Roblox's
		     own menu, whatever a game does with them. ]]
		if input.KeyCode == Enum.KeyCode.P then
			PauseController:open()
		end
	end)
	trove:add(WayBack.on(gui, stepBack))

	--[[
		The pad's view button, on RELEASE rather than on press.

		It is also the modifier for the gamepad ability layer — hold it and the
		face buttons become ability slots — and a button that is a modifier cannot
		fire its own verb on the press, because at that moment nobody knows yet
		whether it is a tap or a hold. See the ABILITY LAYER note in
		InputController for why the view button is the only pad input that can
		afford this: the pause menu is the one thing on a controller where a
		fifth of a second is invisible, which it is not on SHOVE or the next weapon.

		A tap opens the menu. A hold does not, whether or not an ability was
		chosen — somebody who held it, looked at their cards and let go has
		decided against, and answering that with a pause menu is worse than doing
		nothing.
	]]
	trove:connect(UserInputService.InputEnded, function(input: InputObject, processed: boolean)
		if state.open or processed or input.KeyCode ~= Enum.KeyCode.ButtonSelect then
			return
		end
		-- A walrus's View button breathes fire (the Special verb); it does not
		-- also pause the game.
		if player:GetAttribute(Attributes.Player.IsWalrus) == true then
			return
		end
		local controller = Registry.find("InputController")
		if controller and typeof(controller.consumedLayerTap) == "function" then
			local ok, consumed = pcall(controller.consumedLayerTap, controller)
			if ok and consumed then
				return
			end
		end
		PauseController:open()
	end)

	--[[
		CameraController re-applies LockFirstPerson on every survivor state change
		— being downed, revived or respawned — and LockFirstPerson pins the cursor
		to the middle of the screen, which used to leave Resume unclickable under
		an open pause menu.

		It was a deferred re-take racing CameraController's handler for the same
		signal. CameraController now stands down entirely while any screen holds
		the mouse, so the cursor is never taken back from under this one; this
		re-asserts the free camera without the race, and is idempotent.
	]]
	trove:connect(player:GetAttributeChangedSignal(PA.State), function()
		if state.open then
			FreeCursor.take(restore)
			-- Going down (or getting up) behind the menu changes its warning.
			refreshSubtitle()
		end
	end)
	trove:connect(Workspace:GetAttributeChangedSignal(GA.RoundState), function()
		if state.open then
			refreshSubtitle()
		end
	end)

	trove:connect(RunService.Heartbeat, look)
	trove:connect(RunService.Heartbeat, stepAsk)
	--[[ And as soon as a panel it led to goes, so that nothing is drawn between the two.
	     Deferred, because the panel is still in the middle of closing. ]]
	for _, lead in LEADS do
		local screen = player.PlayerGui:FindFirstChild(BEHIND[lead.name] or "FL_Settings")
		if screen then
			trove:connect(screen:GetPropertyChangedSignal("Enabled"), function()
				if state.visit then
					task.defer(look)
				end
			end)
		end
	end

	refreshButton()
end

function PauseController:destroy()
	setSuppressed(false)
	claimCursor(false)
	table.clear(entries)
	trove:destroy()
end

Registry.register("PauseController", PauseController)

return PauseController
