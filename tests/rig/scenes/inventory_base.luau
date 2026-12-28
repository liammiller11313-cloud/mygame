--[[
	inventory_base — what the scenes of INVENTORY begin with: the client in the menu, somebody with things of their
	own, and a server that answers what the page asks it.

		local B = loadchunk(readfile(CFG.here .. "/inventory_base.luau"), "=inventory_base")()

	who=new is somebody who has just begun, who=all somebody with everything there is. Alone it is a scene as well:
	the page opens and shuts.

	B.owned, B.looks, B.badges ... are what the server has; B.sync() sends it. B.log is what the client has sent.
	models=0 leaves the guns without a model, so that their painted shapes are seen.
	The parts that other files bring (what a profile says of looks, badges and rounds) are filled in here only where
	the tree does not have them yet.
]]

local X = CFG.extra
local B = {}
local Weapons = require(moduleAt("shared/Config/WeaponConfig"))
local Pass = require(moduleAt("shared/Config/PassConfig"))
local Look = require(moduleAt("shared/Config/LookConfig"))
local Badge = require(moduleAt("shared/Config/BadgeConfig"))
local Smith = require(moduleAt("shared/Config/GunsmithConfig"))
local Economy = require(moduleAt("shared/Config/EconomyConfig"))
B.Pass, B.Look, B.Badge, B.Smith = Pass, Look, Badge, Smith
B.level, B.dollars, B.scrip, B.tier = 24, 12400, 385, 7
B.owned, B.looks, B.badges, B.history, B.lifetime = {}, {}, {}, {}, {}
B.smith = { owned = {}, guns = {} }
B.worn = { Card = "", Color = "", Badges = "" }
B.kits = {
	{ Primary = "M4A1", Secondary = "M1911A1", Melee = "Knife" },
	{ Primary = "UMP45", Secondary = "M1911A1", Melee = "Knife" },
	{ Primary = "UMP45", Secondary = "M1911A1", Melee = "Knife" },
}
B.active = 1
for id, free in Economy.defaultOwned() do
	B.owned[id] = free or nil
end

if X.who == "new" then
	B.level, B.dollars, B.scrip, B.tier = 1, 0, 0, 0
	B.kits[1].Primary = "UMP45"
	B.lifetime = { rounds = 1 }
	B.looks = { CardAlpha = true }
else
	for _, id in { "M4A1", "AKM", "Shotgun", "PPSh41", "M9", "Glock18", "Machete", "BaseballBat" } do
		B.owned[id] = true
	end
	B.looks = {
		CardStreetSign = true,
		CardEvidenceTag = true,
		CardLicensePlate = true,
		CardAlpha = true,
		ColorStreetlight = true,
		ColorTvBlue = true,
	}
	B.worn = { Card = "CardStreetSign", Color = "", Badges = "FirstNight,LightsOn" }
	for _, id in
		{
			"FirstNight",
			"FirstLight",
			"EscapedZombieville",
			"AlphaSurvivor",
			"LightsOn",
			"FoundWally",
			"LootRoom",
		}
	do
		B.badges[id] = true
	end
	B.smith = {
		owned = { Tiger = true, Moss = true, Night = true, Dice = true, Duck = true },
		guns = {
			M4A1 = { xp = Smith.xpFor(11) + 50, paint = "Tiger", charm = "Duck", name = "OLD FAITHFUL" },
			Shotgun = { xp = Smith.xpFor(5) + 20, paint = "Moss" },
			AKM = { xp = Smith.xpFor(3) },
		},
	}
	local t = os.time()
	B.history = {
		{
			mode = "Classic",
			map = "Zombieville",
			difficulty = "Medium",
			wave = 12,
			won = false,
			kills = 214,
			revives = 3,
			when = t - 600,
		},
		{
			mode = "Campaign",
			map = "Clinton",
			difficulty = "Hard",
			wave = 0,
			won = true,
			kills = 163,
			revives = 1,
			when = t - 5000,
		},
		{
			mode = "Classic",
			map = "Backrooms",
			difficulty = "Easy",
			wave = 15,
			won = true,
			kills = 402,
			revives = 0,
			when = t - 9000,
		},
		{
			mode = "EveryMan",
			map = "Crossroads",
			wave = 0,
			won = false,
			kills = 31,
			revives = 0,
			when = t - 90000,
		},
		{
			mode = "Versus",
			map = "Zombieville",
			wave = 4,
			won = true,
			kills = 55,
			revives = 6,
			when = t - 200000,
		},
		{
			mode = "Classic",
			map = "Zombieville",
			difficulty = "Devil",
			wave = 6,
			won = false,
			kills = 88,
			revives = 1,
			when = t - 300000,
		},
		{
			mode = "Classic",
			map = "Clinton",
			difficulty = "Medium",
			wave = 9,
			won = false,
			kills = 1,
			revives = 0,
			when = t - 400000,
		},
		{
			mode = "Campaign",
			map = "Backrooms",
			difficulty = "Easy",
			wave = 0,
			won = true,
			kills = 96,
			revives = 2,
			when = t - 500000,
		},
	}
	B.lifetime = {
		kills = 14210,
		rounds = 61,
		victories = 14,
		specialKills = 318,
		bossKills = 12,
		headshots = 3120,
		revives = 44,
		bestWave = 15,
		escZombieville = 1,
		escClinton = 1,
		rifleKills = 6100,
		pistolKills = 640,
		smgKills = 2210,
		shotgunKills = 900,
		meleeKills = 310,
		bestRound = 3146,
		bestRevives = 6,
		fastestEscape = 1300,
		weeklies = 1,
	}
