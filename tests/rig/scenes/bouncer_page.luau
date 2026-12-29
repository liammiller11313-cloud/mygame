--[[
	bouncer_page — REMOVED AND BANNED, the owner's page (run with boot=0): empty, with those who have just left and those
	who are banned, with two hundred bans, with a list that could not be read, in Studio, and with no answer at all. A
	name is typed and found, or not; everything asks before it does anything; nothing moves while it asks, though the
	server sends the page anew; and a stranger who has somehow opened it has nothing.
]]

local Config = require(moduleAt("shared/Config/GameConfig"))
me._p.UserId = Config.Owners[1]
me._p.Name, me.DisplayName = "spacecase201", "spacecase201"
boot()
Registry = require(moduleAt("shared/Util/Registry"))
Attributes = require(moduleAt("shared/Net/Attributes"))
PA = Attributes.Player
menu({ rounds = 30 })
run(1)
local Page = Registry.find("BouncerPage")
local DAY = 86400

local function acts(what: string?): { any }
	local out = {}
	for _, one in sent do
		if one.name == "BouncerAct" and (what == nil or one.args[1].what == what) then
			table.insert(out, one.args[1])
		end
	end
	return out
end

Page:open()
run(0.8)
local screen = gui("FL_BouncerPage")
expect(Page:isOpen() and #acts("Page") == 1, "it opens and asks")
local list = screen:FindFirstChild("List", true)
local function has(text: string): boolean
	-- (Also what is under the foot of the list, on a phone most of it.)
	for _, each in screen:GetDescendants() do
		if each:IsA("TextLabel") and string.find(each.Text, text, 1, true) then
			return true
		end
	end
	return false
end
local function tidy(tag: string)
	checkGlass(screen, tag)
	checkFingers(screen, tag)
	for _, each in spills(screen) do
		fail("%s: '%s' is %.0f wide in %.0f", tag, each.text, each.wide, each.room)
	end
end
expect(has("Looking."), "it says that it is asking")
SHOT("asking")

hear("BouncerNews", { kind = "Page", left = {}, bans = {}, failed = false, studio = false })
run(0.5)
expect(has("Nobody has left.") and has("Nobody is banned."), "an empty page says so")
SHOT("empty")
tidy("empty")

local function full(more: any?)
	local news = {
		kind = "Page",
		failed = false,
		studio = false,
		left = {
			{ id = 2001, name = "marcus_1", display = "Marcus", ago = 20, out = false, notes = {} },
			{
				id = 2003,
				name = "xX_JumpingJack_9_Xx",
				display = "JumpingJackTheThird",
				ago = 340,
				out = false,
				notes = {
					{ kind = "Air", count = 2, worst = 1 },
					{ kind = "Far", count = 1, worst = 1 },
					{ kind = "Fast", count = 12, worst = 2.4 },
					{ kind = "Wall", count = 4, worst = 1 },
				},
			},
			{
				id = 2004,
				name = "WWWWWWWWWWWWWWWWWWWW",
				display = "WWWWWWWWWWWWWWWWWWWM",
				ago = 1500,
				out = true,
				notes = {},
			},
		},
		bans = {
			{
				id = 3001,
				name = "OldBen",
				display = "OldBen",
				at = os.time() - 100,
				ends = os.time() + 6 * DAY + 5000,
			},
			{ id = 3002, at = os.time() - 5000, ends = -1 },
			{
				id = 3003,
				name = "SomebodyElse_1",
				display = "Somebody",
				at = os.time() - 9000,
				ends = os.time() + 4000,
			},
		},
	}
	for key, value in more or {} do
		news[key] = value
	end
	return news
end
hear("BouncerNews", full())
run(0.5)
SHOT("page")
tidy("the page")
expect(has("USER 3002"), "a name that has not come yet is a number")
expect(has("BANNED FOR GOOD") and has("LEFT 5 MINUTES AGO") and has("LEFT JUST NOW"), "the words")

local function rowOf(name: string): any
	for _, frame in list:GetChildren() do
		if frame.Name == "Row" and frame:FindFirstChild("Name") then
			if string.find(frame:FindFirstChild("Name").Text, name, 1, true) == 1 then
				return frame
			end
		end
	end
	return nil
end
local function strip(): any
	return list:FindFirstChild("Bouncer", true)
end
local function shownButtons(): { any }
	local out = {}
	for index = 1, 4 do
		local button = strip():FindFirstChild("Bounce" .. index)
		if button.Visible then
			table.insert(out, button)
		end
	end
	return out
end
local function said(): string
	local out = {}
	for _, button in shownButtons() do
		table.insert(out, button.Label.Text)
	end
	return table.concat(out, " | ")
end
local function places(): { [string]: number }
	local out = {}
	for _, frame in list:GetChildren() do
		if frame.Name == "Row" then
			local _, y = absolute(frame)
			out[frame:FindFirstChild("Name").Text] = y
		end
	end
	return out
end

-- ── who has just left is banned ──
tap(rowOf("JUMPING").Press)
run(1)
expect(string.find(said(), "^REMOVE") and string.find(said(), "| BAN$"), "the two buttons: %s", said())
SHOT("open")
tidy("an open row")
tap(shownButtons()[2])
run(0.8)
tap(shownButtons()[3])
run(0.1)
tap(shownButtons()[1])
run(0.7)
expect(#acts("Ban") == 0, "two quick taps banned somebody")
expect(string.find(said(), "SURE? BAN", 1, true) and string.find(said(), "FOR GOOD", 1, true), "%s", said())
SHOT("sure")
tidy("SURE?")
-- The page comes anew meanwhile, with somebody more on top.
local before = places()
local news = full()
table.insert(
	news.left,
	1,
	{ id = 2009, name = "Newest", display = "Newest", ago = 0, out = false, notes = {} }
)
news.bans[2].name, news.bans[2].display = "Named", "Named"
hear("BouncerNews", news)
run(0.5)
for name, y in places() do
	expect(before[name] and math.abs(before[name] - y) < 0.5, "%s moved under a question", name)
end
tap(shownButtons()[1])
run(0.4)
expect(
	#acts("Ban") == 1 and acts("Ban")[1].id == 2003 and acts("Ban")[1].span == "Good",
	"the right one is banned"
)
hear(
	"BouncerNews",
	{ kind = "Done", what = "Ban", id = 2003, ok = true, line = "JUMPINGJACKTHETHIRD IS BANNED FOR GOOD." }
)
run(0.3)
expect(has("IS BANNED FOR GOOD.") and #acts("Page") == 2, "it says so and asks for the page again")
table.remove(news.left, 3)
table.insert(
	news.bans,
	1,
	{ id = 2003, name = "xX_JumpingJack_9_Xx", display = "JumpingJackTheThird", at = os.time(), ends = -1 }
)
hear("BouncerNews", news)
run(0.5)
expect(has("NEWEST") and has("NAMED") and not has("USER 3002"), "and what came meanwhile is there now")
SHOT("done")
tidy("done")

-- ── let back in ──
tap(rowOf("WWWW").Press)
run(1)
expect(string.find(said(), "LET BACK IN | BAN", 1, true), "who was removed: %s", said())
SHOT("removed")
tidy("removed")
tap(rowOf("OLDBEN").Press)
run(1)
expect(said() == "LET BACK IN", "who is banned: %s", said())
tap(shownButtons()[1])
run(0.8)
expect(string.find(said(), "SURE? LET OLDBEN BACK IN", 1, true), "%s", said())
SHOT("back")
tidy("let back in")
tap(shownButtons()[1])
run(0.3)
expect(#acts("Back") == 1 and acts("Back")[1].id == 3001, "the right one comes back")
hear("BouncerNews", {
	kind = "Done",
	what = "Back",
	id = 3001,
	ok = false,
	line = "ROBLOX DID NOT LIFT THE BAN. PLAYERS > BANNINGENABLED HAS TO BE ON IN STUDIO.",
})
hear("BouncerNews", news)
run(0.6)
expect(has("DID NOT LIFT"), "and what Roblox said is there")
expect(said() == "LET BACK IN", "with the row still open")

-- ── a name is typed ──
local field = screen:FindFirstChild("Input", true)
local find = screen:FindFirstChild("Find", true)
tap(find)
run(0.4)
expect(#acts("Find") == 0 and has("TYPE A NAME FIRST"), "nothing is not a name")
field.Text = "nobody_1"
tap(find)
run(0.3)
expect(#acts("Find") == 1 and acts("Find")[1].name == "nobody_1" and has("LOOKING"), "it is asked")
tap(find)
run(0.2)
expect(#acts("Find") == 1, "and once")
hear("BouncerNews", { kind = "Found", line = "NOBODY ON ROBLOX HAS THAT NAME. IT IS THE ONE WITH THE @." })
run(0.4)
expect(has("NOBODY ON ROBLOX"), "nobody has it")
SHOT("nobody")
tidy("nobody")
field.Text = "stranger_1"
tap(find)
run(0.3)
hear(
	"BouncerNews",
	{ kind = "Found", id = 777001, name = "Stranger_1", display = "Stranger", here = false, out = false }
)
run(1)
expect(has("NOT ON THIS SERVER") and said() == "LET BACK IN | BAN", "somebody who is not here: %s", said())
SHOT("found")
tidy("found")
hear("BouncerNews", news)
run(0.3)
expect(has("STRANGER"), "a new page leaves who was found there")

-- ── two hundred, a list that could not be read, Studio, and nonsense ──
local many = {}
for index = 1, 200 do
	many[index] =
		{ id = 5000 + index, name = "Banned_" .. index, display = "Banned_" .. index, at = 0, ends = -1 }
end
hear("BouncerNews", full({ bans = many }))
run(0.5)
list.CanvasPosition = Vector2.new(0, 99999)
run(0.4)
expect(rowOf("BANNED_200") ~= nil, "the last of two hundred")
SHOT("many")
tap(rowOf("BANNED_200").Press)
run(1)
expect(said() == "LET BACK IN", "and it opens")
tidy("many")
hear("BouncerNews", full({ failed = true, bans = {} }))
run(0.4)
expect(has("could not be read"), "a store that is down")
hear("BouncerNews", full({ studio = true, bans = {} }))
run(0.4)
expect(has("In Studio nobody can be banned"), "Studio says so")
list.CanvasPosition = Vector2.zero
run(0.2)
SHOT("studio")
tidy("studio")
for _, bad in
	{
		{ kind = "Page" },
		{ kind = "Page", left = "x", bans = 5 },
		{
			kind = "Page",
			left = { 5, { id = "x" }, { id = 5, notes = { 3, { kind = 4 } } } },
			bans = { {}, { id = 1 } },
		},
		{ kind = "Found" },
		{ kind = "Done" },
		{ kind = "Here", list = { 4, {} } },
		"news",
	}
do
	hear("BouncerNews", bad)
	run(0.2)
end

-- ── the way out ──
if DEVICE.pad then
	key(Enum.KeyCode.ButtonB)
	run(0.6)
	if Page:isOpen() then -- (a row was open)
		key(Enum.KeyCode.ButtonB)
		run(0.6)
	end
else
	tap(screen:FindFirstChild("Close", true))
	run(0.6)
end
expect(
	not Page:isOpen() and Registry.find("PlayerListController"):isOpen(),
	"CLOSE leads back to WHO IS HERE"
)
expect(#list:GetChildren() == 0, "nothing is kept for a page that is shut")
Registry.find("PlayerListController"):close()
run(0.5)
-- No answer.
Page:open()
run(15)
expect(has("No answer came"), "silence is said")
-- The round begins: the page goes with the menu, and does not bring the list over the round.
Registry.find("MainMenuController"):close()
run(0.6)
expect(not Page:isOpen() and not Registry.find("PlayerListController"):isOpen(), "the round has the screen")

-- ── in the middle of a round ──
round({ wave = 3 })
run(1)
Registry.find("PlayerListController"):open()
run(0.6)
if gui("FL_PlayerList").Enabled then
	tap(gui("FL_PlayerList"):FindFirstChild("Panel", true):FindFirstChild("Bouncer"))
	run(0.6)
	expect(Page:isOpen(), "it opens in a round")
	SHOT("round")
	Page:close()
	run(0.5)
	expect(Registry.find("InputController"):isEnabled() ~= false, "and the controls are back")
end

-- ── somebody who is no owner ──
me._p.UserId = 1001
Page:open()
run(0.5)
expect(not Page:isOpen(), "a stranger can open it")
for _, line in ERRORS do
	print("ERROR", line)
end
