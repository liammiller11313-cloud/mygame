--!nonstrict
--[[
	ShopRack — the wall of guns: every one of a tab on its hook, by its own
	picture, with a price tag on a string or a stamp.

	It replaced a list of words. Somebody who has played this game for a month
	still does not know what an HK416D is, and knows at once which gun is the long
	one with the wooden stock.

	── HOW IT HANGS ─────────────────────────────────────────────────────────────
	Shelves, as many cells across as there is room for, under a painted sign for
	each class: SMGS, RIFLES, SHOTGUNS. Inside a class the cheap ones come first.
	A tab with one class (MELEE, PASSES) needs no sign and has none.

	The lamp is off to the right, over the counter, so a cell is a little lighter
	the nearer it hangs, and the picked one is lit up.

	── THE PICTURES, AND WHAT THEY COST ────────────────────────────────────────
	Each is UI/ItemIcon, the hotbar's own picture of the same model: a
	ViewportFrame, which is a render pass, and a clone of a gun. Twenty-five of
	those is not something to hand an iPad. So:

	  * a gun has a picture while its cell is on the screen, and lets it go when it
	    has been scrolled away;
	  * at most one is made in a frame, the nearest to the top first, so opening
	    the shop or flicking through it never stops the picture;
	  * all of them go when the shop closes.

	Until its picture is there a gun is its painted shadow on the board
	(UI/GunOutline), and one whose model this place does not have stays that way.
	So a rack that is filling up looks like a rack, and so does one with nothing.

	── NOTHING HERE IS TURNED ───────────────────────────────────────────────────
	Not a tag, not a stamp. A ScrollingFrame cuts off what runs out of it only
	while it is square to the screen; a tag hung crooked would be drawn over the
	tabs. The crooked ones are on the counter, which does not scroll.

	── WHAT IT DOES NOT KNOW ───────────────────────────────────────────────────
	Prices, ownership, money. The controller hands it, for each entry, what the
	paper says and in which look, and hears which one was pressed.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Trove = require(Shared.Util.Trove)
local UITheme = require(Shared.Config.UITheme)
local WeaponConfig = require(Shared.Config.WeaponConfig)

local GunOutline = require(script.Parent.GunOutline)
local ItemIcon = require(script.Parent.ItemIcon)
local ScaleLayer = require(script.Parent.ScaleLayer)
local ShopTag = require(script.Parent.ShopTag)
local WeaponPreview = require(script.Parent.WeaponPreview)
local Widgets = require(script.Parent.Widgets)

local COLOR = UITheme.Color
local FONT = UITheme.Font
local PANEL = UITheme.Panel
local SHAPE = UITheme.Shape
local SHOP = UITheme.Shop
local TEXT = UITheme.TextSize

--[[ The signs, in the order they are painted. SMGs first: the free gun is one,
     and a rack starts with what a player already knows. ]]
local CLASSES = table.freeze({
	{ class = "SMG", sign = "SMGS" },
	{ class = "Rifle", sign = "RIFLES" },
	{ class = "Pistol", sign = "PISTOLS" },
	{ class = "Shotgun", sign = "SHOTGUNS" },
	{ class = "LMG", sign = "MACHINE GUNS" },
	{ class = "Marksman", sign = "MARKSMAN" },
	{ class = "Launcher", sign = "LAUNCHERS" },
	{ class = "Melee", sign = "MELEE" },
})
local OTHER = { class = "", sign = "MORE" }

local GAP = 6
-- How far past the edge of the list a cell still counts as on the screen, in cells.
local MARGIN = 0.35

--[[ How see-through the plate of light behind a gun is: at rest, under the cursor, picked. Most
     guns are black: any darker, and what one sees of the rack is its price tags. ]]
local PLATE = table.freeze({ rest = 0.4, over = 0.25, picked = 0.08 })
export type Status = {
	-- What the paper says, or the stamp.
	text: string,
	stamp: boolean,
	-- The stamp of the one that is carried, which is brighter.
	bright: boolean?,
	look: ShopTag.Look?,
}

local ShopRack = {}
ShopRack.__index = ShopRack

--[[ The rack in `parent`, empty. `statusOf(entry)` answers its Status and
     `nameOf(entry)` its name; `onPick(id)` hears a press. ]]
function ShopRack.new(
	parent: Instance,
	statusOf: (entry: any) -> Status,
	nameOf: (entry: any) -> string,
	onPick: (id: string) -> ()
)
	local list = Widgets.scroller(parent, "List")
	list.ScrollBarImageColor3 = SHOP.CounterTop
	local self = setmetatable({
		list = list,
		statusOf = statusOf,
		nameOf = nameOf,
		onPick = onPick,
		trove = Trove.new(),
		work = Trove.new(),
		working = false,
		awake = false,
		-- { sign?, entries } in the order they hang.
		groups = {},
		cells = {},
		byId = {},
		furniture = {},
		picked = "",
		compact = false,
		columns = 2,
		cellHeight = SHOP.CellHeight,
	}, ShopRack)
	self.watch = list:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
		self:look()
	end)
	return self
end

-- ── what hangs where ────────────────────────────────────────────────────────

-- The weapon a cell is drawn as: a game pass for one is hung as that one (PassConfig, `weapon`).
local function gunOf(entry: any): string
	return entry.weapon or entry.id
end

local function groupsOf(entries: { any }): { any }
	local by: { [string]: any } = {}
	local out = {}
	local known: { [string]: any } = {}
	for _, each in CLASSES do
		known[each.class] = each
	end
	for _, entry in entries do
		local definition = WeaponConfig.get(entry.id)
		-- (What is sold for Robux has no kind of its own there: PASSES is three things and needs no signs.)
		local kind = if definition then known[definition.class] or OTHER else OTHER
		local group = by[kind.sign]
		if not group then
			group = { sign = kind.sign, order = table.find(CLASSES, kind) or #CLASSES + 1, entries = {} }
			by[kind.sign] = group
			table.insert(out, group)
		end
		table.insert(group.entries, entry)
	end
	table.sort(out, function(a, b)
		return a.order < b.order
	end)
	for _, group in out do
		-- By price, and as they are written where two cost the same: table.sort alone would shuffle those.
		local written = {}
		for index, entry in group.entries do
			written[entry] = index
		end
		table.sort(group.entries, function(a, b)
			local costA, costB = a.price or 0, b.price or 0
			if costA ~= costB then
				return costA < costB
			end
			return written[a] < written[b]
		end)
	end
	return out
end

-- ── a cell ──────────────────────────────────────────────────────────────────

local function dropPicture(cell: any)
	if cell.icon then
		cell.icon:destroy()
		cell.icon = nil
	end
	cell.tried = false
	if cell.outline then
		cell.outline.Visible = true
	end
end

local function dress(self: any, cell: any, over: boolean?)
	local picked = self.picked == cell.entry.id
	cell.plate.BackgroundTransparency = if picked then PLATE.picked elseif over then PLATE.over else PLATE.rest
	cell.name.TextColor3 = if picked
		then COLOR.AccentBright
		elseif cell.entry.soon then COLOR.TextDim
		else COLOR.TextPrimary
	cell.light.Visible = picked
	cell.frame.Enabled = picked
	local tint = if picked then SHOP.RackLit else SHOP.RackFar:Lerp(SHOP.RackNear, cell.near)
	if cell.icon then
		cell.icon.viewport.ImageColor3 = tint
		-- Asked every time: a model that arrives late draws itself.
		if cell.outline then
			cell.outline.Visible = not cell.icon.drawn
		end
	end
	if cell.art then
		cell.art.ImageColor3 = tint
	end
end

local function buildCell(self: any, entry: any)
	local button = Widgets.button(self.list, entry.id)
	Widgets.round(button, SHAPE.Row)

	--[[ A patch of light on the board behind the gun. Most guns here are black,
	     and black on a dark board is a hole: this is what they stand out against
	     (UITheme.ItemIcon says the same of the hotbar, at length). ]]
	local plate = Widgets.frame(button, "Plate", SHOP.Plate, PLATE.rest)
	local frame = Widgets.edge(plate, SHAPE.Row, COLOR.Accent, 2)
	frame.Transparency = 0.15
	local fall = Instance.new("UIGradient")
	fall.Rotation = 90
	fall.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.55),
		NumberSequenceKeypoint.new(0.55, 0),
		NumberSequenceKeypoint.new(1, 0.4),
	})
	fall.Parent = plate

	local light = Widgets.frame(button, "Light", COLOR.AccentBright, 0)
	light.ZIndex = 3
	Widgets.round(light)

	local name = Widgets.label(button, "Name", FONT.Heading, TEXT.Body, COLOR.TextPrimary)
	name.Text = self.nameOf(entry)
	name.TextTruncate = Enum.TextTruncate.AtEnd

	local cell = {
		entry = entry,
		button = button,
		plate = plate,
		frame = frame,
		light = light,
		name = name,
		tag = ShopTag.new(button, 15, 5),
		stamp = nil :: any,
		-- 0 at the far side of the rack, 1 beside the lamp.
		near = 0,
		top = 0,
		icon = nil :: any,
		outline = nil :: Frame?,
		art = nil :: ImageLabel?,
		tried = false,
	}
	self.trove:connect(button.MouseEnter, function()
		dress(self, cell, true)
	end)
	self.trove:connect(button.MouseLeave, function()
		dress(self, cell)
	end)
	self.trove:connect(button.Activated, function()
		self.onPick(entry.id)
	end)
	return cell
