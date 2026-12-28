--[[
	touch — every button of the main menu, its mode page and all of its pages can be hit with a thumb: at least 42
	points either way, on the glass, not under Roblox's own two buttons, not under or over another, and a press in
	its middle reaches it. On a computer the sizes are not asked.
]]

--[[ What was smaller than a thumb on 28 December 2026, with its smaller side on the smallest phone. A panel's header is
     44 reference points high, which is 33 on a phone (Widgets.thumbClose says so and mends it for two panels only). ]]
for name, least in
	{
		["FL_Loadouts%.Scaled%.Panel%.Body%.Cards%.Card%d%.Title"] = 16, -- the loadout's own name, to write in
		["FL_Inventory%.Scaled%.Front%.Board%.Paper%.Page%.Loadout%.Body%.Cards%.Card%d%.Title"] = 16, -- and on its page there
		["FL_Settings%.Scaled%.Panel%.Reset"] = 30,
		["FL_%w+%.Scaled%.Panel%.Close"] = 33,
		["FL_Abilities_Panel%.Scaled%.Panel%.Close"] = 33,
		["FL_Codes_Panel%.Scaled%.Panel%.Close"] = 33,
		["FL_Settings%.Scaled%.Panel%.Tabs%.%u+"] = 33,
		["FL_Shop%.Scaled%.Front%.TabRow%.Tabs%.%u+"] = 33,
		["FL_Codes_Panel%.Scaled%.Panel%.Redeem"] = 34,
		["FL_Settings%.Scaled%.Panel%.Rows%.%w+%.Down"] = 34,
		["FL_Settings%.Scaled%.Panel%.Rows%.%w+%.Up"] = 34,
		["FL_Shop%.Scaled%.Front%.Close"] = 36,
		["FL_Codes_Panel%.Scaled%.Panel%.Field%.Input"] = 39,
		["FL_Gunsmith%.Scaled%.Front%.GunTag%.Choose"] = 39,
	}
do
	table.insert(KNOWN, { name .. " is (%d+) x (%d+), less", least })
end
--[[ Held upright the game is not laid out: it asks Roblox to stay sideways (StarterGui.ScreenOrientation). What lies
     over what there is listed too, and only there. ]]
if DEVICE.h > DEVICE.w then
	for _, pattern in
		{
			"FL_MainMenu%.Menu%.Safe%.Layer%.Nav%.%a+ is %d+ x %d+, less",
			"Shop: a press on FL_Shop%.Scaled%.Front%.Rack%.List%.%w+ goes to FL_Shop%.Scaled%.Front ",
			"Shop: FL_Shop%.Scaled%.Front%.Rack%.List%.%w+ and FL_Shop%.Scaled%.Front%.Gunsmith lie over",
			"Loadouts: a press on FL_Loadouts%.Scaled%.Panel%.Body%.Right%.SetActive goes to",
			"Loadouts: FL_Loadouts%.Scaled%.Panel%.Body%.Right%.SetActive and .-Gunsmith lie over",
			"Abilities: FL_Abilities_Panel%.Scaled%.Panel%.Slots%.Slot2 is off the glass",
		}
	do
		table.insert(KNOWN, { pattern })
	end
end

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

local function look(screen, tag: string)
	settleScreen(screen)
	local count = checkFingers(screen, tag)
	checkGlass(screen, tag)
	expect(count > 0, "%s has something to press", tag)
	print(string.format("%s: %d buttons", tag, count))
	SHOT(tag)
end

look(playerGui.FL_MainMenu, "menu")
tap(Menu:spot("Play")[1])
run(2)
expect(Menu:page() == "Modes", "PLAY leads to the modes")
look(playerGui.FL_MainMenu, "modes")
tap(Menu:spot("Back")[1])
run(1.5)

for _, page in
	{
		{ "Shop", "ShopController", "FL_Shop" },
		KITS,
		{ "Abilities", "AbilityPanelController", "FL_Abilities_Panel" },
		{ "Career", "CareerController", "FL_Career" },
		{ "Ranks", "LeaderboardController", "FL_Leaderboard" },
		STREET,
		{ "Settings", "SettingsController", "FL_Settings" },
		{ "Gunsmith", "GunsmithController", "FL_Gunsmith" },
	}
do
	if CFG.extra.only and not string.find(CFG.extra.only, page[1], 1, true) then
		continue
	end
	local panel, screen = Registry.find(page[2]), playerGui[page[3]]
	tap(Menu:spot(page[1])[1])
	run(3)
	if expect(panel:isOpen(), "%s opens", page[1]) then
		look(screen, page[1])
	end
	panel:close()
	run(2)
end
