--!nonstrict
--[[
	PadItem — an item's own button on the touch pad: USE, THROW and HEAL.

		local item = PadItem.new(frame, 86)      -- on a round button of that many px
		item:show("Medkit", "Health", "USE")     -- the item, its slot and the word; nil puts it away
		item:run(0.4)                            -- how much of the time it takes has gone; nil for none

	With a medkit out the trigger used to be FIRE with another small picture in it: the
	same dark button, the same ring, a cross where the cartridge had been. Somebody who
	had never been told that it uses the medkit asked for a button that does. So an
	item's button is another thing to look at altogether:

	  * it is filled, and the only one that is: green for what heals, orange for what is
	    thrown (UITheme.PadIcon.Gives and Throws);
	  * its picture is the item itself, the one on the hotbar's tile (UI/ItemIcon), and
	    large. The white drawing of its kind stands in where no model is to be had;
	  * its word is always there, whatever BUTTON NAMES says;
	  * and while a medkit runs, its edge fills round with the time that has gone, and
	    its word is STOP.

	── A RING THAT FILLS ───────────────────────────────────────────────────────
	Roblox has no arc. Each half of the ring is a whole one, cut down the middle by the
	frame it is in, whose stroke is see-through on one side of a line; turning that line
	uncovers it. The frames are not turned, because one that is does not clip.

	This file draws and nothing else. Which item, which word and when is TouchController's.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Enums = require(Shared.Enums)
local UITheme = require(Shared.Config.UITheme)

local ItemIcon = require(script.Parent.ItemIcon)
local PadGlyph = require(script.Parent.PadGlyph)

local COLOR = UITheme.Color
local PAD_ICON = UITheme.PadIcon
local TEXT = UITheme.TextSize

-- In shares of the button: the middle of the picture, and of the word under it.
local PICTURE_Y = 0.39
local WORD_Y = 0.8
-- The white stand-in is drawn a little smaller than a model, which has air round it.
local GLYPH_SHARE = 0.8
-- The running ring's weight, and how far inside the button's own edge it lies.
local RING = 6
-- How much of the ring is there at the very start, so that a tap is answered at once.
local LEAST = 0.02

local PadItem = {}
PadItem.__index = PadItem

--[[ The colors of the button for what is in `slot`. ]]
function PadItem.colors(slot: string): any
	return if slot == Enums.Slot.Throwable then PAD_ICON.Throws else PAD_ICON.Gives
end

--[[ One half of the ring: the frame that cuts it, and the line that uncovers it. ]]
local function half(parent: Instance, right: boolean): (Frame, UIGradient, UIStroke)
	local cut = Instance.new("Frame")
	cut.Name = if right then "Right" else "Left"
	cut.BackgroundTransparency = 1
	cut.BorderSizePixel = 0
	cut.ClipsDescendants = true
	-- A pixel past the middle each, or the seam between them shows as a scratch.
	cut.Position = if right then UDim2.new(0.5, -1, 0, 0) else UDim2.new()
	cut.Size = UDim2.new(0.5, 1, 1, 0)
	cut.Parent = parent

	local whole = Instance.new("Frame")
	whole.Name = "Ring"
	whole.BackgroundTransparency = 1
	whole.BorderSizePixel = 0
	-- A stroke is drawn outside its frame, so this one is smaller by as much.
	whole.Position = UDim2.new(if right then -1 else 0, if right then RING + 2 else RING, 0, RING)
	whole.Size = UDim2.new(2, -RING * 2 - 2, 1, -RING * 2)
	whole.Parent = cut
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(0.5, 0)
	round.Parent = whole
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Thickness = RING
	stroke.Parent = whole
	local line = Instance.new("UIGradient")
	line.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.4999, 0),
		NumberSequenceKeypoint.new(0.5, 1),
		NumberSequenceKeypoint.new(1, 1),
	})
	line.Parent = stroke
	return cut, line, stroke
end

