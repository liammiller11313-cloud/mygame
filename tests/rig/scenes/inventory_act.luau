--[[
	inventory_act — what a press does: the way in and out, and on each page the thing that can be done there, with the
	device's own hands. What the server is asked for is read off what the client has sent.
]]
local X = CFG.extra
local B = loadchunk(readfile(CFG.here .. "/inventory_base.luau"), "=inventory_base")()
local inv, press, find = B.inv, B.press, B.find
local gui = B.gui()
local gs = game:GetService("GuiService")
local shop, bench, loadouts =
	Registry.find("ShopController"), Registry.find("GunsmithController"), Registry.find("LoadoutController")
local function clear()
	table.clear(B.log)
end
local function text(tile, name: string)
	return tile.Face:FindFirstChild(name).Text
end
local function act(page, n: number)
	return page.Tray["Act" .. n]
end
-- Up from the workbench, as somebody does who is done there.
local function getUp()
	for _ = 1, 4 do
		if not bench:isOpen() then
			break
		end
		key(if DEVICE.pad then Enum.KeyCode.ButtonB else Enum.KeyCode.Backspace)
		run(1.5)
	end
	run(0.5)
end
local function word(button)
	return button.Strip.Word.Text
end

-- ── the way in ──────────────────────────────────────────────────────────────
local entry = B.menu:spot("Inventory")[1]
expect(entry ~= nil, "the row has INVENTORY")
expect(B.menu:spot("Loadouts")[1] == nil, "and not LOADOUTS")
expect(
	find("Label", entry).Text == "INVENTORY" and find("Line", entry).Text == "GUNS  CARDS  BADGES",
	"its words"
)
press(entry)
run(1)
expect(inv:isOpen() and gui.Enabled, "a press opens it")
expect(find("Board").Paper.Title.Text == "WHAT YOU START WITH", "on the kits")

-- ── the kits ────────────────────────────────────────────────────────────────
local kits = B.page("Loadout")
expect(find("Card1", kits) ~= nil, "the three kits hang in it")
expect(not loadouts:isOpen(), "and their own panel is shut")
press(find("Card2", kits))
press(find("SetActive", kits))
expect(B.sentOf("SetActiveLoadout") == 1, "kit 2 is the one to start with")
press(find("SlotPrimary", kits))
local list = find("PickList", kits)
expect(list.Visible, "a slot opens its list")
clear()
press(list:FindFirstChild("Shotgun"))
local n, sent = B.sentOf("SetLoadout")
expect(n == 1 and sent[2].index == 2 and sent[2].slots.Primary == "Shotgun", "a gun goes into kit 2")
press(find("SlotPrimary", kits))
key(if DEVICE.pad then Enum.KeyCode.ButtonB else Enum.KeyCode.Backspace)
run(0.2)
expect(inv:isOpen() and not list.Visible, "back goes out of the list first")
if not DEVICE.pad then
	press(find("SlotPrimary", kits))
	press(list:FindFirstChild("M249"))
	run(1)
	expect(shop:isOpen() and not inv:isOpen(), "a locked gun leads to the shop")
	expect(find("Card1", playerGui.FL_Loadouts) ~= nil, "and the kits have gone home")
	shop:close()
	run(0.4)
end
inv:open()
run(0.5)
press(find("Gunsmith", B.page("Loadout")))
run(2)
expect(bench:isOpen() and not inv:isOpen(), "GUNSMITH leads to the workbench")
getUp()
expect(not bench:isOpen() and inv:isOpen(), "and getting up from it leads back here")

