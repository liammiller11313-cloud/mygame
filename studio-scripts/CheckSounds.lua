--!nonstrict
--[[
	CheckSounds — do the new recordings load here, how long are they, and what do they sound like?

	Press Play, set the COMMAND BAR to Client (Test tab, "Current: Client"), paste this and press
	Enter. For every sound that replaced an older one (AudioConfig, `standIn`) the Output says
	whether this place may play it, how long the recording is, how much of it the game uses, and
	for what: a gun, an infected, the interface and the gunsmith's bench (UI), a suppressor
	(Suppressed), or the film before a Campaign round (Film). Then it plays them one after the
	other, each with its name in the Output, so that somebody can listen and say which one is wrong.

	Three answers matter most:

	  FAILED    this place is not allowed to play it. The game plays the old sound instead, by
	            itself, and that cue wants another id. (Allow it for this experience, or pick
	            another recording.)
	  several?  a gun's recording that is long. The game plays one for every bullet, so it must
	            be ONE shot. If it is a burst, the gun uses only its first shot, and that is a
	            number to set: tell whoever writes the code.

	  hits?     the film's fist on the door (Film.Door) and hand on the window (Film.Window). The
	            film plays the beginning of each, and again for every hit there is to see: listen to
	            whether the recording is one hit or several, and how long the first of them is. The
	            same for a shell going into a shotgun (WeaponReload.ShellInsert): one, or a whole tube?

	It changes nothing. Say PLAY = false for the list only. NEW = true is only the thirty-four of
	25 and 26 December and the shotguns' two of the 27th.
]]
local PLAY = true
local NEW = false
local LONG_FOR_A_SHOT = 1.6 -- seconds; a single shot with its tail is mostly shorter
local WAIT = 10 -- seconds, at most, for one to arrive
-- One shot each, by the bank they are in; and what is one hit out of a recording that may have several.
local SHOTS = { WeaponFire = true, Suppressed = true }
local HITS = { ["Film.Door"] = true, ["Film.Window"] = true, ["WeaponReload.ShellInsert"] = true }
-- In the list although there is no older sound behind it.
local ALSO = { ["WeaponReload.ShellInsert"] = true }
local LATEST = {
	RpgLaunch = true,
	FlareGunShot = true,
	SuppressedShot = true,
	SniperRifleShot = true,
	CarCrash = true,
	WindowBang = true,
	DoorPound = true,
	PoliceSiren = true,
	RockCrack = true,
	MechanicalRoar = true,
	SprayPaint = true,
	Wrench = true,
	-- The interface's.
	LevelUp = true,
	RubberStamp = true,
	PaperSlam = true,
	CounterTick = true,
	ClockTick = true,
	ClockTock = true,
	FluorescentLight = true,
	LampSwitch = true,
	RadioBeep = true,
	SoftChime = true,
	WalkieClick = true,
	Ping = true,
	DrawerOpen = true,
	TypewriterKey = true,
	-- And the eight of 26 December.
	CarHorn = true,
	ThunderClap = true,
	BodySlide = true,
	BreakerSwitch = true,
	MetalClang = true,
	ElectricSpark = true,
	MonsterGrunt = true,
	SyringeInjection = true,
	-- The shotguns' of 27 December: the shot, and the shell it is loaded with.
	ShotgunShot = true,
	ShotgunShell = true,
	-- And the gunsmith's music.
	GunsmithTheme = true,
}

local ContentProvider = game:GetService("ContentProvider")
local SoundService = game:GetService("SoundService")

local shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local AudioConfig = require(shared.Config.AudioConfig)

-- Every id that has an older sound behind it, or had until the game was refused it, with its cues.
local byId, order = {}, {}
for category, bank in AudioConfig do
	if typeof(category) ~= "string" or typeof(bank) ~= "table" then
		continue
	end
	for key, row in bank do
		if
			typeof(row) == "table"
			and (row.standIn or row.refused or ALSO[category .. "." .. tostring(key)])
		then
			for _, id in if row.refused then { row.refused } else row.ids or { row.id } do
				local entry = byId[id]
				if not entry then
					entry = { id = id, cues = {}, row = row, name = "?" }
					byId[id] = entry
					table.insert(order, entry)
				end
				local cue = category .. "." .. tostring(key)
				table.insert(entry.cues, cue)
				entry.gun = entry.gun or SHOTS[category]
				entry.hits = entry.hits or HITS[cue]
				-- The one that uses the most of it says how much that is.
				if row.length and entry.row.length and row.length > entry.row.length then
					entry.row = row
				end
			end
		end
	end
end
for name, id in AudioConfig.Id do
	if byId[id] then
		byId[id].name = name
	end
end
if NEW then
	for index = #order, 1, -1 do
		if not LATEST[order[index].name] then
			table.remove(order, index)
		end
	end
end
table.sort(order, function(a, b)
	return a.name < b.name
end)

print(string.format("[CheckSounds] %d new recordings", #order))

local failed = 0
for _, entry in order do
	local sound = Instance.new("Sound")
	sound.Name = "CheckSounds"
	sound.SoundId = entry.id
	sound.Parent = SoundService
	entry.sound = sound
	local status
	pcall(function()
		ContentProvider:PreloadAsync({ sound }, function(_content, fetchStatus)
			status = fetchStatus
		end)
	end)
	local began = os.clock()
	while not sound.IsLoaded and status ~= Enum.AssetFetchStatus.Failure and os.clock() - began < WAIT do
		task.wait(0.1)
	end
	table.sort(entry.cues)
	local used = table.concat(entry.cues, ", ")
	if sound.IsLoaded then
		local uses = if entry.row.length
			then string.format("the first %.2f s are used", math.min(entry.row.length, sound.TimeLength))
			elseif entry.row.looped then "looped"
			else "all of it is used"
		local doubt = if entry.gun and sound.TimeLength > LONG_FOR_A_SHOT
			then "   several?"
			elseif entry.hits then "   hits?"
			else ""
		print(
			string.format(
				"[CheckSounds] ok      %-16s %6.2f s, %s%s   %s   (%s)",
				entry.name,
				sound.TimeLength,
				uses,
				doubt,
				entry.id,
				used
			)
		)
	else
		failed += 1
		warn(
			string.format(
				"[CheckSounds] FAILED  %-16s %s   %s   (%s)",
				entry.name,
				tostring(status),
				entry.id,
				used
			)
		)
	end
end
print(string.format("[CheckSounds] %d of %d load here", #order - failed, #order))

if PLAY then
	for _, entry in order do
		local sound = entry.sound
		if sound.IsLoaded then
			local seconds = math.min(sound.TimeLength, 4)
			print(string.format("[CheckSounds] now playing: %s", entry.name))
			sound.Volume = 0.6
			sound:Play()
			task.wait(seconds + 0.4)
			sound:Stop()
		end
	end
	print("[CheckSounds] that was all of them. Which one was wrong, too loud or too quiet?")
end
for _, entry in order do
	entry.sound:Destroy()
end
