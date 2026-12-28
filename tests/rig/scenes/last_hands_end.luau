--[[
	last_hands_end — the music when a round is over (MusicController), for who came through, who did not, and the
	infected of a VERSUS half, whichever of the two arrives first: what the round is now, or the results. And after it.
]]

menu()
local Music = Registry.find("MusicController")
local W = game:GetService("Workspace")
local GA = Attributes.Game
round({ wave = 1 })
run(1)

for _, case in
	{
		{ "a survivor who came through", "Victory", nil, "Victory" },
		{ "a survivor who did not", "TeamWipe", nil, "Defeat" },
		{ "an infected whose victims came through", "Victory", true, "Defeat" },
		{ "an infected who had them all", "TeamWipe", true, "Victory" },
	}
do
	for _, resultsFirst in { false, true } do
		W:SetAttribute(GA.RoundState, "InProgress")
		run(1)
		local before = Music:getCue()
		expect(before ~= "Victory" and before ~= "Defeat", "%s: %s in the round before it", case[1], before)
		local function results()
			hear("RoundEnded", {
				outcome = case[2],
				scores = { [me.Name] = { kills = 3, infected = case[3] }, Somebody = { kills = 1 } },
			})
		end
		if resultsFirst then
			results()
			W:SetAttribute(GA.RoundState, case[2])
		else
			W:SetAttribute(GA.RoundState, case[2])
			results()
		end
		run(1)
		expect(
			Music:getCue() == case[4],
			"%s (results first: %s): %s",
			case[1],
			tostring(resultsFirst),
			Music:getCue()
		)
	end
end
W:SetAttribute(GA.RoundState, "Lobby")
run(1)
local after = Music:getCue()
expect(after ~= "Victory" and after ~= "Defeat", "in the lobby after it: %s", after)
