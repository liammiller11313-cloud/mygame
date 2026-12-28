--[[
	first_round — the notice about what somebody starts with, over the HUD of a round that begins, with both things in
	their slots; and the award of a first match after it.
]]

local PA, GA =
	require(moduleAt("shared/Net/Attributes")).Player, require(moduleAt("shared/Net/Attributes")).Game
local function said(text: string): any
	for _, screen in playerGui:GetChildren() do
		if screen:IsA("ScreenGui") then
			for _, each in words(screen) do
				if string.find(each.object.Text, text, 1, true) then
					return each
				end
			end
		end
	end
	return nil
end
round({ wave = 1 })
run(2)
hear("Notice", { text = "A MEDKIT AND PILLS TO START WITH", tone = "Good" })
run(0.8)
local notice = said("TO START WITH")
expect(notice ~= nil, "the notice is up")
if notice then
	expect(not (notice.set and notice.set.cut), "and whole")
	checkGlass(notice.object:FindFirstAncestorWhichIsA("ScreenGui"), "notice")
end
SHOT("notice")

workspace:SetAttribute(GA.WavePhase, "Over")
workspace:SetAttribute(GA.RoundState, "TeamWipe")
hear(
	"RoundPayout",
	{ kills = 214, bonus = 1015, waves = 4, victory = false, total = 1229, balance = 3729, first = 750 }
)
hear("RoundEnded", {
	outcome = "TeamWipe",
	waveReached = 4,
	elapsed = 262,
	scores = {
		[me.Name] = {
			state = "Dead",
			alive = false,
			incaps = 1,
			kills = 31,
			headshots = 6,
			revives = 1,
			damage = 3100,
		},
	},
})
hear("ProgressionAwarded", {
	kind = "Round",
	xp = 593,
	scrip = 11,
	levels = 1,
	level = 2,
	quests = {},
	weekly = {},
	bonuses = { { id = "firstmatch", xp = 150 } },
})
local seen
for _ = 1, 40 do
	run(0.5)
	seen = said("FIRST MATCH") or said("1ST MATCH")
	if seen then
		break
	end
end
expect(seen, "the award names the first match")
if seen then
	run(0.8)
	SHOT("award")
	for _, over in spills(seen.object:FindFirstAncestorWhichIsA("ScreenGui")) do
		fail(
			"award: '%s' takes %.0f x %.0f and has %.0f x %.0f",
			over.text,
			over.wide,
			over.high,
			over.room,
			over.tall
		)
	end
end
