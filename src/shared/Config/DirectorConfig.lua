--!strict
--[[
	DirectorConfig — the pacing brain's tuning.

	The AI Director is what separates this from a wave shooter. It does not spawn
	enemies on a timer; it watches how hard the team is being pressed, and then
	deliberately backs off so that the next horde lands on a team that has had
	just enough time to relax. The rhythm is the product.

	The cycle: Relax -> BuildUp -> SustainPeak -> PeakFade -> Relax
]]

local Enums = require(script.Parent.Parent.Enums)

local DirectorConfig = {}

--[[
	Intensity is a 0-1 per-survivor number tracking how rough the last few seconds
	have been. It rises from damage taken, being pinned, and infected crowding
	you; it falls off on its own. The Director reads the TEAM's peak intensity.
]]
DirectorConfig.Intensity = table.freeze({
	DecayPerSecond = 0.055,

	DamageTakenWeight = 0.011, -- per point of damage
	IncapWeight = 0.45,
	PinnedWeight = 0.30,
	ProximityWeight = 0.020, -- per infected inside ProximityRadius, per second
	ProximityRadius = 30,
	LowHealthWeight = 0.12, -- per second while below the hurt threshold
	KillRelief = 0.004, -- killing things feels good; it calms the read slightly

	PeakThreshold = 0.80, -- crossing this forces SustainPeak
	RelaxThreshold = 0.14, -- falling under this allows Relax to end
})

--[[ How long the Director will hold each pacing state. Minimums exist so a state
     cannot flicker; maximums stop a cautious team from stalling out forever. ]]
DirectorConfig.Pacing = table.freeze({
	[Enums.PacingState.Relax] = { min = 22, max = 45 },
	[Enums.PacingState.BuildUp] = { min = 14, max = 90 },
	[Enums.PacingState.SustainPeak] = { min = 5, max = 18 },
	[Enums.PacingState.PeakFade] = { min = 6, max = 14 },
})

--[[ Common infected population, per pacing state. `target` is how many the
     Director wants alive; it trickles toward that number rather than dumping. ]]
DirectorConfig.Population = table.freeze({
	[Enums.PacingState.Relax] = { target = 4, spawnInterval = 6.0, batchSize = 1 },
	[Enums.PacingState.BuildUp] = { target = 18, spawnInterval = 2.2, batchSize = 3 },
	[Enums.PacingState.SustainPeak] = { target = 46, spawnInterval = 0.55, batchSize = 7 },
	[Enums.PacingState.PeakFade] = { target = 8, spawnInterval = 5.0, batchSize = 1 },
})

