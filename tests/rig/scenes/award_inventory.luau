--[[
	award_inventory — what THE LONG NIGHT has to do with INVENTORY: LAMP 12 in place of a level and a price, the way to
	THE STREET, the shelf for flashlights, the names among the callsigns; and nothing of it without a season.
	who=new, who=all as in inventory_base. page=<key> for one page's pictures alone.
]]
local X = CFG.extra
local B = loadchunk(readfile(CFG.here .. "/inventory_base.luau"), "=inventory_base")()
local K = loadchunk(readfile(CFG.here .. "/award_kit.luau"), "=award_kit")()
local Season = K.Season
local ends = 0
local season = nil :: any
local sync = B.sync
B.sync = function()
	sync()
	hear("ProgressionSynced", {
		xp = 48210,
		level = B.level,
		into = 900,
		cost = 1750,
		scrip = B.scrip,
		passTier = B.tier,
		degraded = false,
		quests = {},
		weekly = {},
		login = { day = 3, streak = 3, pending = false, dollars = 300, scrip = 15 },
		day = 20000,
		week = 2850,
		lifetime = table.clone(B.lifetime),
		season = season,
		sheets = {},
	})
end
local function begin(watts: number)
	Season.StartsAt = os.time() - 86400
	season = { id = Season.Id, watts = watts, taken = 0, bought = 0, endsAt = Season.endsAt() }
	B.sync()
	run(0.4)
end
-- The street itself is somebody else's: what it is asked is what counts here.
local went = nil :: any
if not Registry.find("SeasonController") then
	Registry.register("SeasonController", {
		open = function(_, lamp)
			went = lamp
		end,
		isOpen = function()
			return false
		end,
	})
else
	local street = Registry.find("SeasonController")
	local open = street.open
	street.open = function(self, lamp)
		went = lamp
		return open(self, lamp)
	end
end
local inv, press = B.inv, B.press
local function line(tile): string
	return tile.Face:FindFirstChild("Line").Text
end
local function has(page, name: string): boolean
	for _, each in page:GetDescendants() do
		if
			each:IsA("TextLabel")
			and each.Name == "Name"
			and each.Text == name
			and each.Parent.Name == "Face"
		then
			return true
		end
	end
	return false
end
local function lampWords(gui): string?
	for _, each in gui:GetDescendants() do
		if
			each:IsA("TextLabel")
			and each.Visible
			and (string.find(each.Text, "LAMP %d") or string.find(each.Text, "LONG NIGHT"))
		then
			return each.Text
		end
	end
	return nil
end

-- ── without a season ────────────────────────────────────────────────────────
if X.who ~= "all" then
	for _, id in { "Cosmetics", "Cards" } do
		inv:open(id)
		run(0.6)
		expect(
			lampWords(B.page(id)) == nil,
			"no word about lamps on %s: %s",
			id,
			tostring(lampWords(B.page(id)))
		)
	end
	inv:open("Cosmetics")
	run(0.6)
	local heads = table.concat(B.heads(B.page("Cosmetics")), " | ")
	expect(string.find(heads, "FLASHLIGHT", 1, true) == nil, "no shelf for what nobody can get: %s", heads)
	expect(
		not has(B.page("Cosmetics"), "RAIN") and not has(B.page("Cosmetics"), "NIGHT OWL"),
		"and nothing of the street on the others"
	)
	expect(
		string.find(heads, "OF 18", 1, true) ~= nil and string.find(heads, "OF 8", 1, true) ~= nil,
		"they are counted without it: %s",
		heads
	)
	SHOT("off")
end

