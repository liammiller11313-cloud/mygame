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
	  CREATE LOBBY   a private server and a code to hand out.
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
local GameConfig = require(Shared.Config.GameConfig)
local GameModeConfig = require(Shared.Config.GameModeConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Trove = require(Shared.Util.Trove)
local UITheme = require(Shared.Config.UITheme)

local FreeCursor = require(script.Parent.FreeCursor)
local GamepadFocus = require(script.Parent.GamepadFocus)
local ScaleLayer = require(script.Parent.ScaleLayer)
local ServiceTag = require(script.Parent.ServiceTag)
local UiSound = require(script.Parent.UiSound)
local Widgets = require(script.Parent.Widgets)

local COLOR = UITheme.Color
local FONT = UITheme.Font
local LAYOUT = UITheme.Layout
local PANEL = UITheme.Panel
local TEXT = UITheme.TextSize
local MM = GameModeConfig.Matchmaking
local MODES = GameModeConfig.Modes

local player = Players.LocalPlayer

local PANEL_WIDTH = 820
local PANEL_MAX_HEIGHT = 560
local HEADER_HEIGHT = PANEL.HeaderHeight
local FOOTER_HEIGHT = PANEL.FooterHeight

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
local CODE_BOX_HEIGHT = 44
local TOUCH_HEIGHT = PANEL.RowHeightTouch
--[[ Somebody's name with their card under it (UI/ServiceTag), and the row those
     two lines want with a mouse. Under a thumb a row has the room already.
     CARD_CLEAR is what the card leaves at the right for HOST or INVITE. ]]
local CARD_LINES = (TEXT.Body + 2) + (TEXT.Small + 2)
local CARD_ROW_HEIGHT = CARD_LINES + 9
local CARD_CLEAR = 60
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
		detail = "Open a party and invite anyone in this server. Nobody moves until you press START — then the whole party lands in a private round at once.\n\nYou get a code for anybody who is somewhere else.",
		verb = "OPEN A PARTY",
	},
	{
		id = "Join",
		title = "JOIN LOBBY",
		line = "Somebody read you a code.",
		detail = "Type it below. Case does not matter and neither do spaces or dashes — the code is six characters and nothing else in it counts.",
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
	alreadyhere = "THAT PARTY IS IN THIS SERVER. ASK THEM TO INVITE YOU.",
	nothost = "ONLY THE PERSON WHO OPENED THE PARTY CAN DO THAT.",
	inparty = "YOU ARE ALREADY IN SOMEBODY ELSE'S PARTY.",
	busy = "THEY ARE ALREADY IN A PARTY.",
	pending = "THEY HAVE AN INVITE WAITING ALREADY.",
	full = "THE PARTY IS FULL.",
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
local codeLabel: TextLabel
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
}
local codeBox: TextBox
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

local function footerHeight(): number
	return if isTouch() then FOOTER_HEIGHT_TOUCH else FOOTER_HEIGHT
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
	Where the list starts, which is NOT the same on both pages.

	FIND owns the whole control area. PARTY has the mode row above it — CLASSIC
	and VERSUS, the thing a host is choosing for everybody — and the list has to
	begin under it. They used to be mutually exclusive, so both were positioned at
	CONTROL_TOP and neither knew about the other; making the list visible on the
	party page put the roster underneath the mode buttons, which is exactly what
	it looked like.

	One function so the build and the resize pass cannot disagree about it. The
	mode row's own height already varies by input scheme, so this reads the same
	number it does rather than a copy of it.
]]
local function listTopFor(): number
	if state.choice ~= "Create" and state.choice ~= "Find" then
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
		footRule.Position = UDim2.new(0, 0, 1, -foot)
	end
	if hint then
		hint.Size = UDim2.new(0.6, 0, 0, foot)
	end
	if actionButton then
		actionButton.Size = UDim2.fromOffset(210, if isTouch() then TOUCH_HEIGHT else foot - 10)
	end
	if modeRow then
		modeRow.Size = UDim2.new(
			1 - ACTION_WIDTH,
			-(LAYOUT.PanelPadding * 2 + COLUMN_GAP),
			0,
			if isTouch() then TOUCH_HEIGHT else MODE_ROW_HEIGHT
		)
	end
	if codeBox then
		codeBox.Size = UDim2.new(
			1 - ACTION_WIDTH,
			-(LAYOUT.PanelPadding * 2 + COLUMN_GAP),
			0,
			if isTouch() then TOUCH_HEIGHT else CODE_BOX_HEIGHT
		)
	end
	if serverList then
		local listTop = listTopFor()
		serverList.Position = UDim2.new(ACTION_WIDTH, detailLeftOffset(), 0, listTop)
		serverList.Size =
			UDim2.new(1 - ACTION_WIDTH, -(LAYOUT.PanelPadding * 2 + COLUMN_GAP), 1, -(listTop + foot + 12))
	end
