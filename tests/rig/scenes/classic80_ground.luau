--[[
	classic80_ground — what Classic's extras stand on, on a screen: the prompt of a thing one can work at
	(Attributes.Work), the one that only says what it waits for, the boards' own offer, and the counter at the top for
	what the radio asks for, which goes before the bonus and gives way to it again.
]]

menu()
round({ wave = 3 })

local W = game:GetService("Workspace")
local GA = Attributes.Game
local prompt = Registry.find("PromptController")

-- Through the player's own eyes, which is where a prompt is looked for from.
W.CurrentCamera.CFrame = CFrame.new(me.Character.HumanoidRootPart.Position + V(0, 1.5, 0))

local function put(name: string): any
	return P.part(name, V(3, 3, 1), W.CurrentCamera.CFrame * CFrame.new(0, 0, -4), W)
end
local function shown(): string
	local all = {}
	for _, screen in playerGui:GetChildren() do
		if screen:IsA("ScreenGui") and screen.Enabled and string.find(screen.Name, "Prompt") then
			for _, each in words(screen) do
				table.insert(all, tostring(each.object.Text))
			end
		end
	end
	return table.concat(all, " | ")
end

local plank = put("Planks")
plank:SetAttribute(Attributes.Work.Verb, "TAKE")
plank:SetAttribute(Attributes.Work.Subject, "THE PLANKS")
plank:SetAttribute(Attributes.Work.Note, "TWO OF THEM")
run(0.6)
print("prompt: " .. shown())
expect(prompt:getTarget() == plank, "the planks are the target")
expect(string.find(shown(), "THE PLANKS") ~= nil, "it says THE PLANKS: %s", shown())
SHOT("work")

plank:SetAttribute(Attributes.Work.Waits, true)
plank:SetAttribute(Attributes.Work.Subject, "THE NEXT BREAK")
run(0.6)
print("waits: " .. shown())
expect(prompt:getTarget() == nil, "nothing to press while it waits")
expect(string.find(shown(), "THE NEXT BREAK") ~= nil, "it says what it waits for: %s", shown())
plank:Destroy()
run(0.6)
expect(prompt:getTarget() == nil and not string.find(shown(), "BREAK"), "gone with the thing: %s", shown())

-- The boards' own offer, with the player's own body for a target.
local boards = Registry.find("BoardsController")
boards.offer = function()
	return { verb = "NAIL", subject = "BOARDS UP", note = "2 LEFT" }
end
run(0.6)
print("boards: " .. shown())
expect(prompt:getTarget() == me.Character, "one's own body is the target")
expect(string.find(shown(), "BOARDS UP") ~= nil, "it says BOARDS UP: %s", shown())
boards.offer = function()
	return nil
end
run(0.6)
expect(prompt:getTarget() == nil, "and nothing without an offer")

-- The counter.
local function counter(): string
	local all = {}
	for _, each in words(playerGui.FL_Event) do
		table.insert(all, tostring(each.object.Text))
	end
	return table.concat(all, " | ")
end
W:SetAttribute(GA.WavePhase, "Active")
W:SetAttribute(GA.JobName, "THE POWER")
W:SetAttribute(GA.JobNoun, "SECONDS")
W:SetAttribute(GA.JobCount, 4)
W:SetAttribute(GA.JobTarget, 20)
W:SetAttribute(GA.JobEndsAt, W:GetServerTimeNow() + 60)
W:SetAttribute(GA.JobId, "Power")
run(0.8)
print("job: " .. counter())
expect(string.find(counter(), "4 / 20 SECONDS") ~= nil, "it counts the job: %s", counter())
expect(string.find(counter(), "THE POWER") ~= nil or DEVICE.touch, "it names it: %s", counter())
SHOT("job")
W:SetAttribute(GA.JobCount, 20)
run(0.6)
expect(string.find(counter(), "DONE") ~= nil, "it says DONE: %s", counter())
W:SetAttribute(GA.EventGoal, "KILLS")
W:SetAttribute(GA.EventCount, 3)
W:SetAttribute(GA.EventTarget, 30)
W:SetAttribute(GA.EventEndsAt, W:GetServerTimeNow() + 60)
W:SetAttribute(GA.EventId, "BonusObjective")
run(0.6)
expect(string.find(counter(), "30 KILLS") == nil, "the job goes first: %s", counter())
W:SetAttribute(GA.JobId, "")
run(0.8)
print("bonus: " .. counter())
expect(string.find(counter(), "3 / 30 KILLS") ~= nil, "then the bonus: %s", counter())
expect(string.find(counter(), "BONUS") ~= nil or DEVICE.touch, "named BONUS again: %s", counter())
W:SetAttribute(GA.EventId, "")
run(1)
expect(string.find(counter(), "KILLS") == nil, "and nothing after it: %s", counter())
