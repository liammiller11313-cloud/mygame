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
	Four things have a recording of their own, and are rows of AudioConfig.Film, which has how
	loud each is: the siren, the crash, the hands on the window and the fist on the door. All the
	rest is other cues' samples out of AudioConfig, at another pitch and cut to length;
	docs/AUDIO_NEEDED.md says which recordings would do the most for it. What is
	outside or at the door comes from there: its Sound is out in the room, loud from everywhere
	in it, and only the side it comes from changes with the camera. Rain and the clock's room
	are on the AMBIENCE slider and everything else on SOUND EFFECTS.

	── WHAT TIGHTENS IT ────────────────────────────────────────────────────────
	Three times something grows under the picture and stops before the thing it was growing for:
	a low note and a pulse from the first word of the news until Dana's camera falls, and then
	nothing but rain and static, for "Dana?" to be said into; the pulse again from the last
	words on the TV to the crash; strings and a heart at the window, gone a third of a second
	before the hands hit the glass. A bang is as loud as what was there before it is quiet.
	So nothing before the slam is louder than it is, and nothing is ever over a voice: while
	somebody speaks, all of this together stays at less than half of them.

	── A RECORDING THAT IS NOT GIVEN OUT ───────────────────────────────────────
	Whether Roblox gives the game one of those four is known by the moment it is wanted, about half
	a minute after it was asked for: it has been refused (Util/SoundStandIn), or it is not here. Then
	its row's stand-in is played, and what that was made of before is as loud as it was: a cue that
	is `beside` a row says how loud it is while the recording is there, and otherwise it has its own
	loudness, and a bed that is `without` a row is heard only when that one's is not. It is asked once
	for each, so nothing changes in the middle of a siren.

	At the end, however it comes, they all go in a fifth of a second.
]]

local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AudioConfig = require(Shared.Config.AudioConfig)
local IntroConfig = require(Shared.Config.IntroConfig)

local Buses = require(script.Parent.Parent.Parent.Audio.Buses)
local Titles = require(script.Parent.Titles)

local ID = AudioConfig.Id
local FILM = AudioConfig.Film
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
	--[[ Which recording: an id, or a row of AudioConfig (Film, or UI for what the menus have as well), which has its
	     own loudness, height and length. `volume` and `pitch` are then what share of those it is. ]]
	id: string?,
	row: any?,
	volume: number,
	pitch: number,
	-- What it is beside, and how loud it is while that is there: 0 for not at all.
	beside: { row: any, volume: number }?,
	-- Seconds of it that are wanted, by the ear, and how many of those fade.
	length: number?,
	fade: number?,
	place: Vector3?,
	-- Only behind this door: true for the Backrooms' own, which opens by itself onto a hallway, false for the street's.
	wayOut: boolean?,
}
type Point = { number }
type Bed = {
	id: string?,
	row: any?,
	volume: { Point },
	pitch: { Point }?,
	-- Only where this row's recording is not to be had.
	without: any?,
	bus: string?,
	place: Vector3?,
	wayOut: boolean?,
}

local GROANS = { ID.ZombieGroan3, ID.ZombieGroan2, ID.ZombieGroan4 }

-- Where everything that grows at the window stops: long enough before the hands to be heard as nothing.
local HELD = EVENTS.Slam - 0.35
-- When the camera is down and the news has lost her.
local GONE = 28.6

--[[ Two thumps, low, the second softer: a heart. Each time sooner after the last, at the window and again in the dark:
     when, and how loud. ]]
local HEART = {
	{ 39.8, 0.12 },
	{ 40.85, 0.15 },
	{ 41.7, 0.18 },
	{ 42.35, 0.2 },
	{ 50.35, 0.16 },
	{ 51.15, 0.17 },
	{ 51.85, 0.18 },
	{ 52.45, 0.2 },
	{ 52.95, 0.22 },
}

