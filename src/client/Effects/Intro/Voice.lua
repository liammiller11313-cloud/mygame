--!nonstrict
--[[
	Voice: the lines of the intro said out loud, by a recording or by Roblox's own speech.

		local voice = Voice.prepare(Lines.of(place, wayOut))
		voice:ready()     -- every line has either come or been given up
		voice:say("news") -- now, if it has come; otherwise nothing at all
		voice:step(t, dt) -- every frame of the film: how it is said, and when it is cut
		voice:where()     -- who is speaking, which line, how far, how loud: for a mouth
		voice:hush()      -- in the middle of a word
		voice:destroy()

	── IT MAY ALWAYS BE MISSING ────────────────────────────────────────────────
	Every line is on the screen as words, so the film is whole without a sound of this. Speech
	is made by a request that takes its time, may be refused, may be filtered, and is not
	promised in Studio or for something a client made. So nothing here yields to whoever calls
	it, nothing throws, and a line that has not come by the moment it is due is not said late:
	it is not said.

	── ASKED FOR ONCE ──────────────────────────────────────────────────────────
	The whole game may ask for one line a minute and six more for each player in it. Somebody
	alone has seven, so the film takes six (MOST) and never asks for one again. What is said in
	one breath (IntroConfig, `breath`) is one request, a TAKE, and is said better for it: a voice
	carries on over a full stop, and two pieces laid end to end do not.
	So how fast a take is said is settled before it is asked for, by its letters and its stops.
	One that comes back too long all the same is hurried as it plays, by as much as nobody hears
	(HURRY), and what is still over goes with its caption.
	A line that is broken off is asked for to the end of its sentence (`whole`), so that there is
	something to break off, and one that is said again (`same`) is played again.
	A recording that does not load is the one other thing that is asked for: its line is speech
	then, as if there were none, and may take the seventh.

	── ALL OF THEM IN ONE RECORDING ────────────────────────────────────────────
	Where there is one (Intro/Lines, `reel`), each line is a part of it, and no more of it than that:
	what comes next in the file is another line, and often somebody else. Four things keep to the
	part, and none of them has to be right about all of it: the player's PlaybackRegion, its
	TimePosition before it is told to play and once more after, and `keepInside` in every frame.
	Whether the recording loads is found out by one player, before anything else is asked for. Until
	that is known no speech is: with the recording there is no need for it, and without it the film
	asks for all of it as if there had never been one, seconds before the first line.
	Such a line has been acted already, and cut to its time. Nothing here hurries or bends it.

	── HOW IT IS SAID ──────────────────────────────────────────────────────────
	A machine speaks every word from the same height and just as loud, and that is what one
	hears. So each line has a curve of its own (`act`), and over it goes a slow wander of about
	one part in a hundred, as in anybody's throat. Both are written every frame.

	── HOW IT IS HEARD ─────────────────────────────────────────────────────────
	A clean voice is a voice in a machine. All of it comes out of a small speaker in a TV, in a
	living room, and before that it was in a room or a street of its own. What speech has to hide
	in, narrow and rough (SET, HAND_MIC), would make a machine of a person, so a recording goes through
	a clearer set of the same (CLEAR, CLEAR_MIC). Both can be in one film:

		a line -> its room (ROOMS) -> the link, for Dana -> the TV -> its act -> loudness -> ears
		      \-> how loud it is, for the mouth

	Any piece that this engine does not have, or will not set as it should be, is left out and
	the ones beside it are joined.
	These instances know nothing of SoundGroups, so the loudness follows FL_Master, where MASTER
	and SOUND EFFECTS already are (Audio/Buses), and turns with it while the film runs.
]]

local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AudioConfig = require(Shared.Config.AudioConfig)
local IntroConfig = require(Shared.Config.IntroConfig)
local IntroReel = require(Shared.Config.IntroReel)

