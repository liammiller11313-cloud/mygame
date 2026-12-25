--!nonstrict
--[[
	Lines: what is said in the film in this round, once for everybody who needs it: the
	captions, the voices and the mouths.

		Lines.of(place, wayOut)  -- IntroConfig.Lines in their order, each with what it is here

	Each has its text with the map's name in it, or the Backrooms' own in place of the ones about
	a street, and besides:

	  recording   the sound id of a person saying it (AudioConfig.IntroVoice), or nil
	  reel        { id, from, to }: its part of the one recording of all the lines, or nil. A line
	              that has both is said by its own, and out of this one where that does not load
	  plain       where there is that one recording, the same line as it is without it: what
	              Intro/Voice makes of the line again if the recording does not load
	  breath      as in IntroConfig, but only where both lines are speech: two recordings are two
	  room        where the microphone is. In the Backrooms' film Dana stands in a house
	  same        as in IntroConfig, but not where it has a recording or a part of its own
	  paced       the text with room in it for its stops, which last as long as several letters.
	              By this a mouth, and a take of two lines, know how far a voice has got
	  spoken      the same for all that the voice is given, where the line is broken off (`whole`)

	── THE ONE RECORDING ───────────────────────────────────────────────────────
	Whoever owns the place uploads one file with every line in it, and drops the sound into
	ReplicatedStorage > Assets under its name, "News Voices". A folder in there will do, or beside
	it, and so will the file's own name, which is what an upload is called if nobody renames it.
	Where each line is in it stands in Shared/Config/IntroReel, and an id written there is the
	recording as well.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AudioConfig = require(Shared.Config.AudioConfig)
local IntroConfig = require(Shared.Config.IntroConfig)
local IntroReel = require(Shared.Config.IntroReel)

local WAY_OUT = "WayOut" -- behind a line's id, for the recording of what it is there

local Lines = {}

-- The number by itself is what Studio's Copy ID gives, and is taken as well.
local function soundId(id: any): string?
	if typeof(id) ~= "string" and typeof(id) ~= "number" then
		return nil
	end
	local digits = string.match(tostring(id), "^%s*(%d+)%s*$")
	if digits then
		return "rbxassetid://" .. digits
	end
	return if string.find(tostring(id), "%S") then tostring(id) else nil
end

local function recordingOf(key: string): string?
	return soundId((AudioConfig.IntroVoice :: any)[key])
end

-- ── the one recording ───────────────────────────────────────────────────────

-- (An upload may bring the folder it is listed in, or the ending of its file: "Audio/FilmVoices-1.ogg".)
local function folded(name: string): string
	name = string.gsub(string.lower(name), "^audio/", "")
	name = string.gsub(name, "%.ogg$", "")
	return (string.gsub(name, "[^%w]", ""))
end

local NAMES = { [folded(IntroReel.name)] = true, [folded(IntroReel.file)] = true }
-- Where a Sound and an AudioPlayer keep what they play.
local HELD = { "SoundId", "Asset", "AudioContent" }

local function heldBy(sound: Instance): string?
	for _, name in HELD do
		local ok, value = pcall(function()
			local held = (sound :: any)[name]
			return if typeof(held) == "string" then held else held.Uri
		end)
		local id = if ok then soundId(value) else nil
		if id then
			return id
		end
	end
	return nil
end

local function among(parent: Instance): string?
	for _, child in parent:GetChildren() do
		if (child:IsA("Sound") or child:IsA("AudioPlayer")) and NAMES[folded(child.Name)] then
			local id = heldBy(child)
			if id then
				return id
			end
		end
	end
	return nil
end

local function reelId(): string?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local found = if assets then among(assets) else nil
	for _, child in if assets and not found then assets:GetChildren() else {} do
		found = found or (if child:IsA("Folder") then among(child) else nil)
	end
	return found or among(ReplicatedStorage) or soundId(IntroReel.id)
end

--[[ Its part of the recording, and whether that is said without the map's name. ]]
local function partOf(id: string, line: any, there: string?, place: any): (any, boolean)
	local parts: any = IntroReel.lines
	local named = if there
		then parts[line.id .. WAY_OUT]
		elseif line.recorded then parts[line.id .. " " .. place.said]
		else parts[line.id]
	local part = named or (if line.recorded then parts[line.id] else nil)
	if typeof(part) ~= "table" or not (part[1] and part[2] and part[1] >= 0 and part[2] > part[1]) then
		return nil, false
	end
	return { id = id, from = part[1], to = part[2] }, named == nil
end

-- ── what is said ────────────────────────────────────────────────────────────

local function paced(text: string): string
	text = string.gsub(text, "%.%.%.", "......")
	return (string.gsub(text, "([%.%?!,]) ", "%1    "))
end

function Lines.of(place: any, wayOut: boolean): { any }
	local said, byId = {}, {}
	local reel = reelId()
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
		local before = byId[line.breath]
		if own.recording or not before or before.recording then
			own.breath = nil
		end
		own.paced = paced(own.text)
		own.spoken = if own.whole then paced(own.whole) else own.paced
		own.seconds = own.to - own.at
		if own.recording then
			own.same = nil
		end
		if wayOut and line.room == "Street" then
			own.room = "House"
		end
		if reel then
			own.plain = table.clone(own)
			local part, nameless = partOf(reel, line, there, place)
			if part and own.recording then
				-- (Its caption is without the name, and so is what may have to stand in for it.)
				own.reel = if line.recorded then partOf(reel, line, nil, { said = "" }) else part
			elseif part then
				own.reel = part
				own.same = nil
				own.text = if nameless then line.recorded else own.text
				-- It ends where the film breaks it off: what is said in it is the caption, and nothing after it.
				own.paced = paced(own.text)
				own.spoken = own.paced
			end
			if own.reel or (before and before.reel) then
				own.breath = nil
			end
		end
		byId[line.id] = own
		table.insert(said, own)
	end
	return said
end

return Lines