--[[
	What a wave is made of in Classic and Campaign: quiet, a warning, a wall, clearing up, calm. See
	Director/WaveShape, which reads it. Seconds, unless it says otherwise.

	A wave may have a `shape` of its own on its row in GameModeConfig.Waves, which goes before what is written here.
]]
DirectorConfig.WaveShape = table.freeze({
	-- The quiet a wave opens with, and the shorter one where two walls have to fit.
	StalkMin = 6,
	StalkMax = 10,
	StalkMid = 7.5,
	Walkers = 2, -- the most that are about in it
	WalkerEvery = 3,

	Warn = 3.5, -- from the howl to the first of them
	HowlFrom = 130, -- studs, at most; the howl is heard to about 500
	HoldMost = 10, -- how long a team that is down, badly hurt or still busy with the last wall is waited for
	HurtAt = 0.8, -- badly hurt: 1 is the whole team at the game's own line for hurt
	Eased = 0.7, -- and when it has been waited for in vain, how much of a wall it gets
	BusyAt = 0.4, -- it is busy with this much of what the wave lets be up at once

	SurgeEvery = 22, -- a wall for each of these in a wave of Classic's: one, two from wave 9 on
	SurgeMost = 12, -- a wall that is still coming by then has no more to send
	WallLeast = 4, -- bodies
	WallWide = 30, -- studs round the one place they come from
	OpenWays = 2, -- of eight, that have to be free for OpenFar studs there: a street has two, a yard with no gate none
	OpenFar = 24,
	Places = 4, -- the most that are looked at for one that is as open as that
	WallFurthest = 150, -- studs from the nearest survivor
	Room = 1.3, -- how far over the wave's own number of bodies a wall may go
	--[[ And the most that may be up at once, by how many are playing: one alone is never met by more than he can turn
	     round for. It was fourteen while a round to any head was a body less, and that was more than anybody alone got
	     through; with guns that need two or three it has to be five, coming two at a time and not as a crowd. ]]
	MostUp = table.freeze({ 5, 38, 52, 60, 60, 60, 60, 60 }),
	Batch = 5,
	BatchEvery = 0.3,
	BatchAlone = 2,
	BatchEveryAlone = 0.7,
	BossFirst = 40, -- seconds, at most, that a team is given with a boss who is up before the next wall is begun
	MissedMost = 3, -- bodies in a row that find no room there, before it is another place
	WayTries = 4, -- places on that side that are asked whether anybody can walk from them

	ClearedAt = 2, -- so many left count as none
	ClearMost = 10,
	LullMin = 4,
	AgainMin = 3, -- the quiet before the second wall
	AgainMax = 5,
	NeedsLeft = 12, -- no wall is begun that the wave has no time for
	-- Campaign's three last waves are one fight: two walls, two and three, and hardly a breath between them. Nobody is
	-- waited for as long, or let off part of a wall: the way out is a clock.
	Finale = table.freeze({ Stalk = 4, Hold = 4, SurgeEvery = 20, ClearMost = 7, Lull = 2, Again = 1.5 }),
	-- Five and more meet the roster's ceiling, not the wave's: no more fit on the map at once, so they come for longer
	-- and more often. Eight still get about a quarter less than the drip sent them, which was full from horn to horn;
	-- to make that up the quiet would have to go.
	Big = table.freeze({ From = 5, SurgeEvery = 17, SurgeMost = 15, ClearMost = 6 }),
	CalledFor = 12, -- a noise this long before a wave begins brings its first wall at once

	--[[
		How many bodies a wave is worth, for each second of it: at full strength, times what the wave's own two scales
		come to (their product to the power of `Steep`), times `Team` by headcount. Fitted to what the drip really sent
		over whole rounds before this (eleven of them, one to eight players), so that a round is worth the same money
		and XP. (It was 2.2 a second then. Three quarters of that since the guns kill no longer with one round to any
		head: see GameModeConfig's SHARE.) It rose far less from wave to wave than the scales say, because the team's own speed was what held it
		up, and the last wave's long minutes were never worth as much as a short wave's: past LongFrom seconds each
		counts for LongWorth of one.
		Three and four get about a tenth more than the drip sent them. A wall from one side is a kinder thing than a
		drip from everywhere, and kindest to a team that can face it together: with the same bodies four players went
		down half as often as before, and each of them less often than one of two.
	]]
	BodiesPerSecond = 1.25, -- it was 1.65: a quarter less, for the specials who do get hold of somebody now (alpha 79y)
	Steep = 0.35,
	Team = table.freeze({ 0.13, 0.45, 0.85, 1.15, 1.25, 1.38, 1.5, 1.6 }),
	LongFrom = 60,
	LongWorth = 0.4,

	--[[ How much longer the next special is waited for in a wave with a shape, by how many are playing. It was up to
	     1.75 for two versions, to keep them as few as they were before the shape: one a wave for a team of three, and
	     three or four grabs in a whole round. That was a boring round (alpha 79y). Somebody alone still gets a little
	     more time. ]]
	SpecialWait = table.freeze({ 1.2, 1.1, 1, 1, 1, 1, 1, 1 }),
	--[[ THE FALSE ALARM. The howl goes up, and nothing comes; the wall lands when somebody has said that it was
	     nothing. Often enough to be told about and rare enough that a howl is still believed. Not in the boss waves,
	     nor in a wave with a shape of its own. ]]
	Fake = table.freeze({
		FromWave = 6, -- in Campaign; Classic's sixth is too short for one (NeedsLeft), so there it is from the ninth on
		Chance = 0.35, -- of a wave that may
		Most = 2, -- a round
		NothingMin = 14,
		NothingMax = 20,
		HoldMost = 4, -- and then it has been quiet for long enough
		NeedsLeft = 36, -- seconds of wave
		NotIn = table.freeze({ [8] = true, [11] = true, [15] = true }),
	}),
})

--[[ Where a spawn is allowed to appear. Getting this right is most of what makes
     a Director feel fair: enemies must arrive from somewhere plausible, never
     materialise in your field of view. ]]
DirectorConfig.Spawning = table.freeze({
	--[[
		One line in the server log per wave, saying what that wave asked for, what
		it got, and what stopped the rest.

		On by default while the game is in testing, and it is one print per wave
		rather than one per body — a whole fifteen-minute round is about twenty
		lines. The expensive diagnostics in this system are already conditional;
		this one is cheap enough not to be.

		It exists because "the zombie spawning is a bit bugged" is not something
		anybody can act on, and every part of the answer is already being counted
		— the placement search names the rule that rejected each candidate, the
		Director tallies starvation and crowding — and then thrown away at the
		next warning interval without ever being lined up against the wave it
		belonged to. See DirectorService:_reportWave.
	]]
	Trace = true,
	MinDistanceFromSurvivor = 45,
	MaxDistanceFromSurvivor = 190,
	--[[
		How far ABOVE OR BELOW the nearest survivor a body may be placed.

		The distance band is a sphere, so without this a point ninety studs up and
		a hundred and fifty out is a legal spawn — and on a city map that is a
		roof. Players looked up and saw zombies standing in the air, and those
		bodies then spent the whole maroon window failing to find a way down while
		counting against the population the Director is allowed.

		Relative to the survivor rather than absolute, so it costs nothing on a
		vertical map: a team on a rooftop finale gets rooftop spawns, because the
		rule follows them. Twenty-five studs is somewhere between one and two
		storeys — enough for a zombie to come down the stairs of the building you
		are about to enter, far short of the top of it.

		This is a cheap stand-in for the real question, which is "can a body walk
		from here to the team". A raycast cannot answer that — the roof of a low
		shed reads exactly like a street — and the honest fix for the rest of it is
		FL_SpawnNode parts, which are a person answering it directly.

		── AND IT IS THE WRONG SHAPE INDOORS ───────────────────────────────────
		Every sentence above was written against a city map, where a roof is far
		enough up that twenty-five studs excludes it. Indoors the relationship
		inverts: a Backrooms ceiling is perhaps twelve studs over your head, so
		its ROOF is comfortably INSIDE this band — and inside the 43.75 that pass
		three relaxes it to. The one number written to keep bodies off roofs does
		not see an interior roof at all.

		Raising it is not the answer and neither is lowering it: a mezzanine and a
		roof sit at the same height and this number cannot tell them apart. See
		OVERHEAD COVER in SpawnPlacement, which asks a question that can —
		"is the team under something, and is this candidate under it too" — and
		costs one ray only on the maps where the answer is interesting.
	]]
	MaxHeightFromSurvivor = 25,
	MinFlowAhead = -40, -- may spawn slightly behind the team
	MaxFlowAhead = 240, -- but mostly ahead of them
	RequireOutOfSight = true,
	--[[ Side to side, and as wide as the widest picture on an ordinary monitor, or
	     a zombie appears at the very edge of it: FIELD OF VIEW at 90 and four more
	     for a sprint is 125 across. At 70, where that setting starts, the same
	     monitor shows 102, which was already past the 100 this used to be; an iPad
	     shows 86. A phone held sideways or a wider monitor passes it only with the
	     setting near its end. ]]
	SightCheckFovDegrees = 125,
	MaxSpawnAttempts = 24,
	--[[ How far above the ground point the old headroom ray looked. Kept for
	     that check; the real clearance test is now SpawnVolume, which measures
	     the body's whole box rather than a line above its feet. ]]
	SpawnGroundClearance = 3,

	--[[
		The box a standing infected occupies, at scale 1, in studs.

		Width x height x depth, measured from the greybox rig PlaceholderFactory
		builds: an upper torso 1.70 wide over a 1.50 lower torso, plus arms, is
		about 3 across at the shoulders, and a rig stands about 5.2 tall. Depth is
		the shallowest axis and is what decides whether a body fits against a
		wall.

		Narrower than the rig's true arm span on purpose. An arm clipping a
		doorframe for one frame as the body starts walking is nothing; a TORSO
		inside a wall is a zombie that never gets out, and the torso is what this
		is protecting. Testing the full span would reject most doorways.

		Scaled per kind by InfectedConfig's `scale`, which is what makes a Tank
		at 2.35 need a genuinely different opening from a Common — the old single
		3-stud constant said they were the same, and a Tank is over eleven studs
		tall.
	]]
	SpawnBodySize = Vector3.new(3.0, 5.2, 2.4),

	--[[ Shrink applied to that box before testing, as a fraction. Roblox's
	     GetPartBoundsInBox tests axis-aligned BOUNDING boxes, which for a rotated
	     or angled part is larger than the part — so without a little slack the
	     test rejects legal ground next to any wall that is not axis-aligned. ]]
	SpawnBodyTolerance = 0.12,
	VisibilityGracePeriod = 0.4, -- newly spawned infected ignore sight briefly
})

--[[ Specials are gated by a shared timer so you never eat two Chargers at once,
     and by pacing so they arrive during pressure rather than during a lull. ]]
DirectorConfig.Specials = table.freeze({
	BaseInterval = 26,
	IntervalJitter = 10,
	MinIntervalBetweenAny = 7,
	MaxAliveTotal = 3,
	RelaxMultiplier = 2.2, -- specials come far less often while relaxing
	PeakMultiplier = 0.55,
	MinFlowBeforeFirst = 120, -- give the team a moment before the first one
	-- From this wave on two of them come together at least this often, whatever mood the round is in.
	PairFrom = 6,
	PairLeast = 0.35,
	--[[ While a boss is up who has to be stood against, this much of what a wave lets be alive at once, and the next one
	     is waited for so many times as long: he is the fight. That is none beside the first Tank and one beside the
	     later ones. ]]
	WithBoss = 0.34,
	WithBossWait = 1.6,
	SameAgain = 0.35, -- how likely the kind that came last is to come next, against its own odds
})

--[[ Bosses are placed by flow distance, not by timer, so every playthrough of a
     map has a Tank roughly where the map was designed for one. ]]
DirectorConfig.Bosses = table.freeze({
	TankFlowInterval = 1400, -- studs of progress between Tank opportunities
	TankFlowJitter = 350,
	WitchFlowInterval = 900,
	WitchFlowJitter = 400,
	MinSurvivorsAliveForTank = 2,
	TankHealthPerExtraSurvivor = 0.0, -- kept flat; scaling is done via count
})

--[[ Panic events: an alarmed door, a lift, a car alarm. A scripted, bounded
     horde on top of whatever the Director is already doing. ]]
DirectorConfig.PanicEvent = table.freeze({
	WaveCount = 3,
	WaveSize = 22,
	WaveInterval = 9,
	Duration = 45,
	SpawnRadius = 150,
	-- For one alone it only fills up to this many, whatever else is about. An awake Witch calls one every twenty seconds.
	MostUpAlone = 7,
})

--[[ The Director also decides what you find. A team that is hurting finds pills;
     a team that is fine finds ammo. This is the quietest and most effective
     difficulty adjustment in the whole design. ]]
DirectorConfig.ItemPlacement = table.freeze({
	--[[
		Whether the Director puts WEAPONS on the map's item pads.

		Off. The shop sells guns and melee, and a rifle lying in a doorway
		undercuts the thing the player just spent Dollars on — it makes buying a
		primary a choice about impatience rather than a choice about money, and
		it makes the pad you walk past the reason you never went back to the shop.

		The consumables stay, and they are the reason the pads exist at all.
		Medkits, pills and throwables are the Director's quietest difficulty
		adjustment: a team that is hurting finds pills in the next room. That
		mechanic is about the FIGHT and has nothing to do with the economy, so
		nothing about the shop argues with it.

		Turning this back on restores the original cascade exactly, including
		hand-authored FL_Slot pads that name a weapon slot.
	]]
	PlaceWeapons = false,

	BaseHealthItemChance = 0.30,
	HurtTeamHealthItemBonus = 0.45, -- added when the team average is low
	BaseThrowableChance = 0.35,
	BasePillChance = 0.45,
	MinItemsPerSection = 2,
	MaxItemsPerSection = 5,

	--[[
		How much of the route one restock section covers, in studs of flow.

		A section is what a restock fills: the pads in one top-level model of
		the map, which on a hand-built map is one area (a building and its yard,
		a stretch of street). Min/MaxItemsPerSection above are per section.

		TagMap puts every pad it writes into ONE folder, FL_Nodes, all along the
		route. As one section that was two to five items for the entire map,
		shuffled over all of its pads, so most of a restock landed nowhere near
		the team. So a container whose pads stretch
		further along the route than about one and a half of these, and that
		holds more pads than MaxItemsPerSection, is cut into stretches of about
		this length, each its own section: TagMap's pads along Crossroads'
		812-stud route make about five.

		160 is about the length of one hand-built area. A restock reaches the
		stretch each survivor is in and the one either side of it, counted in
		stretches rather than studs (LevelService:restockItems says why), so
		this length also sets how far along the route a restock reaches: a
		team at the spawn gets the first two stretches, about 320 studs.
		A container stays one section, exactly as before, when its pads fit
		inside 240 studs of route, and also when there are no more of them than
		MaxItemsPerSection, however the route bends through it: one restock can
		fill them all. A map with no route (everything at flow 0) is never cut.
		Make it huge to turn the cutting off.
	]]
	ItemSectionSpan = 160,

	--[[
		The pads the game lays itself, near a survivor spawn that has none to
		speak of.

		On Zombieville the first pad TagMap placed is 468 studs along the route,
		so a team that had just spawned had nothing to pick up anywhere near it,
		and neither did a survivor who came back at a breather, which in Classic
		is at the spawn. A map like that now gets `Count` pads of the game's own
		as it loads (Level/StartPads), on open floor round the spawn or, with none,
		on the best there is. They restock as one more section, on top of whatever
		the map's own pads get.

		MinNear        a map with this many of its own pads near the spawn has
		               answered for itself, and nothing is added. Two, because
		               Wally takes a pad near the start every round (one 80 to 160
		               studs along, or the nearest thing to it) and nothing else
		               is ever put on it: one is his and one is the team's. With
		               one near pad three rounds in four open with nothing in
		               reach. With two it is about one in twenty, when the restock's
		               roll all lands on other pads of that stretch, and asking for
		               three would put the game's own on a quarter of the maps that
		               do well enough without. Measured with the real restock over
		               120 made-up maps with Crossroads' length of route.
		FarFromSpawn   how near a pad has to be to count: within this of where the
		               team starts, along the route and as the crow flies, whichever
		               is the longer. 160 is one restock stretch (ItemSectionSpan)
		               and the far end of the band Wally and the first light tower
		               are put in: the game's own measure, three times over, of a
		               short walk from the start.
		Lofty          and no more than this over the floor the team starts on, or
		               over the route beside it: up on a roof or a ceiling it is
		               nobody's. A survivor takes a thing from up to ten studs away
		               (GameConfig.Interaction.PickupRange), measured from three
		               over their own floor, so past 8 only somebody right under it
		               could reach. The Backrooms' ceiling is about 12.
		Count          how many are laid. A restock rolls two to five a section, so
		               four take nearly all of any roll and still read as a few
		               things on the ground rather than a shop.
		Nearest        no pad is laid closer than this to any spot a survivor
		               spawns on, so nobody arrives standing in a medkit.
		Closest        nor, where a start has no room for that (a tower top, a
		               closet), closer than this: a survivor and an item, two studs
		               each side of their middles, still do not touch.
		Furthest       nor further than this from the first of them. Every pad is
		               then in sight of the spawn or a few steps from it, and out
		               of the way of the first light tower, which is never put
		               within 50 studs.
		Apart          and never closer to each other.

		Folder and Tag are what they are found by. The tag is not FL_ItemSpawn on
		purpose: Wally, the light towers, their puzzles and the sleeper nests all
		look for that one, and none of them may have these.
	]]
	SpawnPads = table.freeze({
		Enabled = true,
		MinNear = 2,
		FarFromSpawn = 160,
		Lofty = 8,
		Count = 4,
		Nearest = 12,
		Closest = 4,
		Furthest = 45,
		Apart = 16,
		Folder = "FL_SpawnPads",
		Tag = "FL_SpawnPad",
	}),
})

--[[ Difficulty presets scale damage and population without touching the tuning
     above, so "Advanced" stays recognisably the same game as "Normal". ]]
DirectorConfig.Difficulty = table.freeze({
	Easy = { infectedDamage = 0.5, populationScale = 0.7, friendlyFire = 0.0, specialInterval = 1.4 },
	Normal = { infectedDamage = 1.0, populationScale = 1.0, friendlyFire = 0.25, specialInterval = 1.0 },
	Advanced = { infectedDamage = 2.0, populationScale = 1.3, friendlyFire = 0.6, specialInterval = 0.8 },
	Expert = { infectedDamage = 5.0, populationScale = 1.5, friendlyFire = 1.0, specialInterval = 0.65 },
})

DirectorConfig.DefaultDifficulty = "Normal"

--[[
	TEMPERAMENT — the reason two rounds of the same map never play the same.

	The pacing machine above is deterministic: given the same intensity it makes
	the same decision every time. That is correct for readability and wrong for
	replay value, because a team that plays a map twice learns exactly when the
	pressure comes and stops being afraid of it.

	So the Director rolls a TEMPERAMENT at the start of each round, and a lighter
	MOOD at the start of each wave. Neither changes what the Director is willing
	to do — it still refuses to spawn in your field of view, still backs off when
	the team is hurt, still respects the wave budget — only how it leans inside
	those rules. The result is a Director that is unpredictable without ever
	being unfair, which is the only kind of unpredictability worth having.

	Every field is a MULTIPLIER on something the wave already decided, and the
	bands are deliberately narrow. A temperament that doubled the horde would not
	read as personality, it would read as the difficulty changing at random.
]]
export type Temperament = {
	id: string,
	displayName: string,
	weight: number, -- relative odds of being rolled

	population: number, -- multiplier on the common-infected target
	spawnRate: number, -- multiplier on how fast they arrive
	specialRate: number, -- multiplier on the gap between specials
	burstiness: number, -- 0 steady stream, 1 arrives in clumps

	pairChance: number, -- odds two specials are sent together
	flankChance: number, -- odds a group spawns BEHIND the team instead of ahead
}

DirectorConfig.Temperaments = {
	{
		-- The default read of the pacing machine, with no lean at all. Kept in
		-- the pool so that "normal" is a thing a round can actually roll.
		id = "Measured",
		displayName = "Measured",
		weight = 22,
		population = 1.0,
		spawnRate = 1.0,
		specialRate = 1.0,
		burstiness = 0.35,
		pairChance = 0.10,
		flankChance = 0.20,
	},
	{
		-- Long quiet, then everything at once. The most frightening one to play
		-- against, because the silence stops being reassuring.
		id = "Patient",
		displayName = "Patient",
		weight = 18,
		population = 1.1,
		spawnRate = 0.72,
		specialRate = 1.25,
		burstiness = 0.85,
		pairChance = 0.25,
		flankChance = 0.30,
	},
	{
		-- Never stops. Fewer at a time, but the stream does not end, so nobody
		-- gets the ten seconds they need to heal.
		id = "Relentless",
		displayName = "Relentless",
		weight = 18,
		population = 0.92,
		spawnRate = 1.35,
		specialRate = 0.85,
		burstiness = 0.12,
		pairChance = 0.15,
		flankChance = 0.25,
	},
	{
		-- Specials over commons. Punishes a team that has stopped watching each
		-- other and rewards one that holds a tight formation.
		id = "Stalker",
		displayName = "Stalker",
		weight = 14,
		population = 0.8,
		spawnRate = 0.9,
		specialRate = 0.6,
		burstiness = 0.4,
		pairChance = 0.45,
		flankChance = 0.5,
	},
	{
		-- Bodies. Enormous crowds, almost no specials — the wave that makes a
		-- shotgun feel like the correct answer to everything.
		id = "Swarm",
		displayName = "Swarm",
		weight = 14,
		population = 1.35,
		spawnRate = 1.15,
		specialRate = 1.5,
		burstiness = 0.7,
		pairChance = 0.05,
		flankChance = 0.35,
	},
	{
		-- Changes its mind constantly. Rolls a fresh mood far more often than the
		-- others, so it never settles into a rhythm you can read.
		id = "Erratic",
		displayName = "Erratic",
		weight = 14,
		population = 1.0,
		spawnRate = 1.0,
		specialRate = 0.9,
		burstiness = 0.6,
		pairChance = 0.3,
		flankChance = 0.45,
	},
} :: { Temperament }

--[[ The per-wave mood sits on top of the round's temperament, and is much
     narrower — it is the difference between two waves of the same round, not
     between two rounds. ]]
DirectorConfig.Mood = table.freeze({
	PopulationJitter = 0.18, -- +/- fraction
	SpawnRateJitter = 0.22,
	SpecialRateJitter = 0.25,
	-- Erratic rerolls mid-wave; everything else holds its mood for the wave.
	ErraticRerollSeconds = 22,
})

--[[
	SKILL READ — a slow measure of how well the team is actually handling itself,
	separate from the fast intensity signal.

	Intensity answers "is this moment rough". This answers "are these players
	good", and they are genuinely different questions: a strong team can sit at
	low intensity all round because they are killing things before the pressure
	lands, and the Director should notice that and push rather than concluding
	the wave is going fine.

	Deliberately slow and tightly bounded, because a difficulty that visibly
	chases the player's performance feels like being punished for playing well.
]]
DirectorConfig.Skill = table.freeze({
	Window = 45, -- seconds of history the read is built from
	KillsPerSecondBaseline = 1.6, -- what an average team clears
	DamageTakenBaseline = 12, -- per survivor per minute
	MaxBoost = 0.28, -- most a strong team can add to the population
	MaxRelief = 0.35, -- most a struggling team can have taken off
	Responsiveness = 0.12, -- how fast the read moves toward the truth
})

--[[
	SLEEPERS — the crowd that waits in the dark. See Director/SleeperService.

	A nest is a group of Commons placed ahead of time, standing asleep with their
	heads bowed beside something the team wants: an ammo crate or an item shelf.
	They do not see. They wake as one group, after a short rise, when a survivor
	fires a gun within earshot, walks into one of them, or hurts one; when the
	power comes back on after a Blackout or a Power Failure, which wakes every
	nest on the map at once (not when Campaign's POWER ON is what stops the
	event: SleeperService); or on their own when nobody has come near them for
	long enough, and then they walk in as a second front. No frozen crowd is ever
	left in the level.

	The numbers are the ones BACKLOG kept from the deleted ambush, at the low end
	of its range for a first version: groups of 6-10 at full strength (scaled by
	the same headcount row as the horde, so a solo player meets three),
	waking inside 46 studs, giving up after 75 seconds. They sit OUTSIDE the
	wave's population count while they sleep, so a nest never thins the horde
	the team is fighting, and inside the Commons ceiling, so the horde always
	keeps HordeHeadroom bodies of room. Off in Versus.
]]
DirectorConfig.Sleepers = table.freeze({
	Enabled = true,
	FirstWave = 4, -- the first wave a nest can appear on
	MaxNests = 2, -- asleep at once, map-wide
	WaveChance = 0.35, -- a nest at the top of a wave, from FirstWave on
	--[[ Each nest slot rolls this when the lights go out mid-wave. Darkness is
	     what the feature is for: it is when a nest is hardest to spot and when
	     the power coming back is a threat rather than a relief. ]]
	BlackoutChance = 0.85,
	NestSizeMin = 6, -- at full strength; scaled by the headcount row
	NestSizeMax = 10,
	NestSizeFloor = 3, -- never fewer, whatever the scaling says
	NestSpread = 6, -- studs from the nest's centre a sleeper may stand
	--[[ How far from the nearest survivor a nest may be laid. Near enough to be
	     on the way somewhere, far enough to be found rather than tripped over. ]]
	MinDistance = 70,
	MaxDistance = 220,
	WitchClearance = 60, -- never beside a Witch: two "be quiet" hazards at once
	NestClearance = 50, -- and never on top of another nest
	TowerClear = 25, -- nor on what Campaign's next light tower needs, which it otherwise lies as near to as it can
	BreathSaid = 30, -- studs from it at which whoever plays without sound is told of the breathing: under half of its reach
	HordeHeadroom = 14, -- Commons the active horde always keeps room for
	HearingRadius = 46, -- a gunshot fired this close to the centre wakes it
	ContactRadius = 9, -- a survivor this close to any sleeper wakes the nest
	CrouchContactRadius = 4.5, -- ...and this close while crouching
	GiveUpAfter = 75, -- seconds asleep before a nest wakes on its own
	--[[ A nest laid in a blackout waits for the lights, plus this, before it
	     gives up: the lights coming back on is the moment it exists for. ]]
	BlackoutGrace = 12,
	RiseTime = 0.6, -- the telegraph between waking and moving
	ScanInterval = 0.25, -- one wake check per nest, not per body
	--[[ A woken sleeper is kept on a survivor for up to HuntFor seconds, until
	     it is within HuntRelease of one and its own senses take over. A forced
	     target alone lasts six seconds, and a nest can be 220 studs out. ]]
	HuntFor = 30,
	HuntRelease = 40,
})

return table.freeze(DirectorConfig)
