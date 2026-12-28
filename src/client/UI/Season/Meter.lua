--!nonstrict
--[[
	Meter — how far the street has got: LAMP 9 OF 30, and how much of the next one there is.

	With room it is an electricity meter as it hung in every hallway: number wheels behind a window, a tube that fills, and
	a row of small bulbs, one for every lamp. Without, it is one strip of painted tin on the road. The words on both are
	the same.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SeasonConfig = require(Shared.Config.SeasonConfig)
local UITheme = require(Shared.Config.UITheme)

local ShopTag = require(script.Parent.Parent.ShopTag)
local Widgets = require(script.Parent.Parent.Widgets)

local FONT = UITheme.Font
local SMITH = UITheme.Gunsmith

local rgb = Color3.fromRGB
local WHITE = Color3.new(1, 1, 1)
local TIN, TIN_EDGE = rgb(62, 70, 66), rgb(116, 122, 112)
local WINDOW, WHEEL, FIGURE = rgb(14, 14, 14), rgb(34, 33, 31), rgb(236, 230, 212)
local GLOW, GLOW_DEEP, TUBE = rgb(255, 206, 122), rgb(236, 142, 44), rgb(24, 22, 20)
local OFF = rgb(40, 42, 42)
local INK = rgb(226, 220, 200)
local SOFT = rgb(172, 172, 156)

local COUNT = #SeasonConfig.Lamps
local WHEELS = 4
local MONTHS = {
	"JANUARY",
	"FEBRUARY",
	"MARCH",
	"APRIL",
	"MAY",
	"JUNE",
	"JULY",
	"AUGUST",
	"SEPTEMBER",
	"OCTOBER",
	"NOVEMBER",
	"DECEMBER",
}

local Meter = {}
Meter.__index = Meter

-- When it is over, as one says it: a day, and near the end how long there is.
function Meter.ends(endsAt: number): string
	if endsAt <= 0 then
		return ""
	end
	local left = endsAt - Workspace:GetServerTimeNow()
	if left <= 0 then
		return "IT IS OVER"
	elseif left < 3600 then
		return "ENDS WITHIN THE HOUR"
	elseif left < 3600 * 2 then
		return "ENDS IN 1 HOUR"
	elseif left < 86400 * 2 then
		return string.format("ENDS IN %d HOURS", math.floor(left / 3600))
	elseif left < 86400 * 8 then
		return string.format("ENDS IN %d DAYS", math.floor(left / 86400))
	end
	-- The last day somebody can play it, where they are: the season ends in the middle of the night in one place and on
	-- the evening before in another.
	local date = os.date("*t", endsAt - 1)
	return string.format("ENDS %s %d", MONTHS[date.month], date.day)
end

local function centred(label: TextLabel)
	label.TextXAlignment = Enum.TextXAlignment.Center
end

function Meter.new(parent: GuiObject)
	local root = Widgets.frame(parent, "Meter", TIN, 0)
	root.Active = true
	Widgets.edge(root, 8, TIN_EDGE, 2)
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 90
	gradient.Color = ColorSequence.new(WHITE, rgb(156, 156, 156))
	gradient.Parent = root
	local screws = {}
	for index = 1, 4 do
		local screw = Widgets.frame(root, "Screw", rgb(148, 150, 144), 0)
		screw.AnchorPoint = Vector2.new(0.5, 0.5)
		screw.Size = UDim2.fromOffset(9, 9)
		Widgets.round(screw)
		local slot = Widgets.frame(screw, "Slot", rgb(40, 42, 40), 0)
		slot.AnchorPoint = Vector2.new(0.5, 0.5)
		slot.Position = UDim2.fromScale(0.5, 0.5)
		slot.Size = UDim2.fromOffset(7, 1.5)
		slot.Rotation = index * 41
		screws[index] = screw
	end
	local lamp = Widgets.label(root, "Lamp", FONT.Stencil, 24, INK)
	local window = Widgets.frame(root, "Window", WINDOW, 0)
	Widgets.edge(window, 5, rgb(20, 22, 20), 2)
	local wheels = {}
	for index = 1, WHEELS do
		local wheel = Widgets.frame(window, "Wheel", WHITE, 0)
		Widgets.round(wheel, 3)
		local round = Instance.new("UIGradient")
		round.Rotation = 90
		round.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, WINDOW),
			ColorSequenceKeypoint.new(0.5, WHEEL:Lerp(WHITE, 0.08)),
			ColorSequenceKeypoint.new(1, WINDOW),
		})
		round.Parent = wheel
		local figure = Widgets.label(wheel, "Figure", FONT.Heading, 34, FIGURE)
		figure.Size = UDim2.fromScale(1, 1)
		centred(figure)
		wheels[index] = { frame = wheel, figure = figure }
	end
	local unit = Widgets.label(root, "Unit", FONT.Stencil, 17, SOFT)
	unit.Text = "WATTS"
	local tube = Widgets.frame(root, "Tube", TUBE, 0)
	Widgets.edge(tube, 99, rgb(18, 18, 16), 2)
	local fill = Widgets.frame(tube, "Fill", WHITE, 0)
	Widgets.round(fill)
	local burn = Instance.new("UIGradient")
	burn.Rotation = 90
	burn.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, GLOW_DEEP),
		ColorSequenceKeypoint.new(0.4, GLOW),
		ColorSequenceKeypoint.new(1, GLOW_DEEP),
	})
	burn.Parent = fill
	local shine = Widgets.frame(tube, "Shine", WHITE, 0.9)
	Widgets.round(shine)
	local have = Widgets.label(root, "Have", FONT.Body, 16, INK)
	local ends = Widgets.label(root, "Ends", FONT.Body, 15, SOFT)
	local bulbs = {}
	for index = 1, COUNT do
		local bulb = Widgets.frame(root, "Bulb", OFF, 0)
		Widgets.round(bulb)
		bulbs[index] = bulb
	end
	return setmetatable({
		root = root,
		screws = screws,
		lamp = lamp,
		window = window,
		wheels = wheels,
		unit = unit,
		tube = tube,
		fill = fill,
		shine = shine,
		have = have,
		ends = ends,
		bulbs = bulbs,
		share = 0,
		tubeWide = 0,
		tubeTall = 0,
		big = true,
	}, Meter)