-- ── with one ────────────────────────────────────────────────────────────────
begin(690)
B.looks.LightMoon, B.looks.NameNightOwl = true, true
B.smith.owned.RainPaint = true
B.sync()
run(0.6)
inv:open("Cosmetics")
run(1)
local page = B.page("Cosmetics")
local heads = table.concat(B.heads(page), " | ")
expect(
	string.find(heads, "FLASHLIGHT   1 OF 5", 1, true) ~= nil or X.who == "all",
	"the shelf is there: %s",
	heads
)
expect(string.find(heads, "PAINT   %d+ OF 24") ~= nil, "six paints more: %s", heads)
if X.who ~= "all" then
	expect(
		line(B.thing(page, "CASSETTE")) == "LAMP 12",
		"a lamp for a level and a price: %s",
		line(B.thing(page, "CASSETTE"))
	)
	expect(
		line(B.thing(page, "CANDLE")) == "LAMP 2 IS LIT",
		"one that is lit says so: %s",
		line(B.thing(page, "CANDLE"))
	)
	press(B.thing(page, "CASSETTE"))
	run(0.3)
	expect(
		page.Tray.Line.Text == "IT LIES UNDER LAMP 12 OF THE LONG NIGHT. LIGHT THAT, AND IT IS YOURS.",
		"the strip: %s",
		page.Tray.Line.Text
	)
	SHOT("charm")
	press(B.thing(page, "PRINTED EDITION") or B.thing(page, "CANDLE"))
	run(0.3)
	expect(
		string.find(page.Tray.Line.Text, "◈", 1, true) ~= nil,
		"the second row has its price: %s",
		page.Tray.Line.Text
	)
	press(B.thing(page, "COLD TV"))
	run(1)
	SHOT("light")
end
press(B.thing(page, "MOON"))
run(1)
expect(page.Tray.Act1.Strip.Word.Text == "WEAR IT", "a flashlight can be put on")
SHOT("light_mine")
table.clear(B.log)
press(page.Tray.Act1)
run(0.7)
local n, sent = B.sentOf("WearLook")
expect(n == 1 and sent[2] == "Light" and sent[3] == "LightMoon", "WEAR IT asks for the light")
me:SetAttribute(PA.WornLight, "LightMoon")
run(0.4)
expect(line(B.thing(page, "MOON")) == "WORN", "and it is worn")
press(B.thing(page, "NIGHT OWL"))
run(0.5)
SHOT("name")
table.clear(B.log)
press(page.Tray.Act1)
run(0.7)
n, sent = B.sentOf("SetWornReward")
expect(
	n == 1 and sent[2] == "Callsign" and sent[3] == "NameNightOwl",
	"a name goes through the old callsign's place"
)
expect(line(B.thing(page, "NIGHT OWL")) == "WORN", "and it is worn: %s", line(B.thing(page, "NIGHT OWL")))
if X.who ~= "all" then
	press(B.thing(page, "KEEPS THE LIGHTS ON"))
	run(0.5)
	SHOT("name_far")
	-- Something new from the street is told once.
	inv:close()
	run(1.5)
	local note = playerGui.FL_InventoryNote
	expect(not note.Enabled, "nothing to tell yet")
	B.looks.NameLastAwake = true
	B.sync()
	run(0.8)
	expect(
		note.Enabled and note:FindFirstChild("Word", true).Text == "LAST ONE AWAKE",
		"a new name is told: %s",
		note:FindFirstChild("Word", true).Text
	)
	run(6)
	expect(not note.Enabled, "once")
	inv:open("Cards")
	run(1)
	local cards = B.page("Cards")
	press(B.thing(cards, "LAST BUS"))
	run(1)
	expect(
		line(B.thing(cards, "LAST BUS")) == "LAMP 20",
		"a card says its lamp: %s",
		line(B.thing(cards, "LAST BUS"))
	)
	SHOT("card")
	press(cards.Tray.Act1)
	run(1)
	expect(went == 20 and not inv:isOpen(), "THE STREET is opened at that lamp (%s)", tostring(went))
end

-- ── over again ──────────────────────────────────────────────────────────────
season = nil
B.sync()
run(0.5)
if Registry.find("SeasonController").close then
	Registry.find("SeasonController"):close()
	run(0.5)
end
inv:open("Cosmetics")
run(1)
page = B.page("Cosmetics")
expect(has(page, "MOON") and has(page, "RAIN"), "what somebody has stays theirs")
if X.who ~= "all" then
	expect(not has(page, "COLD TV") and not has(page, "CASSETTE"), "and the rest is gone")
	expect(lampWords(page) == nil, "with every word about lamps: %s", tostring(lampWords(page)))
	SHOT("over")
end
