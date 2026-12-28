--[[
	att_wire_versus — two things a tape of a whole VERSUS match showed, in the order the server sends them.
	The gate before wave 1 goes up a moment before a player is told that they are the infected: REQUISITIONS
	opened and lay over PICK YOUR INFECTED. And between the halves the lobby's clock counts on, past the half's
	own beginning: the chip said UNTIL IT STARTS 49 beside SECOND HALF IN 25.
]]
local GA = Attributes.Game
local Workspace = game:GetService("Workspace")

local function up(name: string): boolean
	local gui = playerGui:FindFirstChild(name)
	return gui ~= nil and gui.Enabled
end

menu()
round({ wave = 1, mode = "Versus", mates = 3, phase = "Prep" })
Workspace:SetAttribute(GA.ReadyHold, false)
run(1)
-- What the gate asks for the first time is another page's; this looks at the second time.
Workspace:SetAttribute(GA.ReadyHold, true)
run(0.2)
me:SetAttribute(PA.VersusRole, "Infected")
hear("VersusTeamChanged", { player = me, team = "Infected", side = "B" })
me:SetAttribute(PA.State, "Spectating")
hear("InfectedSpawnOptions", {
	kinds = { "Hunter", "Jockey", "Charger", "Tank" },
	respawnAt = Workspace:GetServerTimeNow() + 4,
	teammates = { { name = "Moth", kind = "Hunter" } },
})
run(1.5)
SHOT("gate_infected")
expect(up("FL_InfectedPicker"), "the infected has the picker")
expect(not up("FL_Requisitions"), "and no shop over it")

-- The half ends: the poster, and the lobby's clock with twenty seconds more than the pause.
Workspace:SetAttribute(GA.ReadyHold, false)
Workspace:SetAttribute(GA.WavePhase, "Over")
hear("RoundEnded", {
	outcome = "TeamWipe",
	waveReached = 2,
	elapsed = 72,
	extracted = {},
	extraction = false,
	halfTime = true,
	scores = {},
})
Workspace:SetAttribute(GA.RoundState, "TeamWipe")
hear("LobbyStateChanged", {
	awaitingChoice = false,
	canStart = true,
	countdown = 50,
	endsAt = Workspace:GetServerTimeNow() + 50,
	inProgress = false,
	joinable = true,
	maxPlayers = 8,
	mode = "Versus",
	pickedBy = "",
	players = 4,
	starring = {},
	waveIndex = 0,
})
run(7)
SHOT("half_time")
expect(not up("FL_LobbyClock"), "between the halves there is one clock, the half's own")

-- The second half: a survivor now, and the shop is theirs.
me:SetAttribute(PA.VersusRole, "Survivor")
Workspace:SetAttribute(GA.RoundState, "InProgress")
Workspace:SetAttribute(GA.WavePhase, "Prep")
me:SetAttribute(PA.State, "Healthy")
hear("RoundStateChanged", { state = "InProgress" })
run(0.3)
Workspace:SetAttribute(GA.ReadyHold, true)
run(1.5)
SHOT("gate_survivor")
expect(up("FL_Requisitions"), "a survivor has the shop at the gate")
