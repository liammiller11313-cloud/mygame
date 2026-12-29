--!nonstrict
--[[
	PlayController — the four ways into a round.

	PLAY on the menu goes straight to the mode cards, and a mode goes straight to
	the matchmaker, which chooses a server on the player's behalf. That is the
	right default and a poor ceiling: it is very good at putting you in A round
	and has no answer at all for putting you in a round with three named people.

	So PARTY, JOIN CODE and SERVERS, over the cards, each open this on their own
	page (openAt), and it has the ways in that a mode does not:

	  QUICK PLAY     back to the mode cards, which are the quick way. Still first,
	                 and still one press from here.
	  PARTY          the people you are with, everybody else here to invite, and a
	                 code to hand out. What is on that page is UI/PartyPage's.
	  JOIN LOBBY     somebody else's code.
	  FIND SERVERS   the public browser as a list you choose from, rather than a
	                 sort somebody else already ran.

	── IT DECIDES NOTHING ───────────────────────────────────────────────────────
	Same rule as the shop and the career panel. No code is validated here, no
	server is judged joinable here, nothing is teleported from here. Every button
	sends a request and draws what LobbyService says came back — including the
	refusals, which are the whole reason a create in Studio says "Studio cannot
	reserve a server" rather than doing nothing at all.

	── ITS OWN MODULE ───────────────────────────────────────────────────────────
	Not four more sections of MainMenuController, whose top-level locals are a
	budget: Luau allows 200 in a file and audit.py fails it at 185. The menu
	opens this the same way it opens the shop, and hands QUICK PLAY straight
	back to its own mode page.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AudioConfig = require(Shared.Config.AudioConfig)
local CampaignConfig = require(Shared.Config.CampaignConfig)
local GameModeConfig = require(Shared.Config.GameModeConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Trove = require(Shared.Util.Trove)
local UITheme = require(Shared.Config.UITheme)

local FreeCursor = require(script.Parent.FreeCursor)
local GamepadFocus = require(script.Parent.GamepadFocus)
local PartyPage = require(script.Parent.PartyPage)
local ScaleLayer = require(script.Parent.ScaleLayer)
local UiSound = require(script.Parent.UiSound)
local WayBack = require(script.Parent.WayBack)
local Widgets = require(script.Parent.Widgets)

local COLOR = UITheme.Color
local FONT = UITheme.Font
local LAYOUT = UITheme.Layout
local PANEL = UITheme.Panel
local SHAPE = UITheme.Shape
local TEXT = UITheme.TextSize
local MM = GameModeConfig.Matchmaking
local MODES = GameModeConfig.Modes

local player = Players.LocalPlayer

local PANEL_WIDTH = 820
local PANEL_MAX_HEIGHT = 560
local HEADER_HEIGHT = PANEL.HeaderHeight
local FOOTER_HEIGHT = PANEL.FooterHeight
local RULE_LIFT = 3

--[[ The four actions down the left, the detail for the chosen one on the right.
     A fraction so it survives a phone, exactly as the shop's LIST_WIDTH does. ]]
local ACTION_WIDTH = 0.36
local COLUMN_GAP = 14
local ACTION_HEIGHT = 62

--[[ Where the per-action control (mode row, code box or server list) begins.
     A constant for the same reason CareerController's BODY_TOP is one: build
     and applyTouchSizing both need it, and two copies of the sum drift. ]]
local CONTROL_TOP = HEADER_HEIGHT + LAYOUT.PanelPadding + TEXT.Heading + 8 + 104

--[[
	The three sizes a finger changes, and why.

	This panel is drawn at ScaleLayer's 0.75 floor on a phone, so a reference
	pixel is three quarters of a real one. A 34-pixel server row is 26 real —
	well under the 42 that PANEL.RowHeightTouch works out to — and the rows are
	stacked touching, so a mis-tap does not miss, it joins the wrong server. The
	commit button was worse at 22 real pixels, on the control that creates a
	lobby.

	The code box grows too. It is the one thing on this screen a player types
	into, and a text field you have to hit twice before the keyboard opens is the
	most annoying possible version of that.
]]
local SERVER_ROW_HEIGHT = 34
local MODE_ROW_HEIGHT = 34
local TOUCH_HEIGHT = PANEL.RowHeightTouch
--[[ START is what the PARTY page is for, so its button is as wide as the column
     over it, less READY where there is somebody to be ready for. ]]
local READY_WIDTH = 170
local COMMIT_WIDTH = 210
-- The six boxes a code is typed into on JOIN LOBBY.
local DIGIT_GAP = 8
local DIGIT_HEIGHT = 76
--[[ Tall enough to HOLD a full-size button plus its inset, not merely to
     equal one — an inset button inside a 56-pixel footer is 46, which is 34
     real pixels and still under the standard the footer grew for. ]]
local FOOTER_HEIGHT_TOUCH = TOUCH_HEIGHT + 8

local MESSAGE_SECONDS = 5.0

--[[ How long a request may sit unanswered before the button comes back. Every
     path on the server answers, including the refusals, so this only fires on a
     dropped remote — and the cost of not having it is a CREATE button stuck on
     "…" with no way to retry but navigating away and back. ]]
local REQUEST_TIMEOUT = 8

--[[
	The four, in the order a player wants them.

	QUICK PLAY first and phrased as the default, because it IS: somebody who
	opened this screen by reflex should be able to press the top item and get the
	game they had before any of this existed.
]]
local ACTIONS = {
	{
		id = "Quick",
		title = "QUICK PLAY",
		line = "Straight into the fullest round we can find.",
		detail = "The game picks. It prefers a server that already has people in it — a horde needs a crowd, and four survivors spread across four servers is four lonely maps. In a party you stay together.\n\nPick a mode on the next screen.",
		verb = "CHOOSE A MODE",
	},
	{
		id = "Create",
		title = "PARTY",
		line = "Gather people here, then go together.",
		detail = "",
		verb = "OPEN A PARTY",
	},
	{
		id = "Join",
		title = "JOIN LOBBY",
		line = "Somebody read you a code.",
		detail = "Type the six letters and digits your friend reads you.",
		verb = "JOIN",
	},
	{
		id = "Find",
		title = "FIND SERVERS",
		line = "Every round you could walk into.",
		detail = "The same list the matchmaker reads, shown rather than sorted. A round still open to joiners is a round you can pick.",
		verb = "REFRESH",
	},
}

--[[ What LobbyService's reason codes mean, in words. Server-side they are short
     tokens so the sentence can change here without a deploy. ]]
local REASONS: { [string]: string } = {
	studio = "STUDIO CANNOT RESERVE A SERVER — PRESS PLAY INSTEAD.",
	unavailable = "LOBBIES ARE UNAVAILABLE RIGHT NOW. TRY QUICK PLAY.",
	badcode = "THAT IS NOT A CODE. SIX CHARACTERS, LETTERS AND DIGITS.",
	notfound = "NO LOBBY WITH THAT CODE. IT MAY HAVE EXPIRED.",
	teleport = "COULD NOT REACH THAT SERVER.",
	alreadyhere = "YOU ARE ALREADY WHERE THAT CODE LEADS.",
	nothost = "ONLY THE PERSON WHO OPENED THE PARTY CAN DO THAT.",
	inparty = "YOU ARE ALREADY IN SOMEBODY ELSE'S PARTY.",
	busy = "THEY ARE ALREADY IN A PARTY.",
	pending = "THEY HAVE AN INVITE WAITING ALREADY.",
	full = "THE PARTY IS FULL.",
	notnow = "THEY SAID NOT NOW. ASK AGAIN IN A LITTLE WHILE.",
	often = "YOU HAVE ASKED THEM A LOT. GIVE THEM A MINUTE.",
	-- Whose party it was goes in as it is shown.
	removed = "%s TOOK YOU OUT OF THE PARTY.",
	launching = "THE PARTY IS ALREADY ON ITS WAY.",
	-- The mode and the two numbers go in as it is shown.
	toofew = "%s NEEDS %d PLAYERS. THE PARTY HAS %d.",
	notmoved = "NOT EVERYBODY COULD BE MOVED. PRESS START TO TRY AGAIN.",
	-- Whose party it was goes in as it is shown.
	leftbehind = "%s WENT WITHOUT YOU. PRESS JOIN TO FOLLOW.",
	inside = "YOU ARE ALREADY IN THAT SERVER.",
}

local PlayController = {}

local trove = Trove.new()
local rowTrove = Trove.new()

local gui: ScreenGui
local panel: Frame
local detailTitle: TextLabel
local detailBody: TextLabel
--[[ The party as the server last described it. Never written by anything but
     the PartyState handler — every button here asks and redraws when the answer
     comes back, exactly as the rest of this panel already does. ]]
local party = {
	inParty = false,
	host = "",
	members = {} :: { string },
	mode = "",
	invitedBy = "",
	code = "",
	-- Usernames again: who has said READY, and who has been asked and not answered.
	ready = {} :: { string },
	invited = {} :: { string },
}
-- UI/PartyPage, once the panel it stands in is built.
local page: any = nil
local codeBox: TextBox
-- One round box for each character of a code, drawn from what is in codeBox.
local digits: { { frame: Frame, label: TextLabel, edge: UIStroke } } = {}
local modeRow: Frame
local serverList: ScrollingFrame
local footRule: Frame
local actionButton: TextButton
local actionLabel: TextLabel
local hint: TextLabel

local state = {
	open = false,
	suppressed = false,
	choice = "Quick",
	mode = MODES.Classic,
	pending = false,
	messageUntil = 0,
	firstRow = nil :: GuiButton?,
}

local restore = {
	cameraMode = nil :: any,
	cameraZoom = nil :: any,
	cameraMinZoom = nil :: any,
	mouseIcon = nil :: any,
}

local actionRows: { { button: TextButton, title: TextLabel, line: TextLabel, id: string } } = {}

-- ── helpers ─────────────────────────────────────────────────────────────────

local function callController(name: string, method: string, ...: any)
	local controller = Registry.find(name)
	if controller and typeof(controller[method]) == "function" then
		pcall(controller[method], controller, ...)
	end
end

--[[ Asked at layout time rather than remembered, so a scheme change between two
     openings is picked up on the next one. ]]
local function isTouch(): boolean
	local input = Registry.find("InputController")
	if not input or typeof(input.isTouchScheme) ~= "function" then
		return false
	end
	local ok, touch = pcall(input.isTouchScheme, input)
	return ok and touch == true
end

-- As tall as a finger needs on the PARTY page whatever is in the hand: START is there.
local function footerHeight(): number
	return if isTouch() or state.choice == "Create" then FOOTER_HEIGHT_TOUCH else FOOTER_HEIGHT
end

--[[ What the rest of the game calls somebody in this server. A party's people come
     from the server by username, because no two players share one. ]]
local function shownName(name: string): string
	local who = Players:FindFirstChild(name)
	return if who and who:IsA("Player") then who.DisplayName else name
end

local function menuIsOpen(): boolean
	local menu = Registry.find("MainMenuController")
	if not menu or typeof(menu.isOpen) ~= "function" then
		return false
	end
	local ok, open = pcall(menu.isOpen, menu)
	return ok and open == true
end

local function setSuppressed(value: boolean)
	if state.suppressed == value then
		return
	end
	state.suppressed = value
	callController("InputController", "setEnabled", not value)
	callController("CrosshairController", "setVisible", not value)
	callController("PromptController", "setEnabled", not value)
	callController("TouchController", "setVisible", not value)
end

local function claimCursor(value: boolean)
	if value then
		FreeCursor.take(restore)
	else
		FreeCursor.giveBack(restore)
	end
end

local function showMessage(text: string, color: Color3)
	hint.Text = text
	hint.TextColor3 = color
	state.messageUntil = os.clock() + MESSAGE_SECONDS
end

-- ── drawing ─────────────────────────────────────────────────────────────────

local function currentAction(): any
	for _, entry in ACTIONS do
		if entry.id == state.choice then
			return entry
		end
	end
	return ACTIONS[1]
end

--[[ Everything whose size depends on the input scheme, in one place. Run at
     build so the first frame is right, and again on every open so a scheme
     change between two openings is picked up. The server rows and the mode
     buttons size themselves as they are created — both are rebuilt after this
     runs, so they read the same answer. ]]
--[[
	Moves the panel clear of the on-screen keyboard, and back again.

	The size is asked for in REAL pixels and the panel lives inside a ScaleLayer,
	so it has to be divided by the factor before it means anything here — the
	same conversion ScaleLayer.getFactor exists for. Half the keyboard is enough:
	the panel only has to clear the field, not the whole thing, and lifting by
	the full height would push the header off the top of a short phone.
]]
local function liftForKeyboard(active: boolean)
	if not panel then
		return
	end
	local lift = 0
	if active and isTouch() then
		local factor = ScaleLayer.getFactor()
		local keyboard = UserInputService.OnScreenKeyboardSize.Y
		if factor > 0 and keyboard > 0 then
			lift = (keyboard / factor) * 0.5
		end
	end
	panel.Position = UDim2.new(0.5, 0, 0.5, -lift)
end

--[[
	Where the list of servers starts: under the mode row, which picks what it lists.

	One function so the build and the resize pass cannot disagree about it. The
	mode row's own height already varies by input scheme, so this reads the same
	number it does rather than a copy of it. (The PARTY page has a list of its own,
	and says where the mode row goes on it: applyTouchSizing.)
]]
local function listTopFor(): number
	if state.choice ~= "Find" then
		return CONTROL_TOP
	end
	local rowHeight = if isTouch() then TOUCH_HEIGHT else MODE_ROW_HEIGHT
	return CONTROL_TOP + rowHeight + LAYOUT.ElementGap
end

--[[ The detail column's left inset, which is a term in three positions and was
     spelled out at each of them. ]]
local function detailLeftOffset(): number
	return LAYOUT.PanelPadding + COLUMN_GAP
end

local function applyTouchSizing()
	local foot = footerHeight()
	if footRule then
		-- A gap over the button, which has a line of its own.
		footRule.Position = UDim2.new(0, 0, 1, -foot - RULE_LIFT)
	end
	local people = state.choice == "Create"
	--[[ The detail column in plain pixels, for the PARTY page, which has sums to do in
	     it. panel.Size is always an offset (refreshPanelSize). ]]
	local columnLeft = panel.Size.X.Offset * ACTION_WIDTH + detailLeftOffset()
	local column = panel.Size.X.Offset - columnLeft - LAYOUT.PanelPadding
	if hint then
		hint.Size = if people
			then UDim2.fromOffset(columnLeft - LAYOUT.PanelPadding - 8, foot)
			else UDim2.new(0.6, 0, 0, foot)
		hint.TextWrapped = people
	end
	local commitHeight = if isTouch() or people then TOUCH_HEIGHT else foot - 10
	if actionButton then
		local ready = page and page.ready
		local beside = if people and ready and ready.Visible then READY_WIDTH + 8 else 0
		actionButton.Size = UDim2.fromOffset(if people then column - beside else COMMIT_WIDTH, commitHeight)
		if ready then
			ready.Position = UDim2.new(0, columnLeft, 1, actionButton.Position.Y.Offset)
			ready.Size = UDim2.fromOffset(READY_WIDTH, commitHeight)
		end
	end
	if modeRow then
		local modesTop = CONTROL_TOP
		if people and page and column > 0 then
			modesTop = page:layout(
				columnLeft,
				column,
				HEADER_HEIGHT + LAYOUT.PanelPadding,
				if isTouch() then TOUCH_HEIGHT else MODE_ROW_HEIGHT,
				foot,
				panel.Size.Y.Offset
			)
		end
		modeRow.Position = UDim2.new(ACTION_WIDTH, detailLeftOffset(), 0, modesTop)
		modeRow.Size = UDim2.new(
			1 - ACTION_WIDTH,
			-(LAYOUT.PanelPadding * 2 + COLUMN_GAP),
			0,
			if isTouch() then TOUCH_HEIGHT else MODE_ROW_HEIGHT
		)
	end
	if codeBox then
		codeBox.Size = UDim2.new(1 - ACTION_WIDTH, -(LAYOUT.PanelPadding * 2 + COLUMN_GAP), 0, DIGIT_HEIGHT)
	end
	if serverList then
		local listTop = listTopFor()
		serverList.Position = UDim2.new(ACTION_WIDTH, detailLeftOffset(), 0, listTop)
		serverList.Size =
			UDim2.new(1 - ACTION_WIDTH, -(LAYOUT.PanelPadding * 2 + COLUMN_GAP), 1, -(listTop + foot + 12))
	end
end

--[[
	Lobby requests, spaced past the server's cooldown.

	LobbyService answers CreateLobby, JoinLobby, RequestServerList, PartyInvite
	and PartyLaunch through one per-player cooldown and DROPS anything inside it
	without a reply. A mode change followed by REFRESH or START, or two invites
	in a row, used to sit on "…" and then say the server never answered. These
	go out in order, one per cooldown.
]]
local LOBBY_GAP = MM.LobbyRequestCooldown + 0.1
local lastLobbyAt = -math.huge
local lobbyQueue: { () -> () } = {}
local lobbyPumping = false

local function lobbySend(send: () -> ())
	table.insert(lobbyQueue, send)
	if lobbyPumping then
		return
	end
	lobbyPumping = true
	task.spawn(function()
		while #lobbyQueue > 0 do
			local wait = lastLobbyAt + LOBBY_GAP - os.clock()
			if wait > 0 then
				task.wait(wait)
			end
			local nextSend = table.remove(lobbyQueue, 1)
			lastLobbyAt = os.clock()
			if nextSend then
				pcall(nextSend)
			end
		end
		lobbyPumping = false
	end)
end

--[[ A row's hover that puts its resting card fill back. Without a restore the
     shared helper left a row transparent after one pass of the pointer. ]]
local function raisedHover(button: GuiButton)
	local color, transparency = button.BackgroundColor3, button.BackgroundTransparency
	Widgets.rowHover(rowTrove, button, function()
		button.BackgroundColor3 = color
		button.BackgroundTransparency = transparency
	end)
end

local function refresh()
	if not state.open then
		return
	end
	local action = currentAction()

	for _, row in actionRows do
		local selected = row.id == state.choice
		row.title.TextColor3 = if selected then COLOR.Accent else COLOR.TextPrimary
		row.line.TextColor3 = if selected then COLOR.TextSecondary else COLOR.TextDim
		row.button.BackgroundTransparency = if selected then PANEL.ActionFill else PANEL.RaisedFill
	end

	detailTitle.Text = action.title
	detailBody.Text = action.detail
	local people = state.choice == "Create"
	detailTitle.Visible = not people
	detailBody.Visible = not people
	if page.shown ~= people then
		page:setShown(people, state.firstRow)
	else
		page:refresh()
	end

	--[[ Only one of these three belongs to any given action, and they are
	     mutually exclusive rather than stacked: a code box under a server list
	     would invite typing a code into a screen that does not read one. ]]
	--[[ On FIND too: the browser lists one mode, and with the row only on the
	     party page FIND only ever showed Classic rounds. ]]
	modeRow.Visible = state.choice == "Create" or state.choice == "Find"
	codeBox.Visible = state.choice == "Join"
	serverList.Visible = state.choice == "Find"
	-- Which READY is up, and how wide START may be with it, is this same news.
	applyTouchSizing()

	--[[ The button says what pressing it will actually do, which on the party
	     page is three different things. A single verb here was fine while CREATE
	     meant one irreversible act; it now opens a party, starts one, or is the
	     wrong control entirely for somebody who is only a member. ]]
	local verb = action.verb
	if state.choice == "Create" and party.inParty then
		verb = if party.host == player.Name then "START" else "LEAVE PARTY"
	end
	actionLabel.Text = if state.pending then "…" else verb
	--[[ Lit on the one page where it is what everybody is waiting for. A member's is
	     the way out, and stays as quiet as any other button. ]]
	local lit = people and party.inParty and party.host == player.Name
	actionLabel.TextColor3 = if state.pending
		then COLOR.TextDim
		elseif lit then COLOR.Background
		else COLOR.TextPrimary
	actionLabel.TextSize = if people then TEXT.Large else TEXT.Body
	actionButton.BackgroundColor3 = if lit and not state.pending then COLOR.Accent else COLOR.PanelRaised
	actionButton.Active = not state.pending

	for _, child in modeRow:GetChildren() do
		if child:IsA("TextButton") then
			local label = child:FindFirstChild("Label") :: TextLabel?
			if label then
				--[[ In a party the row shows the PARTY's mode, which is what START
				     launches; the local choice is only what a new party opens as. ]]
				local shown = if state.choice == "Create"
						and party.inParty
						and party.mode ~= ""
					then party.mode
					else state.mode
				label.TextColor3 = if child.Name == shown then COLOR.Accent else COLOR.TextDim
			end
		end
	end

	if os.clock() >= state.messageUntil then
		local ready = if people then page:readyLine() else ""
		hint.Text = if ready ~= "" then ready else action.line
		hint.TextColor3 = if ready ~= "" then COLOR.TextPrimary else COLOR.TextDim
		hint.TextSize = if ready ~= "" then TEXT.Body else TEXT.Small
	else
		hint.TextSize = TEXT.Small
	end
end

--[[ The code as it stands in the boxes, and the box the next character goes into
     lit while the field has the keyboard. ]]
local function drawDigits()
	local text = codeBox.Text
	local typing = codeBox:IsFocused()
	for index, digit in digits do
		digit.label.Text = string.sub(text, index, index)
		local here = typing and index == math.min(#text + 1, #digits)
		digit.edge.Color = if here
			then COLOR.AccentBright
			elseif index <= #text then COLOR.Accent
			else COLOR.Border
	end
end

local function drawServers(payload: any, emptyText: string?)
	--[[ clean, NOT destroy. Trove:destroy latches — a second call returns early
	     without cleaning — so destroying a trove that is reused would disconnect
	     the first list's rows and then silently leak every list after it. The
	     shop's releaseRows makes the same distinction. ]]
	rowTrove:clean()
	for _, child in serverList:GetChildren() do
		if child:IsA("GuiButton") or child:IsA("TextLabel") then
			child:Destroy()
		end
	end

	local servers = if typeof(payload) == "table" and typeof(payload.servers) == "table"
		then payload.servers
		else {}

	if #servers == 0 then
		--[[ Said out loud rather than left blank. An empty list and a broken list
		     look identical, and the difference matters here: one means "be the
		     first", the other means "try again". ]]
		local empty = Widgets.label(serverList, "Empty", FONT.Body, TEXT.Small, COLOR.TextDim)
		empty.Size = UDim2.new(1, 0, 0, 40)
		empty.TextWrapped = true
		empty.Text = emptyText or "NO OPEN ROUNDS FOUND. QUICK PLAY WILL START ONE."
		return
	end

	for index, entry in servers do
		local button = Widgets.button(serverList, "Server" .. index)
		button.LayoutOrder = index
		button.Size =
			UDim2.new(1, -PANEL.ScrollBarWidth - 2, 0, if isTouch() then TOUCH_HEIGHT else SERVER_ROW_HEIGHT)
		button.BackgroundColor3 = COLOR.PanelRaised
		button.BackgroundTransparency = PANEL.RaisedFill
		Widgets.round(button, SHAPE.Row)

		local name = Widgets.label(button, "Name", FONT.Heading, TEXT.Body, COLOR.TextPrimary)
		name.Position = UDim2.fromOffset(LAYOUT.PanelPadding, 0)
		name.Size = UDim2.new(0.55, 0, 1, 0)
		name.Text = GameModeConfig.modeTitle(tostring(entry.mode or "ROUND"), true)

		local count = Widgets.label(button, "Count", FONT.Numeric, TEXT.Small, COLOR.TextSecondary)
		count.AnchorPoint = Vector2.new(1, 0)
		count.Position = UDim2.new(1, -LAYOUT.PanelPadding, 0, 0)
		count.Size = UDim2.new(0.42, 0, 1, 0)
		count.TextXAlignment = Enum.TextXAlignment.Right
		local wave = tonumber(entry.waveIndex) or 0
		count.Text = if wave > 0 and entry.mode == MODES.EveryMan
			then string.format("%d PLAYING", tonumber(entry.players) or 0) -- it has no waves
			elseif wave > 0 then string.format(
				"%d PLAYING  ·  WAVE %d",
				tonumber(entry.players) or 0,
				wave
			)
			else string.format("%d WAITING", tonumber(entry.players) or 0)

		raisedHover(button)
		rowTrove:connect(button.Activated, function()
			--[[ The row's own server goes with the request, or pressing one would
			     be Quick Play again, and Quick Play never leaves a server that
			     can start a round itself. Naming it is not trusting this client
			     with where to send anybody: the server takes it only if it is a
			     row it sent here. ]]
			UiSound.play(AudioConfig.UI.MenuConfirm)
			Remotes.Event.RequestMode:FireServer(entry.mode or state.mode, entry.jobId)
			PlayController:close()
			callController("MainMenuController", "reassertSuppression")
		end)
	end
end

-- ── acting ──────────────────────────────────────────────────────────────────

--[[ Marks a request in flight and arms the timeout. The generation token is what
     stops an old timeout cancelling a NEW request: press CREATE, wait, press it
     again, and without it the first timer would clear the second attempt. ]]
local pendingGeneration = 0
local function beginRequest()
	state.pending = true
	pendingGeneration += 1
	local mine = pendingGeneration
	task.delay(REQUEST_TIMEOUT, function()
		if state.pending and pendingGeneration == mine then
			state.pending = false
			showMessage("NO ANSWER FROM THE SERVER. TRY AGAIN.", COLOR.Danger)
			refresh()
		end
	end)
end

local function commit()
	local action = currentAction()

	if action.id == "Quick" then
		--[[ Handed straight back to the menu's own mode page rather than
		     reimplemented here. That page already carries the pending state, the
		     refusal messages and the countdown; a second copy would be a second
		     thing to keep in step. ]]
		PlayController:close()
		callController("MainMenuController", "showModes")
		return
	end

	if action.id == "Find" then
		beginRequest()
		local mode = state.mode
		lobbySend(function()
			Remotes.Event.RequestServerList:FireServer(mode)
		end)
		refresh()
		return
	end

	if action.id == "Create" then
		--[[ Three verbs behind one button, decided by what the server last said
		     the party is. Nothing is predicted: each of these asks and the panel
		     redraws when PartyState comes back. ]]
		if party.inParty and party.host == player.Name then
			beginRequest()
			lobbySend(function()
				Remotes.Event.PartyLaunch:FireServer()
			end)
			refresh()
			return
		end
		if party.inParty then
			callController("MenuParty", "leaving")
			Remotes.Event.PartyLeave:FireServer()
			UiSound.play(AudioConfig.UI.MenuBack)
			return
		end
		beginRequest()
		local mode = state.mode
		lobbySend(function()
			Remotes.Event.CreateLobby:FireServer(mode)
		end)
		refresh()
		return
	end

	if action.id == "Join" then
		beginRequest()
		local code = codeBox.Text
		lobbySend(function()
			Remotes.Event.JoinLobby:FireServer(code)
		end)
		refresh()
		return
	end
end

--[[ The party, as the server describes it. Replaced wholesale rather than
     merged, for the reason every mirror in this game gives: a field the server
     stopped sending must not survive as whatever it was last set to, and
     `invitedBy` is exactly the field where a stale value would leave an
     invitation on screen for a party that has already gone. ]]
local function onPartyState(payload: any)
	if typeof(payload) ~= "table" then
		return
	end
	local function names(list: any): { string }
		local out = {}
		for _, name in if typeof(list) == "table" then list else {} do
			if typeof(name) == "string" then
				table.insert(out, name)
			end
		end
		return out
	end
	local members = names(payload.members)
	party.ready = names(payload.ready)
	party.invited = names(payload.invited)
	party.inParty = payload.inParty == true
	party.host = tostring(payload.host or "")
	party.members = members
	party.mode = tostring(payload.mode or "")
	party.invitedBy = tostring(payload.invitedBy or "")
	party.code = tostring(payload.code or "")

	if state.open and state.choice == "Create" then
		refresh()
	end
	-- And on the menu itself: the row over PLAY, and the card of an invitation.
	callController("MenuParty", "show", party)
	-- And who is here, where a party stands together.
	callController("PlayerListController", "partyChanged")
	--[[ The menu's PLAY line carries the marker, so an invitation is visible
	     without this panel being open. Same treatment the daily streak gets. ]]
	callController("MainMenuController", "setCompany", party.inParty and #members > 1)
	callController("MainMenuController", "refreshPlayLine", shownName(party.invitedBy))
end

local function onLobbyResult(payload: any)
	if typeof(payload) ~= "table" then
		return
	end
	state.pending = false
	if payload.ok ~= true and payload.action == "Invite" then
		page:forgetAsked()
	end

	if payload.ok == true then
		if payload.action == "Create" then
			--[[ Nobody is going anywhere. CREATE opens a party on this server
			     now, and saying "taking you there" — which is what this branch
			     used to say, because a create WAS a teleport — would be the
			     screen describing the opposite of what just happened. ]]
			-- A host's second create is a mode change, not a new party.
			showMessage(
				if party.inParty and party.host == player.Name
					then "PARTY MODE CHANGED."
					else "PARTY OPEN. INVITE ANYONE IN THIS SERVER.",
				COLOR.Accent
			)
		elseif payload.action == "Launch" and typeof(payload.code) == "string" then
			--[[ The code arrives on the way OUT, not on the way in. Shown because
			     it is the only thing anybody in another server can use, and this
			     is the last moment it can be read. ]]
			showMessage("TAKING THE PARTY THERE. CODE: " .. payload.code, COLOR.Accent)
		elseif payload.action == "Invite" then
			showMessage("INVITED.", COLOR.Accent)
		elseif payload.action == "JoinHere" then
			-- A party in this very server: nobody goes anywhere, and there it is.
			showMessage("YOU ARE IN.", COLOR.Accent)
			if state.open then
				PlayController:openAt("Create")
			end
		else
			showMessage("FOUND IT. TAKING YOU THERE.", COLOR.Accent)
		end
	else
		local reason = tostring(payload.reason or "")
		local words = REASONS[reason] or "THAT DID NOT WORK."
		if reason == "toofew" then
			local rules = (GameModeConfig :: any)[party.mode]
			local needs = if rules then rules.MinPlayersToStart else 0
			words = string.format(words, GameModeConfig.modeTitle(party.mode, true), needs, #party.members)
		elseif reason == "leftbehind" then
			--[[ The host has gone and START with them. The code is the way after
			     them, so it is typed in here and one press of JOIN is all that is
			     left to do. Only over the menu: somebody in a round has a better
			     use for the screen, and finds it here when they look. By name,
			     because it goes to somebody who never answered as well, and not
			     everybody who invites them is the friend they came to play with. ]]
			words = string.format(words, string.upper(tostring(payload.host or "THE PARTY")))
			codeBox.Text = tostring(payload.code or "")
			if menuIsOpen() then
				PlayController:openAt("Join")
			end
		end
		if reason == "removed" then
			words = string.format(words, string.upper(tostring(payload.host or "THE HOST")))
		end
		showMessage(words, COLOR.Danger)
		UiSound.play(AudioConfig.UI.MenuBack)
		-- The foot of a panel nobody has open says it to nobody.
		if not state.open then
			callController("MenuParty", "notice", words)
		end
	end
	refresh()
end

-- ── build ───────────────────────────────────────────────────────────────────

local function refreshPanelSize()
	if not panel then
		return
	end
	local camera = Workspace.CurrentCamera
	local factor = ScaleLayer.getFactor()
	local viewport = if camera and factor > 0 then camera.ViewportSize / factor else nil
	local width = math.min(
		PANEL_WIDTH,
		math.max((if viewport then viewport.X else PANEL_WIDTH) - LAYOUT.ScreenMargin * 2, 280)
	)
	local height =
		math.min(PANEL_MAX_HEIGHT, (if viewport then viewport.Y else PANEL_MAX_HEIGHT) * PANEL.HeightScale)
	panel.Size = UDim2.fromOffset(width, height)
end

local function buildAction(index: number, definition: any, top: number)
	local button = Widgets.button(panel, definition.id)
	button.Position = UDim2.fromOffset(LAYOUT.PanelPadding, top + (index - 1) * (ACTION_HEIGHT + 6))
	button.Size = UDim2.new(ACTION_WIDTH, -LAYOUT.PanelPadding, 0, ACTION_HEIGHT)
	button.BackgroundColor3 = COLOR.PanelRaised
	button.BackgroundTransparency = PANEL.RaisedFill
	Widgets.edge(button, SHAPE.Tile)
	Widgets.stripe(button, "Bar", COLOR.Accent)

	local title = Widgets.label(button, "Title", FONT.Heading, TEXT.Large, COLOR.TextPrimary)
	title.Position = UDim2.fromOffset(Widgets.StripeText, 8)
	title.Size = UDim2.new(1, -LAYOUT.PanelPadding * 2, 0, TEXT.Large + 2)
	title.Text = definition.title

	local line = Widgets.label(button, "Line", FONT.Body, TEXT.Small, COLOR.TextDim)
	line.Position = UDim2.fromOffset(Widgets.StripeText, 8 + TEXT.Large + 4)
	line.Size = UDim2.new(1, -LAYOUT.PanelPadding * 2, 0, TEXT.Small + 2)
	line.TextTruncate = Enum.TextTruncate.AtEnd
	line.Text = definition.line

	trove:connect(button.Activated, function()
		if state.choice == definition.id then
			return
		end
		state.choice = definition.id
		state.pending = false
		UiSound.play(AudioConfig.UI.MenuHover)
		if definition.id == "Find" then
			drawServers(nil, "PRESS REFRESH TO LIST OPEN ROUNDS.")
		end
		refresh()
	end)

	if index == 1 then
		state.firstRow = button
	end
	table.insert(actionRows, { button = button, title = title, line = line, id = definition.id })
end

local function buildModeRow(top: number, left: number, width: number)
	modeRow = Widgets.frame(panel, "Modes", COLOR.Panel, 1)
	modeRow.Position = UDim2.new(ACTION_WIDTH, left, 0, top)
	modeRow.Size = UDim2.new(1 - ACTION_WIDTH, width, 0, if isTouch() then TOUCH_HEIGHT else MODE_ROW_HEIGHT)
	modeRow.Visible = false

	local ids = { MODES.Classic, MODES.Versus }
	-- Only while it is switched on, as on the main menu; the buttons share the row.
	if CampaignConfig.Enabled then
		table.insert(ids, MODES.Campaign)
	end
	table.insert(ids, MODES.EveryMan)
	for index, id in ids do
		local button = Widgets.button(modeRow, id)
		button.Position = UDim2.new((index - 1) / #ids, 0, 0, 0)
		button.Size = UDim2.new(1 / #ids, -6, 1, 0)
		button.BackgroundColor3 = COLOR.PanelRaised
		button.BackgroundTransparency = PANEL.RaisedFill
		Widgets.edge(button, SHAPE.Row)

		local label = Widgets.label(button, "Label", FONT.Heading, TEXT.Body, COLOR.TextDim)
		label.Size = UDim2.fromScale(1, 1)
		label.TextXAlignment = Enum.TextXAlignment.Center
		label.Text = GameModeConfig.modeTitle(id, true)

		trove:connect(button.Activated, function()
			if state.choice == "Create" and party.inParty and party.host ~= player.Name then
				-- A member cannot change what the host launches.
				UiSound.play(AudioConfig.UI.MenuBack)
				return
			end
			state.mode = id
			UiSound.play(AudioConfig.UI.MenuHover)
			if state.choice == "Create" and party.inParty and party.host == player.Name then
				-- The server treats a host's second create as a mode change.
				lobbySend(function()
					Remotes.Event.CreateLobby:FireServer(id)
				end)
			elseif state.choice == "Find" and not state.pending then
				-- The list on screen is for the other mode now.
				beginRequest()
				lobbySend(function()
					Remotes.Event.RequestServerList:FireServer(id)
				end)
			end
			refresh()
		end)
	end
end

local function build()
	gui = Instance.new("ScreenGui")
	gui.Name = "FL_Play"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = UITheme.DisplayOrder.Settings
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")
	trove:add(gui)

	local layer = ScaleLayer.new(gui, "Scaled")
	local chrome = Widgets.panel(layer, trove, "PLAY", function()
		PlayController:close()
	end)
	panel = chrome.frame
	panel.Size = UDim2.new(0, PANEL_WIDTH, PANEL.HeightScale, 0)

	local top = HEADER_HEIGHT + LAYOUT.PanelPadding
	for index, definition in ACTIONS do
		buildAction(index, definition, top)
	end

	local detailLeft = LAYOUT.PanelPadding + COLUMN_GAP
	local detailWidth = -(LAYOUT.PanelPadding * 2 + COLUMN_GAP)

	detailTitle = Widgets.label(panel, "DetailTitle", FONT.Display, TEXT.Heading, COLOR.TextPrimary)
	detailTitle.Position = UDim2.new(ACTION_WIDTH, detailLeft, 0, top)
	detailTitle.Size = UDim2.new(1 - ACTION_WIDTH, detailWidth, 0, TEXT.Heading + 2)

	detailBody = Widgets.label(panel, "DetailBody", FONT.Body, TEXT.Small, COLOR.TextSecondary)
	detailBody.Position = UDim2.new(ACTION_WIDTH, detailLeft, 0, top + TEXT.Heading + 8)
	detailBody.Size = UDim2.new(1 - ACTION_WIDTH, detailWidth, 0, 96)
	detailBody.TextWrapped = true
	detailBody.TextYAlignment = Enum.TextYAlignment.Top

	local controlTop = CONTROL_TOP
	buildModeRow(controlTop, detailLeft, detailWidth)

	codeBox = Instance.new("TextBox")
	codeBox.Name = "CodeEntry"
	codeBox.BackgroundTransparency = 1
	codeBox.BorderSizePixel = 0
	codeBox.Font = FONT.Display
	codeBox.TextSize = TEXT.Heading
	--[[ One field for all six, so that pasting, deleting and a phone's keyboard work as
	     they do anywhere. What it holds is drawn in the boxes on it, and only there. ]]
	codeBox.TextTransparency = 1
	codeBox.PlaceholderText = ""
	codeBox.Text = ""
	codeBox.ClearTextOnFocus = false
	codeBox.TextXAlignment = Enum.TextXAlignment.Center
	codeBox.Position = UDim2.new(ACTION_WIDTH, detailLeft, 0, controlTop)
	codeBox.Size = UDim2.new(1 - ACTION_WIDTH, detailWidth, 0, DIGIT_HEIGHT)
	codeBox.Visible = false
	codeBox.Parent = panel
	Widgets.round(codeBox, SHAPE.Tile)
	for index = 1, MM.LobbyCodeLength do
		local frame = Widgets.frame(codeBox, "Digit" .. index, COLOR.PanelRaised, PANEL.RaisedFill)
		frame.Position = UDim2.new((index - 1) / MM.LobbyCodeLength, DIGIT_GAP / 2, 0, 0)
		frame.Size = UDim2.new(1 / MM.LobbyCodeLength, -DIGIT_GAP, 1, 0)
		local edge = Widgets.edge(frame, SHAPE.Tile)
		local label = Widgets.label(frame, "Label", FONT.Display, 44, COLOR.AccentBright)
		label.Size = UDim2.fromScale(1, 1)
		label.TextXAlignment = Enum.TextXAlignment.Center
		digits[index] = { frame = frame, label = label, edge = edge }
	end
	--[[ Reachable and typeable on a controller. Without it a console player can
	     see a friend's lobby code, open this panel, and have no control that puts
	     a cursor in the box — see GamepadFocus.field. ]]
	GamepadFocus.field(codeBox)

	--[[
		Upper-cased and clipped as it is typed.

		The server cleans whatever arrives and is the only thing that decides
		whether a code is real — this is not validation. It is the field agreeing
		with the code the player is looking at: a lobby code is printed in capitals
		on the creator's screen, so a box that shows lowercase while claiming to
		match it is the box lying about what it holds. Clipping past the length
		stops a paste turning the field into a scrolling ribbon.
	]]
	trove:connect(codeBox:GetPropertyChangedSignal("Text"), function()
		-- Separators out BEFORE clipping: "ABC-123" clipped first was "ABC-12",
		-- which the server cleans to five characters and refuses.
		local cleaned = string.gsub(string.upper(codeBox.Text), "[^%w]", "")
		local wanted = string.sub(cleaned, 1, MM.LobbyCodeLength)
		if codeBox.Text ~= wanted then
			codeBox.Text = wanted
		end
		drawDigits()
	end)

	serverList = Widgets.scroller(panel, "Servers")
	--[[ Positioned by the same helper the resize pass uses, so the party page's
	     list clears the mode row above it on the first frame as well as after a
	     resize. See listTopFor. ]]
	local listTop = listTopFor()
	serverList.Position = UDim2.new(ACTION_WIDTH, detailLeft, 0, listTop)
	serverList.Size = UDim2.new(1 - ACTION_WIDTH, detailWidth, 1, -(listTop + FOOTER_HEIGHT + 12))
	serverList.AutomaticCanvasSize = Enum.AutomaticSize.Y
	serverList.Visible = false
	Widgets.list(serverList, LAYOUT.ElementGap)

	footRule = Widgets.glow(panel, "FootRule", COLOR.Border)
	footRule.AnchorPoint = Vector2.new(0, 1)
	footRule.Position = UDim2.new(0, 0, 1, -FOOTER_HEIGHT - RULE_LIFT)

	hint = Widgets.label(panel, "Hint", FONT.Body, TEXT.Small, COLOR.TextDim)
	hint.AnchorPoint = Vector2.new(0, 1)
	hint.Position = UDim2.new(0, LAYOUT.PanelPadding, 1, 0)
	hint.Size = UDim2.new(0.6, 0, 0, FOOTER_HEIGHT)
	hint.TextTruncate = Enum.TextTruncate.AtEnd

	actionButton = Widgets.button(panel, "Commit")
	actionButton.AnchorPoint = Vector2.new(1, 1)
	actionButton.Position = UDim2.new(1, -LAYOUT.PanelPadding, 1, -6)
	actionButton.Size = UDim2.fromOffset(210, FOOTER_HEIGHT - 10)
	actionButton.BackgroundColor3 = COLOR.PanelRaised
	actionButton.BackgroundTransparency = PANEL.ActionFill
	local commitStroke = Widgets.edge(actionButton, SHAPE.Row)

	actionLabel = Widgets.label(actionButton, "Label", FONT.Heading, TEXT.Body, COLOR.TextPrimary)
	actionLabel.Size = UDim2.fromScale(1, 1)
	actionLabel.TextXAlignment = Enum.TextXAlignment.Center
	Widgets.outlineHover(trove, actionButton, commitStroke)
	trove:connect(actionButton.Activated, function()
		if state.pending then
			return
		end
		UiSound.play(AudioConfig.UI.MenuConfirm)
		commit()
	end)

	page = PartyPage.new(panel, trove, {
		party = function()
			return party
		end,
		invite = function(other: Player)
			PlayController:invite(other)
		end,
		remove = function(other: Player)
			Remotes.Event.PartyRemove:FireServer(other.UserId)
		end,
		ready = function(on: boolean)
			Remotes.Event.PartyReady:FireServer(on)
		end,
		close = function()
			callController("MenuParty", "leaving")
			Remotes.Event.PartyLeave:FireServer()
		end,
		open = function()
			local mode = state.mode
			lobbySend(function()
				Remotes.Event.CreateLobby:FireServer(mode)
			end)
		end,
		touch = isTouch,
		say = function(text: string)
			showMessage(text, COLOR.Danger)
		end,
	})

	refreshPanelSize()
	applyTouchSizing()
end

-- ── public API ──────────────────────────────────────────────────────────────

function PlayController:isOpen(): boolean
	return state.open
end

--[[ The code this player may hand out, "" for none: their party's, or in a
     party's own server the one that leads there. For a screen that can be opened
     in the middle of a round, which this one cannot. ]]
function PlayController:code(): string
	return party.code
end

--[[ The party as the server last described it, for a screen that says who is in it. To be read and never written. ]]
function PlayController:getParty(): any
	return party
end

-- Whether Roblox lets this player invite friends who are somewhere else (PartyPage asks it once).
function PlayController:canInviteFriends(): boolean
	return page.friends == true
end

--[[ Roblox's own window for them. From the menu with a party's code in it, which is opened first if there is none; from
     the middle of a round nothing is opened, and whoever says yes comes to this server or with the code there is. ]]
function PlayController:inviteFriends()
	page:inviteAway(not menuIsOpen())
end

--[[ Asks somebody on this server into this player's party, which is opened for them
     if there is none (LobbyService:inviteToParty). The menu's own INVITE comes
     through here as well, to be spaced out with the rest. ]]
function PlayController:invite(other: Player)
	local id, mode = other.UserId, state.mode
	lobbySend(function()
		Remotes.Event.PartyInvite:FireServer(id, mode)
	end)
end

function PlayController:open()
	if state.open then
		return
	end
	state.open = true
	state.pending = false
	state.messageUntil = 0
	gui.Enabled = true
	refreshPanelSize()
	applyTouchSizing()
	refresh()
	setSuppressed(not menuIsOpen())
	claimCursor(true)
	GamepadFocus.capture(state.firstRow)
	UiSound.play(AudioConfig.UI.MenuConfirm)
end

--[[
	The panel, open on one of its four actions: the mode page's PARTY, JOIN CODE
	and SERVERS buttons, which know what the player came for.

	It does what pressing that action's row does, the empty server list redrawn
	for the page it lands on, and then opens the panel the ordinary
	way, so the sounds, the cursor and what the panel suppresses are open()'s. The
	pad is put on the row that was asked for rather than on the first. An action
	this panel does not have just opens it.
]]
function PlayController:openAt(actionId: string)
	local wanted = nil
	for _, row in actionRows do
		if row.id == actionId then
			wanted = row
			break
		end
	end
	if not wanted then
		self:open()
		return
	end
	state.choice = actionId
	state.pending = false
	if actionId == "Find" then
		drawServers(nil, "PRESS REFRESH TO LIST OPEN ROUNDS.")
	end
	applyTouchSizing()
	if state.open then
		refresh()
	else
		self:open()
	end
	GamepadFocus.capture(wanted.button)
end

function PlayController:close()
	if not state.open then
		return
	end
	state.open = false
	gui.Enabled = false
	--[[ Put back before it is hidden. A panel closed while the code box still had
	     focus would be reopened later still shifted up by a keyboard that is no
	     longer there. ]]
	liftForKeyboard(false)
	GamepadFocus.release(state.firstRow)
	setSuppressed(false)
	claimCursor(false)
	if menuIsOpen() then
		callController("MainMenuController", "reassertSuppression")
	end
	UiSound.play(AudioConfig.UI.MenuBack)
end

function PlayController:toggle()
	if state.open then
		self:close()
	else
		self:open()
	end
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

function PlayController:init()
	build()
end

function PlayController:start()
	-- (A round starting closes this through the menu, which takes this with it: MainMenuController:close.)
	trove:connect(Remotes.Event.LobbyResult.OnClientEvent, onLobbyResult)
	trove:connect(Remotes.Event.PartyState.OnClientEvent, onPartyState)
	--[[ People joining or leaving the SERVER change who can be invited, and no
	     party event says so. A host waiting for a friend had this page open and
	     went on reading that nobody else was here. Deferred, because somebody
	     leaving is still in Players while this fires. ]]
	local function onRoster()
		task.defer(function()
			if state.open and state.choice == "Create" then
				refresh()
			end
		end)
	end
	trove:connect(Players.PlayerAdded, onRoster)
	trove:connect(Players.PlayerRemoving, onRoster)
	trove:connect(Remotes.Event.ServerListUpdated.OnClientEvent, function(payload: any)
		state.pending = false
		-- Only onto the page it belongs to: it used to replace the party roster.
		if state.choice == "Find" then
			drawServers(payload)
		end
		refresh()
	end)
	-- The phone keyboard reports its size after the box is focused.
	trove:connect(UserInputService:GetPropertyChangedSignal("OnScreenKeyboardSize"), function()
		if state.open and codeBox:IsFocused() then
			liftForKeyboard(true)
		end
	end)

	local viewportConnection: RBXScriptConnection? = nil
	local function watchViewport()
		if viewportConnection then
			viewportConnection:Disconnect()
			viewportConnection = nil
		end
		local camera = Workspace.CurrentCamera
		if camera then
			viewportConnection = camera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
				refreshPanelSize()
				applyTouchSizing()
			end)
		end
		refreshPanelSize()
		applyTouchSizing()
	end
	trove:add(function()
		if viewportConnection then
			viewportConnection:Disconnect()
		end
	end)
	trove:connect(Workspace:GetPropertyChangedSignal("CurrentCamera"), watchViewport)
	watchViewport()

	trove:add(WayBack.on(gui, function()
		PlayController:close()
	end))

	--[[ Enter commits from the code box, which is the only place on this panel a
	     keyboard is already in use. Everywhere else it would be a hidden second
	     meaning for a key the player has no reason to press. ]]
	trove:connect(codeBox.FocusLost, function(enterPressed: boolean)
		liftForKeyboard(false)
		drawDigits()
		if enterPressed and state.open and not state.pending then
			commit()
		end
	end)

	--[[
		The on-screen keyboard covers the field it is there to fill.

		This is the only text box in the game, and on a phone Roblox raises the
		keyboard over the bottom of the screen — which is where a centred panel's
		lower half is. A player taps JOIN LOBBY, taps the box, and the thing they
		are typing into is behind the keys.

		So the panel steps up out of the way while the box has focus and drops
		back when it loses it. Focused rather than the keyboard's own visibility
		signal: this box is the only reason the keyboard ever appears here, and
		tying the lift to the field means it cannot be left raised by a keyboard
		that closed some other way.
	]]
	trove:connect(codeBox.Focused, function()
		drawDigits()
		liftForKeyboard(true)
	end)
end

function PlayController:destroy()
	rowTrove:destroy()
	page:destroy()
	table.clear(digits)
	table.clear(actionRows)
	trove:destroy()
end

Registry.register("PlayController", PlayController)

return PlayController
