--[[
	fix_dead — a dead player is told when they are back, and told it once: by the death card while that is up, by the
	watch card from the moment it goes, and never by both.
]]
menu()
round({ wave = 6, mates = 3 })

local function told(): (number, string)
	local count, where = 0, ""
	for _, screen in playerGui:GetChildren() do
		if not (screen:IsA("ScreenGui") and screen.Enabled) then
			continue
		end
		for _, label in screen:GetDescendants() do
			if not label:IsA("TextLabel") or not string.find(label.Text, "NEXT BREATHER") then
				continue
			end
			local at, up = label, label.TextTransparency < 0.9
			while at ~= screen do
				up = up and (not at:IsA("GuiObject") or at.Visible)
				at = at.Parent
			end
			if up then
				count += 1
				where ..= screen.Name .. " "
			end
		end
	end
	return count, where
end

local function fall(deaths: number)
	me:SetAttribute(PA.Deaths, deaths)
	me:SetAttribute(PA.Health, 0)
	me:SetAttribute(PA.State, "Dead")
	me.Character:FindFirstChildOfClass("Humanoid").Health = 0
end

local function rise()
	me.Character:FindFirstChildOfClass("Humanoid").Health = 100
	me:SetAttribute(PA.Health, 100)
	me:SetAttribute(PA.State, "Healthy")
	run(1.2)
end

for deaths = 1, 2 do
	fall(deaths)
	run(0.5)
	local by = {}
	for step = 1, 24 do
		local count, where = told()
		expect(count == 1, "death %d, %.1f s: said %d times (%s)", deaths, step * 0.25, count, where)
		by[where] = true
		if step == 3 or step == 20 then
			SHOT(string.format("death%d_%d", deaths, step))
		end
		run(0.25)
	end
	expect(by["FL_Overlay "] and by["FL_Spectate "], "death %d: the one card says it, then the other", deaths)
	rise()
	expect(told() == 0, "up again: it is not said")
end