-- ── weapons ─────────────────────────────────────────────────────────────────
inv:open("Weapons")
run(0.6)
local weapons = B.page("Weapons")
expect(
	B.heads(weapons)[1] == "BRICKBATTLER'S PACK",
	"the pack is on top: %s",
	table.concat(B.heads(weapons), ", ")
)
expect(B.thing(weapons, "CLASSIC SWORD") ~= nil, "with its sword")
run(0.6)
clear()
press(B.thing(weapons, "AKM"))
press(act(weapons, 2))
run(0.6)
n, sent = B.sentOf("SetLoadout")
expect(
	n == 1 and sent[2].index == 2 and sent[2].slots.Primary == "AKM" and sent[2].slots.Melee == "Knife",
	"AKM goes into kit 2 with the rest of it"
)
expect(
	string.find(text(B.thing(weapons, "AKM"), "Line"), "LOADOUT 2", 1, true) ~= nil,
	"and says so: %s",
	text(B.thing(weapons, "AKM"), "Line")
)
clear()
press(act(weapons, 2))
run(0.6)
expect(B.sentOf("SetLoadout") == 0, "what is in it is not sent again")
-- Two quick ones, faster than the server listens.
press(B.thing(weapons, "MACHETE"))
clear()
tap(act(weapons, 1))
tap(act(weapons, 3))
run(1.2)
expect(
	B.sentOf("SetLoadout") == 2 and B.kits[1].Melee == "Machete" and B.kits[3].Melee == "Machete",
	"two kits in a hurry are both told (%d)",
	(B.sentOf("SetLoadout"))
)
-- Into the same kit twice, before it has come back.
B.deaf = true
press(B.thing(weapons, "AKM"))
tap(act(weapons, 1))
press(B.thing(weapons, "M9"))
clear()
tap(act(weapons, 1))
run(0.8)
n, sent = B.sentOf("SetLoadout")
expect(
	sent and sent[2].slots.Primary == "AKM" and sent[2].slots.Secondary == "M9",
	"the second gun does not take the first out again"
)
run(3)
expect(
	not string.find(text(B.thing(weapons, "M9"), "Line"), "LOADOUT 1", 1, true),
	"what the server never confirms is not claimed for long: %s",
	text(B.thing(weapons, "M9"), "Line")
)
B.deaf = false

-- ── cards: wear, take off, buy ──────────────────────────────────────────────
inv:open("Cards")
run(0.6)
local cards = B.page("Cards")
clear()
press(B.thing(cards, "EVIDENCE TAG"))
expect(word(act(cards, 1)) == "WEAR IT", "one that is theirs can be worn")
press(act(cards, 1))
run(0.6)
n, sent = B.sentOf("WearLook")
expect(n == 1 and sent[2] == "Card" and sent[3] == "CardEvidenceTag", "WEAR IT is sent")
expect(
	text(B.thing(cards, "EVIDENCE TAG"), "Line") == "WORN" and word(act(cards, 1)) == "WORN",
	"and it is WORN"
)
press(act(cards, 1))
run(0.6)
expect(B.worn.Card == "" and text(B.thing(cards, "PLAIN"), "Line") == "WORN", "a second press takes it off")
clear()
press(B.thing(cards, "WARNING TAPE"))
expect(word(act(cards, 1)) == "BUY", "one that is not has BUY")
expect(
	string.find(cards.Tray.Line.Text, "FROM LEVEL 20, 150 SCRIP", 1, true) ~= nil,
	"with its level and price: %s",
	cards.Tray.Line.Text
)
press(act(cards, 1))
run(0.8)
n, sent = B.sentOf("BuyLook")
expect(n == 1 and sent[2] == "CardWarningTape", "BUY asks the server for it")
expect(
	B.thing(cards, "WARNING TAPE").Face.New.Visible and word(act(cards, 1)) == "WEAR IT",
	"it is theirs, new, and can be put on"
)
expect(
	find("Scrip", gui).Strip.Word.Text == "◈ 235",
	"the Scrip at the top went down: %s",
	find("Scrip", gui).Strip.Word.Text
)
clear()
press(B.thing(cards, "NEW MORNING"))
press(act(cards, 1))
expect(
	B.sentOf("BuyLook") == 0 and string.find(cards.Tray.Line.Text, "LEVEL 34", 1, true) ~= nil,
	"under its level nothing is asked: %s",
	cards.Tray.Line.Text
)
B.scrip = 20
B.sync()
run(0.3)
press(B.thing(cards, "MOVIE TICKET"))
press(act(cards, 1))
expect(
	B.sentOf("BuyLook") == 0 and string.find(cards.Tray.Line.Text, "100 SCRIP SHORT", 1, true) ~= nil,
	"nor without the Scrip: %s",
	cards.Tray.Line.Text
)
B.scrip = 300
B.refuse = "NOT TODAY"
B.sync()
run(0.3)
press(act(cards, 1))
run(0.3)
expect(
	cards.Tray.Line.Text == "NOT TODAY" and word(act(cards, 1)) == "BUY",
	"a no from the server is said: %s",
	cards.Tray.Line.Text
)
B.refuse, B.silent = nil, true
press(act(cards, 1))
run(0.3)
expect(word(act(cards, 1)) == "WAIT", "while there is no answer it says WAIT")
run(6.5)
expect(word(act(cards, 1)) == "BUY", "and not for the rest of the evening")
B.silent = nil