local GAP = 0.3 -- between two requests: a client may make four in a second
local MOST = 6 -- requests for one film
local SPARE = 7 -- and with those in place of a recording that does not load: all that somebody alone has in a minute
local PACE = 16.5 -- letters in a second at speed 1, with a stop counted as several of them (Lines, `paced`)
local AIM = 0.97 -- of a line's time is what it is asked to take.
local OVER = 0.07 -- and one that is broken off is in the middle of its caption's last word when its time is over
local FASTEST = 1.2 -- past it a voice begins to sound like a joke
local HURRY = 1.08
local DAWDLE = 0.92 -- the same the other way, for a line that would come to its end before it is broken off
local LONGEST = 300 -- characters, by Roblox's rule
local RECORDING_WAIT = 5 -- seconds for one to arrive. Then there is still time to ask for speech in its place
local LOUD = 1.6 -- against the game's own effects, which are mixed low
local LETS_GO = 0.12 -- the last of its time, in which a line that is not broken off fades
local ASTRAY = 0.15 -- seconds a part of the recording may be somewhere else in it, unheard, before it is given up
local STARTS = 0.3 -- a voice that has not begun by then is not going to
local LOST = 0.03 -- what is left of a voice while the link is gone
local STOOD = 0.3 -- seconds the film stood still, for a voice to be taken back to where it was

local FILTER = Enum.AudioFilterType

type Piece = { any }

