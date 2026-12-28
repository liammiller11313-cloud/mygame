--!nonstrict
--[[
	Paper — what one writes on at a workbench: a strip of masking tape, a tag on a string, and the bar a
	pencil has filled in.

	One family with the shop's tags (UI/ShopTag): its ink, its typewriter, its measured type. A strip of
	tape is cut with a pair of pinking shears at both ends, which is what tells it from a box, and lies a
	little crooked. Nothing here is in a list that scrolls or cuts anything off, so it may.

	A tape that can be pressed is its own button and never smaller than a finger wants (Gunsmith.Tap),
	however short its word is.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AudioConfig = require(Shared.Config.AudioConfig)
local UITheme = require(Shared.Config.UITheme)

local ShopTag = require(script.Parent.Parent.ShopTag)
local UiSound = require(script.Parent.Parent.UiSound)
local Widgets = require(script.Parent.Parent.Widgets)

local FONT = UITheme.Font
local SMITH = UITheme.Gunsmith

local Paper = {}

--[[ The typewriter sits high in its line: this much of its size lower, and the word is in the middle. ]]
local SITS = 0.1

local function centred(
	parent: Instance,
	name: string,
	font: Enum.Font,
	size: number,
	color: Color3
): TextLabel
	local label = Widgets.label(parent, name, font, size, color)
	label.TextXAlignment = Enum.TextXAlignment.Center
	return label
end
Paper.centred = centred

--[[ What a thing that lies on something throws under itself. In what holds it, before it is made, so that it
     is drawn first. ]]
function Paper.shadow(holder: GuiObject, turn: number?, down: number?): Frame
	local shadow = Widgets.frame(holder, "Shadow", SMITH.Shadow, 0.62)
	shadow.AnchorPoint = Vector2.new(0.5, 0.5)
	shadow.Position = UDim2.new(0.5, 3, 0.5, down or 4)
	shadow.Size = UDim2.fromScale(1, 1)
	shadow.Rotation = turn or 0
	shadow.ZIndex = 0
	return shadow
end

local function aged(paper: GuiObject, foot: Color3?)
	local age = Instance.new("UIGradient")
	age.Rotation = 90
	age.Color = ColorSequence.new(Color3.new(1, 1, 1), foot or SMITH.PaperFoot)
	age.Parent = paper
	return age
end
Paper.aged = aged

-- ── tape ────────────────────────────────────────────────────────────────────

local Tape = {}
Tape.__index = Tape

export type Look = "plain" | "open" | "far" | "offer"
local LOOKS = {
	plain = { SMITH.Tape, SMITH.Ink, SMITH.InkSoft },
	open = { SMITH.TapeOpen, SMITH.Ink, SMITH.Ink },
	-- Something that cannot be had yet, or is not to be pressed.
	far = { SMITH.TapeFar, SMITH.Ink, SMITH.Ink },
	offer = { SMITH.Paper, SMITH.Ink, SMITH.InkSoft },
}

--[[ A strip in `parent`, held by its middle. `size` is the word's, `turn` how crooked it lies in degrees.
     With `pressed` it is a button. ]]
function Paper.tape(
	parent: Instance,
	name: string,
	size: number,
	turn: number?,
	trove: any?,
	pressed: (() -> ())?
)
	local holder: GuiObject
	if pressed then
		holder = Widgets.button(parent, name)
	else
		holder = Widgets.frame(parent, name, SMITH.Tape, 1)
	end
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	local shadow = Paper.shadow(holder, turn)
	local strip = Widgets.frame(holder, "Strip", SMITH.Tape, 0)
	strip.AnchorPoint = Vector2.new(0.5, 0.5)
	strip.Position = UDim2.fromScale(0.5, 0.5)
	strip.Rotation = turn or 0
	aged(strip, SMITH.TapeFoot)
	-- The teeth of its two ends: small squares on their corners, half of each under the strip.
	local teeth = {}
	for index = 1, SMITH.Teeth * 2 do
		local tooth = Widgets.frame(strip, "Tooth", SMITH.Tape, 0)
		tooth.AnchorPoint = Vector2.new(0.5, 0.5)
		tooth.Rotation = 45
		tooth.ZIndex = 0
		teeth[index] = tooth
	end
	local word = centred(strip, "Word", FONT.Stencil, size, SMITH.Ink)
	word.ZIndex = 2
	local line = centred(strip, "Line", FONT.Body, SMITH.Small, SMITH.InkSoft)
	line.ZIndex = 2
	line.Visible = false
	local self = setmetatable({
		holder = holder,
		shadow = shadow,
		strip = strip,
		teeth = teeth,
		word = word,
		line = line,
		size = size,
		wide = 0,
		tall = 0,
		look = "plain",
		flag = nil,
	}, Tape)
	if pressed and trove then
		trove:connect((holder :: GuiButton).Activated, pressed)
		trove:connect((holder :: GuiButton).MouseEnter, function()
			strip.Rotation, shadow.Rotation = 0, 0
		end)
		trove:connect((holder :: GuiButton).MouseLeave, function()
			strip.Rotation, shadow.Rotation = turn or 0, turn or 0
		end)
		Widgets.downOn(holder :: GuiButton, strip)
	end
	return self
end

function Tape.paint(self, look: Look)
	local colors = LOOKS[look]
	self.look = look
	self.strip.BackgroundColor3 = colors[1]
	for index, tooth in self.teeth do
		-- (The gradient is the strip's own: a tooth is the color the strip has where it stands.)
		local down = ((index - 1) % SMITH.Teeth + 0.5) / SMITH.Teeth
		local foot = SMITH.TapeFoot
		local shade = Color3.new(1, 1, 1):Lerp(foot, down)
		tooth.BackgroundColor3 =
			Color3.new(colors[1].R * shade.R, colors[1].G * shade.G, colors[1].B * shade.B)
	end
	self.word.TextColor3 = colors[2]
	self.line.TextColor3 = colors[3]
end

--[[ What it says and how large it is. `line` is a second, smaller line under the word. `wide` and `tall` fix
     it; without `wide` it is as long as its words need, between `least` and `most`. Answers its width. ]]
function Tape.set(
	self,
	text: string,
	line: string?,
	look: Look?,
	tall: number?,
	wide: number?,
	least: number?,
	most: number?
): number
	local high = tall or self.tall
	if high <= 0 then
		high = SMITH.TapeTall
	end
	self.word.Text = text
	self.line.Text = line or ""
	self.line.Visible = line ~= nil and line ~= ""
	local room = most or 400
	local need = math.max(
		ShopTag.width(text, self.size, FONT.Stencil),
		if self.line.Visible then ShopTag.width(line :: string, SMITH.Small, FONT.Body) else 0
	) + 26
	local length = wide or math.min(math.max(math.ceil(need), least or 0), room)
	self.word.TextSize = self.size
	local ink = ShopTag.width(text, self.size, FONT.Stencil)
	if ink > length - 16 then
		self.word.TextSize = math.max(math.floor(self.size * (length - 16) / ink), 12)
	end
	local small = SMITH.Small
	self.line.TextSize = small
	local under = if self.line.Visible then ShopTag.width(self.line.Text, small, FONT.Body) else 0
	if under > length - 12 then
		self.line.TextSize = math.max(math.floor(small * (length - 12) / under), 12)
	end
	self.wide, self.tall = length, high
	self.strip.Size = UDim2.fromOffset(length, high)
	self.shadow.Size = self.strip.Size
	self.holder.Size = UDim2.fromOffset(math.max(length, SMITH.Tap), math.max(high, SMITH.Tap))
	local tooth = high / SMITH.Teeth
	for index, each in self.teeth do
		local left = index <= SMITH.Teeth
		local row = (index - 1) % SMITH.Teeth
		-- A square on its corner is so much less wide than it is across.
		each.Size = UDim2.fromOffset(tooth * 0.71, tooth * 0.71)
		each.Position = UDim2.new(if left then 0 else 1, 0, 0, tooth * (row + 0.5))
	end
	local drop = math.floor(self.word.TextSize * SITS)
	if self.line.Visible then
		local above = high * 0.56
		self.word.Position = UDim2.fromOffset(0, drop + 2)
		self.word.Size = UDim2.new(1, 0, 0, above)
		self.line.Position = UDim2.fromOffset(0, math.floor(above) - 1)
		self.line.Size = UDim2.new(1, 0, 0, high - above - 2)
	else
		self.word.Position = UDim2.fromOffset(0, drop)
		self.word.Size = UDim2.fromScale(1, 1)
	end
	self:paint(look or self.look)
	return length
end

-- A small paper flag on its corner, for something that has opened since one was last here.
function Tape.news(self, on: boolean)
	if on and not self.flag then
		self.flag = Paper.flag(self.strip)
	end
	if self.flag then
		self.flag.Visible = on
	end
end

function Tape.show(self, shown: boolean)
	self.holder.Visible = shown
end

Paper.Tape = Tape

function Paper.flag(parent: GuiObject): Frame
	local flag = Widgets.frame(parent, "New", SMITH.TapeOpen, 0)
	flag.AnchorPoint = Vector2.new(0.5, 0.5)
	flag.Position = UDim2.new(1, -8, 0, -1)
	flag.Size = UDim2.fromOffset(38, 18)
	flag.Rotation = 9
	flag.ZIndex = 6
	Widgets.stroke(flag, SMITH.Ink, 1).Transparency = 0.4
	local word = centred(flag, "Word", FONT.Heading, 13, SMITH.Ink)
	word.Size = UDim2.fromScale(1, 1)
	word.Text = "NEW"
	word.ZIndex = 7
	return flag
end

-- ── a tag in the drawer ─────────────────────────────────────────────────────

local Tag = {}
Tag.__index = Tag

--[[ A tag for what lies in a compartment: its name, under it what it costs or whose it is, and a pencil bar
     that is as full as the purse is. Held by the middle of its lower edge. ]]
function Paper.tag(parent: Instance)
	local holder = Widgets.frame(parent, "Tag", SMITH.Paper, 1)
	holder.AnchorPoint = Vector2.new(0.5, 1)
	Widgets.round(Paper.shadow(holder), 4)
	local paper = Widgets.frame(holder, "Paper", SMITH.Paper, 0)
	paper.Size = UDim2.fromScale(1, 1)
	aged(paper)
	Widgets.round(paper, 4)
	local hole = Widgets.frame(paper, "Hole", SMITH.Ink, 0.1)
	hole.AnchorPoint = Vector2.new(0.5, 0)
	hole.Position = UDim2.new(0.5, 0, 0, 3)
	hole.Size = UDim2.fromOffset(5, 5)
	Widgets.round(hole)
	local thread = Widgets.frame(paper, "String", UITheme.Shop.String, 0.2)
	thread.AnchorPoint = Vector2.new(0.5, 1)
	thread.Position = UDim2.new(0.5, 0, 0, 5)
	thread.Size = UDim2.fromOffset(2, 16)
	local name = centred(paper, "Name", FONT.Stencil, 17, SMITH.Ink)
	local price = centred(paper, "Price", FONT.Stencil, 16, SMITH.InkSoft)
	local slot = Widgets.frame(paper, "Bar", SMITH.Rule, 0)
	slot.AnchorPoint = Vector2.new(0.5, 1)
	local fill = Widgets.frame(slot, "Fill", SMITH.Pencil, 0)
	return setmetatable(
		{ holder = holder, paper = paper, name = name, price = price, slot = slot, fill = fill, flag = nil },
		Tag
	)
end

export type TagLook = "plain" | "far" | "on" | "picked"

--[[ `near` 0 to 1 draws the bar, nil hides it. `brief` is what stands there instead of a price with more words
     than the tag has room for. ]]
function Tag.set(
	self,
	name: string,
	price: string,
	look: TagLook,
	wide: number,
	tall: number,
	near: number?,
	brief: string?
)
	if brief and ShopTag.width(price, 12, FONT.Stencil) > wide - 10 then
		price = brief
	end
	self.name.Text, self.price.Text = name, price
	self.holder.Size = UDim2.fromOffset(wide, tall)
	self.paper.BackgroundColor3 = if look == "picked"
		then SMITH.TapeOpen
		elseif look == "far" then SMITH.PaperFar
		else SMITH.Paper
	local bar = near ~= nil
	local top = 7
	local foot = if bar then 9 else 3
	local half = (tall - top - foot) * 0.52
	local function fit(label: TextLabel, most: number)
		local ink = ShopTag.width(label.Text, most, FONT.Stencil)
		label.TextSize = if ink > wide - 10 then math.max(math.floor(most * (wide - 10) / ink), 12) else most
	end
	-- (What is left for the two lines, which a purse's bar takes some of.)
	local room = tall - top - foot
	fit(self.name, if room > 44 then 19 else 16)
	fit(self.price, if room > 44 then 17 else 14)
	self.name.Position = UDim2.fromOffset(0, top + math.floor(self.name.TextSize * SITS))
	self.name.Size = UDim2.new(1, 0, 0, half)
	self.price.Position = UDim2.fromOffset(0, top + half + math.floor(self.price.TextSize * SITS) - 1)
	self.price.Size = UDim2.new(1, 0, 0, tall - top - foot - half)
	self.price.TextColor3 = if look == "picked" or look == "far" then SMITH.Ink else SMITH.InkSoft
	self.slot.Visible = bar
	if bar then
		self.slot.Position = UDim2.new(0.5, 0, 1, -4)
		self.slot.Size = UDim2.new(1, -18, 0, 5)
		self.fill.Size = UDim2.fromScale(math.clamp(near :: number, 0, 1), 1)
		self.fill.BackgroundColor3 = if look == "picked" then SMITH.Ink else SMITH.Better
	end
end

function Tag.news(self, on: boolean)
	if on and not self.flag then
		self.flag = Paper.flag(self.paper)
	end
	if self.flag then
		self.flag.Visible = on
	end
end

-- ── a press ─────────────────────────────────────────────────────────────────

-- Tape torn off the roll: what a press on any of it sounds like.
function Paper.tick()
	UiSound.play(AudioConfig.UI.MenuHover)
end

return Paper
