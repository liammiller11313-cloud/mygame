--!strict
--[[
	IntroConfig — the film a Campaign round opens with, written down as a script: what is on
	the screen and when, what is said, what goes wrong, and how long the round waits for it.

	── THE STORY ───────────────────────────────────────────────────────────────
	THE LAST QUIET NIGHT. The team is at home, on one couch, in the rain. You turn on the TV.
	An advert: Wally the Night-Light, when it gets dark he stays on. Two channels are dead. The
	news is not: stay inside, lock every door. The reporter goes quiet in the middle of a word,
	and the lamps in the house sink with her. Then it is in your own street. A siren, a crash,
	somebody standing under the street lamp, then at the glass. The door. The lamps come back for
	a moment, and then the bulb over the table dies, and with it the whole street and the TV, and
	the only thing still on in the house is Wally. You get up. A torch finds the door. Title. The
	round.

	── ONE CLOCK, WITH ONE STOP IN IT ──────────────────────────────────────────
	Every time in this file is film time, in seconds. It runs from 0 and stands still at
	PressAt, on the couch with the remote in your hand, until the player turns the TV on or
	PressWait has gone by. Everything after that is counted on from there.

	── WHO SEES IT ─────────────────────────────────────────────────────────────
	Each screen plays its own, with the team's real avatars on the couch and its own player in
	the middle. Nothing about it replicates, and nobody waits for anybody inside it: it plays
	while the round stands at its READY gate, which waits for a player who has not pressed READY
	as it always does. Skipping it costs the others nothing.
	The server only says that there is one, and gives the gate the time (Round/Campaign/Intro).
]]

local IntroConfig = {}

IntroConfig.Enabled = true

-- ── the clock ───────────────────────────────────────────────────────────────

IntroConfig.PressAt = 8 -- the clock stands still here, for the remote...
IntroConfig.PressWait = 5 -- ...this long at most, and then the thumb does it by itself
IntroConfig.Length = 58.2 -- and here it is over, the round under it

IntroConfig.Server = table.freeze({
	--[[ The gate waits this long for a screen that never says it is done: Length, PressWait, the black before it, and
	     what a slow tablet takes to build the house. ]]
	Longest = 80,
})

-- Up to three of the owner's own zombies, as plain bodies: a Folder in ReplicatedStorage (Round/Campaign/Intro).
IntroConfig.Bodies = "FL_IntroBodies"

IntroConfig.SkipHold = 0.6 -- a key or a controller's button is held for it, a finger only taps

-- ── the place ───────────────────────────────────────────────────────────────

--[[ The living room, in its own frame, in studs. The origin is on the floor in the middle of it, and the couch
     looks along -Z at the TV. So on the screen from the couch: the TV ahead, the window and the street on the
     left, the front door ahead on the right, the kitchen behind that on the right.
     Everything that has to find something in the room goes by these, and Intro/Room builds to them. ]]
IntroConfig.Room = table.freeze({
	At = CFrame.new(0, 4000, 0), -- far over every map
	Inside = Vector3.new(26, 10, 22), -- x from -13 to 13, z from -11 to 11
	Tv = Vector3.new(0, 4.2, -10.2), -- the middle of the glass, which looks along +Z
	TvSize = Vector2.new(7.2, 4.05),
	-- The top of the middle cushion: as high as a leg is from the knee down, or everybody's feet hang over the floor.
	Couch = Vector3.new(0, 1.25, 3),
	Table = Vector3.new(0, 1.5, -1.6),
	Bulb = Vector3.new(0, 7.6, -1), -- bare, on a cord, as in the main menu
	Window = Vector3.new(-13, 4.8, -2.5), -- in the left wall, 7 along Z and 5 high
	WindowSize = Vector2.new(7, 5),
	Door = Vector3.new(8.5, 0, -11), -- the front door's sill, in the TV's wall
	Wally = Vector3.new(5, 2.4, -10.1), -- on the low cabinet between the TV and the door
	Street = Vector3.new(-36, 0, -2.5), -- under the street lamp
})

-- ── the shots ───────────────────────────────────────────────────────────────

export type Shot = {
	name: string,
	from: number,
	to: number,
	eye: { Vector3 }?, -- from here to here, in the room's frame
	look: { Vector3 }?, -- at this, to this
	fov: { number }?,
	you: boolean?, -- out of your own eyes on the couch, in place of `eye`
	up: Vector3?, -- and on the way to your feet: this far from where you sat, by the end of a second
}