--[[ The TV, and the room it stands in. A speaker the size of a hand gives nothing low and little high, rings in between
     and breaks up a little; the compressor is the station's, and keeps every word as near as the last. ]]
local SET: { Piece } = {
	{ "AudioFilter", { FilterType = FILTER.Highpass12dB, Frequency = 260 } },
	{ "AudioFilter", { FilterType = FILTER.Peak, Frequency = 2250, Q = 0.9, Gain = 4.5 } },
	{ "AudioDistortion", { Level = 0.09 } },
	{ "AudioCompressor", { Threshold = -22, Ratio = 2.5, Attack = 0.005, Release = 0.12, MakeupGain = 3 } },
	{ "AudioFilter", { FilterType = FILTER.Lowpass12dB, Frequency = 4200 } },
	{
		"AudioReverb",
		{ DecayTime = 0.45, EarlyDelayTime = 0.008, LateDelayTime = 0.015, WetLevel = -17, DryLevel = 0 },
	},
}
-- The same speaker in a better TV, for a recording: whoever is heard in that has nothing to hide.
local CLEAR: { Piece } = {
	{ "AudioFilter", { FilterType = FILTER.Highpass12dB, Frequency = 150 } },
	{ "AudioFilter", { FilterType = FILTER.Peak, Frequency = 2200, Q = 0.7, Gain = 2 } },
	{ "AudioDistortion", { Level = 0.02 } },
	{ "AudioCompressor", { Threshold = -22, Ratio = 2.5, Attack = 0.005, Release = 0.12, MakeupGain = 2 } },
	{ "AudioFilter", { FilterType = FILTER.Lowpass12dB, Frequency = 7500 } },
	{
		"AudioReverb",
		{ DecayTime = 0.45, EarlyDelayTime = 0.008, LateDelayTime = 0.015, WetLevel = -20, DryLevel = 0 },
	},
}
-- A microphone in a hand, held too close, by somebody who is out of breath.
local HAND_MIC: { Piece } = {
	{ "AudioFilter", { FilterType = FILTER.Highpass12dB, Frequency = 420 } },
	{ "AudioFilter", { FilterType = FILTER.Lowpass12dB, Frequency = 3000 } },
	{ "AudioDistortion", { Level = 0.13 } },
}
local CLEAR_MIC: { Piece } = {
	{ "AudioFilter", { FilterType = FILTER.Highpass12dB, Frequency = 230 } },
	{ "AudioFilter", { FilterType = FILTER.Lowpass12dB, Frequency = 5600 } },
	{ "AudioDistortion", { Level = 0.04 } },
}
type Rooms = { [string]: { live: boolean?, pieces: { Piece } } }
local ROOMS: Rooms = {
	Tape = { pieces = {} },
	Studio = {
		pieces = {
			{ "AudioReverb", { DecayTime = 0.3, EarlyDelayTime = 0.005, WetLevel = -20, DryLevel = 0 } },
		},
	},
	-- The houses across the road answer her.
	Street = {
		live = true,
		pieces = {
			HAND_MIC[1],
			HAND_MIC[2],
			HAND_MIC[3],
			{ "AudioEcho", { DelayTime = 0.14, Feedback = 0.18, WetLevel = -19, DryLevel = 0 } },
		},
	},
	House = {
		live = true,
		pieces = {
			HAND_MIC[1],
			HAND_MIC[2],
			HAND_MIC[3],
			{ "AudioReverb", { DecayTime = 0.7, EarlyDelayTime = 0.01, WetLevel = -16, DryLevel = 0 } },
		},
	},
}
-- The same places round a recording, their echo a little farther off.
local CLEAR_ROOMS: Rooms = {
	Tape = { pieces = {} },
	Studio = {
		pieces = {
			{ "AudioReverb", { DecayTime = 0.3, EarlyDelayTime = 0.005, WetLevel = -23, DryLevel = 0 } },
		},
	},
	Street = {
		live = true,
		pieces = {
			CLEAR_MIC[1],
			CLEAR_MIC[2],
			CLEAR_MIC[3],
			{ "AudioEcho", { DelayTime = 0.14, Feedback = 0.18, WetLevel = -23, DryLevel = 0 } },
		},
	},
	House = {
		live = true,
		pieces = {
			CLEAR_MIC[1],
			CLEAR_MIC[2],
			CLEAR_MIC[3],
			{ "AudioReverb", { DecayTime = 0.7, EarlyDelayTime = 0.01, WetLevel = -20, DryLevel = 0 } },
		},
	},
}

local Voice = {}
Voice.__index = Voice

-- Sets what this version of the engine has, and leaves the rest. Whether all of it was there.
local function give(instance: Instance, values: { [string]: any }): boolean
	local all = true
	for name, value in values do
		local ok = pcall(function()
			(instance :: any)[name] = value
		end)
		all = all and ok
	end
	return all
end

local function read(instance: any, name: string): any
	local ok, value = pcall(function()
		return instance[name]
	end)
	return if ok then value else nil
end

local function wire(from: Instance, to: Instance, parent: Instance)
	local made = Instance.new("Wire")
	made.SourceInstance = from
	made.TargetInstance = to
	made.Parent = parent
end

--[[ The pieces one after another, the last of them into `into`. Answers what a voice goes into: the first of them, or
     `into` itself where there is none. ]]
local function chain(folder: Instance, pieces: { Piece }, into: Instance): Instance
	local first, last = nil, nil
	for _, piece in pieces do
		local ok, made = pcall(Instance.new, piece[1])
		if not ok then
			continue
		end
		-- A filter that kept the frequency it was born with could shut a voice out altogether.
		if not give(made, piece[2]) then
			made:Destroy()
			continue
		end
		made.Parent = folder
		if last then
			wire(last, made, folder)
		else
			first = made
		end
		last = made
	end
	if last then
		wire(last, into, folder)
	end
	return first or into
end

-- What breaks up on the way from Dana, into `set`. A voice can do without it.
local function linkInto(self, set: Instance): Instance?
	local ok, link = pcall(function()
		local made = Instance.new("AudioFader")
		made.Parent = self._folder
		wire(made, set, self._folder)
		return made
	end)
	return if ok then link else nil
end

-- Where a line's voice goes in: its room, built the first time somebody speaks in it. A recording has rooms, a link and
-- a TV of its own.
local function roomOf(self, name: string, recorded: boolean): Instance
	local key = if recorded then name .. " clear" else name
	local made = self._rooms[key]
	if not made then
		if recorded and not self._clear then
			self._clear = chain(self._folder, CLEAR, self._acting or self._fader)
			self._clearLink = linkInto(self, self._clear)
		end
		local set = if recorded then self._clear else self._set
		local link = if recorded then self._clearLink else self._link
		local rooms = if recorded then CLEAR_ROOMS else ROOMS
		local room = rooms[name] or rooms.Tape
		made = chain(self._folder, room.pieces, if room.live then link or set else set)
		self._rooms[key] = made
	end
	return made
end

-- The line through `points` at `u`: how high and fast, and how loud.
local function acted(points: { { number } }?, u: number): (number, number)
	if not points then
		return 1, 1
	end
	local before = points[1]
	for _, point in points do
		if point[1] > u then
			local span = point[1] - before[1]
			local alpha = if span > 0 then math.clamp((u - before[1]) / span, 0, 1) else 1
			return before[2] + (point[2] - before[2]) * alpha, before[3] + (point[3] - before[3]) * alpha
		end
		before = point
	end
	return before[2], before[3]
end

--[[ Which of a take's lines is being said when `u` of it has been, and how much of that one. ]]
local function captionAt(take: any, u: number): (any, number)
	local on = take.captions[1]
	for _, caption in take.captions do
		if u >= caption.from then
			on = caption
		end
	end
	return on, math.clamp((u - on.from) / (on.to - on.from), 0, 1)
end

-- ── a part of the one recording ─────────────────────────────────────────────

-- How far into its take a voice is, in seconds: a part of the recording counts from where the part begins.
local function placeOf(take: any): number
	local at = tonumber(read(take.source, "TimePosition")) or 0
	return if take.part then at - take.part.from else at
end

local function moveTo(take: any, at: number)
	give(take.source, { TimePosition = if take.part then take.part.from + at else at })
end

-- (Once it has loaded: before that nothing says how long the file is, and a part of nothing is nothing.)
local function cutOut(take: any)
	local part = take.part
	local region = NumberRange.new(part.from, part.to)
	give(take.source, { PlaybackRegion = region })
	local set = read(take.source, "PlaybackRegion")
	take.astray = false
	take.held = typeof(set) == "NumberRange"
		and math.abs(set.Min - region.Min) < 0.01
		and math.abs(set.Max - region.Max) < 0.01
	take.long = part.to - part.from
	take.hurry = 1
	moveTo(take, 0)
end

--[[ Every frame, and as it is told to play: a part is heard from where it begins to where it ends. The player ends it by
     itself to the sample, where it took the region. Where it did not, this is a frame early, for the frame after it would be
     somebody else's word. And one that stands elsewhere in the file, as a player may that begins every sound at its
     beginning, is put where it belongs, says nothing until it is there, and is given up if it does not go. ]]
local function keepInside(take: any, dt: number)
	if not take.part or take.stopped or read(take.source, "IsPlaying") == false then
		return
	end
	local at = placeOf(take)
	if at < -0.02 then
		moveTo(take, take.far)
		at = placeOf(take)
	end
	local astray = at < -0.02
	if take.astray ~= astray then
		take.astray = astray
		give(take.source, { Volume = if astray then 0 else 1 })
	end
	local over = if astray then take.since > ASTRAY else at + (if take.held then 0 else dt) >= take.long
	if over then
		take.stopped = true
		pcall(function()
			take.source:Stop()
		end)
	end
end

local function begin(take: any)
	pcall(function()
		take.source:Play()
	end)
	keepInside(take, 0)
end

-- ── asking for them ─────────────────────────────────────────────────────────

local function newSource(self, take: any): any
	local lead = take.lead
	local source: any
	-- Its own recording, or its part of the one of them all, or speech.
	take.part = if lead.recording then nil else lead.reel
	take.recorded = lead.recording ~= nil or lead.reel ~= nil
	if take.recorded then
		source = Instance.new("AudioPlayer")
		give(source, { Asset = lead.recording or lead.reel.id, Looping = false })
	else
		local text = {}
		for _, caption in take.captions do
			table.insert(text, caption.line.whole or caption.line.text)
		end
		local all = string.sub(table.concat(text, " "), 1, LONGEST)
		local seconds = take.to - take.at
		local least = lead.speed or 1
		local time = if lead.cut then seconds + OVER else seconds * AIM
		source = Instance.new("AudioTextToSpeech")
		give(source, {
			Text = all,
			VoiceId = tostring(lead.voice or "1"),
			Pitch = lead.pitch or 0,
			-- (By what its caption says, not by the words nobody will hear.)
			Speed = math.clamp(take.letters / PACE / time, least, math.max(FASTEST, least)),
			-- The captions are English. Another language would bring another voice, and another length.
			AutoLocalize = false,
		})
	end
	give(source, { Volume = 1 })
	source.Name = tostring(lead.id)
	source.Parent = self._folder
	wire(source, roomOf(self, lead.room or "Tape", take.recorded), self._folder)
	if self._ear then
		wire(source, self._ear, self._folder)
	end
	return source
end

--[[ One line, or two that are said in one breath, with the share of the take each of them has. ]]
local function newTake(lines: { any }): any
	local take = {
		lead = lines[1],
		who = lines[1].who,
		at = lines[1].at,
		to = lines[#lines].to,
		captions = {},
		state = "Waiting",
		long = nil, -- seconds, once it has come
		hurry = 1,
		far = 0, -- the farthest it has got
		over = false,
		letters = 0, -- in its captions
		wanted = 1, -- the share of it that has to fit in its time
	}
	local whole = 0
	for i, line in lines do
		-- (What stands between two of them is a stop, and lasts as long as one.)
		local stop = if i > 1 then 4 else 0
		whole += #line.spoken + stop
		take.letters += #line.paced + stop
		take.captions[i] = { line = line, to = whole, heard = #line.paced / #line.spoken }
	end
	take.wanted = take.letters / whole
	local from = 0
	for _, caption in take.captions do
		caption.from, caption.to = from, caption.to / whole
		from = caption.to
	end
	return take
end

local function came(self, take: any): boolean
	if not take.recorded then
		-- (What was held back until the recording was known of, and what stands in for one, may fall into one moment.)
		if self._free then
			local now = os.clock()
			local turn = math.max(self._free, now)
			self._free = turn + GAP
			if turn > now then
				task.wait(turn - now)
			end
		end
		local ok, status = pcall(function()
			return take.source:LoadAsync()
		end)
		return ok and (status == nil or status == Enum.AssetFetchStatus.Success)
	end
	local waited = 0
	while not take.source.IsReady do
		if waited >= RECORDING_WAIT or self._gone then
			warn(string.format("[Intro] the recording of the line %s does not load", tostring(take.lead.id)))
			return false
		end
		waited += task.wait(0.1)
	end
	return true
end

-- How much a take that has come is hurried as it plays, for its last word to be said before it fades.
local function fit(take: any)
	if not take.long or take.part then
		return
	end
	-- Its own curve makes it longer or shorter as well.
	local pace = 0
	for _, caption in take.captions do
		for i = 0, 9 do
			pace += acted(caption.line.act, (i + 0.5) / 10) * (caption.to - caption.from) / 10
		end
	end
	local seconds = take.to - take.at + (if take.lead.cut then OVER else -LETS_GO)
	take.hurry =
		math.clamp(take.long * take.wanted / (seconds * pace), if take.lead.cut then DAWDLE else 1, HURRY)
end

local function load(self, take: any)
	local has = came(self, take)
	while not has and take.recorded and not self._gone do
		-- What is next best: its part of the one recording, and then speech.
		local lead = table.clone(take.lead)
		if lead.recording then
			lead.recording = nil
			while self._reel == "Waiting" do
				task.wait(0.1)
			end
			lead.reel = if self._reel == "Here" then lead.reel else nil
		else
			lead.reel = nil
		end
		if not lead.reel then
			if self._asked >= SPARE then
				break
			end
			self._asked += 1
		end
		take.lead = lead
		take.source:Destroy()
		take.source = newSource(self, take)
		has = came(self, take)
	end
	if not has then
		take.state = "Lost"
		return
	end
	if self._gone then
		return
	end
	local long = read(take.source, "TimeLength")
	if take.part then
		cutOut(take)
	elseif type(long) == "number" and long > 0.1 then
		take.long = long
		fit(take)
	end
	take.state = "Ready"
end

--[[ A line that is said again (`same`): the first one's sound from its beginning, with this one's own time and act. ]]
local function again(self, line: any): any
	local first = self._takes[line.same]
	if not first or first.state ~= "Ready" then
		return nil
	end
	local take = table.clone(first)
	take.lead = table.clone(line)
	take.lead.recording, take.lead.reel = first.lead.recording, first.lead.reel
	take.at, take.to = line.at, line.to
	take.captions = { { line = line, from = 0, to = 1, heard = 1 } }
	take.hurry, take.u = 1, nil
	fit(take)
	moveTo(take, 0)
	return take
end

--[[ The takes of `lines`, and what each needs is on its way. Comes back at once. ]]
local function ask(self, lines: { any })
	local groups, byId = {}, {}
	for _, line in lines do
		if line.same then
			self._again[line.id] = line
			continue
		end
		local group = byId[line.breath]
		if group then
			table.insert(group, line)
		else
			group = { line }
			table.insert(groups, group)
		end
		byId[line.id] = group
	end
	local order, asked = {}, self._asked
	for _, group in groups do
		if not (group[1].recording or group[1].reel) then
			asked += 1
			if asked > MOST then
				continue
			end
		end
		local ok, take = pcall(function()
			local made = newTake(group)
			made.source = newSource(self, made)
			return made
		end)
		if ok then
			for _, line in group do
				self._takes[line.id] = take
			end
			table.insert(order, take)
		end
	end
	self._asked = math.min(asked, MOST)
	-- Each on its own thread: one that never answers must not keep the next from being asked for. The recordings stand in
	-- the same line, because several that do not load are several requests, and not in one moment.
	local waits = 0
	for _, take in order do
		local thread = task.delay(waits, function()
			if self._gone then
				return
			end
			local ok = pcall(load, self, take)
			if not ok then
				take.state = "Lost"
			end
		end)
		table.insert(self._threads, thread)
		-- (Parts of a recording that is here already are no requests.)
		waits += if take.part then 0 else GAP
	end
end

--[[ Whether the one recording of all of them is to be had here, or what is wrong with it. One player finds out for all: it
     is ready, or Roblox says no, which has to be heard twice (as in Util/SoundStandIn), or it has had its time. ]]
local function reelComes(self, id: string): string?
	local refused = false
	table.insert(
		self._threads,
		task.delay(0, function()
			-- It throws where it cannot run at all, and then only the time says so.
			pcall(function()
				for _ = 1, 2 do
					local status: any = nil
					local sound = Instance.new("Sound")
					sound.SoundId = id
					ContentProvider:PreloadAsync({ sound }, function(_content: string, said: any)
						status = said
					end)
					sound:Destroy()
					if status ~= Enum.AssetFetchStatus.Failure then
						return
					end
				end
				refused = true
			end)
		end)
	)
	local player: any = Instance.new("AudioPlayer")
	give(player, { Asset = id, Looping = false })
	player.Name = IntroReel.name
	player.Parent = self._folder
	-- (It stays: while one player has the file, the others have it at once.)
	local waited = 0
	while not player.IsReady do
		if refused or waited >= RECORDING_WAIT then
			player:Destroy()
			return "does not load here. Has Roblox approved it, and may this experience use it? Until then"
		end
		waited += task.wait(0.1)
	end
	local long = tonumber(read(player, "TimeLength")) or 0
	if long > 0 and math.abs(long - IntroReel.length) > 0.5 then
		-- Another file, or an older one, in which these lines are somewhere else.
		player:Destroy()
		return string.format(
			"is %.1f seconds long, and sounds/%s.ogg is %.1f, so it is another file (an older one?), and",
			long,
			IntroReel.file,
			IntroReel.length
		)
	end
	return nil
end

--[[ With the one recording: what has a recording of its own at once, and the rest when it is known what they are. ]]
local function askWithReel(self, lines: { any }, ids: { string })
	self._reel, self._free = "Waiting", 0
	local own, rest = {}, {}
	for _, line in lines do
		table.insert(if line.recording then own else rest, line)
	end
	ask(self, own)
	table.insert(
		self._threads,
		task.delay(0, function()
			local id, ok, wrong
			for _, each in ids do
				local fine, why = pcall(reelComes, self, each)
				if self._gone then
					return
				end
				-- (What is told is what is wrong with the likeliest.)
				if not id or (fine and not why) then
					id, ok, wrong = each, fine, why
				end
				if fine and not why then
					break
				end
			end
			for _, line in lines do
				if line.reel then
					line.reel.id = id
				end
			end
			if ok and not wrong then
				print(
					string.format(
						"[Intro] the people on the TV speak out of the recording %s (%s)",
						IntroReel.name,
						id
					)
				)
			else
				warn(
					string.format(
						"[Intro] the recording %s (%s) %s the people on the TV speak with Roblox's own voices",
						IntroReel.name,
						id,
						if ok then tostring(wrong) else "cannot be played on this device, so"
					)
				)
				-- (In place: the captions are read off the same lines.)
				for _, line in lines do
					local plain = line.plain
					table.clear(line)
					for name, value in plain do
						line[name] = value
					end
				end
			end
			-- Nothing between these two gives the frame back, so nobody finds it known and nothing asked for.
			self._reel = if ok and not wrong then "Here" else "Lost"
			pcall(ask, self, rest)
		end)
	)
end

--[[ Builds the chain and begins to ask for the lines (Intro/Lines), in the order they come in. Comes back at once, whatever happens. ]]
function Voice.prepare(lines: { any })
	local self = setmetatable({
		_takes = {}, -- by the id of every line in them
		_again = {}, -- the lines that are one of those said again, by their ids
		_asked = 0,
		_threads = {},
		_rooms = {},
		_now = nil, -- what is being said
		_last = nil, -- what was said last, whether it still is or not
		_t = -math.huge,
		_heard = 0,
		_top = 0,
		_said = {},
		_gone = false,
	}, Voice)
	local built = pcall(function()
		local folder = Instance.new("Folder")
		folder.Name = "FL_IntroVoice"
		self._folder = folder

		local fader = Instance.new("AudioFader")
		fader.Parent = folder
		self._fader = fader
		local ears = Instance.new("AudioDeviceOutput")
		ears.Parent = folder
		wire(fader, ears, folder)
		-- How loud a line is acted comes after the set: its compressor evens out whatever goes in, and an even voice is
		-- what sounds like a machine.
		pcall(function()
			local acting = Instance.new("AudioFader")
			acting.Parent = folder
			wire(acting, fader, folder)
			self._acting = acting
		end)
		self._set = chain(folder, SET, self._acting or fader)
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
	self._link = linkInto(self, self._set)
	-- What says how loud somebody is. A voice can do without that as well.
	pcall(function()
		local ear = Instance.new("AudioAnalyzer")
		give(ear, { SpectrumEnabled = false })
		ear.Parent = self._folder
		self._ear = ear
	end)

	for _, line in lines do
		if line.reel then
			askWithReel(self, lines, line.reel.ids)
			return self
		end
	end
	ask(self, lines)
	return self
end

--[[ Whether there is nothing more to wait for. ]]
function Voice:ready(): boolean
	if self._reel == "Waiting" then
		return false
	end
	for _, take in self._takes do
		if take.state == "Waiting" then
			return false
		end
	end
	return true
end

-- ── saying them ─────────────────────────────────────────────────────────────

--[[ How it is said at this moment: its curve, the wander over it, and out softly where nothing breaks it off. ]]
local function perform(self, take: any, u: number)
	if take.part then
		local left = if take.lead.cut then 1 else math.clamp((take.to - self._t) / LETS_GO, 0, 1)
		give(self._acting or take.source, { Volume = left })
		return
	end
	local caption, share = captionAt(take, u)
	local high, loud = acted(caption.line.act, math.min(share / caption.heard, 1))
	local t = self._t
	-- Two slow waves that never fall together, or it would be a wobble.
	local wander = 0.006 * math.sin(t * 1.9 + take.at) + 0.004 * math.sin(t * 3.1 + take.at * 2)
	if not take.lead.cut then
		loud *= math.clamp((take.to - t) / LETS_GO, 0, 1)
	end
	give(take.source, { PlaybackSpeed = take.hurry * high * (1 + wander) })
	give(self._acting or take.source, { Volume = math.max(loud * (1 + 4 * wander), 0) })
end

--[[ Says a line, and stops whatever was being said. The second line of a take is being said already when its time comes;
     where the take came too late for its first, it is begun at the second. ]]
function Voice:say(id: string)
	if self._again[id] and not self._takes[id] then
		self._takes[id] = again(self, self._again[id])
	end
	local take = self._takes[id]
	if take and take == self._last then
		return
	end
	self:hush()
	if not take or take.state ~= "Ready" or self._gone then
		return
	end
	local from = 0
	for i, caption in take.captions do
		if caption.line.id == id and i > 1 then
			from = caption.from
		end
	end
	if from > 0 then
		local at = (take.long or 0) * from
		moveTo(take, at)
		-- One that will not be moved would begin with words whose caption is gone.
		if at <= 0 or math.abs(placeOf(take) - at) > 0.2 then
			return
		end
	end
	self._t = math.max(self._t, take.at)
	self._now, self._last = take, take
	take.since, take.far, take.over, take.stopped = 0, 0, false, false
	take.from = from
	self._heard = 0
	perform(self, take, from)
	if take.part then
		moveTo(take, 0)
	end
	begin(take)
end

--[[ The film is at `t`, `dt` after the last time. ]]
function Voice:step(t: number, dt: number)
	if self._gone then
		return
	end
	self._t = t
	if self._link or self._clearLink then
		local through = 1
		for _, gap in IntroConfig.LinkBreaks do
			if t >= gap.at and t < gap.at + gap.long then
				through = LOST
			end
		end
		if self._through ~= through then
			self._through = through
			for _, link in { self._link or false, self._clearLink or false } do
				if link then
					give(link, { Volume = through })
				end
			end
		end
	end
	-- The film stands still where a picture takes long, and a voice does not: it goes back to where it was.
	local now = os.clock()
	local stood = now - (self._clock or now) - dt
	self._clock = now
	local take = self._now
	if not take then
		return
	end
	if stood > STOOD and take.since > 0 and not take.over and not take.stopped then
		moveTo(take, take.far)
		if read(take.source, "IsPlaying") == false then
			begin(take)
		end
	end
	-- Off when its caption goes, wherever it has got to.
	if t >= take.to then
		self:hush()
		return
	end
	take.since += dt
	keepInside(take, dt)

	-- ── where it is ──
	local at = placeOf(take)
	local playing = read(take.source, "IsPlaying")
	if not take.over then
		local ended = (playing == false and take.since > STARTS)
			or (take.long and at >= take.long - 0.03)
			-- (One that is over may stand at its beginning again.)
			or at < take.far - 0.3
		if ended then
			take.over = true
		else
			take.far = math.max(take.far, at)
		end
	end
	-- (By the clock where nothing says how long it is, or how far it has got.)
	local u = if take.long and (take.far > 0 or take.since <= STARTS)
		then take.far / take.long
		else take.from + (1 - take.from) * take.since / (take.to - take.at)
	take.u = math.clamp(u, 0, 1)

	-- ── how loud it is ── against the loudest it has been, so a soft voice moves a mouth as well.
	local level = if self._ear then tonumber(read(self._ear, "RmsLevel")) or 0 else 0
	if level > 0 then
		self._top = math.max(self._top * (1 - 0.15 * dt), level, 0.004)
	end
	local loud = if self._top > 0 then math.clamp(level / (0.6 * self._top), 0, 1) else 0
	-- A mouth opens faster than it shuts.
	local quick = if loud > self._heard then 0.03 else 0.08
	self._heard += (loud - self._heard) * (1 - math.exp(-dt / quick))

	if not take.over then
		perform(self, take, take.u)
	end
end

--[[ { who, id, spoken, u, loud }: whose voice it is, the line it is in, how much of that (of all of it: `spoken`) has been said,
     and how loud it is now, 0 to 1, or nil where nothing says so. Once a voice has got through its lines they are said, and u is 1 and loud 0,
     until their time is over. Nil when nobody's voice is heard, and a mouth has only its caption to go by. ]]
function Voice:where(): any
	local take = self._last
	if not take or self._gone or self._t >= take.to then
		return nil
	end
	-- It was told to play and does not: Studio without a sound, a phone that is on a call.
	if take.over and take.far <= 0 then
		return nil
	end
	local said = self._said
	local over = take.over or self._now ~= take
	local caption, u = captionAt(take, if over then 1 else take.u or take.from)
	said.who, said.id, said.spoken, said.u = take.who, caption.line.id, caption.line.spoken, u
	said.loud = if over then 0 elseif self._top > 0 then self._heard else nil
	return said
end

function Voice:hush()
	local take = self._now
	self._now = nil
	if take then
		pcall(function()
			-- (A recording has no Pause: it stops.)
			if take.recorded then
				take.source:Stop()
			else
				take.source:Pause()
			end
		end)
	end
end

function Voice:destroy()
	if self._gone then
		return
	end
	self:hush()
	self._gone = true
	-- One that is still waiting for an answer would wait for as long as the game runs.
	for _, thread in self._threads do
		pcall(task.cancel, thread)
	end
	table.clear(self._threads)
	if self._follow then
		self._follow:Disconnect()
		self._follow = nil
	end
	if self._folder then
		self._folder:Destroy()
	end
	table.clear(self._takes)
	table.clear(self._again)
	table.clear(self._rooms)
	self._last, self._link, self._ear, self._set, self._acting = nil, nil, nil, nil, nil
	self._fader, self._clear, self._clearLink = nil, nil, nil
end

return Voice
