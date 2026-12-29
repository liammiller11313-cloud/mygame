--[[
	screens_owner — the owner's two pages in the middle of everything else (run with boot=0): thirty people with the longest
	names there are, keys pressed on REMOVED AND BANNED while a name is typed and after it, SETTINGS' own key, the round
	that begins, ends, and the owner who dies with a page open, and the controls given back after each.
]]

local Config = require(moduleAt("shared/Config/GameConfig"))
me._p.UserId = Config.Owners[1]
me._p.Name, me.DisplayName = "spacecase201", "spacecase201"
boot()
Registry = require(moduleAt("shared/Util/Registry"))
Attributes = require(moduleAt("shared/Net/Attributes"))
PA = Attributes.Player
local GA = Attributes.Game
local KEY = Enum.KeyCode
local W = game:GetService("Workspace")
local GuiService = game:GetService("GuiService")
local Menu = menu({ rounds = 30 })
local List, Page = Registry.find("PlayerListController"), Registry.find("BouncerPage")
local Input = Registry.find("InputController")

local PANELS = {
	"FL_Settings",
	"FL_Shop",
	"FL_Inventory",
	"FL_Career",
	"FL_Leaderboard",
	"FL_Codes_Panel",
	"FL_Loadouts",
	"FL_Play",
	"FL_Backpack",
	"FL_Requisitions",
	"FL_Pause",
	"FL_PlayerList",
	"FL_Abilities_Panel",
	"FL_Gunsmith",
	"FL_Notes",
}
local function others(): string
	local out = {}
	for _, name in PANELS do
		local screen = playerGui:FindFirstChild(name)
		if screen and screen.Enabled and name ~= "FL_Notes" then
			table.insert(out, name)
		end
	end
	return table.concat(out, " ")
end
local KEYS = {
	"W",
	"A",
	"S",
	"D",
	"O",
	"Tab",
	"M",
	"B",
	"E",
	"F",
	"G",
	"H",
	"I",
	"J",
	"K",
	"L",
	"N",
	"P",
	"Q",
	"R",
	"T",
	"U",
	"V",
	"X",
	"Z",
	"C",
	"One",
	"Two",
	"Space",
	"LeftShift",
}

-- ── thirty people ───────────────────────────────────────────────────────────
local people, here = {}, {}
for i = 1, 29 do
	local name = if i % 3 == 0
		then "WWWWWWWWWWWWWWWWWW" .. (10 + i)
		elseif i % 3 == 1 then "Ann_" .. i
		else "Illustrious_Person" .. i
	local who = E.addPlayer(name, 4000 + i, if i % 2 == 0 then "WWWWWWWWWWWWWWWWWWWW" else name)
	who:SetAttribute(PA.Level, 100)
	who:SetAttribute(PA.WornBadges, "FirstNight,FirstLight,AlphaSurvivor")
	table.insert(people, who)
	local notes = {}
	for _, kind in { "Air", "Far", "Fast", "Wall", "Shots", "Hits", "Reach", "Pass", "Flood" } do
		table.insert(notes, { kind = kind, count = 999, worst = 88.8 })
	end
	table.insert(here, { id = 4000 + i, notes = notes })
end
List:open()
run(1)
hear("BouncerNews", { kind = "Here", list = here })
run(1)
local screen = gui("FL_PlayerList")
local function tidy(gui_, tag: string)
	checkGlass(gui_, tag)
	checkFingers(gui_, tag)
	for _, each in spills(gui_) do
		if not string.find(pathOf(each.object), "NameCard", 1, true) then
			fail("%s: '%s' is %.0f wide in %.0f", tag, each.text, each.wide, each.room)
		end
	end
end
SHOT("thirty")
tidy(screen, "thirty")
local function row(who): any
	for _, frame in screen:FindFirstChild("List", true):GetChildren() do
		if frame.Name == "Row" and frame.LayoutOrder == who then
			return frame
		end
	end
	return nil
end
local last = row(30)
tap(last:FindFirstChild("Press"))
run(1)
SHOT("thirty_last")
tidy(screen, "the last of thirty is open")
local foot, listAt = { absolute(last) }, { absolute(screen:FindFirstChild("List", true)) }
expect(foot[2] + foot[4] <= listAt[2] + listAt[4] + 1, "all of the open row can be seen without scrolling")
expect(foot[2] >= listAt[2] - 1 or foot[4] > listAt[4], "its name as well")
tap(last.Bouncer.Bounce2)
run(0.8)
tidy(screen, "how long")
tap(last.Bouncer.Bounce1)
run(0.8)
SHOT("thirty_sure")
tidy(screen, "sure")
expect(
	string.find(last.Bouncer.Bounce1.Label.Text, "^SURE%?"),
	"it asks: %s",
	last.Bouncer.Bounce1.Label.Text
)
run(7)
List:close()
run(0.5)

