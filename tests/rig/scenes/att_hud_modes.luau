--[[
	att_hud_modes — Campaign, VERSUS on both sides and EVERY MAN: none of what Classic alone has is on the screen there,
	even with boards in the pocket and a job left over from the round before, and each mode has its own.
]]

local eyes = loadchunk(readfile(CFG.here .. "/att_hud_eyes.luau"), "=eyes")()
menu()
guns()
round({ wave = 3, mode = CFG.extra.mode })
local W = game:GetService("Workspace")
local GA = Attributes.Game
local root = me.Character.HumanoidRootPart
eyes.look(root.Position + V(0, 1.5, 0), root.Position + V(0, 1.5, -80))
eyes.hold(2)

local NOT = {
	Campaign = { "NAIL", "NO BOARDS", "ESCALATION", "OUTBREAK ·", "LAST LIGHT" },
	Versus = { "NAIL", "NO BOARDS", "ESCALATION", "OUTBREAK ·", "LAST LIGHT" },
	EveryMan = { "NAIL", "NO BOARDS", "ESCALATION", "OUTBREAK ·", "LAST LIGHT" },
}
for _, mode in { "Campaign", "Versus", "EveryMan" } do
	W:SetAttribute(GA.Mode, mode)
	W:SetAttribute(GA.Stage, 2)
	me:SetAttribute(PA.Boards, 3)
	me:SetAttribute(PA.VersusRole, if mode == "Versus" then "Survivor" else nil)
	eyes.hold(2)
	expect(not playerGui.FL_BoardsHud.Enabled, "%s: the count of boards", mode)
	-- The server takes them away before another mode begins, and names a part of the night only in Classic.
	me:SetAttribute(PA.Boards, 0)
	eyes.hold(8)
	W:SetAttribute(GA.WaveIndex, 5)
	hear("WaveChanged", {
		index = 5,
		name = "HEAVY",
		announcement = "TANK INBOUND",
		isBreather = false,
		endsAt = eyes.now() + 50,
	})
	for index = 1, 8 do
		eyes.hold(0.7)
		if index % 2 == 0 then
			eyes.shot(mode .. index)
		end
		for _, word in NOT[mode] do
			local found = eyes.find(word)
			expect(
				found == nil,
				"%s: %s says '%s'",
				mode,
				found and found.screen or "",
				found and found.text or ""
			)
		end
		expect(not playerGui.FL_BoardsHud.Enabled, "%s: the count of boards", mode)
	end
	if CFG.extra.list then
		eyes.list(mode)
	end
end

-- As a zombie: the picker, then a body, and what a survivor gets told is not for them.
W:SetAttribute(GA.Mode, "Versus")
me:SetAttribute(PA.VersusRole, "Infected")
me:SetAttribute(PA.State, "Spectating")
hear("VersusTeamChanged", { player = me, team = "Infected", side = "B" })
hear("InfectedSpawnOptions", {
	kinds = { "Hunter", "Jockey", "Charger", "Tank" },
	respawnAt = eyes.now() + 4,
	teammates = { { name = "Moth", kind = "Hunter" } },
})
eyes.hold(2)
expect(eyes.find("MATERIALIZING IN") ~= nil, "the picker counts down in American English")
eyes.shot("zombie_picker")
eyes.wave(5)
hear("BadgeEarned", { ids = { "Lifeline" }, before = false })
eyes.hold(1.5)
eyes.shot("zombie_wave")
expect(eyes.find("NAIL") == nil and not playerGui.FL_BoardsHud.Enabled, "a zombie carries boards")
eyes.hold(8)
eyes.shot("zombie_after")
