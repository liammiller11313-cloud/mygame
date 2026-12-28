--[[
	att_pages_ways — every page of the menu, and every way out of it: its own button, B or BACKSPACE, a round that
	begins, a vote that begins behind it, twice in one moment, and one page over the other. After each the menu has to
	be as it was: nothing left up, a controller on something that can be pressed, the controls where they belong.

	Run with boot=0. season=0 for the menu with CODES in its row. only=Shop,Ranks for some; pairs=1 for one over the other;
	bare=1 without a profile from the server, ever.
]]
local X = CFG.extra
local B = loadchunk(readfile(CFG.here .. "/street_base.luau"), "=street_base")()
boot()
Registry, PA = require(moduleAt("shared/Util/Registry")), require(moduleAt("shared/Net/Attributes")).Player
local GA = require(moduleAt("shared/Net/Attributes")).Game
local GuiService = game:GetService("GuiService")
guns()

local Menu
if X.bare then
	-- Nothing of it ever comes: the store does not answer.
	Menu = Registry.find("MainMenuController")
	hear("SettingsLoaded", {})
	run(3)
	if DEVICE.pad then
		key(Enum.KeyCode.ButtonA)
	else
		local w, h = ui.viewport()
		input.down(w / 2, h / 2)
		run(0.07)
		input.up()
	end
	for _ = 1, 100 do
		if Menu:page() == "Root" then
			break
		end
		run(0.2)
	end
	run(1.5)
	expect(Menu:page() == "Root", "the menu stands without a profile")
	if X.shots then
		SHOT("bare_menu")
	end
else
	B.begin()
	Menu = B.menu
end

local PAGES = {
	{ "Shop", "ShopController" },
	{ "Inventory", "InventoryController" },
	{ "Gunsmith", "GunsmithController", wait = 2 },
	{ "Abilities", "AbilityPanelController" },
	{ "Career", "CareerController" },
	{ "Ranks", "LeaderboardController" },
	{
		if X.season == "0" then "Codes" else "Season",
		if X.season == "0" then "CodesController" else "SeasonController",
	},
	{ "Settings", "SettingsController" },
	{ "People", "PlayerListController", row = false },
	{ "Play", "PlayController", row = false },
	{ "HowTo", "BriefController", row = false, open = "openHowTo" },
	{ "Feedback", "FeedbackController", row = false, open = "tell" },
}