-- ── badges ──────────────────────────────────────────────────────────────────
inv:open("Badges")
run(0.6)
local badges = B.page("Badges")
expect(B.heads(badges)[1] == "EARNED 7 OF 19", "how many: %s", B.heads(badges)[1])
press(B.thing(badges, "LOOT ROOM"))
press(act(badges, 3))
run(0.6)
expect(B.worn.Badges == "FirstNight,LightsOn,LootRoom", "pinned at the third place: %s", B.worn.Badges)
press(act(badges, 1))
run(0.6)
expect(
	B.worn.Badges == "LootRoom,LightsOn,FirstNight",
	"and to the first, which changes places: %s",
	B.worn.Badges
)
press(act(badges, 1))
run(0.6)
expect(B.worn.Badges == "LightsOn,FirstNight", "a press on its own place takes it off: %s", B.worn.Badges)
press(B.thing(badges, "LIFELINE"))
expect(not act(badges, 1).Visible, "one that is not earned cannot be pinned")

-- ── cosmetics ───────────────────────────────────────────────────────────────
inv:open("Cosmetics")
run(0.6)
local cosmetics = B.page("Cosmetics")
press(B.thing(cosmetics, "TV BLUE"))
press(act(cosmetics, 1))
run(0.6)
expect(B.worn.Color == "ColorTvBlue", "a name color is worn: %s", B.worn.Color)
press(B.thing(cosmetics, "SCAVENGER"))
press(act(cosmetics, 1))
run(0.6)
expect(
	me:GetAttribute(PA.Callsign) == "scavenger",
	"a callsign too: %s",
	tostring(me:GetAttribute(PA.Callsign))
)
press(act(cosmetics, 1))
run(0.6)
expect(me:GetAttribute(PA.Callsign) == "", "and comes off")
press(B.thing(cosmetics, "GOLD"))
press(act(cosmetics, 1))
run(2)
expect(bench:isOpen() and not inv:isOpen(), "a paint leads to the workbench")
getUp()
expect(inv:isOpen() and B.page("Cosmetics").Visible, "and back to this page")

-- ── records ─────────────────────────────────────────────────────────────────
inv:open("Records")
run(0.6)
local records = B.page("Records")
local slips = 0
for _, each in records.Rounds:GetChildren() do
	slips += if each.Name == "Round" and each.Visible then 1 else 0
end
expect(slips == 8, "eight rounds: %d", slips)

-- ── the shop, the labels and the way out ────────────────────────────────────
inv:open("Weapons")
run(0.5)
press(find("Shop", find("Paper")))
run(1)
expect(shop:isOpen() and not inv:isOpen(), "SHOP leads to the shop")
shop:close()
run(0.5)
inv:open("Loadout")
run(0.5)
press(find("Badges", gui.Scaled.Front))
expect(B.page("Badges").Visible and not B.page("Loadout").Visible, "a label turns the page")
if DEVICE.pad then
	key(Enum.KeyCode.ButtonR1)
	run(0.3)
	expect(B.page("Records").Visible, "RB goes to the next page")
	key(Enum.KeyCode.ButtonL1)
	run(0.3)
	expect(
		gs.SelectedObject and gs.SelectedObject:IsDescendantOf(B.page("Badges")),
		"LB back, and the highlight is on the page"
	)
	key(Enum.KeyCode.ButtonA)
	run(0.3)
	expect(
		gs.SelectedObject and gs.SelectedObject:IsDescendantOf(B.page("Badges").Tray),
		"A goes on to what can be done"
	)
	key(Enum.KeyCode.ButtonB)
	run(0.3)
	expect(
		inv:isOpen() and gs.SelectedObject and gs.SelectedObject.Name == "Thing",
		"B goes back to the tile"
	)
	expect(walk(find("Back", gui.Scaled.Front)) ~= nil, "BACK can be walked to")
	expect(walk(B.things(B.page("Badges"))[19]) ~= nil, "and the last badge")
	key(Enum.KeyCode.ButtonB)
	run(0.5)
	expect(not inv:isOpen(), "and a second one goes out")
	expect(
		gs.SelectedObject and not gs.SelectedObject:IsDescendantOf(gui),
		"the highlight is in the menu: %s",
		pathOf(gs.SelectedObject)
	)
else
	press(find("Back", gui.Scaled.Front))
	run(0.5)
	expect(not inv:isOpen() and not gui.Enabled, "BACK closes it")
end
expect(B.menu:page() == "Root", "and the menu is there")
local left = 0
for _, each in gui:GetDescendants() do
	if each:IsA("ViewportFrame") and each.Name ~= "Avatar" then
		left += 1
	end
end
expect(left == 0, "no picture is left drawing behind it (%d)", left)