end
if X.who == "all" then
	for _, slot in { "Primary", "Secondary", "Melee" } do
		for _, id in require(moduleAt("shared/Config/LoadoutConfig")).candidates(slot, nil) do
			B.owned[id] = true
		end
	end
	for _, entry in Look.List do
		B.looks[entry.id] = true
	end
	for _, id in Badge.Order do
		B.badges[id] = true
	end
	for _, order in { Smith.PaintOrder, Smith.CharmOrder } do
		for _, id in order do
			B.smith.owned[id] = true
		end
	end
	B.tier = 99
end
B.packed = X.who ~= "new" and X.case ~= "before"

-- ── what the other parts bring ──────────────────────────────────────────────

local store = Registry.find("ProfileController")
B.real = store.getLooks ~= nil
if not B.real then
	store.getLooks = function()
		return B.sentLooks or { owned = {}, worn = {} }
	end
	store.getBadges = function()
		return B.sentBadges or {}
	end
	store.getHistory = function()
		return B.sentHistory or {}
	end
end

local function keys(set)
	local out = {}
	for id in set do
		out[id] = true
	end
	return out
end

function B.wear()
	me:SetAttribute(PA.WornCard, B.worn.Card)
	me:SetAttribute(PA.WornColor, B.worn.Color)
	me:SetAttribute(PA.WornBadges, B.worn.Badges)
end

function B.sync()
	me:SetAttribute(PA.Dollars, B.dollars)
	me:SetAttribute(PA.Scrip, B.scrip)
	me:SetAttribute(PA.Level, B.level)
	local owned = keys(B.owned)
	if B.packed then
		for _, id in Pass.Passes[1].grantsWeapons do
			owned[id] = true
		end
	end
	B.sentLooks = { owned = keys(B.looks), worn = { Card = B.worn.Card, Color = B.worn.Color } }
	B.sentBadges, B.sentHistory = keys(B.badges), table.clone(B.history)
	local kits = {}
	for index, kit in B.kits do
		kits[index] = table.clone(kit)
	end
	hear("ProfileSynced", {
		dollars = B.dollars,
		owned = owned,
		loadouts = kits,
		active = B.active,
		abilities = {},
		abilitySlots = {},
		goal = "",
		degraded = false,
		tourPaid = true,
		smith = { owned = keys(B.smith.owned), guns = table.clone(B.smith.guns) },
		looks = B.sentLooks,
		badges = B.sentBadges,
		history = B.sentHistory,
	})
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
	})
end

function B.pass(owns: boolean, known: boolean?)
	hear("PassesSynced", { BrickbattlersPack = { owns = owns, known = known ~= false } })
end

-- ── the server ──────────────────────────────────────────────────────────────

