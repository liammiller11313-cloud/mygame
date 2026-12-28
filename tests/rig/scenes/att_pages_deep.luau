--[[
	att_pages_deep — what is opened from another page and lies over it: out of SETTINGS (HOW TO PLAY, TELL SPACECASE201,
	WHAT PLAYERS SAY, GOT A CODE?), out of THE STREET (GOT A CODE?) and off the menu's tape. Each is left the way back,
	which leads to where one was, and each is up as a round begins, which takes all of it.

	Run with boot=0; season=0 without a season.
]]
local X = CFG.extra
local B = loadchunk(readfile(CFG.here .. "/street_base.luau"), "=street_base")()
-- (The one who sees WHAT PLAYERS SAY.)
local GameConfig = require(moduleAt("shared/Config/GameConfig"))
me._p.UserId = GameConfig.Owners[1]
boot()
Registry, PA = require(moduleAt("shared/Util/Registry")), require(moduleAt("shared/Net/Attributes")).Player
local GA = require(moduleAt("shared/Net/Attributes")).Game
local GuiService = game:GetService("GuiService")
local FreeCursor = require(moduleAt("client/UI/FreeCursor"))
local Covering = require(moduleAt("client/UI/Covering"))
guns()
B.begin()
local Menu = B.menu
local Input = Registry.find("InputController")
local find = Registry.find

local function row(name: string)
	find("SettingsController"):open()
	run(0.6)
	tap(playerGui.FL_Settings:FindFirstChild("GAMEPLAY", true))
	run(0.4)
	local button = playerGui.FL_Settings:FindFirstChild(name, true)
	if button then
		tap(button)
		run(1)
	end
	return button
end

local ROUTES = {
	{
		"HOW TO PLAY",
		"BriefController",
		"FL_Settings",
		function()
			row("howToPlay")
		end,
	},
	{
		"TELL out of SETTINGS",
		"FeedbackController",
		"FL_Settings",
		function()
			row("tellOwner")
		end,
	},
	{
		"WHAT PLAYERS SAY",
		"FeedbackPage",
		"FL_Settings",
		function()
			row("playersSay")
		end,
	},
	{
		"TELL off the tape",
		"FeedbackController",
		"FL_MainMenu",
		function()
			local tape = playerGui.FL_MainMenu:FindFirstChild("Tell", true)
			if tape and shown(tape) then
				tap(tape)
			else
				find("FeedbackController"):tell()
			end
			run(1)
		end,
	},
}
if X.season ~= "0" then
	table.insert(ROUTES, {
		"CODES out of SETTINGS",
		"CodesController",
		"FL_MainMenu",
		function()
			row("enterCode")
		end,
	})
	table.insert(ROUTES, {
		"CODES over THE STREET",
		"CodesController",
		"FL_Season",
		function()
			find("SeasonController"):open()
			run(1)
			tap(playerGui.FL_Season:FindFirstChild("Code", true))
			run(1)
		end,
	})
end

local function back(name: string)
	if DEVICE.pad then
		pad(Enum.KeyCode.ButtonB)
	elseif DEVICE.touch then
		-- Its own word, wherever it is.
		for _, screen in { "FL_Feedback", "FL_FeedbackPage", "FL_Brief", "FL_Codes_Panel" } do
			local gui = playerGui:FindFirstChild(screen)
			if gui and gui.Enabled then
				for _, word in { "Close", "Leave", "Back" } do
					local button = gui:FindFirstChild(word, true)
					if button and shown(button) then
						tap(button)
						return
					end
				end
			end
		end
		expect(false, "%s: nothing to press that closes it", name)
	else
		key(Enum.KeyCode.Backspace)
	end
end

for _, route in ROUTES do
	local name, controller, under, open = route[1], route[2], route[3], route[4]
	open()
	if expect(find(controller):isOpen(), "%s opens", name) then
		if X.shots then
			SHOT("deep_" .. string.gsub(name, "%W", ""))
		end
		back(name)
		run(0.8)
		expect(not find(controller):isOpen(), "%s closes", name)
		expect(playerGui[under].Enabled, "%s: %s is under it", name, under)
		if DEVICE.pad then
			local at = GuiService.SelectedObject
			expect(
				at ~= nil and shown(at) and at:IsDescendantOf(playerGui[under]),
				"%s, left: the controller stands on %s",
				name,
				pathOf(at)
			)
		end
		expect(
			not Input:isEnabled() and FreeCursor.isHeld(),
			"%s, left: the menu still has the controls",
			name
		)
	end
	for _, each in { "SettingsController", "SeasonController", "FeedbackController", "FeedbackPage" } do
		find(each):close()
	end
	run(0.6)

	open()
	expect(find(controller):isOpen(), "%s opens again", name)
	me:SetAttribute(PA.LeftMatch, false)
	workspace:SetAttribute(GA.RoundState, "Starting")
	me:SetAttribute(PA.State, "Healthy")
	run(0.5)
	round({ mates = 0 })
	run(1.5)
	expect(not Menu:isOpen(), "%s: the round has begun", name)
	expect(not find(controller):isOpen(), "%s lies over the round that has begun", name)
	expect(not Covering.anyOpen(), "%s: something lies over the round", name)
	expect(Input:isEnabled() and not FreeCursor.isHeld(), "%s: the round has its controls", name)
	if DEVICE.pad then
		expect(
			GuiService.SelectedObject == nil,
			"%s, round: the controller stands on %s",
			name,
			pathOf(GuiService.SelectedObject)
		)
	end
	if X.shots then
		SHOT("round_" .. string.gsub(name, "%W", ""))
	end
	-- (Whatever is still there, for the next.)
	if find(controller):isOpen() then
		find(controller):close()
	end
	workspace:SetAttribute(GA.RoundState, "Lobby")
	workspace:SetAttribute(GA.WavePhase, "")
	me:SetAttribute(PA.State, "Spectating")
	run(0.5)
	if not Menu:isOpen() then
		Menu:open()
	end
	run(2)
end
