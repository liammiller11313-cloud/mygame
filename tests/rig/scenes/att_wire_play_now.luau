--[[
	att_wire_play_now — somebody who has never played, on the real client, with the real server behind it (wire/live.luau):
	the loading screen, the menu, PLAY NOW with a finger, and the round that comes of it, until it is over and the menu is
	back. boot=0. `season=3` begins THE LONG NIGHT so many days ago on both sides.
]]

local X = CFG.extra
local live = loadchunk(readfile(CFG.rig .. "/wire/live.luau"), "=tests/rig/wire/live.luau")()(
	E,
	CFG,
	{ season = tonumber(X.season), map = X.map }
)
if X.season then
	require(E.moduleAt("shared/Config/SeasonConfig")).StartsAt = math.floor(E.S.epoch)
		- tonumber(X.season) * 86400
end
loadchunk(readfile(CFG.rig .. "/wire/eyes.luau"), "=tests/rig/wire/eyes.luau")()()
live.start()
live.join()
if not game:GetService("ReplicatedStorage"):FindFirstChild("Assets") then
	guns()
end
expect(E.boot() ~= nil, "the client came up")
Registry = require(moduleAt("shared/Util/Registry"))
PA = require(moduleAt("shared/Net/Attributes")).Player
local Menu, Splash = Registry.find("MainMenuController"), Registry.find("SplashController")
local sent = {}
live.onSend = function(name, ...)
	table.insert(sent, name)
	if name ~= "SetAimState" then
		print(string.format("  %6.1f sends %s %s", live.wire.now(), name, tostring((...))))
	end
end
local shots = 0
local function shot(name)
	shots += 1
	SHOT(string.format("%02d_%s", shots, name))
end
local function till(f, seconds: number, what: string)
	for _ = 1, seconds * 5 do
		if f() then
			return true
		end
		run(0.2)
	end
	return expect(false, "after %d s still not: %s", seconds, what)
end

run(4)
shot("loading")
if Splash:isRunning() then
	local w, h = ui.viewport()
	if DEVICE.pad then
		key(Enum.KeyCode.ButtonA)
	else
		input.down(w / 2, h / 2)
		run(0.07)
		input.up()
	end
end
till(function()
	return Menu:page() == "Root"
end, 40, "the menu")
run(3)
shot("menu")
run(6)
shot("menu_later")

--[[ The button with these words on it, on any screen that is up. ]]
local function button(text: string): any
	local screens = playerGui:GetChildren()
	table.sort(screens, function(a, b)
		return a:IsA("ScreenGui") and b:IsA("ScreenGui") and a.DisplayOrder > b.DisplayOrder
	end)
	for _, gui in screens do
		if gui:IsA("ScreenGui") and gui.Enabled then
			for _, each in buttons(gui) do
				for _, word in words(gui) do
					if word.text == text and word.object:IsDescendantOf(each.object) then
						return each.object
					end
				end
			end
		end
	end
	return nil
end
local function state(): string
	return workspace:GetAttribute("FL_RoundState")
end

-- Wally greets somebody new, with PLAY NOW on his card.
local now = button("PLAY NOW")
if not expect(now ~= nil, "PLAY NOW is there") then
	return
end
tap(now)
run(1.5)
shot("pressed")
till(function()
	return state() ~= "Lobby"
end, 60, "a round begins")
shot("begins")
till(function()
	return me.Character ~= nil and workspace:GetAttribute("FL_WavePhase") ~= nil
end, 90, "a body")
print(
	"mode",
	workspace:GetAttribute("FL_Mode"),
	"map",
	workspace:GetAttribute("FL_CurrentMap"),
	"how hard",
	workspace:GetAttribute("FL_Difficulty")
)
run(4)
shot("in")

-- From here on the server's own bot plays for them: it says to the server what a hand on this screen would.
local server = live.server
local team = live.behind(function()
	return server.use("bots").team({ live.ana }, { skill = 0.4 })
end)
local help = X.help and live.behind(function()
	return server.use("checks").help({ live.ana })
end)
local from, look = live.wire.now(), 0
while state() ~= "Defeat" and state() ~= "Victory" and live.wire.now() - from < (tonumber(X.most) or 400) do
	run(1)
	look += 1
	if look % (tonumber(X.every) or 20) == 0 then
		shot("round")
	end
end
if help then
	help()
end
live.behind(function()
	server.use("bots").stop(team)
	if state() == "InProgress" then
		server.service("RoundService"):endRound("TeamWipe")
	end
	return true
end)
run(2)
shot("over")
local strip = playerGui:FindFirstChild("FL_InventoryNote")
for _ = 1, 25 do
	run(0.2)
	if strip and strip.Enabled then
		break
	end
