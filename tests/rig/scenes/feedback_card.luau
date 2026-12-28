--[[
	feedback_card — HOW WAS THAT ROUND? as a player has it: when Wally asks and when he does not, a face, a line written
	with the keyboard up, an answer of every kind, and the round that takes somebody who is still writing.
	`part=1` to `5` runs only that part.
]]

guns()
local part = tonumber(CFG.extra.part)
local Menu = menu({ rounds = if part == 5 then 0 else 2 })
run(2)

local Feedback = Registry.find("FeedbackController")
local Settings = Registry.find("SettingsController")
local screen = playerGui.FL_Feedback
local sheet = screen.Scaled.Sheet
local box = sheet.Paper.Input
local input = game:GetService("UserInputService")

local function up(): string?
	if not (screen.Enabled and sheet.Visible) then
		return nil
	elseif box.Parent.Visible then
		return "Write"
	elseif sheet.Face1.Visible and sheet.Face2.Visible then
		return "Ask"
	end
	return if sheet.Why.Visible then "Thanks" else "Sent"
end
local function told(): { any }
	local list = {}
	for _, each in sent do
		if each.name == "SendFeedback" then
			table.insert(list, each.args[1])
		end
	end
	return list
end
local function played(rounds: number)
	who({ rounds = rounds })
end
-- Until he asks, or not.
local function waitFor(kind: string?, seconds: number): boolean
	for _ = 1, math.ceil(seconds / 0.1) do
		if up() == kind then
			return true
		end
		run(0.1)
	end
	return up() == kind
end
local function over(a, b): boolean
	local ax, ay, aw, ah = absolute(a)
	local bx, by, bw, bh = absolute(b)
	return ax < bx + bw - 1 and bx < ax + aw - 1 and ay < by + bh - 1 and by < ay + ah - 1
