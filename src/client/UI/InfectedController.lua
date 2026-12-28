--!nonstrict
--[[
	InfectedController — the Versus class picker.

	In Versus half the server plays the special infected. The server side of that
	is complete: VersusService puts those players in a ghost, offers them the
	kinds nobody else is currently using, and waits for one to be chosen. Nothing
	on the client ever answered, so the infected half spent the whole fifteen
	minutes as an invisible hovering ghost. This is the missing half.

	The screen is deliberately not the survivor HUD. Playing infected is a
	different game — you are choosing WHAT to be and WHERE to appear, and the
	interface should be about those two decisions and nothing else. So: a column
	of classes down the left, a respawn clock, and a line telling you what your
	teammates picked, on the same black/white/orange the rest of the game uses.

	It owns no gameplay. Movement while ghosting is the server's, the abilities
	are the specials' own modules, and this only ever sends
	`Remotes.Event.RequestInfectedSpawn`.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextChatService = game:GetService("TextChatService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local AudioConfig = require(Shared.Config.AudioConfig)
local Enums = require(Shared.Enums)
local GameModeConfig = require(Shared.Config.GameModeConfig)
local InfectedConfig = require(Shared.Config.InfectedConfig)
local Device = require(Shared.Util.Device)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Trove = require(Shared.Util.Trove)
local UITheme = require(Shared.Config.UITheme)

local GamepadFocus = require(script.Parent.GamepadFocus)
local ScaleLayer = require(script.Parent.ScaleLayer)
local UiSound = require(script.Parent.UiSound)
local Widgets = require(script.Parent.Widgets)

local COLOR = UITheme.Color
local FONT = UITheme.Font
local LAYOUT = UITheme.Layout
local SHAPE = UITheme.Shape
local TEXT = UITheme.TextSize

local player = Players.LocalPlayer

--[[ One line per class, because a player picking under a respawn timer will not
     read a paragraph. Each says what the class DOES, not what it is. ]]
local BLURB = {
	[Enums.Infected.Hunter] = "POUNCE FROM ABOVE · PINS ONE SURVIVOR",
	[Enums.Infected.Jockey] = "RIDE A SURVIVOR · STEER THEM AWAY",
	[Enums.Infected.Charger] = "CHARGE IN A LINE · CARRY THEM INTO A WALL",
	[Enums.Infected.Tongue] = "DRAG ONE OUT FROM RANGE · BREAK THE LINE TO ESCAPE",
	[Enums.Infected.Boomer] = "BURST ON DEATH · BLIND THEM AND CALL THE HORDE",
	[Enums.Infected.Spitter] = "ACID ON THE GROUND · MAKE A CORNER COST SOMETHING",
	[Enums.Infected.Tank] = "MOST HEALTH OF ALL · THROW THE WORLD AT THEM",
	--[[ She had no line at all, which the paragraph below this table claimed
	     was impossible — "the blurbs above cover every special". The kill feed
	     reads this table, so killing a Witch drew a row with nothing in it.

	     Says what she does to you, like the rest, and the important half is
	     the second clause: she is the one creature in the game you are meant
	     to walk past. ]]
	[Enums.Infected.Witch] = "KILLS WHOEVER WOKE HER · LEAVE HER ALONE OR END IT IN ONE GO",
	--[[ Not playable, and here anyway: the kill feed reads this table, so a kind
	     missing from it is a kill with no line against it. Says what it does to
	     YOU rather than what it is, like the rest — the drills are the thing to
	     recognise and the lane is the thing to leave. ]]
	[Enums.Infected.Metallic] = "DRILLS A LANE STRAIGHT THROUGH YOU · GET OUT OF IT",
	--[[ Says what it does to YOU, like the rest. Not "it is slow" — slow is the
	     least useful true thing about it — but that the floor you are shooting
	     from is the thing it is attacking. ]]
	[Enums.Infected.BacteriaMonster] = "ROTS THE GROUND YOU SHOOT FROM · BURN IT, AND KEEP MOVING",
}

--[[ The blurbs above cover every special, playable or not. Only the rows in
     GameModeConfig.InfectedPlayableKinds are drawn — Tongue, Boomer and Spitter
     are AI-only for now, because being one is a different job from fighting one
     and their modules do not yet take a player's input. Their lines are here
     ready for the day they do, and because the kill feed reads from the same
     table. ]]

-- What none of the rows says: with which button. Under the clock, so it is read while there is time to.
local HOW = if GameModeConfig.Versus.OwnLine then "JUMP IS YOUR ATTACK" else nil
local HOW_HEIGHT = if HOW then TEXT.Body + 3 else 0
-- On a phone or tablet it stands under PAUSE and the people button, which it lay over: a finger has no other way out.
local UNDER_CORNER = if HOW then 52 else 0

local ROW_HEIGHT = 58
local ROW_GAP = LAYOUT.ElementGap
local PANEL_WIDTH = 340
-- Where the panel's own lines start, clear of its round corner. The rows stand PanelPadding in.
local TEXT_LEFT = LAYOUT.PanelPadding + 8
-- In a row: the colour's air above and under it, and where its key and its words start.
local STRIPE_AIR = 10
local ROW_KEY = 18
local ROW_WORDS = 38
local NUMBER_KEYS = {
	Enum.KeyCode.One,
	Enum.KeyCode.Two,
	Enum.KeyCode.Three,
	Enum.KeyCode.Four,
}

local InfectedController = {}

local trove = Trove.new()
local screen: ScreenGui
local root: Frame
local titleLabel: TextLabel
local clockLabel: TextLabel
local teamLabel: TextLabel
local rowsFolder: Frame
local rows: { any } = {}

local state = {
	visible = false,
	kinds = {} :: { string },
	respawnAt = 0,
	selected = "",
	-- Picked during the respawn clock, to be sent when it runs out.
	queued = false,
	teammates = {} :: { any },
	lastSentAt = 0,
	shownClock = -1,
}

-- A client-side echo of the server's own rate limit, so a held key never even
-- reaches the wire.
local REQUEST_INTERVAL = 0.35
local QUEUE_GRACE = 0.15

local function newLabel(
	parent: Instance,
	name: string,
	font: Enum.Font,
	size: number,
	color: Color3
): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.Font = font
	label.TextSize = size
	label.TextColor3 = color
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextYAlignment = Enum.TextYAlignment.Center
	label.RichText = false
	label.Parent = parent
	return label
end

local function newFrame(parent: Instance, name: string, color: Color3, transparency: number): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BackgroundColor3 = color
	frame.BackgroundTransparency = transparency
	frame.BorderSizePixel = 0
	frame.Parent = parent
	return frame
end

--[[ Asks the server for a kind. The server is the authority on whether it is
     still available — this only stops the obvious local nonsense. ]]
local function request(kind: string)
	if kind == "" or not table.find(state.kinds, kind) then
		return
	end
	local now = os.clock()
	if now - state.lastSentAt < REQUEST_INTERVAL then
		return
	end
	state.lastSentAt = now
	state.selected = kind
	UiSound.play(AudioConfig.UI.MenuConfirm)
	Remotes.Event.RequestInfectedSpawn:FireServer(kind)
end

local refreshRows: () -> ()

--[[ Whether the player is typing. GetFocusedTextBox does not see the default
     TextChatService bar (it is CoreGui), so that is asked separately: digits
     typed into chat must not pick a class. ]]
local function chatFocused(): boolean
	if UserInputService:GetFocusedTextBox() then
		return true
	end
	local ok, focused = pcall(function()
		return TextChatService.ChatInputBarConfiguration.IsFocused
	end)
	return ok and focused == true
end

local function counting(): boolean
	return state.respawnAt - Workspace:GetServerTimeNow() > 0
end

--[[
	A row was picked. Two things it used to get wrong:

	* During the respawn clock the server refuses a spawn without a reply, so a
	  pick there played the confirm sound and was lost; the clock then said
	  READY and nothing happened. It is QUEUED now, highlighted, and sent the
	  moment the clock runs out.
	* On a phone the rows sit where a thumb lands to move the ghost, so a stray
	  tap materialised a Tank wherever the ghost happened to be. A tap there
	  only selects; tapping the selected row again confirms.
]]
local function choose(kind: string)
	if kind == "" or not table.find(state.kinds, kind) then
		return
	end
	local touch = UserInputService:GetLastInputType() == Enum.UserInputType.Touch
	if touch and state.selected ~= kind then
		state.selected = kind
		state.queued = false
		UiSound.play(AudioConfig.UI.MenuHover)
		refreshRows()
		state.shownClock = -1
		return
	end
	if counting() then
		if state.selected ~= kind or not state.queued then
			state.selected = kind
			state.queued = true
			UiSound.play(AudioConfig.UI.MenuHover)
			refreshRows()
			state.shownClock = -1
		end
		return
	end
	request(kind)
end

--[[ Builds one row per playable kind, once. Rows are shown and hidden rather
     than created and destroyed: the picker reappears on every single respawn. ]]
local function buildRows()
	local playable = {
		Enums.Infected.Hunter,
		Enums.Infected.Jockey,
		Enums.Infected.Charger,
		Enums.Infected.Tank,
	}

	for index, kind in playable do
		local definition = InfectedConfig.get(kind)

		local row = newFrame(rowsFolder, kind, COLOR.Panel, 0.15)
		row.Size = UDim2.new(1, 0, 0, ROW_HEIGHT)
		row.Position = UDim2.fromOffset(0, (index - 1) * (ROW_HEIGHT + ROW_GAP))

		local stroke = Widgets.edge(row, SHAPE.Tile)

		-- The class's own outline colour as an identity stripe, so the picker and
		-- the silhouette a survivor sees through a wall agree with each other.
		local stripe =
			newFrame(row, "Stripe", if definition then definition.outlineColor else COLOR.Accent, 0)
		stripe.Position = UDim2.fromOffset(SHAPE.StripeInset, STRIPE_AIR)
		stripe.Size = UDim2.fromOffset(SHAPE.StripeWidth, ROW_HEIGHT - STRIPE_AIR * 2)
		Widgets.round(stripe)

		local key = newLabel(row, "Key", FONT.Numeric, TEXT.Small, COLOR.TextDim)
		key.Position = UDim2.fromOffset(ROW_KEY, 0)
		key.Size = UDim2.fromOffset(16, ROW_HEIGHT)
		key.Text = tostring(index)

		local name = newLabel(row, "Name", FONT.Heading, TEXT.Large, COLOR.TextPrimary)
		name.Position = UDim2.fromOffset(ROW_WORDS, 6)
		name.Size = UDim2.new(1, -(ROW_WORDS + 8), 0, TEXT.Large + 4)
		name.Text = string.upper(if definition then definition.displayName else kind)

		local blurb = newLabel(row, "Blurb", FONT.Body, TEXT.Tiny, COLOR.TextSecondary)
		blurb.Position = UDim2.fromOffset(ROW_WORDS, 6 + TEXT.Large + 2)
		blurb.Size = UDim2.new(1, -(ROW_WORDS + 8), 0, TEXT.Body)
		blurb.Text = BLURB[kind] or ""

		-- Reachable without a cursor as well: on a console this screen is the only way
		-- into a round of Versus.
		local button = Widgets.button(row, "Hit")
		Widgets.round(button, SHAPE.Tile)
		button.Size = UDim2.fromScale(1, 1)
		button.ZIndex = 4

		local entry = {
			kind = kind,
			frame = row,
			button = button,
			stroke = stroke,
			name = name,
			blurb = blurb,
			key = key,
			available = false,
		}

		trove:connect(button.MouseEnter, function()
			if entry.available then
				stroke.Color = COLOR.Accent
				name.TextColor3 = COLOR.AccentBright
				UiSound.play(AudioConfig.UI.MenuHover)
			end
		end)
		trove:connect(button.MouseLeave, function()
			stroke.Color = if entry.available and state.selected == kind
				then COLOR.Accent
				elseif entry.available then COLOR.BorderBright
				else COLOR.Border
			name.TextColor3 = if entry.available then COLOR.TextPrimary else COLOR.TextDim
		end)
		trove:connect(button.Activated, function()
			if entry.available then
				choose(kind)
			end
		end)

		rows[index] = entry
	end
end

--[[ Greys out anything another infected player already has. The server enforces
     it; showing it is what stops four people racing for the Tank. ]]
function refreshRows()
	for _, entry in rows do
		local available = table.find(state.kinds, entry.kind) ~= nil
		local chosen = available and state.selected == entry.kind
		entry.available = available
		entry.frame.BackgroundTransparency = if available then 0.15 else 0.55
		entry.stroke.Color = if chosen
			then COLOR.Accent
			elseif available then COLOR.BorderBright
			else COLOR.Border
		entry.name.TextColor3 = if available then COLOR.TextPrimary else COLOR.TextDim
		entry.blurb.TextColor3 = if available then COLOR.TextSecondary else COLOR.TextDim
		entry.key.TextColor3 = if available then COLOR.Accent else COLOR.TextDim
	end
end

local function refreshTeam()
	if #state.teammates == 0 then
		teamLabel.Text = ""
		return
	end
	local parts = {}
	for _, mate in state.teammates do
		local label = if typeof(mate) == "table"
			then tostring(mate.kind or mate.name or "?")
			else tostring(mate)
		table.insert(parts, string.upper(label))
	end
	teamLabel.Text = "YOUR TEAM: " .. table.concat(parts, " · ")
end

local function setVisible(visible: boolean)
	if state.visible == visible then
		return
	end
	state.visible = visible
	screen.Enabled = visible
	if visible then
		state.shownClock = -1
		--[[ The first row that is actually pickable, not simply the first row:
		     landing a controller on a class somebody else already took means the
		     player's first press does nothing and the screen reads as broken. ]]
		local target = nil
		for _, entry in rows do
			if entry.available then
				target = entry.button
				break
			end
		end
		GamepadFocus.capture(target or (rows[1] and rows[1].button))
	else
		GamepadFocus.release(nil)
	end
end

local function onSpawnOptions(payload: any)
	if typeof(payload) ~= "table" then
		return
	end
	local respawnAt = tonumber(payload.respawnAt) or 0
	local kinds = if typeof(payload.kinds) == "table" then payload.kinds else {}
	--[[ Kept across resends. The server repeats these options twice a second
	     while a ghost waits, and clearing the pick on each one threw away a
	     queued choice and the phone's first tap. Only a new respawn clock, or
	     the chosen class being taken, drops it. ]]
	if respawnAt ~= state.respawnAt or (state.selected ~= "" and not table.find(kinds, state.selected)) then
		if state.selected ~= "" then
			state.shownClock = -1
		end
		state.selected = ""
		state.queued = false
	end
	state.kinds = kinds
	state.respawnAt = respawnAt
	state.teammates = if typeof(payload.teammates) == "table" then payload.teammates else {}

	refreshRows()
	refreshTeam()
	setVisible(true)
end

--[[ The picker closes the moment the server gives this player a body. That event
     is VersusTeamChanged carrying a model for us. ]]
local function onTeamChanged(payload: any)
	if typeof(payload) ~= "table" then
		return
	end
	if payload.player ~= player then
		return
	end
	if payload.team ~= Enums.Team.Infected then
		setVisible(false)
		return
	end
	if payload.model ~= nil then
		setVisible(false)
	end
end

local function update()
	if not state.visible then
		return
	end

	local serverNow = Workspace:GetServerTimeNow()
	--[[ A queued pick, sent a beat after the clock runs out: the synced clock
	     can lead the server's by a few milliseconds, and the server refuses an
	     early spawn without replying. ]]
	if state.queued and serverNow - state.respawnAt >= QUEUE_GRACE then
		state.queued = false
		request(state.selected)
	end

	local remaining = math.max(math.ceil(state.respawnAt - serverNow), 0)
	if remaining == state.shownClock then
		return
	end
	state.shownClock = remaining

	local chosen = if state.selected ~= "" and table.find(state.kinds, state.selected)
		then state.selected
		else ""
	local chosenName = ""
	if chosen ~= "" then
		local definition = InfectedConfig.get(chosen)
		chosenName = string.upper(if definition then definition.displayName else chosen)
	end
	titleLabel.Text = "PICK YOUR INFECTED"
	if remaining > 0 then
		clockLabel.Text = if chosenName ~= "" and state.queued
			then string.format("%s IN %d", chosenName, remaining)
			elseif chosenName ~= "" then string.format("TAP %s AGAIN · %d", chosenName, remaining)
			else string.format("MATERIALIZING IN %d", remaining)
		clockLabel.TextColor3 = COLOR.TextSecondary
	elseif chosenName ~= "" and state.queued then
		clockLabel.Text = chosenName
		clockLabel.TextColor3 = COLOR.Accent
	elseif chosenName ~= "" then
		clockLabel.Text = "TAP " .. chosenName .. " AGAIN TO SPAWN"
		clockLabel.TextColor3 = COLOR.Accent
	else
		clockLabel.Text = "READY — PICK ONE"
		clockLabel.TextColor3 = COLOR.Accent
	end
end

--[[ Left-centre on a desk; top-right on a phone or tablet, because left-centre
     is exactly where the thumb lands to steer the ghost, and the rows took the
     touch instead of the thumbstick. ]]
local function placeRoot()
	if Device.isHandheld() then
		root.AnchorPoint = Vector2.new(1, 0)
		root.Position = UDim2.new(1, -LAYOUT.ScreenMargin, 0, LAYOUT.ScreenMargin + UNDER_CORNER)
	else
		root.AnchorPoint = Vector2.new(0, 0.5)
		root.Position = UDim2.new(0, LAYOUT.ScreenMargin, 0.5, 0)
	end
end

local function build()
	screen = Instance.new("ScreenGui")
	screen.Name = "FL_InfectedPicker"
	screen.ResetOnSpawn = false
	screen.IgnoreGuiInset = true
	--[[ One above the overlay layer, not level with it. You pick your next class
	     while the death card is still up, so the picker has to be the thing on
	     top rather than whichever ScreenGui happened to be built first. ]]
	screen.DisplayOrder = UITheme.DisplayOrder.Overlay + 1
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screen.Enabled = false
	screen.Parent = player:WaitForChild("PlayerGui")
	trove:add(screen)

	root = newFrame(ScaleLayer.new(screen, "Scaled"), "Root", COLOR.Background, 0.25)
	placeRoot()
	root.Size = UDim2.fromOffset(PANEL_WIDTH, 0)
	Widgets.edge(root, SHAPE.Modal)

	titleLabel = newLabel(root, "Title", FONT.Display, TEXT.Heading, COLOR.TextPrimary)
	titleLabel.Position = UDim2.fromOffset(TEXT_LEFT, LAYOUT.PanelPadding)
	titleLabel.Size = UDim2.new(1, -TEXT_LEFT * 2, 0, TEXT.Heading + 4)
	titleLabel.Text = "PICK YOUR INFECTED"

	clockLabel = newLabel(root, "Clock", FONT.Body, TEXT.Small, COLOR.TextSecondary)
	clockLabel.Position = UDim2.fromOffset(TEXT_LEFT, LAYOUT.PanelPadding + TEXT.Heading + 6)
	clockLabel.Size = UDim2.new(1, -TEXT_LEFT * 2, 0, TEXT.Body)

	if HOW then
		local how = newLabel(root, "How", FONT.Heading, TEXT.Small, COLOR.AccentBright)
		how.Position = UDim2.fromOffset(TEXT_LEFT, LAYOUT.PanelPadding + TEXT.Heading + 6 + TEXT.Body + 2)
		how.Size = UDim2.new(1, -TEXT_LEFT * 2, 0, TEXT.Body)
		how.Text = HOW
	end

	local rule = Widgets.glow(root, "Rule")
	rule.Position = UDim2.fromOffset(
		LAYOUT.PanelPadding,
		LAYOUT.PanelPadding + TEXT.Heading + TEXT.Body + HOW_HEIGHT + 11
	)
	rule.Size = UDim2.new(1, -LAYOUT.PanelPadding * 2, 0, SHAPE.Glow)

	local rowsTop = LAYOUT.PanelPadding + TEXT.Heading + TEXT.Body + HOW_HEIGHT + 20
	rowsFolder = newFrame(root, "Rows", COLOR.Background, 1)
	rowsFolder.Position = UDim2.fromOffset(LAYOUT.PanelPadding, rowsTop)
	rowsFolder.Size = UDim2.new(1, -LAYOUT.PanelPadding * 2, 0, 4 * ROW_HEIGHT + 3 * ROW_GAP)

	buildRows()

	teamLabel = newLabel(root, "Team", FONT.Body, TEXT.Tiny, COLOR.TextDim)
	teamLabel.Position = UDim2.fromOffset(TEXT_LEFT, rowsTop + 4 * ROW_HEIGHT + 3 * ROW_GAP + 8)
	teamLabel.Size = UDim2.new(1, -TEXT_LEFT * 2, 0, TEXT.Body)

	root.Size = UDim2.fromOffset(
		PANEL_WIDTH,
		rowsTop + 4 * ROW_HEIGHT + 3 * ROW_GAP + TEXT.Body + LAYOUT.PanelPadding * 2
	)
end

function InfectedController:init()
	build()
end

function InfectedController:start()
	trove:add(Device.changed:connect(placeRoot))
	trove:connect(Remotes.Event.InfectedSpawnOptions.OnClientEvent, onSpawnOptions)
	trove:connect(Remotes.Event.VersusTeamChanged.OnClientEvent, onTeamChanged)

	-- Number keys 1-4 mirror the rows, because under a respawn clock nobody wants
	-- to move a mouse across the screen.
	--[[ `processed` is not trusted for these: InputController binds 1-4 as the
	     weapon slots and sinks them, so every press arrived processed and the
	     shortcut never worked. A focused text box is the real reason to ignore
	     a key, and that is asked directly. ]]
	trove:connect(UserInputService.InputBegan, function(input)
		if not state.visible or chatFocused() then
			return
		end
		local index = table.find(NUMBER_KEYS, input.KeyCode)
		if index and rows[index] and rows[index].available then
			choose(rows[index].kind)
		end
	end)

	trove:connect(Remotes.Event.RoundEnded.OnClientEvent, function()
		setVisible(false)
	end)

	--[[ And when this player stops being infected without a word about it.
	     LEAVE MATCH from the pause menu takes a ghost out of the roster
	     (VersusService.leaveMatch): the ghost goes and the role is cleared,
	     but no VersusTeamChanged names this player, so the picker stayed up
	     under the main menu and over whatever followed it until the round
	     ended, its number keys still sending picks the server ignores. The
	     role attribute is the state, and anything but Infected closes it. ]]
	trove:connect(player:GetAttributeChangedSignal(Attributes.Player.VersusRole), function()
		if player:GetAttribute(Attributes.Player.VersusRole) ~= Enums.Team.Infected then
			setVisible(false)
		end
	end)

	trove:connect(RunService.RenderStepped, update)
end

function InfectedController:isOpen(): boolean
	return state.visible
end

Registry.register("InfectedController", InfectedController)

return InfectedController
