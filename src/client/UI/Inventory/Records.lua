--!nonstrict
--[[
	Records — RECORDS in INVENTORY: one's last eight rounds, and what all of them together come to.

	The rounds are written down by the server as each one ends (Economy/RoundBook) and are read off the profile. What
	stands under ALL TIME is the service record that CAREER shows, the same ladders in the same words
	(UI/ServiceRecord), on paper instead of on a screen: nothing is counted here.

	Beside each other where the sheet is wide enough, and else one over the other. Each half scrolls by itself.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameModeConfig = require(Shared.Config.GameModeConfig)
local HardnessConfig = require(Shared.Config.HardnessConfig)
local InventoryConfig = require(Shared.Config.InventoryConfig)
local MapConfig = require(Shared.Config.MapConfig)
local RecordConfig = require(Shared.Config.RecordConfig)
local Registry = require(Shared.Util.Registry)
local UITheme = require(Shared.Config.UITheme)

local GamepadFocus = require(script.Parent.Parent.GamepadFocus)
local Own = require(script.Parent.Own)
local ServiceRecord = require(script.Parent.Parent.ServiceRecord)
local ShopTag = require(script.Parent.Parent.ShopTag)
local Store = require(script.Parent.Store)
local Widgets = require(script.Parent.Parent.Widgets)

local FONT = UITheme.Font
local SMITH = UITheme.Gunsmith
local PANEL = UITheme.Panel

local SLIP = Color3.fromRGB(238, 231, 212)
-- Under this width the two halves are one over the other.
local BESIDE = 560
local ROW, ROW_GAP = 68, 6
local LADDER, FACT, HEADING = 42, 24, 30
local BAR = 4

local commas = Store.commas

-- "12 MIN AGO". The clock is this player's own, which may be a little behind the server's.
local function ago(when: any): string
	local passed = if typeof(when) == "number" then math.max(os.time() - when, 0) else 0
	local minutes = passed // 60
	if minutes < 1 then
		return "JUST NOW"
	elseif minutes < 60 then
		return minutes .. " MIN AGO"
	elseif minutes < 60 * 24 then
		local hours = minutes // 60
		return if hours == 1 then "1 HOUR AGO" else hours .. " HOURS AGO"
	end
	local days = minutes // (60 * 24)
	return if days == 1 then "YESTERDAY" else days .. " DAYS AGO"
end

local function count(value: any, one: string, many: string): string
	local number = if typeof(value) == "number" then value else 0
	return commas(number) .. " " .. (if number == 1 then one else many)
end

local Records = {}
Records.__index = Records

-- ── a round ─────────────────────────────────────────────────────────────────

local function slip(self: any, index: number): any
	local found = self.slips[index]
	if found then
		return found
	end
	local frame = Widgets.frame(self.rounds, "Round", SLIP, 0)
	Widgets.round(frame, 4)
	Widgets.stroke(frame, SMITH.Rule, 1.5)
	found = {
		frame = frame,
		name = Widgets.label(frame, "Map", FONT.Heading, 17, SMITH.Ink),
		what = Widgets.label(frame, "What", FONT.Body, 14, SMITH.Ink),
		did = Widgets.label(frame, "Did", FONT.Body, 14, SMITH.InkSoft),
		ended = Widgets.label(frame, "Ended", FONT.Stencil, 20, SMITH.Ink),
		when = Widgets.label(frame, "When", FONT.Body, 13, SMITH.InkSoft),
	}
	found.ended.TextXAlignment = Enum.TextXAlignment.Right
	found.when.TextXAlignment = Enum.TextXAlignment.Right
	self.slips[index] = found
	return found
end

local function drawRounds(self: any, wide: number)
	local rounds = Own.history()
	local inside = wide - PANEL.ScrollBarWidth - 8
	self.empty.Visible = #rounds == 0
	self.empty.Position = UDim2.fromOffset(4, 6)
	self.empty.Size = UDim2.fromOffset(inside - 8, 60)
	for index, row in rounds do
		local each = slip(self, index)
		each.frame.Visible = true
		each.frame.Position = UDim2.fromOffset(2, 2 + (index - 1) * (ROW + ROW_GAP))
		each.frame.Size = UDim2.fromOffset(inside, ROW)
		local side = 104
		local room = inside - side - 24
		local map = if typeof(row.map) == "string" then MapConfig.get(row.map) else nil
		each.name.Text = if map then map.displayName else string.upper(tostring(row.map or "SOMEWHERE"))
		each.name.Position = UDim2.fromOffset(10, 5)
		each.name.Size = UDim2.fromOffset(room, 21)
		local mode = tostring(row.mode or "")
		-- The short name where the long one would not fit.
		local words = { GameModeConfig.modeTitle(mode, true) }
		local hardness = HardnessConfig.get(row.difficulty)
		if hardness then
			table.insert(words, hardness.name)
		end
		if typeof(row.wave) == "number" and row.wave > 0 then
			table.insert(words, "WAVE " .. row.wave)
		end
		each.what.Text = table.concat(words, "  ·  ")
		each.what.Position = UDim2.fromOffset(10, 26)
		each.what.Size = UDim2.fromOffset(room, 18)
		each.did.Text = count(row.kills, "KILL", "KILLS")
			.. (
				if (tonumber(row.revives) or 0) > 0
					then "  ·  " .. count(row.revives, "REVIVE", "REVIVES")
					else ""
			)
		each.did.Position = UDim2.fromOffset(10, 44)
		each.did.Size = UDim2.fromOffset(room, 18)
		for _, label in { each.what, each.did } do
			label.TextSize = 14
			local ink = ShopTag.width(label.Text, 14, FONT.Body) * 1.04
			if ink > room then
				label.TextSize = math.max(math.floor(14 * room / ink), 12)
			end
		end
		each.ended.Text = if row.won == true then "WON" else "LOST"
		each.ended.TextColor3 = if row.won == true then SMITH.Better else SMITH.InkSoft
		each.ended.Position = UDim2.fromOffset(inside - side - 10, 10)
		each.ended.Size = UDim2.fromOffset(side, 26)
		each.when.Text = ago(row.when)
		each.when.Position = UDim2.fromOffset(inside - side - 10, 42)
		each.when.Size = UDim2.fromOffset(side, 18)
	end
	for index = #rounds + 1, #self.slips do
		self.slips[index].frame.Visible = false
	end
	self.rounds.CanvasSize = UDim2.fromOffset(0, #rounds * (ROW + ROW_GAP) + 2)
end

-- ── all time ────────────────────────────────────────────────────────────────

--[[ The rows are the ladders there are, so they are made once. `draw` hears the width and the record. ]]
local function buildRecord(self: any)
	local y = 0
	local list = self.record
	local function heading(text: string)
		local top = if y == 0 then 0 else y + 8
		local word = Widgets.label(list, "Section", FONT.Stencil, 17, SMITH.Ink)
		word.Position = UDim2.fromOffset(4, top)
		word.Size = UDim2.new(1, -8, 0, HEADING - 6)
		word.Text = text
		y = top + HEADING - 4
	end
	local function fact(text: string, read: (any, { [string]: number }) -> string)
		local top = y
		local name = Widgets.label(list, "Name", FONT.Body, 14, SMITH.InkSoft)
		name.Text = text
		local value = Widgets.label(list, "Value", FONT.Heading, 15, SMITH.Ink)
		value.TextXAlignment = Enum.TextXAlignment.Right
		value.TextTruncate = Enum.TextTruncate.AtEnd
		table.insert(self.rows, function(wide: number, store: any, lifetime: { [string]: number })
			local taken = ShopTag.width(text, 14, FONT.Body) + 16
			name.Position = UDim2.fromOffset(4, top)
			name.Size = UDim2.fromOffset(taken, FACT)
			value.Position = UDim2.fromOffset(taken, top)
			value.Size = UDim2.fromOffset(wide - taken - 4, FACT)
			local said = read(store, lifetime)
			value.Text = if said ~= "" then said else "—"
			ShopTag.fit(value, wide - taken - 4, 15, 12)
		end)
		y += FACT
	end
	local function ladder(each: RecordConfig.Ladder)
		local top = y
		local caption = Widgets.label(list, "Caption", FONT.Body, 13, SMITH.InkSoft)
		caption.Text = each.caption
		local value = Widgets.label(list, "Value", FONT.Heading, 18, SMITH.Ink)
		local after = Widgets.label(list, "Next", FONT.Body, 13, SMITH.InkSoft)
		after.TextXAlignment = Enum.TextXAlignment.Right
		local track = Widgets.frame(list, "Track", SMITH.Rule, 0)
		Widgets.round(track)
		local fill = Widgets.frame(track, "Fill", SMITH.Better, 0)
		Widgets.round(fill)
		table.insert(self.rows, function(wide: number, _store: any, lifetime: { [string]: number })
			local number, comes, complete, share = ServiceRecord.words(each, lifetime)
			caption.Position = UDim2.fromOffset(4, top)
			caption.Size = UDim2.fromOffset(wide - 8, 16)
			value.Text = number
			value.Position = UDim2.fromOffset(4, top + 15)
			value.Size = UDim2.fromOffset(wide * 0.4, 20)
			after.Text = comes
			after.TextColor3 = if complete then SMITH.Better:Lerp(SMITH.Ink, 0.3) else SMITH.InkSoft
			local used = ShopTag.width(number, 18, FONT.Heading) * 1.1 + 14
			after.Position = UDim2.fromOffset(used, top + 15)
			after.Size = UDim2.fromOffset(wide - used - 4, 20)
			after.TextSize = 13
			if ShopTag.width(comes, 13, FONT.Body) * 1.04 > wide - used - 4 then
				after.TextSize = 12
			end
			track.Position = UDim2.fromOffset(4, top + 35)
			track.Size = UDim2.fromOffset(wide - 8, BAR)
			Widgets.setFill(fill, share, BAR)
		end)
		y += LADDER
	end

	for index, each in RecordConfig.Ladders do
		if each.group then
			if index > 1 and not self.bests then
				self.bests = true
				heading("PERSONAL BESTS")
				for _, best in RecordConfig.Bests do
					if not best.onLadder then
						fact(best.caption, function(_store: any, lifetime: any)
							return RecordConfig.bestText(best.stat, lifetime[best.stat])
						end)
					end
				end
			end
			heading(each.group :: string)
			if each.stat == RecordConfig.Mastery.Pistol then
				fact("FAVORITE WEAPON", ServiceRecord.favourite)
			end
		end
		ladder(each)
	end
	list.CanvasSize = UDim2.fromOffset(0, y + 6)
end

-- ── the page ────────────────────────────────────────────────────────────────

function Records.new(host: Instance, trove: any, _context: any)
	local root = Widgets.frame(host, "Records", SMITH.Paper, 1)
	root.Size = UDim2.fromScale(1, 1)
	root.Visible = false
	local function half(name: string, text: string): (TextLabel, ScrollingFrame)
		local title = Widgets.label(root, name .. "Title", FONT.Stencil, 19, SMITH.Ink)
		title.Text = text
		local list = Widgets.scroller(root, name)
		list.ScrollBarImageColor3 = SMITH.InkSoft
		-- Something for a controller to stand on: with it selected the right stick scrolls the list.
		GamepadFocus.style(list)
		return title, list
	end
	local roundsTitle, rounds = half("Rounds", "YOUR LAST ROUNDS")
	local recordTitle, record = half("Record", "ALL TIME")
	local empty = Widgets.label(rounds, "Empty", FONT.Body, 15, SMITH.InkSoft)
	empty.TextWrapped = true
	empty.TextYAlignment = Enum.TextYAlignment.Top
	empty.Text = InventoryConfig.Empty.Records
	local self = setmetatable({
		root = root,
		roundsTitle = roundsTitle,
		rounds = rounds,
		recordTitle = recordTitle,
		record = record,
		empty = empty,
		slips = {},
		rows = {},
		bests = false,
		wide = 0,
		recordWide = 0,
		roundsWide = 0,
	}, Records)
	buildRecord(self)
	trove:add(root)
	return self
end

function Records.refresh(self: any)
	if not self.root.Visible or self.roundsWide <= 0 then
		return
	end
	drawRounds(self, self.roundsWide)
	local store = Registry.find("ProgressionController")
	local lifetime = Own.lifetime()
	if store then
		for _, draw in self.rows do
			draw(self.recordWide - PANEL.ScrollBarWidth - 6, store, lifetime)
		end
	end
end

function Records.show(self: any)
	self.root.Visible = true
	self.rounds.CanvasPosition = Vector2.zero
	self.record.CanvasPosition = Vector2.zero
	self:refresh()
end

function Records.hide(self: any)
	self.root.Visible = false
end

function Records.layout(self: any, wide: number, tall: number, _touch: boolean)
	local function put(title: TextLabel, list: ScrollingFrame, x: number, y: number, w: number, h: number)
		title.Position = UDim2.fromOffset(x + 4, y)
		title.Size = UDim2.fromOffset(w - 8, 26)
		list.Position = UDim2.fromOffset(x, y + 28)
		list.Size = UDim2.fromOffset(w, h - 28)
	end
	if wide >= BESIDE then
		local left = math.floor(wide * 0.52)
		put(self.roundsTitle, self.rounds, 0, 0, left, tall)
		put(self.recordTitle, self.record, left + 16, 0, wide - left - 16, tall)
		self.roundsWide, self.recordWide = left, wide - left - 16
	else
		local over = math.floor(tall * 0.46)
		put(self.roundsTitle, self.rounds, 0, 0, wide, over)
		put(self.recordTitle, self.record, 0, over + 12, wide, tall - over - 12)
		self.roundsWide, self.recordWide = wide, wide
	end
	self:refresh()
end

function Records.arrive(_self: any, _keys: { string }) end

function Records.landing(self: any): GuiObject?
	return self.rounds
end

function Records.back(_self: any): boolean
	return false
end

return Records
