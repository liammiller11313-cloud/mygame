--!strict
--[[
	Sounds — what is heard in THE LAST QUIET NIGHT, but for the voices (Intro/Voice).

	── TWO TABLES ──────────────────────────────────────────────────────────────
	CUES is every sound that happens once, at its own film time, and BEDS every one that goes
	on under others, with its loudness (and its pitch) drawn as a line over the film. Nothing
	else is played. Each cue is a Sound of its own, made while the screen is still black, so it
	is loaded by the time it is wanted.

	── NEVER TWICE, AND NOT TOO LATE ───────────────────────────────────────────
	The film's time only goes forward, and can jump. A cue whose time went by more than LATE
	ago is left out: a slam heard two seconds after the glass shook is worse than none. A bed
	is asked where its line is now, so it is right wherever the film lands.

	── WHERE FROM ──────────────────────────────────────────────────────────────
	All of it is out of AudioConfig, at another pitch and cut to length, so nothing new has to
	be uploaded; docs/AUDIO_NEEDED.md says which recordings would do the most for it. What is
	outside or at the door comes from there: its Sound is out in the room, loud from everywhere
	in it, and only the side it comes from changes with the camera. Rain and the clock's room
	are on the AMBIENCE slider and everything else on SOUND EFFECTS.

	At the end, however it comes, they all go in a fifth of a second.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AudioConfig = require(Shared.Config.AudioConfig)
local IntroConfig = require(Shared.Config.IntroConfig)

local Buses = require(script.Parent.Parent.Parent.Audio.Buses)
local Titles = require(script.Parent.Titles)

local ID = AudioConfig.Id
local EVENTS = IntroConfig.Events
local ROOM = IntroConfig.Room

local LATE = 0.35
local HUSH = 0.2
-- Heard as loud from anywhere in the house: only the side it is on changes.
local NEAR, FAR = 60, 600
-- When nothing is left but the hit into black.
local CUT = 53.7

local WINDOW = ROOM.Window
local STREET = ROOM.Street
local DOOR = ROOM.Door + Vector3.new(0, 4, -1)
local TV = ROOM.Tv
local BULB = ROOM.Bulb

export type Cue = {
	at: number,
	id: string,
	volume: number,
	pitch: number,
	-- Seconds of it that are wanted, by the ear, and how many of those fade.
	length: number?,
	fade: number?,
	place: Vector3?,
	-- Only behind this door: true for the Backrooms' own, which opens by itself onto a hallway, false for the street's.
	wayOut: boolean?,
}
type Point = { number }
type Bed = { id: string, volume: { Point }, pitch: { Point }?, bus: string?, place: Vector3?, wayOut: boolean? }

local GROANS = { ID.ZombieGroan3, ID.ZombieGroan2, ID.ZombieGroan4 }

local CUES: { Cue } = {
	-- The remote, and a tube that has been cold all day.
	{ at = IntroConfig.PressAt + 0.05, id = ID.PanelPress, volume = 0.5, pitch = 1.12 },
	{ at = 8.15, id = ID.KillThump, volume = 0.16, pitch = 0.6, place = TV },
	{ at = 8.17, id = ID.TeslaCharge, volume = 0.05, pitch = 1.7, length = 0.7, fade = 0.5, place = TV },
	-- Channels going by.
	{ at = 11.9, id = ID.PanelPress, volume = 0.24, pitch = 1.22 },
	{ at = 12.4, id = ID.PanelPress, volume = 0.24, pitch = 1.22 },
	{ at = 12.9, id = ID.PanelPress, volume = 0.24, pitch = 1.22 },
	-- The news's own few notes, over one low drum.
	{ at = 12.94, id = ID.KillThump, volume = 0.3, pitch = 0.55, place = TV },
	{ at = 12.94, id = ID.PanelSolved, volume = 0.24, pitch = 0.67, length = 0.6, fade = 0.4, place = TV },
	{ at = 13.12, id = ID.PanelSolved, volume = 0.2, pitch = 0.67, length = 0.6, fade = 0.4, place = TV },
	{ at = 13.3, id = ID.PanelSolved, volume = 0.26, pitch = 0.89, length = 1.2, fade = 0.9, place = TV },
	-- The street, live, out of a small speaker.
	{ at = 21.5, id = ID.ZombieHorde, volume = 0.06, pitch = 0.85, length = 5.6, fade = 1.5, place = TV },
	{
		at = IntroConfig.Lunge,
		id = ID.ZombieSnarl2,
		volume = 0.34,
		pitch = 1.04,
		length = 1,
		fade = 0.3,
		place = TV,
	},
	{ at = 28.5, id = ID.ImpactConcrete, volume = 0.34, pitch = 0.82, place = TV },
	{ at = 28.62, id = ID.ImpactGlass, volume = 0.1, pitch = 1.5, place = TV },
	-- The power sinks, and at the end of it comes back for a moment.
	{ at = EVENTS.Brownout.from, id = ID.KillThump, volume = 0.3, pitch = 0.46, place = BULB },
	{ at = EVENTS.Brownout.from + 0.42, id = ID.PanelPress, volume = 0.12, pitch = 1.5, place = BULB },
	{
		at = EVENTS.Brownout.to,
		id = ID.TeslaCharge,
		volume = 0.07,
		pitch = 1.3,
		length = 0.6,
		fade = 0.4,
		place = BULB,
	},
	-- The crash in your own street.
	{
		at = 37.35,
		id = ID.CreatureShriek,
		volume = 0.1,
		pitch = 1.9,
		length = 0.7,
		fade = 0.2,
		place = STREET,
	},
	{
		at = EVENTS.Crash,
		id = ID.GroundSlam,
		volume = 0.6,
		pitch = 0.92,
		length = 2.2,
		fade = 1.2,
		place = STREET,
	},
	{ at = EVENTS.Crash, id = ID.ImpactMetal, volume = 0.6, pitch = 0.55, place = STREET },
	{ at = EVENTS.Crash + 0.09, id = ID.ImpactGlass, volume = 0.34, pitch = 0.66, place = STREET },
	{ at = EVENTS.Crash + 0.05, id = ID.ImpactGlass, volume = 0.14, pitch = 1.6, place = WINDOW },
	{ at = EVENTS.Crash + 0.5, id = ID.ImpactMetal, volume = 0.16, pitch = 0.8, place = STREET },
	{ at = EVENTS.Crash + 0.25, id = ID.Gasp, volume = 0.2, pitch = 1.08 },
	-- Somebody out there.
	{ at = 40.1, id = GROANS[1], volume = 0.14, pitch = 0.8, length = 1.6, fade = 0.7, place = STREET },
	{ at = 41.9, id = GROANS[2], volume = 0.26, pitch = 0.78, length = 1.4, fade = 0.5, place = WINDOW },
	-- The one bang of the film: hands on glass, and everybody's breath.
	{ at = EVENTS.Slam, id = ID.ImpactGlass, volume = 0.85, pitch = 0.74, place = WINDOW },
	{ at = EVENTS.Slam, id = ID.KillThump, volume = 0.8, pitch = 0.5, place = WINDOW },
	{ at = EVENTS.Slam, id = ID.BluntFlesh, volume = 0.5, pitch = 0.7, place = WINDOW },
	{ at = EVENTS.Slam, id = ID.BossBraam, volume = 0.3, pitch = 0.94, length = 1.7, fade = 1.2 },
	{ at = EVENTS.Slam + 0.2, id = ID.Gasp, volume = 0.4, pitch = 1 },
	{
		at = EVENTS.Slam + 0.7,
		id = GROANS[3],
		volume = 0.34,
		pitch = 0.82,
		length = 1.3,
		fade = 0.5,
		place = WINDOW,
	},
	{ at = 46.4, id = ID.ZombieSnarl1, volume = 0.2, pitch = 0.86, length = 1.2, fade = 0.5, place = DOOR },
	-- The bulb's last word, and the TV's.
	{ at = 49.8, id = ID.KillThump, volume = 0.14, pitch = 0.66, place = TV },
	{ at = EVENTS.BulbDies[2], id = ID.PanelPress, volume = 0.16, pitch = 1.75, place = BULB },
	-- The torch, and something heavy on the step outside.
	{ at = EVENTS.TorchOn, id = ID.PanelPress, volume = 0.55, pitch = 1.42 },
	{
		at = 51.9,
		id = ID.HeavyFootsteps,
		volume = 0.2,
		pitch = 0.8,
		length = 1.5,
		fade = 0.2,
		place = DOOR,
		wayOut = false,
	},
	-- The door comes in, and it is black before it has finished.
	{ at = EVENTS.Burst, id = ID.ImpactWood, volume = 1, pitch = 0.5, place = DOOR, wayOut = false },
	{
		at = EVENTS.Burst,
		id = ID.GroundSlam,
		volume = 0.55,
		pitch = 1.1,
		length = 0.5,
		fade = 0.2,
		place = DOOR,
		wayOut = false,
	},
	{
		at = EVENTS.Burst + 0.04,
		id = ID.ZombieSnarl3,
		volume = 0.6,
		pitch = 0.86,
		length = 0.6,
		fade = 0.2,
		place = DOOR,
		wayOut = false,
	},
	-- Or the chain lets go by itself, and nobody comes in.
	{
		at = EVENTS.TorchOn + 0.7,
		id = ID.ImpactMetal,
		volume = 0.16,
		pitch = 1.5,
		place = DOOR,
		wayOut = true,
	},
	{ at = CUT, id = ID.ExplosionBoom, volume = 0.5, pitch = 0.62, length = 2.4, fade = 2 },
}

for index, at in EVENTS.Pounds do
	table.insert(
		CUES,
		{ at = at, id = ID.ImpactWood, volume = 0.6 + index * 0.1, pitch = 0.62 - index * 0.03, place = DOOR }
	)
	table.insert(CUES, { at = at, id = ID.KillThump, volume = 0.4 + index * 0.1, pitch = 0.6, place = DOOR })
end
-- A loose bulb: a tick as it goes and one as it is back.
for _, flicker in EVENTS.Flickers do
	table.insert(CUES, { at = flicker[1], id = ID.PanelPress, volume = 0.1, pitch = 1.6, place = BULB })
	table.insert(
		CUES,
		{ at = flicker[1] + flicker[2], id = ID.PanelPress, volume = 0.14, pitch = 1.85, place = BULB }
	)
end
for _, out in EVENTS.LampOut do
	table.insert(CUES, { at = out[1], id = ID.PanelPress, volume = 0.16, pitch = 0.7, place = STREET })
	table.insert(CUES, { at = out[2], id = ID.PanelPress, volume = 0.12, pitch = 1.3, place = STREET })
end
-- The houses across the road: a switch thrown somewhere down the line, four times, each lower.
for index, at in EVENTS.HousesDark do
	table.insert(CUES, {
		at = at,
		id = ID.ImpactMetal,
		volume = 0.2 + index * 0.03,
		pitch = 0.66 - index * 0.05,
		length = 0.9,
		fade = 0.6,
		place = STREET,
	})
end
-- FADING lands, and LIGHT strikes on, as they do in the main menu.
table.insert(CUES, { at = Titles.Beats.Fading, id = ID.KillThump, volume = 0.55, pitch = 0.64 })
for _, at in Titles.Beats.Strikes do
	table.insert(CUES, { at = at, id = ID.PanelPress, volume = 0.35, pitch = 1.26 })
end

local BEDS: { Bed } = {
	-- Out in it, then behind glass, then at the glass, and through an open door for a moment.
	{
		id = ID.RainLoop,
		bus = "Ambience",
		volume = {
			{ 0, 0 },
			{ 0.8, 0.5 },
			{ 3.59, 0.5 },
			{ 3.6, 0.2 },
			{ 12.8, 0.17 },
			{ 17.4, 0.08 },
			{ 29.6, 0.1 },
			{ 39.39, 0.16 },
			{ 39.4, 0.24 },
			{ 43.3, 0.34 },
			{ 45.2, 0.2 },
			{ 53.39, 0.17 },
			{ 53.4, 0.6 },
			{ CUT, 0.6 },
			{ CUT + 0.05, 0 },
		},
	},
	-- The set's own hum. It is the only thing missed when it goes.
	{
		id = ID.TeslaHum,
		volume = { { 8.15, 0 }, { 8.7, 0.045 }, { 49.8, 0.045 }, { 50.05, 0 } },
		pitch = { { 8.15, 1.5 }, { 8.7, 1.32 }, { 49.8, 1.32 }, { 50.05, 0.8 } },
		place = TV,
	},
	-- A channel with nothing on it: rain, twice as fast, is a very good static.
	{
		id = ID.RainLoop,
		volume = {
			{ 8.14, 0 },
			{ 8.15, 0.16 },
			{ 8.5, 0 },
			{ 11.89, 0 },
			{ 11.9, 0.36 },
			{ 12.89, 0.36 },
			{ 12.9, 0 },
			{ 28.59, 0 },
			{ 28.6, 0.12 },
			{ 29.59, 0.2 },
			{ 29.6, 0.4 },
			{ 30.09, 0.4 },
			{ 30.1, 0 },
		},
		pitch = { { 0, 1.95 } },
		place = TV,
	},
	-- Wally's tune, from his advert.
	{
		id = ID.MusicBox,
		volume = { { 8.5, 0 }, { 8.7, 0.17 }, { 11.7, 0.17 }, { 11.89, 0.1 }, { 11.9, 0 } },
		pitch = { { 0, 1.12 } },
		place = TV,
	},
	-- One car, coming fast. It dies where it stopped.
	{
		id = ID.EventSiren,
		volume = {
			{ EVENTS.SirenFar, 0 },
			{ EVENTS.SirenFar + 1.5, 0.035 },
			{ EVENTS.SirenNear, 0.1 },
			{ EVENTS.Crash - 0.4, 0.42 },
			{ EVENTS.Crash, 0.36 },
			{ EVENTS.SirenDies - 0.3, 0.2 },
			{ EVENTS.SirenDies, 0 },
		},
		pitch = {
			{ EVENTS.SirenFar, 1.02 },
			{ EVENTS.Crash - 0.4, 1.08 },
			{ EVENTS.Crash + 0.1, 0.9 },
			{ EVENTS.SirenDies, 0.34 },
		},
		place = STREET,
	},
	-- The lamps of a hallway that is not in this house.
	{
		id = ID.TeslaHum,
		volume = { { EVENTS.TorchOn + 0.7, 0 }, { EVENTS.Burst, 0.13 }, { CUT, 0.16 }, { CUT + 0.05, 0 } },
		pitch = { { 0, 0.92 } },
		place = DOOR,
		wayOut = true,
	},
	-- Low and far under all of it from the moment it is not only on TV.
	{
		id = ID.HorrorAmbience,
		volume = {
			{ 28.6, 0 },
			{ 33, 0.1 },
			{ 39.4, 0.2 },
			{ 43.29, 0.26 },
			{ 43.3, 0.1 },
			{ 47.6, 0.2 },
			{ 50, 0.05 },
			{ 53.39, 0.22 },
			{ CUT, 0 },
		},
		pitch = { { 0, 0.86 } },
	},
	-- The bulb, sinking.
	{
		id = ID.GeneratorRun,
		volume = {
			{ EVENTS.BulbDies[1] - 0.5, 0 },
			{ EVENTS.BulbDies[1], 0.1 },
			{ EVENTS.BulbDies[2] - 0.4, 0.07 },
			{ EVENTS.BulbDies[2], 0 },
		},
		pitch = { { EVENTS.BulbDies[1], 0.7 }, { EVENTS.BulbDies[2], 0.28 } },
		place = BULB,
	},
	-- Your own breath, once there is nothing else.
	{
		id = ID.HeavyBreathing,
		volume = {
			{ 43.6, 0 },
			{ 44.4, 0.14 },
			{ 47.6, 0.14 },
			{ 50.2, 0.36 },
			{ 53.3, 0.42 },
			{ 53.45, 0 },
		},
		pitch = { { 43.6, 1.06 }, { 50.2, 1 }, { 53.4, 1.12 } },
	},
}

-- The clock on the wall, once a second, for as long as there is nothing else to listen to.
local TICK = { id = ID.HitmarkerTick, volume = 0.13, pitch = 0.72 }

local Sounds = {}
Sounds.__index = Sounds

type Voice = { sound: Sound, cue: Cue, trim: number, began: number }
type Under = { sound: Sound, bed: Bed, trim: number, on: boolean }

export type Sounds = typeof(setmetatable(
	{} :: {
		cues: { { cue: Cue, sound: Sound, trim: number } },
		next: number,
		playing: { Voice },
		beds: { Under },
		tick: Sound,
		tickTrim: number,
		tickAt: number,
		clock: number,
		at: { [Vector3]: Attachment },
		post: Part,
		done: boolean,
	},
	Sounds
))

table.sort(CUES, function(a, b)
	return a.at < b.at
end)

-- The line through `points` at `t`: flat before the first and after the last.
local function on(points: { Point }, t: number): number
	local before = points[1]
	for _, point in points do
		if point[1] > t then
			local span = point[1] - before[1]
			local alpha = if span > 0 then math.clamp((t - before[1]) / span, 0, 1) else 1
			return before[2] + (point[2] - before[2]) * alpha
		end
		before = point
	end
	return before[2]
end

local function make(self: Sounds, name: string, id: string, bus: string?, place: Vector3?): (Sound, number)
	local sound = Instance.new("Sound")
	sound.Name = name
	sound.SoundId = id
	sound.Volume = 0
	-- In its group before it has a parent: the menu takes whatever turns up without one.
	local trim = Buses:join(sound, bus or "Effects")
	if place then
		local spot = self.at[place]
		if not spot then
			spot = Instance.new("Attachment")
			spot.Position = place
			spot.Parent = self.post
			self.at[place] = spot
		end
		sound.RollOffMode = Enum.RollOffMode.InverseTapered
		sound.RollOffMinDistance = NEAR
		sound.RollOffMaxDistance = FAR
		sound.Parent = spot
	else
		sound.Parent = SoundService
	end
	return sound, trim
end

--[[ All of them, silent. `parent` is where the film's own things are in the world: a clear
     block at the room's origin holds the places they come from. `wayOut`: the Backrooms' own film. ]]
function Sounds.new(parent: Instance, breathe: () -> (), wayOut: boolean): Sounds
	local post = Instance.new("Part")
	post.Name = "FL_IntroSounds"
	post.Anchored = true
	post.CanCollide = false
	post.CanQuery = false
	post.CanTouch = false
	post.Transparency = 1
	post.Size = Vector3.new(0.1, 0.1, 0.1)
	post.CFrame = ROOM.At
	post.Parent = parent
	local self: Sounds = setmetatable({
		cues = {},
		next = 1,
		playing = {},
		beds = {},
		tick = nil,
		tickTrim = 1,
		tickAt = 0.6,
		clock = 0,
		at = {},
		post = post,
		done = false,
	}, Sounds) :: any
	for index, cue in CUES do
		if cue.wayOut ~= nil and cue.wayOut ~= wayOut then
			continue
		end
		local sound, trim = make(self, "FL_IntroCue", cue.id, nil, cue.place)
		sound.PlaybackSpeed = cue.pitch
		table.insert(self.cues, { cue = cue, sound = sound, trim = trim })
		if index % 20 == 0 then
			breathe()
		end
	end
	for _, bed in BEDS do
		if bed.wayOut ~= nil and bed.wayOut ~= wayOut then
			continue
		end
		local sound, trim = make(self, "FL_IntroBed", bed.id, bed.bus, bed.place)
		sound.Looped = true
		table.insert(self.beds, { sound = sound, bed = bed, trim = trim, on = false })
	end
	self.tick, self.tickTrim = make(self, "FL_IntroTick", TICK.id, "Ambience", nil)
	self.tick.PlaybackSpeed = TICK.pitch
	return self
end

--[[ The film is at `t`, `dt` after the last time. The clock on the wall goes by `dt` and not
     by `t`, which stands still while the remote is waited for. ]]
function Sounds.step(self: Sounds, t: number, dt: number)
	if self.done then
		return
	end
	self.clock += dt
	if t <= IntroConfig.PressAt and self.clock >= self.tickAt then
		self.tickAt = math.max(self.tickAt + 1, self.clock)
		self.tick.Volume = TICK.volume * self.tickTrim
		self.tick.TimePosition = 0
		self.tick:Play()
	end

	while self.next <= #self.cues and self.cues[self.next].cue.at <= t do
		local due = self.cues[self.next]
		self.next += 1
		if t - due.cue.at <= LATE then
			due.sound.Volume = due.cue.volume * due.trim
			due.sound:Play()
			table.insert(self.playing, {
				sound = due.sound,
				cue = due.cue,
				trim = due.trim,
				began = self.clock,
			})
		end
	end
	for index = #self.playing, 1, -1 do
		local voice = self.playing[index]
		local length = voice.cue.length
		if length then
			local left = length - (self.clock - voice.began)
			local fade = voice.cue.fade or 0
			if left <= 0 then
				voice.sound:Stop()
				table.remove(self.playing, index)
			elseif left < fade then
				voice.sound.Volume = voice.cue.volume * voice.trim * left / fade
			end
		end
	end

	for _, under in self.beds do
		local volume = on(under.bed.volume, t)
		if volume > 0.0005 then
			under.sound.Volume = volume * under.trim
			local pitch = under.bed.pitch
			if pitch then
				under.sound.PlaybackSpeed = on(pitch, t)
			end
			if not under.on then
				under.on = true
				under.sound:Play()
			end
		elseif under.on then
			under.on = false
			under.sound.Volume = 0
			under.sound:Stop()
		end
	end
end

--[[ Every one of them gone, soon and not with a click. ]]
function Sounds.destroy(self: Sounds)
	if self.done then
		return
	end
	self.done = true
	local all = { self.tick }
	for _, due in self.cues do
		table.insert(all, due.sound)
	end
	for _, under in self.beds do
		table.insert(all, under.sound)
	end
	local info = TweenInfo.new(HUSH)
	for _, sound in all do
		if sound.IsPlaying then
			-- Out of the room, which goes now, for the moment it has left.
			sound.Parent = SoundService
			TweenService:Create(sound, info, { Volume = 0 }):Play()
			task.delay(HUSH + 0.05, sound.Destroy, sound)
		else
			sound:Destroy()
		end
	end
	table.clear(self.playing)
	self.post:Destroy()
end

return Sounds
