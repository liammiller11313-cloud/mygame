--[[
	stages_results — the team's line under the table of a Classic round (UI/TeamLine): the sums of the rows above it and
	the radio's jobs, clear of PLAY AGAIN and of the award card, not on a phone, not alone, not in Versus, and with
	eight names only where there is still room. And a record that was beaten is named on the award card.
]]

local Reduced = CFG.extra.reduced == "1"
menu()
round({ wave = 15, mates = 3 })
local W = game:GetService("Workspace")
local GA = Attributes.Game
local gui = playerGui.FL_MainMenu or playerGui:FindFirstChild("Results", true)
local NAMES = { "NightOwl_77", "BrickLayer", "LampLighter_XL", "Moth", "Dana_R", "Wick", "Ember" }

local function over(others: number, extra: any, mode: string?)
	W:SetAttribute(GA.Mode, mode or "Classic")
	W:SetAttribute(GA.WavePhase, "Over")
	W:SetAttribute(GA.RoundEndsAt, 0)
	W:SetAttribute(GA.RoundState, "Victory")
	local scores = {
		[me.Name] = {
			state = "Healthy",
			alive = true,
			incaps = 0,
			kills = 212,
			headshots = 31,
			revives = 2,
			saves = 3,
		},
	}
	for index = 1, others do
		scores[NAMES[index]] =
			{ state = "Hurt", alive = true, incaps = 1, kills = 400, headshots = 9, revives = 1, saves = 1 }
	end
	local payload = { outcome = "Victory", waveReached = 15, elapsed = 900, scores = scores }
	for key, value in extra or {} do
		payload[key] = value
	end
	hear(
		"RoundPayout",
		{ kills = 1240, bonus = 2860, waves = 15, victory = true, total = 4100, balance = 16500 }
	)
	hear("RoundEnded", payload)
end
local function line(): any
	for _, each in words(gui) do
		if each.object.Name == "TeamLine" then
			return each
		end
	end
	return nil
end
-- How clear the poster is at its top: the morning behind it.
local function opened(): number
	local ground = gui:FindFirstChild("Results", true):FindFirstChild("Dawn")
	return ground.Transparency.Keypoints[1].Value
end
local function off(rect: any, tag: string)
	for _, each in buttons(gui) do
		local r = each.rect
		local wide = math.min(rect[3], r[3]) - math.max(rect[1], r[1])
		local high = math.min(rect[4], r[4]) - math.max(rect[2], r[2])
		expect(not (wide > 0 and high > 0), "%s: the line lies on %s", tag, each.object.Name)
	end
	for _, screen in playerGui:GetChildren() do
		if screen:IsA("ScreenGui") and screen.Enabled then
			for _, each in words(screen) do
				if each.object.Name ~= "TeamLine" then
					local r = each.rect
					local wide = math.min(rect[3], r[3]) - math.max(rect[1], r[1])
					local high = math.min(rect[4], r[4]) - math.max(rect[2], r[2])
					expect(not (wide > 1 and high > 1), "%s: the line lies on '%s'", tag, each.object.Text)
				end
			end
		end
	end
end
local roomy = Registry.find("MainMenuController") ~= nil and DEVICE.h >= 700 and DEVICE.w >= 1000

-- Four of them, two of three jobs, and with it a run that was beaten.
over(3, { jobs = { done = 2, asked = 3 }, dawn = true })
run(0.5)
expect(opened() == 0, "the poster opens closed (%.2f)", opened())
run(7)
expect(opened() > 0.35, "and lets the morning through (%.2f)", opened())
local shown = line()
print("line: " .. tostring(shown and shown.object.Text))
if roomy then
	expect(
		shown ~= nil and shown.object.Text == "THE TEAM: 1,412 KILLS · 6 SAVES · 2 OF 3 JOBS",
		"it says %s",
		tostring(shown and shown.object.Text)
	)
end
if shown then
	off(shown.rect, "four")
else
	expect(not roomy, "a screen with room has it")
end
SHOT("four")
run(6)
if shown then
	off(line().rect, "four, later")
end

-- Eight.
over(7, { jobs = { done = 0, asked = 1 } })
run(6)
shown = line()
if shown then
	off(shown.rect, "eight")
end
SHOT("eight")
expect(opened() == 0, "a poster without a morning is closed (%.2f)", opened())

-- Alone, in Versus, a broken payload.
over(0)
run(5)
expect(line() == nil, "nobody is a team alone")
over(3, nil, "Versus")
run(5)
expect(line() == nil, "Versus has two")
over(1, { jobs = { done = 9, asked = "x" } })
run(5)
shown = line()
if roomy then
	expect(
		shown and shown.object.Text == "THE TEAM: 612 KILLS · 4 SAVES",
		"%s",
		tostring(shown and shown.object.Text)
	)
end
if Reduced then
	expect(not roomy or shown ~= nil, "and with Reduce Motion as well")
end
