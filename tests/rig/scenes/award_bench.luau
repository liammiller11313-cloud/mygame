--[[
	award_bench — the street's paints and charms in the drawers of the workbench: LAMP 12 in place of a level and a price,
	four pages of paint, THE STREET as the way there from the menu and only words in a round; and nothing without a season.
]]
local B = loadchunk(readfile(CFG.here .. "/inventory_base.luau"), "=inventory_base")()
local K = loadchunk(readfile(CFG.here .. "/award_kit.luau"), "=award_kit")()
local Season = K.Season
local bench = Registry.find("GunsmithController")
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
local season = nil :: any
local function sync()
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
local function gui()
	return playerGui.FL_Gunsmith
end
local function all(): string
	local out = {}
	for _, each in gui():GetDescendants() do
		if each:IsA("TextLabel") and each.Text ~= "" then
			local shown, at = true, each
			while at and at:IsA("GuiObject") do
				shown = shown and at.Visible
				at = at.Parent
			end
			if shown then
				table.insert(out, each.Text)
			end
		end
	end
	return table.concat(out, " | ")
end
local function seen(text: string): boolean
	return string.find(all(), text, 1, true) ~= nil
end
local function hit(name: string)
	local button = gui():FindFirstChild(name, true)
	expect(button ~= nil and button.Visible, "%s is there", name)
	tap(button)
	run(0.9)
end
local GA = K.GA
-- The gun on the mat is one of the game's own, which takes something: the kit's is only a grip and a barrel.
local Pieces = require(moduleAt("shared/Util/GunPieces"))
game:GetService("ReplicatedStorage").Assets.Weapons.M4A1:SetAttribute(Pieces.Made, true)

-- Nothing on it, so that a drawer opens at its first page.
B.smith.guns.M4A1.paint, B.smith.guns.M4A1.charm = nil, nil
B.sync()
run(0.3)
local function drawer(name: string)
	if not gui():FindFirstChild(name, true).Visible then
		-- A phone shows one thing at a time.
		hit("Back")
	end
	hit(name)
end

-- ── without a season ────────────────────────────────────────────────────────
bench:open("M4A1", "menu")
run(3)
expect(bench:isOpen(), "the bench is there")
drawer("Paint")
expect(not seen("LAMP"), "no lamp: %s", all())
expect(seen("1 OF 3"), "three pages of paint: %s", all())
SHOT("off")

-- ── with one ────────────────────────────────────────────────────────────────
Season.StartsAt = os.time() - 86400
season = { id = Season.Id, watts = 690, taken = 0, bought = 0, endsAt = Season.endsAt() }
sync()
run(0.5)
expect(seen("1 OF 4"), "four of them now: %s", all())
hit("PageBefore")
expect(seen("LAMP 15") and seen("LAMP 8"), "the last page is the street's: %s", all())
SHOT("paint")
hit("Compartment2")
SHOT("paint_picked")
expect(seen("THE STREET") and seen("UNDER LAMP 15"), "the button leads there: %s", all())
drawer("Charm")
hit("PageBefore")
SHOT("charms")
hit("Compartment1")
local asked = #sent
expect(seen("LAMP 18"), "and so do the charms: %s", all())
hit("Main")
run(0.6)
expect(
	went == 18 and not bench:isOpen(),
	"THE STREET is opened at that lamp, and one has got up (%s)",
	tostring(went)
)
-- The page asks the server how it stands, and that is all.
for at = asked + 1, #sent do
	expect(sent[at].name == "RequestProgression", "and nothing was bought: %s", tostring(sent[at].name))
end
if Registry.find("SeasonController").close then
	Registry.find("SeasonController"):close()
	run(0.5)
end

-- ── one that is theirs ──────────────────────────────────────────────────────
B.smith.owned.RainPaint = true
B.sync()
sync()
bench:open("M4A1", "menu")
run(3)
drawer("Paint")
hit("PageBefore")
hit("Compartment1")
expect(not seen("THE STREET") and seen("YOURS"), "it goes on like any other: %s", all())
SHOT("mine")

-- ── it ends while somebody sits here ────────────────────────────────────────
season = nil
sync()
run(0.5)
expect(bench:isOpen() and not seen("LAMP"), "over, and no word about lamps: %s", all())
expect(seen("4 OF 4"), "the one that is theirs is still in the drawer: %s", all())
SHOT("over")
bench:close()
run(0.5)

-- ── in a round ──────────────────────────────────────────────────────────────
season = { id = Season.Id, watts = 0, taken = 0, bought = 0, endsAt = Season.endsAt() }
sync()
B.menu:close()
round({ mates = 0 })
went = nil
bench:open("M4A1", "round")
run(3)
if bench:isOpen() then
	drawer("Charm")
	hit("PageBefore")
	hit("Compartment1")
	expect(not seen("THE STREET") and seen("LAMP 18"), "in a round there are only words: %s", all())
	SHOT("round")
	expect(seen("LIGHT THAT, AND IT IS"), "with how one comes by it")
	expect(went == nil and bench:isOpen(), "and nothing leads away")
else
	expect(false, "the bench opens in a round")
end
