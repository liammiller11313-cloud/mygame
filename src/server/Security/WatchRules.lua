--!strict
--[[
	WatchRules — the numbers of Security/MoveWatch, which looks at how the bodies of players move.

	They lie on the server and nowhere else. A number a client can read is a number a cheat stays one below.

	── TWO SWITCHES ────────────────────────────────────────────────────────────
	`Enabled` false: nobody is looked at, nothing is written down, nothing costs anything. `Act` false: it looks and
	writes into the Watchbook, and moves nobody. That is how it goes out first, for a week of real people with real
	connections; the owner's page of the day says what it would have done. When that week shows nobody honest in the
	book, Act = true is all there is to change.

	── WHICH WAY THEY LEAN ─────────────────────────────────────────────────────
	To the player's side, every one of them. A cheat who stays just under all this has won a fifth more speed. Somebody
	honest who is called a cheat has lost their evening. So before a number here is made tighter, run watch_honest and
	watch_lines, and look at what real days say.
]]

local WatchRules = {}

-- The whole of it, on or off.
WatchRules.Enabled = true
-- Whether what was noticed is put right as well: back to where they last stood, and after OutAfter times out.
WatchRules.Act = false

-- ── how often ───────────────────────────────────────────────────────────────

-- Seconds between two looks at one body. Each is a ray or two.
WatchRules.Every = 0.15
-- What is remembered of somebody's way, in seconds.
WatchRules.Remember = 8

-- ── when nobody is accused ──────────────────────────────────────────────────

--[[ A frame of the server longer than this, or frames of `SlowFrame` on average, and the server is the one that is
     late: what came in meanwhile is looked at as if it had come at once. Everybody starts anew after it. ]]
WatchRules.Hitch = 0.4
WatchRules.SlowFrame = 0.12
WatchRules.HitchRest = 1.5
--[[ After somebody else had the body (thrown, carried, seated, held at a ledge, put down): so long until it is theirs
     beyond doubt. Their own machine hears of the change a moment later than this server does. ]]
WatchRules.Rest = 0.75
--[[ And for so long after that it may still turn up near where it was taken from, as if it had not heard, with so much
     of the time it stood there to its credit. ]]
