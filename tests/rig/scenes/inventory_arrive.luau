--[[
	inventory_arrive — what is new and what is not, and who says so.

	case=before  the pack was bought long ago, and Roblox's answer comes late
	case=open    bought with the page open
	case=shop    bought in the shop: a gun, then the pack; the line over the shop and the way there
	case=round   bought in the middle of a round: it is in there at once, and the line comes with the menu
	case=things  a badge, a card and a paint
]]
local X = CFG.extra
X.who = "new"
X.case = X.case or "open"
local B = loadchunk(readfile(CFG.here .. "/inventory_base.luau"), "=inventory_base")()
local inv = B.inv
local note = playerGui.FL_InventoryNote
local pip = B.menu:spot("Inventory")[1]:FindFirstChild("Pip", true)
local shop = Registry.find("ShopController")
local four = B.Pass.Passes[1].grantsWeapons
local function buyPack()
	B.pass(true)
	run(0.1)
	B.packed = true
	B.sync()
	run(0.5)
end
local function weapons()
	return B.page("Weapons")
end
expect(
	not note.Enabled and not pip.Visible and not inv:hasNews(),
	"nothing is new for somebody who has just come in"
)

if X.case == "before" then
	B.packed = true
	B.sync()
	run(0.2)
	B.pass(true)
	run(1)
	expect(not note.Enabled and not pip.Visible, "what was theirs before is not announced")
	inv:open("Weapons")
	run(0.6)
	expect(
		B.heads(weapons())[1] == "BRICKBATTLER'S PACK",
		"and it is on top: %s",
		table.concat(B.heads(weapons()), ", ")
	)
	expect(B.flags(weapons()) == 0, "without a NEW: %d", B.flags(weapons()))
elseif X.case == "open" then
	inv:open("Weapons")
	run(0.6)
	expect(B.heads(weapons())[1] == "PRIMARY", "without the pack PRIMARY is first")
	B.pass(true)
	run(0.5)
	expect(B.heads(weapons())[1] == "BRICKBATTLER'S PACK", "it is there with the word of the pass alone")
	expect(B.flags(weapons()) == 4, "four new ones: %d", B.flags(weapons()))
	B.packed = true
	B.sync()
	run(0.5)
	expect(
		B.flags(weapons()) == 4 and #B.things(weapons()) == 7,
		"and the profile behind it changes nothing: %d of %d",
		B.flags(weapons()),
		#B.things(weapons())
	)
	expect(not note.Enabled, "nobody has to be told who is looking at it")
	inv:close()
	run(0.2)
	expect(not pip.Visible, "it has been seen: no square at the word")
	inv:open("Weapons")
	run(0.5)
	expect(B.flags(weapons()) == 0, "and NEW was there once: %d", B.flags(weapons()))
	inv:open("Loadout")
	run(0.3)
	B.owned.M249 = true
	B.sync()
	run(0.4)
	local flag = B.find("Weapons", B.gui().Scaled.Front).Strip:FindFirstChild("New")
	expect(flag and flag.Visible, "from another page the label has the flag")
elseif X.case == "shop" then
	shop:open()
	run(1)
	B.owned.M249 = true
	B.sync()
	run(0.6)
	expect(
		note.Enabled and note.Scaled.Go.Strip.Word.Text == "M249",
		"a bought gun is said over the shop: %s",
		note.Scaled.Go.Strip.Word.Text
	)
	expect(pip.Visible and inv:hasNews(), "and the square is at the word")
	SHOT("note")
	checkGlass(note, "note")
	checkFingers(note, "note")
	run(6.5)
	expect(not note.Enabled and pip.Visible, "it goes by itself, the square does not")
	buyPack()
	expect(
		note.Enabled and note.Scaled.Go.Strip.Word.Text == "BRICKBATTLER'S PACK",
		"the pack by its name: %s",
		note.Scaled.Go.Strip.Word.Text
	)
	if not DEVICE.pad then
		tap(note.Scaled.Go)
		run(0.8)
		expect(inv:isOpen() and not shop:isOpen() and weapons().Visible, "a press goes there")
		expect(B.flags(weapons()) == 5, "all five are new: %d", B.flags(weapons()))
		inv:close()
		run(0.3)
		expect(not pip.Visible, "and then the square is gone")
	end
elseif X.case == "round" then
	local GA = require(moduleAt("shared/Net/Attributes")).Game
	B.menu:close()
	run(1)
	expect(not B.menu:isOpen(), "in a round")
	buyPack()
	run(3)
	expect(not note.Enabled, "nothing is said in the middle of a fight")
	expect(inv:hasNews(), "but it is in there")
	B.menu:open()
	run(4)
	expect(note.Enabled, "with the menu the line comes")
	run(7)
	inv:open()
	run(0.6)
	expect(weapons().Visible, "and it opens where the new things are")
	expect(B.flags(weapons()) == 4, "four of them: %d", B.flags(weapons()))
	workspace:SetAttribute(GA.RoundState, "Starting")
	me:SetAttribute(PA.State, "Alive")
	run(0.3)
	workspace:SetAttribute(GA.RoundState, "InProgress")
	run(0.5)
	expect(not inv:isOpen(), "a round that begins takes the page down")
elseif X.case == "things" then
	B.badges.FirstNight = true
	B.sync()
	-- (A badge's line waits a second for the badge's own card.)
	run(1.3)
	expect(
		note.Enabled and note.Scaled.Go.Strip.Word.Text == "FIRST NIGHT",
		"a badge: %s",
		note.Scaled.Go.Strip.Word.Text
	)
	B.badges.FirstLight, B.badges.LightsOn = true, true
	B.sync()
	run(1.3)
	expect(
		note.Scaled.Go.Strip.Word.Text == "FIRST LIGHT AND 1 MORE",
		"two at once: %s",
		note.Scaled.Go.Strip.Word.Text
	)
	B.looks.CardStreetSign = true
	B.sync()
	run(0.5)
	expect(note.Scaled.Go.Strip.Word.Text == "STREET SIGN", "a card: %s", note.Scaled.Go.Strip.Word.Text)
	B.smith.owned.Tiger = true
	B.sync()
	run(0.5)
	expect(note.Scaled.Go.Strip.Word.Text == "TIGER", "a paint: %s", note.Scaled.Go.Strip.Word.Text)
	run(6.5)
	inv:open()
	run(0.5)
	expect(B.page("Cosmetics").Visible, "it opens on the first page with something new")
	expect(B.flags(B.page("Cosmetics")) == 1, "one flag: %d", B.flags(B.page("Cosmetics")))
	inv:open("Badges")
	run(0.5)
	expect(B.flags(B.page("Badges")) == 3, "three badges: %d", B.flags(B.page("Badges")))
	SHOT("badges")
	inv:open("Cards")
	run(0.5)
	inv:close()
	run(0.3)
	expect(not inv:hasNews() and not pip.Visible, "all of it has been looked at")
end
