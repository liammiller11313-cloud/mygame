--[[
	special_pages — the two weapons out of a game pass on the pages of the menu. boot=0.

	Nobody sees them before Roblox has said that they are for sale and for how much (or not at all, while their file is
	not in the place), and the price is Roblox's word for word. Then each turns under the shop's lamp with what it does
	beside it; one is bought and is theirs at once: in LOADOUTS, in INVENTORY, where it turns too, and in the hand by one
	press in the shop.
	state=off       off sale, and neither owned: not a word of them anywhere
	state=silent    Roblox never answers
	state=owner     off sale, and both theirs
]]

local EngineCompat = require(moduleAt("shared/Util/EngineCompat"))
local own = EngineCompat.method
local state = CFG.extra.state or "sale"
-- What Roblox says of a pass, by its number.
local LAMP, FIREWORK = 2133763900, 2134233526
local answers: { [number]: any } = {}
local asked = 0
EngineCompat.method = function(instance: Instance, preferred: string, fallback: string)
	if preferred ~= "GetProductInfoAsync" then
		return own(instance, preferred, fallback)
	end
	return function(_, id: number)
		asked += 1
		local answer = answers[id]
		if not answer then
			error("HTTP 500")
		end
		return answer
	end
end
if state == "off" or state == "owner" then
	answers[LAMP] = { PriceInRobux = nil, IsForSale = false }
	answers[FIREWORK] = { PriceInRobux = nil, IsForSale = false }
end
boot()
Registry, PA = require(moduleAt("shared/Util/Registry")), require(moduleAt("shared/Net/Attributes")).Player
local GA = require(moduleAt("shared/Net/Attributes")).Game
local PassConfig = require(moduleAt("shared/Config/PassConfig"))
local NewGuns = require(moduleAt("shared/Util/NewGuns"))
local W = game:GetService("Workspace")

