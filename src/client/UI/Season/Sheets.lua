--!nonstrict
--[[
	Sheets: MISSIONS, the second tab of THE STREET (UI/SeasonController). Four mission sheets on their clipboards, one a map.

		local sheets = Sheets.new(parent, "wide")   -- or "low", "narrow"
		sheets.refresh()     -- whenever the tab is shown, and whenever something came from the server
		sheets.focus()       -- what a controller starts on, or nil where there is nothing to press
		sheets.news()        -- whether there is a stamp nobody has looked at yet
		sheets.destroy()

	It fills `parent` and follows its size. Everything it shows is ProgressionController's (`getSheets`), SheetConfig's and
	MapDossier's.

	── THREE LAYOUTS ───────────────────────────────────────────────────────────
	  wide    all four beside each other, with nothing to press: it is all there to be read. On a tablet, where four would
	          be too narrow, two and two.
	  low     a phone held sideways: one sheet lying on its side, an arrow at each end of it.
	  narrow  a phone held upright or half a window: one sheet, and the two arrows under it.

	What is not all there is turned by an arrow, by a finger drawn across the sheet, or by the arrow keys.

	The finger is heard through UserInputService and not through a clear sheet over the page: one of those eats every press
	on an iPad (docs/LOOK.md, "A sheet nobody sees").

	── A NEW STAMP ─────────────────────────────────────────────────────────────
	Is drawn in pencil first and then comes down on the paper, one after the other, the first time its sheet is looked at.
	What was there when somebody joined is not new. With Reduce Motion they are simply there.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local AudioConfig = require(Shared.Config.AudioConfig)
local Registry = require(Shared.Util.Registry)
local SheetConfig = require(Shared.Config.SheetConfig)
local Trove = require(Shared.Util.Trove)
local UITheme = require(Shared.Config.UITheme)

local Arrow = require(script.Parent.Parent.Arrow)
local SheetBoard = require(script.Parent.SheetBoard)
local UiMotion = require(script.Parent.Parent.UiMotion)
local UiSound = require(script.Parent.Parent.UiSound)
local Widgets = require(script.Parent.Parent.Widgets)

local COLOR = UITheme.Color
local SMITH = UITheme.Gunsmith

local Sheets = {}

export type Layout = "wide" | "low" | "narrow"
export type Page = {
	refresh: () -> (),
	focus: () -> GuiObject?,
	news: () -> boolean,
	destroy: () -> (),
}

-- An upright sheet needs this much to be read, and is never wider or taller than this.
local LEAST_WIDE, LEAST_TALL = 330, 520
local MOST_WIDE, MOST_TALL = 430, 900
-- With fewer than all of them there is more room for each.
local FEW_WIDE = 490
local FLAT_WIDE, FLAT_TALL = 960, 520
local GAP = 16

-- A place for a finger, whatever is drawn on it.
local ARROW = 64
local ARROW_TALL = 116
local FOOT = 66

-- How far and how straight a finger has to go to turn the page, in real points, and how soon.
local SWIPE = 56
local SWIPE_STRAIGHT = 1.6
local SWIPE_TIME = 0.9
local SLIDE = 70
local SLIDE_INFO = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local FIRST_AFTER = 0.35
local NEXT_AFTER = 0.3

-- ── what has been looked at ─────────────────────────────────────────────────

--[[ For as long as the game runs, so that a page that is closed and opened again tells nothing twice. Filled with what is
     there as the first word comes from the server, which is what somebody had before today. ]]
local seen: { [string]: boolean } = {}
local counting = false
-- The sheet that was looked at last.
local lastMap: string? = nil

local function progression(): any
	return Registry.find("ProgressionController")
end

local function sheets(): { [string]: { [string]: boolean } }
	local source = progression()
	return if source and typeof(source.getSheets) == "function" then source:getSheets() else {}
end

local function keyOf(map: string, id: string): string
	return map .. ":" .. id
end

local function startCounting()
	local source = progression()
	if counting or not source or not source:isReady() then
		return
	end
	counting = true
	for map, sheet in sheets() do
		for id in sheet do
			seen[keyOf(map, id)] = true
		end
	end
end

-- The new ones of one map, or nil when there are none.
local function newOn(map: string): { [string]: boolean }?
	local out = nil
	if counting then
		for id in sheets()[map] or {} do
			if not seen[keyOf(map, id)] and SheetConfig.get(id) then
				out = out or {}
				out[id] = true
			end
		end
	end
	return out
end

--[[ Whether there is a stamp nobody has looked at yet, for a page that has not been built either. ]]
function Sheets.hasNews(): boolean
	startCounting()
	for _, map in SheetConfig.Maps do
		if newOn(map) then
			return true
		end
	end
	return false
end

--[[ What somebody has as they join is only known once: this module is asked for while the client starts, and listens from
     then on. ]]
task.defer(function()
	local source = progression()
	if source and source.changed then
		source.changed:connect(startCounting)
	end
	startCounting()
end)

-- The stamp Wally asks for, while a round is on: which map's, and which.
local function dareNow(): (string?, string?)
	local dare = Workspace:GetAttribute(Attributes.Game.Dare)
	if typeof(dare) ~= "string" then
		return nil, nil
	end
	local map, id = string.match(dare, "^(%w+):(%w+)$")
	if map and SheetConfig.isMap(map) and SheetConfig.get(id) then
		return map, id
	end
	return nil, nil
end

-- ── the page ────────────────────────────────────────────────────────────────

local function isShown(object: Instance): boolean
	local at: Instance? = object
	while at and at ~= game do
		if at:IsA("GuiObject") and not at.Visible then
			return false
		elseif at:IsA("ScreenGui") then
			return at.Enabled
		end
		at = at.Parent
	end
	return false
end

--[[ The sheet to begin with, where there is one at a time: the one with something new on it, tonight's, the one that was
     looked at last, or the first that is not full. ]]
local function firstSheet(): number
	local dared = dareNow()
	local maps = SheetConfig.Maps
	for index, map in maps do
		if newOn(map) then
			return index
		end
	end
	local index = table.find(maps, dared or "") or table.find(maps, lastMap or "")
	if index then
		return index
	end
	for place, map in maps do
		local count = 0
		for _ in sheets()[map] or {} do
			count += 1
		end
		if count < #SheetConfig.Stamps then
			return place
		end
	end
	return 1
end

function Sheets.new(parent: Frame, layout: Layout): Page
	local trove = Trove.new()
	local maps = SheetConfig.Maps
	local root = Widgets.frame(parent, "Sheets", COLOR.Background, 1)
	root.Size = UDim2.fromScale(1, 1)
	trove:add(root)

	local boards: { [string]: any } = {}
	-- How many are beside each other, and the first of them.
	local per = 1
	local current = firstSheet()
	local slides: { Tween } = {}
	local alive = true
	-- Whether one after the other is being stamped just now.
	local stamping = false

	local function isPaged(): boolean
		return per < #maps
	end

	local function isOpen(index: number): boolean
		return index >= current and index < current + per
	end

	local function boardOf(index: number): any
		local map = maps[index]
		local board = boards[map]
		if not board then
			board = SheetBoard.new(root, map, index)
			boards[map] = board
		end
		return board
	end

	-- ── the arrows and the four little sheets between them ──
	local function arrow(name: string, turn: number)
		local button = Widgets.button(root, name)
		button.AnchorPoint = Vector2.new(0.5, 0.5)
		button.Visible = false
		local plate = Widgets.frame(button, "Plate", COLOR.PanelRaised, 0)
		plate.Size = UDim2.fromScale(1, 1)
		local edge = Widgets.edge(plate, 10, COLOR.Border, 1.5)
		local sign = Arrow.new(plate, "Sign", 24, COLOR.AccentBright)
		sign.Position = UDim2.fromScale(0.5, 0.5)
		sign.Rotation = turn
		trove:connect(button.MouseEnter, function()
			edge.Color = COLOR.BorderBright
		end)
		trove:connect(button.MouseLeave, function()
			edge.Color = COLOR.Border
		end)
		Widgets.press(trove, button, function(down: boolean)
			plate.BackgroundColor3 = if down then COLOR.Background else COLOR.PanelRaised
		end)
		return button
	end
	local back, on = arrow("Before", -90), arrow("After", 90)
	local pips = {}
	for index in maps do
		local pip = Widgets.frame(root, "Pip", SMITH.PaperFar, 0)
		pip.AnchorPoint = Vector2.new(0.5, 0.5)
		pip.Visible = false
		Widgets.round(pip, 2)
		pips[index] = pip
	end

	local function options(map: string): any
		local dared, id = dareNow()
		return { dare = if dared == map then id else nil, hidden = newOn(map) }
	end

	local function drawAll()
		for index, map in maps do
			local board = boards[map]
			if board and isOpen(index) then
				board:draw(sheets()[map] or {}, options(map))
			end
		end
	end

	--[[ Brings the new ones down on what is looked at, one after the other. What is not looked at stays new. ]]
	local function stampNew()
		if stamping or not isShown(root) then
			return
		end
		local waiting = false
		for index, map in maps do
			waiting = waiting or (isOpen(index) and newOn(map) ~= nil)
		end
		if not waiting then
			return
		end
		stamping = true
		trove:add(task.spawn(function()
			task.wait(FIRST_AFTER)
			while alive and isShown(root) do
				local map, id
				for index, each in maps do
					local fresh = if isOpen(index) then newOn(each) else nil
					for _, stamp in SheetConfig.Stamps do
						if not id and fresh and fresh[stamp.id] then
							map, id = each, stamp.id
						end
					end
				end
				if not id then
					break
				end
				seen[keyOf(map, id)] = true
				boardOf(table.find(maps, map) :: number):stamp(id, sheets()[map] or {}, options(map))
				task.wait(NEXT_AFTER)
			end
			stamping = false
		end))
	end

	local function place()
		local size = root.AbsoluteSize
		--[[ In the sheet's own points: whatever scale this lies under is on both. ]]
		local scale = 1
		local at: Instance? = root.Parent
		while at and at:IsA("GuiObject") do
			local own = at:FindFirstChildOfClass("UIScale")
			scale *= if own then own.Scale else 1
			at = at.Parent
		end
		local wide, tall = size.X / math.max(scale, 0.01), size.Y / math.max(scale, 0.01)
		if wide < 60 or tall < 60 then
			return
		end
		local form = if layout == "low" or tall < LEAST_TALL then "flat" else "tall"
		per = 1
		for _, count in if layout == "wide" and form == "tall" then { #maps, 2 } else {} do
			if per == 1 and (wide - GAP * (count + 1)) / count >= LEAST_WIDE then
				per = count
			end
		end
		current = math.floor((current - 1) / per) * per + 1
		for _, slide in slides do
			slide:Cancel()
		end
		table.clear(slides)

		if form == "tall" then
			local paged = isPaged()
			local foot = if paged then FOOT else 0
			local w = math.min((wide - GAP * (per + 1)) / per, if paged then FEW_WIDE else MOST_WIDE)
			if per == 1 then
				w = math.min(wide - 12, FEW_WIDE)
			end
			local h = math.min(tall - foot - 14, MOST_TALL)
			local gap = math.min((wide - w * per) / (per + 1), 40)
			local left = (wide - w * per - gap * (per - 1)) / 2
			local top = math.max((tall - foot - h) / 2, 8)
			for place = 1, per do
				-- Hung by hand: the second and the fourth a little lower than their neighbors.
				local lower = if place % 2 == 0 then 5 else 0
				boardOf(current + place - 1):layout(
					left + (place - 1) * (w + gap),
					top + lower,
					w,
					h - 5,
					"tall"
				)
			end
			local right = left + w * per + gap * (per - 1)
			local middle = top + h + FOOT / 2 + 4
			for index, button in { back, on } do
				button.Size = UDim2.fromOffset(96, FOOT - 8)
				button.Position = UDim2.fromOffset(if index == 1 then left + 48 else right - 48, middle)
			end
			for index, pip in pips do
				pip.Position = UDim2.fromOffset(wide / 2 + (index - (#maps + 1) / 2) * 26, middle)
			end
		else
			local side = ARROW + 10
			local w = math.min(wide - side * 2, FLAT_WIDE)
			local h = math.min(tall - 12, FLAT_TALL)
			local left = (wide - w) / 2
			boardOf(current):layout(left, (tall - h) / 2 + 4, w, h - 4, "flat")
			for index, button in { back, on } do
				button.Size = UDim2.fromOffset(ARROW, math.min(ARROW_TALL, h))
				button.Position =
					UDim2.fromOffset(if index == 1 then left - side / 2 else left + w + side / 2, tall / 2)
			end
		end
		back.Visible, on.Visible = isPaged(), isPaged()
		for index, pip in pips do
			pip.Visible = isPaged() and form == "tall"
			pip.Size = if isOpen(index) then UDim2.fromOffset(16, 22) else UDim2.fromOffset(12, 17)
			pip.BackgroundColor3 = if isOpen(index) then COLOR.Accent else SMITH.PaperFar
		end
		for index, map in maps do
			if boards[map] then
				boards[map]:show(isOpen(index))
			end
		end
	end

	local function refresh()
		if not alive then
			return
		end
		startCounting()
		place()
		drawAll()
		stampNew()
	end

	-- What moves by itself is only followed while somebody is looking: whoever shows the page asks for `refresh`.
	local function follow()
		if isShown(root) then
			refresh()
		end
	end

	local function turn(step: number)
		if not isPaged() or not alive then
			return
		end
		current = (current - 1 + step * per) % #maps + 1
		lastMap = maps[current]
		UiSound.play(AudioConfig.UI.MenuPage)
		refresh()
		if not UiMotion.isReduced() then
			-- What is new comes from the side it was fetched from.
			for index = current, current + per - 1 do
				local holder = boardOf(index).holder
				local rest = holder.Position
				holder.Position = rest + UDim2.fromOffset(SLIDE * step, 0)
				local slide = TweenService:Create(holder, SLIDE_INFO, { Position = rest })
				table.insert(slides, slide)
				slide:Play()
			end
		end
	end

	trove:connect(back.Activated, function()
		turn(-1)
	end)
	trove:connect(on.Activated, function()
		turn(1)
	end)
	trove:connect(root:GetPropertyChangedSignal("AbsoluteSize"), follow)
	trove:connect(parent:GetPropertyChangedSignal("Visible"), follow)
	trove:connect(Workspace:GetAttributeChangedSignal(Attributes.Game.Dare), follow)
	local source = progression()
	if source and source.changed then
		trove:add(source.changed:connect(follow))
	end

	-- ── a finger across the sheet ──
	local finger: InputObject? = nil
	local from, since = Vector3.zero, 0
	trove:connect(UserInputService.InputBegan, function(input: InputObject)
		if
			input.UserInputType ~= Enum.UserInputType.Touch
			or finger
			or not isPaged()
			or not isShown(root)
		then
			return
		end
		local at, size = root.AbsolutePosition, root.AbsoluteSize
		local x, y = input.Position.X, input.Position.Y
		if x >= at.X and x <= at.X + size.X and y >= at.Y and y <= at.Y + size.Y then
			finger, from, since = input, input.Position, os.clock()
		end
	end)
	trove:connect(UserInputService.InputEnded, function(input: InputObject)
		if input ~= finger then
			return
		end
		finger = nil
		local moved = input.Position - from
		if
			os.clock() - since <= SWIPE_TIME
			and math.abs(moved.X) >= SWIPE
			and math.abs(moved.X) >= math.abs(moved.Y) * SWIPE_STRAIGHT
			and isShown(root)
		then
			turn(if moved.X < 0 then 1 else -1)
		end
	end)
	trove:connect(UserInputService.InputBegan, function(input: InputObject, taken: boolean)
		if taken or not isPaged() or not isShown(root) then
			return
		end
		if input.KeyCode == Enum.KeyCode.Left then
			turn(-1)
		elseif input.KeyCode == Enum.KeyCode.Right then
			turn(1)
		end
	end)

	refresh()

	return {
		refresh = refresh,
		focus = function(): GuiObject?
			return if isPaged() and alive then on else nil
		end,
		news = Sheets.hasNews,
		destroy = function()
			alive = false
			trove:destroy()
		end,
	}
end

return Sheets
