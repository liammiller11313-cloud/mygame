--!nonstrict
--[[
	CheckStarts — does a warning come before the blow it warns of?

	Press Play, set the COMMAND BAR to Client (Test tab, "Current: Client"), paste this and press
	Enter. It takes about two minutes and changes nothing. A recording can have a quiet beginning, and
	an attack that lands 0.4 s after its sound has started is over before one of half a second.

	1. EVERY WARNING, played once at half speed. For each the Output says how far into the recording it
	   is loud for the first time, how long after the sound's start a player hears that (with the
	   start the game gives it, at the slowest it plays it), and how long after it the blow lands:

	     ok       heard in the first half of the wind-up.
	     LATE     heard in its second half, or after the blow. It wants a start in AudioConfig
	              (`startsAt`): the number to put there is at the end of the line.
	     quiet    nothing was heard at all: this place may not play it, or it did not load.

	2. A START, TRIED. The same recording told to begin at 0.5 s, by PlaybackRegion, by TimePosition
	   and by both, and played before it has loaded. The Output says where each really began.

	3. LISTENING, for WATCH seconds: every warning that the game itself plays from then on, as this
	   screen hears it. Start a Tank (server's command bar: workspace:SetAttribute("FL_DebugTest", "Tank"))
	   and let him swing at you. Send all [CheckStarts] lines.
]]
local WATCH = 60
local SLOW = 0.5 -- half speed: twice as many looks at the same second
local WAIT = 10 -- seconds, at most, for one to arrive
local LISTEN = 2 -- seconds of the recording: a warning that is not loud by then is none
local LOUD = 0.35 -- of the loudest there is in it: that is the hit, and not the breath before it

