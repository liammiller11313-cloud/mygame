--!nonstrict
--[[
	Grid — the tiles of a page of INVENTORY, under headings, in a list that scrolls.

	A page says what is on it as a list of sections (`set`), again after every change, and what a tile of a section
	looks like is that section's own (a Maker). A tile that is still wanted is painted again and never made again, so
	that a sync in the middle of a press does not take the button from under the finger, and a controller's highlight
	stays where it is. Nothing is moved while the list and the width are what they were.

	── PICTURES ────────────────────────────────────────────────────────────────
	A gun or a charm is a ViewportFrame, which is a render pass whether anybody looks or not. So a Maker that has
	pictures is asked for one when its tile comes onto the screen and is told to let go when it leaves, or when the
	page does: one a frame, as on the shop's rack.

	── NOTHING HERE IS TURNED ──────────────────────────────────────────────────
	A list in Roblox cuts off what runs out of it only while that is square to the screen. The NEW flag, which lies
	crooked on a tape, lies straight on a tile.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Trove = require(Shared.Util.Trove)
local UITheme = require(Shared.Config.UITheme)

local GamepadFocus = require(script.Parent.Parent.GamepadFocus)
local Paper = require(script.Parent.Parent.Gunsmith.Paper)
local ScaleLayer = require(script.Parent.Parent.ScaleLayer)
local ShopTag = require(script.Parent.Parent.ShopTag)
local UiMotion = require(script.Parent.Parent.UiMotion)
local Widgets = require(script.Parent.Parent.Widgets)

local FONT = UITheme.Font
local SMITH = UITheme.Gunsmith
local PANEL = UITheme.Panel

local TILE = Color3.fromRGB(238, 231, 212)
-- One that is not theirs yet.
local TILE_FAR = Color3.fromRGB(206, 196, 168)
local PICKED = Color3.fromRGB(248, 240, 218)
local GLOW = UITheme.Color.AccentBright

local GAP = 7
-- A line is drawn outside its box, and the list cuts off what is outside itself.
local INSET = 3
-- How far past the edge of the list a tile still counts as on the screen.
local MARGIN = 40
local GLOWS = 1.6

--[[ What a section's tiles are. `least` is the narrowest one may be; they share the width there is. `picture` is
     only for a tile with something that costs a render pass, and hears whether it is to be there. ]]
export type Maker = {
	size: (wide: number, compact: boolean) -> (number, number),
	-- How the height follows from the width that came out of it, for a card.
	tall: ((across: number, compact: boolean) -> number)?,
	build: (tile: any) -> (),
	paint: (tile: any, thing: any, across: number, tall: number, compact: boolean) -> (),
	picture: ((tile: any, on: boolean) -> ())?,
	--[[ For tiles with something on them that lies crooked, which the list does not cut off: whether its edge goes
	     through this one now. ]]
	cut: ((tile: any, on: boolean) -> ())?,
	-- Whether the picture of this one is words, which the NEW in its corner would lie on.
	words: ((thing: any) -> boolean)?,
}

export type Section = {
	id: string,
	title: string?,
	-- A sentence under the heading.
	note: string?,
	things: { any },
	maker: Maker?,
}

local Grid = {}
Grid.__index = Grid

function Grid.new(parent: Instance, trove: any, onPick: (key: string, again: boolean) -> ())
	local list = Widgets.scroller(parent, "Things")
	list.ScrollBarImageColor3 = SMITH.InkSoft
	local self = setmetatable({
		list = list,
		onPick = onPick,
		trove = trove:add(Trove.new()),
		work = trove:add(Trove.new()),
		working = false,
		awake = false,
		sections = {} :: { Section },
		tiles = {} :: { [string]: any },
		-- The same, in the order they are in.
		order = {} :: { any },
		heads = {} :: { [string]: any },
		picked = nil :: string?,
		-- Which tiles have a flag.
		isNew = (function(_key: string): boolean
			return false
		end) :: (string) -> boolean,
		shape = "",
		wide = 0,
		tall = 0,
		compact = false,
	}, Grid)
	self.trove:connect(list:GetPropertyChangedSignal("CanvasPosition"), function()
		self:look()
	end)
	return self
end

-- ── a tile ──────────────────────────────────────────────────────────────────

local function dress(self: any, tile: any)
	local picked = self.picked == tile.key
	local have = tile.thing.have ~= false
	tile.face.BackgroundColor3 = if picked then PICKED elseif have then TILE else TILE_FAR
	tile.edge.Color = if picked then SMITH.Better elseif tile.over then SMITH.InkSoft else SMITH.Rule
	tile.edge.Thickness = if picked then 3 else 1.5
	local new = self.isNew(tile.key)
	if new and not tile.flag then
		-- In the corner over the picture. Where the picture is words, in the one under it, beside YOURS.
		local low = tile.maker.words ~= nil and tile.maker.words(tile.thing)
		local flag = Paper.flag(tile.face)
		flag.Rotation = 0
		flag.AnchorPoint = Vector2.new(1, if low then 1 else 0)
		flag.Position = if low then UDim2.new(1, -4, 1, -3) else UDim2.new(1, -4, 0, 4)
		tile.flag = flag
	end
	if tile.flag then
		tile.flag.Visible = new
	end
end

local function drop(tile: any)
	tile.trove:destroy()
	tile.button:Destroy()
end

local function make(self: any, thing: any, maker: Maker): any
	local button = Widgets.button(self.list, "Thing")
	button:SetAttribute("Key", thing.key)
	local face = Widgets.frame(button, "Face", TILE, 0)
	face.Position = UDim2.fromOffset(INSET, INSET)
	face.Size = UDim2.new(1, -INSET * 2, 1, -INSET * 2)
	Widgets.round(face, 5)
	local edge = Widgets.stroke(face, SMITH.Rule, 1.5)
	local tile = {
		key = thing.key,
		thing = thing,
		maker = maker,
		button = button,
		face = face,
		edge = edge,
		over = false,
		flag = nil :: Frame?,
		top = 0,
		tall = 0,
		shown = false,
		trove = Trove.new(),
	}
	maker.build(tile)
	tile.trove:connect(button.MouseEnter, function()
		tile.over = true
		dress(self, tile)
	end)
	tile.trove:connect(button.MouseLeave, function()
		tile.over = false
		dress(self, tile)
	end)
	tile.trove:connect(button.Activated, function()
		self.onPick(tile.key, self.picked == tile.key)
	end)
	--[[ With a controller the one that is highlighted is the one the strip is about: it is walked over and not
	     pressed, and A goes on to what can be done with it. ]]
	tile.trove:connect(button.SelectionGained, function()
		if self.picked ~= tile.key then
			self.onPick(tile.key, false)
		end
	end)
	tile.trove:add(function()
		if tile.shown and maker.picture then
			maker.picture(tile, false)
		end
	end)
	return tile
end

-- ── headings ────────────────────────────────────────────────────────────────

local function head(self: any, section: Section): any
	local found = self.heads[section.id]
	if found then
		return found
	end
	local holder = Widgets.frame(self.list, "Heading", SMITH.Paper, 1)
	local word = Widgets.label(holder, "Word", FONT.Stencil, 19, SMITH.Ink)
	local note = Widgets.label(holder, "Note", FONT.Body, 13, SMITH.InkSoft)
	note.TextWrapped = true
	note.TextYAlignment = Enum.TextYAlignment.Top
	local rule = Widgets.frame(holder, "Rule", SMITH.Rule, 0)
	found = { holder = holder, word = word, note = note, rule = rule }
	self.heads[section.id] = found
	return found
end

-- ── where everything goes ───────────────────────────────────────────────────

-- How many lines `text` takes at this width.
local function rowsOf(text: string, size: number, wide: number): number
	return math.max(math.ceil(ShopTag.width(text, size, FONT.Body) * 1.06 / math.max(wide, 1)), 1)
end

local function shapeOf(self: any): string
	local words = { string.format("%d %d %s", self.wide, self.tall, tostring(self.compact)) }
	for _, section in self.sections do
		table.insert(words, "#" .. section.id .. (section.title or "") .. (section.note or ""))
		for _, thing in section.things do
			table.insert(words, thing.key)
		end
	end
	return table.concat(words, "|")
end

local function place(self: any)
	local inside = self.wide - PANEL.ScrollBarWidth - 6
	if inside <= 0 then
		return
	end
	local y, index = 2, 0
	table.clear(self.order)
	for at, section in self.sections do
		index += 1
		local heading = head(self, section)
		local titled = section.title ~= nil
		local top = 0
		if at > 1 then
			y += if self.compact then 8 else 14
		end
		heading.word.Visible = titled
		heading.rule.Visible = titled
		if titled then
			heading.word.Text = section.title :: string
			heading.word.TextSize = if self.compact then 17 else 19
			heading.word.Position = UDim2.fromOffset(2, 2)
			heading.word.Size = UDim2.fromOffset(inside - 4, 22)
			heading.rule.Position = UDim2.fromOffset(2, 24)
			heading.rule.Size = UDim2.fromOffset(inside - 4, 1)
			top = 30
		end
		local note = section.note
		heading.note.Visible = note ~= nil
		if note then
			local rows = rowsOf(note, 14, inside - 8)
			heading.note.Text = note
			heading.note.TextSize = 14
			heading.note.Position = UDim2.fromOffset(4, top)
			heading.note.Size = UDim2.fromOffset(inside - 8, rows * 16 + 2)
			top += rows * 16 + 8
		end
		heading.holder.Position = UDim2.fromOffset(0, y)
		heading.holder.Size = UDim2.fromOffset(inside, top)
		heading.holder.LayoutOrder = index
		y += top

		local maker = section.maker
		if maker and #section.things > 0 then
			local least, high = maker.size(inside, self.compact)
			local columns = math.max(math.floor((inside + GAP) / (least + GAP)), 1)
			local across = math.floor((inside - GAP * (columns - 1)) / columns)
			if maker.tall then
				high = maker.tall(across, self.compact)
			end
			for number, thing in section.things do
				index += 1
				local tile = self.tiles[thing.key]
				local column = (number - 1) % columns
				tile.button.LayoutOrder = index
				tile.button.Position = UDim2.fromOffset(column * (across + GAP), y)
				tile.button.Size = UDim2.fromOffset(across, high)
				tile.top, tile.tall, tile.across = y, high, across
				table.insert(self.order, tile)
				if column == columns - 1 or number == #section.things then
					y += high + GAP
				end
			end
		end
	end
	self.list.CanvasSize = UDim2.fromOffset(0, y)
end

local function paint(self: any)
	for _, tile in self.order do
		tile.maker.paint(tile, tile.thing, tile.across - INSET * 2, tile.tall - INSET * 2, self.compact)
		dress(self, tile)
	end
end

--[[ What is on the page now. ]]
function Grid.set(self: any, sections: { Section })
	self.sections = sections
	local wanted: { [string]: boolean } = {}
	local heads: { [string]: boolean } = {}
	for _, section in sections do
		heads[section.id] = true
		for _, thing in section.things do
			wanted[thing.key] = true
			local tile = self.tiles[thing.key]
			if tile and tile.maker ~= section.maker then
				drop(tile)
				tile = nil
			end
			if tile then
				tile.thing = thing
			else
				self.tiles[thing.key] = make(self, thing, section.maker :: Maker)
				self.shape = ""
			end
		end
	end
	for key, tile in self.tiles do
		if not wanted[key] then
			drop(tile)
			self.tiles[key] = nil
		end
	end
	for id, heading in self.heads do
		if not heads[id] then
			heading.holder:Destroy()
			self.heads[id] = nil
		end
	end
	self:settle()
end

function Grid.settle(self: any)
	local shape = shapeOf(self)
	if shape ~= self.shape then
		self.shape = shape
		place(self)
	end
	paint(self)
	self:look()
end

function Grid.layout(self: any, wide: number, tall: number, compact: boolean)
	self.wide, self.tall, self.compact = wide, tall, compact
	self.list.Size = UDim2.fromOffset(wide, tall)
	self:settle()
end

-- ── the pictures ────────────────────────────────────────────────────────────

--[[ (Roblox does not say whether CanvasPosition is counted in the pixels of the glass or in the list's own, so what
     is seen by either count is on the screen. UI/ShopRack has found that out.) ]]
local function onScreen(self: any, tile: any): boolean
	local at = self.list.CanvasPosition.Y
	local real = at / math.max(ScaleLayer.getFactor(), 0.01)
	return tile.top + tile.tall > math.min(at, real) - MARGIN
		and tile.top < math.max(at, real) + self.tall + MARGIN
end

function Grid.look(self: any)
	if not self.awake then
		return
	end
	local wanting = false
	local at = self.list.CanvasPosition.Y
	local real = at / math.max(ScaleLayer.getFactor(), 0.01)
	for _, tile in self.order do
		if tile.maker.cut then
			local cut = tile.top < math.max(at, real) or tile.top + tile.tall > math.min(at, real) + self.tall
			if cut ~= tile.isCut then
				tile.isCut = cut
				tile.maker.cut(tile, cut)
			end
		end
		if tile.maker.picture then
			local seen = onScreen(self, tile)
			if seen and not tile.shown then
				wanting = true
			elseif not seen and tile.shown then
				tile.shown = false
				tile.maker.picture(tile, false)
			end
		end
	end
	if not wanting or self.working then
		return
	end
	self.working = true
	self.work:connect(RunService.RenderStepped, function()
		for _, tile in self.order do
			if tile.maker.picture and not tile.shown and onScreen(self, tile) then
				tile.shown = true
				tile.maker.picture(tile, true)
				return
			end
		end
		self.working = false
		self.work:clean()
	end)
end

function Grid.wake(self: any)
	self.awake = true
	self:look()
end

function Grid.rest(self: any)
	self.awake = false
	self.working = false
	self.work:clean()
	for _, tile in self.order do
		if tile.shown then
			tile.shown = false
			tile.maker.picture(tile, false)
		end
		tile.over = false
	end
end

-- ── picking ─────────────────────────────────────────────────────────────────

function Grid.pick(self: any, key: string?)
	self.picked = key
	for _, tile in self.order do
		dress(self, tile)
	end
end

function Grid.thing(self: any, key: string?): any
	local tile = if key then self.tiles[key] else nil
	return if tile then tile.thing else nil
end

function Grid.first(self: any): any
	return if self.order[1] then self.order[1].thing else nil
end

function Grid.button(self: any, key: string?): GuiButton?
	local tile = (if key then self.tiles[key] else nil) or self.order[1]
	return if tile then tile.button else nil
end

function Grid.top(self: any)
	self.list.CanvasPosition = Vector2.zero
end

-- Whether that one is whole on the screen with the list at its top.
function Grid.onTop(self: any, key: string): boolean
	local tile = self.tiles[key]
	return tile ~= nil and tile.top + tile.tall <= self.tall
end

-- Scrolls no more than it takes to have that one whole on the screen.
function Grid.reveal(self: any, key: string)
	local tile = self.tiles[key]
	if not tile then
		return
	end
	local at = self.list.CanvasPosition.Y
	local most = math.max(self.list.CanvasSize.Y.Offset - self.tall, 0)
	local low, high = tile.top + tile.tall + 8 - self.tall, math.max(tile.top - 34, 0)
	self.list.CanvasPosition = Vector2.new(0, ScaleLayer.scroll(at, low, high, most))
end

--[[ Something that has just come: its tile lights up and goes back. A color and not a movement, but under Reduce
     Motion the flag alone says it. ]]
function Grid.glow(self: any, keys: { string })
	if UiMotion.isReduced() then
		return
	end
	for _, key in keys do
		local tile = self.tiles[key]
		if not tile then
			continue
		end
		local light = Widgets.frame(tile.face, "Glow", GLOW, 0.25)
		light.Size = UDim2.fromScale(1, 1)
		light.ZIndex = 5
		Widgets.round(light, 5)
		local clock = 0
		local connection
		connection = RunService.RenderStepped:Connect(function(dt: number)
			clock += dt
			if clock >= GLOWS or not light.Parent then
				connection:Disconnect()
				light:Destroy()
				return
			end
			light.BackgroundTransparency = 0.25 + 0.75 * clock / GLOWS
		end)
		tile.trove:add(connection)
	end
end

-- Whether a controller is on one of the tiles.
function Grid.focus(self: any, key: string?)
	GamepadFocus.capture(self:button(key))
end

return Grid
