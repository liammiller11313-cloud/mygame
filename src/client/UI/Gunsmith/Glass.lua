--!nonstrict
--[[
	Glass — everything that is written over the workbench, and where it lies on each screen.

	It draws what UI/GunsmithController hands it (`draw`), says which part of the glass is free for the bench
	(`free`), and hangs what belongs to a place on the bench over that place while the camera moves
	(`follow`). It decides nothing: a press is handed on by name.

	── TWO KINDS OF PLACES ─────────────────────────────────────────────────────
	The clipboard, the big button, the money and the way back have their places on the glass. The tapes of a
	gun's parts, the tags in the drawer and the line under the block belong to things, and things are where
	the camera shows them. So on every frame the bench moves they are placed anew, and then pushed apart:
	two tapes on one another are two words nobody can read, and a pistol has all of its places within an
	inch. A tape that was pushed far keeps a pencil line to what it names.

	── A PHONE ─────────────────────────────────────────────────────────────────
	Under Gunsmith.Compact reference pixels of height the sheet is smaller, the paper target hangs behind it,
	and an open drawer leaves one tape on the gun instead of six. What a thumb presses is never smaller.
	The middle of the top edge is the lobby clock's on every screen.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local EconomyConfig = require(Shared.Config.EconomyConfig)
local GunsmithConfig = require(Shared.Config.GunsmithConfig)
local ProgressionConfig = require(Shared.Config.ProgressionConfig)
local UITheme = require(Shared.Config.UITheme)
local WeaponConfig = require(Shared.Config.WeaponConfig)

local GamepadFocus = require(script.Parent.Parent.GamepadFocus)
local GunOutline = require(script.Parent.Parent.GunOutline)
local SafeArea = require(script.Parent.Parent.SafeArea)
local ScaleLayer = require(script.Parent.Parent.ScaleLayer)
local ShopFloor = require(script.Parent.Parent.ShopFloor)
local ShopTag = require(script.Parent.Parent.ShopTag)
local Widgets = require(script.Parent.Parent.Widgets)
local Clipboard = require(script.Parent.Clipboard)
local Paper = require(script.Parent.Paper)
local Target = require(script.Parent.Target)

local COLOR = UITheme.Color
local FONT = UITheme.Font
local SMITH = UITheme.Gunsmith
local SIGN = ProgressionConfig.CurrencySymbol

local Glass = {}
Glass.__index = Glass

local MOST_ITEMS = 6
local MOST_HOOKS = 6
local SHELF = { "Paint", "Charm", "Name" }

--[[ Where a tape would like to lie, from the place on the gun it names: right and down, in reference pixels. ]]
local LIKES = {
	Sight = Vector2.new(-8, -62),
	Muzzle = Vector2.new(14, 62),
	Grip = Vector2.new(0, 66),
	Mag = Vector2.new(66, 70),
	Stock = Vector2.new(10, 78),
	Action = Vector2.new(74, -58),
	Paint = Vector2.new(0, 0),
	Charm = Vector2.new(0, 0),
	Name = Vector2.new(0, 0),
}
-- A finger that went this far drags, and a part let go this near to its place is on it.
local DRAG_FROM = 12
local APART = 6

local function scrip(amount: number): string
	return SIGN .. " " .. string.sub(EconomyConfig.format(amount), 2)
end
Glass.scrip = scrip

local function chalk(parent: Instance, name: string, font: Enum.Font, size: number): TextLabel
	local label = Widgets.label(parent, name, font, size, SMITH.Chalk)
	Widgets.outlined(label, 0.2)
	return label
end

-- ── building it ─────────────────────────────────────────────────────────────

local function buildMoney(self)
	self.money = {}
	for _, kind in { "Dollars", "Scrip" } do
		local tag = Paper.tape(self.front, kind, 20, if kind == "Dollars" then 1.4 else -1.2)
		local roll = ShopFloor.Roll.new(tag.word, function(value: number)
			return if kind == "Dollars"
				then "$ " .. string.sub(EconomyConfig.format(value), 2)
				else scrip(value)
		end)
		self.money[kind] = { tag = tag, roll = roll }
	end
end

local function buildTag(self, trove: any, on: any)
	local holder = Widgets.frame(self.front, "GunTag", SMITH.Paper, 1)
	local paper = Widgets.frame(holder, "Paper", SMITH.Paper, 0)
	Paper.aged(paper)
	Widgets.round(paper, 4)
	local name = Widgets.button(holder, "Choose")
	local word = Paper.centred(name, "Name", FONT.Stencil, 28, SMITH.Ink)
	local under = Paper.centred(name, "Under", FONT.Body, 13, SMITH.InkSoft)
	trove:connect(name.Activated, function()
		on.board()
	end)
	local before = Paper.tape(holder, "Before", 24, -2, trove, function()
		on.step(-1)
	end)
	local after = Paper.tape(holder, "After", 24, 2, trove, function()
		on.step(1)
	end)
	self.tag = {
		holder = holder,
		paper = paper,
		button = name,
		word = word,
		under = under,
		before = before,
		after = after,
	}
end

--[[ A hand that takes hold of what is in a compartment. A press that does not go anywhere is a tap and is
     Activated's; one that goes sideways along the drawer turns its page, when it has more than one; any
     other takes the thing along. ]]
local function hands(self, trove: any, on: any)
	local held: any = nil
	local function at(input: InputObject): Vector2
		-- From the corner of this screen, as WorldToViewportPoint counts.
		local corner = self.gui.AbsolutePosition
		return Vector2.new(input.Position.X - corner.X, input.Position.Y - corner.Y)
	end
	for index, cell in self.cells do
		trove:connect(cell.button.InputBegan, function(input: InputObject)
			local kind = input.UserInputType
			if kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch then
				held = { input = input, index = index, from = at(input), how = nil }
			end
		end)
	end
	trove:connect(UserInputService.InputChanged, function(input: InputObject)
		if not held or not self.gui.Enabled then
			return
		end
		if input ~= held.input and input.UserInputType ~= Enum.UserInputType.MouseMovement then
			return
		end
		local now = at(input)
		local way = now - held.from
		local far = DRAG_FROM * self.factor
		if not held.how and way.Magnitude > far then
			local along = math.abs(way.X) > math.abs(way.Y) * 1.6
			if along and self.pages > 1 then
				if math.abs(way.X) > far * 3 then
					held.how = "page"
					on.step(if way.X < 0 then 1 else -1)
				end
			elseif on.grab(held.index) then
				held.how = "drag"
			else
				held.how = "nothing"
			end
		end
		if held.how == "drag" then
			on.drag(held.index, now)
		end
	end)
	trove:connect(UserInputService.InputEnded, function(input: InputObject)
		if held and (input == held.input or input.UserInputType == Enum.UserInputType.MouseButton1) then
			local was = held
			held = nil
			if was.how then
				-- The press that ends a drag over the compartment it began in is not a tap.
				self.deaf = os.clock()
			end
			if was.how == "drag" then
				on.drop(was.index, at(input))
			end
		end
	end)
	self.letGo = function()
		held = nil
	end
end

-- A thing in the drawer or on the board is held: its paper tag answers, and no dark square lies over the thing itself.
local function answersByTag(trove: any, button: TextButton, tag: any)
	if UITheme.Panel.PressEverywhere then
		Widgets.press(trove, button, function(down: boolean)
			tag.paper.BackgroundTransparency = if down then 0.4 else 0
		end)
	end
end

local function buildDrawer(self, trove: any, on: any)
	self.cells = {}
	for index = 1, MOST_ITEMS do
		local button = Widgets.button(self.front, "Compartment" .. index)
		button.Visible = false
		local tag = Paper.tag(self.front)
		trove:connect(button.Activated, function()
			if os.clock() - self.deaf > 0.1 then
				on.item(index)
			end
		end)
		answersByTag(trove, button, tag)
		self.cells[index] = { button = button, tag = tag }
	end
	self.pager = {
		before = Paper.tape(self.front, "PageBefore", 26, -1.5, trove, function()
			on.page(-1)
		end),
		after = Paper.tape(self.front, "PageAfter", 26, 1.5, trove, function()
			on.page(1)
		end),
		says = chalk(self.front, "Page", FONT.Heading, 19),
	}
	self.pager.says.AnchorPoint = Vector2.new(0.5, 0.5)
	self.pager.says.TextXAlignment = Enum.TextXAlignment.Center
	hands(self, trove, on)
end

local function buildBoard(self, trove: any, on: any)
	self.hooks = {}
	for index = 1, MOST_HOOKS do
		local button = Widgets.button(self.front, "Hook" .. index)
		button.AnchorPoint = Vector2.new(0.5, 0.5)
		button.Visible = false
		local tag = Paper.tag(self.front)
		trove:connect(button.Activated, function()
			on.gun(index)
		end)
		answersByTag(trove, button, tag)
		self.hooks[index] = { button = button, tag = tag, outline = nil, drawn = "" }
	end
end

local function buildName(self, trove: any, on: any)
	local holder = Widgets.frame(self.front, "Label", SMITH.Label, 1)
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	Paper.shadow(holder)
	local strip = Widgets.frame(holder, "Strip", SMITH.Label, 0)
	strip.Size = UDim2.fromScale(1, 1)
	Widgets.edge(strip, 3, SMITH.LabelEdge, 2)
	for _, y in { 0, 1 } do
		-- The ridge along both edges of the embossed tape.
		local ridge = Widgets.frame(strip, "Ridge", SMITH.LabelEdge, 0.35)
		ridge.AnchorPoint = Vector2.new(0, y)
		ridge.Position = UDim2.fromScale(0, y)
		ridge.Size = UDim2.new(1, 0, 0, 5)
	end
	local box = Instance.new("TextBox")
	box.Name = "Name"
	box.BackgroundTransparency = 1
	box.BorderSizePixel = 0
	box.ClearTextOnFocus = false
	box.Font = FONT.Heading
	box.TextSize = 34
	box.TextColor3 = SMITH.LabelInk
	box.PlaceholderColor3 = SMITH.LabelInk:Lerp(SMITH.Label, 0.45)
	box.Text = ""
	box.Size = UDim2.fromScale(1, 1)
	box.Parent = strip
	-- White, and a dark edge under it: what was punched into the tape.
	box.TextStrokeColor3 = SMITH.LabelEdge
	box.TextStrokeTransparency = 0.2
	local count = chalk(self.front, "Count", FONT.Body, 14)
	count.AnchorPoint = Vector2.new(0.5, 0)
	count.TextXAlignment = Enum.TextXAlignment.Center
	trove:connect(box:GetPropertyChangedSignal("Text"), function()
		on.typed(box.Text)
	end)
	trove:connect(box.Focused, function()
		on.typing(true)
	end)
	trove:connect(box.FocusLost, function(enter: boolean)
		on.typing(false, enter)
	end)
	-- Typed on with a controller as well.
	GamepadFocus.field(box)
	self.label = { holder = holder, box = box, count = count }
end

local function buildWords(self)
	local level = Widgets.frame(self.front, "Level", SMITH.Shadow, 0.3)
	level.AnchorPoint = Vector2.new(0.5, 0)
	Widgets.round(level, 6)
	local word = Widgets.label(level, "Word", FONT.Stencil, 17, SMITH.TapeOpen)
	local line = Widgets.label(level, "Line", FONT.Body, 14, SMITH.Chalk)
	local slot = Widgets.frame(level, "Slot", SMITH.Chalk, 0.82)
	slot.AnchorPoint = Vector2.new(0, 1)
	local fill = Widgets.frame(slot, "Fill", SMITH.TapeOpen, 0)
	self.level = { holder = level, word = word, line = line, slot = slot, fill = fill }

	-- What a player is told, for a moment: a strip of paper under the clock.
	local say = Paper.tape(self.front, "Say", 20, -0.8)
	say.holder.ZIndex = 12
	say:show(false)
	self.say = say

	local note = Widgets.frame(self.front, "FirstNote", SMITH.Paper, 1)
	note.AnchorPoint = Vector2.new(0.5, 0.5)
	Paper.shadow(note, 2.4)
	local paper = Widgets.frame(note, "Paper", SMITH.Paper, 0)
	paper.Size = UDim2.fromScale(1, 1)
	paper.Rotation = 2.4
	Paper.aged(paper)
	local words = Paper.centred(paper, "Words", FONT.Stencil, 17, SMITH.Ink)
	words.Size = UDim2.new(1, -16, 1, -14)
	words.Position = UDim2.fromOffset(8, 12)
	words.TextWrapped = true
	words.Text = "PICK A TAPE.\nTAKE A PART OUT OF THE DRAWER.\nMAKE IT YOURS."
	local held = Widgets.frame(paper, "Tape", SMITH.Tape, 0.15)
	held.AnchorPoint = Vector2.new(0.5, 0.5)
	held.Position = UDim2.fromScale(0.5, 0)
	held.Size = UDim2.fromOffset(62, 20)
	held.Rotation = -4
	self.note = { holder = note, words = words }

	self.hint = chalk(self.front, "Hint", FONT.Heading, 18)
	self.hint.AnchorPoint = Vector2.new(0.5, 1)
	self.hint.TextXAlignment = Enum.TextXAlignment.Center

	-- The keys, at the foot of a screen that has keys.
	self.help = Widgets.frame(self.front, "Help", SMITH.Shadow, 1)
	self.signs = {}
	for index = 1, 6 do
		local sign = Widgets.keySign(self.help, "Key" .. index)
		local label = chalk(self.help, "Word" .. index, FONT.Body, 15)
		self.signs[index] = { sign = sign, label = label }
	end
end

--[[ `on` is what is done with a press: back(), look(), board(), step(by), page(by), place(name), item(index),
     grab(index) -> boolean, drag(index, at), drop(index, at), gun(index), main(), typed(text),
     typing(on, enter?), turn(way), held(on). ]]
-- The screen by itself, off and with nothing in it: `new` fills it when it is first sat down at (UI/Later).
function Glass.screen(trove: any): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = "FL_Gunsmith"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = UITheme.DisplayOrder.Settings
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = false
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	trove:add(gui)
	return gui
end

function Glass.new(gui: ScreenGui, trove: any, on: any)
	local layer = ScaleLayer.new(gui, "Scaled")

	--[[ Nothing of the bench is pressed but through a tape or a tag, and a press beside them must not reach the
	     round behind. The whole glass catches it, and turns the gun with it while that is held up. ]]
	local catch = Widgets.scrim(layer, 1)
	catch.Name = "Catch"
	local front = Widgets.frame(layer, "Front", SMITH.Paper, 1)
	front.Size = UDim2.fromScale(1, 1)
	-- It lies over that glass, and on a touch screen a finger is given to what is on top: it catches as well.
	front.Active = true
	local dark = Widgets.frame(layer, "Dark", COLOR.Background, 1)
	dark.Size = UDim2.fromScale(1, 1)
	dark.ZIndex = 5
	dark.Visible = false
	SafeArea.cover(dark)

	local self = setmetatable({
		gui = gui,
		front = front,
		dark = dark,
		wide = 1600,
		tall = 900,
		factor = 1,
		compact = false,
		touch = false,
		deaf = -1,
		pages = 1,
		model = nil,
		tapes = {},
		lines = {},
		places = {},
		keyboard = 0,
		saidUntil = 0,
		dirty = true,
	}, Glass)

	self.board = Clipboard.new(front, trove)
	self.target = Target.new(front)
	for index, slot in GunsmithConfig.Slots do
		local line = Widgets.frame(front, "Pointer", SMITH.Chalk, 0.35)
		line.AnchorPoint = Vector2.new(0.5, 0.5)
		line.Visible = false
		self.lines[slot] = line
		self.tapes[slot] = Paper.tape(
			front,
			slot,
			SMITH.Word,
			((index * 7) % 5 - 2) * 0.5 * SMITH.Crook,
			trove,
			function()
				on.place(slot)
			end
		)
	end
	for index, place in SHELF do
		self.tapes[place] = Paper.tape(front, place, 20, (index - 2) * 1.3, trove, function()
			on.place(place)
		end)
	end
	buildDrawer(self, trove, on)
	buildBoard(self, trove, on)
	buildName(self, trove, on)
	buildWords(self)

	self.back = Paper.tape(front, "Back", 23, -2, trove, function()
		on.back()
	end)
	self.look = Paper.tape(front, "Look", 17, 1.4, trove, function()
		on.look()
	end)
	buildTag(self, trove, on)
	buildMoney(self)

	local main = Widgets.button(front, "Main")
	Widgets.round(Paper.shadow(main, 0, 6), 6)
	local face = Widgets.frame(main, "Face", SMITH.TapeOpen, 0)
	face.Size = UDim2.fromScale(1, 1)
	Widgets.edge(face, 6, SMITH.Ink, 2)
	local word = Paper.centred(face, "Word", FONT.Stencil, 26, SMITH.Ink)
	word.Size = UDim2.fromScale(1, 1)
	local note = chalk(front, "MainNote", FONT.Body, 14)
	note.TextWrapped = true
	note.TextXAlignment = Enum.TextXAlignment.Center
	note.TextYAlignment = Enum.TextYAlignment.Top
	self.main = { button = main, face = face, word = word, note = note }
	trove:connect(main.Activated, function()
		on.main()
	end)
	Widgets.press(trove, main, function(down: boolean)
		face.Position = UDim2.fromOffset(0, if down then 3 else 0)
	end)

	-- A hand on the gun that is held up. A mouse gets to both of these, a finger to one of them.
	local grip: InputObject? = nil
	local last = Vector2.zero
	for _, glass in { catch, front } :: { GuiObject } do
		trove:connect(glass.InputBegan, function(input: InputObject)
			local kind = input.UserInputType
			if kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch then
				grip, last = input, Vector2.new(input.Position.X, input.Position.Y)
			end
		end)
	end
	trove:connect(UserInputService.InputChanged, function(input: InputObject)
		if
			grip
			and gui.Enabled
			and (input == grip or input.UserInputType == Enum.UserInputType.MouseMovement)
		then
			local now = Vector2.new(input.Position.X, input.Position.Y)
			on.turn(now - last)
			last = now
		end
	end)
	trove:connect(UserInputService.InputEnded, function(input: InputObject)
		if grip and (input == grip or input.UserInputType == Enum.UserInputType.MouseButton1) then
			grip = nil
		end
	end)
	return self
end

-- ── the places on the glass ─────────────────────────────────────────────────

--[[ Puts down what has a place of its own, for the screen there is. Everything is in reference pixels from
     the corner of the safe area. ]]
function Glass.layout(self, touch: boolean)
	local wide, tall = SafeArea.usable(self.gui)
	if wide <= 0 or tall <= 0 then
		return
	end
	local insets, edges = SafeArea.read(), SafeArea.edges()
	self.wide, self.tall = wide, tall
	self.factor = ScaleLayer.getFactor()
	self.edges = edges
	self.touch = touch
	local compact = tall < SMITH.Compact or wide < SMITH.Narrow
	self.compact = compact
	local side = math.max(if compact then 12 else math.clamp(wide * 0.016, 18, 28), insets.titleSafeX)
	local top = math.max(if compact then 6 else 14, insets.titleSafeY)
	self.side = side
	-- A phone's home bar lies over the last bit of the glass, whether it says so or not.
	self.foot = if compact then math.min(tall - 4, 488) else tall - math.max(12, insets.titleSafeY)
	local clock = SMITH.ClockWide * 0.5
	local bar, buttons = insets.top, insets.left

	-- ── the right side: money, sheet, button, target ──
	local sheet = SMITH.Sheet
	local pane = if compact then sheet.CompactWide else sheet.Wide
	local high = if compact then sheet.CompactTall else sheet.Tall
	local right = wide - side
	local left = right - pane
	self.pane = left
	local moneyWide = if compact then 146 else 158
	local each = if compact then 28 else 38
	for index, kind in { "Dollars", "Scrip" } do
		local tag = self.money[kind].tag
		tag.size = if compact then 17 else 22
		tag:set(tag.word.Text, nil, tag.look, each, moneyWide)
		tag.holder.Size = UDim2.fromOffset(moneyWide, each)
		self.places[kind .. "At"] = index
	end
	self.moneyWide, self.moneyTall, self.moneyTop = moneyWide, each, top
	local boardTop = top + each * 2 + (if compact then 5 else 14)
	self.board.holder.Position = UDim2.fromOffset(left, boardTop)
	self.board:layout(pane, high, compact)
	local mainTop = boardTop + high + (if compact then 9 else 18)
	local mainTall = if compact then SMITH.ButtonCompact else SMITH.Button
	self.main.button.Position = UDim2.fromOffset(left, mainTop)
	self.main.button.Size = UDim2.fromOffset(pane, mainTall)
	self.main.note.TextSize = if compact then 13 else 15
	self.main.note.Position = UDim2.fromOffset(left - (if compact then 6 else 0), mainTop + mainTall + 6)
	self.main.note.Size = UDim2.fromOffset(pane + (if compact then 12 else 0), if compact then 32 else 40)
	local rest = tall - 18 - (mainTop + mainTall + 50)
	self.hasTarget = not compact and rest >= 170
	if self.hasTarget then
		local square = math.min(SMITH.Target, rest)
		self.target.paper.Position = UDim2.fromOffset(left + pane * 0.5, mainTop + mainTall + 50)
		self.target.paper.Rotation = -1.2
		self.target:layout(square)
	end

	-- ── the left side: the way back, and a look at it ──
	local backTop = math.max(if compact then 82 else 0, bar + (if compact then 4 else 12))
	self.back.size = if compact then 21 else 24
	self.back:set("< BACK", nil, "plain", if compact then 56 else 54, if compact then 120 else 132)
	self.backTop = backTop
	self.back.holder.Position = UDim2.fromOffset(side + self.back.wide * 0.5, backTop + self.back.tall * 0.5)
	self.look:set("LOOK AT IT", nil, "offer", 44, if compact then 112 else 124)
	-- Under the way back; on a phone a long gun's muzzle lies there, so in the corner below.
	self.look.holder.Position = UDim2.fromOffset(
		side + self.look.wide * 0.5,
		if compact
			then self.foot - self.look.holder.Size.Y.Offset * 0.5
			else backTop + self.back.tall + 10 + self.look.holder.Size.Y.Offset * 0.5
	)

	-- ── the gun's tag, beside the clock ──
	local tag = self.tag
	local from, to
	if compact then
		from, to = wide * 0.5 + clock + 3, right - moneyWide - 8
	else
		to = wide * 0.5 - clock - 12
		from = math.max(to - 300, if bar > 0 then buttons + 14 else side)
	end
	local room = to - from
	local arrows = room >= 186
	local tagTall = if compact then 52 else 54
	tag.holder.Position = UDim2.fromOffset(from, top)
	tag.holder.Size = UDim2.fromOffset(room, tagTall)
	local arm = if arrows then SMITH.Tap else 0
	tag.arrows = arrows
	tag.paper.Position = UDim2.fromOffset(arm * 0.55, 0)
	tag.paper.Size = UDim2.new(1, -arm * 1.1, 1, 0)
	tag.button.Position = UDim2.fromOffset(arm, 0)
	tag.button.Size = UDim2.new(1, -arm * 2, 1, 0)
	Widgets.reach(tag.button, 0, math.max(UITheme.Panel.Thumb - tagTall, 0))
	tag.room = room - arm * 2 - 6
	for step, arrow in { [-1] = tag.before, [1] = tag.after } do
		arrow:set(if step < 0 then "<" else ">", nil, "plain", tagTall - 8, 44)
		arrow.holder.Position = UDim2.new(if step < 0 then 0 else 1, -step * SMITH.Tap * 0.5, 0.5, 0)
	end

	self.hint.Size = UDim2.fromOffset(500, 24)
	self.dirty = true
	if self.model then
		self:draw(self.model)
	end
end

--[[ The part of the glass a station has to itself, in real pixels from the corner of the whole picture (which
     on a phone with a notch reaches past the safe area), and that picture's size. ]]
function Glass.free(self, station: string): (any, number, number)
	local factor, edges = self.factor, self.edges
	local left, right, top, foot = self.side - 4, self.pane - (if self.compact then 10 else 22), 0, self.foot
	if station == "Home" then
		-- The shelf may run up under the clock; what is written on it may not.
		top = if self.compact then 30 else 74
		foot = self.foot - (if self.touch then 0 else 34)
	elseif station == "Slot" then
		top = if self.compact then 22 else 78
		foot = self.foot - (if self.compact then 0 elseif self.touch then 8 else 38)
	elseif station == "Name" then
		top = if self.compact then 60 else 90
		foot = if self.keyboard > 0
			then self.keyboard - 76
			else self.foot - (if self.compact then 90 else 150)
	elseif station == "Look" then
		right = self.wide - self.side
		top = if self.compact then 64 else 90
		foot = self.foot - 40
	elseif station == "Board" then
		right = self.wide - self.side
		top = if self.compact then 62 else 80
		foot = self.foot - (if self.compact then 2 else 44)
	end
	return {
		left = (left + edges.left) * factor,
		right = (right + edges.left) * factor,
		top = (top + edges.top) * factor,
		bottom = (foot + edges.top) * factor,
	},
		(self.wide + edges.left + edges.right) * factor,
		(self.tall + edges.top + edges.bottom) * factor
end

-- ── drawing it ──────────────────────────────────────────────────────────────

local BUTTONS = {
	go = { SMITH.TapeOpen, SMITH.Ink, 0 },
	offer = { SMITH.Paper, SMITH.Ink, 0 },
	quiet = { SMITH.PaperFar, SMITH.Ink, 0.12 },
}

function Glass.drawMain(self, button: any?)
	local main = self.main
	main.button.Visible = button ~= nil
	main.note.Visible = button ~= nil and button.note ~= nil and button.note ~= ""
	if not button then
		return
	end
	local look = BUTTONS[button.look]
	main.face.BackgroundColor3 = look[1]
	main.face.BackgroundTransparency = look[3]
	main.word.TextColor3 = look[2]
	main.word.Text = button.text
	local room = main.button.Size.X.Offset - 22
	local most = if self.compact then 24 else 28
	local ink = ShopTag.width(button.text, most, FONT.Stencil)
	main.word.TextSize = if ink > room then math.max(math.floor(most * room / ink), 13) else most
	main.word.Position = UDim2.fromOffset(0, math.floor(main.word.TextSize * 0.1))
	main.note.Text = button.note or ""
	local pressable = button.look ~= "quiet"
	main.button.Active, main.button.Selectable = pressable, pressable
end

local function drawTag(self, gun: any)
	local tag = self.tag
	local most = if self.compact then 22 else 30
	tag.word.Text = gun.name
	local ink = ShopTag.width(gun.name, most, FONT.Stencil)
	tag.word.TextSize = if ink > tag.room then math.max(math.floor(most * tag.room / ink), 12) else most
	local two = gun.under ~= ""
	tag.under.Text = gun.under
	tag.under.Visible = two
	tag.under.TextSize = if ShopTag.width(gun.under, 13, FONT.Body) > tag.room then 12 else 13
	tag.word.Position = UDim2.fromOffset(0, math.floor(tag.word.TextSize * 0.1) + (if two then 2 else 0))
	tag.word.Size = UDim2.fromScale(1, if two then 0.6 else 1)
	tag.under.Position = UDim2.fromScale(0, 0.62)
	tag.under.Size = UDim2.new(1, 0, 0.32, 0)
	local arrows = tag.arrows and gun.more
	tag.before:show(arrows)
	tag.after:show(arrows)
	tag.holder.Visible = true
end

local function drawMoney(self, money: any)
	local front = money.top
	for _, kind in { "Dollars", "Scrip" } do
		local entry = self.money[kind]
		local over = kind == front
		-- The one that is needed lies on top and is as light as paper gets; the other hangs under it.
		local row = if over then 0 else 1
		entry.tag:paint(if over then "offer" else "far")
		entry.tag.holder.ZIndex = if over then 3 else 2
		entry.tag.holder.Position = UDim2.fromOffset(
			self.wide - self.side - self.moneyWide * 0.5,
			self.moneyTop + self.moneyTall * (row + 0.5) + row * 2
		)
	end
end

-- The number each purse shows. `roll` lets it run there.
function Glass.pay(self, dollars: number, coins: number, roll: boolean?)
	for kind, value in { Dollars = dollars, Scrip = coins } do
		local entry = self.money[kind]
		if roll then
			entry.roll:roll(value)
		else
			entry.roll:write(value)
		end
	end
end

local function drawItems(self, model: any)
	local shown = model.view == "Drawer"
	for index, cell in self.cells do
		local item = if shown then model.items[index] else nil
		cell.item = item
		cell.button.Visible = item ~= nil and self.drawerOut == true
		cell.tag.holder.Visible = cell.button.Visible
		if item then
			cell.tag:news(item.news == true)
		end
	end
	local pager = self.pager
	local more = (shown or model.view == "Board") and model.pages > 1
	self.pages = if shown then model.pages else 1
	pager.before:show(more)
	pager.after:show(more)
	pager.says.Visible = more
	pager.says.Text = string.format("%d OF %d", model.page, model.pages)
end

local function drawBoard(self, model: any)
	local shown = model.view == "Board"
	for index, hook in self.hooks do
		local gun = if shown then model.guns[index] else nil
		hook.gun = gun
		hook.button.Visible = gun ~= nil
		hook.button.Active = gun ~= nil and gun.mine
		hook.button.Selectable = gun ~= nil and gun.mine
		hook.tag.holder.Visible = gun ~= nil
		local wants = if gun and gun.bare then gun.id else ""
		if hook.drawn ~= wants then
			hook.drawn = wants
			if hook.outline then
				hook.outline:Destroy()
				hook.outline = nil
			end
		end
	end
end

local function drawName(self, model: any)
	local shown = model.view == "Name"
	self.label.holder.Visible = shown
	self.label.count.Visible = shown
	if shown then
		self.label.count.Text = model.name.count
		self.label.box.TextEditable = model.name.open
		-- A phone shows no keys for a tape that is shut, so it must not ask to be typed on.
		self.label.box.PlaceholderText = if model.name.open then "TAP AND TYPE A NAME" else model.name.shut
	end
end

local HELP_GAP, HELP_WORD = 6, 18
function Glass.drawHelp(self, help: { { string } }?)
	local shown = help ~= nil and not self.touch
	self.help.Visible = shown
	if not shown then
		return
	end
	local x = 0
	for index, each in self.signs do
		local entry = (help :: any)[index]
		each.sign.box.Visible = entry ~= nil
		each.label.Visible = entry ~= nil
		if entry then
			local wide = each.sign.say(entry[1])
			each.sign.box.Position = UDim2.fromOffset(x, 0)
			x += wide + HELP_GAP
			each.label.Text = entry[2]
			local long = ShopTag.width(entry[2], 15, FONT.Body)
			each.label.Position = UDim2.fromOffset(x, 0)
			each.label.Size = UDim2.fromOffset(long + 2, UITheme.Layout.KeySignHeight)
			x += long + HELP_WORD
		end
	end
	local tall = UITheme.Layout.KeySignHeight
	self.help.Size = UDim2.fromOffset(x, tall)
	self.help.Position = UDim2.fromOffset(self.side + 2, self.tall - tall - 10)
end

--[[ Draws a state of the bench. What is in `model` is written down in UI/GunsmithController (`modelOf`). ]]
function Glass.draw(self, model: any)
	self.model = model
	local home = model.view == "Home"
	local drawer = model.view == "Drawer"
	for _, slot in GunsmithConfig.Slots do
		local entry = model.slots[slot]
		local tape = self.tapes[slot]
		-- While paint or a charm is looked for the gun is what one looks at, and on a phone always.
		local shown = entry ~= nil
			and (home or drawer and (entry.open or not self.compact and not model.looks))
		tape:show(shown)
		if shown then
			tape:set(
				entry.word,
				entry.line,
				if entry.open then "open" else "plain",
				SMITH.TapeTall,
				nil,
				SMITH.TapeLeast,
				SMITH.TapeMost
			)
			tape:news(entry.news == true)
		end
		tape.on = shown
	end
	for _, place in SHELF do
		local entry = model.shelf[place]
		local tape = self.tapes[place]
		tape.on = entry.shown and home or drawer and entry.open
		tape:show(tape.on)
		tape:set(
			entry.word,
			nil,
			if entry.open then "open" else "plain",
			if entry.open then 46 else 40,
			nil,
			76,
			170
		)
		tape:news(entry.news == true)
	end
	drawItems(self, model)
	drawBoard(self, model)
	drawName(self, model)
	drawTag(self, model.gun)
	drawMoney(self, model.money)
	self:drawMain(model.button)
	self:drawHelp(model.help)

	local sheet = model.sheet
	self.board.holder.Visible = sheet ~= nil
	self.target.paper.Visible = self.hasTarget
		and sheet ~= nil
		and sheet.kind == "Shoots"
		and model.view ~= "Name"
	if sheet and sheet.kind == "Shoots" then
		self.board:shoots(sheet.weaponId, sheet.plain, sheet.before, sheet.after, sheet.against)
		if self.hasTarget then
			self.target:draw(sheet.weaponId, sheet.plain, sheet.before, sheet.after)
		end
	elseif sheet then
		self.board:marks(sheet.level, sheet.share, sheet.picked, sheet.mine, sheet.purse)
	end

	--[[ With a drawer open the gun lies high on a phone, and its muzzle would be under the way back. Beside the
	     block there is room for it. And on the board there is a gun up there, and only the shelf at the foot. ]]
	local back = self.backTop
	if self.compact and drawer then
		back = 200
	elseif self.compact and model.view == "Board" then
		back = self.foot - self.back.tall
	end
	self.back.holder.Position =
		UDim2.fromOffset(self.side + self.back.wide * 0.5, back + self.back.tall * 0.5)
	self.back:show(true)
	self.look:show(home and model.canLook)
	local level = self.level
	level.holder.Visible = false
	if model.level then
		level.word.Text = model.level.word
		level.line.Text = model.level.line
		local word = ShopTag.width(model.level.word, 17, FONT.Stencil)
		local room = if self.compact then 300 else 420
		local small = 14
		local line = ShopTag.width(model.level.line, small, FONT.Body)
		if word + line + 34 > room then
			small = math.max(math.floor(small * (room - word - 34) / line), 12)
			line = math.min(ShopTag.width(model.level.line, small, FONT.Body), room - word - 34)
		end
		level.line.TextSize = small
		local wide = word + line + 34
		-- Not where there is no room for it, on a screen that is held upright. The sheet says the level too.
		local from = self:_levelFrom()
		level.holder.Visible = home and self.pane - 8 - from >= wide
		level.holder.Size = UDim2.fromOffset(wide, 30)
		level.word.Position = UDim2.fromOffset(10, 2)
		level.word.Size = UDim2.fromOffset(word + 2, 24)
		level.line.Position = UDim2.fromOffset(word + 22, 0)
		level.line.Size = UDim2.fromOffset(line + 4, 25)
		level.slot.Position = UDim2.new(0, 8, 1, -3)
		level.slot.Size = UDim2.new(1, -16, 0, 3)
		level.fill.Size = UDim2.fromScale(math.clamp(model.level.share, 0, 1), 1)
	end
	self.note.holder.Visible = home and model.first == true
	self.note.holder.Size =
		UDim2.fromOffset(if self.compact then 196 else 300, if self.compact then 92 else 104)
	self.note.words.TextSize = if self.compact then 14 else 17
	self.hint.Visible = model.hint ~= nil and model.hint ~= ""
	self.hint.Text = model.hint or ""
	self.dirty = true
end

--[[ Tells a player something, for a moment: over the gun, and where that is no wider than a hand, over the
     sheet as well. ]]
function Glass.tell(self, text: string)
	local room = math.max(math.min(self.pane - 40, 620), math.min(self.wide - 24, 300))
	-- (Upright there is nothing under the bench, and the way back would be under the words.)
	local high = if self.tall > self.wide then self.foot + 40 elseif self.compact then 92 else 108
	self.say:set(text, nil, "offer", 38, nil, 120, room)
	self.say.holder.Position = UDim2.fromOffset(math.max(self.pane * 0.5, room * 0.5 + 12), high)
	self.say:show(true)
	self.saidUntil = os.clock() + SMITH.Say
end

-- ── what hangs over the bench ───────────────────────────────────────────────

local function overlap(a: any, b: any): (number, number)
	local x = (a.w + b.w) * 0.5 + APART - math.abs(a.x - b.x)
	local y = (a.h + b.h) * 0.5 + APART - math.abs(a.y - b.y)
	return x, y
end

--[[ Pushes them off one another and off what stands still, along whichever way is shorter: a few rounds of it,
     and never out of the free part of the glass. ]]
local function pushApart(list: { any }, still: { any }, room: any)
	for _ = 1, 14 do
		local moved = false
		for index, a in list do
			for other = index + 1, #list do
				local b = list[other]
				local x, y = overlap(a, b)
				if x > 0 and y > 0 then
					moved = true
					if x < y then
						local by = x * 0.5 * (if a.x < b.x then -1 else 1)
						a.x += by
						b.x -= by
					else
						local by = y * 0.5 * (if a.y < b.y then -1 else 1)
						a.y += by
						b.y -= by
					end
				end
			end
			for _, wall in still do
				local x, y = overlap(a, wall)
				if x > 0 and y > 0 then
					moved = true
					if x < y then
						a.x += x * (if a.x < wall.x then -1 else 1)
					else
						a.y += y * (if a.y < wall.y then -1 else 1)
					end
				end
			end
			a.x = math.clamp(
				a.x,
				room.left + a.w * 0.5,
				math.max(room.right - a.w * 0.5, room.left + a.w * 0.5)
			)
			a.y =
				math.clamp(a.y, room.top + a.h * 0.5, math.max(room.bottom - a.h * 0.5, room.top + a.h * 0.5))
		end
		if not moved then
			break
		end
	end
end

local function rectOf(object: GuiObject): any
	local size, at, anchor = object.Size, object.Position, object.AnchorPoint
	local w, h = size.X.Offset, size.Y.Offset
	return { x = at.X.Offset + (0.5 - anchor.X) * w, y = at.Y.Offset + (0.5 - anchor.Y) * h, w = w, h = h }
end

--[[ The tags of what is in the drawer, and the two arrows over it. What they take is not the tapes' any more:
     the arrows go into `walls`, and `room` ends where the drawer begins. ]]
function Glass._drawer(self, scene: any, see: (Vector3) -> Vector2, room: any, walls: { any })
	local compact = self.compact
	self.drawerOut = scene:isDrawerOut()
	local lowest = self.foot - (if compact then 4 elseif self.touch then 6 else 40)
	local rightmost, highest = 0, math.huge
	for index, cell in self.cells do
		local item = cell.item
		local shown = item ~= nil and self.drawerOut
		cell.button.Visible = shown
		cell.tag.holder.Visible = shown
		if item then
			local corners, tagAt = scene:compartment(index)
			local farLeft, farRight = see(corners[1]), see(corners[2])
			local nearRight, nearLeft = see(corners[3]), see(corners[4])
			-- A compartment is narrower at the back than in front: as wide as it is where the thing lies.
			local left, right = (farLeft.X + nearLeft.X * 2) / 3, (farRight.X + nearRight.X * 2) / 3
			local top, foot = farLeft.Y, nearLeft.Y
			rightmost, highest = math.max(rightmost, right), math.min(highest, top)
			foot = math.min(foot, lowest)
			cell.button.Position = UDim2.fromOffset(left + 2, top)
			cell.button.Size = UDim2.fromOffset(right - left - 4, foot - top)
			local wide = math.min(right - left - 12, if compact then 150 else 196)
			local tall = if compact then (if item.near then 54 else 48) else (if item.near then 68 else 60)
			cell.tag:set(item.name, item.price, item.look, wide, tall, item.near, item.brief)
			local at = see(tagAt)
			cell.tag.holder.Position = UDim2.fromOffset(at.X, math.min(at.Y + tall * 0.5, lowest))
		end
	end
	if self.pager.before.holder.Visible then
		-- On the bench's edge over the drawer, at its right end.
		local y = math.max(highest - 40, 90)
		local x = math.min(rightmost, room.right) - 34
		self:_page(x, y)
		-- From the one arrow to the other, with the count between them.
		table.insert(walls, { x = x - 62, y = y, w = 124 + SMITH.Tap, h = SMITH.Tap })
	end
	room.bottom = math.min(room.bottom, highest - 4)
end

-- Where the gun's level may begin: on a phone, beside the way to look at the gun.
function Glass._levelFrom(self): number
	return self.side + (if self.compact and self.look.holder.Visible then self.look.wide + 12 else 0)
end

--[[ Puts what belongs to the bench where the bench is now. `scene` answers where; `drawerOut` whether what is
     in the drawer can be seen. Called while anything moves, and once after every draw. ]]
function Glass.follow(self, scene: any)
	local camera = Workspace.CurrentCamera
	local model = self.model
	if not camera or not model or not self.edges then
		return
	end
	self.dirty = false
	local factor = self.factor
	local function onGlass(point: Vector3): Vector2
		local at = camera:WorldToViewportPoint(point)
		return Vector2.new(at.X / factor, at.Y / factor)
	end
	local compact = self.compact
	local walls = { rectOf(self.back.holder), rectOf(self.tag.holder) }
	table.insert(
		walls,
		{ x = self.wide * 0.5, y = SMITH.ClockTall * 0.5, w = SMITH.ClockWide, h = SMITH.ClockTall }
	)
	if self.look.holder.Visible then
		table.insert(walls, rectOf(self.look.holder))
	end
	local room = {
		left = self.side,
		right = if model.view == "Board" then self.wide - self.side else self.pane - 8,
		top = if compact then 64 else 66,
		bottom = self.foot,
	}
	if self.level.holder.Visible then
		local at = onGlass(scene:point("Block"))
		local size = self.level.holder.Size
		local first = self:_levelFrom() + size.X.Offset * 0.5
		local x = math.clamp(at.X, first, math.max(room.right - size.X.Offset * 0.5, first))
		local y = math.min(at.Y + 8, self.foot - size.Y.Offset - (if self.touch then 0 else 36))
		self.level.holder.Position = UDim2.fromOffset(x, y)
		table.insert(walls, rectOf(self.level.holder))
	end
	if self.note.holder.Visible then
		-- Before the tapes, so that they keep off it.
		local at = onGlass(scene:point("Mat") + Vector3.new(2.3, 0, 2.05))
		local size = self.note.holder.Size
		self.note.holder.Position = UDim2.fromOffset(
			math.min(if compact then self.wide else at.X, room.right - size.X.Offset * 0.5 - 8),
			math.min(at.Y, self.foot - size.Y.Offset * 0.5 - 8)
		)
		table.insert(walls, rectOf(self.note.holder))
	end

	if model.view == "Drawer" then
		self:_drawer(scene, onGlass, room, walls)
	end

	-- ── the tapes ──
	local list = {}
	for name, tape in self.tapes do
		if tape.on then
			local point = onGlass(scene:point(name))
			local likes = LIKES[name]
			local entry = {
				tape = tape,
				name = name,
				from = point,
				x = point.X + likes.X,
				y = point.Y + likes.Y,
				w = tape.holder.Size.X.Offset,
				h = tape.holder.Size.Y.Offset,
			}
			local open = tape.look == "open"
			if model.view == "Drawer" and table.find(SHELF, name) then
				-- Its shelf is out of sight: the one that is open lies over the mat instead.
				local at = onGlass(scene:point("Mat") + Vector3.new(if compact then 0.62 else 0.9, 0, 1.95))
				entry.from = nil
				entry.x, entry.y = at.X, at.Y
			elseif open and compact then
				-- One gun as wide as a hand: the open tape lies on the wood under it, and nothing is over the gun.
				local at = onGlass(scene:point("Mat") + Vector3.new(1.35, 0, 1.95))
				entry.from = nil
				entry.x, entry.y = at.X, at.Y
			elseif open and name == "Sight" then
				-- Over the sight there is no room beside the top edge: to the left of it, where the barrel is.
				entry.x, entry.y = point.X - 170, point.Y - 14
			elseif name == "Sight" and model.view == "Home" then
				-- A tall gun's sight comes near the shelf, and beyond the shelf's tapes its own names nothing.
				local shelf = onGlass(scene:point("Charm")).Y + 46 + APART
				-- (A little too near is only pushed.)
				if entry.y < shelf - 24 then
					entry.x, entry.y = point.X - 128, math.max(point.Y, shelf)
				end
			end
			table.insert(list, entry)
		end
	end
	-- Always in the same order, or two of them trade places while the camera glides.
	table.sort(list, function(a, b)
		return a.name < b.name
	end)
	pushApart(list, walls, room)
	for _, entry in list do
		entry.tape.holder.Position = UDim2.fromOffset(entry.x, entry.y)
		local line = self.lines[entry.name]
		if line then
			local way = Vector2.new(entry.x, entry.y) - (entry.from or Vector2.new(entry.x, entry.y))
			-- From the thing to the edge of its tape.
			local reach = way.Magnitude - math.min(entry.tape.wide * 0.5, 26)
			line.Visible = reach > 18
			if line.Visible then
				local unit = way.Unit
				local middle = entry.from + unit * reach * 0.5
				line.Position = UDim2.fromOffset(middle.X, middle.Y)
				line.Size = UDim2.fromOffset(reach, 2)
				line.Rotation = math.deg(math.atan2(unit.Y, unit.X))
			end
		end
	end
	for name, line in self.lines do
		if not self.tapes[name].on then
			line.Visible = false
		end
	end

	if model.view == "Board" then
		local places, wide, tall = scene:hooks()
		local frame = GunsmithConfig.Bench.At
		for index, hook in self.hooks do
			local gun = hook.gun
			if gun and places[index] then
				local at = onGlass(frame * places[index])
				local corner = onGlass(frame * (places[index] + Vector3.new(wide * 0.5, tall * 0.5, 0)))
				local w, h = math.abs(corner.X - at.X) * 2, math.abs(corner.Y - at.Y) * 2
				-- Not under the gun's name and the money at the top.
				local over = math.max(at.Y - h * 0.5 + 4, if compact then 64 else 0)
				-- (On a phone the way back and the arrows are at the foot.)
				local below =
					math.min(at.Y + h * 0.5 - 4, if compact then self.foot - SMITH.Tap - 4 else math.huge)
				hook.button.Position = UDim2.fromOffset(at.X, (over + below) * 0.5)
				hook.button.Size = UDim2.fromOffset(math.min(w - 10, 420), below - over)
				local under = if compact then 48 else 54
				hook.tag:set(
					gun.name,
					gun.line,
					if gun.on then "picked" elseif gun.mine then "plain" else "far",
					math.min(w - 30, 190),
					under,
					nil
				)
				hook.tag:news(gun.news == true)
				hook.tag.holder.Position = UDim2.fromOffset(at.X, at.Y + h * 0.5 - 6)
				if gun.bare then
					if not hook.outline then
						local definition = WeaponConfig.get(gun.id)
						hook.outline = GunOutline.build(
							self.front,
							gun.id,
							if definition then definition.class else nil,
							w * 0.62,
							h * 0.4
						)
						hook.outline.AnchorPoint = Vector2.new(0.5, 0.5)
						hook.outline.ZIndex = 0
						--[[ Painted on this wall, in what this wall is painted with where it is dark, and the
						     other way round than it is drawn: every gun here has its muzzle to the left. ]]
						local across = hook.outline.Size.X.Offset
						for _, piece in hook.outline:GetChildren() do
							if piece:IsA("GuiObject") then
								piece.BackgroundColor3 = SMITH.Painted
								piece.Position = UDim2.fromOffset(
									across - piece.Position.X.Offset - piece.Size.X.Offset,
									piece.Position.Y.Offset
								)
							end
						end
					end
					hook.outline.Position = UDim2.fromOffset(at.X, at.Y - h * 0.12)
				end
			end
		end
		if self.pager.before.holder.Visible then
			if compact then
				-- A phone has a gun up there. At its foot is only the shelf, and between the tags there is room.
				self:_page(self.wide * 0.5 + 62, self.foot - SMITH.Tap * 0.5)
			else
				self:_page(self.wide - self.side - 32, self.moneyTop + self.moneyTall * 2 + 34)
			end
		end
	elseif model.view == "Name" then
		local label = self.label
		local long = math.min(self.pane - self.side - 40, 460)
		local tall = if compact then 56 else 66
		-- On the front of the shut drawer, like the label it is, and over the keys of a phone while they are up.
		local y = if self.keyboard > 0
			then self.keyboard - tall * 0.5 - 8
			else math.min(onGlass(scene:point("Strip")).Y, self.foot - tall * 0.5 - 28)
		label.holder.Size = UDim2.fromOffset(long, tall)
		label.holder.Position = UDim2.fromOffset((self.pane + self.side) * 0.5, y)
		label.count.Size = UDim2.fromOffset(long, 18)
		label.count.Position = UDim2.fromOffset((self.pane + self.side) * 0.5, y + tall * 0.5 + 5)
		label.count.Visible = self.keyboard <= 0
		label.box.TextSize = if compact then 30 else 38
	end

	self.hint.Position = UDim2.fromOffset(self.wide * 0.5, self.foot - 4)
end

function Glass._page(self, x: number, y: number)
	local pager = self.pager
	for _, tape in { pager.before, pager.after } do
		tape:set(if tape == pager.before then "<" else ">", nil, "plain", 48, 52)
	end
	pager.after.holder.Position = UDim2.fromOffset(x, y)
	pager.says.Position = UDim2.fromOffset(x - 62, y)
	pager.says.Size = UDim2.fromOffset(64, 24)
	pager.before.holder.Position = UDim2.fromOffset(x - 124, y)
end

--[[ Whether that point (from the corner of the safe area, in real pixels) is over the gun, or near enough to that
     place on it to land there. ]]
function Glass.isOver(_self, scene: any, slot: string?, at: Vector2, within: number): boolean
	local camera = Workspace.CurrentCamera
	if not camera then
		return false
	end
	local reach = within * ScaleLayer.getFactor()
	if slot then
		local seen = camera:WorldToViewportPoint(scene:point(slot))
		if (Vector2.new(seen.X, seen.Y) - at).Magnitude <= reach then
			return true
		end
	end
	local one, other = scene:gunBox()
	local a, b = camera:WorldToViewportPoint(one), camera:WorldToViewportPoint(other)
	return at.X > math.min(a.X, b.X)
		and at.X < math.max(a.X, b.X)
		and at.Y > math.min(a.Y, b.Y) - reach * 0.4
		and at.Y < math.max(a.Y, b.Y) + reach * 0.4
end

-- The dark it opens and shuts in: 1 is black.
function Glass.dim(self, share: number)
	self.dark.Visible = share > 0.004
	self.dark.BackgroundTransparency = 1 - share
end

-- One frame: only what goes away by itself.
function Glass.step(self)
	if self.saidUntil > 0 and os.clock() > self.saidUntil then
		self.saidUntil = 0
		self.say:show(false)
	end
end

function Glass.settle(self)
	for _, entry in self.money do
		entry.roll:finish()
	end
	self.saidUntil = 0
	self.say:show(false)
	self.letGo()
	self.drawerOut = false
	for _, hook in self.hooks do
		if hook.outline then
			hook.outline:Destroy()
			hook.outline = nil
		end
		hook.drawn = ""
	end
end

function Glass.destroy(self)
	for _, entry in self.money do
		entry.roll:destroy()
	end
end

return Glass
