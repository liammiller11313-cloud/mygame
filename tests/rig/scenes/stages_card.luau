--[[
	stages_card — a part of the round on the card of its first wave: every part's name stands whole on the tape, also
	the longest one on the smallest phone, the waves between have the line they always had, the last wave its lockup,
	and nobody's payload can break it. Then the break's caption, at its longest, inside the glass.
]]

menu()
round({ wave = 3 })
local GameModeConfig = require(moduleAt("shared/Config/GameModeConfig"))
local ClassicConfig = require(moduleAt("shared/Config/ClassicConfig"))
local W = game:GetService("Workspace")

local function subtitle(): any
	for _, screen in playerGui:GetChildren() do
		if screen:IsA("ScreenGui") and screen.Enabled then
			for _, each in words(screen) do
				if each.object.Name == "Subtitle" then
					return each
				end
			end
		end
	end
	return nil
end

local function wave(index: number, stage: any)
	local row = GameModeConfig.getWave(index)
	W:SetAttribute(Attributes.Game.WaveIndex, index)
	hear("WaveChanged", {
		index = index,
		name = row.name,
		announcement = row.announcement,
		isBreather = false,
		endsAt = W:GetServerTimeNow() + 50,
		stage = stage,
	})
	run(1.6)
end

for index = 1, 14 do
	local part = ClassicConfig.Stages.List[ClassicConfig.stageOf(index)]
	local begins = part.from == index
	wave(index, if begins then part.name else nil)
	local line = subtitle()
	local wanted = if begins
		then string.format("%s · WAVE %d OF 15", part.name, index)
		else string.upper(
			string.format("WAVE %d OF 15 — %s", index, GameModeConfig.getWave(index).name)
		)
	expect(
		line ~= nil and line.object.Text == wanted,
		"wave %d: %s",
		index,
		tostring(line and line.object.Text)
	)
	if line then
		local x, _, w = absolute(line.object)
		expect(x >= 0 and x + w <= DEVICE.w, "wave %d: the line is %.0f to %.0f", index, x, x + w)
		expect(line.object.TextFits ~= false, "wave %d: the line fits", index)
	end
	if index == 1 or index == 4 or index == 13 then
		SHOT("wave" .. index)
	end
	run(3)
end
wave(5, 42)
local odd = subtitle()
expect(odd and string.find(odd.object.Text, "^WAVE 5 OF 15 — ") ~= nil, "a part that is no name is none")
run(3)
wave(15, "FINAL STAND")
SHOT("last")
run(4)

-- What is said in the break, the longest there is.
W:SetAttribute(Attributes.Game.WavePhase, "Breather")
W:SetAttribute(Attributes.Game.WaveEndsAt, W:GetServerTimeNow() + 9)
for _, text in
	{
		"Final stretch is over. +30 XP. This is the last one. Hold on.",
		"Wave 9 down. It will be quiet first. Do not trust it. 12 seconds.",
		"That's it. We held. It's getting light.",
	}
do
	hear("Subtitle", { speaker = "", text = text, duration = 3.2 })
	run(1.2)
	local found
	for _, screen in playerGui:GetChildren() do
		if screen:IsA("ScreenGui") and screen.Enabled then
			for _, each in words(screen) do
				if string.find(each.object.Text, string.sub(text, 1, 12), 1, true) then
					found = each
				end
			end
		end
	end
	expect(found ~= nil, "it is written: %s", text)
	if found then
		expect(found.object.TextFits ~= false, "and whole: %s", text)
	end
	SHOT("said" .. string.sub(text, 1, 5))
	run(3)
end
