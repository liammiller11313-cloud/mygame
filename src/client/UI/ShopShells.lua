--!nonstrict
--[[
	ShopShells — a gun's numbers, as shells standing on the counter, beside the
	gun you carry now.

	The shop had six thin bars. A bar says how good a gun is among all guns, and
	nobody stands at a counter asking that. They ask whether it is better than the
	one in their hands, and had to remember the other one's bars to find out.

	So every number is a row of ten shells, and the row has both guns in it:

	  brass          both of them have it
	  bright brass   this one has it and yours does not: what you would gain
	  a hollow ring  yours has it and this one does not: what you would lose
	  nothing        neither

	Brighter or hollow, and never green or red: it is told by shape and by light,
	so it is told to everybody, and red here still only means something is wrong.
	Beside the row stand the two numbers themselves, this gun's large and yours
	small under yours by name.

	── HOW A NUMBER BECOMES SHELLS ──────────────────────────────────────────────
	The controller's business: it knows the roster and which way is better. What
	arrives here is, for each row, a word, two pieces of text and two counts from
	1 to 10.

	── MOTION ───────────────────────────────────────────────────────────────────
	A new gun counts its shells in from the left, a shell at a time, one row a
	breath behind the row above. That is a frame loop which stands only while a row
	is still counting. Under Reduce Motion the shells are simply there.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Trove = require(Shared.Util.Trove)
local UITheme = require(Shared.Config.UITheme)

local UiMotion = require(script.Parent.UiMotion)
local Widgets = require(script.Parent.Widgets)

local COLOR = UITheme.Color
local FONT = UITheme.Font
local SHOP = UITheme.Shop
local SHOP_FX = UITheme.ShopFx
local TEXT = UITheme.TextSize

local COUNT = 10

--[[ A shell is one frame: a case, and the bullet in it, which is the same frame's
     top third in a darker metal. A hard edge in a gradient, two points a hair
     apart. ]]
local METAL = ColorSequence.new({
	ColorSequenceKeypoint.new(0, SHOP.Tip),
	ColorSequenceKeypoint.new(0.34, SHOP.TipFoot),
	ColorSequenceKeypoint.new(0.35, Color3.new(1, 1, 1)),
	ColorSequenceKeypoint.new(1, SHOP.CaseFoot),
})

export type Line = {
	word: string,
	value: string,
	shells: number,
	-- The gun you carry, or nil when there is nothing to hold it against.
	yours: string?,
	yoursShells: number?,
	-- Better than yours, by however little: two guns can share a shell and not a number.
	better: boolean?,
}

type Look = "both" | "more" | "less" | "none"

local ShopShells = {}
ShopShells.__index = ShopShells

local function paint(shell: any, look: Look)
	if shell.look == look then
		return
	end
	shell.look = look
	local frame = shell.frame
	frame.BackgroundTransparency = if look == "less" then 1 elseif look == "none" then 0.35 else 0
	frame.BackgroundColor3 = if look == "more"
		then SHOP.BrassMore
		elseif look == "both" then SHOP.Brass
		else SHOP.Empty
	shell.edge.Enabled = look == "less"
end

local function buildRow(parent: Instance, index: number)
	local holder = Widgets.frame(parent, "Row" .. index, COLOR.Panel, 1)
	local word = Widgets.label(holder, "Word", FONT.Body, TEXT.Small, COLOR.TextSecondary)
	local value = Widgets.label(holder, "Value", FONT.Heading, TEXT.Large, COLOR.TextPrimary)
	value.TextXAlignment = Enum.TextXAlignment.Right
	local yours = Widgets.label(holder, "Yours", FONT.Numeric, TEXT.Small, COLOR.TextSecondary)
	yours.TextXAlignment = Enum.TextXAlignment.Right
	local shells = {}
	for at = 1, COUNT do
		local frame = Widgets.frame(holder, "Shell" .. at, SHOP.Empty, 0.35)
		frame.AnchorPoint = Vector2.new(0, 0.5)
		Widgets.round(frame, 5)
		local metal = Instance.new("UIGradient")
		metal.Rotation = 90
		metal.Color = METAL
		metal.Parent = frame
		local edge = Widgets.stroke(frame, SHOP.Spent, 1.5)
		edge.Enabled = false
		shells[at] = { frame = frame, edge = edge, look = "none" }
	end
	return {
		holder = holder,
		word = word,
		value = value,
		yours = yours,
		shells = shells,
		-- How many shells of this row stand by now, and what it is counting to.
		shown = 0,
		target = 0,
		against = nil :: number?,
		delay = 0,
	}
end

function ShopShells.new(parent: Instance, rows: number)
	local holder = Widgets.frame(parent, "Shells", COLOR.Panel, 1)
	local heading = Widgets.label(holder, "YoursName", FONT.Body, TEXT.Tiny, COLOR.TextDim)
	heading.TextXAlignment = Enum.TextXAlignment.Right
	heading.TextTruncate = Enum.TextTruncate.AtEnd
	local self = setmetatable({
		holder = holder,
		heading = heading,
		rows = {},
		loop = Trove.new(),
		clock = 0,
		moving = false,
	}, ShopShells)
	for index = 1, rows do
		self.rows[index] = buildRow(holder, index)
	end
	return self
end

--[[ `width` across, `row` for each number, `compact` for a phone. The line over
     the numbers that names your gun is `heading` tall. ]]
function ShopShells.layout(self: any, width: number, row: number, compact: boolean)
	local top = TEXT.Tiny + 3
	local word = if compact then 74 else 84
	local value = if compact then 44 else 58
	local yours = if compact then 52 else 78
	local room = width - word - value - yours - 10
	-- As wide as they stand well, and no wider: ten posts are not a row of shells.
	local pitch = math.floor(math.min(room / COUNT, if compact then 16 else 24))
	local tall = math.floor(row * 0.8)
	-- Slim, however far apart they stand: a square one is a box and not a shell.
	local across = math.max(math.floor(math.min(pitch * 0.66, tall * 0.5)), 5)
	local after = word + pitch * COUNT
	self.holder.Size = UDim2.fromOffset(width, top + row * #self.rows)
	-- The name may start over the shells: nothing else is on that line.
	self.heading.Position = UDim2.fromOffset(word, 0)
	self.heading.Size = UDim2.fromOffset(after - word + value + yours, TEXT.Tiny + 2)
	for index, each in self.rows do
		each.holder.Position = UDim2.fromOffset(0, top + (index - 1) * row)
		each.holder.Size = UDim2.fromOffset(width, row)
		each.word.Size = UDim2.new(0, word, 1, 0)
		each.word.TextSize = TEXT.Small
		each.value.Position = UDim2.fromOffset(after, 0)
		each.value.Size = UDim2.new(0, value, 1, 0)
		each.value.TextSize = if compact then TEXT.Body else TEXT.Large
		each.yours.Position = UDim2.fromOffset(after + value, 0)
		each.yours.Size = UDim2.new(0, yours, 1, 0)
		for at, shell in each.shells do
			shell.frame.Position = UDim2.new(0, word + (at - 1) * pitch, 0.5, 0)
			shell.frame.Size = UDim2.fromOffset(across, tall)
		end
	end
end

local function paintRow(row: any)
	local against = row.against
	for at, shell in row.shells do
		local has = at <= row.shown
		local had = against ~= nil and at <= against
		if has then
			paint(shell, if against == nil or had then "both" else "more")
		else
			-- Only once the row has counted out: a loss is what is left, not what is coming.
			paint(shell, if had and row.shown >= row.target then "less" else "none")
		end
	end
end

local function step(self: any, dt: number)
	self.clock += dt
	local moving = false
	for _, row in self.rows do
		if row.shown < row.target then
			local due = math.floor((self.clock - row.delay) / SHOP_FX.StatTime * COUNT)
			local shown = math.clamp(due, 0, row.target)
			if shown ~= row.shown then
				row.shown = shown
				paintRow(row)
			end
			moving = moving or shown < row.target
		end
	end
	if not moving then
		self.moving = false
		self.loop:clean()
	end
end

--[[
	Shows `lines`, one a row, and hides the rows there is nothing for. `name` is
	the gun they are held against, or "" for none. `wait` holds the counting back:
	an opening waits for the lamp, because shells counted out in the dark are shells
	nobody saw. The same gun drawn again keeps every shell where it stands.
]]
function ShopShells.draw(self: any, lines: { Line }, name: string, wait: number)
	self.heading.Text = name
	self.heading.Visible = name ~= "" and #lines > 0
	local still = UiMotion.isReduced()
	local counting = false
	self.clock = 0
	for index, row in self.rows do
		local line = lines[index]
		row.holder.Visible = line ~= nil
		if not line then
			row.shown, row.target, row.against = 0, 0, nil
			continue
		end
		row.word.Text = line.word
		row.value.Text = line.value
		row.value.TextColor3 = if line.better then COLOR.AccentBright else COLOR.TextPrimary
		row.yours.Text = line.yours or ""
		local same = row.target == line.shells and row.against == line.yoursShells
		row.target, row.against = line.shells, line.yoursShells
		if still or (same and wait == 0) then
			row.shown = row.target
		else
			row.shown = 0
			row.delay = wait + (index - 1) * SHOP_FX.StatStagger
			counting = true
		end
		paintRow(row)
	end
	if counting and not self.moving then
		self.moving = true
		self.loop:connect(RunService.RenderStepped, function(dt: number)
			step(self, dt)
		end)
	end
end

-- Everything counted, now. For the shop closing.
function ShopShells.settle(self: any)
	self.moving = false
	self.loop:clean()
	for _, row in self.rows do
		row.shown = row.target
		paintRow(row)
	end
end

function ShopShells.destroy(self: any)
	self.loop:destroy()
end

return ShopShells
