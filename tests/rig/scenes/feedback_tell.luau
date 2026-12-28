--[[
	feedback_tell — TELL SPACECASE201 from its three places: the strip of tape on the menu, SETTINGS, and PAUSE in the
	middle of a round, where the gun, the cursor and the list behind it have to be as they were afterwards.
]]

-- Held upright the menu is not laid out (tests/rig/scenes/touch says why): its row of names is not this scene's.
if DEVICE.h > DEVICE.w then
	table.insert(KNOWN, { "FL_MainMenu%.Menu%.Safe%.Layer%.Nav%.%a+ is %d+ x %d+, less" })
end

guns()
local Menu = menu({ rounds = 40 })
run(2)

local Config = require(moduleAt("shared/Config/FeedbackConfig"))
local Feedback, Settings, Pause, Input =
	Registry.find("FeedbackController"),
	Registry.find("SettingsController"),
	Registry.find("PauseController"),
	Registry.find("InputController")

local function find(screen, name: string)
	return screen and screen:FindFirstChild(name, true)
end
local function rowOf(name: string)
	Settings:open()
	run(0.6)
	tap(find(playerGui.FL_Settings, "GAMEPLAY"))
	run(0.5)
	return find(playerGui.FL_Settings, name)
end

if not Config.Enabled then
	expect(not playerGui:FindFirstChild("FL_Feedback"), "switched off there is no screen")
	expect(not find(playerGui.FL_MainMenu, "Tell"), "and no tape on the menu")
	expect(rowOf("tellOwner") == nil, "and no row in SETTINGS")
	Settings:close()
	Feedback:tell()
	run(0.5)
	expect(not Feedback:isOpen(), "and nothing opens")
	who({ rounds = 41 })
	run(4)
	round({})
	Menu:close()
	run(1)
	Pause:open()
	run(0.6)
	expect(not find(playerGui.FL_Pause, "Tell"), "and PAUSE is as it was")
	SHOT("off")
	return
end

local screen = playerGui.FL_Feedback
local sheet = screen.Scaled.Sheet
local box = sheet.Paper.Input

-- ── the strip of tape ───────────────────────────────────────────────────────

local tape = find(playerGui.FL_MainMenu, "Tell")
print("tape on the menu:", tape ~= nil and tape.Visible)
if tape and tape.Visible then
	checkFingers(playerGui.FL_MainMenu, "menu")
	tap(tape)
	run(0.7)
	expect(Feedback:isOpen(), "the tape opens the page")
	SHOT("tape")
	-- A face alone is enough to send, and pressed again it is taken back.
	tap(sheet.Face1)
	run(0.3)
	tap(sheet.Face1)
	run(0.3)
	tap(sheet.Face2)
	run(0.3)
	SHOT("picked")
	tap(sheet.Send)
	run(0.4)
	local last = sent[#sent]
	expect(
		last.name == "SendFeedback" and last.args[1].face == 2 and last.args[1].from == "Menu",
		"a face alone goes"
	)
	expect(last.args[1].text == nil, "without a line")
	run(4)
	expect(not screen.Enabled, "and he goes by himself")
	tap(Menu:spot("Play")[1])
	run(1)
	expect(not tape.Visible, "there is no tape on the page of modes")
	tap(Menu:spot("Back")[1])
	run(1.2)
end

-- ── SETTINGS ────────────────────────────────────────────────────────────────

local row = rowOf("tellOwner")
expect(row ~= nil, "SETTINGS has it")
expect(find(playerGui.FL_Settings, "playersSay") == nil, "and nobody but the owner has the other row")
if row then
	SHOT("settings")
	tap(row)
	run(0.7)
	expect(Feedback:isOpen(), "and it opens")
	checkFingers(screen, "over settings")
	tap(sheet.Leave)
	run(0.4)
	expect(not Feedback:isOpen() and Settings:isOpen(), "CLOSE leads back to SETTINGS")
end
Settings:close()
run(0.5)
expect(Menu:page() == "Root", "and that to the menu")

-- ── PAUSE, in a round ───────────────────────────────────────────────────────

round({})
Menu:close()
run(1.5)
expect(Input:isEnabled(), "in a round the gun answers")
Pause:open()
run(0.7)
local entry = find(playerGui.FL_Pause, "Tell")
expect(entry ~= nil and entry.Visible, "PAUSE has it")
checkFingers(playerGui.FL_Pause, "pause")
checkGlass(playerGui.FL_Pause, "pause")
SHOT("pause")
tap(entry)
run(0.8)
expect(Feedback:isOpen(), "and it opens")
expect(not Input:isEnabled(), "nobody shoots while they write")
expect(
	not playerGui.FL_Pause.Enabled or not playerGui.FL_Pause.Scaled.Panel.Visible or not Pause:isOpen(),
	"the list is away"
)
SHOT("round")
if DEVICE.pad then
	-- To the box with the stick, and its own keys with A.
	expect(
		walk(box) ~= nil or game:GetService("GuiService").SelectedObject == box,
		"a controller gets to the box"
	)
	expect(walk(sheet.Send) ~= nil, "and to SEND")
else
	tap(box)
	run(0.5)
	type_("no way out of the barn")
	run(0.3)
	SHOT("round_typing")
	-- Sent from here he says his thanks where the page was, and then the list is back.
	tap(sheet.Send)
	run(0.3)
	hear("FeedbackAnswer", { ok = true, what = "Text" })
	run(0.5)
	expect(Feedback:isOpen() and not box.Parent.Visible and sheet.Visible, "THANKS in the round")
	expect(not Input:isEnabled(), "and still nobody shoots")
	checkGlass(screen, "thanks")
	SHOT("round_sent")
	run(3)
	expect(not Feedback:isOpen() and Pause:isOpen(), "the list of PAUSE is back by itself")
	tap(find(playerGui.FL_Pause, "Tell"))
	run(0.8)
	expect(Feedback:isOpen() and box.Text == "", "a new page is empty")
end
if DEVICE.pad then
	pad(Enum.KeyCode.ButtonB)
else
	tap(sheet.Leave)
end
run(0.8)
expect(not Feedback:isOpen(), "CLOSE closes")
expect(Pause:isOpen(), "and the list of PAUSE is back")
Pause:close()
run(0.6)
expect(Input:isEnabled(), "after it the gun answers again")
expect(not screen.Enabled and not screen.Scaled.Scrim.Visible, "and no sheet of glass is left")

-- The round ends while they write: what they wrote is not lost, and the page can still be closed.
Feedback:tell()
run(0.5)
Menu:open()
run(1)
expect(Feedback:isOpen(), "the page stays when the round ends")
tap(sheet.Leave)
run(0.5)
expect(not Feedback:isOpen(), "and closes")
