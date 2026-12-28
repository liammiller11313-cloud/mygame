--[[
	att_wire_nobody — the round is over and the server has taken the body away: the results are up, and the card of
	who is watched does not stand behind their words.
]]
menu()
round({ wave = 15, mode = "Classic" })
local card = playerGui.FL_Spectate
hear("RoundEnded", {
	outcome = "Victory",
	waveReached = 15,
	elapsed = 900,
	extracted = {},
	extraction = false,
	halfTime = false,
	scores = { [me.Name] = { kills = 175, headshots = 70, revives = 0, damageTaken = 80, alive = true } },
	dawn = true,
})
run(4)
expect(not card.Enabled, "with the body still there: no card")
me:SetAttribute(Attributes.Player.State, "Spectating")
me.Character:Destroy()
me.Character = nil
run(4)
SHOT("results")
expect(not card.Enabled, "and none behind the results once it is gone")