end
local function look(tag: string)
	checkFingers(screen, tag)
	checkGlass(screen, tag)
	local bad = spills(screen) :: any
	expect(#bad == 0, "%s: %d words run over their box, %s", tag, #bad, tostring(bad[1]))
	SHOT(tag)
end
local function marked(after: number): boolean
	return Settings:getMarks("taught")["felt" .. after] == true
end

-- ── 1. the question, and nothing of the menu taken away ─────────────────────

local function one()
	run(3)
	expect(up() == nil, "nobody is asked before a round")
	played(3)
	run(3)
	expect(up() == nil or marked(1), "the third round asks only for the first question")
	Feedback:close()
	played(4)
	expect(waitFor("Ask", 14), "he asks after the fourth round")
	expect(marked(4), "that he asked is kept")
	run(0.6)
	look("ask")
	if DEVICE.w > DEVICE.h then
		local play = Menu:spot("Play")[1]
		local party = play.Parent:FindFirstChild("Party")
		expect(not over(sheet, play), "PLAY is free")
		expect(not party or not over(sheet, party), "the party's circles are free")
	end
	for _, name in { "Shop", "Settings" } do
		expect(not over(sheet, Menu:spot(name)[1]), "%s is free", name)
	end
	if DEVICE.pad then
		expect(walk(sheet.Face1) ~= nil, "a controller gets to a face from the menu")
		expect(walk(Menu:spot("Play")[1]) ~= nil, "and back to PLAY")
	end
	-- Something else opened: he steps aside, and is there again after it.
	tap(Menu:spot("Codes")[1])
	run(1.5)
	expect(up() == nil, "he is not over CODES")
	Registry.find("CodesController"):close()
	expect(waitFor("Ask", 4), "he is back after CODES")
	run(0.5)
	tap(sheet.Leave)
	run(0.3)
	expect(up() == nil, "NOT NOW")
	expect(#told() == 0, "and nothing is sent")
	run(8)
	expect(up() == nil, "he does not ask twice")

	-- SHOW TIPS AGAIN begins every list again but this one.
	Settings:addMark("taught", "brief")
	Settings:clearMarks("taught")
	local marks = Settings:getMarks("taught")
	expect(marks.felt4 and not marks.brief, "SHOW TIPS AGAIN keeps that he asked, and nothing else")
	played(5)
	run(6)
	expect(up() == nil, "not after the fifth either")
end

-- ── 2. a face at once, the thanks, a line ───────────────────────────────────

local function two()
	played(12)
	expect(waitFor("Ask", 14), "he asks after the twelfth round")
	run(0.1)
	-- A press that was meant for what was here a moment ago.
	Feedback:isAsking()
	local early = #told()
	tap(sheet.Face2)
	run(0.03)
	expect(#told() == early or up() == "Thanks", "a press in the first quarter second is no answer")
	if up() == "Ask" then
		run(0.4)
		tap(sheet.Face3)
	end
	run(0.4)
	expect(up() == "Thanks", "THANKS")
	local first = told()[1]
	expect(first and first.from == "Round" and first.text == nil, "a face alone goes out")
	look("thanks")
	tap(sheet.Why)
	run(0.6)
	expect(up() == "Write", "the page")
	look("write")
	expect(box.TextEditable and not box.ClearTextOnFocus, "the box can be written in from the start")

	-- SEND with nothing in it.
	tap(sheet.Send)
	run(0.3)
	expect(#told() == 1, "nothing is sent for an empty box")
	expect(string.find(sheet.Say.Text, "FEW WORDS") ~= nil, "and it says so")

	if DEVICE.pad then
		box:CaptureFocus()
	else
		tap(box)
	end
	run(0.6)
	expect(box:IsFocused(), "the box has the keyboard")
	type_(string.rep("W", 170))
	run(0.5)
	expect(
		utf8.len(box.Text) == 160,
		"a hundred and sixty letters and no more (%d)",
		utf8.len(box.Text) or -1
	)
	look("typing")
	local x, y, w, h = absolute(sheet)
	if input.OnScreenKeyboardVisible then
		local keys = input.OnScreenKeyboardPosition.Y
		expect(y + h <= keys + 1, "the page is over the keys: %.0f of %.0f", y + h, keys)
		expect(DEVICE.touch, "only a phone and a tablet have keys on the glass")
	elseif DEVICE.touch then
		expect(false, "there is no keyboard")
	end
	expect(y >= -1 and x >= DEVICE.left - 1, "the page is on the glass")
	expect(
		box.TextBounds.Y <= box.AbsoluteSize.Y + 2,
		"all of it is in the box: %.0f of %.0f",
		box.TextBounds.Y,
		box.AbsoluteSize.Y
	)

	-- SEND with the keys still up: one press has to do.
	tap(sheet.Send)
	run(0.2)
	local line = told()[2]
	expect(line and #line.text == 160 and line.from == "Round", "one press of SEND sends it")
	tap(sheet.Send)
	run(0.7)
	expect(#told() == 2, "and a second one does not send it twice")
	look("sending")
	hear(
		"FeedbackAnswer",
		{ ok = false, what = "Text", reason = "ONE MESSAGE A MINUTE. TRY AGAIN IN 34 SECONDS." }
	)
	run(0.5)
	look("refused")
	expect(#box.Text == 160, "what was refused is still there")
	-- Away and back: nothing of it is lost.
	tap(sheet.Leave)
	run(0.4)
	expect(up() == nil, "CLOSE closes")
	Feedback:tell()
	run(0.6)
	expect(up() == "Write" and #box.Text == 160, "and it is still there the next time")
	tap(sheet.Send)
	run(16)
	expect(string.find(sheet.Say.Text, "DID NOT GO THROUGH") ~= nil, "no answer is said as well")
	tap(sheet.Send)
	run(0.3)
	hear("FeedbackAnswer", { ok = true, what = "Text" })
	run(0.5)
	expect(up() == "Sent", "THANKS for the line")
	look("sent")
	run(4)
	expect(up() == nil and not screen.Enabled, "and he goes by himself")
	expect(box.Text == "", "the box is empty again")
	expect(Menu:page() == "Root", "the menu is there")
	tap(Menu:spot("Play")[1])
	run(1)
	expect(Menu:page() == "Modes", "and can be pressed")
end

-- ── 3. others first, and somebody who presses nothing ───────────────────────

local function three()
	hear("BadgeEarned", { ids = { "FirstLight" }, before = false })
	run(0.3)
	played(4)
	local badge = Registry.find("BadgeController")
	local waited = 0
	while (badge:isUp() or badge:waiting() > 0) and waited < 200 do
		expect(up() == nil, "not beside a badge")
		run(0.1)
		waited += 1
	end
	expect(waitFor("Ask", 12), "he asks after the badge")
	run(27)
	expect(up() == nil, "nobody pressed anything, and he goes")
	expect(#told() == 0, "and nothing was sent")

	played(12)
	expect(waitFor("Ask", 12), "the last time")
	run(0.5)
	tap(sheet.Face1)
	run(0.5)
	expect(up() == "Thanks", "THANKS")
	run(if DEVICE.pad then 10 else 5)
	expect(up() == nil, "WANT TO SAY WHY? goes after five seconds, ten with a controller")
	played(24)
	run(6)
	expect(up() == nil, "never again")
end

-- ── 4. the round takes somebody who is writing ──────────────────────────────

local function four()
	local now = workspace:GetServerTimeNow()
	hear(
		"LobbyStateChanged",
		{ mode = "Classic", countdown = 24, endsAt = now + 24, players = 1, canStart = true }
	)
	Feedback:tell()
	run(0.6)
	look("tell")
	tap(sheet.Face3)
	run(0.3)
	if DEVICE.pad then
		box:CaptureFocus()
	else
		tap(box)
	end
	run(0.5)
	type_("too dark in the sewer")
	run(0.5)
	expect(
		string.find(sheet.Say.Text, "THE ROUND STARTS IN") ~= nil,
		"the clock is said on the page (%s)",
		sheet.Say.Text
	)
	look("clock")
	hear(
		"LobbyStateChanged",
		{ mode = "Classic", countdown = 0, joined = true, inProgress = true, players = 1 }
	)
	run(0.5)
	expect(up() == nil and not screen.Enabled, "the page goes with the menu")
	expect(not box:IsFocused(), "and the keyboard with it")
	local line = told()[1]
	expect(
		line and line.text == "too dark in the sewer" and line.face == 3 and line.from == "Menu",
		"and what was written is sent"
	)
	expect(
		Registry.find("InputController").isEnabled == nil or Registry.find("InputController"):isEnabled(),
		"the gun answers"
	)
end

-- ── 5. somebody new, whom Wally shows around first ──────────────────────────

local function five()
	local tour = Registry.find("TourController")
	for _ = 1, 100 do
		if tour:isOpen() then
			break
		end
		run(0.1)
	end
	expect(tour:isOpen(), "the tour is there for somebody new")
	played(1)
	for _ = 1, 60 do
		expect(not (tour:isOpen() and up()), "not beside the tour")
		run(0.1)
	end
	local spot = playerGui:FindFirstChild("FL_Tour")
	if tour:isOpen() and spot then
		-- Its own way out, whichever card it is on by now.
		for _ = 1, 4 do
			local out
			for _, each in buttons(spot) do
				if each.object.Name == "No" or each.object.Name == "Skip" or each.object.Name == "Leave" then
					out = each.object
				end
			end
			if not out or not tour:isOpen() then
				break
			end
			tap(out)
			run(1)
		end
	end
	expect(not tour:isOpen(), "the tour has gone")
	expect(waitFor("Ask", 10), "and then he asks about the first round")
	expect(marked(1), "which is kept")
	run(0.6)
	look("first")
end

(({ one, two, three, four, five } :: any)[part or 1])()
