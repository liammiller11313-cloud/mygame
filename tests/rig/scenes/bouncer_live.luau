--[[
	bouncer_live — an owner's real client with the real server behind it (wire/live.luau; run with boot=0): somebody is
	noticed and it stands under their name, they are banned with the buttons, are gone from the list and from the
	server, stand on REMOVED AND BANNED, are typed as well, and are let back in. Another is removed, and one who has
	just left is banned from the page.
]]

local OWNER = require(moduleAt("shared/Config/GameConfig")).Owners[1]
me._p.UserId = OWNER
me._p.Name, me.DisplayName = "spacecase201", "spacecase201"
local live = loadchunk(readfile(CFG.rig .. "/wire/live.luau"), "=tests/rig/wire/live.luau")()(
	E,
	CFG,
	{ userId = OWNER, of = "spacecase201" }
)
live.start()
live.join()
expect(E.boot() ~= nil, "the client came up")
Registry = require(moduleAt("shared/Util/Registry"))
PA = require(moduleAt("shared/Net/Attributes")).Player
local Menu, Splash = Registry.find("MainMenuController"), Registry.find("SplashController")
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
if Splash:isRunning() then
	if DEVICE.pad then
		key(Enum.KeyCode.ButtonA)
	else
		local w, h = ui.viewport()
		input.down(w / 2, h / 2)
		run(0.07)
		input.up()
	end
end
till(function()
	return Menu:isOpen() and not Splash:isRunning()
end, 40, "the menu")
run(3)

local server = live.server
local Watchbook = server.module and server.module("Security/Watchbook") or live.G.module("Security/Watchbook")
local X = live.G.X
local people = live.behind(function()
	local out = {}
	for index, name in { "Marcus", "NightOwl", "Zoe", "Bill" } do
		out[index] = server.join(name)
	end
	return out
end)
local marcus, owl, zoe, bill = people[1], people[2], people[3], people[4]
run(3)
live.behind(function()
	Watchbook.note(marcus.player, "Air")
	Watchbook.note(marcus.player, "Fast", 3.1)
	return true
end)
run(0.5)
local List, Page = Registry.find("PlayerListController"), Registry.find("BouncerPage")
List:open()
run(2)
expect(List:isOpen(), "WHO IS HERE is open")
local screen = gui("FL_PlayerList")
local function rowOf(where, name: string): any
	for _, frame in where:FindFirstChild("List", true):GetChildren() do
		if frame.Name == "Row" then
			local label = frame:FindFirstChild("Name", true)
			if
				label
				and string.upper(label.ContentText ~= "" and label.ContentText or label.Text)
					== string.upper(name)
			then
				return frame
			end
		end
	end
	return nil
end
local function press(where, name: string, index: number)
	tap(rowOf(where, name):FindFirstChild("Bouncer"):FindFirstChild("Bounce" .. index))
	run(0.8)
end
expect(
	rowOf(screen, "Marcus").Noted.Text == "FLEW  ·  TOO FAST, UP TO 3.1 TIMES",
	"what the server says of Marcus: '%s'",
	rowOf(screen, "Marcus").Noted.Text
)
SHOT("noticed")

-- ── banned for a day ──
tap(rowOf(screen, "Marcus").Press)
run(1)
press(screen, "Marcus", 2)
press(screen, "Marcus", 1)
SHOT("sure")
press(screen, "Marcus", 1)
till(function()
	return marcus.gone and rowOf(screen, "Marcus") == nil
end, 8, "Marcus is gone")
expect(X.bans[marcus.userId] and X.bans[marcus.userId].duration == 86400, "Roblox has the ban")
expect(
	screen:FindFirstChild("Said", true).Text == "MARCUS IS BANNED FOR 1 DAY.",
	"'%s'",
	screen:FindFirstChild("Said", true).Text
)
SHOT("banned")

-- ── removed ──
tap(rowOf(screen, "NightOwl").Press)
run(1)
press(screen, "NightOwl", 1)
press(screen, "NightOwl", 1)
till(function()
	return owl.gone and rowOf(screen, "NightOwl") == nil
end, 8, "NightOwl is gone")
expect(X.bans[owl.userId] == nil, "and not banned")

-- ── one who has just left ──
live.behind(function()
	server.G.leave(zoe)
	return true
end)
run(1)
expect(rowOf(screen, "Zoe") == nil, "Zoe has left")
tap(screen:FindFirstChild("Panel", true):FindFirstChild("Bouncer"))
run(2)
local page = gui("FL_BouncerPage")
expect(Page:isOpen(), "the page")
expect(rowOf(page, "Zoe") and rowOf(page, "Zoe").Words.Text == "LEFT JUST NOW", "Zoe is on it")
expect(rowOf(page, "NightOwl") and rowOf(page, "NightOwl").Words.Text == "REMOVED", "and NightOwl")
expect(rowOf(page, "Marcus") and string.find(rowOf(page, "Marcus").Words.Text, "^BANNED UNTIL"), "and Marcus")
expect(rowOf(page, "Bill") == nil, "and not Bill, who is here")
SHOT("page")
tap(rowOf(page, "Zoe").Press)
run(1)
press(page, "Zoe", 2)
press(page, "Zoe", 3)
press(page, "Zoe", 1)
run(2)
expect(X.bans[zoe.userId] and X.bans[zoe.userId].duration == -1, "Zoe is banned for good")
expect(rowOf(page, "Zoe").Words.Text == "BANNED FOR GOOD", "and stands among the banned")

-- ── a name typed, and let back in ──
page:FindFirstChild("Input", true).Text = "@marcus"
tap(page:FindFirstChild("Find", true))
run(2)
expect(page:FindFirstChild("List", true):FindFirstChild("Bouncer", true), "Marcus is found, and open")
SHOT("found")
local strip = page:FindFirstChild("List", true):FindFirstChild("Bouncer", true)
expect(
	strip.Bounce1.Label.Text == "LET BACK IN" and not strip.Bounce2.Visible,
	"with one thing to do: %s",
	strip.Bounce1.Label.Text
)
tap(strip.Bounce1)
run(0.8)
tap(strip.Bounce1)
run(2)
expect(X.bans[marcus.userId] == nil, "Roblox has lifted it")
expect(
	rowOf(page, "Marcus") == nil or string.find(rowOf(page, "Marcus").Words.Text, "^LEFT"),
	"and he is off the list"
)
SHOT("back")
live.behind(function()
	marcus = server.join("Marcus")
	return true
end)
run(2)
expect(not marcus.gone, "Marcus is back")
expect(not bill.gone and (bill.count.BouncerNews or 0) == 0, "Bill has heard nothing of it")
for _, each in live.errors() do
	fail("the server: %s", each)
end
