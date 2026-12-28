--!nonstrict
--[[
	MenuParty — who you are playing with, on the main menu itself.

	A party used to be three presses deep and to show nowhere else. An invitation
	was one small line under PLAY. Two friends who had both opened the game stood
	in the same menu without seeing that the other was there.

	Three things, all drawn from what PlayController was last told (it is the one
	listener for PartyState, and hands it on through `show`):

	  THE ROW      as many round places as a party has, between the title and PLAY:
	               this player, whoever is with them, and a "+" in the rest. A press
	               on it opens the PARTY page. Beside it one button that says the
	               next thing there is to do: INVITE BEN, or READY.
	  THE CARD     an invitation, over the menu and over whatever panel is open.
	  THE NOTICE   the same place, a line and no buttons: whose party you are in now,
	               and what its host has picked for all of you.

	── WHERE THE CARD MAY BE ───────────────────────────────────────────────────
	Only while the menu is up (`setActive`, told by MainMenuController the way the
	cinema is), so never in a round, and never over a map vote, which has buttons
	of its own under it and a clock on them. An offer waits for the menu. The
	notice may stand over a vote, small and above its title: the vote opens on the
	very pick the notice is about.

	── A CONTROLLER ANSWERS IT WITH X AND Y ────────────────────────────────────
	Nothing in the menus uses those two, so the card can say them and take them
	wherever the player's highlight is. Moving the highlight onto JOIN instead
	would take it from somebody in the middle of a purchase, and the A they were
	about to press would join a party.

	── IT DECIDES NOTHING ──────────────────────────────────────────────────────
	As PlayController does not. Every press is a request, and the row changes when
	the server says that it has.

	Attached by MainMenuController's build, like UI/MenuTonight, and laid out from
	its layoutColumns.
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AudioConfig = require(Shared.Config.AudioConfig)
local GameConfig = require(Shared.Config.GameConfig)
local GameModeConfig = require(Shared.Config.GameModeConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Trove = require(Shared.Util.Trove)
local UITheme = require(Shared.Config.UITheme)

local FreeSpot = require(script.Parent.FreeSpot)
local GamepadFocus = require(script.Parent.GamepadFocus)
local Glyph = require(script.Parent.Glyph)
local LobbyClock = require(script.Parent.LobbyClock)
local PartyFace = require(script.Parent.PartyFace)
local SafeArea = require(script.Parent.SafeArea)
local ScaleLayer = require(script.Parent.ScaleLayer)
local TouchLayout = require(script.Parent.TouchLayout)
local UiMotion = require(script.Parent.UiMotion)
local UiSound = require(script.Parent.UiSound)
local Widgets = require(script.Parent.Widgets)

local COLOR = UITheme.Color
local FONT = UITheme.Font
local PARTY = UITheme.Party
local SHAPE = UITheme.Shape
local TEXT = UITheme.TextSize

local player = Players.LocalPlayer

local PLACES = GameConfig.MaxSurvivors

--[[ The row, in reference px. FACE is what a place is where there is room for it;
     FACE_LEAST is a phone's, between a title and a PLAY that both stay put. A name
     goes under a face from NAMES_FROM of room up. TAP is the project's thumb. ]]
local FACE = 62
local FACE_COMPACT = 44
local FACE_LEAST = 38
local FACE_GAP = 14
local FACE_GAP_COMPACT = 9
local NAME_HEIGHT = 18
local NAMES_FROM = 96
local TAP = UITheme.Panel.RowHeightTouch
local SIDE_GAP = 20
-- The button ends where PLAY does, unless that leaves it narrower than this.
local SIDE_LEAST = 190
local PILL_HEIGHT = 40
local PILL_HEIGHT_COMPACT = 44
local ROW_AIR = 6

-- The card. A button on it is 60 tall, which is 45 real pixels on a phone.
local CARD_WIDTH = 460
local CARD_PAD = 16
local CARD_FACE = 60
local CARD_BUTTON = 60
local CARD_TOP = 14
-- The same card on a phone: one line, because there is no page there with room for two.
local CARD_LOW = 72
local CARD_LOW_FACE = 48
local CARD_LOW_BUTTON = 104
-- A page that has just opened is asked again after this: it is laid out then, and has come to rest.
local SETTLES = 0.4
local NOTICE_HEIGHT = 58
-- Over a map vote, whose first words start 67 px down on a computer.
local NOTICE_HEIGHT_VOTE = 46
local NOTICE_TOP_VOTE = 8
local NOTICE_SECONDS = 5
-- How far above its place a card starts, and how long it takes to come down.
local DROP = 26
local DROP_TIME = 0.28

-- Seconds an answer may take before the card is offered again.
local ANSWER_PATIENCE = 4

local MenuParty = {}

local trove = Trove.new()

type Place = { face: PartyFace.Face, name: TextLabel, who: string }

-- The party as PlayController was last told it (see its onPartyState).
local party = {
	inParty = false,
	host = "",
	members = {} :: { string },
	ready = {} :: { string },
	invited = {} :: { string },
	mode = "",
	invitedBy = "",
	code = "",
}

local row: any = nil
local card: any = nil

local state = {
	-- The menu has the screen; and whether a map vote is over it.
	open = false,
	vote = false,
	active = false,
	root = true,
	lit = false,
	compact = false,
	-- The offer this player has just answered, until the server says it is gone.
	answered = "",
	answeredAt = -math.huge,
	offered = "",
	noticeUntil = 0,
	-- Whom INVITE was just pressed for, by UserId, until the server has it too.
	asked = {} :: { [number]: number },
	friends = {} :: { [number]: boolean },
	-- When this player last left a party of their own accord, on os.clock.
	leftAt = -math.huge,
	known = false,
}

-- ── helpers ─────────────────────────────────────────────────────────────────

local function callController(name: string, method: string, ...: any)
	local controller = Registry.find(name)
	if controller and typeof(controller[method]) == "function" then
		pcall(controller[method], controller, ...)
	end
end

local function who(name: string): Player?
	local found = Players:FindFirstChild(name)
	return if found and found:IsA("Player") then found else nil
end

local function shown(name: string): string
	local found = who(name)
	return string.upper(if found then found.DisplayName else name)
end

local function onPad(): boolean
	local input = Registry.find("InputController")
	if not input or typeof(input.getScheme) ~= "function" then
		return false
	end
	local ok, scheme = pcall(input.getScheme, input)
	return ok and scheme == "Gamepad"
end

--[[ This player first, wherever they stand in it, then the others in the order they
     came. Nobody whose Player has gone: the server says so a moment later. ]]
local function people(): { Player }
	local list = { player }
	if party.inParty then
		for _, name in party.members do
			local found = who(name)
			if found and found ~= player then
				table.insert(list, found)
			end
		end
	end
	return list
end

-- Everybody else on this server who is not in the party.
local function others(): { Player }
	local list = {}
	for _, other in Players:GetPlayers() do
		if other ~= player and not (party.inParty and table.find(party.members, other.Name)) then
			table.insert(list, other)
		end
	end
	return list
end

--[[ Whom the button beside the row would invite: a Roblox friend who is here, or
     the only other person who is. With several strangers about there is no telling
     whom, and the button opens the page instead. ]]
local function likely(): Player?
	local here = others()
	for _, other in here do
		if state.friends[other.UserId] then
			return other
		end
	end
	return if #here == 1 then here[1] else nil
end

local function isInvited(other: Player): boolean
	if table.find(party.invited, other.Name) then
		return true
	end
	local at = state.asked[other.UserId]
	return at ~= nil and os.clock() - at < ANSWER_PATIENCE
end

-- ── the row ─────────────────────────────────────────────────────────────────

-- What the button beside the row says and does: the one next thing.
local function sideAction(): (string, string, Player?)
	local with = people()
	if #with > 1 then
		local mine = table.find(party.ready, player.Name) ~= nil
		return "Ready", if mine then "YOU'RE READY" else "READY UP", nil
	end
	local one = likely()
	if one and party.invitedBy == one.Name and state.answered ~= one.Name then
		return "Join", "JOIN " .. string.upper(one.DisplayName), one
	end
	if one then
		if isInvited(one) then
			return "Asked", "INVITED", one
		end
		return "Invite", "INVITE " .. string.upper(one.DisplayName), one
	end
	if #others() > 0 then
		return "Page", "INVITE SOMEBODY", nil
	end
	return "None", "", nil
end

local function sideLine(): string
	local with = people()
	if #with > 1 then
		return string.format("%d OF %d READY", #party.ready, #with)
	end
	return "PLAY WITH FRIENDS"
end

local function refreshRow()
	if not row then
		return
	end
	local with = people()
	for index, place in row.places :: { Place } do
		local someone = with[index]
		if someone then
			local fresh = place.who ~= someone.Name
			place.who = someone.Name
			place.face:set(someone.UserId, someone.DisplayName)
			place.face:mark(
				party.inParty and #with > 1 and someone.Name == party.host,
				table.find(party.ready, someone.Name) ~= nil
			)
			place.name.Text = if someone == player then "YOU" else string.upper(someone.DisplayName)
			place.name.TextColor3 = if someone == player then COLOR.TextPrimary else COLOR.TextSecondary
			if fresh and someone ~= player and state.known then
				place.face:arrive()
			end
		else
			place.who = ""
			place.face:clear()
			place.name.Text = ""
		end
	end

	local act, words = sideAction()
	row.act = act
	local pill = row.pill :: TextButton
	pill.Visible = act ~= "None"
	-- A controller on a button that has just gone would have nothing under its stick.
	if act == "None" and GuiService.SelectedObject == pill then
		GamepadFocus.capture(row.press)
	end
	row.pillLabel.Text = words
	local ready = act == "Ready" and table.find(party.ready, player.Name) ~= nil
	row.pillEdge.Color = if ready then PARTY.Ready elseif act == "Asked" then COLOR.Border else COLOR.Accent
	row.pillLabel.TextColor3 = if ready
		then PARTY.Ready
		elseif act == "Asked" then COLOR.TextSecondary
		else COLOR.AccentBright
	row.line.Text = sideLine()
	-- On a phone there is one line of room beside the row, and the button has it.
	row.line.Visible = not (state.compact and pill.Visible)
end

local function refreshShown()
	if row then
		row.frame.Visible = state.root and state.lit
	end
end

local function openPage()
	UiSound.play(AudioConfig.UI.MenuConfirm)
	callController("PlayController", "openAt", "Create")
end

local function buildRow(layer: Frame, play: GuiButton?)
	local frame = Widgets.frame(layer, "Party", COLOR.Background, 1)
	frame.Visible = false

	--[[ One button under all the places rather than one each: they all lead to the
	     same page, and on a phone four of them side by side would be four thin
	     targets. ]]
	local press = Widgets.button(frame, "Places")
	Widgets.round(press, SHAPE.Tile)
	-- Over the faces and the names, which are not part of it: a finger is given to what is on top.
	press.ZIndex = 2

	local places: { Place } = {}
	for index = 1, PLACES do
		local face = PartyFace.new(frame, "Place" .. index, FACE)
		local name = Widgets.label(frame, "Name" .. index, FONT.Body, TEXT.Small, COLOR.TextSecondary)
		name.AnchorPoint = Vector2.new(0.5, 0)
		name.TextXAlignment = Enum.TextXAlignment.Center
		name.TextTruncate = Enum.TextTruncate.AtEnd
		table.insert(places, { face = face, name = name, who = "" })
	end

	-- What is seen is the plate in it: a finger gets more height than there is to draw.
	local pill = Widgets.button(frame, "Next")
	Widgets.round(pill)
	local pillPlate = Widgets.frame(pill, "Plate", COLOR.Background, 0.35)
	pillPlate.AnchorPoint = Vector2.new(0, 0.5)
	pillPlate.Position = UDim2.fromScale(0, 0.5)
	local pillEdge = Widgets.edge(pillPlate, nil, COLOR.Accent)
	local pillLabel = Widgets.label(pill, "Label", FONT.Heading, TEXT.Large, COLOR.AccentBright)
	pillLabel.Position = UDim2.fromOffset(14, 0)
	pillLabel.Size = UDim2.new(1, -28, 1, 0)
	pillLabel.TextXAlignment = Enum.TextXAlignment.Center
	pillLabel.TextTruncate = Enum.TextTruncate.AtEnd

	local line = Widgets.label(frame, "Line", FONT.Body, TEXT.Small, COLOR.TextSecondary)
	line.TextTruncate = Enum.TextTruncate.AtEnd

	row = {
		frame = frame,
		press = press,
		places = places,
		pill = pill,
		pillPlate = pillPlate,
		pillEdge = pillEdge,
		pillLabel = pillLabel,
		line = line,
		act = "None",
	}

	local function light(on: boolean)
		for _, place in places do
			place.face:glow(on)
		end
	end
	trove:connect(press.MouseEnter, function()
		light(true)
		UiSound.play(AudioConfig.UI.MenuHover)
	end)
	trove:connect(press.MouseLeave, function()
		light(false)
	end)
	trove:connect(press.SelectionGained, function()
		light(true)
	end)
	trove:connect(press.SelectionLost, function()
		light(false)
	end)
	trove:connect(press.Activated, openPage)

	trove:connect(pill.MouseEnter, function()
		pillPlate.BackgroundTransparency = 0.1
	end)
	trove:connect(pill.MouseLeave, function()
		pillPlate.BackgroundTransparency = 0.35
	end)
	trove:connect(pill.Activated, function()
		local act, _, one = sideAction()
		if act == "Ready" then
			local ready = table.find(party.ready, player.Name) == nil
			UiSound.play(if ready then AudioConfig.UI.MenuConfirm else AudioConfig.UI.MenuBack)
			Remotes.Event.PartyReady:FireServer(ready)
		elseif act == "Invite" and one then
			UiSound.play(AudioConfig.UI.MenuConfirm)
			state.asked[one.UserId] = os.clock()
			callController("PlayController", "invite", one)
			refreshRow()
			-- Not asked after all, if the server never took it.
			task.delay(ANSWER_PATIENCE + 0.1, refreshRow)
		elseif act == "Join" then
			MenuParty:answer(true)
		elseif act == "Page" then
			openPage()
		end
	end)

	--[[ The row is over PLAY and there is nothing over it, so a stick finds it from
	     PLAY and comes back down to PLAY from either half. ]]
	if play then
		play.NextSelectionUp = press
		press.NextSelectionDown = play
		pill.NextSelectionDown = play
	end
	press.NextSelectionRight = pill
	pill.NextSelectionLeft = press
end

--[[ `top` is the line under the title and `bottom` PLAY's upper edge, both in
     reference px, and neither moves for this. `play` is how wide PLAY is, and
     `width` what there is before the poster on the right. ]]
function MenuParty:layout(
	left: number,
	play: number,
	width: number,
	top: number,
	bottom: number,
	compact: boolean
)
	if not row then
		return
	end
	state.compact = compact
	local room = bottom - top - ROW_AIR * 2
	local named = room >= NAMES_FROM
	local under = if named then NAME_HEIGHT + 2 else 0
	local size = math.floor(math.clamp(room - under, FACE_LEAST, if compact then FACE_COMPACT else FACE))
	local gap = if compact then FACE_GAP_COMPACT else FACE_GAP
	-- Sitting closer to PLAY than to the title: it is about pressing PLAY.
	local height = size + under
	local y = top + ROW_AIR + math.max(room - height, 0) * (if compact then 0.5 else 0.62)
	row.frame.Position = UDim2.fromOffset(left, y)
	row.frame.Size = UDim2.fromOffset(width, height)

	local across = PLACES * size + (PLACES - 1) * gap
	for index, place in row.places :: { Place } do
		local x = (index - 1) * (size + gap)
		place.face:resize(size)
		place.face.frame.AnchorPoint = Vector2.new(0.5, 0.5)
		place.face.frame.Position = UDim2.fromOffset(x + size / 2, size / 2)
		place.name.Visible = named
		place.name.Position = UDim2.fromOffset(x + size / 2, size + 2)
		place.name.Size = UDim2.fromOffset(size + gap - 4, NAME_HEIGHT)
	end
	local tall = math.max(height + 4, if UserInputService.TouchEnabled then TAP else 0)
	row.press.Position = UDim2.fromOffset(-4, (height - tall) / 2)
	row.press.Size = UDim2.fromOffset(across + 8, tall)

	local x = across + SIDE_GAP
	local side = math.max(math.min(width - x, math.max(play - x, SIDE_LEAST)), 0)
	local pillTall = if compact then math.min(PILL_HEIGHT_COMPACT, size) else PILL_HEIGHT
	local pressed = if UserInputService.TouchEnabled then TAP else pillTall
	local lineTall = TEXT.Small + 4
	if compact then
		row.pill.Position = UDim2.fromOffset(x, (height - pressed) / 2)
		row.line.Position = UDim2.fromOffset(x, 0)
		row.line.Size = UDim2.fromOffset(side, height)
	else
		local block = pillTall + 4 + lineTall
		local at = (size - block) / 2
		row.pill.Position = UDim2.fromOffset(x, at + (pillTall - pressed) / 2)
		row.line.Position = UDim2.fromOffset(x + 2, at + pillTall + 4)
		row.line.Size = UDim2.fromOffset(side, lineTall)
	end
	row.pill.Size = UDim2.fromOffset(side, pressed)
	row.pillPlate.Size = UDim2.new(1, 0, 0, pillTall)
	refreshRow()
	self:_place()
end

--[[ For UI/TourController: the row, and the button on it a controller goes to. And whether an
     invitation is waiting for an answer, which goes before anything it has to say. ]]
function MenuParty:spot(): ({ GuiObject }, GuiButton?)
	if not row then
		return {}, nil
	end
	return { row.press, row.pill, row.places[1].name }, row.press
end

function MenuParty:isAsking(): boolean
	return card ~= nil and card.gui.Enabled and card.frame.Visible
end

-- Which page the menu is on. The mode cards have the row's place.
function MenuParty:setPage(root: boolean)
	state.root = root
	refreshShown()
end

--[[ Every frame the menu draws. While the room's lights are coming on the row waits
     for them; after that it is simply there. ]]
function MenuParty:step(level: number, playing: boolean)
	local lit = not playing or level > 0.6
	if lit ~= state.lit then
		state.lit = lit
		refreshShown()
	end
	self:_place()
end

-- ── the card ────────────────────────────────────────────────────────────────

local function respond(accept: boolean)
	local offer = party.invitedBy
	if offer == "" or state.answered == offer then
		return
	end
	state.answered = offer
	state.answeredAt = os.clock()
	UiSound.play(if accept then AudioConfig.UI.MenuConfirm else AudioConfig.UI.MenuBack)
	Remotes.Event.PartyRespond:FireServer(accept)
	MenuParty:_refreshCard()
	task.delay(ANSWER_PATIENCE, function()
		-- Never heard of: a lost message must not lose the invitation.
		if state.answered == offer and os.clock() - state.answeredAt >= ANSWER_PATIENCE - 0.1 then
			state.answered = ""
			MenuParty:_refreshCard()
		end
	end)
end

-- The row's own way to say it, for JOIN BEN.
function MenuParty:answer(accept: boolean)
	respond(accept)
	refreshRow()
end

local function plate(parent: Instance, name: string, height: number): Frame
	local frame = Widgets.frame(parent, name, COLOR.Panel, 0)
	frame.AnchorPoint = Vector2.new(0.5, 0)
	frame.Position = UDim2.new(0.5, 0, 0, CARD_TOP)
	frame.Size = UDim2.fromOffset(CARD_WIDTH, height)
	frame.Visible = false
	Widgets.edge(frame, SHAPE.Card, COLOR.Accent)
	return frame
end

local function buildCard()
	local gui = Instance.new("ScreenGui")
	gui.Name = "FL_PartyInvite"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	--[[ Over the shop and the rest, beside the lobby's clock, which it stands clear
	     of (_place). Under PAUSE, like everything a player may want out of. ]]
	gui.DisplayOrder = UITheme.DisplayOrder.LobbyClock
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")
	trove:add(gui)
	local layer = ScaleLayer.new(gui, "Scaled")

	local height = CARD_PAD * 2 + CARD_FACE + 14 + CARD_BUTTON
	local frame = plate(layer, "Card", height)
	-- What is under the card is not to be pressed through it.
	frame.Active = true
	local face = PartyFace.new(frame, "Face", CARD_FACE)
	face.frame.Position = UDim2.fromOffset(CARD_PAD, CARD_PAD)

	local textLeft = CARD_PAD + CARD_FACE + 16
	local name = Widgets.label(frame, "Name", FONT.Heading, TEXT.Heading, COLOR.TextPrimary)
	name.Position = UDim2.fromOffset(textLeft, CARD_PAD + 2)
	name.Size = UDim2.new(1, -textLeft - CARD_PAD, 0, 32)
	name.TextTruncate = Enum.TextTruncate.AtEnd
	local words = Widgets.label(frame, "Words", FONT.Heading, TEXT.Large - 2, COLOR.AccentBright)
	words.Position = UDim2.fromOffset(textLeft, CARD_PAD + 36)
	words.Size = UDim2.new(1, -textLeft - CARD_PAD, 0, 22)
	words.Text = "WANTS YOU IN THEIR PARTY"

	local function answerButton(id: string, text: string, at: number, main: boolean): (TextButton, any)
		local button = Widgets.button(frame, id)
		-- X and Y have them: a stick must not wander in here from a panel.
		button.Selectable = false
		button.Position = UDim2.new(at, if at == 0 then CARD_PAD else 5, 1, -CARD_PAD - CARD_BUTTON)
		button.Size = UDim2.new(0.5, -CARD_PAD - 5, 0, CARD_BUTTON)
		button.BackgroundColor3 = if main then COLOR.Accent else COLOR.PanelRaised
		button.BackgroundTransparency = 0
		local edge = Widgets.edge(button, SHAPE.Row, if main then COLOR.AccentBright else COLOR.Border)
		local label = Widgets.label(
			button,
			"Label",
			FONT.Heading,
			TEXT.Large,
			if main then COLOR.Background else COLOR.TextPrimary
		)
		label.Size = UDim2.fromScale(1, 1)
		label.TextXAlignment = Enum.TextXAlignment.Center
		label.Text = text
		local sign = Widgets.keySign(button, "Key")
		sign.box.AnchorPoint = Vector2.new(0, 0.5)
		sign.box.Position = UDim2.new(0, 14, 0.5, 0)
		sign.box.BackgroundTransparency = 0
		sign.box.Visible = false
		if not main then
			Widgets.outlineHover(trove, button, edge)
		else
			trove:connect(button.MouseEnter, function()
				button.BackgroundColor3 = COLOR.AccentBright
			end)
			trove:connect(button.MouseLeave, function()
				button.BackgroundColor3 = COLOR.Accent
			end)
		end
		return button, sign
	end
	local join, joinKey = answerButton("Join", "JOIN", 0, true)
	local no, noKey = answerButton("NotNow", "NOT NOW", 0.5, false)
	trove:connect(join.Activated, function()
		respond(true)
	end)
	trove:connect(no.Activated, function()
		respond(false)
	end)

	local notice = plate(layer, "Notice", NOTICE_HEIGHT)
	local noticeFace = PartyFace.new(notice, "Face", NOTICE_HEIGHT - 16)
	noticeFace.frame.Position = UDim2.fromOffset(10, 8)
	local noticeWords = Widgets.label(notice, "Words", FONT.Heading, TEXT.Large - 2, COLOR.TextPrimary)
	noticeWords.TextWrapped = true

	card = {
		gui = gui,
		frame = frame,
		height = height,
		face = face,
		name = name,
		words = words,
		join = join,
		no = no,
		x = 0,
		falls = {},
		spotFor = "",
		spotAt = 0,
		keys = {
			{ sign = joinKey, code = Enum.KeyCode.ButtonX },
			{ sign = noKey, code = Enum.KeyCode.ButtonY },
		},
		notice = notice,
		noticeFace = noticeFace,
		noticeWords = noticeWords,
		top = CARD_TOP,
	}

	trove:connect(UserInputService.InputBegan, function(input: InputObject)
		if not card.frame.Visible or not gui.Enabled or UserInputService:GetFocusedTextBox() then
			return
		end
		if input.KeyCode == Enum.KeyCode.ButtonX then
			respond(true)
		elseif input.KeyCode == Enum.KeyCode.ButtonY then
			respond(false)
		end
	end)
end

-- One line on a phone, and two on everything larger.
local function shapeCard(low: boolean)
	if card.low == low then
		return
	end
	card.low = low
	local face = if low then CARD_LOW_FACE else CARD_FACE
	local pad = if low then (CARD_LOW - CARD_LOW_FACE) / 2 else CARD_PAD
	card.height = if low then CARD_LOW else CARD_PAD * 2 + CARD_FACE + 14 + CARD_BUTTON
	card.face:resize(face)
	card.face.frame.Position = UDim2.fromOffset(pad, pad)
	local left = pad + face + (if low then 10 else 16)
	local right = if low then CARD_LOW_BUTTON * 2 + 8 * 3 else CARD_PAD
	card.name.TextSize = if low then TEXT.Large else TEXT.Heading
	card.name.Position = UDim2.fromOffset(left, if low then 12 else CARD_PAD + 2)
	card.name.Size = UDim2.new(1, -left - right, 0, if low then 26 else 32)
	card.words.TextSize = if low then TEXT.Small else TEXT.Large - 2
	card.words.Position = UDim2.fromOffset(left, if low then 38 else CARD_PAD + 36)
	card.words.Size = UDim2.new(1, -left - right, 0, if low then 20 else 22)
	for index, button in { card.join, card.no } do
		if low then
			button.Position = UDim2.new(1, -(CARD_LOW_BUTTON + 8) * (3 - index), 0, 8)
			button.Size = UDim2.fromOffset(CARD_LOW_BUTTON, CARD_LOW - 16)
		else
			button.Position =
				UDim2.new((index - 1) / 2, if index == 1 then CARD_PAD else 5, 1, -CARD_PAD - CARD_BUTTON)
			button.Size = UDim2.new(0.5, -CARD_PAD - 5, 0, CARD_BUTTON)
		end
	end
end

--[[ Where the card hangs: at the top in the middle, or under the lobby's clock while
     that is there. And no wider than the screen it is on. On a phone it goes where it
     takes the least away from the page that is open (UI/FreeSpot), and never the way out. ]]
function MenuParty:_place()
	if not card or not card.gui.Enabled then
		return
	end
	local top = CARD_TOP
	if state.vote then
		top = NOTICE_TOP_VOTE
	elseif LobbyClock.isShown() then
		local clock = LobbyClock.getRect()
		top = clock.top + clock.height + 10
	end
	local layer = card.frame.Parent :: Frame
	local factor = ScaleLayer.getFactor()
	local width = if factor > 0 then math.min(CARD_WIDTH, layer.AbsoluteSize.X / factor - 24) else CARD_WIDTH
	if width <= 0 then
		width = CARD_WIDTH
	end
	local tall = if state.vote then NOTICE_HEIGHT_VOTE else NOTICE_HEIGHT
	local screen, x = TouchLayout.now(), 0
	local aside = UITheme.Panel.StepAside and screen.touch and screen.short
	shapeCard(aside)
	if aside and not state.vote then
		local both = if not card.frame.Visible
			then tall
			else card.height + (if card.notice.Visible then 10 + tall else 0)
		local now = os.clock()
		local key = string.format("%s %d %d %d", FreeSpot.page(card.gui), top, width, both)
		if card.spotFor ~= key then
			card.spotFor, card.spotAt = key, now + SETTLES
			card.spotX, card.spotTop = FreeSpot.find(card.gui, width, both, top)
		elseif card.spotAt > 0 and now >= card.spotAt then
			card.spotAt = 0
			card.spotX, card.spotTop = FreeSpot.find(card.gui, width, both, top)
		end
		x, top = card.spotX - math.floor(SafeArea.usable(card.gui) / 2 + 0.5), card.spotTop
	end
	if
		card.top ~= top
		or card.width ~= width
		or card.tall ~= tall
		or card.x ~= x
		or card.shaped ~= card.low
		or card.noticeUnder ~= card.frame.Visible
	then
		card.tall, card.x, card.shaped = tall, x, card.low
		card.noticeFace:resize(tall - 16)
		card.top, card.width, card.noticeUnder = top, width, card.frame.Visible
		-- A page that opens while it is still coming down: the way down led to the old place, and ended there.
		for _, fall in card.falls do
			fall:Cancel()
		end
		card.frame.Position = UDim2.new(0.5, x, 0, top)
		card.frame.Size = UDim2.fromOffset(width, card.height)
		card.notice.Position =
			UDim2.new(0.5, x, 0, top + (if card.frame.Visible then card.height + 10 else 0))
		card.notice.Size = UDim2.fromOffset(width, tall)
	end
end

-- Down into its place, or simply there with motion turned down.
local function drop(frame: Frame, y: number)
	if UiMotion.isReduced() then
		frame.Position = UDim2.new(0.5, card.x, 0, y)
		return
	end
	frame.Position = UDim2.new(0.5, card.x, 0, y - DROP)
	local fall = TweenService:Create(
		frame,
		TweenInfo.new(DROP_TIME, Enum.EasingStyle.Quart, Enum.EasingDirection.Out),
		{ Position = UDim2.new(0.5, card.x, 0, y) }
	)
	card.falls[frame] = fall
	fall:Play()
end

function MenuParty:_refreshCard()
	if not card then
		return
	end
	local offer = party.invitedBy
	local up = state.active and offer ~= "" and state.answered ~= offer
	card.gui.Enabled = up or (state.open and os.clock() < state.noticeUntil)
	if up then
		local host = who(offer)
		card.face:set(if host then host.UserId else 0, if host then host.DisplayName else offer)
		card.name.Text = shown(offer)
		local pad = onPad()
		for _, key in card.keys do
			key.sign.box.Visible = pad
			if pad then
				key.sign.say(Glyph.forKeys({ key.code }, "Gamepad"))
			end
		end
	end
	local arrived = up and state.offered ~= offer
	state.offered = if up then offer else ""
	card.frame.Visible = up
	if arrived then
		-- Looked for anew: the page is the one the last card came to, and what is on it need not be.
		card.spotFor = ""
	end
	self:_place()
	if arrived then
		UiSound.play(AudioConfig.UI.Callout)
		drop(card.frame, card.top)
	end
end

--[[ A line at the top of the menu for a few seconds. `about` is whose face stands
     beside it, by username, "" for nobody's. Kept back while a round has the screen:
     a line about the menu is of no use there. ]]
function MenuParty:notice(text: string, about: string?)
	if not card or not state.open then
		return
	end
	local someone = who(about or "")
	card.noticeFace.frame.Visible = someone ~= nil
	if someone then
		card.noticeFace:set(someone.UserId, someone.DisplayName)
	end
	local left = if someone then NOTICE_HEIGHT + 4 else 18
	card.noticeWords.Position = UDim2.fromOffset(left, 0)
	card.noticeWords.Size = UDim2.new(1, -left - 14, 1, 0)
	card.noticeWords.Text = text
	local ends = os.clock() + NOTICE_SECONDS
	state.noticeUntil = ends
	task.delay(NOTICE_SECONDS, function()
		-- Not one that has come since. And by a clock of its own: the menu is not
		-- stepped under a vote.
		if card and state.noticeUntil == ends then
			state.noticeUntil = 0
			card.notice.Visible = false
			self:_refreshCard()
		end
	end)
	card.notice.Visible = true
	card.gui.Enabled = true
	card.noticeUnder = nil
	if not card.frame.Visible then
		card.spotFor = ""
	end
	self:_place()
	drop(card.notice, card.top + (if card.frame.Visible then card.height + 10 else 0))
end

--[[ Whether the menu is up, and whether a map vote is over it, told by
     MainMenuController's refreshVisibility. ]]
function MenuParty:setActive(on: boolean, vote: boolean)
	if state.open == on and state.vote == vote then
		return
	end
	state.open, state.vote = on, vote
	state.active = on and not vote
	if not on then
		state.noticeUntil = 0
		if card then
			card.notice.Visible = false
		end
	end
	self:_refreshCard()
end

-- ── what the server said ────────────────────────────────────────────────────

-- PlayController's word that LEAVE PARTY, or CLOSE THIS PARTY, has been pressed here.
function MenuParty:leaving()
	state.leftAt = os.clock()
end

--[[ The party as it is now, from PlayController. Whoever has just come or gone is
     heard: this is the only place that says so to somebody looking at the menu. ]]
function MenuParty:show(now: any)
	local before = party
	party = table.clone(now)
	if party.invitedBy ~= state.answered then
		state.answered = ""
	end
	for name in state.asked do
		local other = Players:GetPlayerByUserId(name)
		if not other or table.find(party.invited, other.Name) then
			state.asked[name] = nil
		end
	end
	refreshRow()
	self:_refreshCard()

	if state.known then
		if party.inParty and not before.inParty and party.host ~= player.Name then
			self:notice(string.format("YOU ARE IN %s'S PARTY.", shown(party.host)), party.host)
			UiSound.play(AudioConfig.UI.Callout)
		elseif before.inParty and not party.inParty and #before.members > 1 then
			-- Not to somebody who has just pressed LEAVE PARTY themselves.
			if os.clock() - state.leftAt > ANSWER_PATIENCE then
				self:notice("THE PARTY IS CLOSED.")
				UiSound.play(AudioConfig.UI.MenuBack)
			end
		elseif party.inParty and before.inParty then
			for _, name in party.members do
				if not table.find(before.members, name) then
					self:notice(string.format("%s IS IN.", shown(name)), name)
					UiSound.play(AudioConfig.UI.Callout)
				end
			end
			if #party.members < #before.members then
				UiSound.play(AudioConfig.UI.MenuBack)
			end
		end
	end
	state.known = true
end

function MenuParty:attach(layer: Frame, play: GuiButton?)
	if row then
		return
	end
	buildRow(layer, play)
	buildCard()
	GamepadFocus.style(row.press)

	--[[ Friends first (`likely`). Asked once for each person, and a question Roblox
	     does not answer leaves them somebody like any other. ]]
	local function meet(other: Player)
		if other == player or other.UserId <= 0 then
			refreshRow()
			return
		end
		refreshRow()
		task.spawn(function()
			local ok, friend = pcall(player.IsFriendsWithAsync, player, other.UserId)
			if ok and friend == true then
				state.friends[other.UserId] = true
				refreshRow()
			end
		end)
	end
	trove:connect(Players.PlayerAdded, meet)
	for _, other in Players:GetPlayers() do
		meet(other)
	end
	-- Still in Players while this fires.
	trove:connect(Players.PlayerRemoving, function(other: Player)
		state.friends[other.UserId] = nil
		state.asked[other.UserId] = nil
		task.defer(refreshRow)
	end)

	trove:connect(Remotes.Event.PartyPicked.OnClientEvent, function(payload: any)
		if typeof(payload) ~= "table" then
			return
		end
		UiSound.play(AudioConfig.UI.Callout)
		self:notice(
			string.format(
				"%s PICKED %s FOR YOUR PARTY.",
				string.upper(tostring(payload.host or "")),
				GameModeConfig.modeTitle(tostring(payload.mode or ""), true)
			),
			party.host
		)
	end)
	refreshRow()
end

function MenuParty:destroy()
	trove:destroy()
	row, card = nil, nil
end

Registry.register("MenuParty", MenuParty)

return MenuParty
