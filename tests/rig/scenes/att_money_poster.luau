--[[
	att_money_poster — a round that was over before its first wave pays nobody and sends no payout. Its poster says
	nothing about money, and not what the round before it paid, for whoever went from the one into the other.
]]

menu()
round({ wave = 5, mates = 1 })
local W = game:GetService("Workspace")
local GA = Attributes.Game
local gui = playerGui.FL_MainMenu or playerGui:FindFirstChild("Results", true)

local function over(waves: number, paid: number?)
	W:SetAttribute(GA.RoundState, "TeamWipe")
	if paid then
		hear(
			"RoundPayout",
			{ kills = 0, bonus = paid, waves = waves, victory = false, total = paid, balance = 9000 }
		)
	end
	hear("RoundEnded", {
		outcome = "TeamWipe",
		waveReached = waves,
		elapsed = 100,
		scores = {
			[me.Name] = {
				state = "Dead",
				alive = false,
				incaps = 1,
				kills = 3,
				headshots = 1,
				revives = 0,
				saves = 0,
			},
		},
	})
	run(6)
end
local function money(): string?
	for _, each in words(gui) do
		if string.find(each.object.Text, "$", 1, true) then
			return each.object.Text
		end
	end
	return nil
end

over(5, 1234)
expect(string.find(money() or "", "1,234", 1, true) ~= nil, "the first poster says %s", tostring(money()))
W:SetAttribute(GA.WaveIndex, 0)
W:SetAttribute(GA.RoundState, "Starting")
run(2)
over(0)
expect(money() == nil, "a round that paid nothing says %s", tostring(money()))
SHOT("nothing")
