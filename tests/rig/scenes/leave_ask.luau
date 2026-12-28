--[[
	leave_ask — LEAVE MATCH asks first: what it says in every kind of round and where it does not ask at all, a double
	tap where the finger already was, the way out by B, BACKSPACE, a press beside it and by waiting, where a
	controller lands, and that the round ending under it leaves nothing behind. On a copy of the
	tree with UITheme.Pause.AskBeforeLeaving = false it looks whether everything is as it was.
]]

local Theme = require(moduleAt("shared/Config/UITheme"))
local GA = Attributes.Game
local Workspace = game:GetService("Workspace")
local Players = game:GetService("Players")

menu()
round({ wave = 3, mates = 3 })

local pause = Registry.find("PauseController")
local gui = playerGui.FL_Pause
local panel = gui:FindFirstChild("Panel", true)
local function piece(name: string)
	return panel:FindFirstChild(name)
end
local function left(): number
	local count = 0
	for _, each in sent do
		count += if each.name == "LeaveMatch" then 1 else 0
	end
	return count
end
local function asked(): string?
	return if piece("Ask").Visible then piece("Ask"):FindFirstChild("Words").Text else nil
end
local function whole(tag: string)
	for _, name in { "HowTo", "Career", "Ranks", "Settings", "Menu" } do
		expect(piece(name).Visible, "%s: %s is back in the list", tag, name)
	end
	expect(not piece("Stay").Visible and not piece("Leave").Visible, "%s: and the two answers are gone", tag)
end
local function open()
	if not pause:isOpen() then
		pause:open()
		run(0.4)
	end
end
local function onlyMe(on: boolean)
	for _, other in Players:GetPlayers() do
		if other ~= me then
			other:SetAttribute(PA.State, if on then "Healthy" else "Dead")
		end
	end
end

if not Theme.Pause.AskBeforeLeaving then
	open()
	expect(
		piece("Menu").Line.Text == "You drop out. The round goes on without you.",
		"the line is the old one"
	)
	tap(piece("Menu"))
	run(0.3)
	expect(
		left() == 1 and not pause:isOpen(),
		"with the switch off it leaves at the first press (%d)",
		left()
	)
	return
end

-- ── a team ──────────────────────────────────────────────────────────────────
open()
SHOT("list")
tap(piece("Menu"))
expect(left() == 0, "one press does not leave")
expect(
	asked()
		== "THE OTHERS GO ON. YOU GET NO XP AND NO BONUS FOR THIS ROUND, AND CANNOT COME BACK IN.\nTHE MONEY FROM YOUR KILLS IS YOURS.",
	"a team: '%s'",
	tostring(asked())
)
run(0.5)
SHOT("team")
checkFingers(gui, "asked")
checkGlass(gui, "asked")
for _, each in spills(gui) do
	expect(false, "'%s' runs over its box: %.0f in %.0f", each.object.Text, each.wide, each.room)
end
local GuiService = game:GetService("GuiService")
if DEVICE.pad then
	expect(GuiService.SelectedObject == piece("Stay"), "a controller stands on STAY")
	key(Enum.KeyCode.ButtonB)
elseif DEVICE.touch then
	tap(piece("Stay"))
else
	key(Enum.KeyCode.Backspace)
end
run(0.2)
expect(pause:isOpen() and asked() == nil and left() == 0, "one step back is the list")
whole("back")

-- ── twice in the same place, at once ────────────────────────────────────────
for _, across in { 0.1, 0.5, 0.9 } do
	local x, y, w, h = absolute(piece("Menu"))
	if not DEVICE.pad then
		for _ = 1, 2 do
			input.down(ui.real(x + w * across, y + h / 2))
			run(0.05)
			input.up()
			run(0.06)
		end
		expect(left() == 0, "a double tap at %.1f of it does not leave", across)
		-- On STAY it is the list again, on LEAVE nothing has happened yet.
		if asked() then
			expect(across > 0.6, "at %.1f the second one is STAY", across)
			pause:close()
		else
			expect(pause:isOpen(), "at %.1f it is the list", across)
		end
		open()
	end
end

-- ── a press that was there before the question, however late it lets go ──────
if not DEVICE.pad then
	open()
	-- (Where LEAVE comes up. It has no place before it is there.)
	local x, y, w, h = absolute(piece("Menu"))
	for _ = 1, 2 do
		input.down(ui.real(x + w * 0.9, y + h / 2))
		run(0.05)
		if not asked() then
			input.up()
			run(0.05)
		end
	end
	expect(asked() ~= nil, "it asks, and a finger is down on LEAVE")
	run(0.7)
	input.up()
	run(0.1)
	expect(left() == 0 and asked() ~= nil, "a press that began too early is none")
	tap(piece("Stay"))
	run(0.1)
end

