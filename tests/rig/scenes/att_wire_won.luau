--[[
	att_wire_won — a round of Classic that is won, as the server says it: the results, and with them the lobby's clock,
	which runs for the vote and the next round from that moment on. The chip with it must not lie on the results' words.
]]
local GA = Attributes.Game
local Workspace = game:GetService("Workspace")

menu()
round({ wave = 15, mode = "Classic", mates = 3 })
local scores = {}
for _, each in game:GetService("Players"):GetPlayers() do
	scores[each.Name] =
		{ kills = 40, headshots = 9, revives = 1, damageTaken = 120, alive = true, state = "Healthy" }
end
local function clock()
	hear("LobbyStateChanged", {
		awaitingChoice = false,
		canStart = true,
		countdown = 50,
		endsAt = Workspace:GetServerTimeNow() + 50,
		inProgress = false,
		joinable = true,
		maxPlayers = 8,
		mode = "Classic",
		pickedBy = "Moth",
		players = 4,
		starring = {},
		waveIndex = 15,
	})
end
for _, way in { "HELD THE LINE", "EXTRACTED", "SURVIVED" } do
	Workspace:SetAttribute(GA.WavePhase, "Over")
	Workspace:SetAttribute(GA.RoundState, "Victory")
	hear("RoundEnded", {
		outcome = "Victory",
		waveReached = 15,
		elapsed = 900,
		extracted = if way == "EXTRACTED" then { me.Name } else {},
		extraction = way ~= "SURVIVED",
		halfTime = false,
		scores = scores,
		dawn = true,
	})
	clock()
	run(8)
	SHOT(string.gsub(way, " ", "_"))
	local chip = playerGui.FL_LobbyClock
	local frame = chip:FindFirstChild("Chip", true)
	print(way, "the clock is", if chip.Enabled then "up" else "away")
	local at, size = frame.AbsolutePosition, frame.AbsoluteSize
	for _, word in if chip.Enabled then words(playerGui.FL_MainMenu) else {} do
		local label = word.object
		local wide, x = label.TextBounds.X, label.AbsolutePosition.X
		local room = label.AbsoluteSize.X
		if label.TextXAlignment == Enum.TextXAlignment.Right then
			x += room - wide
		elseif label.TextXAlignment == Enum.TextXAlignment.Center then
			x += (room - wide) / 2
		end
		local y, tall = label.AbsolutePosition.Y, label.AbsoluteSize.Y
		if x + wide > at.X and x < at.X + size.X and y + tall > at.Y and y < at.Y + size.Y then
			expect(false, '%s: the clock lies on "%s"', way, word.text)
		end
	end
end
