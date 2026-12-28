--[[
	fix_menu_later — what the menu holds before anybody has pressed anything, and that a page which is built later (UI/Later)
	is all there in the very frame it is asked for: by its word, at once and without one, and on a controller. THE
	STREET is one of them: a season began three days ago. The vote for how hard it is to be has its sheets before it is on
	the screen. Run with boot=0.
]]
require(moduleAt("shared/Config/SeasonConfig")).StartsAt = os.time() - 3 * 86400
boot()
Registry, PA = require(moduleAt("shared/Util/Registry")), require(moduleAt("shared/Net/Attributes")).Player

local function all(object: Instance): number
	return #object:GetDescendants() + 1
end

menu()
run(3)
local standing = all(playerGui)
print("INSTANCES", standing)
-- It was 9,094 on an iPhone 14 and 9,151 on a computer in alpha 80a.
expect(standing <= 6060, "the menu alone holds %d instances", standing)
SHOT("menu")

local Menu = Registry.find("MainMenuController")
local PAGES = {
	{ word = "Inventory", gui = "FL_Inventory", least = 700, name = "InventoryController" },
	{ word = "Career", gui = "FL_Career", least = 700, name = "CareerController" },
	{ word = "Gunsmith", gui = "FL_Gunsmith", least = 700, name = "GunsmithController" },
	{ word = "Season", gui = "FL_Season", least = 300, name = "SeasonController" },
}

--[[ Half of the devices press the words, which builds a page as the word is reached for. The rest call the page by
     itself, with nothing before it: as the player list, the shop and Wally's tour do. ]]
local pressed = DEVICE.pad or DEVICE.name == "iphone14" or DEVICE.name == "ipad9"
for _, page in PAGES do
	local word = Menu:spot(page.word)[1]
	expect(word ~= nil, "%s is a word of the menu", page.word)
	if word then
		local gui, controller = playerGui[page.gui], Registry.find(page.name)
		if pressed then
			tap(word)
		else
			controller:open()
		end
		local first = all(gui)
		expect(gui.Enabled and controller:isOpen(), "%s opens", page.word)
		expect(first >= page.least, "%s is there at once (%d instances)", page.word, first)
		run(1.5)
		local later = all(gui)
		-- (Its own list may be filled by an answer that comes a moment later.)
		expect(first >= later * 0.8, "%s: %d at once and %d a moment later", page.word, first, later)
		SHOT(string.lower(page.word))
		-- The way back is still its own.
		if DEVICE.pad then
			pad(Enum.KeyCode.ButtonB)
		else
			controller:close()
		end
		run(1.2)
		expect(not controller:isOpen() and not gui.Enabled, "%s closes", page.word)
		-- And once more: nothing is built twice.
		controller:open()
		run(1.5)
		expect(all(gui) <= later * 1.1, "%s is not built twice (%d, then %d)", page.word, later, all(gui))
		controller:close()
		run(1.2)
	end
end
-- Whoever has been to all of them has no more than there was at the start before.
print("AFTER ALL OF THEM", all(playerGui))

-- ── how hard it is to be ────────────────────────────────────────────────────
local function ask(open: boolean)
	hear("DifficultyVoteState", {
		open = open,
		endsAt = workspace:GetServerTimeNow() + 12,
		votes = {},
		voters = 2,
		alone = false,
	})
end
local sheets = playerGui.FL_Difficulty
local asked = false
sheets:GetPropertyChangedSignal("Enabled"):Connect(function()
	if sheets.Enabled then
		asked = true
		expect(all(sheets) > 800, "the sheets are there as the vote comes up (%d)", all(sheets))
	end
end)
ask(true)
run(2.5)
expect(asked, "the vote came up")
SHOT("difficulty")
