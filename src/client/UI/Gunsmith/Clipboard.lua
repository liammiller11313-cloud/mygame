--!nonstrict
--[[
	Clipboard — the board at the right with a sheet on it, and what is written on that.

	Three sheets. HOW IT SHOOTS: eight rows with a pencil bar each (Sheet), what would change drawn over what
	is. REACH IT, THEN BUY IT, while paint or a charm is looked for: those change nothing about how a gun
	shoots, so there stands what a gun is known by on its way up (GunsmithConfig.Marks), first how far the
	level is and then how much of the price is there, and what its levels pay.
	And on a phone, where there is no room for the paper target beside it, that hangs behind the sheet:
	the corner turns it over.

	Better is orange with an arrow up, worse is dark ink with an arrow down, on every screen.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AudioConfig = require(Shared.Config.AudioConfig)
local GunsmithConfig = require(Shared.Config.GunsmithConfig)
local ProgressionConfig = require(Shared.Config.ProgressionConfig)
local UITheme = require(Shared.Config.UITheme)

local ShopTag = require(script.Parent.Parent.ShopTag)
local Widgets = require(script.Parent.Parent.Widgets)
local Paper = require(script.Parent.Paper)
local Sheet = require(script.Parent.Sheet)
local Target = require(script.Parent.Target)

local FONT = UITheme.Font
local SMITH = UITheme.Gunsmith
local SIGN = ProgressionConfig.CurrencySymbol

local Clipboard = {}
Clipboard.__index = Clipboard

local TILT = 1.2

local MARKS = GunsmithConfig.Marks

local function makeRow(parent: Instance)
	local holder = Widgets.frame(parent, "Row", SMITH.Paper, 1)
	local word = Widgets.label(holder, "Word", FONT.Body, 14, SMITH.Ink)
	local value = Widgets.label(holder, "Value", FONT.Body, 14, SMITH.Ink)
	value.TextXAlignment = Enum.TextXAlignment.Right
	local arrow = Widgets.label(holder, "Arrow", FONT.Body, 12, SMITH.Better)
	arrow.TextXAlignment = Enum.TextXAlignment.Right
	arrow.AnchorPoint = Vector2.new(1, 0)
	local slot = Widgets.frame(holder, "Slot", SMITH.Rule, 0)
	local bar = Widgets.frame(slot, "Bar", SMITH.Pencil, 0)
	local change = Widgets.frame(slot, "Change", SMITH.Better, 0)
	change.ZIndex = 2
	return {
		holder = holder,
		word = word,
		value = value,
		arrow = arrow,
		slot = slot,
		bar = bar,
		change = change,
	}
end

--[[ `turned` is called when somebody turns the sheet over. ]]
function Clipboard.new(parent: Instance, trove: any)
	local holder = Widgets.frame(parent, "Clipboard", SMITH.Wood, 1)
	Widgets.round(Paper.shadow(holder, TILT, 8), 10)
	local board = Widgets.frame(holder, "Board", SMITH.Wood, 0)
	board.Rotation = TILT
	Widgets.edge(board, 10, SMITH.WoodEdge, 2)
	local paper = Widgets.frame(board, "Paper", SMITH.Paper, 0)
	Paper.aged(paper)
	local clip = Widgets.frame(board, "Clip", SMITH.Clip, 0)
	clip.AnchorPoint = Vector2.new(0.5, 0.5)
	clip.ZIndex = 5
	Widgets.edge(clip, 5, SMITH.ClipDark, 1.5)
	local steel = Instance.new("UIGradient")
	steel.Rotation = 90
	steel.Color = ColorSequence.new(Color3.new(1, 1, 1), SMITH.ClipDark)
	steel.Parent = clip
	local spring = Widgets.frame(clip, "Spring", SMITH.ClipDark, 0)
	spring.AnchorPoint = Vector2.new(0.5, 0.5)
	spring.Position = UDim2.fromScale(0.5, 0.5)
	spring.Size = UDim2.new(1, -18, 0, 4)
	spring.ZIndex = 6
	Widgets.round(spring)

	local title = Paper.centred(paper, "Title", FONT.Stencil, 21, SMITH.Ink)
	local under = Paper.centred(paper, "Under", FONT.Body, 13, SMITH.InkSoft)
	local sheet = Widgets.frame(paper, "Shoots", SMITH.Paper, 1)
	sheet.Size = UDim2.fromScale(1, 1)
	local rows = {}
	for index = 1, Sheet.Rows do
		rows[index] = makeRow(sheet)
	end
	local words = Widgets.label(sheet, "Words", FONT.Body, 13, SMITH.InkSoft)
	words.TextWrapped = true
	words.TextXAlignment = Enum.TextXAlignment.Center
	words.TextYAlignment = Enum.TextYAlignment.Center
	words.RichText = true

	local known = Widgets.frame(paper, "Marks", SMITH.Paper, 1)
	known.Size = UDim2.fromScale(1, 1)
	known.Visible = false
	local things = {}
	for index in MARKS do
		things[index] = makeRow(known)
	end
	local pays = Widgets.label(known, "Pays", FONT.Body, 13, SMITH.InkSoft)
	pays.TextWrapped = true
	pays.TextXAlignment = Enum.TextXAlignment.Center
	pays.RichText = true

	local self = setmetatable({
		holder = holder,
		board = board,
		paper = paper,
		clip = clip,
		title = title,
		under = under,
		sheet = sheet,
		rows = rows,
		words = words,
		known = known,
		things = things,
		pays = pays,
		behind = nil,
		corner = nil,
		turned = false,
		kind = "Shoots",
		compact = false,
	}, Clipboard)

	-- A bit of tape on its corner that turns it over, on a phone.
	local corner = Widgets.button(holder, "TurnOver")
	corner.AnchorPoint = Vector2.new(1, 1)
	corner.Position = UDim2.new(1, 0, 1, 4)
	corner.Size = UDim2.fromOffset(SMITH.Tap + 40, SMITH.Tap)
	corner.ZIndex = 8
	local bit = Paper.tape(corner, "Bit", 14, -3)
	bit:set("TURN OVER", nil, "plain", 26, 90)
	bit.holder.AnchorPoint = Vector2.new(0.5, 1)
	bit.holder.Size = UDim2.fromOffset(90, 26)
	bit.holder.Position = UDim2.new(0.5, 0, 1, -8)
	self.corner = corner
	trove:connect(corner.Activated, function()
		Widgets.heard(AudioConfig.UI.MenuPage)
		self:turn(not self.turned)
	end)
	Widgets.downOn(corner, bit.holder)
	return self
end

-- The board's size, whole, and what is on it.
function Clipboard.layout(self, wide: number, tall: number, compact: boolean)
	self.compact = compact
	self.holder.Size = UDim2.fromOffset(wide, tall)
	self.board.Size = UDim2.fromScale(1, 1)
	local edge = if compact then 7 else 12
	local top = if compact then 12 else 20
	self.paper.Position = UDim2.fromOffset(edge, top)
	self.paper.Size = UDim2.fromOffset(wide - edge * 2, tall - top - edge)
	self.clip.Position = UDim2.new(0.5, 0, 0, if compact then 6 else 12)
	self.clip.Size = UDim2.fromOffset(if compact then 70 else 104, if compact then 20 else 30)
	local across, high = wide - edge * 2, tall - top - edge
	local head = if compact then 9 else 18
	self.title.TextSize = if compact then 17 else 23
	self.title.Position = UDim2.fromOffset(0, head + 2)
	self.title.Size = UDim2.new(1, 0, 0, self.title.TextSize + 2)
	self.under.TextSize = if compact then 12 else 14
	self.under.Position = UDim2.fromOffset(4, head + self.title.TextSize + 2)
	self.under.Size = UDim2.new(1, -8, 0, 16)
	local begins = head + self.title.TextSize + 20
	local side = if compact then 10 else 18
	local foot = if compact then 44 else 58
	local function place(rows, share: number)
		local each = share / #rows
		for index, row in rows do
			row.holder.Position = UDim2.fromOffset(side, begins + (index - 1) * each)
			row.holder.Size = UDim2.fromOffset(across - side * 2, each)
			local size = if compact then 13 else 15
			local line = math.min(each - 9, size + 4)
			row.word.TextSize, row.value.TextSize = size, size
			row.word.Size = UDim2.new(0.62, 0, 0, line)
			row.value.AnchorPoint = Vector2.new(1, 0)
			row.value.Size = UDim2.new(0.62, 0, 0, line)
			row.arrow.Position = UDim2.new(1, 0, 0, 0)
			row.arrow.Size = UDim2.fromOffset(12, line)
			row.slot.Position = UDim2.fromOffset(0, line)
			row.slot.Size = UDim2.new(1, 0, 0, if compact then 5 else 7)
		end
	end
	place(self.rows, high - begins - foot)
	place(self.things, high - begins - foot)
	for _, label in { self.words, self.pays } do
		label.TextSize = if compact then 12 else 14
		label.AnchorPoint = Vector2.new(0, 1)
		label.Position = UDim2.new(0, side - 4, 1, -3)
		label.Size = UDim2.fromOffset(across - side * 2 + 8, foot - 4)
	end
	self.corner.Visible = compact
	if compact then
		-- Beside the corner, not under it.
		self.words.Size = UDim2.fromOffset(across - side - (SMITH.Tap + 26), foot - 4)
		self.words.TextXAlignment = Enum.TextXAlignment.Left
		if not self.behind then
			self.behind = Target.new(self.paper)
			self.behind.paper.BackgroundTransparency = 1
			self.behind.paper.Visible = false
		end
		self.behind.paper.Position = UDim2.new(0.5, 0, 0, begins - 6)
		self.behind:layout(math.min(across - 12, high - begins - 20))
		if self.shown then
			self.behind:draw(table.unpack(self.shown))
		end
	else
		self.words.TextXAlignment = Enum.TextXAlignment.Center
	end
	self:turn(self.turned and compact)
end

function Clipboard.turn(self, over: boolean)
	self.turned = over
	local shoots = self.kind == "Shoots"
	self.sheet.Visible = shoots and not over
	self.known.Visible = not shoots
	self.corner.Visible = self.compact and shoots
	if self.behind then
		self.behind.paper.Visible = shoots and over
	end
	self.title.Text = if not shoots
		then "REACH IT, THEN BUY IT"
		elseif over then "WHERE IT HITS"
		else "HOW IT SHOOTS"
	self:_fit()
end

function Clipboard._fit(self)
	local most = if self.compact then 17 else 23
	local room = self.paper.Size.X.Offset - 20
	local ink = ShopTag.width(self.title.Text, most, FONT.Stencil)
	self.title.TextSize = if ink > room then math.floor(most * room / ink) else most
end

local function ink(color: Color3): string
	return string.format(
		'<font color="rgb(%d,%d,%d)">',
		math.floor(color.R * 255 + 0.5),
		math.floor(color.G * 255 + 0.5),
		math.floor(color.B * 255 + 0.5)
	)
end
local GOOD, BAD = ink(SMITH.Better), ink(SMITH.Worse)

--[[ The gun as it is and as it would be. `against` says what stands under the title: what it is held
     against, or what would be put on. ]]
function Clipboard.shoots(self, weaponId: string, plain: any, before: any, after: any, against: string)
	self.kind = "Shoots"
	self.under.Text = against
	for index, row in Sheet.rows(before, after) do
		local draw = self.rows[index]
		draw.word.Text = row.word
		local color = if row.turn > 0 then SMITH.Better elseif row.turn < 0 then SMITH.Worse else SMITH.Ink
		draw.value.Text = if row.turn == 0 then row.after else row.before .. " > " .. row.after
		draw.value.TextColor3 = color
		draw.value.Position = UDim2.new(1, if row.turn == 0 then 0 else -14, 0, 0)
		draw.arrow.Visible = row.turn ~= 0
		draw.arrow.Text = if row.turn > 0 then "▲" else "▼"
		draw.arrow.TextColor3 = color
		local low, high = math.min(row.from, row.to), math.max(row.from, row.to)
		draw.bar.Size = UDim2.fromScale(if row.turn == 0 then row.from else low, 1)
		draw.change.Visible = row.turn ~= 0
		draw.change.Position = UDim2.fromScale(low, 0)
		draw.change.Size = UDim2.new(math.max(high - low, 0.012), 0, 1, 0)
		draw.change.BackgroundColor3 = color
		-- What would be lost is hatched out: still there to be seen, and going.
		draw.change.BackgroundTransparency = if row.turn < 0 then 0.35 else 0
	end
	local said = {}
	for _, word in Sheet.words(before, after) do
		if #said >= (if self.compact then 3 else 5) then
			break
		end
		table.insert(said, (if word.good then GOOD else BAD) .. word.text .. "</font>")
	end
	self.words.Text = table.concat(said, " · ")
	self.shown = { weaponId, plain, before, after }
	if self.behind then
		self.behind:draw(weaponId, plain, before, after)
	end
	self:turn(self.turned)
end

--[[ What a gun is known by, and what is still in the way of each: the level, and after that the price.
     `share` is how far the gun is into the level it is at, `mine` says which are bought, and `purse` is the
     Scrip there is, nil as long as nobody has said. ]]
function Clipboard.marks(
	self,
	level: number,
	share: number,
	picked: string?,
	mine: { [string]: boolean },
	purse: number?
)
	self.kind = "Marks"
	self.under.Text = "THIS GUN IS LEVEL " .. level
	local coming = false
	local before = 1
	for index, id in MARKS do
		local thing = GunsmithConfig.item(id) :: any
		local row = self.things[index]
		local open, has = level >= thing.level, mine[id] == true
		local enough = purse ~= nil and purse >= thing.price
		row.word.Text = thing.name
		row.value.Text = if not open
			then (if has then "YOURS · LEVEL " else "LEVEL ") .. thing.level
			elseif has then "YOURS"
			elseif purse and not enough then string.format("%s %d OF %d", SIGN, purse, thing.price)
			else string.format("%s%s %d", if enough then "BUY " else "", SIGN, thing.price)
		row.value.Position = UDim2.new(1, 0, 0, 0)
		row.arrow.Visible = false
		row.change.Visible = false
		row.word.TextColor3 = if picked == id then SMITH.Better else SMITH.Ink
		row.value.TextColor3 = if open then SMITH.Better else SMITH.InkSoft
		-- The one whose level is next is being filled in; those after it are empty. Once it is open the bar is
		-- the purse.
		local near = 0
		if open then
			near = if has or enough then 1 else (purse or 0) / thing.price
		elseif not coming then
			near = math.clamp((level + share - before) / math.max(thing.level - before, 1), 0, 1)
			coming = true
		end
		before = thing.level
		row.bar.Size = UDim2.fromScale(near, 1)
		row.bar.BackgroundColor3 = if open and near >= 1 then SMITH.Better else SMITH.Pencil
	end
	self.pays.Text = string.format(
		"EVERY LEVEL PAYS %s%s %d</font>, EVERY FIFTH %s%s %d</font>",
		GOOD,
		SIGN,
		GunsmithConfig.ScripPerLevel,
		GOOD,
		SIGN,
		GunsmithConfig.ScripEveryFifth
	)
	self:turn(false)
end

return Clipboard