B.log = {}
P.onSend = function(name, ...)
	local a = { ... }
	table.insert(B.log, { name, ... })
	if B.deaf then
		return
	end
	if name == "SetLoadout" then
		B.kits[a[1].index] = table.clone(a[1].slots)
		B.sync()
	elseif name == "SetActiveLoadout" then
		B.active = a[1]
		B.sync()
	elseif name == "WearLook" then
		B.worn[a[1]] = a[2]
		B.wear()
	elseif name == "SetWornReward" then
		me:SetAttribute(if a[1] == "Accent" then PA.Accent else PA.Callsign, a[2])
	elseif name == "BuyLook" then
		if B.silent then
			return
		end
		local look = Look.get(a[1])
		if B.refuse then
			hear("PurchaseResult", { itemId = a[1], ok = false, reason = B.refuse })
			return
		end
		B.looks[a[1]] = true
		B.scrip -= look.price
		hear("PurchaseResult", { itemId = a[1], ok = true })
		B.sync()
	end
end

function B.sentOf(name: string): (number, any)
	local n, last = 0, nil
	for _, each in B.log do
		if each[1] == name then
			n += 1
			last = each
		end
	end
	return n, last
end

-- ── the models ──────────────────────────────────────────────────────────────

local assets = game:GetService("ReplicatedStorage"):FindFirstChild("Assets")
	or newInstance("Folder", "Assets", game:GetService("ReplicatedStorage"))
local folder = assets:FindFirstChild("Weapons") or newInstance("Folder", "Weapons", assets)
for id in Weapons.Definitions do
	if X.models ~= "0" and not folder:FindFirstChild(id) then
		local model = newInstance("Model", id, nil)
		P.part("Handle", V(0.3, 0.5, 0.4), V(0, -0.3, 0), model)
		P.part("Barrel", V(0.3, 0.5, 3), V(0, 0, 0), model)
		model.Parent = folder
	end
end

-- ── the menu, and the page ──────────────────────────────────────────────────

if X.name then
	me.DisplayName = X.name
end

B.wear()
B.pass(B.packed, X.case ~= "before")
B.menu = (function()
	-- (The kit's own somebody would be sent over this one.)
	local before = profile.settings
	B.sync()
	hear("SettingsLoaded", before)
	local splash, menuOf = Registry.find("SplashController"), Registry.find("MainMenuController")
	run(3)
	if splash and splash:isRunning() then
		if DEVICE.pad then
			key(Enum.KeyCode.ButtonA)
		else
			local w, h = ui.viewport()
			input.down(w / 2, h / 2)
			run(0.07)
			input.up()
		end
	end
	for _ = 1, 100 do
		if menuOf:page() == "Root" then
			break
		end
		run(0.2)
	end
	expect(menuOf:page() == "Root", "the menu stands (%s)", tostring(menuOf:page()))
	run(1.5)
	return menuOf
end)()

B.inv = Registry.find("InventoryController")
function B.gui()
	return playerGui:FindFirstChild("FL_Inventory")
end
function B.find(name: string, under)
	return (under or B.gui()):FindFirstChild(name, true)
end
function B.page(id: string)
	return B.find("Page"):FindFirstChild(id)
end
function B.press(button)
	local ok = tap(button)
	run(0.3)
	return ok
end
function B.things(page)
	local out = {}
	for _, each in page.Things:GetChildren() do
		if each.Name == "Thing" then
			table.insert(out, each)
		end
	end
	table.sort(out, function(a, b)
		return a.LayoutOrder < b.LayoutOrder
	end)
	return out
end
function B.thing(page, name: string)
	for _, each in B.things(page) do
		if each.Face:FindFirstChild("Name").Text == name then
			return each
		end
	end
	return nil
end
function B.heads(page)
	local out = {}
	for _, each in page.Things:GetChildren() do
		if each.Name == "Heading" and each.Word.Visible then
			table.insert(out, each)
		end
	end
	table.sort(out, function(a, b)
		return a.LayoutOrder < b.LayoutOrder
	end)
	local words = {}
	for index, each in out do
		words[index] = each.Word.Text
	end
	return words
end
function B.flags(page)
	local n = 0
	for _, each in B.things(page) do
		local flag = each.Face:FindFirstChild("New")
		if flag and flag.Visible then
			n += 1
		end
	end
	return n
end
B.PAGES = { "Loadout", "Weapons", "Cosmetics", "Cards", "Badges", "Records" }

if string.find(CFG.device, ".") and string.find(debug.info(1, "s"), "scenes/") then
	-- Run by itself.
	B.inv:open()
	run(1)
	expect(B.inv:isOpen(), "it opens")
	B.inv:close()
	run(0.5)
	expect(not B.inv:isOpen() and not B.gui().Enabled, "and shuts")
end
return B