end
expect(not (strip and strip.Enabled), "IN YOUR INVENTORY waits until the results are gone")
shot("results")
local paid = live.behind(function()
	local profiles = server.service("ProfileService")
	return {
		dollars = profiles:getDollars(live.ana.player),
		season = profiles:getSeason(live.ana.player).watts,
		badges = profiles:getBadges(live.ana.player),
		rounds = profiles:getLifetime(live.ana.player).rounds,
	}
end)
print("the server:", jsonencode(paid))
for _, gui in playerGui:GetChildren() do
	if gui:IsA("ScreenGui") and gui.Enabled then
		local list = {}
		for _, word in words(gui) do
			table.insert(list, (string.gsub(word.text, "%s+", " ")))
		end
		if #list > 0 then
			print("  " .. gui.Name .. ": " .. table.concat(list, " | "))
		end
	end
end
till(function()
	return state() == "Lobby" and Menu:page() == "Root" and Menu:isOpen()
end, 90, "back in the menu")
run(3)
shot("menu_after")
local no = button("NO THANKS")
if no then
	tap(no)
end
for _ = 1, 7 do
	run(4)
	shot("menu_after")
	local got = button("GOT IT")
	if got then
		tap(got)
	end
end

-- ── the second round, chosen by themselves ──────────────────────────────────
if X.second then
	tap(Menu:spot("Play")[1])
	run(1.5)
	shot("modes")
	tap(Menu:spot("Classic")[1])
	till(function()
		return Registry.find("MapVoteController"):isOpen()
	end, 10, "the vote for the map")
	run(2)
	local card = buttons(playerGui.FL_MapVote)
	for _, each in card do
		print("  on the vote:", each.object.Name)
	end
	tap(card[1].object)
	run(1)
	shot("vote")
	if
		till(function()
			return Registry.find("DifficultyPage"):isOpen()
		end, 30, "HOW HARD IS TONIGHT?")
	then
		run(1.5)
		shot("how_hard")
		local sheets = buttons(playerGui.FL_Difficulty)
		table.sort(sheets, function(a, b)
			return a.object.AbsolutePosition.X < b.object.AbsolutePosition.X
		end)
		tap(sheets[1].object)
		run(1)
		shot("easy")
	end
	till(function()
		return state() ~= "Lobby" and me.Character ~= nil
	end, 60, "the second round begins")
	expect(
		workspace:GetAttribute("FL_Difficulty") == "Easy",
		"it is EASY (%s)",
		workspace:GetAttribute("FL_Difficulty")
	)
	expect(
		workspace:GetAttribute("FL_Mode") == "Classic",
		"it is Classic (%s)",
		workspace:GetAttribute("FL_Mode")
	)
	run(2)
	shot("second")
	local ready = button("READY") or button("GOT IT")
	if ready then
		tap(ready)
		run(1)
		shot("second_ready")
	end
	local again = live.behind(function()
		return server.use("bots").team({ live.ana }, { skill = 0.4 })
	end)
	for step = 1, (tonumber(X.most) or 60) do
		run(1)
		if step % 15 == 0 then
			shot("second")
		end
	end
	live.behind(function()
		server.use("bots").stop(again)
		if state() == "InProgress" then
			server.service("RoundService"):endRound(if X.win then "Victory" else "Defeat")
		end
		return true
	end)
	run(6)
	shot("second_results")
	if X.win then
		-- A round of Classic that is won goes on to the vote for the next one.
		for _ = 1, 4 do
			run(3)
			shot("second_won")
		end
		local home = button("RETURN TO LOBBY")
		if home then
			tap(home)
		else
			live.behind(function()
				live.ana.fire("LeaveMatch")
				return true
			end)
		end
	end
	print(
		"the server:",
		jsonencode(live.behind(function()
			local profiles = server.service("ProfileService")
			return {
				dollars = profiles:getDollars(live.ana.player),
				watts = profiles:getSeason(live.ana.player).watts,
				badges = profiles:getBadges(live.ana.player),
			}
		end))
	)
	till(function()
		return state() == "Lobby" and Menu:page() == "Root" and Menu:isOpen()
	end, 90, "back in the menu again")
	run(12)
	shot("menu_second")

	-- And what the pages say of it all.
	local function shut()
		for _, word in { "GOT IT", "NOT NOW", "NO THANKS" } do
			local each = button(word)
			if each then
				tap(each)
				run(1)
			end
		end
	end
	shut()
	for _, page in { "Season", "Inventory", "Career", "Ranks" } do
		tap(Menu:spot(page)[1])
		run(2.5)
		shot("page_" .. page)
		if page == "Inventory" then
			local badges = button("BADGES")
			if expect(badges ~= nil, "BADGES is on the INVENTORY page") then
				tap(badges)
				run(1.5)
				shot("page_badges")
			end
		end
		for _, name in
			{ "SeasonController", "InventoryController", "CareerController", "LeaderboardController" }
		do
			local each = Registry.find(name)
			if each and each.isOpen and each:isOpen() and each.close then
				each:close()
			end
		end
		run(1)
		shut()
	end
	Registry.find("PlayerListController"):open()
	run(2)
	shot("who_is_here")
end
for _, line in live.errors() do
	expect(false, "the server: %s", line)
end
