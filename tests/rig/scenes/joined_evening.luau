--[[
	joined_evening — one evening on one screen, in the order somebody meets what came new in alpha 80a: the menu, PLAY,
	the vote for the map, HOW HARD IS TONIGHT?, the round, the results with what the difficulty paid, the badges for it,
	INVENTORY with the new row in RECORDS and the badges with NEW on them, a card bought and put on, and WHO IS HERE,
	where everybody has theirs. Every page has a scene of its own; here one has to make room for the next.
]]

local B = loadchunk(readfile(CFG.here .. "/inventory_base.luau"), "=inventory_base")()
local H = loadchunk(readfile(CFG.here .. "/hardpage_kit.luau"), "=hardpage_kit")()
local GA = H.GA
local Menu, inv = B.menu, B.inv
local Vote, Page = Registry.find("MapVoteController"), Registry.find("DifficultyPage")
local Card, List = Registry.find("BadgeController"), Registry.find("PlayerListController")
local Maps = require(moduleAt("shared/Config/MapConfig"))
local badge, note = gui("FL_BadgeCard"), playerGui.FL_InventoryNote

-- One of the things of tonight that stand at the top in the middle by themselves: never two on one spot.
local function apart(when: string)
	expect(not (badge.Enabled and note.Enabled), "%s: the badge's card and the strip lie on each other", when)
end
local function watch(seconds: number, when: string)
	for _ = 1, math.ceil(seconds / 0.1) do
		run(0.1)
		if badge.Enabled and note.Enabled then
			apart(when)
			SHOT("clash")
			return
		end
	end
end
local function reads(screen, text: string): boolean
	for _, each in words(screen) do
		if string.find(each.text, text, 1, true) then
			return true
		end
	end
	return false
end

-- ── who is there: three others, with what they have put on ──────────────────
H.crowd(4)
for index, look in
	{ { "CardNeon", "FirstLight,BigGame" }, { "CardWarningTape", "" }, { "", "SurvivedDevil" } }
do
	local who = H.people[index]
	who:SetAttribute(PA.Level, 12 * index)
	who:SetAttribute(PA.WornCard, look[1])
	who:SetAttribute(PA.WornBadges, look[2])
end
B.badges = { AlphaSurvivor = true }
B.history = {}
B.worn = { Card = "", Color = "", Badges = "" }
B.wear()
B.sync()
H.lobby(0, { awaitingChoice = true })
run(1)

-- ── PLAY ────────────────────────────────────────────────────────────────────
tap(Menu:spot("Play")[1])
run(1.5)
expect(Menu:page() == "Modes", "PLAY leads to the modes")
local before = B.sentOf("RequestMode")
tap(Menu:spot("Classic")[1])
run(0.5)
local count, asked = B.sentOf("RequestMode")
expect(count == before + 1 and asked[2] == "Classic", "CLASSIC is asked for once (%d)", count - before)

-- ── the map ─────────────────────────────────────────────────────────────────
H.lobby(30)
votes(20)
run(2)
expect(Vote:isOpen() and not Page:isOpen(), "the map is asked for first")
hear("MapVoteUpdated", { tally = { [H.map] = 4 }, voters = 4, endsAt = H.now() + 3 })
hear("MapVoteResult", { winner = H.map, tally = { [H.map] = 4 } })
workspace:SetAttribute(GA.CurrentMap, H.map)
H.lobby(20)
H.ask(12)
run(4)

-- ── HOW HARD IS TONIGHT? ────────────────────────────────────────────────────
expect(H.screen().Enabled and not playerGui.FL_MapVote.Enabled, "then how hard, with the map's page gone")
-- (Its letters stand apart.)
local kicker = string.gsub(H.screen():FindFirstChild("Kicker", true).Text, " ", "")
expect(
	string.find(kicker, string.gsub(Maps.get(H.map).displayName, " ", ""), 1, true) ~= nil,
	"and it says for which map (%s)",
	kicker
)
tap(H.hit("Hard"))
expect(H.sentAs("CastDifficultyVote") ~= nil, "a press")
local told = nil
for _, each in B.log do
	told = if each[1] == "CastDifficultyVote" then each[2] else told
end
expect(told == "Hard", "HARD is sent (%s)", tostring(told))
H.say({ { me.UserId, "Hard" }, { H.people[1].UserId, "Hard" }, { H.people[2].UserId, "Easy" } })
run(0.6)
SHOT("hard")

