--[[
	hardpage_off — for a copy of the project with HardnessConfig.Enabled = false: no page, no word, no error, whatever is
	sent. (With the switch on it only says so.)
]]
local H = loadchunk(readfile(CFG.here .. "/hardpage_kit.luau"), "=hardpage_kit")()
if H.config.Enabled then
	print("the switch is on: nothing to see here")
	return
end
local Menu = menu()
expect(H.page() ~= nil and not H.page():isOpen(), "the page answers that it is not there")
expect(H.screen() == nil, "and has no screen")
H.crowd(3)
H.lobby(20)
H.ask(12)
run(1)
H.win("Hard")
run(1)
H.page():open()
H.page():close()
H.page():dismiss()
run(1)
expect(not H.page():isOpen() and H.page():getDecided() == nil and H.screen() == nil, "whatever is said to it")
expect(Menu:page() == "Root", "the menu stands")
local mode = playerGui.FL_MainMenu:FindFirstChild("Lobby", true):FindFirstChild("Mode", true)
expect(mode.Text == "CLASSIC", "and says nothing of it (%s)", mode.Text)
workspace:SetAttribute(H.GA.Mode, "Classic")
workspace:SetAttribute(H.GA.Difficulty, "Hard")
H.lobby(0, { inProgress = true })
run(0.5)
expect(mode.Text == "CLASSIC", "in a round either (%s)", mode.Text)
