--!nonstrict
--[[
	PartyPage — the PARTY page of the PLAY panel, people first.

	It was a list of small print: a paragraph about what a party is, a code in a
	row, names in rows, INVITE as a gray word at the end of one. On a phone the
	paragraph was all of it that could be seen.

	From the top now: the party's round places with the code beside them, the
	three modes (PlayController's own row, which FIND shares), and everybody else
	on this server with a face and a button that says INVITE. START, or LEAVE
	PARTY, is the panel's own button at the foot, and READY stands beside it.

	── ROWS ARE KEPT, NOT REBUILT ──────────────────────────────────────────────
	The server describes the party again on every invite, answer and READY. A list
	thrown away and made anew each time takes the button a controller is standing
	on with it, and a controller with nothing selected cannot do anything at all.
	So a person's row stays theirs for as long as they are here, and is only
	written to.

	── REMOVE ASKS ONCE ────────────────────────────────────────────────────────
	The x on a face turns that place into REMOVE?, and a second press inside
	REMOVE_PATIENCE does it. On a phone a face is what a thumb lands on by
	mistake.

	Nothing here talks to the server by itself: PlayController hands in what a
	press does (Hooks), because it spaces the requests out.
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SocialService = game:GetService("SocialService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AudioConfig = require(Shared.Config.AudioConfig)
local GameConfig = require(Shared.Config.GameConfig)
local UITheme = require(Shared.Config.UITheme)

local GamepadFocus = require(script.Parent.GamepadFocus)
local PartyFace = require(script.Parent.PartyFace)
local ServiceTag = require(script.Parent.ServiceTag)
local UiSound = require(script.Parent.UiSound)
local Widgets = require(script.Parent.Widgets)

local COLOR = UITheme.Color
local FONT = UITheme.Font
local LAYOUT = UITheme.Layout
local PANEL = UITheme.Panel
local PARTY = UITheme.Party
local SHAPE = UITheme.Shape
local TEXT = UITheme.TextSize

local player = Players.LocalPlayer
local PLACES = GameConfig.MaxSurvivors

--[[ The strip at the top: faces to the left, the code to the right of them. In
     reference px, the smaller set for a phone, where a finger's height of modes and
     one of somebody to invite have to fit under it. ]]
local FACE = 72
local FACE_COMPACT = 58
local NAME_HEIGHT = 18
local FACE_GAP = 10
local CODE_LEAST = 150
local CODE_GAP = 14

local ROW_HEIGHT = 48
local INVITE_WIDTH = 116
local SMALL_BUTTON = 32

local REMOVE_PATIENCE = 3
-- How long INVITE FRIENDS waits for a code to put into the invitation.
local CODE_PATIENCE = 5

local PartyPage = {}
PartyPage.__index = PartyPage

export type Hooks = {
	-- What the server last said, as PlayController keeps it.
	party: () -> any,
	invite: (other: Player) -> (),
	remove: (other: Player) -> (),
	ready: (on: boolean) -> (),
	close: () -> (),
	-- Opens a party if there is none, for its code.
	open: () -> (),
	touch: () -> boolean,
	say: (text: string) -> (),
}

local function who(name: string): Player?
	local found = Players:FindFirstChild(name)
	return if found and found:IsA("Player") then found else nil
end

function PartyPage.new(panel: Frame, trove: any, hooks: Hooks)
	local self = setmetatable({
		hooks = hooks,
		trove = trove,
		rows = {} :: { [Player]: any },
		places = {} :: { any },
		asked = {} :: { [number]: number },
		removing = nil :: Player?,
		removeAt = 0,
		friends = false,
		shown = false,
		height = 0,
	}, PartyPage)

	local strip = Widgets.frame(panel, "People", COLOR.Panel, 1)
	strip.Visible = false
	self.strip = strip

	for index = 1, PLACES do
		--[[ The whole place is the button: a small x by itself would be far under a
		     thumb. Pressable only where there is somebody to remove. ]]
		local press = Widgets.button(strip, "Place" .. index)
		press.Selectable = false
		Widgets.round(press, SHAPE.Tile)
		local face = PartyFace.new(press, "Face", FACE)
		face.frame.AnchorPoint = Vector2.new(0.5, 0)
		face.frame.Position = UDim2.fromScale(0.5, 0)
		local name = Widgets.label(press, "Name", FONT.Heading, TEXT.Small, COLOR.TextSecondary)
		name.AnchorPoint = Vector2.new(0.5, 1)
		name.Position = UDim2.fromScale(0.5, 1)
		name.Size = UDim2.new(1, 2, 0, NAME_HEIGHT)
		name.TextXAlignment = Enum.TextXAlignment.Center
		name.TextTruncate = Enum.TextTruncate.AtEnd

		local cross = Widgets.frame(face.frame, "Remove", COLOR.PanelRaised, 0)
		cross.AnchorPoint = Vector2.new(0.5, 0.5)
		cross.Position = UDim2.fromScale(0.14, 0.14)
		cross.Size = UDim2.fromScale(0.34, 0.34)
		cross.ZIndex = 5
		Widgets.edge(cross, nil, COLOR.Border)
		for _, turn in { 45, -45 } do
			local bar = Widgets.frame(cross, "Bar", COLOR.TextPrimary, 0)
			bar.AnchorPoint = Vector2.new(0.5, 0.5)
			bar.Position = UDim2.fromScale(0.5, 0.5)
			bar.Size = UDim2.fromScale(0.52, 0.12)
			bar.Rotation = turn
			Widgets.round(bar)
		end

		local place = { press = press, face = face, name = name, cross = cross, who = nil :: Player? }
		self.places[index] = place
		trove:connect(press.Activated, function()
			self:_pressPlace(place)
		end)
	end

	-- ── the code ────────────────────────────────────────────────────────────
	local code = Widgets.frame(strip, "Code", COLOR.PanelRaised, PANEL.RaisedFill)
	Widgets.edge(code, SHAPE.Tile)
	self.code = code
	self.codeHead = Widgets.label(code, "Head", FONT.Body, TEXT.Small, COLOR.TextSecondary)
	self.codeText = Widgets.label(code, "Value", FONT.Display, 38, COLOR.AccentBright)
	self.codeFoot = Widgets.label(code, "Foot", FONT.Body, TEXT.Small, COLOR.TextSecondary)
	for _, label in { self.codeHead, self.codeText, self.codeFoot } do
		label.TextXAlignment = Enum.TextXAlignment.Center
		label.TextTruncate = Enum.TextTruncate.AtEnd
	end

	-- ── everybody else here ─────────────────────────────────────────────────
	local list = Widgets.scroller(panel, "Others")
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.Visible = false
	Widgets.list(list, LAYOUT.ElementGap)
	Widgets.lineRoom(list)
	self.list = list
	self.caption = Widgets.label(list, "Caption", FONT.Heading, TEXT.Small, COLOR.TextSecondary)
	self.caption.LayoutOrder = 0
	self.caption.Size = UDim2.new(1, -PANEL.ScrollBarWidth - 2, 0, 20)

	self.away = self:_button(list, "Away", "INVITE FRIENDS WHO ARE NOT HERE", COLOR.TextPrimary)
	self.away.LayoutOrder = 900
	trove:connect(self.away.Activated, function()
		UiSound.play(AudioConfig.UI.MenuConfirm)
		self:inviteAway()
	end)
	self.shut = self:_button(list, "Shut", "CLOSE THIS PARTY", COLOR.TextSecondary)
	self.shut.LayoutOrder = 901
	trove:connect(self.shut.Activated, function()
		UiSound.play(AudioConfig.UI.MenuBack)
		if self.shutting and os.clock() - self.shutting < REMOVE_PATIENCE then
			self.shutting = nil
			hooks.close()
			return
		end
		self.shutting = os.clock()
		self:refresh()
		task.delay(REMOVE_PATIENCE + 0.05, function()
			self:refresh()
		end)
	end)

	-- ── READY ───────────────────────────────────────────────────────────────
	local ready = Widgets.button(panel, "ReadyUp")
	ready.AnchorPoint = Vector2.new(0, 1)
	ready.BackgroundColor3 = COLOR.PanelRaised
	ready.BackgroundTransparency = PANEL.ActionFill
	ready.Visible = false
	self.readyEdge = Widgets.edge(ready, SHAPE.Row)
	self.readyLabel = Widgets.label(ready, "Label", FONT.Heading, TEXT.Large, COLOR.TextPrimary)
	self.readyLabel.Size = UDim2.fromScale(1, 1)
	self.readyLabel.TextXAlignment = Enum.TextXAlignment.Center
	self.ready = ready
	trove:connect(ready.Activated, function()
		local on = table.find(hooks.party().ready, player.Name) == nil
		UiSound.play(if on then AudioConfig.UI.MenuConfirm else AudioConfig.UI.MenuBack)
		hooks.ready(on)
	end)

	self:_askRoblox()
	return self
end

-- A wide button in the list with a word in the middle of it.
function PartyPage:_button(parent: Instance, name: string, text: string, color: Color3): TextButton
	local button = Widgets.button(parent, name)
	button.BackgroundColor3 = COLOR.PanelRaised
	button.BackgroundTransparency = PANEL.RaisedFill
	button.Visible = false
	local edge = Widgets.edge(button, SHAPE.Row)
	local label = Widgets.label(button, "Label", FONT.Heading, TEXT.Body, color)
	label.Size = UDim2.fromScale(1, 1)
	label.TextXAlignment = Enum.TextXAlignment.Center
	label.Text = text
	Widgets.outlineHover(self.trove, button, edge)
	return button
end

-- ── the places ──────────────────────────────────────────────────────────────

function PartyPage:_pressPlace(place: any)
	local party = self.hooks.party()
	local someone = place.who
	if not someone or someone == player or party.host ~= player.Name then
		return
	end
	if self.removing == someone and os.clock() < self.removeAt then
		self.removing = nil
		UiSound.play(AudioConfig.UI.MenuBack)
		self.hooks.remove(someone)
	else
		self.removing = someone
		self.removeAt = os.clock() + REMOVE_PATIENCE
		UiSound.play(AudioConfig.UI.MenuHover)
		task.delay(REMOVE_PATIENCE + 0.05, function()
			self:refresh()
		end)
	end
	self:refresh()
end

function PartyPage:_refreshPlaces(party: any)
	local with = { player }
	if party.inParty then
		for _, name in party.members do
			local found = who(name)
			if found and found ~= player then
				table.insert(with, found)
			end
		end
	end
	local hosting = party.inParty and party.host == player.Name
	for index, place in self.places do
		local someone = with[index]
		local fresh = someone ~= nil and place.who ~= someone
		place.who = someone
		local removable = hosting and someone ~= nil and someone ~= player
		place.cross.Visible = removable
		place.press.Active = removable
		if place.press.Selectable ~= removable then
			place.press.Selectable = removable
			if not removable and GuiService.SelectedObject == place.press then
				GamepadFocus.capture(self.landing)
			end
		end
		if someone then
			place.face:set(someone.UserId, someone.DisplayName)
			place.face:mark(
				party.inParty and someone.Name == party.host,
				table.find(party.ready, someone.Name) ~= nil
			)
			local asking = removable and self.removing == someone and os.clock() < self.removeAt
			place.name.Text = if asking
				then "REMOVE?"
				elseif someone == player then "YOU"
				else string.upper(someone.DisplayName)
			place.name.TextColor3 = if asking
				then COLOR.Accent
				elseif someone == player then COLOR.TextPrimary
				else COLOR.TextSecondary
			if fresh and someone ~= player and self.shown then
				place.face:arrive()
			end
		else
			place.face:clear(true)
			place.name.Text = ""
		end
	end
	return with
end

-- ── the list ────────────────────────────────────────────────────────────────

function PartyPage:_makeRow(other: Player): any
	local frame = Widgets.frame(self.list, "Person", COLOR.PanelRaised, PANEL.RaisedFill)
	Widgets.round(frame, SHAPE.Row)
	local face = PartyFace.new(frame, "Face", ROW_HEIGHT - 12)
	face.frame.AnchorPoint = Vector2.new(0, 0.5)
	face:set(other.UserId, other.DisplayName)

	local label = Widgets.label(frame, "Name", FONT.Heading, TEXT.Large, COLOR.TextPrimary)
	label.TextTruncate = Enum.TextTruncate.AtEnd
	label.Text = other.DisplayName

	local invite = Widgets.button(frame, "Invite")
	invite.AnchorPoint = Vector2.new(1, 0.5)
	invite.BackgroundColor3 = COLOR.Accent
	local edge = Widgets.edge(invite, SHAPE.Row, COLOR.Accent)
	local word = Widgets.label(invite, "Label", FONT.Heading, TEXT.Body, COLOR.Background)
	word.Size = UDim2.fromScale(1, 1)
	word.TextXAlignment = Enum.TextXAlignment.Center

	local chip = ServiceTag.chip(frame, UITheme.ServiceTag.HeightSmall)
	chip.frame.AnchorPoint = Vector2.new(0, 0.5)

	local row = {
		frame = frame,
		face = face,
		label = label,
		chip = chip,
		invite = invite,
		edge = edge,
		word = word,
		links = {},
	}
	-- Level in front of the name and title behind it, as every list in the game has them.
	local function wear()
		local tag = ServiceTag.read(other)
		chip.frame.Visible = tag ~= nil
		if tag then
			chip.set(tag.level)
		end
		local title = if tag then ServiceTag.titleText(tag, TEXT.Small, COLOR.TextSecondary) else ""
		label.RichText = title ~= ""
		label.Text = if title ~= ""
			then string.gsub(other.DisplayName, "[&<>]", { ["&"] = "&amp;", ["<"] = "&lt;", [">"] = "&gt;" })
				.. "  "
				.. title
			else other.DisplayName
		self:_sizeRow(row)
	end
	wear()
	-- Somebody still loading has their level in a moment, and a promotion can land here.
	table.insert(row.links, ServiceTag.watch(other, wear))
	local press = invite.Activated:Connect(function()
		if self:_isAsked(other) then
			return
		end
		UiSound.play(AudioConfig.UI.MenuConfirm)
		self.asked[other.UserId] = os.clock()
		self.hooks.invite(other)
		self:refresh()
	end)
	table.insert(row.links, function()
		press:Disconnect()
	end)
	return row
end

function PartyPage:_isAsked(other: Player): boolean
	if table.find(self.hooks.party().invited, other.Name) then
		self.asked[other.UserId] = nil
		return true
	end
	local at = self.asked[other.UserId]
	return at ~= nil and os.clock() - at < CODE_PATIENCE
end

-- A request that came to nothing: what was shown as asked is not.
function PartyPage:forgetAsked()
	table.clear(self.asked)
end

function PartyPage:_refreshRows(party: any)
	local here: { [Player]: boolean } = {}
	local order = 0
	local mayInvite = (not party.inParty or party.host == player.Name) and #party.members < PLACES
	for _, other in Players:GetPlayers() do
		if other ~= player and not (party.inParty and table.find(party.members, other.Name)) then
			here[other] = true
			order += 1
			local row = self.rows[other]
			if not row then
				row = self:_makeRow(other)
				self.rows[other] = row
			end
			row.frame.LayoutOrder = order
			local asked = self:_isAsked(other)
			row.word.Text = if asked then "INVITED" else "INVITE"
			row.word.TextColor3 = if asked then COLOR.TextSecondary else COLOR.Background
			row.invite.BackgroundTransparency = if asked then 1 else 0
			row.edge.Color = if asked then COLOR.Border else COLOR.Accent
			-- Only for who can: a button that is there to be refused is worse than none.
			row.invite.Visible = mayInvite or asked
		end
	end
	local lost = false
	for other, row in self.rows do
		if not here[other] then
			lost = lost or GuiService.SelectedObject == row.invite
			for _, drop in row.links do
				drop()
			end
			row.frame:Destroy()
			self.rows[other] = nil
		end
	end
	if lost then
		GamepadFocus.capture(self.landing)
	end
	self.caption.Text = if order > 0
		then "ALSO IN THIS SERVER"
		elseif #party.members > 1 then "EVERYBODY HERE IS WITH YOU"
		else "NOBODY ELSE IS HERE YET"
	self.away.Visible = self.friends and mayInvite
	local others = #party.members > 1 or #party.invited > 0
	self.shut.Visible = party.inParty and party.host == player.Name and others
	local word = self.shut:FindFirstChild("Label") :: TextLabel
	word.Text = if self.shutting and os.clock() - self.shutting < REMOVE_PATIENCE
		then "PRESS AGAIN TO CLOSE IT FOR EVERYBODY"
		else "CLOSE THIS PARTY"
	-- Nor may a controller be left on a button here that has just gone.
	local on = GuiService.SelectedObject
	if on and on:IsDescendantOf(self.list) and not (on :: GuiObject).Visible then
		GamepadFocus.capture(self.landing)
	end
end

-- ── drawing it ──────────────────────────────────────────────────────────────

function PartyPage:refresh()
	if not self.shown then
		return
	end
	local party = self.hooks.party()
	local with = self:_refreshPlaces(party)
	self:_refreshRows(party)

	self.codeText.Text = if party.code ~= "" then party.code else "— — —"
	self.codeText.TextColor3 = if party.code ~= "" then COLOR.AccentBright else COLOR.TextDim
	self.codeHead.Text = if party.inParty or party.code == "" then "YOUR CODE" else "THIS SERVER'S CODE"
	self.codeFoot.Text = if party.code ~= ""
		then "TELL IT TO A FRIEND"
		elseif party.inParty then "NO CODE RIGHT NOW"
		else "COMES WITH A PARTY"

	-- READY is a word to somebody else, so it is only there with somebody else.
	local company = party.inParty and #with > 1
	if self.ready.Visible ~= company then
		self.ready.Visible = company
		if not company and GuiService.SelectedObject == self.ready then
			GamepadFocus.capture(self.landing)
		end
	end
	local mine = table.find(party.ready, player.Name) ~= nil
	self.readyLabel.Text = if mine then "YOU'RE READY" else "READY UP"
	self.readyLabel.TextColor3 = if mine then PARTY.Ready else COLOR.TextPrimary
	self.readyEdge.Color = if mine then PARTY.Ready else COLOR.Border
end

-- "2 OF 3 READY", "" with nobody to be ready for.
function PartyPage:readyLine(): string
	local party = self.hooks.party()
	if not party.inParty or #party.members < 2 then
		return ""
	end
	return string.format("%d OF %d READY", #party.ready, #party.members)
end

function PartyPage:_sizeRow(row: any)
	local touch = self.hooks.touch()
	local height = if touch then PANEL.RowHeightTouch + 4 else ROW_HEIGHT
	local face = height - 12
	row.frame.Size = UDim2.new(1, -PANEL.ScrollBarWidth - 2, 0, height)
	row.face:resize(face)
	row.face.frame.Position = UDim2.new(0, 8, 0.5, 0)
	local chip = if row.chip.frame.Visible then row.chip.getWidth() + 8 else 0
	row.chip.frame.Position = UDim2.new(0, face + 18, 0.5, 0)
	row.label.Position = UDim2.fromOffset(face + 18 + chip, 0)
	row.label.Size = UDim2.new(1, -(face + 18 + chip) - INVITE_WIDTH - 16, 1, 0)
	row.invite.Position = UDim2.new(1, -2, 0.5, 0)
	row.invite.Size = UDim2.fromOffset(INVITE_WIDTH, if touch then PANEL.RowHeightTouch else SMALL_BUTTON)
end

--[[ Places everything and says how far down the strip goes, which is where
     PlayController puts the modes. `left` and `width` are the panel's detail column,
     `modes` how tall its row of modes is, `foot` the footer. ]]
function PartyPage:layout(
	left: number,
	width: number,
	top: number,
	modes: number,
	foot: number,
	panelHeight: number
): number
	local compact = panelHeight < 500
	local face = if compact then FACE_COMPACT else FACE
	-- A narrow window gives up size before the code gives up room.
	local each = math.min(face + FACE_GAP, (width - CODE_LEAST - CODE_GAP) / PLACES)
	face = math.max(math.floor(math.min(face, each - 6)), 30)
	local height = face + 2 + NAME_HEIGHT
	self.strip.Position = UDim2.fromOffset(left, top)
	self.strip.Size = UDim2.fromOffset(width, height)
	for index, place in self.places do
		place.press.Position = UDim2.fromOffset((index - 1) * each, 0)
		place.press.Size = UDim2.fromOffset(each, height)
		place.face:resize(face)
	end
	local codeLeft = each * PLACES + CODE_GAP
	self.code.Position = UDim2.fromOffset(codeLeft, 0)
	self.code.Size = UDim2.fromOffset(width - codeLeft, height)
	local line = TEXT.Small + 4
	self.codeHead.Position = UDim2.fromOffset(6, 5)
	self.codeHead.Size = UDim2.new(1, -12, 0, line)
	self.codeText.Position = UDim2.fromOffset(6, 5 + line)
	self.codeText.Size = UDim2.new(1, -12, 1, -(5 + line) * 2)
	self.codeText.TextSize = math.min(if compact then 32 else 38, math.floor((width - codeLeft - 12) / 3.7))
	self.codeFoot.Position = UDim2.new(0, 6, 1, -5 - line)
	self.codeFoot.Size = UDim2.new(1, -12, 0, line)

	local modesTop = top + height + (if compact then 6 else 12)
	local listTop = modesTop + modes + (if compact then 4 else 10)
	self.list.Position = UDim2.fromOffset(left, listTop)
	self.list.Size = UDim2.new(0, width, 1, -(listTop + foot + 8))
	local tall = if self.hooks.touch() then PANEL.RowHeightTouch else 36
	for _, button in { self.away, self.shut } do
		button.Size = UDim2.new(1, -PANEL.ScrollBarWidth - 2, 0, tall)
	end
	for _, row in self.rows do
		self:_sizeRow(row)
	end
	return modesTop
end

-- `landing` is where a controller goes when what it was on has gone.
function PartyPage:setShown(on: boolean, landing: GuiButton?)
	self.landing = landing or self.landing
	self.strip.Visible = on
	self.list.Visible = on
	if not on then
		self.ready.Visible = false
		self.removing = nil
		self.shutting = nil
	end
	if on and not self.shown then
		-- Drawn before it counts as shown: nobody arrives by the page being opened.
		self:_refreshPlaces(self.hooks.party())
	end
	self.shown = on
	self:refresh()
end

-- ── friends who are somewhere else ──────────────────────────────────────────

--[[ Whether Roblox lets this player send invitations at all: their age, their own
     settings, what they are playing on. Asked once, and never in Studio, which has
     no such window. ]]
function PartyPage:_askRoblox()
	if RunService:IsStudio() then
		return
	end
	task.spawn(function()
		local ok, can = pcall(SocialService.CanSendGameInviteAsync, SocialService, player)
		if ok and can == true then
			self.friends = true
			self:refresh()
		end
	end)
end

--[[ Roblox's own window, with the party's code in what it sends. Whoever says yes
     arrives with that code and is put into the party (LobbyService's onArrival).
     With no party yet one is opened first and its code waited for; with no code to
     be had the invitation still brings them to the game. `asItIs` opens none: for
     WHO IS HERE, which can be up in the middle of a round. ]]
function PartyPage:inviteAway(asItIs: boolean?)
	if self.inviting then
		return
	end
	self.inviting = true
	task.spawn(function()
		if not asItIs and not self.hooks.party().inParty then
			self.hooks.open()
		end
		local ends = os.clock() + (if asItIs then 0 else CODE_PATIENCE)
		while self.hooks.party().code == "" and os.clock() < ends do
			task.wait(0.1)
		end
		local code = self.hooks.party().code
		local ok = pcall(function()
			local options = Instance.new("ExperienceInviteOptions")
			if code ~= "" then
				options.LaunchData = code
			end
			SocialService:PromptGameInvite(player, options)
		end)
		if not ok then
			self.hooks.say("ROBLOX COULD NOT OPEN THE INVITE WINDOW.")
		end
		self.inviting = false
	end)
end

function PartyPage:destroy()
	for _, row in self.rows do
		for _, drop in row.links do
			drop()
		end
	end
	table.clear(self.rows)
end

return PartyPage
