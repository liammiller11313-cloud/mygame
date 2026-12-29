--!nonstrict
--[[
	BouncerPage — REMOVED AND BANNED, for the owner of the game: who has just left this server, who is banned and until
	when, and a line to type the name of somebody who is not here.

	Opened from the head of WHO IS HERE, in whose place it comes up and to which CLOSE leads back. Nobody else has the
	screen at all, and that protects nothing: the server answers owners alone (Security/BouncerService).

	── WHAT IT IS FOR ──────────────────────────────────────────────────────────
	A cheater leaves before anybody can press, so whoever has gone in the last half hour stands here with the same two
	buttons. And a mistake can be taken back: LET BACK IN, for somebody who was removed and for somebody who is banned.

	── A ROW OPENS, AND NOTHING MOVES UNDER A QUESTION ─────────────────────────
	As in WHO IS HERE a press on a name opens what can be done with it, one at a time, and the buttons are the same
	(UI/BouncerButtons). What the server sends while a question is up waits until it is answered; the names of the banned
	come a moment later than the page, and only their words change.

	── TYPING ──────────────────────────────────────────────────────────────────
	The box and FIND are at the top and do not scroll, because the keys of a phone cover the lower half of it.
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AudioConfig = require(Shared.Config.AudioConfig)
local BouncerConfig = require(Shared.Config.BouncerConfig)
local GameConfig = require(Shared.Config.GameConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Trove = require(Shared.Util.Trove)
local UITheme = require(Shared.Config.UITheme)

local BouncerButtons = require(script.Parent.BouncerButtons)
local Covering = require(script.Parent.Covering)
local FreeCursor = require(script.Parent.FreeCursor)
local GamepadFocus = require(script.Parent.GamepadFocus)
local SafeArea = require(script.Parent.SafeArea)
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

local player = Players.LocalPlayer

local PANEL_WIDTH = 760
local GAP = LAYOUT.ElementGap
local PAD = LAYOUT.PanelPadding
-- The box and FIND, and the line under them that says what came of a press.
local FIELD = PANEL.RowHeightTouch
local FIND = 120
local SAYS = 24
-- A row, what was noticed under it, and what opens.
local ROW = 60
local NOTED = 26
local ACT = PANEL.RowHeightTouch
-- How long the server may take for the page, in seconds.
local NO_ANSWER = 14

local BouncerPage = {}

local trove = Trove.new()
local gui: ScreenGui
local chrome: any
local panel: Frame
local field: TextBox
local findButton: TextButton
local findWord: TextLabel
local said: TextLabel
local list: ScrollingFrame

local state = {
	open = false,
	suppressed = false,
	-- As the server sent them last, and when: the minutes on it go on counting here.
	page = nil :: any,
	pageAt = 0,
	asked = nil :: number?,
	silent = false,
	-- Whoever was typed and found.
	found = nil :: any,
	finding = nil :: number?,
	-- Whose row is open, as "left 1001", and the strip of buttons in it.
	row = nil :: string?,
	strip = nil :: any,
	dirty = false,
}
-- What there is to press, by the same word: a controller is put back where it stood.
local presses: { [string]: TextButton } = {}

local restore = {
	cameraMode = nil :: any,
	cameraZoom = nil :: any,
	cameraMinZoom = nil :: any,
	mouseIcon = nil :: any,
}

local function ask(name: string, method: string, ...: any): any
	local controller = Registry.find(name)
	if not controller or typeof(controller[method]) ~= "function" then
		return nil
	end
	local ok, value = pcall(controller[method], controller, ...)
	return if ok then value else nil
end

-- ── words ───────────────────────────────────────────────────────────────────

local function agoWords(seconds: number): string
	local minutes = math.floor(seconds / 60)
	return if minutes < 1
		then "LEFT JUST NOW"
		elseif minutes == 1 then "LEFT 1 MINUTE AGO"
		else string.format("LEFT %d MINUTES AGO", minutes)
end

-- In the owner's own time and the way of writing it that their Roblox has.
local function endsWords(ends: number): string
	if ends < 0 then
		return "BANNED FOR GOOD"
	end
	local ok, text = pcall(function()
		return DateTime.fromUnixTimestamp(ends):FormatLocalTime("MMM D, LT", player.LocaleId)
	end)
	return "BANNED UNTIL " .. string.upper(if ok then text else os.date("%b %d, %H:%M", ends) :: string)
end

local function personOf(raw: any): any
	local name = if typeof(raw.name) == "string" and raw.name ~= ""
		then raw.name
		else "USER " .. tostring(raw.id)
	local display = if typeof(raw.display) == "string" and raw.display ~= "" then raw.display else name
	return { id = raw.id, name = name, display = display }
end

-- It stays until the next one: a line that went by itself would let every name under it move up at any moment.
local function say(line: string, color: Color3?)
	said.Text = line
	said.TextColor3 = color or COLOR.TextSecondary
	state.dirty = true
end

-- ── drawing ─────────────────────────────────────────────────────────────────

-- Whether everything stays where it is: a question is up, or its answer on the way.
local function holds(): boolean
	return state.strip ~= nil and state.strip:asking()
end

local function heading(text: string, y: number, wide: number): number
	local label = Widgets.label(list, "Heading", FONT.Heading, TEXT.Small, COLOR.TextSecondary)
	label.Position = UDim2.fromOffset(4, y)
	label.Size = UDim2.fromOffset(wide - 8, 24)
	label.Text = text
	label.TextSize = TouchLayout.fitText(text, FONT.Heading, wide - 8, TEXT.Small, TEXT.Tiny)
	return y + 26
end

local function remark(text: string, y: number, wide: number, color: Color3?): number
	local rows = TouchLayout.textRows(text, TEXT.Small, FONT.Body, wide - 16)
	local tall = math.ceil(rows * TEXT.Small * 1.3) + 4
	local label = Widgets.label(list, "Remark", FONT.Body, TEXT.Small, color or COLOR.TextDim)
	label.TextWrapped = true
	label.TextYAlignment = Enum.TextYAlignment.Top
	label.Position = UDim2.fromOffset(6, y)
	label.Size = UDim2.fromOffset(wide - 12, tall)
	label.Text = text
	return y + tall + GAP
end

local draw: () -> ()

local function openRow(key: string)
	local shuts = state.row == key
	UiSound.play(if shuts then AudioConfig.UI.MenuBack else AudioConfig.UI.MenuConfirm)
	state.row = if shuts then nil else key
	draw()
	if not shuts then
		if state.strip then
			-- Nothing of it takes the second of two quick taps on the name.
			state.strip:rest()
			local first = state.strip:first()
			if first then
				GamepadFocus.capture(first)
			end
		end
		-- And it is brought up from under the foot of the list, as far as it takes.
		local press = presses[key]
		local row = press and press.Parent
		if row and row:IsA("GuiObject") then
			local foot = row.Position.Y.Offset + row.Size.Y.Offset + 4
			local over = foot
				- (list.CanvasPosition.Y + list.AbsoluteSize.Y / math.max(ScaleLayer.getFactor(), 0.01))
			if over > 0 then
				list.CanvasPosition += Vector2.new(0, over)
			end
		end
	end
end

--[[ One name: what it is called on the left, what is with it on the right, what was noticed under both, and, open, what
     can be done. Answers how far down it reaches. ]]
local function drawRow(
	key: string,
	raw: any,
	words: string,
	color: Color3,
	can: any,
	y: number,
	wide: number
): number
	local person = personOf(raw)
	local noted = BouncerConfig.words(raw.notes)
	local open = state.row == key
	local tall = ROW + (if noted ~= "" then NOTED else 0)
	local frame = Widgets.frame(list, "Row", COLOR.PanelRaised, PANEL.RaisedFill)
	frame.Position = UDim2.fromOffset(2, y)
	frame.Size = UDim2.fromOffset(wide - 4, tall + (if open then ACT + GAP * 2 else 0))
	local edge = Widgets.edge(frame, SHAPE.Tile, if open then COLOR.Accent else COLOR.Border)

	local inner = wide - 4 - 24
	local size = TouchLayout.fitText(words, FONT.Heading, inner * 0.46, TEXT.Body, TEXT.Tiny)
	local side = math.min(TouchLayout.textWidth(words, size, FONT.Heading) + 4, inner * 0.46)
	local room = inner - side - 12
	local same = string.lower(person.display) == string.lower(person.name)
	local name = Widgets.label(frame, "Name", FONT.Heading, TEXT.Large, COLOR.TextPrimary)
	name.Position = UDim2.fromOffset(12, if same then 6 else 5)
	name.Size = UDim2.fromOffset(room, if same then ROW - 12 else 30)
	name.TextSize =
		TouchLayout.fitText(string.upper(person.display), FONT.Heading, room, TEXT.Large, TEXT.Tiny)
	name.Text = TouchLayout.cutText(string.upper(person.display), FONT.Heading, name.TextSize, room)
	if not same then
		-- The one that is theirs alone, as Roblox writes it.
		local own = Widgets.label(frame, "Own", FONT.Body, TEXT.Small, COLOR.TextSecondary)
		own.Position = UDim2.fromOffset(12, 34)
		own.Size = UDim2.fromOffset(room, 20)
		own.TextSize = TouchLayout.fitText("@" .. person.name, FONT.Body, room, TEXT.Small, TEXT.Tiny)
		own.Text = "@" .. person.name
	end
	local right = Widgets.label(frame, "Words", FONT.Heading, size, color)
	right.TextXAlignment = Enum.TextXAlignment.Right
	right.Position = UDim2.fromOffset(12 + inner - side, 6)
	right.Size = UDim2.fromOffset(side, ROW - 12)
	right.Text = words
	if noted ~= "" then
		local line = Widgets.label(frame, "Noted", FONT.Heading, TEXT.Body, COLOR.Warning)
		line.Position = UDim2.fromOffset(12, ROW - 4)
		line.Size = UDim2.fromOffset(inner, NOTED)
		line.TextSize = TouchLayout.fitText(noted, FONT.Heading, inner, TEXT.Body, TEXT.Tiny)
		line.Text = TouchLayout.cutText(noted, FONT.Heading, line.TextSize, inner)
	end

	-- Over everything of it but what opens.
	local press = Widgets.button(frame, "Press")
	press.ZIndex = 5
	press.Size = UDim2.fromOffset(wide - 4, tall)
	Widgets.round(press, SHAPE.Tile)
	press.MouseEnter:Connect(function()
		edge.Color = COLOR.BorderBright
	end)
	press.MouseLeave:Connect(function()
		edge.Color = if state.row == key then COLOR.Accent else COLOR.Border
	end)
	press.Activated:Connect(function()
		openRow(key)
	end)
	presses[key] = press

	if open then
		local strip = BouncerButtons.new(frame, function(ok: boolean, line: string)
			say(line, if ok then COLOR.TextPrimary else COLOR.Warning)
			if ok then
				state.row, state.found = nil, nil
			end
			-- Who is where has changed. (The page is asked for either way: a ban that was not taken has removed them.)
			if state.open then
				Remotes.Event.BouncerAct:FireServer({ what = "Page" })
			end
		end, function()
			state.dirty = true
		end)
		strip.frame.Position = UDim2.fromOffset(8, tall + GAP / 2)
		strip:set(person, can)
		strip:resize(wide - 4 - 16, ACT)
		state.strip = strip
	end
	return y + frame.Size.Y.Offset + GAP
end

local function layout(): number
	local width, height = SafeArea.usable(gui)
	local wide = math.max(math.floor(math.min(PANEL_WIDTH, width - LAYOUT.ScreenMargin * 2)), 280)
	panel.Size = UDim2.fromOffset(wide, math.floor(height * PANEL.HeightScale))
	-- (CLOSE reaches up and not down, as it is made: FIND is right under it.)
	Widgets.fitTitle(chrome.title, "REMOVED AND BANNED", wide)
	local inner = wide - PAD * 2
	local top = PANEL.HeaderHeight + GAP + 4
	local box = field.Parent :: Frame
	box.Position = UDim2.fromOffset(PAD + 2, top)
	box.Size = UDim2.fromOffset(inner - FIND - GAP - 4, FIELD)
	field.PlaceholderText = if inner < 480 then "NAME WITH THE @" else "TYPE A NAME, THE ONE WITH THE @"
	field.TextSize = if inner < 480 then TEXT.Body else TEXT.Large
	findButton.Position = UDim2.fromOffset(PAD + inner - FIND - 2, top)
	findButton.Size = UDim2.fromOffset(FIND, FIELD)
	top += FIELD + 2
	-- One line, or two where one has no room: it says why Roblox would not, and that is to be read whole.
	local rows = if said.Text == ""
		then 1
		else TouchLayout.textRows(said.Text, TEXT.Small, FONT.Heading, inner - 12)
	local tall = math.max(SAYS, math.ceil(rows * TEXT.Small * 1.25) + 6)
	said.Position = UDim2.fromOffset(PAD + 6, top)
	said.Size = UDim2.fromOffset(inner - 12, tall)
	top += tall + 2
	list.Position = UDim2.fromOffset(PAD, top)
	list.Size = UDim2.new(1, -PAD * 2, 1, -top - PAD)
	return inner - PANEL.ScrollBarWidth - 3
end

function draw()
	state.dirty = false
	local wide = layout()
	-- What a controller stands on goes with the row and comes again with it.
	local on = GuiService.SelectedObject
	local stood: string? = nil
	if on and on:IsDescendantOf(list) then
		stood = state.row or ""
		for key, press in presses do
			stood = if press == on then key else stood
		end
	end
	if state.strip then
		state.strip:destroy()
		state.strip = nil
	end
	table.clear(presses)
	for _, child in list:GetChildren() do
		child:Destroy()
	end

	findWord.Text = if state.finding then "LOOKING" else "FIND"
	local y = 2
	local page = state.page
	if state.found then
		local found = state.found
		local banned = typeof(found.ends) == "number"
		y = heading("FOUND", y, wide)
		y = drawRow(
			"found " .. found.id,
			found,
			if banned
				then endsWords(found.ends)
				elseif found.out then "REMOVED"
				elseif found.here then "ON THIS SERVER"
				else "NOT ON THIS SERVER",
			if banned or found.out then COLOR.Warning else COLOR.TextSecondary,
			-- LET BACK IN for whoever is not here: a ban may never have got onto the list.
			{ remove = found.here == true, ban = not banned, back = found.here ~= true },
			y,
			wide
		) + 4
	end

	local gone = if page and typeof(page.left) == "table" then page.left else {}
	y = heading("LEFT THIS SERVER IN THE LAST HALF HOUR", y, wide)
	if page and page.studio == true then
		y = remark("In Studio nobody can be banned. The published game can.", y, wide, COLOR.Warning)
	end
	local noted = false
	for _, one in gone do
		if typeof(one) == "table" and typeof(one.id) == "number" then
			local out = one.out == true
			noted = noted or BouncerConfig.words(one.notes) ~= ""
			y = drawRow(
				"left " .. one.id,
				one,
				if out then "REMOVED" else agoWords((tonumber(one.ago) or 0) + os.clock() - state.pageAt),
				if out then COLOR.Warning else COLOR.TextSecondary,
				{ remove = not out, back = out, ban = true },
				y,
				wide
			)
		end
	end
	if not page then
		y = remark(
			if state.silent then "No answer came. Close this page and open it again." else "Looking.",
			y,
			wide,
			if state.silent then COLOR.Warning else nil
		)
	elseif #gone == 0 then
		y = remark("Nobody has left.", y, wide)
	elseif noted then
		y = remark(
			"This is no proof. A bad connection can look like it, one long flight counts many times, and a cheater can throw somebody else. Look for yourself first.",
			y,
			wide
		)
	end

	y = heading("BANNED FROM THE GAME", y + 4, wide)
	local bans = if page and typeof(page.bans) == "table" then page.bans else nil
	if page and page.failed == true then
		y = remark(
			"The list could not be read just now. The bans hold all the same. Type a name to let somebody back in.",
			y,
			wide,
			COLOR.Warning
		)
	elseif not bans then
		y = remark("Looking.", y, wide)
	elseif #bans == 0 then
		y = remark("Nobody is banned.", y, wide)
	end
	for _, one in bans or {} do
		if typeof(one) == "table" and typeof(one.id) == "number" and typeof(one.ends) == "number" then
			y = drawRow(
				"ban " .. one.id,
				one,
				endsWords(one.ends),
				COLOR.TextSecondary,
				{ back = true },
				y,
				wide
			)
		end
	end
	list.CanvasSize = UDim2.fromOffset(0, y + 4)

	if stood then
		-- Its first button, if the row is open; else the name; else the box, which is always there.
		local strip = state.strip
		local target = presses[stood]
		if strip and stood == state.row and on and on.Name ~= "Press" then
			target = strip:first() or target
		end
		GamepadFocus.capture(target or field)
	end
end

-- ── asking ──────────────────────────────────────────────────────────────────

local function lookFor()
	if state.finding or holds() then
		return
	end
	local typed = field.Text
	if string.gsub(typed, "%s", "") == "" then
		say("TYPE A NAME FIRST. IT IS THE ONE WITH THE @.", COLOR.TextSecondary)
		return
	end
	UiSound.play(AudioConfig.UI.MenuConfirm)
	state.finding = os.clock()
	state.found = nil
	Remotes.Event.BouncerAct:FireServer({ what = "Find", name = string.sub(typed, 1, 64) })
	say("")
end

local function onNews(news: any)
	if not state.open or typeof(news) ~= "table" then
		return
	end
	if news.kind == "Page" then
		state.page, state.pageAt = news, os.clock()
		state.asked, state.silent = nil, false
		state.dirty = true
	elseif news.kind == "Found" then
		state.finding = nil
		if typeof(news.id) == "number" then
			state.found = news
			-- Open at once: whoever types a name wants to do something about it.
			state.row = "found " .. news.id
			list.CanvasPosition = Vector2.zero
			UiSound.play(AudioConfig.UI.MenuConfirm)
		else
			UiSound.play(AudioConfig.UI.MenuBack)
			say(tostring(news.line or ""), COLOR.Warning)
		end
		state.dirty = true
	end
end

-- ── coming and going ────────────────────────────────────────────────────────

local function setSuppressed(value: boolean)
	if state.suppressed == value then
		return
	end
	state.suppressed = value
	if not value and (ask("MainMenuController", "isOpen") == true or Covering.anyOpen()) then
		return
	end
	ask("InputController", "setEnabled", not value)
	ask("CrosshairController", "setVisible", not value)
	ask("PromptController", "setEnabled", not value)
	ask("TouchController", "setVisible", not value)
end

function BouncerPage:isOpen(): boolean
	return state.open
end

function BouncerPage:open()
	if state.open or not gui or not GameConfig.isOwner(player) or Covering.anyOpen() then
		return
	end
	for _, name in { "CutsceneController", "ExitController", "IntroController" } do
		if ask(name, "isRunning") == true then
			return
		end
	end
	state.open = true
	state.page, state.found, state.row, state.finding = nil, nil, nil, nil
	state.asked, state.silent = os.clock(), false
	field.Text = ""
	said.Text = ""
	gui.Enabled = true
	list.CanvasPosition = Vector2.zero
	setSuppressed(ask("MainMenuController", "isOpen") ~= true)
	FreeCursor.take(restore)
	UiSound.play(AudioConfig.UI.MenuConfirm)
	Remotes.Event.BouncerAct:FireServer({ what = "Page" })
	draw()
	GamepadFocus.capture(field)
end

function BouncerPage:close()
	if not state.open then
		return
	end
	state.open = false
	gui.Enabled = false
	if UserInputService:GetFocusedTextBox() == field then
		field:ReleaseFocus()
	end
	if state.strip then
		state.strip:destroy()
		state.strip = nil
	end
	table.clear(presses)
	-- Two hundred names are not kept for a page that is shut.
	for _, child in list:GetChildren() do
		child:Destroy()
	end
	GamepadFocus.release(field)
	FreeCursor.giveBack(restore)
	setSuppressed(false)
	if ask("MainMenuController", "isOpen") == true then
		ask("MainMenuController", "reassertSuppression")
	end
	UiSound.play(AudioConfig.UI.MenuBack)
end

-- Its own way out, back to the names it was opened from. The menu or a film that takes the screen only closes it.
local function leave()
	BouncerPage:close()
	ask("PlayerListController", "open")
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

local function build()
	gui = Instance.new("ScreenGui")
	gui.Name = "FL_BouncerPage"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = UITheme.DisplayOrder.Settings
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")
	trove:add(gui)

	local layer = ScaleLayer.new(gui, "Scaled")
	chrome = Widgets.panel(layer, trove, "REMOVED AND BANNED", leave, { whole = true })
	panel = chrome.frame
	panel.Active = true

	local box = Widgets.frame(panel, "Field", COLOR.PanelRaised, PANEL.ActionFill)
	Widgets.edge(box, SHAPE.Row)
	field = Instance.new("TextBox")
	field.Name = "Input"
	field.BackgroundTransparency = 1
	field.Position = UDim2.fromOffset(PAD, 0)
	field.Size = UDim2.new(1, -PAD * 2, 1, 0)
	field.Font = FONT.Numeric
	field.TextSize = TEXT.Large
	field.TextColor3 = COLOR.TextPrimary
	field.PlaceholderColor3 = COLOR.TextDim
	-- A new TextBox holds the word "TextBox".
	field.Text = ""
	field.TextXAlignment = Enum.TextXAlignment.Left
	field.TextTruncate = Enum.TextTruncate.AtEnd
	field.ClearTextOnFocus = false
	field.Parent = box
	GamepadFocus.field(field)

	findButton = Widgets.button(panel, "Find")
	findButton.BackgroundColor3 = COLOR.PanelRaised
	findButton.BackgroundTransparency = PANEL.ActionFill
	Widgets.edge(findButton, SHAPE.Row, COLOR.BorderBright)
	findWord = Widgets.label(findButton, "Label", FONT.Heading, TEXT.Body, COLOR.TextPrimary)
	findWord.Size = UDim2.fromScale(1, 1)
	findWord.TextXAlignment = Enum.TextXAlignment.Center

	said = Widgets.label(panel, "Said", FONT.Heading, TEXT.Small, COLOR.TextSecondary)
	said.TextWrapped = true
	list = Widgets.scroller(panel, "List")

	trove:connect(findButton.Activated, lookFor)
	trove:connect(field.FocusLost, function(enter: boolean)
		if state.open and enter then
			GamepadFocus.capture(findButton)
			lookFor()
		end
	end)
	trove:add(WayBack.on(gui, function()
		if state.row then
			openRow(state.row)
		else
			leave()
		end
	end))
end

function BouncerPage:init()
	-- Nobody else has the screen at all.
	if BouncerConfig.Enabled and GameConfig.isOwner(player) then
		build()
	end
end

function BouncerPage:start()
	if not gui then
		return
	end
	trove:connect(Remotes.Event.BouncerNews.OnClientEvent, onNews)
	trove:add(TouchLayout.onChanged(function()
		state.dirty = true
	end))
	trove:connect(RunService.Heartbeat, function()
		if not state.open then
			return
		end
		local now = os.clock()
		if state.asked and now - state.asked > NO_ANSWER then
			state.asked, state.silent, state.dirty = nil, true, true
		end
		if state.finding and now - state.finding > NO_ANSWER then
			state.finding = nil
			say("NO ANSWER CAME. TRY AGAIN.", COLOR.Warning)
		end
		if ask("CutsceneController", "isRunning") == true then
			BouncerPage:close()
		elseif state.dirty and not holds() then
			draw()
		end
	end)
end

function BouncerPage:destroy()
	BouncerPage:close()
	trove:destroy()
end

Registry.register("BouncerPage", BouncerPage)

return BouncerPage
