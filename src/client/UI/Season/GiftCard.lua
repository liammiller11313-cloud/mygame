--!nonstrict
--[[
	GiftCard — the gift one has pressed on THE STREET, large: what it is, what it is for, and the one thing that can be
	done with it.

	A sheet of paper taped up beside the street. The picture is UI/ThingPicture's, a charm the real one. There is never
	more than one loud button: TAKE IT, or its price, or which lamp comes first, or what one does with what is one's own.
	What a press does is told to whoever made the card (UI/SeasonController), and nothing is decided here.

	It has three shapes: "wide" with the picture beside the words, "tall" with the picture over them, and "narrow", which
	is wide with less of everything.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local UITheme = require(Shared.Config.UITheme)

local Paper = require(script.Parent.Parent.Gunsmith.Paper)
local ShopTag = require(script.Parent.Parent.ShopTag)
local ThingPicture = require(script.Parent.Parent.ThingPicture)
local Widgets = require(script.Parent.Parent.Widgets)

local FONT = UITheme.Font
local SMITH = UITheme.Gunsmith
local MOUNT = Color3.fromRGB(44, 39, 33)

-- What each is for, in one line. A thing of a kind that is not here says nothing rather than something wrong.
local FOR = table.freeze({
	Paint = "It fits every gun you own. Put it on at the GUNSMITH.",
	Charm = "It hangs from any gun you own. Put it on at the GUNSMITH.",
	Scrip = "For paint, charms, name cards and more.",
	Card = "Your name stands on it wherever the others see it.",
	Color = "Your name in this color, for everybody.",
	Light = "Your flashlight shines like this. Everybody sees it.",
	Callsign = "It stands by your name, for everybody.",
})

local GiftCard = {}
GiftCard.__index = GiftCard

export type Act = { word: string, line: string?, look: string, press: () -> () }

function GiftCard.new(parent: GuiObject, trove: any)
	local root = Widgets.frame(parent, "Card", SMITH.Paper, 1)
	root.Active = true
	local shadow = Paper.shadow(root, 0, 6)
	Widgets.round(shadow, 4)
	local sheet = Widgets.frame(root, "Sheet", SMITH.Paper, 0)
	sheet.Size = UDim2.fromScale(1, 1)
	Paper.aged(sheet, Color3.fromRGB(206, 196, 176))
	Widgets.round(sheet, 4)
	-- The line that is printed round it, as on every form of that time.
	local print_ = Widgets.frame(sheet, "Print", SMITH.Paper, 1)
	print_.Position = UDim2.fromOffset(7, 7)
	print_.Size = UDim2.new(1, -14, 1, -14)
	Widgets.stroke(print_, SMITH.Rule, 1.5)
	-- A ring somebody's cup has left.
	local ring = Widgets.frame(sheet, "Ring", SMITH.Paper, 1)
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.Size = UDim2.fromOffset(74, 74)
	Widgets.round(ring)
	Widgets.stroke(ring, Color3.fromRGB(150, 112, 66), 4).Transparency = 0.8

	local lamp = Widgets.label(sheet, "Lamp", FONT.Stencil, 20, SMITH.Label)
	local kind = Widgets.label(sheet, "Kind", FONT.Body, 14, SMITH.InkSoft)
	local name = Widgets.label(sheet, "Name", FONT.Stencil, 28, SMITH.Ink)
	name.TextWrapped = true
	local about = Widgets.label(sheet, "About", FONT.Body, 17, SMITH.InkSoft)
	about.TextWrapped = true
	about.TextYAlignment = Enum.TextYAlignment.Top

	-- The picture is stuck in like a photograph: a white edge, and a strip of tape over its upper one.
	local mounts = {}
	for index = 1, 2 do
		local mount = Widgets.frame(sheet, "Mount", Color3.fromRGB(238, 232, 214), 0)
		mount.ClipsDescendants = false
		Widgets.stroke(mount, SMITH.Rule, 1)
		local under = Widgets.frame(mount, "Under", MOUNT, 0)
		under.Position = UDim2.fromOffset(6, 6)
		local picture = ThingPicture.new(under)
		local tape = Widgets.frame(mount, "Tape", SMITH.Tape, 0.12)
		tape.AnchorPoint = Vector2.new(0.5, 0.5)
		tape.Position = UDim2.new(0.5, 0, 0, 0)
		tape.Rotation = if index == 1 then -3 else 4
		tape.ZIndex = 4
		mounts[index] = { frame = mount, under = under, picture = picture, tape = tape }
	end

	local self = setmetatable({
		root = root,
		sheet = sheet,
		ring = ring,
		lamp = lamp,
		kind = kind,
		name = name,
		about = about,
		mounts = mounts,
		acts = {} :: { any },
		press = {} :: { any },
		shape = "wide",
		wide = 0,
		tall = 0,
		info = nil :: any,
		note = nil :: string?,
	}, GiftCard) :: any
	for index = 1, 2 do
		self.acts[index] = Paper.tape(
			sheet,
			"Act" .. index,
			21,
			if index == 1 then -0.8 else 0.9,
			trove,
			function()
				local act = self.press[index]
				if act then
					act.press()
				end
			end
		)
		local scale = Instance.new("UIScale")
		scale.Parent = self.acts[index].strip
		Widgets.press(trove, self.acts[index].holder, function(down: boolean)
			scale.Scale = if down then 0.96 else 1
		end)
	end
	self.stamp = ShopTag.Stamp.new(sheet, 34, true)
	self.stamp.label.ZIndex = 8
	self.stamp.label.BackgroundColor3 = SMITH.Paper
	self.stamp.label.BackgroundTransparency = 0.25
	self.stamp:set("YOURS", true)
	self.stamp.label.TextColor3 = SMITH.Label
	self.stamp.edge.Color = SMITH.Label
	self.stamp:show(false)
	return self
end

-- ── the layout ──────────────────────────────────────────────────────────────

local function fit(label: TextLabel, most: number, least: number, wide: number, tall: number): number
	--[[ As large as it stands in its box, in one line or in two. ]]
	local size = most
	while size > least do
		local ink = ShopTag.width(label.Text, size, label.Font)
		local lines = math.ceil(ink / (wide * 0.94))
		-- One word may not be wider than the box, or it would be broken.
		local longest = 0
		for _, word in string.split(label.Text, " ") do
			longest = math.max(longest, ShopTag.width(word, size, label.Font))
		end
		if lines * size * 1.12 <= tall and longest <= wide then
			break
		end
		size -= 1
	end
	label.TextSize = size
	return size
end

local function placeMounts(self: any, x: number, y: number, w: number, h: number)
	local two = self.info ~= nil and self.info.also ~= nil
	for index, mount in self.mounts do
		mount.frame.Visible = index == 1 or two
		if mount.frame.Visible then
			local across, high, left, top = w, h, x, y
			if two then
				-- The second is a name card: wide and low, under the first.
				local low = math.min(h * 0.36, w / 4 + 12)
				if index == 1 then
					high = h - low - 10
				else
					top, high = y + h - low, low
				end
			end
			mount.frame.Position = UDim2.fromOffset(left, top)
			mount.frame.Size = UDim2.fromOffset(across, high)
			mount.under.Size = UDim2.fromOffset(across - 12, high - 12)
			mount.picture.resize(across - 12, high - 12)
			mount.tape.Size = UDim2.fromOffset(math.min(across * 0.34, 84), 18)
			mount.tape.Visible = index == 1
		end
	end
	self.stamp.label.Position = UDim2.fromOffset(x + w * 0.5, y + h * (if two then 0.3 else 0.5))
end

local function draw(self: any)
	local wide, tall, info = self.wide, self.tall, self.info
	if wide <= 0 or not info then
		return
	end
	local small = self.shape ~= "wide"
	local pad = if small then 16 else 24
	local count = #self.press
	local tapeTall = if small then 56 else 58
	local x, w, top
	if self.shape == "tall" then
		-- Words under the picture. The picture gets what they leave.
		local head = 22
		self.lamp.TextSize, self.kind.TextSize = 18, 13
		self.lamp.Position = UDim2.fromOffset(pad, pad - 2)
		self.lamp.Size = UDim2.fromOffset(wide * 0.4, head)
		self.kind.Position = UDim2.fromOffset(wide * 0.36, pad - 2)
		self.kind.Size = UDim2.fromOffset(wide * 0.64 - pad, head)
		self.kind.TextXAlignment = Enum.TextXAlignment.Right
		local foot = tall - pad + 4
		if count > 0 then
			foot -= tapeTall + 6
		end
		local aboutTall = 40
		self.about.TextSize = 16
		self.about.Position = UDim2.fromOffset(pad, foot - aboutTall)
		self.about.Size = UDim2.fromOffset(wide - pad * 2, aboutTall)
		local nameTall = 34
		self.name.TextXAlignment = Enum.TextXAlignment.Left
		self.name.Position = UDim2.fromOffset(pad, foot - aboutTall - nameTall)
		self.name.Size = UDim2.fromOffset(wide - pad * 2, nameTall)
		fit(self.name, 25, 13, wide - pad * 2, nameTall)
		local up = pad + head + 6
		placeMounts(self, pad, up, wide - pad * 2, foot - aboutTall - nameTall - up - 4)
		x, w, top = pad, wide - pad * 2, tall - pad + 6 - tapeTall * 0.5
	else
		local across = math.floor(math.min(wide * (if small then 0.42 else 0.44), (tall - pad * 2) * 1.5))
		placeMounts(self, pad, pad + 2, across, tall - pad * 2 - 2)
		x = pad + across + (if small then 14 else 24)
		w = wide - x - pad
		self.lamp.TextSize = if small then 17 else 20
		self.kind.TextSize = if small then 13 else 15
		self.kind.TextXAlignment = Enum.TextXAlignment.Left
		local y = pad - 1
		self.lamp.Position = UDim2.fromOffset(x, y)
		self.lamp.Size = UDim2.fromOffset(w, 22)
		y += 23
		self.kind.Position = UDim2.fromOffset(x, y)
		self.kind.Size = UDim2.fromOffset(w, 17)
		y += 19
		top = tall - pad + (if small then 6 else 3) - tapeTall * 0.5
		local foot = top - tapeTall * 0.5 - 6
		if count == 0 then
			foot = tall - pad
		end
		self.about.TextSize = if small then 15 else 17
		local aboutTall = math.min(if small then 50 else 58, (foot - y) * 0.5)
		self.name.TextXAlignment = Enum.TextXAlignment.Left
		self.name.Position = UDim2.fromOffset(x, y)
		self.name.Size = UDim2.fromOffset(w, foot - y - aboutTall)
		fit(self.name, if small then 26 else 33, 13, w, foot - y - aboutTall)
		self.about.Position = UDim2.fromOffset(x, foot - aboutTall)
		self.about.Size = UDim2.fromOffset(w, aboutTall)
	end
	self.ring.Position =
		UDim2.fromOffset(wide - pad - 22, tall * (if self.shape == "tall" then 0.86 else 0.3))
	self.ring.Visible = not small

	-- The loud one, and beside it the way to the next gift.
	local gap = 10
	for index, tape in self.acts do
		local act = self.press[index]
		tape:show(act ~= nil)
		if act then
			local each = if count == 1
				then (if self.shape == "tall" then w else math.min(w, 250))
				else (w - gap) * (if index == 1 then 0.56 else 0.44)
			tape.size = if small then 18 else 21
			tape:set(act.word, act.line, act.look, tapeTall - 4, each - 6)
			local left = if index == 1 then x else x + (w - gap) * 0.56 + gap
			tape.holder.Position = UDim2.fromOffset(left + each * 0.5, top)
		end
	end
end

function GiftCard.layout(
	self: any,
	x: number,
	y: number,
	wide: number,
	tall: number,
	shape: "wide" | "tall" | "narrow"
)
	self.root.Position = UDim2.fromOffset(x, y)
	self.root.Size = UDim2.fromOffset(wide, tall)
	self.wide, self.tall, self.shape = wide, tall, shape
	draw(self)
end

-- ── what is on it ───────────────────────────────────────────────────────────

--[[ `info`: { lamp, gift, also, yours: boolean, dim: boolean, note: string?, acts: { Act } }. `note` stands where the
     line about the thing does: what the server had to say, or what is missing. ]]
function GiftCard.show(self: any, info: any)
	self.info = info
	local gift = info.gift
	local name, kind = ThingPicture.words(gift.kind, gift.id, gift.amount)
	if info.also then
		local other = ThingPicture.words(info.also.kind, info.also.id, info.also.amount)
		-- The last lamp has two, and they are often called alike.
		name = name .. " AND " .. other
		kind = "TWO GIFTS: PAINT AND A NAME CARD"
	end
	self.lamp.Text = "LAMP " .. info.lamp
	self.kind.Text = kind
	self.name.Text = name
	self.about.Text = info.note or FOR[info.what or gift.kind] or ""
	self.about.TextColor3 = if info.loud then SMITH.Label else SMITH.InkSoft
	self.mounts[1].picture.set(gift.kind, gift.id or gift.amount)
	if info.also then
		self.mounts[2].picture.set(info.also.kind, info.also.id or info.also.amount)
	end
	self.stamp:show(info.yours == true)
	self.press = info.acts
	draw(self)
end

-- The stamp comes down on it: it has just been taken.
function GiftCard.land(self: any)
	self.stamp:land()
end

function GiftCard.button(self: any, index: number?): GuiButton?
	local at = index or 1
	return if self.press[at] then self.acts[at].holder else nil
end

return GiftCard
