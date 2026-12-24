--!nonstrict
--[[
	Lines: what is said in the film in this round, once for everybody who needs it: the
	captions, the voices and the mouths.

		Lines.of(place, wayOut)  -- IntroConfig.Lines in their order, each with what it is here

	Each has its text with the map's name in it, or the Backrooms' own in place of the ones about
	a street, and besides:

	  recording   the sound id of a person saying it (AudioConfig.IntroVoice), or nil
	  breath      as in IntroConfig, but only where both lines are speech: two recordings are two
	  room        where the microphone is. In the Backrooms' film Dana stands in a house
	  same        as in IntroConfig, but not where it has a recording of its own
	  paced       the text with room in it for its stops, which last as long as several letters.
	              By this a mouth, and a take of two lines, know how far a voice has got
	  spoken      the same for all that the voice is given, where the line is broken off (`whole`)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AudioConfig = require(Shared.Config.AudioConfig)
local IntroConfig = require(Shared.Config.IntroConfig)

local WAY_OUT = "WayOut" -- behind a line's id, for the recording of what it is there

local Lines = {}

-- The number by itself is what Studio's Copy ID gives, and is taken as well.
local function recordingOf(key: string): string?
	local id = (AudioConfig.IntroVoice :: any)[key]
	if typeof(id) ~= "string" and typeof(id) ~= "number" then
		return nil
	end
	local digits = string.match(tostring(id), "^%s*(%d+)%s*$")
	if digits then
		return "rbxassetid://" .. digits
	end
	return if string.find(tostring(id), "%S") then tostring(id) else nil
end

local function paced(text: string): string
	text = string.gsub(text, "%.%.%.", "......")
	return (string.gsub(text, "([%.%?!,]) ", "%1    "))
end

function Lines.of(place: any, wayOut: boolean): { any }
	local said, byId = {}, {}
	for _, line in IntroConfig.Lines do
		local own: any = table.clone(line)
		for name, value in (if wayOut then (IntroConfig.WayOutHow :: any)[line.id] else nil) or {} do
			own[name] = value
		end
		local there = if wayOut then (IntroConfig.WayOutLines :: any)[line.id] else nil
		-- One recording is right for both where it names no place.
		own.recording = recordingOf(if there and not line.recorded then line.id .. WAY_OUT else line.id)
		local text = if own.recording and line.recorded then line.recorded else there or line.text
		own.text = string.gsub(text, "%%s", function()
			return place.said
		end)
		own.paced = paced(own.text)
		own.spoken = if own.whole then paced(own.whole) else own.paced
		own.seconds = own.to - own.at
		if own.recording then
			own.same = nil
		end
		if wayOut and line.room == "Street" then
			own.room = "House"
		end
		local before = byId[line.breath]
		if own.recording or not before or before.recording then
			own.breath = nil
		end
		byId[line.id] = own
		table.insert(said, own)
	end
	return said
end

return Lines
