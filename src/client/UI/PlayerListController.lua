--!nonstrict
--[[
	PlayerListController — WHO IS HERE: everybody on this server, each with their name card.

	It stands in the place of Roblox's own list, which had four columns of numbers and nothing of what somebody has
	earned or bought to look like. Here a row is the card they wear (UI/NameCard), the badges pinned to it
	(UI/BadgePlate), what they are doing at the moment in words, and what they have done this round. Roblox's list is
	switched off for good (MainMenuController's applyCoreGui, the one place that writes it).

	── HOW IT COMES UP ─────────────────────────────────────────────────────────
	TAB on a keyboard. HELD, it is there for as long as the key is down, and nothing is taken away for it: the player
	walks, aims and shoots, because all they want is to look. So nothing on it can be pressed then, and there is no
	sheet behind it: a shot fired while looking must not land on a button. PRESSED, sooner than
	PlayerListConfig.HoldFor, it stays, and is a panel like any other: the mouse is free, the controls are off, and
	TAB, Backspace or CLOSE puts it away.
	On a controller the View button held and ▼, beside the abilities and the notes (InputController's layer): every
	other button has a verb.
	Under a thumb a round button with people on it: left of PAUSE in a round (TouchLayout.corner), and in the menu in
	the margin at the right, where a mouse and a controller have it as well.

	── WHO STANDS WHERE ────────────────────────────────────────────────────────
	You, then your party, then whoever is in the round by their kills, then the menu. Kills come several a second, and a
	row that moves is a row a finger misses: so the order is looked at again at most once every SortEvery seconds, and
	not at all while a row is open.

	── A ROW OPENS ─────────────────────────────────────────────────────────────
	A press on a row shows what can be done, under it and not over it: ADD FRIEND, which is Roblox's own window, and
	INVITE TO PARTY, where the PARTY page has it: from the menu, by the same rules and the same request
	(PlayController:invite). On your own row the way to the cards. Nothing here can be used to bother somebody:
	there is nothing that could be sent twice, and nothing that says a word to them.

	── FOR AN OWNER OF THE GAME ────────────────────────────────────────────────
	Two more buttons on an open row, REMOVE and BAN (UI/BouncerButtons), what the server has noticed about somebody under
	their name, and at the head the way to REMOVED AND BANNED (UI/BouncerPage). Nobody else has any of it, and what
	is drawn here protects nothing: Security/BouncerService asks for itself who somebody is. While a row is open on
	an owner's screen no row moves at all: whoever comes is put at the end, and whoever goes keeps their place until the
	row is shut, because a press must never land on the wrong person, and a cheater leaves before anybody can press.

	── WHAT IT COSTS ───────────────────────────────────────────────────────────
	Nothing while it is closed. A row listens to its player's attributes only while the list is up, there is no loop
	anywhere in here, and no remote but the owner's: everything on it is replicated to everybody anyway. The rows are kept from one look
	to the next, because thirty cards made anew would be felt at every press of TAB.
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local AudioConfig = require(Shared.Config.AudioConfig)
local BadgeConfig = require(Shared.Config.BadgeConfig)
local BouncerConfig = require(Shared.Config.BouncerConfig)
local Enums = require(Shared.Enums)
local GameConfig = require(Shared.Config.GameConfig)
local GameModeConfig = require(Shared.Config.GameModeConfig)
local InventoryConfig = require(Shared.Config.InventoryConfig)
local LookConfig = require(Shared.Config.LookConfig)
local PlayerListConfig = require(Shared.Config.PlayerListConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Trove = require(Shared.Util.Trove)
local UITheme = require(Shared.Config.UITheme)

local BadgePlate = require(script.Parent.BadgePlate)
local BouncerButtons = require(script.Parent.BouncerButtons)
local Covering = require(script.Parent.Covering)
local FreeCursor = require(script.Parent.FreeCursor)
local GamepadFocus = require(script.Parent.GamepadFocus)
local Glyph = require(script.Parent.Glyph)
local NameCard = require(script.Parent.NameCard)
local RivalsPoster = require(script.Parent.RivalsPoster)
local SafeArea = require(script.Parent.SafeArea)
local ScaleLayer = require(script.Parent.ScaleLayer)
local ServiceTag = require(script.Parent.ServiceTag)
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
local PA = Attributes.Player
local GA = Attributes.Game
local STATE = Enums.SurvivorState
local MODE = GameModeConfig.Modes

local player = Players.LocalPlayer

-- ── sizes, in reference px ──────────────────────────────────────────────────
local PANEL_WIDTH = 760
local GAP = LAYOUT.ElementGap
-- Under the title: how many are here, and how it is put away.
local HEAD_LINE = 22
local LIST_TOP = PANEL.HeaderHeight + HEAD_LINE + GAP
-- A row, and the air round the card in it.
local ROW = 80
local ROW_COMPACT = 68
local ROW_NARROW = 56
local ROW_AIR = 5
-- What opens under a row: buttons a thumb high.
local ACTIONS = PANEL.RowHeightTouch + GAP * 2
-- What is said to somebody who is here by themselves.
local ALONE = 84
local BADGE = 40
local BADGE_SMALL = 28
-- For an owner: what was noticed, under a card; the second strip of buttons; and the line at the head.
local NOTED = 26
-- (And clear air over it: what is above asks nobody twice.)
local BOUNCE_GAP = 8
local BOUNCE = PANEL.RowHeightTouch + BOUNCE_GAP
local BOUNCE_HEAD = PANEL.RowHeightTouch
-- How long an answer stands at the head, in seconds.
local SAID = 12
-- With less than this beside the card, the badges and the words share one column.
local ROOMY = 330

local BUTTON = PlayerListConfig.ButtonSize
-- The plate that is drawn of it, and the menu's place for it: the margin at the right of everything there.
local BUTTON_PLATE = 46

-- How long a request for a friend or for the party is shown as sent before it may be made again.
local SENT = 6
-- Two things this close together, in seconds, are one press heard twice.
local SAME_PRESS = 0.1

local PlayerListController = {}

local trove = Trove.new()
-- What listens while the list is up, and only then.
local watching = Trove.new()

local gui: ScreenGui
local chrome: any
local panel: Frame
local list: ScrollingFrame
local countLabel: TextLabel
local hintLabel: TextLabel
local alone: { frame: Frame, title: TextLabel, line: TextLabel }
local away: TextButton
local cornerGui: ScreenGui
local cornerButton: TextButton
local cornerWord: TextLabel

type Row = {
	who: Player,
	frame: Frame,
	plate: Frame,
	edge: UIStroke,
	press: TextButton,
	card: any,
	badges: { any },
	worn: string,
	marks: { Widgets.Chip },
	callsign: TextLabel,
	status: TextLabel,
	line: TextLabel,
	actions: Frame,
	friend: TextButton,
	friendWord: TextLabel,
	party: TextButton,
	partyWord: TextLabel,
	own: TextButton,
	nothing: TextLabel,
	links: { () -> () },
	-- An owner's: what the server has noticed, the two buttons, and somebody who has left under an open row.
	noted: TextLabel?,
	strip: number,
	bounce: any,
	gone: boolean?,
}
local rows: { [Player]: Row } = {}

local state = {
	open = false,
	-- Up only for as long as the key is held: nothing is taken from the player, and nothing can be pressed.
	peek = false,
	suppressed = false,
	-- When the key was last pressed; the one that is down for a look, and since when.
	pressedAt = -math.huge,
	held = nil :: any,
	heldAt = 0,
	-- Whose row is open.
	menuOf = nil :: Player?,
	-- Whether the round's corner and the menu's may have the button.
	corner = false,
	menu = false,
	sortedAt = -math.huge,
	sorting = false,
	wide = 0,
	rowTall = ROW,
	-- Whether Roblox told us about friends made since.
	hearsFriends = false,
	-- For which screen the panel was made as high as it is, while an owner has a row open.
	madeFor = "",
}

--[[ What only an owner has. `noted` is what the server has noticed, by UserId. ]]
local bouncer = {
	open = nil :: TextButton?,
	said = nil :: TextLabel?,
	noted = {} :: { [number]: any },
	saidAt = -math.huge,
}

-- By UserId: true for a friend, false for none, nil for not known yet.
local friends: { [number]: boolean } = {}
-- By UserId: when a request to them was made from here.
local befriended: { [number]: number } = {}
local invited: { [number]: number } = {}

local restore = {
	cameraMode = nil :: any,
	cameraZoom = nil :: any,
	cameraMinZoom = nil :: any,
	mouseIcon = nil :: any,
}

-- ── small helpers ───────────────────────────────────────────────────────────

local function callController(name: string, method: string, ...: any): any
	local controller = Registry.find(name)
	if controller and typeof(controller[method]) == "function" then
		local ok, answer = pcall(controller[method], controller, ...)
		return if ok then answer else nil
	end
	return nil
end

local function menuIsOpen(): boolean
	return callController("MainMenuController", "isOpen") == true
end

local function pauseIsOpen(): boolean
	return callController("PauseController", "isOpen") == true
end

local function scheme(): string
	return callController("InputController", "getScheme") or "Desktop"
end

local function roundIsOn(): boolean
	local round = Workspace:GetAttribute(GA.RoundState)
	return round == Enums.RoundState.InProgress or round == Enums.RoundState.Starting
end

--[[ Whether something has the screen that this may not come over: another full panel, a film, the loading screen, or
     Roblox's own menu. The map vote is not among them: who is here is worth knowing while one votes. ]]
local function screenIsTaken(): boolean
	for _, name in { "CutsceneController", "ExitController", "IntroController", "SplashController" } do
		if callController(name, "isRunning") == true then
			return true
		end
	end
	return callController("CutsceneController", "isFadingUp") == true
		or GuiService.MenuIsOpen
		or Covering.anyOpen(false)
end

--[[ The party this player is in, as PlayController was last told. ]]
local function partyNow(): any
	return callController("PlayController", "getParty")
		or { inParty = false, host = "", members = {}, invited = {} }
end

local function inMyParty(other: Player): boolean
	local party = partyNow()
	return other ~= player and party.inParty == true and table.find(party.members, other.Name) ~= nil
end

local function isBouncer(): boolean
	return BouncerConfig.Enabled and GameConfig.isOwner(player)
end

-- Whether REMOVE and BAN are for them: not for an owner, and so not for oneself.
local function mayBounce(other: Player): boolean
	return isBouncer() and other ~= player and not GameConfig.isOwner(other)
end

-- Whether every row stays where it is: an owner has one open, and is about to press something about somebody.
local function steady(): boolean
	return state.menuOf ~= nil and isBouncer()
end

-- Where the list begins under the title.
local function listTop(): number
	return LIST_TOP + (if isBouncer() then BOUNCE_HEAD + GAP else 0)
end

-- ── what somebody is doing ──────────────────────────────────────────────────

type Standing = { group: number, word: string, color: Color3, kills: number, line: string }

-- Where in the list they are, after you and your party: in the round (watching it included), or in the menu.
local GROUP = table.freeze({ Me = 1, Party = 2, Round = 3, Menu = 4 })

local function plural(count: number, one: string, many: string): string
	return string.format("%d %s", count, if count == 1 then one else many)
end

--[[ Read off the attributes the server writes. Somebody on the infected's side in VERSUS has no survivor's body, and
     is in the round all the same. LeftMatch is false for whoever has picked a mode, true for whoever has walked out and
     nil for somebody who has done neither yet: only the first is waiting for a way in. ]]
local function standingOf(other: Player): Standing
	local live = roundIsOn()
	local mode = Workspace:GetAttribute(GA.Mode)
	local body = Attributes.get(other, PA.State, STATE.Spectating)
	local left = other:GetAttribute(PA.LeftMatch)
	local infected = mode == MODE.Versus and other:GetAttribute(PA.VersusRole) == Enums.Team.Infected
	local place = tonumber(other:GetAttribute(PA.Place)) or 0

	local word, color, group = "IN THE MENU", COLOR.TextDim, GROUP.Menu
	if live and left ~= true then
		group = GROUP.Round
		if body == STATE.Spectating and infected then
			word, color = "IN THE ROUND", COLOR.TextPrimary
		elseif body == STATE.Spectating then
			if left == false then
				word, color = "WATCHING", COLOR.TextSecondary
			else
				group = GROUP.Menu
			end
		elseif body == STATE.Dead then
			word, color = "DEAD", COLOR.Danger
		elseif body == STATE.Incapacitated or body == STATE.LedgeHanging then
			word, color = "DOWN", COLOR.Warning
		else
			word, color = "IN THE ROUND", COLOR.TextPrimary
		end
	end

	local kills, said = 0, {}
	if group == GROUP.Round then
		local count = other:GetAttribute(PA.RoundKills)
		kills = if typeof(count) == "number" then count else 0
		if mode == MODE.Versus then
			table.insert(said, if infected then "INFECTED" else "SURVIVOR")
		elseif mode == MODE.EveryMan and place > 0 then
			table.insert(said, RivalsPoster.ordinal(place) .. " PLACE")
		elseif mode == MODE.EveryMan and word ~= "WATCHING" then
			table.insert(said, "STILL IN")
		end
		table.insert(said, plural(kills, "KILL", "KILLS"))
	end

	if other == player then
		group = GROUP.Me
	elseif inMyParty(other) then
		group = GROUP.Party
	end
	return { group = group, word = word, color = color, kills = kills, line = table.concat(said, "  ·  ") }
end

-- ── friends ─────────────────────────────────────────────────────────────────

local refresh: () -> ()
local placeCorner: () -> ()
local drawRow: (row: Row) -> ()
local settleRows: () -> ()

local function isGuest(other: Player): boolean
	return other.UserId <= 0
end

--[[ Asked once for each person, the first time they are on a list that is up. A question Roblox does not answer leaves
     them somebody like any other, and is asked again next time. ]]
local asking: { [number]: boolean } = {}
local function learnFriend(other: Player)
	local id = other.UserId
	if other == player or isGuest(other) or friends[id] ~= nil or asking[id] then
		return
	end
	asking[id] = true
	task.spawn(function()
		local ok, answer = pcall(player.IsFriendsWithAsync, player, id)
		asking[id] = nil
		if ok then
			friends[id] = answer == true
			local row = rows[other]
			if row and state.open then
				drawRow(row)
			end
		end
	end)
end

--[[ Roblox says so when a friend is made or lost while one plays. Asked for at the first look and not at the start:
     what answers it is made by Roblox's own scripts, which may be later than ours. ]]
local function hearFriends()
	if state.hearsFriends then
		return
	end
	for core, now in { PlayerFriendedEvent = true, PlayerUnfriendedEvent = false } do
		local ok, bindable = pcall(StarterGui.GetCore, StarterGui, core)
		if ok and typeof(bindable) == "Instance" and bindable:IsA("BindableEvent") then
			state.hearsFriends = true
			trove:connect(bindable.Event, function(other: any)
				if typeof(other) == "Instance" and other:IsA("Player") then
					friends[other.UserId] = now
					befriended[other.UserId] = nil
					local row = rows[other]
					if row and state.open then
						drawRow(row)
					end
				end
			end)
		end
	end
end

local function sentTo(book: { [number]: number }, other: Player): boolean
	local at = book[other.UserId]
	return at ~= nil and os.clock() - at < SENT
end

-- ── a row ───────────────────────────────────────────────────────────────────

--[[ Whether this player may ask `other` into their party, as the PARTY page has it: only from the menu, only the host
     or somebody with no party yet, and only while there is a place. The server has the last word (LobbyService). ]]
local function mayInvite(other: Player): boolean
	local party = partyNow()
	return other ~= player
		and other.Parent ~= nil
		and menuIsOpen()
		and Registry.find("PlayController") ~= nil
		and not inMyParty(other)
		and (not party.inParty or party.host == player.Name)
		and #party.members < GameConfig.MaxSurvivors
end

local function mayBefriend(other: Player): boolean
	return other ~= player and other.Parent ~= nil and not isGuest(other) and friends[other.UserId] ~= true
end

-- Whether there is a page to change one's card on at all: both switches, INVENTORY's and the cards' own.
local CAN_DRESS = InventoryConfig.Enabled and LookConfig.Enabled

-- The way to the cards, for your own row: only where the inventory can be opened, which is the menu.
local function mayDress(other: Player): boolean
	return CAN_DRESS and other == player and menuIsOpen()
end

local function closeMenu(focus: boolean?)
	local row = state.menuOf and rows[state.menuOf]
	state.menuOf = nil
	if row then
		if row.bounce then
			row.bounce:rest()
		end
		drawRow(row)
		if focus then
			GamepadFocus.capture(row.press)
		end
	end
	settleRows()
end

local function openMenu(row: Row)
	local before = state.menuOf and rows[state.menuOf]
	if before == row then
		closeMenu(true)
		UiSound.play(AudioConfig.UI.MenuBack)
		return
	end
	if row.bounce and row.bounce:asking() and row.bounce.step ~= "Sent" then
		row.bounce:rest()
	end
	state.menuOf = row.who
	if before then
		if before.bounce then
			before.bounce:rest()
		end
		drawRow(before)
	end
	if row.bounce then
		row.bounce:rest()
	end
	drawRow(row)
	UiSound.play(AudioConfig.UI.MenuConfirm)
	local first = row.bounce and row.bounce.frame.Visible and row.bounce:first()
	for _, button in { row.own, row.friend, row.party, first or nil } do
		if button.Visible and button.Active then
			GamepadFocus.capture(button)
			break
		end
	end
	--[[ The last row opens under the foot of the list: it is brought up as far as it takes. Two frames on, because the
	     list has to be laid out with it first, and its canvas after that. ]]
	task.spawn(function()
		RunService.Heartbeat:Wait()
		RunService.Heartbeat:Wait()
		if state.menuOf ~= row.who or not row.frame.Parent then
			return
		end
		local foot = row.frame.AbsolutePosition.Y + row.frame.AbsoluteSize.Y
		local over = foot - (list.AbsolutePosition.Y + list.AbsoluteSize.Y)
		if over > 0 then
			list.CanvasPosition += Vector2.new(0, over + 2)
		end
	end)
end

-- The line round a row: lit while it is open, and a little on your own.
local function edgeOf(other: Player): Color3
	return if state.menuOf == other
		then COLOR.Accent
		elseif other == player then COLOR.AccentDim
		else COLOR.Border
end

local function actionButton(parent: Instance, name: string, strong: boolean): (TextButton, TextLabel)
	local button = Widgets.button(parent, name)
	button.BackgroundColor3 = if strong then COLOR.Accent else COLOR.PanelRaised
	button.BackgroundTransparency = if strong then 0 else PANEL.ActionFill
	Widgets.edge(button, SHAPE.Row, if strong then COLOR.Accent else COLOR.Border)
	local word = Widgets.label(
		button,
		"Label",
		FONT.Heading,
		TEXT.Body,
		if strong then COLOR.Background else COLOR.TextPrimary
	)
	word.Size = UDim2.fromScale(1, 1)
	word.TextXAlignment = Enum.TextXAlignment.Center
	return button, word
end

local function makeRow(other: Player): Row
	local frame = Widgets.frame(list, "Row", COLOR.Panel, 1)
	local plate = Widgets.frame(frame, "Plate", COLOR.PanelRaised, PANEL.RaisedFill)
	plate.Size = UDim2.fromScale(1, 1)
	local edge = Widgets.edge(plate, SHAPE.Tile)

	local card = NameCard.new(frame, 200)
	-- The callsign or title they wear, as it stands over their head and in RANKS.
	local callsign = Widgets.label(frame, "Callsign", FONT.Heading, TEXT.Small, COLOR.TextSecondary)
	local status = Widgets.label(frame, "Status", FONT.Heading, TEXT.Large, COLOR.TextPrimary)
	status.TextXAlignment = Enum.TextXAlignment.Right
	local line = Widgets.label(frame, "Line", FONT.Body, TEXT.Small, COLOR.TextSecondary)
	line.TextXAlignment = Enum.TextXAlignment.Right

	-- Whose row it is to you, and whether anybody is at the controls.
	local marks = {}
	for index = 1, 2 do
		marks[index] = Widgets.chip(frame, "Mark" .. index, FONT.Heading, TEXT.Small, COLOR.TextSecondary)
	end

	--[[ Over everything on the row and as large as it, but not over what opens under it. ]]
	local press = Widgets.button(frame, "Press")
	press.ZIndex = 5
	Widgets.round(press, SHAPE.Tile)

	local actions = Widgets.frame(frame, "Actions", COLOR.Panel, 1)
	actions.Visible = false
	local own, ownWord = actionButton(actions, "Own", true)
	ownWord.Text = "CHANGE MY CARD"
	local friend, friendWord = actionButton(actions, "Friend", true)
	local party, partyWord = actionButton(actions, "Party", false)
	local nothing = Widgets.label(actions, "Nothing", FONT.Body, TEXT.Body, COLOR.TextSecondary)
	nothing.TextXAlignment = Enum.TextXAlignment.Center

	local row: Row = {
		who = other,
		frame = frame,
		plate = plate,
		edge = edge,
		press = press,
		card = card,
		badges = {},
		worn = "",
		marks = marks,
		callsign = callsign,
		status = status,
		line = line,
		actions = actions,
		friend = friend,
		friendWord = friendWord,
		party = party,
		partyWord = partyWord,
		own = own,
		nothing = nothing,
		links = {},
		strip = 0,
	}
	if mayBounce(other) then
		local noted = Widgets.label(frame, "Noted", FONT.Heading, TEXT.Small, COLOR.Warning)
		noted.Visible = false
		row.noted = noted
		row.bounce = BouncerButtons.new(frame, function(ok: boolean, line: string, what: string?)
			bouncer.say(line, ok)
			-- They are out, or on their way: the row has nothing more to say, and the others may move again.
			if state.menuOf == other and (ok or what == "Ban") then
				closeMenu(true)
			end
		end)
		row.bounce.frame.Visible = false
		row.bounce:set({ id = other.UserId, name = other.Name, display = other.DisplayName }, {
			remove = true,
			ban = true,
		})
	end

	-- For as long as the row is there. Its instances take their own connections with them as they are destroyed.
	press.Activated:Connect(function()
		openMenu(row)
	end)
	press.MouseEnter:Connect(function()
		edge.Color = COLOR.BorderBright
	end)
	press.MouseLeave:Connect(function()
		edge.Color = edgeOf(other)
	end)
	friend.Activated:Connect(function()
		if not mayBefriend(other) or sentTo(befriended, other) then
			return
		end
		befriended[other.UserId] = os.clock()
		UiSound.play(AudioConfig.UI.MenuConfirm)
		-- Roblox's own window asks once more, and it is Roblox that sends it.
		local ok = pcall(StarterGui.SetCore, StarterGui, "PromptSendFriendRequest", other)
		if not ok then
			befriended[other.UserId] = nil
		end
		drawRow(row)
		task.delay(SENT + 0.05, function()
			if rows[other] == row and state.open then
				drawRow(row)
			end
		end)
	end)
	party.Activated:Connect(function()
		if not mayInvite(other) or sentTo(invited, other) then
			return
		end
		invited[other.UserId] = os.clock()
		UiSound.play(AudioConfig.UI.MenuConfirm)
		callController("PlayController", "invite", other)
		drawRow(row)
		task.delay(SENT + 0.05, function()
			if rows[other] == row and state.open then
				drawRow(row)
			end
		end)
	end)
	own.Activated:Connect(function()
		if mayDress(other) then
			PlayerListController:close()
			callController("InventoryController", "open", "Cards")
		end
	end)
	return row
end

-- The badges they wear, each a plate of the badges' own part.
local function drawBadges(row: Row)
	if not BadgeConfig.Enabled then
		return
	end
	local worn = row.who:GetAttribute(PA.WornBadges)
	local said = if typeof(worn) == "string" then worn else ""
	if said == row.worn then
		return
	end
	row.worn = said
	local ids = BadgeConfig.split(said)
	for index, id in ids do
		local plate = row.badges[index]
		if not plate then
			plate = BadgePlate.new(row.frame)
			row.badges[index] = plate
		end
		plate:set(id, true)
		plate.frame.Visible = true
	end
	for index = #ids + 1, #row.badges do
		row.badges[index].frame.Visible = false
	end
end

--[[ Where everything on a row is. Beside the card with room to spare: the badges, the marks, and the words at the right
     end. Without it: the words, and under them the badges and the marks. ]]
local function layRow(row: Row)
	local tall = state.rowTall
	local wide = state.wide
	local cardTall = tall - ROW_AIR * 2
	local cardWide = math.min(cardTall * 4, math.floor(wide * 0.52))
	cardTall = cardWide / 4
	row.card:resize(cardWide)
	row.card.root.Position = UDim2.fromOffset(ROW_AIR, math.floor((tall - cardTall) / 2 + 0.5))

	local left = ROW_AIR + cardWide + 12
	local right = wide - 12
	local roomy = right - left >= ROOMY
	local size = if roomy then BADGE else BADGE_SMALL
	local x = left
	if BadgeConfig.Enabled then
		for index, plate in row.badges do
			plate:resize(size)
			plate.frame.AnchorPoint = Vector2.new(0, 0.5)
			plate.frame.Position = UDim2.fromOffset(
				left + (index - 1) * (size + 4),
				if roomy then tall / 2 else tall - size / 2 - 6
			)
		end
		if roomy then
			-- The same place for everybody, so that the marks stand under each other.
			x = left + BadgeConfig.Worn * (size + 4) + 8
		else
			x = left + #BadgeConfig.split(row.worn) * (size + 4)
		end
	end

	local first, second = row.marks[1].box, row.marks[2].box
	local wordWide = if roomy then 168 else right - left
	if roomy then
		first.AnchorPoint, second.AnchorPoint = Vector2.new(0, 0.5), Vector2.new(0, 0.5)
		local both = first.Visible and second.Visible
		first.Position = UDim2.fromOffset(x, if both then tall / 2 - 13 else tall / 2)
		second.Position = UDim2.fromOffset(x, if both and first.Visible then tall / 2 + 13 else tall / 2)
		row.status.Position = UDim2.fromOffset(right - wordWide, 6)
		row.status.Size = UDim2.fromOffset(wordWide, if row.line.Text == "" then tall - 12 else tall / 2 - 4)
		row.line.Position = UDim2.fromOffset(right - wordWide, tall / 2 + 2)
		row.line.Size = UDim2.fromOffset(wordWide, tall / 2 - 10)
	else
		first.AnchorPoint, second.AnchorPoint = Vector2.new(1, 1), Vector2.new(1, 1)
		first.Position = UDim2.fromOffset(right, tall - 5)
		second.Position =
			UDim2.fromOffset(right - (if first.Visible then first.Size.X.Offset + 4 else 0), tall - 5)
		row.status.Position = UDim2.fromOffset(left, 3)
		row.status.Size = UDim2.fromOffset(wordWide, tall / 2 - 8)
		row.line.Position = UDim2.fromOffset(left, tall / 2 - 8)
		row.line.Size = UDim2.fromOffset(wordWide, 14)
	end
	--[[ The callsign, between the badges and the words: under the one mark somebody has, or in its place. Two marks are
	     two lines already, and a narrow row has no room for a third thing: there it is left out. ]]
	local called = row.callsign.Text
	row.callsign.Visible = called ~= "" and roomy and not (first.Visible and second.Visible)
	if row.callsign.Visible then
		local room = right - wordWide - x - 6
		local marked = first.Visible or second.Visible
		row.callsign.TextSize = TouchLayout.fitText(called, FONT.Heading, room, TEXT.Small, TEXT.Tiny)
		row.callsign.Position = UDim2.fromOffset(x, tall / 2 + (if marked then 4 else -9))
		row.callsign.Size = UDim2.fromOffset(room, 18)
		if marked then
			local mark = if first.Visible then first else second
			mark.Position = UDim2.fromOffset(x, tall / 2 - 11)
		end
	end
	-- One line each, however narrow the window: smaller before cut.
	row.status.TextSize = TouchLayout.fitText(
		row.status.Text,
		FONT.Heading,
		wordWide,
		if roomy then TEXT.Large else TEXT.Body,
		TEXT.Tiny
	)
	row.line.TextSize =
		TouchLayout.fitText(row.line.Text, FONT.Body, wordWide, if roomy then TEXT.Small else TEXT.Tiny, 9)

	local open = state.menuOf == row.who
	if row.noted then
		--[[ A line of its own under the card, where there is something to say. It comes and goes with the row's height,
		     so not while a row is open. ]]
		local words = BouncerConfig.words(bouncer.noted[row.who.UserId])
		if not steady() or row.strip > 0 then
			row.strip = if words ~= "" then NOTED else row.strip
			if words == "" and not steady() then
				row.strip = 0
			end
		end
		row.noted.Visible = row.strip > 0
		row.noted.Position = UDim2.fromOffset(ROW_AIR + 6, tall - 3)
		row.noted.Size = UDim2.fromOffset(wide - ROW_AIR * 2 - 12, NOTED)
		row.noted.TextSize =
			TouchLayout.fitText(words, FONT.Heading, wide - ROW_AIR * 2 - 12, TEXT.Body, TEXT.Tiny)
		row.noted.Text = TouchLayout.cutText(words, FONT.Heading, row.noted.TextSize, wide - ROW_AIR * 2 - 12)
		tall += row.strip
	end
	local bounces = open and row.bounce ~= nil
	row.press.Size = UDim2.fromOffset(wide, tall)
	row.actions.Visible = open
	row.frame.Size =
		UDim2.fromOffset(wide, tall + (if open then ACTIONS else 0) + (if bounces then BOUNCE else 0))
	if row.bounce then
		row.bounce.frame.Visible = bounces
		row.bounce.frame.Position = UDim2.fromOffset(ROW_AIR + 3, tall + ACTIONS - GAP - 2 + BOUNCE_GAP)
		row.bounce:resize(wide - ROW_AIR * 2 - 6, PANEL.RowHeightTouch)
	end
	if open then
		row.actions.Position = UDim2.fromOffset(ROW_AIR + 3, tall + GAP - 2)
		row.actions.Size = UDim2.fromOffset(wide - ROW_AIR * 2 - 6, ACTIONS - GAP * 2)
		local shown = {}
		for _, button in { row.own, row.friend, row.party } do
			if button.Visible then
				table.insert(shown, button)
			end
		end
		for index, button in shown do
			button.Position = UDim2.new((index - 1) / #shown, if index > 1 then GAP / 2 else 0, 0, 0)
			button.Size = UDim2.new(1 / #shown, if #shown > 1 then -GAP / 2 else 0, 1, 0)
		end
		row.nothing.Size = UDim2.fromScale(1, 1)
	end
end

function drawRow(row: Row)
	local other = row.who
	local now = standingOf(other)
	local me = other == player
	local friend = friends[other.UserId] == true
	row.card:show(NameCard.of(other))
	drawBadges(row)
	if row.gone then
		now.word, now.color, now.line = "LEFT", COLOR.TextDim, ""
	end
	row.status.Text = now.word
	row.status.TextColor3 = now.color
	row.line.Text = now.line
	local tag = ServiceTag.read(other)
	row.callsign.Text = if tag then tag.title else ""
	row.callsign.TextColor3 = if tag and tag.accent then tag.accent else COLOR.TextSecondary

	-- You, or your party, or a friend: the nearest of them. A friend in the party is said as both.
	local group = now.group
	local mark, tone = "", COLOR.TextSecondary
	if me then
		mark, tone = "YOU", COLOR.AccentBright
	elseif group == GROUP.Party then
		mark, tone = if friend then "FRIEND  ·  PARTY" else "PARTY", UITheme.Party.Ready
	elseif friend then
		mark, tone = "FRIEND", UITheme.Party.Ready
	end
	row.marks[1].say(mark, tone)
	row.marks[2].say(if other:GetAttribute(PA.Idle) == true then "AFK" else "", COLOR.Warning)

	local open = state.menuOf == other
	row.edge.Color = edgeOf(other)
	row.press.Visible = not state.peek

	if open then
		row.own.Visible = mayDress(other)
		row.friend.Visible = mayBefriend(other)
		row.party.Visible = mayInvite(other)
		local asked = sentTo(befriended, other)
		row.friendWord.Text = if asked then "ASKED" else "ADD FRIEND"
		row.friendWord.TextColor3 = if asked then COLOR.TextSecondary else COLOR.Background
		row.friend.BackgroundTransparency = if asked then 1 else 0
		local there = table.find(partyNow().invited or {}, other.Name) ~= nil or sentTo(invited, other)
		row.partyWord.Text = if there then "INVITED" else "INVITE TO PARTY"
		row.partyWord.TextColor3 = if there then COLOR.TextSecondary else COLOR.TextPrimary
		row.nothing.Visible = not (row.own.Visible or row.friend.Visible or row.party.Visible)
		row.nothing.Text = if me
			then "THIS IS HOW THE OTHERS SEE YOU." .. (if CAN_DRESS
				then " YOUR CARD IS CHANGED IN THE MENU."
				else "")
			elseif row.gone then "THEY HAVE LEFT."
			elseif isGuest(other) then "A GUEST. THERE IS NOTHING TO ADD HERE."
			elseif group == GROUP.Party then "YOUR FRIEND, AND IN YOUR PARTY."
			else "YOU ARE FRIENDS ALREADY."
		row.nothing.TextSize =
			TouchLayout.fitText(row.nothing.Text, FONT.Body, state.wide - 40, TEXT.Body, TEXT.Tiny)
		-- What a controller stood on may have gone meanwhile.
		local on = GuiService.SelectedObject
		if on and on:IsDescendantOf(row.actions) and not (on :: GuiObject).Visible then
			GamepadFocus.capture(row.press)
		end
	end
	layRow(row)
end

local function dropRow(other: Player)
	local row = rows[other]
	if not row then
		return
	end
	rows[other] = nil
	friends[other.UserId] = nil
	befriended[other.UserId] = nil
	invited[other.UserId] = nil
	local on = GuiService.SelectedObject
	local stood = on ~= nil and on:IsDescendantOf(row.frame)
	if state.menuOf == other then
		state.menuOf = nil
	end
	for _, drop in row.links do
		drop()
	end
	for _, plate in row.badges do
		pcall(plate.destroy, plate)
	end
	row.card:destroy()
	if row.bounce then
		row.bounce:destroy()
	end
	row.frame:Destroy()
	-- A controller with nothing selected cannot do anything at all.
	if stood and state.open then
		local mine = rows[player]
		GamepadFocus.capture(if mine then mine.press else chrome.close)
	end
end

-- ── the list ────────────────────────────────────────────────────────────────

local function sortRows()
	state.sortedAt = os.clock()
	local order = {}
	for other, row in rows do
		local now = standingOf(other)
		table.insert(
			order,
			{ row = row, group = now.group, kills = now.kills, name = string.lower(other.DisplayName) }
		)
	end
	table.sort(order, function(a, b)
		if a.group ~= b.group then
			return a.group < b.group
		elseif a.kills ~= b.kills then
			return a.kills > b.kills
		elseif a.name ~= b.name then
			return a.name < b.name
		end
		return a.row.who.UserId < b.row.who.UserId
	end)
	for index, entry in order do
		entry.row.frame.LayoutOrder = index
	end
end

-- An owner's row is shut: whoever left under it goes now, and everybody stands where they belong.
function settleRows()
	if not isBouncer() then
		return
	end
	for other, row in table.clone(rows) do
		if row.gone then
			dropRow(other)
		end
	end
	if state.open then
		refresh()
		sortRows()
	end
end

--[[ Asks for another look at the order. It comes at once where the last one is long enough ago, and at the end of
     that time where it is not, once for however many asked. Never under an open row. ]]
local function sortSoon()
	if state.sorting then
		return
	end
	local wait = state.sortedAt + PlayerListConfig.SortEvery - os.clock()
	state.sorting = true
	task.delay(math.max(wait, 0), function()
		state.sorting = false
		if state.open and state.menuOf == nil then
			sortRows()
		end
	end)
end

local function headCount(): number
	local count = 0
	for _, row in rows do
		if not row.gone then
			count += 1
		end
	end
	return count
end

--[[ As high as it has to be, with room for one row to open, and no higher than a panel gets: three people in a box made
     for thirty look lost. ]]
local function fitHeight()
	local _, height = SafeArea.usable(gui)
	if steady() then
		return
	end
	local need = listTop() + LAYOUT.PanelPadding + ACTIONS + Widgets.LineRoom * 2
	need += headCount() * (state.rowTall + GAP)
	if isBouncer() then
		need += BOUNCE
		for _, row in rows do
			need += row.strip
		end
	end
	if alone.frame.Visible then
		need += ALONE + GAP
	end
	if away.Visible then
		need += PANEL.RowHeightTouch + GAP
	end
	panel.Size = UDim2.fromOffset(panel.Size.X.Offset, math.floor(math.min(need, height * PANEL.HeightScale)))
end

local function drawHead()
	local count = headCount()
	countLabel.Text = plural(count, "PLAYER IS HERE", "PLAYERS ARE HERE")
	local how = scheme()
	hintLabel.Text = if how == "Desktop"
		then "HOLD " .. Glyph.forAction("PlayerList", how) .. " FOR A LOOK, PRESS IT TO KEEP THIS OPEN"
		elseif how == "Gamepad" then "VIEW + ▼"
		else ""
	if not steady() then
		alone.frame.Visible = count <= 1
	end
	away.Visible = not state.peek and callController("PlayController", "canInviteFriends") == true
	if bouncer.open then
		bouncer.open.Visible = not state.peek
	end
	fitHeight()
end

--[[ How large everything is, for the screen there is now. ]]
local function layout()
	local width, height = SafeArea.usable(gui)
	local wide = math.min(PANEL_WIDTH, width - LAYOUT.ScreenMargin * 2)
	-- As high as it was for as long as an owner has a row open, unless the screen itself is another one now.
	local screen = string.format("%d %d", width, height)
	local tall = if steady() and state.madeFor == screen
		then panel.Size.Y.Offset
		else math.floor(height * PANEL.HeightScale)
	state.madeFor = screen
	panel.Size = UDim2.fromOffset(math.max(math.floor(wide), 280), tall)
	local touch = scheme() == "Touch"
	Widgets.thumbClose(chrome.close, touch)

	local inner = panel.Size.X.Offset - LAYOUT.PanelPadding * 2
	countLabel.Position = UDim2.fromOffset(LAYOUT.PanelPadding + 2, PANEL.HeaderHeight + 2)
	countLabel.Size = UDim2.fromOffset(inner * 0.4, HEAD_LINE)
	hintLabel.Position = UDim2.fromOffset(LAYOUT.PanelPadding + inner * 0.4, PANEL.HeaderHeight + 2)
	hintLabel.Size = UDim2.fromOffset(inner * 0.6 - 2, HEAD_LINE)
	hintLabel.Visible = inner > 460

	list.Position = UDim2.fromOffset(LAYOUT.PanelPadding, listTop())
	list.Size = UDim2.new(1, -LAYOUT.PanelPadding * 2, 1, -listTop() - LAYOUT.PanelPadding)
	bouncer.lay(inner)
	state.wide = inner - Widgets.LineRoom * 2 - PANEL.ScrollBarWidth - 3
	state.rowTall = if state.wide < 480
		then math.max(ROW_NARROW, PANEL.RowHeightTouch)
		elseif TouchLayout.isShort(height) then ROW_COMPACT
		else ROW

	alone.frame.Size = UDim2.fromOffset(state.wide, ALONE)
	alone.title.TextSize =
		TouchLayout.fitText(alone.title.Text, FONT.Heading, state.wide - 24, TEXT.Large, TEXT.Small)
	alone.line.TextSize =
		TouchLayout.fitText(alone.line.Text, FONT.Body, state.wide - 24, TEXT.Body, TEXT.Tiny)
	away.Size = UDim2.fromOffset(state.wide, PANEL.RowHeightTouch)
end

--[[ One redraw at the end of the frame for however many things changed in it. ]]
local dirty: { [Player]: boolean } = {}
local flushing = false
local function touchRow(other: Player)
	dirty[other] = true
	if flushing then
		return
	end
	flushing = true
	task.defer(function()
		flushing = false
		local now = table.clone(dirty)
		table.clear(dirty)
		if not state.open then
			return
		end
		for each in now do
			local row = rows[each]
			if row then
				drawRow(row)
			end
		end
		sortSoon()
	end)
end

-- What of somebody is on their row, besides what the card itself listens to.
local HEARD = {
	PA.State,
	PA.LeftMatch,
	PA.RoundKills,
	PA.Idle,
	PA.VersusRole,
	PA.Place,
	PA.WornBadges,
	PA.Callsign,
}

local function hear(row: Row)
	local other = row.who
	local function changed()
		touchRow(other)
	end
	table.insert(row.links, NameCard.watch(other, changed))
	for _, name in HEARD do
		local link = other:GetAttributeChangedSignal(name):Connect(changed)
		table.insert(row.links, function()
			link:Disconnect()
		end)
	end
end

local function deafen(row: Row)
	for _, drop in row.links do
		drop()
	end
	table.clear(row.links)
end

local function addRow(other: Player)
	if rows[other] then
		return
	end
	local row = makeRow(other)
	if state.open then
		-- Whoever comes while somebody is looking stands at the end until the order is looked at again, not on top.
		row.frame.LayoutOrder = 890
	end
	rows[other] = row
	hear(row)
	learnFriend(other)
end

function refresh()
	if not state.open then
		return
	end
	layout()
	for _, row in rows do
		drawRow(row)
	end
	drawHead()
end

-- ── an owner's head and news ────────────────────────────────────────────────

--[[ At the head: the way to REMOVED AND BANNED, and beside it what came of the last press. ]]
function bouncer.build()
	local button, word = actionButton(panel, "Bouncer", false)
	word.Text = "REMOVED AND BANNED"
	bouncer.open = button
	local said = Widgets.label(panel, "Said", FONT.Heading, TEXT.Small, COLOR.TextSecondary)
	said.TextWrapped = true
	bouncer.said = said
	trove:connect(button.Activated, function()
		PlayerListController:close()
		callController("BouncerPage", "open")
	end)
	trove:connect(Remotes.Event.BouncerNews.OnClientEvent, function(news: any)
		if typeof(news) ~= "table" or news.kind ~= "Here" or typeof(news.list) ~= "table" then
			return
		end
		local before = table.clone(bouncer.noted)
		table.clear(bouncer.noted)
		for other, row in rows do
			-- The server speaks of those who are here. Who has left under an open row keeps what stood there.
			if row.gone then
				bouncer.noted[other.UserId] = before[other.UserId]
			end
		end
		for _, one in news.list do
			if typeof(one) == "table" and typeof(one.id) == "number" then
				bouncer.noted[one.id] = one.notes
			end
		end
		if state.open then
			for _, row in rows do
				drawRow(row)
			end
			drawHead()
		end
	end)
end

function bouncer.lay(inner: number)
	local button, said = bouncer.open, bouncer.said
	if not button or not said then
		return
	end
	local top = LIST_TOP - GAP + 2
	local wide = math.min(240, math.floor(inner * 0.5))
	button.Position = UDim2.fromOffset(LAYOUT.PanelPadding + Widgets.LineRoom, top)
	button.Size = UDim2.fromOffset(wide, BOUNCE_HEAD)
	local word = button:FindFirstChild("Label") :: TextLabel
	word.TextSize = TouchLayout.fitText(word.Text, FONT.Heading, wide - 16, TEXT.Body, TEXT.Tiny)
	local room = inner - wide - 16
	said.Position = UDim2.fromOffset(LAYOUT.PanelPadding + wide + 14, top)
	said.Size = UDim2.fromOffset(room, BOUNCE_HEAD)
	-- As many lines as there is height for, smaller before one is cut.
	local size = TEXT.Body
	while
		size > 9 and TouchLayout.textRows(said.Text, size, FONT.Heading, room) * size * 1.25 > BOUNCE_HEAD
	do
		size -= 1
	end
	said.TextSize = size
end

function bouncer.say(line: string, ok: boolean)
	local said = bouncer.said
	if not said then
		return
	end
	said.Text = line
	said.TextColor3 = if ok then COLOR.TextPrimary else COLOR.Warning
	bouncer.saidAt = os.clock()
	if state.open then
		layout()
		fitHeight()
	end
	local at = bouncer.saidAt
	task.delay(SAID, function()
		if bouncer.saidAt == at then
			said.Text = ""
		end
	end)
end

-- The server says what it has noticed for as long as an owner has the names in front of them.
function bouncer.look(on: boolean)
	if bouncer.open then
		Remotes.Event.BouncerAct:FireServer({ what = if on then "Look" else "Away" })
	end
end

-- ── opening and closing ─────────────────────────────────────────────────────

--[[ The four things every other panel takes, and gives back by the same rules: not while PAUSED is over this one,
     whose they are then. ]]
local function setSuppressed(value: boolean)
	if state.suppressed == value then
		return
	end
	state.suppressed = value
	if not value and pauseIsOpen() then
		return
	end
	callController("InputController", "setEnabled", not value)
	callController("CrosshairController", "setVisible", not value)
	callController("PromptController", "setEnabled", not value)
	callController("TouchController", "setVisible", not value)
end

--[[ Whether any of it takes a press. A panel does all over, or a tap between two rows would go through to the sheet
     behind and put the list away. A look takes none, anywhere. ]]
local function arm(on: boolean)
	chrome.scrim.Visible = on
	chrome.close.Visible = on
	panel.Active = on
	list.Active = on
end

-- From a look to a panel: the mouse, the controls and the buttons.
local function keep()
	state.peek = false
	arm(true)
	setSuppressed(not menuIsOpen())
	FreeCursor.take(restore)
	refresh()
	local mine = rows[player]
	GamepadFocus.capture(if mine then mine.press else chrome.close)
end

local function show(peek: boolean)
	if state.open or not PlayerListConfig.Enabled or not gui or screenIsTaken() then
		return
	end
	state.open = true
	state.peek = peek
	state.menuOf = nil
	arm(not peek)
	gui.Enabled = true
	layout()
	hearFriends()
	for _, row in rows do
		hear(row)
		row.card:live(true)
	end
	for _, other in Players:GetPlayers() do
		addRow(other)
		learnFriend(other)
	end
	watching:connect(Players.PlayerAdded, function(other: Player)
		addRow(other)
		drawRow(rows[other])
		drawHead()
		sortSoon()
	end)
	for _, name in { GA.RoundState, GA.Mode } do
		watching:connect(Workspace:GetAttributeChangedSignal(name), function()
			task.defer(refresh)
			sortSoon()
		end)
	end
	list.CanvasPosition = Vector2.zero
	sortRows()
	placeCorner()
	bouncer.look(true)
	if peek then
		refresh()
	else
		keep()
		UiSound.play(AudioConfig.UI.MenuConfirm)
	end
end

function PlayerListController:isOpen(): boolean
	return state.open
end

--[[ Whether it is only looked at, with the key held: then the player has their controls, and nothing here may be taken
     for the panel that has them (PauseController's holdsControls). ]]
function PlayerListController:leavesControls(): boolean
	return state.open and state.peek
end

function PlayerListController:open()
	show(false)
end

function PlayerListController:close()
	if not state.open then
		return
	end
	local peek = state.peek
	state.open = false
	state.peek = false
	state.held = nil
	gui.Enabled = false
	watching:clean()
	for _, row in rows do
		deafen(row)
		row.card:live(false)
	end
	if state.menuOf then
		closeMenu()
	end
	bouncer.look(false)
	placeCorner()
	if peek then
		return
	end
	GamepadFocus.release(chrome.close)
	--[[ Given back whether or not it was taken: see BackpackController's close. Over the menu the lines below take it
	     away again. ]]
	state.suppressed = true
	setSuppressed(false)
	FreeCursor.giveBack(restore)
	if menuIsOpen() then
		callController("MainMenuController", "reassertSuppression")
	end
	UiSound.play(AudioConfig.UI.MenuBack)
end

function PlayerListController:toggle()
	if state.open then
		self:close()
	else
		self:open()
	end
end

-- PlayController's word that the party is another one now.
function PlayerListController:partyChanged()
	if state.open then
		refresh()
		sortSoon()
	end
end

-- ── the round button ────────────────────────────────────────────────────────

--[[ Three people out of plain shapes, the one in the middle in front. Drawn, as the pause button's bars are: there is
     no such sign in the faces this game is set in. ]]
local function drawPeople(plate: Frame)
	local function person(x: number, foot: number, k: number, color: Color3, order: number)
		local head = Widgets.frame(plate, "Head", color, 0)
		head.AnchorPoint = Vector2.new(0.5, 0.5)
		head.Position = UDim2.fromScale(x, foot - 0.37 * k)
		head.Size = UDim2.fromScale(0.21 * k, 0.21 * k)
		head.ZIndex = order
		Widgets.round(head)
		local shoulders = Widgets.frame(plate, "Shoulders", color, 0)
		shoulders.AnchorPoint = Vector2.new(0.5, 1)
		shoulders.Position = UDim2.fromScale(x, foot)
		shoulders.Size = UDim2.fromScale(0.38 * k, 0.24 * k)
		shoulders.ZIndex = order
		local corner = Widgets.round(shoulders)
		corner.CornerRadius = UDim.new(0.5, 0)
	end
	person(0.27, 0.68, 0.8, COLOR.TextDim, 2)
	person(0.73, 0.68, 0.8, COLOR.TextDim, 2)
	-- A dark edge round the one in front, so the three do not run together.
	local rim = Widgets.frame(plate, "Rim", COLOR.Panel, 0)
	rim.AnchorPoint = Vector2.new(0.5, 1)
	rim.Position = UDim2.fromScale(0.5, 0.78)
	rim.Size = UDim2.fromScale(0.5, 0.32)
	rim.ZIndex = 3
	Widgets.round(rim)
	person(0.5, 0.75, 1, COLOR.TextPrimary, 4)
end

--[[ Where the button is, and whether it is. In a round only under a thumb, left of PAUSE and level with it at the foot.
     In the menu for everybody, in the margin at the right that everything on that page keeps free, and beside
     the title on a screen so narrow that there is no such margin. ]]
function placeCorner()
	if not cornerGui then
		return
	end
	local screen = TouchLayout.now()
	local inMenu = state.menu
	local inRound = state.corner and not inMenu and screen.touch
	cornerGui.Enabled = PlayerListConfig.Enabled and not state.open and (inMenu or inRound)
	-- Over the menu's own page, and under whatever opens from it. In a round one of the HUD's.
	cornerGui.DisplayOrder = if inMenu then UITheme.DisplayOrder.Menu + 1 else UITheme.DisplayOrder.Hud
	cornerWord.Visible = inMenu and not screen.touch
	if not cornerGui.Enabled then
		return
	end
	if inRound then
		cornerButton.AnchorPoint = Vector2.new(1, 0)
		cornerButton.Position = UDim2.new(
			1,
			-(LAYOUT.ScreenMargin + LAYOUT.PauseButtonSize + GAP),
			0,
			LAYOUT.ScreenMargin + LAYOUT.PauseButtonSize - BUTTON
		)
		return
	end
	local margin = require(script.Parent.MainMenuLayout).COLUMN_X * screen.width
	if margin >= BUTTON + 8 then
		cornerButton.AnchorPoint = Vector2.new(0.5, 0)
		cornerButton.Position = UDim2.new(
			1,
			-math.floor(math.min(margin / 2, LAYOUT.ScreenMargin + BUTTON / 2)),
			0,
			if screen.short then 8 else UITheme.Nameplate.Top
		)
	else
		-- Beside FADING, which is the shortest line on the page and has nothing to the right of it.
		cornerButton.AnchorPoint = Vector2.new(1, 0)
		cornerButton.Position = UDim2.new(1, -LAYOUT.ScreenMargin, 0.13, 24)
	end
	local how = scheme()
	cornerWord.Text = if how == "Gamepad" then "VIEW+▼" else Glyph.forAction("PlayerList", how)
end

--[[ Whether the round's corner may have the button: MainMenuController says so together with the pause button's. ]]
function PlayerListController:setButtonVisible(value: boolean)
	state.corner = value ~= false
	placeCorner()
end

--[[ And whether the main menu stands there to be used: not under a vote, HOLD ON or the results. ]]
function PlayerListController:setMenu(on: boolean)
	state.menu = on == true
	placeCorner()
end

-- ── building it ─────────────────────────────────────────────────────────────

local function build()
	gui = Instance.new("ScreenGui")
	gui.Name = "FL_PlayerList"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = UITheme.DisplayOrder.Settings
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")
	trove:add(gui)

	local layer = ScaleLayer.new(gui, "Scaled")
	chrome = Widgets.panel(layer, trove, "WHO IS HERE", function()
		PlayerListController:close()
	end, { whole = true })
	panel = chrome.frame

	countLabel = Widgets.label(panel, "Count", FONT.Heading, TEXT.Small, COLOR.TextSecondary)
	hintLabel = Widgets.label(panel, "Hint", FONT.Body, TEXT.Small, COLOR.TextDim)
	hintLabel.TextXAlignment = Enum.TextXAlignment.Right

	list = Widgets.scroller(panel, "List")
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	Widgets.list(list, GAP)
	Widgets.lineRoom(list)

	if isBouncer() then
		bouncer.build()
	end

	-- Under your own row, when it is the only one.
	local frame = Widgets.frame(list, "Alone", COLOR.Panel, 1)
	frame.LayoutOrder = 900
	frame.Visible = false
	local title = Widgets.label(frame, "Title", FONT.Heading, TEXT.Large, COLOR.TextPrimary)
	title.Position = UDim2.fromOffset(12, 14)
	title.Size = UDim2.new(1, -24, 0, 28)
	title.TextXAlignment = Enum.TextXAlignment.Center
	title.Text = "JUST YOU FOR NOW"
	local line = Widgets.label(frame, "Line", FONT.Body, TEXT.Body, COLOR.TextSecondary)
	line.Position = UDim2.fromOffset(12, 44)
	line.Size = UDim2.new(1, -24, 0, 24)
	line.TextXAlignment = Enum.TextXAlignment.Center
	line.Text = "The others show up here as they join, each with their card."
	alone = { frame = frame, title = title, line = line }

	local word
	away, word = actionButton(list, "Away", false)
	away.LayoutOrder = 901
	away.Visible = false
	word.Text = "INVITE FRIENDS"
	trove:connect(away.Activated, function()
		UiSound.play(AudioConfig.UI.MenuConfirm)
		callController("PlayController", "inviteFriends")
	end)

	-- ── the button ──────────────────────────────────────────────────────────
	cornerGui = Instance.new("ScreenGui")
	cornerGui.Name = "FL_PeopleButton"
	cornerGui.ResetOnSpawn = false
	cornerGui.IgnoreGuiInset = true
	cornerGui.DisplayOrder = UITheme.DisplayOrder.Hud
	cornerGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	cornerGui.Enabled = false
	cornerGui.Parent = player:WaitForChild("PlayerGui")
	trove:add(cornerGui)
	local corner = ScaleLayer.new(cornerGui, "Scaled")
	cornerButton = Widgets.button(corner, "People")
	cornerButton.Size = UDim2.fromOffset(BUTTON, BUTTON)
	Widgets.round(cornerButton)
	-- At the foot of what takes the finger, on one line with the pause button's.
	local plate = Widgets.frame(cornerButton, "Plate", COLOR.Panel, 0.25)
	plate.AnchorPoint = Vector2.new(0.5, 1)
	plate.Position = UDim2.fromScale(0.5, 1)
	plate.Size = UDim2.fromOffset(BUTTON_PLATE, BUTTON_PLATE)
	local edge = Widgets.edge(plate)
	drawPeople(plate)
	cornerWord = Widgets.label(cornerButton, "Key", FONT.Heading, TEXT.Small, COLOR.TextDim)
	cornerWord.Position = UDim2.fromScale(0, 1)
	cornerWord.Size = UDim2.new(1, 0, 0, 20)
	cornerWord.TextXAlignment = Enum.TextXAlignment.Center
	trove:connect(cornerButton.MouseEnter, function()
		edge.Color = COLOR.AccentBright
	end)
	trove:connect(cornerButton.MouseLeave, function()
		edge.Color = COLOR.Border
	end)
	trove:connect(cornerButton.Activated, function()
		PlayerListController:open()
	end)
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

function PlayerListController:init()
	if PlayerListConfig.Enabled then
		build()
	end
end

-- What the player has WHO IS HERE on: Tab, unless they have moved it. A button of the mouse is possible too.
local function myKeys(): { any }
	local input = Registry.find("InputController")
	for _, binding in if input then input:getBindings() else {} do
		if binding.action == "PlayerList" then
			return binding.keys
		end
	end
	return {}
end

local function keyOf(input: InputObject): any
	return if input.KeyCode ~= Enum.KeyCode.Unknown then input.KeyCode else input.UserInputType
end

local function isDown(key: any): boolean
	return if key.EnumType == Enum.KeyCode
		then UserInputService:IsKeyDown(key)
		else UserInputService:IsMouseButtonPressed(key)
end

--[[ The key goes down. It is heard in the menu as well, and over this panel, where every other verb is off: from Roblox
     itself, and once more from InputController, for a press that something else had marked as its own by then. The two
     are one press. ]]
local function onKey(key: any)
	local now = os.clock()
	if now - state.pressedAt < SAME_PRESS or UserInputService:GetFocusedTextBox() then
		return
	end
	state.pressedAt = now
	if state.open then
		PlayerListController:close()
		return
	end
	show(true)
	if state.open then
		state.held = key
		state.heldAt = now
	end
end

local function onKeyUp()
	state.held = nil
	if not state.open or not state.peek then
		return
	end
	--[[ A short press keeps it, unless something else has come up meanwhile that has the screen now. ]]
	if
		os.clock() - state.heldAt < PlayerListConfig.HoldFor and not (pauseIsOpen() or GuiService.MenuIsOpen)
	then
		keep()
		UiSound.play(AudioConfig.UI.MenuConfirm)
	else
		PlayerListController:close()
	end
end

function PlayerListController:start()
	if not PlayerListConfig.Enabled then
		return
	end
	local input = Registry.find("InputController")
	if input then
		trove:add(input:onBegan(input.Action.PlayerList):connect(function()
			for _, key in myKeys() do
				if isDown(key) then
					onKey(key)
					return
				end
			end
		end))
		trove:add(input.schemeChanged:connect(function()
			placeCorner()
			refresh()
		end))
	end
	trove:connect(UserInputService.InputBegan, function(began: InputObject, processed: boolean)
		local key = keyOf(began)
		if not processed and table.find(myKeys(), key) then
			onKey(key)
		end
	end)
	-- The release is taken from Roblox itself: InputController lets go of every key as a panel comes up.
	trove:connect(UserInputService.InputEnded, function(ended: InputObject)
		if state.held and keyOf(ended) == state.held then
			onKeyUp()
		end
	end)
	-- And ALT+TAB is a key that goes down here and comes up somewhere else.
	trove:connect(UserInputService.WindowFocusReleased, function()
		if state.peek then
			PlayerListController:close()
		end
	end)

	trove:add(WayBack.on(gui, function()
		if state.menuOf then
			closeMenu(true)
			UiSound.play(AudioConfig.UI.MenuBack)
		else
			PlayerListController:close()
		end
	end, function(): boolean
		return state.open and not state.peek
	end))

	--[[ Rows go with their people whether or not anybody is looking: a card for somebody who is not here any more has
	     no business staying. ]]
	trove:connect(Players.PlayerRemoving, function(other: Player)
		local row = rows[other]
		if row and state.open and steady() then
			-- They keep their place until the row that is open is shut, and can still be removed and banned if it is theirs.
			row.gone = true
			touchRow(other)
		else
			dropRow(other)
		end
		if state.open then
			drawHead()
			sortSoon()
		end
	end)

	--[[ The round comes to somebody who has the list open over the menu: the menu goes, and the list goes with it, as
	     RANKS does. Whoever opened it in the round keeps it. ]]
	trove:connect(Workspace:GetAttributeChangedSignal(GA.RoundState), function()
		if state.open and not state.peek and not state.suppressed and roundIsOn() then
			task.defer(function()
				if state.open and not menuIsOpen() then
					PlayerListController:close()
				end
			end)
		end
	end)

	trove:add(SafeArea.changed:connect(function()
		placeCorner()
		refresh()
	end))
	placeCorner()
end

function PlayerListController:destroy()
	self:close()
	watching:destroy()
	for other in table.clone(rows) do
		dropRow(other)
	end
	trove:destroy()
end

Registry.register("PlayerListController", PlayerListController)

return PlayerListController
