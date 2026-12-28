--[[
	sheets_page — MISSIONS, in a panel of the size THE STREET gives it: the four sheets on every device, empty, half full
	and full; the arrows, a finger across the sheet and the arrow keys; a new stamp that comes down once and is news until
	then; and tonight's dare.
]]

menu()
local ScaleLayer = require(moduleAt("client/UI/ScaleLayer"))
local SafeArea = require(moduleAt("client/UI/SafeArea"))
local Sheets = require(moduleAt("client/UI/Season/Sheets"))
local Config = require(moduleAt("shared/Config/SheetConfig"))
local Season = require(moduleAt("shared/Config/SeasonConfig"))

run(1)
local screen = newInstance("ScreenGui")
screen.Name = "SheetScene"
screen.IgnoreGuiInset = true
screen.DisplayOrder = 500
screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screen.Parent = playerGui
local layer = ScaleLayer.new(screen)
local dark = newInstance("Frame")
dark.Size = UDim2.fromScale(1, 1)
dark.BackgroundColor3 = Color3.fromRGB(11, 10, 8)
dark.Active = true
dark.Parent = layer
local inner = SafeArea.inner(screen, "Inner", layer)
run(0.2)

-- What the street's chrome takes: its header, its tabs and its edges.
local factor = ScaleLayer.getFactor()
local wide, tall = DEVICE.w / factor, DEVICE.h / factor
local layout = if tall < 620 then "low" elseif wide < 700 then "narrow" else "wide"
local panel = newInstance("Frame")
panel.BackgroundColor3 = Color3.fromRGB(21, 20, 15)
panel.BorderSizePixel = 0
local top = if layout == "low" then 52 else 118
panel.Position = UDim2.fromOffset(if layout == "wide" then 24 else 0, top)
panel.Size = UDim2.new(1, if layout == "wide" then -48 else 0, 1, -top - (if layout == "low" then 4 else 20))
panel.Parent = inner

local function full()
	local out = {}
	for _, stamp in Config.Stamps do
		out[stamp.id] = true
	end
	return out
end
local function say(sheets, season)
	hear("ProgressionSynced", {
		xp = 0,
		level = 3,
		into = 0,
		cost = 100,
		scrip = 100,
		passTier = 0,
		quests = {},
		weekly = {},
		sheets = sheets,
		season = season,
	})
	run(0.3)
end

if CFG.extra.season then
	Season.StartsAt = os.time() - 86400
end
local had = {
	Zombieville = { Out = true, Clean = true, Held = true },
	Clinton = {},
	Crossroads = {
		Out = true,
		Alone = true,
		Wally = true,
		Hard = true,
		Room = true,
		Quiet = true,
		Held = true,
	},
	Backrooms = full(),
}
say(had)
-- What the menu's own first word did not have is news here. It is looked at once, to begin with nothing new.
local page = Sheets.new(panel, layout)
for _ = 1, #Config.Maps do
	run(8)
	if page.focus() then
		tap(page.focus())
	end
end
expect(not page.news(), "everything has been looked at")
page.destroy()
run(0.2)
workspace:SetAttribute("FL_Dare", "Clinton:Clean")
page = Sheets.new(panel, layout)
run(1)

local written = {}
local function boards()
	local root = panel:FindFirstChild("Sheets")
	local out = {}
	for _, map in Config.Maps do
		local board = root:FindFirstChild(map)
		if board and board.Visible then
			table.insert(out, map)
		end
	end
	return out
end
local function look(name)
	SHOT("sheets_" .. name)
	checkFingers(screen, name)
	checkGlass(screen, name)
	for _, each in spills(screen) do
		expect(false, "%s: %s runs over its box", name, tostring(each.text or each))
	end
end
look("first")

local there = #boards()
local one = there < 4
expect(if layout == "wide" then there > 1 else there == 1, "%d sheets in %s", there, layout)
if there == 2 then
	expect(boards()[1] == "Zombieville" and boards()[2] == "Clinton", "the two with tonight's")
	tap(page.focus())
	run(0.5)
	expect(boards()[1] == "Crossroads" and boards()[2] == "Backrooms", "the other two")
	look("second")
	tap(page.focus())
	run(0.5)
	expect(boards()[1] == "Zombieville", "round again: %s", boards()[1])
elseif one then
	expect(boards()[1] == "Clinton", "it opens on tonight's: %s", boards()[1])
	local on = page.focus()
	expect(on ~= nil, "a controller has something to start on")
	tap(on)
	run(0.5)
	expect(boards()[1] == "Crossroads", "the next one: %s", boards()[1])
	look("second")
	tap(on)
	run(0.5)
	look("full")
	tap(on)
	run(0.5)
	expect(boards()[1] == "Zombieville", "round again: %s", boards()[1])
	look("third")
	if DEVICE.touch then
		local x, y, w, h = absolute(panel)
		drag({ x + w * 0.6, y + h * 0.5 }, -140, 6, 0.25)
		run(0.5)
		expect(boards()[1] == "Clinton", "a finger to the left: %s", boards()[1])
		drag({ x + w * 0.4, y + h * 0.5 }, 140, 6, 0.25)
		run(0.5)
		expect(boards()[1] == "Zombieville", "and to the right: %s", boards()[1])
		drag({ x + w * 0.4, y + h * 0.3 }, 20, 90, 0.25)
		run(0.5)
		expect(boards()[1] == "Zombieville", "down is not a turn: %s", boards()[1])
	end
else
	expect(page.focus() == nil, "nothing to press")
end

-- A round, and two stamps more.
had.Zombieville = { Out = true, Clean = true, Held = true, Wally = true, Room = true }
say(had)
expect(sent ~= nil, "nothing is asked for")
if one then
	run(0.05)
end
run(2)
expect(not page.news(), "both were stamped before one's eyes")
look("stamped")

-- On a sheet that is not looked at, or behind a tab that is not there: still news.
panel.Visible = false
had.Backrooms = full()
had.Clinton = { Out = true }
say(had)
run(1)
expect(page.news(), "nobody has looked yet")
panel.Visible = true
page.refresh()
run(0.2)
if there == 1 then
	expect(page.news(), "it is on another sheet")
	tap(page.focus())
end
run(2)
expect(not page.news(), "and now somebody has")

page.destroy()
run(0.2)
expect(panel:FindFirstChild("Sheets") == nil, "nothing is left of it")
expect(not Sheets.hasNews(), "nothing new without a page either")
