--[[
	hardpage_edge — the page where something else is going on: under the loading screen for somebody who joins in the middle
	of the vote, over the round's results, with somebody at the workbench, with Wally showing somebody new around, and a
	phone or a window that changes its shape under it.
]]
local H = loadchunk(readfile(CFG.here .. "/hardpage_kit.luau"), "=hardpage_kit")()
local page = H.page()
local Menu = Registry.find("MainMenuController")
workspace:SetAttribute(H.GA.CurrentMap, H.map)

-- ── somebody joins in the middle of it ──────────────────────────────────────
who({ rounds = 0, level = 2, tourPaid = false })
H.crowd(3)
H.lobby(20)
H.ask(12, { { H.people[1].UserId, "Hard" } })
run(3)
local splash = Registry.find("SplashController")
if splash:isRunning() then
	local w, h = ui.viewport()
	if DEVICE.pad then
		key(Enum.KeyCode.ButtonA)
	else
		input.down(w / 2, h / 2)
		run(0.07)
		input.up()
	end
end
expect(#H.sentAs("CastDifficultyVote") == 0, "a press on the loading screen is not a vote")
run(4)
expect(
	H.screen().Enabled and H.text("Hard", "Count") == "BEA",
	"they see the vote and who has voted (%s)",
	H.text("Hard", "Count")
)
expect(not Registry.find("TourController"):isOpen(), "and Wally waits")
H.win("Hard")
for _ = 1, 60 do
	if Menu:page() == "Root" then
		break
	end
	run(0.3)
end
expect(Menu:page() == "Root", "then there is the menu")
run(4)

-- With Wally in the middle of it.
local tour = Registry.find("TourController")
print("Wally is " .. (if tour:isOpen() then "showing the way" else "not up"))
H.lobby(20)
H.ask(12)
run(1.5)
expect(H.screen().Enabled and not tour:isOpen(), "the vote is up and Wally has stepped aside")
checkFingers(H.screen(), "with Wally")
tap(H.hit("Easy"))
expect(H.text("Easy", "Count") == "YOU", "and a press reaches it")
H.win("Easy")
run(3)
expect(not H.screen().Enabled, "it goes")

-- ── at the workbench ────────────────────────────────────────────────────────
who({ rounds = 12, level = 24, tourPaid = true })
if tour:isOpen() then
	tour:destroy()
end
run(1)
local bench = Registry.find("GunsmithController")
bench:open()
run(3)
if expect(bench:isOpen(), "somebody sits at the bench") then
	H.lobby(20)
	H.ask(12)
	run(2)
	expect(not bench:isOpen() and H.screen().Enabled, "and gets up for the vote")
	bench:open()
	run(0.5)
	expect(not bench:isOpen(), "it does not open under it")
	H.win("Medium")
	run(3)
end

-- ── over the results of a won round ─────────────────────────────────────────
workspace:SetAttribute(H.GA.Mode, "Classic")
workspace:SetAttribute(H.GA.RoundState, "InProgress")
me:SetAttribute(PA.State, "Healthy")
Menu:close()
run(0.5)
workspace:SetAttribute(H.GA.RoundState, "Victory")
hear("RoundEnded", {
	outcome = "Victory",
	waveReached = 15,
	elapsed = 900,
	scores = { [me.Name] = { state = "Healthy", alive = true, kills = 9 } },
})
run(8)
H.lobby(0, { inProgress = false, awaitingChoice = true })
H.ask(12)
run(1.2)
expect(H.screen().Enabled, "it is over the results")
checkFingers(H.screen(), "over the results")
SHOT("over_results")
H.win("Hard")
run(3)
expect(not H.screen().Enabled and Menu:isOpen(), "and they are there again after it")
if DEVICE.pad then
	local on = game:GetService("GuiService").SelectedObject
	expect(
		on ~= nil and on:IsDescendantOf(playerGui.FL_MainMenu),
		"with the controller on them (%s)",
		pathOf(on)
	)
end
H.round("Lobby")
Menu:open()
run(2)

-- ── another shape ───────────────────────────────────────────────────────────
H.lobby(30)
H.ask(20, { { me.UserId, "Devil" } })
run(1.5)
local turned = table.clone(DEVICE)
turned.w, turned.h = DEVICE.h, DEVICE.w
turned.left, turned.top, turned.right, turned.bottom = 0, DEVICE.left, 0, if DEVICE.left > 0 then 34 else 0
if not DEVICE.touch then
	turned.w, turned.h = 1024, 700
end
local before = DEVICE
setDevice(turned)
run(1)
checkGlass(H.screen(), "turned", { Digit = true })
checkFingers(H.screen(), "turned")
expect(H.sheet("Devil"):FindFirstChild("Stamp", true).Visible, "the pick is still there")
SHOT("turned")
setDevice(before)
run(1)
checkGlass(H.screen(), "back", { Digit = true })
checkFingers(H.screen(), "back")
H.round("Starting")
run(1)
expect(not H.screen().Enabled, "the round takes it")
