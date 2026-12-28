--[[
	power_words — THE POWER as it reads on a screen: the prompt over the generator that is down, the ring while it is
	being pulled, and the counter at the top with its pulls. All of it has to fit on a phone.
]]

menu()
round({ wave = 3 })

local W = game:GetService("Workspace")
local GA = Attributes.Game
local POWER = require(game.ReplicatedStorage.Shared.Config.ClassicConfig).Jobs.Power
local prompt = Registry.find("PromptController")
W.CurrentCamera.CFrame = CFrame.new(me.Character.HumanoidRootPart.Position + V(0, 1.5, 0))

local station =
	P.part("Generator Station", V(5.2, 3.4, 3.2), W.CurrentCamera.CFrame * CFrame.new(0, -0.6, -5), W)
game:GetService("CollectionService"):AddTag(station, Attributes.JobStationTag)
run(0.6)
expect(prompt:getTarget() == nil, "nothing to do at it while it runs")

station:SetAttribute(Attributes.Work.Verb, "PULL")
station:SetAttribute(Attributes.Work.Subject, "THE GENERATOR CORD")
station:SetAttribute(Attributes.Work.Note, "TWO PEOPLE ARE FASTER")
W:SetAttribute(GA.WavePhase, "Active")
W:SetAttribute(GA.JobName, "POWER")
W:SetAttribute(GA.JobNoun, "PULLS")
W:SetAttribute(GA.JobCount, 0)
W:SetAttribute(GA.JobTarget, POWER.Seconds)
W:SetAttribute(GA.JobEndsAt, W:GetServerTimeNow() + 90)
W:SetAttribute(GA.JobId, "Power")
run(0.8)
expect(prompt:getTarget() == station, "it is the target")
local all = {}
for _, screen in playerGui:GetChildren() do
	if screen:IsA("ScreenGui") and screen.Enabled then
		for _, each in words(screen) do
			table.insert(all, tostring(each.object.Text))
		end
	end
end
local said = table.concat(all, " | ")
print("on the screen: " .. said)
expect(string.find(said, "THE GENERATOR CORD") ~= nil, "it names what to pull")
expect(string.find(said, "TWO PEOPLE ARE FASTER") ~= nil, "and says that two are faster")
expect(not DEVICE.touch or string.find(said, "| PULL |") ~= nil, "and the button says PULL")
SHOT("down")

W:SetAttribute(GA.JobCount, 3)
me:SetAttribute(Attributes.Player.ReviveProgress, 0.4)
run(0.6)
SHOT("pulled")