function PadItem.new(button: GuiObject, px: number)
	local root = Instance.new("Frame")
	root.Name = "Item"
	root.BackgroundTransparency = 1
	root.BorderSizePixel = 0
	root.Size = UDim2.fromScale(1, 1)
	root.Visible = false
	root.Parent = button

	local box = Instance.new("Frame")
	box.Name = "Picture"
	box.BackgroundTransparency = 1
	box.BorderSizePixel = 0
	box.AnchorPoint = Vector2.new(0.5, 0.5)
	box.Position = UDim2.fromScale(0.5, PICTURE_Y)
	box.Size = UDim2.fromScale(PAD_ICON.ItemPicture, PAD_ICON.ItemPicture)
	box.Parent = root

	local icon = ItemIcon.new(box, "Item")
	icon.holder.Size = UDim2.fromScale(1, 1)
	-- The tile's patch of light is square, and this button is lit by its own color.
	icon.plate.Size = UDim2.new()

	local word = Instance.new("TextLabel")
	word.Name = "Word"
	word.BackgroundTransparency = 1
	word.AnchorPoint = Vector2.new(0.5, 0.5)
	word.Position = UDim2.fromScale(0.5, WORD_Y)
	word.Size = UDim2.new(1, 0, 0, TEXT.Large)
	word.Font = UITheme.Font.Heading
	word.TextSize = if px >= 80 then TEXT.Large else TEXT.Body
	word.TextColor3 = COLOR.TextPrimary
	word.TextStrokeColor3 = COLOR.Background
	word.TextStrokeTransparency = 0.4
	word.ZIndex = 3
	word.Parent = root

	local ring = Instance.new("Frame")
	ring.Name = "Time"
	ring.BackgroundTransparency = 1
	ring.BorderSizePixel = 0
	ring.Size = UDim2.fromScale(1, 1)
	ring.Visible = false
	ring.ZIndex = 2
	ring.Parent = root
	local _, rightLine, rightStroke = half(ring, true)
	local _, leftLine, leftStroke = half(ring, false)

	return setmetatable({
		root = root,
		box = box,
		icon = icon,
		word = word,
		ring = ring,
		rightLine = rightLine,
		leftLine = leftLine,
		strokes = { rightStroke, leftStroke },
		glyph = nil :: any,
		glyphFor = "",
		px = px,
		itemId = nil :: string?,
	}, PadItem)
end

--[[ Puts an item and its word on the button, or takes the lot off it again. The same one
     again costs nothing, so the pad may ask as often as it looks. ]]
function PadItem:show(itemId: string?, slot: string?, text: string?)
	if not itemId or not slot then
		if self.itemId then
			self.itemId = nil
			self.root.Visible = false
			self:run(nil)
		end
		return
	end
	if self.word.Text ~= text then
		self.word.Text = text or ""
	end
	if self.itemId ~= itemId then
		self.itemId = itemId
		self.root.Visible = true
		for _, stroke in self.strokes do
			stroke.Color = PadItem.colors(slot).Lit
		end
	end
	--[[ Asked every time, because a model can come after the item did (a tile's picture is
	     looked for again as well) and it answers from memory. ]]
	local drawn = self.icon:set(itemId, slot)
	self.icon:paint(true, true, nil, 0)
	local name = if drawn then "" else PadGlyph.forFireSlot(slot)
	if name ~= self.glyphFor then
		self.glyphFor = name
		if self.glyph then
			self.glyph:destroy()
			self.glyph = nil
		end
		if name ~= "" then
			local side = self.px * PAD_ICON.ItemPicture * GLYPH_SHARE
			self.glyph = PadGlyph.build(self.box, name, side)
			self.glyph.frame.AnchorPoint = Vector2.new(0.5, 0.5)
			self.glyph.frame.Position = UDim2.fromScale(0.5, 0.5)
			self.glyph.frame.Size = UDim2.fromScale(GLYPH_SHARE, GLYPH_SHARE)
			self.glyph:setColor(COLOR.TextPrimary)
			self.glyph:setVisible(true)
		end
	end
end

--[[ `share` of the time has gone, 0 to 1: the ring fills round from the top, the way a clock
     goes. Nil takes it off. ]]
function PadItem:run(share: number?)
	local on = share ~= nil
	if self.ring.Visible ~= on then
		self.ring.Visible = on
	end
	if share then
		local turn = math.clamp(share, LEAST, 1) * 360
		--[[ The gradient is solid to the left of its line at no turn at all. The right half
		     starts with that side turned away and comes round to it, then the left does. ]]
		self.rightLine.Rotation = math.min(turn, 180)
		self.leftLine.Rotation = math.max(turn, 180)
	end
end

function PadItem:destroy()
	self.icon:destroy()
	self.root:Destroy()
end

return PadItem