local CUES: { Cue } = {
	-- The remote, and a tube that has been cold all day.
	{ at = IntroConfig.PressAt + 0.05, id = ID.PanelPress, volume = 0.5, pitch = 1.12 },
	{ at = 8.15, id = ID.KillThump, volume = 0.16, pitch = 0.6, place = TV },
	{ at = 8.17, id = ID.TeslaCharge, volume = 0.05, pitch = 1.7, length = 0.7, fade = 0.5, place = TV },
	-- Channels going by.
	{ at = 11.9, id = ID.PanelPress, volume = 0.24, pitch = 1.22 },
	{ at = 12.4, id = ID.PanelPress, volume = 0.24, pitch = 1.22 },
	{ at = 12.9, id = ID.PanelPress, volume = 0.24, pitch = 1.22, length = 0.25, fade = 0.1 },
	-- The news's own few notes, over one low drum: quick, because he does not wait for them.
	{ at = 12.92, id = ID.KillThump, volume = 0.26, pitch = 0.55, length = 0.38, fade = 0.28, place = TV },
	{ at = 12.92, id = ID.PanelSolved, volume = 0.22, pitch = 0.67, length = 0.35, fade = 0.25, place = TV },
	{ at = 13.03, id = ID.PanelSolved, volume = 0.18, pitch = 0.67, length = 0.35, fade = 0.25, place = TV },
	{ at = 13.14, id = ID.PanelSolved, volume = 0.17, pitch = 0.89, length = 0.9, fade = 0.8, place = TV },
	-- She has run here: a breath, before she has a word.
	{
		at = 21.32,
		id = ID.Gasp,
		volume = 0.13,
		pitch = 1.22,
		length = 0.42,
		fade = 0.15,
		place = TV,
		wayOut = false,
	},
	-- The street, live, out of a small speaker.
	{
		at = 21.5,
		id = ID.ZombieHorde,
		volume = 0.06,
		pitch = 0.85,
		length = 5.6,
		fade = 1.5,
		place = TV,
		wayOut = false,
	},
	{
		at = IntroConfig.Lunge,
		id = ID.ZombieSnarl2,
		volume = 0.34,
		pitch = 1.04,
		length = 1,
		fade = 0.3,
		place = TV,
		wayOut = false,
	},
	-- (Nothing is there in the closet: a lamp clicks where she was.)
	{
		at = IntroConfig.Lunge,
		id = ID.TeslaEmpty,
		volume = 0.12,
		pitch = 0.8,
		length = 0.2,
		fade = 0.1,
		place = TV,
		wayOut = true,
	},
	{ at = 28.5, id = ID.ImpactConcrete, volume = 0.34, pitch = 0.82, place = TV },
	{ at = 28.62, id = ID.ImpactGlass, volume = 0.1, pitch = 1.5, place = TV },
	-- The power sinks, softly, into the quiet after her, and at the end of it comes back for a moment.
	{ at = EVENTS.Brownout.from, id = ID.KillThump, volume = 0.16, pitch = 0.46, place = BULB },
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
	-- He has said her name and waits, and somebody answers, a long way down the line. It is not Dana. It is over before
	-- he says her name again.
	{
		at = 31.27,
		id = GROANS[2],
		volume = 0.08,
		pitch = 0.7,
		length = 0.63,
		fade = 0.33,
		place = TV,
		wayOut = false,
	},
	-- (In the Backrooms' film nobody has seen anything yet: something breathes.)
	{
		at = 31.27,
		id = ID.HeavyBreathing,
		volume = 0.09,
		pitch = 0.62,
		length = 0.63,
		fade = 0.33,
		place = TV,
		wayOut = true,
	},
	-- And he breathes in, before he says it to you.
	{ at = 32.5, id = ID.Gasp, volume = 0.09, pitch = 0.86, length = 0.34, fade = 0.15, place = TV },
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
	{ at = EVENTS.Crash, row = FILM.Crash, volume = 1, pitch = 1, place = STREET },
	{
		at = EVENTS.Crash,
		id = ID.ImpactMetal,
		volume = 0.6,
		pitch = 0.55,
		place = STREET,
		beside = { row = FILM.Crash, volume = 0 },
	},
	{
		at = EVENTS.Crash + 0.09,
		id = ID.ImpactGlass,
		volume = 0.34,
		pitch = 0.66,
		place = STREET,
		beside = { row = FILM.Crash, volume = 0 },
	},
	-- Your own window, which rattles with it.
	{ at = EVENTS.Crash + 0.05, id = ID.ImpactGlass, volume = 0.14, pitch = 1.6, place = WINDOW },
	{
		at = EVENTS.Crash + 0.5,
		id = ID.ImpactMetal,
		volume = 0.16,
		pitch = 0.8,
		place = STREET,
		beside = { row = FILM.Crash, volume = 0 },
	},
	{ at = EVENTS.Crash + 0.25, id = ID.Gasp, volume = 0.2, pitch = 1.08 },
	-- Somebody out there.
	{ at = 40.1, id = GROANS[1], volume = 0.14, pitch = 0.8, length = 1.6, fade = 0.7, place = STREET },
	{ at = 41.9, id = GROANS[2], volume = 0.26, pitch = 0.78, length = 1, fade = 0.4, place = WINDOW },
	-- The one bang of the film: hands on glass, and everybody's breath. Those that come after it are below.
	{ at = EVENTS.Slam, row = FILM.Window, volume = 1, pitch = 1, place = WINDOW },
	{
		at = EVENTS.Slam,
		id = ID.KillThump,
		volume = 0.8,
		pitch = 0.5,
		place = WINDOW,
		beside = { row = FILM.Window, volume = 0.45 },
	},
	{
		at = EVENTS.Slam,
		id = ID.BluntFlesh,
		volume = 0.5,
		pitch = 0.7,
		place = WINDOW,
		beside = { row = FILM.Window, volume = 0 },
	},
	-- (The pane cracks. The stand-in is this very sound.)
	{
		at = EVENTS.Slam + 0.02,
		id = ID.ImpactGlass,
		volume = 0,
		pitch = 1.1,
		place = WINDOW,
		beside = { row = FILM.Window, volume = 0.22 },
	},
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

for _, beat in HEART do
	table.insert(
		CUES,
		{ at = beat[1], id = ID.KillThump, volume = beat[2], pitch = 0.5, length = 0.3, fade = 0.15 }
	)
	table.insert(CUES, {
		at = beat[1] + 0.19,
		id = ID.KillThump,
		volume = beat[2] * 0.65,
		pitch = 0.45,
		length = 0.3,
		fade = 0.15,
	})
end
-- The link to her goes for a moment, and takes her voice with it (Intro/Voice): a wire touching something.
for _, gap in IntroConfig.LinkBreaks do
	table.insert(CUES, {
		at = gap.at,
		id = ID.TeslaEmpty,
		volume = 0.1,
		pitch = 1.5,
		length = gap.long + 0.05,
		fade = 0.05,
		place = TV,
	})
end
-- He goes on at the window: the same bang again, each a little lower as well as softer, or it is a machine.
for index, bang in EVENTS.Bangs do
	table.insert(CUES, {
		at = bang.at,
		row = FILM.Window,
		volume = bang.hard,
		pitch = 1 - index * 0.04,
		place = WINDOW,
	})
	table.insert(CUES, {
		at = bang.at,
		id = ID.KillThump,
		volume = 0.7 * bang.hard,
		pitch = 0.5,
		place = WINDOW,
		beside = { row = FILM.Window, volume = 0.3 * bang.hard },
	})
end
-- And at the door, where each is harder than the last.
for index, at in EVENTS.Pounds do
	table.insert(CUES, {
		at = at,
		row = FILM.Door,
		volume = 0.67 + index * 0.11,
		pitch = 1.05 - index * 0.05,
		place = DOOR,
	})
	table.insert(CUES, {
		at = at,
		id = ID.KillThump,
		volume = 0.4 + index * 0.1,
		pitch = 0.6,
		place = DOOR,
		beside = { row = FILM.Door, volume = 0.2 + index * 0.06 },
	})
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
table.insert(CUES, { at = Titles.Beats.Fading, row = AudioConfig.UI.Slam, volume = 1, pitch = 1 })
for _, at in Titles.Beats.Strikes do
	table.insert(CUES, { at = at, row = AudioConfig.UI.TubeStrike, volume = 1, pitch = 1 })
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
			{ EVENTS.Slam - 0.01, 0.24 },
			{ EVENTS.Slam, 0.34 },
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
			-- (It only sinks from her camera to his "Dana?", or there would be no quiet to say it into.)
			{ 29.6, 0.2 },
			{ 30.09, 0.12 },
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
	-- One car, coming fast. It is loudest as it hits, and in a tenth of a second there is nothing left of it.
	{
		row = FILM.Siren,
		volume = {
			{ EVENTS.SirenFar, 0 },
			-- (Not before the first "Dana?" has had its quiet.)
			{ EVENTS.SirenFar + 0.8, 0.01 },
			{ EVENTS.SirenFar + 1.6, 0.08 },
			{ EVENTS.SirenNear, 0.24 },
			{ EVENTS.Crash - 0.4, 1 },
			{ EVENTS.Crash, 0.9 },
			{ EVENTS.Crash + 0.12, 0 },
		},
		pitch = {
			{ EVENTS.SirenFar, 0.99 },
			{ EVENTS.Crash - 0.4, 1.05 },
			{ EVENTS.Crash, 1.05 },
			{ EVENTS.Crash + 0.12, 0.7 },
		},
		place = STREET,
	},
	-- Without that recording: the siren of the events, bent down until it dies where the car stopped.
	{
		id = ID.EventSiren,
		without = FILM.Siren,
		volume = {
			{ EVENTS.SirenFar, 0 },
			-- (Not before the first "Dana?" has had its quiet.)
			{ EVENTS.SirenFar + 0.8, 0.004 },
			{ EVENTS.SirenFar + 1.6, 0.035 },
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
	-- Low and far under all of it, from the first word of the news. It climbs under all he says, while the rain goes back.
	{
		id = ID.HorrorAmbience,
		volume = {
			{ 13.2, 0 },
			{ 15, 0.07 },
			{ 21.3, 0.13 },
			{ GONE - 0.05, 0.15 },
			{ GONE, 0 },
			{ 31.6, 0 },
			{ 33, 0.08 },
			{ 39.4, 0.18 },
			{ HELD - 0.05, 0.22 },
			{ HELD, 0 },
			{ EVENTS.Slam, 0 },
			{ EVENTS.Slam + 0.1, 0.1 },
			{ 47.6, 0.2 },
			{ 50, 0.05 },
			{ 53.39, 0.22 },
			{ CUT, 0 },
		},
		pitch = { { 0, 0.86 } },
	},
	-- A pulse under her that hurries as she does, and again from his last words to the crash.
	{
		id = ID.BuildupPulse,
		volume = {
			{ 21.4, 0 },
			{ 23, 0.05 },
			{ 26.3, 0.12 },
			{ GONE - 0.05, 0.2 },
			{ GONE, 0 },
			{ 34.2, 0 },
			{ 35.6, 0.08 },
			{ EVENTS.Crash - 0.05, 0.24 },
			{ EVENTS.Crash, 0 },
		},
		pitch = { { 21.4, 0.88 }, { 26.3, 1 }, { GONE, 1.2 }, { 34.2, 0.92 }, { EVENTS.Crash, 1.22 } },
	},
	-- Her breath, under her words and between them.
	{
		id = ID.HeavyBreathing,
		volume = { { 21.7, 0 }, { 21.9, 0.06 }, { 26.2, 0.09 }, { 27.4, 0.12 }, { 28.4, 0 } },
		pitch = { { 21.7, 1.22 }, { 28.4, 1.4 } },
		place = TV,
		wayOut = false,
	},
	-- In the house she has not run, and only breathes once she has looked in. Then she is not there.
	{
		id = ID.HeavyBreathing,
		volume = { { 24.5, 0 }, { 26.3, 0.04 }, { IntroConfig.Lunge - 0.05, 0.05 }, { IntroConfig.Lunge, 0 } },
		pitch = { { 24.5, 1.15 }, { IntroConfig.Lunge, 1.3 } },
		place = TV,
		wayOut = true,
	},
	-- At the window: drawn tighter, and let go of before anything has happened.
	{
		id = ID.CreepyStrings,
		volume = { { 39.6, 0 }, { 41.2, 0.06 }, { HELD - 0.05, 0.2 }, { HELD, 0 } },
		pitch = { { 39.6, 0.94 }, { HELD, 1.12 } },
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

--[[ The clock on the wall, once a second, for as long as there is nothing else to listen to: its tick, and its tock.
     (The lobby's clock is the same one, from close by.) ]]
local CLOCK = {
	{ row = AudioConfig.UI.ClockTick, volume = 0.45, pitch = 1 },
	{ row = AudioConfig.UI.ClockTickFinal, volume = 0.26, pitch = 1 },
}

local Sounds = {}
Sounds.__index = Sounds

type Voice = { sound: Sound, volume: number, length: number?, fade: number, began: number }
type Under = { sound: Sound, bed: Bed, trim: number, on: boolean }

export type Sounds = typeof(setmetatable(
	{} :: {
		cues: { { cue: Cue, sound: Sound, trim: number } },
		next: number,
		playing: { Voice },
		beds: { Under },
		ticks: { { sound: Sound, trim: number } },
		ticked: number,
		tickAt: number,
		clock: number,
		at: { [Vector3]: Attachment },
		-- The first Sound of each row of AudioConfig.Film, to ask by, and whether its recording came, once that was asked.
		first: { [any]: Sound },
		-- Which of them have been fetched.
		here: { [any]: boolean },
		came: { [any]: boolean },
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

--[[ Is that row's own recording here? Answered when it is first wanted, and it stays with that. A Sound that is not
     loaded by then will not be heard in time, whatever the reason. ]]
local function came(self: Sounds, row: any): boolean
	local known = self.came[row]
	if known == nil then
		local first = self.first[row]
		known = row.refused == nil and (self.here[row] == true or first ~= nil and first.IsLoaded)
		self.came[row] = known
	end
	return known
end

local function make(
	self: Sounds,
	name: string,
	from: { id: string?, row: any? },
	bus: string?,
	place: Vector3?
): (Sound, number)
	local sound = Instance.new("Sound")
	sound.Name = name
	sound.SoundId = if from.row then from.row.id else from.id or ""
	if from.row and not self.first[from.row] then
		self.first[from.row] = sound
	end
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
		ticks = {},
		ticked = 0,
		tickAt = 0.6,
		clock = 0,
		at = {},
		first = {},
		here = {},
		came = {},
		post = post,
		done = false,
	}, Sounds) :: any
	for index, cue in CUES do
		if cue.wayOut ~= nil and cue.wayOut ~= wayOut then
			continue
		end
		local sound, trim = make(self, "FL_IntroCue", cue, nil, cue.place)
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
		local sound, trim = make(self, "FL_IntroBed", bed, bed.bus, bed.place)
		sound.Looped = true
		table.insert(self.beds, { sound = sound, bed = bed, trim = trim, on = false })
	end
	for index, half in CLOCK do
		local sound, trim = make(self, "FL_IntroTick", half, "Ambience", nil)
		self.ticks[index] = { sound = sound, trim = trim }
	end
	-- A Sound may be fetched only when it is played, and `came` asks before that. So these are asked for now.
	for row, sound in self.first do
		task.spawn(function()
			-- (It throws where it cannot run at all. Then the Sound itself says whether it is there.)
			pcall(function()
				ContentProvider:PreloadAsync({ sound }, function(_content: string, status: any)
					if status == Enum.AssetFetchStatus.Success then
						self.here[row] = true
					end
				end)
			end)
		end)
	end
	return self
end

--[[ How loud a cue is, how much of it there is and how many seconds of that fade, by the ear. Its Sound is made
     ready for it: a row whose recording did not come is played with its stand-in. ]]
local function ready(self: Sounds, cue: any, sound: Sound): (number, number?, number)
	local row = cue.row
	if not row then
		local beside = cue.beside
		local volume = if beside and came(self, beside.row) then beside.volume else cue.volume
		return volume, cue.length, cue.fade or 0
	end
	-- (One that was refused has its stand-in's values in it already.)
	local say = if came(self, row) then row else row.standIn or row
	if sound.SoundId ~= say.id then
		sound.SoundId = say.id
	end
	local pitch = say.pitchMin * cue.pitch
	sound.PlaybackSpeed = pitch
	-- AudioConfig counts in seconds of the recording.
	return say.volume * cue.volume, say.length and say.length / pitch, (say.fadeOut or 0) / pitch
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
		self.ticked += 1
		local half = (self.ticked - 1) % #CLOCK + 1
		local tick = self.ticks[half]
		local volume, length, fade = ready(self, CLOCK[half], tick.sound)
		tick.sound.Volume = volume * tick.trim
		tick.sound.TimePosition = 0
		tick.sound:Play()
		if length then
			-- (A recording of a clock may go on ticking. One is wanted.)
			local loud = volume * tick.trim
			table.insert(
				self.playing,
				{ sound = tick.sound, volume = loud, length = length, fade = fade, began = self.clock }
			)
		end
	end

	while self.next <= #self.cues and self.cues[self.next].cue.at <= t do
		local due = self.cues[self.next]
		self.next += 1
		if t - due.cue.at <= LATE then
			local volume, length, fade = ready(self, due.cue, due.sound)
			if volume > 0 then
				due.sound.Volume = volume * due.trim
				due.sound:Play()
				table.insert(self.playing, {
					sound = due.sound,
					volume = volume * due.trim,
					length = length,
					fade = fade,
					began = self.clock,
				})
			end
		end
	end
	for index = #self.playing, 1, -1 do
		local voice = self.playing[index]
		local length = voice.length
		if length then
			local left = length - (self.clock - voice.began)
			local fade = voice.fade
			if left <= 0 then
				voice.sound:Stop()
				table.remove(self.playing, index)
			elseif left < fade then
				voice.sound.Volume = voice.volume * left / fade
			end
		end
	end

	for _, under in self.beds do
		local bed = under.bed
		local volume = on(bed.volume, t)
		local row = bed.row
		if volume > 0.0005 and (row or bed.without) and came(self, row or bed.without) == (row == nil) then
			volume = 0
		end
		if row then
			volume *= row.volume
		end
		if volume > 0.0005 then
			under.sound.Volume = volume * under.trim
			local pitch = bed.pitch
			if pitch then
				under.sound.PlaybackSpeed = on(pitch, t) * (if row then row.pitchMin else 1)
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
	local all = {}
	for _, tick in self.ticks do
		table.insert(all, tick.sound)
	end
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
