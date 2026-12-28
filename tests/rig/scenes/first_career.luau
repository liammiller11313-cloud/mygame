--[[
	first_career — what somebody sees of their first match, in the menu: the orders of the day with the first match among
	them, and THIS WEEK still within reach of a thumb; the service record with its new rows; the card that names what a
	first match paid; and the award after the round.
]]

local Menu = menu({ rounds = 1, level = 2, tourPaid = true })
local lifetime = {
	rounds = 1,
	kills = 63,
	headshots = 11,
	revives = 1,
	bestWave = 4,
	wavesSurvived = 3,
	longestRound = 262,
	bestCampaignWave = 6,
	rivalRounds = 2,
	rivalWins = 1,
	bestRound = 1186,
	bestRevives = 1,
}
local Progression = require(moduleAt("shared/Config/ProgressionConfig"))
local function rows(list: any, done: any): any
	local out = {}
	for _, quest in list do
		table.insert(out, { id = quest.id, progress = done[quest.id] or 0 })
	end
	return out
end
local function sync(done: any)
	hear("ProgressionSynced", {
		xp = 900,
		level = 2,
		into = 200,
		cost = 800,
		scrip = 25,
		passTier = 0,
		degraded = false,
		quests = rows(Progression.questsForDay(20000), done),
		weekly = rows(Progression.questsForWeek(2850), {}),
		login = { day = 1, streak = 1, pending = false, dollars = 100, scrip = 5 },
		day = 20000,
		week = 2850,
		lifetime = lifetime,
	})
end
sync({ firstmatch = 1 })
run(1)

local function find(gui: any, text: string): any
	for _, screen in gui:GetChildren() do
		if screen:IsA("ScreenGui") then
			for _, each in words(screen) do
				if string.find(each.object.Text, text, 1, true) then
					return each.object
				end
			end
		end
	end
	return nil
end
local function anywhere(root: any, text: string): any
	for _, each in root:GetDescendants() do
		if each:IsA("TextLabel") and string.find(each.Text, text, 1, true) then
			return each
		end
	end
	return nil
end
-- A list moved up by a thumb, or by a wheel where there is one.
local function push(list: any, far: number)
	if DEVICE.touch then
		drag(list, 0, -far, 0.25)
	else
		wheel(list, -4)
	end
end
local function whole(gui: any, tag: string)
	for _, each in spills(gui) do
		fail(
			"%s: '%s' takes %.0f x %.0f and has %.0f x %.0f",
			tag,
			each.text,
			each.wide,
			each.high,
			each.room,
			each.tall
		)
	end
end

-- ── CAREER ──────────────────────────────────────────────────────────────────
local Career = Registry.find("CareerController")
local gui = playerGui.FL_Career
Career:open()
run(1.5)
expect(Career:isOpen(), "CAREER is open")
expect(anywhere(gui, "First match of the day") ~= nil, "the first match is one of the day's orders")
expect(anywhere(gui, "Win a round") ~= nil or anywhere(gui, "irst win") ~= nil, "and so is the first win")
whole(gui, "career")
checkFingers(gui, "career", { Close = "as it has always been" })
SHOT("career")

local first, week = anywhere(gui, "First match of the day"), anywhere(gui, "THIS WEEK")
local list = first and first:FindFirstAncestorWhichIsA("ScrollingFrame")
expect(list ~= nil and week ~= nil, "the orders are in a list that scrolls")
if list and week then
	if not DEVICE.pad and list.AbsoluteCanvasSize.Y > list.AbsoluteSize.Y + 2 then
		local size = list.AbsoluteSize
		for _ = 1, 6 do
			push(list, size.Y * 0.6)
			run(0.6)
		end
		expect(list.CanvasPosition.Y > 0, "it can be moved")
	end
	run(0.5)
	SHOT("career_week")
	local top, bottom = list.AbsolutePosition.Y, list.AbsolutePosition.Y + list.AbsoluteSize.Y
	local last
	for _, each in list:GetDescendants() do
		if
			each:IsA("TextLabel")
			and each.Name == "Text"
			and (not last or each.AbsolutePosition.Y > last.AbsolutePosition.Y)
		then
			last = each
		end
	end
	if not DEVICE.pad then
		expect(
			last.AbsolutePosition.Y + last.AbsoluteSize.Y <= bottom + 1 and last.AbsolutePosition.Y >= top - 1,
			"the last order can be read (%s)",
			last.Text
		)
	end
end

if not anywhere(gui, "OF 145 MARKS") or not shown(anywhere(gui, "WAVES SURVIVED")) then
	tap(anywhere(gui, "SERVICE RECORD").Parent)
	run(1)
end
for _, text in
	{ "WAVES SURVIVED", "FURTHEST CAMPAIGN WAVE", "LONGEST SURVIVED", "EVERY MAN MATCHES", "EVERY MAN WINS" }
do
	expect(anywhere(gui, text) ~= nil, "the record has a row for %s", text)
end
expect(anywhere(gui, "4:22") ~= nil, "the longest round is written as a time")
whole(gui, "record")
SHOT("record")
local row = anywhere(gui, "LONGEST SURVIVED")
local rows = row and row:FindFirstAncestorWhichIsA("ScrollingFrame")
if rows and not DEVICE.pad then
	for _ = 1, 12 do
		push(rows, rows.AbsoluteSize.Y * 0.6)
		run(0.4)
		if row.AbsolutePosition.Y < rows.AbsolutePosition.Y + rows.AbsoluteSize.Y - 40 then
			break
		end
	end
	SHOT("record_bests")
end
Career:close()
run(0.6)

-- ── the card after a first round ────────────────────────────────────────────
hear("ShowTour", "Paid")
run(2.5)
local card = find(playerGui, "YOUR FIRST MATCH")
expect(card ~= nil, "the card names what the first match paid")
if card then
	local spot = card:FindFirstAncestorWhichIsA("ScreenGui")
	whole(spot, "paid")
	checkGlass(
		spot,
		"paid",
		{ Dark1 = "the dark", Dark2 = "the dark", Dark3 = "the dark", Dark4 = "the dark" }
	)
	SHOT("paid")
end
