--[[
	bouncer_list — REMOVE and BAN on a name in WHO IS HERE, on an owner's screen (run with boot=0). What the server has
	noticed stands under a name; every question is asked, answered with NO, left alone, and answered with yes; two quick
	presses never act; nothing moves while a row is open, though people come and go; the one whose row is open leaves
	and can still be banned; what came of it is read at the head.

	    who=stranger   somebody who is no owner: none of it is there, and nothing of it is sent
	    round=1        a round is on, with the key held for a look on a computer
]]

local Config = require(moduleAt("shared/Config/GameConfig"))
local Bouncer = require(moduleAt("shared/Config/BouncerConfig"))
local stranger = CFG.extra.who == "stranger"
if not stranger then
	me._p.UserId = Config.Owners[1]
	me._p.Name, me.DisplayName = "spacecase201", "spacecase201"
end
boot()
Registry = require(moduleAt("shared/Util/Registry"))
Attributes = require(moduleAt("shared/Net/Attributes"))
PA = Attributes.Player
local GA = Attributes.Game
local List = Registry.find("PlayerListController")
menu({ rounds = 30 })

local NAMES = {
	{ "marcus_1", "Marcus" },
	{ "NightOwl", "NightOwl" },
	{ "xX_JumpingJack_9_Xx", "JumpingJackTheThird" },
	{ "Zoe", "Zoe" },
	{ "Bill", "Bill" },
	{ "Rochelle", "Rochelle" },
}
local people = {}
for index, name in NAMES do
	local who = E.addPlayer(name[1], 2000 + index, name[2])
	who:SetAttribute(PA.Level, index * 11)
	who:SetAttribute(PA.WornCard, ({ "CardStreetSign", "CardNeon", "", "CardMovieTicket" })[index % 4 + 1])
	who:SetAttribute(PA.WornBadges, if index % 2 == 0 then "FirstNight,FirstLight,AlphaSurvivor" else "")
	table.insert(people, who)
end
if CFG.extra.round then
	workspace:SetAttribute(GA.Mode, "Classic")
	workspace:SetAttribute(GA.RoundState, "InProgress")
	for index, who in people do
		who:SetAttribute(PA.State, "Healthy")
		who:SetAttribute(PA.LeftMatch, false)
		who:SetAttribute(PA.RoundKills, 40 - index)
	end
end
run(1)

local function acts(): { any }
	local out = {}
	for _, one in sent do
		if one.name == "BouncerAct" then
			table.insert(out, one.args[1])
		end
	end
	return out
end
local function did(): { any }
	local out = {}
	for _, act in acts() do
		if act.what ~= "Look" and act.what ~= "Away" and act.what ~= "Page" then
			table.insert(out, act)
		end
	end
	return out
end

List:open()
run(1)
local screen = gui("FL_PlayerList")
local list = screen:FindFirstChild("List", true)
local function row(who): any
	for _, frame in list:GetChildren() do
		if frame.Name == "Row" then
			local name = frame:FindFirstChild("Name", true)
			if name and string.upper(name.ContentText) == string.upper(who.DisplayName) then
				return frame
			end
		end
	end
	return nil
end

