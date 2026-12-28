--[[
	award_look — pictures of the card that says what a round was worth, with a season on. case=<n> for one of them.
]]
local K = loadchunk(readfile(CFG.here .. "/award_kit.luau"), "=award_kit")()
local Menu = menu()
K.season(690)
workspace:SetAttribute(K.GA.CurrentMap, "Zombieville")
workspace:SetAttribute(K.GA.RoundState, "InProgress")
me:SetAttribute(PA.State, "Healthy")
Menu:close()
run(0.5)
local CASES = {
	{
		outcome = "Victory",
		levels = 1,
		level = 24,
		orders = { "a", "b" },
		watts = 157,
		before = 655,
		stamps = { "Clean" },
		bonuses = { { id = "firstwin", xp = 500 }, { id = "friend", xp = 100 } },
	},
	{ outcome = "TeamWipe", wave = 5, watts = 60, before = 0 },
	{
		outcome = "Victory",
		mode = "Campaign",
		watts = 207,
		before = 600,
		stamps = { "Out", "Alone" },
		levels = 1,
		level = 24,
		mates = { "NightOwl_77", "Dana_R", "Wick" },
		campaign = {
			towersLit = 3,
			towersTotal = 3,
			wave = 17,
			escaped = { me.Name, "NightOwl_77", "Dana_R", "Wick" },
		},
	},
}
for index, case in CASES do
	if CFG.extra.case and tonumber(CFG.extra.case) ~= index then
		continue
	end
	K.finish(case)
	for _ = 1, 100 do
		if K.card().Visible then
			break
		end
		run(0.1)
	end
	run(1)
	SHOT("counts" .. index)
	run(1.6)
	SHOT("done" .. index)
	run(6)
	K.again(Menu)
end
