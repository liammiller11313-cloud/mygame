--!nonstrict
--[[
	Ways — HOW THE LAMPS GO ON: a slip of paper beside the gift on THE STREET, for screens that have the room.

	What lights the most tonight, first, and only what this player can still do: an order that is done today is not a way
	any more. The watts are SeasonConfig's own, so the slip cannot promise what the round does not pay.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Registry = require(Shared.Util.Registry)
local SeasonConfig = require(Shared.Config.SeasonConfig)
local SheetConfig = require(Shared.Config.SheetConfig)
local UITheme = require(Shared.Config.UITheme)

local Paper = require(script.Parent.Parent.Gunsmith.Paper)
local ShopTag = require(script.Parent.Parent.ShopTag)
local Widgets = require(script.Parent.Parent.Widgets)

local FONT = UITheme.Font
local SMITH = UITheme.Gunsmith
local LINES = 4

local Ways = {}
Ways.__index = Ways

local function openOf(method: string): number
	local mirror = Registry.find("ProgressionController")
	local ok, view = pcall(function()
		return mirror[method](mirror)
	end)
	local open = 0
	for _, each in if ok and typeof(view) == "table" then view else {} do
		open += if each.complete then 0 else 1
	end
	return open
end

local function stampsOpen(): number
	local mirror = Registry.find("ProgressionController")
	local sheets = if mirror then mirror:getSheets() else {}
	local open = 0
	for _, map in SheetConfig.Maps do
		for _, stamp in SheetConfig.Stamps do
			open += if sheets[map] and sheets[map][stamp.id] then 0 else 1
		end
	end
	return open
end

--[[ { { what, how many watts, "EACH" or "" } }, the best first. `sheets`: whether there are mission sheets. ]]
function Ways.list(sheets: boolean): { { any } }
	local W = SeasonConfig.Watts
	local out = { { "THE FIRST ROUND OF A DAY", W.FirstRound, "" } }
	local daily, weekly = openOf("questView"), openOf("weeklyView")
	if weekly > 0 then
		table.insert(out, { string.format("THIS WEEK'S ORDERS  ·  %d OPEN", weekly), W.Week, "EACH" })
	end
	if sheets then
		local stamps = stampsOpen()
		if stamps > 0 then
			table.insert(out, { string.format("MISSION STAMPS  ·  %d OPEN", stamps), W.Stamp, "EACH" })
		end
	end
	if daily > 0 then
		table.insert(out, { string.format("TODAY'S ORDERS  ·  %d OPEN", daily), W.Order, "EACH" })
	end
	table.insert(out, { "WIN A ROUND, ON MEDIUM", W.Win, "" })
	table.insert(out, { "EVERY WAVE YOU REACH", W.Wave, "" })
	return out
end

-- With all of them lit there is no way left to tell: what came of it instead.
local function done(season: any): { { any } }
	local taken, bought, second = 0, 0, 0
	for index, lamp in SeasonConfig.Lamps do
		taken += if SeasonConfig.has(season.taken, index) then 1 else 0
		if lamp.more then
			second += 1
			bought += if SeasonConfig.has(season.bought, index) then 1 else 0
		end
	end
	local all = #SeasonConfig.Lamps
	return {
		{ "LAMPS LIT", string.format("%d OF %d", all, all) },
		{ "GIFTS TAKEN", string.format("%d OF %d", taken, all) },
		{ "GIFTS FOR SCRIP", string.format("%d OF %d", bought, second) },
	}
end

function Ways.new(parent: GuiObject)
	local root = Widgets.frame(parent, "Ways", SMITH.Paper, 1)
	root.Active = true
	Widgets.round(Paper.shadow(root, 0, 6), 4)
	local sheet = Widgets.frame(root, "Sheet", SMITH.Paper, 0)
	sheet.Size = UDim2.fromScale(1, 1)
	Paper.aged(sheet, Color3.fromRGB(206, 196, 176))
	Widgets.round(sheet, 4)
	-- Out of a ruled block: the red line down its margin.
	local margin = Widgets.frame(sheet, "Margin", SMITH.Label, 0.7)
	margin.Position = UDim2.fromOffset(20, 0)
	margin.Size = UDim2.new(0, 1.5, 1, 0)
	local tape = Widgets.frame(sheet, "Tape", SMITH.Tape, 0.1)
	tape.AnchorPoint = Vector2.new(0.5, 0.5)
	tape.Position = UDim2.new(0.5, 0, 0, 0)
	tape.Size = UDim2.fromOffset(96, 22)
	tape.Rotation = -2
	local title = Widgets.label(sheet, "Title", FONT.Stencil, 22, SMITH.Ink)
	title.Text = "HOW THE LAMPS GO ON"
	local lines = {}
	for index = 1, LINES do
		local what = Widgets.label(sheet, "What", FONT.Body, 17, SMITH.Ink)
		local watts = Widgets.label(sheet, "Watts", FONT.Stencil, 20, SMITH.Better)
		watts.TextXAlignment = Enum.TextXAlignment.Right
		local rule = Widgets.frame(sheet, "Rule", SMITH.Rule, 0)
		lines[index] = { what = what, watts = watts, rule = rule }
	end
	local foot = Widgets.label(sheet, "Foot", FONT.Body, 14, SMITH.InkSoft)
	foot.TextWrapped = true
	foot.Text = "WHAT YOU MISS COMES BACK ONE DAY, FOR SCRIP."
	return setmetatable(
		{ root = root, title = title, lines = lines, foot = foot, wide = 0, tall = 0, sheets = false },
		Ways
	)
end

-- `season` as UI/SeasonController has it, or nil.
function Ways.refresh(self: any, season: any)
	local all = season ~= nil and season.lit >= #SeasonConfig.Lamps
	local list = if all then done(season) else Ways.list(self.sheets)
	self.title.Text = if all then "THE STREET IS LIT" else "HOW THE LAMPS GO ON"
	local wide, tall = self.wide, self.tall
	if wide <= 0 then
		return
	end
	local left, right = 34, wide - 20
	local ink = ShopTag.width(self.title.Text, 24, FONT.Stencil)
	self.title.TextSize = math.min(24, math.floor(24 * (right - left) / ink))
	self.title.Position = UDim2.fromOffset(left, 20)
	self.title.Size = UDim2.fromOffset(right - left, 30)
	local top, step = 58, math.min((tall - 58 - 44) / LINES, 46)
	for index, line in self.lines do
		local entry = list[index]
		line.what.Visible, line.watts.Visible, line.rule.Visible = entry ~= nil, entry ~= nil, entry ~= nil
		if entry then
			local y = top + (index - 1) * step
			line.watts.Text = if all
				then entry[2]
				else "+" .. entry[2] .. (if entry[3] ~= "" then " " .. entry[3] else "")
			local beside = ShopTag.width(line.watts.Text, 20, FONT.Stencil) + 6
			line.watts.Position = UDim2.fromOffset(right - beside, y + 2)
			line.watts.Size = UDim2.fromOffset(beside, step - 2)
			line.what.Text = entry[1]
			local room = right - left - beside - 8
			local words = ShopTag.width(entry[1], 17, FONT.Body)
			line.what.TextSize = math.max(math.min(17, math.floor(17 * room / words)), 11)
			line.what.Position = UDim2.fromOffset(left, y)
			line.what.Size = UDim2.fromOffset(room, step - 2)
			line.rule.Position = UDim2.fromOffset(left, y + step - 2)
			line.rule.Size = UDim2.fromOffset(right - left, 1)
		end
	end
	self.foot.Position = UDim2.fromOffset(left, tall - 40)
	self.foot.Size = UDim2.fromOffset(right - left, 32)
end

function Ways.layout(self: any, x: number, y: number, wide: number, tall: number)
	self.root.Position = UDim2.fromOffset(x, y)
	self.root.Size = UDim2.fromOffset(wide, tall)
	self.wide, self.tall = wide, tall
	self:refresh()
end

return Ways
