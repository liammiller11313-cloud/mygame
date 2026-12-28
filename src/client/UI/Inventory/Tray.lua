--!nonstrict
--[[
	Tray — the strip at the foot of a page of INVENTORY: what the picked thing is called, one line about it, and what
	can be done with it.

	What can be done is up to three strips of tape at its right end, or under the words where the sheet is too narrow
	for both. They are always in the same order and at the same place, so a thumb that has put one gun into kit 2 finds
	kit 2 for the next one without looking.

	One that cannot be done now is still there, faded, and says why when it is pressed: a button that is only gray
	answers nobody's question. What happened just now (`say`) has the line for a moment.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local UITheme = require(Shared.Config.UITheme)

local Paper = require(script.Parent.Parent.Gunsmith.Paper)
local ShopTag = require(script.Parent.Parent.ShopTag)
local Widgets = require(script.Parent.Parent.Widgets)

local FONT = UITheme.Font
local SMITH = UITheme.Gunsmith

local GROUND = Color3.fromRGB(204, 192, 160)
local ACTS = 3
-- Under this width the words go over the tapes.
local NARROW = 500
-- How long the line says what has just happened.
local SAYS = 3.2
-- The smallest type of the line. A phone draws it at three quarters.
local LEAST = 12
-- Between two tapes, whose teeth reach out at both ends.
local GAP = 14

export type Act = {
	word: string,
	line: string?,
	-- "plain", "open" for the one that is meant, "far" for one that cannot be done now.
	look: string?,
	press: () -> (),
}

export type About = { name: string, line: string, acts: { Act } }

local Tray = {}
Tray.__index = Tray

function Tray.new(parent: Instance, trove: any)
	local root = Widgets.frame(parent, "Tray", GROUND, 0)
	Widgets.edge(root, 5, SMITH.Rule, 1)
	local name = Widgets.label(root, "Name", FONT.Stencil, 22, SMITH.Ink)
	name.TextTruncate = Enum.TextTruncate.AtEnd
	local line = Widgets.label(root, "Line", FONT.Body, 14, SMITH.InkSoft)
	line.TextWrapped = true
	line.TextYAlignment = Enum.TextYAlignment.Top
	local self = setmetatable({
		root = root,
		name = name,
		line = line,
		acts = {},
		about = nil :: About?,
		said = 0,
		saying = nil :: string?,
		good = false,
		wide = 0,
		tall = 0,
		compact = false,
	}, Tray)
	for index = 1, ACTS do
		local tape = Paper.tape(root, "Act" .. index, 19, 0, trove, function()
			local about = self.about
			local act = if about then about.acts[index] else nil
			if act then
				act.press()
			end
		end)
		tape:show(false)
		Widgets.press(trove, tape.holder, function(down: boolean)
			tape.strip.BackgroundTransparency = if down then 0.2 else 0
		end)
		self.acts[index] = tape
	end
	return self
end

-- How tall it is on a sheet this wide.
function Tray.height(wide: number, compact: boolean): number
	return if wide < NARROW then 122 elseif compact then 66 else 82
end

local function write(self: any)
	local about = self.about
	if not about then
		return
	end
	self.name.Text = about.name
	self.line.Text = self.saying or about.line
	self.line.TextColor3 = if not self.saying
		then SMITH.InkSoft
		elseif self.good then SMITH.Ink
		else SMITH.Label
	-- Whole, at the largest size it is whole at.
	local wide, rows = self.line.Size.X.Offset, 2
	local size = 15
	while size > LEAST and ShopTag.width(self.line.Text, size, FONT.Body) * 1.08 > wide * rows do
		size -= 1
	end
	-- (On one line it is not broken for the sake of its size.)
	self.line.TextSize = size
	local most = if self.compact then 19 else 23
	local ink = ShopTag.width(about.name, most, FONT.Stencil) * 1.03
	self.name.TextSize = math.clamp(math.floor(most * wide / math.max(ink, 1)), 12, most)
end

local function place(self: any)
	local about = self.about
	local wide, tall = self.wide, self.tall
	if wide <= 0 or not about then
		return
	end
	local count = math.min(#about.acts, ACTS)
	local over = wide < NARROW
	local pad = if self.compact or over then 10 else 14
	local tapTall = if over or self.compact then 54 else 58
	local tapWide
	if over then
		tapWide = math.min((wide - pad * 2 - GAP * (count - 1)) / math.max(count, 1), 190)
	elseif count == 3 then
		tapWide = math.clamp((wide * 0.54 - GAP * 2) / 3, 88, 122)
	else
		tapWide = if wide < 640 then 142 else 168
	end
	local taken = if count == 0 then 0 else tapWide * count + GAP * (count - 1)
	for index, tape in self.acts do
		local act = about.acts[index]
		tape:show(act ~= nil)
		if act then
			tape.size = if tapWide < 110 then 17 else 19
			tape:set(act.word, act.line, act.look or "plain", tapTall - 4, tapWide)
			local x = (index - 1) * (tapWide + GAP) + tapWide * 0.5
			if over then
				tape.holder.Position = UDim2.fromOffset(pad + x, tall - 8 - tapTall * 0.5)
			else
				tape.holder.Position = UDim2.fromOffset(wide - pad - taken + x, tall * 0.5)
			end
		end
	end
	local room = if over then wide - pad * 2 else wide - pad * 2 - taken - (if count > 0 then 14 else 0)
	local top = if over then 5 elseif self.compact then 5 else 10
	local nameTall = if self.compact or over then 23 else 28
	self.name.Position = UDim2.fromOffset(pad, top + 2)
	self.name.Size = UDim2.fromOffset(room, nameTall)
	self.line.Position = UDim2.fromOffset(pad, top + nameTall + 1)
	self.line.Size = UDim2.fromOffset(room, 33)
	write(self)
end

function Tray.layout(self: any, x: number, y: number, wide: number, tall: number, compact: boolean)
	self.wide, self.tall, self.compact = wide, tall, compact
	self.root.Position = UDim2.fromOffset(x, y)
	self.root.Size = UDim2.fromOffset(wide, tall)
	place(self)
end

function Tray.set(self: any, about: About?)
	if about and self.about and self.about.name ~= about.name then
		-- What was said was about another one.
		self.saying = nil
	end
	self.about = about
	self.root.Visible = about ~= nil
	place(self)
end

--[[ Something that has just happened (`good`), or why something cannot be done, in the place of the line. ]]
function Tray.say(self: any, text: string, good: boolean?)
	self.said += 1
	self.good = good == true
	self.saying = text
	write(self)
	local mine = self.said
	task.delay(SAYS, function()
		if self.said == mine and self.saying then
			self.saying = nil
			write(self)
		end
	end)
end

-- Where a controller goes from the tile: the first thing that can be done.
function Tray.button(self: any): GuiButton?
	for index, tape in self.acts do
		if self.about and self.about.acts[index] then
			return tape.holder
		end
	end
	return nil
end

return Tray
