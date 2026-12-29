--!nonstrict
--[[
	VaultController — the number pad, and the documents you read to fill it in.

	Two screens on one panel, because they are two halves of one activity: you
	read a security report, you walk to the keypad, you type what you worked
	out. Sharing a panel means they share the suppression, the cursor and the
	touch sizing, and there is exactly one way in and one way out of both.

	── TWO ROUTES ──────────────────────────────────────────────────────────────
	The keypad serves the vault and Campaign's light towers. The vault's route
	is the one it always had: openKeypad, SubmitVaultCode, VaultCodeResult and
	the VaultSolved watcher, none of which ever touch a tower's pad. A tower's
	comes through openPad from TowerPuzzleController, with a spec saying what
	the pad reads and where a code goes, and its answers come back through
	padResult. Both pads take the keyboard's digits, Enter and Backspace.

	── IT KNOWS NOTHING ────────────────────────────────────────────────────────
	This file cannot tell you whether a code is right. It has never seen the
	answer, the generated values or the order — none of those exist outside
	PuzzleService. What it has is four digits the player typed and a remote to
	send them up, and every word it displays afterwards came back down.

	That is not a precaution bolted on, it is the reason the keypad can be a
	client screen at all. Opening it grants nothing, typing in it grants nothing,
	and a client that deleted this file entirely would be exactly as far from the
	loot as one that kept it.

	── THE DOCUMENT READER IS A CONVENIENCE, NOT THE CLUE ──────────────────────
	The clue is printed on the prop, in the world, where a player finds it by
	looking at things. This draws the same string bigger, because a security
	badge is four inches across and a phone is not a magnifying glass. It reads
	the text off an attribute the server wrote — the same string it painted onto
	the surface — so the two can never disagree.
]]

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local Enums = require(Shared.Enums)
local EconomyConfig = require(Shared.Config.EconomyConfig)
local GameModeConfig = require(Shared.Config.GameModeConfig)
local AudioConfig = require(Shared.Config.AudioConfig)
local PuzzleConfig = require(Shared.Config.PuzzleConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Trove = require(Shared.Util.Trove)
local UITheme = require(Shared.Config.UITheme)

local BoardPieces = require(script.Parent.BoardPieces)
local ClueGuide = require(script.Parent.ClueGuide)
local ClueLine = require(script.Parent.ClueLine)
local FreeCursor = require(script.Parent.FreeCursor)
local GamepadFocus = require(script.Parent.GamepadFocus)
local ScaleLayer = require(script.Parent.ScaleLayer)
local TouchLayout = require(script.Parent.TouchLayout)
local UiSound = require(script.Parent.UiSound)
local WayBack = require(script.Parent.WayBack)
local Widgets = require(script.Parent.Widgets)

local COLOR = UITheme.Color
local FONT = UITheme.Font
local LAYOUT = UITheme.Layout
local PANEL = UITheme.Panel
local SHAPE = UITheme.Shape
local TEXT = UITheme.TextSize

local GA = Attributes.Game
local PA = Attributes.Player
local PUZZLE = Attributes.Puzzle

--[[ States a panel cannot survive — see the PA.State watch in start(). Held
     here rather than in both files because the keypad and the generator panel
     are the same screen in two shapes and this is the same answer. ]]
local SHUT_STATES: { [string]: boolean } = {
	[Enums.SurvivorState.Incapacitated] = true,
	[Enums.SurvivorState.LedgeHanging] = true,
	[Enums.SurvivorState.Pinned] = true,
	[Enums.SurvivorState.Dead] = true,
	[Enums.SurvivorState.Spectating] = true,
}

local player = Players.LocalPlayer

local PANEL_WIDTH = 460
local PANEL_HEIGHT = 520
--[[ The document panel is wider and taller: it is holding a page of typed
     report, and reflowing that into a keypad's footprint is how a clue becomes
     unreadable on the platform least able to spare the pixels. ]]
local DOC_WIDTH = 560
local DOC_HEIGHT = 560

--[[ A page's own margin, wider than a panel's. Type that starts ten pixels from
     the edge of a sheet reads as a text box; type with a real margin around it
     reads as something that was printed. ]]
local DOC_MARGIN = 20

--[[
	The page, and the ink on it.

	Deliberately the one surface in this interface that is not a screen. Every
	other panel in this game is dark chrome with light type on it because every
	other panel IS an interface — a shop, a loadout, a keypad. This one is a
	sheet of paper somebody left behind, and the entire reason a document works
	as a clue is that the player believes that. Ink on paper is most of the
	belief.
]]
local PAPER = Color3.fromRGB(224, 214, 192)
local PAPER_SHADE = Color3.fromRGB(191, 179, 155)
local INK = Color3.fromRGB(32, 28, 24)
local INK_FADED = Color3.fromRGB(104, 93, 78)

--[[
	And the other thing a clue can be, which is a screen.

	One of the Backrooms' four documents is a dead television, and opening a CRT
	message as a sheet of cream paper would undo on this panel exactly the
	distinction the prop makes in the world. A clue that names its own ink is
	saying it is not paperwork; the page follows it.

	Two colours rather than one for the same reason the paper has two: a flat
	rectangle is a UI surface, and a tube is darker at its edges than at its
	centre.
]]
local SCREEN = Color3.fromRGB(17, 21, 19)
local SCREEN_SHADE = Color3.fromRGB(9, 12, 11)

--[[
	How far out of focus the world goes behind an open page.

	Below the main menu's 26 on purpose. The menu is a place you have LEFT the
	round to stand in; this is opened in the middle of one, with a horde
	somewhere behind you, and burying the world entirely turns a moment of
	reading into a moment of blindness. Enough that the eye stops trying to track
	movement out there, not so much that the room stops existing.
]]
--[[
	The face a document is written in, from the name the server sent, defaulting
	to the typewriter.

	Forgiving on purpose, the same way the server's own copy is: a font name is a
	string against a list Roblox owns and occasionally grows, and a build that
	does not have SpecialElite should open the note in the wrong face rather than
	leave the player looking at a blank page.
]]
local function fontFrom(name: any): Enum.Font
	if typeof(name) ~= "string" then
		return Enum.Font.Code
	end
	-- pcall'd: indexing an Enum with a name it lacks throws rather than
	-- returning nil, so the fallback below was never reached.
	local ok, font = pcall(function()
		return (Enum.Font :: any)[name]
	end)
	return if ok and typeof(font) == "EnumItem" then font else Enum.Font.Code
end

local READER_BLUR = 18
local BLUR_INFO = TweenInfo.new(UITheme.Motion.Normal, UITheme.Motion.Easing, UITheme.Motion.EasingDirection)

--[[
	The smallest this panel is allowed to be, and why it is allowed to shrink at
	all.

	Every other modal in this folder clamps itself to the viewport — the shop,
	settings, career, codes, the leaderboard, the loadout, play, requisition —
	and these two, the keypad and the generator panel, were the only ones that
	did not. They set a fixed 460x520, or 560x560 for a document, and on a screen
	shorter than that the header and the CLOSE go off the top and the bottom of
	it.

	Which is not a hypothetical shape of screen. Reference pixels are real pixels
	divided by the scale factor, the factor floors at 0.75, and a phone held
	sideways is about 390 real pixels tall — 520 reference — against a keypad
	that asks for 576 with the touch row added. These are the two panels a player
	opens WHILE PLAYING, on the platform least able to spare the pixels, and they
	were the two that never checked.

	The floor is the chrome plus a body worth having rather than a round number,
	so it cannot be lowered into a panel whose contents have negative height.
]]
local PANEL_MIN_WIDTH = 300
local PANEL_MIN_HEIGHT = 340

--[[ How long the vault line stays up. Longer than a callout because it is the
     payoff for ten minutes of reading, and shorter than an announcement because
     the horde has not stopped for it. ]]
local VAULT_LINE_SECONDS = 5

--[[ Shorter than the vault line: a clue landing is news, not the payoff, and
     four of them over ten minutes should not each hold the subtitle bar. ]]
local CLUE_LINE_SECONDS = 3

--[[
	The clue counter. Its own small card rather than a line in the objective,
	because the objective is rewritten on every wave edge and a side objective
	that got overwritten by "WAVE 4" would be a counter nobody could rely on.

	── IT LIVES DOWN THE LEFT NOW ──────────────────────────────────────────────
	It was top-centre, at the literal number 96, which is INSIDE the wave block —
	the round clock and its pips are 22 + 84 tall before a modifier — so it drew
	straight through the round's own lines and through the objective under them.
	Putting it in the centre stack fixed the collision and left four cards queuing
	down the middle of the screen, which is a lot of furniture over the one part
	of the view a player is actually shooting into.

	So it moved to the left column, under the orders card, where nothing else
	draws until the survivor panels at the bottom. The centre is back to the round
	block, the objective and whatever is transient. OrdersController is ASKED
	where it ends rather than the number being copied — see its getBottom. And
	TouchLayout is asked how far down it may come: on a phone the panels stand
	right under it, and they win.
]]
--[[ Two lines under the count rather than one.

     The refusals this card carries are sentences — "COLLECT THE FIRST CLUE
     FIRST", "Wrong generator, find the first one!" — and as wide as this column
     is, half of them do not fit on one row. They used to truncate, which turned
     the one message whose whole job is to name the thing you are missing into a
     message that names most of it.

     It is as wide as the orders card above it (TouchLayout.cardWidth). A column
     of two cards that do not agree on where their right edge is reads as two
     things that happen to be near each other rather than as one column. ]]
local TRACKER_HEIGHT = 68
local TRACKER_LINES = 2
-- The count's own line, down to where the lines under it start, and what is left under the last.
local TRACKER_HEAD = 6 + TEXT.Body + 4
local TRACKER_FOOT = 5
local TRACKER_FLASH = 1.6
local TRACKER_IDLE = 0.45
-- And while it says what comes next, which is to be read at a glance.
local TRACKER_GUIDE = 0.12
local TRACKER_LIVE = 0.0

--[[ Where this card starts: under the orders card.

     OrdersController owns every conditional in that Y — Roblox's chrome inset,
     the scale factor it is divided by, whether the profile has landed and the
     card is on screen at all, and how much of itself a phone's has room for —
     so it is asked. Falling back to the plain screen margin means a build with
     the orders card removed still puts this somewhere sane rather than at zero,
     under the platform's own buttons. ]]
local function trackerTop(): number
	local top = LAYOUT.ScreenMargin
	local orders = Registry.find("OrdersController")
	if orders and typeof(orders.getBottom) == "function" then
		local ok, bottom = pcall(orders.getBottom, orders)
		if ok and typeof(bottom) == "number" then
			top = bottom
		end
	end
	return top + LAYOUT.ElementGap
end

local READOUT_HEIGHT = 64
local STATUS_HEIGHT = TEXT.Small + 6
-- Where the keys start under them: past the bed the keys lie in, which reaches out that far (BoardPieces.bed).
local GRID_TOP = READOUT_HEIGHT + LAYOUT.ElementGap + STATUS_HEIGHT + LAYOUT.ElementGap + BoardPieces.Gap

--[[ The pad, row by row, exactly as it reads on a real one. "C" clears and "E"
     enters; both are drawn with words rather than symbols because a glyph on a
     keypad is a thing players guess at. ]]
local KEYS = {
	{ "1", "2", "3" },
	{ "4", "5", "6" },
	{ "7", "8", "9" },
	{ "CLR", "0", "ENTER" },
}

--[[ The keyboard on the pad: both rows of digits and Enter. Backspace is the way
     back as well (see start), so it is not one of these. ]]
local TYPED: { [Enum.KeyCode]: string } = {
	[Enum.KeyCode.Zero] = "0",
	[Enum.KeyCode.One] = "1",
	[Enum.KeyCode.Two] = "2",
	[Enum.KeyCode.Three] = "3",
	[Enum.KeyCode.Four] = "4",
	[Enum.KeyCode.Five] = "5",
	[Enum.KeyCode.Six] = "6",
	[Enum.KeyCode.Seven] = "7",
	[Enum.KeyCode.Eight] = "8",
	[Enum.KeyCode.Nine] = "9",
	[Enum.KeyCode.KeypadZero] = "0",
	[Enum.KeyCode.KeypadOne] = "1",
	[Enum.KeyCode.KeypadTwo] = "2",
	[Enum.KeyCode.KeypadThree] = "3",
	[Enum.KeyCode.KeypadFour] = "4",
	[Enum.KeyCode.KeypadFive] = "5",
	[Enum.KeyCode.KeypadSix] = "6",
	[Enum.KeyCode.KeypadSeven] = "7",
	[Enum.KeyCode.KeypadEight] = "8",
	[Enum.KeyCode.KeypadNine] = "9",
	[Enum.KeyCode.Return] = "ENTER",
	[Enum.KeyCode.KeypadEnter] = "ENTER",
}

--[[ How long a pad sits on its success before it closes itself: long enough
     to read ACCESS GRANTED or PANEL UNLOCKED, short enough not to stand
     between a player and the next thing. ]]
local GRANT_DWELL = 1.1

--[[ How long after a digit came off Backspace still only rubs out: a run of
     presses is somebody clearing the pad, and the one past the last digit is
     not them leaving it. ]]
local ERASE_RUN = 0.6

local VaultController = {}

local trove = Trove.new()

local gui: ScreenGui
local panel: Frame
local title: TextLabel
local closeButton: TextButton
local keypadBody: Frame
local docBody: Frame
local readout: TextLabel
local statusLabel: TextLabel
local docText: TextLabel
--[[ The sheet's own tone, kept because it is what actually carries the colour:
     the body is white and this gradient tints it, so switching a page between
     paper and screen is one assignment rather than three. ]]
local docAge: UIGradient
local docEdge: UIStroke

--[[ In Lighting rather than in the ScreenGui, because that is where a
     post-process effect goes. Owned by the trove so a client teardown cannot
     leave the world blurred with nothing on screen to explain it. ]]
local blur: BlurEffect
local blurTween: Tween? = nil
local keyButtons: { [string]: TextButton } = {}
local keyGrid: Frame
local keyTrove = Trove.new()
-- What the keys were drawn for: the grid's width and height, and the scale of the screen.
local keysFit = Vector3.zero

local trackerGui: ScreenGui
local trackerCard: CanvasGroup
local trackerCount: TextLabel
local trackerLine: TextLabel
local trackerNotes: TextLabel

--[[ The panel's OWN restore slot. FreeCursor's contract: these screens nest, so
     a shared one would have an inner panel hand back an outer panel's camera. ]]
local restore = {}

--[[ How far from a page, in studs, it is put away, and how much further than where it was
     opened for one opened from about there (Interaction.Range). ]]
local PAPER_REACH = 12
local PAPER_STEP = 4
-- Two things this close together, in seconds, are one press heard twice.
local SAME_PRESS = 0.1

local state = {
	open = false,
	mode = "",
	--[[ Whose keypad is up: "vault" (openKeypad) or "tower" (openPad); the
	     spec it was opened with (digits, heading, status, done, denied, blur,
	     submit) and the instance it was opened on. Cleared on close. ]]
	route = "",
	spec = nil :: any,
	target = nil :: Instance?,
	--[[ The document that is up, when it was opened, and how far from it, in studs, puts it
	     away: see leftBehind. Cleared on close. ]]
	paper = nil :: PVInstance?,
	paperAt = 0,
	paperReach = 0,
	--[[ What stands under a page that was opened from the notes (openKept), or nil: a
	     page with one is held in the hand, and walking does not put it away. ]]
	foot = nil :: GuiObject?,
	-- This client sent a code and is waiting on the answer; see VaultSolved.
	submitted = false,
	-- ACCESS GRANTED is already up; the second of the two signals is a no-op.
	granted = false,
	--[[ What the player has typed, as a string of digits. A string rather than a
	     number so a leading zero survives — 0832 is a perfectly good code and a
	     number would silently make it 832. ]]
	input = "",
	-- When Backspace last took a digit off it, by os.clock(). See the way back in start.
	erasedAt = -math.huge,
	digits = 4,
	--[[ Absolute server-time stamp the keypad will take another answer at, from
	     the server. Never a countdown: the client subtracts its own clock, so it
	     cannot drift and cannot arrive stale. `retryFor` is the keypad it came
	     from: one machine's wait is not another's. ]]
	retryAt = 0,
	retryFor = nil :: Instance?,
	suppressed = false,
	--[[ Absolute clock the counter stops being bright at, or 0. It sits faded
	     the rest of the time: a permanent panel at the top of the screen for a
	     side objective is a panel in the way of the horde. ]]
	flashUntil = 0,
	-- A refusal is on the card, in place of the instruction. See sayRefusal.
	refusing = false,
	-- What comes next, in a Classic round (ClueGuide), and whether all of it is behind them.
	guide = nil :: any,
	done = false,
	--[[ Where the counter's card was last laid out from and down to, so the loop
	     that follows the column writes nothing while neither moves, and how tall
	     that made it. ]]
	trackerTop = -1,
	trackerFloor = -1,
	trackerHeight = 0,
	--[[ The size the panel ASKED for, kept so a rotation or a window resize can
	     re-clamp against the new viewport rather than against whatever it was
	     shrunk to last time. ]]
	wantWidth = 0,
	wantHeight = 0,
}

-- ── helpers ─────────────────────────────────────────────────────────────────

--[[ Asked of InputController rather than of the device, because the scheme is
     what the player is DRIVING with — a phone in a dock with a pad attached is
     not a touch player, and the pad is what decides how big a button has to
     be. Same check every other panel makes. ]]
local function isTouch(): boolean
	local input = Registry.find("InputController")
	if not input or typeof(input.isTouchScheme) ~= "function" then
		return false
	end
	local ok, touch = pcall(input.isTouchScheme, input)
	return ok and touch == true
end

--[[ Whether the main menu is up. Same three lines every panel in this folder
     carries, and for the same reason: a panel opened OVER the menu must not
     hand the round back when it closes. ]]
local function menuIsOpen(): boolean
	local menu = Registry.find("MainMenuController")
	if not menu or typeof(menu.isOpen) ~= "function" then
		return false
	end
	local ok, open = pcall(menu.isOpen, menu)
	return ok and open == true
end

--[[ Whether the escape cutscene has the screen, asked as the pause menu asks
     it. Neither page opens over one. The keypad cannot be asked for then (the
     interact prompt is off), but a clue's page comes down a round trip after
     the press that found it and can land in the flight: drawn over the shot,
     with the reader's blur over every shot after it, or, once the cutscene
     lifts this screen, open where nobody can see it, holding the cursor and a
     gamepad's focus. The clue still counts and the counter still moves; the
     page is there to read again afterwards. ]]
local function cutsceneRunning(): boolean
	local cutscene = Registry.find("CutsceneController")
	if not cutscene or typeof(cutscene.isRunning) ~= "function" then
		return false
	end
	local ok, running = pcall(cutscene.isRunning, cutscene)
	return ok and running == true
end

local function callController(name: string, method: string, ...: any)
	local controller = Registry.find(name)
	if controller and typeof(controller[method]) == "function" then
		pcall(controller[method], controller, ...)
	end
end

--[[ Everything the world takes back while a panel is up. Not the muted trigger: that is
     REQUISITIONS' at the ready gate, which stays up under a page out of the notes, and
     nothing here ever mutes anything. ]]
local function setSuppressed(value: boolean)
	if state.suppressed == value then
		return
	end
	state.suppressed = value
	-- With PAUSED over this they are off for it as well, and its to give back.
	local pause: any = Registry.find("PauseController")
	if not value and pause and pause:isOpen() then
		return
	end
	callController("InputController", "setEnabled", not value)
	callController("CrosshairController", "setVisible", not value)
	callController("PromptController", "setEnabled", not value)
	callController("TouchController", "setVisible", not value)
end

local function serverNow(): number
	return Workspace:GetServerTimeNow()
end

-- ── drawing ─────────────────────────────────────────────────────────────────

--[[ The four boxes. Drawn as characters with a space between rather than as
     four framed cells, because a keypad readout is a line of digits and four
     boxes is a form. ]]
local function refreshReadout()
	local shown = {}
	for index = 1, state.digits do
		table.insert(
			shown,
			string.sub(state.input, index, index) ~= "" and string.sub(state.input, index, index)
				or "\226\128\162"
		)
	end
	readout.Text = table.concat(shown, "   ")
end

local function setStatus(text: string, color: Color3)
	statusLabel.Text = text
	statusLabel.TextColor3 = color
end

-- What the pad says while it waits. A light tower's is the code itself, so it is not dim.
local function setWaiting()
	local spec = state.spec or {}
	setStatus(
		tostring(spec.status or ""),
		if state.route == "tower" then COLOR.TextPrimary else COLOR.TextSecondary
	)
end

--[[ Refuses input while the server says to wait, and says how long. The pad is
     not disabled — a player who keeps typing during a lockout is told the same
     thing again, which is better than a dead panel that looks broken. ]]
local function waitingFor(): number
	return math.max(state.retryAt - serverNow(), 0)
end

local function press(key: string)
	--[[ Nor once it says the lock is open: it is closing itself, and an ENTER
	     here (a second tap, a key held down) would send the code again and
	     paint CHECKING over the success. ]]
	if state.mode ~= "keypad" or state.granted then
		return
	end
	local spec = state.spec or {}

	if key == "CLR" then
		state.input = ""
		refreshReadout()
		setWaiting()
		UiSound.play(AudioConfig.UI.MenuBack)
		return
	end

	-- Backspace, from the keyboard: the last digit off. The pad itself has only CLR.
	if key == "BACK" then
		if state.input ~= "" then
			state.input = string.sub(state.input, 1, -2)
			refreshReadout()
			UiSound.play(AudioConfig.UI.MenuHover)
		end
		return
	end

	if key == "ENTER" then
		local remaining = waitingFor()
		if remaining > 0 then
			setStatus(string.format("WAIT %ds", math.ceil(remaining)), COLOR.Danger)
			UiSound.play(AudioConfig.UI.MenuBack)
			return
		end
		if #state.input ~= state.digits then
			setStatus(string.format("%d DIGITS", state.digits), COLOR.Danger)
			UiSound.play(AudioConfig.UI.MenuBack)
			return
		end
		--[[ Sent and then forgotten, wherever the spec sends it (the vault's
		     SubmitVaultCode, or a tower's TowerPuzzleAct). The panel does not
		     decide anything about what it just sent, and does not clear the
		     readout until an answer comes back — a code that vanished the
		     instant you pressed ENTER is a code you cannot check you typed
		     correctly. ]]
		if typeof(spec.submit) ~= "function" then
			return
		end
		state.submitted = true
		spec.submit(state.input)
		setStatus("CHECKING\226\128\166", COLOR.TextDim)
		UiSound.play(AudioConfig.UI.MenuConfirm)
		return
	end

	if #state.input >= state.digits then
		return
	end
	if state.input == "" and state.route == "tower" and not state.submitted then
		setWaiting() -- after WRONG CODE: whoever types it again has to read it again
	end
	state.input ..= key
	refreshReadout()
	UiSound.play(AudioConfig.UI.MenuHover)
end

--[[
	Fits the counter's card between the orders card and whatever stands at the
	foot of the column, the survivors' health bars or the ability cards over them.

	With room it is the card it always was: the count, and two lines under it. In a Classic
	round they are the guide's: what comes next with an arrow to it, and what that is.
	With less, which is a phone smaller than any this was tested on, or one with a
	controller clipped to it and two abilities on screen, the lines go first. A
	refusal then takes the count's line as well while it is up: which clue comes
	first is worth more, for those two seconds, than how many are left.
]]
local function layoutTracker()
	local screen = TouchLayout.now()
	local size = TouchLayout.smallText(screen)
	local line = size + 2
	local top, floor = trackerTop(), TouchLayout.columnFloor()
	state.trackerTop = top
	state.trackerFloor = floor

	local room = floor - LAYOUT.ElementGap - LAYOUT.BorderThickness - top
	local lines = math.clamp(math.floor((room - TRACKER_HEAD - TRACKER_FOOT) / line), 0, TRACKER_LINES)
	local height = if lines == TRACKER_LINES
		then math.min(TRACKER_HEIGHT, room)
		else TRACKER_HEAD + lines * line + TRACKER_FOOT
	local guided = state.guide ~= nil and not state.refusing
	-- What is under the count for it: both its lines, the sentence, or not even that.
	local under = room - TRACKER_HEAD - TRACKER_FOOT
	local both, bare = under >= ClueLine.Row + line, under < ClueLine.Row
	if guided and not both then
		height = (if bare then TRACKER_FOOT else TRACKER_HEAD) + ClueLine.Row + TRACKER_FOOT
	end
	state.trackerHeight = height
	trackerCard.Position = UDim2.fromOffset(LAYOUT.ScreenMargin, top)
	trackerCard.Size = UDim2.fromOffset(TouchLayout.cardWidth(screen), height)

	local whole = state.refusing and lines < TRACKER_LINES
	trackerCount.Visible = not whole and not (guided and bare)
	trackerNotes.Visible = trackerCount.Visible
	trackerLine.Visible = not guided
	if guided then
		ClueLine.layout(
			LAYOUT.PanelPadding,
			if bare then TRACKER_FOOT else TRACKER_HEAD,
			TouchLayout.cardWidth(screen) - LAYOUT.PanelPadding * 2,
			size,
			both
		)
	else
		ClueLine.hide()
	end
	trackerLine.TextSize = size
	trackerLine.Position = UDim2.fromOffset(LAYOUT.PanelPadding, if whole then TRACKER_FOOT else TRACKER_HEAD)
	trackerLine.Size = UDim2.new(
		1,
		-LAYOUT.PanelPadding * 2,
		0,
		line * (if whole then math.floor((height - TRACKER_FOOT * 2) / line) else lines)
	)
end

--[[
	Redraws the counter from the two attributes the server publishes.

	Hidden entirely when no puzzle is armed, which is two maps out of three and
	the whole lobby — a 0/4 counter on a map with no clues in it would be an
	objective the player can never satisfy.
]]
local function refreshTracker()
	local total = tonumber(Attributes.get(Workspace, GA.CluesTotal, 0)) or 0
	local found = tonumber(Attributes.get(Workspace, GA.CluesFound, 0)) or 0
	local label = tostring(Attributes.get(Workspace, GA.TrackerLabel, "") or "")

	--[[
		Up while the server says there is something to say.

		This used to hide on VaultSolved, which was right when there was one
		puzzle: the vault opening ends the objective — nothing left to count, and
		the room is the one you are standing at.

		It is wrong for the generator kind, where powering the fifth machine is
		not the end of anything. The team still has to cross the map to the loot
		room, and the card saying POWERED 5/5 / GET TO THE LOOT ROOM beside the
		arrow is the most useful thing on the screen at that moment rather than
		the least.

		So the SERVER decides, by clearing the label when it means "we are done
		here". One rule, and the map that wants each behaviour gets it without
		this file knowing which map it is on.
	]]
	local wanted = total > 0 and label ~= ""
	--[[ In a Campaign round the light towers are the job. This stood beside them in the
	     same orange from the first second (GENERATORS 0/5, POWER THEM IN ORDER), and on a
	     phone it was the only order on the screen before every wave. There it comes up once
	     the team has done the first of its things, in grey; the things themselves say what
	     they are to whoever walks up to one. ]]
	local aside = Workspace:GetAttribute(GA.Mode) == GameModeConfig.Modes.Campaign
	if aside and found <= 0 then
		wanted = false
	end
	-- They have been to the open room, and there is nothing left to say about it.
	if state.done then
		wanted = false
	end
	trackerGui.Enabled = wanted
	state.refusing = false
	if not wanted then
		return
	end
	--[[ Re-placed on every refresh rather than once at build. The orders card
	     above it appears when the profile lands, a second or two into a round,
	     and a counter that was placed before that sits in the gap where the card
	     was going to be. ]]
	layoutTracker()

	--[[
		The noun and the instruction come off the server, the numbers off the
		attributes beside them.

		This card counts whatever the map's side objective counts — clues on
		Clinton, generators on Zombieville — and the numbers are identical in both
		cases. The WORDS are not, and "CLUES 3/5" on a map with no clues in it is
		a counter that lies about what the player is doing. Working out which
		puzzle is armed on the client would mean four clients deriving a fact the
		server already holds; see Attributes.Game.TrackerLabel.

		Clinton's own wording is unchanged. It just arrives from somewhere else.

		With the guide up the line under it already names the thing, FIND CLUE 2, and this
		says what the things are for. The Backrooms count boxes, and what there is to find
		first is papers: 0/4 over FIND CLUE 4 would say that three of them did not count. The
		server's own line has the papers, once the first is read (PuzzleService.trackFuses).
	]]
	local title = if state.guide then PuzzleConfig.Guide.Title else label
	local hint = tostring(Attributes.get(Workspace, GA.TrackerHint, "") or "")
	if state.guide and state.guide.id == "loot.clue" and label == "FUSE BOXES" and found <= 0 then
		trackerCount.Text = if string.find(hint, "%d/%d") then hint else title
	else
		trackerCount.Text = string.format("%s  %d/%d", title, found, total)
	end
	-- And that what has been read can be read again, once anything has.
	local notes = Registry.find("NotesController")
	trackerNotes.Text = if notes then notes:getInvitation() else ""
	trackerLine.Text = hint
	if found >= total then
		trackerCount.TextColor3 = COLOR.HealthGood
		trackerLine.TextColor3 = COLOR.AccentBright
	else
		trackerCount.TextColor3 = if aside then COLOR.TextSecondary else COLOR.AccentBright
		trackerLine.TextColor3 = COLOR.TextSecondary
	end
end

--[[ Brightens the card for a moment, on a change the player caused. Fired for a
     collection and for a refusal alike: both are answers to something they just
     did, and both are worth looking up for. ]]
local function flashTracker()
	state.flashUntil = os.clock() + TRACKER_FLASH
	TweenService:Create(trackerCard, TweenInfo.new(0.12), { GroupTransparency = TRACKER_LIVE }):Play()
end

-- How see-through the card is while nothing has just happened.
local function idle(): number
	return if state.guide then TRACKER_GUIDE else TRACKER_IDLE
end

-- What comes next, on the card for as long as there is something: see ClueGuide.
local function stepGuide()
	local step, done = ClueGuide.read(), ClueGuide.isDone()
	-- By what it is about, too: what the card counts is another thing for a paper and for a box.
	local now, before = step and step.id, state.guide and state.guide.id
	if now ~= before or done ~= state.done then
		state.guide, state.done = step, done
		if state.flashUntil <= 0 then
			trackerCard.GroupTransparency = idle()
		end
		-- A refusal that is up stays for its moment; the flash's end draws the card again.
		if not state.refusing then
			refreshTracker()
		end
	end
	state.guide = step
	if step and trackerGui.Enabled and not state.refusing then
		ClueLine.step(step)
	end
end

--[[ The only per-frame work in this file, and it does almost nothing on almost
     every frame: it ends a flash, and it keeps the card under the one above it.
     A tween cannot schedule its own reversal without a second tween that would
     fight the first when two clues are picked up a second apart. ]]
--[[ The size this panel can actually have, given the screen it is on. The same
     clamp every other modal in this folder makes, against the same reference
     viewport — real pixels over the scale factor, because everything inside a
     ScaleLayer is authored in reference space and mixing the two is its own
     bug. ]]
local function fitPanel(width: number, height: number): (number, number)
	local camera = Workspace.CurrentCamera
	local factor = ScaleLayer.getFactor()
	local viewport = if camera and factor > 0 then camera.ViewportSize / factor else nil
	local room = LAYOUT.ScreenMargin * 2
	local w = math.min(width, math.max((if viewport then viewport.X else width) - room, PANEL_MIN_WIDTH))
	local h = math.min(height, math.max((if viewport then viewport.Y else height) - room, PANEL_MIN_HEIGHT))
	return w, h
end

--[[
	The keys, for a pad `width` by `height`. They are laid out in the screen's own pixels
	(BoardPieces), so they are drawn again when it is another size or another screen,
	and at no other time.
]]
local function drawKeys(width: number, height: number)
	local w = width - LAYOUT.PanelPadding * 2
	local h = height - PANEL.HeaderHeight - LAYOUT.PanelPadding * 2 - GRID_TOP
	local fit = Vector3.new(w, h, ScaleLayer.getFactor())
	if fit == keysFit then
		return
	end
	keysFit = fit
	keyTrove:clean()
	table.clear(keyButtons)
	for _, child in keyGrid:GetChildren() do
		child:Destroy()
	end

	local sheet = BoardPieces.sheet(keyGrid, w, h)
	sheet:bed()
	local columns = sheet:cells(sheet.width, #KEYS[1])
	local rows = sheet:cells(sheet.height, #KEYS)
	for row, keys in KEYS do
		for column, name in keys do
			local across, down = columns[column], rows[row]
			local key = sheet:key(keyTrove, "Key" .. name, across.at, down.at, across.size, down.size)
			key.label.Text = name
			key.label.Font = FONT.Numeric
			key.label.TextSize = TEXT.Heading * sheet.unit
			--[[ ENTER and CLR are words, not numerals, so they get the body face
			     at a smaller size — a four-letter word in the numeric display face
			     overflows a square button on a phone. ]]
			if name == "ENTER" or name == "CLR" then
				key.label.Font = FONT.Heading
				key.label.TextSize = TEXT.Body * sheet.unit
				key.label.TextColor3 = if name == "ENTER" then COLOR.AccentBright else COLOR.TextSecondary
			end
			-- The one that sends it.
			if name == "ENTER" then
				key.paint(COLOR.Accent)
			end
			keyTrove:connect(key.button.Activated, function()
				press(name)
			end)
			keyButtons[name] = key.button
		end
	end
end

--[[ Re-applied rather than set once, because a phone rotates and a window
     resizes while a panel is open. Compared before assigning, so the frames
     where nothing moved cost two math.min calls. ]]
local function applyPanelSize()
	if not panel or not state.open then
		return
	end
	local w, h = fitPanel(state.wantWidth, state.wantHeight)
	local wanted = UDim2.fromOffset(w, h)
	if panel.Size ~= wanted then
		panel.Size = wanted
		Widgets.fitTitle(title, title.Text, w, state.mode == "document")
		if state.mode == "keypad" then
			drawKeys(w, h)
			-- A controller's place was on a key that has just gone.
			GamepadFocus.capture(keyButtons["5"] or closeButton)
		end
	end
end

local function stepTracker()
	--[[ Cheap, and it is the only place that notices a phone being turned
	     sideways with the keypad open. Same argument the tracker's own
	     re-placement below makes: recomputing costs nothing on a frame where
	     nothing moved, and it is correct for every cause including the ones
	     nobody has thought of. ]]
	applyPanelSize()

	--[[
		Follow the orders card above and the health bars below, by comparing
		rather than by listening.

		Its top moves for four different reasons — the profile landing and the
		card appearing a second into the round, a phone's card opening for a
		moment, Roblox's chrome inset changing, and the viewport resizing under a
		ScaleLayer — and its floor whenever a survivor joins or leaves. Recomputing
		costs a few function calls and two compares on a frame where nothing
		moved, and it is correct for every cause including the ones nobody has
		thought of yet.

		Only while the card is up: a hidden counter has nothing to place.
	]]
	if
		trackerGui.Enabled
		and (trackerTop() ~= state.trackerTop or TouchLayout.columnFloor() ~= state.trackerFloor)
	then
		layoutTracker()
	end
	stepGuide()

	if state.flashUntil > 0 and os.clock() >= state.flashUntil then
		state.flashUntil = 0
		TweenService:Create(trackerCard, TweenInfo.new(0.5), { GroupTransparency = idle() }):Play()
		--[[ And back to what the counter normally says. A refusal is written
		     straight over that line, and without this "COLLECT THE FIRST CLUE
		     FIRST" would still be sitting there ten minutes later — long after
		     the player collected it — because nothing else was going to rewrite
		     the line until somebody found something. ]]
		refreshTracker()
	end
end

-- ── build ───────────────────────────────────────────────────────────────────

local function buildKeypad(parent: Instance)
	keypadBody = Widgets.frame(parent, "Keypad", COLOR.Panel, 1)
	keypadBody.Position = UDim2.fromOffset(LAYOUT.PanelPadding, PANEL.HeaderHeight + LAYOUT.PanelPadding)
	keypadBody.Size =
		UDim2.new(1, -LAYOUT.PanelPadding * 2, 1, -(PANEL.HeaderHeight + LAYOUT.PanelPadding * 2))
	keypadBody.Visible = false

	-- What has been typed, in a window like a cash register's.
	local window = Widgets.frame(keypadBody, "Window", BoardPieces.Hollow, 0)
	window.Size = UDim2.new(1, 0, 0, READOUT_HEIGHT)
	Widgets.edge(window, SHAPE.Tile)
	readout = Widgets.label(window, "Readout", FONT.Numeric, TEXT.Display, COLOR.AccentBright)
	readout.Size = UDim2.fromScale(1, 1)
	readout.TextXAlignment = Enum.TextXAlignment.Center

	statusLabel = Widgets.label(keypadBody, "Status", FONT.Heading, TEXT.Small, COLOR.TextSecondary)
	statusLabel.Position = UDim2.fromOffset(0, READOUT_HEIGHT + LAYOUT.ElementGap)
	statusLabel.Size = UDim2.new(1, 0, 0, STATUS_HEIGHT)
	statusLabel.TextXAlignment = Enum.TextXAlignment.Center

	keyGrid = Widgets.frame(keypadBody, "Grid", COLOR.Panel, 1)
	keyGrid.Position = UDim2.fromOffset(0, GRID_TOP)
	keyGrid.Size = UDim2.new(1, 0, 1, -GRID_TOP)
end

-- The page, with `foot` under it or the whole panel to itself.
local function layoutPage(foot: GuiObject?)
	local under = if foot then foot.Size.Y.Offset + LAYOUT.ElementGap else 0
	docBody.Size =
		UDim2.new(1, -LAYOUT.PanelPadding * 2, 1, -(PANEL.HeaderHeight + LAYOUT.PanelPadding * 2 + under))
end

local function buildDocument(parent: Instance)
	--[[ White, and coloured entirely by the gradient below. A UIGradient
	     multiplies the background it sits on, so leaving the body at full
	     brightness is what lets one assignment repaint the whole sheet. ]]
	docBody = Widgets.frame(parent, "Document", Color3.new(1, 1, 1), 0)
	docBody.Position = UDim2.fromOffset(LAYOUT.PanelPadding, PANEL.HeaderHeight + LAYOUT.PanelPadding)
	layoutPage(nil)
	docBody.Visible = false
	docEdge = Widgets.edge(docBody, SHAPE.Tile, PAPER_SHADE)

	--[[ Dirtier toward the bottom than the top. A flat rectangle of cream is a UI
	     colour; paper that is darker where it has been held is a thing that has
	     been somewhere. Parented to the sheet, so it tones the sheet and not the
	     words — a UIGradient colours the object it sits on and never its
	     children. ]]
	docAge = Instance.new("UIGradient")
	docAge.Color = ColorSequence.new(PAPER, PAPER_SHADE)
	docAge.Rotation = 90
	docAge.Parent = docBody

	local scroller = Widgets.scroller(docBody, "Page")
	scroller.Position = UDim2.fromOffset(DOC_MARGIN, DOC_MARGIN)
	scroller.Size = UDim2.new(1, -DOC_MARGIN * 2, 1, -DOC_MARGIN * 2)
	scroller.AutomaticCanvasSize = Enum.AutomaticSize.Y
	--[[ The theme's bar is a pale stroke chosen to read on a dark panel, and on
	     cream it is very nearly invisible — on the one panel in the game whose
	     content is long enough for the bar to matter. ]]
	scroller.ScrollBarImageColor3 = INK_FADED

	--[[ The typewriter face and near-black ink on off-white, because this is a
	     photocopy of a form and not a screen. It is the one place in the
	     interface that deliberately does not look like the rest of it. ]]
	docText = Widgets.label(scroller, "Text", FONT.Body, TEXT.Body, INK)
	docText.Font = Enum.Font.Code
	docText.Size = UDim2.new(1, -PANEL.ScrollBarWidth, 0, 0)
	docText.AutomaticSize = Enum.AutomaticSize.Y
	docText.TextXAlignment = Enum.TextXAlignment.Left
	docText.TextYAlignment = Enum.TextYAlignment.Top
	docText.TextWrapped = true
	--[[ A quarter of a line of extra leading. Single-spaced monospace is a wall,
	     and a wall is what a player skips — which on this screen means skipping
	     the sentence the whole side objective is carried by. ]]
	docText.LineHeight = 1.25
end

--[[
	The clue counter.

	CLUES 2/4 while there is hunting left, and one line telling the team what to
	do about it — which at 4/4 is the only instruction that matters: the code
	door. A CanvasGroup so the whole card fades together; a Frame's transparency
	does not touch its children, so fading one would leave the numbers at full
	strength over a faded box.
]]
local function buildTracker()
	trackerGui = Instance.new("ScreenGui")
	trackerGui.Name = "FL_ClueTracker"
	trackerGui.ResetOnSpawn = false
	trackerGui.IgnoreGuiInset = true
	trackerGui.DisplayOrder = UITheme.DisplayOrder.Hud
	trackerGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	trackerGui.Enabled = false
	trackerGui.Parent = player:WaitForChild("PlayerGui")
	trove:add(trackerGui)

	local layer = ScaleLayer.new(trackerGui, "Scaled")

	trackerCard = Instance.new("CanvasGroup")
	trackerCard.Name = "Card"
	trackerCard.AnchorPoint = Vector2.new(0, 0)
	trackerCard.BackgroundColor3 = COLOR.Panel
	trackerCard.BackgroundTransparency = 0.3
	trackerCard.BorderSizePixel = 0
	trackerCard.GroupTransparency = TRACKER_IDLE
	trackerCard.Parent = layer
	Widgets.edge(trackerCard, SHAPE.Card)

	--[[ Left-aligned, like the orders rows above it. Centred text was right when
	     this card was centred on the screen and is wrong in a column: two cards
	     with their text starting in different places do not read as a column. ]]
	trackerCount = Widgets.label(trackerCard, "Count", FONT.Heading, TEXT.Body, COLOR.AccentBright)
	trackerCount.Position = UDim2.fromOffset(LAYOUT.PanelPadding, 6)
	trackerCount.Size = UDim2.new(1, -LAYOUT.PanelPadding * 2, 0, TEXT.Body + 2)
	trackerCount.TextXAlignment = Enum.TextXAlignment.Left

	-- At the count's other end: how the papers it counts are opened again.
	trackerNotes = Widgets.label(trackerCard, "Notes", FONT.Body, TEXT.Small, COLOR.TextPrimary)
	trackerNotes.Position = trackerCount.Position
	trackerNotes.Size = trackerCount.Size
	trackerNotes.TextXAlignment = Enum.TextXAlignment.Right

	-- Its size and its type are layoutTracker's, and so are the card's own.
	trackerLine = Widgets.label(trackerCard, "Line", FONT.Body, TEXT.Tiny, COLOR.TextSecondary)
	trackerLine.TextXAlignment = Enum.TextXAlignment.Left
	trackerLine.TextYAlignment = Enum.TextYAlignment.Top
	--[[ Wrapped rather than truncated, and truncated only if it overflows BOTH
	     rows — so a long refusal loses its tail instead of its point. ]]
	trackerLine.TextWrapped = true
	trackerLine.TextTruncate = Enum.TextTruncate.AtEnd
	ClueLine.build(trackerCard)
	layoutTracker()
end

local function build()
	gui = Instance.new("ScreenGui")
	gui.Name = "FL_Vault"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = UITheme.DisplayOrder.Settings
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")
	trove:add(gui)

	blur = Instance.new("BlurEffect")
	blur.Name = "FL_VaultReader"
	blur.Size = 0
	blur.Enabled = false
	blur.Parent = Lighting
	trove:add(blur)

	local layer = ScaleLayer.new(gui, "Scaled")
	local chrome = Widgets.panel(layer, trove, "SECURITY VAULT", function()
		VaultController:close()
	end, { whole = true })
	panel = chrome.frame
	-- Takes the presses that miss a key: let through, one between two of them reaches the scrim, which closes the pad.
	panel.Active = true
	title = chrome.title
	closeButton = chrome.close

	buildKeypad(panel)
	buildDocument(panel)
	buildTracker()
end

-- How far the player's body is from `prop`, or nothing without one.
local function farFrom(prop: PVInstance): number?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then (root.Position - prop:GetPivot().Position).Magnitude else nil
end

--[[ Whether the page that is up has been walked away from. The legs are the player's while
     they read, and a page that stayed was over the screen of somebody a Tank had found. ]]
local function leftBehind(): boolean
	local away = if state.paper then farFrom(state.paper) else nil
	return away ~= nil and away > state.paperReach
end

-- Whether `key` is what a prop is used with, wherever that has been moved to.
local function isUseKey(key: Enum.KeyCode): boolean
	local input = Registry.find("InputController")
	if input then
		for _, binding in input:getBindings() do
			if binding.action == "Interact" and table.find(binding.keys, key) then
				return true
			end
		end
	end
	return false
end

-- ── public ──────────────────────────────────────────────────────────────────

function VaultController:isOpen(): boolean
	return state.open
end

--[[
	Paper, or a screen.

	Driven by whether the clue named its own ink — see PuzzleConfig's ClueSlot.
	Paperwork does not, and gets the default page; the one clue in the game that
	is a dead television does, and gets a dark tube with its own glow on it.

	Both halves are set on every open rather than only on the change, because the
	panel is shared and the last thing it drew is not something this call should
	have to know.
]]
local function setPage(ink: any)
	--[[ A dark screen only for a BRIGHT ink. The dead television is the bright
	     one; the Backrooms wall marking is dark brown meant for a pale wall, and
	     drawing it on the CRT made it near-invisible. ]]
	local hasInk = typeof(ink) == "Color3"
	local screen = hasInk and (0.299 * ink.R + 0.587 * ink.G + 0.114 * ink.B) > 0.5
	if docAge then
		docAge.Color = if screen
			then ColorSequence.new(SCREEN, SCREEN_SHADE)
			else ColorSequence.new(PAPER, PAPER_SHADE)
	end
	docEdge.Color = if screen then BoardPieces.MetalDark else PAPER_SHADE
	docText.TextColor3 = if hasInk then ink else INK
end

--[[
	The world going out of focus behind the page.

	Asked for by name, and it is also the honest signal for what this screen
	already DOES: it has taken the cursor and the movement keys, so a world drawn
	sharp behind it is a world offering information the player cannot act on.

	Not while the main menu is up. That has a blur of its own and two BlurEffects
	stack — the sum is a smear rather than a depth of field — so the one panel
	that can legally open under the menu's suppression stays out of its way. The
	same test setSuppressed makes, for the same reason.
]]
local function setBlur(on: boolean)
	if not blur then
		return
	end
	if blurTween then
		blurTween:Cancel()
		blurTween = nil
	end

	local wanted = on and not menuIsOpen()
	if wanted then
		blur.Enabled = true
	end

	local tween = TweenService:Create(blur, BLUR_INFO, { Size = if wanted then READER_BLUR else 0 })
	blurTween = tween
	--[[ Switched off rather than left sitting at zero, because an enabled
	     BlurEffect is a full-screen pass whether or not it is blurring anything.
	     Only on a tween that RAN to the end: cancelled means something else has
	     taken this over and must be allowed to own Enabled. ]]
	local finished: RBXScriptConnection
	finished = tween.Completed:Connect(function(playback: Enum.PlaybackState)
		--[[ Its own connection, dropped as soon as it fires. A tween is
		     collectable once it has finished and nothing references it, and a
		     connection is a reference — this panel is opened and closed all round
		     and a handler left hanging off every tween it ever made is a slow
		     leak with no symptom until it has one. ]]
		finished:Disconnect()
		if blurTween == tween then
			blurTween = nil
		end
		if playback == Enum.PlaybackState.Completed and not wanted then
			blur.Enabled = false
		end
	end)
	tween:Play()
end

--[[ Shared by both entry points, because opening a screen is the same job
     whichever screen it is: size it, suppress the world, take the cursor, put a
     gamepad's focus somewhere it can act. Never while the escape cutscene
     plays (see cutsceneRunning); what a caller wrote into the page first is
     rewritten by the next open. `blur` false keeps the world sharp behind it:
     a light tower's note and pad are opened with a horde around the reader,
     and the round has not stopped for them. ]]
local function show(mode: string, width: number, height: number, heading: string, blur: boolean)
	if cutsceneRunning() then
		return
	end
	state.mode = mode
	state.open = true
	state.granted = false
	state.wantWidth = width
	state.wantHeight = height
	local fitWidth, fitHeight = fitPanel(width, height)
	panel.Size = UDim2.fromOffset(fitWidth, fitHeight)
	--[[ The heading against the width the panel got (Widgets.fitTitle): a
	     tower's LIGHT TOWER 2 · PANEL or a document's headline stops short of
	     CLOSE however narrow the screen makes the panel. A document's stops
	     short of CLOSE's whole button, which takes a gamepad's first focus
	     below: its highlight would otherwise sit over a headline's digit. ]]
	Widgets.fitTitle(title, heading, fitWidth, mode == "document")
	Widgets.thumbClose(closeButton, isTouch())
	if mode == "keypad" then
		drawKeys(fitWidth, fitHeight)
	end
	keypadBody.Visible = mode == "keypad"
	docBody.Visible = mode == "document"
	gui.Enabled = true

	--[[ Unless the menu already has it, like every other panel in this folder.
	     Suppressing unconditionally means the close below hands the round back
	     even when the main menu is still up over it. ]]
	setSuppressed(not menuIsOpen())
	setBlur(blur)
	FreeCursor.take(restore)
	--[[ A pad lands on a key rather than nowhere. Without this the keypad was
	     answerable only with a mouse, which on a console is the same as not being
	     answerable at all. ]]
	GamepadFocus.capture(if mode == "keypad" then keyButtons["5"] or closeButton else closeButton)
	UiSound.play(AudioConfig.UI.MenuConfirm)
end

--[[
	The keypad, on either route, from a spec: digits, heading, status (the line
	it reads while it waits, and after CLR), done and denied (what it says to
	an answer that brings no words of its own), blur (false keeps the world
	sharp) and submit(code), which sends what was typed. Refused while a page
	is open or the escape plays, before anything here is touched. A wait the
	server set on another keypad is not carried over to this one.
]]
local function openPadOn(route: string, target: Instance?, spec: any)
	if state.open or cutsceneRunning() or typeof(spec) ~= "table" then
		return
	end
	if target ~= state.retryFor then
		state.retryAt = 0
	end
	state.route = route
	state.spec = spec
	state.target = target
	state.digits = math.clamp(math.floor(tonumber(spec.digits) or 4), 1, 8)
	state.input = ""
	refreshReadout()
	-- A light tower's says the code, or where it is, and is read at arm's length on a phone.
	statusLabel.TextSize = if route == "tower" then TEXT.Body else TEXT.Small
	setWaiting()

	local height = if isTouch() then PANEL_HEIGHT + PANEL.RowHeightTouch else PANEL_HEIGHT
	show("keypad", PANEL_WIDTH, height, tostring(spec.heading or ""), spec.blur ~= false)
end

--[[ The pad's success: the words, the confirm, and the pad closing itself
     GRANT_DWELL later, if it is still the same pad (one opened inside the
     dwell is not shut by the old timer). ]]
local function grant(text: string)
	state.submitted = false
	state.granted = true
	setStatus(text, COLOR.HealthGood)
	UiSound.play(AudioConfig.UI.MenuConfirm)
	local route, target = state.route, state.target
	task.delay(GRANT_DWELL, function()
		if state.open and state.mode == "keypad" and state.route == route and state.target == target then
			VaultController:close()
		end
	end)
end

--[[ The server's answer to a code, on either route: the VaultCodeResult
     handler's for the vault, padResult's for a tower. A refusal keeps the
     panel open with the code still in the readout so the player can see what
     they typed; success closes it, because there is nothing left to type.
     Once the pad says it is open, nothing paints over that: the next answer
     to arrive (a second code, or the reply to a code the door had already
     opened for) is the same news or stale. A tower's success says what the
     server said (PANEL UNLOCKED, ALREADY DONE); the vault's is its own. ]]
local function answer(payload: any)
	local spec = state.spec or {}
	state.retryAt = tonumber(payload.retryAt) or 0
	state.retryFor = state.target
	state.submitted = false
	if state.granted then
		return
	end
	if payload.ok == true then
		local said = payload.reason
		grant(
			if state.route == "tower"
					and typeof(said) == "string"
					and said ~= ""
				then said
				else tostring(spec.done or "")
		)
		return
	end
	setStatus(tostring(payload.reason or spec.denied or ""), COLOR.Danger)
	state.input = ""
	refreshReadout()
	UiSound.play(AudioConfig.UI.MenuBack)
end

-- Where the vault's keypad sends a code: PuzzleService, the only thing that decides.
local function submitVaultCode(code: string)
	Remotes.Event.SubmitVaultCode:FireServer({ code = code })
end

--[[
	The keypad, from a player pressing the interact key on the vault door.

	Opening it is not an achievement and is not checked: the door is the thing
	that is locked, and it stays locked until PuzzleService says otherwise.
]]
function VaultController:openKeypad(keypad: Instance?)
	if Attributes.get(Workspace, GA.VaultSolved, false) == true then
		return
	end
	local step = ClueGuide.read()
	openPadOn("vault", keypad, {
		digits = tonumber(keypad and keypad:GetAttribute(PUZZLE.Digits)) or 4,
		heading = "SECURITY VAULT",
		-- What the card says while they walk up to it. It is behind this pad now, and dark.
		status = if step and step.id == "loot.code"
			then string.format(
				PuzzleConfig.Guide.CodePad,
				tostring(Attributes.get(Workspace, GA.ClueStepWord, ""))
			)
			else "ENTER SECURITY CODE",
		done = "ACCESS GRANTED",
		denied = "ACCESS DENIED",
		submit = submitVaultCode,
	})
end

--[[ The keypad on the tower route: Campaign's light tower junction box, from
     TowerPuzzleController, with the spec openPadOn describes. Its answers
     come back through padResult; the vault's remotes never see it. ]]
function VaultController:openPad(target: Instance?, spec: any)
	openPadOn("tower", target, spec)
end

-- Whether the tower route's keypad is up for `target`.
function VaultController:isOpenFor(target: Instance?): boolean
	return state.open
		and state.mode == "keypad"
		and state.route == "tower"
		and target ~= nil
		and state.target == target
end

--[[ What the tower pad open for `target` reads while it waits, now that it may have
     changed: somebody has found the note. An answer that is being read (WRONG CODE,
     the seconds of a lockout) stays until the pad is back to waiting. ]]
function VaultController:padSays(target: Instance?, text: string)
	local spec = state.spec
	if not self:isOpenFor(target) or not spec or spec.status == text then
		return
	end
	local waiting = statusLabel.Text == tostring(spec.status or "")
	spec.status = text
	if waiting and not state.granted then
		setWaiting()
	end
end

--[[ A tower's answer to a code (TowerPuzzleResult, act "code"), handed on by
     TowerPuzzleController: acted on only by the pad open for that box. ]]
function VaultController:padResult(target: Instance?, payload: any)
	if typeof(payload) ~= "table" or not self:isOpenFor(target) then
		return
	end
	answer(payload)
end

--[[ Closes the tower pad open for `target`, if it is. `solved`: somebody
     solved that box's puzzle. The box's tag can come down ahead of the reply,
     so a pad whose own code is still unanswered takes it as its success and
     says so before it closes, as the vault's VaultSolved watcher does. A pad
     already saying it closes on its own. ]]
function VaultController:closeFor(target: Instance?, solved: boolean?)
	if not self:isOpenFor(target) or state.granted then
		return
	end
	if solved and state.submitted then
		grant(tostring(state.spec.done or ""))
		return
	end
	self:close()
end

--[[
	A document, in a size a person can read.

	The text comes off the prop's own attribute, written by the server when it
	painted the surface. Reading it from the SurfaceGui's TextLabel instead would
	mean digging through a designer's instance tree by name, which breaks the
	first time somebody renames a part.

	`opts.blur` false keeps the world sharp behind the page (a light tower's
	note, read with the horde about).
]]
function VaultController:openDocument(clue: Instance?, opts: any?)
	if state.open or not clue then
		return
	end
	local text = clue:GetAttribute(PUZZLE.ClueText)
	if typeof(text) ~= "string" or text == "" then
		return
	end
	docText.Text = text
	docText.Font = fontFrom(clue:GetAttribute(PUZZLE.ClueFont))
	setPage(nil)
	if clue:IsA("PVInstance") then
		-- One read from as far as USE reaches does not go on the first step back.
		state.paper = clue
		state.paperReach = math.max(PAPER_REACH, (farFrom(clue) or 0) + PAPER_STEP)
	end
	state.paperAt = os.clock()
	show(
		"document",
		DOC_WIDTH,
		DOC_HEIGHT,
		tostring(clue:GetAttribute(PUZZLE.CluePrompt) or "DOCUMENT"),
		not (typeof(opts) == "table" and opts.blur == false)
	)
end

--[[
	A paper the team has read, from wherever its reader is standing now: the same page
	as on the wall, with NotesController's `foot` under it. The world stays sharp behind
	it, because this one is opened in the middle of things.

	Another one while it is up takes its place. Not over a keypad, a page off a wall or
	the escape: false, and nothing has changed.
]]
function VaultController:openKept(page: any, foot: GuiObject): boolean
	if (state.open and not state.foot) or cutsceneRunning() then
		return false
	end
	docText.Text = page.text
	docText.Font = fontFrom(page.font)
	setPage(page.ink)
	docText.Parent.CanvasPosition = Vector2.zero
	foot.AnchorPoint = Vector2.new(0.5, 1)
	foot.Position = UDim2.new(0.5, 0, 1, -LAYOUT.PanelPadding)
	foot.Parent = panel
	foot.Visible = true
	layoutPage(foot)
	if state.open then
		Widgets.fitTitle(title, page.headline, panel.Size.X.Offset, true)
		return true
	end
	state.foot = foot
	state.paperAt = os.clock()
	show("document", DOC_WIDTH, DOC_HEIGHT, page.headline, false)
	return true
end

-- Whether what is up is a page out of the notes.
function VaultController:isKeptOpen(): boolean
	return state.open and state.foot ~= nil
end

-- The ScreenGui of both screens, for what a controller's bumpers do on one (UI/TabKeys).
function VaultController:getScreen(): ScreenGui
	return gui
end

-- The notes have changed, and the counter says how they are opened.
function VaultController:refreshCounter()
	refreshTracker()
end

--[[
	Puts a refusal on the counter card, and lights it up.

	The counter is where this game says no about a side objective: it is already
	on screen, it is already about the objective, and it is already the thing the
	player glances at. A refusal in a modal would be a screen in front of
	somebody who has just been told to go somewhere else, and a refusal in the
	objective bar would be overwritten by the next wave edge.

	Called by GeneratorController, which owns a panel and deliberately does not
	open it for a refusal, and shaped so the vault's own out-of-order message
	could come through here too.
]]
function VaultController:sayRefusal(text: string)
	if typeof(text) ~= "string" or text == "" then
		return
	end
	--[[ Newlines folded to a dash: refusals are written two lines deep on the
	     server so a page could show one, and this card is a card. ]]
	trackerLine.Text = string.gsub(text, "\n", " \226\128\148 ")
	trackerLine.TextColor3 = COLOR.Danger
	state.refusing = true
	layoutTracker()
	flashTracker()
end

--[[ How tall the counter's card is, in ScaleLayer pixels, or 0 while it is not
     up. The orders card asks before it opens over it on a phone. ]]
function VaultController:getTrackerHeight(): number
	return if trackerGui and trackerGui.Enabled then state.trackerHeight else 0
end

function VaultController:close()
	if not state.open then
		return
	end
	state.open = false
	state.mode = ""
	state.route = ""
	state.spec = nil
	state.target = nil
	state.paper = nil
	if state.foot then
		state.foot.Visible = false
		state.foot = nil
		layoutPage(nil)
	end
	state.submitted = false
	state.granted = false
	gui.Enabled = false
	GamepadFocus.release(nil)
	FreeCursor.giveBack(restore)
	setSuppressed(false)
	setBlur(false)
	--[[ And the menu takes its suppression back, which this was the one panel
	     close in the folder that never asked for. Without it a keypad closed
	     over the main menu handed input to a round that is not running. ]]
	if menuIsOpen() then
		callController("MainMenuController", "reassertSuppression")
	end
	UiSound.play(AudioConfig.UI.MenuBack)
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

function VaultController:init()
	build()
end

function VaultController:start()
	--[[
		The round ending closes this, and nothing used to.

		Every other screen is torn down by the round leaving InProgress. This one
		listened only to its own four puzzle remotes, so a player standing at the
		keypad when the last survivor went down kept a full-screen panel over the
		results poster — holding the cursor and the input lock, and then handing
		both back to a round that no longer exists when they finally closed it.
	]]
	trove:connect(Workspace:GetAttributeChangedSignal(GA.RoundState), function()
		if state.open and Attributes.get(Workspace, GA.RoundState, "") ~= Enums.RoundState.InProgress then
			self:close()
		end
	end)

	--[[
		Going down closes it too, and nothing used to.

		The round-state watch above catches a round ENDING under an open panel;
		it does not catch the far commoner thing, which is one player being
		grabbed, shot down or killed while the round carries on around them. A
		panel at DisplayOrder.Settings draws OVER the incapacitated card and the
		death overlay, so a survivor pulled off a generator by a Hunter kept a
		full-screen puzzle over the one screen that tells them what happened to
		them — still holding the cursor and the input lock.

		The same five states the trigger refuses on, for the same reason: they
		are the ones where the player is not standing at the machine any more.
	]]
	trove:connect(player:GetAttributeChangedSignal(PA.State), function()
		if not state.open then
			return
		end
		if SHUT_STATES[Attributes.get(player, PA.State, "")] then
			self:close()
		end
	end)

	--[[ The server's answer, and the only thing that decides what this screen
	     says after ENTER (see answer). The vault's keypad only: a tower's pad
	     hears its own answers through padResult. ]]
	trove:connect(Remotes.Event.VaultCodeResult.OnClientEvent, function(payload: any)
		if
			typeof(payload) ~= "table"
			or not state.open
			or state.mode ~= "keypad"
			or state.route ~= "vault"
		then
			return
		end
		answer(payload)
	end)

	--[[
		The lock letting go, announced to everybody.

		Not just to whoever typed it. One player found the badge, another found
		the room sign, and a third worked out the order — the door opening is the
		moment all three of them were working towards, and a team that only hears
		about it from the person who happened to be standing at the pad has been
		told the wrong story about what they just did.
	]]
	trove:connect(Remotes.Event.VaultOpened.OnClientEvent, function(payload: any)
		if typeof(payload) ~= "table" then
			return
		end
		local who = payload.player
		local name = if typeof(who) == "Instance" and who:IsA("Player") then who.DisplayName else ""
		--[[ The sentence comes down with the event rather than being written
		     here, because there are two rooms now and only the server knows which
		     one just opened. A missing line falls back to the vault's, which is
		     the one this handler was written for. ]]
		local line = payload.line
		if typeof(line) ~= "string" or line == "" then
			line = "The vault is open. Take what you need."
		end
		callController("SubtitleController", "say", name, line, VAULT_LINE_SECONDS)
	end)

	--[[
		A clue the player just tried to pick up.

		Three answers, and each one puts something different on screen. Picked
		up: the document opens with its digit now legible, and the counter moves.
		Out of order: the counter says which one they should have found first and
		no page opens — a document full of redactions with no explanation reads as
		a bug. Already had it: the page opens and nothing else happens.
	]]
	trove:connect(Remotes.Event.ClueResult.OnClientEvent, function(payload: any)
		if typeof(payload) ~= "table" then
			return
		end
		refreshTracker()
		flashTracker()

		if payload.ok ~= true then
			VaultController:sayRefusal(tostring(payload.reason or "NOT YET"))
			UiSound.play(AudioConfig.UI.MenuBack)
			return
		end

		if typeof(payload.text) == "string" and payload.text ~= "" and not state.open then
			docText.Text = payload.text
			--[[ A hazmat log and something scrawled on a wall are not the same
			     document, and opening both in one typeface is the reader quietly
			     saying they are. The face comes down with the text because the
			     config decides it and this screen only renders. ]]
			docText.Font = fontFrom(payload.font)
			setPage(payload.ink)
			show("document", DOC_WIDTH, DOC_HEIGHT, tostring(payload.headline or "DOCUMENT"), true)
		end
		if payload.repeated ~= true then
			UiSound.play(AudioConfig.UI.MenuConfirm)
		end
	end)

	--[[ Somebody else found one. The counter is the team's, so it moves on every
	     screen — the player three rooms away needs to know the hunt advanced and
	     that the next clue is somewhere they have not been. ]]
	trove:connect(Remotes.Event.ClueFound.OnClientEvent, function(payload: any)
		if typeof(payload) ~= "table" then
			return
		end
		refreshTracker()
		flashTracker()
		local who = payload.player
		if typeof(who) == "Instance" and who:IsA("Player") and who ~= player then
			callController(
				"SubtitleController",
				"say",
				who.DisplayName,
				string.format(
					"%s. %d of %d.",
					tostring(payload.prompt or "Got one"),
					payload.found,
					payload.total
				),
				CLUE_LINE_SECONDS
			)
		end
	end)

	trove:connect(Workspace:GetAttributeChangedSignal(GA.CluesFound), refreshTracker)
	trove:connect(Workspace:GetAttributeChangedSignal(GA.CluesTotal), refreshTracker)
	--[[ The words as well as the numbers. Both move — the hint changes when the
	     last clue lands and again when the generators finish — and a card that
	     redrew only on a count change would keep saying SEARCH THE BUILDING to a
	     team standing at the door. ]]
	trove:connect(Workspace:GetAttributeChangedSignal(GA.TrackerLabel), refreshTracker)
	trove:connect(Workspace:GetAttributeChangedSignal(GA.TrackerHint), refreshTracker)

	--[[ A beacon the player just lit, or could not, because somebody else was
	     quicker. Mostly here for the confirm. ]]
	trove:connect(Remotes.Event.BeaconResult.OnClientEvent, function(payload: any)
		if typeof(payload) ~= "table" then
			return
		end
		refreshTracker()
		flashTracker()
		if payload.ok ~= true then
			VaultController:sayRefusal(tostring(payload.reason or "NOT NOW"))
			UiSound.play(AudioConfig.UI.MenuBack)
			return
		end
		UiSound.play(AudioConfig.UI.MenuConfirm)
	end)

	--[[
		And somebody else's.

		Four survivors spread across Crossroads cannot see each other. They CAN see
		the fires — that is what the map is for — but a fire tells you a beacon is
		lit and not who lit it or how many are. This line is the callout nobody has
		to make.
	]]
	trove:connect(Remotes.Event.BeaconLit.OnClientEvent, function(payload: any)
		if typeof(payload) ~= "table" then
			return
		end
		refreshTracker()
		flashTracker()
		local who = payload.player
		if typeof(who) == "Instance" and who:IsA("Player") and who ~= player then
			callController(
				"SubtitleController",
				"say",
				who.DisplayName,
				string.format(
					"Beacon %s is lit. That's %s of %s.",
					tostring(payload.order),
					tostring(payload.lit),
					tostring(payload.total)
				),
				CLUE_LINE_SECONDS
			)
		end
	end)

	--[[
		A breaker the player just threw, or failed to.

		A refusal goes on the counter card rather than into a panel, because
		there is no panel — a fuse box is thrown or it is not, and the card is
		already on screen, already about this objective and already the thing the
		player glances at. It is also the ONLY thing they are told: the server is
		careful never to name the box that would have worked, and this screen has
		no way of knowing it either.
	]]
	trove:connect(Remotes.Event.FuseResult.OnClientEvent, function(payload: any)
		if typeof(payload) ~= "table" then
			return
		end
		refreshTracker()
		flashTracker()
		if payload.ok ~= true then
			VaultController:sayRefusal(tostring(payload.reason or "NOTHING HAPPENS"))
			UiSound.play(AudioConfig.UI.MenuBack)
			return
		end
		UiSound.play(AudioConfig.UI.MenuConfirm)
	end)

	--[[ And somebody else's. Four boxes in a maze of identical corridors is a
	     job a team splits up to do, and the counter moving is the only way the
	     other three learn that the sequence advanced — and, more usefully, that
	     the box they are standing at is no longer the one to try. ]]
	trove:connect(Remotes.Event.FusePowered.OnClientEvent, function(payload: any)
		if typeof(payload) ~= "table" then
			return
		end
		refreshTracker()
		flashTracker()
		local who = payload.player
		if typeof(who) == "Instance" and who:IsA("Player") and who ~= player then
			callController(
				"SubtitleController",
				"say",
				who.DisplayName,
				string.format(
					"Fuse box %s is live. %s of %s.",
					tostring(payload.order),
					tostring(payload.thrown),
					tostring(payload.total)
				),
				CLUE_LINE_SECONDS
			)
		end
	end)

	--[[ A generator powering is the same event as a clue landing, on the other
	     map: the team's counter moved, and everybody's card should say so and
	     flash. Handled here rather than in GeneratorController because this file
	     owns the card. ]]
	trove:connect(Remotes.Event.GeneratorPowered.OnClientEvent, function(payload: any)
		if typeof(payload) ~= "table" then
			return
		end
		refreshTracker()
		flashTracker()
		local who = payload.player
		if typeof(who) == "Instance" and who:IsA("Player") and who ~= player then
			callController(
				"SubtitleController",
				"say",
				who.DisplayName,
				string.format(
					"Generator %s online. %s of %s.",
					tostring(payload.order),
					tostring(payload.powered),
					tostring(payload.total)
				),
				CLUE_LINE_SECONDS
			)
		end
	end)
	trove:connect(RunService.Heartbeat, stepTracker)
	trove:connect(RunService.Heartbeat, function()
		if state.open and state.mode == "document" and leftBehind() then
			VaultController:close()
		end
	end)
	trove:add(TouchLayout.onChanged(layoutTracker))
	refreshTracker()

	--[[ The cash pile, which pays everybody at once — so everybody is told, not
	     just whoever reached it. ]]
	trove:connect(Remotes.Event.StockpileClaimed.OnClientEvent, function(payload: any)
		if typeof(payload) ~= "table" then
			return
		end
		local who = payload.player
		local name = if typeof(who) == "Instance" and who:IsA("Player") then who.DisplayName else ""
		callController(
			"SubtitleController",
			"say",
			name,
			--[[ "each", not "split" — the pile pays everybody the same amount and
			     saying otherwise would have the line contradict the number beside
			     it. ]]
			string.format("Cracked the stockpile. %s each.", EconomyConfig.format(payload.dollars or 0)),
			CLUE_LINE_SECONDS
		)
	end)

	--[[ Somebody else got it. The panel closes rather than sitting on a keypad
	     for a door that is already open — and the closing IS the notification,
	     because a player staring at a number pad is a player who was working on
	     exactly this. ]]
	--[[ The vault's keypad only: a light tower's pad is another lock, and the
	     vault opening says nothing about it. ]]
	trove:connect(Workspace:GetAttributeChangedSignal(GA.VaultSolved), function()
		if
			Workspace:GetAttribute(GA.VaultSolved) == true
			and state.open
			and state.mode == "keypad"
			and state.route == "vault"
		then
			--[[ Unless THIS client's code is the one that did it. The attribute
			     replicates ahead of the reply, so closing here meant the solver
			     never saw ACCESS GRANTED: the reply found the panel shut. ]]
			if state.granted then
				return
			end
			if state.submitted then
				grant(tostring(state.spec.done or ""))
			else
				VaultController:close()
			end
		end
	end)

	--[[ The keyboard types into the keypad, on either route (TYPED). Never
	     input the game already took, so a code typed into the chat stays in
	     the chat; and the weapon slots on the same keys stay quiet, since
	     InputController is switched off while a page is open (setSuppressed). ]]
	trove:connect(UserInputService.InputBegan, function(input: InputObject, processed: boolean)
		if processed or not state.open or state.mode ~= "keypad" then
			return
		end
		local key = TYPED[input.KeyCode]
		-- (Not under the list of PAUSED, which does not draw it: a code sent from there is one nobody answers.)
		if key and gui.Enabled then
			press(key)
		end
	end)

	--[[ The key that opened a page closes it, and not on the press that did: this hears
	     that one as well. ]]
	trove:connect(UserInputService.InputBegan, function(input: InputObject, processed: boolean)
		local reading = state.open and state.mode == "document" and os.clock() - state.paperAt >= SAME_PRESS
		if reading and not processed and isUseKey(input.KeyCode) then
			VaultController:close()
		end
	end)

	--[[ B closes, as on every other panel, and so does Backspace on a page or on a
	     pad with nothing typed. While there is a digit it takes that off. ]]
	trove:add(WayBack.on(gui, function(key: Enum.KeyCode)
		if key == Enum.KeyCode.Backspace and state.mode == "keypad" then
			if state.input ~= "" then
				state.erasedAt = os.clock()
				press("BACK")
				return
			end
			if os.clock() - state.erasedAt < ERASE_RUN then
				return
			end
		end
		VaultController:close()
	end))
end

function VaultController:destroy()
	keyTrove:destroy()
	trove:destroy()
	table.clear(keyButtons)
end

Registry.register("VaultController", VaultController)

return VaultController