end

local function place(object: GuiObject, x: number, y: number, w: number, h: number)
	object.Position = UDim2.fromOffset(x, y)
	object.Size = UDim2.fromOffset(w, h)
end

function Meter.layout(self: any, x: number, y: number, wide: number, tall: number)
	local big = tall > 120
	self.big = big
	self.wide = wide
	place(self.root, x, y, wide, tall)
	for index, screw in self.screws do
		screw.Position =
			UDim2.fromOffset(if index % 2 == 1 then 13 else wide - 13, if index <= 2 then 13 else tall - 13)
		screw.Visible = big
	end
	self.window.Visible, self.unit.Visible = big, big
	for _, bulb in self.bulbs do
		bulb.Visible = big
	end
	if big then
		local pad = 24
		self.lamp.TextSize = 25
		centred(self.lamp)
		place(self.lamp, pad, 16, wide - pad * 2, 30)
		-- The wheels, and beside them what they count.
		local wheelTall = 52
		local wheelWide = 34
		local windowWide = WHEELS * (wheelWide + 4) + 8
		local unitWide = 64
		local left = (wide - windowWide - unitWide - 8) * 0.5
		place(self.window, left, 54, windowWide, wheelTall + 8)
		for index, wheel in self.wheels do
			place(wheel.frame, 6 + (index - 1) * (wheelWide + 4), 4, wheelWide, wheelTall)
		end
		place(self.unit, left + windowWide + 12, 54, unitWide, wheelTall + 8)
		self.tubeWide, self.tubeTall = wide - pad * 2, 18
		place(self.tube, pad, 130, self.tubeWide, self.tubeTall)
		centred(self.have)
		self.have.TextSize = 17
		place(self.have, pad, 152, wide - pad * 2, 22)
		local across = 15
		local step = (wide - pad * 2 + 4) / across
		local size = math.min(math.floor(step - 6), 13)
		for index, bulb in self.bulbs do
			local column, row = (index - 1) % across, (index - 1) // across
			place(bulb, pad - 2 + column * step + (step - size) * 0.5, 180 + row * (size + 6), size, size)
		end
		centred(self.ends)
		self.ends.TextSize = 16
		place(self.ends, pad, tall - 37, wide - pad * 2, 22)
		return
	end
	-- One strip: the lamp and the watts over the tube, and when it ends under it.
	local pad = 14
	self.lamp.TextXAlignment = Enum.TextXAlignment.Left
	self.lamp.TextSize = 18
	place(self.lamp, pad, 6, wide * 0.5, 20)
	self.have.TextXAlignment = Enum.TextXAlignment.Right
	self.have.TextSize = 15
	place(self.have, wide * 0.4, 6, wide * 0.6 - pad, 19)
	self.tubeWide, self.tubeTall = wide - pad * 2, 10
	place(self.tube, pad, 28, self.tubeWide, self.tubeTall)
	self.ends.TextXAlignment = Enum.TextXAlignment.Left
	self.ends.TextSize = 13
	place(self.ends, pad, 41, wide - pad * 2, 16)
