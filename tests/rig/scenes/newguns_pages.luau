--[[
	newguns_pages — the pages of the menu with and without the five guns that need their file (Shared/Util/NewGuns), as the
	server says it: none of them anywhere when it says none; all five in the shop, the loadout, the inventory and at the
	workbench once it does, also when that comes after the profile; and gone again, with another gun in their place.
	models=1 gives the shelf plain models, for a look at the cards.
]]

local W = game:GetService("Workspace")
local GA = require(moduleAt("shared/Net/Attributes")).Game
local Economy = require(moduleAt("shared/Config/EconomyConfig"))
local Weapons = require(moduleAt("shared/Config/WeaponConfig"))
local NewGuns = require(moduleAt("shared/Util/NewGuns"))
-- (Not the two that come out of a game pass: special_pages has those.)
local FIVE = {}
for _, id in NewGuns.Ids do
	if not Weapons.Definitions[id].passOnly then
		table.insert(FIVE, id)
	end
end
local ALL = table.concat(FIVE, ",")
local NAMES = {}
for _, id in FIVE do
	NAMES[string.upper(Weapons.Definitions[id].displayName)] = id
end

-- The server has looked and has none.
W:SetAttribute(GA.NewGuns, "")
menu({
	level = 30,
	dollars = 30000,
	owned = {
		UMP45 = true,
		M1911A1 = true,
		Knife = true,
		LeverAction = true,
		DesertEagle = true,
		M4A1 = true,
	},
	loadouts = {
		{ Primary = "LeverAction", Secondary = "DesertEagle", Melee = "Knife" },
		{ Primary = "M4A1", Secondary = "M1911A1", Melee = "Knife" },
		{ Primary = "UMP45", Secondary = "M1911A1", Melee = "Knife" },
	},
})
if CFG.extra.models then
	guns()
end

local Shop, Bench = Registry.find("ShopController"), Registry.find("GunsmithController")
local Inventory = Registry.find("InventoryController")

-- The names of the five that can be read on any screen that is up.
local function read(hidden: boolean): { [string]: boolean }
	local found = {}
	for _, gui in playerGui:GetChildren() do
		if gui:IsA("ScreenGui") and gui.Enabled then
			local said = {}
			if hidden then
				-- What a list has scrolled away as well, and what is hidden.
				for _, label in gui:GetDescendants() do
					if label:IsA("TextLabel") or label:IsA("TextButton") then
						table.insert(said, { text = label.Text })
					end
				end
			else
				said = words(gui, true)
			end
			for _, word in said do
				local text = string.upper(word.text)
				for name, id in NAMES do
					-- (Its id is as much of a trace as its name.)
					if string.find(text, name, 1, true) or string.find(text, string.upper(id), 1, true) then
						found[id] = true
					end
				end
			end
		end
	end
	return found
end
local function list(found): string
	local out = {}
	for id in found do
		table.insert(out, id)
	end
	table.sort(out)
	return table.concat(out, ", ")
end

-- Every page that lists guns, one after the other.
local function pages(tag: string): { [string]: { [string]: boolean } }
	local out = {}
	local function page(name: string, open: () -> (), close: () -> ())
		open()
		run(1.5)
		out[name] = read(tag ~= "gone")
		SHOT(tag .. "_" .. name)
		close()
		run(1)
	end
	for _, category in { "PRIMARY", "SECONDARY" } do
		page("shop_" .. string.lower(category), function()
			Shop:open(category)
		end, function()
			Shop:close()
		end)
	end
	page("inventory", function()
		Inventory:open()
	end, function()
		Inventory:close()
	end)
	page("picker", function()
		Inventory:open("Loadout")
		run(1)
		Registry.find("LoadoutController"):_openPicker("Primary")
	end, function()
		Inventory:close()
	end)
	page("weapons", function()
		Inventory:open("Weapons")
	end, function()
		Inventory:close()
	end)
	page("bench", function()
		Bench:open("LeverAction")
		run(1.5)
	end, function()
		if Bench:isOpen() then
			Bench:close()
		end
	end)
	return out
end

local none = pages("none")
for name, found in none do
	expect(next(found) == nil, "without the file %s speaks of %s", name, list(found))
end
local profile = Registry.find("ProfileController")
expect(profile:getLoadout(1).Primary == "UMP45", "in the hand there is the %s", profile:getLoadout(1).Primary)

-- The word comes late, after the profile.
W:SetAttribute(GA.NewGuns, ALL)
run(0.5)
expect(profile:getLoadout(1).Primary == "LeverAction", "then the %s", profile:getLoadout(1).Primary)
local all = pages("all")
for _, id in FIVE do
	local where = if Weapons.get(id).slot == "Primary" then "shop_primary" else "shop_secondary"
	expect(all[where][id], "%s is in the shop: %s", id, list(all[where]))
end
expect(all.picker.LeverAction and all.picker.P90, "the picker of the loadout has %s", list(all.picker))
expect(all.weapons.LeverAction and all.weapons.DesertEagle, "the inventory has %s", list(all.weapons))
expect(all.bench.LeverAction, "the bench has %s", list(all.bench))

-- One is bought, with the price on it.
Shop:open("PRIMARY", "Crossbow")
run(1.5)
SHOT("all_crossbow")
local _, buy = Shop:spot("Buy")
if expect(buy ~= nil, "the crossbow can be bought") then
	tap(buy)
	run(0.5)
	-- (Something dear can ask once more.)
	local last
	for _, one in sent do
		if one.name == "PurchaseItem" then
			last = one
		end
	end
	-- The server's answer.
	hear("PurchaseResult", { itemId = "Crossbow", ok = false, reason = "Not enough dollars" })
	run(6)
	if last then
		local id = last[1] or (last.args and last.args[1])
		expect(id == "Crossbow", "what is asked for is the %s", tostring(id))
	else
		print("the shop asks once more")
	end
end
Shop:close()
run(1)
expect(Economy.priceOf("Crossbow") ~= nil, "it has a price")

-- And gone, as on the next server: a new client, but the lists that were made once have to follow all the same.
W:SetAttribute(GA.NewGuns, "")
run(0.5)
for name, found in pages("gone") do
	expect(next(found) == nil, "gone, and %s speaks of %s", name, list(found))
end