local V = Vector3.new

IntroConfig.Shots = table.freeze({
	-- Your house from across the road in the rain, and then its one warm window with people on a couch in it.
	{
		name = "Street",
		from = 0,
		to = 3.6,
		eye = { V(-50, 4.5, -14), V(-38, 5, -10.5) },
		look = { V(-13, 5, -3), V(-10, 4.6, -1.4) },
		fov = { 40, 26 },
	},
	-- The whole row from the side, faces and all, the rain on the window behind them.
	{
		name = "Room",
		from = 3.6,
		to = 8,
		eye = { V(9.4, 7, -6.2), V(7.8, 6.2, -5.4) },
		look = { V(-3, 2.8, 1.8), V(-1.8, 2.8, 2) },
		fov = { 50, 48 },
	},
	-- The remote in your own hand. The clock stops at the start of this one.
	{ name = "You", from = 8, to = 9.4, you = true, look = { V(0, 4.2, -10.2) }, fov = { 62 } },
	{
		name = "Advert",
		from = 9.4,
		to = 11.9,
		eye = { V(0, 4, -3.5), V(0, 4.1, -5) },
		look = { V(0, 4.2, -10.2) },
		fov = { 50 },
	},
	-- Their faces, by the light of what they are watching.
	{
		name = "Faces",
		from = 11.9,
		to = 13.9,
		eye = { V(1.5, 3.9, -8.6), V(0.5, 3.9, -8) },
		look = { V(0, 3.9, 2.8) },
		fov = { 42 },
	},
	-- From behind the couch, between two heads, and in.
	{
		name = "PushIn",
		from = 13.9,
		to = 17.4,
		eye = { V(1.5, 6.1, 6.2), V(0, 4.4, -4) },
		look = { V(0, 4.2, -10.2) },
		fov = { 50, 48 },
	},
	-- Nothing but the news, until the picture goes.
	{
		name = "Screen",
		from = 17.4,
		to = 29.6,
		eye = { V(0, 4.2, -5.9), V(0, 4.2, -6.4) },
		look = { V(0, 4.2, -10.2) },
		fov = { 55 },
	},
	-- And the power with it: their faces by a dead channel, while he calls her, and then something outside.
	{
		name = "Listening",
		from = 29.6,
		to = 32.7,
		eye = { V(-2.2, 4.4, -7.5), V(-1.6, 4.4, -6.6) },
		look = { V(0.3, 3.9, 3) },
		fov = { 40 },
	},
	-- His face, and beside it the map, red all over now: he says it to you.
	{
		name = "Warning",
		from = 32.7,
		to = 35,
		eye = { V(-0.42, 4.75, -6.85), V(-0.32, 4.78, -7.05) },
		look = { V(-0.42, 4.84, -10.2), V(-0.32, 4.84, -10.2) },
		fov = { 50 },
	},
	-- From behind them: the card on the TV, red and blue going over the walls, and then the crash.
	{
		name = "Siren",
		from = 35,
		to = 39.4,
		eye = { V(11.5, 6.5, 9.5), V(10.5, 6.3, 8.6) },
		look = { V(-4, 4, -4) },
		fov = { 58 },
	},
	-- Low, over the sill, toward the glass, and what is under the street lamp.
	{
		name = "Window",
		from = 39.4,
		to = 43.9,
		eye = { V(-5.4, 3.1, -2.5), V(-8, 3.2, -2.9) },
		look = { V(-30, 5.6, -2.9), V(-30, 6.4, -3.1) },
		fov = { 33, 36 },
	},
	{
		name = "Recoil",
		from = 43.9,
		to = 45.2,
		eye = { V(-6.4, 6.9, -6.2), V(-5.9, 6.7, -5.5) },
		look = { V(-0.2, 2.9, 2.6) },
		fov = { 52 },
	},
	{
		name = "Door",
		from = 45.2,
		to = 47.6,
		eye = { V(4.4, 4.2, -2.4), V(5.8, 4, -4.6) },
		look = { V(7.9, 4.2, -11), V(7.6, 3.9, -11) },
		fov = { 45 },
	},
	-- The main menu's own picture: a bare bulb on a cord, going out. And past it, small, the one light that does not.
	{
		name = "Bulb",
		from = 47.6,
		to = 50.2,
		eye = { V(1.4, 7, 2.3), V(1.3, 7, 1.8) },
		look = { V(0.8, 6.6, -10), V(1, 6.4, -10) },
		fov = { 52, 50 },
	},
	-- Nothing on but Wally, and you get up. Then your torch, from the window to the door.
	{
		name = "Dark",
		from = 50.2,
		to = 51,
		you = true,
		up = V(0, 0.75, -1.9),
		look = { V(3, 3.6, -11) },
		fov = { 62 },
	},
	{
		name = "Torch",
		from = 51,
		to = 53.7,
		you = true,
		up = V(0, 0.75, -1.9),
		look = { V(-13, 4.8, -2.5), V(8.5, 4.4, -11) },
		fov = { 62, 50 },
	},
	{ name = "Black", from = 53.7, to = 54.4 },
	{ name = "Title", from = 54.4, to = 57.4 },
	{ name = "Out", from = 57.4, to = 58.2 },
} :: { Shot })