end

--[[
	The party, drawn into the SAME scroller the server browser uses.

	One list region, two contents, because they are never both wanted: FIND is a
	list of servers and PARTY is a list of people, and a panel that reserved room
	for both would be a panel with an empty half whichever page you are on.

	Four sections in one pass, in the order somebody reads them:
	  * an invitation, if one is waiting — first, because it is the only row here
	    that expires;
	  * the code, for whoever is not in this server;
	  * who is in the party;
	  * who else is in this server, if you are the host and can invite them.
]]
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

local function refreshParty()
	rowTrove:clean()
	for _, child in serverList:GetChildren() do
		if child:IsA("GuiButton") or child:IsA("TextLabel") then
			child:Destroy()
		end
	end

	local order = 0
	local function nextOrder(): number
		order += 1
		return order
	end
	-- How wide a card may be: the list, less its scroll bar, a row's margins and the word at the right.
	local cardRoom = panel.Size.X.Offset * (1 - ACTION_WIDTH)
		- (LAYOUT.PanelPadding * 4 + COLUMN_GAP)
		- (PANEL.ScrollBarWidth + 2 + CARD_CLEAR)

	local function caption(text: string)
		local label = Widgets.label(serverList, "Caption" .. order, FONT.Heading, TEXT.Tiny, COLOR.TextDim)
		label.LayoutOrder = nextOrder()
		label.Size = UDim2.new(1, -PANEL.ScrollBarWidth - 2, 0, 18)
		label.Text = text
	end

	--[[ `who` is for a row that is a person in this server: it gets their level and
	     title beside the name, and their card under it if they have one. ]]
	local function row(name: string, note: string, accent: Color3?, who: Player?): TextButton
		local button = Widgets.button(serverList, "Row" .. order)
		button.LayoutOrder = nextOrder()
		button.Size =
			UDim2.new(1, -PANEL.ScrollBarWidth - 2, 0, if isTouch() then TOUCH_HEIGHT else SERVER_ROW_HEIGHT)
		button.BackgroundColor3 = COLOR.PanelRaised
		button.BackgroundTransparency = PANEL.RaisedFill

		local label = Widgets.label(button, "Name", FONT.Heading, TEXT.Body, accent or COLOR.TextPrimary)
		label.Position = UDim2.fromOffset(LAYOUT.PanelPadding, 0)
		label.Size = UDim2.new(0.6, 0, 1, 0)
		label.TextTruncate = Enum.TextTruncate.AtEnd
		label.Text = name

		if who then
			local tag = ServiceTag.read(who)
			local card = ServiceTag.card(button, tag, cardRoom)
			if card and not isTouch() then
				button.Size = UDim2.new(1, -PANEL.ScrollBarWidth - 2, 0, CARD_ROW_HEIGHT)
			end
			if card then
				label.Position = UDim2.new(0, LAYOUT.PanelPadding, 0.5, -CARD_LINES / 2)
				label.Size = UDim2.new(0.6, 0, 0, TEXT.Body + 2)
				card.Position = label.Position + UDim2.fromOffset(0, TEXT.Body + 2)
			end
			ServiceTag.wear(label, tag)
			--[[ Somebody still loading has their level and card in a moment, and a
			     promotion can land while the page is up. ]]
			rowTrove:add(ServiceTag.watch(who, function()
				if state.open and state.choice == "Create" then
					refreshParty()
				end
			end))
		end

		local right = Widgets.label(button, "Note", FONT.Body, TEXT.Small, COLOR.TextSecondary)
		right.AnchorPoint = Vector2.new(1, 0)
		right.Position = UDim2.new(1, -LAYOUT.PanelPadding, 0, 0)
		right.Size = UDim2.new(0.38, 0, 1, 0)
		right.TextXAlignment = Enum.TextXAlignment.Right
		right.Text = note
		return button
	end

	if party.invitedBy ~= "" then
		caption("AN INVITATION")
		local accept = row(shownName(party.invitedBy) .. " WANTS YOU", "ACCEPT", COLOR.AccentBright)
		raisedHover(accept)
		rowTrove:connect(accept.Activated, function()
			UiSound.play(AudioConfig.UI.MenuConfirm)
			Remotes.Event.PartyRespond:FireServer(true)
		end)
		local decline = row("NO THANKS", "DECLINE", COLOR.TextDim)
		raisedHover(decline)
		rowTrove:connect(decline.Activated, function()
			UiSound.play(AudioConfig.UI.MenuBack)
			Remotes.Event.PartyRespond:FireServer(false)
		end)
	end

	if not party.inParty then
		--[[ A party's own server has a code with no party open in it: the one
		     that brought everybody here. Whoever lost their connection, or is
		     late, needs somebody in here to read it to them. ]]
		if party.code ~= "" then
			caption("THIS SERVER'S CODE")
			row(party.code, "BRINGS A FRIEND HERE", COLOR.AccentBright)
		end
		if party.invitedBy == "" then
			local empty = Widgets.label(serverList, "Empty", FONT.Body, TEXT.Small, COLOR.TextDim)
			empty.LayoutOrder = nextOrder()
			empty.Size = UDim2.new(1, -PANEL.ScrollBarWidth - 2, 0, 40)
			empty.TextWrapped = true
			empty.Text = "NO PARTY YET. OPEN ONE AND EVERYONE IN THIS SERVER BECOMES INVITABLE."
		end
		--[[ Who is here, and their cards, before anybody opens a party: between
		     two rounds in a party's own server there is none open, and this is the
		     only page of the menu that has anybody's card on it. The others first:
		     on a tablet there is room for one row before the list has to be
		     scrolled. ]]
		caption("IN THIS SERVER")
		for _, other in Players:GetPlayers() do
			if other ~= player then
				row(other.DisplayName, "", COLOR.TextPrimary, other)
			end
		end
		row(player.DisplayName, "YOU", COLOR.AccentBright, player)
		return
	end

	--[[
		The code, above the roster, for the people who are NOT in this server.

		Everything else on this page is about the room you are standing in —
		invite the person next to you, watch them accept. This is the one line
		here that reaches anybody else, and it is the first thing a host wants
		once the party exists rather than something they discover on the way out.

		The same six characters survive pressing START: the server repoints them
		at the reserved lobby rather than minting a second code, so a host who
		read them out during the gathering has not lied. That is worth saying on
		screen, because the alternative reading — "this code expires when we go" —
		is the one a player would otherwise assume.
	]]
	if party.code ~= "" then
		caption("CODE  ·  ANYONE, ANYWHERE")
		row(party.code, "STILL WORKS AFTER START", COLOR.AccentBright)
	else
		--[[ Said without guessing why. A client cannot tell Studio from a
		     MemoryStore that refused, and both answer the player identically:
		     there is no code, and the party works anyway. ]]
		caption("CODE")
		row("NONE", "INVITES STILL WORK", COLOR.TextDim)
	end

	caption(string.format("PARTY  ·  %d OF %d", #party.members, GameConfig.MaxSurvivors))
	for _, name in party.members do
		local isHost = name == party.host
		local mine = name == player.Name
		row(
			shownName(name),
			if isHost then "HOST" else "",
			if mine then COLOR.AccentBright else COLOR.TextPrimary,
			Players:FindFirstChild(name) :: Player?
		)
	end

	--[[ Only the host sees anybody to invite. A member pressing a name would be
	     asking the server for something it refuses, and a button that exists to
	     be refused is worse than no button. ]]
	if party.host ~= player.Name then
		return
	end

	local invitable = {}
	for _, other in Players:GetPlayers() do
		if other ~= player and not table.find(party.members, other.Name) then
			table.insert(invitable, other)
		end
	end
	if #invitable == 0 then
		caption("NOBODY ELSE IS HERE YET")
		return
	end

	caption("IN THIS SERVER")
	for _, other in invitable do
		local button = row(other.DisplayName, "INVITE", COLOR.TextPrimary, other)
		local id = other.UserId
		raisedHover(button)
		rowTrove:connect(button.Activated, function()
			UiSound.play(AudioConfig.UI.MenuConfirm)
			lobbySend(function()
				Remotes.Event.PartyInvite:FireServer(id)
			end)
		end)
	end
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

	--[[ Only one of these three belongs to any given action, and they are
	     mutually exclusive rather than stacked: a code box under a server list
	     would invite typing a code into a screen that does not read one. ]]
	--[[ On FIND too: the browser lists one mode, and with the row only on the
	     party page FIND only ever showed Classic rounds. ]]
	modeRow.Visible = state.choice == "Create" or state.choice == "Find"
	codeBox.Visible = state.choice == "Join"
	--[[ The one list serves both pages. See refreshParty. ]]
	serverList.Visible = state.choice == "Find" or state.choice == "Create"
	-- The roster's own CODE row carries the code; this big label sat on top of it.
	codeLabel.Visible = false

	--[[ The button says what pressing it will actually do, which on the party
	     page is three different things. A single verb here was fine while CREATE
	     meant one irreversible act; it now opens a party, starts one, or is the
	     wrong control entirely for somebody who is only a member. ]]
	local verb = action.verb
	if state.choice == "Create" and party.inParty then
		verb = if party.host == player.Name then "START" else "LEAVE PARTY"
	end
	actionLabel.Text = if state.pending then "…" else verb
	actionLabel.TextColor3 = if state.pending then COLOR.TextDim else COLOR.TextPrimary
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
		hint.Text = action.line
		hint.TextColor3 = COLOR.TextDim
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

		local name = Widgets.label(button, "Name", FONT.Heading, TEXT.Body, COLOR.TextPrimary)
		name.Position = UDim2.fromOffset(LAYOUT.PanelPadding, 0)
		name.Size = UDim2.new(0.55, 0, 1, 0)
		name.Text = string.upper(tostring(entry.mode or "ROUND"))

		local count = Widgets.label(button, "Count", FONT.Numeric, TEXT.Small, COLOR.TextSecondary)
		count.AnchorPoint = Vector2.new(1, 0)
		count.Position = UDim2.new(1, -LAYOUT.PanelPadding, 0, 0)
		count.Size = UDim2.new(0.42, 0, 1, 0)
		count.TextXAlignment = Enum.TextXAlignment.Right
		local wave = tonumber(entry.waveIndex) or 0
		count.Text = if wave > 0
			then string.format("%d PLAYING  ·  WAVE %d", tonumber(entry.players) or 0, wave)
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
			Remotes.Event.PartyLeave:FireServer()
			UiSound.play(AudioConfig.UI.MenuBack)
			return
		end
		beginRequest()
		codeLabel.Text = ""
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
	local members = {}
	if typeof(payload.members) == "table" then
		for _, name in payload.members do
			if typeof(name) == "string" then
				table.insert(members, name)
			end
		end
	end
	party.inParty = payload.inParty == true
	party.host = tostring(payload.host or "")
	party.members = members
	party.mode = tostring(payload.mode or "")
	party.invitedBy = tostring(payload.invitedBy or "")
	party.code = tostring(payload.code or "")

	if state.open and state.choice == "Create" then
		refreshParty()
		refresh()
	end
	--[[ The menu's PLAY line carries the marker, so an invitation is visible
	     without this panel being open. Same treatment the daily streak gets. ]]
	callController("MainMenuController", "refreshPlayLine", shownName(party.invitedBy))
end

local function onLobbyResult(payload: any)
	if typeof(payload) ~= "table" then
		return
	end
	state.pending = false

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
			codeLabel.Text = payload.code
			showMessage("TAKING THE PARTY THERE. CODE: " .. payload.code, COLOR.Accent)
		elseif payload.action == "Invite" then
			showMessage("INVITED.", COLOR.Accent)
		else
			showMessage("FOUND IT. TAKING YOU THERE.", COLOR.Accent)
		end
	else
		local reason = tostring(payload.reason or "")
		local words = REASONS[reason] or "THAT DID NOT WORK."
		if reason == "toofew" then
			local rules = (GameModeConfig :: any)[party.mode]
			local needs = if rules then rules.MinPlayersToStart else 0
			words = string.format(words, string.upper(party.mode), needs, #party.members)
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
		showMessage(words, COLOR.Danger)
		UiSound.play(AudioConfig.UI.MenuBack)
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
	Widgets.stroke(button, COLOR.Border)

	local bar = Widgets.frame(button, "Bar", COLOR.Accent, 0)
	bar.Size = UDim2.new(0, LAYOUT.BorderThickness * 2, 1, 0)

	local title = Widgets.label(button, "Title", FONT.Heading, TEXT.Large, COLOR.TextPrimary)
	title.Position = UDim2.fromOffset(LAYOUT.PanelPadding + 6, 8)
	title.Size = UDim2.new(1, -LAYOUT.PanelPadding * 2, 0, TEXT.Large + 2)
	title.Text = definition.title

	local line = Widgets.label(button, "Line", FONT.Body, TEXT.Small, COLOR.TextDim)
	line.Position = UDim2.fromOffset(LAYOUT.PanelPadding + 6, 8 + TEXT.Large + 4)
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
		--[[ The party page's list is built from state this client already holds,
		     so it is redrawn on arrival rather than requested. FIND asks the
		     server; this one does not need to. ]]
		if definition.id == "Create" then
			refreshParty()
		elseif definition.id == "Find" then
			-- The party page's rows (live INVITE/ACCEPT buttons) are not this
			-- page's; the list is cleared until the servers are asked for.
			drawServers(nil, "PRESS REFRESH TO LIST OPEN ROUNDS.")
		end
		--[[ The list's TOP moves between pages — the party page has the mode row
		     over it — so a page change is a re-layout and not only a refill. ]]
		applyTouchSizing()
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
	for index, id in ids do
		local button = Widgets.button(modeRow, id)
		button.Position = UDim2.new((index - 1) / #ids, 0, 0, 0)
		button.Size = UDim2.new(1 / #ids, -6, 1, 0)
		button.BackgroundColor3 = COLOR.PanelRaised
		button.BackgroundTransparency = PANEL.RaisedFill
		Widgets.stroke(button, COLOR.Border)

		local label = Widgets.label(button, "Label", FONT.Heading, TEXT.Body, COLOR.TextDim)
		label.Size = UDim2.fromScale(1, 1)
		label.TextXAlignment = Enum.TextXAlignment.Center
		label.Text = string.upper(id)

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

	--[[ The code, set as large as the panel allows. It exists to be read off a
	     screen by somebody sitting next to you or squinting at a stream, and
	     every other consideration on this panel is subordinate to that. ]]
	codeLabel = Widgets.label(panel, "Code", FONT.Display, TEXT.Display, COLOR.Accent)
	codeLabel.Position = UDim2.new(ACTION_WIDTH, detailLeft, 0, controlTop + 44)
	codeLabel.Size = UDim2.new(1 - ACTION_WIDTH, detailWidth, 0, TEXT.Display + 6)
	codeLabel.TextXAlignment = Enum.TextXAlignment.Center
	codeLabel.Visible = false
	codeLabel.Text = ""

	codeBox = Instance.new("TextBox")
	codeBox.Name = "CodeEntry"
	codeBox.BackgroundColor3 = COLOR.PanelRaised
	codeBox.BackgroundTransparency = PANEL.RaisedFill
	codeBox.BorderSizePixel = 0
	codeBox.Font = FONT.Display
	codeBox.TextSize = TEXT.Heading
	codeBox.TextColor3 = COLOR.TextPrimary
	codeBox.PlaceholderText = "ENTER CODE"
	codeBox.PlaceholderColor3 = COLOR.TextDim
	codeBox.Text = ""
	codeBox.ClearTextOnFocus = false
	codeBox.TextXAlignment = Enum.TextXAlignment.Center
	codeBox.Position = UDim2.new(ACTION_WIDTH, detailLeft, 0, controlTop)
	codeBox.Size = UDim2.new(1 - ACTION_WIDTH, detailWidth, 0, 44)
	codeBox.Visible = false
	codeBox.Parent = panel
	Widgets.stroke(codeBox, COLOR.Border)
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

	footRule = Widgets.frame(panel, "FootRule", COLOR.Border, 0)
	footRule.AnchorPoint = Vector2.new(0, 1)
	footRule.Position = UDim2.new(0, 0, 1, -FOOTER_HEIGHT)
	footRule.Size = UDim2.new(1, 0, 0, LAYOUT.BorderThickness)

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
	local commitStroke = Widgets.stroke(actionButton, COLOR.Border)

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

	applyTouchSizing()
	refreshPanelSize()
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

function PlayController:open()
	if state.open then
		return
	end
	state.open = true
	state.pending = false
	state.messageUntil = 0
	--[[ Rebuilt on every open: the roster, and who else is in this server, can
	     have changed while this panel was closed, and it only follows either
	     while it is open. ]]
	if state.choice == "Create" then
		refreshParty()
	end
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

	It does what pressing that action's row does, the roster or the empty server
	list redrawn for the page it lands on, and then opens the panel the ordinary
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
	if actionId == "Create" then
		refreshParty()
	elseif actionId == "Find" then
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
				refreshParty()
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
			viewportConnection = camera:GetPropertyChangedSignal("ViewportSize"):Connect(refreshPanelSize)
		end
		refreshPanelSize()
	end
	trove:add(function()
		if viewportConnection then
			viewportConnection:Disconnect()
		end
	end)
	trove:connect(Workspace:GetPropertyChangedSignal("CurrentCamera"), watchViewport)
	watchViewport()

	trove:connect(UserInputService.InputBegan, function(input: InputObject, processed: boolean)
		if not state.open then
			return
		end
		if input.KeyCode == Enum.KeyCode.ButtonB then
			PlayController:close()
			return
		end
		if not processed and input.KeyCode == Enum.KeyCode.Escape then
			PlayController:close()
		end
	end)

	--[[ Enter commits from the code box, which is the only place on this panel a
	     keyboard is already in use. Everywhere else it would be a hidden second
	     meaning for a key the player has no reason to press. ]]
	trove:connect(codeBox.FocusLost, function(enterPressed: boolean)
		liftForKeyboard(false)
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
		liftForKeyboard(true)
	end)
end

function PlayController:destroy()
	rowTrove:destroy()
	table.clear(actionRows)
	trove:destroy()
end

Registry.register("PlayController", PlayController)

return PlayController
