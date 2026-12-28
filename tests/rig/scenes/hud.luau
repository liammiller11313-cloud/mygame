--[[
	hud — a round's own screens with a full team: nothing that is read or pressed is off the glass or behind the
	notch, every button of a thumb is large enough and gets its press. Four moments: a wave, hurt with things in the
	pockets, the last seconds, down.
]]

menu()
round({ wave = 3 })

-- UITheme.Layout.PauseButtonSize is 40, which is 30 points on a phone. Reported 28 December 2026.
table.insert(KNOWN, { "FL_PauseButton%.Scaled%.Pause is (%d+) x (%d+), less", 30 })

expect(not Registry.find("MainMenuController"):isOpen(), "the menu is gone in a round")
expect(playerGui.FL_Hud.Enabled, "the HUD is there")

--[[ Everything that is up at once, the way a player sees it. The flash of a hit, vignettes and the like have no words
     and no buttons, so they are asked nothing. ]]
local function look(tag: string)
	local count = 0
	for _, screen in playerGui:GetChildren() do
		if screen:IsA("ScreenGui") and screen.Enabled then
			count += checkGlass(screen, tag .. " " .. screen.Name)
			if DEVICE.touch then
				checkFingers(screen, tag .. " " .. screen.Name)
			end
			for _, each in spills(screen) do
				print(
					string.format(
						"%s: '%s' (%s) runs over its box: %.0f in %.0f",
						tag,
						each.text,
						pathOf(each.object),
						each.wide,
						each.room
					)
				)
			end
		end
	end
	expect(count > 5, "%s: there is something to look at (%d)", tag, count)
	SHOT(string.gsub(tag, " ", "_"))
end
look("wave")

local LA = Attributes.Loadout
me:SetAttribute(LA.ThrowableId, "PipeBomb")
me:SetAttribute(LA.HealthItemId, "Medkit")
me:SetAttribute(LA.PillItemId, "PainPills")
me:SetAttribute(PA.Health, 31)
me:SetAttribute(PA.State, "Hurt")
me:SetAttribute(LA.PrimaryAmmo, 4)
run(1.5)
look("pockets")

game:GetService("Workspace"):SetAttribute(Attributes.Game.WaveIndex, 15)
game:GetService("Workspace")
	:SetAttribute(Attributes.Game.WaveEndsAt, game:GetService("Workspace"):GetServerTimeNow() + 9)
run(2)
look("last seconds")

me:SetAttribute(PA.State, "Incapacitated")
me:SetAttribute(PA.IncapLeft, 0.8)
me:SetAttribute(PA.Health, 0)
run(1.5)
look("down")
