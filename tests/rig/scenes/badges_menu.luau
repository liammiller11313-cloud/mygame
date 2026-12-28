--[[
	badges_menu — the cards over the main menu: everything done before in one, single ones after each other, and what
	they wait for: a page, the vote, the way round the menu.
]]

local Badges = require(moduleAt("shared/Config/BadgeConfig"))
local Menu = menu()
local Card = Registry.find("BadgeController")
local card = gui("FL_BadgeCard")

local function wait(what: () -> boolean, most: number): number
	local from = E.S.now
	while E.S.now - from < most and not what() do
		step()
	end
	return E.S.now - from
end
local function up(): boolean
	return Card:isUp()
end
local function down(): boolean
	return not Card:isUp()
end
local function reads(text: string): boolean
	for _, each in words(card) do
		if string.find(each.object.Text, text, 1, true) then
			return true
		end
	end
	return false
end

expect(not up(), "nothing is up before anything has been earned")

-- Everything at once.
hear("BadgeEarned", { ids = table.clone(Badges.Order), before = true })
local waited = wait(up, 6)
expect(waited > 1 and waited < 3, "the big card comes after %.1f s", waited)
run(1.2)
expect(reads("19 BADGES FOR WHAT YOU HAVE DONE SO FAR"), "it says how many")
expect(reads("SEE THEM IN YOUR INVENTORY"), "and where they are")
checkGlass(card, "before")
SHOT("before")
local stood = 1.2 + wait(down, 12)
expect(stood > 6.8 and stood < 7.6, "it stood for %.1f s", stood)

-- As it will be for most: what a profile of many evenings can say.
hear("BadgeEarned", {
	ids = {
		"FirstNight",
		"FirstLight",
		"EscapedClinton",
		"EscapedCrossroads",
		"AlphaSurvivor",
		"Lifeline",
		"BigGame",
	},
	before = true,
})
wait(up, 6)
run(1)
expect(reads("7 BADGES FOR WHAT YOU HAVE DONE SO FAR"), "seven of them")
checkGlass(card, "seven")
SHOT("seven")
wait(down, 12)

-- Two in a row, with nothing pressed away by them.
hear("BadgeEarned", { ids = { "FirstLight", "SurvivedDevil" }, before = false })
wait(up, 6)
run(0.9)
expect(reads("BADGE EARNED") and reads("FIRST LIGHT") and reads("Win a round."), "the first of two")
expect(#buttons(card) == 0, "nothing on it takes a press")
checkGlass(card, "single")
expect(#spills(card) == 0, "every word stands in its place")
SHOT("single")
stood = 0.9 + wait(down, 8)
expect(stood > 3.8 and stood < 4.6, "it stood for %.1f s", stood)
wait(up, 6)
run(0.9)
expect(reads("SURVIVED DEVIL"), "and then the second")
wait(down, 8)

-- The longest sentence there is.
hear("BadgeEarned", { ids = { "FirstNight" }, before = false })
wait(up, 6)
run(0.9)
expect(#spills(card) == 0, "the longest sentence stands in its place")
SHOT("longest")

-- A page is opened under it: it goes, and as it had hardly been read it is there again afterwards.
wait(down, 8)
hear("BadgeEarned", { ids = { "Lifeline" }, before = false })
wait(up, 6)
run(0.5)
Registry.find("ShopController"):open()
run(0.4)
expect(not up(), "it gives way to the shop")
run(6)
expect(not up(), "and waits for as long as that is open")
Registry.find("ShopController"):close()
waited = wait(up, 6)
expect(waited < 5, "it comes again once the shop is shut")
wait(down, 8)
run(4)
expect(not up() and Card:waiting() == 0, "and that was all of it")

-- The card of a day's reward has the same place: never both.
local Award = Registry.find("AwardController")
hear(
	"ProgressionAwarded",
	{ kind = "Login", streak = 3, day = 3, dollars = 300, scrip = 15, drop = { dollars = 20, scrip = 0 } }
)
hear("BadgeEarned", { ids = { "FoundWally" }, before = false })
local both = false
local seen, from = false, E.S.now
while E.S.now - from < 14 do
	step()
	both = both or (Award:isUp() and up())
	seen = seen or Award:isUp()
end
expect(seen, "the reward's card was there")
expect(not both, "and never the two together")
run(1)

wait(down, 8)

-- Rubbish off the wire.
hear("BadgeEarned", nil)
hear("BadgeEarned", { ids = "FirstLight" })
hear("BadgeEarned", { ids = { 7, "Nonsense" }, before = true })
hear("BadgeEarned", {})
run(3)
expect(Card:waiting() == 0, "what is no badge is no card")