end

--[[ `season` is what the server has written down, or nil before it has said so. ]]
function Meter.set(self: any, season: any, endsAt: number)
	local watts = if season then season.watts else 0
	local lit = if season then SeasonConfig.litBy(watts) else 0
	local nextLamp, have, need = SeasonConfig.into(watts)
	local all = lit >= COUNT
	self.lamp.Text = if not season then "ONE MOMENT" else string.format("LAMP %d OF %d", lit, COUNT)
	local text = string.format("%04d", math.clamp(watts, 0, 9999))
	for index, wheel in self.wheels do
		wheel.figure.Text = string.sub(text, index, index)
	end
	self.share = if all then 1 else math.clamp(have / math.max(need, 1), 0, 1)
	self.have.Text = if not season
		then ""
		elseif all then "THE WHOLE STREET IS LIT"
		elseif self.big then string.format("%d OF %d WATTS TO LAMP %d", have, need, nextLamp)
		else string.format("%d OF %d WATTS", have, need)
	local ends = Meter.ends(endsAt)
	if self.big then
		self.ends.Text = ends
	else
		local long = if ends ~= "" then ends .. "  ·  WHAT YOU MISS COMES BACK ONE DAY, FOR SCRIP" else ""
		self.ends.Text = if ShopTag.width(long, 13, FONT.Body) <= self.wide - 28 then long else ends
	end
	-- (Never narrower than it is high: a round end that is not is a sliver.)
	local across = if self.share <= 0
		then 0
		else math.max((self.tubeWide - 4) * self.share, self.tubeTall - 4)
	self.fill.Position = UDim2.fromOffset(2, 2)
	self.fill.Size = UDim2.fromOffset(across, self.tubeTall - 4)
	self.fill.Visible = across > 0
	self.shine.Position = UDim2.fromOffset(6, 3)
	self.shine.Size = UDim2.fromOffset(self.tubeWide - 12, math.max(self.tubeTall * 0.16, 1.5))
	for index, bulb in self.bulbs do
		local on = index <= lit
		local waits = on and season ~= nil and not SeasonConfig.has(season.taken, index)
		-- One with a gift still under it is the brighter one.
		bulb.BackgroundColor3 = if waits then GLOW elseif on then GLOW_DEEP:Lerp(SMITH.InkSoft, 0.35) else OFF
	end
end

return Meter