WatchRules.BeforeLasts = 3
WatchRules.BeforeAt = 2
-- A body that has just been made: the map may still be on its way to them (SurvivorService's _holdUntilReady).
WatchRules.NewBody = 3
--[[ Whoever was thrown goes on through the air at the speed they were thrown with. Until they have had a floor under
     them, and for no longer than this, nothing they do counts. The highest throw there is comes down in half of it. ]]
WatchRules.ThrownMost = 6

-- ── how fast legs are ───────────────────────────────────────────────────────

--[[ WalkSpeed is the server's own word (SurvivorService._computeWalkSpeed), with everything in it: running, limping,
     adrenaline, the gun, the walrus, a drag. When it falls, their machine hears of it later and has run on. ]]
WatchRules.SpeedLasts = 1.5
-- And never less than this: down, or slowed to nothing, a body is still pushed about by a horde.
WatchRules.SpeedLeast = 12
--[[ A slide goes by GameConfig.Slide.SpeedMax while WalkSpeed says crouch, and on in the air for a moment. So long
     after the last one it still counts. ]]
WatchRules.SlideLasts = 1.2

-- ── Fast ────────────────────────────────────────────────────────────────────

--[[ Two things have to be true at once. Of the last `Window` seconds, the whole way they have gone is longer than
     legs could have made it, by `Share` and `Spare` studs: that is what a line that hangs never does, because a body
     that stood for four seconds has four seconds of walking to its credit. And of the last `Lately` seconds, `Quick`
     were spent faster than `QuickAt` times what they may: that is what a body never does that jumps back and forth
     between where the server thought it was going and where it really was. ]]
WatchRules.Fast = table.freeze({
	Window = 6,
	-- Of a hang that had begun before it so many seconds are added to it.
	Owed = 5,
	-- And a body may take so long to glide to where it is after one.
	MakesUp = 1.5,
	Share = 1.2,
	Spare = 14,
	Lately = 2,
	Quick = 1,
	QuickAt = 1.3,
	-- A look after a longer gap than this says nothing about speed.
	LongLook = 0.5,
})

-- ── Far ─────────────────────────────────────────────────────────────────────

--[[ Between two looks so many studs. Then it is asked whether they could have walked there: from anywhere they were
     in the last seconds, in the time since. A body that stood still for five seconds could be 150 studs on, and is
     believed, unless its player was heard from meanwhile (see Heard). ]]
WatchRules.Far = table.freeze({
	Step = 25,
	Share = 1.15,
	Spare = 18,
	--[[ Going so fast by its own speed as well, it did not jump, it was flung: two bodies that got into each other come
	     apart like that, now and then, in every game on Roblox. Nothing is said of it once in `FlungAgain` seconds. More
	     often it is written down under a name of its own (Watchbook, Flung), because a changed client can do it to
	     somebody else, with a loose thing it has given a speed, and nobody is ever put out for it. ]]
	Flung = 0.6,
	FlungAgain = 20,
	-- Up as high as this is a jump and no way they have gone.
	Hop = 8,
})

--[[ While a player's messages come in one right after the other (shots, reloads, a key), their line does not hang, and a
     body that stands still meanwhile stands still. It takes several: a poor line lets one through now and then and brings
     no body with it. What came in last does not count: when a hang is over everything arrives at once, and the messages
     may be a little ahead of the body. ]]
WatchRules.Heard = table.freeze({
	Many = 4,
	Long = 1,
	-- No more than so many seconds between two of them.
	Gap = 0.7,
	NotLast = 1.5,
	Spare = 0.75,
})

-- ── Air ─────────────────────────────────────────────────────────────────────

--[[ In the air is: nothing solid within a body's length under them and none beside them, so whoever climbs, leans or
     stands on an edge is not. After `Most` seconds of that everybody is coming down, however hard they jumped: in the
     last second by a good deal more than `Fall` studs. A body that hangs there, or drifts straight on, is what a dead line
     looks like: it counts after `Still` seconds with messages coming in (Heard), and after `Silent` without any. That is
     ten minutes and not less: a phone that was put away in the middle of a jump hangs there for as long as Roblox keeps
     its place, and whoever sends nothing has nothing of it. ]]
WatchRules.Air = table.freeze({
	Most = 2.2,
	Fall = 20,
	-- So many looks of the last second in which it did something of its own, as it had in the one before.
	Doings = 3,
	Still = 2.5,
	Silent = 600,
	Below = 8,
	-- And so far to each side (see onEdge).
	Edge = 1.8,
	Beside = Vector3.new(5, 9, 5),
	--[[ Higher over a floor than their legs and so many studs are, for `Low` seconds, with `LowDoings` looks in which
	     they did something new one after the other, and all of it within `Bob` studs up and down: nobody stands, hops or falls like that. ]]
	Legs = 1.5,
	Low = 3,
	LowDoings = 12,
	Bob = 3,
	--[[ Whoever is excused for what a Tool of their own does to them (excuse's `own`) is asked only whether they come down:
	     after so many looks of at least `Most` seconds, or so many shots a second apart while they are quite still. ]]
	OwnDoings = 8,
	OwnShots = 6,
	--[[ How long a body has to hang or drift with messages coming in. (`Still` is how old the last of them may be.) A line
	     that brings a place only once a second seems to hang for two and a half when it stops for one more. ]]
	Hangs = 3.5,
})

-- ── Wall ────────────────────────────────────────────────────────────────────

--[[ From one look to the next past something of the map that stands still, with no way round it that is short enough to
     have been taken meanwhile. Only on a line that has been even for a while and in a look in which they did something
     new, only on the level or upwards (whoever falls through a floor has not got it yet), and only if they are still on the other side a moment later. ]]
WatchRules.Wall = table.freeze({
	Least = 0.5,
	Rise = 4,
	Drop = -2,
	-- A gap longer than this in what the body does is a line that hangs, and so long after one nothing counts.
	Gap = 0.6,
	Even = 1.5,
	-- In the middle of one at a look, they are asked about for so long.
	Within = 1.2,
	-- So long after it they are still on the other side; and after this long nobody asks any more.
	Sure = 0.6,
	Forget = 15,
	-- So many studs more in a look than they can go is a leap: the end of a hang.
	Leap = 2,
	-- And a change of their speed between two looks by so much of what they may is a jerk, which ends a short one.
	Swing = 0.8,
	-- What is added to the time they had, because a packet can be late, and to the way.
	Late = 0.15,
	Spare = 2,
	-- A way round is looked for in squares of this size, on no more than so many of them, with no more rays than this.
	Cell = 2,
	Longest = 24,
	Rays = 360,
})

-- ── what is done about it, once Act is true ─────────────────────────────────

--[[ After so many times in one round they are out of it, the way LEAVE MATCH does it. (They can take part in the next
     one.) To be banned is a person's decision and never this file's. ]]
WatchRules.OutAfter = 5
-- How long the server keeps a body it has put back, for the place to reach its player.
WatchRules.Keep = 0.5

return WatchRules