-- ── nobody answers ──────────────────────────────────────────────────────────
tap(piece("Menu"))
run(5.6)
expect(asked() ~= nil, "it is still there after five and a half seconds")
run(0.8)
expect(asked() == nil and pause:isOpen() and left() == 0, "and after six the list is back")
whole("waited")

-- ── a press beside it, and another entry ────────────────────────────────────
if not DEVICE.pad then
	tap(piece("Menu"))
	run(0.4)
	local w, h = ui.viewport()
	input.down(w * 0.04 + DEVICE.left, h * 0.6)
	run(0.05)
	input.up()
	run(0.2)
	expect(asked() == nil and pause:isOpen() and left() == 0, "a press beside it is one step back")
	tap(piece("Menu"))
	run(0.4)
	tap(piece("Resume"))
	run(0.3)
	expect(not pause:isOpen() and left() == 0, "RESUME is still RESUME")
	open()
	whole("resumed")
end

-- ── what it says elsewhere ──────────────────────────────────────────────────
local function says(tag: string, want: string?, line: string?)
	open()
	if line then
		expect(piece("Menu").Line.Text == line, "%s: the line is '%s'", tag, piece("Menu").Line.Text)
	end
	local before = left()
	tap(piece("Menu"))
	run(0.1)
	expect(asked() == want, "%s: '%s'", tag, tostring(asked()))
	if want then
		expect(left() == before, "%s: nobody has left", tag)
		pause:close()
	else
		expect(left() == before + 1, "%s: it left at once", tag)
		Registry.find("MainMenuController"):close()
	end
	run(0.4)
	return want
end
local MONEY = "\nTHE MONEY FROM YOUR KILLS IS YOURS."
pause:close()
onlyMe(false)
says("alone", "THE ROUND ENDS. NO XP AND NO BONUS FOR IT." .. MONEY, "The round ends with you.")
onlyMe(true)
me:SetAttribute(PA.State, "Dead")
me:SetAttribute(PA.Eliminated, true)
says("out for good", "THE OTHERS GO ON. YOU GET NO XP AND NO BONUS FOR THIS ROUND." .. MONEY)
me:SetAttribute(PA.Eliminated, false)
me:SetAttribute(PA.State, "Healthy")

Workspace:SetAttribute(GA.Mode, "Versus")
me:SetAttribute(PA.VersusRole, "Survivor")
says("versus", "THE OTHERS GO ON. YOU GET NO XP AND NO BONUS FOR THIS ROUND." .. MONEY)
me:SetAttribute(PA.VersusRole, "Infected")
me:SetAttribute(PA.State, "Spectating")
says("versus, a zombie", "THE OTHERS GO ON. YOU GET NO XP AND NO BONUS FOR THIS ROUND." .. MONEY)
me:SetAttribute(PA.VersusRole, nil)
me:SetAttribute(PA.State, "Healthy")

Workspace:SetAttribute(GA.Mode, "EveryMan")
Workspace:SetAttribute(GA.RivalsOpen, true)
Workspace:SetAttribute(GA.RivalsLeft, 4)
says(
	"every man",
	"THE OTHERS GO ON. YOU GET NO XP AND NO BONUS FOR THIS ROUND, AND CANNOT COME BACK IN." .. MONEY
)
Workspace:SetAttribute(GA.RivalsLeft, 2)
says(
	"the last two",
	"THE ONE WHO STAYS WINS. YOU GET NO XP AND NO BONUS FOR THIS ROUND, AND CANNOT COME BACK IN." .. MONEY
)

-- ── the round ends under it ─────────────────────────────────────────────────
Workspace:SetAttribute(GA.Mode, "Classic")
open()
tap(piece("Menu"))
run(0.5)
Workspace:SetAttribute(GA.RoundState, "TeamWipe")
run(0.3)
expect(not pause:isOpen() and asked() == nil and left() == 0, "the round over puts it all away")
Workspace:SetAttribute(GA.RoundState, "InProgress")
run(0.5)

-- ── and LEAVE leaves ────────────────────────────────────────────────────────
me:SetAttribute(PA.State, "Healthy")
open()
tap(piece("Menu"))
run(0.5)
if DEVICE.pad then
	key(Enum.KeyCode.DPadRight)
	expect(GuiService.SelectedObject == piece("Leave"), "right of STAY is LEAVE")
end
tap(piece("Leave"))
run(0.6)
expect(left() == 1, "LEAVE leaves (%d)", left())
expect(not pause:isOpen(), "the list is gone")
expect(Registry.find("MainMenuController"):isOpen(), "and the menu is there")

-- ── where it costs nothing ──────────────────────────────────────────────────
Registry.find("MainMenuController"):close()
run(0.5)
Workspace:SetAttribute(GA.RoundState, "Starting")
me:SetAttribute(PA.Health, 100)
run(0.3)
says("before the first wave", nil)