-- The shelf the server has filled: plain models of everything, and boxes for these two.
do
	local lib = loadchunk(readfile(CFG.here .. "/../scenarios/special_lib.luau"), "=special_lib")()({
		V3 = Vector3.new,
		CF = CFrame.new,
		make = function(class, name)
			local made = Instance.new(class)
			made.Name = name
			return made
		end,
	})
	local rows =
		loadchunk(readfile(CFG.here .. "/../../../src/server/Assets/ImportedGuns.lua"), "=ImportedGuns")()
	local storage = game:GetService("ReplicatedStorage")
	local assets = storage:FindFirstChild("Assets") or Instance.new("Folder")
	assets.Name = "Assets"
	assets.Parent = storage
	local shelf = assets:FindFirstChild("Weapons") or Instance.new("Folder")
	shelf.Name = "Weapons"
	shelf.Parent = assets
	local COLORS = {
		Body = Color3.fromRGB(150, 104, 58),
		Barrel = Color3.fromRGB(96, 66, 40),
		Mag = Color3.fromRGB(184, 92, 52),
		Glass = Color3.fromRGB(255, 226, 178),
		Flame = Color3.fromRGB(255, 180, 70),
		Lantern = Color3.fromRGB(60, 60, 58),
	}
	for _, id in lib.IDS do
		local model = lib.gun(id, rows, nil, false)
		for _, part in model:GetChildren() do
			part.Color = COLORS[string.sub(part.Name, #id + 2)] or Color3.fromRGB(170, 60, 50)
		end
		model.PrimaryPart = model:FindFirstChild(id .. "_Body")
		model.Parent = shelf
	end
	guns()
end
W:SetAttribute(GA.NewGuns, "")
local mine = state == "owner"
local lampPass, firePass = PassConfig.known("LamplighterPass").id, PassConfig.known("FourthOfJulyPass").id
menu({
	level = 30,
	dollars = 30000,
	owned = {
		UMP45 = true,
		M1911A1 = true,
		Knife = true,
		M4A1 = true,
		Lamplighter = mine or nil,
		FourthOfJuly = mine or nil,
	},
	passes = {
		BrickbattlerPack = { owns = false, known = true },
		[lampPass] = { owns = mine, known = true },
		[firePass] = { owns = mine, known = true },
	},
})
local Shop, Inventory = Registry.find("ShopController"), Registry.find("InventoryController")
local Pass = Registry.find("PassController")

-- What can be read of them on whatever is up, scrolled away or hidden too.
local function speaks(): string?
	for _, gui in playerGui:GetChildren() do
		if gui:IsA("ScreenGui") and gui.Enabled then
			for _, label in gui:GetDescendants() do
				if label:IsA("TextLabel") or label:IsA("TextButton") then
					local text = string.upper(label.Text)
					for _, name in { "LAMPLIGHTER", "FOURTH OF JULY", "FOURTHOFJULY" } do
						if string.find(text, name, 1, true) then
							return label:GetFullName() .. ": " .. label.Text
						end
					end
				end
			end
		end
	end
	return nil
end
local function says(text: string): GuiObject?
	for _, gui in playerGui:GetChildren() do
		if gui:IsA("ScreenGui") and gui.Enabled then
			for _, label in gui:GetDescendants() do
				if
					(label:IsA("TextLabel") or label:IsA("TextButton"))
					and string.find(label.Text, text, 1, true)
					and ui.shown(label)
				then
					return label
				end
			end
		end
	end
	return nil
end
local function look(what: string)
	run(1.2)
	for _, gui in playerGui:GetChildren() do
		-- (The menu lies under both of them.)
		if gui:IsA("ScreenGui") and gui.Enabled and (gui.Name == "FL_Shop" or gui.Name == "FL_Inventory") then
			for _, one in spills(gui) do
				expect(false, "%s: '%s' is wider or higher than its place", what, one.text)
			end
			checkFingers(gui, what, { Figure = "is turned, not pressed" })
			checkGlass(gui, what)
		end
	end
	SHOT(what)
end
local function nowhere(when: string)
	for _, category in { "PRIMARY", "SECONDARY", "PASSES" } do
		Shop:open(category)
		run(0.6)
		expect(speaks() == nil, "%s, the shop's %s says %s", when, category, tostring(speaks()))
		Shop:close()
		run(0.3)
	end
	for _, page in { "Weapons", "Loadout" } do
		Inventory:open(page)
		run(0.6)
		expect(speaks() == nil, "%s, %s says %s", when, page, tostring(speaks()))
		Inventory:close()
		run(0.3)
	end
end

if state ~= "owner" then
	nowhere("without the file")
end
W:SetAttribute(GA.NewGuns, table.concat(NewGuns.Ids, ","))
run(0.5)

if state == "off" or state == "silent" then
	nowhere(if state == "off" then "off sale" else "with Roblox silent")
	expect(asked > 0, "Roblox is not asked")
	run(130)
	nowhere("and later")
	return
end

if state == "sale" then
	-- Roblox has not answered yet. Now it does, with a price nobody here has ever heard of.
	expect(speaks() == nil, "before the answer: %s", tostring(speaks()))
	nowhere("before Roblox has answered")
	answers[LAMP] = { PriceInRobux = 137, IsForSale = true }
	answers[FIREWORK] = { PriceInRobux = 211, IsForSale = true }
	run(125)
end

Shop:open("PASSES", lampPass)
look("shop_lamp")
if state == "sale" then
	expect(says("137") ~= nil, "the price of the lamp is not there")
	expect(says("Tosses small flames") ~= nil, "nobody says what it does")
end
Shop:open("PASSES", firePass)
look("shop_firework")
if state == "sale" then
	expect(says("211") ~= nil, "the price of the firework is not there")
	local _, buy = Shop:spot("Buy")
	if expect(buy ~= nil, "it cannot be bought") then
		tap(buy)
		run(0.4)
		local want
		for _, one in sent do
			want = if one.name == "RequestPassPurchase" then one else want
		end
		expect(
			want ~= nil and (want[1] or (want.args and want.args[1])) == firePass,
			"the wrong pass is asked for"
		)
	end
	-- Bought, both: what the server says then.
	mine = true
	hear("PassesSynced", {
		BrickbattlerPack = { owns = false, known = true },
		[lampPass] = { owns = true, known = true },
		[firePass] = { owns = true, known = true },
	})
	local profile = Registry.find("ProfileController")
	hear("ProfileSynced", {
		dollars = 30000,
		owned = {
			UMP45 = true,
			M1911A1 = true,
			Knife = true,
			M4A1 = true,
			Lamplighter = true,
			FourthOfJuly = true,
		},
		loadouts = { profile:getLoadout(1), profile:getLoadout(2), profile:getLoadout(3) },
		active = 1,
		goal = "",
		degraded = false,
	})
	look("shop_bought")
	expect(says("CARRY THIS") ~= nil, "it cannot be taken from here")
	_, buy = Shop:spot("Buy")
	if buy then
		tap(buy)
		run(0.4)
		local set
		for _, one in sent do
			set = if one.name == "SetLoadout" then one else set
		end
		local kit = set and (set[1] or (set.args and set.args[1]))
		expect(kit and kit.slots and kit.slots.Secondary == "FourthOfJuly", "one press does not take it")
	end
end
Shop:close()
run(0.5)

Inventory:open("Weapons")
run(1)
look("inventory")
expect(says("GAME PASSES") ~= nil, "INVENTORY has no place for them")
local tile = nil
for _, each in playerGui:GetDescendants() do
	if
		each:IsA("GuiButton")
		and each:GetAttribute("Key")
		and string.find(each:GetAttribute("Key"), "Lamplighter", 1, true)
	then
		tile = each
	end
end
if expect(tile ~= nil, "the lamplighter is not in INVENTORY") then
	local turns = tile:FindFirstChild("Turning", true)
	expect(turns ~= nil and turns:IsA("ViewportFrame"), "it does not turn there")
	if turns then
		local model = turns:FindFirstChildWhichIsA("Model", true)
		expect(model ~= nil, "nothing turns there")
	end
	tap(tile)
	look("inventory_picked")
end
Inventory:close()
run(0.5)
Inventory:open("Loadout")
run(1)
Registry.find("LoadoutController"):_openPicker("Primary")
look("picker_primary")
expect(says("Lamplighter") ~= nil or says("LAMPLIGHTER") ~= nil, "it cannot go into a loadout")
Registry.find("LoadoutController"):_openPicker("Secondary")
look("picker_secondary")
Inventory:close()
