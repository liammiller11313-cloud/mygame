--!nonstrict
--[[
	Voice: the lines of the intro said out loud, by Roblox's own speech.

		local voice = Voice.prepare({ { id = "news", text = "...", voice = "3", seconds = 3.5 }, ... })
		voice:ready()     -- every line has either come or been given up
		voice:say("news") -- now, if it has come; otherwise nothing at all
		voice:hush()      -- in the middle of a word
		voice:destroy()

	── IT MAY ALWAYS BE MISSING ────────────────────────────────────────────────
	Every line is on the screen as words, so the film is whole without a sound of this. Speech
	is made by a request that takes its time, may be refused, may be filtered, and is not
	promised in Studio or for something a client made. So nothing here yields to whoever calls
	it, nothing throws, and a line that has not come by the moment it is due is not said late:
	it is not said.

	── HOW IT IS HEARD ─────────────────────────────────────────────────────────
	One AudioTextToSpeech for each line, all wired into the same three pieces and out:

		lines -> no low notes -> no high notes -> loudness -> this player's own ears

	which makes a small TV speaker out of a clean voice. These instances know nothing of
	SoundGroups, so the loudness follows FL_Master, where MASTER and SOUND EFFECTS already are
	(Audio/Buses), and turns with it while the film runs.

	── HOW FAST ────────────────────────────────────────────────────────────────
	A caption is up for as long as the script says, and the voice should not still be speaking
	over the next one. A line is asked for at the speed its length suggests; if it comes back
	too long all the same, it is asked for once more, faster, and never past FASTEST, where a
	voice begins to sound like a joke. One still speaking when its time is over is cut off.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AudioConfig = require(Shared.Config.AudioConfig)

local GAP = 0.3 -- between two requests: a client may make four in a second
local FASTEST = 1.25
local PACE = 14.5 -- letters in a second, as these voices speak at speed 1
local LONGEST = 300 -- characters, by Roblox's rule
local LOUD = 1.7 -- against the game's own effects, which are mixed low
local LOWEST, HIGHEST = 320, 3600 -- Hz, what a small speaker gives

local Voice = {}
Voice.__index = Voice

-- Sets what this version of the engine has, and leaves the rest.
local function give(instance: Instance, values: { [string]: any })
	for name, value in values do
		pcall(function()
			(instance :: any)[name] = value
		end)
	end
end

local function wire(from: Instance, to: Instance, parent: Instance)
	local made = Instance.new("Wire")
	made.SourceInstance = from
	made.TargetInstance = to
	made.Parent = parent
end

local function newLine(self, line: any): any
	local text = string.sub(tostring(line.text or ""), 1, LONGEST)
	local seconds = math.max(tonumber(line.seconds) or 3, 0.3)
	local speech: any = Instance.new("AudioTextToSpeech")
	speech.Name = tostring(line.id)
	give(speech, {
		Text = text,
		VoiceId = tostring(line.voice or "1"),
		Speed = math.clamp(#text / PACE / seconds, 1, FASTEST),
		Volume = 1,
	})
	speech.Parent = self._folder
	wire(speech, self._first, self._folder)
	return { speech = speech, seconds = seconds, state = "Waiting" }
end

--[[ Asks for one line and waits for it, on a thread of its own. ]]
local function fetch(speech: any): boolean
	local ok, status = pcall(function()
		return speech:LoadAsync()
	end)
	return ok and (status == nil or status == Enum.AssetFetchStatus.Success)
end

local function load(self, entry: any)
	if not fetch(entry.speech) then
		entry.state = "Lost"
		return
	end
	if self._gone then
		return
	end
	-- It has come and can be said, whatever is still made better about it.
	entry.state = "Ready"
	local ok, long, speed = pcall(function()
		return entry.speech.TimeLength, entry.speech.Speed
	end)
	if not ok or type(long) ~= "number" or long <= entry.seconds or speed >= FASTEST or self._now then
		return
	end
	-- Speed is part of what is asked for, so it is asked for again.
	entry.state = "Waiting"
	give(entry.speech, { Speed = math.clamp(speed * long / entry.seconds, 1, FASTEST) })
	task.wait(GAP)
	if self._gone then
		return
	end
	entry.state = if fetch(entry.speech) then "Ready" else "Lost"
end

--[[ Builds the chain and begins to ask for the lines, in the order they come in. Comes back at once, whatever happens. ]]
function Voice.prepare(lines: { any })
	local self = setmetatable({ _lines = {}, _now = nil, _said = 0, _gone = false }, Voice)
	local built = pcall(function()
		local folder = Instance.new("Folder")
		folder.Name = "FL_IntroVoice"
		self._folder = folder

		local low, high = Instance.new("AudioFilter"), Instance.new("AudioFilter")
		give(low, { FilterType = Enum.AudioFilterType.Highpass12dB, Frequency = LOWEST })
		give(high, { FilterType = Enum.AudioFilterType.Lowpass12dB, Frequency = HIGHEST })
		local fader = Instance.new("AudioFader")
		local ears = Instance.new("AudioDeviceOutput")
		for _, each in { low, high, fader, ears } do
			each.Parent = folder
		end
		wire(low, high, folder)
		wire(high, fader, folder)
		wire(fader, ears, folder)
		self._first = low

		local group = SoundService:FindFirstChild(AudioConfig.Groups.Effects)
		local function follow()
			local volume = if group and group:IsA("SoundGroup")
				then group.Volume
				else AudioConfig.Mix.MasterVolume
			fader.Volume = math.clamp(volume * LOUD, 0, 3)
		end
		follow()
		if group then
			self._follow = group:GetPropertyChangedSignal("Volume"):Connect(follow)
		end
		folder.Parent = SoundService
	end)
	if not built then
		self:destroy()
		return self
	end

	local order = {}
	for _, line in lines do
		local ok, entry = pcall(newLine, self, line)
		if ok then
			self._lines[line.id] = entry
			table.insert(order, entry)
		end
	end
	-- Each on its own thread: one that never answers must not keep the next from being asked for.
	for i, entry in order do
		task.delay((i - 1) * GAP, function()
			if self._gone then
				return
			end
			local ok = pcall(load, self, entry)
			if not ok then
				entry.state = "Lost"
			end
		end)
	end
	return self
end

--[[ Whether there is nothing more to wait for. ]]
function Voice:ready(): boolean
	for _, entry in self._lines do
		if entry.state == "Waiting" then
			return false
		end
	end
	return true
end

--[[ Says a line, and stops whatever was being said. `late` is for a screen that comes into the middle of it. ]]
function Voice:say(id: string, late: number?)
	self:hush()
	local entry = self._lines[id]
	if not entry or entry.state ~= "Ready" or self._gone then
		return
	end
	local from = math.max(late or 0, 0)
	local left = entry.seconds - from
	if left <= 0.1 then
		return
	end
	self._now = entry
	self._said += 1
	local said = self._said
	give(entry.speech, { TimePosition = from })
	pcall(function()
		entry.speech:Play()
	end)
	-- Off when its caption goes, wherever it has got to.
	task.delay(left, function()
		if self._said == said then
			self:hush()
		end
	end)
end

function Voice:hush()
	local entry = self._now
	self._now = nil
	if entry then
		pcall(function()
			entry.speech:Pause()
		end)
	end
end

function Voice:destroy()
	if self._gone then
		return
	end
	self:hush()
	self._gone = true
	if self._follow then
		self._follow:Disconnect()
		self._follow = nil
	end
	if self._folder then
		self._folder:Destroy()
	end
	table.clear(self._lines)
end

return Voice
