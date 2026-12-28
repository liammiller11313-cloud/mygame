--[[
	last_screens_words — SETTINGS, EFFECT QUALITY: "How much blood, debris and particle the game draws" is not a sentence.
	What stands under a setting ends like one and says none of the builder's words.
]]
menu()
Registry.find("SettingsController"):open()
run(1)
local found, seen = false, 0
for _, label in playerGui:GetDescendants() do
	if label:IsA("TextLabel") and ui.shown(label) and string.find(label.Text, "the game draws", 1, true) then
		found = true
		expect(not string.find(label.Text, "particle", 1, true), "it says: %s", label.Text)
		expect(label.TextFits, "and it fits its line: %s", label.Text)
	end
	seen += 1
end
expect(found and seen > 50, "EFFECT QUALITY has its line")
SHOT("settings")
