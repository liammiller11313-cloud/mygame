--!nonstrict
--[[
	ShopTag — paper on a string: what a thing in the shop costs, and the stamp it
	gets when it is yours.

	One on every hook of the rack, small and straight, and one big one hanging from
	the counter under the gun that lies there. The big one hangs a little crooked.
	The small ones must not: the rack scrolls, and a list in Roblox cuts off what
	runs out of it only while it is square to the screen. A crooked tag would go on
	being drawn over the tabs.

	── A SALE ───────────────────────────────────────────────────────────────────
	`tear` drops the big tag off its string: it swings, falls and is gone past the
	foot of the screen, so nothing has to fade. `stamp` brings the stamp down where
	the tag was, from OwnedFrom of its size to its own, the way a hand would. Both
	are tweens made once. Under Reduce Motion the tag is gone and the stamp is
	there, with its sound, because a sound is not motion.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AudioConfig = require(Shared.Config.AudioConfig)
local UITheme = require(Shared.Config.UITheme)

local UiMotion = require(script.Parent.UiMotion)
local UiSound = require(script.Parent.UiSound)
local Widgets = require(script.Parent.Widgets)

local COLOR = UITheme.Color
local FONT = UITheme.Font
local SHOP = UITheme.Shop
local SHOP_FX = UITheme.ShopFx

--[[ The typewriter face sits high in its line: this much of the size, pushed down,
     puts the word in the middle of the paper. ]]
local DROP = 0.1
local TILT = -3
local STAMP_TILT = -6

local TEAR_INFO = TweenInfo.new(SHOP.TearTime, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
-- In, not out: a stamp speeds up into the paper and stops dead on it.
local STAMP_INFO = TweenInfo.new(SHOP_FX.OwnedTime, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
local WIDE = Vector2.new(2000, 200)

local ShopTag = {}
ShopTag.__index = ShopTag

-- How wide `text` is in `font`, in whole pixels.
function ShopTag.width(text: string, size: number, font: Enum.Font): number
	local ok, bounds = pcall(function()
		return TextService:GetTextSize(text, size, font, WIDE)
	end)
	-- Guessed wide rather than narrow where it cannot be measured.
	return math.ceil(if ok and typeof(bounds) == "Vector2" then bounds.X else #text * size * 0.7)
end
local function inkWidth(text: string, size: number): number
	return ShopTag.width(text, size, FONT.Stencil)
end

--[[
	`label` in the largest whole size from `most` down to `least` at which its text
	is no wider than `width`.

	Measured, and not TextScaled under a UITextSizeConstraint: whether that caps
	the size a text is laid out at or the size it is drawn at under the scale
	layer's UIScale is a detail of the engine this game does not bet on
	(Widgets.fitTitle, KillRun), and the shop's names came out a third too small.
	Answers how wide the text is now.
]]
function ShopTag.fit(label: TextLabel, width: number, most: number, least: number): number
	-- A bold face is a tenth wider than the one that can be measured.
	local ink = ShopTag.width(label.Text, most, FONT.Heading) * 1.1
	label.TextSize = math.clamp(math.floor(most * width / math.max(ink, 1)), least, most)
	return math.min(math.ceil(ink * label.TextSize / most), width)
end

export type Look = "plain" | "far" | "want"
local LOOKS = table.freeze({
	plain = SHOP.Paper,
	-- A price that cannot be paid yet.
	far = SHOP.PaperFar,
	-- The one being saved for.
	want = SHOP.PaperWant,
})

--[[
	A tag in `parent`, hung by the middle of its top edge: `holder` is that point,
	and the caller puts it there. `size` is the type's, `drop` how long the string
	above the paper is, `crooked` for the one on the counter.
]]
function ShopTag.new(parent: Instance, size: number, drop: number, crooked: boolean?)
	local holder = Widgets.frame(parent, "Tag", SHOP.Paper, 1)
	holder.Size = UDim2.fromOffset(0, 0)

	local thread = Widgets.frame(holder, "String", SHOP.String, 0.25)
	thread.AnchorPoint = Vector2.new(0.5, 0)
	thread.Size = UDim2.fromOffset(if size > 20 then 2 else 1, drop + size * 0.3)

	local height = math.floor(size * 1.55)
	local paper = Widgets.frame(holder, "Paper", SHOP.Paper, 0)
	paper.AnchorPoint = Vector2.new(0.5, 0)
	paper.Position = UDim2.fromOffset(0, drop)
	paper.Size = UDim2.fromOffset(size * 3, height)
	paper.Rotation = if crooked then TILT else 0
	Widgets.round(paper, math.max(size * 0.12, 2))
	-- Old paper: a little darker toward its foot, where it has been handled.
	local age = Instance.new("UIGradient")
	age.Rotation = 90
	age.Color = ColorSequence.new(Color3.new(1, 1, 1), SHOP.PaperFoot)
	age.Parent = paper

	local hole = Widgets.frame(paper, "Hole", SHOP.Ink, 0.1)
	hole.AnchorPoint = Vector2.new(0.5, 0)
	hole.Position = UDim2.new(0.5, 0, 0, math.floor(size * 0.13))
	hole.Size = UDim2.fromOffset(math.max(size * 0.2, 3), math.max(size * 0.2, 3))
	Widgets.round(hole)

	local label = Widgets.label(paper, "Price", FONT.Stencil, size, SHOP.Ink)
	label.TextXAlignment = Enum.TextXAlignment.Center
	label.Position = UDim2.fromOffset(0, math.floor(size * (0.16 + DROP)))
	label.Size = UDim2.new(1, 0, 1, -math.floor(size * 0.16))

	return setmetatable({
		holder = holder,
		thread = thread,
		paper = paper,
		label = label,
		size = size,
		drop = drop,
		height = drop + height,
		width = size * 3,
		tilt = paper.Rotation,
		fall = nil :: Tween?,
	}, ShopTag)
end

-- What it says and how near the light it hangs. Answers its width.
function ShopTag.set(self: any, text: string, look: Look): number
	if self.label.Text ~= text then
		self.label.Text = text
		self.width = math.ceil(inkWidth(text, self.size) + self.size * 0.9)
		self.paper.Size = UDim2.fromOffset(self.width, self.paper.Size.Y.Offset)
	end
	self.paper.BackgroundColor3 = LOOKS[look]
	return self.width
end

function ShopTag.show(self: any, shown: boolean)
	-- A tag that is falling is not up any more, whatever it is told meanwhile.
	if self.fall then
		if not shown then
			return
		end
		self:mend()
	end
	self.holder.Visible = shown
end

-- Back on its string, whole. For the next thing it hangs under.
function ShopTag.mend(self: any)
	if self.fall then
		self.fall:Cancel()
		self.fall = nil
	end
	self.paper.Position = UDim2.fromOffset(0, self.drop)
	self.paper.Rotation = self.tilt
end

-- Off its string and past `below` pixels under it. See the header.
function ShopTag.tear(self: any, below: number)
	if not self.holder.Visible then
		return
	end
	self:mend()
	if UiMotion.isReduced() then
		self.holder.Visible = false
		return
	end
	UiSound.play(AudioConfig.UI.MenuPage)
	local fall = TweenService:Create(self.paper, TEAR_INFO, {
		Position = UDim2.fromOffset(self.size * 1.4, self.drop + below + self.height * 2),
		Rotation = self.tilt + 64,
	})
	self.fall = fall
	fall.Completed:Once(function(playback: Enum.PlaybackState)
		if playback == Enum.PlaybackState.Completed and self.fall == fall then
			self.holder.Visible = false
			self:mend()
		end
	end)
	fall:Play()
end

function ShopTag.destroy(self: any)
	if self.fall then
		self.fall:Cancel()
		self.fall = nil
	end
	self.holder:Destroy()
end

-- ── the stamp ───────────────────────────────────────────────────────────────

local Stamp = {}
Stamp.__index = Stamp

--[[ A stamp in `parent`, held by its middle. `crooked` for the counter's: the
     rack's are straight for the reason in the header. ]]
function Stamp.new(parent: Instance, size: number, crooked: boolean?)
	local label = Widgets.label(parent, "Stamp", FONT.Stencil, size, COLOR.Accent)
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.TextXAlignment = Enum.TextXAlignment.Center
	label.Rotation = if crooked then STAMP_TILT else 0
	local padding = Instance.new("UIPadding")
	-- Twice what the tag moves its word by: a word in the middle goes half as far as its padding.
	padding.PaddingTop = UDim.new(0, math.floor(size * 0.36))
	padding.Parent = label
	local edge = Widgets.edge(label, 3, COLOR.Accent, if size > 20 then 3 else 1.5)
	edge.Transparency = 0
	local scale = Instance.new("UIScale")
	scale.Parent = label
	return setmetatable({
		label = label,
		edge = edge,
		scale = scale,
		size = size,
		width = 0,
		rest = 1,
		down = TweenService:Create(scale, STAMP_INFO, { Scale = 1 }),
	}, Stamp)
end

-- How big it is when it lies still, as a share of its size: a phone's is smaller.
function Stamp.shrink(self: any, rest: number)
	if self.rest ~= rest then
		self.down:Cancel()
		self.rest = rest
		self.scale.Scale = rest
		self.down = TweenService:Create(self.scale, STAMP_INFO, { Scale = rest })
	end
end

-- What it says, and whether it is the bright one. Answers its width.
function Stamp.set(self: any, text: string, bright: boolean): number
	if self.label.Text ~= text or self.width == 0 then
		self.label.Text = text
		self.width = math.ceil(inkWidth(text, self.size) + self.size * 0.9)
		self.label.Size = UDim2.fromOffset(self.width, math.floor(self.size * 1.5))
	end
	local color = if bright then COLOR.AccentBright else COLOR.BorderBright
	self.label.TextColor3 = color
	self.edge.Color = color
	return self.width
end

function Stamp.show(self: any, shown: boolean)
	self.label.Visible = shown
	if not shown then
		self:settle()
	end
end

function Stamp.settle(self: any)
	self.down:Cancel()
	self.scale.Scale = self.rest
end

-- Down it comes, with UI.Stamp.
function Stamp.land(self: any)
	self:settle()
	self.label.Visible = true
	UiSound.play(AudioConfig.UI.Stamp)
	if not UiMotion.isReduced() then
		self.scale.Scale = SHOP_FX.OwnedFrom * self.rest
		self.down:Play()
	end
end

function Stamp.destroy(self: any)
	self.down:Cancel()
	self.label:Destroy()
end

ShopTag.Stamp = Stamp

return ShopTag
