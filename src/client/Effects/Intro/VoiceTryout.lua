--!nonstrict
--[[
	VoiceTryout: whose voice should be on the TV in the Campaign's film?

	Studio only. While the game plays, from the server's command bar:

	  workspace:SetAttribute("FL_DebugTest", "Voices")

	The newsreader's line is said by five of Roblox's voices, Dana's by four and Wally's
	advert by three, one after another, through the film's own small TV speaker and acted as in
	the film. The number of the voice stands in big letters on the screen and in the Output.
	Voices:Newsreader, Voices:Dana or Voices:Advert plays one of the three rows. The same again
	while it runs stops it.

	The three that sound most like people, a different one for each, go into IntroConfig.Voices:

	  IntroConfig.Voices = { Newsreader = "3", Dana = "4", Advert = "6" }

	Roblox makes seven lines a minute for somebody who plays alone, so one comes every nine
	seconds or a little more. If one does not come, wait a minute and set the switch again: a
	film that has just been on has used up the same minute.

	It changes nothing. A line that has a recording (AudioConfig.IntroVoice) is tried here as
	speech all the same.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local IntroConfig = require(Shared.Config.IntroConfig)

local TAG = "[VoiceTryout]"
local GUI_NAME = "FL_VoiceTryout"
local APART = 9 -- seconds between two requests
local WAIT = 8 -- seconds, at most, for one to come
-- Who, the line that begins what they say in one breath, and whose voices.
local ROWS = {
	{ "Newsreader", "news", { 3, 5, 11, 1, 7 } },
	{ "Dana", "sick", { 4, 6, 2, 8 } },
	{ "Advert", "advert", { 6, 11, 5 } },
}
local NAMES = {
	"British man",
	"British woman",
	"American man",
	"American woman",
	"American man, the second",
	"American woman, the second",
	"Australian man",
	"Australian woman",
	"robot",
	"robot, the second",
	"the narrator",
}

local VoiceTryout = {}

local gui: ScreenGui? = nil
local asked = -math.huge

local function show(playerGui: Instance): (ScreenGui, TextLabel)
	local screen = Instance.new("ScreenGui")
	screen.Name = GUI_NAME
	screen.DisplayOrder = 1000
	screen.IgnoreGuiInset = true
	screen.ResetOnSpawn = false
	local label = Instance.new("TextLabel")
	label.AnchorPoint = Vector2.new(0.5, 0)
	label.Position = UDim2.fromScale(0.5, 0.12)
	label.Size = UDim2.fromScale(0.7, 0.24)
	label.BackgroundColor3 = Color3.fromRGB(12, 12, 14)
	label.BackgroundTransparency = 0.25
	label.BorderSizePixel = 0
	label.Font = Enum.Font.GothamBold
	label.TextColor3 = Color3.fromRGB(255, 226, 150)
	label.TextScaled = true
	label.Text = ""
	label.Parent = screen
	screen.Parent = playerGui
	return screen, label
end

--[[ The lines of one breath that begins with `id`, in another voice, and as speech whatever there is. ]]
local function linesOf(id: string, number: number): { any }
	local taken = {}
	for _, line in require(script.Parent.Lines).of(IntroConfig.Places.Zombieville, false) do
		if line.id == id or (line.id == "inside" and id == "news") then
			line = line.plain or line
			line.voice, line.recording = tostring(number), nil
			-- The link to Dana breaks up at three times of the film. Only the voice is wanted here, so it is said at
			-- times that the film does not have.
			line.at, line.to = line.at + 100, line.to + 100
			line.breath = if line.id == id then nil else id
			table.insert(taken, line)
		end
	end
	return taken
end

--[[ One voice says it once, on the film's own clock from the line's own time. Whether it came. ]]
local function try(screen: ScreenGui, label: TextLabel, who: string, id: string, number: number): boolean
	local function there(): boolean
		return gui == screen and screen.Parent ~= nil
	end
	while os.clock() - asked < APART do
		if not there() then
			return false
		end
		task.wait(0.1)
	end
	asked = os.clock()
	local lines = linesOf(id, number)
	label.Text = string.format("%s %d", string.upper(who), number)
	print(TAG, string.format("%s, voice %d: %s", who, number, NAMES[number] or "?"))
	local voice = require(script.Parent.Voice).prepare(lines)
	local ok, came = pcall(function()
		local began = os.clock()
		while there() and not voice:ready() and os.clock() - began < WAIT do
			task.wait(0.1)
		end
		local t, came = lines[1].at, false
		voice:say(id)
		while there() and t < lines[#lines].to do
			local dt = RunService.Heartbeat:Wait()
			t += dt
			voice:step(t, dt)
			-- (It answers as soon as a voice is told to play. One that has got somewhere has been heard.)
			local said = voice:where()
			came = came or (said ~= nil and said.u > 0)
			if not came and t > lines[1].at + 1 then
				break
			end
		end
		return came
	end)
	voice:destroy()
	if not ok then
		warn(TAG, string.format("voice %d: %s", number, tostring(came)))
	end
	return ok and came == true
end

--[[ `only`: "Newsreader", "Dana" or "Advert", however it is written, for one of them, or nothing for all. ]]
function VoiceTryout.run(only: string?)
	if gui then
		gui:Destroy()
		gui = nil
		print(TAG, "stopped")
		return
	end
	local player = Players.LocalPlayer
	local playerGui = player and player:FindFirstChildOfClass("PlayerGui")
	if not playerGui then
		return
	end
	local wanted = string.lower(only or "")
	local screen, label = show(playerGui)
	gui = screen
	task.spawn(function()
		local missing = {}
		for _, row in ROWS do
			if wanted ~= "" and wanted ~= string.lower(row[1]) then
				continue
			end
			for _, number in row[3] do
				local came = try(screen, label, row[1], row[2], number)
				if gui ~= screen or not screen.Parent then
					return
				end
				if not came then
					table.insert(missing, tostring(number))
					print(TAG, string.format("voice %d did not come", number))
				end
			end
		end
		gui = nil
		screen:Destroy()
		print(TAG, "that was all of them. Which newsreader, which Dana, and which for the advert?")
		if #missing > 0 then
			print(
				TAG,
				"these did not come: " .. table.concat(missing, ", ") .. ". Wait a minute and set it again"
			)
		end
	end)
end

return VoiceTryout