end

--[[ The paper or the stamp of one cell, as the controller says it is now. ]]
local function label(self: any, cell: any)
	local status: Status = self.statusOf(cell.entry)
	local width
	if status.stamp then
		if not cell.stamp then
			cell.stamp = ShopTag.Stamp.new(cell.button, if self.compact then 13 else 14)
		end
		width = cell.stamp:set(status.text, status.bright == true)
	else
		width = cell.tag:set(status.text, status.look or "plain")
	end
	cell.tag:show(not status.stamp)
	if cell.stamp then
		cell.stamp:show(status.stamp)
	end
	local across, foot = cell.across, cell.foot
	if across then
		local middle = across - width * 0.5 - 6
		cell.tag.holder.Position = UDim2.fromOffset(middle, foot)
		if cell.stamp then
			cell.stamp.label.Position = UDim2.fromOffset(middle, foot + (self.cellHeight - foot) * 0.5 + 1)
		end
		-- The name has what the paper leaves of the line.
		local room = across - width - 20
		cell.name.Size = UDim2.fromOffset(room, self.cellHeight - foot - 8)
		ShopTag.fit(cell.name, room, if self.compact then 15 else 17, 11)
	end
end

local function placeCell(self: any, cell: any, column: number, y: number, across: number)
	local height = self.cellHeight
	-- The shelf's line: the gun above it, its name and its paper below.
	local foot = height - (if self.compact then 28 else 34)
	cell.across, cell.foot, cell.top = across, foot, y
	cell.near = if self.columns > 1 then (column - 1) / (self.columns - 1) else 1
	cell.button.Position = UDim2.fromOffset((column - 1) * across, y)
	cell.button.Size = UDim2.fromOffset(across, height)
	cell.plate.Position = UDim2.fromOffset(GAP * 0.5, 2)
	cell.plate.Size = UDim2.fromOffset(across - GAP, foot - 2)
	cell.light.Position = UDim2.fromOffset(GAP * 0.5, foot - 1)
	cell.light.Size = UDim2.fromOffset(across - GAP, 3)
	cell.name.Position = UDim2.fromOffset(GAP + 2, foot + 6)
	local wide, tall = across - GAP * 3, foot - 10
	if cell.outline then
		cell.outline:Destroy()
		cell.outline = nil
	end
	local pass = cell.entry.image
	if typeof(pass) == "string" then
		if not cell.art then
			local art = Instance.new("ImageLabel")
			art.Name = "Art"
			art.BackgroundTransparency = 1
			art.ScaleType = Enum.ScaleType.Fit
			art.Image = pass
			art.Parent = cell.button
			cell.art = art
		end
		cell.art.Position = UDim2.fromOffset(GAP * 1.5, 6)
		cell.art.Size = UDim2.fromOffset(wide, tall)
	else
		local definition = WeaponConfig.get(gunOf(cell.entry))
		local outline = GunOutline.build(
			cell.button,
			gunOf(cell.entry),
			if definition then definition.class else nil,
			wide,
			tall
		)
		outline.Position = UDim2.fromOffset(GAP * 1.5, 6)
		outline.Visible = cell.icon == nil
		cell.outline = outline
	end
	if cell.icon then
		cell.icon.holder.Position = UDim2.fromOffset(GAP * 1.5, 6)
		cell.icon.holder.Size = UDim2.fromOffset(wide, tall)
	end
	label(self, cell)
	dress(self, cell)