if stranger then
	tap(row(people[1]):FindFirstChild("Press"))
	run(1)
	for _, each in screen:GetDescendants() do
		expect(
			each.Name ~= "Bouncer" and each.Name ~= "Noted" and each.Name ~= "Said",
			"a stranger has %s",
			pathOf(each)
		)
	end
	expect(playerGui:FindFirstChild("FL_BouncerPage") == nil, "a stranger has the page")
	hear(
		"BouncerNews",
		{ kind = "Here", list = { { id = 2001, notes = { { kind = "Air", count = 1, worst = 1 } } } } }
	)
	run(0.5)
	for _, each in words(screen) do
		expect(not string.find(each.text, "FLEW", 1, true), "a stranger reads '%s'", each.text)
	end
	expect(#acts() == 0, "a stranger's client sent %d acts", #acts())
	SHOT("stranger")
	List:close()
	run(0.5)
	return
end

expect(#acts() == 1 and acts()[1].what == "Look", "the server is told that an owner looks")
hear("BouncerNews", {
	kind = "Here",
	list = {
		{ id = 2002, notes = { { kind = "Fast", count = 3, worst = 3.14 } } },
		{
			id = 2003,
			notes = {
				{ kind = "Air", count = 2, worst = 1 },
				{ kind = "Far", count = 1, worst = 1 },
				{ kind = "Fast", count = 12, worst = 2.4 },
				{ kind = "Wall", count = 4, worst = 1 },
				{ kind = "Shots", count = 31, worst = 1.7 },
				{ kind = "Nonsense", count = 2, worst = 1 },
			},
		},
	},
})
run(0.6)
SHOT("list")
checkGlass(screen, "the list")
checkFingers(screen, "the list")

local function strip(who)
	return row(who):FindFirstChild("Bouncer")
end
local function shownButtons(who): { any }
	local out = {}
	for index = 1, 4 do
		local button = strip(who):FindFirstChild("Bounce" .. index)
		if button.Visible then
			table.insert(out, button)
		end
	end
	return out
end
local function said(who): string
	local out = {}
	for _, button in shownButtons(who) do
		table.insert(out, button.Label.Text)
	end
	return table.concat(out, " | ")
end
local function tidy(tag: string)
	checkGlass(screen, tag)
	checkFingers(screen, tag)
	for _, each in spills(screen) do
		if not string.find(pathOf(each.object), "NameCard", 1, true) then
			fail("%s: '%s' is %.0f wide in %.0f", tag, each.text, each.wide, each.room)
		end
	end
end
-- Where every row is, to be compared with later.
local function places(): { [any]: number }
	local out = {}
	for _, frame in list:GetChildren() do
		if frame.Name == "Row" then
			local _, y = absolute(frame)
			out[frame] = y
		end
	end
	return out
end
local function still(before, tag: string)
	for frame, y in places() do
		if before[frame] then
			expect(math.abs(before[frame] - y) < 0.5, "%s: a row moved by %.1f", tag, y - before[frame])
		end
	end
end

-- ── nobody but them, and not oneself ──
tap(row(me):FindFirstChild("Press"))
run(1)
expect(strip(me) == nil, "an owner may ban themselves")
tap(row(me):FindFirstChild("Press"))
run(1)

-- ── REMOVE, asked and left alone ──
local jack = people[3]
tap(row(jack):FindFirstChild("Press"))
run(1)
SHOT("open")
tidy("an open row")
local rest = said(jack)
expect(
	string.find(rest, "^REMOVE") ~= nil and string.find(rest, "| BAN$") ~= nil,
	"the two buttons: %s",
	rest
)
local before = places()
tap(shownButtons(jack)[1])
run(0.1)
expect(
	string.find(said(jack), "SURE? REMOVE", 1, true) or string.find(said(jack), "SURE?", 1, true),
	"%s",
	said(jack)
)
-- The second of two quick taps.
tap(shownButtons(jack)[1])
run(0.8)
expect(#did() == 0, "two quick taps removed somebody")
SHOT("sure")
tidy("SURE?")
still(before, "a question")
run(Bouncer.SureFor)
expect(said(jack) == rest, "a question that is not answered goes: %s", said(jack))

-- ── people come and go while it is open ──
local bill = people[5]
tap(shownButtons(jack)[1])
run(0.8)
before = places()
bill.Parent = nil
E.emit(E.service("Players"), "PlayerRemoving", bill)
bill:Destroy()
local late = E.addPlayer("LateOne", 2050, "LateOne")
late:SetAttribute(PA.Level, 3)
hear(
	"BouncerNews",
	{ kind = "Here", list = { { id = 2001, notes = { { kind = "Air", count = 1, worst = 1 } } } } }
)
run(1.5)
still(before, "somebody came and somebody went")
expect(row(bill) ~= nil, "whoever went keeps their place")
expect(string.find(said(jack), "SURE?", 1, true), "and the question stands: %s", said(jack))
SHOT("comego")
-- NO.
local shownNow = shownButtons(jack)
expect(shownNow[#shownNow].Label.Text == "NO", "NO is the last")
tap(shownNow[#shownNow])
run(1)
expect(said(jack) == rest and #did() == 0, "NO does nothing")

-- ── BAN ──
shownNow = shownButtons(jack)
tap(shownNow[2])
run(0.8)
expect(said(jack) == "1 DAY | 7 DAYS | FOR GOOD | NO", "for how long: %s", said(jack))
SHOT("howlong")
tidy("for how long")
tap(shownButtons(jack)[2])
run(0.8)
expect(string.find(said(jack), "FOR 7 DAYS", 1, true), "sure: %s", said(jack))
SHOT("sureban")
tidy("SURE? BAN")
-- They leave with the question up, and are banned all the same.
before = places()
jack.Parent = nil
E.emit(E.service("Players"), "PlayerRemoving", jack)
jack:Destroy()
run(0.6)
still(before, "the one it is about has left")
expect(string.find(said(jack), "FOR 7 DAYS", 1, true), "the question is gone with them")
SHOT("leftopen")
tap(shownButtons(jack)[1])
run(0.4)
local act = did()[1]
expect(#did() == 1 and act.what == "Ban" and act.id == 2003 and act.span == "Week", "one ban is sent")
expect(strip(jack).Saying.Visible, "and it says that it is on its way")
hear(
	"BouncerNews",
	{ kind = "Done", what = "Ban", id = 2003, ok = true, line = "JUMPINGJACKTHETHIRD IS BANNED FOR 7 DAYS." }
)
run(1)
expect(row(jack) == nil and row(bill) == nil, "both who have left are gone from the list")
expect(
	screen:FindFirstChild("Said", true).Text == "JUMPINGJACKTHETHIRD IS BANNED FOR 7 DAYS.",
	"what came of it"
)
SHOT("banned")
tidy("what came of it")

-- ── REMOVE, and Roblox's word when a ban is not taken: the longest line there is ──
local owl = people[2]
tap(row(owl):FindFirstChild("Press"))
run(1)
tap(shownButtons(owl)[1])
run(0.8)
tap(shownButtons(owl)[1])
run(0.4)
act = did()[2]
expect(#did() == 2 and act.what == "Remove" and act.id == 2002, "one REMOVE is sent, for the right one")
hear("BouncerNews", {
	kind = "Done",
	what = "Ban",
	id = 2002,
	ok = false,
	line = "ROBLOX TOOK NO BAN. TRY AGAIN, AND LOOK WHETHER PLAYERS > BANNINGENABLED IS ON IN STUDIO. THEY ARE OUT OF THIS SERVER.",
})
owl.Parent = nil
E.emit(E.service("Players"), "PlayerRemoving", owl)
owl:Destroy()
run(1)
expect(row(owl) == nil, "they are gone")
SHOT("refused")
tidy("Roblox refused")

-- ── another name is pressed while a question is up ──
local marcus, zoe = people[1], people[4]
tap(row(marcus):FindFirstChild("Press"))
run(1)
tap(shownButtons(marcus)[1])
run(0.8)
expect(string.find(said(marcus), "SURE?", 1, true), "%s", said(marcus))
tap(row(zoe):FindFirstChild("Press"))
run(1)
expect(not strip(marcus).Visible and strip(zoe).Visible, "the other row is open now")
expect(string.find(said(zoe), "^REMOVE"), "with nothing asked: %s", said(zoe))
tap(row(marcus):FindFirstChild("Press"))
run(1)
expect(string.find(said(marcus), "^REMOVE"), "and the old question is gone: %s", said(marcus))
if DEVICE.pad then
	-- The way back shuts the row first.
	key(Enum.KeyCode.ButtonB)
	run(0.5)
	expect(List:isOpen() and not strip(marcus).Visible, "B shuts the row and not the page")
	local on = E.service("GuiService").SelectedObject
	expect(on and on:IsDescendantOf(screen), "a controller stands somewhere")
end

-- ── a look with the key held ──
if CFG.extra.round and not DEVICE.touch then
	List:close()
	run(0.5)
	input.keyDown(Enum.KeyCode.Tab)
	run(0.8)
	expect(List:leavesControls(), "it is a look")
	SHOT("peek")
	expect(
		not screen:FindFirstChild("Bouncer", true).Visible
			or screen:FindFirstChild("Press", true).Visible == false,
		"nothing to press"
	)
	input.keyUp(Enum.KeyCode.Tab)
	run(0.5)
	List:open()
	run(0.5)
end

-- ── the way to the page, and back ──
tap(screen:FindFirstChild("Panel", true):FindFirstChild("Bouncer"))
run(0.6)
local Page = Registry.find("BouncerPage")
expect(Page:isOpen() and not List:isOpen(), "REMOVED AND BANNED opens in its place")
expect(acts()[#acts()].what == "Page" and acts()[#acts() - 1].what == "Away", "and the server hears both")
if DEVICE.pad then
	key(Enum.KeyCode.ButtonB)
else
	tap(gui("FL_BouncerPage"):FindFirstChild("Close", true))
end
run(0.8)
expect(List:isOpen() and not Page:isOpen(), "and CLOSE leads back to the names")
List:close()
run(0.6)
expect(#did() == 2, "nothing else was done, %d", #did())
for _, line in ERRORS do
	print("ERROR", line)
end
