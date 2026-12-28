--[[
	vote — the map vote opens over the menu, a card is pressed, the server hears it, the tally moves, and the winner
	is shown and gone again.
]]

menu()
local Vote = Registry.find("MapVoteController")
local ids = votes(20)
run(2.5)
expect(Vote:isOpen(), "the vote is open")
local screen = playerGui.FL_MapVote
expect(screen.Enabled, "its screen is up")
SHOT("open")
checkGlass(screen, "vote")
checkFingers(screen, "vote")

-- A card is the button that a map's name stands on.
local Maps = require(moduleAt("shared/Config/MapConfig"))
local function cardOf(id: string)
	local name = Maps.get(id).displayName
	for _, word in words(screen) do
		if word.text == name then
			local x, y = (word.rect[1] + word.rect[3]) / 2, (word.rect[2] + word.rect[4]) / 2
			for _, each in buttons(screen) do
				local r = each.rect
				if x >= r[1] and x <= r[3] and y >= r[2] and y <= r[4] then
					return each.object
				end
			end
		end
	end
	return nil
end
for _, id in ids do
	expect(cardOf(id) ~= nil, "%s has a card", id)
end
local pick = ids[2]
local card = cardOf(pick)
if card then
	local before = #sent
	tap(card)
	run(0.5)
	local told
	for i = before + 1, #sent do
		if sent[i].name == "CastMapVote" then
			told = sent[i].args[1]
		end
	end
	expect(told == pick, "the server hears %s (it heard %s)", pick, tostring(told))
end
hear("MapVoteUpdated", { tally = { [pick] = 1 }, voters = 1, endsAt = workspace:GetServerTimeNow() + 10 })
run(1)
SHOT("voted")
hear("MapVoteResult", { winner = pick, tally = { [pick] = 1 } })
run(1.2)
SHOT("winner")
local said = false
for _, each in words(screen) do
	if string.find(each.text, Maps.get(pick).displayName, 1, true) then
		said = true
	end
end
expect(said, "the winner is named")
run(8)
expect(not Vote:isOpen(), "and the vote is gone")
expect(Registry.find("MainMenuController"):isOpen(), "the menu is there")
