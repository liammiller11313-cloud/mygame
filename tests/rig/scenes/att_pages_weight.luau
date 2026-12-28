--[[
	att_pages_weight — how heavy every page is: the instances it makes when it is first opened and after it has been
	used (every list pushed to its end and back), and the processor's time of the engine for that opening. Run with
	boot=0. only=Season,Shop for some of them; parts=1 says what the first of them is made of.

	The numbers compare the pages with each other. They are not a phone's milliseconds.
]]
local X = CFG.extra
local B = loadchunk(readfile(CFG.here .. "/street_base.luau"), "=street_base")()
boot()
Registry, PA = require(moduleAt("shared/Util/Registry")), require(moduleAt("shared/Net/Attributes")).Player
B.begin()
guns()

local function count(root): number
	return #root:GetDescendants()
end
local function whole(): number
	return count(playerGui)
end
local function lists(root)
	local out = {}
	for _, each in root:GetDescendants() do
		if each:IsA("ScrollingFrame") and shown(each) then
			table.insert(out, each)
		end
	end
	return out
end

local rows = {
	{ "Season", "SeasonController" },
	{ "Missions", "SeasonController", "openSheets" },
	{ "Shop", "ShopController" },
	{ "Inventory", "InventoryController" },
	{ "Inventory Cosmetics", "InventoryController", "open", "Cosmetics" },
	{ "Inventory Cards", "InventoryController", "open", "Cards" },
	{ "Inventory Badges", "InventoryController", "open", "Badges" },
	{ "Inventory Records", "InventoryController", "open", "Records" },
	{ "Gunsmith", "GunsmithController" },
	{ "Career", "CareerController" },
	{ "Ranks", "LeaderboardController" },
	{ "Settings", "SettingsController" },
	{ "People", "PlayerListController" },
	{ "Play", "PlayController" },
	{ "How to play", "BriefController", "openHowTo" },
	{ "Abilities", "AbilityPanelController" },
	{ "Loadouts", "LoadoutController" },
}
print(string.format("WEIGHT menu instances=%d", whole()))
for _, row in rows do
	if not X.only or string.find("," .. X.only .. ",", "," .. row[1] .. ",", 1, true) then
		local page = Registry.find(row[2])
		local before, start = whole(), clock()
		page[row[3] or "open"](page, row[4])
		run(0.4)
		local first, cpu = whole() - before, clock() - start
		run(4)
		local stood = whole() - before
		start = clock()
		run(1)
		local still = clock() - start
		for _, list in lists(playerGui) do
			for _ = 1, 12 do
				local most = list.AbsoluteCanvasSize - list.AbsoluteWindowSize
				local at = list.CanvasPosition
				list.CanvasPosition = Vector2.new(
					math.min(at.X + list.AbsoluteWindowSize.X * 0.8, math.max(most.X, 0)),
					math.min(at.Y + list.AbsoluteWindowSize.Y * 0.8, math.max(most.Y, 0))
				)
				run(0.1)
			end
		end
		run(0.5)
		print(
			string.format(
				"WEIGHT %-20s first=%5d stood=%5d used=%5d open=%.2fs a second of it=%.2fs",
				row[1],
				first,
				stood,
				whole() - before,
				cpu,
				still
			)
		)
		if X.parts and row[1] == "Season" then
			local sums = {}
			for _, each in B.gui():GetDescendants() do
				local at, names = each, {}
				while at and at ~= B.gui() do
					table.insert(names, 1, at.Name)
					at = at.Parent
				end
				for depth = 1, math.min(#names, tonumber(X.parts) or 4) do
					local key = table.concat(names, ".", 1, depth)
					sums[key] = (sums[key] or 0) + 1
				end
			end
			local keys = {}
			for key, n in sums do
				if n > 60 then
					table.insert(keys, key)
				end
			end
			table.sort(keys)
			for _, key in keys do
				print(string.format("   %5d %s", sums[key], key))
			end
		end
		-- Beside the others: the shop is about 950, and THE STREET was 8,000 to 9,600 once all its lamps had been seen.
		local most = if row[1] == "Season" then 5000 else 2500
		expect(
			whole() - before <= most,
			`{row[1]} is made of {whole() - before} things, and {most} is plenty`
		)
		page:close()
		run(1)
	end
end
expect(whole() > 0, "counted")
