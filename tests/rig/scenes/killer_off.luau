--[[
	killer_off: with every switch of this off, the game is what it was: YOU ARE DEAD for every killer, no tip while
	you wait or under HOLD ON, and no line about a best. Run it on a copy of the tree with these set to false:
	UITheme.Death.NameKiller, UITheme.Reveal.Best, TipConfig.Waiting.Enabled, TipConfig.Waiting.HoldOn.
]]

local Theme = require(moduleAt("shared/Config/UITheme"))
local Waiting = require(moduleAt("shared/Config/TipConfig")).Waiting
expect(
	not (Theme.Death.NameKiller or Theme.Reveal.Best or Waiting.Enabled or Waiting.HoldOn),
	"every switch is off in this tree"
)

menu()
round({ wave = 6, mates = 3 })

local panel = playerGui.FL_Overlay:FindFirstChild("Status", true)
for _, killer in { "Tank", "Common", me.Name } do
	hear("KillFeed", { killer = killer, victim = me.Name, weaponId = "", headshot = false })
	run(0.1)
	me:SetAttribute(PA.Deaths, 1)
	me:SetAttribute(PA.State, "Dead")
	me.Character:FindFirstChildOfClass("Humanoid").Health = 0
	run(0.3)
	expect(panel.Visible and panel.Title.Text == "YOU ARE DEAD", "%s: %s", killer, panel.Title.Text)
	for _ = 1, 30 do
		run(0.5)
		expect(not playerGui.FL_Lesson.Enabled, "no tip while you wait")
	end
	me.Character:FindFirstChildOfClass("Humanoid").Health = 100
	me:SetAttribute(PA.State, "Healthy")
	run(1)
end

local Workspace = game:GetService("Workspace")
for _, best in { 6, 11 } do
	Workspace:SetAttribute(Attributes.Game.RoundState, "InProgress")
	hear("RoundStateChanged", { state = "InProgress", payload = {} })
	hear(
		"ProgressionSynced",
		{ xp = 1, level = 2, into = 1, cost = 9, lifetime = { rounds = 9, bestWave = best } }
	)
	run(0.5)
	Workspace:SetAttribute(Attributes.Game.RoundState, "TeamWipe")
	local mine = { kills = 87, revives = 1, headshots = 4, damageTaken = 220, alive = false, state = "Dead" }
	hear("RoundEnded", {
		outcome = "TeamWipe",
		waveReached = 9,
		elapsed = 640,
		scores = { [me.Name] = mine, NightOwl_77 = mine },
		extracted = {},
		extraction = false,
	})
	run(6)
	local gui = playerGui:FindFirstChild("Results", true):FindFirstAncestorWhichIsA("ScreenGui")
	for _, each in words(gui) do
		expect(
			not string.find(each.object.Text, "BEST%s+WAVE") and not string.find(each.object.Text, "NEW BEST"),
			"no best: %s",
			each.object.Text
		)
	end
	SHOT("best " .. best)
end