-- ── keys on the page ────────────────────────────────────────────────────────
List:open()
run(0.5)
tap(screen:FindFirstChild("Panel", true):FindFirstChild("Bouncer"))
run(0.6)
expect(Page:isOpen(), "the page is open")
local mine = gui("FL_BouncerPage")
local field = mine:FindFirstChild("Input", true)
hear("BouncerNews", { kind = "Page", left = {}, bans = {} })
run(0.5)
if not DEVICE.pad then
	tap(field)
	run(0.3)
	expect(field:IsFocused(), "the box is being typed in")
	for _, name in KEYS do
		key(KEY[name])
	end
	run(0.3)
	expect(Page:isOpen() and others() == "", "typing opens nothing (%s)", others())
	key(KEY.Return)
	run(0.3)
	-- Not typing now.
	field:ReleaseFocus()
	run(0.2)
	for _, name in KEYS do
		if name == "P" then
			-- PAUSED comes up over whatever is there, this page as well, and puts it back.
			continue
		end
		key(KEY[name])
		run(0.1)
		expect(Page:isOpen() and others() == "", "%s over the page opens nothing (%s)", name, others())
		if others() ~= "" then
			SHOT("over_" .. name)
			key(KEY[name])
			run(0.3)
		end
		if not Page:isOpen() then
			List:close()
			Page:open()
			run(0.3)
		end
	end
end
Page:close()
List:close()
run(0.5)

-- ── the round begins under it ───────────────────────────────────────────────
Page:open()
run(0.5)
expect(Page:isOpen(), "open in the menu")
if not DEVICE.pad then
	tap(field)
	run(0.2)
end
guns()
round({ wave = 2, mates = 0 })
Menu:close()
run(1)
expect(not Page:isOpen() and not field:IsFocused(), "the round takes the page and the box")
expect(others() == "", "nothing else is up (%s)", others())
expect(Input:isEnabled(), "and the controls are the player's")
SHOT("round")

-- ── in the round ────────────────────────────────────────────────────────────
local function controls(tag: string)
	expect(Input:isEnabled(), "%s: the controls are the player's", tag)
	expect(
		GuiService.SelectedObject == nil or not GuiService.SelectedObject:IsDescendantOf(mine),
		"%s: nothing of the page is selected",
		tag
	)
end
List:open()
run(0.5)
Page:open()
expect(not Page:isOpen(), "not over the list itself")
tap(screen:FindFirstChild("Panel", true):FindFirstChild("Bouncer"))
run(0.6)
expect(Page:isOpen() and not Input:isEnabled(), "open in a round, and the controls are away")
hear(
	"BouncerNews",
	{ kind = "Page", left = { { id = 4001, name = "Ann_1", display = "Ann_1", ago = 3 } }, bans = {} }
)
run(0.4)
SHOT("in_round")
tidy(mine, "in a round")
-- The owner goes down, dies, and watches.
for _, now in { "Incapacitated", "Dead" } do
	me:SetAttribute(PA.State, now)
	hear("SurvivorStateChanged", { player = me, state = now })
	run(1)
	expect(not Input:isEnabled(), "%s: the page still has the controls", now)
	tidy(mine, now)
	SHOT(now)
end
tap(mine:FindFirstChild("Close", true))
run(0.5)
expect(List:isOpen(), "back to the names")
tap(screen:FindFirstChild("Close", true))
run(0.5)
me:SetAttribute(PA.State, "Healthy")
hear("SurvivorStateChanged", { player = me, state = "Healthy" })
run(1)
controls("closed again")

-- ── the round ends with it open ─────────────────────────────────────────────
Page:open()
run(0.5)
expect(Page:isOpen(), "open once more")
W:SetAttribute(GA.RoundState, "Victory")
hear("RoundStateChanged", { state = "Victory", payload = {} })
hear(
	"RoundEnded",
	{ outcome = "Victory", mode = "Classic", map = "Zombieville", wave = 12, waves = 12, stats = {} }
)
run(6)
SHOT("ended")
print("after the end: page", Page:isOpen(), "others", others(), "menu", Menu:isOpen())
if Page:isOpen() then
	tap(mine:FindFirstChild("Close", true))
	run(0.5)
	List:close()
	run(0.5)
end