-- ── what happens in the house and the street ────────────────────────────────

IntroConfig.Events = table.freeze({
	ClockMinute = 8, -- 9:58 until here, then 9:59, 10:00 at the news
	SirenFar = 30.5, -- first heard
	SirenNear = 35, -- red and blue on the walls from here
	Crash = 38, -- an orange flash through the window, the glass rattles, and something burns from then on
	SirenDies = 39.6,
	--[[ The power sags as the live picture is lost, and the house with it: from here the TV is what lights the room.
	     It comes back for the bulb's last seconds. `level` is what is left of every lamp in between. ]]
	Brownout = table.freeze({ from = 29.6, to = 47.55, level = 0.28 }),
	-- The bulb over the table goes off at each of these and is on again so many seconds after.
	Flickers = table.freeze({
		{ 38.1, 0.1 },
		{ 38.35, 0.06 },
		{ 38.8, 0.25 },
		{ 43.3, 0.12 },
		{ 45.5, 0.08 },
		{ 46.2, 0.08 },
		{ 46.9, 0.14 },
	}),
	-- The street lamp is out from and to: he stands somewhere else each time it comes back.
	LampOut = table.freeze({ { 41.2, 41.6 }, { 42.3, 43.3 } }),
	Slam = 43.3, -- at the glass, which cracks
	Pounds = table.freeze({ 45.5, 46.2, 46.9 }), -- on the front door
	BulbDies = table.freeze({ 47.9, 50 }), -- from full, through orange, to a red wire, to nothing
	HousesDark = table.freeze({ 49.2, 49.5, 49.8, 50.1 }), -- across the road, one after the other, the street lamp last
	TorchOn = 51,
	Burst = 53.4, -- the front door comes in
})

--[[ Where the one from the street stands, and from when. `Under` is under the lamp, `Lawn` halfway, `Glass` with
     both hands on the window, `Behind` in the doorway as it bursts. ]]
IntroConfig.Walker = table.freeze({
	{ at = 39, place = "Under" },
	{ at = 41.4, place = "Lawn" },
	{ at = 42.6, place = "None" },
	{ at = 43.3, place = "Glass" },
	{ at = 45.4, place = "None" },
	{ at = 53.4, place = "Behind" },
})

-- ── what is on ──────────────────────────────────────────────────────────────

--[[ The TV's own programme. `Off` is dark glass with the room in it, `Open` the line that opens to a picture,
     `Advert` Wally's, `Dead` a channel with nothing on it, `Studio` the newsreader, `Live` the reporter in the
     street, `Fallen` the same camera lying on its side, `Card` PLEASE STAND BY, `Close` the picture falling into a dot. ]]
IntroConfig.Programme = table.freeze({
	{ at = 0, show = "Off" },
	{ at = 8.15, show = "Open" },
	{ at = 8.5, show = "Advert", channel = "03" },
	{ at = 11.9, show = "Dead", channel = "05" },
	{ at = 12.4, show = "Dead", channel = "08" },
	{ at = 12.9, show = "Studio", channel = "11" },
	{ at = 21.3, show = "Live", channel = "11" },
	{ at = 28.6, show = "Fallen", channel = "11" },
	{ at = 29.6, show = "Dead", channel = "11" },
	{ at = 30.1, show = "Studio", channel = "11" },
	{ at = 35.6, show = "Card", channel = "11" },
	{ at = 49.8, show = "Close" },
	{ at = 50.2, show = "Off" },
})
IntroConfig.Lunge = 27.5 -- in the live picture, one of them reaches the camera

-- ── what is said ────────────────────────────────────────────────────────────

export type Line = {
	id: string,
	at: number,
	to: number, -- the caption goes here, and the voice is hurried to have finished by then
	who: string,
	voice: string, -- AudioTextToSpeech's VoiceId
	text: string, -- %s is the map's name as it is said (Places)
	cut: boolean?, -- broken off at `to`, in the middle of the word
}

-- Every line has a caption. The voice is Roblox's own speech, and a film without it is the same film, read.
IntroConfig.Lines = table.freeze({
	{
		id = "advert",
		at = 8.6,
		to = 11.8,
		who = "TV",
		voice = "9",
		text = "Wally the Night-Light! When it gets dark, he stays on.",
	},
	{
		id = "news",
		at = 13.2,
		to = 16.7,
		who = "NEWSREADER",
		voice = "3",
		text = "We're breaking into tonight's programs with news from %s.",
	},
	{
		id = "inside",
		at = 16.9,
		to = 21.2,
		who = "NEWSREADER",
		voice = "3",
		text = "Police say stay inside, and lock every door. Dana is there. Dana?",
	},
	{
		id = "sick",
		at = 21.6,
		to = 26.2,
		who = "DANA",
		voice = "4",
		text = "Nobody will say what this is. They look sick, and they don't stop.",
	},
	{ id = "back", at = 26.4, to = 27.9, who = "DANA", voice = "4", text = "Hey! Stay back!", cut = true },
	{ id = "dana", at = 30.6, to = 32.5, who = "NEWSREADER", voice = "3", text = "Dana? ... Dana?" },
	{
		id = "outside",
		at = 32.8,
		to = 35.6,
		who = "NEWSREADER",
		voice = "3",
		text = "If you can hear me, don't go outside. Do not",
		cut = true,
	},
} :: { Line })

-- FIND THE WAY OUT has no street to light and no police: people open a door at home and are gone.
IntroConfig.WayOutLines = table.freeze({
	inside = "People are going missing in their own homes. Dana is at one now. Dana?",
	sick = "They opened this door, and they were gone. It should be a closet.",
	back = "Wait. The lights in there...",
	outside = "If you can hear me, don't open that door. Do not",
})

IntroConfig.Words = table.freeze({
	Time = "9:58 PM", -- typed in the corner of the first shot
	Night = "THE LAST QUIET NIGHT",
	Press = "TURN ON THE TV",
	Skip = "SKIP",
	-- Under the title on a FIND THE WAY OUT map, which has no towers; everywhere else it is CampaignConfig.Copy.ModeLine.
	WayOutLine = "Turn on the lights. Open the exit door. Get out.",
	Show = "COUNTY NEWS",
	Breaking = "BREAKING NEWS",
	Headline = "STAY INSIDE. LOCK YOUR DOORS.",
	HeadlineWayOut = "PEOPLE ARE GOING MISSING AT HOME",
	Live = "LIVE",
	Card = "PLEASE STAND BY",
	NoSignal = "NO SIGNAL",
	Advert = "WALLY THE NIGHT-LIGHT",
	AdvertLine = "WHEN IT GETS DARK, HE STAYS ON",
})

-- How a map's name is said and shown on the news, by its id in MapConfig, and what runs along the foot of the picture there.
IntroConfig.Places = table.freeze({
	Zombieville = table.freeze({
		said = "Zombieville",
		ticker = { "ROADS OUT OF ZOMBIEVILLE ARE CLOSED", "SCHOOLS CLOSED UNTIL FURTHER NOTICE" },
	}),
	Clinton = table.freeze({
		said = "Clinton",
		ticker = { "CLINTON HOSPITAL ASKS VISITORS TO STAY AWAY", "BUSES IN CLINTON HAVE STOPPED" },
	}),
	Crossroads = table.freeze({
		said = "Crossroads",
		ticker = { "THE BRIDGE AT CROSSROADS IS CLOSED", "CROSSROADS WITHOUT POWER SINCE NINE" },
	}),
	Backrooms = table.freeze({
		said = "all over the county",
		ticker = { "CHECK YOUR CLOSETS. DO NOT GO IN.", "NOBODY HAS COME BACK OUT" },
	}),
})
IntroConfig.Ticker = table.freeze({ "BLACKOUTS EXPECTED TONIGHT", "NIGHT-LIGHTS SOLD OUT IN EVERY STORE" })

return table.freeze(IntroConfig)
