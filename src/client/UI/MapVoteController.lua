--!nonstrict
--[[
	MapVoteController — the map vote, as a desk of case files.

	It comes up at two moments: during the lobby's countdown, once somebody has
	chosen a mode (the idle vote), and after a round, over the scoreboard. Each
	map is a case file (UI/VoteCaseFile): the map's own card picture first, a
	strip with its name, its one line of loot or finale and a hand-cut tally,
	and YOUR PICK stamped on the one you chose. Behind them, the focused map's
	own wide picture (MapConfig's backdrop) fills the screen, faint, so the
	choice is between places rather than between words.

	The design rule is still that a vote must never feel like it ignored you:
	your own pick is stamped the moment you press, the marks and the bar under
	each file move the instant anyone votes, and the winner is announced rather
	than just happening (UI/VoteWinner, LAST TEN's beat).

	── WHERE THINGS GO ─────────────────────────────────────────────────────────
	UI/VoteBoardLayout decides, as arithmetic, from the screen this vote really
	has: its own ScreenGui's AbsoluteSize over the scale factor (UI/SafeArea),
	which on a notched phone already stops at the notch, with nothing above
	Roblox's top bar. It tries a header-and-footer shell and a side-column
	shell, one to three rows, and keeps whichever gives the photographs the
	most room. It runs when a vote opens and again whenever the screen changes
	size, the insets move or the player switches between mouse, touch and pad;
	a vote that is hidden just remembers to do it when it shows. The vote used
	to lay itself out once, from the camera's whole viewport, and that was the
	bug: a notch, a rotation or a resize left it wrong for the rest of the vote.

	What is behind the board does not stop at the notch. The ground, the
	picture, the scrims and the close cover hang over it to the edges of the
	glass (SafeArea.cover), and nothing that is read or pressed does.

	── ONE COUNTDOWN ───────────────────────────────────────────────────────────
	The lobby clock's chip steps aside while the vote is up (UI/LobbyClock), so
	the vote carries the lobby's time for as long as it is on screen. While
	that clock runs, the seconds beside the fuse are the lobby's own, from the
	fuse's arrival until CLEARING or LOADING take the slot — through an early
	settle, DECIDED and the result's hold too, because a vote that settles in
	four seconds holds its result while the lobby is still counting. The fuse
	burns to whichever ends first, the vote or the lobby. After a round, with
	no lobby clock, the seconds are the fuse's and go with it at the result.
	The vote ticks its own last five only then: under an idle vote LAST TEN is
	the lobby clock's only voice.

	Under a full panel the chip has the time and the seconds step aside until
	the panel goes: its scrim does not hide what is behind it.

	── THE OUTBREAK ON THE PAPER ───────────────────────────────────────────────
	The dossier slip in the side column carries an old QUARANTINE stamp in
	dried-blood ink: every map on the board is a sealed zone the team is
	choosing to walk into. It belongs to the world, not to the player, so it
	never moves and never re-stamps; the orange stamps (YOUR PICK, DECIDED,
	NEXT) are the live ones. It shows only where the slip is big enough for it
	(the side shell on a desktop or tablet), and the slip's lines start below
	it while it does.

	── WHO WRITES WHAT ─────────────────────────────────────────────────────────
	This file writes the screen, the ground, the ambient art, the vignette and
	the scrims, the header and footer words, the fuse, the seconds, DECIDED,
	the slip, the close cover and every NextSelection. A case file's insides
	are VoteCaseFile's, each card's own scale and the result's beats are
	VoteWinner's, and this file only calls them. At the result it hands every
	card to VoteCaseFile.resolve first and only then to VoteWinner, so the
	photo's tint has exactly one writer at a time.

	── REDUCE MOTION ───────────────────────────────────────────────────────────
	No rise, strike, slam, punch, push, drift or spark flicker: the screen fades
	in over Feel.ReducedFade with everything at rest, focus is colour only, the
	marks and stamps appear whole and a shortened vote jumps. The share bars'
	chase, the fuse shortening, every cue, the close fade and all the
	information stay.

	── KEPT FROM BEFORE ────────────────────────────────────────────────────────
	The Registry name and isOpen, dismiss and getDecided; the menu told through
	setVoteOpen on every show and hide; the vote's own FreeCursor claim; the
	pad captured on show and released on hide; the 0.4 s trailing send; a
	deadline that only ever moves earlier, but for somebody who comes into the
	short vote of a first round (onVoteUpdated); the close 0.35 s after the map
	reports Ready or at RESULT_HOLD; HIDE lasting until the next vote; MAIN
	MENU hiding and then opening the menu; and processed input, and input
	after the result, ignored. One RenderStepped drives all of it.
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local AudioConfig = require(Shared.Config.AudioConfig)
local Enums = require(Shared.Enums)
local GameModeConfig = require(Shared.Config.GameModeConfig)
local MapConfig = require(Shared.Config.MapConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Trove = require(Shared.Util.Trove)
local UITheme = require(Shared.Config.UITheme)

local FilmGrain = require(script.Parent.FilmGrain)
local FreeCursor = require(script.Parent.FreeCursor)
local GamepadFocus = require(script.Parent.GamepadFocus)
local Glyph = require(script.Parent.Glyph)
local ImageCheck = require(script.Parent.ImageCheck)
local LobbyClock = require(script.Parent.LobbyClock)
local MapDossier = require(script.Parent.MapDossier)
local MenuFeel = require(script.Parent.MenuFeel)
local PicturePatches = require(script.Parent.PicturePatches)
local SafeArea = require(script.Parent.SafeArea)
local ScaleLayer = require(script.Parent.ScaleLayer)
local UiMotion = require(script.Parent.UiMotion)
local UiSound = require(script.Parent.UiSound)
local VoteBoardLayout = require(script.Parent.VoteBoardLayout)
local VoteCaseFile = require(script.Parent.VoteCaseFile)
local VoteWinner = require(script.Parent.VoteWinner)
local WayBack = require(script.Parent.WayBack)
local Widgets = require(script.Parent.Widgets)

local BOARD = UITheme.VoteBoard
local COLOR = UITheme.Color
local FACE = UITheme.Face
local FEEL = UITheme.Feel
local OUTBREAK = UITheme.Outbreak
local TEXT = UITheme.TextSize

local CUE = AudioConfig.UI

local alpha = UiMotion.alpha
local lerp = UiMotion.lerp

local player = Players.LocalPlayer

--[[ How long the result stays up when nothing else closes it. The normal
     path is the map reporting itself loaded, which is faster and reads as
     progress; this is the backstop for a vote whose round never starts. Long
     enough to read the winner, short enough not to feel stuck. ]]
local RESULT_HOLD = 8

--[[ The server drops a cast inside 0.35 s of the last one it counted, so a
     quick change of mind stamped a file YOUR PICK that was never counted. The
     latest pick is sent on a trailing edge that respects that gap. ]]
local CAST_GAP = 0.4

-- The lobby's clock and the vote's are the same thing to a player when they end this close together.
local SAME_CLOCK = 3

--[[ The number keys, one per file. Nine, because a roster that grows past
     four maps should not quietly lose its keyboard. ]]
local KEYS = table.freeze({
	Enum.KeyCode.One,
	Enum.KeyCode.Two,
	Enum.KeyCode.Three,
	Enum.KeyCode.Four,
	Enum.KeyCode.Five,
	Enum.KeyCode.Six,
	Enum.KeyCode.Seven,
	Enum.KeyCode.Eight,
	Enum.KeyCode.Nine,
})

-- The title fills its row between these sizes (the phone's row is shorter).
local TITLE_MIN = 22
local TITLE_MAX = 54
local TITLE_MAX_COMPACT = 30

-- The dossier slip's paper margin, and how many lines the blurb may take.
local SLIP_PAD = 12
local SLIP_PAD_COMPACT = 8
local BLURB_LINES = 3

--[[ The ambient's drift is written in steps of this much of the screen:
     about half a pixel at 1080, so a picture that moves three pixels a second
     is not rewritten sixty times a second. ]]
local DRIFT_STEP = 0.0005

--[[ The QUARANTINE stamp's wear: ten transparency keys across the ink, at
     UITheme.Outbreak.StampWear degrees, on the word and on its outline alike,
     so the ink looks worn the same way all over. ]]
local WEAR = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0),
	NumberSequenceKeypoint.new(0.11, 0.35),
	NumberSequenceKeypoint.new(0.22, 0.1),
	NumberSequenceKeypoint.new(0.33, 0.5),
	NumberSequenceKeypoint.new(0.44, 0.15),
	NumberSequenceKeypoint.new(0.55, 0),
	NumberSequenceKeypoint.new(0.66, 0.4),
	NumberSequenceKeypoint.new(0.77, 0.2),
	NumberSequenceKeypoint.new(0.88, 0.05),
	NumberSequenceKeypoint.new(1, 0.3),
})

local MapVoteController = {}

local trove = Trove.new()
--[[ One vote's connections: its focus feel, made again for every vote and
     cleaned with it. ]]
local voteTrove = Trove.new()

local screen: ScreenGui
--[[ Everything build() makes, by name. A table rather than forty locals,
     because a module's top level is one Luau scope with a hard limit. ]]
local ui: { [string]: any } = {}
--[[ This vote's case files, in the server's option order. VoteWinner reads it
     at the result, so it is the same table for the life of the screen. ]]
local cards: { any } = {}
-- Every shell built, so no vote makes instances: this vote's first, the rest hidden.
local pool: { any } = {}
-- LAST TEN's winner beat (UI/VoteWinner), made in build() and stepped from update.
local winnerFx
-- The scratches and dust, under the header and the cards (UI/FilmGrain).
local grain
-- This vote's MenuFeel: focus from the mouse, the pad and a finger alike.
local feel
-- The last fit: every rect on the screen, in reference px.
local board

--[[ Owned here and written by FreeCursor. Its own table rather than a shared
     one, because the vote can open over the main menu — which has already
     taken the cursor — and a shared slot would have whichever closed first
     hand back the other's camera. ]]
local restore = {}

local lastCastSent = -math.huge
local castQueued = false

local state = {
	visible = false,
	--[[ This player pressed HIDE. Their vote still counts — the tally is the
	     server's — this only stops drawing the screen for them, and it clears
	     when a NEW vote starts because that is a new question. ]]
	dismissed = false,
	-- A MapVoteStarted has opened this vote and no result has closed it.
	live = false,
	endsAt = 0,
	duration = 1,
	myVote = "",
	tally = {} :: { [string]: number },
	voters = 0,
	winner = "",
	resolved = false,
	-- The winning map, from the result until the map loads or a new vote opens.
	decided = nil :: string?,
	--[[ When to close regardless of what the server does next (RESULT_HOLD),
	     and when to close after the map reported Ready; os.clock(), 0 for none. ]]
	closeAt = 0,
	readyAt = 0,
	closing = false,
	closeT = 0,
	-- "CLEARING" or "LOADING" while the next map loads, in the seconds' slot.
	loading = "",
	-- DECIDED is up: an early settle or the result.
	settled = false,
	-- The board wants laying out again the next time the screen shows.
	dirty = true,
	scheme = "Desktop",
	--[[ Something that has the pad was over the vote on the last frame drawn (see
	     update), and Roblox's own menu is open (MenuOpened and MenuClosed). ]]
	covered = false,
	robloxMenu = false,
	--[[ A round has been played on this server since this client arrived.
	     Until then the loaded map is only the server's default, which nobody
	     has played, so nothing is PLAYED LAST. ]]
	roundRan = false,
	-- Seconds since the vote opened, and the title's strike.
	t = 0,
	striking = false,
	heard = 0,
	--[[ How far the ground's fade-in has run. A vote that opens over one
	     still on screen starts it finished, so the ground never drops out. ]]
	groundT = 0,
	-- The fuse burning down to a shortened deadline: from where, and how long ago.
	fuseFraction = 1,
	shortenFrom = 1,
	shortenT = -1,
	-- The focused file, and the focus the ambient follows once it has rested.
	focused = nil :: any,
	pendingId = "",
	pendingAt = 0,
	restedId = "",
	ambientId = nil :: string?,
	ambientWinner = false,
	dossierId = nil :: string?,
	blurb = "",
	-- What is on screen, so nothing is written twice.
	shown = {} :: { [string]: any },
}

--[[ The two ambient labels and their cross-fade: `front` holds the current
     picture; a change hands the picture to the other label, which fades up
     while the old one fades out. ]]
local ambient = {
	front = 1,
	image = "",
	t = 0,
	duration = 0,
	from = { 1, 1 },
	target = { 1, 1 },
	shown = { 1, 1 },
	x = -1,
	y = -1,
}

-- ── small helpers ───────────────────────────────────────────────────────────

--[[ A label in one of the cold open's faces. Widgets.label takes an
     Enum.Font, so it is made in the body face and the FontFace laid over it. ]]
local function faceLabel(parent: Instance, name: string, face: Font, size: number, color: Color3): TextLabel
	local label = Widgets.label(parent, name, UITheme.Font.Body, size, color)
	label.FontFace = face
	return label
end

--[[ Roblox has no letter-spacing, so the kicker's is baked in: a space after
     every character. By UTF-8 character rather than by byte, so the middle
     dot survives it. ]]
local function tracked(text: string): string
	local spread = string.gsub(text, utf8.charpattern, "%0 ")
	return (string.gsub(spread, "%s+$", ""))
end

-- A value written only when it changes, keyed by what it is.
local function changed(key: string, value: any): boolean
	if state.shown[key] == value then
		return false
	end
	state.shown[key] = value
	return true
end

--[[ "Desktop", "Touch" or "Gamepad", from InputController; a touch screen
     with no mouse counts as touch before InputController has answered. ]]
local function currentScheme(): string
	local input = Registry.find("InputController")
	if input and typeof(input.getScheme) == "function" then
		local ok, scheme = pcall(input.getScheme, input)
		if ok and typeof(scheme) == "string" then
			return scheme
		end
	end
	return if UserInputService.TouchEnabled and not UserInputService.MouseEnabled then "Touch" else "Desktop"
end

--[[ Whether something that has the pad is over the vote right now: any full
     panel, by the one list UI/LobbyClock keeps, or Roblox's own menu. Asked
     once a frame while the vote is up (state.covered). ]]
local function coverOpen(): boolean
	return state.robloxMenu or LobbyClock.isCovered()
end

--[[ The map the last round was played on, or "" before this client has seen
     a round. A fresh server loads MapConfig.DefaultMap at boot, so
     FL_CurrentMap names a map before anybody has played it, and the first
     vote of every server used to stamp PLAYED LAST on it. The tie rule's
     line in the hint goes with the stamp: "another map" means another than
     the one marked. A player who joined after a round misses both, which is
     better than being told about a round that never happened. ]]
local function lastPlayed(): string
	if not state.roundRan then
		return ""
	end
	return tostring(Attributes.get(Workspace, Attributes.Game.CurrentMap, ""))
end

--[[ The mode the winner will be played in: the lobby's while the menu is open or it is
     counting down to one, the round's attribute otherwise. (After a win the menu is closed
     and somebody in it can have changed what comes next: the card went on saying CLASSIC.) ]]
local function votedMode(): string
	local mode = ""
	local menu = Registry.find("MainMenuController")
	if menu and typeof(menu.isOpen) == "function" and typeof(menu.getLobbyState) == "function" then
		local okOpen, open = pcall(menu.isOpen, menu)
		local ok, lobby = pcall(menu.getLobbyState, menu)
		if okOpen and ok and typeof(lobby) == "table" and typeof(lobby.mode) == "string" then
			local counting = lobby.awaitingChoice ~= true
				and lobby.inProgress ~= true
				and lobby.canStart == true
			if open == true or counting then
				mode = lobby.mode
			end
		end
	end
	if mode == "" then
		mode = tostring(Attributes.get(Workspace, Attributes.Game.Mode, ""))
	end
	return mode
end

-- And as its own title: CLASSIC, VERSUS, CAMPAIGN.
local function modeTitle(): string
	local mode = votedMode()
	local lines = MapDossier.mode(mode)
	return if lines then lines.title else string.upper(mode)
end

local function totalVotes(): number
	local total = 0
	for _, card in cards do
		total += tonumber(state.tally[card.id]) or 0
	end
	return total
end

-- ── the words ───────────────────────────────────────────────────────────────

-- Every file's marks, numeral and share bar from the server's tally.
local function refreshTallies()
	local total = totalVotes()
	for _, card in cards do
		local count = tonumber(state.tally[card.id]) or 0
		VoteCaseFile.setTally(card, count, if total > 0 then count / total else 0, card.id == state.myVote)
	end
end

--[[
	The words round the files: the kicker, the turnout and the hint, which in
	the TOP shell share the footer's one centre line with the focused map's
	blurb after them.

	The turnout counts the players present, exactly what the server's early
	settle counts, so "3 OF 4 VOTED" is the room and not the voters.
]]
local function refreshWords()
	if not board then
		return
	end
	--[[ Against other players a vote is no place in the round, and the card says what is, in the
	     words of the menu's own clock. A phone's has no kicker: there they take the narrow line
	     that says how many have voted. ]]
	local menu = Registry.find("MainMenuController")
	local apart = if menu and menu:mustPick()
		then GameModeConfig.modeTitle(votedMode(), true) .. " NEXT · PLAY TO JOIN"
		else nil
	local mode = modeTitle()
	ui.kicker.Text = tracked(apart or (if mode ~= "" then mode .. " · NEXT ROUND" else "NEXT ROUND"))

	ui.kicker.TextColor3 = if apart then COLOR.AccentBright else COLOR.TextDim

	local total = totalVotes()
	local turnout = if state.resolved
		then string.format("%d VOTE%s CAST", total, if total == 1 then "" else "S")
		else string.format("%d OF %d VOTED", total, #Players:GetPlayers())
	local alone = apart ~= nil and not board.kicker
	if alone then
		turnout = apart :: string
	end
	ui.turnout.TextColor3 = if alone then COLOR.AccentBright else COLOR.TextSecondary

	local scheme = state.scheme
	local count = #cards
	local hint
	if scheme == "Touch" then
		hint = "TAP A FILE"
	elseif scheme == "Gamepad" then
		hint = Glyph.forKeys({ Enum.KeyCode.ButtonA }, "Gamepad")
			.. " VOTE · "
			.. Glyph.forKeys({ Enum.KeyCode.ButtonB }, "Gamepad")
			.. " HIDE"
	elseif count > 1 then
		hint = string.format("1–%d OR CLICK A FILE", math.min(count, #KEYS))
	else
		hint = "CLICK A FILE"
	end
	--[[ The tie rule, said where it applies: a vote that includes the map just
	     played breaks an even split away from it. ]]
	if MapConfig.Vote.BreakTiesAwayFromCurrent then
		local played = lastPlayed()
		for _, card in cards do
			if played ~= "" and card.id == played then
				hint ..= " · TIES GO TO ANOTHER MAP"
				break
			end
		end
	end

	--[[ The TOP shell's one footer line: the hint before the blurb, so a
	     phone's line that runs out of room loses the end of the blurb rather
	     than the instructions and the tie rule. ]]
	if board.shell == "TOP" then
		local line = turnout .. " · " .. hint
		if state.blurb ~= "" then
			line ..= " · " .. state.blurb
		end
		ui.turnout.Text = line
	else
		ui.turnout.Text = turnout
		ui.hint.Text = hint
	end
end

--[[ The slip's lines, top down: the blurb (up to BLURB_LINES), then the loot
     line, then the finale line, each shown only where it fits whole. While
     the QUARANTINE stamp is on the slip, the first line starts under it. ]]
local function arrangeSlip()
	local slip = board and board.dossier
	if not slip then
		return
	end
	local compact = board.compact
	local pad = if compact then SLIP_PAD_COMPACT else SLIP_PAD
	local blurbSize = if compact then TEXT.Small else TEXT.Body
	local row = (if compact then TEXT.Tiny else TEXT.Small) + 4
	local inner = slip.w - 2 * pad
	local top = if ui.quarantine.Visible then math.max(pad, OUTBREAK.StampClear) else pad
	local bottom = slip.h - pad
	local loot = ui.loot.Text ~= ""
	local finale = ui.finale.Text ~= ""
	local below = (if loot then row + 6 else 0) + (if finale then row + 2 else 0)
	local blurbHeight = math.clamp(bottom - top - below, 0, BLURB_LINES * (blurbSize + 4))

	ui.blurb.Position = UDim2.fromOffset(pad, top)
	ui.blurb.Size = UDim2.fromOffset(inner, blurbHeight)
	ui.blurb.Visible = ui.blurb.Text ~= "" and blurbHeight >= blurbSize + 4
	local y = top + blurbHeight + 6
	ui.loot.Position = UDim2.fromOffset(pad, y)
	ui.loot.Size = UDim2.fromOffset(inner, row)
	ui.loot.Visible = loot and y + row <= bottom
	if loot then
		y += row + 2
	end
	ui.finale.Position = UDim2.fromOffset(pad, y)
	ui.finale.Size = UDim2.fromOffset(inner, row)
	ui.finale.Visible = finale and y + row <= bottom
end

--[[ The dossier: the focused file's lines, else the player's own pick's, else
     nothing. The slip shows the blurb, the loot line and the finale line;
     the TOP shell has no slip and folds the blurb into its footer line. ]]
local function refreshDossier()
	local id = if state.focused then state.focused.id elseif state.myVote ~= "" then state.myVote else ""
	if id == state.dossierId then
		return
	end
	state.dossierId = id
	local lines = if id ~= "" then MapDossier.map(id, votedMode()) else nil
	state.blurb = if lines then lines.blurb else ""
	ui.blurb.Text = state.blurb
	ui.loot.Text = if lines and lines.lootLine then lines.lootLine else ""
	ui.finale.Text = if lines and lines.finaleLine then lines.finaleLine else ""
	arrangeSlip()
	if board and board.shell == "TOP" then
		refreshWords()
	end
end

--[[ DECIDED is up from an early settle or the result. In the compact TOP
     shell CLEARING and LOADING need its place beside the seconds, and they
     say the same thing, so it steps aside for them there. ]]
local function refreshDecided()
	local crowded = state.loading ~= "" and board ~= nil and board.shell == "TOP" and board.compact
	ui.decided.Visible = state.settled and not crowded
end

-- ── the ambient ─────────────────────────────────────────────────────────────

--[[ Which map the art behind the files belongs to: the winner once there is
     one; else the focused file's, once focus has rested AmbientRest (so a
     pointer sweeping across the files does not strobe the screen); else the
     player's pick, the leader, or the first file. ]]
local function ambientSource(now: number): (string, boolean)
	if state.resolved and state.winner ~= "" then
		return state.winner, true
	end
	local focusId = if state.focused then state.focused.id else ""
	if focusId ~= state.pendingId then
		state.pendingId = focusId
		state.pendingAt = now
	end
	if state.restedId ~= state.pendingId and now - state.pendingAt >= BOARD.AmbientRest then
		state.restedId = state.pendingId
	end
	if state.restedId ~= "" then
		return state.restedId, false
	end
	if state.myVote ~= "" then
		return state.myVote, false
	end
	local leader, best = "", 0
	for _, card in cards do
		local count = tonumber(state.tally[card.id]) or 0
		if count > best then
			leader, best = card.id, count
		end
	end
	if leader ~= "" then
		return leader, false
	end
	return if cards[1] then cards[1].id else "", false
end

--[[ The picture for map `id` and how faint: its own wide backdrop, the user's
     picture made for this screen (the winner's comes up to AmbientWinner);
     a map without one lends its card picture, which is stretched to fill the
     screen and so is kept fainter. A picture that never loads leaves the
     ground. ]]
local function ambientPicture(id: string, winner: boolean): (string, number)
	local lines = if id ~= "" then MapDossier.map(id) else nil
	if lines and lines.backdrop then
		return lines.backdrop, if winner then BOARD.AmbientWinner else BOARD.AmbientTransparency
	end
	local image = if lines and lines.image then lines.image else ""
	if image == "" then
		for _, card in cards do
			if card.id == id and card.image ~= "" then
				image = card.image
				break
			end
		end
	end
	if image ~= "" then
		return image, BOARD.AmbientCardTransparency
	end
	return "", 1
end

--[[ A new picture or a new strength for the art behind the files. A new
     picture goes on the idle label, from clear, and fades up over `duration`
     while the other fades out; the same picture only re-targets. With
     `fresh`, both labels are cleared first: a vote opening must not flash the
     last vote's winner while its ground comes up. ]]
local function setAmbient(image: string, goal: number, duration: number, fresh: boolean?)
	local labels = ui.ambient
	if fresh then
		for index = 1, 2 do
			ambient.shown[index] = 1
			labels[index].ImageTransparency = 1
		end
		ambient.image = ""
	end
	if image ~= ambient.image then
		local back = 3 - ambient.front
		if ambient.shown[back] ~= 1 then
			ambient.shown[back] = 1
			labels[back].ImageTransparency = 1
		end
		labels[back].Image = image
		--[[ One with patches over it (UI/PicturePatches) lies under the other while they cross-fade:
		     a patch hides what is behind it as well, and there that is the ground alone. ]]
		labels[back].ZIndex = if PicturePatches.has(image) then 0 else 1
		ambient.front = back
		ambient.image = image
	end
	ambient.t = 0
	ambient.duration = duration
	for index = 1, 2 do
		ambient.from[index] = ambient.shown[index]
		ambient.target[index] = if index == ambient.front and image ~= "" then goal else 1
	end
end

-- One frame of the art behind the files: which map, the cross-fade, the drift.
local function stepAmbient(dt: number, now: number)
	local id, winner = ambientSource(now)
	if id ~= state.ambientId or winner ~= state.ambientWinner then
		state.ambientId = id
		state.ambientWinner = winner
		local image, goal = ambientPicture(id, winner)
		setAmbient(image, goal, BOARD.AmbientFade)
	end

	if ambient.t < ambient.duration then
		ambient.t += dt
		local a = alpha(ambient.t, ambient.duration)
		for index = 1, 2 do
			local value = math.floor(lerp(ambient.from[index], ambient.target[index], a) * 100 + 0.5) / 100
			if ambient.shown[index] ~= value then
				ambient.shown[index] = value
				ui.ambient[index].ImageTransparency = value
			end
		end
	end

	--[[ The slow drift, on two periods that never line up. Under Reduce Motion
	     the art goes back to the middle once and stays there. ]]
	local x, y = 0.5, 0.5
	if not UiMotion.isReduced() then
		x = 0.5 + math.sin(now / BOARD.AmbientPeriodX) * BOARD.AmbientDrift
		y = 0.5 + math.cos(now / BOARD.AmbientPeriodY) * BOARD.AmbientDrift
	end
	x = math.floor(x / DRIFT_STEP + 0.5) * DRIFT_STEP
	y = math.floor(y / DRIFT_STEP + 0.5) * DRIFT_STEP
	if x ~= ambient.x or y ~= ambient.y then
		ambient.x, ambient.y = x, y
		local at = UDim2.fromScale(x, y)
		ui.ambient[1].Position = at
		ui.ambient[2].Position = at
	end
end

-- ── the layout ──────────────────────────────────────────────────────────────

--[[
	Where the pad goes from each file and each button: grid neighbours across
	and down (a short last row's files go up to the nearest file above), the
	top row up to HIDE, the last row down to MAIN MENU, and the two buttons
	back into the grid. The board is a SelectionGroup that stops at its edges,
	so the pad never wanders off onto the menu behind it.
]]
local function linkSelection()
	local count = #cards
	if count == 0 or not board then
		return
	end
	local cols = board.cols
	local lastRow = (count - 1) // cols
	local menuButton, hideButton = ui.menuButton, ui.hideButton

	local function nearestIn(row: number, x: number): any
		local best, distance = nil, math.huge
		for index, card in cards do
			if (index - 1) // cols == row then
				local cell = board.cards[index]
				local away = math.abs(cell.x + cell.w / 2 - x)
				if away < distance then
					best, distance = card, away
				end
			end
		end
		return best
	end

	for index, card in cards do
		local row = (index - 1) // cols
		local cell = board.cards[index]
		local x = cell.x + cell.w / 2
		local left, right = cards[index - 1], cards[index + 1]
		local above = if row > 0 then nearestIn(row - 1, x) else nil
		local below = if row < lastRow then nearestIn(row + 1, x) else nil
		local hit = card.hit
		hit.NextSelectionLeft = if left and (index - 2) // cols == row then left.hit else nil
		hit.NextSelectionRight = if right and index // cols == row then right.hit else nil
		hit.NextSelectionUp = if above then above.hit else hideButton
		hit.NextSelectionDown = if below then below.hit else menuButton
	end

	--[[ The two buttons share one row in both shells: the TOP shell's footer,
	     or the foot of the side column, where the files are off to the right
	     and the last row's first file is the nearest. ]]
	local top = board.shell == "TOP"
	local firstOfLast = cards[lastRow * cols + 1]
	local lastOfFirst = cards[math.min(cols, count)]
	menuButton.NextSelectionUp = if firstOfLast then firstOfLast.hit else nil
	menuButton.NextSelectionRight = hideButton
	hideButton.NextSelectionLeft = menuButton
	hideButton.NextSelectionDown = if lastOfFirst then lastOfFirst.hit else nil
	hideButton.NextSelectionUp = if top then cards[count].hit elseif firstOfLast then firstOfLast.hit else nil
	hideButton.NextSelectionRight = if not top and firstOfLast then firstOfLast.hit else nil
end

--[[
	Lays the whole screen out from VoteBoardLayout's board. Hidden, it only
	marks itself to run on show: a hidden ScreenGui is not worth measuring.
]]
local function relayout()
	if not screen or #cards == 0 then
		return
	end
	if not state.visible then
		state.dirty = true
		return
	end
	state.dirty = false

	local width, height = SafeArea.usable(screen)
	if width < 1 or height < 1 then
		--[[ A ScreenGui switched on this frame may not have been measured yet;
		     the camera stands in, and its AbsoluteSize signal lays out again
		     once it has been. ]]
		local camera = Workspace.CurrentCamera
		local factor = math.max(ScaleLayer.getFactor(), 0.01)
		if camera then
			width, height = camera.ViewportSize.X / factor, camera.ViewportSize.Y / factor
		end
	end
	local inset = SafeArea.read()
	state.scheme = currentScheme()
	board = VoteBoardLayout.fit(
		width,
		height,
		#cards,
		math.max(inset.top, inset.titleSafeY),
		state.scheme == "Touch"
	)
	local top, compact = board.shell == "TOP", board.compact

	local function place(object: GuiObject, rect: any)
		object.Position = UDim2.fromOffset(rect.x, rect.y)
		object.Size = UDim2.fromOffset(rect.w, rect.h)
	end

	--[[ They start at the edge of the glass and the board at the edge of the safe
	     area, so each is longer by what lies between. ]]
	local margins = SafeArea.edges()
	ui.headerScrim.Visible = top
	ui.columnScrim.Visible = not top
	if top then
		ui.headerScrim.Size = UDim2.new(1, 0, 0, margins.top + board.header.y + board.header.h + 40)
	else
		ui.columnScrim.Size = UDim2.new(0, margins.left + board.header.x + board.header.w + 60, 1, 0)
	end

	local kicker = board.kicker
	ui.kicker.Visible = kicker ~= nil
	if kicker then
		place(ui.kicker, kicker)
		ui.kicker.TextXAlignment = if top then Enum.TextXAlignment.Center else Enum.TextXAlignment.Left
	end

	--[[ The title: centred over a TOP desktop board, flush left in the compact
	     TOP shell and in the side column, where it wraps. Anchored where its
	     words start, so VoteWinner's slam grows from them and never pushes a
	     flush-left title off the screen; the tape follows the same side. ]]
	local title = board.title
	local centred = top and not compact
	ui.title.AnchorPoint = if centred then Vector2.new(0.5, 0.5) else Vector2.new(0, 0.5)
	ui.title.Position =
		UDim2.fromOffset(if centred then title.x + title.w / 2 else title.x, title.y + title.h / 2)
	ui.title.Size = UDim2.fromOffset(title.w, title.h)
	ui.title.TextXAlignment = if centred then Enum.TextXAlignment.Center else Enum.TextXAlignment.Left
	ui.titleBounds.MaxTextSize = if compact then TITLE_MAX_COMPACT else TITLE_MAX
	winnerFx:placeTape(
		UDim2.fromOffset(if centred then title.x + title.w / 2 else title.x, title.y + title.h + 4),
		if centred then Vector2.new(0.5, 0.5) else Vector2.new(0, 0.5)
	)

	local fuse = board.fuse
	place(ui.fuseTrack, fuse)
	ui.fuseFill.Position = UDim2.fromOffset(fuse.x, fuse.y)
	state.shown.fuseWidth = nil

	--[[ The seconds hang from the right of their rect, in a label as wide as
	     the room to their left (the fuse's place, which the result clears; in
	     the compact TOP shell, DECIDED's, which steps aside), so CLEARING and
	     LOADING fit where a two-digit number does. A label is not Active, so
	     the width covers nothing a press could miss. ]]
	local seconds = board.seconds
	local reach = if top and compact then board.decided.x else fuse.x
	ui.seconds.Position = UDim2.fromOffset(seconds.x + seconds.w, seconds.y)
	ui.seconds.Size = UDim2.fromOffset(math.max(seconds.x + seconds.w - reach, seconds.w), seconds.h)

	local decided = board.decided
	ui.decided.Position = UDim2.fromOffset(decided.x + decided.w / 2, decided.y + decided.h / 2)
	ui.decided.Size = UDim2.fromOffset(decided.w, decided.h)

	place(ui.turnout, board.turnout)
	ui.turnout.TextXAlignment = if top then Enum.TextXAlignment.Center else Enum.TextXAlignment.Left
	ui.turnout.TextSize = if compact then TEXT.Tiny else TEXT.Small
	ui.hint.Visible = board.hint ~= nil
	if board.hint then
		place(ui.hint, board.hint)
	end

	local slip = board.dossier
	ui.slip.Visible = slip ~= nil
	if slip then
		place(ui.slip, slip)
		ui.quarantine.Visible = not compact
			and slip.w >= OUTBREAK.StampMinWidth
			and slip.h >= OUTBREAK.StampMinHeight
		ui.blurb.TextSize = if compact then TEXT.Small else TEXT.Body
		ui.loot.TextSize = if compact then TEXT.Tiny else TEXT.Small
		ui.finale.TextSize = if compact then TEXT.Tiny else TEXT.Small
		arrangeSlip()
	end

	place(ui.menuButton, board.menu)
	place(ui.hideButton, board.hide)
	--[[ A phone's side column splits its foot evenly between the two buttons,
	     narrower than MAIN MENU's own width, so both words drop a size there. ]]
	local buttonText = if board.menu.w < BOARD.MenuButtonWidth then TEXT.Small else TEXT.Body
	ui.menuLabel.TextSize = buttonText
	ui.hideLabel.TextSize = buttonText

	for index, card in cards do
		VoteCaseFile.setScheme(card, state.scheme)
		VoteCaseFile.place(card, board.cards[index], board.card, compact)
	end
	linkSelection()
	refreshDecided()
	refreshWords()
end

-- ── showing and hiding ──────────────────────────────────────────────────────

--[[ The pad on the player's pick, else on the first file. Never while a panel
     is over the vote: the pad is that panel's, and A pressed at the shop would
     cast for a file nobody can see. update lands it as the panel goes. ]]
local function landPad()
	if state.covered then
		return
	end
	local landing = cards[1]
	for _, card in cards do
		if card.id == state.myVote then
			landing = card
		end
	end
	GamepadFocus.capture(landing and landing.hit)
end

local function setVisible(visible: boolean)
	--[[ Dismissed stays dismissed until a new vote starts. Without this the
	     next tally update would put the screen back up, and HIDE would be a
	     button that hides for half a second. ]]
	if visible and state.dismissed then
		return
	end
	state.visible = visible
	screen.Enabled = visible
	grain:setActive(visible)
	if not visible then
		state.closeAt = 0
		state.readyAt = 0
		state.closing = false
		ui.cover.Visible = false
		ui.cover.BackgroundTransparency = 1
	end

	--[[ The menu's lobby screen steps aside while a vote is up, and its intro
	     waits for the vote to go. Pushed on every show and hide, the result's
	     hold included, so the menu never has to poll for votes. ]]
	local menu = Registry.find("MainMenuController")
	if menu and typeof(menu.setVoteOpen) == "function" then
		pcall(menu.setVoteOpen, menu, visible)
	end

	--[[ A full-screen menu with things to click hands the mouse back, the same
	     way the main menu and the pause menu do. ]]
	if visible then
		FreeCursor.take(restore)
	else
		FreeCursor.giveBack(restore)
	end

	if visible then
		-- update() keeps this from now on; a value left from the last showing is stale.
		state.covered = coverOpen()
		if state.dirty then
			relayout()
		end
		-- At once: the files are in place from the first frame and live during the deal.
		landPad()
	else
		GamepadFocus.release(ui.menuButton)
	end
end

-- ── voting ──────────────────────────────────────────────────────────────────

local function flushVote()
	castQueued = false
	if state.resolved or state.myVote == "" then
		return
	end
	lastCastSent = os.clock()
	Remotes.Event.CastMapVote:FireServer(state.myVote)
end

--[[ The player's pick: stamped at once, sent on CAST_GAP's trailing edge, and
     the stamp moved off the last pick. One UI.Stamp per cast. ]]
local function castVote(mapId: string)
	if state.resolved or state.myVote == mapId or mapId == "" then
		return
	end
	local previous = state.myVote
	state.myVote = mapId
	UiSound.play(CUE.Stamp)
	local gap = lastCastSent + CAST_GAP - os.clock()
	if gap <= 0 then
		flushVote()
	elseif not castQueued then
		castQueued = true
		task.delay(gap, flushVote)
	end
	for _, card in cards do
		if card.id == previous then
			VoteCaseFile.setMine(card, false)
		elseif card.id == mapId then
			VoteCaseFile.setMine(card, true)
		end
	end
	refreshTallies()
	refreshDossier()
end

local function onFocus(card: any, on: boolean)
	VoteCaseFile.setFocus(card, on)
	if on then
		state.focused = card
	elseif state.focused == card then
		state.focused = nil
	end
	refreshDossier()
end

--[[ Builds shells until there are `count`. The pool starts at the roster's
     size, so this only builds for a vote with more maps than MapConfig had
     at boot. Each shell's press is connected once, for good. ]]
local function growPool(count: number)
	while #pool < count do
		local index = #pool + 1
		local card = VoteCaseFile.build(ui.cardsHolder, index)
		trove:connect(card.hit.Activated, function()
			if state.visible and card.id ~= "" and table.find(cards, card) then
				castVote(card.id)
			end
		end)
		pool[index] = card
	end
end

-- The two footer buttons light like the menu's: on focus, a brighter edge and word.
local function paintButton(stroke: UIStroke, label: TextLabel, on: boolean)
	stroke.Color = if on then COLOR.BorderBright else COLOR.Border
	label.TextColor3 = if on then COLOR.TextPrimary else COLOR.TextDim
end

--[[ The result-driven close: the cover fades up over CloseFade and the screen
     goes with it. A new vote during the fade cancels it. Kept under Reduce
     Motion: it is a fade. ]]
local function startClose()
	state.closing = true
	state.closeT = 0
	state.closeAt = 0
	state.readyAt = 0
	ui.cover.BackgroundTransparency = 1
	ui.cover.Visible = true
end

-- ── the clock ───────────────────────────────────────────────────────────────

--[[
	The fuse, its spark and the seconds, for this frame. See ONE COUNTDOWN in
	the header for whose time the seconds are. The fuse, the spark and the
	seconds come up at FuseAt, after the files have dealt; under Reduce Motion
	they fade up instead of cutting in.
]]
local function stepClock(dt: number, serverNow: number)
	local reduced = UiMotion.isReduced()
	local lobbyEnds = if LobbyClock.isRunning() then LobbyClock.getEndsAt() else 0
	local deadline = state.endsAt
	if lobbyEnds > 0 then
		deadline = math.min(deadline, lobbyEnds)
	end

	local since = state.t - BOARD.FuseAt
	local shown = if since < 0 then 0 elseif reduced then alpha(since, FEEL.ReducedFade) else 1
	shown = math.floor(shown * 20 + 0.5) / 20

	-- The fuse burns right to left; a shortened vote burns down to its new end.
	local fraction = math.clamp((deadline - serverNow) / state.duration, 0, 1)
	if state.shortenT >= 0 then
		state.shortenT += dt
		local a = if reduced then 1 else alpha(state.shortenT, BOARD.ShortenTime)
		fraction = lerp(state.shortenFrom, fraction, UiMotion.ease.outQuad(a))
		if a >= 1 then
			state.shortenT = -1
		end
	end
	state.fuseFraction = fraction

	local fuseAlpha = if state.resolved then 0 else shown
	if changed("fuseAlpha", fuseAlpha) then
		local on = fuseAlpha > 0
		ui.fuseTrack.Visible = on
		ui.fuseFill.Visible = on
		ui.spark.Visible = on
		ui.fuseTrack.BackgroundTransparency = 1 - (1 - BOARD.FuseTrackTransparency) * fuseAlpha
		ui.fuseFill.BackgroundTransparency = 1 - fuseAlpha
	end
	if fuseAlpha > 0 then
		local fuse = board.fuse
		local width = math.floor(fuse.w * fraction * 2 + 0.5) / 2
		if changed("fuseWidth", width) then
			ui.fuseFill.Size = UDim2.fromOffset(width, fuse.h)
			ui.spark.Position = UDim2.fromOffset(fuse.x + width, fuse.y + fuse.h / 2)
		end
		local flicker = if not reduced and math.floor(state.t * BOARD.SparkHz) % 2 == 1
			then BOARD.SparkFlicker
			else 0
		local spark = 1 - fuseAlpha * (1 - flicker)
		if changed("spark", spark) then
			ui.spark.BackgroundTransparency = spark
		end
	end

	-- CLEARING and LOADING have the slot once the next map loads; onMapLoading wrote them.
	if state.loading ~= "" then
		return
	end
	local value = nil
	--[[ The lobby's own, unless the round waits for a second vote after this one (UI/DifficultyPage):
	     then its clock has that in it as well, and a number that is a dozen seconds longer than
	     the fuse beside it is no time anybody has. ]]
	local shared = lobbyEnds > 0 and (state.resolved or lobbyEnds - deadline <= SAME_CLOCK)
	if shared then
		value = math.max(0, math.ceil(lobbyEnds - serverNow))
	elseif not state.resolved then
		value = math.max(0, math.ceil(deadline - serverNow))
	end
	-- Under a full panel the lobby clock's chip has the time: see ONE COUNTDOWN.
	local ink = if value and not LobbyClock.isShown() then shown else 0
	if changed("secondsAlpha", ink) then
		ui.seconds.Visible = ink > 0
		ui.seconds.TextTransparency = 1 - ink
	end
	if value == nil then
		return
	end
	local previous = state.shown.seconds
	if changed("seconds", value) then
		ui.seconds.Text = tostring(value)
		local color = if value <= BOARD.UrgentAt then COLOR.AccentBright else COLOR.TextSecondary
		if changed("secondsColor", color) then
			ui.seconds.TextColor3 = color
		end
		--[[ The vote's own last five, only with no lobby clock running: under
		     an idle vote LAST TEN is that clock's only voice. ]]
		if not shared and ink > 0 and typeof(previous) == "number" and value < previous then
			if value == 5 or value == 4 then
				UiSound.play(CUE.ClockTick)
			elseif value >= 1 and value <= 3 then
				UiSound.play(CUE.ClockTickFinal)
			end
		end
	end
end

-- ── the remotes ─────────────────────────────────────────────────────────────

--[[ A vote opens, late joiners included: the last vote let go of, the shells
     filled and laid out, and the screen brought up — the ground and the art
     fading in, the files dealt one after another and the title striking on. ]]
local function onVoteStarted(payload: any)
	if typeof(payload) ~= "table" or typeof(payload.options) ~= "table" or #payload.options == 0 then
		return
	end

	--[[ The server can open a vote over one still on screen (the lobby's mode
	     flipping onto or off Campaign changes the maps). The ground and the
	     art then carry straight on rather than dropping out and fading back. ]]
	local wasVisible = state.visible

	winnerFx:clear()
	for _, card in pool do
		VoteCaseFile.reset(card)
	end
	table.clear(cards)
	voteTrove:clean()
	feel = nil

	--[[ A new question, so a player who hid the last one is asked again, and
	     nothing a hidden result armed may close this one. ]]
	local serverNow = Workspace:GetServerTimeNow()
	state.dismissed = false
	state.live = true
	state.endsAt = tonumber(payload.endsAt) or 0
	state.duration = math.max(state.endsAt - serverNow, 1)
	state.myVote = ""
	state.tally = {}
	state.voters = 0
	state.winner = ""
	state.resolved = false
	state.decided = nil
	state.closeAt = 0
	state.readyAt = 0
	state.closing = false
	state.loading = ""
	state.settled = false
	state.shortenT = -1
	state.fuseFraction = 1
	state.focused = nil
	state.pendingId, state.pendingAt, state.restedId = "", 0, ""
	state.dossierId = nil
	state.blurb = ""
	state.t = 0
	state.striking = true
	state.heard = 0
	state.groundT = if wasVisible then math.huge else 0
	table.clear(state.shown)
	ui.cover.Visible = false
	ui.cover.BackgroundTransparency = 1
	ui.decided.Visible = false
	ui.title.Text = "VOTE FOR THE NEXT MAP"
	ui.title.TextTransparency = 1
	if not wasVisible then
		ui.ground.BackgroundTransparency = 1
	end

	growPool(#payload.options)
	local played = lastPlayed()
	local mode = votedMode()
	for index, option in payload.options do
		local card = pool[index]
		local id = tostring(option.id or "")
		state.tally[id] = 0
		VoteCaseFile.fill(card, option, index, id ~= "" and id == played, mode)
		cards[index] = card
		--[[ Checked by name once per map (ImageCheck says which picture failed),
		     which also starts the picture loading before anyone focuses it. ]]
		local lines = MapDossier.map(id)
		if lines and lines.backdrop then
			ImageCheck.verify(
				lines.backdrop,
				string.format("the %s vote backdrop", tostring(option.displayName or lines.name))
			)
		end
	end

	-- Focus, made again for this vote's files.
	feel = MenuFeel.new(voteTrove)
	for _, card in cards do
		feel:track(card.hit, function(on: boolean)
			onFocus(card, on)
		end)
	end
	paintButton(ui.menuStroke, ui.menuLabel, false)
	paintButton(ui.hideStroke, ui.hideLabel, false)
	feel:track(ui.menuButton, function(on: boolean)
		paintButton(ui.menuStroke, ui.menuLabel, on)
	end)
	feel:track(ui.hideButton, function(on: boolean)
		paintButton(ui.hideStroke, ui.hideLabel, on)
	end)

	grain:reseed()
	state.dirty = true
	refreshTallies()
	setVisible(true)
	refreshDossier()
	for index, card in cards do
		VoteCaseFile.deal(card, (index - 1) * BOARD.DealStagger)
	end

	-- The art comes up with the ground, from clear; over a vote still up, it cross-fades.
	local id, winner = ambientSource(os.clock())
	state.ambientId, state.ambientWinner = id, winner
	local image, goal = ambientPicture(id, winner)
	setAmbient(
		image,
		goal,
		if wasVisible
			then BOARD.AmbientFade
			elseif UiMotion.isReduced() then FEEL.ReducedFade
			else BOARD.OpenFade,
		not wasVisible
	)

	UiSound.play(CUE.ObjectiveChange)
	UiSound.play(CUE.MenuPage)
end

local function onVoteUpdated(payload: any)
	if typeof(payload) ~= "table" or typeof(payload.tally) ~= "table" or state.resolved then
		return
	end
	state.tally = payload.tally
	state.voters = tonumber(payload.voters) or 0
	--[[ The deadline can MOVE: the server collapses the clock the moment the
	     result can no longer change. A real shortening says DECIDED and burns the
	     fuse down to it. ]]
	local moved = tonumber(payload.endsAt)
	if moved and (state.endsAt <= 0 or moved < state.endsAt) then
		local earlier = state.endsAt - moved
		local held = state.endsAt > 0
		state.endsAt = moved
		if held and earlier >= BOARD.SettledBy then
			state.settled = true
			state.shortenFrom = state.fuseFraction
			state.shortenT = 0
			refreshDecided()
		end
	elseif moved and not state.settled and moved - state.endsAt >= BOARD.SettledBy then
		--[[ And LATER in one case: somebody new was alone and had the short vote, and a friend has come
		     (GameModeConfig.FirstRound). The fuse grows back to what a team's would have left by now. ]]
		state.duration += moved - state.endsAt
		state.endsAt = moved
		state.shortenFrom = state.fuseFraction
		state.shortenT = 0
	end
	refreshTallies()
	refreshWords()
end

--[[
	The result. Every file lets go of what VoteWinner takes over, and only then
	does VoteWinner start its beats, on a screen that is showing. A screen that
	is not showing gets the header's words and the sting, but only for a winner
	that is one of this vote's files: a one-map round sends a result with no
	vote before it, and that must leave no stale title and no sting over
	nothing.
]]
local function onVoteResult(payload: any)
	if typeof(payload) ~= "table" then
		return
	end
	local winner = tostring(payload.winner or "")
	if winner == "" then
		return
	end
	state.decided = winner
	if not state.live then
		return
	end
	state.live = false
	state.winner = winner
	if typeof(payload.tally) == "table" then
		state.tally = payload.tally
	end
	state.resolved = true
	state.settled = true
	state.shortenT = -1
	refreshDecided()
	refreshTallies()
	for _, card in cards do
		VoteCaseFile.resolve(card, card.id == winner)
	end
	if state.visible then
		winnerFx:resolve(winner, state.myVote)
		state.closeAt = os.clock() + RESULT_HOLD
	else
		for _, card in cards do
			if card.id == winner then
				ui.title.Text = "NEXT: " .. card.name.Text
				UiSound.play(CUE.WaveCleared)
				break
			end
		end
	end
	refreshWords()
end

--[[ The map swap. The seconds' slot says CLEARING and LOADING while it really
     happens, and only then; Ready closes the result shortly after, which
     reads as progress rather than as the screen being yanked. ]]
local function onMapLoading(payload: any)
	if typeof(payload) ~= "table" then
		return
	end
	local phase = tostring(payload.phase)
	if phase == "Ready" then
		state.decided = nil
		if state.visible and state.resolved and not state.closing then
			state.readyAt = os.clock() + BOARD.CloseAfterReady
		end
	elseif state.resolved and (phase == "Unload" or phase == "Load") then
		state.loading = if phase == "Unload" then "CLEARING" else "LOADING"
		ui.seconds.Text = state.loading
		ui.seconds.TextColor3 = COLOR.Accent
		ui.seconds.TextTransparency = 0
		ui.seconds.Visible = true
		state.shown.seconds = nil
		state.shown.secondsColor = nil
		state.shown.secondsAlpha = nil
		refreshDecided()
	end
end

-- The player picked up a pad, or put one down: keycaps, hint and button sizes follow.
local function onScheme()
	state.scheme = currentScheme()
	for _, card in cards do
		VoteCaseFile.setScheme(card, state.scheme)
	end
	relayout()
	-- With nothing selected, no button on a pad picked up here would do anything.
	if state.visible and GuiService.SelectedObject == nil then
		landPad()
	end
end

-- Somebody joined or left: the turnout's count of the room.
local function onRoster()
	task.defer(function()
		if state.visible then
			refreshWords()
		end
	end)
end

--[[ B and BACKSPACE hide the vote (UI/WayBack: only while no panel is over it),
     unless a pad is on something that is not the vote's. ]]
local function goBack()
	local selected = GuiService.SelectedObject
	if selected == nil or selected:IsDescendantOf(screen) then
		MapVoteController:dismiss()
	end
end

-- Keys 1-9 vote for the file with that number.
local function onInput(input: InputObject, processed: boolean)
	if not state.visible or processed or state.resolved then
		return
	end
	local index = table.find(KEYS, input.KeyCode)
	if index and cards[index] then
		castVote(cards[index].id)
	end
end

-- ── the loop ────────────────────────────────────────────────────────────────

local function update(dt: number)
	if not state.visible then
		return
	end
	local now = os.clock()
	-- As what was over the vote goes, the pad lands.
	local covered = coverOpen()
	local uncovered = state.covered and not covered
	state.covered = covered
	if uncovered and GuiService.SelectedObject == nil then
		landPad()
	end

	if state.closing then
		state.closeT += dt
		local a = alpha(state.closeT, BOARD.CloseFade)
		local cover = math.floor((1 - a) * 100 + 0.5) / 100
		if changed("cover", cover) then
			ui.cover.BackgroundTransparency = cover
		end
		if a >= 1 then
			setVisible(false)
			return
		end
	elseif (state.closeAt > 0 and now >= state.closeAt) or (state.readyAt > 0 and now >= state.readyAt) then
		state.shown.cover = nil
		startClose()
	end

	state.t += dt
	local reduced = UiMotion.isReduced()

	-- The ground comes up; under Reduce Motion, over the house's calm fade.
	state.groundT += dt
	local ground = math.floor(
		(1 - alpha(state.groundT, if reduced then FEEL.ReducedFade else BOARD.OpenFade)) * 100 + 0.5
	) / 100
	if changed("ground", ground) then
		ui.ground.BackgroundTransparency = ground
	end

	-- The title strikes on like a tube (a plain fade under Reduce Motion).
	if state.striking then
		local lit, done = UiMotion.strikeAt(state.t, FEEL.StrikeSafe)
		local fade = math.floor((1 - lit) * 100 + 0.5) / 100
		if changed("title", fade) then
			ui.title.TextTransparency = fade
		end
		state.heard = UiMotion.strikeTicks(state.t, FEEL.StrikeSafe, CUE.TubeStrike, state.heard)
		if done then
			state.striking = false
		end
	end

	if feel then
		-- No hover tick on top of the open's own sounds as the pad lands.
		feel:setQuiet(state.t < BOARD.OpenFade)
		feel:step(dt, 1)
	end
	stepClock(dt, Workspace:GetServerTimeNow())
	for _, card in cards do
		VoteCaseFile.step(card, dt)
	end
	stepAmbient(dt, now)
	winnerFx:update(dt)
	grain:step(dt)
end

-- ── the build ───────────────────────────────────────────────────────────────

--[[ The screen, built once: the ground, the art, the grade, the grain, then the
     board (header, slip, files and buttons), the winner's beat and the close
     cover, in that order, because creation order is draw order here. ]]
local function build()
	screen = Instance.new("ScreenGui")
	screen.Name = "FL_MapVote"
	screen.ResetOnSpawn = false
	--[[ Ignoring the inset puts the screen in the device-safe area: its own
	     size stops at a phone's notch and home bar, and the board is measured
	     from that. The ground, the picture and the close cover reach the glass
	     by hanging over it. ]]
	screen.IgnoreGuiInset = true
	--[[ Above the menu, and so above the scoreboard the menu draws, because the
	     vote runs at the same time as the scoreboard rather than after it.
	     Below a teleport fade. ]]
	screen.DisplayOrder = UITheme.DisplayOrder.Vote
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screen.Enabled = false
	screen.Parent = player:WaitForChild("PlayerGui")
	trove:add(screen)

	local layer = ScaleLayer.new(screen, "Scaled")

	--[[ The ground: opaque, and a click-eater, so a press that misses a file
	     lands here rather than on the world. Not Selectable — a full-screen
	     button is a place the D-pad could land. ]]
	ui.ground = Widgets.scrim(layer, 0)
	ui.ground.Name = "Ground"

	--[[ Everything between the ground and the board, in one clear frame that
	     goes to the glass, so the picture, its vignette and its grain are all
	     laid out against the edges somebody can see. ]]
	local backdrop = Widgets.frame(layer, "Backdrop", COLOR.Background, 1)
	backdrop.Size = UDim2.fromScale(1, 1)
	SafeArea.cover(backdrop)

	--[[ A dark sheet fading out along `rotation`, for the vignette's edges (pure
	     black, as the menu's) and the shells' scrims (the house Background). ]]
	local function sheet(
		name: string,
		color: Color3,
		rotation: number,
		from: number,
		frameAlpha: number
	): Frame
		local frame = Widgets.frame(backdrop, name, color, frameAlpha)
		local gradient = Instance.new("UIGradient")
		gradient.Rotation = rotation
		gradient.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, from),
			NumberSequenceKeypoint.new(1, 1),
		})
		gradient.Parent = frame
		return frame
	end

	--[[ The art behind the files: two labels for the cross-fade, oversized for
	     the drift, in the menu photograph's warm grade. ]]
	ui.ambient = {}
	for index = 1, 2 do
		local art = Instance.new("ImageLabel")
		art.Name = if index == 1 then "AmbientA" else "AmbientB"
		art.AnchorPoint = Vector2.new(0.5, 0.5)
		art.Position = UDim2.fromScale(0.5, 0.5)
		art.Size = UDim2.fromScale(BOARD.AmbientOverscan, BOARD.AmbientOverscan)
		art.ScaleType = Enum.ScaleType.Crop
		art.ImageColor3 = UITheme.Backdrop.Tint
		art.ImageTransparency = 1
		art.BackgroundTransparency = 1
		art.BorderSizePixel = 0
		art.Parent = backdrop
		PicturePatches.attach(art, ui.ground.BackgroundColor3)
		ui.ambient[index] = art
	end

	-- The vignette, as the menu's: four edges, the corners darkened twice.
	local extent = BOARD.VignetteExtent
	for _, edge in
		{
			{ "VigTop", 90, UDim2.fromScale(1, extent), UDim2.fromScale(0.5, extent * 0.5) },
			{ "VigBottom", 270, UDim2.fromScale(1, extent), UDim2.fromScale(0.5, 1 - extent * 0.5) },
			{ "VigLeft", 0, UDim2.fromScale(extent, 1), UDim2.fromScale(extent * 0.5, 0.5) },
			{ "VigRight", 180, UDim2.fromScale(extent, 1), UDim2.fromScale(1 - extent * 0.5, 0.5) },
		}
	do
		local frame = sheet(edge[1], Color3.new(), edge[2], 0, BOARD.VignetteStrength)
		frame.AnchorPoint = Vector2.new(0.5, 0.5)
		frame.Size = edge[3]
		frame.Position = edge[4]
	end

	--[[ The shell's own scrim, so its words never sit on a bright patch of
	     art: down from the top over the TOP header, or right from the left
	     edge over the SIDE column. relayout sizes the one that shows. ]]
	ui.headerScrim = sheet("HeaderScrim", COLOR.Background, 90, BOARD.HeaderScrim, 0)
	ui.headerScrim.Visible = false
	ui.columnScrim = sheet("ColumnScrim", COLOR.Background, 0, BOARD.ColumnScrim, 0)
	ui.columnScrim.Visible = false

	--[[ The grain, under every word and every file: what is built after it
	     draws over it, so a scratch can cross the art but never the board. ]]
	grain = FilmGrain.new(backdrop, { zIndex = 1 })

	--[[ The board. A SelectionGroup that stops at all four edges: the pad
	     walks the files and the two buttons and never leaves for the menu
	     drawn behind the vote. ]]
	local root = Widgets.frame(layer, "Board", COLOR.Background, 1)
	root.Size = UDim2.fromScale(1, 1)
	root.SelectionGroup = true
	root.SelectionBehaviorUp = Enum.SelectionBehavior.Stop
	root.SelectionBehaviorDown = Enum.SelectionBehavior.Stop
	root.SelectionBehaviorLeft = Enum.SelectionBehavior.Stop
	root.SelectionBehaviorRight = Enum.SelectionBehavior.Stop

	ui.kicker = faceLabel(root, "Kicker", FACE.Credit, TEXT.Tiny, COLOR.TextDim)
	ui.kicker.TextTruncate = Enum.TextTruncate.AtEnd

	ui.title = faceLabel(root, "Title", FACE.Headline, TITLE_MAX, COLOR.TextPrimary)
	ui.title.TextScaled = true
	ui.title.TextWrapped = true
	ui.title.Text = "VOTE FOR THE NEXT MAP"
	ui.titleBounds = Instance.new("UITextSizeConstraint")
	ui.titleBounds.MinTextSize = TITLE_MIN
	ui.titleBounds.MaxTextSize = TITLE_MAX
	ui.titleBounds.Parent = ui.title

	ui.fuseTrack = Widgets.frame(root, "FuseTrack", COLOR.Border, BOARD.FuseTrackTransparency)
	ui.fuseFill = Widgets.frame(root, "Fuse", COLOR.Accent, 0)
	ui.spark = Widgets.frame(root, "Spark", COLOR.AccentBright, 0)
	ui.spark.AnchorPoint = Vector2.new(0.5, 0.5)
	ui.spark.Size = UDim2.fromOffset(BOARD.SparkSize, BOARD.SparkSize)

	ui.seconds = faceLabel(root, "Seconds", FACE.Headline, TEXT.Heading, COLOR.TextSecondary)
	ui.seconds.AnchorPoint = Vector2.new(1, 0)
	ui.seconds.TextXAlignment = Enum.TextXAlignment.Right
	ui.seconds.Visible = false

	-- DECIDED: an orange stamp, the vote's own, so it may lean.
	ui.decided = Widgets.frame(root, "Decided", COLOR.Background, 1)
	ui.decided.AnchorPoint = Vector2.new(0.5, 0.5)
	ui.decided.Rotation = BOARD.DecidedTilt
	ui.decided.Visible = false
	Widgets.stroke(ui.decided, COLOR.Accent, 2)
	local decidedWord = faceLabel(ui.decided, "Word", FACE.Typed, TEXT.Body, COLOR.Accent)
	decidedWord.Size = UDim2.fromScale(1, 1)
	decidedWord.TextXAlignment = Enum.TextXAlignment.Center
	decidedWord.Text = "DECIDED"

	ui.turnout = faceLabel(root, "Turnout", FACE.Credit, TEXT.Small, COLOR.TextSecondary)
	ui.turnout.TextTruncate = Enum.TextTruncate.AtEnd

	--[[ The dossier slip (the SIDE shell): the focused map's blurb, loot line
	     and finale line on a sheet of the case files' paper. ]]
	ui.slip = Widgets.frame(root, "Dossier", COLOR.Panel, BOARD.Fill)
	ui.slip.Visible = false
	Widgets.grime(ui.slip)
	Widgets.stroke(ui.slip, COLOR.Border, 1)
	ui.blurb = faceLabel(ui.slip, "Blurb", FACE.Quote, TEXT.Body, COLOR.TextSecondary)
	ui.blurb.TextWrapped = true
	ui.blurb.TextYAlignment = Enum.TextYAlignment.Top
	ui.blurb.TextTruncate = Enum.TextTruncate.AtEnd
	ui.loot = faceLabel(ui.slip, "Loot", FACE.Credit, TEXT.Small, COLOR.TextDim)
	ui.loot.TextTruncate = Enum.TextTruncate.AtEnd
	ui.finale = faceLabel(ui.slip, "Finale", FACE.Credit, TEXT.Small, COLOR.TextDim)
	ui.finale.TextTruncate = Enum.TextTruncate.AtEnd

	--[[ QUARANTINE: the slip's last child, so it lies over the paper and its
	     lines. Old dried-blood ink, worn by a gradient on the word and on its
	     outline; it never moves, under Reduce Motion or not. relayout decides
	     whether the slip is big enough to carry it. ]]
	local quarantine = Instance.new("Frame")
	quarantine.Name = "Quarantine"
	quarantine.BackgroundTransparency = 1
	quarantine.BorderSizePixel = 0
	quarantine.Size = UDim2.fromOffset(OUTBREAK.StampWidth, OUTBREAK.StampHeight)
	quarantine.AnchorPoint = Vector2.new(1, 0)
	quarantine.Position = UDim2.new(1, -OUTBREAK.StampInset, 0, OUTBREAK.StampTop)
	quarantine.Rotation = OUTBREAK.StampTilt
	quarantine.Visible = false
	quarantine.Parent = ui.slip
	local stampInk = Instance.new("UIStroke")
	stampInk.Color = OUTBREAK.DriedBlood
	stampInk.Thickness = OUTBREAK.StampStrokeThickness
	stampInk.Transparency = OUTBREAK.StampStroke
	-- Square corners, as a rubber stamp's box has.
	stampInk.LineJoinMode = Enum.LineJoinMode.Miter
	stampInk.Parent = quarantine
	local strokeWear = Instance.new("UIGradient")
	strokeWear.Rotation = OUTBREAK.StampWear
	strokeWear.Transparency = WEAR
	strokeWear.Parent = stampInk
	local word = Instance.new("TextLabel")
	word.Name = "Ink"
	word.Size = UDim2.fromScale(1, 1)
	word.BackgroundTransparency = 1
	word.BorderSizePixel = 0
	word.FontFace = FACE.Typed
	word.TextSize = OUTBREAK.StampSize
	word.Text = "QUARANTINE"
	word.TextColor3 = OUTBREAK.DriedBlood
	word.TextTransparency = OUTBREAK.StampInk
	word.TextXAlignment = Enum.TextXAlignment.Center
	word.TextYAlignment = Enum.TextYAlignment.Center
	word.Parent = quarantine
	local wordWear = Instance.new("UIGradient")
	wordWear.Rotation = OUTBREAK.StampWear
	wordWear.Transparency = WEAR
	wordWear.Parent = word
	ui.quarantine = quarantine

	ui.hint = faceLabel(root, "Hint", FACE.Credit, TEXT.Tiny, COLOR.TextDim)
	ui.hint.TextTruncate = Enum.TextTruncate.AtEnd

	ui.cardsHolder = Widgets.frame(root, "Files", COLOR.Background, 1)
	ui.cardsHolder.Size = UDim2.fromScale(1, 1)

	local function button(name: string, text: string): (TextButton, UIStroke, TextLabel)
		local pressable = Widgets.button(root, name)
		local outline = Widgets.stroke(pressable, COLOR.Border, 1)
		local label = faceLabel(pressable, "Label", FACE.Label, TEXT.Body, COLOR.TextDim)
		label.Size = UDim2.fromScale(1, 1)
		label.TextXAlignment = Enum.TextXAlignment.Center
		label.Text = text
		return pressable, outline, label
	end

	--[[
		Out of the game entirely, as opposed to HIDE, which only stops drawing
		the vote. Hides first, exactly as the pause menu closes itself before
		opening the menu: this screen owns a FreeCursor claim and the menu takes
		its own, and two overlays holding the cursor at once is how a player ends
		up unable to close either. The vote stays cast — the tally is the
		server's, and leaving the screen was never a withdrawal.
	]]
	ui.menuButton, ui.menuStroke, ui.menuLabel = button("MainMenu", "‹  MAIN MENU")
	trove:connect(ui.menuButton.Activated, function()
		MapVoteController:dismiss()
		local menu = Registry.find("MainMenuController")
		if menu and typeof(menu.open) == "function" then
			pcall(menu.open, menu)
		end
	end)

	--[[ A way out that does NOT cancel the vote: once a player has voted there
	     is nothing left for them to do here, and a player who wants the pause
	     menu or their own scoreboard should not have a full-screen vote in the
	     way. A new vote brings the screen back, because that is a new question. ]]
	ui.hideButton, ui.hideStroke, ui.hideLabel = button("Hide", "HIDE  ×")
	trove:connect(ui.hideButton.Activated, function()
		MapVoteController:dismiss()
	end)

	--[[ LAST TEN's winner beat, last on the board, so the tape it lays under
	     the title draws over everything there. The push runs over
	     RESULT_HOLD: the screen closes on that clock when nothing closes it
	     sooner. relayout places the tape. ]]
	winnerFx = VoteWinner.new({
		cards = cards,
		title = ui.title,
		root = root,
		tapeAt = UDim2.fromOffset(0, 0),
		tapeAnchor = Vector2.new(0.5, 0.5),
		hold = RESULT_HOLD,
	})

	-- The result's close: over everything, clear until it fades the screen out.
	ui.cover = Widgets.frame(layer, "Cover", COLOR.Background, 1)
	ui.cover.Size = UDim2.fromScale(1, 1)
	ui.cover.ZIndex = 10
	ui.cover.Visible = false
	SafeArea.cover(ui.cover)

	-- One shell per map in the roster, built now so no vote builds any.
	growPool(#MapConfig.Maps)
end

-- ── the API ─────────────────────────────────────────────────────────────────

--[[
	Hides the vote for this player without withdrawing their vote.

	Separate from setVisible so `state.dismissed` survives the tally updates that
	arrive afterwards: a screen that came back on the next tally would be a HIDE
	that does not hide.
]]
function MapVoteController:dismiss()
	if not state.visible then
		return
	end
	state.dismissed = true
	setVisible(false)
	UiSound.play(CUE.MenuBack)
end

--[[ The next question is up, over this one's answer (UI/DifficultyPage): the answer has been read,
     and goes without a sound. Not a vote that is still open, which would be a new one. ]]
function MapVoteController:leave()
	if state.visible and state.resolved then
		setVisible(false)
	end
end

function MapVoteController:isOpen(): boolean
	return state.visible
end

--[[ The map the last vote chose, from its result until that map reports
     itself loaded (MapLoading "Ready") or the next vote opens; nil otherwise.
     For the menu's NOW SHOWING sheet, which names the next map as NEXT. ]]
function MapVoteController:getDecided(): string?
	return state.decided
end

function MapVoteController:init()
	build()
end

function MapVoteController:start()
	--[[ A round that got going (or ended) means the loaded map has been
	     played: see lastPlayed. Read once now as well, for a player who joins
	     mid-round, and before the vote's remotes connect, because a queued
	     MapVoteStarted is delivered as its listener connects. ]]
	local function noteRound()
		local round = Attributes.get(Workspace, Attributes.Game.RoundState, "")
		if
			round == Enums.RoundState.InProgress
			or round == Enums.RoundState.TeamWipe
			or round == Enums.RoundState.Victory
		then
			state.roundRan = true
		elseif
			round == Enums.RoundState.Starting
			and state.visible
			and state.resolved
			and not state.closing
			and state.readyAt == 0
		then
			--[[ The round is on, so its map is in place. A vote won by the map
			     already standing loads nothing, and the "Ready" that takes the
			     result down never comes: the card lay over the first seconds
			     of the round, the loadout and its clock under it. ]]
			state.readyAt = os.clock() + BOARD.CloseAfterReady
		end
	end
	trove:connect(Workspace:GetAttributeChangedSignal(Attributes.Game.RoundState), noteRound)
	noteRound()

	trove:connect(Remotes.Event.MapVoteStarted.OnClientEvent, onVoteStarted)
	trove:connect(Remotes.Event.MapVoteUpdated.OnClientEvent, onVoteUpdated)
	-- What comes next can change under it. Deferred, for the menu to have read it first.
	trove:connect(Remotes.Event.LobbyStateChanged.OnClientEvent, function()
		if state.live then
			task.defer(refreshWords)
		end
	end)
	trove:connect(Remotes.Event.MapVoteResult.OnClientEvent, onVoteResult)
	trove:connect(Remotes.Event.MapLoading.OnClientEvent, onMapLoading)

	-- Laid out again whenever the screen it measures changes.
	trove:connect(screen:GetPropertyChangedSignal("AbsoluteSize"), relayout)
	trove:add(SafeArea.changed:connect(relayout))
	local input = Registry.find("InputController")
	if input and input.schemeChanged then
		trove:add(input.schemeChanged:connect(onScheme))
	end
	trove:connect(Players.PlayerAdded, onRoster)
	trove:connect(Players.PlayerRemoving, onRoster)

	trove:connect(UserInputService.InputBegan, onInput)
	trove:add(WayBack.on(screen, goBack))
	trove:connect(RunService.RenderStepped, update)

	--[[ Roblox's own menu has the pad while it is open, the same as a full panel
	     does (coverOpen). Connected last: nothing above depends on it. ]]
	trove:connect(GuiService.MenuOpened, function()
		state.robloxMenu = true
	end)
	trove:connect(GuiService.MenuClosed, function()
		state.robloxMenu = false
	end)
end

Registry.register("MapVoteController", MapVoteController)

return MapVoteController
