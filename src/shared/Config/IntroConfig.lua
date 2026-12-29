--!strict
--[[
	IntroConfig — the film a Campaign round opens with, written down as a script: what is on
	the screen and when, what is said, what goes wrong, and how long the round waits for it.

	── THE STORY ───────────────────────────────────────────────────────────────
	THE LAST QUIET NIGHT. The team is at home, on one couch, in the rain. You turn on the TV.
	An advert: Wally the Night-Light, when it gets dark he stays on. Two channels are dead. The
	news is not: stay inside, lock your doors. The reporter goes quiet in the middle of a word,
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

--[[ What somebody gets who has never finished a round (server/Round/FirstRound). They have come to shoot zombies, and
     the film is the longest thing between PLAY NOW and the first of them. One of three words, and it changes nothing
     for anybody who has a round behind them:

       "Film"     the film, as everybody has it
       "BigSkip"  the film, and SKIP is large and lit, at the top of the picture, from its first second to its last
       "Later"    no film. Their first round starts at the READY gate, and they have the film with the next Campaign
                  round after one they have finished. In a team where somebody else has it still to see they see it
                  with them all the same: the gate waits for that one either way, and it is better than a page.

     In Studio, FL_DebugTest "Intro:BigSkip" plays it with the large SKIP to whoever is there. ]]
IntroConfig.FirstRound = "BigSkip"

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
	-- From behind the couch, between two heads and over any helmet, and in.
	{
		name = "PushIn",
		from = 13.9,
		to = 17.4,
		eye = { V(1.6, 6.7, 6.2), V(0, 4.4, -4) },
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
	-- Toward the glass, as high as an eye is, over the plant on the sill: what is under the street lamp, and what
	-- burns behind him.
	{
		name = "Window",
		from = 39.4,
		to = 44.4,
		eye = { V(-5.4, 4.3, -2.5), V(-8, 4.2, -2.9) },
		look = { V(-30, 5.3, -2.9), V(-30, 5.7, -3.1) },
		fov = { 33, 36 },
	},
	{
		name = "Recoil",
		from = 44.4,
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
	--[[ And he goes on beating on it: when, and how hard beside the first. Never evenly, each weaker than the last, and
	     all of them while the picture still has him in it (the shot Window). ]]
	Bangs = table.freeze({ { at = 43.85, hard = 0.5 }, { at = 44.2, hard = 0.36 } }),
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

--[[ Who says it, by the number Roblox gives each of its voices (AudioTextToSpeech.VoiceId). This is the one place they
     stand in: the test switch Voices plays them one after another through the film's own TV, and whoever sounds most like
     a person is written here.
       1 British man      2 British woman     3 American man       4 American woman     5 American man, the second
       6 American woman, the second           7 Australian man     8 Australian woman   11 the narrator
     9 and 10 are robots on purpose, so nobody has one. The advert is the first voice in the film: somebody cheerful, who
     is not one of the two on the news. ]]
IntroConfig.Voices = table.freeze({
	Newsreader = "3",
	Dana = "4",
	Advert = "6",
})

export type Line = {
	id: string,
	at: number,
	to: number, -- the caption goes here, and so does the voice, wherever it has got to
	who: string,
	voice: string,
	room: string, -- where the microphone is: "Studio", "Street", or "Tape" for one with no room round it
	text: string, -- %s is the map's name as it is said (Places)
	-- What is said when it is a recording of a person (AudioConfig.IntroVoice), who cannot say the name of every map.
	recorded: string?,
	cut: boolean?, -- broken off at `to`, in the middle of the word
	-- What the voice is given in place of `text` where a line is cut: the sentence to its end. A voice that is given only
	-- half of one comes to the end of it and stops by itself, and that is nobody being cut off.
	whole: string?,
	-- Said in one breath with the line of this id, which is right before it: one request, and the voice carries on over
	-- the full stop as a person's does. Each still has its own caption at its own time.
	breath: string?,
	-- The line of this id said again, out of the same request, with an act of its own.
	same: string?,
	pitch: number?, -- semitones off the voice's own
	speed: number?, -- 1 is the voice's own. It is never slower than this, and faster where the time is short.
	--[[ How it is acted: { share of the line said, how high and fast, how loud }, a line from point to point. A voice that is
	     at one height from its first word to its last is what a machine sounds like. ]]
	act: { { number } }?,
}

--[[ Every line has a caption, and the caption says what the voice says. The voice is Roblox's own speech, or a recording,
     and a film without either is the same film, read.
     A voice says about 14.5 letters in a second, and a full stop takes as long as four of them. What does not fit is
     hurried, so a line that is written longer than its time sounds rushed. ]]
IntroConfig.Lines = table.freeze({
	-- The last cheerful thing in the film.
	{
		id = "advert",
		at = 8.6,
		to = 11.8,
		who = "TV",
		voice = IntroConfig.Voices.Advert,
		room = "Tape",
		text = "Wally the Night-Light! When it gets dark, he stays on!",
		pitch = 1.5,
		act = { { 0, 1.02, 1 }, { 0.4, 1.03, 1 }, { 0.6, 0.99, 0.95 }, { 1, 1.02, 1 } },
	},
	-- He has read the news for twenty years, and this he does not read: he has just been handed it, and tells it.
	{
		id = "news",
		at = 13.2,
		to = 15.95,
		who = "NEWSREADER",
		voice = IntroConfig.Voices.Newsreader,
		room = "Studio",
		text = "Okay, uh... this just came in from %s.",
		recorded = "Okay, uh... this just came in.",
		pitch = -0.5,
		speed = 1.05, -- the last word of the two is her name, and the time has to be long enough for it
		act = { { 0, 0.985, 0.9 }, { 0.2, 1, 1 }, { 1, 0.995, 1 } },
	},
	-- And then it is about somebody he knows: it sinks, and only her name goes up.
	{
		id = "inside",
		at = 16.05,
		to = 21.2,
		who = "NEWSREADER",
		voice = IntroConfig.Voices.Newsreader,
		room = "Studio",
		breath = "news",
		text = "Police say stay inside, lock your doors. We've got Dana out there. Dana?",
		pitch = -0.5,
		speed = 1,
		act = {
			{ 0, 0.995, 1 },
			{ 0.35, 0.985, 1 },
			{ 0.62, 0.965, 0.9 },
			{ 0.85, 0.955, 0.8 },
			{ 1, 0.99, 0.9 },
		},
	},
	-- She has been running. Every sentence starts higher than the last, and faster.
	{
		id = "sick",
		at = 21.6,
		to = 26.2,
		who = "DANA",
		voice = IntroConfig.Voices.Dana,
		room = "Street",
		text = "I don't know what this is. They look sick, and they... they just don't stop.",
		pitch = 0.5,
		speed = 1.06,
		act = {
			{ 0, 0.98, 0.85 },
			{ 0.35, 1, 0.95 },
			{ 0.5, 0.985, 0.85 },
			{ 0.65, 1.02, 1 },
			{ 1, 1.05, 1.1 },
		},
	},
	-- Not to us. She begs, which is what somebody does who is afraid and not angry, and is gone in the middle of it.
	{
		id = "back",
		at = 26.4,
		to = 27.9,
		who = "DANA",
		voice = IntroConfig.Voices.Dana,
		room = "Street",
		text = "No! No, please! Get",
		whole = "No! No, please! Get back! Get back!",
		cut = true,
		pitch = 1,
		speed = 1.1,
		act = { { 0, 1.05, 1.2 }, { 0.25, 1.06, 1.25 }, { 0.4, 1.01, 1.05 }, { 1, 1.07, 1.3 } },
	},
	-- A question to her. Then he waits, and what answers is not Dana (Intro/Sounds).
	{
		id = "dana",
		at = 30.6,
		to = 31.35,
		who = "NEWSREADER",
		voice = IntroConfig.Voices.Newsreader,
		room = "Studio",
		text = "Dana?",
		pitch = -0.5,
		speed = 0.9,
		act = { { 0, 1.02, 0.95 }, { 1, 1.02, 0.95 } },
	},
	-- Not a question any more: lower, softer, to himself.
	{
		id = "danaAgain",
		same = "dana",
		at = 31.9,
		to = 32.55,
		who = "NEWSREADER",
		voice = IntroConfig.Voices.Newsreader,
		room = "Studio",
		text = "Dana?",
		pitch = -0.5,
		speed = 0.9,
		act = { { 0, 0.95, 0.6 }, { 1, 0.93, 0.5 } },
	},
	-- Close to the microphone, and to you: slow and quiet, and quicker only at the end, when the picture goes.
	{
		id = "outside",
		at = 32.8,
		to = 35.6,
		who = "NEWSREADER",
		voice = IntroConfig.Voices.Newsreader,
		room = "Studio",
		text = "Listen to me, please. If it knocks, do not open the",
		whole = "Listen to me, please. If it knocks, do not open the door.",
		cut = true,
		pitch = -1,
		speed = 0.96,
		act = { { 0, 0.975, 0.85 }, { 0.3, 0.97, 0.85 }, { 0.65, 0.99, 1 }, { 1, 1.03, 1.15 } },
	},
} :: { Line })

--[[ FIND THE WAY OUT has no street to light and no police: people open a door at home and are gone. (A recording of one of
     these goes by its id with WayOut behind it: AudioConfig.IntroVoice.) ]]
IntroConfig.WayOutLines = table.freeze({
	inside = "People are just gone, right out of their own homes. Dana's in one now. Dana?",
	sick = "So they opened this door, and... they were gone. This should be a closet.",
	back = "Wait. The lights",
	outside = "Listen to me, please. If it knocks, don't open the",
	-- In place of the news, whose %s is for a town.
	news = "Okay, uh... it's all over the county now.",
})
--[[ And what else is different about them. She is in a quiet house and has not run: she says it low, to the door more than
     to us, and she is gone in the middle of it. ]]
IntroConfig.WayOutHow = table.freeze({
	sick = { pitch = 0, speed = 1, act = { { 0, 0.98, 0.8 }, { 0.5, 0.97, 0.75 }, { 1, 0.98, 0.8 } } },
	back = {
		to = IntroConfig.Lunge,
		whole = "Wait. The lights are going out.",
		pitch = 0,
		speed = 1,
		act = { { 0, 1, 0.8 }, { 0.35, 0.98, 0.75 }, { 1, 1.01, 0.8 } },
	},
	outside = { whole = "Listen to me, please. If it knocks, don't open the door." },
})

--[[ The link to Dana goes for less than a tenth of a second at each of these: her voice drops out, there is a crackle, and
     the picture tears (`tear`, how much, 0 to 1). ]]
IntroConfig.LinkBreaks = table.freeze({
	{ at = 22.95, long = 0.08, tear = 0.4 },
	{ at = 24.6, long = 0.07, tear = 0.35 },
	{ at = 27.15, long = 0.09, tear = 0.6 },
})

IntroConfig.Words = table.freeze({
	Time = "9:58 PM", -- typed in the corner of the first shot
	Night = "THE LAST QUIET NIGHT",
	Press = "TURN ON THE TV",
	Skip = "SKIP",
	-- On the large one, for a key or a button, which is held (SkipHold).
	SkipHeld = "HOLD TO SKIP",
	-- Under the title on a FIND THE WAY OUT map, which has no towers; everywhere else it is CampaignConfig.Copy.FilmLine.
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