--[[ What warns of what: its row in AudioConfig.Infected (or `bank`), the seconds from its first moment to the
     blow, and what the blow is. The seconds are the code's own: Specials/*.lua and InfectedConfig. ]]
local WARNINGS = {
	{ "TankSwing", 0.4, "the Tank's fists" },
	{ "TankRoar", 1.1, "the Tank throws a rock" },
	{ "MetallicPoundWind", 0.7, "the Metallic pounds the ground" },
	{ "MetallicWind", 1.05, "the Metallic charges" },
	{ "ChargerCharge", 0.85, "the Charger runs" },
	{ "HunterIdle", 0.55, "the Hunter leaps" },
	{ "HunterPounce", 0.97, "the Hunter lands" },
	{ "JockeyIdle", 0.4, "the Jockey leaps" },
	{ "JockeyRide", 0.8, "the Jockey lands" },
	{ "TongueGrab", 0.55, "the Tongue has somebody" },
	{ "BoomerHeave", 0.7, "the Boomer vomits" },
	{ "SpitterIdle", 0.6, "the Spitter spits" },
	{ "WitchStartle", 0.9, "the Witch runs" },
	{ "CommonAttack", 0.22, "a Common's claw" },
	{ "BacteriaBloom", 0.4, "a colony starts to hurt" },
	{ "TowerThreat", 1.3, "a boss knocks out a light tower", bank = "Campaign" },
	-- Not blows, but only this much of each is played: a quiet beginning would leave nothing of it.
	{ "CarHorn", 0.55, "all of a honk that is played", bank = "Event" },
	{ "Door", 0.3, "all of a hit on the film's door that is played", bank = "Film" },
	{ "Window", 1.05, "all of the film's bang on the window that is played", bank = "Film" },
}

local ContentProvider = game:GetService("ContentProvider")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local AudioConfig = require(shared.Config.AudioConfig)

local names = {}
for name, id in AudioConfig.Id do
	names[id] = name
end

local function newSound(id)
	local sound = Instance.new("Sound")
	sound.Name = "CheckStarts"
	sound.SoundId = id
	sound.Volume = 0.6
	sound.Parent = SoundService
	return sound
end

local function load(sound)
	pcall(function()
		ContentProvider:PreloadAsync({ sound })
	end)
	local began = os.clock()
	while not sound.IsLoaded and os.clock() - began < WAIT do
		task.wait(0.1)
	end
	return sound.IsLoaded
end

--[[ Where a sound is loud for the first time, in its own seconds, out of looks at it: { at, loudness }. Nil for
     silence. The second is the first moment there is anything at all. ]]
local function onset(looks)
	local most = 0
	for _, look in looks do
		most = math.max(most, look[2])
	end
	if most <= 1 then
		return nil, nil
	end
	local any
	for _, look in looks do
		any = any or (look[2] >= most * 0.05 and look[1] or nil)
		if look[2] >= most * LOUD then
			return look[1], any
		end
	end
	return nil, any
end

local function measure(id)
	local sound = newSound(id)
	if not load(sound) then
		sound:Destroy()
		return nil, nil, 0
	end
	local long = sound.TimeLength
	local looks = {}
	sound.PlaybackSpeed = SLOW
	sound:Play()
	local until_ = os.clock() + math.min(long, LISTEN) / SLOW + 0.3
	while os.clock() < until_ do
		RunService.RenderStepped:Wait()
		if sound.IsPlaying then
			table.insert(looks, { sound.TimePosition, sound.PlaybackLoudness })
		end
	end
	sound:Destroy()
	local loud, any = onset(looks)
	return loud, any, long
end

-- ── 1. every warning ────────────────────────────────────────────────────────
local measured = {} -- by id, for the listening
local function report(cue, row, seconds, what, standIn)
	for _, id in row.ids or { row.id } do
		if id == "" then
			continue
		end
		local got = measured[id]
		if not got then
			got = table.pack(measure(id))
			measured[id] = got
		end
		local loud, any, long = got[1], got[2], got[3]
		local label = cue .. (if standIn then " (its stand-in)" else "")
		if not loud then
			warn(string.format("[CheckStarts] quiet  %-28s %s %s", label, names[id] or "?", id))
			continue
		end
		local from = row.from or 0
		local heard = math.max(loud - from, 0) / row.pitchMin
		local late = heard > seconds / 2
		local say = if late then warn else print
		say(
			string.format(
				"[CheckStarts] %s %-28s %-15s %5.2f s long, first sound at %.2f, loud at %.2f, starts at %.2f: heard after %.2f s; %s at %.2f s%s",
				if late then "LATE  " else "ok    ",
				label,
				names[id] or id,
				long,
				any or loud,
				loud,
				from,
				heard,
				what,
				seconds,
				if late then string.format("   startsAt(%.2f)", math.max(loud - 0.02, 0)) else ""
			)
		)
	end
end
local watched = {} -- id -> the warning
print(string.format("[CheckStarts] %d warnings", #WARNINGS))
for _, warning in WARNINGS do
	local bank = warning.bank or "Infected"
	local row = AudioConfig[bank] and AudioConfig[bank][warning[1]]
	if not row then
		warn("[CheckStarts] no such row: " .. bank .. "." .. warning[1])
		continue
	end
	report(warning[1], row, warning[2], warning[3], false)
	if row.standIn then
		report(warning[1], row.standIn, warning[2], warning[3], true)
	end
	for _, id in row.ids or { row.id } do
		watched[id] = watched[id] or warning
	end
end

-- ── 2. a start, tried ───────────────────────────────────────────────────────
local TRIES = {
	{ "by PlaybackRegion", true, false },
	{ "by TimePosition", false, true },
	{ "by both, as the game does", true, true },
}
for _, try in TRIES do
	local sound = newSound(AudioConfig.Id.MonsterGrunt)
	if try[2] then
		sound.PlaybackRegion = NumberRange.new(0.5, 60000)
		sound.PlaybackRegionsEnabled = true
	end
	if try[3] then
		sound.TimePosition = 0.5
	end
	local loaded = sound.IsLoaded
	sound:Play()
	local began = os.clock()
	local first
	while os.clock() - began < 3 and not first do
		RunService.RenderStepped:Wait()
		if sound.IsLoaded and sound.IsPlaying and sound.TimePosition > 0 then
			first = sound.TimePosition
		end
	end
	print(
		string.format(
			"[CheckStarts] told to begin at 0.50 %s, %s: %s",
			try[1],
			if loaded then "loaded already" else "not loaded yet",
			if first then string.format("it began at %.2f", first) else "it did not play"
		)
	)
	sound:Destroy()
end

-- ── 3. listening ────────────────────────────────────────────────────────────
if WATCH > 0 then
	print(string.format("[CheckStarts] listening for %d s: let the Tank swing at you", WATCH))
	local connection = workspace.DescendantAdded:Connect(function(sound)
		local warning = sound:IsA("Sound") and watched[sound.SoundId]
		if not warning then
			return
		end
		local came, looks, first = os.clock(), {}, nil
		while sound.Parent and os.clock() - came < 1.5 do
			RunService.RenderStepped:Wait()
			if sound.IsPlaying and sound.TimePosition > 0 then
				first = first or sound.TimePosition
				table.insert(looks, { os.clock() - came, sound.PlaybackLoudness })
			end
		end
		local loud = onset(looks)
		print(
			string.format(
				"[CheckStarts] heard %-18s began at %.2f of the recording, loud %s after it came; %s at %.2f s",
				warning[1],
				first or 0,
				if loud then string.format("%.2f s", loud) else "never",
				warning[3],
				warning[2]
			)
		)
	end)
	task.wait(WATCH)
	connection:Disconnect()
end
print("[CheckStarts] that was all of it. Send every [CheckStarts] line.")
