--[[
	att_rounds_words — every word that stands on the menu's pages, in a round, in the pause menu and on the results. Two
	trees can be laid side by side with it: a part that is switched off must have left nothing behind.

	    list=1 prints them, one a line, as "WORD <where>: <text>". With no=<word,word> none of these may be there.
]]

local seen = {}
local ban = if CFG.extra.no then string.split(CFG.extra.no, ",") else {}
local function shown(object): boolean
	while object and not object:IsA("PlayerGui") do
		if object:IsA("GuiObject") and not object.Visible then
			return false
		elseif object:IsA("LayerCollector") and not object.Enabled then
			return false
		end
		object = object.Parent
	end
	return true
end
local function read(where: string)
	for _, screen in playerGui:GetChildren() do
		for _, each in screen:GetDescendants() do
			if (each:IsA("TextLabel") or each:IsA("TextButton")) and each.Text ~= "" and shown(each) then
				local line = where .. ": " .. each.Text
				if not seen[line] then
					seen[line] = true
					if CFG.extra.list then
						print("WORD " .. line)
					end
					for _, word in ban do
						expect(
							string.find(each.Text, word, 1, true) == nil,
							"%s has the word %s (%s)",
							where,
							word,
							each.Text
						)
					end
				end
			end
		end
	end
end

guns()
local Menu = menu()
read("menu")
for _, page in
	{
		{ "Play", nil },
		{ "Shop", "ShopController" },
		{ "Inventory", "InventoryController" },
		{ "Loadouts", "LoadoutController" },
		{ "Abilities", "AbilityPanelController" },
		{ "Career", "CareerController" },
		{ "Ranks", "LeaderboardController" },
		{ "Settings", "SettingsController" },
	}
do
	local controller = page[2] and Registry.find(page[2])
	local ok, spot = pcall(function()
		return Menu:spot(page[1])
	end)
	if not ok or not spot or not spot[1] or not controller then
		continue
	end
	controller:open()
	run(2)
	read(page[1])
	expect(controller:isOpen(), "%s opens", page[1])
	if page[1] == "Settings" or page[1] == "Career" then
		for _, button in buttons(playerGui:FindFirstChild("FL_" .. page[1])) do
			if button.object and string.find(button.object.Name, "Tab") then
				tap(button.object)
				run(0.6)
				read(page[1])
			end
		end
	end
	controller:close()
	run(1.5)
end
round({ wave = 3 })
run(3)
read("round")
local pause = Registry.find("PauseController")
if pause then
	pause:open()
	run(1.5)
	read("pause")
	pause:close()
	run(1)
end
hear("RoundEnded", {
	outcome = "TeamWipe",
	waveReached = 5,
	mode = "Classic",
	duration = 300,
	players = {},
	mvp = nil,
})
run(4)
read("results")