-- (The kits' own editor is a page of the menu only without INVENTORY, whose KITS leads to it otherwise.)
if not require(moduleAt("shared/Config/InventoryConfig")).Enabled then
	PAGES[2] = { "Loadouts", "LoadoutController" }
end

local function up(): { [string]: boolean }
	local out = {}
	for _, gui in playerGui:GetChildren() do
		if gui:IsA("ScreenGui") and gui.Enabled then
			out[gui.Name] = true
		end
	end
	return out
end
local function open(name: string): boolean
	return Registry.find(name):isOpen() == true
end
local FreeCursor = require(moduleAt("client/UI/FreeCursor"))
local Covering = require(moduleAt("client/UI/Covering"))
local Input = Registry.find("InputController")

local ground = up()
-- What comes and goes by itself on the menu.
local OWN = {
	FL_Subtitle = true,
	FL_Subtitles = true,
	FL_InventoryNote = true,
	FL_Award = true,
	FL_BadgeCard = true,
	FL_Spectate = true,
}

local function clean(what: string)
	run(0.8)
	for _, row in PAGES do
		expect(not open(row[2]), "%s: %s is still open", what, row[1])
	end
	local is = up()
	for name in is do
		expect(ground[name] or OWN[name], "%s: %s stays behind", what, name)
	end
	for name in ground do
		expect(is[name] or OWN[name], "%s: %s has not come back", what, name)
	end
	expect(Menu:isOpen(), "%s: the menu is there", what)
	expect(not Input:isEnabled(), "%s: the controls of a round are off in the menu", what)
	expect(FreeCursor.isHeld(), "%s: the cursor is free", what)
	if DEVICE.pad then
		local at = GuiService.SelectedObject
		expect(
			at ~= nil and shown(at) and at:IsDescendantOf(playerGui.FL_MainMenu),
			"%s: the controller stands on %s",
			what,
			pathOf(at)
		)
	end
	run(0.1)
end

local function wayOut(row): any
	local page = Registry.find(row[2])
	if page.spot then
		local ok, _, button = pcall(page.spot, page, "Close")
		if ok and button then
			return button
		end
	end
	for _, gui in playerGui:GetChildren() do
		if gui:IsA("ScreenGui") and gui.Enabled and not ground[gui.Name] then
			for _, name in { "Close", "Leave", "Back", "X", "Done", "NoThanks" } do
				local button = gui:FindFirstChild(name, true)
				if button and button:IsA("GuiButton") and shown(button) then
					return button
				end
			end
		end
	end
	return nil
end
local function call(row)
	local page = Registry.find(row[2])
	page[row.open or "open"](page)
end
local function onPad(row, what: string)
	if DEVICE.pad then
		local at = GuiService.SelectedObject
		expect(
			at ~= nil and shown(at) and not at:IsDescendantOf(playerGui.FL_MainMenu),
			"%s: on %s the controller stands on %s",
			what,
			row[1],
			pathOf(at)
		)
	end
end
local function shutAll()
	for _, row in PAGES do
		if open(row[2]) then
			Registry.find(row[2]):close()
		end
	end
	run(0.6)
end

local function wanted(row): boolean
	return not X.only or string.find("," .. X.only .. ",", "," .. row[1] .. ",", 1, true) ~= nil
end

for _, row in PAGES do
	if not wanted(row) or X.pairs then
		continue
	end
	local name, wait_ = row[1], row.wait or 1.2
	local page = Registry.find(row[2])
	-- Its word in the row, twice in one moment, and its own button.
	if row.row ~= false then
		local word = Menu:spot(name)[1]
		if expect(word ~= nil, "%s is in the row", name) then
			tap(word)
			call(row)
			run(wait_)
			expect(open(row[2]), "%s opens from the row", name)
		end
	else
		call(row)
		call(row)
		run(wait_)
	end
	expect(open(row[2]), "%s is open", name)
	if X.shots then
		SHOT((if X.bare then "bare_" else "page_") .. name)
	end
	onPad(row, "opened")
	local out = wayOut(row)
	if expect(out ~= nil, "%s has a button that closes it", name) then
		tap(out)
		clean(name .. ", its button")
		shutAll()
	end
	-- B, or BACKSPACE.
	if not DEVICE.touch then
		call(row)
		run(wait_)
		if DEVICE.pad then
			pad(Enum.KeyCode.ButtonB)
		else
			key(Enum.KeyCode.Backspace)
		end
		clean(name .. ", back")
		shutAll()
	end
	-- Opened and shut in one moment.
	call(row)
	page:close()
	clean(name .. ", at once")
	page:close()
	clean(name .. ", closed twice")

	-- The vote comes up behind it.
	call(row)
	run(wait_)
	votes(40)
	run(1.5)
	local stays = open(row[2])
	if stays then
		if DEVICE.touch then
			tap(wayOut(row))
		else
			(if DEVICE.pad then pad else key)(
				if DEVICE.pad then Enum.KeyCode.ButtonB else Enum.KeyCode.Backspace
			)
		end
		run(1)
	end
	expect(not open(row[2]), "%s: closed over the vote", name)
	local vote = Registry.find("MapVoteController")
	expect(vote:isOpen(), "%s: the vote is there", name)
	-- (HOW TO PLAY has no way in of its own: it comes out of SETTINGS, which att_pages_deep does.)
	if DEVICE.pad and name ~= "HowTo" then
		local at = GuiService.SelectedObject
		expect(at ~= nil and shown(at), "%s, over the vote: the controller stands on %s", name, pathOf(at))
	else
		checkFingers(playerGui.FL_MapVote, name .. ", then the vote")
	end
	hear("MapVoteResult", { winner = "Zombieville", tally = {} })
	run(9)
	clean(name .. ", after a vote")

	-- And the round begins with it open.
	call(row)
	run(wait_)
	me:SetAttribute(PA.LeftMatch, false)
	workspace:SetAttribute(GA.RoundState, "Starting")
	me:SetAttribute(PA.State, "Healthy")
	run(0.5)
	round({ mates = 0 })
	run(1.5)
	expect(not Menu:isOpen(), "%s: the round has begun and the menu has gone", name)
	expect(not Covering.anyOpen(), "%s: a page lies over the round", name)
	expect(Input:isEnabled(), "%s: the controls are the round's", name)
	expect(not FreeCursor.isHeld(), "%s: the cursor is the round's", name)
	if DEVICE.pad then
		expect(
			GuiService.SelectedObject == nil,
			"%s, in the round: the controller stands on %s",
			name,
			pathOf(GuiService.SelectedObject)
		)
	end
	-- Back in the menu.
	workspace:SetAttribute(GA.RoundState, "Lobby")
	workspace:SetAttribute(GA.WavePhase, "")
	me:SetAttribute(PA.State, "Spectating")
	run(0.5)
	if not Menu:isOpen() then
		Menu:open()
	end
	run(2)
	shutAll()
	clean(name .. ", and back in the menu")
end

if X.pairs then
	for _, under in PAGES do
		for _, over in PAGES do
			if under ~= over and wanted(under) then
				local what = over[1] .. " over " .. under[1]
				call(under)
				run(0.8)
				call(over)
				run(0.8)
				for _ = 1, 3 do
					local any = nil
					for _, row in { over, under } do
						any = any or (open(row[2]) and row)
					end
					if any then
						if DEVICE.touch then
							local out = wayOut(any)
							if expect(out ~= nil, "%s: no way out of %s", what, any[1]) then
								local x, y, w, h = absolute(out)
								local rx, ry = ui.real(x + w / 2, y + h / 2)
								local taker = input.owner(rx, ry, "touch")
								if taker ~= out then
									-- What lies on top goes first.
									any = if any == over then under else over
									out = wayOut(any)
								end
								if out then
									tap(out)
								end
							end
						elseif DEVICE.pad then
							pad(Enum.KeyCode.ButtonB)
						else
							key(Enum.KeyCode.Backspace)
						end
						run(0.7)
					end
				end
				clean(what)
				shutAll()
			end
		end
	end
end
