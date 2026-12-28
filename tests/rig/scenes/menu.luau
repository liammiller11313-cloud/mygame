--[[
	menu — the main menu stands; every word of the row at its foot opens its page, the page's own way out closes it,
	and the menu is there again. With a finger, a mouse or a controller, by the device's own rules.
]]

guns()
local Menu = menu()
-- Since alpha 80a the kits are the first page of INVENTORY, unless that is switched off.
local KITS = if Menu:spot("Inventory")[1]
	then { "Inventory", "InventoryController", "FL_Inventory" }
	else { "Loadouts", "LoadoutController", "FL_Loadouts" }
-- And with a season running THE STREET is where CODES was.
local STREET = if Menu:spot("Season")[1]
	then { "Season", "SeasonController", "FL_Season" }
	else { "Codes", "CodesController", "FL_Codes_Panel" }
SHOT("root")
local gui = gui("FL_MainMenu")
checkGlass(gui, "menu")

--[[ What each opens, and the screen its page is drawn on. `out` finds the button that closes it. ]]
local function byName(screen: string, name: string)
	return function()
		local found = playerGui:FindFirstChild(screen):FindFirstChild(name, true)
		return found
	end
end
local PAGES = {
	{ "Shop", "ShopController", "FL_Shop" },
	KITS,
	{ "Abilities", "AbilityPanelController", "FL_Abilities_Panel" },
	{ "Career", "CareerController", "FL_Career" },
	{ "Ranks", "LeaderboardController", "FL_Leaderboard" },
	STREET,
	{ "Settings", "SettingsController", "FL_Settings" },
	{ "Gunsmith", "GunsmithController", "FL_Gunsmith" },
}
local only = CFG.extra.only
for _, page in PAGES do
	local id, controller, screen = page[1], Registry.find(page[2]), page[3]
	if only and not string.find(only, id, 1, true) then
		continue
	end
	local spot = Menu:spot(id)
	if not expect(spot[1] ~= nil, "%s is in the row", id) then
		continue
	end
	tap(spot[1])
	run(3)
	expect(controller:isOpen(), "%s opens", id)
	local own = playerGui:FindFirstChild(screen)
	if not expect(own and own.Enabled, "%s has its screen up", id) then
		continue
	end
	SHOT(id)
	-- The way out of the gunsmith, the inventory and the street is a strip of tape that says BACK.
	local tape = id == "Gunsmith" or id == "Inventory" or id == "Season"
	local close = byName(screen, if tape then "Back" else "Close")()
	if expect(close ~= nil, "%s has a CLOSE", id) then
		tap(close)
		run(2)
		if not expect(not controller:isOpen(), "%s is closed by it", id) then
			controller:close()
			run(1.5)
		end
		expect(Menu:page() == "Root", "the menu stands again after %s (%s)", id, tostring(Menu:page()))
	end
end
