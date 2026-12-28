--!nonstrict
--[[
	DifficultyPage — HOW HARD IS TONIGHT? The second question of an evening.

	The first is where (UI/MapVoteController). Once that is known this one comes up in its
	place: four sheets of paper next to each other, EASY, MEDIUM, HARD and DEVIL, torn by one
	claw, two, three and four (UI/DifficultyCard). Everybody presses one, sees at once whose
	face is on which, and the sheet that won is stamped TONIGHT while the others go dark.

	── WHO DECIDES ─────────────────────────────────────────────────────────────
	The server (Round/DifficultyVoteService). It sends the whole of the vote every time
	anything about it changes (DifficultyVoteState), so there is nothing here to get out of
	step: somebody who joins in the middle of it gets the same message as everybody else.

	What this adds is that a press is seen at once. The face is on the sheet in the frame of
	the press, and the server's word about it is waited for (`trust`): a state that was on its
	way already, with the old vote in it, does not take the face off again. When that time is
	over and the server still says something else, the server is right.

	── AFTER THE MAP'S ANSWER, NOT OVER IT ─────────────────────────────────────
	This question is asked the moment the map is known, which is the moment the other page
	begins to say so. That has its second first (AFTER_MAP). Then this comes up over it, dark
	on dark, and the other is sent away underneath: nobody sees the menu flash between the two.

	For everybody who asks (`isOpen`) it is open from the moment it was asked. That is what the
	shop's VOTE NOW goes by.

	── WHAT TAKES IT AWAY ──────────────────────────────────────────────────────
	The answer, once it has stood for HardnessConfig.Vote.Show. HIDE, B and BACKSPACE, until
	the next question. The map being voted on again, because somebody chose another mode: the
	question belonged to the last answer. A round that starts, whatever else is said. And, if
	the server should fall silent, the clock: it never stays up by itself (SILENCE).

	── ALONE ───────────────────────────────────────────────────────────────────
	Somebody by themselves waits for nobody, so there is no fuse, no seconds and no count of
	who has voted, and the lobby's last ten seconds are not counted out loud under it. PICK
	ONE, and the first press settles it. What it will be without one is said in the same line.

	── ONE COUNTDOWN ───────────────────────────────────────────────────────────
	The lobby clock's chip steps aside for this as it does for the map's vote, and the seconds
	here are the lobby's, which starts the round as soon as this has been answered: LAST TEN
	counts them out loud, and a number that changed between its ticks would be another clock.
	Only where the lobby has longer than that to go (SAME_CLOCK), after a won round, are they
	the vote's own, and only then are its last five ticked here. The fuse is always the vote's.
	Under a full panel the chip has the time and the seconds step aside.

	── WHERE THINGS GO ─────────────────────────────────────────────────────────
	`plan` decides, as arithmetic, from the room the ScreenGui really has (UI/SafeArea). Four
	in a row where four are wide enough to be read, and two by two where they are not: a phone
	held upright, half an iPad. On a phone held sideways the title stands between Roblox's
	buttons and HIDE, in the row that is lost otherwise, and the sheets have the rest.
	Nothing is under Roblox's own buttons, behind a notch or under the bar at a phone's foot.

	── WHO WRITES WHAT ─────────────────────────────────────────────────────────
	This file writes the screen, its ground, the words round the sheets, the fuse, the seconds
	and every NextSelection. What is on a sheet is DifficultyCard's.

	── REDUCE MOTION ───────────────────────────────────────────────────────────
	It fades in with the sheets lying there torn, the winner is stamped without a slam, and
	nothing shakes. The fuse, the faces, every sound and all the words stay.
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
local HardnessConfig = require(Shared.Config.HardnessConfig)
local MapConfig = require(Shared.Config.MapConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Signal = require(Shared.Util.Signal)
local Trove = require(Shared.Util.Trove)
local UITheme = require(Shared.Config.UITheme)

local DifficultyCard = require(script.Parent.DifficultyCard)
local FreeCursor = require(script.Parent.FreeCursor)
local GamepadFocus = require(script.Parent.GamepadFocus)
local Glyph = require(script.Parent.Glyph)
local Later = require(script.Parent.Later)
local LobbyClock = require(script.Parent.LobbyClock)
local MenuFeel = require(script.Parent.MenuFeel)
local SafeArea = require(script.Parent.SafeArea)
local ScaleLayer = require(script.Parent.ScaleLayer)
local TouchLayout = require(script.Parent.TouchLayout)
local UiMotion = require(script.Parent.UiMotion)
local UiSound = require(script.Parent.UiSound)
local WayBack = require(script.Parent.WayBack)
local Widgets = require(script.Parent.Widgets)

local BOARD = UITheme.VoteBoard
local COLOR = UITheme.Color
local CUE = AudioConfig.UI
local FACE = UITheme.Face
local FEEL = UITheme.Feel
local FONT = UITheme.Font
local TEN = UITheme.LastTen
local TEXT = UITheme.TextSize

local alpha = UiMotion.alpha
local lerp = UiMotion.lerp

local player = Players.LocalPlayer

local TITLE = "HOW HARD IS TONIGHT?"
local TITLE_ALONE = "PICK ONE, OR IT WILL BE %s"
local DECIDED = "TONIGHT: %s"

--[[ How long the map's own answer is left alone. Its beats are over in half a second
     (UI/VoteWinner), and a name has to be read. ]]
local AFTER_MAP = 1.3

--[[ How long this waits for a word that is overdue before it goes by itself: past the end of the
     vote with no winner. ]]
local SILENCE = 6

--[[ The server drops a vote inside a third of a second of the last. The latest pick goes out on a
     trailing edge that keeps that gap, as on the map's vote. ]]
local CAST_GAP = 0.4
-- The lobby's clock and this one are the same thing to a player when they end this close together.
local SAME_CLOCK = 3
-- How long this player's own press stands against a state that says something else.
local TRUST = 1.2

local KEYS = table.freeze({ Enum.KeyCode.One, Enum.KeyCode.Two, Enum.KeyCode.Three, Enum.KeyCode.Four })
local PAD_KEYS = table.freeze({
	Enum.KeyCode.KeypadOne,
	Enum.KeyCode.KeypadTwo,
	Enum.KeyCode.KeypadThree,
	Enum.KeyCode.KeypadFour,
})

-- Below this many reference px four sheets in a row are too narrow for their words.
local FOUR_WIDE = 760
-- The widest a sheet gets, and how much taller than wide.
local SHEET_WIDE = 320
local SHEET_TALL = 2

local DifficultyPage = {}

--[[ () — it was asked, answered, hidden or put away: for whoever says VOTE NOW. ]]
DifficultyPage.changed = Signal.new()
-- () — a question that is new.
DifficultyPage.asked = Signal.new()

local trove = Trove.new()
local screen: ScreenGui? = nil
local furnish = function() end
local ui: { [string]: any } = {}
local cards: { any } = {}
local feel: any = nil
local restore = {}
local board: any = nil

local state = {
	-- A question is out and has no answer yet.
	live = false,
	-- It has been asked and is not hidden: on the screen, or about to be (`opensAt`).
	up = false,
	-- It is drawn.
	visible = false,
	dismissed = false,
	opensAt = 0,
	mapDecidedAt = -math.huge,
	mapId = "",

	endsAt = 0,
	duration = 1,
	alone = false,
	voters = 0,
	votes = {} :: { any },

	myVote = "",
	-- What the server last said this player wants, and until when the press here stands against it.
	theirs = "",
	trust = 0,
	-- What the menu was last told of this: that it is up, and whether it is for somebody alone.
	told = "",
	lastSent = -math.huge,
	queued = false,

	winner = nil :: string?,
	-- The answer, from the vote until the round it was for has started.
	decided = nil :: string?,
	closeAt = 0,
	closing = false,
	closeT = 0,

	t = 0,
	groundT = 0,
	striking = false,
	heard = 0,
	fuse = 1,
	shortenFrom = 1,
	shortenT = -1,
	scheme = "Desktop",
	focused = nil :: any,
	covered = false,
	robloxMenu = false,
	dirty = true,
	shown = {} :: { [string]: any },
}

-- ── small helpers ───────────────────────────────────────────────────────────

local function faceLabel(parent: Instance, name: string, face: Font, size: number, color: Color3): TextLabel
	local label = Widgets.label(parent, name, FONT.Body, size, color)
	label.FontFace = face
	return label
end

-- Roblox has no letter-spacing: a space after every character, by character and not by byte.
local function tracked(text: string): string
	return (string.gsub(string.gsub(text, utf8.charpattern, "%0 "), "%s+$", ""))
end

local function changed(key: string, value: any): boolean
	if state.shown[key] == value then
		return false
	end
	state.shown[key] = value
	return true
end

local function callController(name: string, method: string, ...: any)
	local controller = Registry.find(name)
	if controller and typeof(controller[method]) == "function" then
		pcall(controller[method], controller, ...)
	end
end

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

-- Something that has the pad is over this: a full panel, or Roblox's own menu.
local function coverOpen(): boolean
	return state.robloxMenu or LobbyClock.isCovered()
end

-- The round this was asked for is on.
local function roundIsOn(): boolean
	local round = Attributes.get(Workspace, Attributes.Game.RoundState, "")
	return round == Enums.RoundState.Starting or round == Enums.RoundState.InProgress
end

--[[ What is being played and where, for the line over the title: the lobby's mode, or the running
     round's after a win, and the map that has just been chosen. ]]
local function place(): string
	local mode = tostring(Attributes.get(Workspace, Attributes.Game.Mode, ""))
	local menu = Registry.find("MainMenuController")
	if menu and typeof(menu.getLobbyState) == "function" then
		local ok, lobby = pcall(menu.getLobbyState, menu)
		if
			ok
			and typeof(lobby) == "table"
			and typeof(lobby.mode) == "string"
			and lobby.awaitingChoice ~= true
		then
			mode = lobby.mode
		end
	end
	local parts = {}
	if HardnessConfig.Modes[mode] then
		table.insert(parts, GameModeConfig.modeTitle(mode, true))
	end
	local id = state.mapId
	if id == "" then
		id = tostring(Attributes.get(Workspace, Attributes.Game.CurrentMap, ""))
	end
	local map = if id ~= "" then MapConfig.get(id) else nil
	if map then
		table.insert(parts, map.displayName)
	end
	return table.concat(parts, " · ")
end

--[[ What it will be if nobody says anything, by the server's own rule (DifficultyVoteService): EASY for
     somebody who has not got past the first levels, MEDIUM for everybody else. ]]
local function unsaid(): string
	local level = player:GetAttribute(Attributes.Player.Level)
	local new = typeof(level) == "number" and level <= HardnessConfig.Newcomers
	local hardness = HardnessConfig.get(if new then HardnessConfig.Order[1] else HardnessConfig.Default)
	return if hardness then hardness.name else ""
end

local function nameOf(userId: number): string
	local ok, other = pcall(Players.GetPlayerByUserId, Players, userId)
	return if ok and other then other.DisplayName else "SOMEBODY"
end

-- ── the layout ──────────────────────────────────────────────────────────────

--[[
	Where everything is on a screen `width` by `height`, all of it reference px. Pure.

	`inset` is SafeArea's: how low Roblox's bar hangs, how far its buttons reach from the left
	and where the free part of it ends on the right.
]]
local function plan(width: number, height: number, inset: any, touch: boolean): any
	local low = height < BOARD.CompactHeight
	local four = width >= FOUR_WIDE
	local margin = if low or not four then 20 else BOARD.Margin
	margin = math.max(margin, math.ceil(inset.titleSafeX))
	local gap = if low or not four then 14 else BOARD.Gap
	local button = if touch then BOARD.ButtonHeightTouch else BOARD.ButtonHeight
	local hideWide = if touch then 116 else BOARD.HideButtonWidth

	--[[ Roblox's buttons. An engine that does not say how far they reach has a bar all the same,
	     and they are never wider than this. ]]
	local buttons = if inset.left > 0 then inset.left elseif inset.top > 0 then 200 else 0
	local beside = low and four and width - 2 * math.max(buttons + 12, margin + hideWide + 12) >= 340
	local top = if beside
		then math.max(6, inset.titleSafeY)
		else math.max(if low then 48 else BOARD.TopMin, inset.top + BOARD.TopClear, inset.titleSafeY)

	local result: any = { low = low, four = four, touch = touch }
	local y = top
	if not low then
		result.kicker = { x = margin, y = y, w = width - 2 * margin, h = BOARD.KickerRow }
		y += BOARD.KickerRow + 4
	end

	--[[ The title, and HIDE at the end of its row where the row is wide enough for both. On a screen
	     that is not, HIDE is over it, at the free end of the row that Roblox's buttons are in. ]]
	local row = if four then math.max(button, if low then 40 else 60) else 60
	local aside = if beside
		then math.max(buttons + 12, margin + hideWide + 12)
		elseif four then margin + hideWide + 16
		else margin
	result.title = { x = aside, y = y, w = width - 2 * aside, h = row }
	if four then
		local right = width - margin
		if beside and inset.right > 0 then
			-- What Roblox keeps for itself at the other end of its bar.
			right = math.min(right, inset.right - 8)
		end
		result.hide = { x = right - hideWide, y = y + (row - button) / 2, w = hideWide, h = button }
	end
	if not four then
		result.hide =
			{ x = width - margin - hideWide, y = math.max(top - button - 4, 4), w = hideWide, h = button }
	end
	y += row + (if low then 2 else 6)
	local fuseRow = if low then 18 else 26
	-- Beside Roblox's buttons the title is, and under them this has to be.
	local fuseY = if beside then math.max(y, inset.top - 4) else y
	y = fuseY
	y += fuseRow + (if low then 8 else 16)

	local bottom = height - math.max(if low then 10 else margin * 0.8, inset.titleSafeY)
	local turnout = if low then 18 else 22
	result.turnout = { x = margin, y = bottom - turnout, w = width - 2 * margin, h = turnout }
	bottom -= turnout + (if low then 6 else 14)

	local columns = if four then 4 else 2
	local rows = 4 / columns
	local w = math.floor(math.min((width - 2 * margin - gap * (columns - 1)) / columns, SHEET_WIDE))
	local h = math.floor(math.min((bottom - y - gap * (rows - 1)) / rows, w * SHEET_TALL))
	local wide = w * columns + gap * (columns - 1)
	local tall = h * rows + gap * (rows - 1)
	local left = math.floor((width - wide) / 2)
	-- What is over goes round the sheets, a little more of it under them than over them.
	local spare = math.max(bottom - y - tall, 0)
	local first = math.floor(y + spare * 0.42)
	result.sheets = {}
	for index = 1, 4 do
		local column, line = (index - 1) % columns, (index - 1) // columns
		result.sheets[index] = { x = left + column * (w + gap), y = first + line * (h + gap), w = w, h = h }
	end
	result.columns = columns
	-- And the words under them come up to them.
	result.turnout.y = math.min(result.turnout.y, first + tall + (if low then 6 else 18))

	local seconds = if low then 44 else 60
	result.seconds = { x = left + wide - seconds, y = fuseY - 6, w = seconds, h = fuseRow + 12 }
	result.fuse = {
		x = left,
		y = math.floor(fuseY + fuseRow / 2 - BOARD.FuseTrack / 2),
		w = wide - seconds - 8,
		h = BOARD.FuseTrack,
	}
	return result
end

-- Along the four, and up to HIDE, which is over the last of its row on every screen.
local function linkSelection()
	local columns = board.columns
	local hide = ui.hide
	for index, card in cards do
		local column = (index - 1) % columns
		local left = if column > 0 then cards[index - 1] else nil
		local right = if column < columns - 1 then cards[index + 1] else nil
		local above, below = cards[index - columns], cards[index + columns]
		card.hit.NextSelectionLeft = if left then left.hit else nil
		card.hit.NextSelectionRight = if right then right.hit else nil
		card.hit.NextSelectionUp = if above then above.hit else hide
		card.hit.NextSelectionDown = if below then below.hit else nil
	end
	hide.NextSelectionDown = cards[columns].hit
end

local refreshWords: () -> ()

local function relayout()
	if not screen then
		return
	end
	if not state.visible then
		state.dirty = true
		return
	end
	state.dirty = false
	local width, height = SafeArea.usable(screen)
	if width < 1 or height < 1 then
		return -- not measured yet: SafeArea.changed asks again
	end
	state.scheme = currentScheme()
	board = plan(width, height, SafeArea.read(), state.scheme == "Touch")

	local function put(object: GuiObject, rect: any)
		object.Position = UDim2.fromOffset(rect.x, rect.y)
		object.Size = UDim2.fromOffset(rect.w, rect.h)
	end
	ui.kicker.Visible = board.kicker ~= nil
	if board.kicker then
		put(ui.kicker, board.kicker)
	end
	local title = board.title
	-- By its middle, which is where the slam grows it from.
	ui.title.Position = UDim2.fromOffset(title.x + title.w / 2, title.y + title.h / 2)
	ui.title.Size = UDim2.fromOffset(title.w, title.h)
	ui.tape.Position = UDim2.fromOffset(title.x + title.w / 2, title.y + title.h - 1)
	put(ui.hide, board.hide)
	put(ui.turnout, board.turnout)
	ui.turnout.TextSize = if board.low then TEXT.Small else TEXT.Body
	put(ui.fuseTrack, board.fuse)
	ui.fuseFill.Position = UDim2.fromOffset(board.fuse.x, board.fuse.y)
	state.shown.fuseWidth = nil
	put(ui.seconds, board.seconds)
	ui.seconds.TextSize = if board.low then TEXT.Large else TEXT.Heading

	local first = board.sheets[1]
	ui.lamp.Size = UDim2.new(1, 0, 0, SafeArea.edges().top + first.y)
	local metrics = DifficultyCard.metrics(first.w, first.h, first.w < 250)
	for index, card in cards do
		DifficultyCard.setKeyboard(card, state.scheme == "Desktop")
		DifficultyCard.place(card, board.sheets[index], metrics)
	end
	linkSelection()
	refreshWords()
end

-- ── the words ───────────────────────────────────────────────────────────────

local function sizeTitle()
	if board then
		ui.title.TextSize = TouchLayout.fitText(
			ui.title.Text,
			FONT.Stencil,
			board.title.w - 8,
			if board.low then 36 else 58,
			18
		)
	end
end

function refreshWords()
	if not screen then
		return
	end
	local winner = HardnessConfig.get(state.winner)
	ui.kicker.Text = tracked(place())
	ui.title.Text = if winner then string.format(DECIDED, winner.name) else TITLE
	sizeTitle()

	local scheme = state.scheme
	local hint
	if scheme == "Touch" then
		hint = "TAP A SHEET"
	elseif scheme == "Gamepad" then
		hint = Glyph.forKeys({ Enum.KeyCode.ButtonA }, "Gamepad")
			.. (if state.alone then " PICK · " else " VOTE · ")
			.. Glyph.forKeys({ Enum.KeyCode.ButtonB }, "Gamepad")
			.. " HIDE"
	else
		hint = "1–4 OR CLICK A SHEET"
	end
	local cast = #state.votes
	local asked = math.max(state.voters, cast)
	-- The winner grows over this line, and who voted for it and what it does is on it already.
	ui.turnout.Visible = winner == nil
	if state.alone then
		ui.turnout.Text = string.format(TITLE_ALONE, unsaid()) .. " · " .. hint
	else
		ui.turnout.Text = string.format("%d OF %d VOTED · %s", cast, asked, hint)
			.. (if board and board.four then " · TIES GO TO THE EASIER ONE" else "")
	end
	ui.turnout.TextColor3 = if state.alone then COLOR.AccentBright else COLOR.TextSecondary
end

--[[ The faces, sheet by sheet, from the server's list with this player's own press laid over it. ]]
local function refreshVotes(slam: boolean)
	local lists: { [string]: { any } } = {}
	for _, card in cards do
		lists[card.id] = {}
	end
	local mine = state.myVote
	if lists[mine] then
		table.insert(lists[mine], { userId = player.UserId, name = player.DisplayName, mine = true })
	end
	for _, vote in state.votes do
		local list = lists[vote.id]
		if list and vote.userId ~= player.UserId then
			table.insert(list, { userId = vote.userId, name = nameOf(vote.userId), mine = false })
		end
	end
	for _, card in cards do
		DifficultyCard.setVoters(card, lists[card.id])
		DifficultyCard.setMine(card, card.id == mine, slam)
	end
end

-- ── showing and hiding ──────────────────────────────────────────────────────

--[[ The menu steps aside for this as it does for the map's vote, and the lobby clock's chip with it.
     Somebody alone is not counted down at. ]]
local function tellMenu()
	local quiet = state.alone and state.winner == nil and not state.closing
	local word = if not state.visible then "" elseif quiet then "quiet" else "up"
	if state.told ~= word then
		state.told = word
		callController("MainMenuController", "setVoteOpen", state.visible, "DifficultyPage", quiet)
	end
end

-- The pad on this player's pick, else on MEDIUM. Never while a panel is over this.
local function landPad()
	if state.covered or state.winner then
		return
	end
	local landing = nil
	for _, card in cards do
		if card.id == state.myVote or (landing == nil and card.id == HardnessConfig.Default) then
			landing = card
		end
	end
	landing = landing or cards[1]
	GamepadFocus.capture(landing and landing.hit)
end

local function setVisible(visible: boolean)
	if not screen or state.visible == visible then
		return
	end
	state.visible = visible
	screen.Enabled = visible
	tellMenu()
	if visible then
		FreeCursor.take(restore)
		state.covered = coverOpen()
		relayout()
		landPad()
	else
		FreeCursor.giveBack(restore)
		GamepadFocus.release(ui.hide)
		ui.cover.Visible = false
		state.closing = false
		state.closeAt = 0
	end
end

-- Gone, now, and nothing left that could bring it back.
local function putAway()
	local was = state.up
	state.up = false
	state.opensAt = 0
	setVisible(false)
	if was then
		DifficultyPage.changed:fire()
	end
end

local function startClose()
	if state.closing then
		return
	end
	if not state.visible then
		putAway()
		return
	end
	state.closing = true
	state.closeT = 0
	state.closeAt = 0
	state.shown.cover = nil
	ui.cover.BackgroundTransparency = 1
	ui.cover.Visible = true
	-- Its presses are over, so the pad is whoever's comes next.
	GamepadFocus.release(ui.hide)
end

-- Up it comes: the ground, the title striking on, the sheets put down one after another.
local function show()
	state.opensAt = 0
	state.t = 0
	state.groundT = 0
	state.striking = true
	state.heard = 0
	table.clear(state.shown)
	ui.ground.BackgroundTransparency = 1
	ui.title.TextTransparency = 1
	ui.cover.Visible = false
	ui.tape.Visible = false
	state.dirty = true
	setVisible(true)
	refreshVotes(false)
	for index, card in cards do
		DifficultyCard.deal(card, (index - 1) * BOARD.DealStagger)
	end
	if feel then
		feel:reset()
	end
	UiSound.play(CUE.ObjectiveChange)
	UiSound.play(CUE.MenuPage)
end

-- ── voting ──────────────────────────────────────────────────────────────────

local function flushVote()
	state.queued = false
	if not state.live or state.myVote == "" then
		return
	end
	state.lastSent = os.clock()
	state.trust = state.lastSent + TRUST
	Remotes.Event.CastDifficultyVote:FireServer(state.myVote)
end

local function castVote(id: string)
	if not state.live or state.winner or state.closing or state.myVote == id then
		return
	end
	-- Alone the first press is the answer, and a second is on top of it.
	if state.alone and state.myVote ~= "" then
		return
	end
	state.myVote = id
	UiSound.play(CUE.Stamp)
	local gap = state.lastSent + CAST_GAP - os.clock()
	state.trust = os.clock() + math.max(gap, 0) + TRUST
	if gap <= 0 then
		flushVote()
	elseif not state.queued then
		state.queued = true
		task.delay(gap, flushVote)
	end
	refreshVotes(true)
end

-- ── the remote ──────────────────────────────────────────────────────────────

--[[ The votes out of a payload: the rows that are what they should be, one for each person. ]]
local function readVotes(list: any): { any }
	local votes, seen = {}, {}
	if typeof(list) == "table" then
		for _, row in list do
			local userId = if typeof(row) == "table" then tonumber(row.userId) else nil
			if userId and not seen[userId] and HardnessConfig.get(row.id) then
				seen[userId] = true
				table.insert(votes, { userId = userId, id = row.id })
			end
		end
	end
	return votes
end

local function ask(payload: any)
	furnish()
	-- Over the last one's answer, if that is still up: then that is let go of first.
	setVisible(false)
	for _, card in cards do
		DifficultyCard.reset(card)
	end
	state.live = true
	state.up = true
	state.dismissed = false
	state.winner = nil
	state.decided = nil
	state.myVote = ""
	state.theirs = ""
	state.trust = 0
	state.votes = {}
	state.closeAt = 0
	state.closing = false
	state.shortenT = -1
	state.fuse = 1
	state.focused = nil
	state.endsAt = tonumber(payload.endsAt) or 0
	state.duration = math.max(state.endsAt - Workspace:GetServerTimeNow(), 1)
	local since = os.clock() - state.mapDecidedAt
	local vote = Registry.find("MapVoteController")
	local wait = if vote and vote:isOpen() and since < AFTER_MAP then AFTER_MAP - since else 0
	state.opensAt = os.clock() + wait
end

local function answer(winner: string)
	state.live = false
	state.winner = winner
	state.decided = winner
	if not state.visible then
		-- Decided before it was up, or behind HIDE: there is nothing left to ask.
		putAway()
		DifficultyPage.changed:fire()
		return
	end
	state.closeAt = os.clock() + HardnessConfig.Vote.Show
	tellMenu()
	refreshVotes(false)
	refreshWords()
	for _, card in cards do
		DifficultyCard.setFocus(card, false)
		DifficultyCard.resolve(card, card.id == winner)
	end
	state.striking = false
	ui.title.TextTransparency = 0
	ui.titlePunch:kick(TEN.HeaderPunch, TEN.HeaderTime)
	ui.tape.Visible = true
	UiSound.play(CUE.WaveCleared)
	DifficultyPage.changed:fire()
end

local function onState(payload: any)
	if typeof(payload) ~= "table" then
		return
	end
	local winner = HardnessConfig.get(payload.winner)
	if payload.open ~= true then
		if winner and state.live then
			state.votes = readVotes(payload.votes)
			state.voters = tonumber(payload.voters) or state.voters
			for _, vote in state.votes do
				if vote.userId == player.UserId then
					state.myVote = vote.id
				end
			end
			answer(winner.id)
		elseif winner then
			-- Somebody who was not here for the question still sees the answer on the menu's sheet.
			if not roundIsOn() and state.decided ~= winner.id then
				state.decided = winner.id
				DifficultyPage.changed:fire()
			end
		elseif state.live or state.up then
			-- Called off.
			state.live = false
			startClose()
		end
		return
	end
	--[[ One for a round that is on already is an old one: it is delivered to a client that was
	     still loading, as this connects. ]]
	if roundIsOn() then
		return
	end

	local new = not state.live
	if new then
		ask(payload)
	end
	state.alone = payload.alone == true
	state.voters = tonumber(payload.voters) or 0
	state.votes = readVotes(payload.votes)
	state.theirs = ""
	for _, vote in state.votes do
		if vote.userId == player.UserId then
			state.theirs = vote.id
		end
	end
	if state.myVote ~= state.theirs and os.clock() >= state.trust then
		state.myVote = state.theirs
	end
	--[[ The end moves: nearer when nobody who is left could change it, and back out when somebody
	     joins who could. The fuse runs to wherever it is now. ]]
	local ends = tonumber(payload.endsAt) or 0
	if not new and ends > 0 and ends ~= state.endsAt then
		if math.abs(state.endsAt - ends) >= BOARD.SettledBy then
			state.shortenFrom = state.fuse
			state.shortenT = 0
		end
		state.endsAt = ends
	end
	if state.visible then
		tellMenu()
		refreshVotes(false)
		refreshWords()
	end
	if new then
		DifficultyPage.asked:fire()
		DifficultyPage.changed:fire()
	end
end

-- ── the loop ────────────────────────────────────────────────────────────────

local function stepClock(dt: number, serverNow: number)
	local reduced = UiMotion.isReduced()
	local lobbyEnds = if LobbyClock.isRunning() then LobbyClock.getEndsAt() else 0
	local deadline = state.endsAt
	if lobbyEnds > 0 then
		deadline = if deadline > 0 then math.min(deadline, lobbyEnds) else lobbyEnds
	end
	local since = state.t - BOARD.FuseAt
	local ink = if state.alone
			or state.winner
			or deadline <= 0
			or since < 0
		then 0
		elseif reduced then alpha(since, FEEL.ReducedFade)
		else 1
	ink = math.floor(ink * 20 + 0.5) / 20

	local fraction = math.clamp((deadline - serverNow) / state.duration, 0, 1)
	if state.shortenT >= 0 then
		state.shortenT += dt
		local a = if reduced then 1 else alpha(state.shortenT, BOARD.ShortenTime)
		fraction = lerp(state.shortenFrom, fraction, UiMotion.ease.outQuad(a))
		if a >= 1 then
			state.shortenT = -1
		end
	end
	state.fuse = fraction

	if changed("fuseInk", ink) then
		ui.fuseTrack.Visible = ink > 0
		ui.fuseFill.Visible = ink > 0
		ui.spark.Visible = ink > 0
		ui.fuseTrack.BackgroundTransparency = 1 - (1 - BOARD.FuseTrackTransparency) * ink
		ui.fuseFill.BackgroundTransparency = 1 - ink
	end
	if ink > 0 then
		local fuse = board.fuse
		local width = math.floor(fuse.w * fraction * 2 + 0.5) / 2
		if changed("fuseWidth", width) then
			ui.fuseFill.Size = UDim2.fromOffset(width, fuse.h)
			ui.spark.Position = UDim2.fromOffset(fuse.x + width, fuse.y + fuse.h / 2)
		end
		local flicker = if not reduced and math.floor(state.t * BOARD.SparkHz) % 2 == 1
			then BOARD.SparkFlicker
			else 0
		if changed("spark", 1 - ink * (1 - flicker)) then
			ui.spark.BackgroundTransparency = 1 - ink * (1 - flicker)
		end
	end

	-- Under a full panel the lobby's chip has the time.
	local seconds = if LobbyClock.isShown() then 0 else ink
	if changed("secondsInk", seconds) then
		ui.seconds.Visible = seconds > 0
		ui.seconds.TextTransparency = 1 - seconds
	end
	if ink <= 0 then
		return
	end
	local shared = lobbyEnds > 0 and lobbyEnds - deadline <= SAME_CLOCK
	local value = math.max(math.ceil((if shared then lobbyEnds else deadline) - serverNow), 0)
	local before = state.shown.seconds
	if changed("seconds", value) then
		ui.seconds.Text = tostring(value)
		ui.seconds.TextColor3 = if value <= BOARD.UrgentAt then COLOR.AccentBright else COLOR.TextSecondary
		if not shared and seconds > 0 and typeof(before) == "number" and value < before then
			if value == 5 or value == 4 then
				UiSound.play(CUE.ClockTick)
			elseif value >= 1 and value <= 3 then
				UiSound.play(CUE.ClockTickFinal)
			end
		end
	end
end

local function update(dt: number)
	if not state.up then
		return
	end
	local now = os.clock()
	local serverNow = Workspace:GetServerTimeNow()

	if not state.visible then
		if state.dismissed then
			return
		end
		if state.opensAt > 0 and now >= state.opensAt then
			show()
		end
		return
	end

	-- What was over this has gone: the pad comes back to it.
	local covered = coverOpen()
	local uncovered = state.covered and not covered
	state.covered = covered
	if uncovered and GuiService.SelectedObject == nil and not state.closing then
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
			putAway()
			return
		end
	elseif state.closeAt > 0 and now >= state.closeAt then
		startClose()
	elseif state.live and state.endsAt > 0 and serverNow > state.endsAt + SILENCE then
		state.live = false
		startClose()
	end

	-- The press here has had its time, and the server still says otherwise.
	if state.live and state.myVote ~= state.theirs and now >= state.trust then
		state.myVote = state.theirs
		refreshVotes(false)
	end

	state.t += dt
	state.groundT += dt
	local reduced = UiMotion.isReduced()
	local lit = alpha(state.groundT, if reduced then FEEL.ReducedFade else BOARD.OpenFade)
	local ground = math.floor((1 - lit) * 100 + 0.5) / 100
	if changed("ground", ground) then
		ui.ground.BackgroundTransparency = ground
		if ground <= 0 then
			-- It is dark now, and the map's own page has nothing more to say.
			callController("MapVoteController", "leave")
		end
	end

	if state.striking then
		local on, done = UiMotion.strikeAt(state.t, FEEL.StrikeSafe)
		local fade = math.floor((1 - on) * 100 + 0.5) / 100
		if changed("title", fade) then
			ui.title.TextTransparency = fade
		end
		state.heard = UiMotion.strikeTicks(state.t, FEEL.StrikeSafe, CUE.TubeStrike, state.heard)
		if done then
			state.striking = false
		end
	end
	ui.titlePunch:step(dt)

	if feel then
		feel:setQuiet(state.t < BOARD.OpenFade)
		feel:step(dt, 1)
	end
	if board then
		stepClock(dt, serverNow)
	end
	for _, card in cards do
		DifficultyCard.step(card, dt)
	end
end

-- ── the build ───────────────────────────────────────────────────────────────

local function build()
	local gui = Instance.new("ScreenGui")
	gui.Name = "FL_Difficulty"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	--[[ The map vote's own layer, and made after it, so in front of it. ]]
	gui.DisplayOrder = UITheme.DisplayOrder.Vote
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")
	trove:add(gui)
	screen = gui
end

-- What is in it, built when somebody first reaches for it: see UI/Later.
local function fill()
	local gui = screen :: ScreenGui
	local layer = ScaleLayer.new(gui, "Scaled")
	--[[ The ground takes every press that misses a sheet. It is one flat color, and has to be:
	     what is torn out of the paper is painted with it (DifficultyCard). ]]
	ui.ground = Widgets.scrim(layer, 0)
	ui.ground.Name = "Ground"

	--[[ The lamp over the table: from the edge of the glass down, gone before the sheets begin. In a
	     frame that goes to the glass, for the light not to stop at a notch. ]]
	local backdrop = Widgets.frame(layer, "Backdrop", COLOR.Background, 1)
	backdrop.Size = UDim2.fromScale(1, 1)
	SafeArea.cover(backdrop)
	local lamp = Widgets.frame(backdrop, "Lamp", COLOR.AccentDim, 0)
	lamp.Size = UDim2.new(1, 0, 0, 240)
	local glow = Instance.new("UIGradient")
	glow.Rotation = 90
	glow.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.82),
		NumberSequenceKeypoint.new(0.6, 0.94),
		NumberSequenceKeypoint.new(1, 1),
	})
	glow.Parent = lamp
	ui.lamp = lamp

	local root = Widgets.frame(layer, "Board", COLOR.Background, 1)
	root.Size = UDim2.fromScale(1, 1)
	-- The pad walks the sheets and HIDE, and never off onto what is behind them.
	root.SelectionGroup = true
	root.SelectionBehaviorUp = Enum.SelectionBehavior.Stop
	root.SelectionBehaviorDown = Enum.SelectionBehavior.Stop
	root.SelectionBehaviorLeft = Enum.SelectionBehavior.Stop
	root.SelectionBehaviorRight = Enum.SelectionBehavior.Stop

	ui.kicker = faceLabel(root, "Kicker", FACE.Credit, TEXT.Small, COLOR.TextSecondary)
	ui.kicker.TextXAlignment = Enum.TextXAlignment.Center
	ui.kicker.TextTruncate = Enum.TextTruncate.AtEnd

	ui.title = faceLabel(root, "Title", FACE.Typed, 58, COLOR.TextPrimary)
	ui.title.AnchorPoint = Vector2.new(0.5, 0.5)
	ui.title.TextXAlignment = Enum.TextXAlignment.Center
	ui.title.Text = TITLE
	local slam = Instance.new("UIScale")
	slam.Parent = ui.title
	ui.titlePunch = UiMotion.Punch.new(slam)
	ui.tape = Widgets.hazardBand(root, "Tape", TEN.BandHeight)
	ui.tape.AnchorPoint = Vector2.new(0.5, 0.5)
	ui.tape.Size = UDim2.fromOffset(180, TEN.BandHeight)
	ui.tape.Visible = false

	ui.fuseTrack = Widgets.frame(root, "FuseTrack", COLOR.Border, BOARD.FuseTrackTransparency)
	ui.fuseFill = Widgets.frame(root, "Fuse", COLOR.Accent, 0)
	ui.spark = Widgets.frame(root, "Spark", COLOR.AccentBright, 0)
	ui.spark.AnchorPoint = Vector2.new(0.5, 0.5)
	ui.spark.Size = UDim2.fromOffset(BOARD.SparkSize, BOARD.SparkSize)
	for _, piece in { ui.fuseTrack, ui.fuseFill, ui.spark } do
		piece.Visible = false
	end
	ui.seconds = faceLabel(root, "Seconds", FACE.Headline, TEXT.Heading, COLOR.TextSecondary)
	ui.seconds.TextXAlignment = Enum.TextXAlignment.Right
	ui.seconds.Visible = false

	ui.turnout = faceLabel(root, "Turnout", FACE.Credit, TEXT.Body, COLOR.TextSecondary)
	ui.turnout.TextXAlignment = Enum.TextXAlignment.Center
	ui.turnout.TextTruncate = Enum.TextTruncate.AtEnd

	local sheets = Widgets.frame(root, "Sheets", COLOR.Background, 1)
	sheets.Size = UDim2.fromScale(1, 1)
	ui.sheets = sheets
	feel = MenuFeel.new(trove)
	for index, hardness in HardnessConfig.List do
		local card = DifficultyCard.new(sheets, hardness, index)
		cards[index] = card
		trove:connect(card.hit.Activated, function()
			if state.visible then
				castVote(card.id)
			end
		end)
		feel:track(card.hit, function(on: boolean)
			if state.visible and not state.winner then
				DifficultyCard.setFocus(card, on)
			end
		end)
	end

	--[[ A way out that does not take a vote back: what is voted stays the server's, and somebody
	     who wants the shop or the scoreboard has it. ]]
	ui.hide = Widgets.button(root, "Hide")
	local outline = Widgets.stroke(ui.hide, COLOR.Border, 1)
	local word = faceLabel(ui.hide, "Label", FACE.Label, TEXT.Body, COLOR.TextSecondary)
	word.Size = UDim2.fromScale(1, 1)
	word.TextXAlignment = Enum.TextXAlignment.Center
	word.Text = "HIDE  ×"
	trove:connect(ui.hide.Activated, function()
		DifficultyPage:dismiss()
	end)
	feel:track(ui.hide, function(on: boolean)
		outline.Color = if on then COLOR.BorderBright else COLOR.Border
		word.TextColor3 = if on then COLOR.TextPrimary else COLOR.TextSecondary
	end)

	ui.cover = Widgets.frame(layer, "Cover", COLOR.Background, 1)
	ui.cover.Size = UDim2.fromScale(1, 1)
	ui.cover.ZIndex = 10
	ui.cover.Visible = false
	SafeArea.cover(ui.cover)
end

-- ── the API ─────────────────────────────────────────────────────────────────

--[[ Whether tonight is being voted on, or its answer shown, on this player's screen: from the
     question on, which is a moment before it is drawn, and not once they have hidden it. ]]
function DifficultyPage:isOpen(): boolean
	return state.up and not state.dismissed
end

--[[ What was decided, from the answer until the round it is for has started; nil otherwise. A
     vote that is open has none, which is how VOTE NOW tells the two apart. ]]
function DifficultyPage:getDecided(): string?
	return state.decided
end

-- Back up, after HIDE, for as long as there is something to vote on.
function DifficultyPage:open()
	if screen and state.live and not state.visible and not roundIsOn() then
		state.up = true
		state.dismissed = false
		state.opensAt = os.clock()
		DifficultyPage.changed:fire()
	end
end

-- Away, without a sound: the round is on, or somebody else has the screen.
function DifficultyPage:close()
	if state.live then
		state.dismissed = true
	end
	if state.up then
		putAway()
	end
end

-- HIDE. It stays hidden until there is a new question; the vote stands.
function DifficultyPage:dismiss()
	if not state.visible then
		return
	end
	self:close()
	UiSound.play(CUE.MenuBack)
end

function DifficultyPage:init()
	if HardnessConfig.Enabled then
		build()
		furnish = Later.on("DifficultyPage", fill)
	end
end

function DifficultyPage:start()
	if not HardnessConfig.Enabled or not screen then
		return
	end
	--[[ The round is on: whatever is up goes, and the answer has been used. Before the remotes, so
	     that one which is delivered as it connects finds the round as it is. ]]
	local function onRound()
		if roundIsOn() then
			state.live = false
			state.decided = nil
			if state.visible then
				startClose()
			elseif state.up then
				putAway()
			end
		end
	end
	trove:connect(Workspace:GetAttributeChangedSignal(Attributes.Game.RoundState), onRound)
	onRound()

	trove:connect(Remotes.Event.MapVoteResult.OnClientEvent, function(payload: any)
		state.mapDecidedAt = os.clock()
		state.mapId = if typeof(payload) == "table" and typeof(payload.winner) == "string"
			then payload.winner
			else ""
	end)
	-- Another map is being chosen: this was about the last one.
	trove:connect(Remotes.Event.MapVoteStarted.OnClientEvent, function()
		state.live = false
		state.decided = nil
		state.mapId = ""
		putAway()
		-- This is what comes next. The map's own page has come in by then, and nothing moves on it but the clock.
		task.delay(1.5, furnish)
	end)
	-- Nobody is going into a round any more: what was decided was for one that is not coming.
	trove:connect(Remotes.Event.LobbyStateChanged.OnClientEvent, function(lobby: any)
		if
			state.decided
			and typeof(lobby) == "table"
			and (
				lobby.awaitingChoice == true
				or (typeof(lobby.mode) == "string" and not HardnessConfig.Modes[lobby.mode])
			)
		then
			state.decided = nil
			DifficultyPage.changed:fire()
		end
	end)
	trove:connect(Remotes.Event.DifficultyVoteState.OnClientEvent, onState)

	trove:connect(screen:GetPropertyChangedSignal("AbsoluteSize"), relayout)
	trove:add(SafeArea.changed:connect(relayout))
	local input = Registry.find("InputController")
	if input and input.schemeChanged then
		trove:add(input.schemeChanged:connect(function()
			relayout()
			if state.visible and GuiService.SelectedObject == nil then
				landPad()
			end
		end))
	end

	trove:connect(UserInputService.InputBegan, function(pressed: InputObject, processed: boolean)
		if not state.visible or processed or state.covered then
			return
		end
		local index = table.find(KEYS, pressed.KeyCode) or table.find(PAD_KEYS, pressed.KeyCode)
		if index and cards[index] then
			castVote(cards[index].id)
		end
	end)
	trove:add(WayBack.on(screen, function()
		DifficultyPage:dismiss()
	end))
	trove:connect(RunService.RenderStepped, update)
	trove:connect(GuiService.MenuOpened, function()
		state.robloxMenu = true
	end)
	trove:connect(GuiService.MenuClosed, function()
		state.robloxMenu = false
	end)
end

function DifficultyPage:destroy()
	setVisible(false)
	trove:destroy()
end

Registry.register("DifficultyPage", DifficultyPage)

return DifficultyPage