end

-- ── the pictures ────────────────────────────────────────────────────────────

--[[ Roblox does not say whether CanvasPosition is counted in the px of the glass or in this list's own, and
     on a phone those are a quarter apart: the last guns of the wall hung there without their pictures. So
     what can be seen by either count is on the screen. It costs a few pictures more, far down. ]]
local function onScreen(self: any, cell: any): boolean
	local at = self.list.CanvasPosition.Y
	local real = at / math.max(ScaleLayer.getFactor(), 0.01)
	local margin = self.cellHeight * MARGIN
	return cell.top + self.cellHeight > math.min(at, real) - margin
		and cell.top < math.max(at, real) + self.height + margin
end

--[[ One picture, for the first cell on the screen that has none. Answers whether
     there was one to make. A gun is tried once: one with no model keeps its
     painted shadow, and ItemIcon looks again by itself when a model arrives late,
     which is why the empty picture is kept. ]]
local function makeOne(self: any): boolean
	for _, cell in self.cells do
		if not cell.tried and not cell.art and onScreen(self, cell) then
			cell.tried = true
			local gun = gunOf(cell.entry)
			local definition = WeaponConfig.get(gun)
			if definition and not cell.entry.soon and WeaponPreview.hasModel(gun) then
				local icon = ItemIcon.new(cell.button, "Picture")
				-- The rack has a plate of its own, with a light of its own.
				icon.plate.BackgroundTransparency = 1
				icon.viewport.BackgroundColor3 = SHOP.Plate
				icon.holder.Position = UDim2.fromOffset(GAP * 1.5, 6)
				icon.holder.Size = UDim2.fromOffset(cell.across - GAP * 3, cell.foot - 10)
				cell.icon = icon
				icon:set(gun, definition.slot)
				dress(self, cell)
				return true
			end
		end
	end
	return false
