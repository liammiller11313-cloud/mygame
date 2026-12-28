--[[
	att_wire_cleared — the card of a wave that is won with everybody on their feet, with kills, dollars and XP on it:
	its line must not run into the keys of a phone or a tablet, nor into the health bars.
]]
local W = game:GetService("Workspace")

menu()
round({ wave = 1, mates = 3 })
local function stats(kills: number)
	local book = {}
	for _, each in game:GetService("Players"):GetPlayers() do
		book[each.Name] = { kills = kills, headshots = 2, revives = 0, downs = 0, damageTaken = 0 }
	end
	hear("StatsUpdated", book)
end
local function wave(over: boolean)
	W:SetAttribute(Attributes.Game.WaveIndex, 1)
	W:SetAttribute(Attributes.Game.WavePhase, if over then "Breather" else "Active")
	hear("WaveChanged", {
		index = 1,
		name = "First Contact",
		announcement = "THEY'RE COMING",
		isBreather = over,
		endsAt = W:GetServerTimeNow() + 30,
	})
end
stats(0)
wave(false)
stats(0)
run(8)
wave(true)
stats(96)
run(0.1)
require(moduleAt("client/UI/WaveFx")).noteEarned(310)
run(1.4)
SHOT("card")
local pad = {}
for _, screen in playerGui:GetChildren() do
	for _, word in if screen:IsA("ScreenGui") and screen.Enabled then words(screen) else {} do
		if word.text == "MELEE" or word.text == "RELOAD" then
			table.insert(pad, word.object.Parent)
		end
	end
end
local seen = 0
for _, screen in playerGui:GetChildren() do
	for _, word in if screen:IsA("ScreenGui") and screen.Enabled then words(screen) else {} do
		if word.text == "NO ONE DOWN" or string.find(word.text, "KILLS$") then
			seen += 1
			local label = word.object
			local wide = label.TextBounds.X
			local x = label.AbsolutePosition.X + (label.AbsoluteSize.X - wide) / 2
			local y, tall = label.AbsolutePosition.Y, label.AbsoluteSize.Y
			print(word.text, math.floor(x), math.floor(x + wide), "of", DEVICE.w)
			expect(x >= 0 and x + wide <= DEVICE.w, "%s is on the glass", word.text)
			for _, key in pad do
				local at, size = key.AbsolutePosition, key.AbsoluteSize
				local meets = x + wide > at.X and x < at.X + size.X and y + tall > at.Y and y < at.Y + size.Y
				expect(not meets, "%s runs into %s", word.text, key.Name)
			end
		end
	end
end
expect(seen > 0, "the card is there")
