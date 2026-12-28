--[[
	sheets_vote — the map vote with somebody's mission sheets known: a card says how many stamps its map has, where that
	fits, and says nothing of them where it does not, or in a copy of the project with SheetConfig.Enabled = false.
]]

menu()
local Config = require(moduleAt("shared/Config/SheetConfig"))
hear("ProgressionSynced", {
	xp = 0,
	level = 3,
	into = 0,
	cost = 100,
	scrip = 100,
	quests = {},
	weekly = {},
	sheets = { Zombieville = { Out = true, Clean = true, Held = true } },
})
run(0.5)
votes(20)
run(2.5)
local screen = playerGui.FL_MapVote
local lines = 0
for _, word in words(screen) do
	if string.find(word.text, "STAMPS", 1, true) then
		lines += 1
		print(word.text)
		expect(string.find(word.text, "%d OF 8 STAMPS") ~= nil, "it is the whole line: %s", word.text)
	end
end
print("lines", lines)
expect(Config.Enabled or lines == 0, "nothing with the sheets off")
expect(not Config.Enabled or DEVICE.w < 1900 or lines == 4, "every card of a large screen has one: %d", lines)
SHOT("sheets_vote")
for _, each in spills(screen) do
	-- (Of this line only: the rest of the board has the scene "vote".)
	if string.find(tostring(each.text), "STAMPS", 1, true) then
		expect(false, "%s runs over its box", each.text)
	end
end
checkGlass(screen, "vote")
