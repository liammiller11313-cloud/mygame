--[[
	fix_cleared — the card of a won wave worth over a thousand dollars to one person, with nobody down: the line is as
	long as it gets then, and has to stand on the glass, clear of the keys, the health bars and the level's card, and on an
	iPhone not begin under that card, at the far left.
]]
local W = game:GetService("Workspace")
local screen = require(moduleAt("client/UI/TouchLayout"))

menu()
round({ wave = 1, mates = 3 })
local xpOnIt = true
for _, case in { { 96, 310 }, { 148, 1480 }, { 148, 12480 }, { 999, 99999 } } do
	local kills, earned = case[1], case[2]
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
	local function stats(count: number)
		local book = {}
		for _, each in game:GetService("Players"):GetPlayers() do
			book[each.Name] = { kills = count, headshots = 2, revives = 0, downs = 0, damageTaken = 0 }
		end
		hear("StatsUpdated", book)
	end
	stats(0)
	wave(false)
	stats(0)
	run(8)
	wave(true)
	stats(kills)
	run(0.1)
	require(moduleAt("client/UI/WaveFx")).noteEarned(earned)
	run(1.7)
	SHOT("cleared_" .. earned)
	-- Every word of the line, and everything else that is written or stands beside it.
	local line, rest = {}, {}
	for _, gui in playerGui:GetChildren() do
		if gui:IsA("ScreenGui") and gui.Enabled then
			for _, word in words(gui) do
				local label = word.object
				local x, y, w, h = absolute(label)
				local wide = math.min(label.TextBounds.X, w)
				x += (w - wide) / 2
				local mine = string.find(word.text, "KILLS$")
					or word.text == "NO ONE DOWN"
					or (gui.Name == "FL_Wave" or label.Parent.Name == "Cleared")
						and (string.find(word.text, "^%+%$") or string.find(word.text, "XP$"))
				if mine then
					table.insert(line, { word.text, x, y, x + wide, y + h })
				elseif
					label.Parent.Name == "Melee"
					or label.Parent.Name == "Reload"
					or word.text == "TESTER"
				then
					local bx, by, bw, bh = absolute(label.Parent)
					table.insert(rest, { word.text, bx, by, bx + bw, by + bh })
				end
			end
		end
	end
	expect(#line >= 3, "%d: the line is there (%d words of it)", earned, #line)
	local first = math.huge
	xpOnIt = false
	for i, a in line do
		first = math.min(first, a[2])
		xpOnIt = xpOnIt or string.find(a[1], "XP$") ~= nil
		expect(
			a[2] >= 10 and a[4] <= DEVICE.w - 10,
			"%d: %s is on the glass (%.0f to %.0f of %.0f)",
			earned,
			a[1],
			a[2],
			a[4],
			DEVICE.w
		)
		for j, b in line do
			expect(i == j or a[4] <= b[2] + 1 or b[4] <= a[2] + 1, "%d: %s lies on %s", earned, a[1], b[1])
		end
		for _, b in rest do
			local meets = a[4] > b[2] and a[2] < b[4] and a[5] > b[3] and a[3] < b[5]
			expect(not meets, "%d: %s runs into %s", earned, a[1], b[1])
		end
	end
	-- The level's card ends at 220 on an iPhone; the smallest phone has no room to be that far in.
	if screen.now().short and DEVICE.w > 800 and earned >= 1000 and earned < 90000 then
		expect(first > 220, "%d: the line begins under the level's card (%.0f)", earned, first)
	end
	if DEVICE.w > 1000 or (earned == 310 and DEVICE.w > DEVICE.h) then
		expect(xpOnIt, "%d: the XP is on it", earned)
	end
	run(6)
end
