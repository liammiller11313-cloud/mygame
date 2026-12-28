--[[
	att_pages_round — the pages a round can have open: everything on the pause sheet, SETTINGS and what opens out of it,
	WHO IS HERE. Each is left the way back, each is up as the player goes down and as they die, and each is up as the
	round ends, which has to leave the results to be read and pressed. Then the next vote and the menu.

	shots=1 for a picture of each as the round has ended.
]]
local X = CFG.extra
local GA = Attributes.Game
local GuiService = game:GetService("GuiService")
local W = game:GetService("Workspace")
local FreeCursor = require(moduleAt("client/UI/FreeCursor"))
local Covering = require(moduleAt("client/UI/Covering"))
menu()
round({ wave = 3, mates = 2 })
run(0.5)
local Input = Registry.find("InputController")
local pause = Registry.find("PauseController")
local Menu = Registry.find("MainMenuController")
local find = Registry.find

local function sheet(name: string)
	return function()
		pause:open()
		run(0.5)
		tap(playerGui.FL_Pause:FindFirstChild(name, true))
		run(0.8)
	end
end
local function deeper(name: string)
	return function()
		sheet("Settings")()
		tap(playerGui.FL_Settings:FindFirstChild("GAMEPLAY", true))
		run(0.3)
		local row = playerGui.FL_Settings:FindFirstChild(name, true)
		if row and shown(row) then
			tap(row)
			run(0.8)
		end
	end
end
local ROUTES = {
	{
		"the sheet",
		"PauseController",
		function()
			pause:open()
			run(0.5)
		end,
	},
	{
		"LEAVE?",
		"PauseController",
		function()
			pause:open()
			run(0.5)
			tap(playerGui.FL_Pause:FindFirstChild("Menu", true))
			run(0.6)
		end,
	},
	{ "HOW TO PLAY", "BriefController", sheet("HowTo") },
	{ "CAREER", "CareerController", sheet("Career") },
	{ "RANKS", "LeaderboardController", sheet("Ranks") },
	{ "SETTINGS", "SettingsController", sheet("Settings") },
	{ "HOW TO PLAY out of SETTINGS", "BriefController", deeper("howToPlay") },
	{ "TELL out of SETTINGS", "FeedbackController", deeper("tellOwner") },
	{ "CODES out of SETTINGS", "CodesController", deeper("enterCode") },
	{
		"WHO IS HERE",
		"PlayerListController",
		function()
			find("PlayerListController"):open()
			run(0.6)
		end,
	},
}
local PAGES = {
	"PauseController",
	"BriefController",
	"CareerController",
	"LeaderboardController",
	"SettingsController",
	"FeedbackController",
	"FeedbackPage",
	"CodesController",
	"PlayerListController",
}
local function up(): string
	local names = {}
	for _, name in PAGES do
		if find(name) and find(name):isOpen() then
			table.insert(names, name)
		end
	end
	return table.concat(names, "+")
end
local function shut()
	for _ = 1, 3 do
		for _, name in PAGES do
			if find(name) and find(name):isOpen() then
				find(name):close()
			end
		end
	end
	run(0.5)
end
local function again()
	W:SetAttribute(GA.WavePhase, "Active")
	W:SetAttribute(GA.RoundState, "Active")
	me:SetAttribute(PA.State, "Healthy")
	round({ wave = 3, mates = 2 })
	run(1)
	expect(Input:isEnabled(), "(the round is on again)")
end
local function ended()
	W:SetAttribute(GA.WavePhase, "Over")
	W:SetAttribute(GA.RoundEndsAt, 0)
	W:SetAttribute(GA.RoundState, "Victory")
	hear(
		"RoundPayout",
		{ kills = 1240, bonus = 2860, waves = 15, victory = true, total = 4100, balance = 16500 }
	)
	hear("RoundEnded", {
		outcome = "Victory",
		waveReached = 15,
		elapsed = 900,
		scores = {
			[me.Name] = {
				state = "Healthy",
				alive = true,
				incaps = 0,
				kills = 212,
				headshots = 31,
				revives = 2,
				saves = 3,
			},
			Moth = {
				state = "Hurt",
				alive = true,
				incaps = 1,
				kills = 400,
				headshots = 9,
				revives = 1,
				saves = 1,
			},
		},
	})
end

for _, route in ROUTES do
	local name, controller, open = route[1], route[2], route[3]
	if X.only and not string.find(name, X.only, 1, true) then
		continue
	end
	-- Back, a step at a time, to the round.
	open()
	if not find(controller) or not find(controller):isOpen() then
		print("GONE  " .. name .. ": not in a round (" .. up() .. ")")
		shut()
		continue
	end
	local steps = 0
	while up() ~= "" and steps < 6 do
		steps += 1
		if DEVICE.pad then
			pad(Enum.KeyCode.ButtonB)
		elseif DEVICE.touch then
			local done = false
			for _, screen in
				{
					"FL_Feedback",
					"FL_Codes_Panel",
					"FL_Brief",
					"FL_Settings",
					"FL_Career",
					"FL_Leaderboard",
					"FL_PlayerList",
					"FL_Pause",
				}
			do
				local gui = playerGui:FindFirstChild(screen)
				if gui and gui.Enabled and not done then
					for _, word in { "Close", "CLOSE", "Leave", "Back", "Resume" } do
						local button = gui:FindFirstChild(word, true)
						if
							button
							and button:IsA("GuiButton")
							and shown(button)
							and not (screen == "FL_Pause" and word == "Leave")
						then
							tap(button)
							done = true
							break
						end
					end
				end
			end
			expect(done, "%s: nothing to press that closes %s", name, up())
		else
			key(Enum.KeyCode.Backspace)
		end
		run(0.7)
	end
	expect(up() == "", "%s: %d steps back and %s is still up", name, steps, up())
	expect(Input:isEnabled() and not Covering.anyOpen(), "%s, left: the round has its controls", name)
	expect(
		DEVICE.pad == nil or GuiService.SelectedObject == nil,
		"%s, left: the controller stands on %s",
		name,
		pathOf(GuiService.SelectedObject)
	)
	shut()

	-- Down with it open, and dead with it open.
	open()
	for _, state in { "Downed", "Dead" } do
		me:SetAttribute(PA.State, state)
		run(1.2)
		if up() ~= "" and DEVICE.pad then
			local at = GuiService.SelectedObject
			expect(at ~= nil and shown(at), "%s, %s: the controller stands on %s", name, state, pathOf(at))
		end
	end
	shut()
	expect(not Covering.anyOpen(), "%s: something is left over somebody who died", name)
	again()

	-- And the end of the round.
	open()
	ended()
	run(3)
	local results = playerGui.FL_MainMenu:FindFirstChild("Results", true)
	if X.shots then
		SHOT("end_" .. string.gsub(name, "%W", ""))
	end
	print("ENDED " .. name .. ": still up: " .. up() .. " results=" .. tostring(results and shown(results)))
	shut()
	expect(Menu:isOpen() and results ~= nil and shown(results), "%s: the results are there", name)
	if DEVICE.pad then
		local at = GuiService.SelectedObject
		expect(
			at ~= nil and shown(at) and at:IsDescendantOf(playerGui.FL_MainMenu),
			"%s, the results: the controller stands on %s",
			name,
			pathOf(at)
		)
	end
	expect(not Input:isEnabled() and FreeCursor.isHeld(), "%s, the results: the menu has the controls", name)
	again()
	expect(not Menu:isOpen(), "%s: and the next round", name)
end
