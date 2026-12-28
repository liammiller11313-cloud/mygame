--[[
	last_screens_watch — a dead player who watches the others is told TAP THE ARROWS TO CHANGE, and there are two of them:
	NEXT where FIRE was and BACK where AIM was. AIM kept its sights and its own word. Up again it is AIM.
]]
if not DEVICE.touch then
	expect(true, "a screen for fingers only")
	return
end
menu()
round({ wave = 6, mates = 3 })

local function reads(word: string): boolean
	for _, label in playerGui.FL_Touch:GetDescendants() do
		if label:IsA("TextLabel") and label.Text == word and ui.shown(label) then
			return true
		end
	end
	return false
end

run(1)
expect(reads("AIM") and reads("FIRE") and not reads("BACK"), "alive: FIRE and AIM")
me:SetAttribute(PA.Deaths, 1)
me:SetAttribute(PA.Health, 0)
me:SetAttribute(PA.State, "Dead")
me.Character:FindFirstChildOfClass("Humanoid").Health = 0
run(6)
SHOT("watching")
expect(reads("NEXT") and not reads("FIRE"), "watching: NEXT")
expect(reads("BACK") and not reads("AIM"), "watching: BACK")
me.Character:FindFirstChildOfClass("Humanoid").Health = 100
me:SetAttribute(PA.Health, 100)
me:SetAttribute(PA.State, "Healthy")
run(1.5)
expect(reads("AIM") and reads("FIRE") and not reads("BACK"), "up again: FIRE and AIM")