-- Somebody looks at their things in between: the way back says that a vote waits, and it does.
inv:open("Records")
run(0.8)
local back = B.find("Back")
local function backSays(): string
	return back.Strip.Word.Text
end
expect(inv:isOpen() and backSays() == "VOTE NOW", "INVENTORY over it says VOTE NOW (%s)", backSays())
expect(reads(B.gui(), "YOUR LAST ROUNDS"), "RECORDS, before the first round")
expect(#B.find("Rounds"):GetChildren() > 0 and not B.find("Rounds"):FindFirstChild("Round"), "has no row")
tap(back)
run(0.8)
expect(not inv:isOpen() and H.screen().Enabled, "and leads back to it")
inv:open()
run(0.6)
H.win("Hard")
run(0.3)
expect(backSays() == "< BACK", "decided behind it: BACK again (%s)", backSays())
inv:close()
run(3)
expect(not Page:isOpen(), "the answer has gone")

-- ── the round ───────────────────────────────────────────────────────────────
me:SetAttribute(PA.LeftMatch, false)
B.deaf = false
round({ map = H.map, mode = "Classic", difficulty = "Hard", mates = 0, wave = 14 })
H.lobby(0, { inProgress = true })
run(1)
expect(not Menu:isOpen() and not Page:isOpen() and not inv:isOpen(), "the round has the screen")
hear("BadgeEarned", { ids = { "LootRoom" }, before = false })
B.badges.LootRoom = true
B.sync()
for _ = 1, 60 do
	if Card:isUp() then
		break
	end
	run(0.2)
end
run(0.9)
if expect(Card:isUp(), "a badge comes up in a quiet moment of it") then
	expect(reads(badge, "LOOT ROOM"), "with its name")
	checkGlass(badge, "the badge")
	SHOT("badge")
end
expect(not note.Enabled, "and the strip of INVENTORY keeps quiet in a round")
run(5)

-- ── won ─────────────────────────────────────────────────────────────────────
workspace:SetAttribute(GA.WavePhase, "Over")
workspace:SetAttribute(GA.RoundEndsAt, 0)
workspace:SetAttribute(GA.RoundState, "Victory")
hear("RoundPayout", {
	kills = 1240,
	bonus = 2050,
	waves = 15,
	victory = true,
	total = 3290,
	balance = B.dollars + 3290,
	night = { hardness = "Hard", extra = 575, scrip = 15 },
})
hear("RoundEnded", {
	outcome = "Victory",
	waveReached = 15,
	elapsed = 912,
	scores = {
		[me.Name] = {
			state = "Healthy",
			alive = true,
			incaps = 0,
			kills = 143,
			headshots = 31,
			revives = 2,
			damage = 9000,
		},
	},
})
hear("ProgressionAwarded", {
	kind = "Round",
	xp = 1450,
	scrip = 15,
	levels = 1,
	level = B.level,
	quests = {},
	weekly = {},
	bonuses = {},
	night = { hardness = "Hard", extra = 200, scrip = 15 },
})
B.dollars += 3290
B.scrip += 15
B.badges.FirstNight, B.badges.FirstLight, B.badges.SurvivedHard = true, true, true
B.history = {
	{
		mode = "Classic",
		map = H.map,
		difficulty = "Hard",
		wave = 15,
		won = true,
		kills = 143,
		revives = 2,
		when = os.time(),
	},
}
B.sync()
hear("BadgeEarned", { ids = { "FirstNight", "FirstLight", "SurvivedHard" }, before = false })
run(6)
local paid = playerGui.FL_MainMenu:FindFirstChild("Results", true):FindFirstChild("PayoutLine", true).Text
expect(
	string.find(paid, "HARD +$575, +15 SCRIP", 1, true) ~= nil,
	"the results say what HARD paid (%s)",
	(string.gsub(paid, "\n", " / "))
)
expect(not Card:isUp() and not note.Enabled, "and nothing lies on them")
SHOT("results")

-- ── back in the menu ────────────────────────────────────────────────────────
workspace:SetAttribute(GA.RoundState, "Lobby")
me:SetAttribute(PA.State, "Spectating")
H.lobby(0, { awaitingChoice = true })
Menu:open()
Menu:showRoot()
local seen, from = {}, E.S.now
while E.S.now - from < 60 do
	run(0.1)
	if badge.Enabled and note.Enabled then
		apart("in the menu")
		SHOT("clash")
		break
	end
	if Card:isUp() then
		for _, name in { "FIRST NIGHT", "FIRST LIGHT", "SURVIVED HARD" } do
			seen[name] = seen[name] or reads(badge, name)
		end
		if seen["SURVIVED HARD"] and not seen.shot then
			seen.shot = true
			run(0.8)
			SHOT("menu_badge")
		end
	elseif Card:waiting() == 0 and seen["SURVIVED HARD"] then
		break
	end
end
expect(
	seen["FIRST NIGHT"] and seen["FIRST LIGHT"] and seen["SURVIVED HARD"],
	"the three badges of the evening come one after the other"
)
watch(8, "after them")

-- ── INVENTORY ───────────────────────────────────────────────────────────────
local entry = Menu:spot("Inventory")[1]
local pip = entry:FindFirstChild("Pip", true)
expect(pip.Visible, "the square at INVENTORY says that something is new")
tap(entry)
run(1.2)
expect(inv:isOpen() and B.page("Badges").Visible, "it opens where the new things are")
expect(B.heads(B.page("Badges"))[1] == "EARNED 5 OF 19", "five badges now: %s", B.heads(B.page("Badges"))[1])
expect(B.flags(B.page("Badges")) == 4, "the four of tonight have NEW on them: %d", B.flags(B.page("Badges")))
expect(backSays() == "< BACK", "nothing is asked, so BACK is BACK")
SHOT("badges")
tap(B.thing(B.page("Badges"), "SURVIVED HARD"))
run(0.3)
tap(B.page("Badges").Tray.Act1)
run(0.5)
expect(B.worn.Badges == "SurvivedHard", "it is pinned to the card (%s)", B.worn.Badges)

inv:open("Records")
run(0.8)
local row = B.find("Rounds"):FindFirstChild("Round")
if expect(row ~= nil, "RECORDS has the row of tonight") then
	expect(
		row.Map.Text == Maps.get(H.map).displayName and row.Ended.Text == "WON",
		"%s, %s",
		row.Map.Text,
		row.Ended.Text
	)
	expect(
		string.find(row.What.Text, "HARD", 1, true) ~= nil
			and string.find(row.What.Text, "WAVE 15", 1, true) ~= nil,
		"with how hard it was (%s)",
		row.What.Text
	)
	expect(string.find(row.Did.Text, "143 KILLS", 1, true) ~= nil, "and the kills (%s)", row.Did.Text)
end
SHOT("records")

inv:open("Cards")
run(0.8)
local cards = B.page("Cards")
local price = B.Look.get("CardMovieTicket").price
local scrip = B.scrip
tap(B.thing(cards, "MOVIE TICKET"))
run(0.4)
expect(cards.Tray.Act1.Strip.Word.Text == "BUY", "a card that can be bought")
tap(cards.Tray.Act1)
run(1)
expect(
	B.scrip == scrip - price and cards.Tray.Act1.Strip.Word.Text == "WEAR IT",
	"bought (%d Scrip)",
	scrip - B.scrip
)
tap(cards.Tray.Act1)
run(0.8)
expect(B.worn.Card == "CardMovieTicket", "and put on (%s)", B.worn.Card)
SHOT("cards")
tap(back)
run(1.5)
expect(not inv:isOpen() and Menu:page() == "Root", "back in the menu")
expect(not note.Enabled, "and nobody is told of what they have just seen")

-- ── WHO IS HERE ─────────────────────────────────────────────────────────────
if DEVICE.pad then
	List:open()
else
	tap(gui("FL_PeopleButton"):FindFirstChild("People", true))
end
run(1.2)
local screen = gui("FL_PlayerList")
if expect(List:isOpen(), "WHO IS HERE opens") then
	local rows, badges = 0, 0
	for _, frame in screen:FindFirstChild("List", true):GetChildren() do
		if frame.Name == "Row" and frame.Visible then
			rows += 1
			if frame.LayoutOrder == 1 then
				local name = frame:FindFirstChild("Name", true).ContentText
				expect(string.upper(name) == string.upper(me.DisplayName), "you are first (%s)", name)
				for _, each in frame:GetDescendants() do
					badges += if each.Name == "Badge" and each.Visible then 1 else 0
				end
			end
		end
	end
	expect(rows == 4, "four rows (%d)", rows)
	expect(badges == 1, "with the badge of tonight on yours (%d)", badges)
	checkGlass(screen, "the list")
	SHOT("people")
end
