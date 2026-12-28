--[[
	killer_campaign: the tip while you wait in Campaign, where the job and its towers stand on the same side of a phone
	as the tip. It is clear of all of it, or it is not there.
]]

menu()
round({ wave = 3, mates = 3, mode = "Campaign" })
run(3)

local card = playerGui.FL_Lesson:FindFirstChild("Tip", true)
local shown = 0
for _, killer in { "Tank", "Charger", "Witch" } do
	hear("KillFeed", { killer = killer, victim = me.Name, weaponId = "", headshot = false })
	me:SetAttribute(PA.Deaths, 1)
	me:SetAttribute(PA.State, "Dead")
	me.Character:FindFirstChildOfClass("Humanoid").Health = 0
	run(4.5)
	for look = 1, 4 do
		if playerGui.FL_Lesson.Enabled and card.BackgroundTransparency < 0.5 then
			shown += 1
			expect(not string.find(card.Why.Text, "Classic:"), "nothing about Classic: %s", card.Why.Text)
			local x, y, w, h = absolute(card)
			for _, screen in playerGui:GetChildren() do
				if screen:IsA("ScreenGui") and screen.Enabled and screen.Name ~= "FL_Lesson" then
					for _, list in { words(screen), buttons(screen) } do
						for _, each in list do
							local ox, oy, ow, oh = absolute(each.object)
							local wide = math.min(x + w, ox + ow) - math.max(x, ox)
							local high = math.min(y + h, oy + oh) - math.max(y, oy)
							if ow < DEVICE.w * 0.9 or oh < DEVICE.h * 0.5 then
								expect(not (wide > 1 and high > 1), "%s: on %s", killer, pathOf(each.object))
							end
						end
					end
				end
			end
		end
		if look == 1 then
			SHOT(killer)
		end
		run(5)
	end
	me.Character:FindFirstChildOfClass("Humanoid").Health = 100
	me:SetAttribute(PA.State, "Healthy")
	run(1.5)
end
print("tips seen: " .. shown)
