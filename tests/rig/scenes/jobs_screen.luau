--[[
	jobs_screen — what the radio's job looks like on a screen (UI/JobGuide, Signpost, EventController): the sign over the
	circle from far off, over the shoulder, in the circle and gone with the job, before the next clue's; the count under
	the clock with its last ten seconds, and what it is beside a boss's bar and the notice when it is done.
]]

menu()
round({ wave = 3 })

local W = game:GetService("Workspace")
local GA = Attributes.Game
local tags = game:GetService("CollectionService")
local root = me.Character.HumanoidRootPart
local eye = root.Position + V(0, 1.5, 0)

W:SetAttribute(GA.Mode, "Classic")
W:SetAttribute(GA.WavePhase, "Active")

local function texts(name: string): string
	local gui, all = playerGui:FindFirstChild(name), {}
	if gui and gui.Enabled then
		for _, each in words(gui) do
			table.insert(all, tostring(each.object.Text))
		end
	end
	return table.concat(all, " | ")
end
-- Nobody puts the camera back here as Roblox's own script does, and what the game lays on it every frame would add up.
local view = W.CurrentCamera.CFrame
local function facing(at: any)
	view = CFrame.lookAt(eye, at)
end
local function hold(seconds: number)
	for _ = 1, math.ceil(seconds * 10) do
		W.CurrentCamera.CFrame = view
		run(0.1)
	end
end

local goal = P.part("Goal", V(12, 6, 12), CFrame.new(root.Position + V(0, 0, -80)), W)
goal.Transparency = 1
goal.CanQuery = false
tags:AddTag(goal, Attributes.JobGoalTag)
facing(goal.Position)
hold(0.4)
expect(not string.find(texts("FL_Signpost"), "SIGNAL"), "no sign without a job: %s", texts("FL_Signpost"))

W:SetAttribute(GA.JobName, "SIGNAL")
W:SetAttribute(GA.JobNoun, "SECONDS")
W:SetAttribute(GA.JobTarget, 20)
W:SetAttribute(GA.JobCount, 0)
W:SetAttribute(GA.JobEndsAt, W:GetServerTimeNow() + 88)
W:SetAttribute(GA.JobId, "Signal")
hear("Subtitle", {
	speaker = "RADIO",
	text = "We can barely hear you. Stand at the antenna until the signal is through.",
	duration = 5,
})
hold(1)
print("sign: " .. texts("FL_Signpost"))
print("counter: " .. texts("FL_Event"))
expect(string.find(texts("FL_Signpost"), "SIGNAL") ~= nil, "the sign says SIGNAL: %s", texts("FL_Signpost"))
expect(string.find(texts("FL_Signpost"), "80m") ~= nil, "and how far: %s", texts("FL_Signpost"))
expect(string.find(texts("FL_Event"), "0 / 20 SECONDS") ~= nil, "the counter: %s", texts("FL_Event"))
checkGlass(playerGui.FL_Signpost, "sign")
checkGlass(playerGui.FL_Event, "counter")
SHOT("far")

-- Behind them.
facing(eye + V(0, 0, 80))
hold(0.6)
expect(string.find(texts("FL_Signpost"), "SIGNAL") ~= nil, "behind them it is beside the crosshair")
checkGlass(playerGui.FL_Signpost, "sign behind")
SHOT("behind")

-- In the circle there is nothing to point at.
facing(eye + V(0, 0, -80))
goal.CFrame = CFrame.new(root.Position + V(2, 0, 2))
W:SetAttribute(GA.JobCount, 5)
hold(0.6)
expect(
	playerGui.FL_Signpost.Enabled == false or texts("FL_Signpost") == "",
	"in the circle: %s",
	texts("FL_Signpost")
)

-- The end of it, with a boss's bar on the screen and somebody saying something.
goal.CFrame = CFrame.new(root.Position + V(20, 0, -50))
W:SetAttribute(GA.JobCount, 19)
W:SetAttribute(GA.JobEndsAt, W:GetServerTimeNow() + 8)
hold(1)
expect(
	string.find(texts("FL_Event"), "19 / 20") ~= nil,
	"the last seconds are up everywhere: %s",
	texts("FL_Event")
)
SHOT("last")
tags:RemoveTag(goal, Attributes.JobGoalTag)
W:SetAttribute(GA.JobCount, 20)
hear("Notice", { text = "SIGNAL DONE · +$60 · +75 XP", tone = "Good" })
hold(0.8)
expect(string.find(texts("FL_Event"), "DONE") ~= nil, "DONE: %s", texts("FL_Event"))
expect(not string.find(texts("FL_Signpost"), "SIGNAL"), "no sign any more: %s", texts("FL_Signpost"))
for _, screen in playerGui:GetChildren() do
	if screen:IsA("ScreenGui") and screen.Enabled then
		for _, each in spills(screen) do
			local text = tostring(each.object and each.object.Text or "")
			expect(not string.find(text, "SIGNAL"), "%s runs over its box", text)
		end
	end
end
SHOT("done")
W:SetAttribute(GA.JobId, "")
hold(1.2)
expect(not string.find(texts("FL_Event"), "SECONDS"), "and then nothing: %s", texts("FL_Event"))

-- The two others say what they are.
for _, one in { { "Nest", "NEST", "INFECTED", 6 }, { "Power", "POWER", "GENERATOR", 1 } } do
	tags:AddTag(goal, Attributes.JobGoalTag)
	W:SetAttribute(GA.JobName, one[2])
	W:SetAttribute(GA.JobNoun, one[3])
	W:SetAttribute(GA.JobTarget, one[4])
	W:SetAttribute(GA.JobCount, 0)
	W:SetAttribute(GA.JobEndsAt, W:GetServerTimeNow() + 90)
	W:SetAttribute(GA.JobId, one[1])
	hold(0.8)
	expect(
		string.find(texts("FL_Signpost"), one[2]) ~= nil,
		"the sign says %s: %s",
		one[2],
		texts("FL_Signpost")
	)
	SHOT(string.lower(one[1]))
	W:SetAttribute(GA.JobId, "")
	tags:RemoveTag(goal, Attributes.JobGoalTag)
	hold(0.8)
end