end

--[[ Looks at what is on the screen now: lets go of what is not, and sees to it
     that what is gets its picture, a frame at a time. ]]
function ShopRack.look(self: any)
	if not self.awake then
		return
	end
	local wanting = false
	for _, cell in self.cells do
		if onScreen(self, cell) then
			wanting = wanting or not cell.tried
		elseif cell.tried then
			dropPicture(cell)
		end
	end
	if wanting and not self.working then
		self.working = true
		self.work:connect(RunService.RenderStepped, function()
			if not makeOne(self) then
				self.working = false
				self.work:clean()
			end
		end)
	end
end

-- ── what the controller calls ───────────────────────────────────────────────

local function clearFurniture(self: any)
	for _, piece in self.furniture do
		piece:Destroy()
	end
	table.clear(self.furniture)
end

function ShopRack.clear(self: any)
	self.trove:clean()
	self.work:clean()
	self.working = false
	for _, cell in self.cells do
		dropPicture(cell)
		cell.tag:destroy()
		if cell.stamp then
			cell.stamp:destroy()
		end
		cell.button:Destroy()
	end
	table.clear(self.cells)
	table.clear(self.byId)
	clearFurniture(self)
	self.groups = {}
end

-- Hangs `entries`, and shows the top of the rack. `layout` puts them in their places.
function ShopRack.fill(self: any, entries: { any })
	self:clear()
	self.groups = groupsOf(entries)
	for _, group in self.groups do
		for _, entry in group.entries do
			local cell = buildCell(self, entry)
			table.insert(self.cells, cell)
			self.byId[entry.id] = cell
		end
	end
	self.list.CanvasPosition = Vector2.zero
	if self.width then
		self:layout(self.width, self.height, self.compact)
	end
end

function ShopRack.layout(self: any, width: number, height: number, compact: boolean)
	self.width, self.height, self.compact = width, height, compact
	self.cellHeight = if compact then SHOP.CellHeightCompact else SHOP.CellHeight
	self.list.Size = UDim2.fromOffset(width, height)
	local inside = width - PANEL.ScrollBarWidth - GAP
	self.columns = math.max(math.floor(inside / SHOP.CellWidth), 2)
	--[[ A pass is a picture four hundred pixels square and not a gun: one to a
	     shelf, and twice as high, or its name and its art are a stamp's size. ]]
	if self.cells[1] and self.cells[1].entry.image then
		self.columns = 1
		self.cellHeight = math.floor(self.cellHeight * 1.9)
	end
	local across = math.floor(inside / self.columns)
	clearFurniture(self)

	local y = 0
	local index = 0
	local signs = #self.groups > 1
	local under = if compact then 28 else 34
	local signHeight = if compact then SHOP.SignCompact else SHOP.Sign
	for order, group in self.groups do
		if signs then
			if order == 1 then
				-- Nothing hangs over the first one that it has to stand clear of.
				y -= 8
			end
			local sign = Widgets.label(
				self.list,
				"Sign" .. order,
				FONT.Stencil,
				if compact then TEXT.Small else TEXT.Body,
				COLOR.TextSecondary
			)
			sign.Position = UDim2.fromOffset(GAP + 2, y)
			sign.Size = UDim2.fromOffset(inside - GAP, signHeight - 2)
			sign.TextYAlignment = Enum.TextYAlignment.Bottom
			sign.Text = group.sign
			table.insert(self.furniture, sign)
			y += signHeight
		end
		for at = 1, #group.entries do
			index += 1
			local column = (at - 1) % self.columns + 1
			if column == 1 then
				-- One shelf for the row, lighter toward the lamp, under every gun on it.
				local foot = self.cellHeight - under
				local shelf = Widgets.frame(self.list, "Shelf", SHOP.Shelf, 0)
				shelf.Position = UDim2.fromOffset(0, y + foot - 1)
				shelf.Size = UDim2.fromOffset(inside, 4)
				local lit = Instance.new("UIGradient")
				lit.Transparency = NumberSequence.new(0.5, 0)
				lit.Parent = shelf
				table.insert(self.furniture, shelf)
			end
			placeCell(self, self.cells[index], column, y, across)
			if column == self.columns or at == #group.entries then
				y += self.cellHeight
			end
		end
	end
	self.list.CanvasSize = UDim2.fromOffset(0, y + GAP)
	self:look()
end

-- Every paper and stamp as it is now, and which gun is under the lamp.
function ShopRack.refresh(self: any, picked: string)
	self.picked = picked
	for _, cell in self.cells do
		label(self, cell)
		dress(self, cell)
	end
end

--[[ Scrolls no more than it takes to have `id` whole on the screen, with the next
     row looking in where there is one. ]]
function ShopRack.reveal(self: any, id: string)
	local cell = self.byId[id]
	if not cell or not self.height then
		return
	end
	local at = self.list.CanvasPosition.Y
	local most = math.max(self.list.CanvasSize.Y.Offset - self.height, 0)
	local peek = self.cellHeight * 0.4
	local low, high = cell.top + self.cellHeight + peek - self.height, cell.top - peek
	self.list.CanvasPosition = Vector2.new(0, ScaleLayer.scroll(at, low, high, most))
end

-- The button of `id`, or the first one there is.
function ShopRack.buttonOf(self: any, id: string): GuiButton?
	local cell = self.byId[id] or self.cells[1]
	return if cell then cell.button else nil
end

-- The id of what hangs first, or nil on an empty rack.
function ShopRack.first(self: any): string?
	return if self.cells[1] then self.cells[1].entry.id else nil
end

-- The shop is open, or shut: shut, there is not one picture left.
function ShopRack.setAwake(self: any, awake: boolean)
	self.awake = awake
	if awake then
		self:look()
		return
	end
	self.work:clean()
	self.working = false
	for _, cell in self.cells do
		dropPicture(cell)
	end
end

function ShopRack.destroy(self: any)
	self:clear()
	self.watch:Disconnect()
	self.trove:destroy()
	self.work:destroy()
end

return ShopRack
